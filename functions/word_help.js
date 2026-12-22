"use strict";

/**
 * Word help in the review (owner 2026-12-22): the words of a question that
 * are in the Quiz lists, with pinyin and meanings. Pure, tested by
 * test_word_help.js. Longest match first; words below the student's HSK
 * level are left out (they are matched, so a longer word is not cut up,
 * but not shown).
 */

const {shortSenses} = require("./quiz");

const MAX_PER_QUESTION = 12;

/**
 * simplified word → {w, hsk} over the six lists; a word in two lists counts
 * for the lower level.
 * @param {Object<number, Array<Object>>} lists HSK level → words {s, p, i, m}
 */
function buildIndex(lists) {
  const words = new Map();
  let longest = 1;
  for (let hsk = 1; hsk <= 6; hsk++) {
    for (const w of lists[hsk] || []) {
      const s = String((w && w.s) || "");
      if (!s || words.has(s)) continue;
      words.set(s, {w, hsk});
      longest = Math.max(longest, s.length);
    }
  }
  return {words, longest};
}

/** The texts of a question in reading order (its answers included). */
function textsOf(item) {
  const q = (item || {}).question || {};
  return [q.prompt, ...(q.options || []), ...(q.segments || [])].map((t) => String(t || ""));
}

/**
 * @param {Object} index from [buildIndex]
 * @param {Object} item a bank item
 * @param {number} minHsk the student's HSK level (0 = every level)
 * @return {Array<{h: string, p: string, id: string, en: string}>}
 */
function wordsOf(index, item, minHsk) {
  const out = [];
  const seen = new Set();
  for (const text of textsOf(item)) {
    let i = 0;
    while (i < text.length) {
      let found = null;
      for (let n = Math.min(index.longest, text.length - i); n >= 1; n--) {
        found = index.words.get(text.slice(i, i + n));
        if (found) break;
      }
      if (!found) {
        i += 1;
        continue;
      }
      const {w, hsk} = found;
      i += w.s.length;
      if (hsk < minHsk || seen.has(w.s)) continue;
      seen.add(w.s);
      out.push({h: w.s, p: String(w.p || ""), id: shortSenses(w.i), en: shortSenses(w.m)});
      if (out.length === MAX_PER_QUESTION) return out;
    }
  }
  return out;
}

module.exports = {MAX_PER_QUESTION, buildIndex, wordsOf};
