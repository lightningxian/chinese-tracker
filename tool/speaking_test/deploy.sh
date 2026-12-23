#!/usr/bin/env bash
# Puts the voice test page on its own temporary link (Firebase Hosting preview
# channel "voice-test", gone after 14 days). The live site does not change.
# NEVER use `firebase deploy` with this folder's firebase.json: that would
# replace the whole live site with this page.
# Remove the link early: firebase hosting:channel:delete voice-test --project chinese-tracker
set -euo pipefail
cd "$(dirname "$0")/../.."
node tool/speaking_test/test.mjs
firebase hosting:channel:deploy voice-test --expires 14d --no-authorized-domains \
  --config tool/speaking_test/firebase.json --project chinese-tracker
