"use strict";

// Reads and writes shared by the exercise functions (owner 2026-12-22): the
// review of a stored attempt, the student's mistakes and the homework
// notices. The rules behind them are pure: exercise_play.js, mistakes.js,
// word_help.js, homework.js.
const {
  EXERCISES,
  EXERCISE_ANSWERS,
  EXERCISE_ASSIGNMENTS,
  EXERCISE_MISTAKES,
  EXERCISE_RESULTS,
  FieldValue,
  HttpsError,
  MARKING_ITEMS,
  NOTIFICATIONS,
  QUESTION_BANK,
  db,
  listIndex,
  logger,
  millisOf,
  play,
} = require("./shared");
const homework = require("./homework");
const mistakes = require("./mistakes");
const quiz = require("./quiz");
const wordHelp = require("./word_help");
const {quizData} = require("./quiz_data");

/** A document id sent by the app, or an invalid-argument error. */
function docIdArg(value, name) {
  const id = String(value || "").trim();
  if (!id || id.includes("/") || id.length > 400) {
    throw new HttpsError("invalid-argument", `${name} is required.`);
  }
  return id;
}

/** Bank questions by id (missing ones left out). */
async function bankItems(ids) {
  const out = new Map();
  if (!ids.length) return out;
  const snaps = await db.getAll(...ids.map((id) => db.collection(QUESTION_BANK).doc(id)));
  for (const s of snaps) {
    if (!s.exists) continue;
    const data = s.data() || {};
    out.set(s.id, {id: s.id, ...data, createdAtMillis: millisOf(data.createdAt)});
  }
  return out;
}

let wordIndex = null;

/**
 * Word help for the questions of [review] that are not fully right. A
 * problem with the word lists never costs the student the review.
 * @param {string} level the student's level (`HSK 3`)
 */
async function reviewWords(items, review, level) {
  const wrong = new Set(review.filter((r) => !r.noKey && !(r.credit >= 1))
      .map((r) => r.questionId));
  if (!wrong.size) return {};
  try {
    const {words} = await quizData();
    if (!wordIndex || wordIndex.lists !== words) {
      wordIndex = {lists: words, index: wordHelp.buildIndex(words)};
    }
    const out = {};
    for (const it of items) {
      if (!wrong.has(it.id)) continue;
      const found = wordHelp.wordsOf(wordIndex.index, it, quiz.hskOf(level));
      if (found.length) out[it.id] = found;
    }
    return out;
  } catch (err) {
    logger.error("reviewWords", err);
    return {};
  }
}

/** What a review carries beside the answers: scripts and word help. */
async function reviewExtras(items, review, level) {
  return {
    transcripts: play.transcriptsOf(items),
    words: await reviewWords(items, review, level),
  };
}

/** The teacher's marks of a result: questionId → what the review shows. */
async function markingsOf(resultId) {
  const snap = await db.collection(MARKING_ITEMS).where("resultId", "==", resultId).get();
  const out = {};
  for (const d of snap.docs) {
    const m = d.data() || {};
    const marked = m.status === "marked";
    out[m.questionId] = {
      status: marked ? "marked" : "open",
      points: marked ? Number(m.mark) || 0 : 0,
      rubric: marked && m.rubric ? m.rubric : null,
      comment: marked ? String(m.comment || "") : "",
      correction: marked ? String(m.correction || "") : "",
      markedByName: marked ? String(m.markedByName || "") : "",
    };
  }
  return out;
}

/**
 * The questions of a stored result in play order, with what was saved of
 * them. A result from before the answers were kept (2026-12-22) has only its
 * points: its questions follow the exercise's own order.
 */
async function loadPlayed(resultId, result) {
  const snap = await db.collection(EXERCISE_ANSWERS).doc(resultId).get();
  const saved = snap.exists ? snap.data() || {} : null;
  const ids = saved ? (saved.questionIds || []).map(String) : Object.keys(result.points || {});
  const byId = await bankItems(ids);
  let items = ids.map((id) => byId.get(id)).filter(Boolean);
  if (!saved && items.length) {
    const ex = await db.collection(EXERCISES).doc(String(result.exerciseId || "-")).get();
    const listed = ex.exists ? ((ex.data() || {}).bankSheets || []).map(String) : [];
    const own = items.map((it) => listIndex.sheetKeyOf(it)).filter(Boolean).sort();
    items = play.orderPackageItems(items, [...new Set([...listed, ...own])], ids);
  }
  return {saved, items, missing: ids.length - items.length};
}

/** The review of a stored result and everything the review page shows. */
async function storedAttempt(resultId, result, level) {
  const [{saved, items, missing}, markings] =
    await Promise.all([loadPlayed(resultId, result), markingsOf(resultId)]);
  const answers = saved ? saved.answers || {} : null;
  const review = play.storedReview(items, {
    points: result.points || {},
    answers,
    keys: saved ? saved.keys || {} : {},
    credits: saved ? saved.credits || {} : {},
    markings,
  });
  return {items, answers, missing, review, ...(await reviewExtras(items, review, level))};
}

