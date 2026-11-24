// End-to-end playthrough in the emulator with real mouse input: open the window, pick a starter, start a dungeon,
// play whole runs by dragging orbs at the board's screen coordinates, /reload mid-run and mid-presentation,
// finish on the results screen and check rewards were granted exactly once.
// Usage (repo root): node tools/qa/playthrough.mjs [starter=kobold] [dungeon=elwynn] [runs=2] [--scale=0.64]
//                    [--anim=full|reduced|minimal]
// Input lock = ms from mouse-up until the battle is idle again (not busy, not dragging, board not animating),
// polled every 100 ms. Moves that change floor are reported apart; moves followed by a /reload or an Esc
// (their presentation is dropped) and the skip-then-drag probe are excluded.
import path from 'node:path';
import { createWorld, loadAddonDir, memoryStore, REPO_ROOT } from '../emulator/src/node/index.js';

const args = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const flags = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => a.slice(2).split('=')));
const STARTER = args[0] || 'kobold';
const DUNGEON = args[1] || 'elwynn';
const RUNS = Number(args[2] || 2);
const UI_SCALE = Number(flags.scale || 0.64);
const ANIM = flags.anim || 'full';

const addon = loadAddonDir(process.env.PP_ADDON_DIR || path.join(REPO_ROOT, 'PuzzlesPeons'));
addon.toc += '\n_Probe.lua\n';
addon.files['_Probe.lua'] = `local ADDON, ns = ...
PP_NS = ns
-- Trace hooks (read by --trace): board resolve seconds and the event types of the last move.
local G = ns.Game
if G and G.submitMove then
  local orig = G.submitMove
  G.submitMove = function(...)
    local ev, why = orig(...)
    local t = {}
    for _, e in ipairs(ev or {}) do t[#t + 1] = e.type end
    PP_EVENTS = table.concat(t, " ")
    PP_BOARD_T = 0
    local S = ns.Screens.battle._state and ns.Screens.battle._state()
    local V = S and S.view and getmetatable(S.view).__index
    if V and not V.ppHooked then
      V.ppHooked = true
      local ps = V.PlaySteps
      V.PlaySteps = function(...) local d = ps(...); PP_BOARD_T = (PP_BOARD_T or 0) + d; return d end
    end
    return ev, why
  end
end
`;

// #73: the Innkeeper's Ledger's daily stamp stays off here, as in the scenarios (tools/qa/lib.mjs LEDGER_OFF).
if (addon.files['UI/Ledger.lua']) addon.files['UI/Ledger.lua'] = addon.files['UI/Ledger.lua'].split('UIL.AUTO = true').join('UIL.AUTO = false');
const store = memoryStore();
const w = createWorld({ addon, store, uiScale: UI_SCALE });

let checks = 0, failed = 0;
const check = (cond, what) => { checks++; if (!cond) { failed++; console.log('FAIL: ' + what); } };
const lua1 = (code) => { const out = w.lua(code); return out ? out[0] : undefined; };
const errorsSince = (where) => {
  const errs = w.getErrors();
  if (errs.length) {
    failed++;
    console.log(`FAIL: Lua error(s) during ${where}`);
    for (const e of errs.slice(0, 3)) console.log('   ' + e.message + '\n' + String(e.stack).split('\n').slice(0, 8).join('\n'));
    w.clearErrors();
  }
};
const exact = (s) => w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === s);
const clickText = (s, nth = 0) => {
  const hits = exact(s);
  if (!hits[nth]) return false;
  w.click(...w.centerOf(hits[nth].parent));
  return true;
};
const screen = () => lua1('return PP_NS.UI.current');
// One-time hint flags (profile.tutorial) may only flip while that hint is on screen: a flag that flips
// while the hint is hidden (e.g. spent and hidden in the same frame) is a hint the player never saw.
let hintFlags = null;
const hintsSeen = new Set();
const pollHints = (where) => {
  const s = lua1(`local t = PuzzlesPeonsDB.profile and PuzzlesPeonsDB.profile.tutorial or {}; local S = PP_NS.Screens.battle._state and PP_NS.Screens.battle._state()
    local keys = {} for k, v in pairs(t) do if v == true then keys[#keys + 1] = k end end table.sort(keys)
    return table.concat(keys, ",") .. "|" .. tostring(S and S.hintKey) .. "|" .. tostring(S and S.hint:IsShown())`);
  if (!s) return;
  const [flagStr, key, shown] = s.split('|');
  const flags = new Set(flagStr ? flagStr.split(',') : []);
  if (hintFlags) {
    for (const f of flags) {
      if (!hintFlags.has(f) && f !== 'drag') {
        hintsSeen.add(f);
        check(key === f && shown === 'true', `hint '${f}' was on screen when its flag was set (${where}; showing '${key}', ${shown})`);
      }
    }
  }
  hintFlags = flags;
};
const settle = (ms = 6000) => {
  // Advance until the battle screen reports idle (no drag, no animation, no queued presentation) or ms elapse.
  for (let t = 0; t < ms; t += 100) {
    w.advance(100);
    pollHints('settle');
    const busy = lua1('local S = PP_NS.Screens.battle._state and PP_NS.Screens.battle._state(); if not S then return false end; return (S.busy or (S.view and (S.view:IsDragging() or S.view:IsAnimating()))) and true or false');
    if (busy === false && t > 300) return t;
  }
  return ms;
};

