"use strict";

// Review 2026-12-09: Cloud Functions for timetable, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  ANNOUNCEMENTS,
  CLASS_SESSIONS,
  CLASS_TERMS,
  FieldValue,
  HOLIDAYS,
  HttpsError,
  NOTIFICATIONS,
  SCHEDULES,
  SCHEDULE_LOCKS,
  USERS,
  WAITLIST,
  bookClassDayStudents,
  bookSessionTx,
  cancelFutureSessions,
  cancelSessionCore,
  checkResult,
  db,
  fillFromWaitlist,
  generateSessionsNow,
  importHolidaysNow,
  latinName,
  onCall,
  onDocumentUpdated,
  scheduledJob,
  requireAdmin,
  requireBookingCaller,
  requireSessionStaff,
  loadSession,
  requireCaller,
  sched,
  scheduleContext,
  scheduleFromInput,
  schedulingSettings,
  tday,
  writeAudit,
} = require("../shared");

/** Admin: the reasons, warnings and free slots of a schedule as it is typed. */
exports.checkScheduleConflict = onCall(async (request) => {
  await requireAdmin(request);
  const settings = await schedulingSettings();
  const s = scheduleFromInput(request.data || {}, settings);
  const {teacher, ctx, helpers} = await scheduleContext(s, settings);
  return checkResult(s, teacher, ctx, settings, helpers);
});

/**
 * Admin: save a schedule. The check runs inside a transaction that reads
 * and bumps `schedule_locks/{teacherId}` and `schedule_locks/room_{room}`,
 * so two saves for the same teacher or room at the same time end with one
 * schedule (JD-02: the second retries, sees the first and is refused).
 */
exports.saveSchedule = onCall(async (request) => {
  const {uid, profile} = await requireAdmin(request);
  const settings = await schedulingSettings();
  const s = scheduleFromInput(request.data || {}, settings);
  const ref = s.id ? db.collection(SCHEDULES).doc(s.id) : db.collection(SCHEDULES).doc();
  const out = await db.runTransaction(async (tx) => {
    // One lock per teacher (main and helpers) and one for the room.
    const lockRefs = [...(sched.teachersOf(s).length ? sched.teachersOf(s) : ["none"]),
      `room_${s.room.replace(/\//g, "_") || "none"}`]
        .map((k) => db.collection(SCHEDULE_LOCKS).doc(k));
    const locks = [];
    for (const r of lockRefs) locks.push(await tx.get(r));
    const {teacher, ctx, helpers} = await scheduleContext({...s, id: ref.id}, settings,
        (q) => tx.get(q));
    const result = checkResult({...s, id: ref.id}, teacher, ctx, settings, helpers);
    if (!result.ok) return result;
    lockRefs.forEach((r, k) => tx.set(r, {
      version: (Number((locks[k].data() || {}).version) || 0) + 1,
      updatedAt: FieldValue.serverTimestamp()}));
    const {id, ...rest} = s;
    tx.set(ref, {
      ...rest,
      teacherName: teacher ? latinName(teacher) : "",
      coTeacherNames: helpers.map((h) => h.name),
      // Owner 2026-11-23: with the readiness switch off a schedule needs no
      // confirmation by the teacher.
      status: settings.teacherReadiness ? "unconfirmed" : "confirmed",
      createdBy: uid,
      updatedAt: FieldValue.serverTimestamp(),
      ...(id ? {} : {createdAt: FieldValue.serverTimestamp()}),
    }, {merge: true});
    return {...result, scheduleId: ref.id};
  });
  if (!out.ok) {
    throw new HttpsError("failed-precondition", out.reasons.map((r) => r.text).join(" "),
        {reason: "conflict", reasons: out.reasons, suggestions: out.suggestions});
  }
  await writeAudit({action: s.id ? "schedule.update" : "schedule.create", actorId: uid,
    actorName: latinName(profile), targetType: "schedule", targetId: out.scheduleId,
    detail: `${s.className} · ${sched.WEEKDAY_NAMES[s.weekday]} ` +
      `${sched.clock(s.startMinutes)}–${sched.clock(s.endMinutes)} · ${s.room}`});
  const generated = await generateSessionsNow({scheduleIds: [out.scheduleId]});
  // Build 7: switching a schedule off cancels its future sessions.
  const cancelled = s.active === false ? await cancelFutureSessions(out.scheduleId) : 0;
  return {ok: true, scheduleId: out.scheduleId, warnings: out.warnings, ...generated, cancelled};
});

