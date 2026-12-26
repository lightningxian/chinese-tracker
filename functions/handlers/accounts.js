"use strict";

// Review 2026-12-09: Cloud Functions for accounts, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  FieldValue,
  HttpsError,
  LINK_CODES,
  NOTIFICATIONS,
  RATE_LIMITS,
  Timestamp,
  USERS,
  closePreviewsOf,
  db,
  deleteAccountCore,
  deletePreviewAccount,
  latinName,
  logger,
  normalizeCode,
  onCall,
  isPreviewRole,
  onDocumentCreated,
  onDocumentWritten,
  scheduledJob,
  requireCaller,
  safeRefresh,
  throttle,
  userSearch,
  writeAudit,
} = require("../shared");

/**
 * Resolve a teacher link code to a teacherId.
 *
 * Runs with admin privileges so the `teacher_link_codes` collection can stay
 * closed to anonymous reads (no client-side enumeration of codes -> teachers).
 * Callable pre-signup: a student registering with email/password has no auth
 * account yet, so this must work without `request.auth`.
 */
exports.resolveLinkCode = onCall(async (request) => {
  await throttle(request, "link", 30, 10 * 60 * 1000);
  const code = normalizeCode(request.data && request.data.code);
  if (code.length < 4) {
    throw new HttpsError(
      "invalid-argument",
      "Enter the link code from your teacher.",
    );
  }

  const snap = await db.collection(LINK_CODES).doc(code).get();
  if (!snap.exists) {
    throw new HttpsError(
      "not-found",
      "Invalid link code. Ask your teacher for the current code.",
    );
  }

  const data = snap.data() || {};
  const teacherId = data.teacherId;
  if (!teacherId) {
    throw new HttpsError(
      "failed-precondition",
      "This link code is no longer valid.",
    );
  }

  const expiresAt = data.expiresAt;
  const expiryMs =
    expiresAt && typeof expiresAt.toMillis === "function" ?
      expiresAt.toMillis() :
      0;
  if (!expiryMs || Date.now() > expiryMs) {
    throw new HttpsError(
      "deadline-exceeded",
      "This link code has expired. Ask your teacher for a new one.",
    );
  }

  // The code must belong to an active teacher. Rules now stop non-teachers
  // from minting codes, but older docs or a stale owner still fail here.
  const ownerSnap = await db.collection(USERS).doc(teacherId).get();
  const owner = ownerSnap.exists ? ownerSnap.data() || {} : {};
  if (owner.role !== "teacher" || owner.active === false) {
    throw new HttpsError(
      "failed-precondition",
      "This link code is no longer valid. Ask your teacher for a new one.",
    );
  }

  return {teacherId};
});

/**
 * Fan out registration notifications when a new student user doc is created.
 *
 * Clients cannot write to `notifications` (rules require staff), and a student
 * self-registering is not staff — so this trigger owns the notification write
 * with admin privileges. Fires for both self-registration and admin-created
 * students, covering every path exactly once.
 */
exports.onUserCreated = onDocumentCreated(`${USERS}/{uid}`, async (event) => {
  const snap = event.data;
  if (!snap) return;
  const user = snap.data() || {};
  if (user.role !== "student") return;

  const studentName = user.nameIndonesian || user.name || "A new student";
  const nameId = user.nameIndonesian || user.name || "Seorang murid baru";

  let teacherName = null;
  if (user.teacherId) {
    try {
      const teacherSnap = await db.collection(USERS).doc(user.teacherId).get();
      if (teacherSnap.exists) {
        const teacher = teacherSnap.data() || {};
        teacherName = teacher.nameIndonesian || teacher.name || null;
      }
    } catch (err) {
      logger.warn("onUserCreated: failed to load teacher name", err);
    }
  }

  const now = FieldValue.serverTimestamp();
  const batch = db.batch();

  // Build 3: a self-registered student waits on the admin's Approval list;
  // their teacher hears about them when the admin approves.
  if (user.status === "pending") {
    batch.set(db.collection(NOTIFICATIONS).doc(), {
      kind: "registration",
      title: "Registration waiting for approval",
      body: `${studentName} registered and is waiting for approval.`,
      titleId: "Pendaftaran menunggu persetujuan",
      bodyId: `${nameId} mendaftar dan menunggu persetujuan.`,
      forRole: "admin",
      userId: "",
      targetRoute: "/admin/users/approval",
      read: false,
      createdAt: now,
    });
    await batch.commit();
    return;
  }

  batch.set(db.collection(NOTIFICATIONS).doc(), {
    kind: "registration",
    title: "New student registered",
    body: teacherName ?
      `${studentName} signed up with ${teacherName}'s centre.` :
      `${studentName} registered in Easy Study.`,
    titleId: "Murid baru mendaftar",
    bodyId: teacherName ?
      `${nameId} mendaftar di kelas ${teacherName}.` :
      `${nameId} mendaftar di Easy Study.`,
    forRole: "admin",
    userId: "", // broadcast; stored as '' so clients can query it
    targetRoute: "/admin",
    read: false,
    createdAt: now,
  });

  const teacherNotification = {
    kind: "registration",
    title: "New student registered",
    body: `${studentName} joined your centre.`,
    titleId: "Murid baru mendaftar",
    bodyId: `${nameId} bergabung di pusat belajar Anda.`,
    forRole: "teacher",
    userId: "",
    targetRoute: "/teacher",
    read: false,
    createdAt: now,
  };
  // Target the specific teacher when known; otherwise broadcast to all teachers.
  if (user.teacherId) {
    teacherNotification.userId = user.teacherId;
  }
  batch.set(db.collection(NOTIFICATIONS).doc(), teacherNotification);

  await batch.commit();
});

