"use strict";

// Review 2026-12-09: Cloud Functions for progress, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  CLASS_TERMS,
  EXERCISE_ASSIGNMENTS,
  EXERCISE_RESULTS,
  HttpsError,
  PROGRESS_NOTES,
  STUDENT_PROGRESS,
  activeStudentIds,
  cleanDeletedStudents,
  bookClassDayForStudent,
  latinName,
  logger,
  onCall,
  onDocumentWritten,
  progress,
  refreshProgressSummary,
  requireCaller,
  safeRefresh,
  studentIdOfEvent,
  writeAudit,
} = require("../shared");
const {noticeAssignment} = require("../exercise_data");

exports.onExerciseResultWritten = onDocumentWritten(`${EXERCISE_RESULTS}/{id}`,
    async (event) => safeRefresh(studentIdOfEvent(event), "exercise result"));

exports.onAttendanceWritten = onDocumentWritten("attendance/{id}",
    async (event) => {
      // The stamp of an account deletion moves no numbers (hideFromRosters).
      const stamped = (s) => Boolean(s && s.exists && (s.data() || {}).accountDeleted === true);
      if (event.data && stamped(event.data.after) && !stamped(event.data.before)) return;
      await safeRefresh(studentIdOfEvent(event), "attendance");
    });

exports.onClassTermWritten = onDocumentWritten(`${CLASS_TERMS}/{id}`,
    async (event) => {
      await safeRefresh(studentIdOfEvent(event), "voucher");
      // Follow-up 2026-11-23: a voucher that gets a class day (bought with
      // one, or set by the admin) is booked into the sessions already
      // generated for that schedule; new ones book it as they are made.
      const before = event.data && event.data.before.exists ? event.data.before.data() || {} : {};
      const after = event.data && event.data.after.exists ? event.data.after.data() || {} : null;
      if (!after || !after.classDay || after.classDay === before.classDay) return;
      if ((after.status || "active") !== "active" || !after.studentId) return;
      try {
        await bookClassDayForStudent(after.studentId, after.classDay);
      } catch (err) {
        logger.warn(`class day booking for ${after.studentId}: ${err.message}`);
      }
    });

exports.onProgressNoteWritten = onDocumentWritten(`${PROGRESS_NOTES}/{id}`,
    async (event) => safeRefresh(studentIdOfEvent(event), "note"));

/**
 * Build 9 part 2: an assignment (made, changed, removed) and a lesson
 * marked done move the roster numbers. The stamp this refresh writes on
 * an assignment (`done`, `bestScore`) does not start another refresh.
 * Owner 2026-12-22: a new one rings the student's bell.
 */
exports.onAssignmentWritten = onDocumentWritten(`${EXERCISE_ASSIGNMENTS}/{id}`,
    async (event) => {
      const before = event.data && event.data.before.exists ? event.data.before.data() || {} : null;
      const after = event.data && event.data.after.exists ? event.data.after.data() || {} : null;
      if (before && after && progress.onlyStampChanged(before, after)) return;
      if (!before && after) {
        try {
          await noticeAssignment(after, Date.parse(event.time) || Date.now());
        } catch (err) {
          logger.error(`homework notice ${event.params.id}`, err);
        }
      }
      await safeRefresh(studentIdOfEvent(event), "assignment");
    });

exports.onLessonProgressWritten = onDocumentWritten(`${STUDENT_PROGRESS}/{id}`,
    async (event) => safeRefresh(studentIdOfEvent(event), "lesson"));

/** Admin: rebuild every active student's summary (once after the deploy). */
exports.rebuildProgressSummaries = onCall({timeoutSeconds: 540}, async (request) => {
  const {uid, profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins rebuild the summaries.");
  }
  const ids = await activeStudentIds();
  let done = 0;
  for (const id of ids) {
    try {
      await refreshProgressSummary(id);
      done += 1;
    } catch (err) {
      logger.error(`rebuildProgressSummaries: ${id}`, err);
    }
  }
  const cleaned = await cleanDeletedStudents();
  await writeAudit({action: "progress.rebuild", actorId: uid, actorName: latinName(profile),
    targetType: "progress_summary", targetId: "all", detail: `${done} of ${ids.length}` +
      (cleaned ? ` · ${cleaned} deleted accounts cleaned` : "")});
  return {students: ids.length, rebuilt: done, cleaned};
});
