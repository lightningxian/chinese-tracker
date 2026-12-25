"use strict";
// Run with: node functions/test_homework.js
const assert = require("node:assert/strict");
const h = require("./homework");

const at = Date.parse("2026-12-22T03:00:00Z");
// Due dates are the end of the day in Jakarta: 28 December 23:59:59.
const due = Date.parse("2026-12-28T16:59:59Z");
assert.equal(h.dueText(due), "28 Dec");
assert.equal(h.dueText(0), "", "no due date");

const one = h.assignedNotice([], {exerciseId: "e1", title: "HSK 3 Lesson 4", dueMs: due});
assert.deepEqual(one, {exerciseIds: ["e1"], title: "New homework",
  body: "HSK 3 Lesson 4, due 28 Dec", titleId: "PR baru",
  bodyId: "HSK 3 Lesson 4, paling lambat 28 Des", targetRoute: "/student/exercise/e1"});
assert.equal(h.assignedNotice([], {exerciseId: "e1", title: "A", dueMs: 0}).body, "A");
// More in the same ten minutes join the notice.
const three = h.assignedNotice(["e1", "e2"], {exerciseId: "e3", title: "C", dueMs: 0});
assert.equal(three.body, "3 new exercises to do");
assert.equal(three.bodyId, "3 latihan baru untuk dikerjakan");
assert.equal(three.targetRoute, "/student?tab=exercises");
assert.deepEqual(three.exerciseIds, ["e1", "e2", "e3"]);
assert.equal(h.assignedNotice(["e1"], {exerciseId: "e1", title: "A"}), null, "the event came twice");
assert.equal(h.noticeId("s1", at), h.noticeId("s1", at + 9 * 60 * 1000));
assert.notEqual(h.noticeId("s1", at), h.noticeId("s1", at + 10 * 60 * 1000));
assert.notEqual(h.noticeId("s1", at), h.noticeId("s2", at));

assert.equal(h.reminderId("e1", "s1", at), "hwremind_e1_s1_20261222");
assert.deepEqual(h.reminderNotice({exerciseId: "e1", title: "A", dueMs: due}), {
  title: "Homework to finish", body: "A, due 28 Dec", titleId: "PR belum selesai",
  bodyId: "A, paling lambat 28 Des", targetRoute: "/student/exercise/e1"});

console.log("homework: all checks passed");
