"use strict";
// Run with: node functions/test_placement_contacts.js
// 2026-12-25 (privacy): a visitor's WhatsApp number lives in
// `placement_contacts`, never on the attempt that every teacher reads; an
// attempt from before that day still finishes well and is cleaned up.
const assert = require("node:assert/strict");

process.env.GCLOUD_PROJECT = "demo-placement";
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: "demo-placement"});

const {store, Timestamp, put, read, listOf, installFirestore} = require("./fixtures/memory_firestore");
const uninstall = installFirestore();
const fns = require("./index");
const {cleanPlacementResultsNow} = require("./shared");
const {hashKey} = require("./placement");
uninstall();

const call = (name, uid, data) => fns[name].run({auth: uid ? {uid} : null, data, rawRequest: {}});
const DAY = 86400000;
const NUMBER = "081200001111";
const KEY = "a".repeat(32);
const ago = (ms) => Timestamp.fromMillis(Date.now() - ms);

function seed() {
  store.clear();
  put("users/a1", {role: "admin", name: "Admin Satu"});
  put("users/t1", {role: "teacher", nameIndonesian: "Guru Satu"});
  for (const [i, skill] of ["reading", "listening"].entries()) {
    put(`question_bank/q${i}`, {type: "multiple_choice", sheetCode: "P1", sheetIndex: i, skillCategory: skill,
      question: {prompt: `q${i}`, options: ["A", "B"], correctIndex: 1}});
  }
  put("test_codes/P1", {code: "P1", level: "HSK 1", levelKey: "1", placement: true, active: true, sheetKey: "P1",
    format: {parts: [{skill: "listening", questions: 1, minutes: 2, maxScore: 100},
      {skill: "reading", questions: 1, minutes: 2, maxScore: 100}], passMark: 60}});
  put("test_sessions/s1", {codeId: "P1", token: "ABCDEF", status: "open", placement: true, openedBy: "t1",
    openedByName: "Guru Satu", joinUntil: ago(-600000)});
}
/** An attempt as the version before 2026-12-25 stored it. */
const oldAttempt = (id, more = {}) => put(`test_attempts/${id}`, {codeId: "P1", visitor: true, studentId: "",
  studentName: "Tamu Contoh", visitorName: "Tamu Contoh", visitorWhatsapp: NUMBER, keyHash: hashKey(KEY),
  sessionId: "s1", placement: true, partClocks: true, partIndex: 0, partCount: 2, partStartedAt: [ago(1000)],
  answers: {}, status: "in_progress", startedAt: ago(1000), ...more});
const finish = async (attemptId, key) => {
  await call("submitPlacementPart", null, {attemptId, key, partIndex: 0, answers: {q1: {index: 1}}});
  return call("submitPlacementPart", null, {attemptId, key, partIndex: 1, answers: {q0: {index: 1}}});
};
const onAttempts = () => JSON.stringify(listOf("test_attempts")).includes(NUMBER);

