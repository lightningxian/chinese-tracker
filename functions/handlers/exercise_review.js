"use strict";

// Owner 2026-12-22: the review of an attempt can be opened again (student,
// linked parent, staff), wrong questions come back as "My mistakes", and a
// teacher reminds students who have not finished their homework.
const {
  EXERCISES,
  EXERCISE_ASSIGNMENTS,
  EXERCISE_ATTEMPTS,
  EXERCISE_MISTAKES,
  EXERCISE_RESULTS,
  AppUserLabel,
  FieldValue,
  HttpsError,
  MISTAKE_SESSIONS,
  NOTIFICATIONS,
  USERS,
  crypto,
  db,
  latinName,
  listIndex,
  millisOf,
  onCall,
  play,
  requireCaller,
  requireStaff,
  safeRefresh,
  sheetItems,
} = require("../shared");
const {
  bankItems,
  docIdArg,
  hasResult,
  loadPlayed,
  markingsOf,
  reviewExtras,
  storedAttempt,
  storedFigures,
  writeMistakes,
} = require("../exercise_data");
const homework = require("../homework");
const mistakes = require("../mistakes");

const isStaffRole = (role) => role === "teacher" || role === "admin";

/** The review of one stored attempt: `{resultId}`. */
exports.getExerciseReview = onCall(async (request) => {
  // Read only, so a preview sees what the previewed person sees.
  const {uid, profile} = await requireCaller(request, {preview: ["student", "teacher", "parent"]});
  const resultId = docIdArg((request.data || {}).resultId, "resultId");
  const snap = await db.collection(EXERCISE_RESULTS).doc(resultId).get();
  const result = snap.exists ? snap.data() || {} : null;
  const staff = isStaffRole(profile.role);
  const mine = !!result && (result.studentId === uid ||
    (profile.role === "parent" && (profile.studentIds || []).includes(result.studentId)));
  if (!staff && !mine) {
    // The same answer for a result of someone else and one that is not there.
    throw new HttpsError("permission-denied", "This is not your result.");
  }
  if (!result) throw new HttpsError("not-found", "Result not found.");
  if (!staff && play.isOneAttempt(result.category)) {
    // An exam may be sat again: no keys while an attempt is running.
    const attempt = await db.collection(EXERCISE_ATTEMPTS)
        .doc(`${result.exerciseId}_${result.studentId}`).get();
    if (attempt.exists && !(attempt.data() || {}).finishedAt) {
      throw new HttpsError("failed-precondition", "Finish the attempt that is open first.",
          {reason: "attempt-open"});
    }
  }
  const userSnap = result.studentId ?
    await db.collection(USERS).doc(result.studentId).get() : null;
  const student = userSnap && userSnap.exists ? userSnap.data() || {} : {};
  const {items, answers, missing, review, transcripts, words} =
    await storedAttempt(resultId, result, student.level);
  const latin = latinName(student);
  return {
    resultId,
    exerciseId: String(result.exerciseId || ""),
    title: String(result.exerciseTitle || ""),
    category: String(result.category || "exercise"),
    studentId: String(result.studentId || ""),
    studentName: staff ? AppUserLabel({studentName: latin,
      studentNameChinese: student.nameChinese}) : latin,
    ...storedFigures(result),
    durationSeconds: Number(result.durationSeconds) || null,
    submittedAtMs: millisOf(result.submittedAt) || null,
    answersSaved: answers !== null,
    missingQuestions: missing,
    questions: play.shareContext(items.map(play.stripQuestion)),
    answers: answers || {},
    review,
    transcripts,
    words,
  };
});

const playable = (item) => !!item && mistakes.isPractisable(item) && !listIndex.needsAnswer(item);

/**
 * The questions of a round: each picked question, with the rest of its story
 * when it belongs to one.
 * @param {Array<{item: Object, exerciseId: string}>} picked
 * @param {Array<Object>} out filled in place: {item, exerciseId}
 * @param {number} max stop once this many questions are in (a story is
 *   never cut)
 * @param {Map<string, Array<Object>>} sheets worksheets read so far
 */
async function addWithStories(picked, out, max, sheets) {
  const taken = new Set(out.map((x) => x.item.id));
  for (const {item, exerciseId} of picked) {
    if (out.length >= max) return;
    if (taken.has(item.id)) continue;
    let group = [item];
    const key = listIndex.sheetKeyOf(item);
    if (key && mistakes.mayHaveStory(item)) {
      if (!sheets.has(key)) {
        const all = (await sheetItems(key))
            .map((it) => ({...it, createdAtMillis: millisOf(it.createdAt)}));
        sheets.set(key, play.orderPackageItems(all, [key], []));
      }
      group = mistakes.storyOf(sheets.get(key), item.id).filter(playable);
    }
    for (const it of group) {
      if (taken.has(it.id)) continue;
      taken.add(it.id);
      out.push({item: it, exerciseId});
    }
  }
}

