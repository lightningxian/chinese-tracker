"use strict";

// Build 4: progress summary logic (docs/PLAN.md §4, spec §9).
const assert = require("node:assert/strict");
const p = require("./progress");

const DAY = p.DAY_MS;
// Thursday 2026-11-19 12:00 Jakarta = 05:00 UTC.
const NOW = Date.parse("2026-11-19T05:00:00Z");
const daysAgo = (n) => NOW - n * DAY;

// ---- Jakarta days and ISO weeks.
assert.equal(p.jakartaDate(Date.parse("2026-11-15T16:59:59Z")), "2026-11-15");
assert.equal(p.jakartaDate(Date.parse("2026-11-15T17:00:00Z")), "2026-11-16",
    "Jakarta midnight is 17:00 UTC");
// Sunday 23:59 Jakarta is still the old week; Monday 00:00 the new one.
assert.equal(p.isoWeek(Date.parse("2026-11-15T16:59:00Z")).key, "2026-W46");
assert.equal(p.isoWeek(Date.parse("2026-11-15T17:00:00Z")).key, "2026-W47");
assert.equal(p.isoWeek(Date.parse("2026-11-15T17:00:00Z")).monday, "2026-11-16");
assert.equal(p.isoWeek(Date.parse("2027-01-01T05:00:00Z")).key, "2026-W53");
assert.equal(p.isoWeek(Date.parse("2026-01-01T05:00:00Z")).key, "2026-W01");
assert.equal(p.daysBetween("2026-11-19", "2026-11-26"), 7);

// ---- Practice: weeks, 14-day averages, pending marking left out.
const ex = (dAgo, score, extra = {}) => ({submittedAtMs: daysAgo(dAgo), score, ...extra});
let pr = p.practiceOf([ex(1, 80), ex(2, 60), ex(20, 90), ex(15, 70), ex(3, 10,
    {status: "pending_marking"}), ex(100, 50)], NOW);
assert.equal(pr.weeks.length, 12);
assert.equal(pr.weeks[11].week, "2026-W47");
assert.equal(pr.weeks[11].average, 70);
assert.equal(pr.weeks[11].attempts, 2);
assert.equal(pr.average14, 70);
assert.equal(pr.averagePrev14, 80);
assert.equal(pr.attempts90, 4);
assert.equal(pr.lastPracticeMs, daysAgo(1));

// ---- Last practice (owner 2026-12-22): packages, the Quiz, My mistakes.
// The latest wins and nothing else moves.
const old = [ex(20, 90), ex(15, 70)];
const {lastPracticeMs: before, ...figures} = p.practiceOf(old, NOW);
const {lastPracticeMs: after, ...same} = p.practiceOf(old, NOW, daysAgo(2));
assert.deepEqual([before, after], [daysAgo(15), daysAgo(2)]);
assert.deepEqual(same, figures, "averages, chart and attempts stay");
assert.equal(p.practiceOf([ex(1, 90)], NOW, daysAgo(2)).lastPracticeMs, daysAgo(1));
assert.equal(p.practiceOf([ex(20, 90), ex(3, 0, {status: "pending_marking"})], NOW).lastPracticeMs,
    daysAgo(3), "handed in is practice, marked or not");
assert.equal(p.practiceOf([], NOW, NOW + 500).lastPracticeMs, NOW, "never in the future");
assert.equal(p.practiceOf([{score: 5}], NOW).lastPracticeMs, null);
assert.equal(p.playedMsOf({lastPlayedMs: 5, updatedMs: 9}, {lastPlayedMs: 3}), 5,
    "lastPlayedAt goes before updatedAt");
assert.equal(p.playedMsOf({lastPlayedMs: null, updatedMs: 9}, {lastPlayedMs: 3}), 9);
assert.equal(p.playedMsOf({lastPlayedMs: 5}, {lastPlayedMs: 7}), 7);
assert.equal(p.playedMsOf({lastPlayedMs: null, updatedMs: null}, {lastPlayedMs: null}), null);

