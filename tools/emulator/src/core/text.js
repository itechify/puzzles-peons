// WoW text markup parsing (|c colors, |T textures, |A atlases, |n, ||, |H links) and text measurement.

/**
 * Parse WoW markup into runs. Returns an array of
 *   { t: 'text', s, color: [r,g,b,a] | null } | { t: 'tex', path, w, h, atlas? } | { t: 'br' }
 */
export function parseMarkup(text) {
  const runs = [];
  const colorStack = [];
  let color = null;
  let buf = '';
  const flush = () => { if (buf) { runs.push({ t: 'text', s: buf, color }); buf = ''; } };
  let i = 0;
  const n = text.length;
  while (i < n) {
    const c = text[i];
    if (c === '\n') { flush(); runs.push({ t: 'br' }); i++; continue; }
    if (c !== '|' || i + 1 >= n) { buf += c; i++; continue; }
    const d = text[i + 1];
    if (d === '|') { buf += '|'; i += 2; continue; }
    if (d === 'n') { flush(); runs.push({ t: 'br' }); i += 2; continue; }
    if (d === 'c' && /^[0-9a-fA-F]{8}$/.test(text.substr(i + 2, 8))) {
      flush();
      const hex = text.substr(i + 2, 8);
      colorStack.push(color);
      color = [parseInt(hex.substr(2, 2), 16) / 255, parseInt(hex.substr(4, 2), 16) / 255, parseInt(hex.substr(6, 2), 16) / 255, parseInt(hex.substr(0, 2), 16) / 255];
      i += 10; continue;
    }
    if (d === 'c' && text[i + 2] === 'n') { // |cnCOLOR_NAME:text|r
      const end = text.indexOf(':', i);
      if (end > 0) { flush(); colorStack.push(color); color = [1, 1, 1, 1]; i = end + 1; continue; }
    }
    if (d === 'r') { flush(); color = colorStack.length ? colorStack.pop() : null; i += 2; continue; }
    if (d === 'T' || d === 'A') {
      const close = text.indexOf(d === 'T' ? '|t' : '|a', i + 2);
      if (close > 0) {
        flush();
        const parts = text.slice(i + 2, close).split(':');
        const h = parseFloat(parts[1]) || 0;
        const w = parts[2] !== undefined && parts[2] !== '' ? parseFloat(parts[2]) : h;
        runs.push({ t: 'tex', path: parts[0], w, h, atlas: d === 'A' });
        i = close + 2; continue;
      }
    }
    if (d === 'H') { // |Hlinktype:data|h[Text]|h
      const mid = text.indexOf('|h', i + 2);
      if (mid > 0) { i = mid + 2; continue; }
    }
    if (d === 'h') { i += 2; continue; }
    if (d === 'K' || d === 'k') { i += 2; continue; }
    buf += c; i++;
  }
  flush();
  return runs;
}

export function stripMarkup(text) {
  return parseMarkup(text).map((r) => (r.t === 'text' ? r.s : r.t === 'br' ? '\n' : '')).join('');
}

// Approximate glyph widths (em units) for a Friz Quadrata-like serif; used headless and as a fallback.
const NARROW = new Set("ijl.,:;'!|`".split(''));
const SEMI = new Set('fIrt()[]{}" -/\\'.split(''));
const WIDE = new Set('mwMW@%'.split(''));
export function approxTextWidth(str, size, family) {
  let w = 0;
  const narrowFont = family === 'narrow';
  for (const ch of str) {
    let e;
    if (NARROW.has(ch)) e = 0.27;
    else if (SEMI.has(ch)) e = 0.36;
    else if (WIDE.has(ch)) e = 0.85;
    else if (ch === ' ') e = 0.28;
    else if (ch >= 'A' && ch <= 'Z') e = 0.66;
    else if (ch >= '0' && ch <= '9') e = 0.56;
    else e = 0.52;
    w += e;
  }
  return w * size * (narrowFont ? 0.85 : 1);
}

