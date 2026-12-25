"use strict";
// Run with: node functions/test_quiz_handlers.js
// The Quiz functions themselves (owner 2026-12-22) against a small in-memory
// Firestore: the words of a level come first, the word list keeps closed
// levels closed, missed words come back by days, the first level of a day
// refreshes the progress summary and never fails because of it.
const assert = require("node:assert/strict");
const Module = require("node:module");

process.env.GCLOUD_PROJECT = "demo-quiz";
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: "demo-quiz"});

const store = new Map(); // "collection/id" -> data
const NOW = {sentinel: "now"};
const stamp = (at) => ({at, toMillis: () => at});
const clone = (v) => {
  if (v === undefined) throw new Error("Firestore refuses undefined");
  if (v === NOW) return stamp(Date.now());
  if (v === null || typeof v !== "object") return v;
  if (Array.isArray(v)) return v.map(clone);
  return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, clone(x)]));
};
/** `set` as Firestore does it: whole, or only the named fields. */
function setDoc(ref, data, options) {
  const fields = options && options.mergeFields;
  assert.ok(fields || !options, "only mergeFields is faked");
  if (!fields) return store.set(ref.path, clone(data));
  const out = clone(store.get(ref.path) || {});
  for (const path of fields) {
    const keys = path.split(".");
    const last = keys.pop();
    let from = data;
    let to = out;
    for (const k of keys) {
      from = from[k];
      to = to[k] = to[k] || {};
    }
    assert.ok(last in from, `no ${path} in the data`);
    to[last] = clone(from[last]);
  }
  store.set(ref.path, out);
}
function docRef(path) {
  const ref = {path, id: path.split("/").pop()};
  ref.get = async () => {
    const data = store.get(path);
    return {exists: data !== undefined, data: () => (data === undefined ? undefined : clone(data))};
  };
  ref.set = async (d, o) => setDoc(ref, d, o);
  return ref;
}
const db = {
  doc: docRef,
  collection: (col) => ({doc: (id) => docRef(`${col}/${id}`)}),
  runTransaction: async (fn) => {
    const jobs = [];
    const out = await fn({
      get: (ref) => ref.get(),
      set: (...a) => jobs.push(() => setDoc(...a)),
      delete: (ref) => jobs.push(() => store.delete(ref.path)),
    });
    jobs.forEach((j) => j());
    return out;
  },
};
const load = Module._load;
Module._load = function(name, ...rest) {
  if (name === "firebase-admin/firestore") {
    return {getFirestore: () => db, Timestamp: class {}, FieldValue: {serverTimestamp: () => NOW}};
  }
  if (name === "firebase-admin/app") return {initializeApp: () => {}};
  return load.call(this, name, ...rest);
};
const shared = require("./shared");
const refreshed = [];
let refreshFails = false;
shared.refreshProgressSummary = async (uid) => {
  assert.ok(store.get(`quiz_progress/${uid}`).lastPlayedAt, "refreshed after the level is saved");
  refreshed.push(uid);
  if (refreshFails) throw new Error("summary down");
};
const logged = [];
shared.logger.error = (...a) => logged.push(a);
const fns = require("./handlers/quiz");
Module._load = load;
const quiz = require("./quiz");

const call = (name, uid, data) => fns[name].run({auth: uid ? {uid} : undefined, data, rawRequest: {}});
const reason = (want) => (e) => {
  assert.equal(e.details && e.details.reason, want, e.message);
  return true;
};
const code = (want) => (e) => {
  assert.equal(e.code, want, e.message);
  return true;
};
const list = quiz.loadWords()[1];
/** The right answers of the open attempt, wrong ones for the words of [wrong]. */
function answersFor(uid, wrong = []) {
  const t = store.get(`quiz_attempts/${uid}`);
  const opts = {listen: t.listen, lang: t.lang, rules: t.rules};
  const level = t.levelNo === 0 ? quiz.buildMistakeLevel(list, t.missed, t.seed, [], opts) :
    quiz.buildLevel(list, t.levelNo, t.seed, [], opts);
  return Object.fromEntries(level.questions.map((x) =>
    [x.id, wrong.includes(x.word) ? (x.answer + 1) % 4 : x.answer]));
}