// ---- Skills over 90 days.
// Owner 2026-12-22: the share right counts where it was saved.
assert.equal(p.skillsOf([
  {score: 90, submittedAtMs: daysAgo(1), bySkill: {typing: {correct: 0, total: 1, credit: 0.9}}},
  {score: 100, submittedAtMs: daysAgo(1), bySkill: {typing: {correct: 1, total: 1}}},
], NOW).typing.percent, 95);
const sk = p.skillsOf([
  ex(1, 0, {bySkill: {listening: {correct: 3, total: 4}, reading: {correct: 1, total: 2}}}),
  ex(5, 0, {bySkill: {listening: {correct: 1, total: 4}}}),
  ex(95, 0, {bySkill: {typing: {correct: 1, total: 1}}}),
], NOW);
assert.deepEqual(Object.keys(sk).sort(), ["listening", "reading"]);
assert.equal(sk.listening.percent, 50);
assert.equal(sk.reading.percent, 50);

// ---- Attendance: hadir ÷ (hadir + alpa), izin left out, 30 days.
const att = (dAgo, status) => ({sessionDate: p.jakartaDate(daysAgo(dAgo)), status});
let at = p.attendanceOf([att(1, "hadir"), att(3, "izin"), att(5, "alpa"), att(7, "hadir"),
  att(9, "present"), att(40, "alpa"), att(2, null)], NOW);
assert.equal(at.hadir, 3);
assert.equal(at.izin, 1);
assert.equal(at.alpa, 1);
assert.equal(at.percent, 75);
assert.equal(at.records30, 5);
assert.equal(at.last.length, 6);
// A class removed from the voucher (cancelled record) is left out.
at = p.attendanceOf([att(1, "hadir"), {...att(2, "alpa"), cancelled: true}], NOW);
assert.equal(at.alpa, 0);
assert.equal(at.percent, 100);
assert.equal(at.records30, 1);

// ---- Warnings at and beside their boundaries.
const base = (extra = {}) => ({
  attendance: {percent: 100, records30: 5, hadir: 5, alpa: 0},
  practice: {attempts14: 3, average14: 80, attemptsPrev14: 3, averagePrev14: 80,
    lastPracticeMs: daysAgo(1)},
  voucher: {sessionsRemaining: 5, daysLeft: 30},
  tests: {history: []},
  activeSinceMs: daysAgo(100),
  ...extra,
});
const ids = (s) => p.warningsOf(s, NOW).map((w) => w.id);
assert.deepEqual(ids(base()), []);
// 1: under 75 with at least 4 records.
assert.deepEqual(ids(base({attendance: {percent: 74, records30: 4, hadir: 3, alpa: 1}})), [1]);
assert.deepEqual(ids(base({attendance: {percent: 75, records30: 4, hadir: 3, alpa: 1}})), []);
assert.deepEqual(ids(base({attendance: {percent: 50, records30: 3, hadir: 1, alpa: 1}})), [],
    "fewer than 4 records: no warning");
// 2: average under 60, or 10 points under the 14 days before.
const prac = (a14, n14, prev, nPrev) => base({practice: {attempts14: n14, average14: a14,
  attemptsPrev14: nPrev, averagePrev14: prev, lastPracticeMs: daysAgo(1)}});
assert.deepEqual(ids(prac(59.9, 2, null, 0)), [2]);
assert.deepEqual(ids(prac(60, 2, null, 0)), []);
assert.deepEqual(ids(prac(50, 1, null, 0)), [], "one attempt is not enough");
assert.deepEqual(ids(prac(70, 2, 80, 2)), [2], "a 10-point drop");
assert.deepEqual(ids(prac(70.1, 2, 80, 2)), []);
assert.deepEqual(ids(prac(70, 2, 80, 1)), [], "the window before needs 2 attempts");
// 3: no practice for 14 days; never practised counts from approval.
assert.deepEqual(ids(base({practice: {attempts14: 0, lastPracticeMs: daysAgo(14)}})), [3]);
assert.deepEqual(ids(base({practice: {attempts14: 0, lastPracticeMs: daysAgo(13.9)}})), []);
assert.deepEqual(ids(base({practice: {attempts14: 0, lastPracticeMs: null},
  activeSinceMs: daysAgo(20)})), [3]);
