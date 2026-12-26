"use strict";

// 2026-12-25: one class on ONE date. The clash check of that date, with the
// same locks as a schedule save, for the handlers that place a single class
// (saveClass, moveSession, assignSubstitute), the change itself with the
// bookings, and the teachers' days off. Pure logic in scheduling.js.
const {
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
  activeTeacher,
  bookPendingClassDay,
  db,
  docRows,
  latinName,
  sched,
  tday,
} = require("./shared");

const ATTENDANCE = "attendance";
const DAY_MS = 24 * 60 * 60 * 1000;

/** Refuses with the reasons in both languages ({reason: 'conflict', reasons}). */
function refuse(reasons, extra = {}) {
  throw new HttpsError("failed-precondition", reasons.map((r) => r.text).join(" "),
      {reason: "conflict", reasons, ...extra});
}

const REFUSED = {
  done: {code: "done", text: "This class is closed.", textId: "Kelas ini sudah ditutup."},
  cancelled: {code: "cancelled", text: "This class is cancelled.", textId: "Kelas ini dibatalkan."},
  started: {code: "started", text: "This class has already started.",
    textId: "Kelas ini sudah dimulai."},
  past: {code: "past", text: "That time has already passed.", textId: "Waktu itu sudah lewat."},
  time: {code: "time", text: "The class must end after it starts.",
    textId: "Jam selesai harus setelah jam mulai."},
  far: {code: "date", text: "Pick a date within one year from today.",
    textId: "Pilih tanggal dalam satu tahun dari hari ini."},
};

/**
 * Date, times and room as sent; a missing one falls back to [cur]. The room is
 * one of the centre's [rooms] (spelled as on that list), none, or the one the
 * class has already; a new date is at most a year away (2026-12-27).
 */
function placeFrom(data, cur = {}, {rooms = [], nowMs = Date.now()} = {}) {
  const pick = (v, f) => v === undefined || v === null ? f : v;
  const date = String(pick(data.date, cur.sessionDate) || "").trim();
  const start = Number(pick(data.startMinutes, cur.startMinutes));
  const end = Number(pick(data.endMinutes, cur.endMinutes));
  const day = /^\d{4}-\d{2}-\d{2}$/.test(date) ? Date.parse(`${date}T00:00:00Z`) : NaN;
  if (Number.isNaN(day) || new Date(day).toISOString().slice(0, 10) !== date) {
    throw new HttpsError("invalid-argument", "date is YYYY-MM-DD.");
  }
  if (![start, end].every((n) => Number.isInteger(n) && n >= 0 && n <= 24 * 60)) {
    throw new HttpsError("invalid-argument", "startMinutes and endMinutes are minutes of the day.");
  }
  if (end <= start) refuse([REFUSED.time]);
  if (date !== cur.sessionDate && Math.abs(Date.parse(`${date}T00:00:00Z`) -
      Date.parse(`${sched.jakartaDate(nowMs)}T00:00:00Z`)) > 366 * DAY_MS) refuse([REFUSED.far]);
  const given = String(pick(data.room, cur.room) || "").trim();
  const room = given === (cur.room || "") ? given : sched.roomName(given, rooms);
  if (room && room !== cur.room && !rooms.includes(room)) {
    refuse([{code: "room", text: `${room} is not one of the centre's rooms.`,
      textId: `${room} bukan ruangan yang terdaftar.`}]);
  }
  return {date, startMinutes: start, endMinutes: end, room};
}

/** A teacher as the checks need one; availability only counts with the
 * teacher-readiness switch on. */
function personOf(id, teacher, settings) {
  return {id, teacher, name: teacher ? latinName(teacher) : "",
    availability: settings.teacherReadiness && teacher && teacher.availability ?
      teacher.availability : null};
}

