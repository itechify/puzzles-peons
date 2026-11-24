// Shared harness (launch) for the Shadowfang shots_shadowfang_*.mjs screenshots (adapted from tools/qa/shots_rev2.mjs): headless Edge over the
// DevTools protocol, real mouse events, Lua only to read state and to set up profiles or fixtures.
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const REPO = path.resolve(HERE, '..', '..');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// The shared set-up for a shots file that starts a dungeon's own run (#64): a fresh profile begins every dungeon at
// its first stage, so Game.startRun(db, "elwynn", seed) answers "stageLocked". This Lua statement clears the dungeon's
// lead-up stages (Stages.markCleared, no grants), so the same call plays the main stage, the dungeon as it was.
// Put it before the startRun call in the same Lua chunk, or run h.openDungeon(key). A shots file with its own launcher
// imports this too. Needs PP_NS (the namespace) in the page. A set-up that wants a stage instead passes
// { stage = key } to startRun.
export const openDungeonLua = (key) =>
  `do local k = "${key}"; local d = PP_NS.db.profile.dungeons; d[k] = d[k] or { clears = 0 }; PP_NS.Stages.markCleared(d[k], k) end`;

// opts.scale: the emulated UI scale (default 1; 0.64 is the smallest the client allows).
export async function launch(outDir, tag = 'sfk', opts = {}) {
  const OUT = path.resolve(REPO, outDir);
  const PROFILE = path.join(REPO, '_scratch', 'edge-profile-shots-' + tag);
  fs.rmSync(PROFILE, { recursive: true, force: true });
  fs.mkdirSync(OUT, { recursive: true });
  fs.mkdirSync(PROFILE, { recursive: true });
  const candidates = [
    'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
  ];
  const BROWSER = candidates.find((p) => fs.existsSync(p));
  if (!BROWSER) throw new Error('no Edge/Chrome found');
  const page = pathToFileURL(path.join(REPO, 'tools', 'emulator', 'dist', 'index.html')).href + '?addon=PuzzlesPeons&scale=' + (opts.scale || 1) + '&res=1366x768';
  const browser = spawn(BROWSER, ['--headless=new', '--disable-gpu', '--remote-debugging-port=0', `--user-data-dir=${PROFILE}`,
    '--window-size=1500,1000', '--force-device-scale-factor=1.5', '--allow-file-access-from-files', '--no-first-run', page], { stdio: 'ignore' });
  let port = null;
  for (let i = 0; i < 100 && !port; i++) {
    await sleep(100);
    try { port = fs.readFileSync(path.join(PROFILE, 'DevToolsActivePort'), 'utf8').split('\n')[0].trim(); } catch { /* not yet */ }
  }
  if (!port) { browser.kill(); throw new Error('browser did not report a DevTools port'); }
  let target = null;
  for (let i = 0; i < 50 && !target; i++) {
    const list = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
    target = list.find((t) => t.type === 'page' && t.url.startsWith('file:'));
    if (!target) await sleep(100);
  }
  const ws = new WebSocket(target.webSocketDebuggerUrl);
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
  const h = { failed: 0, OUT, sleep, evaluate };
  h.shot = async (name, waitMs = 250, pad = 6) => {
    await sleep(waitMs);
    const r = await evaluate('T.rect()');
    if (!r) throw new Error('window not in the DOM for ' + name);
    const clip = { x: Math.max(0, r.x - pad), y: Math.max(0, r.y - 6), width: r.width + 2 * pad, height: r.height + 12, scale: 1 };
    const res = await send('Page.captureScreenshot', { format: 'png', clip });
    fs.writeFileSync(path.join(OUT, name + '.png'), Buffer.from(res.result.data, 'base64'));
    console.log('shot ' + name);
  };
  // The whole emulated screen (for things outside the window, such as a toast while it is closed).
  h.shotScreen = async (name, waitMs = 250) => {
    await sleep(waitMs);
    const r = await evaluate(`(() => { const e = document.getElementById('stage'); const r = e.getBoundingClientRect(); return { x: r.x, y: r.y, width: r.width, height: r.height }; })()`);
    const res = await send('Page.captureScreenshot', { format: 'png', clip: { ...r, scale: 1 } });
    fs.writeFileSync(path.join(OUT, name + '.png'), Buffer.from(res.result.data, 'base64'));
    console.log('shot ' + name);
  };
  h.lua = (c) => evaluate(`T.lua(${JSON.stringify(c)})`);
  h.openDungeon = (key) => h.lua(openDungeonLua(key) + ' return 1');
  h.expect = (cond, what) => { if (!cond) { h.failed++; console.log('FAIL ' + what); } return !!cond; };
  h.setPaused = (on) => evaluate(`(() => { const b = document.getElementById('pause'); const isOn = b.classList.contains('on'); if (isOn !== ${on}) b.click(); return true; })()`);
  h.adv = async (ms) => { await evaluate(`T.w().advance(${ms}); true`); await sleep(60); };
  h.advUntil = async (cond, maxMs = 6000, step = 50) => {
    for (let t = 0; t < maxMs; t += step) { if (await h.lua(cond)) return t; await h.adv(step); }
    return maxMs;
  };
  const GRAB = `
    local function find(f) local i = 1 while true do local n, v = debug.getupvalue(f, i); if not n then break end; if n == "ns" then return v end; i = i + 1 end end
    local UI = select(2, debug.getupvalue(SlashCmdList.PUZZLESPEONS, 2))
    for k, v in pairs(UI) do if type(v) == "function" then local ns = find(v); if ns then PP_NS = ns; break end end end
    return PP_NS ~= nil`;
  h.centerOf = async (expr) => {
    const s = await h.lua(`local f = ${expr}; local x, y = f:GetCenter(); local sc = f:GetEffectiveScale() / UIParent:GetEffectiveScale(); return string.format("%f,%f", x * sc, y * sc)`);
    return s.split(',').map(Number);
  };
  h.hover = async (expr) => { const [x, y] = await h.centerOf(expr); await evaluate(`T.w().mouseMove(${x}, ${y}); T.w().advance(150); true`); };
  h.click = async (expr) => { const [x, y] = await h.centerOf(expr); await evaluate(`T.w().click(${x}, ${y}); T.w().advance(50); true`); };
  h.wheel = async (expr, delta, n = 1) => {
    const [x, y] = await h.centerOf(expr);
    await evaluate(`T.w().mouseMove(${x}, ${y}); T.w().advance(30); for (let k = 0; k < ${n}; k++) { T.w().mouseWheel(${delta}); T.w().advance(16); } true`);
  };
  h.unhover = () => evaluate('T.w().mouseMove(5, 5); T.w().advance(50); true');
  // #76: the index of `key`'s Home card, wheeling the list (down first, then up) until it is on screen; 0 when it never is.
  // A longer chain moves cards off the three visible rows, so scripts written for a shorter one look it up this way.
  h.seekCell = async (key) => {
    const find = () => h.lua(`for i, c in ipairs(PP_SCREEN.home.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
    for (const dir of [-1, 1]) {
      for (let n = 0; n < 14; n++) {
        const i = await find();
        if (i > 0) { await h.repaint('home'); return i; }
        await h.wheel('PP_SCREEN.home.list', dir, 1);
        await h.unhover();
      }
    }
    await h.repaint('home');
    return find();
  };
  // A static region that comes back exactly where it was stays display:none in the DOM: nudge its alpha.
  h.repaint = (name) => h.lua(`PP_NUDGE = (rawget(_G, "PP_NUDGE") == 0.99) and 1 or 0.99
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
  h.goHome = async () => { await evaluate(`T.clickText('Dungeons')`); await sleep(150); await h.repaint('home'); };
  h.start = async (starter = 'peon') => {
    const squad = { murloc: 0, kobold: 1, peon: 2 }[starter];
    await evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
    await sleep(1500);
    await evaluate(`T.clickText('Choose', ${squad}); T.clickText('Recruit them')`);
    await sleep(2600);
    await evaluate(`T.clickText('To the dungeons!')`);
    await sleep(400);
    h.expect(await h.lua(GRAB), 'namespace grabbed');
    // #73: the starter's first Home stamps the Innkeeper's Ledger and opens its page. The shots that are not about the
    // ledger close it and turn the daily stamp off (opts.ledger keeps it).
    if (!opts.ledger) await h.lua('if PP_NS.LedgerUI then PP_NS.LedgerUI.AUTO = false; PP_NS.LedgerUI.Close() end return 1');
    h.expect(await h.lua(SCREENS), 'screen frames found');
  };
  h.cellXY = async (i) => {
    const s = await h.lua(`local f = PP_NS.Screens.battle._state().view.frame; local sc = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
      local l, t, w, hh = f:GetLeft() * sc, f:GetTop() * sc, f:GetWidth() * sc, f:GetHeight() * sc
      local col, row = (${i} - 1) % 6, math.floor((${i} - 1) / 6)
      return string.format("%f,%f", l + (col + 0.5) * w / 6, t - (row + 0.5) * hh / 5)`);
    return s.split(',').map(Number);
  };
  // A real drag through cells. With the page clock paused, advance() is the only time that passes.
  h.drag = async (cells) => {
    const [x0, y0] = await h.cellXY(cells[0]);
    await evaluate(`T.w().mouseMove(${x0}, ${y0}); T.w().mouseDown(${x0}, ${y0}); T.w().advance(30); true`);
    for (const c of cells.slice(1)) {
      const [x, y] = await h.cellXY(c);
      await evaluate(`T.w().mouseMove(${x}, ${y}); T.w().advance(40); true`);
    }
    const [x1, y1] = await h.cellXY(cells[cells.length - 1]);
    await evaluate(`T.w().mouseUp(${x1}, ${y1}); T.w().advance(30); true`);
  };
  h.close = async () => {
    const errs = await evaluate('T.errors()');
    if (errs.length) h.failed++;
    console.log(JSON.stringify({ out: OUT, errs, failed: h.failed }));
    try { ws.close(); } catch { /* ignore */ }
    browser.kill();
    return h.failed;
  };
  h.kill = () => { try { ws.close(); } catch { /* ignore */ } browser.kill(); };
  return h;
}
