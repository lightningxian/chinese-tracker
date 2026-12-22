"use strict";

// Quiz (owner 2026-12-16): a game-like path per HSK level, built from the
// HSK word list. Owner answers: questions are made from the word list;
// levels follow the word list (about 5 new words per level); every 10th
// level is an EXAM over the 9 levels before it and must be passed to go on;
// a student opens their own HSK level and below. 10 questions a level,
// 7 right to pass. Pure logic, no Firebase: tested by test_quiz.js.
// Owner 2026-12-21: the HSK 3.0 lists of the centre (Indonesian meanings,
// English added); meanings show in both languages, the app's language first;
// the admin edits the words and these rules (settings/quiz).

const mistakes = require("./mistakes");

const NEW_PER_LEVEL = 5;
const QUESTIONS = 10;
const PASS = 7;
const BLOCK = 10; // 9 learning levels + 1 exam
/** The rules unless the admin changed them (settings/quiz). */
const DEFAULT_RULES = Object.freeze({
  perLevel: NEW_PER_LEVEL, questions: QUESTIONS, pass: PASS, examEvery: BLOCK,
});
const TYPES = ["meaning", "hanzi", "pinyin", "reading"];
// Owner 2026-12-17: "listen" plays the word with the device's Chinese voice
// and asks which word it was; only when the device has such a voice.
const LISTEN = "listen";
const MAX_MISSED = 100;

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

function clampInt(value, min, max, fallback) {
  const n = Math.floor(Number(value));
  return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : fallback;
}

/**
 * The rules from settings/quiz, made safe: new words per level 1–20,
 * questions 4–30, right answers to pass 1–questions, an exam every 2–30
 * levels. Anything missing takes the default.
 */
function normalizeRules(raw) {
  const r = raw && typeof raw === "object" ? raw : {};
  const questions = clampInt(r.questions, 4, 30, QUESTIONS);
  const passDefault = Math.min(questions, Math.ceil((questions * PASS) / QUESTIONS));
  return {
    perLevel: clampInt(r.perLevel, 1, 20, NEW_PER_LEVEL),
    questions,
    pass: clampInt(r.pass, 1, questions, passDefault),
    examEvery: clampInt(r.examEvery, 2, 30, BLOCK),
  };
}

/** Right answers needed out of [total] questions (the same share as the rules). */
function passNeeded(total, rules = DEFAULT_RULES) {
  return Math.ceil((total * rules.pass) / rules.questions);
}

/** The score (0–100) that passes a level under [rules]: 70 by default. */
function passScore(rules = DEFAULT_RULES) {
  return Math.ceil((rules.pass * 100) / rules.questions);
}

/** Number of learning levels for a word list of [wordCount] words. */
function learnLevels(wordCount, rules = DEFAULT_RULES) {
  return Math.ceil(Math.max(0, wordCount) / rules.perLevel);
}

/** All levels (learning + exams) of one HSK path. */
function totalLevels(wordCount, rules = DEFAULT_RULES) {
  const learn = learnLevels(wordCount, rules);
  const perBlock = rules.examEvery - 1;
  const full = Math.floor(learn / perBlock);
  const rest = learn % perBlock;
  return full * rules.examEvery + (rest ? rest + 1 : 0);
}

/**
 * What level [levelNo] (1-based) is: a learning level with its new words,
 * or an exam over the learning levels of its block.
 * @return {{kind: string, from: number, to: number}|null} word index range
 *   [from, to) in the HSK word list; null when out of range.
 */
function levelInfo(levelNo, wordCount, rules = DEFAULT_RULES) {
  const n = Math.floor(Number(levelNo));
  if (!(n >= 1) || n > totalLevels(wordCount, rules)) return null;
  const learn = learnLevels(wordCount, rules);
  const perBlock = rules.examEvery - 1;
  const block = Math.floor((n - 1) / rules.examEvery);
  const pos = (n - 1) % rules.examEvery;
  const firstLearn = block * perBlock;
  const inBlock = Math.min(perBlock, learn - firstLearn);
  const words = (i) => Math.min(i * rules.perLevel, wordCount);
  if (pos === inBlock) {
    return {kind: "exam", from: words(firstLearn), to: words(firstLearn + inBlock)};
  }
  const i = firstLearn + pos;
  return {kind: "learn", from: words(i), to: words(i + 1)};
}

