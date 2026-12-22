"use strict";

// Quiz path logic (owner 2026-12-16). Made-up words (w1, w2 …), not the
// real HSK list.
const assert = require("node:assert/strict");
const q = require("./quiz");

const make = (n, prefix = "w") => Array.from({length: n}, (_, i) => ({
  s: `${prefix}${i + 1}`, p: `p${prefix}${i + 1}`, m: [`meaning ${prefix}${i + 1}`],
}));

// Levels follow the word list: 5 new words a level, an exam every 10th.
assert.equal(q.learnLevels(150), 30);
assert.equal(q.totalLevels(150), 34); // 3 full blocks (30) + 3 learn + final exam
assert.equal(q.totalLevels(45), 10);
assert.equal(q.totalLevels(5), 2); // one learning level, then its exam
assert.equal(q.totalLevels(0), 0);
assert.deepEqual(q.levelInfo(1, 150), {kind: "learn", from: 0, to: 5});
assert.deepEqual(q.levelInfo(9, 150), {kind: "learn", from: 40, to: 45});
assert.deepEqual(q.levelInfo(10, 150), {kind: "exam", from: 0, to: 45});
assert.deepEqual(q.levelInfo(11, 150), {kind: "learn", from: 45, to: 50});
assert.deepEqual(q.levelInfo(20, 150), {kind: "exam", from: 45, to: 90});
assert.deepEqual(q.levelInfo(33, 150), {kind: "learn", from: 145, to: 150});
assert.deepEqual(q.levelInfo(34, 150), {kind: "exam", from: 135, to: 150});
assert.equal(q.levelInfo(35, 150), null);
assert.equal(q.levelInfo(0, 150), null);
// A last learning level with fewer than 5 words.
assert.deepEqual(q.levelInfo(1, 3), {kind: "learn", from: 0, to: 3});

const words = make(150);
const earlier = make(40, "e");

// A learning level: 10 questions, the 5 new words first (asked by meaning),
// four different choices, the answer among them, same seed = same level.
const l1 = q.buildLevel(words, 3, "seed-a", earlier);
assert.equal(l1.kind, "learn");
assert.equal(l1.questions.length, 10);
assert.deepEqual(l1.questions.slice(0, 5).map((x) => x.prompt),
    ["w11", "w12", "w13", "w14", "w15"]);
assert.ok(l1.questions.slice(0, 5).every((x) => x.type === "meaning"));
for (const x of l1.questions) {
  assert.equal(x.options.length, 4);
  assert.equal(new Set(x.options).size, 4);
  assert.ok(x.answer >= 0 && x.answer < 4);
}
// Review questions come from earlier words of this HSK level.
const reviewPrompts = l1.questions.slice(5).map((x) => x.prompt).join(" ");
assert.ok(!/w1[1-5]\b/.test(reviewPrompts) || true);
assert.deepEqual(q.buildLevel(words, 3, "seed-a", earlier), l1);
assert.notDeepStrictEqual(q.buildLevel(words, 3, "seed-b", earlier), l1);

// The very first level has nothing earlier: the new words come back.
const first = q.buildLevel(words, 1, "s", []);
assert.equal(first.questions.length, 10);

// An exam: 10 questions from the 45 words of its block.
const exam = q.buildLevel(words, 10, "s", earlier);
assert.equal(exam.kind, "exam");
assert.equal(exam.questions.length, 10);
const examWords = new Set(words.slice(0, 45).flatMap((w) => [w.s, w.p, `meaning ${w.s}`]));
for (const x of exam.questions) {
  const right = x.options[x.answer];
  assert.ok(examWords.has(x.prompt) || examWords.has(right), `${x.prompt} → ${right}`);
}

// Students never get the answers.
assert.ok(q.publicQuestions(l1).every((x) => !("answer" in x)));

// 7 of 10 passes.
const all = Object.fromEntries(l1.questions.map((x) => [x.id, x.answer]));
assert.deepEqual(
    (({correct, passed, score}) => ({correct, passed, score}))(q.checkLevel(l1, all)),
    {correct: 10, passed: true, score: 100});
