#!/usr/bin/env bash
# Build the web app and deploy it to Firebase Hosting, including the Android
# APK at /downloads/easy-study.apk.
#
# Hosting deploys are full snapshots, so the APK has to be copied into
# build/web on EVERY deploy or the download link breaks. Always deploy with
# this script, not with a bare `firebase deploy --only hosting`.
#
# Usage:
#   scripts/deploy_web.sh --web-only # web only, no APK (works on the free plan)
#   scripts/deploy_web.sh            # web + APK, reusing the last APK build
#   scripts/deploy_web.sh --apk      # web + APK, rebuilding the APK (~6 min)
#   add --no-keys (any position) to deploy on purpose without deploy.env keys
#   add --no-apk-check to publish an APK on a machine without the Android SDK
#   tools that check its version and signing key (scripts/check_apk.sh)
#
# NOTE: Firebase Hosting on the free (Spark) plan refuses executable files,
# so the APK can only be published once project billing (Blaze) is enabled.
set -euo pipefail
cd "$(dirname "$0")/.."

MODE=""
NO_KEYS=0
NO_APK_CHECK=""
for arg in "$@"; do
  case "$arg" in
    --no-keys) NO_KEYS=1 ;;
    --no-apk-check) NO_APK_CHECK="$arg" ;;
    *) MODE="$arg" ;;
  esac
done
CONTENT_OWNER_ID="2orTXFeyAhSlxfTgIlcYgs6ZuCG2"
MIDTRANS_CLIENT_KEY="Mid-client-kQ_Bo0DQepeH8IhU"   # sandbox
APK_SRC="build/app/outputs/flutter-apk/app-release.apk"
APK_URL="https://chinese-tracker.web.app/downloads/easy-study.apk"

# App Check site key (reCAPTCHA Enterprise) and Web Push (VAPID) key:
# created by the owner in the consoles. Both are public (they ship in the
# page), so their defaults live here, next to MIDTRANS_CLIENT_KEY, and every
# machine deploys with them (owner decision 2026-11-16). deploy.env
# (git-ignored via *.env) or exported variables still override them.
DEFAULT_APP_CHECK_SITE_KEY=""   # owner: paste the reCAPTCHA Enterprise key
DEFAULT_FCM_VAPID_KEY=""        # owner: paste the Web Push certificate key
if [[ -f deploy.env ]]; then
  # shellcheck disable=SC1091
  source deploy.env
fi
APP_CHECK_SITE_KEY="${APP_CHECK_SITE_KEY:-$DEFAULT_APP_CHECK_SITE_KEY}"
FCM_VAPID_KEY="${FCM_VAPID_KEY:-$DEFAULT_FCM_VAPID_KEY}"
# A deploy without the keys switches the AI paper scan and push off for
# every user, so refuse unless the caller says so on purpose.
if [[ -z "${APP_CHECK_SITE_KEY:-}" && "$NO_KEYS" != 1 ]]; then
  echo "✖ APP_CHECK_SITE_KEY is empty (no default in this script, no deploy.env)." >&2
  echo "  Deploying now would switch Scan paper with AI and push off for everyone." >&2
  echo "  Set DEFAULT_APP_CHECK_SITE_KEY here, or re-run with --no-keys on purpose." >&2
  exit 1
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
KEY_DEFINES=(
  --dart-define=APP_CHECK_SITE_KEY="${APP_CHECK_SITE_KEY:-}"
  --dart-define=FCM_VAPID_KEY="${FCM_VAPID_KEY:-}"
  # Two-step sign-in card for admins (docs/OWNER_PROCEDURES.md part H):
  # TWO_STEP=true only after Firebase is prepared for it.
  --dart-define=TWO_STEP="${TWO_STEP:-false}"
)

if [[ -z "${JAVA_HOME:-}" && -d /opt/homebrew/opt/openjdk@21 ]]; then
  export JAVA_HOME=/opt/homebrew/opt/openjdk@21   # the Mac
fi
[[ -n "${JAVA_HOME:-}" ]] && export PATH="$JAVA_HOME/bin:$PATH"

# The PC (Git Bash on Windows, checked 2026-12-04): Flutter uses Android
# Studio's Java 17. Java needs a short temp folder ("Unable to establish
# loopback connection" otherwise), and Kotlin's incremental compile cannot
# handle the project on D: with the pub cache on C: ("different roots").
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    unset JAVA_TOOL_OPTIONS
    mkdir -p /c/Users/Public/jtmp
    export TEMP='C:\Users\Public\jtmp' TMP='C:\Users\Public\jtmp'
    export GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.project.kotlin.incremental=false"
    ;;
esac

# A whole APK: a zip whose every file reads back (owner report 2026-12-04:
# a download cut at 13 of 109 MB on 2026-12-02 was put back on every
# web-only deploy after it, and Android could not install it).
apk_ok() { [[ -s "$1" ]] && unzip -tq "$1" >/dev/null 2>&1; }

