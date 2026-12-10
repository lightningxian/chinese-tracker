// Finds an element of the running Flutter web app by its label, for the
// Bab VI screenshot tool and the demo video: a click by label keeps working
// when a page gets a new row or a notice that moves everything down, which a
// fixed point does not.
//
// Flutter web draws on a canvas; the texts are in its accessibility tree
// (flt-semantics elements, always on in this app since 2026-12-09; older
// bundles need a click on the placeholder first, which __semantics does).

/** Runs in the page: defines window.__labels() and window.__semantics(). */
export const IN_PAGE = `
window.__all = (root, acc = []) => { for (const e of root.querySelectorAll('*')) { acc.push(e); if (e.shadowRoot) window.__all(e.shadowRoot, acc); } return acc; };
window.__labels = () => { const out = []; for (const e of window.__all(document)) { if (e.tagName.toLowerCase() !== 'flt-semantics') continue;
  const own = [...e.childNodes].filter((n) => n.nodeType === 3 || (n.tagName && n.tagName.toLowerCase() === 'span')).map((n) => n.textContent).join('').trim();
  const text = (e.getAttribute('aria-label') || own || '').replace(/\\s*\\n\\s*/g, ' / ');
  const r = e.getBoundingClientRect(); if (!text || r.width < 2 || r.height < 2) continue;
  const input = e.querySelector(':scope > input, :scope > textarea') ? 'textbox' : '';
  out.push({x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2), w: Math.round(r.width), h: Math.round(r.height), role: e.getAttribute('role') || input, text}); }
  return out; };
window.__semantics = () => { const ph = window.__all(document).find((e) => e.tagName.toLowerCase() === 'flt-semantics-placeholder'); if (ph) ph.click(); return !!ph; };
`;

/** The expression that returns every labelled element as {x, y, w, h, role, text} (x, y = its centre). */
export const LABELS_EXPRESSION = `(() => { ${IN_PAGE} window.__semantics(); return window.__labels(); })()`;

/**
 * The element of [labels] that [target] means, or null. A target is a string
 * or {text, exact, role, nth, last}. A label equal to the text wins over one
 * that only contains it; among equals the shortest label, then top to
 * bottom, left to right (nth and last count in reading order). Elements
 * outside the [width] x [height] window or clipped to a sliver do not count.
 */
export function pickLabel(labels, target, width, height) {
  const q = typeof target === "string" ? {text: target} : target;
  const want = q.text.toLowerCase();
  const seen = labels.filter((l) => (!q.role || l.role === q.role) &&
    l.x > 0 && l.x < width && l.y > 0 && l.y < height && l.h >= 14 && l.w >= 14);
  const exact = seen.filter((l) => l.text.toLowerCase() === want);
  const loose = q.exact ? [] : seen.filter((l) => l.text.toLowerCase().includes(want));
  const hits = (exact.length ? exact : loose)
      .sort((a, b) => a.text.length - b.text.length || a.y - b.y || a.x - b.x);
  const ordered = q.nth !== undefined || q.last ? [...hits].sort((a, b) => a.y - b.y || a.x - b.x) : hits;
  return (q.last ? ordered[ordered.length - 1] : ordered[q.nth || 0]) || null;
}
