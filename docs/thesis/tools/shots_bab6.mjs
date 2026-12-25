#!/usr/bin/env node
// Thesis Bab VI (Implementasi Desain): one screenshot per page, written as
// docs/thesis/word/bab6_lengkap/fig_6_<n>.png (n = shot number). The book
// shows twelve of them: clean_shots.mjs cleans the shots and copies those
// twelve to docs/thesis/word/fig_6_<figure>.png (mapping in bab6_book.mjs).
// Same mechanics as tool/screenshots/run.mjs: headless Chrome through the
// DevTools protocol against the EMULATOR bundle with the trial seed.
//
//   firebase emulators:start --project chinese-tracker
//   python3 -I scripts/seed_trial.py emulator
//   scripts/run_emulator_web.sh                  (serves build/web-emulator on :5181)
//   node docs/thesis/tools/shots_bab6.mjs [--base http://127.0.0.1:5181] [--only 6,12]
//   node docs/thesis/tools/clean_shots.mjs
//
// Every shot: a fresh browser context, Indonesian, light, 1280 x 776. The
// emulator bundle signs in with ?as=<email> (emulator-only password) and
// opens a tab with ?tab=N. Never point it at the live site: ?as= exists
// only in the emulator bundle. Ids that depend on the seed (today's
// session, a booked class) are looked up on the Firestore emulator.
// The Auth emulator's warning bar is hidden, so the picture is the whole
// page: until 2026-12-10 the shots were 800 high and clean_shots.mjs cut the
// bar off, which also cut the buttons a page pins to its bottom edge (the
// exercise player of v0.1.72).
import {spawn} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {BOOK} from "./bab6_book.mjs";
import {call, ensureRunningClass} from "./emu_prep.mjs";
import {LABELS_EXPRESSION, pickLabel} from "./page_labels.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.join(HERE, "..", "..", "..");
const OUT = path.join(ROOT, "docs", "thesis", "word", "bab6_lengkap");
const args = process.argv.slice(2);
const opt = (n, d) => (args.includes(n) ? args[args.indexOf(n) + 1] : d);
const BASE = opt("--base", "http://127.0.0.1:5181").replace(/\/$/, "");
const ONLY = (opt("--only", "") || "").split(",").filter(Boolean).map(Number);
const FS = "http://127.0.0.1:8080/v1/projects/chinese-tracker/databases/(default)/documents";
const D = "@test.chinesetracker";
const WIDTH = 1280, HEIGHT = 776;
if (!/^http:\/\/(127\.0\.0\.1|localhost)(:\d+)?$/.test(BASE)) {
  console.error("Emulator bundle on localhost only.");
  process.exit(2);
}

// ---- seed lookups (Firestore emulator REST; "owner" bypasses the rules locally)
async function runQuery(collectionId, where) {
  const body = {structuredQuery: {from: [{collectionId}], limit: 500, ...(where ? {where} : {})}};
  const r = await fetch(`${FS}:runQuery`, {method: "POST",
    headers: {"Content-Type": "application/json", Authorization: "Bearer owner"},
    body: JSON.stringify(body)});
  const rows = await r.json();
  return rows.filter((x) => x.document).map((x) => ({
    id: x.document.name.split("/").pop(),
    ...Object.fromEntries(Object.entries(x.document.fields || {})
        .map(([k, v]) => [k, Object.values(v)[0]])),
  }));
}
const eq = (fieldPath, stringValue) =>
  ({fieldFilter: {field: {fieldPath}, op: "EQUAL", value: {stringValue}}});
const jakartaToday = () => new Date(Date.now() + 7 * 3600 * 1000).toISOString().slice(0, 10);

