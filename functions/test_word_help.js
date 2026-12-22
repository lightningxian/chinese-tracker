"use strict";
// Run with: node functions/test_word_help.js
const assert = require("node:assert/strict");
const wh = require("./word_help");
const quiz = require("./quiz");

const w = (s, p, i, m) => ({s, p, i: [i], m: [m]});
const index = wh.buildIndex({
  1: [w("的", "de", "(partikel)", "(particle)"), w("学生", "xuésheng", "Murid", "student")],
  2: [w("孩子", "háizi", "Anak", "child"), w("送", "sòng", "Mengantar", "to deliver")],
  4: [w("及时", "jíshí", "Tepat waktu", "in time"), w("学", "xué", "x", "x")],
});
const item = {question: {prompt: "他及时把孩子送到。学生", options: ["及时", "送的"], segments: ["孩子"]}};
assert.deepEqual(wh.wordsOf(index, item, 2), [
  {h: "及时", p: "jíshí", id: "Tepat waktu", en: "in time"},
  {h: "孩子", p: "háizi", id: "Anak", en: "child"},
  {h: "送", p: "sòng", id: "Mengantar", en: "to deliver"},
], "each word once; 学生 is matched whole (HSK 1), so 学 (HSK 4) is not cut out of it");
assert.deepEqual(wh.wordsOf(index, item, 4).map((x) => x.h), ["及时"]);
assert.equal(wh.wordsOf(index, item, 0).length, 5, "no level: every level");
assert.deepEqual(wh.wordsOf(index, {}, 0), []);
assert.deepEqual(wh.wordsOf(index, {question: {options: [null, "送"]}}, 0).map((x) => x.h), ["送"]);

// The real lists: a sentence is cut into its words, at most 12 a question.
const real = wh.buildIndex(quiz.loadWords());
assert.deepEqual(wh.wordsOf(real, {question: {prompt: "他及时把孩子送到了医院。"}}, 4).map((x) => x.h), ["及时"]);
const long = {question: {prompt: quiz.loadWords()[3].slice(0, 40).map((x) => x.s).join("，")}};
const got = wh.wordsOf(real, long, 3);
assert.equal(got.length, wh.MAX_PER_QUESTION);
for (const x of got) assert.ok(x.h && x.p && (x.id || x.en), JSON.stringify(x));

console.log("word_help: all checks passed");
