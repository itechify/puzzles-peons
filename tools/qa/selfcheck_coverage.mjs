// Fails unless /pp check probes every client texture path the addon's Lua references (Interface\..., not AddOns).
// Usage (repo root): node tools/qa/selfcheck_coverage.mjs
import fs from 'node:fs';
import path from 'node:path';
import { createWorld, REPO_ROOT } from '../emulator/src/node/index.js';

const BS = '\\';
const w = createWorld({ toc: 'PuzzlesPeons' });
w.runSlash('/pp check');
w.advance(90000);
const out = w.lua('local t = PuzzlesPeonsDB.selfCheck.results.textures.items; local l = {}; for _, r in ipairs(t) do l[#l+1] = r.path end; return table.concat(l, "|")');
const probed = new Set(((out && out[0]) || '').split('|').map((p) => p.toLowerCase()).filter(Boolean));

// Lua source spells a path as "Interface\\Icons\\X" (two backslash characters per separator).
const quoted = new RegExp('"(Interface' + BS + BS + BS + BS + '[^"]+)"', 'g');
const iconConcat = /I \.\. "([A-Za-z0-9_]+)"/g;
const referenced = new Set();
const walk = (dir) => {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.name.endsWith('.lua')) {
      const src = fs.readFileSync(p, 'utf8');
      for (const m of src.matchAll(quoted)) referenced.add(m[1].split(BS + BS).join(BS).toLowerCase());
      for (const m of src.matchAll(iconConcat)) referenced.add(('interface' + BS + 'icons' + BS + m[1]).toLowerCase());
    }
  }
};
walk(path.join(REPO_ROOT, 'PuzzlesPeons'));

const addonPrefix = 'interface' + BS + 'addons' + BS;
const missing = [...referenced].filter((p) => !p.startsWith(addonPrefix) && !p.endsWith(BS) && !probed.has(p)).sort();
const foreign = [...probed].filter((p) => p.startsWith(addonPrefix) && !p.startsWith(addonPrefix + 'puzzlespeons'));
console.log(`referenced ${referenced.size}, probed ${probed.size}, not probed ${missing.length}`);
for (const m of missing) console.log('  not probed: ' + m);
for (const m of foreign) console.log('  unexpected other-addon path: ' + m);
const errors = w.getErrors();
for (const e of errors) console.log('  Lua error: ' + e.message);
process.exit(missing.length || foreign.length || errors.length ? 1 : 0);
