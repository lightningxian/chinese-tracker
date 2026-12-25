#!/usr/bin/env bash
# Checks an Android APK built on this machine before deploy_web.sh publishes
# it. A deploy with no flag reuses whatever APK lies in the build folder: an
# old one, a debug one or one signed with another key would leave every phone
# without its update.
#
#   scripts/check_apk.sh <apk> <version name> <commit count> <live json url> [--no-apk-check]
#
# The version name must be the one of pubspec.yaml, the build number the commit
# count (or at least higher than the live one), the build a release one, and
# the signing certificate the release one. --no-apk-check: go on when the
# Android SDK tools are not on this machine (nothing is skipped when they are).
# Reads only; never deploys. Tests: scripts/test_check_apk.sh
set -euo pipefail

APK="$1"
WANT_NAME="$2"
COMMITS="$3"
LIVE_JSON_URL="$4"
UNCHECKED_OK="${5:-}"
RELEASE_CERT="40f4a77a0a64e53fdfc5486d8b248adc362a20a14b00400f4a033380b55e58c5"

refuse() {
  echo "✖ $APK is not published: $1" >&2
  echo "  ${2:-Build a new one with scripts/deploy_web.sh --apk, or keep the live one with --web-only.}" >&2
  exit 1
}

# Without tools nothing can be checked: stop, unless the caller knows.
no_tools() {
  if [[ "$UNCHECKED_OK" == "--no-apk-check" ]]; then
    echo "  ⚠ $1: the version and the signing key of the APK are NOT checked (--no-apk-check)." >&2
    exit 0
  fi
  refuse "$1, so its version and signing key cannot be checked." \
    "Install the Android SDK build-tools (or set ANDROID_HOME), use --web-only, or add --no-apk-check on purpose."
}

[[ -f "$APK" ]] || refuse "the file does not exist."

# The newest build-tools folder that has both tools: ANDROID_HOME, the SDK
# Flutter uses (android/local.properties), then the usual places.
sdk_dirs() {
  echo "${ANDROID_HOME:-}"
  echo "${ANDROID_SDK_ROOT:-}"
  local props
  props="$(dirname "$0")/../android/local.properties"
  [[ -f "$props" ]] && sed -n 's/^sdk\.dir=//p' "$props" | tr -d '\r' | sed -e 's/\\:/:/g' -e 's/\\\\/\//g'
  echo "$HOME/Library/Android/sdk"
  echo "$HOME/Android/Sdk"
  [[ -n "${LOCALAPPDATA:-}" ]] && echo "$LOCALAPPDATA/Android/Sdk"
  return 0
}
AAPT=""
SIGNER=""
while IFS= read -r sdk; do
  [[ -n "$sdk" && -d "$sdk/build-tools" ]] || continue
  while IFS= read -r v; do
    dir="$sdk/build-tools/$v"
    [[ -f "$dir/lib/apksigner.jar" ]] || continue
    for name in aapt2 aapt2.exe aapt aapt.exe; do
      [[ -f "$dir/$name" ]] && AAPT="$dir/$name" && SIGNER="$dir/lib/apksigner.jar" && break
    done
  done < <(ls -1 "$sdk/build-tools" | sort -t. -k1,1n -k2,2n -k3,3n)
  [[ -n "$SIGNER" ]] && break
done < <(sdk_dirs)
[[ -n "$SIGNER" ]] || no_tools "The Android SDK build-tools are not found"

# JAVA_HOME first (deploy_web.sh sets it on the Mac), then PATH, then the Java
# of Android Studio.
JAVA=""
for j in "${JAVA_HOME:-/none}/bin/java" java \
  "/c/Program Files/Android/Android Studio/jbr/bin/java" \
  "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java"; do
  if "$j" -version >/dev/null 2>&1; then JAVA="$j"; break; fi
done
[[ -n "$JAVA" ]] || no_tools "Java is not found"

BADGING=$("$AAPT" dump badging "$APK" 2>/dev/null | tr -d '\r') || refuse "aapt cannot read it."
NAME=$(sed -n "s/^package:.* versionName='\([^']*\)'.*/\1/p" <<<"$BADGING")
BUILD=$(sed -n "s/^package:.* versionCode='\([0-9]*\)'.*/\1/p" <<<"$BADGING")
[[ -n "$NAME" && -n "$BUILD" ]] || refuse "it has no version."

[[ "$NAME" == "$WANT_NAME" ]] || refuse "it is version $NAME, pubspec.yaml says $WANT_NAME."
if [[ "$BUILD" != "$COMMITS" ]]; then
  LIVE=$(curl -fsL "$LIVE_JSON_URL" 2>/dev/null | sed -n 's/.*"build": *\([0-9][0-9]*\).*/\1/p') || LIVE=""
  [[ -n "$LIVE" ]] ||
    refuse "it is build $BUILD, not $COMMITS (this commit), and the live build number cannot be read."
  [[ "$BUILD" -gt "$LIVE" ]] ||
    refuse "it is build $BUILD, not $COMMITS (this commit) and not newer than the live build $LIVE."
fi
if grep -q '^application-debuggable' <<<"$BADGING"; then refuse "it is a debug build."; fi

CERTS=$("$JAVA" -jar "$SIGNER" verify --print-certs "$APK" 2>/dev/null | tr -d '\r') ||
  refuse "its signature is not valid."
CERT=$(sed -n 's/.*certificate SHA-256 digest: *//p' <<<"$CERTS" | sort -u)
[[ "$CERT" == "$RELEASE_CERT" ]] || refuse "it is not signed with the release key (certificate: ${CERT:-none})."

echo "▶ APK checked: $NAME ($BUILD), release build, release key"
