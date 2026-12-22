"use strict";
// Run with: node functions/test_mistakes.js
const assert = require("node:assert/strict");
const m = require("./mistakes");
const play = require("./exercise_play");

const DAY = 24 * 60 * 60 * 1000;
// 23:30 in Jakarta on 22 December 2026 (16:30 UTC).
const NOW = Date.parse("2026-12-22T16:30:00Z");
assert.equal(m.dayKey(NOW), "20261222");
assert.equal(m.dayKey(NOW + 60 * 60 * 1000), "20261223", "days are Jakarta days");

const wrong = (questionId) => ({questionId, exerciseId: "e1", right: false});
const right = (questionId) => ({questionId, exerciseId: "e1", right: true});

// Wrong: on the list, due today.
let r = m.applyOutcomes(undefined, [wrong("q1"), right("q2")], NOW);
assert.deepEqual(r.items, {q1: {exerciseId: "e1", addedAtMs: NOW, right: 0,
  lastRightDay: "", dueDay: "20261222"}});
assert.equal(r.changed, true);
// Right once: rests three days.
r = m.applyOutcomes(r.items, [right("q1")], NOW);
assert.deepEqual(r.items.q1, {exerciseId: "e1", addedAtMs: NOW, right: 1,
  lastRightDay: "20261222", dueDay: "20261225"});
// Right again on the same day or before it is due: no change.
assert.equal(m.applyOutcomes(r.items, [right("q1")], NOW).changed, false);
assert.equal(m.applyOutcomes(r.items, [right("q1")], NOW + 2 * DAY).changed, false);
// Wrong again: from the start.
const back = m.applyOutcomes(r.items, [wrong("q1")], NOW + 2 * DAY).items.q1;
assert.deepEqual([back.right, back.lastRightDay, back.dueDay], [0, "", "20261224"]);
// Right on the due day: gone.
assert.deepEqual(m.applyOutcomes(r.items, [right("q1")], NOW + 3 * DAY).items, {});
// Nothing wrong, nothing on the list: nothing to write.
assert.deepEqual(m.applyOutcomes({}, [right("q9")], NOW), {items: {}, changed: false});

// A teacher accepted the answer: off the list, unless wrong again later.
const listed = {q1: {addedAtMs: NOW, right: 0}, q2: {addedAtMs: NOW, right: 0}};
assert.deepEqual(m.withoutAccepted(listed, "q1", NOW - 500), {q2: listed.q2});
assert.equal(m.withoutAccepted(listed, "q1", NOW - DAY), null, "wrong again after that attempt");
assert.equal(m.withoutAccepted(listed, "q3", NOW), null);
assert.equal(m.withoutAccepted(undefined, "q1", NOW), null);

// At most 300; the oldest go.
const many = {};
for (let i = 0; i < 300; i++) many[`o${i}`] = {addedAtMs: i, right: 0, dueDay: "20261201"};
const full = m.applyOutcomes(many, [wrong("n1"), wrong("n2")], NOW).items;
assert.equal(Object.keys(full).length, m.MAX_ITEMS);
assert.ok(!full.o0 && !full.o1 && full.o2 && full.n1 && full.n2);

// Due: the longest waiting first.
assert.deepEqual(m.dueIds({
  a: {dueDay: "20261222", addedAtMs: 2}, b: {dueDay: "20261220", addedAtMs: 9},
  c: {dueDay: "20261223", addedAtMs: 1}, d: {dueDay: "20261222", addedAtMs: 1},
}, NOW), ["b", "d", "a"]);

// Only questions with a key that the machine checks.
const items = [
  {id: "c", type: "multiple_choice", question: {options: ["A", "B"], correctIndex: 1}},
  {id: "k", type: "multiple_choice", keyMissing: true, question: {options: ["A", "B"]}},
  {id: "e", type: "essay", question: {}},
  {id: "p", type: "picture_sentence", question: {keyword: "跑"}},
  {id: "h", type: "type_hanzi", question: {options: ["我很喜欢喝茶"]}},
];
const scored = play.scoreAttempt(items, {h: {text: "我很喜欢和茶"}, e: {text: "x"}}, {skipNoKey: true});
assert.deepEqual(m.outcomesOf(items, scored.review, () => "e1"), [wrong("c"), wrong("h")],
    "half right is not right yet");

// Stories: the same rule as the app (story_pages.dart).
const passage = "小明每天早上七点起床，八点去学校上课，下午五点回家。";
const q = (id, prompt) => ({id, question: {prompt}});
const sheet = [
  q("1", "他很高兴。"),
  q("2", `${passage}\n\n小明几点起床？`),
  q("3", `${passage}\n\n小明几点回家？`),
  q("4", `${passage}\n\n第4题`),
  q("5", "短\n\n甲"), q("6", "短\n\n乙"),
  q("7", `${passage}\n\n后来呢？`),
];
const ids = (list) => list.map((it) => it.id);
assert.deepEqual(ids(m.storyOf(sheet, "3")), ["2", "3", "4"]);
assert.deepEqual(ids(m.storyOf(sheet, "1")), ["1"]);
assert.deepEqual(ids(m.storyOf(sheet, "5")), ["5"], "a short shared opening is no story");
assert.deepEqual(ids(m.storyOf(sheet, "7")), ["7"], "only questions in a row");
assert.deepEqual(m.storyOf(sheet, "x"), []);
assert.equal(m.mayHaveStory(sheet[1]), true);
assert.equal(m.mayHaveStory(sheet[4]), false);

console.log("mistakes: all checks passed");