/** First senses of a list, kept to about [soft] characters, never over [hard]. */
function shortSenses(list, soft = 40, hard = 60) {
  const m = Array.isArray(list) ? list : [list || ""];
  let out = "";
  for (const sense of m) {
    const s = String(sense || "").trim();
    if (!s) continue;
    const next = out ? `${out}; ${s}` : s;
    if (out && next.length > soft) break;
    out = next;
  }
  return out.length > hard ? `${out.slice(0, hard - 3)}…` : out;
}

/** The English meaning shown for a word: its first senses, kept short. */
function shortMeaning(word) {
  return shortSenses(word.m);
}

/**
 * The meaning shown for a word (owner 2026-12-21, "Indonesia / English"):
 * both languages, the student's app language first; one when the other is
 * missing. [lang] "id" or "en"; none = English only (lists before 3.0).
 */
function meaningOf(word, lang) {
  const id = shortSenses(word.i, 22, 34);
  const en = shortSenses(word.m, 22, 34);
  if (!lang) return shortMeaning(word) || id;
  const [first, second] = lang === "en" ? [en, id] : [id, en];
  if (first && second) return `${first} / ${second}`;
  return first || second;
}

/** What a question type shows, and what its choices are. */
function sides(type, word, lang) {
  switch (type) {
    case "hanzi": return {prompt: meaningOf(word, lang), choice: word.s};
    case "pinyin": return {prompt: word.s, choice: word.p};
    case "reading": return {prompt: word.p, choice: word.s};
    case LISTEN: return {prompt: "", choice: word.s};
    default: return {prompt: word.s, choice: meaningOf(word, lang)};
  }
}

/**
 * Builds one level. [words] is the HSK level's own word list
 * (`{s, p, m}`: simplified, pinyin, meanings), [earlier] the words of the
 * lower HSK levels (only used for wrong choices). [seed] changes the
 * questions from one try to the next.
 * @return {{kind: string, questions: Array<Object>}|null}
 */
function buildLevel(words, levelNo, seed, earlier = [], opts = {}) {
  const rules = opts.rules || DEFAULT_RULES;
  const questions = rules.questions;
  const info = levelInfo(levelNo, words.length, rules);
  if (!info) return null;
  const rand = rng(`${levelNo}|${seed}`);
  const block = words.slice(info.from, info.to);
  let targets;
  if (info.kind === "exam") {
    const pick = shuffle(block, rand);
    targets = [];
    while (targets.length < questions && pick.length) {
      targets.push(pick[targets.length % pick.length]);
    }
  } else {
    // The new words first, then review of earlier words of this HSK level
    // (the new ones again when there is nothing earlier yet).
    const review = shuffle(words.slice(0, info.from), rand);
    targets = [...block];
    let r = 0;
    while (targets.length < questions) {
      targets.push(review.length ? review[r % review.length] : block[r % block.length]);
      r++;
    }
    targets = [...targets.slice(0, block.length), ...shuffle(targets.slice(block.length), rand)];
  }
  // Wrong choices come from words the student has met: this HSK level up
  // to this level, and the levels below.
  const pool = [...earlier, ...words.slice(0, info.to)];
  const firstMeaning = info.kind === "learn" ? block.length : 0;
  return {kind: info.kind, questions: makeQuestions(targets, pool, rand, firstMeaning, opts)};
}

/**
 * The questions for [targets]: the first [firstMeaning] ask the meaning,
 * the rest a random kind; three wrong choices from [pool].
 */
