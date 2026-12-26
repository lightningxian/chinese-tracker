"use strict";
// Run with: node functions/test_preview.js
// Preview accounts (owner 2026-12-22): the server refuses them everywhere but
// on a short list, that list writes nothing about a real person, and only the
// owning admin opens, closes and removes them.
const assert = require("node:assert/strict");

process.env.GCLOUD_PROJECT = "demo-preview";
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: "demo-preview"});

const {store, Timestamp, write, put, read, listOf, installFirestore} =
  require("./fixtures/memory_firestore");

const signIns = new Map(); // uid -> {email, password}
const revoked = [];
let updateFails = false;
const auth = {
  createUser: async ({email, password, displayName}) => {
    const uid = `auth${signIns.size + 1}${Math.random().toString(36).slice(2, 6)}`;
    signIns.set(uid, {email, password, displayName});
    return {uid};
  },
  getUser: async (uid) => {
    if (!signIns.has(uid)) throw Object.assign(new Error("none"), {code: "auth/user-not-found"});
    return {uid, ...signIns.get(uid)};
  },
  updateUser: async (uid, {password}) => {
    if (updateFails) throw Object.assign(new Error("down"), {code: "auth/internal-error"});
    signIns.get(uid).password = password;
  },
  deleteUser: async (uid) => {
    if (!signIns.delete(uid)) throw Object.assign(new Error("none"), {code: "auth/user-not-found"});
  },
  revokeRefreshTokens: async (uid) => revoked.push(uid),
};
const uninstall = installFirestore({auth});
const fns = require("./index");
uninstall();
const quiz = require("./quiz");
const {searchFieldsOf} = require("./user_search");

const call = (name, uid, data = {}) => fns[name].run({
  auth: uid ? {uid, token: {auth_time: Date.now() / 1000}} : undefined, data,
  rawRequest: {headers: {}, socket: {remoteAddress: "10.0.0.1"}}});
const reason = (want) => (e) => {
  assert.equal(e.details && e.details.reason, want, e.stack);
  return true;
};
const code = (want) => (e) => {
  assert.equal(e.code, want, e.stack);
  return true;
};
/** Everything stored, to prove that a call changed nothing. */
const dump = (skip = []) => JSON.stringify([...store.entries()]
    .filter(([k]) => !skip.some((col) => k.startsWith(`${col}/`))));
const later = () => new Timestamp(Date.now() + 3600000);
const preview = (role, previewOf, more = {}) => ({role: `preview_${role}`, previewOwner: "a1", previewOf,
  name: "Admin", email: "preview-1@preview.easy-study.id", level: "HSK 1", active: true,
  previewUntil: later(), previewSession: "s", ...more});

function seed() {
  store.clear();
  signIns.clear();
  put("users/a1", {role: "admin", name: "Admin Satu", active: true});
  put("users/a2", {role: "admin", name: "Admin Dua"});
  put("users/s1", {role: "student", nameIndonesian: "Rina", level: "HSK 4"});
  put("users/s2", {role: "student", nameIndonesian: "Budi", level: "HSK 1"});
  put("users/wait", {role: "student", status: "pending"});
  put("users/off", {role: "student", active: false});
  put("users/t1", {role: "teacher", nameIndonesian: "Laoshi"});
  put("users/p1", {role: "parent", studentIds: ["s1"]});
  put("users/vs", preview("student", "s1"));
  put("users/ss", preview("student", ""));
  put("users/vt", preview("teacher", "t1"));
  put("users/st", preview("teacher", ""));
  put("users/vp", preview("parent", "p1"));
  put("users/sp", preview("parent", "", {studentIds: ["ss"]}));
  for (const [i, id] of ["q1", "q2"].entries()) {
    put(`question_bank/${id}`, {type: "multiple_choice", sheetCode: "S1", sheetIndex: i,
      question: {prompt: id, options: ["A", "B", "C"], correctIndex: 1, explanation: "why"}});
  }
  put("question_bank/q3", {type: "essay", sheetCode: "S1", sheetIndex: 2, question: {prompt: "写一写"}});
  put("exercises/ex", {title: "Lesson 4", bankSheets: ["S1"], isPublished: true, timeLimitMinutes: 10});
  put("exercises/other", {title: "Not assigned", bankSheets: ["S1"], isPublished: true});
  put("exercises/draft", {title: "Draft", bankSheets: ["S1"], isPublished: false});
  put("exercise_assignments/ex_s1", {exerciseId: "ex", studentId: "s1"});
  put("exercise_results/r1", {studentId: "s1", exerciseId: "ex", score: 50, points: {q1: {earned: 1, max: 1}}});
  put("exercise_results/r2", {studentId: "s2", exerciseId: "ex", score: 50, points: {q1: {earned: 1, max: 1}}});
}
const answers = {q1: {index: 1}, q2: {index: 0}, q3: {text: "我写了。"}};

