# Staging: three ways to try a change before it goes live

Owner decision 2026-12-10: "staging all of them". The live site
(easy-study.id, project `chinese-tracker`) has real students. Pick the way
that fits what you want to try:

| | A · Preview link | B · Staging project | C · Emulator |
|---|---|---|---|
| What it is | The new code on a private link of the live project | A second Firebase project with its own database | Everything on this computer |
| Data | **LIVE** (real students) | Its own, empty at first | Fake (seed script) |
| Good for | Looking at screens on a phone before release | Trying sign-ups, payments (sandbox), functions with real phones | Every change that writes data; automatic tests |
| Ready? | Yes | After the owner's steps in part B | Yes |
| Cost | Free | Blaze, a few cents (set a budget alert) | Free |
| Ribbon in the app | `LIVE DATA` | `STAGING` (blue) | `EMULATOR` (red) |

## A · Preview link (ready)

```bash
scripts/deploy_preview.sh            # channel "preview", link lasts 7 days
scripts/deploy_preview.sh demo 3d    # another channel, 3 days
```

The script builds the web app with the live config and puts it on
`https://chinese-tracker--<channel>-<random>.web.app`. Only hosting
changes; the live site, the rules and the functions stay as they are. A
preview link talks to the **live database**: look, don't write test data.
Remove a link early with `firebase hosting:channel:delete <channel> --project chinese-tracker`.
The Firebase console lists open links under Hosting → Preview channels.

When the change needs new functions or rules, a preview link is not
enough (it uses the live ones): use B or C.

## B · Staging project (owner steps first)

Claude never creates Firebase projects (CLAUDE.md), so the owner does
these steps once in the Firebase console, signed in as the centre's
Google account:

1. **Add project** → name `easy-study-staging` (or similar; the ID is shown
   under the name, note it). Google Analytics: off.
2. **Upgrade to Blaze** (Spark cannot run functions). Then Google Cloud
   console → Billing → Budgets → a budget of e.g. USD 5 with an email
   alert, so a mistake cannot cost much.
3. **Build → Authentication → Get started** → Sign-in method → turn on
   **Email/Password**.
4. **Build → Firestore Database → Create database** → location
   **asia-southeast2 (Jakarta)** → production mode.
5. **Build → Storage → Get started** → same location if offered.
6. **Project settings → General → Your apps → Web (`</>`)** → nickname
   `staging web` → Register. Firebase shows a `firebaseConfig` block. Send
   Claude the six values `apiKey`, `authDomain`, `projectId`,
   `storageBucket`, `messagingSenderId`, `appId` (they are public: they
   ship in every page, like `lib/firebase_options.dart`).
7. **Midtrans sandbox key for the staging functions:** in a terminal on
   the PC, type it yourself (never in a chat):
   `firebase functions:secrets:set MIDTRANS_SERVER_KEY --project <staging id>`
   and paste the **sandbox** server key when asked.

Then Claude:

- writes `staging/firebase-web-config.json` with the six values as
  `FB_API_KEY`, `FB_AUTH_DOMAIN`, `FB_PROJECT_ID`, `FB_STORAGE_BUCKET`,
  `FB_MESSAGING_SENDER_ID`, `FB_APP_ID`. **This file is committed** (decided
  2026-12-11): the values are public, exactly like
  `lib/firebase_options.dart`, and both the Mac and the PC need them. It
  never holds a key that is secret (the Midtrans server key stays in
  Secret Manager, step 7);
- runs `scripts/deploy_staging.sh --all` (hosting, rules, indexes, storage
  rules and all functions on the staging project; the live project is
  never touched: the script refuses `chinese-tracker`).

First admin on staging: sign up at `https://<staging id>.web.app` as a
student, then in the staging project's console open Firestore →
`users` → your document → set `role` to `admin` and delete `status`.
After that, make teachers and students from the app (Users → New user).

Afterwards: `scripts/deploy_staging.sh` (web only) or `--all` (with
functions and rules). A change to rules or functions goes to staging
first, then live with the owner's yes, as before.

Payments on staging: the Midtrans sandbox account has one notification
address in its dashboard, and it points at the live webhook. So the
staging functions ask Midtrans to report each staging payment to the
staging webhook instead (`X-Override-Notification`, `notificationOverride`
in `functions/payments.js`; live sends nothing extra). Do not change the
address in the Midtrans dashboard.

Limits: links in notifications point at easy-study.id (`APP_URL` in
`functions/shared.js`); push and App Check stay off on staging; there is
no APK for staging; the nightly backup covers only the live project.

## C · Emulator (ready)

Everything runs on this computer with fake data; nothing reaches the
internet. The commands are in CLAUDE.md → Commands:

```bash
firebase emulators:start --project chinese-tracker
py -I scripts/seed_emulator.py        # PC (python3 -I on the Mac)
scripts/run_emulator_web.sh           # http://localhost:5181
```

Sign in with the seeded accounts (password `emulator-only-7`) or add
`?as=<email>` to a page address. The GitHub check runs the flow test on
the emulator every night (`nightly-flow.yml`).
