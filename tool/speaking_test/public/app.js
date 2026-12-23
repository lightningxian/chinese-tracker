// Throwaway test (owner 2026-12-23): can a phone record a voice and play it back?
// The voice stays in this page's memory: there is no upload and no request of any
// kind. The result is a short text that the tester sends by hand.
(() => {
"use strict";
const MAX_MS = 10000;
const QUIET = 0.01; // peak below this = the microphone gave (almost) nothing
const T = {
  en: {title: "Voice test", other: "Bahasa Indonesia",
    intro: "This page checks if your phone can record your voice and play it back. It takes about 2 minutes.",
    private: "Your voice stays on this phone. It is not sent to anyone and is gone when you close the page.",
    blockedTitle: "This page cannot use the microphone here",
    blockedText: "Copy the link and open it in Safari (iPhone) or Chrome (Android). If it is still blocked there, you can send the result at the bottom of this page.",
    copyLink: "Copy the link", copied: "Copied, but not sent yet. Open your chat with the person who gave you this link, paste, and send.", copyFail: "Could not copy. Press and hold the text to copy it.",
    s1: "1. Hear the word", hear: "Hear the word", heardQ: "Did you hear the word?", yes: "Yes", no: "No",
    noVoice: "This phone has no Chinese voice. Press No and go on. In the next step you may say any word.", speaking: "Speaking…", spoke: "Finished. Heard nothing? Turn the volume up and press the button again.", noSpeak: "The phone did not speak. Check that silent mode is off and press the button again. Still nothing? Press No and go on.",
    s2: "2. Record your voice", recText: "Press Record, say the word 你好 (nǐ hǎo), then press Stop. It stops by itself after 10 seconds. If the phone asks about the microphone, choose Allow, or Allow while visiting the site.",
    s3: "3. Record once more", s3text: "Please do this one too. It looks the same, but the phone records in a different way.",
    start: "Record", stop: "Stop", again: "Record again", wait: "Starting the microphone…", rec: "Recording… say 你好 now.",
    ready: "Recorded. Now press Play my voice.", quietRec: "The recording is almost silent. Check that nothing covers the microphone, then record again.",
    play: "Play my voice", playing: "Playing…", played: "Finished. Now choose one answer below.", playFail: "The phone could not play the recording. Press \"Heard nothing\".",
    clearQ: "How did your voice sound? Choose one:", clear: "Clear", quiet: "Too quiet", nothing: "Heard nothing",
    s4: "4. Hear the word again", s4text: "Some phones play sound more quietly after recording. Listen again and compare.", hearAgain: "Hear the word again",
    same: "Same as before", quieter: "Quieter", silent: "Heard nothing",
    s5: "5. Send the result", phone: "Which phone do you have? For example iPhone 12 or Samsung A15. (Do not write your name.)", out: "Your result (text only, no voice)",
    share: "Send the result", copy: "Copy the result", shareFail: "The sending menu did not open. Press Copy the result.",
    more: "iPhone: if you have time, add this page to your home screen (Share, then Add to Home Screen), open it from there, do the test once more, and send that result too.",
    e_denied: "The microphone is not allowed. Close this page, open the link again, press Record, and choose Allow. Still not working? Go to step 5 and send the result anyway. That helps too.",
    e_none: "No microphone was found. Go to step 5 and send the result.", e_busy: "Another app is using the microphone. Close that app, then press Record to try once more. If it fails again, go on to the next step.",
    e_no: "This browser cannot record in this way. Go on to the next step.", e_start: "The microphone did not start. Press Record to try once more. If it fails again, go on to the next step.",
    e_empty: "Nothing was recorded. Press Record to try once more. If it fails again, go on to the next step.", e_cut: "The recording stopped early because you left the page or the microphone was interrupted. Press Record again.",
    before: "Before you start: turn the volume up, switch off silent mode, and take off your earphones. Then keep the volume the same until the end.",
    noVoice4: "This phone has no Chinese voice. Press Heard nothing and go on to step 5.",
    noSpeak4: "The phone did not speak. Press Heard nothing and go on to step 5.",
    waitLong: "Still waiting for the microphone. If the phone asks a question, choose Allow. No question? Go to step 5 and send the result.",
    s4q: "Compared with step 1, how loud was it?",
    s5text: "Press Send the result and send it to the person who gave you this link.",
    missing: "Not answered yet: step",
    missingEnd: "You can still send the result.",
    linkCopied: "Copied. Now open Safari or Chrome and paste it in the address bar."},
  id: {title: "Tes suara", other: "English",
    intro: "Halaman ini mengecek apakah HP Anda bisa merekam suara dan memutarnya kembali. Perlu waktu sekitar 2 menit.",
    private: "Suara Anda tetap di HP ini. Suara tidak dikirim ke siapa pun dan hilang saat halaman ditutup.",
    blockedTitle: "Halaman ini tidak bisa memakai mikrofon di sini",
    blockedText: "Salin tautan ini lalu buka di Safari (iPhone) atau Chrome (Android). Kalau tetap tidak bisa, kirim saja hasil di bagian bawah halaman ini.",
    copyLink: "Salin tautan", copied: "Sudah disalin, tetapi belum terkirim. Buka chat dengan orang yang memberi Anda tautan ini, tempel, lalu kirim.", copyFail: "Tidak bisa menyalin. Tekan lama teksnya untuk menyalin.",
    s1: "1. Dengarkan kata ini", hear: "Dengarkan kata ini", heardQ: "Apakah Anda mendengar kata itu?", yes: "Ya", no: "Tidak",
    noVoice: "HP ini tidak punya suara bahasa Mandarin. Tekan Tidak, lalu lanjut. Di langkah berikutnya Anda boleh mengucapkan kata apa saja.", speaking: "Sedang diucapkan…", spoke: "Selesai. Tidak terdengar? Besarkan volume, lalu tekan tombolnya sekali lagi.", noSpeak: "HP tidak mengeluarkan suara. Pastikan mode senyap mati, lalu tekan tombolnya sekali lagi. Tetap tidak ada? Tekan Tidak, lalu lanjut.",
    s2: "2. Rekam suara Anda", recText: "Tekan Rekam, ucapkan 你好 (nǐ hǎo), lalu tekan Berhenti. Rekaman berhenti sendiri setelah 10 detik. Kalau HP bertanya tentang mikrofon, pilih Izinkan atau Izinkan saat mengunjungi situs.",
    s3: "3. Rekam sekali lagi", s3text: "Langkah ini juga perlu dilakukan. Kelihatannya sama, tetapi HP merekam dengan cara yang berbeda.",
    start: "Rekam", stop: "Berhenti", again: "Rekam ulang", wait: "Menyalakan mikrofon…", rec: "Sedang merekam… ucapkan 你好 sekarang.",
    ready: "Sudah direkam. Sekarang tekan Putar suara saya.", quietRec: "Rekaman hampir tidak bersuara. Pastikan mikrofon tidak tertutup, lalu rekam ulang.",
    play: "Putar suara saya", playing: "Sedang diputar…", played: "Selesai. Sekarang pilih satu jawaban di bawah.", playFail: "HP tidak bisa memutar rekaman. Tekan \"Tidak terdengar\".",
    clearQ: "Bagaimana suara Anda terdengar? Pilih satu:", clear: "Jelas", quiet: "Terlalu pelan", nothing: "Tidak terdengar",
    s4: "4. Dengarkan kata itu lagi", s4text: "Di beberapa HP, suara menjadi lebih pelan setelah merekam. Dengarkan lagi dan bandingkan.", hearAgain: "Dengarkan sekali lagi",
    same: "Sama seperti tadi", quieter: "Lebih pelan", silent: "Tidak terdengar",
    s5: "5. Kirim hasilnya", phone: "Apa merek dan tipe HP Anda? Misalnya iPhone 12 atau Samsung A15. (Jangan tulis nama Anda.)", out: "Hasil Anda (hanya teks, tanpa suara)",
    share: "Kirim hasil", copy: "Salin hasil", shareFail: "Menu kirim tidak bisa dibuka. Tekan Salin hasil.",
    more: "iPhone: kalau sempat, tambahkan halaman ini ke layar utama (Bagikan, lalu Tambah ke Layar Utama), buka dari sana, lakukan tes sekali lagi, lalu kirim juga hasilnya.",
    e_denied: "Mikrofon belum diizinkan. Tutup halaman ini, buka lagi tautannya, tekan Rekam, lalu pilih Izinkan. Masih tidak bisa? Lanjut ke langkah 5 dan kirim saja hasilnya. Itu juga membantu.",
    e_none: "Mikrofon tidak ditemukan. Lanjut ke langkah 5 dan kirim hasilnya.", e_busy: "Mikrofon sedang dipakai aplikasi lain. Tutup aplikasi itu, lalu tekan Rekam sekali lagi. Kalau tetap gagal, lanjut ke langkah berikutnya.",
    e_no: "Browser ini tidak bisa merekam dengan cara ini. Lanjut ke langkah berikutnya.", e_start: "Mikrofon tidak menyala. Tekan Rekam untuk mencoba sekali lagi. Kalau tetap gagal, lanjut ke langkah berikutnya.",
    e_empty: "Tidak ada suara yang terekam. Tekan Rekam untuk mencoba sekali lagi. Kalau tetap gagal, lanjut ke langkah berikutnya.", e_cut: "Rekaman berhenti karena Anda keluar dari halaman ini atau mikrofonnya terputus. Tekan Rekam ulang.",
    before: "Sebelum mulai: besarkan volume, matikan mode senyap, dan lepas earphone. Setelah itu, jangan ubah volume sampai selesai.",
    noVoice4: "HP ini tidak punya suara bahasa Mandarin. Tekan Tidak terdengar, lalu lanjut ke langkah 5.",
    noSpeak4: "HP tidak mengeluarkan suara. Tekan Tidak terdengar, lalu lanjut ke langkah 5.",
    waitLong: "Masih menunggu mikrofon. Kalau HP bertanya, pilih Izinkan. Tidak ada pertanyaan? Lanjut ke langkah 5 dan kirim hasilnya.",
    s4q: "Dibandingkan langkah 1, seberapa keras suaranya?",
    s5text: "Tekan Kirim hasil, lalu kirimkan ke orang yang memberi Anda tautan ini.",
    missing: "Belum dijawab: langkah",
    missingEnd: "Hasil tetap bisa dikirim.",
    linkCopied: "Sudah disalin. Sekarang buka Safari atau Chrome, lalu tempel di kolom alamat."},
};
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
let lang = /^(id|in|ms)\b/i.test(navigator.language || "") ? "id" : "en";
const t = (k) => T[lang][k];
const result = {voice: "?", wav: {takes: []}, own: {takes: []}};

// ---- texts -----------------------------------------------------------------
const says = new Map(); // element -> [key, kind], so a language switch repaints it
function say(el, key, kind = "") {
  says.set(el, [key, kind]);
  el.textContent = key ? t(key) : "";
  el.className = el.className.replace(/ ?(bad|good)/g, "") + (kind ? ` ${kind}` : "");
}
function paint() {
  document.documentElement.lang = lang;
  document.title = t("title");
  for (const el of $$("[data-t]")) el.textContent = t(el.dataset.t);
  $("#lang").textContent = t("other");
  $("#lang").lang = lang === "en" ? "id" : "en";
  for (const [el, [key, kind]] of says) say(el, key, kind);
  recorders.forEach((r) => r.label());
  missing();
}

// ---- the phone's own Chinese voice -----------------------------------------
const zhVoice = () => (window.speechSynthesis ? speechSynthesis.getVoices() : [])
    .find((v) => /^(zh|cmn)([-_]|$)/i.test(v.lang) && !/HK|yue|TW/i.test(v.lang));
// Stops the phone's voice. The page stopped it, so that is no failure.
function quietVoice() {
  if (speak.now) { const {el, timer} = speak.now; clearTimeout(timer); speak.now = null; say(el, ""); }
  // Only when something sounds: some phones drop a word spoken right after cancel().
  if (window.speechSynthesis && (speechSynthesis.speaking || speechSynthesis.pending)) speechSynthesis.cancel();
}
function speak(el, step) {
  const end = step === "again" ? "4" : "";
  stopAll();
  const voices = window.speechSynthesis ? speechSynthesis.getVoices() : [];
  const voice = zhVoice();
  result.voice = voice ? voice.lang : voices.length ? "no Chinese voice" : "no list of voices";
  if (!window.speechSynthesis || !window.SpeechSynthesisUtterance || (voices.length && !voice)) {
    result[`${step}Speech`] = "no voice"; say(el, `noVoice${end}`, "bad"); return show();
  }
  const u = new SpeechSynthesisUtterance("你好");
  u.lang = "zh-CN"; u.rate = 0.8;
  if (voice) u.voice = voice;
  const now = speak.now = {el, u}; // holding it also keeps Safari from dropping it
  const finish = (what, key, kind) => {
    if (speak.now !== now) return; // stopped by the page, or a newer word is on
    clearTimeout(now.timer); speak.now = null;
    result[`${step}Speech`] = what; say(el, key, kind); show();
  };
  now.timer = setTimeout(() => finish("no sound event in 6 s", `noSpeak${end}`, "bad"), 6000);
  u.onend = () => finish("finished", "spoke");
  u.onerror = (e) => finish(`error ${e.error || "?"}`, `noSpeak${end}`, "bad");
  say(el, "speaking");
  speechSynthesis.speak(u);
}

// ---- recording --------------------------------------------------------------
class Stop extends Error { constructor(key) { super(key); this.key = key; } }
const micError = (e, stage) => e instanceof Stop ? e.key : stage !== "microphone" ? "e_start" : {NotAllowedError: "e_denied", SecurityError: "e_denied",
  NotFoundError: "e_none", NotReadableError: "e_busy", AbortError: "e_busy"}[e && e.name] || "e_start";
const within = (p, ms) => Promise.race([p, new Promise((_, no) => setTimeout(() => no(new Stop("e_start")), ms))]);

const TAP = `registerProcessor("tap", class extends AudioWorkletProcessor {
  process(i) { if (i[0] && i[0][0]) this.port.postMessage(i[0][0].slice(0)); return true; } });`;

function wavBlob(chunks, rate) {
  const n = chunks.reduce((a, c) => a + c.length, 0);
  const v = new DataView(new ArrayBuffer(44 + n * 2));
  const w = (o, s) => [...s].forEach((c, i) => v.setUint8(o + i, c.charCodeAt(0)));
  w(0, "RIFF"); v.setUint32(4, 36 + n * 2, true); w(8, "WAVEfmt "); v.setUint32(16, 16, true);
  v.setUint16(20, 1, true); v.setUint16(22, 1, true); v.setUint32(24, rate, true);
  v.setUint32(28, rate * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true);
  w(36, "data"); v.setUint32(40, n * 2, true);
  let o = 44;
  for (const c of chunks) for (const x of c) { v.setInt16(o, Math.max(-1, Math.min(1, x)) * 32767, true); o += 2; }
  return new Blob([v.buffer], {type: "audio/wav"});
}

const recorders = [];
function stopAll() { quietVoice(); for (const r of recorders) { r.stop(); r.hush(); } }

function recorder(box) {
  box.append($("#recT").content.cloneNode(true));
  const kind = box.dataset.kind, go = $(".go", box), bar = $(".meter i", box), info = $(".say", box), play = $(".play", box);
  const out = result[kind];
  let state = "idle"; // idle | starting | on | ending
  let since = -1e9; // when the state last changed: a double tap must not undo the first tap
  let cur = null, url = null, audio = null;

  const label = () => { go.textContent = t(state === "on" || state === "ending" ? "stop" : url ? "again" : "start"); };
  const setState = (s) => { state = s; since = performance.now(); go.disabled = s === "starting" || s === "ending"; label(); };
  const hush = () => {
    if (!audio) return;
    audio.onended = audio.onerror = null; audio.pause(); audio = null;
    say(info, "played");
  };
  const failed = (me, e) => {
    out.error = e instanceof Stop ? e.key : (e && e.name) || "error";
    out.stage = me.stage;
    out.takes.push(`${out.error} (${me.stage})`);
  };

  async function start() {
    stopAll();
    if (url) { URL.revokeObjectURL(url); url = null; }
    play.disabled = true;
    // A new take starts clean: nothing of the last one may stay in the result.
    for (const k of Object.keys(out)) if (k !== "takes") delete out[k];
    out.waiting = true;
    $$(".ans button", box).forEach((b) => b.setAttribute("aria-pressed", "false"));
    setState("starting"); say(info, "wait"); show();
    const me = cur = {chunks: [], parts: [], peak: 0, stage: "microphone", off: []};
    const slow = setTimeout(() => { if (cur === me && state === "starting") say(info, "waitLong"); }, 8000);
    const alive = () => { if (me.cancelled) throw new Stop("cancelled"); };
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia ||
        !(kind === "own" ? window.MediaRecorder : Ctx)) throw new Stop("e_no");
      // Inside the tap: Safari only starts sound that a tap asked for.
      let resumed = Promise.resolve();
      try { me.ctx = new Ctx(); resumed = me.ctx.resume(); resumed.catch(() => {}); } catch (e) { if (kind === "wav") throw e; }
      const asked = performance.now();
      // Step 2 asks for the raw microphone (what the app's recorder would do),
      // step 3 for the browser's own settings; the result prints what we got.
      me.stream = await navigator.mediaDevices.getUserMedia({audio: kind === "own" ? true :
        {channelCount: 1, echoCancellation: false, noiseSuppression: false, autoGainControl: false}});
      out.micMs = Math.round(performance.now() - asked);
      alive();
      const track = me.stream.getAudioTracks()[0];
      const got = track.getSettings ? track.getSettings() : {};
      out.set = ["echoCancellation", "noiseSuppression", "autoGainControl"].map((k) => got[k] === undefined ? "?" : +!!got[k]).join("/");
      const on = (type, f) => { track.addEventListener(type, f); me.off.push(() => track.removeEventListener(type, f)); };
      on("ended", () => { me.cut = true; stop(); });
      on("mute", () => { out.muted = "yes"; });
      if (kind === "own") {
        me.stage = "recorder";
        const type = ["audio/mp4", "audio/webm;codecs=opus", "audio/webm", "audio/ogg"]
            .find((x) => MediaRecorder.isTypeSupported && MediaRecorder.isTypeSupported(x));
        me.rec = new MediaRecorder(me.stream, type ? {mimeType: type} : undefined);
        me.rec.ondataavailable = (e) => { if (e.data && e.data.size) me.parts.push(e.data); };
        me.saved = new Promise((ok) => { me.rec.onstop = me.rec.onerror = ok; });
        me.rec.start();
        // The level bar is only an extra here: if it fails, the recording goes on.
        meter(me, resumed).catch((e) => { out.meter = `failed ${(e && (e.key || e.name)) || ""}`; });
      } else {
        me.stage = "sound engine";
        await meter(me, resumed);
        alive();
      }
      me.stage = "recording";
      me.t0 = performance.now();
      delete out.waiting;
      setState("on"); say(info, "rec");
      me.timer = setTimeout(stop, MAX_MS);
      if (document.hidden) { me.cut = true; stop(); }
    } catch (e) {
      delete out.waiting;
      failed(me, e);
      close(me); cur = null; setState("idle");
      const key = micError(e, me.stage);
      if (key === "cancelled") say(info, ""); else say(info, key, "bad");
      if (key === "e_denied" && inApp()) $("#blocked").hidden = false;
      show();
    } finally { clearTimeout(slow); }
  }

  // The level bar for both ways, and the samples of the first way.
  async function meter(me, resumed) {
    if (!me.ctx) throw new Stop("none");
    await within(resumed, 4000);
    if (me.ctx.state !== "running") await within(me.ctx.resume(), 4000);
    if (me.done) return;
    out.rate = me.ctx.sampleRate;
    const src = me.ctx.createMediaStreamSource(me.stream);
    const mute = me.ctx.createGain(); mute.gain.value = 0;
    const take = (c) => {
      if (me.done) return;
      let p = 0; for (const x of c) p = Math.max(p, Math.abs(x));
      me.peak = Math.max(me.peak, p);
      if (me.t0) { me.got = true; if (kind === "wav") me.chunks.push(c); }
      bar.style.width = `${Math.min(100, Math.round(Math.sqrt(p) * 100))}%`;
    };
    let node;
    try {
      const code = URL.createObjectURL(new Blob([TAP], {type: "text/javascript"}));
      try { await within(me.ctx.audioWorklet.addModule(code), 4000); } finally { URL.revokeObjectURL(code); }
      node = new AudioWorkletNode(me.ctx, "tap"); node.port.onmessage = (e) => take(e.data);
      out.meter = "new";
    } catch {
      node = me.ctx.createScriptProcessor(2048, 1, 1);
      node.onaudioprocess = (e) => take(e.inputBuffer.getChannelData(0).slice(0));
      out.meter = "old";
    }
    if (me.done) return;
    src.connect(node); node.connect(mute); mute.connect(me.ctx.destination);
    me.nodes = [src, node, mute];
  }

  function close(me) {
    me.done = true; clearTimeout(me.timer); me.off.forEach((f) => f());
    if (me.stream) me.stream.getTracks().forEach((x) => x.stop());
    if (me.nodes) me.nodes.forEach((n) => n.disconnect());
    if (me.ctx && me.ctx.state !== "closed") me.ctx.close().catch(() => {});
    bar.style.width = "0";
  }

  async function stop() {
    const me = cur;
    if (state === "starting" && me) me.cancelled = true; // start() ends itself at its next step
    if (state !== "on" || !me) return;
    setState("ending");
    const secs = (performance.now() - me.t0) / 1000;
    if (me.ctx) out.engine = me.ctx.state;
    try {
      let blob;
      me.stage = "saving";
      if (kind === "own") {
        if (me.rec.state !== "inactive") me.rec.stop();
        await within(me.saved, 4000);
        blob = new Blob(me.parts, {type: me.rec.mimeType || (me.parts[0] && me.parts[0].type) || ""});
        if (!blob.size) throw new Stop("e_empty");
      } else {
        if (!me.chunks.length) throw new Stop("e_empty");
        blob = wavBlob(me.chunks, me.ctx.sampleRate);
      }
      Object.assign(out, {secs: secs.toFixed(1), kb: Math.round(blob.size / 1024), type: blob.type,
        peak: me.got ? me.peak.toFixed(3) : "unknown"});
      if (me.cut) out.error = "cut short";
      out.takes.push(me.cut ? "cut short" : "ok");
      url = URL.createObjectURL(blob);
      play.disabled = false;
      if (me.cut) say(info, "e_cut", "bad");
      else if (me.got && me.peak < QUIET) say(info, "quietRec", "bad");
      else say(info, "ready", "good");
    } catch (e) {
      failed(me, e); say(info, "e_empty", "bad");
    }
    close(me); cur = null; setState("idle"); show();
  }

  go.onclick = () => {
    if (performance.now() - since < 600) return;
    if (state === "on") stop(); else if (state === "idle") start();
  };
  play.onclick = async () => {
    if (!url) return;
    stopAll();
    const a = audio = new Audio(url);
    const fail = (why) => { if (audio === a) { audio = null; out.played = `no, ${why}`; say(info, "playFail", "bad"); show(); } };
    a.onended = () => { if (audio === a) { audio = null; out.played = "to the end"; say(info, "played"); show(); } };
    a.onerror = () => fail(a.error ? `code ${a.error.code}` : "error");
    out.played = "started"; say(info, "playing"); show();
    try { await a.play(); } catch (e) { if (e.name !== "AbortError") fail(e.name); }
  };
  const ask = $("[data-t=clearQ]", box), row = $(".ans", box);
  ask.id = `${box.id}q`; row.setAttribute("aria-labelledby", ask.id);
  for (const b of $$("button", row)) {
    b.setAttribute("aria-pressed", "false");
    b.onclick = () => { press(b); out.heard = b.dataset.v; show(); };
  }
  document.addEventListener("visibilitychange", () => { if (document.hidden && state === "on") { cur.cut = true; stop(); } });
  return {label, stop, hush};
}

