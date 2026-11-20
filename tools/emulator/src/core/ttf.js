// Minimal TrueType reader for text metrics: unitsPerEm, vertical metrics, per-codepoint advance widths and
// pair kerning (the legacy 'kern' table, format 0, and GPOS PairPos lookups formats 1 and 2).
// Pure JS over a Uint8Array, so it runs in Node (build time, headless) and in the browser.

/** Parse a TTF/OTF buffer. Returns { unitsPerEm, ascender, descender, lineGap, advances, kern, tables }. */
export function parseTTF(bytes, { codepoints } = {}) {
  const u8 = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  const dv = new DataView(u8.buffer, u8.byteOffset, u8.byteLength);
  const u16 = (o) => dv.getUint16(o);
  const i16 = (o) => dv.getInt16(o);
  const u32 = (o) => dv.getUint32(o);
  const numTables = u16(4);
  const tables = {};
  for (let i = 0; i < numTables; i++) {
    const rec = 12 + i * 16;
    const tag = String.fromCharCode(u8[rec], u8[rec + 1], u8[rec + 2], u8[rec + 3]);
    tables[tag] = { offset: u32(rec + 8), length: u32(rec + 12) };
  }
  const need = (t) => { if (!tables[t]) throw new Error(`font has no '${t}' table`); return tables[t].offset; };

  const head = need('head');
  const unitsPerEm = u16(head + 18);
  const hhea = need('hhea');
  const ascender = i16(hhea + 4);
  const descender = i16(hhea + 6);
  const lineGap = i16(hhea + 8);
  const numHMetrics = u16(hhea + 34);
  const hmtx = need('hmtx');
  const glyphAdvance = (g) => u16(hmtx + 4 * Math.min(g, numHMetrics - 1));

  // OS/2 typo/win metrics, when present (FreeType and most rasterizers use hhea; kept for reference).
  let os2 = null;
  if (tables['OS/2']) {
    const o = tables['OS/2'].offset;
    os2 = { typoAscender: i16(o + 68), typoDescender: i16(o + 70), typoLineGap: i16(o + 72), winAscent: u16(o + 74), winDescent: u16(o + 76) };
  }

  // cmap: prefer (3,10) format 12, else (3,1)/(0,x) format 4.
  const cmap = need('cmap');
  const nSub = u16(cmap + 2);
  let sub4 = -1; let sub12 = -1;
  for (let i = 0; i < nSub; i++) {
    const pid = u16(cmap + 4 + i * 8); const eid = u16(cmap + 6 + i * 8);
    const off = cmap + u32(cmap + 8 + i * 8);
    const fmt = u16(off);
    if (fmt === 12 && (pid === 3 || pid === 0)) sub12 = off;
    if (fmt === 4 && ((pid === 3 && (eid === 1 || eid === 0)) || pid === 0) && sub4 < 0) sub4 = off;
  }
  const cpToGlyph = new Map();
  if (sub12 >= 0) {
    const n = u32(sub12 + 12);
    for (let i = 0; i < n; i++) {
      const b = sub12 + 16 + i * 12;
      const start = u32(b); const end = u32(b + 4); const g0 = u32(b + 8);
      for (let c = start; c <= end && c <= 0xffff; c++) cpToGlyph.set(c, g0 + (c - start));
    }
  } else if (sub4 >= 0) {
    const segX2 = u16(sub4 + 6);
    const ends = sub4 + 14; const starts = ends + segX2 + 2; const deltas = starts + segX2; const ranges = deltas + segX2;
    for (let s = 0; s < segX2 / 2; s++) {
      const end = u16(ends + s * 2); const start = u16(starts + s * 2);
      const delta = i16(deltas + s * 2); const rOff = u16(ranges + s * 2);
      for (let c = start; c <= end && c !== 0xffff; c++) {
        let g;
        if (rOff === 0) g = (c + delta) & 0xffff;
        else {
          const at = ranges + s * 2 + rOff + (c - start) * 2;
          g = u16(at); if (g !== 0) g = (g + delta) & 0xffff;
        }
        if (g) cpToGlyph.set(c, g);
      }
    }
  } else {
    throw new Error('font has no usable cmap subtable');
  }

  const keep = codepoints ? (c) => codepoints(c) : () => true;
  const advances = new Map(); // codepoint -> advance (font units)
  const glyphOf = new Map();  // codepoint -> glyph id (kept ones only)
  for (const [c, g] of cpToGlyph) {
    if (!keep(c)) continue;
    advances.set(c, glyphAdvance(g));
    glyphOf.set(c, g);
  }
  const notdefAdvance = glyphAdvance(0);

  // Pair kerning between kept codepoints: key = (left << 16) | right, value in font units.
  const kern = new Map();
  const glyphToCps = new Map();
  for (const [c, g] of glyphOf) { if (!glyphToCps.has(g)) glyphToCps.set(g, []); glyphToCps.get(g).push(c); }
  const addPair = (gl, gr, v) => {
    const ls = glyphToCps.get(gl); const rs = glyphToCps.get(gr);
    if (!ls || !rs || !v) return;
    for (const l of ls) for (const r of rs) { const k = l * 65536 + r; if (!kern.has(k)) kern.set(k, v); }
  };
  if (tables.kern) {
    const k = tables.kern.offset;
    const version = u16(k);
    if (version === 0) {
      const nT = u16(k + 2); let p = k + 4;
      for (let t = 0; t < nT; t++) {
        const len = u16(p + 2); const coverage = u16(p + 4);
        const format = coverage >> 8; const horizontal = coverage & 1; const minimum = coverage & 2; const cross = coverage & 4;
        if (format === 0 && horizontal && !minimum && !cross) {
          const nPairs = u16(p + 6);
          for (let i = 0; i < nPairs; i++) { const b = p + 14 + i * 6; addPair(u16(b), u16(b + 2), i16(b + 4)); }
        }
        p += len;
      }
    }
  }
  let gposPairs = 0;
  if (tables.GPOS) gposPairs = readGposKern(dv, tables.GPOS.offset, glyphToCps, addPair);

  return {
    unitsPerEm, ascender, descender, lineGap, os2, advances, notdefAdvance, kern,
    tables: Object.keys(tables), kernSource: tables.kern ? 'kern' : gposPairs ? 'GPOS' : 'none',
  };
}

