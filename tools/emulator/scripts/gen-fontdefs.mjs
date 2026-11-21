// Generates src/core/fontdefs.generated.js from Blizzard's Blizzard_Fonts_Shared XML (the client's FrameXML
// font objects): file, height, outline flags, shadow, colour and justification of every named Font/FontFamily,
// with inheritance resolved and the roman FontFamily member chosen. The output is checked in, so the emulator
// does not need the UI source to run.
//
//   node tools/emulator/scripts/gen-fontdefs.mjs [<ui-source dir>] [<globalcolors.json>]
//
// Defaults: ../bispector/_scratch/extract/interface/{ui-source,globalcolors.json} (read-only).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '../../..');
const EXTRACT = path.resolve(REPO, '../bispector/_scratch/extract/interface');
const uiSource = process.argv[2] || path.join(EXTRACT, 'ui-source');
const colorsFile = process.argv[3] || path.join(EXTRACT, 'globalcolors.json');
const OUT = path.join(HERE, '../src/core/fontdefs.generated.js');

// Blizzard_Fonts_Shared.toc load order for the in-game (Mainline, AllowLoad Game) client; glue-only files skipped.
const ORDER = [
  'Mainline/Fonts.xml', 'Shared/Fonts.xml', 'Shared/GameFonts.xml', 'Mainline/GameFonts.xml',
  'Shared/FontStyles.xml', 'Mainline/FontStyles.xml', 'Mainline/GameFontStyles.xml', 'Shared/GameFontStyles.xml',
];

