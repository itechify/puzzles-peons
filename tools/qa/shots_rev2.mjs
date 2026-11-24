// Screenshots of the Revision 2 shell UI (contracts, medals, camp XP, helper hint) as the emulator's browser
// renderer draws it, driven over the DevTools protocol in a headless Edge/Chrome. Same harness as shots.mjs.
// Clicks and hovers are real mouse events at coordinates read from the layout; Lua is used to read state and
// to set up profiles (unlocks, medals, levels, contract progress) or a result fixture for the results screen.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_rev2.mjs [outDir=_scratch/shots-rev2] [starter=murloc]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { openDungeonLua } from './shots_harness.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-rev2');
const STARTER = process.argv[3] || 'murloc';
const PROFILE = path.join(REPO, '_scratch', 'edge-profile-shots-rev2');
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
      has: (s) => window.emu.world.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().includes(s)).length,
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
  const expect = async (cond, what) => { if (!cond) { failed++; console.log('FAIL ' + what); } };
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
  const hover = async (expr) => { const [x, y] = await centerOf(expr); await evaluate(`T.w().mouseMove(${x}, ${y}); T.w().advance(150); true`); };
  const click = async (expr) => { const [x, y] = await centerOf(expr); await evaluate(`T.w().click(${x}, ${y}); T.w().advance(50); true`); };
  const unhover = () => evaluate('T.w().mouseMove(5, 5); T.w().advance(50); true');
  // Emulator renderer bug (tools/emulator/src/browser/renderer.js, not the addon): an element that went unused
  // is set to display:none, and is only shown again when its position/z/alpha signature changes. A static region
  // that comes back exactly where it was (Home's header and rule after Home -> Team -> Home) stays hidden in the
  // DOM although the frame state says it is visible. Nudging the alpha (1 <-> 0.99) changes the signature.
  const repaintHome = () => lua(`PP_NUDGE = (PP_NUDGE == 0.99) and 1 or 0.99
    for _, r in ipairs({ PP_SCREEN.home:GetRegions() }) do r:SetAlpha(PP_NUDGE) end return 1`);
  // The built screen frames, found once from the content area's children (the namespace keeps no list).
  const SCREENS = `
    PP_SCREEN = PP_SCREEN or {}
    local function grab(name)
      PP_NS.UI.Show(name)
      for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do
        if c:IsShown() and (c.Refresh or c.Present) and not PP_SCREEN_SEEN[c] then PP_SCREEN_SEEN[c] = true; PP_SCREEN[name] = c end
      end
    end
    PP_SCREEN_SEEN = PP_SCREEN_SEEN or {}
    grab("home"); grab("team")
    PP_NS.UI.Show("home")
    return PP_SCREEN.home ~= nil and PP_SCREEN.team ~= nil`;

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

  // 1. A new save: contracts locked, no medal earned.
  await shot('r2-01-home-locked', 300);
  await hover(`${H}.contract`);
  await shot('r2-02-home-locked-tooltip', 150, 340);
  await unhover();

  // 2. Westfall cleared: contracts unlocked, some medals earned, a fifth creature (the helper hint is due).
  await lua(`local ns = PP_NS; local p = ns.db.profile
    p.dungeons.elwynn = { unlocked = true, clears = 4, best = 9 }
    p.dungeons.westfall = { unlocked = true, clears = 1, best = 17 }
    p.dungeons.deadmines = { unlocked = true, clears = 0 }
    p.medals = { elwynn = { cleared = true, swift = true }, westfall = { cleared = true } }
    p.gold = 1240
    for _, e in pairs(p.collection) do e.level = 9 end
    local function give(key, level, skill) local uid = ns.Profile.addCreature(p, key, 0); p.collection[uid].level = level; p.collection[uid].skill = skill or 0; return uid end
    give("hogger", 6, 1); give("timber_wolf", 3, 2); give("kobold_vermin", 2); give("harvest_golem", 5)
    ns.UI.Refresh(); return 1`);
  await shot('r2-03-home-choose-contract', 300);

  // 3. The picker: open, tooltip, scrolled.
  await evaluate(`T.clickText('Choose a contract')`);
  await sleep(200);
  await expect(await lua(`return ${H}.picker ~= nil and ${H}.picker:IsShown()`), 'picker opens from the Choose button');
  await shot('r2-04-picker', 200);
  await hover(`${H}.picker.list.cells[2]`);
  await shot('r2-05-picker-tooltip', 150, 340);
  await evaluate('for (let k = 0; k < 6; k++) { T.w().mouseWheel(-1); T.w().advance(30); } true');
  await expect((await lua(`return ${H}.picker.list.offset`)) === 6, 'the mouse wheel scrolls the picker');
  await unhover();
  await shot('r2-06-picker-scrolled', 200);
  await evaluate('for (let k = 0; k < 20; k++) { T.w().mouseWheel(1); T.w().advance(30); } true');

  // 4. Pick the first creature: contract active. Progress is then set up at 2 of 3.
  const firstKey = await lua(`return ${H}.picker.list.cells[1].option.key`);
  await click(`${H}.picker.list.cells[1]`);
  await expect((await lua('return PP_NS.db.profile.contract and PP_NS.db.profile.contract.key')) === firstKey, 'clicking a card sets the contract');
  await expect(await lua(`return not ${H}.picker:IsShown()`), 'the picker closes after a pick');
  await shot('r2-07-home-contract-set', 300);
  await lua('PP_NS.db.profile.contract.progress = 2; PP_NS.UI.Refresh(); return 1');
  await shot('r2-08-home-contract-active', 300);
  await hover(`${H}.contract.card`);
  await shot('r2-09-contract-target-tooltip', 150, 340);

  // 5. Medal tooltips: an earned medal and one still to earn.
  await hover(`${H}.list.cells[1].medals[2]`);
  await shot('r2-10-medal-tooltip-earned', 150, 340);
  await hover(`${H}.list.cells[2].medals[3]`);
  await shot('r2-11-medal-tooltip-unearned', 150, 340);
  await hover(`${H}.list.cells[2]`);
  await shot('r2-12-dungeon-tooltip', 150, 340);
  await unhover();

  // 6. Change: the picker opens on the current target; picking another asks first.
  await evaluate(`T.clickText('Change')`);
  await sleep(200);
  await shot('r2-13-picker-current', 200);
  const other = await lua(`for i, c in ipairs(${H}.picker.list.cells) do if c:IsVisible() and c.option and not c.option.current then return i end end`);
  await click(`${H}.picker.list.cells[${other}]`);
  await shot('r2-14-change-confirm', 250);
  await expect((await lua('return PP_NS.db.profile.contract.key')) === firstKey, 'the contract is unchanged while the confirm is up');
  await evaluate(`T.clickText('Keep it')`);
  await sleep(100);
  await evaluate(`T.clickText('Cancel')`);
  await sleep(100);

  // 7. Team: the helper hint in the helper line's place, then (dismissed) the skill lines with who they
  // affect, and a catch-up training price on a low-level creature.
  await evaluate(`T.clickText('Team')`);
  await shot('r2-15-team-helper-hint', 400);
  await lua(`local p = PP_NS.db.profile; local low
    for uid, e in pairs(p.collection) do if e.key == "kobold_vermin" then low = uid end end
    ${TM}:Select(low); return 1`);
  await shot('r2-16-team-catchup-price', 300);
  await hover(`${TM}.detail.train`);
  await shot('r2-17-team-train-tooltip', 150, 340);
  await unhover();
  // A helper from another family: its skill reaches only part of the team.
  await lua(`local p = PP_NS.db.profile; local uid
    for u, e in pairs(p.collection) do if e.key == "hogger" then uid = u end end
    PP_NS.Game.setTeamSlot(PP_NS.db, p.activeTeam, 5, uid); ${TM}:Select(p.teams[p.activeTeam][1]); return 1`);
  await shot('r2-18-team-affects', 300);
  await hover(`${TM}.detail.evolve`);
  await shot('r2-19-team-evolve-tooltip', 150, 340);
  await unhover();

  // 8. Home at its fullest: a run in progress, an active contract and the helper hint still up.
  await lua(`PP_NS.db.profile.tutorial.helperHint = nil; PP_NS.db.profile.tutorial.drag = true
    ${openDungeonLua('elwynn')}
    PP_NS.Game.startRun(PP_NS.db, "elwynn", 5); return 1`);
  await evaluate(`T.clickText('Dungeons')`);
  await repaintHome();
  await shot('r2-20-home-run-contract-hint', 400);
  await evaluate(`T.clickText('Got it')`);
  await expect((await lua('return PP_NS.db.profile.tutorial.helperHint')) === true, 'Got it sets the helper hint flag');
  await shot('r2-21-home-run-contract', 300);
  await lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); return 1');
  await evaluate(`T.clickText('Dungeons')`);
  await repaintHome();
  await shot('r2-22-home-contract-no-run', 300);

  // 9. Results. Fixtures in the shape of the core's rewards, shown through the real screen.
  const result = (extra) => `local ns = PP_NS; local p = ns.db.profile
    local team = p.teams[p.activeTeam]
    local camp = {}
    for uid, e in pairs(p.collection) do
      local on = false
      for s = 1, 5 do if team[s] == uid then on = true end end
      if not on then camp[#camp + 1] = e end
    end
    table.sort(camp, function(a, b) return a.uid < b.uid end)
    PP_FIXTURE_N = (PP_FIXTURE_N or 900) + 1
    local r = { result = "victory", runId = "r" .. PP_FIXTURE_N, dungeon = "deadmines", floor = 6, floors = 6, turns = 21,
      hp = 1420, maxHp = 2310, xp = 240, gold = 540, firstClear = false, levelUps = {}, recruits = {}, items = {},
      recap = { bestCombo = 7, totalDamage = 48210, bestHit = 9120, lowestHp = 310,
        mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 21500 } },
      camp = { xp = 72, count = #camp, levelUps = {} }, medals = {} }
    ${extra}
    ns.db.lastResult = r
    ns.UI.Show("results"); return 1`;
  const present = async (name, extra) => {
    await lua(result(extra));
    await sleep(300);
    // Skip the reveal: a click on the screen itself.
    const r = await evaluate('T.rect()');
    void r;
    await lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Present then PP_SCREEN.results = c end end
      PP_SCREEN.results.timeline:Finish(); return 1`);
    const room = await lua('return PP_SCREEN.results.layout.room');
    const compact = await lua('return PP_SCREEN.results.layout.compact');
    console.log(`  ${name}: room above the buttons ${room} px, compact rows ${compact}`);
    await expect(room >= 0, `${name}: the sections fit above the buttons (room ${room})`);
    await shot(name, 250);
  };
  // 9a. Everything at once: first clear, trophy, contract complete (its creature first in the recruits),
  // camp with level-ups, three new medals, drops.
  await present('r2-23-results-everything', `
    r.firstClear = true; r.items = { "vancleef_bandana" }
    local c = p.contract
    local rec = ns.Profile.recruit(p, c.key, r.runId)
    r.contract = { key = c.key, progress = c.need, need = c.need, gained = 3, completed = true, recruit = rec }
    p.contract = nil
    local a = ns.Profile.recruit(p, "defias_pillager", r.runId); a.key = "defias_pillager"
    local b = ns.Profile.recruit(p, "timber_wolf", r.runId); b.key = "timber_wolf"
    r.recruits = { a, b }
    for i, e in ipairs(camp) do if i <= 3 then r.camp.levelUps[i] = { uid = e.uid, key = e.key, from = e.level, level = e.level + 1 } end end
    r.levelUps = { { uid = team[2], key = p.collection[team[2]].key, from = p.collection[team[2]].level - 1, level = p.collection[team[2]].level } }
    r.medals = { { id = "cleared", name = "Cleared", gold = 150, dungeon = "deadmines" },
      { id = "swift", name = "Swift", gold = 250, dungeon = "deadmines" },
      { id = "restricted", name = "Restricted", gold = 250, dungeon = "deadmines" } }`);
  await hover('PP_SCREEN.results.contract');
  await shot('r2-24-results-contract-tooltip', 150, 340);
  await hover('PP_SCREEN.results.camp');
  await shot('r2-25-results-camp-tooltip', 150, 340);
  await hover('PP_SCREEN.results.medals[2]');
  await shot('r2-26-results-medal-tooltip', 150, 340);
  await hover('PP_SCREEN.results.recruits[1].card');
  await shot('r2-27-results-contract-recruit-tooltip', 150, 340);
  await unhover();
  await click('PP_SCREEN.results.continue');   // by frame: the button's tooltip title has the same text
  await sleep(300);
  // 9b. An ordinary win: the contract moves 0 -> 1 and nobody at camp levels up. Caught mid-reveal too.
  await lua(`PP_NS.Game.setContract(PP_NS.db, "hogger"); return 1`);
  await lua(result(`
    r.dungeon = "westfall"; r.floor = 5; r.floors = 5; r.turns = 16
    r.contract = { key = "hogger", progress = 1, need = 5, gained = 1, completed = false }
    p.contract.progress = 1`));
  await sleep(2600);
  await shot('r2-28-results-reveal-midway', 0);
  await present('r2-29-results-progress', `
    r.dungeon = "westfall"; r.floor = 5; r.floors = 5; r.turns = 16
    r.contract = { key = "hogger", progress = 2, need = 5, gained = 2, completed = false }
    r.medals = { { id = "swift", name = "Swift", gold = 150, dungeon = "westfall" } }
    p.contract.progress = 2`);
  await click('PP_SCREEN.results.continue');   // by frame: the button's tooltip title has the same text
  await sleep(300);
  // 9c. A defeat: half XP for the team, camp XP still paid, no contract or medal lines.
  await present('r2-30-results-defeat-camp', `
    r.result = "defeat"; r.floor = 4; r.xp = 110; r.gold = 60; r.hp = 0
    r.recap.lastHit = { enemy = "Gilnid", text = "Molten Slag", amount = 820, floor = 5, boss = true }
    r.camp = { xp = 33, count = #camp, levelUps = {} }; r.lostDrops = { "black_whelp" }`);
  await click('PP_SCREEN.results.continue');
  await sleep(300);
  await expect((await lua('return PP_NS.UI.current')) === 'home', 'Continue leaves the results screen');
  await repaintHome();
  await shot('r2-31-home-after', 300);

  const errs = await evaluate('T.errors()');
  if (errs.length) failed++;
  console.log(JSON.stringify({ out: OUT, errs, failed }));
} finally {
  try { if (ws) ws.close(); } catch { /* ignore */ }
  browser.kill();
}
process.exit(failed ? 1 : 0);