assert.deepEqual(ids(base({practice: {attempts14: 0, lastPracticeMs: null},
  activeSinceMs: daysAgo(3)})), []);
// The Quiz or My mistakes 13 days ago: no warning, no notice; 14 days: both.
const played = (dAgo) => p.summarize({user: {level: "HSK 3", activeSinceMs: daysAgo(100)},
  exercises: [ex(30, 90)], playedMs: dAgo === null ? null : daysAgo(dAgo)}, NOW);
assert.deepEqual(played(13).warnings, []);
assert.deepEqual(played(14).warnings.map((w) => [w.id, w.detail]), [[3, "No practice for 14 days"]]);
assert.deepEqual(played(null).warnings.map((w) => w.detail), ["No practice for 30 days"]);
assert.deepEqual(p.noticesDue(played(13), NOW), []);
assert.deepEqual(p.noticesDue(played(14), NOW)[0].roles, ["student", "teacher"]);
// 4: 2 or fewer sessions, or the deadline within 7 days.
assert.deepEqual(ids(base({voucher: {sessionsRemaining: 2, daysLeft: 30}})), [4]);
assert.deepEqual(ids(base({voucher: {sessionsRemaining: 3, daysLeft: 8}})), []);
assert.deepEqual(ids(base({voucher: {sessionsRemaining: 3, daysLeft: 7}})), [4]);
assert.deepEqual(ids(base({voucher: null})), []);
// 5: the last two counted results failed (placement / invalid / pending skipped).
const t = (code, passed, ms, extra = {}) => ({code, codeId: code, passed, finishedAtMs: ms,
  valid: true, status: "final", ...extra});
const tests = (rows) => base({tests: p.testsOf(rows, "3")});
assert.deepEqual(ids(tests([t("A", false, 1), t("B", false, 2)])), [5]);
assert.deepEqual(ids(tests([t("A", false, 1), t("B", true, 2)])), []);
assert.deepEqual(ids(tests([t("A", false, 1), t("B", false, 2),
  t("C", true, 3, {placement: true})])), [5], "a placement result does not break the row");
assert.deepEqual(ids(tests([t("A", false, 1), t("B", false, 2, {valid: false})])), []);
assert.deepEqual(ids(tests([t("A", false, 1)])), []);
// `since` stays from the previous summary.
const prevW = [{id: 4, since: daysAgo(3)}];
assert.equal(p.warningsOf(base({voucher: {sessionsRemaining: 1, daysLeft: 30}}), NOW, prevW)[0].since,
    daysAgo(3));

// ---- Status label.
assert.equal(p.statusOf([]), "good");
assert.equal(p.statusOf([{id: 1}]), "attention");
assert.equal(p.statusOf([{id: 1}, {id: 3}]), "follow_up");

// ---- Tests passed at the level and the history order.
const th = p.testsOf([t("A", true, 1, {level: "HSK 3"}), t("B", true, 3, {level: "HSK 3"}),
  t("A", true, 2, {level: "HSK 3"}), t("C", true, 4, {level: "HSK 2"}),
  t("D", true, 5, {level: "HSK 3", placement: true})], "3");
assert.equal(th.passedAtLevel, 2);
assert.deepEqual(th.history.map((x) => x.code), ["D", "C", "B", "A", "A"]);

