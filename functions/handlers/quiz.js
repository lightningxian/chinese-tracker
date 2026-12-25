"use strict";

// Quiz (owner 2026-12-16): a game-like path per HSK level built from the
// HSK word list (functions/quiz_words, pure logic in functions/quiz.js).
// The answers stay here: a level's questions are kept with their answers in
// quiz_attempts/{uid} (no client reads it); the student gets them without
// answers and sends their choices once; quiz_progress/{uid} is written only
// here. Owner 2026-12-21: the admin edits the words (quiz_words/hsk<n>,
// written only by saveQuizWords; none = the built-in list) and the rules
// (settings/quiz, saveQuizRules). An attempt keeps the rules and the
// questions it started with, so an edited list never breaks a running level.
const crypto = require("crypto");
const {
  FieldValue,
  HttpsError,
  db,
  logger,
  msOf,
  onCall,
  refreshProgressSummary,
  requireAdmin,
  requireCaller,
  writeAudit,
} = require("../shared");
const mistakesLogic = require("../mistakes");
const quiz = require("../quiz");
const {QUIZ_WORDS, RULES_DOC, BUILT_IN, quizData, forgetQuizData} = require("../quiz_data");

const QUIZ_PROGRESS = "quiz_progress";
const QUIZ_ATTEMPTS = "quiz_attempts";

/** simplified word -> built-in entries, for English of imported words. */
const ENGLISH_INDEX = (() => {
  const index = new Map();
  for (let n = 1; n <= 6; n++) {
    for (const w of BUILT_IN[n]) index.set(w.s, [...(index.get(w.s) || []), w]);
  }
  return index;
})();

function totals(data) {
  const out = {};
  for (let n = 1; n <= 6; n++) out[n] = quiz.totalLevels(data.words[n].length, data.rules);
  return out;
}