APK_DEFINE=()
if [[ "$MODE" != "--web-only" ]]; then
  if [[ "$MODE" == "--apk" || ! -f "$APK_SRC" ]]; then
    # Without the release key the APK would be signed with the debug key
    # and could never update (or be updated by) the real one.
    if [[ ! -f android/key.properties ]]; then
      echo "✖ android/key.properties is missing: the APK would not carry the release key." >&2
      echo "  Build the APK on the Mac (it has the keystore), or deploy with --web-only." >&2
      exit 1
    fi
    echo "▶ Building Android APK…"
    flutter build apk --release \
      --dart-define=CONTENT_OWNER_ID="$CONTENT_OWNER_ID" \
      --dart-define=MIDTRANS_CLIENT_KEY="$MIDTRANS_CLIENT_KEY" \
      "${VERSION_FLAGS[@]}" \
      "${KEY_DEFINES[@]}"
  fi
  # Stops the deploy on an old, debug or wrongly signed APK.
  bash scripts/check_apk.sh "$APK_SRC" "$BUILD_NAME" "$BUILD_NUMBER" "${APK_URL%.apk}.json" \
    $NO_APK_CHECK
  APK_DEFINE=(--dart-define=ANDROID_APK_URL="$APK_URL")
fi

# A web-only deploy keeps the APK that is live (hosting deploys are full
# snapshots, so leaving it out would delete /downloads/easy-study.apk; this
# happened twice on 2026-11-23/24). It is downloaded and put back.
KEEP_LIVE_APK=0
if [[ "$MODE" == "--web-only" ]]; then
  mkdir -p build/live-apk
  LIVE_APK="build/live-apk/easy-study.apk"
  echo "▶ Keeping the live APK…"
  # Uncompressed, with retries: the CDN compresses on the fly and a long
  # transfer can stop early. A download that fails or stops early STOPS the
  # deploy (leaving the APK out would take a good one off the site, and only
  # the Mac can build a new one; PLAN review 2026-12-04). The APK is left
  # out only when the whole answer arrived and is not an APK, or on a 404.
  HDRS="build/live-apk/headers.txt"
  rm -f "$LIVE_APK" "$HDRS"
  set +e
  RES=$(curl -sL --retry 3 --retry-delay 5 --retry-all-errors \
    -H 'Accept-Encoding: identity' -D "$HDRS" -o "$LIVE_APK" \
    -w '%{http_code} %{size_download} %{content_type}' "$APK_URL")
  RC=$?
  set -e
  read -r CODE GOT CT <<<"$RES"
  # Content-Length of the last answer (after redirects).
  # (No headers file when curl never connected: WANT stays empty.)
  WANT=""
  if [[ -f "$HDRS" ]]; then
    WANT=$(tr -d '\r' < "$HDRS" | awk 'tolower($1)=="content-length:"{n=$2} END{print n}')
  fi
  if [[ "$CODE" == 404 ]]; then
    rm -f "$LIVE_APK"
    echo "  (no APK on live; the site deploys without one)"
  elif [[ $RC -ne 0 || "$CODE" != 200 || ( -n "$WANT" && "$WANT" != "$GOT" ) ]]; then
    echo "✖ Could not download the live APK whole (curl $RC, HTTP ${CODE:-?}, ${GOT:-0} of ${WANT:-?} bytes)." >&2
    echo "  Nothing deployed, so the APK on the site stays. Try again in a minute." >&2
    exit 1
  elif [[ "$CT" == application/vnd.android.package-archive* ]] && apk_ok "$LIVE_APK"; then
    APK_SRC="$LIVE_APK"
    KEEP_LIVE_APK=1
    APK_DEFINE=(--dart-define=ANDROID_APK_URL="$APK_URL")
  else
    rm -f "$LIVE_APK"
    echo "  ⚠ No whole APK on live (${GOT} bytes, ${CT:-no type}); this deploy leaves it out" >&2
    echo "    and hides the Android download. Put a good one back on the Mac:" >&2
    echo "    scripts/deploy_web.sh --apk" >&2
  fi
fi

# The paper reader's PaddleOCR files (web/ocr/, not in git; Build 1C).
echo "▶ Paper reader files…"
node scripts/fetch_paper_ocr.mjs
# The listening-script writer (web/asr/, not in git; owner 2026-11-24).
node scripts/fetch_whisper.mjs
echo "▶ Building web…"
rm -rf build/web
flutter build web --release \
  --dart-define=CONTENT_OWNER_ID="$CONTENT_OWNER_ID" \
  --dart-define=MIDTRANS_CLIENT_KEY="$MIDTRANS_CLIENT_KEY" \
  "${VERSION_FLAGS[@]}" \
  "${KEY_DEFINES[@]}" \
  ${APK_DEFINE[@]+"${APK_DEFINE[@]}"}   # empty-array-safe on macOS bash 3.2
# One download per font file; checks the front page's Firestore address.
node tool/web_postbuild.mjs build/web

if [[ "$MODE" != "--web-only" || "$KEEP_LIVE_APK" == 1 ]]; then
  if ! apk_ok "$APK_SRC"; then
    echo "✖ $APK_SRC is not a whole APK; nothing deployed." >&2
    exit 1
  fi
  mkdir -p build/web/downloads
  cp "$APK_SRC" build/web/downloads/easy-study.apk
  echo "▶ APK: $(du -h build/web/downloads/easy-study.apk | cut -f1) → $APK_URL"
  # In-app update (owner 2026-12-15): version + SHA-256 of this APK for the app.
  if [[ "$KEEP_LIVE_APK" == 1 ]]; then
    node tool/apk_info.mjs build/web/downloads/easy-study.apk build/web/downloads/easy-study.json \
      --live "${APK_URL%.apk}.json"
  else
    node tool/apk_info.mjs build/web/downloads/easy-study.apk build/web/downloads/easy-study.json
  fi
fi

echo "▶ Deploying hosting…"
firebase deploy --only hosting --project chinese-tracker