/**
 * Admin (owner 2026-11-23): delete a weekly schedule. Its future sessions
 * are cancelled first (bookings and voucher sessions come back, students
 * are told), vouchers that used it as their class day lose that day, then
 * the schedule is removed. Past and finished sessions stay for the reports.
 */
exports.deleteSchedule = onCall(async (request) => {
  const {uid, profile} = await requireAdmin(request);
  const id = String((request.data || {}).scheduleId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "scheduleId is required.");
  const ref = db.collection(SCHEDULES).doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Schedule not found.");
  const s = snap.data() || {};
  const cancelled = await cancelFutureSessions(id);
  const terms = await db.collection(CLASS_TERMS).where("classDay", "==", id).get();
  const batch = db.batch();
  for (const t of terms.docs) {
    batch.update(t.ref, {classDay: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp()});
  }
  batch.delete(ref);
  await batch.commit();
  await writeAudit({action: "schedule.delete", actorId: uid, actorName: latinName(profile),
    targetType: "schedule", targetId: id,
    detail: `${s.className || ""} · ${sched.WEEKDAY_NAMES[s.weekday] || ""} ` +
      `${sched.clock(s.startMinutes)}–${sched.clock(s.endMinutes)} · ${s.room || ""} · ` +
      `${cancelled} sessions cancelled, ${terms.size} class days cleared`});
  return {deleted: true, cancelled, classDaysCleared: terms.size};
});

exports.generateSessions = scheduledJob("generateSessions", 
    {schedule: "every sunday 20:00", timeZone: "Asia/Jakarta", timeoutSeconds: 540},
    async () => {
      await importHolidaysNow();
      await generateSessionsNow();
    },
);

/** Admin: load the Indonesian holiday list into the calendar. */
exports.importHolidays = onCall(async (request) => {
  await requireAdmin(request);
  return importHolidaysNow();
});

/**
 * Admin: open or close the centre on one day. Closing cancels that day's
 * classes that have not started (bookings and voucher sessions go back,
 * students are told) and, with `announce`, posts an announcement for
 * students and teachers. Opening again brings back the timetable classes
 * the closing cancelled (no bookings; class-day students are booked again).
 * data: {date, closed, name?, announce?, title?, body?}
 */
exports.setDayClosed = onCall(async (request) => {
  const {uid, profile} = await requireAdmin(request);
  const data = request.data || {};
  const date = String(data.date || "").trim();
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new HttpsError("invalid-argument", "date is YYYY-MM-DD.");
  const closed = data.closed === true;
  const ref = db.collection(HOLIDAYS).doc(date);
  const cur = (await ref.get()).data() || null;
  const name = String(data.name || "").trim().slice(0, 120) || (cur && cur.name) || "";
  await ref.set({date, name: name || (closed ? "Centre closed" : ""),
    kind: (cur && cur.kind) || "centre", decision: closed ? "closed" : "open",
    decidedBy: uid, decidedAt: FieldValue.serverTimestamp()}, {merge: true});
  const nowMs = Date.now();
  const sessions = await db.collection(CLASS_SESSIONS).where("sessionDate", "==", date).get();
  let cancelled = 0;
  let reopened = 0;
  for (const d of sessions.docs) {
    const x = d.data() || {};
    if (closed) {
      if (!["scheduled", "needs_teacher"].includes(tday.effectiveStatus(x, nowMs))) continue;
      await cancelSessionCore(d.ref, x, "day_closed");
      cancelled += 1;
    } else if (x.status === "cancelled" && x.cancelReason === "day_closed" && x.generated === true &&
        nowMs < tday.atMs(x.sessionDate, x.startMinutes)) {
      await d.ref.update({status: "scheduled", isOpen: true, bookedCount: 0,
        cancelReason: FieldValue.delete(), cancelledAt: FieldValue.delete()});
      await bookClassDayStudents(x.scheduleId, d.id, nowMs);
      reopened += 1;
    }
  }
  let announcementId = "";
  // Owner 2026-11-24: the latest decision replaces an earlier closing or
  // opening announcement of the same day, and opening a holiday is
  // announced too ("classes run").
  const old = await db.collection(ANNOUNCEMENTS).where("date", "==", date).get();
  for (const d of old.docs) {
    const k = (d.data() || {}).kind;
    if (k === "closure" || k === "opened") await d.ref.delete();
  }
  if (data.announce !== false && (closed || cur)) {
    const title = String(data.title || "").trim().slice(0, 120) ||
      (closed ? `Centre closed on ${date}` : `Classes run on ${date}`);
    const body = String(data.body || "").trim().slice(0, 1000) ||
      (closed ? `${name ? `${name}. ` : ""}There are no classes on ${date}.` :
        `${name ? `${name}: ` : ""}the centre is open and classes run as usual.`);
    // Live check 2026-12-15: two calls at once (a double tap) both found no
    // old notice and each added one, so the day showed twice. One fixed id
    // per day: the latest decision overwrites it.
    const a = db.collection(ANNOUNCEMENTS).doc(`day_${date}`);
    await a.set({title, body, audience: "all",
      kind: closed ? "closure" : "opened", date, fromDate: sched.jakartaDate(nowMs), toDate: date,
      createdBy: uid, createdByName: latinName(profile), createdAt: FieldValue.serverTimestamp()});
    announcementId = a.id;
    const batch = db.batch();
    for (const role of ["student", "teacher", "parent"]) {
      batch.set(db.collection(NOTIFICATIONS).doc(), {kind: "announcement", title, body,
        forRole: role, userId: "", targetRoute: `/${role}`, read: false,
        createdAt: FieldValue.serverTimestamp()});
    }
    await batch.commit();
  }
  await writeAudit({action: closed ? "day.close" : "day.open", actorId: uid,
    actorName: latinName(profile), targetType: "day", targetId: date,
    detail: `${name} · ${cancelled} cancelled, ${reopened} reopened`});
  return {date, closed, cancelled, reopened, announcementId};
});