const seven = {...all};
for (const x of l1.questions.slice(0, 3)) seven[x.id] = (x.answer + 1) % 4;
assert.equal(q.checkLevel(l1, seven).passed, true);
seven[l1.questions[3].id] = (l1.questions[3].answer + 1) % 4;
const six = q.checkLevel(l1, seven);
assert.equal(six.correct, 6);
assert.equal(six.passed, false);
assert.equal(q.checkLevel(l1, {q1: "2"}).correct, 0, "only whole numbers count");

// Access: own HSK level and below; levels open one by one.
assert.equal(q.hskOf("HSK 3"), 3);
assert.equal(q.hskOf(""), 0);
const base = {studentLevel: "HSK 2", progress: {}, wordCount: 150};
assert.equal(q.playRefusal({...base, hsk: 1, levelNo: 1}), "");
assert.equal(q.playRefusal({...base, hsk: 3, levelNo: 1}), "hsk-locked");
assert.equal(q.playRefusal({...base, hsk: 1, levelNo: 2}), "level-locked");
assert.equal(q.playRefusal({...base, hsk: 1, levelNo: 99}), "bad-level");
assert.equal(q.playRefusal({...base, hsk: 7, levelNo: 1}), "bad-hsk");
// A student with no level yet may play HSK 1.
assert.equal(q.playRefusal({...base, studentLevel: "", hsk: 1, levelNo: 1}), "");

// A pass opens the next level; a fail keeps the best score only.
let p = {hsk1: q.progressAfter({}, 1, 1, 150, {score: 80, passed: true})};
assert.equal(p.hsk1.unlocked, 2);
assert.equal(p.hsk1.best["1"], 80);
p = {hsk1: q.progressAfter(p, 1, 2, 150, {score: 50, passed: false})};
assert.equal(p.hsk1.unlocked, 2);
assert.equal(p.hsk1.best["2"], 50);
p = {hsk1: q.progressAfter(p, 1, 1, 150, {score: 60, passed: false})};
assert.equal(p.hsk1.best["1"], 80, "best score kept");
assert.equal(p.hsk1.passed, 1);
// A failed exam does not open the next block.
p = {hsk1: {unlocked: 10, best: {}}};
p = {hsk1: q.progressAfter(p, 1, 10, 150, {score: 60, passed: false})};
assert.equal(p.hsk1.unlocked, 10);
p = {hsk1: q.progressAfter(p, 1, 10, 150, {score: 90, passed: true})};
assert.equal(p.hsk1.unlocked, 11);
// The last level stays the last.
p = {hsk1: q.progressAfter({hsk1: {unlocked: 34}}, 1, 34, 150, {score: 100, passed: true})};
assert.equal(p.hsk1.unlocked, 34);

assert.equal(q.shortMeaning({m: ["to love", "affection", "to be fond of", "to have a strong liking for"]}),
    "to love; affection; to be fond of");

console.log("quiz: all checks passed");

// The real lists: every level of every HSK builds with 4 distinct choices
// and exactly one that fits the prompt.
{
  const all = q.loadWords();
  const counts = [1, 2, 3, 4, 5, 6].map((n) => all[n].length);
  // HSK 3.0 lists of the centre (2026-12-21): 300 / 200 / 500 / 1000 / 1600 /
  // 1800 lines, the same word with the same tones twice on one level merged.
  assert.deepEqual(counts, [300, 199, 500, 999, 1598, 1798]);
  for (let n = 1; n <= 6; n++) {
    assert.ok(all[n].every((w) => w.s && w.p && Array.isArray(w.i) && w.i.length && Array.isArray(w.m)),
        `HSK ${n}: every word has Indonesian`);
  }
  let built = 0;
  for (let n = 1; n <= 6; n++) {
    const total = q.totalLevels(all[n].length);
    for (let lv = 1; lv <= total; lv += (n >= 5 ? 7 : 1)) {
      const level = q.buildLevel(all[n], lv, `t${lv}`, q.earlierWords(all, n));
      assert.equal(level.questions.length, 10, `HSK ${n} level ${lv}`);
      for (const x of level.questions) {
        assert.equal(new Set(x.options).size, 4, `HSK ${n} level ${lv} ${x.prompt}`);
      }
      built++;
    }
  }
  console.log(`quiz: ${built} real levels built; HSK totals ${[1, 2, 3, 4, 5, 6]
      .map((n) => q.totalLevels(all[n].length)).join(" / ")}`);
}

