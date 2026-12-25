"use strict";

// Review 2026-12-09: Cloud Functions for placement, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  FieldValue,
  HSK_LEVELS,
  HttpsError,
  LATE_GRACE_SECONDS,
  NOTIFICATIONS,
  PLACEMENT_CONTACTS,
  PLACEMENT_RESULTS,
  PROMOTION_PROGRESS,
  TEST_ATTEMPTS,
  TEST_CODES,
  TEST_SESSIONS,
  Timestamp,
  USERS,
  WRONG_TOKEN_MAX_PER_ADDRESS,
  advanceExpiredParts,
  assertNotTokenBlocked,
  cleanPlacementResultsNow,
  clientIp,
  crypto,
  db,
  freshResultCode,
  latinName,
  loadPlacementCode,
  loadTestCode,
  loadTestParts,
  logger,
  millisOf,
  onCall,
  scheduledJob,
  partEndsAt,
  partPayload,
  placement,
  placementResultByCode,
  placementSummary,
  promo,
  promotionMinCodes,
  recordWrongToken,
  requireCaller,
  requireStaff,
  safeRefresh,
  sessionForToken,
  testFacts,
  tests,
  throttle,
  visitorAttempt,
  visitorResultView,
  visitorWhatsapp,
  writeAudit,
  writePlacementResult,
} = require("../shared");

/**
 * Public: the active placement codes with their level, parts, minutes and
 * question counts (the landing page's Placement test list).
 */
exports.placementMenu = onCall(async (request) => {
  await throttle(request, "placement-menu", 60, 10 * 60 * 1000);
  const snap = await db.collection(TEST_CODES).where("placement", "==", true).get();
  const out = [];
  for (const doc of snap.docs) {
    const code = doc.data() || {};
    if (code.active === false) continue;
    const format = tests.cleanFormat(code.format);
    if (!format.parts.length) continue;
    let counts = [];
    try {
      counts = (await loadTestParts(code, format)).map((items) => items.length);
    } catch (err) {
      logger.warn(`placementMenu: ${doc.id}`, err);
    }
    out.push(placement.menuEntry(doc.id, code, format, counts));
  }
  out.sort((a, b) => a.level.localeCompare(b.level) || a.code.localeCompare(b.code));
  return {codes: out};
});

/**
 * Public (no sign-in): a visitor starts a placement test.
 * - `{token, name, whatsapp}`: the session must be an open placement session
 *   on a placement code, inside its join window. Creates the attempt and
 *   returns its id and a key (**once**; only its hash is stored), the facts
 *   and part 1.
 * - `{attemptId, key}`: resumes (a reload), or returns the result when the
 *   attempt is finished.
 */
