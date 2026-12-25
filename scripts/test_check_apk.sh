#!/usr/bin/env bash
# Tests of scripts/check_apk.sh with stand-in SDK tools; no build, no network.
# Run with: bash scripts/test_check_apk.sh
set -euo pipefail
cd "$(dirname "$0")/.."
BOX=$(mktemp -d)
trap 'rm -rf "$BOX"' EXIT
KEY="40f4a77a0a64e53fdfc5486d8b248adc362a20a14b00400f4a033380b55e58c5"

for v in 9.0.0 36.0.0; do mkdir -p "$BOX/sdk/build-tools/$v/lib"; done
touch "$BOX/sdk/build-tools/9.0.0/lib/apksigner.jar" "$BOX/sdk/build-tools/36.0.0/lib/apksigner.jar"
# The older tools must not be picked.
printf '#!/usr/bin/env bash\nexit 1\n' > "$BOX/sdk/build-tools/9.0.0/aapt"
cat > "$BOX/sdk/build-tools/36.0.0/aapt" <<'EOF'
#!/usr/bin/env bash
echo "package: name='x.y' versionCode='${T_BUILD}' versionName='${T_NAME}' platformBuildVersionName='16'"
[[ "$T_DEBUG" == 1 ]] && echo "application-debuggable"
exit 0
EOF
mkdir -p "$BOX/java/bin" "$BOX/empty"
cat > "$BOX/java/bin/java" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == "-version" ]] && exit 0
[[ "$T_CERT" == broken ]] && exit 1
echo "Signer #1 certificate SHA-256 digest: $T_CERT"
EOF
chmod +x "$BOX"/sdk/build-tools/*/aapt "$BOX/java/bin/java"
echo apk > "$BOX/a.apk"
echo '{"version":"0.1.9","build":90,"sha256":"x"}' > "$BOX/live.json"
LIVE="file://$BOX/live.json"
# curl of Windows wants file:///C:/...
command -v cygpath >/dev/null && LIVE="file:///$(cygpath -m "$BOX")/live.json"

# want <0|1> <words of the answer> <VAR=value...>: pubspec 0.2.0, commit 100.
want() {
  local rc=0 out code="$1" words="$2"
  shift 2
  out=$(env ANDROID_HOME="$BOX/sdk" JAVA_HOME="$BOX/java" T_NAME=0.2.0 T_BUILD=100 T_DEBUG=0 \
    T_CERT="$KEY" T_LIVE="$LIVE" T_FLAG= "$@" \
    bash -c 'bash scripts/check_apk.sh "$0" 0.2.0 100 "$T_LIVE" $T_FLAG' "$BOX/a.apk" 2>&1) || rc=$?
  if [[ "$rc" != "$code" || "$out" != *"$words"* ]]; then
    echo "✖ wanted $code \"$words\", got $rc: $out" >&2
    exit 1
  fi
}
want 0 "APK checked: 0.2.0 (100)"
want 0 "APK checked: 0.2.0 (91)" T_BUILD=91
want 1 "not newer than the live build 90" T_BUILD=90
want 1 "cannot be read" T_BUILD=91 T_LIVE=file:///none
want 0 "APK checked" T_LIVE=file:///none
want 1 "pubspec.yaml says 0.2.0" T_NAME=0.1.9
want 1 "debug build" T_DEBUG=1
want 1 "release key" T_CERT=abc
want 1 "signature is not valid" T_CERT=broken

# No tools: refused, and only the flag goes on. With the tools the flag skips
# nothing.
want 1 "debug build" T_DEBUG=1 T_FLAG=--no-apk-check
mkdir -p "$BOX/repo/scripts"
cp scripts/check_apk.sh "$BOX/repo/scripts/"
bare() {
  env -u ANDROID_HOME -u ANDROID_SDK_ROOT -u LOCALAPPDATA HOME="$BOX/empty" \
    bash "$BOX/repo/scripts/check_apk.sh" "$BOX/a.apk" 0.2.0 100 "$LIVE" "$@" 2>&1
}
if out=$(bare); then echo "✖ no tools must refuse" >&2; exit 1; fi
[[ "$out" == *"--no-apk-check"* ]] || { echo "✖ $out" >&2; exit 1; }
out=$(bare --no-apk-check)
[[ "$out" == *"NOT checked"* ]] || { echo "✖ $out" >&2; exit 1; }

echo "check_apk: all checks passed"
