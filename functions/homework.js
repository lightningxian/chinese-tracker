"use strict";

/**
 * Homework notices (owner 2026-12-22), pure: "New homework" when an
 * exercise is assigned (one notice per student per 10 minutes, however many
 * exercises were assigned) and the teacher's "Remind" button (once a day).
 * Tested by test_homework.js. Notices are English, like the other ones the
 * functions write.
 */

const {jakartaDateKey} = require("./reminders");

const WINDOW_MS = 10 * 60 * 1000;
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct",
  "Nov", "Dec"];

/** `28 Dec` of the Jakarta day, or "" without a due date. */
function dueText(dueMs) {
  if (!Number.isFinite(dueMs) || dueMs <= 0) return "";
  const [, month, day] = jakartaDateKey(dueMs).split("-").map(Number);
  return `${day} ${MONTHS[month - 1]}`;
}

/** The same id for everything assigned to a student in one window. */
function noticeId(studentId, atMs) {
  return `homework_${studentId}_${Math.floor(atMs / WINDOW_MS)}`;
}

/** The same id for one reminder per student, exercise and Jakarta day. */
function reminderId(exerciseId, studentId, atMs) {
  return `hwremind_${exerciseId}_${studentId}_${jakartaDateKey(atMs).replace(/-/g, "")}`;
}

function withDue(title, dueMs) {
  const due = dueText(dueMs);
  const name = String(title || "").trim() || "An exercise";
  return due ? `${name}, due ${due}` : name;
}

/**
 * The notice after [exerciseId] joins the ones already in it.
 * @param {Array<string>} before exercise ids of the notice so far
 * @return {Object|null} the fields to write; null when it is in there already
 */
function assignedNotice(before, {exerciseId, title, dueMs}) {
  const ids = Array.isArray(before) ? before.map(String) : [];
  if (ids.includes(exerciseId)) return null;
  const exerciseIds = [...ids, exerciseId];
  const one = exerciseIds.length === 1;
  return {
    exerciseIds,
    title: "New homework",
    body: one ? withDue(title, dueMs) : `${exerciseIds.length} new exercises to do`,
    targetRoute: one ? `/student/exercise/${exerciseId}` : "/student?tab=exercises",
  };
}

/** The text of the teacher's reminder. */
function reminderNotice({exerciseId, title, dueMs}) {
  return {
    title: "Homework to finish",
    body: withDue(title, dueMs),
    targetRoute: `/student/exercise/${exerciseId}`,
  };
}

module.exports = {WINDOW_MS, dueText, noticeId, reminderId, assignedNotice, reminderNotice};
