import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fixtureWorld, noErrors, cellCenter } from './helpers.mjs';
import { memoryStore } from '../src/node/index.js';

const state = (w) => {
  const [board, swaps, timerFired, animFinished, enters] = w.lua('return GridFixture_State()');
  return { board, swaps, timerFired, animFinished, enters };
};
const swapChars = (row, a, b) => { const s = [...row]; [s[a], s[b]] = [s[b], s[a]]; return s.join(''); };

test('fixture loads without Lua errors and builds the frame tree', (t) => {
  const w = fixtureWorld();
  noErrors(t, w);
  const main = w.getFrame('GridFixtureFrame');
  assert.ok(main && main.IsVisible());
  assert.equal(w.findText('Moves: 0').length, 1);
  assert.match(w.dumpTree(), /Frame "GridFixtureBoard" visible/);
  assert.deepEqual(w.getMissingGlobals().filter((g) => g.name !== 'Enum'), []);
});

test('dragging an orb across cells swaps it along the path (OnUpdate cursor polling)', (t) => {
  const w = fixtureWorld();
  const before = state(w).board;
  const row1 = before.split('/')[0];
  w.mouseMove(...cellCenter(w, 1, 1));
  w.mouseDown(...cellCenter(w, 1, 1));
  w.advance(50);
  w.mouseMove(...cellCenter(w, 1, 2));
  w.advance(50);
  w.mouseMove(...cellCenter(w, 1, 3));
  w.advance(50);
  w.mouseUp(...cellCenter(w, 1, 3));
  noErrors(t, w);
  const after = state(w);
  assert.equal(after.swaps, 2);
  // orb from (1,1) travelled to (1,3); the others shifted left
  const expected = swapChars(swapChars(row1, 0, 1), 1, 2);
  assert.equal(after.board.split('/')[0], expected);
  assert.equal(w.lua('return GridFixtureDB.moves')[0], 1);
  assert.equal(w.findText('Moves: 1  Swaps: 2').length, 1);
  assert.equal(w.getSounds().filter((s) => s.id === 1115).length, 2);
  // C_Timer.After(0.25) fires only after enough time passed
  w.advance(200);
  assert.equal(state(w).timerFired, 0);
  w.advance(100);
  assert.equal(state(w).timerFired, 1);
});

test('mouse up outside the frame still reaches the frame that got mouse down', (t) => {
  const w = fixtureWorld();
  w.mouseDown(...cellCenter(w, 2, 2));
  w.mouseUp(5, 5); // far away from the board
  noErrors(t, w);
  assert.equal(w.lua('return GridFixtureDB.moves')[0], 1);
});

test('reload round-trips SavedVariables (numbers, strings, booleans, nested tables)', (t) => {
  const store = memoryStore();
  const w = fixtureWorld({ store });
  // drag a cell, move the window by its background, set odd values
  w.mouseDown(...cellCenter(w, 1, 1)); w.mouseMove(...cellCenter(w, 2, 1)); w.advance(20); w.mouseUp(...cellCenter(w, 2, 1));
  const main = w.getFrame('GridFixtureFrame');
  const r = w.uiRect(main);
  w.mouseMove(r.left + 10, r.top - 30);
  w.mouseDown(r.left + 10, r.top - 30);
  w.mouseMove(r.left + 15, r.top - 35); // passes the drag threshold -> OnDragStart -> StartMoving
  w.mouseMove(r.left + 65, r.top - 85);
  w.advance(20);
  w.mouseUp(r.left + 65, r.top - 85);
  w.lua(`GridFixtureDB.misc = { flag = true, off = false, pi = 3.14159265358979, big = 2^40 + 0.5, neg = -7, s = "a\\"b\\nc", nested = { { 1, 2 }, { x = 0.1 } } }`);
  const boardBefore = state(w).board;
  const posBefore = w.lua('local p = GridFixtureDB.pos return p[1], p[2], p[3], p[4]');
  w.reload();
  noErrors(t, w);
  assert.ok(store.get('GridFixture').includes('GridFixtureDB = {'));
  const db = (expr) => w.lua(`return ${expr}`)[0];
  assert.equal(db('GridFixtureDB.loads'), 2);
  assert.equal(db('GridFixtureDB.loggedOut'), true);
  assert.equal(db('GridFixtureDB.moves'), 1);
  assert.equal(db('GridFixtureDB.misc.flag'), true);
  assert.equal(db('GridFixtureDB.misc.off'), false);
  assert.equal(db('GridFixtureDB.misc.pi'), 3.14159265358979);
  assert.equal(db('GridFixtureDB.misc.big'), 2 ** 40 + 0.5);
  assert.equal(db('GridFixtureDB.misc.neg'), -7);
  assert.equal(db('GridFixtureDB.misc.s'), 'a"b\nc');
  assert.equal(db('GridFixtureDB.misc.nested[1][2]'), 2);
  assert.equal(db('GridFixtureDB.misc.nested[2].x'), 0.1);
  assert.equal(db('tostring(GridFixtureDB.misc.neg)'), '-7');
  assert.equal(state(w).board, boardBefore);
  // window restored to the dragged position
  assert.deepEqual(w.lua('local p = GridFixtureDB.pos return p[1], p[2], p[3], p[4]'), posBefore);
  const r2 = w.uiRect(w.getFrame('GridFixtureFrame'));
  assert.ok(Math.abs(r2.left - (r.left + 50)) < 0.01 && Math.abs(r2.top - (r.top - 50)) < 0.01, `moved window restored (${r2.left},${r2.top})`);
});