exports.startPlacement = onCall(async (request) => {
  await throttle(request, "placement-start", 60, 10 * 60 * 1000);
  const data = request.data || {};
  const nowMs = Date.now();

  if (data.attemptId) {
    const {ref, attempt} = await visitorAttempt(data.attemptId, data.key);
    const {id: codeId, code, format} = await loadTestCode(attempt.codeId);
    if (attempt.finishedAt) {
      const r = await db.collection(PLACEMENT_RESULTS).doc(ref.id).get();
      return r.exists ? visitorResultView(r.data() || {}) : {finished: true};
    }
    const split = await loadTestParts(code, format);
    const resultCode = await freshResultCode();
    const out = await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      let a = snap.data() || {};
      if (a.finishedAt) return {finished: true};
      const adv = advanceExpiredParts(a, format, nowMs);
      if (adv.finished) {
        const sSnap = await tx.get(db.collection(TEST_SESSIONS).doc(a.sessionId));
        const closed = {...a, partIndex: adv.partIndex};
        const whatsapp = await visitorWhatsapp(tx, ref.id, a);
        tx.update(ref, {partIndex: adv.partIndex, partStartedAt: adv.partStartedAt,
          status: "finished", finishedAt: Timestamp.fromMillis(nowMs)});
        const doc = writePlacementResult(tx, {attemptId: ref.id, attempt: closed, whatsapp, codeId,
          code, format, split, session: sSnap.exists ? sSnap.data() : null, resultCode});
        return {finished: true, doc};
      }
      if (adv.changed) {
        const startedTs = adv.partStartedAt[adv.partIndex];
        tx.update(ref, {partIndex: adv.partIndex, partStartedAt: adv.partStartedAt,
          partEndsAt: partEndsAt(format, adv.partIndex, startedTs, a.partClocks)});
        a = {...a, partIndex: adv.partIndex, partStartedAt: adv.partStartedAt};
      }
      return {finished: false, attempt: a};
    });
    if (out.finished) {
      if (out.doc) return visitorResultView(out.doc);
      const r = await db.collection(PLACEMENT_RESULTS).doc(ref.id).get();
      return r.exists ? visitorResultView(r.data() || {}) : {finished: true};
    }
    return {...testFacts(codeId, code, format, out.attempt.partClocks, true),
      finished: false, attemptId: ref.id,
      ...partPayload(split, format, out.attempt, Date.now())};
  }

  // A wrong token counts against this browser tab and, more loosely,
  // against the address (a visitor has no uid; a class shares one Wi-Fi).
  const ip = clientIp(request);
  const device = String(data.deviceId || "").replace(/[^A-Za-z0-9_-]/g, "").slice(0, 40);
  const who = device ? `ip:${ip}:dev:${device}` : `ip:${ip}`;
  await assertNotTokenBlocked(who);
  if (device) await assertNotTokenBlocked(`ip:${ip}`, WRONG_TOKEN_MAX_PER_ADDRESS);
  const token = tests.normalizeToken(data.token);
  const found = token ? await sessionForToken(token) : null;
  if (!found || found.session.placement !== true) {
    await recordWrongToken(who);
    if (device) await recordWrongToken(`ip:${ip}`);
    throw new HttpsError("not-found", "This token is not valid.", {reason: "bad-token"});
  }
  const session = found.session;
  if (millisOf(session.joinUntil) < nowMs) {
    throw new HttpsError("deadline-exceeded",
        "The time to join has ended. Ask for a new token.", {reason: "join-closed"});
  }
  const {id: codeId, code, format} = await loadPlacementCode(session.codeId);
  const partClocks = session.partClocks !== false;
  if (data.peek === true) {
    return {...testFacts(codeId, code, format, partClocks, true), started: false,
      finished: false};
  }
  const name = placement.cleanVisitorName(data.name);
  const whatsapp = placement.cleanWhatsapp(data.whatsapp);
  if (!name || !whatsapp) {
    throw new HttpsError("invalid-argument", "Type your name and WhatsApp number.",
        {reason: "visitor-details"});
  }
  const split = await loadTestParts(code, format);
  const key = placement.makeVisitorKey();
  const ref = db.collection(TEST_ATTEMPTS)
      .doc(`${found.id}_${crypto.randomBytes(8).toString("hex")}`);
  const startedTs = Timestamp.fromMillis(nowMs);
  const attempt = {
    codeId,
    visitor: true,
    studentId: "",
    studentName: name,
    visitorName: name,
    keyHash: placement.hashKey(key),
    sessionId: found.id,
    openedBy: session.openedBy || "",
    supervisorName: session.openedByName || "",
    partClocks,
    placement: true,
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
  // The number apart: every teacher reads the attempt, only admins this.
  const batch = db.batch();
  batch.set(ref, attempt);
  batch.set(db.collection(PLACEMENT_CONTACTS).doc(ref.id), {whatsapp, createdAt: startedTs});
  await batch.commit();
  return {...testFacts(codeId, code, format, partClocks, true), finished: false,
    attemptId: ref.id, key, ...partPayload(split, format, attempt, Date.now())};
});

/**
 * Public: a visitor submits the open part (like submitTestPart: a closed
 * part is refused, a late one counts as empty). After the last part writes
 * `placement_results` and returns the marks and the result code.
 */