// Greedy planner in the addon's own Lua: sample random paths on a copy of the board, score by combos (no skyfall),
// prefer attributes the team uses. Returns a flat list of cell indices.
const PLAN = `
local ns = PP_NS
local Board, RNG = ns.Board, ns.RNG
local run = PuzzlesPeonsDB.run
if not run then return nil end
local rng = RNG.new(PP_SEED or 7)
PP_SEED = (PP_SEED or 7) + 101
local attrs = {}
for _, m in ipairs(run.team) do attrs[m.attr] = true end
local lowHp = run.hp < run.maxHp * 0.5
local best, bestScore = nil, -1
for k = 1, 400 do
  local b = Board.copy(run.board)
  local start = run.startCell or rng:int(1, Board.size(run.board))   -- a forced start (#25)
  local path = { start }
  local cur = start
  local len = rng:int(3, 14)
  for s = 1, len do
    local c, r = Board.cr(b, cur)
    local nc, nr = c + rng:int(-1, 1), r + rng:int(-1, 1)
    if Board.inBounds(b, nc, nr) then
      local nxt = Board.idx(b, nc, nr)
      if nxt ~= cur and nxt ~= path[#path - 1] then path[#path + 1] = nxt; cur = nxt end
    end
  end
  -- Locked orbs (#18) are walls: a path that touches one is not a legal move.
  local walled = false
  for _, cell in ipairs(path) do if Board.isWall(run.board, cell) then walled = true end end
  if #path >= 2 and not walled then
    Board.applyPath(b, path)
    local res = Board.resolve(b, RNG.new(1), { noSkyfall = true })
    local score = 0
    for _, combo in ipairs(res.combos) do
      score = score + 10
      if attrs[combo.type] then score = score + 4 + combo.count end
      if combo.type == "heal" and lowHp then score = score + 12 end
    end
    if score > bestScore then best, bestScore = path, score end
  end
end
return table.concat(best, ",")
`;

// Board geometry in UIParent units, from the BoardView frame (384x320 at cell 64, scaled with the window).
const boardRect = () => {
  const frame = w.findFrames((f) => f.isVisible && f.isVisible() && f.mouseEnabled && ((Math.abs(f.GetWidth() - 384) < 0.5 && Math.abs(f.GetHeight() - 320) < 0.5) || (Math.abs(f.GetWidth() - 371) < 0.5 && Math.abs(f.GetHeight() - 318) < 0.5)))[0];
  if (!frame) return null;
  return w.uiRect(frame);
};
const cellCenter = (rect, i) => {
  const cols = rect.width / rect.height > 1.18 ? 6 : 7;   // 384x320 (6x5) or 371x318 (7x6)
  const c = (i - 1) % cols, r = Math.floor((i - 1) / cols);
  const cs = rect.width / cols;
  return [rect.left + (c + 0.5) * cs, rect.top - (r + 0.5) * cs];
};
const drag = (cells, opts = {}) => {
  const rect = boardRect();
  if (!rect) throw new Error('no board on screen');
  let [x, y] = cellCenter(rect, cells[0]);
  w.mouseMove(x, y); w.mouseDown(x, y); w.advance(16);
  for (let k = 1; k < cells.length; k++) {
    const [tx, ty] = cellCenter(rect, cells[k]);
    const steps = opts.fast ? 1 : 4;
    for (let s = 1; s <= steps; s++) {
      w.mouseMove(x + (tx - x) * s / steps, y + (ty - y) * s / steps);
      w.advance(16);
    }
    x = tx; y = ty;
    if (opts.trace) console.log('   step', k, lua1('local S = PP_NS.Screens.battle._state(); return tostring(S.view:IsDragging()) .. " swaps=" .. tostring(S.view.swaps) .. " t=" .. tostring(S.view.timeLeft or S.view.remaining)'));
    if (opts.stopAfter && k >= opts.stopAfter) return;
  }
  w.mouseUp(x, y);
  w.advance(16);
};

