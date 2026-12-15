"use strict";

// Review 2026-12-09: Cloud Functions for exercises, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  BANK_SHEETS,
  EXERCISES,
  EXERCISE_ATTEMPTS,
  EXERCISE_RESULTS,
  FieldValue,
  HttpsError,
  LEVEL_PATHS,
  MARKING_ITEMS,
  NOTIFICATIONS,
  QUESTION_BANK,
  Timestamp,
  USERS,
  db,
  isLate,
  latinName,
  listIndex,
  loadAssignedPackage,
  loadPackageItems,
  logger,
  marking,
  millisOf,
  onCall,
  onDocumentCreated,
  onDocumentWritten,
  play,
  promo,
  reindexExercise,
  reindexSheet,
  remainingSecondsOf,
  requireCaller,
  sheetDocData,
  syncPromotion,
  timeLimitSeconds,
} = require("../shared");

/**
 * Fan out grading notifications when a student submits an exercise.
 *
 * Students can't write to `notifications` (staff-only), so the client-side
 * write fails — this trigger owns it. Notifies the student's teacher and echoes
 * the score back to the student.
 */
exports.onExerciseResultCreated = onDocumentCreated(
  `${EXERCISE_RESULTS}/{resultId}`,
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const result = snap.data() || {};
    const studentId = result.studentId;
    if (!studentId) return;
    const score = typeof result.score === "number" ? result.score : 0;
    // Build 2A: some answers wait for a teacher; the score is not final yet.
    const pending = result.status === "pending_marking";

    let studentName = "A student";
    let teacherId = null;
    try {
      const studentSnap = await db.collection(USERS).doc(studentId).get();
      if (studentSnap.exists) {
        const s = studentSnap.data() || {};
        studentName = s.nameIndonesian || s.name || studentName;
        teacherId = s.teacherId || null;
      }
    } catch (err) {
      logger.warn("onExerciseResultCreated: failed to load student", err);
    }

    let exerciseTitle = "an exercise";
    if (result.exerciseId) {
      try {
        const exSnap =
          await db.collection(EXERCISES).doc(result.exerciseId).get();
        if (exSnap.exists) {
          exerciseTitle = (exSnap.data() || {}).title || exerciseTitle;
        }
      } catch (err) {
        logger.warn("onExerciseResultCreated: failed to load exercise", err);
      }
    }

    const now = FieldValue.serverTimestamp();
    const batch = db.batch();

    const teacherNotification = {
      kind: "grading",
      title: "Practice submitted",
      body: pending ?
        `${studentName} finished ${exerciseTitle}; answers wait for your marking.` :
        `${studentName} scored ${score}% on ${exerciseTitle}.`,
      forRole: "teacher",
      userId: "",
      targetRoute: "/teacher",
      read: false,
      createdAt: now,
    };
    // Owner 2026-12-15 (no fixed teacher per student): answers to mark go to
    // every teacher; a plain score goes to the student's old teacher only if
    // one is still set.
    if (teacherId && !pending) {
      teacherNotification.userId = teacherId;
    }
    batch.set(db.collection(NOTIFICATIONS).doc(), teacherNotification);

    batch.set(db.collection(NOTIFICATIONS).doc(), {
      kind: "grading",
      title: pending ? "Waiting for marking" : "Score recorded",
      body: pending ?
        `Your teacher will mark some answers of ${exerciseTitle}.` :
        `You scored ${score}% on ${exerciseTitle}.`,
      forRole: "student",
      userId: studentId,
      targetRoute: "/student",
      read: false,
      createdAt: now,
    });

    await batch.commit();
  },
);

