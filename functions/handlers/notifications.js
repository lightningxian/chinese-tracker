"use strict";

// Review 2026-12-09: Cloud Functions for notifications, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  ANNOUNCEMENTS,
  APP_URL,
  FieldValue,
  NOTIFICATIONS,
  PUSH_TOKENS,
  assignmentReminders,
  dailyProgressPass,
  db,
  getMessaging,
  logger,
  onDocumentCreated,
  scheduledJob,
} = require("../shared");

/**
 * Purge expired teacher link codes (they are only deleted on rotation otherwise).
 */
/**
 * Push every notification addressed to one user (`userId` set) to the
 * devices that opted in on the profile tab (`push_tokens`, uid == userId).
 * Broadcasts (`userId === ""`, e.g. "new student registered" for all
 * admins) are not pushed yet: that needs a per-role token lookup and a cap,
 * and the in-app bell already shows them. Dead tokens are deleted.
 */
exports.onNotificationCreated = onDocumentCreated(
  `${NOTIFICATIONS}/{notificationId}`,
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const n = snap.data() || {};
    const uid = typeof n.userId === "string" ? n.userId : "";
    if (!uid) return;

    const tokensSnap = await db.collection(PUSH_TOKENS)
        .where("uid", "==", uid).limit(50).get();
    if (tokensSnap.empty) return;
    const tokens = tokensSnap.docs.map((d) => d.id);
    const route = typeof n.targetRoute === "string" && n.targetRoute.startsWith("/") ?
      n.targetRoute : "/";
    const link = `${APP_URL}${route}`;

    let result;
    try {
      result = await getMessaging().sendEachForMulticast({
        tokens,
        notification: {
          title: String(n.title || "Easy Study"),
          body: String(n.body || ""),
        },
        data: {
          kind: String(n.kind || ""),
          link,
          notificationId: event.params.notificationId,
          // The app in front shows these when it is in Indonesian.
          titleId: String(n.titleId || ""),
          bodyId: String(n.bodyId || ""),
        },
        webpush: {fcmOptions: {link}},
      });
    } catch (err) {
      logger.warn("onNotificationCreated: send failed", err);
      return;
    }

    const dead = new Set([
      "messaging/registration-token-not-registered",
      "messaging/invalid-registration-token",
      "messaging/invalid-argument",
    ]);
    const batch = db.batch();
    let removed = 0;
    result.responses.forEach((r, i) => {
      if (!r.success && r.error && dead.has(r.error.code)) {
        batch.delete(tokensSnap.docs[i].ref);
        removed++;
      }
    });
    if (removed) await batch.commit();
    logger.info(
        `onNotificationCreated: ${result.successCount} sent, ` +
        `${result.failureCount} failed, ${removed} tokens removed`,
    );
  },
);

/**
 * 07:00 Jakarta: one reminder per assignment that is due within the next
 * 24 hours and has no result yet. The reminder is a `notifications` doc
 * (so it shows in the bell too); onNotificationCreated pushes it. The
 * assignment remembers the day it was reminded (`reminderSentOn`) so a
 * re-run never sends twice.
 */
exports.dailyReminders = scheduledJob("dailyReminders", 
  {schedule: "every day 07:00", timeZone: "Asia/Jakarta", timeoutSeconds: 540},
  async () => {
    try {
      await assignmentReminders();
    } catch (err) {
      logger.error("dailyReminders: reminders", err);
    }
    // Build 4: every student's progress summary and the warning notices.
    await dailyProgressPass();
  },
);

/**
 * Owner 2026-11-24: an announcement the admin posts on **News** with
 * "also send a notification" rings the bell of everyone who sees it (one
 * role-wide notice per role, like closing a day).
 */
exports.onAnnouncementCreated = onDocumentCreated(`${ANNOUNCEMENTS}/{id}`, async (event) => {
  const a = event.data ? event.data.data() || {} : {};
  if (a.kind === "closure" || a.notify !== true) return;
  const roles = a.audience === "students" ? ["student", "parent"] :
    a.audience === "teachers" ? ["teacher"] : ["student", "teacher", "parent"];
  const batch = db.batch();
  for (const role of roles) {
    batch.set(db.collection(NOTIFICATIONS).doc(`ann_${event.params.id}_${role}`), {
      kind: "announcement", title: String(a.title || "").slice(0, 120),
      body: String(a.body || "").slice(0, 1000),
      // As the admin typed it, whatever the language: the app shows the text above.
      titleId: "", bodyId: "", forRole: role, userId: "",
      targetRoute: `/${role}`, read: false, createdAt: FieldValue.serverTimestamp(),
    });
  }
  await batch.commit();
});
