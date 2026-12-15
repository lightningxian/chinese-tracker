#!/usr/bin/env node
// In-app update (owner 2026-12-15): writes downloads/easy-study.json next to
// the APK the deploy publishes: { version, build, sha256 }. The Android app
// reads it, offers Update when `build` is newer than its own, and checks the
// download against `sha256`.
//
//   node tool/apk_info.mjs <apk> <out.json>                 # APK built here
//   node tool/apk_info.mjs <apk> <out.json> --live <url>    # the live APK kept
//
// Built here: the version comes from Gradle's output-metadata.json, used only
// when that build's APK is byte for byte the one being published. Kept live:
// the live easy-study.json is reused only when its sha256 matches. Otherwise
// no file is written (the app then simply offers no update) and it says so.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';

const [apk, out, flag, liveUrl] = process.argv.slice(2);
if (!apk || !out) {
  console.error('usage: node tool/apk_info.mjs <apk> <out.json> [--live <url>]');
  process.exit(2);
}
const sha = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
const apkSha = sha(apk);
let info = null;

if (flag === '--live') {
  try {
    const res = await fetch(`${liveUrl}?t=${Date.now()}`);
    if (res.ok) {
      const j = await res.json();
      if (j && j.sha256 === apkSha && Number.isInteger(j.build)) info = j;
    }
  } catch (e) {
    console.error(`  (live easy-study.json not read: ${e.message})`);
  }
} else {
  const dir = 'build/app/outputs/apk/release';
  const meta = `${dir}/output-metadata.json`;
  const built = `${dir}/app-release.apk`;
  if (existsSync(meta) && existsSync(built) && sha(built) === apkSha) {
    const el = JSON.parse(readFileSync(meta, 'utf8')).elements?.[0];
    if (el && Number.isInteger(el.versionCode)) {
      info = { version: el.versionName, build: el.versionCode, sha256: apkSha };
    }
  }
}

if (!info) {
  console.error('  ⚠ No version file for this APK: phones will not be offered it as an update.');
  process.exit(0);
}
writeFileSync(out, JSON.stringify({ version: info.version, build: info.build, sha256: info.sha256 }) + '\n');
console.log(`▶ Update file: ${info.version} (${info.build})`);
