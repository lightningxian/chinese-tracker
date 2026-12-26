"use strict";

// Review 2026-12-09: Cloud Functions for tests, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  EXERCISE_MISTAKES,
  EXERCISE_RESULTS,
  FieldValue,
  HttpsError,
  LATE_GRACE_SECONDS,
  LEVEL_PROMOTIONS,
  MARKING_ITEMS,
  PLACEMENT_CONTACTS,
  NOTIFICATIONS,
  PROMOTION_PROGRESS,
  SUBMIT_WAIT_MS,
  TEST_ATTEMPTS,
  TEST_RESULTS,
  TEST_SESSIONS,
  Timestamp,
  USERS,
  advanceExpiredParts,
  assertNotTokenBlocked,
  crypto,
  currentSitting,
  db,
  finishSession,
  latinName,
  loadTestCode,
  loadTestParts,
  logger,
  markCountingSittings,
  marking,
  millisOf,
  onCall,
  onDocumentWritten,
  scheduledJob,
  partEndsAt,
  partPayload,
  placement,
  play,
  promo,
  promotionMinCodes,
  recordWrongToken,
  recordingOf,
  requireCaller,
  requireStaff,
  requireStudent,
  safeRefresh,
  sessionForToken,
  sittingId,
  syncLeaderboardEntry,
  syncPlacement,
  syncPromotion,
  testFacts,
  tests,
  writeAudit,
  writeTestResult,
} = require("../shared");
const mistakes = require("../mistakes");
const {needsAnswer} = require("../list_index");

/**
 * Staff: open a supervised session for a test code (→ token, 15-minute
 * join window), or with `sessionId` give an open session a new token, which
 * also extends its join window.
 */
exports.openTestSession = onCall(async (request) => {
  const {uid, profile} = await requireStaff(request);
  const data = request.data || {};
  const sessionId = String(data.sessionId || "").trim();
  const now = Date.now();
  const joinUntil = Timestamp.fromMillis(now + tests.JOIN_WINDOW_SECONDS * 1000);

  const freshToken = async () => {
    for (let i = 0; i < 8; i++) {
      const token = tests.makeToken((max) => crypto.randomInt(max));
      if (!(await sessionForToken(token))) return token;
    }
    throw new HttpsError("unavailable", "Could not make a token. Try again.");
  };

  if (sessionId) {
    const ref = db.collection(TEST_SESSIONS).doc(sessionId);
    const snap = await ref.get();
    if (!snap.exists) throw new HttpsError("not-found", "Session not found.");
    const s = snap.data() || {};
    if (profile.role !== "admin" && s.openedBy !== uid) {
      throw new HttpsError("permission-denied", "This is another teacher's session.");
    }
    if (s.status !== "open") {
      throw new HttpsError("failed-precondition", "This session is closed.");
    }
    const token = await freshToken();
    await ref.update({token, joinUntil, tokenCount: FieldValue.increment(1)});
    return {sessionId, token, joinUntilMillis: joinUntil.toMillis()};
  }

  const {id: codeId, code, format} = await loadTestCode(data.codeId);
  if (code.active === false) {
    throw new HttpsError("failed-precondition", "This test code is not active.");
  }
  if (!format.parts.length) {
    throw new HttpsError("failed-precondition", "This test code has no parts.");
  }
  // Review 2026-12-26: the app does not make a code for a worksheet without all
  // its answers, but an answer may have gone since, and old codes were never
  // checked. A session already open is not stopped.
  const missing = (await loadTestParts(code, format)).flat().filter(needsAnswer).length;
  if (missing) {
    throw new HttpsError("failed-precondition",
        `The worksheet of this code still has ${missing} questions without an answer.`,
        {reason: "no-answers", missing});
  }
  // Owner decision 2026-11-16: the teacher chooses per session. true = a
  // clock per part (as planned); false = one clock for the whole paper.
  const partClocks = data.partClocks !== false;
  // Build 3: a placement session (any code; a placement code always is one).
  const placement = data.placement === true || code.placement === true;
  const token = await freshToken();
  const ref = db.collection(TEST_SESSIONS).doc();
  await ref.set({
    codeId,
    code: code.code || codeId,
    family: code.family || "",
    level: code.level || "",
    levelKey: code.levelKey || "",
    partClocks,
    placement,
    // Visitors (no account) may join only a placement code's session.
    visitorsAllowed: code.placement === true,
    token,
    joinUntil,
    openedBy: uid,
    openedByName: latinName(profile),
    status: "open",
    tokenCount: 1,
    createdAt: FieldValue.serverTimestamp(),
  });
  await writeAudit({action: "test.session.open", actorId: uid,
    actorName: latinName(profile), targetType: "test_session", targetId: ref.id,
    detail: placement ? `${codeId} (placement)` : codeId});
  return {sessionId: ref.id, token, joinUntilMillis: joinUntil.toMillis(), placement};
});

/**
 * Student: start (or resume) a supervised test.
 * - `{token, peek: true}`: the start-screen facts only.
 * - `{token}`: joins within the join window, creates the attempt and opens
 *   part 1 (an unfinished attempt for the same code resumes instead).
 * - `{codeId}`: resumes the student's own unfinished attempt (after a
 *   reload), without a token.
 * Returns the open part's questions without keys, the seconds left in the
 * part and the elapsed seconds of the recording.
 */
