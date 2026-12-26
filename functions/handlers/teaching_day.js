"use strict";

// Review 2026-12-09: Cloud Functions for teaching day, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  CHANGE_REQUESTS,
  CLASS_SESSIONS,
  CLASS_TERMS,
  FieldValue,
  HttpsError,
  NOTIFICATIONS,
  SCHEDULES,
  TEACHER_RECAPS,
  USERS,
  VOUCHER_HISTORY,
  bookPendingClassDay,
  cancelSessionCore,
  closeForgottenAttempts,
  db,
  latinName,
  loadSession,
  makeLeftOut,
  onCall,
  payments,
  scheduledJob,
  requireAdmin,
  requireSessionStaff,
  requireStaff,
  sched,
  schedulingSettings,
  tday,
  teachingDayPass,
} = require("../shared");
const {CHECK_IN, dateContext, lockPlace, personOf, placeReasons, refuse} = require("../class_changes");

/** Teacher: confirm their own schedule. */
exports.confirmSchedule = onCall(async (request) => {
  const {uid} = await requireStaff(request);
  const ref = db.collection(SCHEDULES).doc(String((request.data || {}).scheduleId || ""));
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Schedule not found.");
  if ((snap.data() || {}).teacherId !== uid) {
    throw new HttpsError("permission-denied", "Not your schedule.", {reason: "not-yours"});
  }
  await ref.update({status: "confirmed", confirmedAt: FieldValue.serverTimestamp()});
  return {status: "confirmed"};
});

/** Teacher: ask the admin for a change to a schedule. */
exports.requestScheduleChange = onCall(async (request) => {
  const {uid, profile} = await requireStaff(request);
  const data = request.data || {};
  const scheduleId = String(data.scheduleId || "");
  const reason = String(data.reason || "").trim().slice(0, 500);
  const wanted = String(data.wanted || "").trim().slice(0, 500);
  if (!reason) throw new HttpsError("invalid-argument", "Give a reason.", {reason: "reason-required"});
  const s = await db.collection(SCHEDULES).doc(scheduleId).get();
  if (!s.exists || (s.data() || {}).teacherId !== uid) {
    throw new HttpsError("permission-denied", "Not your schedule.", {reason: "not-yours"});
  }
  const ref = await db.collection(CHANGE_REQUESTS).add({scheduleId, teacherId: uid,
    teacherName: latinName(profile), className: (s.data() || {}).className || "", reason, wanted,
    status: "open", createdAt: FieldValue.serverTimestamp()});
  await db.collection(NOTIFICATIONS).add({kind: "session", title: "Schedule change request",
    body: `${latinName(profile)}: ${(s.data() || {}).className || ""} — ${reason}`,
    titleId: "Permintaan ubah jadwal",
    bodyId: `${latinName(profile)}: ${(s.data() || {}).className || ""} — ${reason}`,
    forRole: "admin", userId: "", targetRoute: "/admin/timetable", read: false,
    createdAt: FieldValue.serverTimestamp()});
  return {requestId: ref.id};
});

/** Admin: resolve a change request (done or declined with a note). */
exports.resolveScheduleChange = onCall(async (request) => {
  await requireAdmin(request);
  const data = request.data || {};
  const ref = db.collection(CHANGE_REQUESTS).doc(String(data.requestId || ""));
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Request not found.");
  const status = data.accept === true ? "done" : "declined";
  const note = String(data.note || "").trim().slice(0, 500);
  await ref.update({status, note, resolvedAt: FieldValue.serverTimestamp()});
  const r = snap.data() || {};
  const body = `${r.className || ""}${note ? ` — ${note}` : ""}`;
  await db.collection(NOTIFICATIONS).add({kind: "session",
    title: status === "done" ? "Schedule change done" : "Schedule change declined", body,
    titleId: status === "done" ? "Jadwal sudah diubah" : "Permintaan ubah jadwal ditolak",
    bodyId: body, forRole: "teacher",
    userId: r.teacherId || "", targetRoute: "/teacher", read: false,
    createdAt: FieldValue.serverTimestamp()});
  return {status};
});

