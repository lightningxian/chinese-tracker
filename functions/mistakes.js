"use strict";

/**
 * "My mistakes" (owner 2026-12-22): the questions a student got wrong in a
 * practice package come back until they are answered right twice, at least
 * three days apart. Pure: no Firebase, so `node functions/test_mistakes.js`
 * runs it alone. The list is `exercise_mistakes/{uid}.items`:
 * questionId → {exerciseId, addedAtMs, right, lastRightDay, dueDay}, days
 * as `yyyyMMdd` in Jakarta.
 */

const play = require("./exercise_play");
const {jakartaDateKey} = require("./reminders");

const DAY_MS = 24 * 60 * 60 * 1000;
const REST_DAYS = 3;
const MAX_ITEMS = 300;
/** About this many questions in one practice round. */
const ROUND = 10;
/** Shorter shared openings are not a story (StoryPages in the app). */
const MIN_STORY = 20;

/** `yyyyMMdd` of the Jakarta day of [ms]. */
function dayKey(ms) {
  return jakartaDateKey(ms).replace(/-/g, "");
}

/** Questions the machine can check again: never free writing. */
function isPractisable(item) {
  return !play.TEACHER_MARKED.has(String((item || {}).type || ""));
}

/**
 * What an attempt says about the list: right or wrong per question that has
 * a key and that the machine checks.
 * @param {Array<Object>} items the bank items played
 * @param {Array<Object>} review the review of scoreAttempt
 * @param {function(string): string} exerciseIdOf the exercise of a question
 */
function outcomesOf(items, review, exerciseIdOf) {
  const byId = new Map(items.map((it) => [it.id, it]));
  return review
      .filter((r) => !r.noKey && isPractisable(byId.get(r.questionId)))
      .map((r) => ({questionId: r.questionId, exerciseId: exerciseIdOf(r.questionId),
        right: r.credit >= 1}));
}

/**
 * The list after an attempt. Wrong: on the list, due today. Right: rests
 * three days; right again on or after that day: off the list. Right again
 * before it is due changes nothing.
 * @return {{items: Object, changed: boolean}}
 */
function applyOutcomes(current, outcomes, nowMs) {
  const items = {...(current || {})};
  const today = dayKey(nowMs);
  let changed = false;
  for (const o of outcomes) {
    const old = items[o.questionId];
    if (!o.right) {
      items[o.questionId] = {exerciseId: String(o.exerciseId || ""), addedAtMs: nowMs,
        right: 0, lastRightDay: "", dueDay: today};
      changed = true;
    } else if (old && !old.right) {
      items[o.questionId] = {...old, right: 1, lastRightDay: today,
        dueDay: dayKey(nowMs + REST_DAYS * DAY_MS)};
      changed = true;
    } else if (old && today >= String(old.dueDay || "")) {
      delete items[o.questionId];
      changed = true;
    }
  }
  const ids = Object.keys(items);
  if (ids.length > MAX_ITEMS) {
    ids.sort((a, b) => (Number(items[a].addedAtMs) || 0) - (Number(items[b].addedAtMs) || 0));
    for (const id of ids.slice(0, ids.length - MAX_ITEMS)) delete items[id];
  }
  return {items, changed};
}

/**
 * The list after a teacher accepted an answer in full: the question goes,
 * unless it was answered wrong again after that attempt ([submittedMs]).
 * @return {Object|null} null when nothing changes
 */
function withoutAccepted(current, questionId, submittedMs) {
  const old = (current || {})[questionId];
  // The list and the result are stamped by two clocks: a minute of room.
  if (!old || (Number(old.addedAtMs) || 0) > (Number(submittedMs) || 0) + 60 * 1000) return null;
  const items = {...current};
  delete items[questionId];
  return items;
}

/** Question ids to practise today, the longest waiting first. */
function dueIds(items, nowMs) {
  const today = dayKey(nowMs);
  return Object.entries(items || {})
      .filter(([, m]) => String(m.dueDay || "") <= today)
      .sort(([, a], [, b]) => String(a.dueDay || "").localeCompare(String(b.dueDay || "")) ||
        (Number(a.addedAtMs) || 0) - (Number(b.addedAtMs) || 0))
      .map(([id]) => id);
}

const promptOf = (item) => String(((item || {}).question || {}).prompt || "");

function startsWithStory(prompt, story) {
  return prompt.length > story.length && prompt.startsWith(`${story}\n\n`);
}

function afterStory(prompt, story) {
  return prompt.slice(story.length).trimStart();
}

/** The reading text two prompts share, or null (StoryPages._shared). */
function sharedStory(a, b) {
  const limit = Math.min(a.length, b.length);
  let same = 0;
  while (same < limit && a.charCodeAt(same) === b.charCodeAt(same)) same += 1;
  const cut = a.slice(0, same).lastIndexOf("\n\n");
  if (cut < MIN_STORY) return null;
  const story = a.slice(0, cut);
  if (story.trim().length < MIN_STORY) return null;
  if (!startsWithStory(a, story) || !startsWithStory(b, story)) return null;
  if (!afterStory(a, story) || !afterStory(b, story)) return null;
  return story;
}

/** Whether a question may belong to a story, so its sheet must be read. */
function mayHaveStory(item) {
  return promptOf(item).lastIndexOf("\n\n") >= MIN_STORY;
}

/**
 * The questions shown together with [id]: its whole story, or itself. The
 * same rule as the app's StoryPages (questions in a row of one worksheet).
 * @param {Array<Object>} sheet the worksheet's items in sheet order
 */
function storyOf(sheet, id) {
  let i = 0;
  while (i < sheet.length - 1) {
    const story = sharedStory(promptOf(sheet[i]), promptOf(sheet[i + 1]));
    if (story === null) {
      i += 1;
      continue;
    }
    let end = i + 1;
    while (end + 1 < sheet.length && startsWithStory(promptOf(sheet[end + 1]), story)) end += 1;
    const page = sheet.slice(i, end + 1);
    if (page.some((it) => it.id === id)) return page;
    i = end + 1;
  }
  return sheet.filter((it) => it.id === id);
}

module.exports = {
  ROUND,
  MAX_ITEMS,
  dayKey,
  isPractisable,
  outcomesOf,
  applyOutcomes,
  withoutAccepted,
  dueIds,
  mayHaveStory,
  storyOf,
};
