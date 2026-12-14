// Runs after `flutter build web` (scripts/deploy_web.sh and
// scripts/run_emulator_web.sh, 2026-12-10).
//
//   node tool/web_postbuild.mjs <build dir> [--emulator]
//                               [--firebase-config staging/firebase-web-config.json]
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
// 3. --firebase-config <file> (staging, docs/STAGING.md): the front page and
//    the push service worker use that project instead of chinese-tracker.
// 4. index.html: the engine and Firebase script versions, so the page can
//    ask for them at once (review 2026-12-14).
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { join } from "node:path";

const dir = process.argv[2];
const emulator = process.argv.includes("--emulator");
const cfgAt = process.argv.indexOf("--firebase-config");
const cfgFile = cfgAt > 0 ? process.argv[cfgAt + 1] : null;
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

const indexPath = join(dir, "index.html");
{
  const boot = readFileSync(join(dir, "flutter_bootstrap.js"), "utf8");
  const engine = /"engineRevision":"([0-9a-f]{40})"/.exec(boot)?.[1] ?? "";
  let sdk = "";
  try {
    const cfg = JSON.parse(readFileSync(".dart_tool/package_config.json", "utf8"));
    const pkg = cfg.packages.find((p) => p.name === "firebase_core_web");
    const file = new URL("lib/src/firebase_sdk_version.dart", pkg.rootUri.replace(/\/?$/, "/"));
    sdk = /'(\d+\.\d+\.\d+)'/.exec(readFileSync(file, "utf8"))?.[1] ?? "";
  } catch (e) {
    console.warn(`  (Firebase script version not found: ${e.message})`);
  }
  const page = readFileSync(indexPath, "utf8");
  const next = page.replace("var ENGINE = '';", `var ENGINE = '${engine}';`)
    .replace("var FIREBASE_JS = '';", `var FIREBASE_JS = '${sdk}';`);
  if (!engine || next === page) {
    console.error("✖ index.html: no engine version to fill in");
    process.exit(1);
  }
  writeFileSync(indexPath, next);
  console.log(`▶ index.html asks early for engine ${engine.slice(0, 8)} and Firebase JS ${sdk || "(unknown)"}`);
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

// Staging: another project's public web config (the FB_* defines).
if (cfgFile) {
  const cfg = JSON.parse(readFileSync(cfgFile, "utf8"));
  const pid = cfg.FB_PROJECT_ID;
  if (!pid || pid === "chinese-tracker") {
    console.error(`✖ ${cfgFile}: FB_PROJECT_ID must be the staging project, not "${pid}"`);
    process.exit(1);
  }
  const LIVE_PATH = "/projects/chinese-tracker/databases/";
  const landing = readFileSync(landingPath, "utf8");
  if (!landing.includes(LIVE_PATH)) {
    console.error("✖ landing.js has no project path to set");
    process.exit(1);
  }
  writeFileSync(landingPath, landing.replace(LIVE_PATH, `/projects/${pid}/databases/`));
  const swPath = join(dir, "firebase-messaging-sw.js");
  const sw = readFileSync(swPath, "utf8");
  const block = /firebase\.initializeApp\(\{[\s\S]*?\}\);/;
  if (!block.test(sw)) {
    console.error("✖ firebase-messaging-sw.js has no initializeApp block to set");
    process.exit(1);
  }
  const conf = {
    apiKey: cfg.FB_API_KEY,
    appId: cfg.FB_APP_ID,
    messagingSenderId: cfg.FB_MESSAGING_SENDER_ID,
    projectId: pid,
    authDomain: cfg.FB_AUTH_DOMAIN,
    storageBucket: cfg.FB_STORAGE_BUCKET,
  };
  writeFileSync(swPath, sw.replace(block, `firebase.initializeApp(${JSON.stringify(conf, null, 2)});`));
  console.log(`▶ front page and push worker use the staging project ${pid}`);
}