/** The figures of a stored result, as finishExercise returns them. */
function storedFigures(result) {
  return {
    score: Number(result.score) || 0,
    correct: Number(result.correct) || 0,
    total: Number(result.total) || 0,
    earned: Number(result.earned) || 0,
    possible: Number(result.possible) || 0,
    open: Number(result.openMarking) || 0,
    bySkill: result.bySkill || {},
    late: result.late === true,
    status: result.status || "final",
    attemptNo: Number(result.attemptNo) || null,
  };
}

/**
 * Inside a transaction: the write of the student's mistakes after an attempt
 * ([snap] was read in it). Returns how many are on the list now.
 * [played] = a round of "My mistakes": also stamps `lastPlayedAt`, the last
 * practice of the progress summary (owner 2026-12-22).
 */
function writeMistakes(tx, uid, snap, outcomes, nowMs, {played = false} = {}) {
  const data = snap.exists ? snap.data() || {} : {};
  const next = mistakes.applyOutcomes(data.items || {}, outcomes, nowMs);
  if (next.changed || played) {
    tx.set(db.collection(EXERCISE_MISTAKES).doc(uid), {
      ...data, studentId: uid, items: next.items, updatedAt: FieldValue.serverTimestamp(),
      ...(played ? {lastPlayedAt: FieldValue.serverTimestamp()} : {}),
    });
  }
  return Object.keys(next.items).length;
}

async function hasResult(studentId, exerciseId) {
  const snap = await db.collection(EXERCISE_RESULTS).where("studentId", "==", studentId)
      .where("exerciseId", "==", exerciseId).limit(1).get();
  return !snap.empty;
}

/**
 * Rings the student's bell for newly assigned homework. Assignments made
 * together (a level, several exercises) join one notice. The assignment is
 * stamped, so publishing the exercise again tells nobody twice.
 * @param {number} atMs the time of the event, so a repeated event finds the
 *   notice it wrote before
 */
async function noticeHomework({studentId, exerciseId, title, dueMs, atMs}) {
  if (!studentId || !exerciseId || await hasResult(studentId, exerciseId)) return;
  const ref = db.collection(NOTIFICATIONS).doc(homework.noticeId(studentId, atMs));
  const assignmentRef = db.collection(EXERCISE_ASSIGNMENTS).doc(`${exerciseId}_${studentId}`);
  await db.runTransaction(async (tx) => {
    const [snap, assignment] = await Promise.all([tx.get(ref), tx.get(assignmentRef)]);
    if (!assignment.exists || (assignment.data() || {}).homeworkNoticeAt) return;
    tx.update(assignmentRef, {homeworkNoticeAt: FieldValue.serverTimestamp()});
    const before = snap.exists ? (snap.data() || {}).exerciseIds : [];
    const fields = homework.assignedNotice(before, {exerciseId, title, dueMs});
    if (!fields) return;
    if (snap.exists) {
      tx.update(ref, {...fields, read: false});
      return;
    }
    tx.set(ref, {...fields, kind: "homework", forRole: "student", userId: studentId,
      read: false, createdAt: FieldValue.serverTimestamp()});
  }, {maxAttempts: 10});
}

/** An assignment was made: its student hears of it once it is published. */
async function noticeAssignment(assignment, atMs) {
  const exerciseId = String(assignment.exerciseId || "");
  if (!exerciseId) return;
  const snap = await db.collection(EXERCISES).doc(exerciseId).get();
  const exercise = snap.exists ? snap.data() || {} : null;
  if (!exercise || exercise.isPublished === false) return;
  await noticeHomework({studentId: String(assignment.studentId || ""), exerciseId,
    title: exercise.title, dueMs: millisOf(assignment.dueDate), atMs});
}

/** A draft that was assigned already is published: its students hear now. */
async function noticePublished(exerciseId, exercise, atMs) {
  const snap = await db.collection(EXERCISE_ASSIGNMENTS)
      .where("exerciseId", "==", exerciseId).get();
  for (let i = 0; i < snap.docs.length; i += 20) {
    await Promise.all(snap.docs.slice(i, i + 20).map((d) => {
      const a = d.data() || {};
      return noticeHomework({studentId: String(a.studentId || ""), exerciseId,
        title: exercise.title, dueMs: millisOf(a.dueDate), atMs});
    }));
  }
}

module.exports = {
  bankItems,
  docIdArg,
  hasResult,
  loadPlayed,
  markingsOf,
  noticeAssignment,
  noticePublished,
  reviewExtras,
  storedAttempt,
  storedFigures,
  writeMistakes,
};
