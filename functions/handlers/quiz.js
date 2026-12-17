"use strict";

// Quiz (owner 2026-12-16): a game-like path per HSK level built from the
// HSK word list (functions/quiz_words, pure logic in functions/quiz.js).
// The answers stay here: a level is built from a seed kept in
// quiz_attempts/{uid}; the student gets the questions without answers and
// sends their choices once; quiz_progress/{uid} is written only here.
const crypto = require("crypto");
const {
  FieldValue,
  HttpsError,
  db,
  onCall,
  requireCaller,
} = require("../shared");
const quiz = require("../quiz");

const QUIZ_PROGRESS = "quiz_progress";
const QUIZ_ATTEMPTS = "quiz_attempts";
const WORDS = quiz.loadWords();

function totals() {
  const out = {};
  for (let n = 1; n <= 6; n++) out[n] = quiz.totalLevels(WORDS[n].length);
  return out;
}

async function requireStudent(request) {
  const caller = await requireCaller(request);
  if ((caller.profile.role || "student") !== "student") {
    throw new HttpsError("permission-denied", "The Quiz is for students.");
  }
  return caller;
}

/** Level 0 = the student's missed words of that HSK level (2026-12-17). */
function readArgs(data) {
  const hsk = Math.floor(Number(data && data.hsk));
  const mistakes = !!(data && data.mistakes === true);
  const levelNo = mistakes ? 0 : Math.floor(Number(data && data.levelNo));
  if (!(hsk >= 1 && hsk <= 6) || !(mistakes || levelNo >= 1)) {
    throw new HttpsError("invalid-argument", "hsk (1-6) and levelNo are required.");
  }
  return {hsk, levelNo, mistakes};
}

function missedOf(progress, hsk) {
  const m = progress && progress.missed && progress.missed[`hsk${hsk}`];
  return Array.isArray(m) ? m.map(String) : [];
}

/** The six paths with the student's progress and which are open. */
exports.quizOverview = onCall(async (request) => {
  const {uid, profile} = await requireStudent(request);
  const snap = await db.collection(QUIZ_PROGRESS).doc(uid).get();
  const progress = snap.exists ? snap.data() || {} : {};
  const own = Math.max(1, quiz.hskOf(profile.level));
  const t = totals();
  return {
    ownHsk: own,
    paths: [1, 2, 3, 4, 5, 6].map((hsk) => {
      const p = progress[`hsk${hsk}`] || {};
      return {
        hsk,
        open: hsk <= own,
        total: t[hsk],
        words: WORDS[hsk].length,
        unlocked: quiz.unlockedOf(progress, hsk),
        best: p.best || {},
        missed: missedOf(progress, hsk).length,
      };
    }),
  };
});

/** Builds a level with a new seed and returns its questions (no answers). */
exports.startQuizLevel = onCall(async (request) => {
  const {uid, profile} = await requireStudent(request);
  const {hsk, levelNo, mistakes} = readArgs(request.data);
  // The device has a Chinese voice: listening questions may come.
  const listen = !!(request.data && request.data.listen === true);
  const snap = await db.collection(QUIZ_PROGRESS).doc(uid).get();
  const progress = snap.exists ? snap.data() || {} : {};
  const refusal = quiz.playRefusal({
    hsk, levelNo: mistakes ? 1 : levelNo, studentLevel: profile.level, progress,
    wordCount: WORDS[hsk].length,
  });
  if (refusal) {
    throw new HttpsError("failed-precondition", "This level is not open yet.",
        {reason: refusal});
  }
  const seed = crypto.randomBytes(8).toString("hex");
  const earlier = quiz.earlierWords(WORDS, hsk);
  const missed = mistakes ? missedOf(progress, hsk) : [];
  const level = mistakes ?
    quiz.buildMistakeLevel(WORDS[hsk], missed, seed, earlier, {listen}) :
    quiz.buildLevel(WORDS[hsk], levelNo, seed, earlier, {listen});
  if (!level) {
    throw new HttpsError("failed-precondition", "No missed words to practise.",
        {reason: "no-mistakes"});
  }
  await db.collection(QUIZ_ATTEMPTS).doc(uid).set({
    hsk, levelNo, seed, listen, ...(mistakes ? {missed} : {}),
    startedAt: FieldValue.serverTimestamp(),
  });
  return {
    hsk, levelNo, kind: level.kind, total: quiz.totalLevels(WORDS[hsk].length),
    pass: Math.ceil((level.questions.length * quiz.PASS) / quiz.QUESTIONS), questions: quiz.publicQuestions(level),
  };
});

/** Checks the level once, keeps the best score and opens the next level. */
exports.finishQuizLevel = onCall(async (request) => {
  const {uid} = await requireStudent(request);
  const {hsk, levelNo} = readArgs(request.data);
  const raw = request.data && request.data.answers;
  const answers = raw && typeof raw === "object" ? raw : {};
  const attemptRef = db.collection(QUIZ_ATTEMPTS).doc(uid);
  const progressRef = db.collection(QUIZ_PROGRESS).doc(uid);
  const wordCount = WORDS[hsk].length;
  return db.runTransaction(async (tx) => {
    const [attemptSnap, progressSnap] = await Promise.all([tx.get(attemptRef), tx.get(progressRef)]);
    const attempt = attemptSnap.exists ? attemptSnap.data() || {} : null;
    if (!attempt || attempt.hsk !== hsk || attempt.levelNo !== levelNo) {
      throw new HttpsError("failed-precondition", "Start this level again.",
          {reason: "no-attempt"});
    }
    const opts = {listen: attempt.listen === true};
    const earlier = quiz.earlierWords(WORDS, hsk);
    const level = levelNo === 0 ?
      quiz.buildMistakeLevel(WORDS[hsk], attempt.missed || [], attempt.seed, earlier, opts) :
      quiz.buildLevel(WORDS[hsk], levelNo, attempt.seed, earlier, opts);
    if (!level) {
      throw new HttpsError("failed-precondition", "Start this level again.",
          {reason: "no-attempt"});
    }
    const result = quiz.checkLevel(level, answers);
    const progress = progressSnap.exists ? progressSnap.data() || {} : {};
    // A mistakes level never opens levels; every level updates the missed words.
    const entry = levelNo === 0 ?
      {unlocked: quiz.unlockedOf(progress, hsk), total: quiz.totalLevels(wordCount)} :
      quiz.progressAfter(progress, hsk, levelNo, wordCount, result);
    const missed = quiz.missedAfter(missedOf(progress, hsk), level, result);
    tx.set(progressRef, {
      ...(levelNo === 0 ? {} : {[`hsk${hsk}`]: entry}),
      missed: {[`hsk${hsk}`]: missed},
      updatedAt: FieldValue.serverTimestamp(),
    }, {merge: true});
    tx.delete(attemptRef);
    return {
      hsk, levelNo, kind: level.kind,
      correct: result.correct, total: result.total, score: result.score,
      passed: result.passed, pass: Math.ceil((level.questions.length * quiz.PASS) / quiz.QUESTIONS),
      unlocked: entry.unlocked, lastLevel: entry.total, missed: missed.length,
      review: result.review.map((r) => ({id: r.id, given: r.given, answer: r.answer, correct: r.correct})),
    };
  });
});