/** Callables with no sign-in at all: a preview gets no more than a visitor. */
const PUBLIC = ["placementMenu", "reportPlacementEvent", "resolveChildCode", "resolveLinkCode",
  "resolvePlacementResult", "startPlacement", "submitPlacementPart"];
/** The whole list a preview may call. A new name here needs a review. */
const OPEN = {
  finishExercise: ["student"],
  finishQuizLevel: ["student"],
  getExerciseReview: ["student", "teacher", "parent"],
  getTestReview: ["student"],
  quizLevelWords: ["student"],
  quizOverview: ["student"],
  startExercise: ["student"],
  startQuizLevel: ["student"],
};
/** Arguments that get past the checks before the gate, where there are any. */
const ARGS = {
  linkChild: {code: "ABCDEF"},
  cancelBooking: {sessionId: "c1", studentId: "s1"},
  bookSession: {sessionId: "c1", studentId: "s1"},
  createInvoice: {studentId: "s1", priceItemId: "package8", acceptedTerms: true},
};

async function gate() {
  const callables = Object.keys(fns).filter((n) => fns[n].__endpoint && fns[n].__endpoint.callableTrigger);
  assert.ok(callables.length > 60, `only ${callables.length} callables found`);
  assert.equal(PUBLIC.concat(Object.keys(OPEN)).filter((n) => !callables.includes(n)).length, 0);
  for (const name of callables) {
    if (PUBLIC.includes(name)) continue;
    seed();
    await assert.rejects(call(name, null, ARGS[name]), code("unauthenticated"), name);
    for (const [uid, kind] of [["vs", "student"], ["ss", "student"], ["vt", "teacher"], ["st", "teacher"],
      ["vp", "parent"], ["sp", "parent"]]) {
      seed();
      const before = dump(["rate_limits"]);
      let error = null;
      try {
        await call(name, uid, ARGS[name]);
      } catch (e) {
        error = e;
      }
      if ((OPEN[name] || []).includes(kind)) {
        assert.notEqual(error && error.code, "permission-denied", `${name} must be open to ${uid}`);
      } else {
        assert.ok(error, `${name} accepted ${uid}`);
        assert.equal(error.code, "permission-denied", `${name} ${uid}: ${error.stack}`);
        assert.equal(dump(["rate_limits"]), before, `${name} wrote something for ${uid}`);
        assert.equal(signIns.size, 0);
      }
    }
  }

  // The gate itself: closed when it has run out, when it is off, when its
  // admin is no longer one, when the person may not be viewed any more.
  const closed = [
    {previewUntil: new Timestamp(Date.now() - 1)}, {previewUntil: null}, {previewOwner: "t1"},
    {previewOwner: ""}, {previewOf: "wait"}, {previewOf: "off"}, {previewOf: "t1"}, {previewOf: "p1"},
    {previewOf: "a2"}, {previewOf: "gone"}, {previewOf: "ss"}, {role: "preview_admin"}, {role: "preview_"},
  ];
  for (const more of closed) {
    seed();
    put("users/vs", preview("student", "s1", more));
    await assert.rejects(call("quizOverview", "vs"), reason("preview"), JSON.stringify(more));
  }
  seed();
  put("users/a1", {role: "admin", active: false});
  await assert.rejects(call("quizOverview", "vs"), reason("preview"));
  put("users/vs", preview("student", "s1", {active: false}));
  await assert.rejects(call("quizOverview", "vs"), code("permission-denied"));
}