// ---------------------------------------------------------------------------------------------------------------
console.log(`== open, choose starter ${STARTER} (UI scale ${UI_SCALE})`);
errorsSince('load');
w.runSlash('/pp');
w.advance(200);
check(screen() === 'starter', 'starter screen, got ' + screen());
const squadIndex = { murloc: 0, kobold: 1, peon: 2 }[STARTER];
check(clickText('Choose', squadIndex), 'click Choose');
w.advance(100);
clickText('Recruit them');
w.advance(3000);
errorsSince('starter');
check(lua1('return PuzzlesPeonsDB.profile.starter') === STARTER, 'starter committed');
lua1(`PuzzlesPeonsDB.settings.anim = "${ANIM}"; return 1`);
console.log(`   anim = ${lua1('return PuzzlesPeonsDB.settings.anim')}`);
clickText('To the dungeons!');
w.advance(300);
check(screen() === 'home', 'home, got ' + screen());

const dungeonName = { elwynn: 'Elwynn Forest', westfall: 'Westfall', deadmines: 'The Deadmines', shadowfang: 'Shadowfang Keep',
  blackfathom: 'Blackfathom Deeps', gnomeregan: 'Gnomeregan' }[DUNGEON];
const totals = [];
const allLocks = [], allFloorLocks = [];
for (let runNo = 1; runNo <= RUNS; runNo++) {
  console.log(`== run ${runNo}: ${dungeonName}`);
  const goldBefore = lua1('return PuzzlesPeonsDB.profile.gold');
  // Start through the UI: select the dungeon card then press its start button.
  // #64: the card's Start plays the dungeon's frontier stage (a new profile's Elwynn is Northshire Valley, then the next stage).
  const started = lua1(`local st = PP_NS.Stages.frontier(PuzzlesPeonsDB.profile, "${DUNGEON}")
    local run, why = PP_NS.Game.startRun(PuzzlesPeonsDB, "${DUNGEON}", nil, { stage = st and PP_NS.Stages.runKey(st) })
    if run then PP_NS.UI.Show("battle"); return "ok" end; return tostring(why)`);
  check(started === 'ok', 'startRun: ' + started);
  w.advance(1500);
  errorsSince('start run');
  check(screen() === 'battle', 'battle screen, got ' + screen());
  const runId = lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.id');
  let turns = 0, reloaded = false, cancelled = false, escaped = false, skipProbed = false;
  const locks = [], floorLocks = [];
  let prev = null; // { kind: 'move' | 'excluded', floor }
  const floorNow = () => lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.floor or -1');
  while (lua1('return PuzzlesPeonsDB.run ~= nil') && turns < 80) {
    const lockMs = settle(20000);
    if (prev && prev.kind === 'move') {
      const f = floorNow();
      if (f !== -1) (f !== prev.floor ? floorLocks : locks).push(lockMs);
      if ('trace' in flags) console.log(`   move ${turns}: lock ${lockMs} ms, board ${lua1('return string.format("%d", (PP_BOARD_T or 0) * 1000)')} ms, events: ${lua1('return PP_EVENTS or ""')}${f !== prev.floor ? ' (floor change)' : ''}`);
    }
    prev = null;
    const plan = lua1(PLAN);
    if (!plan) break;
    const cells = plan.split(',').map(Number);
    const turnBefore = lua1('return PuzzlesPeonsDB.run.turn');
    if (!cancelled && turns === 1) {
      // Pick up and release without moving: no turn passes.
      drag([cells[0]]);
      w.advance(200);
      pollHints('after a cancelled pickup');
      check(lua1('return PuzzlesPeonsDB.run.turn') === turnBefore, 'zero-swap pickup does not consume a turn');
      cancelled = true;
    }
    if (!escaped && turns === 3) {
      if (flags.debug) console.log('   pre: ' + lua1('local S = PP_NS.Screens.battle._state(); return "busy=" .. tostring(S.busy) .. " input=" .. tostring(S.view.inputEnabled) .. " anim=" .. tostring(S.view:IsAnimating()) .. " screen=" .. tostring(PP_NS.UI.current) .. " shown=" .. tostring(S.frame:IsVisible())'));
      // Esc mid-drag after swaps commits the move (deliberate close), then reopen resumes the battle.
      drag(cells, { stopAfter: Math.max(1, cells.length - 2), trace: !!flags.debug });
      const dbg = lua1('local S = PP_NS.Screens.battle._state(); return tostring(S.view:IsDragging()) .. " swaps=" .. tostring(S.view.swaps)');
      if (flags.debug) console.log('   before Esc: dragging=' + dbg);
      w.keyDown('Escape'); w.keyUp('Escape');
      if (flags.debug) console.log('   after Esc: shown=' + lua1('return PuzzlesPeonsFrame:IsShown()') + ' reason=' + lua1('return tostring(PP_NS.UI.hideReason)'));
      w.advance(100);
      check(lua1('return PuzzlesPeonsFrame:IsShown()') === false, 'Esc closed the window');
      const after = lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.turn or -1');
      check(after === -1 || after === turnBefore + 1, `Esc mid-drag committed the move (turn ${turnBefore} -> ${after})`);
      w.mouseUp(0, 0);
      w.runSlash('/pp');
      w.advance(500);
      escaped = true; turns++;
      errorsSince('esc mid-drag');
      continue;
    }
    const floorBefore = floorNow();
    drag(cells, { fast: turns % 3 === 2 });
    turns++;
    prev = { kind: 'move', floor: floorBefore };
    if (!skipProbed && turns === 5 && lua1('return PuzzlesPeonsDB.run ~= nil')) {
      // A mouse-down on the board mid-presentation skips it and starts a drag on the committed board.
      // (+300 ms is in the attack phase at full speed; minimal is over by then, so probe it earlier.)
      w.advance(ANIM === 'minimal' ? 32 : 300);
      const busy = lua1('return PP_NS.Screens.battle._state().busy == true');
      const snap = lua1('local r = PuzzlesPeonsDB.run; return r.turn .. ":" .. PP_NS.Board.serialize(r.board)');
      const rect = boardRect();
      const [x, y] = cellCenter(rect, 15);
      w.mouseMove(x, y); w.mouseDown(x, y); w.advance(16);
      const st = lua1('local S = PP_NS.Screens.battle._state(); return tostring(S.view:IsDragging()) .. " busy=" .. tostring(S.busy) .. " seq=" .. tostring(S.seq:IsRunning())');
      const snap2 = lua1('local r = PuzzlesPeonsDB.run; return r.turn .. ":" .. PP_NS.Board.serialize(r.board)');
      const shown = lua1('local S = PP_NS.Screens.battle._state(); local b = {} for i = 1, 30 do b[i] = S.view:GetCells()[i] or "-" end return table.concat(b, ",")');
      const model = lua1('local r = PuzzlesPeonsDB.run; local b = {} for i = 1, 30 do b[i] = r.board.cells[i] or "-" end return table.concat(b, ",")');
      check(busy === true, 'skip probe: presentation was still playing at +300 ms');
      check(st === 'true busy=false seq=false', 'mouse-down on the board mid-presentation skips and starts a drag, got ' + st);
      check(snap === snap2, 'skip + drag leaves the committed run unchanged');
      check(shown === model, 'the drag starts on the committed board');
      w.mouseUp(x, y); w.advance(16); // zero-swap release: no turn
      check(lua1('return PuzzlesPeonsDB.run.turn') === Number(snap.split(':')[0]), 'zero-swap release after the skip passes no turn');
      skipProbed = true;
      prev = null;
      errorsSince('skip then drag');
    }
    if (lua1('return PuzzlesPeonsDB.run == nil')) {
      // The run ended on this move: a mouse-down on the board mid-presentation must not start a drag.
      w.advance(200);
      const rect = boardRect();
      if (rect) {
        const [x, y] = cellCenter(rect, 15);
        w.mouseMove(x, y); w.mouseDown(x, y); w.advance(16);
        check(lua1('local S = PP_NS.Screens.battle._state(); return S.view:IsDragging()') === false, 'no drag once the run has ended');
        w.mouseUp(x, y); w.advance(16);
      }
      errorsSince('mouse-down after the last move');
    }
    if (!reloaded && turns === 2) {
      // Reload in the middle of the presentation: the committed state must survive unchanged.
      w.advance(250);
      const snapshot = lua1('local r = PuzzlesPeonsDB.run; if not r then return "none" end; return r.turn .. ":" .. r.hp .. ":" .. PP_NS.Board.serialize(r.board) .. ":" .. string.format("%d", r.rng)');
      w.reload();
      w.runSlash('/pp');
      w.advance(500);
      errorsSince('reload mid-presentation');
      const after = lua1('local r = PuzzlesPeonsDB.run; if not r then return "none" end; return r.turn .. ":" .. r.hp .. ":" .. PP_NS.Board.serialize(r.board) .. ":" .. string.format("%d", r.rng)');
      check(after === snapshot, `run identical across /reload\n   before ${snapshot}\n   after  ${after}`);
      check(screen() === 'battle' || screen() === 'results', 'resumed into battle/results, got ' + screen());
      reloaded = true;
      prev = null;
    }
    errorsSince(`turn ${turns}`);
  }
  settle(15000);
  w.advance(3000);
  const stats = (xs) => {
    const s = [...xs].sort((a, b) => a - b);
    if (!s.length) return 'n=0';
    return `n=${s.length} median ${s[s.length >> 1]}, p90 ${s[Math.floor(s.length * 0.9)]}, max ${s[s.length - 1]}`;
  };
  console.log(`   input lock after a move (ms) [anim ${ANIM}]: ${stats(locks)}`);
  console.log(`   input lock after a floor change (ms) [anim ${ANIM}]: ${stats(floorLocks)}`);
  allLocks.push(...locks); allFloorLocks.push(...floorLocks);
  const result = lua1('local r = PuzzlesPeonsDB.lastResult; return r and (r.result or r.outcome or "?") or "none"');
  console.log(`   finished after ${turns} moves: ${result}; screen ${screen()}`);
  check(result !== 'none', 'a result is pending');
  check(screen() === 'results', 'results screen, got ' + screen());
  const claimed = lua1(`return PuzzlesPeonsDB.profile.claimed["${runId}"] == true`);
  check(claimed, 'run claimed');
  const goldAfter = lua1('return PuzzlesPeonsDB.profile.gold');
  // Reload on the results screen must not grant again.
  w.reload(); w.runSlash('/pp'); w.advance(800);
  errorsSince('reload on results');
  check(lua1('return PuzzlesPeonsDB.profile.gold') === goldAfter, 'no double reward after reload');
  check(screen() === 'results', 'results again after reload, got ' + screen());
  for (let k = 0; k < 20 && screen() === 'results'; k++) { w.click(...w.centerOf('PuzzlesPeonsFrame')); w.advance(400); if (clickText('Continue')) break; }
  w.advance(500);
  check(lua1('return PuzzlesPeonsDB.lastResult == nil') === true, 'result acknowledged');
  totals.push({ run: runNo, turns, result, gold: goldAfter - goldBefore });
  errorsSince('results');
}

console.log(`   one-time hints shown: ${[...hintsSeen].join(', ') || 'none'}`);
console.log('== combat auto-hide');
w.runSlash('/pp'); w.advance(200);
w.setCombat(true); w.advance(100);
check(lua1('return PuzzlesPeonsFrame:IsShown()') === false, 'hidden on combat');
w.setCombat(false); w.advance(100);
check(lua1('return PuzzlesPeonsFrame:IsShown()') === false, 'stays hidden after combat by default');
errorsSince('combat');

{
  const stats = (xs) => {
    const s = [...xs].sort((a, b) => a - b);
    if (!s.length) return 'n=0';
    return `n=${s.length} median ${s[s.length >> 1]}, p90 ${s[Math.floor(s.length * 0.9)]}, max ${s[s.length - 1]}`;
  };
  console.log(`LOCK all runs [anim ${ANIM}] moves: ${stats(allLocks)} | floor changes: ${stats(allFloorLocks)}`);
}
console.log(JSON.stringify(totals));
console.log(`${checks - failed}/${checks} checks passed`);
process.exit(failed ? 1 : 0);