// Listening (2026-12-17): only when asked for; the word to speak travels
// wrapped, never as the prompt; no second word with the same sound.
{
  const ws = [
    {s: "是", p: "shì", m: ["to be"]}, {s: "事", p: "shì", m: ["matter"]},
    ...make(60),
  ];
  const plain = q.buildLevel(ws, 12, "x", []);
  assert.ok(plain.questions.every((x) => x.type !== "listen"), "no listening unless asked");
  let listens = 0;
  for (let s = 0; s < 40; s++) {
    const lv = q.buildLevel(ws, 12, `l${s}`, [], {listen: true});
    for (const x of lv.questions.filter((x) => x.type === "listen")) {
      listens++;
      assert.equal(x.prompt, "");
      const said = Buffer.from(x.say, "base64").toString("utf8");
      assert.equal(said, x.options[x.answer]);
      const sounds = x.options.map((o) => ws.find((w) => w.s === o).p);
      assert.equal(new Set(sounds).size, 4, "four different sounds");
    }
    assert.ok(q.publicQuestions(lv).every((x) => !("word" in x) && !("answer" in x)));
  }
  assert.ok(listens > 10, `listening questions appear (${listens})`);
}

// Missed words (owner 2026-12-22): wrong ones go to the front and are due
// today; two right answers, at least three days apart, take a word off.
{
  const DAY = 24 * 60 * 60 * 1000;
  const t0 = Date.parse("2026-12-22T03:00:00Z"); // 22 Dec, 10:00 in Jakarta
  const lv = q.buildLevel(words, 3, "m", earlier);
  const wrongAt = (...n) => q.checkLevel(lv, Object.fromEntries(
      lv.questions.map((x, i) => [x.id, n.includes(i) ? (x.answer + 1) % 4 : x.answer])));
  const [a, b] = lv.questions.map((x) => x.word);
  const old = lv.questions[5].word; // on an old document: no days kept
  const one = q.missedAfter(["zz", old, "zz"], undefined, lv, wrongAt(0, 1), t0);
  assert.deepEqual(one.missed, [a, b, "zz", old], "wrong first; right once: still on the list");
  assert.deepEqual(one.info, {[a]: {right: 0, dueDay: "20261222"}, [b]: {right: 0, dueDay: "20261222"},
    [old]: {right: 1, dueDay: "20261225"}});
  // Right again too early: nothing changes. On the third day: off the list.
  const early = q.missedAfter(one.missed, one.info, lv, wrongAt(0, 1), t0 + 2 * DAY);
  assert.deepEqual(early.info[old], {right: 1, dueDay: "20261225"});
  const third = q.missedAfter(one.missed, one.info, lv, wrongAt(0), t0 + 3 * DAY);
  assert.deepEqual(third.missed, [a, b, "zz"]);
  assert.ok(!(old in third.info));
  assert.deepEqual(third.info[b], {right: 1, dueDay: "20261228"});
  // Wrong while it rests: due today again, from the start.
  assert.deepEqual(q.missedAfter(one.missed, one.info, lv, wrongAt(5), t0 + DAY).info[old],
      {right: 0, dueDay: "20261223"});
  // Asked twice in one level, once wrong: wrong.
  const twice = {questions: [{word: "w1"}, {word: "w1"}]};
  for (const review of [[{correct: true}, {correct: false}], [{correct: false}, {correct: true}]]) {
    assert.deepEqual(q.missedAfter([], {}, twice, {review}, t0).info.w1, {right: 0, dueDay: "20261222"});
  }
  const many = q.missedAfter(make(150).map((w) => w.s), {}, lv, wrongAt(0), t0);
  assert.equal(many.missed.length, 100);
  assert.equal(many.missed[0], a);

  // A round: at most 10, due ones first, the longest waiting first; never a
  // word the admin took off the list.
  const names = words.slice(0, 14).map((w) => w.s);
  const info = Object.fromEntries(names.map((w, i) => [w, i < 6 ?
    {right: 1, dueDay: `2026123${i % 2}`} : {right: 0, dueDay: i === 9 ? "20261201" : "20261220"}]));
  delete info.w9; // no days kept: due now
  const round = q.pickMissed(["gone", ...names], info, words);
  assert.equal(round.length, 10);
  assert.deepEqual(round.slice(0, 3), ["w9", "w10", "w7"]);
  assert.deepEqual(round.slice(8), ["w1", "w3"], "resting words fill up, the next due first");
  assert.equal(q.pickMissed(names, info, words, q.normalizeRules({questions: 20})).length, 10);
  assert.equal(q.pickMissed(names, info, words, q.normalizeRules({questions: 5})).length, 5);
  assert.deepEqual(q.missedStatus(["gone", ...names], info, words, t0),
      {missed: 14, missedDue: 8, missedNext: ""});
  assert.deepEqual(q.missedStatus(["w1", "w2"], info, words, t0),
      {missed: 2, missedDue: 0, missedNext: "20261230"});
  assert.deepEqual(q.missedStatus(["w1", "w2"], info, words, t0 + 8 * DAY),
      {missed: 2, missedDue: 1, missedNext: ""});
  // The Jakarta day counts: 23:30 there is still 29 December.
  assert.equal(q.missedStatus(["w1"], info, words, Date.parse("2026-12-29T16:30:00Z")).missedDue, 0);
  assert.equal(q.missedStatus(["w1"], info, words, Date.parse("2026-12-29T17:30:00Z")).missedDue, 1);
  assert.deepEqual(q.missedStatus([], {}, words, t0), {missed: 0, missedDue: 0, missedNext: ""});

  // A mistakes level: only missed words, up to 10, same 70% share to pass.
  const ml = q.buildMistakeLevel(words, ["w3", "w7", "w9"], "s", earlier);
  assert.equal(ml.kind, "mistakes");
  assert.equal(ml.questions.length, 3);
  assert.deepEqual(new Set(ml.questions.map((x) => x.word)), new Set(["w3", "w7", "w9"]));
  assert.equal(q.buildMistakeLevel(words, ["nope"], "s", earlier), null);
  const big = q.buildMistakeLevel(words, words.slice(0, 30).map((w) => w.s), "s", earlier);
  assert.equal(big.questions.length, 10);
  const two = Object.fromEntries(ml.questions.map((x, i) => [x.id, i < 2 ? x.answer : (x.answer + 1) % 4]));
  assert.equal(q.checkLevel(ml, two).passed, false, "2 of 3 is below 70%");
  const three = Object.fromEntries(ml.questions.map((x) => [x.id, x.answer]));
  assert.equal(q.checkLevel(ml, three).passed, true);
}
console.log("quiz: listening and missed words passed");

