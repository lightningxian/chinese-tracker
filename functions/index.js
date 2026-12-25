"use strict";

// Review 2026-12-09: the Cloud Functions live in handlers/*.js by topic
// (shared setup and helpers in shared.js). Firebase deploys whatever this
// file exports, so every handler file is re-exported here.
Object.assign(exports, require("./handlers/accounts"));
Object.assign(exports, require("./handlers/notifications"));
Object.assign(exports, require("./handlers/payments"));
Object.assign(exports, require("./handlers/exercises"));
Object.assign(exports, require("./handlers/exercise_review"));
Object.assign(exports, require("./handlers/tests"));
Object.assign(exports, require("./handlers/placement"));
Object.assign(exports, require("./handlers/progress"));
Object.assign(exports, require("./handlers/timetable"));
Object.assign(exports, require("./handlers/teaching_day"));
Object.assign(exports, require("./handlers/reports"));
Object.assign(exports, require("./handlers/health"));
Object.assign(exports, require("./handlers/quiz"));
Object.assign(exports, require("./handlers/preview"));
Object.assign(exports, require("./handlers/rosters"));
