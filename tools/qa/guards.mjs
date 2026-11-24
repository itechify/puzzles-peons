// Per-frame error guards and idle CPU in the battle screen, in the emulator:
//  - a throwing tween in BoardView, a throwing Sequencer step and a throwing Battle tween are each reported
//    exactly once (geterrorhandler), their pending done callbacks still fire, and the frame stops ticking;
//  - the tutorial guide's pointer loops a few times, then OnUpdate stops while idle; hovering the board resumes it.
// Usage (repo root): node tools/qa/guards.mjs
import path from 'node:path';
import { createWorld, loadAddonDir, REPO_ROOT } from '../emulator/src/node/index.js';

const addon = loadAddonDir(path.join(REPO_ROOT, 'PuzzlesPeons'));
addon.toc += '\n_Probe.lua\n';
addon.files['_Probe.lua'] = 'local ADDON, ns = ...\nPP_NS = ns\n';
// #73: the Innkeeper's Ledger's daily stamp stays off here, as in the scenarios (tools/qa/lib.mjs LEDGER_OFF).
if (addon.files['UI/Ledger.lua']) addon.files['UI/Ledger.lua'] = addon.files['UI/Ledger.lua'].split('UIL.AUTO = true').join('UIL.AUTO = false');
const w = createWorld({ addon, uiScale: 0.64 });
const lua1 = (code) => { const out = w.lua(code); return out ? out[0] : undefined; };
let checks = 0, failed = 0;
const check = (cond, what) => { checks++; if (!cond) { failed++; console.log('FAIL: ' + what); } else console.log('ok   ' + what); };
const clickText = (s) => {
  const hit = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText() === s)[0];
  if (hit) w.click(...w.centerOf(hit.parent));
  return !!hit;
};

w.runSlash('/pp'); w.advance(200);
clickText('Choose'); clickText('Recruit them'); w.advance(3000); clickText('To the dungeons!'); w.advance(300);
// #64: a new profile's Elwynn is its first stage (the tutorial); the main stage waits for the stages before it.
lua1('assert(PP_NS.Game.startRun(PuzzlesPeonsDB, "elwynn", nil, { stage = "northshire" })); PP_NS.UI.Show("battle"); return 1');
w.advance(1500);
w.clearErrors();
lua1('S = PP_NS.Screens.battle._state(); V = S.view; return 1');

// 1. Tutorial guide: loops, then parks (no OnUpdate) until the cursor enters the board.
check(lua1('return V.guideActive == true'), 'tutorial guide is showing on floor 1');
w.advance(400);
check(lua1('return V.frame:GetScript("OnUpdate") ~= nil'), 'guide pointer animates at first');
w.advance(15000);
check(lua1('return V.guideParked == true and V.frame:GetScript("OnUpdate") == nil'), 'after a few loops the guide parks and OnUpdate stops');
const board = w.findFrames((f) => f.isVisible() && f.mouseEnabled && ((Math.abs(f.GetWidth() - 384) < 0.5 && Math.abs(f.GetHeight() - 320) < 0.5) || (Math.abs(f.GetWidth() - 371) < 0.5 && Math.abs(f.GetHeight() - 318) < 0.5)))[0];
const r = w.uiRect(board);
w.mouseMove(r.left - 30, r.top + 30); w.advance(50);
w.mouseMove(r.left + r.width / 2, r.top - r.height / 2); w.advance(50);
check(lua1('return V.guideParked == false and V.frame:GetScript("OnUpdate") ~= nil'), 'hovering the board resumes the pointer');
w.mouseMove(r.left - 30, r.top + 30);
lua1('V:HideGuide(); return 1');
w.advance(100);
check(lua1('return V.frame:GetScript("OnUpdate") == nil'), 'battle idle after the guide: no OnUpdate');