exports.submitPlacementPart = onCall(async (request) => {
  await throttle(request, "placement-submit", 300, 10 * 60 * 1000);
  const data = request.data || {};
  const {ref, attempt: first} = await visitorAttempt(data.attemptId, data.key);
  const partIndex = Number(data.partIndex);
  if (!Number.isInteger(partIndex) || partIndex < 0) {
    throw new HttpsError("invalid-argument", "partIndex is required.");
  }
  const {id: codeId, code, format} = await loadTestCode(first.codeId);
  const split = await loadTestParts(code, format);
  const resultCode = await freshResultCode();
  const out = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const attempt = snap.data() || {};
    if (attempt.finishedAt) return {finished: true};
    if (partIndex !== attempt.partIndex) {
      throw new HttpsError("failed-precondition", "This part is already closed.",
          {reason: "part-closed", partIndex: attempt.partIndex});
    }
    const sSnap = await tx.get(db.collection(TEST_SESSIONS).doc(attempt.sessionId));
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
      split.forEach((items, i) => {
        answers[String(i)] = late ? {} : tests.answersForPart(items, data.answers);
      });
    }
    const next = partIndex + 1;
    if (next >= clock.parts.length || attempt.submitRequested === true) {
      const closed = {...attempt, answers, partIndex: next};
      const whatsapp = await visitorWhatsapp(tx, ref.id, attempt);
      tx.update(ref, {answers, partIndex: next, status: "finished",
        finishedAt: Timestamp.fromMillis(nowMs)});
      const doc = writePlacementResult(tx, {attemptId: ref.id, attempt: closed, whatsapp, codeId,
        code, format, split, session: sSnap.exists ? sSnap.data() : null, resultCode});
      return {finished: true, doc};
    }
    const startedTs = Timestamp.fromMillis(nowMs);
    const partStartedAt = [...(attempt.partStartedAt || [])];
    partStartedAt[next] = startedTs;
    tx.update(ref, {answers, partIndex: next, partStartedAt,
      partEndsAt: partEndsAt(format, next, startedTs, partClocks)});
    return {finished: false, attempt: {...attempt, answers, partIndex: next, partStartedAt}};
  });
  if (out.finished) {
    if (out.doc) return visitorResultView(out.doc);
    const r = await db.collection(PLACEMENT_RESULTS).doc(ref.id).get();
    return r.exists ? visitorResultView(r.data() || {}) : {finished: true};
  }
  return {...testFacts(codeId, code, format, out.attempt.partClocks, true),
    finished: false, attemptId: ref.id,
    ...partPayload(split, format, out.attempt, Date.now())};
});

