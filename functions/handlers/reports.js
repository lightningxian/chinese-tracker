"use strict";

// Review 2026-12-09: Cloud Functions for reports, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  HttpsError,
  buildMonthlyReport,
  logger,
  onCall,
  scheduledJob,
  reportsLogic,
  requireAdmin,
} = require("../shared");

exports.monthlyReport = scheduledJob("monthlyReport", 
    {schedule: "0 1 1 * *", timeZone: "Asia/Jakarta", timeoutSeconds: 300},
    async () => {
      const month = reportsLogic.previousMonth(Date.now());
      await buildMonthlyReport(month);
      logger.info(`monthlyReport: ${month} written`);
    },
);

/** Admin: (re)build the report of any month. */
exports.rebuildMonthlyReport = onCall({timeoutSeconds: 300}, async (request) => {
  await requireAdmin(request);
  const month = String((request.data || {}).month || "");
  try {
    reportsLogic.monthRange(month);
  } catch (e) {
    throw new HttpsError("invalid-argument", e.message, {reason: "month"});
  }
  return buildMonthlyReport(month);
});