const users = await runQuery("users");
const uidOf = (email) => (users.find((u) => u.email === email) || {}).id;
const teacherUid = uidOf(`teacher${D}`);
const student1Uid = uidOf(`student1${D}`);
// The progress report is shown for the seed's "healthy" student of the teacher account: twelve weeks of
// practice, tests, attendance and a teacher's note. The report of v0.1.72 draws its chart only from three
// weeks of practice on; student1 has one week and would show a line of text instead.
const reportStudent = `student13${D}`;
const reportUid = uidOf(reportStudent);
if (!teacherUid || !student1Uid || !reportUid) throw new Error("Seed the emulator first (seed_trial.py).");
const today = jakartaToday();
const teacherSessions = (await runQuery("class_sessions", eq("teacherId", teacherUid)))
    .filter((s) => s.sessionDate >= today && s.status !== "cancelled")
    .sort((a, b) => `${a.sessionDate}${a.startMinutes}`.localeCompare(`${b.sessionDate}${b.startMinutes}`));
// The session page is shown for a class that is running now, with booked
// students: the seed's timetable has no class on some days, so one is made
// through the app's own functions (emu_prep.mjs) when it is missing.
let todaySession = null;
try {
  todaySession = (await ensureRunningClass()).sessionId;
} catch (err) {
  console.log(`no running class (${err.message}); the next class of the teacher is shown instead`);
  todaySession = (teacherSessions.find((s) => s.sessionDate === today && Number(s.startMinutes) > 0) ||
    teacherSessions[0] || {}).id;
}
const attendance = (await runQuery("attendance", eq("studentId", student1Uid)))
    .filter((a) => a.sessionDate >= today)
    .sort((a, b) => a.sessionDate.localeCompare(b.sessionDate));
// A booking first; the demo seed also lists the student on older-style sessions.
const bookedSession = ((attendance.find((a) => a.booked === true) || attendance[0]) || {}).sessionId;
console.log(`teacher ${teacherUid} · student1 ${student1Uid} · today ${today} · ` +
  `session ${todaySession || "-"} · booked ${bookedSession || "-"}`);

