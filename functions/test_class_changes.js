"use strict";
// Run with: node functions/test_class_changes.js
// 2026-12-25: one-off classes, moved classes, substitutes, days off and the
// notices of a schedule save, through the functions themselves, on the
// in-memory Firestore. With FIRESTORE_EMULATOR_HOST set the same checks run on
// a real Firestore emulator, plus two saves at the same moment.
const assert = require("node:assert/strict");

const PROJECT = "demo-classes";
process.env.GCLOUD_PROJECT = PROJECT;
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: PROJECT});
const HOST = process.env.FIRESTORE_EMULATOR_HOST;
const memory = require("./fixtures/memory_firestore");
const uninstall = HOST ? () => {} : memory.installFirestore();
const fns = require("./index");
const {db, generateSessionsNow, sched, tday, teachingDayPass} = require("./shared");
uninstall();

const call = (name, uid, data) => fns[name].run({auth: {uid}, data, rawRequest: {}});
const put = (path, data) => db.doc(path).set(data);
const read = async (path) => (await db.doc(path).get()).data();
const rows = async (col) => (await db.collection(col).get()).docs.map((d) => ({id: d.id, ...d.data()}));
const clear = async (col) => Promise.all((await db.collection(col).get()).docs.map((d) => d.ref.delete()));
const conflict = (...codes) => (e) => {
  assert.equal(e.code, "failed-precondition", e.stack);
  assert.equal(e.details.reason, "conflict", e.stack);
  assert.deepEqual(e.details.reasons.map((r) => r.code), codes, JSON.stringify(e.details.reasons));
  for (const r of e.details.reasons) assert.ok(r.text && r.textId && r.text !== r.textId, r.code);
  return true;
};
/** The notices since the last call, as `role:user title`. */
async function told() {
  const list = await rows("notifications");
  await clear("notifications");
  for (const n of list) assert.ok(n.titleId && n.bodyId && n.read === false && n.createdAt, JSON.stringify(n));
  told.last = list;
  return list.map((n) => `${n.forRole}:${n.userId} ${n.title}`).sort();
}

const today = sched.jakartaDate(Date.now());
const D = sched.addDays(today, 3); // the weekly class meets here
const E = sched.addDays(today, 4);
const F = sched.addDays(today, 5);
const sid = sched.sessionIdFor("sch1", D);
const S = `class_sessions/${sid}`;
const weekly = {className: "Kelas A", weekday: sched.weekdayOf(D), startMinutes: 960, endMinutes: 1050,
  room: "Main", teacherId: "t1", teacherName: "Guru Satu", coTeacherIds: ["t3"], coTeacherNames: ["Guru Tiga"],
  capacity: 8, level: "", validFrom: "", validTo: "", active: true, status: "confirmed"};

