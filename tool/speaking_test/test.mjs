// Checks the voice test page in headless Chrome with a fake microphone, under the
// same headers as online: node tool/speaking_test/test.mjs [folder for screenshots]
import {spawn} from "node:child_process";
import fs from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import assert from "node:assert/strict";

const here = path.dirname(fileURLToPath(import.meta.url));
const shots = process.argv[2];
const headers = Object.fromEntries(JSON.parse(fs.readFileSync(path.join(here, "firebase.json"), "utf8"))
    .hosting.headers[0].headers.map((h) => [h.key, h.value]));
const TYPES = {".html": "text/html; charset=utf-8", ".js": "text/javascript", ".webmanifest": "application/manifest+json"};
const asked = [];
const server = http.createServer((q, r) => {
  asked.push(`${q.method} ${q.url}`);
  const name = path.basename(new URL(q.url, "http://x").pathname) || "index.html";
  const file = path.join(here, "public", name);
  if (!fs.existsSync(file)) return r.writeHead(404).end();
  r.writeHead(200, {...headers, "Content-Type": TYPES[path.extname(file)]}).end(fs.readFileSync(file));
});
await new Promise((ok) => server.listen(0, "127.0.0.1", ok));
const URL_ = `http://127.0.0.1:${server.address().port}/`;
const CHROME = process.env.CHROME || ["C:/Program Files/Google/Chrome/Application/chrome.exe",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "/usr/bin/google-chrome"].find((f) => fs.existsSync(f));
const sleep = (ms) => new Promise((ok) => setTimeout(ok, ms));

/** One Chrome with one page; `before` runs in the page before its own script. */
async function open(name, {allow = true, before = "", lang = "en-US"} = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "voice-"));
  const chrome = spawn(CHROME, ["--headless=new", "--no-first-run", "--remote-debugging-port=0", `--user-data-dir=${dir}`,
    `--lang=${lang}`, "--use-fake-device-for-media-stream", allow ? "--use-fake-ui-for-media-stream" : "--deny-permission-prompts",
    "--autoplay-policy=user-gesture-required", "about:blank"], {stdio: "ignore"});
  const portFile = path.join(dir, "DevToolsActivePort");
  for (let i = 0; i < 100 && !fs.existsSync(portFile); i++) await sleep(100);
  await sleep(200);
  const port = fs.readFileSync(portFile, "utf8").split("\n")[0];
  const page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((x) => x.type === "page");
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((ok) => { ws.onopen = ok; });
  let id = 0; const wait = {}; const problems = [];
  ws.onmessage = (e) => {
    const m = JSON.parse(e.data);
    if (m.id) wait[m.id]?.(m);
    else if (m.method === "Runtime.exceptionThrown") problems.push(m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text);
    else if (m.method === "Log.entryAdded" && m.params.entry.level === "error") problems.push(m.params.entry.text);
  };
  const send = (method, params = {}) => new Promise((ok) => { const i = ++id; wait[i] = ok; ws.send(JSON.stringify({id: i, method, params})); });
  const js = async (expression) => {
    const r = (await send("Runtime.evaluate", {expression, returnByValue: true, awaitPromise: true, userGesture: true})).result;
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
    return r.result.value;
  };
  await send("Runtime.enable"); await send("Log.enable"); await send("Page.enable");
  await send("Emulation.setLocaleOverride", {locale: lang});
  await send("Emulation.setDeviceMetricsOverride", {width: 375, height: 760, deviceScaleFactor: 2, mobile: true});
  if (before) await send("Page.addScriptToEvaluateOnNewDocument", {source: before});
  await send("Page.navigate", {url: URL_});
  const until = async (what, cond, ms = 8000) => {
    for (const end = Date.now() + ms; Date.now() < end; await sleep(80)) if (await js(cond)) return;
    throw new Error(`${name}: ${what} did not happen; it says "${await js("[...document.querySelectorAll('.say')].map(e=>e.textContent).join(' | ')")}"\n${problems.join("\n")}`);
  };
  await until("page open", "!!document.querySelector('#r2 .go')");
  return {js, until, problems,
    click: (sel) => js(`document.querySelector(${JSON.stringify(sel)}).click()`),
    text: (sel) => js(`document.querySelector(${JSON.stringify(sel)}).textContent`),
    out: () => js("document.querySelector('#out').value"),
    shot: async (n) => {
      if (!shots) return;
      const h = await js("document.documentElement.scrollHeight");
      await send("Emulation.setDeviceMetricsOverride", {width: 375, height: h, deviceScaleFactor: 1, mobile: true});
      fs.writeFileSync(path.join(shots, `${n}.png`), Buffer.from((await send("Page.captureScreenshot")).result.data, "base64"));
    },
    close: async () => {
      ws.close();
      const gone = new Promise((ok) => chrome.once("exit", ok));
      chrome.kill(); await gone; await sleep(300);
      // Not rmSync: its retries stop every timer, so another check's Stop came late.
      await fs.promises.rm(dir, {recursive: true, force: true, maxRetries: 5, retryDelay: 200}).catch(() => { /* the system clears its temp folder */ });
    }};
}
const RECORDING = (r) => `document.querySelector('${r} .say').textContent.startsWith('Recording…')`;
const READY = (r) => `!document.querySelector('${r} .play').disabled`;