(async () => {
  store.set("users/s1", {role: "student", level: "HSK 1"});
  store.set("users/wait", {role: "student", level: "HSK 1", status: "pending"});
  store.set("users/t1", {role: "teacher"});

  // The words first: the level's new words, never which question asks them.
  const start = await call("startQuizLevel", "s1", {hsk: 1, levelNo: 1, lang: "en"});
  assert.deepEqual(start.newWords.map((w) => w.hanzi), list.slice(0, 5).map((w) => w.s));
  assert.deepEqual(Object.keys(start.newWords[0]), ["hanzi", "pinyin", "meaning"]);
  assert.equal(start.newWords[0].meaning, quiz.meaningOf(list[0], "en"));
  assert.equal(start.passedBefore, false);
  assert.ok(start.questions.every((x) => !("answer" in x) && !("word" in x)));

  // Reading for a long time costs nothing; the level is stamped as practice.
  store.get("quiz_attempts/s1").startedAt = {at: 1};
  const [a, b] = list.map((w) => w.s);
  const done = await call("finishQuizLevel", "s1", {hsk: 1, levelNo: 1, answers: answersFor("s1", [a, b])});
  assert.equal(done.unlocked, done.passed ? 2 : 1);
  assert.deepEqual([done.missed, done.missedDue, done.missedNext], [2, 2, ""]);
  const saved = store.get("quiz_progress/s1");
  assert.deepEqual(saved.missed.hsk1, [a, b], "a plain list, as old apps read it");
  assert.equal(saved.missedInfo.hsk1[a].right, 0);
  assert.ok(saved.lastPlayedAt && saved.updatedAt);
  assert.deepEqual(refreshed, ["s1"]);

  // Practise them: right once, so they rest; the summary being down is only
  // logged.
  refreshFails = true;
  const yesterday = stamp(Date.now() - 24 * 60 * 60 * 1000);
  store.set("quiz_progress/s1", {...saved, lastPlayedAt: yesterday, missed: {...saved.missed, hsk2: ["x"]}});
  const round = await call("startQuizLevel", "s1", {hsk: 1, mistakes: true});
  assert.deepEqual([round.kind, round.questions.length, round.newWords, round.passedBefore],
      ["mistakes", 2, [], false]);
  const rest = await call("finishQuizLevel", "s1", {hsk: 1, mistakes: true, answers: answersFor("s1")});
  assert.deepEqual([rest.missed, rest.missedDue], [2, 0]);
  assert.match(rest.missedNext, /^\d{8}$/);
  assert.equal(logged.length, 1);
  assert.deepEqual(refreshed, ["s1", "s1"], "a new day");
  refreshFails = false;
  assert.deepEqual(store.get("quiz_progress/s1").missed.hsk2, ["x"], "other levels stay");
  const over = (await call("quizOverview", "s1", {})).paths[0];
  assert.deepEqual([over.missed, over.missedDue, over.missedNext], [2, 0, rest.missedNext]);

  // Nothing is due: practising still works and changes nothing. Once they
  // are due, the second right answer takes them off, days and all.
  await call("startQuizLevel", "s1", {hsk: 1, mistakes: true});
  assert.equal((await call("finishQuizLevel", "s1", {hsk: 1, mistakes: true, answers: answersFor("s1")})).missed, 2);
  const doc = store.get("quiz_progress/s1");
  doc.missedInfo.hsk1[a].dueDay = "20260101";
  assert.equal((await call("quizOverview", "s1", {})).paths[0].missedDue, 1);
  await call("startQuizLevel", "s1", {hsk: 1, mistakes: true});
  await call("finishQuizLevel", "s1", {hsk: 1, mistakes: true, answers: answersFor("s1")});
  assert.deepEqual(store.get("quiz_progress/s1").missed.hsk1, [b]);
  assert.deepEqual(Object.keys(store.get("quiz_progress/s1").missedInfo.hsk1), [b]);
  assert.equal(refreshed.length, 2, "more levels on the same day do not refresh again");
  assert.ok(store.get("quiz_progress/s1").lastPlayedAt.at > yesterday.at, "but every level is stamped");

  // A missed word that is no longer on the word list leaves with the next
  // level, so the progress report counts what the Quiz shows.
  store.set("quiz_progress/s1", {missed: {hsk1: ["旧词", b]}, missedInfo: {hsk1: {"旧词": {right: 1, dueDay: "20260101"}}}});
  await call("startQuizLevel", "s1", {hsk: 1, levelNo: 1});
  const cleaned = await call("finishQuizLevel", "s1", {hsk: 1, levelNo: 1, answers: answersFor("s1", [b])});
  assert.deepEqual(store.get("quiz_progress/s1").missed.hsk1, [b]);
  assert.deepEqual(Object.keys(store.get("quiz_progress/s1").missedInfo.hsk1), [b]);
  assert.equal(cleaned.missed, 1);

  // More than ten missed: a round takes ten, and keeps them for the check.
  store.set("quiz_progress/s1", {missed: {hsk1: list.slice(0, 25).map((w) => w.s)}});
  const ten = await call("startQuizLevel", "s1", {hsk: 1, mistakes: true});
  assert.equal(ten.questions.length, 10);
  assert.equal(store.get("quiz_attempts/s1").missed.length, 10);

  // The word list: only opened levels of an allowed HSK level.
  store.set("quiz_progress/s1", {hsk1: {unlocked: 3, best: {"1": 80, "2": 80}}});
  const words = await call("quizLevelWords", "s1", {hsk: 1, lang: "id"});
  assert.deepEqual([words.unlocked, words.levels.map((l) => l.levelNo)], [3, [1, 2, 3]]);
  assert.deepEqual(words.levels.flatMap((l) => l.words.map((w) => w.hanzi)), list.slice(0, 15).map((w) => w.s));
  assert.equal(words.levels[0].words[0].meaning, quiz.meaningOf(list[0], "id"));
  assert.equal((await call("startQuizLevel", "s1", {hsk: 1, levelNo: 2})).passedBefore, true);
  store.set("quiz_progress/s1", {hsk1: {unlocked: 999}});
  assert.equal((await call("quizLevelWords", "s1", {hsk: 1})).levels.flatMap((l) => l.words).length, list.length);
  await assert.rejects(call("quizLevelWords", "s1", {hsk: 2}), reason("hsk-locked"));
  await assert.rejects(call("quizLevelWords", "s1", {hsk: 9}), code("invalid-argument"));
  await assert.rejects(call("quizLevelWords", "wait", {hsk: 1}), reason("not-approved"));
  await assert.rejects(call("quizLevelWords", "t1", {hsk: 1}), code("permission-denied"));
  await assert.rejects(call("quizLevelWords", null, {hsk: 1}), code("unauthenticated"));

  // The questions and answers wait in the attempt: an admin's edit of the
  // lists (a lower one, or this one) never breaks a running level.
  store.set("users/s4", {role: "student", level: "HSK 2"});
  const {forgetQuizData} = require("./quiz_data");
  const edit = (hsk, words, version) => {
    store.set(`quiz_words/hsk${hsk}`, {hsk, words, version});
    forgetQuizData();
  };
  const right = () => Object.fromEntries(store.get("quiz_attempts/s4").questions.map((q) => [q.id, q.answer]));
  const second = quiz.loadWords()[2];
  await call("startQuizLevel", "s4", {hsk: 2, levelNo: 1});
  assert.equal(store.get("quiz_attempts/s4").kind, "learn");
  edit(1, list.slice(0, 20), 1);
  let ended = await call("finishQuizLevel", "s4", {hsk: 2, levelNo: 1, answers: right()});
  assert.deepEqual([ended.score, ended.unlocked], [100, 2]);
  await call("startQuizLevel", "s4", {hsk: 2, levelNo: 1});
  const gone = second[0].s;
  const wrongs = {...right()};
  for (const q of store.get("quiz_attempts/s4").questions) wrongs[q.id] = (q.answer + 1) % 4;
  edit(2, second.slice(1), 1);
  ended = await call("finishQuizLevel", "s4", {hsk: 2, levelNo: 1, answers: wrongs});
  assert.equal(ended.score, 0);
  assert.ok(ended.missed > 0 && !store.get("quiz_progress/s4").missed.hsk2.includes(gone),
      "a word that left the list is not practised");
  // The mistakes round too.
  await call("startQuizLevel", "s4", {hsk: 2, mistakes: true});
  edit(1, list, 2);
  assert.equal((await call("finishQuizLevel", "s4", {hsk: 2, mistakes: true, answers: right()})).score, 100);
  // An attempt from before 2026-12-25 has only its seed: marked as before,
  // and started again when its list changed.
  const oldAttempt = async () => {
    await call("startQuizLevel", "s4", {hsk: 2, levelNo: 1});
    const {questions, kind, ...rest} = store.get("quiz_attempts/s4");
    const answers = right();
    store.set("quiz_attempts/s4", rest);
    return answers;
  };
  const kept = await oldAttempt();
  assert.equal((await call("finishQuizLevel", "s4", {hsk: 2, levelNo: 1, answers: kept})).score, 100);
  const stale = await oldAttempt();
  edit(2, second, 2);
  await assert.rejects(call("finishQuizLevel", "s4", {hsk: 2, levelNo: 1, answers: stale}), reason("no-attempt"));

  console.log("quiz handlers: all checks passed");
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