async function exercises() {
  // Homework of the real person: played and marked, nothing kept.
  seed();
  let before = dump();
  const start = await call("startExercise", "vs", {exerciseId: "ex"});
  assert.deepEqual(start.questions.map((q) => q.id), ["q1", "q2", "q3"]);
  assert.ok(!JSON.stringify(start).includes("correctIndex"));
  const body = {exerciseId: "ex", answers, submitId: "abcd1234", durationSeconds: 60};
  const done = await call("finishExercise", "vs", body);
  assert.deepEqual([done.resultId, done.late, done.status, done.attemptNo, done.correct, done.open],
      ["", false, "pending_marking", null, 1, 1]);
  assert.deepEqual(done.review.map((r) => r.questionId), ["q1", "q2", "q3"]);
  assert.deepEqual(done.review[1].correctAnswer, {index: 1});
  assert.ok("words" in done && "transcripts" in done);
  assert.equal(dump(), before, "a preview keeps nothing");
  // The real student's own sending is the control: the same call writes.
  const real = await call("finishExercise", "s1", body);
  assert.equal(real.resultId, "ex_s1_abcd1234");
  assert.deepEqual(Object.keys(done).sort(), Object.keys(real).sort(), "the app reads the same fields");
  // A saved result with that id is not handed out in place of the new marks.
  assert.equal((await call("finishExercise", "vs", {...body, answers: {}})).resultId, "");

  // Only their homework; the sample student may try every published one.
  await assert.rejects(call("startExercise", "vs", {exerciseId: "other"}), code("permission-denied"));
  await assert.rejects(call("finishExercise", "vs", {exerciseId: "other", answers}), code("permission-denied"));
  before = dump();
  assert.equal((await call("startExercise", "ss", {exerciseId: "other"})).questionCount, 3);
  assert.equal((await call("finishExercise", "ss", {exerciseId: "other", answers})).resultId, "");
  await assert.rejects(call("startExercise", "ss", {exerciseId: "draft"}), code("failed-precondition"));
  assert.equal(dump(), before);

  // A timed exam: a full clock, no attempt, no "start first" at the end, also
  // while the real student sits it (their attempt stays open).
  for (const id of ["q1", "q2", "q3"]) put(`question_bank/${id}`, {...read(`question_bank/${id}`), category: "exam"});
  put("exercise_attempts/ex_s1", {studentId: "s1", exerciseId: "ex", attemptNo: 2,
    startedAt: new Timestamp(Date.now() - 300000)});
  before = dump();
  for (const uid of ["vs", "ss"]) {
    const exam = await call("startExercise", uid, {exerciseId: "ex"});
    assert.deepEqual([exam.remainingSeconds, exam.attemptNo, exam.oneAttempt], [600, 1, true]);
    const end = await call("finishExercise", uid, body);
    assert.deepEqual([end.resultId, end.attemptNo, end.late], ["", 1, false]);
  }
  const peek = await call("startExercise", "vs", {exerciseId: "ex", peek: true});
  assert.deepEqual([peek.started, peek.attemptNo], [true, 2], "the start screen is the student's own");
  assert.equal(dump(), before);

  // Reviews: the previewed student's own; a teacher's preview any student's.
  seed();
  before = dump();
  assert.equal((await call("getExerciseReview", "vs", {resultId: "r1"})).studentId, "s1");
  for (const uid of ["vs", "ss"]) {
    await assert.rejects(call("getExerciseReview", uid, {resultId: "r2"}), code("permission-denied"));
  }
  for (const uid of ["vt", "st"]) assert.equal((await call("getExerciseReview", uid, {resultId: "r2"})).score, 50);
  // A parent's preview: the children of that parent, no one else's.
  assert.equal((await call("getExerciseReview", "vp", {resultId: "r1"})).studentId, "s1");
  await assert.rejects(call("getExerciseReview", "vp", {resultId: "r2"}), code("permission-denied"));
  for (const resultId of ["r1", "r2"]) {
    await assert.rejects(call("getExerciseReview", "sp", {resultId}), code("permission-denied"));
  }
  put("users/p1", {role: "parent", studentIds: ["s2"]});
  await assert.rejects(call("getExerciseReview", "vp", {resultId: "r1"}), code("permission-denied"), "unlinked");
  put("users/p1", {role: "parent", studentIds: ["s1"], active: false});
  await assert.rejects(call("getExerciseReview", "vp", {resultId: "r1"}), reason("preview"));
  put("users/p1", {role: "parent", studentIds: ["s1"]});
  put("test_codes/H1", {code: "H1", sheetKey: "S1", isActive: true, format: {parts: []}});
  put("test_attempts/H1_s1", {studentId: "s1"});
  before = dump();
  await assert.rejects(call("getTestReview", "vs", {codeId: "H1"}), reason("not-finished"));
  assert.equal(dump(), before);
}