exports.startExercise = onCall(async (request) => {
  const {uid} = await requireCaller(request);
  const data = request.data || {};
  const exerciseId = String(data.exerciseId || "").trim();
  const exercise = await loadAssignedPackage(exerciseId, uid);
  const items = await loadPackageItems(exercise);
  const category = play.packageCategory(items);
  // Owner decision 2026-11-16: HSK simulations run only through test codes
  // (the supervised test track); exam packages stay as they are.
  if (category === "hsk_simulation") {
    throw new HttpsError("failed-precondition",
        "HSK simulations are taken in Tests: ask your teacher for a token.",
        {reason: "hsk-simulation-in-tests"});
  }
  const oneAttempt = play.isOneAttempt(category);
  const limitSeconds = timeLimitSeconds(exercise);
  const attemptRef = db.collection(EXERCISE_ATTEMPTS).doc(`${exerciseId}_${uid}`);
  const meta = {
    exerciseId,
    title: exercise.title || "",
    instructions: exercise.instructions || "",
    category,
    oneAttempt,
    timeLimitMinutes: limitSeconds ? Math.round(limitSeconds / 60) : null,
    questionCount: items.length,
  };

  // `peek`: what the player shows before the student starts (exams show a
  // start screen first, so the clock does not run while they read it).
  if (data.peek === true) {
    const snap = oneAttempt ? await attemptRef.get() : null;
    const attempt = snap && snap.exists ? snap.data() || {} : null;
    // Build 9D: the earlier attempts, for the start screen.
    let attempts = [];
    if (oneAttempt) {
      const done = await db.collection(EXERCISE_RESULTS)
          .where("studentId", "==", uid)
          .where("exerciseId", "==", exerciseId)
          .get();
      attempts = play.attemptHistory(done.docs.map((d) => {
        const r = d.data() || {};
        return {...r, submittedAtMs: millisOf(r.submittedAt)};
      }));
    }
    return {
      ...meta,
      started: attempt !== null,
      finished: !!(attempt && attempt.finishedAt),
      attemptNo: attempt ? Math.max(1, Number(attempt.attemptNo) || 1) : 0,
      attempts,
      remainingSeconds: attempt && !attempt.finishedAt ?
        remainingSecondsOf(attempt, limitSeconds) : null,
    };
  }

  let remainingSeconds = null;
  let attemptNo = null;
  if (oneAttempt) {
    // Timed exam: the first start writes the attempt with the server time;
    // a reload resumes the same clock. Build 9D: a finished attempt is not
    // reopened, but the student may start a new, numbered one
    // (`newAttempt: true`), each with its own clock; one open at a time.
    const attempt = await db.runTransaction(async (tx) => {
      const snap = await tx.get(attemptRef);
      const existing = snap.exists ? snap.data() || {} : null;
      const plan = play.attemptPlan(existing, data.newAttempt === true);
      if (plan.action === "resume") return {...existing, attemptNo: plan.attemptNo};
      if (plan.action === "refuse") {
        throw new HttpsError(
            "failed-precondition", "This attempt is finished. Start a new attempt.",
            {reason: "already-attempted", attemptNo: plan.attemptNo},
        );
      }
      const fresh = {
        studentId: uid,
        exerciseId,
        category,
        attemptNo: plan.attemptNo,
        startedAt: FieldValue.serverTimestamp(),
        ...(limitSeconds ? {timeLimitSeconds: limitSeconds} : {}),
      };
      // A full set: the finish marks of the attempt before are cleared.
      tx.set(attemptRef, fresh);
      return {...fresh, startedAt: Timestamp.now()};
    });
    remainingSeconds = remainingSecondsOf(attempt, limitSeconds);
    attemptNo = attempt.attemptNo;
  }

  return {
    ...meta,
    questions: play.shareContext(items.map(play.stripQuestion)),
    remainingSeconds,
    attemptNo,
  };
});

exports.checkExerciseAnswer = onCall(async (request) => {
  const {uid} = await requireCaller(request);
  const data = request.data || {};
  const exerciseId = String(data.exerciseId || "").trim();
  const questionId = String(data.questionId || "").trim();
  if (!questionId) {
    throw new HttpsError("invalid-argument", "questionId is required.");
  }
  const exercise = await loadAssignedPackage(exerciseId, uid);
  const items = await loadPackageItems(exercise);
  // Never a key oracle for a one-attempt exam.
  if (play.isOneAttempt(play.packageCategory(items))) {
    throw new HttpsError(
        "permission-denied", "Exams are checked only when you submit.",
    );
  }
  const item = items.find((it) => it.id === questionId);
  if (!item) {
    throw new HttpsError("not-found", "This question is not in the exercise.");
  }
  return play.checkAnswer(item, data.answer || {});
});