const SAYS = (r, text) => `document.querySelector('${r} .say').textContent.startsWith(${JSON.stringify(text)})`;
const MIC = "const real = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices); let n = 0; window.streams = [];";
const OPEN_TRACKS = "streams.filter(s => s.getTracks().some(t => t.readyState === 'live')).length";
/** One take: Record, wait, Stop, until it can be played. */
async function take(p, r, ms = 900) {
  await p.click(`${r} .go`); await p.until("recording", RECORDING(r)); await sleep(ms);
  await p.click(`${r} .go`); await p.until("ready", READY(r)); await sleep(650);
}

const checks = {
  async "records and plays in both ways; a clean new take; the summary; both languages"() {
    const p = await open("both");
    assert.match(await p.text("#missing"), /step 1, 2, 3, 4\. You can still/);
    for (const r of ["#r1", "#r2"]) {
      await take(p, r, 1500);
      assert.match(await p.text(`${r} .say`), /^Recorded/);
      await p.click(`${r} .play`); await p.until("played to the end", SAYS(r, "Finished. Now choose"));
      await p.click(`${r} [data-v=clear]`);
    }
    const o = await p.out();
    assert.match(o, /^Step 2, recording: works, sounds clear$/m);
    assert.match(o, /^Step 3, recording: works, sounds clear$/m);
    assert.match(o, /^step 2: 1\.\ds \d+KB audio\/wav, peak [01]\.\d+, \d+Hz, meter new, engine running, mic \d+ms, echo\/noise\/gain 0\/0\/0, played to the end, takes \[ok\]$/m);
    assert.match(o, /^step 3: 1\.\ds \d+KB audio\/(mp4|webm)\S*, peak [01]\.\d+, .* echo\/noise\/gain 1\/1\/1, played to the end, takes \[ok\]$/m);
    assert.match(await p.text("#missing"), /step 1, 4\./);
    await take(p, "#r1");
    assert.match(await p.out(), /^Step 2, recording: recorded, no answer from the tester$/m);
    assert.match(await p.out(), /^step 2: .* played -, takes \[ok, ok\]$/m);
    await p.click("#lang");
    assert.equal(await p.text("h1"), "Tes suara");
    assert.match(await p.text("#missing"), /^Belum dijawab: langkah 1, 2, 4\./);
    assert.equal(await p.js("document.documentElement.scrollWidth <= innerWidth"), true, "fits 375 px");
    await p.shot("both_id"); await p.click("#lang"); await p.shot("both_en");
    assert.deepEqual(p.problems, []); await p.close();
  },
  async "stops by itself after 10 seconds"() {
    const p = await open("limit");
    await p.click("#r1 .go"); await p.until("recording", RECORDING("#r1"));
    await p.until("stop", READY("#r1"), 12000);
    assert.match(await p.out(), /^step 2: 10\.\ds/m); await p.close();
  },
  async "a double tap neither loses a take nor makes an empty one"() {
    const p = await open("double");
    await p.click("#r1 .go"); await p.until("recording", RECORDING("#r1")); await p.click("#r1 .go"); await sleep(300);
    assert.equal(await p.js(RECORDING("#r1")), true, "the second tap on Record is ignored");
    await sleep(700); await p.js("const b = document.querySelector('#r1 .go'); b.click(); b.click();");
    await p.until("ready", READY("#r1")); await sleep(300);
    assert.match(await p.out(), /takes \[ok\]$/m); await p.close();
  },
  async "a blocked microphone says so; a failed take keeps no old numbers"() {
    const p = await open("blocked", {allow: false});
    await p.click("#r1 .go"); await p.until("message", SAYS("#r1", "The microphone is not allowed"));
    assert.equal(await p.js("document.querySelector('#r1 .go').disabled"), false);
    assert.match(await p.out(), /^Step 2, recording: FAILED: the microphone was not allowed$/m);
    assert.equal(await p.js("document.querySelector('#blocked').hidden"), true, "no 'open in Chrome' card inside Chrome");
    await p.shot("blocked"); await p.close();
    const q = await open("second try", {before: `${MIC} navigator.mediaDevices.getUserMedia = async (c) => {
      if (++n === 2) throw new DOMException("x", "NotReadableError"); return real(c); };`});
    await take(q, "#r1"); await q.click("#r1 .go"); await q.until("busy", SAYS("#r1", "Another app is using"));
    assert.match(await q.out(), /^step 2: no file, peak -, .* played -, takes \[ok, NotReadableError \(microphone\)\]$/m);
    await sleep(650); await take(q, "#r1");
    assert.match(await q.out(), /recorded, no answer from the tester \(after 1 failed try\)$/m); await q.close();
  },
  async "a refusal inside another app shows the way to Safari or Chrome"() {
    const p = await open("chat app", {allow: false, before: "Object.defineProperty(navigator, 'userAgent', {value: 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148'});"});
    await p.click("#r2 .go"); await p.until("message", SAYS("#r2", "The microphone is not allowed"));
    assert.equal(await p.js("document.querySelector('#blocked').hidden"), false);
    assert.equal(await p.text("#address"), URL_);
    assert.match(await p.out(), /^Opened in: another app \(likely\)$/m); await p.close();
  },
  async "an almost silent recording is reported, a dead level bar is not"() {
    const p = await open("silent", {before: `navigator.mediaDevices.getUserMedia = async () => {
      const c = new AudioContext(); await c.resume(); return c.createMediaStreamDestination().stream; };`});
    await take(p, "#r1");
    assert.match(await p.text("#r1 .say"), /^The recording is almost silent/);
    assert.match(await p.out(), /peak 0\.000/); await p.close();
    // The sound engine never starts: step 2 fails, step 3 must still record.
    const q = await open("dead engine", {before: "AudioContext.prototype.resume = () => new Promise(() => {}); Object.defineProperty(AudioContext.prototype, 'state', {get: () => 'interrupted'});"});
    await take(q, "#r2");
    assert.match(await q.text("#r2 .say"), /^Recorded/);
    assert.match(await q.out(), /^step 3: \S+s [1-9]\d*KB .* peak unknown, .* engine interrupted/m);
    await q.click("#r1 .go"); await q.until("message", SAYS("#r1", "The microphone did not start"));
    assert.match(await q.out(), /takes \[e_start \(sound engine\)\]$/m); await q.close();
  },
  async "without the new sound method the old one records; a cut take; the microphone is released"() {
    const p = await open("old", {before: `AudioWorklet.prototype.addModule = async () => { throw new DOMException("x", "AbortError"); };
      ${MIC} navigator.mediaDevices.getUserMedia = async (c) => { const s = await real(c); streams.push(s); return s; };`});
    await p.click("#r1 .go"); await p.until("recording", RECORDING("#r1")); await sleep(700);
    await p.js("Object.defineProperty(document,'hidden',{value:true,configurable:true}); document.dispatchEvent(new Event('visibilitychange'));");
    await p.until("cut", SAYS("#r1", "The recording stopped early"));
    assert.match(await p.out(), /meter old, .* takes \[cut short\]$/m);
    assert.equal(await p.js(OPEN_TRACKS), 0); await p.close();
  },
  async "starting step 3 while step 2 waits stops step 2; a question left open is told"() {
    const p = await open("both at once", {before: `${MIC} navigator.mediaDevices.getUserMedia = async (c) => {
      const first = ++n === 1; if (first) await new Promise(ok => setTimeout(ok, 1200)); const s = await real(c); streams.push(s); return s; };`});
    await p.click("#r1 .go"); await sleep(200);
    assert.match(await p.out(), /^Step 2, recording: the microphone never started$/m);
    await p.click("#r2 .go"); await p.until("recording", RECORDING("#r2")); await sleep(1500);
    assert.equal(await p.js(OPEN_TRACKS), 1, "only one microphone stays on");
    assert.match(await p.out(), /^Step 2, recording: FAILED: stopped by the next tap$/m); await p.close();
    const q = await open("open question", {before: "navigator.mediaDevices.getUserMedia = () => new Promise(() => {});"});
    await q.click("#r1 .go"); await q.until("help", SAYS("#r1", "Still waiting for the microphone"), 10000); await q.close();
  },
  async "the phone's voice: a second tap or Record is no failure; a real failure is"() {
    const VOICE = `Object.defineProperty(window, 'speechSynthesis', {value: {speaking: false, getVoices: () => [{lang: 'zh-CN'}],
      speak(u) { this.speaking = true; this.u = u; if (window.FAIL) return setTimeout(() => u.onerror({error: 'synthesis-failed'}), 50);
        this.timer = setTimeout(() => { this.speaking = false; u.onend(); }, 500); },
      cancel() { clearTimeout(this.timer); this.speaking = false; const u = this.u; setTimeout(() => u.onerror({error: 'canceled'}), 20); }}});
      window.SpeechSynthesisUtterance = class { constructor(t) { this.text = t; } };
      Object.defineProperty(SpeechSynthesisUtterance.prototype, 'voice', {writable: true, value: null});`;
    const p = await open("voice", {before: VOICE});
    await p.click("#hear"); await sleep(100); await p.click("#hear"); await sleep(150);
    assert.equal(await p.text("#hearSay"), "Speaking…");
    await p.until("spoke", SAYS("#s1", "Finished. Heard nothing?"));
    assert.match(await p.out(), /voice zh-CN, step 1 finished/);
    await p.click("#hear"); await sleep(100); await p.click("#r1 .go"); await p.until("recording", RECORDING("#r1"));
    assert.equal(await p.text("#hearSay"), "");
    await p.js("window.FAIL = true"); await p.click("#hear2");
    await p.until("failure", "document.querySelector('#hear2Say').textContent.startsWith('The phone did not speak. Press Heard nothing')");
    assert.match(await p.out(), /step 4 error synthesis-failed/); await p.close();
  },
  async "no microphone access at all shows the card; copying says it is not sent"() {
    const p = await open("no access", {before: "Object.defineProperty(navigator, 'mediaDevices', {value: undefined}); delete window.MediaRecorder; Object.defineProperty(navigator, 'share', {value: undefined}); Object.defineProperty(navigator, 'clipboard', {value: {writeText: async (x) => { window.COPIED = x; }}});", lang: "id-ID"});
    assert.equal(await p.js("document.querySelector('#blocked').hidden"), false);
    assert.equal(await p.js("document.documentElement.lang"), "id");
    await p.click("#r2 .go"); await p.until("message", SAYS("#r2", "Browser ini tidak bisa"));
    await p.click("#share"); await p.until("copied", "document.querySelector('#shareSay').textContent.startsWith('Sudah disalin, tetapi belum terkirim')");
    assert.match(await p.js("COPIED"), /^Voice test 2\n/);
    assert.deepEqual(p.problems, []); await p.close();
  },
};
// At most four browsers at a time, so the computer stays usable and timing honest.
const queue = Object.entries(checks);
let bad = 0;
async function work() {
  for (let next = queue.shift(); next; next = queue.shift()) {
    const [name, run] = next;
    try { await run(); console.log("ok  ", name); } catch (e) { bad++; console.log("FAIL", name, "\n", e.message); }
  }
}
await Promise.all([work(), work(), work(), work()]);
server.close();
const other = [...new Set(asked)].filter((a) => !/^GET \/(app\.js|manifest\.webmanifest)?$/.test(a));
assert.deepEqual(other, [], "the page asked for nothing but its own files");
console.log(bad ? `${bad} failed` : `voice test page: ${Object.keys(checks).length} checks passed`);
process.exit(bad ? 1 : 0);