// 2. BoardView tick error.
w.clearErrors();
lua1('BV_DONE = 0; V.pendingDone[#V.pendingDone + 1] = function() BV_DONE = BV_DONE + 1 end; V:_tween(0.2, function(p) if p > 0.1 then error("boom-board") end end); return 1');
w.advance(500);
let errs = w.getErrors();
check(errs.length === 1 && /boom-board/.test(errs[0].message), `BoardView error reported once (got ${errs.length})`);
check(lua1('return BV_DONE') === 1, 'BoardView pending onDone fired once');
check(lua1('return V.awake == false and V.frame:GetScript("OnUpdate") == nil and not V:IsAnimating()'), 'BoardView went idle');
lua1('V:_tween(0.05, function() end); return 1'); w.advance(200);
check(w.getErrors().length === 1, 'BoardView animates again afterwards without new errors');

// 3. Sequencer step error.
w.clearErrors();
lua1('SEQ_DONE = 0; S.seq:Clear(); S.seq:Wait(0.05); S.seq:Add(function() error("boom-seq") end, 0.1); S.seq:Add(function() SEQ_AFTER = true end, 0); S.seq:Run(function() SEQ_DONE = SEQ_DONE + 1 end); return 1');
w.advance(500);
errs = w.getErrors();
check(errs.length === 1 && /boom-seq/.test(errs[0].message), `Sequencer error reported once (got ${errs.length})`);
check(lua1('return SEQ_DONE') === 1, 'Sequencer onDone fired once');
check(lua1('return S.seq:IsRunning() == false and not S.seq.driver:IsShown()'), 'Sequencer stopped');

// 4. Battle tweener error.
w.clearErrors();
lua1('TW_DONE = 0; S.tw:Add(0.2, function(p) if p > 0.1 then error("boom-tween") end end, function() TW_DONE = TW_DONE + 1 end); return 1');
w.advance(500);
errs = w.getErrors();
check(errs.length === 1 && /boom-tween/.test(errs[0].message), `Battle tweener error reported once (got ${errs.length})`);
check(lua1('return TW_DONE') === 1, 'Battle tween done callback fired once');
check(lua1('return #S.tw.list == 0 and not S.tw.frame:IsShown()'), 'Battle tweener stopped');

// 5. After all that, a normal move still plays and the screen goes idle.
w.clearErrors();
lua1('PP_NS.Screens.battle._sync(false); return 1');
w.advance(200);
check(lua1('return S.busy == false and V.inputEnabled == true'), 'battle accepts input again');

// 6. Drag input paths (real mouse events on the board).
const cell = (i) => { const rr = w.uiRect(board); const cs = rr.width / 6; const c = (i - 1) % 6, row = Math.floor((i - 1) / 6); return [rr.left + (c + 0.5) * cs, rr.top - (row + 0.5) * cs]; };
lua1(`PuzzlesPeonsDB.run.tutorial = nil; PP_NS.Screens.battle._sync(false)
  ORIG_FINISH = V.onMoveFinished; FIN = {}
  V.onMoveFinished = function(p, why) FIN[#FIN + 1] = table.concat(p, ",") .. ":" .. tostring(why) end
  ORIG_BTN = IsMouseButtonDown; return 1`);