// ---- the result -------------------------------------------------------------
function press(b) { for (const x of $$("button", b.parentElement)) x.setAttribute("aria-pressed", String(x === b)); }
function inApp() {
  const ua = navigator.userAgent;
  const named = /Instagram/i.test(ua) ? "Instagram" : /FBAN|FBAV/i.test(ua) ? "Facebook" : /WhatsApp/i.test(ua) ? "WhatsApp" :
    /\bLine\//i.test(ua) ? "LINE" : /; wv\)/.test(ua) ? "another app" : "";
  // Safari names its Version; the other iPhone browsers name themselves.
  const odd = /iPhone|iPad|iPod/.test(ua) && !/Version\/|CriOS|FxiOS|EdgiOS|OPT\/|OPiOS|DuckDuckGo|GSA\//.test(ua);
  return onHome() ? "" : named || (odd ? "another app (likely)" : "");
}
const onHome = () => navigator.standalone === true || matchMedia("(display-mode: standalone)").matches;
const WHY = {NotAllowedError: "the microphone was not allowed", SecurityError: "the microphone was not allowed", NotFoundError: "no microphone",
  NotReadableError: "the microphone was busy", e_no: "this browser cannot do it", e_start: "it did not start", e_empty: "nothing was recorded", cancelled: "stopped by the next tap"};