/** The wrong questions of one of the student's own results. */
async function mistakesOfResult(uid, resultId) {
  const snap = await db.collection(EXERCISE_RESULTS).doc(resultId).get();
  const result = snap.exists ? snap.data() || {} : null;
  if (!result || result.studentId !== uid) {
    throw new HttpsError("permission-denied", "This is not your result.");
  }
  if (play.isOneAttempt(result.category)) {
    throw new HttpsError("failed-precondition", "Exam questions are not practised here.",
        {reason: "one-attempt"});
  }
  const [{items}, markings] =
    await Promise.all([loadPlayed(resultId, result), markingsOf(resultId)]);
  const points = result.points || {};
  const wrong = items.filter((it) => {
    const p = points[it.id];
    // As the review: a teacher's mark replaces the machine's points (results
    // marked before 2026-12-22 keep the machine's in `points`).
    const m = markings[it.id];
    const earned = m && m.status === "marked" ? m.points : p && Number(p.earned);
    return p && earned < Number(p.max) && playable(it);
  });
  const out = [];
  await addWithStories(wrong.map((item) => ({item, exerciseId: String(result.exerciseId || "")})),
      out, Infinity, new Map());
  return out;
}

/**
 * About ten questions of the student's list that are due. Questions that
 * left the bank or lost their key are taken off the list.
 */
async function dueMistakes(uid) {
  const ref = db.collection(EXERCISE_MISTAKES).doc(uid);
  const snap = await ref.get();
  const list = snap.exists ? (snap.data() || {}).items || {} : {};
  const due = mistakes.dueIds(list, Date.now());
  const out = [];
  const gone = [];
  const sheets = new Map();
  for (let i = 0; i < due.length && out.length < mistakes.ROUND; i += 20) {
    const ids = due.slice(i, i + 20);
    const byId = await bankItems(ids);
    gone.push(...ids.filter((id) => !playable(byId.get(id))));
    await addWithStories(ids.filter((id) => playable(byId.get(id)))
        .map((id) => ({item: byId.get(id), exerciseId: String(list[id].exerciseId || "")})),
    out, mistakes.ROUND, sheets);
  }
  if (gone.length) {
    await db.runTransaction(async (tx) => {
      const now = await tx.get(ref);
      const items = {...((now.data() || {}).items || {})};
      for (const id of gone) delete items[id];
      tx.set(ref, {...now.data(), studentId: uid, items, updatedAt: FieldValue.serverTimestamp()});
    });
  }
  return out;
}

/** Rounds kept per student, so one on another device can still be sent. */
const MAX_ROUNDS = 5;

/** The round [sessionId] of a `mistake_sessions` snapshot, or null. */
function roundOf(snap, sessionId) {
  const rounds = snap.exists ? (snap.data() || {}).rounds || {} : {};
  return Object.prototype.hasOwnProperty.call(rounds, sessionId) ? rounds[sessionId] : null;
}

/** Starts a round of "My mistakes" (`{}`) or of one result (`{resultId}`). */
exports.startMistakes = onCall(async (request) => {
  const {uid} = await requireCaller(request);
  const data = request.data || {};
  const picked = data.resultId ?
    await mistakesOfResult(uid, docIdArg(data.resultId, "resultId")) : await dueMistakes(uid);
  if (!picked.length) {
    throw new HttpsError("failed-precondition", "No mistakes to practise now.",
        {reason: "no-mistakes"});
  }
  const sessionId = crypto.randomBytes(12).toString("hex");
  const sessionRef = db.collection(MISTAKE_SESSIONS).doc(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(sessionRef);
    const kept = Object.entries(snap.exists ? (snap.data() || {}).rounds || {} : {})
        .sort(([, a], [, b]) => b.startedAtMs - a.startedAtMs).slice(0, MAX_ROUNDS - 1);
    tx.set(sessionRef, {rounds: {[sessionId]: {
      questionIds: picked.map((x) => x.item.id),
      exerciseOf: Object.fromEntries(picked.map((x) => [x.item.id, x.exerciseId])),
      startedAtMs: Date.now(),
    }, ...Object.fromEntries(kept)}});
  });
  return {
    sessionId,
    title: "",
    questions: play.shareContext(picked.map((x) => play.stripQuestion(x.item))),
    questionCount: picked.length,
  };
});

