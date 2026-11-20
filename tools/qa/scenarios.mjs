// Broad end-to-end QA in the emulator, through the real UI (hit-tested clicks and drags).
// Each scenario runs in its own emulated client. Lua is used only to read state and to set up profiles
// (levels, unlocks, gold, items, teams) or, where marked "forced", a specific enemy intent.
// Usage (repo root): node tools/qa/scenarios.mjs [name ...]      (no names = all)
// Exit status 1 if any check fails or a required presentation was never played.
import { QA, Coverage } from './lib.mjs';

const cov = new Coverage();
const results = [];
const only = process.argv.slice(2).filter((a) => !a.startsWith('--'));

// Event types / variants every scenario together must have PRESENTED (sequence played without a skip).
const REQUIRED = [
  'board', 'comboTotal', 'attack', 'heal', 'enemyDefeated', 'countdown', 'intent', 'cooldowns',
  'floorClear', 'floorStart', 'victory', 'defeat',
  'enemyAction:attack', 'enemyAction:multiHit', 'enemyAction:preemptive', 'enemyAction:blight', 'enemyAction:poison',
  'enemyAction:bind', 'enemyAction:shield', 'enemyAction:absorb', 'enemyAction:comboShield', 'enemyAction:haste',
  'enemyAction:heal', 'enemyStatus:enraged', 'enemyStatus:threshold', 'board:blightCombo', 'attack:absorbed',
  'attack:nullified', 'statusTick:poison', 'statusTick:haste', 'statusTick:bind', 'statusTick:enemyShield',
  'statusTick:absorb', 'statusTick:comboShield', 'statusTick:shield', 'statusTick:buff',
  'active', 'active:convert', 'active:spawn', 'active:delay', 'active:shield', 'active:heal', 'active:cure',
  'active:buff', 'active:moveTime', 'active:gravity', 'active:strike', 'active:reroll',
];

// Orthogonal paths: each must reach the core exactly as dragged.
const PATHS = [[8, 9, 10, 16, 22, 23], [25, 19, 13, 14, 15], [6, 12, 11, 17, 23, 29, 30], [2, 3, 9, 15, 21, 27, 26]];
function exactDrag(qa, cells, where) {
  const turn = qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.turn');
  qa.drag(cells);
  const got = qa.lua1('return PP_PROBE.lastPath');
  qa.check(got === cells.join(','), `${where}: drag ${cells.join(',')} reached the core as ${got}`);
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.run or PuzzlesPeonsDB.lastResult; return r.turn') === turn + 1, `${where}: one turn passed`);
  qa.settle();
}
const runSnap = (qa) => qa.lua1('local r = PuzzlesPeonsDB.run; if not r then return "none" end return r.turn .. ":" .. PP_NS.Board.serialize(r.board)');
const viewBoard = (qa) => qa.lua1('local S = PP_NS.Screens.battle._state(); local b = {} for i = 1, 30 do b[i] = S.view:GetCells()[i] or "-" end return table.concat(b, ",")');
const modelBoard = (qa) => qa.lua1('local r = PuzzlesPeonsDB.run; local b = {} for i = 1, 30 do b[i] = r.board.cells[i] or "-" end return table.concat(b, ",")');

// Drags the window's corner grip by (dx, dy) UIParent units; returns the new window scale.
function dragGrip(qa, dx, dy) {
  const c = qa.centerOf('PuzzlesPeonsFrame.grip');
  if (!qa.check(!!c, 'the scale grip is visible')) return null;
  const [x, y] = c;
  qa.w.mouseMove(x, y); qa.w.mouseDown(x, y); qa.advance(16);
  for (let k = 1; k <= 10; k++) { qa.w.mouseMove(x + dx * k / 10, y + dy * k / 10); qa.advance(16); }
  qa.w.mouseUp(x + dx, y + dy); qa.advance(50);
  return qa.lua1('return PP_NS.UI.GetScale()');
}
const boardOnScreen = (qa) => {
  const r = qa.boardRect();
  const W = qa.lua1('return UIParent:GetWidth()'), H = qa.lua1('return UIParent:GetHeight()');
  return r && r.left >= 0 && r.right <= W + 0.5 && r.bottom >= 0 && r.top <= H + 0.5;
};

// Puts these creatures (new copies at `level`) into the active team by slot; null leaves a slot empty.
// Also skips the Elwynn tutorial and unlocks every dungeon. State set-up only.
function setupTeam(qa, keys, level, extra = '') {
  const lines = keys.map((k, i) => (k ? `t[${i + 1}] = PP_PROBE.give("${k}", ${level})` : '')).join('\n');
  qa.lua1(`local p = PuzzlesPeonsDB.profile; local t = {}
    ${lines}
    p.teams[p.activeTeam] = t
    p.tutorial.drag = true
    PP_PROBE.unlockAll()
    ${extra}
    return 1`);
}
const teamShape = (qa) => qa.lua1(`local out = {} for i, m in ipairs(PuzzlesPeonsDB.run.team) do
  out[#out + 1] = m.key .. (m.helper and "*" or "") end return #PuzzlesPeonsDB.run.team .. ":" .. table.concat(out, ",")`);

function scenario(name, what, fn) {
  if (only.length && !only.includes(name)) return;
  console.log(`== ${name}: ${what}`);
  const t0 = Date.now();
  let qa = null;
  const ctx = { stats: { actives: new Set() }, info: [], make: (opts) => (qa = new QA(name, opts)) };
  try {
    fn(ctx);
  } catch (e) {
    console.log(`  EXCEPTION in ${name}: ${e.stack}`);
    if (qa) { qa.checks++; qa.failed++; qa.failures.push('exception: ' + e.message); }
    else results.push({ name, what, checks: 1, failed: 1, info: 'exception before the world was built: ' + e.message, actives: '', ms: 0 });
  }
  if (qa) {
    qa.harvest('scenario end');
    cov.add(qa.coverage(), name);
    results.push({ name, what, checks: qa.checks, failed: qa.failed, info: ctx.info.join('; '),
      actives: [...ctx.stats.actives].join(' '), ms: Date.now() - t0 });
    console.log(`  ${qa.checks - qa.failed}/${qa.checks} checks, ${((Date.now() - t0) / 1000).toFixed(1)} s`);
  }
}

