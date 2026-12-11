"use strict";

// Owner 2026-12-11: the admin removes or adds a class on a voucher.
const assert = require("node:assert/strict");
const v = require("./voucher_history");

const term = {sessionsUsed: 3, sessionsRemaining: 5, sessionsBooked: 1, status: "active"};
const charged = {kind: "session", termId: "T1", sessions: -1, status: "hadir"};

// Removal: one session comes back.
assert.deepEqual(v.removalPlan(term, charged, "T1"),
    {charged: true, termUpdate: {sessionsUsed: 2, sessionsRemaining: 6}});
// A used-up voucher becomes active again; an expired one does not.
assert.equal(v.removalPlan({...term, sessionsRemaining: 0, status: "depleted"}, charged, "T1")
    .termUpdate.status, "active");
assert.equal(v.removalPlan({...term, status: "expired"}, charged, "T1").termUpdate.status,
    undefined);
// An excused class (no session used) is removed without touching the voucher.
assert.deepEqual(v.removalPlan(term, {...charged, sessions: 0, status: "izin"}, "T1"),
    {charged: false, termUpdate: null});
// Refusals.
assert.equal(v.removalPlan(term, null, "T1").reason, "not_found");
assert.equal(v.removalPlan(term, charged, "T2").reason, "not_this_voucher");
assert.equal(v.removalPlan(term, {...charged, kind: "purchase"}, "T1").reason, "not_this_voucher");
assert.equal(v.removalPlan(term, {...charged, removed: true}, "T1").reason, "already_removed");
assert.equal(v.removalPlan(null, charged, "T1").reason, "no_voucher");
// Never below zero.
assert.equal(v.removalPlan({...term, sessionsUsed: 0}, charged, "T1").termUpdate.sessionsUsed, 0);

// Addition: one session is used.
const session = {sessionDate: "2026-12-10", status: "done"};
const today = "2026-12-11";
assert.deepEqual(v.additionPlan(term, null, session, "hadir", today),
    {termUpdate: {sessionsUsed: 4, sessionsRemaining: 4}});
assert.deepEqual(v.additionPlan(term, null, session, "alpa", today).termUpdate.sessionsUsed, 4);
// The last free session uses the voucher up.
assert.deepEqual(v.additionPlan({...term, sessionsRemaining: 2, sessionsBooked: 1}, null,
    session, "hadir", today).termUpdate, {sessionsUsed: 4, sessionsRemaining: 1});
assert.equal(v.additionPlan({...term, sessionsRemaining: 1, sessionsBooked: 0}, null,
    session, "hadir", today).termUpdate.status, "depleted");
// Past its deadline but not marked expired yet (before the 00:30 job).
assert.equal(v.additionPlan({...term, deadlineDate: "2026-12-10"}, null, session, "hadir", today)
    .reason, "expired");
assert.ok(v.additionPlan({...term, deadlineDate: today}, null, session, "hadir", today).termUpdate);
// A class charged before the ledger (no entry) counts as charged.
assert.deepEqual(v.additionPlan(term,
    v.entryOrLegacy(null, {classTermId: "T1", sessionCredited: true}, "T1"), session, "hadir",
    today), {reason: "already_charged", otherTermId: "T1"});
assert.ok(v.additionPlan(term, v.entryOrLegacy(null, {classTermId: "", sessionCredited: false}, ""),
    session, "hadir", today).termUpdate);

// Today's class may be added; a later one is booked instead.
assert.ok(v.additionPlan(term, null, {...session, sessionDate: today}, "hadir", today).termUpdate);
assert.equal(v.additionPlan(term, null, {...session, sessionDate: "2026-12-12"}, "hadir", today)
    .reason, "future");
// Refusals.
assert.equal(v.additionPlan(term, null, session, "izin", today).reason, "status");
assert.equal(v.additionPlan(term, null, {...session, status: "cancelled"}, "hadir", today).reason,
    "cancelled");
assert.equal(v.additionPlan({...term, status: "expired"}, null, session, "hadir", today).reason,
    "expired");
assert.equal(v.additionPlan({...term, sessionsRemaining: 1, sessionsBooked: 1}, null, session,
    "hadir", today).reason, "no_sessions");
assert.equal(v.additionPlan(term, null, null, "hadir", today).reason, "no_class");
assert.equal(v.additionPlan(null, null, session, "hadir", today).reason, "no_voucher");
// Already charged (to this or another voucher): remove it there first.
assert.deepEqual(v.additionPlan(term, {...charged, termId: "T9"}, session, "hadir", today),
    {reason: "already_charged", otherTermId: "T9"});
// A removed entry, an excused class or a class with no voucher may be charged.
assert.ok(v.additionPlan(term, {...charged, removed: true, sessions: 0}, session, "hadir", today)
    .termUpdate);
assert.ok(v.additionPlan(term, {...charged, sessions: 0, status: "izin"}, session, "hadir", today)
    .termUpdate);
assert.ok(v.additionPlan(term, {kind: "session", termId: "", sessions: 0, noVoucher: true},
    session, "alpa", today).termUpdate);

// A class charged before the ledger: found from the attendance record.
const legacy = v.entryOrLegacy(null, {classTermId: "T1", sessionCredited: true}, "T1");
assert.equal(legacy.legacy, true);
assert.equal(v.entryOrLegacy(null, {classTermId: "T2", sessionCredited: true}, "T1"), null);
assert.equal(v.entryOrLegacy(null, {classTermId: "T1", sessionCredited: false}, "T1"), null);
assert.equal(v.entryOrLegacy(charged, null, "T1"), charged);
assert.deepEqual(v.removalPlan({...term, ledgerBaseUsed: 2}, legacy, "T1").termUpdate,
    {sessionsUsed: 2, sessionsRemaining: 6, ledgerBaseUsed: 1});
assert.equal(v.removalPlan(term, legacy, "T1").termUpdate.ledgerBaseUsed, undefined);
// Remove a pre-ledger class, add it back, remove again: the base drops once.
{
  const removedLegacy = {...legacy, removed: true, sessions: 0};
  const readded = {...removedLegacy, ...v.addedEntryFields({studentId: "S1", termId: "T1",
    sessionId: legacy.sessionId, sessionDate: "2026-12-01", status: "hadir", uid: "A",
    name: "Admin", reason: "back"})};
  assert.equal(readded.legacy, false);
  assert.equal(readded.removed, false);
  assert.equal(readded.sessions, -1);
  assert.equal(v.removalPlan({...term, ledgerBaseUsed: 1}, readded, "T1").termUpdate
      .ledgerBaseUsed, undefined);
}

assert.equal(v.cleanReason("  wrong student  "), "wrong student");
assert.equal(v.cleanReason("x".repeat(400)).length, 300);

console.log("voucher history: all checks passed");
