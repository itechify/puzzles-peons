// Battle screen shots for Revision 3: tutorial moves 1-3, combo shield plate (idle, mid-drag, resolving, BLOCKED),
// absorb plate, supply buttons (idle, tooltip, in use), recruit text. Headless Edge over DevTools.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_battle.mjs [outDir=_scratch/shots-battle]
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { openDungeonLua } from './shots_harness.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-battle');
const PROFILE = path.join(REPO, '_scratch', 'prof-shots_battle');
fs.rmSync(PROFILE, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });
fs.mkdirSync(PROFILE, { recursive: true });
const BROWSER = ['C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe', 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'].find((p) => fs.existsSync(p));
const page = pathToFileURL(path.join(REPO, 'tools', 'emulator', 'dist', 'index.html')).href + '?addon=PuzzlesPeons&scale=1&res=1366x768';
const browser = spawn(BROWSER, ['--headless=new', '--disable-gpu', '--remote-debugging-port=0', `--user-data-dir=${PROFILE}`,
  '--window-size=1500,1000', '--force-device-scale-factor=1.5', '--allow-file-access-from-files', '--no-first-run', page], { stdio: 'ignore' });

const boardSrc = fs.readFileSync(path.join(REPO, 'PuzzlesPeons', 'Core', 'Board.lua'), 'utf8');
const rngSrc = fs.readFileSync(path.join(REPO, 'PuzzlesPeons', 'Core', 'RNG.lua'), 'utf8');
// Planner: maximise combos found on the board right after the path (first step), so mid-drag counts are high.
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
for k = 1, 1500 do
  local b = Board.copy(run.board)
  local start = rng:int(1, 30)
  local path, cur = { start }, start
  for s = 1, rng:int(5, 16) do
    local c, r = Board.cr(b, cur)
    local nc, nr = c + rng:int(-1, 1), r + rng:int(-1, 1)
    if Board.inBounds(b, nc, nr) then
      local nxt = Board.idx(b, nc, nr)
      if nxt ~= cur and nxt ~= path[#path - 1] then path[#path + 1] = nxt; cur = nxt end
    end
  end
  if #path >= 2 then
    Board.applyPath(b, path)
    local score = #Board.findCombos(b)
    if score > bestScore then best, bestScore = path, score end
  end
end
QA_LAST_PLAN_COMBOS = bestScore
return table.concat(best, ",")`;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ws;
try {
  let port = null;
  for (let i = 0; i < 100 && !port; i++) { await sleep(100); try { port = fs.readFileSync(path.join(PROFILE, 'DevToolsActivePort'), 'utf8').split('\n')[0].trim(); } catch { /* */ } }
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
      clickText: (s, nth = 0) => { const w = window.emu.world;
        const hits = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === s);
        if (!hits[nth]) return false; w.click(...w.centerOf(hits[nth].parent)); return true; },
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
  const shot = async (name, waitMs = 250, pad = 6) => {
    await sleep(waitMs);
    const r = await evaluate('T.rect()');
    const clip = { x: Math.max(0, r.x - pad), y: Math.max(0, r.y - 6), width: r.width + 2 * pad, height: r.height + 12, scale: 1 };
    const res = await send('Page.captureScreenshot', { format: 'png', clip });
    fs.writeFileSync(path.join(OUT, name + '.png'), Buffer.from(res.result.data, 'base64'));
    console.log('shot ' + name);
  };
  const lua = (c) => evaluate(`T.lua(${JSON.stringify(c)})`);
  const setPaused = (on) => evaluate(`(() => { const b = document.getElementById('pause'); const isOn = b.classList.contains('on'); if (isOn !== ${on}) b.click(); return true; })()`);
  const adv = async (ms) => { await evaluate(`T.w().advance(${ms}); true`); await sleep(40); };
  const advUntil = async (cond, maxMs = 6000, step = 50) => { for (let t = 0; t < maxMs; t += step) { if (await lua(cond)) return t; await adv(step); } return maxMs; };
  const idle = 'local S = PP_NS.Screens.battle._state(); return not S.busy and not S.view:IsAnimating()';
  const GRAB = `
    local function find(f) local i = 1 while true do local n, v = debug.getupvalue(f, i); if not n then break end; if n == "ns" then return v end; i = i + 1 end end
    local UI = select(2, debug.getupvalue(SlashCmdList.PUZZLESPEONS, 2))
    for k, v in pairs(UI) do if type(v) == "function" then local ns = find(v); if ns then PP_NS = ns; break end end end
    return PP_NS ~= nil`;
  const centerOf = async (expr) => {
    const s = await lua(`local f = ${expr}; local x, y = f:GetCenter(); local sc = f:GetEffectiveScale() / UIParent:GetEffectiveScale(); return string.format("%f,%f", x * sc, y * sc)`);
    return s.split(',').map(Number);
  };
  const release = async (cells) => { await evaluate(`{ const p = T.cell(${cells[cells.length - 1]}); T.w().mouseUp(p[0], p[1]); } true`); };
  const planMove = async () => (await evaluate(`T.lua(${JSON.stringify(PLAN)})`)).split(',').map(Number);
  const fullMove = async (cells) => { await evaluate(`T.dragTo(${JSON.stringify(cells)}, ${cells.length}); true`); await release(cells); };
  const state = () => lua('local r = PuzzlesPeonsDB.run; if not r then return "no run" end return "floor " .. r.floor .. " turn " .. r.turn .. " tut " .. tostring(r.tutorial and r.tutorial.step) .. " hp " .. r.hp .. "/" .. r.maxHp');

  // ---- Starter, then the tutorial run (kobold).
  await evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
  await sleep(1500);
  await evaluate(`T.clickText('Choose', 1); T.clickText('Recruit them')`);
  await sleep(2600);
  await evaluate(`T.clickText('To the dungeons!')`);
  await sleep(400);
  await evaluate(`T.clickText('Start')`);
  await sleep(1800);
  if (!(await lua(GRAB))) throw new Error('could not grab ns');
  await setPaused(true);
  await adv(600);
  console.log('tutorial start: ' + await state());
  await shot('t1-tutorial-move1', 0);
  // Move 1: the scripted path.
  const tpath = (await lua('local t = PuzzlesPeonsDB.run.tutorial; local p = t and t.path or PP_NS.Dungeons.elwynn.tutorial.path; return table.concat(p, ",")')).split(',').map(Number);
  await fullMove(tpath);
  await adv(500);
  await shot('t1b-tutorial-move1-resolving', 0);
  await advUntil(idle, 8000);
  await adv(1500);
  console.log('after move 1: ' + await state());
  await shot('t2-tutorial-move2', 0);
  for (let m = 2; m <= 3; m++) {
    if (!(await lua('return PuzzlesPeonsDB.run ~= nil'))) break;
    const cells = await planMove();
    await fullMove(cells);
    await adv(900);
    if (m === 2) await shot('t2b-after-move2-mid', 0);
    await advUntil(idle, 8000);
    await adv(1500);
    console.log(`after move ${m}: ` + await state());
    await shot(`t${m + 1}-tutorial-move${m + 1}`, 0);
  }

  // ---- Fixture: three enemies; a combo-shielded boss in the middle, an absorb enemy on the right.
  await lua(`local ns = PP_NS; local run = ns.db.run
    run.tutorial = nil
    local base = nil
    for _, e in ipairs(run.enemies) do if not e.dead then base = e end end
    base = base or run.enemies[1]
    local function mk() local c = ns.Util.copy(base); c.dead = false; c.hp = c.maxHp; c.status = {}; return c end
    run.enemies = { mk(), mk(), mk() }
    local boss = run.enemies[2]
    boss.boss = true; boss.name = "Edwin VanCleef"; boss.maxHp = 4600; boss.hp = 4600
    boss.status = { comboShield = { combos = 4, turns = 2 } }
    boss.intent = { key = "x", action = "attack", text = "Blade Flurry", amount = 210, hits = 4 }
    for _, e in ipairs(run.enemies) do e.cd = 3 end
    run.enemies[3].status = { absorb = { attr = "fire", turns = 3 } }
    run.enemies[1].elite = true
    ns.db.profile.tutorial.comboShield = true; ns.db.profile.tutorial.absorb = true; ns.db.profile.tutorial.target = true
    run.board = ns.Board.fromRows({ "FDLDII", "IFFDIF", "HIIFFI", "INLFLL", "FFLHNI" })
    ns.Screens.battle._sync(false); return 1`);
  await adv(400);
  await shot('s1-shield-absorb-idle', 0);
  const cells = await planMove();
  const planned = await lua('return QA_LAST_PLAN_COMBOS');
  console.log(`shield move ${cells.join(',')} plans ${planned} first-step combos`);
  await evaluate(`window.QA_UP = T.dragTo(${JSON.stringify(cells)}, ${Math.max(1, Math.floor(cells.length / 2))}); true`);
  await shot('s2-shield-mid-drag-partway', 0);
  await evaluate(`T.dragTo(${JSON.stringify(cells)}, ${cells.length}); true`);
  console.log('mid-drag count: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.comboLive) .. " / plate: " .. S.slots[2].shieldPlate.line2:GetText()'));
  await shot('s3-shield-mid-drag-end', 0);
  await release(cells);
  await adv(350);
  console.log('resolving: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.comboLive) .. " / " .. S.slots[2].shieldPlate.line2:GetText()'));
  await shot('s4-shield-resolving', 0);
  await advUntil('local S = PP_NS.Screens.battle._state(); return not S.view:IsAnimating()');
  await adv(120);
  await shot('s5-shield-combo-total', 0);
  await adv(330);
  await shot('s6-shield-hits', 0);
  await advUntil(idle, 8000);
  await adv(800);
  await shot('s7-after-turn', 0);

  // ---- Fixture: the VanCleef frame (banner up, blocked hits landing) presented through the real screen.
  await lua(`local ns = PP_NS; local run = ns.db.run
    local boss = run.enemies[2]; boss.dead = false; boss.hp = 4600; boss.status = { comboShield = { combos = 4, turns = 2 } }
    run.enemies[3].dead = false; run.enemies[3].hp = run.enemies[3].maxHp; run.enemies[3].status = { absorb = { attr = "fire", turns = 3 } }
    ns.Screens.battle._sync(false)
    ns.Screens.battle._present({
      { type = "comboTotal", combos = 2, mult = 1.25 },
      { type = "attack", slot = 1, attr = "fire", raw = 300, targets = { { enemy = 2, amount = 0, hp = 4600, nullified = true } } },
      { type = "attack", slot = 2, attr = "fire", raw = 300, targets = { { enemy = 3, amount = 120, hp = run.enemies[3].hp, absorbed = true } } },
      { type = "attack", slot = 3, attr = "frost", raw = 300, targets = { { enemy = 2, amount = 0, hp = 4600, nullified = true } } },
    }); return 1`);
  await adv(160);
  await shot('s8-vancleef-banner', 0);
  await adv(260);
  await shot('s9-blocked-absorbed', 0);
  await advUntil(idle, 8000);
  await adv(1500);

  // ---- Fixture: a combo count that meets the shield (need 2), mid-drag.
  await lua(`local ns = PP_NS; local run = ns.db.run
    run.enemies[2].status = { comboShield = { combos = 2, turns = 2 } }
    run.board = ns.Board.fromRows({ "FDLDII", "IFFDIF", "HIIFFI", "INLFLL", "FFLHNI" })
    ns.Screens.battle._sync(false); return 1`);
  await adv(200);
  const c2 = await planMove();
  await evaluate(`T.dragTo(${JSON.stringify(c2)}, ${c2.length}); true`);
  console.log('met: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.comboLive) .. " met=" .. tostring(S.slots[2].shieldPlate.met)'));
  await shot('s10-shield-met-mid-drag', 0);
  await release(c2);
  await advUntil(idle, 8000);
  await adv(1500);

  // ---- Supplies through the real core: buy two, set the loadout, start a fresh run (abandon any current one).
  console.log('before supplies: ' + await state());
  console.log('supply setup: ' + await lua(`local ns = PP_NS; local db = ns.db
    if db.run then ns.Game.abandonRun(db) end
    db.lastResult = nil
    db.profile.gold = 1000
    local a = { ns.Game.buySupply(db, "minor_healing_potion", 1) }
    local b = { ns.Game.buySupply(db, "frost_oil", 1) }
    local c = { ns.Game.setLoadout(db, { "minor_healing_potion", "frost_oil" }) }
    ${openDungeonLua('elwynn')}
    local d = { ns.Game.startRun(db, "elwynn") }
    ns.UI.Show("battle")
    return tostring(a[1]) .. tostring(a[2]) .. " " .. tostring(b[1]) .. " " .. tostring(c[1]) .. tostring(c[2]) .. " " .. tostring(d[1]) .. tostring(d[2]) .. " supplies " .. #(db.run and db.run.supplies or {})`));
  await adv(1500);
  await lua(`local ns = PP_NS; local run = ns.db.run
    run.hp = math.floor(run.maxHp * 0.4)
    run.status.poison = { dmg = 20, turns = 2 }
    for _, e in ipairs(run.enemies) do e.status = {} end
    ns.Screens.battle._sync(false); return 1`);
  await adv(300);
  await shot('u1-supplies-idle', 0);
  const [bx, by] = await centerOf('PP_NS.Screens.battle._state().supplyBtns[1]');
  await evaluate(`T.w().mouseMove(${bx}, ${by}); T.w().advance(150); true`);
  await shot('u2-supply-tooltip', 120, 340);
  await evaluate(`T.w().click(${bx}, ${by}); T.w().advance(16); true`);
  await adv(250);
  await shot('u3-supply-used-banner', 0);
  await adv(400);
  await shot('u4-supply-heal', 0);
  await advUntil(idle, 8000);
  await evaluate(`T.w().mouseMove(5, 5); T.w().advance(50); true`);
  await adv(1500);
  await shot('u5-supply-after', 0);
  const [cx, cy] = await centerOf('PP_NS.Screens.battle._state().supplyBtns[2]');
  await evaluate(`T.w().click(${cx}, ${cy}); T.w().advance(16); true`);
  await adv(500);
  await shot('u6-frost-oil-delay', 0);
  await advUntil(idle, 8000);
  await adv(1500);
  await shot('u7-both-used', 0);
  console.log('supplies: ' + await lua('local o = {} for i, s in ipairs(PuzzlesPeonsDB.run.supplies) do o[#o + 1] = s.key .. "=" .. tostring(s.used) end return table.concat(o, ", ")'));

  // ---- Purification Draught: Blight on the board and poison, then the conversion.
  await lua(`local ns = PP_NS; local run = ns.db.run
    run.supplies = { { key = "purification_draught", used = false } }
    run.status.poison = { dmg = 10, turns = 3 }
    for _, i in ipairs({ 2, 9, 17, 30 }) do run.board.cells[i] = "blight" end
    ns.Screens.battle._sync(false); return 1`);
  await adv(300);
  await shot('u8-draught-before', 0);
  const [dx, dy] = await centerOf('PP_NS.Screens.battle._state().supplyBtns[1]');
  await evaluate(`T.w().click(${dx}, ${dy}); T.w().advance(16); true`);
  await adv(420);
  await shot('u9-draught-converting', 0);
  await advUntil(idle, 8000);
  await adv(1500);
  // ---- The longest one-time hint (Blight), over the board edge.
  await lua(`local ns = PP_NS; local run = ns.db.run; local t = ns.db.profile.tutorial
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "target" }) do t[k] = true end
    t.blight = false
    for _, i in ipairs({ 5, 12 }) do run.board.cells[i] = "blight" end
    ns.Screens.battle._sync(false); return 1`);
  await adv(300);
  console.log('blight hint: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.hintKey) .. " h=" .. S.hint:GetHeight() .. " text h=" .. S.hint.text:GetStringHeight()'));
  await shot('h1-blight-hint', 0);

  // ---- Recruit text on a kill (fixture through the real screen).
  await lua(`local ns = PP_NS; local run = ns.db.run; local e = run.enemies[1]
    ns.Screens.battle._present({
      { type = "attack", slot = 1, attr = "fire", raw = 9999, targets = { { enemy = 1, amount = e.hp, hp = 0, killed = true } } },
      { type = "enemyDefeated", enemy = 1, drop = "kobold_miner" },
      { type = "floorClear", floor = run.floor },
    }); return 1`);
  await adv(380);
  await shot('r1-recruit-text', 0);
  await adv(3000);

  const errs = await evaluate('T.errors()');
  console.log(JSON.stringify({ out: OUT, errs }));
} finally {
  try { if (ws) ws.close(); } catch { /* */ }
  browser.kill();
}
