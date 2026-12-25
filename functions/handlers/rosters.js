"use strict";

// Owner 2026-12-25 (privacy): keeps `class_rosters`, the names a student or
// parent sees of a class. Logic in ../rosters.js; the one-time build runs in
// rebuildListIndexes.
const {db, logger, onDocumentWritten} = require("../shared");
const rosters = require("../rosters");

exports.onAttendanceRoster = onDocumentWritten("attendance/{id}", async (event) => {
  const dataOf = (snap) => snap && snap.exists ? snap.data() || {} : null;
  const before = dataOf(event.data && event.data.before);
  const after = dataOf(event.data && event.data.after);
  if (!rosters.changesRoster(before, after)) return;
  for (const id of new Set([before, after].map((a) => (a && a.sessionId) || ""))) {
    try {
      await rosters.refreshRoster(db, id);
    } catch (err) {
      logger.error(`class roster ${id}`, err);
    }
  }
});