function makeQuestions(targets, pool, rand, firstMeaning, opts = {}) {
  // Without "listen" the random draws stay exactly as before 2026-12-17, so
  // a level started before that deploy is still checked against the same
  // questions.
  const types = opts.listen ? [...TYPES, LISTEN] : TYPES;
  return targets.map((word, i) => {
    const type = i < firstMeaning ? "meaning" : types[Math.floor(rand() * types.length)];
    const {prompt, choice} = sides(type, word, opts.lang);
    const wrong = [];
    const taken = new Set([choice]);
    for (const w of shuffle(pool, rand)) {
      if (wrong.length === 3) break;
      if (w.s === word.s) continue;
      const other = sides(type, w, opts.lang);
      const c = other.choice;
      // A word that fits the same prompt (same pinyin or meaning; for
      // listening, the same sound) would be a second right answer.
      if (!c || taken.has(c)) continue;
      if (type === LISTEN ? w.p === word.p : other.prompt === prompt) continue;
      taken.add(c);
      wrong.push(c);
    }
    const options = shuffle([choice, ...wrong], rand);
    const q = {id: `q${i + 1}`, type, prompt, options, answer: options.indexOf(choice), word: word.s};
    // The word to speak (not shown; lightly wrapped so it is not plain text).
    if (type === LISTEN) q.say = Buffer.from(word.s, "utf8").toString("base64");
    return q;
  });
}

/**
 * A short level from the student's missed words of one HSK level ([missed]
 * = simplified words, newest first): up to 10, in a new order each time.
 * @return {{kind: string, questions: Array<Object>}|null} null when none fit
 */
function buildMistakeLevel(words, missed, seed, earlier = [], opts = {}) {
  const want = new Set(missed || []);
  const found = words.filter((w) => want.has(w.s));
  if (!found.length) return null;
  const rand = rng(`mistakes|${seed}`);
  const targets = shuffle(found, rand).slice(0, (opts.rules || DEFAULT_RULES).questions);
  return {kind: "mistakes", questions: makeQuestions(targets, [...earlier, ...words], rand, 0, opts)};
}

/** The days of [word] on the missed list; none kept (older documents) = due now. */
function missedDays(info, word) {
  const m = (info && info[word]) || {};
  return {right: Number(m.right) || 0, dueDay: String(m.dueDay || "")};
}

/**
 * The missed-words list after a level (owner 2026-12-22, the rule of My
 * mistakes, functions/mistakes.js): a word answered wrong goes to the front
 * and is due today; answered right it rests three days; right again on or
 * after that day it leaves the list. A word asked twice in one level counts
 * once, wrong when any answer was wrong. At most 100 are kept.
 * @param {Array<string>} oldList simplified words, newest wrong first
 * @param {Object} oldInfo word → {right, dueDay} (days `yyyyMMdd`, Jakarta)
 * @return {{missed: Array<string>, info: Object}}
 */
function missedAfter(oldList, oldInfo, level, result, nowMs) {
  const right = new Map();
  level.questions.forEach((q, i) => {
    if (!q.word) return;
    const ok = !!(result.review[i] && result.review[i].correct);
    right.set(q.word, ok && right.get(q.word) !== false);
  });
  const old = [...new Set((oldList || []).filter(Boolean))];
  const {items} = mistakes.applyOutcomes(
      Object.fromEntries(old.map((w) => [w, missedDays(oldInfo, w)])),
      [...right].map(([questionId, ok]) => ({questionId, right: ok})), nowMs);
  const wrong = [...right].filter(([, ok]) => !ok).map(([w]) => w);
  const missed = [...new Set([...wrong, ...old])].filter((w) => items[w]).slice(0, MAX_MISSED);
  const info = {};
  for (const w of missed) {
    const m = missedDays(items, w);
    if (m.dueDay) info[w] = m;
  }
  return {missed, info};
}

/** The missed words that are still on the word list, the longest waiting first. */
function missedInOrder(missed, info, words) {
  const known = new Set(words.map((w) => w.s));
  return (missed || []).filter((w) => known.has(w))
      .map((word) => ({word, dueDay: missedDays(info, word).dueDay}))
      .sort((a, b) => a.dueDay.localeCompare(b.dueDay));
}

