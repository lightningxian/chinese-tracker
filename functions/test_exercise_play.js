"use strict";
// Run with: node functions/test_exercise_play.js
const assert = require("assert");
const play = require("./exercise_play");

const mc = {id: "q1", type: "multiple_choice", sheetCode: "310001-RDG", sheetIndex: 1,
  question: {prompt: "我（ ）喜欢喝茶。", options: ["很", "是", "的"], correctIndex: 0,
    explanation: "很 + verb of feeling, no 是."}};
const mc0 = {id: "q0", type: "multiple_choice", tags: ["310001-RDG"], sheetIndex: 0,
  question: {prompt: "p0", options: ["A", "B"], correctIndex: 1}};
const compose = {id: "c1", type: "compose_sentences", sheetCode: "300001-KLM", sheetIndex: 0,
  question: {prompt: "", segments: ["经理的", "办公室在", "二楼"]}};
const hanzi = {id: "h1", type: "type_hanzi",
  question: {prompt: "我（ ）到了。", keyword: "gāng", options: ["刚"]}};
const picture = {id: "p1", type: "picture_sentence",
  question: {prompt: "", keyword: "跑步", imageUrl: "x"}};
const single = {id: "s1", type: "multiple_choice",
  question: {prompt: "single", options: ["x", "y"], correctIndex: 1}};

// Order: sheets as named, sheet order inside (tag fallback counts), then ids.
const ordered = play.orderPackageItems(
    [single, mc, compose, mc0], ["300001-KLM", "310001-RDG"], ["s1"]);
assert.deepStrictEqual(ordered.map((i) => i.id), ["c1", "q0", "q1", "s1"]);

// Stripped questions carry no key.
const sc = play.stripQuestion(compose);
assert.ok(!("correctIndex" in sc));
assert.deepStrictEqual([...sc.segments].sort(), ["二楼", "办公室在", "经理的"]);
assert.notDeepStrictEqual(sc.segments, compose.question.segments, "shuffled");
assert.deepStrictEqual(play.stripQuestion(compose).segments, sc.segments, "stable");
const sh = play.stripQuestion(hanzi);
assert.ok(!("options" in sh) && sh.keyword === "gāng");
const sm = play.stripQuestion(mc);
assert.deepStrictEqual(sm.options, ["很", "是", "的"]);
assert.ok(!("correctIndex" in sm));
assert.ok(!("explanation" in sm), "explanation stays until the review");

// Checking.
assert.strictEqual(play.checkAnswer(mc, {index: 0}).correct, true);
assert.strictEqual(play.checkAnswer(mc, {index: 2}).correct, false);
assert.deepStrictEqual(play.checkAnswer(mc, {}).correctAnswer, {index: 0});
assert.strictEqual(play.checkAnswer(compose, {order: ["经理的", "办公室在", "二楼"]}).correct, true);
assert.strictEqual(play.checkAnswer(compose, {order: ["办公室在", "经理的", "二楼"]}).correct, false);
assert.strictEqual(play.checkAnswer(hanzi, {text: " 刚 "}).correct, true);
assert.strictEqual(play.checkAnswer(hanzi, {text: "钢"}).correct, false);
// Build 2A: free writing is never scored by the machine; anything written
// waits for the teacher, nothing written is zero.
const written = play.checkAnswer(picture, {text: "我每天跑步。"});
assert.strictEqual(written.credit, 0);
assert.strictEqual(written.review, true);
assert.strictEqual(play.checkAnswer(picture, {text: "  "}).review, false);
// A wrong homophone in typed hanzi is half and flagged (PN-03 shape).
const near = {id: "h2", type: "type_hanzi", question: {prompt: "", options: ["我很喜欢喝茶"]}};
assert.deepStrictEqual(
    [play.checkAnswer(near, {text: "我很喜欢和茶"}).credit,
      play.checkAnswer(near, {text: "我很喜欢和茶"}).review], [0.5, true]);
// Typed pinyin (T1): keys stay on the server.
const py = {id: "y1", type: "type_pinyin", question: {prompt: "你好", options: ["nǐ hǎo"]}};
assert.ok(!("options" in play.stripQuestion(py)));
assert.strictEqual(play.checkAnswer(py, {text: "ni3 hao3"}).credit, 1);
assert.strictEqual(play.checkAnswer(py, {text: "ni hao"}).credit, 0.5);
// Essay (T5): 10 points, the words to use and the source text travel, no key.
const essay = {id: "e1", type: "essay", question: {prompt: "写一写", keywords: ["周末", "公园"],
  sourceText: "原文", sourceSeconds: 600}};
assert.strictEqual(play.pointsOf(essay), 10);
assert.deepStrictEqual(play.stripQuestion(essay).keywords, ["周末", "公园"]);
assert.strictEqual(play.stripQuestion(essay).sourceSeconds, 600);

