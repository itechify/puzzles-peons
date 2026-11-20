// Screenshots of the addon as the emulator's browser renderer draws it, driven over the DevTools protocol in a
// headless Edge/Chrome: starter, home, team, battle idle, mid-drag, mid-cascade, enemy turn, results.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots.mjs [outDir=_scratch/shots] [starter=murloc]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots');
const STARTER = process.argv[3] || 'murloc';
const PROFILE = path.join(REPO, '_scratch', 'edge-profile-shots');
fs.rmSync(PROFILE, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });
fs.mkdirSync(PROFILE, { recursive: true });

const candidates = [
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
];
const BROWSER = candidates.find((p) => fs.existsSync(p));
if (!BROWSER) throw new Error('no Edge/Chrome found');
const page = pathToFileURL(path.join(REPO, 'tools', 'emulator', 'dist', 'index.html')).href + '?addon=PuzzlesPeons&scale=1&res=1366x768';
const browser = spawn(BROWSER, ['--headless=new', '--disable-gpu', '--remote-debugging-port=0', `--user-data-dir=${PROFILE}`,
  '--window-size=1500,1000', '--force-device-scale-factor=1.5', '--allow-file-access-from-files', '--no-first-run', page], { stdio: 'ignore' });

const boardSrc = fs.readFileSync(path.join(REPO, 'PuzzlesPeons', 'Core', 'Board.lua'), 'utf8');
const rngSrc = fs.readFileSync(path.join(REPO, 'PuzzlesPeons', 'Core', 'RNG.lua'), 'utf8');
// Greedy path planner run in the page's Lua with private copies of Board and RNG (the addon namespace is private).
const PLAN = `
local qa = {}
assert(loadstring(${JSON.stringify(rngSrc)}))("qa", qa)
assert(loadstring(${JSON.stringify(boardSrc)}))("qa", qa)
local Board, RNG = qa.Board, qa.RNG
local run = PuzzlesPeonsDB.run
if not run then return nil end
local rng = RNG.new(QA_SEED or 11)
QA_SEED = (QA_SEED or 11) + 7
local best, bestScore = nil, -1
for k = 1, 500 do
  local b = Board.copy(run.board)
  local start = rng:int(1, 30)
  local path, cur = { start }, start
  for s = 1, rng:int(5, 14) do
    local c, r = Board.cr(b, cur)
    local nc, nr = c + rng:int(-1, 1), r + rng:int(-1, 1)
    if Board.inBounds(b, nc, nr) then
      local nxt = Board.idx(b, nc, nr)
      if nxt ~= cur and nxt ~= path[#path - 1] then path[#path + 1] = nxt; cur = nxt end
    end
  end
  if #path >= 2 then
    Board.applyPath(b, path)
    local score = #Board.resolve(b, RNG.new(1), { noSkyfall = true }).combos
    if score > bestScore then best, bestScore = path, score end
  end
end
QA_LAST_PLAN_COMBOS = bestScore
return table.concat(best, ",")`;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ws;
try {
  let port = null;
  for (let i = 0; i < 100 && !port; i++) {
    await sleep(100);
    try { port = fs.readFileSync(path.join(PROFILE, 'DevToolsActivePort'), 'utf8').split('\n')[0].trim(); } catch { /* not yet */ }
  }
  if (!port) throw new Error('browser did not report a DevTools port');
  let target = null;
  for (let i = 0; i < 50 && !target; i++) {
    const list = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
    target = list.find((t) => t.type === 'page' && t.url.startsWith('file:'));
    if (!target) await sleep(100);
  }
  ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  let id = 0;
  const pending = new Map();
  ws.onmessage = (ev) => { const m = JSON.parse(ev.data); if (m.id && pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); } };
  const send = (method, params = {}) => new Promise((res) => { const n = ++id; pending.set(n, res); ws.send(JSON.stringify({ id: n, method, params })); });
  const evaluate = async (expression) => {
    const r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
    if (r.result && r.result.exceptionDetails) throw new Error('page error: ' + JSON.stringify(r.result.exceptionDetails.exception || r.result.exceptionDetails.text));
    return r.result && r.result.result ? r.result.result.value : undefined;
  };
  for (let i = 0; i < 100; i++) { if (await evaluate('!!(window.emu && window.emu.world)')) break; await sleep(100); }
  await evaluate(`
    window.T = {
      w: () => window.emu.world,
      lua: (code) => { const o = window.emu.world.lua(code); return o ? o[0] : undefined; },
      clickText: (s, nth = 0) => {
        const w = window.emu.world;
        const hits = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === s);
        if (!hits[nth]) return false;
        w.click(...w.centerOf(hits[nth].parent));
        return true;
      },
      board: () => window.emu.world.findFrames((f) => f.isVisible() && f.mouseEnabled && Math.abs(f.GetWidth() - 384) < 0.5 && Math.abs(f.GetHeight() - 320) < 0.5)[0],
      cell: (i) => { const w = window.emu.world; const r = w.uiRect(T.board()); const cs = r.width / 6;
        const c = (i - 1) % 6, row = Math.floor((i - 1) / 6); return [r.left + (c + 0.5) * cs, r.top - (row + 0.5) * cs]; },
      dragTo: (cells, upto) => { const w = window.emu.world; let [x, y] = T.cell(cells[0]); w.mouseMove(x, y); w.mouseDown(x, y);
        for (let k = 1; k < Math.min(cells.length, upto + 1); k++) { const [tx, ty] = T.cell(cells[k]);
          for (let s = 1; s <= 3; s++) { w.mouseMove(x + (tx - x) * s / 3, y + (ty - y) * s / 3); w.advance(16); } x = tx; y = ty; }
        return [x, y]; },
      rect: () => { const e = document.querySelector('[data-name="PuzzlesPeonsFrame"]'); if (!e) return null; const r = e.getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height }; },
      errors: () => window.emu.world.getErrors().map((e) => e.message),
    };
    true`);
  const shot = async (name, waitMs = 250) => {
    await sleep(waitMs);
    const r = await evaluate('T.rect()');
    if (!r) throw new Error('window not in the DOM for ' + name);
    const clip = { x: Math.max(0, r.x - 6), y: Math.max(0, r.y - 6), width: r.width + 12, height: r.height + 12, scale: 1 };
    const res = await send('Page.captureScreenshot', { format: 'png', clip });
    fs.writeFileSync(path.join(OUT, name + '.png'), Buffer.from(res.result.data, 'base64'));
    console.log('shot ' + name);
  };
  const squad = { murloc: 0, kobold: 1, peon: 2 }[STARTER];
  await evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
  await shot('01-starter', 1500);
  await evaluate(`T.clickText('Choose', ${squad}); T.clickText('Recruit them')`);
  await shot('02-reveal', 2600);
  await evaluate(`T.clickText('To the dungeons!')`);
  await shot('03-home', 400);
  await evaluate(`T.clickText('Team')`);
  await shot('04-team', 400);
  await evaluate(`T.lua('local run = PP_START and PP_START(); return 1')`);
  await evaluate(`T.clickText('Dungeons'); T.clickText('Start')`);
  await shot('05-battle-tutorial', 1800);
  const plan = await evaluate(`T.lua(${JSON.stringify(PLAN)})`);
  const cells = plan.split(',').map(Number);
  await evaluate(`T.w().pause && T.w().pause(); window.QA_UP = T.dragTo(${JSON.stringify(cells)}, ${Math.max(1, cells.length - 3)}); true`);
  await shot('06-mid-drag', 50);
  await evaluate(`{ T.dragTo(${JSON.stringify(cells)}, ${cells.length}); const p = T.cell(${cells[cells.length - 1]}); T.w().mouseUp(p[0], p[1]); } true`);
  await shot('07-cascade', 450);
  await shot('08-attacks', 1300);
  await shot('09-enemy-turn', 1800);
  for (let k = 0; k < 3; k++) {
    for (let t = 0; t < 30; t++) { if (await evaluate(`T.lua('return PuzzlesPeonsDB.run ~= nil')`) !== true) break;
      const busy = await evaluate(`(() => { const f = T.board(); return !f; })()`); if (!busy) break; await sleep(200); }
    await sleep(3500);
    const p2 = await evaluate(`T.lua(${JSON.stringify(PLAN)})`);
    if (!p2) break;
    const c2 = p2.split(',').map(Number);
    await evaluate(`{ T.dragTo(${JSON.stringify(c2)}, ${c2.length}); const p = T.cell(${c2[c2.length - 1]}); T.w().mouseUp(p[0], p[1]); } true`);
  }
  await shot('10-later-floor', 5000);
  const errs = await evaluate('T.errors()');
  console.log(JSON.stringify({ out: OUT, errs }));
} finally {
  try { if (ws) ws.close(); } catch { /* ignore */ }
  browser.kill();
}