exports.cleanupExpiredLinkCodes = scheduledJob("cleanupExpiredLinkCodes", "every 60 minutes", async () => {
  const now = Timestamp.now();
  const snap = await db
    .collection(LINK_CODES)
    .where("expiresAt", "<", now)
    .limit(500)
    .get();

  const stale = await db
    .collection(RATE_LIMITS)
    .where("updatedAt", "<", Timestamp.fromMillis(Date.now() - 86400000))
    .limit(400)
    .get();

  if (snap.empty && stale.empty) {
    logger.info("cleanupExpiredLinkCodes: nothing to delete");
    return;
  }

  const batch = db.batch();
  snap.docs.forEach((doc) => batch.delete(doc.ref));
  stale.docs.forEach((doc) => batch.delete(doc.ref));
  await batch.commit();
  logger.info(
      `cleanupExpiredLinkCodes: deleted ${snap.size} codes, ` +
      `${stale.size} rate-limit counters`,
  );
});

/**
 * Resolve a student's parent-access code to that student (+ their teacher).
 *
 * Mirrors resolveLinkCode: runs with admin privileges so it works during
 * parent email/password registration (before the parent has an auth account),
 * and so the `users` collection stays closed to code enumeration.
 */
exports.resolveChildCode = onCall(async (request) => {
  await throttle(request, "child", 30, 10 * 60 * 1000);
  const code = normalizeCode(request.data && request.data.code);
  if (code.length < 4) {
    throw new HttpsError(
      "invalid-argument",
      "Enter the child access code from your child's profile.",
    );
  }

  const snap = await db
    .collection(USERS)
    .where("parentCode", "==", code)
    .where("role", "==", "student")
    .limit(1)
    .get();

  if (snap.empty) {
    throw new HttpsError(
      "not-found",
      "Invalid child access code. Check your child's profile for the code.",
    );
  }

  const doc = snap.docs[0];
  const data = doc.data() || {};
  return {
    studentId: doc.id,
    teacherId: data.teacherId || null,
    studentName: data.nameIndonesian || data.name || null,
  };
});

/**
 * Authoritatively link the calling parent to a child via the child's access
 * code. This is the ONLY path that may write `studentIds`/`teacherIds` on a
 * parent doc — clients are blocked from writing those fields by the rules, so a
 * parent can never link to a student whose code they don't hold.
 */
exports.linkChild = onCall(async (request) => {
  const auth = request.auth;
  if (!auth) {
    throw new HttpsError("unauthenticated", "Sign in to link a child.");
  }
  // 2026-12-09 (review): a right code opens a child's records, so guesses
  // are limited per account and per address.
  await throttle(request, "link-child-user", 10, 60 * 60 * 1000, `uid:${auth.uid}`);
  await throttle(request, "link-child", 30, 60 * 60 * 1000);
  const code = normalizeCode(request.data && request.data.code);
  if (code.length < 4) {
    throw new HttpsError(
      "invalid-argument",
      "Enter the child access code from your child's profile.",
    );
  }

  const callerRef = db.collection(USERS).doc(auth.uid);
  const callerSnap = await callerRef.get();
  const callerData = callerSnap.data() || {};
  if (!callerSnap.exists || callerData.role !== "parent" ||
      callerData.active === false) {
    throw new HttpsError(
      "permission-denied",
      "Only parent accounts can link a child.",
    );
  }

  const snap = await db
    .collection(USERS)
    .where("parentCode", "==", code)
    .where("role", "==", "student")
    .limit(1)
    .get();
  if (snap.empty) {
    throw new HttpsError(
      "not-found",
      "Invalid child access code. Check your child's profile for the code.",
    );
  }

  const child = snap.docs[0];
  const childData = child.data() || {};
  const caller = callerSnap.data() || {};
  const update = {studentIds: FieldValue.arrayUnion(child.id)};
  if (childData.teacherId) {
    update.teacherIds = FieldValue.arrayUnion(childData.teacherId);
  }
  // The student's app shows "payments handled by <parent>" from these two
  // fields; the parent's own access still comes from studentIds above.
  const batch = db.batch();
  batch.update(callerRef, update);
  batch.update(child.ref, {
    linkedParentUid: auth.uid,
    linkedParentName: caller.nameIndonesian || caller.name || "",
  });
  await batch.commit();

  return {
    studentId: child.id,
    studentName: childData.nameIndonesian || childData.name || null,
  };
});

