// Text-fit audit: which visible FontStrings would the client cut off ("..." or hidden lines) with the current
// metrics? Used by tools/qa/textfit.mjs; also callable as world.textFit().
//
// Kinds:
//   width     a string that does not wrap (SetWordWrap(false), or one line in a fixed-height box) is wider than its box
//   height    wrapped lines are taller than the box (or more lines than SetMaxLines allows)
//   word      a wrapped string has a single word wider than the box (the client breaks it or cuts it)
//   outside   the drawn text goes past its parent frame (auto-sized strings, button labels, text in a box wider
//             than its panel)
//   tight     fits now, but would be cut off (axis width/height/word) or would go past its parent (axis parent)
//             if every glyph were `tightPct` percent wider
// Cut-off findings carry `marginal: true` when they would fit with glyphs `tightPct` percent narrower (so the
// verdict depends on calibration: kerning, em scale), else `marginal: false`.
import { FontString, fontFamilyKey } from './regions.js';
import { parseMarkup, layoutLines } from './text.js';

const EPS = 0.5;
const xOf = (point) => (point.includes('LEFT') ? 0 : point.includes('RIGHT') ? 1 : 0.5);
const yOf = (point) => (point.startsWith('TOP') ? 1 : point.startsWith('BOTTOM') ? 0 : 0.5);

/** Layout and cut-off findings for one FontString with every advance scaled by k. */
function analyse(fs, f, box, k) {
  const base = fs.world.measureText;
  const measure = k === 1 ? base : (str, size, fam) => base(str, size, fam) * k;
  const runs = parseMarkup(fs.text);
  const fam = fontFamilyKey(f.path);
  const one = layoutLines(runs, f.size, fam, measure, 0, false);
  const needW = Math.max(0, ...one.widths);
  const explicitLines = one.lines.length;
  // Auto-sized boxes grow with their text.
  const boxW = box.autoW ? Math.max(box.w, Math.ceil(needW)) : box.w;
  const wrapped = fs.wordWrap ? layoutLines(runs, f.size, fam, measure, boxW, true) : one;
  const nLines = wrapped.lines.length;
  const lineH = (n) => n * f.size + Math.max(0, n - 1) * f.spacing;
  const needH = lineH(nLines);
  const boxH = box.autoH ? Math.max(box.h, needH) : box.h;
  const maxH = fs.maxLines > 0 ? Math.min(boxH, lineH(fs.maxLines)) : boxH;
  const cuts = [];
  // No break happened (or wrapping is off): a too-wide line is simply cut at the edge.
  if (!fs.wordWrap || nLines === explicitLines) {
    if (needW > boxW + EPS) cuts.push({ kind: 'width', need: needW, have: boxW });
  }
  if (fs.wordWrap) {
    if (needH > maxH + EPS && !cuts.length) {
      cuts.push({ kind: 'height', need: needH, have: maxH, lines: nLines, fitLines: Math.max(0, Math.floor((maxH + f.spacing + EPS) / (f.size + f.spacing))) });
    }
    let widest = 0; let word = '';
    for (const run of runs) {
      if (run.t !== 'text') continue;
      for (const w of run.s.split(/\s+/)) {
        if (!w) continue;
        const ww = measure(w, f.size, fam);
        if (ww > widest) { widest = ww; word = w; }
      }
    }
    if (widest > boxW + EPS && !cuts.length) cuts.push({ kind: 'word', need: widest, have: boxW, word });
  }
  const drawW = Math.min(fs.wordWrap ? Math.max(0, ...wrapped.widths) : needW, boxW);
  return { cuts, needW, needH, nLines, boxW, maxH, drawW };
}

