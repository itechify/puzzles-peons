// Text-fit sweep: runs the QA scenarios (tools/qa/scenarios.mjs) with an audit hooked into every emulated client,
// and lists every visible string the client would cut off with the measured font metrics.
// The audit runs after emulated frames (at most every 100 ms of game time, and only when layout or text
// changed), so strings are judged as drawn, not while a screen is still being built.
//
// Usage (repo root): node tools/qa/textfit.mjs [scenario ...] [--tight=5] [--kerning] [--approx] [--json=path]
//   --tight=N   also list strings that would be cut off (or pass their parent) with glyphs N% wider, and mark cut-off
//               strings that would fit with glyphs N% narrower as marginal (default 5; 0 turns it off)
//   --kerning   measure with the fonts' pair kerning (default off: slightly wide, the safe side)
//   --approx    measure with the old approximate width table instead of the client's fonts
// Writes _scratch/textfit/report.json (or --json) and prints a summary. Exit status 1 if any string is cut off.
// It proves only the screens and states the scenarios reach.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const flag = (name) => process.argv.find((a) => a === `--${name}` || a.startsWith(`--${name}=`));
const flagVal = (name, d) => { const f = flag(name); return f && f.includes('=') ? f.split('=').slice(1).join('=') : d; };
const TIGHT = Number(flagVal('tight', 5));
const OUT = path.resolve(REPO, flagVal('json', '_scratch/textfit/report.json'));
if (flag('kerning')) process.env.PP_EMU_KERNING = '1';
if (flag('approx')) process.env.PP_EMU_FONTS = 'approx';

const { defaultMeasurer } = await import('../emulator/src/node/index.js');
const measurer = defaultMeasurer();

// ---------------------------------------------------------------- scenario name from the scenarios' own log lines
let scenario = '(load)';
const log = console.log;
console.log = (...a) => {
  const m = typeof a[0] === 'string' && /^== (\S+):/.exec(a[0]);
  if (m) scenario = m[1];
  if (!process.env.TEXTFIT_QUIET || m) log(...a);
};

// Lua: names every UI object reachable from the addon's namespace (PP_NS, set by the QA probe) and its main frame
// by key path, so a finding reads "home.picker.cells[3].name" instead of "<FontString #812>".
const KEYS_LUA = `
local out, seen, n = {}, {}, 0
local function isUI(v) return type(v) == "table" and type(v.GetDebugName) == "function" and type(v.GetObjectType) == "function" end
-- Breadth first, so each object gets its shortest key path.
local queue, head = {}, 1
local function push(t, p, depth) if not seen[t] then seen[t] = true; queue[#queue + 1] = { t, p, depth } end end
if PP_PROBE and PP_PROBE.screens then push(PP_PROBE.screens, "", 0) end
if PP_NS and PP_NS.Screens then push(PP_NS.Screens, "Screens", 0) end
if PuzzlesPeonsFrame then push(PuzzlesPeonsFrame, "PuzzlesPeonsFrame", 0) end
while head <= #queue and n < 30000 do
  local t, p, depth = queue[head][1], queue[head][2], queue[head][3]
  head = head + 1; n = n + 1
  if isUI(t) then local d = t:GetDebugName(); if not out[d] then out[d] = p end end
  if depth < 9 then
    for k, v in pairs(t) do
      if type(v) == "table" and (type(k) == "string" or type(k) == "number") then
        push(v, type(k) == "number" and (p .. "[" .. k .. "]") or (p == "" and k or (p .. "." .. k)), depth + 1)
      end
    end
  end
end
local lines = {}
for d, p in pairs(out) do lines[#lines + 1] = d .. "\\t" .. p end
return table.concat(lines, "\\n")`;