// ---------------------------------------------------------------------------------------------------------------
scenario('loop', 'starter -> Elwynn first clear -> recruit -> Team (place, swap, leader, remove, train, evolve) -> Westfall', (ctx) => {
  const qa = ctx.make({ seed: 101 });
  qa.chooseStarter('kobold');
  qa.check(qa.screen() === 'home', 'home after the starter');
  qa.startDungeon('elwynn');
  const r1 = qa.playRun({ stats: ctx.stats });
  ctx.info.push(`Elwynn ${r1.result} in ${r1.moves} moves`);
  qa.check(r1.result === 'victory', `Elwynn first run is a victory (got ${r1.result})`);
  const hogger = qa.lua1('return PP_PROBE.uidOf("hogger")');
  qa.check(!!hogger, 'Hogger recruited on the first clear');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.items.hogger_paw') === 1, 'trophy granted');
  qa.leaveResults('Continue', { watch: true });
  qa.check(qa.screen() === 'home', `home after Continue (got ${qa.screen()})`);

  // Team screen.
  qa.mustClickText('Team');
  qa.advance(300);
  qa.check(qa.screen() === 'team', `team screen (got ${qa.screen()})`);
  const T = 'PP_PROBE.screens.team';
  const team = () => qa.lua1('local t = PuzzlesPeonsDB.profile.teams[PuzzlesPeonsDB.profile.activeTeam]; local o = {} for s = 1, 5 do o[s] = tostring(t[s]) end return table.concat(o, ",")');
  const cardOf = (uid) => qa.lua1(`local f = ${T}; for i, c in ipairs(f.grid.cells) do if c:IsVisible() and c.info and c.info.uid == ${uid} then return i end end return nil`);
  // Hover every slot and collection card (tooltips).
  for (let s = 1; s <= 5; s++) qa.hoverRegion(`${T}.slots[${s}]`);
  for (let i = 1; i <= 21; i++) qa.hoverRegion(`${T}.grid.cells[${i}]`);
  qa.unhover();
  // Place: slot 5 (helper), then Hogger from the collection.
  qa.clickRegion(`${T}.slots[5]`, 'team slot 5');
  qa.check(qa.lua1(`return ${T}.armed`) === 5, 'clicking slot 5 arms it');
  const hc = cardOf(hogger);
  qa.check(!!hc, 'Hogger is in the collection grid');
  if (hc) qa.clickRegion(`${T}.grid.cells[${hc}]`, 'Hogger card');
  qa.check(team().split(',')[4] === String(hogger), `Hogger placed in slot 5 (team ${team()})`);
  qa.check(qa.exact('Helper').length > 0, 'slot 5 caption reads Helper');
  // Swap: slot 2 armed, then the creature in slot 3.
  const before = team().split(',');
  qa.clickRegion(`${T}.slots[2]`, 'team slot 2');
  const c3 = cardOf(before[2]);
  if (c3) qa.clickRegion(`${T}.grid.cells[${c3}]`, 'slot-3 creature card');
  const after = team().split(',');
  qa.check(after[1] === before[2] && after[2] === before[1], `slots 2 and 3 swapped (${before} -> ${after})`);
  // Set as leader: select slot 4's creature (click slot 4 twice: arm, then disarm keeps it selected).
  const lead4 = after[3];
  qa.clickRegion(`${T}.slots[4]`, 'team slot 4');
  qa.clickRegion(`${T}.slots[4]`, 'team slot 4 again');
  qa.check(qa.lua1(`return ${T}.selected`) === Number(lead4), 'slot 4 creature selected');
  qa.clickRegion(`${T}.detail.setLeader`, 'Set as leader');
  qa.check(team().split(',')[0] === lead4, `Set as leader moved it to slot 1 (${team()})`);
  // Remove: select slot 3 and remove it.
  const r3 = team().split(',')[2];
  qa.clickRegion(`${T}.slots[3]`, 'slot 3'); qa.clickRegion(`${T}.slots[3]`, 'slot 3 again');
  qa.clickRegion(`${T}.detail.addRemove`, 'Remove');
  qa.check(team().split(',')[2] === 'nil', `Remove emptied slot 3 (${team()})`);
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${r3}] ~= nil`), 'removed creature is still in the collection');
  // Add it back with "Add to team" (first empty slot).
  qa.clickRegion(`${T}.detail.addRemove`, 'Add to team');
  qa.check(team().split(',')[2] === r3, `Add to team refilled slot 3 (${team()})`);
  // Train with gold.
  const gold0 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
  const lv0 = qa.lua1(`return PuzzlesPeonsDB.profile.collection[${hogger}].level`);
  const hc2 = cardOf(hogger);
  qa.clickRegion(`${T}.grid.cells[${hc2}]`, 'Hogger card (select)');
  qa.clickRegion(`${T}.detail.train`, 'Train');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${hogger}].level`) === lv0 + 1, `Train raised Hogger to ${lv0 + 1}`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.gold') < gold0, `Train cost gold (${gold0} -> ${qa.lua1('return PuzzlesPeonsDB.profile.gold')})`);
  // Evolve: the Geomancer at max level with the trophy and gold (state set-up), through Evolve + Confirm.
  const geo = qa.lua1('return PP_PROBE.uidOf("kobold_geomancer")');
  qa.lua1(`local e = PuzzlesPeonsDB.profile.collection[${geo}]; e.level = PP_NS.Progression.maxLevel(e.key); PuzzlesPeonsDB.profile.gold = PuzzlesPeonsDB.profile.gold + 2000; return 1`);
  const gc = cardOf(geo);
  qa.clickRegion(`${T}.grid.cells[${gc}]`, 'Geomancer card');
  qa.hoverRegion(`${T}.detail.evolve`); qa.unhover();
  qa.clickRegion(`${T}.detail.evolve`, 'Evolve');
  qa.advance(100);
  qa.check(qa.exact('Not yet').length > 0, 'the Evolve confirm dialog is showing');
  qa.clickTopText('Evolve');
  qa.advance(300);
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${geo}].key`) === 'kobold_candlekeeper', 'Evolve turned the Geomancer into the Candlekeeper');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.items.hogger_paw or 0') === 0, 'Evolve used the trophy');
  qa.harvest('team screen');
  qa.checkIdle('team screen idle');

  // Next run: Westfall (unlocked by the first clear), team levelled for it.
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.dungeons.westfall and PuzzlesPeonsDB.profile.dungeons.westfall.unlocked') === true, 'Westfall unlocked by the Elwynn clear');
  qa.lua1('PP_PROBE.setLevels(11); return 1');
  qa.startDungeon('westfall');
  const r2 = qa.playRun({ stats: ctx.stats });
  ctx.info.push(`Westfall ${r2.result} in ${r2.moves} moves`);
  qa.check(r2.result === 'victory', `Westfall run won (got ${r2.result})`);
  qa.leaveResults('Run again');
  qa.check(qa.screen() === 'battle' && qa.runExists(), `Run again started a new run (screen ${qa.screen()})`);
  qa.checkIdle('battle idle (no tutorial)');
});

scenario('westfall', 'Westfall full run, 5-member team with a helper, every ready active clicked, targets switched', (ctx) => {
  const qa = ctx.make({ seed: 202 });
  qa.chooseStarter('peon');
  setupTeam(qa, ['orc_peon', 'human_peasant', 'murloc_forager', 'murloc_oracle', 'harvest_golem'], 9);
  qa.startDungeon('westfall');
  qa.check(teamShape(qa) === '5:orc_peon,human_peasant,murloc_forager,murloc_oracle,harvest_golem*', `team snapshot with helper flag (${teamShape(qa)})`);
  const shape = teamShape(qa);
  let reloaded = false;
  const r = qa.playRun({
    stats: ctx.stats, preferBlight: true, stall: 5,
    // A /reload in the middle of a move's presentation on floor 2, then continue.
    onTurn: () => {
      if (reloaded || qa.lua1('return PuzzlesPeonsDB.run.floor') < 2) return null;
      reloaded = true;
      qa.drag(qa.plan()); qa.advance(250);
      const snap = runSnap(qa);
      qa.reload(cov); qa.open(); qa.settle();
      qa.check(runSnap(qa) === snap, 'run identical across /reload (5-member team)');
      if (qa.runExists()) qa.check(teamShape(qa) === shape, `team and helper flag survive /reload (${teamShape(qa)})`);
      return 'moved';
    },
  });
  qa.check(reloaded, 'the mid-run /reload happened');
  ctx.info.push(`Westfall ${r.result} in ${r.moves} moves, 1 reload`);
  qa.check(r.result === 'victory', `Westfall won (got ${r.result})`);
  qa.leaveResults('Continue', { watch: true });
  qa.checkIdle('home idle after a run');
});

scenario('deadmines', 'The Deadmines full run (preemptives, combo shield, enrage, threshold action, multi-hit, poison, bind)', (ctx) => {
  const qa = ctx.make({ seed: 303 });
  qa.chooseStarter('murloc');
  setupTeam(qa, ['black_whelp', 'defias_bandit', 'kobold_tunneler', 'murloc_forager', 'hogger'], 15);
  qa.startDungeon('deadmines');
  const r = qa.playRun({ stats: ctx.stats, preferBlight: true, stall: 6 });
  ctx.info.push(`Deadmines ${r.result} in ${r.moves} moves`);
  qa.check(r.result === 'victory', `Deadmines won (got ${r.result})`);
  qa.leaveResults('Continue');
});

scenario('holes', 'team 1,2,_,4,5 with a helper: play, /reload mid-presentation and idle, Team screen during the run, finish', (ctx) => {
  const qa = ctx.make({ seed: 404 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', null, 'riverpaw_mystic', 'hogger'], 18);
  qa.check(qa.lua1('local t = PuzzlesPeonsDB.profile.teams[1]; return t[3] == nil and t[5] ~= nil'), 'profile team has an empty slot 3 and a slot-5 helper');
  // Team screen before the run: slot 3 empty, slot 5 is the Helper.
  qa.mustClickText('Team'); qa.advance(300);
  qa.check(qa.lua1(`local f = PP_PROBE.screens.team; local t = PuzzlesPeonsDB.profile.teams[1]
    return f.slots[3].info == nil and f.slots[5].info ~= nil and f.slots[5].info.uid == t[5] and f.slots[4].info.uid == t[4]`),
    'team screen: slot 3 shows empty, slots 4 and 5 show their creatures');
  qa.check(qa.exact('Helper').length === 1, 'slot 5 caption reads Helper');
  qa.startDungeon('westfall');
  const shape = '4:kobold_geomancer,kobold_tunneler,riverpaw_mystic,hogger*';
  qa.check(teamShape(qa) === shape, `run team is compacted, helper flagged (${teamShape(qa)})`);
  qa.check(qa.lua1('local S = PP_NS.Screens.battle._state(); return S.cards[4]:IsVisible() and not S.cards[5]:IsVisible()'), 'four team cards shown, the fifth hidden');
  qa.check(qa.exact('Help').length === 1, 'the helper card is labelled Help');
  let reloads = 0;
  const r = qa.playRun({
    stats: ctx.stats,
    onTurn: (n) => {
      if (n === 2 || n === 5) {
        // Make a move, then /reload while it is still presenting (n = 2) or once idle (n = 5).
        const cells = qa.plan();
        qa.drag(cells);
        qa.advance(n === 2 ? 250 : 0);
        if (n === 5) qa.settle();
        const snap = qa.lua1('local r = PuzzlesPeonsDB.run; if not r then return "none" end return r.turn .. ":" .. r.hp .. ":" .. PP_NS.Board.serialize(r.board) .. ":" .. string.format("%d", r.rng)');
        qa.reload(cov);
        qa.open();
        reloads++;
        const after = qa.lua1('local r = PuzzlesPeonsDB.run; if not r then return "none" end return r.turn .. ":" .. r.hp .. ":" .. PP_NS.Board.serialize(r.board) .. ":" .. string.format("%d", r.rng)');
        qa.check(after === snap, `run identical across /reload #${reloads}`);
        if (after !== 'none') {
          qa.check(teamShape(qa) === shape, `team shape and helper flag survive /reload (${teamShape(qa)})`);
          qa.check(qa.screen() === 'battle', `resumed into battle (got ${qa.screen()})`);
          // Team screen mid-run: locked, still shows the hole and the helper.
          qa.mustClickText('Menu'); qa.advance(200);
          qa.mustClickText('Team'); qa.advance(300);
          qa.check(qa.exact('Run in progress: the team is locked').length === 1, 'team screen says the team is locked during a run');
          qa.clickRegion('PP_PROBE.screens.team.slots[3]', 'empty slot 3');
          qa.check(qa.lua1('return PP_PROBE.screens.team.armed') == null, 'a slot cannot be armed during a run');
          qa.mustClickText('Dungeons'); qa.advance(200);
          qa.clickRegion('PP_PROBE.screens.home.continue', 'Continue run banner'); qa.advance(600);
          qa.check(qa.screen() === 'battle', `Continue run returns to the battle (got ${qa.screen()})`);
        }
        return 'moved';
      }
      return null;
    },
  });
  ctx.info.push(`Westfall ${r.result} in ${r.moves} moves, ${reloads} reloads`);
  qa.check(reloads === 2, 'both reloads happened');
  qa.check(r.result === 'victory', `finished the run (got ${r.result})`);
  qa.leaveResults('Continue');
});

