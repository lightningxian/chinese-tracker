"use strict";

// Review 2026-12-09: Cloud Functions for exercises, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  BANK_SHEETS,
  EXERCISES,
  EXERCISE_ANSWERS,
  EXERCISE_ASSIGNMENTS,
  EXERCISE_ATTEMPTS,
  EXERCISE_MISTAKES,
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
  isActiveTeacher,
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
const {
  docIdArg,
  noticePublished,
  reviewExtras,
  storedAttempt,
  storedFigures,
  writeMistakes,
} = require("../exercise_data");
const mistakes = require("../mistakes");
const {rebuildRosters} = require("../rosters");

/**
 * The one teacher who hears that [studentId] handed in [exerciseId]: who
 * assigned it, else the package's author; "" when neither is a teacher (no
 * fixed teacher per student since 2026-12-15).
 */
async function teacherToTell(exerciseId, studentId, authorId) {
  const assignment = await db.collection(EXERCISE_ASSIGNMENTS)
      .doc(`${exerciseId}_${studentId}`).get();
  for (const id of [(assignment.data() || {}).teacherId, authorId]) {
    if (await isActiveTeacher(id)) return id;
  }
  return "";
}

/**
 * Fan out grading notifications when a student submits an exercise.
 *
 * Students can't write to `notifications` (staff-only), so the client-side
 * write fails — this trigger owns it. Echoes the score back to the student;
 * all teachers hear of it when answers wait for marking, else only
 * [teacherToTell]. Owner 2026-12-22: plain scores used to ring every
 * teacher's bell.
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

    let studentName = "";
    try {
      const studentSnap = await db.collection(USERS).doc(studentId).get();
      if (studentSnap.exists) {
        const s = studentSnap.data() || {};
        studentName = s.nameIndonesian || s.name || "";
      }
    } catch (err) {
      logger.warn("onExerciseResultCreated: failed to load student", err);
    }

    let title = "";
    let teacherId = "";
    if (result.exerciseId) {
      try {
        const exercise =
          (await db.collection(EXERCISES).doc(result.exerciseId).get()).data() || {};
        title = exercise.title || "";
        if (!pending) {
          teacherId = await teacherToTell(result.exerciseId, studentId, exercise.teacherId);
        }
      } catch (err) {
        logger.warn("onExerciseResultCreated: failed to load exercise", err);
      }
    }
    const en = {student: studentName || "A student", exercise: title || "an exercise"};
    const id = {student: studentName || "Seorang murid", exercise: title || "sebuah latihan"};

    const now = FieldValue.serverTimestamp();
    const batch = db.batch();

    if (pending || teacherId) {
      batch.set(db.collection(NOTIFICATIONS).doc(), {
        kind: "grading",
        title: "Practice submitted",
        body: pending ?
          `${en.student} finished ${en.exercise}; answers wait for your marking.` :
          `${en.student} scored ${score}% on ${en.exercise}.`,
        titleId: "Latihan dikumpulkan",
        bodyId: pending ?
          `${id.student} selesai mengerjakan ${id.exercise}; ada jawaban yang perlu dinilai.` :
          `${id.student} mendapat nilai ${score}% untuk ${id.exercise}.`,
        forRole: "teacher",
        userId: pending ? "" : teacherId,
        targetRoute: pending ? "/teacher/tests/marking" : "/teacher",
        read: false,
        createdAt: now,
      });
    }

    batch.set(db.collection(NOTIFICATIONS).doc(), {
      kind: "grading",
      title: pending ? "Waiting for marking" : "Score recorded",
      body: pending ?
        `Your teacher will mark some answers of ${en.exercise}.` :
        `You scored ${score}% on ${en.exercise}.`,
      titleId: pending ? "Menunggu penilaian" : "Nilai tersimpan",
      bodyId: pending ?
        `Guru akan menilai beberapa jawaban dari ${id.exercise}.` :
        `Nilai Anda ${score}% untuk ${id.exercise}.`,
      forRole: "student",
      userId: studentId,
      targetRoute: `/student/exercise-result/${event.params.resultId}`,
      read: false,
      createdAt: now,
    });

    await batch.commit();
  },
);

exports.startExercise = onCall(async (request) => {
  const {uid, preview, sample} = await requireCaller(request, {preview: ["student"]});
  const data = request.data || {};
  const exerciseId = String(data.exerciseId || "").trim();
  const exercise = await loadAssignedPackage(exerciseId, uid, {sample});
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
  if (oneAttempt && preview) {
    // Owner 2026-12-22: a preview starts no attempt; the clock is only shown.
    remainingSeconds = limitSeconds;
    attemptNo = 1;
  } else if (oneAttempt) {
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

/**
 * Scores a whole attempt, saves it and returns the review. `submitId` (the
 * app makes one per attempt, 2026-12-22) names the result, so a repeated
 * send finds the saved result and returns it again (refused as `attempt-open`
 * while a newer attempt of the exam runs); apps from before then send none
 * and get a random id.
 */
