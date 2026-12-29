# Change log

Append-only log of changes, newest first (Cursor until 2026-10-16, Claude after).
Each entry lists what changed, why, and what to check when reviewing (security, rules,
edge cases, and any manual/deploy steps still required).

---

## 2026-12-27 — Claude (BUILD chat): the last review points E to G, in the same release (v0.1.112)

**Live since 2026-12-29** together with the entry below (functions, then web + APK 0.1.112 build 396, then
`firestore.rules`). Checked: 105 functions active and answering, both addresses the same version, app file and APK
(release signer, SHA-256 a1ba3c76…), a stranger is refused on ten collections, no server errors. The
owner pressed **Rebuild progress summaries** the same day (15:41 Jakarta, finished without errors in the server log).

**What changed: the weekly classes (E)**
- A class moved onto another day of its own schedule no longer replaces that day's ordinary class. Only a class whose
  first day is no longer a day of the schedule stands in for it (moved first, the schedule changed after):
  the generator writes that day on the class (`standsFor`), and `sched.dayStoodFor` / `stoodInFor` read it. A stand-in
  does not clash with its own schedule; moving it on, cancelling it, closing the day or changing the schedule's time
  makes no second class. When the schedule leaves that day, it is treated as an ordinary class (flagged when booked,
  cancelled when empty).
- Opening a closed day brings back no class of a schedule that was switched off meanwhile.
- A weekly class that cannot be made (teacher or room taken by the moved one) is named in the warning of the save and
  in one notice to the admins; it is made as soon as the other class moves away or is cancelled.

**What changed: one class (G)**
- **Move class** names a helper teacher who cannot come and may leave them off ("Move anyway"); moved back to its old
  place, the class has them again. An installed app from before gets the old refusal.
- Limits on the server: 200 seats, a room of the Rooms list, a date within a year, level up to 20 characters; only an
  admin adds helper teachers. One room in two spellings ("main", "Main") is one room in every clash check.
- An early check-in is dropped when the time or the teacher changes, kept when only the room does.
- The notices of a move are stored in the same transaction, so nobody is missed and nobody is told twice.
- Opening a closed day keeps a class off the booking list if it was off before. A failed class list is tried three
  times and then shows as an error in the logs.

**What changed: rights (G)**
- `class_rosters`: a student or parent reads the names only of a class they can open (on the booking list, or one they
  or their child are on). A missing attendance record answers "denied" like an existing one.
- Staff add a walk-in only before the close, with texts of a normal length.
- An admin who is switched off, deleted or loses the role: their running previews close at once.

**Why:** the PLAN chat's last two reads of v0.1.111, and two independent reviews of this change (their points are fixed
and have tests). A third look, with random sequences, found four older gaps in the same rule: fixed too.

**Checked:** analyzer 16 infos; 841 app tests (3 skipped); 30 server test files; 140 rules tests (1 skipped); the
end-to-end run on fresh emulators (121 steps); 8,000 random sequences of moving, cancelling, closing days and changing
the schedule, with every booking counted after each step.

**For review:** no new function (105) and no new index. Storage rules unchanged since the entry below.

---

## 2026-12-26 — Claude (BUILD chat): the four review points A to D, and what stays after a deletion (v0.1.112)

**Live since 2026-12-29** (see the entry above). Functions, rules, web and APK. Order: functions, then web + APK, then rules (the rules refuse the
old app's direct level change). Afterwards an admin presses **Rebuild progress summaries** once: it also removes the
traces of accounts deleted earlier (cannot be undone). 105 functions, no new index. Includes the 2026-12-23 entry
below (photo and written answers).

**What changed**
- **Levels (A):** Set level (Users) and Edit user go through `promoteStudent` with `direction: "set"` (1 to 200
  students, optional reason): history line, promotion count restarted, notice to the student and a linked parent. The
  rules let nobody, not even an admin, write `users.level` directly. Set level names the students it could not change
  and keeps them ticked. The reason (`level_history`) is readable by staff only.
- **Tests (B):** `openTestSession` refuses a paper with questions that need an answer and have none (`no-answers`, with
  the number). A part without any key (`noKey`) never gives a pass, also after a mark or a rescore.
- **Deleting an account (C):** `deleteTracesOf` (`functions/shared.js`) removes the summary, promotion data, level
  history, board rows, notes, assignments, lesson progress, notices, push tokens, waiting lists, coming bookings (seat
  and voucher count given back) and the phone number of a placement test; the name leaves `class_rosters`. The profile
  goes last, so a failed run can be repeated. Kept as the centre's records: invoices, vouchers, attendance, test and
  exercise results, marking items of tests; also untouched: `grades`, `evaluations`, `client_errors`, the audit log.
  `deleted_accounts/{uid}` (functions only) marks who is done.
- **Small (D):** teacher warnings count only classes the student came to; one bad visitor record no longer stops the
  daily job; the waiting page says the admin sets the level; built-in price names and the board date follow the
  language; the marking queue shows the Chinese name first (answers sent from now on).

**Why:** the PLAN chat's review of v0.1.111, and an independent review of this change (ten points, all fixed).

**Checked:** analyzer 16 infos; 840 app tests (3 skipped); 30 server test files; 140 rules tests (1 skipped); the
end-to-end run on the emulator; Set level and Edit user by hand on the emulator.

**For review:** a new collection about a person must be added to `deleteTracesOf`.

---

## 2026-12-25 — Claude (BUILD chat): app gaps and safety points together (v0.1.111)

**Live since 2026-12-26** (functions 2026-12-25 evening, both rebuilds pressed by the owner, then rules, Storage rules,
web and APK 0.1.111 build 386). Checked: 105 functions active, both addresses the same version and APK (release
signer), rules refuse a stranger, 99 indexes on live = the repo, no server errors.

**What changed: classes**
- **Move class** (admin): one class goes to another day, time, room or teacher (`moveSession`). Booked students who
  cannot come along (another class then, or the voucher ends first) are named first; "Move anyway" gives their session
  back and tells them why. Teachers, students and linked parents are told.
- **Add one class** (admin Timetable): teacher, room, seats, level and "Students can book it" (`saveClass`). Teachers use
  the same form for their own classes. The app no longer writes classes directly.
- **Day off** counts for substitutes, moves and one-off classes, and turns classes that already exist into "needs a
  teacher" (`onTeacherDayOffWritten`). A substitute who is already busy is not offered and is checked again on saving.
- The daily and Sunday runs keep a substitute and a moved class. A schedule that changes weekday or period cancels its
  empty old-day classes; classes with students stay and are flagged. Switching a schedule off and on, or closing and
  opening a day, brings the classes and class-day bookings back.
- Teachers hear about a new, changed or removed schedule.

**What changed: warnings and notices**
- Progress warnings reach the teachers of the student's last 30 days (`recentTeacherIds`), else the admins. The list of
  students needing attention has My classes | All students. A voucher at 0 sessions still warns.
- Every notice and every clash reason is written in Indonesian and English; the app shows the chosen language.

**What changed: safety**
- Rules: no direct class writes; attendance only for staff, the student and the parent; classmates from
  `class_rosters` (names only); notes and stay time only by the staff of that class; a sign-in without a profile reads
  nothing; profile photos and question-bank files cannot be listed; a visitor's phone number moved to
  `placement_contacts` (admins).
- A move down a level restarts the promotion count. A Quiz round keeps its own questions. A question without an answer
  key is left out of a test's marks. A repeated old send never touches a newer exam attempt.
- Deleting an account also deletes the Quiz data. "View as" needs its audit entry. A preview sign-in left on Android is
  cleared at the next start.
- `deploy_web.sh` refuses an APK with the wrong version, build number or signature (`scripts/check_apk.sh`).
- `checkExerciseAnswer` removed (nothing used it). The approval page no longer says to pick a teacher.

**Why**
- The gap check against the approved proposal (2026-12-25) and the PLAN chat's review of v0.1.85 to v0.1.110. Owner:
  "Fix both".

**For review**
- 29 node test files, 836 Flutter tests (3 skipped), analyzer 16 infos, 140 rules tests (1 skipped), emulator flow of 121
  steps. Three independent reviews; 19 findings, 16 fixed, 3 are deploy order. Tried on the emulator: add a class,
  clash, move with and without a student left behind, student, teacher and parent pages, Indonesian.
- **Deploy order, outside class hours:** all functions (removes `checkExerciseAnswer`), Rebuild list indexes and Rebuild
  progress summaries, then rules, Storage rules, web and APK.
- **Old Android app until it is updated:** cannot save a new or edited class and does not show classmates.
- Not done: no phone was used. The app does not check the package name or signer of a downloaded update itself
  (`ota_update` has no step between download and install; Android refuses another signer for the same app). Push texts stay
  English.


## 2026-12-25 — Claude (BUILD chat): invented names in the public test files

**What changed**
- `test/name_pinyin_test.dart`, `test/term_sheet_test.dart` and the comment in
  `lib/core/utils/name_pinyin.dart` use invented names (same family names, so the
  surname readings are still tested); `docs/` no longer names a teacher in the
  v0.1.85 and v0.1.86 entries.
- `test/story_pages_test.dart`: the story and its four questions are made up.

**Why**
- Review of v0.1.85 to v0.1.110 by the PLAN chat (docs/PLAN.md section 1, points 2
  and 8): the repository is public and those names came from the paper term list.

**For review**
- No behaviour change, nothing to deploy. The old names are still in the git
  history; the owner decides about that.


## 2026-12-24 — Claude (BUILD chat): Exercise Book reader (v0.1.110)

**Live 2026-12-24** (owner: "Yes, deploy both"): web and APK 0.1.110 (build 380, release signer, SHA-256 `38235b7b…`)
on both addresses. No rules or functions changed.

**What changed**
- **Scan paper** and **Scan without AI** recognise the centre's own **Exercise Book** PDFs and read the text stored in
  the file, not a picture of it (`lib/services/exercise_book/`). Other papers go the same way as before.
- One worksheet per package (Paket A = `EB2-4-A`), one per story in the Stories book. A story stays with its questions,
  a picture with its question, the word box with its package.
- Answers come from the KUNCI pages at the end of the book. A book without them takes an answer PDF in slot 2.
- New **Check the exercise book** page before saving: questions and answers counted, every package opens, an answer can
  be changed. What the reader is not sure of is marked, never guessed.
- **No more silent "A":** in the old worksheet reader a choice question with no clear answer is saved as "answer
  missing" (`keyMissing`), which blocks assigning until it is filled in.
- In the player, choices that are a printed lettered list keep the printed order.
- The bank list reads itself again after a big import, first package on top.

**Why:** owner sent 11 Exercise Book PDFs: "when im uploading to question bank, the question is broken", then
"Build it". The old readers saw words in the wrong order and lost packages, pictures and answers.

**For review**
- All 11 books compared with the printed pages: 909 questions, none missing or doubled; the 550 printed answers right.
  The books, their text and the draft answer keys are not in git; tests use made-up pages
  (`test/support/book_page_builder.dart`).
- Tried in the emulator app: five books scanned and saved, five kinds played as a student, right answers = 100.
- Left out on purpose: the pinyin above the characters, the small extra tasks under the stories (the check page says so).
- Books 2-1 and 2-2 have no printed key. Draft keys were made for the owner; a teacher must check them first.
- No change to rules, functions or indexes. Worksheets scanned with the old reader stay broken: delete and scan again.

## 2026-12-23 — Claude (BUILD chat): Preview, parents too (v0.1.109)

**Live 2026-12-24** (owner: "Yes", then "go"): `firestore.rules` and `storage.rules`, then the five changed functions
(`getExerciseReview` and the four preview ones; still 102 in all), then web and APK 0.1.109 (build 378, release
signer, SHA-256 `5d168e11…`) on both addresses. The 116-step emulator check passed first. The owner's check of a
parent's preview on the live site is still open.

**What changed**
- People → **Preview** has **Add Admin Parent**. Its children are the admin's own Admin Students, set each time it
  opens, at the HSK level picked on their cards. No Admin Student = "No child yet" on the card.
- A parent's profile page has **View as this parent**: the parent's app with their real children, look only, written
  in the audit log (`preview.view`).
- In a parent's preview, sign out, change password and delete account are hidden; Pay now, buying and booking answer
  "This is only a preview".
- Server: role `preview_parent`; `isPreviewParentOf` in the rules looks up the real parent's children at each read;
  `getExerciseReview` is the only function open to it. An app older than this one ignores the new role.

**Why:** owner: "For the preview add the parents too".

**For review**
- Rules tests compare the preview with the real parent path by path (127 pass, 1 skipped). 709 Flutter tests, all
  Node tests. Tried in the emulator app: buying was refused, and only the preview account and one audit line changed.
- Two reviewers: no security finding; one wrong level on the sample child, fixed.
- Not tried on the live site (that needs the owner's sign-in) or on a phone.

---

## 2026-12-23 — Claude (BUILD chat): a test page for recording a voice on phones

**Online 2026-12-24 until 2027-01-07** (owner: "Yes"), on its own temporary link (Hosting channel `voice-test`), not
part of the app. Its test failed at first: deleting a browser's temporary folder with `rmSync` stopped the test's own
timers, so a Stop came half a second late. It now deletes without blocking; the checks are the same. Throwaway: delete `tool/speaking_test/` when the answers are in.

**What changed**
- `tool/speaking_test/`: one page (Indonesian and English) where a tester hears 你好, records it in two ways (raw
  samples as WAV, and the browser's own recorder), plays both and hears the word again. It makes a short text that
  the tester sends by hand. The voice stays in the page's memory; the page's headers block every connection.
- `node tool/speaking_test/test.mjs` checks it in Chrome with a fake microphone (10 checks, ~25 s).
- `tool/speaking_test/deploy.sh` puts it on a temporary preview link. Never use `firebase deploy` with that folder's
  `firebase.json`: it would replace the live site.

**Why:** the owner wants speaking practice. Recording on iPhones is the biggest unknown, so it is tested first.
Advice given: pair speaking in class now; a "Say it" button on the Quiz words after the thesis trial (voice stays on
the phone, no score); teacher-marked recordings later, only if teachers have the time. No automatic tone scores.

**For review**
- Three reviewers found 16 points (for example a stopped level bar reported as a dead microphone); all fixed, the
  main ones with a check.
- Not tried on a real phone. It tests the browser, not the Android app.
## 2026-12-23 — Claude (side session): deleting an account also deletes the photo and the written answers

**Not live yet.** Functions only: `deleteMyAccount`, `deleteUserAccount` and `removePreviewAccount` share the code.
No new function, rule or index. The owner says yes before the deploy.

**What changed** (`deleteAccountCore` in `functions/shared.js`)
- **Profile photo:** every file under Storage `profile_photos/{uid}/` is deleted.
- **Written answers to exercises** in the teachers' marking queue (`marking_items` with `source: 'package'`) are
  deleted, open and marked ones, at most 300 at a time.
- **Written answers of a supervised test stay** (`source: 'test'`): they belong to the test result the centre keeps.
  A teacher can still mark an open one, and the result then becomes final.
- **Storage does not answer or fails:** the account is deleted all the same. The function waits 20 seconds at most,
  writes an error line in the functions log, and the audit log line of the deletion names the folder that may be left.
- Running it again for the same account does no harm and removes files left the first time.

**Why:** both stayed behind after an account was deleted. Many students are children, and the delete dialog and the
privacy policy name only invoices, test results and attendance as kept.

**For review**
- New `functions/test_delete_account.js`: failed before the change, passes now. All 25 `functions/test_*.js` files pass.
  Also run against the Auth, Firestore and Storage emulators: only that person's photo files and exercise items went.
- A deleted student's exercise result that waited for marking keeps the status "waiting for marking" for good; it was
  never counted in an average.
- Accounts deleted before this change: their photo and answers, if any, are still on the live project.
- **Still left after a deletion, and not named in the dialog or the privacy policy** (not changed, owner to decide):
  - With a name or free text: `progress_summary` (still marked as listed, so dashboard lists can show the person),
    `progress_notes` (teacher notes), `leaderboards` rows, `level_promotions`, `waitlist`, `grades`, `evaluations`,
    a claimed placement result (its own clean-up skips claimed ones; it can hold a WhatsApp number), `client_errors`
    and the audit log (both with the email address).
  - Under the account id only: `exercise_results` (the admin's delete dialog does say these stay), `exercise_attempts`,
    `quiz_progress`, `quiz_attempts`, `quiz_results`, `promotion_progress`, `level_history`, `notifications`,
    `push_tokens`, vouchers and their history.

---

## 2026-12-22 — Claude (BUILD chat): Preview, the app as a student or a teacher (v0.1.108)

**Live 2026-12-23** (owner: "Yes, deploy all"): `firestore.rules` and `storage.rules`, then all functions (four new,
102 in all, all active), then web and APK 0.1.108 (build 375, release signer, SHA-256 `6b70c721…`) on both
addresses; release v0.1.108. No index change. The owner's check of a preview on the live site is still open.

**What changed**
- **People → Preview** (`/admin/preview`): the admin adds and removes their own **Admin Student** (HSK level) and
  **Admin Teacher**, at most 6, and opens them. The real student or teacher app shows, with a bar on top and
  **Back to admin**; the admin stays signed in, a reload is admin again, and a preview closes after 4 hours.
- **View as this student / teacher** on a profile page: the same preview standing for a real person, look only,
  written in the audit log (`preview.view`).
- The sample student gets the newest published exercises of the chosen level as homework, plays the Quiz (saved
  for the preview account only) and tries exercises with the full review; no result is stored. All else answers
  "This is only a preview".
- **How it stays safe:** the preview runs on a second Firebase app with its own sign-in (`ActiveFirebase`,
  `PreviewController`). Its roles `preview_student` / `preview_teacher` are in no list, count, trigger or report.
  The rules give them reads only; `requireCaller` refuses them outside a short list. Invariants:
  `.claude/rules/auth-and-link-codes.md`.
- Pages and services take Firebase from `ActiveFirebase`, never `FirebaseX.instance` (a test guards this).

**Why:** the owner wants to see what a student and a teacher see without signing out as admin.

**For review**
- Independent review: 15 findings, all fixed. The important one: an admin could have dressed up another person's
  profile as a preview account and received a password for it. Now closed in the rules and in `startPreview`.
- On the emulator server a preview of each kind was compared with the real student and teacher (same records), 24
  real actions and 14 direct writes were refused each time, and of all 33 collections only the audit log and the
  rate-limit counters changed.
- Known: a preview whose admin signed out in another tab stays open on the server until its 4 hours end. Files
  (Storage) stay readable for the same time if the admin lost the admin role meanwhile.
- 703 Flutter tests, 24 Node test files, 125 rules tests; walked through in the emulator app as sample student, as a
  real student (phone size) and as a real teacher.
- `test_supervised_flow.mjs` failed when started just before midnight (its class was cut off at 24:00); it now
  compares with the real class length.
- Not tried: a real Android phone, and the live project (`updateUser`). Owner check: `docs/OWNER_PROCEDURES.md`
  part I.

---

## 2026-12-22 — Claude (BUILD chat): five parts for the students (v0.1.107)

**Live 2026-12-22:** all 98 functions (one new: `quizLevelWords`; no rules or index change), then web and APK
0.1.107 (build 372, release signer, SHA-256 `b8139ba4…`) on both addresses; release v0.1.107. The test-player
fix and the `semver` update below went live with it. The owner still presses **Rebuild progress summaries**
(Settings).

**What changed**
- **Quiz, words first:** a learning level opens with one card per new word (character, pinyin, both meanings,
  sound when the device has a Chinese voice); Skip only on a level already passed. **Words**
  (`/student/quiz/:hsk/words`) lists the words of the opened levels, never of a closed one (`quizLevelWords`).
- **Quiz, missed words:** a word leaves the list after two right answers at least three days apart (the rule of
  My mistakes), at most 10 a round, those due first. Stored in `quiz_progress.missedInfo`; `missed` stays a plain
  list for older apps; words removed from the word list are dropped.
- **Student home:** a **Today** card: the next class, and one thing to do (overdue homework, homework due within
  3 days, My mistakes, other homework, else the Quiz). Grades and Materials moved to the bottom.
- **Wrong text fixed:** the empty home no longer tells students to set their HSK level (only an admin can).
- **Chat with us** on the student and parent profile, **Ask about this class** on the class page: WhatsApp with a
  ready line, never a name or the class title.
- **Practice:** the Quiz and My mistakes count as last practice, so they stop the 14-day "no practice" warning
  (a change from the thesis spec, noted in `functions/progress.js`). Averages and charts stay the same. The
  teacher's **Active this week** number and its list now use one rule.

**For review**
- 609 Flutter tests, 23 Node test files, 113 rules tests, emulator flow 116 of 116; the new screens tried in the
  emulator app as student, parent and teacher.
- Known: the home streak counts exercises and the last My mistakes round, not Quiz days. The centre summary PDF
  still counts packages and lessons only. A hand-made class whose time is edited keeps the old time on the home.
- Not tried on a real phone: the sound on the word cards.

---

## 2026-12-22 — Claude (side session): the 40 GitHub dependency alerts checked, 34 fixed

**Live 2026-12-22** with v0.1.107: one small library update (`semver`) in the functions.

**What was found** (1 critical, 12 high, 22 moderate, 5 low)

| Where | Alerts | Runs in | Result |
|---|---|---|---|
| `.figma-import/` (old Figma design export): `vite` 13, `react-router` 18; the critical one and 11 of the 12 high ones | 31 | Nowhere: never built or deployed, and `react-router` is not even imported | Fixed |
| `rules-tests/`: `@grpc/grpc-js` (1 high, 1 low) | 2 | Only the rules tests, on this PC and on GitHub | Fixed |
| `functions/`: `semver` (moderate) | 1 | Live functions; `jsonwebtoken` calls it with three fixed texts, never with user input | Fixed, live after the next functions deploy |
| `functions/`: `glob` 1, `minimatch` 2 (moderate) | 3 | Installed with the live functions, but no code loads them | Left |
| Root `package.json`: `glob` 1, `minimatch` 2 (moderate) | 3 | Nowhere: nothing in the repo uses this package | Left |

None of the 40 is in the web app or the Android app.

**What changed**
- `.figma-import/package.json`: `vite` 6.3.5 → 6.4.6 (also the pnpm override), `react-router` 7.13.0 → 7.18.8.
- `rules-tests/package.json`: an `overrides` line sets `@grpc/grpc-js` to ^1.14.7 (was 1.9.16). `firebase` 11
  asks for ~1.9.0; the other way out is `firebase` 13, a major upgrade.
- `functions/package-lock.json`: `semver` 7.8.5 → 7.8.6. No other package in `functions/` moved.

**Why the last six stay**
- `glob` and `minimatch` come through `google-gax` 5 → `rimraf` 5, and the newest `google-gax` 5 still asks
  for it. `npm audit fix` says it can fix them but changes nothing. The only ways are a forced major
  version or waiting for Google's update. `google-gax` lists `rimraf` but its code never loads it.
- The root `package.json` (one line, `@google-cloud/firestore`, from the first commit) and its lock file
  were deleted with the owner's yes (2026-12-22): nothing used them. That closes three more alerts.

**For review**
- Checks: 22 Node test files and PN-01, 113 rules tests (1 skipped), emulator flow (116 of 116 steps); the design
  export builds with the new versions in a scratch copy.
- `npm audit`: `rules-tests` 0; `functions` and root 6 moderate each (npm also counts the packages that
  pull `glob` in).
- Dependabot does not see scripts loaded from a web address: `tesseract.js@5` (`web/worksheet_ocr.js`)
  and the files fetched by `scripts/fetch_*.mjs` were not part of this check.

## 2026-12-22 — Claude (side session): test player, the recording plays again and Back is really refused

**Live 2026-12-22** with v0.1.107. Web and app code only (no functions, no rules).

**What changed**
- **Recording.** In a session with one clock for the whole paper, Play after the recording had reached its
  end gave no sound in a browser. The test player now moves it with `seekPlayer()`, as the exercise player
  does (`TestPlayerViewModel.toggleRecording`). How often a recording may be played is the same: with a
  clock per part it still plays once and has no Play button, and a question's own clip still plays twice.
- **Back.** `AppRouter.deferAll` (was `_deferAll`) copied every route without its `onExit`, so
  `LeaveGuard.onExit` never ran on `/student/test` and `/placement/test`. Android's Back could leave a
  running test, and the browser's Back opened the test screen again from the start (question 1, the
  recording stopped). Now the same screen stays: same question, the recording goes on.
- **Signing out always works.** The router also asks `onExit` when a student is sent elsewhere (signed out,
  waiting page, new password). `LeaveGuard` remembers where the move goes and lets those through, and the
  message "The test is still running" shows only when the test really stays.

**Why**
- Both were found while the exercises were improved (v0.1.106); tests were left alone then. The owner's
  rule of 2026-12-16: a running part is never left by Back, but never on sign-out.

**For review**
- New `test/leave_guard_test.dart` (6 tests, one on the real router) and one test in
  `test_player_view_model_test.dart`; each fix was taken out once and its tests failed. 568 Flutter tests,
  analyzer at 16 infos.
- Emulator, desktop browser: recording played to its end and played again from 0:00; Back five times in a
  running test; a student signed out during a test goes to the front page; clip limit; the result page
  opens at the end. Android's Back and the visitor's placement test were checked by the automatic tests
  only, not on a device.
- Seen, not changed: the app does not notice by itself that the same person signed out in another browser
  tab (`AuthService` does not listen for it); the page moves on at the next step.

## 2026-12-22 — Claude (BUILD chat): ten improvements to the exercises (v0.1.106)

**Live 2026-12-22:** Firestore rules and all 97 functions, then web and APK 0.1.106 (build 366, release
signer, SHA-256 `e965bd5e…`) on both addresses; release v0.1.106. The owner still presses **Rebuild list
indexes** and **Rebuild progress summaries** (Settings).

**What changed**
1. **Answers are kept.** Every attempt saves its answers (`exercise_answers`, functions only). Student,
   linked parent and staff can reopen a result with the full review. Results from before show the score
   and say that the answers were not kept. A teacher can add a comment and a corrected sentence to writing.
2. **Right answers are no longer marked wrong.** An exercise cannot be published or assigned while a
   worksheet has missing answers or a missing recording; scanned or pasted word orders wait for their
   answer; a word order may have more than one right order (`altOrders`).
3. **Homework.** Due date, Due today and Overdue show to the student; new homework rings the bell
   (one notice per 10 minutes, once per assignment); a changed due date is saved.
4. **My mistakes.** Practise the wrong ones straight away; a wrong question stays on the
   list until it is right twice, at least three days apart. Exam and HSK Simulation questions are never in it.
5. **Listening.** Back / forward 5 s, speed, a message with Try again when a recording fails. The review
   has the recording, the script and the pictures.
6. **Results page for staff** (`/teacher|admin/exercise/:id/results`): who is late, not finished or
   waiting for marking, first try and best, hardest questions first, **Remind** (once a day).
7. **Player on phones.** Each question opens at its top, Done on the keyboard never submits, a timed
   exercise starts only on **Start**.
8. **Fair scores.** A result waiting for marking is left out of averages and counts after marking.
9. **Safer.** One attempt has one id (`submitId`), so sending twice on weak internet makes one result; a
   worksheet used by an exercise or a test code cannot be deleted or replaced, and the app names them.
10. **Why it is wrong.** An **Explanations** page per worksheet with **Paste many**, and pinyin and
    meanings from the Quiz word lists under each answer.

**Why**
- Owner 2026-12-22: "give me 10 recommendation ... i want the best one", then "build all, and recheck it".

**For review**
- Found while walking through as a parent: results could not be opened there (the list sat on an
  unreachable page). The report now has **Latest exercises** (`ParentExerciseResults`). Also an older
  bug: the skill "typing" was named "Reading" in the progress report (`practiceSkillLabel`).
- New callables `getExerciseReview`, `startMistakes`, `finishMistakes`, `remindHomework` (97 functions).
  New collections `exercise_answers`, `exercise_mistakes`, `mistake_sessions`. No new index.
- Checks: 561 Flutter tests, 22 Node test files, 113 rules tests, emulator flow of 116 steps, a second
  review by fresh reviewers (14 more problems found and fixed) and a walk through the app per role.
- Known limits: word orders scanned before this version cannot be recognised as unchecked, look at them
  by hand; homework assigned before the deploy can ring once more if its exercise is republished; the
  comment on writing is for exercises, not for supervised tests; listening in the review was not tried
  on a real iPhone.

## 2026-12-22 — Claude (BUILD chat): a cloze passage reads as one story with its blanks (v0.1.105)

**Live 2026-12-22:** web and APK 0.1.105 (build 364, release signer, SHA-256 `05247ec8…`) on both
addresses; release v0.1.105.

**What changed**
- HSK 5-6 reading part 1 (one passage with blanks 53-56, four choices for each) already formed one
  story, but each blank showed the reader's placeholder `第53题` as if it were a question. Now a story
  whose questions are all such blanks is a **cloze**: the passage marks each blank with its number,
  and once the student picks a word it stands in the blank, so the passage reads as filled in.
- Each blank's choices are headed **Blank 53** (Indonesian: Isian 53) and have no question line.
- The result page fills the folded story with the student's words and lists "Blank 53".
- Works in exercises and in supervised tests (same story widgets). Nothing new is stored: papers
  already scanned get it at once.
- Emulator seed: `pkg_cloze` (made-up three-blank passage) for checking.

**Why**
- Owner 2026-12-22: "this is one story that can be used for 4 question, maybe make it suitable".

**For review**
- App only. `StoryPages.blankOf` / `blanks` / `clozeParts` (a blank is the printed number with any
  underline kept; only its first place counts; `1953` is not blank 53). Tests in
  `test/story_pages_test.dart` (426 Flutter tests).

## 2026-12-21 — Claude (BUILD chat): Quiz words table, like the other admin tables (v0.1.104)

**Live 2026-12-21:** web and APK 0.1.104 (build 362, release signer, SHA-256 `443c6917…`) on both
addresses; release v0.1.104.

**What changed**
- Quiz words is now a table like Users and the question bank: No., **Level** (the Quiz level that
  brings the word, `QuizRules.levelOfWord`, same layout as `levelInfo` in `functions/quiz.js`), the
  word with its pinyin, Indonesian, English, and an Edit and a Delete button on every row (the
  question bank's outlined icon buttons). A tap on a row still opens it. Phones get cards.
- **All words | Without English** chips above the table: a tap on Without English lists only those
  words; each shows a red **Add English** button that opens the word with the cursor in the English box.
- Search on the left, Back to built-in list, Import list and **Add word** (navy, as New user) on the
  right; a clear button in the search box. Pages of 50 words with Previous / Next.
- After a save the same HSK level opens again with its search, filter and page kept.

**Why**
- Owner 2026-12-21: the edit button was hard to find, the "without English" count should show which
  words, and the table should look like the others.

**For review**
- App only; no functions or rules change. Tests: level numbers checked against `functions/quiz.js`,
  filter and pages, Add English and the row Delete in the widget test (422 Flutter tests).

## 2026-12-21 — Claude (BUILD chat): Quiz on the centre's HSK 3.0 lists, and a Quiz editor (v0.1.103)

**Live 2026-12-21:** functions (3 new, 3 changed; 93 on live) and Firestore rules deployed; web and
APK 0.1.103 (build 360, release signer, SHA-256 `2251a4cd…`) on both addresses; release v0.1.103.

**What changed**
- The Quiz words are now the centre's own HSK 3.0 lists (the "kosakata 3.0" Word files the
  owner sent): HSK 1 300, HSK 2 199, HSK 3 500, HSK 4 999, HSK 5 1,598, HSK 6 1,798 words,
  each with the centre's Indonesian meaning and an English meaning matched from
  complete-hsk-vocabulary (CC-CEDICT). 157 words have no English match yet; they show
  Indonesian only and are marked red in the editor. Converter: `tool/quiz_words/build.py`
  (replaces `build.mjs`); sources in `functions/quiz_words/NOTICE.md`.
- A question shows both meanings, the app's language first ("to love / Cinta" in English,
  "Cinta / to love" in Indonesian). The language is sent with `startQuizLevel`.
- New admin page **Quiz words** (sidebar, Learning group, `/admin/quiz-words`): HSK 1–6 tabs
  with word counts, search (Chinese, pinyin without tones, meaning), add / edit / delete a word,
  **Import list** (a Word file in the centre's format `爱 = ài → Cinta; Suka`, or pasted lines,
  or spreadsheet columns; preview before replacing the level), **Back to built-in list**, and
  **Quiz rules** (new words a level, questions a level, right answers to pass, an exam every
  N levels).
- Server: new callables `quizAdmin`, `saveQuizWords` (version check: a save over another
  admin's newer save is refused), `saveQuizRules` (range check), all audit-logged. An edited
  level lives in `quiz_words/hsk<n>` (no client read or write); rules in `settings/quiz`.
  `quizOverview`, `startQuizLevel` and `finishQuizLevel` read both (60 s cache). An attempt
  stores its rules, language and list version; finishing after the list changed asks to
  start the level again.
- Students keep their level numbers; a level past the end of a shorter list is closed and the
  path shows the new total.

**Why**
- Owner 2026-12-21: "the quiz i want you to update it from here, also make an editor for the
  quiz", meanings "Indonesia / English, a lot of our student their indonesian is not good",
  progress "Keep their levels", editor "Word, import and quiz rules too".

**For review**
- Deploy needs functions (3 new, 3 changed) and Firestore rules (`quiz_words` closed).
- Tests: `node functions/test_quiz.js` (lists, meanings, rules, editor checks),
  `test/quiz_editor_test.dart` (import of a real .docx, view model, page), rules test for
  `quiz_words`. Emulator: edited a word, imported the HSK 2 Word file (199 words, English
  filled by the server), set 8 to pass, played level 1 as a student (both languages, "you
  need 8 of 10 right").
- A rules change applies to new attempts; an attempt in progress keeps its rules.

---

## 2026-12-21 — Claude (BUILD chat): answers follow the paper's numbers (v0.1.102)

**Live 2026-12-21:** web and APK 0.1.102 (build 358, release signer, SHA-256 `95369183…`) on both
addresses; release v0.1.102.

**What changed**
- A scanned question keeps the number printed on the paper (`paperNumber` on `question_bank`).
  The Answer key dialog, the answer sheet check and the Missing answers card use that number,
  and the worksheet list shows it. Worksheets saved before have no numbers and match by
  position, as before.
- `QuestionBankItem.copyWith` keeps `keyMissing` and `paperNumber` (the proofreading record
  is added with `copyWith`, which dropped the no-answer mark on every scan in v0.1.101).

**Why**
- Owner's real paper H526202Z on the emulator: question 70 was left out while proofreading,
  and every answer from 71 on was put on the question before it. The no-answer mark was
  never saved, so the Missing answers card did not show.

**For review**
- No rules or functions change (`paperNumber` is a plain field; admins and teachers already
  write bank questions). Test: `test/missing_answers_test.dart` (a left-out question).
- A worksheet saved on live with v0.1.101 after a left-out question has answers moved by one
  from that question on: delete it and scan it again, or fix the keys by hand.

## 2026-12-21 — Claude (BUILD chat): papers without a recording or an answer sheet (v0.1.101)

**Live 2026-12-21** (owner: "Deploy all now"): functions `onQuestionBankIndexed`, `onExerciseListIndex`,
`rebuildListIndexes`; web and APK 0.1.101 (build 356, release signer, SHA-256 `40b49bc0…`) on both
addresses; release v0.1.101. Owner step left: **Rebuild list indexes** once on the Question bank.

**What changed**
- **Recording:** an HSK or Standard Course worksheet needs its recording only when it has
  listening questions (listening skill or type, or a 听 part heading). A reading paper gets
  test codes and assignments without one. Same rule in the app and in `functions/list_index.js`
  (the bank list row).
- **Answers:** a scanned choice question saved with no answer is marked `keyMissing` (it used to
  look like answer A). Each worksheet counts the questions still without an answer (typed
  answers, word order and blanks too; free writing never counts):
  - the worksheet page shows a red card with the numbers and **Add answers** (the Answer key
    dialog, which no longer shows the stored first choice as a key for them);
  - the bank list shows "N without an answer";
  - **Create test code**, **Assign this worksheet** and the test code form refuse until none is
    left;
  - after Scan paper the app asks to add answers only when some are missing, and says which.
- Answer key, the answer sheet and the question editor clear the mark when they set the answer.

**Why**
- Owner 2026-12-21: "some paper dont have listening or answer"; chose "Build both".

**For review**
- Functions change (`list_index.js`): after its deploy press **Rebuild list indexes** once, so
  existing rows get `missingAnswers` and the new recording rule.
- Papers saved before today have no `keyMissing` mark: a choice question without its real key
  there still reads as answer A. Check old scans with the Answer key dialog.

---

## 2026-12-21 — Claude (BUILD chat): stories, one upload for a paper, smaller import window (v0.1.100)

**Live 2026-12-21:** web and APK 0.1.100 (build 354, release signer, SHA-256 `2c38b594…`) on
easy-study.id and chinese-tracker.web.app; release v0.1.100. Deployed on the test day at the owner's word.

**What changed**
- **Stories:** questions in a row that share one reading text (HSK reading 83–86 and the like;
  the paper reader stores the passage in front of each question) are one page in exercises and
  in tests. The story shows once (beside the questions on wide screens, above them on phones),
  then all its questions; Next and Back move past the whole story, the map still jumps to any
  number. The result pages show the story once, folded, and the questions without it.
  `StoryPages` (pure, tested), `StoryCard`, `StoryQuestions`; `PlayQuestion.withPrompt`.
- **Scan paper:** one window takes three files: the question paper (needed), the answer sheet
  PDF and the listening recording (both optional). After the proofread worksheet is saved, the
  recording is uploaded and put on its listening questions, and the answer sheet opens on its
  check screen. The worksheet's recording upload moved to `sheet_recording.dart` (shared).
- **Import window:** a fixed 420-pixel window (file name, one detail line, the bar, steps in one
  row, a shorter timing note) instead of one stretched across the screen.
- Section marks name an HSK part as `阅读 3` instead of repeating `三、阅读`.

**Why**
- Owner 2026-12-21: "a type of question … called story … go to the next section after 4 of them
  done"; "when uploading HSK … the question, the answer and the listening"; the import window
  "is not easy to look at".

**For review**
- No server change: stories are found on the device from the prompts, answers stay keyed by
  question id. Next does not wait until every question of the story is answered (the map and
  Submit still say what is open).
- Papers scanned before keep working; a story needs at least 20 shared characters and two
  questions.

---

## 2026-12-18 — Claude (BUILD chat): GitHub checks pinned to firebase-tools 15.36.0

**What changed**
- `checks.yml` and `nightly-flow.yml` install `firebase-tools@15.36.0` instead of the newest.

**Why**
- Since 2026-12-17 the newest firebase-tools refuse Java before 25, so the rules tests and the
  nightly emulator flow stopped at start-up (the app itself was not the cause).

**For review**
- When the PC and Mac move to JDK 25, raise the pin and `java-version` together.

---

## 2026-12-18 — Claude (BUILD chat): exercises easier to get around (v0.1.99)

**Live 2026-12-18:** web and APK 0.1.99 (build 350, release signer, SHA-256 `67bcb3ef…`) on
easy-study.id and chinese-tracker.web.app; release v0.1.99.

**What changed**
- **Question map (`QuestionMap`, shared with Tests):** the phone strip scrolls the current
  number into view, marks where each section starts (`一、选择`; a lone 一 read as a dash),
  and its count button opens **All questions** (`QuestionOverviewSheet`): every number by
  section, answered / not answered / marked, **Go to question N** (first open), **Submit
  answers**. The rail groups numbers by section with a Submit button. Answered numbers are
  filled more strongly.
- **Answering:** no green tick on a chosen answer (it read as "right"); "Submit all answers
  now" is gone from the middle of each question (Submit = last question, the sheet, the
  rail); always "Question N of 30" and "Next question"; "Check again" is now **Mark to
  review**; the pinyin help text wraps; the instructions card shows only at the start of a
  section. The submit dialog offers **Go to question N** when some are open.
- **Result page:** **Try again** and **Done** under the score; **All / Wrong (n)** filter;
  the review grouped by section; text answers shown without letters (the choices were
  shuffled, so "B hello" came back as "A. hello"); the clock chip is hidden.

**Why**
- Owner 2026-12-18: "the exercise sheet still hard to navigate"; review on a 30-question
  Standard Course style package at phone size; owner: "Build all three".

**For review**
- App only: no functions, rules or index change.
- Tests share the map (follow, sections, sheet without Submit); try a test part on a real
  iPhone before the next sitting.
- "Practise the wrong ones" was not built: a package is checked as a whole on the server., missed words, progress for staff (v0.1.98)

**What changed**
- **Word sounds:** the Quiz speaks words with the device's own Mandarin voice
  (`flutter_tts`, MIT; `lib/features/quiz/quiz_voice.dart`, mainland voice first, never
  Cantonese). A speaker button on "What does it mean?" questions and on every review row.
  A device with a voice also gets a fifth question kind, **listen** (hear the word, pick
  it); the word travels base64-wrapped in `say`, never as the prompt; no two choices
  share a sound. No voice = no buttons and no listening questions. Android manifest
  gains the `TTS_SERVICE` query (Android 11+).
- **Practise my mistakes:** every level updates `quiz_progress.missed.hsk<n>` (wrong
  words to the front, right ones leave, max 100). The path map shows **Practise my
  mistakes (N words)**; level 0 (`/student/quiz/<hsk>/mistakes`, `mistakes: true` on
  the callables) builds up to 10 questions from those words, never opens levels, and
  needs the same 70% share. `pass` now follows the question count.
- **Quiz in the progress report** (`QuizProgressSection`): per HSK level played, levels
  passed, stars, exams passed, words to practise, last played. Shown to the student,
  linked parent, teachers and admins (existing `quiz_progress` read rule), also when
  the report summary does not exist yet.
- Old started levels still check the same way: without `listen` the random draws are
  unchanged.

**Why**
- Owner 2026-12-17: "Build top 3" (sounds, mistakes practice, progress for teachers and
  parents).

**For review**
- **Deployed 2026-12-17 (owner yes):** `quizOverview`, `startQuizLevel`,
  `finishQuizLevel` updated (still 90 functions, no rules change), then web + APK 348.
- A student with browser tools can read the `say` word of a listening question: the
  device must speak it. Progress is still checked and saved only on the server.
- Real voices need a real phone: the PC browser pane has none (the screen correctly
  hides the speaker buttons there).

## 2026-12-16 — Claude (BUILD chat): Quiz, a game-like HSK word path (v0.1.97)

**What changed**
- **Quiz** for students (card at the top of Exercises → `/student/quiz`): six HSK paths; a
  student opens their own HSK level and below. Each path is a level map (`/student/quiz/:hsk`):
  about 5 new words a level, every 10th level (and the last) an **exam** over the 9 before;
  10 questions a level (meaning, word, pinyin, reading), **7 right** opens the next level;
  stars for the best score (70 / 80 / 100). Result screen: stars, score, Next level / Try
  again, every answer with the right one. Levels per path: 34 / 34 / 67 / 134 / 289 / 556.
- **Answers stay on the server** (`functions/handlers/quiz.js`: `quizOverview`,
  `startQuizLevel`, `finishQuizLevel`; pure logic `functions/quiz.js`): a level is built from a
  random seed kept in `quiz_attempts/{uid}` (no client access), the student gets questions
  without answers, sends once; `quiz_progress/{uid}` is written only by the function (read:
  the student, staff, parent). A new try builds new questions. Homophones and same-meaning
  words are never a second right choice.
- **Word lists:** old HSK 2.0 lists 1–6 (150 / 147 / 298 / 598 / 1,298 / 2,500 words) from
  drkameleon/complete-hsk-vocabulary (MIT), meanings from CC-CEDICT (CC BY-SA 4.0, English
  only), pinned to one commit by `tool/quiz_words/build.mjs` → `functions/quiz_words/`
  (credited in `NOTICE.md` and on the Quiz page). The Android app blocks screenshots in a level.

**Why**
- Owner 2026-12-16: a Quiz with HSK 1–6, levels of 10 questions, 7/10 to pass, an exam every
  10 levels, "like a game". Owner answers: made from the word list; levels follow the list;
  exam must be passed; own level and below; "Yes, download it" for the word list.

**For review**
- **Deployed 2026-12-16 (owner yes):** 3 new functions (90 on live) and the rules for
  `quiz_progress` / `quiz_attempts`, then web + APK build 346. Checked on the emulator at 375 px: Exercises card, paths (HSK 2–6 locked for
  an HSK 1 student), map, a level played to 8/10 (2 stars, level 2 opened, wrong answers
  listed), a typed address of a locked level refused by the server. `functions/test_quiz.js`
  builds every level of all six real lists; `test/quiz_play_view_model_test.dart` (5); rules
  test "Quiz". Flutter 393 pass + 3 skipped, rules 111 + 1 skipped, analyzer 16 infos.

## 2026-12-16 — Claude (BUILD chat): practice exercises keep answers; no screenshots on Android (v0.1.96)

**What changed**
- **Exercise answers stay on the device** until they are sent (`ExerciseDraft`,
  `PrefsExerciseDraftStore` in `lib/features/student/exercise_play_view_model.dart`, key per
  student and exercise): a reload, a closed tab or a phone that drops the page puts back the
  answers, the "Check again" marks and the question ("Your earlier answers were put back").
  Kept for a day; a changed package drops it; a new numbered exam attempt starts empty; a
  failed send keeps it; a sent attempt clears it.
- **Exercise clock runs from a fixed start moment**, not a stopwatch: a sleeping phone or a
  reload cannot stop it or give the time back; opened again after the limit, it sends at once.
  One-attempt exams keep the server clock.
- **Phones:** the question strip starts with "answered / total"; listening recordings stay
  pinned above the scrolling question (as in Tests). The leave dialog says answers are kept.
- **Android app: no screenshots or screen recording** in the test player and the exercise
  player (`FLAG_SECURE` through the `easy_study/secure` channel in `MainActivity.kt`,
  `lib/core/utils/screen_guard.dart`; it also blanks the app in the recent-apps list). Result
  cards stay shareable. Web and iPhone cannot block screenshots.

**Why**
- Owner 2026-12-16: "build what you can" (exercise fixes from the review) and "lock screenshot
  or anything that can temper it, in android especially".

**For review**
- No rules or functions change. Reload checked on the emulator at 375 px (answer and question
  back, clock kept). FLAG_SECURE needs a check on a real Android phone (a screenshot should be
  refused in a test). 5 new tests in `test/exercise_play_view_model_test.dart`; Flutter 388
  pass + 3 skipped, analyzer 16 infos.

## 2026-12-16 — Claude (BUILD chat): a test that is safe to sit on a phone (v0.1.95)

**What changed** (test player `lib/features/tests/test_player_screen.dart`, shared play widgets)
- **Recording that does not start (iPhone):** the player checks 3 s after `play()` that the
  sound really moves; if not (Safari refuses sound that does not follow a tap), a big amber
  card "Tap to start the recording" appears. The tap calls `play()` before anything is
  awaited. A recording that does not load shows "could not load" with **Try again**.
- **Sending a part with a bad connection:** shows "Sending your answers… do not close", tries
  4 times (2, 4, 6 s apart), then asks the server where the test stands; still nothing =
  a **Send again** screen. Answers stay on the device until the server has them. A failed
  open has **Try again** / **Back to Tests**. Connection errors read "No connection to the
  server…" instead of "internal".
- **Back cannot leave a running part:** `LeaveGuard` (`lib/core/router/leave_guard.dart`) keeps
  the test on screen for the browser's Back / iPhone edge swipe (router redirect) and
  Android back / pops (route `onExit`), with "The test is still running" at the bottom.
  Signing out is never held. (go_router does not call `onExit` for the browser's Back on a
  pushed page, so asking "Leave?" was not possible there.)
- **Phone layout:** two bottom buttons (Back, then Next question, or Next part / Finish on
  the last question; the map still jumps ahead); picture choices two a row; the recording
  bar stays pinned above the scrolling question (`PlayLayout.pinned`); typed answers no
  longer open the phone keyboard on every question; a question picture is never cropped
  (contain) and says so when it does not load.
- **Time:** "5 minutes left" and "1 minute left" messages (floating above the buttons), the
  clock turns amber at 5 minutes, red at 1; a part closed by the clock says "Time is up for
  part N, your answers were sent" on the next part.
- **Result card on a phone:** scores become rows below 440 px (合格 was cut off).
- **Saved answers per sitting:** device storage is keyed by the attempt id (code + student +
  sitting), so a shared computer or a second sitting never shows someone else's answers.
- **Students' Tests tab:** no more "Some information could not load" for a student without a
  placement recommendation (the rules refuse a missing doc; the stream now reads that as none).

**Why**
- Owner 2026-12-16: honest review of exercises and tests, "make the test available, test it
  next Monday"; owner "Yes, build them" on the nine must-fix points.

**For review**
- No rules or functions change. iPhone sound was simulated in Chrome (play refused unless
  right after a tap) and the network cut by blocking the test calls; both paths checked on
  the emulator at 375 px, plus Back during a part, time-up to the result card, a wrong token.
  **A real iPhone must still be tried** before Monday. New `test/test_player_view_model_test.dart`
  (6). Flutter 383 pass + 3 skipped, analyzer 16 infos.

## 2026-12-16 — Claude (BUILD chat): Term sheet pinyin names (v0.1.94)

**What changed**
- The Term sheet shows **NAMA PINYIN** (on the page beside the Chinese name, its own column
  on the PDF and in Excel) and sorts rows by it, as the paper sheet does.
- Made on the device from the Chinese name by `NamePinyin.of` (`lib/core/utils/name_pinyin.dart`)
  with the `lpinyin` package (2.0.3, BSD-2, a Dart dictionary; nothing is sent anywhere):
  one capitalised syllable per character, no tones, ü kept; the first character uses the
  family-name reading for 曾 单 解 仇 朴 区 查 乐 … (Zeng, Shan, Xie …).

**Why**
- Owner 2026-12-16: "Yes, add pinyin" (after auto mode had blocked adding the package).

**For review**
- New dependency `lpinyin`. Its dictionary sits in the deferred staff pages: `main.dart.js`
  grew by 95 bytes. Twelve names from the owner's paper sheet read exactly as written there
  (`test/name_pinyin_test.dart`). A character with two readings may still come out wrong
  now and then. Flutter 377 pass + 3 skipped, analyzer 16 infos.

## 2026-12-16 — Claude (BUILD chat): Term sheet, the paper term list in the app (v0.1.93)

**What changed**
- Vouchers → **Term sheet** (`/admin/vouchers/sheet`, `TermSheetPage`, `TermSheetViewModel`,
  logic in `lib/models/term_sheet.dart`): the paper "DAFTAR TERM MURID" filled by the app.
  One table per size (16 × / 8 × PERTEMUAN), one row per voucher (two vouchers = two rows,
  owner), sorted by name. Boxes 1…N hold the date of each class the voucher paid for
  (`12/9`), from its history (`voucher_history`, plus attendance charged before the history
  existed); used sessions with no history line (moved from paper, typed) show as ✓ first;
  booked classes show as `(19/12)`. SISA = the voucher's sessions left. Red row = nothing
  left, orange = 1 left; the last two boxes are greyed like the paper.
- **Harga:** a free-text note per voucher (`priceNote` on `student_class_terms`, e.g. BARU
  for the new price list), typed by tapping the box. Admins already may update vouchers;
  no rules change.
- Shows every active voucher, plus (switch, on by default) vouchers finished with a class
  or deadline in the last 30 days. Reads once (active vouchers + vouchers with a recent or
  future deadline, then their history, visits and students in `in` queries of 30); the
  top-bar Refresh reads again.
- **PDF** (A4 landscape, `TermSheetPdf`) and **Excel** (CSV with the same layout).

**Why**
- Owner 2026-12-16: "i want a report like this, basically showing how many left on the
  term"; "we have 2 price list, so basically new price, just make it we can enter
  something"; "2 rows".

**For review**
- Pinyin names are not shown: adding the `lpinyin` package was blocked by auto mode, so the
  owner decides. Flutter 374 pass + 3 skipped, analyzer 16 infos. Emulator: sheet, BARU
  saved, red/orange rows, PDF built with Chinese names.

## 2026-12-16 — Claude (BUILD chat): class page list, Class page, how long a student stayed (v0.1.92)

**What changed**
- The class page (`/admin/session/:id`) shows the students as a numbered list (name,
  charged / not charged, how long they stayed, ✕ before the close) instead of chips.
  The busy calendar keeps its chips (`TeacherClassCard.listStudents`).
- New admin page **Classes → Class** (`/admin/classes-now`, `AdminLiveClassesPage`, page
  17): **In class now**, **To conclude** (ended, not closed, last 30 days, oldest first,
  with a Conclude button that opens the class page) and **Later today**. It sorts again
  every minute.
- **How long a student stayed:** the time button on each row (2 h, 1.5 h, 1 h, 30 min, up
  to the class length) saves `minutesAttended` on `attendance/{sessionId}_{studentId}`;
  empty = the whole class. It shows as "1 h of 2 h" on the class page and on the
  voucher's class history. Owner's choice: **record only**. `closeSession`, the ledger and
  the voucher counters never read it; one class still uses one session.
- Rules: staff may update `notes` and `minutesAttended` (whole number 15–720, or removed)
  on attendance, nothing else.

**Why**
- Owner 2026-12-16: "the class detail i need that student be a list", "a separate tab in
  classes called Class … active class, and class that need to be concluded", "some
  student just come class for 1 hour or some people come for 2 hours … doesnt messed up
  voucher system". Chose "Record hours only".

**For review**
- Rules change needs a deploy (owner's yes); until then the time button on live says the
  save was refused. Rules test added (110 pass + 1 skipped). Flutter 367 pass + 3 skipped,
  analyzer 16 infos.
- Emulator check: yesterday's class showed under To conclude, the list and the 1 h choice
  saved, and the stay was still there after Conclude class.

## 2026-12-15 — Claude (BUILD chat): in-app update no longer looks broken (v0.1.91)

**What changed**
- Owner: "a student try to install and it broke". Tried on the Android emulator from
  0.1.89: the update itself installs and opens, but the first time Android asks to allow
  installs from Easy Study, and after switching it on Android returns to the app with no
  install screen while the bar said "Tap Update on the Android screen to finish" and
  offered only a small text button. It looked stuck.
- Now the app asks Android first (`MainActivity` channel `easy_study/install`:
  `canInstall`, `openInstallSettings`). If installs are not allowed the bar explains the
  switch with an **Allow** button that opens it; when the student comes back the download
  starts by itself. If the install screen is closed without installing, the bar says
  "The update did not finish" with a big **Update** button and Download in browser.
- The server streams the APK without its size, so the download had no percentage and sat
  on "0%": it now shows a moving bar and "On mobile data this can take a few minutes".

**Why**
- A student's update looked broken.

**For review**
- Tried on the Android emulator with a build-1 copy and the permission off: Allow →
  switched on → back → download started → Cancel → "did not finish" → Update → installed
  0.1.90 (337). Phones still on 0.1.89 or 0.1.90 get the new flow only after this update:
  for them, after switching on "Allow from this source", go back and tap Update again.


## 2026-12-15 — Claude (BUILD chat): move a student down a level; one Refresh (v0.1.90)

**What changed**
- Owner: "remove all the refresh button, just put universal refresh on top … beside find".
  The top bar has one **Refresh** (beside Find on wide screens, an icon beside search on
  phones, every role). It bumps `AppRefresh.tick` (`lib/core/refresh/app_refresh.dart`);
  every `PagedController` and the admin Reports read again (state, page and filters
  kept). Lists fed by live streams update by themselves. The refresh under each paged
  list and on Reports are gone (the Reports error state keeps its retry); the rebuild
  buttons that looked like refresh (monthly report rows, Settings rebuild cards) now
  show a tool icon. Action buttons (Check now, Recheck, New token, Try again, Read
  again, Rebuild user search) stay.
- Owner (question bank screenshot): "idk why this looks weird, could you make it more
  uniform". Pages opened inside the shell (`ShellNestedPage`, embedded) no longer put
  their buttons in a darker strip with a line under it; the buttons sit on the page,
  lined up with the content. On the question bank, Type a question and Drafts are
  outlined like Export CSV.
- Promotion page: **Promote a student** is now **Change a student's level** with
  **Move up | Move down**. Move down lists only the levels below the student's (none when
  they have no level), needs a reason, and confirms "Move down to HSK 2".
- `promoteStudent` takes `direction: "down"` (`promotion.manualLevelChange`; "up" stays
  the default, so the old rule and `manualPromotion` are unchanged). A move down writes
  `level_history` kind `manual_down` (with the reason), resets `promotion_progress`
  (code count 0), supersedes waiting/declined recommendations, audit `promotion.down`,
  and tells the student and a linked parent "Level changed: X now studies at HSK 2 (was
  HSK 3)", never the reason.
- Level history and the student timeline show a downward arrow for a move down.

**Why**
- Owner 2026-12-15: "promotion can happen to student but student also can be demoted".

**For review**
- `test_promotion.js` (down rules) and a new flow step; tried on the emulator (HSK 3 →
  HSK 2, history row, notice without the reason). Refresh tried on the emulator: a student
  turned inactive behind the page showed Inactive after one press; phone layout checked. Needs a functions deploy (owner's yes);
  until then Move down answers with an error.


## 2026-12-15 — Claude (BUILD chat): update button inside the app (v0.1.89)

**What changed**
- Owner: "update button inside the app, they don't need to reinstall". A bar at the top
  of every page says "A new version (x) is ready" with **Update** (Android) or
  **Refresh** (web) and **Later**; every profile tab has **Check for updates** under the
  version (`AppUpdateController`, `AppUpdateBar`, `lib/core/update/`).
- Android: Update downloads the APK inside the app (progress shown), checks its SHA-256
  and opens Android's install screen (`ota_update` 7.1, MIT); the same signing key means
  it installs over the old app, sign-in and data stay. If the download fails: **Download
  in browser**. Manifest: `REQUEST_INSTALL_PACKAGES`, the plugin's file provider and
  receiver; the plugin's storage, Wi-Fi and system-install permissions are removed.
  Gradle: core library desugaring on.
- The app compares its build number (`APP_VERSION` "0.1.89 (N)") with the server: web
  reads `/version.json`, Android reads `/downloads/easy-study.json`, which
  `deploy_web.sh` now writes next to the APK (`tool/apk_info.mjs`: version, build and
  SHA-256 from Gradle's output metadata, only when that build is the APK published; a
  kept live APK keeps its file when the hash matches). Both files are served no-cache.
- Checked 5 s after start, on coming back to the front (at most every 5 min) and
  every 30 min. Never on the emulator bundle or a local run.

**Why**
- Owner 2026-12-15 (chose the in-app button over a paid code-push service).

**For review**
- Tried on the Android emulator (Pixel 3a, Android 14): a copy numbered build 1 showed
  "A new version (0.1.89) is ready", Update downloaded and checked the live APK, Android
  asked once to allow installs from Easy Study, a second Update opened "Do you want to
  update this app?", and 0.1.89 (332) installed over it; the bar is gone afterwards.
  Live 0.1.89 build 332 on both addresses, `easy-study.json` and `version.json` no-cache.
- Phones on 0.1.88 or older have no button yet: they update once by hand (the website
  download), from 0.1.89 on the app offers each new build itself.
- Android always shows its own install screen for a sideloaded app; the first time it
  asks to allow installs from Easy Study (one switch).


## 2026-12-15 — Claude (BUILD chat): Users page by role and HSK level (v0.1.88)

**What changed**
- Admin → Users: the role chips are now tabs, Students first: Students · Teachers ·
  Parents · Admins · All roles · Approval, each with its count.
- The Students tab has a second row: All levels · HSK 1 … HSK 6, each with its count;
  the level is part of the database query (`UsersFilter.level`, `studentLevel`), so
  paging and search still work inside one level.
- Two new indexes on `users` (role + listed + level + nameLower, and the same with
  searchPrefixes) for "all statuses" inside one level.

**Why**
- Owner 2026-12-15: "every role be segmented … student segmented again to 6 diff class
  from HSK 1 to HSK 6".

**For review**
- View model test added (Students first, level query, another tab clears the level).
  Tried on the emulator: Students (30), HSK 3 (5) lists only HSK 3, Teachers (4).


## 2026-12-15 — Claude (BUILD chat): seats on any class, add a student back (v0.1.87)

**What changed**
- Owner: change the seats of a class that has started (e.g. 10 → 15), and the admin
  adds or removes students until the close. The class page has **Seats: N** for the
  admin on any class not closed or cancelled, also timetable classes (whose Edit was
  hidden): from the students already in the class up to 200. Writes `capacity` and
  `capacityOverride: true` (rules already allowed staff; rules test added).
- `generateSessionsNow` keeps a class's seats when `capacityOverride` is set, so the
  daily job neither puts the schedule's number back nor flags "schedule changed".
- A name taken off by mistake can be added again: `_enrollInSession` removes the old
  cancelled record first (the rules let staff only create a walk-in).
- Fixed: adding a student from the class page closed the page instead of the list
  (pop on the shell navigator; now the root navigator, where `showDialog` puts it).

**Why**
- Owner 2026-12-15.

**For review**
- Tried on the emulator: a started, full timetable class (2 seats) → 1 refused, 15
  saved, Add a student enabled; walk-in and booked student taken off and added back;
  a teacher sees no Seats button. Rules tests 109 + 1 skipped; 360 Flutter tests.
- Web + APK 0.1.87 build 327 live on both addresses (release signer, same hash), flow test
  run 49468483040 passed. Functions deployed 2026-12-15 (owner: "Yes, deploy functions"; 87
  active, `generateSessions` new). Before that deploy a changed
  class with no bookings may get the schedule's seats back at the next daily run.


## 2026-12-15 — Claude (BUILD chat): no fixed teacher per student (v0.1.86)

**What changed**
- Owner: "all student should not be connected to a teacher, because teacher is
  availability". Owner's answers: every teacher sees every student; any teacher
  marks; approval without a teacher (links cleared); any teacher writes notes.
- Rules: `marking_items` read = staff; `progress_notes` create = staff (shape
  unchanged); a student reads a one-off `class_sessions` doc they are on
  (`attendance/{sessionId}_{uid}` exists).
- Functions: `decideRegistration` takes no teacher, sets `teacherId: ""`, tells
  every teacher (`userId ''`); `markAnswer` lets any staff mark; new marking items
  record only the package author / session teacher; a practice result waiting for
  marking tells every teacher; `createInvoice` no longer limits a teacher to "own
  students" and stores the recording teacher (or "").
- App: approval card has the level only; the teacher code box is gone from sign-up
  and complete profile; marking queue unfiltered; notes for any teacher;
  `contentOwnerFor(student)` = the centre's content; manual invoices carry
  `createdBy` as `teacherId`; parent calendar = the child's booked classes
  (`watchStudentBookedSessions`); `/teacher/calendar` includes helper classes.

**Why**
- Teachers teach by availability, so a student belongs to the centre.

**For review**
- Live 2026-12-15 (owner: "Yes, deploy rules and functions"): rules, 87 functions
  (all ACTIVE, new code), then web + APK 0.1.86 build 325 on both addresses
  (release signer, same hash). Teacher's marking list opens on live. Flow test on
  GitHub run 49462987974. The six students approved before
  keep `teacherId` = their old teacher in their profile; nothing reads it for access any
  more except the old one-off class rule (harmless). Rules tests 108 + 1 skipped;
  flow test steps for approval and marking updated.


## 2026-12-15 — Claude (BUILD chat): first days with real students (v0.1.85)

**What changed**
- Teacher home: the **Today** card reads `watchMyTeachingSessions` (main and helper
  classes), not `watchTeacherSessions` (main only).
- `setDayClosed`: the day's notice has one fixed id, `announcements/day_{date}`,
  written with `set`; the latest decision overwrites it.

**Why**
- Owner 2026-12-15: six real students since 2026-12-14, students attend through the
  app (WhatsApp check-in kept alongside). Checked live as a helper teacher: her
  home said "no classes today" while she helped teach the Tuesday class, and the
  5 Jan 2027 holiday notice showed twice (two calls at once each added one).

**For review**
- Functions deployed 2026-12-15 (87 active). The teacher change is web/APK. The function change needed a functions deploy
  (owner's yes); until then the old function stays. The extra 5 Jan notice
  already on live is removed on the admin News page (or by the next decision
  on that day). Flow test reads `announcementId`, still returned.


## 2026-12-14 — Claude (BUILD chat): follow-up to the v0.1.84 review

**What changed**
- `scripts/seed_trial.py` (emulator) turns `absentUsesSession` on, so VC-01 and the
  thesis screenshots follow the proposal. The live trial seed does not; the
  reason and the steps are in `docs/TRIAL_KIT.md` §1.
- `editVoucherHistory`: adding a class back also clears `removedAtClose`.

**Why**
- Two remarks of the PLAN chat's review (v0.1.84 approved, no findings).

**For review**
- Nothing reads `removedAtClose` today, so this function change waits for the next
  functions deploy. Node suites pass; flow test 112 steps on GitHub
  (run 49247416625).


## 2026-12-14 — Claude (BUILD chat): a student who does not come loses no session (v0.1.84)

**What changed**
- Owner: "before ending the class, admin will check manual absent, and then
  remove the name". Closing a class asks **Present** or **Not here**. Not here
  takes the name off the class: the booking is cancelled (`status: cancelled`,
  `removedAtClose`), no session is used, no ledger line, the 2 months do not
  start. A booked student nobody marked is treated the same way.
- New switch `settings/scheduling.absentUsesSession` (Timetable rules, default
  off). On = the thesis rule: Present / Excused / Absent, Absent uses 1 session
  (VC-01). The flow test runs the thesis steps with it on.
- The ✕ on a name (class page) works for a student who booked: `cancelBooking`
  accepts an admin or the class's teacher until the class is closed, also after
  it started; the session goes back; audit log `booking_removed`. Before, the
  rules refused it.
- Close dialog on a phone: the names were not shown and only one student was
  visible. Now the name is above the two buttons and everything scrolls. The
  dialog is pinned to the top, so rows do not move under a tap.
- Names on the class page are no longer cut.
- Front page answer "What if I can't come to a class?" (both pages, English and
  Indonesian) and `docs/FAQ_DRAFT.md` follow the rule.

**Why**
- The app charged a session for an absence; the centre does not.

**For review**
- Functions changed: `closeSession`, `cancelBooking`. Deployed 2026-12-14 with the
  owner's yes (87 functions, all active on the new code).
- With the switch off there is no absence record, so attendance percent and the
  absence warning of the progress report see only classes attended.
- Flow test 112 steps, Flutter 360 + 3 skipped, node suites, analyzer 16 infos.
  No rules change.


## 2026-12-14 — Claude (BUILD chat): two fixes after the v0.1.83 review (server only)

**What changed**
- The functions of v0.1.83 are live (87, owner: "Yes, deploy functions").
- `progress.voucherOf`: a voucher that waits for its first class counts as the
  one that ends last. Before, a student with 1 session left on an old voucher
  and a new one waiting got the "running low" warning.
- `firestore.rules`: only an admin may create a voucher with
  `source: 'before_app'` or `ledgerBaseUsed`.

**Why**
- Both found by the PLAN chat in its review of v0.1.83.

**For review**
- Deployed 2026-12-14 with the owner's yes (rules and 87 functions). The summaries
  correct themselves at the daily 07:00 job.
- The app never let a teacher do this; it needed a hand-made request.


## 2026-12-14 — Claude (BUILD chat): 2 months from the first class, vouchers without a payment, questions section (v0.1.83)

**What changed**
- **Validity:** a new voucher has no deadline (`deadlineDate: ""`, `validDays`
  from the Price list) until the first class the student attends.
  `closeSession` then sets `startDate`, `deadlineDate` and `firstClassId`
  (`payments.firstClassPatch`). An absence uses a session but does not start
  the 2 months. `editVoucherHistory` keeps the dates right when that class is
  removed or added. Forms have the switch **Start at the first class**.
- **Vouchers without a payment:** New voucher has the switch **No payment:
  moved from paper**. No invoice; the admin types the sessions left, and real
  dates when some were used. Stored as `source: 'before_app'`, shown as
  "Before the app", and not counted in the dashboard's "Vouchers without
  payment". Classes used on paper go into `ledgerBaseUsed`, so the voucher
  check does not report them; they also do not block deleting a voucher that
  was typed wrong (`voucherRemovalRefusal`, functions).
- **Tables:** on a smaller window the columns get narrower, and below that the
  cards show (`AppDataTable`); no table scrolls sideways any more, so the
  buttons are never cut. Vouchers show "(account deleted)" with the name from
  the payment instead of the account's internal code.
- **Front page:** nine questions between the app download and Contact, in the
  HTML page and the app, both languages; the age is 13+ everywhere.
- Small (PLAN notes): privacy line about teachers, long exercise titles on the
  student home, "murid" in every Indonesian text.

**Why**
- Owner 2026-12-14: no trial class, 13+ or first year of middle school, what to
  bring, 2 months "from the first they enter class"; "action bar is getting
  cutted"; the centre is moving from paper to the app, so an admin must be
  able to open a voucher without a payment.

**For review**
- The validity rule needs the functions deploy (`creditPaidInvoice`,
  `closeSession`, `editVoucherHistory`). Until then vouchers from payments
  still count from the payment day. Old vouchers keep their dates.
- No rules change: an admin may already create a voucher without an invoice
  (it must start full; the used sessions are set right after).
- A student who never attends has a voucher with no end date.
- Tests: 360 Flutter, all node suites, flow test 111 steps.


## 2026-12-14 — Claude (BUILD chat): front page says cash or bank transfer (v0.1.82)

**What changed**
- The two "Pay online … through Midtrans" texts on the front page (HTML and
  app, English and Indonesian) now say "Cash or bank transfer".

**Why**
- Midtrans stays in test mode (owner 2026-12-10), so the page promised
  something that does not work. Owner 2026-12-14: "Yes, change it".

**For review**
- Text only. The Payments pages inside the app are unchanged.


## 2026-12-14 — Claude (BUILD chat): one-line notices on phones (v0.1.81)

**What changed**
- Front page (HTML and app), phones under 600 px: each notice is one row with
  its icon, title and an arrow; a tap opens the tag, dates and text. Tablets
  and laptops keep the big cards.

**Why**
- Three notices filled the first phone screen (the hero started about 980 px
  down), so a new visitor did not see what Easy Study is. Owner: "Yes, build
  it". This narrows the 2026-12-04 "make it bigger" to larger screens.

**For review**
- With the live notices the hero now starts at 326 px on a 375 px phone.
  351 Flutter tests pass.


## 2026-12-14 — Claude (BUILD chat): contact us, short privacy policy (v0.1.80)

**What changed**
- **Contact us** on the front page (HTML and app): a yellow menu link, phone
  and address on the first screen, a Contact section with four big cards
  (WhatsApp, call, Google Maps, Instagram; it replaces the closing call), and
  a corner button that says "Chat with us" and hides while the cards are on
  screen. Footer details are links. All of it follows the admin's Landing page.
- `ContactCentreButton` ("Need help? WhatsApp us") on sign in, waiting for
  approval and privacy. The waiting page had a fixed number; now it follows
  the Landing page too.
- **Privacy policy** rewritten as short points under seven small headings with
  an "In short" box, English and Indonesian. Three facts were missing and are
  in now: the photo of a receipt or transfer, app error reports, and the first
  name shown to classmates when there is no Chinese name.
- Google gets the centre's name, phone and address (`EducationalOrganization`
  data, written by `landing.js`).
- Functions: `checkInSession`, `closeSession` and `cancelSession` check who is
  asking before they look the class up. Deployed 2026-12-14 (owner "Yes,
  deploy functions"): all 87 active, the three checked on live.

**Why**
- Owner 2026-12-14: make contact us more visible, privacy policy too wordy,
  "fix the small class check thing too".

**For review**
- 351 Flutter tests pass; the five class functions were called on the
  emulator without a sign-in: all answer "Sign in first".
- Looked at 360, 375, 620, 975, 1175 and 1280 px wide.
- Deployed 2026-12-14: web + APK 0.1.80 (301), checked on both addresses.
  Lighthouse on live, simulated slow phone (performance / accessibility / best
  practices / SEO): front page 99/100/100/100, `/id` 100/100/100/100, `/login`
  73/94/81/100 (95 on a laptop), `/privacy` 70/93/81/100. The app pages lose
  points to the 4.7 MB Flutter engine and its no-zoom tag.
- On live, three notices fill the first phone screen: the hero starts about
  980 px down. The built-in class times also differ from the December notice.


## 2026-12-14 — Claude (BUILD chat): IT-team review, points 1–4 (v0.1.79)

**What changed**
- **Every tab has its own address** (`/admin?tab=users`, names in
  `lib/core/utils/shell_tabs.dart`). Browser Back goes to the previous tab,
  Refresh stays on the page, Android Back goes to the home tab before it
  leaves the app. A page opened over another shows in the address too. The
  router starts once the saved sign-in is read, so the old `/splash` entry no
  longer traps Back. A sheet or the search box closes when Back changes the
  page (`CloseOnAddressChange`). The arrow in the top bar now asks "Discard
  your changes?" as well.
- **New menus.** Admin sidebar in groups: People, Classes, Learning, Money,
  News & website, Settings, Account. Approvals, Promotion, Timetable and
  Price list are menu pages. Teacher: Today · Classes · Students · Exercises ·
  Tests & grades · Profile. Students and parents: one **Classes** page (Book
  a class | History & vouchers). Doubled buttons removed. The admin's Today
  card also lists answers to mark and students ready for the next level. In
  Users, Deactivate and Delete sit behind a ⋮ menu. Tabs are built when first
  opened (`LazyTabStack`).
- **Find** (admin, every page): pages, people and vouchers in one box
  (`admin_quick_find.dart`).
- **No false zeros**: cards and lists show "…" or grey blocks until the
  numbers are in (`first_load.dart`), also on the Users chips and the pager.
- **Front page in Indonesian** with an ID | EN switch, kept for the app.
  `/id` opens it in Indonesian. Words in `web/landing_id.js` and
  `landing_texts_id.dart` (a test keeps them equal and complete).
  `sitemap.xml`, canonical and hreflang links; pages behind the sign-in are
  `noindex`.
- **Sign-in page**: the logo and a progress bar show at once
  (`#es-splash`); the code, the engine and the Firebase scripts are asked for
  together (versions filled in by `web_postbuild.mjs`); the 1.3 MB Chinese
  font waits until the first picture. With no saved account the email form
  shows directly, not behind two buttons.
- **Two-step sign-in for admins** (authenticator app): built, switched off.
  The card needs `TWO_STEP=true` at build time and Firebase set up first
  (`docs/OWNER_PROCEDURES.md` part H). An account that has it on is asked for
  its code in every version from this one.
- `npm audit fix` in `functions/`: the 2 critical and 1 high warning are gone,
  6 moderate ones need major upgrades. Deployed 2026-12-14 (owner "Yes,
  deploy functions"): all 87 updated and active on one source. Seven hit
  Google's update limit (code 8) on the first try; the CLI retried them.
- GitHub: secret scanning, push protection and Dependabot alerts are on.
- `seed_emulator.py` rebuilds the search indexes at the end (the triggers
  lost a race with the fast seed).

**Why**
- Owner 2026-12-14: "all you can do, change all of it, no 5 i will do live
  testing soon", about the review's list. The Indonesian front page replaces
  the 2026-12-04 "the front page stays English".

**For review**
- 351 Flutter tests pass (3 skipped), all 17 node suites, analyzer 16 infos.
  Walked as student, parent, teacher and admin on the emulator at phone size,
  the admin also at 1280 × 800; signed in through the form with a wrong and a
  right password. `theme_controller_test.dart` failed once in a full run and
  passed in the next three and alone: not reproduced, watch it.
- Two-step sign-in is not tried end to end (the Auth emulator has no
  authenticator codes); only the code loop has tests.
- Pinch zoom stays off in the app: the Flutter engine sets it.
- Rules and indexes untouched. Thesis screenshots of the menus are outdated.
- Deployed 2026-12-14: web + APK 0.1.79 (298), checked on both addresses
  (same APK hash and `main.dart.js`, release signer). Lighthouse on a
  simulated slow phone, `/login`: first picture 7.8 s → 0.9 s; the form
  itself still needs about 7 s there (the app is 4.7 MB). `/id`: performance
  100, accessibility 100, SEO 100.
- `package-lock.json` (root) and `rules-tests/`: safe library updates; rules
  tests 108 pass, 1 skipped. About half of GitHub's 72 alerts are in
  `.figma-import/` (the old design export, not part of the app).


## 2026-12-11 — Claude (BUILD chat): next level before promotion progress exists (v0.1.78)

**What changed**
- A student below HSK 6 with no `promotion_progress` doc yet no longer
  reads "HSK 6 is the highest level". The next level now follows the
  student's own level: in `summarize()` (`functions/progress.js`,
  `nextLevelLabel`), in `ProgressSummary.fromMap` (summaries already
  written) and on the Tests tab (`nextHskLevel` in
  `lib/models/leaderboard.dart`). Only HSK 6 shows the top-level sentence.

**Why**
- PLAN chat note 2026-12-11 (seen on the emulator for the HSK 3 seed
  student before the promotion trigger ran).

**For review**
- New asserts in `test_progress.js`, one new Flutter test (339 pass).
  The app fix works on its own. Deployed 2026-12-11: web + APK 0.1.78
  (294), checked on both addresses; all 87 functions (owner "Yes, deploy
  functions").


## 2026-12-11 — Claude (BUILD chat): voucher add clears the legacy mark

**What changed**
- `editVoucherHistory` add writes `legacy: false` on the ledger line
  (fields now from `addedEntryFields` in `functions/voucher_history.js`).
  Before, a class charged before the ledger that was removed and added back
  kept `legacy: true`, so removing it a second time lowered
  `ledgerBaseUsed` twice and the voucher check reported a mismatch of 1.

**Why**
- PLAN chat review of v0.1.77 (2026-12-11).

**For review**
- New assert in `test_voucher_history.js` (remove, add back, remove: the
  base drops once); all node suites pass. Functions only, no app change;
  `editVoucherHistory` deployed 2026-12-11 (owner "Yes, deploy it").


## 2026-12-11 — Claude (BUILD chat): PLAN review notes on v0.1.76 (v0.1.77)

**What changed**
- *Add a class* now sees a class charged before the ledger (attendance with
  `sessionCredited`, no `voucher_history` entry) as already charged, so it
  cannot be charged twice (`entryOrLegacy` in the add path too).
- *Add a class* refuses a voucher whose deadline has passed even before the
  00:30 expiry job marks it.
- Adding a class back on a line removed earlier keeps the old removal
  reason (ledger write merges).
- A class removed from a voucher no longer counts in the progress summary
  (attendance percent, 30-day records, roster): `attendanceOf` skips
  cancelled records, the roster input ignores them, and the removal also
  clears `attended`.
- Student Progress tab: the three tab labels no longer cut at 1280 px
  (the room the tab really has decides, icons drop first, a sideways scroll
  instead of a cut label).

**Why**
- PLAN chat review of v0.1.76 (2026-12-11), notes 1 to 4.

**For review**
- New asserts in `test_voucher_history.js` and `test_progress.js`; all node
  suites and 338 Flutter tests pass; the tab checked on the emulator in
  Indonesian at 1280 px ("Pelajaran" in full).
- Deployed 2026-12-11: web + APK 0.1.77 (287), checked on both addresses;
  all 87 functions (owner "Yes, deploy functions"). Owner step left: press
  **Rebuild progress summaries** (Org settings) so removed classes leave
  existing summaries.


## 2026-12-11 — Claude (BUILD chat): vouchers as a class history (v0.1.76)

**What changed**
- **Voucher page** (`/admin/vouchers/:id`, `VoucherDetailPage` +
  `VoucherDetailViewModel`): the summary (code, student, package, status,
  payment, a bar of used / booked / free sessions, valid until with days
  left) and the **class history**: every class the voucher paid for, newest
  first, with the date, time, room, teacher, Present / Absent / Excused, the
  classmates in that class and the teacher's note; bookings still to come,
  the purchase and the expiry. Built by `VoucherEvent.build`
  (`lib/models/voucher_timeline.dart`) from `voucher_history` plus the
  attendance records (classes charged before the ledger and bookings have
  no ledger entry).
- **Admin corrects the history** (new callable `editVoucherHistory`, pure
  logic `functions/voucher_history.js`, test `test_voucher_history.js`):
  *Remove from voucher* gives the session back, cancels the attendance
  record and keeps the line marked removed with the reason; *Add a class*
  (a day, a class held that day, present or absent) uses one session and
  makes or closes the attendance record. One transaction, a reason is
  required, written to the audit log, the teacher's month recap follows.
  Refused: a class already on a voucher (remove it there first), a class
  not held yet, a cancelled class, an expired voucher, no free session.
- **Teacher's note for the admin**: the close-class dialog has a *Note for
  the admin* box, saved in `session_notes/{sessionId}` (new rules: the
  class's teacher, a helper teacher or an admin writes; staff read;
  students and parents never).
- **Several vouchers per student**: the student page sorts them (the one
  in use first, then the ones waiting, then used-up and expired) and marks
  **In use** / **Next** / **Expired** (`voucherInUseId`, the same rule as
  the server's booking: active, not past its deadline, a free session, the
  one ending first). Admins open each voucher from there.
- **Vouchers list, cleaner**: the student on two lines (Chinese name, Latin
  name), sessions left with a small bar, the deadline with "N days left" /
  "Ended", payment as a short pill with the date and source under it,
  status words capitalised (Active, Running low, Used up, Expired), the
  explanation in an info box; clicking a row opens the voucher.

**Why**
- Owner 2026-12-11: the voucher should be a history (which class, which
  date, who came, the teacher's note); the admin removes a wrong entry or
  adds a missing one; parents buy the next voucher before the last ends, so
  the admin must see which one is in use; a more professional look.

**For review**
- Checked on the emulator: added a class (used 2 → 3, line shows who added
  it and why), removed it (used back to 2, line struck through with the
  reason), the voucher check (`reconcile_vouchers.mjs`) reported 0
  mismatches on 35 vouchers; the student page shows In use.
- Tests: Flutter 338 pass (3 skipped; 7 new), rules 108 pass (session
  notes), `node functions/test_voucher_history.js`.
- Deployed 2026-12-11 (owner "Yes, deploy all"): firestore rules, the new
  function `editVoucherHistory` only (87 on live), then web + APK 0.1.76
  (284), checked on both addresses (size, hash, zip, release signer).


## 2026-12-11 — Claude (BUILD chat): the PLAN chat's seven notes (v0.1.75)

**What changed**
- **Version number on every build.** `pubspec.yaml` is now `0.1.75+1`;
  `deploy_web.sh` and `deploy_preview.sh` build with `--build-name` (the
  pubspec name), `--build-number` (git commit count, 283 for this release)
  and `APP_VERSION`, shown as "Version 0.1.75 (283)" on every profile tab
  (`AppVersionNote`). The APK was 1.0.0+1 before; Android takes the new one
  as an update (same signer, higher number).
- **Admin sidebar:** a sub-page highlights the item it belongs to
  (Timetable → Classes; Centre settings, audit log, app errors, materials →
  Account; `ShellRouteUtils.adminTabIndexForLocation`, test
  `shell_route_utils_test.dart`). The item list has its own scroll bar and
  a line above Sign out, so on a short window the last item no longer looks
  hidden behind the button.
- **Rules:** `client_errors.stack` and `where` must be text (a list passed
  the size check). Rules tests 107 pass, 1 skipped (two more checks).
- **Staging guide:** `staging/firebase-web-config.json` is committed
  (public values, both machines need it); staging payments report to the
  staging webhook through `X-Override-Notification`
  (`payments.notificationOverride`, tested in `test_payments.js`; live and
  the emulator send nothing extra). CLAUDE.md: the owner creates the
  staging project himself; "no staging" line updated; version rule added.
- **Trial seed:** student13 (Marvin Hartono) gets his own Chinese name
  马文斌 instead of sharing 张婷婷 with Cindy Hartono (`student_cn` in
  `scripts/seed_emulator.py`).

**Why**
- PLAN chat review notes 1–7 of 2026-12-10; owner: "all".

**For review**
- Functions: only the staging header; **not deployed to live** (on live the
  helper returns nothing, so live behaves the same). It goes out with the
  next functions deploy or the first staging deploy.
- Checked on the emulator at 1100×740: Timetable highlights Classes, the
  sidebar scrolls with a bar, Account shows "Version 0.1.75 (283)".
  Flutter 331 tests pass, 3 skipped; analyzer 16 infos.
- Seed: one thesis picture with student13 needs retaking (PLAN chat).


## 2026-12-10 — Claude (BUILD chat): two rules fixes from the PLAN review (v0.1.74)

**What changed**
- **A teacher links a voucher only to its own invoice.** The
  `student_class_terms` teacher update (setting `sourceInvoiceId` once) now
  needs the invoice to carry `classTermId` = this voucher and the same
  `studentId` (`invoiceForTerm` in `firestore.rules`); before, any existing
  invoice id passed. The app's flow (student page → add a term → pending
  invoice with `classTermId` → link) already writes both.
- **`client_errors` bounds every text field:** `email` ≤ 200, `type` ≤ 80,
  `page` ≤ 200, `platform` ≤ 20 characters, all strings (message, stack and
  where were bounded already). The same cuts `ErrorReporter` makes.

**Why**
- PLAN chat review notes 1 and 2; owner: "Yes, both" (2026-12-10).

**For review**
- Rules only; no app or functions change. Rules tests: 107 pass, 1 skipped
  (new checks: an invoice of another voucher or another student is
  refused; each oversize error field is refused). Deployed with
  `firebase deploy --only firestore:rules`.


## 2026-12-10 — Claude (BUILD chat): everyone chooses their own password; staging A, B, C (v0.1.73)

**What changed**
- **Sign-up asks for a password** (student and parent): two boxes, at least
  8 characters, not an easy one (`PasswordRules` in
  `lib/core/utils/password_rules.dart`: `123456789`, `12345678`, `password`
  and a few more are refused). The account no longer starts with the
  shared `123456789`, and sign-up goes straight on (no Choose your password
  page).
- **The admin New user form gives every role a random one-time password**
  (students and parents too, not only staff), shown once after Create, with
  `mustChangePassword` on the profile; the first sign-in with it opens
  Choose your password. The form's note and intro say so.
- **Old accounts still on `123456789`** are caught as before: a sign-in with
  it opens Choose your password, and the new one cannot be `123456789`.
- The profile tab's Change password and the Choose your password page use
  the same rule. English admin form: the parent chip read "Ortu", now
  "Parent".
- **Staging (docs/STAGING.md):** A `scripts/deploy_preview.sh` puts the code
  on a Firebase preview link of the live project (live data; `LIVE DATA`
  ribbon on `--` hosts); B `scripts/deploy_staging.sh` builds against a
  second project from `staging/firebase-web-config.json`
  (`--dart-define-from-file`, `StagingFirebase` in
  `lib/firebase_options_staging.dart`, blue `STAGING` ribbon;
  `web_postbuild.mjs --firebase-config` points the front page and the push
  worker at it; refuses `chinese-tracker`); C the emulator, unchanged.

**Why**
- Owner 2026-12-10: "starting password making it the student can do it by
  themself" (the PLAN chat found the shared password was public in this
  public repository and on the sign-up page) and "staging all of them".

**For review**
- No rules or functions change: `createUserByAdmin` and sign-up run in the
  app; the rules already let a student or parent clear their own
  `mustChangePassword`.
- Checked on the emulator: sign-up refused `123456789` ("too easy"),
  accepted an own password and went to the waiting page (the old default
  no longer signs in); admin New user (student) showed a one-time password;
  signing in with it opened Choose your password; after saving, the student
  home opened and the flag was gone. `flutter analyze` 16 infos; 330 tests
  pass (+4 `password_rules_test.dart`), 3 skipped. A test staging build
  carries the staging project id; the live build does not.
- Option B waits for the owner's console steps (docs/STAGING.md part B).


## 2026-12-10 — Claude (BUILD chat): signed-in app loads in pieces (v0.1.72)

**What changed**
- **The web app is split by role.** The screens are grouped into seven
  pieces (`lib/core/router/pages/`: landing, placement, common, student,
  parent, tests, staff) that `app_router.dart` imports `deferred`. Every
  route is wrapped by `_deferAll`, which puts the page inside a
  `DeferredPage` (`lib/core/router/deferred_page.dart`): the page shows a
  spinner until its pieces are in, or "This page could not be loaded" with
  Try again (`pageLoadFailed`). The sign-in, sign-up, waiting and privacy
  pages stay in the first download, so `/login` needs no extra piece. When
  someone signs in, their own role's pieces start downloading at once.
  Android is unchanged (a deferred import there loads at once).
- **Only English and Indonesian Material texts.** `appLocalizationsDelegates`
  (`lib/l10n/two_language_delegates.dart`) replaces Flutter's all-language
  delegates (about 80 languages, ~390 KB); a test checks they give the same
  texts and date formats as Flutter's own.
- **Report, scan and answer-sheet services are made where used** (no longer
  at start-up in `app.dart`), so their PDF and image libraries stay out of
  the first download.
- **The Chinese reading font no longer holds the first frame.** It is taken
  out of the web font list by `tool/web_postbuild.mjs` and loaded by a
  `FontLoader` in `main.dart` next to the Firebase start (web only).
- The two mascot pictures on the HTML front page load lazily; the
  `main.dart.js_N.part.js` files get `no-cache` on hosting (their names do
  not change between builds).

**Why**
- Owner 2026-12-10, "poin 4, improve it": the signed-in app took ~10 s to
  show on a phone. Measured on the build: `main.dart.js` 7.7 MB → 4.0 MB
  unpacked (≈1.6 → 1.1 MB compressed), plus the 1.3 MB font no longer
  waited for. A student never downloads the staff piece (~1.4 MB).

**For review**
- 326 Flutter tests pass (+5), analyzer 16 infos. Checked on the emulator:
  front page, `/login` (0 pieces), `/placement`, student home, admin
  dashboard and Reports (PDF built), teacher schedule deep link, parent home.
- A new screen goes into one of the `pages/*.dart` groups and its route is
  prefixed with that group (`staff.X(...)`, no `const`).
- **Midtrans stays sandbox-only (owner 2026-12-10):** the centre will not
  take real payments through Midtrans; it is there for the thesis only.

---

## 2026-12-10 — Claude (BUILD chat): fast HTML front page, three more ViewModels (v0.1.71)

**What changed**
- **The front page is plain HTML now.** `web/index.html` draws the whole
  public front page (same sections, texts and colours as the Flutter one)
  and `web/landing.js` fills in the admin's notices, hero text, class
  times, phone, address, Instagram and the Price list, read straight from
  `settings/landing` and `settings/pricing` (public docs, Firestore REST, no
  sign-in) and remembered for the next visit. The Flutter app starts only
  when needed: on any other address (`/login`, `/register`, `/placement`,
  `/student/...`), or on "/" for someone already signed in (checked in the
  browser's saved Firebase sign-in). Pointing at Sign in / Sign up /
  Placement test fetches the app code in the background so the next page
  opens faster. Local Lighthouse: performance 92, accessibility 100, best
  practices 100, SEO 100, 0.21 MB, no layout jump (the Flutter front page
  scored 0 for performance at 7.2 MB). `landing.js` has `no-cache` on
  hosting so text changes show at once.
- **Tesseract loads on demand.** The OCR library (a CDN script that
  blocked every page) is now injected the first time a scan needs it
  (`window.chineseTrackerLoadTesseract`).
- **Reading font downloaded once.** `tool/web_postbuild.mjs` (run by
  `deploy_web.sh` and `run_emulator_web.sh` after the web build) drops the
  second FontManifest entry of `Noto Sans SC Reading` (the weight-700
  alias): Flutter web ignores the weight there and fetched the same file
  twice. Android keeps the alias (pubspec unchanged). The script also
  points `landing.js` at the Firestore emulator in emulator builds.
- **Three more screens on ViewModels.** Teacher/admin Exercises tab →
  `TeacherExercisesViewModel` (filters, search, sort, ticks, bulk publish
  / draft / delete; after a bulk action or a delete the page now reads
  itself again, before it showed the old status until a reload); the
  question bank editor's rules → `QuestionBankDraft` (load, build, check,
  save fields, unsaved-changes signature); the exercise player's screen
  choice, HSK marks and recording switch → `PlayView`, `HskMarks`,
  `PlayAudioTracker` in `exercise_play_view_model.dart`. 37 new tests.
- **Fix (hosting):** the front page "/" and every app address (`/login`,
  `/student/...`) were served with `max-age=3600` (the no-cache rule only
  matched the literal `/index.html`), so a returning visitor could see the
  old page for up to an hour after a deploy. Every path without a file
  extension is now `no-cache` (the browser checks; unchanged = a small 304).
- **Fix:** saving a multiple-choice question whose marked answer lay past
  the last choice (after switching from a 6-word matching bank) threw an
  error; it now says the correct choice is empty.

**Why**
- Owner "all 3" (2026-12-10): fast front page, more ViewModels, font
  downloaded twice.

**For review**
- The HTML front page must be kept in step with `lib/features/landing/`
  and `LandingContent` (same defaults). The Flutter landing screen stays
  for the app builds (Android) and as the fallback.
- `/` with any query string (e.g. `?as=` on emulator bundles) boots
  Flutter.
- Checks: 321 Flutter tests pass + 3 skipped, analyze 16 infos.

---

## 2026-12-10 — Claude (BUILD chat): error alerts, restore drill, lighter front page (v0.1.70)

**What changed**
- **Error alerts.** Every scheduled job (ten of them) now records each run
  in `system_health/{job}` through `scheduledJob()` in `functions/shared.js`.
  A failed run puts one notice on the admin bell ("A background job
  failed", at most once per 12 hours per job). A new daily check at 08:00
  (`healthCheck`) also notices a job that stopped running (each job has its
  own allowed gap, `functions/health.js`) and more than 20 app errors in a
  day. Admins see every job, its last success or failure, and a **Check
  now** button on App errors → **System health** (`checkSystemHealth`
  callable). Rules: `system_health` is read by admins only, written by
  nobody from the app. 8 logic tests (`functions/test_health.js`) and a
  rules test.
- **Restore drill.** `scripts/restore_drill.mjs` loads a Firestore export
  (the NAS copy or `gcloud` export) into a throwaway emulator and counts
  every collection, checks the must-have ones, and can compare with an
  earlier count. Tried on the emulator: 29 collections, 654 documents back,
  and a wrong expectation fails as it should.
- **Faster first visit.** The front page no longer downloads the 4.9 MB
  bold Chinese font (its few big characters now use a 9 KB cut,
  `Noto Sans SC Landing`) or the 1.8 MB PDF engine (it starts the first
  time a PDF is opened, `openPdfData`). `robots.txt` added.
- **Labelled buttons.** 27 icon-only buttons now say what they do to
  screen readers and on hover (show password, play, remove, month arrows,
  back on the sign-in pages and more).
- **Users tab on a ViewModel.** `AdminUsersViewModel` (query, counts,
  sorting, ticks, bulk actions) with 6 unit tests; the screen keeps the
  layout and dialogs.

**Why**
- Owner asked for the four "Claude" items on the road to a professional
  app: alerts before users notice, a tested restore, clearer code, speed
  and accessibility. Lighthouse on live before: front page 13.6 MB, first
  paint 10.6 s, accessibility 93; sign-in page accessibility 88 (an
  unlabelled back button).

**For review**
- Deployed on the owner's yes the same day: rules (`system_health`) and
  all functions (84 updated, `healthCheck` and `checkSystemHealth`
  created, none deleted; 86 on live). Heartbeats appear as each job next
  runs; a job with no record yet is "unknown", never an alarm.
- The reading Chinese font is still fetched twice on the web (regular
  and the 700 alias); left so bold text never turns into fake-bold.
- Email alerts (Cloud Monitoring) are optional owner steps; the bell is
  the alert for now.

## 2026-12-10 — Claude (BUILD chat): faster Reports tab, big screens split (v0.1.69)

**What changed**
- Admin Reports reads its data once instead of keeping eight whole
  collections open live. Attendance and classes are read only from the
  period's first day (or 30 days back for retention, whichever is
  earlier); a later period reuses what was read, an earlier one reads
  again. "Numbers as of …" and a Refresh button show how fresh the
  figures are. `AdminReportsViewModel` (`ReportsSource`,
  `FirebaseReportsSource`), 5 unit tests; new reads
  `attendanceSince` / `classSessionsSince` (single-field range on
  `sessionDate`, no new index). A failed load shows a plain sentence and
  a Refresh button.
- Code split by moving only (Dart `part` files, every line checked to be
  the same before and after): the HSK paper proofreading screen
  (2,175 lines → 372 + view model, pages, slot editor, answers) and the
  landing page (1,847 → 294 + widgets, hero, sections, notices).

**Why**
- Owner asked for both after the professional review: the Reports tab
  downloaded every attendance record and class ever on each visit and
  re-rendered on every change anywhere in the centre; the two biggest
  screens were hard to change safely.

**For review**
- Invoices, users, exercises, terms, assignments and results are still
  read whole (once). Results could later come from the assignment stamps
  (`done` / `bestScore`) instead.
- Still over 800 lines, each with one big block that needs real
  restructuring (ViewModels), not moving: the teacher exercise form, the
  question import and HSK paper readers, the invoices, users and
  exercises tabs, the exercise player screen and the question bank editor.
- Checked in the emulator app (Reports this month and this year, the
  landing page end to end). Web and APK deployed; no rules or functions
  change.

---

## 2026-12-09 — Claude (BUILD chat): invoices and Classes calendar ViewModels (v0.1.68)

**What changed**
- Admin Payments: filters, sorting, student labels, totals and paging
  moved into `AdminInvoicesViewModel` (`InvoicesSource`,
  `FirebaseInvoicesSource`, `InvoiceFilter`); the tab keeps the table,
  dialogs and sheets. 5 unit tests with a fake source.
- Classes calendar (teacher and admin): classes by day, the chosen day,
  holidays, loading and errors moved into `ClassCalendarViewModel`; the
  numbers on a class card are `ClassCardStats`. 5 unit tests. A failed
  class list now shows a plain sentence instead of the raw error.
- `Lesson.fromFirestore` accepts a number for `unit`, `order` and
  `termNumber`: one lesson saved with a numeric unit (the emulator seed
  does this) made the whole lesson list on the teacher home fail. Found
  through the new load-error notice.

**Why**
- Owner: "do the invoices and attendance ViewModels too" (after the
  exercise player one in v0.1.67).

**For review**
- Behaviour should be unchanged: checked in the emulator app (admin
  Payments: labels, totals, sort, Paid filter, Discarded list; teacher
  Classes: calendar, holidays, class card, no load error).
- Web and APK deployed; no rules or functions change.

---

## 2026-12-09 — Claude (BUILD chat): professional review fixes (v0.1.67)

**What changed**
- Security: rate limits use the real caller address (`functions/client_ip.js`,
  rightmost address that is not Google's load balancer or private; 10 tests),
  `linkChild` is limited per account and per address; teachers create
  vouchers only for themselves with no invoice and may only attach an
  invoice afterwards (sessions, dates and numbers are admin-only, also in the
  UI); teachers post only staff `session` notices; students cannot change
  `linkedParentUid/Name`; Storage: teachers write only their own folders,
  unapproved accounts cannot read photos, materials or bank media.
- New teacher and admin accounts get a random one-time password, shown once
  to the admin (Copy), and must choose their own at first sign-in
  (`mustChangePassword` on the user doc). Students and parents keep the
  starting password `123456789`.
- Errors: a live list that fails says so (`LoadErrors`, a short notice at
  the bottom and an App errors record; `.noticeErrors()` on 80 streams);
  98 raw `'$e'` messages became plain sentences (`friendlyError`, EN + ID).
- Speed: teacher dashboard and admin centre figures read the last 120 days
  (`FirestoreService.dashboardDays`) instead of whole collections; the
  admin figures open once (`LiveValues`); `main.dart.js` is revalidated
  instead of downloaded every visit; security headers on hosting; the
  unused LXGW WenKai fonts (7.2 MB) are gone.
- Safety net: `.github/workflows/nightly-flow.yml` runs the 108-step
  emulator flow every night; the sign-in redirects are one tested function
  (`lib/core/router/route_guard.dart`, 6 tests); 5 rules tests + 2 Storage
  tests. The flow test had gone stale and now passes in full on GitHub:
  students book tomorrow's classes (2026-12-04 window), June 2027 classes
  are booked as class-day bookings, and a paid invoice may be discarded
  once (2026-12-01).
- Structure: `FirestoreService` is split by topic into part files under
  `lib/services/firestore/` (same class, same calls); `functions/index.js`
  is split into `functions/shared.js` (setup and helpers) and
  `functions/handlers/*.js` by topic (all 84 functions identical, checked
  by comparing every endpoint); the exercise player's rules moved into
  `ExercisePlayViewModel` (8 unit tests); the unused quiz screens and the
  lesson's broken "Start quiz" button are removed.

**Why**
- Owner asked for an honest professional review (grade B−) and said "Yes,
  all in order" to fixing areas 1–5. Area 6 (staging project, App Check
  key, SEO) stays the owner's decision.

**For review**
- Rules, Storage rules and all functions deployed (owner's yes in chat).
- Teachers who edited voucher numbers or dates now need an admin.
- The admin Reports tab still reads whole collections (opened rarely).
- On the PC the flow step "sitting 2 marked as a repeat" can time out with
  the old and the new code alike (slow trigger queue); the wait is 60 s now.

---

## 2026-12-09 — Claude (BUILD chat): UX review fixes, teacher and parent homes (v0.1.66)

**What changed**
- Bugs: stat cards shrink a long value instead of cutting it ("Rp 43..."),
  subtitles get two lines; the admin dashboard waits for its four lists
  before drawing (no "0 users · Rp 0 · nothing to do" flash); the front
  page no longer asks for a teacher link code (sign up, the centre
  approves); 31 English texts used "murid / guru / Orang Tua" and now say
  students / teachers / parents (the sidebar role chip follows the language
  switch too).
- Tables fit a 1366 px laptop: Question bank row buttons are icons (Edit /
  Delete with tooltips), Payments drops the Method column (shown under the
  amount) and fixes the invoice-number width, Users and teacher Students
  give the name column the spare room; table cell padding 14 → 12.
- One date style: `lib/core/utils/app_dates.dart` ("9 Dec 2026",
  "Wed, 9 Dec 2026", "9 Dec 2026, 14:05"); stored `yyyy-MM-dd` days on
  invoices, vouchers and news are shown the same way. Keys, CSV and PDFs
  are unchanged.
- Calendars show Saturday and Sunday like other days (holidays stay red);
  class cards hide the plain "Scheduled" chip next to Open/Concluded
  (`SessionStatusChips.quietWhenScheduled`); the admin "Needs attention"
  list shows 3 and "See all (n)"; the phone WhatsApp button is 46 px.
- Teacher home: "Hello, name", then a **Today** card (today's classes, tap
  to open; a Now badge while one runs; "answers to mark" from
  `MarkingService.openCount`), then Calendar / Gradebook / Materials as
  small chips (`teacher/widgets/teacher_today_card.dart`).
- Parent home: an at-a-glance card above the report — next booked class,
  sessions left, bills to pay with a **Pay** button to the Payments tab
  and **Book** when nothing is booked (`parent/parent_glance_card.dart`;
  `StudentProgressReport.header`).
- Student home: the three number tiles share one height and one label
  size; no History button (it is a bottom tab); two to-do exercises and
  "See all". Progress report: under three weeks of practice the chart is a
  sentence; the empty skills text no longer contradicts the practice
  average. Front page: a **Placement test** button in the top section.
- Screen readers: on the web the accessibility tree is always on
  (`SemanticsBinding.ensureSemantics` in `main.dart`), and the shell page
  body is its own semantics container, so the route barrier of the nested
  navigator no longer hides the sidebar and top bar.

**Why**
- Owner asked for a professional UX review and then "all, please do all".

**For review**
- App only: no rules, functions or data changes. 18 new EN/ID texts.
- `ensureSemantics` makes Flutter web keep a DOM tree for screen readers;
  watch for slowness on long lists (none seen on the emulator).
- Checked on the emulator: admin (1366 px, measured through the new
  accessibility tree: question bank buttons end at 1302 px, payments at
  1331 px), teacher home, student and parent homes on a phone, Pay button,
  front page. analyze 16 infos, flutter test 246 + 3 skipped.

---

## 2026-12-07 — Claude (BUILD chat): Exercises page laid out like Users, always a table (v0.1.65)

**What changed**
- Exercises (admin and teacher, `teacher_exercises_tab.dart`): the toolbar
  is laid out like the Users page. Full width, 32 px page padding, a
  search box that stretches, Export CSV / Question bank / **New exercise**
  (filled) on the right, the Type / Level / Skill filters on the line
  under it, the date chips under those. Same 48 px boxes as Users. Phones:
  search + New exercise, filters, then Export and Question bank.
- The list stays a table when it is empty: the column headers stay and
  the "No exercises yet" message shows inside the table.
- Shared pieces: `AppDataTable.empty` (a widget shown under the header
  when there are no rows) and `PagedListBody.bodyShowsEmpty` (lets the
  table draw its own empty state). Other pages are unchanged.

**Why**
- Owner: "in the exercise page please make sure follow the current UIUX,
  also i would like it be a table" (the toolbar sat squeezed in the middle
  and an empty list showed no table).

**For review**
- Layout only; no data, rules or functions change. Checked on the
  emulator: admin and teacher at 1440 px, filtered to nothing (HSK 6),
  phone width.

---

## 2026-12-04 — Claude (BUILD chat): the server books today and tomorrow only (v0.1.64)

**What changed**
- `bookingRefusal` (`functions/scheduling.js`) takes `opts.maxDate`; a
  later class is refused as `too_early`. `bookingMaxDate(nowMs)` = tomorrow
  in Jakarta.
- `bookSessionTx` passes it only for `via === "student"` (the `bookSession`
  callable: the student or a linked parent). Class-day bookings
  (`class_day`) and a waiting-list move-up (`waitlist`) are made by the
  centre and keep booking ahead. `joinWaitlist` uses the same window.
- App: refusal text "You can book this class from the day before."
  (`bookingTooEarly`, EN + ID).
- `functions/test_scheduling.js`: the window (Friday → Monday refused,
  today and tomorrow open, Monday from Sunday, midnight in Jakarta,
  waiting list).

**Why**
- Owner: yes to the server limit, so an old app or a direct call cannot
  book further ahead than the app shows.

**For review**
- Functions deployed: `bookSession`, `joinWaitlist` only (owner's yes,
  2026-12-04).
- Emulator: Monday refused `too_early` (booking and waiting list), Saturday
  booked, class-day bookings still made for the next two Mondays.

---

## 2026-12-04 — Claude (BUILD chat): front-page notices as a big Notification section (v0.1.63)

**What changed**
- The admin's notices on the public front page are now a **Notification**
  section at the very top (above the hero): a bell and a large heading,
  then one big card per notice with a type chip (Holiday / Important /
  Info), the dates, a large title and the text. Phones put the icon in the
  chip row so the text uses the full width. No notice today = no section.

**Why**
- Owner: "notification is to be put above in landing page, put in a
  section called a Notification, make it bigger so the student can see it".

**For review**
- Front page only (`landing_screen.dart`, `_NoticeBand`, `_NoticeCard`);
  no data or rules change. Checked on the emulator at 1280 px and 375 px.

---

## 2026-12-04 — Claude (BUILD chat): students see classes for today and tomorrow only (v0.1.62)

**What changed**
- The **Class sessions** list on the student home and the parent page
  (`student_sessions_section.dart`) shows only today's and tomorrow's
  classes (Jakarta days) instead of the next 14 days. A Monday class
  appears on Sunday. Title and empty text say "today and tomorrow".

**Why**
- Owner: "class need only to be available for student to see is today
  class and tomorrow class, let say monday class can only be seen on
  sunday".

**For review**
- App only: `bookSession` still accepts any generated session (an old APK
  or a direct call could book further ahead). A server limit needs a
  functions deploy (owner's yes).
- Bookings made by a voucher's class day are not affected; the student
  sees them from the day before.
- Checked on the emulator (Fri 4 Dec: Friday and Saturday only).
  analyze 16 infos; flutter test 246 + 3 skipped.

---

## 2026-12-04 — Claude (BUILD chat): starting password 123456789, forced change at first sign-in (v0.1.61)

**What changed**
- Sign up (student and parent) and the admin **New user** form have no
  password box any more. Every new account starts with the password
  `123456789` (`AppConstants.defaultPassword`); a note on both forms says so.
- **Choose your password** page (`/change-password`,
  `lib/features/auth/first_password_screen.dart`): shown right after sign-up
  and whenever someone signs in with `123456789`. It cannot be skipped
  (router redirect before the waiting page); the new password must be 8+
  characters and not the starting one. Sign out is the only other way out.
- `AuthService.mustChangePassword`: set at sign-up and on a sign-in with
  the starting password, kept per account on the device
  (SharedPreferences `mustChangePassword_<uid>`), cleared by a password
  change.
- Forms: the email box is first. Parent sign-up asks only email, name,
  WhatsApp and the child code (no Chinese name). The student form's parent
  part is "Parent name" + "Parent WhatsApp". The admin form's Chinese name
  is optional for students too (missed on 2026-12-04 morning).
- **Bug fix:** the admin New user form made the sign-in through a second
  Firebase app that was never pointed at the emulator, so in an emulator
  build the account landed on the LIVE Auth (the profile stayed in the
  emulator). Emulator builds now call `useAuthEmulator` on it.
- 8 new words (EN + ID), 4 changed.

**Why**
- Owner: "the default password after you register is 123456789, but after
  first login, if it still the default one, please make a page where there
  is change password"; "put the email entry in the upper one, parents
  should just have the name and whats app".

**For review**
- Security: everyone knows the starting password, so an account is open to
  anyone who knows its email until its owner signs in for the first time
  (owner accepted this, 2026-12-04). The change page is forced on any
  device that signs in with `123456789`, so a forgotten change is caught
  at the next sign-in; the flag itself is only on the device.
- No rules or functions change.
- Live Auth may hold one stray account from the emulator test,
  `adminmade1@test.chinesetracker` (no profile). Owner: delete it in the
  Firebase console → Authentication.
- Checked on the emulator: sign-up → change page → refused `123456789` →
  saved → waiting page; admin-made account → sign-in with `123456789` →
  change page. analyze 16 infos; flutter test 246 + 3 skipped.

---

## 2026-12-04 — Claude (BUILD chat): admin Landing page, notices on the front page (v0.1.60)

**What changed**
- Admin sidebar **Landing page** (after News, `admin_landing_tab.dart`):
  - **Notices**: a strip at the top of the public front page (Holiday, Info
    or Important), shown only between its dates; add, edit, delete; each
    row says Showing / Coming / Ended. At most 10.
  - **Texts and contacts**: the label and text of the hero, the class times,
    the WhatsApp/phone (every WhatsApp button follows it), address and
    Instagram. The boxes show the current text; an emptied box goes back to
    the original.
  - **Preview** opens the front page inside the app (signed-in people are
    otherwise sent to their home page), with **Close preview**.
  - Prices stay on the Price list (a link points there).
- Stored in `settings/landing` (`lib/models/landing_content.dart`); the
  front page falls back to its built-in text while it loads, when it is
  missing, or when it cannot be read.
- `firestore.rules`: `settings/landing` read by anyone, written by admins.
  Rules tests +4 (99 pass, 1 skipped). `test/landing_content_test.dart`
  (5 tests). 47 new words (EN + ID).

**Why**
- Owner 2026-12-04: edit the front page from its own place in the admin,
  and put notices on it (e.g. holidays).

**For review**
- Rules deployed by the BUILD chat on the owner's go-ahead (2026-12-04,
  `firebase deploy --only firestore:rules`; the only change since the
  2026-12-01 deploy was this block). Checked without sign-in:
  `settings/landing` answers (404 until the first save), `settings/scheduling`
  is still refused (403).
- The privacy policy and the waiting page still name the phone number in
  their own text; change them in code if the number changes.

---

## 2026-12-04 — Claude (BUILD chat): registration needs only a name and a phone

**What changed**
- Register (student), complete profile and the student's own profile tab:
  the Chinese name is optional. Register, complete profile and the admin's
  New user form: the parent name and parent phone are optional; the parent
  section says "Optional. Leave empty if you handle your own account."
- Still required: Indonesian name, WhatsApp number, email and password
  (a parent account still needs the child code).

**Why**
- Owner 2026-12-04 (testing on an Android tablet): only the Indonesian name
  and the phone number should be mandatory; older students register without
  a parent.

**For review**
- Client only. The service and the rules already stored these fields as
  optional. Names without a Chinese name already fall back: staff see the
  Latin name, classmates its first word.

---

## 2026-12-04 — Claude (BUILD chat): exercises and tests look like a sheet of paper (v0.1.59)

**What changed**
- New `lib/features/student/widgets/play_layout.dart`, used by the exercise
  player and the test player:
  - the question sits in a paper column (760 px), or two pages side by
    side (1240 px) when a reading text or lesson text comes with it;
  - wide screens (1100 px and up) get a question map on the left; phones
    get the map as a strip at the top;
  - "Check again" marks a question; the map shows it, and the submit or
    next-part dialog lists the marked numbers;
  - a fixed bottom bar with Back / Next / Submit;
  - keys: 1–9 or A–I choose, Enter or → next, ← back (not while typing).
- Exercise player: a close button that asks "Leave this exercise?" while
  answers are not sent (also on the browser back), and a thin progress line
  under the title. A chosen answer lights up the whole card; choice text
  and the prompt are bigger.
- `app_shell.dart`: page content is at most 1280 px wide on big monitors
  (`kAppContentMaxWidth`), centred.
- 9 new words (EN + ID), `test/play_layout_test.dart` (5 tests).

**Why**
- Owner 2026-12-04: on a big monitor everything felt stretched, worst in
  exercises; the owner chose all six suggestions.

**For review**
- Client only; no rules, functions or data changes. "Check again" marks
  live on the device only (not saved).
- Checked on the emulator at 1700×950 and 390×800: exercise (keys, flag,
  submit warning, leave dialog) and a supervised test (picture choices,
  map, keys).

---

## 2026-12-04 — Claude (BUILD chat): the PC can build the Android APK (toolchain checked)

**What changed**
- `scripts/deploy_web.sh`: on Windows (Git Bash) a short Java temp folder
  and `kotlin.incremental=false` for Gradle; JAVA_HOME defaults to the Mac
  path only where it exists (Flutter uses Android Studio's Java 17 on the PC).

**Why**
- Owner 2026-12-04: the BUILD chat builds the APK from now on. A debug test
  build on the PC failed first with "Unable to establish loopback
  connection", then with Kotlin "different roots" (project on D:, pub cache
  on C:); with both settings `flutter build apk --debug` built (not deployed).

**For review**
- The first build downloaded Android platform 36 and 35, build-tools 36,
  NDK 28.2 and CMake 3.22.1 itself (licences were already accepted).
  Developer Mode was not needed; the space in the user folder did not
  matter. Still missing on the PC: the release keystore and
  `android/key.properties` (owner, by USB stick).

---

## 2026-12-04 — Claude (BUILD chat): a failed APK download stops the deploy

**What changed**
- `scripts/deploy_web.sh --web-only`: when the live APK cannot be downloaded
  whole (curl error, not HTTP 200, or fewer bytes than its Content-Length)
  the deploy stops with "try again" and the site keeps its APK. The APK is
  left out only on a 404, or when the whole answer arrived and is not a
  valid APK (today: the 2 KB index.html the SPA rewrite serves).
- Follow-up (PLAN nit): no headers file (curl never connected) no longer
  ends the script before its own message. Hosting sends the APK without a
  Content-Length, so the whole-zip test is what catches a cut download.
  The APK rebuilt on the Mac (117,957,903 bytes) is now kept by the step.

**Why**
- PLAN review of a237560: a cut download would otherwise take a GOOD APK off
  the site, and only the Mac (keystore) can build a new one.

**For review**
- Tried on the PC against the live URL (left out, whole index.html), a
  missing file, and an unreachable address (deploy stops).

---

## 2026-12-04 — Claude (BUILD chat): the Android APK on the site was cut short; deploy script checks it

**What changed**
- `scripts/deploy_web.sh`: the copy of the live APK that a `--web-only`
  deploy puts back is now downloaded uncompressed with retries and checked
  as a whole zip (`unzip -tq`). A damaged copy is left out (the Android
  download is hidden) with a warning to run `--apk` on the Mac; any APK
  about to be deployed is checked the same way. Building an APK now needs
  `android/key.properties`, so a machine without the release key cannot
  publish a debug-signed APK.
- Deployed: the damaged APK is off the site until the Mac rebuilds it.

**Why**
- Owner 2026-12-04: "the APK when I try it, it's broken". The live file was
  13.5 MB of the 109 MB APK with no zip end (a download cut on 2026-12-02
  20:36), and every web-only deploy since had put that copy back.

**For review**
- Owner step on the Mac: `scripts/deploy_web.sh --apk` (builds today's app
  with the release key and puts it back).

---

## 2026-12-02 — Claude (BUILD chat): scanned questions on the page of their pictures; easier add/delete

**What changed**
- `hsk_paper_import.dart`: a question that gets its own pictures is put on
  the page of those pictures (HSK 2 6-10 had been put on page 2 because the
  engine did not read their numbers on page 3; HSK 1 9-10 move to page 4).
- Proofread screen: a question with pictures shows on its pictures' page;
  the question menu is a labelled **Add · delete** button (was "…"); an
  **Add a question on this page** button under each page's list (works on a
  page with no questions too, `addSlotOnPage`). "1 picture" (plural fixed).
- Tests: `test/hsk_paper_proofread_vm_test.dart` +2 and the button in the
  widget test.

**Why**
- Owner 2026-12-02 (screenshot of H226193Z): page 2 has 5 numbers but the
  list showed 10; could not find how to add or remove a question.

**For review**
- Whole-paper harness: only HSK 2 6-10 and HSK 1 9-10 changed page; the
  rest unchanged.

---

## 2026-12-02 — Claude (BUILD chat): paper scanner for HSK 1, 2, 4, 5, 6; add and remove questions

**What changed**
- `lib/core/utils/question_import_hsk_paper.dart`: the reader now knows the
  format of each level (HSK 1, 2, 4, 5, 6; HSK 3 keeps its rules): which
  numbers are true/false, picture, choice, matching, word bank, word order,
  "use the word" and essay, and how many pictures each question has. New:
  two-column pages read left column first (also a page with one row of
  numbers), group headings `80-81.` with the passage on every question,
  the pinyin line above each line on HSK 1-2 (choices are saved as
  "pinyin + characters"), choices printed to the right of the sentence,
  answer boxes stripped, the "use the word" keyword from its own line.
- `paper_image_ops.dart`: picture finding ignores table lines (by covered
  length, also tilted ones), never joins pieces across a removed line, and
  keeps tall narrow pictures. `hsk_paper_import.dart`: each question gets
  its own pictures from its block (the example's are skipped); when the
  count does not add up the whole block is flagged.
- `hsk_paper_draft.dart`: a true/false or writing question may carry its
  own picture (`imageBox` on save); a slot number can change.
- Proofread screen (`hsk_paper_proofread_screen.dart`): a menu on every
  question (**Add a question after this one**, **Change the number**,
  **Delete this question**, optionally numbering the rest one lower); a
  **Picture** row on every question (add, redraw, remove, pick the page);
  picture questions keep a prompt field. 14 new l10n keys.
- Tests: `test/hsk_paper_proofread_vm_test.dart` (add, delete, renumber,
  own pictures, the menu in a widget test); `test/hsk_paper_layout_test.dart`
  (whole papers from `PAPER_FULL`, skipped in CI); the synthetic reader test
  is now an HSK 3 paper. `tool/paper_measure` can save page pictures
  (`PAPER_PNGS=1`).

**Why**
- Owner report 2026-12-02 (xlsx + five papers): HSK 2 opened but all
  wrong; HSK 1, 4, 5, 6 lost many questions; questions could not be added
  or removed. Owner answers: pinyin is the line above; a shared passage
  goes on every question.

**For review**
- Measured on the owner's papers (missing questions before → after):
  HSK 1 11 → 5 (21-25: picture words, typed by hand), HSK 2 10 → 1
  (question 5: a flat picture not found), HSK 4 26 → 0, HSK 5 34 → 0,
  HSK 6 63 → 0. HSK 3 practice paper still 79 of 80 right as read.
- Still to proofread: flat pictures (thin line drawings), characters the
  engine loses on widely spaced lines (HSK 2 51-56), pinyin punctuation.
- The papers and their texts stay in git-ignored `local_papers/`.

## 2026-12-02 — Claude (BUILD chat): own address easy-study.id

**What changed**
- The site now also answers at **https://easy-study.id** (owner's domain at
  Hostinger, connected in Firebase Hosting; the old
  https://chinese-tracker.web.app keeps working).
- `functions/index.js` `APP_URL` (the link in push notices) is the new
  address; `storage.cors.json` allows `easy-study.id` and
  `www.easy-study.id`; docs, install guide, App Store notes and the trial
  student guide use the new address.

**Why**
- Owner 2026-12-02: the centre's own address.

**For review**
- Owner: deploy the functions, apply the CORS file in Cloud Shell
  (OWNER_PROCEDURES "Storage bucket CORS"), add `www.easy-study.id` as a
  redirect in Hosting, update the Midtrans finish URL.
- Browsers keep sign-ins, saved accounts, theme and language per address:
  people sign in once more on the new address, and turn notifications on
  again there.

---

## 2026-12-01 — Claude (BUILD chat): classmate names, app errors, two data fixes, reliable PC emulator

**What changed**
- **Classmates by Chinese name** (owner decision 2026-11-16, left open since
  Build 2B): the booking step `bookSessionTx` (booking, class-day booking,
  waiting list) and the app-side bookings now store `studentNameChinese` on
  the attendance record; `AttendanceRecord` reads it; the student's class
  page shows classmates by it. Records made before show the first Latin
  word until they are booked again.
- **App errors:** `lib/services/error_reporter.dart` sends a short record of
  any error the app meets on a signed-in person's device to `client_errors`
  (message, type, stack, page, account, platform; at most 20 per visit, each
  error once). Rules: a signed-in user may add one about themselves with
  bounded fields; only admins read and clear. Admin screen Centre settings →
  **App errors** (`/admin/app-errors`, newest 50, Clear these). Emulator
  bundles also print Flutter errors to the console.
- **Two data fixes (PLAN notes):** `stampAssignments` now updates assignments
  with a BulkWriter and skips missing ones, so an assignment deleted during a
  progress refresh no longer comes back as a ghost; `reindexSheet` reads the
  sheet's questions and writes its summary in one transaction, so questions
  saved one after another cannot leave an old count.
- **PC emulator:** the socket folder is given through TEMP instead of
  JAVA_TOOL_OPTIONS, whose "Picked up" line broke the Storage rules runtime
  (every allowed upload was refused on this PC). CLAUDE.md PC note updated.

**Why**
- Owner 2026-12-01: "okay we do all" (the suggested list).

**For review**
- All functions and the Firestore rules (`client_errors`) deployed by the
  owner on 2026-12-01 ("Deploy complete").
- Rules tests on this PC for the first time in full: 95 pass, 1 skipped
  (new: app errors, voucher delete, voucher counter).
- Emulator: stamping an existing assignment updates it, a missing one is not
  recreated. `node functions/test_list_index.js`, `test_progress.js`,
  `test_payments.js` pass; `flutter test` passes; analyze 16 infos.
- Trial preparation waits for a date from the owner.

---

## 2026-12-01 — Claude (BUILD chat): unique voucher codes, faster teacher Dashboard, payment receipt PDF

**What changed**
- **Unique voucher codes:** `nextVoucherCode` keeps a monthly counter
  `voucher_counters/{yyyy_MM}` (functions only; no client rule) that only
  goes up, and also looks at the highest code in use (vouchers from before
  the counter). A deleted voucher's code is never given again; two at once
  never share. New callable `reserveVoucherCode` (staff) gives the New
  voucher form its code; if it cannot be reached the form reads the month's
  highest code (one document) instead of downloading every voucher as before.
- **Faster teacher Dashboard:** new `LiveValues` widget
  (`lib/core/widgets/live_values.dart`) opens all nine lists at once and keeps
  them; the nested StreamBuilders opened them one after another (each waited
  for the students) and reopened the inner lists whenever an outer one
  changed. A list that fails shows as empty instead of waiting forever.
- **Payment receipt PDF:** paid invoices get **Receipt (PDF)** on the
  student's and parent's Payments and in the admin's ⋮ menu: one A4 page in
  the reader's language (centre name, number, date paid, student, item,
  sessions, method, amount, "Paid in full"), built on the device
  (`PaymentReceiptPdf`, Noto Sans SC as the other reports), saved with
  `Printing.sharePdf`.

**Why**
- Owner 2026-12-01: chose all three suggested improvements.

**For review**
- Functions `reserveVoucherCode` (new), `markInvoicePaid` and
  `midtransNotification` (counter) deployed by the owner on 2026-12-01.
- Emulator, 6 checks: a student is refused a code; codes after a deleted
  voucher are new; a paid invoice continues the count; two at once differ.
- `test/live_values_test.dart` (all streams opened at once, values kept,
  errors as empty, no reopen on redraw, listeners closed) and
  `test/payment_receipt_pdf_test.dart` (PDF with Chinese text builds);
  `flutter test` 228 pass, analyze 16 infos. The receipt's look was not
  viewed on this PC (no PDF renderer); check one on live.
- The teacher Dashboard's student list does not load on this PC's emulator
  (before and after the change); it loads on live (owner).

---

## 2026-12-01 — Claude (BUILD chat): right size on phones and tablets

**What changed**
- **Bottom bar on phones** (`AppShellScaffold.mobileBar`): at most 5 items;
  roles with more pages show 4 plus **More** (a sheet with the rest and Sign
  out); a page opened from More shows its name on that slot. Admin keeps
  Dashboard, Users, Classes, Payments; teacher Dashboard, Students,
  Exercises, Classes; student Home, My classes, Lessons, Progress. Parents
  (4 pages) unchanged.
- **Top-bar buttons reachable on phones:** the buttons that only lived in
  the computer's top bar (admin **New voucher**, **Timetable** + New class;
  teacher **Schedule** + New class; Scan worksheet) show in a strip under
  the title on phones; the duplicate floating button is hidden there.
- **Headers that squeezed their title:** Payments (new shared
  `PageHeaderBar`: title on its own line and buttons wrapping below 720 px)
  and News (text and button wrap). `ShellNestedPage` action bars wrap
  instead of pushing buttons off the screen (Question bank ⋮ menu).
- Emulator bundles print Flutter errors to the browser console (never on
  live), to find broken screens.

**Why**
- Owner 2026-12-01: fix the Payments page on phones; "make sure that when it
  open with different device, the apps is in the correct resolutions".

**For review**
- Checked on the emulator at 375 px (phone): every admin page, the
  teacher's Dashboard, Students, Exercises, Classes and Grades, the
  student's Home and Payments, and the parent's home; 768 px (tablet):
  Payments; 1100 px (computer) unchanged.
- Seen in the emulator at every size (not a size problem, not changed):
  admin Classes and Reports, the teacher Dashboard keep loading, and the
  student Payments card said 0 sessions while the voucher said 7. The data
  was right; some live lists never delivered their first update in that
  emulator run. To confirm on live.
- `flutter test` 226 pass, analyze 16 infos. Hosting only.

---

## 2026-12-01 — Claude (BUILD chat): delete a voucher and its invoice together, softer light mode, 易华

**What changed**
- **Voucher ↔ invoice delete (owner):** deleting a paid invoice (Payments →
  ⋮ → **Delete (with its voucher)**) or a voucher (Vouchers page, student
  page) removes both: the voucher and its `voucher_history/{invoiceId}_purchase`
  entry are deleted, the invoice goes to Discarded invoices with the reason
  (`voucherDeleted`, `deletedVoucherCode`, `statusBeforeDiscard`) and can no
  longer be restored. Refused while a session of the voucher is used or
  booked (`payments.voucherRemovalRefusal`). Discarding a pending invoice also
  deletes its unused voucher.
  - `discardInvoice` now accepts paid invoices; new callable `deleteVoucher`
    (admins; teachers only for an unpaid voucher). Shared transaction step
    `removeVoucherWithInvoice`.
  - Firestore rules: `student_class_terms` delete is `false` for clients
    (only through the two functions).
- **Mark as paid feels faster:** the photo is made smaller in the browser
  (longest side 1600 px, JPEG 0.82, `lib/core/utils/photo_shrink*.dart`)
  and a "Uploading the photo and saving the payment…" window shows until it
  is done.
- **Light mode softer** (both palettes): background, cards, borders and inputs
  a step darker, secondary text a step darker; dark mode unchanged.
- **Landing page:** the big character is now 易华 (was 易), fitted left of
  the pencil.
- **Old live test password removed** from the 8 files (owner reset it
  2026-12-01); `TestAccounts.password` has no live default, the seed scripts
  read `TEST_PASSWORD`.

**Why**
- Owner 2026-12-01: light mode too bright; "the status is paid, but somehow
  a bit slow, also i want to be able to delete it"; "voucher when deleted also
  delete payments, so both of them is connected" (chose: keep a record, block
  when used); "i want to put 易华 in there"; test passwords reset.

**For review**
- Functions `discardInvoice`, `deleteVoucher` (new) and Firestore rules
  deployed by the owner from the PC terminal on 2026-12-01 ("Deploy
  complete"); hosting deployed.
- Emulator script, 20 checks: paid invoice deleted with its voucher, ledger
  entry gone, restore refused; used and booked vouchers refused both ways;
  teacher refused on a paid voucher, allowed on an unpaid one; plain discard
  and restore unchanged. Checked in the browser: menu item, window, Discarded
  list (red line, no Restore). Photo shrinking is first tried on live
  (uploads fail on this PC's emulator).
- `node functions/test_payments.js` (new refusal cases), `flutter test` 226
  pass, analyze 16 infos.

---

## 2026-11-26 — Claude (BUILD chat): nightly backup copy on the NAS (setup rewritten)

**What changed**
- `scripts/setup_nas_backup_gcp.sh` rewritten for Google Cloud Shell (no
  install): bucket `gs://chinese-tracker-backups` (asia-southeast2, uniform
  access, public access blocked, objects deleted after 2 days); service
  account `firestore-export` (`datastore.importExportAdmin`, `storage.admin`
  on that bucket only) used by a Cloud Scheduler HTTP job
  `firestore-nightly-export` that calls the Firestore export API at 02:00
  Jakarta: no Cloud Function; service account `nas-backup` with
  `storage.objectViewer` on the backup bucket and the file bucket, and its key.
- NAS side is now one Docker project (`scripts/nas/docker-compose.yml`,
  rclone 1.68.2) running `scripts/nas/backup_loop.sh`: runs at start, then
  03:00 Jakarta; copies exports, syncs files with a dated `deleted/` folder,
  keeps 7 days, writes `LAST_RUN.txt`. Replaces `nas_backup_sync.sh` and the
  UGOS Task Scheduler step.
- `.gitattributes`: `scripts/nas/*` and `scripts/*.sh` keep Unix line endings;
  the container also strips `
` in case.
- Privacy policy (EN + ID): data is stored with Google Firebase "with a backup
  copy on the centre's own storage device". Retention stays 7 days.

**Why**
- Owner 2026-11-26: asked to set up the NAS backup. Firestore's own backups
  cannot be downloaded, so the database needs an export to a bucket.

**For review**
- Not yet run: the owner runs the Cloud Shell script and creates the Docker
  project (`docs/NAS_BACKUP_SETUP.md`). IAM changes and the key are the
  owner's; Claude never sees the key.
- `backup_loop.sh` tested on the PC with a fake rclone: copy, sync,
  pruning of folders older than 7 days, `LAST_RUN.txt`, next-run timing.
- Hosting (privacy text).

---

## 2026-11-26 — Claude (BUILD chat): download the payment photo; photo upload live

**What changed**
- The payment photo window (Payments → receipt button on a paid invoice)
  has a **Download** button: it saves the photo as
  `payment_<invoice number>.<jpg|png|webp>` (`PaymentService.paymentProofBytes`,
  `file_download.downloadBytesFile`).
- The owner deployed the Storage rules and `markInvoicePaid` /
  `midtransNotification` from the PC terminal; the photo upload now works
  on live (owner, 2026-11-26).

**Why**
- Owner 2026-11-26: "need a download button for it".
- The earlier "unauthorized" upload error was only the missing deploy:
  the Terminal panel could not find `firebase` (the CLI is installed in the
  Claude app's own folder). Command that works is in
  `docs/OWNER_PROCEDURES.md` § "Storage rules that read Firestore".

**For review**
- Hosting only. Checked on the emulator: the photo shows and Download
  saves the same file (39,287 bytes, image/png).

---

## 2026-11-26 — Claude (BUILD chat): payment photo up to 20 MB

**What changed**
- Storage rule `payment_proofs/` allows images under 20 MB (was 10); the
  app says plainly when a photo is larger instead of "unauthorized".

**Why**
- Owner's first live upload was refused (`firebase_storage/unauthorized`).
  Either the Storage rule / cross-service grant is not live yet, or the
  phone photo was over 10 MB; one `firebase deploy --only storage` by the
  owner (answer Y to the grant) covers both.

**For review**
- Storage rules + hosting. Rules test updated (21 MB refused).

---

## 2026-11-26 — Claude (BUILD chat): one voucher per paid invoice, payment photo required

**What changed**
- **Double voucher fixed.** When the admin made a voucher with **New
  voucher** from a pending invoice, then marked the invoice paid,
  `markInvoicePaid` did not see the voucher (it only looked at the
  invoice's `classTermId`) and opened a second one. `linkedTermSnap` now
  also finds a voucher whose `sourceInvoiceId` is the invoice, inside the
  transaction; the Midtrans webhook uses the same lookup.
- **Vouchers opened on payment get a code** (`yyyy_MM_NNN`, the next one of
  the month in Jakarta, read in the transaction) instead of "—".
- **Payment photo required** (owner): **Mark as paid** asks for a photo of
  the receipt / cash (Cash) or of the transfer (Bank transfer). The app
  uploads it to Storage `payment_proofs/{invoiceId}/` and the function
  refuses without it (path must belong to that invoice and exist); the
  invoice keeps `proofPath`. A paid invoice with a photo shows a receipt
  button in Payments that opens it. If recording fails, the photo is
  deleted again.
- Storage rule `payment_proofs/{invoiceId}/{file}`: admins only, images
  only (no SVG), under 10 MB.

**Why**
- Owner 2026-11-26: Vouchers showed 2 for 1 invoice; every cash or transfer
  payment should keep a picture as documentation.

**For review**
- Functions `markInvoicePaid`, `midtransNotification`; Storage rules;
  hosting. Online (Midtrans) payments need no photo.
- Emulator script (10 checks): no photo / missing photo / another
  invoice's photo refused; paid with a photo; one voucher with a code; a
  voucher made first from the pending invoice is kept and marked paid, no
  second one. Rules tests: the refusals pass; the allowed uploads fail on
  this PC for every folder (known emulator upload problem), so the
  admin upload is first proven on live.
- The existing live duplicate (Test Student 1) is left for the owner to
  delete in Vouchers.

---

## 2026-11-26 — Claude (BUILD chat): calmer colours, Sepia for admins, Kertas for the rest

**What changed**
- The signed-in app has two calmer colour styles (`AppStyle` in
  `lib/core/theme/app_theme.dart`), each with a light and a dark palette:
  - **Kertas** (teachers, students, parents, sign-in screens): neutral
    paper-grey page, white cards, a softened brand teal (`#2F6F62`), sand
    instead of the bright yellow.
  - **Sepia** (admins): warm paper page (`#F2EDE3`), cream cards, olive
    actions (`#5E6B4F`), soft contrast.
- `ThemeController.setStyle` swaps the palette; `app.dart` follows the
  signed-in role (`AuthService` listener), so the colours change on sign-in
  and sign-out. Light / Dark / Device still works on top of both.
- The old "Pensil" palettes (bright teal, yellow, cream) are gone from the
  app; the landing page keeps its own `LandingBrand` colours.

**Why**
- Owner 2026-11-26: the theme was "a bit hard to look at daily"; chose
  Sepia for admin, Kertas for everyone else.

**For review**
- Hosting only. `flutter test` 226 pass (new test: style by role in both
  modes); analyzer 16 infos. Checked on the emulator: admin dashboard in
  Sepia light and dark, student home in Kertas.
- Report PDFs and the landing page are unchanged.

---

## 2026-11-26 — Claude (BUILD chat): calmer fonts, Chinese never bold

**What changed**
- Inside the app, Latin text uses **Noto Sans** (Google Fonts) instead of
  Lexend; the landing page keeps Lexend.
- Chinese text uses **Noto Sans SC Regular** instead of the Kai face (LXGW
  WenKai), cut to GB2312 + Latin/pinyin/punctuation by
  `tool/subset_reading_font.py` (`assets/fonts/NotoSansSC-Reading.ttf`,
  2.5 MB; the Kai files were 3.5 MB each). Weight 700 maps to the same
  Regular file, so Chinese is never bold (no fake bold either), even in
  headings and names. Report PDFs keep the full Noto Sans SC.

**Why**
- Owner 2026-11-26: "a font where we can look it nicely for a long time",
  and Chinese "easier to read, maybe do not bold it".

**For review**
- Hosting only. Checked on the emulator: names and 合格 on the leaderboard
  stay regular next to bold numbers. `flutter test` 225 pass; analyzer
  16 infos. To undo: point `AppTextStyles.chineseFamily` back to
  `LXGW WenKai` and restore its `fonts:` block in `pubspec.yaml`.

---

## 2026-11-26 — Claude (BUILD chat): Answer sheet on every worksheet

**What changed**
- **Answer sheet card** on the worksheet screen (admin on web): upload the
  answer PDF; the app reads it on this computer, matches each answer to its
  question and opens a **check screen**: every question next to the key
  read, the key it has now and a status (already right / will be saved /
  check this one / not in the PDF / free writing), filters, and the PDF's
  text beside the list. The admin fixes the odd one and presses **Save
  keys**. Later: **Open PDF**, **Read again**, **Replace**, remove.
- **Reader** (`lib/core/utils/answer_sheet_parser.dart`, pure): `1. A`,
  `1．A`, `1、A`, `(1) A`, `1.A2.C`, ranges `41-45 ECBAD`, number/answer
  tables, √ × 对 错, written answers, blanks; cuts out the listening script
  (`听力材料`, `听力文本`, `录音文本` …) and, when the PDF has an answer
  heading (`答案`, `参考答案`, `Kunci jawaban`), reads only under it. A new
  block starts where the numbering starts again at 1 (Standard Course keys).
- **Matching and checks** (`lib/features/question_bank/answer_sheet_check.dart`,
  pure): one numbering → n-th question (shifted when the key starts later,
  e.g. 41–60); blocks → the worksheet's parts (or the parts that have a key);
  else in order with a warning. Choices by letter, mark or the choice's own
  text; word order through `orderSegments`; typed hanzi / pinyin with `/`
  alternatives; blanks split by `|`, `；`, `，` or spaces; free writing has no
  key. Save goes through the same `SheetAnswerKeyPlan` as the Answer key
  dialog, which now also takes pinyin keys and `/` alternatives.
- **PDF text** (`lib/services/answer_sheet_service.dart`): the PDF's own text
  through pdfrx; a PDF of pictures is read by the built-in paper reader
  (PaddleOCR in the browser). No outside service.
- **Storage:** `answer_sheets/{uid}/…`, admin read/write/delete only, PDF
  only, under 25 MB (it is the key; teachers and students never read it).
  The worksheet's questions carry `answerSheet {path, name, size,
  uploadedAt, uploadedBy}`. A listening script found in the PDF may be saved
  as the transcript (ticked when the sheet has none).

**Why**
- Owner 2026-11-26: "all the question bank should have something called
  answer sheet, i have the pdf, just need to upload it … the work of admin is
  just checking." Owner answers: official HSK keys, Standard Course keys and
  centre-made keys; one PDF per worksheet; text that can be selected.

**For review**
- Storage rules changed (new `answer_sheets` match); 3 new rules tests.
- `flutter test` 225 pass (16 new in `test/answer_sheet_parser_test.dart`);
  analyzer 16 infos; rules tests 90 pass, 1 skipped.
- Emulator: the check screen read a made-up key PDF on worksheet 310901-KK
  (2 to save, 8 right, 1 flagged "fewer choices", fixed, saved: keys written).
  The PDF upload could not finish on the shared dev emulator, whose Storage
  answers 500 for every rule that reads Firestore (also `question_bank_media`
  and `paper_drafts`); the new rule passed on its own emulator. Save now
  uploads the PDF first, so a failed upload writes nothing.
- No official key was committed or typed out; tests use made-up keys.

## 2026-11-26 — Claude (BUILD chat): Build 9, part 2 — the heavy lists

**What changed**
- **Shared paging pieces** (`lib/core/paging/paged_controller.dart`):
  `MergedPageSource` (several newest-first sources read as one list, each a
  page at a time), `FilteredPageSource` (a bounded query narrowed further in
  the app) and `MappedPageSource` (a page joined with its 25 names or
  summaries). `ExportCsvButton` takes an async row source, so a paged list
  exports its whole range.
- **Teacher Students tab:** active students by name, 25 a page through the
  Users search index (search and HSK level are queries); each row's numbers
  come from the student's `progress_summary` instead of six whole
  collections. The "need attention" figure is a count.
- **`progress_summary.roster`** (functions, `progress.rosterOf`): homework
  assigned / done / late, practice average, sessions left, lessons, last
  activity and the attention reasons, worked out with the same rules as
  the app's TeacherStatsUtils / TeacherAttentionUtils. The refresh also
  stamps each assignment `done` / `bestScore`. New triggers:
  `onAssignmentWritten`, `onLessonProgressWritten`; a profile change
  (name, level, on/off, approval) refreshes the summary from
  `onUserSearchIndex`.
- **Teacher dashboard drill-downs:** every list paged (students, active
  this week, quiz / practice averages, sessions left, need attention from
  the summaries; homework done / late / overview from the assignment
  stamps with count totals; classes this week; the week's activity as a
  merged timeline over six bounded sources and its chart from count
  aggregations).
- **Admin dashboard drill-downs:** users and active students paged, role
  counts by aggregation, published packages paged, sign-ups paged in a
  date range with a six-month count chart, vouchers running out paged,
  income by month from count + sum aggregations.
- **Exercise packages:** 25 a page in a date range (all by default);
  level, skill, type of exercise and search are queries on list fields the
  new `onExerciseListIndex` function keeps (`listAt`, `listCategory`,
  `listSkill`, `searchPrefixes`); each page reads only its own assignments;
  the progress dialog reads one exercise's results when opened; CSV of the
  whole range.
- **Question bank:** one row per worksheet from the new `bank_sheets`
  index (function `onQuestionBankIndexed`, logic in
  `functions/list_index.js`), 25 a page; type, question type, level and
  search are queries; a worksheet's questions are read when it is opened
  (the worksheet screen reads only its own questions).
- **Staff History timeline**, **teacher Grades** (to score / recorded),
  **transcript**, **Timetable follow-up** (open requests; sessions needing
  a hand through one OR query in a date range): paged with the date bar.
  Upcoming classes read only from today on.
- **Rebuild list indexes** (Org settings, and a banner on the two lists
  for admins): `rebuildListIndexes` writes the worksheet index and the
  package fields once.
- `bank_sheets` rule: staff read, no client write. 55 composite indexes.

**Why**
- Supervisor 2026-11-25 ("pagination ... so it doesn't bloat the website");
  PLAN §4 Build 9 part 2: the screens that streamed whole collections to
  work out counts.

**For review**
- Functions: 5 new (82 on live). Rules: one new read rule. Indexes: 55.
- **Owner after the deploy:** Org settings → **Rebuild list indexes** once,
  then **Rebuild progress summaries** once (the roster block and the
  assignment stamps). Until then the package list and the bank show only
  what was written after the deploy, and Students rows show dashes.
- Sorting a column orders the rows of the page on screen; the list order
  is the query's (name, newest first).
- Search on the bank and packages is by the beginning of a word of the
  title or code (and of a question's text), not any substring.
- Package counts now include assignments of students switched off (the
  old screen dropped them).
- Tests: `flutter test` 209 pass (2 skipped); `node functions/test_list_index.js`
  new; `test_progress.js` covers the roster and the stamp; analyzer 16 infos.

---

## 2026-11-26 — Claude (BUILD chat): Build 9 Then list, part 1 — more lists paged

**What changed**
- **News (admin):** "Showing now" stays live (few); every post is read 25
  a page in a date range.
- **Test sessions** (staff Tests tab), **staff test results** (code as a
  query filter, all dates by default) and **the student's test results**
  (this year by default): 25 a page in a date range.
- **Declined promotions:** paged, all dates.
- **Student exercise results** (Progress → Exercises): 25 a page in a
  range (this year); attempts and average for the range from server
  aggregations, best score ever from one document.
- **The bell:** reads the newest 30 notices of each kind instead of every
  notice ever sent (the sheet shows 12; the unread badge counts within
  them).
- **Vouchers (admin):** 25 a page (all dates by default, so an active
  voucher bought long ago is not hidden); search is a small bounded query
  (voucher code that starts with the text, or students found through the
  Users search index); names and invoices are read for the page only; the
  payment filter applies to the page (its state comes from the invoice);
  CSV of the range.
- 8 composite indexes (test results 4, test sessions, exercise results by
  score, notifications 2).

**Why**
- Supervisor 2026-11-25 ("every page that has a long list"); the PLAN chat
  asked for the Then list before the demonstration video.

**For review**
- Hosting and indexes only; no function or rules change.
- Tests: `flutter test` 204 pass; analyzer 16 infos. Checked on the
  emulator: Vouchers (names, search finds a student), staff test results,
  News.
- Still to do (part 2): teacher Grades, the transcript, the staff History
  timeline, the teacher's Students tab, exercise packages, the question
  bank, Timetable follow-up, dashboard drill-downs.

---

## 2026-11-26 — Claude (BUILD chat): Build 9 session 2 — Payments, Users, marking queue, History paged

**What changed**
- **Payments (admin):** invoices are read 25 a page, newest first, in a date
  range (default this month); status and price item are query filters (the
  item list comes from the Price list); the count and the total are server
  aggregations (`count`, `sum('amount')`); Discarded is its own query; the
  CSV follows the range and filters; student labels are read for the page
  only (no longer every student).
- **Users (admin):** 25 a page by name; role chips, status and **search are
  queries**. The new trigger `onUserSearchIndex` keeps `nameLower`,
  `searchPrefixes` (beginnings of the Latin name, each word, the Chinese
  name, the e-mail) and `listed` (false for a student waiting for approval
  or rejected) on each account, and `active: true` where it was missing;
  `rebuildUserSearch` (admin) writes them on old accounts: Org settings →
  **Rebuild user search**, or the button in the Users banner that counts the
  accounts not indexed yet. The Approval chip reads only the waiting and
  rejected students and the teachers. Parents' children are read for the
  page; a student's parent comes from `linkedParentName`.
- **Marking queue:** 25 a page with a date range (opens on all dates so an
  old answer is not hidden); a mark reloads the page; the Tests tab badge
  is a count.
- **History (student and parent):** the class visits are read 25 a page
  in a date range (default this month); each voucher reads its classes when
  opened (`termVisits`), instead of every class of the student up front.
- Shared pieces: `PagedListBody` takes a whole-page `body` (tables) and an
  `inline` mode (inside the parent's overview); `DateRangeSel.all()`.
- 10 composite indexes (invoices 2, users 8). Seed: 40 invoices this month
  and 30 open marking items.

**Why**
- Supervisor 2026-11-25 (owner's points 10 and 13), Build 9 Must 3.

**For review**
- New functions `onUserSearchIndex` and `rebuildUserSearch` (77 on live).
  **Rules unchanged**. After the deploy an admin presses **Rebuild user
  search** once; until then the Users list shows only accounts written since
  the deploy and says how many are missing.
- Old invoices without `status` or `createdAt` do not appear in the paged
  list (every invoice written by the app has both).
- Tests: `flutter test` 204 pass; node suites (new `test_user_search.js`);
  analyzer 16 infos. Checked on the emulator: Payments "1–25 of 44" with
  the total, Users search finds a student not on page 1, the marking queue,
  the student History with its range and a voucher's lazy list.

---

## 2026-11-26 — Claude (BUILD chat): Build 9D test codes — a second sitting, the first counts

**What changed**
- A student may sit a test code again, but only through a **new session**
  opened by staff (a new token; the same session never gives a second
  sitting). Sittings are numbered: sitting 1 keeps the ids
  `{codeId}_{uid}` (attempt and result), sitting n uses
  `{codeId}_{uid}_s{n}`; the sitting-1 attempt carries `latestSitting`, so
  resume, submit, events and the review always find the current sitting
  (`currentSitting` in functions/index.js).
- **The first valid sitting counts** (owner 2026-11-26) for the leaderboard,
  the promotion count and a placement recommendation; later sittings are
  kept with their result card as practice (`counts: false` on the result,
  stamped by `onTestResultWritten`; pure rule `countingSittings` in
  functions/promotion.js). An invalid first sitting gives way to the next;
  a first sitting waiting for marking still counts.
- `resetTestAttempt` resets only the latest sitting and steps the pointer
  back; `getTestReview` takes an optional `resultId` (one sitting).
- App: "Sitting 2 · practice" on the student's and staff's result lists
  and the result card; the start screen says a repeat is practice; each
  result's **Open review** opens that sitting. No rank line for a repeat.

**Why**
- Supervisor point 12 ("HSK simulation should be able to be tested multiple
  times"); owner answers 2026-11-26: "Keep in Tests", "First sitting counts".

**For review**
- Functions only (startTest, submitTestPart, reportTestEvent, getTestReview,
  resetTestAttempt, onTestResultWritten, syncPromotion, rebuildLeaderboards)
  and hosting. **Rules unchanged** (attempt and result reads already check
  `studentId`). No new function, no new index.
- Tests: promotion pure tests (first sitting, invalid first, pending first,
  old results); supervised flow test 110 steps with two new LV-02 steps
  (sitting 2 through a new session, board keeps sitting 1, review per
  sitting, reset only the latest); `flutter test` 202 pass.

---

## 2026-11-26 — Claude (BUILD chat): Build 9 session 1 — paged lists, report periods, leaderboard export, exam retakes

**What changed**
- **9A shared paging:** `lib/core/paging/` (`DateRangeSel` and `MonthPeriod`
  in Jakarta days, `PagedController` = cursor pages of 25 with a count
  aggregation, `fetchAll` for exports up to 5,000 rows) and
  `lib/core/widgets/paging_bars.dart` (`DateRangeBar`, `PagerBar`,
  `PagedListBody`, `MonthPeriodBar`). The **audit log** uses them: date range
  (default this month), action filter (`AuditActionGroup`, `whereIn`), CSV of
  the chosen range. Opening it reads 26 documents instead of 200. New index
  `audit_logs (action, createdAt desc)`.
- **9B reports over a period:** one from-month to-month bar on the Reports
  tab (this month, last 3 months, this year). The centre report reads the
  `reports/{yyyyMM}` of every month: one line per month (a missing month says
  "Not built" with its own Rebuild button and is left out of the total), a
  total line, a revenue chart, CSV and PDF with "Period: …".
  `MonthlyReport.merge` (Dart) and `mergeReports` (functions/reports.js) sum
  counts and money and recompute the attendance rate from the summed hadir
  and alpa. `buildReport` also takes `from`/`to` and sums teacher recaps by
  teacher. The twelve report cards and PDFs follow the period and print it.
- **9C leaderboard:** every row shows the finish time (Jakarta, "WIB");
  board rows carry a `rankKey` (`promotion.js` `rankKeyOf`), so the board is
  read 25 rows a page with exact shared ranks across page breaks; staff get
  CSV, PDF and Share PDF; a student gets **Share my result** (a card with their
  own row only) and their own place pinned on every page. New admin callable
  `rebuildLeaderboards` (Org settings → **Rebuild leaderboards**). Until it is
  pressed once, boards with old rows are ranked from one read (nobody drops
  off). The student Tests tab reads its "Rank n of m" with two counts instead
  of the whole board. Privacy policy: the staff export and the share card.
- **9D retakes (packages):** a timed exam package (`exam`, `hsk_simulation`)
  may be sat again: numbered attempts (`attemptNo` on the attempt and on
  `exercise_results`), one open attempt at a time (a reload resumes it), each
  with its own server clock. The start screen lists earlier attempts (date,
  score, marks per part) and offers **Start attempt n**. Pure logic
  `attemptPlan` / `attemptHistory` in `functions/exercise_play.js`.
- Emulator seed: 70 audit entries and a 28-student board on code `H3BOARD`.

**Why**
- The supervisor's review on 2026-11-25 (owner's points 10–13, `docs/PLAN.md`
  §4 Build 9). Session 1 = the four things the supervisor named.

**For review**
- Functions changed (`startExercise`, `finishExercise`, `onTestResultWritten`
  via `boardEntryOf`, `monthlyReport` via `buildReport`, new
  `rebuildLeaderboards`: 75 functions). Index added. **Rules unchanged.**
- HSK Simulation packages are still refused by `startExercise` (owner
  decision 2026-11-16: simulations run as test codes). Retakes therefore reach
  students through exam packages today; see the open question in PLAN §6.
- Owner after the deploy: Org settings → **Rebuild leaderboards** once.
- Tests: `flutter test` 202 pass + 2 skipped; node suites green; analyzer
  16 infos (one fewer).

---

## 2026-11-25 — Claude (BUILD chat): recheck of v0.1.38–v0.1.40, four fixes

**What changed**
- Standard Course reader: a review part with two or more blocks
  (`第1-2题`, then `第3-4题`) was shifted twice (59–60 instead of 57–58,
  with two empty slots in between). Now only a block that starts again
  below the numbers already read is moved on (`question_import_hsk_paper.dart`).
- Fill in the blanks: proofreading, the answer-key box and the player now
  count blanks the same way (`ExerciseType.blankMark`: `____` and empty
  brackets). The answer-key box refuses a line with the wrong number of
  answers (listed as not matched) instead of saving it.
- Answer-key box: a fill-in-the-blanks line keeps digits (`56 两点 | 3点`);
  before, `3点` was cut off and read as a key for question 3
  (`AnswerKeyParser._blanksLine`).
- Result review: only fill-in-the-blanks answers are joined with " / ";
  an essay keeps its line breaks.

**Why**
- Owner 2026-11-25: "recheck everything". An independent review of the
  three releases found these; no answer-key leak, crash or HSK-path change
  was found (the HSK practice paper reads the same with the old and new
  OCR script).

**For review**
- Hosting only. Tests: 186 pass; node tests, rules tests (86 + 1 skipped)
  and the live checks green.

---

## 2026-11-25 — Claude (BUILD chat): Standard Course review gets its answers (fill in the blanks)

**What changed**
- New question type **Fill in the blanks** (`fill_blanks`,
  `ExerciseType.fillBlanks`): a sentence with several `____` blanks and
  one answer per blank (`question.options`, in order; `a/b` = either is
  right).
- Scan paper: the Standard Course review part (根据课文内容填空 / 四、复习)
  is now this type instead of an open answer (`HskForm.fillBlanks`). The
  proofreading screen has an **Answers, one line per blank** field; the
  question counts as answered when every blank has its answer. Make-words
  (组词) stays an open answer a teacher marks.
- The worksheet's **Answer key** box shows and takes them as
  `56 早就 | 找好 | …`; the bank editor edits them (answers one per line,
  the sentence must have its blanks).
- Student: one numbered box per blank (①②③ in the sentence and on the
  boxes). The server (`checkAnswer`) matches each blank like a typed
  hanzi answer and gives the share right (2 of 3 = 67%); the answers are
  never sent before submitting. The review says "67% of the blanks right"
  instead of "Half marks … teacher" (that line stays for real half marks).

**Why**
- Owner 2026-11-25: "for review part i have the correct answer, just make
  it so i can put the answer to it".

**For review**
- Functions (all redeployed: `stripQuestion` / `checkAnswer` are shared by
  the package and test callables) and hosting.
- Emulator: a three-blank question as student1 (2 right → 67%, review line
  correct) and student2 (3 right → 100%, Submit button).

---

## 2026-11-25 — Claude (BUILD chat): Scan paper reads HSK Standard Course lessons

**What changed**
- **Scan paper** recognises a Standard Course lesson (标准教程 / Standard
  Course on a page). Level from `标准教程 3`, code from the file name
  (`Bab 1.pdf` → `SC3-01`), title `Standard Course 3 · <lesson title>`.
  Saved as one **Standard Course** worksheet (`hsk_standard_course`) with
  its parts (听力 / 阅读 / 书写 / 复习), not the HSK format.
- Each block takes its form from its instruction line (判断对错 true/false,
  选择合适的问答 matching, 词语填空 word bank, 连词成句 word order, 看拼音
  pinyin → character, 辨认汉字 two blanks → a choice of the two orders
  `跟 … 很` / `很 … 跟`, 组词 and 根据课文 → **open answer**).
- **Open answers** (make words, fill in from the text) are saved as free
  writing (`essay`), so a teacher marks them (10 points, marking queue).
- The review part numbers from 1 again; its questions follow on (55, 56).
  Two questions printed side by side (51 | 53) are both read.
- **Lesson text**: the textbook pages before the workbook (dialogues with
  headings, new words with pinyin and meaning) become one text,
  `StandardCourseText` (`question_import_standard_course.dart`). The admin
  corrects it on the proofreading screen (folded card at the top), and on
  the worksheet screen (**Lesson text** card, `setQuestionBankContext`).
  Stored as `context` on every question of the sheet.
- Students: a **Lesson text** button above the question opens the text in
  a sheet while they answer. `stripQuestion` sends `context`;
  `shareContext` sends it once per run of questions (`contextSame: true`
  after), the client carries it forward (`PlayQuestion.listFromServer`).
- Paper OCR (`web/paper_ocr_paddle.js`): blank lines `____` are read as
  `＿＿` (also the rule just under a line box); a wide gap between two
  columns becomes a tab; the side tab printed down the right edge is
  dropped. The HSK practice paper still reads 79 of 80; tabs are spaces on
  the HSK path.

**Why**
- Owner 2026-11-25: "a special scanner same like HSK simulation" for
  Standard Course (reading, listening and text for context). Owner
  answers: textbook pages = context text; recording 01 = workbook
  listening; open answers marked by a teacher; one worksheet per Bab;
  answers marked while proofreading; 46–50 = pick the order; same Scan
  paper button.

**For review**
- Functions: `startExercise`, `startTest`, `submitTestPart`,
  `startPlacement`, `submitPlacementPart`, `getTestReview` (the new
  `context` field and `shareContext`). Hosting.
- Emulator: the owner's Bab 1 (10 pages) read in about 60 s: 56 questions
  (listening 20, reading 15, writing 21), pictures A–F cut, saved as
  `SC3-01`; as student1 the package shows **Lesson text** and the server
  sent the text once. A few OCR slips stay in the lesson text and in
  46–54 (blanks not seen); the proofreading screen flags those.
- The supervised test player (test codes) does not show the lesson text
  yet; practice packages do.
- No book text is committed: the test uses a made-up lesson; the PDF
  stays in git-ignored `local_papers/`.

---

## 2026-11-24 — Claude (BUILD chat): Scan paper reads the centre's worksheets too

**What changed**
- **Scan paper** (the big button in the question bank) used to stop with
  "No questions were found in this file." when the PDF was not an HSK
  paper (no `第 a-b 题` blocks). It now says "This is not an HSK paper:
  reading it as a worksheet." and passes the same file to the worksheet
  reader (the one behind **Scan without AI**), which knows the centre's
  forms (`docs/WORKSHEET_FORMS.md`): fill in with a word bank, true/false,
  word order, reading, type the hanzi, picture sentence, matching.
  The usual review and "Check before adding" screens follow, with answers
  filled from the bundled key when the sheet is one of the samples.
- `reviewWorksheetFile` (worksheet_scan_flow.dart) and
  `addReviewedWorksheetToBank` (question_bank_bulk_import.dart) were split
  out of the old functions so both buttons share them.

**Why**
- Owner 2026-11-24: every file in CONTOH LATIHAN SOAL gave "No questions
  were found" on Scan paper.

**For review**
- Hosting only. Emulator: 210001-RDG (10 questions, 10 answers from the
  key, added to the bank) and 210002-RDG (10 true/false, 10 answers).
- A scanned worksheet with no text layer (510001-CRT) is read twice: once
  by the HSK reader, then by the worksheet reader's OCR.

---

## 2026-11-24 — Claude (BUILD chat): recordings saved as .mpeg are accepted

**What changed**
- The recording picker (worksheet listening recording, question audio,
  listening-script writer) accepts `.mpeg`, `.mpga`, `.aac`, `.oga`,
  `.opus` and `.webm` besides `.mp3`, `.wav`, `.m4a`, `.ogg`
  (`QuestionBankMediaService.audioExtensions`); `.mpeg` / `.mpga` are
  stored as `audio/mpeg`.

**Why**
- Owner 2026-11-24: the H326202Z recording was downloaded as
  `H326202Z.mp3.mpeg` (an MP3, 42 MB) and the listening part refused it.

**For review**
- Hosting only. Emulator: the owner's 42 MB file uploaded to an HSK sheet
  and played (35 min long, playing, no error). The 60 MB limit is unchanged.

---

## 2026-11-24 — Claude (BUILD chat): Standard Course name, Exam hidden, recording required, remove test codes

**What changed**
- **Type of exercise**: Exam is no longer offered in any picker or filter
  (`ExerciseCategory.choices`); a worksheet that is already Exam keeps it.
  "HSK Standard Course" is now called **Standard Course** (stored value
  unchanged: `hsk_standard_course`).
- **Question type** column (and CSV, sort, phone cards): an HSK Simulation
  sheet shows **HSK**, a Standard Course sheet shows **Standard Course**
  (`QuestionBankSheet.typeLabel` / `typeLocalized`).
- **Listening recording required** for HSK and Standard Course worksheets
  (`missingRecording`): a red headset icon in the bank list, a red note on
  the worksheet's recording card, and **Create test code** / **Assign this
  worksheet** / saving a new test code are refused until it is uploaded.
- **Test codes: Remove** button. A code nobody used (no `test_sessions`,
  `test_results` or `placement_results` with its `codeId`) is deleted; a
  used one is switched off and hidden (`removed: true`) so its results
  stay. `watchCodes` leaves removed codes out.

**Why**
- Owner 2026-11-24 (seventh round): remove Exam, call it Standard Course,
  question type HSK, HSK / Standard Course must have listening, no remove
  button on test codes.

**For review**
- Rules: `test_codes` delete is now `isAdmin()` (was `false`); the app
  decides between delete and hide. A removed code's name stays taken.
- Rules test updated (PLAN chat review): admins may delete a code, teachers
  may not (86 pass, 1 skipped).
- Packages built in the Exercises tab do not check the recording yet (only
  the worksheet screen and test codes do).

---

## 2026-11-24 — Claude (BUILD chat): answer key box opens with the worksheet's answers

**What changed**
- The worksheet's **Answer key** box opens filled with the answers the
  worksheet already has (`SheetAnswerKeyPlan.keyText`): choice letters
  five per line, true/false as √ / ×, then one line per word-order
  sentence and pinyin character. Free writing has no key and is left out.
  Applying the text unchanged changes nothing (unit tested).

**Why**
- Owner 2026-11-24: "answer key need to be generated when the test already
  have the answer".

**For review**
- Hosting only. A question that was never given an answer shows its stored
  index (A), the same as students would be marked against.

---

## 2026-11-24 — Claude (BUILD chat): word-order and character answers, HSK Standard Course, recording preview

**What changed**
- **Scan paper, word order**: under the words, **Right order**: tap the
  words in the order of the right sentence; that order becomes the answer
  (`HskSlot.segments`, `orderSet` saved with drafts); the chip beside the
  question shows the sentence. Editing the words clears the order.
- **Scan paper, pinyin → character**: an **Answer (the character)** field
  under the tone buttons (`HskSlot.accepted`; several answers separated
  with `/`); the chip shows it.
- Drafts count answered word-order and character questions too.
- **New Type of exercise: HSK Standard Course** (`hsk_standard_course`),
  for the Standard Course books and workbooks. It plays like a practice
  exercise (any number of tries, not blocked like HSK Simulation).
- **Worksheet recording**: a **Play** button on the worksheet's recording
  card, so the admin hears the uploaded file before students do.

**Why**
- Owner 2026-11-24 (sixth round): "word order add answer too, also add for
  character for pinyin … a new type called HSK Standard Course … make sure
  the audio work".

**For review**
- No rules or functions change (hosting only). Checked on the emulator: a
  69-second WAV uploaded to a worksheet plays from the Storage emulator
  (Play, position moving, no error). The word-order and character fields
  are covered by unit tests (kept and saved in drafts); the scan screen
  itself was not walked this round (the browser pane cropped it).

---

## 2026-11-24 — Claude (BUILD chat): scan drafts and answers, shuffled choices, level checklists

**What changed**
- **Dashboard clock** ticks (its timer was a lazy `late final` and never
  started; same for the next-class countdown).
- **Scan paper**:
  - the proofreading screen opens over the whole window (`rootNavigator`)
    so the Save buttons are never off the screen (the AI-scan review too);
  - X always asks: Keep editing / Discard / **Save draft**; a **Save draft**
    button in the bar; drafts are `paper_drafts/{id}` (questions, answers,
    boxes, corrections) with the PDF in Storage
    `paper_drafts/{uid}/{id}.pdf` (admin only); **Unfinished scans (n)** in
    the question bank opens one again (the pages are drawn from the PDF, no
    reading) or deletes it; saving the worksheet deletes the draft;
  - each question shows **Answer: B** / **No answer yet**; own choices are
    rows with a tick on the right one; a matching or word-bank block shows
    its A, B, C… list once like the paper, and each question picks its
    letter; picture questions pick a letter; true/false picks ✓ or ✗;
    the answer is saved with the question (`HskSlot.correctIndex`);
  - a failed save shows the whole error (to copy) and offers Save draft.
- **Shuffled choices**: students see text multiple-choice answers in a
  random order (stable per question; the answer sent is the original
  index); lettered lists and picture choices keep their letters.
- **Level checklists** (replaces the test-code count for a level that has
  one): Promotion → **Level checklists**, per level a list of exercises
  (optional minimum score) and test codes (`level_paths/{levelKey}`,
  admin writes, staff read). `syncPromotion` uses `promo.pathProgress`;
  `promotion_progress` carries `mode: path`, `done`, `total`, `items`; a
  finished checklist writes the waiting recommendation. New triggers
  `onExerciseResultForPath` and `onLevelPathWritten`. The student's Tests
  tab shows the progress bar and the ticked list.
- Waiting list: a second trigger run that finds the student already booked
  no longer tells them "could not book" (PLAN chat review).

**Why**
- Owner 2026-11-24 (fifth round); answers: shuffle the choice order; the
  checklist replaces the codes; exercises and test codes on it; the save
  error showed an error message.

**For review**
- Rules: `level_paths`, `paper_drafts` (Firestore), `paper_drafts` (Storage).
  Functions 72 → 74.
- The owner's save error did not happen with the practice paper on the
  emulator (saved 80 questions); the error dialog now shows the message.

---

## 2026-11-24 — Claude (BUILD chat): teacher and parent profiles, waiting list, discard pop-up everywhere

**What changed**
- **Profiles for everyone** (`lib/features/admin/user_profile_pages.dart`):
  every row in Users opens `/admin/users/:id` (`UserProfileRoute` picks the
  page by role). A teacher (or admin): photo, contact, levels taught,
  hours taught this month and last month, and tabs Weekly classes (own and
  as helper), Classes (coming and recent, each opens the class page) and
  Students. A parent: photo, contact, tabs Children (each opens the student
  page) and Payments (the children's invoices, discarded ones left out).
- **"Discard your changes?"** also on create user, the one-off class form,
  the voucher form and the price item dialog (the start is taken when the
  form has loaded).
- **Waiting list** for a full class: `joinWaitlist` / `leaveWaitlist`
  (the student or a linked parent; refused when a seat is free, after the
  start, or when a booking would be refused for another reason; pure rule
  `waitlistRefusal` in `scheduling.js`), `waitlist/{sessionId}_{studentId}`
  (functions write; the student, a linked parent and staff read). The
  trigger `onSessionSeatsChanged` books the first one waiting when a seat
  opens before the start (cancellation, removal, more seats) and tells
  them; someone who can no longer be booked leaves the list and is told.
  The booking list shows **Join waiting list** on a full class and "On the
  waiting list" with **Leave list**.

**Why**
- Owner 2026-11-24: "yes, build them" (the three recommendations).

**For review**
- Rules: `waitlist` read-only (test "waiting list (2026-11-24)").
  Functions 69 → 72 (`joinWaitlist`, `leaveWaitlist`,
  `onSessionSeatsChanged`).

---

## 2026-11-24 — Claude (BUILD chat): owner requests, fourth round (class page, student profile, discarded invoices, unsaved-changes guard)

**What changed**
- **Paper reader**: the page preview draws the picture boxes the admin
  drew (it kept showing the reader's first guess, so a new box E never
  appeared; saving already used the drawn boxes). Wide screens get a
  column of page thumbnails beside the picture, plus previous / next.
- **Unsaved changes** (`lib/core/widgets/discard_guard.dart`): Cancel, the
  back arrow and a tap outside ask "Discard your changes?" when something
  changed, in the proofreading screen, the picture boxes, the transcript,
  the bank question editor, the exercise form, the user edit page, the
  schedule form, the timetable rules and the announcement dialog. The
  shell's back arrow uses `Navigator.maybePop`.
- **Exercises**: a **Mixed** skill section (exercises only; a single bank
  question keeps one skill).
- **Invoices**: **Discard…** with a required reason (`discardInvoice`,
  admin; not for paid invoices) instead of deleting; a **Discarded
  invoices** list with the reason, who and when, and **Restore**.
  Discarded invoices are hidden from students, parents and teachers. A
  discarded online invoice that is paid anyway is credited and the admins
  are told (`payments.creditDecision`).
- **News**: "shown until" is optional (no end date = `9999-12-31`, shown
  until deleted). Deciding a holiday posts one announcement for that day:
  closed → "No classes", opened → "Classes run" (kind `opened`); the latest
  decision replaces the earlier notice.
- **Dashboard**: a live clock next to the date, a countdown to the next
  class in the Today card, and **Latest news** (last five) beside the
  voucher alerts. Fixed the number cards spilling over the next row.
- **Classes**: the calendar cards are compact and open a **class page**
  (`/admin/session/:id`, `/teacher/session/:id`, `class_detail_page.dart`):
  date, room, teachers, level, seats, kind, holiday, then close, substitute,
  cancel, edit, **Add a student** (was "Add") and the students. A class past
  its end that nobody closed shows **Ended** instead of Ongoing.
- **Student page** (Users → a student): a compact profile card (photo the
  admin can change, names, level, contact, member since, report buttons)
  and four tabs: Overview (vouchers, payments), Classes (booked classes
  ahead, attendance), **History** (classes, practice, tests, level changes
  and payments in one list, `student_activity.dart`), Learning
  (evaluations, practice, lessons).

**Why**
- Owner requests 2026-11-24 (fourth round).

**For review**
- Functions 68 → 69 (`discardInvoice`); `setDayClosed` now also announces
  an opened holiday. No rules change.
- `TeacherSessionDetailScreen` is no longer routed (replaced by the class
  page); the file stays until the next clean-up.

---

## 2026-11-24 — Claude (BUILD chat): web-only deploys keep the live APK

**What changed**
- `scripts/deploy_web.sh --web-only` downloads the APK that is live
  (`/downloads/easy-study.apk`, checked by its content type) and deploys it
  again with the web build, so the download link and its button stay.
  Without an APK on live it deploys as before.

**Why**
- Hosting deploys are full snapshots: the PC's web-only deploys removed the
  APK twice (2026-11-23 and 2026-11-24) until the Mac redeployed it.

**For review**
- Script only; no app, rules or functions change.

---

## 2026-11-24 — Claude (BUILD chat): ready for the App Store (Q9 option B)

**What changed**
- **App icon**: the pencil mascot on the brand's soft yellow for iOS and
  Android (was Flutter's default logo), made by `tool/make_app_icons.ps1`.
- **iOS project**: name *Easy Study*, iPhone only, iOS 15 or newer
  (`ios/Podfile`, the Pods includes in `ios/Flutter/*.xcconfig`), photo and
  camera reasons, no special encryption, `scripts/build_ios.sh` for the
  App Store archive on the Mac. The iOS Firebase app was already
  registered (`GoogleService-Info.plist`).
- **Delete my account** (Apple guideline 5.1.1(v)): students and parents on
  the profile tab, a waiting student on the waiting screen. The password is
  asked again; the new `deleteMyAccount` refuses a sign-in older than 10
  minutes and staff accounts. It shares `deleteAccountCore` with the admin's
  `deleteUserAccount`, which now also clears the parent link on both sides.
- **Privacy policy** at `/privacy` (public, English and Indonesian, always
  light; linked from the landing page footer).
- `docs/IOS_SPEC.md` rewritten as the owner's step list to TestFlight and
  the App Store.

**Why**
- Owner 2026-11-24: "B: App Store app".

**For review**
- Functions 67 → 68 (`deleteMyAccount`). No rules change.
- The Android APK built on the Mac earlier today still has the old icon;
  rebuild it from this commit.

---

## 2026-11-24 — Claude (BUILD chat): listening scripts written from the recording (Q7)

**What changed**
- The worksheet's **Transcript** dialog has **Write from the recording**
  (or **Write from an audio file** when the worksheet has no recording):
  Whisper small runs in the admin's browser through transformers.js 4.3.2
  and onnxruntime-web (`web/transcribe_whisper.js`,
  `lib/services/listening/`). The recording is cut at quiet moments into
  pieces of at most 29 seconds; traditional characters become simplified
  (opencc-js); Chinese punctuation; one line per question when the
  recording names them (第一题 …). The admin reads it through and saves.
- `scripts/fetch_whisper.mjs` fetches the files into `web/asr/` (about
  270 MB, pinned by SHA-256, git-ignored); `deploy_web.sh` and
  `run_emulator_web.sh` run it. The browser downloads them once and keeps
  them in its cache. Nothing is sent to an outside service.

**Why**
- Owner 2026-11-24, Q7: "listening scripts — generate it".

**For review**
- Measured on a 69-second HSK-style dialogue read by the Windows Mandarin
  voice: 32 seconds on the PC, one character wrong (打巴折 for 打八折).
  Real recordings with two voices and background sound may do worse; the
  note under the buttons says to check names and numbers.
- Hosting grows by about 270 MB (the model files).

---

## 2026-11-24 — Claude (BUILD chat): owner requests, third round (News, calmer dashboard, promote a student)

**What changed**
- **News** is its own admin page (sidebar, before Account;
  `lib/features/announcements/admin_news_tab.dart`): post, edit and delete
  announcements for everyone, students and parents, or teachers, with an end
  date; ended ones fold away. A new post may also ring the bell
  (`notify: true` → the new `onAnnouncementCreated` trigger writes one
  role-wide notice per role, ids `ann_{id}_{role}`; kind `announcement`
  opens the home tab). Timetable → **Holidays** keeps only the holidays.
- **Admin dashboard** is calmer: a date and greeting, one **Today** card
  (classes today plus the duty rows, quiet when nothing is open), four key
  numbers, the new-students chart beside the voucher alerts, and the
  payments and centre figures folded under **More figures**. The quick
  actions card is gone (the top bar has the same buttons).
- **Cancelled classes leave the calendar** (Classes tab day list and dots).
- **Promote a student (Q12):** `promoteStudent` (admin; a higher level and a
  reason are required; history kind `manual`; the student and a linked
  parent are told; a waiting or declined recommendation is closed as
  `superseded`). The Promotion screen has **Promote a student** and a
  folded list of declined recommendations with **Promote anyway**. Pure
  check `manualPromotion` in `functions/promotion.js`.
- `docs/IOS_SPEC.md`: what iOS means (Q9), the installed web app today and
  what an App Store app would need.

**Why**
- Owner requests 2026-11-24 and the answers to Q6–Q9 and Q12.

**For review**
- Functions 65 → 67 (`promoteStudent`, `onAnnouncementCreated`); no rules
  change (announcements already allowed extra keys).

---

## 2026-11-23 — Claude (BUILD chat): owner requests, second round (holidays, announcements, helper teachers)

**What changed**
- **Timetable rules** is a full dialog (`timetable_rules_dialog.dart`):
  break between classes, minimum students per class and when it is
  checked, the teaching-load warning, and one **teacher readiness** switch.
- **Teacher readiness switch** (`settings/scheduling.teacherReadiness`,
  default off, owner: "teachers are assumed ready all the time"): off hides
  the Teacher recap and Availability tabs, the confirm button and the
  dashboard's unconfirmed and late cards; new schedules are saved
  `confirmed`; no availability check; no late check-in flags or teacher
  check-in button. On brings back the thesis features (the flow test runs
  JD-01, VC and the recap with it on).
- **Helper teachers:** a schedule has `coTeacherIds` (up to 3) next to the
  main teacher; each helper is checked for clashes; generated sessions carry
  them; helpers see the class in their schedule
  (`watchMyTeachingSessions`), may close it; rules let a helper read it.
- **Minimum students:** `minStudentsDecision` (teaching_day.js) — the
  5-minute job cancels a timetable class with fewer booked students than
  `minStudents` once, `minStudentsHours` before its start (reason
  `too_few`), tells the students, the teachers and the admin. Off (0) until
  the admin saves a number.
- **Holidays:** `functions/holidays_id.js` holds December 2026 and the 2027
  SKB 3 Menteri list (18 national, 8 joint leave, copied from setneg.go.id);
  `importHolidays` writes `holidays/{date}`; the admin decides per day
  (Timetable → **Holidays & news**, or the calendar). `setDayClosed` closes a
  day (classes cancelled, bookings back, announcement and notices) or opens
  it again (timetable classes come back); generation creates sessions of a
  closed day as cancelled and names the holiday.
- **Announcements:** `announcements/{id}` (admin writes, everyone reads);
  banner on the student home, the parent's first tab and the teacher
  dashboard; the calendar shows holidays in red with the decision.
- **Attendance board:** the close dialog has a tick per student ("signed the
  board"), a field for names on the board that are not in the app, and a
  live list of differences; `closeSession` stores `onBoard`,
  `boardExtras`, `boardMismatches`.
- The class-day picker left the buy sheet again (owner: students book any
  class until the deadline).

**Why**
- Owner requests 2026-11-23 (second round, with answers: helper teachers;
  hide, keep for the thesis; close 3 hours before; compare screen).

**For review**
- Rules change (holidays, announcements, helper read) and functions 63 → 65
  (`importHolidays`, `setDayClosed`).
- Owner on live: Timetable rules → type 3 in minimum students when bookings
  start; Holidays & news → decide the coming holidays.
- Follow-up (PLAN review): both trial seeds now switch teacher readiness on
  (`seed_trial.py emulator` and `seed_trial_live.mjs`, merged), and
  `docs/TRIAL_KIT.md` says to check it on the trial morning.

---

## 2026-11-23 — Claude (BUILD chat): owner requests and the After-Build-8 follow-ups

**What changed**
- **Timetable:** no gap between two classes by default (`minGapMinutes` 0;
  the owner's 15:00–16:30 and 16:31–18:00 classes no longer clash). A clash
  that only comes from a gap the admin set says "(N minutes are needed
  between classes)". **Timetable rules** (Timetable header) edits the gap
  and the weekly-hours warning in `settings/scheduling`. The schedule form
  clears an old result as soon as a field changes and has a **Recheck**
  button; the suggested free times now also avoid one-off sessions.
  **Delete** on an existing schedule calls the new `deleteSchedule`
  (admin): its coming sessions are cancelled (bookings and voucher sessions
  go back), vouchers lose that class day, past sessions stay.
- **Sessions start by themselves:** a `scheduled` session past its start
  reads `ongoing` in the app and in `closeSession`; `checkTeacherCheckIn`
  (now every 5 minutes) writes `ongoing` + `autoStartedAt`. The teacher's
  button is now **Absen guru / Teacher check-in** (arrival only); late
  check-in still flags after 15 minutes without it.
- **Late students join:** booking stays open until the class ends
  (`bookingRefusal`), the attendance gets `lateJoin: true`; the student
  list shows "Going on now" and **Join now**, hides classes that ended.
- **Quick sign-in:** a visible delete button on each saved account (long
  press still works).
- **Change password** card on every profile tab (admin, teacher, student,
  parent): current password checked with `reauthenticateWithCredential`,
  then `updatePassword`; a remembered quick sign-in password is replaced.
- **Follow-ups (PLAN §4 "After Build 8" C):** a class-day picker in the
  buy sheet (`createInvoice` checks the schedule, the paid term gets
  `classDay`); `onClassTermWritten` books a voucher into the coming
  sessions of a class day it just got (bought or set by the admin); the
  teacher's **Print day sheet** (`lib/core/reports/day_sheet_pdf.dart`);
  visitor wrong tokens counted per browser tab (8) before the address (40);
  `decideRegistration` writes `settings/promotion.minCodes`; the daily
  `cleanPlacementResults` clears visitor names and WhatsApp numbers on
  unclaimed placement results after 180 days (`settings/placement.retentionDays`),
  with `runPlacementCleanup` (admin) for the flow test.

**Why**
- Owner requests in the BUILD chat 2026-11-23 (screenshot of the clash,
  quick sign-in, admin password, auto start, late join, delete schedule)
  and "go build the rest of it".

**For review**
- Functions 60 → 63 (`deleteSchedule`, `cleanPlacementResults`,
  `runPlacementCleanup`); no rules change. Seed: `minGapMinutes` 0.
- On live, open Timetable → **Timetable rules** once: if it shows 15
  (an old `settings/scheduling` doc), set 0.

---

## 2026-11-23 — Claude (BUILD chat): untrack Python bytecode

**What changed**
- `scripts/__pycache__/seed_emulator.cpython-313.pyc` (committed by mistake
  in Build 8, 2b1d798) is removed from git; `.gitignore` now ignores
  `__pycache__/` and `*.pyc`.

**Why**
- Hygiene item from the PLAN chat's Build 8 review; the owner said yes.

**For review**
- Nothing to deploy; the local file stays on disk.

## 2026-11-21 — Claude (BUILD chat): Build 8 — dashboard, trial kit, screenshot pass

**What changed**
- **Admin dashboard:** six duty cards at the top (pending registrations,
  unconfirmed schedules, late check-ins today and this week, unclosed
  sessions, students needing attention, today's sessions), each opening its
  list (`/admin/users/approval`, Timetable → Follow-up, `/admin/attention`,
  Classes). Counts in `DutyCounts.compute` (unit-tested).
- **Monthly report:** `monthlyReport` (1st, 01:00 Jakarta, the month before)
  and `rebuildMonthlyReport` (admin) write `reports/{yyyyMM}`: new students,
  revenue, active students, levels, attendance rate, teaching hours per
  teacher (pure logic `functions/reports.js`). Laporan → **Laporan
  bulanan** with a month picker, Rebuild, CSV and PDF. Rule: admins read,
  nobody writes.
- **Automatic checks on GitHub:** `.github/workflows/checks.yml` (Flutter
  analyze and test, every `functions/test_*.js` and the tool tests, the rules
  tests on the emulators); no secrets; a badge in `README.md`. The PDF probe
  test skips where PDFium is missing (the Linux runner).
- **Trial kit:** `scripts/seed_trial.py` (emulator: everything; `live`:
  accounts and structures only through `scripts/seed_trial_live.mjs`,
  passwords and names from git-ignored `scripts/trial/*.local.*`; `verify`);
  `scripts/import_questions.mjs` (CSV/JSON to the bank with audio, dry run);
  `docs/TRIAL_KIT.md` with the 731-question checklist
  (`docs/trial/question_checklist.csv`); task sheets per role, the SUS form,
  a student guide and the trial-day checklist in `docs/trial/`;
  `tool/sus_score.mjs`; black-box tables from the acceptance walks
  (`tool/trial_kit/build_kit.mjs`).
- **Screenshot pass:** `tool/screenshots/run.mjs` saves 13 of the 15
  proposal screens to `docs/screenshots/proposal/` with a contact sheet; the
  other two get written steps. The emulator bundle signs in with `?as=` and
  opens a tab with `?tab=` (emulator builds only).
- A forgotten one-attempt exam now gets a zero result when the hourly job
  closes it (Build 7 follow-up).

**Why**
- Build 8 of `docs/PLAN.md` §4 (backlog §10 and §13; §7's trial facts).

**For review**
- Deploy rules and functions (2 new), then hosting. The owner approves the
  workflow (it already ran on a trial branch), runs the live trial seed when
  the respondents are known, and fills the question bank from the checklist.

---

## 2026-11-21 — Claude (BUILD chat): Build 7 — the teaching day

**What changed**
- **Close in one transaction (VC-01, VC-02, VC-03):** `closeSession`
  (teacher of the session or admin) marks every booked student and walk-in
  hadir / izin / alpa, moves the voucher counters (hadir and alpa: booked
  −1, used +1, remaining −1; izin: booked −1 only), writes one ledger doc
  `voucher_history/{sessionId}_{studentId}` per student, sets the session
  `done` and adds the session to `teacher_recaps/{teacherId}_{yyyyMM}`, all
  in one transaction. A second call changes nothing. The conclude dialog
  now calls it; the in-app deduction is gone. Walk-ins without a booking
  are charged from their oldest usable voucher, as before.
- **Check-in:** `checkInSession` with the server time, from 30 minutes
  before the start to the end; more than 15 minutes late is stored
  (`lateMinutes`, `lateCheckIn`). A teacher's own one-off session can still
  be closed without a check-in.
- **Substitute and cancel:** `substituteCandidates` (free at that time, the
  level, no clash; Build 6's check) and `assignSubstitute` (transaction;
  both teachers and the booked students told); `cancelSession` (admin, or
  the teacher for their own one-off) returns every booking and tells the
  students; switching a schedule off cancels its future sessions.
- **Confirm and change requests:** `confirmSchedule`,
  `requestScheduleChange` (`schedule_change_requests`, admins told),
  `resolveScheduleChange` (done or declined with a note, teacher told).
- **Jobs:** `sessionReminders` (hourly: one reminder an hour before, to the
  teacher and the booked students; also closes forgotten one-attempt exams,
  the Build 2A leftover) and `checkTeacherCheckIn` (every 15 minutes: late
  check-in flagged once with one admin notice; unclosed 2 hours after the
  end). `runTeachingDayPass` (admin) runs the same pass by hand.
- **Recap and reconciliation (VC-05):** `teacherRecap` (scheduled, held,
  cancelled, late check-ins, hours per teacher and month) and
  `reconcileVouchers` (each voucher's used sessions against the ledger,
  booked sessions against the open bookings; usage from before the ledger
  is remembered in `ledgerBaseUsed`). `tool/reconcile_vouchers.mjs` runs it
  from the command line.
- **Screens:** teacher **Schedule** (`/teacher/schedule`, from the Classes
  tab): Today (status chips, booked students, Mulai sesi, Tutup sesi),
  Week (confirm, ask for a change, my requests, next 7 days), Availability.
  The Classes calendar card shows the status chips and the same buttons
  (admins also Substitute and Cancel); the admin Classes calendar now lists
  every session, the timetable's too. Admin Timetable gains **Follow-up**
  (change requests, unconfirmed schedules, late / unclosed / no-teacher
  sessions) and **Teacher recap** (month, table, CSV). Org settings gains
  **Voucher check**.
- **Rules:** the session's life fields (`status`, check-in, flags,
  `isConcluded`, `teacherId`, `bookedCount`) are written only by
  functions; a generated or concluded session cannot be deleted; staff
  change only `notes` on attendance and cannot delete a booking;
  `schedule_change_requests` and `teacher_recaps` are read by the teacher
  concerned and admins, written by functions.

**Why**
- Build 7 of `docs/PLAN.md` §4 (spec §5; owner decision 9; the examiners'
  condition "voucher deduction in one transaction, idempotent").

**For review**
- Deploy rules and functions (11 new callables, 2 new jobs: 58 in all), then hosting.
  The teachers confirm their schedules; the first real session is closed
  through the app and the recap checked. Press **Voucher check** once.

---

## 2026-11-21 — Claude (BUILD chat): Build 6 — weekly timetable and booking

**What changed**
- **Schedules** (`schedules/{id}`, written only by `saveSchedule`, admin)
  with the conflict check in `functions/scheduling.js`: teacher and room
  clashes (with the 15-minute gap, the clashing class named), availability,
  the teacher's levels, the weekly-hours warning, five free-slot
  suggestions. `checkScheduleConflict` answers the form as it is typed;
  `saveSchedule` runs the check in a transaction that bumps
  `schedule_locks` (JD-02). `settings/scheduling` holds the gap, the hours
  warning, the capacity, the cutoff.
- **Generation:** `generateSessions` (Sundays 20:00 Jakarta and after every
  save) creates `class_sessions/{scheduleId_yyyyMMdd}` for 14 days
  (`generated: true`, `status: scheduled`, or `needs_teacher` on a day
  off); a second run creates nothing; edits follow sessions with no
  bookings and flag the others; a voucher's `classDay` books its student.
- **Booking:** `bookSession` / `cancelBooking` (student, or a linked parent
  for the child) reserve a voucher session (`sessionsBooked`) and a seat
  (`bookedCount`) in one transaction, with reason codes (full,
  no_sessions, expired, overlap, too_late, needs_teacher, level).
  Students can no longer create or delete `attendance` themselves.
- **Screens:** admin **Timetable** (Classes tab button): week grid by room,
  list, availability overview with days off, New schedule form with the
  live reasons, warnings and suggested times; student home **Sesi Kelas**
  (next 14 days, my level filter, seats left, Daftar / Batalkan, reasons
  in words); the parent's second tab books for the child; teacher profile
  availability and days off; the voucher form's class day.
- Rules: schedules read by approved users, no client write; locks closed;
  days off by the teacher or the admin; generated sessions readable by
  students and parents, never written by clients. Indexes for sessions by
  schedule, room and `generated`.

**Why**
- Build 6 of `docs/PLAN.md` §4 (spec §4; §5 Q5, Q19).

**For review**
- Deploy rules, indexes and functions (5 new), then hosting. The owner
  enters the real timetable, availability and class days.

---

## 2026-11-20 — Claude (BUILD chat): Build 5 — voucher packages and self-purchase

**What changed**
- **Price list** rows gain `nameChinese` (报名费, 8次课程, 16次课程, HSK教材费),
  `validDays` (60 for the packages) and `active` (sold in the app); the
  admin Price list edits them; `termValidDays` stays the fallback.
- **Buy in the app:** the student and the linked parent Payments tabs show
  the vouchers (Chinese name, sessions left, booked, deadline with days
  left, status) with their history and **Buy voucher**: the active session
  packages, the flyer's four terms with one tick, **Pay** → `createInvoice`
  → Midtrans Snap in a new tab. A second Buy while one purchase is open
  reuses its payment link.
- **`createInvoice`** is open to a student (own uid) and a parent (a child
  in `studentIds`); self-purchases need `acceptedTerms` and carry
  `termsVersion`, `createdByRole`, `selfPurchase`, `nameChinese`,
  `validDays`; pending students are refused (`requireCaller`). Staff
  invoices are unchanged.
- **Paid → term:** the term gets the item's validity (Jakarta dates), the
  Chinese name, `priceItemId`, `sessionsBooked: 0`, `source`, and a ledger
  entry `voucher_history/{invoiceId}_purchase`; the same on cash and
  transfer; the linked parent is told too.
- **Pure logic** `functions/payments.js` (signature, status mapping,
  credit decision, deadlines, expiry, who may buy) with
  `functions/test_payments.js` (MT-01 to MT-04); the webhook uses it.
- **`expireVouchers`** (00:30 Jakarta): active terms past their deadline
  become `expired` with `sessionsForfeited`, a ledger entry and notices to
  the student, the parent and the admins; idempotent.
- **Admin:** Invoices tab filters (status, item, month) with the Rupiah
  total and a "bought in the app" tag; Vouchers tab shows the Chinese name
  and the source.
- **Rules:** `voucher_history` read by the student, staff and the linked
  parent, no client write; invoices unchanged.
- **Emulator:** the flow test answers Snap with a local stub
  (`functions/.env.local`) and signs notifications with the emulator key
  (`functions/.secret.local`); both files are git-ignored.

**Why**
- Build 5 of `docs/PLAN.md` §4 (spec §6; decision 4; §5 Q17, Q18).

**For review**
- Production Midtrans keys stay off until the owner's sandbox E2E (MT-05).
- Deploy rules and functions (1 new: `expireVouchers`), then hosting.

---

## 2026-11-20 — Claude (BUILD chat): Build 4 — progress report

**What changed**
- **`progress_summary/{studentId}`**, written only by functions
  (`refreshProgressSummary` in `functions/index.js`, pure logic in
  `functions/progress.js`): level and group, codes passed toward the next
  level, the last 12 ISO weeks of practice (Jakarta time; average and
  attempts), the 14-day averages and the change, the skills over 90 days,
  the test history with the leaderboard rank, attendance over 30 days
  (hadir ÷ (hadir + alpa), izin left out), the active voucher, the latest
  teacher note, the level history, the five warnings and the status label
  (good / attention / follow_up).
- **Who refreshes it:** new triggers on `exercise_results`, `attendance`,
  `student_class_terms` and `progress_notes`, the existing
  `onTestResultWritten`, and an approve in `decideRegistration` /
  `decidePromotion`. A failed refresh is logged and never fails the write.
- **Daily pass:** `dailyReminders` (07:00 Jakarta) also refreshes every
  active, approved student and sends the warning notices (kind `progress`)
  to the roles of the spec's table, at most once per 7 days per student and
  warning (`notifiedAt` on the summary).
- **`progress_notes`**: a teacher's follow-up note (rules: a teacher writes
  for their own students, an admin for anyone; the student, the parent and
  staff read; the author or an admin edits).
- **Report screen** `StudentProgressReport` for every role: header with the
  status chip, "2 of 3 codes passed toward HSK 4", four KPI cards, the
  weekly practice line chart (`fl_chart`, approved by the owner), skill
  bars, the teacher note with Add / Edit, the warnings, the test history
  with ranks and tags, attendance, the level history, Print report. Where:
  the student's Progress tab (new first segment), the parent's first tab,
  **Progress report** on the student page of teachers and admins
  (`/teacher/student/:id/progress`, `/admin/users/:id/progress`).
- **Attention lists:** "Students needing attention" on the teacher
  dashboard (their students) and the admin metrics (filters by level and
  teacher); the old inactive and low-sessions items moved into the
  summary's warnings 3 and 4.
- **PDF:** Print report builds the same report (`ProgressReportPdf`);
  `previewReport` keeps its entry points and falls back to the old report
  for a student with no summary.
- **Rebuild:** admin-only `rebuildProgressSummaries` behind **Rebuild
  progress summaries** on Org settings.
- Indexes: `exercise_results` (studentId, submittedAt desc),
  `progress_notes` (studentId, createdAt desc).
- Seed: a healthy student13@ and five students shaped for the five
  warnings (student14@ to student18@); tests `functions/test_progress.js`,
  flow test steps, rules tests, `test/progress_summary_test.dart`.

**Why**
- Build 4 of `docs/PLAN.md` §4 (spec §9; §5 Q13–Q16 defaults).

**For review**
- Deploy rules, indexes and functions (5 new: 4 triggers and
  `rebuildProgressSummaries`), then hosting; then press **Rebuild progress
  summaries** once (Org settings).
- The daily job now reads every active student's documents once a day
  (bounded queries); watch the function's duration in the logs.

---

## 2026-11-20 — Claude (BUILD chat): Build 3 — registration approval, placement tests, rooms

**What changed**
- **Pending accounts.** A self-registered student is created with
  `status: 'pending'` (the rules require it, with no level). The register
  form (and the complete-profile form) lost the level picker and gained
  **Mulai dari HSK 1** / **Ikut tes penempatan** with a target level HSK
  2–6, plus an optional **placement result code** checked live with
  `resolvePlacementResult`. The teacher link code is optional; a typed code
  is still resolved before the auth account is made.
- **Rules.** `isStudent()` needs an approved status (missing = an old,
  approved account); the content reads use `isApprovedUser()`, so a pending
  or rejected student reads only their own profile and their notices. The
  self-update rule keeps `status`, `placement*`, `rejectReason`,
  `approvedBy` and `levels` unchanged. `placement_results`: staff read, no
  client write. Visitor attempts (`studentId: ''`) are staff-only.
  `requireCaller()` in the functions refuses pending students too.
- **Waiting page** `/waiting`: name, the choice, "waiting for the admin",
  the centre's WhatsApp, Sign out; a rejected student sees the reason. The
  page follows the profile, so an approval opens the app by itself.
- **Approval.** Admin Users → **Approval** chip (badge) and
  `/admin/users/approval` (the admin notice opens it): one card per pending
  student with the staff label, email, WhatsApp, date, the choice, the
  placement result of a result code, teacher and starting-level pickers
  (prefilled from the link code and the recommended level). `decideRegistration`
  (admin only, one transaction) approves (status, level, teacher, the result
  code claimed once, student + teacher told, audit) or rejects with a reason
  (may be approved later). Rejected accounts sit in a collapsed list with
  Delete.
- **Placement sessions.** A tick on Open session (forced on for a placement
  code): attempts and results carry `placement: true`, so they stay off the
  leaderboard and the count; the start screen and the result card say
  "Placement test". For a signed-in student the trigger writes
  `level_promotions/{uid}_placement` (passed = paper level + 1, failed =
  paper level, nothing when equal to the current level) and tells the
  admins; the Promotion screen shows it with a Placement chip;
  `decidePromotion` approves it (history `kind: 'placement'`,
  `placementDone: true`). The student's Tests tab shows "Placement test:
  waiting for the admin" and then the result.
- **Public placement test.** A tick on the code form makes a **placement
  code** (never counts). `placementMenu`, `startPlacement`,
  `submitPlacementPart`, `reportPlacementEvent`, `resolvePlacementResult`
  work without sign-in (rate-limited per address; wrong tokens blocked per
  address). A visitor types the token, a name and a WhatsApp number; the
  attempt key is returned once and only its SHA-256 is stored; no answer
  key, review or transcript ever leaves the server. The last part writes
  `placement_results` with a 6-character result code. Closing the session
  (button or hourly job) finishes a sitting visitor the same way. Pages
  `/placement`, `/placement/test` (the supervised player in visitor mode;
  a reload resumes from sessionStorage), `/placement/result` (marks per
  part, the recommended level, the code with Copy and **Daftar sekarang**);
  a Placement test section on the landing page; supervision shows
  "Visitor · name" and a QR of `/placement?token=…` for a placement code.
  `registrationPlacement` gives the Approval card the result behind a code.
- **Rooms and teacher levels.** `settings/rooms {names}` (Main, Sub Room
  written when missing) edited on Org settings; the class form picks a room
  (an old free-text room stays selectable). `users.levels` ticked by the
  admin on the user form, shown on the teacher's profile.
- **Notifications.** Kind `registration` opens `/admin/users/approval` for
  the admin and the home for the student.
- Pure logic `functions/placement.js` + `node functions/test_placement.js`;
  seed: `pending1@`, `pending2@` (result code RK4PLC), placement code
  `H1PLACE`, `settings/rooms`, teacher levels; flow test 56 steps (PL-01,
  PL-02, the visitor path); rules tests 68; Flutter tests 135; 34 functions.

**Why**
- Build 3 of `docs/PLAN.md` §4 (thesis spec §3 and §8, owner decisions 6,
  7 and 15; §5 Q4, Q10, Q11 defaults).

**For review**
- Deploy: `firebase deploy --only firestore:rules,firestore:indexes,functions --project chinese-tracker`
  (adds `placementMenu`, `startPlacement`, `submitPlacementPart`,
  `reportPlacementEvent`, `resolvePlacementResult`, `registrationPlacement`,
  `decideRegistration`: 34 functions). Until then the live register form
  refuses new students (the old rules want a level and a teacher).
- After the deploy, existing students are unaffected (no `status` field =
  approved). New sign-ups wait on the Approval screen.
- The public functions run without sign-in; each is rate-limited per
  address, and the visitor never receives keys.

---

## 2026-11-20 — Claude (BUILD chat): Build 2B — leaderboard, promotion, names, teachers in the bank

**What changed**
- **One trigger on `test_results`** (`onTestResultWritten`, create / update /
  delete) keeps the leaderboard and the promotion count right after every
  change: a new final result, marking that makes a result final, valid ↔
  invalid, an attempt reset. The rules for both live in
  `functions/promotion.js` (pure, `node functions/test_promotion.js`).
- **Leaderboard** `leaderboards/{codeId}/entries/{uid}`: only final, valid,
  non-placement results; stores the peer label (Chinese name), the part
  marks, total, max, passed, seconds, finish time. Order: total, then fewer
  seconds, then earlier finish; equal total and seconds share a rank.
  Screens: student result card and staff Test results (a chosen code),
  **Leaderboard**; students see Chinese names and their own row framed,
  staff see `中文名 (Latin)` (read from `users`).
- **Promotion**: `settings/promotion.minCodes` (3, the admin changes it on
  the Promotion screen). Different codes passed at the student's level
  (final, valid, counts for promotion, not placement) are counted in
  `promotion_progress/{uid}`; at the minimum the trigger writes
  `level_promotions/{uid_levelKey}` (waiting) and tells the admins. A result
  that turns invalid or is reset withdraws a waiting recommendation. HSK 6
  has no next level.
- **`decidePromotion`** (callable, admin only): Approve moves `users.level`
  up one, writes `users/{uid}/level_history`, restarts the count at the new
  level, tells the student and a linked parent, audit log. Decline needs a
  reason, keeps the level, and the student's card says "Not moved up to HSK
  4 yet. Your teacher will talk with you about the next step." (the reason
  stays with the staff).
- **Admin Tests → Promotion** (badge with the number waiting); **student
  Tests tab**: level and group (Beginner 1-2, Intermediate 3-4, Advance
  5-6), "2 of 3 codes passed", the codes, the rank on each result.
- **Names (§3 of the plan):** staff lists, tables, pickers and searches use
  `中文名 (Latin)` and match both names; classmates see the Chinese name; the
  Chinese name is required on the student profile; the level field left the
  student profile form ("set by the centre").
- **Teachers and the bank:** a teacher types, pastes and edits their own
  bank questions and worksheets (`createdBy` = their uid) and deletes only
  those; scanning, samples, the harvest and test codes stay admin-only.
- **Notifications:** a new kind `promotion`; the admin notice opens the
  Promotion screen (it was read as a class notice and opened Classes), and
  student test notices (marked test, level up) open the Tests tab: the
  functions wrote `/student/tests`, which is not a route.
- **Rules:** `users.level` cannot be changed by the student; read-only
  (functions write) `leaderboards` + entries (staff, or a student who has a
  result for that code), `level_promotions` (staff or own),
  `promotion_progress` and `level_history` (own, staff, linked parent);
  `question_bank` create / update / delete for a teacher's own items.
  Index: `level_promotions` (status, createdAt desc).

**Why**
- Build 2B of `docs/PLAN.md` §4 (thesis LV-01, LV-03, LB-01; proposal
  screenshots 07 and 13).

**For review**
- A declined recommendation stays declined for that level: passing more
  codes at the same level makes no new one (only a level change by the
  admin starts a new count). Question for the PLAN chat.
- Classmates on attendance lists see the first Latin word: attendance
  stores only the Latin name (would need `studentNameChinese` on attendance).
- Proof: analyzer 17 infos (baseline); `flutter test` 127 pass + 2 skipped;
  node tests incl. `test_promotion.js`; rules tests 62 pass + 1 skipped;
  flow test 41/41 on the emulators.
- **Deploy (owner's go):** `firebase deploy --only
  firestore:rules,firestore:indexes,functions --project chinese-tracker`
  (2 new functions: `onTestResultWritten`, `decidePromotion`). Results
  written before the deploy reach a board or the count when they next
  change.

---

## 2026-11-18 — Claude (BUILD chat): Build 1C — reader accuracy (PaddleOCR), level flags, tones, proofreading record

**What changed**
- **The paper reader's text engine** is now PP-OCRv5 mobile recognition
  (PaddlePaddle, Apache-2.0) through onnxruntime-web 1.31.1 (MIT), in the
  browser: `web/paper_ocr_paddle.js`. Tesseract still finds the lines; each
  line is cut at its wide gaps and read by the model; answer brackets
  `（ ）` and a comma or full stop standing alone are recognised by their
  shape. When the model cannot load, the reader falls back to Tesseract
  (`BrowserPaperOcrEngine`).
- **Model files are not in git** (about 31 MB): `scripts/fetch_paper_ocr.mjs`
  downloads the pinned versions, checks their SHA-256 and writes `web/ocr/`
  (git-ignored, with a NOTICE); `deploy_web.sh` and `run_emulator_web.sh`
  run it first. Hosting serves them; they load only when **Scan paper**
  reads a file.
- **Measuring** (Must 1-2): a practice HSK 3 paper made from our own
  sentences, `test/fixtures/practice_paper/H399001P.pdf` (13 scan-like
  pages, pastel watermark) with its truth file, generated by
  `tool/practice_paper/build.mjs` (headless Chrome, no packages);
  `tool/paper_measure/run.mjs` reads any PDF with one engine and
  `test/paper_measure_test.dart` (with `PAPER_TEXTS`, `PAPER_TRUTH`) compares
  with the truth; `PaperTruth` / `PaperMeasure`
  (`lib/services/hsk_paper/paper_truth.dart`). In the emulator bundle the
  proofreading screen has **Compare with a truth file**.
- **Download text** (admin) on a worksheet: the questions as a truth file
  (`<code>.truth.json`), for measuring the real paper once proofread.
- **New flags** on the proofreading screen: a character above the paper's
  level (`HskCharacters`, old HSK 1-3 word lists, MIT, source in the file),
  stray marks (doubled punctuation, a dash between characters, a sentence or
  choice ending in a comma, a garbled bracket), a pinyin question without
  its gap, a form that differs from the rest of its block.
- **Pinyin 76-80**: tone buttons per syllable; typing `guan1` gives `guān`
  (`PinyinTones`).
- **Proofreading record** saved on every question of a scanned worksheet
  (`paperRecord`: slots, flagged, changed by the admin, minutes, read
  seconds, engine) and shown on the worksheet screen to admins.
- **Picture boxes**: a box needs a shape taller than a line of text
  (closely set text lines no longer become a "picture").
- **Marking items of a supervised test** also name the student's own
  teacher (`teacherIds`; the attempt stores `studentTeacherId`), as
  packages already did; `marking.teacherIdsFor`.
- **`firestore.indexes.json`** now lists the 3 indexes that existed only on
  live (17, equal to live).

**Why**
- Build 1C in `docs/PLAN.md` §4: the reader of Build 1B got about 37 of 80
  questions right as read. Owner decisions 2026-11-18: download the model
  and the runtime for the test, ship PaddleOCR, download the HSK word lists.

**For review**
- **Deploy needed:** hosting (`scripts/deploy_web.sh --web-only --no-keys`)
  for the reader; **functions** for Must 8 (`startTest` and the result
  writer): `firebase deploy --only functions --project chinese-tracker`.
  The indexes file equals live, so an indexes deploy changes nothing.
  Firestore and Storage rules did not change.
- The model files are fetched at build time; a build without network or
  with a changed upstream file stops at the SHA-256 check.
- The official paper `H326202Z` stays in `local_papers/` (ignored); its
  numbers in `docs/PLAN.md` §6 are flag counts and my own reading, no text.
- Tests: `flutter test` 118 (+2 measuring tests that run with files), rules
  57 + 1 skipped, node tests, flow 32/32; analyzer 17 infos.

---

## 2026-11-17 — Claude (BUILD chat): Build 2A — typing matcher, free writing, marking queue, Build 1 follow-ups

**What changed**
- **Typing matcher** (`functions/typing_matcher.js`, `functions/pinyin.js`,
  pure, node test `test_typing_matcher.js`): typed hanzi are compared after
  half-width conversion, dropping spaces and ending punctuation and
  traditional → simplified (`opencc-js` 1.0.5); one wrong character with
  `S = 1 − d/n ≥ 0.75` gives half. Pinyin accepts tone marks, tone numbers,
  `ü` / `v` / `u:`; all syllables right with wrong or missing tones gives
  half. Sentence building has no half. Every half is flagged for a teacher.
- **New question types** `type_pinyin` (T1) and `essay` (T5: required
  words, optional source text shown for a set time then hidden). Editor,
  importers, answer key, players and labels know them. Free writing
  (`picture_sentence`, `essay`) is 10 points and never machine-scored.
- **Scores are points** (`exercise_play.js` `checkAnswer` → credit,
  `scoreAttempt` → earned / possible / open, `supervised_test.js` part marks
  from points). Choice questions score exactly as before; old results read
  as before.
- **Marking queue** `marking_items` (written only by functions; teachers read
  items that list them in `teacherIds`, admins all; 2 indexes):
  `finishExercise` and the test result writer add one item per flagged or
  free-writing answer; the result is `pending_marking` with no pass or fail.
  New callable **`markAnswer`** (keep / full / zero, or the rubric grammar
  40 · vocabulary 30 · content 30) recomputes the result, makes it final
  when nothing is open and notifies the student ("Marked").
  `getTestReview` returns the teacher's mark per question.
- **Teacher/admin screen** **Penilaian / Marking** in the Tests place
  (`marking_screen.dart`, ViewModel; badge with the open count): question,
  answer, keys, character count, required words found or missing, buttons
  or rubric sliders. Student side: "Menunggu penilaian" on the result card
  and test list, half marks and waiting answers in the package review, the
  teacher's points in the test review.
- **Build 1 follow-ups:** emulator seed, flow test and app use the password
  `emulator-only-7` (live keeps its own); **End test for everyone** now asks
  each sitting player to send the open part (`submitRequested`), waits 15 s,
  then finishes the rest (the count in the message now includes students
  whose app sent during the wait); hourly **`closeForgottenTestSessions`**
  closes a session 10 minutes after its last possible end (pubsub emulator
  on 8085 for local runs); admin **`resetTestAttempt`** (Reset attempt on the
  result card, audit `test.attempt.reset`); QR code of the token on the
  supervision screen (`qr_flutter` 4.1.0); the paper import service checks
  admin + web itself.
- **PN-01 script** `functions/pn01_agreement.js` + fixture
  `functions/fixtures/pn01_sample.csv` (6 of 6 = 100%).
- Seed: package `pkg_typing` (sheet `310904-WRT`) and code `H3ESSAY` with free
  writing. Flow test: 32 steps (+8). 52 new keys in both languages.

**Why**
- Build 2A in `docs/PLAN.md` §4: the approved proposal's typing rules
  (`docs/THESIS_FEATURE_BACKLOG.md` §7, PN-01 to PN-03) and the loose ends of
  Build 1.

**For review**
- **Deploy needed (owner):** Firestore rules (`marking_items`), the 2 new
  indexes and the functions (3 new: `markAnswer`, `resetTestAttempt`,
  `closeForgottenTestSessions`; changed: `finishExercise`, `startTest`,
  `submitTestPart`, `closeTestSession`, `getTestReview`, the exercise
  result trigger):
  `firebase deploy --only firestore:rules,firestore:indexes,functions --project chinese-tracker`.
  Then hosting. Storage rules did not change.
- `marking_items` carry the accepted keys; students cannot read them (rules
  test). A teacher can mark only items that list them; `markAnswer` checks
  this again on the server.
- Test items go to the teacher who opened the session; package items to the
  package owner and the student's own teacher.
- Rules tests 56 pass + 1 skipped; flow 32/32; `flutter test` 105; analyzer
  17 infos.

---

## 2026-11-17 — Claude (BUILD chat): Build 1B — built-in HSK paper reader, answer key for writing, long recordings, transcript

**What changed**
- **Scan paper** is now the main button of the question bank (Scan paper
  with AI moved into the ⋮ menu, unchanged). It reads a scanned PDF in the
  browser with no outside service: every page drawn at 1738 px
  (`pdfrx`), the coloured watermark removed
  (`lib/services/hsk_paper/paper_image_ops.dart`), read by tesseract.js with
  page mode 6 (`web/worksheet_ocr.js` `chineseTrackerPaperOcr`,
  `paper_ocr*.dart`), up to 30 pages, progress "page n of m".
- **Structure builder** (`lib/core/utils/question_import_hsk_paper.dart`, a
  part of `QuestionImportUtils`): level and paper code from the cover, the
  standard test format gives one slot per expected number; headings,
  ranges, examples and "下面是…部分" pages; numbers placed by order when a
  digit is misread; forms picture / ★ true-false / choices / matching /
  word bank / word order / character for pinyin; reader marks cleaned; a
  slot is flagged when it was not read, its number was misread, a choice is
  missing or looks misread, the pinyin has no tone marks, or the words to
  order came out as single characters.
- **Picture choices** found by image analysis (connected regions) and cut
  from the colour page; a box editor on the page picture.
- **Proofreading screen** (`hsk_paper_proofread_screen.dart`, ViewModel):
  page picture beside the questions, counts against the format on top,
  "To check" filter, "Looks right", nothing the reader found is dropped
  (slots with no page are listed). Saving makes one worksheet and reports
  how many questions were saved untouched and how long checking took.
- **Answer key** dialog (`sheet_answer_key.dart`) now also takes writing
  answers: `71 sentence` orders that question's words, `76 长` sets the
  character. Offered right after saving.
- **Recordings up to 60 MB** (`storage.rules`: audio under 60 MB, pictures
  stay under 10 MB; `QuestionBankMediaService` limits and upload progress);
  5 Storage rules tests (`rules-tests/storage.rules.test.mjs`; the test
  script now starts Firestore and Storage emulators and runs files one at
  a time).
- **Transcript** per worksheet (`sheet_transcript.dart`): typed, pasted, or
  read from the listening script (PDF or picture) with the same reader;
  stored on the bank items (students cannot read the bank).
  `getTestReview` returns it after the session is closed; the review shows
  it under the recording. Teachers see it read-only on the worksheet
  screen.
- Review: a picture choice is shown as its letter once ("B", not "B · B").
- 62 new keys in both languages. 17 new unit tests
  (`test/hsk_paper_reader_test.dart`).

**Why**
- Owner decision 2026-11-17: papers are read inside the app with no outside
  API; the AI scan stays off on live until an App Check key exists. An HSK
  recording is larger than 10 MB, and the centre wants a transcript.

**For review**
- **Deploy needed (owner):** `storage.rules` (60 MB audio) and the
  `getTestReview` function (transcript):
  `firebase deploy --only storage,functions:getTestReview --project chinese-tracker`.
  Hosting after that. Firestore rules did not change.
- The transcript is read from the sheet's items only inside
  `getTestReview` and only after the session is closed; `stripQuestion`
  never sends it during a test.
- Measured on `H326202Z`: 16 pages read in 30–32 s; 80 of 80 slots,
  40/30/10, 11 pictures. Character misreads inside a sentence (`符爷` for
  `爷爷`) are not detectable and stay the proofreader's job; see
  `docs/PLAN.md` §6.
- Official papers stay out of git (`local_papers/` ignored); screenshots
  that show paper content were not committed.

---

## 2026-11-16 — Claude (BUILD chat): Build 1 — test formats, test codes, supervised test, result card

**What changed**
- **Functions** (`functions/index.js`, pure logic in `functions/supervised_test.js`):
  `openTestSession` (code → 6-character token, 15-minute join window; a new
  token extends it; option `partClocks`, default on), `startTest` (peek /
  join by token / resume by code; questions of the open part without keys,
  seconds left, recording position), `submitTestPart` (one part at a time,
  closed parts refused, late submits stored empty, scores the last part into
  `test_results` with `durationSeconds`), `reportTestEvent` (left / back,
  throttled), `closeTestSession` (finishes everyone; unsent parts empty),
  `setTestResultValidity` (invalid needs a reason), `getTestReview` (answers,
  keys, explanations once the session is closed). Wrong tokens are limited
  per student uid (a class shares one Wi-Fi). `startExercise` /
  `finishExercise` refuse HSK Simulation packages (they run as test codes).
- **Rules**: `test_formats` / `test_codes` admin write, staff read (students
  never read codes); `test_sessions` staff read; `test_attempts` /
  `test_results` own + staff read (results also the parent); no client
  writes. 7 new rules tests.
- **App**: admin **Test formats** (Load standard formats, edit), **Test
  codes** (create from a bank worksheet with expected/found counts per part,
  edit timing, deactivate; **Create test code** on the worksheet screen);
  staff **Tests** place (Open session with the clock option, sessions,
  supervision screen, results with Mark invalid / valid); student **Tests**
  place (Enter token, continue, own results), start screen, part-by-part
  player (server clock, recording once with no pause, one tap to continue
  after a reload, a question's own clip at most twice, answers kept on the
  device, left-page notice), result card (HSK score-report style, Chinese
  labels, PDF), review. ViewModels for the new screens. ~140 new keys in
  both languages. `AppUser.staffLabel` / `peerLabel`.
- **Shared player widgets**: the answer area of `exercise_screen.dart` moved
  to `lib/features/student/widgets/question_answer_view.dart`, used by both
  players. Package play is unchanged (flow test regression steps).
- **Package form** stops offering HSK Simulation worksheets; the worksheet
  screen hides **Assign this** for them.
- **App Check** on web uses `ReCaptchaEnterpriseProvider` (owner steps in
  `docs/CLAUDE_FULL_HANDOFF.md` and `docs/WORKSHEET_IMPORT.md`; no
  `localhost` on the key). `scripts/deploy_web.sh` has
  `DEFAULT_APP_CHECK_SITE_KEY` / `DEFAULT_FCM_VAPID_KEY` (public, still
  empty until the owner gives them; `deploy.env` overrides).
- **Emulator guard** (`lib/core/utils/emulator_guard*.dart`, `lib/main.dart`):
  an emulator build whose Auth did not attach to the emulator signs out
  locally and reloads once, else refuses to start.
- **Seed** (`scripts/seed_emulator.py`): 127.0.0.1 instead of localhost
  (minutes → 5 s on Windows); HSK 3-style worksheet `310901-KK` with a
  generated recording and picture choices, formats HSK 1–6, test code
  `H3DEMO1` (2-minute parts), practice and exam packages.
- **Tests**: `functions/test_supervised_test.js`,
  `functions/test_supervised_flow.mjs` (24 steps on the emulators),
  `test/test_track_test.dart`, `test/test_result_card_pdf_test.dart`.

**Why**
- docs/PLAN.md §4 Build 1 plus the PLAN chat's changes of 2026-11-16
  (session clock option, review, HSK Simulation only via codes, "Simulation
  by Easy Study", durationSeconds, clip limit, exact formats, thesis IDs).
- The emulator guard: during the walk a reload of the emulator bundle left
  Firebase Auth on the LIVE project and a saved-account tap signed the test
  admin in to live Auth (no live data was read or written: Firestore stayed
  on the emulator). See the Build 1 report in docs/PLAN.md §6.

**For review**
- Not deployed: rules and functions need the owner
  (`firebase deploy --only firestore:rules,functions --project chinese-tracker`),
  and hosting needs `firebase login` on the PC.
- Proof: analyzer 17 infos (baseline), `flutter test` 83 pass, rules tests 48
  pass + 1 skipped, node tests pass, flow test 24/24, emulator walk with
  screenshots in `docs/screenshots/build1/`.

---

## 2026-11-16 — Claude (BUILD chat): Build 0 on the PC, deploy key guard

**What changed**
- `scripts/deploy_web.sh`: stops with a clear message when
  `APP_CHECK_SITE_KEY` is empty (no `deploy.env`, or a blank key). The new
  flag `--no-keys` (any position) deploys anyway, on purpose.
- `CLAUDE.md` Commands: a PC note (repo path, Flutter short path for
  `flutter test`, `py` for Python, JDK 23, the new guard).

**Why**
- PLAN.md Build 0 step 6: a deploy from a machine without `deploy.env`
  silently switched the AI paper scan and push off for every user.
- `flutter test` on the PC fails through the SDK path with a space in it
  (native-assets hook); the 8.3 short path works (74 pass).

**For review**
- Checked: `bash -n`, and `scripts/deploy_web.sh --web-only` without
  `deploy.env` exits 1 before any build.
- Build 0 is not finished on the PC: Node 22, the Firebase CLI and
  `deploy.env` are missing (see the Build 1 report in `docs/PLAN.md` §6 once
  written).

---

## 2026-11-13 — Claude: nightly backup moved to Firestore scheduled backups, export function removed

**What changed**
- `functions/index.js`: removed `scheduledFirestoreExport` (daily 02:00
  Jakarta export to `gs://chinese-tracker-backups`) and the
  `@google-cloud/firestore` admin client it used; `functions/package.json`
  drops that direct dependency (firebase-admin still brings its own copy).
- Docs: `CLAUDE.md` blocker closed, `docs/OWNER_PROCEDURES.md` §B is now the
  list / restore runbook, handoff functions table (15), thesis audit,
  `docs/NAS_BACKUP_SETUP.md` and `docs/GO_LIVE_CHECKLIST.md` notes.

**Why**
- The export function failed every night since 2026-10-13 with
  `PERMISSION_DENIED` (IAM). The owner created a Firestore scheduled backup
  on 2026-11-13 (daily, 7-day retention, schedule
  `c3d18000-952e-4759-8aa6-aaf1df6fa48c`), which needs no bucket, no IAM and
  no function.

**For review**
- Owner ran `firebase deploy --only functions` the same day: 15 functions
  updated, `scheduledFirestoreExport` deleted on live.
- Checks: `node --check functions/index.js`, `node functions/test_exercise_play.js`,
  `node functions/test_reminders.js` pass. No web change, hosting untouched.

---

## 2026-11-13 — Claude: HSK simulation (AI paper reader, pictures, listening recording, marks per part)

**What changed**
- **AI paper reader** (`lib/services/worksheet_ai_import_service.dart`,
  `question_bank_ai_import.dart`): the question bank's main button is now
  **Scan paper with AI**. The PDF or photo goes to Gemini
  (`gemini-3.8-flash`) through **Firebase AI Logic**; it returns every
  question typed (picture choice, true/false, choice, matching, cloze,
  reorder, write hanzi), grouped in the paper's parts, keyed where the paper
  prints a key or the model can solve it (reading, writing), `-1` for
  listening without a transcript. Pictures are cut out of the page
  (`worksheet_page_images.dart`, pdfrx + image) and uploaded to
  `question_bank_media/`. The old on-device scanner (text PDFs, Tesseract
  OCR, 8-page limit) is **Scan without AI** in the ⋮ menu. The owner's
  16-page scanned HSK 3 paper failed on that limit; the AI path has no
  page limit below 900.
- **Models**: `ExerciseQuestion.optionImageUrls` (a picture per choice);
  `QuestionBankItem.section` (part heading) and `sectionAudioUrl`
  (recording of the listening part, stored on every listening question of
  the sheet). `QuestionBankSheet.sections` / `listeningItems` /
  `sectionAudioUrl`.
- **Worksheet screen**: *Listening recording* card (upload / replace /
  remove, admin only), **Answer key** dialog (`AnswerKeyParser`: `1 D 2 A`,
  `11 √ 12 ×`, `41-45 ECBAD`; numbers follow sheet order; choice-style
  questions only), part headings between rows, picture thumbnails.
  Editor: a picture per choice.
- **Player**: part heading above the question, one audio player for the
  listening part (keeps playing across its questions) plus one for a
  question's own clip (`just_audio`), picture choices as a lettered grid,
  review shows the letter for picture choices. HSK simulations show **HSK
  marks**: listening / reading / writing each scaled to 100, total and pass
  mark (60% of the total, 180 of 300 for HSK 3), from the server's
  `bySkill`.
- **Functions**: `stripQuestion` passes `optionImageUrls`, `skill`,
  `section`, `sectionAudioUrl` (never a key); `scoreAttempt` returns
  `bySkill`; `finishExercise` stores it on the result (zeroed when late).
  `firestore.rules` unchanged (the fields live inside existing documents).

**Why**
- The owner wants an HSK simulation: the real paper scanned in, pictures in
  the questions, the listening recording added later, one attempt with a
  clock, marks like the real exam. The on-device OCR could not read a
  16-page scan and cannot place pictures.

**For review**
- **Owner setup (console, once)**: Firebase console → **AI Services → AI
  Logic → Get started** (choose the Gemini Developer API; the wizard turns
  on App Check for AI Logic), then **App Check → register the web app
  (reCAPTCHA v3)** and put the site key in `deploy.env`
  (`APP_CHECK_SITE_KEY`), redeploy hosting. Until then the AI button shows
  "AI reading is not set up for this project yet"; everything else
  (pictures, recording, answer key, player, marks) works now.
- Firebase AI Logic requires App Check enforcement since 2026-11-02;
  enforcement stays off for Firestore / Functions / Storage (sideloaded APK).
- Cost: Gemini 3.8 Flash on the Developer API has a free tier; a 16-page
  paper is well under a cent beyond it.
- Not verified end to end with a real Gemini call (needs the console
  setup); the JSON → bank conversion is unit-tested with an HSK 3 fixture
  (`test/question_bank_ai_import_utils_test.dart`), the key parser too.
- Emulator walk: see the session log.
- `docs/OWNER_PROCEDURES.md` (new): Midtrans sandbox test and the nightly
  backup, step by step.
- Emulator walk found that `watchQuestionBank` filtered by owner uid, so a
  teacher who is not the content owner saw an empty bank and could not build
  a package. The bank is one shared pool now (query without the owner
  filter; rules already allow staff reads). Verified as teacher: sheets
  visible, read-only, *Assign this worksheet* available.
- The Flutter web build cache (`.dart_tool/flutter_build`) kept a stale
  plugin registrant, so `just_audio` and App Check had no web
  implementation in the first bundle. Cleared; `scripts/deploy_web.sh`
  builds fresh.

## 2026-11-13 — Claude: App Check wired, web push reminders

**What changed**
- **App Check** (`firebase_app_check`). `lib/main.dart` activates it right
  after Firebase starts when the build carries
  `--dart-define=APP_CHECK_SITE_KEY=<reCAPTCHA v3 site key>` (web) or
  `APP_CHECK_DEBUG=true` (web debug provider, prints a token to register);
  Android uses Play Integrity in release builds, the debug provider in
  debug builds. With no key the call is skipped, so nothing changes until
  the owner sets the key up. `scripts/deploy_web.sh` and
  `scripts/run_emulator_web.sh` read `APP_CHECK_SITE_KEY` / `FCM_VAPID_KEY`
  from the environment or a git-ignored `deploy.env`.
- **Web push** (`firebase_messaging`). New `PushService`
  (`lib/services/push_service.dart`): the profile tab of every role shows a
  "Push notifications" card with a switch (hidden when the build has no
  `FCM_VAPID_KEY` or the browser cannot show notifications). On: asks for
  permission, stores the device token in `push_tokens/{token}` =
  `{uid, platform, updatedAt}`. Off: deletes the doc and the token. A
  message that arrives while the app is open shows as a SnackBar.
  `web/firebase-messaging-sw.js` (public web config, SDK 12.19.0 like the
  page) shows background notifications and focuses the app on click;
  `firebase.json` serves it with no-cache. Android manifest gains
  `POST_NOTIFICATIONS`.
- **Functions.** `onNotificationCreated` (trigger on `notifications`): a
  notification addressed to one user (`userId` set) is sent to that user's
  tokens (`sendEachForMulticast`), dead tokens are deleted; broadcasts
  (`userId == ''`) are not pushed yet. `dailyReminders` (07:00 Jakarta):
  one `notifications` doc of kind `reminder` per assignment due within 24 h
  with no result yet; the assignment gets `reminderSentOn: yyyy-mm-dd` so a
  re-run never sends twice. Helpers in `functions/reminders.js` with
  `functions/test_reminders.js`.
- **Rules.** `push_tokens`: a signed-in user reads, creates, updates and
  deletes only docs whose `uid` is their own, with exactly the three
  fields and `platform` in `web` / `android`. Two rules tests added.
- Client: `NotificationKind.reminder` (routes to the student home).

**Why**
- Firebase AI Logic (worksheet import, next change) refuses requests
  without App Check since 2026-11-02; the thesis spec wants reminders
  (due exercises) that reach the student outside the app.

**For review**
- **Owner console steps** (handoff, "App Check + push: what the owner sets
  up"): register the web app with reCAPTCHA v3 → site key; Cloud Messaging
  → Web Push certificates → key pair; put both in `deploy.env`; redeploy
  hosting; `firebase deploy --only firestore:rules,functions` for the two
  new functions and the `push_tokens` rules. Leave App Check
  **unenforced** for Firestore / Functions / Storage: the APK is sideloaded,
  Play Integrity has no verdict for it, enforcement would lock Android out.
- Not pushed: broadcasts (`userId == ''`), class reminders, voucher
  warnings. Notification text from the functions is English, like the
  existing grading / registration ones.
- Proof: analyzer 17 infos (baseline), `flutter test` 65 pass, rules
  tests 39 pass / 1 skipped, `node --check`, `node test_reminders.js`,
  `node test_exercise_play.js`.
## 2026-11-13 — Claude: teachers build and assign their own packages

**What changed**
- **Teachers author packages.** On web a teacher now sees **New exercise**
  and **Question bank** on the Exercises tab, builds a package from the
  bank (worksheets and single questions), sets level, skill, time limit and
  publish state, saves it under their own uid and assigns it. They edit,
  publish/draft and delete only the packages they created; admin-made
  packages (and old-format exercises) are assign-only for them. Admins are
  unchanged.
- **The bank stays admin-only.** Teachers browse it read-only: no scan,
  type, paste, samples, harvest, edit, move, delete or "Add question";
  rows show **View** instead of **Edit**, the worksheet screen keeps
  **Assign this**. The package form's picker hides **Scan worksheet** for
  teachers.
- Gate split in `ExerciseAuthoringPlatform`: `canManageExercises` (staff
  on web), `canEditExercise(user, exercise)` (admin any; teacher own
  package), `canManageBank` and `canManageLegacyExercises` (admin on web).
  `WorksheetImportPlatform` uses `canManageBank`.
- Service: `_ensureCanManagePackages` checks the caller's role and, for a
  teacher, that `teacherId` is their uid and every existing doc touched is
  their own package. Used by `saveExercisePackage`,
  `setExercisesPublished`, `deleteExercise`.
- Rules: `exercises` create/update/delete = admin, or an active teacher
  whose `teacherId` matches on both the existing and the new data, with no
  `questions` inside and at least one sheet or question. Tests: "teacher
  packages (2026-11-13)" (2 tests, 39 pass, 1 skipped).
- Docs: `.claude/rules/exercise-authoring-web-only.md` rewritten,
  `worksheet-import-web-only.md`, `docs/WORKSHEET_IMPORT.md`, thesis audit
  (P5 "Teacher builds and assigns packages" → Done), CLAUDE.md decision.

**Why**
- Thesis Phase 5 wants teachers to build practice packages; the owner said
  go on 2026-11-13. The bank keeps one curator (admin) so worksheets stay
  consistent.

**For review**
- **Deploy needed (owner runs):** `firebase deploy --only firestore:rules
  --project chinese-tracker`. Until then a teacher's save is refused by the
  live rules (the app shows the error).
- Admin-created content carries `CONTENT_OWNER_ID` (a teacher uid) as
  `teacherId`, so that teacher account can edit admin-made packages. Accepted
  (it is the centre's content account); note in the rule file.
- Teachers assign to any active student, as before.

---

## 2026-11-13 — Claude: one-attempt exams with a server clock, rate-limited code resolvers

**What changed**
- **Exam mode.** A package whose first worksheet is of type Exam or HSK
  Simulation allows one attempt. The player first calls `startExercise`
  with `peek: true` and shows a start screen (type, title, one attempt,
  time limit, question count); Start creates `exercise_attempts/{exerciseId}_{uid}`
  with the server time and returns the questions plus `remainingSeconds`.
  A reload resumes the same clock; a finished attempt shows "Already
  submitted"; `finishExercise` closes the attempt (second submit refused)
  and, when the answers arrive more than 3 minutes after the clock ran
  out, scores 0 with `late: true` (review still returned). Practice
  packages are unchanged (unlimited attempts, client clock).
  `checkExerciseAnswer` refuses one-attempt packages, so it is no longer a
  key oracle for exams. Rules: `exercise_attempts` readable by the student,
  parent and staff, never written by clients. History shows "Late".
- **Rate limiting.** `resolveLinkCode` and `resolveChildCode` (public,
  pre-sign-in) allow 30 calls per 10 minutes per client address
  (`rate_limits` counters, no client access, cleaned up hourly by
  `cleanupExpiredLinkCodes`).
- Rules tests 37 pass; function test covers `packageCategory` /
  `isOneAttempt`.

**Why**
- Recommendation accepted by the owner 2026-11-12: with unlimited retakes a
  student could submit, read the review and retake for 100%; the thesis test
  codes need one supervised attempt. Child codes are permanent six-letter
  codes; the resolver had no throttle.

**For review**
- **Deployed by the owner** (`firebase deploy --only firestore:rules,functions
  --project chinese-tracker`, all 14 functions updated, rules released).
  Exam mode is live.
- The Android APK was rebuilt and deployed with this build
  (`scripts/deploy_web.sh --apk`, 107 MB at `/downloads/easy-study.apk`), so
  Android users get the end-of-exercise player and exam mode too. Owner
  re-test PUB-05 still open.
- Verified on the emulator: start screen, 1-minute countdown, auto-submit,
  "Already submitted" on reopen.

---

## 2026-11-12 (night) — Claude: backend hardening after a full recheck

**What changed**
- `firestore.rules`: a student profile can only be created under an existing,
  active teacher (`isActiveTeacher`); the child access code is set once and
  cannot be changed by the student; a deactivated account cannot edit its own
  profile; manual invoices accept only the fields `createManualInvoice`
  writes, `sessions` in {0, 8, 16} equal to `packageSize`, and a linked
  voucher that belongs to the invoiced student (`termBelongsTo`); a student
  joins a class only as `sessionId_uid` with the join fields only (no
  `attendanceStatus`, no `classTermId`) and may leave only while the class
  is open; `quiz_results` has no client write (quizzes are unused).
- `storage.rules`: deactivated staff cannot upload; SVG is refused as a
  profile photo.
- `functions/index.js`: a paid invoice linked to a voucher that was deleted
  (or belongs to another student) now credits a fresh voucher instead of
  failing the webhook transaction forever (`linkedTermSnap` read before the
  first write); `createInvoice` refuses a voucher of another student and
  inactive callers, and uses `crypto.randomBytes` for the order id;
  `linkChild` refuses inactive parents; the Midtrans signature is compared
  in constant time and a settlement whose `gross_amount` differs from the
  invoice amount is left pending and logged; `durationSeconds` is capped at
  24 h; `deleteUserAccount` deletes the student's per-lesson progress docs
  (it deleted a non-existent `student_progress/{uid}` before).
- Rules tests: 36 pass, 1 skipped (+6).
- Client: the roster / profile level line ("HSK 1 · 8 pelajaran/periode")
  follows the language (`ProgressUtils.formatStudentLevelLocalized`).
- Diff review fixes: the attention list on the teacher stat page was still
  English; two `static final DateFormat`s froze the first language used
  (now getters); the bank search also matches the Indonesian type and
  category names; the profile role chip is localized; PDF reports pin their
  dates and month headings to English (`ReportMonth.labelEn`) so an
  Indonesian admin does not get a mixed-language PDF.

**Why**
- Owner asked for a full recheck on 2026-11-12. A backend review found that
  a teacher could write an invoice for 999 sessions that an admin would then
  credit, that a profile could be written with any teacherId, that a student
  could pre-mark themselves "izin" or delete a concluded attendance record,
  and that a settled payment could fail to credit after a voucher deletion.

**For review**
- **Deployed by the owner** together with the 2026-11-13 exam-mode change
  (rules released, all 14 functions updated).
- Not changed, recommended later: one-attempt exam mode (today a student can
  submit, read the review and retake; `checkExerciseAnswer` is still
  deployed for the old APK); App Check and rate limiting on the public
  `resolveLinkCode` / `resolveChildCode`; `materials/{ownerId}` storage path
  not scoped to the uploader; teachers may create notifications for any role.

---

## 2026-11-12 (later) — Claude: Indonesian for admin, teacher and question bank screens

**What changed**
- Every admin, teacher, question bank, worksheet import, materials and
  exercise player screen now reads `context.l10n`; `app_en.arb` /
  `app_id.arb` grew from 311 to about 1,380 keys. Five parallel Claude
  agents each converted a disjoint file set (admin people and money; admin
  dashboard, reports and settings; teacher classes, attendance, students and
  grades; exercises and question bank; student player and materials), then
  the key sets were merged.
- Model enums keep their English `label`; the UI shows them through
  `lib/l10n/labels_admin.dart`, `labels_reports.dart`, `labels_classes.dart`
  and `labels_exercises.dart` (`localized(l)` extensions). Attention items
  and the teacher activity feed are built with the app language
  (`TeacherActivityUtils.buildFeed(l: …)`, `AttentionItem.localizedMessage`).
- Nested page titles (`ShellRouteUtils.*TitleForLocation(l, path)`), the
  notification sheet, the import progress dialog, the roster labels and the
  platform messages shown in the Exercises tab are localized too.
- Admin and teacher profile tabs have the Language row (ID | EN).
- `LocaleController` sets `Intl.defaultLocale` and `main()` loads the
  Indonesian date symbols, so every `DateFormat` without an explicit locale
  prints Indonesian month and weekday names in Indonesian mode (before, dates
  stayed English even on student screens).

**Why**
- Owner's go-ahead 2026-11-12 on the recommendation list: staff screens were
  English-only while students and parents already had the switch.

**For review**
- Still English on purpose: the legacy exercise editor, quiz and level
  screens (unused), error messages thrown from `lib/services` and
  `lib/core/errors` (shown as they come), PDF and CSV exports built in
  `lib/services`, the worksheet scanner's detection summary and OCR progress
  details, the price list default item names (stored data), and the
  `roleLabel` literals that pick the avatar colour.
- The bank search still matches on the English type label, not the
  Indonesian one.
- Verified on the emulator in Indonesian: admin dashboard, Users, Invoices,
  teacher dashboard, exercises, question bank, student player.
- Hosting deployed; no rules or functions change.

---

## 2026-11-12 — Claude: scores locked to the server, explanations in the review

**What changed**
- **No client writes to `exercise_results`.** `firestore.rules`: the `create`
  rule is gone; only the `finishExercise` function (admin SDK) writes results.
  `FirestoreService.saveExerciseResult` and the client-side scorer
  (`_LocalSession` in `exercise_play_service.dart`) are deleted.
- **Old-format exercises are no longer playable.** An exercise whose questions
  live inside its document (made before the question bank, 2026-11-09) now
  shows the student "Old exercise format … ask your teacher for a new one"
  (`ExercisePlayService.start` throws `LegacyExerciseException`). The
  admin/teacher Exercises table labels them "Old format, students cannot play
  it" so the admin can tick and delete them.
- **Explanation per question.** `ExerciseQuestion.explanation` (stored inside
  the bank item's `question` map, every type). Bank editor: "Explanation
  (optional)" field. `finishExercise` returns it in each review entry
  (`exercise_play.js` `scoreAttempt`); `startExercise` never sends it. The
  result page shows it under the question, for right and wrong answers.
- Rules tests: new "exercise results" group (student / staff cannot create,
  change or delete; own, parent and staff reads; other student denied): 30
  pass, 1 skipped. `functions/test_exercise_play.js` checks the explanation
  is in the review and not in the stripped question.

**Why**
- Owner's go-ahead 2026-11-12 on the recommendation list: a student with the
  browser console could post any score; the thesis rule "students write
  answers, never scores" needs the collection closed. Explanations make the
  new review page a learning tool, not only a mark.

**For review**
- **Deployed by the owner** together with the 2026-11-13 exam-mode change
  (rules released, all 14 functions updated). Hosting was deployed earlier.
- Owner to delete the old-format exercises on live (Exercises table, tick the
  rows labelled "Old format").
- Worksheet import does not read explanations (printed sheets have none);
  teachers add them in the bank editor.

---

## 2026-11-11 (later) — Claude: history tab, parents as add-on payers, compact student home

**What changed**
- **History tab** (student, was "My Classes"; `student_my_classes_tab.dart`,
  shared `core/widgets/class_history_section.dart`): one card per voucher
  (size, code, validity, Active / Used up / Expired, used-remaining bar) that
  expands to the classes charged to it (attendance records carry
  `classTermId`), then every class visit grouped by month with its attendance
  status (Present / Excused / Absent / Joined). Tapping a class opens who
  joined. The parent's overview shows the same section ("Classes and
  vouchers") instead of the five recent classes.
- **Parents as an optional add-on** (owner decision 2026-11-11): the invoice
  stays on the student; whoever is linked may pay it.
  - `linkChild` (function) now also stamps `linkedParentUid` and
    `linkedParentName` on the student (one batch with the parent's
    `studentIds`). `AppUser` reads and keeps both fields.
  - Parent **Payments** tab has the same **Pay now** as the student (same
    Midtrans link; hidden when payments are off in settings).
  - Student **Payments** tab shows "Payments are handled by <parent>" when a
    parent is linked; Pay buttons stay for students who pay themselves.
  - Admin **Users**: the Role dropdown became chips with counts (All roles ·
    Admin · Guru · Murid · Orang Tua); student rows show "Parent: name",
    parent rows show their children.
- **Compact student home** (`student_home_tab.dart`): greeting plus three
  tiles (sessions left with a ring and the voucher's end date, exercises done
  with a day streak, average score with the best), one row of round quick
  links (Calendar, Grades, Materials, History), the open class sessions, then
  "Continue learning" with at most three pending exercises ("See all" opens
  Lessons), the next lesson, and a card "n done · see your scores" that opens
  Progress. The big voucher card and the finished-exercise grid left the home.
  `StudentShell` passes `onOpenTab` so the home can switch tabs.
- **Fun**: 1–3 stars on finished exercise cards (90 / 70 / above 0), a day
  streak on the home tile, confetti on the result page from 70%
  (`core/widgets/confetti_burst.dart`, no new dependency).
- Helpers `ExerciseUtils.streakDays` and `scoreStars` with tests (65 pass).
  Strings for history, home and payments added to both `.arb` files.

**Why**
- Owner feedback 2026-11-11, points 3–5: long home page, no class/voucher
  history, and a parent role that could see but not pay.

**For review**
- Verified on the emulator: History tab as student2 (voucher expands to its
  two classes), parent overview and Payments as parent@, student1's payments
  note, admin Users chips and relation lines, compact home.
- `linkedParentUid` is informational only (a student could set it on their
  own profile); the parent's access still comes from the parent's
  `studentIds`, which the rules protect. No rules change.
- Functions deployed by the owner on 2026-11-11 (all 14 updated, incl.
  `finishExercise` review/duration and the `linkChild` stamp). Hosting was
  deployed earlier the same day. Review, saved times and the parent stamp are
  live.

---

## 2026-11-11 — Claude: exercise player checks at the end, timer, review, exercise history

**What changed**
- **Player** (`exercise_screen.dart`, `exercise_play_service.dart`): the
  student answers every question first (Back / Next, answers kept when
  moving around, "n of m answered"), then presses **Submit answers** once.
  Skipped questions are confirmed in a dialog and count as wrong. The
  result page shows score, correct count, time taken and a **review**: each
  question with the student's answer and, when wrong or skipped, the right
  answer. A failed submit offers **Try again** without losing the answers.
- **Clock**: counts up in the header from the moment the questions appear.
  A package can carry a **time limit** (`exercises.timeLimitMinutes`, set in
  the package form: "Time limit in minutes (optional)"); then the clock
  counts down, turns red in the last minute and submits by itself at zero.
- **Server** (`functions/index.js`, `functions/exercise_play.js`):
  `finishExercise` returns `review` (per question: answered, correct, key)
  and stores `correct`, `total`, `durationSeconds`, `exerciseTitle` and
  `category` (type of exercise of the first worksheet) on the result.
  `checkExerciseAnswer` is no longer called by the app and stays deployed
  for older cached clients. Old in-document exercises are checked in the app
  at submit time and write the same extra fields.
- **Exercise history**: the student's Progress tab has two segments,
  **Exercises** (every attempt newest first: title, type chip, date,
  correct/total, time, score pill; attempts / average / best on top) and
  **Lessons** (the previous view). The parent's overview "Recent grades" uses
  the same tile (`core/widgets/exercise_results_list.dart`).
  `ExerciseCategoryChip` moved to `core/widgets/`.
- Model: `ExerciseResult` gained `correct`, `total`, `durationSeconds`,
  `exerciseTitle`, `category`; `Exercise` gained `timeLimitMinutes`.
  New helpers `ExerciseUtils.formatClock / newestFirst / resultStats`,
  tests in `test/exercise_history_test.dart` (63 tests pass).
- Strings for the Progress tab added to `app_en.arb` / `app_id.arb`; the
  player itself stays English as before.

**Why**
- Owner feedback 2026-11-11: each answer took seconds to check (one Cloud
  Function call per question, each re-reading the whole worksheet bank from
  us-central1), and students had no score history or timer.

**For review**
- Deployed: functions (`finishExercise`, additive) and hosting, both on
  2026-11-11. No rules change. Verified on the emulator as student2: package
  of 20 questions (submit with skipped questions, review, 1-minute limit
  auto-submit) and the old in-document exercise (3/3, review).
- The time limit is not enforced on the server: a slow network can submit a
  few seconds late and is accepted.
- Known in-app quirk (pre-existing): opening a different exercise while one
  is already open on screen keeps the first one, because the screen has no
  key per exercise id; real navigation always pops first.

---

## 2026-11-10 (night) — Claude: precise admin tables — type and due columns, student page, bulk actions, CSV, monthly income

**What changed**
- **Exercises table** (`teacher_exercises_tab.dart`): a **Type** column
  and filter (type of exercise read from the first worksheet of the package
  in the question bank; older in-document exercises count as "Exercise"),
  a **Due** column (earliest due date among students who have not finished,
  red with "n overdue" when students are late), Students and Done merged
  into one "Done" column (`3/6`, click for names), Edit/Delete as icon
  buttons so the row fits a laptop screen without horizontal scrolling.
- **Student page for admins**: `/admin/users/:id` opens the existing
  `StudentDetailScreen` (profile, contact, vouchers, evaluations, practice
  results, lesson progress). It gained a **Payments** card (the student's
  invoices with paid / pending totals) and an **Attendance** card (present
  / excused / absent counts and the last classes). Clicking a student row in
  Users opens it; teacher and parent rows open the edit form. Admins get an
  edit pencil in the page header.
- **Tick rows for bulk actions**: `AppDataTable` has an optional checkbox
  column (`rowKey`, `selectedKeys`, `onSelectionChanged`; header box ticks
  every row shown). New shared `TableSelectionBar` and
  `SelectionActionButton` in `core/widgets/table_tools.dart`.
  - Users: Activate, Deactivate, Set HSK level (students in the selection);
    admin accounts are never touched. `FirestoreService.setUsersActive`,
    `setUsersLevel` (batched).
  - Exercises: Publish, Set to draft, Delete (admins on web).
    `FirestoreService.setExercisesPublished`; delete loops `deleteExercise`
    so each exercise's assignments are removed too.
  - Question bank: **New exercise (n worksheets)** opens the exercise form
    with the ticked sheets inside, Set type of exercise, Set level, Delete
    (existing `updateQuestionBankSheet` / `deleteQuestionBankItems`).
- **Export CSV** on Users, Exercises, Question bank, Payments and Vouchers
  (`ExportCsvButton`, `core/utils/csv_export.dart`): exports what the table
  shows after filters and sort, UTF-8 with BOM so Excel shows Chinese,
  file `<table>_<date>.csv`. Off web the CSV is copied to the clipboard.
- **Dashboard "Income / mo"** shows this month's paid invoices (Rp 0 when
  none, with the payment count) instead of "—"; its detail page lists the
  last twelve months (payments and totals). `core/utils/invoice_utils.dart`
  holds the month maths; the Financial summary section reuses the same
  invoices stream instead of opening its own.
- Shared `ExerciseCategoryChip` (moved out of the bank screen).

**Why**
- Owner asked for a precise admin page; these were the six recommendations
  they approved on 2026-11-10.

**For review**
- `flutter analyze` 0 errors / 0 warnings (18 infos, unchanged);
  `flutter test` 60 pass (4 new: CSV quoting, income by month).
- Checked on the emulator as admin: Income card and detail, Users bulk
  "Set HSK level" on two students, student page with Payments and
  Attendance, Exercises table with Type / Due and Publish ↔ Set to draft,
  bank bulk bar and "New exercise (2 worksheets)" opening the form, CSV
  download anchors firing for users and question bank (the in-app browser
  swallows downloads, so the files themselves were not opened).
- Bulk delete removes exercises / worksheets for good after a confirm
  dialog; past results stay.
- Deployed to hosting 2026-11-11 00:xx Jakarta (`scripts/deploy_web.sh
  --web-only`); live `main.dart.js` checksum matches the build. Release
  v0.1.10. From this deploy on, Claude deploys hosting after every push
  (owner decision, recorded in `CLAUDE.md`).

---

## 2026-11-10 (evening) — Claude: assets no longer cached after a deploy; bank picker with filters, edit and scan

**What changed**
- **Stale icon font after deploy.** Firebase Hosting served `assets/**`
  with `max-age=3600`, so right after a deploy the browser kept the old
  `MaterialIcons-Regular.otf` (without the new sun/moon/devices glyphs)
  next to the new app: the Appearance icons were blank. `firebase.json`
  now sends `Cache-Control: no-cache` for `/assets/**` (revalidated with
  the ETag, so unchanged files still cost a 304, not a download).
- **Add from the question bank** (exercise form): the same filter bar as
  the bank (search + Type of exercise + Question type + Level, shared
  `QuestionBankFilterBar` / `QuestionBankFilter` in
  `question_bank_filters.dart`), a pencil per row that opens the worksheet
  page (or the question editor) and returns to the picker, a **Scan
  worksheet** button that imports a sheet into the bank and ticks it, and
  the picker now watches the bank so edits show at once. Rows show the type
  of exercise.
- Theme switch label "Device / Perangkat" → "System / Sistem" (the long
  word wrapped inside the menu).

**For review**
- `flutter analyze` 0 errors / 0 warnings; `flutter test` 56 pass.
- Checked on the emulator: picker filters to Exam, pencil opens the sheet,
  back returns to the picker with the filter kept.
- The header fix needs one more hosting deploy to take effect; the icons
  also appear by themselves once the hour-old cache expires.

---

## 2026-11-10 (later) — Claude: Appearance menu in the header, text size, Type of exercise, exercises table

**What changed**
- **Appearance menu in the top bar** (sun / moon icon left of the bell, on
  every shell: desktop header, tablet row, mobile app bar). Panel with the
  Light · Dark · Device switch and a **Text size** slider (Normal · Big ·
  Bigger = 1.12 / 1.28 / 1.45 text scale; saved under `app_text_size`).
  `AppTextSize` in `theme_controller.dart`; `app.dart` feeds the scale to the
  `TextScaler`. The Profile / Account pages also show a Text size row.
- **Type of exercise on bank worksheets:** `ExerciseCategory` (Exercise ·
  Quiz · Exam · HSK Simulation, `lib/models/exercise_category.dart`) stored
  as `category` on every bank question (missing = Exercise). Set in the
  import review (default Exercise), the Edit worksheet dialog and the
  question editor; shown as a tinted chip column in the bank, with a filter.
  The **Tags** column and the tags input are gone (tag data stays; the
  sheet-code-in-tags fallback still works).
- **Question bank rows:** labelled **Edit** and **Delete** buttons in an
  Actions column (Edit opens the worksheet page, or the editor for a single
  question); the mobile card has the same two buttons.
- **Exercises tab is a table** (`AppDataTable`): Exercise (title + contents),
  Level, Skill, Students (assigned), Done (x/y, click opens the progress
  dialog), Status, Actions (Assign · Edit · Delete). Toolbar: search, Level
  and Skill dropdowns, Question bank, New exercise. The **Quizzes** and
  **Levels** buttons are gone from this tab (their routes still exist).
  Cards remain below the mobile breakpoint.

**Why**
- Owner feedback on the dark-mode build: the toggle was hard to find; the
  exercise cards looked unprofessional; the bank needed Edit in the row and
  bigger buttons; Quizzes/Levels are not wanted; text should be adjustable.

**For review**
- `flutter analyze` 0 errors / 0 warnings; `flutter test` 56 pass.
- Checked on the emulator (admin, dark): Appearance menu opens, slider to
  Bigger scales the whole page live and back; Exercises table at 1500 px;
  bank table with the new columns; Edit worksheet → Type of exercise = Exam
  shows as a chip in the list.
- At 1.45 the header gets tight on narrow windows; tables scroll sideways.
- Deployed by the owner the same day (hosting only, 54 files); live bundle
  checked for the new strings. Release v0.1.9 covers the dark mode, the
  worksheet editor and this entry.

---

## 2026-11-10 — Claude: dark mode; worksheet editor in the bank; New exercise on the empty tab

**What changed**
- **Dark mode** (owner: "my eyes hurt"). `lib/core/theme/app_theme.dart`
  now holds two `AppPalette`s (light, dark). `AppColors` keeps every name
  the screens use but reads them from the palette that is on, so the ~1,100
  call sites did not change except for dropping `const` where the compiler
  demanded it. `ThemeController` (`lib/services/theme_controller.dart`,
  saved under `app_theme` as `light` / `dark` / `system`, default follows the
  device) swaps the palette and `app.dart` remounts the page tree under a
  key so every screen repaints; `theme` / `darkTheme` / `themeMode` are set
  on `MaterialApp`. Toggle **Appearance: Light · Dark · Device**
  (`lib/core/widgets/theme_toggle.dart`, Indonesian strings included) on the
  admin Account, teacher Profile, student Profile and parent Profile pages.
  The public landing page stays light.
- **Worksheet editor in the question bank** (owner: edit "not just the
  name, also the type, level, and question"). Worksheet page: **Edit
  worksheet** dialog (title, type, level, skill; applies to every question,
  the code stays), **Add question** (prefilled from the sheet, goes last),
  move up / down, an edit pencil per row. New `question_bank_editor.dart`
  replaces the old editor: fields follow the type (choices with add/remove,
  shared word bank with a correct-answer picker and blank number, sentence
  parts, pinyin hint with accepted answers, picture keyword); saving a word
  bank copies it to the sheet's other questions.
  `FirestoreService.updateQuestionBankSheet` (replaces
  `renameQuestionBankSheet`) and `reorderQuestionBankSheet`.
- **Matching questions keep their word bank.** `ExerciseQuestion.toMap` /
  `fromMap` dropped `options` for the matching type, so a matching worksheet
  in the bank played with no choices. Fixed in `lib/models/exercise.dart`.
- **Exercises tab, empty state:** the button row and a **New exercise**
  button now show when there are no exercises yet (`EmptyState.action`).

**Why**
- Owner test round on v0.1.8: Activate, assignment and the language switch
  worked; New exercise was missing on the empty tab; the bank needed a real
  editor; the light screen hurt the owner's eyes.

**For review**
- `flutter analyze`: 0 errors, 0 warnings, 18 infos (down from 39:
  `dart fix` re-added `const` where it is still valid). `flutter test`:
  56 pass (3 new for the theme controller).
- Checked on the emulator: dark mode on the admin dashboard, Users table,
  question bank, worksheet page, editor, Account; live switch Light ↔ Dark
  from Account; student Home, Lessons, package play (server check) and
  Profile in dark; "Tampilan · Terang / Gelap / Perangkat" in Indonesian.
  Worksheet: moved a question and back, changed the sheet level (all
  questions follow), added a fill-in-the-blank question with answer B,
  removed it again.
- Not re-checked by hand: teacher screens, Classes/Vouchers/Payments/
  Reports tabs, parent screens in dark. They use the same `AppColors`
  names, so they follow the palette; a spot may still look off (white
  text on a light tint, say). Report it and it is a one-line palette fix.
- Hard-coded `Colors.white` stays only as text on primary-coloured buttons
  and in the auth brand panel; the snackbar uses a dark grey in dark mode.
- Deploy: hosting only (`scripts/deploy_web.sh --web-only`); no functions
  or rules changed.

---

## 2026-11-09 (night) — Claude: exercises are bank packages with server scoring; ID/EN switch; delete account

**What changed**
- **Exercise = package from the question bank.** New exercises hold
  `bankSheets` (worksheet codes) and `bankQuestionIds`; no questions of
  their own (`Exercise.isPackage`). Admin form
  `exercise_package_form_screen.dart` (title, level, skill, instructions,
  published, contents picked from the bank, reorder, "Save and assign").
  Editing a bank worksheet changes every exercise that uses it. Older
  exercises keep their embedded questions and the old editor.
- **Students see only assigned exercises** (`watchAvailableExercisesForStudent`
  now reads `exercise_assignments`; level no longer opens anything).
  Assign dialog `exercise_assign_dialog.dart` (search, level filter, due
  date, untick to unassign) on every exercise card and after saving a
  package. Worksheet page: **Rename** and **Assign this worksheet** (makes
  or reuses a one-sheet package).
- **Answer keys never reach the student for packages.** Cloud Functions
  `startExercise` (questions stripped, compose parts shuffled),
  `checkExerciseAnswer`, `finishExercise` (writes `exercise_results`,
  `scoredBy: server`), with pure helpers in `functions/exercise_play.js`
  (`node functions/test_exercise_play.js` checks them). Flutter side:
  `ExercisePlayService` / `ExercisePlaySession` (server for packages, local
  for legacy); `exercise_screen.dart` rewritten on top of it: question type
  per question, so a package can mix types.
- **Scan worksheet** (Exercises top bar) now imports into the bank and opens
  a new package with that sheet.
- **Delete account** (admin Users → trash icon): callable
  `deleteUserAccount` removes the Auth login, profile, progress,
  assignments (and link codes for teachers), writes an audit log. Admins
  cannot delete themselves.
- **Indonesian / English switch** (thesis Phase 1): `flutter_localizations`,
  ARB files in `lib/l10n/` (189 keys), `LocaleController` (shared_preferences
  `app_locale`, default from the browser language), toggle on login/register
  and in the student and parent Profile tabs. Auth, student and parent
  screens translated; admin/teacher stay English; `intl` bumped to 0.20.2.

**Verified (emulator, with the functions emulator)**
- Admin: load sample sheets → New exercise → add 210001-RDG + 300001-KLM →
  Save and assign → Bryan (student2) assigned; cards show "Assigned to N".
- Student (Bryan) opens the package: 20 questions served by
  `startExercise` without keys (checked the response body: no
  `correctIndex`, compose parts shuffled); "Check answer" → "Correct!"
  from `checkExerciseAnswer`. ID/EN toggle on the login page switches the
  copy. Analyzer 39 infos, 0 warnings, 0 errors; 53 tests pass.
- Follow-up fixes in the same session: student exercise card shows
  "2 worksheets" instead of "0 questions" for a package
  (`Exercise.contentsLabel`); Exercises tab creates its streams once (no
  flicker); package form fills the title after the frame, not during build.

**For review / deploy**
- Needs **functions** and **hosting**: `firebase deploy --only functions
  --project chinese-tracker` then `scripts/deploy_web.sh --web-only`. No
  rules change (students still cannot read `question_bank`; the function
  reads it).
- Functions deployed by the owner on 2026-11-09 (4 created, 10 updated);
  hosting deployed the same evening (live bundle checked). Release v0.1.8.

---

## 2026-11-09 (evening) — Claude: guard against a live bundle on the local dev server

**What changed**
- `lib/app.dart`: a bundle without `USE_EMULATORS` that is served from
  `localhost` / `127.0.0.1` shows a brown **LIVE DATA** ribbon (the emulator
  bundle keeps its red **EMULATOR** ribbon).
- `scripts/run_emulator_web.sh` (new): builds the emulator bundle into
  `build/web-emulator` and serves it on :5181 with `npx serve -s`.
  `CLAUDE.md` says to use it.

**Why**
- Incident: Claude's emulator dev server (`flutter run -d web-server`,
  serving `build/web`) kept running while the owner ran
  `scripts/deploy_web.sh`, which rebuilt `build/web` with the live config.
  The next sign-ins on localhost:5181 (student1@ / student2@test
  .chinesetracker, the shared test password) therefore hit the **live**
  project. Nothing was written (a student login only reads), the session
  was cleared and the server stopped, but it broke the "never sign in to
  live" rule and cost an hour of confusion. Two guards now make the state
  visible and keep the two bundles in separate folders.

**For review**
- Hosting deploy picks up the banner change whenever the next deploy
  happens; nothing urgent.

---

## 2026-11-09 (later) — Claude: bank grouped by worksheet, Kai font, table lines, difficulty removed

**What changed**
- **Question bank lists worksheets, not loose questions.** A scanned sheet
  is one row (printed title, code, type, level, question count, tags, used);
  opening it shows its questions in sheet order with the stored answer, each
  editable or removable, plus *Delete worksheet*. Questions typed or pasted
  on their own stay single rows. New fields on `question_bank` items:
  `sheetCode`, `sheetTitle`, `sheetIndex`; older items are grouped by their
  code tag (`QuestionBankItem.sheetKey`), so nothing needs migrating.
  `QuestionBankSheet.group` does the grouping (`question_bank_item.dart`);
  `QuestionBankSheetScreen` is the detail page.
- **Check before adding** names the worksheet, adds it with one button
  ("Add worksheet (7 questions)") and, when the same code is already in the
  bank, offers *Replace it* (default, deletes the old copy first) or *Keep
  both*. The level picker is hidden when a batch mixes levels (loading the
  sample set used to stamp all 10 sheets with one level: fixed).
- **Exercise form → From bank** groups the picker by worksheet; ticking the
  worksheet header selects all its questions.
- **Chinese font = Kai style** across the app: LXGW WenKai (OFL 1.1,
  `assets/fonts/LICENSE-LXGWWenKai-OFL.txt`), Regular + Medium (as bold),
  subset to GB2312 + Latin/pinyin/punctuation (~3.5 MB each) and declared in
  `pubspec.yaml`. The theme's CJK fallback moved from Noto Sans SC (runtime
  download) to this family; report PDFs keep Noto Sans SC.
- **Bigger question text:** `AppTextStyles.question` (18 px, 1.5 line
  height, Kai fallback) and `questionDetail` (15 px) used by the bank list
  and worksheet page, Check before adding, the scan review preview and
  extracted text, the exercise form's prompt/option/segment fields, and the
  student exercise/quiz options, compose chips and passage (18–22 px).
- **Tables:** `AppDataTable` draws column separators and darker row lines
  (`AppColors.tableLine`), taller rows (14 px) and 14 px cell padding; fixed
  column widths now mean content width (padding added on top), so icon
  columns keep their room. Affects Users, Reports, Payments, Vouchers, bank.
- **Difficulty removed** from the bank (model field, filter, column, editor,
  paste import, review, picker); `question_difficulty.dart` deleted. Old
  documents keep a stray `difficulty` field that is ignored.
- Sample set JSON: every item has a `title` (the printed sheet title).
- Snackbar after a scan: "Added worksheet 310001-RDG (7 questions)".
- Tests: `question_bank_import_utils_test.dart` now 4 tests (sheet fields,
  sample-set titles and order, grouping with tag fallback); 53 pass.

**Why**
- Owner (2026-11-09): "I want it to become a complete file, not 7 different
  questions", bigger text in KaiTi, clearer table lines, remove difficulty,
  more spacing. KaiTi itself is a Microsoft font and cannot be shipped, so
  the owner chose LXGW WenKai (same Kai style, free).
- Verified on the emulator: sample set → 10 titled worksheets; scan of
  310001-RDG with the sheet already in the bank → Replace → 7 questions in
  order; picker adds a worksheet in one tick; Users table lines.

**For review**
- Hosting deploy only (`scripts/deploy_web.sh --web-only`). No rules or
  functions changes. First load after deploy downloads ~7 MB of font once.
  **Deployed by the owner on 2026-11-09** (54 files; font and new bank code
  checked on the live bundle).
- Emulator-only quirk seen twice: the first sign-in after a page reload
  lands on /complete-profile; signing in again works. Not seen on live.

---

## 2026-11-09 — Claude: import progress never closed from the bank; elapsed time + estimate; answer keys applied to known sheets

**What changed**
- **Bug fix, the real "stuck" cause:** `scanWorksheet` (question bank, quiz
  editor, Exercises → Scan worksheet) popped the progress dialog with
  `Navigator.of(context).pop()`. From a screen inside the admin shell that
  is the nested navigator, so the dialog on the root navigator stayed open
  at 88 % "Detecting question type…" for ever, with the review screen hidden
  behind it. It now pops and pushes on the root navigator
  (`worksheet_scan_flow.dart`). The exercise-form path already did this.
- **Progress dialog** (`worksheet_import_progress_dialog.dart`): shows
  elapsed time (`Elapsed 0:14`), a rough time left ("about 20 s left",
  "almost done") once there is enough progress to estimate from, a detail
  line of what is happening right now, and a footnote on expected times.
  `WorksheetImportStage` gained `detail`.
- **Progress detail wiring:** PDF reader reports "Opening the PDF", "Reading
  page 1 of 3", "Scanned page 2 of 3 · Recognising text 45 %". OCR
  (`worksheet_ocr.js` + `ocr_reader_web.dart`) forwards Tesseract's own
  phases (loading engine, downloading Chinese data ~15 MB, recognising) as
  progress instead of jumping 10 % → 100 %. The Tesseract worker now stays
  alive between pages and between scans (released after 5 idle minutes), so
  a multi-page scan loads the language data once.
- **Answer keys for the centre's sheets** (`worksheet_answer_keys.dart`):
  the sheets carry no key, so a scan used to store "A" for every choice and
  the scrambled order for every compose item. When the scanned sheet's code
  (`310001-RDG`) is in the bundled sample set, the review screen fills in
  the answers from it (choice by answer text, compose order, accepted hanzi,
  and the word bank for the connect-the-words sheet) and says so: "Answer
  key: 7 of 7 answers filled from the centre's sample set (310001-RDG)".
  Sheets without a key show a warning that answers default to A / sheet
  order and must be corrected in the bank. `WorksheetParseResult` gained
  `sheetCode` and `copyWith`; the review's final result no longer drops the
  title and skill.
- Normaliser strips private-use glyphs (Wingdings ➢ bullets came out as □).
- Question bank: compose items show their sentence instead of "(no
  prompt)"; search and sort use that text; imports are tagged with the sheet
  code; the dedupe key uses the content, so two compose imports no longer
  collide on an empty prompt. Skill comes from the sheet code (KLM/WRT →
  typing).
- Tests: `worksheet_answer_keys_test.dart` (6), `question_bank_import_utils_test.dart` (2); 51 pass.

**Why**
- Owner (2026-11-09): "the importing worksheet needs a timer, at least a
  prediction how long, it feels like it was stuck" and "upload some of these
  to the question bank, I want to see the final result". Verified on the
  emulator with the two PDFs the owner sent (310001-RDG, 300001-KLM): both
  import with correct answers.

**For review**
- Hosting deploy only (`scripts/deploy_web.sh --web-only`). No rules or
  functions changes. **Deployed by the owner on 2026-11-09** (release
  v0.1.7).
- `web/worksheet_ocr.js` changed: hard-refresh once after deploy if the old
  file is cached.

---

## 2026-11-05 — Claude: Question bank in the sidebar, Scan worksheet first, sample sheets bundled

**What changed**
- **Question bank** is an entry in the admin sidebar (between Exercises and
  Classes); it opens the bank page. Admin tab indices after it moved by one
  (`shell_route_utils.dart`, dashboard quick actions, notification tabs).
- **Scan worksheet** is the primary action on the admin Exercises tab (top
  bar button and mobile FAB): pick a file → review what the scanner found →
  the exercise form opens already filled in (title, level, type, questions,
  answers where the sheet had them). A **Blank exercise** link stays in the
  tools row for exercises built from the bank.
- **Sample question set bundled**: `assets/question_sets/contoh_latihan_soal.json`
  holds the centre's ten sheets (96 questions) scanned with the real parser
  and keyed by hand (compose sentences in the correct order, 对/错 keys,
  hanzi answers, word choices, exam answers). Question bank → ⋮ → **Load the
  centre's sample sheets** reviews and adds them, skipping duplicates.
  Pictures for the 看图写句子 keywords are added in the editor.

**Why**
- Owner: "the upload is still quite manual", "put the previous upload into
  the bank", "a separate place to access the question bank easily".

**For review**
- Hosting deploy only. The answer keys in the JSON are mine; the owner should
  spot-check a few (ToF 3–6 are 错, HSK 5 exam 46–52 = C B D B A A C).

---

## 2026-10-29 — Claude: scanner reads all ten of the centre's worksheet forms

**What changed**
- `lib/core/utils/worksheet_text_normalizer.dart` (+ `pinyin_syllables.dart`):
  removes pinyin printed above the characters, re-joins the one-character
  lines, keeps `（gāng）` hints, splits `… answers. 1. 妈妈…`, drops ➢ bullets.
- `question_import_utils.dart` now also recognises: ★ true/false, inline
  `A … B … C …` options and `A xxx` option lines, `46-48.` passages with
  numbered gaps, several word lists per sheet (each blank gets its group's
  words as choices), **type the hanzi** (pinyin hint) and **picture +
  keyword** sheets, gaps drawn as lines on fill-in sheets, the centre's file
  code (`320001-WRT` → HSK 3, typing) and the sheet heading as title.
- Two new playable types: `type_hanzi` (student types the character; exact
  match against the admin's accepted answers) and `picture_sentence` (keyword
  + optional picture uploaded in the editor; the sentence must use the
  keyword). Player, exercise form (cards, import, save) and bank import
  support them. Multiple-choice cards now take any number of options.
- Tests: `test/worksheet_fixtures_test.dart` runs the ten real worksheet
  texts (`test/fixtures/worksheets/`); 43 tests pass. Results per sheet in
  `docs/WORKSHEET_FORMS.md`.

**Why**
- Owner: "implement the scanner for all these exercise types; I want to make
  exercises just from uploading."

**For review**
- Hosting deploy only.
- Limits: answer keys are not on the sheets (admin sets them after import);
  the vocabulary-matching sheet's two columns are drawings, so only its
  sentences are read; pictures are not cut out of the PDF (add them in the
  editor); the scanned exam page needs the on-device OCR, checked with a
  transcription, not the real scan.

---

## 2026-10-29 — Claude: exercise form is upload-only; site address easystudy.web.app

**What changed**
- **Exercise form**: no blank question to type into and no **Add question**
  button. Questions come from **Import from worksheet** (scanner) or **From
  bank**; imported questions stay editable so OCR mistakes can be fixed.
  The matching / fill-in-the-blank editor keeps its **Add prompt** for a
  missed line.
- **Hosting**: a move to `easystudy.web.app` was prepared and then reverted
  the same day; the owner keeps https://chinese-tracker.web.app.
- Owner's sample worksheets (`CONTOH LATIHAN SOAL.zip`, 10 PDFs) were run
  through the app's PDF reader + scanner; recognition results and the forms
  to build are listed in `docs/WORKSHEET_FORMS.md` (pending the owner's
  confirmation before implementation).

**Why**
- Owner: "new questions only by upload", "change the web.app name to
  easystudy.web.app", "check this zip and list what you recognise".

**For review**
- Hosting deploy only (after creating the site). No rules or functions.

---

## 2026-10-27 — Claude: Cloud Functions on Node 22

**What changed**
- `functions/package.json`: `engines.node` 20 → **22**; `firebase-functions`
  5.1 → 7.4, `firebase-admin` 12.7 → 14.5, `@google-cloud/firestore` 7 → 9.
  No code changes were needed (all imports are the explicit v2 modules).
  `node --check` and a local `require()` of `index.js` list all 10 functions.

**Why**
- The deploy on 2026-10-27 warned that the Node.js 20 runtime is
  decommissioned on **2026-10-30**; after that date functions cannot be
  deployed without this upgrade.

**For review**
- Redeploy: `firebase deploy --only functions --project chinese-tracker --force`.
  Each function is recreated on the Node 22 runtime; a few seconds of cold
  start on first call afterwards.

---

## 2026-10-27 — Claude: payments ↔ vouchers linked, Price list tab

**What changed**
- **Price list** (`/admin/price-list`, button on Payments and a card in
  Settings): the rows a payment can be for — name, price, what it gives
  (N class sessions, book, registration, other) — plus voucher validity days.
  Stored as `settings/pricing.items[]` (`PriceItem`); the four legacy fields
  are still written and read as a fallback. Defaults = the flyer.
  `functions/index.js` `loadPricing()` / `findPriceItem()` read the same list,
  so the charged amount is always the list price.
- **Every voucher belongs to a payment.** `student_class_terms.sourceInvoiceId`
  links a term to its invoice (the Midtrans webhook already wrote it).
  - Admin → Vouchers → **New voucher** requires picking the student's paid or
    pending session invoice (or **Record a cash / transfer payment** right
    there); package size comes from the payment.
  - Teacher **Add term** on a student page still works and now also records
    a **pending** cash/transfer invoice linked to that term (`classTermId`),
    so the admin sees it under Payments.
  - Vouchers tab: **Payment** column (Paid · date / Pending payment /
    No payment) with filter chips; term cards on the student page show the
    same line.
- **Payments tab**: Create invoice picks an item from the Price list and a
  method: **Cash / transfer** (pending manual invoice, written by the client;
  rules allow staff to create `status: pending, paymentMethod: manual` only)
  or **Online link** (Midtrans via `createInvoice`, now taking `priceItemId`
  and an optional `classTermId`). Pending invoices have a menu: **Mark as
  paid (cash / transfer)** → new callable `markInvoicePaid` (admin only;
  one transaction: flips to paid, then credits via the shared
  `creditPaidInvoice()`: marks the linked term paid or opens a new voucher;
  book/registration credit nothing; notifies + audit) and **Delete pending
  invoice** (admin, manual only; rules allow delete of pending only).
  Method column, Overdue pill.
- **Admin dashboard**: Financial summary now shows Revenue this month,
  **Pending payments** (count + Rp) with the oldest five to chase, and
  **Vouchers without payment** (active terms with no invoice: the old ones),
  each tapping through to Payments / Vouchers.
- Student Payments: a manual pending invoice says "Pay at the centre by cash
  or bank transfer" instead of a Pay now button.
- Rules: `student_class_terms.packageSize` any positive int (was 8/16) so a
  price-list row like a trial class can become a voucher; rules tests +3
  (invoices) → 27 total, 26 pass, 1 skipped. Flutter tests +3
  (`pricing_settings_test.dart`) → 33. Seed writes the items.

**Why**
- Owner: "connect payment and voucher; a voucher needs a payment; a separate
  tab with the list of things a payment can be for; teachers can add a term
  but admin must see a pending payment; old vouchers show as pending on the
  dashboard."

**For review**
- Deploy needs **functions** (`createInvoice`, `markInvoicePaid`,
  `midtransNotification`), **rules** and **hosting**. `markInvoicePaid`
  cannot run on the emulator (no functions emulator), so the cash path was
  checked on the live site by the owner.
- `createInvoice` still accepts the old `item` / `packageSize` arguments.

---

## 2026-10-27 — Claude: scanner-first question bank, quiz scan, tidier Reports

**What changed**
- **Question bank**: the main button is now **Scan worksheet** (upload a PDF,
  Word file or photo; the scanner detects each question's type and answer).
  Before anything is added, a **Check before adding** screen lists every
  detected question with its type chip and the answer the scanner read;
  untick wrong ones, set HSK level and difficulty for the batch, then add.
  Typing a question by hand moved to a **Type a question** button; paste and
  "Import from exercises" stay in the ⋮ menu. Fill-in-the-blank questions
  keep their word bank in the bank item (`options`), and pulling one into an
  empty fill-in-the-blank exercise fills the exercise's word bank.
  Shared scan flow: `lib/features/teacher/worksheet_scan_flow.dart`;
  review screen: `lib/features/question_bank/question_bank_import_review.dart`.
- **Quiz editor**: new **Scan worksheet** button next to **From bank**; the
  scanner's multiple-choice questions (incl. true/false and listening forms)
  are added to the quiz with their answers for the admin to check before
  saving.
- **Admin → Reports** redesigned: four sections (Students, Classes &
  teachers, Money, Platform exports), one uniform tile per report (number,
  title, one-line description, three figures, PDF button), two columns on
  wide screens. (`ExportReportCard` stays for the teacher cohort exports.)

**Why**
- Owner's second review: "New question should just upload to the scanner",
  "the report looks messy", "upload a quiz and check it".

**For review**
- Hosting deploy only.

---

## 2026-10-27 — Claude: worksheet scanner detects the exercise form

**What changed**
- `QuestionImportUtils.parseWorksheet` (`lib/core/utils/question_import_utils.dart`)
  now recognises, besides multiple choice / compose / matching:
  **R1 fill in the blank** (blanks + word bank → `reading_cloze`),
  **R3 reading comprehension** (passage + A–D → multiple choice with
  `passage`), **R4 order the sentences** (lettered sentences + optional
  answer key → compose sentences), **true/false** (√/× marks → 对/错 options)
  and **L3 listening** (listening type, audio attached later). The detection
  summary names the form and what still needs a hand (unmarked blanks,
  statements without √/×, groups without a key). Full table in
  `docs/WORKSHEET_IMPORT.md`.
- **Fill in the blank is now playable and editable**: `reading_cloze` reuses
  the matching data (shared bank + one prompt per blank), so the form shows
  the A–F bank editor and the student screen plays it like matching
  ("Blank 1 of 5", "Choose the word for the blank").
- **Reading passage** field on the exercise form (multiple choice, listening,
  fill in the blank); saved as `passage` and shown in a card above every
  question in the student screen. `createExercise` / `updateExercise` take
  `passage`.
- Tests: `test/worksheet_forms_detection_test.dart` (7 cases, incl. a guard
  that per-question A–C options are not mistaken for a matching bank).
  38 tests pass.

**Why**
- Owner's admin review item 2: upload a PDF and let the scanner determine
  what kind of exercise it is.

**For review**
- No rules or function changes; hosting deploy only.
- Still not detected: typing forms (T1–T3 pinyin/hanzi) and picture
  exercises (images are not extracted from PDFs). Listening worksheets
  import their questions but the form has no audio upload yet.

---

## 2026-10-27 — Claude: Classes calendar, Levels bundles, 8 admin reports

**What changed**
- **Classes tab is a calendar** (teacher and admin, `teacher_attendance_tab.dart`):
  month/week `TableCalendar`, dots per day (teal = open, grey = concluded),
  tap a day to see its classes and **New class this day** (pre-filled date via
  `session/new?date=yyyy-MM-dd`). The Active / History lists are gone; the
  same class card and Conclude dialog are reused.
- **Levels** (`exercise_levels` collection, `ExerciseLevel` model): a named
  bundle of published exercises assigned to a group of students. Saving a
  level materialises one `exercise_assignments` doc per (exercise, student),
  tagged `levelId`; editing the level adds/removes those docs for everyone
  in it, deleting the level removes them. Student views, stats and reports
  are unchanged because they already read `exercise_assignments`.
  Screens: Exercises → **Levels** (list, delete) and the editor (name, HSK
  filter, searchable exercise/student checklists with "Select all shown").
  Staff only (rules: `exercise_levels` read/write for teacher + admin;
  rules tests +2, 24 total: 23 pass, 1 skipped).
- **Admin → Reports**: eight new operational reports, each a card with live
  numbers and a PDF export (`admin_ops_report_service.dart` pure
  calculations, `admin_ops_reports_pdf.dart` layouts, unit tests
  `test/admin_ops_report_service_test.dart`, 8 cases):
  1. Attendance per student per month (Hadir/Izin/Alpa, present %).
  2. Term balance alerts (≤2 sessions, expiring ≤7 days, expired with balance).
  3. Revenue per month by item (8/16 sessions, book) + unpaid and overdue invoices.
  4. New students per month + retention (active = term with sessions left or a
     class in the last 30 days; retention over students who joined 60+ days ago).
  5. Class fill rate (seats taken / capacity, per month and per class).
  6. Teacher recap per month (scheduled, concluded, hours, students, attendance %).
  7. Student progress per HSK level (assigned, done, best-score average, no activity).
  8. Overdue homework per teacher (student's teacher; most overdue first).
  The four older exports stay below as 9–12. PDFs use the Noto Sans SC theme so
  Chinese names render. `formatRupiah` helper in `core/utils/money_format.dart`.
- Shell titles: Levels / New level / Edit level; levels routes highlight the
  Exercises tab.
- Sign-in race guard: `AuthService.isProfileLoading` is true between
  `signInWithEmailAndPassword` and the profile read; the router no longer
  redirects to `/complete-profile` during that window (seen once on the
  emulator with the saved-account button in a release build).
- Class form: Mode / Room / Registration fields hidden (one location, no
  rooms yet); existing values are kept on save.

**Why**
- Owner's admin review items 3, 4 and 5 (Levels, richer reports, calendar
  instead of Active/History).

**For review**
- Deploy needs rules + hosting (`firebase deploy --only firestore:rules` and
  `scripts/deploy_web.sh`). No function changes in this entry.
- Levels write up to (exercises × students) assignment docs in 400-doc
  batches; a level with 20 exercises × 30 students = 600 writes, fine for
  the centre's size.
- Attendance report counts a concluded class with no Hadir/Izin/Alpa mark as
  Alpa (pre-feature data); open classes are skipped.

---

## 2026-10-27 — Claude: editable prices (`settings/pricing`)

**What changed**
- New `settings/pricing` document (`PricingSettings` model): 8-session,
  16-session, HSK book, registration (display only) and term validity days.
  Defaults = the course flyer: Rp 2.450.000 / 3.950.000 / 250.000 / 100.000,
  60 days. Public read (landing page), admin write (`firestore.rules`).
- Admin **Settings → Prices** card edits it (`org_settings_screen.dart`).
- `functions/index.js`: `createInvoice` and the webhook read the document
  (`loadPricing()`); hard-coded `PACKAGE_PRICES` / `BOOK_PRICE` /
  `TERM_VALID_DAYS = 90` removed. Term validity is now 60 days by default.
- Admin Create invoice dropdown and the landing Prices section show the live
  values. `AppConstants.packagePricesIdr` is a fallback only.
- Rules tests: +3 (22 total, 21 pass, 1 skipped). Seed writes the doc.

**Why**
- Owner: prices must be editable by admin, and the old Rp 800k / 1.5M were
  wrong.

**For review**
- Deploy needs rules + all functions + hosting.

---

## 2026-10-27 — Claude: owner's admin review (review_web.pdf), 5 items

**What changed**
1. Create user → Ortu: the **Linked children** list has a search box (name,
   email, HSK level) and shows how many are selected
   (`admin_create_user_screen.dart`, `_SearchableStudentList`).
2. Admin **Edit user** for a student now embeds the same **term editor** the
   teacher has (add term, edit sessions and deadline, delete):
   `StudentClassTermSection(allowManage: true)` in `admin_edit_user_screen.dart`.
3. **Vouchers** tab explains what a voucher is (a student's paid 8/16-session
   term with a deadline, same as "Term packages" on the student page); column
   renamed "Voucher code".
4. **HSK materials & book** invoice item (Rp 250.000, no sessions credited):
   `functions/index.js` (`item: "book"`, `BOOK_PRICE`, webhook skips term
   creation, notifications/audit wording), `Invoice.item/itemLabel`,
   `PaymentService.createInvoice(item:)`, admin Create invoice dropdown.
5. **Conclude class** now opens an attendance dialog
   (`core/widgets/conclude_class_dialog.dart`): each joined student is Hadir /
   Izin / Alpa. Hadir and Alpa charge 1 session; **Izin is not charged**.
   `concludeClassSession(sessionId, statuses:)` writes `attendanceStatus`
   (`hadir|izin|alpa`; legacy `present|absent` normalised) and reports
   "N charged, M excused". Used by the Classes tab and the class detail page.

**Why**
- Owner review of the admin account (`review_web.pdf`, 27 Oct).

**For review**
- Verified on the emulator: conclude with 1 Izin → "4 charged, 1 excused".
- Functions redeployed (book item). Package prices are still the old
  Rp 800k / 1.5M (flyer: Rp 2.45M / 3.95M); owner has not asked to change them.

---

## 2026-10-20 — Claude: Android APK download, clearer link-code errors (owner test results)

**What changed**
- `scripts/deploy_web.sh`: builds web with `ANDROID_APK_URL`, copies the
  release APK to `build/web/downloads/easy-study.apk` and deploys hosting.
  **Use it for every hosting deploy**; a bare deploy drops the APK.
- Android release APK built on this Mac (JDK 21 via `flutter config
  --jdk-dir`, release keystore from `android/key.properties`). ~98 MB universal.
  **Not published yet:** Hosting on the free plan rejected it ("Executable
  files are forbidden on the Spark billing plan"). `deploy_web.sh --web-only`
  deploys without it until billing is enabled.
- Link-code and child-code checks now say "couldn't check right now, try again
  or contact the centre" when the Cloud Function returns internal/unavailable,
  instead of showing "internal".

**Why**
- Owner's test run: PUB-05 failed (no Android download), PUB-09 failed with an
  "internal" error. The error is the project's **disabled billing**: the live
  `resolveLinkCode` function answers HTTP 503 and its log says "billing is
  disabled for this project". Student registration, parent linking, invoices
  and the Midtrans webhook are all down until billing is re-enabled.

**Later the same day: billing re-enabled (Blaze)**
- All 9 Cloud Functions redeployed (includes the 17 Oct changes: link-code
  owner check, `userId: ''` on broadcasts). Website redeployed with the
  Android APK at `/downloads/easy-study.apk` and the landing button wired to it.
- Backup: watch the 02:00 Jakarta `scheduledFirestoreExport` run.

**For review**
- No native iOS app: needs a full Xcode install and an Apple Developer
  account. Web app on the iPhone home screen works (owner confirmed).

---

## 2026-10-20 — Claude: Students table, class form trimmed, landing menu/scroll

**What changed**
- Teacher **Students** tab (`StudentRosterList` in `cohort_stats_widgets.dart`,
  also used by the dashboard stat detail): search box, HSK level filter chips,
  "N students · M need attention" summary, sortable table (student, level,
  this term, homework, quiz avg, sessions left pill, last active) on wide
  screens; one-row cards on phones.
- Class form: **Mode**, **Room / link** and **Registration state** fields
  removed from the UI. Existing values are preserved on save. Registration
  state was only ever a label shown on the class detail; the real switch is
  "Open for students to join" (`isOpen`). Thesis Phase 2 adds rooms and real
  session statuses.
- Landing: top menu in page order; menu clicks scroll sections to sit below
  the sticky bar; plan-card corners no longer painted over; hero 易 drawn as
  text (the cursive logo crop looked broken).
- Landing: **WhatsApp** button in the hero and a floating round button
  (bottom corner) that open `wa.me/6282333836362` with an Indonesian greeting.
  Number from the flyer; change `_whatsAppNumber` in `landing_screen.dart`.
- Landing is now **WhatsApp-first** (owner's decision): "Start learning" and
  "I'm a parent" removed from the hero; plan cards say "Ask on WhatsApp"; the
  bottom CTA is "WhatsApp us" + "Sign in". Self sign-up remains only via the
  top-bar "Sign up" button and `/register`.
- WhatsApp mark drawn with widgets (`_WhatsAppMark`: green bubble + tail +
  white handset); floating button is white with the mark. No icon font or
  asset needed, so it cannot render blank.

**For review**
- `SessionMode` / `RegistrationState` enums and the `room` field stay in the
  model for old documents.

---

## 2026-10-18 — Claude: landing fixes (back buttons, prices section, plan cards)

**What changed**
- Landing CTAs use `context.push` instead of `go`, so Register/Login have a
  page to go back to. Register and Login back arrows fall back to `/` when
  there is nothing to pop. Login now shows a back arrow.
- New **Prices** section from the centre's flyer: registration Rp 100.000;
  8 meetings (12 h) Rp 2.450.000; 16 meetings (24 h) Rp 3.950.000; both valid
  2 months; 1.5 h per meeting; 6–8 students; ages 13+; HSK materials and book
  Rp 250.000; open class times; Midtrans payment note. Plan cards replace the
  old term tickets. Nav link "Prices".
- Footer: address (Jl. Manyar Tirtomoyo 7/11, Surabaya), phone, Instagram.
- Auth brand panel uses the logo-with-tagline artwork.

**For review**
- **Price mismatch:** `functions/index.js` `PACKAGE_PRICES` still charges
  Rp 800.000 / 1.500.000 for 8/16 sessions, and `student_class_terms` use a
  90-day validity. The flyer says Rp 2.450.000 / 3.950.000 and 2 months.
  Align when Phase 4 (voucher packages) is built; until then, invoices created
  in the app use the old prices.

---

## 2026-10-18 — Claude: app design system ("A, calmer"), emulator mode, seed script

**What changed**
- `lib/core/theme/app_theme.dart` rewritten: brand teal primary, green
  secondary, yellow accent, warm off-white page, Lexend text, 12px radius
  buttons, themed chips/segmented buttons/tabs/snackbars. Legacy names
  `AppColors.navy` / `teal` now alias the brand colours so all ~360 call sites
  restyle without edits. Sidebar shows the full logo lockup.
- Emulator mode: `--dart-define=USE_EMULATORS=true` connects Auth, Firestore,
  Functions and Storage to the local emulators (`lib/main.dart`,
  `lib/core/constants/build_flags.dart`) and shows a red EMULATOR banner.
- `scripts/seed_emulator.py`: demo data for the emulator (1 admin, 4 teachers,
  30 students across HSK 1–6, 1 parent, terms, this week's sessions,
  attendance, lessons, quizzes, exercises, results, grades, invoices).
- Register subtitle: "as a student or parent".

**Why**
- Owner chose direction A for the landing and "A, calmer" inside. The emulator
  lets Claude sign in locally with demo accounts to see and redesign screens
  without touching live data, and is required by the thesis spec.

**For review / lessons**
- `flutter run -d web-server` serves whatever is already in `build/web` while
  it compiles. A stale production bundle was served once on the emulator port
  and the test admin login hit the live project for a few seconds (signed out
  immediately, nothing changed). Mitigations: the EMULATOR banner, and
  `rm -rf build/web` before an emulator run.
- Run order: `firebase emulators:start --only auth,firestore,storage --project chinese-tracker`
  → `python3 scripts/seed_emulator.py` → `flutter run ... --dart-define=USE_EMULATORS=true`.

---

## 2026-10-18 — Claude: landing page rebuilt in brand direction "A · Pensil"

**What changed**
- `lib/features/landing/landing_screen.dart` rewritten; `landing_brand.dart`
  added (brand yellow/teal/green/black from the logo, Lilita One display,
  Lexend body via google_fonts, flat "sticker" shadows).
- Sections: nav (logo, anchors), yellow hero with the logo calligraphy 易
  cropped from `mascot_writing.png`, pencil mascot and 你好 bubble; scallop
  edge (pencil tip); teal HSK ruler (HSK 1–6 word counts); **About Easy Study**
  (new: HSK-standard centre, exercises per level, past exam questions from the
  real test, face-to-face classes at the centre); features; roles + 8/16
  session tickets; get-the-app (web); CTA; black footer.
- Copy corrected per owner: classes are at the centre only (no "from home").
- Stock Unsplash photos and the YouTube block are no longer on the page
  (`landing_media.dart` and the embed widget remain for a future real video).

**Why**
- Owner found the old navy page plain and off-brand; chose direction A for the
  landing and "A, calmer" for the signed-in app (next: design system).

**For review**
- Verified locally at 1280px and 375px. `flutter analyze` 0 errors/warnings.
- Fonts load from Google Fonts at runtime (same as the rest of the app).

---

## 2026-10-17 — Claude: security fixes, emulator + rules tests, billing problem found

**What changed**
- Teacher self-registration closed (Register + Complete-profile screens, `selfUserCreateValid`). Admins create teachers.
- Deactivated accounts: rules helper `isActive()` strips role rights; app signs them out at sign-in and launch.
- `teacher_link_codes` / `teacher_link_state` writes now require `isTeacher()`; `resolveLinkCode` checks the owner is an active teacher.
- Notifications: two provable queries in `watchNotificationsForUser`; broadcasts stored with `userId: ''` (app model + functions). Parents see `all` broadcasts.
- `firebase.json`: emulators (auth 9099, firestore 8080, functions 5001, storage 9199, UI 4000).
- `rules-tests/`: 19 Firestore rules tests (`npm --prefix rules-tests run test:emulator`). 18 pass, 1 skipped (emulator evaluates broad queries against data, production refuses them). Needs Java: `brew install openjdk@21`, then `export PATH=/opt/homebrew/opt/openjdk@21/bin:$PATH`.
- `docs/THESIS_FEATURE_BACKLOG.md` (spec) and `docs/THESIS_FEATURE_AUDIT.md` (status table, defects, decisions).

**Deploy status**
- Rules + hosting: deploy attempted 2026-10-17 (check `firebase hosting` release list / rules in console).
- **Functions NOT deployed: Secret Manager returned 403 "requires billing to be enabled"** → the project appears to have lost its Blaze/billing link. This also explains `scheduledFirestoreExport` PERMISSION_DENIED since 13 Oct. Owner must re-enable billing in the Google Cloud console, then run `firebase deploy --only functions`.

**For review**
- Until functions redeploy, `resolveLinkCode` owner check and `userId: ''` on function-written broadcasts are not live; app-written broadcasts already use `''`.
- Test checklist item PUB-08 ("Register a new Guru") is now expected to show no Teacher option.

---

## 2026-10-16 — Claude: deep links, forgot password, landing media (not deployed yet)

**What changed**
- `lib/main.dart` + `pubspec.yaml`: `usePathUrlStrategy()` (adds `flutter_web_plugins`).
  Web addresses are now `/login`, not `/#/login`. Hosting already rewrites `**`
  to `index.html`. Old `/#/...` links open the app at `/`.
- `lib/core/router/app_router.dart`: while auth initialises, redirect to
  `/splash?from=<target>` and return to `from` afterwards (internal paths only),
  so deep links and browser refreshes keep their page.
- `lib/services/auth_service.dart` + `lib/features/auth/login_screen.dart`:
  "Forgot password?" under the manual sign-in form, using Firebase's
  `sendPasswordResetEmail` with a neutral confirmation message.
- `lib/features/landing/landing_media.dart` + `landing_screen.dart`: replaced
  3 Unsplash photo IDs that returned 404. The YouTube video (`sWqnIyquCbM`) is
  unavailable, so the ID is now empty and the section shows a photo until the
  centre provides its own video.
- `lib/core/constants/worksheet_import_platform.dart`: removed unused import
  (analyzer now 0 errors, 0 warnings).

**Why**
- Found while writing the full test checklist: broken landing photos and video,
  `/login` and `/register` links opening the home page, and no password reset.

**For review**
- Verified locally (release web build): `/login` and `/register` open directly,
  reset dialog appears, all landing photos load. Reset email itself not sent in
  testing. `flutter test` 7/7 pass.
- Needs `flutter build web` + `firebase deploy --only hosting` to go live.

---

## 2026-10-16 — Cursor chat history MD + Claude handoff

**What changed**
- Added `docs/archive/cursor/CURSOR_CHAT_HISTORY.md` — brief rundown + dated timeline of Cursor
  sessions (git/GitHub, Mac↔PC, Midtrans deferrals, handoff to Claude).
- Added `docs/CLAUDE_FULL_HANDOFF.md` — complete ownership brief (GitHub URL,
  Firebase/Midtrans config, done vs P0–P3, architecture, risks).
- Cross-linked from `SESSION_LOG.md` / `BACKLOG.md`.

**Why**
- User continues all work with Claude; chat UI does not sync — need durable MDs
  in the private GitHub repo including conversation context.

**For Claude to review**
- Start: `docs/CLAUDE_FULL_HANDOFF.md`; conversation context:
  `docs/archive/cursor/CURSOR_CHAT_HISTORY.md`.
- Code of record: https://github.com/lightningxian/chinese-tracker

---

## 2026-08-10 — PC handoff doc

**What changed**
- Added `docs/SESSION_LOG.md` — Mac ↔ PC agent brief (done work, backlog,
  config keys, rules, session log).
- `docs/BACKLOG.md`: pointer to the handoff at the top.

**Why**
- User runs Cursor on a PC with different tasks; chat history does not sync, so
  the repo needs a durable handoff file.

**For Claude to review**
- Keep handoff session log updated when priorities or live config change.

---

## 2026-08-05 — Push-notes rule + initial GitHub release

**What changed**
- `CLAUDE.md`: every commit/push must include an overall
  summary note (commit body + GitHub release/PR when meaningful). Future
  author preference: `Wilsin Kuonadi <wilsinkarimunwkk@gmail.com>` (first
  commit author left as-is; do not rewrite).
- GitHub release `v0.1.0-initial` on `lightningxian/chinese-tracker` documenting
  what the first push contained.

**Why**
- User wants every push to carry a plain-language overall note; first snapshot
  documented on GitHub rather than only in chat.

**For Claude to review**
- Release notes accuracy vs actual tree; rule scope is always-on.

---

## 2026-08-05 — Initial git commit + private GitHub remote

**What changed**
- `.gitignore`: added `node_modules/`, `.firebase/`, and `docs.zip`.
- Removed a stale `.git/index.lock` (dated 2026-07-17) that blocked staging.
- First commit of the full project (~441 files) as author Wilsin Karimun
  (`wilsinkarimunwkk@gmail.com`), without writing global `git config`.
- Created private GitHub repo under `lightningxian` and pushed `main`.

**Why**
- The project previously had zero commits and no remote — single point of failure
  on one local disk.

**For Claude to review**
- Confirm the private repo exists and `main` is the only branch.
- Confirm `.figma-import/` (design-reference Vite project) should stay tracked.
- Next priorities unchanged: Midtrans sandbox payment test, then security
  hardening (§4 in `docs/BACKLOG.md`).

---

## 2026-07-22 — Fix startup crash (fontSizeFactor assertion)

**What changed**
- `lib/core/theme/app_theme.dart`: removed `fontSizeFactor: 1.12` from
  `TextTheme.apply()` — it asserted when some Google Fonts styles had null
  `fontSize`.
- `lib/app.dart`: applies the same ~12% text scale via `TextScaler.linear(1.12)`
  in `MaterialApp.router` builder instead.
- Rebuilt and redeployed hosting.

**Why**
- App crashed on startup (`text_style.dart` assertion) blocking local dev and
  potentially causing a blank page on the live site.

**For Claude to review**
- Confirm `TextScaler.linear(1.12)` respects accessibility expectations vs the
  old `fontSizeFactor` approach; consider clamping if system text scale should
  compound.

---

## 2026-07-22 — Hosting redeploy + cache headers (site access fix)

**What changed**
- Rebuilt and deployed hosting with the new landing page bundle (was only local
  before — live site still served the pre-restyle build).
- `firebase.json`: `Cache-Control: no-cache` on `index.html`, `flutter_bootstrap.js`,
  `flutter_service_worker.js`, and `main.dart.js` so browser/PWA caches don't stick
  on old bundles after deploys.

**Why**
- User reported the website could not be accessed; live curl returned 200 but the
  landing restyle had never been deployed to hosting.

**For Claude to review**
- If users still see a blank page, have them hard-refresh or clear site data for
  `chinese-tracker.web.app` (Flutter service worker).

---

**What changed**
- `landing_screen.dart`: full restyle to match `docs/landing_mockup.html` — sticky
  nav (Features / For you), hero with preview card + background image, trust bar,
  6 feature cards, 4 roles (**Orang Tua** included), how-it-works steps, CTA,
  footer.
- `landing_media.dart` + `widgets/landing_youtube_embed*.dart`: Unsplash photos
  (classroom, study, calligraphy) and embedded YouTube showcase on web.
- `pubspec.yaml`: added `web` for iframe embed.
- `BACKLOG.md`: landing marked done; Midtrans sandbox test
  deferred.

**Why**
- User requested professional landing with internet photos/video; Midtrans test
  queued for later.

**For Claude to review**
- Eyeball landing at mobile (~360px) and desktop; confirm Unsplash/YouTube load
  on deployed hosting (needs `firebase deploy --only hosting` to go live).
- YouTube embed id `sWqnIyquCbM` — swap if a centre-specific promo video is preferred.

---

## 2026-07-22 — Deploy per BACKLOG.md §1

**What changed** (deploy)
- `npm install` in `functions/`, then `firebase deploy --only functions` — all
  9 functions updated (payment-integrity fixes + `@google-cloud/firestore` dep).
- `flutter build web --release` with `CONTENT_OWNER_ID` + `MIDTRANS_CLIENT_KEY`,
  then `firebase deploy --only hosting,storage` — live bundle includes question
  bank upgrade + `question_bank_media` storage rules.
- `flutter analyze` — 0 errors.
- Updated `docs/BACKLOG.md` (§1 + question bank marked done).

**Why**
- User asked to execute Claude's recommendations list top-down.

**For Claude to review**
- Manual sandbox payment test still outstanding (§2).
- Node 20 deprecation warning on functions deploy — plan upgrade before Oct 2026.

---

## 2026-07-22 — Question bank upgrade (all 4 phases)

**What changed**
- **Phase 1 — metadata + table:** `QuestionDifficulty` enum; `QuestionBankItem` gains
  `difficulty`, `usageCount`, `lastUsedAt`, `updatedAt`, `sourceExerciseId`.
  Bank list is now `AppDataTable` (Prompt/Type/Level/Difficulty/Tags/Used/Actions)
  with difficulty filter and client-side sort. Editor adds difficulty selector.
- **Phase 2 — bulk import:** `addQuestionBankItems` (batched writes) in
  `firestore_service.dart`. Worksheet import + paste import via
  `question_bank_bulk_import.dart` (reuses `WorksheetImportService` /
  `QuestionImportUtils`). Picker gets "Select all (filtered)"; `incrementQuestionBankUsage`
  on confirm.
- **Phase 3 — harvest:** `question_bank_harvest.dart` — "Import from exercises"
  flattens `watchAllExercises()`, dedupes by prompt+type, batch-inserts new ones.
- **Phase 4 — media + quizzes:** `audioUrl` on `ExerciseQuestion`; image/audio
  upload via `QuestionBankMediaService` → `question_bank_media/{ownerId}/…`;
  `storage.rules` updated. Minimal quiz authoring: `QuizListScreen` +
  `QuizEditorScreen` with "From bank" picker; `createQuiz`/`updateQuiz`/
  `watchQuizzesForTeacher`/`deleteQuiz`. Routes `/admin/quizzes` and
  `/teacher/quizzes`; entry from Exercises tab.

**Why**
- Ran `docs/CURSOR_QUESTION_BANK_UPGRADE_PROMPT.md` from Claude.

**For Claude to review**
- Deploy `storage.rules` for `question_bank_media` before testing uploads.
- Quiz model still uses `QuizQuestion` (MC-only) at runtime — bank items with
  image/audio map through on save; student `QuizScreen` does not yet render
  per-question media (future enhancement).
- `usageCount` bumps in picker confirm — exercise "From bank" path inherits this
  automatically (no double-count).

---

**What changed**
- `scripts/setup_nas_backup_gcp.sh`: one-shot Mac script — creates
  `gs://chinese-tracker-backups`, IAM for `scheduledFirestoreExport`, read-only
  `nas-backup` SA + `nas-backup-key.json`, and writes `scripts/nas/rclone.conf`
  with the project number.
- `scripts/nas/nas_backup_sync.sh`: Docker-based daily pull for UGOS (Firestore
  exports + Firebase Storage files → `/volume1/backups/easystudy/`).
- `docs/NAS_BACKUP_SETUP.md`: added Quick start (UGREEN UGOS) section.
- `.gitignore`: `nas-backup-key.json`.
- Installed `gcloud` CLI via Homebrew on the dev Mac (was missing).

**Why**
- User asked to connect backups to their UGREEN NAS.

**For Claude to review**
- GCP script not run yet — `gcloud auth login` required on the Mac first.
- Confirm gen2 runtime SA (`{projectNumber}-compute@developer.gserviceaccount.com`)
  is correct for `scheduledFirestoreExport` IAM; adjust if the function uses a
  custom SA in console.
- After setup: verify first export lands in GCS, then NAS sync copies locally.

---

**What was checked**
- Opened `https://chinese-tracker.web.app` in browser: landing loads with the
  restyled LinguaHub UI (hero, features, roles). Flutter `flutter-view` present.
- Navigated to `#/login`: AuthScaffold split-screen login renders ("Learn
  Chinese, the easy way.", email/password form after "Sign in with another
  email").
- Live `main.dart.js` size `5156546` matches the local rebuild; contains
  `CONTENT_OWNER_ID` uid; client-key literal tree-shaken as expected
  (`hasMidtransClientKey` constant-folded).

**Blocked**
- Admin login (`admin@test.chinesetracker`) was not completed — password fill
  in the live browser was rejected by the approval gate. So the invoices-screen
  "client key not configured" banner and Users/Payments tables were **not**
  visually confirmed while authenticated.

**For Claude to review**
- Owner can finish the authenticated half: sign in as admin → Payments →
  confirm no Midtrans warning → Users/Vouchers/Grades tables render.

---

## 2026-07-18 — Hosting rebuilt + redeployed (client key wired, fixes live)

**What changed** (deploy)
- Rebuilt web with
  `--dart-define=CONTENT_OWNER_ID=2orTXFeyAhSlxfTgIlcYgs6ZuCG2` and the Midtrans
  **sandbox** client key (`Mid-client-…`, no `SB-` prefix — matches Midtrans's
  current sandbox format), then `firebase deploy --only hosting` (50 files,
  release complete). Live site returns `200`.
- The live bundle now includes today's shared-`AppDataTable` fixes (Users /
  Payments / Vouchers / Grades display), the Storage-backed Materials/profile
  paths, and a non-empty `MIDTRANS_CLIENT_KEY` so Snap checkout can initialize.

**Why**
- Previous live bundle was from 2026-07-14 with no client key and stale UI.

**Verification done**
- `CONTENT_OWNER_ID` concern (Claude flagged it as a possible dead dev
  placeholder): **resolved** — signed in as admin and read
  `users/2orTXFeyAhSlxfTgIlcYgs6ZuCG2` from production Firestore; it **exists
  and is `role: teacher`** ("Test Teacher" / teacher@test.chinesetracker), i.e.
  the seeded content-owning teacher. Correct for the current sandbox/testing
  phase; swap to the real teacher uid when a production teacher is onboarded.
- Client-key-in-bundle: the literal `Mid-client-…` is intentionally **not**
  present in `main.dart.js`. It's only referenced via
  `AppConstants.hasMidtransClientKey` (`.isNotEmpty`), which dart2js
  constant-folds to `true`, so the string is tree-shaken. Checkout does **not**
  need the client key client-side: `createInvoice` (server, uses the secret
  server key) returns a Snap `redirectUrl`, and the app opens it via
  `launchUrl`. The client key only toggles the "not configured" admin warning.
- Live site returns `200`; served bundle references the freshly deployed
  `main.dart.js` (buildConfig hash present in `flutter_bootstrap.js`).

**For Claude to review**
- Confirm the reasoning that the public client key is unnecessary in-bundle for
  the redirect-based Snap flow (no client-side Snap.js embed) — if you intended
  an embedded Snap popup instead of a redirect, that path would need the key at
  runtime and a code change.
- Server key never leaves Functions secrets (unchanged).

---

## 2026-07-18 — Deploy status recheck (hosting rebuild still pending key)

**Current live state (verified)**
- Functions: 9/9 `v2` deployed and listed.
- Storage: rules deployed, bucket live (see entry below).
- Webhook `midtransNotification`: `GET=405`, `POST {}=400` (healthy).
- Hosting `https://chinese-tracker.web.app`: `200` — but still the
  **2026-07-14 bundle** (no `MIDTRANS_CLIENT_KEY`, and missing today's
  table/display + Storage-dependent fixes).

**Blocked on owner input**
- Hosting rebuild is queued but waiting on the **Midtrans sandbox client key**
  (`SB-Mid-client-…`). Decided `CONTENT_OWNER_ID=2orTXFeyAhSlxfTgIlcYgs6ZuCG2`
  (per user). Planned command:
  `flutter build web --release --dart-define=CONTENT_OWNER_ID=2orTXFeyAhSlxfTgIlcYgs6ZuCG2 --dart-define=MIDTRANS_CLIENT_KEY=<sandbox-client-key>` then
  `firebase deploy --only hosting`.
- The client key is not stored anywhere in the repo (only injected via
  `--dart-define`); `app_constants.dart` reads it from the environment.

**For Claude to review**
- No code change in this entry — purely a state snapshot. Nothing to review
  beyond confirming the pending hosting rebuild is the only gap before the live
  site reflects current `main`.

---

## 2026-07-18 — Firebase Storage initialized + rules deployed

**What changed** (deploy)
- `firebase deploy --only storage` succeeded: enabled
  `firebasestorage.googleapis.com` and released `storage.rules`. This clears the
  earlier "Storage has not been set up" blocker.

**Why**
- Materials feature + profile photos need a live Storage bucket and rules.

**For Claude to review**
- Confirm `storage.rules` (`isStaff()` gate, `materials/` and `profile_photos/`
  paths) matches intended access; verify an actual upload/download round-trip
  from the Materials screen once hosting is rebuilt.

---

## 2026-07-18 — Backend deploy verified; remaining config gaps flagged

**What changed** (no code — deploy/verification pass)
- Confirmed all 9 Cloud Functions are live: `createInvoice`,
  `midtransNotification`, `linkChild`, `resolveLinkCode`, `resolveChildCode`,
  `cleanupExpiredLinkCodes`, `scheduledFirestoreExport` (us-central1) plus
  `onUserCreated`, `onExerciseResultCreated` (asia-southeast2). The two
  asia-southeast2 triggers that previously failed with an Eventarc Service
  Agent permission error deployed successfully on retry (transient first-time
  2nd-gen propagation).
- `MIDTRANS_SERVER_KEY` secret has an enabled version bound to the functions'
  runtime SA; validated it authenticates against the Midtrans **sandbox** API
  (404 "transaction doesn't exist", not 401). Earlier "duplicated prefix" was a
  terminal display artifact, not a bad key.
- Live webhook health: `GET → 405`, `POST {} → 400` (rejects non-POST /
  invalid payloads as expected). Hosting `https://chinese-tracker.web.app → 200`.

**Why**
- User asked for a general post-deploy status check.

**For Claude to review — open items (need owner action, not code):**
- **Midtrans dashboard**: Payment Notification URL must be set to
  `https://us-central1-chinese-tracker.cloudfunctions.net/midtransNotification`.
- **Hosted web build is stale + missing client key**: last hosting deploy
  (2026-07-14) used only `CONTENT_OWNER_ID`, no
  `--dart-define=MIDTRANS_CLIENT_KEY=…`, so Snap checkout won't open on the
  live site, and today's table/display fixes are not yet deployed. Needs a
  rebuild + `firebase deploy --only hosting`.
- **Firebase Storage**: still needs "Get Started" in console for Materials +
  profile photos (storage rules deploy previously blocked).
- **Secret hygiene**: 4 enabled `MIDTRANS_SERVER_KEY` versions; only latest is
  used — old ones can be destroyed.

---

## 2026-07-17 — Fix user/student lists blank or overflowing with sidebar

**What changed**
- `lib/core/widgets/app_data_table.dart`: breakpoint and horizontal scroll now
  use the **content pane width** (`LayoutBuilder`), not `MediaQuery` window
  width. With the 240px sidebar, a ~800–1100px window was choosing the desktop
  table while the pane was too narrow for the fixed columns → `RenderFlex`
  overflow (and in some cases an empty-looking body). Narrow panes now fall
  back to the card grid; slightly-tight panes get horizontal scroll.
- Also stopped wrapping left-aligned cells in `Align` (loosened width broke
  `Expanded` name cells) and simplified sortable headers.
- `watchAllUsers()` now also merges the `parent` role; admin Users role filter
  includes Orang Tua.
- `teacher_students_tab.dart`: clearer error when the students query fails;
  roster still renders if supporting streams are empty/errored.
- Grades "New grade" student picker: admins see all murid (not only
  `teacherId == contentTeacherId`).

**Why**
- User reported users still not displaying for admin and teacher after the
  shared-table refactor.

**For Claude to review**
- Spot-check Users / Payments / Vouchers / Grades at ~900px and ~1200px
  window widths (sidebar on).
- Confirm parent docs appear for admins and stay invisible to teachers'
  student queries.

---

## 2026-07-17 — Shared AppDataTable + Payments/Vouchers/Grades converted

Implements `docs/CURSOR_TABLES_PROMPT.md`. Visual/refactor only — no changes to
queries, models, rules, functions, or routes. `flutter analyze` clean
(pre-existing infos only).

**Task 1 — `lib/core/widgets/app_data_table.dart` (new)**
- `AppTableColumn<T>` (id, label, width|flex, sortable, alignment, cell
  builder) + `AppDataTable<T>` extracted from the Users tab's private
  `_UsersTable` / `_SortableHeaderCell` / `_UserTableRow`: navy-tinted header,
  sortable header cells with up/down arrows, striped rows with bottom borders,
  wrapped in `AppCard(padding: zero)` + `ClipRRect(16)`. Parent owns sort state
  (`sortColumnId` / `sortAscending` / `onSort(columnId)`); optional `onRowTap`.
- Below `mobileBreakpoint` (default 720, checked against screen width exactly
  like the Users tab did) it renders `mobileCardBuilder` cards in a
  `ResponsiveCardGrid` instead of the table.
- `admin_users_tab.dart` refactored onto it — the three private table classes
  were deleted, the name cell became `_UserNameCell`, sort/filter state and the
  `_UserSortColumn` enum stay in the tab (ids map via `enum.name`). Columns,
  widths, styles, actions, and the `_UserMobileCard` fallback are unchanged.

**Task 2 — three tabs converted (desktop table + existing card fallback)**
- Payments (`admin_invoices_tab.dart`): now stateful for sort state. Columns
  Invoice # · Student · Package · Amount (IDR via `NumberFormat.currency`) ·
  Due · Status (`StatusPill`: paid=success, pending=brandYellow, failed=error,
  expired=grey). Mobile fallback = the existing `InvoiceCard` (still exported,
  student payments tab untouched). Create-invoice toolbar, payments-disabled
  gate, and info banner unchanged.
- Vouchers (`admin_vouchers_tab.dart`): columns Code (monospace) · Student
  (same `usersById` lookup) · Package · Sessions left (`x/N`) · Deadline ·
  Status pill · Actions (edit/delete, same handlers incl. delete confirm).
  Mobile fallback = existing `_VoucherCard`. Search box unchanged.
- Grades (`teacher_grades_tab.dart`): now stateful; kept the
  pending-vs-recorded split as **two** `AppDataTable`s sharing one sort state.
  Columns Student (same async `_StudentLine` lookup) · Assessment · Category ·
  Score · Letter · Status pill (graded=success, pending=brandYellow) · Date
  (`gradedAt ?? createdAt`) · Actions. Row tap still opens the score/edit
  sheet; mobile fallback = existing `_GradeCard`.

**Beyond styling (small, flagged per the prompt's acceptance note)**
- Payments/Vouchers/Grades gained *local* sort state (the old list/card views
  had none); default order (no sort selected) is the stream's original order.
- Grades desktop rows expose a **Delete** action directly (confirm dialog →
  same `deleteGrade`); previously delete was only inside the edit sheet, which
  still has it. `_GradeIconAction` mirrors the voucher icon-action style.
- Vouchers: removed a now-unneeded outer `LayoutBuilder` (grid width is
  computed inside `AppDataTable`'s mobile branch instead).

**For Claude to review**
- Users tab must be pixel/behavior identical — the extraction is faithful
  except the table's inner `ClipRRect` radius went 12 → 16 to match the
  restyled `AppCard` radius (the old 12 predates the redesign).
- `AppDataTable` wraps every cell in `Align(column.alignment)` — spot-check no
  cell relied on stretching to full column width.

---

## 2026-07-17 — NAS backup CF, partial deploy, LinguaHub restyle

Ran three prompts: `docs/NAS_BACKUP_SETUP.md` (code half),
`docs/CURSOR_DEPLOY_PROMPT.md` (as far as possible without the user), and
`docs/CURSOR_REDESIGN_PROMPT.md` (full visual restyle). `flutter analyze` clean
(pre-existing infos only); `node --check functions/index.js` passes.

**1) NAS backup (code side done, GCP side pending)**
- `functions/`: installed `@google-cloud/firestore`; appended
  `scheduledFirestoreExport` (daily 02:00 Asia/Jakarta) exporting all
  collections to `gs://chinese-tracker-backups/firestore/<date>`.
- NOT done (needs user/gcloud — gcloud CLI is not installed on this Mac):
  creating the backup bucket, the IAM bindings for the runtime SA, the
  read-only `nas-backup` SA + key, and the NAS-side rclone jobs.
- The function itself deploys with the rest of functions once Blaze is active.

**2) Deploy (go-live §0–§5) — partially done, blocked on user**
- §0 verify: pub get + analyze clean, functions install + syntax check pass.
- §2: `firestore:rules` and `firestore:indexes` deployed successfully to
  `chinese-tracker`. (Console reports 3 stale remote indexes not in the local
  file — left in place, can be cleaned with `--force` later.)
- §2 storage: **failed** — Firebase Storage is not set up on the project yet
  (user must click "Get Started" in the console first).
- §1/§3: **blocked** — functions deploy requires the Blaze plan (error
  confirmed); `MIDTRANS_SERVER_KEY` secret not set (user must paste it).
- §4/§5: not run (needs `CONTENT_OWNER_ID`, Midtrans client key, and hosting
  deploy after the web build).

**3) LinguaHub restyle (visual only, no logic changes)**
- `app_theme.dart`: new tokens (`sidebarBg`, `sidebarActive #14181F`,
  `pageBg`, 4 pastel chip tint pairs); scaffold bg = `pageBg`; CardTheme radius
  16 + border + soft shadow; Filled/Outlined button themes (navy, radius 10);
  AppBarTheme flat white; inputs soft-filled.
- `app_shell.dart`: sidebar is now **white** with a right border; active nav
  item is a solid near-black navy **pill** with white text; inactive items are
  muted gray. Top bar gained a light-gray **role chip** and shows name + role
  next to the avatar. Mobile Figma app bar flipped from navy to white.
- `app_card.dart`: radius 16, default padding 20, very soft drop shadow,
  `margin: zero`.
- New `lib/core/widgets/stat_card.dart`: shared `StatCard` (muted label, 28px
  bold value, green subtitle, 44px tinted rounded-square icon chip) +
  `StatChipTint` (green/blue/purple/amber) with a `fromColor` mapper.
  `AdminStatCard` is now a thin wrapper delegating to it (all admin/teacher
  dashboard tiles restyled with zero call-site churn); parent overview
  `_StatCard` also delegates.
- `status_pill.dart`: radius 20 → 8, weight 700 (soft pastel pills kept).
- `auth_scaffold.dart`: brand panel now matches the reference (logo top-left,
  large white headline, muted subtitle, © footer); form panel is white.
  `test_login_screen.dart` now uses `AuthScaffold` (same split layout as
  login/register); its redundant logo card was removed.

**What Claude should focus on**
- Restyle only: verify no behavioral drift (nav `IndexedStack` indices,
  `AppShellScaffold` API — one added required-with-default param `roleLabel`
  on the private `_AppTopBar` only).
- `AppCard` now sets `margin: EdgeInsets.zero` (Card's default 4px margin
  removed) — spot-check dense lists for spacing regressions.
- Deploy follow-ups for the user: Blaze upgrade, Storage "Get Started",
  `firebase functions:secrets:set MIDTRANS_SERVER_KEY`, then
  `firebase deploy --only functions` (9 functions incl.
  `scheduledFirestoreExport`), then web build with `CONTENT_OWNER_ID` +
  `MIDTRANS_CLIENT_KEY` and hosting deploy; NAS doc §A bucket/IAM via gcloud.

---

## 2026-07-17 — Tier 3: Org Settings, Audit log, Materials, Evaluations, Financials

Implements `docs/CURSOR_TIER3_PROMPT.md`. Per the prompt's scope decision (single
centre, one admin) we built **Phases 1–5** and intentionally **skipped Phase 6**
(granular admin permissions — only needed with >1 admin) and the separate Owner
role / teacher ratings. `flutter analyze` is clean (only pre-existing infos);
`node --check functions/index.js` passes.

**What changed**

Phase 1 — Org Settings (`settings/org`)
- Model `lib/models/org_settings.dart` (defaults: payments on, reschedule on,
  eval forms closed, verification/auto-password off). Falls back to defaults
  when the doc is missing.
- Service: `watchOrgSettings()` / `getOrgSettings()` / `updateOrgSettings()`
  (merge write, stamps `updatedAt`/`updatedBy`).
- `lib/features/admin/org_settings_screen.dart` — admin-only toggles; each
  toggle persists immediately. Links to Audit logs + Materials. Reached from the
  admin **Account** tab → "Centre settings" card (`/admin/settings`).
- Gates wired:
  - `enablePayments` gates the Buy/invoice UI — `AdminInvoicesTab` and
    `StudentPaymentsTab` show a "Payments are disabled" state when off.
  - `evaluationFormsOpen` gates evaluation create/edit (Phase 4 UI).
  - `allowTeacherReschedule` gates the teacher session **Edit** action in
    `teacher_session_detail_screen.dart` (admins always allowed).
- `requireEmailVerification` and `autoGenerateStaffPasswords` are **stored
  preferences only** — not yet enforced in auth flows (flagged for later).

Phase 2 — Audit log (`audit_logs`)
- Model `lib/models/audit_log.dart`; `watchAuditLogs()` (newest first, limit
  200). `lib/features/admin/audit_logs_screen.dart` (admin read-only).
- Cloud Functions: added `writeAudit(entry)` helper (best-effort; never breaks
  the audited action). Emits `invoice.created` (in `createInvoice`, actor = the
  admin caller) and `invoice.paid` (in `midtransNotification`, actor = system).
- Rules: `audit_logs` — `read: if isAdmin(); create/update/delete: if false;`
  (all writes via admin SDK).

Phase 3 — Materials (`materials` + Storage)
- Model `lib/models/material_item.dart` (named `MaterialItem` to avoid clashing
  with Flutter's `Material`). Service CRUD + `watchMaterials(ownerId)` (staff)
  and `watchPublishedMaterials(ownerId)` (student/parent).
- `lib/services/materials_storage_service.dart` — mirrors `ProfilePhotoService`;
  validates extension + caps at 25 MB; uploads to `materials/{ownerId}/...`.
  Provided in `app.dart`.
- `lib/features/materials/materials_screen.dart` — staff CRUD + upload +
  publish toggle; read-only published list for students/parents (opens files via
  `url_launcher`). Entry points: teacher dashboard card, admin Settings card,
  student home card (`/student/materials`), parent overview card
  (`/parent/materials/:childId`, guarded by linked-child check).
- Rules: `materials` — read for staff OR `status == 'published'`; write staff.
  Storage rules: staff write under `materials/{ownerId}`, read for signed-in.

Phase 4 — Semester evaluations (`evaluations`)
- Model `lib/models/evaluation.dart`; service watch (teacher / student, with
  `publishedOnly`) + CRUD.
- Teacher: `lib/features/evaluations/student_evaluations_section.dart` embedded
  in the teacher **student detail** screen — create/edit/publish/delete per term
  with a 1–5 star rating; New/Edit disabled unless `evaluationFormsOpen`.
- Student/Parent: published evaluations render as a "Teacher evaluations"
  section in `TranscriptView` (reused for both).
- Rules: staff write; student reads own **published**; parent reads linked
  child's published (`isParentOf`).

Phase 5 — Admin financial summary
- `_FinancialSummarySection` on the admin dashboard, computed from `invoices`:
  revenue this month (paid, `paidAt` in current month), outstanding (pending),
  and the 5 most recent payments. Read-only; reuses `AdminStatCard`.

Indexes: added `materials(ownerId, createdAt DESC)` and
`materials(ownerId, status, createdAt DESC)`. Evaluations queries filter by a
single equality field and sort client-side, so no composite index is required.

**What Claude should focus on when reviewing**
- Rules: confirm students/parents cannot read `audit_logs`, draft `materials`,
  or unpublished/other students' `evaluations`; confirm parent reads are limited
  to linked children (`isParentOf`).
- `evaluationFormsOpen` is enforced **only in the UI** (Firestore rules can't
  cheaply read another doc per write). If server enforcement is required, move
  evaluation writes into a callable that checks `settings/org`.
- `requireEmailVerification` / `autoGenerateStaffPasswords` are not yet enforced.
- Materials `ownerId` uses `AppConstants.contentOwnerFor(user)` so staff writes
  and student/parent reads resolve to the same owner — verify this matches the
  content-owner model for admins vs teachers.
- Deploy still required: `firebase deploy --only
  firestore:rules,firestore:indexes,functions` and `firebase deploy --only
  storage` (materials Storage rules). Functions need the Blaze plan.

---

## 2026-07-17 — Tier 2: Gradebook, Question Bank, Class metadata

Implements `docs/CURSOR_TIER2_PROMPT.md` in three phases. `flutter analyze` is
clean (only pre-existing infos); `node --check functions/index.js` passes.

**What changed**

Phase 1 — Gradebook
- New `grades` collection. Model `lib/models/grade.dart` (`GradeCategory`,
  `GradeStatus`, derived `displayLetter`).
- `lib/core/utils/grade_utils.dart` — `letterGradeFor(score)` (90 A · 85 B+ ·
  80 B · 75 C+ · 70 C · 60 D · else E), reused everywhere.
- `firestore_service.dart`: `watchTeacherGrades`, `watchTeacherPendingGrades`,
  `watchStudentGrades`, `createGrade`, `setGradeScore`, `updateGradeMeta`,
  `deleteGrade`; plus `watchStudentQuizResults` + `lib/models/quiz_result.dart`
  for the transcript.
- Teacher **Grades** tab (`lib/features/teacher/teacher_grades_tab.dart`):
  pending queue + recorded list, create/score/edit/delete bottom sheet. Wired
  into `teacher_shell.dart` (new tab) and a live "Gradebook · N pending" card on
  `teacher_dashboard_tab.dart` that opens `/teacher/grades`.
- Read-only transcript (`lib/features/grades/transcript_view.dart`) merging
  grades + quiz + exercise scores. Reached from student home
  (`/student/grades`) and parent overview (`/parent/grades/:childId`, guarded to
  linked children).
- Rules: `grades` — staff read/write, student reads own, parent reads linked
  child's. Indexes: `grades(teacherId,createdAt)` and `grades(studentId,createdAt)`.

Phase 2 — Question Bank
- New `question_bank` collection. `lib/models/question_bank_item.dart` wraps
  `ExerciseQuestion` (same serialization → drops into exercises).
- `firestore_service.dart`: `watchQuestionBank(ownerId)` + create/update/delete.
  Index `question_bank(ownerId,createdAt)`.
- Screen `lib/features/question_bank/question_bank_screen.dart`: list, filter by
  type/level, search prompt/tags, full editor (MC/listening/compose/matching +
  level/skill/tags), and `showQuestionBankPicker(...)`.
- Exercise authoring form (`teacher_exercise_form_screen.dart`): "From bank"
  button opens a type-filtered picker and appends selected questions to drafts.
- Entry point from the Exercises tab; routes `/admin/question-bank` and
  `/teacher/question-bank`.
- Rules: `question_bank` scoped to **staff only** (read + write) so students
  never read raw answers.

Phase 3 — Class metadata
- `lib/models/class_session.dart`: added optional `mode` (`SessionMode`:
  offline/online/hybrid), `room`, `registrationState` (`RegistrationState`:
  draft/open/active/closed) + `isOpenForRegistration`. Older sessions stay valid.
- `firestore_service.dart`: `createClassSession`/`updateClassSession` accept the
  new fields (update clears via `FieldValue.delete()` when unset).
- Session form exposes mode/room/registration. Calendar tiles
  (`class_calendar_screen.dart`) show `mode · room · Cap N` + an "Open for
  registration" badge. Session detail shows mode/room + a registration pill.

**Why**
- First-class grades give teachers a pending queue and students/parents a real
  transcript; a reusable question bank avoids re-authoring; class metadata makes
  the calendar/class views informative and enables an open-for-registration state.

**For Claude to review**
- Rules tests: student cannot write `grades`; parent can read only their linked
  child's grades; students cannot read `question_bank`.
- Confirm the gradebook `teacherId` (uses `AppConstants.contentTeacherId`) lines
  up with the dashboard pending-count query (`teacherId = contentOwnerFor`) for
  admins with `CONTENT_OWNER_ID` set — they match for teachers; double-check the
  admin-with-override case.
- Question Bank + "From bank" are gated to authoring-capable staff (admin on web
  per `ExerciseAuthoringPlatform`). Decide if teachers should build/browse the
  bank on web even though exercise authoring stays admin-only.
- Deploy still required (adds rules + composite indexes):
  `firebase deploy --only firestore:rules,firestore:indexes`.

---

## 2026-07-17 — Tier 1 review fixes (payments / parent / calendar)

Follow-up to `docs/CURSOR_TIER1_REVIEW.md`.

**What changed**
- R-2: `functions/index.js` `createInvoice` now derives `amount` from a
  server-side `PACKAGE_PRICES` table (8 → Rp 800k, 16 → Rp 1.5M) and ignores the
  client-supplied amount. Matches `AppConstants.packagePricesIdr` (display only).
- Verified R-1 (parent link authorization) and the webhook double-credit
  transaction fix were already applied and correct: `linkChild` callable +
  rules blocking client writes to `studentIds`/`teacherIds`.

**Why**
- Prices should be authoritative on the server so a caller can't misprice a sale.

**For Claude to review**
- Deploy prerequisites (Blaze): `firebase functions:secrets:set
  MIDTRANS_SERVER_KEY`, then deploy functions/rules/indexes, register the
  `midtransNotification` URL, and set a sandbox Client Key before end-to-end test.