exports.startTest = onCall(async (request) => {
  const {uid, profile} = await requireStudent(request);
  const data = request.data || {};
  const nowMs = Date.now();

  let codeId;
  let sessionRef = null;
  let session = null;
  if (data.codeId && !data.token) {
    codeId = tests.normalizeTestCode(data.codeId);
  } else {
    await assertNotTokenBlocked(uid);
    const token = tests.normalizeToken(data.token);
    const found = token ? await sessionForToken(token) : null;
    if (!found) {
      await recordWrongToken(uid);
      throw new HttpsError("not-found", "This token is not valid.", {reason: "bad-token"});
    }
    codeId = found.session.codeId;
    sessionRef = db.collection(TEST_SESSIONS).doc(found.id);
    session = found.session;
  }

  const {code, format} = await loadTestCode(codeId);
  const cur = await currentSitting(codeId, uid);
  const existing = cur.data;
  // Build 9D (owner 2026-11-26): a finished student may sit the code again,
  // only in a new session opened by staff (a new token). The first valid
  // sitting counts; this one is a practice repeat.
  const newSitting = !!(existing && existing.finishedAt && session &&
    sessionRef.id !== existing.sessionId);
  if (existing && existing.finishedAt && !newSitting) {
    throw new HttpsError("failed-precondition", "You have already sat this test.",
        {reason: "already-attempted", codeId});
  }
  const fresh = !existing || newSitting;
  if (fresh && !session) {
    throw new HttpsError("not-found", "Type the token from your teacher.",
        {reason: "no-attempt"});
  }
  if (fresh && millisOf(session.joinUntil) < nowMs) {
    throw new HttpsError("deadline-exceeded",
        "The time to join has ended. Ask for a new token.", {reason: "join-closed"});
  }
  if (fresh && code.active === false) {
    throw new HttpsError("failed-precondition", "This test code is not active.");
  }

  const partClocks = !fresh ?
    existing.partClocks !== false : session.partClocks !== false;
  const placement = !fresh ? existing.placement === true : session.placement === true;
  const facts = testFacts(codeId, code, format, partClocks, placement);
  const nextSitting = newSitting ? cur.latest + 1 : (existing ? cur.latest : 1);
  if (data.peek === true) {
    return {...facts, started: !fresh, finished: false,
      sittingNo: nextSitting, repeat: nextSitting > 1};
  }

  const split = await loadTestParts(code, format);
  const out = await db.runTransaction(async (tx) => {
    const now = await currentSitting(codeId, uid, tx);
    let attemptId = now.id;
    let attemptRef = now.ref;
    let attempt = now.data;
    let sittingNo = now.latest;
    if (attempt && attempt.finishedAt) {
      if (!(sessionRef && sessionRef.id !== attempt.sessionId)) {
        throw new HttpsError("failed-precondition", "You have already sat this test.",
            {reason: "already-attempted", codeId});
      }
      sittingNo = now.latest + 1;
      attemptId = sittingId(codeId, uid, sittingNo);
      attemptRef = db.collection(TEST_ATTEMPTS).doc(attemptId);
      attempt = null;
      tx.update(now.headRef, {latestSitting: sittingNo});
    }
    if (!attempt) {
      const startedTs = Timestamp.fromMillis(nowMs);
      attempt = {
        codeId,
        studentId: uid,
        studentName: latinName(profile),
        studentNameChinese: String(profile.nameChinese || "").trim(),
        studentTeacherId: String(profile.teacherId || "").trim(),
        sessionId: sessionRef.id,
        openedBy: session.openedBy || "",
        supervisorName: session.openedByName || "",
        partClocks,
        placement,
        sittingNo,
        partIndex: 0,
        partCount: tests.clockFormat(format, partClocks).parts.length,
        partStartedAt: [startedTs],
        partEndsAt: partEndsAt(format, 0, startedTs, partClocks),
        answers: {},
        leftCount: 0,
        events: [],
        status: "in_progress",
        startedAt: startedTs,
      };
      tx.set(attemptRef, attempt);
      return {attempt, attemptId, finished: false};
    }
    const adv = advanceExpiredParts(attempt, format, nowMs);
    if (adv.finished) {
      const sSnap = attempt.sessionId ?
        await tx.get(db.collection(TEST_SESSIONS).doc(attempt.sessionId)) : null;
      const closed = {...attempt, partIndex: adv.partIndex};
      tx.update(attemptRef, {
        partIndex: adv.partIndex, partStartedAt: adv.partStartedAt,
        status: "finished", finishedAt: Timestamp.fromMillis(nowMs),
      });
      writeTestResult(tx, {attemptId, attempt: closed, codeId, code, format, split,
        session: sSnap && sSnap.exists ? sSnap.data() : null});
      return {attempt: closed, attemptId, finished: true};
    }
    if (adv.changed) {
      const startedTs = adv.partStartedAt[adv.partIndex];
      tx.update(attemptRef, {
        partIndex: adv.partIndex, partStartedAt: adv.partStartedAt,
        partEndsAt: partEndsAt(format, adv.partIndex, startedTs, attempt.partClocks),
      });
      attempt = {...attempt, partIndex: adv.partIndex, partStartedAt: adv.partStartedAt};
    }
    return {attempt, attemptId, finished: false};
  });

  if (out.finished) return {...facts, finished: true, resultId: out.attemptId};
  return {...facts, finished: false, attemptId: out.attemptId,
    sittingNo: Number(out.attempt.sittingNo) || 1,
    ...partPayload(split, format, out.attempt, Date.now())};
});

