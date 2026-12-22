"use strict";

// The Quiz words and rules the functions use (moved out of handlers/quiz.js
// on 2026-12-22, when the exercise review started to use the words too): an
// edited list lives in quiz_words/hsk<n>, else the built-in one counts.
const {db} = require("./shared");
const quiz = require("./quiz");

const QUIZ_WORDS = "quiz_words";
const RULES_DOC = "settings/quiz";
const BUILT_IN = quiz.loadWords();
const BUILT_IN_VERSION = "builtin-3.0";
const CACHE_MS = 60 * 1000;

let cache = null;

/**
 * The words of every HSK level (edited or built-in), their versions and the
 * rules; kept for a minute. [force] reads again (an attempt saw a newer list).
 */
async function quizData({force = false} = {}) {
  if (!force && cache && Date.now() - cache.at < CACHE_MS) return cache;
  const snaps = await Promise.all([
    db.doc(RULES_DOC).get(),
    ...[1, 2, 3, 4, 5, 6].map((n) => db.collection(QUIZ_WORDS).doc(`hsk${n}`).get()),
  ]);
  const words = {};
  const versions = {};
  for (let n = 1; n <= 6; n++) {
    const doc = snaps[n].exists ? snaps[n].data() || {} : null;
    const edited = doc && Array.isArray(doc.words) && doc.words.length;
    words[n] = edited ? doc.words : BUILT_IN[n];
    versions[n] = edited ? `v${doc.version || 1}` : BUILT_IN_VERSION;
  }
  const rules = quiz.normalizeRules(snaps[0].exists ? snaps[0].data() : null);
  cache = {at: Date.now(), words, versions, rules};
  return cache;
}

/** After a save: the next call reads the lists and the rules again. */
function forgetQuizData() {
  cache = null;
}

module.exports = {QUIZ_WORDS, RULES_DOC, BUILT_IN, quizData, forgetQuizData};