// ---- The whole summary.
const s = p.summarize({
  user: {level: "HSK 3", activeSinceMs: daysAgo(200)},
  promotion: {count: 2, minCodes: 3, next: "HSK 4"},
  exercises: [ex(1, 90), ex(3, 85)],
  attendance: [att(1, "hadir"), att(2, "hadir"), att(4, "hadir"), att(6, "hadir")],
  terms: [{id: "t1", status: "active", sessionsRemaining: 6, deadlineDate: "2026-12-31"},
    {id: "t0", status: "depleted", sessionsRemaining: 0, deadlineDate: "2026-10-01"}],
  tests: [],
  note: {text: "Good work", teacherName: "Andrea", createdAtMs: daysAgo(2)},
  levelHistory: [{from: "HSK 2", to: "HSK 3", dateMs: daysAgo(60)}],
}, NOW);
assert.equal(s.status, "good");
assert.equal(s.group, "intermediate");
assert.equal(s.codes.count, 2);
assert.equal(s.voucher.termId, "t1");
assert.equal(s.voucher.daysLeft, 42);
assert.equal(s.attendance.percent, 100);
assert.equal(s.latestNote.text, "Good work");

// Owner 2026-12-14: a new voucher waiting for its first class ends last.
const waiting = p.voucherOf([
  {id: "old", status: "active", sessionsRemaining: 1, deadlineDate: "2027-01-10"},
  {id: "new", status: "active", sessionsRemaining: 16, deadlineDate: ""}], NOW);
assert.equal(waiting.termId, "new");
assert.equal(waiting.sessionsRemaining, 16);
assert.equal(waiting.daysLeft, null);

// No promotion_progress yet: the next level follows the student's level.
const fresh = (level) => p.summarize({user: {level}, promotion: {}, exercises: [],
  attendance: [], terms: [], tests: [], note: null, levelHistory: []}, NOW);
assert.equal(fresh("HSK 3").codes.next, "HSK 4");
assert.equal(fresh("HSK 6").codes.next, "");
assert.equal(fresh("").codes.next, "");

// ---- Notices: once per 7 days per warning.
const warned = {warnings: [{id: 1, detail: "a"}, {id: 4, detail: "b"}]};
assert.deepEqual(p.noticesDue(warned, NOW, {}).map((n) => n.id), [1, 4]);
assert.deepEqual(p.noticesDue(warned, NOW, {"1": daysAgo(6.9)}).map((n) => n.id), [4]);
assert.deepEqual(p.noticesDue(warned, NOW, {"1": daysAgo(7)}).map((n) => n.id), [1, 4]);
assert.deepEqual(p.noticesDue({warnings: []}, NOW, {}), [], "a cleared warning sends nothing");
assert.deepEqual(p.noticesDue(warned, NOW, {}).find((n) => n.id === 4).roles, ["student", "admin"]);

console.log("test_progress: all passed");