/** Teacher of the session or admin: check in with the server's time. */
exports.checkInSession = onCall(async (request) => {
  await requireStaff(request); // before the lookup: strangers learn nothing
  const {ref, session} = await loadSession((request.data || {}).sessionId);
  await requireSessionStaff(request, session);
  const st = session.status || "scheduled";
  if ((st !== "scheduled" && st !== "ongoing") || session.isConcluded === true) {
    throw new HttpsError("failed-precondition", "This session cannot start.",
        {reason: session.status || "closed"});
  }
  if (session.checkInAt) return {status: "ongoing", lateMinutes: Number(session.lateMinutes) || 0};
  const d = tday.checkInDecision(session, Date.now());
  if (!d.ok) throw new HttpsError("failed-precondition", "Not inside the check-in window.", {reason: d.reason});
  await ref.update({status: "ongoing", checkInAt: FieldValue.serverTimestamp(),
    lateMinutes: d.lateMinutes, ...(d.lateMinutes ? {lateCheckIn: true} : {})});
  return {status: "ongoing", lateMinutes: d.lateMinutes};
});

/**
 * Close a session in ONE transaction, idempotent (VC-02): every booked
 * student's attendance status, the term counters (hadir / alpa use a
 * session, izin returns the booking), one ledger doc per student with a
 * fixed id, the session `done`, the teacher's month recap.
 * Owner 2026-12-14: unless `absentUsesSession` is on, whoever did not come is
 * taken off the class: the booking is cancelled and no session is used.
 * data: {sessionId, statuses: {studentId: 'hadir'|'izin'|'alpa'}}
 */