/**
 * Student: submit the open part. A part that is already closed is refused;
 * a submit later than the part clock plus the grace is stored as empty.
 * Opens the next part and returns it, or after the last part scores the
 * attempt and writes `test_results`.
 */
exports.submitTestPart = onCall(async (request) => {
  const {uid} = await requireStudent(request);
  const data = request.data || {};
  const {id: codeId, code, format} = await loadTestCode(data.codeId);
  const partIndex = Number(data.partIndex);
  if (!Number.isInteger(partIndex) || partIndex < 0) {
    throw new HttpsError("invalid-argument", "partIndex is required.");
  }
  const split = await loadTestParts(code, format);
  // Build 9D: the student's current sitting.
  const {id: attemptId, ref: attemptRef} = await currentSitting(codeId, uid);

  const out = await db.runTransaction(async (tx) => {
    const snap = await tx.get(attemptRef);
    if (!snap.exists) {
      throw new HttpsError("failed-precondition", "Start the test first.",
          {reason: "not-started"});
    }
    const attempt = snap.data() || {};
    if (attempt.finishedAt) {
      return {finished: true};
    }
    if (partIndex !== attempt.partIndex) {
      throw new HttpsError("failed-precondition", "This part is already closed.",
          {reason: "part-closed", partIndex: attempt.partIndex});
    }
    const sSnap = attempt.sessionId ?
      await tx.get(db.collection(TEST_SESSIONS).doc(attempt.sessionId)) : null;
    const partClocks = attempt.partClocks !== false;
    const clock = tests.clockFormat(format, partClocks);
    const nowMs = Date.now();
    const startedMs = millisOf((attempt.partStartedAt || [])[partIndex]);
    const late = tests.isPartLate(startedMs, tests.partSeconds(clock, partIndex),
        LATE_GRACE_SECONDS, nowMs);
    const answers = {...(attempt.answers || {})};
    if (partClocks) {
      answers[String(partIndex)] = late ? {} :
        tests.answersForPart(split[partIndex] || [], data.answers);
    } else {
      // One clock, one submit: the answers go to the part of each question.
      split.forEach((items, i) => {
        answers[String(i)] = late ? {} : tests.answersForPart(items, data.answers);
      });
    }
    const lateParts = late ?
      [...(attempt.lateParts || []), partIndex] : attempt.lateParts || [];
    const next = partIndex + 1;
    // The teacher ended the session (Build 2A): this part is kept and the
    // attempt finishes here, no next part opens.
    if (next >= clock.parts.length || attempt.submitRequested === true) {
      const closed = {...attempt, answers, partIndex: next};
      tx.update(attemptRef, {
        answers, partIndex: next, lateParts, status: "finished",
        finishedAt: Timestamp.fromMillis(nowMs),
      });
      writeTestResult(tx, {attemptId, attempt: closed, codeId, code, format, split,
        session: sSnap && sSnap.exists ? sSnap.data() : null});
      return {finished: true};
    }
    const startedTs = Timestamp.fromMillis(nowMs);
    const partStartedAt = [...(attempt.partStartedAt || [])];
    partStartedAt[next] = startedTs;
    tx.update(attemptRef, {
      answers, partIndex: next, partStartedAt, lateParts,
      partEndsAt: partEndsAt(format, next, startedTs, partClocks),
    });
    return {finished: false, attempt: {...attempt, answers, partIndex: next, partStartedAt}};
  });

  if (out.finished) return {finished: true, resultId: attemptId};
  return {
    ...testFacts(codeId, code, format, out.attempt.partClocks, out.attempt.placement),
    finished: false,
    attemptId,
    ...partPayload(split, format, out.attempt, Date.now()),
  };
});

/** Student: "left the page" / "came back", throttled to one per 2 seconds. */
exports.reportTestEvent = onCall(async (request) => {
  const {uid} = await requireStudent(request);
  const data = request.data || {};
  const type = data.type === "back" ? "back" : "left";
  const codeId = tests.normalizeTestCode(data.codeId);
  if (!codeId) throw new HttpsError("invalid-argument", "codeId is required.");
  const {ref} = await currentSitting(codeId, uid);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return {recorded: false};
    const a = snap.data() || {};
    if (a.finishedAt) return {recorded: false};
    const now = Date.now();
    const events = Array.isArray(a.events) ? a.events : [];
    const last = events[events.length - 1];
    if (last && last.type === type && now - Number(last.at || 0) < 2000) {
      return {recorded: false};
    }
    tx.update(ref, {
      events: tests.appendEvent(events, {type, at: now, part: a.partIndex}),
      ...(type === "left" ? {leftCount: FieldValue.increment(1)} : {}),
      lastEventAt: Timestamp.fromMillis(now),
    });
    return {recorded: true};
  });
});

/**
 * Staff: end the session for everyone. Every open attempt of the session
 * is finished and scored; parts never submitted count as empty.
 */