/** What [sched.dateConflicts] needs of one date, in or outside a transaction. */
async function dateContext(date, settings, read = (q) => q.get()) {
  const [sessions, movedOn, weekly, off, holiday] = await Promise.all([
    read(db.collection(CLASS_SESSIONS).where("sessionDate", "==", date)),
    read(db.collection(CLASS_SESSIONS).where("standsFor", "==", date)),
    read(db.collection(SCHEDULES).where("weekday", "==", sched.weekdayOf(date))),
    read(db.collection(DAYS_OFF).where("date", "==", date)),
    read(db.collection(HOLIDAYS).doc(date)),
  ]);
  // A schedule whose class of that day is a moved one has no other then.
  const there = [...docRows(sessions), ...docRows(movedOn)];
  const schedules = sched.schedulesOn(docRows(weekly), date)
      .filter((x) => !sched.stoodInFor(there, x, date));
  // A session that moved away has its document, only not on this date.
  const own = await Promise.all(schedules.map((x) =>
    read(db.collection(CLASS_SESSIONS).doc(sched.sessionIdFor(x.id, date)))));
  const h = holiday.exists ? holiday.data() || {} : {};
  return {
    sessions: docRows(sessions),
    schedules,
    existingIds: new Set(own.filter((d) => d.exists).map((d) => d.id)),
    daysOff: new Set(docRows(off).map((x) => x.teacherId)),
    day: {name: h.name || "", closed: h.decision === "closed"},
    gapMinutes: settings.minGapMinutes,
  };
}

/**
 * Every reason why a class cannot be at [place] with [people] (the main
 * teacher first, then the helpers). [level] '' = the level is not checked.
 */
function placeReasons(id, place, people, ctx, level = "") {
  const out = [];
  people.forEach((p, i) => {
    if (activeTeacher(p.teacher)) return;
    out.push(i === 0 ?
      {code: "teacher", text: "Pick an active teacher.", textId: "Pilih guru yang aktif."} :
      {code: "teacher", text: "Every helper teacher must be an active teacher.",
        textId: "Setiap guru pendamping harus guru yang aktif."});
  });
  if (out.length) return out;
  if (people.length) {
    out.push(...sched.levelReasons(level, {name: people[0].name, levels: people[0].teacher.levels || []}));
  }
  return [...out, ...sched.dateConflicts({id, ...place, teachers: people}, ctx)];
}

/** The lock of a room, one for all its spellings; '' for no room. */
const roomLock = (room) => room ? `room_${sched.roomKey(room).replace(/\//g, "_")}` : "";

/**
 * Reads the locks of the teachers and the room (as saveSchedule does), so two
 * saves at the same moment cannot both pass the check. The returned function
 * writes them; call it after the last read.
 */
async function lockPlace(tx, teacherIds, room) {
  const keys = [...new Set([...teacherIds, ...(room ? [roomLock(room)] : [])])];
  const refs = keys.map((k) => db.collection(SCHEDULE_LOCKS).doc(k));
  const snaps = [];
  for (const r of refs) snaps.push(await tx.get(r));
  return () => refs.forEach((r, i) => tx.set(r, {
    version: (Number((snaps[i].data() || {}).version) || 0) + 1,
    updatedAt: FieldValue.serverTimestamp()}));
}

/**
 * The helpers of the class who cannot come along to [place]: no longer an
 * active teacher, a day off, another class then.
 * @return {Array<{id, name, text, textId}>} [text] says why
 */
function helpersWhoCannot(id, place, helpers, ctx) {
  const out = [];
  for (const {id: uid, name, person} of helpers) {
    if (!activeTeacher(person.teacher)) {
      const who = person.name || name;
      out.push({id: uid, name: who, text: `${who || "A helper"} is no longer an active teacher.`,
        textId: `${who || "Seorang pendamping"} bukan lagi guru yang aktif.`});
      continue;
    }
    // A closed day or a taken room is not about the helper.
    const reasons = sched.dateConflicts({id, ...place, room: "", teachers: [person]}, {...ctx, day: null});
    if (reasons.length) {
      out.push({id: uid, name: person.name, text: reasons.map((r) => r.text).join(" "),
        textId: reasons.map((r) => r.textId).join(" ")});
    }
  }
  return out;
}

const WHERE = ["date", "startMinutes", "endMinutes", "room"];
const PLACE = ["date", "startMinutes", "endMinutes", "room", "teacherId"];
/** What a teacher's check-in writes on the class. */
const CHECK_IN = ["checkInAt", "lateMinutes", "lateCheckIn"];
const placeOf = (s) => ({date: s.sessionDate || "", startMinutes: Number(s.startMinutes) || 0,
  endMinutes: Number(s.endMinutes) || 0, room: s.room || "", teacherId: s.teacherId || ""});
const samePlace = (a, b, keys = PLACE) => keys.every((k) => (a[k] || "") === (b[k] || ""));