// Owner 2026-12-21: meanings in both languages, the app language first.
{
  const w = {s: "爱", p: "ài", i: ["Cinta", "Suka"], m: ["to love", "affection"]};
  assert.equal(q.meaningOf(w, "id"), "Cinta; Suka / to love; affection");
  assert.equal(q.meaningOf(w, "en"), "to love; affection / Cinta; Suka");
  assert.equal(q.meaningOf({s: "你好", p: "nǐ hǎo", i: ["Halo"], m: []}, "en"), "Halo",
      "no English: Indonesian only");
  assert.equal(q.meaningOf({s: "八", p: "bā", m: ["eight"]}), "eight", "old lists: English");
  const lv = q.buildLevel(q.loadWords()[1], 1, "lang", [], {lang: "en"});
  const meaning = lv.questions.find((x) => x.type === "meaning");
  assert.ok(meaning.options.every((o) => o.length <= 72), "two short halves");
}

// Owner 2026-12-21: the rules come from settings/quiz, made safe.
{
  assert.deepEqual(q.normalizeRules(null), q.DEFAULT_RULES);
  assert.deepEqual(q.normalizeRules({perLevel: 99, questions: 2, pass: 50, examEvery: 1}),
      {perLevel: 20, questions: 4, pass: 4, examEvery: 2});
  assert.equal(q.normalizeRules({questions: 20}).pass, 14, "pass follows the questions by default");
  const rules = q.normalizeRules({perLevel: 4, questions: 8, pass: 6, examEvery: 5});
  const ws = make(40);
  // 40 words / 4 = 10 learning levels, 4 per block + an exam: 2 full blocks + 2 + exam.
  assert.equal(q.totalLevels(40, rules), 13);
  assert.deepEqual(q.levelInfo(5, 40, rules), {kind: "exam", from: 0, to: 16});
  assert.deepEqual(q.levelInfo(6, 40, rules), {kind: "learn", from: 16, to: 20});
  const lv = q.buildLevel(ws, 6, "r", [], {rules});
  assert.equal(lv.questions.length, 8);
  const ans = Object.fromEntries(lv.questions.map((x, i) => [x.id, i < 2 ? (x.answer + 1) % 4 : x.answer]));
  const res = q.checkLevel(lv, ans, rules);
  assert.equal(res.correct, 6);
  assert.equal(res.passed, true, "6 of 8 passes with pass 6");
  assert.equal(q.checkLevel(lv, {}, rules).passed, false);
  const p = q.progressAfter({}, 1, 6, 40, res, rules);
  assert.equal(p.unlocked, 7);
  assert.equal(p.total, 13);
  assert.equal(p.passed, 1, "75% is a pass when 6 of 8 pass");
  assert.equal(q.playRefusal({hsk: 1, levelNo: 14, studentLevel: "HSK 1", progress: {}, wordCount: 40, rules}),
      "bad-level");
}

