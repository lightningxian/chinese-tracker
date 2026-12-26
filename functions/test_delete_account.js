"use strict";
// Run with: node functions/test_delete_account.js
// Deleting an account (owner 2026-12-23): the profile photo and the exercise
// answers in the marking queue go too, a supervised test keeps its marking,
// a second run does no harm and a Storage failure never stops the rest.
// Review 2026-12-26: nothing the app keeps beside the centre's records stays.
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
const {refreshProgressSummary, syncLeaderboardEntry, bookSessionTx} = require("./shared");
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

/** Everything else the app keeps about [id]; day texts are Jakarta days. */
const day = (n) => new Date(Date.now() + 7 * 3600000 + n * 86400000).toISOString().slice(0, 10);
function seedTraces(id) {
  put(`progress_summary/${id}`, {studentId: id, studentName: "Rina", listed: true});
  put(`promotion_progress/${id}`, {studentId: id});
  put(`level_promotions/${id}_2`, {studentId: id, studentName: "Rina", status: "waiting"});
  put(`users/${id}/level_history/h1`, {to: "HSK 2"});
  put(`leaderboards/T1/entries/${id}`, {studentNameChinese: "丽娜", total: 90});
  put(`progress_notes/n_${id}`, {studentId: id, text: "a note"});
  put(`notifications/b_${id}`, {userId: id, title: "hello"});
  put(`push_tokens/p_${id}`, {uid: id});
  put(`waitlist/w9_${id}`, {sessionId: "w9", studentId: id});
  put(`quiz_progress/${id}`, {levels: {}});
  put(`exercise_attempts/x_${id}`, {studentId: id});
  put(`student_progress/l_${id}`, {studentId: id});
  put(`exercise_assignments/a_${id}`, {studentId: id});
  put(`placement_results/pl_${id}`, {claimedBy: id, whatsapp: "0800", name: "Rina", total: 200});
  put(`placement_contacts/pl_${id}`, {whatsapp: "0800"});
  put(`test_attempts/pl_${id}`, {visitorWhatsapp: "0800"});
  put(`student_class_terms/v_${id}`, {studentId: id, status: "active", sessionsBooked: 2, totalSessions: 8});
  // Put on a one-off class by a teacher: no booking.
  put(`attendance/oneoff_${id}`, {studentId: id, sessionId: "oneoff", sessionDate: day(3),
    attended: true, joinedBy: "teacher", studentName: "Rina"});
  for (const [sid, n, more] of [["past", -3, {closed: true, attended: true}], ["now", -1, {}], ["next", 2, {}]]) {
    put(`attendance/${sid}_${id}`, {studentId: id, sessionId: sid, sessionDate: day(n), booked: true,
      studentName: "Rina", studentNameChinese: `丽娜${id}`, classTermId: `v_${id}`, ...more});
  }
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
  const dump = () => JSON.stringify([...store.entries()].filter(([k]) => !/^(audit_logs|deleted_accounts)\//.test(k)));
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

  // Review 2026-12-26: a student with everything. What names them goes, the
  // centre's records stay, the coming seat is free again.
  seed();
  put("class_sessions/past", {sessionDate: day(-3), startMinutes: 600, bookedCount: 2, isConcluded: true});
  put("class_sessions/now", {sessionDate: day(-1), startMinutes: 600, bookedCount: 2});
  put("class_sessions/next", {sessionDate: day(2), startMinutes: 600, bookedCount: 2, capacity: 8});
  seedTraces("s1");
  seedTraces("s10");
  const theirs = () => [...store.keys()].filter((k) => /s10$|s10_|s10\//.test(k)).sort();
  const before10 = theirs();
  await call("deleteMyAccount", "s1");
  const left = [...store.keys()].filter((k) => /s1$|s1_|s1\//.test(k)).sort();
  assert.deepEqual(left, ["attendance/c1_s1", "attendance/now_s1", "attendance/past_s1", "deleted_accounts/s1",
    "exercise_results/ex_s1", "marking_items/T1_s1_q9", "placement_results/pl_s1",
    "student_class_terms/v_s1", "test_attempts/pl_s1", "test_results/T1_s1"]);
  assert.deepEqual([read("placement_results/pl_s1").whatsapp, read("placement_results/pl_s1").total,
    "visitorWhatsapp" in read("test_attempts/pl_s1")], ["", 200, false]);
  assert.deepEqual(["past", "now", "next"].map((id) => read(`class_sessions/${id}`).bookedCount), [2, 2, 1]);
  assert.equal(read("student_class_terms/v_s1").sessionsBooked, 1, "only the coming booking went back");
  // The neighbour keeps everything.
  assert.deepEqual(theirs(), before10);

  // Classmates no longer see the name, staff still have the record.
  const rosters = require("./rosters");
  for (const id of ["past", "now"]) {
    await rosters.refreshRoster(db, id);
    assert.deepEqual(read(`class_rosters/${id}`).names, ["丽娜s10"]);
  }
  assert.equal(read("attendance/past_s1").studentName, "Rina");
  assert.ok(!has("attendance/oneoff_s1") && has("attendance/oneoff_s10"),
      "off a coming class staff put them on, or its close charges the voucher");
  assert.equal(rosters.changesRoster({sessionId: "past", attended: true, studentName: "R"},
      {sessionId: "past", attended: true, studentName: "R", accountDeleted: true}), true);

  // Nothing brings them back: a late trigger, a marked test, the daily class-day run.
  put("progress_summary/s1", {studentName: "Rina", listed: true});
  assert.equal(await refreshProgressSummary("s1"), null);
  assert.ok(!has("progress_summary/s1"));
  await syncLeaderboardEntry("T1", "s1", {...read("test_results/T1_s1"), status: "final", total: 90});
  assert.ok(!has("leaderboards/T1/entries/s1"));
  await assert.rejects(bookSessionTx("s1", "next", Date.now(), "class_day"), /Student not found/);

  // The account is deleted while a summary is being counted: it is not written.
  put("users/s1", {role: "student", nameIndonesian: "Rina", level: "HSK 2"});
  const run = db.runTransaction;
  db.runTransaction = async (fn) => {
    store.delete("users/s1");
    return run(fn);
  };
  assert.equal(await refreshProgressSummary("s1"), null);
  db.runTransaction = run;
  assert.ok(!has("progress_summary/s1"));

  // Somebody deleted before this change: Rebuild progress summaries cleans up.
  seedTraces("old");
  // A trigger took the summary away already: the kept records still name them.
  store.delete("progress_summary/old");
  put("test_results/T1_old", {studentId: "old", codeId: "T1", status: "final", total: 90});
  // A visitor's test has no person behind it.
  put("test_results/T9_visitor", {studentId: "", visitor: true});
  const rebuilt = await call("rebuildProgressSummaries", "a1");
  assert.equal(rebuilt.cleaned, 1);
  assert.ok(!has("progress_summary/old") && !has("level_promotions/old_2") && has("attendance/past_old"));
  assert.ok(has("deleted_accounts/old") && !has("progress_notes/n_old") && !has("leaderboards/T1/entries/old"));
  assert.ok(has("progress_summary/s10") && !has("deleted_accounts/s10"));
  assert.equal((await call("rebuildProgressSummaries", "a1")).cleaned, 0);

  console.log("delete account: all checks passed");
  process.exit(0);
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
