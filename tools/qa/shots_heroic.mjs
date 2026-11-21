// Screenshots of the Revision 4 (Heroic dungeons) UI: Home cards, battle header and hint, results.
// supplies line, picker drops, "Works best with"). Same harness as tools/qa/shots_rev2.mjs: headless Edge over the
// DevTools protocol, real mouse events, Lua only to read state and set up profiles or result fixtures.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_heroic.mjs [outDir=_scratch/shots-heroic] [starter=peon]
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-heroic');
const STARTER = process.argv[3] || 'peon';
const PROFILE = path.join(REPO, '_scratch', 'prof-shots_heroic');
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

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ws;
let failed = 0;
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
      rect: () => { const e = document.querySelector('[data-name="PuzzlesPeonsFrame"]'); if (!e) return null; const r = e.getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height }; },
      errors: () => window.emu.world.getErrors().map((e) => e.message),
    };
    true`);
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
  const expect = async (cond, what) => { if (!cond) { failed++; console.log('FAIL ' + what); } };
  const GRAB = `
    local function find(f) local i = 1 while true do local n, v = debug.getupvalue(f, i); if not n then break end; if n == "ns" then return v end; i = i + 1 end end
    local UI = select(2, debug.getupvalue(SlashCmdList.PUZZLESPEONS, 2))
    for k, v in pairs(UI) do if type(v) == "function" then local ns = find(v); if ns then PP_NS = ns; break end end end
    return PP_NS ~= nil`;
  const centerOf = async (expr) => {
    const s = await lua(`local f = ${expr}; local x, y = f:GetCenter(); local sc = f:GetEffectiveScale() / UIParent:GetEffectiveScale(); return string.format("%f,%f", x * sc, y * sc)`);
    return s.split(',').map(Number);
  };
  const hover = async (expr) => { const [x, y] = await centerOf(expr); await evaluate(`T.w().mouseMove(${x}, ${y}); T.w().advance(150); true`); };
  const click = async (expr) => { const [x, y] = await centerOf(expr); await evaluate(`T.w().click(${x}, ${y}); T.w().advance(50); true`); };
  const unhover = () => evaluate('T.w().mouseMove(5, 5); T.w().advance(50); true');
  // See shots_rev2.mjs: a static region that comes back exactly where it was stays display:none in the DOM.
  const repaint = (name) => lua(`PP_NUDGE = (rawget(_G, "PP_NUDGE") == 0.99) and 1 or 0.99
    for _, r in ipairs({ PP_SCREEN.${name}:GetRegions() }) do r:SetAlpha(PP_NUDGE) end return 1`);
  const SCREENS = `
    PP_SCREEN = rawget(_G, "PP_SCREEN") or {}
    PP_SCREEN_SEEN = rawget(_G, "PP_SCREEN_SEEN") or {}
    local function grab(name)
      PP_NS.UI.Show(name)
      for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do
        if c:IsShown() and (c.Refresh or c.Present) and not PP_SCREEN_SEEN[c] then PP_SCREEN_SEEN[c] = true; PP_SCREEN[name] = c end
      end
    end
    grab("home"); grab("team")
    PP_NS.UI.Show("home")
    return PP_SCREEN.home ~= nil and PP_SCREEN.team ~= nil`;
  const goHome = async () => { await evaluate(`T.clickText('Dungeons')`); await sleep(150); await repaint('home'); };

  const squad = { murloc: 0, kobold: 1, peon: 2 }[STARTER];
  await evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
  await sleep(1500);
  await evaluate(`T.clickText('Choose', ${squad}); T.clickText('Recruit them')`);
  await sleep(2600);
  await evaluate(`T.clickText('To the dungeons!')`);
  await sleep(400);
  await expect(await lua(GRAB), 'namespace grabbed');
  await expect(await lua(SCREENS), 'screen frames found');
  const H = 'PP_SCREEN.home';
  const BS = 'PP_NS.Screens.battle._state()';

  // A collected team: Elwynn and the Deadmines cleared (Heroic open), Westfall unlocked but not cleared.
  await lua(`local ns = PP_NS; local p = ns.db.profile
    p.dungeons.elwynn = { unlocked = true, clears = 6, best = 9 }
    p.dungeons.westfall = { unlocked = true, clears = 0 }
    p.dungeons.deadmines = { unlocked = true, clears = 2, best = 15 }
    p.medals = { elwynn = { cleared = true, swift = true }, deadmines = { cleared = true } }
    p.gold = 640
    for _, e in pairs(p.collection) do e.level = 12 end
    local function give(key, level) local uid = ns.Profile.addCreature(p, key, 0); p.collection[uid].level = level; return uid end
    PP_HOGGER = give("hogger", 12)
    -- Pinned run seeds (the UI passes time(), which differs between runs): the same boards every time, so the
    -- fixed drags below always find matches and Blight falls in.
    if not PP_SEEDED then
      PP_SEEDED, PP_SEED = true, 4242
      local orig = ns.Game.startRun
      ns.Game.startRun = function(db, key, seed, ...) PP_SEED = PP_SEED + 1; return orig(db, key, PP_SEED, ...) end
    end
    p.tutorial.helperHint = true; p.tutorial.drag = true
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target" }) do p.tutorial[k] = true end
    ns.Game.setTeamSlot(ns.db, p.activeTeam, 5, PP_HOGGER)
    ns.UI.Refresh(); return 1`);
  await goHome();
  const cell = async (key) => lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  await shot('h-01-home-normal-with-toggles', 250);

  // Locked Heroic: only a tooltip line (Westfall has no Cleared medal).
  await hover(`${H}.list.cells[${await cell('westfall')}]`);
  await shot('h-02-home-locked-heroic-tooltip', 200, 340);
  await unhover();

  // Heroic faces.
  await click(`${H}.list.cells[${await cell('elwynn')}].mode.halves[2]`);
  await click(`${H}.list.cells[${await cell('deadmines')}].mode.halves[2]`);
  await unhover();
  await repaint('home');
  await shot('h-03-home-heroic-cards', 250);
  await hover(`${H}.list.cells[${await cell('deadmines')}].mode.halves[2]`);
  await shot('h-04-home-heroic-toggle-tooltip', 200, 340);
  await hover(`${H}.list.cells[${await cell('elwynn')}]`);
  await shot('h-05-home-heroic-card-tooltip', 200, 340);
  await hover(`${H}.list.cells[${await cell('elwynn')}].medals[4]`);
  await shot('h-06-home-heroic-medal-tooltip', 200, 340);
  await unhover();

  // Battle: Elwynn Heroic. The header tag and the one-time hint.
  await click(`${H}.list.cells[${await cell('elwynn')}].start`);
  await sleep(1800);
  await expect(await lua('return PP_NS.db.run ~= nil and PP_NS.db.run.heroic == true'), 'a Heroic run started from the card');
  await shot('h-07-battle-heroic-header-and-hint', 300);
  await hover(`${BS}.modTip`);
  await shot('h-08-battle-heroic-header-tooltip', 200, 340);
  await unhover();

  // A few real drags until Blight has fallen in.
  const cellXY = async (i) => {
    const s = await lua(`local f = ${BS}.view.frame; local sc = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
      local l, t, w, h = f:GetLeft() * sc, f:GetTop() * sc, f:GetWidth() * sc, f:GetHeight() * sc
      local col, row = (${i} - 1) % 6, math.floor((${i} - 1) / 6)
      return string.format("%f,%f", l + (col + 0.5) * w / 6, t - (row + 0.5) * h / 5)`);
    return s.split(',').map(Number);
  };
  const drag = async (cells) => {
    const [x0, y0] = await cellXY(cells[0]);
    await evaluate(`T.w().mouseMove(${x0}, ${y0}); T.w().mouseDown(${x0}, ${y0}); T.w().advance(30); true`);
    for (const c of cells.slice(1)) {
      const [x, y] = await cellXY(c);
      await evaluate(`T.w().mouseMove(${x}, ${y}); T.w().advance(40); true`);
    }
    const [x1, y1] = await cellXY(cells[cells.length - 1]);
    await evaluate(`T.w().mouseUp(${x1}, ${y1}); T.w().advance(30); true`);
  };
  const paths = [[13, 14, 15, 16, 17, 18], [1, 7, 13, 19, 25], [30, 24, 18, 12, 6], [8, 9, 10, 11, 17, 23], [26, 20, 14, 8, 2], [5, 4, 3, 2, 1, 7]];
  let blight = false;
  for (let k = 0; k < 40 && !blight; k++) {
    if (!(await lua('return PP_NS.db.run ~= nil'))) break;
    await drag(paths[k % paths.length]);
    await sleep(3200);
    blight = await lua('local r = PP_NS.db.run; if not r then return false end for i = 1, 30 do if r.board.cells[i] == "blight" then return true end end return false');
  }
  await expect(blight, 'Blight fell in during the Elwynn Heroic run');
  await unhover();
  await shot('h-09-battle-heroic-blight-fell-in', 600);

  // Home with the Heroic run in progress.
  if (await lua('return PP_NS.db.run ~= nil')) {
    await evaluate(`T.clickText('Menu')`);
    await sleep(300);
    await goHome();
    await shot('h-10-home-heroic-run-in-progress', 250);
    await lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    await sleep(200);
  } else {
    await lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
  }

  // The Deadmines Heroic: the fog (a shorter timer) and the header.
  await goHome();
  await lua(`${H}.list:EnsureVisible(3); return 1`);
  await repaint('home');
  await click(`${H}.list.cells[${await cell('deadmines')}].start`);
  await sleep(1800);
  await expect(await lua('return PP_NS.db.run ~= nil and PP_NS.db.run.dungeon == "deadmines" and PP_NS.db.run.heroic == true'), 'the Deadmines Heroic run started');
  console.log('  fog: move time ' + await lua(`return ${BS}.view.moveTime`) + ' s (core says ' + await lua('return PP_NS.Game.moveTime(PP_NS.db)') + ')');
  await shot('h-11-battle-deadmines-heroic', 300);
  await lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');

  // Results (fixtures in the core's shape).
  const result = (extra) => `local ns = PP_NS; local p = ns.db.profile
    local team = p.teams[p.activeTeam]
    PP_FIXTURE_N = (rawget(_G, "PP_FIXTURE_N") or 900) + 1
    local r = { result = "victory", runId = "r" .. PP_FIXTURE_N, dungeon = "elwynn", floor = 4, floors = 4, turns = 9,
      hp = 1420, maxHp = 2533, xp = 270, gold = 127, firstClear = false, levelUps = {}, recruits = {}, items = {},
      recap = { bestCombo = 6, totalDamage = 21495, bestHit = 4120, lowestHp = 880,
        mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 9179 },
        lastHit = { enemy = "Hogger", text = "Savage Maul", amount = 540, floor = 4, boss = true } },
      camp = { xp = 81, count = 2, levelUps = {} }, medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} } }
    ${extra}
    ns.db.lastResult = r
    ns.UI.Show("results"); return 1`;
  const present = async (name, extra) => {
    await lua(result(extra));
    await sleep(300);
    await lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Present then PP_SCREEN.results = c end end
      PP_SCREEN.results.timeline:Finish(); return 1`);
    await unhover();
    const room = await lua('return PP_SCREEN.results.layout.room');
    console.log(`  ${name}: room above the buttons ${room} px`);
    await expect(room >= 0, `${name}: the sections fit (room ${room})`);
    await shot(name, 250);
  };
  const leave = async () => { await click('PP_SCREEN.results.continue'); await sleep(300); };
  await lua('PP_NS.Game.setContract(PP_NS.db, "kobold_miner"); return 1');
  await present('h-12-results-heroic-victory', `
    r.heroic = true
    r.medals = { { id = "heroic", name = "Heroic", gold = 150, dungeon = "elwynn", heroic = true } }
    r.medalsMissed = { { id = "restricted", name = "Restricted", desc = "No Fire creatures (main or sub attribute, helper included)", need = "No Fire creatures", got = { "Kobold Geomancer" }, met = false } }
    r.contract = { key = "kobold_miner", progress = 3, need = 3, gained = 3, completed = false }
    local a = ns.Profile.recruit(p, "hogger", r.runId); a.key = "hogger"
    r.recruits = { a }`);
  await hover('PP_SCREEN.results.badge');
  await shot('h-13-results-heroic-badge-tooltip', 200, 340);
  await hover('PP_SCREEN.results.multTip');
  await shot('h-14-results-heroic-mult-tooltip', 200, 340);
  await leave();
  await present('h-15-results-heroic-defeat', `
    r.heroic = true; r.result = "defeat"; r.dungeon = "deadmines"; r.floor = 6; r.floors = 6; r.turns = 17; r.hp = 0
    r.xp = 412; r.gold = 150
    r.recap.cause = "comboShield"; r.recap.causeInfo = { enemy = "Edwin VanCleef", key = "edwin_vancleef", turns = 3, combos = 5 }
    r.recap.lastHit = { enemy = "Edwin VanCleef", text = "Blade Flurry", amount = 840, floor = 6, boss = true }
    r.medalsMissed = {
      { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 17, met = false },
      { id = "heroic", name = "Heroic", desc = "Win the Heroic version", met = false } }
    r.lostDrops = { "black_whelp" }`);
  await leave();
  // A normal clear that earns the Cleared medal: Heroic opens.
  await lua('local p = PP_NS.db.profile; p.medals.westfall = { cleared = true }; return 1');
  await present('h-16-results-normal-clear-opens-heroic', `
    r.dungeon = "westfall"; r.floor = 5; r.floors = 5; r.turns = 14; r.firstClear = true; r.xp = 620; r.gold = 310
    r.unlocked = nil
    r.medals = { { id = "cleared", name = "Cleared", gold = 100, dungeon = "westfall" } }
    r.medalsMissed = { { id = "swift", name = "Swift", desc = "Win in 12 turns or fewer", need = 12, got = 14, met = false } }`);
  await leave();
  const errs = await evaluate('T.errors()');
  if (errs.length) failed++;
  console.log(JSON.stringify({ out: OUT, errs, failed }));
} finally {
  try { if (ws) ws.close(); } catch { /* ignore */ }
  browser.kill();
}
process.exit(failed ? 1 : 0);
