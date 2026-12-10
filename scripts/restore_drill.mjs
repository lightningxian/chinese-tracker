#!/usr/bin/env node
// Restore drill (2026-12-10): proves a database backup can really be read
// back. It loads a Firestore export folder into a local, offline emulator
// (project "demo-restore-drill": the demo- prefix keeps it away from every
// real project), counts the documents in every collection and checks that
// the collections the centre cannot lose are there.
//
// The export may be a nightly export (gs://chinese-tracker-backups, the NAS
// copy under /data/firestore/<day>/) or an emulator export
// (`firebase emulators:export`): both use the same file format.
//
// Usage:
//   node scripts/restore_drill.mjs <export folder> [--expect counts.json] [--save counts.json]
//   node scripts/restore_drill.mjs --count-only --host 127.0.0.1:8080 --project chinese-tracker [--save counts.json]
//
// Nothing is written anywhere except a temp folder, which is removed at the
// end. Real exports hold personal data: run it on the owner's machine only
// and never commit an export or its counts file.
import { spawn, execSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const MUST_HAVE = ["users", "student_class_terms", "invoices", "attendance", "class_sessions"];
const DRILL_PROJECT = "demo-restore-drill";

const args = process.argv.slice(2);
const opt = (name) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};
const has = (name) => args.includes(name);

async function api(host, project, pathPart, body) {
  const url = `http://${host}/v1/projects/${project}/databases/(default)/documents${pathPart}`;
  const res = await fetch(url, {
    method: body ? "POST" : "GET",
    headers: { Authorization: "Bearer owner", "Content-Type": "application/json" },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) throw new Error(`${res.status} ${url}: ${(await res.text()).slice(0, 200)}`);
  return res.json();
}

/** Every top-level collection and its document count. */
export async function countCollections(host, project) {
  const ids = [];
  let pageToken;
  do {
    const r = await api(host, project, ":listCollectionIds", { pageSize: 300, pageToken });
    ids.push(...(r.collectionIds || []));
    pageToken = r.nextPageToken;
  } while (pageToken);
  const counts = {};
  for (const id of ids.sort()) {
    const r = await api(host, project, ":runAggregationQuery", {
      structuredAggregationQuery: {
        structuredQuery: { from: [{ collectionId: id }] },
        aggregations: [{ alias: "n", count: {} }],
      },
    });
    const v = r[0]?.result?.aggregateFields?.n?.integerValue;
    counts[id] = Number(v || 0);
  }
  return counts;
}

function findMetadata(dir) {
  const stack = [dir];
  while (stack.length) {
    const d = stack.pop();
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      const p = path.join(d, e.name);
      if (e.isFile() && e.name.endsWith(".overall_export_metadata")) return p;
      if (e.isDirectory()) stack.push(p);
    }
  }
  return null;
}

function killTree(child) {
  if (!child || child.exitCode !== null) return;
  if (process.platform === "win32") {
    try { execSync(`taskkill /pid ${child.pid} /T /F`, { stdio: "ignore" }); } catch { /* gone */ }
  } else {
    try { process.kill(-child.pid, "SIGTERM"); } catch { child.kill("SIGTERM"); }
  }
}

function report(counts, expect) {
  const names = [...new Set([...Object.keys(counts), ...Object.keys(expect || {})])].sort();
  let problems = 0;
  console.log("\ncollection".padEnd(32) + "restored" + (expect ? "   expected" : ""));
  for (const n of names) {
    const got = counts[n] ?? 0;
    const want = expect ? (expect[n] ?? 0) : undefined;
    const bad = expect && got !== want;
    if (bad) problems++;
    console.log(`${bad ? "x" : " "} ${n.padEnd(30)}${String(got).padStart(8)}${expect ? String(want).padStart(11) : ""}`);
  }
  const missing = MUST_HAVE.filter((n) => !(counts[n] > 0));
  if (missing.length) {
    problems += missing.length;
    console.log(`\nMissing or empty: ${missing.join(", ")}`);
  }
  const total = Object.values(counts).reduce((a, b) => a + b, 0);
  console.log(`\n${Object.keys(counts).length} collections, ${total} documents.`);
  return problems;
}