async function quizzes() {
  const list = quiz.loadWords()[1];
  const right = (uid) => {
    const t = read(`quiz_attempts/${uid}`);
    const level = quiz.buildLevel(list, t.levelNo, t.seed, [], {listen: t.listen, lang: t.lang, rules: t.rules});
    return Object.fromEntries(level.questions.map((x) => [x.id, x.answer]));
  };
  // A real person: their path is shown, the play leaves no trace on it.
  seed();
  put("quiz_progress/s1", {hsk1: {unlocked: 3, best: {"1": 80, "2": 80}}, lastPlayedAt: new Timestamp(5)});
  put("quiz_attempts/s1", {hsk: 1, levelNo: 1, seed: "own"});
  let before = dump();
  const over = await call("quizOverview", "vs");
  assert.deepEqual([over.ownHsk, over.paths[0].unlocked], [4, 3]);
  assert.equal((await call("quizLevelWords", "vs", {hsk: 1})).levels.length, 3);
  await call("startQuizLevel", "vs", {hsk: 1, levelNo: 3});
  assert.ok(read("quiz_attempts/vs"), "the attempt is the preview account's");
  const played = await call("finishQuizLevel", "vs", {hsk: 1, levelNo: 3, answers: right("vs")});
  assert.deepEqual([played.passed, played.unlocked], [true, 4], "shown as it would be");
  assert.equal(dump(), before, "and nothing kept, no summary either");

  // The sample student keeps its own path; still no progress summary.
  before = dump(["quiz_progress/ss", "quiz_attempts"]);
  await call("startQuizLevel", "ss", {hsk: 1, levelNo: 1});
  await call("finishQuizLevel", "ss", {hsk: 1, levelNo: 1, answers: right("ss")});
  assert.equal(read("quiz_progress/ss").hsk1.unlocked, 2);
  assert.equal(read("progress_summary/ss"), undefined);
  store.delete("quiz_progress/ss");
  assert.equal(dump(["quiz_attempts"]), before);
  await assert.rejects(call("startQuizLevel", "ss", {hsk: 2, levelNo: 1}), reason("hsk-locked"));
}

