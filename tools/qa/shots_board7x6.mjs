// Screenshots of the 7x6 board (#47, #48): a leader-granted 7x6 run through the real battle screen: the board, a drag and a combo, many hazards at once,
// the tape wall, a forced start and a spinner under a drag. Headless Edge over DevTools.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_hazards2.mjs [outDir=_scratch/shots-board7x62]
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { openDungeonLua } from './shots_harness.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-board7x6');
const PROFILE = path.join(REPO, '_scratch', 'prof-shots_board7x6');
fs.rmSync(PROFILE, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });
fs.mkdirSync(PROFILE, { recursive: true });
const BROWSER = ['C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe', 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'].find((p) => fs.existsSync(p));
const page = pathToFileURL(path.join(REPO, 'tools', 'emulator', 'dist', 'index.html')).href + '?addon=PuzzlesPeons&scale=' + (process.argv[3] || '0.64') + '&res=1366x768';
const browser = spawn(BROWSER, ['--headless=new', '--disable-gpu', '--remote-debugging-port=0', `--user-data-dir=${PROFILE}`,
  '--window-size=1500,1000', '--force-device-scale-factor=1.5', '--allow-file-access-from-files', '--no-first-run', page], { stdio: 'ignore' });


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
      board: () => window.emu.world.findFrames((f) => f.isVisible() && f.mouseEnabled && ((Math.abs(f.GetWidth() - 384) < 0.5 && Math.abs(f.GetHeight() - 320) < 0.5) || (Math.abs(f.GetWidth() - 371) < 0.5 && Math.abs(f.GetHeight() - 318) < 0.5)))[0],
      cell: (i) => { const w = window.emu.world; const r = w.uiRect(T.board()); const cols = r.width / r.height > 1.18 ? 6 : 7; const cs = r.width / cols;
        const c = (i - 1) % cols, row = Math.floor((i - 1) / cols); return [r.left + (c + 0.5) * cs, r.top - (row + 0.5) * cs]; },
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
  const fullMove = async (cells) => { await evaluate(`T.dragTo(${JSON.stringify(cells)}, ${cells.length}); true`); await release(cells); };
  const state = () => lua('local r = PuzzlesPeonsDB.run; if not r then return "no run" end return "floor " .. r.floor .. " turn " .. r.turn .. " tut " .. tostring(r.tutorial and r.tutorial.step) .. " hp " .. r.hp .. "/" .. r.maxHp');


  // ---- Starter, then a 7x6 run: the Gnome Surveyor leads, so the run's board is 7x6.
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
  await lua(`local ns = PP_NS; local db = ns.db
    ns.Game.abandonRun(db); ns.Game.ackResult(db)
    local p = db.profile
    for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = p.dungeons[k] or { clears = 0 }; p.dungeons[k].unlocked = true end
    p.tutorial.drag = true
    local keys = { "gnome_surveyor", "kobold_tunneler", "kobold_vermin", "kobold_laborer", "murloc_forager" }
    local t = {}
    for i, k in ipairs(keys) do t[i] = ns.Profile.addCreature(p, k, 0) end
    for _, e in pairs(p.collection) do e.level = 15 end
    p.teams[p.activeTeam] = t
    return 1`);
  await lua(`local ns = PP_NS; ${openDungeonLua('elwynn')} local run = ns.Game.startRun(ns.db, "elwynn", 77); ns.UI.Show("battle"); return run and 1 or 0`);
  await adv(900);
  console.log('board: ' + await lua('local v = PP_NS.Screens.battle._state().view; return v.cols .. "x" .. v.rows .. " cell " .. v.cs .. " scale " .. PP_NS.UI.GetScale() .. " floor " .. PP_NS.UI.MinScale()'));

  const FIXTURE = `local ns = PP_NS; local run = ns.db.run
    run.tutorial = nil
    ns.db.profile.tutorial.drag = true
    for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.atk, e.status = 90000, 90000, 120, {}; e.pattern = { "sniff" }; e.step = 1; e.cd = 9; e.dead = false
      e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1)) end
    run.hp = run.maxHp
    for _, k in ipairs({ "dim", "hide", "clouds", "tape", "spinners", "forceStart", "locks", "poisonOrbs", "blight", "active", "bind", "target", "comboShield", "absorb", "bombs", "flood", "plus" }) do ns.db.profile.tutorial[k] = true end
    run.startCell = nil`;
  const SYNC = 'ns.Screens.battle._sync(false); return 1';
  const QUIET7 = 'PP_NS.Board.fromRows({ "' + [1, 2, 3, 4, 5, 6].map((r) => [1, 2, 3, 4, 5, 6, 7].map((c) => 'FINLDH'[(c + 2 * r) % 6]).join('')).join('", "') + '" })';
  const LINE7 = (() => { const rows = [1, 2, 3, 4, 5, 6].map((r) => [1, 2, 3, 4, 5, 6, 7].map((c) => 'FINLDH'[(c + 2 * r) % 6]).join('')); rows[5] = 'FFHF' + rows[5].slice(4); return 'PP_NS.Board.fromRows({ "' + rows.join('", "') + '" })'; })();

  // 1. The quiet 7x6 board.
  await lua(`${FIXTURE}
    run.board = ${QUIET7}
    ${SYNC}`);
  await adv(400);
  await shot('w1-7x6-board', 0);

  // 2. A drag along the bottom row that makes a combo, mid-move and resolving.
  await lua(`${FIXTURE}
    run.board = ${LINE7}
    ${SYNC}`);
  await adv(300);
  await evaluate(`window.QA_UP = T.dragTo([39, 38], 1); true`);
  await adv(80);
  await shot('w2-7x6-drag-held', 0);
  await release([38]);
  await adv(300);
  await shot('w3-7x6-combo-resolving', 0);
  await advUntil(idle, 8000);
  await adv(500);

  // 3. Several hazards at once on 7x6: a lock and a padlocked neighbour, tape down the last column, a cloud, a cover, a dimming, a
  // spinner, water on row 4, a bomb and a sparkle.
  const STACK = `${FIXTURE}
    run.board = ${LINE7}
    local B = ns.Board; local b = run.board
    B.lock(b, { 3, 31 })
    B.setCells(b, "tape", { 7, 14, 21, 28, 35, 42 }, 3)
    B.setCells(b, "cloud", { 9, 10, 11, 16, 17, 18 }, 3)
    B.setMod(b, 25, "hidden", 3)
    B.setMod(b, 26, "unmatchable", 3)
    B.setMod(b, 12, "plus", 1)
    B.setMod(b, 5, "plus", 1)
    B.setCells(b, "spin", { 22, 23 }, 3)
    B.flood(b, B.lineCells(b, "row", 4), 3)
    b.cells[33] = "bomb"; b.meta = { [33] = { fuse = 3, dmg = 40 } }`;
  await lua(`${STACK}
    ${SYNC}`);
  await adv(500);
  await shot('w4-7x6-many-hazards', 0);

  // 4. The tape wall: a drag toward the last column stops at it.
  await evaluate(`window.QA_UP = T.dragTo([39, 40, 41], 2); true`);
  await adv(100);
  await shot('w5-7x6-drag-stopped-at-tape', 0);
  await release([40]);
  await advUntil(idle, 8000);
  await adv(400);

  // 5. A forced start in the far corner, and a press on another orb.
  await lua(`${STACK}
    ns.Board.setCells(run.board, "tape", { 7, 14 }, 3)
    run.startCell = 40
    ${SYNC}`);
  await adv(300);
  await evaluate(`{ const p = T.cell(15); T.w().mouseMove(p[0], p[1]); T.w().mouseDown(p[0], p[1]); } true`);
  await adv(60);
  await shot('w6-7x6-forced-start-refused', 0);
  await evaluate(`{ const p = T.cell(15); T.w().mouseUp(p[0], p[1]); } true`);
  await adv(500);

  // 6. A spinner under a long drag.
  await lua(`${FIXTURE}
    run.board = ${QUIET7}
    ns.Board.setCells(run.board, "spin", { 36, 37, 19 }, 3)
    ${SYNC}`);
  await adv(300);
  await evaluate(`window.QA_UP = T.dragTo([42, 41, 40, 33], 3); true`);
  await adv(100);
  await shot('w7-7x6-spinner-mid-drag', 0);
  await release([33]);
  await advUntil(idle, 8000);
  await adv(400);

  const errs = await evaluate('T.errors()');
  console.log(JSON.stringify({ out: OUT, errs }));
} finally {
  try { if (ws) ws.close(); } catch { /* */ }
  browser.kill();
}
