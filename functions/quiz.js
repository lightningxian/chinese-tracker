"use strict";

// Quiz (owner 2026-12-16): a game-like path per HSK level, built from the
// HSK word list. Owner answers: questions are made from the word list;
// levels follow the word list (about 5 new words per level); every 10th
// level is an EXAM over the 9 levels before it and must be passed to go on;
// a student opens their own HSK level and below. 10 questions a level,
// 7 right to pass. Pure logic, no Firebase: tested by test_quiz.js.

const NEW_PER_LEVEL = 5;
const QUESTIONS = 10;
const PASS = 7;
const BLOCK = 10; // 9 learning levels + 1 exam
const LEARN_PER_BLOCK = BLOCK - 1;
const TYPES = ["meaning", "hanzi", "pinyin", "reading"];

/** FNV-1a hash of a string, as a 32-bit seed. */
function hashSeed(seed) {
  let h = 2166136261;
  for (const ch of String(seed)) {
    h ^= ch.charCodeAt(0);
    h = Math.imul(h, 16777619) >>> 0;
  }
  return h >>> 0;
}

/** A small seeded random generator (mulberry32): the same seed, the same level. */
function rng(seed) {
  let a = hashSeed(seed);
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function shuffle(list, rand) {
  const out = [...list];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(rand() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

/** Number of learning levels for a word list of [wordCount] words. */
function learnLevels(wordCount) {
  return Math.ceil(Math.max(0, wordCount) / NEW_PER_LEVEL);
}

/** All levels (learning + exams) of one HSK path. */
function totalLevels(wordCount) {
  const learn = learnLevels(wordCount);
  const full = Math.floor(learn / LEARN_PER_BLOCK);
  const rest = learn % LEARN_PER_BLOCK;
  return full * BLOCK + (rest ? rest + 1 : 0);
}

/**
 * What level [levelNo] (1-based) is: a learning level with its new words,
 * or an exam over the learning levels of its block.
 * @return {{kind: string, from: number, to: number}|null} word index range
 *   [from, to) in the HSK word list; null when out of range.
 */
function levelInfo(levelNo, wordCount) {
  const n = Math.floor(Number(levelNo));
  if (!(n >= 1) || n > totalLevels(wordCount)) return null;
  const learn = learnLevels(wordCount);
  const block = Math.floor((n - 1) / BLOCK);
  const pos = (n - 1) % BLOCK;
  const firstLearn = block * LEARN_PER_BLOCK;
  const inBlock = Math.min(LEARN_PER_BLOCK, learn - firstLearn);
  const words = (i) => Math.min(i * NEW_PER_LEVEL, wordCount);
  if (pos === inBlock) {
    return {kind: "exam", from: words(firstLearn), to: words(firstLearn + inBlock)};
  }
  const i = firstLearn + pos;
  return {kind: "learn", from: words(i), to: words(i + 1)};
}

/** The meaning shown for a word: its first senses, kept short. */
function shortMeaning(word) {
  const m = Array.isArray(word.m) ? word.m : [word.m || ""];
  let out = "";
  for (const sense of m) {
    const s = String(sense || "").trim();
    if (!s) continue;
    const next = out ? `${out}; ${s}` : s;
    if (out && next.length > 40) break;
    out = next;
  }
  return out.length > 60 ? `${out.slice(0, 57)}…` : out;
}

/** What a question type shows, and what its choices are. */
function sides(type, word) {
  switch (type) {
    case "hanzi": return {prompt: shortMeaning(word), choice: word.s};
    case "pinyin": return {prompt: word.s, choice: word.p};
    case "reading": return {prompt: word.p, choice: word.s};
    default: return {prompt: word.s, choice: shortMeaning(word)};
  }
}

/**
 * Builds one level. [words] is the HSK level's own word list
 * (`{s, p, m}`: simplified, pinyin, meanings), [earlier] the words of the
 * lower HSK levels (only used for wrong choices). [seed] changes the
 * questions from one try to the next.
 * @return {{kind: string, questions: Array<Object>}|null}
 */
function buildLevel(words, levelNo, seed, earlier = []) {
  const info = levelInfo(levelNo, words.length);
  if (!info) return null;
  const rand = rng(`${levelNo}|${seed}`);
  const block = words.slice(info.from, info.to);
  let targets;
  if (info.kind === "exam") {
    const pick = shuffle(block, rand);
    targets = [];
    while (targets.length < QUESTIONS && pick.length) {
      targets.push(pick[targets.length % pick.length]);
    }
  } else {
    // The new words first, then review of earlier words of this HSK level
    // (the new ones again when there is nothing earlier yet).
    const review = shuffle(words.slice(0, info.from), rand);
    targets = [...block];
    let r = 0;
    while (targets.length < QUESTIONS) {
      targets.push(review.length ? review[r % review.length] : block[r % block.length]);
      r++;
    }
    targets = [...targets.slice(0, block.length), ...shuffle(targets.slice(block.length), rand)];
  }
  // Wrong choices come from words the student has met: this HSK level up
  // to this level, and the levels below.
  const pool = [...earlier, ...words.slice(0, info.to)];
  const seen = new Map();
  const questions = targets.map((word, i) => {
    const times = seen.get(word.s) || 0;
    seen.set(word.s, times + 1);
    // A new word's first question asks its meaning; the rest vary.
    const type = info.kind === "learn" && i < block.length ? "meaning" :
      TYPES[Math.floor(rand() * TYPES.length)];
    const {prompt, choice} = sides(type, word);
    const wrong = [];
    const taken = new Set([choice]);
    for (const w of shuffle(pool, rand)) {
      if (wrong.length === 3) break;
      if (w.s === word.s) continue;
      const other = sides(type, w);
      const c = other.choice;
      // A word that fits the same prompt (same pinyin or meaning) would be a
      // second right answer.
      if (!c || taken.has(c) || other.prompt === prompt) continue;
      taken.add(c);
      wrong.push(c);
    }
    const options = shuffle([choice, ...wrong], rand);
    return {id: `q${i + 1}`, type, prompt, options, answer: options.indexOf(choice)};
  });
  return {kind: info.kind, questions};
}

/** The questions as the student may see them: no answers. */
function publicQuestions(level) {
  return level.questions.map(({id, type, prompt, options}) => ({id, type, prompt, options}));
}

/**
 * Checks the answers (`{q1: 2, …}`, a choice index per question).
 * @return {{correct: number, total: number, score: number, passed: boolean,
 *   review: Array<Object>}}
 */
function checkLevel(level, answers = {}) {
  const review = level.questions.map((q) => {
    const raw = answers[q.id];
    const given = Number.isInteger(raw) ? raw : null;
    return {id: q.id, given, answer: q.answer, correct: given === q.answer};
  });
  const correct = review.filter((r) => r.correct).length;
  const total = level.questions.length;
  return {correct, total, score: Math.round((correct / Math.max(1, total)) * 100),
    passed: correct >= PASS, review};
}

/** The HSK number (1–6) of a student level such as `HSK 3`; 0 when none. */
function hskOf(level) {
  const m = String(level || "").match(/([1-6])/);
  return m ? Number(m[1]) : 0;
}

/** Highest level the student may open on one path (1 = only the first). */
function unlockedOf(progress, hsk) {
  const p = (progress && progress[`hsk${hsk}`]) || {};
  return Math.max(1, Number(p.unlocked) || 1);
}

/**
 * Whether a student may play [levelNo] of HSK [hsk].
 * @return {string} "" when allowed, else the reason.
 */
function playRefusal({hsk, levelNo, studentLevel, progress, wordCount}) {
  const h = Number(hsk);
  if (!(h >= 1 && h <= 6)) return "bad-hsk";
  const own = hskOf(studentLevel);
  if (h > Math.max(1, own)) return "hsk-locked";
  if (!levelInfo(levelNo, wordCount)) return "bad-level";
  if (Number(levelNo) > unlockedOf(progress, h)) return "level-locked";
  return "";
}

/**
 * The path after a finished level: a pass opens the next level; the best
 * score per level is kept (exams too).
 * @return {Object} the new `hsk<n>` entry
 */
function progressAfter(progress, hsk, levelNo, wordCount, result) {
  const key = `hsk${hsk}`;
  const old = (progress && progress[key]) || {};
  const best = {...(old.best || {})};
  const n = String(levelNo);
  best[n] = Math.max(Number(best[n]) || 0, result.score);
  let unlocked = unlockedOf(progress, hsk);
  if (result.passed) unlocked = Math.max(unlocked, Math.min(Number(levelNo) + 1, totalLevels(wordCount)));
  const passed = Object.values(best).filter((s) => s >= PASS * 10).length;
  return {unlocked, best, passed, total: totalLevels(wordCount)};
}

/** Words per HSK level in the bundled lists (quiz_words/hsk<n>.json). */
function loadWords(dir = `${__dirname}/quiz_words`) {
  const out = {};
  for (let n = 1; n <= 6; n++) out[n] = require(`${dir}/hsk${n}.json`);
  return out;
}

/** The lower HSK levels' words, for wrong choices. */
function earlierWords(all, hsk) {
  const out = [];
  for (let n = 1; n < hsk; n++) out.push(...(all[n] || []));
  return out;
}

module.exports = {
  loadWords, earlierWords,
  NEW_PER_LEVEL, QUESTIONS, PASS, BLOCK,
  rng, learnLevels, totalLevels, levelInfo, shortMeaning, buildLevel,
  publicQuestions, checkLevel, hskOf, unlockedOf, playRefusal, progressAfter,
};
