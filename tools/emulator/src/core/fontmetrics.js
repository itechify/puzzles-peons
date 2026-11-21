// Text measurement from the client's real fonts (advance widths and kerning read from the TTFs, see ttf.js).
// The same tables drive headless runs and the browser page, so a screenshot wraps exactly where a test measured.
//
// Calibration (NOT verified against the client; see docs/EMULATOR.md "Text metrics"):
//   EM_PER_HEIGHT  the XML/SetFont "height" is taken as the em size: width = advance / unitsPerEm * height.
//   KERNING        pair kerning off by default. The fonts carry kern tables (FRIZQT__ has ~1000 pairs, all
//                  negative), so leaving them out measures slightly wide: the safe side for "does it fit".
//   Line height    stays equal to the font height (regions.js), as before.
import { approxTextWidth } from './text.js';
import { parseTTF } from './ttf.js';

export const EM_PER_HEIGHT = 1;

// Client font files -> emulator family keys (regions.js fontFamilyKey maps paths to these keys).
export const FAMILY_FILES = {
  friz: 'frizqt__.ttf',
  narrow: 'arialn.ttf',
  morpheus: 'morpheus.ttf',
  skurri: 'skurri.ttf',
};

/** A compact, JSON-safe metrics table from TTF bytes: { upm, asc, desc, notdef, adv: {cp: units}, kern: {"l,r": units} }. */
export function compactMetrics(bytes) {
  const t = parseTTF(bytes);
  const adv = {};
  for (const [cp, a] of t.advances) adv[cp] = a;
  const kern = {};
  for (const [k, v] of t.kern) kern[`${Math.floor(k / 65536)},${k % 65536}`] = v;
  return { upm: t.unitsPerEm, asc: t.ascender, desc: t.descender, notdef: t.notdefAdvance, adv, kern, kernSource: t.kernSource };
}

/**
 * Build measureText(str, size, family) -> width in the units of `size`, from { family: compactMetrics }.
 * Families without a table fall back to the approximation. `kerning` applies the fonts' pair kerning.
 */
export function createMeasurer(metrics, { kerning = false } = {}) {
  const fams = {};
  for (const [fam, m] of Object.entries(metrics || {})) {
    const adv = new Map(Object.entries(m.adv).map(([k, v]) => [Number(k), v / m.upm]));
    let kern = null;
    if (kerning && m.kern) {
      kern = new Map();
      for (const [k, v] of Object.entries(m.kern)) { const [l, r] = k.split(','); kern.set(Number(l) * 65536 + Number(r), v / m.upm); }
    }
    fams[fam] = { adv, kern, notdef: m.notdef / m.upm, cache: new Map() };
  }
  const measure = (str, size, family) => {
    const f = fams[family];
    if (!f) return approxTextWidth(str, size, family);
    let em = f.cache.get(str);
    if (em === undefined) {
      em = 0;
      let prev = -1;
      for (const ch of str) {
        const cp = ch.codePointAt(0);
        const a = f.adv.get(cp);
        em += a === undefined ? f.notdef : a;
        if (f.kern && prev >= 0) em += f.kern.get(prev * 65536 + cp) || 0;
        prev = cp;
      }
      if (f.cache.size > 50000) f.cache.clear();
      f.cache.set(str, em);
    }
    return em * size * EM_PER_HEIGHT;
  };
  measure.source = Object.keys(fams).length ? 'client-fonts' : 'approx';
  measure.kerning = !!kerning;
  measure.families = Object.keys(fams);
  return measure;
}