// Scoring: unanswered counts as wrong; the review carries every key. Points:
// 1 each, free writing 10, so 2 of 13 points.
const scored = play.scoreAttempt(
    [mc, compose, hanzi, picture], {q1: {index: 0}, h1: {text: "刚"}});
assert.strictEqual(scored.score, 15);
assert.strictEqual(scored.earned, 2);
assert.strictEqual(scored.possible, 13);
assert.strictEqual(scored.open, 0, "nothing written: nothing to mark");
// Choice questions only: the score is correct ÷ total × 100, as before.
assert.strictEqual(play.scoreAttempt([mc, mc0, single],
    {q1: {index: 0}, q0: {index: 1}}).score, 67);
// A teacher's marks replace the machine's points.
const withHalf = play.scoreAttempt([near, mc], {h2: {text: "我很喜欢和茶"}, q1: {index: 0}});
assert.deepStrictEqual([withHalf.earned, withHalf.open], [1.5, 1]);
assert.deepStrictEqual(play.totalsOf(withHalf.points, {h2: 1}),
    {earned: 2, possible: 2, score: 100, open: 0});
assert.strictEqual(scored.correct, 2);
assert.strictEqual(scored.total, 4);
assert.deepStrictEqual(scored.review.map((r) => r.questionId), ["q1", "c1", "h1", "p1"]);
assert.deepStrictEqual(scored.review.map((r) => r.answered), [true, false, true, false]);
assert.deepStrictEqual(scored.review.map((r) => r.correct), [true, false, true, false]);
assert.deepStrictEqual(scored.review[1].correctAnswer,
    {order: ["经理的", "办公室在", "二楼"], also: []});
assert.strictEqual(scored.review[0].explanation, "很 + verb of feeling, no 是.");
assert.strictEqual(scored.review[1].explanation, "", "no explanation -> empty string");
assert.deepStrictEqual(play.scoreAttempt([], null),
    {score: 0, correct: 0, total: 0, earned: 0, possible: 0, open: 0, review: [],
      bySkill: {}, points: {}});

// Marks per skill (HSK parts): missing skill counts as reading.
const listening = {id: "l1", type: "listening", skillCategory: "listening",
  section: "一、听力 · 第一部分", sectionAudioUrl: "https://a/x.mp3",
  question: {prompt: "", options: ["A", "B", "C"], correctIndex: 2,
    optionImageUrls: ["https://i/a.png", "https://i/b.png", "https://i/c.png"]}};
const skilled = play.scoreAttempt([listening, mc, compose], {l1: {index: 2}, q1: {index: 0}});
assert.deepStrictEqual(skilled.bySkill,
    {listening: {correct: 1, total: 1, credit: 1}, reading: {correct: 1, total: 2, credit: 1}});
// Picture choices, the heading and the recording travel with the question;
// the key still does not.
const sl = play.stripQuestion(listening);
assert.deepStrictEqual(sl.optionImageUrls, listening.question.optionImageUrls);
assert.strictEqual(sl.section, "一、听力 · 第一部分");
assert.strictEqual(sl.sectionAudioUrl, "https://a/x.mp3");
assert.strictEqual(sl.skill, "listening");
assert.ok(!("correctIndex" in sl));
assert.ok(!("optionImageUrls" in play.stripQuestion(mc)), "no images -> no field");

// Exams and HSK simulations are one attempt; the category follows the first
// worksheet that has one.
assert.strictEqual(play.packageCategory([compose, {...mc, category: "exam"}]), "exam");
assert.strictEqual(play.packageCategory([mc]), "exercise");
assert.strictEqual(play.isOneAttempt("exam"), true);
assert.strictEqual(play.isOneAttempt("hsk_simulation"), true);
assert.strictEqual(play.isOneAttempt("quiz"), false);
assert.strictEqual(play.isOneAttempt(undefined), false);

// Build 9D: a timed exam may be sat again; numbered attempts, one open.
assert.deepStrictEqual(play.attemptPlan(null, false), {action: "create", attemptNo: 1});
assert.deepStrictEqual(play.attemptPlan(null, true), {action: "create", attemptNo: 1});
const open1 = {attemptNo: 1, startedAt: 1};
assert.deepStrictEqual(play.attemptPlan(open1, true), {action: "resume", attemptNo: 1},
    "an open attempt is resumed, never doubled");
const done1 = {attemptNo: 1, startedAt: 1, finishedAt: 2};
assert.deepStrictEqual(play.attemptPlan(done1, false), {action: "refuse", attemptNo: 1});
assert.deepStrictEqual(play.attemptPlan(done1, true), {action: "restart", attemptNo: 2},
    "the second attempt");
assert.deepStrictEqual(play.attemptPlan({startedAt: 1, finishedAt: 2}, true),
    {action: "restart", attemptNo: 2}, "an attempt from before Build 9D counts as 1");
