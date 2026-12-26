"use strict";
// Run with: node functions/test_rosters.js
// The names classmates see (class_rosters, owner 2026-12-25): the pure rules, then
// the trigger and the rebuild against the in-memory Firestore.
const assert = require("node:assert/strict");

process.env.GCLOUD_PROJECT = "demo-rosters";
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: "demo-rosters"});

const {store, db, put, read, listOf, installFirestore} = require("./fixtures/memory_firestore");
const uninstall = installFirestore();
const {onAttendanceRoster, rebuildListIndexes} = require("./index");
const r = require("./rosters");
uninstall();

const rec = (sessionId, studentId, studentName, studentNameChinese = "", more = {}) => ({sessionId, studentId,
  studentName, studentNameChinese, sessionDate: "2026-12-26", booked: true, attended: false, notes: "staff only", ...more});

// The Chinese name, else the first word of the Latin name, never the full name.
assert.equal(r.displayName(rec("c", "s", "Rina Contoh Panjang", "丽娜")), "丽娜");
assert.equal(r.displayName(rec("c", "s", "  Budi  Contoh ", " ")), "Budi");
assert.equal(r.displayName({}), "Student");

// Who is in: bookings and walk-ins; not a cancelled one, not one taken off at the close.
assert.deepEqual(r.rosterNames([
  rec("c", "s1", "Rina Contoh", "丽娜"),
  rec("c", "s2", "Budi Contoh", "", {booked: false, attended: true}),
  rec("c", "s3", "Citra Contoh", "", {status: "cancelled"}),
  rec("c", "s4", "Dewi Contoh", "", {booked: false, attended: false}),
  rec("c", "s5", "Adi Contoh"),
]), ["Adi", "Budi", "丽娜"]);

// A booking that went back with its class may be made again; one taken off at the
// close, or a student who is in the class, may not.
const back = {...rec("c", "s", "Rina Contoh"), booked: false, status: "cancelled"};
assert.equal(r.bookingWentBack(back), true);
for (const more of [{booked: true}, {attended: true}, {closed: true}, {sessionCredited: true}, {status: ""}]) {
  assert.equal(r.bookingWentBack({...back, ...more}), false, JSON.stringify(more));
}
assert.equal(r.bookingWentBack(undefined), false);

// A note, the stay time or the close does not touch the list.
const a = rec("c", "s1", "Rina Contoh", "丽娜");
assert.equal(r.changesRoster(a, {...a, notes: "x", minutesAttended: 60, closed: true, attendanceStatus: "hadir"}), false);
assert.equal(r.changesRoster(null, a), true);
assert.equal(r.changesRoster(a, null), true);
assert.equal(r.changesRoster(a, {...a, status: "cancelled"}), true);
assert.equal(r.changesRoster(a, {...a, studentNameChinese: "丽"}), true);
assert.equal(r.changesRoster({...a, status: "cancelled"}, null), false, "was not on it");

/** Writes a record and runs the trigger, as Firestore would. */
async function write(id, data) {
  const snap = (d) => ({exists: Boolean(d), data: () => d});
  const before = read(`attendance/${id}`);
  if (data) put(`attendance/${id}`, data);
  else store.delete(`attendance/${id}`);
  await onAttendanceRoster.run({params: {id}, data: {before: snap(before), after: snap(data)}});
}
const names = (id) => (read(`class_rosters/${id}`) || {}).names;