exports.closeTestSession = onCall({timeoutSeconds: 120}, async (request) => {
  const {uid, profile} = await requireStaff(request);
  const sessionId = String((request.data || {}).sessionId || "").trim();
  if (!sessionId) throw new HttpsError("invalid-argument", "sessionId is required.");
  const sSnap = await db.collection(TEST_SESSIONS).doc(sessionId).get();
  if (!sSnap.exists) throw new HttpsError("not-found", "Session not found.");
  const session = sSnap.data() || {};
  if (profile.role !== "admin" && session.openedBy !== uid) {
    throw new HttpsError("permission-denied", "This is another teacher's session.");
  }
  return finishSession(sessionId, {actorId: uid, actorName: latinName(profile),
    waitMs: SUBMIT_WAIT_MS});
});

/**
 * Build 2A: a session the teacher forgot to end closes itself once its last
 * possible end (join window + the paper's minutes + grace) is more than
 * 10 minutes past. Only then can the students open their review.
 */
exports.closeForgottenTestSessions = scheduledJob("closeForgottenTestSessions", "every 60 minutes", async () => {
  const snap = await db.collection(TEST_SESSIONS)
      .where("status", "in", ["open", "closing"]).get();
  const now = Date.now();
  let closed = 0;
  for (const doc of snap.docs) {
    const s = doc.data() || {};
    try {
      const {format} = await loadTestCode(s.codeId);
      const minutes = format.parts.reduce((sum, p) => sum + p.minutes, 0);
      const lastEnd = millisOf(s.joinUntil) +
        (minutes * 60 + LATE_GRACE_SECONDS) * 1000;
      if (now - lastEnd < 10 * 60 * 1000) continue;
      await finishSession(doc.id, {actorId: "system",
        actorName: "Hourly job", waitMs: 0});
      closed += 1;
    } catch (err) {
      logger.error(`closeForgottenTestSessions: ${doc.id}`, err);
    }
  }
  if (closed) logger.info(`closeForgottenTestSessions: closed ${closed}`);
});

/** Staff: mark a result invalid (with a reason) or valid again. */
exports.setTestResultValidity = onCall(async (request) => {
  const {uid, profile} = await requireStaff(request);
  const data = request.data || {};
  const resultId = String(data.resultId || "").trim();
  const valid = data.valid === true;
  const reason = String(data.reason || "").trim().slice(0, 500);
  if (!resultId) throw new HttpsError("invalid-argument", "resultId is required.");
  if (!valid && !reason) {
    throw new HttpsError("invalid-argument", "Give a reason.", {reason: "reason-required"});
  }
  const ref = db.collection(TEST_RESULTS).doc(resultId);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Result not found.");
    const r = snap.data() || {};
    if (profile.role !== "admin" && r.openedBy !== uid) {
      throw new HttpsError("permission-denied",
          "This result is from another teacher's session.");
    }
    tx.update(ref, {
      valid,
      invalidReason: valid ? "" : reason,
      passed: tests.allProved(r.parts || []) && tests.isPassed(r.total, r.passMark, valid),
      validityBy: uid,
      validityByName: latinName(profile),
      validityAt: FieldValue.serverTimestamp(),
    });
  });
  await writeAudit({action: valid ? "test.result.valid" : "test.result.invalid",
    actorId: uid, actorName: latinName(profile), targetType: "test_result",
    targetId: resultId, detail: reason});
  return {valid};
});

/**
 * Student: the review of their finished test as learning material (owner
 * decision 2026-11-16): every question, their answer, the key, the
 * explanation and the recordings. Refused while the session is still open
 * (others may still be sitting the same paper). There is never a retake.
 */
exports.getTestReview = onCall(async (request) => {
  const {uid} = await requireStudent(request, {preview: ["student"]});
  const {id: codeId, code, format} = await loadTestCode((request.data || {}).codeId);
  // Build 9D: the review of one sitting (`resultId`), else the current one.
  const wanted = String((request.data || {}).resultId || "").trim();
  const reviewId = wanted && (wanted === sittingId(codeId, uid, 1) ||
    wanted.startsWith(`${codeId}_${uid}_s`)) ? wanted : (await currentSitting(codeId, uid)).id;
  const attemptSnap = await db.collection(TEST_ATTEMPTS).doc(reviewId).get();
  const attempt = attemptSnap.exists ? attemptSnap.data() || {} : null;
  if (attempt && attempt.studentId !== uid) {
    throw new HttpsError("permission-denied", "This is not your test.");
  }
  if (!attempt || !attempt.finishedAt) {
    throw new HttpsError("failed-precondition", "Finish the test first.",
        {reason: "not-finished"});
  }
  if (attempt.sessionId) {
    const s = await db.collection(TEST_SESSIONS).doc(attempt.sessionId).get();
    const status = s.exists ? (s.data() || {}).status : "closed";
    if (status === "open" || status === "closing") {
      throw new HttpsError("failed-precondition",
          "The review opens when your teacher ends the session.",
          {reason: "session-open"});
    }
  }
  const split = await loadTestParts(code, format);
  // The transcript of the recording (Build 1B), stored on the worksheet's
  // bank questions, which students cannot read: sent only here, after the
  // session is closed.
  const transcriptItem = split.flat().find((it) =>
    typeof it.transcript === "string" && it.transcript.trim());
  const transcript = transcriptItem ? transcriptItem.transcript.trim() : "";
  const answers = attempt.answers || {};
  // Build 2A: the teacher's marks replace the machine's points.
  const marks = {};
  const queue = await db.collection(MARKING_ITEMS)
      .where("resultId", "==", reviewId).get();
  for (const d of queue.docs) {
    const m = d.data() || {};
    marks[m.questionId] = m.status === "marked" ?
      {status: "marked", points: Number(m.mark) || 0} : {status: "open"};
  }
  const items = [];
  const recordings = {};
  split.forEach((partItems, partIndex) => {
    const given = answers[String(partIndex)] || {};
    // A question without its key was not scored: `noKey`, no made-up answer.
    const scored = play.scoreAttempt(partItems, given, {skipNoKey: true});
    const rec = format.parts[partIndex] && format.parts[partIndex].skill === "listening" ?
      recordingOf(partItems) : "";
    if (rec) recordings[String(partIndex)] = rec;
    partItems.forEach((it, i) => {
      items.push({
        partIndex,
        question: play.stripQuestion(it),
        answer: Object.prototype.hasOwnProperty.call(given, it.id) ? given[it.id] : null,
        review: {...scored.review[i], marking: marks[it.id] || null},
      });
    });
  });
  return {codeId, items, recordings, transcript};
});

