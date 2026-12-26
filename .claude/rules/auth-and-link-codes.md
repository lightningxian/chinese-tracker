---
paths:
  - lib/services/auth_service.dart
  - lib/services/teacher_link_code_service.dart
  - lib/services/notification_service.dart
  - lib/features/auth/**
  - functions/index.js
  - functions/shared.js
  - functions/handlers/preview.js
  - firestore.rules
  - lib/core/session/**
  - lib/services/preview_service.dart
  - lib/features/admin/preview/**
---

# Auth, link codes and notifications: invariants

Do not regress these when editing the files above. Background in
`docs/FIREBASE_BACKEND.md`.

## Registration order

- In `AuthService.register()`, resolve the teacher link code **before**
  `createUserWithEmailAndPassword` (Build 3: the code is optional; when
  typed it is still resolved first). Creating the auth account first and then
  hitting an invalid code leaves an orphaned account whose email can't be
  reused.

## Pending students (Build 3, 2026-11-20)

- A self-registered student is created with `status: 'pending'` (the rules
  require it, with `level: ''`), and an optional `teacherId` (empty when no
  link code was typed). Only `decideRegistration` (admin) makes them
  `active`, sets `level` and clears `teacherId` (owner 2026-12-15: no fixed
  teacher per student; the sign-up forms no longer show the teacher code box). `status` missing = an account made
  before Build 3 = approved; keep that default in `statusApproved()`,
  `isApprovedStatus()` and `AppUser.awaitsApproval`.
- `isStudent()` requires an approved status; `isApprovedUser()` guards the
  content reads; `requireCaller()` in the functions refuses pending
  students. A pending student reads only their own `users` doc and the
  notifications addressed to them. The router sends them to `/waiting`.
- The self-update rule keeps `status`, `placement*`, `rejectReason`,
  `approvedBy` and a teacher's `levels` unchanged.

- **No profile = not approved** (2026-12-25): `isApprovedUser()` and the Storage
  `isApproved()` need a `users` doc that is active and approved. Before the
  profile exists a person reads only their own `users` doc: keep sign-up and
  complete-profile inside that.
- Students and parents never read `attendance` of others: names come from
  `class_rosters/{sessionId}` (functions write; `get` only, no list; only of a
  class they can open: on the booking list, or one they or their child are on). A visitor's WhatsApp number lives in
  `placement_contacts/{attemptId}`, admins only, never on `test_attempts`.

## Who can create accounts

- Self-registration is for **students and parents only** (`selfUserCreateValid`
  in `firestore.rules`, closed to teachers on 2026-10-17). Teachers and admins
  are created by an admin (`AuthService.createUserByAdmin`).
- `active == false` removes every role right in the rules (`isActive()`), and
  `AuthService.signIn` / `init` sign such accounts out. Keep both halves.

## Level changes and deleted accounts (2026-12-26)

- `users.level` is written only by functions (`promoteStudent`, `decidePromotion`,
  `decideRegistration`): they keep `level_history`, restart the promotion count and tell the
  student. The rules refuse a direct change by an admin too. `level_history` holds the admin's
  reason: staff read it, students and parents get the history from `progress_summary`.
- Deleting an account: sign-in first, then `deleteTracesOf`, the profile last (so a failed run can
  be repeated). **A new collection about a person must be added to `deleteTracesOf`**
  (`functions/test_delete_account.js` lists what may stay). A write by a trigger must check that
  the profile still exists (`refreshProgressSummary`, `syncLeaderboardEntry`).

## Preview accounts (owner 2026-12-22)

An admin looks at the app as a student, a teacher or a parent (2026-12-23): with a sample account
of their own (People → **Preview**) or standing for a real person (**View as**
on a profile page, audit `preview.view`).

- The account is `users/{uid}` with role `preview_student`,
  `preview_teacher` or `preview_parent`, `previewOwner` = the admin, `previewOf` = the real person
  or `''`. Only `functions/handlers/preview.js` writes it. Never give one the
  role `student`, `teacher` or `parent`: every list, count, trigger and write rule skips
  it because of the role.
- It runs on a second Firebase app with its own sign-in, never on the admin's.
  Pages and services take Firebase from `ActiveFirebase`, never from
  `FirebaseX.instance` (`test/active_firebase_source_test.dart`).
- The rules give it **reads only**. `isParentOf()` is true for `standsFor()`
  too, so use it in read rules only. A new write rule must refuse a preview
  account: `isStudent()`, `isTeacher()` and `isStaff()` do; "own document"
  rules need `!isPreview()`. A new read rule for staff uses `readsAsStaff()`.
- A parent's preview reads the children in the **real** parent's `studentIds`,
  looked up at each read (`isPreviewParentOf`, part of `isParentOf()`), so an
  unlinked child is gone at once. Never copy real child ids into the preview
  account. Its own `studentIds` are used only while `previewOf` is `''`, and
  `startPreview` fills them with the admin's own `preview_student` accounts.
  `getExerciseReview` is the only function open to it.
- `requireCaller` refuses it everywhere except where a function lists its role
  in `opts.preview`. Such a function writes nothing for it, apart from the
  sample student's Quiz. `functions/test_preview.js` holds the full list.
- The one-time password is never logged, stored or shown.
- An admin who is switched off, deleted or loses the role loses their running
  previews at once (`closePreviewsOf`, from `onUserSearchIndex`).
- Hidden buttons (`ActiveFirebase.isPreview`) are only for comfort; the server
  does the refusing. `storage.rules` refuses its uploads and deletes too, and
  its reads once `previewUntil` has passed: deploy it with `firestore.rules`.
- `startPreview` sets a password only on a sign-in whose email ends in
  `@preview.easy-study.id`, and the rules let no admin edit such a profile or
  give anyone a preview role. Keep both: without them an admin could get the
  password of a real person's account.

## Link-code resolution is server-side

- Students resolve codes through the `resolveLinkCode` Cloud Function, called
  from `TeacherLinkCodeService.resolveTeacherId`. Do **not** reintroduce a
  direct Firestore read of `teacher_link_codes` for resolution: it must work
  before sign-in and must not expose the collection.
- Only teachers may create or update `teacher_link_codes` / `teacher_link_state`
  docs, and only for their own uid. `resolveLinkCode` also checks that the
  code's owner is an active teacher.
- Code generation in `ensureLinkCode` treats a permission-denied read as "taken".

## Notifications

- Clients cannot write to `notifications` (rules require staff; since 2026-12-09 a
  teacher may only post a staff broadcast: `userId ''`, `forRole` teacher or admin,
  `kind == 'session'`). Registration
  notifications are created by the `onUserCreated` trigger; do not add
  client-side notification writes to the student registration flow.
- Broadcasts store `userId: ''` (never omit the field). The client reads with
  two narrow queries (`userId == uid`, and `userId == '' && forRole in [...]`);
  a broad `collection('notifications')` read is refused by the rules.

## Progress ownership

- `student_progress` updates require the existing doc to already belong to the
  caller. Keep the ownership check on both create and update.

## After backend changes

- Run the rules tests: `npm --prefix rules-tests run test:emulator`.
- Deploy: `firebase deploy --only firestore:rules,functions` (confirm with the
  owner first; functions need project billing enabled).