// [number, account (null = signed out), start path, tab, deep route, caption, click]
// click = one target or a list of targets pressed one after the other, after the page
// is up (a dialog shows more than an empty list). Since v0.1.79 every shell opens a tab with ?tab=N,
// in the order of ShellTabs (lib/core/utils/shell_tabs.dart): teacher 2 = exercises, 5 = tests.
// A target is a point [x, y] or a label: "text" or {text, exact, role, nth} (page_labels.mjs);
// {scroll: pixels} turns the mouse wheel over the middle of the page instead.
// Buttons are pressed by their label, never by a point: a new row on a page (the holiday line on the
// class page, a wider header) moves a button, and a point then opens nothing (shot 23 at v0.1.110).
// The caption is the Indonesian figure title used in BAB_VI_IMPLEMENTASI.md.
// Checked at v0.1.110 (2026-12-25): tab numbers and routes are those of v0.1.84. The admin menu has
// three new pages that are not tabs (Kelas = /admin/classes-now, Kata Kuis = /admin/quiz-words,
// Pratinjau = /admin/preview); shot 14 stays on the calendar (tab 4), now the second line of the Kelas group.
const SHOTS = [
  [1, null, "/", null, null, "Halaman depan"],
  [2, null, "/login", null, null, "Halaman masuk"],
  [3, null, "/register", null, null, "Halaman pendaftaran murid"],
  [4, `pending1${D}`, "/", null, null, "Halaman tunggu persetujuan"],
  [5, null, "/placement", null, null, "Tes penempatan untuk calon murid"],
  [6, `admin${D}`, "/", 0, null, "Dashboard admin"],
  [7, `admin${D}`, "/", 1, null, "Daftar pengguna"],
  [8, `admin${D}`, "/", null, "/admin/users/approval", "Persetujuan pendaftaran"],
  [9, `admin${D}`, "/", null, `/admin/users/${student1Uid}`, "Profil murid di sisi admin"],
  [10, `admin${D}`, "/", 2, null, "Daftar paket latihan"],
  [11, `admin${D}`, "/", null, "/admin/question-bank", "Bank soal"],
  [12, `admin${D}`, "/", null, "/admin/tests/codes", "Daftar kode tes"],
  [13, `admin${D}`, "/", null, "/admin/timetable", "Jadwal mingguan"],
  [14, `admin${D}`, "/", 4, null, "Daftar sesi kelas"],
  [15, `admin${D}`, "/", 5, null, "Daftar voucher"],
  [16, `admin${D}`, "/", null, "/admin/price-list", "Daftar harga"],
  [17, `admin${D}`, "/", 6, null, "Daftar tagihan dan pembayaran"],
  [18, `admin${D}`, "/", null, "/admin/tests/promotion", "Verifikasi kenaikan tingkat"],
  // Period "3 bulan terakhir", then Hitung ulang on each month, last month first (a fresh seed
  // has no report yet). By label: the red notice above the table moves the rows while a month is missing.
  [19, `admin${D}`, "/", 7, null, "Laporan bulanan", ["3 bulan terakhir",
    {text: "Hitung ulang", nth: 2}, {text: "Hitung ulang", nth: 1}, {text: "Hitung ulang", nth: 0}]],
  [20, `admin${D}`, "/", 9, null, "Pengumuman", {text: "Pengumuman baru", role: "button"}],
  [21, `teacher${D}`, "/", 0, null, "Dashboard guru"],
  [22, `teacher${D}`, "/", null, "/teacher/schedule", "Jadwal mengajar guru"],
  // Tutup sesi opens the attendance list (hadir, izin, alpa) of the running class; nothing is saved.
  [23, `teacher${D}`, "/", null, todaySession ? `/teacher/session/${todaySession}` : null,
    "Halaman sesi dan absensi", {text: "Tutup sesi", role: "button"}],
  [24, `teacher${D}`, "/", 2, null, "Paket latihan guru"],
  [25, `teacher${D}`, "/", 5, null, "Tes di sisi guru"],
  // Scrolled a little, so the token and the students under it are in one picture.
  [26, `teacher${D}`, "/", null, "SUPERVISE", "Pengawasan sesi tes", {scroll: 88}],
  [27, `teacher${D}`, "/", null, "/teacher/tests/marking", "Antrean penilaian"],
  [28, `teacher${D}`, "/", null, `/teacher/student/${reportUid}/progress`, "Laporan progress murid di sisi guru"],
  // Since v0.1.107 the home page has a Today card above "Lanjutkan belajar", which puts the classes to
  // book under the bottom edge. Scrolled past the greeting and its three tiles (they end at y = 165, the
  // top bar is 56 high), so the Today card, the exercises and the first class to book are in one picture.
  [29, `student1${D}`, "/", 0, null, "Beranda murid dan pemesanan sesi", {scroll: 116}],
  // The Classes tab opens on "Pesan kelas"; the history is its second part (v0.1.79).
  [30, `student1${D}`, "/", 1, null, "Riwayat kelas dan voucher murid", "Riwayat & voucher"],
  [31, `student1${D}`, "/", null, bookedSession ? `/student/class/${bookedSession}` : null,
    "Halaman kelas yang dipesan"],
  [32, `student1${D}`, "/", 2, null, "Daftar latihan murid"],
  [33, `student1${D}`, "/", null, "/student/exercise/pkg_typing", "Pemutar latihan (soal ketik)"],
  [34, `student1${D}`, "/", 4, null, "Tes: memasukkan token"],
  [35, `student1${D}`, "/", null, "/student/test-leaderboard/H3BOARD", "Leaderboard kode tes"],   // the seed's board of 28 students
  [36, `student1${D}`, "/", 5, null, "Voucher dan pembayaran murid"],
  [37, reportStudent, "/", 3, null, "Laporan progress murid"],
];

const chrome = [process.env.CHROME,
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
  "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe", "/usr/bin/google-chrome"]
    .filter(Boolean).find((c) => fs.existsSync(c));
if (!chrome) throw new Error("Chrome not found (set CHROME)");