exports.closeSession = onCall(async (request) => {
  await requireStaff(request);
  const data = request.data || {};
  const {ref, session} = await loadSession(data.sessionId);
  const {profile} = await requireSessionStaff(request, session);
  const byAdmin = profile.role === "admin";
  const statuses = data.statuses && typeof data.statuses === "object" ? data.statuses : {};
  // Owner 2026-11-23: who signed the attendance board in the room, and names
  // on the board that are not in the app; the teacher compared them.
  const hasBoard = data.board && typeof data.board === "object";
  const board = hasBoard ? data.board : {};
  const boardExtras = String(data.boardExtras || "").trim().slice(0, 500);
  const boardMismatches = Math.max(0, Math.min(99, Math.round(Number(data.boardMismatches) || 0)));
  const {absentUsesSession} = await schedulingSettings();
  const attSnap = await db.collection("attendance").where("sessionId", "==", ref.id).get();
  // Students added by the teacher (no booking) are charged from their
  // oldest usable term, as the old client-side close did.
  const legacyIds = [...new Set(attSnap.docs.map((d) => d.data() || {})
      .filter((a) => a.booked !== true && a.attended === true && !a.classTermId)
      .map((a) => a.studentId).filter(Boolean))];
  const legacyTerms = {};
  for (const sid of legacyIds) {
    const q = await db.collection(CLASS_TERMS).where("studentId", "==", sid).get();
    const t = sched.termForBooking(q.docs.map((d) => ({id: d.id, ...(d.data() || {})})),
        session.sessionDate);
    if (t) legacyTerms[sid] = t.id;
  }
  return db.runTransaction(async (tx) => {
    const cur = await tx.get(ref);
    const s = cur.data() || {};
    // Owner 2026-11-23: a session past its start counts as started.
    const status = tday.effectiveStatus(s, Date.now());
    // A one-off session made by a teacher has no check-in step.
    const started = Date.now() >= tday.atMs(s.sessionDate, s.startMinutes);
    const decision = tday.closeDecision(status, byAdmin || s.generated !== true, byAdmin && started);
    if (decision === "already-done") {
      return {status: "done", already: true, credited: 0, excused: 0, failed: []};
    }
    // A class students book (timetable, or a one-off open for booking) or have
    // booked is not closed by anyone before it starts.
    const early = (s.generated === true || (Number(s.bookedCount) || 0) > 0) &&
      status === "scheduled" && !started;
    if (decision !== "close" || early) {
      throw new HttpsError("failed-precondition", "Start the session first.",
          {reason: early ? "not-started" : decision});
    }
    const atts = [];
    for (const d of attSnap.docs) {
      const a = (await tx.get(d.ref)).data() || {};
      if (a.sessionCredited === true || a.closed === true || a.status === "cancelled") continue;
      if (a.booked !== true && a.attended !== true) continue;
      atts.push({ref: d.ref, a, termId: a.classTermId || legacyTerms[a.studentId] || ""});
    }
    const termIds = [...new Set(atts.map((x) => x.termId).filter(Boolean))];
    const terms = {};
    for (const id of termIds) {
      const snap = await tx.get(db.collection(CLASS_TERMS).doc(id));
      if (snap.exists) {
        const t = snap.data() || {};
        terms[id] = {ref: snap.ref, t, base: t.ledgerBaseUsed === undefined ?
          Number(t.sessionsUsed) || 0 : null};
      }
    }
    const recapRef = db.collection(TEACHER_RECAPS)
        .doc(`${s.teacherId}_${tday.monthKey(s.sessionDate)}`);
    const recap = await tx.get(recapRef);
    let credited = 0;
    let excused = 0;
    let removed = 0;
    let seatsBack = 0;
    const failed = [];
    for (const {ref: aRef, a, termId} of atts) {
      const st = tday.closeStatus(a, statuses[a.studentId], absentUsesSession);
      const raw = tday.closeEffect(st);
      // Only a booking holds a reserved session to give back.
      const eff = {...raw, booked: a.booked === true ? raw.booked : 0};
      const entry = terms[termId];
      const usable = Boolean(entry) && (eff.used === 0 ||
        (Number(entry.t.sessionsRemaining) || 0) + eff.remaining >= 0);
      if (usable) {
        const t = entry.t;
        entry.t = {...t,
          sessionsBooked: Math.max(0, (Number(t.sessionsBooked) || 0) + eff.booked),
          sessionsUsed: (Number(t.sessionsUsed) || 0) + eff.used,
          sessionsRemaining: Math.max(0, (Number(t.sessionsRemaining) || 0) + eff.remaining)};
      }
      if (st === "removed") {
        removed += 1;
        if (a.booked === true) seatsBack += 1;
        tx.update(aRef, {status: "cancelled", booked: false, attended: false, closed: true,
          sessionCredited: false, removedAtClose: true,
          attendanceStatus: FieldValue.delete(),
          ...(hasBoard ? {onBoard: board[a.studentId] === true} : {})});
        continue;
      }
      const charged = usable && eff.used > 0;
      // Owner 2026-12-14: the first class attended starts the 2 months.
      if (charged && st === "hadir") {
        entry.started = {...entry.started,
          ...payments.firstClassPatch(entry.t, s.sessionDate, ref.id)};
        entry.t = {...entry.t, ...entry.started};
      }
      if (st === "izin") excused += 1;
      else if (charged) credited += 1;
      else failed.push(a.studentName || a.studentId);
      tx.set(db.collection(VOUCHER_HISTORY).doc(`${ref.id}_${a.studentId}`), {
        kind: "session", studentId: a.studentId, termId: usable ? termId : "",
        sessionId: ref.id, sessionDate: s.sessionDate || "", status: st,
        sessions: charged ? eff.delta : 0, ...(st !== "izin" && !charged ? {noVoucher: true} : {}),
        date: FieldValue.serverTimestamp(),
      });
      tx.update(aRef, {attendanceStatus: st, sessionCredited: charged, closed: true,
        ...(usable ? {classTermId: termId} : {}),
        ...(hasBoard ? {onBoard: board[a.studentId] === true} : {})});
    }
    for (const {ref: tRef, t, base, started} of Object.values(terms)) {
      // The first ledger entry remembers what was used before the ledger.
      tx.update(tRef, {...(base !== null ? {ledgerBaseUsed: base} : {}), ...(started || {}),
        sessionsBooked: Number(t.sessionsBooked) || 0,
        sessionsUsed: Number(t.sessionsUsed) || 0,
        sessionsRemaining: Number(t.sessionsRemaining) || 0,
        ...((Number(t.sessionsRemaining) || 0) <= 0 ? {status: "depleted"} : {})});
    }
    tx.update(ref, {status: "done", isConcluded: true, isOpen: false,
      ...(hasBoard ? {boardExtras, boardMismatches} : {}),
      ...(seatsBack ? {bookedCount: Math.max(0, (Number(s.bookedCount) || 0) - seatsBack)} : {}),
      concludedAt: FieldValue.serverTimestamp()});
    const r = recap.exists ? recap.data() || {} : {};
    tx.set(recapRef, {teacherId: s.teacherId || "", teacherName: s.teacherName || "",
      month: tday.monthKey(s.sessionDate),
      held: (Number(r.held) || 0) + 1,
      hours: Math.round(((Number(r.hours) || 0) + tday.sessionHours(s)) * 10) / 10,
      lateCheckIns: (Number(r.lateCheckIns) || 0) + (s.lateCheckIn ? 1 : 0),
      students: (Number(r.students) || 0) + credited,
      updatedAt: FieldValue.serverTimestamp()}, {merge: true});
    return {status: "done", credited, excused, removed, failed};
  });
});