exports.bookSession = onCall(async (request) => {
  const data = request.data || {};
  const studentId = await requireBookingCaller(request, data.studentId);
  const sessionId = String(data.sessionId || "").trim();
  if (!sessionId || sessionId.includes("/")) {
    throw new HttpsError("invalid-argument", "sessionId is required.");
  }
  return bookSessionTx(studentId, sessionId, Date.now(), "student");
});

/** Cancel a booking before the session starts: the seat and the voucher's
 * booked count come back. Owner 2026-12-14: an admin (or the class's teacher)
 * takes a name off until the class is closed, also after it started. */
exports.cancelBooking = onCall(async (request) => {
  const data = request.data || {};
  const sessionId = String(data.sessionId || "").trim();
  if (!sessionId || sessionId.includes("/")) {
    throw new HttpsError("invalid-argument", "sessionId is required.");
  }
  const caller = await requireCaller(request);
  const byStaff = ["admin", "teacher"].includes(caller.profile.role);
  if (byStaff) await requireSessionStaff(request, (await loadSession(sessionId)).session);
  const studentId = byStaff ? String(data.studentId || "").trim() :
    await requireBookingCaller(request, data.studentId);
  if (!studentId || studentId.includes("/")) {
    throw new HttpsError("invalid-argument", "studentId is required.");
  }
  const sessionRef = db.collection(CLASS_SESSIONS).doc(sessionId);
  const attRef = db.collection("attendance").doc(`${sessionId}_${studentId}`);
  const done = await db.runTransaction(async (tx) => {
    const [sSnap, aSnap] = [await tx.get(sessionRef), await tx.get(attRef)];
    if (!aSnap.exists || (aSnap.data() || {}).booked !== true) {
      throw new HttpsError("not-found", "No booking to cancel.", {reason: "no_booking"});
    }
    const session = sSnap.data() || {};
    if (!byStaff && sched.startMs(session.sessionDate, session.startMinutes) <= Date.now()) {
      throw new HttpsError("failed-precondition", "The class has started.",
          {reason: "too_late"});
    }
    const a = aSnap.data() || {};
    if (session.isConcluded === true || a.closed === true || a.sessionCredited === true) {
      throw new HttpsError("failed-precondition", "The class is closed.",
          {reason: "closed"});
    }
    const termRef = a.classTermId ? db.collection(CLASS_TERMS).doc(a.classTermId) : null;
    const tSnap = termRef ? await tx.get(termRef) : null;
    tx.delete(attRef);
    tx.update(sessionRef, {bookedCount: FieldValue.increment(-1)});
    if (tSnap && tSnap.exists && (Number((tSnap.data() || {}).sessionsBooked) || 0) > 0) {
      tx.update(termRef, {sessionsBooked: FieldValue.increment(-1)});
    }
    return {name: a.studentName || studentId,
      session: `${session.sessionTitle || "Class"} ${session.sessionDate || ""}`};
  });
  if (byStaff) {
    await writeAudit({action: "booking_removed", actorId: caller.uid,
      actorName: latinName(caller.profile) || "Staff", targetType: "session",
      targetId: sessionId, detail: `${done.name} · ${done.session}`});
  }
  return {cancelled: true};
});

