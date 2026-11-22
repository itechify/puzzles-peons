// Screenshots of the guild helpers (#39) as the emulator's browser renderer draws them, over the DevTools protocol in a
// headless Edge/Chrome: Home's slot-5 card offering helpers, the Guild helpers panel (three rows, one with a long name),
// the panel after a Borrow, the card as "Guild helper" with its tooltip, the battle card tooltip of a borrowed member, and
// the results title naming the helper. Helpers arrive as injected CHAT_MSG_ADDON messages (world.receiveAddonMessage).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_helpers.mjs [outDir=_scratch/shots_helpers]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots_helpers');
const PROFILE = path.join(REPO, '_scratch', 'edge-profile-helpers');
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
      drag: (cells) => { const w = window.emu.world; let [x, y] = T.cell(cells[0]); w.mouseMove(x, y); w.mouseDown(x, y); w.advance(16);
        for (let k = 1; k < cells.length; k++) { const [tx, ty] = T.cell(cells[k]);
          for (let s = 1; s <= 3; s++) { w.mouseMove(x + (tx - x) * s / 3, y + (ty - y) * s / 3); w.advance(16); } x = tx; y = ty; }
        w.mouseUp(x, y); w.advance(16); return true; },
      rect: () => { const e = document.querySelector('[data-name="PuzzlesPeonsFrame"]'); if (!e) return null; const r = e.getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height }; },
      errors: () => window.emu.world.getErrors().map((e) => e.message),
      inject: (text, sender) => { const w = window.emu.world; w.receiveAddonMessage([...w.addonPrefixes][0] || 'PzlPeons', text, 'GUILD', sender); w.advance(1100); return true; },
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
  const setPaused = (on) => evaluate(`(() => { const b = document.getElementById('pause'); const isOn = b.classList.contains('on'); if (isOn !== ${on}) b.click(); return true; })()`);
  const adv = async (ms) => { await evaluate(`T.w().advance(${ms}); true`); await sleep(60); };
  const advUntil = async (cond, maxMs = 6000, step = 50) => {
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
  const click = async (expr) => { const [x, y] = await centerOf(expr); await evaluate(`T.w().click(${x}, ${y}); true`); await adv(50); };
  const hover = async (expr) => { const [x, y] = await centerOf(expr); await evaluate(`T.w().mouseMove(${x}, ${y}); true`); await adv(100); };
  const unhover = async () => { await evaluate('T.w().mouseMove(2, 2); true'); await adv(50); };

  await setPaused(true);
  await evaluate(`T.w().runSlash('/pp'); true`); await adv(300);
  if (!(await lua(GRAB))) throw new Error('could not reach the addon namespace');
  // A murloc player past the tutorial, with a creature of her own in slot 5.
  await evaluate(`T.clickText('Choose', 0)`); await adv(100);
  await evaluate(`T.clickText('Recruit them')`); await adv(3000);
  await evaluate(`T.clickText('To the dungeons!')`); await adv(300);
  await lua(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true
    local uid = PP_NS.Profile.addCreature(p, "black_whelp", 0); p.collection[uid].level = 3
    p.teams[p.activeTeam][5] = uid
    return 1`);
  // Three guildmates share helpers (raw injected records; the client would deliver them as CHAT_MSG_ADDON).
  const longKey = await lua('local best, len = nil, 0 for k, c in pairs(PP_NS.Creatures) do if not c.retired and #c.name > len then best, len = k, #c.name end end return best');
  await evaluate(`T.inject('H:1:black_whelp:9:1:', 'Gromm Stonebreaker')`);
  await evaluate(`T.inject('H:1:${longKey}:20:0:', 'Verylongfirstname Verylongsurnamehere')`);
  await evaluate(`T.inject('H:1:hogger:12:0:', 'Zug Zug')`);
  await adv(600);
  await evaluate(`T.clickText('Dungeons')`); await adv(300);
  // The home frame: the content child that owns the team panel.
  const homeExpr = `(function() local f = PP_NS.UI.frame.content; for _, c in ipairs({ f:GetChildren() }) do if c.team and c.team.cards then return c end end end)()`;
  await lua(`HOMEF = ${homeExpr}; return HOMEF ~= nil`);
  await shot('01_home_helpers_on_offer');
  await hover('HOMEF.team.cards[5]');
  await shot('02_home_slot5_tooltip', 250, 220);
  await unhover();
  await click('HOMEF.team.cards[5]');
  await shot('03_panel_three_helpers');
  await hover('HOMEF.helpers.list.cells[1]');
  await shot('04_panel_row_tooltip', 250, 220);
  await unhover();
  // Borrow Gromm's whelp.
  const grommRow = await lua('for i, c in ipairs(HOMEF.helpers.list.cells) do if c:IsVisible() and c.helper and c.helper.from == "Gromm Stonebreaker" then return i end end return 1');
  await click(`HOMEF.helpers.list.cells[${grommRow}].borrow`);
  await shot('05_panel_borrowed');
  await click('HOMEF.helpers.done');
  await shot('06_home_guild_helper');
  await hover('HOMEF.team.cards[5]');
  await shot('07_home_guild_helper_tooltip', 250, 220);
  await unhover();
  // The run: the borrowed whelp in slot 5, its tooltip, then play to the results.
  await evaluate(`T.clickText('Start', 0)`); await adv(1500);
  if (!(await lua('return PuzzlesPeonsDB.run ~= nil'))) throw new Error('the run did not start from the Start button');
  await advUntil('local S = PP_NS.Screens.battle._state(); return S and not S.busy', 8000);
  await hover('PP_NS.Screens.battle._state().cards[5]');
  await shot('08_battle_borrowed_tooltip', 250, 220);
  await unhover();
  for (let i = 0; i < 80 && (await lua('return PuzzlesPeonsDB.run ~= nil')); i++) {
    await advUntil('local S = PP_NS.Screens.battle._state(); return S and not S.busy and not S.view:IsDragging() and not S.view:IsAnimating()', 15000, 100);
    if (!(await lua('return PuzzlesPeonsDB.run ~= nil'))) break;
    const plan = await lua(PLAN);
    if (!plan) break;
    await evaluate(`T.drag([${plan}])`);
  }
  await adv(3000);
  await advUntil('return PP_NS.UI.current == "results"', 8000);
  // Skip the reveal with clicks, then the team rows show their title.
  for (let k = 0; k < 12; k++) { await evaluate(`(() => { const w = T.w(); w.click(...w.centerOf(w.getFrame('PuzzlesPeonsFrame'))); return true; })()`); await adv(400); }
  await shot('09_results_helper_title');
  // A lost run with the long-named helper: the title's short form.
  for (let k = 0; k < 12 && !(await evaluate(`T.clickText('Continue')`)); k++) await adv(300);
  await adv(600);
  await evaluate(`T.clickText('Dungeons')`); await adv(300);
  await lua(`HOMEF = ${homeExpr}; return HOMEF ~= nil`);
  await click('HOMEF.team.cards[5]');
  const longRow = await lua(`for i, c in ipairs(HOMEF.helpers.list.cells) do if c:IsVisible() and c.helper and c.helper.key == "${longKey}" then return i end end return 2`);
  await click(`HOMEF.helpers.list.cells[${longRow}].borrow`);
  await click('HOMEF.helpers.done');
  await evaluate(`T.clickText('Start', 0)`); await adv(1500);
  await advUntil('local S = PP_NS.Screens.battle._state(); return S and not S.busy', 8000);
  await lua('PuzzlesPeonsDB.run.earned.xp = 100; return 1');
  await evaluate(`T.clickText('Menu')`); await adv(200);
  await evaluate(`T.clickText('Settings')`); await adv(200);
  await evaluate(`T.clickText('Abandon run')`); await adv(200);
  await evaluate(`T.clickText('Abandon')`); await adv(800);
  await advUntil('return PP_NS.UI.current == "results"', 8000);
  for (let k = 0; k < 12; k++) { await evaluate(`(() => { const w = T.w(); w.click(...w.centerOf(w.getFrame('PuzzlesPeonsFrame'))); return true; })()`); await adv(400); }
  await shot('10_results_lost_run_long_name');
  const errs = await evaluate('T.errors()');
  if (errs.length) { console.log('Lua errors:\n' + errs.join('\n')); process.exitCode = 1; }
  console.log(`done: ${OUT}`);
} finally {
  if (ws) ws.close();
  browser.kill();
}