/** What a substitute's check looks at: the session's date and time, no room. */
const placeOfSession = (s) => ({date: s.sessionDate, startMinutes: s.startMinutes,
  endMinutes: s.endMinutes, room: ""});

/**
 * Admin: the teachers who could take a session: active, the level, not on a
 * day off, free at that time (2026-12-25: the real classes of that date).
 */
exports.substituteCandidates = onCall(async (request) => {
  await requireAdmin(request);
  const {ref, session} = await loadSession((request.data || {}).sessionId);
  const settings = await schedulingSettings();
  const [teachers, ctx] = await Promise.all([
    db.collection(USERS).where("role", "==", "teacher").get(),
    dateContext(session.sessionDate, settings),
  ]);
  const out = [];
  for (const d of teachers.docs) {
    if (d.id === session.teacherId) continue;
    const person = personOf(d.id, d.data() || {}, settings);
    if (!placeReasons(ref.id, placeOfSession(session), [person], ctx, session.level || "").length) {
      out.push({uid: d.id, name: person.name});
    }
  }
  return {candidates: out};
});

/**
 * Admin: give a session to another teacher (everyone is told). The same
 * check runs again inside the transaction, with the teacher's lock.
 */
exports.assignSubstitute = onCall(async (request) => {
  await requireAdmin(request);
  const data = request.data || {};
  const {ref, session} = await loadSession(data.sessionId);
  const subId = String(data.teacherId || "").trim();
  if (!subId || subId.includes("/")) {
    throw new HttpsError("invalid-argument", "Pick a teacher.", {reason: "teacher"});
  }
  const settings = await schedulingSettings();
  const atts = await db.collection("attendance").where("sessionId", "==", ref.id).get();
  const subName = await db.runTransaction(async (tx) => {
    const cur = (await tx.get(ref)).data() || {};
    if (["done", "cancelled"].includes(cur.status) || cur.isConcluded === true) {
      throw new HttpsError("failed-precondition", "This session is closed.", {reason: "done"});
    }
    const bump = await lockPlace(tx, [subId], "");
    const sub = await tx.get(db.collection(USERS).doc(subId));
    if (!sub.exists || (sub.data() || {}).role !== "teacher") {
      throw new HttpsError("invalid-argument", "Pick a teacher.", {reason: "teacher"});
    }
    const person = personOf(subId, sub.data() || {}, settings);
    const ctx = await dateContext(cur.sessionDate, settings, (q) => tx.get(q));
    const reasons = placeReasons(ref.id, placeOfSession(cur), [person], ctx, cur.level || "");
    if (reasons.length) refuse(reasons);
    const original = cur.substituteFor || cur.teacherId || "";
    // A helper who takes the class over is no longer its helper.
    const helpers = (cur.coTeacherIds || []).map((id, i) => [id, (cur.coTeacherNames || [])[i] || ""])
        .filter(([id]) => id !== subId);
    bump();
    tx.update(ref, {teacherId: subId, teacherName: person.name,
      coTeacherIds: helpers.map((h) => h[0]), coTeacherNames: helpers.map((h) => h[1]),
      // The class's own teacher took it back: nobody is a substitute.
      substituteFor: original === subId ? FieldValue.delete() : original,
      needsTeacherReason: FieldValue.delete(),
      // An early check-in was the other teacher's.
      ...(cur.checkInAt && subId !== cur.teacherId &&
          Date.now() < tday.atMs(cur.sessionDate, cur.startMinutes) ?
        {status: "scheduled", ...Object.fromEntries(CHECK_IN.map((k) => [k, FieldValue.delete()]))} :
        {status: cur.status === "needs_teacher" ? "scheduled" : cur.status || "scheduled"})});
    // The substitute's lists read attendance by teacher.
    for (const d of atts.docs) tx.update(d.ref, {teacherId: subId});
    return person.name;
  });
  await bookPendingClassDay(ref);
  const batch = db.batch();
  const base = {kind: "session", title: "Substitute teacher", titleId: "Guru pengganti", read: false,
    createdAt: FieldValue.serverTimestamp(),
    body: `${session.sessionTitle || "Class"} ${session.sessionDate} ` +
      `${sched.clock(session.startMinutes)}: ${subName} teaches.`,
    bodyId: `${session.sessionTitle || "Kelas"} ${sched.dateLabel(session.sessionDate, true)} ` +
      `${sched.clock(session.startMinutes)}: diajar ${subName}.`};
  batch.set(db.collection(NOTIFICATIONS).doc(), {...base, forRole: "teacher", userId: subId,
    targetRoute: "/teacher"});
  if (session.teacherId) {
    batch.set(db.collection(NOTIFICATIONS).doc(), {...base, forRole: "teacher",
      userId: session.teacherId, targetRoute: "/teacher"});
  }
  for (const d of atts.docs) {
    if ((d.data() || {}).status === "cancelled") continue;
    batch.set(db.collection(NOTIFICATIONS).doc(), {...base, forRole: "student",
      userId: (d.data() || {}).studentId || "", targetRoute: "/student"});
  }
  await batch.commit();
  return {teacherId: subId};
});