/** The words of one mistakes round: at most 10, those due today first. */
function pickMissed(missed, info, words, rules = DEFAULT_RULES) {
  return missedInOrder(missed, info, words).map((m) => m.word)
      .slice(0, Math.min(mistakes.ROUND, rules.questions));
}

/**
 * How many missed words there are, how many are due today and, when none
 * is, the day (`yyyyMMdd`) the next ones come back.
 */
function missedStatus(missed, info, words, nowMs) {
  const list = missedInOrder(missed, info, words);
  const today = mistakes.dayKey(nowMs);
  const due = list.filter((m) => m.dueDay <= today).length;
  return {missed: list.length, missedDue: due,
    missedNext: due || !list.length ? "" : list[0].dueDay};
}

/** A word to read: the meaning exactly as the questions show it. */
function wordCard(word, lang) {
  return {hanzi: word.s, pinyin: word.p, meaning: meaningOf(word, lang)};
}

/** The words a learning level brings, to read before its questions; none for an exam. */
function newWords(words, levelNo, {rules = DEFAULT_RULES, lang} = {}) {
  const info = levelInfo(levelNo, words.length, rules);
  if (!info || info.kind !== "learn") return [];
  return words.slice(info.from, info.to).map((w) => wordCard(w, lang));
}

/**
 * The words of the learning levels up to [unlocked], level by level (exams
 * bring no words). Nothing of a level that is not open yet.
 */
function levelWords(words, unlocked, {rules = DEFAULT_RULES, lang} = {}) {
  const last = Math.min(unlocked, totalLevels(words.length, rules));
  const out = [];
  for (let n = 1; n <= last; n++) {
    const list = newWords(words, n, {rules, lang});
    if (list.length) out.push({levelNo: n, words: list});
  }
  return out;
}

/** Whether the student has passed this level before (the words may be skipped). */
function passedBefore(progress, hsk, levelNo, rules = DEFAULT_RULES) {
  const best = ((progress && progress[`hsk${hsk}`]) || {}).best || {};
  return Number(levelNo) < unlockedOf(progress, hsk) ||
    (Number(best[String(levelNo)]) || 0) >= passScore(rules);
}

/** The questions as the student may see them: no answers, no target word. */
function publicQuestions(level) {
  return level.questions.map(({id, type, prompt, options, say}) =>
    (say ? {id, type, prompt, options, say} : {id, type, prompt, options}));
}

/**
 * Checks the answers (`{q1: 2, …}`, a choice index per question).
 * @return {{correct: number, total: number, score: number, passed: boolean,
 *   review: Array<Object>}}
 */