(async () => {
  store.clear();
  await write("c1_s1", rec("c1", "s1", "Rina Contoh", "丽娜"));
  await write("c1_s2", rec("c1", "s2", "Budi Contoh"));
  await write("c2_s2", rec("c2", "s2", "Budi Contoh"));
  assert.deepEqual(names("c1"), ["Budi", "丽娜"]);
  assert.deepEqual(names("c2"), ["Budi"]);
  const doc = read("class_rosters/c1");
  assert.deepEqual(Object.keys(doc).sort(), ["names", "sessionId", "updatedAt"]);
  assert.ok(!/s1|s2|Contoh|staff only/.test(JSON.stringify(doc)), "no uid, no full name, no note");

  // Nothing changed for the list: the document is not written again.
  await write("c1_s1", {...read("attendance/c1_s1"), minutesAttended: 60, closed: true});
  await r.refreshRoster(db, "c1");
  assert.equal(read("class_rosters/c1"), doc, "the same object: not written");

  // Two at once: both on it, whichever counts last.
  await Promise.all([write("c1_s3", rec("c1", "s3", "Citra Contoh")), write("c1_s4", rec("c1", "s4", "Dewi Contoh"))]);
  assert.deepEqual(names("c1"), ["Budi", "Citra", "Dewi", "丽娜"]);

  // Cancelled, removed, and the last one gone: no document.
  await write("c1_s3", {...read("attendance/c1_s3"), status: "cancelled", booked: false});
  await write("c1_s4", null);
  assert.deepEqual(names("c1"), ["Budi", "丽娜"]);
  await write("c2_s2", null);
  assert.equal(read("class_rosters/c2"), undefined);
  // A record without a class, or a strange id, is left alone.
  await write("x", {studentId: "s1", booked: true});
  assert.equal(await r.refreshRoster(db, "a/b"), false);
  assert.equal(listOf("class_rosters").length, 1);

  // 2026-12-27: a short database problem is tried again; a lasting one is a
  // failed run, never a quiet one.
  const run = db.runTransaction;
  let turns = 0;
  const failing = (times) => {
    turns = 0;
    db.runTransaction = (...args) => ++turns <= times ? Promise.reject(new Error("busy")) : run(...args);
  };
  failing(2);
  await write("c3_s1", rec("c3", "s1", "Rina Contoh", "丽娜"));
  assert.deepEqual([turns, names("c3")], [3, ["丽娜"]]);
  failing(9);
  await assert.rejects(write("c3_s2", rec("c3", "s2", "Budi Contoh")), /busy/);
  assert.equal(turns, 3);
  db.runTransaction = run;

  // The one-time build: classes from a day onward; a second run writes nothing.
  store.clear();
  put("attendance/old_s1", rec("old", "s1", "Rina Contoh", "丽娜", {sessionDate: "2026-12-01"}));
  for (let i = 0; i < 45; i++) put(`attendance/n${i}_s1`, rec(`n${i}`, "s1", "Rina Contoh", "丽娜"));
  put("attendance/gone_s1", rec("gone", "s1", "Rina Contoh", "丽娜", {status: "cancelled"}));
  put("class_rosters/gone", {sessionId: "gone", names: ["丽娜"]});
  assert.deepEqual(await r.rebuildRosters(db, "2026-12-11"), {classes: 46, written: 46});
  assert.deepEqual([names("n44"), names("old"), names("gone")], [["丽娜"], undefined, undefined]);
  assert.deepEqual(await r.rebuildRosters(db, "2026-12-11"), {classes: 46, written: 0});
  // Without a day: from 14 days ago.
  store.clear();
  const day = (n) => new Date(Date.now() + 7 * 3600000 + n * 86400000).toISOString().slice(0, 10);
  put("attendance/a_s1", rec("a", "s1", "Rina Contoh", "丽娜", {sessionDate: day(-14)}));
  put("attendance/b_s1", rec("b", "s1", "Rina Contoh", "丽娜", {sessionDate: day(-15)}));
  assert.deepEqual(await r.rebuildRosters(db), {classes: 1, written: 1});
  assert.deepEqual(names("a"), ["丽娜"]);
  // The admin's "Rebuild list indexes" runs it too.
  store.delete("class_rosters/a");
  put("users/a1", {role: "admin", name: "Admin Satu"});
  assert.equal((await rebuildListIndexes.run({auth: {uid: "a1"}, data: {}, rawRequest: {}})).rosters, 1);
  assert.deepEqual(names("a"), ["丽娜"]);
  console.log("class rosters: all checks passed");
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
