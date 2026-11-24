// Drives the battle screen in the Fengari emulator (tools/emulator) with real mouse input.
//   node tools/emulator/run.mjs tools/art/dev/emu_battle.mjs [--scale 0.64]
// Appends an in-memory DevExport.lua to the TOC that exposes the addon namespace as PPDEV (the
// addon itself is unchanged). Checks: no Lua errors, the drag path follows the cursor, the board
// after each presentation equals db.run.board, idle OnUpdate count, Esc / combat mid-drag.
import assert from 'node:assert/strict';

export default async ({ createWorld, loadAddonDir, toc }) => {
  const addon = loadAddonDir(toc);
  addon.toc = addon.toc.replace(/\s*$/, '\n') + 'DevExport.lua\n';
  addon.files['DevExport.lua'] = 'local _, ns = ...\nPPDEV = ns\n';
  const w = createWorld({ addon, printErrors: true });
  const L = (code) => w.lua(code);
  let failures = 0;
  const check = (cond, msg) => { if (!cond) { failures++; console.log('CHECK FAILED: ' + msg); } };

  L(`local ns = PPDEV; local db = ns.db
     ns.Game.chooseStarter(db, "kobold")
     do local d = db.profile.dungeons; d.elwynn = d.elwynn or { clears = 0 }; ns.Stages.markCleared(d.elwynn, "elwynn") end -- open the stages (#64)
     ns.Game.startRun(db, "elwynn", 11)
     ns.UI.Open()`);
  w.advance(600);
  check(L('return PPDEV.UI.current')[0] === 'battle', 'battle screen shown');

  // Board geometry -> UI coordinates.
  const geo = () => {
    const [l, t, s, u] = L(`local f = PPDEV.Screens.battle._state().view.frame
      return f:GetLeft(), f:GetTop(), f:GetEffectiveScale(), UIParent:GetEffectiveScale()`);
    return { l, t, k: s / u };
  };
  const at = (g, bx, by) => [(g.l + bx) * g.k, (g.t - by) * g.k];
  const center = (i) => [((i - 1) % 6 + 0.5) * 64, (Math.floor((i - 1) / 6) + 0.5) * 64];
  const board = () => L(`local ns = PPDEV; local S = ns.Screens.battle._state()
      local function s(c) local t = {} for i = 1, 30 do t[i] = c[i] and ns.Board.LETTER[c[i]] or "." end return table.concat(t) end
      return s(S.view:GetCells()), ns.db.run and s(ns.db.run.board.cells) or "", S.busy and true or false`);
  const busy = () => board()[2];
  const waitIdle = () => { let n = 0; while (busy() && n < 600) { w.advance(50); n++; } w.advance(400); return !busy(); };

  const drag = (cells, frames = 6, release = true) => {
    const g = geo();
    let [x, y] = at(g, ...center(cells[0]));
    w.mouseMove(x, y);
    w.mouseDown(x, y);
    w.advance(16);
    for (let k = 1; k < cells.length; k++) {
      const [x0, y0] = center(cells[k - 1]);
      const [x1, y1] = center(cells[k]);
      for (let s = 1; s <= frames; s++) {
        const p = at(g, x0 + (x1 - x0) * s / frames, y0 + (y1 - y0) * s / frames);
        w.mouseMove(p[0], p[1]);
        w.advance(16);
      }
    }
    const path = L(`local v = PPDEV.Screens.battle._state().view
      if not v.tracker then return "" end return table.concat(v.tracker.path, ",")`)[0];
    if (release) { const p = at(g, ...center(cells[cells.length - 1])); w.mouseUp(p[0], p[1]); w.advance(16); }
    return path;
  };

  // 1. Tutorial path.
  const tut = L('return table.concat(PPDEV.Dungeons.elwynn.tutorial.path, ",")')[0].split(',').map(Number);
  const p1 = drag(tut, 8);
  check(p1 === tut.join(','), `tutorial path ${p1} == ${tut.join(',')}`);
  check(waitIdle(), 'presentation finished');
  let [vb, rb] = board();
  check(vb === rb, `board after turn 1: ${vb} vs ${rb}`);

  // 2. A few wandering turns.
  const walks = [[25, 26, 27, 21, 15], [1, 2, 8, 14, 13], [30, 29, 23, 17, 16, 10], [6, 12, 11, 17], [19, 20, 26, 27, 28]];
  for (const wk of walks) {
    if (!L('return PPDEV.db.run ~= nil')[0]) break;
    drag(wk, 5);
    waitIdle();
    [vb, rb] = board();
    if (L('return PPDEV.db.run ~= nil')[0]) check(vb === rb, `board after walk ${wk}: ${vb} vs ${rb}`);
  }

  // 3. Esc mid-drag after a swap commits; combat mid-drag cancels.
  if (L('return PPDEV.db.run ~= nil')[0]) {
    const turn = L('return PPDEV.db.run.turn')[0];
    drag([14, 15, 21], 6, false);
    w.keyDown('ESCAPE');
    w.keyUp('ESCAPE');
    w.advance(100);
    const after = L('return PPDEV.db.run and PPDEV.db.run.turn or -1')[0];
    check(after === -1 || after === turn + 1, `Esc after swaps commits (turn ${turn} -> ${after})`);
    w.mouseUp();
    L('PPDEV.UI.Open()');
    w.advance(600);
  }
  if (L('return PPDEV.db.run ~= nil')[0]) {
    const turn = L('return PPDEV.db.run.turn')[0];
    const saved = board()[1];
    drag([8, 9, 10], 6, false);
    w.setCombat(true);
    w.advance(100);
    w.mouseUp();
    check(L('return PPDEV.db.run.turn')[0] === turn, 'combat mid-drag passes no turn');
    check(board()[1] === saved, 'combat mid-drag leaves the saved board');
    w.setCombat(false);
    L('PPDEV.UI.Open()');
    w.advance(600);
    [vb, rb] = board();
    check(vb === rb && rb === saved, 'board restored after combat');
  }

  // 4. Idle: no OnUpdate on our frames. (Counts scripts on visible frames via the emulator.)
  const idle = L(`local n = 0
    local S = PPDEV.Screens.battle._state()
    if S.view.awake then n = n + 1 end
    if S.tw.frame:IsShown() then n = n + 1 end
    if S.seq.driver:IsShown() then n = n + 1 end
    return n`)[0];
  check(idle === 0, `idle drivers running: ${idle}`);

  const errs = w.getErrors();
  check(errs.length === 0, `${errs.length} Lua errors`);
  const missing = w.getMissingGlobals().map((m) => m.name);
  console.log('missing globals read:', missing.join(', ') || 'none');
  const art = w.getMissingArt().map((m) => m.key);
  console.log('missing art:', art.join(', ') || 'none');
  const warns = w.getWarnings().map((x) => x.message);
  if (warns.length) console.log('warnings:\n  ' + warns.join('\n  '));
  console.log('sounds:', w.getSounds().length);
  console.log(failures === 0 ? 'OK' : `${failures} checks failed`);
  assert.equal(failures, 0);
};