/**
 * Checks a round and moves the student's list; no result is written. A
 * repeated call returns the same outcome from the answers of the first one.
 * A round counts as practice in the progress summary (owner 2026-12-22).
 */
exports.finishMistakes = onCall(async (request) => {
  const {uid, profile} = await requireCaller(request);
  const data = request.data || {};
  const sessionId = String(data.sessionId || "");
  const sessionRef = db.collection(MISTAKE_SESSIONS).doc(uid);
  const listRef = db.collection(EXERCISE_MISTAKES).doc(uid);
  const noSession = () => new HttpsError("failed-precondition", "Start the practice again.",
      {reason: "no-session"});
  const open = roundOf(await sessionRef.get(), sessionId);
  if (!open) throw noSession();
  const ids = (open.questionIds || []).map(String);
  const byId = await bankItems(ids);
  const items = ids.map((id) => byId.get(id)).filter(Boolean);

  const {scored, left, again} = await db.runTransaction(async (tx) => {
    const [snap, listSnap] = await Promise.all([tx.get(sessionRef), tx.get(listRef)]);
    const session = roundOf(snap, sessionId);
    if (!session) throw noSession();
    const again = !!session.finishedAtMs;
    const answers = again ? session.answers || {} : play.cleanAnswers(items, data.answers);
    const result = play.scoreAttempt(items, answers, {skipNoKey: true});
    const outcomes = again ? [] : mistakes.outcomesOf(items, result.review,
        (id) => (session.exerciseOf || {})[id]);
    const count = writeMistakes(tx, uid, listSnap, outcomes, Date.now(), {played: !again});
    if (!again) {
      tx.set(sessionRef, {rounds: {...snap.data().rounds,
        [sessionId]: {...session, answers, finishedAtMs: Date.now()}}});
    }
    return {scored: result, left: count, again};
  });
  // Nothing here goes to a teacher: a nearly right answer is simply half.
  const review = scored.review.map((r) => ({...r, needsMarking: false}));
  const [extras] = await Promise.all([
    reviewExtras(items, review, profile.level),
    again ? null : safeRefresh(uid, "mistakes"),
  ]);
  return {
    score: scored.score,
    correct: scored.correct,
    total: scored.total,
    earned: scored.earned,
    possible: scored.possible,
    open: 0,
    bySkill: scored.bySkill,
    review,
    ...extras,
    late: false,
    status: "final",
    attemptNo: null,
    left,
  };
});

/**
 * Staff: ring the bell of the students who have this homework and have not
 * handed it in, at most once a day per student.
 */
exports.remindHomework = onCall(async (request) => {
  await requireStaff(request);
  const data = request.data || {};
  const exerciseId = docIdArg(data.exerciseId, "exerciseId");
  const ids = Array.isArray(data.studentIds) ?
    [...new Set(data.studentIds.map((x) => docIdArg(x, "studentIds")))] : [];
  if (!ids.length || ids.length > 100) {
    throw new HttpsError("invalid-argument", "Choose 1 to 100 students.");
  }
  const exSnap = await db.collection(EXERCISES).doc(exerciseId).get();
  const exercise = exSnap.exists ? exSnap.data() || {} : null;
  if (!exercise) throw new HttpsError("not-found", "Exercise not found.");
  if (exercise.isPublished === false) {
    throw new HttpsError("failed-precondition", "This exercise is not published.",
        {reason: "not-published"});
  }
  const nowMs = Date.now();
  const rung = await Promise.all(ids.map(async (studentId) => {
    const [assignment, done] = await Promise.all([
      db.collection(EXERCISE_ASSIGNMENTS).doc(`${exerciseId}_${studentId}`).get(),
      hasResult(studentId, exerciseId),
    ]);
    if (!assignment.exists || done) return false;
    try {
      await db.collection(NOTIFICATIONS)
          .doc(homework.reminderId(exerciseId, studentId, nowMs)).create({
            ...homework.reminderNotice({exerciseId, title: exercise.title,
              dueMs: millisOf((assignment.data() || {}).dueDate)}),
            kind: "homework",
            forRole: "student",
            userId: studentId,
            read: false,
            createdAt: FieldValue.serverTimestamp(),
          });
      return true;
    } catch (err) {
      if (err && err.code === 6) return false; // ALREADY_EXISTS: reminded today
      throw err;
    }
  }));
  const sent = rung.filter(Boolean).length;
  return {sent, skipped: ids.length - sent};
});