async function main() {
  const save = opt("--save");
  const expectFile = opt("--expect");
  const expect = expectFile ? JSON.parse(fs.readFileSync(expectFile, "utf8")) : null;

  if (has("--count-only")) {
    const counts = await countCollections(opt("--host") || "127.0.0.1:8080", opt("--project") || DRILL_PROJECT);
    if (save) fs.writeFileSync(save, JSON.stringify(counts, null, 2));
    report(counts, expect);
    return;
  }

  const exportDir = args.find((a) => !a.startsWith("--") && a !== save && a !== expectFile);
  if (!exportDir || !fs.existsSync(exportDir)) {
    console.error("Give the export folder: node scripts/restore_drill.mjs <export folder>");
    process.exit(2);
  }
  const meta = findMetadata(path.resolve(exportDir));
  if (!meta) {
    console.error(`No *.overall_export_metadata file under ${exportDir}: not a Firestore export.`);
    process.exit(2);
  }

  const port = Number(opt("--port") || 8095);
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "restore-drill-"));
  const importDir = path.join(tmp, "import");
  const exportRoot = path.dirname(meta);
  fs.cpSync(exportRoot, path.join(importDir, "firestore_export"), { recursive: true });
  fs.writeFileSync(path.join(importDir, "firebase-export-metadata.json"), JSON.stringify({
    version: "13.0.0",
    firestore: {
      version: "1.19.0",
      path: "firestore_export",
      metadata_file: `firestore_export/${path.basename(meta)}`,
    },
  }));
  fs.writeFileSync(path.join(tmp, "firebase.json"), JSON.stringify({
    emulators: { firestore: { port }, ui: { enabled: false }, singleProjectMode: true },
  }));

  console.log(`Loading ${exportRoot} into an offline emulator (port ${port})…`);
  const started = Date.now();
  const child = spawn("firebase", ["emulators:start", "--only", "firestore", "--project", DRILL_PROJECT,
    "--config", path.join(tmp, "firebase.json"), "--import", importDir],
  { cwd: tmp, shell: true, detached: process.platform !== "win32" });
  let log = "";
  const ready = new Promise((resolve, reject) => {
    const onData = (b) => {
      log += b.toString();
      if (log.includes("All emulators ready")) resolve();
      if (/Error:|error: /i.test(log) && !log.includes("All emulators ready")) reject(new Error(log.slice(-800)));
    };
    child.stdout.on("data", onData);
    child.stderr.on("data", onData);
    child.on("exit", (code) => reject(new Error(`emulator stopped (${code}):\n${log.slice(-800)}`)));
    setTimeout(() => reject(new Error("emulator did not start in 3 minutes")), 180000);
  });

  let problems = 0;
  try {
    await ready;
    const loadedIn = ((Date.now() - started) / 1000).toFixed(1);
    const counts = await countCollections(`127.0.0.1:${port}`, DRILL_PROJECT);
    if (save) fs.writeFileSync(save, JSON.stringify(counts, null, 2));
    problems = report(counts, expect);
    console.log(`Loaded and counted in ${((Date.now() - started) / 1000).toFixed(1)} s (emulator ready after ${loadedIn} s).`);
  } finally {
    killTree(child);
    fs.rmSync(tmp, { recursive: true, force: true });
  }
  if (problems) {
    console.log(`\nRESTORE DRILL FAILED: ${problems} problem(s).`);
    process.exit(1);
  }
  console.log("\nRESTORE DRILL PASSED: the backup loads and the key collections are there.");
}

main().catch((e) => {
  console.error(e.message || e);
  process.exit(1);
});