function verdict(r) {
  if (r.waiting) return "the microphone never started";
  if (!r.takes.length) return "not tried";
  const bad = r.takes.slice(0, -1).filter((x) => x !== "ok").length;
  const more = bad ? ` (after ${bad} failed ${bad > 1 ? "tries" : "try"})` : "";
  if (!r.secs) return `FAILED: ${WHY[r.error] || r.error}${more}`;
  if (/^no/.test(r.played || "")) return `recorded, but it did not play${more}`;
  return ({clear: "works, sounds clear", quiet: "records, but too quiet", nothing: "records, but nothing was heard"}[r.heard] ||
    "recorded, no answer from the tester") + more;
}
const details = (name, r) => `${name}: ` + [r.secs ? `${r.secs}s ${r.kb}KB ${r.type || "no type"}` : "no file", `peak ${r.peak || "-"}`,
  `${r.rate || "-"}Hz`, `meter ${r.meter || "-"}`, `engine ${r.engine || "-"}`, `mic ${r.micMs === undefined ? "-" : `${r.micMs}ms`}`,
  `echo/noise/gain ${r.set || "-"}`, r.muted ? "muted by the phone" : "", `played ${r.played || "-"}`,
  `takes [${r.takes.join(", ")}]`].filter(Boolean).join(", ");