w.advance(100);
// 6a. Missed mouse-up: the button reads as up on the next frame; the last movement still counts, once.
w.mouseMove(...cell(7)); w.mouseDown(...cell(7)); w.advance(16);
w.mouseMove(...cell(8)); w.advance(16);
w.mouseMove(...cell(9));
lua1('IsMouseButtonDown = function() return false end; return 1');
w.advance(16);
check(lua1('return table.concat(FIN, " | ")') === '7,8,9:release', 'missed mouse-up: the frame fallback releases with the last leg included, got ' + lua1('return table.concat(FIN, " | ")'));
lua1('IsMouseButtonDown = ORIG_BTN; return 1');
w.mouseUp(...cell(9)); w.advance(16); w.advance(16);
check(lua1('return #FIN') === 1, 'the late OnMouseUp does not submit again');
// 6b. Release with a last movement and no frame in between: the movement counts, once.
lua1('FIN = {}; V:SetBoard(PuzzlesPeonsDB.run.board); return 1');
w.mouseMove(...cell(13)); w.mouseDown(...cell(13)); w.advance(16);
w.mouseMove(...cell(14)); w.advance(16);
w.mouseMove(...cell(16)); w.mouseUp(...cell(16)); w.advance(16); w.advance(16);
check(lua1('return table.concat(FIN, " | ")') === '13,14,15,16:release', 'mouse-up samples the release position, got ' + lua1('return table.concat(FIN, " | ")'));
// 6c. The deadline passes before new movement is read: the move ends where it was, as a timeout.
lua1('FIN = {}; V:SetBoard(PuzzlesPeonsDB.run.board); V:SetMoveTime(2); return 1');
w.mouseMove(...cell(19)); w.mouseDown(...cell(19)); w.advance(16);
w.mouseMove(...cell(20)); w.advance(16);
w.mouseMove(...cell(22));
w.step(2.5);
check(lua1('return table.concat(FIN, " | ")') === '19,20:timeout', 'movement after the deadline is ignored, got ' + lua1('return table.concat(FIN, " | ")'));
w.mouseUp(...cell(22)); w.advance(16);
check(lua1('return #FIN') === 1, 'releasing after a timeout does not submit again');
// 6d. A frame hitch counts in full against the move window.
lua1('FIN = {}; V:SetBoard(PuzzlesPeonsDB.run.board); V:SetMoveTime(5); return 1');
w.mouseMove(...cell(25)); w.mouseDown(...cell(25)); w.advance(16);
w.mouseMove(...cell(26)); w.advance(16);
w.step(0.5);
const left = lua1('return V.timeLeft');
check(Math.abs(left - 4.5) < 0.05, `a 500 ms frame takes 0.5 s off the timer (left ${left})`);
w.mouseUp(...cell(26)); w.advance(16);
lua1('V.onMoveFinished = ORIG_FINISH; V:SetBoard(PuzzlesPeonsDB.run.board); PP_NS.Screens.battle._sync(false); return 1');
w.advance(100);

// 7. One-time hints: a flag is only spent while its hint is on screen (never on a hint hidden the same frame).
w.clearErrors();
lua1(`local run = PuzzlesPeonsDB.run; local n = 0; for _, e in ipairs(run.enemies) do if not e.dead then n = n + 1 end end
  HINT_ENEMIES = n; local t = PuzzlesPeonsDB.profile.tutorial
  for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight" }) do t[k] = true end
  t.target = true; PP_NS.Screens.battle._sync(false); t.target = false; return 1`);
check(lua1('return HINT_ENEMIES') >= 2, 'two or more enemies alive for the target hint');
check(lua1('return S.hint:IsShown()') === false, 'no hint showing before the move');
lua1('PP_NS.Screens.battle._onMoveFinished({ 1, 2 }); return 1'); // a one-swap move through the screen
let flipped = null;
for (let t = 0; t < 6000 && flipped === null; t += 16) {
  w.advance(16);
  const s = lua1('return tostring(PuzzlesPeonsDB.profile.tutorial.target) .. "|" .. tostring(S.hint:IsShown()) .. "|" .. tostring(S.hintKey) .. "|" .. tostring(S.busy)');
  if (s.startsWith('true')) flipped = s;
}
check(flipped === 'true|true|target|false', 'the target hint flag flips at idle with its hint on screen, got ' + flipped);

// 8. Team portraits are distinct within each starter squad.
const dup = lua1(`local out = {} for _, key in ipairs(PP_NS.Starters.order) do local seen = {}
  for _, m in ipairs(PP_NS.Starters[key].members) do local c = PP_NS.Creatures[m]; local icon = c and c.icon or "?"
    if seen[icon] then out[#out + 1] = key .. ":" .. m .. "=" .. seen[icon] end; seen[icon] = m end end
  return table.concat(out, " ")`);
check(dup === '', 'each starter squad has distinct portrait icons' + (dup ? ': duplicates ' + dup : ''));
check(w.getErrors().length === 0, 'no Lua errors in the input and hint checks');
console.log(`${checks - failed}/${checks} checks passed`);
process.exit(failed ? 1 : 0);
