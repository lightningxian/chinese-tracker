"use strict";

// Error alerts (2026-12-10). Pure logic, no Firestore: which night jobs
// failed or stopped running, and whether the app reported unusually many
// errors. The handlers in handlers/health.js read `system_health/{job}`
// and `client_errors`, call these, write the summary and ring the admins.

const HOUR = 60 * 60 * 1000;

/**
 * Every scheduled job and how long it may stay silent before it counts as
 * stopped: about twice its interval, plus slack.
 */
const JOBS = {
  checkTeacherCheckIn: {label: "Teacher check-in watch (every 5 min)",
    labelId: "Pemantau absen guru (tiap 5 menit)", maxGapH: 1},
  cleanupExpiredLinkCodes: {label: "Link code clean-up (hourly)",
    labelId: "Pembersihan kode guru (tiap jam)", maxGapH: 3},
  closeForgottenTestSessions: {label: "Forgotten test sessions (hourly)",
    labelId: "Sesi tes yang lupa ditutup (tiap jam)", maxGapH: 3},
  sessionReminders: {label: "Class reminders (hourly)",
    labelId: "Pengingat kelas (tiap jam)", maxGapH: 3},
  expireVouchers: {label: "Voucher expiry (00:30)",
    labelId: "Masa berlaku voucher (00:30)", maxGapH: 50},
  cleanPlacementResults: {label: "Placement clean-up (02:00)",
    labelId: "Pembersihan data tes penempatan (02:00)", maxGapH: 50},
  dailyReminders: {label: "Daily reminders and progress (07:00)",
    labelId: "Pengingat harian dan kemajuan (07:00)", maxGapH: 50},
  generateSessions: {label: "Class generation (Sunday 20:00)",
    labelId: "Pembuatan kelas mingguan (Minggu 20:00)", maxGapH: 24 * 8},
  monthlyReport: {label: "Monthly report (1st, 01:00)",
    labelId: "Laporan bulanan (tanggal 1, 01:00)", maxGapH: 24 * 33},
  healthCheck: {label: "This health check (08:00)",
    labelId: "Pemeriksaan sistem ini (08:00)", maxGapH: 50},
};

/** More app errors than this in 24 hours raise an alert. */
const CLIENT_ERROR_LIMIT = 20;

/** A failing job rings the admins at most this often. */
const ALERT_EVERY_MS = 12 * HOUR;

function ms(v) {
  if (v === null || v === undefined) return null;
  if (typeof v === "number") return v;
  if (typeof v.toMillis === "function") return v.toMillis();
  if (v instanceof Date) return v.getTime();
  return null;
}

/**
 * One job's state from its heartbeat doc.
 * @param {string} name
 * @param {Object|undefined} beat {lastOkAt, lastErrorAt, lastError, lastStartAt}
 * @param {number} nowMs
 * @return {{job: string, label: string, status: string, lastOkMs: ?number,
 *   lastErrorMs: ?number, lastError: string}}
 *   status: ok · failing (last run failed) · late (no success for too long)
 *   · unknown (no record yet, e.g. right after the deploy)
 */
function jobState(name, beat, nowMs) {
  const spec = JOBS[name] || {label: name, maxGapH: 50};
  const b = beat || {};
  const lastOkMs = ms(b.lastOkAt);
  const lastErrorMs = ms(b.lastErrorAt);
  let status = "ok";
  if (lastOkMs === null && lastErrorMs === null) {
    status = "unknown";
  } else if (lastErrorMs !== null && (lastOkMs === null || lastErrorMs > lastOkMs)) {
    status = "failing";
  } else if (lastOkMs !== null && nowMs - lastOkMs > spec.maxGapH * HOUR) {
    status = "late";
  }
  return {
    job: name,
    label: spec.label,
    status,
    lastOkMs,
    lastErrorMs,
    lastError: String(b.lastError || "").slice(0, 300),
  };
}

/**
 * The whole picture for the daily check.
 * @param {{beats: Object<string, Object>, nowMs: number,
 *   clientErrors24h: number}} input
 * @return {{jobs: Array, problems: Array<string>, problemsId: Array<string>,
 *   clientErrors24h: number, ok: boolean}} problemsId = the same in Indonesian
 */
function evaluateHealth({beats, nowMs, clientErrors24h}) {
  const jobs = Object.keys(JOBS).map((n) => jobState(n, (beats || {})[n], nowMs));
  const problems = [];
  const problemsId = [];
  for (const j of jobs) {
    const labelId = JOBS[j.job].labelId;
    if (j.status === "failing") {
      problems.push(`${j.label} failed: ${j.lastError || "no message"}`);
      problemsId.push(`${labelId} gagal: ${j.lastError || "tanpa pesan"}`);
    }
    if (j.status === "late") {
      const since = `${new Date(j.lastOkMs).toISOString().slice(0, 16).replace("T", " ")} UTC`;
      problems.push(`${j.label} has not finished since ${since}`);
      problemsId.push(`${labelId} belum selesai lagi sejak ${since}`);
    }
  }
  const errors = Number(clientErrors24h) || 0;
  if (errors > CLIENT_ERROR_LIMIT) {
    problems.push(`${errors} app errors in the last 24 hours (Centre settings → App errors)`);
    problemsId.push(`${errors} error aplikasi dalam 24 jam terakhir ` +
      "(Pengaturan pusat belajar → Error aplikasi)");
  }
  return {jobs, problems, problemsId, clientErrors24h: errors, ok: problems.length === 0};
}

/**
 * Whether a failure should ring the admins now.
 * @param {?number} lastAlertMs
 * @param {number} nowMs
 * @return {boolean}
 */
function shouldAlert(lastAlertMs, nowMs) {
  return lastAlertMs === null || lastAlertMs === undefined ||
    nowMs - lastAlertMs >= ALERT_EVERY_MS;
}

module.exports = {JOBS, CLIENT_ERROR_LIMIT, ALERT_EVERY_MS, jobState, evaluateHealth, shouldAlert};
