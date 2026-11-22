// Screenshots of the second wave of board hazards (#20 to #25) through the real battle screen: dimmed orbs, hidden orbs,
// clouds, tape, spinners and a forced start. Headless Edge over DevTools.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_hazards2.mjs [outDir=_scratch/shots-hazards22]
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-hazards2');
const PROFILE = path.join(REPO, '_scratch', 'prof-shots_hazards2');
fs.rmSync(PROFILE, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });
fs.mkdirSync(PROFILE, { recursive: true });
const BROWSER = ['C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe', 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'].find((p) => fs.existsSync(p));
const page = pathToFileURL(path.join(REPO, 'tools', 'emulator', 'dist', 'index.html')).href + '?addon=PuzzlesPeons&scale=1&res=1366x768';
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
  const fullMove = async (cells) => { await evaluate(`T.dragTo(${JSON.stringify(cells)}, ${cells.length}); true`); await release(cells); };
  const state = () => lua('local r = PuzzlesPeonsDB.run; if not r then return "no run" end return "floor " .. r.floor .. " turn " .. r.turn .. " tut " .. tostring(r.tutorial and r.tutorial.step) .. " hp " .. r.hp .. "/" .. r.maxHp');


  // ---- Starter, then a run in Elwynn (kobold); the tutorial is switched off so hints are the context ones.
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

  // Tough, slow enemies, a known quiet board, no tutorial, no hint flags spent.
  const FIXTURE = `local ns = PP_NS; local run = ns.db.run
    run.tutorial = nil
    ns.db.profile.tutorial.drag = true
    for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.atk, e.status = 90000, 90000, 120, {}; e.pattern = { "sniff" }; e.step = 1; e.cd = 9; e.dead = false
      e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1)) end
    run.hp = run.maxHp
    for _, k in ipairs({ "dim", "hide", "clouds", "tape", "spinners", "forceStart", "locks", "poisonOrbs", "blight", "active", "bind", "target", "comboShield", "absorb" }) do ns.db.profile.tutorial[k] = nil end
    ns.db.profile.tutorial.target = true; ns.db.profile.tutorial.active = true
    run.startCell = nil
    run.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" })`;
  const SYNC = 'ns.Screens.battle._sync(false); return 1';
  const HINTS_OFF = 'for _, k in ipairs({ "dim", "hide", "clouds", "tape", "spinners", "forceStart" }) do ns.db.profile.tutorial[k] = true end';

  // <dim>
  // #24 Dimmed orbs: the intent and hint, four dimmed orbs, a match through a dimmed orb, and the numbers ticking.
  await lua(`${FIXTURE}
    local e = run.enemies[1]; e.pattern = { "numbing_chill" }; e.step = 1; e.cd = 2
    e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1))
    ${SYNC}`);
  await adv(500);
  console.log('dim hint: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.hintKey)'));
  await shot('d1-dim-intent-and-hint', 0);
  await lua(`${FIXTURE}
    ${HINTS_OFF}
    run.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
    for _, i in ipairs({ 3, 10, 20, 26 }) do ns.Board.setMod(run.board, i, "unmatchable", 2) end
    ${SYNC}`);
  await adv(300);
  await shot('d2-dimmed-orbs', 0);
  await fullMove([28, 27]);
  await advUntil(idle, 8000);
  await adv(500);
  await shot('d3-after-move-dimmed-line', 0);
  // </dim>

  // <tape>
  // #22 Tape: the intent and hint, a taped column, a drag stopped at the tape, and the tape ticking off.
  await lua(`${FIXTURE}
    local e = run.enemies[1]; e.pattern = { "duct_tape" }; e.step = 1; e.cd = 2
    e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1))
    ${SYNC}`);
  await adv(500);
  console.log('tape hint: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.hintKey)'));
  await shot('t1-tape-intent-and-hint', 0);
  await lua(`${FIXTURE}
    ${HINTS_OFF}
    ns.Board.setCells(run.board, "tape", { 3, 9, 15, 21, 27 }, 2)
    ${SYNC}`);
  await adv(300);
  await shot('t2-taped-column', 0);
  await evaluate(`window.QA_UP = T.dragTo([1, 2, 3, 4], 4); true`);
  await adv(100);
  await shot('t3-drag-stopped-at-tape', 0);
  await release([4]);
  await advUntil(idle, 8000);
  await adv(400);
  await shot('t4-after-stopped-drag-tape-counting', 0);
  // </tape>

  // <start>
  // #25 Fixed start: the intent and hint, the marked cell, and a press on another orb refused with its note.
  await lua(`${FIXTURE}
    local e = run.enemies[1]; e.pattern = { "charge_mark" }; e.step = 1; e.cd = 2
    e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1))
    ${SYNC}`);
  await adv(500);
  console.log('start hint: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.hintKey)'));
  await shot('f1-charge-intent-and-hint', 0);
  await lua(`${FIXTURE}
    ${HINTS_OFF}
    run.startCell = 15
    ${SYNC}`);
  await adv(300);
  await shot('f2-marked-start-cell', 0);
  await evaluate(`{ const p = T.cell(9); T.w().mouseMove(p[0], p[1]); T.w().mouseDown(p[0], p[1]); } true`);
  await adv(120);
  await shot('f3-other-orb-refused', 0);
  await evaluate(`{ const p = T.cell(9); T.w().mouseUp(p[0], p[1]); } true`);
  await adv(600);
  // </start>

  // <spin>
  // #23 Spinners: the intent and hint, four spinning cells, and a drag across them (the types change with each swap).
  await lua(`${FIXTURE}
    local e = run.enemies[1]; e.pattern = { "whirlpool" }; e.step = 1; e.cd = 2
    e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1))
    ${SYNC}`);
  await adv(500);
  console.log('spin hint: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.hintKey)'));
  await shot('s1-whirlpool-intent-and-hint', 0);
  await lua(`${FIXTURE}
    ${HINTS_OFF}
    run.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
    ns.Board.setCells(run.board, "spin", { 27, 21, 22, 10 }, 3)
    ${SYNC}`);
  await adv(300);
  await shot('s2-spinning-cells', 0);
  await evaluate(`window.QA_UP = T.dragTo([28, 27, 21, 22], 3); true`);
  await adv(100);
  await shot('s3-mid-drag-types-changed', 0);
  await release([21]);
  await advUntil(idle, 8000);
  await adv(400);
  await shot('s4-after-spinning-move', 0);
  // </spin>

  // <hide>
  // #20 Hidden orbs: the intent and hint, five covered orbs, a covered orb held in the hand, and a covered orb popping in a match.
  await lua(`${FIXTURE}
    local e = run.enemies[1]; e.pattern = { "smokescreen" }; e.step = 1; e.cd = 2
    e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1))
    ${SYNC}`);
  await adv(500);
  console.log('hide hint: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.hintKey)'));
  await shot('h1-smokescreen-intent-and-hint', 0);
  await lua(`${FIXTURE}
    ${HINTS_OFF}
    run.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
    for _, i in ipairs({ 4, 9, 14, 26, 30 }) do ns.Board.setMod(run.board, i, "hidden", 2) end
    ${SYNC}`);
  await adv(300);
  await shot('h2-covered-orbs', 0);
  await evaluate(`window.QA_UP = T.dragTo([14, 15, 21], 2); true`);
  await adv(100);
  await shot('h3-covered-orb-in-hand', 0);
  await release([15]);
  await advUntil(idle, 8000);
  await adv(400);
  await lua(`${FIXTURE}
    ${HINTS_OFF}
    run.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
    ns.Board.setMod(run.board, 26, "hidden", 2)
    ${SYNC}`);
  await adv(300);
  await fullMove([28, 27]);
  await adv(260);
  await shot('h4-covered-orb-popping', 0);
  await advUntil(idle, 8000);
  await adv(300);
  // </hide>

  // <cloud>
  // #21 Clouds: the intent and hint, a cloud over a patch, and a held orb carried over it.
  await lua(`${FIXTURE}
    local e = run.enemies[1]; e.pattern = { "dust_cloud" }; e.step = 1; e.cd = 2
    e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1))
    ${SYNC}`);
  await adv(500);
  console.log('cloud hint: ' + await lua('local S = PP_NS.Screens.battle._state(); return tostring(S.hintKey)'));
  await shot('c1-dust-cloud-intent-and-hint', 0);
  await lua(`${FIXTURE}
    ${HINTS_OFF}
    ns.Board.setCells(run.board, "cloud", { 9, 10, 11, 15, 16, 17 }, 2)
    ${SYNC}`);
  await adv(300);
  await shot('c2-clouded-patch', 0);
  await evaluate(`window.QA_UP = T.dragTo([20, 14, 15, 16], 3); true`);
  await adv(100);
  await shot('c3-orb-carried-over-cloud', 0);
  await release([15]);
  await advUntil(idle, 8000);
  await adv(400);
  // </cloud>

  const errs = await evaluate('T.errors()');
  console.log(JSON.stringify({ out: OUT, errs }));
} finally {
  try { if (ws) ws.close(); } catch { /* */ }
  browser.kill();
}
