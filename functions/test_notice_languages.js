"use strict";
// Run with: node functions/test_notice_languages.js
// 2026-12-25: every notice the functions write has its English text (title,
// body) and its Indonesian one (titleId, bodyId). This reads the source: an
// object with the words of a notice and no Indonesian ones fails here.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

/** The code with strings, templates, comments and regular expressions blanked. */
function codeOnly(src) {
  let out = "";
  let i = 0;
  const skipQuoted = (quote) => {
    i += 1;
    while (i < src.length && src[i] !== quote) {
      if (src[i] === "\\") i += 1;
      else if (quote === "`" && src[i] === "$" && src[i + 1] === "{") skipHole();
      i += 1;
    }
    i += 1;
  };
  // Inside `${ }`: ends on its closing brace.
  const skipHole = () => {
    let depth = 0;
    for (i += 1; i < src.length; i += 1) {
      while ("'\"`".includes(src[i])) skipQuoted(src[i]);
      if (src[i] === "{") depth += 1;
      if (src[i] === "}" && --depth === 0) return;
    }
  };
  while (i < src.length) {
    const two = src.slice(i, i + 2);
    if (two === "//") {
      while (i < src.length && src[i] !== "\n") i += 1;
    } else if (two === "/*") {
      const end = src.indexOf("*/", i + 2) + 2;
      out += src.slice(i, end).replace(/[^\n]/g, "");
      i = end;
    } else if ("'\"`".includes(src[i])) {
      const from = i;
      skipQuoted(src[i]);
      out += `""${src.slice(from, i).replace(/[^\n]/g, "")}`;
    } else if (src[i] === "/" && /(^|[(,=:[!&|?{};]|return)\s*$/.test(out.slice(-20))) {
      let inClass = false;
      for (i += 1; src[i] !== "/" || inClass; i += 1) {
        if (src[i] === "\\") i += 1;
        else if (src[i] === "[") inClass = true;
        else if (src[i] === "]") inClass = false;
      }
      i += 1;
      out += "\"\"";
    } else {
      out += src[i];
      i += 1;
    }
  }
  return out;
}

/** Every `{ }` of [code]: its own keys, whether it spreads another one, the
 * word before it and its line. */
function objectsOf(code) {
  const done = [];
  const stack = [];
  let line = 1;
  for (let i = 0; i < code.length; i += 1) {
    const c = code[i];
    if (c === "\n") line += 1;
    const top = stack[stack.length - 1];
    if ("{([".includes(c)) {
      stack.push({open: c, keys: new Set(), spread: false, line, start: true,
        before: (code.slice(Math.max(0, i - 40), i).match(/(\w+):?\s*$/) || [])[1] || ""});
    } else if ("})]".includes(c)) {
      const o = stack.pop();
      if (o && o.open === "{") done.push(o);
      if (stack.length) stack[stack.length - 1].start = false;
    } else if (c === "," && top) {
      top.start = true;
    } else if (top && top.start && /\S/.test(c)) {
      top.start = false;
      if (top.open !== "{") continue;
      const rest = code.slice(i, i + 80);
      if (rest.startsWith("...")) top.spread = true;
      const key = rest.match(/^(\w+)\s*[:,}]/);
      if (key) top.keys.add(key[1]);
    }
  }
  return done;
}

/** What is wrong with the notices of one source file. */
function check(src, file) {
  const problems = [];
  let notices = 0;
  for (const o of objectsOf(codeOnly(src))) {
    const has = (k) => o.keys.has(k);
    const say = (what) => problems.push(`${file}:${o.line}: ${what}`);
    // The words of a push message (onNotificationCreated) stay English.
    if (o.before === "notification") continue;
    const words = has("title") || has("body");
    const notice = has("forRole") || (has("title") && has("body")) ||
      (words && has("read") && has("kind"));
    if (!notice) continue;
    notices += 1;
    if (has("title") && !has("titleId")) say("title without titleId");
    if (has("body") && !has("bodyId")) say("body without bodyId");
    // Without `read` it is only the address of a notice (progress.noticeTargets).
    if (!words && !o.spread && has("read")) say("a notice without words");
  }
  return {problems, notices};
}

// The check itself: what it must catch and what it must leave alone.
const bad = (src) => check(src, "x").problems.length;
assert.equal(bad("add({kind: \"a\", title: \"x\", body: `y ${z ? `{` : \"}\"}`, forRole: \"admin\"})"), 2);
assert.equal(bad("add({title, titleId, body: b, forRole})"), 1);
assert.equal(bad("const base = {kind: \"a\", title: \"x\", read: false};"), 1);
assert.equal(bad("add({forRole: \"admin\", read: false, userId: \"\"})"), 1);
assert.equal(bad("return {title: \"x\", body: \"y\"};"), 2);
assert.equal(bad("add({...base, forRole: \"admin\", read: false})"), 0);
assert.equal(bad("add({title, titleId, body, bodyId, forRole})"), 0);
assert.equal(bad("fetch(u, {method: \"POST\", body: JSON.stringify({title: 1})})"), 0);
assert.equal(bad("// {title: 1, body: 2}\nconst r = /[{\"]/; const q = {title: 1, kind: 2};"), 0);

const files = [__dirname, path.join(__dirname, "handlers")].flatMap((dir) =>
  fs.readdirSync(dir).filter((f) => f.endsWith(".js") && !f.startsWith("test_"))
      .map((f) => path.join(dir, f)));
const problems = [];
let notices = 0;
for (const f of files) {
  const r = check(fs.readFileSync(f, "utf8"), path.relative(__dirname, f));
  problems.push(...r.problems);
  notices += r.notices;
}
assert.deepEqual(problems, [], "every notice needs titleId and bodyId beside title and body");
assert.ok(notices > 50, `only ${notices} notices found: does this check still read the source?`);

console.log(`notice languages: ${notices} notices, all in English and Indonesian`);