/**
 * Creates a class ([cur] missing) or changes one that is not closed, with its
 * bookings and the notices about it, in one transaction: a change is never
 * stored without them, and a repeated call finds nothing left to change.
 * @param {Object} ref the class_sessions document
 * @param {Function} plan (cur|null) => {place, teacherId, coTeacherIds, level,
 *   fields}: where it goes and the other fields to store
 * @param {Object} opts {settings, nowMs, actorUid: not told about their own
 *   work, move: true for moveSession, confirm: take the students and the
 *   helper teachers off who cannot come along}
 * @return {Promise<Object>} {needsConfirm, students, helpers} when nothing was
 *   changed, else {before, after, changed, moved, removed, waiting}
 */
async function placeClass(ref, plan, {settings, nowMs, actorUid = "", move = false, confirm = false}) {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const cur = snap.exists ? snap.data() || {} : null;
    if (cur) {
      const st = tday.effectiveStatus(cur, nowMs);
      if (st === "done" || cur.isConcluded === true) refuse([REFUSED.done]);
      if (st === "cancelled") refuse([REFUSED.cancelled]);
    }
    const {place, teacherId, coTeacherIds, level, fields} = plan(cur);
    // Back where it came from: the helpers it was moved without come back too.
    const before = cur ? placeOf(cur) : null;
    const origin = (move && cur && cur.movedFrom) || {};
    const back = before && !samePlace(before, place, WHERE) && samePlace(origin, place, WHERE) ?
      (origin.coTeacherIds || []).filter((id) => id !== teacherId && !coTeacherIds.includes(id)) : [];
    let helpers = [...coTeacherIds, ...back];
    let ids = [teacherId, ...helpers].filter(Boolean);
    const target = {...place, teacherId};
    const newHelpers = JSON.stringify(coTeacherIds) !== JSON.stringify((cur || {}).coTeacherIds || []);
    const placeChanged = !cur || !samePlace(before, target);
    const changed = placeChanged || newHelpers;
    const retimed = !cur || ["date", "startMinutes", "endMinutes"].some((k) => before[k] !== target[k]);
    if (cur && changed) {
      if (nowMs >= tday.atMs(before.date, before.startMinutes)) refuse([REFUSED.started]);
      if (nowMs >= tday.atMs(place.date, place.startMinutes)) refuse([REFUSED.past]);
    }
    const read = (q) => tx.get(q);
    const bump = changed ? await lockPlace(tx, ids, place.room) : null;
    let people = [];
    for (const id of ids) {
      const t = await tx.get(db.collection(USERS).doc(id));
      people.push(personOf(id, t.exists ? t.data() || {} : null, settings));
    }
    let day = null;
    let left = [];
    let schedule = null;
    const newTeacher = !cur || before.teacherId !== teacherId;
    if (changed) {
      const ctx = await dateContext(place.date, settings, read);
      // 2026-12-27: a helper the class already has does not hold it back: the
      // admin sees who cannot come and may go on without them.
      const old = (cur || {}).coTeacherIds || [];
      const cannot = helpersWhoCannot(ref.id, place, people.slice(1)
          .filter((p) => old.includes(p.id) || back.includes(p.id))
          .map((p) => ({id: p.id, person: p, name: ((cur || {}).coTeacherNames || [])[old.indexOf(p.id)] || ""})),
      ctx);
      left = cannot.filter((h) => !back.includes(h.id));
      const out = new Set(cannot.map((h) => h.id));
      people = people.filter((p) => !out.has(p.id));
      ids = ids.filter((id) => !out.has(id));
      helpers = helpers.filter((id) => !out.has(id));
      const reasons = placeReasons(ref.id, place, people, ctx,
          newTeacher || (cur.level || "") !== level ? level : "");
      if (reasons.length) refuse(reasons);
      day = ctx.day;
      if (move && cur.moved === true && cur.scheduleId) {
        const w = await tx.get(db.collection(SCHEDULES).doc(cur.scheduleId));
        schedule = w.exists ? {id: w.id, ...(w.data() || {})} : null;
      }
    }

    // The bookings: who cannot come along to the new time?
    const atts = cur ? (await tx.get(db.collection(ATTENDANCE).where("sessionId", "==", ref.id))).docs : [];
    const waits = cur ? (await tx.get(db.collection(WAITLIST).where("sessionId", "==", ref.id))).docs : [];
    const moved = [];
    const removed = [];
    const to = {sessionDate: place.date, startMinutes: place.startMinutes, endMinutes: place.endMinutes};
    for (const d of atts) {
      const a = d.data() || {};
      const inClass = (a.booked === true || a.attended === true) && a.status !== "cancelled";
      if (!inClass) continue;
      const row = {ref: d.ref, id: a.studentId || "", name: a.studentName || a.studentId || ""};
      let problem = null;
      if (retimed && a.booked === true && a.studentId) {
        row.term = a.classTermId ? await tx.get(db.collection(CLASS_TERMS).doc(a.classTermId)) : null;
        const others = (await tx.get(db.collection(ATTENDANCE).where("studentId", "==", a.studentId)
            .where("booked", "==", true))).docs.map((x) => x.data() || {})
            .filter((x) => x.sessionId !== ref.id && x.status !== "cancelled");
        problem = sched.cannotComeAlong(to, row.term && row.term.exists ? row.term.data() : null, others);
      }
      if (problem) removed.push({...row, reason: problem});
      else moved.push(row);
    }
    if ((removed.length || left.length) && !confirm) {
      return {needsConfirm: true, helpers: left,
        students: removed.map(({id, name, reason}) => ({id, name, reason}))};
    }
    const names = people.map((p) => p.name);
    const title = fields.sessionTitle || (cur || {}).sessionTitle || "";
    const result = {
      changed, placeChanged, moved, removed, helpersLeft: left,
      waiting: waits.map((w) => (w.data() || {}).studentId).filter(Boolean),
      before: cur ? {...before, teachers: sched.teachersOf(cur)} : null,
      after: {...target, title, teachers: ids, teacherNames: names.filter(Boolean)},
    };
    // A class written down afterwards rings nobody.
    const notices = nowMs >= tday.atMs(place.date, place.startMinutes) ? [] :
      await changeNotices(result, actorUid, (id) => tx.get(db.collection(USERS).doc(id)));

    // From here on only writes.
    if (bump) bump();
    for (const n of notices) {
      tx.set(db.collection(NOTIFICATIONS).doc(), {...n, createdAt: FieldValue.serverTimestamp()});
    }
    const patch = {...fields, sessionDate: place.date, startMinutes: place.startMinutes,
      endMinutes: place.endMinutes, room: place.room, teacherId, teacherName: names[0] || "",
      coTeacherIds: helpers, coTeacherNames: names.slice(1), updatedAt: FieldValue.serverTimestamp()};
    if (!cur) {
      tx.set(ref, {...patch, status: "scheduled", isConcluded: false, bookedCount: 0,
        ...(day.name ? {holiday: day.name} : {}), createdAt: FieldValue.serverTimestamp()});
    } else {
      if (changed) {
        patch.holiday = day.name || FieldValue.delete();
        patch.reminderSentAt = FieldValue.delete();
        patch.minStudentsCheckedAt = FieldValue.delete();
        // The check found the teacher free, so a waiting class has one again.
        // A teacher who checked in early did so for the old time.
        const again = retimed || newTeacher;
        patch.status = cur.checkInAt && !again ? "ongoing" : "scheduled";
        if (again) for (const k of CHECK_IN) patch[k] = FieldValue.delete();
        patch.needsTeacherReason = FieldValue.delete();
      }
      if (move && changed) {
        // Back at the place it came from = an ordinary class again, with its
        // own teacher or with a substitute for that teacher.
        // Not when the schedule left that day since: it stays a moved class.
        const from = cur.movedFrom || {...before, teacherId: cur.substituteFor || before.teacherId};
        const home = samePlace(from, target, WHERE) && [teacherId, cur.substituteFor].includes(from.teacherId) &&
          (!schedule || sched.sessionDates(schedule, from.date, 1).length > 0);
        patch.moved = home ? FieldValue.delete() : true;
        patch.movedFrom = home ? FieldValue.delete() :
          {...from, ...(left.length ? {coTeacherIds: from.coTeacherIds || cur.coTeacherIds} : {})};
        // It was the schedule's class of a day (the generator wrote it down, or
        // did not run yet): that day gets no other one for it.
        const day = schedule ? sched.dayStoodFor({...cur, scheduleId: schedule.id}, schedule) : "";
        if (home) patch.standsFor = FieldValue.delete();
        else if (day || cur.standsFor) patch.standsFor = day || FieldValue.delete();
        patch.scheduleChanged = FieldValue.delete();
      }
      if (cur.substituteFor && cur.substituteFor === teacherId) patch.substituteFor = FieldValue.delete();
      if (removed.length) {
        patch.bookedCount = Math.max(0, (Number(cur.bookedCount) || 0) - removed.length);
      }
      tx.update(ref, patch);
    }
    const gone = new Set(removed.map((r) => r.ref.path));
    for (const d of atts) {
      if (gone.has(d.ref.path)) continue;
      tx.update(d.ref, {...to, teacherId, sessionTitle: title});
    }
    for (const w of waits) {
      tx.update(w.ref, {sessionDate: place.date, startMinutes: place.startMinutes, sessionTitle: title});
    }
    // As cancelBooking: the record goes, so the student may book it again.
    for (const r of removed) {
      tx.delete(r.ref);
      if (r.term && r.term.exists && (Number((r.term.data() || {}).sessionsBooked) || 0) > 0) {
        tx.update(r.term.ref, {sessionsBooked: FieldValue.increment(-1)});
      }
    }
    return result;
  });
}