// The teacher opens a session of the seed's code; two students join with its token and one of them hands
// in the first part, so the list under the token shows who is on which part. On a fresh seed only: a
// student who sat the code before stays with the earlier session and the list is empty.
async function openSupervision() {
  const code = "H3DEMO1";
  const session = await call(`teacher${D}`, "openTestSession", {codeId: code});
  try {
    await call(`student2${D}`, "startTest", {token: session.token});
    await call(`student3${D}`, "startTest", {token: session.token});
    await call(`student3${D}`, "submitTestPart", {codeId: code, partIndex: 0, answers: {}});
  } catch (err) {
    console.log(`  (the students under the token are missing, seed again for them: ${err.message})`);
  }
  return `/teacher/tests/supervise/${session.sessionId}`;
}

const profile = fs.mkdtempSync(path.join(os.tmpdir(), "shots-chrome-"));
const proc = spawn(chrome, ["--headless=new", "--disable-gpu", "--no-first-run",
  "--no-default-browser-check", `--user-data-dir=${profile}`, "--remote-debugging-port=0",
  "--force-color-profile=srgb", "--hide-scrollbars", "about:blank"], {stdio: "ignore"});
const portFile = path.join(profile, "DevToolsActivePort");
const t0 = Date.now();
while (!fs.existsSync(portFile) || !fs.readFileSync(portFile, "utf8").includes("\n")) {
  if (Date.now() - t0 > 20000) throw new Error("Chrome did not start");
  await new Promise((r) => setTimeout(r, 200));
}
const devPort = fs.readFileSync(portFile, "utf8").split("\n")[0].trim();
const version = await (await fetch(`http://127.0.0.1:${devPort}/json/version`)).json();
const ws = new WebSocket(version.webSocketDebuggerUrl);
await new Promise((r, j) => {
  ws.onopen = r;
  ws.onerror = j;
});
let nextId = 1;
const pending = new Map();
ws.onmessage = (ev) => {
  const m = JSON.parse(ev.data);
  if (m.id && pending.has(m.id)) {
    pending.get(m.id)(m);
    pending.delete(m.id);
  }
};
const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
  const id = nextId++;
  pending.set(id, (m) => (m.error ? reject(new Error(`${method}: ${m.error.message}`)) : resolve(m.result)));
  ws.send(JSON.stringify({id, method, params, ...(sessionId ? {sessionId} : {})}));
});
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const sheet = ["# Bab VI screenshots", "",
  "Made by `docs/thesis/tools/shots_bab6.mjs` on the emulator bundle with the trial seed",
  `(${new Date().toISOString().slice(0, 10)}), Indonesian, light, ${WIDTH} x ${HEIGHT}.`, "",
  "All shots are in `docs/thesis/word/bab6_lengkap/`. The book shows the twelve with a figure",
  "number (`bab6_book.mjs`); `clean_shots.mjs` copies them to `docs/thesis/word/fig_6_<n>.png`.", "",
  "| Tangkapan | Gambar di buku | Halaman |", "|---|---|---|"];
const failures = [];