async function accounts() {
  seed();
  for (const id of ["vs", "ss", "vt", "st", "vp", "sp"]) store.delete(`users/${id}`);
  for (const uid of ["s1", "t1", "p1"]) {
    for (const name of ["createPreviewAccount", "startPreview", "stopPreview", "removePreviewAccount"]) {
      await assert.rejects(call(name, uid, {kind: "student", id: "s1"}), code("permission-denied"));
    }
  }

  // Create: a role of its own, on no list, closed until it is opened.
  const {id} = await call("createPreviewAccount", "a1", {kind: "student", level: "HSK 3"});
  const made = read(`users/${id}`);
  assert.deepEqual([made.role, made.previewOwner, made.name, made.nameIndonesian, made.level, made.termSize,
    made.active, made.listed, made.previewOf], ["preview_student", "a1", "Admin Student", "Admin Student",
    "HSK 3", 8, true, false, ""]);
  assert.match(made.email, /^preview-[0-9a-f]{16}@preview\.easy-study\.id$/);
  assert.equal(signIns.get(id).email, made.email);
  assert.ok(!("status" in made) && made.previewUntil.toMillis() <= Date.now());
  await assert.rejects(call("quizOverview", id), reason("preview"), "not opened yet");
  const {sameFields} = require("./user_search");
  assert.ok(sameFields(made, searchFieldsOf(made)), "the search trigger has nothing to write");
  await fns.onUserCreated.run({params: {uid: id}, data: {data: () => made}});
  assert.equal(listOf("notifications").length, 0, "no bell");
  for (const bad of [{kind: "admin"}, {}, {kind: "toString"}, {kind: ["parent"]}, {kind: "student", level: "HSK 7"}, {kind: "teacher", name: "x".repeat(61)}]) {
    await assert.rejects(call("createPreviewAccount", "a1", bad), code("invalid-argument"));
  }
  const teacher = await call("createPreviewAccount", "a1", {kind: "teacher", name: " Laoshi Uji ", nameChinese: "老师"});
  assert.deepEqual([read(`users/${teacher.id}`).name, read(`users/${teacher.id}`).nameChinese,
    "level" in read(`users/${teacher.id}`)], ["Laoshi Uji", "老师", false]);

  // A profile that cannot be written leaves no sign-in behind.
  const set = write.set;
  write.set = () => {
    throw new Error("down");
  };
  await assert.rejects(call("createPreviewAccount", "a1", {kind: "student"}));
  write.set = set;
  assert.equal(signIns.size, 2);

  // Open the sample: a one-time password, four hours, the level of the pick.
  const open = await call("startPreview", "a1", {id, level: "HSK 5"});
  assert.deepEqual([open.id, open.email, open.kind, open.viewUid], [id, made.email, "student", ""]);
  assert.equal(open.password.length, 32);
  assert.equal(signIns.get(id).password, open.password);
  assert.ok(Math.abs(open.expiresAtMs - Date.now() - 4 * 3600000) < 5000);
  assert.deepEqual([read(`users/${id}`).level, read(`users/${id}`).previewSession, read(`users/${id}`).previewUntil.toMillis()],
      ["HSK 5", open.session, open.expiresAtMs]);
  assert.equal((await call("quizOverview", id)).ownHsk, 5);

  // Stand for a real person: the first account of the kind; audit-logged.
  const view = await call("startPreview", "a1", {viewUid: "s1", level: "HSK 2"});
  assert.deepEqual([view.id, view.viewUid, view.kind, read(`users/${id}`).previewOf], [id, "s1", "student", "s1"]);
  assert.equal(read(`users/${id}`).level, "HSK 5", "only a sample's level is set");
  assert.notEqual(view.password, open.password);
  assert.equal((await call("quizOverview", id)).ownHsk, 4);
  const seen = listOf("audit_logs").filter((l) => l.action === "preview.view");
  assert.deepEqual(seen.map((l) => [l.actorId, l.targetId, l.detail]), [["a1", "s1", "student"]]);
  assert.equal((await call("startPreview", "a1", {viewUid: "t1"})).id, teacher.id);
  for (const p of [open.password, view.password]) assert.ok(!dump().includes(p), "the password is not stored");
  // A parent (owner 2026-12-23): made by the first view, no level. Viewing one
  // copies no real child into the account; the sample's children are the
  // admin's own sample students, as they are at that moment.
  const parent = await call("startPreview", "a1", {viewUid: "p1", level: "HSK 2"});
  const pOf = (field) => read(`users/${parent.id}`)[field];
  assert.deepEqual([parent.kind, parent.viewUid, pOf("role"), pOf("name"), pOf("previewOf"), pOf("level"), pOf("studentIds"), pOf("listed")],
      ["parent", "p1", "preview_parent", "Admin Parent", "p1", undefined, undefined, false]);
  assert.deepEqual(listOf("audit_logs").filter((l) => l.action === "preview.view").map((l) => l.detail),
      ["student", "teacher", "parent"]);
  const sample = await call("startPreview", "a1", {id: parent.id});
  assert.deepEqual([sample.kind, sample.viewUid, pOf("previewOf"), pOf("studentIds")], ["parent", "", "", [id]]);
  put("users/other", preview("student", "", {previewOwner: "a2"}));
  const second = await call("createPreviewAccount", "a1", {kind: "student"});
  // The level picked on a sample student's card counts here too; an id that is
  // not one of the admin's sample students changes nothing.
  await call("startPreview", "a1", {id: parent.id, childLevels: {[second.id]: "HSK 4", s1: "HSK 6", other: "HSK 6"}});
  assert.deepEqual([...pOf("studentIds")].sort(), [id, second.id].sort());
  assert.deepEqual([second.id, "s1", "other"].map((x) => read(`users/${x}`).level),
      ["HSK 4", "HSK 4", "HSK 1"], "only the sample student's level changes");
  await call("startPreview", "a1", {viewUid: "p1", childLevels: {[second.id]: "HSK 5"}});
  assert.equal(read(`users/${second.id}`).level, "HSK 4", "a real parent's view changes no level");
  await assert.rejects(call("startPreview", "a1", {id: parent.id, childLevels: {[second.id]: "HSK 9"}}), code("invalid-argument"));
  for (const x of [second.id, parent.id]) await call("removePreviewAccount", "a1", {id: x});
  store.delete("users/other");
  put("users/p1", {role: "parent", studentIds: ["s1"], active: false});
  for (const viewUid of ["wait", "off", "p1", "a2", "a1", "gone", id]) {
    await assert.rejects(call("startPreview", "a1", {viewUid}), reason("cannot-view"), viewUid);
  }
  await assert.rejects(call("startPreview", "a1", {id: teacher.id, viewUid: "s1"}), code("invalid-argument"));
  await assert.rejects(call("startPreview", "a1", {}), code("invalid-argument"));

  // Another admin's account and a real account: neither opened nor removed.
  const count = store.size;
  for (const [uid, target] of [["a2", id], ["a1", "s1"], ["a1", "t1"], ["a1", "a2"], ["a1", "gone"]]) {
    await assert.rejects(call("startPreview", uid, {id: target}), reason("not-yours"));
    await assert.rejects(call("stopPreview", uid, {id: target, session: view.session}), reason("not-yours"));
    await assert.rejects(call("removePreviewAccount", uid, {id: target}), reason("not-yours"));
  }
  put("users/s2", {...read("users/s2"), previewOwner: "a1"});
  await assert.rejects(call("removePreviewAccount", "a1", {id: "s2"}), reason("not-yours"), "a real role stays");
  assert.equal(store.size, count);

  // A real person's profile dressed up as the admin's own preview account: no
  // password is set, handed out or logged as a view (review 2026-12-22).
  const teacherProfile = read("users/t1");
  signIns.set("t1", {email: "laoshi@example.com", password: "their own"});
  put("users/t1", {...teacherProfile, role: "preview_teacher", previewOwner: "a1"});
  const dressed = dump();
  await assert.rejects(call("startPreview", "a1", {id: "t1"}), reason("not-yours"));
  await assert.rejects(call("startPreview", "a1", {id: "t1", viewUid: "s1"}), code("invalid-argument"));
  assert.equal(signIns.get("t1").password, "their own");
  assert.equal(dump(), dressed);
  put("users/t1", teacherProfile);
  signIns.delete("t1");

  // Stop: only the tab that opened it last. Then the password is a new one.
  let before = dump();
  const password = signIns.get(id).password;
  for (const session of [open.session, "", undefined]) {
    assert.deepEqual(await call("stopPreview", "a1", {id, session}), {stopped: false});
  }
  assert.equal(dump(), before);
  assert.equal(signIns.get(id).password, password);
  assert.deepEqual(await call("stopPreview", "a1", {id, session: view.session}), {stopped: true});
  assert.equal(read(`users/${id}`).previewOf, "");
  assert.notEqual(signIns.get(id).password, password);
  assert.deepEqual(revoked, [id]);
  await assert.rejects(call("quizOverview", id), reason("preview"));

  // The sign-in cannot be made: the account is closed again.
  updateFails = true;
  await assert.rejects(call("startPreview", "a1", {viewUid: "s1"}), reason("preview-sign-in"));
  updateFails = false;
  assert.equal(read(`users/${id}`).previewOf, "");
  await assert.rejects(call("quizOverview", id), reason("preview"));

  // No audit entry, no preview: the account stays closed, no new password.
  const lastPassword = signIns.get(id).password;
  const setAudit = write.set;
  write.set = (ref, ...rest) => {
    if (ref.col === "audit_logs") throw new Error("the log cannot be written");
    setAudit(ref, ...rest);
  };
  before = dump();
  await assert.rejects(call("startPreview", "a1", {viewUid: "s1"}), reason("preview-audit"));
  write.set = setAudit;
  assert.equal(dump(), before);
  assert.equal(signIns.get(id).password, lastPassword);

  // The first view makes the account; six is the most an admin keeps.
  const first = await call("startPreview", "a2", {viewUid: "t1"});
  assert.equal(read(`users/${first.id}`).previewOwner, "a2");
  for (let i = 0; i < 4; i++) await call("createPreviewAccount", "a1", {kind: "student"});
  await assert.rejects(call("createPreviewAccount", "a1", {kind: "student"}), reason("preview-limit"));

  // Remove: the sign-in, the profile and the Quiz path go.
  put(`quiz_progress/${id}`, {hsk1: {unlocked: 2}});
  put(`quiz_attempts/${id}`, {hsk: 1});
  assert.deepEqual(await call("removePreviewAccount", "a1", {id}), {removed: true});
  assert.ok(![...store.keys()].some((k) => k.endsWith(`/${id}`)) && !signIns.has(id));
  assert.equal(listOf("audit_logs").filter((l) => l.action === "preview.remove").length, 3);

  // An admin who is deleted takes the preview accounts along, nobody else's.
  signIns.set("a1", {});
  put("users/a3", {role: "admin"});
  await call("deleteUserAccount", "a3", {uid: "a1"});
  assert.deepEqual(listOf("users").filter((u) => u.previewOwner === "a1").map((u) => u.role), ["student"]);
  assert.equal(listOf("users").filter((u) => u.previewOwner === "a2").length, 1);
  assert.deepEqual([...signIns.keys()], [first.id]);

  // A deleted student: their own practice goes, the centre's records stay.
  const own = ["quiz_progress/s2", "quiz_attempts/s2", "exercise_mistakes/s2", "mistake_sessions/s2",
    "exercise_attempts/ex_s2", "exercise_answers/r2"];
  const records = ["exercise_results/r2", "invoices/i2", "attendance/c_s2", "test_results/H1_s2",
    "exercise_attempts/ex_s1"];
  for (const path of [...own, ...records]) {
    put(path, {...read(path), studentId: path.endsWith("s1") ? "s1" : "s2"});
  }
  await call("deleteUserAccount", "a3", {uid: "s2"});
  assert.deepEqual(own.filter((path) => read(path)), []);
  assert.deepEqual(records.filter((path) => !read(path)), []);

  // Opened again while the old tab closes it: the new sign-in stays good.
  const old = first.session;
  const ref = `users/${first.id}`;
  const update = write.update;
  write.update = (r, d) => {
    update(r, d);
    if (r.path === ref) put(ref, {...read(ref), previewSession: "newer"});
  };
  const kept = signIns.get(first.id).password;
  await call("stopPreview", "a2", {id: first.id, session: old});
  write.update = update;
  assert.equal(signIns.get(first.id).password, kept);
}

