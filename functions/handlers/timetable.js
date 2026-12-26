"use strict";

// Review 2026-12-09: Cloud Functions for timetable, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  ANNOUNCEMENTS,
  CLASS_SESSIONS,
  CLASS_TERMS,
  DAYS_OFF,
  FieldValue,
  HOLIDAYS,
  HttpsError,
  NOTIFICATIONS,
  SCHEDULES,
  SCHEDULE_LOCKS,
  USERS,
  WAITLIST,
  bookAgain,
  bookPendingClassDay,
  bookSessionTx,
  cancelFutureSessions,
  cancelSessionCore,
  checkResult,
  db,
  fillFromWaitlist,
  generateSessionsNow,
  importHolidaysNow,
  latinName,
  makeLeftOut,
  logger,
  onCall,
  onDocumentUpdated,
  onDocumentWritten,
  scheduledJob,
  requireAdmin,
  requireBookingCaller,
  requireSessionStaff,
  requireStaff,
  loadSession,
  requireCaller,
  sched,
  scheduleContext,
  scheduleFromInput,
  schedulingSettings,
  tday,
  writeAudit,
} = require("../shared");
const {bookingWentBack} = require("../rosters");
const {dateContext, placeClass, placeFrom, placeLabel, refuse, roomLock, syncDayOff, writeNotices} =
  require("../class_changes");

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
      roomLock(s.room) || "room_none"]
        .map((k) => db.collection(SCHEDULE_LOCKS).doc(k));
    const locks = [];
    for (const r of lockRefs) locks.push(await tx.get(r));
    const {teacher, ctx, helpers} = await scheduleContext({...s, id: ref.id}, settings,
        (q) => tx.get(q));
    const result = checkResult({...s, id: ref.id}, teacher, ctx, settings, helpers);
    if (!result.ok) return result;
    const old = s.id ? await tx.get(ref) : null;
    const before = old && old.exists ? old.data() || {} : null;
    lockRefs.forEach((r, k) => tx.set(r, {
      version: (Number((locks[k].data() || {}).version) || 0) + 1,
      updatedAt: FieldValue.serverTimestamp()}));
    const {id, ...rest} = s;
    const names = {teacherName: teacher ? latinName(teacher) : "",
      coTeacherNames: helpers.map((h) => h.name)};
    tx.set(ref, {
      ...rest,
      ...names,
      // Owner 2026-11-23: with the readiness switch off a schedule needs no
      // confirmation by the teacher.
      status: settings.teacherReadiness ? "unconfirmed" : "confirmed",
      createdBy: uid,
      updatedAt: FieldValue.serverTimestamp(),
      ...(id ? {} : {createdAt: FieldValue.serverTimestamp()}),
    }, {merge: true});
    return {...result, scheduleId: ref.id, notices: sched.scheduleNotices(before, {...rest, ...names})};
  });
  if (!out.ok) {
    throw new HttpsError("failed-precondition", out.reasons.map((r) => r.text).join(" "),
        {reason: "conflict", reasons: out.reasons, suggestions: out.suggestions});
  }
  await writeAudit({action: s.id ? "schedule.update" : "schedule.create", actorId: uid,
    actorName: latinName(profile), targetType: "schedule", targetId: out.scheduleId,
    detail: `${s.className} · ${sched.WEEKDAY_NAMES[s.weekday]} ` +
      `${sched.clock(s.startMinutes)}–${sched.clock(s.endMinutes)} · ${s.room}`});
  await tellTeachers(out.notices);
  const {kept, ...generated} = await generateSessionsNow({scheduleIds: [out.scheduleId]});
  // The new time is taken on that one date (its substitute teaches elsewhere,
  // or another class of the schedule was moved there): it did not move.
  const stays = kept.map(({date, reasons, missing}) => ({code: "kept", date,
    text: `The class on ${sched.dateLabel(date)} ${missing ? "is not made" : "keeps its old time"}. ` +
      reasons.map((r) => r.text).join(" "),
    textId: `Kelas pada ${sched.dateLabel(date, true)} ${missing ? "tidak dibuat" : "tetap di jam lama"}. ` +
      reasons.map((r) => r.textId).join(" ")}));
  // Build 7: switching a schedule off cancels its future sessions.
  const cancelled = s.active === false ? await cancelFutureSessions(out.scheduleId) :
    generated.cancelled;
  return {ok: true, scheduleId: out.scheduleId, warnings: [...out.warnings, ...stays], ...generated,
    cancelled};
});