function checkLevel(level, answers = {}, rules = DEFAULT_RULES) {
  const review = level.questions.map((q) => {
    const raw = answers[q.id];
    const given = Number.isInteger(raw) ? raw : null;
    return {id: q.id, given, answer: q.answer, correct: given === q.answer};
  });
  const correct = review.filter((r) => r.correct).length;
  const total = level.questions.length;
  // 7 of 10; a shorter mistakes level needs the same share.
  return {correct, total, score: Math.round((correct / Math.max(1, total)) * 100),
    passed: correct >= passNeeded(total, rules), review};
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
function playRefusal({hsk, levelNo, studentLevel, progress, wordCount, rules = DEFAULT_RULES}) {
  const h = Number(hsk);
  if (!(h >= 1 && h <= 6)) return "bad-hsk";
  const own = hskOf(studentLevel);
  if (h > Math.max(1, own)) return "hsk-locked";
  if (!levelInfo(levelNo, wordCount, rules)) return "bad-level";
  if (Number(levelNo) > unlockedOf(progress, h)) return "level-locked";
  return "";
}

/**
 * The path after a finished level: a pass opens the next level; the best
 * score per level is kept (exams too).
 * @return {Object} the new `hsk<n>` entry
 */
function progressAfter(progress, hsk, levelNo, wordCount, result, rules = DEFAULT_RULES) {
  const key = `hsk${hsk}`;
  const old = (progress && progress[key]) || {};
  const best = {...(old.best || {})};
  const n = String(levelNo);
  best[n] = Math.max(Number(best[n]) || 0, result.score);
  let unlocked = unlockedOf(progress, hsk);
  const total = totalLevels(wordCount, rules);
  if (result.passed) unlocked = Math.max(unlocked, Math.min(Number(levelNo) + 1, total));
  const pass = passScore(rules);
  const passed = Object.values(best).filter((s) => s >= pass).length;
  // The rules travel with the path, for the progress report (2026-12-21).
  return {unlocked, best, passed, total, examEvery: rules.examEvery, passScore: pass};
}

/** Words per HSK level in the built-in lists (quiz_words/hsk<n>.json). */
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

const MAX_WORDS = 3000;
const CJK = /[\u3400-\u9fff\uf900-\ufaff]/;

function senses(raw, maxLen) {
  const list = Array.isArray(raw) ? raw : String(raw || "").split(";");
  return list.map((x) => String(x || "").trim()).filter(Boolean)
      .slice(0, 6).map((x) => x.slice(0, maxLen));
}

/** Pinyin as a key: lower case, no spaces ("Bú kèqi" -> "búkèqi"). */
function pinyinKey(p) {
  return String(p || "").normalize("NFC").toLowerCase().replace(/[^\p{L}]/gu, "");
}

/**
 * English for a word from the built-in lists ([index]: simplified word ->
 * built-in entries): the entry with the same pinyin, else the only one.
 */
function englishFor(word, index) {
  const found = (index && index.get(word.s)) || [];
  const same = found.find((w) => pinyinKey(w.p) === pinyinKey(word.p));
  const pick = same || (found.length === 1 ? found[0] : null);
  return pick && Array.isArray(pick.m) ? [...pick.m] : [];
}

/**
 * A word list sent by the editor, made safe (owner 2026-12-21). Each word
 * needs Chinese characters and pinyin; meanings are lists (a string is split
 * at ";"). A word sent without English ("m" missing) takes the built-in
 * English of the same word ([index], see [englishFor]).
 * @return {{words: Array<Object>, errors: Array<string>}}
 */
function cleanWords(raw, index) {
  const errors = [];
  if (!Array.isArray(raw) || !raw.length) return {words: [], errors: ["The list is empty."]};
  if (raw.length > MAX_WORDS) return {words: [], errors: [`At most ${MAX_WORDS} words.`]};
  const words = raw.map((w, n) => {
    const s = String((w && w.s) || "").trim();
    const p = String((w && w.p) || "").trim().replace(/\s+/g, " ");
    if (!s || s.length > 16 || !CJK.test(s)) errors.push(`${n + 1}: Chinese word`);
    if (!p || p.length > 60) errors.push(`${n + 1}: pinyin`);
    const i = senses(w && w.i, 80);
    const hasEnglish = w && w.m !== undefined && w.m !== null;
    const word = {s, p, i, m: hasEnglish ? senses(w.m, 120) : []};
    if (!hasEnglish) word.m = englishFor(word, index);
    if (!word.i.length && !word.m.length) errors.push(`${n + 1}: meaning`);
    return word;
  });
  return {words: errors.length ? [] : words, errors};
}

module.exports = {
  loadWords, earlierWords,
  NEW_PER_LEVEL, QUESTIONS, PASS, BLOCK, DEFAULT_RULES,
  normalizeRules, passNeeded, passScore, cleanWords, englishFor,
  rng, learnLevels, totalLevels, levelInfo, shortMeaning, meaningOf, shortSenses, buildLevel,
  buildMistakeLevel, missedAfter, pickMissed, missedStatus, newWords, levelWords, passedBefore,
  publicQuestions, checkLevel, hskOf, unlockedOf, playRefusal, progressAfter,
};