// ---------------------------------------------------------------------------
// Marking (Build 2A). The scoring functions put answers a teacher must look
// at into `marking_items` (half-credit typing, free writing). A teacher
// marks them here; the result is re-scored and becomes final when nothing
// is open, and the student is told.
// ---------------------------------------------------------------------------

/**
 * Staff: mark one queue item. `{itemId, decision}` or `{itemId, rubric}`,
 * with an optional `comment` and `correction` (owner 2026-12-22).
 */
exports.markAnswer = onCall(async (request) => {
  const {uid, profile} = await requireStaff(request);
  const data = request.data || {};
  const itemId = String(data.itemId || "").trim();
  if (!itemId) throw new HttpsError("invalid-argument", "itemId is required.");
  const itemRef = db.collection(MARKING_ITEMS).doc(itemId);

  const out = await db.runTransaction(async (tx) => {
    const snap = await tx.get(itemRef);
    if (!snap.exists) throw new HttpsError("not-found", "Item not found.");
    const item = snap.data() || {};
    // Owner 2026-12-15 (no fixed teacher per student): any teacher marks any
    // open answer.
    const isTest = item.source === "test";
    const resultRef = db.collection(isTest ? TEST_RESULTS : EXERCISE_RESULTS)
        .doc(String(item.resultId || ""));
    const mistakesRef = db.collection(EXERCISE_MISTAKES).doc(String(item.studentId || "-"));
    const [resultSnap, siblings, mistakesSnap] = await Promise.all([
      tx.get(resultRef),
      tx.get(db.collection(MARKING_ITEMS).where("resultId", "==", item.resultId)),
      isTest ? null : tx.get(mistakesRef),
    ]);
    if (!resultSnap.exists) throw new HttpsError("not-found", "Result not found.");
    const result = resultSnap.data() || {};
    const {points, rubric} = marking.markPoints(item, data);

    const marks = {};
    for (const d of siblings.docs) {
      const m = d.data() || {};
      if (d.id === itemId) marks[m.questionId] = points;
      else if (m.status === "marked") marks[m.questionId] = Number(m.mark) || 0;
    }
    let update;
    if (isTest) {
      const r = tests.rescore(result, marks);
      update = {parts: r.parts, total: r.total, status: r.status,
        openMarking: r.open, passed: r.passed};
    } else {
      // Owner 2026-12-22: the marks also count per question and per skill.
      const r = play.applyMarks(result.points || {}, marks);
      update = {score: r.score, earned: r.earned, status: r.open ? "pending_marking" : "final",
        openMarking: r.open, points: r.points, correct: r.correct, bySkill: r.bySkill};
    }
    tx.update(itemRef, {
      status: "marked", mark: points, rubric: rubric || null,
      decision: rubric ? "rubric" : String(data.decision || "keep"),
      ...marking.markWords(data),
      markedBy: uid, markedByName: latinName(profile),
      markedAt: FieldValue.serverTimestamp(),
    });
    tx.update(resultRef, {...update, markedAt: FieldValue.serverTimestamp()});
    // Owner 2026-12-22: an answer accepted in full leaves "My mistakes"
    // (exam questions never were on it).
    const max = Number(item.maxPoints) || 0;
    const left = mistakesSnap && mistakesSnap.exists && max > 0 && points >= max &&
      !play.isOneAttempt(result.category) ?
      mistakes.withoutAccepted((mistakesSnap.data() || {}).items, item.questionId,
          millisOf(result.submittedAt)) : null;
    if (left) {
      // An update: `lastPlayedAt` stays.
      tx.update(mistakesRef, {items: left, updatedAt: FieldValue.serverTimestamp()});
    }
    const becameFinal = result.status === "pending_marking" && update.status === "final";
    if (becameFinal) {
      const scoreText = isTest ? `${update.total} / ${result.max}` : `${update.score}%`;
      tx.set(db.collection(NOTIFICATIONS).doc(), {
        kind: "grading",
        title: "Marked",
        body: `Your teacher has marked ${item.title || "your answers"}: ${scoreText}.`,
        titleId: "Sudah dinilai",
        bodyId: `Guru sudah menilai ${item.title || "jawaban Anda"}: ${scoreText}.`,
        forRole: "student",
        userId: item.studentId,
        targetRoute: isTest ? "/student/tests" : `/student/exercise-result/${item.resultId}`,
        read: false,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
    return {points, status: update.status, final: update.status === "final"};
  });
  return out;
});

/**
 * Admin: delete a student's attempt and result of a test code so they can
 * sit it again (a power cut, a broken device). Audit-logged.
 */
exports.resetTestAttempt = onCall(async (request) => {
  const {uid, profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins can reset an attempt.");
  }
  const resultId = String((request.data || {}).resultId || "").trim();
  const reason = String((request.data || {}).reason || "").trim().slice(0, 500);
  if (!resultId) throw new HttpsError("invalid-argument", "resultId is required.");
  const resultRef = db.collection(TEST_RESULTS).doc(resultId);
  const attemptRef = db.collection(TEST_ATTEMPTS).doc(resultId);
  const [resultSnap, attemptSnap, queue] = await Promise.all([
    resultRef.get(), attemptRef.get(),
    db.collection(MARKING_ITEMS).where("resultId", "==", resultId).get(),
  ]);
  if (!resultSnap.exists && !attemptSnap.exists) {
    throw new HttpsError("not-found", "Nothing to reset.");
  }
  const r = resultSnap.exists ? resultSnap.data() || {} : {};
  // Build 9D: only the latest sitting can be reset (sitting 1 carries the
  // pointer to the later ones); the pointer steps back one.
  const a = attemptSnap.exists ? attemptSnap.data() || {} : {};
  const codeId = r.codeId || a.codeId || "";
  const studentId = r.studentId || a.studentId || "";
  const n = Math.max(1, Number(r.sittingNo || a.sittingNo) || 1);
  let headRef = null;
  if (codeId && studentId) {
    const cur = await currentSitting(codeId, studentId);
    if (cur.head && cur.latest !== n) {
      throw new HttpsError("failed-precondition",
          "Only the latest sitting can be reset. Reset the later sittings first.",
          {reason: "not-latest"});
    }
    if (n > 1) headRef = cur.headRef;
  }
  const batch = db.batch();
  batch.delete(resultRef);
  batch.delete(attemptRef);
  batch.delete(db.collection(PLACEMENT_CONTACTS).doc(resultId)); // a visitor's number
  if (headRef) batch.update(headRef, {latestSitting: n - 1});
  queue.docs.forEach((d) => batch.delete(d.ref));
  await batch.commit();
  await writeAudit({action: "test.attempt.reset", actorId: uid,
    actorName: latinName(profile), targetType: "test_result", targetId: resultId,
    detail: `${r.studentName || ""} · ${r.code || ""} · total ${r.total ?? "-"}` +
      (reason ? ` · ${reason}` : "")});
  return {reset: true};
});

exports.onTestResultWritten = onDocumentWritten(`${TEST_RESULTS}/{resultId}`, async (event) => {
  const before = event.data && event.data.before.exists ? event.data.before.data() : null;
  const after = event.data && event.data.after.exists ? event.data.after.data() : null;
  const r = after || before;
  if (!r) return;
  // Build 9D: the first valid sitting of the code counts; later sittings
  // are practice. Each result carries `counts` (written here only when it
  // changes, so this trigger settles after one more run).
  const counting = await markCountingSittings(r.codeId, r.studentId);
  await syncLeaderboardEntry(r.codeId, r.studentId, counting ? counting.data : null);
  await syncPromotion(r.studentId);
  if (after && counting && counting.id === event.params.resultId) {
    await syncPlacement(event.params.resultId, after);
  }
  await safeRefresh(r.studentId, "test result");
});

/**
 * Admin: approve or decline a waiting promotion. Approve moves `users.level`
 * up one level, writes `users/{uid}/level_history`, tells the student and a
 * linked parent; decline keeps the level and stores the reason. Audit log.
 */
exports.decidePromotion = onCall(async (request) => {
  const {uid, profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins decide promotions.");
  }
  const data = request.data || {};
  const id = String(data.promotionId || "").trim();
  const approve = data.approve === true;
  const reason = String(data.reason || "").trim().slice(0, 500);
  if (!id) throw new HttpsError("invalid-argument", "promotionId is required.");
  if (!approve && !reason) {
    throw new HttpsError("invalid-argument", "Give a reason to decline.");
  }
  const ref = db.collection(LEVEL_PROMOTIONS).doc(id);
  const out = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Recommendation not found.");
    const p = snap.data() || {};
    if (p.status !== "waiting") {
      throw new HttpsError("failed-precondition", "This recommendation is not waiting.",
          {reason: "not-waiting"});
    }
    const userRef = db.collection(USERS).doc(p.studentId);
    const userSnap = await tx.get(userRef);
    const user = userSnap.exists ? userSnap.data() || {} : null;
    if (!user) throw new HttpsError("not-found", "Student not found.");
    if (promo.levelKeyOf(user.level) !== p.fromKey) {
      throw new HttpsError("failed-precondition", "The student's level has changed.",
          {reason: "level-changed"});
    }
    const now = FieldValue.serverTimestamp();
    tx.update(ref, {
      status: approve ? "approved" : "declined",
      ...(approve ? {} : {declineReason: reason}),
      decidedBy: uid, decidedByName: latinName(profile), decidedAt: now, updatedAt: now,
    });
    if (!approve) {
      // The student's card stops saying "waiting for the admin".
      tx.set(db.collection(PROMOTION_PROGRESS).doc(p.studentId),
          {decision: "declined", updatedAt: now}, {merge: true});
    }
    const isPlacementKind = p.kind === "placement";
    if (approve) {
      tx.update(userRef, {level: p.toLevel, updatedAt: now,
        ...(isPlacementKind ? {placementDone: true} : {})});
      // The count starts again at the new level.
      tx.set(db.collection(PROMOTION_PROGRESS).doc(p.studentId), {
        studentId: p.studentId, level: p.toLevel, levelKey: p.toKey,
        group: promo.groupOf(p.toKey),
        next: promo.nextLevelKey(p.toKey) ? `HSK ${promo.nextLevelKey(p.toKey)}` : "",
        count: 0, minCodes: Number(p.minCodes) || promo.DEFAULT_MIN_CODES, codes: [],
        decision: "", updatedAt: now,
      });
      tx.set(userRef.collection("level_history").doc(), {
        kind: isPlacementKind ? "placement" : "promotion",
        date: now, from: p.fromLevel, to: p.toLevel,
        fromGroup: promo.groupOf(p.fromKey), toGroup: promo.groupOf(p.toKey),
        codes: p.codes || [], promotionId: id, approvedBy: uid,
      });
      const note = {
        kind: "promotion", title: isPlacementKind ? "Placement result" : "Level up",
        body: isPlacementKind ?
          `${latinName(user)} starts at ${p.toLevel} after the placement test.` :
          `Congratulations! ${latinName(user)} moves from ${p.fromLevel} to ${p.toLevel}.`,
        titleId: isPlacementKind ? "Hasil tes penempatan" : "Naik level",
        bodyId: isPlacementKind ?
          `${latinName(user)} mulai di ${p.toLevel} setelah tes penempatan.` :
          `Selamat! ${latinName(user)} naik dari ${p.fromLevel} ke ${p.toLevel}.`,
        read: false, createdAt: now,
      };
      tx.set(db.collection(NOTIFICATIONS).doc(),
          {...note, forRole: "student", userId: p.studentId, targetRoute: "/student/tests"});
      if (user.linkedParentUid) {
        tx.set(db.collection(NOTIFICATIONS).doc(),
            {...note, forRole: "parent", userId: user.linkedParentUid, targetRoute: "/parent"});
      }
    }
    return {student: latinName(user), from: p.fromLevel, to: p.toLevel,
      studentId: p.studentId};
  });
  await writeAudit({action: (approve ? "promotion.approve" : "promotion.decline") +
      (id.endsWith("_placement") ? ".placement" : ""),
    actorId: uid, actorName: latinName(profile), targetType: "level_promotion", targetId: id,
    detail: `${out.student} · ${out.from} → ${out.to}` + (reason ? ` · ${reason}` : "")});
  if (approve) await safeRefresh(out.studentId, "promotion approved");
  return {status: approve ? "approved" : "declined", level: approve ? out.to : out.from};
});

/**
 * Owner 2026-11-24 (Q12): an admin promotes a capable student straight away,
 * with or without a recommendation (also after a decline), or moves them
 * down (owner 2026-12-15, `direction: "down"`). With `direction: "set"` the
 * level is given to one or many students (`studentIds`, at most 200: Set
 * level on the Users page, and the Edit user page): up or down as each needs,
 * a student who is there already is left alone.
 */
exports.promoteStudent = onCall({timeoutSeconds: 300}, async (request) => {
  const {uid, profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins change a student's level.");
  }
  const data = request.data || {};
  const reason = String(data.reason || "").trim().slice(0, 500);
  if (data.direction === "set") {
    const ids = [...new Set((Array.isArray(data.studentIds) ? data.studentIds : [])
        .map((x) => String(x || "").trim()).filter((x) => x && !x.includes("/")))];
    if (!ids.length || ids.length > MAX_LEVEL_SET) {
      throw new HttpsError("invalid-argument", `Choose 1 to ${MAX_LEVEL_SET} students.`);
    }
    if (!promo.levelKeyOf(data.toLevel)) {
      throw new HttpsError("invalid-argument", "Choose a level.", {reason: "bad-level"});
    }
    const out = {changed: 0, same: 0, failed: 0, failedIds: []};
    for (let i = 0; i < ids.length; i += 5) {
      await Promise.all(ids.slice(i, i + 5).map(async (id) => {
        try {
          const r = await changeStudentLevel(id, data.toLevel, "set", reason || "Set by the admin",
              {uid, profile});
          out[r.same ? "same" : "changed"] += 1;
        } catch (err) {
          out.failed += 1;
          out.failedIds.push(id);
          logger.error(`promoteStudent set ${id}`, err);
        }
      }));
    }
    return out;
  }
  const studentId = String(data.studentId || "").trim();
  if (!studentId) throw new HttpsError("invalid-argument", "studentId is required.");
  if (!reason) throw new HttpsError("invalid-argument", "Give a reason for the level change.");
  const out = await changeStudentLevel(studentId, data.toLevel,
      data.direction === "down" ? "down" : "up", reason, {uid, profile});
  return {level: out.to, direction: out.down ? "down" : "up"};
});

const MAX_LEVEL_SET = 200;

/**
 * Moves one student to [toLevel]: the count starts again, the history says
 * `manual` or `manual_down`, the student and a linked parent are told, and
 * any open or declined recommendation is closed as `superseded`.
 * [direction] "up", "down", or "set" (whichever way it is).
 */
async function changeStudentLevel(studentId, toLevel, direction, reason, {uid, profile}) {
  const userRef = db.collection(USERS).doc(studentId);
  const out = await db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userRef);
    const user = userSnap.exists ? userSnap.data() || {} : null;
    if (!user || user.role !== "student") throw new HttpsError("not-found", "Student not found.");
    if (direction === "set" && promo.levelKeyOf(user.level) === promo.levelKeyOf(toLevel)) {
      return {same: true};
    }
    const m = promo.manualLevelChange(user.level, toLevel, direction);
    if (m.error) {
      const msg = m.error === "not-higher" ? "Choose a level above the student's level." :
        m.error === "not-lower" ? "Choose a level below the student's level." : "Choose a level.";
      throw new HttpsError("invalid-argument", msg, {reason: m.error});
    }
    const down = m.direction === "down";
    const open = await tx.get(db.collection(LEVEL_PROMOTIONS).where("studentId", "==", studentId));
    const now = FieldValue.serverTimestamp();
    for (const d of open.docs) {
      const st = (d.data() || {}).status;
      if (st === "waiting" || st === "declined") {
        tx.update(d.ref, {status: "superseded", supersededBy: "manual", updatedAt: now});
      }
    }
    tx.update(userRef, {level: m.toLevel, updatedAt: now});
    tx.set(db.collection(PROMOTION_PROGRESS).doc(studentId), {
      studentId, level: m.toLevel, levelKey: m.toKey, group: promo.groupOf(m.toKey),
      next: promo.nextLevelKey(m.toKey) ? `HSK ${promo.nextLevelKey(m.toKey)}` : "",
      count: 0, minCodes: await promotionMinCodes(), codes: [], decision: "", updatedAt: now,
    });
    tx.set(userRef.collection("level_history").doc(), {
      kind: down ? "manual_down" : "manual", date: now, from: m.fromLevel, to: m.toLevel,
      fromGroup: promo.groupOf(m.fromKey), toGroup: promo.groupOf(m.toKey),
      codes: [], reason, approvedBy: uid,
    });
    // A move down tells the level, never the admin's reason.
    const note = down ? {
      kind: "promotion", title: "Level changed",
      body: `${latinName(user)} now studies at ${m.toLevel} (was ${m.fromLevel}).`,
      titleId: "Level berubah",
      bodyId: `${latinName(user)} sekarang belajar di ${m.toLevel} (sebelumnya ${m.fromLevel}).`,
      read: false, createdAt: now,
    } : {
      kind: "promotion", title: "Level up",
      body: `Congratulations! ${latinName(user)} moves from ${m.fromLevel || "—"} to ${m.toLevel}.`,
      titleId: "Naik level",
      bodyId: `Selamat! ${latinName(user)} naik dari ${m.fromLevel || "—"} ke ${m.toLevel}.`,
      read: false, createdAt: now,
    };
    tx.set(db.collection(NOTIFICATIONS).doc(),
        {...note, forRole: "student", userId: studentId, targetRoute: "/student/tests"});
    if (user.linkedParentUid) {
      tx.set(db.collection(NOTIFICATIONS).doc(),
          {...note, forRole: "parent", userId: user.linkedParentUid, targetRoute: "/parent"});
    }
    return {student: latinName(user), from: m.fromLevel, to: m.toLevel, down};
  });
  if (out.same) return out;
  await writeAudit({action: out.down ? "promotion.down" : "promotion.manual",
    actorId: uid, actorName: latinName(profile),
    targetType: "user", targetId: studentId,
    detail: `${out.student} · ${out.from} → ${out.to} · ${reason}`});
  await safeRefresh(studentId, out.down ? "manual move down" : "manual promotion");
  return out;
}

