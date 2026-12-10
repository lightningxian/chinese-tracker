// Runs after `flutter build web` (scripts/deploy_web.sh and
// scripts/run_emulator_web.sh, 2026-12-10).
//
//   node tool/web_postbuild.mjs <build dir> [--emulator]
//
// 1. FontManifest.json: one entry per font file. pubspec lists the Chinese
//    reading font twice (regular and a weight-700 alias, so Android never
//    draws fake-bold Chinese). The web engine ignores the weight and
//    downloaded the same 1.3 MB file twice; one entry draws the same.
//    The same reading font is then taken out of the list on the web
//    (Build 10): the engine waits for every listed font before it draws
//    the first frame, and this one is 1.3 MB. lib/main.dart loads it with
//    a FontLoader instead, alongside the Firebase start. Android keeps it.
// 2. --emulator: the plain-HTML front page (web/landing.js) reads
//    settings/landing and settings/pricing from the local emulator instead
//    of the live database.
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { join } from "node:path";

const dir = process.argv[2];
const emulator = process.argv.includes("--emulator");
if (!dir || !existsSync(join(dir, "index.html"))) {
  console.error("Usage: node tool/web_postbuild.mjs <build dir> [--emulator]");
  process.exit(1);
}

const manifestPath = join(dir, "assets", "FontManifest.json");
if (existsSync(manifestPath)) {
  const families = JSON.parse(readFileSync(manifestPath, "utf8"));
  let removed = 0;
  for (const family of families) {
    const seen = new Set();
    family.fonts = family.fonts.filter((f) => {
      if (seen.has(f.asset)) { removed++; return false; }
      seen.add(f.asset);
      return true;
    });
  }
  const LAZY = "Noto Sans SC Reading";
  const kept = families.filter((f) => f.family !== LAZY);
  if (kept.length !== families.length - 1) {
    console.error(`✖ FontManifest has no "${LAZY}" family to take out`);
    process.exit(1);
  }
  writeFileSync(manifestPath, JSON.stringify(kept));
  console.log(`▶ FontManifest: ${removed} duplicate font download(s) removed; "${LAZY}" loads after start`);
}

const LIVE = "https://firestore.googleapis.com/v1/";
const landingPath = join(dir, "landing.js");
if (existsSync(landingPath)) {
  const js = readFileSync(landingPath, "utf8");
  if (!js.includes(LIVE)) {
    console.error("✖ landing.js has no Firestore address to set");
    process.exit(1);
  }
  if (emulator) {
    writeFileSync(landingPath, js.replace(LIVE, "http://127.0.0.1:8080/v1/"));
    console.log("▶ landing.js reads the Firestore emulator");
  }
}