// --------------------------------------------------------------- tiny XML parser (elements + attributes only)
function parseXml(text) {
  const root = { tag: '#root', attrs: {}, children: [] };
  const stack = [root];
  const re = /<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<\/([\w:.-]+)\s*>|<([\w:.-]+)((?:\s+[\w:.-]+\s*=\s*(?:"[^"]*"|'[^']*'))*)\s*(\/?)>/g;
  let m;
  while ((m = re.exec(text))) {
    if (m[1]) { stack.pop(); continue; }
    if (!m[2]) continue;
    const attrs = {};
    for (const a of m[3].matchAll(/([\w:.-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g)) attrs[a[1]] = a[2] ?? a[3];
    const el = { tag: m[2], attrs, children: [] };
    stack[stack.length - 1].children.push(el);
    if (!m[4]) stack.push(el);
  }
  return root;
}
const kids = (el, tag) => el.children.filter((c) => c.tag === tag);
const kid = (el, tag) => el.children.find((c) => c.tag === tag);

const colors = fs.existsSync(colorsFile) ? JSON.parse(fs.readFileSync(colorsFile, 'utf8')) : {};
function colorOf(el) {
  if (!el) return undefined;
  if (el.attrs.color) {
    const c = colors[el.attrs.color];
    if (!c) { console.warn(`unknown colour ${el.attrs.color}`); return undefined; }
    return c.map((v) => Math.round((v / 255) * 1000) / 1000);
  }
  const n = (k, d) => (el.attrs[k] !== undefined ? Number(el.attrs[k]) : d);
  return [n('r', 0), n('g', 0), n('b', 0), n('a', 1)];
}
function flagsOf(attrs) {
  const out = [];
  if (attrs.outline === 'NORMAL') out.push('OUTLINE');
  else if (attrs.outline === 'THICK') out.push('THICKOUTLINE');
  if (attrs.monochrome === 'true') out.push('MONOCHROME');
  return attrs.outline === 'NONE' ? '' : out.length ? out.join(',') : undefined;
}
// The props one <Font> element sets itself (undefined = inherited).
function ownProps(el) {
  const p = {};
  if (el.attrs.font) p.ref = el.attrs.font; // a file path or a font object / family name
  if (el.attrs.height) p.size = Number(el.attrs.height);
  const fl = flagsOf(el.attrs); if (fl !== undefined) p.flags = fl;
  if (el.attrs.justifyH) p.justifyH = el.attrs.justifyH.toUpperCase();
  if (el.attrs.justifyV) p.justifyV = el.attrs.justifyV.toUpperCase();
  if (el.attrs.spacing) p.spacing = Number(el.attrs.spacing);
  const color = colorOf(kid(el, 'Color')); if (color) p.color = color;
  const sh = kid(el, 'Shadow');
  if (sh) {
    let x = Number(sh.attrs.x || 0); let y = Number(sh.attrs.y || 0);
    const off = kid(sh, 'Offset'); const abs = off && kid(off, 'AbsDimension');
    if (abs) { x = Number(abs.attrs.x || 0); y = Number(abs.attrs.y || 0); }
    p.shadowOffset = [x, y];
    p.shadowColor = colorOf(kid(sh, 'Color')) || [0, 0, 0, 1];
  }
  if (el.attrs.inherits) p.inherits = el.attrs.inherits;
  return p;
}

// --------------------------------------------------------------- collect raw definitions in load order
const raw = new Map(); // name -> { props, file }
const dupes = [];
for (const rel of ORDER) {
  const file = path.join(uiSource, 'Blizzard_Fonts_Shared', rel);
  const doc = parseXml(fs.readFileSync(file, 'utf8'));
  const ui = kid(doc, 'Ui');
  for (const el of ui.children) {
    let props;
    if (el.tag === 'Font' && el.attrs.name) props = ownProps(el);
    else if (el.tag === 'FontFamily' && el.attrs.name) {
      const roman = kids(el, 'Member').find((m) => m.attrs.alphabet === 'roman');
      const f = roman && kid(roman, 'Font');
      if (!f) continue;
      props = ownProps(f);
      props.family = true;
    } else continue;
    if (raw.has(el.attrs.name)) dupes.push(`${el.attrs.name}: ${raw.get(el.attrs.name).file} then ${rel}`);
    raw.set(el.attrs.name, { props, file: rel }); // later files win, as a later global assignment would
  }
}

// --------------------------------------------------------------- resolve inheritance
const resolved = new Map();
function resolve(name, seen = new Set()) {
  if (resolved.has(name)) return resolved.get(name);
  const r = raw.get(name);
  if (!r || seen.has(name)) return null;
  seen.add(name);
  const p = r.props;
  let base = { font: null, size: 12, flags: '', color: [1, 1, 1, 1], shadowOffset: [0, 0], shadowColor: [0, 0, 0, 0], justifyH: 'CENTER', justifyV: 'MIDDLE', spacing: 0 };
  if (p.inherits) { const b = resolve(p.inherits, seen); if (b) base = { ...b }; }
  // font="" can name another font object (inherit everything it has) or a file.
  if (p.ref && raw.has(p.ref)) { const b = resolve(p.ref, seen); if (b) base = { ...base, ...b }; }
  else if (p.ref) base.font = p.ref;
  for (const k of ['size', 'flags', 'color', 'shadowOffset', 'shadowColor', 'justifyH', 'justifyV', 'spacing']) if (p[k] !== undefined) base[k] = p[k];
  resolved.set(name, base);
  return base;
}
const out = {};
for (const name of [...raw.keys()].sort()) {
  const d = resolve(name);
  if (d && d.font) out[name] = [d.font, d.size, d.flags, d.color, d.shadowOffset, d.shadowColor, d.justifyH, d.justifyV, d.spacing];
}

const header = `// GENERATED by tools/emulator/scripts/gen-fontdefs.mjs from Blizzard_Fonts_Shared (client ${'1.60.1.70959'}).
// Do not edit by hand. name: [file, height, flags, color, shadowOffset, shadowColor, justifyH, justifyV, spacing]
// Roman FontFamily members; inheritance resolved; later files in the TOC load order win (${dupes.length} names are defined twice).
`;
const body = `export const FONT_DEFS = {\n${Object.entries(out).map(([k, v]) => `  ${JSON.stringify(k)}: ${JSON.stringify(v)},`).join('\n')}\n};\n`;
fs.writeFileSync(OUT, header + body);
console.log(`wrote ${Object.keys(out).length} font objects to ${path.relative(REPO, OUT)}`);
if (dupes.length) console.log(`defined more than once (last wins):\n  ${dupes.join('\n  ')}`);