async function requireStudent(request) {
  // Owner 2026-12-22: the Quiz can be tried in a preview. `uid` is then the
  // previewed student; every write below goes by actorUid / preview / sample.
  const caller = await requireCaller(request, {preview: ["student"]});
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

function readHsk(data) {
  const hsk = Math.floor(Number(data && data.hsk));
  if (!(hsk >= 1 && hsk <= 6)) throw new HttpsError("invalid-argument", "hsk (1-6) is required.");
  return hsk;
}

function missedOf(progress, hsk) {
  const m = progress && progress.missed && progress.missed[`hsk${hsk}`];
  return Array.isArray(m) ? m.map(String) : [];
}

/** word → {right, dueDay} of the missed words (2026-12-22; older ones have none). */
function missedInfoOf(progress, hsk) {
  const m = progress && progress.missedInfo && progress.missedInfo[`hsk${hsk}`];
  return m && typeof m === "object" ? m : {};
}

/** The highest open level: a shorter list or other rules never open past its end. */
function unlockedIn(progress, hsk, total) {
  return Math.min(quiz.unlockedOf(progress, hsk), Math.max(1, total));
}

/** The six paths with the student's progress and which are open. */
exports.quizOverview = onCall(async (request) => {
  const {uid, profile} = await requireStudent(request);
  const [snap, data] = await Promise.all([db.collection(QUIZ_PROGRESS).doc(uid).get(), quizData()]);
  const progress = snap.exists ? snap.data() || {} : {};
  const own = Math.max(1, quiz.hskOf(profile.level));
  const t = totals(data);
  const nowMs = Date.now();
  return {
    ownHsk: own,
    paths: [1, 2, 3, 4, 5, 6].map((hsk) => {
      const p = progress[`hsk${hsk}`] || {};
      return {
        hsk,
        open: hsk <= own,
        total: t[hsk],
        words: data.words[hsk].length,
        unlocked: unlockedIn(progress, hsk, t[hsk]),
        best: p.best || {},
        // missed, missedDue (today, Jakarta), missedNext (yyyyMMdd or "").
        ...quiz.missedStatus(missedOf(progress, hsk), missedInfoOf(progress, hsk), data.words[hsk], nowMs),
        examEvery: data.rules.examEvery,
        passScore: quiz.passScore(data.rules),
      };
    }),
  };
});

/** Builds a level with a new seed and returns its questions (no answers).
 * `newWords`: the words a learning level brings, to read first (2026-12-22);
 * an attempt has no time limit, so reading costs nothing. */
exports.startQuizLevel = onCall(async (request) => {
  const {uid, profile, actorUid} = await requireStudent(request);
  const {hsk, levelNo, mistakes} = readArgs(request.data);
  // The device has a Chinese voice: listening questions may come.
  const listen = !!(request.data && request.data.listen === true);
  // The app's language goes first in the meanings (owner 2026-12-21).
  const lang = request.data && request.data.lang === "en" ? "en" : "id";
  const [snap, data] = await Promise.all([db.collection(QUIZ_PROGRESS).doc(uid).get(), quizData()]);
  const progress = snap.exists ? snap.data() || {} : {};
  const {rules} = data;
  const words = data.words[hsk];
  // Levels kept when the list changed (owner 2026-12-21): an opened level
  // past the new end counts as the last one.
  const total = quiz.totalLevels(words.length, rules);
  const refusal = quiz.playRefusal({
    hsk, levelNo: mistakes ? 1 : Math.min(levelNo, Math.max(1, total)), studentLevel: profile.level,
    progress, wordCount: words.length, rules,
  });
  if (refusal || (!mistakes && levelNo > total)) {
    throw new HttpsError("failed-precondition", "This level is not open yet.",
        {reason: refusal || "bad-level"});
  }
  const seed = crypto.randomBytes(8).toString("hex");
  const earlier = quiz.earlierWords(data.words, hsk);
  const missed = mistakes ?
    quiz.pickMissed(missedOf(progress, hsk), missedInfoOf(progress, hsk), words, rules) : [];
  const opts = {listen, lang, rules};
  const level = mistakes ?
    quiz.buildMistakeLevel(words, missed, seed, earlier, opts) :
    quiz.buildLevel(words, levelNo, seed, earlier, opts);
  if (!level) {
    throw new HttpsError("failed-precondition", "No missed words to practise.",
        {reason: "no-mistakes"});
  }
  // A preview never touches the real student's open level.
  await db.collection(QUIZ_ATTEMPTS).doc(actorUid).set({
    hsk, levelNo, seed, listen, lang, rules, wordsVersion: data.versions[hsk],
    ...(mistakes ? {missed} : {}),
    kind: level.kind, questions: level.questions,
    startedAt: FieldValue.serverTimestamp(),
  });
  return {
    hsk, levelNo, kind: level.kind, total,
    pass: quiz.passNeeded(level.questions.length, rules), questions: quiz.publicQuestions(level),
    newWords: mistakes ? [] : quiz.newWords(words, levelNo, {rules, lang}),
    passedBefore: !mistakes && quiz.passedBefore(progress, hsk, levelNo, rules),
  };
});

/**
 * The words of the levels a student has opened on one HSK path, level by
 * level (owner 2026-12-22). Same HSK permission as startQuizLevel; no words
 * of a level that is still closed.
 */
exports.quizLevelWords = onCall(async (request) => {
  const {uid, profile} = await requireStudent(request);
  const hsk = readHsk(request.data);
  const lang = request.data && request.data.lang === "en" ? "en" : "id";
  const [snap, data] = await Promise.all([db.collection(QUIZ_PROGRESS).doc(uid).get(), quizData()]);
  const progress = snap.exists ? snap.data() || {} : {};
  const {rules} = data;
  const words = data.words[hsk];
  const refusal = quiz.playRefusal({
    hsk, levelNo: 1, studentLevel: profile.level, progress, wordCount: words.length, rules,
  });
  if (refusal) {
    throw new HttpsError("failed-precondition", "This level is not open yet.", {reason: refusal});
  }
  const total = quiz.totalLevels(words.length, rules);
  const unlocked = unlockedIn(progress, hsk, total);
  return {hsk, total, unlocked, levels: quiz.levelWords(words, unlocked, {rules, lang})};
});

/**
 * The level of an open attempt with its answers. One that was opened before
 * 2026-12-25 has no questions: it is built again from its seed, or null when
 * its word list changed meanwhile.
 */
function levelOfAttempt(attempt, data, rules) {
  const {hsk, levelNo} = attempt;
  if (Array.isArray(attempt.questions)) {
    return {kind: attempt.kind, questions: attempt.questions};
  }
  if (attempt.wordsVersion !== data.versions[hsk]) return null;
  const opts = {listen: attempt.listen === true, lang: attempt.lang || "id", rules};
  const earlier = quiz.earlierWords(data.words, hsk);
  return levelNo === 0 ?
    quiz.buildMistakeLevel(data.words[hsk], attempt.missed || [], attempt.seed, earlier, opts) :
    quiz.buildLevel(data.words[hsk], levelNo, attempt.seed, earlier, opts);
}

/** Checks the level once, keeps the best score and opens the next level. */
exports.finishQuizLevel = onCall(async (request) => {
  const {uid, actorUid, preview, sample} = await requireStudent(request);
  const {hsk, levelNo} = readArgs(request.data);
  const raw = request.data && request.data.answers;
  const answers = raw && typeof raw === "object" ? raw : {};
  const attemptRef = db.collection(QUIZ_ATTEMPTS).doc(actorUid);
  const progressRef = db.collection(QUIZ_PROGRESS).doc(uid);
  const peek = await attemptRef.get();
  let data = await quizData();
  const want = peek.exists ? (peek.data() || {}).wordsVersion : null;
  // Started on a list this server has not read yet: read it again.
  if (want && want !== data.versions[hsk]) data = await quizData({force: true});
  const words = data.words[hsk];
  const {firstToday, out} = await db.runTransaction(async (tx) => {
    const [attemptSnap, progressSnap] = await Promise.all([tx.get(attemptRef), tx.get(progressRef)]);
    const attempt = attemptSnap.exists ? attemptSnap.data() || {} : null;
    const rules = quiz.normalizeRules((attempt || {}).rules);
    const level = attempt && attempt.hsk === hsk && attempt.levelNo === levelNo ?
      levelOfAttempt(attempt, data, rules) : null;
    if (!level) {
      throw new HttpsError("failed-precondition", "Start this level again.",
          {reason: "no-attempt"});
    }
    const result = quiz.checkLevel(level, answers, rules);
    const progress = progressSnap.exists ? progressSnap.data() || {} : {};
    // A mistakes level never opens levels; every level updates the missed words.
    const entry = levelNo === 0 ?
      {unlocked: quiz.unlockedOf(progress, hsk), total: quiz.totalLevels(words.length, rules)} :
      quiz.progressAfter(progress, hsk, levelNo, words.length, result, rules);
    const nowMs = Date.now();
    const playedMs = msOf(progress.lastPlayedAt);
    // Words that left the word list go too (also those of this level): nobody
    // can practise them.
    const known = new Set(words.map((w) => w.s));
    const after = quiz.missedAfter(
        missedOf(progress, hsk).filter((w) => known.has(w)), missedInfoOf(progress, hsk),
        level, result, nowMs);
    const missed = after.missed.filter((w) => known.has(w));
    const info = Object.fromEntries(
        Object.entries(after.info).filter(([w]) => known.has(w)));
    const key = `hsk${hsk}`;
    // Owner 2026-12-22: a preview keeps the path of the sample student only.
    // mergeFields, not merge: a word that left missedInfo must be gone.
    if (!preview || sample) {
      tx.set(progressRef, {
        ...(levelNo === 0 ? {} : {[key]: entry}),
        missed: {[key]: missed},
        missedInfo: {[key]: info},
        updatedAt: FieldValue.serverTimestamp(),
        lastPlayedAt: FieldValue.serverTimestamp(),
      }, {mergeFields: [...(levelNo === 0 ? [] : [key]), `missed.${key}`, `missedInfo.${key}`,
        "updatedAt", "lastPlayedAt"]});
    }
    tx.delete(attemptRef);
    const out = {
      hsk, levelNo, kind: level.kind,
      correct: result.correct, total: result.total, score: result.score,
      passed: result.passed, pass: quiz.passNeeded(level.questions.length, rules),
      unlocked: entry.unlocked, lastLevel: entry.total,
      ...quiz.missedStatus(missed, info, words, nowMs),
      review: result.review.map((r) => ({id: r.id, given: r.given, answer: r.answer, correct: r.correct})),
    };
    return {
      firstToday: !preview && (!playedMs || mistakesLogic.dayKey(playedMs) !== mistakesLogic.dayKey(nowMs)),
      out,
    };
  });
  // "Last practice" of the progress report counts days, and the refresh reads
  // a lot while the student waits: only the first level of a Jakarta day. The
  // result counts without it. Never for a preview (firstToday is false).
  if (firstToday) {
    try {
      await refreshProgressSummary(uid);
    } catch (err) {
      logger.error(`progress summary ${uid} (quiz)`, err);
    }
  }
  return out;
});

/**
 * The editor (admin, owner 2026-12-21): one HSK level's words, whether they
 * are the built-in list, the counts of every level and the rules.
 */
exports.quizAdmin = onCall(async (request) => {
  await requireAdmin(request);
  const hsk = readHsk(request.data);
  const doc = await db.collection(QUIZ_WORDS).doc(`hsk${hsk}`).get();
  const data = await quizData({force: true});
  const edited = doc.exists && Array.isArray((doc.data() || {}).words) && doc.data().words.length;
  const t = totals(data);
  return {
    hsk,
    words: data.words[hsk],
    version: edited ? Number(doc.data().version) || 1 : 0,
    builtIn: !edited,
    builtInCount: BUILT_IN[hsk].length,
    counts: [1, 2, 3, 4, 5, 6].map((n) => ({hsk: n, words: data.words[n].length, levels: t[n]})),
    rules: data.rules,
    defaults: quiz.DEFAULT_RULES,
  };
});

/**
 * Saves one HSK level's whole word list ([reset] = back to the built-in
 * list). [baseVersion] is the version the editor loaded: another admin's
 * save in between is refused, so nothing is overwritten unseen.
 */
exports.saveQuizWords = onCall(async (request) => {
  const caller = await requireAdmin(request);
  const hsk = readHsk(request.data);
  const reset = request.data && request.data.reset === true;
  const base = Math.floor(Number(request.data && request.data.baseVersion)) || 0;
  let cleaned = null;
  if (!reset) {
    cleaned = quiz.cleanWords(request.data && request.data.words, ENGLISH_INDEX);
    if (cleaned.errors.length) {
      throw new HttpsError("invalid-argument", "Some words are not complete.",
          {reason: "bad-words", errors: cleaned.errors.slice(0, 20)});
    }
  }
  const ref = db.collection(QUIZ_WORDS).doc(`hsk${hsk}`);
  const version = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const old = snap.exists ? snap.data() || {} : {};
    const current = Number(old.version) || 0;
    if (current !== base) {
      throw new HttpsError("aborted", "Someone else changed this list. Open it again.",
          {reason: "changed"});
    }
    // The version keeps counting after a reset, so a started level never
    // meets a different list with the same version.
    const last = Math.max(current, Number(old.lastVersion) || 0);
    if (reset) {
      tx.set(ref, {hsk, words: [], version: 0, lastVersion: last, count: 0,
        updatedAt: FieldValue.serverTimestamp(), updatedBy: caller.uid});
      return 0;
    }
    const next = last + 1;
    tx.set(ref, {
      hsk, words: cleaned.words, version: next, lastVersion: next, count: cleaned.words.length,
      updatedAt: FieldValue.serverTimestamp(), updatedBy: caller.uid,
    });
    return next;
  });
  forgetQuizData();
  await writeAudit({
    action: reset ? "quiz.words.reset" : "quiz.words.save",
    actorId: caller.uid, actorName: caller.profile.name || caller.profile.email || "",
    targetType: "quiz_words", targetId: `hsk${hsk}`,
    detail: reset ? `HSK ${hsk}: back to the built-in list` :
      `HSK ${hsk}: ${cleaned.words.length} words (version ${version})`,
  });
  return {hsk, version, count: reset ? BUILT_IN[hsk].length : cleaned.words.length};
});

/** Saves the rules (settings/quiz); out-of-range values are refused. */
exports.saveQuizRules = onCall(async (request) => {
  const caller = await requireAdmin(request);
  const raw = (request.data && request.data.rules) || {};
  const rules = quiz.normalizeRules(raw);
  for (const key of Object.keys(quiz.DEFAULT_RULES)) {
    if (Math.floor(Number(raw[key])) !== rules[key]) {
      throw new HttpsError("invalid-argument", "A rule is out of range.", {reason: "bad-rule", key});
    }
  }
  await db.doc(RULES_DOC).set({...rules, updatedAt: FieldValue.serverTimestamp(), updatedBy: caller.uid});
  forgetQuizData();
  await writeAudit({
    action: "quiz.rules.save", actorId: caller.uid,
    actorName: caller.profile.name || caller.profile.email || "",
    targetType: "settings", targetId: "quiz",
    detail: `${rules.perLevel} new words a level, ${rules.questions} questions, ` +
      `${rules.pass} to pass, an exam every ${rules.examEvery} levels`,
  });
  return {rules};
});