/** `Monday 28 Dec 2026 16:00–17:30, Main`. */
function placeLabel(p, indonesian = false) {
  return `${sched.dateLabel(p.date, indonesian)} ` +
    `${sched.clock(p.startMinutes)}–${sched.clock(p.endMinutes)}${p.room ? `, ${p.room}` : ""}`;
}

const WHY_REMOVED = {
  overlap: ["There is another class at that time.", "Ada kelas lain pada jam itu."],
  expired: ["The voucher ends before that day.", "Voucher berakhir sebelum hari itu."],
};

/**
 * The notices about a class that [placeClass] makes or changes: for the
 * teachers (new, gone, still there), the students who come along or wait for
 * a seat, those taken off, and their linked parents. Not the one who did it.
 * [readUser] reads a profile inside the transaction.
 */
async function changeNotices(result, actorUid, readUser) {
  const {before, after, moved, removed, waiting} = result;
  if (!result.changed) return [];
  const out = [];
  const add = (forRole, userId, text) => userId && userId !== actorUid &&
    out.push({kind: "session", ...text, forRole, userId, read: false,
      targetRoute: forRole === "teacher" ? "/teacher/schedule" : `/${forRole}`});
  const [now, nowId] = [placeLabel(after), placeLabel(after, true)];
  const was = before ? placeLabel(before) : "";
  const wasId = before ? placeLabel(before, true) : "";
  const newTeacher = before && before.teacherId !== after.teacherId;
  const [who, whoId] = newTeacher && after.teacherNames[0] ?
    [` Teacher: ${after.teacherNames[0]}.`, ` Guru: ${after.teacherNames[0]}.`] : ["", ""];
  const shift = {title: was === now ? "Class changed" : "Class moved",
    titleId: was === now ? "Kelas berubah" : "Kelas dipindah",
    body: was === now ? `${after.title}: ${now}.${who}` : `${after.title}: was ${was}; now ${now}.${who}`,
    bodyId: was === now ? `${after.title}: ${nowId}.${whoId}` :
      `${after.title}: dulu ${wasId}; sekarang ${nowId}.${whoId}`};
  const old = before ? before.teachers : [];
  for (const uid of new Set([...after.teachers, ...old])) {
    if (!old.includes(uid)) {
      add("teacher", uid, {title: "New class for you", titleId: "Kelas baru untuk Anda",
        body: `${after.title}: ${now}.`, bodyId: `${after.title}: ${nowId}.`});
    } else if (!after.teachers.includes(uid)) {
      add("teacher", uid, {title: "No longer your class", titleId: "Bukan kelas Anda lagi",
        body: `${after.title} (${was}) is taught by ${after.teacherNames.join(", ")}.`,
        bodyId: `${after.title} (${wasId}) diajar oleh ${after.teacherNames.join(", ")}.`});
    } else if (result.placeChanged) {
      add("teacher", uid, shift);
    }
  }
  if (before && result.placeChanged) {
    const students = [
      ...[...new Set([...moved.map((r) => r.id), ...waiting])].map((id) => ({id, text: shift})),
      ...removed.map((r) => ({id: r.id, text: {title: "Class moved without you",
        titleId: "Kelas dipindah tanpa Anda",
        body: `${after.title} moved to ${now}. ${WHY_REMOVED[r.reason][0]} ` +
          "The session is back; book another class.",
        bodyId: `${after.title} dipindah ke ${nowId}. ${WHY_REMOVED[r.reason][1]} ` +
          "Sesinya kembali; pesan kelas lain."}})),
    ].filter((x) => x.id);
    for (const {id, text} of students) {
      add("student", id, text);
      const snap = await readUser(id);
      const u = snap.exists ? snap.data() || {} : {};
      const child = latinName(u) || "Student";
      add("parent", u.linkedParentUid, {...text,
        ...(text === shift ? {} : {title: "Class moved without your child",
          titleId: "Kelas dipindah tanpa anak Anda"}),
        body: `${child}: ${text.body}`, bodyId: `${child}: ${text.bodyId}`});
    }
  }
  return out;
}