for (const [n, who, start, tab, deep, caption, click] of SHOTS) {
  if (ONLY.length && !ONLY.includes(n)) continue;
  const file = `fig_6_${n}.png`;
  if (deep === null && start === null) {
    failures.push(`${file}: no route (seed id missing)`);
    continue;
  }
  const {browserContextId} = await send("Target.createBrowserContext");
  try {
    const {targetId} = await send("Target.createTarget", {url: "about:blank", browserContextId});
    const {sessionId} = await send("Target.attachToTarget", {targetId, flatten: true});
    await send("Page.enable", {}, sessionId);
    await send("Emulation.setDeviceMetricsOverride",
        {width: WIDTH, height: HEIGHT, deviceScaleFactor: 1, mobile: false}, sessionId);
    await send("Emulation.setEmulatedMedia",
        {features: [{name: "prefers-color-scheme", value: "light"}]}, sessionId);
    await send("Page.addScriptToEvaluateOnNewDocument", {source:
      "try { localStorage.setItem('flutter.app_locale', '\"id\"'); } catch (e) {}\n" +
      // The Auth emulator's warning bar says nothing about the system (the demo video hides it the same way).
      "(() => { const add = () => { const st = document.createElement('style'); st.textContent = '.firebase-emulator-warning{display:none!important}'; (document.head || document.documentElement).appendChild(st); }; if (document.documentElement) add(); else addEventListener('DOMContentLoaded', add); })();"},
    sessionId);
    const q = new URLSearchParams();
    if (who) q.set("as", who);
    if (tab !== null) q.set("tab", String(tab));
    await send("Page.navigate", {url: `${BASE}${start}${q.toString() ? `?${q}` : ""}`}, sessionId);
    const evaluate = async (expression) => (await send("Runtime.evaluate",
        {expression, returnByValue: true, awaitPromise: true}, sessionId)).result.value;
    if (who) {
      const role = who.startsWith("pending") ? "/waiting" : who.startsWith("student") ? "/student" :
        who.startsWith("teacher") ? "/teacher" : "/admin";
      const until = Date.now() + 40000;
      while (!(await evaluate("location.pathname")).startsWith(role)) {
        if (Date.now() > until) throw new Error(`not signed in as ${who}`);
        await sleep(500);
      }
    }
    await sleep(3000);
    if (deep) {
      const route = deep === "SUPERVISE" ? await openSupervision() : deep;
      await evaluate(`history.pushState({}, '', ${JSON.stringify(route)}); ` +
        "dispatchEvent(new PopStateEvent('popstate')); true");
    }
    const isPoint = (c) => Array.isArray(c) && c.length === 2 && c.every((v) => typeof v === "number");
    for (const target of click ? (Array.isArray(click) && !isPoint(click) ? click : [click]) : []) {
      await sleep(4000);
      if (target.scroll) {
        await send("Input.dispatchMouseEvent", {type: "mouseWheel", x: 730, y: 400, deltaX: 0, deltaY: target.scroll}, sessionId);
        continue;
      }
      let point = isPoint(target) ? target : null;
      for (const until = Date.now() + 12000; !point;) {
        const hit = pickLabel((await evaluate(LABELS_EXPRESSION)) || [], target, WIDTH, HEIGHT);
        if (hit) point = [hit.x, hit.y];
        else if (Date.now() > until) throw new Error(`no element ${JSON.stringify(target)}`);
        else await sleep(400);
      }
      const [x, y] = point;
      await send("Input.dispatchMouseEvent", {type: "mouseMoved", x, y}, sessionId);
      await send("Input.dispatchMouseEvent", {type: "mousePressed", x, y, button: "left", clickCount: 1}, sessionId);
      await send("Input.dispatchMouseEvent", {type: "mouseReleased", x, y, button: "left", clickCount: 1}, sessionId);
    }
    // The pointer leaves the last button, so its tooltip is not in the picture.
    if (click) await send("Input.dispatchMouseEvent", {type: "mouseMoved", x: WIDTH - 4, y: 400}, sessionId);
    await sleep(deep || click ? 7000 : 5000);
    const {data} = await send("Page.captureScreenshot", {format: "png"}, sessionId);
    fs.writeFileSync(path.join(OUT, file), Buffer.from(data, "base64"));
    sheet.push(`| ${n} | ${BOOK[n] ? `6.${BOOK[n]}` : "–"} | ${caption} |`);
    console.log(`${file}: saved (${caption})`);
  } catch (err) {
    failures.push(`${file}: ${err.message}`);
    console.log(`${file}: FAILED ${err.message}`);
  }
  await send("Target.disposeBrowserContext", {browserContextId});
}

if (!ONLY.length) fs.writeFileSync(path.join(HERE, "shots_bab6.md"), sheet.join("\n") + "\n");
if (failures.length) console.log(`\n${failures.length} failed:\n${failures.join("\n")}`);
ws.close();
proc.kill();
setTimeout(() => {
  try {
    fs.rmSync(profile, {recursive: true, force: true});
  } catch {
    // Chrome may still hold the folder for a moment.
  }
  process.exit(failures.length ? 1 : 0);
}, 500);