// ---- Build 9 part 2: the roster block (Students list, drill-downs).
{
  const r = p.rosterOf({
    assignments: [
      {id: "e1_s", exerciseId: "e1", assignedAtMs: daysAgo(10), dueAtMs: daysAgo(5)},
      {id: "e2_s", exerciseId: "e2", assignedAtMs: daysAgo(10), dueAtMs: daysAgo(5),
        done: false, bestScore: null},
      {id: "e3_s", exerciseId: "e3", assignedAtMs: daysAgo(4), dueAtMs: daysAgo(-3)},
      {id: "e4_s", exerciseId: "e4", assignedAtMs: daysAgo(1)},
      {id: "e5_s", exerciseId: "e5", assignedAtMs: daysAgo(1), done: true, bestScore: 90},
    ],
    exercises: [
      {exerciseId: "e1", score: 60, submittedAtMs: daysAgo(9)},
      {exerciseId: "e1", score: 80, submittedAtMs: daysAgo(8)},
      {exerciseId: "e5", score: 90, submittedAtMs: daysAgo(8)},
      {exerciseId: "x", score: 10, submittedAtMs: daysAgo(8)},
    ],
    terms: [
      {status: "active", sessionsRemaining: 2, startDate: "2026-11-01", deadlineDate: "2026-12-31"},
      {status: "active", sessionsRemaining: 5, startDate: "2026-12-01", deadlineDate: "2027-01-31"},
      {status: "depleted", sessionsRemaining: 0},
    ],
    lessons: [
      {lessonId: "l1", completed: true, score: 70, completedAtMs: daysAgo(20)},
      {lessonId: "l2", completed: false, score: 90},
    ],
    attendance: [{attended: true, joinedAtMs: daysAgo(2)}, {attended: false, joinedAtMs: daysAgo(1)}],
    user: {level: "HSK 3", lessonsPerTerm: 12},
  }, NOW);
  const ro = r.roster;
  assert.equal(ro.homeworkAssigned, 5);
  assert.equal(ro.homeworkCompleted, 2, "e1 and e5 have a result");
  assert.equal(ro.homeworkOverdue, 1, "e2: due 5 days ago, no result");
  assert.equal(ro.practiceAvg, 85, "best of e1 (80) and e5 (90)");
  assert.equal(ro.sessionsRemaining, 2, "the December term has not started");
  assert.equal(ro.lessonsCompleted, 1);
  assert.equal(ro.lessonAvg, 80, "every lesson with a score, as the app's averageScore");
  assert.equal(ro.lessonsPerTerm, 12);
  assert.equal(ro.lastActiveMs, daysAgo(2), "attended class 2 days ago");
  assert.equal(ro.needsAttention, true);
  assert.deepEqual(ro.attention.map((a) => a.reason),
      ["overdueExercise", "staleAssignment", "inactiveStudent", "lowSessions"],
      "e3 stale after 4 days; no practice or lesson for 8 days; 2 sessions");
  assert.equal(ro.attention[1].count, 4);
  assert.equal(ro.attentionCount, 4);
  // Stamps only where the stored stamp differs (e2 and e5 are already right).
  assert.deepEqual(r.stamps, [
    {id: "e1_s", done: true, bestScore: 80},
    {id: "e3_s", done: false, bestScore: null},
    {id: "e4_s", done: false, bestScore: null},
  ]);
  // Owner 2026-12-22: an attempt that waits for marking is handed in, but its
  // 0 is no score: not in the average, not the best score.
  const waiting = p.rosterOf({
    assignments: [{id: "a", exerciseId: "e1"}, {id: "b", exerciseId: "e2", done: true, bestScore: 0}],
    exercises: [
      {exerciseId: "e1", score: 0, status: "pending_marking", submittedAtMs: daysAgo(1)},
      {exerciseId: "e1", score: 70, status: "final", submittedAtMs: daysAgo(2)},
      {exerciseId: "e2", score: 0, status: "pending_marking", submittedAtMs: daysAgo(1)},
    ],
    user: {},
  }, NOW);
  assert.equal(waiting.roster.homeworkCompleted, 2);
  assert.equal(waiting.roster.practiceAvg, 70);
  assert.equal(waiting.roster.practiceCount, 1);
  assert.deepEqual(waiting.stamps, [{id: "a", done: true, bestScore: 70},
    {id: "b", done: true, bestScore: null}]);
  // The Quiz or My mistakes: active in the Students list too, by the same time.
  const quiet = {exercises: [{exerciseId: "x", score: 10, submittedAtMs: daysAgo(8)}], user: {}};
  const reasons = (inputs) => p.rosterOf(inputs, NOW).roster.attention.map((a) => a.reason);
  assert.deepEqual(reasons(quiet), ["inactiveStudent", "lowSessions"]);
  assert.deepEqual(reasons({...quiet, playedMs: daysAgo(6)}), ["lowSessions"]);
  assert.deepEqual(reasons({user: {}, playedMs: daysAgo(8)}), ["inactiveStudent", "lowSessions"],
      "only ever played the Quiz: that is a history");
  assert.equal(p.rosterOf({...quiet, playedMs: daysAgo(6)}, NOW).roster.lastActiveMs, daysAgo(6));
  // A new student: no history, no voucher → only "low sessions" (0 left).
  const fresh = p.rosterOf({user: {}}, NOW).roster;
  assert.deepEqual(fresh.attention, [{reason: "lowSessions", count: 0}]);
  assert.equal(fresh.practiceAvg, null);
  assert.equal(fresh.lastActiveMs, null);
  assert.equal(fresh.lessonsPerTerm, 8);
}
console.log("roster block: ok");
assert.equal(p.onlyStampChanged({exerciseId: "e", dueDate: 1}, {exerciseId: "e", dueDate: 1,
  done: true, bestScore: 80}), true);
