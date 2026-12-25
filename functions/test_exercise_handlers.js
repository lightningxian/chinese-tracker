"use strict";
// Run with: node functions/test_exercise_handlers.js
// The exercise functions themselves (owner 2026-12-22) against a small
// in-memory Firestore: one send is one result, the review opens again for
// the right people, mistakes come back, homework rings the bell once.
const assert = require("node:assert/strict");

process.env.GCLOUD_PROJECT = "demo-handlers";
process.env.FIREBASE_CONFIG = JSON.stringify({projectId: "demo-handlers"});

const {store, db, Timestamp, write, put, read, listOf, installFirestore} =
  require("./fixtures/memory_firestore");
const uninstall = installFirestore();
const fns = require("./index");
uninstall();

// ---------------------------------------------------------------------------
const call = (name, uid, data) => fns[name].run({auth: {uid}, data, rawRequest: {}});
const reason = (want) => (e) => {
  assert.equal(e.details && e.details.reason, want, e.message);
  return true;
};
const code = (want) => (e) => {
  assert.equal(e.code, want, e.message);
  return true;
};
const passage = "小明每天早上七点起床，八点去学校上课，下午五点回家。";
const mc = (id, i, more = {}) => put(`question_bank/${id}`, {type: "multiple_choice", sheetCode: "S1",
  sheetIndex: i, ...more, question: {prompt: `q${i}`, options: ["A", "B", "C"], correctIndex: 1,
    explanation: "why", ...(more.question || {})}});

function seed() {
  store.clear();
  put("users/s1", {role: "student", nameIndonesian: "Rina", nameChinese: "丽娜", level: "HSK 4"});
  put("users/s2", {role: "student", nameIndonesian: "Budi", level: "HSK 1"});
  put("users/s3", {role: "student", nameIndonesian: "Citra", level: "HSK 1"});
  put("users/t1", {role: "teacher", nameIndonesian: "Laoshi"});
  put("users/p1", {role: "parent", studentIds: ["s1"]});
  put("users/p2", {role: "parent", studentIds: ["s2"]});
  mc("q1", 0, {skillCategory: "listening", sectionAudioUrl: "https://a", transcript: "男：你好。"});
  mc("q2", 1, {transcript: "男：你好。", question: {prompt: `${passage}\n\n他及时来了吗？`}});
  mc("q3", 2, {question: {prompt: `${passage}\n\n他几点回家？`}});
  mc("q4", 3, {keyMissing: true});
  put("question_bank/q5", {type: "essay", sheetCode: "S1", sheetIndex: 4, skillCategory: "typing",
    question: {prompt: "写一写"}});
  put("exercises/ex", {title: "Lesson 4", bankSheets: ["S1"], teacherId: "t1", isPublished: true});
  put("exercise_assignments/ex_s1", {exerciseId: "ex", studentId: "s1"});
}

const answers = {q1: {index: 1}, q2: {index: 0}, q3: {index: 1}, q4: {index: 0}, q5: {text: "我写了。"},
  other: {index: 1}};
const body = {exerciseId: "ex", answers, durationSeconds: 61, submitId: "abcd1234"};