// GPOS 'kern' feature, PairPos (lookup type 2, or 9 extension wrapping 2): XAdvance of the first glyph.
function readGposKern(dv, base, glyphToCps, addPair) {
  const u16 = (o) => dv.getUint16(o); const i16 = (o) => dv.getInt16(o); const u32 = (o) => dv.getUint32(o);
  const featureList = base + u16(base + 6); const lookupList = base + u16(base + 8);
  const lookups = new Set();
  const nF = u16(featureList);
  for (let i = 0; i < nF; i++) {
    const r = featureList + 2 + i * 6;
    const tag = String.fromCharCode(dv.getUint8(r), dv.getUint8(r + 1), dv.getUint8(r + 2), dv.getUint8(r + 3));
    if (tag !== 'kern') continue;
    const f = featureList + u16(r + 4);
    const n = u16(f + 2);
    for (let j = 0; j < n; j++) lookups.add(u16(f + 4 + j * 2));
  }
  let count = 0;
  const coverage = (off) => {
    const fmt = u16(off); const out = [];
    if (fmt === 1) { const n = u16(off + 2); for (let i = 0; i < n; i++) out.push(u16(off + 4 + i * 2)); }
    else if (fmt === 2) { const n = u16(off + 2); for (let i = 0; i < n; i++) { const b = off + 4 + i * 6; for (let g = u16(b); g <= u16(b + 2); g++) out.push(g); } }
    return out;
  };
  const classDef = (off) => {
    const m = new Map(); const fmt = u16(off);
    if (fmt === 1) { const start = u16(off + 2); const n = u16(off + 4); for (let i = 0; i < n; i++) m.set(start + i, u16(off + 6 + i * 2)); }
    else if (fmt === 2) { const n = u16(off + 2); for (let i = 0; i < n; i++) { const b = off + 4 + i * 6; for (let g = u16(b); g <= u16(b + 2); g++) m.set(g, u16(b + 4)); } }
    return m;
  };
  const valueSize = (vf) => { let n = 0; for (let b = vf; b; b >>= 1) n += b & 1; return n * 2; };
  const xAdv = (off, vf) => { if (!(vf & 4)) return 0; let o = off; if (vf & 1) o += 2; if (vf & 2) o += 2; return i16(o); };
  for (const li of lookups) {
    const L = lookupList + u16(lookupList + 2 + li * 2);
    let type = u16(L); const nSub = u16(L + 4);
    for (let s = 0; s < nSub; s++) {
      let st = L + u16(L + 6 + s * 2);
      let t = type;
      if (t === 9) { t = u16(st + 2); st += u32(st + 4); }
      if (t !== 2) continue;
      const fmt = u16(st); const cov = coverage(st + u16(st + 2));
      const vf1 = u16(st + 4); const vf2 = u16(st + 6);
      const s1 = valueSize(vf1); const s2 = valueSize(vf2);
      if (fmt === 1) {
        const nSets = u16(st + 8);
        for (let i = 0; i < nSets && i < cov.length; i++) {
          const gl = cov[i]; if (!glyphToCps.has(gl)) continue;
          const ps = st + u16(st + 10 + i * 2); const nP = u16(ps);
          for (let j = 0; j < nP; j++) { const b = ps + 2 + j * (2 + s1 + s2); const v = xAdv(b + 2, vf1); if (v) { addPair(gl, u16(b), v); count++; } }
        }
      } else if (fmt === 2) {
        const cd1 = classDef(st + u16(st + 8)); const cd2 = classDef(st + u16(st + 10));
        const n1 = u16(st + 12); const n2 = u16(st + 14);
        const rec = st + 16; const recSize = n2 * (s1 + s2);
        const rights = [...glyphToCps.keys()];
        for (const gl of cov) {
          if (!glyphToCps.has(gl)) continue;
          const c1 = cd1.get(gl) || 0; if (c1 >= n1) continue;
          for (const gr of rights) {
            const c2 = cd2.get(gr) || 0; if (c2 >= n2) continue;
            const v = xAdv(rec + c1 * recSize + c2 * (s1 + s2), vf1);
            if (v) { addPair(gl, gr, v); count++; }
          }
        }
      }
    }
  }
  return count;
}
