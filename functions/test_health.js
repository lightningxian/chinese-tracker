"use strict";
// node functions/test_health.js — error alerts (2026-12-10), pure logic.
const assert = require("assert");
const {JOBS, jobState, evaluateHealth, shouldAlert, CLIENT_ERROR_LIMIT} = require("./health");

const H = 60 * 60 * 1000;
const now = Date.UTC(2026, 11, 10, 1, 0); // 08:00 Jakarta
let passed = 0;
function t(name, fn) {
  fn();
  passed++;
  console.log("ok -", name);
}

t("no record yet is unknown, not a problem", () => {
  const r = evaluateHealth({beats: {}, nowMs: now, clientErrors24h: 0});
  assert.ok(r.jobs.every((j) => j.status === "unknown"));
  assert.strictEqual(r.ok, true);
  assert.strictEqual(r.jobs.length, Object.keys(JOBS).length);
});

t("a job whose last run failed is failing, with its message", () => {
  const s = jobState("expireVouchers", {lastOkAt: now - 48 * H, lastErrorAt: now - 24 * H,
    lastError: "DEADLINE_EXCEEDED"}, now);
  assert.strictEqual(s.status, "failing");
  const r = evaluateHealth({beats: {expireVouchers: {lastOkAt: now - 48 * H,
    lastErrorAt: now - 24 * H, lastError: "DEADLINE_EXCEEDED"}}, nowMs: now, clientErrors24h: 0});
  assert.strictEqual(r.ok, false);
  assert.ok(r.problems[0].includes("Voucher expiry") && r.problems[0].includes("DEADLINE_EXCEEDED"));
});

t("a success after a failure is ok again", () => {
  assert.strictEqual(jobState("expireVouchers",
      {lastOkAt: now - 1 * H, lastErrorAt: now - 25 * H, lastError: "x"}, now).status, "ok");
});

t("an hourly job silent for 4 hours is late; a daily one silent 30 h is not", () => {
  assert.strictEqual(jobState("sessionReminders", {lastOkAt: now - 4 * H}, now).status, "late");
  assert.strictEqual(jobState("dailyReminders", {lastOkAt: now - 30 * H}, now).status, "ok");
  assert.strictEqual(jobState("dailyReminders", {lastOkAt: now - 51 * H}, now).status, "late");
  assert.strictEqual(jobState("monthlyReport", {lastOkAt: now - 30 * 24 * H}, now).status, "ok");
});

t("Firestore timestamps are read too", () => {
  const ts = {toMillis: () => now - 10 * H};
  assert.strictEqual(jobState("sessionReminders", {lastOkAt: ts}, now).status, "late");
});

t("many app errors raise a problem; a few do not", () => {
  assert.strictEqual(evaluateHealth({beats: {}, nowMs: now,
    clientErrors24h: CLIENT_ERROR_LIMIT}).ok, true);
  const r = evaluateHealth({beats: {}, nowMs: now, clientErrors24h: CLIENT_ERROR_LIMIT + 1});
  assert.strictEqual(r.ok, false);
  assert.ok(r.problems[0].includes("app errors"));
});

t("every problem has its Indonesian text", () => {
  const r = evaluateHealth({beats: {expireVouchers: {lastErrorAt: now, lastError: "X"},
    sessionReminders: {lastOkAt: now - 4 * H}}, nowMs: now, clientErrors24h: CLIENT_ERROR_LIMIT + 1});
  assert.strictEqual(r.problems.length, 3);
  assert.deepStrictEqual(r.problemsId, [
    "Pengingat kelas (tiap jam) belum selesai lagi sejak 2026-12-09 21:00 UTC",
    "Masa berlaku voucher (00:30) gagal: X",
    "21 error aplikasi dalam 24 jam terakhir (Pengaturan pusat belajar → Error aplikasi)"]);
  assert.ok(Object.values(JOBS).every((j) => j.labelId && j.labelId !== j.label));
});

t("a failing job rings at most every 12 hours", () => {
  assert.strictEqual(shouldAlert(null, now), true);
  assert.strictEqual(shouldAlert(now - 11 * H, now), false);
  assert.strictEqual(shouldAlert(now - 12 * H, now), true);
});

t("long error messages are cut", () => {
  const s = jobState("expireVouchers", {lastErrorAt: now, lastError: "x".repeat(1000)}, now);
  assert.strictEqual(s.lastError.length, 300);
});

console.log(`${passed} passed`);
