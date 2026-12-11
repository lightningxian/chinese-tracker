"use strict";

// Owner 2026-12-11: the admin corrects a voucher's class history. A class
// charged by mistake is removed (the session goes back on the voucher); a
// class the student did take is added (one session is used). Pure logic,
// tested in test_voucher_history.js; the callable `editVoucherHistory`
// (handlers/payments.js) runs it inside one transaction.

const STATUSES = ["hadir", "alpa"];

function num(v) {
  return Number(v) || 0;
}

/**
 * Remove a ledger entry from a voucher.
 * @param {object} term the voucher (`student_class_terms` data)
 * @param {object|null} entry the `voucher_history` entry
 * @param {string} termId the voucher the admin has open
 * @return {{reason: string}|{charged: boolean, termUpdate: object|null}}
 */
function removalPlan(term, entry, termId) {
  if (!term) return {reason: "no_voucher"};
  if (!entry) return {reason: "not_found"};
  if (entry.kind !== "session" || entry.termId !== termId) return {reason: "not_this_voucher"};
  if (entry.removed === true) return {reason: "already_removed"};
  const charged = num(entry.sessions) < 0;
  if (!charged) return {charged: false, termUpdate: null};
  const remaining = num(term.sessionsRemaining) + 1;
  // A class charged before the ledger (Build 7) was counted in the base.
  const base = entry.legacy === true && term.ledgerBaseUsed !== undefined ?
    {ledgerBaseUsed: Math.max(0, num(term.ledgerBaseUsed) - 1)} : {};
  return {
    charged: true,
    termUpdate: {
      sessionsUsed: Math.max(0, num(term.sessionsUsed) - 1),
      sessionsRemaining: remaining,
      ...base,
      // A used-up voucher is usable again; an expired one stays expired.
      ...(term.status === "depleted" ? {status: "active"} : {}),
    },
  };
}

/**
 * Charge a class to a voucher.
 * @param {object} term the voucher
 * @param {object|null} entry the existing ledger entry of this class and student
 * @param {object|null} session the `class_sessions` data
 * @param {string} status `hadir` or `alpa` (both use a session)
 * @param {string} today Jakarta date `yyyy-MM-dd`
 * @return {{reason: string, otherTermId?: string}|{termUpdate: object}}
 */
function additionPlan(term, entry, session, status, today) {
  if (!term) return {reason: "no_voucher"};
  if (!session) return {reason: "no_class"};
  if (!STATUSES.includes(status)) return {reason: "status"};
  if (session.status === "cancelled") return {reason: "cancelled"};
  if (term.status === "expired") return {reason: "expired"};
  // Past its deadline but not marked yet (the expiry job runs at 00:30).
  if (term.deadlineDate && String(term.deadlineDate) < today) return {reason: "expired"};
  if (String(session.sessionDate || "") > today) return {reason: "future"};
  if (entry && entry.removed !== true && num(entry.sessions) < 0) {
    return {reason: "already_charged", otherTermId: entry.termId || ""};
  }
  // Booked seats are promised to coming classes; only free sessions count.
  if (num(term.sessionsRemaining) - num(term.sessionsBooked) <= 0) return {reason: "no_sessions"};
  const remaining = num(term.sessionsRemaining) - 1;
  return {
    termUpdate: {
      sessionsUsed: num(term.sessionsUsed) + 1,
      sessionsRemaining: remaining,
      ...(remaining <= 0 ? {status: "depleted"} : {}),
    },
  };
}

/**
 * The ledger entry of a class, or for a class charged before the ledger
 * existed (an attendance record on this voucher, no entry) a stand-in.
 */
function entryOrLegacy(entry, attendance, termId) {
  if (entry) return entry;
  const a = attendance || {};
  if (a.classTermId === termId && a.sessionCredited === true) {
    return {kind: "session", termId, sessions: -1, legacy: true,
      status: a.attendanceStatus || "hadir"};
  }
  return null;
}

/** A short reason (≤300 characters), required for both actions. */
function cleanReason(v) {
  return String(v || "").trim().slice(0, 300);
}

/**
 * The ledger fields an admin's add writes (merged, so a line removed before
 * keeps its removal reason). `legacy: false`: the line is now charged
 * through the ledger, so removing it again must not lower `ledgerBaseUsed`
 * a second time (PLAN review 2026-12-11).
 * @param {object} p {studentId, termId, sessionId, sessionDate, status, uid,
 *     name, reason}
 * @return {object}
 */
function addedEntryFields(p) {
  return {
    kind: "session", studentId: p.studentId, termId: p.termId, sessionId: p.sessionId,
    sessionDate: p.sessionDate || "", status: p.status, sessions: -1, removed: false,
    legacy: false, addedByAdmin: true, addedBy: p.uid, addedByName: p.name,
    addedReason: p.reason,
  };
}

module.exports = {removalPlan, additionPlan, entryOrLegacy, addedEntryFields, cleanReason,
  STATUSES};