(async () => {
  // One send, one result; the reply carries the script and the words.
  seed();
  const first = await call("finishExercise", "s1", body);
  assert.equal(first.resultId, "ex_s1_abcd1234");
  assert.deepEqual([first.score, first.correct, first.total, first.possible, first.status, first.open],
      [15, 2, 4, 13, "pending_marking", 1], "2 of 13 points; q4 has no key and is left out");
  assert.equal(first.review.find((r) => r.questionId === "q4").noKey, true);
  assert.deepEqual(first.transcripts, [{questionId: "q1", audioUrl: "https://a", text: "男：你好。"}]);
  assert.deepEqual(first.words.q2.map((w) => w.h), ["及时"]);
  assert.ok(!first.words.q3, "a right answer needs no help");
  const saved = read("exercise_answers/ex_s1_abcd1234");
  assert.deepEqual(saved.questionIds, ["q1", "q2", "q3", "q4", "q5"]);
  assert.deepEqual(saved.keys.q2, {index: 1});
  assert.ok(!("q4" in saved.keys) && !("other" in saved.answers));
  assert.deepEqual(Object.keys(read("exercise_mistakes/s1").items), ["q2"],
      "no free writing, no question without a key");

  // The same send again (the reply was lost): the same payload, no writes.
  const size = store.size;
  store.delete("exercise_assignments/ex_s1");
  const second = await call("finishExercise", "s1", body);
  assert.equal(store.size, size - 1);
  assert.deepEqual(second.review.map(({marking, ...r}) => r), first.review);
  for (const k of ["score", "correct", "total", "earned", "possible", "open", "bySkill", "points", "late",
    "status", "resultId", "attemptNo", "transcripts", "words"]) assert.deepEqual(second[k], first[k], k);

  // A mark with a comment: the score, the skill figure and the review follow.
  await call("markAnswer", "t1", {itemId: "ex_s1_abcd1234_q5", comment: " Good ", correction: "我写了一封信。",
    rubric: {grammar: 40, vocabulary: 30, content: 20}});
  const result = read("exercise_results/ex_s1_abcd1234");
  assert.deepEqual([result.status, result.score, result.correct, result.bySkill.typing],
      ["final", 85, 2, {correct: 0, total: 1, credit: 0.9}]);
  assert.equal(result.points.q5.marked, true);
  const notice = listOf("notifications").find((n) => n.title === "Marked");
  assert.equal(notice.targetRoute, "/student/exercise-result/ex_s1_abcd1234");

  // The review opens again: student, their parent, staff; nobody else.
  const review = await call("getExerciseReview", "s1", {resultId: first.resultId});
  assert.equal(review.answersSaved, true);
  assert.equal(review.studentName, "Rina");
  assert.deepEqual(review.questions.map((q) => q.id), saved.questionIds);
  assert.ok(!JSON.stringify(review.questions).includes("correctIndex"));
  assert.deepEqual(review.answers.q2, {index: 0});
  assert.deepEqual(review.review.find((r) => r.questionId === "q5").marking, {status: "marked", points: 9,
    rubric: {grammar: 40, vocabulary: 30, content: 20}, comment: "Good", correction: "我写了一封信。",
    markedByName: "Laoshi"});
  assert.equal((await call("getExerciseReview", "t1", {resultId: first.resultId})).studentName, "丽娜 (Rina)");
  assert.equal((await call("getExerciseReview", "p1", {resultId: first.resultId})).score, 85);
  for (const uid of ["s2", "p2"]) {
    await assert.rejects(call("getExerciseReview", uid, {resultId: first.resultId}), code("permission-denied"));
  }
  await assert.rejects(call("getExerciseReview", "t1", {resultId: "none"}), code("not-found"));

  // A result from before answers were kept, with a question that is gone.
  store.delete("exercise_answers/ex_s1_abcd1234");
  store.delete("question_bank/q1");
  const old = await call("getExerciseReview", "s1", {resultId: first.resultId});
  assert.deepEqual([old.answersSaved, old.missingQuestions, old.questions.map((q) => q.id)],
      [false, 1, ["q2", "q3", "q5"]]);
  assert.deepEqual(old.review[0].correctAnswer, {index: 1});

  // Old apps send no submitId: a new result each time.
  seed();
  const a = await call("finishExercise", "s1", {exerciseId: "ex", answers});
  const b = await call("finishExercise", "s1", {exerciseId: "ex", answers});
  assert.notEqual(a.resultId, b.resultId);
  await assert.rejects(call("finishExercise", "s1", {...body, submitId: "a/b"}), code("invalid-argument"));

  // Practise the wrong ones of this result: the whole story comes along.
  const round = await call("startMistakes", "s1", {resultId: a.resultId});
  assert.deepEqual(round.questions.map((q) => q.id), ["q2", "q3"]);
  assert.equal(round.questionCount, 2);
  await assert.rejects(call("startMistakes", "s2", {resultId: a.resultId}), code("permission-denied"));
  await assert.rejects(call("finishMistakes", "s1", {sessionId: "old", answers: {}}), reason("no-session"));
  const results = listOf("exercise_results").length;
  const done = await call("finishMistakes", "s1", {sessionId: round.sessionId,
    answers: {q2: {index: 1}, q3: {index: 0}, q1: {index: 1}}});
  assert.deepEqual([done.score, done.correct, done.total, done.left, done.status], [50, 1, 2, 2, "final"]);
  assert.equal(read("exercise_mistakes/s1").items.q2.right, 1);
  assert.equal(read("exercise_mistakes/s1").items.q3.exerciseId, "ex");
  // The round is practice (owner 2026-12-22): stamped, and in the summary.
  const playedAt = read("exercise_mistakes/s1").lastPlayedAt.toMillis();
  assert.ok(Date.now() - playedAt < 5000);
  assert.ok(read("progress_summary/s1").practice.lastPracticeMs >= playedAt);
  // Sent twice (even with other answers): the first one stands.
  const twice = await call("finishMistakes", "s1", {sessionId: round.sessionId, answers: {}});
  assert.deepEqual([twice.score, twice.left], [50, 2]);
  assert.equal(listOf("exercise_results").length, results, "no result is written");
  // Sent again: no new practice time. A round that moves nothing on the list
  // counts; a summary that cannot be written does not lose the round.
  const longAgo = Date.now() - 30 * 86400000;
  const quietList = () => put("exercise_mistakes/s1", {...read("exercise_mistakes/s1"),
    lastPlayedAt: new Timestamp(longAgo)});
  quietList();
  await call("finishMistakes", "s1", {sessionId: round.sessionId, answers: {}});
  assert.equal(read("exercise_mistakes/s1").lastPlayedAt.toMillis(), longAgo);
  put("question_bank/q9", {type: "multiple_choice", question: {prompt: "", options: ["A", "B"], correctIndex: 1}});
  put("mistake_sessions/s1", {rounds: {quiet: {questionIds: ["q9"], exerciseOf: {}, startedAtMs: 1}}});
  const realSet = write.set;
  write.set = (ref, d) => {
    if (ref.col === "progress_summary") throw new Error("the summary cannot be written");
    realSet(ref, d);
  };
  assert.equal((await call("finishMistakes", "s1", {sessionId: "quiet", answers: {q9: {index: 1}}})).score, 100);
  write.set = realSet;
  assert.ok(read("exercise_mistakes/s1").lastPlayedAt.toMillis() > longAgo);

  // Last practice of the summary: the Quiz (updatedAt before it had a stamp),
  // My mistakes or a package, whichever is latest. The daily job follows it.
  const {refreshProgressSummary, dailyProgressPass} = require("./shared");
  const day = (n) => new Timestamp(Date.now() - n * 86400000);
  const kept = [...store.entries()];
  store.clear();
  put("users/s1", {role: "student", nameIndonesian: "Rina", level: "HSK 4", createdAt: day(90)});
  put("exercise_results/r1", {studentId: "s1", exerciseId: "ex", score: 80, status: "final", submittedAt: day(40)});
  const last = async () => {
    const {practice, warnings} = await refreshProgressSummary("s1");
    return [Math.round((Date.now() - practice.lastPracticeMs) / 86400000), warnings.map((w) => w.id)];
  };
  assert.deepEqual(await last(), [40, [3]]);
  put("quiz_progress/s1", {updatedAt: day(20)});
  assert.deepEqual(await last(), [20, [3]]);
  put("exercise_mistakes/s1", {items: {}, updatedAt: day(1), lastPlayedAt: day(15)});
  assert.deepEqual(await last(), [15, [3]], "a list a teacher's mark changed is not practice");
  await dailyProgressPass();
  const warned = () => listOf("notifications").map((n) => [n.forRole, n.userId, n.warning]);
  const clearBell = () => {
    for (const k of [...store.keys()]) if (k.startsWith("notifications/")) store.delete(k);
  };
  assert.deepEqual(warned(), [["student", "s1", 3], ["admin", "", 3]], "no teacher lately: the admins hear it");
  const [toStudent] = listOf("notifications");
  assert.deepEqual([toStudent.title, toStudent.body, toStudent.titleId, toStudent.bodyId],
      ["No practice for 14 days", "Rina: No practice for 15 days",
        "Tidak ada latihan selama 14 hari", "Rina: Tidak ada latihan selama 15 hari"]);
  // The main teachers of the last 30 days hear it, those who still teach.
  const dayText = (n) => new Date(Date.now() + 7 * 3600000 - n * 86400000).toISOString().slice(0, 10);
  const seat = (id, n, teacherId, more = {}) => put(`attendance/${id}`, {studentId: "s1",
    sessionDate: dayText(n), teacherId, attendanceStatus: "hadir", ...more});
  put("users/t1", {role: "teacher"});
  put("users/t2", {role: "teacher", active: false});
  put("users/t3", {role: "teacher"});
  seat("c1", 3, "t1");
  seat("c2", 4, "t2");
  seat("c3", 5, "t3", {status: "cancelled"});
  seat("c4", 31, "t3");
  clearBell();
  put("progress_summary/s1", {...read("progress_summary/s1"), notifiedAt: {}});
  await dailyProgressPass();
  assert.deepEqual(read("progress_summary/s1").recentTeacherIds, ["t1", "t2"]);
  assert.deepEqual(warned(), [["student", "s1", 3], ["teacher", "t1", 3]]);
  // Warning 1 is for the admins too: one notice each, never two.
  for (const n of [6, 7, 8]) seat(`a${n}`, n, "t2", {attendanceStatus: "alpa"});
  store.delete("attendance/c1");
  clearBell();
  put("progress_summary/s1", {...read("progress_summary/s1"), notifiedAt: {}});
  await dailyProgressPass();
  assert.deepEqual(warned(), [["admin", "", 1], ["student", "s1", 3], ["admin", "", 3]]);
  for (const k of [...store.keys()]) if (k.startsWith("attendance/")) store.delete(k);
  // The last session is used: the voucher warning stands with 0 left until a
  // new voucher comes.
  put("student_class_terms/v1", {studentId: "s1", status: "depleted", sessionsRemaining: 0,
    startDate: dayText(90), createdAt: day(90)});
  seat("last", 2, "t1", {classTermId: "v1"});
  const voucher = async () => {
    const s = await refreshProgressSummary("s1");
    return [s.voucher && s.voucher.sessionsRemaining, s.warnings.some((w) => w.id === 4)];
  };
  assert.deepEqual(await voucher(), [0, true]);
  put("student_class_terms/v2", {studentId: "s1", status: "active", sessionsRemaining: 8, deadlineDate: "",
    startDate: dayText(0), createdAt: day(0)});
  assert.deepEqual(await voucher(), [8, false]);
  put("quiz_progress/s1", {updatedAt: day(20), lastPlayedAt: day(5)});
  assert.deepEqual(await last(), [5, []]);
  assert.equal(read("progress_summary/s1").practice.attempts90, 1);
  assert.equal(Math.round((Date.now() - read("progress_summary/s1").roster.lastActiveMs) / 86400000), 5);
  clearBell();
  put("progress_summary/s1", {...read("progress_summary/s1"), notifiedAt: {}});
  await dailyProgressPass();
  assert.equal(listOf("notifications").length, 0, "played the Quiz: no notice");
  store.clear();
  kept.forEach(([k, v]) => store.set(k, v));

  // A second round on another device: both can be sent, the first one again.
  const A = await call("startMistakes", "s1", {resultId: a.resultId});
  const B = await call("startMistakes", "s1", {resultId: a.resultId});
  const sendRound = async (r, q2) => (await call("finishMistakes", "s1",
      {sessionId: r.sessionId, answers: {q2: {index: q2}}})).score;
  assert.equal(await sendRound(A, 1), 50);
  assert.equal(await sendRound(A, 0), 50, "sent again: the first answers stand");
  assert.equal(await sendRound(B, 0), 0);
  for (let i = 0; i < 4; i++) await call("startMistakes", "s1", {resultId: a.resultId});
  assert.equal(Object.keys(read("mistake_sessions/s1").rounds).length, 5, "the oldest rounds go");
  await assert.rejects(sendRound(A, 1), reason("no-session"));
  await assert.rejects(call("finishMistakes", "s1", {sessionId: "constructor"}), reason("no-session"));
  put("exercise_mistakes/s1", {items: {...read("exercise_mistakes/s1").items,
    q2: {...read("exercise_mistakes/s1").items.q2, right: 0}}});

  // The list: q3 is due today, q2 rests; a question gone from the bank leaves it.
  const playedLast = new Timestamp(1234567);
  put("exercise_mistakes/s1", {lastPlayedAt: playedLast, items: {...read("exercise_mistakes/s1").items,
    gone: {exerciseId: "ex", addedAtMs: 1, right: 0, lastRightDay: "", dueDay: "20260101"}}});
  const due = await call("startMistakes", "s1", {});
  assert.deepEqual(due.questions.map((q) => q.id), ["q2", "q3"]);
  assert.deepEqual(Object.keys(read("exercise_mistakes/s1").items).sort(), ["q2", "q3"]);
  assert.equal(read("exercise_mistakes/s1").lastPlayedAt, playedLast, "starting is not practice");
  await assert.rejects(call("startMistakes", "s2", {}), reason("no-mistakes"));

  // A nearly right answer the teacher accepts leaves the list; one that was
  // wrong again after that attempt stays.
  seed();
  put("question_bank/h1", {type: "type_hanzi", sheetCode: "S1", sheetIndex: 5,
    question: {prompt: "", options: ["我很喜欢喝茶"]}});
  const near = await call("finishExercise", "s1", {...body, answers: {...answers, h1: {text: "我很喜欢和茶"}}});
  assert.deepEqual(Object.keys(read("exercise_mistakes/s1").items).sort(), ["h1", "q2"]);
  const nearItem = {...read(`marking_items/${near.resultId}_h1`)};
  const listBefore = read("exercise_mistakes/s1");
  await call("markAnswer", "t1", {itemId: `${near.resultId}_h1`, decision: "keep"});
  assert.ok(read("exercise_mistakes/s1").items.h1, "half is still a mistake");
  put("exercise_mistakes/s1", {...listBefore, lastPlayedAt: playedLast});
  await call("markAnswer", "t1", {itemId: `${near.resultId}_h1`, decision: "full"});
  assert.deepEqual(Object.keys(read("exercise_mistakes/s1").items), ["q2"]);
  assert.equal(read("exercise_mistakes/s1").lastPlayedAt, playedLast, "a mark keeps the practice time");
  const later = {...listBefore.items.h1, addedAtMs: Date.now() + 3600000};
  put("exercise_mistakes/s1", {...listBefore, items: {...listBefore.items, h1: later}});
  await call("markAnswer", "t1", {itemId: `${near.resultId}_h1`, decision: "full"});
  assert.ok(read("exercise_mistakes/s1").items.h1);
  // Marked in full before the marks went into `points`: not practised either.
  const nearResult = read(`exercise_results/${near.resultId}`);
  put(`exercise_results/${near.resultId}`, {...nearResult, points: near.points});
  assert.deepEqual((await call("startMistakes", "s1", {resultId: near.resultId})).questions.map((q) => q.id),
      ["q2", "q3"]);
  put(`marking_items/${near.resultId}_h1`, nearItem);
  assert.deepEqual((await call("startMistakes", "s1", {resultId: near.resultId})).questions.map((q) => q.id),
      ["q2", "q3", "h1"]);

  // A timed exam: closed and saved together, no mistakes list, no keys while
  // another attempt runs.
  seed();
  for (const id of ["q1", "q2", "q3", "q4", "q5"]) put(`question_bank/${id}`, {...read(`question_bank/${id}`), category: "exam"});
  await assert.rejects(call("finishExercise", "s1", body), reason("not-started"));
  assert.equal(listOf("exercise_results").length, 0);
  await call("startExercise", "s1", {exerciseId: "ex"});
  const exam = await call("finishExercise", "s1", body);
  assert.equal(exam.attemptNo, 1);
  assert.equal((await call("finishExercise", "s1", body)).attemptNo, 1, "sent again: the saved result");
  await assert.rejects(call("finishExercise", "s1", {...body, submitId: "another1"}), reason("already-attempted"));
  assert.equal(read("exercise_mistakes/s1"), undefined);
  await assert.rejects(call("startMistakes", "s1", {resultId: exam.resultId}), reason("one-attempt"));
  await call("startExercise", "s1", {exerciseId: "ex", newAttempt: true});
  // The old send again while the next attempt runs: no key, and that attempt
  // stays open and unscored.
  const running = {...read("exercise_attempts/ex_s1")};
  await assert.rejects(call("finishExercise", "s1", body), reason("attempt-open"));
  assert.deepEqual(read("exercise_attempts/ex_s1"), running);
  assert.equal(listOf("exercise_results").length, 1);
  await assert.rejects(call("getExerciseReview", "s1", {resultId: exam.resultId}), reason("attempt-open"));
  assert.ok(await call("getExerciseReview", "t1", {resultId: exam.resultId}));
  // Late: 0 points, and the review sent again still says what was right.
  put("exercises/ex", {...read("exercises/ex"), timeLimitMinutes: 1});
  put("exercise_attempts/ex_s1", {...read("exercise_attempts/ex_s1"), startedAt: new Timestamp(1)});
  const late = await call("finishExercise", "s1", {...body, submitId: "lateone1"});
  assert.deepEqual([late.late, late.score, late.correct, late.review[0].correct], [true, 0, 0, true]);
  const lateAgain = await call("finishExercise", "s1", {...body, submitId: "lateone1"});
  assert.deepEqual([lateAgain.late, lateAgain.score, lateAgain.review[0].correct], [true, 0, true]);

  // The bell: every teacher when answers wait, else who assigned the exercise,
  // else its author when that is a teacher.
  seed();
  put("exercises/ex", {...read("exercises/ex"), teacherId: "a1"});
  put("users/a1", {role: "admin"});
  put("users/t2", {role: "teacher"});
  const created = async (data) => {
    for (const k of [...store.keys()]) if (k.startsWith("notifications/")) store.delete(k);
    await fns.onExerciseResultCreated.run({params: {resultId: "r9"}, data: {data: () => data}});
    return listOf("notifications");
  };
  const plain = await created({studentId: "s1", exerciseId: "ex", score: 80, status: "final"});
  assert.deepEqual(plain.map((n) => [n.forRole, n.targetRoute]), [["student", "/student/exercise-result/r9"]]);
  const waits = await created({studentId: "s1", exerciseId: "ex", score: 0, status: "pending_marking"});
  assert.deepEqual(waits.map((n) => [n.forRole, n.userId, n.targetRoute]),
      [["teacher", "", "/teacher/tests/marking"], ["student", "s1", "/student/exercise-result/r9"]]);
  const teacherTold = async () => (await created({studentId: "s1", exerciseId: "ex", score: 80}))
      .filter((n) => n.forRole === "teacher").map((n) => n.userId);
  put("users/s1", {...read("users/s1"), teacherId: "t1"});
  assert.deepEqual(await teacherTold(), [], "no fixed teacher any more");
  put("exercises/ex", {...read("exercises/ex"), teacherId: "t1"});
  assert.deepEqual(await teacherTold(), ["t1"], "the author");
  put("exercise_assignments/ex_s1", {exerciseId: "ex", studentId: "s1", teacherId: "t2"});
  assert.deepEqual(await teacherTold(), ["t2"], "who assigned it");
  assert.equal(listOf("notifications")[0].bodyId, "Rina mendapat nilai 80% untuk Lesson 4.");
  put("users/t2", {role: "teacher", active: false});
  assert.deepEqual(await teacherTold(), ["t1"], "a teacher who left is skipped");

  // New homework: one notice for everything assigned together; a draft rings
  // when it is published.
  seed();
  const {noticeAssignment} = require("./exercise_data");
  const at = Date.parse("2026-12-22T03:00:00Z");
  put("exercises/e2", {title: "Lesson 5", isPublished: true});
  put("exercises/draft", {title: "Draft", isPublished: false});
  const assign = (exerciseId, studentId, dueDate) => {
    const assignment = {exerciseId, studentId, ...(dueDate ? {dueDate} : {})};
    if (!read(`exercise_assignments/${exerciseId}_${studentId}`)) {
      put(`exercise_assignments/${exerciseId}_${studentId}`, assignment);
    }
    return noticeAssignment(assignment, at);
  };
  await assign("draft", "s2");
  assert.equal(listOf("notifications").length, 0, "a draft is not announced");
  await assign("ex", "s2", new Timestamp(Date.parse("2026-12-28T16:59:59Z")));
  assert.equal(listOf("notifications")[0].body, "Lesson 4, due 28 Dec");
  await assign("ex", "s2");
  await assign("e2", "s2");
  assert.equal(listOf("notifications").length, 1);
  assert.equal(listOf("notifications")[0].body, "2 new exercises to do");
  assert.equal(listOf("notifications")[0].kind, "homework");
  put("exercise_assignments/draft_s3", {exerciseId: "draft", studentId: "s3"});
  const published = {title: "Draft", isPublished: true};
  put("exercises/draft", published);
  const publish = (time) => fns.onExerciseListIndex.run({params: {id: "draft"}, time, data: {
    before: {exists: true, data: () => ({title: "Draft", isPublished: false})},
    after: {exists: true, data: () => published, ref: db.collection("exercises").doc("draft")}}});
  await publish("2026-12-22T03:00:00Z");
  assert.equal(listOf("notifications").find((n) => n.userId === "s3").targetRoute, "/student/exercise/draft");
  // Set to draft and published again the next day: nobody is told twice.
  const told = listOf("notifications").length;
  await publish("2026-12-23T03:00:00Z");
  assert.equal(listOf("notifications").length, told);
  // Taken away before the event ran: no notice.
  await noticeAssignment({exerciseId: "ex", studentId: "s3"}, at);
  assert.equal(listOf("notifications").length, told);

  // Remind: assigned and not handed in, once a day; staff only.
  seed();
  put("exercise_assignments/ex_s2", {exerciseId: "ex", studentId: "s2"});
  put("exercise_results/r", {exerciseId: "ex", studentId: "s2", score: 50});
  const ask = {exerciseId: "ex", studentIds: ["s1", "s2", "s3", "s1"]};
  assert.deepEqual(await call("remindHomework", "t1", ask), {sent: 1, skipped: 2});
  assert.deepEqual(await call("remindHomework", "t1", ask), {sent: 0, skipped: 3});
  assert.equal(listOf("notifications").length, 1);
  await assert.rejects(call("remindHomework", "s1", ask), code("permission-denied"));
  await assert.rejects(call("remindHomework", "t1", {exerciseId: "ex", studentIds: []}), code("invalid-argument"));

  console.log("exercise handlers: all checks passed");
  process.exit(0);
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