/**
 * Admin removes an account for good: the Auth login, the profile and its
 * photo, the student's exercise answers, progress and assignments. Results,
 * invoices and attendance stay (they are the centre's records). Admins cannot
 * delete themselves.
 */
exports.deleteUserAccount = onCall({timeoutSeconds: 300}, async (request) => {
  const {uid: callerUid, profile: caller} = await requireCaller(request);
  if (caller.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins can delete accounts.");
  }
  const targetUid = String((request.data || {}).uid || "").trim();
  if (!targetUid) throw new HttpsError("invalid-argument", "uid is required.");
  if (targetUid === callerUid) {
    throw new HttpsError("failed-precondition", "You cannot delete your own account.");
  }
  // Owner 2026-12-22: an admin's preview accounts go with the admin.
  const previews = await db.collection(USERS).where("previewOwner", "==", targetUid).get();
  for (const d of previews.docs) {
    if (isPreviewRole((d.data() || {}).role)) await deletePreviewAccount(d.id, callerUid);
  }
  await deleteAccountCore(targetUid, callerUid, "user.delete");
  logger.info("deleteUserAccount", {by: callerUid, target: targetUid});
  return {deleted: true};
});

/**
 * Owner 2026-11-24 (App Store, Apple guideline 5.1.1(v)): a student or a
 * parent deletes their own account from the profile tab. The app asks for
 * the password first; the sign-in must be at most 10 minutes old. Same rules
 * as the admin's delete: the sign-in and the profile go, results, invoices
 * and attendance stay as the centre's records. Pending students may delete
 * too. Teachers and admins ask an admin.
 */
exports.deleteMyAccount = onCall({timeoutSeconds: 300}, async (request) => {
  const auth = request.auth;
  if (!auth) throw new HttpsError("unauthenticated", "Sign in first.");
  const snap = await db.collection(USERS).doc(auth.uid).get();
  const role = snap.exists ? (snap.data() || {}).role || "student" : "student";
  if (role !== "student" && role !== "parent") {
    throw new HttpsError("permission-denied", "Staff accounts are deleted by an admin.");
  }
  const authTime = Number(auth.token && auth.token.auth_time) || 0;
  if (Date.now() / 1000 - authTime > 600) {
    throw new HttpsError("failed-precondition", "Type your password again first.",
        {reason: "recent-login"});
  }
  await deleteAccountCore(auth.uid, auth.uid, "user.delete.self");
  logger.info("deleteMyAccount", {uid: auth.uid});
  return {deleted: true};
});

exports.onUserSearchIndex = onDocumentWritten(`${USERS}/{uid}`, async (event) => {
  const after = event.data && event.data.after.exists ? event.data.after.data() : null;
  const before = event.data && event.data.before.exists ? event.data.before.data() || {} : null;
  const activeAdmin = (u) => Boolean(u) && u.role === "admin" && u.active !== false;
  if (activeAdmin(before) && !activeAdmin(after)) {
    await closePreviewsOf(event.params.uid)
        .catch((err) => logger.error(`closePreviewsOf ${event.params.uid}`, err));
  }
  if (!after) return;
  const fields = userSearch.searchFieldsOf(after);
  if (!userSearch.sameFields(after, fields)) await event.data.after.ref.update(fields);
  // Build 9 part 2: the drill-downs list students from their summary, so a
  // name, level, approval or on/off change refreshes it.
  if ((after.role || "student") === "student" && before &&
      userSearch.summaryFieldsChanged(before, after)) {
    await safeRefresh(event.params.uid, "profile");
  }
});

/** Admin: writes the search index on every account (once after Build 9). */
exports.rebuildUserSearch = onCall({timeoutSeconds: 540}, async (request) => {
  const {uid, profile} = await requireCaller(request);
  if (profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins rebuild the user search.");
  }
  const snap = await db.collection(USERS).get();
  let written = 0;
  let batch = db.batch();
  let inBatch = 0;
  for (const d of snap.docs) {
    const fields = userSearch.searchFieldsOf(d.data() || {});
    if (userSearch.sameFields(d.data() || {}, fields)) continue;
    batch.update(d.ref, fields);
    written += 1;
    inBatch += 1;
    if (inBatch === 400) {
      await batch.commit();
      batch = db.batch();
      inBatch = 0;
    }
  }
  if (inBatch) await batch.commit();
  await writeAudit({action: "users.search.rebuild", actorId: uid, actorName: latinName(profile),
    targetType: "users", targetId: "all", detail: `${written} of ${snap.size}`});
  return {users: snap.size, written};
});