exports.finishExercise = onCall(async (request) => {
  const {uid, profile} = await requireCaller(request);
  const data = request.data || {};
  const exerciseId = String(data.exerciseId || "").trim();
  const exercise = await loadAssignedPackage(exerciseId, uid);
  const items = await loadPackageItems(exercise);
  const answers = data.answers && typeof data.answers === "object" ?
    data.answers : {};
  // Type of exercise follows the first worksheet of the package.
  const category = play.packageCategory(items);
  if (category === "hsk_simulation") {
    throw new HttpsError("failed-precondition",
        "HSK simulations are taken in Tests: ask your teacher for a token.",
        {reason: "hsk-simulation-in-tests"});
  }
  const oneAttempt = play.isOneAttempt(category);
  const limitSeconds = timeLimitSeconds(exercise);

  // One attempt: close it (no second submit) and apply the server clock.
  let late = false;
  let attemptNo = null;
  if (oneAttempt) {
    const attemptRef =
      db.collection(EXERCISE_ATTEMPTS).doc(`${exerciseId}_${uid}`);
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(attemptRef);
      if (!snap.exists) {
        throw new HttpsError(
            "failed-precondition", "Start the exam first.",
            {reason: "not-started"},
        );
      }
      const attempt = snap.data() || {};
      if (attempt.finishedAt) {
        throw new HttpsError(
            "failed-precondition", "This exam allows one attempt.",
            {reason: "already-attempted"},
        );
      }
      late = isLate(attempt, limitSeconds);
      attemptNo = Math.max(1, Number(attempt.attemptNo) || 1);
      tx.update(attemptRef, {
        finishedAt: FieldValue.serverTimestamp(),
        ...(late ? {late: true} : {}),
      });
    });
  }

  const scored = play.scoreAttempt(items, answers);
  // Answers that arrive after the clock (plus grace) are not counted; the
  // review is still returned so the student sees the keys.
  const result = late ?
    {
      score: 0, correct: 0, total: scored.total, review: scored.review,
      earned: 0, possible: scored.possible, open: 0,
      points: Object.fromEntries(Object.entries(scored.points).map(
          ([id, p]) => [id, {...p, earned: 0, review: false}])),
      bySkill: Object.fromEntries(Object.entries(scored.bySkill).map(
          ([skill, b]) => [skill, {correct: 0, total: b.total}])),
    } :
    scored;
  // Seconds the student spent, as measured by the app (shown in the
  // student's exercise history; the time limit is enforced above).
  const duration = Number(data.durationSeconds);
  const durationSeconds = Number.isFinite(duration) && duration > 0 ?
    Math.min(Math.round(duration), 24 * 3600) : null;
  // Build 2A: answers a teacher must look at go to the marking queue (the
  // package's teacher and the student's teacher see them); the result
  // stays "pending_marking" until they are marked.
  const status = result.open > 0 ? "pending_marking" : "final";
  const resultRef = db.collection(EXERCISE_RESULTS).doc();
  const batch = db.batch();
  batch.set(resultRef, {
    studentId: uid,
    exerciseId,
    exerciseTitle: exercise.title || "",
    category,
    score: result.score,
    correct: result.correct,
    total: result.total,
    earned: result.earned,
    possible: result.possible,
    points: result.points,
    status,
    openMarking: result.open,
    bySkill: result.bySkill,
    ...(durationSeconds === null ? {} : {durationSeconds}),
    ...(late ? {late: true} : {}),
    ...(attemptNo === null ? {} : {attemptNo}),
    scoredBy: "server",
    submittedAt: FieldValue.serverTimestamp(),
  });
  if (!late) {
    // Owner 2026-12-15 (no fixed teacher per student): the queue is shared; the
    // package's author is kept for the record.
    const teacherIds = marking.teacherIdsFor(exercise.teacherId);
    const queue = marking.queueItems(items, answers, result.points, {
      source: "package",
      resultId: resultRef.id,
      exerciseId,
      title: exercise.title || "",
      studentId: uid,
      studentName: latinName(profile),
      teacherIds,
      createdAt: FieldValue.serverTimestamp(),
    });
    for (const q of queue) {
      batch.set(db.collection(MARKING_ITEMS).doc(`${resultRef.id}_${q.questionId}`), q.data);
    }
  }
  await batch.commit();
  return {...result, late, status, resultId: resultRef.id, attemptNo};
});