test('escape closes UISpecialFrames, then falls through to the game menu', (t) => {
  const w = fixtureWorld();
  assert.equal(w.getFrame('GridFixtureFrame').IsShown(), true);
  assert.equal(w.keyDown('Escape'), 'CloseSpecialWindows');
  assert.equal(w.getFrame('GridFixtureFrame').IsShown(), false);
  assert.equal(w.keyDown('Escape'), 'GameMenu');
  noErrors(t, w);
});

test('slash commands, combat auto-hide and the compartment function', (t) => {
  const w = fixtureWorld();
  const main = w.getFrame('GridFixtureFrame');
  assert.equal(w.runSlash('/grid'), true);
  assert.equal(main.IsShown(), false);
  assert.equal(w.runSlash('/GF'), true);
  assert.equal(main.IsShown(), true);
  w.runSlash('/grid reset');
  assert.equal(w.getChat().at(-1).text, 'Grid fixture reset');
  assert.equal(w.runSlash('/nope'), false);
  w.setCombat(true);
  assert.equal(main.IsShown(), false);
  assert.equal(w.lua('return InCombatLockdown()')[0], true);
  assert.equal(w.lua('return GridFixtureDB.combatLockdownDuringEvent')[0], false, 'REGEN_DISABLED fires before lockdown');
  w.setCombat(false);
  assert.equal(main.IsShown(), true);
  w.lua('GridFixture_OnCompartmentClick()');
  assert.equal(main.IsShown(), false);
  noErrors(t, w);
});

test('button click, hover tooltip and alpha animation timing', (t) => {
  const w = fixtureWorld();
  const shuffle = w.getFrame('GridFixtureShuffle');
  w.hover(shuffle);
  assert.equal(state(w).enters, 1);
  const tip = w.getFrame('GameTooltip');
  assert.equal(tip.IsShown(), true);
  assert.ok(w.findText('Re-rolls the board').length === 1);
  const tr = w.uiRect(tip); const sr = w.uiRect(shuffle);
  assert.ok(Math.abs(tr.left - sr.right) < 0.01 && Math.abs(tr.bottom - sr.top) < 0.01, 'ANCHOR_RIGHT places the tooltip at the owner TOPRIGHT');
  const boardBefore = state(w).board;
  w.clickFrame(shuffle);
  assert.notEqual(state(w).board, boardBefore);
  const board = w.getFrame('GridFixtureBoard');
  w.advance(100);
  const a1 = w.animEffects.get(board).alpha;
  assert.ok(a1 > 0.5 && a1 < 0.7, `half-way fade out ~0.6, got ${a1}`);
  w.advance(150);
  const a2 = w.animEffects.get(board).alpha;
  assert.ok(a2 > 0.35 && a2 < 0.45, `order-2 fade in a quarter done (~0.4), got ${a2}`);
  assert.equal(state(w).animFinished, 0);
  w.advance(200);
  assert.equal(state(w).animFinished, 1);
  assert.equal(w.animEffects.has(board), false);
  // move away -> OnLeave hides the tooltip
  w.mouseMove(1, 1);
  assert.equal(tip.IsShown(), false);
  noErrors(t, w);
});