/**
 * Build 9C: writes every board entry again from `test_results` (adds the
 * `rankKey` the paged board reads, and `finishedAt` where it was missing).
 * Admin only; safe to run twice.
 */
exports.rebuildLeaderboards = onCall({timeoutSeconds: 540}, async (request) => {
  const {uid, profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins rebuild the leaderboards.");
  }
  const snap = await db.collection(TEST_RESULTS).get();
  let done = 0;
  const seen = new Set();
  for (const d of snap.docs) {
    const r = d.data() || {};
    if (!r.codeId || !r.studentId) continue;
    const key = `${r.codeId}|${r.studentId}`;
    if (seen.has(key)) continue;
    seen.add(key);
    try {
      // Build 9D: the board shows the counting (first valid) sitting.
      const counting = await markCountingSittings(r.codeId, r.studentId);
      await syncLeaderboardEntry(r.codeId, r.studentId, counting ? counting.data : null);
      done += 1;
    } catch (err) {
      logger.error(`rebuildLeaderboards: ${d.id}`, err);
    }
  }
  await writeAudit({action: "leaderboard.rebuild", actorId: uid, actorName: latinName(profile),
    targetType: "leaderboard", targetId: "all", detail: `${done} of ${snap.size}`});
  return {results: snap.size, rebuilt: done};
});