assert.deepStrictEqual(play.attemptPlan({attemptNo: 2, finishedAt: 3}, true).attemptNo, 3);
assert.deepStrictEqual(
    play.attemptHistory([
      {attemptNo: 2, score: 80, earned: 8, possible: 10, submittedAtMs: 20},
      {score: 50}, // a practice result without a number is not listed
      {attemptNo: 1, score: 0, late: true, submittedAtMs: 10},
    ]).map((a) => [a.attemptNo, a.score, a.late]),
    [[1, 0, true], [2, 80, false]]);

// Standard Course (owner 2026-11-25): the context text goes out once per
// run of questions that share it.
const ctx = "1. 买水果\n大明：今天下午你去哪儿？";
const withCtx = [
  play.stripQuestion({...mc0, context: ctx}),
  play.stripQuestion({...mc, context: ctx}),
  play.stripQuestion(single),
  play.stripQuestion({...compose, context: ctx}),
];
assert.strictEqual(withCtx[0].context, ctx);
assert.strictEqual(play.stripQuestion(single).context, "");
const shared = play.shareContext(withCtx);
assert.strictEqual(shared[0].context, ctx);
assert.deepStrictEqual([shared[1].context, shared[1].contextSame], ["", true]);
assert.strictEqual(shared[2].context, "");
assert.ok(!shared[2].contextSame, "no text is not 'the same text'");
assert.strictEqual(shared[3].context, ctx, "sent again after a question without it");

// Fill in the blanks (owner 2026-11-25): one answer per blank, the share
// right counts; the answers never go to the student.
const blanks = {id: "fb", type: "fill_blanks",
  question: {prompt: "小刚____请小丽吃饭，他已经____饭馆了。", options: ["早就", "找好/订好"]}};
assert.ok(!("options" in play.stripQuestion(blanks)));
assert.strictEqual(play.checkAnswer(blanks, {text: "早就\n订好"}).credit, 1);
assert.strictEqual(play.checkAnswer(blanks, {text: "早就\n买好"}).credit, 0.5);
assert.strictEqual(play.checkAnswer(blanks, {text: ""}).credit, 0);
assert.deepStrictEqual(play.checkAnswer(blanks, {text: "x"}).correctAnswer.accepted,
    ["1. 早就", "2. 找好/订好"]);

// Owner 2026-12-22: other correct orders of a word-order question count in
// full; the parts must be the same; never half.
const order = {id: "wo", type: "compose_sentences", question: {prompt: "",
  segments: ["他", "昨天", "去了", "北京。"], altOrders: ["昨天他去了北京", " "]}};
assert.strictEqual(play.checkAnswer(order, {order: ["昨天", "他", "去了", "北京。"]}).credit, 1);
assert.strictEqual(play.checkAnswer(order, {order: ["他", "昨天", "去了", "北京。"]}).credit, 1);
assert.strictEqual(play.checkAnswer(order, {order: ["他", "去了", "昨天", "北京。"]}).credit, 0);
assert.strictEqual(play.checkAnswer(order, {order: ["昨天他", "去了", "北京。"]}).credit, 0,
    "not the question's own parts");
assert.deepStrictEqual(play.checkAnswer(order, {}).correctAnswer,
    {order: ["他", "昨天", "去了", "北京。"], also: ["昨天他去了北京"]});
assert.ok(!("altOrders" in play.stripQuestion(order)), "no key on the device");
const commas = {type: "compose_sentences", question: {segments: ["我去", "，", "他来", "。"]}};
assert.strictEqual(play.checkAnswer(commas, {order: ["我去", "，", "他来", "。"]}).credit, 1);
assert.strictEqual(play.checkAnswer(commas, {order: ["，", "我去", "。", "他来"]}).credit, 0,
    "a punctuation part in the wrong place");
assert.strictEqual(play.checkAnswer({type: "compose_sentences", question: {}}, {}).credit, 0,
    "no parts, nothing right");

// A question without its answer key: shown in an exercise, never counted; a
// test still counts it.
const noKey = {id: "nk", type: "multiple_choice", keyMissing: true,
  question: {prompt: "?", options: ["A", "B"], correctIndex: 0}};
const printed = {id: "np", type: "compose_sentences", keyMissing: true,
  question: {segments: ["在桌子上", "把", "书", "放"]}};
const skipped = play.scoreAttempt([mc, noKey, printed],
    {q1: {index: 0}, nk: {index: 1}}, {skipNoKey: true});