/** Public: a visitor's "left the page" / "came back" (like reportTestEvent). */
exports.reportPlacementEvent = onCall(async (request) => {
  await throttle(request, "placement-event", 300, 10 * 60 * 1000);
  const data = request.data || {};
  const {ref} = await visitorAttempt(data.attemptId, data.key);
  const type = data.type === "back" ? "back" : "left";
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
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
 * Public: what the register form shows for a result code: the paper's
 * level, the mark, passed, the recommended level and whether a registered
 * student already used it.
 */
exports.resolvePlacementResult = onCall(async (request) => {
  await throttle(request, "placement-resolve", 30, 10 * 60 * 1000);
  const found = await placementResultByCode((request.data || {}).resultCode);
  if (!found) {
    throw new HttpsError("not-found", "This result code is not valid.",
        {reason: "bad-result-code"});
  }
  return placementSummary(found.result);
});

/**
 * Admin: the placement result behind a pending student's result code (the
 * Approval card; `placement_results` is staff-readable, but the code is
 * only on the student's profile).
 */
exports.registrationPlacement = onCall(async (request) => {
  await requireStaff(request);
  const found = await placementResultByCode((request.data || {}).resultCode);
  if (!found) return {found: false};
  return {found: true, claimedBy: found.result.claimedBy || "",
    ...placementSummary(found.result)};
});

/**
 * Admin: approve or reject a pending registration (one transaction).
 * Approve sets `status: 'active'`, the level and the teacher, stamps the
 * placement result code as used, tells the student and the teacher.
 * Reject stores the reason and tells the student. A rejected account may be
 * approved later. Audit log both ways.
 */
exports.decideRegistration = onCall(async (request) => {
  const {uid, profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins approve registrations.");
  }
  const minCodes = await promotionMinCodes();
  const data = request.data || {};
  const studentId = String(data.studentId || "").trim();
  const approve = data.approve === true;
  const reason = String(data.reason || "").trim().slice(0, 500);
  const level = String(data.level || "").trim();
  if (!studentId || studentId.includes("/")) {
    throw new HttpsError("invalid-argument", "studentId is required.");
  }
  if (!approve && !reason) {
    throw new HttpsError("invalid-argument", "Give a reason to reject.",
        {reason: "reason-required"});
  }
  if (approve && !HSK_LEVELS.includes(level)) {
    throw new HttpsError("invalid-argument", "Pick a starting level.", {reason: "level"});
  }
  const userRef = db.collection(USERS).doc(studentId);
  const pre = await userRef.get();
  const pending = pre.exists ? pre.data() || {} : null;
  const found = approve && pending && pending.placementResultCode ?
    await placementResultByCode(pending.placementResultCode) : null;

  const out = await db.runTransaction(async (tx) => {
    const snap = await tx.get(userRef);
    const user = snap.exists ? snap.data() || {} : null;
    if (!user || (user.role || "student") !== "student") {
      throw new HttpsError("not-found", "Student not found.");
    }
    if (user.status !== "pending" && user.status !== "rejected") {
      throw new HttpsError("failed-precondition", "This registration is already decided.",
          {reason: "not-pending"});
    }
    const now = FieldValue.serverTimestamp();
    if (!approve) {
      tx.update(userRef, {status: "rejected", rejectReason: reason, rejectedBy: uid,
        rejectedAt: now, updatedAt: now});
      tx.set(db.collection(NOTIFICATIONS).doc(), {
        kind: "registration", title: "Registration not approved",
        body: `Your registration was not approved: ${reason}`,
        titleId: "Pendaftaran tidak disetujui",
        bodyId: `Pendaftaran Anda tidak disetujui: ${reason}`,
        forRole: "student", userId: studentId, targetRoute: "/waiting",
        read: false, createdAt: now,
      });
      return {student: latinName(user)};
    }
    if (found) {
      const rSnap = await tx.get(found.ref);
      const r = rSnap.data() || {};
      if (r.claimedBy && r.claimedBy !== studentId) {
        throw new HttpsError("failed-precondition",
            "This placement result code was already used by another student.",
            {reason: "claimed"});
      }
      tx.update(found.ref, {claimedBy: studentId, claimedAt: now});
    }
    tx.update(userRef, {
      // Owner 2026-12-15 (no fixed teacher per student): approval sets the
      // level and clears any teacher link.
      status: "active", level, teacherId: "", approvedAt: now, approvedBy: uid,
      rejectReason: FieldValue.delete(), updatedAt: now,
    });
    const key = promo.levelKeyOf(level);
    const next = promo.nextLevelKey(key);
    tx.set(db.collection(PROMOTION_PROGRESS).doc(studentId), {
      studentId, level, levelKey: key, group: promo.groupOf(key),
      next: next ? `HSK ${next}` : "",
      count: 0, minCodes, codes: [], decision: "", updatedAt: now,
    });
    const name = latinName(user);
    tx.set(db.collection(NOTIFICATIONS).doc(), {
      kind: "registration", title: "Welcome to Easy Study",
      body: `Your registration is approved. You start at ${level}.`,
      titleId: "Selamat datang di Easy Study",
      bodyId: `Pendaftaran Anda disetujui. Anda mulai di ${level}.`,
      forRole: "student", userId: studentId, targetRoute: "/student",
      read: false, createdAt: now,
    });
    tx.set(db.collection(NOTIFICATIONS).doc(), {
      kind: "registration", title: "New student",
      body: `${name} joined the centre at ${level}.`,
      titleId: "Murid baru",
      bodyId: `${name} bergabung di pusat belajar, mulai di ${level}.`,
      forRole: "teacher", userId: "", targetRoute: "/teacher",
      read: false, createdAt: now,
    });
    return {student: name};
  });
  await writeAudit({action: approve ? "registration.approve" : "registration.reject",
    actorId: uid, actorName: latinName(profile), targetType: "user", targetId: studentId,
    detail: approve ? `${out.student} · ${level}` :
      `${out.student} · ${reason}`});
  if (approve) await safeRefresh(studentId, "registration approved");
  return {status: approve ? "active" : "rejected"};
});

exports.cleanPlacementResults = scheduledJob("cleanPlacementResults", 
    {schedule: "every day 02:00", timeZone: "Asia/Jakarta"},
    async () => {
      await cleanPlacementResultsNow();
    },
);

/** Admin, emulator only: run the clean-up with a chosen clock (flow test). */
exports.runPlacementCleanup = onCall(async (request) => {
  const caller = await requireCaller(request);
  if (caller.profile.role !== "admin") throw new HttpsError("permission-denied", "Admins only.");
  const nowMs = process.env.FUNCTIONS_EMULATOR === "true" && Number((request.data || {}).nowMs) ?
    Number(request.data.nowMs) : Date.now();
  return cleanPlacementResultsNow(nowMs);
});
