"use strict";
// Run with: node functions/test_level_change.js
// Promotion after a level change, on the callables themselves: only what was
// finished after the last level change counts for the present level, and a
// level reached again can be recommended again.
const assert = require("node:assert/strict");

process.env.GCLOUD_PROJECT = "demo-levels";
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: "demo-levels"});

const {store, Timestamp, put, read, listOf, installFirestore} = require("./fixtures/memory_firestore");
const uninstall = installFirestore();
const fns = require("./index");
const {syncPromotion} = require("./shared");
uninstall();

const DAY = 86400000;
const at = (days) => Timestamp.fromMillis(Date.now() + days * DAY);
const call = (name, data) => fns[name].run({auth: {uid: "a1"}, data, rawRequest: {}});
const pass = (codeId, days, more = {}) => put(`test_results/${codeId}_s1${more.sittingNo ? `_s${more.sittingNo}` : ""}`,
    {studentId: "s1", codeId, level: "HSK 2", passed: true, valid: true, status: "final", total: 200, max: 200,
      finishedAt: at(days), ...more});
const rec = () => read("level_promotions/s1_2");
const progress = () => read("promotion_progress/s1");
const bell = () => listOf("notifications").filter((n) => n.title === "Promotion to check");
/** Moves the newest level change to [days] from now (the fake clock stands). */
const changedAt = (days) => {
  const keys = [...store.keys()].filter((k) => k.startsWith("users/s1/level_history/"));
  put(keys[keys.length - 1], {...read(keys[keys.length - 1]), date: at(days)});
};

function seed() {
  store.clear();
  put("users/a1", {role: "admin", nameIndonesian: "Admin"});
  put("users/s1", {role: "student", nameIndonesian: "Rina", level: "HSK 2"});
  put("settings/promotion", {minCodes: 2});
  pass("A", -50);
  pass("B", -49);
}

/** Set level for many (review 2026-12-26). */
async function setLevel() {
  seed();
  put("users/s2", {role: "student", nameIndonesian: "Budi", level: "HSK 1", linkedParentUid: "p1"});
  put("users/s3", {role: "student", nameIndonesian: "Sari", level: "HSK 3"});
  put("users/s4", {role: "student", nameIndonesian: "Nina"});
  put("users/t1", {role: "teacher"});
  const out = await call("promoteStudent", {direction: "set", toLevel: "HSK 2",
    studentIds: ["s1", "s2", "s3", "s3", "s4", "t1", "gone"]});
  assert.equal(out.failedIds.length, 2);
  delete out.failedIds;
  assert.deepEqual(out, {changed: 3, same: 1, failed: 2});
  const history = (id) => [...store.entries()].filter(([k]) => k.startsWith(`users/${id}/level_history/`))
      .map(([, v]) => [v.kind, v.from, v.to, v.reason]);
  assert.deepEqual(history("s1"), [], "there already: nothing written");
  assert.deepEqual(history("s2"), [["manual", "HSK 1", "HSK 2", "Set by the admin"]]);
  assert.deepEqual(history("s3"), [["manual_down", "HSK 3", "HSK 2", "Set by the admin"]]);
  assert.deepEqual(history("s4"), [["manual", "", "HSK 2", "Set by the admin"]]);
  assert.deepEqual(["s2", "s3", "s4"].map((id) => read(`users/${id}`).level), ["HSK 2", "HSK 2", "HSK 2"]);
  assert.deepEqual(listOf("notifications").map((n) => n.userId).sort(), ["p1", "s2", "s3", "s4"]);
  assert.equal(read("users/t1").level, undefined);

  // The review's case: moved down this way, the old passes do not count.
  seed();
  put("users/s1", {...read("users/s1"), level: "HSK 3"});
  await call("promoteStudent", {direction: "set", toLevel: "HSK 2", studentIds: ["s1"], reason: "slower"});
  await syncPromotion("s1");
  assert.deepEqual([progress().count, rec()], [0, undefined]);

  for (const bad of [{studentIds: []}, {studentIds: ["s1"], toLevel: "HSK 9"},
    {studentIds: [...Array(201)].map((_, i) => `x${i}`)}]) {
    await assert.rejects(call("promoteStudent", {direction: "set", toLevel: "HSK 2", ...bad}));
  }
  put("users/a1", {role: "teacher"});
  await assert.rejects(call("promoteStudent", {direction: "set", toLevel: "HSK 1", studentIds: ["s1"]}));
}

/** A test session does not open while the paper lacks answers. */
async function openSession() {
  seed();
  const q = (n, more = {}) => put(`question_bank/q${n}`, {sheetCode: "P", questionNumber: n, type: "multiple_choice",
    skillCategory: "reading", question: {options: ["a", "b"], correctIndex: 0}, ...more});
  put("test_codes/H2X", {code: "H2X", sheetKey: "P", active: true,
    format: {parts: [{skill: "reading", questions: 2, minutes: 5, maxScore: 100}], passMark: 60}});
  q(1);
  q(2, {keyMissing: true});
  await assert.rejects(call("openTestSession", {codeId: "H2X"}), (e) =>
    e.details.reason === "no-answers" && e.details.missing === 1);
  q(2);
  assert.ok((await call("openTestSession", {codeId: "H2X"})).sessionId);
}