/** Stores notices (each carries its texts, role and route). */
async function writeNotices(list) {
  if (!list.length) return;
  const batch = db.batch();
  for (const n of list) {
    batch.set(db.collection(NOTIFICATIONS).doc(), {...n, createdAt: FieldValue.serverTimestamp()});
  }
  await batch.commit();
}

/**
 * Makes the sessions of [teacherId] on [date] follow the teacher's days off
 * as they are now, so it may run twice or late. Off: a class that has not
 * started waits for a teacher (its bookings stay) and the admins are told
 * once. No longer off: a class still waiting for that reason runs again, also
 * one of a past day (the teacher came after all), so it can be closed.
 */
async function syncDayOff(teacherId, date, nowMs = Date.now()) {
  if (!teacherId || !/^\d{4}-\d{2}-\d{2}$/.test(String(date || ""))) return {waiting: 0, back: 0};
  const offQuery = db.collection(DAYS_OFF).where("teacherId", "==", teacherId).where("date", "==", date);
  const snap = await db.collection(CLASS_SESSIONS).where("teacherId", "==", teacherId)
      .where("sessionDate", "==", date).get();
  const waiting = [];
  let back = 0;
  for (const d of snap.docs) {
    const res = await db.runTransaction(async (tx) => {
      const [cur, off] = [(await tx.get(d.ref)).data() || {}, !(await tx.get(offQuery)).empty];
      if (cur.teacherId !== teacherId || cur.sessionDate !== date || cur.isConcluded === true) return "";
      if (off && tday.effectiveStatus(cur, nowMs) === "scheduled") {
        tx.update(d.ref, {status: "needs_teacher", needsTeacherReason: "day_off",
          updatedAt: FieldValue.serverTimestamp()});
        return "waiting";
      }
      // Sessions made before 2026-12-25 have no reason; it was always this one.
      if (!off && cur.status === "needs_teacher" && (cur.needsTeacherReason || "day_off") === "day_off") {
        tx.update(d.ref, {status: "scheduled", needsTeacherReason: FieldValue.delete(),
          updatedAt: FieldValue.serverTimestamp()});
        return "back";
      }
      return "";
    });
    if (res === "waiting") waiting.push(d.data() || {});
    if (res === "back") {
      back += 1;
      await bookPendingClassDay(d.ref, nowMs);
    }
  }
  if (waiting.length) {
    const t = await db.collection(USERS).doc(teacherId).get();
    const name = (t.exists && latinName(t.data() || {})) || waiting[0].teacherName || "";
    const list = waiting.sort((a, b) => a.startMinutes - b.startMinutes)
        .map((s) => `${s.sessionTitle || "Class"} ${sched.clock(s.startMinutes)}`).join(", ");
    await writeNotices([{kind: "session", title: "Substitute teacher needed",
      titleId: "Perlu guru pengganti",
      body: `${name || "A teacher"} has a day off on ${sched.dateLabel(date)}: ${list}.`,
      bodyId: `${name || "Seorang guru"} libur pada ${sched.dateLabel(date, true)}: ${list}.`,
      forRole: "admin", userId: "", targetRoute: "/admin/timetable", read: false}]);
  }
  return {waiting: waiting.length, back};
}

module.exports = {
  CHECK_IN,
  refuse,
  placeFrom,
  personOf,
  dateContext,
  placeReasons,
  lockPlace,
  roomLock,
  placeClass,
  placeLabel,
  writeNotices,
  syncDayOff,
};