/** 2026-12-25: a schedule was saved or deleted; its teachers are told. */
const tellTeachers = (notices) => writeNotices(notices.map((n) => ({kind: "session", ...n,
  forRole: "teacher", targetRoute: "/teacher/schedule", read: false})));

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
  await tellTeachers(sched.scheduleNotices(s, null));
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
 * students and teachers. Opening again brings back the classes the closing
 * cancelled, one-off ones too (no bookings; class-day students are booked
 * again, then the waiting list); a class whose teacher has a day off then waits
 * for a teacher, one whose weekly schedule no longer meets that day stays
 * cancelled, and so does one whose teacher or room was given to another class
 * meanwhile (`warnings`; opening the day again tries once more).
 * data: {date, closed, name?, announce?}; the announcement's words are made
 * here, in English and Indonesian ([name] stays as typed).
 */
exports.setDayClosed = onCall(async (request) => {
  const {uid, profile} = await requireAdmin(request);
  const data = request.data || {};
  const date = String(data.date || "").trim();
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new HttpsError("invalid-argument", "date is YYYY-MM-DD.");
  const closed = data.closed === true;
  const ref = db.collection(HOLIDAYS).doc(date);
  const cur = (await ref.get()).data() || null;
  const given = String(data.name || "").trim().slice(0, 120) || (cur && cur.name) || "";
  // A day closed without a reason holds NO_REASON as its name; it is no reason.
  const name = given === sched.NO_REASON ? "" : given;
  await ref.set({date, name: name || (closed ? sched.NO_REASON : ""),
    kind: (cur && cur.kind) || "centre", decision: closed ? "closed" : "open",
    decidedBy: uid, decidedAt: FieldValue.serverTimestamp()}, {merge: true});
  const nowMs = Date.now();
  const sessions = await db.collection(CLASS_SESSIONS).where("sessionDate", "==", date).get();
  let cancelled = 0;
  let reopened = 0;
  const warnings = [];
  const settings = closed ? null : await schedulingSettings();
  for (const d of sessions.docs) {
    const x = d.data() || {};
    if (closed) {
      if (!["scheduled", "needs_teacher"].includes(tday.effectiveStatus(x, nowMs))) continue;
      await cancelSessionCore(d.ref, x, "day_closed");
      cancelled += 1;
    } else {
      const res = await reopenClass(d.ref, date, settings, nowMs);
      if (res === "back") {
        await bookAgain(d.ref, nowMs);
        reopened += 1;
      } else if (res) {
        warnings.push(res);
      }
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
    const texts = sched.dayTexts(date, closed, name);
    // Live check 2026-12-15: two calls at once (a double tap) both found no
    // old notice and each added one, so the day showed twice. One fixed id
    // per day: the latest decision overwrites it.
    const a = db.collection(ANNOUNCEMENTS).doc(`day_${date}`);
    await a.set({...texts, audience: "all",
      kind: closed ? "closure" : "opened", date, fromDate: sched.jakartaDate(nowMs), toDate: date,
      createdBy: uid, createdByName: latinName(profile), createdAt: FieldValue.serverTimestamp()});
    announcementId = a.id;
    const batch = db.batch();
    for (const role of ["student", "teacher", "parent"]) {
      batch.set(db.collection(NOTIFICATIONS).doc(), {kind: "announcement", ...texts,
        forRole: role, userId: "", targetRoute: `/${role}`, read: false,
        createdAt: FieldValue.serverTimestamp()});
    }
    await batch.commit();
  }
  await writeAudit({action: closed ? "day.close" : "day.open", actorId: uid,
    actorName: latinName(profile), targetType: "day", targetId: date,
    detail: `${name} · ${cancelled} cancelled, ${reopened} reopened`});
  return {date, closed, cancelled, reopened, announcementId, warnings};
});

/**
 * One class that the closing of [date] cancelled, now that the day is open.
 * @return {Promise<string|Object>} `back`, '' (not such a class, or its
 *   schedule left this day meanwhile) or the warning why it stays cancelled
 */
async function reopenClass(ref, date, settings, nowMs) {
  return db.runTransaction(async (tx) => {
    const x = (await tx.get(ref)).data() || {};
    if (x.status !== "cancelled" || x.cancelReason !== "day_closed" ||
        nowMs >= tday.atMs(x.sessionDate, x.startMinutes)) return "";
    if (x.scheduleId) {
      const w = await tx.get(db.collection(SCHEDULES).doc(x.scheduleId));
      const s = w.exists ? w.data() || {} : {active: false};
      if (s.active === false || (x.moved !== true && !sched.schedulesOn([s], date).length)) {
        tx.update(ref, {cancelReason: s.active === false ? "schedule_off" : "schedule_changed"});
        return "";
      }
    }
    // A cancelled class holds no place: another one may have it by now.
    const ctx = await dateContext(date, settings, (q) => tx.get(q));
    const names = [x.teacherName, ...(x.coTeacherNames || [])];
    const taken = sched.dateConflicts({id: ref.id, date, startMinutes: x.startMinutes,
      endMinutes: x.endMinutes, room: x.room || "",
      teachers: [x.teacherId, ...(x.coTeacherIds || [])].map((id, i) => ({id, name: names[i]}))
          .filter((t) => t.id)},
    {sessions: ctx.sessions, schedules: ctx.schedules.filter((s) => s.id !== x.scheduleId),
      existingIds: ctx.existingIds});
    if (taken.length) {
      const at = sched.clock(x.startMinutes);
      return {code: "kept", date,
        text: `${x.sessionTitle || "A class"} ${at} stays cancelled. ${taken.map((r) => r.text).join(" ")}`,
        textId: `${x.sessionTitle || "Sebuah kelas"} ${at} tetap dibatalkan. ` +
          taken.map((r) => r.textId).join(" ")};
    }
    const off = ctx.daysOff.has(x.teacherId);
    tx.update(ref, {isOpen: x.wasOffList !== true, wasOffList: FieldValue.delete(), bookedCount: 0,
      status: off ? "needs_teacher" : "scheduled",
      needsTeacherReason: off ? "day_off" : FieldValue.delete(),
      classDayPending: off && x.scheduleId ? true : FieldValue.delete(),
      cancelReason: FieldValue.delete(), cancelledAt: FieldValue.delete()});
    return "back";
  });
}

const MODES = ["offline", "online", "hybrid"];
const REGISTRATION = ["draft", "open", "active", "closed"];

/** Where a class stands, for the audit log. */
const helpersDetail = (out) => out.helpersLeft.length ?
  ` · without helper ${out.helpersLeft.map((h) => h.name || h.id).join(", ")}` : "";
const classDetail = (p) => `${p.title} · ${placeLabel(p)} · ${p.teacherNames.join(", ")}`;

/**
 * 2026-12-25: make or edit a ONE-OFF class (no schedule). Admin for any
 * teacher; a teacher only for a class they teach themself. `bookable` stores
 * `generated: true`, so students find and book it like a timetable class. The
 * clash check runs inside the transaction; a class that has started keeps its
 * date, times, room and teachers. Editing takes the bookings along; when a
 * student or a helper teacher cannot come along it is refused (codes
 * `students`, `helpers`) unless `confirm`. Only an admin adds helpers.
 * data: {sessionId?, title, date, startMinutes, endMinutes, room, capacity,
 *   level?, mode?, teacherId, coTeacherIds?, bookable?, description?, isOpen?,
 *   registrationState?, confirm?}; when editing, a missing field stays.
 * @return {Object} {ok, sessionId, warnings}
 */
exports.saveClass = onCall(async (request) => {
  const {uid, profile} = await requireStaff(request);
  const byAdmin = profile.role === "admin";
  const data = request.data || {};
  const sessionId = String(data.sessionId || "").trim();
  if (sessionId.includes("/")) throw new HttpsError("invalid-argument", "sessionId is wrong.");
  const settings = await schedulingSettings();
  const nowMs = Date.now();
  const ref = sessionId ? db.collection(CLASS_SESSIONS).doc(sessionId) :
    db.collection(CLASS_SESSIONS).doc();
  const has = (k) => data[k] !== undefined && data[k] !== null;
  const plan = (cur) => {
    if (sessionId && !cur) throw new HttpsError("not-found", "Session not found.");
    const c = cur || {};
    if (cur && !byAdmin && c.teacherId !== uid) {
      throw new HttpsError("permission-denied", "This is another teacher's class.",
          {reason: "not-yours"});
    }
    if (c.scheduleId) {
      refuse([{code: "timetable", text: "This class comes from the timetable. Move it, or edit the schedule.",
        textId: "Kelas ini dari jadwal mingguan. Pindahkan kelasnya, atau ubah jadwalnya."}]);
    }
    const place = placeFrom(data, c, {rooms: settings.rooms, nowMs});
    const teacherId = byAdmin ? String((has("teacherId") ? data : c).teacherId || "").trim() : uid;
    if (!teacherId || teacherId.includes("/")) {
      refuse([{code: "teacher", text: "Pick a teacher.", textId: "Pilih guru."}]);
    }
    const level = String((has("level") ? data : c).level || "").trim().slice(0, 20);
    let helpers = sched.cleanCoTeachers(has("coTeacherIds") ? data.coTeacherIds : c.coTeacherIds, teacherId);
    // The app before 2026-12-27 sends the helpers as it opened the class: one
    // who was left off since is not a new one.
    if (!byAdmin && cur) helpers = helpers.filter((id) => (c.coTeacherIds || []).includes(id));
    if (!byAdmin && !cur && helpers.length) {
      refuse([{code: "helper", text: "Only an admin adds a helper teacher.",
        textId: "Hanya admin yang menambah guru pendamping."}]);
    }
    const capacity = Math.round(Number(has("capacity") ? data.capacity :
      c.capacity || settings.defaultCapacity));
    const booked = Number(c.bookedCount) || 0;
    if (!(capacity >= 1)) {
      refuse([{code: "capacity", text: "At least 1 seat.", textId: "Minimal 1 kursi."}]);
    }
    if (capacity > sched.MAX_CAPACITY && capacity !== c.capacity) {
      refuse([{code: "capacity", text: `At most ${sched.MAX_CAPACITY} seats.`,
        textId: `Maksimal ${sched.MAX_CAPACITY} kursi.`}]);
    }
    if (capacity < booked && capacity !== c.capacity) {
      refuse([{code: "capacity", text: `${booked} students are already booked.`,
        textId: `${booked} murid sudah terdaftar.`}]);
    }
    const one = (v, list, fallback) => list.includes(v) ? v : fallback;
    return {place, teacherId, level, coTeacherIds: helpers,
      fields: {
        scheduleId: "", oneOff: true, capacity, level,
        generated: has("bookable") ? data.bookable === true : cur ? c.generated === true : true,
        sessionTitle: String(has("title") ? data.title : c.sessionTitle || "").trim().slice(0, 80) ||
          `${sched.clock(place.startMinutes)}–${sched.clock(place.endMinutes)}`,
        mode: one(data.mode, MODES, one(c.mode, MODES, "offline")),
        description: String(has("description") ? data.description : c.description || "")
            .trim().slice(0, 1000),
        isOpen: has("isOpen") ? data.isOpen === true : c.isOpen !== false,
        registrationState: one(data.registrationState, REGISTRATION,
            one(c.registrationState, REGISTRATION, "open")),
        ...(cur ? {} : {createdBy: uid}),
      }};
  };
  const out = await placeClass(ref, plan, {settings, nowMs, actorUid: uid, confirm: data.confirm === true});
  if (out.needsConfirm) {
    refuse([
      ...out.helpers.map(({text, textId}) => ({code: "helpers", text, textId})),
      ...out.students.map((x) => x.reason === "expired" ?
        {code: "students", text: `${x.name}'s voucher ends before that day.`,
          textId: `Voucher ${x.name} berakhir sebelum hari itu.`} :
        {code: "students", text: `${x.name} has another class at that time.`,
          textId: `${x.name} punya kelas lain pada jam itu.`}),
    ], {students: out.students});
  }
  const past = nowMs >= tday.atMs(out.after.date, out.after.startMinutes);
  await writeAudit({action: sessionId ? "class.update" : "class.create", actorId: uid,
    actorName: latinName(profile), targetType: "session", targetId: ref.id,
    detail: classDetail(out.after) +
      (out.removed.length ? ` · ${out.removed.length} students taken off` : "") + helpersDetail(out)});
  return {ok: true, sessionId: ref.id, warnings: past && !sessionId ?
    [{code: "past", text: "This class is at a time that has already passed.",
      textId: "Waktu kelas ini sudah lewat."}] : []};
});

/**
 * 2026-12-25, admin: move ONE class (timetable or one-off) that has not
 * started. It keeps its document id, so the timetable job neither puts it
 * back nor makes it again. Bookings go along; students who cannot (another
 * booking then, or the voucher ends before) are listed first and only taken
 * off with `confirm`, and so are helper teachers who cannot (`helpers`: [{id,
 * name, text, textId}]). An app from before 2026-12-27 does not show those
 * (no `askHelpers`), so it gets their reasons as a refusal.
 * data: {sessionId, date, startMinutes, endMinutes, room, teacherId?,
 *   askHelpers?, confirm?}
 */
exports.moveSession = onCall(async (request) => {
  const {uid, profile} = await requireAdmin(request);
  const data = request.data || {};
  const {ref} = await loadSession(data.sessionId);
  const settings = await schedulingSettings();
  const nowMs = Date.now();
  let from = null;
  const out = await placeClass(ref, (cur) => {
    if (!cur) throw new HttpsError("not-found", "Session not found.");
    from = cur;
    const teacherId = String(data.teacherId || cur.teacherId || "").trim();
    if (!teacherId || teacherId.includes("/")) {
      refuse([{code: "teacher", text: "Pick a teacher.", textId: "Pilih guru."}]);
    }
    return {place: placeFrom(data, cur, {rooms: settings.rooms, nowMs}), teacherId, level: cur.level || "",
      fields: {},
      coTeacherIds: (cur.coTeacherIds || []).filter((id) => id !== teacherId)};
  }, {settings, nowMs, actorUid: uid, move: true, confirm: data.confirm === true});
  if (out.needsConfirm) {
    if (out.helpers.length && data.askHelpers !== true) {
      refuse(out.helpers.map(({text, textId}) => ({code: "teacher", text, textId})));
    }
    return out;
  }
  // The class has moved: what follows must not make the call look failed. A
  // repeated call does the bookings that were left.
  await bookPendingClassDay(ref).catch((err) => logger.error(`moveSession ${ref.id}: class day`, err));
  if (!out.changed) return {ok: true, moved: 0, removed: 0};
  await makeLeftOut(from.scheduleId, out.before.date);
  await writeAudit({action: "class.move", actorId: uid, actorName: latinName(profile),
    targetType: "session", targetId: ref.id,
    detail: `${classDetail(out.after)} · was ${placeLabel(out.before)} · ` +
      `${out.moved.length} students moved, ${out.removed.length} taken off` +
      `${from.scheduleId ? "" : " · one-off"}${helpersDetail(out)}`});
  return {ok: true, moved: out.moved.length, removed: out.removed.length};
});

/**
 * 2026-12-25: a day off counts at once for classes that exist already: they
 * wait for a teacher and the admins are told; taking the day off away brings
 * them back.
 */
exports.onTeacherDayOffWritten = onDocumentWritten(`${DAYS_OFF}/{id}`, async (event) => {
  const dataOf = (snap) => snap && snap.exists ? snap.data() || {} : null;
  const days = [event.data && event.data.before, event.data && event.data.after]
      .map(dataOf).filter(Boolean);
  const seen = new Set();
  for (const {teacherId, date} of days) {
    if (seen.has(`${teacherId}_${date}`)) continue;
    seen.add(`${teacherId}_${date}`);
    await syncDayOff(teacherId, date);
  }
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
  if (attSnap.exists && !bookingWentBack(attSnap.data())) {
    throw new HttpsError("already-exists", "Already booked.", {reason: "already"});
  }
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
      // Off the booking list: the waiting students keep their place.
      if (!sched.onBookingList(after)) return;
      // Seats that opened while it had no teacher, or was off the booking
      // list, are filled when that is over.
      const opened = (Number(after.bookedCount) || 0) < (Number(before.bookedCount) || 0) ||
        (Number(after.capacity) || 0) > (Number(before.capacity) || 0) ||
        before.status === "needs_teacher" ||
        (before.status !== "cancelled" && !sched.onBookingList(before));
      if (!opened) return;
      if (!["scheduled", "ongoing", ""].includes(after.status || "")) return;
      if (sched.startMs(after.sessionDate, after.startMinutes) <= Date.now()) return;
      await fillFromWaitlist(event.params.sessionId);
    });