exports.joinWaitlist = onCall(async (request) => {
  const data = request.data || {};
  const studentId = await requireBookingCaller(request, data.studentId);
  const sessionId = String(data.sessionId || "").trim();
  if (!sessionId || sessionId.includes("/")) {
    throw new HttpsError("invalid-argument", "sessionId is required.");
  }
  const nowMs = Date.now();
  const [sSnap, userSnap, termsSnap, mineSnap, attSnap] = await Promise.all([
    db.collection(CLASS_SESSIONS).doc(sessionId).get(),
    db.collection(USERS).doc(studentId).get(),
    db.collection(CLASS_TERMS).where("studentId", "==", studentId).get(),
    db.collection("attendance").where("studentId", "==", studentId)
        .where("booked", "==", true).get(),
    db.collection("attendance").doc(`${sessionId}_${studentId}`).get(),
  ]);
  if (!sSnap.exists) throw new HttpsError("not-found", "Session not found.");
  if (attSnap.exists) throw new HttpsError("already-exists", "Already booked.", {reason: "already"});
  const session = sSnap.data() || {};
  const user = userSnap.exists ? userSnap.data() || {} : {};
  const terms = termsSnap.docs.map((d) => ({id: d.id, ...(d.data() || {})}));
  const term = sched.termForBooking(terms, session.sessionDate);
  const others = mineSnap.docs.map((d) => d.data() || {})
      .filter((a) => a.sessionDate === session.sessionDate);
  const refusal = sched.waitlistRefusal(session, term, others, nowMs,
      {studentLevel: user.level || "", maxDate: sched.bookingMaxDate(nowMs)});
  if (refusal) {
    throw new HttpsError("failed-precondition", `Cannot wait: ${refusal}.`, {reason: refusal});
  }
  const ref = db.collection(WAITLIST).doc(`${sessionId}_${studentId}`);
  await ref.set({sessionId, studentId, studentName: latinName(user),
    sessionDate: session.sessionDate || "", sessionTitle: session.sessionTitle || "",
    startMinutes: session.startMinutes || 0, createdAt: FieldValue.serverTimestamp()},
  {merge: true});
  const all = await db.collection(WAITLIST).where("sessionId", "==", sessionId).get();
  return {waiting: true, position: all.size};
});

exports.leaveWaitlist = onCall(async (request) => {
  const data = request.data || {};
  const studentId = await requireBookingCaller(request, data.studentId);
  const sessionId = String(data.sessionId || "").trim();
  if (!sessionId || sessionId.includes("/")) {
    throw new HttpsError("invalid-argument", "sessionId is required.");
  }
  await db.collection(WAITLIST).doc(`${sessionId}_${studentId}`).delete();
  return {waiting: false};
});

exports.onSessionSeatsChanged = onDocumentUpdated(`${CLASS_SESSIONS}/{sessionId}`,
    async (event) => {
      const before = event.data && event.data.before ? event.data.before.data() || {} : {};
      const after = event.data && event.data.after ? event.data.after.data() || {} : {};
      const free = (Number(after.capacity) || 0) - (Number(after.bookedCount) || 0);
      if (free <= 0) return;
      const opened = (Number(after.bookedCount) || 0) < (Number(before.bookedCount) || 0) ||
        (Number(after.capacity) || 0) > (Number(before.capacity) || 0);
      if (!opened) return;
      if (!["scheduled", "ongoing", ""].includes(after.status || "")) return;
      if (sched.startMs(after.sessionDate, after.startMinutes) <= Date.now()) return;
      await fillFromWaitlist(event.params.sessionId);
    });
