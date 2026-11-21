// Screenshots of the Creature Book (#36): a fresh save (four starters owned, everything else unknown), the unknown
// card and its detail, the three modes, a late save with owned and seen creatures (detail panel, tooltips, the
// grouped headers). Same harness as tools/qa/shots_shell.mjs: headless Edge over the DevTools protocol, real mouse
// events, Lua only to read state and set up the profile.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_book.mjs [outDir=_scratch/shots-book] [starter=peon]
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { pathToFileURL, fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const OUT = path.resolve(REPO, process.argv[2] || '_scratch/shots-book');
const STARTER = process.argv[3] || 'peon';
const PROFILE = path.join(REPO, '_scratch', 'prof-shots_book');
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
  const clickText = async (s) => { await evaluate(`T.clickText(${JSON.stringify(s)})`); await sleep(150); };
  // The book screen's frame, found once it has been shown (see shots_rev2.mjs on PP_SCREEN).
  const SCREENS = `
    PP_SCREEN = rawget(_G, "PP_SCREEN") or {}
    for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do
      if c:IsShown() and c.grid and c.detail and c.mode then PP_SCREEN.book = c end
    end
    return PP_SCREEN.book ~= nil`;

  const squad = { murloc: 0, kobold: 1, peon: 2 }[STARTER];
  await evaluate(`localStorage.clear(); T.w().runSlash('/pp')`);
  await sleep(1500);
  await evaluate(`T.clickText('Choose', ${squad}); T.clickText('Recruit them')`);
  await sleep(2600);
  await evaluate(`T.clickText('To the dungeons!')`);
  await sleep(400);
  await expect(await lua(GRAB), 'namespace grabbed');

  // 1. A fresh save: four owned starters, the leader's evolution seen, everything else unknown.
  await click('PP_NS.UI.frame.nav.buttons.book');
  await sleep(300);
  await expect(await lua(SCREENS), 'the book screen is on');
  const B = 'PP_SCREEN.book';
  await shot('book-01-fresh-all', 300);
  // The first unknown card: hover, then open it.
  const unknownCell = await lua(`for i, row in ipairs(${B}.grid.cells) do if row:IsVisible() then
      for j, c in ipairs(row.cards) do if c:IsVisible() and c.entry and c.entry.state == "unknown" then return i .. "," .. j end end end end return nil`);
  await expect(!!unknownCell, 'an unknown card is on screen');
  const [ui, uj] = unknownCell.split(',');
  await hover(`${B}.grid.cells[${ui}].cards[${uj}]`);
  await shot('book-02-unknown-tooltip', 150, 340);
  await click(`${B}.grid.cells[${ui}].cards[${uj}]`);
  await unhover();
  await shot('book-03-unknown-detail', 200);
  // The seen evolution (the starter leader's next form).
  const seenCell = await lua(`for i, row in ipairs(${B}.grid.cells) do if row:IsVisible() then
      for j, c in ipairs(row.cards) do if c:IsVisible() and c.entry and c.entry.state == "seen" then return i .. "," .. j end end end end return nil`);
  if (seenCell) {
    const [si, sj] = seenCell.split(',');
    await hover(`${B}.grid.cells[${si}].cards[${sj}]`);
    await shot('book-04-seen-evolution-tooltip', 150, 340);
    await click(`${B}.grid.cells[${si}].cards[${sj}]`);
    await unhover();
    await shot('book-05-seen-evolution-detail', 200);
  }
  await clickText('By dungeon');
  await unhover();
  await shot('book-06-fresh-by-dungeon', 200);
  await clickText('By family');
  await unhover();
  await shot('book-07-fresh-by-family', 200);

  // 2. A late save: Elwynn and Westfall cleared, the Deadmines open, recruits and a seen-but-not-owned boss.
  await lua(`local ns = PP_NS; local p = ns.db.profile
    local function give(key, level, skill) local uid = ns.Profile.addCreature(p, key, 0); p.collection[uid].level = level; p.collection[uid].skill = skill or 0; return uid end
    give("hogger", 14, 1); give("timber_wolf", 9, 2); give("kobold_vermin", 7); give("harvest_golem", 11); give("riverpaw_mystic", 10)
    give("defias_bandit", 8); give("water_elemental", 12)
    for _, e in pairs(p.collection) do if e.level < 9 then e.level = 9 end end
    p.dungeons.elwynn = { unlocked = true, clears = 6, best = 11 }
    p.dungeons.westfall = { unlocked = true, clears = 2, best = 16 }
    p.dungeons.deadmines = { unlocked = true, clears = 0 }
    p.medals = { elwynn = { cleared = true, swift = true }, westfall = { cleared = true } }
    p.seen = nil
    ns.Profile.repair(p)
    for _, k in ipairs({ "defias_pillager", "black_whelp", "rhahkzor" }) do ns.Profile.markSeen(p, k) end
    p.gold = 2300
    ns.UI.Refresh(); return 1`);
  await clickText('All');
  await unhover();
  // Open on the owned boss.
  await lua(`${B}:Select("hogger"); ${B}:ShowSelected(); return 1`);
  await shot('book-08-late-owned-boss', 300);
  // A seen boss that was never recruited (met in the Deadmines).
  await lua(`${B}:Select("rhahkzor"); ${B}:ShowSelected(); return 1`);
  await shot('book-09-late-seen-boss', 300);
  // A base form owned through its evolution.
  await lua(`local ns = PP_NS; local p = ns.db.profile
    for _, e in pairs(p.collection) do if e.key == "orc_peon" or e.key == "murloc_tidehunter" or e.key == "kobold_geomancer" then e.key = ns.Creatures[e.key].evolvesTo; e.level = 14 end end
    ns.Profile.repair(p); ns.UI.Refresh(); ${B}:Select("${STARTER === 'murloc' ? 'murloc_tidehunter' : STARTER === 'kobold' ? 'kobold_geomancer' : 'orc_peon'}"); ${B}:ShowSelected(); return 1`);
  await shot('book-10-late-owned-as-evolution', 300);
  // Tooltips on the late save: an owned card, the count, the places line.
  const ownedCell = await lua(`for i, row in ipairs(${B}.grid.cells) do if row:IsVisible() then
      for j, c in ipairs(row.cards) do if c:IsVisible() and c.entry and c.entry.state == "owned" then return i .. "," .. j end end end end return nil`);
  if (ownedCell) {
    const [oi, oj] = ownedCell.split(',');
    await hover(`${B}.grid.cells[${oi}].cards[${oj}]`);
    await shot('book-11-late-owned-card-tooltip', 150, 340);
  }
  await hover(`${B}.countHit`);
  await shot('book-12-count-tooltip', 150, 340);
  await hover(`${B}.detail.placesHit`);
  await shot('book-13-places-tooltip', 150, 340);
  await unhover();
  await clickText('By dungeon');
  await unhover();
  await shot('book-14-late-by-dungeon', 200);
  const headCell = await lua(`for i, row in ipairs(${B}.grid.cells) do if row:IsVisible() and row.head:IsShown() then return i end end return nil`);
  if (headCell) {
    await hover(`${B}.grid.cells[${headCell}].head`);
    await shot('book-15-group-header-tooltip', 150, 340);
    await unhover();
  }
  await evaluate(`const [x, y] = ${JSON.stringify(await centerOf(`${B}.grid`))}; T.w().mouseMove(x, y); for (let k = 0; k < 4; k++) { T.w().mouseWheel(-1); T.w().advance(16); } true`);
  await unhover();
  await shot('book-16-late-by-dungeon-scrolled', 200);
  await clickText('By family');
  await unhover();
  await shot('book-17-late-by-family', 200);

  const errors = await evaluate('T.errors()');
  await expect(errors.length === 0, 'no Lua errors: ' + errors.join(' | '));
  console.log(failed ? `FAILED (${failed})` : 'ALL PASSED');
} finally {
  if (ws) ws.close();
  browser.kill();
}
process.exit(failed ? 1 : 0);
