# Session log — Mac ↔ PC

**Read this first** when starting a session on another machine. Cursor was retired on
2026-10-18; the owner works only with Claude Code now.
Chat history does **not** sync between Mac and PC. This file + git history do.

**Full Claude ownership handoff (preferred for Claude):**  
`docs/CLAUDE_FULL_HANDOFF.md`

Repo: https://github.com/lightningxian/chinese-tracker (private)  
Live site: https://chinese-tracker.web.app  
Owner GitHub: `lightningxian` · Author for commits: `Wilsin Kuonadi <wilsinkarimunwkk@gmail.com>`

---

## 2026-12-29 — Claude (BUILD chat, PC): v0.1.112 is live

- Owner: "Yes, deploy all". Functions (105), then web + APK (build 396), then `firestore.rules`. Storage rules and
  indexes did not change.
- The functions deploy hit Google's per-minute limit: the CLI retried by itself, one function
  (`cleanPlacementResults`) had to be deployed again alone.
- The APK build failed at first on Kotlin's incremental cache ("Could not close incremental caches", project on D:,
  packages on C:); built with `--android-project-arg=kotlin.incremental=false` (PC note in `CLAUDE.md`).
- **Owner still to do:** Org settings → **Rebuild progress summaries** once (also removes what is left of accounts
  deleted earlier, cannot be undone), and update the Android app.

---

## 2026-12-27 — Claude (BUILD chat, PC): the last review points are in v0.1.112 too

- The PLAN chat's points E to G (weekly classes and moved ones, helper teachers on a move, limits, who reads a class
  list, previews of a switched-off admin) are fixed in the same release; details in `docs/CHANGELOG.md`.
- The deploy order below stays the same. All review points of v0.1.111 are closed in the code.

---

## 2026-12-26 — Claude (BUILD chat, PC): v0.1.112 built, not live yet

- Owner: "Fix them all". Points A to D of the v0.1.111 review and the account-deletion work (2026-12-23) are in
  v0.1.112; details in the top entry of `docs/CHANGELOG.md`.
- **Deploy, when the owner says yes:** functions → web + APK → rules, then the owner presses **Rebuild progress
  summaries** once (it also removes the traces of accounts deleted earlier). Until then: move a student down from
  their own page, not with Set level.
- The two reads the PLAN chat had running (rules in detail, the class functions) had not arrived when this was written.

---

## 2026-12-26 — Claude (PLAN chat, Mac): v0.1.111 reviewed, thesis at v0.1.111

- **Checks at 54312cb, all clean:** analyzer 16 infos; 836 Flutter tests (3 skipped); 29 node test
  files; 140 rules tests (1 skipped); 105 exports = 105 functions on live, all active;
  `checkExerciseAnswer` is gone; live rules, Storage rules and 99 indexes equal the repo; web and
  APK 0.1.111 build 386 the same on both addresses, release signer; GitHub checks green; 0
  dependency alerts; no secret tracked.
- **The earlier findings 1, 3 to 9 and 11 are closed** (rules read by hand; functions by one
  focused read with the tests run). Point 7: `deploy_web.sh` now refuses a wrong APK
  (`scripts/check_apk.sh`); the check inside the app stays open, as BUILD wrote.
- **New, smaller points for BUILD** (list A to D in `docs/PLAN.md` §1): bulk Set level bypasses
  the level history; a paper with a whole part without keys can be passed and counts; a deleted
  student stays in `progress_summary`; small text points.
- **The last two reads, back 2026-12-27** (rules in detail; `saveClass`, `moveSession`, day off,
  rosters): all seven rule holes closed, no web query newly refused, no high finding. Money on a
  move is sound. Points E to G in `docs/PLAN.md` §1: the generator skips a regular class under a
  moved one of the same schedule (still open); a deleted student kept bookings and roster name
  (covered by v0.1.112); small input limits on `saveClass`; any approved student can fetch any
  class's name list.
- **Thesis:** Bab IV §4.4.1, Bab V (§5.2, §5.3, Tabel 5.1, 5.2, 5.11, 5.12, 5.13 = the 105 live
  names, Algoritma 5.8, Gambar 5.3 redrawn), Bab VI (§6.1 texts, 140 rules tests, excerpt 6.3
  copied again; all six excerpts checked line by line). All 37 screenshots retaken at v0.1.111.
  Both Word books rebuilt; the public one holds no private fact.
- **Open:** eight pictures show the demo class at 05:05 (taken at 5 a.m.): retake them in the
  daytime with the Mac on power (`--only 13,14,21,22,23,29,30,31`). The demo video is still v0.1.76.

### 2026-12-25 — Claude (BUILD chat, PC): v0.1.111, app gaps and safety points

- Owner: "Fix both". The seven app gaps of the thesis gap check and the PLAN review points 1 and 3 to 9, plus the
  approval text (point 11) and `checkExerciseAnswer`. Details in `docs/CHANGELOG.md`.
- New: `saveClass`, `moveSession`, `onTeacherDayOffWritten`, `onAttendanceRoster`; collections `class_rosters` and
  `placement_contacts`; 105 functions after the deploy.
