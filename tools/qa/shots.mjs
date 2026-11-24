// Screenshots of the addon as the emulator's browser renderer draws it, driven over the DevTools protocol in a
// headless Edge/Chrome: starter, home, team, battle tutorial, then (page clock paused and stepped) mid-drag, cascade,
// combo totals, hits, idle, a fixture with every status chip / boss / lethal intent / READY, tooltips, a later floor.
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
  // shot(name, waitMs, pad): pad > 6 widens the clip sideways (tooltips sit beside the window).
  const shot = async (name, waitMs = 250, pad = 6) => {
    await sleep(waitMs);
    const r = await evaluate('T.rect()');
    if (!r) throw new Error('window not in the DOM for ' + name);
    const clip = { x: Math.max(0, r.x - pad), y: Math.max(0, r.y - 6), width: r.width + 2 * pad, height: r.height + 12, scale: 1 };
    const res = await send('Page.captureScreenshot', { format: 'png', clip });
    fs.writeFileSync(path.join(OUT, name + '.png'), Buffer.from(res.result.data, 'base64'));
    console.log('shot ' + name);
  };
  const lua = (c) => evaluate(`T.lua(${JSON.stringify(c)})`);
  // The page's clock: paused, it only moves with adv(ms), so battle frames are exact whatever the pacing.
  const setPaused = (on) => evaluate(`(() => { const b = document.getElementById('pause'); const isOn = b.classList.contains('on'); if (isOn !== ${on}) b.click(); return true; })()`);
  const adv = async (ms) => { await evaluate(`T.w().advance(${ms}); true`); await sleep(60); };
  const advUntil = async (cond, maxMs = 4000, step = 50) => {
    for (let t = 0; t < maxMs; t += step) { if (await lua(cond)) return t; await adv(step); }
    return maxMs;
  };
  // The addon namespace is private: borrow it from the slash handler's upvalues (debug library, page only).
  const GRAB = `
    local function find(f) local i = 1 while true do local n, v = debug.getupvalue(f, i); if not n then break end; if n == "ns" then return v end; i = i + 1 end end
    local UI = select(2, debug.getupvalue(SlashCmdList.PUZZLESPEONS, 2))
    for k, v in pairs(UI) do if type(v) == "function" then local ns = find(v); if ns then PP_NS = ns; break end end end
    return PP_NS ~= nil`;
  const centerOf = async (expr) => {
    const s = await lua(`local f = ${expr}; local x, y = f:GetCenter(); local sc = f:GetEffectiveScale() / UIParent:GetEffectiveScale(); return string.format("%f,%f", x * sc, y * sc)`);
    return s.split(',').map(Number);
  };
  const squad = { murloc: 0, kobold: 1, peon: 2 }[STARTER];
  await evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
  await shot('01-starter', 1500);
  await evaluate(`T.clickText('Choose', ${squad}); T.clickText('Recruit them')`);
  await shot('02-reveal', 2600);
  await evaluate(`T.clickText('To the dungeons!')`);
  // #73: the first Home of the day opens the Innkeeper's Ledger; these shots are about the rest, so its page closes.
  await sleep(1200);
  await evaluate(`T.clickText('Continue'); true`);   // skips the stamp if it still plays
  await sleep(300);
  await evaluate(`T.clickText('Continue'); true`);   // closes the page
  await shot('03-home', 400);
  await evaluate(`T.clickText('Team')`);
  await shot('04-team', 400);
  await evaluate(`T.clickText('Dungeons'); T.clickText('Start')`);
  await shot('05-battle-tutorial', 1800);
  const grabbed = await lua(GRAB);
  const plan = await evaluate(`T.lua(${JSON.stringify(PLAN)})`);
  const cells = plan.split(',').map(Number);
  await setPaused(true);
  await evaluate(`window.QA_UP = T.dragTo(${JSON.stringify(cells)}, ${Math.max(1, cells.length - 3)}); true`);
  await shot('06-mid-drag', 80);
  await evaluate(`{ T.dragTo(${JSON.stringify(cells)}, ${cells.length}); const p = T.cell(${cells[cells.length - 1]}); T.w().mouseUp(p[0], p[1]); } true`);
  await adv(260);
  await shot('07-cascade', 0);
  if (grabbed) {
    // Board done -> combo banner and the cards' real totals; then the hits land.
    await advUntil('local S = PP_NS.Screens.battle._state(); return not S.view:IsAnimating()');
    await adv(80);
    await shot('08-combo-totals', 0);
    await adv(370);
    await shot('09-hits', 0);
    await advUntil('local S = PP_NS.Screens.battle._state(); return not S.busy', 4000);
    await shot('10-idle-after-move', 0);
    // Fixture: three attackers on one enemy (WEAK!, RESIST, a killing hit with overkill), presented through the
    // real screen; the committed run is untouched and re-synced afterwards.
    await lua(`local ns = PP_NS; local run = ns.db.run; local e = run.enemies[1]; local hp = e.hp
      ns.Screens.battle._present({
        { type = "comboTotal", combos = 3, mult = 1.5 },
        { type = "attack", slot = 1, attr = "frost", raw = 300, targets = { { enemy = 1, amount = math.floor(hp * 0.4), hp = hp - math.floor(hp * 0.4), mult = "strong" } } },
        { type = "attack", slot = 2, attr = "fire", raw = 200, targets = { { enemy = 1, amount = math.floor(hp * 0.2), hp = hp - math.floor(hp * 0.6), mult = "weak" } } },
        { type = "attack", slot = 3, attr = "nature", raw = 400, targets = { { enemy = 1, amount = hp - math.floor(hp * 0.6), hp = 0, killed = true, overkill = 120 } } },
      }); return 1`);
    await adv(470);
    await shot('09b-hits-three-attackers', 0);
    await advUntil('local S = PP_NS.Screens.battle._state(); return not S.busy', 4000);
    await adv(600);
    // Fixture: every status chip, a boss with four statuses, a lethal intent, READY and Bound cards, a hint.
    await lua(`local ns = PP_NS; local run = ns.db.run
      run.tutorial = nil
      run.status = { buffs = { { attr = "frost", atkMult = 1.5, turns = 2 } }, poison = { dmg = 30, turns = 2 },
        shield = { reduce = 0.4, turns = 3 }, haste = { seconds = 1, turns = 2 }, moveBonus = { seconds = 1, turns = 1 } }
      local e = run.enemies[1]; e.boss = true; e.cd = 1
      e.status = { shield = { reduce = 0.5, turns = 2 }, absorb = { attr = "fire", turns = 3 }, comboShield = { combos = 3, turns = 2 }, enraged = true }
      e.intent = { key = "x", action = "attack", text = "Cleave", amount = 120, hits = 2 }
      run.hp = 150
      if run.team[2] then run.team[2].cd = 0; run.team[2].bound = 0 end
      if run.team[3] then run.team[3].bound = 2 end
      ns.db.profile.tutorial.target = false
      ns.db.profile.tutorial.active = true
      ns.Screens.battle._sync(false); return 1`);
    await adv(400);
    await shot('11-statuses-boss-lethal-ready', 0);
    const [sx, sy] = await centerOf('PP_NS.Screens.battle._state().slots[1].model.frame');
    await evaluate(`T.w().mouseMove(${sx}, ${sy}); T.w().advance(150); true`);
    await shot('12-enemy-tooltip', 120, 340);
    const [cx, cy] = await centerOf('PP_NS.Screens.battle._state().cards[2]');
    await evaluate(`T.w().mouseMove(${cx}, ${cy}); T.w().advance(150); true`);
    await shot('13-card-tooltip', 120, 340);
    await evaluate(`T.w().mouseMove(5, 5); T.w().advance(50); true`);
    await lua(`PP_NS.db.run.hp = PP_NS.db.run.maxHp; PP_NS.db.run.status = { buffs = {} }; PP_NS.Screens.battle._sync(false); return 1`);
  }
  await setPaused(false);
  for (let k = 0; k < 3; k++) {
    for (let t = 0; t < 30; t++) { if (await evaluate(`T.lua('return PuzzlesPeonsDB.run ~= nil')`) !== true) break;
      const busy = await evaluate(`(() => { const f = T.board(); return !f; })()`); if (!busy) break; await sleep(200); }
    await sleep(2500);
    const p2 = await evaluate(`T.lua(${JSON.stringify(PLAN)})`);
    if (!p2) break;
    const c2 = p2.split(',').map(Number);
    await evaluate(`{ T.dragTo(${JSON.stringify(c2)}, ${c2.length}); const p = T.cell(${c2[c2.length - 1]}); T.w().mouseUp(p[0], p[1]); } true`);
  }
  await shot('14-later-floor', 3500);
  const errs = await evaluate('T.errors()');
  console.log(JSON.stringify({ out: OUT, errs }));
} finally {
  try { if (ws) ws.close(); } catch { /* ignore */ }
  browser.kill();
}
