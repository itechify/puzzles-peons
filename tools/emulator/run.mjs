#!/usr/bin/env node
// Headless runner.
//
//   node tools/emulator/run.mjs <script.mjs>      run a script: export default async ({ createWorld, ... }) => { ... }
//   node tools/emulator/run.mjs --eval "<lua>"    load the addon, run Lua, print results, errors and warnings
//   node tools/emulator/run.mjs --tree            load the addon and print the visible frame tree
//
// Options: --addon <toc or folder> (default PuzzlesPeons; e.g. tools/emulator/fixtures/grid)
//          --scale <uiScale> (default 0.64)   --advance <ms> (run the clock before printing)
// Exit code 1 if any Lua error was recorded (or the script threw).
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { createWorld, loadAddonDir, memoryStore, fileStore, REPO_ROOT, EMULATOR_DIR } from './src/node/index.js';

const args = process.argv.slice(2);
const opt = (name) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : undefined; };
const toc = opt('--addon') ? path.resolve(opt('--addon')) : path.join(REPO_ROOT, 'PuzzlesPeons');
const uiScale = opt('--scale') ? Number(opt('--scale')) : undefined;

function report(world) {
  const errs = world.getErrors();
  for (const e of errs) console.error(`\n[lua error x${e.count}] (${e.label}) ${e.message}\n${e.stack}`);
  for (const w of world.getWarnings()) console.error(`[warning] ${w.message}`);
  const missing = world.getMissingGlobals();
  if (missing.length) console.error(`[nil API-like globals read] ${missing.map((m) => m.name).join(', ')}`);
  return errs.length;
}

const evalCode = opt('--eval');
if (evalCode !== undefined || args.includes('--tree')) {
  const world = createWorld({ toc, uiScale });
  if (opt('--advance')) world.advance(Number(opt('--advance')));
  if (evalCode !== undefined) {
    const out = world.lua(evalCode);
    if (out) console.log(out.map((v) => (typeof v === 'object' && v !== null && v.debugName ? `<${v.objectType} ${v.debugName()}>` : JSON.stringify(v))).join('\t'));
  }
  if (args.includes('--tree')) console.log(world.dumpTree({ visibleOnly: !args.includes('--all') }));
  process.exit(report(world) ? 1 : 0);
}

const script = args.find((a) => !a.startsWith('--') && a !== opt('--addon') && a !== opt('--scale') && a !== opt('--advance'));
if (!script) {
  console.error('usage: node tools/emulator/run.mjs <script.mjs> | --eval "<lua>" | --tree  [--addon <toc|dir>] [--scale 0.64]');
  process.exit(2);
}
const mod = await import(pathToFileURL(path.resolve(script)).href);
const fn = mod.default || mod.run;
if (typeof fn !== 'function') { console.error(`${script} must export a default function`); process.exit(2); }
const worlds = [];
const tracked = (o = {}) => { const w = createWorld({ toc, uiScale, ...o }); worlds.push(w); return w; };
try {
  await fn({ createWorld: tracked, loadAddonDir, memoryStore, fileStore, REPO_ROOT, EMULATOR_DIR, toc });
} catch (e) {
  console.error(e && e.stack ? e.stack : e);
  for (const w of worlds) report(w);
  process.exit(1);
}
let errs = 0;
for (const w of worlds) errs += report(w);
process.exit(errs ? 1 : 0);