/** 2026-12-27: an admin is switched off: their running previews close at once. */
async function adminSwitchedOff() {
  const {db} = require("./shared");
  const later = {toMillis: () => Date.now() + 3600000};
  const row = (owner, more) => ({role: "preview_teacher", previewOwner: owner, previewOf: "t1", active: true,
    previewUntil: later, ...more});
  const snap = (d) => ({exists: Boolean(d), data: () => d, ref: db.doc("users/off1")});
  const change = (before, after) => fns.onUserSearchIndex.run({params: {uid: "off1"},
    data: {before: snap(before), after: snap(after)}});
  const admin = {role: "admin", name: "Admin Lama", active: true};
  put("users/off1", admin);
  const open = () => ["pvx1", "pvx2"].map((id) => read(`users/${id}`).previewOf);
  for (const after of [{...admin, active: false}, {...admin, role: "teacher"}, null]) {
    put("users/pvx1", row("off1"));
    put("users/pvx2", row("a1"));
    await change(admin, {...admin, name: "Nama Baru"});
    assert.deepEqual(open(), ["t1", "t1"], "another change closes nothing");
    await change(admin, after);
    assert.deepEqual(open(), ["", "t1"], "only the previews of that admin");
    assert.ok(read("users/pvx1").previewUntil.toMillis() <= Date.now());
  }
  for (const id of ["off1", "pvx1", "pvx2"]) store.delete(`users/${id}`);
}

(async () => {
  await gate();
  await exercises();
  await quizzes();
  await accounts();
  await adminSwitchedOff();
  assert.equal(searchFieldsOf({role: "preview_parent", name: "Admin Parent"}).listed, false);
  assert.equal(searchFieldsOf({role: "preview_teacher", name: "Admin Teacher"}).listed, false);
  assert.equal(searchFieldsOf({role: "preview_student", name: "Admin Student"}).listed, false);
  console.log("preview: all checks passed");
  process.exit(0);
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
