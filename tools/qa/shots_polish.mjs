// Screenshots of the second-playtest polish (dungeon card tooltip, out-of-stock supplies, Bring refusals, named
// recruits and defeat tips on Results). Same harness as tools/qa/shots_rev2.mjs: headless Edge over the
// DevTools protocol, real mouse events, Lua only to read state and set up profiles or result fixtures.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_polish.mjs [outDir=_scratch/shots-polish] [starter=peon]
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-polish');
const STARTER = process.argv[3] || 'peon';
const PROFILE = path.join(REPO, '_scratch', 'prof-shots_polish');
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
  const H = 'PP_SCREEN.home', TM = 'PP_SCREEN.team';

  // Mid game: Deadmines unlocked, a team at level 5 so the card warns.
  await lua(`local ns = PP_NS; local p = ns.db.profile
    p.dungeons.elwynn = { unlocked = true, clears = 4, best = 14 }
    p.dungeons.westfall = { unlocked = true, clears = 1, best = 17 }
    p.dungeons.deadmines = { unlocked = true, clears = 0 }
    p.medals = { elwynn = { cleared = true }, westfall = { cleared = true, swift = true } }
    p.gold = 500
    for _, e in pairs(p.collection) do e.level = 5 end
    local function give(key, level) local uid = ns.Profile.addCreature(p, key, 0); p.collection[uid].level = level; return uid end
    PP_HOGGER = give("hogger", 6); PP_BEAR = give("young_forest_bear", 6)
    p.tutorial.helperHint = nil; p.tutorial.drag = true
    ns.Game.setTeamSlot(ns.db, p.activeTeam, 5, PP_HOGGER)
    p.bag = { minor_healing_potion = 1, frost_oil = 1 }
    p.loadout = { "minor_healing_potion", "elixir_of_the_mongoose" }
    ns.UI.Refresh(); return 1`);
  await goHome();

  // 1. Dungeon card warning (tooltip) for the Deadmines.
  const mines = await lua(`for i, c in ipairs(${H}.list.cells) do if c.key == "deadmines" then return i end end return 0`);
  await lua(`${H}.list:ScrollTo(${mines} - 2); return 1`);
  await sleep(150);
  await repaint('home');
  const mi = await lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "deadmines" then return i end end return 0`);
  await hover(`${H}.list.cells[${mi}]`);
  await shot('p-01-dungeon-card-tooltip', 200, 340);
  await unhover();

  // 2. Supplies shop with an out-of-stock slot, Bring ready for Frost Oil.
  await evaluate(`T.clickText('Supplies')`);
  await sleep(200);
  await shot('p-02-supplies-out-of-stock', 250);
  await click(`${H}.shop.list.cells[5].bring`);
  await unhover();
  await shot('p-03-supplies-after-bring-replaced', 250);
  await click(`${H}.shop.list.cells[3].bring`);
  await unhover();
  await shot('p-04-supplies-refusals-on-buttons', 250);
  await evaluate(`T.clickText('Done')`);

  // 3. Results.
  const result = (extra) => `local ns = PP_NS; local p = ns.db.profile
    local team = p.teams[p.activeTeam]
    PP_FIXTURE_N = (rawget(_G, "PP_FIXTURE_N") or 900) + 1
    local r = { result = "defeat", runId = "r" .. PP_FIXTURE_N, dungeon = "deadmines", floor = 6, floors = 6, turns = 15,
      hp = 0, maxHp = 2533, xp = 110, gold = 60, firstClear = false, levelUps = {}, recruits = {}, items = {},
      recap = { bestCombo = 4, totalDamage = 9495, bestHit = 2120, lowestHp = 0,
        mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 3179 },
        lastHit = { enemy = "Edwin VanCleef", text = "Blade Flurry", amount = 840, floor = 6, boss = true } },
      camp = { xp = 33, count = 2, levelUps = {} }, medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} } }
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
  await present('p-05-results-named-recruits', `
    r.result = "victory"; r.hp = 926; r.maxHp = 1720; r.xp = 1260; r.gold = 890; r.firstClear = true; r.turns = 21
    r.items = { "vancleef_bandana" }
    local rec = ns.Profile.recruit(p, "kobold_miner", r.runId)
    local a = ns.Profile.recruit(p, "hogger", r.runId); a.key = "hogger"
    local b = ns.Profile.recruit(p, "rhahkzor", r.runId); b.key = "rhahkzor"
    local c = ns.Profile.recruit(p, "edwin_vancleef", r.runId); c.key = "edwin_vancleef"
    r.recruits = { a, b, c }
    r.contract = { key = "kobold_miner", progress = 3, need = 3, gained = 1, completed = true, recruit = rec }
    p.contract = nil
    r.medals = { { id = "cleared", name = "Cleared", gold = 150, dungeon = "deadmines" } }
    r.supplies = { used = { "minor_healing_potion" }, returned = {} }`);
  await hover('PP_SCREEN.results.recruits[2].card');
  await shot('p-05b-results-recruit-tooltip', 150, 340);
  await leave();
  // Defeat with an unused potion and a shield the team owns.
  await lua(`local p = PP_NS.db.profile; local t = p.teams[p.activeTeam]; PP_NS.Game.setTeamSlot(PP_NS.db, p.activeTeam, 2, PP_BEAR); return 1`);
  await present('p-06-results-defeat-potion-and-shield', `
    r.recap.cause = "bigHit"; r.recap.causeInfo = { enemy = "Foe Reaper 4000", key = "foe_reaper", text = "Thresh", amount = 625, pct = 0.25 }
    r.dungeon = "westfall"; r.floor = 5; r.floors = 5
    r.recap.lastHit = { enemy = "Foe Reaper 4000", text = "Thresh", amount = 625, floor = 5, boss = true }
    r.maxHp = 2533
    r.supplies = { used = {}, returned = { "minor_healing_potion" } }`);
  await leave();
  await present('p-07-results-defeat-attrition-potion', `
    r.recap.cause = "attrition"; r.recap.causeInfo = {}
    r.recap.lastHit = { enemy = "Defias Henchman", text = "attack", amount = 180, floor = 5 }
    r.supplies = { used = {}, returned = { "minor_healing_potion", "frost_oil" } }`);
  await leave();
  const errs = await evaluate('T.errors()');
  if (errs.length) failed++;
  console.log(JSON.stringify({ out: OUT, errs, failed }));
} finally {
  try { if (ws) ws.close(); } catch { /* ignore */ }
  browser.kill();
}
process.exit(failed ? 1 : 0);