/** Admin (or the teacher of a one-off): cancel; every booking comes back. */
exports.cancelSession = onCall(async (request) => {
  await requireStaff(request);
  const data = request.data || {};
  const {ref, session} = await loadSession(data.sessionId);
  const {profile} = await requireSessionStaff(request, session);
  if (profile.role !== "admin" && session.scheduleId) {
    throw new HttpsError("permission-denied", "Ask the admin to cancel a timetable session.",
        {reason: "admin-only"});
  }
  if (session.status === "done" || session.isConcluded === true) {
    throw new HttpsError("failed-precondition", "This session is closed.", {reason: "done"});
  }
  const returned = await cancelSessionCore(ref, session);
  if (session.moved === true) await makeLeftOut(session.scheduleId, session.sessionDate);
  return {cancelled: true, returned};
});

exports.sessionReminders = scheduledJob("sessionReminders", 
    {schedule: "every 60 minutes", timeZone: "Asia/Jakarta"},
    async () => {
      await teachingDayPass({reminders: true, flags: false});
      await closeForgottenAttempts();
    },
);

exports.checkTeacherCheckIn = scheduledJob("checkTeacherCheckIn", 
    {schedule: "every 5 minutes", timeZone: "Asia/Jakarta"},
    async () => {
      await teachingDayPass({reminders: false, flags: true});
    },
);

/** Admin: one row per teacher for a month (data only, no pay). */
exports.teacherRecap = onCall(async (request) => {
  await requireAdmin(request);
  const month = String((request.data || {}).month || "").replace(/\D/g, "").slice(0, 6);
  if (month.length !== 6) throw new HttpsError("invalid-argument", "month is yyyyMM.");
  const from = `${month.slice(0, 4)}-${month.slice(4)}-01`;
  const to = `${month.slice(0, 4)}-${month.slice(4)}-31`;
  const [recaps, sessions] = await Promise.all([
    db.collection(TEACHER_RECAPS).where("month", "==", month).get(),
    db.collection(CLASS_SESSIONS).where("sessionDate", ">=", from)
        .where("sessionDate", "<=", to).get(),
  ]);
  return {month, rows: tday.recapRows(recaps.docs.map((d) => d.data() || {}),
      sessions.docs.map((d) => d.data() || {}))};
});

/**
 * Admin, emulator only with a chosen time: runs the teaching-day pass now
 * (the flow test uses it; on live it uses the real clock).
 */
exports.runTeachingDayPass = onCall(async (request) => {
  await requireAdmin(request);
  const data = request.data || {};
  const emulator = process.env.FUNCTIONS_EMULATOR === "true";
  const nowMs = emulator && Number(data.nowMs) > 0 ? Number(data.nowMs) : Date.now();
  const out = await teachingDayPass({nowMs});
  if (data.attempts === true) out.attempts = await closeForgottenAttempts(nowMs);
  return out;
});