exports.onExerciseResultForPath = onDocumentWritten(`${EXERCISE_RESULTS}/{resultId}`,
    async (event) => {
      const after = event.data && event.data.after.exists ? event.data.after.data() : null;
      const before = event.data && event.data.before.exists ? event.data.before.data() : null;
      const r = after || before;
      if (!r || !r.studentId) return;
      const levelKey = promo.levelKeyOf((await db.collection(USERS).doc(r.studentId).get())
          .get("level"));
      if (!levelKey) return;
      const pathSnap = await db.collection(LEVEL_PATHS).doc(levelKey).get();
      if (!pathSnap.exists || !((pathSnap.data() || {}).items || []).length) return;
      await syncPromotion(r.studentId);
    });

exports.onLevelPathWritten = onDocumentWritten(`${LEVEL_PATHS}/{levelKey}`, async (event) => {
  const key = event.params.levelKey;
  const students = await db.collection(USERS).where("role", "==", "student")
      .where("level", "==", `HSK ${key}`).get();
  for (const d of students.docs) {
    try {
      await syncPromotion(d.id);
    } catch (err) {
      logger.warn(`level path resync ${d.id}: ${err.message}`);
    }
  }
});

exports.onQuestionBankIndexed = onDocumentWritten(`${QUESTION_BANK}/{id}`, async (event) => {
  const before = event.data && event.data.before.exists ?
    {id: event.params.id, ...(event.data.before.data() || {})} : null;
  const after = event.data && event.data.after.exists ?
    {id: event.params.id, ...(event.data.after.data() || {})} : null;
  const keyBefore = before ? listIndex.sheetKeyOf(before) : undefined;
  const keyAfter = after ? listIndex.sheetKeyOf(after) : undefined;
  const jobs = [];
  if (keyAfter !== undefined) jobs.push([keyAfter, keyAfter ? null : after]);
  if (keyBefore !== undefined && keyBefore !== keyAfter) {
    // Left its sheet, or a stand-alone question joined a sheet / was removed.
    jobs.push([keyBefore, keyBefore ? null : {id: event.params.id, gone: true}]);
  }
  for (const [key, item] of jobs) {
    try {
      if (!key && item && item.gone) {
        await db.collection(BANK_SHEETS).doc(listIndex.sheetDocId(null, item.id)).delete();
        continue;
      }
      const r = await reindexSheet(key, item);
      if (key && r.changedCategory) {
        const ex = await db.collection(EXERCISES).where("bankSheets", "array-contains", key).get();
        for (const d of ex.docs) await reindexExercise(d.ref, d.data());
      }
    } catch (err) {
      logger.error(`bank index ${key || event.params.id}`, err);
    }
  }
});

exports.onExerciseListIndex = onDocumentWritten(`${EXERCISES}/{id}`, async (event) => {
  if (!event.data || !event.data.after.exists) return;
  try {
    await reindexExercise(event.data.after.ref, event.data.after.data());
  } catch (err) {
    logger.error(`exercise index ${event.params.id}`, err);
  }
});

/** Admin: builds the worksheet index and the package list fields (once). */
exports.rebuildListIndexes = onCall({timeoutSeconds: 540, memory: "1GiB"}, async (request) => {
  const {profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins rebuild the list indexes.");
  }
  const bank = await db.collection(QUESTION_BANK).get();
  const groups = new Map();
  for (const d of bank.docs) {
    const item = {id: d.id, ...(d.data() || {})};
    const key = listIndex.sheetKeyOf(item);
    const id = listIndex.sheetDocId(key, d.id);
    if (!groups.has(id)) groups.set(id, {key, items: []});
    groups.get(id).items.push(item);
  }
  const existing = await db.collection(BANK_SHEETS).select().get();
  let writer = db.batch();
  let n = 0;
  const flush = async (force) => {
    if (n >= 300 || (force && n)) {
      await writer.commit();
      writer = db.batch();
      n = 0;
    }
  };
  for (const [id, g] of groups) {
    writer.set(db.collection(BANK_SHEETS).doc(id), sheetDocData(listIndex.sheetSummaryOf(g.key, g.items)));
    n += 1;
    await flush(false);
  }
  let removed = 0;
  for (const d of existing.docs) {
    if (groups.has(d.id)) continue;
    writer.delete(d.ref);
    removed += 1;
    n += 1;
    await flush(false);
  }
  await flush(true);
  const exercises = await db.collection(EXERCISES).get();
  let indexed = 0;
  for (const d of exercises.docs) {
    if (await reindexExercise(d.ref, d.data())) indexed += 1;
  }
  return {sheets: groups.size, removed, exercises: exercises.size, indexed};
});
