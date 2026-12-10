#!/usr/bin/env bash
# Staging option B (docs/STAGING.md): build the app against the SECOND
# Firebase project (its own database, sign-ins, files and functions) and
# deploy it there. The live project chinese-tracker is never touched.
#
# Needs staging/firebase-web-config.json: the staging project's PUBLIC web
# config, made once from the owner's console values (docs/STAGING.md, B4).
#
# Usage:
#   scripts/deploy_staging.sh            # web only (hosting)
#   scripts/deploy_staging.sh --all      # web + rules + indexes + storage + functions
#
# The app shows a blue "STAGING" ribbon.
set -euo pipefail
cd "$(dirname "$0")/.."

CFG="staging/firebase-web-config.json"
MODE="${1:-}"
if [[ ! -f "$CFG" ]]; then
  echo "✖ $CFG is missing. The owner creates the staging project first" >&2
  echo "  (docs/STAGING.md, part B), then the web config goes into that file." >&2
  exit 1
fi
PROJECT=$(node -e "const c=require('./$CFG');process.stdout.write(c.FB_PROJECT_ID||'')")
if [[ -z "$PROJECT" || "$PROJECT" == chinese-tracker ]]; then
  echo "✖ $CFG must name the staging project, not \"${PROJECT}\"." >&2
  exit 1
fi
for key in FB_API_KEY FB_APP_ID FB_MESSAGING_SENDER_ID FB_AUTH_DOMAIN FB_STORAGE_BUCKET; do
  if [[ -z "$(node -e "const c=require('./$CFG');process.stdout.write(c.$key||'')")" ]]; then
    echo "✖ $CFG has no $key." >&2
    exit 1
  fi
done
MIDTRANS_CLIENT_KEY="Mid-client-kQ_Bo0DQepeH8IhU"   # sandbox

echo "▶ Paper reader files…"
node scripts/fetch_paper_ocr.mjs
node scripts/fetch_whisper.mjs
echo "▶ Building web for the staging project $PROJECT…"
# build/web is what firebase.json serves; deploy_web.sh rebuilds it with the
# live config before every live deploy, so a staging build never goes live.
rm -rf build/web
flutter build web --release \
  --dart-define-from-file="$CFG" \
  --dart-define=MIDTRANS_CLIENT_KEY="$MIDTRANS_CLIENT_KEY" \
  --dart-define=APP_CHECK_SITE_KEY= \
  --dart-define=FCM_VAPID_KEY=
node tool/web_postbuild.mjs build/web --firebase-config "$CFG"

ONLY="hosting"
if [[ "$MODE" == "--all" ]]; then
  ONLY="hosting,firestore:rules,firestore:indexes,storage,functions"
fi
echo "▶ Deploying $ONLY to $PROJECT…"
firebase deploy --only "$ONLY" --project "$PROJECT"
# The next live deploy must not reuse this build by mistake.
rm -rf build/web
echo "✔ Staging: https://$PROJECT.web.app"