/** How far (units) the drawn text goes past its parent's left/right edge, for text drawW wide. */
function overhang(fs, f, r, s, pr, box, drawW) {
  let left; let right;
  if (box.autoW) {
    // Grows away from its horizontal anchor.
    const ax = box.anchorX; // 0 = left edge anchored, 1 = right, 0.5 = centre
    const x0 = r.l + ax * r.w;
    left = x0 - ax * drawW * s; right = left + drawW * s;
  } else {
    const jh = f.justifyH;
    left = jh === 'LEFT' ? r.l : jh === 'RIGHT' ? r.l + r.w - drawW * s : r.l + (r.w - drawW * s) / 2;
    right = left + drawW * s;
  }
  return Math.max(pr.l - left, right - (pr.l + pr.w)) / s;
}

/** Findings for one FontString, or [] (no rect, hidden, empty, or fits with room to spare). */
export function checkFontString(fs, opts = {}) {
  const { tightPct = 5, outside = true, minParent = 24 } = opts;
  if (!(fs instanceof FontString) || !fs.text || !fs.isVisible() || !fs.hasFont()) return [];
  const r = fs.rect();
  if (!r) return [];
  const s = fs.effectiveScale();
  const f = fs.effFont();
  // Which sides the layout fixes; the rest is auto-sized from the text.
  const xs = new Set(fs.points.map((p) => xOf(p.point)));
  const ys = new Set(fs.points.map((p) => yOf(p.point)));
  const box = {
    w: r.w / s, h: r.h / s,
    autoW: xs.size < 2 && !(fs.width > 0),
    autoH: ys.size < 2 && !(fs.height > 0),
    anchorX: xs.size === 1 ? [...xs][0] : 0.5,
  };
  if (box.w <= 0 || box.h <= 0) return [];
  const base = { boxW: box.w, boxH: box.h, size: f.size, font: f.path, flags: f.flags };
  const t = tightPct / 100;
  const now = analyse(fs, f, box, 1);
  const out = [];

  if (now.cuts.length) {
    const marginal = t > 0 && analyse(fs, f, box, 1 - t).cuts.length === 0;
    for (const c of now.cuts) out.push({ ...base, ...c, marginal });
  }
  let inTooltip = false;
  for (let p = fs.parent; p; p = p.parent) if (p.objectType === 'GameTooltip') { inTooltip = true; break; }
  const wider = t > 0 && !inTooltip ? analyse(fs, f, box, 1 + t) : null;
  if (!now.cuts.length && wider && wider.cuts.length) {
    const c = wider.cuts[0];
    const spare = c.kind === 'height' ? (now.maxH - now.needH) / now.maxH * 100 : (now.boxW - now.needW) / now.boxW * 100;
    out.push({ ...base, kind: 'tight', axis: c.kind, need: c.kind === 'height' ? now.needH : now.needW, have: c.kind === 'height' ? now.maxH : now.boxW, spare, lines: now.nLines, linesIfWider: wider.nLines });
  }

  if (outside && fs.parent && !fs.parent.clipsChildren) {
    const pr = fs.parent.rect();
    // Parents narrower than `minParent` units are anchors (floating numbers, badges), not panels.
    if (pr && pr.w / s >= minParent) {
      const over = overhang(fs, f, r, s, pr, box, now.drawW);
      if (over > 1) out.push({ ...base, kind: 'outside', need: now.drawW, have: pr.w / s, over });
      else if (wider && !now.cuts.length && !(wider.cuts.length) && overhang(fs, f, r, s, pr, box, wider.drawW) > 1) {
        out.push({ ...base, kind: 'tight', axis: 'parent', need: now.drawW, have: pr.w / s, spare: Math.max(0, -over) / now.drawW * 100 });
      }
    }
  }
  return out;
}

/** Audit every visible FontString in the world. Returns [{ region, path, text, ...finding }]. */
export function textFit(world, opts = {}) {
  const found = [];
  for (const fr of world.frames) {
    if (!fr.isVisible()) continue;
    for (const reg of fr.regions) {
      if (!(reg instanceof FontString)) continue;
      for (const f of checkFontString(reg, opts)) found.push({ region: reg, path: reg.debugName(), text: reg.plainText(), ...f });
    }
  }
  return found;
}