async function seed() {
  if (HOST) {
    await fetch(`http://${HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, {method: "DELETE"});
  } else {
    memory.store.clear();
  }
  await put("users/a1", {role: "admin", name: "Admin Satu"});
  await put("users/t1", {role: "teacher", nameIndonesian: "Guru Satu"});
  await put("users/t2", {role: "teacher", nameIndonesian: "Guru Dua"});
  await put("users/t3", {role: "teacher", nameIndonesian: "Guru Tiga"});
  await put("users/t4", {role: "teacher", nameIndonesian: "Guru Empat", levels: ["HSK 1"]});
  await put("users/t9", {role: "teacher", nameIndonesian: "Guru Lama", active: false});
  await put("users/p1", {role: "parent", studentIds: ["s1"]});
  for (const [id, name] of [["s1", "Rina"], ["s2", "Budi"], ["s3", "Citra"]]) {
    await put(`users/${id}`, {role: "student", nameIndonesian: name, status: "active",
      ...(id === "s1" ? {linkedParentUid: "p1"} : {})});
    await put(`student_class_terms/v_${id}`, {studentId: id, status: "active", sessionsRemaining: 5,
      sessionsBooked: 0, sessionsUsed: 0, deadlineDate: ""});
  }
  await put("schedules/sch1", weekly);
  await generateSessionsNow({});
  await clear("notifications");
}
const {bookClassDayForStudent, bookSessionTx} = require("./shared");
const book = (student, id) => bookSessionTx(student, id, Date.now(), "class_day");
const oneOff = {title: "Kelas Ekstra", date: E, startMinutes: 600, endMinutes: 690, room: "Main", capacity: 4,
  teacherId: "t1"};
const move = {sessionId: sid, date: E, startMinutes: 600, endMinutes: 690, room: "Sub Room"};

async function classes() {
  await seed();
  // A new one-off class: found and booked like a timetable class.
  const made = await call("saveClass", "a1", {...oneOff, coTeacherIds: ["t3", "t1"], description: " Ujian "});
  assert.deepEqual([made.ok, made.warnings], [true, []]);
  const path = `class_sessions/${made.sessionId}`;
  const c = await read(path);
  const {createdAt, updatedAt, ...rest} = c;
  assert.ok(createdAt && updatedAt);
  assert.deepEqual(rest, {scheduleId: "", oneOff: true, generated: true, capacity: 4, level: "",
    sessionTitle: "Kelas Ekstra", mode: "offline", description: "Ujian", isOpen: true, registrationState: "open",
    createdBy: "a1", sessionDate: E, startMinutes: 600, endMinutes: 690, room: "Main", teacherId: "t1",
    teacherName: "Guru Satu", coTeacherIds: ["t3"], coTeacherNames: ["Guru Tiga"], status: "scheduled",
    isConcluded: false, bookedCount: 0});
  assert.deepEqual(await told(), ["teacher:t1 New class for you", "teacher:t3 New class for you"]);
  assert.equal(told.last[0].targetRoute, "/teacher/schedule");
  const audit = await rows("audit_logs");
  assert.equal(audit[0].action, "class.create");
  await book("s1", made.sessionId);
  await clear("notifications");

  // Clashes: the teacher, the helper, the room; the weekly class on its day.
  await assert.rejects(call("saveClass", "a1", {...oneOff, startMinutes: 660, endMinutes: 720}),
      conflict("teacher", "room"));
  await assert.rejects(call("saveClass", "a1", {...oneOff, teacherId: "t3", room: "Sub Room"}), conflict("teacher"));
  await assert.rejects(call("saveClass", "a1", {...oneOff, date: D, startMinutes: 1000, endMinutes: 1060,
    teacherId: "t2"}), conflict("room"));
  const later = sched.addDays(D, 21); // no session made yet: the schedule itself counts
  await assert.rejects(call("saveClass", "a1", {...oneOff, date: later, startMinutes: 1000, endMinutes: 1060,
    room: "Sub Room"}), conflict("teacher"));
  assert.equal((await rows("class_sessions")).filter((x) => x.oneOff).length, 1, "a refused class is not stored");
  await assert.rejects(call("saveClass", "a1", {...oneOff, teacherId: "t9", date: F}), conflict("teacher"));
  await assert.rejects(call("saveClass", "a1", {...oneOff, teacherId: "t4", level: "HSK 5", date: F}),
      conflict("level"));
  await assert.rejects(call("saveClass", "a1", {...oneOff, endMinutes: 600}), conflict("time"));
  await assert.rejects(call("saveClass", "a1", {...oneOff, date: "2027-02-31"}), {code: "invalid-argument"});
  await put(`holidays/${F}`, {date: F, name: "Libur Contoh", decision: "closed"});
  await assert.rejects(call("saveClass", "a1", {...oneOff, date: F}), conflict("closed"));
  await clear("holidays");
  await put("teacher_days_off/x", {teacherId: "t3", date: F});
  await assert.rejects(call("saveClass", "a1", {...oneOff, date: F, coTeacherIds: ["t3"]}), conflict("day_off"));
  // 2026-12-27: seats, rooms, dates and helpers within limits.
  await assert.rejects(call("saveClass", "a1", {...oneOff, capacity: 201}), conflict("capacity"));
  await assert.rejects(call("saveClass", "a1", {...oneOff, room: "Kebun"}), conflict("room"));
  await assert.rejects(call("saveClass", "a1", {...oneOff, room: " main ", teacherId: "t2"}), conflict("room"));
  for (const days of [-400, 400]) {
    await assert.rejects(call("saveClass", "a1", {...oneOff, date: sched.addDays(today, days)}), conflict("date"));
  }
  await assert.rejects(call("saveClass", "t2", {...oneOff, room: "Sub Room", coTeacherIds: ["t4"]}),
      conflict("helper"));
  await clear("teacher_days_off");
  // The gap and the availability of the admin's rules.
  await put("settings/scheduling", {minGapMinutes: 15});
  await assert.rejects(call("saveClass", "a1", {...oneOff, startMinutes: 700, endMinutes: 750, room: "Sub Room"}),
      conflict("teacher"));
  await put("settings/scheduling", {teacherReadiness: true});
  await db.doc("users/t2").update({availability: {[sched.weekdayOf(E)]: [{startMinutes: 600, endMinutes: 720}]}});
  await assert.rejects(call("saveClass", "a1", {...oneOff, teacherId: "t2", room: "Sub Room", startMinutes: 700,
    endMinutes: 750}), conflict("availability"));
  await clear("settings");

  // A teacher: their own classes only, always under their own name.
  const own = await call("saveClass", "t2", {...oneOff, teacherId: "t1", room: "Sub Room", bookable: false});
  assert.deepEqual([(await read(`class_sessions/${own.sessionId}`)).teacherId,
    (await read(`class_sessions/${own.sessionId}`)).generated], ["t2", false]);
  assert.deepEqual(await told(), [], "a teacher is not told about their own work");
  await assert.rejects(call("saveClass", "t2", {sessionId: made.sessionId, title: "x"}), {code: "permission-denied"});
  await assert.rejects(call("saveClass", "s1", oneOff), {code: "permission-denied"});
  await assert.rejects(call("saveClass", "a1", {sessionId: sid, title: "x"}), conflict("timetable"));

  // An edit: only the title = no notice; another time takes the booking along.
  await call("saveClass", "a1", {sessionId: made.sessionId, title: "Kelas Baru"});
  assert.deepEqual(await told(), []);
  assert.equal((await read(path)).room, "Main", "a missing field stays");
  assert.equal((await read(`attendance/${made.sessionId}_s1`)).sessionTitle, "Kelas Baru");
  await call("saveClass", "a1", {sessionId: made.sessionId, startMinutes: 720, endMinutes: 810});
  assert.deepEqual(await told(), ["parent:p1 Class moved", "student:s1 Class moved", "teacher:t1 Class moved",
    "teacher:t3 Class moved"]);
  assert.equal((await read(`attendance/${made.sessionId}_s1`)).startMinutes, 720);
  assert.equal((await read(path)).moved, undefined);
  await assert.rejects(call("saveClass", "a1", {sessionId: made.sessionId, capacity: 0}), conflict("capacity"));
  // A booked student who cannot come: refused by name, unless confirmed.
  await book("s1", sid);
  await clear("notifications");
  const onD = {sessionId: made.sessionId, date: D, startMinutes: 1000, endMinutes: 1080, room: "Sub Room",
    teacherId: "t2", coTeacherIds: []};
  await assert.rejects(call("saveClass", "a1", onD), conflict("students"));
  await call("saveClass", "a1", {...onD, confirm: true});
  assert.equal(await read(`attendance/${made.sessionId}_s1`), undefined);
  assert.equal((await read("student_class_terms/v_s1")).sessionsBooked, 1, "the other booking stays");
  assert.deepEqual(await told(), ["parent:p1 Class moved without your child", "student:s1 Class moved without you",
    "teacher:t1 No longer your class", "teacher:t2 New class for you", "teacher:t3 No longer your class"]);

  // Written down afterwards: allowed, with a warning, nobody is rung; and a
  // class that has started keeps its time.
  const past = await call("saveClass", "a1", {...oneOff, date: sched.addDays(today, -1), room: ""});
  assert.deepEqual(past.warnings.map((w) => w.code), ["past"]);
  assert.deepEqual(await told(), []);
  await assert.rejects(call("saveClass", "a1", {sessionId: past.sessionId, startMinutes: 610}), conflict("started"));
  await call("saveClass", "a1", {sessionId: past.sessionId, title: "Catatan"});
  await db.doc(`class_sessions/${past.sessionId}`).update({status: "done", isConcluded: true});
  await assert.rejects(call("saveClass", "a1", {sessionId: past.sessionId, title: "x"}), conflict("done"));
}

async function moves() {
  await seed();
  await book("s1", sid);
  await book("s2", sid);
  await put(`waitlist/${sid}_s3`, {sessionId: sid, studentId: "s3", sessionDate: D, startMinutes: 960,
    sessionTitle: "Kelas A"});
  await db.doc(S).update({reminderSentAt: "x", minStudentsCheckedAt: "x", scheduleChanged: true});
  await clear("notifications");
  await assert.rejects(call("moveSession", "t1", move), {code: "permission-denied"});
  await assert.rejects(call("moveSession", "a1", {...move, date: sched.addDays(today, -1)}), conflict("past"));

  // Nothing changed = nothing written, nobody told.
  assert.deepEqual(await call("moveSession", "a1", {sessionId: sid, date: D, startMinutes: 960, endMinutes: 1050,
    room: "Main"}), {ok: true, moved: 0, removed: 0});
  assert.deepEqual(await told(), []);

  assert.deepEqual(await call("moveSession", "a1", move), {ok: true, moved: 2, removed: 0});
  let s = await read(S);
  assert.deepEqual([s.sessionDate, s.startMinutes, s.endMinutes, s.room, s.teacherId, s.moved, s.bookedCount,
    s.scheduleId, s.status], [E, 600, 690, "Sub Room", "t1", true, 2, "sch1", "scheduled"]);
  assert.deepEqual(s.movedFrom, {date: D, startMinutes: 960, endMinutes: 1050, room: "Main", teacherId: "t1"});
  for (const k of ["reminderSentAt", "minStudentsCheckedAt", "scheduleChanged"]) assert.equal(s[k], undefined, k);
  const a = await read(`attendance/${sid}_s1`);
  assert.deepEqual([a.sessionDate, a.startMinutes, a.endMinutes, a.booked], [E, 600, 690, true]);
  assert.equal((await read(`waitlist/${sid}_s3`)).sessionDate, E);
  assert.deepEqual(await told(), ["parent:p1 Class moved", "student:s1 Class moved", "student:s2 Class moved",
    "student:s3 Class moved", "teacher:t1 Class moved", "teacher:t3 Class moved"]);
  assert.match(told.last.find((n) => n.userId === "s1").body, /^Kelas A: was \w+ .* 16:00–17:30, Main; now .* 10:00–11:30, Sub Room\.$/);

  // The timetable job neither puts it back nor makes it again; its old place
  // is free, its new place is taken.
  const count = (await rows("class_sessions")).length;
  await db.doc("schedules/sch1").update({className: "Kelas A2"});
  const empty = async (gone) => {
    await db.doc(S).update({bookedCount: gone ? 0 : 2});
    for (const x of ["s1", "s2"]) await db.doc(`attendance/${sid}_${x}`).update({booked: !gone});
  };
  await empty(true);
  await generateSessionsNow({});
  s = await read(S);
  assert.deepEqual([s.sessionTitle, s.sessionDate, s.startMinutes, s.room, s.moved], ["Kelas A2", E, 600, "Sub Room", true],
      "the name follows, the place stays");
  assert.equal((await rows("class_sessions")).length, count);
  await empty(false);
  await assert.rejects(call("saveClass", "a1", {...oneOff}), conflict("teacher"));
  await call("saveClass", "a1", {...oneOff, date: D, startMinutes: 960, endMinutes: 1050});
  // A weekly schedule sees the moved class too.
  const clash = await call("checkScheduleConflict", "a1", {...weekly, id: "", className: "Kelas B",
    weekday: sched.weekdayOf(E), startMinutes: 600, endMinutes: 690, teacherId: "t2", coTeacherIds: [],
    room: "Sub Room"});
  assert.deepEqual(clash.reasons.map((r) => r.code), ["room"]);
  await clear("notifications");

  // Another booking then, a voucher that ends: first asked, then taken off.
  const other = await call("saveClass", "a1", {...oneOff, title: "Lain", date: F, teacherId: "t2"});
  await book("s1", other.sessionId);
  await db.doc("student_class_terms/v_s2").update({deadlineDate: E});
  await clear("notifications");
  const onF = {...move, date: F, startMinutes: 660, endMinutes: 750};
  const before = JSON.stringify(await rows("class_sessions"));
  assert.deepEqual(await call("moveSession", "a1", onF), {needsConfirm: true, helpers: [], students: [
    {id: "s1", name: "Rina", reason: "overlap"}, {id: "s2", name: "Budi", reason: "expired"}]});
  assert.equal(JSON.stringify(await rows("class_sessions")), before);
  assert.deepEqual(await told(), []);
  assert.deepEqual(await call("moveSession", "a1", {...onF, confirm: true}), {ok: true, moved: 0, removed: 2});
  s = await read(S);
  assert.deepEqual([s.bookedCount, s.sessionDate, s.movedFrom.date], [0, F, D]);
  assert.equal(await read(`attendance/${sid}_s1`), undefined);
  assert.equal((await read("student_class_terms/v_s1")).sessionsBooked, 1, "Lain is still booked");
  assert.equal((await read("student_class_terms/v_s2")).sessionsBooked, 0);
  await told();
  assert.match(told.last.find((n) => n.userId === "s2").body, /voucher ends before that day.*session is back/);

  // Another teacher; then back home = an ordinary class again.
  await call("moveSession", "a1", {...onF, teacherId: "t3"});
  s = await read(S);
  assert.deepEqual([s.teacherId, s.coTeacherIds, s.moved], ["t3", [], true], "the helper takes it over");
  assert.deepEqual(await told(), ["student:s3 Class changed", "teacher:t1 No longer your class",
    "teacher:t3 Class changed"]);
  await clear("class_sessions");
  await generateSessionsNow({});
  await call("moveSession", "a1", move);
  await call("moveSession", "a1", {...move, date: D, startMinutes: 960, endMinutes: 1050, room: "Main"});
  s = await read(S);
  assert.deepEqual([s.moved, s.movedFrom, s.sessionDate], [undefined, undefined, D]);

  // Also when a substitute had it: back with its own teacher, or with the
  // substitute. With anybody else it is still a moved class.
  const home = {...move, date: D, startMinutes: 960, endMinutes: 1050, room: "Main"};
  for (const [teacherId, substituteFor, moved] of [["t1", undefined, undefined], ["t2", "t1", undefined],
    ["t5", undefined, true]]) {
    await seed();
    await put("users/t5", {role: "teacher", nameIndonesian: "Guru Lima"});
    if (teacherId !== "t5") await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
    await call("moveSession", "a1", move);
    await call("moveSession", "a1", {...home, teacherId});
    s = await read(S);
    assert.deepEqual([s.sessionDate, s.teacherId, s.substituteFor, s.moved], [D, teacherId, substituteFor, moved]);
  }

  // Started, done and cancelled classes stay where they are.
  await db.doc(S).update({status: "cancelled"});
  await assert.rejects(call("moveSession", "a1", move), conflict("cancelled"));
  await db.doc(S).update({status: "scheduled", sessionDate: sched.addDays(today, -1)});
  await assert.rejects(call("moveSession", "a1", move), conflict("started"));

  // The class moved first, the schedule moved to the same time after: one class.
  await seed();
  await call("moveSession", "a1", {...move, startMinutes: 960, endMinutes: 1050, room: "Main"});
  await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday: sched.weekdayOf(E)});
  assert.deepEqual((await rows("class_sessions")).filter((x) => x.sessionDate === E).map((x) => x.id), [sid]);
}

/** 2026-12-27, the PLAN chat's review of v0.1.111, points E and G. */
async function reviewPoints() {
  const save = (more) => call("saveSchedule", "a1", {...weekly, id: "sch1", ...more});
  // E. A class moved onto another day of its own schedule, with another
  // teacher and room: that day still gets its ordinary class and bookings.
  const later = sched.addDays(D, 7);
  const L = `class_sessions/${sched.sessionIdFor("sch1", later)}`;
  const onLater = {...move, date: later, startMinutes: 960, endMinutes: 1050, teacherId: "t2"};
  const apart = async () => {
    await seed();
    await db.doc("schedules/sch1").update({coTeacherIds: [], coTeacherNames: []});
    await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
    await db.doc(L).delete();
    await db.doc(S).update({coTeacherIds: [], coTeacherNames: []});
    await clear("schedule_locks");
  };
  await apart();
  await call("moveSession", "a1", onLater);
  let r = await generateSessionsNow({});
  assert.deepEqual([r.created, r.kept], [1, []]);
  assert.deepEqual([(await read(L)).teacherId, (await read(L)).room, (await read(L)).bookedCount], ["t1", "Main", 1]);
  assert.deepEqual([(await read(S)).sessionDate, (await read(S)).teacherId], [later, "t2"], "the moved one stays");
  // The same teacher: it cannot be made. The admins hear why, once.
  await apart();
  await call("moveSession", "a1", {...onLater, startMinutes: 600, endMinutes: 690, teacherId: "t1"});
  await clear("notifications");
  r = await save({startMinutes: 600, endMinutes: 690, coTeacherIds: []});
  assert.equal(await read(L), undefined);
  assert.deepEqual(r.warnings.map((w) => [w.code, w.date]), [["kept", later]]);
  assert.match(r.warnings[0].text, /is not made\. Guru Satu already teaches Kelas A/);
  assert.match(r.warnings[0].textId, /tidak dibuat\. Guru Satu sudah mengajar/);
  await generateSessionsNow({});
  assert.deepEqual((await told()).filter((n) => n.startsWith("admin")), ["admin: A weekly class was not made"]);

  // A helper who cannot come: named first, then left off; an app from before
  // gets the refusal it knows.
  await seed();
  await put("teacher_days_off/x", {teacherId: "t3", date: E});
  await assert.rejects(call("moveSession", "a1", move), conflict("teacher"));
  let ask = await call("moveSession", "a1", {...move, askHelpers: true});
  assert.deepEqual([ask.needsConfirm, ask.students, ask.helpers.map((h) => [h.id, h.name])],
      [true, [], [["t3", "Guru Tiga"]]]);
  assert.match(ask.helpers[0].text, /day off/);
  assert.equal((await read(S)).sessionDate, D, "nothing changed yet");
  assert.deepEqual(await call("moveSession", "a1", {...move, askHelpers: true, confirm: true}),
      {ok: true, moved: 0, removed: 0});
  assert.deepEqual([(await read(S)).coTeacherIds, (await read(S)).coTeacherNames, (await read(S)).sessionDate],
      [[], [], E]);
  assert.deepEqual(await told(), ["teacher:t1 Class moved", "teacher:t3 No longer your class"]);
  // No longer an active teacher; and the same when a one-off is edited.
  await seed();
  await db.doc("users/t3").update({active: false});
  ask = await call("moveSession", "a1", {...move, askHelpers: true});
  assert.match(ask.helpers[0].text, /Guru Tiga is no longer an active teacher/);
  await db.doc("users/t3").update({active: true});
  const made = await call("saveClass", "a1", {...oneOff, coTeacherIds: ["t3"]});
  await put("teacher_days_off/x", {teacherId: "t3", date: F});
  await assert.rejects(call("saveClass", "a1", {sessionId: made.sessionId, date: F}), conflict("helpers"));
  await call("saveClass", "a1", {sessionId: made.sessionId, date: F, confirm: true});
  assert.deepEqual((await read(`class_sessions/${made.sessionId}`)).coTeacherIds, []);
  // The main teacher still holds it back, also with confirm.
  await put("teacher_days_off/y", {teacherId: "t1", date: E});
  await assert.rejects(call("moveSession", "a1", {...move, askHelpers: true, confirm: true}), conflict("day_off"));

  // An early check-in was for the old time or the other teacher; a new room
  // keeps it.
  const early = {status: "ongoing", checkInAt: "x", lateMinutes: 0};
  const checked = async () => {
    const s = await read(S);
    return [s.status, s.checkInAt, s.lateMinutes];
  };
  await seed();
  await db.doc(S).update(early);
  await call("moveSession", "a1", {sessionId: sid, room: "Sub Room"});
  assert.deepEqual(await checked(), ["ongoing", "x", 0]);
  await call("moveSession", "a1", {sessionId: sid, startMinutes: 970, endMinutes: 1060});
  assert.deepEqual(await checked(), ["scheduled", undefined, undefined]);
  await db.doc(S).update(early);
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
  assert.deepEqual(await checked(), ["scheduled", undefined, undefined]);

  // The notices are stored with the move: a student who is taken off is told
  // even when what follows fails, and a repeated call tells nobody twice.
  await seed();
  await book("s1", sid);
  await clear("notifications");
  await db.doc("student_class_terms/v_s1").update({deadlineDate: D});
  await db.doc(S).update({classDayPending: true});
  await call("moveSession", "a1", {...move, confirm: true});
  assert.equal((await read(S)).classDayPending, undefined);
  assert.equal((await told()).filter((n) => n.startsWith("student:s1")).length, 1);
  await db.doc(S).update({classDayPending: true});
  await db.doc("student_class_terms/v_s2").update({classDay: "sch1"});
  assert.deepEqual(await call("moveSession", "a1", move), {ok: true, moved: 0, removed: 0});
  assert.deepEqual([(await read(S)).bookedCount, await told()], [1, ["student:s2 Class booked"]],
      "the bookings left over are made, nobody hears of the move again");

  // A class that was off the booking list comes back off it.
  await seed();
  const off = await call("saveClass", "a1", {...oneOff, isOpen: false});
  const on = await call("saveClass", "a1", {...oneOff, startMinutes: 720, endMinutes: 810});
  await call("setDayClosed", "a1", {date: E, closed: true, announce: false});
  await call("setDayClosed", "a1", {date: E, closed: false, announce: false});
  const again = await Promise.all([off, on].map((x) => read(`class_sessions/${x.sessionId}`)));
  assert.deepEqual(again.map((x) => [x.status, x.isOpen, x.wasOffList]),
      [["scheduled", false, undefined], ["scheduled", true, undefined]]);
  // A class made on a closed day is not on the list either, until it opens.
  await seed();
  await clear("class_sessions");
  await call("setDayClosed", "a1", {date: D, closed: true, announce: false});
  await generateSessionsNow({});
  assert.deepEqual([(await read(S)).status, (await read(S)).isOpen], ["cancelled", false]);
  await call("setDayClosed", "a1", {date: D, closed: false, announce: false});
  assert.deepEqual([(await read(S)).status, (await read(S)).isOpen], ["scheduled", true]);
}

/**
 * 2026-12-27: a class moved first, its schedule after: the moved class IS the
 * weekly class of that day, wherever it is looked at.
 */
async function standIns() {
  const next = sched.addDays(D, 1); // the weekday the schedule changes to
  const weekday = new Date(`${next}T00:00:00Z`).getUTCDay() || 7;
  const N = `class_sessions/${sched.sessionIdFor("sch1", next)}`;
  const standIn = async (more = {}) => {
    await seed();
    await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
    await book("s1", sid);
    await call("moveSession", "a1", {sessionId: sid, date: next, ...more});
    await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday});
    await clear("notifications");
    assert.deepEqual([await read(N), (await read(S)).bookedCount], [undefined, 1], "one class that day");
  };
  // It does not stand in its own way.
  await standIn();
  await call("moveSession", "a1", {sessionId: sid, startMinutes: 975, endMinutes: 1065});
  await call("moveSession", "a1", {sessionId: sid, room: "Sub Room"});
  assert.deepEqual([(await read(S)).startMinutes, (await read(S)).room], [975, "Sub Room"]);
  // The room the schedule would have had is free that day.
  await call("saveClass", "a1", {...oneOff, date: next, startMinutes: 960, endMinutes: 1050, teacherId: "t4"});
  // Moved on from there, and cancelled: that day gets no second class.
  await call("moveSession", "a1", {sessionId: sid, date: E, startMinutes: 1080, endMinutes: 1170});
  assert.equal((await read(S)).standsFor, next);
  await generateSessionsNow({});
  assert.equal(await read(N), undefined);
  const seats = async () => (await read("student_class_terms/v_s1")).sessionsBooked;
  const noSecond = async (what) => {
    await generateSessionsNow({});
    assert.deepEqual([await read(N), (await read(S)).status, (await read(S)).scheduleChanged],
        [undefined, "scheduled", undefined], what);
  };
  // Back to its first day, which the schedule left: with a booking and empty.
  for (const booked of [true, false]) {
    await standIn();
    if (!booked) await call("cancelBooking", "a1", {sessionId: sid, studentId: "s1"});
    const had = await seats();
    await call("moveSession", "a1", {sessionId: sid, date: D, startMinutes: 960, endMinutes: 1050, room: "Main"});
    await noSecond("back to the first day");
    assert.deepEqual([(await read(S)).sessionDate, (await read(S)).moved, await seats()], [D, true, had]);
  }
  // The schedule's time changes afterwards.
  await standIn();
  let had = await seats();
  await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday, startMinutes: 1080, endMinutes: 1170});
  await noSecond("another time");
  assert.equal(await seats(), had);
  // Moved to a day before the one it stands for, and that day is over.
  await standIn();
  await call("moveSession", "a1", {sessionId: sid, date: sched.addDays(next, -2)});
  had = await seats();
  await generateSessionsNow({nowMs: tday.atMs(next, 480)});
  assert.deepEqual([await read(N), await read(S).then((x) => x.standsFor)], [undefined, next]);
  // Cancelled before the schedule changed: it never stood in.
  await seed();
  await call("moveSession", "a1", {sessionId: sid, date: next});
  await call("cancelSession", "a1", {sessionId: sid});
  await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday});
  assert.equal((await read(N)).status, "scheduled");
  // Made afresh for its own day: nothing of the old move is left.
  await standIn();
  await db.doc(S).update({bookedCount: 0});
  await clear("attendance");
  await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday, active: false});
  assert.equal((await read(S)).cancelReason, "schedule_off");
  await call("saveSchedule", "a1", {...weekly, id: "sch1", active: true});
  const fresh = await read(S);
  assert.deepEqual([fresh.status, fresh.sessionDate, fresh.moved, fresh.standsFor],
      ["scheduled", D, undefined, undefined]);
  await standIn();
  await call("cancelSession", "a1", {sessionId: sid});
  await generateSessionsNow({});
  assert.equal(await read(N), undefined, "a cancelled class stays cancelled");
  assert.equal((await read("student_class_terms/v_s1")).sessionsBooked,
      (await rows("attendance")).filter((a) => a.studentId === "s1" && a.booked && a.status !== "cancelled").length);
  // Closed and opened: one class, not two.
  await standIn({room: "Sub Room", teacherId: "t2"});
  await call("setDayClosed", "a1", {date: next, closed: true, announce: false});
  await generateSessionsNow({});
  await call("setDayClosed", "a1", {date: next, closed: false, announce: false});
  assert.deepEqual([(await read(S)).status, await read(N)], ["scheduled", undefined]);

  // The schedule leaves the day it stands for: flagged with a booking (and the
  // flag goes when the schedule is back), cancelled when nobody is in it.
  const friday = {...weekly, id: "sch1", weekday: weekday % 7 + 1};
  await standIn();
  await call("saveSchedule", "a1", friday);
  assert.deepEqual([(await read(S)).status, (await read(S)).scheduleChanged], ["scheduled", true]);
  await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday});
  assert.deepEqual([(await read(S)).scheduleChanged, await read(N)], [undefined, undefined]);
  await call("cancelBooking", "a1", {sessionId: sid, studentId: "s1"});
  await call("saveSchedule", "a1", friday);
  assert.deepEqual([(await read(S)).status, (await read(S)).cancelReason], ["cancelled", "schedule_changed"]);
  // Moved, the day closed, and only then the schedule changed.
  await seed();
  await call("moveSession", "a1", {sessionId: sid, date: next, room: "Sub Room", teacherId: "t2"});
  await call("setDayClosed", "a1", {date: next, closed: true, announce: false});
  await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday});
  await call("setDayClosed", "a1", {date: next, closed: false, announce: false});
  assert.deepEqual([(await read(S)).status, await read(N)], ["scheduled", undefined]);
  // The schedule was switched off meanwhile: opening the day brings nothing back.
  await call("setDayClosed", "a1", {date: next, closed: true, announce: false});
  await call("saveSchedule", "a1", {...weekly, id: "sch1", weekday, active: false});
  await call("setDayClosed", "a1", {date: next, closed: false, announce: false});
  assert.deepEqual([(await read(S)).status, (await read(S)).cancelReason], ["cancelled", "schedule_off"]);

  // A weekly class that was not made comes as soon as the other one leaves.
  const later = sched.addDays(D, 7);
  const L = `class_sessions/${sched.sessionIdFor("sch1", later)}`;
  for (const free of [(id) => call("moveSession", "a1", {sessionId: id, date: E}),
    (id) => call("cancelSession", "a1", {sessionId: id})]) {
    await seed();
    await db.doc(L).delete();
    await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
    await db.doc(S).update({moved: true, sessionDate: later, movedFrom: {date: D, startMinutes: 960,
      endMinutes: 1050, room: "Main", teacherId: "t1"}});
    await generateSessionsNow({});
    assert.equal(await read(L), undefined);
    await free(sid);
    assert.deepEqual([(await read(L)).status, (await read(L)).bookedCount], ["scheduled", 1]);
  }
  // Also when that day still has the class that went with an earlier change.
  await db.doc(L).set({...(await read(L)), status: "cancelled", cancelReason: "schedule_changed", bookedCount: 0});
  await db.doc(S).update({status: "scheduled", cancelReason: "", moved: true, sessionDate: later});
  await call("moveSession", "a1", {sessionId: sid, date: E});
  assert.equal((await read(L)).status, "scheduled");

  // One room in two spellings is one room for a weekly class as well.
  await seed();
  await db.doc("schedules/sch1").update({room: "main"});
  const other = {...weekly, id: "", className: "Kelas C", teacherId: "t2", coTeacherIds: []};
  for (const room of ["main", "Main", " MAIN "]) {
    const r = await call("checkScheduleConflict", "a1", {...other, room});
    assert.deepEqual(r.reasons.map((x) => x.code), ["room"], room);
  }
  await db.doc("schedules/sch1").delete();
  await clear("class_sessions");
  const extra = await call("saveClass", "a1", {...oneOff, date: D, startMinutes: 960, endMinutes: 1050});
  await db.doc(`class_sessions/${extra.sessionId}`).update({room: "main"});
  assert.deepEqual((await call("checkScheduleConflict", "a1", {...other, room: "Main"})).reasons.map((x) => x.code),
      ["room"]);

  // A save that is sent again after its answer was lost changes nothing.
  await seed();
  const made = await call("saveClass", "a1", {...oneOff, coTeacherIds: ["t3"]});
  await put("teacher_days_off/x", {teacherId: "t3", date: F});
  const again = {sessionId: made.sessionId, date: F, confirm: true};
  await call("saveClass", "t1", again);
  await clear("notifications");
  await call("saveClass", "t1", again);
  await call("saveClass", "t1", {...again, coTeacherIds: ["t3"]}); // the app before this version
  assert.deepEqual([(await read(`class_sessions/${made.sessionId}`)).coTeacherIds, await told()], [[], []]);
  await assert.rejects(call("saveClass", "t1", {...oneOff, startMinutes: 720, endMinutes: 810, coTeacherIds: ["t3"]}),
      conflict("helper"));

  // The suggested free times know the room's classes of every weekday.
  await seed();
  await put("schedules/full", {...weekly, className: "Penuh", teacherId: "t4", coTeacherIds: [], coTeacherNames: [],
    weekday: weekly.weekday % 7 + 1, startMinutes: 480, endMinutes: 1260});
  await put("schedules/full2", {...weekly, className: "Penuh", teacherId: "t4", coTeacherIds: [], coTeacherNames: [],
    startMinutes: 480, endMinutes: 1260});
  const sug = await call("checkScheduleConflict", "a1", {...other, room: "Main"});
  assert.ok(sug.suggestions.length, JSON.stringify(sug));
  for (const x of sug.suggestions) {
    const free = await call("checkScheduleConflict", "a1", {...other, room: "Main", ...x});
    assert.deepEqual(free.reasons, [], JSON.stringify(x));
  }

  // Only the teacher changes, without the helper: sent twice is the same.
  await seed();
  await put("teacher_days_off/x", {teacherId: "t3", date: D});
  for (let i = 0; i < 2; i++) {
    await call("moveSession", "a1", {sessionId: sid, teacherId: "t2", askHelpers: true, confirm: true});
    assert.deepEqual((await read(S)).coTeacherIds, []);
  }

  // Moved without its helper and back again: the helper is on it again.
  await seed();
  await put("teacher_days_off/x", {teacherId: "t3", date: E});
  await call("moveSession", "a1", {...move, askHelpers: true, confirm: true});
  await clear("notifications");
  await call("moveSession", "a1", {sessionId: sid, date: D, startMinutes: 960, endMinutes: 1050, room: "Main"});
  const home = await read(S);
  assert.deepEqual([home.coTeacherIds, home.coTeacherNames, home.moved, home.movedFrom],
      [["t3"], ["Guru Tiga"], undefined, undefined]);
  assert.deepEqual((await told()).sort(), ["teacher:t1 Class moved", "teacher:t3 New class for you"]);
}

async function substitutes() {
  await seed();
  // t2 teaches a timetable class at that time (it has a scheduleId), t4 does
  // not teach the level, t3 is off, t9 is not active.
  await put("schedules/sch2", {...weekly, className: "Kelas B", room: "Sub Room", teacherId: "t2",
    teacherName: "Guru Dua", coTeacherIds: [], coTeacherNames: []});
  await generateSessionsNow({});
  await db.doc(S).update({level: "HSK 3"});
  await put("teacher_days_off/x", {teacherId: "t3", date: D});
  await put("users/t5", {role: "teacher", nameIndonesian: "Guru Lima"});
  const names = async () => (await call("substituteCandidates", "a1", {sessionId: sid})).candidates.map((c) => c.uid);
  assert.deepEqual(await names(), ["t5"]);
  await assert.rejects(call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"}), conflict("teacher"));
  await assert.rejects(call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t3"}), conflict("day_off"));
  await assert.rejects(call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t4"}), conflict("level"));
  await assert.rejects(call("assignSubstitute", "a1", {sessionId: sid, teacherId: "s1"}), {code: "invalid-argument"});
  // t2's own class that day is cancelled: free.
  await db.doc(`class_sessions/${sched.sessionIdFor("sch2", D)}`).update({status: "cancelled"});
  assert.deepEqual(await names(), ["t2", "t5"]);
  await db.doc(S).update({level: ""});
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
  await told();
  // The job keeps the substitute, and the rest follows the schedule.
  await db.doc("schedules/sch1").update({startMinutes: 970});
  await generateSessionsNow({});
  let s = await read(S);
  assert.deepEqual([s.teacherId, s.teacherName, s.substituteFor, s.startMinutes], ["t2", "Guru Dua", "t1", 970]);
  // The substitute is taken for a weekly class then; t1 is free on that day.
  const weeklyAt = (teacherId) => call("checkScheduleConflict", "a1", {...weekly, id: "", room: "Room 3", teacherId,
    coTeacherIds: [], validFrom: D, validTo: D});
  await db.doc("schedules/sch2").delete();
  assert.deepEqual((await weeklyAt("t2")).reasons.map((r) => r.code), ["teacher"]);
  // Its own teacher takes it back.
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t1"});
  s = await read(S);
  assert.deepEqual([s.teacherId, s.substituteFor], ["t1", undefined]);

  // A booked class whose schedule changes is flagged; the flag goes when they match again.
  await book("s1", sid);
  await db.doc("schedules/sch1").update({startMinutes: 980});
  await generateSessionsNow({});
  assert.deepEqual([(await read(S)).scheduleChanged, (await read(S)).startMinutes], [true, 970]);
  await db.doc("schedules/sch1").update({startMinutes: 970});
  await generateSessionsNow({});
  assert.equal((await read(S)).scheduleChanged, undefined);
}

async function daysOff() {
  await seed();
  await book("s1", sid);
  await clear("notifications");
  const event = (before, after) => fns.onTeacherDayOffWritten.run({params: {id: "x"}, data: {
    before: {exists: Boolean(before), data: () => before}, after: {exists: Boolean(after), data: () => after}}});
  const off = {teacherId: "t1", date: D, reason: "x"};
  await put("teacher_days_off/x", off);
  await event(null, off);
  await event(null, off);
  let s = await read(S);
  assert.deepEqual([s.status, s.needsTeacherReason, s.bookedCount], ["needs_teacher", "day_off", 1]);
  assert.deepEqual(await told(), ["admin: Substitute teacher needed"], "once");
  assert.match(told.last[0].body, /^Guru Satu has a day off on .*: Kelas A 16:00\.$/);
  assert.equal(told.last[0].targetRoute, "/admin/timetable");
  // Moved to a day the teacher is there: it runs again.
  await call("moveSession", "a1", move);
  s = await read(S);
  assert.deepEqual([s.status, s.needsTeacherReason], ["scheduled", undefined]);
  await assert.rejects(call("moveSession", "a1", {...move, date: D}), conflict("day_off"));
  // The day off is taken away: a class still waiting comes back.
  await seed();
  await put("teacher_days_off/x", off);
  await event(null, off);
  await db.doc("teacher_days_off/x").delete();
  await event(off, null);
  assert.equal((await read(S)).status, "scheduled");
  // With a substitute it stays with the substitute.
  await put("teacher_days_off/x", off);
  await event(null, off);
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
  await db.doc("teacher_days_off/x").delete();
  await event(off, null);
  s = await read(S);
  assert.deepEqual([s.status, s.teacherId], ["scheduled", "t2"]);

  // A class made on the day off: its class-day students are booked as soon as it has a teacher.
  await seed();
  await clear("class_sessions");
  await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
  await put("teacher_days_off/x", off);
  await generateSessionsNow({});
  s = await read(S);
  assert.deepEqual([s.status, s.needsTeacherReason, s.bookedCount], ["needs_teacher", "day_off", 0]);
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
  s = await read(S);
  assert.deepEqual([s.bookedCount, s.classDayPending], [1, undefined]);
  // The weekly form only warns, with the date.
  const check = await call("checkScheduleConflict", "a1", {...weekly, id: "sch1"});
  assert.equal(check.ok, true, JSON.stringify(check));
  assert.deepEqual(check.warnings.map((w) => [w.code, w.dates]), [["day_off", [D]]]);
}

async function schedules() {
  await seed();
  const save = (more) => call("saveSchedule", "a1", {...weekly, id: "sch1", ...more});
  await save({});
  await save({capacity: 6, className: "Kelas A"});
  assert.deepEqual(await told(), [], "nothing a teacher needs to know");
  await save({startMinutes: 970});
  assert.deepEqual(await told(), ["teacher:t1 Your class changed", "teacher:t3 Your class changed"]);
  assert.match(told.last[0].body, /was \w+ 16:00–17:30, Main, now \w+ 16:10–17:30, Main\./);
  await save({startMinutes: 970, teacherId: "t2"});
  assert.deepEqual(await told(), ["teacher:t1 No longer your class", "teacher:t2 New class for you",
    "teacher:t3 Your class changed"]);
  await save({startMinutes: 970, teacherId: "t2", active: false});
  assert.deepEqual(await told(), ["teacher:t2 No longer your class", "teacher:t3 No longer your class"]);
  await save({startMinutes: 970, teacherId: "t2"});
  assert.deepEqual(await told(), ["teacher:t2 New class for you", "teacher:t3 New class for you"]);
  await call("deleteSchedule", "a1", {scheduleId: "sch1"});
  assert.deepEqual(await told(), ["teacher:t2 No longer your class", "teacher:t3 No longer your class"]);
}

async function closedDay() {
  // Closing a day and opening it again brings a one-off class back too, and
  // books nobody into it; a one-off class is never "too few students".
  await seed();
  const {sessionId} = await call("saveClass", "a1", oneOff);
  await put("student_class_terms/v_x", {studentId: "s2", status: "active", sessionsRemaining: 5, sessionsBooked: 0,
    classDay: ""});
  await call("setDayClosed", "a1", {date: E, closed: true, announce: false});
  assert.equal((await read(`class_sessions/${sessionId}`)).status, "cancelled");
  const r = await call("setDayClosed", "a1", {date: E, closed: false, announce: false});
  const s = await read(`class_sessions/${sessionId}`);
  assert.deepEqual([r.reopened, s.status, s.bookedCount], [1, "scheduled", 0]);
  await put("settings/scheduling", {minStudents: 3, minStudentsHours: 3});
  const out = await teachingDayPass({nowMs: tday.atMs(E, 500), reminders: false});
  assert.equal(out.tooFew, 0);
  assert.equal((await read(`class_sessions/${sessionId}`)).status, "scheduled");

  // The announcement and its notices are in both languages. A day closed
  // without a reason keeps a stand-in name that no text repeats.
  await clear("notifications");
  const [on, onId] = [sched.dateLabel(E), sched.dateLabel(E, true)];
  const {announcementId} = await call("setDayClosed", "a1", {date: E, closed: true});
  const a = await read(`announcements/${announcementId}`);
  assert.deepEqual([a.title, a.titleId], [`No classes on ${on}`, `Tidak ada kelas pada ${onId}`]);
  assert.equal(a.body, `The centre is closed on ${on}. Booked sessions go back to your voucher.`);
  assert.equal(a.bodyId, `Pusat belajar tutup pada ${onId}. Sesi yang sudah dipesan kembali ke voucher Anda.`);
  assert.deepEqual(await told(), ["parent", "student", "teacher"].map((r) => `${r}: No classes on ${on}`));
  assert.equal((await read(`holidays/${E}`)).name, sched.NO_REASON);
  await assert.rejects(call("saveClass", "a1", {...oneOff, teacherId: "t2", room: "Sub Room"}), (e) =>
    e.details.reasons[0].text === `The centre is closed on ${on}.` &&
    e.details.reasons[0].textId === `Pusat belajar tutup pada ${onId}.`);
  await call("setDayClosed", "a1", {date: E, closed: false, name: "Libur Contoh"});
  const b = await read(`announcements/${announcementId}`);
  assert.equal(b.body, `Libur Contoh: the centre is open on ${on} and classes run as usual.`);
  assert.equal(b.bodyId, `Libur Contoh: pusat belajar buka pada ${onId} dan kelas berjalan seperti biasa.`);
}

const at = (doc) => ({exists: Boolean(doc), data: () => doc});
const dayOffEvent = (before, after) => fns.onTeacherDayOffWritten.run({params: {id: "x"},
  data: {before: at(before), after: at(after)}});
/** Runs [change], then the trigger that watches the class's seats. */
async function withSeats(id, change) {
  const before = await read(`class_sessions/${id}`);
  await change();
  await fns.onSessionSeatsChanged.run({params: {sessionId: id},
    data: {before: at(before), after: at(await read(`class_sessions/${id}`))}});
}
const waitFor = (student) => put(`waitlist/${sid}_${student}`, {sessionId: sid, studentId: student, sessionDate: D,
  startMinutes: 960, sessionTitle: "Kelas A"});

/** The teacher had a day off, nobody took over, and they came after all. */
async function taughtAfterAll() {
  const yesterday = sched.addDays(today, -1);
  const off = {teacherId: "t1", date: yesterday};
  const waiting = async () => {
    await seed();
    await book("s1", sid);
    await db.doc(S).update({sessionDate: yesterday, status: "needs_teacher", needsTeacherReason: "day_off"});
    await db.doc(`attendance/${sid}_s1`).update({sessionDate: yesterday});
    await put("teacher_days_off/x", off);
  };
  const close = (uid) => call("closeSession", uid, {sessionId: sid, statuses: {s1: "hadir"}});
  // The admin closes it under its own teacher; the teacher cannot.
  await waiting();
  await assert.rejects(close("t1"), {code: "failed-precondition"});
  assert.equal((await close("a1")).credited, 1);
  assert.deepEqual([(await read(S)).status, (await read(S)).teacherId], ["done", "t1"]);
  const v = await read("student_class_terms/v_s1");
  assert.deepEqual([v.sessionsUsed, v.sessionsBooked, v.sessionsRemaining], [1, 0, 4]);
  // Or the day off is taken away afterwards: the class is an ordinary one again.
  await waiting();
  await dayOffEvent(null, off);
  assert.equal((await read(S)).status, "needs_teacher");
  await db.doc("teacher_days_off/x").delete();
  await dayOffEvent(off, null);
  assert.equal((await read(S)).status, "scheduled");
  assert.equal((await close("t1")).credited, 1);
  // A day off written down afterwards changes nothing, and before its start
  // nobody closes a waiting class.
  await waiting();
  await db.doc(S).update({status: "scheduled"});
  await dayOffEvent(null, off);
  assert.equal((await read(S)).status, "scheduled");
  await db.doc(S).update({status: "needs_teacher", sessionDate: D});
  await assert.rejects(close("a1"), {code: "failed-precondition"});
}

/** A substitute who is not free at the schedule's new time. */
async function substituteTaken() {
  await seed();
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
  await call("saveSchedule", "a1", {...weekly, id: "", className: "Kelas B", startMinutes: 600, endMinutes: 690,
    room: "Sub Room", teacherId: "t2", coTeacherIds: []});
  const at10 = {...weekly, id: "sch1", startMinutes: 600, endMinutes: 690};
  const r = await call("saveSchedule", "a1", at10);
  let s = await read(S);
  assert.deepEqual([s.teacherId, s.startMinutes, s.scheduleChanged], ["t2", 960, true]);
  const w = r.warnings.find((x) => x.code === "kept");
  assert.equal(w.date, D);
  assert.match(w.text, /keeps its old time\. Guru Dua already teaches Kelas B on .* 10:00–11:30\./);
  assert.match(w.textId, /tetap di jam lama\. Guru Dua sudah mengajar Kelas B/);
  assert.equal("kept" in r, false);
  const next = await read(`class_sessions/${sched.sessionIdFor("sch1", sched.addDays(D, 7))}`);
  assert.equal(next.startMinutes, 600, "the other weeks follow the schedule");
  // At a time the substitute is free it follows again.
  const later = await call("saveSchedule", "a1", {...at10, startMinutes: 720, endMinutes: 810});
  s = await read(S);
  assert.deepEqual([s.teacherId, s.startMinutes, s.scheduleChanged, later.warnings], ["t2", 720, undefined, []]);
}

/** Seats and class days while a class waits for a teacher. */
async function whileWaiting() {
  const off = {teacherId: "t1", date: D};
  await seed();
  await db.doc(S).update({capacity: 1, capacityOverride: true});
  await book("s1", sid);
  await waitFor("s2");
  await put("teacher_days_off/x", off);
  await dayOffEvent(null, off);
  await withSeats(sid, () => call("cancelBooking", "s1", {sessionId: sid}));
  assert.equal((await read(S)).bookedCount, 0, "nobody new without a teacher");
  await withSeats(sid, () => call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"}));
  assert.deepEqual([(await read(S)).bookedCount, (await read(`attendance/${sid}_s2`)).bookedVia], [1, "waitlist"]);
  assert.equal(await read(`waitlist/${sid}_s2`), undefined);

  // A voucher gets this class day meanwhile: booked, as the others stayed.
  await seed();
  await put("teacher_days_off/x", off);
  await dayOffEvent(null, off);
  await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
  await bookClassDayForStudent("s1", "sch1");
  assert.deepEqual([(await read(S)).bookedCount, (await read(S)).status], [1, "needs_teacher"]);
  await assert.rejects(book("s2", sid), (e) => e.details.reason === "needs_teacher");
}

/** "Students can book it" switched off. */
async function offTheList() {
  await seed();
  const soon = sched.addDays(today, 1);
  const {sessionId: id} = await call("saveClass", "a1", {...oneOff, date: soon, capacity: 1, bookable: true});
  await call("bookSession", "s1", {sessionId: id});
  await call("joinWaitlist", "s2", {sessionId: id});
  await withSeats(id, () => call("saveClass", "a1", {sessionId: id, bookable: false}));
  const closed = (e) => e.details.reason === "closed";
  await assert.rejects(call("joinWaitlist", "s3", {sessionId: id}), closed);
  // A booked class is not closed before it starts, on the list or not.
  await assert.rejects(call("closeSession", "t1", {sessionId: id, statuses: {}}),
      (e) => e.details.reason === "not-started");
  await withSeats(id, () => call("cancelBooking", "s1", {sessionId: id}));
  assert.equal((await read(`class_sessions/${id}`)).bookedCount, 0);
  assert.ok(await read(`waitlist/${id}_s2`), "keeps the place in the line");
  await assert.rejects(call("bookSession", "s3", {sessionId: id}), closed);
  // On again: the first one waiting gets the seat.
  await withSeats(id, () => call("saveClass", "a1", {sessionId: id, bookable: true}));
  assert.equal((await read(`attendance/${id}_s2`)).booked, true);
}

/** 2026-12-25: a schedule that meets on another weekday, or in another period. */
async function changedDay() {
  const next = sched.addDays(D, 7);
  const id = (date) => sched.sessionIdFor("sch1", date);
  const at = (date) => read(`class_sessions/${id(date)}`);
  const life = async (date) => {
    const s = await at(date);
    return [s.status, s.cancelReason, s.isOpen, s.scheduleChanged];
  };
  const gone = ["cancelled", "schedule_changed", false, undefined];
  const open = ["scheduled", undefined, true, undefined];
  const flagged = ["scheduled", undefined, true, true];
  const save = (more) => call("saveSchedule", "a1", {...weekly, id: "sch1", ...more});
  const toE = {weekday: sched.weekdayOf(E)};

  // Nobody booked: the old days go without a word to students; another
  // schedule and a one-off class on that day stay.
  await seed();
  await put("schedules/sch2", {...weekly, className: "Kelas B", room: "Sub Room", teacherId: "t2", coTeacherIds: []});
  await generateSessionsNow({});
  const extra = await call("saveClass", "a1", {...oneOff, date: D});
  await clear("notifications");
  let r = await save(toE);
  assert.deepEqual([r.cancelled, r.created, r.warnings], [2, 2, []]);
  assert.deepEqual([await life(D), await life(next), await life(E)], [gone, gone, open]);
  assert.ok((await at(D)).cancelledAt);
  assert.equal((await read(`class_sessions/${sched.sessionIdFor("sch2", D)}`)).status, "scheduled");
  assert.equal((await read(`class_sessions/${extra.sessionId}`)).status, "scheduled");
  assert.deepEqual(await told(), ["teacher:t1 Your class changed", "teacher:t3 Your class changed"]);
  assert.deepEqual(await rows("teacher_recaps"), [], "not a class the teacher cancelled");
  const month = D.slice(0, 7).replace("-", "");
  const inMonth = (await rows("class_sessions")).filter((x) => x.teacherId === "t1" &&
    x.sessionDate.startsWith(D.slice(0, 7)) && x.cancelReason !== "schedule_changed").length;
  assert.equal((await call("teacherRecap", "a1", {month})).rows.find((x) => x.teacherId === "t1").scheduled, inMonth);
  r = await save(toE);
  assert.deepEqual([r.cancelled, r.created], [0, 0], "a second save changes nothing");

  // Back to the old day: the same documents live again, with the class-day student.
  await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
  r = await save({});
  assert.deepEqual([r.cancelled, r.created], [2, 2]);
  const back = await at(D);
  assert.deepEqual([await life(D), back.cancelledAt, back.bookedCount, await life(E)], [open, undefined, 1, gone]);
  assert.equal((await rows("class_sessions")).length, 7, "2 + 2 of sch1, 2 of sch2, the one-off");

  // The class-day student counts as a booking: both weeks stay, flagged.
  await clear("notifications");
  r = await save(toE);
  assert.equal(r.cancelled, 0);
  assert.deepEqual([await life(D), await life(next)], [flagged, flagged]);
  assert.equal((await read(`attendance/${sid}_s1`)).booked, true);
  assert.ok(!(await told()).some((n) => n.includes("cancelled")));
  // Its booking goes: the Sunday job tidies it. On its day again: no flag.
  await call("cancelBooking", "a1", {sessionId: sid, studentId: "s1"});
  await generateSessionsNow({});
  assert.deepEqual([await life(D), await life(next)], [gone, flagged]);
  await save({});
  assert.deepEqual([await life(D), await life(next)], [open, open]);

  // Somebody waits, or staff put a student on the class: it stays as well.
  await seed();
  await waitFor("s2");
  await put(`attendance/${id(next)}_s3`, {sessionId: id(next), studentId: "s3", attended: true, booked: false});
  assert.equal((await save(toE)).cancelled, 0);
  assert.deepEqual([await life(D), await life(next)], [flagged, flagged]);
  await call("moveSession", "a1", {...move, date: F});
  assert.deepEqual([(await at(D)).sessionDate, (await at(D)).scheduleChanged], [F, undefined], "the admin moves it");

  // Moved, cancelled and closed classes are not touched; a waiting one is.
  await seed();
  await call("moveSession", "a1", {...move, date: F});
  await call("cancelSession", "a1", {sessionId: id(next)});
  const before = JSON.stringify([await at(D), await at(next)]);
  assert.equal((await save(toE)).cancelled, 0);
  assert.equal(JSON.stringify([await at(D), await at(next)]), before);
  await save({});
  assert.equal(JSON.stringify([await at(D), await at(next)]), before, "the admin's cancel stays");
  await seed();
  await db.doc(S).update({status: "done", isConcluded: true});
  await db.doc(`class_sessions/${id(next)}`).update({status: "needs_teacher", needsTeacherReason: "day_off"});
  await save(toE);
  assert.deepEqual([(await at(D)).status, (await at(next)).status], ["done", "cancelled"]);

  // Started, or past its start without a teacher: left alone.
  for (const status of ["scheduled", "needs_teacher"]) {
    await seed();
    await db.doc(S).update({status});
    await db.doc("schedules/sch1").update(toE);
    await generateSessionsNow({nowMs: tday.atMs(D, 961)});
    assert.equal((await at(D)).status, status);
  }

  // The period: starts later, ends before.
  await seed();
  assert.equal((await save({validFrom: E})).cancelled, 1);
  assert.deepEqual([await life(D), await life(next)], [gone, open]);
  assert.equal((await save({validTo: E})).cancelled, 1);
  assert.deepEqual([await life(D), await life(next)], [open, gone]);

  // What a day off or a substitute left behind does not come back with it.
  await seed();
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
  await save(toE);
  await put("teacher_days_off/x", {teacherId: "t1", date: D});
  await save({});
  let s = await at(D);
  assert.deepEqual([s.status, s.needsTeacherReason, s.classDayPending, s.teacherId, s.substituteFor],
      ["needs_teacher", "day_off", true, "t1", undefined]);

  // A closed day: the class comes back when the day opens, unless the
  // schedule has left that day meanwhile.
  await clear("teacher_days_off");
  const day = (closed) => call("setDayClosed", "a1", {date: D, closed, announce: false});
  await save(toE);
  await day(true);
  await save({});
  s = await at(D);
  assert.deepEqual([s.status, s.cancelReason, s.isOpen], ["cancelled", "day_closed", false]);
  assert.equal((await day(false)).reopened, 1);
  assert.deepEqual(await life(D), open);
  await day(true);
  await save(toE);
  assert.equal((await day(false)).reopened, 0);
  assert.deepEqual(await life(D), gone);
  await save({});
  assert.deepEqual(await life(D), open);
  await day(true);
  await call("deleteSchedule", "a1", {scheduleId: "sch1"});
  assert.equal((await day(false)).reopened, 0, "nor when the schedule was deleted");
  assert.equal((await at(D)).status, "cancelled");
}

/** 2026-12-25: a class that was cancelled runs again. */
async function runsAgain() {
  const day = (date, closed) => call("setDayClosed", "a1", {date, closed, announce: false});
  const term = async (id) => (await read(`student_class_terms/v_${id}`)).sessionsBooked;
  const att = (student) => read(`attendance/${sid}_${student}`);

  // Closed and opened: the class-day student is booked again, then the line.
  await seed();
  await db.doc(S).update({capacity: 2, capacityOverride: true});
  await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
  await bookClassDayForStudent("s1", "sch1");
  await book("s2", sid);
  await waitFor("s3");
  await day(D, true);
  assert.deepEqual([(await att("s1")).status, await term("s1"), await term("s2")], ["cancelled", 1, 0], "next week stays");
  let r = await day(D, false);
  assert.deepEqual([r.reopened, r.warnings, (await read(S)).bookedCount], [1, [], 2]);
  let a = await att("s1");
  assert.deepEqual([a.booked, a.status, a.bookedVia, await term("s1")], [true, undefined, "class_day", 2]);
  assert.deepEqual([(await att("s3")).bookedVia, await read(`waitlist/${sid}_s3`)], ["waitlist", undefined]);
  assert.equal((await att("s2")).status, "cancelled", "s2 books again if they want");
  await assert.rejects(book("s1", sid), (e) => e.details.reason === "already");
  assert.equal((await day(D, false)).reopened, 0, "a second tap changes nothing");
  assert.equal((await read(S)).bookedCount, 2);

  // A student booked before the closing books, or waits, by themself.
  await seed();
  const soon = sched.addDays(today, 1);
  const {sessionId: id} = await call("saveClass", "a1", {...oneOff, date: soon, capacity: 1});
  await call("bookSession", "s1", {sessionId: id});
  await day(soon, true);
  await day(soon, false);
  await call("bookSession", "s1", {sessionId: id});
  assert.deepEqual([await term("s1"), (await read(`class_sessions/${id}`)).bookedCount], [1, 1]);
  await day(soon, true);
  await day(soon, false);
  await call("bookSession", "s2", {sessionId: id});
  assert.equal((await call("joinWaitlist", "s1", {sessionId: id})).position, 1);
  await assert.rejects(call("joinWaitlist", "s2", {sessionId: id}), (e) => e.details.reason === "already");
  // Off the students' list the line keeps its place through a closing.
  await call("saveClass", "a1", {sessionId: id, bookable: false});
  await day(soon, true);
  await day(soon, false);
  assert.ok(await read(`waitlist/${id}_s1`));

  // Another class took the teacher and the room while the day was closed.
  await seed();
  const extra = await call("saveClass", "a1", oneOff);
  await day(E, true);
  const made = await call("saveSchedule", "a1", {...weekly, id: "", className: "Kelas B", weekday: sched.weekdayOf(E),
    startMinutes: 600, endMinutes: 690, coTeacherIds: []});
  const ids = [extra.sessionId, sched.sessionIdFor(made.scheduleId, E)];
  const live = async () => (await Promise.all(ids.map((x) => read(`class_sessions/${x}`))))
      .map((x) => x.status === "scheduled");
  r = await day(E, false);
  assert.deepEqual([r.reopened, r.warnings.length, (await live()).filter(Boolean).length], [1, 1, 1]);
  assert.match(r.warnings[0].text, /^Kelas \w+ 10:00 stays cancelled\. Guru Satu already teaches Kelas \w+ on /);
  assert.match(r.warnings[0].textId, /tetap dibatalkan\. Guru Satu sudah mengajar/);
  // That one goes: opening the day again brings the other back.
  const [first, other] = (await live())[0] ? ids : [ids[1], ids[0]];
  await call("cancelSession", "a1", {sessionId: first});
  r = await day(E, false);
  assert.deepEqual([r.reopened, r.warnings, (await read(`class_sessions/${other}`)).status], [1, [], "scheduled"]);

  // Made on a day off, closed, the day off goes, opened: booked once only.
  await seed();
  await clear("class_sessions");
  await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
  const off = {teacherId: "t1", date: D};
  await put("teacher_days_off/x", off);
  await generateSessionsNow({});
  await day(D, true);
  await db.doc("teacher_days_off/x").delete();
  await dayOffEvent(off, null);
  await day(D, false);
  let s = await read(S);
  assert.deepEqual([s.status, s.bookedCount, s.classDayPending, s.needsTeacherReason], ["scheduled", 1, undefined, undefined]);
  await call("cancelBooking", "a1", {sessionId: sid, studentId: "s1"});
  await call("assignSubstitute", "a1", {sessionId: sid, teacherId: "t2"});
  assert.equal((await read(S)).bookedCount, 0, "not against their wish");
}

/** 2026-12-25: a schedule switched off by mistake, and on again. */
async function offAndOn() {
  const save = (more) => call("saveSchedule", "a1", {...weekly, id: "sch1", ...more});
  const next = sched.addDays(D, 7);
  const N = `class_sessions/${sched.sessionIdFor("sch1", next)}`;
  await seed();
  await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
  await bookClassDayForStudent("s1", "sch1");
  await waitFor("s3");
  await put(`attendance/${sid}_s2`, {sessionId: sid, studentId: "s2", attended: true, sessionDate: D, startMinutes: 960,
    endMinutes: 1050, teacherId: "t1", sessionTitle: "Kelas A"}); // put on it by staff
  assert.equal((await save({active: false})).cancelled, 2);
  assert.deepEqual([(await read(S)).status, (await read(S)).cancelReason], ["cancelled", "schedule_off"]);
  await clear("notifications");
  let r = await save({startMinutes: 970});
  assert.deepEqual([r.created, r.cancelled, r.warnings], [2, 0, []]);
  let s = await read(S);
  assert.deepEqual([s.status, s.cancelReason, s.cancelledAt, s.isOpen, s.startMinutes, s.bookedCount],
      ["scheduled", undefined, undefined, true, 970, 2]);
  assert.equal((await read(N)).bookedCount, 1);
  assert.deepEqual([(await read(`attendance/${sid}_s1`)).booked, (await read(`attendance/${sid}_s2`)).startMinutes],
      [true, 970]);
  assert.equal((await read("student_class_terms/v_s1")).sessionsBooked, 2);
  await told();
  assert.match(told.last.find((n) => n.title === "A seat opened for you").body, /16:10/, "the time it has now");

  // Moved before that: it comes back at its own place.
  await seed();
  await call("moveSession", "a1", move);
  await save({active: false});
  await save({});
  s = await read(S);
  assert.deepEqual([s.status, s.sessionDate, s.startMinutes, s.room, s.moved, s.movedFrom],
      ["scheduled", D, 960, "Main", undefined, undefined]);
  // Cancelled by the admin: it stays cancelled.
  await call("cancelSession", "a1", {sessionId: sid});
  await save({active: false});
  await save({});
  assert.deepEqual([(await read(S)).status, (await read(N)).status], ["cancelled", "scheduled"]);
  // Off while a day was closed: back when both are over.
  await seed();
  await call("setDayClosed", "a1", {date: D, closed: true, announce: false});
  await save({active: false});
  r = await call("setDayClosed", "a1", {date: D, closed: false, announce: false});
  assert.deepEqual([r.reopened, (await read(S)).status], [0, "cancelled"]);
  await save({});
  assert.equal((await read(S)).status, "scheduled");
}

/** 2026-12-25: what keeps one class at its old time when the schedule changes. */
async function keepsItsTime() {
  const save = (more) => call("saveSchedule", "a1", {...weekly, id: "sch1", ...more});
  const at10 = {startMinutes: 600, endMinutes: 690};
  const next = sched.addDays(D, 7);
  const N = `class_sessions/${sched.sessionIdFor("sch1", next)}`;
  // A student staff put on it counts as a booking.
  await seed();
  await put(`attendance/${sid}_s2`, {sessionId: sid, studentId: "s2", attended: true, startMinutes: 960, teacherId: "t1"});
  await save({...at10, teacherId: "t2"});
  let s = await read(S);
  assert.deepEqual([s.startMinutes, s.teacherId, s.scheduleChanged], [960, "t1", true]);
  assert.deepEqual([(await read(N)).startMinutes, (await read(N)).teacherId], [600, "t2"]);

  // The schedule's own class was moved to next week, where the schedule goes.
  await seed();
  await call("moveSession", "a1", {...move, date: next, room: "Main"});
  const r = await save(at10);
  s = await read(N);
  assert.deepEqual([s.startMinutes, s.scheduleChanged], [960, true]);
  assert.deepEqual(r.warnings.map((w) => [w.code, w.date]), [["kept", next]]);
  assert.match(r.warnings[0].text, /keeps its old time\. Guru Satu already teaches Kelas A on .* 10:00–11:30\..* Main is taken by Kelas A/);
  assert.match(r.warnings[0].textId, /tetap di jam lama\. Guru Satu sudah mengajar Kelas A/);
  assert.equal((await read(S)).startMinutes, 600);
  // At a free time it follows again.
  assert.deepEqual((await save({startMinutes: 720, endMinutes: 810})).warnings, []);
  s = await read(N);
  assert.deepEqual([s.startMinutes, s.scheduleChanged], [720, undefined]);
}

/** Emulator only: two saves at the same moment, one place. */
async function races() {
  await seed();
  const other = {...oneOff, teacherId: "t2"};
  const made = await Promise.allSettled([call("saveClass", "a1", other), call("moveSession", "a1",
      {...move, room: "Main"}), call("saveClass", "a1", {...oneOff, teacherId: "t4"})]);
  assert.equal(made.filter((r) => r.status === "fulfilled").length, 1, "one room: one of the three wins");
  const again = await Promise.allSettled([1, 2, 3].map((i) => call("saveClass", "a1",
      {...oneOff, date: F, room: ["Main", "Sub Room", ""][i - 1]})));
  assert.equal(again.filter((r) => r.status === "fulfilled").length, 1, "one teacher: one of the three wins");
  for (const r of [...made, ...again]) {
    if (r.status === "rejected") assert.equal(r.reason.details && r.reason.details.reason, "conflict", r.reason.stack);
  }
  // A double tap on "Classes run": reopened once, the booking counted once.
  await seed();
  await db.doc("student_class_terms/v_s1").update({classDay: "sch1"});
  await call("setDayClosed", "a1", {date: D, closed: true, announce: false});
  const open = () => call("setDayClosed", "a1", {date: D, closed: false, announce: false});
  const both = await Promise.all([open(), open()]);
  assert.deepEqual([both[0].reopened + both[1].reopened, (await read(S)).bookedCount], [1, 1]);
}

(async () => {
  await classes();
  await moves();
  await reviewPoints();
  await standIns();
  await substitutes();
  await daysOff();
  await schedules();
  await closedDay();
  await taughtAfterAll();
  await substituteTaken();
  await whileWaiting();
  await offTheList();
  await changedDay();
  await runsAgain();
  await offAndOn();
  await keepsItsTime();
  if (HOST) await races();
  console.log(`class changes: all checks passed${HOST ? " (Firestore emulator, with races)" : ""}`);
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
