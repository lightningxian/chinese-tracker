"use strict";

// Owner 2026-12-25 (privacy): keeps `class_rosters`, the names a student or
// parent sees of a class. Logic in ../rosters.js; the one-time build runs in
// rebuildListIndexes.
const {db, logger, onDocumentWritten} = require("../shared");
const rosters = require("../rosters");

const TRIES = 3;

exports.onAttendanceRoster = onDocumentWritten("attendance/{id}", async (event) => {
  const dataOf = (snap) => snap && snap.exists ? snap.data() || {} : null;
  const before = dataOf(event.data && event.data.before);
  const after = dataOf(event.data && event.data.after);
  if (!rosters.changesRoster(before, after)) return;
  let failed = null;
  for (const id of new Set([before, after].map((a) => (a && a.sessionId) || ""))) {
    // A short database problem must not leave a wrong name list behind.
    for (let turn = 1; turn <= TRIES; turn++) {
      try {
        await rosters.refreshRoster(db, id);
        break;
      } catch (err) {
        if (turn === TRIES) {
          logger.error(`class roster ${id}`, err);
          failed = err;
        } else {
          await new Promise((done) => setTimeout(done, turn * 500));
        }
      }
    }
  }
  if (failed) throw failed; // counted as a failed run, never silently lost
});