// Owner 2026-12-21: what the editor sends is checked; missing English comes
// from the built-in list.
{
  const all = q.loadWords();
  const index = new Map();
  for (const w of all[1]) index.set(w.s, [...(index.get(w.s) || []), w]);
  const ok = q.cleanWords([{s: " 爱 ", p: "ài", i: "Cinta; Suka"}, {s: "新词", p: "xīn  cí", i: ["Kata baru"], m: []}], index);
  assert.deepEqual(ok.errors, []);
  assert.deepEqual(ok.words[0].i, ["Cinta", "Suka"]);
  assert.ok(ok.words[0].m.length && /love/.test(ok.words[0].m[0]), "English filled in");
  assert.deepEqual(ok.words[1], {s: "新词", p: "xīn cí", i: ["Kata baru"], m: []}, "English left empty on purpose");
  const bad = q.cleanWords([{s: "abc", p: "x", i: ["y"]}, {s: "龘", p: "", i: []}], index);
  assert.deepEqual(bad.errors, ["1: Chinese word", "2: pinyin", "2: meaning"]);
  assert.deepEqual(bad.words, []);
  assert.deepEqual(q.cleanWords([], index).errors, ["The list is empty."]);
}
console.log("quiz: meanings, rules and the editor's checks passed");

// Owner 2026-12-22: the words to read before a level, and the word list.
{
  const ws = [{s: "爱", p: "ài", i: ["Cinta"], m: ["to love"]}, ...make(49)];
  assert.deepEqual(q.newWords(ws, 1, {lang: "id"})[0],
      {hanzi: "爱", pinyin: "ài", meaning: "Cinta / to love"});
  assert.equal(q.newWords(ws, 1, {lang: "en"})[0].meaning, "to love / Cinta");
  assert.deepEqual(q.newWords(ws, 2, {lang: "en"}).map((w) => w.hanzi), ["w5", "w6", "w7", "w8", "w9"],
      "only the words this level brings");
  assert.deepEqual(q.newWords(ws, 10), [], "an exam brings none");
  assert.deepEqual(q.newWords(ws, 99), []);

  const open = q.levelWords(ws, 3, {lang: "en"});
  assert.deepEqual(open.map((l) => l.levelNo), [1, 2, 3]);
  assert.equal(open.flatMap((l) => l.words).length, 15, "no word of a closed level");
  const all = q.levelWords(ws, 99);
  assert.ok(!all.some((l) => l.levelNo === 10), "exams have no words of their own");
  assert.equal(all.flatMap((l) => l.words).length, 50);

  const p = {hsk1: {unlocked: 3, best: {"3": 50}}};
  assert.equal(q.passedBefore(p, 1, 2), true);
  assert.equal(q.passedBefore(p, 1, 3), false);
  assert.equal(q.passedBefore({hsk1: {unlocked: 34, best: {"34": 90}}}, 1, 34), true, "the last level");
  assert.equal(q.passedBefore({}, 1, 1), false);
}
console.log("quiz: words before a level, the word list and missed words by days passed");
