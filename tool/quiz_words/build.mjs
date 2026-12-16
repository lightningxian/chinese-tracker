// Quiz word lists (owner 2026-12-16, "Yes, download it"): the old HSK 2.0
// levels 1–6 (words new at each level) from drkameleon/complete-hsk-vocabulary
// (MIT; meanings derived from CC-CEDICT, CC BY-SA 4.0), pinned to one commit.
// Writes functions/quiz_words/hsk<n>.json as [{s, p, m}] (simplified,
// pinyin with tone marks, up to 3 English meanings).
// Run: node tool/quiz_words/build.mjs
import {writeFileSync, mkdirSync} from "node:fs";
import {createHash} from "node:crypto";

const COMMIT = "7ac65bf1a6387d35f1ade478906172a19311c7f9";
const BASE = `https://raw.githubusercontent.com/drkameleon/complete-hsk-vocabulary/${COMMIT}/wordlists/exclusive/old`;
const OUT = new URL("../../functions/quiz_words/", import.meta.url);
mkdirSync(OUT, {recursive: true});

for (let n = 1; n <= 6; n++) {
  const res = await fetch(`${BASE}/${n}.min.json`);
  if (!res.ok) throw new Error(`HSK ${n}: HTTP ${res.status}`);
  const raw = Buffer.from(await res.arrayBuffer());
  const list = JSON.parse(raw.toString("utf8"));
  if (!Array.isArray(list)) throw new Error(`HSK ${n}: not a list`);
  const seen = new Set();
  const words = [];
  for (const e of list) {
    const s = String(e?.s || "").trim();
    const form = Array.isArray(e?.f) ? e.f[0] : null;
    const p = String(form?.i?.y || "").trim();
    const m = (Array.isArray(form?.m) ? form.m : [])
        .map((x) => String(x).trim()).filter(Boolean).slice(0, 3);
    if (!s || !p || !m.length || seen.has(s)) continue;
    seen.add(s);
    words.push({s, p, m});
  }
  writeFileSync(new URL(`hsk${n}.json`, OUT), JSON.stringify(words) + "\n");
  const sha = createHash("sha256").update(raw).digest("hex").slice(0, 16);
  console.log(`HSK ${n}: ${list.length} entries -> ${words.length} words (source sha256 ${sha}…)`);
}