// ---------------------------------------------------------------- the audit
const findings = new Map(); // dedupe key -> record
let audits = 0;
const stripIds = (s) => s.replace(/#\d+/g, '#');
function audit(w) {
  audits++;
  const list = w.textFit({ tightPct: TIGHT });
  if (!list.length) return;
  let keys = null;
  let screen = null;
  for (const f of list) {
    const k = `${f.kind}|${f.text}|${f.path.replace(/#\d+/g, '#')}|${f.have.toFixed(1)}|${f.size}`;
    let rec = findings.get(k);
    if (!rec) {
      if (!keys) {
        keys = new Map();
        try {
          const s = w.lua(KEYS_LUA)[0] || '';
          for (const line of s.split('\n')) { const [d, p] = line.split('\t'); if (d) keys.set(d, p); }
        } catch { /* keep debug names */ }
        try { screen = w.lua('return PP_NS and PP_NS.UI and PP_NS.UI.current')[0] ?? null; } catch { screen = null; }
      }
      // Nearest named ancestor key path.
      let where = keys.get(f.region.debugName());
      if (!where) {
        let p = f.region.parent; const tail = [];
        while (p && !keys.get(p.debugName())) { tail.unshift(p.objectType); p = p.parent; }
        where = p ? `${keys.get(p.debugName())} > ${f.region.objectType}` : stripIds(f.path);
      }
      rec = {
        kind: f.kind, axis: f.axis, text: f.text, where, screen: screen || '?', font: `${String(f.font).replace(/^.*\\/, '')} ${f.size}${f.flags ? ' ' + f.flags : ''}`,
        need: round(f.need), have: round(f.have), box: `${round(f.boxW)}x${round(f.boxH)}`, lines: f.lines, fitLines: f.fitLines,
        spare: f.spare !== undefined ? round(f.spare) : undefined, word: f.word, over: f.over !== undefined ? round(f.over) : undefined,
        marginal: f.marginal, linesIfWider: f.linesIfWider,
        scenarios: new Set(), seen: 0,
      };
      findings.set(k, rec);
    }
    rec.scenarios.add(scenario);
    rec.seen++;
  }
}
const round = (v) => Math.round(v * 10) / 10;

globalThis.__EMU_ON_WORLD = (w) => {
  const step = w.step.bind(w);
  let last = -1; let lastGen = -1; let lastErrs = 0;
  w.step = (dt) => {
    step(dt);
    if (w.time - last < 0.1 || w.geomGen === lastGen) return;
    last = w.time; lastGen = w.geomGen;
    // Never let the audit add to the scenario's error list.
    try { audit(w); } catch (e) { if (lastErrs++ < 3) log(`[textfit] audit error: ${e.message}`); }
  };
};

// ---------------------------------------------------------------- report on exit (scenarios.mjs calls process.exit)
process.on('exit', (code) => {
  const all = [...findings.values()].map((r) => ({ ...r, scenarios: [...r.scenarios] }));
  const order = { width: 0, height: 1, word: 2, outside: 3, tight: 4 };
  all.sort((a, b) => order[a.kind] - order[b.kind] || String(a.screen).localeCompare(String(b.screen)) || (b.need / b.have) - (a.need / a.have));
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT, JSON.stringify({ metrics: measurer.source, kerning: measurer.kerning, families: measurer.families, tightPct: TIGHT, audits, findings: all }, null, 2));
  const cut = all.filter((r) => r.kind === 'width' || r.kind === 'height' || r.kind === 'word');
  const p = (s) => log(s);
  p(`\n== text fit (${measurer.source}${measurer.kerning ? ', kerning' : ', no kerning'}; ${audits} audits; scenarios exit ${code})`);
  const clip = (t) => (t.length > 90 ? t.slice(0, 87) + '...' : t);
  const ins = (r) => `${r.scenarios.slice(0, 4).join(',')}${r.scenarios.length > 4 ? ',...' : ''}`;
  const mark = (r) => (r.marginal ? `  [marginal: fits if glyphs are ${TIGHT}% narrower]` : '');
  const show = (title, rows, fmt) => {
    p(`\n-- ${title}: ${rows.length}`);
    for (const r of rows) p(`  [${r.screen}] ${fmt(r)}  "${clip(r.text)}"${mark(r)}\n      at ${r.where}; ${r.font}; box ${r.box}; in ${ins(r)}`);
  };
  // One line per place (key path + font + box): the same label with different numbers is one layout decision.
  const grouped = (title, rows, fmt) => {
    const g = new Map();
    for (const r of rows) { const k = `${r.screen}|${r.where}|${r.font}|${r.box}`; if (!g.has(k)) g.set(k, []); g.get(k).push(r); }
    p(`\n-- ${title}: ${rows.length} strings in ${g.size} places`);
    for (const list of g.values()) {
      list.sort((a, b) => (b.over ?? 0) - (a.over ?? 0));
      const r = list[0];
      p(`  [${r.screen}] ${r.where}; ${r.font}; box ${r.box}: ${list.length} string(s), worst ${fmt(r)}  "${clip(r.text)}"`);
    }
  };
  show('cut off: wider than the box', all.filter((r) => r.kind === 'width'), (r) => `needs ${r.need} of ${r.have} wide (+${round(r.need - r.have)})`);
  show('cut off: more lines than the box holds', all.filter((r) => r.kind === 'height'), (r) => `${r.lines} lines need ${r.need} of ${r.have} high (${r.fitLines} fit)`);
  show('a word wider than its wrapped box', all.filter((r) => r.kind === 'word'), (r) => `"${r.word}" ${r.need} of ${r.have}`);
  grouped('text past its parent frame (review: some overhang is by design)', all.filter((r) => r.kind === 'outside'), (r) => `${r.over} past the parent edge (text ${r.need}, parent ${r.have} wide)`);
  if (TIGHT > 0) {
    const tight = all.filter((r) => r.kind === 'tight');
    show(`tight: cut off if glyphs were ${TIGHT}% wider`, tight.filter((r) => r.axis !== 'parent'), (r) => (r.axis === 'height'
      ? `${r.lines} lines would become ${r.linesIfWider} (box ${r.have} high)` : `${r.axis} ${r.need} of ${r.have} (${r.spare}% spare)`));
    grouped(`tight: past the parent edge if glyphs were ${TIGHT}% wider`, tight.filter((r) => r.axis === 'parent'), (r) => `text ${r.need} on a ${r.have} parent`);
  }
  p(`\nwrote ${path.relative(REPO, OUT)}`);
  p(cut.length ? `TEXT FIT: ${cut.length} strings cut off` : 'TEXT FIT: nothing cut off');
  if (code === 0 && cut.length) process.exitCode = 1;
});

await import(pathToFileURL(path.join(HERE, 'scenarios.mjs')).href);
