"use strict";

// Error alerts (2026-12-10): the daily health check and its "Check now"
// button. Each scheduled job records its own heartbeat through
// scheduledJob (shared.js); this reads them all, counts the app errors of
// the last 24 hours, writes system_health/_summary for the admin screen and
// rings the admins once a day when something is wrong.
const {
  FieldValue,
  NOTIFICATIONS,
  SYSTEM_HEALTH,
  Timestamp,
  db,
  onCall,
  requireAdmin,
  scheduledJob,
} = require("../shared");
const health = require("../health");

async function runHealthCheck({notify}) {
  const nowMs = Date.now();
  const snap = await db.collection(SYSTEM_HEALTH).get();
  const beats = {};
  for (const d of snap.docs) {
    if (d.id !== "_summary") beats[d.id] = d.data() || {};
  }
  const since = Timestamp.fromMillis(nowMs - 24 * 60 * 60 * 1000);
  const count = await db.collection("client_errors")
      .where("createdAt", ">=", since).count().get();
  const result = health.evaluateHealth({
    beats, nowMs, clientErrors24h: count.data().count,
  });
  await db.collection(SYSTEM_HEALTH).doc("_summary").set({
    checkedAt: FieldValue.serverTimestamp(),
    ok: result.ok,
    problems: result.problems,
    clientErrors24h: result.clientErrors24h,
  });
  if (notify && !result.ok) {
    await db.collection(NOTIFICATIONS).add({
      kind: "system",
      title: `Health check: ${result.problems.length} problem${result.problems.length === 1 ? "" : "s"}`,
      body: result.problems.join(" · ").slice(0, 900),
      titleId: `Pemeriksaan sistem: ${result.problems.length} masalah`,
      bodyId: result.problemsId.join(" · ").slice(0, 900),
      forRole: "admin", userId: "", targetRoute: "/admin/app-errors",
      read: false, createdAt: FieldValue.serverTimestamp(),
    });
  }
  return result;
}

exports.healthCheck = scheduledJob("healthCheck",
    {schedule: "every day 08:00", timeZone: "Asia/Jakarta"},
    async () => {
      await runHealthCheck({notify: true});
    },
);

/** Admin: run the check now (no bell); returns the jobs and problems. */
exports.checkSystemHealth = onCall(async (request) => {
  await requireAdmin(request);
  const r = await runHealthCheck({notify: false});
  return {ok: r.ok, problems: r.problems, clientErrors24h: r.clientErrors24h};
});