assert.deepStrictEqual([skipped.score, skipped.correct, skipped.total, skipped.possible], [100, 1, 1, 1]);
assert.deepStrictEqual(Object.keys(skipped.points), ["q1"]);
assert.strictEqual(skipped.bySkill.reading.total, 1);
assert.deepStrictEqual(skipped.review.map((r) => r.noKey === true), [false, true, true]);
assert.deepStrictEqual(skipped.review[2].correctAnswer, {}, "the printed order is not shown as right");
assert.strictEqual(play.scoreAttempt([mc, noKey], {q1: {index: 0}}).total, 2);

// Skill figures: 4 of 5 blanks = 0.8 and an essay marked 9 of 10 = 0.9.
const five = {id: "f5", type: "fill_blanks", skillCategory: "typing",
  question: {prompt: "", options: ["一", "二", "三", "四", "五"]}};
const typedEssay = {...essay, skillCategory: "typing"};
const mixed = play.scoreAttempt([five, typedEssay], {f5: {text: "一\n二\n三\n四\n六"}, e1: {text: "我写了。"}});
assert.deepStrictEqual(mixed.bySkill.typing, {correct: 0, total: 2, credit: 0.8});
const after = play.applyMarks(mixed.points, {e1: 9});
assert.deepStrictEqual(after.bySkill.typing, {correct: 0, total: 2, credit: 1.7});
assert.deepStrictEqual([after.score, after.open, after.correct], [89, 0, 0]);
assert.deepStrictEqual(after.points.e1,
    {earned: 9, max: 10, skill: "typing", review: false, reason: "free_writing", marked: true});
assert.strictEqual(play.applyMarks(mixed.points, {e1: 10}).correct, 1);
assert.strictEqual(mixed.points.e1.earned, 0, "the stored map is not changed in place");

// Only the shapes the player sends, for questions of the package.
assert.deepStrictEqual(play.cleanAnswers([mc, compose, essay], {
  q1: {index: 0, extra: "x"}, c1: {order: ["a", 2]}, e1: {text: "字".repeat(5000)}, other: {index: 1},
  h1: "刚",
}), {q1: {index: 0}, c1: {order: ["a", "2"]}, e1: {text: "字".repeat(4000)}});
assert.deepStrictEqual(play.cleanAnswers([mc], {q1: {}}), {});

// The stored review says what the first one said, whatever happened to the
// bank since; the teacher's mark replaces the machine's points.
const played = [mc, near, typedEssay, noKey];
const given = {q1: {index: 1}, h2: {text: "我很喜欢和茶"}, e1: {text: "我写了。"}};
const first = play.scoreAttempt(played, given, {skipNoKey: true});
const keys = Object.fromEntries(first.review.filter((r) => !r.noKey)
    .map((r) => [r.questionId, r.correctAnswer]));
const changedBank = played.map((it) => it === mc ?
  {...mc, question: {...mc.question, correctIndex: 1}} : it);
const again = play.storedReview(changedBank, {points: first.points, answers: given, keys});
assert.deepStrictEqual(again.map(({marking, ...r}) => r), first.review);
const marked = play.storedReview(played, {points: first.points, answers: given, keys,
  markings: {e1: {status: "marked", points: 9}, h2: {status: "open", points: 0}}});
assert.deepStrictEqual(marked.map((r) => [r.points, r.credit, r.needsMarking]),
    [[0, 0, false], [0.5, 0.5, true], [9, 0.9, false], [0, 0, false]]);
// From before the answers were kept: right or wrong and the live key.
const old = play.storedReview([mc, compose], {points: {q1: {earned: 1, max: 1}, c1: {earned: 0, max: 1}}});
assert.deepStrictEqual(old.map((r) => r.correct), [true, false]);
assert.deepStrictEqual(old[0].correctAnswer, {index: 0});
// Late: nothing counts, the review keeps what was right.
const lateOne = play.zeroed(play.scoreAttempt([mc], {q1: {index: 0}}));
assert.deepStrictEqual([lateOne.score, lateOne.correct, lateOne.total, lateOne.points.q1.earned], [0, 0, 1, 0]);
assert.strictEqual(lateOne.review[0].correct, true);
assert.strictEqual(play.storedReview([mc], {points: lateOne.points, answers: {}, credits: {q1: 1}})[0].correct, true);

// Listening scripts: once per worksheet, at its first listening question.
const sheetOf = (code, id, more) => ({id, type: "multiple_choice", sheetCode: code,
  transcript: `text ${code}`, question: {}, ...more});
assert.deepStrictEqual(play.transcriptsOf([
  sheetOf("A", "a1", {skillCategory: "reading"}),
  sheetOf("A", "a2", {skillCategory: "listening", sectionAudioUrl: "u"}),
  sheetOf("A", "a3", {skillCategory: "listening", sectionAudioUrl: "u"}),
  sheetOf("B", "b1", {section: "一、听力", transcript: ""}),
  sheetOf("C", "c1", {}),
]), [{questionId: "a2", audioUrl: "u", text: "text A"}]);

console.log("exercise_play: all checks passed");