(async () => {
  // A new visitor: the number is apart from the start and reaches the result.
  seed();
  const {attemptId, key} = await call("startPlacement", null, {token: "ABCDEF", name: "Tamu Baru", whatsapp: NUMBER});
  assert.equal(onAttempts(), false);
  assert.equal(read(`placement_contacts/${attemptId}`).whatsapp, NUMBER);
  const done = await finish(attemptId, key);
  assert.deepEqual([done.finished, done.passed], [true, true]);
  assert.ok(!JSON.stringify(done).includes(NUMBER));
  const result = read(`placement_results/${attemptId}`);
  assert.deepEqual([result.name, result.whatsapp], ["Tamu Baru", NUMBER]);
  assert.equal(onAttempts(), false);

  // Opened before the deploy: finishes with its number, before and after the
  // clean-up took it off the attempt.
  for (const cleaned of [false, true]) {
    seed();
    oldAttempt("old");
    if (cleaned) {
      assert.equal((await cleanPlacementResultsNow()).moved, 1);
      assert.equal(onAttempts(), false);
    }
    assert.equal((await finish("old", KEY)).finished, true);
    assert.equal(read("placement_results/old").whatsapp, NUMBER);
  }
  // Its clock ran out and the page is opened again.
  seed();
  oldAttempt("old", {partStartedAt: [ago(DAY)]});
  await call("startPlacement", null, {attemptId: "old", key: KEY});
  put("test_attempts/old", {...read("test_attempts/old"), partStartedAt: [ago(DAY), ago(DAY)]});
  assert.equal((await call("startPlacement", null, {attemptId: "old", key: KEY})).finished, true);
  assert.equal(read("placement_results/old").whatsapp, NUMBER);

  // A forgotten session: the hourly job finishes an old and a new attempt.
  seed();
  oldAttempt("old");
  const fresh = await call("startPlacement", null, {token: "ABCDEF", name: "Tamu Baru", whatsapp: "081200002222"});
  put("test_sessions/s1", {...read("test_sessions/s1"), joinUntil: ago(DAY)});
  await fns.closeForgottenTestSessions.run({});
  assert.equal(read("placement_results/old").whatsapp, NUMBER);
  assert.equal(read(`placement_results/${fresh.attemptId}`).whatsapp, "081200002222");

  // The clean-up: a number that is on the result already is only taken off;
  // a second run finds nothing.
  put("placement_contacts/x", {whatsapp: "1", createdAt: ago(10 * DAY)});
  let r = await cleanPlacementResultsNow();
  assert.deepEqual([r.moved, r.cleared, r.contacts], [1, 0, 0]);
  assert.equal(onAttempts(), false);
  assert.equal(read("placement_contacts/old"), undefined);
  assert.equal(read("test_attempts/old").visitorName, "Tamu Contoh", "the rest of the attempt stays");
  assert.equal((await cleanPlacementResultsNow()).moved, 0);

  // At most 500 a run; the next run takes the rest.
  seed();
  for (let i = 0; i < 501; i += 1) oldAttempt(`o${i}`);
  assert.deepEqual([(await cleanPlacementResultsNow()).moved, (await cleanPlacementResultsNow()).moved], [500, 1]);
  assert.deepEqual([listOf("placement_contacts").length, onAttempts()], [501, false]);

  // After 180 days nothing personal is left: finished, abandoned, or claimed
  // (whose own result keeps it, as before).
  seed();
  const past = {startedAt: ago(181 * DAY)};
  const res = {name: "Tamu Contoh", whatsapp: NUMBER, claimedBy: "", total: 50, finishedAt: ago(181 * DAY)};
  oldAttempt("finished", {...past, finishedAt: ago(181 * DAY)});
  put("placement_results/finished", res);
  oldAttempt("abandoned", past);
  put("placement_contacts/finished", {whatsapp: NUMBER, createdAt: ago(181 * DAY)});
  put("placement_contacts/claimed", {whatsapp: NUMBER, createdAt: ago(181 * DAY)});
  put("placement_results/claimed", {...res, claimedBy: "s9"});
  put("placement_contacts/young", {whatsapp: "2", createdAt: ago(179 * DAY)});
  r = await cleanPlacementResultsNow();
  assert.deepEqual([r.cleared, r.contacts, r.moved], [1, 3, 2]);
  assert.deepEqual(listOf("placement_contacts").map((c) => c.whatsapp), ["2"]);
  const {name, whatsapp, total} = read("placement_results/finished");
  assert.deepEqual([name, whatsapp, total], ["", "", 50]);
  const a = read("test_attempts/finished");
  assert.deepEqual([a.visitorName, a.studentName, a.visitorWhatsapp], ["", "", undefined]);
  assert.equal(read("placement_results/claimed").whatsapp, NUMBER);

  // An admin deletes the attempt: the number goes too.
  seed();
  const reset = await call("startPlacement", null, {token: "ABCDEF", name: "Tamu Baru", whatsapp: NUMBER});
  await call("resetTestAttempt", "a1", {resultId: reset.attemptId, reason: "x"});
  assert.deepEqual([listOf("test_attempts").length, listOf("placement_contacts").length], [0, 0]);

  console.log("placement contacts: all checks passed");
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