(async () => {
  await setLevel();
  await openSession();
  // Never moved: every pass counts. Approved: the next level starts at 0.
  seed();
  await syncPromotion("s1");
  assert.deepEqual([rec().status, progress().count, bell().length], ["waiting", 2, 1]);
  assert.equal(bell()[0].bodyId, "Rina lulus 2 kode di HSK 2: siap untuk HSK 3.");
  await syncPromotion("s1");
  assert.equal(bell().length, 1, "still the same recommendation");
  await call("decidePromotion", {promotionId: "s1_2", approve: true});
  changedAt(-40);
  assert.equal(read("users/s1").level, "HSK 3");

  // Moved back down after an approval: the old passes give nothing at once …
  await call("promoteStudent", {studentId: "s1", toLevel: "HSK 2", direction: "down", reason: "too fast"});
  changedAt(-30);
  await syncPromotion("s1");
  assert.deepEqual([progress().count, progress().decision, rec().status], [0, "", "approved"]);
  // … a repeat of an old code neither, and new passes bring a new one.
  pass("A", -29, {sittingNo: 2});
  pass("C", -28);
  await syncPromotion("s1");
  assert.deepEqual([progress().count, rec().status], [1, "approved"]);
  pass("D", -27);
  await syncPromotion("s1");
  assert.deepEqual([progress().count, rec().status, bell().length], [2, "waiting", 2]);
  assert.deepEqual(rec().codes.map((c) => c.codeId), ["C", "D"]);
  assert.ok(!("decidedBy" in rec()), "nothing of the old decision stays");

  // Declined: it stands while the student stays, not after a level change.
  await call("decidePromotion", {promotionId: "s1_2", approve: false, reason: "not yet"});
  put("level_promotions/s1_2", {...rec(), decidedAt: at(-26)});
  pass("E", -25);
  await syncPromotion("s1");
  assert.deepEqual([rec().status, progress().decision, bell().length], ["declined", "declined", 2]);

  // Moved up and down by hand: the same as after an approval.
  await call("promoteStudent", {studentId: "s1", toLevel: "HSK 3", reason: "capable"});
  changedAt(-20);
  assert.equal(rec().status, "superseded");
  await call("promoteStudent", {studentId: "s1", toLevel: "HSK 2", direction: "down", reason: "back"});
  changedAt(-15);
  await syncPromotion("s1");
  assert.deepEqual([progress().count, rec().status, bell().length], [0, "superseded", 2]);
  pass("F", -10);
  pass("G", -9);
  await syncPromotion("s1");
  assert.deepEqual([rec().status, bell().length], ["waiting", 3]);

  // A checklist: only what was done since the change ticks its lines; the
  // first sitting since then counts for a code it names.
  seed();
  put("level_paths/2", {items: [{kind: "exercise", id: "ex", title: "Practice"},
    {kind: "test", id: "A", title: "Test A"}]});
  put("exercise_results/r1", {studentId: "s1", exerciseId: "ex", score: 90, submittedAt: at(-45)});
  await syncPromotion("s1");
  assert.deepEqual([progress().done, rec().status], [2, "waiting"]);
  await call("decidePromotion", {promotionId: "s1_2", approve: true});
  changedAt(-40);
  await call("promoteStudent", {studentId: "s1", toLevel: "HSK 2", direction: "down", reason: "back"});
  changedAt(-30);
  await syncPromotion("s1");
  assert.deepEqual([progress().done, rec().status], [0, "approved"]);
  put("exercise_results/r2", {studentId: "s1", exerciseId: "ex", score: 90, submittedAt: at(-20)});
  pass("A", -19, {sittingNo: 2});
  await syncPromotion("s1");
  assert.deepEqual([progress().done, rec().status, bell().length], [2, "waiting", 2]);

  // Codes of the next level passed before the promotion still count there: a
  // repeat sitting never would. After a move down and up they are used up.
  seed();
  pass("X", -48, {level: "HSK 3"});
  await call("promoteStudent", {studentId: "s1", toLevel: "HSK 3", reason: "capable"});
  changedAt(-40);
  await syncPromotion("s1");
  assert.deepEqual([progress().level, progress().count], ["HSK 3", 1]);
  pass("Y", -39, {level: "HSK 3"});
  await syncPromotion("s1");
  assert.deepEqual([progress().count, read("level_promotions/s1_3").status], [2, "waiting"]);
  await call("promoteStudent", {studentId: "s1", toLevel: "HSK 2", direction: "down", reason: "back"});
  changedAt(-30);
  await call("promoteStudent", {studentId: "s1", toLevel: "HSK 3", reason: "again"});
  changedAt(-20);
  await syncPromotion("s1");
  assert.equal(progress().count, 0);

  console.log("level change: all checks passed");
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