/** Split runs into lines, wrapping at maxWidth (in the same units as size) if given. */
export function layoutLines(runs, size, family, measure, maxWidth, wordWrap = true) {
  const lines = [[]];
  const widths = [0];
  const push = (run, w) => { lines[lines.length - 1].push(run); widths[widths.length - 1] += w; };
  const newLine = () => { lines.push([]); widths.push(0); };
  for (const run of runs) {
    if (run.t === 'br') { newLine(); continue; }
    if (run.t === 'tex') {
      const w = (run.w || size) ;
      if (maxWidth && wordWrap && widths[widths.length - 1] + w > maxWidth + 0.01 && widths[widths.length - 1] > 0) newLine();
      push(run, w);
      continue;
    }
    if (!maxWidth || !wordWrap) { push(run, measure(run.s, size, family)); continue; }
    // word wrap
    const words = run.s.split(/(\s+)/);
    for (const word of words) {
      if (word === '') continue;
      const w = measure(word, size, family);
      const cur = widths[widths.length - 1];
      if (cur + w > maxWidth + 0.01 && cur > 0 && !/^\s+$/.test(word)) {
        newLine();
        push({ ...run, s: word }, w);
      } else if (cur === 0 && /^\s+$/.test(word)) {
        // drop leading whitespace on wrapped lines
      } else {
        push({ ...run, s: word }, w);
      }
    }
  }
  return { lines, widths };
}

/** C printf-style %g / %e formatting (what WoW's Lua 5.1 uses for tostring: "%.14g"). */
export function formatFloat(v, conv = 'g', prec = 6, flags = '', width = 0) {
  const upper = conv === 'G' || conv === 'E';
  const alt = flags.includes('#');
  let body;
  if (!Number.isFinite(v)) body = Number.isNaN(v) ? 'nan' : 'inf';
  else if (conv === 'e' || conv === 'E') body = expForm(Math.abs(v), prec, alt);
  else {
    const P = prec === 0 ? 1 : prec;
    const av = Math.abs(v);
    if (av === 0) body = alt ? (0).toFixed(P - 1) : '0';
    else {
      const exp = parseInt(av.toExponential(P - 1).split('e')[1], 10);
      if (exp < -4 || exp >= P) body = expForm(av, P - 1, alt, true);
      else {
        body = av.toFixed(Math.max(0, P - 1 - exp));
        if (!alt && body.includes('.')) body = stripFraction(body);
      }
    }
  }
  if (upper) body = body.toUpperCase();
  let sign = '';
  if (v < 0 || Object.is(v, -0) && false) sign = '-';
  else if (flags.includes('+')) sign = '+';
  else if (flags.includes(' ')) sign = ' ';
  let out = sign + body;
  if (out.length < width) {
    if (flags.includes('-')) out = out.padEnd(width);
    else if (flags.includes('0') && Number.isFinite(v)) out = sign + body.padStart(width - sign.length, '0');
    else out = out.padStart(width);
  }
  return out;
}
function stripFraction(s) { return s.replace(/0+$/, '').replace(/\.$/, ''); }
function expForm(av, decimals, alt, stripZeros = false) {
  let [m, e] = av.toExponential(decimals).split('e');
  if (stripZeros && !alt && m.includes('.')) m = stripFraction(m);
  const ee = parseInt(e, 10);
  return `${m}e${ee < 0 ? '-' : '+'}${String(Math.abs(ee)).padStart(2, '0')}`;
}

/** Lua 5.1 tostring() for numbers: "%.14g". */
export function luaNumberToString(n) {
  if (Number.isNaN(n)) return 'nan';
  if (n === Infinity) return 'inf';
  if (n === -Infinity) return '-inf';
  return formatFloat(n, 'g', 14);
}

/** C printf %x / %X / %o for 0 <= v < 2^32 (Fengari's own formatter only takes 32-bit signed integers). */
export function formatUint(v, conv = 'x', prec = '', flags = '', width = 0) {
  let digits = Math.floor(v).toString(conv === 'o' ? 8 : 16);
  if (conv === 'X') digits = digits.toUpperCase();
  const p = prec === '' ? null : Number(prec.replace('.', '') || 0);
  if (p !== null) digits = digits.padStart(p, '0');
  let prefix = '';
  if (flags.includes('#') && v !== 0) prefix = conv === 'o' ? (digits.startsWith('0') ? '' : '0') : conv === 'X' ? '0X' : '0x';
  let out = prefix + digits;
  const w = Number(width || 0);
  if (out.length < w) {
    if (flags.includes('-')) out = out.padEnd(w);
    else if (flags.includes('0') && p === null) out = prefix + digits.padStart(w - prefix.length, '0');
    else out = out.padStart(w);
  }
  return out;
}