scenario('defeat', 'a level-1 team in The Deadmines loses: defeat presentation and results', (ctx) => {
  const qa = ctx.make({ seed: 505 });
  qa.chooseStarter('murloc');
  qa.lua1('PP_PROBE.unlockAll(); PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  qa.startDungeon('deadmines');
  const r = qa.playRun({ stats: ctx.stats, actives: true });
  ctx.info.push(`Deadmines at Lv 1: ${r.result} in ${r.moves} moves`);
  qa.check(r.result === 'defeat', `the run is lost (got ${r.result})`);
  qa.check(qa.exact('DEFEAT').length === 1, 'results headline says DEFEAT');
  qa.leaveResults('Continue', { watch: true });
  qa.check(qa.screen() === 'home', `home after a defeat (got ${qa.screen()})`);
});

scenario('interrupts', 'Esc/close mid-presentation and mid-drag, combat hide mid-cascade and mid-drag, window scale min and 1.4, Abandon via Menu > Settings', (ctx) => {
  const qa = ctx.make({ seed: 606 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer'], 12);
  qa.startDungeon('westfall');
  qa.settle();
  const hiddenIdle = (where) => {
    qa.advance(200);
    qa.check(qa.shown() === false, `${where}: the window is hidden`);
    const live = qa.liveUpdateFrames();
    qa.check(live.length === 0, `${where}: no OnUpdate while hidden (${live.join(', ')})`);
  };
  const reopenSynced = (where) => {
    qa.open(); qa.settle();
    qa.check(qa.screen() === 'battle', `${where}: reopens on the battle (got ${qa.screen()})`);
    qa.check(viewBoard(qa) === modelBoard(qa), `${where}: the board on screen is the committed board`);
    qa.harvest(where);
  };

  // 1. Esc during the presentation of a move.
  let s0 = runSnap(qa);
  qa.drag(qa.plan()); qa.advance(250);
  qa.check(qa.battleBusy() === true, 'Esc probe: the move is still presenting');
  qa.esc();
  hiddenIdle('Esc mid-presentation');
  qa.check(Number(runSnap(qa).split(':')[0]) === Number(s0.split(':')[0]) + 1, 'Esc mid-presentation: the move stays committed');
  reopenSynced('Esc mid-presentation');

  // 2. The close button during the presentation of a move.
  s0 = runSnap(qa);
  qa.drag(qa.plan()); qa.advance(250);
  qa.clickRegion('PuzzlesPeonsFrame.closeButton', 'close button');
  hiddenIdle('close button mid-presentation');
  qa.check(Number(runSnap(qa).split(':')[0]) === Number(s0.split(':')[0]) + 1, 'close mid-presentation: the move stays committed');
  reopenSynced('close button mid-presentation');

  // 3. Esc mid-drag before any swap: nothing is committed.
  s0 = runSnap(qa);
  const rect = qa.boardRect();
  let [x, y] = qa.cellCenter(rect, 15);
  qa.w.mouseMove(x, y); qa.w.mouseDown(x, y); qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().view:IsDragging()') === true, 'holding an orb');
  qa.esc();
  hiddenIdle('Esc mid-drag (no swap)');
  qa.w.mouseUp(x, y); qa.advance(16);
  qa.check(runSnap(qa) === s0, 'Esc mid-drag before a swap: turn and board unchanged');
  reopenSynced('Esc mid-drag (no swap)');

  // 4. Esc mid-drag after swaps: the move is committed.
  s0 = runSnap(qa);
  qa.drag([8, 9, 10, 16], { stopAfter: 3 });
  qa.esc();
  hiddenIdle('Esc mid-drag (3 swaps)');
  qa.w.mouseUp(0, 0); qa.advance(16);
  qa.check(Number(runSnap(qa).split(':')[0]) === Number(s0.split(':')[0]) + 1, 'Esc mid-drag after swaps: one turn passed');
  qa.check(qa.lua1('return PP_PROBE.lastPath') === '8,9,10,16', `Esc mid-drag: the dragged path was submitted (${qa.lua1('return PP_PROBE.lastPath')})`);
  reopenSynced('Esc mid-drag (3 swaps)');

  // 5. Combat starts mid-cascade.
  s0 = runSnap(qa);
  qa.drag(qa.plan()); qa.advance(150);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().view:IsAnimating()') === true, 'combat probe: the board is mid-cascade');
  qa.w.setCombat(true); qa.advance(50);
  hiddenIdle('combat mid-cascade');
  qa.check(Number(runSnap(qa).split(':')[0]) === Number(s0.split(':')[0]) + 1, 'combat mid-cascade: the move stays committed');
  qa.w.setCombat(false); qa.advance(200);
  qa.check(qa.shown() === false, 'stays hidden after combat (default setting)');
  reopenSynced('combat mid-cascade');

  // 6. Combat starts mid-drag after swaps: the drag is cancelled and the board restored.
  s0 = runSnap(qa);
  qa.drag([25, 19, 13, 14], { stopAfter: 3 });
  qa.w.setCombat(true); qa.advance(50);
  hiddenIdle('combat mid-drag');
  qa.w.mouseUp(0, 0); qa.advance(16);
  qa.check(runSnap(qa) === s0, 'combat mid-drag: no move committed, board unchanged');
  qa.w.setCombat(false); qa.advance(100);
  reopenSynced('combat mid-drag');

  // 6b. An active whose presentation is an async step (a convert): Esc 100 ms in, then a board mouse-down
  // 100 ms in (skips to the end and starts a drag). The Geomancer's Fire Ward is made ready (state set-up).
  const readyGeo = () => {
    qa.lua1(`local run = PuzzlesPeonsDB.run; run.team[1].cd = 0; run.team[1].bound = 0
      for i = 1, 30, 4 do run.board.cells[i] = "nature" end
      PP_NS.Screens.battle._sync(false); return 1`);
    qa.advance(50);
  };
  readyGeo();
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'Geomancer card');
  qa.advance(100);
  qa.check(qa.battleBusy() === true && qa.lua1('return PuzzlesPeonsDB.run.team[1].cd') > 0, 'the active is committed and presenting');
  qa.esc();
  hiddenIdle('Esc during an active');
  reopenSynced('Esc during an active');
  readyGeo();
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'Geomancer card');
  qa.advance(100);
  qa.check(qa.battleBusy() === true, 'the active is presenting');
  {
    const r = qa.boardRect();
    const [bx, by] = qa.cellCenter(r, 15);
    qa.w.mouseMove(bx, by); qa.w.mouseDown(bx, by); qa.advance(16);
    qa.check(qa.lua1('local S = PP_NS.Screens.battle._state(); return S.view:IsDragging() and not S.busy'), 'a board mouse-down during an active skips it and starts a drag');
    qa.check(viewBoard(qa) === modelBoard(qa), 'the drag starts on the committed board (after the convert)');
    qa.w.mouseUp(bx, by); qa.advance(16);
  }
  qa.settle();
  qa.harvest('active interrupts');

  // 7. Window scale: smallest allowed, then 1.4. Drags must land on the intended cells at each scale.
  qa.settle();
  exactDrag(qa, PATHS[0], 'default window scale');
  const minScale = qa.lua1('return PP_NS.UI.MinScale()');
  const sMin = dragGrip(qa, -400, 400);
  qa.check(Math.abs(sMin - minScale) < 0.011, `grip to the smallest scale: ${sMin} (min ${minScale})`);
  qa.check(boardOnScreen(qa), 'board fully on screen at the smallest scale');
  if (qa.runExists()) exactDrag(qa, PATHS[1], `window scale ${sMin}`);
  const sMax = dragGrip(qa, 600, -600);
  ctx.info.push(`window scale min ${sMin}, max ${sMax}`);
  qa.check(Math.abs(sMax - 1.4) < 0.011, `grip to the largest scale: ${sMax}`);
  qa.check(boardOnScreen(qa), `board fully on screen at scale ${sMax}`);
  qa.check(qa.runExists(), 'run still in progress for the 1.4 drag');
  exactDrag(qa, PATHS[2], `window scale ${sMax}`);
  // /reload keeps the scale.
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(Math.abs(qa.lua1('return PP_NS.UI.GetScale()') - sMax) < 0.011, 'window scale survives /reload');
  qa.check(boardOnScreen(qa), 'board fully on screen after /reload at 1.4');
  exactDrag(qa, PATHS[3], `after /reload at ${sMax}`);
  // Settings > Reset window (also reached through Menu).
  qa.mustClickText('Menu'); qa.advance(200);
  qa.mustClickText('Settings'); qa.advance(300);
  qa.check(qa.screen() === 'settings', `settings screen (got ${qa.screen()})`);
  qa.mustClickText('Reset window'); qa.advance(200);
  qa.check(qa.lua1('return PP_NS.UI.GetScale()') <= 1, `Reset window: scale back to the default (${qa.lua1('return PP_NS.UI.GetScale()')})`);
  qa.checkIdle('settings screen idle');

  // 8. Abandon through the Settings screen's button and its confirm dialog.
  qa.check(qa.runExists(), 'a run is still in progress before abandoning');
  qa.hoverRegion('PP_PROBE.screens.settings.abandon'); qa.unhover();
  qa.clickRegion('PP_PROBE.screens.settings.abandon', 'Abandon run');
  qa.check(qa.exact('Keep playing').length === 1, 'abandon asks first');
  qa.mustClickText('Keep playing'); qa.advance(100);
  qa.check(qa.runExists(), '"Keep playing" keeps the run');
  qa.clickRegion('PP_PROBE.screens.settings.abandon', 'Abandon run');
  qa.clickTopText('Abandon'); qa.advance(600);
  qa.check(!qa.runExists(), 'the run was abandoned');
  qa.check(qa.screen() === 'results' && qa.exact('RUN ABANDONED').length === 1, `results say RUN ABANDONED (screen ${qa.screen()})`);
  qa.leaveResults('Continue');
  qa.checkIdle('home idle');

  // 9. Esc during the move that ends the run: the result is granted once and shown on reopen.
  const escOnLastMove = (kind) => {
    qa.startDungeon('westfall');
    qa.settle();
    const runId = qa.lua1('return PuzzlesPeonsDB.run.id');
    if (kind === 'defeat') {
      qa.lua1(`local run = PuzzlesPeonsDB.run; run.hp = 1
        for i, e in ipairs(run.enemies) do if not e.dead then PP_PROBE.forceIntent(i, "bite", 1) end end
        PP_NS.Screens.battle._sync(false); return 1`);
    } else {
      // Last floor, one enemy left on 1 HP (state set-up): any attack wins.
      qa.lua1(`local run = PuzzlesPeonsDB.run; run.floor = run.floors
        for i, e in ipairs(run.enemies) do if i == 1 then e.hp = 1 else e.hp = 0; e.dead = true end end
        PP_NS.Screens.battle._sync(false); return 1`);
    }
    qa.advance(50);
    const gold0 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
    qa.drag(qa.plan({ weak: kind === 'defeat' })); qa.advance(250);
    qa.check(qa.lua1('return PuzzlesPeonsDB.run') == null, `${kind}: the run ended on this move`);
    qa.check(qa.battleBusy() === true, `${kind}: still presenting the last move`);
    qa.esc();
    hiddenIdle(`Esc on the ${kind} move`);
    const gold1 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
    qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.claimed["${runId}"] == true`), `${kind}: rewards claimed in the commit`);
    qa.open();
    qa.check(qa.screen() === 'results', `${kind}: reopening shows the results (got ${qa.screen()})`);
    qa.reload(cov); qa.open();
    qa.check(qa.lua1('return PuzzlesPeonsDB.profile.gold') === gold1, `${kind}: no second grant after /reload (${gold0} -> ${gold1})`);
    qa.leaveResults('Continue', { watch: true });
  };
  escOnLastMove('defeat');
  escOnLastMove('victory');
  qa.esc();
  hiddenIdle('closed on home');
});

scenario('scale100', 'UI scale 1.0: starter, tutorial floor and a full Elwynn run with exact drags at the default and smallest window scale', (ctx) => {
  const qa = ctx.make({ seed: 707, uiScale: 1.0 });
  qa.chooseStarter('murloc');
  qa.startDungeon('elwynn');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.tutorial ~= nil'), 'the first Elwynn run has the tutorial');
  // The tutorial's own path, dragged as the guide shows it.
  const tut = qa.lua1('return table.concat(PP_NS.Dungeons.elwynn.tutorial.path, ",")').split(',').map(Number);
  exactDrag(qa, tut, 'tutorial move at UI scale 1.0');
  const sMin = dragGrip(qa, -400, 400);
  ctx.info.push(`UI scale 1.0, window min ${sMin}`);
  qa.check(Math.abs(sMin - qa.lua1('return PP_NS.UI.MinScale()')) < 0.011, `grip reaches the smallest scale at UI scale 1.0 (${sMin})`);
  qa.check(boardOnScreen(qa), 'board on screen at UI scale 1.0, smallest window');
  if (qa.runExists()) exactDrag(qa, PATHS[0], `UI scale 1.0, window ${sMin}`);
  if (qa.runExists()) exactDrag(qa, PATHS[3], `UI scale 1.0, window ${sMin}`);
  const r = qa.playRun({ stats: ctx.stats });
  ctx.info.push(`Elwynn ${r.result} in ${r.moves} moves`);
  qa.check(r.result === 'victory', `Elwynn won at UI scale 1.0 (got ${r.result})`);
  qa.leaveResults('Continue');
});

scenario('sweep', 'hover every screen, every Settings control, combat "stay" and reopen-after-combat, a full collection with wheel scrolling, UI scale changes, a corrupt saved run', (ctx) => {
  const qa = ctx.make({ seed: 909 });
  qa.open();
  ctx.info.push(`starter hover points ${qa.hoverSweep()}`);
  qa.harvest('starter hover');
  qa.w.keyDown('Escape'); qa.w.keyUp('Escape'); qa.advance(50);
  qa.chooseStarter('peon');
  // One of every obtainable creature, so the collection grid (7 x 3) has to scroll.
  qa.lua1(`for key, c in pairs(PP_NS.Creatures) do if not c.retired then PP_PROBE.give(key, 10) end end
    PP_PROBE.unlockAll(); PuzzlesPeonsDB.profile.tutorial.drag = true; PuzzlesPeonsDB.profile.gold = 50000; return 1`);
  const nColl = qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.profile.collection) do n = n + 1 end return n');
  qa.harvest('home hover');

  // Team: hover everything, scroll the collection with the wheel, place a creature from the scrolled view.
  qa.mustClickText('Team'); qa.advance(300);
  qa.hoverSweep();
  const T = 'PP_PROBE.screens.team';
  const grid = qa.centerOf(`${T}.grid`);
  qa.w.mouseMove(...grid); qa.advance(16);
  for (let k = 0; k < 6; k++) { qa.w.mouseWheel(-1); qa.advance(16); }
  const offset = qa.lua1(`return ${T}.grid.offset`);
  qa.check(offset > 0, `the mouse wheel scrolls the ${nColl}-creature collection (offset ${offset})`);
  qa.clickRegion(`${T}.slots[3]`, 'slot 3');
  const pick = qa.lua1(`local f = ${T}; for i, c in ipairs(f.grid.cells) do if c:IsVisible() and c.info then return i .. ":" .. c.info.uid end end`);
  const [cell, uid] = pick.split(':');
  qa.clickRegion(`${T}.grid.cells[${cell}]`, 'scrolled collection card');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teams[1][3]') === Number(uid), 'a creature from the scrolled grid went into slot 3');
  // Full team + Set as leader on a creature not in the team: it takes the leader's place.
  const outsider = qa.lua1(`local t = PuzzlesPeonsDB.profile.teams[1]; local inTeam = {} for s = 1, 5 do if t[s] then inTeam[t[s]] = true end end
    for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and not inTeam[c.info.uid] then return i .. ":" .. c.info.uid end end`);
  if (qa.lua1('return PuzzlesPeonsDB.profile.teams[1][5]') == null) {
    qa.clickRegion(`${T}.slots[5]`, 'slot 5');
    const [c5] = outsider.split(':');
    qa.clickRegion(`${T}.grid.cells[${c5}]`, 'card for slot 5');
  }
  const out2 = qa.lua1(`local t = PuzzlesPeonsDB.profile.teams[1]; local inTeam = {} for s = 1, 5 do if t[s] then inTeam[t[s]] = true end end
    for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and not inTeam[c.info.uid] then return i .. ":" .. c.info.uid end end`);
  const [oc, ou] = out2.split(':');
  const oldLead = qa.lua1('return PuzzlesPeonsDB.profile.teams[1][1]');
  qa.clickRegion(`${T}.grid.cells[${oc}]`, 'outsider card');
  qa.clickRegion(`${T}.detail.setLeader`, 'Set as leader (full team)');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teams[1][1]') === Number(ou), 'Set as leader with a full team puts it in slot 1');
  qa.check(qa.lua1(`local t = PuzzlesPeonsDB.profile.teams[1]; for s = 1, 5 do if t[s] == ${oldLead} then return true end end return false`) === false, 'the old leader left the full team');
  qa.harvest('team actions');

  // Settings: every control, checked against db.settings.
  qa.mustClickText('Settings'); qa.advance(300);
  qa.hoverSweep();
  const setting = (k) => qa.lua1(`return tostring(PuzzlesPeonsDB.settings.${k})`);
  for (const [label, key, want] of [['Relaxed 8 s', 'moveTime', 'relaxed'], ['Brisk 4.5 s', 'moveTime', 'brisk'],
    ['Reduced', 'anim', 'reduced'], ['Minimal', 'anim', 'minimal'], ['Stay open', 'combat', 'stay']]) {
    qa.mustClickText(label); qa.advance(50);
    qa.check(setting(key) === want, `Settings "${label}" sets ${key} = ${want} (got ${setting(key)})`);
  }
  for (const [label, key] of [['Sound effects', 'sound'], ['Damage numbers', 'showDamageNumbers']]) {
    const b = setting(key);
    qa.mustClickText(label); qa.advance(50);
    qa.check(setting(key) !== b, `checkbox "${label}" toggles ${key} (${b} -> ${setting(key)})`);
  }
  qa.harvest('settings');

  // A battle at minimal animations, brisk move time, no numbers, combat "stay".
  qa.startDungeon('elwynn');
  qa.check(Math.abs(qa.lua1('return PP_NS.Game.moveTime(PuzzlesPeonsDB)') - qa.lua1('return PP_NS.Combat.moveTime(PuzzlesPeonsDB.run, "brisk")')) < 1e-9, 'brisk move time is in effect');
  qa.hoverSweep(30);
  qa.w.setCombat(true); qa.advance(100);
  qa.check(qa.shown() === true, 'combat "Stay open": the window stays');
  qa.drag(qa.plan()); qa.settle();
  qa.w.setCombat(false); qa.advance(100);
  // Combat "hide" with reopen after combat.
  qa.mustClickText('Menu'); qa.advance(200); qa.mustClickText('Settings'); qa.advance(200);
  qa.mustClickText('Hide the window'); qa.mustClickText('Reopen the window when combat ends'); qa.advance(50);
  qa.check(setting('combat') === 'hide' && setting('reopenAfterCombat') === 'true', 'combat hide + reopen set');
  qa.mustClickText('Full'); qa.mustClickText('Standard 6 s'); qa.advance(50);
  qa.mustClickText('Dungeons'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.home.continue', 'Continue run'); qa.advance(400);
  qa.drag(qa.plan()); qa.advance(200);
  qa.w.setCombat(true); qa.advance(100);
  qa.check(qa.shown() === false, 'hidden for combat');
  qa.w.setCombat(false); qa.advance(300);
  qa.check(qa.shown() === true && qa.screen() === 'battle', `reopened on the battle after combat (shown ${qa.shown()}, ${qa.screen()})`);
  qa.settle();
  qa.check(viewBoard(qa) === modelBoard(qa), 'board in sync after the combat reopen');
  qa.harvest('combat settings');

  // UI scale changes mid-session: the window grows back to a draggable size on the next show.
  const s0 = dragGrip(qa, -400, 400);
  qa.w.setUIScale(1.0); qa.advance(100);
  qa.esc(); qa.open();
  const s1 = dragGrip(qa, -400, 400);
  qa.w.setUIScale(0.64); qa.advance(100);
  qa.esc(); qa.open(); qa.settle();
  const s2 = qa.lua1('return PP_NS.UI.GetScale()');
  ctx.info.push(`window scale ${s0} @0.64 -> ${s1} @1.0 -> ${s2} back @0.64`);
  qa.check(s2 >= qa.lua1('return PP_NS.UI.MinScale()') - 0.001, `after the UI scale drops again the window is raised to the minimum (${s2})`);
  if (qa.runExists() && boardOnScreen(qa)) exactDrag(qa, PATHS[1], 'after UI scale changes');
  qa.harvest('ui scale');

  // Results: hover the reveal, then a corrupt saved run is closed safely on load.
  const r = qa.playRun({ stats: ctx.stats, maxMoves: 60 });
  ctx.info.push(`Elwynn ${r.result}`);
  if (qa.screen() === 'results') {
    for (let k = 0; k < 10; k++) { qa.w.click(...qa.w.centerOf('PuzzlesPeonsFrame')); qa.advance(300); }
    qa.hoverSweep();
    qa.leaveResults('Continue');
  }
  qa.startDungeon('westfall');
  qa.drag(qa.plan()); qa.settle();
  qa.lua1('PuzzlesPeonsDB.run.board.cells[7] = "bogus"; return 1');
  qa.reload(cov);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run == nil and PuzzlesPeonsDB.lastResult ~= nil and PuzzlesPeonsDB.lastResult.corrupt == true'), 'a corrupt saved run is closed on load with a pending result');
  qa.open();
  qa.check(qa.screen() === 'results', `the corrupt run shows its results (got ${qa.screen()})`);
  qa.check(qa.w.findText('could not be resumed').length > 0, 'results explain the run could not be resumed');
  qa.leaveResults('Continue');
  // The team table with holes survives SavedVariables.
  qa.lua1('local t = PuzzlesPeonsDB.profile.teams[1]; t[2] = nil; t[4] = nil; return 1');
  qa.reload(cov);
  qa.check(qa.lua1('local t = PuzzlesPeonsDB.profile.teams[1]; return t[1] ~= nil and t[2] == nil and t[3] ~= nil and t[4] == nil and t[5] ~= nil'), 'a team with holes survives /reload');
  qa.open(); qa.mustClickText('Team'); qa.advance(300); qa.hoverSweep();
  qa.harvest('sweep end');
});

scenario('selfcheck', '/pp check and /pp check sound: async report in PuzzlesPeonsDB.selfCheck, game state untouched, survives /reload', (ctx) => {
  const qa = ctx.make({ seed: 808 });
  qa.chooseStarter('kobold');
  qa.startDungeon('elwynn');
  qa.settle();
  const state = () => qa.lua1('return PP_NS.Board.serialize(PuzzlesPeonsDB.run.board) .. "|" .. PuzzlesPeonsDB.run.turn .. "|" .. PuzzlesPeonsDB.run.hp .. "|" .. PuzzlesPeonsDB.run.rng .. "|" .. PuzzlesPeonsDB.profile.gold .. "|" .. PuzzlesPeonsDB.profile.nextUid .. "|" .. tostring(PP_NS.UI.current) .. "|" .. tostring(PuzzlesPeonsFrame:IsShown())');
  const before = state();
  const chat0 = qa.w.getChat().length;
  qa.w.runSlash('/pp help');
  qa.check(qa.w.getChat().slice(chat0).some((c) => c.text.includes('/pp check')), '/pp help lists /pp check');
  const wait = (label) => {
    let t = 0;
    for (; t < 90000 && !qa.lua1('return PuzzlesPeonsDB.selfCheck and PuzzlesPeonsDB.selfCheck.done == true'); t += 250) qa.advance(250);
    qa.check(t < 90000, `${label} finished (${t} ms)`);
    return t;
  };
  const chat1 = qa.w.getChat().length;
  qa.w.runSlash('/pp check');
  qa.advance(50);
  qa.check(qa.lua1('return PuzzlesPeonsDB.selfCheck ~= nil and PuzzlesPeonsDB.selfCheck.done == false'), 'the report exists (done = false) as soon as the check starts');
  qa.w.runSlash('/pp check');
  qa.check(qa.w.getChat().slice(chat1).some((c) => c.text.includes('already running')), 'a second /pp check while running says so');
  const ms = wait('/pp check');
  ctx.info.push(`self-check took ${ms} ms emulated`);
  const lines = qa.w.getChat().slice(chat1).map((c) => c.text.replace(/\|c[0-9a-f]{8}|\|r/gi, ''));
  for (const cat of ['build', 'api', 'scale', 'textures', 'models', 'sounds', 'memory']) {
    qa.check(lines.some((l) => l.trim().startsWith(cat + ':')), `chat summary has a ${cat} line`);
  }
  qa.check(lines.some((l) => l.includes('safe to /reload')), 'chat says when it is safe to /reload');
  const summary = lines.filter((l) => /^\s+\w+:/.test(l)).map((l) => l.trim());
  ctx.info.push('summary: ' + summary.join(' | '));
  qa.check(state() === before, `the check changed no game state (${before} -> ${state()})`);
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.selfCheck; return r.build == "1.60.1.70959" and type(r.time) == "number" and #r.results.models.items == 57'), 'report has build, time and one row per creature display plus the control');
  qa.check(qa.lua1('local c = PuzzlesPeonsDB.selfCheck.results.textures; return c.pass + c.fail + c.skip') >= 40, 'report has a row per texture');
  qa.check(qa.lua1('local s = PuzzlesPeonsDB.selfCheck.results.sounds; return s.skip == 1 and s.pass == 0'), 'sounds are skipped without "sound"');
  qa.esc();
  qa.checkIdle('after the self-check, window closed', 1000);
  qa.reload(cov);
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.selfCheck; return r ~= nil and r.done == true and r.results.models ~= nil'), 'the report survives /reload');
  // With sound: every kit/file is asked whether it will play, except alert cues.
  qa.lua1('PuzzlesPeonsDB.settings.sound = true; return 1');
  const sounds0 = qa.w.getSounds().length;
  qa.w.runSlash('/pp check sound');
  wait('/pp check sound');
  const snd = qa.lua1('local s = PuzzlesPeonsDB.selfCheck.results.sounds; return s.pass .. "/" .. s.fail .. "/" .. s.skip');
  ctx.info.push(`sounds pass/fail/skip ${snd}`);
  qa.check(Number(snd.split('/')[0]) > 0, `sound ids were tried (${snd})`);
  const played = qa.w.getSounds().slice(sounds0).filter((s) => s.kind === 'PlaySound').map((s) => String(s.id));
  qa.check(!played.some((p) => p === '8960' || p === '8959'), 'ready-check and raid-warning sounds are never played');
  // Sound off: skipped with a chat line.
  qa.lua1('PuzzlesPeonsDB.settings.sound = false; return 1');
  const chat2 = qa.w.getChat().length;
  qa.w.runSlash('/pp check sound');
  wait('/pp check sound (sound off)');
  qa.check(qa.lua1('local s = PuzzlesPeonsDB.selfCheck.results.sounds; return s.pass == 0 and s.skip == 1'), 'with sound off the sound check is skipped');
  qa.check(qa.w.getChat().slice(chat2).some((c) => c.text.includes('sound is off')), 'and says so in chat');
  // /reload in the middle of a check leaves a report marked not done.
  qa.w.runSlash('/pp check'); qa.advance(300);
  qa.reload(cov);
  qa.check(qa.lua1('return PuzzlesPeonsDB.selfCheck.done') === false, 'a check cut short by /reload is saved as done = false');
  qa.harvest('self-check');
});

scenario('forced', 'FORCED intents (state set-up, not natural play): every enemy action, status expiry and threshold, so coverage does not hang on one seed', (ctx) => {
  const qa = ctx.make({ seed: 1001 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  // Enemies that weak moves cannot kill; the team is topped up before each move.
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp = 50000, 60000 end PP_NS.Screens.battle._sync(false) return 1');
  const topUp = () => qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; PP_NS.Screens.battle._sync(false); return 1');
  const pres = (k) => qa.coverage().pres[k] || 0;
  const forced = [['mystic_mend', 'enemyAction:heal'], ['poison_bite', 'enemyAction:poison'], ['hide_up', 'enemyAction:shield'],
    ['overheat', 'enemyAction:absorb'], ['vancleef_vanish', 'enemyAction:comboShield'], ['rally', 'enemyAction:haste'],
    ['net', 'enemyAction:bind'], ['blight_dust', 'enemyAction:blight'], ['blade_flurry', 'enemyAction:multiHit']];
  const ticks = ['statusTick:poison', 'statusTick:haste', 'statusTick:bind', 'statusTick:enemyShield', 'statusTick:absorb', 'statusTick:comboShield'];
  const tick0 = Object.fromEntries(ticks.map((k) => [k, pres(k)]));
  for (const [key, k] of forced) {
    if (!qa.runExists()) break;
    const before = pres(k);
    topUp();
    qa.lua1(`PP_PROBE.forceIntent(1, "${key}", 1); PP_NS.Screens.battle._sync(false); return 1`);
    qa.advance(50);
    qa.drag(qa.plan({ weak: true }));
    qa.settle();
    qa.check(pres(k) > before, `forced ${key}: ${k} presented`);
  }
  for (let n = 0; n < 4 && qa.runExists(); n++) { topUp(); qa.drag(qa.plan({ weak: true })); qa.settle(); }
  for (const k of ticks) qa.check(pres(k) > tick0[k], `forced statuses expire: ${k} presented`);
  // Thresholds: enrage and an action override fire on the next hit.
  const en0 = pres('enemyStatus:enraged'), th0 = pres('enemyStatus:threshold');
  topUp();
  qa.lua1('local e = PuzzlesPeonsDB.run.enemies[1]; e.thresholds = { { below = 0.9999, enrage = true }, { below = 0.9998, action = "rally" } }; e.fired = nil; e.hp = 49000; return 1');
  qa.drag(qa.plan()); qa.settle();
  qa.check(pres('enemyStatus:enraged') > en0, 'forced threshold: enrage presented');
  qa.check(pres('enemyStatus:threshold') > th0, 'forced threshold: action override presented');
  qa.harvest('forced intents');
  ctx.info.push('forced: ' + forced.map(([key]) => key).join(' ') + ', thresholds');
});

scenario('selfcheck-timeout', 'the self-check when no model ever fires OnModelLoaded (the timeout path, in memory)', (ctx) => {
  const qa = ctx.make({ mutate: [['UI/SelfCheck.lua', 'if m.HasScript and m:HasScript("OnModelLoaded") then', 'if false then']] });
  qa.open(); qa.esc();
  qa.w.runSlash('/pp check');
  let t = 0;
  for (; t < 180000 && !qa.lua1('return PuzzlesPeonsDB.selfCheck.done'); t += 500) qa.advance(500);
  qa.check(t < 180000, `the check finishes with every model timing out (${t} ms)`);
  const rows = qa.lua1('return #PuzzlesPeonsDB.selfCheck.results.models.items');
  qa.check(rows === 57, `one model row per display plus the control (${rows})`);
  const slow = qa.lua1(`local n = 0 for _, it in ipairs(PuzzlesPeonsDB.selfCheck.results.models.items) do
    if not it.control and it.loaded == false and (it.seconds or 0) >= 2.9 then n = n + 1 end end return n`);
  qa.check(slow === 56, `every display waited for the timeout and is marked not loaded (${slow})`);
  ctx.info.push(`all-timeout check took ${t} ms emulated`);
  qa.checkIdle('after the timed-out check', 500);
});

// ---------------------------------------------------------------------------------------------------------------
const finish = () => {
  console.log('\n== coverage (presented in full / committed)');
  const missing = [];
  for (const k of REQUIRED) {
    const p = cov.pres[k] || 0, c = cov.com[k] || 0;
    if (!p) missing.push(k);
    console.log(`  ${p ? 'ok  ' : 'MISS'} ${k.padEnd(26)} presented ${String(p).padStart(4)}  committed ${String(c).padStart(4)}  ${cov.by[k] ? [...cov.by[k]].join(',') : ''}`);
  }
  const extra = Object.keys(cov.pres).filter((k) => !REQUIRED.includes(k)).sort();
  console.log(`  also presented: ${extra.join(', ')}`);
  console.log(`  logs presented ${cov.logs}, of which skipped/interrupted ${cov.partial}`);
  console.log('\n== scenarios');
  let failed = 0;
  for (const r of results) {
    failed += r.failed;
    console.log(`  ${r.failed ? 'FAIL' : 'ok  '} ${r.name.padEnd(12)} ${r.checks - r.failed}/${r.checks}  ${r.info}${r.actives ? '  actives: ' + r.actives : ''}`);
  }
  const full = !only.length;
  if (full && missing.length) console.log(`\nFAIL: never presented: ${missing.join(', ')}`);
  if (!results.length) console.log(`
FAIL: no scenario ran${only.length ? ' (unknown name: ' + only.join(', ') + ')' : ''}`);
  const ok = results.length > 0 && failed === 0 && (!full || missing.length === 0);
  console.log(ok ? '\nALL PASSED' : '\nFAILED');
  process.exit(ok ? 0 : 1);
};
finish();
