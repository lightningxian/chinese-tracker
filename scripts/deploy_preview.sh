#!/usr/bin/env bash
# Staging option A (docs/STAGING.md): put the current code on a private
# PREVIEW link of the live project, e.g.
#   https://chinese-tracker--preview-ab12cd34.web.app
# The live site (easy-study.id) does not change.
#
# CAREFUL: a preview link uses the LIVE database, sign-ins and functions,
# exactly like the live site. Use it to look at screens and layout on a
# phone, not to try changes that write test data (use the emulator for
# that, option C, or the staging project, option B). The app shows a
# "LIVE DATA" ribbon on a preview link.
#
# Usage:
#   scripts/deploy_preview.sh            # channel "preview", link lasts 7 days
#   scripts/deploy_preview.sh demo 3d    # channel "demo", link lasts 3 days
#
# No APK on a preview link. Functions and rules are not deployed.
set -euo pipefail
cd "$(dirname "$0")/.."

CHANNEL="${1:-preview}"
EXPIRES="${2:-7d}"
if [[ ! "$CHANNEL" =~ ^[a-z0-9-]{1,20}$ || "$CHANNEL" == live ]]; then
  echo "✖ Channel name: lowercase letters, digits and dashes, not \"live\"." >&2
  exit 1
fi
CONTENT_OWNER_ID="2orTXFeyAhSlxfTgIlcYgs6ZuCG2"
MIDTRANS_CLIENT_KEY="Mid-client-kQ_Bo0DQepeH8IhU"   # sandbox
APP_CHECK_SITE_KEY="${APP_CHECK_SITE_KEY:-}"
FCM_VAPID_KEY="${FCM_VAPID_KEY:-}"
if [[ -f deploy.env ]]; then
  # shellcheck disable=SC1091
  source deploy.env
fi

# 2026-12-11 (PLAN note 7): every build carries a version. The name comes
# from pubspec.yaml ("version: 0.1.75+1" → 0.1.75), the number is the git
# commit count (the same on the Mac and the PC, and always growing, so
# Android accepts each APK as an update). Shown on the profile tabs.
BUILD_NAME=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)
BUILD_NUMBER=$(git rev-list --count HEAD)
VERSION_FLAGS=(
  --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"
  --dart-define=APP_VERSION="$BUILD_NAME ($BUILD_NUMBER)"
)
echo "▶ Version $BUILD_NAME ($BUILD_NUMBER)"
echo "▶ Paper reader files…"
node scripts/fetch_paper_ocr.mjs
node scripts/fetch_whisper.mjs
echo "▶ Building web (live config) for the preview link…"
rm -rf build/web
flutter build web --release \
  --dart-define=CONTENT_OWNER_ID="$CONTENT_OWNER_ID" \
  --dart-define=MIDTRANS_CLIENT_KEY="$MIDTRANS_CLIENT_KEY" \
  --dart-define=APP_CHECK_SITE_KEY="${APP_CHECK_SITE_KEY:-}" \
  --dart-define=FCM_VAPID_KEY="${FCM_VAPID_KEY:-}" \
  "${VERSION_FLAGS[@]}"
node tool/web_postbuild.mjs build/web

echo "▶ Deploying to the preview channel \"$CHANNEL\" (expires in $EXPIRES)…"
firebase hosting:channel:deploy "$CHANNEL" --expires "$EXPIRES" --project chinese-tracker
echo "✔ Preview link above. Remove it early with:"
echo "  firebase hosting:channel:delete $CHANNEL --project chinese-tracker"
