// Screenshots of the Revision 3 shell UI (Supplies shop, Next line, Team badge, results tips / missed medals /
// supplies line, picker drops, "Works best with"). Same harness as tools/qa/shots_rev2.mjs: headless Edge over the
// DevTools protocol, real mouse events, Lua only to read state and set up profiles or result fixtures.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_shell.mjs [outDir=_scratch/shots-shell] [starter=peon]
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { openDungeonLua } from './shots_harness.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-shell');
const STARTER = process.argv[3] || 'peon';
const PROFILE = path.join(REPO, '_scratch', 'prof-shots_rev3_shell');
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

  // 1. A new save: the Next line names the dungeon, the header has Supplies and two empty slots.
  await shot('r3-01-home-new-save', 300);
  await hover(`${H}.next`);
  await shot('r3-02-home-next-tooltip', 150, 340);
  await click(`${H}.next`);
  await shot('r3-03-home-next-clicked-dungeon', 200);
  await unhover();

  // 2. Mid game: Elwynn and Westfall cleared, gold to spend, some medals, a contract.
  await lua(`local ns = PP_NS; local p = ns.db.profile
    p.dungeons.elwynn = { unlocked = true, clears = 4, best = 14 }
    p.dungeons.westfall = { unlocked = true, clears = 1, best = 17 }
    p.dungeons.deadmines = { unlocked = true, clears = 0 }
    p.medals = { elwynn = { cleared = true }, westfall = { cleared = true, swift = true } }
    p.gold = 1240
    for _, e in pairs(p.collection) do e.level = 9 end
    local function give(key, level, skill) local uid = ns.Profile.addCreature(p, key, 0); p.collection[uid].level = level; p.collection[uid].skill = skill or 0; return uid end
    PP_HOGGER = give("hogger", 6, 1); give("timber_wolf", 3, 2); give("kobold_vermin", 2); give("harvest_golem", 5)
    p.tutorial.helperHint = true; p.tutorial.drag = true
    ns.Game.setTeamSlot(ns.db, p.activeTeam, 5, PP_HOGGER)
    ns.Game.setContract(ns.db, "black_whelp"); p.contract.progress = 1
    ns.UI.Refresh(); return 1`);
  await goHome();
  await shot('r3-04-home-gold-goal', 300);
  await hover(`${H}.wells[1]`);
  await shot('r3-05-home-empty-slot-tooltip', 150, 340);
  await hover(`${H}.list.cells[1]`);
  await shot('r3-06-dungeon-tooltip-medals', 150, 340);
  await unhover();

  // 3. The Supplies shop: opened from the gold goal, buy, bring, tooltips.
  await click(`${H}.next`);
  await sleep(150);
  await expect(await lua(`return ${H}.shop ~= nil and ${H}.shop:IsShown()`), 'the gold goal opens Supplies');
  await shot('r3-07-supplies-empty', 200);
  await hover(`${H}.shop.list.cells[2]`);
  await shot('r3-08-supplies-row-tooltip', 150, 340);
  await click(`${H}.shop.list.cells[1].buy`);
  await unhover();
  await shot('r3-09-supplies-bought-one', 150);
  await click(`${H}.shop.list.cells[1].bring`);
  await click(`${H}.shop.list.cells[5].buy`);
  await click(`${H}.shop.list.cells[5].bring`);
  await click(`${H}.shop.list.cells[3].buy`);
  await unhover();
  await shot('r3-10-supplies-two-packed', 150);
  await hover(`${H}.shop.list.cells[3].bring`);
  await shot('r3-11-supplies-bring-blocked-tooltip', 150, 340);
  await hover(`${H}.shop.slots[1]`);
  await shot('r3-12-supplies-slot-tooltip', 150, 340);
  await unhover();
  await evaluate(`T.clickText('Done')`);
  await sleep(150);
  await repaint('home');
  await shot('r3-13-home-supplies-packed', 300);
  await hover(`${H}.wells[2]`);
  await shot('r3-14-home-packed-slot-tooltip', 150, 340);
  await hover(`${H}.list.cells[3].start`);
  await shot('r3-15-home-start-tooltip-bringing', 150, 340);
  await unhover();

  // 4. The fullest Home: a run in progress, an active contract, the helper hint.
  await lua(`PP_NS.db.profile.tutorial.helperHint = nil; ${openDungeonLua('elwynn')} PP_NS.Game.startRun(PP_NS.db, "elwynn", 5); return 1`);
  await goHome();
  await shot('r3-16-home-fullest', 400);
  await click(`${H}.list.cells[2].start`);
  await unhover();
  await shot('r3-17-home-fullest-message', 100);
  await evaluate(`T.clickText('Supplies')`);
  await shot('r3-18-supplies-during-run', 250);
  await evaluate(`T.clickText('Done')`);
  await lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.db.profile.tutorial.helperHint = true; return 1');
  // 4b. A slot whose supply ran out: it keeps its place and says so.
  await lua('PP_NS.db.profile.bag.frost_oil = nil; return 1');
  await unhover();
  await goHome();
  await shot('r3-18b-home-slot-out-of-stock', 300);
  await evaluate(`T.clickText('Supplies')`);
  await shot('r3-18c-supplies-out-of-stock', 250);
  await hover(`${H}.shop.slots[2]`);
  await shot('r3-18d-supplies-out-of-stock-tooltip', 150, 340);
  await unhover();
  await evaluate(`T.clickText('Done')`);
  await unhover();

  // 5. The picker with its "also drops" line.
  await lua('PP_NS.db.profile.contract = nil; return 1');
  await goHome();
  await evaluate(`T.clickText('Choose a contract')`);
  await sleep(200);
  await shot('r3-19-picker-drops', 200);
  await hover(`${H}.picker.list.cells[3]`);
  await shot('r3-20-picker-drops-tooltip', 150, 340);
  await evaluate('for (let k = 0; k < 10; k++) { T.w().mouseWheel(-1); T.w().advance(30); } true');
  await unhover();
  await shot('r3-21-picker-scrolled', 200);
  await evaluate(`T.clickText('Cancel')`);
  await sleep(100);

  // 6. Team: "Works best with", then the evolve goal, badge, and no "Pick below" after evolving.
  await evaluate(`T.clickText('Team')`);
  await shot('r3-22-team-works-best-with', 400);
  await lua(`local p = PP_NS.db.profile
    local t = p.teams[p.activeTeam]
    for s = 1, 4 do p.collection[t[s]].level = 18 end
    p.collection[PP_HOGGER].level = 17
    for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 2, best = 12 } end
    p.dungeons.deadmines.best = 11
    p.medals = { elwynn = { cleared = true }, westfall = { cleared = true }, deadmines = { cleared = true, swift = true, restricted = true } }
    p.items.vancleef_bandana = 1; p.items.hogger_paw = 1; p.items.foe_reaper_core = 1; p.gold = 3345
    return 1`);
  await goHome();
  await shot('r3-23-home-endgame-evolve-goal', 300);
  await hover('PuzzlesPeonsFrame.nav.buttons.team');
  await shot('r3-24-team-nav-badge-tooltip', 150, 340);
  await click(`${H}.next`);
  await sleep(250);
  await unhover();
  await shot('r3-25-team-from-evolve-goal', 300);
  await click(`${TM}.slots[1]`);
  await shot('r3-26-team-slot-armed', 150);
  await click(`${TM}.detail.evolve`);
  await shot('r3-27-team-evolve-confirm', 200);
  await evaluate(`(() => { const w = T.w(); const hits = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === 'Evolve' && r.parent && r.parent.GetFrameLevel); hits.sort((a, b) => b.parent.GetFrameLevel() - a.parent.GetFrameLevel()); w.click(...w.centerOf(hits[0].parent)); w.advance(100); return true; })()`);
  await unhover();
  await shot('r3-28-team-evolved-no-pick-below', 300);
  await expect((await lua('return PP_SCREEN.team.armed == nil')) === true, 'the slot is disarmed after evolving');
  await goHome();
  await shot('r3-29-home-after-evolve', 300);

  // 7. Results. Fixtures in the core's shape through the real screen.
  const result = (extra) => `local ns = PP_NS; local p = ns.db.profile
    local team = p.teams[p.activeTeam]
    local camp = {}
    for uid, e in pairs(p.collection) do
      local on = false
      for s = 1, 5 do if team[s] == uid then on = true end end
      if not on then camp[#camp + 1] = e end
    end
    table.sort(camp, function(a, b) return a.uid < b.uid end)
    PP_FIXTURE_N = (rawget(_G, "PP_FIXTURE_N") or 900) + 1
    local r = { result = "defeat", runId = "r" .. PP_FIXTURE_N, dungeon = "deadmines", floor = 6, floors = 6, turns = 15,
      hp = 0, maxHp = 2533, xp = 110, gold = 60, firstClear = false, levelUps = {}, recruits = {}, items = {},
      recap = { bestCombo = 4, totalDamage = 9495, bestHit = 2120, lowestHp = 0,
        mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 3179 },
        lastHit = { enemy = "Edwin VanCleef", text = "Blade Flurry", amount = 840, floor = 6, boss = true } },
      camp = { xp = 33, count = #camp, levelUps = {} }, medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} } }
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
    console.log(`  ${name}: room above the buttons ${room} px, compact ${await lua('return PP_SCREEN.results.layout.compact')}, brief ${await lua('return PP_SCREEN.results.layout.brief')}`);
    await expect(room >= 0, `${name}: the sections fit above the buttons (room ${room})`);
    await shot(name, 250);
  };
  const leave = async () => { await click('PP_SCREEN.results.continue'); await sleep(300); };
  await present('r3-30-results-defeat-combo-shield', `
    r.recap.cause = "comboShield"; r.recap.causeInfo = { enemy = "Edwin VanCleef", key = "edwin_vancleef", turns = 4, combos = 4 }
    r.lostDrops = { "riverpaw_brute", "defias_bandit" }
    r.supplies = { used = { "minor_healing_potion" }, returned = { "frost_oil" } }
    r.medalsMissed = { { id = "cleared", name = "Cleared", desc = "Win the dungeon" },
      { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 15, met = false },
      { id = "restricted", name = "Restricted", desc = "No healers: no creature whose active heals (helper included)", need = "No healers", got = {}, met = true } }`);
  await hover('PP_SCREEN.results.missed[1]');
  await shot('r3-30b-results-defeat-medal-tooltip', 150, 340);
  await unhover();
  await hover('PP_SCREEN.results.suppliesBox');
  await shot('r3-31-results-supplies-tooltip', 150, 340);
  await leave();
  await present('r3-32-results-defeat-absorb', `
    r.floor = 4; r.recap.cause = "absorb"; r.recap.causeInfo = { enemy = "Gilnid", key = "gilnid", attr = "fire", turns = 2, amount = 640 }
    r.recap.lastHit = { enemy = "Gilnid", text = "Molten Slag", amount = 520, floor = 4, boss = true }`);
  await leave();
  await present('r3-33-results-defeat-big-hit', `
    r.dungeon = "westfall"; r.floor = 5; r.floors = 5; r.recap.cause = "bigHit"
    r.recap.causeInfo = { enemy = "Foe Reaper 4000", key = "foe_reaper", text = "Harvest", amount = 1250, pct = 0.49 }
    r.recap.lastHit = { enemy = "Foe Reaper 4000", text = "Harvest", amount = 1250, floor = 5, boss = true }
    r.lostDrops = { "riverpaw_brute", "defias_bandit" }`);
  await leave();
  await present('r3-34-results-defeat-poison', `
    r.floor = 3; r.recap.cause = "poison"; r.recap.causeInfo = { amount = 610, ticks = 5 }
    r.recap.lastHit = { enemy = "Defias Poisoner", text = "Envenom", amount = 90, floor = 3 }`);
  await leave();
  await present('r3-35-results-defeat-attrition', `
    r.floor = 5; r.recap.cause = "attrition"; r.recap.causeInfo = {}
    r.recap.lastHit = { enemy = "Defias Henchman", text = "attack", amount = 180, floor = 5 }`);
  await leave();
  // Under level: the level note replaces the supply sentence.
  await lua('for _, e in pairs(PP_NS.db.profile.collection) do e.pp_keep = e.level; e.level = math.min(e.level, 6) end return 1');
  await present('r3-36-results-defeat-big-hit-under-level', `
    r.recap.cause = "bigHit"; r.recap.causeInfo = { enemy = "Edwin VanCleef", key = "edwin_vancleef", text = "Blade Flurry", amount = 840, pct = 0.62 }`);
  await leave();
  await lua('for _, e in pairs(PP_NS.db.profile.collection) do e.level = e.pp_keep or e.level; e.pp_keep = nil end return 1');
  // A win with medals still to earn.
  await present('r3-37-results-win-medals-missed', `
    r.result = "victory"; r.dungeon = "westfall"; r.floor = 5; r.floors = 5; r.turns = 13; r.hp = 1804; r.xp = 420; r.gold = 310
    r.camp = { xp = 126, count = #camp, levelUps = {} }
    r.medalsMissed = { { id = "swift", name = "Swift", desc = "Win in 10 turns or fewer", need = 10, got = 13, met = false },
      { id = "restricted", name = "Restricted", desc = "One family only (helper included)", need = "One family only", got = { "Hogger" }, met = false } }
    r.supplies = { used = {}, returned = { "minor_healing_potion", "frost_oil" } }`);
  await hover('PP_SCREEN.results.missed[2]');
  await shot('r3-38-results-missed-medal-tooltip', 150, 340);
  await leave();
  // The fullest win.
  await lua('PP_NS.Game.setContract(PP_NS.db, "kobold_miner"); return 1');
  await present('r3-39-results-fullest-win', `
    r.result = "victory"; r.hp = 900; r.xp = 300; r.gold = 700; r.firstClear = true; r.turns = 19
    r.items = { "vancleef_bandana" }; r.unlocked = "westfall"
    local rec = ns.Profile.recruit(p, "kobold_miner", r.runId)
    local a = ns.Profile.recruit(p, "defias_pillager", r.runId); a.key = "defias_pillager"
    local b = ns.Profile.recruit(p, "black_whelp", r.runId); b.key = "black_whelp"
    r.recruits = { a, b }
    r.levelUps = { { uid = team[2], key = p.collection[team[2]].key, from = 17, level = 18 } }
    r.contract = { key = "kobold_miner", progress = 3, need = 3, gained = 2, completed = true, recruit = rec }
    p.contract = nil
    r.camp = { xp = 90, count = #camp, levelUps = { { uid = a.uid, key = "defias_pillager", from = 1, level = 3 } } }
    r.medals = { { id = "cleared", name = "Cleared", gold = 150, dungeon = "deadmines" } }
    r.medalsMissed = { { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 19, met = false },
      { id = "restricted", name = "Restricted", desc = "No healers: no creature whose active heals (helper included)",
        need = "No healers", got = { "Kobold Geomancer", "Murloc Oracle", "Riverpaw Mystic" }, met = false } }
    r.supplies = { used = { "elixir_of_the_mongoose" }, returned = { "purification_draught" } }`);
  await leave();
  await expect((await lua('return PP_NS.UI.current')) === 'home', 'Continue leaves the results screen');

  const errs = await evaluate('T.errors()');
  if (errs.length) failed++;
  console.log(JSON.stringify({ out: OUT, errs, failed }));
} finally {
  try { if (ws) ws.close(); } catch { /* ignore */ }
  browser.kill();
}
process.exit(failed ? 1 : 0);
