// Material evolution, branch picker, confirmation and the committed form in the real Team UI.
// Usage: node tools/emulator/build.mjs && node tools/qa/shots_evolutions.mjs [outDir]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { openDungeonLua } from './shots_harness.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots_evolution_art');
const STARTER = process.argv[3] || 'murloc';
const PROFILE = path.join(REPO, '_scratch', 'edge-profile-evolution-art');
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
  if (!await lua(GRAB)) throw new Error('namespace unavailable');
  await lua(`PuzzlesPeonsDB.settings.anim = "minimal"
    local p = PuzzlesPeonsDB.profile
    local uid = PP_NS.Profile.addCreature(p, "timber_wolf", 0)
    p.collection[uid].level = 12; p.gold = 5000; p.items.nature_essence = 1
    PP_NS.UI.Show("team", uid); return true`);
  await shot('material-ready');
  await evaluate(`T.clickText('Evolve')`);
  await shot('branch-picker');
  await evaluate(`T.clickText('Choose', 1)`);
  await shot('branch-confirm');
  await evaluate(`{ const hits = T.w().findRegions(r => r.objectType === 'FontString' && r.isVisible() && r.plainText() === 'Evolve');
    hits.sort((a,b) => b.parent.GetFrameLevel() - a.parent.GetFrameLevel()); T.w().click(...T.w().centerOf(hits[0].parent)); } true`);
  await shot('winter-wolf');
  await lua(`PuzzlesPeonsDB.settings.anim = "minimal"
    local p = PuzzlesPeonsDB.profile
    local uid = PP_NS.Profile.addCreature(p, "hogger", 0)
    p.collection[uid].level = 12; p.gold = 5000; p.items.nature_essence = 1
    PP_NS.UI.Show("team", uid); return true`);
  await evaluate(`T.clickText('Evolve')`);
  await evaluate(`{ const hits = T.w().findRegions(r => r.objectType === 'FontString' && r.isVisible() && r.plainText() === 'Evolve');
    hits.sort((a,b) => b.parent.GetFrameLevel() - a.parent.GetFrameLevel()); T.w().click(...T.w().centerOf(hits[0].parent)); } true`);
  await shot('four-star-form');

  for (const base of ['kobold_miner', 'water_elemental']) {
    await lua(`local p = PuzzlesPeonsDB.profile
      local uid = PP_NS.Profile.addCreature(p, "${base}", 0)
      p.collection[uid].level = 12; p.gold = 5000; p.items[PP_NS.Creatures["${base}"].evolveItem] = 1
      PP_NS.UI.Show("team", uid); return true`);
    await evaluate(`T.clickText('Evolve')`);
    await shot(base + '-picker');
    await evaluate(`T.clickText('Not yet')`);
  }
  await lua(`local p = PuzzlesPeonsDB.profile
    for key in pairs(PP_NS.EvolutionArt) do PP_NS.Profile.addCreature(p, key, 0) end
    PuzzlesPeonsDB.settings.bookMode = "family"
    PP_NS.UI.Show("book", "murloc_oracle_ascended"); return true`);
  await shot('book-murloc');
  await lua(`PP_NS.UI.Show("book", "mekgineer_thermaplugg_ascended"); return true`);
  await shot('book-machine');
  await lua(`local p = PuzzlesPeonsDB.profile; local team = {}
    for i,key in ipairs({"murloc_forager_ascended","winter_wolf","kobold_miner_ascended","hogger_ascended","rime_elemental"}) do
      local e = PP_NS.Profile.findByKey(p,key); e.level = 12; team[i] = e.uid
    end
    p.teams[p.activeTeam] = team; p.tutorial.drag = true
    ${openDungeonLua('elwynn')}
    assert(PP_NS.Game.startRun(PuzzlesPeonsDB,"elwynn",50))
    local r=PuzzlesPeonsDB.run; r.earned.xp=240; r.earned.gold=80; r.earned.floors=r.floors
    r.turn=16
    PP_NS.Game._finishRun(PuzzlesPeonsDB,"victory",{})
    PP_NS.UI.Show("results"); return true`);
  await shot('results-forms');
  const errs = await evaluate('T.errors()');
  if (errs.length) throw new Error(JSON.stringify(errs));
  console.log(JSON.stringify({out:OUT, errs}));
} finally {
  if (ws) ws.close();
  browser.kill();
}
