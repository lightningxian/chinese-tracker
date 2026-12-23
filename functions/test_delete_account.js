"use strict";
// Run with: node functions/test_delete_account.js
// Deleting an account (owner 2026-12-23): the profile photo and the exercise
// answers in the marking queue go too, a supervised test keeps its marking,
// a second run does no harm and a Storage failure never stops the rest.
const assert = require("node:assert/strict");

process.env.GCLOUD_PROJECT = "demo-delete";
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: "demo-delete"});

const {store, files, bucket, db, put, read, listOf, installFirestore} =
  require("./fixtures/memory_firestore");

const signIns = new Set();
const auth = {
  deleteUser: async (uid) => {
    if (!signIns.delete(uid)) throw Object.assign(new Error("none"), {code: "auth/user-not-found"});
  },
};
const uninstall = installFirestore({auth});
const logger = require("firebase-functions/logger");
const errors = [];
logger.error = (...args) => errors.push(args);
logger.info = () => {};
const fns = require("./index");
uninstall();

const call = (name, uid, data = {}) => fns[name].run({
  auth: {uid, token: {auth_time: Date.now() / 1000}}, data,
  rawRequest: {headers: {}, socket: {remoteAddress: "10.0.0.1"}}});
const has = (path) => read(path) !== undefined;

/** One student with everything, and a neighbour whose id starts the same. */
function seed() {
  store.clear();
  files.clear();
  signIns.clear();
  errors.length = 0;
  put("users/a1", {role: "admin", name: "Admin"});
  put("users/t1", {role: "teacher", nameIndonesian: "Laoshi"});
  for (const id of ["s1", "s10"]) {
    signIns.add(id);
    put(`users/${id}`, {role: "student", nameIndonesian: "Rina", email: `${id}@x.id`});
    files.add(`profile_photos/${id}/avatar.jpg`);
    put(`exercise_results/ex_${id}`, {studentId: id, exerciseId: "ex", status: "pending_marking",
      openMarking: 1});
    put(`exercise_answers/ex_${id}`, {studentId: id, answers: {q1: {text: "我写了。"}}});
    put(`marking_items/ex_${id}_q1`, {source: "package", resultId: `ex_${id}`, studentId: id,
      questionId: "q1", status: "open", answerText: "我写了。"});
    put(`test_results/T1_${id}`, {studentId: id, codeId: "T1", parts: [{skill: "writing", maxScore: 100,
      mark: 0, open: 1}], points: {q9: {earned: 0, max: 10, review: true, part: 0}}, total: 0,
    max: 100, passMark: 60, status: "pending_marking", openMarking: 1});
    put(`marking_items/T1_${id}_q9`, {source: "test", resultId: `T1_${id}`, studentId: id,
      questionId: "q9", status: "open", answerText: "我写了。", maxPoints: 10, reason: "free_writing"});
  }
  files.add("profile_photos/s1/avatar.png"); // an older photo of another type
  files.add("payment_proofs/i1/s1.jpg");
  put("invoices/i1", {studentId: "s1"});
  put("attendance/c1_s1", {studentId: "s1"});
}

(async () => {
  // The student deletes their own account. More answers than one batch holds,
  // some of them marked already.
  seed();
  for (let i = 0; i < 650; i++) {
    put(`marking_items/old${i}`, {source: "package", resultId: `r${i}`, studentId: "s1",
      questionId: "q", status: i % 2 ? "marked" : "open", answerText: "字"});
  }
  const sizes = [];
  const batch = db.batch;
  db.batch = () => {
    const b = batch();
    let n = 0;
    return {...b, delete: (ref) => (n++, b.delete(ref)), commit: () => (sizes.push(n), b.commit())};
  };
  assert.deepEqual(await call("deleteMyAccount", "s1"), {deleted: true});
  db.batch = batch;
  assert.ok(!signIns.has("s1") && !has("users/s1") && !has("exercise_answers/ex_s1"));
  assert.deepEqual(listOf("marking_items").filter((m) => m.studentId === "s1").map((m) => m.source),
      ["test"], "exercise answers go, the kept test keeps its own");
  assert.ok(Math.max(...sizes) <= 300, "in bounded batches");
  assert.deepEqual([...files].sort(), ["payment_proofs/i1/s1.jpg", "profile_photos/s10/avatar.jpg"]);

  // The centre's records stay, and so does the neighbour.
  for (const path of ["invoices/i1", "attendance/c1_s1", "test_results/T1_s1", "users/s10",
    "marking_items/ex_s10_q1", "marking_items/T1_s10_q9", "exercise_answers/ex_s10"]) {
    assert.ok(has(path), path);
  }
  const row = listOf("audit_logs")[0];
  assert.deepEqual([row.action, row.targetId, "detail" in row], ["user.delete.self", "s1", false]);
  assert.equal(errors.length, 0);

  // A teacher can still mark the kept test, and its result becomes final.
  await call("markAnswer", "t1", {itemId: "T1_s1_q9",
    rubric: {grammar: 40, vocabulary: 30, content: 30}});
  const marked = read("test_results/T1_s1");
  assert.deepEqual([marked.status, marked.openMarking, marked.total, marked.passed],
      ["final", 0, 100, true]);

  seed();
  await call("deleteMyAccount", "s1");

  // A second run changes nothing but the audit log.
  const dump = () => JSON.stringify([...store.entries()].filter(([k]) => !k.startsWith("audit_logs/")));
  const before = dump();
  assert.deepEqual(await call("deleteUserAccount", "a1", {uid: "s1"}), {deleted: true});
  assert.equal(dump(), before);
  assert.equal(files.size, 2);

  // Storage fails (the errors of single files come as a list): the account goes all
  // the same, with a line in the log and in the audit log. Asked again, the
  // photo goes too.
  const deleteFiles = bucket.deleteFiles;
  for (const failure of [new Error("storage is down"), [new Error("storage is down")]]) {
    seed();
    bucket.deleteFiles = async () => {
      throw failure;
    };
    assert.deepEqual(await call("deleteUserAccount", "a1", {uid: "s1"}), {deleted: true});
    assert.ok(!signIns.has("s1") && !has("users/s1") && !has("marking_items/ex_s1_q1"));
    assert.equal(errors.length, 1);
    assert.match(JSON.stringify(errors[0]), /s1.*storage is down/);
    assert.match(listOf("audit_logs")[0].detail, /profile_photos\/s1\//);
    bucket.deleteFiles = deleteFiles;
    await call("deleteUserAccount", "a1", {uid: "s1"});
    assert.ok(![...files].some((f) => f.startsWith("profile_photos/s1/")));
  }

  // Storage never answers: the function gives up before its own time is over.
  seed();
  bucket.deleteFiles = () => new Promise(() => {});
  const timer = global.setTimeout;
  global.setTimeout = (fn, ms, ...rest) => timer(fn, ms >= 1000 ? 5 : ms, ...rest);
  await call("deleteMyAccount", "s1");
  global.setTimeout = timer;
  bucket.deleteFiles = deleteFiles;
  assert.ok(!has("users/s1"));
  assert.match(JSON.stringify(errors), /no answer/);

  console.log("delete account: all checks passed");
  process.exit(0);
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
