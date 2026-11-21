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
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots_team');
const STARTER = process.argv[3] || 'murloc';
const PROFILE = path.join(REPO, '_scratch', 'edge-profile-team');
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
  await evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
  await sleep(300);
  await evaluate(`T.clickText('Choose', 1); T.clickText('Recruit them')`);
  await adv(5000);
  await evaluate(`T.clickText('To the dungeons!')`);
  await adv(1000);
  await evaluate(`T.clickText('Start')`);
  await adv(2000);
  if (!await lua(GRAB)) throw new Error('namespace unavailable');
  await lua(`local r = PuzzlesPeonsDB.run
    local uid = PP_NS.Profile.addCreature(PuzzlesPeonsDB.profile, "hogger", 15)
    r.team[5] = PP_NS.Run.member(PuzzlesPeonsDB.profile.collection[uid]); r.team[5].helper = true
    PP_TEAM_ORIG = PP_NS.Util.deepCopy(r.team)
    r.maxHp, r.rcv = PP_NS.Run.teamTotals(r.team); r.hp = r.maxHp
    r.enemies = {r.enemies[1]}; local e = r.enemies[1]
    e.hp, e.maxHp, e.atk, e.endure = 999999, 999999, 0, nil
    r.tutorial = nil; PuzzlesPeonsDB.profile.tutorial.drag = true
    return true`);
  for (const [name, action] of [['skillDelay','skill_drain'], ['leaderSwap','scramble_leader'], ['atkDown','weaken_team'], ['rcvDown','wither_team'], ['attributeChange','shadow_team']]) {
    await lua(`local r = PuzzlesPeonsDB.run; r.team = PP_NS.Util.deepCopy(PP_TEAM_ORIG); r.status = {buffs={}}
      r.maxHp, r.rcv = PP_NS.Run.teamTotals(r.team); r.hp = r.maxHp
      local e = r.enemies[1]; e.override = "${action}"; e.cd = 1
      e.intent = PP_NS.Combat.makeIntent(r,e,PP_NS.RNG.new(9))
      r.board = PP_NS.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
      PP_NS.Screens.battle._sync(false); return true`);
    await shot(name + '-intent', 100);
    await evaluate(`{ const cells = [28,27]; T.dragTo(cells, cells.length); const p = T.cell(27); T.w().mouseUp(p[0],p[1]); } true`);
    await adv(18000);
    await shot(name, 300);
  }
  const errs = await evaluate('T.errors()');
  if (errs.length) throw new Error(JSON.stringify(errs));
  console.log(JSON.stringify({out:OUT, errs}));
} finally {
  try { if (ws) ws.close(); } catch { /* ignore */ }
  browser.kill();
}