function missing() {
  const open = [["1", result.word], ["2", result.wav.heard], ["3", result.own.heard], ["4", result.again]].filter(([, a]) => !a).map(([n]) => n);
  $("#missing").textContent = open.length ? `${t("missing")} ${open.join(", ")}. ${t("missingEnd")}` : "";
}
function show() {
  $("#out").value = ["Voice test 2", `Phone: ${$("#phone").value.trim() || "-"}`,
    `Opened in: ${onHome() ? "home screen" : inApp() || "browser"}`,
    `Step 1, heard the word: ${result.word || "no answer"}`, `Step 2, recording: ${verdict(result.wav)}`,
    `Step 3, recording: ${verdict(result.own)}`, `Step 4, the word after recording: ${result.again || "no answer"}`,
    "--- details for the developer ---", `voice ${result.voice}, step 1 ${result.wordSpeech || "-"}, step 4 ${result.againSpeech || "-"}`,
    details("step 2", result.wav), details("step 3", result.own), navigator.userAgent].join("\n");
  missing();
}
async function copy(text, el, key) {
  try { await navigator.clipboard.writeText(text); say(el, key, "good"); }
  catch { say(el, "copyFail", "bad"); }
}

$$(".rec").forEach((box) => recorders.push(recorder(box)));
for (const row of $$("[data-ask]")) for (const b of $$("button", row)) {
  b.setAttribute("aria-pressed", "false");
  b.onclick = () => { press(b); result[row.dataset.ask] = b.dataset.v; show(); };
}
$("#hear").onclick = () => speak($("#hearSay"), "word");
$("#hear2").onclick = () => speak($("#hear2Say"), "again");
$("#phone").oninput = show;
$("#lang").onclick = () => { lang = lang === "en" ? "id" : "en"; paint(); };
$("#copyLink").onclick = () => copy(location.href, $("#copyLinkSay"), "linkCopied");
$("#copy").onclick = () => { $("#out").select(); copy($("#out").value, $("#shareSay"), "copied"); };
$("#share").onclick = async () => {
  if (!navigator.share) return copy($("#out").value, $("#shareSay"), "copied");
  try { await navigator.share({text: $("#out").value}); } catch (e) { if (e.name !== "AbortError") say($("#shareSay"), "shareFail", "bad"); }
};
if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) $("#blocked").hidden = false;
if (window.speechSynthesis) speechSynthesis.getVoices(); // some browsers load the list on first ask
window.addEventListener("pagehide", () => stopAll());
$("#address").textContent = location.href;
for (const x of $$("section")) { const h = $("h2", x); h.id = `${x.id}h`; x.setAttribute("aria-labelledby", h.id); }
paint(); show();
})();