exports.finishExercise = onCall(async (request) => {
  const {uid, profile, preview, sample} = await requireCaller(request, {preview: ["student"]});
  const data = request.data || {};
  const exerciseId = docIdArg(data.exerciseId, "exerciseId");
  const submitId = String(data.submitId || "");
  if (submitId && !/^[A-Za-z0-9_-]{8,64}$/.test(submitId)) {
    throw new HttpsError("invalid-argument", "submitId is not valid.");
  }
  const results = db.collection(EXERCISE_RESULTS);
  const resultRef = submitId ? results.doc(`${exerciseId}_${uid}_${submitId}`) : results.doc();
  const attemptRef = db.collection(EXERCISE_ATTEMPTS).doc(`${exerciseId}_${uid}`);
  const savedPayload = async () => {
    const result = (await resultRef.get()).data() || {};
    // The attempt of a saved exam result is closed (one transaction below), so
    // an open one is a newer attempt: it stays open and no key is sent.
    if (play.isOneAttempt(result.category)) {
      const attempt = await attemptRef.get();
      if (attempt.exists && !(attempt.data() || {}).finishedAt) {
        throw new HttpsError("failed-precondition", "Finish the attempt that is open first.",
            {reason: "attempt-open"});
      }
    }
    const {review, transcripts, words} =
      await storedAttempt(resultRef.id, result, profile.level);
    return {...storedFigures(result), points: result.points || {}, review,
      resultId: resultRef.id, transcripts, words};
  };
  if (!preview && submitId && (await resultRef.get()).exists) return savedPayload();

  const exercise = await loadAssignedPackage(exerciseId, uid, {sample});
  const items = await loadPackageItems(exercise);
  const answers = play.cleanAnswers(items, data.answers);
  // Type of exercise follows the first worksheet of the package.
  const category = play.packageCategory(items);
  if (category === "hsk_simulation") {
    throw new HttpsError("failed-precondition",
        "HSK simulations are taken in Tests: ask your teacher for a token.",
        {reason: "hsk-simulation-in-tests"});
  }
  const oneAttempt = play.isOneAttempt(category);
  const limitSeconds = timeLimitSeconds(exercise);
  // Owner 2026-12-22: a question that still needs its key is not counted.
  const scored = play.scoreAttempt(items, answers, {skipNoKey: true});
  if (preview) {
    // Owner 2026-12-22: marked with the full review, and nothing is kept: no
    // result, answers, marking queue, mistakes or attempt. Stay above every
    // write of this function.
    return {...scored, late: false, status: scored.open > 0 ? "pending_marking" : "final",
      resultId: "", attemptNo: oneAttempt ? 1 : null,
      ...(await reviewExtras(items, scored.review, profile.level))};
  }
  // Seconds the student spent, as measured by the app (shown in the
  // student's exercise history; the time limit is enforced below).
  const duration = Number(data.durationSeconds);
  const durationSeconds = Number.isFinite(duration) && duration > 0 ?
    Math.min(Math.round(duration), 24 * 3600) : null;

  // One transaction: a one-attempt exam is closed, the result, the answers
  // and the marking queue are saved and the mistakes move, or none of it.
  const mistakesRef = db.collection(EXERCISE_MISTAKES).doc(uid);
  const saved = await db.runTransaction(async (tx) => {
    const [existing, attemptSnap, mistakesSnap] = await Promise.all([
      tx.get(resultRef),
      oneAttempt ? tx.get(attemptRef) : null,
      oneAttempt ? null : tx.get(mistakesRef),
    ]);
    if (existing.exists) return null; // the same attempt, sent twice at once
    let late = false;
    let attemptNo = null;
    if (oneAttempt) {
      if (!attemptSnap.exists) {
        throw new HttpsError(
            "failed-precondition", "Start the exam first.",
            {reason: "not-started"},
        );
      }
      const attempt = attemptSnap.data() || {};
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
    }
    // Answers that arrive after the clock (plus grace) are not counted; the
    // review is still returned so the student sees the keys.
    const result = late ? play.zeroed(scored) : scored;
    // Build 2A: answers a teacher must look at go to the marking queue; the
    // result stays "pending_marking" until they are marked.
    const status = result.open > 0 ? "pending_marking" : "final";
    tx.set(resultRef, {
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
    // The review can be opened again later with the keys of today
    // (getExerciseReview); no client reads this document.
    const keyed = scored.review.filter((r) => !r.noKey);
    tx.set(db.collection(EXERCISE_ANSWERS).doc(resultRef.id), {
      studentId: uid,
      exerciseId,
      questionIds: items.map((it) => it.id),
      answers,
      keys: Object.fromEntries(keyed.map((r) => [r.questionId, r.correctAnswer])),
      // A late attempt has 0 points everywhere; its review does not.
      ...(late ? {credits: Object.fromEntries(keyed.map((r) => [r.questionId, r.credit]))} : {}),
      createdAt: FieldValue.serverTimestamp(),
    });
    if (!late) {
      // Owner 2026-12-15 (no fixed teacher per student): the queue is shared;
      // the package's author is kept for the record.
      const queue = marking.queueItems(items, answers, result.points, {
        source: "package",
        resultId: resultRef.id,
        exerciseId,
        title: exercise.title || "",
        studentId: uid,
        studentName: latinName(profile),
        studentNameChinese: String(profile.nameChinese || "").trim(),
        teacherIds: marking.teacherIdsFor(exercise.teacherId),
        createdAt: FieldValue.serverTimestamp(),
      });
      for (const q of queue) {
        tx.set(db.collection(MARKING_ITEMS).doc(`${resultRef.id}_${q.questionId}`), q.data);
      }
    }
    if (!oneAttempt) {
      writeMistakes(tx, uid, mistakesSnap,
          mistakes.outcomesOf(items, scored.review, () => exerciseId), Date.now());
    }
    return {...result, late, status, resultId: resultRef.id, attemptNo};
  });
  if (!saved) return savedPayload();
  return {...saved, ...(await reviewExtras(items, saved.review, profile.level))};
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
  // Owner 2026-12-22: an assigned draft that is published now rings the bell.
  const before = event.data.before.exists ? event.data.before.data() || {} : null;
  const after = event.data.after.data() || {};
  if (before && before.isPublished === false && after.isPublished !== false) {
    try {
      await noticePublished(event.params.id, after, Date.parse(event.time) || Date.now());
    } catch (err) {
      logger.error(`homework notices ${event.params.id}`, err);
    }
  }
  try {
    await reindexExercise(event.data.after.ref, event.data.after.data());
  } catch (err) {
    logger.error(`exercise index ${event.params.id}`, err);
  }
});

/** Admin: builds the worksheet index, the package list fields and the class
 * name lists (once). */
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
  // 2026-12-25: the name lists of the classes from 14 days ago on.
  const rosters = await rebuildRosters(db);
  return {sheets: groups.size, removed, exercises: exercises.size, indexed,
    rosters: rosters.classes};
});
