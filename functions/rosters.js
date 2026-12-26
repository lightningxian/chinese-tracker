"use strict";
// Owner 2026-12-25 (privacy): what a student or parent may see of the people in a
// class. `attendance` is for staff, the student and their parent (it holds the full
// name, a staff note, the stay time), so the functions keep one small document per
// class, `class_rosters/{sessionId}` {sessionId, names, updatedAt}: display names
// only, no uid. A class with nobody in it has no document.
const {FieldValue} = require("firebase-admin/firestore");
const {peerLabel} = require("./promotion");
const {addDays, jakartaDate} = require("./scheduling");

const ATTENDANCE = "attendance";
const CLASS_ROSTERS = "class_rosters";

/** In the class: a walk-in or a booking, not cancelled or taken off (`inClass` in the app). */
function inClass(a) {
  return Boolean(a) && (a.attended === true || a.booked === true) && a.status !== "cancelled";
}

/**
 * A booking that went back when its class was cancelled. The record stays, but
 * it is no booking: the class may run again (the day opens, the schedule is
 * switched on) and the student books it again. One taken off at the close
 * (`closed`) is not such a record.
 */
function bookingWentBack(a) {
  return Boolean(a) && a.status === "cancelled" &&
    !["booked", "attended", "closed", "sessionCredited"].some((k) => a[k] === true);
}

/** The name classmates see: the Chinese name, else the first word of the Latin one. */
function displayName(a) {
  return peerLabel(a.studentNameChinese, a.studentName) || "Student";
}

/** On the list: in the class, and the account is not deleted (`accountDeleted`). */
function onList(a) {
  return inClass(a) && a.accountDeleted !== true;
}

/** The display names of a class from its attendance records, in a fixed order. */
function rosterNames(records) {
  return records.filter(onList).map(displayName).sort();
}

/** False for a change that cannot touch the list (a note, the stay time, the close). */
function changesRoster(before, after) {
  const line = (a) => onList(a) ? `${a.sessionId || ""}|${displayName(a)}` : "";
  return line(before) !== line(after);
}

/**
 * Counts one class again and writes its list if it changed. The whole read is in the
 * transaction, so two bookings at once cannot leave a list with one name missing.
 */
async function refreshRoster(db, sessionId) {
  const id = String(sessionId || "").trim();
  if (!id || id.includes("/")) return false;
  const ref = db.collection(CLASS_ROSTERS).doc(id);
  return db.runTransaction(async (tx) => {
    const atts = await tx.get(db.collection(ATTENDANCE).where("sessionId", "==", id));
    const cur = await tx.get(ref);
    const names = rosterNames(atts.docs.map((d) => d.data() || {}));
    const old = cur.exists ? (cur.data() || {}).names || [] : [];
    if (JSON.stringify(old) === JSON.stringify(names)) return false;
    if (names.length) tx.set(ref, {sessionId: id, names, updatedAt: FieldValue.serverTimestamp()});
    else tx.delete(ref);
    return true;
  });
}

/** Builds the lists of the classes from [fromDate] on, default 14 days ago (rebuildListIndexes). */
async function rebuildRosters(db, fromDate = addDays(jakartaDate(Date.now()), -14)) {
  const snap = await db.collection(ATTENDANCE).where("sessionDate", ">=", fromDate).get();
  const ids = [...new Set(snap.docs.map((d) => (d.data() || {}).sessionId).filter(Boolean))];
  let written = 0;
  for (let i = 0; i < ids.length; i += 20) {
    const done = await Promise.all(ids.slice(i, i + 20).map((id) => refreshRoster(db, id)));
    written += done.filter(Boolean).length;
  }
  return {classes: ids.length, written};
}

module.exports = {CLASS_ROSTERS, inClass, bookingWentBack, displayName, rosterNames, changesRoster,
  refreshRoster, rebuildRosters};