assert.equal(p.onlyStampChanged({exerciseId: "e"}, {exerciseId: "e", homeworkNoticeAt: 1}), true);
assert.equal(p.onlyStampChanged({exerciseId: "e", dueDate: 1}, {exerciseId: "e", dueDate: 2}), false);
console.log("assignment stamp check: ok");

// ---- The teachers of the last 30 days (no fixed teacher, 2026-12-15).
{
  const day = (n) => p.jakartaDate(daysAgo(n));
  const seat = (n, teacherId, more = {}) => ({sessionDate: day(n), teacherId, cancelled: false,
    status: "hadir", ...more});
  assert.deepEqual(p.recentTeachersOf([seat(9, "t2"), seat(1, "t1"), seat(3, "t2"), seat(0, "t4"),
    seat(2, "t3", {cancelled: true}), seat(-1, "t5"), seat(29, "t6"), seat(30, "t7"), seat(4, "")], NOW),
  ["t4", "t1", "t2", "t6"], "newest first, once each");
  assert.equal(p.recentTeachersOf([...Array(15)].map((_, i) => seat(i, `t${i}`)), NOW).length, 10);
  assert.deepEqual(p.recentTeachersOf(undefined, NOW), []);
  // Only the classes the student came to; an old record has no status.
  assert.deepEqual(p.recentTeachersOf([seat(1, "t1", {status: "alpa"}), seat(2, "t2", {status: "izin"}),
    seat(3, "t3", {status: ""}), seat(4, "t4", {status: "", attended: true}), seat(5, "t5", {status: "present"})],
  NOW), ["t4", "t5"]);

  // Who hears a warning: the admins once, also when no teacher is known.
  const who = (roles, ids) => p.noticeTargets(roles, "s1", ids).map((x) => [x.forRole, x.userId]);
  assert.deepEqual(who(["student", "teacher"], ["t1", "t2"]),
      [["student", "s1"], ["teacher", "t1"], ["teacher", "t2"]]);
  assert.deepEqual(who(["student", "teacher"], []), [["student", "s1"], ["admin", ""]]);
  assert.deepEqual(who(["teacher", "admin"], []), [["admin", ""]]);
  assert.deepEqual(who(["student"], []), [["student", "s1"]]);
  assert.deepEqual(p.noticeText(4, "Rina", "0 sessions left", "sisa 0 sesi"), {
    title: "Voucher running out", body: "Rina: 0 sessions left",
    titleId: "Voucher hampir habis", bodyId: "Rina: sisa 0 sesi"});

  // ---- The voucher that was just used up: the warning stands with 0 left.
  const used = {id: "v1", status: "depleted", sessionsRemaining: 0, deadlineDate: day(-20),
    startDate: day(80), createdAtMs: daysAgo(80)};
  const last = (n) => [seat(n, "t1", {termId: "v1"})];
  const v = p.voucherOf([used], NOW, last(5));
  assert.deepEqual([v.termId, v.sessionsRemaining, v.daysLeft], ["v1", 0, null]);
  assert.equal(p.voucherOf([used], NOW, last(61)), null, "used up long ago");
  assert.equal(p.voucherOf([used], NOW, []), null, "started 80 days ago, no class known");
  const active = {id: "v2", status: "active", sessionsRemaining: 8, sessionsBooked: 0, deadlineDate: "",
    createdAtMs: daysAgo(1)};
  assert.equal(p.voucherOf([used, active], NOW, last(5)).termId, "v2", "a new voucher clears it");
  const expired = {id: "v3", status: "expired", sessionsRemaining: 2, createdAtMs: daysAgo(1)};
  assert.equal(p.voucherOf([used, expired], NOW, last(5)), null, "the newest one was not used up");
}
console.log("recent teachers, notices, used-up voucher: ok");