- **Live since 2026-12-26** (owner: "Yes, deploy all"): 105 functions, rules, Storage rules, web and APK 0.1.111 (386),
  release v0.1.111. The first functions deploy left `cleanPlacementResults` out (Google's limit, 429); a second run of
  that one worked. The owner pressed Rebuild list indexes and Rebuild progress summaries before the rules went out.
- Next to watch: the 02:00 job moves old visitor numbers out of `test_attempts`; the first Sunday run tidies old-day
  classes.

### 2026-12-25 — Claude (PLAN chat, Mac): Bab III and Bab I, owner's two decisions

- Owner: "Bab III, fix it so the admin will check before the student lose a session". §3.2.3 now
  says the session of a student absent without notice is not cut at once; the admin checks the
  attendance list first.
- Owner: "Bab I, add it to 3 roles, and english and indonesian". §1.3.1: three main roles plus
  the parent role, with a new part d. Orang Tua; §1.3.2 point 1: Indonesian and English. The
  abstract follows. Both Word books rebuilt.

### 2026-12-25 — Claude (PLAN chat, Mac): v0.1.85 to v0.1.110 reviewed

- 26 releases checked at 4ac1d2c. Analyzer 16 infos; 798 Flutter tests, 3 skipped; 26 node
  suites; rules tests 127 pass, 1 skipped. Live: 102 functions active and equal to the repo list,
  rules and 99 indexes equal the repo, web and APK 0.1.110 build 380 the same on both addresses,
  release signer, GitHub checks and the nightly flow green.
- Five focused reads: rules, functions, Preview, the Android update and hosting, committed
  content. The new code's sign-in and role checks hold; Preview refuses every write in a real
  person's name; no secret, no book or paper text, no binary was committed.
- **Ten findings for BUILD, listed in `docs/PLAN.md` §1.** The first three matter most: a
  teacher can write themselves into another class's helper list and then close it (old rule);
  real student names sit in two test files of the public repo; a student can read the attendance
  records of any open class with the Latin name and the staff note, against the privacy policy.
- BUILD replaced the names and the four question stems the same day (4d48c8c, checked).
- **Thesis book brought to v0.1.110:** 102 functions with the table checked against the exports,
  127 rules tests, no fixed teacher, the move down a level, session generation on Sundays and
  after a save (the book said daily), teachers and invoices in the access table, the new pages in
  Bab VI, code excerpts 6.1 and 6.5 copied again from the code, all 37 screenshots and the 12 book
  figures retaken on the emulator, both Word books rebuilt. The abstract's three result numbers
  are `[ISI]` marks now, so no result stands there before the trial.

### 2026-12-24 — Claude (BUILD chat, PC): Exercise Book reader (v0.1.110)
- Owner: 11 Exercise Book PDFs came out broken in the question bank; "Build it". Scan paper now reads these books from
  their own text, one worksheet per package, with the answers of the KUNCI pages and a check page before saving.
  Details in the change log and `docs/WORKSHEET_IMPORT.md`. Live the same day (web + APK build 380).
- Owner to do: a teacher checks the two draft keys (books 2-1 and 2-2); delete the broken worksheets on live.

### 2026-12-23 — Claude (BUILD chat, PC): Preview for parents (v0.1.109)
- Owner: "For the preview add the parents too": Admin Parent, and View as this parent. Built, reviewed and tried in
  the emulator app; details in the change log. Live 2026-12-24 (rules, 5 functions, web + APK build 378).
- The voice test page is online until 2027-01-07 (Hosting channel `voice-test`; `firebase hosting:channel:list` shows
  the link). Waiting for the testers' results from real phones.
- Open: the owner tries a parent's preview on the live site (`docs/OWNER_PROCEDURES.md` part I).

### 2026-12-23 — Claude (BUILD chat, PC): speaking practice, first a phone test
- Owner: "we actually have speaking exercise problem, how do we tackle this ?", then "Yes, make it" for a small page
  that tests recording on phones. Built in `tool/speaking_test/`, not online: the owner must say yes first.
- Next, if phones can record: the "Say it" button (see the change log). A separate session works on deleting the
  photo and the written answers together with an account.

### 2026-12-22 — Claude (BUILD chat, PC): Preview as a student or a teacher (v0.1.108)
- Owner: "be able to see what the student see, without logging off from admin", with an Admin Student and an Admin
  Teacher to add and remove. Chosen: both kinds (own preview accounts, and View as on real people), look only.
- Built, reviewed and tried in the emulator app. Details in the change log. Live 2026-12-23: 102 functions,
  web + APK build 375. `checkTeacherCheckIn` failed once ("URL cannot be empty") and was repeated alone.
- Start `test_supervised_flow.mjs` well away from midnight, and seed only after the emulator prints "All emulators
  ready" (look for "Build 4: summaries rebuilt"): both stopped the check halfway this time.
- PC note: a stopped emulator can leave its Pub/Sub program on port 8085, and the next start then fails with
  "port taken". Check that it is your own (`cloud-pubsub-emulator`) before you stop it.

### 2026-12-22 — Claude (BUILD chat, PC): five parts for the students (v0.1.107)
- Owner asked for 10 ideas for the students, then "yes, all of them": Quiz word cards + word list + missed words
  by days, Today card, Chat with us, two fixes. Details in the change log.
- Live the same day: 98 functions, web + APK build 372, with the test-player fix and the `semver` update. The
  first functions deploy stopped at 94 of 98 (four timed jobs, Google's limit); repeating those four with
  `--only functions:<name>,…` was enough. Owner: press Rebuild progress summaries.
- Ideas that need no build, for the owner: a push key (`FCM_VAPID_KEY`, Firebase console → Cloud Messaging) so
  phone notifications work; a class day on each regular student's voucher; a WhatsApp every Monday to students
  who stopped coming; reviewing tests together; 5-minute dictation; the app in a new student's first class.

### 2026-12-22 — Claude (side session, PC): GitHub dependency alerts
- Checked all 40 alerts. None is in the web or Android app. 31 (with the critical one) are in the old
  Figma design export that never runs, 2 in the rules tests, 4 in the live functions' packages, 3 in
  an unused root `package.json`.
- 34 fixed with small version updates. 6 moderate ones stay (`glob`, `minimatch`): no code loads them, and the
  fix needs a forced major version. Table in the change log.
- All function tests, the rules tests and the emulator flow pass. Nothing deployed: the `semver` update
  goes live with the next functions deploy.
- The unused root `package.json` and its lock file were deleted with the owner's yes (closes 3 alerts).

### 2026-12-22 — Claude (side session, PC): two faults in the supervised test player
- With one clock for the whole paper, a recording that had ended can be played again in a browser.
- Back during a running test keeps the same screen (question and recording go on) on Android and the web:
  `deferAll` in `app_router.dart` now keeps `onExit`. Signing out still leaves the test (`LeaveGuard`).
- 568 Flutter tests; checked on the emulator. Not in v0.1.106 (live the same day): live the same day with 0.1.107.

### 2026-12-22 — Claude (BUILD chat, PC): ten improvements to the exercises (v0.1.106)
- Owner asked for a check of the exercises and ten recommendations, then "build all, and recheck it".
  All ten are built (see the change log): saved answers, missing-answer checks, homework dates and bells,
  My mistakes, listening controls, a results page for staff, phone fixes, fair averages, safe sending and
  deleting, explanations.
- Rechecked: all automatic tests, the emulator flow, a second review (14 fixes) and each role in the app.
- Live the same day (97 functions, rules, web + APK build 366). Two other sessions were editing this
  folder, so the deploy ran from a clean copy (`git worktree add --detach`, plus `web/ocr`, `web/asr` and
  `android/key.properties`; without the `windows` and `linux` folders, whose plugin links need Developer
  Mode). A first functions deploy stopped at 94 of 97 on Google's per-minute limit; repeating it is enough.
- Owner: press Rebuild list indexes and Rebuild progress summaries.
- Follow-up found, not changed: `_deferAll` in `app_router.dart` drops `onExit`, so `LeaveGuard.onExit`
  does not run on the test player; a naive fix could trap a student who signs out.

### 2026-12-22 — Claude (BUILD chat, PC): cloze passages (v0.1.105)
- Owner showed an HSK 5 passage with blanks 53-56. The blanks already made one story, but each showed
  `第53题`. Now the passage marks its blanks, fills them with the chosen words, and each blank's
  choices are headed "Blank 53". Checked on the emulator with the new seed package `pkg_cloze`
  (play and result page); 426 Flutter tests.
- Live the same day: web + APK build 364, release v0.1.105.

### 2026-12-21 — Claude (BUILD chat, PC): Quiz words table (v0.1.104)
- Owner asked for an easier edit button, a way to see which words have no English, and a table
  like the others. Quiz words is now an `AppDataTable` (No., Level, word, Indonesian, English,
  Edit/Delete), with **All words | Without English** chips, **Add English** on a missing meaning,
  and pages of 50. Checked on the emulator (wide and phone); 422 Flutter tests.
- Live the same day: web + APK build 362, release v0.1.104.

### 2026-12-21 — Claude (BUILD chat, PC): Quiz on HSK 3.0 lists + Quiz editor (v0.1.103)
- Built the owner's "kosakata 3.0" Word files into the Quiz (HSK 1–6, 5,394 words) with
  Indonesian and English meanings shown together; students keep their levels.
- New admin page Quiz words: edit, add, delete, import a Word file or pasted lines, go back
  to the built-in list, and change the Quiz rules. Three new callables (93 functions).
- Checked on the emulator as admin and as a student. 420 Flutter tests, rules 112 + 1 skipped.
- The Word files are not committed; only the JSON lists built from them.
- Live the same day: functions + rules, web + APK build 360, release v0.1.103.

### 2026-12-21 — Claude (BUILD chat, PC): answers follow the paper's numbers (v0.1.102)
- Ran the owner's real HSK 5 paper (H526202Z: paper, answer PDF, recording) through Scan paper
  on the emulator. Reading 110–130 s, 100 of 100 questions found, recording put on all 45
  listening questions by itself.
- Found two bugs: with a question left out while proofreading (70), every answer after it
  landed one question too early (8 word-order rows flagged); and the no-answer mark was lost
  on save. Fixed: scanned questions keep the printed number (`paperNumber`), Answer key and
  the answer sheet match by it; `copyWith` keeps `keyMissing`. Re-run: 97 keys saved, 0 to
  check, 0 missing. Analyzer 16 infos, 410 Flutter tests.
- Live the same day: web + APK build 358, release v0.1.102.

### 2026-12-21 — Claude (BUILD chat, PC): papers without a recording or answers (v0.1.101)
- A worksheet needs a recording only with listening questions; scanned questions with no
  answer are marked, counted on the worksheet and the bank list, and block test codes and
  assignments until answered. Analyzer 16 infos, 409 Flutter tests, list index tests pass;
  checked on the emulator (card, Add answers, card gone after the key).
- Live the same day: three list-index functions, web + APK build 356, release v0.1.101.
  Owner presses Rebuild list indexes once.

### 2026-12-21 — Claude (BUILD chat, PC): stories, three-file paper upload, smaller import window (v0.1.100)
- Stories (one reading text, several questions) are one page in exercises and tests; Next moves
  past the whole story; result pages show it once.
- Scan paper asks for the question paper, answer sheet and recording together; after saving,
  the recording goes on the listening questions and the answer sheet opens for checking.
- Import progress window made compact. Analyzer 16 infos, 406 tests pass. Checked on the
  emulator at 390 and 1280 px.
- Live the same day (owner: "Deploy now"): web + APK build 354, checked on both addresses;
  release v0.1.100.

### 2026-12-18 — Claude (BUILD chat, PC): test day rehearsal plan, CI fixed
- Owner chose to rehearse Monday's test (2026-12-21). `docs/TEST_DAY_REHEARSAL.md`: a
  rehearsal code `LATIH1` (same worksheet, 7-minute parts, not counting), three test accounts
  on Android / iPhone / laptop, drills (recording tap, Back, leaving the page, no internet →
  Send again, closed browser → Continue, part clock, new token, spare device, Reset attempt,
  End for everyone, results and print), and a Monday morning checklist.
- GitHub checks and the nightly flow had failed since 2026-12-17: the newest firebase-tools
  need Java 25. Pinned to 15.36.0 in both workflows.

### 2026-12-18 — Claude (BUILD chat, PC): exercises easier to get around (v0.1.99)
- Owner: the exercise sheet is still hard to navigate. Reviewed a 30-question package at
  phone size (emulator), listed 11 problems in three groups; owner: "Build all three".
- Built: map follows the current question, section marks, All questions sheet, first-open
  jump, Submit out of the question body, no "right" tick, one label, Mark to review,
  instructions once per section; result page with Try again / Done on top, Wrong filter,
  sections, answer text without shuffled letters, no clock.
- Checked: Flutter 401 pass + 3 skipped, analyzer 16 infos; emulator at 390 px and 1280 px.

### 2026-12-17 — Claude (BUILD chat, PC): Quiz sounds, missed words, progress (v0.1.98)
- Owner tested the Quiz, then chose "Build top 3": word sounds + listening questions,
  Practise my mistakes, Quiz part in the progress report.
- Checked: node tests, Flutter 398 pass + 3 skipped, analyzer 16 infos; emulator: missed
  words 5 → 2 → cleared, teacher report shows HSK 1 row; listening questions from the
  emulator functions (only with `listen`, answer by the spoken word counts).
- Owner said yes: 3 Quiz functions updated, then web + APK 348 live on both domains.

### 2026-12-16 — Claude (BUILD chat, PC): Quiz, v0.1.97 (live)

- Quiz built end to end (paths, level map, play, result; server-checked answers; word lists
  from complete-hsk-vocabulary / CC-CEDICT, English meanings). Emulator check done.
- Owner said yes: 3 functions + rules deployed (90 functions on live), then web + APK 346.

### 2026-12-16 — Claude (BUILD chat, PC): exercise drafts + Android screenshot block, v0.1.96

- Practice exercises keep answers on the device and run the clock from a fixed start.
- Android app blocks screenshots in tests and exercises (FLAG_SECURE).
- Owner asked for a game-like **Quiz** (HSK 1–6, levels of 10 questions, 7/10 to pass, an
  exam level every 10th). Owner answers: questions made from the HSK word list; levels follow
  the word list; exam levels must be passed; students open their own HSK and below.

### 2026-12-16 — Claude (BUILD chat, PC): safe test sitting on phones, v0.1.95

- Honest review of the exercise and test players (walked through on the emulator at 375 px).
- Built the nine Monday fixes: iPhone tap-to-start recording, retry + Send again, Back held
  during a part, two-button bar, pictures two a row, pinned recording, time warnings,
  result card on phones, saved answers per sitting, Tests-tab false error.
- Still to do: a rehearsal on a real iPhone and Android phone before the test on 2026-12-21.
  Later (not done): exercise player keeps answers on the device and uses a deadline clock.

### 2026-12-16 — Claude (BUILD chat, PC): Term sheet pinyin, v0.1.94

- Pinyin names on the Term sheet (lpinyin, owner yes), sorted by pinyin like the paper.

### 2026-12-16 — Claude (BUILD chat, PC): Term sheet, v0.1.93

- Vouchers → Term sheet: the paper term list from the vouchers and their history (dates per
  box, ✓ for paper/typed, SISA, red 0 / orange 1, Harga note typed per voucher), PDF + Excel.
  Pinyin column waits for the owner (lpinyin package blocked by auto mode).

### 2026-12-16 — Claude (BUILD chat, PC): class list, Class page, stay time, v0.1.92

- Class page lists students in rows; new admin **Classes → Class** page (in class now, to
  conclude, later today); staff record how long each student stayed (`minutesAttended`,
  record only, the voucher still uses one session). Needs the rules deploy.

### 2026-12-15 — Claude (BUILD chat, PC): in-app update fixed for first-time phones, v0.1.91

- A student's update "broke": the APK was fine; the first-time "Install unknown apps"
  detour left the student on the app with a misleading bar. The app now checks the
  permission first, opens the switch, and carries on by itself; a closed install screen
  shows a clear retry; no more stuck "0%". Tested end to end on the Android emulator.

### 2026-12-15 — Claude (BUILD chat, PC): move down a level, one Refresh, calmer page buttons, v0.1.90

- Promotion page: **Change a student's level** (Move up | Move down, reason required; the
  notice to the student and parent never shows the reason; history kind `manual_down`).
  Functions deployed with the owner's yes (87 active, `promoteStudent` updated); flow test
  passed on GitHub with the new step.
- One **Refresh** in the top bar beside Find (icon on phones), every role; the per-list
  refresh buttons are gone (`AppRefresh.tick`).
- Pages inside the shell show their buttons on the page, not in a darker strip (owner's
  question bank screenshot).
- Web + APK 0.1.90 (337) live on both domains, release signer, same hash, update file
  correct; phones on 0.1.89 are offered the update in the app.

### 2026-12-15 — Claude (BUILD chat, PC): Users tabs v0.1.88, in-app update v0.1.89

- Owner: Users page split by role (Students first) and students by HSK 1–6; two Firestore
  indexes added on live with the owner's yes.
- Owner: update button inside the app. Bar on every page + Check for updates on profile
  tabs; Android downloads, checks and installs over the old app (tested on the emulator
  from a build-1 copy to 0.1.89); the web reloads. Phones on 0.1.88 or older update once by hand.

### 2026-12-15 — Claude (BUILD chat, PC): seats on any class, v0.1.87

- Owner: change the seats of a started or closed-for-booking class (10 → 15, any number) and
  add or remove students until the close. Admin-only **Seats** button on the class page;
  the daily timetable job keeps those seats (`capacityOverride`).
- Fixed on the way: a student taken off could not be added back; adding a student closed the
  class page. Tried on the emulator; web, APK and functions live.

### 2026-12-15 — Claude (BUILD chat, PC): no fixed teacher per student, v0.1.86

- Owner: "all student should not be connected to a teacher, because teacher is availability".
  Owner's choices: every teacher sees every student, any teacher marks, approval without a
  teacher, any teacher writes notes. Details in CHANGELOG and the CLAUDE.md bullet.
- Rules + functions first (owner's yes), then web + APK 0.1.86 build 325. Rules tests 108 + 1
  skipped, flow test passes on GitHub, 360 Flutter tests.
- Not done: the extra 5 Jan notice (the owner deletes it on News; the Chrome here is a teacher).

### 2026-12-15 — Claude (BUILD chat, PC): first real students, v0.1.85

- Owner: six real students since 2026-12-14 (more this week); students attend through the
  app, WhatsApp check-in kept alongside.
- Checked live in the owner's Chrome as a teacher (read only): six students, the
  Tuesday class with one booking. Fixed: the teacher home missed classes she helps teach;
  a holiday notice could be posted twice (fixed id per day, needs the functions deploy).
- Live: web + APK 0.1.85 build 321 on both addresses (release signer, same hash); checked in Chrome: the teacher's home shows the Tuesday class.
- Functions deployed (owner: "Yes, deploy functions"): 87 active; one notice per day and the `removedAtClose` clean-up are live.
- Seen, not changed: holiday notices are in English on Indonesian screens; "1 menunggu"
  on a class card means "not yet charged", easy to read as a waiting list.

### 2026-12-14 — Claude (PLAN chat, Mac): v0.1.84 reviewed, thesis book at v0.1.84

- **v0.1.84 (not coming uses no session): approved, no findings.** Analyzer 16 infos; 360 Flutter
  tests, 3 skipped; all 17 node suites. Live: 87 functions active with the new code, rules equal
  the repo (no rules change), web and APK 0.1.84 build 315 the same on both addresses, release
  signer, GitHub checks green.
- Tried by hand on the emulator with the switch off: only an admin or the class's teacher takes a
  name off (another teacher and another student are refused), the session goes back with an
  audit line; a close charges only who was present, the others are cancelled with no ledger
  line; a second close and a removal after the close change nothing.
- Remarks sent to BUILD: `seed_trial.py` does not turn `absentUsesSession` on; `removedAtClose`
  stays when the admin adds that class to the voucher later; a class-day student who never comes
  still takes a seat every week.
- **Thesis:** Bab IV to VI describe the switch (on for the trial, off at the centre). Algoritma
  5.3 has 14 lines, Segmen Program 6.3 matches the code again, Gambar 6.6 and screenshots 14,
  21, 22, 23, 31 retaken with the switch on. Both Word books rebuilt and checked.
  `emu_prep.mjs` makes a shorter demo class when the teacher's next class is near.
- **Open for the owner:** Bab III §3.2.3 says the centre charges a session for an absence
  without notice; the new rule says it does not. The owner decides which sentence stays.

### 2026-12-14 — Claude (BUILD chat, PC): not coming uses no session, v0.1.84

- Owner's rule: a student who does not come is taken off the class before it is closed and
  loses no session. Close dialog = Present / Not here; the ✕ on a name works for booked
  students. The thesis rule (Alpa uses a session, VC-01) is a switch in Timetable rules
  (`absentUsesSession`, default off): turn it on for the thesis demo.
- Fixed on the way: names missing in the close dialog on phones; cut names on the class page.
- Web, APK and the 87 functions are live (owner: "Yes, deploy functions").

### 2026-12-14 — Claude (PLAN chat, Mac): v0.1.83 reviewed, thesis book at v0.1.83

- **v0.1.83 (2 months from the first class, vouchers moved from paper): approved.** Analyzer 16
  infos; 360 Flutter tests, 3 skipped; all 17 node suites. Live: 87 functions with the new code,
  rules equal the repo, web and APK 0.1.83 build 309 the same on both addresses, release signer.
- **Two findings, fixed by the BUILD chat in 5c44f51 (on live later the same day):** a teacher could mark a
  voucher `before_app` with a hand-made request (now refused by the rules; 109 rules tests pass
  on the Mac), and the progress summary picked the old voucher while a new one waited for its
  first class (now the waiting one counts as the latest).
- **Thesis book:** the validity rule and the paper voucher in Bab IV to VI, one more line in
  Algoritma 5.3, all 37 screenshots and the twelve book figures retaken at v0.1.83, 109 rules
  tests in Bab VI. Both books rebuilt, the public one checked.
- **Not done:** the demo video still shows the old menus.

### 2026-12-14 — Claude (BUILD chat, PC): first-class validity, vouchers moved from paper, questions section (v0.1.83)

- A voucher's 2 months start at the first class the student attends. Admins may open a voucher
  without a payment ("moved from paper") with the sessions left. Tables no longer cut the buttons.
- Questions section live on the front page, age 13+ everywhere (`docs/FAQ_DRAFT.md`).
- The functions are live since the same day (87, owner's yes). Two small fixes after the PLAN review
  (`progress.voucherOf`, teacher rule for `before_app`) were deployed the same day (functions and rules, owner's yes).
- Deployed web + APK (build 309), both addresses checked by hash. On this PC the APK build also needs
  `TEMP`/`TMP` = `C:\Users\Public\jtmp` when Gradle says "Unable to establish loopback connection".

### 2026-12-14 — Claude (BUILD chat, PC): draft questions section, waiting for the owner

- `docs/FAQ_DRAFT.md`: nine questions in English and Indonesian, not on the site. Waiting for the
  owner's answers (trial class, age, ways to pay, what to bring) and for a decision on the front
  page's "Pay online" texts, which promise Midtrans although it stays in test mode.

### 2026-12-14 — Claude (PLAN chat, Mac): v0.1.79 to v0.1.81 reviewed, thesis book at v0.1.81

- **v0.1.79, v0.1.80, v0.1.81: approved.** Analyzer 16 infos; 351 Flutter tests, 3 skipped; all
  17 node suites; rules tests 108 pass, 1 skipped. Live: 87 functions as in the repo, rules
  equal the repo, web 0.1.81 build 304 the same on both addresses, APK 114,012,662 bytes with
  the same hash on both addresses, release signer, versionCode 304. No secret tracked.
- Four small notes sent to the BUILD chat (privacy wording on teachers, two shortcut buttons,
  a broken word on the student home card, siswa / murid). None blocks.
- **Thesis book:** Bab V §5.12 and Gambar 5.25, 5.26; Bab VI §6.1 to §6.1.4; all 37
  screenshots and the twelve book figures retaken with the new menus; both books rebuilt and
  the public one checked (no private data, no tool names). `shots_bab6.mjs` follows the new
  tab addresses.
- **Not done:** the demo video still shows the old menus. It is filmed again after the owner's
  live testing round, because the screens will change again.
- **v0.1.82 (front page says cash or bank transfer): approved.** Text only; web and APK
  0.1.82 build 306 on live, the same on both addresses, release signer. No thesis change.

### 2026-12-14 — Claude (BUILD chat, PC): v0.1.81, one-line notices on phones

- Front-page notices are rows that open on a tap under 600 px; big cards stay on larger screens.

### 2026-12-14 — Claude (BUILD chat, PC): v0.1.80, contact us and a short privacy policy

- Contact section, menu link and "Chat with us" button; privacy policy in short points; the class
  functions check the caller first. Details at the top of `docs/CHANGELOG.md`.

### 2026-12-14 — Claude (BUILD chat, PC): v0.1.79, the team review's points 1–4

- The owner asked for an honest review as a full IT team, then for points 1–4 of its list: quick
  fixes, navigation, admin search with two-step sign-in, Indonesian front page with a faster
  sign-in page. Point 5 (testing with real people) is the owner's.
- New for other chats: tabs live in the address (`ShellTabs`), menus are groups
  (`AppMenuEntry`), front-page texts live in two equal lists (`web/landing_id.js`,
  `landing_texts_id.dart`).
- All 87 functions deployed the same day with the library updates (owner's yes).
- Waiting for the owner: Firebase set-up for two-step sign-in (`docs/OWNER_PROCEDURES.md` part H), saving the Price list once (live has no
  `settings/pricing`, so the front page shows built-in prices).

### 2026-12-11 — Claude (PLAN chat, Mac): v0.1.78 reviewed

- **v0.1.78 (next level before a promotion record exists): approved.** Analyzer 16 infos; 339
  Flutter tests, 3 skipped; all 17 node suites; rules and indexes untouched. Live: 87
  functions, only `editVoucherHistory` changed since the v0.1.77 check (the legacy-mark fix of
  cc9aa27); web 0.1.78 build 294, the same file on both addresses; APK 113,766,582 bytes, same
  hash on both addresses, release signer, versionCode 294. No secret tracked.
- The `summarize()` fallback in functions was not on live at the first check; it went live
  later that afternoon on the owner's yes in the BUILD chat (checked: all 87 functions carry a
  new source hash, release v0.1.78 exists).
- Thesis book: no change needed. Docs only.

### 2026-12-11 — Claude (PLAN chat, Mac): v0.1.76 and v0.1.77 reviewed, thesis book at v0.1.77

The PC shipped two more releases while the v0.1.75 review ran. Both checked from the Mac; docs
and thesis files only.

- **v0.1.76 (voucher class history): approved.** Analyzer 16 infos; 338 Flutter tests, 3
  skipped; 17 node suites; 108 rules tests, 1 skipped. Live rules equal the repo (Windows line
  ends only), 87 functions with the repo's names, web 0.1.76 build 284, APK 0.1.76 (284) with
  the release signer. Read `editVoucherHistory` (admin only, one transaction, a second call
  changes nothing) and the `session_notes` rule. Four notes sent to BUILD: a class charged
  before the ledger could be charged twice; a removed class still counted in the progress
  report; a voucher past its deadline but not yet marked could be charged; a tab label cut.
- **v0.1.77 (those four notes fixed): approved.** Same test results; rules and indexes
  untouched; all 87 functions redeployed (every source hash is new); web 0.1.77 build 287; APK
  113,766,578 bytes, same hash on both addresses, release signer, versionCode 287.
- **Two small notes still open, sent to BUILD:** adding back a removed pre-ledger class keeps
  `legacy: true` on the ledger line, so a second removal lowers `ledgerBaseUsed` twice; the
  progress report says "HSK 6 is the highest level" when the summary has no next level, also
  for a student below HSK 6 who has no `promotion_progress` record yet.
- **Owner step:** press **Rebuild progress summaries** (Org settings) once.
- **Thesis at v0.1.77:** Bab IV, V and VI carry the voucher class history, its correction and
  the teacher's note; Tabel 5.11 has `session_notes`, Tabel 5.12 its rule row, Tabel 5.13 lists
  87 functions; 108 rules tests. 37 screenshots retaken at v0.1.76 (Gambar 6.6 with the note
  box), Gambar 6.12 at v0.1.77; demo video filmed at v0.1.76 (385.6 s, 1920 × 1080, 32.6 MB;
  older films kept in `docs/thesis/local/video/v0.1.74/` and `v0.1.75/`). Both books rebuilt
  (64 figures, 28 tables); the six code excerpts match the source; the public book has no
  private string except the centre's public street address, no real photo, no AI-tool word.
- **Not verified:** the films were checked on still frames (13 each), not watched in motion; the
  figures were not opened inside Word; the film was not taken again for the v0.1.77 tab fix.

### 2026-12-11 — Claude (BUILD chat, PC): voucher legacy mark and next-level fallback (v0.1.78)

- Two more PLAN notes: re-adding a pre-ledger class clears `legacy` (editVoucherHistory deployed); a student with no promotion progress yet no longer reads that HSK 6 is the top level.

### 2026-12-11 — Claude (BUILD chat, PC): PLAN review notes on v0.1.76 (v0.1.77)

- Fixed the four PLAN review notes: add refuses classes charged before the ledger and vouchers past their deadline, keeps the old removal reason; removed classes leave the progress summary; the student Progress tab labels no longer cut. Web + APK and all 87 functions deployed; owner presses Rebuild progress summaries.

### 2026-12-11 — Claude (BUILD chat, PC): vouchers as a class history (v0.1.76)

- Owner asked for the voucher as a history (class, date, classmates, teacher's note), admin add/remove of entries, which voucher is in use when a student has several, and a more professional list. Built the voucher page, `editVoucherHistory` (pure logic + tests), `session_notes` (staff-only rules), In use / Next labels on the student page, and a redesigned vouchers list. Emulator: add and remove worked, voucher check 0 mismatches.

### 2026-12-11 — Claude (PLAN chat, Mac): v0.1.75 reviewed, thesis pictures and film retaken

Owner: "recheck". Checked what the PC shipped since the last Mac push (v0.1.75, efe57fc, the seven
PLAN notes of 2026-12-10) and brought the thesis book up to it. Docs and thesis files only.

- **Review of v0.1.75: approved.** Analyzer 16 infos; 331 Flutter tests, 3 skipped; all 16 node
  suites and both tool tests; 107 rules tests, 1 skipped; GitHub checks green on efe57fc. Live
  Firestore rules (updated 2026-12-11) equal the repo, only Windows line ends differ; Storage
  rules equal; 86 functions on live with the repo's names, Node 22. Live web: `main.dart.js`
  4,066,332 bytes, the same on both addresses, no key; `version.json` 0.1.75 build 283. Live APK:
  113,324,122 bytes, same SHA-256 on both addresses, `unzip -tq` passes, release signer,
  versionName 0.1.75, versionCode 283. No secret tracked.
- **Read:** the rules change only tightens (`stack`, `where` must be text). The new Midtrans
  header is sent only when the project id is not `chinese-tracker`. It is **not on live yet**
  (BUILD's choice; live would send nothing extra).
- **Thesis:** 37 screenshots and the twelve book figures retaken on the emulator at v0.1.75
  (admin sidebar with scroll bar and the right item lit, Gambar 6.12 with 马文斌 (Marvin Hartono));
  one sentence on the version number in Bab VI §6.1; demo video filmed again (385.7 s,
  1920 × 1080, 31.8 MB; the 2026-12-10 film kept in `docs/thesis/local/video/v0.1.74/`); both
  books rebuilt (64 figures, 28 tables). Public book checked again: none of the private strings
  except the centre's public street address, no real photo, no AI-tool word.
- **Note for BUILD, does not block:** on the student Progress tab at 1280 px the third tab label
  is cut ("Pelajara…").
- **Not verified:** the film was checked on 13 still frames, not watched in motion; the figures
  were not opened inside Word.

### 2026-12-11 — Claude (BUILD chat, PC): PLAN notes 1–7 (v0.1.75)

- Owner "all": builds carry a version (pubspec 0.1.75 + commit count, shown on profile tabs; APK no longer 1.0.0+1); admin sidebar highlights the right item and scrolls visibly; `client_errors` stack/where must be text (rules deployed); staging config committed and staging payments use their own webhook; CLAUDE.md says the owner creates the staging project; seed student13 = 马文斌.

### 2026-12-10 — Claude (PLAN chat, Mac): thesis book at v0.1.74, v0.1.73 and v0.1.74 reviewed

- Owner's four answers: the starting password is settled with the BUILD chat (later that day: own passwords, v0.1.73); yes to the two rule fixes (passed on, deployed as v0.1.74); the stray live sign-in `adminmade1@test.chinesetracker` deleted (looked up first: one match, made 2026-12-04, never used again, no profile; 0 matches after); "update it" for the thesis book.
- **Thesis book follows v0.1.74.** Bab IV, V, VI: sign-up with name, WhatsApp, email and an own password; one-time passwords for admin-made accounts; booking for today and tomorrow (new line 05 in Algoritma 5.2); the admin Landing page; error alerts (`system_health`, `scheduledJob`, `healthCheck`); the HTML front page and loading in pieces. Tables: 86 functions, `system_health`, rule rows, 107 rules tests, Tabel 6.2 with `functions/handlers/`. Segmen Program 6.3 and 6.6 no longer matched the code after the split into handler files and are fixed; all six excerpts are checked line by line against their source. Gambar 5.8, 5.9, 5.13, 5.14, 5.25 redrawn.
- **Pictures and film:** the 37 Bab VI screenshots and the twelve book figures retaken on the emulator (v0.1.72 look; the sign-up page at v0.1.74), now 1280 × 776; the demo video re-filmed (6 min 26 s, 32 MB, with a 540p copy), in git-ignored `docs/thesis/local/video/`. The tools follow the new app (`docs/thesis/tools/`, shared `page_labels.mjs`).
- **Both Word books rebuilt** (64 figures, 28 tables). The public book has no private data (26 strings from the private file checked; the only hit is the centre's public street address in Bab I and III), the placeholder photo, no AI-tool word; the private book is in `docs/thesis/local/`.
- **Review of v0.1.73 and v0.1.74 at 420949c: approved.** Analyzer 16 infos; 330 Flutter tests + 3 skipped; rules tests 107 pass, 1 skipped; live Firestore rules equal the repo (only CRLF differs), Storage rules equal; live web bundle the same on both addresses, no key inside; live APK 113,324,122 bytes, same SHA-256 on both addresses, zip whole, release signer, holds `PasswordRules`; no secret tracked. Notes that do not block are in `docs/PLAN.md` §1.

### 2026-12-10 — Claude (BUILD chat, PC): two rules fixes deployed (v0.1.74)

- Owner "Yes, both": a teacher links a voucher only to the invoice recorded for that voucher and student; app-error reports have size limits on every field. Rules tests 107 pass. Firestore rules deployed.

### 2026-12-10 — Claude (BUILD chat, PC): own passwords, staging A/B/C (v0.1.73)

- Owner: students choose their own password. Sign-up has a password box (8+ characters, easy ones refused); admin-made accounts of every role get a one-time password and choose their own at first sign-in; old `123456789` accounts are still forced to change. No rules/functions change. 330 tests pass.
- Owner: "staging all of them". `docs/STAGING.md`: A preview link (`scripts/deploy_preview.sh`, live data), B second project (`scripts/deploy_staging.sh`, waits for the owner's console steps), C emulator.

### 2026-12-10 — Claude (BUILD chat, PC): signed-in app loads in pieces (v0.1.72)

- Owner's "poin 4, improve it": the web app is split into seven role pieces loaded on demand (`DeferredPage`), only English/Indonesian Material texts, report/scan services made where used, reading font loaded after start. `main.dart.js` 7.7 → 4.0 MB; `/login` needs no extra piece. 326 tests pass. Owner decided Midtrans stays sandbox-only (thesis only).

### 2026-12-10 — Claude (PLAN chat, Mac): APK handover closed, v0.1.59 to v0.1.71 reviewed

- **APK handover closed.** The PC builds the APK since 2026-12-04. Checked
  from the Mac: the live file is whole (113,963,098 bytes, the same SHA-256
  on both addresses, `unzip -tq` passes), signed with the release key, and
  holds v0.1.71 code.
- **Thirteen releases reviewed at 0ae0bb2 and approved:** analyzer 16
  infos, 321 Flutter tests (3 skipped), every node suite, 107 rules tests
  (1 skipped); 86 functions (Node 22) and 97 indexes on live equal the
  repo; no secret tracked. Read: the rules and Storage rules changes, the
  HTML front page script, voucher crediting, the caller checks after the
  functions split, the Midtrans webhook signature, the rate-limit address.
- **One finding for the owner to decide:** student and parent accounts
  start with the public password `123456789`. Until the person chooses
  their own, anyone who knows the email can open the account. Proposal in
  `docs/PLAN.md` §1.
- Three notes sent to the BUILD chat, none blocks: the teacher voucher link
  rule, the `client_errors` limits (open since v0.1.58), the APK version
  number. The thesis book is still at v0.1.58.
- **v0.1.72 reviewed at cc8d872 and approved** (the signed-in app loads
  in pieces): analyzer 16 infos, 326 Flutter tests (3 skipped); rules,
  functions and indexes unchanged; the route guard still runs first and
  every one of the 83 routes loads the pieces its page uses; live
  `main.dart.js` 4.06 MB with 46 part files, all `no-cache`; live APK
  whole, release key, v0.1.72 code. No notes.

### 2026-12-10 — Claude (BUILD chat, PC): fast HTML front page, three more ViewModels (v0.1.71)

- Owner's "all 3": the public front page is plain HTML (`web/index.html` + `web/landing.js`, admin texts and prices read from Firestore REST), Flutter starts only for other pages or a signed-in visitor; local Lighthouse 92/100/100/100 at 0.21 MB. Tesseract loads on first scan; the reading font downloads once (`tool/web_postbuild.mjs`). Exercises tab, question bank editor and the player's remaining logic on ViewModels (37 new tests, 321 pass).

### 2026-12-10 — Claude (BUILD chat, PC): error alerts, restore drill, lighter front page (v0.1.70)

- Owner's "point 5-8": background jobs record each run and ring the admin bell when they fail (System health card on App errors, daily 08:00 check); `scripts/restore_drill.mjs` proves a backup loads (654 documents on the emulator); the front page skips 6.7 MB (bold Chinese font, PDF engine); 27 icon buttons labelled; Users tab on a ViewModel. 284 tests, 107 rules tests pass. Web, APK, rules and functions (86) deployed.

### 2026-12-10 — Claude (BUILD chat, PC): faster Reports tab, big screens split (v0.1.69)

- Reports reads once and only the period's attendance and classes (`AdminReportsViewModel`, Refresh button); the proofreading screen and the landing page are split into part files (lines only moved). 278 tests pass. Web and APK deployed.

### 2026-12-09 — Claude (BUILD chat, PC): invoices and calendar ViewModels (v0.1.68)

- Admin Payments and the Classes calendar now run on ViewModels (`AdminInvoicesViewModel`, `ClassCalendarViewModel`, `ClassCardStats`) with 10 unit tests; a lesson with a numeric unit no longer breaks the teacher home's lesson list. Web and APK deployed.

### 2026-12-09 — Claude (BUILD chat, PC): professional review fixes (v0.1.67)

- Honest review (B−), then areas 1–5 fixed: real caller address for rate limits, voucher and notice rules for teachers, one-time staff passwords, Storage folders per owner; visible load errors and plain error text; 120-day dashboards, caching, fonts removed; nightly emulator flow on GitHub, tested route guard; FirestoreService and functions split by topic, exercise player ViewModel with tests, quiz screens removed. Rules, Storage, functions, web and APK deployed.

### 2026-12-09 — Claude (BUILD chat, PC): UX review fixes (v0.1.66)

- Review of every role, then all of it built: cut-off money, loading flash, stale front-page text, Indonesian words in English, tables that fit a laptop, one date style (`AppDates`), weekend calendar days, one status chip, teacher **Today** card, parent at-a-glance card with **Pay**, even student tiles, chart sentence for little data, placement button in the hero, screen readers see the whole page. Web and APK deployed.

### 2026-12-07 — Claude (BUILD chat, PC): Exercises page like Users (v0.1.65)

- Exercises toolbar full width like Users; the list stays a table when empty (`AppDataTable.empty`, `PagedListBody.bodyShowsEmpty`). Web and APK deployed.

### 2026-12-04 — Claude (BUILD chat, PC): server booking window (v0.1.64)

- `bookSession` / `joinWaitlist` refuse classes after tomorrow (`too_early`); class-day and waiting-list bookings unchanged. Functions (those two), web and APK deployed.

### 2026-12-04 — Claude (BUILD chat, PC): Notification section on the front page (v0.1.63)

- Front-page notices are a big **Notification** section at the top. Web and APK deployed.

### 2026-12-04 — Claude (BUILD chat, PC): class list = today and tomorrow (v0.1.62)

- Students and parents see bookable classes only for today and tomorrow
  (app only; no server limit yet). Web and APK deployed.

### 2026-12-04 — Claude (BUILD chat, PC): starting password and forced change (v0.1.61)

- New accounts (sign-up and admin New user) start with `123456789`; the
  **Choose your password** page follows the first sign-in. Email box first;
  parent sign-up = name + WhatsApp (+ child code).
- Fixed: the admin New user form wrote the sign-in to LIVE Auth from an
  emulator build. Stray live account to delete: `adminmade1@test.chinesetracker`.
- Web and APK rebuilt and deployed.

### 2026-12-04 — Claude (BUILD chat, PC): first APK built on the PC

- Owner copied the keystore and `key.properties` to the PC. The properties
  file had arrived saved as a note named after its first line, with
  spaces at three line ends; moved to `android/key.properties`, `storeFile`
  set to the PC path, line ends trimmed (nothing printed).
- `flutter build apk --release` (112.8 MB); signer = the release
  certificate (CN=Easy Study, SHA-256 40f4a77a…58c5) before deploying.
- Deployed web + APK. Live on both addresses: 118,253,363 bytes, same
  SHA-256 as the build, `unzip -tq` ok, release signer. Contains today's
  exercise layout, registration rule and Landing page.

### 2026-12-04 — Claude (BUILD chat, PC): registration rule, admin Landing page (v0.1.60)

- Owner tested on a Lenovo Y700 (Android). Registration now needs only the
  Indonesian name and the WhatsApp number (plus email and password); the
  Chinese name and parent fields are optional. Deployed.
- New admin **Landing page**: notices with dates on the front page (e.g.
  holidays), the hero texts, class times and contacts, a preview.
  `settings/landing`, public read. Web deployed; Firestore rules deployed
  on the owner's go-ahead (visitors can read it; other settings stay closed).
- Checked on the emulator: add a notice, edit class times, preview, and the
  signed-out front page. Tests 246 + 3 skipped; rules 99 + 1 skipped.

### 2026-12-04 — Claude (BUILD chat, PC): exercises and tests redesigned for big screens (v0.1.59)

- Owner said the site felt stretched on a monitor, mostly exercises; chose
  all six suggestions. Shipped: paper column, two pages for reading texts,
  question map with "Check again", bigger answer cards with a fixed bottom
  bar and keyboard keys, a focus mode (leave dialog, progress line), and a
  1280 px limit for every page.
- One shared piece, `play_layout.dart`, serves both the exercise and the
  test player.
- Checked on the emulator (wide and phone). analyze 16 infos, tests
  241 + 3 skipped.

### 2026-12-04 — Claude (PLAN chat, Mac): APK record corrected, a237560 and 5b30617 reviewed

- **My 2026-12-03 note "the APK is served" was wrong.** That check read
  only the HTTP status. The live file was a 13.5 MB piece of the 109 MB
  APK. `docs/PLAN.md` §1 is corrected. From now on the APK is checked by
  its size and `unzip -tq`.
- **a237560 read (deploy script) and approved.** Today
  `/downloads/easy-study.apk` answers with the app page (2,023 bytes), so
  the Android download is off the site. One note for the BUILD chat: a
  download that fails or stops early during a `--web-only` deploy now takes
  a good APK off the site, and the PC cannot put it back. Better to stop
  the deploy when the transfer is short, and leave the APK out only when
  the whole answer arrived and is not an APK.
- **APK back on live, 12:15 WIB.** The owner ran `scripts/deploy_web.sh
  --apk`; it stopped because this Mac has no `deploy.env`. The live
  bundle carries no App Check key and no push key, so the run was
  repeated with `--no-keys` at 07c6439 (the BUILD chat's fix for the note
  above). Checked: 117,957,903 bytes, the same SHA-256 on
  easy-study.id, chinese-tracker.web.app and the Mac, `unzip -tq` passes,
  signed with the release key (not the debug key), the web bundle links
  to it. App code is unchanged since v0.1.58.
- 5b30617 is docs only (`docs/IOS_SPEC.md`, how to try the iPhone app).
- **Riwayat Hidup complete.** The owner confirmed the school years, the
  job titles, the two universities abroad, the work up to today and the
  finishing year 2027. The data stays in the git-ignored
  `docs/thesis/local/riwayat.json`; both books rebuilt; the public book
  was checked again for private data (placeholder photo, `[ISI]` marks).
- **Owner decision: the BUILD chat makes the APK from now on.** Written
  into `CLAUDE.md`. The PC needs the release keystore and
  `android/key.properties`, copied by the owner by hand. The BUILD chat
  was asked to check the PC (Android SDK, Java, Developer Mode) and report.
- **PC is ready except for the signing files** (BUILD chat, 2f8461e, read
  and approved; the Mac's path through the script is unchanged). A debug
  build worked there. Owner step: copy `easystudy-upload.jks` and
  `android/key.properties` to the PC by USB stick, then tell the BUILD
  chat where the `.jks` is; it sets the `storeFile` line, builds, checks
  the signer against the live APK, deploys and checks the live file.

### 2026-12-03 — Claude (PLAN chat, Mac): v0.1.47 to v0.1.58 reviewed, the book brought up to date

- **Twelve releases reviewed at 68a38eb and approved:** analyzer 16 infos,
  236 Flutter tests (3 skipped), every node suite, 95 rules tests (1
  skipped); 84 functions and 97 indexes on live equal the repo; the bundle
  on https://easy-study.id carries v0.1.58; no secret tracked. Read: the
  `client_errors` rule, voucher delete only through functions, Storage
  `answer_sheets/` and `payment_proofs/`, `markInvoicePaid`'s photo check,
  `deleteVoucher`, the voucher counter. The two notes from v0.1.46 are
  fixed. One new note that does not block (`docs/PLAN.md` §1): four fields
  of `client_errors` have no size limit.
- **Book follows the app again:** Bab IV, V and VI describe the payment
  photo, one voucher per paid invoice, voucher codes, deleting a voucher
  with its invoice, the receipt PDF, the Sepia and Kertas colours, Noto Sans,
  the phone bottom bar, the scanner for HSK 1 to 6 and the answer sheet;
  Tabel 5.13 lists 84 functions; Gambar 5.6 and 5.18 redrawn; the address
  is https://easy-study.id; Segmen Program 6.5 and 6.6 match the code again
  (6.6 had changed with the voucher code).
- **Bab VI figures and the demo video retaken on v0.1.58** (new look): all
  37 screenshots, the twelve in the book replaced; video 6 min 26 s,
  1920 × 1080, plus a 540p copy under 30 MiB, both in git-ignored
  `docs/thesis/local/video/`.
- The Mac now has `functions/.secret.local` and `functions/.env.local`
  with the emulator-only dummy values (git-ignored), so the functions
  emulator does not read the real Midtrans key.

### 2026-12-04 — Claude (BUILD chat, PC): damaged APK found and taken off, deploy script checks the APK

- Live APK was a 13.5 MB piece of the 109 MB file (cut on 2026-12-02);
  `deploy_web.sh` now checks it is whole and needs the release key to build.
  Owner: `scripts/deploy_web.sh --apk` on the Mac.

### 2026-12-02 — Claude (BUILD chat, PC): scanned questions on their pictures' page, Add · delete button (v0.1.58)

- HSK 2 6-10 now on page 3 (were listed on page 2); labelled question menu
  and an Add a question on this page button.

### 2026-12-02 — Claude (BUILD chat, PC): paper scanner for every HSK level, add/remove questions (v0.1.57)

- Scanner follows the format of HSK 1, 2, 4, 5, 6 (pictures per question,
  pinyin above, groups, two columns); HSK 3 unchanged (79/80).
- Proofread screen: add, delete and renumber questions; a picture on any
  question.

### 2026-12-02 — Claude (BUILD chat, PC): own address easy-study.id

- easy-study.id connected (owner, Hostinger + Firebase); app links, CORS
  and docs switched. Waiting on the owner: functions deploy, CORS, www
  redirect, Midtrans finish URL.

### 2026-12-01 — Claude (BUILD chat, PC): classmate names, app errors, data fixes, PC emulator (v0.1.56)

- Classmates by Chinese name; App errors screen; no ghost assignments; bank
  index in a transaction; rules tests pass in full on the PC (TEMP fix).
- Owner deployed all functions + Firestore rules the same day. Waiting on: a trial date.

### 2026-12-01 — Claude (BUILD chat, PC): unique voucher codes, faster teacher Dashboard, receipt PDF (v0.1.55)

- Monthly voucher counter (`reserveVoucherCode`), `LiveValues` for the
  teacher Dashboard, Receipt (PDF) on paid invoices.
- Owner deployed the three functions the same day.

### 2026-12-01 — Claude (BUILD chat, PC): right size on phones and tablets (v0.1.54)

- Phone bottom bar: 4 + More; top-bar buttons in a strip on phones; Payments
  and News headers wrap; nested-page action bars wrap.
- To confirm on live: admin Classes/Reports, teacher Dashboard load; student
  Payments session count.

### 2026-12-01 — Claude (BUILD chat, PC): voucher + invoice delete together, softer light mode, 易华 (v0.1.53)

- Paid invoices can be deleted with their voucher (kept on Discarded, not
  restorable); deleting a voucher discards its invoice; refused once used.
- Mark as paid shrinks the photo and shows a saving window.
- Light palettes toned down; landing shows 易华; old test password removed.
- Owner deployed the functions + Firestore rules the same day.

### 2026-11-26 — Claude (BUILD chat, PC): NAS backup setup rewritten (v0.1.52)

- Cloud Shell script + Cloud Scheduler export (no function) + read-only NAS
  account; NAS runs one Docker project that pulls nightly and keeps 7 days.
- Privacy policy mentions the backup copy on the centre's own device.
- Waiting on the owner: Step 1 (Cloud Shell) and Step 2 (NAS Docker).

### 2026-11-26 — Claude (BUILD chat, PC): payment photo download, upload live (v0.1.51)

- Owner deployed Storage rules + the two payment functions by the CLI's
  full path; the photo upload works on live.
- Payment photo window got a Download button.

### 2026-11-26 — Claude (BUILD chat, PC): one voucher per paid invoice, payment photo (v0.1.50)

- Fixed the second voucher made when a pending invoice already had a
  voucher from New voucher; vouchers opened on payment get a code.
- Mark as paid needs a photo (cash or transfer), kept in Storage
  `payment_proofs/`, viewable from Payments.

### 2026-11-26 — Claude (BUILD chat, PC): calmer colours (v0.1.49) and fonts (v0.1.48)

- Fonts: Noto Sans for text, Noto Sans SC Regular for Chinese, never bold
  (v0.1.48).
- Colours: Sepia for admins, Kertas for teachers, students and parents,
  each with a dark version (v0.1.49). Owner's choice from three options.

### 2026-11-26 — Claude (BUILD side session, PC): Answer sheet on every worksheet, v0.1.47

- Owner request: upload the answer PDF on a worksheet, the app fills in the
  keys, the admin only checks. Owner answers (asked first): official HSK,
  Standard Course and centre-made keys; one PDF per worksheet; text PDFs.
- Built: Answer sheet card + check screen, on-device reader (PDF text, picture
  pages through the paper reader), matching to questions and parts, Storage
  `answer_sheets/` (admin only). Details in `docs/CHANGELOG.md` and PLAN §6.

### 2026-11-26 — Claude (PLAN chat, Mac): v0.1.46 reviewed, demo video, Bab VI figures retaken

- **v0.1.46 (Build 9 part 2) reviewed and approved:** analyzer 16 infos,
  209 Flutter tests, all node suites, 87 rules tests (1 skipped); 82
  functions and 97 indexes on live equal the repo; the live bundle carries
  the build; no secret tracked. The new rule (`bank_sheets`: staff read, no
  client write) and the five new functions were read: the admin check, the
  loop guards (`onlyStampChanged`, `sameListFields`) and what the roster
  shows a student (their own numbers only) are right. Two notes that do not
  block, written in `docs/PLAN.md` §1: a merge write can bring back a
  deleted assignment as a ghost, and the worksheet index is not written in
  a transaction.
- **Demo video made (supervisor's point 3):** 6 min 22 s, 1920 × 1080,
  Indonesian captions, four parts (Admin, Guru, Murid, Guru menilai),
  filmed on the emulator with seed data by
  `docs/thesis/tools/video/make_demo_video.mjs`. The file stays in
  git-ignored `docs/thesis/local/video/`. Filmed on v0.1.45; the pages it
  shows did not change in v0.1.46 except the admin dashboard drill-downs,
  which the video does not open.
- **Bab VI figures retaken on v0.1.45** (all 37; the twelve in the book
  copied to `word/fig_6_N.png`) and the sentences before six of them changed
  to say what the new pictures show (promotion page, report period, closing
  dialog with the paper board, token and QR, 14 days of classes, finish
  time and share on the board). Both books rebuilt: 64 figures, 28 tables.
- **Owner:** press Rebuild list indexes, then Rebuild progress summaries
  (Org settings), and Rebuild user search if not done; upload the video and
  send the link for the yellow mark in Bab VI.

### 2026-11-26 — Claude (BUILD chat, PC): Build 9 part 2, the heavy lists (v0.1.46)

- Teacher Students tab, dashboard drill-downs, packages, question bank,
  History timeline, Grades, transcript and Timetable follow-up are paged;
  their numbers come from `progress_summary.roster`, assignment stamps,
  `bank_sheets` and package list fields kept by 5 new functions (82 live).
- Emulator: 29 of 29 student rows equal the old computation; Students
  reads ~54 documents instead of 224 on the seed.
- Owner once: Org settings → Rebuild list indexes, then Rebuild progress
  summaries. Report: `docs/PLAN.md` §6.

### 2026-11-25 — Claude (PLAN chat, Mac): supervisor's review, Build 9 planned

- **The supervisor reviewed the app and the book** (owner's message, 13
  points). Points 10 to 13 are about the app and became **Build 9** in
  `docs/PLAN.md` §4, marked NEXT: paged lists with a date range on every long
  list (audit log named), reports over a period of months, leaderboard time
  stamps with export and share, HSK simulation packages that can be sat again.
  The test-code part of the retakes waits for the owner's answer (first
  sitting counts, recommended, or best sitting counts).
- **Points 1 to 9 are about the book and the seminar** (`docs/PLAN.md` §7,
  with a page budget for the limit of 100 to 120 pages): Bab II longer with
  figures, Bab V with many diagrams, Bab VI only the important parts, five
  conclusions for the five objectives; later a presentation, the Artikel
  Ilmiah and a poster.
- **Done in the book today:** every mention of the AI coding tool is removed
  (Bab I §1.4 item 8, Tabel 6.1), as the supervisor asked; the Riwayat Hidup
  takes the owner's birth data and address from the git-ignored
  `docs/thesis/local/riwayat.json` and only for a book built into
  `docs/thesis/local/` (the repository is public); the ISTTS years start in
  2021. Fixed on the way: the template's sample address ("Jl. SMTown …") was
  still in the Riwayat Hidup because the match failed across two runs.
- **Real page count from Word on the PC:** 148 physical pages; 128 printed
  pages from Bab I to the Riwayat Hidup; Bab VI alone is 49. The budget in
  `docs/PLAN.md` §7 brings the printed pages to about 113 (Bab VI to 16,
  Bab II to 15).
- **Bab II extended:** eight own-drawn figures (Flutter layers, one code base
  to three platforms, the Firebase services, Firestore structure, the two
  access paths, transaction with retry and idempotent key, MVVM, the Snap
  payment sequence) from `docs/thesis/tools/make_bab2_figs.py`; about 2,940
  words; no new reference.
- **Bab VI trimmed to the important parts:** 16 screenshots and 8 program
  segments (rules, clash check, closeSession, typing matcher, finishExercise,
  promotion, voucher crediting, progress warnings), about 2,700 words
  instead of 7,330. The full chapter is kept in
  `docs/thesis/archive/BAB_VI_LENGKAP_2026-11-25.md` and all 37 screenshots
  in `docs/thesis/word/bab6_lengkap/` for an appendix and the video script;
  `tools/bab6_book.mjs` maps shot numbers to figure numbers. The book now
  has 46 figures, 28 tables, 8 segments. Bab VIII's skeleton says exactly
  five conclusions.
- After Build 9, retake figures 6.5, 6.7 and 6.14 and reread the
  finishExercise paragraph (retakes).
- **v0.1.42 (Build 9 session 1, `e9b2b5e`, `cbe4e39`, `56a4189`) reviewed on
  the Mac:** analyzer 0 errors, 0 warnings, 16 infos; `flutter test` 202 pass,
  2 skipped; every node suite passes; 75 functions on live (63 + 12) equal to
  the exports, with `rebuildLeaderboards` (admin only, audited); 24 indexes on
  live equal to the repo, with the new audit index; the live bundle carries the
  new strings; the APK is served; no secret tracked; rules unchanged. Read for
  safety: each attempt writes its own `exercise_results` document, one attempt
  open at a time inside a transaction; staff export only in the staff view, a
  student shares only their own card; the privacy page says so in both
  languages. Approved. Open for the owner: Rebuild leaderboards once, and the
  rule for sitting an HSK simulation again (simulations run only as test
  codes since 2026-11-16, so package retakes reach exam packages only).
- **v0.1.45 (Build 9 Then list part 1, `74067ad`, `7448c8e`, `944283a`)
  reviewed on the Mac:** analyzer 0 errors, 0 warnings, 16 infos; `flutter
  test` 204 pass, 2 skipped; 42 indexes and 77 functions on live equal to the
  repo; no function or rules change; APK served; no secret tracked. Approved.
  **Build 9 part 2 (the heavy lists) is written in `docs/PLAN.md` §4 and
  marked NEXT for a new BUILD session**, as the BUILD chat asked.
- **Bab V rebuilt with the UML set under the half-page rule:** 26 figures
  (2 architecture, 2 status, 3 sequence, 5 use case, 6 activity, 6
  collection structure, 2 page map), each with an introducing sentence and
  an explanation; the nine old figures were redrawn (six of them split), 11
  are new. Text brought up to Build 9: repeat sittings, paged lists with a
  date range, reports over a period; Tabel 5.11 names the new fields.
  **Bab III diagrams redrawn** the same way: 3.5 to 3.13 (rich picture in
  2, use case in 3, activity in 4). Generators: `make_bab5_figs.py` (parts
  a and b) and `make_bab3_figs.py` on `figkit.py`. The three long tables of
  Bab V stay in the chapter for now; they can move to an appendix when the
  page count is looked at. Book: 64 figures, 28 tables.
- **v0.1.44 (Build 9 session 2, `818c46e`, `e7bf12a`) reviewed on the Mac:**
  analyzer 0 errors, 0 warnings, 16 infos; `flutter test` 204 pass, 2 skipped;
  every node suite with the new `test_user_search.js`; 77 functions (64 + 13)
  and 34 indexes on live, equal to the repo; the bundle carries the new
  strings; the APK is served; no secret tracked; rules unchanged. Read for
  safety: the search index on a user document is recomputed by the trigger on
  every write, so a user cannot keep a forged value; the user's own profile
  rule compares fields and has no key list, so the new fields do not block
  profile edits; `rebuildUserSearch` is admin only and audited. Approved.
  **Owner must press Rebuild user search once on live** (until then the Users
  list shows only accounts written since the deploy). The Must list of Build 9
  is complete; the Then list (vouchers, news, test results, question bank and
  the rest) goes ahead before the video.
- **v0.1.43 (Build 9D test-code retakes, `df5e110`, `251e217`) reviewed on the
  Mac:** analyzer 0 errors, 0 warnings, 16 infos; `flutter test` 202 pass, 2
  skipped; every node suite; 75 functions on live, equal to the exports; the
  bundle carries the sitting strings; the APK is served; no secret tracked;
  rules and indexes unchanged. Read for safety: a new sitting needs the token
  of a different session and is decided inside the transaction; the review of
  a sitting is given only to its own student; only the latest sitting can be
  reset; the board, the promotion count and placement read the counting
  sitting only. Approved. Build 9 session 2 (the rest of the lists) is open.
- **Owner, second round 2026-11-26:** the supervisor says not to worry about
  the page count (looked at again at the end); Bab V takes option A (the UML
  set); **every diagram is at most half a page, two on a page with their
  explanations**; the video is made by the PLAN chat. New shared kit
  `docs/thesis/tools/figkit.py` (canvas 1000 px = 14 cm, at most 550 px
  high). Riwayat Hidup filled from the owner's CV and photo, private data in
  `docs/thesis/local/` only (`riwayat.json`, `foto.png`); the builder takes
  several work lines and the photo's own proportion.
- **The 120-page limit counts the front pages (owner, 2026-11-26).** Budget
  in `docs/PLAN.md` §7: 119 pages. **Bab VI cut a second time:** 12
  screenshots at 12 × 7.28 cm and 6 program segments, about 1,720 words,
  target 13 pages. After Build 9, retake figures 6.5 and 6.10.
- **Demo video:** the owner wants it from the emulator and asked whether the
  PLAN chat can make it. Tested: headless Chrome on the Mac records an MP4
  (H.264) from a canvas with no extra software, so a scripted, captioned
  walk-through is possible. To be made after Build 9 is complete.
- **Owner's rule for sitting a test code again (2026-11-26, in the BUILD
  chat): the first valid sitting counts** for the leaderboard, the promotion
  count and placement; later sittings are kept and marked as repeats. He also
  keeps HSK simulations in Tests only. Recorded in `docs/PLAN.md` §4, Build 9D.
- **Pages per chapter after the rework (Word):** I 10, II 15, III 14, IV 13,
  V 26, VI 20, VII 2, VIII 1, then the Daftar Pustaka and Riwayat Hidup; the
  budget table in §7 has the targets.
- **Book in Word after the rework:** 123 physical pages, about 104 printed;
  the Daftar Isi numbers are right once the pages are laid out before the
  fields are refreshed (no builder fault).

### 2026-11-25 — Claude (PLAN chat, Mac): Bab VI Implementasi drafted

- `docs/thesis/BAB_VI_IMPLEMENTASI.md`: 6.1 Implementasi Desain (Tabel 6.1 lingkungan; Gambar 6.1–6.37, one
  page per figure for public, admin, teacher and student pages) and 6.2 Implementasi Program (Tabel 6.2 code
  layout; Segmen Program 6.1–6.17 quoted from the running code with `// ...` for elided lines: main.dart,
  router redirect, rules, overlaps/conflicts, saveSchedule, bookingRefusal, closeSession, typing matcher,
  finishExercise, countsAt/promotionState, createInvoice, Snap token, Midtrans signature, creditDecision,
  warningsOf, fl_chart, player finish).
- Screenshots: `docs/thesis/tools/shots_bab6.mjs` (DevTools against the emulator bundle with the trial seed,
  looks up today's session, a booked class and a student with a test result itself; clicks for the teacher
  tabs, the report rebuild and the news dialog) and `clean_shots.mjs` (paints over the EMULATOR ribbon, crops
  the Auth warning bar). Builder: `md[6]`, Bab VI figures 13 × 7.9 cm.
- **v0.1.39, v0.1.40, v0.1.41 (c7ecef4, 8e7a0f5, 85164a4) reviewed on the Mac:** analyzer 17 infos; `flutter test`
  186 pass + 2 skipped; all twelve node suites pass; functions diff is `shareContext` (lesson text sent once) and
  `fill_blanks` scoring per blank through `matchHanzi`, no new access path; rules unchanged; no tracked secrets;
  live `main.dart.js` from 10:12 UTC carries the fill-in-the-blanks strings; APK served; 74 functions on live.
  PLAN.md §1 Live line moved to v0.1.41. The BUILD chat's five recommendations (PLAN.md §6, a592cb4) go to the
  owner: password reset first (docs/OWNER_PROCEDURES.md §C), the Standard Course live walk, the 组词 points decision.
- Book: 59 figures, 28 tables, 17 segments, 8 algorithms, 4 formulas. Seen while shooting: the student's
  class page lists classmates by first name, not by Chinese name (owner decision 2026-11-16); told the BUILD chat.
### 2026-11-26 — Claude (BUILD chat, PC): Build 9 Then list, part 1

- News, test sessions and results, declined promotions, student exercise
  results and Vouchers paged; the bell reads only the newest notices.
  Released v0.1.45 (hosting + indexes). Part 2 (the heavy screens) listed
  in PLAN §6.

### 2026-11-26 — Claude (BUILD chat, PC): Build 9 session 2

- Payments, Users (search as a query), marking queue and History are read
  25 a page with a date range. Released v0.1.44 (indexes, two new
  functions, hosting). Owner: press **Rebuild user search** once.

### 2026-11-26 — Claude (BUILD chat, PC): test-code retakes (Build 9D)

- Owner answered in the BUILD chat: HSK simulations stay in Tests; for a
  code sat again, the first sitting counts. Built and released v0.1.43
  (functions + hosting): a second sitting through a new session, marked as
  practice; board, promotion and placement keep the first valid sitting.

### 2026-11-26 — Claude (BUILD chat, PC): Build 9 session 1

- Supervisor's app remarks (PLAN §4 Build 9): paged audit log with a date
  range, Reports over a period (March–December), leaderboard finish time,
  export and share, timed exam packages may be sat again. Released v0.1.42;
  functions, an index and hosting deployed. Owner: press **Rebuild
  leaderboards** once. Open question on HSK Simulation packages in PLAN §6.
- Also counted the thesis book in Word for the PLAN chat: 148 pages
  (128 printed), table of contents shows "8" on every BAB line.

### 2026-11-25 — Claude (BUILD chat, PC): recheck and four fixes

- Owner asked to recheck everything and send recommendations to the PLAN
  chat. All checks green; four small bugs fixed (v0.1.41, hosting only).

### 2026-11-25 — Claude (BUILD chat, PC): review answers (fill in the blanks)

- Owner has the review answers: new type Fill in the blanks, one answer
  per blank, checked automatically. Release v0.1.40.

### 2026-11-25 — Claude (BUILD chat, PC): Standard Course scanner

- Owner sent Bab 1 of HSK Standard Course 3 (textbook + workbook) and its
  recording, asked for a scanner like the HSK one. Seven questions asked
  and answered (see CHANGELOG). Built and released as v0.1.39
  (functions and hosting).

### 2026-11-24 — Claude (BUILD chat, PC): Scan paper reads worksheets

- Owner: all ten sample worksheets gave "No questions were found" on Scan
  paper. Scan paper now hands non-HSK files to the worksheet reader.
  Release v0.1.38 (hosting only).

### 2026-11-24 — Claude (BUILD chat, PC): .mpeg recordings accepted

- Owner's H326202Z recording (`.mp3.mpeg`) was refused; the picker now
  accepts it. Release v0.1.37 (hosting only).

### 2026-11-24 — Claude (BUILD chat, PC): Exam hidden, Standard Course, recording required, remove test codes

- Owner asked: remove Exam, rename to Standard Course, question type HSK,
  listening required for HSK and Standard Course, a remove button on test
  codes. Release v0.1.36 (rules and hosting).

### 2026-11-24 — Claude (BUILD chat, PC): answer key box pre-filled

- Owner asked that the Answer key box show the answers the worksheet
  already has. Release v0.1.35 (hosting only).

### 2026-11-24 — Claude (BUILD chat, PC): word-order and character answers, Standard Course

- Owner asked: an answer for word order, the character for pinyin
  questions, a new type "HSK Standard Course" with its audio, and the audio
  must work.
- Release v0.1.34 (hosting only), see the CHANGELOG entry.

### 2026-11-24 — PLAN chat (Mac): owner's first check of the Word book

- **Owner corrections applied** (`docs/thesis/tools/build_book.py`, `docs/thesis/BAB_I_PENDAHULUAN.md`, book rebuilt):
  name **WILSIN** in capitals on the cover, pengesahan, pernyataan and riwayat hidup (no longer yellow);
  abstract numbers filled with the proposal's targets (24 scenarios, 35 respondents fixed; 24 of 24 passed,
  100 % typing accuracy on 200 answers, SUS 75 stay yellow until the trial); Bab I §1.4 lists **Claude Code**
  as software point 8 (owner decision: AI help is stated; the `[ISI]` note to ask the supervisor is gone).
- **Gambar 3.5 rich picture drawn** (`docs/thesis/word/fig_3_5.png`, static SVG rendered with headless Chrome,
  1400 × 1000, placed at 14 × 10 cm): five actors, four tools, every flow of §3.3.1, the clash mark and four
  thought bubbles. The builder now places any `word/fig_<bab>_<n>.png` as the picture of that figure
  (`FIG_SIZE_CM` for sizes); the other Bab III figures stay yellow boxes.
- **Plan for Daftar Algoritma and Daftar Segmen Program** written into `docs/thesis/README.md` and as yellow
  notes in the Bab V and VI skeleton: 8 algorithms (pseudocode of the server rules: clash check, booking,
  close session, typing matcher, HSK marks, promotion, placement, progress warnings) and 15 program segments
  (Flutter init and role routing, rules, scheduling, booking, close session, matcher, finishExercise,
  promotion, Midtrans, progress, fl_chart, exercise player). Campus rules copied from the criteria file.
- **Open with the owner:** what "3.2.2 before its not existed" means (no teacher scheduling in the old
  system, or only no spreadsheet screenshot for Gambar 3.2); the approved proposal §IV.A point 2 says the
  admin asked availability by chat and kept the schedule in a spreadsheet.
- Checks: package valid, 127 bookmarks all resolved, 2 figure relationships, list point 8 shares the list
  numbering of points 1–7. Pages after the cover are still checked by structure only (no Word on the Mac).
- **Bab V drafted (owner: "go"):** `BAB_V_DESAIN_SISTEM.md` from proposal §IV.B–H and the code as built
  (collections, functions, settings switches, waiting list, level checklists, placement, Standard Course):
  12 sub-chapters, Algoritma 5.1–5.8 as numbered pseudocode in the campus format (builder renders
  `Algoritma x.y` blocks with the template's `01:` numbering and lists them in Daftar Algoritma; the same for
  `Segmen Program` blocks later), Rumus 5.1–5.2 as equations, Tabel 5.1–5.13 (jadwal vs sesi, checks, voucher
  example, exercise vs test, question forms, matcher examples, levels, HSK formats, promotion example,
  warnings, 25 collections with fields, access rules, 74 functions by area), Gambar 5.1–5.9 drawn as SVG
  (architecture, use cases per role, four activity diagrams, sitemap). Tabel 3.2 filled (22 / 24 / 8 of 54).
  Book: 22 figures, 26 tables, 8 algorithms, 4 formulas, 166 bookmarks, 41 `[ISI]` left.
- **v0.1.38 (a987075) reviewed on the Mac:** hosting only; analyzer 17 infos; `flutter test` 174 pass + 2
  skipped; no functions or rules change (74 on live); no new tracked secrets; live `main.dart.js` carries the new
  snackbar text; APK still served (114,190,060 bytes). Scan paper now hands a file without `第 a-b 题` blocks to
  `reviewWorksheetFile`; the admin/web gate still holds in `WorksheetImportService.extractTextFromWorksheet`
  (`ensureSupported()`), and Scan paper itself is admin-only. Known cost: a scan with no text layer is OCR'd twice.
- **v0.1.37 (3c06be8) reviewed on the Mac:** hosting only; analyzer 17 infos; `flutter test` 174 pass + 2
  skipped; no tracked secrets; live bundle from 10:31 WIB; APK still served. The audio picker's new extensions
  map to `audio/*` types, which the Storage rule for question-bank media already accepts.
- **Owner's five answers applied:** founded 1992 (records from 1994), eleven sessions a week (Mon 1, Tue 2,
  Wed 2, Thu 1, Fri 2, Sat 3, Sun 0; a session with fewer than three students is cancelled), teacher levels
  W1 HSK 1–3, S HSK 1–5, M HSK 5–6, W2 HSK 1–4 (Tabel 3.1 lost its "hari mengajar" column: no teacher schedule
  in the old system), about fifty simulation tests a month, UI language stays Indonesian and English with
  Chinese as future work. 61 `[ISI]` left (per-level student counts, Bab V–VIII notes, examiners, dates).
- **Bab IV drafted, Bab III completed from the owner's documents:** the owner answered the ten Bab IV
  questions and sent the Google Form (4 screenshots), a kwitansi, the Excel "Daftar Siswa Easy Study (2024)"
  (1,324 names since 1994; sheet Aktif 54 active students, 27 on 8 and 27 on 16 sessions) and "Rekap Absensi
  Murid" (33 running 16-session and 29 running 8-session terms; about 100 attendances a month in Oct and Nov
  2026), and the old score app https://student-hsk-score.netlify.app ("Nilai Simulasi HSK", so the proposal was
  right). Bab III: address from the kwitansi header, roles of admin T and teachers W, S, M, W, Google Form
  fields as Tabel 3.3 (prices Rp3.950.000 / Rp2.450.000, two-month validity), Gambar 3.4 = the old web app
  (figures 3.4–3.7 became 3.5–3.8), Tabel 3.4 problems reordered by the owner's ranking. Bab IV
  (`BAB_IV_ANALISA_SISTEM.md`): facts, document table, new students per year 2019–2026 from the Excel, package
  table, problem-to-need mapping, comparison tables from the proposal (Teach 'n Go, HelloChinese, Jesslyn),
  requirements per role and non-functional; Gambar 4.1–4.4 (form page, kwitansi and Excel excerpts with
  personal data blurred). Only aggregates from the Excel files are in the book; the files themselves stay out
  of the repo. Book: 13 figures, 13 tables, 137 bookmarks, 75 `[ISI]` left.
- **v0.1.36 (98151f6) reviewed on the Mac:** analyzer 17 infos; `flutter test` 174 pass + 2 skipped; `node
  --check` ok; no tracked secrets; live bundle from 09:39 WIB; APK still served. **Rules tests 85 pass, 1 fail:**
  the suite still asserts that an admin cannot delete `test_codes/{id}` while the rule now says
  `allow delete: if isAdmin()`; the BUILD chat fixed the test in 6763fb3 (admin delete succeeds, teacher delete
  fails) and the Mac run is back to 86 pass, 0 fail, 1 skipped. The rule is
  acceptable for an admin-only action: `removeCode` checks `test_sessions`, `test_results` and
  `placement_results` (all staff-readable) and hides a used code instead of deleting it; a server-side callable
  would make that guarantee client-independent (noted to the BUILD chat).
- **v0.1.35 (9fbf606) reviewed on the Mac:** hosting only, six files; analyzer 17 infos; `flutter test` 171 pass
  + 2 skipped; `node --check` ok; no tracked secrets; live bundle from 09:22 WIB; APK still served.
- **v0.1.34 (ae29dc1) reviewed on the Mac:** hosting only; analyzer 17 infos; `flutter test` 170 pass + 2
  skipped; node tests pass; no tracked secrets; live bundle from 09:07 WIB carries "HSK Standard Course"; APK
  still served. `storage.cors.json` (f2ca003) allows GET and HEAD from our two hosting origins and the emulator
  bundle only; the owner applied it from Cloud Shell on 2026-11-24 (BUILD chat checked the header; the command
  stays in `docs/OWNER_PROCEDURES.md`).
- **v0.1.33 (3f1519a) reviewed on the Mac:** analyzer 17 infos; `flutter test` 168 pass + 2 skipped; node tests
  pass; rules tests 86 pass, 1 skipped; no tracked secrets; 74 functions on live (`onExerciseResultForPath`,
  `onLevelPathWritten`); APK still served. Rules read: `level_paths` staff read / admin write, `paper_drafts`
  admin only, Storage `paper_drafts/{uid}/{file}` admin only with PDF type and a 60 MB cap. `pathProgress` is pure
  (exercise item = best final score at or above its minimum, test item = a final, valid, passed, non-placement
  result of that code); the triggers only call `syncPromotion`. The waitlist "already" nit is fixed.
- **Bab III finished from the owner's sixteen answers:** one admin, four teachers (two teach each session,
  mixed levels, the rest stand by), the owner (the author's mother) only gets payment notices; registration by
  WhatsApp or walk-in (some via Instagram), no free trial, data through a Google Form, level by the student's
  choice (Beginner or a short oral test); packages 8 or 16 sessions by transfer or cash, transfer proof forwarded
  to the owner, paper receipt, Excel of active vouchers, sessions deducted the next day from the paper list,
  admin reminds about expiring packages; the admin posts tomorrow's session list after the 18:00 class; tests
  when the teacher sees the need, printed past HSK papers (about 14 years of them), teacher supervises and
  plays the audio, pass about 60 % per part, promotion after 2–3 passed tests plus exercises, told orally;
  Gambar 3.3 is the official HSK result page (format reference), not the old web app. §3.1, §3.2.1, §3.2.2,
  §3.2.4 rewritten; Gambar 3.5 (use case), 3.6 and 3.7 (activity, swimlanes) drawn as SVG and placed; the
  Mermaid drawing aids removed. Open: does the old "Nilai Simulasi HSK" web app (project `easy-study-hsk`)
  really exist, or were simulation scores kept on paper or in Excel? Asked in chat.
- **v0.1.32 (6d65b92) reviewed on the Mac:** analyzer 17 infos; `flutter test` 165 pass + 2 skipped; node tests
  pass (scheduling covers the waiting list); rules tests 85 pass, 1 skipped; no tracked secrets; 72 functions on
  live (`joinWaitlist`, `leaveWaitlist`, trigger `onSessionSeatsChanged`); APK still served after the PC deploy.
  Read: `waitlist/{sessionId}_{studentId}` readable by the student, a linked parent and staff only, written by
  functions; `joinWaitlist` goes through `requireBookingCaller` and every booking check but the seat
  (`waitlistRefusal`); the trigger books the queue in `createdAt` order with the normal booking transaction and
  stops at "full". Nit sent to the BUILD chat: two seat changes at once could make the second attempt hit
  "already" and send a needless "could not book you" notice.
- **Fourth round (e3abac3, v0.1.31) reviewed on the Mac:** analyzer 17 infos; `flutter test` 165 pass + 2
  skipped; `node --check` and the 12 node tests pass (payments covers discarded invoices); no tracked secrets;
  69 functions on live with `discardInvoice` (admin only through `requireAdmin`, reason capped at 300, a paid
  invoice cannot be discarded, restore puts the old status back, audit written; a payment that lands on a
  discarded invoice still credits the sessions and tells the admin). No rules change. The PC's web-only deploy
  kept the APK (`/downloads/easy-study.apk` still the APK content type).
- **Owner's third check:** class times in the old system = an agreed day per student, but students pick any
  session by writing their name on the daily session list the admin posts in the student WhatsApp group
  (§3.2.1 rewritten, no yellow left there); Gambar 3.1 is now that WhatsApp list (names, number and avatar
  blurred), Gambar 3.2 the paper attendance sheet (cropped to the paper, names readable as the owner asked),
  Gambar 3.3 the HSK score page (name, Chinese name and candidate numbers blurred); blurring done with a
  headless-Chrome overlay (`scratchpad` only), crop with `sips`. §1.5 says implementation = coding, Agustus 2026
  (first commit 2026-08-05, yellow) to November 2026. Use case and activity diagrams (3.5–3.7) wait for the
  owner's answers to the questions asked in chat.
- **Owner's second check (uploaded his edited book):** his edits ported into the builder (examiner lines removed
  from the pengesahan page, sidang month, pernyataan date and the tab before "Yang Membuat Pernyataan", prodi
  line "Prog Prof S1 Informatika"); English month names made Indonesian (JANUARI 2027, 28 Desember 2026, yellow
  to confirm). **Old system had no teacher scheduling at all** (owner): Bab III §3.2.2 and Gambar 3.2 and 3.8
  removed, sections and figures renumbered (rich picture is Gambar 3.4, `word/fig_3_4.png`, redrawn without the
  schedule flows), §3.2.1 says how class times were agreed (one yellow sentence to confirm), Tabel 3.3 row 1,
  use case and rich-picture text, Bab I §1.1 and §1.5 and both abstracts reworded. The approved proposal §IV.A
  point 2 still describes a spreadsheet schedule; the owner should mention the correction to the supervisor.
- **APK published (owner: "publish the APK"), v0.1.30 reviewed:** the APK was rebuilt from 3169334 (new pencil
  icon) and published with `scripts/deploy_web.sh --no-keys` from the Mac at 06:34 WIB after the PC's v0.1.30
  deploy (functions 68 with `deleteMyAccount`, /privacy). Live: `/downloads/easy-study.apk` returns 200 with the
  APK content type (109 MB), the bundle carries the APK link, "Write from the recording" and "Delete my account",
  the Whisper encoder is served. Checks on 3169334: analyzer 17 infos, `flutter test` 162 pass + 2 skipped (the first run after my `flutter clean` failed the PDF probe test: the clean had removed `.dart_tool/native_assets.yaml`, which the pdfium loader needs under `flutter test`; one throwaway `dart run` of a script importing `pdfium_dart` writes it again),
  `node --check` and the 12 node tests pass; `deleteMyAccount` read: signed-in student or parent only, sign-in at
  most 10 minutes old, shared `deleteAccountCore` unlinks parent and child, records stay. The privacy page
  publishes the centre's phone and Instagram only. 7157d16 (BUILD chat) makes `--web-only` deploys keep the
  live APK, so no Mac redeploy is needed after a PC web deploy.
- **Round three and Q7 reviewed on the Mac** (d04d962 and e637636, release v0.1.29): analyzer 17 infos;
  `flutter test` 162 pass + 2 skipped; `node --check` and the 12 node tests pass; rules tests 84 pass, 1
  skipped; no tracked secrets; `firebase functions:list` 67 with `promoteStudent` and `onAnnouncementCreated`;
  live `main.dart.js` from 06:03 WIB carries "More figures", "Promote a student" and "Write from the
  recording"; the Whisper encoder (92 MB) is served from `/asr/`. Security read: `promoteStudent` checks the
  admin role, limits the reason, reads before it writes and closes open recommendations; the announcement
  trigger writes one deterministic notice per role; `fetch_whisper.mjs` pins every tarball and model file by
  SHA-256 and the browser never calls an outside service. Note for the owner: hosting grows by about 270 MB
  and each admin browser downloads that once (Blaze bandwidth is 10 GB a month free, then USD 0.15 a GB).
- **Q8 (APK):** the live `/downloads/easy-study.apk` is gone (the PC's web-only deploys are full snapshots);
  the keystore is only on the Mac, so the release APK was rebuilt here with the deploy script's defines:
  `build/app/outputs/flutter-apk/app-release.apk`, 114 MB, 06:11 WIB, from e637636. The first two builds
  failed with "cannot find symbol FlutterFirebaseStoragePlugin": the storage plugin's incremental Kotlin
  output under `build/firebase_storage/` dated from October and held only the pigeon classes; `flutter clean`
  fixed it (no code or Gradle change; `android.builtInKotlin=false` was already in `gradle.properties`).
  Publishing it (hosting deploy from the Mac, web + APK, `scripts/deploy_web.sh --no-keys`) waits for the
  owner's word in the PLAN chat.

### 2026-11-24 — Claude (BUILD chat, PC): scan drafts and answers, level checklists

- Owner asked: the clock does not move; drafts of unfinished scans; the
  save error; the right answer beside each question; choices as proper
  multiple choice with a tick; shuffled choices; the paper's matching
  layout; X asks first; a level checklist with a progress bar.
- Release v0.1.33 (74 functions), see the CHANGELOG entry.

### 2026-11-24 — Claude (BUILD chat, PC): profiles, waiting list

- Owner said "yes, build them" to the recommendations: teacher and parent
  profile pages, the discard pop-up on the remaining forms, and a waiting
  list for full classes. Release v0.1.32 (72 functions).

### 2026-11-24 — Claude (BUILD chat, PC): owner requests, fourth round

- Owner asked: the missing box E in the paper reader, easier page
  browsing, a pop-up before discarding edits, a Mixed skill section,
  discarding invoices with a reason, optional News end date and holiday
  notices, a class page, a compact student profile with photo and
  history, news and a clock on the dashboard.
- Built in release v0.1.31 (69 functions), see the CHANGELOG entry.

### 2026-11-24 — Claude (BUILD chat, PC): App Store preparation (Q9 option B)

- Owner chose an App Store app. Built what Apple needs from the code side:
  icon, iOS settings, in-app account deletion, a privacy policy page, and
  a build script. Release v0.1.30 (68 functions).
- The owner's steps (Apple Developer account, Xcode, signing, App Store
  Connect, TestFlight) are in `docs/IOS_SPEC.md`.

### 2026-11-24 — Claude (BUILD chat, PC): owner requests, third round

- Owner asked: a calmer admin dashboard; cancelled classes gone from the
  calendar; announcements on their own page for everyone; answers to Q6
  (leave), Q7 (generate listening scripts), Q8 (rebuild the APK), Q9 (iOS,
  specify), Q12 (the admin may just promote).
- Built in release v0.1.29 (67 functions), see the CHANGELOG entries. iOS
  options written in `docs/IOS_SPEC.md`. Listening scripts are written
  from the recording in the browser (Whisper small, Q7).
- Checked: analyzer 17 infos, `flutter test` 162 pass, node tests, flow
  test 103 steps, emulator walk.

### 2026-11-23 — Claude (BUILD chat, PC): owner requests, second round

- Owner asked: a bigger, clearer Timetable rules dialog; several teachers
  per class; drop the teacher recap ("teachers are always ready");
  Indonesian holidays on the calendar with an open/closed decision; close a
  class with fewer than 3 students; announcements on the home pages; no
  class-day picker at purchase; compare the paper attendance board at close.
- Built in release v0.1.28 (65 functions), see the CHANGELOG entry. The
  minimum-students rule is off on live until the owner types a number.
- Checked: analyzer 17 infos, `flutter test` 160 pass, rules tests 84 pass,
  flow test 101 steps, emulator walk.

### 2026-11-23 — Claude (BUILD chat, PC): owner requests + After-Build-8 follow-ups

- Owner asked (with two screenshots): delete button on the quick sign-in
  list, change own password, timetable clash at 16:31 after a 16:30 class,
  Recheck, delete a weekly schedule, automatic session start, late students
  joining, then "build the rest". All built in release v0.1.27 (63
  functions): see the CHANGELOG entry of the same day.
- Checked: analyzer 17 infos, `flutter test` 156 pass, node tests, flow
  test 97 steps, an emulator walk of the new screens.

### 2026-11-23 — PLAN chat (Mac): thesis requirements summarised

- Read the owner's own documents: the revised proposal packet (form F-048,
  the four reviewers' conditions and the sidang decision of 2026-10-07 with
  the answers, the proposal itself), the campus book kit (`CEK BUKU MANDIRI
  V4`), the BAA PDF guide, the campus forms and a finished campus book as a
  model.
- Wrote `docs/THESIS_BOOK_GUIDE.md`: the contract with the examiners, the
  trial promise, the chapter plan with sources, the name mapping from the
  proposal to the code, the format rules, the PDFs, the forms (10
  consultations, 3 + 5 seminars attended, pra-seminar), the order of work
  and the inputs still owed by the owner. `docs/PLAN.md` §7 points to it.
- Drafted Bab I Pendahuluan, Bab II Teori Penunjang and Bab III Proses
  Bisnis in Indonesian from the proposal text (`docs/thesis/`), with the
  Daftar Pustaka re-sorted alphabetically and Mermaid sketches as drawing
  aids for the old-system diagrams.
- Reviewed v0.1.27 (BUILD chat, owner requests and the After-Build-8
  follow-ups): analyzer 17 infos, 156 Flutter tests, node and tool tests,
  rules tests 81 pass and 1 skipped; live 63 functions and the new
  strings in the bundle; security read of `deleteSchedule`, the placement
  retention job, the change-password flow and the visitor token limits.
  Note in PLAN §1; owner live step: Timetable rules gap 15 → 0.
- Reviewed v0.1.28 (second round: holidays, announcements, helper
  teachers, readiness switch, minimum students, board compare): analyzer
  17 infos, 160 Flutter tests, node tests, rules tests 84 pass and 1
  skipped, live 65 functions and 23 indexes, bundle checked, rules diff
  read. Thesis note in PLAN §1: switch teacher readiness on before the
  trial.
- The BUILD chat then made both trial seeds switch readiness on (381a982);
  proven here with `firebase emulators:exec`: `seed_trial.py emulator` writes
  `settings/scheduling` with `teacherReadiness: true`, `minStudents: 0`, gap 0.
  The live seed is parse-checked only (needs credentials at the trial).
- No code, rules or functions changed. Nothing to deploy.

### 2026-11-21 — Claude (PLAN chat, Mac): Build 8 reviewed; the eight thesis builds are done

- Pulled Build 8 (v0.1.26) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 152 pass and 2 skipped, node tests (+ `test_reports.js`,
  `tool/test_sus_score.mjs`, `tool/test_import_questions.mjs`), rules tests
  81 pass and 1 skipped. Live: 60 functions, 23 indexes equal to the repo,
  the bundle carries the monthly report; the GitHub checks are green.
- Read: `reports` admin-read and functions-write; the workflow has no
  secret; the live trial seed takes a key by path and keeps names and
  passwords in git-ignored files; the emulator-only sign-in is not in the
  live bundle. One hygiene item: a `.pyc` file was committed.
- Plan: Build 8 done; **nothing marked NEXT**. PLAN.md §4 gained "After
  Build 8": the owner's live tasks in order, the trial steps, the small
  follow-ups, the book inputs. The hourly check loop of the PLAN chat
  stops here.

### 2026-11-21 — Claude (BUILD chat, PC): Build 8 dashboard, trial kit, screenshots

- Built Build 8 (release v0.1.26): the admin dashboard's six duty cards,
  the monthly report, automatic checks on GitHub, the trial seed (emulator
  and live), the question import and checklist, task sheets and SUS, the
  screenshot pass.
- Checked: analyzer 17 infos, `flutter test` 152 pass, rules tests, node
  tests, flow test 91/91.

### 2026-11-21 — Claude (PLAN chat, Mac): Build 7 reviewed, Build 8 is NEXT

- Pulled Build 7 (v0.1.25) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 150 pass and 2 skipped, node tests (+ `test_teaching_day.js`),
  rules tests 80 pass and 1 skipped. Live: 58 functions, 23 indexes equal
  to the repo, the bundle carries the Schedule screen.
- Read: the close is one idempotent transaction with a fixed-id ledger;
  check-in, close and cancel are limited to the session's teacher or an
  admin; jobs claim their work in transactions; the life fields are
  function-only in the rules. The six choices are accepted; one follow-up
  (a zero result for a forgotten exam attempt) went to Build 8's "Then".
- Plan: Build 7 done, **Build 8 (dashboard, monthly report, GitHub checks,
  trial kit, screenshot pass) NEXT**; the spec holds against the report.

### 2026-11-21 — Claude (BUILD chat, PC): Build 7 the teaching day

- Built Build 7 (release v0.1.25): check-in with server time, the close
  in one idempotent transaction with the voucher ledger, substitutes and
  cancellations, confirmations and change requests, reminders and late /
  unclosed flags, the monthly teacher recap, voucher reconciliation, the
  teacher Schedule screen and the admin Follow-up.
- Checked: analyzer 17 infos, `flutter test` 150 pass, rules tests 80
  pass, node tests (+ `test_teaching_day.js`), flow test 89/89.

### 2026-11-21 — Claude (PLAN chat, Mac): Build 6 reviewed, Build 7 is NEXT

- Pulled Build 6 (v0.1.24) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 146 pass and 2 skipped, node tests (+ `test_scheduling.js`),
  rules tests 77 pass and 1 skipped. Live: 45 functions, 23 indexes equal
  to the repo, the bundle carries the timetable and booking.
- Read: schedules and generated sessions are functions-only; the conflict
  check runs in a transaction with lock documents; booking is one
  transaction limited to the caller's own account or child; students lost
  the direct attendance writes. Two deviations accepted (shared timetable
  reads; class day on the voucher form).
- Walked the new screens on the emulator from the Mac (the BUILD chat had
  not): the Timetable (week grid with a horizontal scroll, list, availability with the day off), the New schedule form, where a Monday 16:00 class in Main for Andrea was refused with "Main is taken by Kelas A on Monday 16:00–17:30" and five free times, Save disabled; the student home list of the next 14 days with **Book**: "Booked." appeared, the row turned to **Cancel** and the seats went from 7 of 8 to 6 of 8; the same list at 375 px. All fine. One finding for Build 7: the admin Classes calendar shows no generated sessions (it lists one-off sessions only), so the admin finds them on the Timetable screen for now.
- Plan: Build 6 done, **Build 7 (the teaching day) NEXT**; the class day
  in the buy sheet moved to Build 7's "Then".

### 2026-11-21 — Claude (PLAN chat, Mac): Build 5 reviewed, Build 6 is NEXT

- Pulled Build 5 (v0.1.23) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 144 pass and 2 skipped, node tests (+ `test_payments.js`,
  MT-01 to MT-04), rules tests 73 pass and 1 skipped. Live: 40 functions,
  20 indexes equal to the repo, the bundle carries the buy sheet.
- Read: self-purchase is limited to the buyer's own account or linked
  child, terms required, server-side amount kept; the Snap stub applies
  only on the emulator; no secret or `.local` file is tracked. No change
  asked.
- Plan: Build 5 done, **Build 6 (weekly timetable and booking) NEXT**; the
  spec holds against the Build 5 report (`sessionsBooked` exists on new
  terms). The owner's sandbox E2E (MT-05) is in the §1 table.

### 2026-11-21 — Claude (PLAN chat, Mac): Build 4 reviewed, Build 5 is NEXT

- Pulled Build 4 (v0.1.22) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 140 pass and 2 skipped, node tests (+ `test_progress.js`),
  rules tests 71 pass and 1 skipped. Live: 39 functions, 20 indexes equal
  to the repo, the bundle carries the report screens.
- Read the rules and functions: the summary is functions-only; notes are
  shaped and tied to the student's own teacher; notices once per 7 days;
  the rebuild is admin-only. No change asked.
- Recorded the owner's standing go (said in the BUILD chat) in PLAN.md §1.
- Plan: Build 4 done, **Build 5 (voucher packages and self-purchase)
  NEXT**, re-read against the Build 4 report: no change needed (Build 4
  already sends the voucher warning, so Build 5's job only expires).

### 2026-11-21 — Claude (PLAN chat, Mac): Builds 5 to 8 written in full

- While the BUILD chat builds Build 4, the PLAN chat wrote Builds 5
  (voucher packages and self-purchase, MT-01 to MT-05), 6 (weekly
  timetable, availability, conflict check with suggestions, session
  generation, booking through functions, JD-01, JD-02, VC-04), 7 (the
  teaching day: confirm, change request, check-in, idempotent close with
  the voucher ledger, substitutes, cancel, reminders, recap, VC-01 to
  VC-05) and 8 (dashboard, monthly report, GitHub checks, trial seed, the
  731-question checklist, task sheets, SUS, screenshot pass) out in full in
  `docs/PLAN.md` §4, each with Must, Then, Not and an acceptance walk.
- §5 gained Q17 to Q21 with the defaults those builds take. Each spec is
  re-read against the report of the build before it before it is marked
  NEXT.

### 2026-11-20 (night) — Claude (PLAN chat, Mac): Build 3 reviewed, Build 4 is NEXT

- Pulled Build 3 (v0.1.21) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 135 pass and 2 skipped, node tests (+ `test_placement.js`),
  rules tests 68 pass and 1 skipped.
- Read the rules and the seven new functions: pending students are refused
  by rules and functions alike; `decideRegistration` is admin-only in one
  transaction; the visitor path is rate-limited per address, keyed by a
  hashed 128-bit key, staff-only to read, and never returns a key, a name
  or a number. Two notes (per-address token block in a classroom; the
  default minimum of codes written at approval), no change asked.
- Hosting is on hold on purpose: the new register form needs the new rules
  and the Approval buttons the new functions, so rules, index, functions
  and hosting go live together after the owner's go (PLAN.md §1 table).
- Plan: Build 3 done. **Build 4 (progress report: summary doc, five
  warnings, report screen for four roles, chart, PDF, daily notices)
  written in full and marked NEXT**, with defaults for §5 Q13 to Q16.

### 2026-11-21 — Claude (BUILD chat, PC): Build 6 timetable and booking

- Built Build 6 (release v0.1.24): weekly schedules with the conflict
  check and locks, generated sessions, booking through functions that
  reserve a voucher session, the admin Timetable, the student and parent
  booking lists, teacher availability and days off.
- Checked: analyzer 17 infos, `flutter test` 146 pass, rules tests, node
  tests (+ `test_scheduling.js`), flow test 78/78 (+8).

### 2026-11-20 — Claude (BUILD chat, PC): Build 5 vouchers and self-purchase

- Built Build 5 (release v0.1.23): students and linked parents buy
  voucher packages in the app (Midtrans Snap), paid invoices become
  vouchers with their validity and a ledger, a daily job expires old
  vouchers, admin invoice filters with totals.
- Checked: analyzer 17 infos, `flutter test` 144 pass, rules tests 73 pass,
  node tests (+ `test_payments.js`, MT-01..04), flow test 70/70, an
  emulator walk. The owner still runs the sandbox E2E on live (MT-05).

### 2026-11-20 — Claude (BUILD chat, PC): Build 4 progress report

- Built Build 4 (release v0.1.22): `progress_summary/{uid}` kept by
  functions (triggers + the daily job), the five warnings and the status
  label, warning notices once per 7 days, teachers' follow-up notes, one
  report screen (`fl_chart`, approved by the owner) for students, parents,
  teachers and admins, attention lists, the PDF, a rebuild button.
- Owner instructions this session: build the queue and deploy without
  asking; stop at 99% of the weekly limit (both in Claude's memory).
- Checked: analyzer 17 infos, `flutter test` 140 pass, rules tests 71 pass,
  node tests (+ `test_progress.js`), flow test 62/62, an emulator walk.

### 2026-11-20 — Claude (BUILD chat, PC): Build 3 registration approval, placement tests, rooms

- Built Build 3 (release v0.1.21): self-registered students wait as
  `pending` on `/waiting` until the admin approves them on Users →
  Approval (`decideRegistration`); the register form asks "Mulai dari HSK 1"
  or "Ikut tes penempatan" with an optional result code; placement sessions
  recommend a level on the Promotion screen; visitors sit placement codes
  from `/placement` with no account and get a result code; rooms list and
  teacher levels.
- Checked: analyzer 17 infos, `flutter test` 135 pass, rules tests 68 pass,
  node tests (+ `test_placement.js`), flow test 56/56 (PL-01, PL-02, the
  visitor path), an emulator walk at 1280, 400 and 360 px.
- Deployed the same day at the owner's go: rules, indexes and functions
  (34 on live), then hosting.

### 2026-11-20 — Claude (PLAN chat, Mac): Build 2B reviewed, Build 3 is NEXT

- Pulled Build 2B (v0.1.20) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 127 pass and 2 skipped, node tests (+ `test_promotion.js`,
  PN-01 6 of 6), rules tests 62 pass and 1 skipped.
- Read the rules and functions: the four new collections are written only
  by the trigger and `decidePromotion`; a student reads a board only for a
  code they sat; `decidePromotion` is admin-only in one transaction;
  `users.level` is closed to students; teacher bank writes follow
  `createdBy`. Live from the Mac: the bundle carries the new routes, 27
  functions, 18 indexes equal to the repo. No change asked.
- Plan: Build 2B done. **Build 3 (registration approval, placement tests
  in both ways, rooms, teacher levels) written in full and marked NEXT**,
  with defaults for §5 Q4, Q10, Q11 and Q12. The public-repository
  security item is still open for the owner.

### 2026-11-20 — Claude (BUILD chat, PC): Build 2B leaderboard, promotion, names

- Backend live the same day (owner said yes): rules, indexes and functions
  deployed; `onTestResultWritten` and `decidePromotion` created, 27
  functions on live.
- Built Build 2B (`4ee0f42`, release v0.1.20): leaderboard per test code,
  promotion count and the admin Promotion screen (approve / decline), the
  progress card and ranks on the student Tests tab, the two name labels,
  teachers editing their own bank questions, `users.level` admin-only.
- Walked it on the emulators (Indonesian dark, English light, 1280 px and
  360 px); fixed a cut name on the board at 360 px, the admin promotion
  notice opening Classes, student test notices pointing at a missing route,
  and a declined student's card staying on "waiting".
- Proof: analyzer 17 infos; `flutter test` 127 + 2 skipped; rules tests 62
  + 1 skipped; node tests; flow test 41/41. Report in `docs/PLAN.md` §6.
- Hosting deployed from the PC; rules, indexes and functions followed the
  same day (first bullet).

### 2026-11-19 — Claude (BUILD chat, PC): Build 1C functions deployed

- At the owner's go, ran `firebase deploy --only functions --project
  chinese-tracker` from the PC: exit 0, all 25 functions updated (Must 8:
  marking items of a supervised test also name the student's own teacher;
  only attempts started from now carry `studentTeacherId`).
- Checked: `startTest` answers "Sign in first." without a sign-in.

### 2026-11-18 — Claude (PLAN chat, Mac): Build 1C reviewed, Build 2B is NEXT

- Pulled Build 1C (v0.1.19) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 118, node tests, rules tests 57 pass and 1 skipped;
  `scripts/fetch_paper_ocr.mjs` downloads and verifies the same files on
  the Mac (SHA-256 pins hold), so a hosting deploy from the Mac still works.
- Read: the reader loads the model from our own hosting (`ocr/`), the
  practice paper is made-up text, `Download text` is admin + web, the only
  function change is `teacherIdsFor` (functions deploy open for the owner).
- Hosting at v0.1.19 was published from the PC; the PLAN chat checked the
  live site serves `paper_ocr_paddle.js` and the model.
- Plan: Build 1C done, Build 2B (leaderboard, promotion, names) is NEXT.
  The public-repository security item stays open for the owner.

### 2026-11-18 — Claude (BUILD chat, PC): Build 1C reader accuracy

- Wrote `docs/LIVE_TEST_BUILD_2A.md` (26 steps for the owner on live).
- Built Build 1C (`docs/PLAN.md` §4, report in §6): a practice HSK 3 paper
  from our own sentences with a truth file, measuring tools, and PaddleOCR
  (PP-OCRv5) in the browser as the reader's engine: 79 of 80 right as read
  on the practice paper in the measure, 78 in the app, against 37 before.
  Owner approved the downloads (onnxruntime-web, the model, the HSK lists)
  and shipping the model on hosting.
- Also: level and stray-mark flags, tone buttons, proofreading record,
  Download text, a picture-box fix, test marking items for the student's
  own teacher, indexes file equal to live.
- Proof: analyzer 17 infos; `flutter test` 118 (+2 with files); rules 57 + 1
  skipped; node tests; flow 32/32.
- Deploy: hosting from the PC; functions (Must 8) wait for the owner's go.

### 2026-11-17 — Claude (BUILD chat, PC): Builds 1B and 2A backend deployed

- The owner signed in to the Firebase CLI on the PC and asked the BUILD chat
  to deploy. Ran
  `firebase deploy --only storage,firestore:rules,firestore:indexes,functions --project chinese-tracker`:
  Storage rules (60 MB audio), Firestore rules (`marking_items`), the 2
  marking indexes, 25 functions (3 created: `markAnswer`,
  `resetTestAttempt`, `closeForgottenTestSessions`). Exit 0.
- Checked: the site answers 200; `markAnswer` and `resetTestAttempt` answer
  "Sign in first." without a sign-in.
- The deploy said 3 indexes on live are not in `firestore.indexes.json`;
  they were left alone (no `--force`).
- PC note: the Firebase CLI was installed inside the Claude app, so a
  normal terminal finds it only by its full path (CLAUDE.md, Known
  blockers).

### 2026-11-17 — Claude (PLAN chat, Mac): Build 2A reviewed, hosting live, Build 1C is NEXT

- Pulled Build 2A (v0.1.18) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 105, node tests (typing matcher, marking, PN-01 sample
  6 of 6), rules tests 56 pass and 1 skipped.
- Read the backend: `markAnswer` (role, queue owner, clamped rubric, one
  transaction), `marking_items` rules (admin and the named teachers read,
  functions write), the new question types reach the player without keys,
  `resetTestAttempt` admin-only with audit.
- Published hosting from the Mac (`--web-only --no-keys`). Open for the
  owner, one command for Builds 1B and 2A:
  `firebase deploy --only storage,firestore:rules,firestore:indexes,functions --project chinese-tracker`.
- Plan: Build 1C (reader accuracy) is NEXT and no longer waits for the
  owner (a practice paper made for the test gives a truth file); marking
  items of a test also go to the student's own teacher; Build 2B
  (leaderboard, promotion, names) is written in full.

### 2026-11-17 — Claude (BUILD chat, PC): Build 2A typing matcher and marking

- Built Build 2A (`docs/PLAN.md` §4, report in §6): typed hanzi and pinyin
  are matched with the proposal's rules (variants count, near misses get
  half and go to the teacher), new types `type_pinyin` and `essay`, free
  writing is 10 points and marked by a teacher with the rubric, one
  **Penilaian / Marking** queue for tests and packages, results wait as
  "Menunggu penilaian" until marked.
- Build 1 follow-ups: emulator password `emulator-only-7`, End test keeps
  typed answers, an hourly job closes forgotten sessions, admin Reset
  attempt, QR code of the token.
- Walked on the emulators in the browser pane (student, teacher, admin;
  English light and dark, Indonesian, 360 px). Fixed what the walk found:
  the end-test message count, the dialog text, the Marking page title, a
  wrapped rubric label.
- Proof: analyzer 17 infos; `flutter test` 105; rules tests 56 + 1 skipped;
  node tests; PN-01 fixture 6 of 6; flow test 32/32.
- Not deployed: the owner deploys rules, indexes and functions (command in
  the changelog), then hosting from the Mac.

### 2026-11-17 — Claude (PLAN chat, Mac): Build 1B reviewed, hosting live

- Pulled Build 1B (v0.1.17) and checked it on the Mac: analyzer 17 infos,
  `flutter test` 100, node tests, rules tests 53 pass and 1 skipped.
- Read the backend changes: the transcript is stored on bank questions
  (staff-only read), the player gets questions through `stripQuestion` (a
  fixed list of fields), so students receive the transcript only from
  `getTestReview` after the session is closed. Storage rule: `audio/*` under
  60 MB, every other file under 10 MB, staff only.
- Published hosting from the Mac (`scripts/deploy_web.sh --web-only
  --no-keys`); **Scan paper** is on live. Still open for the owner:
  `firebase deploy --only storage,functions:getTestReview --project chinese-tracker`.
- The reader's measured quality (about 37 of 80 questions right as read) is
  written into `docs/PLAN.md` as **Build 1C — Reader accuracy**, after Build
  2A. A quick check showed that reading without the English model changes
  nothing but the speed.

### 2026-11-17 — Claude (BUILD chat, PC): Build 1B built-in HSK paper reader

- Built Build 1B (`docs/PLAN.md` §4, report in §6): **Scan paper** reads a
  scanned HSK PDF in the browser (watermark removed, page mode 6, picture
  boxes by image analysis), builds 80 slots from the HSK format, and opens a
  proofreading screen; the answer key takes writing answers; recordings up
  to 60 MB; a transcript per worksheet shown in the review after the
  session.
- Walked on the emulators with the owner's paper `H326202Z` (kept in
  `local_papers/`, git-ignored): read in 30–32 s, 40/30/10, 11 pictures,
  saved, key, 12 MB recording, transcript, test code HSK 3, a session to the
  result card and the review.
- Proof: analyzer 17 infos; `flutter test` 100; rules tests 53 + 1 skipped;
  node tests; flow test 24/24.
- Not deployed: the owner deploys storage rules and `getTestReview` (command
  in the changelog), then hosting.

### 2026-11-17 — Claude (PLAN chat): why the AI scan fails, Build 1B

- Owner: nothing of Build 1 can be used without scanning a real HSK paper
  (`H326202Z`, 16 scanned pages) and the AI scan fails on live.
- Proven on the Mac: AI Logic answers `401 Firebase App Check token is
  invalid` without a token; the live site has no App Check key. The model
  name is valid. Fix: the owner creates the reCAPTCHA Enterprise key and
  registers it (10 minutes), the PLAN chat deploys with it.
- Also found: the listening recording is limited to 10 MB (too small for an
  HSK recording), and the importer drops questions it cannot build without
  saying so.
- `docs/PLAN.md` §4: new **Build 1B** (NEXT); Build 2A follows in the same
  session.
- Later the same day the owner decided: papers are read **inside the app,
  no outside API**, and each recording gets a transcript. Build 1B was
  rewritten as the built-in paper reader. Measured on the Mac with the
  app's own engine (tesseract.js 5): dense pages read well as scanned;
  sparse pages (word bank, word order, pinyin gaps) read well only after
  removing the coloured watermark and with page mode 6; pinyin tone marks
  are not read; pictures need image analysis. Numbers in the plan.
- The owner puts `H326202Z.pdf` on the PC in `local_papers/` (never
  committed).

---

### 2026-11-16 (night) — Claude (PLAN chat): Build 1 is live

- The owner ran `firebase deploy --only firestore:rules,functions` on the
  Mac: 7 test functions created, 15 updated, 22 on live.
- PLAN chat published hosting from the Mac
  (`scripts/deploy_web.sh --web-only --no-keys`). The Mac's `deploy.env`
  (placeholder text only) was removed first.
- Still off on live: AI paper scan and push (no App Check key, no web push
  key yet).
- Found: the Android APK is not on live. Web-only deploys publish without
  it and the landing page hides the download button. The last APK build is
  from 2026-11-12. Owner to decide when to rebuild and publish it.
- Next: the owner tests one real session on live, then says "go" in the
  BUILD chat for Build 2A.

---

### 2026-11-16 — Claude (BUILD chat, PC): Build 0 and Build 1

- Build 0 on the PC: Node 22 and firebase-tools installed (owner approved),
  analyzer / tests / rules / emulators / seed all run; PC quirks in
  CLAUDE.md (Flutter short path, JDK socket folder, `py`).
- Build 1 committed (029c9d8): supervised tests with test codes, part
  clocks, supervision, result card + PDF, review; 7 new functions, rules
  for 5 collections. Report in `docs/PLAN.md` §6.
- Not deployed: the Firebase CLI on the PC is not signed in; rules and
  functions wait for the owner's deploy command.
- Incident: an emulator reload signed the test admin in to live Auth
  (no data touched). Guarded now; details in PLAN.md §6.

---

### 2026-11-16 — Claude (PLAN chat): rundown, two-chat workflow, questions

- Backups confirmed on live: 3 nightly Firestore backups READY (13–15 Nov).
- Owner decision: plan in a Fable chat, build in an Opus chat. New
  `docs/PLAN.md` holds the state rundown, the build queue (nothing marked
  NEXT yet), 16 questions for the owner, and the report template. CLAUDE.md
  "Read first" and conventions point to it.
- Not done by the owner yet: `deploy.env` keys (AI Logic / App Check / push),
  Midtrans sandbox test, live tests of exam mode and the APK.
- Owner answered the 16 questions the same day. `docs/PLAN.md` rewritten:
  decisions (§2), the test-track design (§3), Build 0 and **Build 1 marked
  NEXT** in full, Builds 2–8 as outlines, open questions (§5), thesis needs
  (§7). The BUILD chat will run on the PC.
- Evening: BUILD chat is up on the PC (Build 0 passed, Build 1 running) and
  the message link works both ways. Owner's second answers and documents
  (revised proposal, decree, campus templates, HSKK and HSK 3.0 papers) went
  into `docs/PLAN.md`: decisions 11–16, exact formats, the proposal's
  scenario IDs per build, differences between the proposal and the newer
  wishes, Build 1 changes (Enterprise App Check provider, part clocks on or
  off, review after the session, HSK Simulation only through test codes),
  Build 2 with the typing matcher, Tugas Akhir facts and calendar.
- Night: Build 1 arrived (v0.1.16, not deployed). PLAN chat reviewed it on
  the Mac (analyzer baseline, 83 tests, node tests, the functions and rules
  read line by line) and wrote **Build 2A** (typing matcher, marking,
  Build 1 follow-ups) in full as NEXT; Build 2B holds leaderboard,
  promotion and names. BUILD reported signing the live test admin in by
  accident from an emulator bundle (no data touched, guard added); Build 2A
  separates the emulator password from the live one.

### 2026-11-13 (day) — Claude: HSK simulation, AI paper reader, teachers' packages, App Check + push

- Owner: items 6 and 7 "go for it"; a scanned HSK 3 paper (H326202Z, 16
  pages) was "not readable" by the scanner (8-page OCR limit); wants pictures
  cut into the questions, a listening upload, an HSK simulation.
- Three tracks (two agents in worktrees, merged): **teachers build and
  assign their own packages** (bank stays admin-only); **App Check + web
  push reminders** (keys from the console, feature off until set);
  **HSK simulation**: AI paper reader (Gemini via Firebase AI Logic), a
  picture per choice, part headings, listening recording per worksheet,
  Answer key dialog, player with audio + picture grid + HSK marks per part.
  Change log has the detail.
- Proof: analyzer baseline, 74 Flutter tests, rules tests 41 pass /
  1 skipped, function tests, emulator walk (HSK-style sheet seeded by REST).
- **Owner to do** (plain steps in the change log and
  `docs/OWNER_PROCEDURES.md`): Firebase console → AI Logic *Get started* +
  App Check web key (`deploy.env`); Cloud Messaging web push key; the
  Midtrans sandbox test; the one-command Firestore backup schedule.
- Owner ran `firebase deploy --only firestore:rules,functions`: rules
  released, 14 functions updated, `dailyReminders` and
  `onNotificationCreated` created. Teacher packages, marks per part and
  push triggers are live.
- Owner ran the backup command: Firestore scheduled backup created (daily,
  7-day retention). `scheduledFirestoreExport` removed from the code and deleted on live
  (owner's `firebase deploy --only functions`: 15 updated, 1 deleted).
- Not possible from here: a live Firestore read (item 2, old-format
  exercises) was refused by the sandbox.

### 2026-11-13 — Claude: exam mode, rate limits

- Owner: "go for it" on the recommendation list. Built one-attempt exams
  with a server clock (Exam / HSK Simulation packages), closed the exam key
  oracle, rate-limited the public code resolvers. Change log has the detail.
- Owner ran `firebase deploy --only firestore:rules,functions --project
  chinese-tracker`: rules released, all 14 functions updated. Exam mode,
  rate limits and the 2026-11-12 hardening are live. APK rebuilt and live.
- Not done (needs the owner or a decision): App Check (console setup),
  web push reminders (VAPID key from the console), teachers building
  packages (owner's earlier decision keeps authoring admin-only).

### 2026-11-12 — Claude: scores locked to the server, explanations

- Owner deployed yesterday's functions, then approved the recommendation list
  ("implement what needs no input; list the rest").
- `exercise_results` is now function-only in the rules; the client-side
  scorer is gone; old-format exercises show an "Old exercise format" message
  and are labelled in the Exercises table for deletion.
- Question explanations: bank editor field, returned by `finishExercise` in
  the review only, shown on the result page.
- Attendance Present / Excused / Absent already exists in the conclude dialog
  (`ConcludeClassDialog`); the audit row was stale. No edit after conclude.
- Proof: analyzer baseline, 65 tests, rules tests 30 pass, function test
  passes, emulator run of the player (explanation shown, old format blocked).
- Rules and functions deployed by the owner in the 2026-11-13 session.
  Owner still to delete the old-format exercises on live.
- **Still needs the owner:** Midtrans sandbox end-to-end test (owner clicks,
  Claude watches logs); nightly backup IAM fix in the Google Cloud console
  (CLAUDE.md "Known blockers").
- Later: Indonesian for admin, teacher and question bank screens (five
  parallel agents in worktrees, merged by key union; ~1,070 new keys),
  Language row on both staff profiles, `Intl.defaultLocale` follows the
  switch. See the change log for what stays English.
- Night: full recheck (diff review + backend security review + emulator
  walk of every role). Backend hardening in rules, storage rules and
  functions (see the change log), rules tests 36 pass. Deployed by the owner
  in the 2026-11-13 session.
- **Bab I in the campus template (15:20).** Owner uploaded `[TEMPLATE] BUKU TA - TESIS.dotx` and asked for Bab I in it. Built `docs/thesis/word/BAB I PENDAHULUAN.docx` with `docs/thesis/tools/build_bab.py` (stdlib Python: keeps the template's styles, numbering, headers, footers and page setup; adds per-chapter numbering for 1.3.x headings and restarting numbered lists; `[ISI]` gaps highlighted yellow; Gambar 1.1 Waterfall drawn as `word/fig_1_1.png`; unused template pictures and sample footnotes stripped). Checked: zip and XML valid, 2,318 words = the draft, page 1 rendered by QuickLook. Pages could not export a PDF (AppleEvent timeout), so pages 2+ are checked only by structure; the owner checks in Word. Template is not committed (`docs/thesis/local/` ignored).
- **Whole book in one Word file (16:00).** Owner asked for cover to end. `docs/thesis/tools/build_book.py` builds `docs/thesis/word/BUKU TA Easy Study.docx` from the template: cover table and approval page with the real title, name, NRP, supervisors (examiners yellow), surat pernyataan, drafted Abstrak/Abstract with keywords, Kata Pengantar, Daftar Isi/Gambar/Tabel/Algoritma/Segmen/Rumus with PAGEREF fields on 123 bookmarks (Ctrl+A, F9), Bab I–III from the drafts (tables in the template's table format, two formulas as equations, 9 yellow figure placeholders in Bab III), skeleton Bab IV–VIII (sub-bab headings from the guide with yellow notes), numbered Daftar Pustaka, Riwayat Hidup with a placeholder photo; 12 sections copied from the template (Roman front matter, Bab I restarts at 1). Checked: package and XML valid, every PAGEREF resolves, cover page rendered. Open point for the supervisor: citations are `[n]` in the text while the campus footnote rule exists.


## How to start on this PC

```bash
git pull
```

Then tell Cursor:

> Read `docs/SESSION_LOG.md` and `docs/BACKLOG.md`. I want to work on: **\<your task\>**.

Before you finish a session: commit, push, and **update this handoff** (What changed / What’s next).

---

## Product (one paragraph)

**Easy Study / 易华文教中心** — Flutter + Firebase LMS for a Chinese teaching centre.  
Roles: **admin**, **teacher**, **student**, **parent**.  
Stack: Flutter web (primary), Firestore, Cloud Functions (v2), Midtrans sandbox payments, Firebase Hosting.

---

## Already done — do not redo

| Area | Status |
|------|--------|
| Full app (4 roles) | Live |
| Firebase functions (9), Firestore + storage rules | Deployed |
| Midtrans server + client wiring (sandbox) | Deployed — **payment E2E test not run** |
| Question bank upgrade (difficulty, bulk import, harvest, media, quiz editor) | Done |
| Landing page restyle | Done + hosted |
| Startup crash (`fontSizeFactor` assertion) | Fixed via `TextScaler.linear(1.12)` in `lib/app.dart` |
| Git history + private remote | Done (`main`) |
| Initial GitHub release notes | `v0.1.0-initial` |
| Push-notes Cursor rule | `CLAUDE.md` |

Detailed change log (newest first): `docs/CHANGELOG.md`  
Priority backlog Claude maintains: `docs/BACKLOG.md`

---

## Priority backlog (do top-down unless user overrides)

1. **Midtrans sandbox payment test** (highest)  
   Invoice → pay sandbox → status paid → sessions credited → replay webhook → **no double-credit**.

2. **Security hardening**  
   - Student registration / link-code: move validation server-side (like parent `linkChild`)  
   - Storage `materials/{ownerId}` writes: uid-scope (`auth.uid == ownerId \|\| isAdmin()`)  
   - Enforce display-only settings: `requireEmailVerification`, `autoGenerateStaffPasswords`  
   - Consolidate `contentTeacherId` vs `contentOwnerFor`

3. **Tests + CI**  
   - Firestore rules unit tests  
   - Midtrans webhook unit test  
   - GitHub Action: `flutter analyze` + `flutter test` + `node --check`

4. **Later / optional**  
   - Student quiz UI: render per-question image/audio  
   - Narrow-width (~360px) overflow pass after text scale  
   - NAS backup scripts (on hold; git + Firestore export cover a lot)  
   - Multi-teacher scoping of published materials (fine for one centre)

---

## Key config (production / hosting builds)

```text
CONTENT_OWNER_ID=2orTXFeyAhSlxfTgIlcYgs6ZuCG2
MIDTRANS_CLIENT_KEY=Mid-client-kQ_Bo0DQepeH8IhU
```

- Content owner uid = “Test Teacher” in production Firestore  
- Midtrans is **sandbox** (client key has no `SB-` prefix; that is normal for this account)  
- Webhook: `https://us-central1-chinese-tracker.cloudfunctions.net/midtransNotification`  
- Demo teacher content is per-teacher (`AppConstants.contentOwnerFor`) — do **not** require `CONTENT_OWNER_ID` for normal local runs  

Test login (if still seeded): `admin@test.chinesetracker` (password reset 2026-12-01, not in the repo)

### Local run

```bash
flutter pub get
flutter run -d chrome
```

Rebuild + hosting (only when shipping UI/backend to live):

```bash
flutter build web --release \
  --dart-define=CONTENT_OWNER_ID=2orTXFeyAhSlxfTgIlcYgs6ZuCG2 \
  --dart-define=MIDTRANS_CLIENT_KEY=Mid-client-kQ_Bo0DQepeH8IhU
firebase deploy --only hosting
```

After code changes, relaunch locally per `CLAUDE.md`.

---

## Project rules Cursor must follow

| Rule | Path |
|------|------|
| Log every change for Claude | `CLAUDE.md` → `docs/CHANGELOG.md` |
| Relaunch app after code changes | `CLAUDE.md` |
| Push notes (overall summary on commit/push) | `CLAUDE.md` |
| Auth / link codes | `.claude/rules/auth-and-link-codes.md` |
| Exercise authoring web-only | `.claude/rules/exercise-authoring-web-only.md` |
| Worksheet import web-only | `.claude/rules/worksheet-import-web-only.md` |

Commit author preference (via env vars, not global git config):  
`Wilsin Kuonadi <wilsinkarimunwkk@gmail.com>`

---

## Useful paths

| What | Where |
|------|--------|
| App entry | `lib/main.dart`, `lib/app.dart` |
| Theme / text scale | `lib/core/theme/app_theme.dart`, `lib/app.dart` |
| Landing | `lib/features/landing/` |
| Question bank | `lib/features/question_bank/` |
| Payments (client) | `lib/services/payment_service.dart` |
| Cloud Functions | `functions/index.js` |
| Firestore rules | `firestore.rules` |
| Storage rules | `storage.rules` |
| Go-live runbook | `docs/GO_LIVE_CHECKLIST.md` |

---

## Session log (newest first)

Update this section when you push from Mac or PC.

### 2026-11-11 — Claude: player checks at the end, timer, review, exercise history

- Student player: answer all questions, Submit once, review page with the right
  answers, clock in the header, optional time limit per package (counts down,
  auto-submits). `finishExercise` returns the review and stores correct / total /
  time / title / type on the result. Progress tab: Exercises history segment.
- Functions and hosting deployed 2026-11-11 (owner OK'd the functions deploy).
- Owner decisions 2026-11-11: checking at the end for every type of exercise;
  parent stays an optional add-on account, invoices stay on the student and a
  linked parent may pay them.
- Later the same day: History tab (vouchers with their classes, all classes by
  month; same section on the parent overview), parent Pay now, "payments
  handled by <parent>" note for linked students, admin Users role chips with
  counts and parent/child lines, compact student home with tiles, streak, stars
  and confetti. Hosting deployed.
- Owner ran `firebase deploy --only functions --project chinese-tracker`
  (Claude's sandbox refuses production function deploys): all 14 functions
  updated. Live now: `finishExercise` review + time on results, `linkChild`
  parent stamp. Owner tests on the live site next.

### 2026-11-10 (night) — Claude: precise admin tables

- Exercises table: Type (from the bank) and Due (overdue count) columns.
- Admin student page at `/admin/users/:id` with Payments and Attendance.
- Tick rows for bulk actions on Users, Exercises and Question bank.
- Export CSV on every admin table; dashboard Income / mo shows real money
  with a twelve-month detail page.
- Deployed to hosting the same night (v0.1.10). Owner decision 2026-11-11:
  Claude deploys hosting after every push from now on (see CLAUDE.md).

### 2026-11-10 (evening) — Claude: asset caching fix, bank picker filters

- `/assets/**` no longer cached for an hour (stale icon font after deploy).
- Bank picker in the exercise form: filters, edit pencil, Scan worksheet.

### 2026-11-10 (later) — Claude: Appearance menu, text size, Type of exercise, exercises table

- Appearance (theme + text size slider) in the top bar next to the bell.
- Bank: Type of exercise column/filter (Exercise, Quiz, Exam, HSK
  Simulation), Edit/Delete buttons per row, Tags column removed.
- Exercises tab is a table; Quizzes and Levels buttons removed.
- Owner deployed hosting the same day. Release v0.1.9.

### 2026-11-10 — Claude: dark mode, worksheet editor, empty-tab button

- Dark mode: two palettes behind the same `AppColors` names, Light / Dark /
  Device toggle on every profile page, default follows the device.
- Question bank worksheet page: Edit worksheet (title, type, level, skill),
  Add question, move up/down, per-type question editor; matching questions
  keep their word bank.
- Exercises tab shows New exercise when the list is empty.
- Verified on the emulator (admin + student, light and dark). Owner to
  deploy hosting: `scripts/deploy_web.sh --web-only`.

### 2026-11-09 (night) — Claude: packages from the bank, server scoring, ID/EN, delete account

- Exercises are now packages of bank worksheets; students only see assigned
  ones; packages are played through Cloud Functions so answer keys stay on
  the server. Assign dialog, worksheet rename/assign, admin Delete account.
- Indonesian/English switch for auth, student and parent screens.
- Admin flow verified on the emulator; student play of a package and the
  language toggle then checked on the emulator. Owner deployed functions
  and hosting the same evening. Release v0.1.8.

### 2026-11-09 (later) — Claude: bank by worksheet, Kai font, tables, no difficulty

- Question bank shows one row per worksheet; open it for the questions.
  Scan of a sheet already in the bank offers Replace / Keep both. Exercise
  form picker adds a whole worksheet in one tick.
- Chinese text in Kai style (LXGW WenKai, bundled subset); question text
  bigger everywhere; admin tables have column lines and darker row lines;
  difficulty removed from the bank.
- Verified on the emulator (screenshots sent). Owner deployed hosting the
  same day; live bundle checked.

### 2026-11-09 — Claude: import dialog fix, timer, answer keys for known sheets

- Owner: scan "feels stuck". Cause found: from the question bank (and quiz
  editor) the progress dialog was never closed (nested vs root navigator),
  so it sat at 88 % for ever with the review hidden behind it. Fixed.
- Dialog shows elapsed time, a time-left estimate and what is happening
  (page n of m, OCR phase). Tesseract worker reused across pages/scans.
- Scans of the centre's own sheets (code in the bundled sample set) get
  their answers filled in automatically; the review says how many.
- Verified on the emulator with the owner's two PDFs (310001-RDG → 7 MC
  with correct answers; 300001-KLM → 10 compose in correct order).
- Owner deployed hosting the same day (`scripts/deploy_web.sh --web-only`,
  51 files, release complete). Release v0.1.7.

### 2026-11-05 (later) — Claude: bank in sidebar, scan-first exercises, sample set

- Question bank sidebar entry; Scan worksheet opens the pre-filled exercise
  form; the ten sample sheets ship as a question set the bank loads in one
  click (96 keyed questions). Needs a hosting deploy.

### 2026-11-05 — owner deploys

- Functions redeployed on Node 22 (all 10). Hosting deployed on the second
  try (first upload hit a network error). Live bundle checked: scanner,
  new exercise types, price list and mark-as-paid present. Release v0.1.6.

### 2026-10-29 — Claude: upload-only exercise form, easystudy.web.app, sample worksheets

- Exercise form has no manual question entry (scanner or bank only).
- Address stays https://chinese-tracker.web.app (owner decided against
  easystudy.web.app after it was prepared; the hosting change was reverted).
- Owner's 10 sample worksheets analysed and the scanner now reads all ten
  (pinyin stripping, ★ true/false, inline options, exam passages, several
  word lists, type-the-hanzi and picture-sentence types). Results per sheet
  in `docs/WORKSHEET_FORMS.md`; fixture tests in
  `test/worksheet_fixtures_test.dart`.

### 2026-10-27 (evening) — Claude: owner's second review

- Question bank is scanner-first (Scan worksheet → check list → add); quiz
  editor can scan a worksheet too; Reports tab tidied into sections with
  uniform tiles. Details in CHANGELOG.
- Payments ↔ vouchers linked (owner's answers: admin records cash/transfer;
  teachers may add a term but a pending invoice is created for the admin;
  old vouchers without payment are flagged on the dashboard). New Price list
  tab (`settings/pricing.items`). New callable `markInvoicePaid`. Details in
  CHANGELOG. Needs functions + rules + hosting deploy.

### 2026-10-27 (later) — Claude: calendar, Levels, 8 reports

- Classes tab is now a month/week calendar (teacher + admin); Active/History
  lists removed; New class from a day.
- **Levels**: bundles of exercises assigned to a group of students
  (`exercise_levels` → materialised `exercise_assignments` with `levelId`).
  Exercises → Levels for all staff.
- Admin → Reports: 8 operational reports with PDF export (attendance per
  student, term alerts, revenue, retention, fill rate, teacher recap, progress
  per HSK level, overdue homework) + the old 4 below. Unit tests for the maths.
- Sign-in race guard (`isProfileLoading`) so a valid account is not bounced to
  `/complete-profile` mid sign-in.
- Verified on the emulator (release build): calendar, Levels create + assignment
  docs, Reports tab. **Deployed by the owner the same day** (rules + hosting,
  release v0.1.5 at commit 75cc6e1); live bundle checked for the new screens.
- Worksheet scanner detects the form (R1 fill in the blank, R2 matching,
  R3 comprehension + passage, R4 order sentences, true/false, L3 listening);
  fill in the blank is editable and playable; reading passage field added.
  All five owner items from the admin review are now built; owner tests on
  the live site after deploy.

### 2026-10-27 — Claude: admin review fixes

- Owner's `review_web.pdf` (5 admin items) done and deployed: children search
  in Create user, admin term editing on Edit user, Vouchers explanation, HSK
  book invoice item, Hadir/Izin/Alpa attendance on Conclude class (Izin not
  charged). Details in CHANGELOG. Caveman mode on in this chat at owner's request.

### 2026-10-22 — Claude: handoff to a new chat (end of the first Claude session)

Where things stand, so the next session can start without this chat:
- **Live:** landing page (direction A, WhatsApp-first, prices from the flyer),
  brand design system inside the app, Students table, simplified class form,
  Android APK at `/downloads/easy-study.apk`, all 9 Cloud Functions (Blaze
  since 2026-10-20). Latest release notes: v0.1.4.
- **Owner checklist:** PUB-01…09 pass except PUB-05 (Android, re-test now the
  APK is live). Remaining sections (AUTH, ADM, TCH, STU, PAR, PAY, SYS, DEV)
  not started.
- **Open problems:** nightly backup PERMISSION_DENIED (IAM fix in CLAUDE.md
  "Known blockers"); functions still charge old prices Rp 800k / 1.5M vs flyer
  Rp 2.45M / 3.95M (fix in thesis Phase 4); no native iOS app (needs Apple
  Developer account, owner deciding).
- **Next planned work:** thesis Phase 1 (registration approval with starting
  level, rooms list, settings docs, teacher teachable levels, FCM tokens,
  Indonesian + English text), per `docs/THESIS_FEATURE_AUDIT.md`. Waiting on
  the owner's sample simulation paper (audio + answer key) for Phase 5.
- Owner enabled Caveman for Claude Code on this Mac (see CLAUDE.md "Tools").

### 2026-10-18 (later) — Claude: design system + emulator mode

- Signed-in app restyled through the theme ("A, calmer": teal/green/yellow on
  warm white, Lexend). Emulator mode (`USE_EMULATORS`) + `scripts/seed_emulator.py`
  so Claude can sign in locally with demo accounts. Cursor retired; docs renamed
  (CHANGELOG, SESSION_LOG, BACKLOG). Thesis spec v2 compared in
  `THESIS_FEATURE_AUDIT.md` §0; owner answered the open questions there.
- Next: screen-by-screen polish on the new theme, then thesis Phase 1.

### 2026-10-18 — Claude: landing page rebuilt (direction A)

- New landing page in the logo's yellow/teal/green with the pencil mascot,
  HSK ruler and an About section (HSK standard, past exam questions, classes
  at the centre). Deployed to hosting. Next: design system for the signed-in
  app ("A, calmer"), then thesis Phase 1. Billing still needs re-enabling
  before functions can deploy.

### 2026-10-17 — Claude: security fixes + emulator; billing problem found

- Closed teacher self-registration, enforced deactivation, teacher-only link
  codes, fixed the notifications query. Rules + hosting deployed; **functions
  deploy blocked: Firebase project billing is disabled** (Secret Manager 403).
  Re-enable billing, then `firebase deploy --only functions`.
- Firebase emulators configured; `rules-tests/` added (18 pass, 1 skipped).
- Thesis spec saved to `docs/THESIS_FEATURE_BACKLOG.md`; audit in
  `docs/THESIS_FEATURE_AUDIT.md`. Decisions: keep parent/materials; Indonesian
  + English switch later; next = design system (direction A, calmer inside),
  then Phase 1.

### 2026-10-16 — Claude: first fixes shipped + redesign started

- Added `CLAUDE.md` (project guide Claude reads every session) and a local
  preview config in `.claude/launch.json`.
- Web now uses clean addresses (`/login`, not `/#/login`); deep links and
  refreshes keep their page. "Forgot password?" added to sign-in. Three dead
  landing photos replaced; dead YouTube video swapped for a photo until the
  centre supplies its own video. Deployed to hosting.
- Full manual test checklist published (claude.ai artifact, owner-only) and
  three landing page design directions built from the real logo/mascot.
  User approved the landing direction and asked for a redesign of all pages.

### 2026-10-16 — Full handoff to Claude

- Added `docs/CLAUDE_FULL_HANDOFF.md` (GitHub location, done/backlog, config,
  architecture, risks). User continues all further work with Claude.
- No feature code changes in this session.

### 2026-08-10 — Handoff doc for PC Cursor

- Added this file so PC sessions can see Mac work without chat history.
- User will run **different tasks** on PC; do not assume Midtrans is next unless they ask.
- Repo was already private on GitHub; pull before starting.

### 2026-08-05 — Git + GitHub baseline

- First commit + private remote `lightningxian/chinese-tracker`
- Release `v0.1.0-initial` summarizing the full snapshot
- Push-notes rule added

### 2026-07-22 — Feature / deploy wave (summary)

- Question bank upgrade (4 phases)
- Landing restyle + hosting redeploy + cache headers
- Font crash fix (`TextScaler` instead of `fontSizeFactor`)
- Functions / storage / hosting deployed; Midtrans sandbox E2E still deferred

---

## For the agent on PC

1. **Do not** recreate Firebase, re-run `flutterfire configure`, or invent a new repo.  
2. **Do not** assume you must continue the Mac backlog — the user may assign a new task. Still skim this file so you don’t undo finished work.  
3. After any code/config change: update `docs/CHANGELOG.md`, update **Session log** above, commit with an overall push note, and `git push`.  
4. If the user asks “what’s next?”, point at **Priority backlog** above / `docs/BACKLOG.md`.
