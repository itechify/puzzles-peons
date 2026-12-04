// Broad end-to-end QA in the emulator, through the real UI (hit-tested clicks and drags).
// Each scenario runs in its own emulated client. Lua is used only to read state and to set up profiles
// (levels, unlocks, gold, items, teams) or, where marked "forced", a specific enemy intent.
// Usage (repo root): node tools/qa/scenarios.mjs [name ...]      (no names = all)
// Exit status 1 if any check fails or a required presentation was never played.
import { QA, Coverage } from './lib.mjs';

// Progressive disclosure (#53): assists, badges, Upgrades and latent slots show once they become useful. Scenarios that
// set up a late save and go straight for those controls open them first (state, not a weaker rule); the `polish53`
// scenario checks the natural flow from a fresh save.
// #81: the systems staged over the first hour (the Ledger, Feats, the Bounty Board, the Quartermaster, the daily) open
// the same way; the `onboarding81` scenario checks their natural flow.
function openFeatures(qa) {
  qa.lua1(`local t = PuzzlesPeonsDB.profile.tutorial; for _, k in ipairs({ "assists", "badges", "upgrades", "latents" }) do t["open_" .. k] = true; t["hint_" .. k] = true end
    for _, k in ipairs({ "ledger", "feats", "bounties", "quartermaster", "daily" }) do t["open_" .. k] = true; t["hint_" .. k] = true; t["seen_" .. k] = true end
    PP_NS.UI.Refresh(); if PP_NS.UI.RefreshNav then PP_NS.UI.RefreshNav() end return 1`);
}

// 1.0 (#123): Esc closes the top panel before the window, so "close the window with Esc" is one Esc per open layer.
const escOut = (qa) => { for (let i = 0; i < 6 && qa.shown(); i++) qa.esc(); };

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
  // Revision 5 (Shadowfang Keep): the curse, Shadow Port and the veil, and the two statuses running out.
  'enemyAction:convert', 'enemyAction:phase', 'enemyAction:veil', 'statusTick:phased', 'statusTick:veil',
  // Board mechanics (Rising Water, Volatile Bombs) and their counters.
  'enemyAction:flood', 'enemyAction:bombs', 'statusTick:flood', 'statusTick:fuse', 'explode', 'board:bombCombo',
  'active:drain', 'active:defuse',
  // Blackfathom Deeps and Gnomeregan: Kelris's Sleep binds two members; a threshold that swaps the pattern
  // (Aku'mai's two-row flood, Thermaplugg's bomb frenzy).
  'enemyAction:bindMany', 'enemyStatus:phase',
  'enemyAction:skillDelay', 'enemyAction:leaderSwap', 'enemyAction:atkDown', 'enemyAction:rcvDown', 'enemyAction:attributeChange',
  'statusTick:leaderSwap', 'statusTick:atkDown', 'statusTick:rcvDown', 'statusTick:attributeChange',
  // Active effects #27 and #28 (scenario "activefx").
  'active:boardChange', 'active:makeRow', 'active:makeCol', 'active:haste', 'active:addCombos', 'active:noSkyfall',
  'statusTick:noSkyfall',
  // Locked orbs and Poison orbs (Heroic hazards) and their counters.
  'enemyAction:lock', 'enemyAction:poisonOrbs', 'poisonOrbs', 'active:unlock', 'active:cleanse',
  // Board hazards 2: 'enemyAction:dim', 'statusTick:dim', 'enemyAction:tape', 'statusTick:tape', 'enemyAction:forceStart', 'enemyAction:spinners', 'statusTick:spin', 'enemyAction:hide', 'statusTick:hide', 'enemyAction:clouds', 'statusTick:cloud',
  // Enhanced orbs (#8) and the actives enhance / attributeChange (#29) (scenario "enhanced").
  'active:enhance', 'active:attributeChange', 'board:plusCombo',
  // Awoken Bind (#17) and the unbind of L-Shape Heal / Recover Bind / a 5+ Heal combo (#6, #7) (scenario "awaken2").
  'enemyAction:awokenBind', 'statusTick:awokenBind', 'unbind',
  // #76 (scenario "wailing76"): the snake forms, Naralex's song and his waking.
  'enemyAction:transform', 'song', 'naralexWakes',
  // #85 (scenario "scarlet85"): a waiting enemy steps in, and Scarlet Resurrection raises the fallen one.
  'enemyEnters', 'enemyAction:revive',
  // #86: the gong and the Titan guardians join an ongoing fight.
  'reinforcements',
  // #91 (scenario "zf91"): Bly's crew strikes, Maraudon's water seeps, Celebras is redeemed and heals.
  'allyStrike', 'watersSeep', 'redeemed', 'allyHeal',
  // #92: the encounter clocks and the fast Emperor kill.
  'endgameClock', 'moiraLeaves',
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
const viewBoard = (qa) => qa.lua1('local S = PP_NS.Screens.battle._state(); local b = {} for i = 1, S.view.cols * S.view.rows do b[i] = S.view:GetCells()[i] or "-" end return table.concat(b, ",")');
const modelBoard = (qa) => qa.lua1('local r = PuzzlesPeonsDB.run; local b = {} for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do b[i] = r.board.cells[i] or "-" end return table.concat(b, ",")');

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
// #62: the helper rides in slot 6, borrowed for the next run, never an own creature. A scenario that played with an own
// slot-5 helper borrows the same creature through the real transport (a guildmate's record, then the pick), so its run
// keeps that leader skill; the creature in slot 5 is now a plain fifth member.
function borrowFor(qa, key, level, from = 'Ada Lender') {
  const P = qa.lua1('return PP_NS.Helpers.PREFIX');
  qa.w.receiveAddonMessage(P, `H:1:${key}:${level}:0:`, 'GUILD', from);
  qa.w.advance(1100);
  const ok = qa.lua1(`return PP_NS.HelperNet.Pick(PP_NS.Helpers.normName("${from}")) and 1 or 0`) === 1;
  qa.check(ok, `${from}'s ${key} is borrowed for the next run`);
  return ok;
}
// #62: moves a creature that played as the team's own slot-5 helper over to slot 6, borrowed at the same level, so the run's
// team is the same five bodies with the same two leader skills as before the team of six.
function lendBack(qa, key, from = 'Ada Lender') {
  const level = qa.lua1(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]
    for s = 1, 5 do local e = t[s] and p.collection[t[s]]; if e and e.key == "${key}" then t[s] = nil; return e.level end end return nil`);
  qa.check(level != null, `${key} leaves the own slots to be borrowed for slot 6`);
  return borrowFor(qa, key, level, from);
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
  const r0 = qa.playRun({ stats: ctx.stats });
  ctx.info.push(`Elwynn stage 1 ${r0.result} in ${r0.moves} moves`);
  // #64: the first run is Elwynn's first stage (the tutorial floor first); its clear opens the second stage. The second
  // and third are then set as cleared from Lua, so the next Start plays the dungeon itself (Hogger).
  qa.check(r0.result === 'victory' && qa.lua1(`local p = PuzzlesPeonsDB.profile; local S = PP_NS.Stages
    return p.dungeons.elwynn.stages.northshire.clears == 1 and S.frontier(p, "elwynn").key == "fargodeep" and p.dungeons.westfall == nil`) === true,
    `the first run clears Northshire and opens Fargodeep Mine, and Westfall stays closed (got ${r0.result})`);
  qa.leaveResults('Continue', { watch: true });
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.dungeons.elwynn.stages.fargodeep = { clears = 1 }; p.dungeons.elwynn.stages.crystal_lake = { clears = 1 }; return 1`);
  qa.startDungeon('elwynn');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage == nil and PuzzlesPeonsDB.run.floors') === 4, 'with the stages cleared the Start plays the main stage');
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
  const capText = (slot) => qa.lua1(`local t = ${T}.slots[${slot}].caption:GetText() or ""; return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))`);
  qa.check(capText(5) !== 'Helper' && capText(6) === 'Helper',
    `slot 5 is a plain member; slot 6, the helper's place, reads "Helper" (#62, #82) (${capText(5)} / ${capText(6)})`);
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

scenario('westfall', 'Westfall full run, a team of six (five own and a borrowed helper), every ready active clicked, targets switched', (ctx) => {
  const qa = ctx.make({ seed: 202 });
  qa.chooseStarter('peon');
  setupTeam(qa, ['orc_peon', 'human_peasant', 'murloc_forager', 'murloc_oracle', 'harvest_golem'], 9);
  borrowFor(qa, 'harvest_golem', 9);
  qa.startDungeon('westfall');
  qa.check(teamShape(qa) === '6:orc_peon,human_peasant,murloc_forager,murloc_oracle,harvest_golem,harvest_golem*', `team snapshot with helper flag (${teamShape(qa)})`);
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
  // #62: level 20 (was 15) against the retuned Deadmines, and Hogger's leader skill plays from slot 6.
  setupTeam(qa, ['black_whelp', 'defias_bandit', 'kobold_tunneler', 'murloc_forager', 'hogger'], 20);
  borrowFor(qa, 'hogger', 20);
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
  borrowFor(qa, 'hogger', 18);
  qa.mustClickText('Team'); qa.advance(300);
  qa.check(qa.exact('Borrowed').length === 1 && qa.lua1('return PP_PROBE.screens.team.slots[6].info.key') === 'hogger', 'slot 6 shows the borrowed helper, captioned Borrowed (#82)');
  qa.startDungeon('westfall');
  const shape = '5:kobold_geomancer,kobold_tunneler,riverpaw_mystic,hogger,hogger*';
  qa.check(teamShape(qa) === shape, `run team is compacted, helper flagged (${teamShape(qa)})`);
  qa.check(qa.lua1(`local S = PP_NS.Screens.battle._state()
    return S.cards[5]:IsVisible() and not S.cards[6]:IsVisible() and S.cards[5].baseX > S.cards[4].baseX + 2 * S.cards[4]:GetWidth()
      and S.emptySlots[5]:IsVisible() and not S.emptySlots[6]:IsVisible()`), 'five cards shown, the helper in the last place and place 5 empty (#62)');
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
  // The last drag can end on the board's bottom-left cells, which is where the results screen puts Continue:
  // the stationary mouse then raises that button's tooltip, whose title is also "Continue".
  qa.unhover();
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
  // #118: the move time is not a setting, so Settings offers no pace.
  qa.check(qa.containing('Move time').length === 0 && qa.exact('Brisk 4.5 s').length === 0, 'Settings has no move time choice');
  for (const [label, key, want] of [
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

  // A battle at minimal animations, no numbers, combat "stay", with an old save's "brisk" pace left in the settings.
  qa.lua1('PuzzlesPeonsDB.settings.moveTime = "brisk"; return 1');
  qa.startDungeon('elwynn');
  qa.check(qa.lua1('return PP_NS.Game.moveTime(PuzzlesPeonsDB)') === qa.lua1('return PP_NS.Combat.moveTime(PuzzlesPeonsDB.run)'), 'an old "brisk" pace is ignored (#118)');
  qa.hoverSweep(30);
  qa.w.setCombat(true); qa.advance(100);
  qa.check(qa.shown() === true, 'combat "Stay open": the window stays');
  qa.drag(qa.plan()); qa.settle();
  qa.w.setCombat(false); qa.advance(100);
  // Combat "hide" with reopen after combat.
  qa.mustClickText('Menu'); qa.advance(200); qa.mustClickText('Settings'); qa.advance(200);
  qa.mustClickText('Hide the window'); qa.mustClickText('Reopen the window when combat ends'); qa.advance(50);
  qa.check(setting('combat') === 'hide' && setting('reopenAfterCombat') === 'true', 'combat hide + reopen set');
  qa.mustClickText('Full'); qa.advance(50);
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
  for (const cat of ['build', 'api', 'scale', 'fonts', 'textures', 'models', 'sounds', 'memory']) {
    qa.check(lines.some((l) => l.trim().startsWith(cat + ':')), `chat summary has a ${cat} line`);
  }
  qa.check(lines.some((l) => l.includes('safe to /reload')), 'chat says when it is safe to /reload');
  const summary = lines.filter((l) => /^\s+\w+:/.test(l)).map((l) => l.trim());
  ctx.info.push('summary: ' + summary.join(' | '));
  qa.check(state() === before, `the check changed no game state (${before} -> ${state()})`);
  // One row per creature display in AssetIds (SelfCheck reads the same table) plus the control row.
  const displays = qa.lua1(`local n = 0 for _, c in pairs(PP_NS.AssetIds.creatures) do if type(c) == 'table' and c.display then n = n + 1 end end return n`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.selfCheck; return r.build == "1.60.1.70959" and type(r.time) == "number" and #r.results.models.items == ${displays + 1}`), `report has build, time and one row per creature display plus the control (${displays} + 1)`);
  qa.check(qa.lua1('local c = PuzzlesPeonsDB.selfCheck.results.textures; return c.pass + c.fail + c.skip') >= 40, 'report has a row per texture');
  // The fonts probe (calibrates the emulator's text metrics against the client): the emulator must measure what the
  // probe says it expects, so the client's first report is a like-for-like comparison.
  const fonts = qa.lua1(`local c = PuzzlesPeonsDB.selfCheck.results.fonts; if not c then return "none" end
    local a, b = c.items[1] or {}, c.items[2] or {}
    return string.format("%d|%s|%s|%s|%s|%s|%s|%s|%s", c.pass, tostring(a.width), tostring(a.lineHeight), tostring(b.height), tostring(b.lines),
      tostring(a.expectedWidth), tostring(a.expectedLineHeight), tostring(b.expectedHeight), tostring(b.expectedLines))`);
  ctx.info.push(`fonts ${fonts}`);
  const fv = fonts.split('|').map(Number);
  qa.check(fonts !== 'none' && fv[0] === 2, `the report has a fonts category with two rows (${fonts})`);
  qa.check(Math.abs(fv[1] - fv[5]) < 0.5 && fv[2] === fv[6] && fv[3] === fv[7] && fv[4] === fv[8], `the emulator measures what the probe expects (${fonts})`);
  qa.check(lines.some((l) => /fonts: 2 ok \(width [\d.]+, emulator [\d.]+; line \d+, \d+; wrapped \d+ px \/ \d+ lines, \d+ \/ \d+\)/.test(l)), 'the chat summary gives the numbers');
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
    ['net', 'enemyAction:bind'], ['blight_dust', 'enemyAction:blight'], ['blade_flurry', 'enemyAction:multiHit'],
    // Revision 5. Shadow Port lasts one move, so enemy 1 is back in reach well before the threshold move below.
    ['curse_of_the_worgen', 'enemyAction:convert'], ['shadow_port', 'enemyAction:phase'], ['veil_of_shadow', 'enemyAction:veil'],
    // Blackfathom: Sleep binds two members at once.
    ['kelris_sleep', 'enemyAction:bindMany']];
  const ticks = ['statusTick:poison', 'statusTick:haste', 'statusTick:bind', 'statusTick:enemyShield', 'statusTick:absorb', 'statusTick:comboShield',
    'statusTick:phased', 'statusTick:veil'];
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
  const en0 = pres('enemyStatus:enraged'), th0 = pres('enemyStatus:threshold'), ph0 = pres('enemyStatus:phase');
  topUp();
  qa.lua1('local e = PuzzlesPeonsDB.run.enemies[1]; e.thresholds = { { below = 0.9999, enrage = true }, { below = 0.9998, action = "rally", pattern = { "sniff", "rally" } } }; e.fired = nil; e.hp = 49000; return 1');
  qa.drag(qa.plan()); qa.settle();
  qa.check(pres('enemyStatus:enraged') > en0, 'forced threshold: enrage presented');
  qa.check(pres('enemyStatus:threshold') > th0, 'forced threshold: action override presented');
  qa.check(pres('enemyStatus:phase') > ph0 && qa.lua1('local e = PuzzlesPeonsDB.run.enemies[1]; return e.dead or e.pattern[1] == "sniff"') === true,
    'forced threshold: a new pattern (a second phase) presented and kept');
  qa.harvest('forced intents');
  ctx.info.push('forced: ' + forced.map(([key]) => key).join(' ') + ', thresholds');
});

// Each forced rule is applied by an enemy action, then exercised by a real board drag.
for (const [name, action, flag] of [['damageVoid', 'damage_void', 'voided'], ['damageAbsorb', 'damage_absorb', 'damageAbsorbed'], ['resolve', 'last_stand', 'resolved']]) {
  scenario(name, 'forced enemy rule, hit cue, expiry and committed view', (ctx) => {
    const qa = ctx.make({ seed: 1001 });
    qa.chooseStarter('kobold');
    setupTeam(qa, ['kobold_geomancer'], 15);
    qa.startDungeon('elwynn'); qa.settle();
    qa.lua1(`local r = PuzzlesPeonsDB.run; local e = r.enemies[1]
      r.enemies = { e }; e.hp, e.maxHp, e.atk = 50000, 60000, 0; e.endure = nil
      PP_PROBE.forceIntent(1, "${action}", 1); PP_NS.Screens.battle._sync(false); return 1`);
    qa.drag(qa.plan({ weak: true })); qa.settle();
    qa.check(qa.lua1(`return PuzzlesPeonsDB.run.enemies[1].status.${name} ~= nil`), `${name} applied by enemy action`);
    qa.reload(cov); qa.open(); qa.settle();
    qa.check(qa.lua1(`return PP_NS.Screens.battle._state().slots[1].rulePlates.${name}:IsShown()`), `${name} plate survives reload`);
    qa.lua1(`local r = PuzzlesPeonsDB.run; local e = r.enemies[1]; e.cd = 99; e.status.${name}.threshold = ${name === 'resolve' ? '0.5' : '1'}
      e.hp, e.maxHp = ${name === 'resolve' ? '10, 10' : '50000, 60000'}
      r.board = PP_NS.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
      PP_NS.Screens.battle._sync(false); return 1`);
    qa.check(qa.lua1(`return PP_NS.Screens.battle._state().slots[1].rulePlates.${name}:IsShown()`), `${name} plate visible`);
    qa.drag([28, 27]); qa.settle();
    qa.check(qa.lua1(`local r = PuzzlesPeonsDB.run; return r and ${name === 'damageAbsorb' ? 'r.enemies[1].hp > 50000 and r.enemies[1].hp <= 60000' : `r.enemies[1].hp == ${name === 'resolve' ? 1 : 50000}`}`), `${name} hit committed`);
    qa.check(qa.lua1(`local S = PP_NS.Screens.battle._state(); return S.vm.enemies[1].hp == PuzzlesPeonsDB.run.enemies[1].hp`), `${name} view matches commit`);
    qa.lua1(`local r = PuzzlesPeonsDB.run; r.enemies[1].status.${name}.turns = 1; r.enemies[1].hp = 50000; r.enemies[1].maxHp = 60000; PP_NS.Screens.battle._sync(false); return 1`);
    qa.drag(qa.plan({ weak: true })); qa.settle();
    qa.check(qa.lua1(`return PuzzlesPeonsDB.run.enemies[1].status.${name} == nil`), `${name} expired`);
    qa.check(qa.lua1(`return not PP_NS.Screens.battle._state().slots[1].rulePlates.${name}:IsShown()`), `${name} expired plate hidden`);
  });
}

// Team effects: forced intents are the only state setup after starting the battle.
for (const [name, action] of [['skillDelay', 'skill_drain'], ['leaderSwap', 'scramble_leader'], ['atkDown', 'weaken_team'], ['rcvDown', 'wither_team'], ['attributeChange', 'shadow_team']]) {
  scenario(name, 'forced team effect, presentation, reload and expiry', (ctx) => {
    const qa = ctx.make({ seed: 1501 });
    qa.chooseStarter('kobold');
    setupTeam(qa, ['kobold_geomancer', 'kobold_miner', 'orc_peon', 'murloc_tidehunter', 'hogger'], 15);
    qa.startDungeon('elwynn'); qa.settle();
    const original = teamShape(qa);
    qa.lua1(`local r = PuzzlesPeonsDB.run; local e = r.enemies[1]
      r.enemies = {e}; e.hp, e.maxHp, e.atk, e.endure = 999999, 999999, 0, nil
      PP_PROBE.forceIntent(1, "${action}", 1); PP_NS.Screens.battle._sync(false); return 1`);
    qa.drag(qa.plan({ weak: true })); qa.settle();
    qa.check((qa.coverage().pres[`enemyAction:${name}`] || 0) > 0, `${name} presented`);
    qa.check(qa.lua1(`local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run
      return S.vm.team[1].attr == r.team[1].attr and S.vm.team[1].cd == r.team[1].cd and S.vm.team[1].uid == r.team[1].uid`), '${name} view matches commit');
    if (name === 'atkDown' || name === 'rcvDown') qa.check(qa.exact(`${name === 'atkDown' ? 'ATK' : 'RCV'} -25% 2`).length === 1, 'debuff chip shows percentage and turns');
    if (name === 'leaderSwap') qa.check(qa.exact('Lead 2').length === 1 && teamShape(qa) !== original, `swapped leader and timer visible: ${qa.lua1('return PP_NS.Screens.battle._state().cards[1].lead:GetText()')} ${original} -> ${teamShape(qa)}`);
    if (name === 'attributeChange') qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].attr') === 'shadow', 'changed main attribute');
    const shape = teamShape(qa);
    qa.reload(cov); qa.open(); qa.settle();
    qa.check(teamShape(qa) === shape, 'reload preserves member order');
    qa.lua1('PuzzlesPeonsDB.run.enemies[1].cd = 99; PP_NS.Screens.battle._sync(false); return 1');
    for (let turn = 0; turn < 2; turn++) { qa.drag(qa.plan({ weak: true })); qa.settle(); }
    if (name === 'leaderSwap') qa.check(teamShape(qa) === original, 'original leader restored');
    if (name === 'atkDown' || name === 'rcvDown' || name === 'leaderSwap') qa.check(qa.lua1(`return PuzzlesPeonsDB.run.status.${name} == nil`), '${name} expired');
    if (name === 'attributeChange') qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].attributeChange == nil'), 'attribute expired');
    qa.checkIdle('team effect expiry');
    qa.lua1(`PP_PROBE.forceIntent(1, "${action}", 1); PP_NS.Screens.battle._sync(false); return 1`);
    qa.drag(qa.plan({ weak: true }));
    qa.clickRegion('PP_NS.Screens.battle._state().skip', 'skip team effect'); qa.settle();
    qa.check(qa.lua1(`local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run
      return S.vm.team[1].uid == r.team[1].uid and S.vm.team[1].cd == r.team[1].cd and S.vm.team[1].attr == r.team[1].attr`), 'skip ends on committed team');
  });
}

// Board mechanics (Rising Water, Volatile Bombs): both enemy actions forced through the real UI, the water
// blocking a real drag, recede, fuses burning down to an explosion, a bomb match, and the two counters.
// Lua sets up state only (intents, a known board, two test-only actives); every move is a real drag.
const VIEW_MAPS = `local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run; local b = r.board
  local bad = {}
  for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do
    local e = b.fx and b.fx[i]; local want = e and e.turns or nil
    if S.view.flood[i] ~= want then bad[#bad + 1] = "water" .. i end
    local m = b.meta and b.meta[i]; local fuse = m and m.fuse or nil
    if S.view.meta[i] ~= fuse then bad[#bad + 1] = "fuse" .. i end
    local orb = S.view.orbs[i]
    if orb and orb.fuseN ~= fuse then bad[#bad + 1] = "label" .. i end
    local w = S.view.water and S.view.water[i]
    local shown = w and w.tex:IsShown() or false
    if shown ~= (want ~= nil) then bad[#bad + 1] = "overlay" .. i end
  end
  return table.concat(bad, ",")`;
// Row 5 F F H F N L on a quiet board: dragging 28 into 27 lines up F F F on 25-27, and nothing else matches.
const QUIET_ROWS = ['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'FFHFNL'];
const setBoard = (qa, rows, keepMaps = true) => qa.lua1(`local r = PuzzlesPeonsDB.run; local b = PP_NS.Board.fromRows({ "${rows.join('","')}" })
  if ${keepMaps ? 'true' : 'false'} then b.fx = r.board.fx; b.meta = r.board.meta end
  if b.meta then for i in pairs(b.meta) do if b.cells[i] ~= "bomb" then b.cells[i] = "bomb" end end end
  r.board = b; PP_NS.Screens.battle._sync(false); return 1`);

scenario('boardmech', 'BOARD MECHANICS (forced intents): Rising Water and Volatile Bombs through the real UI, drain and defuse', (ctx) => {
  const qa = ctx.make({ seed: 1201 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp = 50000, 60000 end PP_NS.Screens.battle._sync(false) return 1');
  const topUp = () => qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; PP_NS.Screens.battle._sync(false); return 1');
  const pres = (k) => qa.coverage().pres[k] || 0;
  const turn = () => qa.lua1('return PuzzlesPeonsDB.run.turn');
  const lastCombos = () => qa.lua1('return PP_PROBE.lastCombos');
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(db, path)
      local ev, why = orig(db, path)
      PP_PROBE.lastCombos = nil
      for _, e in ipairs(ev or {}) do if e.type == "comboTotal" then PP_PROBE.lastCombos = e.combos end end
      return ev, why
    end return 1`);
  const quietEnemy = () => qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do
      if not e.dead then e.pattern = { "sniff" }; e.step = 1; e.override = nil; e.cd = 9
        e.intent = PP_NS.Combat.makeIntent(PuzzlesPeonsDB.run, e, PP_NS.RNG.new(1)) end end
    PP_NS.Screens.battle._sync(false) return 1`);

  // Rising Water: the bottom two rows flood for 2 turns.
  topUp();
  const f0 = pres('enemyAction:flood');
  qa.lua1('PP_PROBE.forceIntent(1, "rising_tide", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(/bottom 2 rows, 2 turns/.test(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)')), 'the flood intent says where and for how long');
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:flood') > f0, 'the flood was presented');
  qa.check(qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.run.board.fx or {}) do n = n + 1 end return n') === 12, 'twelve cells are under water');
  qa.check(qa.lua1(VIEW_MAPS) === '', `the view shows exactly the committed water (${qa.lua1(VIEW_MAPS)})`);
  quietEnemy();
  // A real drag through the water: the line it makes on the flooded bottom row does not match.
  for (let move = 1; move <= 2; move++) {
    topUp();
    setBoard(qa, QUIET_ROWS);
    const t0 = turn();
    qa.drag([28, 22, 27]);
    qa.settle();
    qa.check(turn() === t0 + 1 && lastCombos() === 0, `move ${move} under water: the drag passed a turn with no match (${lastCombos()})`);
    qa.check(qa.lua1(VIEW_MAPS) === '', `after move ${move} the view matches the committed water`);
  }
  qa.check(pres('statusTick:flood') >= 2, 'the water ticked and receded on screen');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.fx == nil'), 'the water is gone after two moves');
  topUp();
  setBoard(qa, QUIET_ROWS);
  qa.drag([28, 22, 27]);
  qa.settle();
  qa.check(lastCombos() >= 1, `dry again: the same drag matches (${lastCombos()})`);

  // Volatile Bombs: three bombs with a 3-turn fuse, then three weak moves until they go off.
  topUp();
  const b0 = pres('enemyAction:bombs'), x0 = pres('explode');
  qa.lua1('PP_PROBE.forceIntent(1, "bomb_toss", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:bombs') > b0, 'the bombs were presented');
  qa.check(qa.lua1('local n = 0 for _, t in pairs(PuzzlesPeonsDB.run.board.cells) do if t == "bomb" then n = n + 1 end end return n') === 3, 'three bombs on the board');
  qa.check(qa.lua1(VIEW_MAPS) === '', `every bomb shows its fuse (${qa.lua1(VIEW_MAPS)})`);
  quietEnemy();
  for (let n = 0; n < 3 && qa.runExists(); n++) {
    topUp();
    // Weak moves that leave the bombs alone (the plan prefers few combos; a matched bomb would be defused).
    qa.drag(qa.plan({ weak: true }));
    qa.settle();
    qa.check(qa.lua1(VIEW_MAPS) === '', `after move ${n + 1} every fuse on screen matches the core`);
  }
  qa.check(pres('statusTick:fuse') > 0, 'the fuses burned down on screen');
  qa.check(pres('explode') > x0, 'the explosion was presented');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.board.meta == nil'), 'no bomb left after the blast');

  // A bomb match through the real UI: three bombs, a swap lines them up, they are defused.
  topUp();
  qa.lua1(`local r = PuzzlesPeonsDB.run; local b = PP_NS.Board.fromRows({ "INLDIN", "LDINLD", "XXIXLD", "DINLDI", "LDINLD" })
    b.meta = { [13] = { fuse = 2, dmg = 50 }, [14] = { fuse = 2, dmg = 50 }, [16] = { fuse = 1, dmg = 50 } }
    r.board = b; PP_NS.Screens.battle._sync(false) return 1`);
  const bc0 = pres('board:bombCombo');
  qa.drag([16, 15]);
  qa.settle();
  qa.check(pres('board:bombCombo') > bc0, 'the bomb match was presented');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.meta == nil'), 'the matched bombs were defused');

  // A bomb above a match falls with its fuse (column 1: the match on row 3 drops it one row).
  topUp();
  qa.lua1(`local r = PuzzlesPeonsDB.run; local b = PP_NS.Board.fromRows({ "XNLDIN", "LDINLD", "FFHFNL", "DINLDI", "LDINLD" })
    b.meta = { [1] = { fuse = 3, dmg = 10 } }
    r.board = b; PP_NS.Screens.battle._sync(false) return 1`);
  qa.drag([16, 15]);
  qa.settle();
  qa.check(qa.lua1('local n = 0 for i, m in pairs(PuzzlesPeonsDB.run.board.meta or {}) do n = n + 1 end return n') === 1 && qa.lua1('return PuzzlesPeonsDB.run.board.cells[1] ~= "bomb"'),
    'the bomb fell and kept its fuse');
  qa.check(qa.lua1(VIEW_MAPS) === '', `the fallen fuse shows where the core has it (${qa.lua1(VIEW_MAPS)})`);
  // A bomb held through a combat hide: the drag is cancelled and the board, fuse included, is restored.
  const bombAt = qa.lua1('for i = 1, 30 do if PuzzlesPeonsDB.run.board.cells[i] == "bomb" then return i end end');
  const t1 = turn();
  qa.drag([bombAt, bombAt % 6 === 0 ? bombAt - 1 : bombAt + 1], { stopAfter: 1 });
  qa.w.setCombat(true); qa.advance(100);
  qa.w.setCombat(false); qa.advance(100);
  qa.w.mouseUp(0, 0); qa.advance(50);
  qa.open();
  qa.settle();
  qa.check(turn() === t1 && qa.lua1(VIEW_MAPS) === '', `a bomb held through a combat hide goes back with its fuse (${qa.lua1(VIEW_MAPS)})`);

  // Water and bombs set up on the board, then /reload: the battle rebuilds both from the saved run.
  qa.lua1(`local r = PuzzlesPeonsDB.run
    PP_NS.Board.flood(r.board, PP_NS.Board.bottomRows(r.board, 1), 3)
    PP_NS.Board.placeBombs(r.board, PP_NS.RNG.new(5), 2, 3, 40, "bomb_toss", "kobold_vermin")
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.check(qa.lua1(VIEW_MAPS) === '', 'set-up water and bombs show on the board');
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(qa.screen() === 'battle', 'back in the battle after /reload');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.fx ~= nil and PuzzlesPeonsDB.run.board.meta ~= nil'), 'the saved run kept its water and bombs');
  qa.check(qa.lua1(VIEW_MAPS) === '', `after /reload the view shows the saved water and fuses (${qa.lua1(VIEW_MAPS)})`);
  // The counters: two test-only actives on the leader's card, clicked through the UI. (Added after the
  // reload: a saved run whose team names an unknown active is abandoned, as it should be.)
  qa.lua1(`local ns = PP_NS
    ns.Actives.qa_drain = { key = "qa_drain", name = "Ebb", cd = 1, icon = "Interface\\\\Icons\\\\Spell_Shaman_TidalWaves", effects = { { kind = "drain" } } }
    ns.Actives.qa_defuse = { key = "qa_defuse", name = "Tinker", cd = 1, icon = "Interface\\\\Icons\\\\INV_Misc_Bomb_01", effects = { { kind = "defuse", to = "fire" } } }
    local r = PuzzlesPeonsDB.run
    r.team[1].active, r.team[1].cd = "qa_drain", 0
    PP_NS.Screens.battle._sync(false) return 1`);
  const d0 = pres('active:drain');
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'the leader card (drain)');
  qa.settle();
  qa.check(pres('active:drain') > d0, 'the drain was presented');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.fx == nil') && qa.lua1(VIEW_MAPS) === '', 'the water is drained on the board and on screen');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.team[1].active, r.team[1].cd = "qa_defuse", 0; PP_NS.Screens.battle._sync(false) return 1');
  const df0 = pres('active:defuse');
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'the leader card (defuse)');
  qa.settle();
  qa.check(pres('active:defuse') > df0, 'the defuse was presented');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.meta == nil') && qa.lua1(VIEW_MAPS) === '', 'no bombs left, and no stale fuse label');
  // Three enemies (the narrowest intent column) with long board-mechanic intents and four-digit numbers,
  // so textfit measures them (state set-up only).
  qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run; local base = run.enemies[1]
    for k = 1, 3 do local c = ns.Util.deepCopy(base); c.dead = false; c.status = {}; c.atk = 2400; run.enemies[k] = c end
    PP_PROBE.forceIntent(1, "bomb_volley", 2); PP_PROBE.forceIntent(2, "rising_tide", 2); PP_PROBE.forceIntent(3, "flash_flood", 2)
    ns.Screens.battle._sync(false) return 1`);
  qa.advance(300);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.enemies[1].intent.amount') >= 1000, 'a four-digit bomb intent is on screen');
  qa.checkIdle('after the board mechanics');
  qa.harvest('board mechanics');
  ctx.info.push('flood, recede, bombs, explode, bomb match, drain, defuse, /reload');
});

// Cave-in (Deadmines Heroic, forced intent): the Overseer's flood of the top row and left column through the real UI.
// The run starts through the UI as a Deadmines run and is flagged Heroic (state set-up, the fields the spawn sets; the
// Heroic-only spawn itself is in tests/cavein_test.lua). The cave-in is forced; every move is a real drag.
const CAVE_ROWS = ['FFLFLF', 'DFFLFD', 'LDINLD', 'NLDINL', 'DINLDI'];
scenario('cavein', 'CAVE-IN (Deadmines Heroic, forced intent): the top row and left column are buried for 2 turns: the water shows exactly there, a drag through the buried row makes no match, a dry line still does, and the rubble recedes', (ctx) => {
  const qa = ctx.make({ seed: 1301 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15);
  qa.startDungeon('deadmines');
  qa.settle();
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.heroic = true; r.modifier = PP_NS.Util.deepCopy(PP_NS.Dungeons.deadmines.heroic.modifier)
    for _, e in ipairs(r.enemies) do e.hp, e.maxHp = 50000, 60000 end PP_NS.Screens.battle._sync(false) return 1`);
  const topUp = () => qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; PP_NS.Screens.battle._sync(false); return 1');
  const pres = (k) => qa.coverage().pres[k] || 0;
  const turn = () => qa.lua1('return PuzzlesPeonsDB.run.turn');
  const lastCombos = () => qa.lua1('return PP_PROBE.lastCombos') || 0;
  const buriedCells = () => qa.lua1("local t = {} for i in pairs(PuzzlesPeonsDB.run.board.fx or {}) do t[#t + 1] = i end table.sort(t) return table.concat(t, ',')");
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(db, path)
      local ev, why = orig(db, path)
      PP_PROBE.lastCombos = nil
      for _, e in ipairs(ev or {}) do if e.type == "comboTotal" then PP_PROBE.lastCombos = e.combos end end
      return ev, why
    end return 1`);
  const quietEnemy = () => qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do
      if not e.dead then e.pattern = { "sniff" }; e.step = 1; e.override = nil; e.cd = 9
        e.intent = PP_NS.Combat.makeIntent(PuzzlesPeonsDB.run, e, PP_NS.RNG.new(1)) end end
    PP_NS.Screens.battle._sync(false) return 1`);
  // The cave-in on the first enemy, next turn; the others stay quiet.
  quietEnemy();
  topUp();
  setBoard(qa, CAVE_ROWS);
  const f0 = pres('enemyAction:flood');
  qa.lua1('PP_PROBE.forceIntent(1, "cave_in", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Cave-in: buries the top row and left column, 2 turns',
    'the cave-in intent says what it buries and for how long');
  // Move A: a quiet swap low down (no match); the cave-in lands in the enemy phase after it.
  const t0 = turn();
  exactDrag(qa, [16, 17], 'move A (the cave-in lands)');
  qa.settle();
  qa.check(pres('enemyAction:flood') > f0, 'the cave-in was presented');
  qa.check(buriedCells() === '1,2,3,4,5,6,7,13,19,25', `exactly the top row and left column are under water (${buriedCells()})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.fx[1].turns') === 2, 'the buried cells hold 2 turns');
  qa.check(qa.lua1(VIEW_MAPS) === '', `the view shows exactly the committed rubble (${qa.lua1(VIEW_MAPS)})`);
  quietEnemy();
  // Move B: a real drag along the buried top row. F F F would match on dry ground; here it does not.
  topUp();
  const tB = turn();
  qa.drag([3, 4]);
  qa.settle();
  qa.check(turn() === tB + 1 && lastCombos() === 0, `a drag through the buried row passed a turn with no match (${lastCombos()})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.fx[1].turns') === 1, 'the rubble lost one turn');
  qa.check(qa.lua1(VIEW_MAPS) === '', 'after that move the view matches the committed rubble');
  // Move C: a dry line on row 2 (cells 8-10) still matches, and the rubble recedes on the same move.
  topUp();
  const tC = turn();
  qa.drag([10, 11]);
  qa.settle();
  qa.check(turn() === tC + 1 && lastCombos() >= 1, `a dry line on the 5x4 still matches (${lastCombos()})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.fx == nil') && qa.lua1(VIEW_MAPS) === '', 'the rubble has receded and the view agrees');
  qa.check(t0 + 3 === turn(), 'three moves in all, one for each step above');
  // Three enemies with the longest cave-in wording beside two floods, so textfit measures the intent column.
  topUp();
  qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run; local base = run.enemies[1]
    for k = 1, 3 do local c = ns.Util.deepCopy(base); c.dead = false; c.status = {}; c.atk = 2400; run.enemies[k] = c end
    PP_PROBE.forceIntent(1, "cave_in", 2); PP_PROBE.forceIntent(2, "rising_tide", 2); PP_PROBE.forceIntent(3, "flash_flood", 2)
    ns.Screens.battle._sync(false) return 1`);
  qa.advance(300);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.enemies[1].intent.area') === 'cavein', 'the cave-in intent is on screen with the others');
  qa.checkIdle('after the cave-in');
  qa.harvest('cavein');
  ctx.info.push('cave-in lands, buried row (no match), dry line, recede, three-enemy intents');
});

scenario('selfcheck-timeout', 'the self-check when no model ever fires OnModelLoaded (the timeout path, in memory)', (ctx) => {
  const qa = ctx.make({ mutate: [['UI/SelfCheck.lua', 'if m.HasScript and m:HasScript("OnModelLoaded") then', 'if false then']] });
  qa.open(); qa.esc();
  qa.w.runSlash('/pp check');
  const displays = qa.lua1(`local n = 0 for _, c in pairs(PP_NS.AssetIds.creatures) do if type(c) == 'table' and c.display then n = n + 1 end end return n`);
  // #70: the bound grows with the content. Every model (and the control) waits out its 3 s, four at a time
  // (UI/SelfCheck.lua MODEL_POOL, MODEL_TIMEOUT), and the other steps get a minute.
  const limit = 60000 + Math.ceil((displays + 1) / 4) * 3000;
  let t = 0;
  for (; t < limit && !qa.lua1('return PuzzlesPeonsDB.selfCheck.done'); t += 500) qa.advance(500);
  qa.check(t < limit, `the check finishes with every model timing out (${t} ms, bound ${limit})`);
  const rows = qa.lua1('return #PuzzlesPeonsDB.selfCheck.results.models.items');
  qa.check(rows === displays + 1, `one model row per display plus the control (${rows} = ${displays} + 1)`);
  const slow = qa.lua1(`local n = 0 for _, it in ipairs(PuzzlesPeonsDB.selfCheck.results.models.items) do
    if not it.control and it.loaded == false and (it.seconds or 0) >= 2.9 then n = n + 1 end end return n`);
  qa.check(slow === displays, `every display waited for the timeout and is marked not loaded (${slow})`);
  ctx.info.push(`all-timeout check took ${t} ms emulated`);
  qa.checkIdle('after the timed-out check', 500);
});

// ---------------------------------------------------------------------------------------------------------------
// Revision 2 shell UI: contracts, medals, camp XP, the helper hint, catch-up training. Real core, real UI.
const HOME = 'PP_PROBE.screens.home', TEAMS = 'PP_PROBE.screens.team', RES = 'PP_PROBE.screens.results';
const contractOf = (qa) => qa.lua1('local c = PuzzlesPeonsDB.profile.contract; return c and (c.key .. ":" .. c.progress .. "/" .. c.need) or "none"');
const goHome = (qa) => { qa.clickText('Dungeons'); qa.advance(200); };
const pickerShown = (qa) => qa.lua1(`local p = ${HOME}.picker; return p ~= nil and p:IsShown()`) === true;
// Scrolls the picker until the creature's card is on screen; returns its cell index.
function pickerCell(qa, key) {
  const find = () => qa.lua1(`for i, o in ipairs(${HOME}.picker.list.items) do if o.key == "${key}" then return i end end return nil`);
  let idx = find();
  // #103: "New only" hides owned creatures; one click on it shows them all.
  if (!idx && qa.lua1(`local p = ${HOME}.picker; return p.newOnly:IsVisible() and p.filtered == true`) === true) {
    qa.clickRegion(`${HOME}.picker.newOnly`, 'New only (off)');
    idx = find();
  }
  if (!qa.check(!!idx, `the picker lists ${key}`)) return null;
  qa.lua1(`${HOME}.picker.list:ScrollTo(${idx} - 2); return 1`);
  return qa.lua1(`for i, c in ipairs(${HOME}.picker.list.cells) do if c:IsVisible() and c.option and c.option.key == "${key}" then return i end end return nil`);
}
// Waits for the results reveal to finish by itself, then checks the Revision 2 lines against db.lastResult.
function checkResults(qa, where) {
  qa.check(qa.screen() === 'results', `${where}: results screen (got ${qa.screen()})`);
  let t = 0;
  for (; t < 30000 && qa.lua1(`return ${RES}.timeline:IsPlaying()`); t += 100) qa.advance(100);
  qa.check(t < 30000, `${where}: the reveal finishes on its own (${t} ms)`);
  const want = qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local c = r.contract
    return table.concat({ c and (c.progress .. "/" .. c.need .. (c.completed and "!" or "")) or "none",
      (r.camp and r.camp.xp > 0 and r.camp.count > 0) and (r.camp.xp .. "x" .. r.camp.count) or "none", #(r.medals or {}) }, ";")`);
  const [contract, camp, medals] = want.split(';');
  const room = qa.lua1(`return ${RES}.layout.room`);
  qa.check(room >= 0, `${where}: every section fits above the buttons (room ${room} px, compact ${qa.lua1(`return ${RES}.layout.compact`)})`);
  // Contract line.
  const shown = qa.lua1(`return ${RES}.contract:IsVisible()`) === true;
  qa.check(shown === (contract !== 'none'), `${where}: contract line shown = ${contract !== 'none'} (rewards.contract ${contract})`);
  if (contract !== 'none') {
    const [p, n] = contract.replace('!', '').split('/');
    const bar = qa.lua1(`return ${RES}.contract.bar.text:GetText()`);
    qa.check(bar === `${p} / ${n} victories`, `${where}: the contract bar ends on "${p} / ${n} victories" (got "${bar}")`);
    qa.check(Math.abs(qa.lua1(`return ${RES}.contract.bar.shown`) - Number(p) / Number(n)) < 0.01, `${where}: the contract bar is filled to ${p}/${n}`);
    const done = contract.endsWith('!');
    qa.check((qa.containing('Contract complete!').length > 0) === done, `${where}: "Contract complete!" shown = ${done}`);
    if (done) {
      qa.check(qa.lua1(`local r = ${RES}.recruits[1]; return r:IsVisible() and r.card.info ~= nil and r.card.info.key == PuzzlesPeonsDB.lastResult.contract.key`) === true,
        `${where}: the contract's creature is the first recruit tile`);
      qa.check(/^(Contract|Skill Lv \d+|\+[\d,]+ gold)$/.test(qa.lua1(`return ${RES}.recruits[1].tag:GetText()`) || ''), `${where}: its tile is tagged with the contract result`);
      qa.check(/contract is complete/.test(qa.tipOf(`${RES}.recruits[1].card`)), `${where}: its tooltip says the contract is complete`);
    }
    qa.check(/This run added \d+ progress/.test(qa.tipOf(`${RES}.contract`)), `${where}: the contract line has a tooltip (${qa.tip()})`);
  }
  // Camp line.
  const campShown = qa.lua1(`return ${RES}.camp:IsVisible()`) === true;
  qa.check(campShown === (camp !== 'none'), `${where}: camp line shown = ${camp !== 'none'} (rewards.camp ${camp})`);
  if (camp !== 'none') {
    const [xp, n] = camp.split('x');
    const text = (qa.lua1(`return ${RES}.camp.text:GetText()`) || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '');
    qa.check(text === `Camp: +${xp} XP to ${n} creature${n === '1' ? '' : 's'}`, `${where}: camp line reads "Camp: +${xp} XP to ${n} creatures" (got "${text}")`);
    qa.check(/^Camp XP/.test(qa.tipOf(`${RES}.camp`)), `${where}: the camp line has a tooltip`);
  }
  // Medal chips.
  const chips = qa.lua1(`local n = 0 for _, c in ipairs(${RES}.medals) do if c:IsVisible() then n = n + 1 end end return n`);
  qa.check(chips === Number(medals), `${where}: ${medals} new medal chip(s) (got ${chips})`);
  for (let i = 1; i <= chips; i++) {
    const tip = qa.tipOf(`${RES}.medals[${i}]`);
    qa.check(/medal/.test(tip) && /contract progress/.test(tip) && /Earned in this run/.test(tip), `${where}: medal chip ${i} tooltip (${tip})`);
  }
  qa.unhover();
  qa.harvest(where);
  return { contract, camp, medals: Number(medals) };
}

scenario('contracts', 'Revision 2 UI on the real core: contract panel locked -> picker -> progress -> complete, medals, camp XP, helper hint, catch-up training', (ctx) => {
  const qa = ctx.make({ seed: 303 });
  qa.chooseStarter('kobold');

  // --- A new save: contracts locked, medals unearned.
  // #81: no locked contract line on a new player's Home; the panel arrives with Westfall.
  qa.check(qa.exact('Recruitment contracts: clear Westfall to unlock').length === 0 && qa.lua1(`return ${HOME}.contract:IsShown()`) === false, 'a new Home has no locked contract line');
  qa.check(qa.exact('Choose a contract').length === 0, 'no Choose button while contracts are locked');
  // Three medals, plus the Heroic medal on a core with Revision 4.
  const medalTotal = qa.lua1('return #PP_NS.Game.dungeonMedals(PuzzlesPeonsDB, "elwynn")');
  qa.check(qa.lua1(`local n = 0 for _, m in ipairs(${HOME}.list.cells[${qa.homeCell('elwynn')}].medals) do if m:IsVisible() then n = n + 1 end end return n`) === medalTotal && medalTotal >= 3, `a medal icon for each of the ${medalTotal} medals on the Elwynn card`);
  const names = ['Cleared', 'Swift', 'Restricted'];
  for (let i = 1; i <= 3; i++) {
    const tip = qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}].medals[${i}]`);
    const gold = qa.lua1(`return PP_NS.Dungeons.elwynn.medals.${names[i - 1].toLowerCase()}.gold`);
    qa.check(tip.startsWith(`${names[i - 1]} medal`) && tip.includes(`+${gold} gold, +1 contract progress`) && /Not earned yet/.test(tip),
      `medal ${i} tooltip: name, goal, +${gold} gold, +1 contract progress, not earned (${tip})`);
    qa.check(qa.lua1(`return ${HOME}.list.cells[${qa.homeCell('elwynn')}].medals[${i}].icon:IsDesaturated()`) === true, `unearned medal ${i} is grey`);
  }
  qa.check(qa.exact(qa.lua1('return PP_NS.UI.Data.HELPER_HINT')).length === 0, 'no helper hint with four creatures');
  qa.unhover();
  qa.checkIdle('home, contracts locked', 500);

  // --- Westfall cleared (state set-up), a levelled five-creature team: contracts unlock, the helper hint is due.
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15,
    'p.dungeons.westfall.clears = 1; p.gold = 500');
  goHome(qa);
  qa.check(qa.exact('Choose a contract').length === 1, 'Westfall cleared: the Choose a contract button shows');
  const HINT = qa.lua1('return PP_NS.UI.Data.HELPER_HINT');
  qa.check(HINT === 'Slot 6 holds a helper you borrow for each run. Its leader skill also applies.', 'helper hint wording');
  qa.check(qa.exact(HINT).length === 1, 'five creatures: the helper hint shows on Home');
  qa.check(qa.containing('Affects:').length >= 1, 'the leader skill line names who it affects');

  // --- The picker.
  qa.mustClickText('Choose a contract');
  qa.advance(100);
  qa.check(pickerShown(qa), 'the picker opens');
  // #103: "New only" is on while new creatures remain: the list holds the unowned ones, and one click shows them all.
  const newOnly = qa.lua1(`return #${HOME}.picker.list.items`);
  const newCount = qa.lua1('local n = 0 for _, o in ipairs(PP_NS.Game.contractOptions(PuzzlesPeonsDB)) do if not o.owned then n = n + 1 end end return n');
  qa.check(qa.lua1(`return ${HOME}.picker.newOnly:IsVisible() and ${HOME}.picker.newOnly.mark:IsShown()`) === true && newOnly === newCount
    && qa.lua1(`for _, o in ipairs(${HOME}.picker.list.items) do if o.owned then return false end end return true`) === true,
    `"New only" starts on and lists the ${newCount} new creatures (${newOnly})`);
  qa.check(/^\d+ new of \d+\. Scroll with the mouse wheel\.$/.test(qa.lua1(`return ${HOME}.picker.note:GetText()`)), `the count line says how many are new (${qa.lua1(`return ${HOME}.picker.note:GetText()`)})`);
  qa.clickRegion(`${HOME}.picker.newOnly`, 'New only');
  const options = qa.lua1(`return #${HOME}.picker.list.items`);
  qa.check(options === qa.lua1('return #PP_NS.Game.contractOptions(PuzzlesPeonsDB)') && options > 9, `one click on New only lists every contract option (${options})`);
  qa.check(qa.lua1(`for _, o in ipairs(${HOME}.picker.list.items) do if PP_NS.Creatures[o.key].evolvedFrom then return false end end return true`) === true, 'no evolved form is offered');
  // Each visible card: tooltip with the creature's active and leader text and what the contract gives.
  const visible = qa.lua1(`local n = 0 for _, c in ipairs(${HOME}.picker.list.cells) do if c:IsVisible() then n = n + 1 end end return n`);
  for (let i = 1; i <= visible; i++) {
    const tip = qa.tipOf(`${HOME}.picker.list.cells[${i}]`);
    qa.check(/Active: /.test(tip) && /Leader skill: /.test(tip) && /Contract: \d+ victories/.test(tip), `picker card ${i} tooltip has active, leader and contract lines`);
  }
  // Owned and new cards say so.
  const ownedText = qa.lua1(`for _, c in ipairs(${HOME}.picker.list.cells) do if c:IsVisible() and c.option.owned then return c.status:GetText() end end return ""`);
  qa.check(/^Owned/.test(ownedText), `an owned creature's card starts with "Owned" (${ownedText})`);
  qa.check(qa.exact('New!').length > 0, 'unowned creatures are marked New!');
  // Mouse wheel.
  qa.wheel(`${HOME}.picker.list`, -1, 4);
  qa.check(qa.lua1(`return ${HOME}.picker.list.offset`) === 4, 'the mouse wheel scrolls the picker down');
  qa.wheel(`${HOME}.picker.list`, 1, 50);
  qa.check(qa.lua1(`return ${HOME}.picker.list.offset`) === 0, 'and back up to the top');
  qa.wheel(`${HOME}.picker.list`, -1, 100);
  qa.check(qa.lua1(`local l = ${HOME}.picker.list; return l.cells[#l.cells].option == l.items[#l.items]`) === true, 'scrolling ends on the last creature');
  // Cancel changes nothing.
  qa.mustClickText('Cancel');
  qa.check(!pickerShown(qa) && contractOf(qa) === 'none', 'Cancel closes the picker without a contract');
  // Pick the Timber Wolf (3 victories).
  qa.mustClickText('Choose a contract');
  let cell = pickerCell(qa, 'timber_wolf');
  qa.clickRegion(`${HOME}.picker.list.cells[${cell}]`, 'Timber Wolf card');
  qa.check(contractOf(qa) === 'timber_wolf:0/3', `clicking a card sets the contract (${contractOf(qa)})`);
  qa.check(!pickerShown(qa), 'the picker closes after the pick');
  qa.check(qa.lua1(`return ${HOME}.contract.bar.text:GetText()`) === '0 / 3 victories' && qa.exact('Change').length === 1, 'Home shows the target, "0 / 3 victories" and Change');
  qa.check(/Contract set: Timber Wolf/.test(qa.lua1(`return ${HOME}.message.text:GetText()`) || ''), 'the message line confirms the pick');
  qa.check(/Your contract target: 3 more victories/.test(qa.tipOf(`${HOME}.contract.card`)), 'the target tile has the creature tooltip plus the contract line');
  // Change with no progress: no confirm.
  qa.mustClickText('Change');
  qa.check(qa.lua1(`for _, c in ipairs(${HOME}.picker.list.cells) do if c:IsVisible() and c.option.current then return true end end return false`) === true, 'the picker opens on the current target');
  cell = pickerCell(qa, 'kobold_miner');
  qa.clickRegion(`${HOME}.picker.list.cells[${cell}]`, 'Kobold Miner card');
  qa.check(contractOf(qa) === 'kobold_miner:0/3' && qa.exact('Change contract?').length === 0, 'with no progress the target changes at once');
  // Change with progress (state set-up): the confirm, Keep it, then Change.
  qa.lua1('PuzzlesPeonsDB.profile.contract.progress = 2; return 1');
  goHome(qa);
  qa.check(qa.lua1(`return ${HOME}.contract.bar.text:GetText()`) === '2 / 3 victories', 'Home shows "2 / 3 victories"');
  qa.mustClickText('Change');
  cell = pickerCell(qa, 'hogger');
  qa.clickRegion(`${HOME}.picker.list.cells[${cell}]`, 'Hogger card');
  qa.check(qa.exact('Change contract?').length === 1 && qa.containing('(2 / 3 victories) will be lost').length === 1, 'switching with progress asks first and says what is lost');
  qa.check(contractOf(qa) === 'kobold_miner:2/3', 'nothing changes while the confirm is up');
  qa.mustClickText('Keep it');
  qa.check(contractOf(qa) === 'kobold_miner:2/3' && pickerShown(qa), 'Keep it leaves the contract alone and the picker open');
  cell = pickerCell(qa, 'hogger');
  qa.clickRegion(`${HOME}.picker.list.cells[${cell}]`, 'Hogger card again');
  qa.clickTopText('Change');
  qa.check(contractOf(qa) === 'hogger:0/5', `Change switches to Hogger at 0 of 5 (${contractOf(qa)})`);
  qa.check(!pickerShown(qa), 'and closes the picker');
  // 1.0 (#123): Esc with the picker open closes the picker and the window stays; a second Esc closes the window.
  qa.mustClickText('Change');
  qa.esc();
  qa.check(qa.shown() === true && !pickerShown(qa), 'Esc closes the picker first; the window stays');
  qa.esc();
  qa.check(qa.shown() === false, 'a second Esc closes the window');
  qa.open();
  qa.check(qa.screen() === 'home' && !pickerShown(qa), 'reopening shows Home without the picker');
  qa.harvest('contract picker');

  // --- Helper hint: on Team too; Got it there hides it everywhere and survives /reload.
  qa.mustClickText('Team');
  qa.advance(200);
  qa.check(qa.exact(HINT).length === 1, 'the helper hint shows on the Team screen');
  qa.check(qa.containing('Affects:').length >= 1, 'Team: the leader skill line names who it affects');
  // The Geomancer leads (Kobold Fire ATK): the names are exactly the members ns.Skills says its effects match,
  // which leaves out the murloc helper.
  const affects = qa.lua1('local D = PP_NS.UI.Data; local p = D.teamPreview(); return (D.affects(p.leader, p.members))');
  const expected = qa.lua1(`local ns = PP_NS; local p = ns.Game.teamPreview(PuzzlesPeonsDB); local out = {}
    for _, m in ipairs(p.members) do
      local on = false
      for _, e in ipairs(ns.Leaders[p.leader].effects) do
        local f = ns.Skills.CONDITIONAL[e.kind] and { family = e.family, families = e.families, attr = e.forAttr } or (e.kind == "stat" and e or nil)
        if f and ns.Skills.matches(f, m) then on = true end
      end
      if on then out[#out + 1] = (ns.Creatures[m.key].name:gsub("^Kobold ", "")) end
    end
    return table.concat(out, ", ")`);
  qa.check(affects === expected && affects.includes('Geomancer') && !affects.includes('Forager'), `the leader skill line names the members it matches (${affects}; expected ${expected})`);
  qa.check(qa.containing(`Affects: ${affects}.`).length === 1, 'and the Team screen shows them');
  qa.mustClickText('Got it');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.helperHint') === true && qa.exact(HINT).length === 0, 'Got it dismisses the hint and sets profile.tutorial.helperHint');
  // On the Team screen the hint stands in for the helper line until Got it (#62: slot 6 is filled from the helper list).
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.helperHint = nil; return 1');
  qa.clickText('Team'); qa.advance(200);
  qa.check(qa.exact(HINT).length === 1 && qa.containing('Helper · ').length === 0 && qa.containing('No helper yet').length === 0, 'hint up again: it stands in for the helper line');
  qa.clickRegion(`${TEAMS}.helperHint.dismiss`, 'Got it');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.helperHint') === true && qa.exact(HINT).length === 0, 'Got it on the Team screen dismisses it');
  // #53: the first badge opened with the Elwynn clear, so its one-time hint takes the line next; Got it clears it.
  for (let k = 0; k < 4 && qa.lua1(`return ${TEAMS}.helperHint:IsShown()`); k++) qa.clickRegion(`${TEAMS}.helperHint.dismiss`, 'the next hint');
  qa.check(qa.containing('No helper yet').length === 1, 'the helper line is back in its place (no helper borrowed)');

  // --- Catch-up training: a level 1 creature next to level 15s trains at the catch-up price; the button's
  // price is what the click takes.
  const low = qa.lua1('return PP_PROBE.give("timber_wolf", 1)');
  qa.clickText('Team'); qa.advance(200);
  qa.lua1(`${TEAMS}:Select(${low}); return 1`);
  const price = qa.lua1(`return (PP_NS.Game.trainCost(PuzzlesPeonsDB, ${low}))`);
  // #83: priced from the XP curve (a quarter of 0.75 gold per XP at level 1: 5 gold; it was 15).
  qa.check(price === qa.lua1('return (PP_NS.Progression.trainCost(1, 15))') && qa.lua1(`return select(2, PP_NS.Game.trainCost(PuzzlesPeonsDB, ${low}))`) === true, `the core charges the catch-up price for it (${price})`);
  qa.check(qa.lua1(`return ${TEAMS}.detail.train.label:GetText()`) === `Train ${price}`, 'the Train button shows the catch-up price');
  qa.check(qa.containing('(catch-up price)').length === 1, 'the Train line says "catch-up price"');
  qa.check(/Catch-up price/.test(qa.tipOf(`${TEAMS}.detail.train`)), 'and so does the tooltip');
  const gold0 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
  qa.clickRegion(`${TEAMS}.detail.train`, 'Train');
  qa.check(gold0 - qa.lua1('return PuzzlesPeonsDB.profile.gold') === price, `Train took exactly the price shown (${price})`);
  // A level 15 creature pays the normal price, with no catch-up note.
  // (The team's creatures, by slot: the starter's own level 1 copies are still in the collection.)
  qa.lua1(`${TEAMS}:Select(PuzzlesPeonsDB.profile.teams[1][2]); return 1`);
  qa.check(qa.containing('Train: ').length === 1 && qa.containing('(catch-up price)').length === 0, 'no catch-up note at the top level');
  // Evolution asks for level 12 now.
  qa.lua1(`${TEAMS}:Select(PuzzlesPeonsDB.profile.teams[1][1]); return 1`);
  qa.check(qa.containing('Evolve needs: level 12').length === 1, 'the Evolve line says level 12');
  qa.check(/Level 12 \(now 15\)/.test(qa.tipOf(`${TEAMS}.detail.evolve`)), `the Evolve tooltip checks level 12 (${qa.tip()})`);
  qa.unhover();
  qa.reload(cov);
  qa.open();
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.helperHint') === true && qa.exact(HINT).length === 0, 'the helper hint stays dismissed after /reload');
  qa.check(contractOf(qa) === 'hogger:0/5', 'the contract survives /reload');

  // --- A real win: the contract advances, medals are earned, the camp gets XP.
  goHome(qa);
  qa.startDungeon('elwynn');
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `Elwynn won (${r1.result} in ${r1.moves} moves)`);
  const seen1 = checkResults(qa, 'results after a win');
  ctx.info.push(`win: contract ${seen1.contract}, camp ${seen1.camp}, ${seen1.medals} medal(s)`);
  qa.check(seen1.contract !== 'none' && seen1.medals >= 1 && seen1.camp !== 'none', 'the first win moved the contract, earned a medal and paid camp XP');
  qa.leaveResults('Continue');
  qa.check(qa.lua1(`return ${HOME}.contract.bar.text:GetText()`) === `${seen1.contract.split('/')[0]} / 5 victories`, 'Home shows the new contract progress');
  qa.check(qa.lua1(`return ${HOME}.list.cells[${qa.homeCell('elwynn')}].medals[1].medal.earned == true and not ${HOME}.list.cells[${qa.homeCell('elwynn')}].medals[1].icon:IsDesaturated()`) === true, 'the Cleared medal is bright on the Elwynn card');
  qa.check(/Earned\./.test(qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}].medals[1]`)), 'and its tooltip says Earned');
  qa.check(new RegExp(`Medals: \\d of ${medalTotal} earned`).test(qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}]`)), 'the card tooltip counts the medals');
  qa.unhover();

  // --- The run that completes the contract (progress set one short).
  qa.lua1('local c = PuzzlesPeonsDB.profile.contract; c.progress = c.need - 1; return 1');
  qa.startDungeon('elwynn');
  const r2 = qa.playRun({ stats: ctx.stats });
  qa.check(r2.result === 'victory', `Elwynn won again (${r2.result})`);
  const seen2 = checkResults(qa, 'results when the contract completes');
  qa.check(seen2.contract === '5/5!', `the contract completed (${seen2.contract})`);
  qa.check(qa.lua1('return PP_PROBE.uidOf("hogger") ~= nil and PuzzlesPeonsDB.profile.contract == nil') === true, 'Hogger joined and the contract is cleared');
  qa.leaveResults('Continue');
  qa.check(qa.exact('Choose a contract').length === 1, 'Home asks for the next contract');
  qa.checkIdle('home after a completed contract', 1000);

  // --- The fullest result there can be (fixture in the core's shape): it still fits the window.
  qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
    ns.Game.setContract(PuzzlesPeonsDB, "kobold_miner")
    local team = p.teams[p.activeTeam]
    local rec = ns.Profile.recruit(p, "kobold_miner", "r990")
    local a = ns.Profile.recruit(p, "defias_pillager", "r990"); a.key = "defias_pillager"
    local b = ns.Profile.recruit(p, "black_whelp", "r990"); b.key = "black_whelp"
    PuzzlesPeonsDB.lastResult = { result = "victory", runId = "r990", dungeon = "deadmines", floor = 6, floors = 6, turns = 12,
      hp = 900, maxHp = 2000, xp = 300, gold = 700, firstClear = true, items = { "vancleef_bandana" }, unlocked = "westfall",
      levelUps = { { uid = team[1], key = p.collection[team[1]].key, from = 14, level = 15 } },
      recruits = { a, b },
      recap = { bestCombo = 8, totalDamage = 50000, bestHit = 9000, lowestHp = 200, mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 20000 } },
      contract = { key = "kobold_miner", progress = 3, need = 3, gained = 3, completed = true, recruit = rec },
      camp = { xp = 90, count = 4, levelUps = { { uid = a.uid, key = "defias_pillager", from = 1, level = 3 }, { uid = b.uid, key = "black_whelp", from = 1, level = 2 } } },
      medals = { { id = "cleared", name = "Cleared", gold = 150, dungeon = "deadmines" }, { id = "swift", name = "Swift", gold = 250, dungeon = "deadmines" },
        { id = "restricted", name = "Restricted", gold = 250, dungeon = "deadmines" } } }
    p.contract = nil
    ns.UI.Show("results"); return 1`);
  qa.advance(200);
  const full = checkResults(qa, 'the fullest results screen');
  qa.check(full.medals === 3 && full.contract === '3/3!', 'fixture shown: three medals and a completed contract');
  qa.check(qa.lua1(`return ${RES}.layout.compact`) === true, 'the fullest result uses the one-line team rows');
  qa.check(qa.containing('Level up: ').length === 1, 'camp level-ups are listed');
  // Every stacked section ends above the buttons (measured, not computed).
  const overlap = qa.lua1(`local f = ${RES}; local top = f.continue:GetTop(); local worst = 1000
    for _, s in ipairs({ f.banner, f.recap, f.totals, f.membersBox, f.contract, f.recruitsBox, f.medalsBox, f.newsBox }) do
      if s:IsVisible() then worst = math.min(worst, s:GetBottom() - top) end
    end
    return worst`);
  qa.check(overlap >= 0, `no section reaches the buttons (closest ${Math.round(overlap)} px above them)`);
  qa.hoverSweep();
  qa.leaveResults('Continue');
  qa.harvest('contracts scenario');
});

scenario('norev2', 'a core WITHOUT Revision 2 (functions removed in memory): contract panel, medals, camp and contract lines hide, nothing errors', (ctx) => {
  const qa = ctx.make({ seed: 404 });
  qa.removeRev2();
  qa.chooseStarter('murloc');
  qa.check(qa.lua1(`return ${HOME}.contract:IsShown()`) === false, 'no contract panel without Game.contractsUnlocked');
  qa.check(qa.containing('Recruitment contract').length === 0, 'and no contract text');
  qa.check(qa.lua1(`local n = 0 for _, row in ipairs(${HOME}.list.cells) do for _, m in ipairs(row.medals) do if m:IsShown() then n = n + 1 end end end return n`) === 0, 'no medal icons without Game.dungeonMedals');
  qa.check(qa.exact('Start').length === 1, 'the dungeon list still works');
  qa.hoverSweep();
  // Team: plain training price and the evolve line from the core's own text.
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'timber_wolf'], 12, 'p.gold = 9000'); // #83: a level costs 5,670 at 12
  qa.mustClickText('Team');
  qa.advance(200);
  qa.lua1(`${TEAMS}:Select(PuzzlesPeonsDB.profile.teams[1][1]); return 1`);
  const label = qa.lua1(`return ${TEAMS}.detail.train.label:GetText()`);
  qa.check(label === `Train ${qa.lua1('return PP_NS.Util.fmtThousands((PP_NS.Progression.trainCost(12)))')}`, `Train shows the plain price (${label})`);
  qa.check(qa.containing('(catch-up price)').length === 0, 'no catch-up note');
  qa.check(qa.containing('Evolve needs: level 12').length === 1, 'the Evolve line is still the core\'s text');
  qa.check(/Level 12 \(now 12\)/.test(qa.tipOf(`${TEAMS}.detail.evolve`)), `the Evolve tooltip still checks level 12 (${qa.tip()})`);
  const g0 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
  qa.clickRegion(`${TEAMS}.detail.train`, 'Train');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.gold') < g0, 'Train still works');
  qa.hoverSweep();
  // A win: the results screen has none of the Revision 2 lines.
  qa.startDungeon('elwynn');
  const r = qa.playRun({ stats: ctx.stats });
  qa.check(r.result === 'victory', `Elwynn won (${r.result})`);
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r.contract == nil and r.camp == nil and r.medals == nil') === true, 'the result has no Revision 2 fields');
  qa.check(qa.lua1(`local f = ${RES}; return not f.contract:IsShown() and not f.camp:IsShown() and not f.medalsBox:IsShown()`) === true, 'no contract, camp or medal lines');
  qa.leaveResults('Continue', { watch: true });
  qa.check(qa.screen() === 'home', 'back on Home');
  qa.harvest('no Revision 2 core');
});

// ---------------------------------------------------------------------------------------------------------------
// Revision 3, battle screen: rule plates (combo shield live count, absorb), hint placement, the 3-move tutorial,
// supply buttons. Profiles and statuses are set up from Lua; every input is a real click or drag.
const BS = 'PP_NS.Screens.battle._state()';
// Rect of a region in UIParent units, or null when hidden.
const rectOf = (qa, expr) => {
  const s = qa.lua1(`local r = ${expr}; if not (r and r:IsVisible()) then return nil end
    local k = r:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return string.format("%f,%f,%f,%f", r:GetLeft() * k, r:GetRight() * k, r:GetBottom() * k, r:GetTop() * k)`);
  if (!s) return null;
  const [l, r, b, t] = s.split(',').map(Number);
  return { l, r, b, t };
};
const overlaps = (a, b) => a && b && a.l < b.r - 0.5 && b.l < a.r - 0.5 && a.b < b.t - 0.5 && b.b < a.t - 0.5;
// The hint panel must never cover an enemy's model, name or countdown.
function checkHintClear(qa, where) {
  const hint = rectOf(qa, `${BS}.hint`);
  if (!qa.check(!!hint, `${where}: a hint is showing`)) return;
  for (let i = 1; i <= 3; i++) {
    // The hint may sit over a model (it is only art) but never over a label, bar or plate.
    for (const part of ['name', 'badge', 'hp', 'intentText', 'shieldPlate', 'absorbPlate', 'phasePlate']) {
      const r = rectOf(qa, `${BS}.slots[${i}].${part}`);
      qa.check(!overlaps(hint, r), `${where}: the hint does not cover enemy ${i}'s ${part}`);
    }
  }
  // The whole board is visible while a move is planned: the hint never reaches it or the team strip.
  qa.check(!overlaps(hint, rectOf(qa, `${BS}.view.frame`)), `${where}: the hint does not cover the board`);
  for (let k = 1; k <= 5; k++) {
    qa.check(!overlaps(hint, rectOf(qa, `${BS}.cards[${k}]`)), `${where}: the hint does not cover team card ${k}`);
  }
}

scenario('rev3tutorial', 'first run: hints 1, 2 and 3 show before moves 1, 2 and 3, over the board edge, never over the enemies', (ctx) => {
  const qa = ctx.make({ seed: 303 });
  qa.chooseStarter('kobold');
  qa.startDungeon('elwynn');
  qa.settle();
  const hints = qa.lua1('return #PP_NS.Dungeons.elwynn.tutorial.hints');
  for (let step = 1; step <= hints; step++) {
    if (!qa.runExists()) break;
    qa.settle();
    const want = qa.lua1(`return PP_NS.Dungeons.elwynn.tutorial.hints[${step}]`);
    const tut = qa.lua1('local t = PuzzlesPeonsDB.run.tutorial; return t and t.step');
    qa.check(tut === step, `before move ${step}: run.tutorial.step is ${step} (got ${tut})`);
    qa.check(qa.lua1(`return ${BS}.hint.text:GetText()`) === want, `before move ${step}: hint ${step} is the text shown`);
    checkHintClear(qa, `tutorial hint ${step}`);
    if (step === 1) {
      const path = qa.lua1('local t = PuzzlesPeonsDB.run.tutorial; return table.concat(t.path or PP_NS.Dungeons.elwynn.tutorial.path, ",")').split(',').map(Number);
      qa.drag(path, { stopAfter: 1 });
      qa.check(qa.lua1(`return ${BS}.hint:IsShown()`) === false, 'the hint hides while an orb is held');
      qa.w.mouseUp(...qa.cellCenter(qa.boardRect(), path[1])); qa.advance(16);
    } else {
      qa.drag(qa.plan());
    }
    ctx.info.push(`move ${step} on floor ${qa.lua1('local r = PuzzlesPeonsDB.run or PuzzlesPeonsDB.lastResult; return r.floor')}`);
  }
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run == nil or PuzzlesPeonsDB.run.tutorial == nil') === true, 'the tutorial ends after the last hint');
  qa.harvest('rev3 tutorial');
});

scenario('rev3plates', 'combo shield plate counts combos live (drag, resolve = committed total), absorb plate, BLOCKED presented, hint clear of enemies', (ctx) => {
  const qa = ctx.make({ seed: 304 });
  qa.chooseStarter('murloc');
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner'], 6);
  qa.startDungeon('westfall');
  qa.settle();
  // Record the committed combo total of each move.
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(...) local ev, why = orig(...)
      for _, e in ipairs(ev or {}) do if e.type == "comboTotal" then PP_LAST_COMBOS = e.combos end end
      return ev, why end
    return 1`);
  let checked = 0, blocked = 0;
  for (let move = 0; move < 6 && qa.runExists(); move++) {
    qa.settle();
    // Live enemies are unkillable for the check: the first has a combo shield (need 4), the second absorbs
    // the leader's colour (and has no shield, so its hits are absorbed, not blocked).
    const n = qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run; local n = 0
      for i, e in ipairs(run.enemies) do if not e.dead then n = n + 1
        e.maxHp, e.hp = 999999, 999999; e.cd = 5
        if n == 1 then e.status = { comboShield = { combos = 4, turns = 3 } }
        elseif n == 2 then e.status = { absorb = { attr = run.team[1].attr, turns = 3 } }
        else e.status = {} end
      end end
      PuzzlesPeonsDB.profile.tutorial.target = false
      ns.Screens.battle._sync(false); return n`);
    qa.check(qa.lua1(`return ${BS}.slots[1].shieldPlate:IsShown() and ${BS}.slots[1].shieldPlate.line1:GetText()`) === 'Needs 4 combos', 'idle: the shield plate says "Needs 4 combos"');
    qa.check(qa.lua1(`return ${BS}.slots[1].shieldPlate.line2:GetText()`) === 'you have 0', 'idle: "you have 0"');
    qa.check(qa.lua1(`return #${BS}.slots[1].chips.chips == 0 or not ${BS}.slots[1].chips.chips[1]:IsShown()`) === true, 'no shield chip under the plate (the plate replaces it)');
    if (n >= 2) {
      const want = qa.lua1('local a = PuzzlesPeonsDB.run.team[1].attr; return "Absorbs " .. PP_NS.Orbs.info[a].name');
      qa.check(qa.lua1(`return ${BS}.slots[2].absorbPlate:IsShown() and ${BS}.slots[2].absorbPlate.line1:GetText()`) === want, `the absorb plate says "${want}"`);
      if (move === 0) checkHintClear(qa, 'the target hint');
      // Alternate the focus (real clicks): odd moves hit the absorber, even moves the shielded enemy.
      const want2 = move % 2 === 1 ? 2 : 1;
      if (qa.lua1('return PuzzlesPeonsDB.run.target') !== want2) qa.clickRegion(`${BS}.slots[${want2}]`, `enemy ${want2}`);
    }
    const cells = qa.plan();
    qa.drag(cells, { stopAfter: cells.length - 1 });
    if (!qa.lua1(`return ${BS}.slots[1].shieldPlate:IsShown()`)) { qa.w.mouseUp(...qa.cellCenter(qa.boardRect(), cells[cells.length - 1])); qa.settle(); continue; }
    const live = qa.lua1(`local S = ${BS}; local v = S.view; local list = PP_NS.Board.findCombos({ cols = 6, rows = 5, cells = v:GetCells() })
      return #list .. "|" .. tostring(S.comboLive) .. "|" .. S.slots[1].shieldPlate.line2:GetText()`).split('|');
    qa.check(live[0] === live[1] && live[2] === `you have ${live[0]}`, `mid-drag: the plate shows the board's combos (${live.join(' / ')})`);
    qa.w.mouseUp(...qa.cellCenter(qa.boardRect(), cells[cells.length - 1])); qa.advance(16);
    let last = null;
    for (let t = 0; t < 15000 && qa.battleBusy(); t += 16) {
      qa.advance(16);
      const v = qa.lua1(`local S = ${BS}; return S.busy and S.slots[1].shieldPlate:IsShown() and S.slots[1].shieldPlate.line2:GetText() or nil`);
      if (v) last = v;
    }
    const total = qa.lua1('return PP_LAST_COMBOS');
    if (last) { qa.check(last === `you have ${total}`, `after the resolve the plate shows the committed total (${last}, total ${total})`); checked++; }
    if (total < 4) blocked++;
    qa.check(qa.lua1(`return ${BS}.slots[1].shieldPlate.line2:GetText()`) === 'you have 0' || !qa.runExists(), 'idle again: back to "you have 0"');
  }
  ctx.info.push(`${checked} moves checked, ${blocked} blocked`);
  qa.check(checked >= 3, `the committed total was compared on 3+ moves (${checked})`);
  const pres = qa.coverage().pres;
  qa.check((pres['attack:nullified'] || 0) > 0, 'a nullified (BLOCKED) attack was presented in full');
  qa.check((pres['attack:absorbed'] || 0) > 0, 'an absorbed attack was presented in full');
  qa.harvest('rev3 plates');
});

scenario('rev3supplies', 'two supplies bought and loaded through the core: buttons beside the team HP bar, tooltip, click uses one (presented), used greys, busy clicks skip', (ctx) => {
  const qa = ctx.make({ seed: 305 });
  qa.chooseStarter('peon');
  if (!qa.lua1('return PP_NS.Game.useSupply ~= nil and PP_NS.Supplies ~= nil')) { qa.check(false, 'the core has Game.useSupply and ns.Supplies'); return; }
  setupTeam(qa, ['orc_peon', 'human_peasant', 'gnome_tinker', 'forsaken_gravedigger'], 4, 'p.gold = 1000');
  const setup = qa.lua1(`local db, G = PuzzlesPeonsDB, PP_NS.Game
    local a = G.buySupply(db, "minor_healing_potion", 1); local b = G.buySupply(db, "frost_oil", 1)
    local c = G.setLoadout(db, { "minor_healing_potion", "frost_oil" })
    PP_SUPPLY_CALLS = 0
    local orig = G.useSupply
    G.useSupply = function(...) PP_SUPPLY_CALLS = PP_SUPPLY_CALLS + 1; return orig(...) end
    return tostring(a) .. tostring(b) .. tostring(c)`);
  qa.check(setup === 'truetruetrue', `bought two supplies and set the loadout (${setup})`);
  qa.startDungeon('elwynn');
  qa.settle();
  qa.check(qa.lua1('return #PuzzlesPeonsDB.run.supplies') === 2, 'the run carries 2 supplies');
  qa.check(qa.lua1(`return ${BS}.supplyBtns[1]:IsVisible() and ${BS}.supplyBtns[2]:IsVisible()`) === true, 'two supply buttons are shown');
  const hp = rectOf(qa, `${BS}.hp`), b1 = rectOf(qa, `${BS}.supplyBtns[1]`), b2 = rectOf(qa, `${BS}.supplyBtns[2]`);
  qa.check(!overlaps(hp, b1) && !overlaps(hp, b2), 'the buttons sit beside the HP bar, not on it');
  for (let k = 1; k <= 5; k++) {
    const c = rectOf(qa, `${BS}.cards[${k}]`);
    qa.check(!overlaps(c, b1) && !overlaps(c, b2), `the buttons don't touch team card ${k}`);
  }
  const tip = qa.tipOf(`${BS}.supplyBtns[1]`);
  qa.check(/Minor Healing Potion/.test(tip) && /Heal 30% of max HP/.test(tip) && /doesn't use up your move/.test(tip), `the tooltip names it and its effect (${tip})`);
  qa.unhover();
  // Use the potion while hurt.
  qa.lua1(`local run = PuzzlesPeonsDB.run; run.hp = math.floor(run.maxHp * 0.4); PP_NS.Screens.battle._sync(false); return 1`);
  const hp0 = qa.lua1('return PuzzlesPeonsDB.run.hp');
  const turn0 = qa.lua1('return PuzzlesPeonsDB.run.turn');
  qa.clickRegion(`${BS}.supplyBtns[1]`, 'supply 1');
  qa.check(qa.lua1('return PP_SUPPLY_CALLS') === 1, 'one click reached Game.useSupply');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.hp') > hp0, 'the potion healed');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.turn') === turn0, 'no turn passed');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.supplies[1].used') === true, 'supply 1 is used');
  qa.check(qa.lua1(`return ${BS}.supplyBtns[1].shade:IsShown() and ${BS}.supplyBtns[1].icon:IsDesaturated()`) === true, 'its button is greyed');
  qa.check((qa.coverage().pres.supply || 0) === 1, 'the supply event was presented in full');
  qa.check(/Used this run/.test(qa.tipOf(`${BS}.supplyBtns[1]`)), 'the used tooltip says so');
  qa.unhover();
  qa.clickRegion(`${BS}.supplyBtns[1]`, 'used supply 1');
  qa.check(qa.lua1('return PP_SUPPLY_CALLS') === 1, 'clicking a used supply does nothing');
  // During a presentation, a click on a supply only skips the presentation.
  qa.drag(qa.plan());
  qa.advance(100);
  if (qa.battleBusy()) {
    qa.clickRegion(`${BS}.supplyBtns[2]`, 'supply 2 while busy');
    qa.check(qa.lua1('return PP_SUPPLY_CALLS') === 1 && qa.lua1('return PuzzlesPeonsDB.run == nil or not PuzzlesPeonsDB.run.supplies[2].used') === true, 'a click while the turn plays does not use the supply');
  }
  qa.settle();
  if (qa.runExists()) {
    qa.clickRegion(`${BS}.supplyBtns[2]`, 'supply 2');
    qa.settle();
    qa.check(qa.lua1('return PuzzlesPeonsDB.run == nil or PuzzlesPeonsDB.run.supplies[2].used') === true, 'Frost Oil used when idle');
  }
  // /reload keeps the used state.
  qa.reload();
  qa.open();
  qa.advance(500);
  if (qa.runExists()) {
    qa.check(qa.lua1(`return ${BS}.supplyBtns[1].shade:IsShown() and ${BS}.supplyBtns[2].shade:IsShown()`) === true, 'after /reload both buttons are still greyed');
  }
  const r = qa.playRun({ stats: ctx.stats });
  ctx.info.push(`Elwynn ${r.result} in ${r.moves} moves`);
  qa.harvest('rev3 supplies');
});

scenario('rev3allsupplies', 'every supply in ns.SupplyOrder used from its button (Purification Draught with and without Blight and poison): presented in full, idle again, no errors', (ctx) => {
  const qa = ctx.make({ seed: 307 });
  qa.chooseStarter('kobold');
  if (!qa.lua1('return PP_NS.Game.useSupply ~= nil and PP_NS.SupplyOrder ~= nil')) { qa.check(false, 'the core has supplies'); return; }
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer'], 8);
  qa.startDungeon('westfall');
  qa.settle();
  const keys = qa.lua1('return table.concat(PP_NS.SupplyOrder, ",")').split(',');
  const cases = keys.map((k) => ({ key: k, blight: false }));
  cases.push({ key: 'purification_draught', blight: true });
  let used = 0;
  for (const c of cases) {
    if (!qa.runExists()) break;
    qa.settle();
    // State set-up: this supply in slot 1; for the Draught's second case, Blight orbs on the board and poison.
    qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run
      run.supplies = { { key = "${c.key}", used = false } }
      run.hp = math.floor(run.maxHp * 0.5)
      run.status.poison = ${c.blight ? '{ dmg = 10, turns = 3 }' : 'nil'}
      for i = 1, 30 do if run.board.cells[i] == "blight" then run.board.cells[i] = "heal" end end
      if ${c.blight} then for _, i in ipairs({ 2, 9, 17, 30 }) do run.board.cells[i] = "blight" end end
      for _, e in ipairs(run.enemies) do if not e.dead then e.cd = math.max(e.cd or 1, 2) end end
      ns.Screens.battle._sync(false); return 1`);
    const before = qa.coverage().pres.supply || 0;
    qa.clickRegion(`${BS}.supplyBtns[1]`, `supply ${c.key}`);
    const waited = qa.settle();
    qa.check(waited < 15000, `${c.key}${c.blight ? ' (Blight + poison)' : ''}: the screen is idle again (${waited} ms)`);
    qa.check(qa.lua1('return PuzzlesPeonsDB.run == nil or PuzzlesPeonsDB.run.supplies[1].used') === true, `${c.key}: used`);
    qa.check((qa.coverage().pres.supply || 0) === before + 1, `${c.key}: its supply log was presented in full`);
    if (c.blight) {
      qa.check(qa.lua1('local n = 0 for i = 1, 30 do if PuzzlesPeonsDB.run.board.cells[i] == "blight" then n = n + 1 end end return n') === 0, 'the Draught turned every Blight orb');
      qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.poison == nil') === true, 'and cured the poison');
      qa.check(qa.lua1(`local S = ${BS}; for i = 1, 30 do if S.view:GetCells()[i] ~= PuzzlesPeonsDB.run.board.cells[i] then return false end end return true`) === true, 'the board shows the converted orbs');
    }
    qa.harvest(`supply ${c.key}`);
    used++;
  }
  ctx.info.push(`${used} supply uses`);
  qa.check(used === cases.length, `every case ran (${used} of ${cases.length})`);
});

scenario('nosupplies', 'a core WITHOUT supplies (ns.Supplies, Game.useSupply removed in memory): no buttons, full-width HP bar, nothing errors', (ctx) => {
  const qa = ctx.make({ seed: 306 });
  qa.lua1('PP_NS.Supplies = nil; PP_NS.Game.useSupply = nil; return 1');
  qa.chooseStarter('murloc');
  qa.startDungeon('elwynn');
  qa.settle();
  qa.lua1('PuzzlesPeonsDB.run.supplies = { { key = "minor_healing_potion", used = false } }; PP_NS.Screens.battle._sync(false); return 1');
  qa.check(qa.lua1(`return ${BS}.supplyBtns[1]:IsShown() or ${BS}.supplyBtns[2]:IsShown()`) === false, 'no supply buttons');
  qa.check(Math.abs(qa.lua1(`return ${BS}.hp:GetWidth()`) - 388) < 0.5, 'the HP bar keeps its full width');
  qa.hoverBattle();
  const r = qa.playRun({ stats: ctx.stats });
  ctx.info.push(`Elwynn ${r.result} in ${r.moves} moves`);
  qa.harvest('no supplies');
});

// ---------------------------------------------------------------------------------------------------------------
// Revision 3, shell: the Supplies shop and loadout, the "Next:" line, the Team badge, results (cause tips, medals
// still to earn, the supplies line), where a contract creature also drops, "Works best with". Real core, real UI.
const NAV = 'PuzzlesPeonsFrame.nav';
// Re-enters Home through its nav button. The mouse is parked first: resting on that button (where a results
// Continue or the shop's Done leaves it) raises its tooltip, whose title is also "Dungeons".
const toHome = (qa) => { qa.unhover(); goHome(qa); };
const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
const shopShown = (qa) => qa.lua1(`local s = ${HOME}.shop; return s ~= nil and s:IsShown()`) === true;
const shopRow = (qa, key) => qa.lua1(`for i, r in ipairs(${HOME}.shop.list.cells) do if r:IsVisible() and r.supply and r.supply.key == "${key}" then return i end end return nil`);
const shopNote = (qa) => plain(qa.lua1(`return ${HOME}.shop.note:GetText()`));
const bagOf = (qa) => qa.lua1(`local t = {} for _, k in ipairs(PP_NS.SupplyOrder) do t[#t + 1] = tostring(PuzzlesPeonsDB.profile.bag[k] or 0) end return table.concat(t, ",")`);
const loadoutOf = (qa) => qa.lua1('return table.concat(PuzzlesPeonsDB.profile.loadout, ",")');
const nextLine = (qa) => (qa.lua1(`return ${HOME}.next:IsVisible()`) ? plain(qa.lua1(`return ${HOME}.next.text:GetText()`)) : '');
const goalOf = (qa) => qa.lua1('local g = PP_NS.Game.nextGoal(PuzzlesPeonsDB); return g.kind .. "|" .. g.text .. "|" .. tostring(g.target)').split('|');
// Home's stacked pieces must not touch each other (measured, at whatever state the screen is in).
function checkHomeLayout(qa, where) {
  const parts = ['continue', 'dailyBanner', 'eventBanner', 'list', 'contract', 'next', 'helperHint', 'team'];   // #67, #73: the top row
  const rects = parts.map((p) => [p, rectOf(qa, `${HOME}.${p}`)]).filter(([, r]) => r);
  for (let i = 0; i < rects.length; i++) {
    for (let j = i + 1; j < rects.length; j++) {
      qa.check(!overlaps(rects[i][1], rects[j][1]), `${where}: ${rects[i][0]} and ${rects[j][0]} do not overlap`);
    }
  }
  const content = rectOf(qa, 'PuzzlesPeonsFrame.content');
  for (const p of ['supplyButton', 'wells[1]', 'wells[2]', 'gold']) {
    const r = rectOf(qa, `${HOME}.${p}`);
    if (r) qa.check(r.l >= content.l - 0.5 && r.r <= content.r + 0.5 && r.t <= content.t + 0.5, `${where}: ${p} is inside the window`);
  }
  const b = rectOf(qa, `${HOME}.supplyButton`), g = rectOf(qa, `${HOME}.gold.text`);
  if (b && g) qa.check(!overlaps(b, g) && !overlaps(rectOf(qa, `${HOME}.wells[2]`), g), `${where}: the supplies controls clear the gold amount`);
}
// A results fixture in the core's shape, shown through the real screen with the reveal finished.
function showResult(qa, extra) {
  qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
    local team = p.teams[p.activeTeam]
    PP_FIX_N = (rawget(_G, "PP_FIX_N") or 500) + 1
    local r = { result = "defeat", runId = "fx" .. PP_FIX_N, dungeon = "deadmines", floor = 6, floors = 6, turns = 14,
      hp = 0, maxHp = 2000, xp = 120, gold = 80, firstClear = false, levelUps = {}, recruits = {}, items = {},
      recap = { bestCombo = 5, totalDamage = 9000, bestHit = 2000, lowestHp = 0,
        mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 4000 },
        lastHit = { enemy = "Edwin VanCleef", text = "Blade Flurry", amount = 700, floor = 6, boss = true } },
      camp = { xp = 36, count = 2, levelUps = {} }, medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} } }
    ${extra}
    PuzzlesPeonsDB.lastResult = r
    ns.UI.Show("results"); return 1`);
  qa.advance(200);
  qa.lua1(`${RES}.timeline:Finish(); return 1`);
  qa.advance(50);
  qa.unhover();   // a stationary mouse over the new screen would raise a button tooltip
}
const tipLine = (qa) => plain(qa.lua1(`return ${RES}.recap.tip:IsVisible() and ${RES}.recap.tip:GetText() or ""`));
// Every stacked results section ends above the buttons (measured).
function checkResultsFit(qa, where) {
  const room = qa.lua1(`return ${RES}.layout.room`);
  qa.check(room >= 0, `${where}: the sections fit above the buttons (room ${room} px, compact ${qa.lua1(`return ${RES}.layout.compact`)}, brief ${qa.lua1(`return ${RES}.layout.brief`)})`);
  const worst = qa.lua1(`local f = ${RES}; local top = f.continue:GetTop(); local worst = 1000
    for _, s in ipairs({ f.banner, f.recap, f.totals, f.rankedBox, f.membersBox, f.contract, f.recruitsBox, f.medalsBox, f.newsBox, f.suppliesBox }) do
      if s:IsVisible() then worst = math.min(worst, s:GetBottom() - top) end
    end
    return worst`);
  qa.check(worst >= 0, `${where}: no section reaches the buttons (closest ${Math.round(worst)} px above them)`);
  const tipFits = qa.lua1(`local f = ${RES}; if not f.recap.tip:IsVisible() then return true end
    return f.recap.tip:GetBottom() >= f.recap:GetBottom() - 0.5`);
  qa.check(tipFits === true, `${where}: the tip stays inside the recap panel`);
  qa.check(wholeText(qa, `${RES}.recap.tip`), `${where}: the tip is not cut short`);
  for (let i = 1; i <= 3; i++) {
    if (qa.lua1(`return ${RES}.missed[${i}]:IsVisible()`)) qa.check(wholeText(qa, `${RES}.missed[${i}].text`), `${where}: medal line ${i} is not cut short`);
  }
  if (qa.lua1(`return ${RES}.suppliesBox:IsVisible()`)) qa.check(wholeText(qa, `${RES}.suppliesBox.text`), `${where}: the supplies line is not cut short`);
}
// A wrapped font string shows all of its text (its lines fit the height it was given).
function wholeText(qa, expr) {
  return qa.lua1(`local fs = ${expr}; if not fs:IsVisible() then return true end
    local h = fs:GetHeight(); fs:SetHeight(0); local n = fs:GetNumLines(); fs:SetHeight(h)
    return n * 13 <= h + 0.5`) === true;
}

scenario('supplies', 'Revision 3 shell on the real core: Supplies shop (buy, bring, leave behind), loadout into the run and back, Next line and its clicks, Team badge, results tips/medals/supplies, picker drops', (ctx) => {
  const qa = ctx.make({ seed: 505 });
  qa.chooseStarter('kobold');
  if (!qa.check(qa.lua1('local G = PP_NS.Game; return G.buySupply ~= nil and G.setLoadout ~= nil and G.nextGoal ~= nil and PP_NS.Supplies ~= nil') === true,
    'the core has Game.buySupply, Game.setLoadout, Game.nextGoal and ns.Supplies (Revision 3)')) return;

  // --- A new save: the Next line names the dungeon to clear; the shop is there but nothing is affordable.
  let [kind, text] = goalOf(qa);
  qa.check(kind === 'dungeon', `a new save's goal is the next dungeon (${kind}: ${text})`);
  qa.check(nextLine(qa) === `Next: ${text}`, `Home shows "Next: ${text}" (got "${nextLine(qa)}")`);
  qa.check(/Click to see which dungeon/.test(qa.tipOf(`${HOME}.next`)), `the Next line's tooltip says what a click does (${qa.tip()})`);
  qa.clickRegion(`${HOME}.next`, 'the Next line');
  qa.check(qa.lua1(`return ${HOME}.highlight`) === 'elwynn', 'clicking a dungeon goal marks that dungeon\'s card');
  qa.check(qa.lua1(`local r, g, b = ${HOME}.list.cells[${qa.homeCell('elwynn')}]:GetBackdropBorderColor(); return r > 0.9 and g > 0.7`) === true, 'the Elwynn card has the bright border');
  // UI pass (#109): the message says which button to press instead of repeating the goal.
  qa.check(plain(qa.lua1(`return ${HOME}.message.text:GetText()`)) === 'Press Start on Elwynn Forest.', `and the message line says what to press (${plain(qa.lua1(`return ${HOME}.message.text:GetText()`))})`);
  checkHomeLayout(qa, 'new save');
  qa.checkIdle('home after the card flash', 7000);
  qa.check(qa.lua1(`return ${HOME}.supplyButton:IsVisible() and ${HOME}.wells[1]:IsVisible() and ${HOME}.wells[2]:IsVisible()`) === true, 'the Supplies button and two supply slots are in the header row');
  qa.check(/Empty supply slot/.test(qa.tipOf(`${HOME}.wells[1]`)) && /Costs no turn/.test(qa.tip()), `an empty slot explains itself (${qa.tip()})`);
  qa.check(/Bringing no supplies/.test(qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}].start`)), `the Start tooltip says no supplies are packed (${qa.tip()})`);
  qa.unhover();
  qa.mustClickText('Supplies');
  qa.advance(100);
  qa.check(shopShown(qa), 'the Supplies button opens the shop');
  const rows = qa.lua1(`local n = 0 for _, r in ipairs(${HOME}.shop.list.cells) do if r:IsVisible() then n = n + 1 end end return n`);
  qa.check(rows === qa.lua1('return #PP_NS.SupplyOrder') && rows === 5, `the shop lists every supply (${rows})`);
  let row = shopRow(qa, 'minor_healing_potion');
  let tip = qa.tipOf(`${HOME}.shop.list.cells[${row}]`);
  qa.check(/Minor Healing Potion/.test(tip) && /Heal 30% of max HP/.test(tip) && /Costs no turn\. Use it from the battle screen, once\./.test(tip) && /comes back to your bag/.test(tip),
    `a supply's tooltip has its effect, "costs no turn, used from the battle screen" and that it comes back (${tip})`);
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].buy`, 'Buy with no gold');
  qa.check(bagOf(qa) === '0,0,0,0,0' && /Not enough gold/.test(shopNote(qa)), `Buy without gold does nothing and says why (${shopNote(qa)})`);
  // None in the bag: the row has no Bring button (Buy is the only thing to do).
  qa.check(qa.lua1(`return ${HOME}.shop.list.cells[${row}].bring:IsShown()`) === false && qa.lua1(`return ${HOME}.shop.list.cells[${row}].buy:IsVisible()`) === true,
    'with none in the bag the row offers Buy only');
  qa.check(loadoutOf(qa) === '', 'nothing is packed');
  qa.mustClickText('Done');
  qa.check(!shopShown(qa), 'Done closes the shop');

  // --- 400 gold (state set-up). #81: gold alone is no longer a goal (the line stays on the stage); Supplies opens from
  // its button.
  qa.lua1('PuzzlesPeonsDB.profile.gold = 400; return 1');
  toHome(qa);
  [kind, text] = goalOf(qa);
  qa.check(kind === 'dungeon', `with 400 unspent gold the goal is still the stage (${kind})`);
  qa.check(nextLine(qa) === `Next: ${text}`, `Home shows it (got "${nextLine(qa)}")`);
  checkHomeLayout(qa, 'gold in hand');
  qa.clickRegion(`${HOME}.supplyButton`, 'the Supplies button');
  qa.advance(100);
  qa.check(shopShown(qa), 'the Supplies button opens Supplies');
  // Buy a potion and an oil; bring both.
  row = shopRow(qa, 'minor_healing_potion');
  qa.check(qa.lua1(`return ${HOME}.shop.list.cells[${row}].buy.label:GetText()`) === 'Buy 60', 'the Buy button shows the cost');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].buy`, 'Buy potion');
  qa.check(bagOf(qa) === '1,0,0,0,0' && qa.lua1('return PuzzlesPeonsDB.profile.gold') === 340, `Buy took 60 gold and put one in the bag (${bagOf(qa)})`);
  qa.check(/Bought Minor Healing Potion\. Press Bring/.test(shopNote(qa)), `the note says what to do next (${shopNote(qa)})`);
  qa.check(qa.lua1(`return ${HOME}.shop.list.cells[${row}].count:GetText()`) === 'x1', 'the row counts what the bag holds');
  qa.check(qa.lua1(`return ${HOME}.shop.gold.text:GetText()`) === '340' && qa.lua1(`return ${HOME}.gold.text:GetText()`) === '340', 'the gold in the shop and on Home follows');
  qa.check(qa.lua1(`return ${HOME}.shop.list.cells[${row}].bring.ppStyle`) === 'primary', 'Bring is the highlighted next click');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring potion');
  qa.check(loadoutOf(qa) === 'minor_healing_potion', `Bring packs it (${loadoutOf(qa)})`);
  qa.check(qa.lua1(`return ${HOME}.shop.slots[1].name:GetText()`) === 'Minor Healing Potion', 'slot 1 of the shop shows it');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring potion again');
  qa.check(loadoutOf(qa) === 'minor_healing_potion' && /already packed/.test(shopNote(qa)), `a second Bring with one in the bag says it is already packed (${shopNote(qa)})`);
  row = shopRow(qa, 'frost_oil');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].buy`, 'Buy oil');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring oil');
  qa.check(loadoutOf(qa) === 'minor_healing_potion,frost_oil' && qa.lua1('return PuzzlesPeonsDB.profile.gold') === 260, `two supplies packed (${loadoutOf(qa)})`);
  // A third: bought, but both slots are taken.
  row = shopRow(qa, 'swiftness_potion');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].buy`, 'Buy swiftness');
  qa.check(/waits in your bag/.test(shopNote(qa)), `with both slots taken a buy says it waits in the bag (${shopNote(qa)})`);
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring a third');
  qa.check(loadoutOf(qa) === 'minor_healing_potion,frost_oil' && /slots are taken/.test(shopNote(qa)), `a third Bring is refused with the reason (${shopNote(qa)})`);
  // Leave the potion behind, then bring it back: the order changes, the bag does not.
  qa.check(/Click to leave it behind/.test(qa.tipOf(`${HOME}.shop.slots[1]`)), 'a packed slot says a click leaves it behind');
  qa.clickRegion(`${HOME}.shop.slots[1]`, 'shop slot 1');
  qa.check(loadoutOf(qa) === 'frost_oil' && bagOf(qa) === '1,0,1,0,1', `a click on a packed slot leaves it behind, still in the bag (${loadoutOf(qa)}; bag ${bagOf(qa)})`);
  row = shopRow(qa, 'minor_healing_potion');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring potion back');
  qa.check(loadoutOf(qa) === 'frost_oil,minor_healing_potion', `and Bring packs it again (${loadoutOf(qa)})`);
  for (let i = 1; i <= 5; i++) { qa.hoverRegion(`${HOME}.shop.list.cells[${i}].buy`); qa.hoverRegion(`${HOME}.shop.list.cells[${i}].bring`); }
  qa.hoverSweep();
  qa.mustClickText('Done');
  // Home: the two slots show what is packed; the Start tooltip names it.
  qa.check(qa.lua1(`return ${HOME}.wells[1].icon:IsVisible() and ${HOME}.wells[2].icon:IsVisible()`) === true, 'both header slots show a supply');
  tip = qa.tipOf(`${HOME}.wells[1]`);
  qa.check(/^Frost Oil/.test(tip) && /Delay all enemies by 1 turn/.test(tip) && /Costs no turn/.test(tip) && /Packed for your next run/.test(tip), `a packed slot's tooltip (${tip})`);
  qa.check(/Bringing: Frost Oil, Minor Healing Potion\./.test(qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}].start`)), `the Start tooltip names what comes along (${qa.tip()})`);
  qa.unhover();
  // Esc with the shop open closes the window; it is gone on reopen.
  qa.mustClickText('Supplies');
  qa.esc();
  qa.open();
  qa.check(qa.screen() === 'home' && !shopShown(qa), 'Esc closes the window; the shop is gone on reopen');
  qa.reload(cov);
  qa.open();
  qa.check(loadoutOf(qa) === 'frost_oil,minor_healing_potion' && bagOf(qa) === '1,0,1,0,1', 'bag and loadout survive /reload');

  // --- Into a run: the loadout leaves the bag for run.supplies. (#64: Elwynn's stages cleared, so this is the dungeon itself.)
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; PP_PROBE.clearStages("elwynn"); return 1');
  qa.startDungeon('elwynn');
  qa.settle();
  qa.check(qa.lua1('local o = {} for i, s in ipairs(PuzzlesPeonsDB.run.supplies) do o[i] = s.key .. ":" .. tostring(s.used) end return table.concat(o, ",")') === 'frost_oil:false,minor_healing_potion:false',
    'run.supplies holds the two packed supplies, unused, in loadout order');
  qa.check(bagOf(qa) === '0,0,1,0,0', `they left the bag (${bagOf(qa)})`);
  // Home during the run: the slots say the supplies are with the run, not that they ran out.
  qa.mustClickText('Menu');
  qa.advance(300);
  qa.check(/With you on the run in progress/.test(qa.tipOf(`${HOME}.wells[1]`)), `during the run a slot says its supply is with the run (${qa.tip()})`);
  qa.unhover();
  qa.mustClickText('Supplies');
  qa.check(/Run in progress/.test(shopNote(qa)) && qa.lua1(`return ${HOME}.shop.slots[1].sub:GetText()`) === 'On the run in progress', 'the shop says the same');
  qa.mustClickText('Done');

  // --- Home at its fullest (run + active contract + helper hint, state set-up): the goal line still fits, and
  // the message line borrows its place.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.dungeons.westfall = { unlocked = true, clears = 1 }
    PP_PROBE.give("hogger", 3)
    p.contract = { key = "timber_wolf", progress = 1, need = 3 }
    p.tutorial.helperHint = nil
    return 1`);
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.continue:IsVisible() and ${HOME}.helperHint:IsVisible() and ${HOME}.contract.bar:IsVisible()`) === true, 'run banner, active contract and helper hint are all up');
  qa.check(qa.lua1(`return ${HOME}.nextShared`) === true && nextLine(qa).startsWith('Next: '), `the goal line is still shown, in its one-line form (${nextLine(qa)})`);
  checkHomeLayout(qa, 'fullest home');
  const westfallRow = qa.homeCell('westfall');
  qa.clickRegion(`${HOME}.list.cells[${westfallRow}].start`, 'Westfall during a run');
  qa.check(/Finish or abandon your current run first/.test(plain(qa.lua1(`return ${HOME}.message.text:GetText()`))) && nextLine(qa) === '', 'a message takes the goal line\'s place while it shows');
  qa.advance(6000);
  qa.check(nextLine(qa).startsWith('Next: '), 'and the goal line is back when the message has faded');
  qa.unhover();
  qa.lua1('PuzzlesPeonsDB.settings.anim = "minimal"; return 1');
  qa.clickRegion(`${HOME}.list.cells[${westfallRow}].start`, 'Westfall during a run (animations minimal)');
  qa.check(nextLine(qa) === '', 'with animations minimal the message takes the line too');
  qa.advance(5000);
  qa.check(nextLine(qa).startsWith('Next: '), 'and gives it back by itself, with nothing to fade');
  qa.checkIdle('home after the timed message', 500);
  qa.lua1('PuzzlesPeonsDB.settings.anim = "full"; return 1');
  qa.unhover();
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.helperHint = true; return 1');
  // #54: Idols of Awakening drop on most wins and their news line tightens the layout these checks read at its roomiest.
  // Held at the cap (state set-up), the run's idols are lost and not listed, so the Results screen is the one it was.
  qa.lua1('PuzzlesPeonsDB.profile.items.idol_of_awakening = PP_NS.Awoken.HOLD_MAX; return 1');

  // --- Win without touching the supplies: both come back, and the results say so.
  qa.clickText('Continue run: Elwynn Forest (floor 1 of 5)') || qa.clickRegion(`${HOME}.continue`, 'Continue run');
  qa.advance(500);
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `Elwynn won (${r1.result} in ${r1.moves} moves)`);
  qa.lua1(`${RES}.timeline:Finish(); return 1`);
  qa.advance(50);
  const used = qa.lua1('return #PuzzlesPeonsDB.lastResult.supplies.used'), back = qa.lua1('return #PuzzlesPeonsDB.lastResult.supplies.returned');
  qa.check(used + back === 2, `the result accounts for both supplies (${used} used, ${back} returned)`);
  qa.check(qa.lua1(`return ${RES}.suppliesBox:IsVisible()`) === true, 'the results screen has a supplies line');
  const supLine = plain(qa.lua1(`return ${RES}.suppliesBox.text:GetText()`));
  if (back > 0) qa.check(/back in your bag\.$/.test(supLine), `it says what came back (${supLine})`);
  if (used > 0) qa.check(/ used\./.test(supLine), `it says what was used (${supLine})`);
  qa.check(/^Supplies/.test(qa.tipOf(`${RES}.suppliesBox`)), `the supplies line has a tooltip (${qa.tip()})`);
  const bagAfter = qa.lua1('local b = PuzzlesPeonsDB.profile.bag; return (b.frost_oil or 0) + (b.minor_healing_potion or 0)');
  qa.check(bagAfter === back, `the bag got back exactly the unused ones (${bagAfter})`);
  // Medals still to earn after this win: one line each, with what this run did.
  const missed = qa.lua1(`local n = 0 for _, m in ipairs(PuzzlesPeonsDB.lastResult.medalsMissed or {}) do if not m.met then n = n + 1 end end return n`);
  const lines = qa.lua1(`local n = 0 for _, l in ipairs(${RES}.missed) do if l:IsVisible() then n = n + 1 end end return n`);
  // One line each, or in the tightest layout one line that names them all. This win's news can fill the screen (four
  // recruits, a finished contract, a rank-up, a trophy, an awakening), and then Results folds the medal lines by design.
  const folded = lines === 1 && missed > 1 && /^Still to earn: /.test(plain(qa.lua1(`return ${RES}.missed[1].text:GetText()`)));
  qa.check(lines === missed || folded, `one line per medal still to earn, or one folded line (${lines} of ${missed})`);
  for (let i = 1; i <= lines; i++) {
    const t = plain(qa.lua1(`return ${RES}.missed[${i}].text:GetText()`));
    qa.check(folded ? /^Still to earn: .+ \(hover for details\)$/.test(t) : /^(Swift: \d+ turns or fewer \(you took \d+\)|Restricted: .+|Cleared: .+)$/.test(t), `missed medal line ${i}: "${t}"`);
    qa.check(/medal/i.test(qa.tipOf(`${RES}.missed[${i}]`)) && (folded || /This run: /.test(qa.tip())), `missed medal line ${i} has a tooltip (${qa.tip()})`);
  }
  ctx.info.push(`win: ${used} used, ${back} returned, ${missed} medal(s) still to earn`);
  checkResultsFit(qa, 'results after the win');
  qa.unhover();
  qa.leaveResults('Continue');
  qa.check(qa.screen() === 'home', 'home after the results');

  // --- A slot whose supply ran out (state set-up: the oil is gone from the bag) keeps its place, says so,
  // and does not block edits to the other slot.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.bag = { minor_healing_potion = 1, swiftness_potion = 1 }
    p.loadout = { "frost_oil", "minor_healing_potion" }; p.gold = 200
    return 1`);
  toHome(qa);
  qa.check(/^Frost Oil/.test(qa.tipOf(`${HOME}.wells[1]`)) && /Out of stock/.test(qa.tip()), `the header slot says its supply is out of stock (${qa.tip()})`);
  qa.check(qa.lua1(`return ${HOME}.wells[1].icon:IsDesaturated()`) === true, 'and shows it greyed');
  qa.check(/Bringing: Minor Healing Potion\./.test(qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}].start`)), `the Start tooltip names only what the bag holds (${qa.tip()})`);
  qa.unhover();
  qa.mustClickText('Supplies');
  qa.check(qa.lua1(`return ${HOME}.shop.slots[1].sub:GetText()`) === 'Out: click to clear', 'the shop slot reads "Out: click to clear"');
  qa.check(/Out of stock/.test(qa.tipOf(`${HOME}.shop.slots[1]`)) && /click to free the slot/.test(qa.tip()), `its tooltip says how to restock or free it (${qa.tip()})`);
  row = shopRow(qa, 'frost_oil');
  // None left in the bag: the row offers Buy only (the slot's tooltip above says a purchase restocks it).
  qa.check(qa.lua1(`return ${HOME}.shop.list.cells[${row}].bring:IsShown()`) === false, 'the run-out supply\'s row has no Bring button');
  // The other slot can still be changed: leave the potion behind, bring the swiftness potion.
  qa.clickRegion(`${HOME}.shop.slots[2]`, 'shop slot 2');
  qa.check(loadoutOf(qa) === 'frost_oil', `leaving the other supply behind keeps the run-out slot (${loadoutOf(qa)})`);
  row = shopRow(qa, 'swiftness_potion');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring swiftness');
  qa.check(loadoutOf(qa) === 'frost_oil,swiftness_potion', `and another supply can take the free slot (${loadoutOf(qa)})`);
  // Buying the oil fills its slot again without another click.
  row = shopRow(qa, 'frost_oil');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].buy`, 'Buy oil again');
  qa.check(/It is packed for your next run/.test(shopNote(qa)) && qa.lua1(`return ${HOME}.shop.slots[1].sub:GetText()`) === 'Click to leave it behind',
    `buying one restocks the slot (${shopNote(qa)})`);
  // A click on a run-out slot frees it.
  qa.lua1('PuzzlesPeonsDB.profile.bag.frost_oil = nil; return 1');
  qa.mustClickText('Done');
  qa.mustClickText('Supplies');
  qa.clickRegion(`${HOME}.shop.slots[1]`, 'the run-out slot');
  qa.check(loadoutOf(qa) === 'swiftness_potion', `a click on a run-out slot frees it (${loadoutOf(qa)})`);
  qa.mustClickText('Done');

  // --- Results fixtures (the core's shape): a tip for each cause, the friendlier recruits line, the fullest win.
  const CAUSES = [
    ['comboShield', '{ enemy = "Edwin VanCleef", key = "edwin_vancleef", turns = 3, combos = 4 }', /Edwin VanCleef's shield stops every move with fewer than 4 combos: 3 of your moves did nothing\. Go for 4 small matches/],
    ['absorb', '{ enemy = "Gilnid", key = "gilnid", attr = "fire", turns = 2, amount = 640 }', /Gilnid absorbs Fire damage: your Fire hits healed it for 640\. While "Absorbs Fire" shows/],
    ['bigHit', '{ enemy = "Foe Reaper 4000", key = "foe_reaper", text = "Harvest", amount = 900, pct = 0.45 }', /Foe Reaper 4000's Harvest took 45% of your HP in one go\. Its countdown says when it lands/],
    ['poison', '{ amount = 420, ticks = 4 }', /Poison took 420 HP over 4 turns\. It bites every turn/],
    ['attrition', '{}', /Your HP ran down over the whole fight\. Match Heal orbs/],
  ];
  qa.lua1('PP_PROBE.setLevels(14); return 1');
  for (const [cause, info, want] of CAUSES) {
    showResult(qa, `r.recap.cause = "${cause}"; r.recap.causeInfo = ${info}; r.lostDrops = { "defias_bandit", "black_whelp" }
      r.supplies = { used = { "frost_oil" }, returned = {} }
      r.medalsMissed = { { id = "cleared", name = "Cleared", desc = "Win the dungeon" },
        { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 14, met = false },
        { id = "restricted", name = "Restricted", desc = "No healers: no creature whose active heals (helper included)",
          need = "No healers", got = {}, met = true } }`);
    const t = tipLine(qa);
    qa.check(want.test(t) && t.startsWith('Tip: '), `${cause}: the tip names the cause ("${t}")`);
    qa.check(!/worn down a little at a time/.test(t), `${cause}: the old catch-all tip is gone`);
    checkResultsFit(qa, `defeat (${cause})`);
    if (cause === 'comboShield') {
      qa.check(qa.containing('These recruits got away. Win to keep the ones you find.').length === 1, 'the lost recruits line is the friendlier one');
      qa.check(qa.containing('Defias Bandit, Black Whelp').length === 1, 'and still names them');
      qa.check(qa.containing('Recruits only join you when you win').length === 0 && qa.containing('Lost with the run').length === 0, 'the old wording is gone');
      qa.check(qa.lua1(`local n = 0 for _, l in ipairs(${RES}.missed) do if l:IsVisible() then n = n + 1 end end return n`) === 2, 'a defeat lists the medals still to earn, without Cleared');
      qa.check(qa.containing('Swift: win in 13 turns or fewer').length === 1 && qa.containing('you took').length === 0, 'Swift is worded as a goal, with no "you took" for a lost run');
      qa.check(qa.containing('Restricted: No healers (your team qualifies)').length === 1, 'Restricted says the team already qualifies');
      qa.check(/Only a win earns a medal/.test(qa.tipOf(`${RES}.missed[1]`)), `the line's tooltip says only a win earns it (${qa.tip()})`);
      qa.unhover();
      qa.check(/Frost Oil used\./.test(plain(qa.lua1(`return ${RES}.suppliesBox.text:GetText()`))), 'a used supply is named after a defeat too');
      qa.hoverSweep();
    }
    qa.leaveResults('Continue');
  }
  // Under level: the big-hit tip trades its supply sentence for the level note, and still fits.
  qa.lua1('PP_PROBE.setLevels(3); return 1');
  showResult(qa, 'r.recap.cause = "bigHit"; r.recap.causeInfo = { enemy = "Edwin VanCleef", text = "Blade Flurry", amount = 900, pct = 0.62 }');
  qa.check(/took 62% of your HP/.test(tipLine(qa)) && /recommends 12: train, or replay an earlier dungeon\./.test(tipLine(qa)), `an under-level team is told so (${tipLine(qa)})`);
  checkResultsFit(qa, 'defeat (bigHit, under level)');
  qa.leaveResults('Continue');
  for (const [cause, info] of [
    ['bigHit', '{ enemy = "Murloc Streamrunner", text = "Rally the Brotherhood", amount = 1900, pct = 0.95 }'],
    ['comboShield', '{ enemy = "Murloc Streamrunner", turns = 12, combos = 4 }'],
    ['absorb', '{ enemy = "Murloc Streamrunner", attr = "shadow", turns = 12, amount = 12345 }'],
    ['poison', '{ amount = 12345, ticks = 12 }'],
    ['attrition', '{}'],
  ]) {
    showResult(qa, `r.recap.cause = "${cause}"; r.recap.causeInfo = ${info}
      r.recap.lastHit = { enemy = "Murloc Streamrunner", text = "Rally the Brotherhood", amount = 1900, floor = 6 }
      r.lostDrops = { "defias_bandit", "black_whelp" }
      r.medalsMissed = { { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 14, met = false },
        { id = "restricted", name = "Restricted", desc = "No healers: no creature whose active heals (helper included)", need = "No healers", got = { "Murloc Oracle" }, met = false } }
      r.supplies = { used = { "elixir_of_the_mongoose" }, returned = { "purification_draught" } }`);
    checkResultsFit(qa, `defeat (${cause}, longest names, under level)`);
    qa.leaveResults('Continue');
  }
  // A result without a cause (an older core's): the earlier tip logic still answers.
  showResult(qa, 'r.recap.lastHit.amount = 100');
  qa.check(tipLine(qa).startsWith('Tip: ') && tipLine(qa).length > 20, `no cause: a tip is still shown (${tipLine(qa)})`);
  qa.leaveResults('Continue');
  qa.lua1('PP_PROBE.setLevels(14); return 1');
  // The fullest win: a five-member team, first clear with one new medal and two still to earn, a completed
  // contract, recruits, trophy and unlock news, camp level-ups and the supplies line.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; PP_NS.Game.setTeamSlot(PuzzlesPeonsDB, p.activeTeam, 5, PP_PROBE.uidOf("hogger")); return 1`);
  showResult(qa, `r.result = "victory"; r.hp = 900; r.xp = 300; r.gold = 700; r.firstClear = true; r.turns = 19
    r.items = { "vancleef_bandana" }; r.unlocked = "westfall"
    ns.Game.setContract(PuzzlesPeonsDB, "kobold_miner")
    local rec = ns.Profile.recruit(p, "kobold_miner", r.runId)
    local a = ns.Profile.recruit(p, "defias_pillager", r.runId); a.key = "defias_pillager"
    local b = ns.Profile.recruit(p, "black_whelp", r.runId); b.key = "black_whelp"
    r.recruits = { a, b }
    r.levelUps = { { uid = team[1], key = p.collection[team[1]].key, from = 13, level = 14 } }
    r.contract = { key = "kobold_miner", progress = 3, need = 3, gained = 2, completed = true, recruit = rec }
    p.contract = nil
    r.camp = { xp = 90, count = 4, levelUps = { { uid = a.uid, key = "defias_pillager", from = 1, level = 3 } } }
    r.medals = { { id = "cleared", name = "Cleared", gold = 150, dungeon = "deadmines" } }
    r.medalsMissed = { { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 19, met = false },
      { id = "restricted", name = "Restricted", desc = "No healers: no creature whose active heals (helper included)",
        need = "No healers", got = { "Kobold Geomancer", "Murloc Oracle", "Riverpaw Mystic" }, met = false } }
    r.supplies = { used = { "elixir_of_the_mongoose" }, returned = { "purification_draught" } }`);
  qa.check(qa.containing('Swift: 13 turns or fewer (you took 19)').length + qa.containing('Still to earn: Swift, Restricted').length === 1,
    'the fullest win says what Swift needed and what the run took (or folds the two medals into one line)');
  if (qa.lua1(`return ${RES}.layout.brief`) !== true) {
    qa.check(qa.containing('Restricted: No healers (you brought Kobold Geomancer, Murloc Oracle and 1 more)').length === 1, 'and who broke the Restricted rule');
  } else {
    qa.check(/Swift: 13 turns or fewer \(you took 19\)\./.test(qa.tipOf(`${RES}.missed[1]`)) && /Restricted: No healers/.test(qa.tip()), `the folded line's tooltip lists both (${qa.tip()})`);
  }
  qa.unhover();
  const terse = qa.lua1(`return ${RES}.layout.terse`) === true;
  ctx.info.push(`fullest win: room ${qa.lua1(`return ${RES}.layout.room`)} px, brief ${qa.lua1(`return ${RES}.layout.brief`)}, terse ${terse}`);
  qa.check(qa.lua1(`return ${RES}.layout.brief`) === true && terse, 'five members and every section: the tightest layout is the one in use');
  const supText = plain(qa.lua1(`return ${RES}.suppliesBox.text:GetText()`));
  qa.check(/^Supplies: Elixir of the Mongoose used\. Purification Draught back\.$/.test(supText), `the supplies line is in its short form (${supText})`);
  qa.check(qa.lua1(`return ${RES}.camp.levels:IsVisible()`) === false && /Defias Pillager: level 1 -> 3/.test(qa.tipOf(`${RES}.camp`)), 'the camp level-ups moved to the camp line\'s tooltip');
  qa.check(qa.lua1(`local n = 0 for _, m in ipairs(${RES}.members) do if m:IsVisible() then n = n + 1 end end return n`) === 5, 'all five members are listed');
  checkResultsFit(qa, 'the fullest win');
  qa.hoverSweep();
  qa.leaveResults('Continue');

  // --- The evolve goal, the Team badge, and "Pick below" after evolving. #81: an evolution is the goal ahead of the next
  // stage when the team is behind it (here: the leader at 12, the rest at 1, under Westfall's level).
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    local t = p.teams[p.activeTeam]
    for s = 1, 5 do local e = t[s] and p.collection[t[s]]; if e then e.level = (s == 1) and 12 or 1 end end
    p.items.hogger_paw = 1; p.gold = 900
    return 1`);
  toHome(qa);
  [kind, text] = goalOf(qa);
  const evoUid = qa.lua1('return PP_NS.Game.nextGoal(PuzzlesPeonsDB).target');
  qa.check(kind === 'evolve' && nextLine(qa) === `Next: ${text}`, `an evolution that is ready is the goal (${kind}: ${nextLine(qa)})`);
  qa.check(qa.lua1(`return ${NAV}.teamBadge:IsVisible()`) === true, 'the Team nav button has its badge');
  qa.check(/can evolve now/.test(qa.tipOf(`${NAV}.buttons.team`)), `and its tooltip says who can evolve (${qa.tip()})`);
  qa.clickRegion(`${HOME}.next`, 'the Next line (evolve)');
  qa.advance(200);
  qa.check(qa.screen() === 'team' && qa.lua1(`return ${TEAMS}.selected`) === evoUid, 'clicking the evolve goal opens Team with that creature selected');
  qa.check(/is ready: press Evolve/.test(plain(qa.lua1(`return ${TEAMS}.message.text:GetText()`))), 'and the message line says it is ready');
  qa.check(/\(ready\)/.test(plain(qa.lua1(`return ${TEAMS}.detail.evolveLine:GetText()`))), 'the Evolve line says ready');
  // A click on the leader's slot selects and arms it; Evolve must not leave "Pick below" under the filled slot.
  qa.clickRegion(`${TEAMS}.slots[1]`, 'the leader slot');
  qa.check(qa.exact('Pick below').length === 1, 'a clicked slot is armed ("Pick below")');
  qa.clickRegion(`${TEAMS}.detail.evolve`, 'Evolve');
  qa.check(qa.exact('Pick below').length === 0, 'pressing Evolve disarms the slot');
  qa.clickTopText('Evolve');
  qa.advance(200);
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${evoUid}].key`) === 'kobold_candlekeeper', 'the leader evolved');
  qa.check(qa.exact('Pick below').length === 0 && qa.exact('Leader').length === 1 && qa.lua1(`return ${TEAMS}.armed == nil`) === true, 'no "Pick below" under the evolved leader: the slot reads "Leader"');
  qa.check(qa.lua1(`return ${NAV}.teamBadge:IsVisible()`) === false, 'the Team badge is gone once nothing can evolve');
  // Training disarms too. #83: gold for a level priced from the XP curve.
  qa.lua1('PuzzlesPeonsDB.profile.gold = PuzzlesPeonsDB.profile.gold + 100000; PP_NS.UI.Refresh(); return 1');
  qa.clickRegion(`${TEAMS}.slots[2]`, 'team slot 2');
  qa.clickRegion(`${TEAMS}.detail.train`, 'Train');
  qa.check(qa.exact('Pick below').length === 0, 'Train disarms the slot as well');

  // --- "Works best with": Hogger as the helper of a kobold team reaches only himself (borrowed for slot 6, #62).
  qa.lua1(`local p = PuzzlesPeonsDB.profile; local t = p.teams[p.activeTeam]
    for s = 2, 5 do if t[s] == PP_PROBE.uidOf("hogger") then PP_NS.Game.setTeamSlot(PuzzlesPeonsDB, p.activeTeam, s, nil) end end return 1`);
  borrowFor(qa, 'hogger', 12, 'Hob Lender');
  qa.clickText('Team'); qa.advance(200);
  const helperLine = plain(qa.lua1(`return ${TEAMS}.helperLine:GetText()`));
  qa.check(/Affects: Hogger\. Works best with: Gnolls, Beasts\.$/.test(helperLine), `the helper line says what Hogger's skill is for (${helperLine})`);
  qa.check(qa.lua1(`return ${TEAMS}.helperLine:GetBottom() >= ${TEAMS}.detail:GetTop() - 0.5`) === true, 'and the two skill lines still end above the detail panel');
  const leaderLine = plain(qa.lua1(`return ${TEAMS}.leaderLine:GetText()`));
  qa.check(!/Works best with/.test(leaderLine), `a leader skill that reaches most of the team does not (${leaderLine})`);
  toHome(qa);
  qa.check(/Works best with: Gnolls, Beasts\./.test(plain(qa.lua1(`return ${HOME}.team.helper:GetText()`))), 'Home\'s team summary says it too');
  qa.check(qa.lua1(`return ${HOME}.team.helper:GetBottom() >= ${HOME}.team:GetBottom() + 2`) === true, 'inside the team panel');
  checkHomeLayout(qa, 'home with a helper');

  // --- Dungeon cards: a cleared dungeon's card says its next medal in words; the tooltip lists all three.
  const elwynnState = plain(qa.lua1(`return ${HOME}.list.cells[${qa.homeCell('elwynn')}].state:GetText()`));
  const nextMedal = qa.lua1('for _, m in ipairs(PP_NS.Game.dungeonMedals(PuzzlesPeonsDB, "elwynn")) do if not m.earned then return m.name end end return nil');
  if (nextMedal) qa.check(elwynnState.startsWith(`${nextMedal}: `), `the Elwynn card names its next medal's goal ("${elwynnState}")`);
  else qa.check(/^Cleared \d+ time/.test(elwynnState), `with every medal earned the card shows the clears ("${elwynnState}")`);
  qa.check(qa.lua1(`local s = ${HOME}.list.cells[${qa.homeCell('elwynn')}].state; return s:GetStringWidth() <= s:GetWidth() + 0.5`) === true, 'and the line fits beside the Start button');
  tip = qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}]`);
  // Three medals, plus the Heroic medal on a core with Revision 4.
  const medalTotal = qa.lua1('return #PP_NS.Game.dungeonMedals(PuzzlesPeonsDB, "elwynn")');
  // The tooltip counts the medals and names the ones still to earn (each icon's own tooltip has the details).
  const toEarn = qa.lua1('local out = {} for _, m in ipairs(PP_NS.Game.dungeonMedals(PuzzlesPeonsDB, "elwynn")) do if not m.earned then out[#out + 1] = m.name end end return table.concat(out, ",")').split(',').filter(Boolean);
  qa.check(new RegExp(`Medals: \\d of ${medalTotal} earned`).test(tip) && toEarn.every((n) => new RegExp(`To earn: .*${n}`).test(tip)) && /Cleared \d+ time/.test(tip), `the card tooltip counts the ${medalTotal} medals, names those to earn and the clears (${tip})`);
  qa.unhover();
  const legendShown = qa.lua1(`return ${HOME}.legend:IsVisible()`) === true;
  ctx.info.push(`medal legend line ${legendShown ? 'shown' : 'hidden (no spare line)'}`);
  if (legendShown) qa.check(/^Medals: +Cleared +Swift +Restricted/.test(plain(qa.lua1(`return ${HOME}.legend:GetText()`))), 'the legend names the three medals');

  // --- The picker says where a creature also drops.
  qa.check(qa.exact('Choose a contract').length === 1, 'contracts are unlocked and none is set');
  qa.mustClickText('Choose a contract');
  qa.advance(100);
  const drops = qa.lua1(`local n, none, some = 0, 0, 0
    for _, o in ipairs(${HOME}.picker.list.items) do
      n = n + 1
      if o.drops and #o.drops == 0 then none = none + 1 elseif o.drops then some = some + 1 end
    end
    return n .. "," .. none .. "," .. some`).split(',').map(Number);
  qa.check(drops[1] + drops[2] === drops[0] && drops[1] > 0 && drops[2] > 0, `every option says where it drops (${drops[2]} drop somewhere, ${drops[1]} nowhere)`);
  let cell = pickerCell(qa, 'timber_wolf');
  const wolf = qa.lua1(`return ${HOME}.picker.list.cells[${cell}].drops:GetText()`);
  const wolfWant = qa.lua1(`local D = PP_NS.UI.Data
    for _, o in ipairs(PP_NS.Game.contractOptions(PuzzlesPeonsDB)) do
      if o.key == "timber_wolf" then
        local best
        for _, d in ipairs(o.drops) do if not best or d.chance > best.chance then best = d end end
        return "Also drops in " .. PP_NS.Dungeons[best.dungeon].name .. " (" .. D.percent(best.chance) .. ")" .. (#o.drops > 1 and (" and " .. (#o.drops - 1) .. " more") or "")
      end
    end`);
  qa.check(wolf === wolfWant && /^Also drops in .+ \(\d+%\)/.test(wolf), `the Timber Wolf card: "${wolf}" (the core's best chance: "${wolfWant}")`);
  qa.check(/Also drops in \(chance for each one you defeat\)/.test(qa.tipOf(`${HOME}.picker.list.cells[${cell}]`)), `and its tooltip lists the places (${qa.tip()})`);
  const lonely = qa.lua1(`for _, o in ipairs(${HOME}.picker.list.items) do if o.drops and #o.drops == 0 then return o.key end end`);
  qa.unhover();
  cell = pickerCell(qa, lonely);
  qa.check(qa.lua1(`return ${HOME}.picker.list.cells[${cell}].drops:GetText()`) === 'Only from a contract', `a creature that drops nowhere (${lonely}) reads "Only from a contract"`);
  qa.check(/a contract is the only way to get it/.test(qa.tipOf(`${HOME}.picker.list.cells[${cell}]`)), 'and its tooltip says so');
  const overflow = qa.lua1(`for _, c in ipairs(${HOME}.picker.list.cells) do
      if c:IsVisible() and c.drops:GetBottom() < c:GetBottom() + 2 then return c.option.key end
    end
    return nil`);
  qa.check(!overflow, `the third line stays inside its card (${overflow || 'all fit'})`);
  qa.wheel(`${HOME}.picker.list`, -1, 100);
  qa.hoverSweep();
  qa.mustClickText('Cancel');
  // The contract goal: with none picked, its click opens the picker. #81: nothing above it may apply, so no Candles for a
  // draw, no Idols, today's daily won, and every Heroic won (no hard content left for the leader). #99: after the chain the
  // week's Heroics and the tournament are goals too, so this week's Heroic wins and a tournament score are in.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.gold = 0
    for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1, heroicClears = 1 }; p.medals[k] = { cleared = true, swift = true, restricted = true } end
    p.items.idol_of_awakening = nil
    local clock = PP_NS.UI.Data.clock()
    for _, k in ipairs(PP_NS.DungeonOrder) do if PP_NS.Dungeons[k].heroic then PP_NS.Economy.earn(PuzzlesPeonsDB, "heroic", "heroic:" .. k, clock, { detail = k }) end end
    local w = PP_NS.Tournament.week(PuzzlesPeonsDB, clock)
    if w then PP_NS.Tournament.settleTo(p, w.id); p.tournament.best = 900; p.tournament.grade = PP_NS.Tournament.gradeFor(900).id end
    if p.economy then p.economy.balance = 0 end
    for _, key in ipairs(PP_NS.DailyOrder) do local spec = PP_NS.DailyDungeons[key]
      for _, d in pairs(spec.tiers) do p.dungeons[d] = { unlocked = true, clears = 1 } end end
    return 1`);
  toHome(qa);
  [kind, text] = goalOf(qa);
  // #67: with the daily banner up the line may have room for the goal's short form only (Home/Next.lua goalShort).
  const shortGoal = qa.lua1('return PP_NS.HomeUI.goalShort(PP_NS.Game.nextGoal(PuzzlesPeonsDB)) or ""');
  qa.check(kind === 'contract' && (nextLine(qa) === `Next: ${text}` || nextLine(qa) === `Next: ${shortGoal}`),
    `with everything else done the goal is the contract (${kind}: ${nextLine(qa)})`);
  qa.clickRegion(`${HOME}.next`, 'the Next line (contract)');
  qa.advance(100);
  qa.check(pickerShown(qa), 'clicking it opens the contract picker');
  qa.mustClickText('Cancel');
  // A medal goal: its click marks the card and shows that medal's tooltip.
  qa.lua1('PuzzlesPeonsDB.profile.medals.westfall.swift = nil; return 1');
  toHome(qa);
  [kind, text] = goalOf(qa);
  qa.check(kind === 'medal' && nextLine(qa) === `Next: ${text}`, `an unearned medal is the goal (${nextLine(qa)})`);
  qa.clickRegion(`${HOME}.next`, 'the Next line (medal)');
  qa.check(qa.lua1(`return ${HOME}.highlight`) === 'westfall' && /^Swift medal/.test(qa.tip()), `clicking it marks Westfall and shows the Swift medal's tooltip (${qa.tip()})`);
  qa.unhover();
  // --- A long pairing: a three-line leader skill and a helper that reaches only itself.
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner'], 12);
  borrowFor(qa, 'kobold_geomancer', 12, 'Geo Lender');
  qa.clickText('Team'); qa.advance(200);
  const longHelper = plain(qa.lua1(`return ${TEAMS}.helperLine:GetText()`));
  qa.check(/Works best with: Fire creatures\.$/.test(longHelper), `a helper that reaches only itself says what it is for (${longHelper})`);
  qa.check(wholeText(qa, `${TEAMS}.helperLine`) && wholeText(qa, `${TEAMS}.leaderLine`), 'Team: neither skill line is cut short');
  qa.check(qa.lua1(`return ${TEAMS}.helperLine:GetBottom() >= ${TEAMS}.detail:GetTop() - 0.5`) === true, 'Team: the lines end above the detail panel');
  toHome(qa);
  const homeHelper = plain(qa.lua1(`return ${HOME}.team.helper:GetText()`));
  qa.check(/Works best with: Fire creatures\.$/.test(homeHelper) && wholeText(qa, `${HOME}.team.helper`) && wholeText(qa, `${HOME}.team.leader`), `Home: the same, uncut (${homeHelper})`);
  qa.check(qa.lua1(`return ${HOME}.team.helper:GetBottom() >= ${HOME}.team:GetBottom() + 2`) === true, 'Home: inside the team panel');
  ctx.info.push(`long pairing: helper line ${/Affects: /.test(longHelper) ? 'kept' : 'dropped'} "Affects"`);
  qa.checkIdle('home at the end of the supplies scenario', 7000);
  qa.hoverSweep();
  qa.harvest('supplies scenario');
});

scenario('rev3polish', 'playtest 2 fixes: Bring replaces a run-out slot and every refusal reads on the button, dungeon cards warn by rule not level, named recruits, defeat tips (unused potion, owned shield)', (ctx) => {
  const qa = ctx.make({ seed: 507 });
  qa.chooseStarter('kobold');
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.bag = { minor_healing_potion = 1, frost_oil = 1 }
    p.loadout = { "minor_healing_potion", "elixir_of_the_mongoose" }; p.gold = 500
    return 1`);
  toHome(qa);
  qa.mustClickText('Supplies');
  qa.advance(100);
  // --- A slot whose supply ran out reads short text that fits, and Bring still works.
  const out = qa.lua1(`return ${HOME}.shop.slots[2].sub:GetText()`);
  qa.check(out === 'Out: click to clear', `the run-out slot reads "${out}"`);
  qa.check(qa.lua1(`local s = ${HOME}.shop.slots[2].sub; return s:GetStringWidth() <= s:GetWidth() + 0.5`) === true, 'and the text fits its slot');
  let row = shopRow(qa, 'frost_oil');
  qa.check(qa.lua1(`return ${HOME}.shop.list.cells[${row}].bring:IsOn()`) === true && qa.lua1(`return ${HOME}.shop.list.cells[${row}].bring.label:GetText()`) === 'Bring',
    'Bring is on for a supply in the bag although both slots are filled, one of them run out');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring oil over the run-out slot');
  qa.check(loadoutOf(qa) === 'minor_healing_potion,frost_oil', `Bring replaced the run-out slot (${loadoutOf(qa)})`);
  qa.check(/^Frost Oil replaces Elixir of the Mongoose, which ran out\.$/.test(shopNote(qa)) && wholeText(qa, `${HOME}.shop.note`), `the note says what happened, uncut (${shopNote(qa)})`);
  // --- Every refusal reads on the button without hovering.
  const label = (key) => { const r = shopRow(qa, key); return qa.lua1(`return ${HOME}.shop.list.cells[${r}].bring.label:GetText()`); };
  qa.check(label('minor_healing_potion') === 'Packed', `all packed: the button reads "${label('minor_healing_potion')}"`);
  const swiftRow = shopRow(qa, 'swiftness_potion');
  qa.check(qa.lua1(`return ${HOME}.shop.list.cells[${swiftRow}].bring:IsShown()`) === false, 'none in the bag: no Bring button on that row');
  qa.lua1('PuzzlesPeonsDB.profile.bag.swiftness_potion = 1; return 1');
  qa.mustClickText('Done');
  toHome(qa); qa.mustClickText('Supplies'); qa.advance(100);
  qa.check(label('swiftness_potion') === 'Slots full', `both slots stocked: the button reads "${label('swiftness_potion')}"`);
  row = shopRow(qa, 'swiftness_potion');
  qa.clickRegion(`${HOME}.shop.list.cells[${row}].bring`, 'Bring with slots full');
  qa.check(/slots are taken/.test(shopNote(qa)) && wholeText(qa, `${HOME}.shop.note`), `the click still says why, uncut (${shopNote(qa)})`);
  qa.mustClickText('Done');

  // --- Dungeon cards: the rule that beats the team comes first, the level is the second line.
  qa.lua1('PP_PROBE.setLevels(5); return 1');
  toHome(qa);
  // #69: Ragefire Chasm comes before the Deadmines, so their card may need a scroll to come on screen.
  const mines = qa.homeCell('deadmines') || 0;
  const tipM = qa.tipOf(`${HOME}.list.cells[${mines}]`);
  qa.check(/Bosses need 3-4 combos per move/.test(tipM), `the Deadmines card names the combo rule (${tipM})`);
  qa.check(!/Too low|train your team/.test(tipM) && /Recommended level 12\. Your team averages level 5\./.test(tipM), 'the level comparison stays, without "Too low: train your team"');
  qa.check(/Bosses need 3-4 combos/.test(qa.tipOf(`${HOME}.list.cells[${mines}].start`)), 'the Start tooltip repeats the rule');
  qa.unhover();

  // --- Results: recruits are named under their icon.
  qa.lua1('PP_PROBE.setLevels(14); return 1');
  showResult(qa, `r.result = "victory"; r.hp = 900; r.turns = 19
    local a = ns.Profile.recruit(p, "hogger", r.runId); a.key = "hogger"
    local b = ns.Profile.recruit(p, "edwin_vancleef", r.runId); b.key = "edwin_vancleef"
    local c = ns.Profile.recruit(p, "rhahkzor", r.runId); c.key = "rhahkzor"
    r.recruits = { a, b, c }`);
  const want = [['Hogger', 'New recruit'], ['Edwin VanCleef', 'New recruit'], ["Rhahk'Zor", 'New recruit']];
  for (let i = 1; i <= 3; i++) {
    const nm = plain(qa.lua1(`return ${RES}.recruits[${i}].name:GetText()`)), tg = plain(qa.lua1(`return ${RES}.recruits[${i}].tag:GetText()`));
    qa.check(nm === want[i - 1][0] && tg === want[i - 1][1], `recruit ${i} reads "${nm}" over "${tg}"`);
    qa.check(wholeText(qa, `${RES}.recruits[${i}].name`), `recruit ${i}: the name is not cut short`);
  }
  checkResultsFit(qa, 'victory with named recruits');
  qa.leaveResults('Continue');
  // The contract's creature is named too, and its tag does not wrap into the Lv badge.
  showResult(qa, `r.result = "victory"; r.hp = 900; r.turns = 6; r.dungeon = "elwynn"; r.floors = 4; r.floor = 4
    ns.Game.setContract(PuzzlesPeonsDB, "kobold_miner")
    local rec = ns.Profile.recruit(p, "kobold_miner", r.runId)
    r.contract = { key = "kobold_miner", progress = 3, need = 3, gained = 1, completed = true, recruit = rec }
    p.contract = nil`);
  qa.check(plain(qa.lua1(`return ${RES}.recruits[1].name:GetText()`)) === 'Kobold Miner' && plain(qa.lua1(`return ${RES}.recruits[1].tag:GetText()`)) === 'Contract', 'the contract recruit reads "Kobold Miner" over "Contract"');
  qa.check(qa.lua1(`local r = ${RES}.recruits[1]; return r.tag:GetStringWidth() <= r.tag:GetWidth() + 0.5`) === true, 'the contract tag is one line that fits the tile');
  checkResultsFit(qa, 'victory with a contract recruit');
  qa.leaveResults('Continue');

  // --- Defeat tips: an unused potion, and the shield the team owns.
  setupTeam(qa, ['young_forest_bear', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'kobold_geomancer'], 14);
  showResult(qa, `r.maxHp = 2000; r.recap.cause = "attrition"; r.recap.causeInfo = {}
    r.recap.lastHit = { enemy = "Edwin VanCleef", text = "Cutthroat", amount = 450, floor = 6, boss = true }
    r.supplies = { used = {}, returned = { "minor_healing_potion", "frost_oil" } }`);
  let tip2 = tipLine(qa);
  qa.check(/Your unused Minor Healing Potion would have kept you standing\./.test(tip2) && !/covers one bad turn/.test(tip2), `the tip names the unused potion (${tip2})`);
  checkResultsFit(qa, 'defeat (unused potion)');
  qa.leaveResults('Continue');
  showResult(qa, `r.maxHp = 2000; r.recap.cause = "bigHit"; r.recap.causeInfo = { enemy = "Edwin VanCleef", text = "Cutthroat", amount = 900, pct = 0.45 }
    r.recap.lastHit = { enemy = "Edwin VanCleef", text = "Cutthroat", amount = 900, floor = 6, boss = true }
    r.supplies = { used = {}, returned = { "minor_healing_potion" } }`);
  tip2 = tipLine(qa);
  qa.check(/press Thick Hide first: it cuts the damage you take by 40% for 3 turns\./.test(tip2), `the big-hit tip names the shield the team owns (${tip2})`);
  qa.check(!/unused Minor/.test(tip2), 'a hit bigger than the potion heals gets no potion promise');
  checkResultsFit(qa, 'defeat (bigHit with a shield)');
  qa.leaveResults('Continue');
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'kobold_geomancer'], 14);
  showResult(qa, `r.maxHp = 2000; r.recap.cause = "bigHit"; r.recap.causeInfo = { enemy = "Edwin VanCleef", text = "Cutthroat", amount = 900, pct = 0.45 }`);
  qa.check(/or use a shield skill\./.test(tipLine(qa)), `a team with no shield gets the general advice (${tipLine(qa)})`);
  qa.leaveResults('Continue');
  qa.harvest('rev3polish scenario');
});

scenario('norev3', 'a core WITHOUT Revision 3 (functions and fields removed in memory): no Supplies, no Next line, no drops line, no badge errors; results fall back', (ctx) => {
  const qa = ctx.make({ seed: 506 });
  qa.lua1(`local ns = PP_NS; local G = ns.Game
    for _, name in ipairs({ "buySupply", "setLoadout", "supplies", "useSupply", "nextGoal" }) do G[name] = nil end
    ns.Supplies, ns.SupplyOrder = nil, nil
    ns.Describe.leaderAffinity, ns.Describe.supply = nil, nil
    local options = G.contractOptions
    G.contractOptions = function(db)
      local list = options(db)
      for _, o in ipairs(list) do o.drops = nil end
      return list
    end
    for _, name in ipairs({ "submitMove", "abandonRun" }) do
      local orig = G[name]
      G[name] = function(db, ...)
        local a, b, c = orig(db, ...)
        local r = db.lastResult
        if r then
          r.medalsMissed, r.supplies = nil, nil
          if r.recap then r.recap.cause, r.recap.causeInfo = nil, nil end
        end
        return a, b, c
      end
    end
    return 1`);
  qa.chooseStarter('peon');
  qa.check(qa.lua1(`local f = ${HOME}; return not f.supplyButton:IsShown() and not f.wells[1]:IsShown() and not f.wells[2]:IsShown()`) === true, 'no Supplies button or slots without Game.buySupply');
  qa.check(qa.lua1(`return ${HOME}.next:IsShown()`) === false && qa.containing('Next: ').length === 0, 'no Next line without Game.nextGoal');
  qa.check(qa.containing('Pick a dungeon to start a run').length === 0, 'no "pick a dungeon" paragraph either (#81 took it off Home)');
  qa.check(!/Bringing/.test(qa.tipOf(`${HOME}.list.cells[${qa.homeCell('elwynn')}].start`)), 'the Start tooltip says nothing about supplies');
  checkHomeLayout(qa, 'home without Revision 3');
  qa.hoverSweep();
  // Team with a helper that reaches only itself: the shell works the wording out from the skill's own filters.
  setupTeam(qa, ['orc_peon', 'human_peasant', 'gnome_tinker', 'forsaken_gravedigger'], 12, 'p.dungeons.westfall.clears = 1; p.gold = 900');
  borrowFor(qa, 'hogger', 12);
  qa.mustClickText('Team');
  qa.advance(200);
  qa.check(/Affects: Hogger\. Works best with: Gnolls, Beasts\.$/.test(plain(qa.lua1(`return ${TEAMS}.helperLine:GetText()`))), 'the helper line still says "Works best with: Gnolls, Beasts"');
  qa.check(qa.lua1(`return ${NAV}.teamBadge:IsShown()`) === false, 'no Team badge when nothing can evolve');
  qa.hoverSweep();
  // The picker: no third line.
  toHome(qa);
  qa.mustClickText('Choose a contract');
  qa.advance(100);
  qa.check(qa.lua1(`for _, c in ipairs(${HOME}.picker.list.cells) do if c:IsVisible() and (c.drops:GetText() or "") ~= "" then return false end end return true`) === true, 'picker cards have no drops line');
  qa.check(!/drops in/.test(qa.tipOf(`${HOME}.picker.list.cells[1]`)), 'nor do their tooltips');
  qa.hoverSweep();
  qa.mustClickText('Cancel');
  // A win and a defeat: none of the Revision 3 lines, and the earlier tip.
  qa.startDungeon('elwynn');
  const r = qa.playRun({ stats: ctx.stats });
  qa.check(r.result === 'victory', `Elwynn won (${r.result})`);
  qa.lua1(`${RES}.timeline:Finish(); return 1`);
  qa.check(qa.lua1(`local f = ${RES}; local n = 0 for _, l in ipairs(f.missed) do if l:IsShown() then n = n + 1 end end return n == 0 and not f.suppliesBox:IsShown()`) === true, 'no missed-medal lines and no supplies line');
  qa.leaveResults('Continue', { watch: true });
  showResult(qa, 'r.medalsMissed, r.supplies = nil, nil; r.lostDrops = { "black_whelp" }');
  qa.check(tipLine(qa).startsWith('Tip: '), `a defeat without a cause still gets a tip (${tipLine(qa)})`);
  qa.check(qa.containing('These recruits got away. Win to keep the ones you find.').length === 1, 'and the friendlier recruits line');
  checkResultsFit(qa, 'defeat without Revision 3');
  qa.hoverSweep();
  qa.leaveResults('Continue');
  qa.check(qa.screen() === 'home', 'back on Home');
  qa.harvest('no Revision 3 core');
});

// --- Revision 4: Heroic dungeons --------------------------------------------------------------------------------
// The list shows three cards at a time: qa.homeCell wheels it until the card is on screen.
const homeCell = (qa, key) => qa.homeCell(key);
const blightOn = (qa) => qa.lua1('local r = PuzzlesPeonsDB.run; if not r then return 0 end local n = 0 for i = 1, 30 do if r.board.cells[i] == "blight" then n = n + 1 end end return n');
// A card's name row, measured: the name ends before the switch, the switch before the first medal, and
// the last medal inside the card.
function checkNameRow(qa, key, where) {
  const i = homeCell(qa, key);
  if (!qa.check(!!i, `${where}: the ${key} card is listed`)) return;
  const row = `${HOME}.list.cells[${i}]`;
  const s = qa.lua1(`local row = ${row}; local k = row:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local first, last = nil, nil
    for _, m in ipairs(row.medals) do if m:IsShown() then first = first or m; last = m end end
    return string.format("%f,%f,%f,%f,%f,%f", row.name:GetLeft() * k + row.name:GetStringWidth() * k,
      row.mode:IsShown() and row.mode:GetLeft() * k or -1, row.mode:IsShown() and row.mode:GetRight() * k or -1,
      first and first:GetLeft() * k or -1, last and last:GetRight() * k or -1, row:GetRight() * k)`);
  const [nameEnd, modeL, modeR, medalL, medalR, rowR] = s.split(',').map(Number);
  if (modeL >= 0) {
    qa.check(nameEnd <= modeL + 0.5, `${where}: the ${key} name ends before the switch (${nameEnd.toFixed(1)} <= ${modeL.toFixed(1)})`);
    qa.check(modeR <= medalL + 0.5, `${where}: the ${key} switch ends before the medals (${modeR.toFixed(1)} <= ${medalL.toFixed(1)})`);
  } else {
    qa.check(medalL < 0 || nameEnd <= medalL + 0.5, `${where}: the ${key} name ends before the medals`);
  }
  qa.check(medalR <= rowR + 0.5, `${where}: the ${key} medals stay inside the card`);
}
// The battle header: floor, dungeon / Heroic tag and turn never touch.
function checkHeader(qa, where) {
  const a = rectOf(qa, `${BS}.floorText`), b = rectOf(qa, `${BS}.zoneText`), c = rectOf(qa, `${BS}.turnText`);
  qa.check(!!a && !!b && !!c && !overlaps(a, b) && !overlaps(b, c), `${where}: the header texts do not touch`);
  const h = rectOf(qa, `${BS}.header`);
  qa.check(!!b && !!h && b.l >= h.l && b.r <= h.r, `${where}: the header's centre text is inside the header`);
}
// Abandons the run through Menu > Settings > Abandon run (the real buttons).
function abandonRun(qa) {
  if (qa.screen() === 'battle') qa.mustClickText('Menu');
  qa.advance(200);
  if (qa.screen() !== 'settings') { qa.clickText('Settings'); qa.advance(200); }
  qa.clickRegion('PP_PROBE.screens.settings.abandon', 'Abandon run');
  qa.clickTopText('Abandon'); qa.advance(600);
  qa.check(!qa.runExists(), 'the run was abandoned');
}

scenario('heroic', 'Revision 4 on the real core: Heroic locked (tooltip only) -> the Cleared medal opens the switch -> Heroic card face -> Heroic run (header, one-time hint, Blight skyfall, /reload) -> results (badge, x1.5, Heroic medal, contract) -> fourth medal on the card -> Run again -> the Deadmines fog timer -> a lost Heroic run', (ctx) => {
  const qa = ctx.make({ seed: 508 });
  qa.chooseStarter('kobold');
  if (!qa.check(qa.lua1(`local ns = PP_NS; local h = ns.Dungeons.elwynn.heroic
    return ns.Game.heroicUnlocked ~= nil and ns.Describe.modifier ~= nil and type(h) == "table" and type(h.modifier) == "table"`) === true,
    'the core has Game.heroicUnlocked, Describe.modifier and dungeon.heroic (Revision 4)')) return;
  // A team well above Elwynn's Heroic level, so the scenario does not hang on the balance of the day.
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'kobold_geomancer'], 18,
    'p.dungeons.westfall.clears = 1; p.gold = 300');
  const mod = (key) => qa.lua1(`local m = PP_NS.Dungeons.${key}.heroic.modifier; return m.key .. "|" .. m.name .. "|" .. m.text`).split('|');
  const [elwynnKey, elwynnName, elwynnText] = mod('elwynn');
  const mult = qa.lua1('return PP_NS.Util.fmtMult(PP_NS.Dungeons.elwynn.heroic.rewardMult)');

  // --- Locked: no switch, a grey fourth medal, and the unlock rule in tooltips only.
  toHome(qa);
  let e = `${HOME}.list.cells[${homeCell(qa, 'elwynn')}]`;
  qa.check(qa.lua1(`return ${e}.mode:IsShown()`) === false, 'no Normal/Heroic switch before the Cleared medal');
  qa.check(qa.lua1(`local n = 0 for _, m in ipairs(${e}.medals) do if m:IsShown() then n = n + 1 end end return n`) === 4, 'the card shows four medals');
  qa.check(qa.lua1(`local m = ${e}.medals[4].medal; return m.id == "heroic" and m.earned == false and m.locked == true`) === true, 'the fourth is the Heroic medal, not earned and locked');
  qa.check(qa.containing('Heroic unlocks').length === 0, 'nothing on the screen itself says how Heroic unlocks');
  qa.check(/Heroic unlocks with the Cleared medal\./.test(qa.tipOf(e)), `the card's tooltip says "Heroic unlocks with the Cleared medal." (${qa.tip().slice(-160)})`);
  qa.check(/Win the Heroic version\..*Heroic unlocks with the Cleared medal\./.test(qa.tipOf(`${e}.medals[4]`)), `so does the Heroic medal's tooltip (${qa.tip()})`);
  qa.unhover();
  for (const k of ['shadowfang', 'elwynn', 'westfall', 'deadmines']) checkNameRow(qa, k, 'locked');
  checkHomeLayout(qa, 'home, Heroic locked');
  qa.check(qa.lua1(`local D = PP_NS.UI.Data; local run, why = D.startRun("elwynn", true)
    return run == nil and PuzzlesPeonsDB.run == nil and D.reason(why)`) === 'Heroic is still locked. Earn this dungeon\'s Cleared medal first.',
    'asking for Heroic while it is locked starts nothing, and the refusal has a sentence');

  // --- A normal clear earns the Cleared medal, and the results say Heroic is open.
  qa.startDungeon('elwynn');
  let r = qa.playRun({ stats: ctx.stats });
  qa.check(r.result === 'victory', `Elwynn (normal) won (${r.result})`);
  // What a normal clear pays without its first-clear bonus: the Heroic run must pay this x the multiplier.
  const normalXp = qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local rw = PP_NS.Dungeons.elwynn.rewards
    return r.xp - (r.firstClear and (rw.firstClearXp or 0) or 0)`);
  qa.lua1(`${RES}.timeline:Finish(); return 1`);
  qa.check(qa.lua1(`return ${RES}.badge:IsShown()`) === false && qa.lua1(`return ${RES}.multText:IsShown()`) === false, 'a normal result has no Heroic badge and no multiplier');
  qa.check(qa.containing(`Heroic unlocked: ${elwynnName}`).length === 1, `the results say "Heroic unlocked: ${elwynnName}"`);
  checkResultsFit(qa, 'normal clear that opens Heroic');
  qa.leaveResults('Continue', { watch: true });

  // --- The switch, and the card's Heroic face.
  toHome(qa);
  e = `${HOME}.list.cells[${homeCell(qa, 'elwynn')}]`;
  qa.check(qa.lua1(`return ${e}.mode:IsShown()`) === true, 'the Elwynn card has the Normal/Heroic switch now');
  qa.check(qa.lua1(`return ${HOME}.list.cells[${homeCell(qa, 'westfall')}].mode:IsShown()`) === false, 'Westfall (no Cleared medal) has none');
  qa.check(qa.lua1(`return ${e}.face == nil and ${e}.dropLabel:IsShown() and ${e}.state:IsShown() and not ${e}.modText:IsShown()`) === true, 'the card opens on its normal face');
  for (const k of ['shadowfang', 'elwynn', 'westfall', 'deadmines']) checkNameRow(qa, k, 'Heroic open');   // Shadowfang first: reaching it scrolls the list, the others scroll it back
  // #69: with Ragefire Chasm in the list the Deadmines sit lower, so reaching them scrolls Elwynn's card off: find it again.
  e = `${HOME}.list.cells[${homeCell(qa, 'elwynn')}]`;
  qa.check(qa.tipOf(`${e}.mode.halves[1]`).startsWith('Normal'), `the Normal half has a tooltip (${qa.tip()})`);
  qa.check(qa.tipOf(`${e}.mode.halves[2]`).startsWith(`Heroic: ${elwynnName} | ${elwynnText}`), `the Heroic half names the modifier and what it does (${qa.tip()})`);
  qa.check(new RegExp(`Heroic is open: ${elwynnName}`).test(qa.tipOf(e)), 'the normal face\'s tooltip says Heroic is open');
  qa.clickRegion(`${e}.mode.halves[2]`, 'the Heroic half');
  qa.advance(100);
  qa.unhover();
  qa.check(qa.lua1(`return ${e}.face ~= nil and ${HOME}.heroicOn.elwynn == true`) === true, 'a click on Heroic turns the card to its Heroic face');
  qa.check(plain(qa.lua1(`return ${e}.info:GetText()`)).startsWith(elwynnName), `the info row leads with the modifier's name (${plain(qa.lua1(`return ${e}.info:GetText()`))})`);
  qa.check(qa.lua1(`return ${e}.info:GetStringWidth() <= 304.5`) === true, 'and fits the row');
  const recommended = qa.lua1('return PP_NS.Dungeons.elwynn.heroic.recommended');
  // Revision 6: with an unevolved leader the "Best with an evolved leader" note shares the row, which may then say "Lv 8".
  const heroicNote = qa.lua1(`return ${e}.evo:IsShown()`) === true;
  if (recommended) qa.check(new RegExp(`${heroicNote ? '' : 'Recommended '}Lv ${recommended}`).test(plain(qa.lua1(`return ${e}.info:GetText()`))), `the info row gives the Heroic level (${recommended})`);
  if (heroicNote) qa.check(rectOf(qa, `${e}.evo`).r <= rectOf(qa, e).r - 8, 'the evolved-leader note fits the row');
  else qa.note('the content names no Heroic recommended level: the card shows the enemy multipliers instead');
  qa.check(qa.lua1(`return ${e}.modText:IsVisible() and not ${e}.dropLabel:IsShown() and not ${e}.state:IsShown() and not ${e}.drops[1].icon:IsShown()`) === true, 'the modifier\'s text takes the place of the drops and the state line');
  qa.check(elwynnText.startsWith(qa.lua1(`return ${e}.modText:GetText()`)), `the text is the modifier's own (${qa.lua1(`return ${e}.modText:GetText()`)})`);
  qa.check(wholeText(qa, `${e}.modText`), 'and it is not cut short');
  qa.check(!overlaps(rectOf(qa, `${e}.modText`), rectOf(qa, `${e}.start`)), 'it stays clear of the Start button');
  qa.check(new RegExp(`^Start Elwynn Forest, Heroic \\| Begins a Heroic run.*${elwynnName}: `).test(qa.tipOf(`${e}.start`)), `the Start tooltip says it is a Heroic run (${qa.tip().slice(0, 120)})`);
  const cardTip = qa.tipOf(e);
  qa.check(cardTip.startsWith('Elwynn Forest, Heroic') && cardTip.includes(`Heroic: ${elwynnName}`) && cardTip.includes(elwynnText), 'the card\'s tooltip is the Heroic one');
  qa.check(new RegExp(`XP and gold ${mult}`).test(cardTip), `it gives the reward multiplier (${mult})`);
  qa.check(/Hogger {2}50% {2}\(boss/.test(cardTip), `and the Heroic boss chance (${(cardTip.match(/Hogger[^|]*/) || [''])[0]})`);
  qa.unhover();
  checkNameRow(qa, 'elwynn', 'Heroic face');
  checkHomeLayout(qa, 'home, Heroic face');
  qa.hoverSweep();
  // Back and forth: the normal face returns whole.
  qa.clickRegion(`${e}.mode.halves[1]`, 'the Normal half');
  qa.advance(100);
  qa.check(qa.lua1(`return ${e}.face == nil and ${e}.dropLabel:IsShown() and ${e}.state:IsShown() and not ${e}.modText:IsShown()`) === true, 'Normal brings the drops and the state line back');
  qa.clickRegion(`${e}.mode.halves[2]`, 'the Heroic half');
  qa.advance(100);
  qa.unhover();

  // --- A contract, so the results can show what a Heroic win adds to it.
  const contractKey = qa.lua1(`local G = PP_NS.Game; for _, o in ipairs(G.contractOptions(PuzzlesPeonsDB)) do
    if o.need >= 5 and not o.owned then G.setContract(PuzzlesPeonsDB, o.key); return o.key end end return nil`);
  qa.check(!!contractKey, `a 5-victory contract is set (${contractKey})`);

  // --- Start from the Heroic face: a Heroic run.
  const normalTime = qa.lua1('return PP_NS.Game.teamPreview(PuzzlesPeonsDB).moveTime');
  qa.clickRegion(`${e}.start`, 'Elwynn Heroic Start');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && qa.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.heroic == true and r.dungeon == "elwynn"') === true, 'Start on the Heroic face starts a Heroic run');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.modifier.key') === elwynnKey, `the run carries the modifier (${elwynnKey})`);
  qa.check(plain(qa.lua1(`return ${BS}.zoneText:GetText()`)).endsWith(`Heroic: ${elwynnName}`), `the header shows "Heroic: ${elwynnName}" (${plain(qa.lua1(`return ${BS}.zoneText:GetText()`))})`);
  checkHeader(qa, 'Elwynn Heroic');
  const hint = qa.lua1(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText() or ""`);
  qa.check(hint === `Heroic: ${elwynnName}. ${elwynnText}`, `the first Heroic run with this modifier opens with its hint (${hint})`);
  checkHintClear(qa, 'Heroic hint');
  qa.check(qa.lua1(`local h = ${BS}.hint; return h.text:GetStringHeight() <= h:GetHeight()`) === true, 'the hint text fits its panel');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.tutorial["heroic_${elwynnKey}"]`) === true, `profile.tutorial.heroic_${elwynnKey} is set`);
  qa.check(qa.tipOf(`${BS}.modTip`).startsWith(`Heroic: ${elwynnName} | ${elwynnText}`), `pointing at the header tag gives the full text (${qa.tip()})`);
  qa.unhover();
  qa.check(qa.lua1(`return ${BS}.view.moveTime == PP_NS.Game.moveTime(PuzzlesPeonsDB)`) === true && qa.lua1(`return ${BS}.view.moveTime`) === normalTime, 'the move timer is the core\'s (unchanged in Elwynn)');
  // /reload: still Heroic, and the hint is not spent twice.
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.heroic == true') === true, 'the run is still Heroic after /reload');
  qa.check(plain(qa.lua1(`return ${BS}.zoneText:GetText()`)).endsWith(`Heroic: ${elwynnName}`), 'and so is the header');
  qa.check(!String(qa.lua1(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText() or ""`)).startsWith('Heroic:'), 'the modifier hint does not come back');
  // Home during the run: the banner names the difficulty and the card shows the side being played.
  qa.mustClickText('Menu'); qa.advance(200);
  toHome(qa);
  qa.check(qa.containing('Continue run: Elwynn Forest, Heroic (floor').length === 1, 'the Continue banner says "Elwynn Forest, Heroic"');
  qa.check(qa.lua1(`return ${HOME}.list.cells[${homeCell(qa, 'elwynn')}].face ~= nil`) === true, 'after /reload the card of the run in progress shows its Heroic face');
  checkHomeLayout(qa, 'home, Heroic run in progress');
  qa.clickRegion(`${HOME}.continue`, 'Continue run');
  qa.advance(600);
  qa.check(qa.screen() === 'battle', `Continue goes back to the battle (${qa.screen()})`);

  // --- Play it out. Blight falls in with the rest and the board on screen always matches the run's.
  let most = 0, mismatched = 0, skyfallen = false;
  r = qa.playRun({ stats: ctx.stats, onTurn: () => {
    const n = blightOn(qa);
    if (n > most) most = n;
    if (viewBoard(qa) !== modelBoard(qa)) mismatched++;
    return null;
  } });
  qa.check(most > 0, `Blight orbs fell in during the Heroic run (up to ${most} on the board; no Elwynn enemy makes Blight)`);
  qa.check(mismatched === 0, `the board on screen matched the run's before every move (${mismatched} mismatches)`);
  if (!qa.check(r.result === 'victory', `Elwynn Heroic won by a level-18 team (${r.result}, ${r.moves} moves)`)) { qa.leaveResults('Continue'); return; }

  // --- Results: badge, multiplier, the Heroic medal, the contract.
  qa.lua1(`${RES}.timeline:Finish(); return 1`);
  qa.unhover();
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r.heroic == true') === true, 'rewards.heroic is true');
  qa.check(qa.lua1(`return ${RES}.badge:IsVisible()`) === true && qa.exact('Heroic').length >= 1, 'the banner has the Heroic badge');
  const banner = rectOf(qa, `${RES}.banner`), badge = rectOf(qa, `${RES}.badge`), dname = rectOf(qa, `${RES}.dungeon`), title = rectOf(qa, `${RES}.title`);
  qa.check(badge.l >= banner.l && badge.r <= banner.r && badge.b >= banner.b && badge.t <= banner.t, 'the badge is inside the banner');
  qa.check(!overlaps(badge, dname) && !overlaps(badge, title), 'and touches neither the dungeon\'s name nor the title');
  qa.check(Math.abs((dname.l + badge.r) / 2 - (banner.l + banner.r) / 2) <= 1.5, 'the name and the badge are centred together');
  qa.check(qa.tipOf(`${RES}.badge`).startsWith(`Heroic: ${elwynnName} | ${elwynnText}`), `the badge's tooltip explains the modifier (${qa.tip()})`);
  qa.check(qa.lua1(`return ${RES}.multText:IsVisible() and ${RES}.multText:GetText()`) === mult, `the totals row shows ${mult}`);
  qa.check(!overlaps(rectOf(qa, `${RES}.multText`), rectOf(qa, `${RES}.goldIcon`)), 'clear of the gold');
  qa.check(new RegExp(`pays ${mult} XP and gold`).test(qa.tipOf(`${RES}.multTip`)), `and its tooltip says what it is (${qa.tip()})`);
  qa.check(new RegExp(`Heroic: ${mult} XP and gold`).test(qa.tipOf(`${RES}.goldTip`)), 'the gold tooltip mentions it too');
  qa.unhover();
  const paid = qa.lua1(`local r = PuzzlesPeonsDB.lastResult
    return r.xp .. "|" .. math.floor(${normalXp} * PP_NS.Dungeons.elwynn.heroic.rewardMult)`).split('|').map(Number);
  qa.check(paid[0] === paid[1], `the XP paid is the normal run's ${normalXp} ${mult} (${paid[0]} = ${paid[1]})`);
  qa.check(qa.lua1(`return ${RES}.xpText:GetText()`) === `+${paid[0]} XP each`, `and that is the number on screen (${qa.lua1(`return ${RES}.xpText:GetText()`)})`);
  qa.check(qa.lua1('local t = {} for _, m in ipairs(PuzzlesPeonsDB.lastResult.medals) do t[#t + 1] = m.id end return table.concat(t, ",")').split(',').includes('heroic'), 'the run earned the Heroic medal');
  const chip = qa.lua1(`for i, c in ipairs(${RES}.medals) do if c:IsVisible() and c.medal and c.medal.id == "heroic" then return i end end return nil`);
  qa.check(!!chip, 'it has a chip on the results');
  if (chip) {
    qa.check(plain(qa.lua1(`return ${RES}.medals[${chip}].text:GetText()`)).startsWith('Heroic'), `"Heroic" with its gold when it fits (${plain(qa.lua1(`return ${RES}.medals[${chip}].text:GetText()`))})`);
    qa.check(/^Heroic medal \| Win the Heroic version\./.test(qa.tipOf(`${RES}.medals[${chip}]`)), `its tooltip says how it was won (${qa.tip()})`);
  }
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.medals.elwynn.heroic') === true, 'profile.medals.elwynn.heroic is set');
  const gain = qa.lua1('return PP_NS.Dungeons.elwynn.heroic.contractGain');
  if (qa.check(qa.lua1(`return ${RES}.contract:IsVisible()`) === true, 'the contract line shows')) {
    qa.check(new RegExp(`${gain} for the Heroic victory`).test(qa.tipOf(`${RES}.contract`)), `its tooltip counts ${gain} for the Heroic victory (${qa.tip()})`);
  }
  qa.check(/on Heroic again/.test(qa.tipOf(`${RES}.again`)), `"Run again" says it stays on Heroic (${qa.tip()})`);
  qa.unhover();
  checkResultsFit(qa, 'Heroic victory');
  qa.hoverSweep();

  // --- Run again: Heroic again, and no second hint for the same modifier.
  qa.leaveResults('Run again');
  qa.advance(1200);
  qa.check(qa.screen() === 'battle' && qa.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.heroic == true') === true, '"Run again" after a Heroic result starts a Heroic run');
  qa.check(!String(qa.lua1(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText() or ""`)).startsWith('Heroic:'), 'the modifier hint shows once only');
  abandonRun(qa);
  qa.check(qa.screen() === 'results' && qa.exact('RUN ABANDONED').length === 1 && qa.lua1(`return ${RES}.badge:IsVisible()`) === true, 'an abandoned Heroic run still has the badge');
  qa.lua1(`${RES}.timeline:Finish(); return 1`);
  qa.check(!overlaps(rectOf(qa, `${RES}.badge`), rectOf(qa, `${RES}.title`)), 'which stays clear of the long title');
  checkResultsFit(qa, 'abandoned Heroic run');
  qa.leaveResults('Continue');

  // --- Home: the fourth medal is lit, and the Heroic face says Replay.
  toHome(qa);
  e = `${HOME}.list.cells[${homeCell(qa, 'elwynn')}]`;
  qa.check(qa.lua1(`local m = ${e}.medals[4].medal; return m.id == "heroic" and m.earned == true`) === true, 'the Heroic medal on the card is earned');
  qa.check(/Earned\./.test(qa.tipOf(`${e}.medals[4]`)), 'and its tooltip says so');
  qa.check(qa.lua1(`return ${e}.face ~= nil and ${e}.start.label:GetText()`) === 'Replay', 'the Heroic face is still up and its button says Replay');
  qa.check(/Heroic: cleared 1 time\./.test(qa.tipOf(e)), `the tooltip counts the Heroic clear (${(qa.tip().match(/Heroic: cleared[^|]*/) || [''])[0]})`);
  qa.unhover();

  // --- The Deadmines Heroic (Cleared medal by state set-up): the fog shortens the move timer.
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.medals.deadmines = { cleared = true }; p.medals.westfall = { cleared = true }; p.dungeons.deadmines.clears = 1; return 1');
  toHome(qa);
  for (const k of ['elwynn', 'westfall', 'deadmines']) checkNameRow(qa, k, 'three switches');
  let d = `${HOME}.list.cells[${homeCell(qa, 'deadmines')}]`;
  qa.clickRegion(`${d}.mode.halves[2]`, 'the Deadmines Heroic half');
  qa.clickRegion(`${HOME}.list.cells[${homeCell(qa, 'westfall')}].mode.halves[2]`, 'the Westfall Heroic half');
  qa.advance(100);
  qa.unhover();
  for (const k of ['elwynn', 'westfall', 'deadmines']) {
    const row = `${HOME}.list.cells[${homeCell(qa, k)}]`;
    const [, name, text] = mod(k);
    qa.check(qa.lua1(`return ${row}.face ~= nil`) === true && plain(qa.lua1(`return ${row}.info:GetText()`)).startsWith(name), `${k}: the Heroic face leads with "${name}"`);
    qa.check(qa.lua1(`return ${row}.info:GetStringWidth() <= 304.5`) === true, `${k}: the info row fits`);
    qa.check(wholeText(qa, `${row}.modText`) && text.startsWith(qa.lua1(`return ${row}.modText:GetText()`)), `${k}: the modifier's text is whole (${qa.lua1(`return ${row}.modText:GetText()`)})`);
    checkNameRow(qa, k, 'three Heroic faces');
  }
  checkHomeLayout(qa, 'home, three Heroic faces');
  qa.hoverSweep();
  // Forced (content changed in memory): a text too long for two lines gives its first sentence, whole; and
  // a name too long for the row shrinks the medals instead of running under the switch.
  qa.lua1(`local d = PP_NS.Dungeons.westfall; PP_KEEP = { d.heroic.modifier.text, d.name }
    d.heroic.modifier.text = "Enemies act a turn sooner. " .. string.rep("They do not wait for you to line up a second and a third combo. ", 3)
    d.name = "The Deadmines II"
    ${HOME}:Refresh(); return 1`);
  const w = `${HOME}.list.cells[${homeCell(qa, 'westfall')}]`;
  qa.check(qa.lua1(`return ${w}.modText:GetText()`) === 'Enemies act a turn sooner.', `a long modifier text shows its first sentence (${qa.lua1(`return ${w}.modText:GetText()`)})`);
  qa.check(wholeText(qa, `${w}.modText`), 'and that sentence is whole');
  qa.check(/They do not wait for you/.test(qa.tipOf(w)), 'the tooltip still has all of it');
  qa.unhover();
  // #69: find Elwynn first (it may scroll the list), then Westfall below it, so both rows are on screen at once.
  const eRow = homeCell(qa, 'elwynn'), wRow = homeCell(qa, 'westfall');
  qa.check(qa.lua1(`return ${HOME}.list.cells[${wRow}].medals[1]:GetWidth() < ${HOME}.list.cells[${eRow}].medals[1]:GetWidth()`) === true, 'a long dungeon name makes the medals smaller');
  qa.check(qa.lua1(`return ${w}.name:GetStringWidth() <= ${w}.name:GetWidth() + 0.5`) === true, 'so the name is not cut short');
  checkNameRow(qa, 'westfall', 'long name');
  qa.lua1(`local d = PP_NS.Dungeons.westfall; d.heroic.modifier.text, d.name = PP_KEEP[1], PP_KEEP[2]; PP_KEEP = nil; ${HOME}:Refresh(); return 1`);
  const [fogKey, fogName, fogText] = mod('deadmines');
  const seconds = qa.lua1('return PP_NS.Dungeons.deadmines.heroic.modifier.seconds') || 0;
  d = `${HOME}.list.cells[${homeCell(qa, 'deadmines')}]`;
  qa.clickRegion(`${d}.start`, 'Deadmines Heroic Start');
  qa.advance(1500);
  if (qa.check(qa.screen() === 'battle' && qa.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.heroic == true and r.dungeon == "deadmines"') === true, 'the Deadmines Heroic run started')) {
    qa.check(plain(qa.lua1(`return ${BS}.zoneText:GetText()`)).endsWith(`Heroic: ${fogName}`), `the header shows "Heroic: ${fogName}" (${plain(qa.lua1(`return ${BS}.zoneText:GetText()`))})`);
    checkHeader(qa, 'Deadmines Heroic');
    const fogHint = qa.lua1(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText() or ""`);
    qa.check(fogHint === `Heroic: ${fogName}. ${fogText}`, `a new modifier gets its own hint (${fogHint})`);
    checkHintClear(qa, 'fog hint');
    qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.tutorial["heroic_${fogKey}"]`) === true, `profile.tutorial.heroic_${fogKey} is set`);
    const t = qa.lua1(`return ${BS}.view.moveTime`);
    qa.check(t === qa.lua1('return PP_NS.Game.moveTime(PuzzlesPeonsDB)'), `the move timer is the core's (${t} s)`);
    qa.check(seconds > 0 && Math.abs(t - (normalTime - seconds)) < 1e-6, `and the fog makes it ${seconds} s shorter than normal (${normalTime} s -> ${t} s)`);
    // A move under the fog: the timer bar runs on the shorter time, and the move still commits.
    exactDrag(qa, PATHS[0], 'a move in the fog');
    abandonRun(qa);
    qa.leaveResults('Continue');
  }

  // --- A lost Heroic run (fixture in the core's shape): the Heroic medal is still to earn.
  showResult(qa, `r.heroic = true; r.medalsMissed = {
    { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 14, met = false },
    { id = "heroic", name = "Heroic", desc = "Win the Heroic version", met = false } }`);
  qa.check(qa.exact('DEFEAT').length === 1 && qa.lua1(`return ${RES}.badge:IsVisible()`) === true, 'a lost Heroic run has the badge');
  qa.check(qa.containing('Heroic: win the Heroic version').length === 1, 'and lists the Heroic medal as still to earn');
  qa.check(qa.lua1(`return ${RES}.multText:IsVisible()`) === true, 'what it paid is still marked with the multiplier');
  const missedTip = qa.lua1(`for i, l in ipairs(${RES}.missed) do if l:IsVisible() and l.list and l.list[1].id == "heroic" then return i end end return nil`);
  if (qa.check(!!missedTip, 'the Heroic line is its own line')) {
    qa.check(/^Heroic medal \| Win the Heroic version\. \| \+500 gold/.test(qa.tipOf(`${RES}.missed[${missedTip}]`)), `its tooltip gives the medal's gold (${qa.tip()})`);
  }
  qa.unhover();
  checkResultsFit(qa, 'Heroic defeat');
  qa.hoverSweep();
  qa.leaveResults('Continue');
  // The same fixture as a normal run: the Heroic medal is not listed.
  showResult(qa, `r.medalsMissed = {
    { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 14, met = false },
    { id = "heroic", name = "Heroic", desc = "Win the Heroic version", met = false } }`);
  qa.check(qa.lua1(`return ${RES}.badge:IsShown()`) === false && qa.containing('Heroic: win the Heroic version').length === 0, 'a normal result never lists the Heroic medal or shows the badge');
  qa.leaveResults('Continue');
  qa.check(qa.screen() === 'home', 'back on Home');
  qa.checkIdle('home idle after the Heroic scenario');
  qa.harvest('heroic scenario');
});

scenario('noheroic', 'a core WITHOUT Revision 4 (Game.heroicUnlocked, Describe.modifier and dungeon.heroic removed in memory): no switch, three medals, no tag, badge or hint, nothing errors', (ctx) => {
  const qa = ctx.make({ seed: 509 });
  qa.lua1(`local ns = PP_NS
    ns.Game.heroicUnlocked = nil
    ns.Describe.modifier, ns.Describe.heroic = nil, nil
    for _, d in pairs(ns.Dungeons) do if type(d) == "table" then d.heroic = nil end end
    return 1`);
  qa.chooseStarter('murloc');
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'kobold_geomancer'], 14);
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.medals = { elwynn = { cleared = true } }; p.dungeons.elwynn.clears = 1; return 1');
  toHome(qa);
  const e = `${HOME}.list.cells[${homeCell(qa, 'elwynn')}]`;
  qa.check(qa.lua1(`return ${e}.mode:IsShown()`) === false, 'no Normal/Heroic switch without the core\'s Heroic');
  qa.check(qa.lua1(`local n = 0 for _, m in ipairs(${e}.medals) do if m:IsShown() then n = n + 1 end end return n`) === 3, 'three medals, as before');
  qa.check(!/Heroic/.test(qa.tipOf(e)), 'the card\'s tooltip says nothing about Heroic');
  qa.unhover();
  qa.check(qa.containing('Heroic').length === 0, 'the word Heroic is nowhere on Home');
  for (const k of ['elwynn', 'westfall', 'deadmines']) checkNameRow(qa, k, 'no Heroic');
  checkHomeLayout(qa, 'home without Revision 4');
  qa.hoverSweep();
  // A switch state left over from a build that had Heroic must not start anything special.
  qa.lua1(`${HOME}.heroicOn.elwynn = true; ${HOME}:Refresh(); return 1`);
  qa.check(qa.lua1(`return ${e}.face == nil`) === true, 'a stale Heroic choice shows the normal face');
  qa.startDungeon('elwynn');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.heroic == nil') === true, 'the run is a normal one');
  qa.check(plain(qa.lua1(`return ${BS}.zoneText:GetText()`)) === 'Elwynn Forest' && qa.lua1(`return ${BS}.modTip:IsShown()`) === false, 'the header is the dungeon\'s name only');
  const r = qa.playRun({ stats: ctx.stats });
  qa.check(r.result === 'victory', `Elwynn won (${r.result})`);
  qa.lua1(`${RES}.timeline:Finish(); return 1`);
  qa.check(qa.lua1(`return ${RES}.badge:IsShown() or ${RES}.multText:IsShown()`) === false && qa.containing('Heroic').length === 0, 'the results have no badge, no multiplier and no Heroic line');
  checkResultsFit(qa, 'victory without Revision 4');
  qa.leaveResults('Continue', { watch: true });
  // A Heroic result left in the save by a build that had it: shown as a plain result.
  showResult(qa, 'r.heroic = true; r.medals = { { id = "heroic", name = "Heroic", gold = 150, dungeon = "deadmines", heroic = true } }');
  qa.check(qa.lua1(`return ${RES}.badge:IsShown() or ${RES}.multText:IsShown()`) === false, 'a leftover Heroic result shows without the badge');
  qa.hoverSweep();
  qa.leaveResults('Continue');
  qa.check(qa.screen() === 'home', 'back on Home');
  qa.harvest('no Revision 4 core');
});

// --- Revision 5: Shadowfang Keep --------------------------------------------------------------------------------
// The "N more" tabs on the dungeon list's edges must not cover a card's name, lines or buttons.
function checkTabsClear(qa, where) {
  for (const t of [1, 2]) {
    const tab = rectOf(qa, `${HOME}.list.more[${t}]`);
    if (!tab) continue;
    for (let i = 1; i <= 3; i++) {
      for (const part of ['name', 'info', 'state', 'start', 'mode', 'modText']) {
        qa.check(!overlaps(tab, rectOf(qa, `${HOME}.list.cells[${i}].${part}`)), `${where}: tab ${t} does not cover card ${i}'s ${part}`);
      }
    }
    qa.check(!overlaps(tab, rectOf(qa, `${HOME}.contract.title`)) && !overlaps(tab, rectOf(qa, `${HOME}.header`)), `${where}: tab ${t} stays clear of the texts around the list`);
  }
}

scenario('shadowfang', 'Revision 5 on the real core: Home with four dungeons (wheel, "N more" tabs, the locked card and its unlock rule, where the list opens) -> Shadowfang Keep through the real UI with an evolved leader and a helper (the curse, the veil and its tagged heal, Shadow Port: plate, ghost, no target marks, click clears, refused skill, attacks pass by) -> Blood Moon (Heroic face, header, hint, enrage marks)', (ctx) => {
  const qa = ctx.make({ seed: 909 });
  qa.chooseStarter('kobold');
  if (!qa.check(qa.lua1('return PP_NS.Dungeons.shadowfang ~= nil and PP_NS.Combat.targetable ~= nil and PP_NS.Combat.healOrbMult ~= nil') === true,
    'the core has Shadowfang Keep (Revision 5)')) return;
  const pres = (k) => qa.coverage().pres[k] || 0;
  const L = `${HOME}.list`;
  const onScreen = (key) => qa.lua1(`for _, c in ipairs(${L}.cells) do if c:IsVisible() and c.key == "${key}" then return true end end return false`) === true;
  // An evolved leader (the Candlekeeper) and a helper (Hogger, whose Savage Rend only hits), at their level caps.
  // Shadowfang starts locked, as on a save that has not cleared the Deadmines.
  setupTeam(qa, ['kobold_candlekeeper', 'kobold_tunneler', 'riverpaw_mystic', 'kobold_laborer', 'hogger'], 20,
    'PP_PROBE.setLevels(99); p.dungeons.shadowfang = nil; p.dungeons.blackfathom = nil; p.dungeons.gnomeregan = nil; p.dungeons.deadmines.clears = 0; PP_PROBE.clearStages("shadowfang")');

  // --- Home: six dungeons (Blackfathom Deeps and Gnomeregan follow Shadowfang), three cards on screen.
  const nItems = qa.lua1('return #PP_NS.DungeonOrder');
  toHome(qa);
  qa.check(qa.lua1(`return #${L}.items`) === nItems && qa.lua1(`local n = 0 for _, c in ipairs(${L}.cells) do if c:IsVisible() then n = n + 1 end end return n`) === 3,
    `the list holds every dungeon (${nItems}) and shows three cards`);
  // #69: Ragefire Chasm sits before the Deadmines, so the list opens one row down, on the Deadmines (the "Next:" dungeon);
  // the checks below follow the list's own offset instead of assuming the top.
  const o0 = qa.lua1(`return ${L}.offset`);
  qa.check(onScreen('deadmines') && !onScreen('shadowfang'), `with Shadowfang locked the list opens on the Deadmines, the next step (offset ${o0})`);
  // #85, #86: with fifteen or more dungeons the tabs may drop the word "more" when both do not fit beside the title (Home/List.lua).
  const tabIs = (i, n) => [`${n} more`, `${n}`].includes(qa.lua1(`return ${L}.more[${i}]:IsVisible() and ${L}.more[${i}].label:GetText()`));
  qa.check(tabIs(2, nItems - 3 - o0) && qa.lua1(`return ${L}.more[1]:IsVisible()`) === (o0 > 0),
    `a "${nItems - 3 - o0} more" tab sits on the bottom edge${o0 > 0 ? ` and a "${o0} more" one on the top` : ', none on the top'}`);
  qa.check(qa.lua1(`return ${L}.track:IsVisible()`) === true, 'the scroll rail shows');
  let tip = qa.tipOf(`${L}.more[2]`);
  qa.check(/^More dungeons below \| Shadowfang Keep: locked\. Clear The Deadmines first\./.test(tip) && /Gnomeregan: locked\. Clear Razorfen Kraul first\./.test(tip),
    `the tab's tooltip names the hidden dungeons and their locks (${tip})`);
  qa.unhover();
  checkTabsClear(qa, 'list at the top');
  checkHomeLayout(qa, 'home, four dungeons');
  // One notch of the wheel: the locked card, with its unlock rule and a dead Start button.
  qa.wheel(L, -1); qa.unhover();
  qa.check(qa.lua1(`return ${L}.offset`) === o0 + 1 && onScreen('shadowfang'), 'one wheel notch brings Shadowfang Keep on screen');
  qa.check(tabIs(1, o0 + 1) && tabIs(2, nItems - 4 - o0),
    'a tab on each edge once the list has moved');
  checkTabsClear(qa, 'list scrolled');
  let sf = `${L}.cells[${homeCell(qa, 'shadowfang')}]`;
  qa.check(plain(qa.lua1(`return ${sf}.state:GetText()`)) === 'Locked: clear The Deadmines first', `the locked card says how it unlocks (${plain(qa.lua1(`return ${sf}.state:GetText()`))})`);
  qa.check(qa.lua1(`return ${sf}.start.label:GetText()`) === 'Locked' && qa.lua1(`return ${sf}.start:IsOn()`) === false, 'its button reads Locked and is off');
  qa.clickRegion(`${sf}.start`, 'the Locked button');
  qa.check(!qa.runExists() && qa.screen() === 'home', 'a click on it starts nothing');
  // #81: a locked card shows no drops and no medals; they arrive with the dungeon (checked below once it opens).
  qa.check(qa.lua1(`local n = 0 for _, d in ipairs(${sf}.drops) do if d.text:IsVisible() then n = n + 1 end end
    for _, m in ipairs(${sf}.medals) do if m:IsVisible() then n = n + 1 end end return n`) === 0 && !qa.lua1(`return ${sf}.dropMore:IsVisible()`),
    'the locked card shows no drops and no medals');
  checkNameRow(qa, 'shadowfang', 'locked Shadowfang');
  tip = qa.tipOf(sf);
  qa.check(/^Shadowfang Keep \|/.test(tip) && /6 floors, ending in a boss\./.test(tip), `the locked card still has its tooltip (${tip.slice(0, 120)})`);
  qa.unhover();
  qa.clickRegion(`${L}.more[1]`, 'the top tab'); qa.unhover();
  qa.check(qa.lua1(`return ${L}.offset`) === o0, 'a click on the top tab scrolls back up a row');
  qa.hoverSweep();

  // --- Shadowfang opens (state set-up, as a Deadmines clear does): the list opens on it, then stays put.
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.dungeons.deadmines.clears = 1; p.dungeons.shadowfang = { unlocked = true, clears = 0 }; PP_PROBE.clearStages("shadowfang"); return 1');
  toHome(qa);
  qa.check(onScreen('shadowfang'), 'once Shadowfang is open, Home opens with its card on screen');
  sf = `${L}.cells[${homeCell(qa, 'shadowfang')}]`;
  const startL = rectOf(qa, `${sf}.start`).l;
  qa.check(qa.lua1(`local n = 0 for _, d in ipairs(${sf}.drops) do if d.text:IsVisible() then n = n + 1 end end return n`) === 3 && qa.lua1(`return ${sf}.dropMore:IsVisible() and ${sf}.dropMore:GetText()`) === '+1',
    'open, four recruits show as three and "+1"');
  for (let i = 1; i <= 3; i++) qa.check(rectOf(qa, `${sf}.drops[${i}].text`).r <= startL + 0.5, `drop ${i} ends before the button`);
  qa.check(rectOf(qa, `${sf}.dropMore`).r <= startL + 0.5, 'and so does the "+1"');
  qa.wheel(L, 1); qa.unhover();
  const left = qa.lua1(`return ${L}.offset`);
  qa.mustClickText('Team'); qa.advance(200);
  toHome(qa);
  qa.check(qa.lua1(`return ${L}.offset`) === left, `after that the list stays where the player left it (${left})`);
  sf = `${L}.cells[${homeCell(qa, 'shadowfang')}]`;
  tip = qa.tipOf(sf);
  qa.check(/Curse of the Worgen turns Heal orbs to Shadow/.test(tip) && /Recommended level 18\./.test(tip), `the card's tooltip has the dungeon's rule and level (${tip.slice(0, 200)})`);
  qa.check(/First clear trophy: Arugal's Gnarled Staff \(evolves Wolf Master Nandos\)\. \|/.test(tip), `it names the trophy and what it evolves (${(tip.match(/First clear trophy[^|]*/) || [''])[0]})`);
  qa.check(qa.lua1('local D = PP_NS.UI.Data; return D.itemUse("vancleef_bandana") == "Evolves Orc Peon" and D.itemUse("arugal_staff") == "Evolves Wolf Master Nandos"') === true,
    'each trophy names the creature it evolves');
  qa.check(/pack a Minor Healing Potion, or bring Shadowfang Darksoul/.test(tip), 'the card says what to bring (Revision 6)');
  qa.check(/pack a Minor Healing Potion, or bring Shadowfang Darksoul/.test(qa.tipOf(`${sf}.start`)), 'and so does the Start tooltip');
  qa.unhover();
  qa.check(qa.lua1(`return ${sf}.evo:IsShown()`) === false, 'an evolved leader gets no "Best with an evolved leader" note');
  qa.check(/Curse of the Worgen turns Heal orbs to Shadow/.test(qa.tipOf(`${sf}.start`)), 'the Start tooltip repeats the rule');
  qa.unhover();
  qa.check(qa.lua1(`return ${sf}.icon:GetTexture() ~= nil and ${sf}.icon:GetTexture() ~= ""`) === true, 'the card has an icon');
  checkNameRow(qa, 'shadowfang', 'Shadowfang open');

  // --- The run, through the real UI, with a borrowed Hogger in slot 6 (the team's own Hogger is its fifth member, #62).
  borrowFor(qa, 'hogger', qa.lua1('return PuzzlesPeonsDB.profile.collection[PP_PROBE.uidOf("hogger")].level'));
  if (!qa.startDungeon('shadowfang')) return;
  qa.check(teamShape(qa) === '6:kobold_candlekeeper,kobold_tunneler,riverpaw_mystic,kobold_laborer,hogger,hogger*', `evolved leader and helper in the run (${teamShape(qa)})`);
  qa.check(qa.lua1(`local r, g, b = ${BS}.stageBg:GetVertexColor(); return string.format("%.2f,%.2f,%.2f", r, g, b)`) === '0.36,0.48,0.62', 'the stage has the Shadowfang tint');
  qa.check(plain(qa.lua1(`return ${BS}.zoneText:GetText()`)) === 'Shadowfang Keep', 'the header names the dungeon');
  qa.advance(600);
  if (qa.check(qa.lua1(`return ${BS}.hintKey`) === 'shadowfang', `the first floor's hint says what helps (${qa.lua1(`return ${BS}.hintKey`)})`)) {
    qa.check(qa.containing('Healing potions heal in full, and Shadowfang Darksoul').length > 0, 'and names potions and the Darksoul');
    checkHintClear(qa, 'Shadowfang hint');
  }
  const state = () => {
    const s = qa.lua1(`local run = PuzzlesPeonsDB.run; if not run then return "0|0|0|0|0" end
      local ph, cv, vs = 0, 0, 0
      for i, e in ipairs(run.enemies) do
        if not e.dead and e.status and e.status.phased then ph = i end
        if not e.dead and e.intent and e.intent.action == "convert" then cv = i end
        if not e.dead and e.intent and e.intent.action == "veil" and e.cd <= 1 then vs = i end
      end
      return run.floor .. "|" .. ph .. "|" .. cv .. "|" .. (run.status.veil and run.status.veil.turns or 0) .. "|" .. ((run.hp * 2 > run.maxHp) and 1 or 0) .. "|" .. vs`);
    const [floor, phased, curse, veil, healthy, veilSoon] = s.split('|').map(Number);
    return { floor, phased, curse, veil, healthy, veilSoon };
  };
  // Makes a move and watches its presentation: true when `cond` (a Lua expression) held while it was still playing,
  // which is what the event log put on screen (the sync after the presentation would show it regardless).
  const moveAndWatch = (cells, cond) => {
    qa.drag(cells);
    let held = false;
    for (let t = 0; t < 12000 && qa.battleBusy(); t += 50) {
      qa.advance(50);
      if (qa.lua1(`return ${BS}.busy == true and (${cond})`) === true) held = true;
    }
    qa.settle();
    return held;
  };
  const viewHeal = () => qa.lua1(`local c = ${BS}.view:GetCells(); local n = 0 for i = 1, 30 do if c[i] == "heal" then n = n + 1 end end return n`);
  const seen = { curseIntent: false, curse: false, veilCast: false, veil: false, targeted: false, port: false, portCast: null };
  const r = qa.playRun({
    stats: ctx.stats, maxMoves: 200,
    onTurn: () => {
      const s = state();
      // The curse: its intent line and hint, then (weak moves while the team is healthy) the board when it lands.
      if (s.curse && !seen.curseIntent) {
        seen.curseIntent = true;
        const slot = `${BS}.slots[${s.curse}]`;
        const line = qa.lua1(`return ${slot}.intentText:GetText()`);
        qa.check(/^Curse of the Worgen: (every Heal orb turns Shadow|Heal to Shadow)$/.test(line), `the curse's intent line says what it does (${line})`);
        qa.check(wholeText(qa, `${slot}.intentText`), 'and fits its two rows');
        qa.check(/Curse of the Worgen: every Heal orb turns Shadow/.test(qa.tipOf(slot)), 'the enemy tooltip has the whole sentence');
        qa.unhover();
        if (qa.check(qa.lua1(`return ${BS}.hintKey`) === 'curse', `the one-time curse hint shows (${qa.lua1(`return ${BS}.hintKey`)})`)) checkHintClear(qa, 'curse hint');
      }
      if (s.curse && !seen.curse && s.healthy) {
        const before = pres('enemyAction:convert');
        qa.drag(qa.plan({ weak: true })); qa.settle();
        if (pres('enemyAction:convert') > before) {
          seen.curse = true;
          qa.check(viewHeal() === 0 && viewBoard(qa) === modelBoard(qa), `after the curse no Heal orb is left on the board (${viewHeal()})`);
        }
        return 'moved';
      }
      // The move the veil is cast on: the chip comes from the enemyAction event, while the log still plays.
      if (s.veilSoon && !s.veil && !seen.veilCast) {
        seen.veilCast = true;
        const line = qa.lua1(`return ${BS}.slots[${s.veilSoon}].intentText:GetText()`);
        qa.check(/^Veil of Shadow: (Heal orbs heal 50% less, 2 turns|Heal -50%)$/.test(line) && wholeText(qa, `${BS}.slots[${s.veilSoon}].intentText`), `the veil's intent line fits its two rows (${line})`);
        const early = moveAndWatch(qa.plan(), `(function() for _, c in ipairs(${BS}.debuffChips.chips) do if c:IsVisible() and c.text:GetText() == "Veiled 2" then return true end end return false end)()`);
        qa.check(early, 'the Veiled chip appears as the veil is cast, before the presentation ends');
        return 'moved';
      }
      // The veil: chip, tooltip, hint, and a Heal match (orbs placed by state set-up) whose number is tagged.
      if (s.veil && !seen.veil) {
        seen.veil = true;
        qa.check(qa.exact(`Veiled ${s.veil}`).length === 1, `the team HP bar has a "Veiled ${s.veil}" chip`);
        qa.check(/Veiled: Heal orbs heal 50% less/.test(qa.tipOf(`${BS}.hp`)), `the team tooltip explains it (${qa.tip()})`);
        qa.unhover();
        if (qa.check(qa.lua1(`return ${BS}.hintKey`) === 'veil', `the one-time veil hint shows (${qa.lua1(`return ${BS}.hintKey`)})`)) checkHintClear(qa, 'veil hint');
        qa.lua1(`local run = PuzzlesPeonsDB.run; run.hp = math.floor(run.maxHp * 0.6)
          run.board.cells[25], run.board.cells[26], run.board.cells[27] = "heal", "heal", "heal"
          PP_NS.Screens.battle._sync(false); return 1`);
        const heals = pres('heal');
        qa.drag([1, 2]);
        let tagged = false;
        for (let t = 0; t < 12000 && qa.battleBusy(); t += 50) { qa.advance(50); if (qa.containing('VEILED -50%').length) tagged = true; }
        qa.settle();
        qa.check(pres('heal') > heals && tagged, 'a Heal match under the veil shows its number tagged "VEILED -50%"');
        return 'moved';
      }
      // Shadow Port: Arugal (the middle enemy) is targeted first, then the team waits for him to port.
      if (s.floor === 6 && !seen.port) {
        const A = `${BS}.slots[2]`;
        if (!s.phased) {
          // Until he ports the team fights his voidwalkers (so he lives to cast it). On the move he ports, he
          // is the target: the port lands at the end of that move.
          const [porting, adds, target] = qa.lua1(`local run = PuzzlesPeonsDB.run; local e = run.enemies[2]; local adds = 0
            for i, x in ipairs(run.enemies) do if i ~= 2 and not x.dead then adds = i end end
            return ((e.intent and e.intent.action == "phase" and e.cd <= 1) and 1 or 0) .. "|" .. adds .. "|" .. tostring(run.target)`).split('|');
          if (porting === '1') {
            seen.targeted = true;
            qa.check(qa.lua1('return PuzzlesPeonsDB.run.enemies[2].key') === 'archmage_arugal', 'Arugal stands between his voidwalkers');
            qa.check(/^Shadow Port: (can't be hit, 1 turn|out of reach)$/.test(qa.lua1(`return ${A}.intentText:GetText()`)) && wholeText(qa, `${A}.intentText`),
              `the Shadow Port intent line fits its two rows (${qa.lua1(`return ${A}.intentText:GetText()`)})`);
            if (target !== '2') qa.clickRegion(A, 'Arugal');
            qa.check(qa.lua1('return PuzzlesPeonsDB.run.target') === 2 && qa.lua1(`return ${A}.targetRing:IsVisible() and ${A}.targetMark:IsVisible()`) === true, 'Arugal is targeted and marked');
          } else if (adds !== '0' && target === '2') {
            qa.clickRegion(`${BS}.slots[${adds}]`, 'a voidwalker');
          }
          qa.useReadyActives(ctx.stats);
          if (!qa.runExists() || state().floor !== 6) return 'moved';
          // With the voidwalkers gone, weak moves keep him alive until the port. The porting move only heals: with
          // awakenings (#5) the team can bring him to a sliver first, and Thundershock follows the port.
          const cells = qa.plan(porting === '1' ? { healOnly: true } : { weak: adds === '0' && s.healthy === 1 });
          if (porting === '1') {
            // The plate and the ghost come from the enemyAction event, while the log still plays.
            seen.portCast = moveAndWatch(cells, `${A}.phasePlate:IsVisible() and ${A}.model.portrait:GetAlpha() < 0.5`);
          } else {
            qa.drag(cells); qa.settle();
          }
          return 'moved';
        }
        qa.check(seen.targeted, 'Arugal was targeted on the move he ported');
        qa.check(qa.lua1('return PuzzlesPeonsDB.run.target') === 2, 'the core keeps him as the chosen target while he is away');
        seen.port = true;
        qa.check(s.phased === 2, `Arugal is the one out of reach (enemy ${s.phased})`);
        qa.check(qa.lua1(`local p = ${A}.phasePlate; return p:IsVisible() and p.line1:GetText() .. "|" .. p.line2:GetText()`) === 'Out of reach|for 1 turn', 'his plate reads "Out of reach / for 1 turn"');
        qa.check(seen.portCast === true, 'the plate and the ghost appeared as the port was cast, before the presentation ended');
        qa.check(qa.lua1(`return ${A}.ghostShown == true and ${A}.model.portrait:GetAlpha() < 0.5`) === true, `his model is ghosted (alpha ${qa.lua1(`return ${A}.model.portrait:GetAlpha()`)})`);
        qa.check(qa.lua1(`return ${A}.targetRing:IsVisible() or ${A}.targetMark:IsVisible()`) === false, 'he shows no target ring or mark');
        qa.check(qa.lua1(`return ${A}.badge:IsVisible() and ${A}.intentText:IsVisible() and ${A}.hp:IsVisible()`) === true, 'his countdown, intent and HP bar stay');
        if (qa.check(qa.lua1(`return ${BS}.hintKey`) === 'phased', `the one-time Shadow Port hint shows (${qa.lua1(`return ${BS}.hintKey`)})`)) checkHintClear(qa, 'Shadow Port hint');
        const t = qa.tipOf(A);
        qa.check(/Out of reach: can't be hit \(1 turn\)/.test(t) && /It can't be targeted until it comes back\./.test(t), `his tooltip says so (${t})`);
        qa.unhover();
        // A click on him clears the target and says why.
        qa.clickRegion(A, 'Arugal, out of reach');
        qa.check(qa.lua1('return PuzzlesPeonsDB.run.target') == null && qa.lua1(`return ${BS}.vm.target`) == null, 'a click on him clears the target');
        qa.check(qa.exact('Out of reach').length === 1, 'and "Out of reach" shows once (on his plate), not again over it');
        qa.advance(1500);
        qa.clickRegion(A, 'Arugal again');
        qa.check(qa.lua1('return PuzzlesPeonsDB.run.target') == null && qa.lua1(`return ${BS}.vm.target`) == null
          && qa.lua1(`return ${A}.targetRing:IsVisible() or ${A}.targetMark:IsVisible()`) === false, 'a second click does not target him either');
        qa.advance(1500);
        // Every living enemy out of reach (state set-up): a skill that only hits is refused and stays READY.
        qa.lua1(`local run = PuzzlesPeonsDB.run; PP_KEEP = {}
          for i, e in ipairs(run.enemies) do
            if PP_NS.Combat.targetable(e) then PP_KEEP[#PP_KEEP + 1] = i; e.status = e.status or {}; e.status.phased = { turns = 1 } end
          end
          for _, m in ipairs(run.team) do if m.active == "savage_rend" then m.cd = 0; m.bound = 0 end end
          PP_NS.Screens.battle._sync(false); return 1`);
        const refused = qa.refusedActives();
        // #62: the team's own Hogger and the borrowed one both have it.
        const rends = refused.filter((k) => qa.lua1(`return PuzzlesPeonsDB.run.team[${k}].active`) === 'savage_rend');
        if (qa.check(refused.length >= 1 && rends.length === refused.length, `Savage Rend is the only skill the core would refuse (${refused})`)) {
          const used = qa.lua1('return PP_PROBE.actives');
          qa.clickRegion(`${BS}.cards[${refused[0]}]`, 'the Savage Rend card');
          qa.check(qa.lua1('return PP_PROBE.actives') === used && qa.lua1(`return PuzzlesPeonsDB.run.team[${refused[0]}].cd`) === 0, 'the click spends nothing: the skill is still ready');
          qa.check(qa.exact('No enemy can be hit right now.').length === 1, 'and the reason shows over the card');
          qa.check(qa.lua1(`return ${BS}.cards[${refused[0]}].ready:IsVisible()`) === true, 'which still says READY');
          qa.advance(2000);
        }
        qa.lua1(`local run = PuzzlesPeonsDB.run
          for _, i in ipairs(PP_KEEP) do run.enemies[i].status.phased = nil end
          for _, m in ipairs(run.team) do if m.active == "savage_rend" then m.cd = 3 end end
          run.board.cells[28], run.board.cells[29], run.board.cells[30] = "fire", "fire", "fire"
          -- State set-up: Thundershock follows the port. A team that brought him to a sliver before he ported
          -- (awakenings, #5) can be too low for it; the rest of the run is about the UI, the sim covers balance.
          local need = 0
          for _, e in ipairs(run.enemies) do
            if not e.dead and e.cd <= 1 and e.intent and e.intent.action == "attack" then need = need + PP_NS.Combat.intentDamage(run, e.intent) end
          end
          if need >= run.hp then run.hp = run.maxHp end
          PP_KEEP = nil; PP_NS.Screens.battle._sync(false); return 1`);
        // A move with a Fire match (orbs placed by state set-up): the attacks pass him by, then he is back.
        const hp = qa.lua1('return PuzzlesPeonsDB.run.enemies[2].hp');
        const ticks = pres('statusTick:phased');
        qa.drag([1, 2]);
        let cue = false;
        for (let t2 = 0; t2 < 12000 && qa.battleBusy(); t2 += 50) {
          qa.advance(50);
          if (qa.lua1(`local rs = ${BS}.ruleShown; return rs ~= nil and rs.p2 == true`) === true) cue = true;
        }
        qa.settle();
        qa.check(cue, 'the move shows "Out of reach" over him as the attacks fly past');
        if (qa.runExists()) {
          qa.check(qa.lua1('return PuzzlesPeonsDB.run.enemies[2].hp') >= hp, 'no attack touched him');
          qa.check(pres('statusTick:phased') > ticks, 'his return was presented');
          qa.check(qa.lua1(`return ${A}.phasePlate:IsVisible()`) === false && qa.lua1(`return ${A}.ghostShown == false and ${A}.model.portrait:GetAlpha() > 0.99`) === true, 'after that move the plate is gone and the model is solid again');
        }
        return 'moved';
      }
      return null;
    },
  });
  ctx.info.push(`Shadowfang ${r.result} in ${r.moves} moves`);
  qa.check(seen.curse, 'the curse landed during the run');
  qa.check(seen.veil, 'the veil landed during the run');
  qa.check(seen.port, 'Arugal used Shadow Port during the run');
  qa.check(r.result === 'victory', `Shadowfang Keep won (got ${r.result})`);
  // A first clear: trophy, the boss recruit and the Cleared medal all on one results screen.
  if (qa.screen() === 'results') {
    qa.lua1(`${RES}.timeline:Finish(); return 1`);
    checkResultsFit(qa, 'Shadowfang first clear');
    if (r.result === 'victory') qa.check(qa.containing("Arugal's Gnarled Staff").length >= 1, 'the results name the trophy');
  }
  qa.leaveResults('Continue', { watch: true });

  // --- Blood Moon: the Cleared medal opened the Heroic version.
  if (r.result !== 'victory') return;
  toHome(qa);
  sf = `${L}.cells[${homeCell(qa, 'shadowfang')}]`;
  if (!qa.check(qa.lua1(`return ${sf}.mode:IsShown()`) === true, 'the Shadowfang card has the Normal/Heroic switch after the clear')) return;
  const [moonName, moonText] = qa.lua1('local m = PP_NS.Dungeons.shadowfang.heroic.modifier; return m.name .. "|" .. m.text').split('|');
  qa.clickRegion(`${sf}.mode.halves[2]`, 'the Heroic half'); qa.advance(100); qa.unhover();
  qa.check(qa.lua1(`return ${sf}.face ~= nil`) === true && plain(qa.lua1(`return ${sf}.info:GetText()`)).startsWith(moonName), `the Heroic face leads with "${moonName}"`);
  qa.check(qa.lua1(`return ${sf}.info:GetStringWidth() <= 304.5`) === true, 'its info row fits');
  qa.check(wholeText(qa, `${sf}.modText`) && moonText.startsWith(qa.lua1(`return ${sf}.modText:GetText()`)), `the modifier's text is whole (${qa.lua1(`return ${sf}.modText:GetText()`)})`);
  checkNameRow(qa, 'shadowfang', 'Blood Moon face');
  checkHomeLayout(qa, 'home, Blood Moon face');
  checkTabsClear(qa, 'Blood Moon face');
  qa.clickRegion(`${sf}.start`, 'Shadowfang Heroic Start');
  qa.advance(1500);
  if (!qa.check(qa.screen() === 'battle' && qa.lua1('local run = PuzzlesPeonsDB.run; return run ~= nil and run.heroic == true and run.dungeon == "shadowfang"') === true, 'the Blood Moon run started')) return;
  qa.settle();
  qa.check(plain(qa.lua1(`return ${BS}.zoneText:GetText()`)).endsWith(`Heroic: ${moonName}`), `the header shows "Heroic: ${moonName}" (${plain(qa.lua1(`return ${BS}.zoneText:GetText()`))})`);
  checkHeader(qa, 'Blood Moon');
  const moonHint = qa.lua1(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText() or ""`);
  qa.check(moonHint === `Heroic: ${moonName}. ${moonText}`, `the modifier gets its one-time hint (${moonHint})`);
  qa.check(wholeText(qa, `${BS}.hint.text`) || qa.lua1(`return ${BS}.hint.text:IsTruncated()`) === false, 'and the hint is not cut short');
  checkHintClear(qa, 'Blood Moon hint');
  qa.check(new RegExp(moonText.slice(0, 40).replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).test(qa.tipOf(`${BS}.modTip`)), `the header's tooltip explains it (${qa.tip().slice(0, 120)})`);
  qa.unhover();
  const living = qa.lua1('local n = 0 for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do if not e.dead then n = n + 1 end end return n');
  for (let i = 1; i <= living; i++) {
    const at = qa.lua1(`local s = ${BS}.slots[${i}]; local m = s.enrageMark
      if not (m and m:IsVisible()) then return "none" end
      return string.format("%.0f", (m:GetLeft() + m:GetRight()) / 2 - s.hp:GetLeft())`);
    qa.check(at === '90', `enemy ${i}'s HP bar is marked at three quarters (${at} of 120)`);
    qa.check(/Blood Moon: enrages below 75% HP\./.test(qa.tipOf(`${BS}.slots[${i}]`)), `enemy ${i}'s tooltip names its enrage point`);
  }
  // An enemy that enrages by its own rule (state set-up: enemy 1 at half, as Nandos is) is not credited to the moon.
  qa.lua1(`local e = PuzzlesPeonsDB.run.enemies[1]; PP_KEEP = e.thresholds; e.thresholds = { { below = 0.5, enrage = true } }
    PP_NS.Screens.battle._sync(false); return 1`);
  tip = qa.tipOf(`${BS}.slots[1]`);
  qa.check(/\| Enrages below 50% HP\./.test(tip) && !/Blood Moon/.test(tip), `an enemy with its own enrage rule keeps it, and the moon is not named (${tip})`);
  qa.check(qa.lua1(`local s = ${BS}.slots[1]; local m = s.enrageMark; return string.format("%.0f", (m:GetLeft() + m:GetRight()) / 2 - s.hp:GetLeft())`) === '60', 'and its mark sits at half');
  qa.lua1('PuzzlesPeonsDB.run.enemies[1].thresholds = PP_KEEP; PP_KEEP = nil; PP_NS.Screens.battle._sync(false); return 1');
  qa.unhover();
  // Enemy 1 just above three quarters (state set-up), a Fire match and a real move: it enrages, its mark goes.
  qa.lua1(`local run = PuzzlesPeonsDB.run; local e = run.enemies[1]; e.hp = math.floor(e.maxHp * 0.76)
    for _, x in ipairs(run.enemies) do x.cd = 3 end
    run.board.cells[28], run.board.cells[29], run.board.cells[30] = "fire", "fire", "fire"
    PP_NS.Screens.battle._sync(false); return 1`);
  qa.clickRegion(`${BS}.slots[1]`, 'enemy 1');
  const enraged = pres('enemyStatus:enraged');
  qa.drag([1, 2]); qa.settle();
  if (qa.runExists() && qa.lua1('local e = PuzzlesPeonsDB.run.enemies[1]; return not e.dead and PuzzlesPeonsDB.run.floor == 1') === true) {
    qa.check(pres('enemyStatus:enraged') > enraged && qa.lua1('return PuzzlesPeonsDB.run.enemies[1].status.enraged') === true, 'the hit took it under three quarters and it enraged');
    qa.check(qa.lua1(`local m = ${BS}.slots[1].enrageMark; return m ~= nil and m:IsVisible()`) === false, 'its mark is gone');
    qa.check(qa.exact('Enraged').length >= 1, 'and it has the Enraged chip');
  } else {
    qa.note('enemy 1 died to the enrage move: the mark and chip were not checked');
  }
  qa.hoverBattle();
  abandonRun(qa);
  qa.leaveResults('Continue');
  qa.harvest('shadowfang');
});

scenario('rev6', 'Revision 6 on the real core: the evolve-prep Next goal, "Best with an evolved leader" on the Shadowfang card and a Heroic face (a link to Team when an evolution is ready), Packleader Nandos from Arugal\'s staff, and the Arugal floor\'s action labels kept under the enemy names', (ctx) => {
  const qa = ctx.make({ seed: 606 });
  qa.chooseStarter('peon');
  if (!qa.check(qa.lua1('return PP_NS.Game.leaderEvolution ~= nil and PP_NS.Creatures.packleader_nandos ~= nil') === true, 'the core has Revision 6')) return;
  setupTeam(qa, ['orc_peon', 'human_peasant', 'gnome_tinker', 'forsaken_gravedigger'], 18,
    `p.dungeons.shadowfang = { unlocked = true, clears = 0 }
     for _, k in ipairs({ "elwynn", "westfall", "deadmines" }) do p.dungeons[k].clears = 2; p.medals[k] = { cleared = true } end
     p.collection[t[1]].level = 11; p.items.vancleef_bandana = 1; p.gold = 900
     for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint" }) do p.tutorial[k] = true end`);
  const L = `${HOME}.list`;
  const lead = qa.lua1('local p = PuzzlesPeonsDB.profile; return p.teams[p.activeTeam][1]');
  // --- Level 11 with the Bandana: the Next line asks for the level before Shadowfang.
  toHome(qa);
  let [kind, text] = goalOf(qa);
  qa.check(kind === 'evolve' && text === 'Evolve Orc Peon before Shadowfang Keep: it needs level 12.', `the goal is the leader's evolution, not ready yet (${kind}: ${text})`);
  qa.check(qa.lua1('return PP_NS.Game.nextGoal(PuzzlesPeonsDB).ready') === false, 'and it says it is not ready');
  qa.check(/^Next: Evolve Orc Peon before Shadowfang Keep/.test(nextLine(qa)), `Home shows it (${nextLine(qa)})`);
  let sf = `${L}.cells[${homeCell(qa, 'shadowfang')}]`;
  qa.check(qa.lua1(`return ${sf}.evo:IsShown() and ${sf}.evo.label:GetText()`) === 'Best with an evolved leader', 'the Shadowfang card says "Best with an evolved leader"');
  qa.check(qa.lua1(`return ${sf}.evo:IsMouseEnabled()`) === false, 'as plain text it leaves the card\'s tooltip reachable');
  const nameR = rectOf(qa, `${sf}.name`), evoR = rectOf(qa, `${sf}.evo`), startR = rectOf(qa, `${sf}.start`), cardR = rectOf(qa, sf);
  qa.check(evoR.t <= nameR.b + 0.5 && evoR.r <= cardR.r - 8 && !overlaps(evoR, startR), 'the note sits on the info line, inside the card');
  let tip = qa.tipOf(sf);
  qa.check(/Best with an evolved leader\. Orc Peon evolves into Peon Foreman\. Needs: level 12 \+ VanCleef's Bandana \+ 800 gold\./.test(tip), `the card's tooltip says what the evolution needs (${(tip.match(/Best with[^|]*/) || [''])[0]})`);
  qa.unhover();
  checkHomeLayout(qa, 'home, evolved-leader note');
  // --- Level 12: the evolution is ready, the note turns into a link to Team.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.collection[${lead}].level = 12; return 1`);
  toHome(qa);
  [kind, text] = goalOf(qa);
  qa.check(kind === 'evolve' && qa.lua1('return PP_NS.Game.nextGoal(PuzzlesPeonsDB).ready') === true, `an evolution that is ready still comes first (${text})`);
  sf = `${L}.cells[${homeCell(qa, 'shadowfang')}]`;
  qa.check(qa.lua1(`return ${sf}.evo:IsShown() and ${sf}.evo.uid`) === lead, 'the note is a link to the leader');
  qa.check(/^Best with an evolved leader/.test(qa.lua1(`return ${sf}.evo.label:GetText()`)), `and keeps its words (${qa.lua1(`return ${sf}.evo.label:GetText()`)})`);
  qa.check(/can evolve now\. Click to open Team\./.test(qa.tipOf(`${sf}.evo`)), `its tooltip says what a click does (${qa.tip()})`);
  qa.check(qa.tipOf(sf).startsWith('Shadowfang Keep'), `the card's centre still shows the card's tooltip (${qa.tip().slice(0, 60)})`);
  qa.unhover();
  qa.clickRegion(`${sf}.evo`, 'the evolved-leader link');
  qa.advance(200);
  qa.check(qa.screen() === 'team' && qa.lua1(`return ${TEAMS}.selected`) === lead, 'it opens Team with the leader selected');
  // --- A Heroic face (Shadowfang cleared): the modifier leads, the note follows.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.collection[${lead}].level = 11; p.dungeons.shadowfang.clears = 1; p.medals.shadowfang = { cleared = true }
    for _, k in ipairs(PP_NS.DungeonOrder) do
      local d = p.dungeons[k] or { unlocked = true }
      d.clears = 1; p.dungeons[k] = d
    end; return 1`); // #76, #77, #85, #86: every chain dungeon
  toHome(qa);
  sf = `${L}.cells[${homeCell(qa, 'shadowfang')}]`;
  qa.clickRegion(`${sf}.mode.halves[2]`, 'the Shadowfang Heroic half');
  qa.advance(100); qa.unhover();
  qa.check(plain(qa.lua1(`return ${sf}.info:GetText()`)).startsWith('Blood Moon') && qa.lua1(`return ${sf}.evo:IsShown()`) === true, `the Heroic face leads with Blood Moon and has the note (${plain(qa.lua1(`return ${sf}.info:GetText()`))})`);
  qa.check(rectOf(qa, `${sf}.evo`).r <= rectOf(qa, sf).r - 8, 'and the note fits the row');
  [kind, text] = goalOf(qa);
  qa.check(kind === 'evolve' && /before Heroic runs: it needs level 12\.$/.test(text), `with every dungeon cleared the goal points at the Heroics (${text})`);
  qa.clickRegion(`${sf}.mode.halves[1]`, 'the Shadowfang Normal half');
  qa.unhover();

  // --- Packleader Nandos: Arugal's staff, level 12 and gold, through the core.
  qa.check(qa.lua1(`local p = PuzzlesPeonsDB.profile; local uid = PP_PROBE.give("wolf_master_nandos", 12); p.items.arugal_staff = 1; p.gold = 5000
    local ok = PP_NS.Game.evolve(PuzzlesPeonsDB, uid); return ok and p.collection[uid].key == "packleader_nandos" and (p.items.arugal_staff or 0) == 0`) === true,
    'Wolf Master Nandos evolves into Packleader Nandos with the staff');

  // --- Arugal's floor: three enemies act in one move. No floating label ever covers an enemy name.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.collection[${lead}].level = 18
    for _, k in ipairs({ "shadowfang", "curse", "veil", "phased" }) do p.tutorial[k] = true end
    return 1`);
  if (!qa.startDungeon('shadowfang')) return;
  qa.lua1(`local run = PuzzlesPeonsDB.run
    run.floor = 6; run.status = { buffs = {} }; run.hp = run.maxHp
    PP_NS.Run.spawnFloor(run, PP_NS.RNG.new(906), {}, false)
    for _, e in ipairs(run.enemies) do e.hp = e.maxHp end
    PP_PROBE.forceIntent(1, "curse_of_the_worgen", 1); PP_PROBE.forceIntent(2, "shadow_port", 1); PP_PROBE.forceIntent(3, "veil_of_shadow", 1)
    PP_NS.Screens.battle._sync(true)
    return 1`);
  qa.advance(400);
  qa.check(qa.lua1('return #PuzzlesPeonsDB.run.enemies') === 3, 'three enemies on the floor');
  const overNames = () => qa.lua1(`local S = ${BS}; local hits, n = {}, 0
    local function rect(r)
      local k = r:GetEffectiveScale() / UIParent:GetEffectiveScale()
      local l, rr, b, t = r:GetLeft(), r:GetRight(), r:GetBottom(), r:GetTop()
      if not (l and rr and b and t) then return nil end
      return l * k, rr * k, b * k, t * k
    end
    local names = {}
    for _, slot in ipairs(S.slots) do
      if slot:IsVisible() and (slot.name:GetText() or "") ~= "" then
        local l, r, b, t = rect(slot.name)
        local w = slot.name:GetStringWidth() * slot.name:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if l then names[#names + 1] = { (l + r) / 2 - w / 2, (l + r) / 2 + w / 2, b, t, slot.name:GetText() } end
      end
    end
    for _, f in ipairs({ S.fx:GetChildren() }) do
      if f:IsVisible() and f.text and f:GetAlpha() > 0.05 then
        n = n + 1
        for _, fs in ipairs({ f.text, f.tag }) do
          if fs:IsVisible() and (fs:GetText() or "") ~= "" then
            local l, r, b, t = rect(fs)
            for _, nm in ipairs(names) do
              if l and l < nm[2] - 1 and r > nm[1] + 1 and b < nm[4] - 1 and t > nm[3] + 1 then hits[#hits + 1] = fs:GetText() .. " over " .. nm[5] end
            end
          end
        end
      end
    end
    return n .. "|" .. table.concat(hits, "; ")`);
  const acted = () => ['convert', 'phase', 'veil'].map((k) => qa.coverage().pres[`enemyAction:${k}`] || 0).join(',');
  const before = acted();
  qa.drag(qa.plan({ weak: true }));
  let sampled = 0, worst = '';
  for (let t = 0; t < 12000 && qa.battleBusy(); t += 40) {
    qa.advance(40);
    const [n, hits] = overNames().split('|');
    if (+n > 0) sampled++;
    if (hits && !worst) worst = `${t} ms: ${hits}`;
  }
  qa.settle();
  qa.check(sampled > 3, `floating labels were sampled while the turn played (${sampled} frames)`);
  qa.check(!worst, `no floating label covers an enemy name (${worst || 'none'})`);
  qa.note(`enemy actions presented (convert, phase, veil): ${before} -> ${acted()}`);
  qa.hoverBattle();
  abandonRun(qa);
  qa.leaveResults('Continue');
  qa.harvest('rev6');
});

// ---------------------------------------------------------------------------------------------------------------
// Saved teams. Every team change is a real click on a tab or a button; Lua only reads state and skips the tutorial.
const teamOf = (qa, i) => qa.lua1(`local t = PuzzlesPeonsDB.profile.teams[${i}]; local o = {} for s = 1, 5 do o[s] = tostring(t[s]) end return table.concat(o, ",")`);
const activeTeam = (qa) => qa.lua1('return PuzzlesPeonsDB.profile.activeTeam');
const teamTab = (i) => `${TEAMS}.tabs:TabOf(${i})`;
const homeTab = (i) => `${HOME}.team.tabs:TabOf(${i})`;
const teamMessage = (qa) => plain(qa.lua1(`return ${TEAMS}.message.text:GetText()`));
// The Restricted medal on a dungeon's Home card (the list is wheeled to the card first).
function restrictedMedal(qa, key) {
  const c = qa.homeCell(key);
  const i = qa.lua1(`for i, m in ipairs(${HOME}.list.cells[${c}].medals) do if m:IsShown() and m.medal and m.medal.id == "restricted" then return i end end return nil`);
  qa.check(!!i, `${key}: the card shows its Restricted medal`);
  return `${HOME}.list.cells[${c}].medals[${i}]`;
}
// The tab row, the slots and the grid of the Team screen keep clear of each other and of the nav strip.
function checkTeamLayout(qa, where) {
  const tabs = rectOf(qa, `${TEAMS}.tabs`), slot = rectOf(qa, `${TEAMS}.slots[1]`), head = rectOf(qa, `${TEAMS}.header`);
  const grid = rectOf(qa, `${TEAMS}.grid`), nav = rectOf(qa, NAV), detail = rectOf(qa, `${TEAMS}.detail`);
  const content = rectOf(qa, 'PuzzlesPeonsFrame.content');
  qa.check(!!tabs && !!slot && !!head && !!grid && !!nav && !!detail, `${where}: the Team screen's pieces are on screen`);
  qa.check(tabs.t <= head.b + 0.5 && tabs.b >= slot.t + 3, `${where}: the tabs sit between the header and the slots (a selected slot's outline is 3 px)`);
  qa.check(tabs.l >= content.l && tabs.r <= content.r, `${where}: the tabs are inside the window`);
  qa.check(grid.b >= nav.t + 6, `${where}: the collection grid ends above the nav strip with room for a selected card's outline (${(grid.b - nav.t).toFixed(1)} px)`);
  qa.check(!overlaps(detail, grid) && !overlaps(detail, rectOf(qa, `${TEAMS}.leaderLine`)), `${where}: the detail panel touches neither the skills nor the grid`);
  for (const p of ['clearTeam', 'tabsHint']) {
    const r = rectOf(qa, `${TEAMS}.${p}`);
    if (r) qa.check(!overlaps(r, tabs) && r.r <= content.r + 0.5 && !overlaps(r, slot), `${where}: ${p} is beside the tabs, inside the window`);
  }
  const cap = rectOf(qa, `${TEAMS}.slots[1].caption`);
  qa.check(!!cap && qa.lua1(`local c = ${TEAMS}.slots[1].caption; return c:GetStringWidth() <= c:GetWidth() + 0.5`) === true, `${where}: slot 1's caption fits`);
  // The collection toolbar: beside the title, above the grid, inside the window, clear of the detail panel.
  const bar = rectOf(qa, `${TEAMS}.collectionBar`), title = rectOf(qa, `${TEAMS}.collectionTitle`);
  if (qa.check(!!bar && !!title, `${where}: the collection title and toolbar are on screen`)) {
    const titleR = title.l + qa.lua1(`local t = ${TEAMS}.collectionTitle; return t:GetStringWidth() * t:GetEffectiveScale() / UIParent:GetEffectiveScale()`);
    qa.check(bar.l >= titleR + 4 && bar.r <= content.r + 0.5, `${where}: the toolbar sits right of the title text, inside the window (${(bar.l - titleR).toFixed(1)} px gap)`);
    qa.check(bar.b >= grid.t - 0.5 && !overlaps(bar, detail), `${where}: the toolbar is above the grid and clear of the detail panel`);
  }
}
// Home's team row: tabs, totals and the Edit button side by side.
function checkHomeTeamRow(qa, where) {
  const tabs = rectOf(qa, `${HOME}.team.tabs`), edit = rectOf(qa, `${HOME}.team.edit`), panel = rectOf(qa, `${HOME}.team`);
  const totalsW = qa.lua1(`return ${HOME}.team.totals:GetStringWidth() * ${HOME}.team.totals:GetEffectiveScale() / UIParent:GetEffectiveScale()`);
  const totalsL = qa.lua1(`return ${HOME}.team.totals:GetLeft() * ${HOME}.team.totals:GetEffectiveScale() / UIParent:GetEffectiveScale()`);
  qa.check(!!edit && !!panel, `${where}: the team panel is on screen`);
  if (tabs) qa.check(tabs.l >= panel.l && tabs.r <= totalsL + 0.5, `${where}: the team tabs end before the totals`);
  qa.check(totalsL + totalsW <= edit.l + 0.5, `${where}: the totals end before the Edit button (${(edit.l - totalsL - totalsW).toFixed(1)} px spare)`);
  checkHomeLayout(qa, where);
}

// Blackfathom Deeps and Gnomeregan (state set-up: levels, unlocks and the team; every move, click and hover is real).
// Watches the board mechanics as they come up in natural play: the water and fuses on screen match the core.
function newDungeonRun(qa, ctx, key, o) {
  const L = `${HOME}.list`;
  const pres = (k) => qa.coverage().pres[k] || 0;
  // --- Locked: the card says which dungeon opens it.
  toHome(qa);
  let cell = `${L}.cells[${homeCell(qa, key)}]`;
  qa.check(plain(qa.lua1(`return ${cell}.state:GetText()`)) === `Locked: clear ${o.before} first`, `the locked ${key} card names its unlock (${plain(qa.lua1(`return ${cell}.state:GetText()`))})`);
  qa.check(qa.lua1(`return ${cell}.start:IsOn()`) === false, 'its button is off');
  checkNameRow(qa, key, `locked ${key}`);
  // --- Open it, as clearing the dungeon before does.
  // #64: with its stages cleared (state set-up), so the card plays the dungeon itself.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.dungeons.${o.prev}.clears = 1; p.dungeons.${key} = { unlocked = true, clears = 0 }; PP_PROBE.clearStages("${key}"); return 1`);
  toHome(qa);
  cell = `${L}.cells[${homeCell(qa, key)}]`;
  const tip = qa.tipOf(cell);
  qa.check(tip.includes(o.advice) && tip.includes(`Recommended level ${o.level}.`), `the card's tooltip has the rule and the level (${tip.slice(0, 220)})`);
  qa.check(tip.includes(o.trophy), `it names the trophy and what it evolves (${(tip.match(/First clear trophy[^|]*/) || [''])[0]})`);
  qa.check(tip.includes(o.prep), 'and what to bring');
  qa.check(tip.includes(o.restricted), `and the Restricted medal's rule (${o.restricted})`);
  qa.unhover();
  qa.check(qa.lua1(`return ${cell}.icon:GetTexture() ~= nil and ${cell}.icon:GetTexture() ~= ""`) === true, 'the card has an icon');
  qa.check(qa.lua1(`return ${cell}.evo:IsShown()`) === false, 'an evolved leader gets no "Best with an evolved leader" note');
  checkNameRow(qa, key, `open ${key}`);
  // --- The run. #62: the team's slot-5 creature (the helper before the team of six) is borrowed for slot 6 instead, so
  // the run has the same five bodies and two leader skills as before.
  // o.keepOwn: the creature also stays in slot 5, a team of six (the retuned floors and a four-fold boss need it).
  const last = o.shape.replace(/\*$/, '').split(',').pop();
  if (o.keepOwn) borrowFor(qa, last, qa.lua1(`return PuzzlesPeonsDB.profile.collection[PP_PROBE.uidOf("${last}")].level`));
  else lendBack(qa, last);
  if (!qa.startDungeon(key)) return null;
  const shape = o.keepOwn ? o.shape.replace(/^5:/, '6:').replace(/\*$/, `,${last}*`) : o.shape;
  qa.check(teamShape(qa) === shape, `evolved leader and helper in the run (${teamShape(qa)})`);
  qa.check(qa.lua1(`local r, g, b = ${BS}.stageBg:GetVertexColor(); return string.format("%.2f,%.2f,%.2f", r, g, b)`) === o.tint, `the stage has the ${key} tint`);
  qa.check(plain(qa.lua1(`return ${BS}.zoneText:GetText()`)) === o.name, 'the header names the dungeon');
  checkHeader(qa, `${key} header`);
  qa.advance(600);
  if (qa.check(qa.lua1(`return ${BS}.hintKey`) === key, `the first floor's hint says what helps (${qa.lua1(`return ${BS}.hintKey`)})`)) {
    qa.check(qa.containing(o.hint).length > 0, `and names the answer (${o.hint})`);
    checkHintClear(qa, `${key} hint`);
  }
  const seen = { fx: 0, meta: 0, mismatch: 0, binds: 0, phase: false, maxClash: 0 };
  const r = qa.playRun({
    stats: ctx.stats, maxMoves: 220,
    onTurn: () => {
      const s = qa.lua1(`local b = PuzzlesPeonsDB.run.board; local f, m = 0, 0
        for _ in pairs(b.fx or {}) do f = f + 1 end for _ in pairs(b.meta or {}) do m = m + 1 end return f .. "|" .. m`);
      const [f, m] = s.split('|').map(Number);
      if (f > 0 || m > 0) {
        if (f > 0) seen.fx++;
        if (m > 0) seen.meta++;
        if (qa.lua1(VIEW_MAPS) !== '') seen.mismatch++;
      }
      const bound = qa.lua1('local n = 0 for _, m in ipairs(PuzzlesPeonsDB.run.team) do if (m.bound or 0) > 0 then n = n + 1 end end return n');
      if (bound >= 2) {
        const shown = qa.lua1(`local n = 0 for i, c in ipairs(${BS}.cards) do if c.boundText and c.boundText:IsShown() then n = n + 1 end end return n`);
        if (shown >= 2) seen.binds++;
      }
      if (!seen.phase && qa.lua1(o.phaseCheck) === true) {
        seen.phase = true;
        const line = qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.key == "${o.boss}" then return ${BS}.slots[i].intentText:GetText() end end`);
        ctx.info.push(`${o.boss} second phase: "${line}"`);
        // #62: the phase is seen, so the forced pool goes back to the boss's own (at 45%, under the threshold that already
        // fired): the rest of the fight is the dungeon's own numbers.
        if ((o.bossPool || 1) > 1) {
          qa.lua1(`for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.key == "${o.boss}" and not e.dead then
              e.maxHp = math.floor(e.maxHp / ${o.bossPool}); e.hp = math.max(1, math.min(e.hp, math.floor(e.maxHp * 0.45))) end end
            PP_NS.Screens.battle._sync(false) return 1`);
        }
      }
      // FORCED (once): an enemy whose pattern binds two members casts it on the next move, which a strong team
      // would otherwise never see (Kelris dies before his countdown runs out).
      if (!seen.sleepForced) {
        const i = qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do
          if not e.dead then for _, a in ipairs(e.pattern) do local x = PP_NS.EnemyActions[a]
            if x and x.action == "bind" and (x.n or 1) > 1 then return i .. ":" .. a end end end end return ""`);
        if (i) {
          const [idx, act] = i.split(':');
          seen.sleepForced = true;
          qa.lua1(`PP_PROBE.forceIntent(${idx}, "${act}", 1); PP_NS.Screens.battle._sync(false) return 1`);
          qa.advance(50);
          qa.drag(qa.plan({ weak: true })); qa.settle();
          ctx.info.push(`forced ${act}`);
          return 'moved';
        }
      }
      // FORCED (once): the boss starts just above half HP, so one weak move shows its second phase without a long
      // stall (giving a boss free turns at full HP loses runs, which proves nothing about the phase).
      if (!seen.bossForced && qa.lua1(`for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.key == "${o.boss}" and not e.dead then return true end end return false`) === true) {
        seen.bossForced = true;
        // o.bossPool x the HP pool, at 51% of it: one move crosses half without killing him (#62: a team of six at the x8 cap
        // one-shots several pools, so both bosses get ten; the pool goes back to normal once the phase is seen).
        // #62: the team's HP is topped up too, so the weak moves below get played (the retuned floors leave it under half by now).
        // #83: 50.3% (it was 51%): Gnomeregan's enemies have x1.25 HP since the long game, and 1% of a tenfold pool was more
        // than a weak move dealt there, so the fight ran on at ten times his HP and the run was lost before the phase.
        qa.lua1(`local run = PuzzlesPeonsDB.run; run.hp = run.maxHp
          for _, e in ipairs(run.enemies) do if e.key == "${o.boss}" then e.maxHp = e.maxHp * ${o.bossPool || 1}; e.hp = math.floor(e.maxHp * 0.503) end end
          PP_NS.Screens.battle._sync(false) return 1`);
        ctx.info.push(`forced ${o.boss} to 50.3% of ${o.bossPool || 1}x his HP`);
      }
      // Weak moves while the team is healthy until the boss's second phase (a strong team ends the floor first).
      const want = qa.lua1(`local run = PuzzlesPeonsDB.run; if run.hp * 2 <= run.maxHp then return false end
        for _, e in ipairs(run.enemies) do
          if not e.dead and e.key == "${o.boss}" and ${seen.phase ? 'false' : 'true'} then return true end
        end
        return false`);
      if (want === true) { qa.drag(qa.plan({ weak: true })); qa.settle(); return 'moved'; }
      return null;
    },
  });
  ctx.info.push(`${o.name} ${r.result} in ${r.moves} moves (floor ${qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.floor or 0')})`);
  qa.check(r.result === 'victory', `${o.name} won (got ${r.result})`);
  qa.check(seen.mismatch === 0, `the water and fuses on screen always matched the core (${seen.mismatch} mismatches)`);
  qa.check(seen[o.mech] > 0, `the board mechanic came up in natural play (${o.mech} on ${seen[o.mech]} turns)`);
  qa.check(seen.phase, `${o.boss} reached its second phase`);
  qa.check(pres('enemyStatus:phase') > 0, 'and it was presented');
  const res = qa.lua1('local r = PuzzlesPeonsDB.lastResult; return (r.items[1] or "") .. "|" .. tostring(r.unlocked)');
  qa.check(res === `${o.item}|${o.unlocks}`, `the first clear pays its trophy and ${o.unlocks === 'nil' ? 'unlocks nothing more' : 'opens ' + o.unlocks} (${res})`);
  qa.check(qa.containing(o.itemName).length > 0, `the results show ${o.itemName}`);
  qa.leaveResults('Continue');
  qa.checkIdle(`home after ${key}`);
  return seen;
}

scenario('blackfathom', 'Blackfathom Deeps on the real core: the locked card and its unlock, the open card (rule, prep, trophy, Restricted rule, icon) -> a full run with an evolved leader and a helper (tint, header, first-floor hint, natural floods matching the core, Kelris\'s Sleep on two cards, Aku\'mai\'s two-row phase) -> trophy and the Stockade unlock (#69)', (ctx) => {
  const qa = ctx.make({ seed: 1301 });
  qa.chooseStarter('murloc');
  if (!qa.check(qa.lua1('return PP_NS.Dungeons.blackfathom ~= nil') === true, 'the core has Blackfathom Deeps')) return;
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'blackfathom_sea_witch', 'murloc_forager', 'gelihast'], 25,
    `PP_PROBE.setLevels(99); p.dungeons.blackfathom = nil; p.dungeons.stockade = nil; p.dungeons.gnomeregan = nil
     p.dungeons.wailing_caverns = { unlocked = true, clears = 0 } -- #76: Wailing Caverns opens Blackfathom now
     for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint" }) do p.tutorial[k] = true end`);
  const seen = newDungeonRun(qa, ctx, 'blackfathom', {
    before: 'Wailing Caverns', prev: 'wailing_caverns', name: 'Blackfathom Deeps', level: 22, tint: '0.28,0.56,0.60',
    advice: "Orbs under water can't match.", prep: 'bring a Blackfathom Sea Witch to drain it',
    trophy: 'First clear trophy: Fathom Core (evolves Blackfathom Sea Witch).', restricted: 'No Frost creatures',
    shape: '5:murloc_tidecaller,murloc_oracle,blackfathom_sea_witch,murloc_forager,gelihast*',
    hint: 'a Blackfathom Sea Witch drains it at once', mech: 'fx', boss: 'akumai', bossPool: 10, keepOwn: true,
    phaseCheck: 'for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.key == "akumai" and not e.dead and e.fired and e.fired[1] then return true end end return false',
    item: 'fathom_core', unlocks: 'stockade', itemName: 'Fathom Core',
  });
  if (!seen) return;
  qa.check(seen.binds > 0, `Sleep showed two bound cards (${seen.binds} turns)`);
  qa.check(ctx.stats.actives.has('ebb_tide'), "the Sea Witch's Ebb Tide was clicked in the run");
  // #77: the Stockade opens Razorfen Kraul, then the Kraul opens Gnomeregan.
  qa.check(qa.lua1('return PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, "stockade")') === true, 'the Stockade is open');
  qa.check(qa.lua1('return PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, "gnomeregan")') === false, 'Gnomeregan waits for Razorfen Kraul');
});

scenario('gnomeregan', 'Gnomeregan on the real core: card unlock, bombs and Defusal Kit in a full run, Thermaplugg\'s trophy and the next dungeon', (ctx) => {
  const qa = ctx.make({ seed: 1401 });
  qa.chooseStarter('murloc');
  if (!qa.check(qa.lua1('return PP_NS.Dungeons.gnomeregan ~= nil') === true, 'the core has Gnomeregan')) return;
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'mechano_tank', 'murloc_forager', 'water_elemental'], 25,
    `PP_PROBE.setLevels(99); p.dungeons.gnomeregan = nil; p.dungeons[PP_NS.Dungeons.gnomeregan.unlock] = nil
     p.dungeons.razorfen_kraul.clears = 0
     for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint" }) do p.tutorial[k] = true end`);
  const pres = (k) => qa.coverage().pres[k] || 0;
  const seen = newDungeonRun(qa, ctx, 'gnomeregan', {
    before: 'Razorfen Kraul', prev: 'razorfen_kraul', name: 'Gnomeregan', level: 30, tint: '0.56,0.62,0.38',
    advice: 'Bombs go off when their count runs out', prep: 'pack a Purification Draught, or bring a Mechano-Tank',
    trophy: "First clear trophy: Thermaplugg's Gyro-Core (evolves Mechano-Tank).", restricted: 'Bring at most 4 creatures',
    shape: '5:murloc_tidecaller,murloc_oracle,mechano_tank,murloc_forager,water_elemental*',
    hint: 'let a Mechano-Tank defuse them all', mech: 'meta', boss: 'mekgineer_thermaplugg', bossPool: 10, keepOwn: true,
    phaseCheck: 'for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.key == "mekgineer_thermaplugg" and not e.dead and e.fired and e.fired[1] then return true end end return false',
    item: 'thermaplugg_gyro_core', unlocks: qa.lua1('return PP_NS.Dungeons.gnomeregan.unlock'), itemName: "Thermaplugg's Gyro-Core",
  });
  if (!seen) return;
  qa.check(ctx.stats.actives.has('defusal_kit'), 'the Mechano-Tank\'s Defusal Kit was clicked in the run');
  qa.check(pres('active:defuse') > 0, 'and its defuse presented');
  // #62: at most four bodies, the helper included. The team's own five do not qualify and the fifth is named; with a helper
  // the helper is named too.
  qa.check(qa.lua1('local c = PP_NS.Game.restrictedCheck(PuzzlesPeonsDB, "gnomeregan"); return c.met == false and #c.offenders == 1 and c.offenders[1] == "Water Elemental"') === true,
    'the Restricted verdict: five own creatures do not qualify, and the fifth is named');
  qa.check(qa.lua1(`local c = PP_NS.Game.restrictedCheck(PuzzlesPeonsDB, "gnomeregan", nil, { helper = { key = "black_whelp", level = 20, skill = 0, from = "Ada Lender" } })
    return c.met == false and #c.offenders == 2 and c.offenders[2] == "Black Whelp"`) === true,
    'with a helper six do not qualify, and the helper is named after the fifth');
});

// Hit numbers and action callouts over one enemy keep to separate lanes (the "WEAK! 32" over "Bomb Toss" wart).
// The same moves are played on a copy with the old hit-number placement first, so the check is shown to see it.
const LANE_CLASH = `local S = PP_NS.Screens.battle._state(); local inner = S.inner
  local function box(f)
    if not f:IsShown() or f.gone or (f:GetAlpha() or 0) < 0.05 or not f.text then return nil end
    local function r(fs)
      if not (fs and fs:IsShown()) then return nil end
      local l, rr, t, b = fs:GetLeft(), fs:GetRight(), fs:GetTop(), fs:GetBottom()
      if not l then return nil end
      local e = fs:GetEffectiveScale()
      return l * e, rr * e, t * e, b * e
    end
    local l, rr, t, b = r(f.text)
    if not l then return nil end
    local l2, r2, t2, b2 = r(f.tag)
    if l2 then l, rr, t, b = math.min(l, l2), math.max(rr, r2), math.max(t, t2), math.min(b, b2) end
    return { l, rr, t, b, f.text:GetText() or "", f }
  end
  -- A callout is a text in an enemy's callout lanes; a hit number is any other number (the old placement has no hit lanes).
  local callout = {}
  for _, lanes in pairs(S.calloutLanes or {}) do
    for _, r in ipairs(lanes) do if r.f.useId == r.id then callout[r.f] = true end end
  end
  local hitOf = {}
  for i, lanes in pairs(S.hitLanes or {}) do
    for _, r in ipairs(lanes) do if r.f.useId == r.id then hitOf[r.f] = i end end
  end
  local list = {}
  for _, f in ipairs({ S.fx:GetChildren() }) do
    local b = box(f)
    if b then
      if callout[f] then b.kind = "c" elseif b[5]:find("^%-?%d") then b.kind = "h" end
      b.enemy = hitOf[f]
      if b.kind then list[#list + 1] = b end
    end
  end
  local hits, calls, pair, hh = 0, 0, "", 0
  for i = 1, #list do for j = i + 1, #list do
    local a, b = list[i], list[j]
    if a[1] < b[2] - 0.5 and b[1] < a[2] - 0.5 and a[4] < b[3] - 0.5 and b[4] < a[3] - 0.5 then
      if a.kind ~= b.kind then hits = hits + 1; pair = a[5] .. " / " .. b[5]
      elseif a.kind == "c" then calls = calls + 1; pair = a[5] .. " / " .. b[5]
      elseif a.enemy and a.enemy == b.enemy then hh = hh + 1; pair = a[5] .. " / " .. b[5] end
    end
  end end
  return hits .. "|" .. calls .. "|" .. pair .. "|" .. hh`;
function laneClashes(qa, moves) {
  qa.settle();
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp, e.def = 60000, 60000, 0 end PP_NS.Screens.battle._sync(false) return 1');
  let worst = 0, example = '', stacked = 0, hitOnHit = 0;
  // Bomb Toss (one callout) and Healing Wave (two: the label, then "+N" on a hurt enemy) land on the move that hits.
  for (let k = 0; k < moves && qa.runExists(); k++) {
    const act = k % 2 === 0 ? 'bomb_toss' : 'mystic_mend';
    qa.lua1(`local r = PuzzlesPeonsDB.run; r.hp = r.maxHp
      for i, e in ipairs(r.enemies) do if not e.dead then e.hp = 30000; PP_PROBE.forceIntent(i, "${act}", 1) end end
      r.board = PP_NS.Board.fromRows({ "${['FFDFLL', 'DLIHHN', 'LNNDIH', 'NDLIDN', 'FDDLFN'].join('","')}" })
      PP_NS.Screens.battle._sync(false) return 1`);
    qa.advance(50);
    qa.drag([4, 3]);   // F F D F -> F F F D on the top row: a Fire match that hits every enemy column's target
    for (let t = 0; t < 8000 && qa.battleBusy(); t += 20) {
      qa.advance(20);
      const [n, c, pair, hh] = String(qa.lua1(LANE_CLASH)).split('|');
      if (Number(n) > worst) { worst = Number(n); example = pair; }
      if (Number(c) > stacked) { stacked = Number(c); if (!example) example = pair; }
      if (Number(hh) > hitOnHit) { hitOnHit = Number(hh); if (!example) example = pair; }
    }
    qa.settle();
  }
  return { worst, example, stacked, hitOnHit };
}

scenario('lanes', 'hit numbers and enemy action callouts never overlap (bomb intents landing on the move that hits), at full and minimal animation; the same check sees the overlap with the old hit-number placement', (ctx) => {
  const setup = (q) => {
    q.chooseStarter('kobold');
    setupTeam(q, ['kobold_candlekeeper', 'kobold_vermin', 'kobold_miner', 'kobold_laborer', 'fire_elemental'], 25, 'PP_PROBE.setLevels(99)');
    q.startDungeon('gnomeregan');
  };
  // The old placement: every slot's hit number on its fixed row, ignoring the callouts.
  const old = new QA('lanes-old', { seed: 1501, anim: 'minimal', mutate: [['UI/Screens/Battle/Present.lua',
    'BU.enemyHitText(t.enemy, str, style, row)', 'floatText(str, style.x, row + 24, style)']] });
  setup(old);
  const before = laneClashes(old, 6);
  ctx.info.push(`old placement: ${before.worst} overlap(s), e.g. ${before.example}`);
  // Minimal animation on its own world first; its numbers are checked on the full-animation world below, the one
  // the harness counts.
  const quick = new QA('lanes-minimal', { seed: 1501, anim: 'minimal' });
  setup(quick);
  const fast = laneClashes(quick, 6);
  quick.harvest('lanes minimal');
  cov.add(quick.coverage(), 'lanes');
  const qa = ctx.make({ seed: 1501, anim: 'full' });
  setup(qa);
  const slow = laneClashes(qa, 6);
  for (const [anim, r] of [['minimal', fast], ['full', slow]]) {
    qa.check(r.worst === 0, `${anim} animation: no hit number overlaps a callout (${r.worst}: ${r.example})`);
    qa.check(r.stacked === 0, `${anim} animation: no callout lands on another (${r.stacked}: ${r.example})`);
    qa.check(r.hitOnHit === 0, `${anim} animation: no hit number lands on another over one enemy (${r.hitOnHit}: ${r.example})`);
    ctx.info.push(`${anim}: ${r.worst}/${r.stacked}`);
  }
  qa.check(quick.failed === 0, `the minimal-animation world ran clean (${quick.failures.join('; ')})`);
  qa.check(before.worst > 0, `the check sees the old overlap (${before.worst}: ${before.example})`);
});

// Battle overlays (UI polish 2): the per-combo board labels, the merged hit numbers, the team HP row and the
// team cards. One sample per frame while a turn plays:
//   hh      pairs of hit numbers over one enemy that overlap (several attackers on one enemy)
//   most    hit numbers showing at once over enemy 1; txt = enemy 1's damage number (the running total)
//   board   board labels showing; bb = pairs of them that overlap; onBanner = labels under the combo total
//   banner  1 while the board banner shows; hpc = pairs of team-row texts that overlap; onBar = team-row texts
//           on the HP bar's own "N / M"
const OVERLAY_SAMPLE = `local S = PP_NS.Screens.battle._state()
  local function rect(fs)
    if not (fs and fs:IsVisible()) then return nil end
    local l, r, t, b = fs:GetLeft(), fs:GetRight(), fs:GetTop(), fs:GetBottom()
    if not l then return nil end
    local e = fs:GetEffectiveScale()
    return { l * e, r * e, t * e, b * e }
  end
  local function union(a, b)
    if not a then return b end
    if not b then return a end
    return { math.min(a[1], b[1]), math.max(a[2], b[2]), math.max(a[3], b[3]), math.min(a[4], b[4]) }
  end
  local function clash(a, b) return a and b and a[1] < b[2] - 0.5 and b[1] < a[2] - 0.5 and a[4] < b[3] - 0.5 and b[4] < a[3] - 0.5 end
  local function count(list) local n = 0 for i = 1, #list do for j = i + 1, #list do if clash(list[i], list[j]) then n = n + 1 end end end return n end
  local function laneRects(list)
    local out = {}
    for _, r in ipairs(list or {}) do
      local f = r.f
      if f.useId == r.id and f:IsShown() and not f.gone and (f:GetAlpha() or 0) >= 0.05 then
        local rc = union(rect(f.text), rect(f.tag))
        if rc then rc.key = r.key; rc.txt = f.text:GetText() or ""; out[#out + 1] = rc end
      end
    end
    return out
  end
  local hh, most, txt = 0, 0, ""
  for i, lanes in pairs(S.hitLanes or {}) do
    local l = laneRects(lanes)
    hh = hh + count(l)
    if i == 1 then
      most = #l
      for _, rc in ipairs(l) do if rc.key == "hit" then txt = rc.txt end end
    end
  end
  local board = {}
  for f in pairs(S.view.textActive or {}) do
    if f:IsShown() and (f:GetAlpha() or 0) >= 0.05 then
      local rc = rect(f.text)
      if rc then board[#board + 1] = rc end
    end
  end
  local bn = S.banner
  local banner = nil
  if bn:IsShown() and (bn:GetAlpha() or 0) >= 0.05 then
    banner = union(rect(bn.text), (bn.sub:GetText() or "") ~= "" and rect(bn.sub) or nil)
  end
  local onBanner = 0
  for _, rc in ipairs(board) do if clash(rc, banner) then onBanner = onBanner + 1 end end
  local hp = laneRects(S.hpLanes)
  local label = rect(S.hp.label)
  local onBar = 0
  for _, rc in ipairs(hp) do if clash(rc, label) then onBar = onBar + 1 end end
  return table.concat({ hh, most, txt, #board, count(board), onBanner, banner and 1 or 0, count(hp), onBar }, "|")`;

// Five vertical matches side by side (Fire, Frost, Nature, Holy, Shadow), so five combo labels pop next to one
// another, and the five-colour team sends five attacks at enemy 1 (the target). Dragging 30 -> 29 keeps them.
const FIVE_COLUMNS = ['FINLDH', 'FINLDL', 'FINLDH', 'HDLNIF', 'DLHIFN'];
function overlayTurn(qa) {
  qa.lua1(`local G = PP_NS.Game
    if not PP_PROBE.moveWrapped then
      PP_PROBE.moveWrapped = true
      local orig = G.submitMove
      G.submitMove = function(...) local a, b, c = orig(...); PP_PROBE.lastEvents = a; return a, b, c end
    end
    local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; r.tutorial = nil
    for _, e in ipairs(r.enemies) do if not e.dead then e.hp, e.maxHp, e.def = 60000, 60000, 0 end end
    r.board = PP_NS.Board.fromRows({ "${FIVE_COLUMNS.join('","')}" })
    G.setTarget(PuzzlesPeonsDB, 1)
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.advance(50);
  qa.drag([30, 29]);
  const o = { hh: 0, most: 0, txt: '', board: 0, bb: 0, onBanner: 0, banner: 0, hpc: 0, onBar: 0, left: null };
  for (let t = 0; t < 10000; t += 20) {
    qa.advance(20);
    const busy = qa.battleBusy();
    const v = String(qa.lua1(OVERLAY_SAMPLE)).split('|');
    const n = v.map(Number);
    o.hh = Math.max(o.hh, n[0]); o.most = Math.max(o.most, n[1]); if (v[2]) o.txt = v[2];
    o.board = Math.max(o.board, n[3]); o.bb = Math.max(o.bb, n[4]); o.onBanner = Math.max(o.onBanner, n[5]);
    o.banner = Math.max(o.banner, n[6]); o.hpc = Math.max(o.hpc, n[7]); o.onBar = Math.max(o.onBar, n[8]);
    if (!busy) { o.left = { labels: n[3], banner: n[6] }; break; }
  }
  // What the core says landed on enemy 1: hits, their total, and whether WEAK! or RESIST hits were among them.
  const [hits, total, tags] = String(qa.lua1(`local n, sum, tags = 0, 0, ""
    for _, ev in ipairs(PP_PROBE.lastEvents or {}) do
      if ev.type == "attack" then
        for _, t in ipairs(ev.targets or {}) do
          if t.enemy == 1 and not t.absorbed and not t.nullified then
            n = n + 1; sum = sum + (t.amount or 0)
            if t.mult == "strong" and not tags:find("W") then tags = tags .. "W" end
            if t.mult == "weak" and not tags:find("R") then tags = tags .. "R" end
          end
        end
      end
    end
    return n .. "|" .. PP_NS.Util.fmtInt(sum) .. "|" .. tags`)).split('|');
  o.hits = Number(hits); o.total = total; o.tags = tags;
  qa.settle();
  return o;
}

function overlaySetup(q) {
  q.chooseStarter('kobold');
  setupTeam(q, ['fire_elemental', 'water_elemental', 'earth_elemental', 'human_peasant', 'defias_bandit'], 30);
  q.startDungeon('elwynn');
}

// The team HP bar with four status chips at 20% HP, and a bound card and a ready card (state set-up), measured
// as the screen shows it (setup = false: measure only, e.g. right after a /reload).
function hpRowAndCards(qa, setup = true) {
  if (setup) {
    qa.lua1(`local r = PuzzlesPeonsDB.run
      r.status = { buffs = { { attr = "frost", atkMult = 1.5, turns = 2 } }, poison = { dmg = 30, turns = 2 },
        shield = { reduce = 0.4, turns = 3 }, haste = { seconds = 1, turns = 2 } }
      r.hp = math.floor(r.maxHp * 0.2)
      r.team[1].cd = 0; r.team[1].bound = 0
      r.team[2].cd = 3; r.team[2].bound = 2
      PP_NS.Screens.battle._sync(false) return 1`);
    qa.advance(100);
  }
  return String(qa.lua1(`local S = ${BS}
    local function rect(fs)
      if not (fs and fs:IsVisible()) then return nil end
      local e = fs:GetEffectiveScale()
      return { fs:GetLeft() * e, fs:GetRight() * e, fs:GetTop() * e, fs:GetBottom() * e }
    end
    local function clash(a, b) return a and b and a[1] < b[2] - 0.5 and b[1] < a[2] - 0.5 and a[4] < b[3] - 0.5 and b[4] < a[3] - 0.5 end
    local chips, onFill, onLabel = 0, 0, 0
    local fill, label = rect(S.hp.fill), rect(S.hp.label)
    for _, set in ipairs({ S.debuffChips, S.buffChips }) do
      for _, c in ipairs(set.chips) do
        local rc = rect(c)
        if rc then
          chips = chips + 1
          if clash(rc, fill) then onFill = onFill + 1 end
          if clash(rc, label) then onLabel = onLabel + 1 end
        end
      end
    end
    local bar = rect(S.hp)
    local off = (label and bar) and math.abs((label[1] + label[2]) / 2 - (bar[1] + bar[2]) / 2) or 99
    local fillW = fill and (fill[2] - fill[1]) or 0
    -- Cards: the ribbon (READY or Bound) never sits on the tag, the level or the countdown badge.
    local cardClash = 0
    for k = 1, 2 do
      local c = S.cards[k]
      local ribbon = rect(c.ready) or rect(c.boundBar)
      for _, part in ipairs({ c.lead, c.level, c.cdbg, c.sub }) do
        if clash(ribbon, rect(part)) then cardClash = cardClash + 1 end
      end
      if clash(rect(c.lead), rect(c.level)) then cardClash = cardClash + 1 end
    end
    local ribbons = (S.cards[1].ready:IsVisible() and 1 or 0) + (S.cards[2].boundBar:IsVisible() and 1 or 0)
    return table.concat({ chips, onFill, onLabel, string.format("%.1f", off), string.format("%.1f", fillW / S.hp:GetEffectiveScale()),
      cardClash, ribbons }, "|")`)).split('|').map(Number);
}

scenario('overlays', 'battle overlays at full and minimal animation: five combo labels side by side never overlap each other or the combo total, and none is left when the board takes input again; five attackers on one enemy make one running total (no stacked numbers), equal to the core\'s; team-row numbers stay off the HP bar\'s numbers; with four chips at 20% HP the fill and the numbers stay clear of the chips; a bound and a ready card keep their ribbon off the tag, level and badges. The same checks see the overlaps with the old placement', (ctx) => {
  // The old placement: no merged hit numbers (they share rows when full) and board labels where they pop.
  const old = new QA('overlays-old', { seed: 1601, anim: 'minimal', mutate: [
    ['UI/Screens/Battle/Effects.lua', 'if style.merge and style.lanes and box then', 'if false then'],
    ['UI/Screens/Battle/Effects.lua', 'if found then clear(style.lanes, found) else hidden = true end', 'found = found or top'],
    ['UI/BoardView.lua', 'local spot = self:_labelSpot(x, y, tw * LABEL_PEAK / 2, th * LABEL_PEAK / 2, (life - 0.22) * 22)',
      'local spot = { x = x, y = y, l = 0, r = 0, t = 0, b = 0 }'],
  ] });
  overlaySetup(old);
  const before = overlayTurn(old);
  ctx.info.push(`old: ${before.hh} hit/hit, ${before.bb} label/label`);
  const quick = new QA('overlays-minimal', { seed: 1601, anim: 'minimal' });
  overlaySetup(quick);
  const fast = overlayTurn(quick);
  quick.harvest('overlays minimal');
  cov.add(quick.coverage(), 'overlays');
  const qa = ctx.make({ seed: 1601, anim: 'full' });
  overlaySetup(qa);
  const slow = overlayTurn(qa);
  for (const [anim, o] of [['minimal', fast], ['full', slow]]) {
    qa.check(o.hits >= 4, `${anim}: at least four attacks hit enemy 1 (${o.hits}, tags ${o.tags || 'none'})`);
    qa.check(o.hh === 0, `${anim}: no two hit numbers over one enemy overlap (${o.hh}, at most ${o.most} showing over enemy 1)`);
    qa.check(o.txt === o.total, `${anim}: enemy 1's number ends on the turn's total from the core (${o.txt} vs ${o.total})`);
    qa.check(o.board >= 2, `${anim}: several combo labels showed at once (${o.board})`);
    qa.check(o.bb === 0, `${anim}: no two combo labels overlap (${o.bb})`);
    qa.check(o.banner === 1 && o.onBanner === 0, `${anim}: the combo total showed with no label under it (${o.banner}, ${o.onBanner})`);
    qa.check(o.left && o.left.labels === 0 && o.left.banner === 0, `${anim}: nothing is left on the board when it takes input again (${JSON.stringify(o.left)})`);
    qa.check(o.hpc === 0 && o.onBar === 0, `${anim}: team-row texts never overlap each other or the HP numbers (${o.hpc}, ${o.onBar})`);
    ctx.info.push(`${anim}: ${o.hits} hits ${o.tags}, labels ${o.board}`);
  }
  qa.check(quick.failed === 0, `the minimal-animation world ran clean (${quick.failures.join('; ')})`);
  qa.check(before.hh > 0 && before.bb > 0, `the checks see the old overlaps (${before.hh} hit/hit, ${before.bb} label/label)`);
  const [chips, onFill, onLabel, off, fillW, cardClash, ribbons] = hpRowAndCards(qa);
  qa.check(chips === 4, `four status chips on the HP bar (${chips})`);
  qa.check(onFill === 0 && onLabel === 0, `no chip covers the fill or the HP numbers (${onFill}, ${onLabel})`);
  qa.check(fillW >= 12, `the 20% fill is visible (${fillW} px)`);
  qa.check(off <= 2, `the HP numbers stay centred on the bar (${off} px off)`);
  qa.check(ribbons === 2 && cardClash === 0, `the READY and Bound ribbons show and touch no tag, level or badge (${ribbons}, ${cardClash})`);
  // The same with a supply in the run (the bar is inset for the buttons), as the first screen after a /reload.
  qa.lua1('PuzzlesPeonsDB.run.supplies = { { key = "minor_healing_potion", used = false } } return 1');
  qa.reload(cov);
  qa.open();
  qa.advance(300);
  const [chips2, onFill2, onLabel2, off2, fillW2] = hpRowAndCards(qa, false);
  qa.check(qa.lua1(`return ${BS}.supplyBtns[1]:IsVisible()`) === true && chips2 === 4,
    `after /reload with a supply: the button and four chips show (${chips2})`);
  qa.check(onFill2 === 0 && onLabel2 === 0 && fillW2 >= 8 && off2 <= 2,
    `with the supply button the chips still keep off the fill and the numbers (${onFill2}, ${onLabel2}, fill ${fillW2} px, ${off2} px off)`);
  qa.checkIdle('battle after the overlay checks');
});

// The board foundation (#4): orb modifiers ride in the saved run and survive a /reload with the battle screen
// drawing the board, and a real move's board event reports each combo's count and shape.
scenario('foundation', 'board foundation: orb modifiers (board.mods) survive a /reload of a saved run without errors, and a real drag that makes exactly four in a line reports shape "four" in the turn\'s board event', (ctx) => {
  const qa = ctx.make({ seed: 1404 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp = 50000, 60000 end PP_NS.Screens.battle._sync(false) return 1');

  // A board laid out so that one drag makes exactly four Fire in the top row: F F F . with the fourth Fire
  // one row down under the gap, and nothing else that matches.
  qa.lua1(`local B = PP_NS.Board
    local b = B.fromRows({ "FFFINL", "LDIFLD", "NLDINL", "DINLDI", "LDINLD" })
    B.setMod(b, 1, "plus", 1)
    B.setMod(b, 9, "lock", 2)
    PuzzlesPeonsDB.run.board = b
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.check(qa.lua1('return PP_NS.Board.serialize(PuzzlesPeonsDB.run.board)').endsWith(';o=1:plus=1,9:lock=2'), 'the run board carries the modifiers');

  qa.reload();
  qa.open();
  qa.advance(300);
  qa.check(qa.screen() === 'battle', `the run resumes on the battle screen (got ${qa.screen()})`);
  qa.check(qa.lua1('local b = PuzzlesPeonsDB.run.board return PP_NS.Board.mod(b, 1, "plus") == 1 and PP_NS.Board.mod(b, 9, "lock") == 2') === true,
    'both modifiers survive the /reload');

  // The drag: pick up the Fire on row 2 col 4 (cell 10) and move it up into row 1 col 4 (cell 4).
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(db, path)
      local ev, why = orig(db, path)
      PP_PROBE.shapes = {}
      for _, e in ipairs(ev or {}) do
        if e.type == "board" then
          for _, step in ipairs(e.steps or {}) do
            for _, c in ipairs(step.combos or {}) do
              PP_PROBE.shapes[#PP_PROBE.shapes + 1] = c.type .. ":" .. tostring(c.count) .. ":" .. tostring(c.shape)
            end
          end
        end
      end
      return ev, why
    end return 1`);
  qa.drag([10, 4]);
  qa.settle();
  const shapes = qa.lua1('return table.concat(PP_PROBE.shapes or {}, ",")') || '';
  qa.check(shapes.split(',')[0] === 'fire:4:four', `the first combo is four Fire, shape "four" (${shapes})`);
  qa.check(qa.lua1('return PP_NS.Board.mod(PuzzlesPeonsDB.run.board, 1, "plus")') == null, 'the matched enhanced orb took its modifier with it');
});

// Starting over from Settings: two confirmations, everything gone, settings and the window kept, the starter
// screen next, and a new game that plays. "Keep my game" at either step changes nothing.
scenario('startover', 'Settings > Start over through the real buttons: Keep my game at each step changes nothing; Delete and start over wipes the profile, the run and Candles, keeps the settings, opens the starter screen, and a new squad plays; earlier Candle grants do not pay again; the section fits at UI scale 0.64 and 1.0', (ctx) => {
  const qa = ctx.make({ seed: 5300 });
  qa.chooseStarter('kobold');
  qa.lua1(`local db = PuzzlesPeonsDB; db.profile.gold = 4321; db.profile.tutorial.drag = true
    db.settings.reopenAfterCombat = true
    PP_NS.Economy.grant(db, "boss", "b:1-A:1144", 3, 1795017600)
    return 1`);
  qa.startDungeon('elwynn');
  qa.settle();
  const S = 'PP_PROBE.screens.settings';
  const toSettings = () => { qa.lua1('PP_NS.UI.Show("settings"); return 1'); qa.advance(300); };
  toSettings();
  qa.check(qa.screen() === 'settings', `Settings is open (${qa.screen()})`);
  // The section fits inside the window, above the footer.
  const sect = qa.lua1(`local b = ${S}.restart; local p = PuzzlesPeonsFrame.content
    return string.format("%.1f,%.1f,%.1f,%.1f", b:GetBottom(), p:GetBottom(), b:GetRight(), p:GetRight())`).split(',').map(Number);
  qa.check(sect[0] > sect[1] && sect[2] <= sect[3] + 0.5, `the Start over button is inside the window (${sect.join(', ')})`);
  qa.check(/This cannot be undone\./.test(qa.tipOf(`${S}.restart`)), 'its tooltip says it cannot be undone');
  qa.unhover();

  // Step one, then Keep my game: nothing changes.
  qa.clickRegion(`${S}.restart`, 'Start over');
  qa.advance(100);
  qa.check(qa.exact('Start over from scratch?').length > 0, 'the first confirmation is showing');
  qa.clickTopText('Keep my game'); qa.advance(200);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.gold') === 4321 && qa.lua1('return PuzzlesPeonsDB.run ~= nil') === true, 'Keep my game at step one changes nothing');

  // Step two, then Keep my game: nothing changes.
  qa.clickRegion(`${S}.restart`, 'Start over'); qa.advance(100);
  qa.clickTopText('Continue'); qa.advance(150);
  qa.check(qa.exact('Delete everything?').length > 0, 'the second confirmation is showing');
  qa.clickTopText('Keep my game'); qa.advance(200);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.gold') === 4321 && qa.lua1('return PuzzlesPeonsDB.run ~= nil') === true, 'Keep my game at step two changes nothing');

  // Both steps: everything goes.
  qa.clickRegion(`${S}.restart`, 'Start over'); qa.advance(100);
  qa.clickTopText('Continue'); qa.advance(150);
  qa.clickTopText('Delete and start over'); qa.advance(600);
  qa.check(qa.screen() === 'starter', `the starter screen is next (${qa.screen()})`);
  qa.check(qa.lua1('local db = PuzzlesPeonsDB; return db.run == nil and db.lastResult == nil and db.profile.starter == nil and next(db.profile.collection) == nil') === true,
    'the run, the result, the starter and the collection are gone');
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === 0, 'the Candles are gone');
  qa.check(qa.lua1('return PuzzlesPeonsDB.settings.reopenAfterCombat') === true, 'the settings stay');
  qa.check(qa.lua1('local e = PP_NS.Economy.grant(PuzzlesPeonsDB, "boss", "b:1-A:1144", 3, 1795017700); return #e') === 0, 'a boss already paid before starting over does not pay again');

  // The reset survives a /reload, and a new game plays.
  qa.reload();
  // chooseStarter opens the window and checks the starter screen is first.
  qa.chooseStarter('murloc');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.starter') === 'murloc', 'a new squad is chosen');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  qa.startDungeon('elwynn');
  qa.check(qa.screen() === 'battle', `and a new run starts (${qa.screen()})`);
  qa.hoverSweep();
});

scenario('collection', 'the Team screen\'s collection toolbar through the real UI: a colour filter keeps creatures of that first or second colour and counts them in the title, a second click shows all, Sort steps through its orders (each one checked against the data), both survive a /reload, an empty filter says so, and a creature opened from Home\'s Next line lifts a filter that hides it', (ctx) => {
  const qa = ctx.make({ seed: 909 });
  qa.chooseStarter('murloc');
  qa.lua1(`PuzzlesPeonsDB.profile.tutorial.drag = true
    for _, k in ipairs({ "hogger", "kobold_miner", "defias_pillager", "black_whelp", "riverpaw_runt" }) do
      if PP_NS.Creatures[k] then PP_PROBE.give(k, 3) end
    end
    return 1`);
  qa.mustClickText('Team'); qa.advance(300);
  const T = 'PP_PROBE.screens.team';
  const owned = qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.profile.collection) do n = n + 1 end return n');
  const title = () => qa.lua1(`return ${T}.collectionTitle:GetText()`);
  const shownCells = () => qa.lua1(`local n = 0 for _, c in ipairs(${T}.grid.cells) do if c:IsVisible() then n = n + 1 end end return n`);
  qa.check(title() === `Collection (${owned})`, `the title counts the whole collection (${title()})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.settings.collectionSort .. "/" .. PuzzlesPeonsDB.settings.collectionFilter') === 'rarity/all', 'a new save sorts by rarity with no filter');
  checkTeamLayout(qa, 'collection toolbar');

  // Filter: Frost. Every creature left has Frost as its first or second colour, and the title counts them.
  const chip = (i) => `${T}.collectionBar.chips[${i}]`;
  let tip = qa.tipOf(chip(2));
  qa.check(/^Show Frost only/.test(tip), `the Frost orb's tooltip says what it does (${tip})`);
  qa.clickRegion(chip(2), 'the Frost filter');
  qa.unhover();
  const frost = qa.lua1(`local n, bad = 0, 0 for _, e in ipairs(${T}.grid.items) do local d = PP_NS.Creatures[e.key]
    n = n + 1 if d.attr ~= "frost" and d.sub ~= "frost" then bad = bad + 1 end end return n .. "/" .. bad`);
  const [nFrost, bad] = frost.split('/').map(Number);
  qa.check(nFrost > 0 && nFrost < owned && bad === 0, `the Frost filter keeps only Frost creatures (${frost} of ${owned})`);
  qa.check(title() === `Collection (${nFrost} of ${owned})`, `the title says how many are shown (${title()})`);
  qa.check(shownCells() === Math.min(nFrost, 21), `the grid shows exactly those (${shownCells()})`);
  tip = qa.tipOf(chip(2));
  qa.check(/^Frost only/.test(tip) && /show every creature again/.test(tip), `the lit orb's tooltip says a click clears it (${tip})`);
  qa.unhover();

  // Sort: every order is checked against the creature data, with the filter still on.
  const sorts = qa.lua1('local o = {} for _, s in ipairs(PP_NS.UI.Data.COLLECTION_SORTS) do o[#o + 1] = s.key .. "=" .. s.label end return table.concat(o, ",")').split(',');
  for (let k = 1; k <= sorts.length; k++) {
    qa.clickRegion(`${T}.collectionBar.sort`, 'Sort');
    qa.unhover();
    const [key, label] = sorts[k % sorts.length].split('=');
    qa.check(qa.lua1('return PuzzlesPeonsDB.settings.collectionSort') === key, `Sort steps to ${key}`);
    qa.check(qa.lua1(`return ${T}.collectionBar.sort.label:GetText()`) === `Sort: ${label}`, `the button reads "Sort: ${label}"`);
    const ok = qa.lua1(`local items = ${T}.grid.items local C = PP_NS.Creatures
      local R = { fire = 1, frost = 2, nature = 3, holy = 4, shadow = 5 }
      for i = 2, #items do local a, b = items[i - 1], items[i] local da, db = C[a.key], C[b.key]
        local good
        if "${key}" == "level" then good = (a.level or 1) >= (b.level or 1)
        elseif "${key}" == "attr" then good = R[da.attr] <= R[db.attr]
        elseif "${key}" == "family" then good = PP_NS.UI.Data.familyName(da.family) <= PP_NS.UI.Data.familyName(db.family)
        elseif "${key}" == "new" then good = a.uid > b.uid
        else good = (da.rarity or 0) >= (db.rarity or 0) end
        if not good then return a.key .. " before " .. b.key end
        if da.attr ~= "frost" and da.sub ~= "frost" then return "filter lost" end
      end return "ok"`);
    qa.check(ok === 'ok', `the grid follows "${label}" and keeps the filter (${ok})`);
  }
  // Both choices are settings: they survive a reload.
  qa.lua1('PuzzlesPeonsDB.settings.collectionSort = "level"; return 1');
  qa.reload();
  qa.open(); qa.mustClickText('Team'); qa.advance(300);
  qa.check(qa.lua1('return PuzzlesPeonsDB.settings.collectionFilter') === 'frost' && title() === `Collection (${nFrost} of ${owned})`, `after /reload the Frost filter is still on (${title()})`);
  qa.check(qa.lua1(`return ${T}.collectionBar.sort.label:GetText()`) === 'Sort: Level', 'and the order is still Level');

  // A second click on the lit orb shows everything again.
  qa.clickRegion(chip(2), 'the Frost filter again');
  qa.unhover();
  qa.check(title() === `Collection (${owned})` && qa.lua1('return PuzzlesPeonsDB.settings.collectionFilter') === 'all', `a second click clears the filter (${title()})`);

  // A colour nobody has: the grid is empty and the how-to line says so.
  const none = qa.lua1(`local have = {} for _, e in pairs(PuzzlesPeonsDB.profile.collection) do local d = PP_NS.Creatures[e.key]
    have[d.attr] = true if d.sub then have[d.sub] = true end end
    for i, a in ipairs(PP_NS.UI.Data.COLLECTION_FILTERS) do if not have[a] then return i end end return 0`);
  if (none > 0) {
    qa.clickRegion(chip(none), 'a colour with no creatures');
    qa.unhover();
    qa.check(shownCells() === 0, 'the grid is empty');
    const hint = qa.lua1(`return ${T}.collectionHint:IsVisible() and ${T}.collectionHint:GetText() or ""`);
    qa.check(/^No \w+ creatures yet\. Click the lit orb to show all creatures.$/.test(hint), `and the how-to line says so (${hint})`);
    qa.clickRegion(chip(none), 'the same colour again');
    qa.unhover();
  } else {
    ctx.info.push('collection: every colour is owned, the empty-filter line was not shown');
  }

  // An armed slot changes the how-to line.
  qa.clickRegion(`${T}.slots[2]`, 'team slot 2');
  qa.check(qa.lua1(`return ${T}.collectionHint:IsVisible() and ${T}.collectionHint:GetText()`) === 'Pick a creature for slot 2', 'an armed slot changes the how-to line');
  qa.clickRegion(`${T}.slots[2]`, 'team slot 2 again');

  // Opened on a creature that the filter hides (Home's Next line does this): the filter is lifted.
  const hogger = qa.lua1('return PP_PROBE.uidOf("hogger")');
  qa.lua1('PuzzlesPeonsDB.settings.collectionFilter = "frost"; return 1');
  qa.mustClickText('Dungeons'); qa.advance(300);
  qa.lua1(`PP_NS.UI.Show("team", ${hogger}); return 1`);
  qa.advance(200);
  qa.check(qa.lua1('return PuzzlesPeonsDB.settings.collectionFilter') === 'all' && qa.lua1(`return ${T}.selected`) === hogger, 'opening the Team screen on Hogger lifts the Frost filter and selects him');
  qa.check(qa.lua1(`for _, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and c.info.uid == ${hogger} then return true end end return false`) === true, 'and his card is in view');
  qa.hoverSweep();
});

scenario('teams', 'saved teams through the real UI: "+ New" saves a copy, edits stay in the copy, tabs switch on Team and on Home, the Restricted medal says which team qualifies, a run takes the active team, nothing switches mid-run, /reload keeps it all, Clear frees a place', (ctx) => {
  const qa = ctx.make({ seed: 707 });
  qa.chooseStarter('peon');
  if (!qa.check(qa.lua1('local G = PP_NS.Game; return G.setActiveTeam ~= nil and G.copyTeam ~= nil and G.clearTeam ~= nil and G.restrictedCheck ~= nil') === true, 'the core has saved teams')) return;
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  qa.check(qa.lua1('return #PuzzlesPeonsDB.profile.teams') === 5 && activeTeam(qa) === 1, 'a new save has five team places and team 1 active');
  const squad = teamOf(qa, 1);

  // --- One team: Home keeps its "Your team" title, and the Restricted medal judges that team.
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.team.tabs:IsShown()`) === false && qa.exact('Your team').length === 1, 'with one team Home shows the title, no tabs');
  let tip = qa.tipOf(restrictedMedal(qa, 'elwynn'));
  qa.check(/No Fire creatures/.test(tip) && /Your team does not qualify: Gnome Tinker\./.test(tip), `the Restricted medal names who breaks the rule (${tip})`);
  qa.check(!/qualifies/.test(tip), 'and offers no other team while there is none');
  qa.unhover();
  checkHomeTeamRow(qa, 'home, one team');

  // --- Team screen: five tabs, the first lit, the rest free; "+ New" saves a copy and switches to it.
  qa.mustClickText('Team'); qa.advance(300);
  qa.check(qa.lua1(`local n = 0 for _, t in ipairs(${TEAMS}.tabs.tabs) do if t:IsVisible() then n = n + 1 end end return n`) === 5, 'the Team screen shows five team tabs');
  qa.check(qa.lua1(`return (${teamTab(1)}.label:GetText() or "") .. "|" .. (${teamTab(2)}.label:GetText() or "") .. "|" .. (${teamTab(5)}.label:GetText() or "")`) === '1|+ New|', 'team 1 is numbered, the first free place reads "+ New", the others are blank');
  qa.check(qa.lua1(`return ${TEAMS}.tabsHint:IsVisible() and not ${TEAMS}.clearTeam:IsVisible()`) === true, 'one team: the hint shows, Clear does not');
  checkTeamLayout(qa, 'team, one team');
  tip = qa.tipOf(teamTab(1));
  qa.check(tip.startsWith('Team 1 | Leader: Orc Peon') && /This is the team you take into dungeons\./.test(tip), `the current tab's tooltip lists the team (${tip})`);
  tip = qa.tipOf(teamTab(2));
  qa.check(tip.startsWith('Team 2 (empty)') && /Click to save a copy of Team 1 here and switch to the copy\./.test(tip), `a free tab's tooltip says what a click does (${tip})`);
  qa.clickRegion(teamTab(2), 'the + tab of team 2');
  qa.unhover();
  qa.check(activeTeam(qa) === 2 && teamOf(qa, 2) === squad && teamOf(qa, 1) === squad, `team 2 is a copy of team 1 and is active (${teamOf(qa, 2)})`);
  qa.check(teamMessage(qa) === 'Team 2 starts as a copy of Team 1. Change it as you like.', `the message says so (${teamMessage(qa)})`);
  qa.check(qa.lua1(`return ${teamTab(2)}.label:GetText()`) === '2' && qa.lua1(`return ${teamTab(2)}.team.active`) === true, 'tab 2 is numbered and lit');
  qa.check(qa.lua1(`return ${TEAMS}.clearTeam:IsVisible() and not ${TEAMS}.tabsHint:IsVisible()`) === true, 'two teams: Clear shows, the hint is gone');
  qa.check(qa.lua1(`return ${TEAMS}.selected`) === Number(squad.split(',')[0]), 'the panel shows the new team\'s leader');

  // --- Edit the copy: the Gnome Tinker (Fire) leaves team 2 only.
  const tinker = qa.lua1('return PP_PROBE.uidOf("gnome_tinker")');
  const tinkerSlot = squad.split(',').indexOf(String(tinker)) + 1;
  qa.clickRegion(`${TEAMS}.slots[${tinkerSlot}]`, 'the Gnome Tinker\'s slot');
  qa.clickRegion(`${TEAMS}.detail.addRemove`, 'Remove');
  qa.unhover();
  qa.check(teamOf(qa, 2).split(',')[tinkerSlot - 1] === 'nil' && teamOf(qa, 1) === squad, `the Tinker left team 2, team 1 is untouched (${teamOf(qa, 2)} / ${teamOf(qa, 1)})`);
  const team2 = teamOf(qa, 2);
  // An armed slot is forgotten when the team changes.
  qa.clickRegion(`${TEAMS}.slots[${tinkerSlot}]`, 'the empty slot');
  qa.check(qa.lua1(`return ${TEAMS}.armed`) === tinkerSlot, 'the empty slot is armed');
  checkTeamLayout(qa, 'team, two teams, a slot armed');
  qa.clickRegion(teamTab(1), 'tab 1');
  qa.unhover();
  qa.check(activeTeam(qa) === 1 && qa.lua1(`return ${TEAMS}.armed`) == null, 'tab 1 switches to team 1 and disarms the slot');
  qa.check(qa.lua1(`return ${TEAMS}.slots[${tinkerSlot}].info.uid`) === tinker && teamMessage(qa) === 'Team 1 is your team now.', `the slots show team 1 again (${teamMessage(qa)})`);
  qa.check(teamOf(qa, 1) === squad && teamOf(qa, 2) === team2, 'switching changes neither team');
  qa.clickRegion(teamTab(2), 'tab 2');
  qa.check(activeTeam(qa) === 2 && qa.lua1(`return ${TEAMS}.slots[${tinkerSlot}].info`) == null, 'tab 2 switches back; its slot is empty');
  qa.unhover();

  // --- Home: tabs in the team panel; the medal's verdict follows the active team.
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.team.tabs:IsVisible() and not ${HOME}.team.title:IsVisible()`) === true, 'with two teams Home shows tabs in the title\'s place');
  qa.check(qa.lua1(`return ${homeTab(2)}.team.active`) === true && qa.lua1(`return ${HOME}.team.tabs:TabOf(3)`) == null, 'tab 2 is lit; free places are not listed on Home');
  checkHomeTeamRow(qa, 'home, two teams');
  tip = qa.tipOf(restrictedMedal(qa, 'elwynn'));
  qa.check(/Team 2 qualifies\./.test(tip) && !/does not qualify/.test(tip), `team 2 qualifies for No Fire (${tip})`);
  qa.check(qa.lua1('return PP_NS.Game.restrictedCheck(PuzzlesPeonsDB, "elwynn").met') === true, 'and the core agrees');
  tip = qa.tipOf(homeTab(1));
  qa.check(tip.startsWith('Team 1 | Leader: Orc Peon') && /Click to switch to this team\./.test(tip), `a Home tab's tooltip lists that team (${tip})`);
  qa.clickRegion(homeTab(1), 'Home tab 1');
  qa.unhover();
  qa.check(activeTeam(qa) === 1 && qa.lua1(`return ${HOME}.team.cards[${tinkerSlot}].info.uid`) === tinker, 'Home tab 1 switches at once: the panel shows team 1');
  tip = qa.tipOf(restrictedMedal(qa, 'elwynn'));
  qa.check(/Team 1 does not qualify: Gnome Tinker\./.test(tip) && /Team 2 qualifies\. Switch to it in the team panel\./.test(tip), `the medal now points at team 2 (${tip})`);
  qa.unhover();
  qa.clickRegion(homeTab(2), 'Home tab 2');
  qa.unhover();
  qa.check(activeTeam(qa) === 2, 'Home tab 2 switches back');

  // --- A run takes the active team, and would earn the medal the tooltip promised.
  if (!qa.startDungeon('elwynn')) return;
  const shape = teamShape(qa);
  qa.check(shape === '3:orc_peon,human_peasant,forsaken_gravedigger', `the run is team 2 (${shape})`);
  qa.check(qa.lua1(`for _, id in ipairs(PP_NS.Progression.medalsMet("elwynn", PuzzlesPeonsDB.run)) do if id == "restricted" then return true end end return false`) === true, 'a win with this run earns Restricted');
  qa.drag(qa.plan()); qa.settle();

  // --- Mid-run nothing switches: Home's tab, the Team tabs, "+" and Clear all refuse.
  qa.mustClickText('Menu'); qa.advance(200);
  toHome(qa);
  qa.clickRegion(homeTab(1), 'Home tab 1 during the run');
  qa.check(activeTeam(qa) === 2 && /You can't change the team during a run\./.test(plain(qa.lua1(`return ${HOME}.message.text:GetText()`))), 'Home refuses the switch and says why');
  qa.unhover();
  checkHomeTeamRow(qa, 'home, two teams, run in progress');
  qa.mustClickText('Team'); qa.advance(300);
  tip = qa.tipOf(teamTab(1));
  qa.check(/You can't change the team during a run\./.test(tip), `the other tab's tooltip says why it is locked (${tip})`);
  qa.clickRegion(teamTab(1), 'tab 1 during the run');
  qa.clickRegion(teamTab(3), 'the + tab during the run');
  qa.check(activeTeam(qa) === 2 && teamOf(qa, 3) === 'nil,nil,nil,nil,nil', 'the Team tabs refuse too: no switch, no new team');
  qa.check(teamMessage(qa) === "You can't change the team during a run.", `and say why (${teamMessage(qa)})`);
  qa.check(qa.lua1(`return ${TEAMS}.clearTeam:IsOn()`) === false, 'Clear is off during a run');
  qa.clickRegion(`${TEAMS}.clearTeam`, 'Clear during the run');
  qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === false && teamOf(qa, 2) === team2, 'a click on it asks nothing and clears nothing');
  qa.unhover();

  // --- /reload mid-run: the teams, the active team and the run's team are all there.
  qa.reload(cov);
  qa.check(activeTeam(qa) === 2 && teamOf(qa, 1) === squad && teamOf(qa, 2) === team2, `teams survive /reload (active ${activeTeam(qa)}: ${teamOf(qa, 1)} / ${teamOf(qa, 2)})`);
  qa.check(qa.runExists() && teamShape(qa) === shape, `and so does the run's team (${qa.runExists() ? teamShape(qa) : 'no run'})`);
  qa.check(qa.lua1('local p, ok = PuzzlesPeonsDB.profile, true; for i, m in ipairs(PuzzlesPeonsDB.run.team) do ok = ok and PP_NS.Profile.teamUids(p)[i] == m.uid end return ok') === true, 'the run\'s members are the active team\'s');
  qa.open();
  abandonRun(qa);
  qa.leaveResults('Continue');

  // --- Five teams: every place filled from the tabs, then Home with five tabs.
  qa.mustClickText('Team'); qa.advance(300);
  for (const i of [3, 4, 5]) { qa.clickRegion(teamTab(i), `the + tab of team ${i}`); qa.unhover(); }
  qa.check(activeTeam(qa) === 5 && teamOf(qa, 5) === team2 && teamOf(qa, 3) === team2, 'three more copies, each of the team that was current');
  qa.check(qa.lua1(`return ${TEAMS}.tabs.saved`) === 5 && qa.exact('+').filter((r) => r.parent && r.parent.team).length === 0, 'five numbered tabs, no free place left');
  checkTeamLayout(qa, 'team, five teams');
  qa.hoverSweep();
  toHome(qa);
  qa.check(qa.lua1(`local n = 0 for _, t in ipairs(${HOME}.team.tabs.tabs) do if t:IsVisible() then n = n + 1 end end return n`) === 5, 'Home shows five tabs');
  checkHomeTeamRow(qa, 'home, five teams');
  tip = qa.tipOf(restrictedMedal(qa, 'elwynn'));
  qa.check(/Team 5 qualifies\./.test(tip), `the active copy qualifies (${tip})`);
  qa.clickRegion(homeTab(1), 'Home tab 1');
  tip = qa.tipOf(restrictedMedal(qa, 'elwynn'));
  qa.check(/Team 2, Team 3, Team 4 and Team 5 qualify\. Switch to one in the team panel\./.test(tip), `from team 1 the medal lists every team that would do (${tip})`);
  qa.unhover();
  qa.hoverSweep();

  // --- Clear: asks first, frees the place, hands over to the nearest saved team.
  qa.mustClickText('Team'); qa.advance(300);
  qa.clickRegion(teamTab(4), 'tab 4');
  qa.unhover();
  qa.clickRegion(`${TEAMS}.clearTeam`, 'Clear');
  qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === true && qa.exact('Clear Team 4?').length === 1, 'Clear asks first');
  qa.clickTopText('Keep it'); qa.advance(100);
  qa.check(teamOf(qa, 4) === team2 && activeTeam(qa) === 4, '"Keep it" keeps the team');
  qa.clickRegion(`${TEAMS}.clearTeam`, 'Clear');
  qa.clickTopText('Clear'); qa.advance(100);
  qa.unhover();
  qa.check(teamOf(qa, 4) === 'nil,nil,nil,nil,nil' && activeTeam(qa) === 3, `team 4 is free and team 3 took over (active ${activeTeam(qa)})`);
  qa.check(teamMessage(qa) === 'Team 4 cleared. Team 3 is your team now.', `the message says so (${teamMessage(qa)})`);
  qa.check(qa.lua1(`return ${teamTab(4)}.label:GetText()`) === '+ New', 'tab 4, the first free place, reads "+ New" again');
  qa.check(qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.profile.collection) do n = n + 1 end return n') === 4, 'the creatures are still in the collection');
  for (const i of [3, 5, 2]) {
    qa.clickRegion(teamTab(i), `tab ${i}`);
    qa.clickRegion(`${TEAMS}.clearTeam`, `Clear team ${i}`);
    qa.clickTopText('Clear'); qa.advance(100);
    qa.unhover();
  }
  qa.check(activeTeam(qa) === 1 && teamOf(qa, 1) === squad && [2, 3, 4, 5].every((i) => teamOf(qa, i) === 'nil,nil,nil,nil,nil'), 'cleared down to team 1, which is as it was at the start');
  qa.check(qa.lua1(`return ${TEAMS}.tabsHint:IsVisible() and not ${TEAMS}.clearTeam:IsVisible()`) === true, 'one team again: the hint is back, Clear is gone');
  qa.check(qa.lua1('return select(2, PP_NS.Game.clearTeam(PuzzlesPeonsDB, 1))') === 'lastTeam', 'the core would not clear the last team anyway');
  qa.reload(cov);
  qa.check(activeTeam(qa) === 1 && teamOf(qa, 1) === squad && qa.lua1('return #PuzzlesPeonsDB.profile.teams') === 5, 'the cleared places survive /reload as free places');
  qa.open();
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.team.tabs:IsShown()`) === false && qa.exact('Your team').length === 1, 'Home is back to "Your team"');
  qa.checkIdle('home after the team changes');
  qa.harvest('teams');
});

// --- Out-of-battle fit: card levels and tooltips (UI polish 2) ---------------------------------------------------
// Every creature card built from here on, kept by the probe (cards are made when a screen is first shown).
function trackCards(qa) {
  qa.lua1(`local W = PP_NS.Widgets; PP_CARDS = {}
    local make = W.CreatureCard
    W.CreatureCard = function(...) local c = make(...); PP_CARDS[#PP_CARDS + 1] = c; return c end
    return 1`);
}
// No visible card's level text runs under its skill pips or past its own edge. Returns how many were checked.
function checkCardLevels(qa, where) {
  const bad = qa.lua1(`local out, n = {}, 0
    for _, c in ipairs(PP_CARDS) do
      local t = c.level:GetText()
      if c:IsVisible() and t and t ~= "" then
        n = n + 1
        local k = c.level:GetEffectiveScale()
        local l = c.level:GetLeft()
        local r = l + c.level:GetStringWidth()
        local edge = c.art:GetRight() - 2
        local lo, hi = c.level:GetBottom(), c.level:GetTop()
        for _, pip in ipairs(c.pips) do
          if pip:IsVisible() and pip:GetLeft() < r - 0.5 and pip:GetRight() > l + 0.5 and pip:GetBottom() < hi - 0.5 and pip:GetTop() > lo + 0.5 then
            out[#out + 1] = t .. " (size " .. c.size .. ") under a pip"
          end
        end
        if r > edge + 0.5 then out[#out + 1] = t .. " (size " .. c.size .. ") past the card edge" end
      end
    end
    PP_CARDS_N = n
    return table.concat(out, "; ")`);
  const n = qa.lua1('return PP_CARDS_N');
  qa.check(bad === '', `${where}: no card level is covered (${n} cards checked) ${bad}`);
  return n;
}
// The tooltip now showing with the right-hand text of its double lines (#117: the cooldown, the level), one string:
// "left  right | left | ...", colour codes stripped. qa.tip() reads the left text only.
function tipFull(qa) {
  const t = qa.w.getFrame('GameTooltip');
  if (!t || !t.isVisible() || !t.lines) return '';
  const strip = (x) => String(x || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '');
  return t.lines.map((l) => strip(l.left) + (l.right ? `  ${strip(l.right)}` : '')).join(' | ');
}
// The tooltip now showing ends inside the screen. Returns its line count (0 when hidden).
function tipInside(qa, where) {
  const t = qa.w.getFrame('GameTooltip');
  if (!t || !t.isVisible()) return 0;
  const r = qa.w.uiRect(t);
  const W = qa.w.uiRect(qa.w.UIParent || qa.w.getFrame('UIParent'));
  const inside = r && W && r.bottom >= W.bottom - 0.5 && r.top <= W.top + 0.5 && r.left >= W.left - 0.5 && r.right <= W.right + 0.5;
  if (!inside) qa.check(false, `${where}: the tooltip "${qa.tip().slice(0, 60)}" (${t.lines.length} lines) ends inside the screen`);
  return t.lines.length;
}
// Moves the mouse over the window in a fine grid and checks every tooltip that shows. Returns { shown, worst }.
function tipSweep(qa, where, step = 12) {
  const f = qa.w.getFrame('PuzzlesPeonsFrame');
  const r = f && f.isVisible() && qa.w.uiRect(f);
  let shown = 0, worst = 0, failsBefore = qa.failed;
  if (!r) return { shown, worst };
  for (let y = r.top - 4; y > r.bottom; y -= step) {
    for (let x = r.left + 4; x < r.right; x += step) {
      qa.w.mouseMove(x, y); qa.w.advance(16);
      const n = tipInside(qa, `${where} at ${Math.round(x)},${Math.round(y)}`);
      if (n) { shown++; worst = Math.max(worst, n); }
      if (qa.failed - failsBefore > 3) { qa.unhover(); return { shown, worst }; }   // one bad tooltip, many points
    }
  }
  qa.unhover();
  qa.check(shown > 0, `${where}: the sweep raised tooltips (${shown}, longest ${worst} lines)`);
  return { shown, worst };
}

scenario('fit', 'out-of-battle fit: no card level hidden by its skill pips (team slots, collection, Home strip, recruits), every tooltip a fine hover sweep raises on Home (normal, Heroic, locked, picker, supplies), Team and Results ends inside the screen, and W.Tooltip moves a tall one up with the screen clamp off, at UI scale 1.0 and 0.64', (ctx) => {
  for (const uiScale of [1.0, 0.64]) {
    const qa = ctx.make({ seed: 818, uiScale });
    const at = `scale ${uiScale}`;
    trackCards(qa);
    qa.chooseStarter('peon');
    checkCardLevels(qa, `${at}, after the starter reveal`);
    // A late save: two-digit levels, skill pips, every dungeon open, some cleared with Heroic open, a contract.
    setupTeam(qa, ['orc_peon', 'human_peasant', 'gnome_tinker', 'forsaken_gravedigger', 'hogger'], 23,
      `local n = 0
       for key, def in pairs(PP_NS.Creatures) do
         if not def.evolvedFrom then n = n + 1; local uid = PP_PROBE.give(key, 10 + n % 14, n % 3) end
       end
       for _, k in ipairs({ "elwynn", "westfall", "deadmines" }) do p.dungeons[k].clears = 2; p.dungeons[k].best = 14; p.medals[k] = { cleared = true } end
       p.dungeons.shadowfang.clears = 0
       p.dungeons.gnomeregan = nil
       p.contract = { key = "timber_wolf", progress = 1, need = 3 }
       p.gold = 5000; p.bag.minor_healing_potion = 1
       for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint" }) do p.tutorial[k] = true end`);
    qa.lua1('local p = PuzzlesPeonsDB.profile; for _, e in pairs(p.collection) do if e.key == "orc_peon" or e.key == "hogger" then e.skill = 2 end end; return 1');

    // --- Home: normal faces, then the locked card, then every Heroic face.
    toHome(qa);
    checkCardLevels(qa, `${at}, Home team strip`);
    const L = `${HOME}.list`;
    for (const k of ['elwynn', 'deadmines', 'shadowfang', 'gnomeregan']) {
      const i = qa.homeCell(k);
      if (!i) continue;
      qa.hoverRegion(`${L}.cells[${i}]`);
      const n = tipInside(qa, `${at}, ${k} card`);
      const th = qa.w.uiRect(qa.w.getFrame('GameTooltip')).height, sh = qa.lua1('return UIParent:GetHeight()');
      ctx.info.push(`${at} ${k} card tooltip ${n} entries, ${Math.round(100 * th / sh)}% of the screen height`);
      qa.hoverRegion(`${L}.cells[${i}].start`); tipInside(qa, `${at}, ${k} Start`);
      qa.unhover();
    }
    tipSweep(qa, `${at}, Home`);
    for (const k of ['elwynn', 'westfall', 'deadmines']) {
      const i = qa.homeCell(k);
      if (i) qa.clickRegion(`${L}.cells[${i}].mode.halves[2]`, `${k} Heroic half`);
    }
    qa.unhover();
    for (const k of ['elwynn', 'westfall', 'deadmines']) {
      const i = qa.homeCell(k);
      if (!i) continue;
      qa.hoverRegion(`${L}.cells[${i}]`);
      ctx.info.push(`${at} ${k} Heroic tooltip ${tipInside(qa, `${at}, ${k} Heroic card`)} lines`);
    }
    qa.unhover();
    tipSweep(qa, `${at}, Home with Heroic faces`);

    // --- The contract picker and the shop.
    qa.mustClickText('Change'); qa.advance(100);
    if (pickerShown(qa)) {
      tipSweep(qa, `${at}, contract picker`);
      qa.lua1(`${HOME}.picker.list:ScrollTo(99); return 1`);
      tipSweep(qa, `${at}, contract picker scrolled`);
      qa.mustClickText('Cancel');
    }
    qa.mustClickText('Supplies'); qa.advance(100);
    if (shopShown(qa)) { tipSweep(qa, `${at}, Supplies`); qa.mustClickText('Done'); }

    // --- Team: the slots, the collection top and bottom.
    qa.unhover();
    qa.mustClickText('Team'); qa.advance(300);
    checkCardLevels(qa, `${at}, Team (slots and collection top)`);
    tipSweep(qa, `${at}, Team`);
    qa.lua1(`${TEAMS}.grid:ScrollTo(99); return 1`); qa.advance(50);
    checkCardLevels(qa, `${at}, Team (collection bottom)`);
    tipSweep(qa, `${at}, Team, collection bottom`);
    // W.Tooltip's own repositioning, with the emulator's screen clamp off (the client's GameTooltip is
    // clamped too, but the widget must not rely on it): a card on the bottom row docks its tall tooltip
    // level with itself, and the widget moves it up until it ends inside the screen.
    qa.lua1('GameTooltip:SetClampedToScreen(false); return 1');
    const low = qa.lua1(`local best, bi for i, c in ipairs(${TEAMS}.grid.cells) do
        if c:IsVisible() and c.info and (not best or c:GetBottom() < best) then best, bi = c:GetBottom(), i end
      end return bi`);
    if (qa.check(!!low, `${at}: a collection card on the bottom row`)) {
      qa.hoverRegion(`${TEAMS}.grid.cells[${low}]`);
      qa.check(tipInside(qa, `${at}, unclamped tooltip of the lowest collection card`) > 0, `${at}: the lowest card raised its tooltip`);
      qa.unhover();
    }
    qa.lua1('GameTooltip:SetClampedToScreen(true); return 1');

    // --- Results: the fullest win with recruits (one a duplicate at max skill).
    showResult(qa, `r.result = "victory"; r.hp = 900; r.xp = 300; r.gold = 700; r.firstClear = true; r.turns = 19
      r.items = { "vancleef_bandana" }; r.unlocked = "westfall"
      local a = ns.Profile.recruit(p, "defias_pillager", r.runId); a.key = "defias_pillager"
      local b = ns.Profile.recruit(p, "black_whelp", r.runId); b.key = "black_whelp"
      local c = ns.Profile.recruit(p, "hogger", r.runId); c.key = "hogger"
      r.recruits = { a, b, c }
      r.medals = { { id = "cleared", name = "Cleared", gold = 150, dungeon = "deadmines" } }
      r.medalsMissed = { { id = "swift", name = "Swift", desc = "Win in 13 turns or fewer", need = 13, got = 19, met = false } }`);
    checkCardLevels(qa, `${at}, Results recruits`);
    tipSweep(qa, `${at}, Results`);
    qa.leaveResults('Continue');
    qa.harvest(`fit at ${at}`);
    if (uiScale !== 0.64) { cov.add(qa.coverage(), 'fit'); results.push({ name: 'fit@1.0', what: at, checks: qa.checks, failed: qa.failed, info: '', actives: '', ms: 0 }); }
  }
});

// ---------------------------------------------------------------------------------------------------------------
// Enemy side of the battle screen (UI polish): intent lines never leave a unit alone on a row, and a one-time hint
// never covers an enemy's name, countdown, BOSS tag, plate, HP bar, intent or chips (it waits for room instead).
const ENEMY_PARTS = ['name', 'badge', 'bossTag', 'hp', 'intentText', 'intentIcon', 'shieldPlate', 'absorbPlate', 'phasePlate', 'chips.frame'];
function hintCoverage(qa, where) {
  const hint = rectOf(qa, `${BS}.hint`);
  if (!hint) return false;
  for (let i = 1; i <= 3; i++) {
    for (const part of ENEMY_PARTS) {
      const r = rectOf(qa, `${BS}.slots[${i}].${part}`);
      qa.check(!overlaps(hint, r), `${where}: the hint does not cover enemy ${i}'s ${part}`);
    }
  }
  qa.check(!overlaps(hint, rectOf(qa, `${BS}.view.frame`)), `${where}: the hint does not cover the board`);
  return true;
}
// Three enemies on a Shadowfang floor (state set-up).
const THREE_ENEMIES = `local ns = PP_NS; local run = PuzzlesPeonsDB.run; local d = ns.Dungeons.shadowfang
  for fl = 1, #d.floors do for seed = 1, 60 do
    run.dungeon = "shadowfang"; run.floor = fl; run.status = { buffs = {} }; run.board.fx, run.board.meta = nil, nil
    ns.Run.spawnFloor(run, ns.RNG.new(seed), {}, false)
    if #run.enemies == 3 then return 1 end
  end end return 0`;
const CROWD_INTENTS = [
  '{ action = "attack", text = "Void Slam", amount = 522, hits = 1 }',
  '{ action = "attack", text = "Blade Flurry", amount = 210, hits = 4 }',
  '{ action = "attack", text = "Moonwalker Crushing Blow of Ages", amount = 61, hits = 1 }',
];
scenario('enemyside', 'three enemies: intent lines never wrap a unit onto its own row (long names are cut, lethal ones stay readable), the target has a frame, and a one-time hint waits for room instead of covering an enemy or a countdown', (ctx) => {
  const qa = ctx.make({ seed: 1601 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_candlekeeper', 'kobold_vermin', 'kobold_miner', 'kobold_laborer', 'fire_elemental'], 25, 'PP_PROBE.setLevels(99)');
  qa.startDungeon('elwynn');
  qa.settle();
  if (!qa.check(qa.lua1(THREE_ENEMIES) === 1, 'a Shadowfang floor with three enemies')) return;
  const setCrowd = (lethal) => qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run
    local I = { ${CROWD_INTENTS.join(', ')} }
    run.tutorial = nil; run.hp = ${lethal ? 1 : 'run.maxHp'}
    for i, e in ipairs(run.enemies) do e.dead = false; e.hp = math.floor(e.maxHp * 0.7); e.cd = i; e.intent = I[i] end
    run.enemies[1].boss = true
    run.enemies[1].status = { shield = { reduce = 0.5, turns = 2 }, absorb = { attr = "frost", turns = 3 }, enraged = true }
    run.enemies[2].status = { comboShield = { combos = 4, turns = 2 }, enraged = true, shield = { reduce = 0.5, turns = 1 } }
    run.enemies[3].status = { absorb = { attr = "nature", turns = 2 }, shield = { reduce = 0.3, turns = 3 } }
    for _, k in ipairs({ "shadowfang", "phased", "veil", "curse", "flood", "bombs", "active", "bind", "comboShield", "absorb", "blight" }) do
      PuzzlesPeonsDB.profile.tutorial[k] = true end
    PuzzlesPeonsDB.profile.tutorial.target = false
    PP_NS.Screens.battle._sync(true); return 1`);
  for (const lethal of [false, true]) {
    setCrowd(lethal);
    qa.advance(700);
    for (let i = 1; i <= 3; i++) {
      const t = String(qa.lua1(`return ${BS}.slots[${i}].intentText:GetText()`));
      const [head, body] = t.split('\n');
      qa.check(!!body && /^(\d+x )?\d+ dmg$/.test(body) && head.length > 0, `${lethal ? 'lethal ' : ''}intent ${i} reads name over figure ("${t.replace('\n', ' / ')}")`);
      qa.check(wholeText(qa, `${BS}.slots[${i}].intentText`), `${lethal ? 'lethal ' : ''}intent ${i} fits its two rows`);
    }
    // The old one-line sentence would wrap at this width (the check can tell).
    const old = qa.lua1(`local fs = ${BS}.slots[1].intentText; local keep = fs:GetText(); local h = fs:GetHeight()
      fs:SetText("Void Slam: 522 dmg"); fs:SetHeight(0); local n = fs:GetNumLines(); fs:SetText(keep); fs:SetHeight(h); return n`);
    if (!lethal) qa.check(old >= 2, `the old "Void Slam: 522 dmg" sentence wraps at 3 enemies (${old} rows)`);
  }
  qa.check(qa.lua1(`return ${BS}.slots[1].lethal`) === true, 'the lethal intent is flagged');
  // The crowded stage has no room for a three-row hint: it is held back and stays unspent. (A short one that fits
  // over the models, clear of every name, badge, plate and bar, may show; that is checked too.)
  setCrowd(false);
  qa.lua1(`local run = PuzzlesPeonsDB.run
    run.enemies[2].intent = { action = "convert", text = "Curse of the Worgen", from = "heal", to = "shadow" }
    PuzzlesPeonsDB.profile.tutorial.target = true
    PuzzlesPeonsDB.profile.tutorial.curse = false
    PP_NS.Screens.battle._sync(false); return 1`);
  qa.advance(300);
  qa.check(qa.lua1(`return ${BS}.hint:IsShown()`) === false && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.curse') === false,
    'on the crowded stage the long curse hint waits (not shown, not spent)');
  setCrowd(false);
  qa.advance(300);
  if (qa.lua1(`return ${BS}.hint:IsShown()`) === true) hintCoverage(qa, 'crowded');
  // Click the third enemy: the target frame shows on it alone.
  qa.clickRegion(`${BS}.slots[3]`, 'third enemy');
  qa.advance(200);
  qa.unhover();
  const frames = qa.lua1(`local out = {} for i = 1, 3 do local f = ${BS}.slots[i].targetFrame
    local on = 0 if f[1]:IsShown() and f[2]:IsShown() and f[3]:IsShown() and f[4]:IsShown() then on = 1 end out[i] = on end return table.concat(out, ",")`);
  qa.check(frames === '0,0,1', `only the targeted enemy has the frame (${frames})`);
  // A bare stage has room: the same hint shows, clear of every enemy part.
  qa.lua1(`local run = PuzzlesPeonsDB.run
    run.target = nil
    for i, e in ipairs(run.enemies) do e.status = {}; e.boss = nil end
    PuzzlesPeonsDB.profile.tutorial.target = false
    PP_NS.Screens.battle._sync(false); return 1`);
  qa.advance(300);
  const key = qa.lua1(`return ${BS}.hintKey`);
  if (qa.check(key === 'target', `with room the target hint shows (${key})`)) {
    hintCoverage(qa, 'roomy');
    qa.check(!overlaps(rectOf(qa, `${BS}.hint`), rectOf(qa, `${BS}.cards[1]`)), 'and it is not over the team cards');
  }
  qa.harvest('enemyside');
});

// Active effects #27 and #28: board change, row and column creation, haste, extra combos and no-skyfall, used from
// the real cards and checked on screen (the board, the cooldown badges, the HP-bar chips) against the core.
const FX_CHIPS = `local S = PP_NS.Screens.battle._state(); local out = {}
  for _, o in ipairs({ S.debuffChips, S.buffChips }) do
    for k = 1, #o.chips do local c = o.chips[k]; if c:IsShown() then out[#out + 1] = c.text:GetText() end end
  end return table.concat(out, "|")`;
scenario('activefx', 'board change, makeRow and makeCol, haste, extra combos and no-skyfall used from their cards: the board on screen equals the core, cooldown badges and chips follow, a refused haste says so, a skipped presentation and a /reload keep the same state', (ctx) => {
  const qa = ctx.make({ seed: 2701 });
  const BS = 'PP_NS.Screens.battle._state()';
  const pres = (k) => qa.coverage().pres[k] || 0;
  qa.chooseStarter('murloc');
  setupTeam(qa, ['harvest_reaper', 'kobold_gemcutter', 'tidewall_elemental', 'master_tinker', 'wailing_banshee'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  const sponge = () => qa.lua1(`for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp, e.cd, e.cdMax, e.endure = 50000, 60000, 50, 50, nil end
    PP_NS.Screens.battle._sync(false) return 1`);
  const cds = (set) => qa.lua1(`local r = PuzzlesPeonsDB.run; local c = {${set.join(',')}}
    for i, m in ipairs(r.team) do m.cd = c[i] or 0 end PP_NS.Screens.battle._sync(false) return 1`);
  const coreCds = () => qa.lua1('local o = {} for i, m in ipairs(PuzzlesPeonsDB.run.team) do o[i] = m.cd end return table.concat(o, ",")');
  const badges = () => qa.lua1(`local S = PP_NS.Screens.battle._state(); local o = {}
    for i = 1, 5 do local c = S.cards[i]; o[i] = c.cd:IsShown() and c.cd:GetText() or "R" end return table.concat(o, ",")`);
  const chips = () => qa.lua1(FX_CHIPS) || '';
  // The sky chip reads "Calm sky N", or just "N" when the chips crowd each other (the icon says which it is).
  const skyChip = (n) => new RegExp(`(^|\\|)(Calm sky )?${n}($|\\|)`).test(chips());
  const same = (where) => qa.check(viewBoard(qa) === modelBoard(qa), `${where}: the board on screen is the core's board`);
  sponge();
  cds([0, 0, 0, 0, 0]);

  // 1. Board change: Fire, Nature and Heal only, no ready match, played with the conversion animation.
  let n0 = pres('active:boardChange');
  qa.clickRegion(`${BS}.cards[1]`, 'the Harvest Watcher card (Reaping Hour)');
  qa.settle();
  qa.check(pres('active:boardChange') > n0, 'the board change was presented');
  qa.check(qa.lua1(`local b = PuzzlesPeonsDB.run.board; local ok = true
    for i = 1, 30 do local t = b.cells[i]; if t ~= "fire" and t ~= "nature" and t ~= "heal" then ok = false end end
    return ok and #PP_NS.Board.findCombos(b) == 0`), 'the new board is only Fire, Nature and Heal, with no ready match');
  same('board change');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].cd') === qa.lua1('return PuzzlesPeonsDB.run.team[1].cdMax'), 'the user went on cooldown');

  // 2. Row and column creation: a full row of Fire (bottom) and a full column of Frost (left).
  n0 = pres('active:makeRow');
  qa.clickRegion(`${BS}.cards[2]`, 'the Gemcutter card (Gem Seam)');
  qa.settle();
  qa.check(pres('active:makeRow') > n0, 'the row was presented');
  qa.check(qa.lua1('local b = PuzzlesPeonsDB.run.board return b.cells[25] == "fire" and b.cells[30] == "fire" and b.cells[27] == "fire"'), 'the bottom row is Fire');
  same('row');
  const m0 = pres('active:makeCol');
  qa.clickRegion(`${BS}.cards[3]`, 'the Tidewall card (Tide Pillar)');
  qa.settle();
  qa.check(pres('active:makeCol') > m0, 'the column was presented');
  qa.check(qa.lua1('local b = PuzzlesPeonsDB.run.board return b.cells[1] == "frost" and b.cells[13] == "frost" and b.cells[19] == "frost"'), 'the left column is Frost');
  same('column');
  // Both lines are ready matches: any move clears them.
  const before = qa.lua1('return PuzzlesPeonsDB.run.turn');
  qa.drag(qa.plan());
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.turn') === before + 1, 'a move was played');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stats.bestCombo') >= 2, 'the row and the column paid out as combos');
  sponge();
  same('after the move');

  // 3. Haste: the other cards' badges drop by 2 (never below 0), the user's own does not move.
  cds([5, 1, 0, 0, 3]);
  n0 = pres('active:haste');
  qa.check(badges() === '5,1,R,R,3', `badges before haste (${badges()})`);
  qa.clickRegion(`${BS}.cards[4]`, 'the Master Tinker card (Overclock Team)');
  qa.settle();
  qa.check(pres('active:haste') > n0, 'the haste was presented');
  qa.check(coreCds().startsWith('3,0,0,6,1'), `the core charged the others (${coreCds()})`);
  qa.check(badges() === '3,R,R,6,1', `the badges show it (${badges()})`);
  // A haste with nothing to charge is refused over the card and stays ready.
  cds([0, 0, 0, 0, 0]);
  n0 = pres('active:haste');
  qa.clickRegion(`${BS}.cards[4]`, 'the Master Tinker card with nothing to charge');
  qa.settle();
  qa.check(pres('active:haste') === n0, 'a refused haste plays nothing');
  qa.check(qa.lua1(`local b = ${BS}.refusalBox; return b ~= nil and b:IsShown() and b.label:GetText()`) === 'No other skill needs charging.', 'the refusal note says why');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[4].cd') === 0, 'it stays ready');
  qa.advance(1800);

  // 4. Dead Calm: banked combos and no skyfall. Chips show both; the next move spends the combos.
  cds([0, 0, 0, 0, 0]);
  n0 = pres('active:addCombos');
  const k0 = pres('active:noSkyfall');
  qa.clickRegion(`${BS}.cards[5]`, 'the Banshee card (Dead Calm)');
  qa.settle();
  qa.check(pres('active:addCombos') > n0 && pres('active:noSkyfall') > k0, 'both effects were presented');
  qa.check(qa.lua1('local s = PuzzlesPeonsDB.run.status; return s.bonusCombos == 2 and s.noSkyfall.turns == 2'), 'the core banked 2 combos and 2 turns of calm');
  qa.check(/\+2( combos)?(\||$)/.test(chips()) && skyChip(2), `the chips show both (${chips()})`);
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(db, path) local ev, why = orig(db, path); PP_PROBE.lastBonus = 0; PP_PROBE.lastCombos = 0
      for _, e in ipairs(ev or {}) do if e.type == "comboTotal" then PP_PROBE.lastBonus = e.bonus or 0; PP_PROBE.lastCombos = e.combos end end
      return ev, why end return 1`);
  qa.drag(qa.plan());
  qa.settle();
  const bonus = qa.lua1('return PP_PROBE.lastBonus');
  const bank = qa.lua1('return PuzzlesPeonsDB.run.status.bonusCombos');
  qa.check(bonus === 2 ? bank == null : bank === 2, `the bank is spent only by a move with a combo (bonus ${bonus}, bank ${bank})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.noSkyfall.turns') === 1, 'one turn of calm is left');
  qa.check(skyChip(1) && (bonus === 2) === !chips().includes('+2'), `the chips follow the core (${chips()})`);
  sponge();
  same('after the Dead Calm move');

  // 5. /reload keeps the statuses and the chips; the second move ends the calm with an expiry on screen.
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(qa.screen() === 'battle', 'back on the battle screen');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.noSkyfall.turns') === 1, 'the calm survived the /reload');
  qa.check(skyChip(1), `the chip is rebuilt from the saved run (${chips()})`);
  sponge();
  const x0 = pres('statusTick:noSkyfall');
  qa.drag(qa.plan());
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.noSkyfall') == null, 'the calm ran out');
  qa.check(!skyChip(1) && !skyChip(0), `and its chip is gone (${chips()})`);
  qa.check(pres('statusTick:noSkyfall') + (cov.pres['statusTick:noSkyfall'] || 0) > x0, 'the expiry was presented');

  // 6. A skipped presentation of a haste lands on the committed state.
  cds([4, 3, 2, 0, 5]);
  qa.clickRegion(`${BS}.cards[4]`, 'Overclock Team, skipped');
  qa.lua1('PP_NS.Screens.battle._skip() return 1');
  qa.settle();
  qa.check(badges() === '2,1,R,6,3', `a skipped haste still shows the committed cooldowns (${badges()}, core ${coreCds()})`);
  qa.checkIdle('after the active effects');
  ctx.info.push('boardChange, makeRow, makeCol, haste (and its refusal), addCombos, noSkyfall, /reload, skipped haste');
});

// The new creatures where text is long: the Team screen (slots, collection, tooltips with the active and leader text),
// and the battle cards' tooltips, so textfit measures their strings.
scenario('activefx-text', 'the five contract-only creatures with new actives on the Team screen and as battle card tooltips: every tooltip raises, nothing errors', (ctx) => {
  const qa = ctx.make({ seed: 2702 });
  qa.chooseStarter('murloc');
  const keys = ['harvest_reaper', 'kobold_gemcutter', 'tidewall_elemental', 'master_tinker', 'wailing_banshee'];
  setupTeam(qa, keys, 15);
  qa.mustClickText('Team');
  qa.advance(300);
  qa.check(qa.screen() === 'team', `team screen (got ${qa.screen()})`);
  const T = 'PP_PROBE.screens.team';
  for (let s = 1; s <= 5; s++) {
    qa.check(qa.hoverRegion(`${T}.slots[${s}]`) && /Active: [^|]+  Cooldown \d/.test(tipFull(qa)), `slot ${s}'s tooltip names the active and its cooldown`);
  }
  for (let i = 1; i <= 12; i++) qa.hoverRegion(`${T}.grid.cells[${i}]`);
  qa.unhover();
  const tips = keys.map((k) => qa.lua1(`return PP_NS.Describe.active("${ctxActive(k)}", {})`));
  qa.check(tips.every((t) => t && t.length > 10 && !/[^\x20-\x7e]/.test(t)), `every new active reads as plain ASCII text (${tips.join(' | ')})`);
  qa.esc();
  qa.open();
  qa.startDungeon('elwynn');
  qa.settle();
  for (let s = 1; s <= 5; s++) qa.hoverRegion(`PP_NS.Screens.battle._state().cards[${s}]`);
  qa.unhover();
  qa.checkIdle('after the tooltips');
  ctx.info.push('Team slots, collection and battle card tooltips');
});
function ctxActive(key) {
  return { harvest_reaper: 'reaping_hour', kobold_gemcutter: 'gem_seam', tidewall_elemental: 'tide_pillar', master_tinker: 'overclock_team', wailing_banshee: 'dead_calm' }[key];
}

// Enhanced orbs (#8) and the actives enhance / attributeChange (#29): Brilliant Cut enhances every Holy orb, a drag carries
// an enhanced orb into a match, the sparkles on screen follow the core through the drag and the cascade, the combo pays
// 6% per enhanced orb, and Kindle the Ranks turns the team Fire for 2 moves (cards and core), then lets go.
// The board is set from Lua (state set-up, "forced"): a Holy row one swap from a match.
const PLUS_VIEW = `local S = PP_NS.Screens.battle._state(); local b = PuzzlesPeonsDB.run.board; local bad = {}
  for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do
    local core = PP_NS.Board.isEnhanced(b, i)
    local view = (S.view.plus[i] and S.view:GetCells()[i] ~= nil) and true or false
    local orb = S.view.orbs[i]
    local shown = orb ~= nil and orb.plusIcon:IsShown() or false
    if core ~= view or (orb and shown ~= core) then bad[#bad + 1] = i end
  end return table.concat(bad, ",")`;
const teamAttrs = (qa) => qa.lua1('local o = {} for i, m in ipairs(PuzzlesPeonsDB.run.team) do o[i] = m.attr end return table.concat(o, ",")');
const cardAttrs = (qa) => qa.lua1('local S = PP_NS.Screens.battle._state(); local o = {} for i, m in ipairs(S.vm.team) do o[i] = m.attr end return table.concat(o, ",")');
scenario('enhanced', 'Brilliant Cut enhances every Holy orb with a sparkle, a drag carries one into a match that pays 6% per enhanced orb, the sparkles follow the core through the move, a skip and a /reload; Kindle the Ranks turns the team Fire for 2 moves and lets go', (ctx) => {
  const qa = ctx.make({ seed: 2901 });
  const BS = 'PP_NS.Screens.battle._state()';
  const pres = (k) => qa.coverage().pres[k] || 0;
  qa.chooseStarter('murloc');
  setupTeam(qa, ['gnome_jewelcrafter', 'twilight_flamecaller', 'murloc_tidehunter', 'tidewall_elemental'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  const sponge = () => qa.lua1(`for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp, e.cd, e.cdMax, e.endure, e.def = 50000, 60000, 50, 50, nil, 0 end
    PP_NS.Screens.battle._sync(false) return 1`);
  const sparkles = (where) => { const bad = qa.lua1(PLUS_VIEW); qa.check(bad === '', `${where}: the sparkles on screen are the core's enhanced orbs (${bad})`); };
  sponge();
  // A Holy row one swap from a match (cells 1, 2 and 4), the rest without a match.
  qa.lua1(`local r = PuzzlesPeonsDB.run
    r.board = PP_NS.Board.fromRows({ "LLNLFI", "IDINLD", "NFDINL", "DINLDI", "FDINLD" })
    for _, m in ipairs(r.team) do m.cd = 0 end
    PuzzlesPeonsDB.profile.tutorial.enhanced = false
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.advance(200);

  // 1. Brilliant Cut: every Holy orb gets a sparkle, in the core and on screen.
  let n0 = pres('active:enhance');
  qa.clickRegion(`${BS}.cards[1]`, 'the Jewelcrafter card (Brilliant Cut)');
  qa.settle();
  qa.check(pres('active:enhance') > n0, 'the enhance was presented');
  qa.check(qa.lua1(`local b = PuzzlesPeonsDB.run.board; local ok, n = true, 0
    for i = 1, 30 do if b.cells[i] == "holy" then n = n + 1; ok = ok and PP_NS.Board.isEnhanced(b, i) else ok = ok and not PP_NS.Board.isEnhanced(b, i) end end
    return ok and n >= 3`), 'the core enhanced exactly the Holy orbs');
  sparkles('after Brilliant Cut');
  qa.check(qa.lua1(`return ${BS}.hintKey`) === 'enhanced', `the one-time sparkle hint shows (${qa.lua1(`return ${BS}.hintKey`)})`);

  // 2. Drag the enhanced orb on cell 4 to cell 3: the row of three Holy orbs carries 3 enhanced orbs.
  qa.lua1(`local G = PP_NS.Game; local C = PP_NS.Combat; local orig = G.submitMove
    G.submitMove = function(db, path) local ev, why = orig(db, path)
      local P = PP_PROBE; P.lastPlus, P.holyRaw, P.holyWant, P.holyPlain = 0, 0, 0, 0
      local fPlus, fPlain = 0, 0
      for _, e in ipairs(ev or {}) do
        if e.type == "board" then for _, st in ipairs(e.steps) do for _, c in ipairs(st.combos) do
          P.lastPlus = P.lastPlus + (c.plus or 0)
          if c.type == "holy" then fPlus = fPlus + C.comboFactor(c.count, c.plus); fPlain = fPlain + C.orbFactor(c.count) end
        end end end
        if e.type == "attack" and e.slot == 1 and e.attr == "holy" and not e.sub then
          local bd, atk = e.breakdown, db.run and db.run.team[1].atk or 0
          -- Awakenings (#5) multiply on top (breakdown.awaken, x1 when none): the enhanced orbs' 6% is checked under them.
          local mult = bd.combo * bd.leader * bd.buff * (bd.awaken or 1)
          P.holyRaw, P.holyWant, P.holyPlain = e.raw, math.floor(atk * mult * fPlus), math.floor(atk * mult * fPlain)
        end
      end
      return ev, why end return 1`);
  n0 = pres('board:plusCombo');
  exactDrag(qa, [4, 3], 'enhanced drag');
  const plus = qa.lua1('return PP_PROBE.lastPlus');
  qa.check(plus >= 3, `the matched combos carried the enhanced orbs (${plus})`);
  qa.check(pres('board:plusCombo') > n0, 'the enhanced combo was presented');
  const [raw, want, plain] = ['holyRaw', 'holyWant', 'holyPlain'].map((k) => qa.lua1(`return PP_PROBE.${k}`));
  qa.check(raw > 0 && raw === want && raw > plain, `the Jewelcrafter's Holy hit pays 6% per enhanced orb (${raw}, want ${want}, ${plain} without)`);
  sponge();
  sparkles('after the move');
  qa.check(viewBoard(qa) === modelBoard(qa), 'the board on screen is the core board');

  // 3. A skipped Brilliant Cut and a /reload land on the committed sparkles.
  qa.lua1('local r = PuzzlesPeonsDB.run; r.team[1].cd = 0; PP_NS.Screens.battle._sync(false) return 1');
  qa.clickRegion(`${BS}.cards[1]`, 'Brilliant Cut, skipped');
  qa.lua1('PP_NS.Screens.battle._skip() return 1');
  qa.settle();
  sparkles('after a skipped Brilliant Cut');
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(qa.screen() === 'battle', 'back on the battle screen');
  sparkles('after /reload');

  // 4. Kindle the Ranks: the team becomes Fire for 2 moves (core and cards), then goes back.
  sponge();
  qa.lua1('local r = PuzzlesPeonsDB.run; r.team[2].cd = 0; PP_NS.Screens.battle._sync(false) return 1');
  const before = teamAttrs(qa);
  n0 = pres('active:attributeChange');
  qa.clickRegion(`${BS}.cards[2]`, 'the Flamecaller card (Kindle the Ranks)');
  qa.settle();
  qa.check(pres('active:attributeChange') > n0, 'the attribute change was presented');
  qa.check(/^fire(,fire)*$/.test(teamAttrs(qa)), `the whole team attacks as Fire (${teamAttrs(qa)}, was ${before})`);
  qa.check(cardAttrs(qa) === teamAttrs(qa), `the cards show it (${cardAttrs(qa)})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].attributeChange.turns') === 2, 'for 2 moves');
  sponge();
  qa.drag(qa.plan());
  qa.settle();
  qa.check(/^fire(,fire)*$/.test(teamAttrs(qa)), `still Fire after one move (${teamAttrs(qa)})`);
  sponge();
  const t0 = pres('statusTick:attributeChange');
  qa.drag(qa.plan());
  qa.settle();
  qa.check(teamAttrs(qa) === before, `back to the old attributes after two (${teamAttrs(qa)})`);
  qa.check(cardAttrs(qa) === before, `and so are the cards (${cardAttrs(qa)})`);
  qa.check(pres('statusTick:attributeChange') + (cov.pres['statusTick:attributeChange'] || 0) > t0, 'the change running out was presented');
  sponge();
  sparkles('at the end');
  qa.checkIdle('after the enhanced orbs');
  ctx.info.push('Brilliant Cut, an enhanced match by drag, skip and /reload, Kindle the Ranks for 2 moves');
});

// ---------------------------------------------------------------------------------------------------------------
// Awakenings (#5). Chips shown on a widget: how many, and the icon each one draws.
const chipsOf = (qa, expr) => qa.lua1(`local f = ${expr}; if not (f and f:IsVisible()) then return "" end
  local out = {} for _, c in ipairs(f.chips) do if c:IsVisible() then
    out[#out + 1] = c.icon:IsShown() and (tostring(c.icon:GetTexture()):lower() .. "#" .. (c.count:GetText() or "")) or ("more" .. (c.more:GetText() or "")) end end
  return table.concat(out, ",")`) || '';
scenario('awakenings', 'awakenings (#5) through the real UI: the Team detail icons and their tooltips, a creature tooltip, the team totals on the Team header and on Home (clear of the title, gold, cards and Edit), and a team with three Extend Time keeps the drag alive past the base 6 s and closes it at 7.5 s in a real battle', (ctx) => {
  const qa = ctx.make({ seed: 505 });
  qa.chooseStarter('murloc');
  setupTeam(qa, ['murloc_tidecaller', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'water_elemental'], 14,
    'PuzzlesPeonsDB.profile.tutorial.helperHint = true');

  // --- Team screen: the leader's own awakenings on the detail panel.
  qa.mustClickText('Team'); qa.advance(300);
  qa.clickRegion(`${TEAMS}.slots[1]`, 'the leader slot');
  qa.advance(100);
  const want = qa.lua1(`local out = {} for _, it in ipairs(PP_NS.Describe.awakeningList(PP_NS.Creatures.murloc_tidecaller)) do
    out[#out + 1] = PP_NS.Awakenings[it.key].icon:lower() .. "#" .. (it.n > 1 and tostring(it.n) or "") end return table.concat(out, ",")`);
  const got = chipsOf(qa, `${TEAMS}.detail.awaken`);
  qa.check(got === want && want.split(',').length === 5, `the detail panel shows the Tidecaller's five awakenings in order (${got})`);
  let tip = qa.tipOf(`${TEAMS}.detail.awaken.chips[1]`);
  qa.check(tip.startsWith('Enhanced Frost Orbs') && /Frost combos hit 5% harder/.test(tip), `a chip's tooltip names it and says what it does (${tip})`);
  const kind = rectOf(qa, `${TEAMS}.detail.kind`), chips = rectOf(qa, `${TEAMS}.detail.awaken`), xp = rectOf(qa, `${TEAMS}.detail.xp`);
  const kindR = kind && kind.l + qa.lua1(`return ${TEAMS}.detail.kind:GetStringWidth() * ${TEAMS}.detail.kind:GetEffectiveScale() / UIParent:GetEffectiveScale()`);
  qa.check(chips && kind && kindR < chips.l - 2 && !overlaps(chips, xp), 'the icons sit right of the attribute line, clear of it and of the XP bar');
  qa.unhover();

  // A creature tooltip lists the awakenings (a team slot card).
  tip = qa.tipOf(`${TEAMS}.slots[2]`);
  qa.check(/Awakenings/.test(tip) && /Enhanced Heal Orbs: Heal combos heal 10% more/.test(tip) && /Skill Boost/.test(tip),
    `the Forager's tooltip lists its awakenings (${tip})`);
  qa.unhover();

  // The team's totals in the header: three Extend Time make the move 7.5 s; the chips sit between the title and the gold.
  const totals = plain(qa.lua1(`return ${TEAMS}.totals:GetText()`));
  qa.check(/Move 7\.5 s/.test(totals), `the Team header says Move 7.5 s (${totals})`);
  // #53: the header says how many awakenings the team has, and its tooltip lists every total.
  const head = plain(qa.lua1(`return ${TEAMS}.awaken.text:GetText()`));
  qa.check(/^\d+ awakenings$/.test(head), `the header counts the team's awakenings (${head})`);
  tip = qa.tipOf(`${TEAMS}.awaken`);
  qa.check(/^Team awakenings/.test(tip) && /Enhanced Frost Orbs x3: Frost combos \+15% \(30% with 5\+ orbs\)/.test(tip), `the summary tooltip adds up the copies (${tip})`);
  const goldR = rectOf(qa, `${TEAMS}.gold.text`), headR = rectOf(qa, `${TEAMS}.awaken`), title = rectOf(qa, `${TEAMS}.header`);
  const tl = rectOf(qa, `${TEAMS}.totals`);
  qa.check(headR && goldR && headR.r < goldR.l - 2 && title && tl && tl.l > title.l + qa.lua1(`return ${TEAMS}.header:GetStringWidth()`) * 0.64,
    `the totals and chips stay between the title and the gold (${JSON.stringify({ headR, goldR, title, tl })})`);
  qa.unhover();

  // --- Home: the same totals beside the team cards.
  toHome(qa);
  // UI pass (#109): Home no longer shows the awakening chips (Team has them).
  checkHomeTeamRow(qa, 'home with awakenings');

  // --- Battle: the real move timer.
  qa.startDungeon('elwynn');
  qa.settle();
  const mt = qa.lua1(`return ${BS}.view.moveTime`);
  qa.check(mt === 7.5 && qa.lua1('return PP_NS.Game.moveTime(PuzzlesPeonsDB)') === 7.5, `the battle's move time is 7.5 s (${mt})`);
  for (const e of [1, 2, 3]) qa.lua1(`local e = PuzzlesPeonsDB.run.enemies[${e}]; if e then e.hp, e.maxHp = 90000, 90000 end return 1`);
  const turn = qa.lua1('return PuzzlesPeonsDB.run.turn');
  // Pick up and swap once (the timer starts), then hold still.
  qa.drag([8, 9, 15], { stopAfter: 1 });
  qa.advance(6400);
  qa.check(qa.lua1(`return ${BS}.view:IsDragging()`) === true && qa.lua1('return PuzzlesPeonsDB.run.turn') === turn,
    'at 6.4 s (past the base 6 s) the drag is still live and no turn has passed');
  qa.advance(1300);
  qa.check(qa.lua1(`return ${BS}.view:IsDragging()`) === false, 'by 7.7 s the move window has closed');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.turn') === turn + 1, 'the timed-out move was committed as one turn');
  qa.w.mouseUp(5, 5); qa.advance(50);
  qa.harvest('awakenings');
});

// ---------------------------------------------------------------------------------------------------------------
// The Creature Book (#36). Expected counts come from the content tables and the profile here, never from ns.Book.
const BOOK = 'PP_PROBE.screens.book';
const BOOK_MODES = [['All', 'all'], ['By family', 'family'], ['By dungeon', 'dungeon']];
// "owned/total/seen" for the whole book, "family:o/t/s;..." and "group:o/t/s;..." (the dungeon groups: the starter
// squads and their evolutions, then each dungeon's floor creatures plus the evolutions of those that stand on no
// floor anywhere), from ns.Creatures, ns.Enemies, ns.Dungeons, ns.Starters and the profile's collection and seen table.
const EXPECT_BOOK = `local ns = PP_NS; local p = PuzzlesPeonsDB.profile
  local function inColl(key) return ns.Profile.findByKey(p, key) ~= nil end
  local function ownedLine(key)
    local c = ns.Creatures[key]
    while c do
      if inColl(c.key) then return true end
      for _, choice in ipairs(c.evolutionChoices or {}) do if inColl(choice) then return true end end
      c = c.evolvesTo and ns.Creatures[c.evolvesTo] or nil
    end
    return false
  end
  -- #73: a holiday event's limited recruit is listed once seen.
  local function listed(key) local c = ns.Creatures[key]
    return ((not c.retired) or inColl(key)) and ((not c.limited) or inColl(key) or (p.seen and p.seen[key] == true)) end
  local function state(key) if ownedLine(key) then return "owned" elseif p.seen and p.seen[key] == true then return "seen" end return "unknown" end
  local function tally(g, key) local s = state(key); g.t = g.t + 1; if s ~= "unknown" then g.s = g.s + 1 end; if s == "owned" then g.o = g.o + 1 end end
  local function fmt(g) return g.o .. "/" .. g.t .. "/" .. g.s end
  local all, fam = { t = 0, o = 0, s = 0 }, {}
  for key, c in pairs(ns.Creatures) do if listed(key) then
    tally(all, key)
    fam[c.family] = fam[c.family] or { t = 0, o = 0, s = 0 }; tally(fam[c.family], key)
  end end
  local famOut = {}
  for f, g in pairs(fam) do famOut[#famOut + 1] = ns.Describe.family(f) .. ":" .. fmt(g) end
  table.sort(famOut)
  -- #70: a zone's creatures stand on every one of its stages; a dungeon's on its main floors.
  local function floorCreatures(dk)
    local out = {}
    local specs = {}
    if ns.Zones.isZone(dk) or ns.Events.isEvent(dk) then
      for _, st in ipairs(ns.Stages.list(dk)) do for _, spec in ipairs(st.floors) do specs[#specs + 1] = spec end end
    else
      specs = ns.Dungeons[dk].floors
    end
    for _, spec in ipairs(specs) do
      local keys = {}
      if spec.boss then keys[#keys + 1] = spec.boss end
      if spec.elite then keys[#keys + 1] = spec.elite end
      for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
      for _, k in ipairs(spec.waiting or {}) do keys[#keys + 1] = k end -- #85: Whitemane, Herod's trainees
      for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
      for _, ek in ipairs(keys) do
        local en = ns.Enemies[ek]
        if en.recruit and ns.Creatures[en.recruit] then out[en.recruit] = true end
        if ns.Creatures[ek] then out[ek] = true end
      end
    end
    return out
  end
  local anywhere = {}
  local places = ns.Zones.listed()
  for _, dk in ipairs(ns.Events.dungeons()) do places[#places + 1] = dk end -- #73
  for _, dk in ipairs(places) do for key in pairs(floorCreatures(dk)) do anywhere[key] = true end end
  local groupsOut = {}
  local starters = { t = 0, o = 0, s = 0 }
  for _, sq in ipairs(ns.Starters.order) do for _, key in ipairs(ns.Starters[sq].members) do
    tally(starters, key)
    local to = ns.Creatures[key].evolvesTo
    while to do tally(starters, to); to = ns.Creatures[to].evolvesTo end
  end end
  groupsOut[#groupsOut + 1] = "Starter squads:" .. fmt(starters)
  for _, dk in ipairs(places) do
    local g = { t = 0, o = 0, s = 0 }
    local set = floorCreatures(dk)
    for key in pairs(floorCreatures(dk)) do
      for _, branch in ipairs(ns.Creatures[key].evolutionChoices or {}) do if not anywhere[branch] then set[branch] = true end end
      local to = ns.Creatures[key].evolvesTo
      while to and not anywhere[to] do set[to] = true; to = ns.Creatures[to].evolvesTo end
    end
    for key in pairs(set) do if listed(key) then tally(g, key) end end
    -- #73: an event's group shows once its recruit is seen (the Book leaves out empty groups).
    if g.t > 0 or not ns.Events.isEvent(dk) then groupsOut[#groupsOut + 1] = ns.Dungeons[dk].name .. ":" .. fmt(g) end
  end
  return fmt(all) .. "|" .. table.concat(famOut, ";") .. "|" .. table.concat(groupsOut, ";")`;
const expectBook = (qa) => {
  const [all, fam, groups] = qa.lua1(EXPECT_BOOK).split('|');
  const [owned, total, seen] = all.split('/').map(Number);
  const parse = (s) => Object.fromEntries(s.split(';').filter(Boolean).map((x) => { const i = x.lastIndexOf(':'); return [x.slice(0, i), x.slice(i + 1)]; }));
  return { owned, total, seen, families: parse(fam), groups: parse(groups) };
};
const countText = (o, t, s) => `${o} / ${t} owned, ${s} seen`;
const bookCount = (qa) => plain(qa.lua1(`return ${BOOK}.count:GetText()`));
// Every group header the grid holds, scrolled into view one by one, as name -> "o/t/s" from the rendered texts.
function renderedHeaders(qa) {
  const n = qa.lua1(`return #${BOOK}.grid.items`);
  const out = {};
  for (let i = 1; i <= n; i++) {
    if (!qa.lua1(`return ${BOOK}.grid.items[${i}].group ~= nil`)) continue;
    qa.lua1(`${BOOK}.grid:EnsureVisible(${i}); return 1`); qa.advance(20);
    const s = qa.lua1(`for _, row in ipairs(${BOOK}.grid.cells) do
        if row:IsVisible() and row.head:IsShown() and row.head.group == ${BOOK}.grid.items[${i}].group then
          return row.head.title:GetText() .. "|" .. row.head.count:GetText() end end return nil`);
    if (!qa.check(!!s, `header row ${i} is rendered when scrolled to`)) continue;
    const [name, count] = plain(s).split('|');
    const m = /^(\d+) \/ (\d+) owned, (\d+) seen$/.exec(count);
    out[name] = m ? `${m[1]}/${m[2]}/${m[3]}` : count;
  }
  qa.lua1(`${BOOK}.grid:ScrollTo(0); return 1`);
  return out;
}
// The visible cards of the grid: [{ i, j, key, state }].
const visibleCards = (qa) => (qa.lua1(`local out = {} for i, row in ipairs(${BOOK}.grid.cells) do if row:IsVisible() then
    for j, c in ipairs(row.cards) do if c:IsVisible() and c.entry then out[#out + 1] = i .. "," .. j .. "," .. c.entry.key .. "," .. c.entry.state end end end end
    return table.concat(out, ";")`) || '').split(';').filter(Boolean).map((s) => { const [i, j, key, state] = s.split(','); return { i: +i, j: +j, key, state }; });
// An unknown card shows nothing of its creature: no level, no stars, the generic icon, the "???" mark, and a tooltip
// that names nothing. A seen or owned card shows the creature's own icon.
function checkCards(qa, where) {
  const cards = visibleCards(qa);
  let unknown = 0;
  for (const c of cards) {
    const card = `${BOOK}.grid.cells[${c.i}].cards[${c.j}]`;
    const facts = qa.lua1(`local c = ${card}; local ns = PP_NS; local def = ns.Creatures[c.entry.key]
      local stars = 0 for i = 1, 4 do if c.stars[i]:IsShown() then stars = stars + 1 end end
      return tostring(c.icon:GetTexture()) .. "|" .. tostring(c.level:GetText() or "") .. "|" .. stars .. "|" .. tostring(c.mark:IsShown()) .. "|" .. tostring(def.icon)`);
    const [tex, level, stars, mark, own] = facts.split('|');
    if (c.state === 'unknown') {
      unknown++;
      qa.check(tex !== own && /QuestionMark/i.test(tex) && level === '' && stars === '0' && mark === 'true', `${where}: unknown card ${c.i},${c.j} shows nothing of ${c.key} (${tex}, "${level}", ${stars} stars, mark ${mark})`);
      const tip = qa.tipOf(card);
      qa.check(/^\?\?\? \| Not met yet\./.test(tip) && !tip.includes(qa.lua1(`return PP_NS.Creatures["${c.key}"].name`)), `${where}: unknown card tooltip names nothing (${tip.slice(0, 50)})`);
    } else {
      qa.check(tex === own && mark === 'false', `${where}: ${c.state} card ${c.key} shows its own icon`);
      if (c.state === 'owned') qa.check(/^Lv \d+$/.test(level), `${where}: owned card ${c.key} shows its level (${level})`);
      else qa.check(level === '', `${where}: seen card ${c.key} shows no level`);
    }
  }
  qa.unhover();
  return { cards: cards.length, unknown };
}
// No unknown creature's name is anywhere on the screen.
function checkNoLeak(qa, where) {
  const names = (qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile; local out = {}
    for key, c in pairs(ns.Creatures) do
      local owned = ns.Profile.findByKey(p, key) ~= nil
      local to = c.evolvesTo
      while to and not owned do owned = ns.Profile.findByKey(p, to) ~= nil; to = ns.Creatures[to].evolvesTo end
      if not owned and not (p.seen and p.seen[key]) then out[#out + 1] = c.name end
    end
    return table.concat(out, "|")`) || '').split('|').filter(Boolean);
  // A trophy carries its boss's name ("Hogger's Trophy Paw"): the dungeon cards say it too, so it is no leak.
  const items = qa.lua1('local out = {} for _, it in pairs(PP_NS.Items or {}) do out[#out + 1] = it.name end return table.concat(out, "|")').split('|').filter(Boolean);
  let leaks = 0;
  const leaked = [];
  for (const name of names) {
    const hits = qa.containing(name).filter((r) => !items.some((it) => r.plainText().includes(it)));
    if (hits.length) { leaks++; leaked.push(name); }
  }
  qa.check(leaks === 0, `${where}: no unknown creature's name is on screen (${leaks} of ${names.length} leaked: ${leaked.join(', ')})`);
  return names.length;
}
// Every nav button is inside the window, with room for its label and no overlap.
function checkNav(qa, where) {
  const keys = ['home', 'team', 'recruit', 'book', 'bounties', 'settings'];
  const content = rectOf(qa, 'PuzzlesPeonsFrame.content');
  const rects = keys.map((k) => [k, rectOf(qa, `${NAV}.buttons.${k}`)]);
  for (const [k, r] of rects) {
    qa.check(!!r && r.l >= content.l - 0.5 && r.r <= content.r + 0.5, `${where}: nav button ${k} is inside the window`);
    const fits = qa.lua1(`local b = ${NAV}.buttons.${k}; return b.label:GetStringWidth() <= b:GetWidth() - 8`);
    qa.check(fits === true, `${where}: the ${k} label fits its button`);
  }
  for (let i = 0; i < rects.length; i++) for (let j = i + 1; j < rects.length; j++) {
    qa.check(!overlaps(rects[i][1], rects[j][1]), `${where}: nav buttons ${rects[i][0]} and ${rects[j][0]} do not overlap`);
  }
}
const openBook = (qa) => { qa.unhover(); qa.clickRegion(`${NAV}.buttons.book`, 'the Book nav button'); qa.advance(300); return qa.check(qa.screen() === 'book', `the Book nav button opens the book (${qa.screen()})`); };
const detailText = (qa, field) => plain(qa.lua1(`return ${BOOK}.detail.${field}:GetText() or ""`));
scenario('book', 'the Creature Book (#36) through the real UI: a fresh save (four owned, the leader\'s evolution seen, every other card "???" with nothing of the creature on it or in its tooltip), counts against the content, the three modes and their group headers, /reload keeps the mode and the screen, an older save (no seen table) backfilled on load, every entry opened in every mode (owned: stats at level 1 and the cap; seen: name and where; unknown: nothing), tooltips inside the screen at UI scale 0.64 and 1.0', (ctx) => {
  for (const uiScale of [0.64, 1.0]) {
    const qa = ctx.make({ seed: 3636, uiScale });
    const at = `scale ${uiScale}`;
    qa.chooseStarter('kobold');
    checkNav(qa, `${at}, Home`);
    if (!openBook(qa)) continue;
    qa.check(qa.lua1(`return ${NAV}.buttons.book.ppSelected == true`) === true, `${at}: the Book nav button is lit`);

    // --- A fresh save.
    let exp = expectBook(qa);
    // Wave 10: markSeen walks the whole chain, so the Candle Guard's late step (the Candle Captain) is seen too: 9.
    // #104: and the Tunnel Warden's late step, the Tunnel Breaker: 10.
    qa.check(exp.owned === 4 && exp.seen === 10, `${at}: a fresh save owns 4 and has seen 10 (${exp.owned}, ${exp.seen})`);
    qa.check(bookCount(qa) === countText(exp.owned, exp.total, exp.seen), `${at}: the header count reads ${countText(exp.owned, exp.total, exp.seen)} (${bookCount(qa)})`);
    qa.check(qa.lua1(`return #${BOOK}.grid.items`) === Math.ceil(exp.total / 7), `${at}: ${exp.total} creatures make ${Math.ceil(exp.total / 7)} rows`);
    qa.check(qa.exact('All').length === 1 && qa.exact('By family').length === 1 && qa.exact('By dungeon').length === 1, `${at}: the three mode buttons`);
    const fresh = checkCards(qa, `${at}, fresh save, top`);
    // No creature on a fresh save has plus points, so no card shows the dark plus plate (the client's GetText gives nil for "").
    const plates = qa.lua1(`local n = 0 local seen = 0 for _, row in ipairs(${BOOK}.grid.cells) do for _, c in ipairs(row.cards or {}) do if c:IsVisible() then seen = seen + 1 if c.plusBg:IsShown() then n = n + 1 end end end end return n .. "/" .. seen`);
    qa.check(/^0\/[1-9]/.test(plates), `${at}: no card shows a plus plate on a fresh save (plates/cards ${plates})`);
    qa.check(fresh.unknown >= 30, `${at}: most of the first rows are unknown (${fresh.unknown} of ${fresh.cards})`);
    const hidden = checkNoLeak(qa, `${at}, fresh save`);
    qa.check(hidden >= exp.total - exp.seen, `${at}: ${hidden} creatures are hidden (the retired Skeleton among them)`);
    // The first owned creature is open (the panel is never empty; the Murloc squad before it is unknown).
    qa.check(detailText(qa, 'name') === 'Kobold Geomancer', `${at}: the panel opens on the first owned creature (${detailText(qa, 'name')})`);
    qa.check(detailText(qa, 'stats1') === 'Lv 1: HP 156  ATK 72  RCV 14' && detailText(qa, 'statsMax') === 'Lv 30: HP 632  ATK 290  RCV 57', `${at}: stats at level 1 and the cap (${detailText(qa, 'stats1')} / ${detailText(qa, 'statsMax')})`);
    qa.check(detailText(qa, 'evolve') === 'Evolves into Kobold Candlekeeper.', `${at}: the evolution line (${detailText(qa, 'evolve')})`);
    const evoTip = qa.tipOf(`${BOOK}.detail.evolveHit`);
    qa.check(/^Evolution \| Evolves into Kobold Candlekeeper\. Needs: level 12 \+ Hogger's Trophy Paw \+ 500 gold\./.test(evoTip), `${at}: the evolution tooltip carries the requirement (${evoTip.slice(0, 90)})`);
    qa.unhover();
    qa.check(detailText(qa, 'owned') === 'In your collection: Lv 1', `${at}: the owned line (${detailText(qa, 'owned')})`);
    qa.check(qa.lua1(`return (${BOOK}.detail.awakenings:GetText() or "") == "" and ${BOOK}.detail.awakenings:GetHeight() <= 1.5`) === true, `${at}: the flowing awakenings line stays empty`);
    // #54: the awakenings are chips beside the attribute line; a fresh starter's three are all locked, and a chip says how to unlock it.
    const awChips = qa.lua1(`local f = ${BOOK}.detail.awaken; local out = {} for _, c in ipairs(f.chips) do if c:IsVisible() then out[#out + 1] = c.lock:IsShown() and "L" or "U" end end return table.concat(out, "")`) || '';
    qa.check(awChips === 'LLL', `${at}: three locked awakening chips (${awChips})`);
    const awTip = qa.tipOf(`${BOOK}.detail.awaken.chips[1]`);
    qa.check(/\(locked\)/.test(awTip) && /Idol of Awakening/.test(awTip), `${at}: a chip's tooltip says how to unlock it (${awTip.slice(0, 120)})`);
    qa.unhover();
    // An unknown card: click, detail shows nothing.
    const u = visibleCards(qa).find((c) => c.state === 'unknown');
    if (qa.check(!!u, `${at}: an unknown card on screen`)) {
      qa.clickRegion(`${BOOK}.grid.cells[${u.i}].cards[${u.j}]`, 'an unknown card'); qa.unhover();
      qa.check(detailText(qa, 'name') === '???' && detailText(qa, 'stats1') === '' && detailText(qa, 'kind') === '' && detailText(qa, 'places') === '', `${at}: the unknown detail shows only ??? (${detailText(qa, 'name')} / ${detailText(qa, 'kind')})`);
      qa.check(/not met this creature yet/.test(detailText(qa, 'note')), `${at}: and says it is not met yet`);
      qa.check(qa.lua1(`local p = ${BOOK}.detail.portrait; return p.icon:IsShown() == false and p.key == nil and (p.model == nil or p.model.frame == nil or not p.model.frame:IsShown())`) === true, `${at}: no portrait for an unknown creature`);
      qa.check(qa.lua1(`return ${BOOK}.grid.cells[${u.i}].cards[${u.j}].outline[1]:IsShown()`) === true, `${at}: the clicked card is outlined`);
      checkNoLeak(qa, `${at}, unknown selected`);
    }
    // The seen evolution: named, placed by its base form, no stats.
    const s = visibleCards(qa).find((c) => c.state === 'seen');
    if (qa.check(!!s && s.key === 'kobold_candlekeeper', `${at}: the seen card is the leader's evolution (${s && s.key})`)) {
      const tip = qa.tipOf(`${BOOK}.grid.cells[${s.i}].cards[${s.j}]`);
      qa.check(/^Kobold Candlekeeper \| /.test(tip) && /Evolves from Kobold Geomancer/.test(tip) && !/HP \d/.test(tip), `${at}: the seen card's tooltip names it and where it comes from, no stats (${tip.slice(0, 80)})`);
      qa.clickRegion(`${BOOK}.grid.cells[${s.i}].cards[${s.j}]`, 'the seen card'); qa.unhover();
      qa.check(detailText(qa, 'name') === 'Kobold Candlekeeper' && detailText(qa, 'stats1') === '' && detailText(qa, 'places') === 'Evolves from Kobold Geomancer.' && /^Evolve Kobold Geomancer to see/.test(detailText(qa, 'note')), `${at}: the seen detail (${detailText(qa, 'places')})`);
    }
    // --- Modes and their headers.
    qa.mustClickText('By dungeon'); qa.advance(100);
    let heads = renderedHeaders(qa);
    qa.check(JSON.stringify(heads) === JSON.stringify(exp.groups), `${at}: the dungeon headers and counts match the content (${JSON.stringify(heads)} vs ${JSON.stringify(exp.groups)})`);
    qa.check(qa.lua1(`return ${BOOK}.grid.items[1].group and ${BOOK}.grid.items[1].group.name`) === 'Starter squads', `${at}: the starter squads come first`);
    const headTip = qa.tipOf(`${BOOK}.grid.cells[1].head`);
    qa.check(/^Starter squads \| Owned 4 of 27\. Seen 10\./.test(headTip), `${at}: the group header tooltip (${headTip.slice(0, 60)})`); // wave 10: and the Captain; #95: the Shire Marshal; #104: the Tunnel Breaker
    qa.unhover();
    qa.mustClickText('By family'); qa.advance(100);
    heads = renderedHeaders(qa);
    const famKeys = Object.keys(heads);
    qa.check(famKeys.length === Object.keys(exp.families).length && famKeys.every((k) => heads[k] === exp.families[k]), `${at}: the family headers and counts match the content (${JSON.stringify(heads)})`);
    qa.check(famKeys[0] === 'Murloc', `${at}: the first family is the first starter squad's (${famKeys[0]})`);
    // --- /reload keeps the mode and the screen.
    qa.reload(cov); qa.open();
    qa.check(qa.screen() === 'book', `${at}: /reload reopens on the book (${qa.screen()})`);
    qa.check(qa.lua1(`return PuzzlesPeonsDB.settings.bookMode`) === 'family' && qa.lua1(`return ${BOOK}.mode.buttons[2].ppSelected == true`) === true, `${at}: the family mode is kept`);

    // --- An older save: owned creatures, cleared dungeons, no seen table. The backfill runs on load.
    qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
      for _, k in ipairs({ "hogger", "timber_wolf", "harvest_golem", "defias_bandit", "water_elemental", "riverpaw_mystic" }) do PP_PROBE.give(k, 9 + #k % 7, #k % 3) end
      for _, e in pairs(p.collection) do if e.key == "kobold_geomancer" then e.key = "kobold_candlekeeper"; e.level = 14 end end
      p.dungeons.elwynn.clears = 3; p.dungeons.westfall = { unlocked = true, clears = 2 }; p.dungeons.deadmines = { unlocked = true, clears = 1 }
      p.dungeons.shadowfang = { unlocked = true, clears = 0 }
      p.medals = { elwynn = { cleared = true }, westfall = { cleared = true }, deadmines = { cleared = true } }
      p.seen = nil
      return 1`);
    qa.reload(cov); qa.open();
    qa.check(qa.lua1(`local s = PuzzlesPeonsDB.profile.seen; return type(s) == "table" and s.edwin_vancleef == true and s.rhahkzor == true and s.hogger == true and s.wolf_master_nandos == nil`) === true, `${at}: the backfill saw the cleared dungeons' creatures and not Shadowfang's`);
    exp = expectBook(qa);
    qa.check(exp.owned === 11, `${at}: eleven creature lines owned, the evolved Geomancer counting twice (${exp.owned})`);
    qa.check(qa.screen() === 'book' && bookCount(qa) === countText(exp.owned, exp.total, exp.seen), `${at}: the late count reads ${countText(exp.owned, exp.total, exp.seen)} (${bookCount(qa)})`);
    qa.mustClickText('By dungeon'); qa.advance(100);
    heads = renderedHeaders(qa);
    qa.check(JSON.stringify(heads) === JSON.stringify(exp.groups), `${at}: the late dungeon headers match (${JSON.stringify(heads)})`);
    qa.check(heads['Elwynn Forest'] && heads['Elwynn Forest'].split('/')[1] === heads['Elwynn Forest'].split('/')[2], `${at}: a cleared dungeon is fully seen (${heads['Elwynn Forest']})`);
    qa.unhover();
    // Every entry in every mode: the detail matches the state; the text-fit audit sees every string.
    const keys = qa.lua1(`local out = {} for _, item in ipairs(${BOOK}.grid.items) do for _, e in ipairs(item.entries or {}) do out[#out + 1] = e.key .. ":" .. e.state end end return table.concat(out, ";")`).split(';');
    for (const [label] of BOOK_MODES) {
      qa.mustClickText(label); qa.advance(100);
      let bad = 0;
      for (const ks of keys) {
        const [key, state] = ks.split(':');
        qa.lua1(`${BOOK}:Select("${key}"); ${BOOK}:ShowSelected(); return 1`); qa.advance(120);
        const name = detailText(qa, 'name'), s1 = detailText(qa, 'stats1'), sMax = detailText(qa, 'statsMax');
        const expName = qa.lua1(`return PP_NS.Creatures["${key}"].name`);
        const expStats = qa.lua1(`local ns = PP_NS; local P = ns.Progression; local m = P.maxLevel("${key}"); local a, b = P.stats("${key}", 1), P.stats("${key}", m)
          return string.format("Lv 1: HP %d  ATK %d  RCV %d|Lv %d: HP %d  ATK %d  RCV %d", a.hp, a.atk, a.rcv, m, b.hp, b.atk, b.rcv)`).split('|');
        let ok;
        if (state === 'owned') ok = name === expName && s1 === expStats[0] && sMax === expStats[1] && detailText(qa, 'activeName').startsWith('Active: ') && detailText(qa, 'leaderName').startsWith('Leader skill: ') && detailText(qa, 'owned').startsWith('In your collection');
        else if (state === 'seen') ok = name === expName && s1 === '' && detailText(qa, 'activeName') === '' && detailText(qa, 'places') !== '' && /^(Recruit it|Evolve .+) to see/.test(detailText(qa, 'note'));
        else ok = name === '???' && s1 === '' && detailText(qa, 'kind') === '' && detailText(qa, 'places') === '';
        if (!ok) { bad++; if (bad <= 3) qa.check(false, `${at}, ${label}: ${key} (${state}) detail: "${name}" / "${s1}" / "${detailText(qa, 'places')}"`); }
      }
      qa.check(bad === 0, `${at}, ${label}: every entry's detail matches its state (${keys.length} entries, ${bad} wrong)`);
      checkCards(qa, `${at}, ${label}, late save`);
    }
    // Two-dungeon drops read as one sentence; a boss drop names the first-clear rule.
    qa.lua1(`${BOOK}:Select("defias_bandit"); return 1`); qa.advance(50);
    qa.check(detailText(qa, 'places') === 'Drops in Westfall (20%) and The Deadmines (12%).', `${at}: the Bandit's two dungeons (${detailText(qa, 'places')})`);
    const placesTip = qa.tipOf(`${BOOK}.detail.placesHit`);
    qa.check(/Where it appears \| Drops in Westfall: Defias Trapper, Defias Watchman, 20% \(floors 3, 4\) \| Drops in The Deadmines: Defias Overseer, 12% \(floors 2, 4\)/.test(placesTip), `${at}: the places tooltip lists enemies and floors (${placesTip.slice(0, 120)})`);
    qa.unhover();
    qa.lua1(`${BOOK}:Select("edwin_vancleef"); return 1`); qa.advance(50);
    qa.check(detailText(qa, 'places') === 'Drops in The Deadmines (boss, 25%).', `${at}: a boss after the first clear (${detailText(qa, 'places')})`);
    qa.lua1(`${BOOK}:Select("kobold_geomancer"); return 1`); qa.advance(50);
    qa.check(detailText(qa, 'owned') === 'In your collection as Kobold Candlekeeper (Lv 14)', `${at}: a base form owned through its evolution (${detailText(qa, 'owned')})`);
    // --- Tooltips end inside the screen, in every mode, top and bottom.
    for (const [label] of BOOK_MODES) {
      qa.mustClickText(label); qa.advance(100);
      qa.lua1(`${BOOK}.grid:ScrollTo(0); return 1`);
      tipSweep(qa, `${at}, Book ${label} top`);
      qa.lua1(`${BOOK}.grid:ScrollTo(99); return 1`); qa.advance(50);
      tipSweep(qa, `${at}, Book ${label} bottom`);
    }
    // --- Coverage for the text-fit audit: every creature owned (the Skeleton and every evolved form included, every
    // dungeon open: the Retired group appears), each one opened; then everything seen with only the starters owned.
    if (uiScale === 0.64) {
      qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
        for key in pairs(ns.Creatures) do if not ns.Profile.findByKey(p, key) then PP_PROBE.give(key, 7 + #key % 9, #key % 3) end end
        PP_PROBE.unlockAll()
        for _, k in ipairs(ns.DungeonOrder) do if k ~= "gnomeregan" then p.dungeons[k].clears = 1 end end
        -- #88: Gnomeregan stays uncleared here, so the two zones it opens (Arathi, Stranglethorn) are opened directly.
        for _, z in ipairs({ "arathi", "stranglethorn" }) do p.dungeons[z] = { unlocked = true, clears = 0 } end
        ns.Profile.repair(p); ns.UI.Refresh(); return 1`);
      qa.mustClickText('All'); qa.advance(100);
      const allExp = expectBook(qa);
      qa.check(allExp.total === allExp.owned && allExp.total === qa.lua1('local n = 0 for _ in pairs(PP_NS.Creatures) do n = n + 1 end return n'), `${at}: with everything owned the book lists the whole roster, Skeleton included (${allExp.owned} / ${allExp.total})`);
      qa.check(bookCount(qa) === countText(allExp.owned, allExp.total, allExp.seen), `${at}: the all-owned count (${bookCount(qa)})`);
      const allKeys = qa.lua1(`local out = {} for _, item in ipairs(${BOOK}.grid.items) do for _, e in ipairs(item.entries or {}) do out[#out + 1] = e.key end end return table.concat(out, ";")`).split(';');
      let wrong = 0;
      for (const key of allKeys) {
        qa.lua1(`${BOOK}:Select("${key}"); ${BOOK}:ShowSelected(); return 1`); qa.advance(120);
        if (detailText(qa, 'stats1') === '' || !detailText(qa, 'owned').startsWith('In your collection')) wrong++;
      }
      qa.check(wrong === 0 && allKeys.length === allExp.total, `${at}: every owned creature's panel filled in (${allKeys.length}, ${wrong} wrong)`);
      qa.lua1(`${BOOK}:Select("lady_sarevess"); return 1`); qa.advance(50);
      qa.check(detailText(qa, 'places') === 'Fights in Blackfathom Deeps (elite).', `${at}: an elite that is a creature (${detailText(qa, 'places')})`);
      qa.lua1(`${BOOK}:Select("skeleton"); return 1`); qa.advance(50);
      qa.check(detailText(qa, 'name') === 'Mine Skeleton' && detailText(qa, 'places') === '', `${at}: the owned Skeleton is listed (${detailText(qa, 'name')})`);
      qa.mustClickText('By dungeon'); qa.advance(100);
      const dHeads = renderedHeaders(qa);
      qa.check(dHeads.Retired === '1/1/1', `${at}: the Retired group holds the Skeleton (${JSON.stringify(dHeads)})`);
      const last = qa.lua1(`return #${BOOK}.grid.items`);
      qa.lua1(`${BOOK}.grid:EnsureVisible(${last}); return 1`); qa.advance(50);
      const retiredRow = qa.lua1(`for i, row in ipairs(${BOOK}.grid.cells) do if row:IsVisible() and row.head:IsShown() and row.head.group.id == "retired" then return i end end return nil`);
      if (qa.check(!!retiredRow, `${at}: the Retired header is on screen at the bottom`)) {
        const t = qa.tipOf(`${BOOK}.grid.cells[${retiredRow}].head`);
        qa.check(/^Retired \| Owned 1 of 1\. Seen 1\. \| No longer drops anywhere/.test(t), `${at}: the Retired tooltip (${t.slice(0, 70)})`);
        qa.unhover();
      }
      tipSweep(qa, `${at}, Book by dungeon, everything owned, bottom`);
      // Everything seen, only the starters owned.
      qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
        local keep = {} for _, k in ipairs(ns.Starters.kobold.members) do keep[k] = true end
        for uid, e in pairs(p.collection) do if not keep[e.key] then p.collection[uid] = nil end end
        for _, t in ipairs(p.teams) do for s = 1, 5 do if t[s] and not p.collection[t[s]] then t[s] = nil end end end
        p.seen = {} for key in pairs(ns.Creatures) do p.seen[key] = true end
        ns.Profile.repair(p); ns.UI.Refresh(); return 1`);
      qa.mustClickText('All'); qa.advance(100);
      const seenExp = expectBook(qa);
      qa.check(seenExp.owned === 4 && seenExp.seen === seenExp.total && bookCount(qa) === countText(4, seenExp.total, seenExp.total), `${at}: everything seen, four owned (${bookCount(qa)})`);
      const seenKeys = qa.lua1(`local out = {} for _, item in ipairs(${BOOK}.grid.items) do for _, e in ipairs(item.entries or {}) do if e.state == "seen" then out[#out + 1] = e.key end end end return table.concat(out, ";")`).split(';');
      let wrongSeen = 0;
      for (const key of seenKeys) {
        qa.lua1(`${BOOK}:Select("${key}"); ${BOOK}:ShowSelected(); return 1`); qa.advance(120);
        if (detailText(qa, 'name') === '' || detailText(qa, 'name') === '???' || detailText(qa, 'stats1') !== '' || detailText(qa, 'places') === '') wrongSeen++;
      }
      qa.check(wrongSeen === 0 && seenKeys.length === seenExp.total - 4, `${at}: every seen creature's panel shows its name and where (${seenKeys.length}, ${wrongSeen} wrong)`);
      checkCards(qa, `${at}, everything seen`);
    }
    // The Team screen's layout is untouched by the fourth nav button.
    qa.mustClickText('Team'); qa.advance(300);
    checkTeamLayout(qa, `${at}, Team after the Book`);
    checkNav(qa, `${at}, Team`);
    qa.checkIdle(`${at}, Team`);
    openBook(qa);
    qa.checkIdle(`${at}, Book`);
    qa.harvest(`book at ${at}`);
    if (uiScale !== 1.0) { cov.add(qa.coverage(), 'book'); results.push({ name: 'book@0.64', what: at, checks: qa.checks, failed: qa.failed, info: '', actives: '', ms: 0 }); }
  }
});

// Guild helpers (#39): two emulated clients in one guild (world.link), the real addon on both sides. Lua is used only
// to read state, to set up profiles and to inject raw addon messages (world.receiveAddonMessage); every pick, borrow
// and run is a real click or drag.
const NET = 'PP_NS.HelperNet';
const helpersPanel = `${HOME}.helpers`;
const helperCaption = (qa) => plain(qa.lua1(`return ${HOME}.team.cards[6].caption:GetText()`));
const rosterKeys = (qa) => qa.lua1(`local o = {} for _, r in ipairs(${NET}.List()) do o[#o + 1] = r.name .. "=" .. r.key .. ":" .. r.level .. ":" .. r.skill end return table.concat(o, ";")`) || '';
const dropped = (qa, reason) => qa.lua1(`return ${NET}._state().dropped["${reason}"] or 0`);
const panelShown = (qa) => qa.lua1(`local h = ${helpersPanel}; return h ~= nil and h:IsShown()`) === true;
const sends = (qa) => qa.w.addonLog.filter((e) => e.result === 0).length;
// Advances two linked worlds together (messages travel on the receiver's next frame).
function tickBoth(a, b, ms, step = 100) {
  for (let t = 0; t < ms; t += step) { a.w.advance(step); b.w.advance(step); }
}

scenario('helpers', 'GUILD HELPERS (#39): two linked clients exchange helpers at login (own echo ignored), garbage, oversized, unknown, wrong-version and flooding messages are dropped without errors, Home\'s slot-6 card offers the helpers, the panel borrows one (the Restricted medal and the preview follow), a run plays with the borrowed helper (no uid, tooltip, /reload, no XP, results title), combat defers a send, Ask again and putting a helper back work', (ctx) => {
  // The guildmate: a kobold player who shares a Black Whelp.
  const peer = new QA('helpers-peer', { seed: 910, playerName: 'Gromm Stonebreaker' });
  peer.chooseStarter('kobold');
  peer.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true
    local uid = PP_PROBE.give("black_whelp", 9, 1)
    assert(PP_NS.Game.setSharedHelper(PuzzlesPeonsDB, uid))
    return 1`);
  peer.esc();

  const qa = ctx.make({ seed: 909, playerName: 'Alice Peon' });
  qa.chooseStarter('murloc');
  if (!qa.check(qa.lua1('return PP_NS.Helpers ~= nil and PP_NS.HelperNet ~= nil and PP_NS.Game.setSharedHelper ~= nil') === true, 'the core and the transport have guild helpers')) return;
  qa.check(qa.lua1('return PP_NS.HelperNet.Available()') === true, 'the emulated client has C_ChatInfo');
  qa.check(qa.lua1('return PP_NS.UI.Data.helpersOn()') === false, 'before the first Elwynn run helpers are off (the tutorial run cannot borrow)');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  qa.check(qa.lua1('return PP_NS.UI.Data.helpersOn()') === true, 'after it they are on');
  qa.check(qa.lua1(`return ${NET}._state().registered`) === true && qa.lua1('return C_ChatInfo.IsAddonMessagePrefixRegistered(PP_NS.Helpers.PREFIX)') === true, 'the prefix is registered at login');

  // --- Join the guild: both sides broadcast, each files the other and drops its own echo.
  qa.w.link(peer.w);
  qa.lua1(`${NET}.Sync(true); return 1`);
  peer.lua1(`${NET}.Sync(true); return 1`);
  tickBoth(qa, peer, 14000);
  qa.check(rosterKeys(qa) === 'Gromm Stonebreaker=black_whelp:9:1', `Alice has Gromm's helper (${rosterKeys(qa)})`);
  qa.check(rosterKeys(peer) === 'Alice Peon=murloc_tidehunter:1:0', `Gromm has Alice's leader, the default share (${rosterKeys(peer)})`);
  qa.check(dropped(qa, 'self') >= 1, `Alice's own echo was dropped as self (${dropped(qa, 'self')})`);
  qa.check(sends(qa) >= 1 && sends(peer) >= 1, `both sides sent (${sends(qa)} / ${sends(peer)})`);
  const gaps = qa.w.addonLog.filter((e) => e.result === 0).map((e) => e.time);
  qa.check(gaps.every((t, i) => i === 0 || t - gaps[i - 1] >= 4.9), `Alice's sends are at least SEND_GAP apart (${gaps.map((t) => t.toFixed(1)).join(', ')})`);
  qa.harvest('exchange at login');

  // --- The default share follows the team: Gromm drops his chosen share, changes leader, and Alice's list follows
  // without anyone pressing "Share next" (the Team and Home screens re-send when the share changed).
  peer.lua1('PP_NS.Game.setSharedHelper(PuzzlesPeonsDB, nil); return 1');
  peer.open(); toHome(peer);
  tickBoth(qa, peer, 8000);
  qa.check(rosterKeys(qa) === 'Gromm Stonebreaker=kobold_geomancer:1:0', `with no chosen share Gromm's leader goes out (${rosterKeys(qa)})`);
  const tunneler = peer.lua1('return PP_PROBE.uidOf("kobold_tunneler")');
  peer.lua1(`assert(PP_NS.Game.setTeamSlot(PuzzlesPeonsDB, PuzzlesPeonsDB.profile.activeTeam, 1, ${tunneler})); return 1`);
  peer.mustClickText('Team'); peer.advance(300);
  tickBoth(qa, peer, 8000);
  qa.check(rosterKeys(qa) === 'Gromm Stonebreaker=kobold_tunneler:1:0', `a new leader on the Team screen is shared (${rosterKeys(qa)})`);
  const sentSoFar = sends(peer);
  toHome(peer); peer.mustClickText('Team'); peer.advance(300); toHome(peer);
  tickBoth(qa, peer, 6000);
  qa.check(sends(peer) === sentSoFar, 'screens that show an unchanged share send nothing');
  peer.lua1('PP_NS.Game.setSharedHelper(PuzzlesPeonsDB, PP_PROBE.uidOf("black_whelp")); return 1');
  toHome(peer); peer.esc();
  tickBoth(qa, peer, 8000);
  qa.check(rosterKeys(qa) === 'Gromm Stonebreaker=black_whelp:9:1', `the chosen share is back (${rosterKeys(qa)})`);
  peer.harvest('peer share changes');

  // --- Untrusted input: nothing of this reaches the roster, nothing errors.
  const P = 'PP_NS.Helpers.PREFIX';
  // Each injection a second apart, so the per-sender rate limit does not hide the real reason.
  const raw = (text, sender = 'Troll Face', channel = 'GUILD') => { qa.w.receiveAddonMessage(qa.lua1(`return ${P}`), text, channel, sender); qa.w.advance(1100); };
  const before = rosterKeys(qa);
  raw('garbage');
  raw('H:1:black_whelp:1:0:' + 'x'.repeat(300));
  raw('H:1:dragon_of_doom:1:0:');
  raw('H:7:black_whelp:1:0:');
  raw('H:1:black_whelp:999999:0:');
  raw('H:1:black_whelp:5:0:', 'Alice-Peon');                       // our own name, another spelling
  raw('H:1:hogger:5:0:', 'Whisperer', 'WHISPER');                  // not the guild channel
  raw('H:1:hogger:5:0:', '');                                       // no sender
  qa.w.receiveAddonMessage('OtherAddon', 'H:1:hogger:5:0:', 'GUILD', 'Troll Face'); qa.w.advance(1100);   // another prefix
  qa.check(rosterKeys(qa) === before, `none of it changed the roster (${rosterKeys(qa)})`);
  // A good record from a coloured name is filed under the plain name, once.
  raw('H:1:black_whelp:5:0:', '|cffff0000Troll Face|r');
  raw('H:1:black_whelp:5:0:', 'Troll-Face');
  qa.check(rosterKeys(qa) === before + ';Troll Face=black_whelp:5:0', `a coloured and a hyphenated name are one sender (${rosterKeys(qa)})`);
  qa.check(dropped(qa, 'malformed') >= 1 && dropped(qa, 'tooLong') >= 1 && dropped(qa, 'unknownCreature') >= 1 && dropped(qa, 'version') >= 1 && dropped(qa, 'badSender') >= 1,
    `each drop has its reason (${JSON.stringify(qa.lua1(`local o = {} for k, v in pairs(${NET}._state().dropped) do o[#o + 1] = k .. "=" .. v end table.sort(o) return table.concat(o, ",")`))})`);
  qa.check(dropped(qa, 'self') >= 2, 'the message under our own name (Alice-Peon) was dropped as self');
  // A flood from one sender: one message per second is read, the rest dropped; a second sender with the longest
  // creature name and a long name (textfit) is filed.
  const longKey = qa.lua1('local best, len = nil, 0 for k, c in pairs(PP_NS.Creatures) do if not c.retired and #c.name > len then best, len = k, #c.name end end return best');
  const longLevel = qa.lua1(`return PP_NS.Progression.maxLevel("${longKey}")`);
  for (let i = 0; i < 5; i++) qa.w.receiveAddonMessage(qa.lua1(`return ${P}`), `H:1:${longKey}:${i + 1}:0:`, 'GUILD', 'Verylongfirstname Verylongsurnamehere');
  qa.w.advance(16);
  qa.check(dropped(qa, 'rateLimited') >= 4, `a burst from one sender is rate-limited (${dropped(qa, 'rateLimited')} dropped)`);
  qa.w.advance(1100);
  qa.w.receiveAddonMessage(qa.lua1(`return ${P}`), `H:1:${longKey}:${longLevel}:0:`, 'GUILD', 'Verylongfirstname Verylongsurnamehere');
  qa.w.advance(500);
  qa.check(qa.lua1(`return ${NET}.Count()`) === 3, `three helpers now (${rosterKeys(qa)})`);
  const longName = qa.lua1(`for _, r in ipairs(${NET}.List()) do if r.key == "${longKey}" then return r.name end end return nil`);
  qa.check(typeof longName === 'string' && longName.length <= qa.lua1('return PP_NS.Helpers.NAME_MAX'), `the long sender name is capped (${longName})`);
  qa.harvest('untrusted input');

  // --- Home: the slot-6 card offers the helpers; an empty roster would have left it exactly as before.
  toHome(qa);
  // Merged with #62: the list also holds the day's three wandering adventurers, so the caption no longer says "Guild".
  qa.check(helperCaption(qa) === 'Helper', `the slot-6 card reads "Helper" (#82) (${helperCaption(qa)})`);
  let tip = qa.tipOf(`${HOME}.team.cards[6]`);
  qa.check(/6 helpers available\./.test(tip) && /Click to open the helper picker/.test(tip), `its tooltip says so (${tip})`);
  qa.unhover();
  checkHomeTeamRow(qa, 'home, helpers on offer');
  const hpBefore = qa.lua1('return PP_NS.UI.Data.teamPreview().hp');
  qa.clickRegion(`${HOME}.team.cards[6]`, 'the slot-6 card');
  qa.check(panelShown(qa), 'the Guild helpers panel opens');
  qa.check(qa.lua1(`local n = 0 for _, c in ipairs(${helpersPanel}.list.cells) do if c:IsVisible() and c.helper and c.helper.source == "guild" then n = n + 1 end end return n`) === 3, "three guildmates' rows");
  const rowOf = (name) => qa.lua1(`for i, c in ipairs(${helpersPanel}.list.cells) do if c:IsVisible() and c.helper and c.helper.from == "${name}" then return i end end return nil`);
  const gromm = rowOf('Gromm Stonebreaker');
  qa.check(!!gromm, 'Gromm\'s row is listed');
  qa.check(plain(qa.lua1(`return ${helpersPanel}.list.cells[${gromm}].name:GetText()`)) === 'Black Whelp  Lv 9', `the row names the creature and level (${plain(qa.lua1(`return ${helpersPanel}.list.cells[${gromm}].name:GetText()`))})`);
  qa.check(plain(qa.lua1(`return ${helpersPanel}.list.cells[${gromm}].from:GetText()`)) === 'from Gromm Stonebreaker', 'and who shares it');
  qa.check(plain(qa.lua1(`return ${helpersPanel}.own.name:GetText()`)) === 'Murloc Tidehunter  Lv 1' && qa.lua1(`return ${helpersPanel}.own.label:GetText()`) === 'You share your leader',
    `Alice shares her leader by default (${plain(qa.lua1(`return ${helpersPanel}.own.name:GetText()`))})`);
  qa.check(plain(qa.lua1(`return ${helpersPanel}.status:GetText()`)) === 'Sharing with friends and guildmates.', `the status line names the link (${plain(qa.lua1(`return ${helpersPanel}.status:GetText()`))})`);
  tip = qa.tipOf(`${helpersPanel}.list.cells[${gromm}]`);
  qa.check(/^Black Whelp/.test(tip) && /Gromm Stonebreaker \(Guildmate\)/.test(tip) && /Level 9 /.test(tipFull(qa)), `the row's tooltip is the creature's, with its owner (${tipFull(qa)})`);
  qa.unhover();
  qa.hoverSweep();

  // Borrow: the card, the totals, the preview and the Restricted medal follow.
  qa.clickRegion(`${helpersPanel}.list.cells[${gromm}].borrow`, 'Borrow on Gromm\'s row');
  qa.check(qa.lua1(`return ${NET}.Picked() ~= nil and ${NET}.Picked().name == "Gromm Stonebreaker"`) === true, 'the helper is picked');
  qa.check(plain(qa.lua1(`return ${helpersPanel}.status:GetText()`)) === 'Black Whelp from Gromm Stonebreaker joins your next run as the helper.', `the note says so (${plain(qa.lua1(`return ${helpersPanel}.status:GetText()`))})`);
  qa.check(plain(qa.lua1(`return ${helpersPanel}.list.cells[${gromm}].borrow.label:GetText()`)) === 'Borrowed', 'the button reads Borrowed');
  const pv = qa.lua1('local p = PP_NS.UI.Data.teamPreview(); return (p.borrowed and p.borrowed.from or "-") .. "|" .. p.hp .. "|" .. tostring(p.helper)');
  qa.check(pv === `Gromm Stonebreaker|${qa.lua1('return PP_NS.UI.Data.teamPreview().hp')}|${qa.lua1('return PP_NS.Creatures.black_whelp.leader')}` && qa.lua1('return PP_NS.UI.Data.teamPreview().hp') > hpBefore, `the preview has the borrowed helper and more HP (${pv} vs ${hpBefore})`);
  qa.clickRegion(`${helpersPanel}.done`, 'Done');
  qa.check(!panelShown(qa), 'Done closes the panel');
  qa.check(helperCaption(qa) === 'Borrowed' && qa.lua1(`return ${HOME}.team.cards[6].info.key`) === 'black_whelp', `the slot-6 card shows the borrowed whelp captioned "Borrowed" (${helperCaption(qa)})`);
  tip = qa.tipOf(`${HOME}.team.cards[6]`);
  qa.check(/^Black Whelp/.test(tip) && /Helper from Gromm Stonebreaker\./.test(tip), `its tooltip names the owner (${tip})`);
  qa.unhover();
  qa.check(/Helper · Dragon's Hunger/.test(plain(qa.lua1(`return ${HOME}.team.helper:GetText()`))), `the helper skill line is the whelp's (${plain(qa.lua1(`return ${HOME}.team.helper:GetText()`))})`);
  if (qa.lua1('local c = PP_NS.Creatures.black_whelp; return c.attr == "fire" or c.sub == "fire"')) {
    tip = qa.tipOf(restrictedMedal(qa, 'elwynn'));
    qa.check(/Your team does not qualify: Black Whelp\./.test(tip), `Elwynn's No Fire medal counts the borrowed whelp (${tip})`);
    qa.unhover();
  }
  checkHomeTeamRow(qa, 'home, a helper borrowed');
  qa.harvest('home with a borrowed helper');

  // --- A run with the borrowed helper (#62: slot 6). Alice's own whelp in slot 5 is her fifth member and plays too.
  const ownWhelp = qa.lua1('local p = PuzzlesPeonsDB.profile; local uid = PP_PROBE.give("black_whelp", 3); p.teams[p.activeTeam][5] = uid; return uid');
  toHome(qa);
  qa.check(helperCaption(qa) === 'Borrowed' && qa.lua1(`return ${HOME}.team.cards[5].info.uid`) === ownWhelp, 'Alice\'s whelp shows in slot 5 and the borrowed one in slot 6');
  if (!qa.startDungeon('elwynn')) return;
  const shape = teamShape(qa);
  qa.check(shape === '6:murloc_tidehunter,murloc_forager,murloc_oracle,murloc_coastrunner,black_whelp,black_whelp*', `the run's team has Alice's whelp in slot 5 and the borrowed whelp as the helper (${shape})`);
  qa.check(qa.lua1('local m = PuzzlesPeonsDB.run.team[6]; return m.uid == nil and m.level == 9 and m.skill == 1 and m.borrowed.from') === 'Gromm Stonebreaker', 'the member has no uid, level 9, skill 1 and its owner');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.run.team[6].hp == PP_NS.Progression.stats("black_whelp", 9).hp`) === true, 'its stats were recomputed here');
  tip = qa.tipOf('PP_NS.Screens.battle._state().cards[6]');
  qa.check(/Borrowed from Gromm Stonebreaker\. Earns no XP and goes home after this run\./.test(tip), `the battle card says whose it is (${tip})`);
  // #117: the battle card has the shared layout: level right of the colour line, the cooldown right of the active's
  // name, the skill's state under its effect, and the helper's leader skill marked in effect.
  tip = tipFull(qa);
  qa.check(/^Black Whelp {2}\*+ \| [^|]+ {2}Level 9 \| HP [\d,]+ {3}ATK [\d,]+ {3}RCV [\d,]+ \| +\| Active: [^|]+ {2}Cooldown \d+ \| [^|]+ \| Ready/.test(tip)
    && /\| Leader skill: [^|]+ {2}In effect \| /.test(tip), `the battle card's sections (${tip})`);
  qa.unhover();
  qa.drag(qa.plan()); qa.settle();

  // Combat holds a send back; leaving combat lets it through.
  const sentBefore = sends(qa);
  qa.w.setCombat(true);
  qa.lua1(`${NET}.Sync(true); return 1`);
  qa.advance(8000);
  qa.check(sends(qa) === sentBefore && qa.lua1(`return ${NET}._state().pendingRecord ~= nil`) === true, 'in combat the broadcast waits');
  qa.w.setCombat(false);
  qa.advance(7000);
  qa.check(sends(qa) === sentBefore + 1 && qa.lua1(`return ${NET}._state().pendingRecord == nil`) === true, 'after combat it goes out');

  // /reload mid-run: the borrowed helper is still on the team (the roster starts empty: it lives in the session).
  qa.reload(cov);
  qa.check(teamShape(qa) === shape && qa.lua1('return PuzzlesPeonsDB.run.team[6].borrowed.from') === 'Gromm Stonebreaker', 'the run keeps its borrowed helper across /reload');
  qa.check(qa.lua1(`return ${NET}.Count()`) === 0 && qa.lua1(`return ${NET}.Picked() == nil`) === true, 'the roster and the pick start over after /reload');
  qa.open();
  qa.check(qa.screen() === 'battle', 'back on the battle screen');
  const whelpXp = qa.lua1(`return PuzzlesPeonsDB.profile.collection[${ownWhelp}].xp .. ":" .. PuzzlesPeonsDB.profile.collection[${ownWhelp}].level`);
  const collectionN = qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.profile.collection) do n = n + 1 end return n');
  const { result } = qa.playRun({ stats: ctx.stats });
  ctx.info.push(`run ${result}`);
  qa.check(result === 'victory' || result === 'defeat', `the run ended (${result})`);
  const res = qa.lua1('local r = PuzzlesPeonsDB.lastResult; return (r.helper and r.helper.from or "-") .. "|" .. #PP_NS.UI.Data.result().members .. "|" .. r.camp.count');
  const [resFrom, resRows, campCount] = res.split('|');
  qa.check(resFrom === 'Gromm Stonebreaker', `the result names the borrowed helper (${res})`);
  qa.check(Number(resRows) === 5 && Number(campCount) === 0, `the results list five XP rows, Alice's own five (${res})`);
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${ownWhelp}].xp .. ":" .. PuzzlesPeonsDB.profile.collection[${ownWhelp}].level`) !== whelpXp, `Alice's own whelp earned the run's XP (${whelpXp} -> ${qa.lua1(`return PuzzlesPeonsDB.profile.collection[${ownWhelp}].xp .. ":" .. PuzzlesPeonsDB.profile.collection[${ownWhelp}].level`)})`);
  const newRecruits = qa.lua1('local n = 0 for _, r in ipairs(PuzzlesPeonsDB.lastResult.recruits) do if not r.duplicate then n = n + 1 end end return n');
  qa.check(qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.profile.collection) do n = n + 1 end return n') === collectionN + newRecruits, `only the run's recruits joined the collection, never the borrowed helper (${newRecruits} recruits)`);
  qa.check(qa.lua1('for _, lu in ipairs(PuzzlesPeonsDB.lastResult.levelUps) do if lu.uid == nil then return false end end return true') === true, 'no level-up without a uid');
  qa.check(qa.containing('helper from Gromm Stonebreaker').length === 1, `the team header names the helper (${qa.containing('helper from').map((r) => r.plainText()).join(' / ')})`);
  qa.hoverSweep();
  qa.leaveResults('Continue', { watch: true });

  // --- Back home with an empty roster: slot 6 is an empty place for a helper (#62).
  toHome(qa);
  qa.check(helperCaption(qa) === 'Helper' && qa.lua1(`return ${HOME}.team.cards[6].info == nil`) === true, `with no guild helpers received slot 6 is empty, the adventurers still on offer (${helperCaption(qa)})`);
  qa.clickRegion(`${HOME}.team.cards[6]`, 'the slot-6 card with an empty roster');
  qa.check(panelShown(qa), 'the picker opens: the wandering adventurers are always there');
  qa.clickRegion(`${helpersPanel}.done`, 'Done');
  qa.clickRegion(`${HOME}.team.edit`, 'Edit team');
  qa.check(qa.screen() === 'team', 'Edit team opens the Team screen');
  // #62: the Team screen's slot-6 card opens the helper list on Home (no bounce back to Team).
  qa.clickRegion(`${TEAMS}.slots[6]`, "the Team screen's slot-6 card");
  qa.check(qa.screen() === 'home' && panelShown(qa), `it opens the helper list on Home (screen ${qa.screen()})`);
  qa.check(qa.lua1(`local n = 0 for _, c in ipairs(${helpersPanel}.list.cells) do if c:IsVisible() and c.helper and c.helper.source == "adventurer" then n = n + 1 end end return n`) === 3, 'with the three wandering adventurers');
  qa.clickRegion(`${helpersPanel}.done`, 'Done');
  toHome(qa);

  // --- Ask again: Gromm answers the request and Alice's list fills; clicking Borrowed again puts the helper back.
  qa.w.link(peer.w);   // links survive a /reload; this is a no-op that documents the dependency
  tickBoth(qa, peer, 3000);   // Gromm's client catches up on what arrived while only Alice's clock ran
  const peerSent = sends(peer);
  qa.check(qa.lua1('return PP_NS.UI.Data.requestHelpers()') === true, 'Alice asks the guild');
  tickBoth(qa, peer, 12000);
  qa.check(sends(peer) > peerSent, `Gromm answered the request (${sends(peer) - peerSent} send)`);
  qa.check(rosterKeys(qa) === 'Gromm Stonebreaker=black_whelp:9:1', `Alice's list has Gromm's helper again (${rosterKeys(qa)})`);
  const again = qa.lua1('return PP_NS.UI.Data.requestHelpers()');
  qa.check(again === false, 'a second request right away is refused (one per 30 s)');
  toHome(qa);
  qa.check(helperCaption(qa) === 'Helper', `the card offers it with the adventurers (${helperCaption(qa)})`);
  qa.clickRegion(`${HOME}.team.cards[6]`, 'the slot-6 card');
  qa.clickRegion(`${helpersPanel}.list.cells[1].borrow`, 'Borrow');
  qa.check(qa.lua1(`return ${NET}.Picked() ~= nil`) === true, 'borrowed');
  qa.clickRegion(`${helpersPanel}.list.cells[1].borrow`, 'Borrowed (put it back)');
  qa.check(qa.lua1(`return ${NET}.Picked() == nil`) === true && plain(qa.lua1(`return ${helpersPanel}.status:GetText()`)) === 'No helper for your next run. Slot 6 stays empty.', `Borrowed puts the borrowed helper back (${plain(qa.lua1(`return ${helpersPanel}.status:GetText()`))})`);
  qa.check(plain(qa.lua1(`return ${helpersPanel}.list.cells[1].borrow.label:GetText()`)) === 'Borrow', 'the buttons follow');
  // Share next: Alice shares her second member; Gromm sees the change.
  qa.clickRegion(`${helpersPanel}.own.next`, 'Share next');
  qa.check(qa.lua1('return PP_NS.Game.sharedHelper(PuzzlesPeonsDB).key') === 'murloc_forager', 'Share next moves to the second member');
  qa.check(/^Now sharing Murloc Forager\.$/.test(plain(qa.lua1(`return ${helpersPanel}.status:GetText()`))), `and says so (${plain(qa.lua1(`return ${helpersPanel}.status:GetText()`))})`);
  tickBoth(qa, peer, 8000);
  // Any skill level: the run Alice just won may have recruited a duplicate Forager (it depends on the drops).
  qa.check(/^Alice Peon=murloc_forager:\d+:\d+$/.test(rosterKeys(peer)), `Gromm's list follows (${rosterKeys(peer)})`);
  // Ask again from the button: refused for now, said in the note.
  qa.clickRegion(`${helpersPanel}.ask`, 'Ask again');
  qa.check(/You asked a moment ago\./.test(plain(qa.lua1(`return ${helpersPanel}.status:GetText()`))), `Ask again right after a request says to wait (${plain(qa.lua1(`return ${helpersPanel}.status:GetText()`))})`);
  qa.hoverSweep();
  qa.clickRegion(`${helpersPanel}.done`, 'Done');
  // The shade closes the panel too, and Escape (the window) never leaves it half open.
  qa.clickRegion(`${HOME}.team.cards[6]`, 'the slot-6 card');
  qa.w.click(...qa.w.centerOf(qa.w.getFrame('PuzzlesPeonsFrame')).map((v, i) => v + (i === 0 ? 0 : 300)));
  qa.advance(50);
  qa.check(!panelShown(qa), 'a click on the shade closes the panel');
  checkHomeTeamRow(qa, 'home, after the helper flows');
  qa.checkIdle('home with the roster filled');

  // --- A lost run with a long-named helper: the results title (the short form) with a 28-character name.
  qa.w.receiveAddonMessage(qa.lua1(`return ${P}`), `H:1:${longKey}:${longLevel}:0:`, 'GUILD', 'Verylongfirstname Verylongsurnamehere');
  qa.w.advance(500);
  toHome(qa);
  qa.clickRegion(`${HOME}.team.cards[6]`, 'the slot-6 card');
  const longRow = rowOf(longName);
  if (qa.check(!!longRow, `the long-named helper is listed (${longName})`)) qa.clickRegion(`${helpersPanel}.list.cells[${longRow}].borrow`, 'Borrow the long-named helper');
  qa.clickRegion(`${helpersPanel}.done`, 'Done');
  if (!qa.startDungeon('elwynn')) return;
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[#PuzzlesPeonsDB.run.team].borrowed.from') === longName, 'the run has the long-named helper');
  qa.lua1('PuzzlesPeonsDB.run.earned.xp = 100; return 1');   // as if floors were cleared: an abandon pays half, so the rows show
  abandonRun(qa);
  qa.advance(800);
  qa.check(qa.screen() === 'results', `results after the abandon (${qa.screen()})`);
  const lostTitle = `Half XP, helper from ${longName}`;
  qa.check(qa.exact(lostTitle).length === 1, `the lost run's team title names the helper in its short form (${qa.containing('helper from').map((r) => r.plainText()).join(' / ')})`);
  qa.hoverSweep();
  qa.leaveResults('Continue');

  // --- The keepalive: past Helpers.EXPIRY, a guildmate still online is still listed (their share went out again),
  // while a sender that never spoke again has gone.
  // #82: the borrow ended when its run started; borrow the long-named helper again to see the pick go with its record.
  qa.check(qa.lua1(`return ${NET}.Picked() == nil`) === true, 'the borrow ended when its run started (#82)');
  qa.lua1(`return ${NET}.Pick(PP_NS.Helpers.normName("${longName}"))`);
  const alicePicked = qa.lua1(`return ${NET}.Picked() ~= nil`);
  const expiry = qa.lua1('return PP_NS.Helpers.EXPIRY');
  const [aliceSent, peerSentBefore] = [sends(qa), sends(peer)];
  tickBoth(qa, peer, (expiry + 100) * 1000, 1000);
  qa.check(rosterKeys(qa) === 'Gromm Stonebreaker=black_whelp:9:1', `after ${expiry} s Gromm is still listed and the silent sender has gone (${rosterKeys(qa)})`);
  qa.check(/^Alice Peon=murloc_forager:\d+:\d+$/.test(rosterKeys(peer)), `and Alice on Gromm's side (${rosterKeys(peer)})`);
  qa.check(sends(qa) > aliceSent && sends(peer) > peerSentBefore, `both clients re-sent on the keepalive (${sends(qa) - aliceSent} / ${sends(peer) - peerSentBefore} sends)`);
  qa.check(alicePicked === true && qa.lua1(`return ${NET}.Picked() == nil`) === true, 'the pick of the long-named helper went with its record');
  qa.checkIdle('after the keepalive wait');

  peer.harvest('peer end');
  qa.check(peer.failed === 0, `the guildmate's client had no failures (${peer.failures.join('; ')})`);
});

// ---------------------------------------------------------------------------------------------------------------
scenario('friendhelpers', 'FRIEND HELPERS (#61): reciprocal WoW friends exchange whispers outside a guild, Puzzles friends can be added and removed, and offline records survive reload and expire', (ctx) => {
  const qa = ctx.make({ seed: 611, playerName: 'Alice Peon', inGuild: false });
  const peer = new QA('friendhelpers-peer', { seed: 612, playerName: 'Brynn Stone', inGuild: false });
  qa.chooseStarter('murloc');
  peer.chooseStarter('kobold');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  toHome(qa);

  const panel = helpersPanel;
  const helperCard = `${HOME}.team.cards[PP_NS.UI.Data.helperSlot()]`;
  const friends = `${panel}.friendsPanel`;
  const source = (row) => qa.lua1(`return ${panel}.list.cells[${row}].source:GetText()`);
  const prefix = qa.lua1('return PP_NS.Helpers.PREFIX');
  const inject = (name, text, channel = 'WHISPER') => {
    qa.w.receiveAddonMessage(prefix, text, channel, name);
    qa.advance(1100);
  };
  const rowCount = () => qa.lua1('return #PP_NS.UI.Data.helperList()');
  qa.clickRegion(helperCard, 'Helper with an empty list');
  // Merged with #62: with no friends or guildmates the picker still holds the day's three wandering adventurers.
  qa.check(panelShown(qa) && rowCount() === 3 && qa.lua1('for _, h in ipairs(PP_NS.UI.Data.helperList()) do if h.source ~= "adventurer" then return false end end return true') === true,
    `the picker opens with only the three wandering adventurers (${rowCount()} rows)`);
  qa.clickRegion(`${panel}.friends`, 'Friends');
  qa.check(qa.exact('Your Puzzles friends list is empty.').length === 1, 'the empty Friends panel opens');
  qa.clickRegion(`${friends}.input`, 'Character name');
  qa.w.typeText('Alda-OtherRealm\n');
  qa.check(qa.lua1('return PuzzlesPeonsDB.helperFriends["alda-otherrealm"]') === 'Alda-OtherRealm', 'Enter adds a realm-qualified Puzzles friend to the account save');
  qa.check(qa.exact('Friend added.').length === 1, 'the panel confirms the add');
  qa.clickRegion(`${friends}.back`, 'Back');
  qa.check(panelShown(qa) && qa.exact('Available helpers').length === 1, 'Back returns to the picker');
  const menu = qa.w.playerMenu({ unit: 'target', name: 'Rook', fullName: 'Rook-Emulator' });
  const entry = menu.find((item) => item.text === 'Add as Puzzles friend');
  qa.check(!!entry && qa.w.playerMenu({ name: 'Rook' }).length === 0, 'the context action needs a player unit with a usable address');
  if (entry) {
    qa.w.setCombat(true);
    entry.click();
    qa.w.setCombat(false);
    qa.check(qa.lua1('return PuzzlesPeonsDB.helperFriends["rook-emulator"] == nil') === true, 'a menu action queued before combat cannot add a friend in combat');
    qa.open(); toHome(qa);
    if (!panelShown(qa)) qa.clickRegion(helperCard, 'Open helper picker');
    entry.click();
    qa.check(qa.lua1('return PuzzlesPeonsDB.helperFriends["rook-emulator"]') === 'Rook-Emulator', 'the supported player menu adds a Puzzles friend');
    qa.clickRegion(`${panel}.friends`, 'Friends after menu add');
    qa.clickRegion(`${friends}.list.cells[2].remove`, 'Remove menu friend');
    qa.clickRegion(`${friends}.back`, 'Back after menu add');
  }

  qa.w.link(peer.w);
  qa.w.setWowFriends([{ name: 'Brynn Stone', connected: true }, { name: 'Dara', connected: false }]);
  peer.w.setWowFriends([{ name: 'Alice Peon', connected: true }]);
  tickBoth(qa, peer, 32000);
  const whispers = (q) => q.w.addonLog.filter((e) => e.chatType === 'WHISPER');
  qa.check(whispers(qa).some((e) => e.text === 'R:1' && e.target === 'Brynn Stone' && e.result === 0), 'an online WoW friend receives a request');
  qa.check(whispers(peer).some((e) => e.text.startsWith('H:1:') && e.target === 'Alice Peon' && e.result === 0), 'the peer answers by whisper');
  qa.check(whispers(qa).every((e) => ['Brynn Stone', 'Alda-OtherRealm'].includes(e.target)), 'only friends are contacted, and offline WoW entries are skipped');
  qa.check(whispers(qa).every((e, i, all) => i === 0 || e.time - all[i - 1].time >= 4.9), 'whisper attempts respect the send gap');

  inject('Brynn Stone-OtherRealm', 'H:1:black_whelp:9:0:');
  inject('Intruder', 'R:1');
  inject('Dara', 'H:1:unknown:9:0:');
  qa.check(dropped(qa, 'notFriend') === 2 && dropped(qa, 'unknownCreature') === 1, 'nonfriends, cross-realm homonyms and unknown creatures are rejected');
  qa.w.receiveAddonMessage(prefix, 'H:1:water_elemental:12:0:a1', 'WHISPER', 'Alda-OtherRealm');
  qa.w.receiveAddonMessage(prefix, 'H:1:black_whelp:9:0:', 'WHISPER', 'Alda-OtherRealm');
  qa.advance(1100);
  qa.check(dropped(qa, 'rateLimited') >= 1, 'a burst from a friend is rate limited');
  qa.w.setWowFriends([{ name: 'Brynn Stone', connected: true }, { name: 'Alda-OtherRealm', connected: false }]);
  qa.w.advanceServerTime(120);
  inject('Guildmate', 'H:1:black_whelp:9:0:', 'GUILD');
  inject('Brynn Stone', 'H:1:kobold_geomancer:1:0:', 'GUILD');
  qa.check(rowCount() === 6, `a friend in both rosters has one row (3 network rows and 3 adventurers: ${rowCount()})`);
  qa.check(source(1) === 'WoW friend, online (just now)' && source(2) === 'WoW friend, cached (2m ago)' && source(3) === 'Guildmate', 'the picker lists online then cached friends, then guildmates');
  qa.w.runSlash('/pp check');
  for (let t = 0; t < 10000 && !qa.lua1('return PuzzlesPeonsDB.selfCheck and PuzzlesPeonsDB.selfCheck.done'); t += 250) qa.advance(250);
  qa.check(qa.lua1(`local report = PuzzlesPeonsDB.selfCheck
    for _, item in ipairs(report.results.api.items) do
      if item.what == "WoW friends list" then return item.readable == 2 end
    end`) === true, '/pp check reports readable WoW friends');
  qa.check(qa.lua1(`for _, item in ipairs(PuzzlesPeonsDB.selfCheck.results.api.items) do
    if item.what == "addon message prefix registered" then return item.lastWhisperResultName == "Success" end
  end`) === true, '/pp check reports the observed whisper result without sending a probe');
  qa.lua1(`${HOME}:RefreshHelpers(); return 1`);
  qa.check(rowCount() === 6 && source(4) === 'Wandering adventurer' && source(6) === 'Wandering adventurer', "#62's adventurers follow the network helpers");
  qa.clickRegion(`${panel}.list.cells[4].borrow`, 'Borrow a wandering adventurer');
  qa.check(qa.lua1('return PP_NS.UI.Data.pickedHelper().source') === 'adventurer', 'an adventurer is available to the next run');
  qa.clickRegion(`${panel}.list.cells[4].borrow`, 'Borrowed: put the adventurer back');
  qa.check(qa.lua1('return PP_NS.UI.Data.pickedHelper() == nil') === true, 'clicking Borrowed again puts it back (no helper)');

  qa.w.unlink(peer.w);
  qa.w.setWowFriends([{ name: 'Brynn Stone', connected: false }]);
  qa.advance(500);
  qa.reload();
  qa.open();
  toHome(qa);
  qa.clickRegion(helperCard, 'Helper after reload');
  qa.check(source(1) === 'Puzzles friend, cached (2m ago)' && source(2) === 'WoW friend, cached (just now)', 'both offline records survive reload and retain their ages and sources');
  qa.clickRegion(`${panel}.list.cells[1].borrow`, 'Borrow an offline helper');
  qa.check(qa.lua1('return PP_NS.UI.Data.pickedHelperRecord().key') === 'water_elemental', 'the cached helper is selected for the next run');
  qa.clickRegion(`${panel}.friends`, 'Friends after reload');
  qa.clickRegion(`${friends}.list.cells[1].remove`, 'Remove Puzzles friend');
  qa.clickRegion(`${friends}.back`, 'Back after removal');
  qa.check(qa.lua1('return PuzzlesPeonsDB.helperFriends == nil and PP_NS.UI.Data.pickedHelperRecord() == nil') === true, 'removing a friend removes their cached pick');
  qa.w.advanceServerTime(7 * 86400);
  qa.lua1(`${HOME}:RefreshHelpers(); return 1`);
  qa.check(qa.lua1('return #PP_NS.HelperNet.List() == 0 and PuzzlesPeonsDB.helperCache == nil') === true, 'seven days expires and prunes the remaining offline record');
  qa.hoverSweep();
  peer.harvest('friend transport');
  qa.check(peer.failed === 0, 'the whisper peer had no Lua errors');
});

// Candles (#42): the currency earned by ordinary play. World events are fired by the emulator's world helpers
// (qa.w.killUnit, turnInQuest, levelUp, discoverArea, killBoss, finishMatch) with the client's payloads; the
// server clock is pinned and moved by hand.
const CANDLE_T0 = 1795017600; // 2026-11-18 16:00 UTC: an hour after the daily reset, a day after the weekly one
const ECO = 'PuzzlesPeonsDB.profile.economy';
const candles = (qa) => qa.lua1(`local e = ${ECO}; return e and e.balance or 0`);
const candleMeter = (qa) => qa.lua1(`local e = ${ECO}; return e and e.meter or 0`);
const candleToast = (qa) => {
  const s = qa.lua1(`local s = PP_NS.Toasts.State(); local c = s.current
    local vis = s.frame ~= nil and s.frame:IsVisible()
    return (vis and "1" or "0") .. "|" .. (c and c.title or "") .. "|" .. (c and c.text or "") .. "|" .. s.queued`);
  const [shown, title, text, queued] = s.split('|');
  return { shown: shown === '1', title, text, queued: Number(queued) };
};
const candleHeader = (qa) => qa.lua1('local c = PuzzlesPeonsFrame.candles; return c:IsVisible() and c.text:GetText() or "hidden"');
// Lets every waiting toast play out (nothing blocks them here).
function drainToasts(qa, maxMs = 40000) {
  for (let t = 0; t < maxMs; t += 200) {
    const s = candleToast(qa);
    if (!s.shown && s.queued === 0 && qa.lua1('local _, n = PP_NS.Economy.unseen(PuzzlesPeonsDB); return #PP_NS.Economy.unseen(PuzzlesPeonsDB)') === 0) return t;
    qa.advance(200);
  }
  return maxMs;
}

scenario('candles', 'Candles (#42) through the real UI and emulated world events: kills pair with their experience line and fill the meter (grey kills, quest experience and a late line pay nothing), quests, levels and areas pay once per character, bosses once a day up to the weekly cap (shared by alts, back after the reset), battlegrounds, nothing twice across /reload, toasts wait out combat and a resolving move and dock beside the window, a won run pays inside its commit, the header balance and its tooltip, the Settings switch', (ctx) => {
  const qa = ctx.make({ seed: 4242 });
  const w = qa.w;
  w.setServerTime(CANDLE_T0);
  qa.chooseStarter('kobold');
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'kobold_geomancer'], 15);
  toHome(qa);

  // --- Before anything is earned: no saved table, a 0 in the header, a tooltip that explains.
  qa.check(qa.lua1(`return ${ECO} == nil`) === true, 'no economy table before the first Candle');
  qa.check(candleHeader(qa) === '0', `the header shows 0 Candles (${candleHeader(qa)})`);
  let tip = qa.tipOf('PuzzlesPeonsFrame.candles');
  qa.check(/^Candles: 0 \|/.test(tip) && /First clears, medals and your first win each day pay Candles\. So does playing WoW/.test(tip) && /Next Candle from kills and quests: 0 \/ 100/.test(tip) && /Nothing earned yet\./.test(tip),
    `the balance tooltip explains Candles and shows an empty meter (${tip})`);
  qa.unhover();
  qa.check(qa.lua1('return PP_NS.Earn.stats.registered') === 9, 'the nine world events are registered');

  // --- Out in the world with the window closed.
  qa.esc();
  qa.check(qa.shown() === false, 'window closed');
  for (let i = 0; i < 49; i++) w.killUnit({ name: 'Kobold Vermin', xp: 45 });
  qa.check(candles(qa) === 0 && candleMeter(qa) === 98, `49 kills with experience fill the meter to 98 (${candles(qa)} / ${candleMeter(qa)})`);
  qa.check(candleToast(qa).shown === false, 'no toast for meter points');
  // A grey kill has no experience line; quest experience has no kill; a line that comes too late pairs with nothing.
  w.killUnit({ xp: 0 }); qa.advance(2000);
  w.gainExperience(320); qa.advance(2000);
  w.killUnit({ xp: 0 }); qa.advance(2000);
  w.chatEvent('CHAT_MSG_COMBAT_XP_GAIN', 'Kobold Vermin dies, you gain 45 experience.'); qa.advance(2000);
  w.killUnit({ xp: 0 }); qa.advance(2000);
  // The same death reported twice counts once.
  const guid = w.killUnit({ xp: 0 });
  w.fireEvent('PARTY_KILL', w.player.guid, guid);
  qa.advance(2000);
  qa.check(candles(qa) === 0 && candleMeter(qa) === 98, `grey kills, quest experience and a late line pay nothing (${candles(qa)} / ${candleMeter(qa)})`);
  const st = qa.lua1('local s = PP_NS.Earn.stats; return s.kills .. "," .. s.xpLines .. "," .. s.paired');
  qa.check(st === '54,50,49', `Earn counted 54 kills, 50 named experience lines and 49 pairs (${st})`);
  // Kills that never get an experience line (every kill at the level cap) do not pile up: old halves are dropped.
  for (let k = 0; k < 30; k++) { w.killUnit({ xp: 0 }); qa.advance(1600); }
  const waiting = qa.lua1('local k, x = PP_NS.Earn._waiting(); return k .. "," .. x');
  qa.check(Number(waiting.split(',')[0]) <= 1, `30 unpaired kills leave at most one waiting (${waiting})`);
  // The 50th pair, with the line arriving first and a rested-bonus suffix: one Candle and a toast.
  w.killUnit({ xpFirst: true, bonus: true });
  qa.check(candles(qa) === 1 && candleMeter(qa) === 0, `the 50th kill pays one Candle (${candles(qa)} / ${candleMeter(qa)})`);
  qa.advance(700);
  let toast = candleToast(qa);
  qa.check(toast.shown && toast.title === '+1 Candle' && toast.text === 'Kills and quests', `a toast says so (${JSON.stringify(toast)})`);
  // With the window closed the toast sits at the top centre, and it takes no mouse input.
  const tr = rectOf(qa, 'PP_NS.Toasts.State().frame');
  const sw = qa.lua1('return UIParent:GetWidth()'), sh = qa.lua1('return UIParent:GetHeight()');
  qa.check(Math.abs((tr.l + tr.r) / 2 - sw / 2) < 1 && tr.t < sh && tr.t > sh - 80, `the toast is at the top centre (${JSON.stringify(tr)})`);
  qa.check(qa.lua1('return PP_NS.Toasts.State().frame:IsMouseEnabled()') === false, 'the toast takes no mouse input');
  drainToasts(qa);
  qa.check(candleToast(qa).shown === false, 'the toast leaves by itself');
  qa.checkIdle('after the first toast', 500);

  // --- Quests, levels and areas: once per character.
  w.turnInQuest(101, 500, 100); w.turnInQuest(101, 500, 100);
  qa.check(candleMeter(qa) === 25, `a quest pays 25 points once (${candleMeter(qa)})`);
  w.levelUp(12); w.fireEvent('PLAYER_LEVEL_UP', 12, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  qa.check(candleMeter(qa) === 65, `a level pays 40 points once (${candleMeter(qa)})`);
  w.discoverArea('Goldshire', 40); w.discoverArea('Goldshire'); w.infoMessage('Your pet is hungry.');
  qa.check(candleMeter(qa) === 75, `a discovered area pays 10 points once, other info lines nothing (${candleMeter(qa)})`);

  // --- /reload: the keys are saved, nothing pays twice.
  qa.reload(cov);
  w.turnInQuest(101, 500, 100); w.fireEvent('PLAYER_LEVEL_UP', 12, 0, 0, 0, 0, 0, 0, 0, 0, 0); w.discoverArea('Goldshire');
  qa.check(candles(qa) === 1 && candleMeter(qa) === 75, `after /reload the same quest, level and area pay nothing (${candles(qa)} / ${candleMeter(qa)})`);
  qa.check(qa.lua1('return PP_NS.Earn.stats.refused') === 3, 'all three were refused as duplicates');
  // An alt has its own quests: the same quest id pays for another character, into the same account balance.
  const main = { ...w.player };
  w.setPlayer({ guid: 'Player-0000-00000002', name: 'Alt', level: 30 });
  w.turnInQuest(101, 500, 100);
  qa.check(candles(qa) === 2 && candleMeter(qa) === 0, `an alt's turn-in of the same quest pays (${candles(qa)} / ${candleMeter(qa)})`);
  w.setPlayer({ ...main, level: 60 });
  drainToasts(qa);

  // --- Dungeon bosses.
  w.setInstance('party');
  w.killBoss(1144, 'Edwin VanCleef', { level: 60 });
  qa.check(candles(qa) === 3, `a boss pays one Candle although ENCOUNTER_END and BOSS_KILL both fire (${candles(qa)})`);
  w.killBoss(1145, 'Cookie', { level: 60, success: false });
  w.killBoss(1146, 'Rhahk\'Zor', { level: 20 });
  qa.check(candles(qa) === 3, `a wipe and a boss far below the player pay nothing (${candles(qa)})`);
  w.killUnit({ name: 'Defias Pillager' });
  qa.check(candleMeter(qa) === 1, `a kill inside the dungeon is worth 1 point (${candleMeter(qa)})`);
  w.killBoss(1144, 'Edwin VanCleef', { level: 60 });
  qa.reload(cov);
  w.killBoss(1144, 'Edwin VanCleef', { level: 60 });
  qa.check(candles(qa) === 3, `the same boss on the same day pays nothing, also after /reload (${candles(qa)})`);
  w.advanceServerTime(86400);
  w.killBoss(1144, 'Edwin VanCleef', { level: 60 });
  qa.check(candles(qa) === 4, `the next day it pays again (${candles(qa)})`);
  drainToasts(qa);
  // The weekly cap: 20 from dungeon bosses. Two are paid; thirty more kills pay eighteen.
  for (let i = 0; i < 30; i++) w.killBoss(2000 + i, 'Boss ' + i, { level: -1 });
  qa.check(candles(qa) === 22, `dungeon bosses stop at 20 a week (${candles(qa)})`);
  qa.check(qa.lua1(`return ${ECO}.week.used.dungeon`) === 20, 'the week counts 20');
  // An alt shares the cap, a raid has its own.
  w.setPlayer({ guid: 'Player-0000-00000002', name: 'Alt', level: 60 });
  w.killBoss(1144, 'Edwin VanCleef', { level: 60 });
  qa.check(candles(qa) === 22, `an alt does not get a second weekly cap (${candles(qa)})`);
  w.setPlayer({ ...main, level: 60 });
  w.setInstance('raid');
  w.killBoss(3000, 'Onyxia', { level: -1, size: 40 });
  qa.check(candles(qa) === 24, `a raid boss pays 2, from its own cap (${candles(qa)})`);
  // The toasts: everything earned in one, then one for the limit; never a second limit toast.
  const seen = [];
  for (let t = 0; t < 40000; t += 200) {
    const s = candleToast(qa);
    if (s.shown && s.title && seen[seen.length - 1] !== s.title + ' / ' + s.text) seen.push(s.title + ' / ' + s.text);
    if (!s.shown && s.queued === 0 && seen.length) break;
    qa.advance(200);
  }
  qa.check(seen.length === 2 && /^\+20 Candles \/ From 19 rewards$/.test(seen[0]) && seen[1] === 'Weekly limit reached / Dungeon bosses pay again after the weekly reset.',
    `one toast for the earnings and one for the weekly limit (${JSON.stringify(seen)})`);
  w.setInstance('party');
  w.killBoss(2100, 'One more', { level: -1 });
  qa.advance(600);
  qa.check(candleToast(qa).shown === false && candles(qa) === 24, 'past the limit: nothing paid, and the limit is not announced again');
  // After the weekly reset the bosses pay again.
  w.advanceServerTime(7 * 86400);
  w.killBoss(2100, 'One more', { level: -1 });
  qa.check(candles(qa) === 25 && qa.lua1(`return ${ECO}.week.used.dungeon`) === 1, `after the weekly reset a boss pays again (${candles(qa)})`);

  // --- A battleground pays once per match; an arena does not.
  w.setInstance('pvp');
  w.finishMatch(1); w.finishMatch(1);
  qa.reload(cov);
  w.finishMatch(1);
  qa.check(candles(qa) === 26, `a finished battleground pays once, also across /reload (${candles(qa)})`);
  w.setInstance('arena');
  w.advanceServerTime(3600);
  w.finishMatch(1);
  qa.check(candles(qa) === 26, `an arena match pays nothing (${candles(qa)})`);
  w.setInstance(null);
  drainToasts(qa);

  // --- Combat: the Candles are paid at once, the toast waits for the fight to end.
  w.setInstance('raid');
  w.setCombat(true);
  w.killBoss(3001, 'Ragnaros', { level: -1, size: 40 });
  qa.check(candles(qa) === 28, `paid during combat (${candles(qa)})`);
  let leaked = false;
  for (let t = 0; t < 6000; t += 200) { qa.advance(200); if (candleToast(qa).shown) leaked = true; }
  qa.check(!leaked && qa.lua1('return PP_NS.Toasts.Blocked()') === 'combat', 'no toast at any time during combat');
  w.setCombat(false);
  qa.advance(700);
  toast = candleToast(qa);
  qa.check(toast.shown && toast.title === '+2 Candles' && toast.text === 'Raid boss: Ragnaros', `the toast comes when combat ends (${JSON.stringify(toast)})`);
  // A fight that starts while a toast is up takes it away and brings it back afterwards.
  w.setCombat(true);
  qa.advance(100);
  qa.check(candleToast(qa).shown === false && candleToast(qa).queued === 1, 'combat hides a toast that is showing');
  qa.advance(3000);
  w.setCombat(false);
  qa.advance(700);
  qa.check(candleToast(qa).shown && candleToast(qa).title === '+2 Candles', 'and it comes back after the fight');
  drainToasts(qa);
  w.setInstance(null);

  // --- In the addon: a toast never interrupts a move that is resolving, and docks beside the open window.
  qa.open();
  qa.check(candleHeader(qa) === '28', `the header shows the balance (${candleHeader(qa)})`);
  // The toast frame exists by now: opening the window must not lift it over its own nav strip.
  qa.clickText('Team'); qa.advance(200);
  qa.check(qa.screen() === 'team', `the nav strip still takes clicks after a toast and a reopen (${qa.screen()})`);
  qa.clickText('Dungeons'); qa.advance(200);
  qa.check(qa.lua1('return PuzzlesPeonsFrame:GetFrameLevel() < PuzzlesPeonsFrame.nav:GetFrameLevel()') === true, 'the window is under its nav strip');
  if (!qa.startDungeon('elwynn')) return;
  qa.settle();
  w.setInstance('raid');
  qa.drag(qa.plan());
  qa.check(qa.battleBusy() === true, 'the move is resolving');
  w.killBoss(3002, 'Nefarian', { level: -1, size: 40 });
  qa.check(candles(qa) === 30, `paid while the move resolves (${candles(qa)})`);
  qa.advance(600);
  qa.check(qa.battleBusy() === true && qa.lua1('return PP_NS.Toasts.Blocked()') === 'battle', 'the toast is held back by the battle screen');
  let early = false;
  for (let t = 0; t < 9000 && qa.battleBusy(); t += 50) { qa.advance(50); if (qa.battleBusy() && candleToast(qa).shown) early = true; }
  qa.check(!early, 'no toast while the battle screen is busy');
  qa.advance(1200);
  toast = candleToast(qa);
  qa.check(toast.shown && toast.text === 'Raid boss: Nefarian', `it shows once the move is over (${JSON.stringify(toast)})`);
  const win = rectOf(qa, 'PuzzlesPeonsFrame'), tb = rectOf(qa, 'PP_NS.Toasts.State().frame');
  qa.check(tb.l >= win.r || tb.r <= win.l, `the toast is beside the window, not over it (${JSON.stringify(tb)} vs ${JSON.stringify(win)})`);
  qa.check(tb.l >= 0 && tb.r <= sw && tb.t <= sh && tb.b >= 0, 'and inside the screen');
  qa.check(candleHeader(qa) === '30', `the header follows (${candleHeader(qa)})`);
  w.setInstance(null);
  // A toast that is up when the next drag starts steps aside, and comes back when that move is over.
  // (A move that clears a floor walks on, and before a boss floor plays the WARNING, #59: up to about 6 s at full animation.)
  if (qa.runExists()) {
    qa.check(candleToast(qa).shown === true, 'the toast is still up');
    qa.drag(qa.plan());
    qa.check(candleToast(qa).shown === false && candleToast(qa).queued === 1, `a drag takes the toast away (${JSON.stringify(candleToast(qa))})`);
    let during = false;
    for (let t = 0; t < 9000 && qa.battleBusy(); t += 50) { qa.advance(50); if (qa.battleBusy() && candleToast(qa).shown) during = true; }
    qa.check(!during, 'and it stays away while the move resolves');
    if (qa.runExists()) {
      qa.advance(1500);
      toast = candleToast(qa);
      qa.check(toast.shown && toast.text === 'Raid boss: Nefarian', `it comes back afterwards (${JSON.stringify(toast)})`);
    }
  }
  drainToasts(qa);

  // --- A won run pays inside its commit: first clear 3, 1 per medal, the day's first win 2.
  const before = candles(qa);
  const r = qa.playRun({ hover: false });
  qa.check(r.result === 'victory', `Elwynn won (${r.result})`);
  const pay = qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local c, m = r.currency, #r.medals
    local s = {} for _, g in ipairs(c.grants) do s[#s + 1] = g.source .. "=" .. g.amount end
    return c.total .. "|" .. m .. "|" .. table.concat(s, ",") .. "|" .. r.adventurerRank.candles`).split('|');
  // The result's Candles include the rank milestone's (Rank.commit's grant is listed with the run's own).
  const runCandles = Number(pay[0]);
  // #83: the steeper Rank curve no longer reaches the Rank 5 milestone on this first clear, so the rank's share is what the
  // result lists (0 here, 1 when a milestone is crossed).
  qa.check(Number(pay[0]) === 3 + Number(pay[1]) + 2 + Number(pay[3]) && candles(qa) === before + runCandles,
    `the win paid first clear 3 + ${pay[1]} medals + daily 2 + rank ${pay[3]} (${pay[2]}; ${before} -> ${candles(qa)})`);
  qa.check(qa.screen() === 'results' && candleHeader(qa) === String(candles(qa)), `the results screen's header shows the new balance (${candleHeader(qa)})`);
  qa.advance(1500);
  toast = candleToast(qa);
  // UI pass (#111): Results lists the run's Candles, so no toast repeats them.
  qa.check(!toast.shown, `no Candle toast on Results: its own lines list the run's Candles (${JSON.stringify(toast)})`);
  const after = candles(qa);
  qa.reload(cov); qa.open();
  qa.check(candles(qa) === after && qa.screen() === 'results', 'a /reload on the results screen pays nothing more');
  qa.leaveResults('Continue');
  // The tooltip lists the recent earnings, newest first.
  tip = qa.tipOf('PuzzlesPeonsFrame.candles');
  qa.check(new RegExp(`^Candles: ${after} \\|`).test(tip) && /This week: .*raid bosses 4 \/ 16/.test(tip) && /Recent \(latest [^)]+\) \| \+2  First win of the day \| /.test(tip)
    && /First clear: Elwynn Forest/.test(tip), `the tooltip lists the meter, the week and the recent earnings (${tip})`);
  qa.unhover();

  // --- Settings: toasts off means no toast and nothing saved up for later.
  drainToasts(qa);
  qa.clickText('Settings'); qa.advance(200);
  qa.check(qa.lua1('return PuzzlesPeonsDB.settings.toasts') === true, 'toasts are on by default');
  qa.hoverRegion('PP_PROBE.screens.settings.toasts');
  qa.check(/Candle toasts/.test(qa.tip()), `the switch has a tooltip (${qa.tip()})`);
  qa.clickRegion('PP_PROBE.screens.settings.toasts', 'Candle toasts');
  qa.check(qa.lua1('return PuzzlesPeonsDB.settings.toasts') === false, 'the switch turns them off');
  w.setInstance('raid');
  w.killBoss(3003, 'Chromaggus', { level: -1, size: 40 });
  qa.advance(1500);
  qa.check(candles(qa) === after + 2 && candleToast(qa).shown === false, 'with toasts off the Candles are paid and nothing shows');
  qa.check(candleHeader(qa) === String(after + 2), 'the header still follows');
  qa.clickRegion('PP_PROBE.screens.settings.toasts', 'Candle toasts');
  qa.advance(1500);
  qa.check(candleToast(qa).shown === false, 'turning them back on does not replay what was missed');
  w.killBoss(3004, 'Flamegor', { level: -1, size: 40 });
  qa.advance(700);
  qa.check(candleToast(qa).shown === true, 'and the next Candles toast again');
  w.setInstance(null);
  drainToasts(qa);

  // --- /pp candles.
  w.runSlash('/pp candles');
  const line = w.getChat().slice(-1)[0].text;
  qa.check(new RegExp(`${after + 4} Candles\\. Next one from kills and quests: \\d+ / 100\\.`).test(line), `/pp candles prints the balance (${line})`);
  qa.check(qa.lua1('return PP_NS.Earn.stats.errors') === 0, 'no handler error all scenario');
  qa.checkIdle('candles end', 1000);
  ctx.info.push(`${after + 4} Candles earned; win paid ${pay[2]}`);
});

// Contract leader teams driven through Team and a real battle drag.
scenario('leaders', 'each new leader has Team skill text and resolves a real move, including a fixed follow-up hit', (ctx) => {
  const qa = ctx.make({ seed: 3031 });
  qa.chooseStarter('peon');
  const keys = ['murloc_warrior','red_whelp','gnoll_shaman','defias_conjurer','footman','shadowfang_ragetooth','prowler','murloc_minor_oracle'];
  const boards = {
    murloc_warrior: ['IIIIII','FLNDLF','NLDINL','LDINLD','NLDINL'],
    red_whelp: ['FFFFFF','ILNDLI','NLDINL','LDINLD','NLDINL'],
    gnoll_shaman: ['INILDI','NNNFLD','INILDI','LDINLD','NLDINL'],
    defias_conjurer: ['FFFLDI','FINNLD','FILNLD','LDINLD','NLDINL'],
  };
  for (const key of keys) {
    const board = (boards[key] || ['FFFINL','IIILND','NNNDIL','LDINLD','NLDINL']).map(r => '"' + r + '"').join(',');
    qa.lua1('PuzzlesPeonsDB.run = nil; PP_NS.UI.Show("home"); return 1');
    setupTeam(qa, [key, 'human_peasant', 'gnome_tinker', 'forsaken_gravedigger'], 12);
    qa.clickText('Team'); qa.advance(100);
    qa.clickRegion('PP_PROBE.screens.team.slots[1]', 'new leader detail');
    qa.check(qa.lua1(`return #PP_NS.Describe.leader(PP_NS.Creatures["${key}"].leader) > 20`), key + ': generated skill text');
    qa.clickText('Dungeons'); qa.startDungeon('westfall'); qa.settle();
    qa.lua1(`local ns=PP_NS; local r=PuzzlesPeonsDB.run
      r.hp = math.floor(r.maxHp * ${key === 'shadowfang_ragetooth' ? 0.25 : 0.75})
      for _, e in ipairs(r.enemies) do e.hp=50000; e.maxHp=60000; e.cd=99 end
      r.board=ns.Board.fromRows({${board}})
      local original=ns.Game.submitMove
      if not PP_PROBE.leaderWrapped then
        PP_PROBE.leaderWrapped=true
        ns.Game.submitMove=function(db,path)
          local ev,why=original(db,path); PP_PROBE.leaderEvents=ev; return ev,why
        end
      end
      ns.Screens.battle._sync(false); return 1`);
    qa.drag([25,26,25]); qa.settle();
    qa.check(qa.lua1('return PuzzlesPeonsDB.run.turn') === 1, key + ': real turn committed');
    if (keys.indexOf(key) < 6) qa.check(qa.lua1(`for _, e in ipairs(PP_PROBE.leaderEvents) do
      if e.type == "attack" and e.leaderFired and e.breakdown.leader == 2.5 then return true end end return false`), key + ': condition fired in actual attack');
    if (key === 'murloc_minor_oracle') qa.check(qa.lua1(`for _, e in ipairs(PP_PROBE.leaderEvents) do
      if e.type == "heal" and e.amount > 0 then return true end end return false`), 'auto-heal committed and presented');
    if (key === 'prowler') qa.check(qa.lua1(`for _, e in ipairs(PP_PROBE.leaderEvents) do
      if e.followUp and e.leaderFired and e.targets[1].amount == 150 then return true end end return false`), 'fixed follow-up fired and presented');
    qa.harvest(key);
  }
});

// What the view shows for locked orbs (#18) against the core: the lock map, every sprite's padlock, and the cells themselves
// (a Poison orb, #19, is just a cell). Returns the list of differences, "" when the board on screen is the committed board.
const VIEW_HAZARDS = `local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run; local b = r.board
  local bad = {}
  for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do
    local want = PP_NS.Board.isLocked(b, i)
    if (S.view.lock[i] or false) ~= want then bad[#bad + 1] = "lock" .. i end
    local orb = S.view.orbs[i]
    if orb and (orb.locked or false) ~= want then bad[#bad + 1] = "padlock" .. i end
    if S.view.cells[i] ~= b.cells[i] then bad[#bad + 1] = "cell" .. i end
  end
  return table.concat(bad, ",")`;
const lockedList = (qa) => qa.lua1(`local b = PuzzlesPeonsDB.run.board local out = {} for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do if PP_NS.Board.isLocked(b, i) then out[#out + 1] = i end end return table.concat(out, ",")`) || '';

scenario('hazards', 'LOCKED ORBS and POISON ORBS through the real UI: an enemy locks four orbs (intent, landing, hint), a real drag is stopped by a lock (path, held orb, refused pickup), a match frees a locked orb, locks fall with their orbs, Unlock and reroll; Poison orbs land, a match costs HP (never lethal), Cleanse turns them to Heal; both survive /reload', (ctx) => {
  const qa = ctx.make({ seed: 1801 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp = 50000, 60000 end PP_NS.Screens.battle._sync(false) return 1');
  const topUp = () => qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; PP_NS.Screens.battle._sync(false); return 1');
  const pres = (k) => qa.coverage().pres[k] || 0;
  const turn = () => qa.lua1('return PuzzlesPeonsDB.run.turn');
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(db, path)
      local ev, why = orig(db, path)
      PP_PROBE.lastCombos, PP_PROBE.poisonAmt, PP_PROBE.why = nil, nil, why
      for _, e in ipairs(ev or {}) do
        if e.type == "comboTotal" then PP_PROBE.lastCombos = e.combos end
        if e.type == "poisonOrbs" then PP_PROBE.poisonAmt = e.amount end
      end
      return ev, why
    end return 1`);
  const lastCombos = () => qa.lua1('return PP_PROBE.lastCombos');
  const quietEnemy = () => qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do
      if not e.dead then e.pattern = { "sniff" }; e.step = 1; e.override = nil; e.cd = 9
        e.intent = PP_NS.Combat.makeIntent(PuzzlesPeonsDB.run, e, PP_NS.RNG.new(1)) end end
    PP_NS.Screens.battle._sync(false) return 1`);
  const setRows = (rows) => qa.lua1(`local r = PuzzlesPeonsDB.run; r.board = PP_NS.Board.fromRows({ "${rows.join('","')}" })
    PP_NS.Screens.battle._sync(false); return 1`);
  const lockCells = (cells) => qa.lua1(`local r = PuzzlesPeonsDB.run; PP_NS.Board.lock(r.board, { ${cells.join(',')} })
    PP_NS.Screens.battle._sync(false); return 1`);
  const QUIET = ['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'LDINLD'];

  // ---- Locked orbs: an enemy casts Chains of Justice (the Heroic Springvale's action).
  topUp();
  const l0 = pres('enemyAction:lock');
  qa.lua1('PP_PROBE.forceIntent(1, "chains_of_justice", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Chains of Justice: locks 4 orbs',
    'the lock intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'locks', `the one-time lock hint shows when the intent does (${qa.lua1('return tostring(PP_NS.Screens.battle._state().hintKey)')})`);
  checkHintClear(qa, 'lock hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:lock') > l0, 'the lock was presented');
  qa.check(lockedList(qa).split(',').length === 4, `four orbs are locked in the core (${lockedList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZARDS) === '', `the padlocks on screen are the committed locks (${qa.lua1(VIEW_HAZARDS)})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.locks') === true, 'the one-time lock hint was shown');
  quietEnemy();

  // ---- A real drag stopped by a lock: pick up cell 1, sweep right across the lock on cell 3.
  topUp();
  setRows(QUIET);
  lockCells([3]);
  let t0 = turn();
  qa.drag([1, 2, 3, 4, 5]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.lastPath') === '1,2', `the drag stopped before the lock: the committed path is 1,2 (${qa.lua1('return PP_PROBE.lastPath')})`);
  qa.check(turn() === t0 + 1, 'the move counted as one turn');
  qa.check(lockedList(qa) === '3', 'the lock stayed on its cell');
  qa.check(qa.lua1(VIEW_HAZARDS) === '', 'the view agrees after the stopped drag');
  // While the button is held the orb stops at the lock's edge (cell 3 starts at x = 2 cells).
  topUp();
  setRows(QUIET);
  lockCells([3]);
  qa.drag([1, 2, 3, 4], { stopAfter: 3 });
  const held = qa.lua1('local S = PP_NS.Screens.battle._state(); return S.view.held and S.view.held.x or -1');
  const cs = qa.lua1('return PP_NS.Screens.battle._state().view.cs');
  qa.check(held > 0 && held <= 2 * cs + 0.5, `the held orb stops at the lock's edge (x ${held}, lock starts at ${2 * cs})`);
  const upAt = qa.cellCenter(qa.boardRect(), 4);
  qa.w.mouseUp(upAt[0], upAt[1]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.lastPath') === '1,2', 'released past the lock: the path still ends at cell 2');
  // A locked orb cannot be picked up.
  topUp();
  setRows(QUIET);
  lockCells([3]);
  t0 = turn();
  const p0 = qa.lua1('return PP_PROBE.lastPath');
  qa.drag([3, 4]);
  qa.settle();
  qa.check(turn() === t0 && qa.lua1('return PP_PROBE.lastPath') === p0, 'pressing a locked orb starts no drag and passes no turn');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().view:IsDragging()') === false, 'no drag is left open');

  // ---- A move that matches a locked orb frees it (F F H F on row 5: the drag lines up F F F, cell 26 is locked).
  topUp();
  quietEnemy();
  setRows(['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'FFHFNL']);
  lockCells([26]);
  qa.drag([28, 27]);
  qa.settle();
  qa.check(lastCombos() >= 1, `the drag matched the line through the locked orb (${lastCombos()})`);
  qa.check(lockedList(qa) === '', 'the matched orb took its lock with it');
  qa.check(qa.lua1(VIEW_HAZARDS) === '', 'and the padlock is gone on screen');

  // ---- A lock falls with its orb (the match on row 3 drops column 1).
  topUp();
  setRows(['FNLDIN', 'LDINLD', 'FFHFNL', 'DINLDI', 'LDINLD']);
  lockCells([1]);
  qa.drag([16, 15]);
  qa.settle();
  const where = lockedList(qa);
  qa.check(where === '7' || where === '', `the lock fell one row with its orb (${where || 'matched by a cascade'})`);
  qa.check(qa.lua1(VIEW_HAZARDS) === '', `after the fall the padlock is where the core has it (${qa.lua1(VIEW_HAZARDS)})`);

  // ---- Poison orbs: an enemy casts Poison Flask, then a real match costs HP.
  topUp();
  const px0 = pres('enemyAction:poisonOrbs');
  qa.lua1('PP_PROBE.forceIntent(1, "poison_flask", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Poison Flask: 3 Poison orbs', 'the poison intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'poisonOrbs', 'the one-time Poison hint shows when the intent does');
  checkHintClear(qa, 'Poison hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:poisonOrbs') > px0, 'the Poison orbs were presented');
  qa.check(qa.lua1('local n = 0 for _, t in pairs(PuzzlesPeonsDB.run.board.cells) do if t == "poison" then n = n + 1 end end return n') === 3, 'three Poison orbs on the board');
  qa.check(qa.lua1(VIEW_HAZARDS) === '', 'the board on screen shows them');
  quietEnemy();
  // The match: P P H P on row 5, the drag lines up P P P.
  topUp();
  setRows(['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'PPHPNL']);
  const hp0 = qa.lua1('return PuzzlesPeonsDB.run.hp');
  const pm0 = pres('poisonOrbs');
  qa.drag([28, 27]);
  qa.settle();
  const per = qa.lua1('local r = PuzzlesPeonsDB.run return math.max(1, math.floor(r.maxHp * PP_NS.Combat.POISON_ORB_PCT))');
  const lost = hp0 - qa.lua1('return PuzzlesPeonsDB.run.hp');
  qa.check(qa.lua1('return PP_PROBE.poisonAmt') === 3 * per && lost === 3 * per, `three Poison orbs cost 3 x ${per} HP (lost ${lost})`);
  qa.check(pres('poisonOrbs') > pm0, 'the poison damage was presented');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hp.value') === hp0 - lost, 'and the HP bar on screen shows it');
  // Never lethal: at 5 HP the same match leaves 1.
  topUp();
  setRows(['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'PPHPNL']);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = 5; PP_NS.Screens.battle._sync(false); return 1');
  qa.drag([28, 27]);
  qa.settle();
  qa.check(qa.runExists() && qa.lua1('return PuzzlesPeonsDB.run.hp') === 1, 'Poison never takes the team below 1 HP');

  // ---- Locks and Poison orbs survive a /reload of a saved run.
  topUp();
  setRows(QUIET);
  lockCells([9, 14]);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.cells[2] = "poison"; r.board.cells[20] = "poison"; PP_NS.Screens.battle._sync(false); return 1');
  qa.check(qa.lua1(VIEW_HAZARDS) === '', 'set-up locks and Poison orbs show on the board');
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(qa.screen() === 'battle', 'back in the battle after /reload');
  qa.check(lockedList(qa) === '9,14', `the saved run kept its locks (${lockedList(qa)})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.cells[2] == "poison" and PuzzlesPeonsDB.run.board.cells[20] == "poison"'), 'and its Poison orbs');
  qa.check(qa.lua1(VIEW_HAZARDS) === '', `after /reload the view shows them (${qa.lua1(VIEW_HAZARDS)})`);

  // ---- The counters: test-only actives on the leader's card, clicked through the UI (added after the reload).
  qa.lua1(`local ns = PP_NS
    ns.Actives.qa_unlock = { key = "qa_unlock", name = "Key", cd = 1, icon = "Interface\\\\Icons\\\\INV_Misc_Key_03", effects = { { kind = "unlock" } } }
    ns.Actives.qa_cleanse = { key = "qa_cleanse", name = "Wash", cd = 1, icon = "Interface\\\\Icons\\\\Spell_Nature_NullifyDisease", effects = { { kind = "cleanse" } } }
    ns.Actives.qa_reroll = { key = "qa_reroll", name = "Shuffle", cd = 1, icon = "Interface\\\\Icons\\\\Spell_Nature_Polymorph", effects = { { kind = "reroll" } } }
    local r = PuzzlesPeonsDB.run
    r.team[1].active, r.team[1].cd = "qa_unlock", 0
    PP_NS.Screens.battle._sync(false) return 1`);
  const u0 = pres('active:unlock');
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'the leader card (unlock)');
  qa.settle();
  qa.check(pres('active:unlock') > u0, 'the unlock was presented');
  qa.check(lockedList(qa) === '' && qa.lua1(VIEW_HAZARDS) === '', 'every padlock is off, in the core and on screen');
  // Cleanse: Poison and Blight become Heal, a lock on a Poison orb stays on the (now Heal) orb.
  qa.lua1(`local r = PuzzlesPeonsDB.run; local c = r.board.cells; c[2], c[11], c[20] = "poison", "blight", "poison"
    PP_NS.Board.lock(r.board, { 20 })
    r.team[1].active, r.team[1].cd = "qa_cleanse", 0; PP_NS.Screens.battle._sync(false) return 1`);
  const c0 = pres('active:cleanse');
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'the leader card (cleanse)');
  qa.settle();
  qa.check(pres('active:cleanse') > c0, 'the cleanse was presented');
  qa.check(qa.lua1('local n = 0 for _, t in pairs(PuzzlesPeonsDB.run.board.cells) do if t == "poison" or t == "blight" then n = n + 1 end end return n') === 0,
    'no Poison or Blight orb is left');
  qa.check(lockedList(qa) === '20' && qa.lua1(VIEW_HAZARDS) === '', 'the lock stayed on its orb through the conversion');
  // Reroll: a new board has no locks.
  qa.lua1('local r = PuzzlesPeonsDB.run; r.team[1].active, r.team[1].cd = "qa_reroll", 0; PP_NS.Screens.battle._sync(false) return 1');
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'the leader card (reroll)');
  qa.settle();
  qa.check(lockedList(qa) === '' && qa.lua1(VIEW_HAZARDS) === '', 'a reroll drops every lock, and the padlock goes on screen');

  // ---- A skipped presentation, and minimal animation, end on the committed state: the lock landing, the Poison
  // orbs landing and a Poison match, each skipped with a board press (Battle._skip) while still playing.
  for (const mode of ['full', 'minimal']) {
    qa.lua1(`PuzzlesPeonsDB.settings.anim = "${mode}"; return 1`);
    topUp();
    setRows(QUIET);
    qa.lua1('PP_PROBE.forceIntent(1, "chains_of_justice", 1); PP_NS.Screens.battle._sync(false); return 1');
    qa.drag(qa.plan({ weak: true }));
    qa.advance(mode === 'full' ? 250 : 40);
    if (mode === 'full') qa.check(qa.battleBusy() === true, `${mode}: the lock landing is still presenting when it is skipped`);
    qa.lua1('PP_NS.Screens.battle._skip(); return 1');
    qa.settle();
    qa.check(lockedList(qa).split(',').length === 4 && qa.lua1(VIEW_HAZARDS) === '', `${mode}: a skipped lock landing ends on the committed padlocks (${qa.lua1(VIEW_HAZARDS)})`);
    quietEnemy();
    topUp();
    setRows(QUIET);
    qa.lua1('PP_PROBE.forceIntent(1, "poison_flask", 1); PP_NS.Screens.battle._sync(false); return 1');
    qa.drag(qa.plan({ weak: true }));
    qa.advance(mode === 'full' ? 250 : 40);
    qa.lua1('PP_NS.Screens.battle._skip(); return 1');
    qa.settle();
    qa.check(qa.lua1(VIEW_HAZARDS) === '' && qa.lua1('local n = 0 for _, t in pairs(PuzzlesPeonsDB.run.board.cells) do if t == "poison" then n = n + 1 end end return n') === 3,
      `${mode}: skipped Poison orbs end on the committed board (${qa.lua1(VIEW_HAZARDS)})`);
    quietEnemy();
    topUp();
    setRows(['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'PPHPNL']);
    const hpBefore = qa.lua1('return PuzzlesPeonsDB.run.hp');
    qa.drag([28, 27]);
    qa.advance(mode === 'full' ? 250 : 40);
    qa.lua1('PP_NS.Screens.battle._skip(); return 1');
    qa.settle();
    const hpNow = qa.lua1('return PuzzlesPeonsDB.run.hp');
    qa.check(hpBefore - hpNow === 3 * per && qa.lua1('return PP_NS.Screens.battle._state().hp.value') === hpNow && qa.lua1(VIEW_HAZARDS) === '',
      `${mode}: a skipped Poison match ends on the committed HP (${hpBefore} -> ${hpNow}) and board`);
  }
  qa.lua1('PuzzlesPeonsDB.settings.anim = "full"; return 1');

  // ---- Three enemies with the longest hazard intents and four-digit numbers (so textfit measures them).
  qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run; local base = run.enemies[1]
    for k = 1, 3 do local c = ns.Util.deepCopy(base); c.dead = false; c.status = {}; c.atk = 2400; run.enemies[k] = c end
    PP_PROBE.forceIntent(1, "chains_of_justice", 2); PP_PROBE.forceIntent(2, "lock_down", 2); PP_PROBE.forceIntent(3, "poison_flask", 2)
    ns.Screens.battle._sync(false) return 1`);
  qa.advance(300);
  qa.checkIdle('after the hazards');
  qa.harvest('hazards');
  ctx.info.push('lock intent, landing, hint, wall (path, held orb, pickup), match frees, fall, unlock, reroll; Poison land, match, floor, cleanse, /reload');
});

// <hazards2>
// What the view shows for the second wave of board hazards (#20 to #25) against the core. Returns the list of
// differences, "" when the board on screen is the committed board. Grows one section per hazard.
const VIEW_HAZ2 = `local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run; local b = r.board
  local bad = {}
  for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do
    local d = b.cells[i] ~= nil and PP_NS.Board.mod(b, i, "unmatchable") or nil
    if S.view.dim[i] ~= d then bad[#bad + 1] = "dim" .. i end
    local orb = S.view.orbs[i]
    if orb and orb.dimN ~= d then bad[#bad + 1] = "dimlabel" .. i end
    local hd = b.cells[i] ~= nil and PP_NS.Board.mod(b, i, "hidden") or nil
    if S.view.hid[i] ~= hd then bad[#bad + 1] = "hid" .. i end
    if orb and (orb.hiddenOn or false) ~= (hd ~= nil) then bad[#bad + 1] = "cover" .. i end
    if orb and hd ~= nil and not tostring(orb.art:GetTexture() or ""):lower():find("hidden") then bad[#bad + 1] = "leak" .. i end
    if S.view.cells[i] ~= b.cells[i] then bad[#bad + 1] = "cell" .. i end
    local tp = b.tape and b.tape[i] or nil
    if S.view.tape[i] ~= tp then bad[#bad + 1] = "tape" .. i end
    local tc = S.view.tapeCells and S.view.tapeCells[i]
    if (tc and tc.tex:IsShown() or false) ~= (tp ~= nil) then bad[#bad + 1] = "tapeoverlay" .. i end
    local cl = b.cloud and b.cloud[i] or nil
    if S.view.cloud[i] ~= cl then bad[#bad + 1] = "cloud" .. i end
    local cc = S.view.cloudCells and S.view.cloudCells[i]
    if (cc and cc:IsShown() or false) ~= (cl ~= nil) then bad[#bad + 1] = "cloudtile" .. i end
    local sp = b.spin and b.spin[i] or nil
    if S.view.spin[i] ~= sp then bad[#bad + 1] = "spin" .. i end
    local sc = S.view.spinCells and S.view.spinCells[i]
    if (sc and sc.tex:IsShown() or false) ~= (sp ~= nil) then bad[#bad + 1] = "spinring" .. i end
  end
  if S.view.startCell ~= r.startCell then bad[#bad + 1] = "start" end
  if (S.view.startRing:IsShown() or false) ~= (r.startCell ~= nil) then bad[#bad + 1] = "startring" end
  return table.concat(bad, ",")`;
const tapeList = (qa) => qa.lua1(`local b = PuzzlesPeonsDB.run.board local out = {} for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do if b.tape and b.tape[i] then out[#out + 1] = i end end return table.concat(out, ",")`) || '';
const spinList = (qa) => qa.lua1(`local b = PuzzlesPeonsDB.run.board local out = {} for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do if b.spin and b.spin[i] then out[#out + 1] = i end end return table.concat(out, ",")`) || '';
const hidList = (qa) => qa.lua1(`local b = PuzzlesPeonsDB.run.board local out = {} for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do if PP_NS.Board.isHidden(b, i) then out[#out + 1] = i end end return table.concat(out, ",")`) || '';
const cloudList = (qa) => qa.lua1(`local b = PuzzlesPeonsDB.run.board local out = {} for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do if b.cloud and b.cloud[i] then out[#out + 1] = i end end return table.concat(out, ",")`) || '';
const dimList = (qa) => qa.lua1(`local b = PuzzlesPeonsDB.run.board local out = {} for i = 1, PP_NS.Board.size(PuzzlesPeonsDB.run.board) do if PP_NS.Board.isDim(b, i) then out[#out + 1] = i end end return table.concat(out, ",")`) || '';

scenario('hazards2', 'BOARD HAZARDS 2 (#20 to #25) through the real UI: dimmed orbs (an enemy dims four, the dimmed orb breaks a real match for exactly N moves, the numbers tick, falls, /reload, reroll, skipped and minimal presentation)', (ctx) => {
  const qa = ctx.make({ seed: 1901 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp = 50000, 60000 end PP_NS.Screens.battle._sync(false) return 1');
  const topUp = () => qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; PP_NS.Screens.battle._sync(false); return 1');
  const pres = (k) => qa.coverage().pres[k] || 0;
  const turn = () => qa.lua1('return PuzzlesPeonsDB.run.turn');
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(db, path)
      local ev, why = orig(db, path)
      PP_PROBE.lastCombos, PP_PROBE.why = nil, why
      for _, e in ipairs(ev or {}) do if e.type == "comboTotal" then PP_PROBE.lastCombos = e.combos end end
      return ev, why
    end return 1`);
  const lastCombos = () => qa.lua1('return PP_PROBE.lastCombos');
  const quietEnemy = () => qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do
      if not e.dead then e.pattern = { "sniff" }; e.step = 1; e.override = nil; e.cd = 9
        e.intent = PP_NS.Combat.makeIntent(PuzzlesPeonsDB.run, e, PP_NS.RNG.new(1)) end end
    PP_NS.Screens.battle._sync(false) return 1`);
  const setRows = (rows) => qa.lua1(`local r = PuzzlesPeonsDB.run; r.board = PP_NS.Board.fromRows({ "${rows.join('","')}" })
    PP_NS.Screens.battle._sync(false); return 1`);
  const setMods = (key, cells, value) => qa.lua1(`local r = PuzzlesPeonsDB.run; for _, i in ipairs({ ${cells.join(',')} }) do PP_NS.Board.setMod(r.board, i, "${key}", ${value}) end
    PP_NS.Screens.battle._sync(false); return 1`);
  const QUIET = ['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'LDINLD'];
  const LINE = ['INLDIN', 'LDINLD', 'NLDINL', 'DINLDI', 'FFHFNL'];   // dragging 28 into 27 lines up F F F on 25-27

  // ---- #24 Dimmed orbs: Numbing Chill (the Heroic Tormented Spirit's action).
  topUp();
  const d0 = pres('enemyAction:dim');
  qa.lua1('PP_PROBE.forceIntent(1, "numbing_chill", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Numbing Chill: dims 4 orbs, 2 turns', 'the dim intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'dim', 'the one-time dim hint shows with the intent');
  checkHintClear(qa, 'dim hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:dim') > d0, 'the dimming was presented');
  qa.check(dimList(qa).split(',').length === 4, `four orbs are dimmed in the core (${dimList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `the dimmed orbs on screen are the committed ones (${qa.lua1(VIEW_HAZ2)})`);
  quietEnemy();

  // A real drag through a dimmed orb: the line it would make does not match, for exactly the N moves it lasts.
  for (let move = 1; move <= 2; move++) {
    topUp();
    setRows(LINE);
    setMods('unmatchable', [26], 3 - move);   // 2 on the first move, 1 on the second
    const t0 = turn();
    qa.drag([28, 27]);
    qa.settle();
    qa.check(turn() === t0 + 1 && lastCombos() === 0, `move ${move}: the dimmed orb broke the line (${lastCombos()} combos)`);
    qa.check(qa.lua1(VIEW_HAZ2) === '', `after move ${move} the view matches the committed dimming (${qa.lua1(VIEW_HAZ2)})`);
  }
  qa.check(pres('statusTick:dim') >= 2, 'the dimming ticked on screen');
  qa.check(dimList(qa) === '', 'and it ran out');
  topUp();
  setRows(LINE);
  qa.drag([28, 27]);
  qa.settle();
  qa.check(lastCombos() >= 1, `no longer dimmed: the same drag matches (${lastCombos()})`);

  // A dimmed orb falls with its sprite and keeps its count (the match on row 3 drops column 1).
  topUp();
  setRows(['FNLDIN', 'LDINLD', 'FFHFNL', 'DINLDI', 'LDINLD']);
  setMods('unmatchable', [1], 3);
  qa.drag([16, 15]);
  qa.settle();
  const at = dimList(qa);
  qa.check(at === '7' || at === '', `the dimmed orb fell one row with its count (${at || 'ran its course'})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `after the fall the dimming is where the core has it (${qa.lua1(VIEW_HAZ2)})`);
  // Dragging a dimmed orb moves it, and the count rides with it.
  topUp();
  setRows(QUIET);
  setMods('unmatchable', [8], 3);
  qa.drag([8, 9]);
  qa.settle();
  qa.check(qa.lua1(VIEW_HAZ2) === '', `a dragged dimmed orb keeps its count (${qa.lua1(VIEW_HAZ2)})`);

  // ---- #22 Tape: Duct Tape (the Heroic Goblin Engineer's action) tapes a column for two moves.
  topUp();
  const tp0 = pres('enemyAction:tape');
  qa.lua1('PP_PROBE.forceIntent(1, "duct_tape", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Duct Tape: tapes a column, 2 turns', 'the tape intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'tape', 'the one-time tape hint shows with the intent');
  checkHintClear(qa, 'tape hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:tape') > tp0, 'the tape was presented');
  qa.check(tapeList(qa).split(',').length === 5, `five cells of one column are taped (${tapeList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `the tape on screen is the committed tape (${qa.lua1(VIEW_HAZ2)})`);
  quietEnemy();

  // A real drag across a taped column stops at it; a taped orb cannot be picked up.
  topUp();
  setRows(QUIET);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "tape", { 3, 9, 15, 21, 27 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  let t0 = turn();
  qa.drag([1, 2, 3, 4, 5]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.lastPath') === '1,2', `the drag stopped before the tape: the committed path is 1,2 (${qa.lua1('return PP_PROBE.lastPath')})`);
  qa.check(turn() === t0 + 1, 'the move counted as one turn');
  qa.check(tapeList(qa) === '3,9,15,21,27', `the tape stays where it was (${tapeList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', 'the view agrees after the stopped drag');
  topUp();
  setRows(QUIET);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "tape", { 3, 9, 15, 21, 27 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  qa.drag([1, 2, 3, 4], { stopAfter: 3 });
  const held = qa.lua1('local S = PP_NS.Screens.battle._state(); return S.view.held and S.view.held.x or -1');
  const csz = qa.lua1('return PP_NS.Screens.battle._state().view.cs');
  qa.check(held > 0 && held <= 2 * csz + 0.5, `the held orb stops at the tape's edge (x ${held}, tape starts at ${2 * csz})`);
  const up = qa.cellCenter(qa.boardRect(), 4);
  qa.w.mouseUp(up[0], up[1]);
  qa.settle();
  topUp();
  setRows(QUIET);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "tape", { 3, 9, 15, 21, 27 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  t0 = turn();
  const pp0 = qa.lua1('return PP_PROBE.lastPath');
  qa.drag([9, 10]);
  qa.settle();
  qa.check(turn() === t0 && qa.lua1('return PP_PROBE.lastPath') === pp0, 'pressing a taped orb starts no drag and passes no turn');
  // Taped orbs still match: F F H F on row 5 with the two Fire orbs taped.
  topUp();
  setRows(LINE);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "tape", { 25, 26 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  qa.drag([28, 27]);
  qa.settle();
  qa.check(lastCombos() >= 1, `a line through taped orbs still matches (${lastCombos()})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', 'and the view agrees');
  // The tape comes off after exactly the turns it was given (2 moves).
  topUp();
  setRows(QUIET);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.tape = nil; PP_NS.Board.setCells(r.board, "tape", { 6, 12, 18, 24, 30 }, 2); PP_NS.Screens.battle._sync(false); return 1');
  const tk0 = pres('statusTick:tape');
  qa.drag([1, 2]);
  qa.settle();
  qa.check(tapeList(qa) === '6,12,18,24,30' && qa.lua1(VIEW_HAZ2) === '', 'after one move the tape is still on, with a lower count');
  qa.drag([7, 8]);
  qa.settle();
  qa.check(tapeList(qa) === '' && qa.lua1(VIEW_HAZ2) === '' && pres('statusTick:tape') > tk0, 'after two moves it is off, in the core and on screen');

  // ---- #21 Clouds: Dust Cloud (the Heroic Dust Devil's action) covers a 3x2 patch for two moves.
  topUp();
  const c0 = pres('enemyAction:clouds');
  qa.lua1('PP_PROBE.forceIntent(1, "dust_cloud", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Dust Cloud: covers a 3x2 patch, 2 turns', 'the cloud intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'clouds', 'the one-time cloud hint shows with the intent');
  const cloudHint = qa.lua1('return PP_NS.Screens.battle._state().hint.text:GetText()') || '';
  qa.check(!/fire|frost|nature|holy|shadow|heal|blight|bomb|poison/i.test(cloudHint), `the cloud hint never names a colour (${cloudHint})`);
  checkHintClear(qa, 'cloud hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:clouds') > c0, 'the cloud was presented');
  qa.check(cloudList(qa).split(',').length === 6, `a 3x2 patch is clouded in the core (${cloudList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `the cloud tiles on screen are the committed patch (${qa.lua1(VIEW_HAZ2)})`);
  quietEnemy();
  // Orbs under the cloud still move and match: a real drag along a clouded row makes the match.
  topUp();
  setRows(LINE);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.cloud = nil; PP_NS.Board.setCells(r.board, "cloud", { 25, 26, 27, 19, 20, 21 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  qa.drag([28, 27]);
  qa.settle();
  qa.check(lastCombos() >= 1, `a line under the cloud still matches (${lastCombos()})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', 'and the cloud is still where the core has it');
  // A cloud hides what a hint would say, and the live combo count: both leave clouded orbs out.
  topUp();
  qa.lua1('local r = PuzzlesPeonsDB; r.profile.tutorial.blight = nil; r.run.board = PP_NS.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLB" }); r.run.board.cloud = nil; PP_NS.Board.setCells(r.run.board, "cloud", { 30 }, 2); PP_NS.Screens.battle._state().hintKey = nil; PP_NS.Screens.battle._state().hint:Hide(); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(100);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') !== 'blight', 'a Blight orb under a cloud does not raise the Blight hint');
  qa.lua1('local r = PuzzlesPeonsDB; r.run.board.cloud = nil; PP_NS.Screens.battle._state().hint:Hide(); PP_NS.Screens.battle._state().hintKey = nil; PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(100);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'blight', 'the same Blight orb in the open does');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board = PP_NS.Board.fromRows({ "FFFINL", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }); PP_NS.Screens.battle._sync(false); return 1');
  const openC = qa.lua1('local S = PP_NS.Screens.battle._state(); local ok, l = pcall(PP_NS.Board.findCombos, { cols = 6, rows = 5, cells = S.view:GetCells(), mods = S.view:GetMods() }); return #l');
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "cloud", { 1, 2 }, 2); PP_NS.Screens.battle._sync(false); return 1');
  const coverC = qa.lua1('local S = PP_NS.Screens.battle._state(); local ok, l = pcall(PP_NS.Board.findCombos, { cols = 6, rows = 5, cells = S.view:GetCells(), mods = S.view:GetMods() }); return #l');
  qa.check(openC === 1 && coverC === 0, `the live count does not see through a cloud (open ${openC}, clouded ${coverC})`);
  // The cloud clears after exactly the moves it was given.
  topUp();
  setRows(QUIET);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.cloud = nil; PP_NS.Board.setCells(r.board, "cloud", { 1, 2, 7, 8 }, 2); PP_NS.Screens.battle._sync(false); return 1');
  const ck0 = pres('statusTick:cloud');
  qa.drag([29, 30]);
  qa.settle();
  qa.check(cloudList(qa) === '1,2,7,8' && qa.lua1(VIEW_HAZ2) === '', 'after one move the cloud is still there');
  qa.drag([23, 24]);
  qa.settle();
  qa.check(cloudList(qa) === '' && qa.lua1(VIEW_HAZ2) === '' && pres('statusTick:cloud') > ck0, 'after two moves it has cleared, in the core and on screen');

  // ---- #20 Hidden orbs: Smokescreen (the Heroic Edwin VanCleef's action) covers five orbs for two moves.
  topUp();
  const h0 = pres('enemyAction:hide');
  qa.lua1('PP_PROBE.forceIntent(1, "smokescreen", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Smokescreen: hides 5 orbs, 2 turns', 'the hide intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'hide', 'the one-time hide hint shows with the intent');
  const hintText = qa.lua1('return PP_NS.Screens.battle._state().hint.text:GetText()') || '';
  qa.check(!/fire|frost|nature|holy|shadow|heal|blight|bomb|poison/i.test(hintText), `the hint never names a colour (${hintText})`);
  checkHintClear(qa, 'hide hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:hide') > h0, 'the cover was presented');
  qa.check(hidList(qa).split(',').length === 5, `five orbs are covered in the core (${hidList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `every covered sprite shows the cover and none shows its colour (${qa.lua1(VIEW_HAZ2)})`);
  quietEnemy();
  // Picking up a covered orb: the held orb, its ghost and its glow stay covered, and no strong/weak arrow appears.
  topUp();
  setRows(QUIET);
  // The control first: picking up the uncovered Frost orb on cell 1 shows a strong or weak arrow against some enemy and lights a card.
  qa.drag([1, 2], { stopAfter: 1 });
  const shown = qa.lua1(`local S = PP_NS.Screens.battle._state(); local n, glow = 0, 0
    for i = 1, 3 do if S.slots[i].arrow:IsShown() then n = n + 1 end end
    for k = 1, 5 do if S.cards[k].glow:GetAlpha() > 0 then glow = glow + 1 end end
    return n .. "," .. glow`);
  const upCtl = qa.cellCenter(qa.boardRect(), 2);
  qa.w.mouseUp(upCtl[0], upCtl[1]);
  qa.settle();
  qa.check(Number(String(shown).split(',')[0]) >= 1, `control: an uncovered Frost orb in the hand shows an arrow (arrows,cards ${shown})`);
  topUp();
  setRows(QUIET);
  setMods('hidden', [1], 2);
  qa.drag([1, 2], { stopAfter: 1 });
  const covShown = qa.lua1(`local S = PP_NS.Screens.battle._state(); local n, glow = 0, 0
    for i = 1, 3 do if S.slots[i].arrow:IsShown() then n = n + 1 end end
    for k = 1, 5 do if S.cards[k].glow:GetAlpha() > 0 then glow = glow + 1 end end
    return n .. "," .. glow`);
  const upCov = qa.cellCenter(qa.boardRect(), 2);
  qa.w.mouseUp(upCov[0], upCov[1]);
  qa.settle();
  qa.check(covShown === '0,0', `the same orb covered shows no arrow and lights no card (${covShown})`);
  topUp();
  setRows(QUIET);
  setMods('hidden', [8], 2);
  qa.drag([8, 9], { stopAfter: 1 });
  const leakCheck = qa.lua1(`local S = PP_NS.Screens.battle._state(); local v = S.view
    local bad = {}
    if not (v.held and v.held.hiddenOn) then bad[#bad + 1] = "held" end
    if not tostring(v.ghost:GetTexture() or ""):lower():find("hidden") then bad[#bad + 1] = "ghost" end
    for i = 1, 3 do if S.slots[i].arrow:IsShown() then bad[#bad + 1] = "arrow" .. i end end
    return table.concat(bad, ",")`);
  qa.check(leakCheck === '', `a held covered orb leaks nothing (${leakCheck})`);
  const upH = qa.cellCenter(qa.boardRect(), 9);
  qa.w.mouseUp(upH[0], upH[1]);
  qa.settle();
  qa.check(qa.lua1(VIEW_HAZ2) === '', 'and it still travels covered');
  // The type-based hints never come from a covered orb: a covered Blight orb does not raise the Blight hint, an open one does.
  topUp();
  qa.lua1('local r = PuzzlesPeonsDB; r.profile.tutorial.blight = nil; r.run.board = PP_NS.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLB" }); PP_NS.Board.setMod(r.run.board, 30, "hidden", 2); PP_NS.Screens.battle._state().hintKey = nil; PP_NS.Screens.battle._state().hint:Hide(); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(100);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') !== 'blight', 'a covered Blight orb does not raise the Blight hint');
  qa.lua1('local r = PuzzlesPeonsDB; PP_NS.Board.setMod(r.run.board, 30, "hidden", nil); PP_NS.Screens.battle._state().hint:Hide(); PP_NS.Screens.battle._state().hintKey = nil; PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(100);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'blight', 'the same Blight orb uncovered does');
  // The live combo count leaves covered orbs out (they can only undercount).
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board = PP_NS.Board.fromRows({ "FFFINL", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }); PP_NS.Screens.battle._sync(false); return 1');
  const open = qa.lua1('local S = PP_NS.Screens.battle._state(); local ok, l = pcall(PP_NS.Board.findCombos, { cols = 6, rows = 5, cells = S.view:GetCells(), mods = S.view:GetMods() }); return #l');
  setMods('hidden', [2], 2);
  const covered = qa.lua1('local S = PP_NS.Screens.battle._state(); local ok, l = pcall(PP_NS.Board.findCombos, { cols = 6, rows = 5, cells = S.view:GetCells(), mods = S.view:GetMods() }); return #l');
  qa.check(open === 1 && covered === 0, `the live count does not see through a cover (open ${open}, covered ${covered})`);
  // An enhanced orb (#8) shows its sparkle in the open and none under a cover or a cloud (the sparkle would tell them it is enhanced).
  topUp();
  setRows(QUIET);
  setMods('plus', [8, 9], 1);
  const sparkOpen = qa.lua1('local S = PP_NS.Screens.battle._state(); return S.view.orbs[8].plusIcon:IsShown() and S.view.orbs[9].plusIcon:IsShown()');
  setMods('hidden', [8], 2);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "cloud", { 9 }, 2); PP_NS.Screens.battle._sync(false); return 1');
  const sparkCovered = qa.lua1('local S = PP_NS.Screens.battle._state(); return S.view.orbs[8].plusIcon:IsShown() or false');
  qa.check(sparkOpen === true, 'control: enhanced orbs in the open show their sparkle');
  qa.check(sparkCovered === false, 'a covered enhanced orb shows no sparkle');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.cloud = nil; PP_NS.Board.setMod(r.board, 8, "hidden", nil); PP_NS.Board.setMod(r.board, 8, "plus", nil); PP_NS.Board.setMod(r.board, 9, "plus", nil); PP_NS.Screens.battle._sync(false); return 1');
  // A covered orb that is matched shows what it was as it pops, and the cover goes with it.
  topUp();
  setRows(LINE);
  setMods('hidden', [26], 3);
  qa.drag([28, 27]);
  qa.settle();
  qa.check(lastCombos() >= 1 && hidList(qa) === '' && qa.lua1(VIEW_HAZ2) === '', `a covered orb in a match pops and loses its cover (${lastCombos()} combos)`);
  // The cover comes off after exactly the moves it was given.
  topUp();
  setRows(QUIET);
  setMods('hidden', [30], 2);
  const hk0 = pres('statusTick:hide');
  qa.drag([1, 2]);
  qa.settle();
  qa.check(hidList(qa) === '30' && qa.lua1(VIEW_HAZ2) === '', 'after one move the cover is still on');
  qa.drag([7, 8]);
  qa.settle();
  qa.check(hidList(qa) === '' && qa.lua1(VIEW_HAZ2) === '' && pres('statusTick:hide') > hk0, 'after two moves it is off, in the core and on screen');

  // ---- #23 Spinners: Whirlpool (the Heroic Twilight Aquamancer's action) puts four spinning cells on the board for three moves.
  topUp();
  const sp0 = pres('enemyAction:spinners');
  qa.lua1('PP_PROBE.forceIntent(1, "whirlpool", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Whirlpool: spins 4 cells, 3 turns', 'the spinner intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'spinners', 'the one-time spinner hint shows with the intent');
  checkHintClear(qa, 'spinner hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:spinners') > sp0, 'the spinners were presented');
  qa.check(spinList(qa).split(',').length === 4, `four spinners are on the board (${spinList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `the rings on screen are the committed spinners (${qa.lua1(VIEW_HAZ2)})`);
  quietEnemy();
  // A real drag across spinners: while the button is held the orbs on the spinners already show the types the core will give
  // the path so far (one step per swap), and the committed move matches what was on screen.
  topUp();
  setRows(LINE);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.spin = nil; PP_NS.Board.setCells(r.board, "spin", { 27, 21, 22 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  qa.drag([28, 27, 21, 22], { stopAfter: 2 });   // two swaps so far: 28 -> 27 -> 21
  const live = qa.lua1(`local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run
    local b = PP_NS.Board.copy(r.board); PP_NS.Board.applyPath(b, { 28, 27, 21 })
    local bad = {}
    for i = 1, 30 do
      if S.view.cells[i] ~= b.cells[i] then bad[#bad + 1] = i .. ":" .. tostring(S.view.cells[i]) .. "/" .. tostring(b.cells[i]) end
      local orb = S.view.orbs[i]
      if orb and orb.type ~= b.cells[i] then bad[#bad + 1] = "sprite" .. i end
    end
    return table.concat(bad, ",")`);
  qa.check(live === '', `mid-drag the view's types are the core's for the path so far (${live})`);
  const up2 = qa.cellCenter(qa.boardRect(), 21);
  qa.w.mouseUp(up2[0], up2[1]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.lastPath') === '28,27,21', `the committed path is the dragged one (${qa.lua1('return PP_PROBE.lastPath')})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `after the move the screen matches the core (${qa.lua1(VIEW_HAZ2)})`);
  // The same drag on the same saved board always gives the same result: replay it in the core from a copy.
  topUp();
  setRows(LINE);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "spin", { 27, 21 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  const predicted = qa.lua1(`local r = PuzzlesPeonsDB.run; local b = PP_NS.Board.copy(r.board); PP_NS.Board.applyPath(b, { 28, 27, 21, 20 }); return PP_NS.Board.serialize(b)`);
  qa.lua1(`PP_PROBE.afterPath = nil; local G = PP_NS.Game; local o2 = G.submitMove
    G.submitMove = function(db, path, now) local ev, why = o2(db, path, now)
      for _, e in ipairs(ev or {}) do if e.type == "board" then PP_PROBE.afterPath = e.before end end
      return ev, why end return 1`);
  qa.drag([28, 27, 21, 20]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.afterPath') === predicted, 'the board the move resolved from is exactly the core\'s Board.applyPath result');
  // Spinners last their turns: three moves.
  topUp();
  setRows(QUIET);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "spin", { 30, 29 }, 2); PP_NS.Screens.battle._sync(false); return 1');
  const sk0 = pres('statusTick:spin');
  qa.drag([1, 2]);
  qa.settle();
  qa.check(spinList(qa) === '29,30' && qa.lua1(VIEW_HAZ2) === '', 'after one move the spinners are still on, counting down');
  qa.drag([7, 8]);
  qa.settle();
  qa.check(spinList(qa) === '' && qa.lua1(VIEW_HAZ2) === '' && pres('statusTick:spin') > sk0, 'after two moves they are gone, in the core and on screen');

  // ---- #25 Fixed start: Charge (the Heroic Stonetusk Boar's action) marks the cell the next move must start from.
  topUp();
  const fs0 = pres('enemyAction:forceStart');
  qa.lua1('PP_PROBE.forceIntent(1, "charge_mark", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.advance(50);
  qa.check(qa.lua1('return PP_NS.Describe.intent(PuzzlesPeonsDB.run.enemies[1].intent)') === 'Charge: your next move starts on a marked orb', 'the forced-start intent says what it does');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().hintKey') === 'forceStart', 'the one-time forced-start hint shows with the intent');
  checkHintClear(qa, 'forced start hint');
  setRows(QUIET);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:forceStart') > fs0, 'the charge was presented');
  const mark = qa.lua1('return PuzzlesPeonsDB.run.startCell');
  qa.check(typeof mark === 'number', `a start cell is set in the core (${mark})`);
  qa.check(qa.lua1(VIEW_HAZ2) === '', `the ring on screen is on the committed cell (${qa.lua1(VIEW_HAZ2)})`);
  quietEnemy();
  // Pressing any other orb is refused: no drag, no turn, a short note (a float text appears on the board).
  const other = mark === 1 ? 2 : 1;
  const nbOf = (c, avoid) => [c + 1, c - 1, c + 6, c - 6].find((x) => x >= 1 && x <= 30 && x !== avoid && Math.abs(((x - 1) % 6) - ((c - 1) % 6)) <= 1);
  let t1 = turn();
  const lp = qa.lua1('return PP_PROBE.lastPath');
  qa.drag([other, nbOf(other, mark)]);
  qa.settle();
  qa.check(turn() === t1 && qa.lua1('return PP_PROBE.lastPath') === lp, 'a press on another orb starts no drag and passes no turn');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().view:IsDragging()') === false, 'no drag is left open');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.startCell') === mark && qa.lua1(VIEW_HAZ2) === '', 'the mark is still there and the ring still shows');
  // The marked orb moves: the move counts and the mark goes (core and screen).
  topUp();
  qa.drag([mark, nbOf(mark, 0)]);
  qa.settle();
  qa.check(turn() === t1 + 1 && qa.lua1('return PuzzlesPeonsDB.run.startCell') == null && qa.lua1(VIEW_HAZ2) === '', 'a move from the marked cell counts and uses the mark up');

  // ---- /reload keeps the dimming and the tape.
  topUp();
  setRows(QUIET);
  setMods('unmatchable', [9, 14], 3);
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "tape", { 6, 12, 18, 24, 30 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  qa.check(qa.lua1(VIEW_HAZ2) === '', 'set-up dimmed orbs and tape show on the board');
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(qa.screen() === 'battle', 'back in the battle after /reload');
  qa.check(dimList(qa) === '9,14' && tapeList(qa) === '6,12,18,24,30' && qa.lua1(VIEW_HAZ2) === '', `the saved run kept its dimming and tape and the view shows them (${dimList(qa)} / ${tapeList(qa)})`);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.startCell = 8; PP_NS.Screens.battle._sync(false); return 1');
  qa.check(qa.lua1(VIEW_HAZ2) === '', 'a set-up forced start shows its ring');
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.startCell') === 8 && qa.lua1(VIEW_HAZ2) === '', 'the saved run kept its forced start and the view shows it');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.startCell = nil; PP_NS.Screens.battle._sync(false); return 1');
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "spin", { 3, 4 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(spinList(qa) === '3,4' && qa.lua1(VIEW_HAZ2) === '', 'the saved run kept its spinners and the view shows them');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.spin = nil; PP_NS.Screens.battle._sync(false); return 1');
  qa.lua1('local r = PuzzlesPeonsDB.run; PP_NS.Board.setCells(r.board, "cloud", { 4, 5, 10, 11 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  setMods('hidden', [10, 11], 3);
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(hidList(qa) === '10,11' && cloudList(qa) === '4,5,10,11' && qa.lua1(VIEW_HAZ2) === '', 'the saved run kept its covers and clouds and the view still hides them');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.cloud = nil; PP_NS.Screens.battle._sync(false); return 1');
  qa.lua1('local r = PuzzlesPeonsDB.run; for _, i in ipairs({ 10, 11 }) do PP_NS.Board.setMod(r.board, i, "hidden", nil) end PP_NS.Screens.battle._sync(false); return 1');

  // ---- A reroll (a test-only active, added after the reload) drops the dimming on screen too.
  qa.lua1(`local ns = PP_NS
    ns.Actives.qa_reroll2 = { key = "qa_reroll2", name = "Shuffle", cd = 1, icon = "Interface\\\\Icons\\\\Spell_Nature_Polymorph", effects = { { kind = "reroll" } } }
    local r = PuzzlesPeonsDB.run
    r.team[1].active, r.team[1].cd = "qa_reroll2", 0
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]', 'the leader card (reroll)');
  qa.settle();
  qa.check(dimList(qa) === '' && qa.lua1(VIEW_HAZ2) === '', 'a reroll drops every dimming, and the numbers go on screen');
  qa.check(tapeList(qa) === '6,12,18,24,30' && qa.lua1(VIEW_HAZ2) === '', 'but the tape, a cell effect, stays');

  // ---- A skipped presentation, and minimal animation, end on the committed state.
  for (const mode of ['full', 'minimal']) {
    qa.lua1(`PuzzlesPeonsDB.settings.anim = "${mode}"; return 1`);
    topUp();
    setRows(QUIET);
    qa.lua1('PP_PROBE.forceIntent(1, "numbing_chill", 1); PP_NS.Screens.battle._sync(false); return 1');
    qa.drag(qa.plan({ weak: true }));
    qa.advance(mode === 'full' ? 250 : 40);
    if (mode === 'full') qa.check(qa.battleBusy() === true, `${mode}: the dimming is still presenting when it is skipped`);
    qa.lua1('PP_NS.Screens.battle._skip(); return 1');
    qa.settle();
    qa.check(dimList(qa).split(',').length === 4 && qa.lua1(VIEW_HAZ2) === '', `${mode}: a skipped dimming ends on the committed orbs (${qa.lua1(VIEW_HAZ2)})`);
    quietEnemy();
  }
  qa.lua1('PuzzlesPeonsDB.settings.anim = "full"; return 1');

  // ---- Every second-wave hazard (cast and tick) skipped mid-presentation, at full and minimal animation, ends on the committed state.
  for (const mode of ['full', 'minimal']) {
    qa.lua1(`PuzzlesPeonsDB.settings.anim = "${mode}"; return 1`);
    for (const key of ['duct_tape', 'whirlpool', 'smokescreen', 'dust_cloud', 'charge_mark', 'numbing_chill']) {
      topUp();
      setRows(QUIET);
      qa.lua1('PuzzlesPeonsDB.run.startCell = nil; PP_NS.Screens.battle._sync(false); return 1');
      qa.lua1(`PP_PROBE.forceIntent(1, "${key}", 1); PP_NS.Screens.battle._sync(false); return 1`);
      qa.drag(qa.plan({ weak: true }));
      qa.advance(mode === 'full' ? 250 : 40);
      qa.lua1('PP_NS.Screens.battle._skip(); return 1');
      qa.settle();
      qa.check(qa.lua1(VIEW_HAZ2) === '', `${mode}: a skipped ${key} cast ends on the committed board (${qa.lua1(VIEW_HAZ2)})`);
      quietEnemy();
      topUp();
      qa.drag(qa.plan({ weak: true }));   // the next move ticks the effect (and a forced start must be obeyed)
      qa.advance(mode === 'full' ? 250 : 40);
      qa.lua1('PP_NS.Screens.battle._skip(); return 1');
      qa.settle();
      qa.check(qa.lua1(VIEW_HAZ2) === '', `${mode}: a skipped ${key} tick ends on the committed board (${qa.lua1(VIEW_HAZ2)})`);
    }
  }
  qa.lua1('PuzzlesPeonsDB.settings.anim = "full"; return 1');

  // ---- Long intents on three enemies (so textfit measures them).
  qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run; local base = run.enemies[1]
    for k = 1, 3 do local c = ns.Util.deepCopy(base); c.dead = false; c.status = {}; c.atk = 2400; run.enemies[k] = c end
    PP_PROBE.forceIntent(1, "numbing_chill", 2); PP_PROBE.forceIntent(2, "duct_tape", 2); PP_PROBE.forceIntent(3, "whirlpool", 2)
    ns.Screens.battle._sync(false) return 1`);
  qa.advance(300);
  qa.harvest('hazards2 intents');
  qa.lua1(`PP_PROBE.forceIntent(1, "smokescreen", 2); PP_PROBE.forceIntent(2, "charge_mark", 2); PP_PROBE.forceIntent(3, "dust_cloud", 2)
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.advance(300);
  qa.checkIdle('after the second hazards');
  qa.harvest('hazards2');
  ctx.info.push('dim: intent, landing, hint, exact N-move break, ticks, falls, drag, /reload, reroll, skip, minimal');
});
// </hazards2>
// ---------------------------------------------------------------------------------------------------------------
// Revision 9 (#38): The Proving Grounds, the score-ranked dungeon, on the real core and the real UI. Locked until a
// Shadowfang clear (the card names it), opened by the repair that runs on every load, a full run to a scored victory,
// the rank line on the results (the score counts up, then the rank lands), the rank's gold and the personal best in
// the profile, and the card afterwards with the best rank.
scenario('ranked', 'Revision 9 (#38), The Proving Grounds: the locked card names Shadowfang Keep -> the Shadowfang clear opens it (the repair that loads a save) -> a full run to a scored victory -> the rank line counts the score up and lands the rank; the rank gold and the personal best go to the profile -> the card shows the best rank', (ctx) => {
  const qa = ctx.make({ seed: 1901 });
  qa.chooseStarter('murloc');
  if (!qa.check(qa.lua1('return PP_NS.Dungeons.proving_grounds ~= nil') === true, 'the core has The Proving Grounds')) return;
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'water_elemental', 'murloc_forager', 'gelihast'], 20,
    `PP_PROBE.setLevels(99); p.dungeons.proving_grounds = nil; p.dungeons.shadowfang.clears = 0
     for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint" }) do p.tutorial[k] = true end`);
  const cell = () => `${HOME}.list.cells[${homeCell(qa, 'proving_grounds')}]`;
  // --- Locked: the card names the dungeon that opens it.
  toHome(qa);
  const locked = plain(qa.lua1(`return ${cell()}.state:GetText()`));
  qa.check(locked === 'Locked: clear Shadowfang Keep first', `the locked card names its unlock (${locked})`);
  qa.check(qa.lua1(`return ${cell()}.start:IsOn()`) === false, 'its button is off');
  // --- A Shadowfang clear opens it: the repair that runs on every load (an old save takes the same path).
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.dungeons.shadowfang.clears = 1; PP_NS.Profile.repair(p); return 1');
  toHome(qa);
  qa.check(qa.lua1('return PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, "proving_grounds")') === true,
    'a Shadowfang clear opens the Proving Grounds');
  const tip = qa.tipOf(cell());
  qa.check(tip.includes('Your grade comes from your score'), 'the open card says what the grade is made of');
  qa.unhover();
  // --- The run.
  if (!qa.startDungeon('proving_grounds')) return;
  const r = qa.playRun({ stats: ctx.stats, maxMoves: 220 });
  ctx.info.push(`Proving Grounds ${r.result} in ${r.moves} moves`);
  qa.check(r.result === 'victory', `the run was won (got ${r.result})`);
  const rk = qa.lua1('local r = PuzzlesPeonsDB.lastResult.ranked; if not r then return "none" end return r.rank .. "|" .. r.score .. "|" .. r.gold .. "|" .. tostring(r.firstRank)');
  if (!qa.check(rk !== 'none', 'the scored victory carries a rank')) { qa.leaveResults('Continue'); return; }
  const [rank, score, gold, first] = rk.split('|');
  ctx.info.push(`rank ${rank}, ${score} points`);
  qa.check(['S', 'A', 'B', 'C'].includes(rank), `a rank was earned (${rank})`);
  qa.check(first === 'true', 'the first win pays that rank');
  checkResults(qa, 'a ranked win');
  const scoreText = qa.lua1(`return PP_NS.Util.fmtThousands(${score})`);
  const title = plain(qa.lua1(`return ${RES}.rankedBox.title:GetText()`));
  qa.check(title.startsWith(`Grade ${rank}, ${scoreText} points`), `the grade line names the grade and the score (${title})`);
  qa.check(title.includes('New best'), 'and says it is a new best');
  qa.check(qa.lua1(`return ${RES}.rankedBox.letter:GetText()`) === rank, 'the badge shows the rank letter');
  qa.check(plain(qa.lua1(`return ${RES}.rankedBox.parts:GetText()`)).startsWith('Speed '), 'the four score parts are listed under it');
  checkResultsFit(qa, 'a ranked win');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.ranked.proving_grounds.best`) === Number(score), 'the personal best is the score');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.ranked.proving_grounds.claimed.${rank}`) === true, `rank ${rank} is claimed in the profile`);
  const goldOf = qa.lua1(`for _, k in ipairs(PP_NS.Dungeons.proving_grounds.ranked.ranks) do if k.id == "${rank}" then return k.gold end end return -1`);
  qa.check(Number(gold) === goldOf, `the rank paid its gold (${gold}, the content's ${goldOf})`);
  qa.leaveResults('Continue');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.feats["stages:proving_grounds"]') === true, 'the clear earns the Proving Grounds Feat');
  drainToasts(qa);
  qa.checkIdle('home after the Proving Grounds');
  // --- The card now shows the best rank and score.
  toHome(qa);
  const state = plain(qa.lua1(`return ${cell()}.state:GetText()`));
  // Below S the card also names the next grade's line (#52): "Best grade B: 1,812 points    A from 1,820".
  // #103: a line too long for the card drops the spacing, then "points" (Home/Dungeons.lua).
  qa.check(state === `Best grade ${rank}: ${scoreText} points` || new RegExp(`^Best grade ${rank}: ${scoreText}( points)? +[A-S] from `).test(state),
    `the card shows the best grade and score (${state})`);
  qa.check(qa.lua1(`local fs = ${cell()}.state; return (fs:GetStringWidth() or 0) <= (fs:GetWidth() or 0)`) === true, 'and the line fits the card');
});

// ---------------------------------------------------------------------------------------------------------------
scenario('evolutions', 'material evolution and both branch choices through Team', (ctx) => {
  const qa = ctx.make(); qa.chooseStarter('murloc');
  for (const target of ['timber_wolf_ascended', 'winter_wolf']) {
    const uid = qa.lua1(`local p = PuzzlesPeonsDB.profile; local uid = PP_PROBE.give("timber_wolf", 12)
      p.items.nature_essence = 1; p.gold = 5000; return uid`);
    qa.lua1(`PP_NS.UI.Show("team", ${uid}); return 1`);
    qa.clickRegion('PP_PROBE.screens.team.detail.evolve', 'Evolve');
    qa.check(qa.exact('Choose a form').length > 0, 'branch picker opens');
    qa.check(qa.exact('Elder Wolf').length > 0 && qa.exact('Winter Wolf').length > 0, 'both results shown');
    qa.clickText('Choose', target === 'winter_wolf' ? 1 : 0);
    qa.clickTopText('Evolve');
    qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${uid}].key`) === target, 'chosen branch committed');
    qa.check(qa.lua1('return PuzzlesPeonsDB.profile.items.nature_essence') === 0, 'material spent once');
  }
  const uid = qa.lua1(`local p = PuzzlesPeonsDB.profile; local uid = PP_PROBE.give("hogger", 12)
    p.items.nature_essence = 0; p.gold = 5000; return uid`);
  qa.lua1(`PP_NS.UI.Show("team", ${uid}); return 1`);
  qa.clickRegion('PP_PROBE.screens.team.detail.evolve', 'missing material');
  qa.check(qa.containing('Missing: Wildheart Seed.').length > 0, 'missing material named');
  qa.lua1('PP_NS.Game.grantMaterial(PuzzlesPeonsDB, "nature_essence", 1); PP_NS.UI.Refresh(); return 1');
  qa.clickRegion('PP_PROBE.screens.team.detail.evolve', 'single evolution');
  qa.clickTopText('Evolve');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${uid}].key`) === 'hogger_ascended', 'single form committed');
  qa.check(qa.lua1('return PP_PROBE.screens.team.detail.stars[4]:IsShown()') === true, 'fourth rarity star visible');
});

// #50: native art mappings and visible branch skill comparisons, with the actual client check.
function evolutionArtScenario(ctx, uiScale) {
  const qa = ctx.make({ uiScale }); qa.chooseStarter('murloc');
  const team = 'PP_PROBE.screens.team';
  for (const base of ['timber_wolf', 'kobold_miner', 'water_elemental']) {
    const uid = qa.lua1(`local p=PuzzlesPeonsDB.profile; local u=PP_PROBE.give("${base}",12,1)
      p.gold=5000; p.items[PP_NS.Creatures["${base}"].evolveItem]=1; return u`);
    qa.lua1(`PP_NS.UI.Show("team",${uid}); return 1`);
    qa.clickRegion(`${team}.detail.evolve`, 'Evolve');
    for (let i=1; i<=2; i++) {
      qa.check(qa.lua1(`local p=${team}.branchPicker; local row=p.rows[${i}]
        local key=PP_NS.Progression.evolutionChoices("${base}")[${i}]
        local a,l=PP_NS.Describe.evolutionSkills(key,1)
        return row.active:IsVisible() and row.active:GetText()==a and row.leader:IsVisible() and row.leader:GetText()==l
          and row.icon:GetTexture()==PP_NS.Creatures[key].icon`) === true, `${base} choice ${i}: icon, active effects, cooldown and leader effects visible`);
      qa.hoverRegion(`${team}.branchPicker.rows[${i}].button`);
    }
    qa.unhover(); qa.clickRegion(`${team}.branchPicker.rows[2].button`, 'second branch');
    qa.clickTopText('Evolve');
    qa.check(qa.lua1(`local c=PP_NS.Creatures[PuzzlesPeonsDB.profile.collection[${uid}].key]
      return ${team}.detail.portrait.icon:GetTexture()==c.icon or not ${team}.detail.portrait.icon:IsShown()`) === true, 'Team uses evolved art');
    qa.check(qa.lua1(`return PP_NS.Models.Entry(PuzzlesPeonsDB.profile.collection[${uid}].key).display`) > 0, 'model resolves by form key');
  }
  const keys = qa.lua1('local k={} for key in pairs(PP_NS.EvolutionArt) do k[#k+1]=key end table.sort(k); return table.concat(k,",")').split(',');
  for (const key of keys) qa.lua1(`PP_PROBE.give("${key}",12); return 1`);
  qa.mustClickText('Book'); qa.advance(100);
  for (const key of keys) {
    qa.lua1(`${BOOK}:Select("${key}"); ${BOOK}:ShowSelected(); return 1`);
    qa.check(qa.lua1(`return ${BOOK}.detailData.key`) === key, `${key} Book detail shown`);
    qa.hoverRegion(`${BOOK}.detail.placesHit`);
  }
  qa.unhover();
  setupTeam(qa, ['timber_wolf_ascended','winter_wolf','kobold_miner_ascended','ember_miner','rime_elemental'],12);
  qa.startDungeon('elwynn');
  qa.playRun({ stats:ctx.stats });
  qa.check(qa.screen()==='results', 'evolved team reaches Results through play');
  qa.check(qa.lua1('return PP_PROBE.screens.results.members[1].card.icon:GetTexture()==PP_NS.Creatures.timber_wolf_ascended.icon') === true, 'Results team row uses evolved icon');
  qa.w.runSlash('/pp check');
  for (let t=0;t<90000 && !qa.lua1('return PuzzlesPeonsDB.selfCheck and PuzzlesPeonsDB.selfCheck.done');t+=250) qa.advance(250);
  qa.check(qa.lua1(`local r=PuzzlesPeonsDB.selfCheck; local n=0
    for _,item in ipairs(r.results.models.items) do if item.evolution then
      if not item.mapping or not item.ok then return -1 end n=n+1 end end return n`)===39, '/pp check tests all 39 resolved evolution models and mappings'); // wave 10: and the Candle Captain; #95: the Shire Marshal; #104: the Tunnel Breaker
  qa.check(qa.lua1(`local n=0 for _,item in ipairs(PuzzlesPeonsDB.selfCheck.results.textures.items) do
    n=n+#(item.evolutions or {}) end return n`)===39, '/pp check identifies every evolution icon even after texture deduplication');
}
scenario('evolutionart', 'verified art on Team, Book and Results; branch skills visible; self-check covers all forms', (ctx) => evolutionArtScenario(ctx, 1));
scenario('evolutionart-small', 'evolution art and branch skills at minimum UI scale', (ctx) => evolutionArtScenario(ctx, 0.64));

// Recruit draws (#43) and the continue after a defeat (#44): what Candles buy.
const RECRUIT = 'PP_PROBE.screens.recruit';
const giveCandles = (qa, n, key = 'qa') => qa.lua1(`PP_NS.Economy.grant(PuzzlesPeonsDB, "gift", "${key}", ${n}, 1795017600); PP_NS.UI.RefreshCurrency(); return 1`);
// #106 set-up: own a copy of every creature of a rarity in the profile's pool, so a draw of that rarity is a duplicate
// (the machine prefers creatures the player does not own).
const ownRarity = (qa, r) => qa.lua1(`local p = PuzzlesPeonsDB.profile
  for _, key in ipairs(PP_NS.Draws.pool(p).byRarity[${r}] or {}) do
    if not PP_NS.Profile.lineEntry(p, key) then PP_NS.Profile.addCreature(p, key, "qa") end
  end PP_NS.UI.Refresh(); return 1`);
const drawsState = (qa) => qa.lua1('local d = PuzzlesPeonsDB.profile.draws; if not d then return "none" end return d.count .. "/" .. d.pity');
const owned = (qa) => qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.profile.collection) do n = n + 1 end return n');
// The creature the saved generator will give next (the core's own roll on a copy of the state, #106: on the profile's odds).
const nextDraw = (qa) => qa.lua1(`local D = PP_NS.Draws; local d = PuzzlesPeonsDB.profile.draws; local pool = D.pool(PuzzlesPeonsDB.profile)
  local forced = d.pity >= D.PITY - 1 and D.TOP or nil
  local key = D._roll(pool, PP_NS.RNG.new(d.rng), forced)
  return PP_NS.Creatures[key].name`);
// The show's last frame as text: "[head | ]name | NEW!" or "[head | ]name | the duplicate's lines".
const revealText = (qa) => qa.lua1(`local r = ${RECRUIT}.reveal; if not r:IsVisible() then return "hidden" end
  local head = r.head:GetText() or ""
  local tail = r.banner:IsShown() and "NEW!" or (r.result:GetText() or ""):gsub("\\n", " / ")
  return (head ~= "" and (head .. " | ") or "") .. r.name:GetText() .. " | " .. tail`);
const revealButtons = (qa) => qa.lua1(`local r = ${RECRUIT}.reveal; return r.again:IsVisible() and r.done:IsVisible()`) === true;
const SHOW_MS = 6000;   // longer than the longest show (a teased 3-star, about 5 s)
// Back to the machine.
const backToMachine = (qa) => { qa.clickRegion(`${RECRUIT}.reveal.again`, 'Back to the machine'); qa.advance(100); };
const openPool = (qa) => { if (!qa.lua1(`return ${RECRUIT}.pool:IsShown()`)) { qa.clickRegion(`${RECRUIT}.poolButton`, 'Pool and rates'); qa.advance(50); } };
const closePool = (qa) => { if (qa.lua1(`return ${RECRUIT}.pool:IsShown()`)) { qa.clickRegion(`${RECRUIT}.pool.close`, 'Close'); qa.advance(50); } };

scenario('recruit', 'recruit draws (#43, #55) through the real UI: the Recruit nav button and the title-bar balance open the machine, the pool and every rate are listed before a Candle is spent and match the core, a draw is committed before its show (and after a /reload mid-show its last frame waits, paid once), a click skips the show, the saved generator decides the creature, the pity line and its certain 3-star, a duplicate raises the skill then pays a material, and Turn refuses without the Candles', (ctx) => {
  const qa = ctx.make({ seed: 4343 });
  const w = qa.w;
  qa.chooseStarter('kobold');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; PuzzlesPeonsDB.profile.tutorial.hint_crank = true; return 1');
  toHome(qa);

  // --- The nav strip has five buttons now: all on screen, none overlapping, every label whole.
  const nav = ['home', 'team', 'recruit', 'book', 'settings'].map((k) => rectOf(qa, `PuzzlesPeonsFrame.nav.buttons.${k}`));
  qa.check(nav.every((r) => !!r), 'five nav buttons are visible');
  let apart = true;
  for (let i = 1; i < nav.length; i++) if (!(nav[i].l >= nav[i - 1].r)) apart = false;
  qa.check(apart, `the nav buttons do not overlap (${nav.map((r) => r && r.l.toFixed(0) + '-' + r.r.toFixed(0)).join(' ')})`);

  // --- Without Candles: the screen opens, lists the pool, and the button says why it will not draw.
  qa.mustClickText('Recruit');
  qa.advance(200);
  qa.check(qa.screen() === 'recruit', `the Recruit nav button opens the screen (${qa.screen()})`);
  qa.check(qa.lua1(`return ${RECRUIT}.draw.label:GetText()`) === 'Turn: 5 Candles', 'the button shows the price');
  qa.check(qa.lua1(`return ${RECRUIT}.draw.ppDisabled`) === true, 'with no Candles the button is off');
  qa.check(/You need 5 Candles and have 0\./.test(qa.tipOf(`${RECRUIT}.draw`)), `its tooltip says why (${qa.tip()})`);
  qa.unhover();
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.advance(200);
  qa.check(drawsState(qa) === 'none' && qa.lua1(`return ${RECRUIT}.reveal:IsShown()`) === false, 'a click without Candles draws nothing');
  // The pool on screen is the core's pool, row for row, with the same rates.
  const corePool = qa.lua1(`local out = {} for _, e in ipairs(PP_NS.Draws.pool(PuzzlesPeonsDB.profile).list) do
    out[#out + 1] = PP_NS.Creatures[e.key].name .. "=" .. PP_NS.Describe.drawRate(e.rate) end return table.concat(out, ";")`);
  const shown = qa.lua1(`local out = {} for _, it in ipairs(${RECRUIT}.list.items) do out[#out + 1] = it.name .. "=" .. it.rate end return table.concat(out, ";")`);
  qa.check(shown === corePool && shown.split(';').length >= 20, `the list is the core's pool with its rates (${shown.split(';').length} rows)`);
  qa.check(!/Harvest Watcher|Kobold Gemcutter|Tidewall|Master Tinker|Wailing Banshee|Tidecaller|Geomancer|Mine Skeleton|Kobold Vermin/.test(shown),
    'no contract-only, starter-only, evolved, retired or 1-star creature is in it');
  // Under the machine: the rates by rarity; in the pool panel the count and the pity rule.
  const rates = qa.lua1(`local out = {} for i, fs in ipairs(${RECRUIT}.rates.parts) do if fs:IsVisible() then out[#out + 1] = fs:GetText() end end return table.concat(out, ", ")`);
  qa.check(rates === '3-star 10%, 2-star 90%', `the rates are under the machine (${rates})`);
  openPool(qa);
  const line = qa.lua1(`return ${RECRUIT}.poolLine:GetText()`);
  qa.check(/^\d+ creatures: 3-star 10%, 2-star 90%$/.test(line), `the pool panel has the rates by rarity (${line})`);
  qa.check(qa.lua1(`return ${RECRUIT}.pityText:GetText()`) === 'A 3-star is certain within 15 draws.', 'and the pity rule');
  // Every row can be reached with the wheel, and a row's tooltip gives its rate and what the player owns.
  qa.wheel(`${RECRUIT}.list`, -1, 60); // #88: seven more zone recruits in the pool; #91: five more
  const lastName = shown.split(';').pop().split('=')[0];
  qa.check(qa.exact(lastName).length === 1, `the wheel reaches the last creature (${lastName})`);
  qa.wheel(`${RECRUIT}.list`, 1, 60); // #91: back to the top of the longer list
  const tip = qa.tipOf(`${RECRUIT}.list.cells[1]`);
  // #85, #86: the rate follows the pool's size (the Scarlet, Downs and Uldaman recruits joined it): the first row's own.
  const firstRate = corePool.split(';')[0].split('=')[1];
  qa.check(tip.endsWith(`3-star. ${firstRate} of draws. | Not in your collection yet.`), `a row's tooltip has its rate and state, and no pointer to a Book page that is still "???" (${tip})`);
  // Shown to two decimals, the rows add up to 100% within rounding.
  const rateSum = shown.split(';').reduce((sum, row) => sum + Number(row.split('=')[1].replace('%', '')), 0);
  qa.check(Math.abs(rateSum - 100) < 0.2, `the rates on screen add up to 100% (${rateSum.toFixed(2)})`);
  qa.unhover();
  closePool(qa);

  // --- A draw: committed at the click, then shown.
  giveCandles(qa, 26);
  toHome(qa);
  // The balance in the title bar opens the screen too.
  qa.check(/Click to spend them on a draw or in the shop\./.test(qa.tipOf('PuzzlesPeonsFrame.candles')), `the balance's tooltip says it can be clicked (${qa.tip().slice(-80)})`);
  qa.clickRegion('PuzzlesPeonsFrame.candles', 'the Candle balance');
  qa.advance(200);
  qa.check(qa.screen() === 'recruit', `a click on the balance opens Recruit (${qa.screen()})`);
  qa.check(qa.lua1(`return ${RECRUIT}.draw.ppDisabled`) !== true, 'with Candles the button is on');
  drainToasts(qa);   // the toast for the Candles this scenario was given
  const before = owned(qa);
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  // No time has passed: the Candles are spent and the creature is in the collection before the show moves.
  qa.check(candles(qa) === 21 && drawsState(qa).startsWith('1/') && owned(qa) === before + 1, `the draw is committed at the click (${candles(qa)} Candles, ${drawsState(qa)}, ${owned(qa)} creatures)`);
  qa.check(candleHeader(qa) === '21', `the header shows the new balance (${candleHeader(qa)})`);
  qa.check(qa.lua1(`return ${RECRUIT}.reveal:IsVisible()`) === true && !revealButtons(qa), 'the show is up and its buttons are not there yet');
  qa.advance(SHOW_MS);
  const first = revealText(qa);
  const firstName = first.replace(/^A certain 3-star! \| /, '').split(' | ')[0];
  qa.check(/ \| NEW!$/.test(first) && revealButtons(qa), `the show names the new creature and ends on its buttons (${first})`);
  qa.check(qa.lua1(`local n = 0 for _, e in pairs(PuzzlesPeonsDB.profile.collection) do if PP_NS.Creatures[e.key].name == "${firstName.replace(/"/g, '\\"')}" then n = n + 1 end end return n`) === 1,
    'that creature is in the collection');
  qa.checkIdle('after a show', 500);
  qa.check(qa.lua1('return PP_NS.Toasts.State().shown') === false && qa.lua1('return #PP_NS.Economy.unseen(PuzzlesPeonsDB)') === 0, 'spending Candles never toasts');
  qa.check(qa.lua1(`return ${RECRUIT}.reveal.again.label:GetText()`) === 'Back to the machine', 'the show ends on "Back to the machine" (no automatic repeat)');

  // --- Again: the saved generator decides, and a click anywhere skips the show.
  let want = nextDraw(qa);
  backToMachine(qa);
  qa.check(qa.lua1(`return ${RECRUIT}.reveal:IsShown()`) === false && qa.lua1(`return ${RECRUIT}.draw:IsVisible()`) === true, 'back at the machine with its Turn button');
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.check(candles(qa) === 16 && !revealButtons(qa), 'another draw, and the buttons are away again');
  qa.w.click(...qa.centerOf(`${RECRUIT}.reveal`));
  qa.advance(16);
  qa.check(revealButtons(qa) && revealText(qa).includes(want + ' | '), `a click skips to the end, on the creature the saved generator held (${want}; ${revealText(qa)})`);
  qa.check(candles(qa) === 16, 'the skip click did not draw again');
  backToMachine(qa);
  qa.check(qa.lua1(`return ${RECRUIT}.reveal:IsShown()`) === false, '"Back to the machine" closes the show');

  // --- /reload in the middle of a show: the creature is owned, nothing is spent twice, the last frame waits.
  want = nextDraw(qa);
  const n3 = owned(qa);
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.advance(100);
  qa.reload(cov); qa.open();
  qa.check(candles(qa) === 11 && drawsState(qa).startsWith('3/'), `after /reload mid-show the draw stands, paid once (${candles(qa)} Candles, ${drawsState(qa)})`);
  qa.check(qa.lua1(`for _, e in pairs(PuzzlesPeonsDB.profile.collection) do if PP_NS.Creatures[e.key].name == "${want.replace(/"/g, '\\"')}" then return true end end return false`) === true
    && owned(qa) >= n3, `the creature drawn is in the collection (${want})`);
  qa.check(qa.screen() === 'recruit' && revealButtons(qa) && revealText(qa).includes(want + ' | '), `the window reopens on the show's last frame (${qa.screen()}; ${revealText(qa)})`);
  backToMachine(qa);
  qa.check(candles(qa) === 11 && drawsState(qa).startsWith('3/'), 'dismissing it spends nothing');

  // --- The pity: 14 draws without a 3-star (state set-up), then the certain one.
  qa.lua1('PuzzlesPeonsDB.profile.draws.pity = 14; PP_NS.UI.Refresh(); return 1');
  qa.check(qa.lua1(`return ${RECRUIT}.pityText:GetText()`) === 'Your next draw is a certain 3-star.', 'at 14 the screen says the next draw is certain');
  want = nextDraw(qa);
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.advance(SHOW_MS);
  let rv = revealText(qa);
  qa.check(rv.startsWith('A certain 3-star! | ' + want) && qa.lua1(`for k, c in pairs(PP_NS.Creatures) do if c.name == "${want.replace(/"/g, '\\"')}" then return c.rarity end end`) === 3,
    `the 15th draw is a 3-star and says so (${rv})`);
  backToMachine(qa);
  qa.check(qa.lua1(`return ${RECRUIT}.pityText:GetText()`) === 'A 3-star is certain within 15 draws.' && drawsState(qa) === '4/0', `and the count starts over (${drawsState(qa)})`);
  qa.check(candles(qa) === 6, `6 Candles left (${candles(qa)})`);

  // --- #74: a duplicate raises the owned creature's skill and adds a spare copy.
  ownRarity(qa, 2); // #106: a duplicate comes once the rarity is all owned
  const dupSeed = qa.lua1(`local D = PP_NS.Draws; local p = PuzzlesPeonsDB.profile; local pool = D.pool(p)
    for n = 1, 5000 do
      local seed = (n * 2654435761) % 2147483646 + 1 -- #106: spread seeds (small ones all roll a 3-star)
      local key = D._roll(pool, PP_NS.RNG.new(seed), nil)
      local e = PP_NS.Profile.findByKey(p, key)
      if e and (e.skill or 0) < PP_NS.Progression.skillCap(key) then p.draws.rng = seed; return PP_NS.Creatures[key].name end
    end return nil`);
  if (qa.check(!!dupSeed, 'a seed that gives an owned creature exists')) {
    const n = owned(qa);
    qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
    qa.advance(SHOW_MS);
    rv = revealText(qa);
    qa.check(new RegExp('^' + dupSeed.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + ' \\| You own it already\\. / Skill Lv 1').test(rv) && owned(qa) === n + 1,
      `a duplicate raises the skill and adds a spare copy (${rv})`);
    backToMachine(qa);
    // Only 1 Candle is left: Turn refuses.
    qa.check(candles(qa) === 1 && qa.lua1(`return ${RECRUIT}.draw.ppDisabled`) === true, 'with 1 Candle left Turn is off');
    openPool(qa);
    const row = qa.lua1(`for _, it in ipairs(${RECRUIT}.list.items) do if it.name == "${dupSeed.replace(/"/g, '\\"')}" then return tostring(it.owned) .. "|" .. it.tip end end`);
    qa.check(/^Owned\|You own it\. Another copy raises its skill level \(1 of \d now\)\.|^Owned\|You own it at full skill/.test(row), `its row says it is owned and what a copy does (${row})`);
    const ownedTip = qa.lua1(`for i, c in ipairs(${RECRUIT}.list.cells) do if c:IsVisible() and c.item and c.item.name == "${dupSeed.replace(/"/g, '\\"')}" then return i end end return 0`);
    if (ownedTip > 0) qa.check(/The Book has its skills and where it drops\.$/.test(qa.tipOf(`${RECRUIT}.list.cells[${ownedTip}]`)), `an owned creature's tooltip points at the Book (${qa.tip().slice(-60)})`);
    qa.unhover();
    closePool(qa);
  }
  qa.check(qa.lua1(`return ${RECRUIT}.draw.ppDisabled`) === true && /You need 5 Candles and have 1\./.test(qa.tipOf(`${RECRUIT}.draw`)), 'the Turn button is off again and says why');
  qa.unhover();

  // --- A duplicate at full skill pays a material (state set-up: that creature's skill at its cap).
  if (dupSeed) {
    giveCandles(qa, 4, 'qa2');
    const gold = qa.lua1(`local p = PuzzlesPeonsDB.profile
      for _, e in pairs(p.collection) do if PP_NS.Creatures[e.key].name == "${dupSeed.replace(/"/g, '\\"')}" then e.skill = PP_NS.Progression.skillCap(e.key) end end
      return p.gold`);
    qa.lua1(`local D = PP_NS.Draws; local p = PuzzlesPeonsDB.profile; local pool = D.pool(p)
      for n = 1, 5000 do
        local seed = (n * 2654435761) % 2147483646 + 1
        if PP_NS.Creatures[D._roll(pool, PP_NS.RNG.new(seed), nil)].name == "${dupSeed.replace(/"/g, '\\"')}" then p.draws.rng = seed; break end
      end
      PP_NS.UI.Refresh(); return 1`);
    qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
    qa.advance(SHOW_MS);
    rv = revealText(qa);
    const gold2 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
    qa.check(/You own it already\. \/ Max skill: \+1 /.test(rv) && gold2 === gold, `at full skill a duplicate pays a material (${rv}; gold ${gold} -> ${gold2})`);
    // Done leaves the machine for the dungeons, and the show is dismissed for good.
    qa.clickRegion(`${RECRUIT}.reveal.done`, 'Done');
    qa.advance(200);
    qa.check(qa.screen() === 'home' && qa.lua1('return PuzzlesPeonsDB.profile.draws.reveal') == null, `Done goes back to the dungeons (${qa.screen()})`);
  }

  // --- From a battle the balance is no way into Recruit.
  qa.startDungeon('elwynn');
  qa.settle();
  qa.clickRegion('PuzzlesPeonsFrame.candles', 'the Candle balance');
  qa.advance(200);
  qa.check(qa.screen() === 'battle', `a click on the balance during a battle stays in the battle (${qa.screen()})`);
  qa.check(!/Click to spend/.test(qa.tipOf('PuzzlesPeonsFrame.candles')), 'and its tooltip does not offer it');
  qa.unhover();
  ctx.info.push(`draws ${drawsState(qa)}, ${candles(qa)} Candles left`);
});

// Gizzik's Prize-o-Matic (#55): the crank, the dial, the quips, the show's paths and its interruptions.
const MACH = `${RECRUIT}.machine`;
const SHOW = `${RECRUIT}.reveal`;
// The knob's point at crank angle t (0 up .. 1 down), in screen coordinates.
const knobXY = (qa, t) => qa.lua1(`local m = ${MACH}; local k = m:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local x, y = m.hub:GetCenter(); local r = 88 * PP_NS.RecruitUI.MACHINE_SCALE
  local a = math.pi * ${t}
  return string.format("%f,%f", (x + r * math.sin(a)) * k, (y + r * math.cos(a)) * k)`).split(',').map(Number);
// A real drag of the knob from the top to angle t, and (unless hold) the release there.
function crankDrag(qa, t, hold = false) {
  const [x0, y0] = knobXY(qa, 0);
  qa.w.mouseMove(x0, y0); qa.w.mouseDown(x0, y0); qa.advance(16);
  for (let k = 1; k <= 10; k++) {
    const [x, y] = knobXY(qa, (t * k) / 10);
    qa.w.mouseMove(x, y); qa.advance(16);
  }
  if (!hold) { const [x, y] = knobXY(qa, t); qa.w.mouseUp(x, y); qa.advance(16); }
}
const crankT = (qa) => qa.lua1(`return ${MACH}.crankT`);
const quipText = (qa) => qa.lua1(`return ${MACH}.quip:GetText()`);
const quipIn = (qa, moment) => qa.lua1(`for _, l in ipairs(PP_NS.PrizeQuips.${moment}) do if l == ${MACH}.quip:GetText() then return true end end return false`) === true;
const finalFrame = (qa) => qa.lua1(`local s = ${SHOW}; if not s:IsVisible() then return "hidden" end
  local stars = 0 for i = 1, 4 do if s.stars[i]:IsVisible() then stars = stars + 1 end end
  return s.name:GetText() .. "|" .. stars .. "|" .. tostring(s.banner:IsShown()) .. "|" .. tostring(s.again:IsVisible() and s.done:IsVisible()) .. "|" .. string.format("%.2f", s.stage:GetAlpha()) .. "|" .. tostring(s.capsule:IsShown())`);
// The creature the saved generator gives next, forced to one that passes \`test\` (Lua: key, e = owned entry).
const seedNext = (qa, test) => qa.lua1(`local D = PP_NS.Draws; local p = PuzzlesPeonsDB.profile; local pool = D.pool(p)
  p.draws = p.draws or { pity = 0, count = 0 }
  local forced = p.draws.pity >= D.PITY - 1 and D.TOP or nil
  for n = 1, 5000 do
    local seed = (n * 2654435761) % 2147483646 + 1
    local key = D._roll(pool, PP_NS.RNG.new(seed), forced)
    local e = PP_NS.Profile.findByKey(p, key)
    if ${test} then p.draws.rng = seed; return PP_NS.Creatures[key].name end
  end return nil`);

scenario('drawunowned', "#106 through the real UI: Pool and rates shows the odds the draw uses: a new player's rows are the core's pool at plain rates, an owned creature reads 0% while its rarity has an unowned one and the rest of that rarity share its rate, the rows add up to 100%, a rarity all owned is shared evenly again, and the note fits its two lines", (ctx) => {
  const qa = ctx.make({ seed: 6106 });
  qa.chooseStarter('kobold');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; PuzzlesPeonsDB.profile.tutorial.hint_crank = true; return 1');
  toHome(qa);
  qa.mustClickText('Recruit');
  qa.advance(200);
  openPool(qa);
  const rows = () => qa.lua1(`local out = {} for _, it in ipairs(${RECRUIT}.list.items) do out[#out + 1] = it.name .. "=" .. it.rate end return table.concat(out, ";")`);
  const core = () => qa.lua1(`local out = {} for _, e in ipairs(PP_NS.Draws.pool(PuzzlesPeonsDB.profile).list) do
    out[#out + 1] = PP_NS.Creatures[e.key].name .. "=" .. PP_NS.Describe.drawRate(e.rate) end return table.concat(out, ";")`);
  const rateOf = (shown, name) => (shown.split(';').find((r) => r.startsWith(name + '=')) || '=').split('=')[1];
  const sumOf = (shown) => shown.split(';').reduce((a, r) => a + Number(r.split('=')[1].replace('%', '')), 0);
  let shown = rows();
  qa.check(shown === core() && rateOf(shown, 'Hogger') === '0.67%', `a new player's rows are the core's pool at plain rates (Hogger ${rateOf(shown, 'Hogger')})`);
  qa.check(qa.lua1(`local n = ${RECRUIT}.pool.note; return (n:GetStringHeight() or 0) <= (n:GetHeight() or 0) + 0.5`) === true, 'the note fits its two lines');
  // Hogger owned: 0%, and the other 3-stars share the 10%.
  qa.lua1('PP_NS.Profile.addCreature(PuzzlesPeonsDB.profile, "hogger", "qa"); PP_NS.UI.Refresh(); return 1');
  openPool(qa); // a refresh closes the panel
  shown = rows();
  qa.check(shown === core() && rateOf(shown, 'Hogger') === '0%' && rateOf(shown, 'Edwin VanCleef') === '0.71%',
    `an owned 3-star reads 0% and the rest share its rate (Hogger ${rateOf(shown, 'Hogger')}, VanCleef ${rateOf(shown, 'Edwin VanCleef')})`);
  qa.check(Math.abs(sumOf(shown) - 100) < 0.2, `the rows add up to 100% (${sumOf(shown).toFixed(2)})`);
  const tip = qa.lua1(`for _, it in ipairs(${RECRUIT}.list.items) do if it.key == "hogger" then return tostring(it.owned) end end return ""`);
  qa.check(tip === 'Owned', `its row says it is owned (${tip})`);
  // Every 3-star owned: the draw picks among all of them again, evenly.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    for _, k in ipairs(PP_NS.Draws.pool(p).byRarity[3]) do if not PP_NS.Profile.lineEntry(p, k) then PP_NS.Profile.addCreature(p, k, "qa") end end
    PP_NS.UI.Refresh(); return 1`);
  openPool(qa);
  shown = rows();
  qa.check(shown === core() && rateOf(shown, 'Hogger') === '0.67%' && rateOf(shown, 'Edwin VanCleef') === '0.67%',
    `with every 3-star owned they share 10% evenly again (${rateOf(shown, 'Hogger')})`);
  closePool(qa);
});

scenario('prize', "Gizzik's Prize-o-Matic (#55) through the real UI: the first visit's hint and glowing crank, every quip fits its strip, a drag let go early springs back, a drag to the bottom and a click on the crank both pull (committed first), a click skips to the last frame, a close, Esc, combat or /reload mid-show leaves the last frame waiting with no second spend, the minimal setting shows the card at once, a duplicate's line, the luck dial's tick and its guaranteed gold, the tease and a silver capsule that never shakes, refusals without Candles, and the new sounds resolve", (ctx) => {
  const qa = ctx.make({ seed: 5555 });
  qa.chooseStarter('kobold');
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  giveCandles(qa, 60);
  toHome(qa);
  drainToasts(qa);
  qa.mustClickText('Recruit');
  qa.advance(300);
  qa.check(qa.screen() === 'recruit', 'Recruit is open');

  // --- The first visit: the hint and the crank's glow; "Got it" hides both for good.
  qa.check(qa.lua1(`return ${RECRUIT}.hint:IsVisible()`) === true && qa.exact('Pull the crank down to draw. A click on it works too.').length === 1, 'the first visit shows the crank hint');
  qa.check(qa.lua1(`return ${MACH}.knobGlow:IsVisible()`) === true, "and the crank's knob glows");
  qa.check(quipIn(qa, 'first'), `before any pull Gizzik greets a first-timer (${quipText(qa)})`);
  qa.clickRegion(`${RECRUIT}.hint.dismiss`, 'Got it');
  qa.advance(100);
  qa.check(qa.lua1(`return ${RECRUIT}.hint:IsVisible()`) === false && qa.lua1(`return ${MACH}.knobGlow:IsVisible()`) === false
    && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.hint_crank') === true, '"Got it" hides the hint and the glow, and remembers it');

  // --- Every quip fits the strip under the sign (each one shown long enough for the text-fit sweep to see it).
  const quips = qa.lua1(`local n, bad = 0, {} for moment, list in pairs(PP_NS.PrizeQuips) do for _, l in ipairs(list) do
      n = n + 1; ${MACH}:SetQuip(l)
      if ${MACH}.quip:GetStringWidth() > ${MACH}.quip:GetWidth() + 0.5 or l:find("[^%w%s%p]") then bad[#bad + 1] = l end
    end end return n .. "|" .. table.concat(bad, ";")`);
  qa.check(Number(quips.split('|')[0]) >= 15 && quips.split('|')[1] === '', `all ${quips.split('|')[0]} quips are ASCII and fit the strip (${quips.split('|')[1] || 'none cut'})`);
  qa.lua1(`PP_PRIZE_QUIPS = {} for _, list in pairs(PP_NS.PrizeQuips) do for _, l in ipairs(list) do PP_PRIZE_QUIPS[#PP_PRIZE_QUIPS + 1] = l end end return 1`);
  for (let i = 1; i <= Number(quips.split('|')[0]); i++) { qa.lua1(`${MACH}:SetQuip(PP_PRIZE_QUIPS[${i}]); return 1`); qa.advance(120); }
  qa.lua1('PP_NS.UI.Refresh(); return 1');

  // --- The luck dial: its tick is the draws since the last 3-star; its tooltip says the guarantee in words.
  qa.check(qa.lua1(`return ${MACH}.tick`) === 0, 'the dial starts at tick 0');
  const dialTip = qa.tipOf(`${MACH}.dialHit`);
  qa.check(/Luck dial/.test(dialTip) && /On the last tick the next capsule is gold: a certain 3-star\./.test(dialTip), `the dial's tooltip explains the guarantee (${dialTip})`);
  qa.unhover();
  const crankTip = qa.tipOf(`${MACH}.crankHit`);
  qa.check(/^The crank \| Pull it down to draw\. A click pulls it for you\.$/.test(crankTip), `the crank's tooltip says how to pull it (${crankTip})`);
  qa.unhover();

  // --- A drag let go short of the bottom springs back and draws nothing.
  crankDrag(qa, 0.5, true);
  qa.check(Math.abs(crankT(qa) - 0.5) < 0.08, `the crank follows the drag (${crankT(qa)})`);
  const [hx, hy] = knobXY(qa, 0.5);
  qa.w.mouseUp(hx, hy); qa.advance(16);
  qa.advance(500);
  qa.check(crankT(qa) === 0 && drawsState(qa) === 'none' && candles(qa) === 60, `let go early, it springs back and nothing is drawn (${crankT(qa)}, ${drawsState(qa)})`);

  // --- A drag to the bottom pulls: the draw is committed at the release, before any of the show.
  seedNext(qa, 'PP_NS.Creatures[key].rarity == 2 and not e');
  crankDrag(qa, 1);
  qa.check(drawsState(qa) === '1/1' && candles(qa) === 55 && qa.lua1('return PuzzlesPeonsDB.profile.draws.reveal ~= nil') === true,
    `released at the bottom, the draw is committed and its result kept (${drawsState(qa)}, ${candles(qa)} Candles)`);
  qa.check(qa.lua1(`return ${SHOW}:IsVisible()`) === true && quipIn(qa, 'pull'), `the show starts and Gizzik calls it (${quipText(qa)})`);
  // A 2-star's capsule is silver and never shakes.
  qa.advance(1550);
  const silver = [];
  for (let i = 0; i < 4; i++) { silver.push(qa.lua1(`local c = ${SHOW}.capsule; return c:IsShown() and (c:GetTexture() or ""):match("capsule_%a+$") .. "@" .. string.format("%.3f", c:GetRotation()) or "none"`)); qa.advance(90); }
  qa.check(silver.filter((s) => s !== 'none').length >= 2 && silver.every((s) => s === 'none' || /^capsule_silver@0\.140$/.test(s)), `a 2-star's capsule is silver and holds still (${silver.join(' ')})`);
  qa.advance(SHOW_MS);
  let ff = finalFrame(qa);
  qa.check(/\|2\|true\|true\|1\.00\|false$/.test(ff), `the show ends on the name, 2 stars, NEW! and the buttons (${ff})`);
  const watched = ff;
  backToMachine(qa);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.draws.reveal') == null && qa.lua1(`return ${MACH}.tick`) === 1, 'back at the machine: the show is dismissed and the dial moved one tick');

  // --- A click on the crank pulls it, and a click on the show skips to the same last frame watching gives.
  qa.lua1(`local d = PuzzlesPeonsDB.profile.draws; d.rng = ${qa.lua1('return PuzzlesPeonsDB.profile.draws.rng')}; return 1`);
  seedNext(qa, 'PP_NS.Creatures[key].rarity == 2 and not e');
  const [kx, ky] = knobXY(qa, 0);
  qa.w.mouseMove(kx, ky); qa.w.mouseDown(kx, ky); qa.advance(16); qa.w.mouseUp(kx, ky); qa.advance(16);
  qa.check(drawsState(qa) === '2/2' && qa.lua1(`return ${SHOW}:IsVisible()`) === true, `a click on the crank pulls it (${drawsState(qa)})`);
  qa.advance(300);
  qa.check(crankT(qa) > 0.5, `the machine turns the crank itself (${crankT(qa)})`);
  qa.w.click(...qa.centerOf(SHOW)); qa.advance(16);
  ff = finalFrame(qa);
  qa.check(/\|2\|true\|true\|1\.00\|false$/.test(ff) && crankT(qa) === 0, `a click skips to the last frame (${ff}; watched: ${watched})`);
  qa.check(drawsState(qa) === '2/2', 'the skip click drew nothing');
  backToMachine(qa);

  // --- Interruptions: close, Esc, combat and /reload mid-show. The last frame waits, nothing is spent twice.
  // (The dial is held at 0 so no certain 3-star cuts in.)
  const resetDial = () => qa.lua1('PuzzlesPeonsDB.profile.draws.pity = 0; PP_NS.UI.Refresh(); return 1');
  const interrupt = (what, cut, reopen) => {
    resetDial();
    const name = seedNext(qa, 'PP_NS.Creatures[key].rarity == 2');
    const c0 = candles(qa), d0 = Number(drawsState(qa).split('/')[0]);
    qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
    qa.advance(900);
    cut();
    qa.check(qa.shown() === false || what === '/reload', `${what}: the window is closed`);
    qa.advance(2000);
    reopen();
    qa.advance(100);
    const f2 = finalFrame(qa);
    qa.check(qa.screen() === 'recruit' && f2.startsWith(name + '|') && /\|true\|1\.00\|false$/.test(f2), `${what}: reopening shows the last frame (${f2})`);
    qa.check(candles(qa) === c0 - 5 && Number(drawsState(qa).split('/')[0]) === d0 + 1, `${what}: paid once (${candles(qa)} Candles, ${drawsState(qa)})`);
    qa.check(qa.lua1(`return ${RECRUIT}.draw:IsVisible()`) === false, `${what}: the machine's Turn button stays under the show`);
    backToMachine(qa);
    qa.check(candles(qa) === c0 - 5, `${what}: dismissing spends nothing`);
  };
  interrupt('close button', () => { qa.clickRegion('PuzzlesPeonsFrame.closeButton', 'close button'); qa.advance(50); }, () => qa.open());
  interrupt('Esc', () => qa.esc(), () => qa.open());
  interrupt('combat', () => { qa.w.setCombat(true); qa.advance(100); }, () => { qa.w.setCombat(false); qa.advance(200); if (!qa.shown()) qa.open(); });
  interrupt('/reload', () => { qa.reload(cov); }, () => qa.open());
  // A nav button mid-show: the same.
  resetDial();
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.advance(700);
  qa.mustClickText('Team');
  qa.advance(200);
  qa.mustClickText('Recruit');
  qa.advance(200);
  qa.check(/\|true\|1\.00\|false$/.test(finalFrame(qa)), `leaving by the nav mid-show: back on Recruit the last frame waits (${finalFrame(qa)})`);
  backToMachine(qa);

  // --- A duplicate: no NEW!, the line says what it gave; Gizzik says so after.
  resetDial();
  ownRarity(qa, 2); // #106: a duplicate comes once the rarity is all owned
  const dup = seedNext(qa, 'e and (e.skill or 0) < PP_NS.Progression.skillCap(key) and PP_NS.Creatures[key].rarity == 2');
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.advance(SHOW_MS);
  const dupText = qa.lua1(`return (${SHOW}.result:GetText() or ""):gsub("\\n", " / ")`);
  qa.check(/\|false\|true\|1\.00\|false$/.test(finalFrame(qa)) && /^You own it already\. \/ Skill Lv \d/.test(dupText), `a duplicate (${dup}) gets its line, not NEW! (${dupText})`);
  backToMachine(qa);
  qa.check(quipIn(qa, 'dupe'), `after a duplicate Gizzik says so (${quipText(qa)})`);

  // --- The minimal animation setting: the result card at once, the portrait in place of the model.
  qa.lua1('PuzzlesPeonsDB.settings.anim = "minimal"; return 1');
  resetDial();
  seedNext(qa, 'PP_NS.Creatures[key].rarity == 2');
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  ff = finalFrame(qa);
  qa.check(/\|2\|(true|false)\|true\|1\.00\|false$/.test(ff) && qa.lua1(`return ${SHOW}.model:IsPortrait()`) === true, `minimal: the card is there at once, with the portrait (${ff})`);
  backToMachine(qa);
  qa.lua1('PuzzlesPeonsDB.settings.anim = "full"; return 1');

  // --- The dial near its end, then on its last tick: the next capsule is gold.
  qa.lua1(`local d = PuzzlesPeonsDB.profile.draws; d.pity = 12; PP_NS.UI.Refresh(); return 1`);
  qa.check(quipIn(qa, 'near'), `near the end of the dial Gizzik says so (${quipText(qa)})`);
  qa.lua1(`local d = PuzzlesPeonsDB.profile.draws; d.pity = 14; while PP_NS.Draws.teases(d.count + 1, 3) do d.count = d.count + 1 end; PP_NS.UI.Refresh(); return 1`);
  const needle = qa.lua1(`return string.format("%d %.3f", ${MACH}.tick, ${MACH}.needle:GetRotation())`);
  qa.check(needle === `14 ${(-240 * Math.PI / 180).toFixed(3)}`, `on the last tick the needle points at the gold capsule (${needle})`);
  seedNext(qa, 'true');
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.advance(1550);
  const gold = qa.lua1(`return (${SHOW}.capsule:GetTexture() or ""):match("capsule_%a+$")`);
  qa.check(gold === 'capsule_gold', `the guaranteed capsule is gold from the start (${gold}, no tease on this count)`);
  qa.advance(SHOW_MS);
  ff = finalFrame(qa);
  qa.check(/\|3\|/.test(ff) && qa.lua1(`return ${SHOW}.head:GetText()`) === 'A certain 3-star!', `three stars land (${ff})`);
  backToMachine(qa);
  qa.check(qa.lua1(`return ${MACH}.tick`) === 0 && quipIn(qa, 'star'), `the dial is back at 0 and Gizzik crows (${quipText(qa)})`);

  // --- A teased 3-star: the capsule starts silver, shakes and turns gold. Decided by the count, not by chance.
  qa.lua1(`local d = PuzzlesPeonsDB.profile.draws; d.pity = 14; while not PP_NS.Draws.teases(d.count + 1, 3) do d.count = d.count + 1 end; PP_NS.UI.Refresh(); return 1`);
  seedNext(qa, 'true');
  qa.clickRegion(`${RECRUIT}.draw`, 'Turn');
  qa.advance(1600);
  const t1 = qa.lua1(`return (${SHOW}.capsule:GetTexture() or ""):match("capsule_%a+$")`);
  qa.advance(600);
  const shake = qa.lua1(`return string.format("%.3f", ${SHOW}.capsule:GetRotation())`);
  qa.advance(1000);
  const t2 = qa.lua1(`return (${SHOW}.capsule:GetTexture() or ""):match("capsule_%a+$")`);
  qa.check(t1 === 'capsule_silver' && shake !== '0.140' && t2 === 'capsule_gold', `the tease: silver (${t1}), shaking (${shake}), then gold (${t2})`);
  qa.advance(SHOW_MS);
  qa.check(/\|3\|/.test(finalFrame(qa)), 'and a 3-star steps out');
  backToMachine(qa);

  // --- The new sounds all resolve (to the new kit or file, or to the fallback the addon already plays).
  const sounds = qa.lua1(`local out = {} for _, k in ipairs({ "prizeLever", "prizeWhirr", "prizeLand", "prizePop", "prizeFanfare" }) do
    local kind, id = PP_NS.Sound.Resolve(k); out[#out + 1] = k .. "=" .. tostring(kind) .. ":" .. tostring(id) end return table.concat(out, " ")`);
  qa.check(!/=nil/.test(sounds), `every prize sound resolves (${sounds})`);

  // --- No Candles: the crank will not move, Gizzik says why, Turn is off with its reason.
  qa.lua1('PP_NS.Economy.spend(PuzzlesPeonsDB, PP_NS.Economy.balance(PuzzlesPeonsDB), "set-up"); PP_NS.UI.RefreshCurrency(); PP_NS.UI.Refresh(); return 1');
  const dN = drawsState(qa);
  crankDrag(qa, 1);
  qa.check(drawsState(qa) === dN && crankT(qa) === 0 && qa.lua1(`return ${SHOW}:IsShown()`) === false, `without Candles the crank refuses (${drawsState(qa)})`);
  qa.check(quipIn(qa, 'broke'), `and Gizzik says so (${quipText(qa)})`);
  const brokeTip = qa.tipOf(`${MACH}.crankHit`);
  qa.check(/^The crank \| You need 5 Candles and have 0\.$/.test(brokeTip), `the crank's tooltip says why it will not turn (${brokeTip})`);
  qa.unhover();
  qa.check(qa.lua1(`return ${RECRUIT}.draw.ppDisabled`) === true && /You need 5 Candles and have 0\./.test(qa.tipOf(`${RECRUIT}.draw`)), 'Turn is off and says why');
  qa.unhover();
  qa.checkIdle('at the machine', 500);
  ctx.info.push(`draws ${drawsState(qa)}`);
});

const BSC = 'PP_NS.Screens.battle._state()';
// State set-up: the next enemy turn kills the team (1 HP left, every enemy about to hit for more than it has).
const makeLethal = (qa) => qa.lua1(`local run = PuzzlesPeonsDB.run; run.hp = 1; run.status.shield = nil
  for _, e in ipairs(run.enemies) do
    if not e.dead then e.cd = 1; e.intent = { key = "bite", action = "attack", text = "Bite", amount = 99999, hits = 1 } end
  end
  PP_NS.Screens.battle._sync(false); return 1`);
const offerShown = (qa) => qa.lua1(`local c = ${BSC}.continue; return c ~= nil and c:IsVisible()`) === true;
const runLine = (qa) => qa.lua1('local r = PuzzlesPeonsDB.run; if not r then return "none" end return r.hp .. "/" .. r.maxHp .. " floor " .. r.floor .. " turn " .. r.turn .. " c" .. tostring(r.continues or 0) .. (r.downed and " downed" or "")');
// Plays the lethal move with a real drag and waits for the screen to settle.
function fall(qa) {
  makeLethal(qa);
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.advance(700);
}

scenario('continue', 'the continue after a defeat (#44) through the real UI: with the Candles a lethal move leaves the run downed behind an offer (price, balance, the Swift rule), the board and cards take no input, the offer survives Esc, Menu and /reload, Continue spends 2 Candles and restores full HP with binds and debuffs cleared, the second is the last, a third defeat is final, Give up and Abandon end as a defeat, no offer without the Candles, and a continued win shows it and earns no Swift', (ctx) => {
  const qa = ctx.make({ seed: 4444 });
  qa.chooseStarter('kobold');
  // A team that is in no danger on its own in Elwynn, so every defeat here is the forced one.
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'kobold_geomancer'], 15);

  // --- No Candles: a defeat goes straight to the results, as it always did.
  if (!qa.startDungeon('elwynn')) return;
  qa.settle();
  fall(qa);
  qa.check(qa.screen() === 'results' && qa.lua1('return PuzzlesPeonsDB.lastResult.result') === 'defeat' && !qa.runExists(), `without Candles the defeat is final at once (${qa.screen()})`);
  qa.leaveResults('Continue');

  // --- With Candles: the run waits downed behind the offer.
  giveCandles(qa, 9);
  if (!qa.startDungeon('elwynn')) return;
  qa.settle();
  // Debuffs for the continue to clear (state set-up): poison, a bind, weakened attack, a delayed skill.
  qa.lua1(`local run = PuzzlesPeonsDB.run
    run.status.poison = { dmg = 3, turns = 5 }; run.status.atkDown = { reduce = 0.25, turns = 5 }
    run.team[2].bound = 4; run.team[3].cd = run.team[3].cdMax + 3
    run.status.moveBonus = { seconds = 2, turns = 9 }
    PP_NS.Screens.battle._sync(false); return 1`);
  const floor = qa.lua1('return PuzzlesPeonsDB.run.floor');
  fall(qa);
  qa.check(qa.screen() === 'battle' && qa.runExists() && /^0\/\d+ floor \d+ turn 1 c0 downed$/.test(runLine(qa)) && qa.lua1('return PuzzlesPeonsDB.lastResult == nil') === true,
    `the lethal move leaves the run downed on its floor, with no result yet (${runLine(qa)})`);
  qa.check(offerShown(qa), 'the continue offer is up');
  const offer = qa.lua1(`local p = ${BSC}.continue.panel; return p.title:GetText() .. " | " .. p.what:GetText() .. " | " .. p.cost:GetText() .. " | " .. p.note:GetText():gsub("\\n", " / ") .. " | " .. p.accept.label:GetText() .. " | " .. p.decline.label:GetText()`);
  qa.check(offer === 'Your team has fallen | Stand up with full HP on this floor. Binds and debuffs are cleared. | A continue costs 2 Candles. You have 9. | A run you continue cannot earn the Swift medal. / You can continue 2 times in one run. | Continue: 2 Candles | Give up',
    `it shows the price, the balance and the Swift rule (${offer})`);
  // It sits over the board, inside the window.
  const panel = rectOf(qa, `${BSC}.continue.panel`), board = rectOf(qa, `${BSC}.view.frame`), win = rectOf(qa, 'PuzzlesPeonsFrame');
  qa.check(panel.l >= board.l && panel.r <= board.r && panel.b >= board.b && panel.t <= board.t && panel.l >= win.l && panel.r <= win.r, `the panel is inside the board area (${JSON.stringify(panel)})`);
  qa.check(/full HP/.test(qa.tipOf(`${BSC}.continue.panel.accept`)) && /half of the XP and gold/.test(qa.tipOf(`${BSC}.continue.panel.decline`)), 'both buttons explain themselves');
  qa.unhover();
  // Nothing can be played: a drag, a card and the hints wait for the answer.
  const snap = runLine(qa);
  qa.drag([8, 9, 10]); qa.advance(300);
  qa.clickRegion(`${BSC}.cards[1]`, 'card 1'); qa.advance(300);
  qa.check(runLine(qa) === snap && qa.lua1(`return ${BSC}.view.inputEnabled`) === false, `the board and the cards take no input while the offer is up (${runLine(qa)})`);
  qa.check(qa.lua1(`return ${BSC}.hint:IsVisible()`) !== true, 'no hint shows over the offer');
  qa.check(candles(qa) === 9, 'nothing is spent before the answer');
  qa.checkIdle('the offer waiting', 2000);

  // --- The offer survives Esc, the Menu and a /reload.
  qa.esc();
  qa.check(qa.shown() === false && qa.runExists(), 'Esc closes the window and keeps the run');
  qa.open(); qa.settle();
  qa.check(qa.screen() === 'battle' && offerShown(qa), `reopening shows the offer again (${qa.screen()})`);
  qa.mustClickText('Menu'); qa.advance(300);
  qa.check(qa.screen() === 'home' && qa.containing('Continue run: Elwynn Forest').length >= 1, 'the Menu leads to Home with the run waiting');
  qa.clickRegion(`${HOME}.continue`, 'Continue run'); qa.settle();
  qa.check(qa.screen() === 'battle' && offerShown(qa), 'back in the battle the offer is there');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.screen() === 'battle' && offerShown(qa) && runLine(qa) === snap, `after /reload the downed run and its offer are back (${runLine(qa)})`);

  // --- Continue: 2 Candles, full HP, the team's debuffs gone, its own buff kept, the same floor.
  qa.clickRegion(`${BSC}.continue.panel.accept`, 'Continue');
  qa.check(candles(qa) === 7 && /^(\d+)\/\1 floor \d+ turn 1 c1$/.test(runLine(qa)), `the continue is committed at the click: 2 Candles, full HP (${candles(qa)}; ${runLine(qa)})`);
  // Closing the window while the continue is still presenting: the committed state is what comes back.
  qa.check(qa.battleBusy() === true, 'the continue is presenting');
  qa.esc();
  qa.open(); qa.settle();
  qa.check(qa.screen() === 'battle' && !offerShown(qa) && candles(qa) === 7 && /^(\d+)\/\1 floor \d+ turn 1 c1$/.test(runLine(qa)),
    `closed mid-presentation and reopened: full HP, no offer, nothing spent twice (${runLine(qa)})`);
  qa.advance(600);
  qa.check(!offerShown(qa) && qa.lua1('return PuzzlesPeonsDB.run.floor') === floor, 'the offer is gone and the floor is kept');
  const cleared = qa.lua1(`local run = PuzzlesPeonsDB.run; local st = run.status
    return tostring(st.poison) .. "," .. tostring(st.atkDown) .. "," .. run.team[2].bound .. "," .. tostring(run.team[3].cd <= run.team[3].cdMax) .. "," .. tostring(st.moveBonus ~= nil)`);
  qa.check(cleared === 'nil,nil,0,true,true', `poison, the attack cut, the bind and the skill delay are cleared; the move bonus stays (${cleared})`);
  const vm = qa.lua1(`local vm = ${BSC}.vm; return vm.hp .. "/" .. vm.maxHp .. "," .. tostring(vm.status.poison) .. "," .. (vm.team[2].bound or 0)`);
  qa.check(/^(\d+)\/\1,nil,0$/.test(vm), `the screen shows the restored team (${vm})`);
  qa.check(candleHeader(qa) === '7', `the header shows 7 Candles (${candleHeader(qa)})`);
  qa.check(qa.lua1(`return ${BSC}.view.inputEnabled`) === true, 'the board takes input again');
  const turn = qa.lua1('return PuzzlesPeonsDB.run.turn');
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.cd = 9 end PP_NS.Screens.battle._sync(false); return 1');
  qa.drag(qa.plan({ weak: true })); qa.settle();
  qa.check(qa.runExists() && qa.lua1('return PuzzlesPeonsDB.run.turn') === turn + 1, 'and the run plays on');

  // --- The second continue is the last; a third defeat is final and the results say it continued.
  // This time the window is closed while the lethal move is still presenting: the offer is there on reopening.
  makeLethal(qa);
  qa.drag(qa.plan({ weak: true }));
  qa.check(qa.battleBusy() === true && qa.lua1('return PuzzlesPeonsDB.run.downed') === true, 'the lethal move is committed and still presenting');
  qa.esc();
  qa.check(qa.shown() === false && qa.runExists() && qa.lua1('return PuzzlesPeonsDB.lastResult == nil') === true, 'the window closes mid-presentation with the run downed, not finished');
  qa.open(); qa.settle(); qa.advance(300);
  qa.check(offerShown(qa) && qa.lua1(`return ${BSC}.continue.panel.note:GetText()`).endsWith('This is the last continue of this run.'), 'the second offer says it is the last');
  qa.answerContinue('continue');
  qa.check(candles(qa) === 5 && /c2$/.test(runLine(qa)), `the second continue (${candles(qa)} Candles; ${runLine(qa)})`);
  fall(qa);
  qa.advance(2500);
  qa.check(qa.screen() === 'results' && !qa.runExists() && candles(qa) === 5, `the third defeat is final although the Candles are there (${qa.screen()}, ${candles(qa)})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.lastResult.result .. "/" .. tostring(PuzzlesPeonsDB.lastResult.continues)') === 'defeat/2', 'the result records two continues');
  for (let k = 0; k < 20 && !qa.exact('Continue').length; k++) { qa.w.click(...qa.w.centerOf('PuzzlesPeonsFrame')); qa.advance(400); }
  qa.check(qa.containing('Continued twice').length === 1, 'the recap says "Continued twice"');
  qa.leaveResults('Continue');

  // --- Give up: the defeat as it would have been, nothing spent.
  if (!qa.startDungeon('elwynn')) return;
  qa.settle();
  fall(qa);
  qa.check(offerShown(qa), 'a new run gets its own offer');
  qa.answerContinue('giveUp');
  qa.advance(2500);
  qa.check(qa.screen() === 'results' && qa.lua1('return PuzzlesPeonsDB.lastResult.result .. "/" .. tostring(PuzzlesPeonsDB.lastResult.continues)') === 'defeat/nil' && candles(qa) === 5,
    `Give up ends the run as a plain defeat and spends nothing (${qa.screen()}, ${candles(qa)})`);
  for (let k = 0; k < 20 && !qa.exact('Continue').length; k++) { qa.w.click(...qa.w.centerOf('PuzzlesPeonsFrame')); qa.advance(400); }
  qa.check(qa.containing('Continued').length === 0, 'and its recap does not mention a continue');
  qa.leaveResults('Continue');

  // --- Abandon from Settings while the offer is up: the same defeat.
  if (!qa.startDungeon('elwynn')) return;
  qa.settle();
  fall(qa);
  qa.mustClickText('Menu'); qa.advance(300);
  qa.clickText('Settings'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.settings.abandon', 'Abandon run');
  qa.clickTopText('Abandon'); qa.advance(800);
  qa.check(qa.screen() === 'results' && qa.lua1('return PuzzlesPeonsDB.lastResult.result') === 'defeat' && candles(qa) === 5, `abandoning a downed run is a defeat (${qa.lua1('return PuzzlesPeonsDB.lastResult.result')})`);
  qa.leaveResults('Continue');

  // --- A continued win: fast enough for Swift, but no Swift; the recap and the medal line say why.
  qa.lua1('PuzzlesPeonsDB.profile.medals.elwynn = nil; PuzzlesPeonsDB.profile.dungeons.elwynn.best = nil; return 1');
  if (!qa.startDungeon('elwynn')) return;
  qa.settle();
  fall(qa);
  qa.answerContinue('continue');
  fall(qa);
  qa.answerContinue('continue');
  qa.check(candles(qa) === 1 && /c2$/.test(runLine(qa)), `continued twice (${candles(qa)} Candles; ${runLine(qa)})`);
  // State set-up: every floor falls to one move, so the run is well inside the Swift turn count.
  let guard = 0;
  while (qa.runExists() && guard++ < 12) {
    qa.lua1(`local run = PuzzlesPeonsDB.run; local first = true
      for _, e in ipairs(run.enemies) do
        if not e.dead then
          if first then e.hp, e.def, e.status, e.recruit, first = 1, 0, {}, nil, false else e.dead, e.hp = true, 0 end
        end
      end
      run.board = PP_NS.Board.fromRows(PP_NS.Dungeons.elwynn.tutorial.board)
      PP_NS.Screens.battle._sync(false); return 1`);
    qa.drag(qa.lua1('return table.concat(PP_NS.Dungeons.elwynn.tutorial.path, ",")').split(',').map(Number));
    qa.settle();
  }
  qa.advance(2500);
  const res = qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local m = {} for _, x in ipairs(r.medals) do m[#m + 1] = x.id end
    return r.result .. "/" .. tostring(r.continues) .. "/" .. r.turns .. "/" .. table.concat(m, ",")`);
  const swiftNeed = qa.lua1('return PP_NS.Dungeons.elwynn.medals.swift.turns');
  qa.check(/^victory\/2\/\d+\//.test(res) && Number(res.split('/')[2]) <= swiftNeed && !/swift/.test(res) && /cleared/.test(res),
    `the continued run wins inside ${swiftNeed} turns, earns Cleared and not Swift (${res})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.dungeons.elwynn.best') == null, 'and sets no best turn count');
  qa.check(qa.screen() === 'results', `results screen (${qa.screen()})`);
  for (let k = 0; k < 20 && !qa.exact('Continue').length; k++) { qa.w.click(...qa.w.centerOf('PuzzlesPeonsFrame')); qa.advance(400); }
  qa.check(qa.containing('Continued twice').length === 1, 'the recap says "Continued twice"');
  qa.check(qa.containing(`${swiftNeed} turns or fewer and no continue`).length === 1, 'the missed Swift medal says a continue rules it out');
  qa.hoverSweep();
  qa.leaveResults('Continue');
  ctx.info.push(`continued win: ${res}; ${candles(qa)} Candles left`);
});

// ---------------------------------------------------------------------------------------------------------------
// #51: choose both jobs in each branch, then commit and present every authored active.
scenario('evolutionidentity', 'distinct branch jobs and five boss signatures through the real UI, including skip and reload', (ctx) => {
  const qa=ctx.make(); qa.chooseStarter('murloc');
  const T='PP_PROBE.screens.team', S='PP_NS.Screens.battle._state()';
  const cases=[
    ['timber_wolf','timber_wolf_ascended',1,'buff'],['timber_wolf','winter_wolf',2,'shield'],
    ['kobold_miner','kobold_miner_ascended',1,'heal'],['kobold_miner','ember_miner',2,'makeRow'],
    ['water_elemental','water_elemental_ascended',1,'spawn'],['water_elemental','rime_elemental',2,'makeCol'],
    [null,'hogger_ascended',0,'buff'],[null,'edwin_vancleef_ascended',0,'strike'],
    [null,'rhahkzor_ascended',0,'delay'],[null,'gelihast_ascended',0,'buff'],
    [null,'mekgineer_thermaplugg_ascended',0,'haste'],
  ];
  for (const [base,key,choice,effect] of cases) {
    qa.lua1('if PuzzlesPeonsDB.run then PP_NS.Game.abandonRun(PuzzlesPeonsDB) end PP_NS.Game.ackResult(PuzzlesPeonsDB); return 1');
    if (base) {
      const uid=qa.lua1(`local p=PuzzlesPeonsDB.profile; local uid=PP_PROBE.give("${base}",12)
        p.gold=5000; p.items[PP_NS.Creatures["${base}"].evolveItem]=1; return uid`);
      qa.lua1(`PP_NS.UI.Show("team",${uid}); return 1`);
      qa.clickRegion(`${T}.detail.evolve`,'Evolve');
      const texts=qa.lua1(`local p=${T}.branchPicker
        return p.rows[1].active:GetText() .. "|" .. p.rows[1].leader:GetText() .. "|" .. p.rows[2].active:GetText() .. "|" .. p.rows[2].leader:GetText()`).split('|');
      qa.check(texts[0]!==texts[2] && texts[1]!==texts[3], `${base}: both active and leader jobs differ on screen`);
      if (base==='kobold_miner') qa.check((texts[1].match(/Kobold HP/g)||[]).length===1,'Deep Miner names Kobold HP once');
      qa.clickRegion(`${T}.branchPicker.rows[${choice}].button`,'choose job'); qa.clickTopText('Evolve');
      qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${uid}].key`)===key,'chosen job committed');
    }
    setupTeam(qa,[key,'gnome_tinker','human_peasant',null,null],12);
    qa.startDungeon('elwynn'); qa.settle();
    qa.lua1(`local ns=PP_NS; local r=PuzzlesPeonsDB.run
      r.board=ns.Board.fromRows({"INLDIN","LDINLD","NLDINL","DINLDI","BLDINL"})
      r.enemies={ns.Run.makeEnemy("hogger",1)}
      r.enemies[1].hp=1000000; r.enemies[1].maxHp=1000000; r.enemies[1].cd=1
      r.enemies[1].intent=ns.Combat.makeIntent(r,r.enemies[1],ns.RNG.new(51))
      r.team[1].cd=0; r.team[2].cd=3; r.team[3].cd=3
      r.hp=math.floor(r.maxHp/2); ns.Screens.battle._sync(false); return 1`);
    const n=qa.coverage().pres['active:'+effect]||0;
    qa.clickRegion(`${S}.cards[1]`,key+' active'); qa.settle();
    qa.check((qa.coverage().pres['active:'+effect]||0)>n, `${key}: ${effect} presented`);
    qa.check(viewBoard(qa)===modelBoard(qa),key+': presentation ends on committed board');
    qa.hoverRegion(`${S}.cards[1]`); qa.unhover();
    if (key==='ember_miner') {
      qa.lua1('PuzzlesPeonsDB.run.team[1].cd=0; PP_NS.Screens.battle._sync(false); return 1');
      qa.clickRegion(`${S}.cards[1]`,'Candle Line skipped');
      qa.lua1('PP_NS.Screens.battle._skip(); return 1'); qa.settle();
      qa.check(viewBoard(qa)===modelBoard(qa),'skipped row creation ends on committed board');
      const valid=qa.lua1('local ok,why=PP_NS.Run.validate(PuzzlesPeonsDB.run); return tostring(ok)..":"..tostring(why)');
      qa.check(valid==='true:nil','reload fixture is valid: '+valid);
      qa.reload(cov); qa.open();
      qa.check(qa.lua1('return PuzzlesPeonsDB.run~=nil')===true,'reload keeps the run');
      if (qa.lua1('return PuzzlesPeonsDB.run~=nil')) qa.check(viewBoard(qa)===modelBoard(qa),'reload keeps the committed Fire row');
    }
    qa.harvest(key);
  }
});

// #32/#33: capacity and stat spending through hit-tested Team controls.
function upgradesScenario(ctx,uiScale) {
  const qa=ctx.make({uiScale}); qa.chooseStarter('murloc'); openFeatures(qa);
  const uid=qa.lua1(`local p=PuzzlesPeonsDB.profile; local uid=PP_PROBE.give("hogger_ascended",35)
    local e=p.collection[uid]; e.level=PP_NS.Progression.maxLevel(e.key)
    p.gold=10000000; p.items.nature_essence=1000 -- #83/#80: limit breaks and levels past the cap are priced from the XP curve
    p.teams[p.activeTeam]={uid}; p.tutorial.drag=true; return uid`);
  const team='PP_PROBE.screens.team', panel=team+'.upgradePanel';
  const entry=`PuzzlesPeonsDB.profile.collection[${uid}]`;
  const base=qa.lua1(`return ${entry}.level`);
  qa.lua1(`PP_NS.UI.Show("team",${uid}); return 1`);
  qa.clickRegion(team+'.upgrades','Upgrades');
  qa.check(qa.exact('Plus points').length>0,'upgrade panel opens');
  qa.clickRegion(panel+'.limit','Unlock +5');
  qa.clickTopText('Cancel');
  qa.check(qa.lua1(`return ${entry}.limitBreak`)==null,'cancelling spends nothing');
  qa.clickRegion(panel+'.limit','Unlock +5'); qa.clickTopText('Unlock');
  qa.check(qa.lua1(`return ${entry}.limitBreak`)===5,'first five levels unlocked');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.gold')===10000000-qa.lua1(`local e=${entry}; return PP_NS.Progression.limitCost({key=e.key,level=e.level}).gold`),'unlock gold charged once');
  qa.clickRegion(panel+'.limit','not at cap');
  qa.check(qa.containing('Reach the current level cap first.').length>0,'next unlock explains level gate');
  for(let i=1;i<=3;i++) qa.clickRegion(`${panel}.rows[${i}].button`,'Add point');
  qa.check(qa.lua1(`return PP_NS.Progression.plusCount(${entry})`)===3,'all three stat choices commit');
  qa.check(qa.lua1(`return ${team}.slots[1].plusPoints:GetText()`)==='+3','card shows total plus');
  qa.clickRegion(panel+'.done','Done');
  for(let i=0;i<5;i++) qa.clickRegion(team+'.detail.train','Train beyond rarity cap');
  qa.check(qa.lua1(`return ${entry}.level`)===base+5,'Train buys extra levels');
  qa.check(qa.lua1(`return ${team}.detail.level:GetText()`)===`Level ${base+5} / ${base+5}`,'Team shows the unlocked cap');
  qa.clickRegion(team+'.upgrades','Upgrades'); qa.clickRegion(panel+'.limit','second unlock'); qa.clickTopText('Unlock');
  qa.check(qa.lua1(`return ${entry}.limitBreak`)===10,'second five levels unlocked');
  qa.clickRegion(panel+'.limit','maxed limit break');
  qa.check(qa.containing('All 10 extra levels are unlocked.').length>0,'limit max state is visible');
  qa.lua1(`${entry}.plus={hp=30,atk=30,rcv=30}; ${panel}:Refresh(); return 1`);
  qa.clickRegion(panel+'.rows[1].button','maxed HP');
  qa.check(qa.lua1(`return ${panel}.rows[1].button:IsOn()` )===false,'plus max state disables spending');
  qa.lua1(`${entry}.plus={hp=12}; PuzzlesPeonsDB.profile.items={}; ${panel}:Refresh(); return 1`);
  qa.clickRegion(panel+'.rows[2].button','missing essence');
  qa.check(qa.containing('You need one material of any colour.').length>0,'missing material explained');
  qa.lua1(`PuzzlesPeonsDB.profile.items.nature_essence=100; PuzzlesPeonsDB.profile.gold=0; ${panel}:Refresh(); return 1`);
  qa.clickRegion(panel+'.rows[2].button','no gold');
  qa.check(qa.lua1(`return ${entry}.plus.atk`)==null,'blocked purchase leaves points unchanged');
  qa.clickRegion(panel+'.done','Done'); qa.reload(cov); qa.open();
  qa.lua1(`PP_NS.UI.Show("team",${uid}); return 1`);
  qa.check(qa.lua1(`return ${entry}.limitBreak`)===10,'capacity survives reload');
  qa.check(qa.lua1(`return ${team}.slots[1].plusPoints:GetText()`)==='+12','plus card survives reload');
  qa.lua1(`PP_PROBE.clearStages("elwynn"); assert(PP_NS.Game.startRun(PuzzlesPeonsDB,"elwynn",3233)); PP_NS.UI.Show("battle"); return 1`);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().cards[1].plusPoints:GetText()')==='+12','run card shows snapshot plus points');
  qa.lua1(`PP_NS.UI.Show("team",${uid}); return 1`);
  qa.clickRegion(team+'.upgrades','Upgrades during run');
  qa.check(qa.lua1(`return PP_NS.UI.Data.upgrades(${uid}).rows[1].can`)===false,'locked upgrade panel still explains upgrades');
  qa.clickRegion(panel+'.rows[1].button','locked during run');
  qa.check(qa.lua1(`return ${entry}.plus.hp`)===12,'run lock prevents spending');
  qa.clickRegion(panel+'.done','Done');
  qa.lua1('PP_NS.UI.Show("battle"); return 1'); qa.settle();
  exactDrag(qa,PATHS[0],'upgraded team');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().cards[1].plusPoints:IsShown()')===true,'plus badge restored after turn presentation');
  // Forced one-hit enemy fixture; click the signature skill to earn a real cleared floor.
  qa.lua1('local r=PuzzlesPeonsDB.run; r.team[1].cd=0; for _,e in ipairs(r.enemies) do e.hp=1 end; PP_NS.Screens.battle._sync(false); return 1');
  qa.clickRegion('PP_NS.Screens.battle._state().cards[1]','clear first floor'); qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.floor')===2,'upgraded skill clears a floor');
  abandonRun(qa); qa.advance(10000);
  qa.check(qa.exact('+12').length>0,'results card keeps plus points');
  qa.lua1(`${entry}.plus={hp=30,atk=30,rcv=30}; PP_NS.UI.Show("results"); return 1`); qa.advance(10000);
  qa.check(qa.exact('+90').length>0,'compact results card fits the maximum plus label');
  qa.harvest('upgrades');
}
scenario('upgrades','limit break, Train, all plus stats, caps, costs and reload',ctx=>upgradesScenario(ctx,1));
scenario('upgradesSmall','upgrade controls at a smaller scale',ctx=>upgradesScenario(ctx,0.8));

// The Candle shop (#45): evolution materials and supply bundles on the Recruit screen's Shop tab.
const shopCell = (qa, key) => qa.lua1(`for i, c in ipairs(${RECRUIT}.shop.cells) do if c:IsVisible() and c.item and c.item.key == "${key}" then return i end end return nil`);
const shopRowText = (qa, key) => {
  const i = shopCell(qa, key);
  if (!i) return 'not on screen';
  return qa.lua1(`local b = ${RECRUIT}.shop.cells[${i}].body; return b.name:GetText() .. " | " .. b.detail:GetText() .. " | " .. b.buy.label:GetText() .. " | " .. tostring(b.buy.ppDisabled == true)`);
};
const shopBuy = (qa, key) => { const i = shopCell(qa, key); if (!qa.check(!!i, `shop row ${key} is on screen`)) return false; qa.clickRegion(`${RECRUIT}.shop.cells[${i}].body.buy`, `buy ${key}`); return true; };
const itemCount = (qa, key) => qa.lua1(`return PuzzlesPeonsDB.profile.items["${key}"] or 0`);
const bagCount = (qa, key) => qa.lua1(`return PuzzlesPeonsDB.profile.bag["${key}"] or 0`);

scenario('shop', 'the Candle shop (#45) through the real UI: the Shop tab on Recruit lists the core\'s rows by section with their prices, every row\'s tooltip says how to get the same thing without Candles, a purchase is committed at the click (a material that makes an evolution ready lights the Team badge, a supply bundle fills the bag), refusals for no Candles and a full bag spend nothing, /reload keeps it all, and a row kind registered later shows up and sells with no change to the screen', (ctx) => {
  const qa = ctx.make({ seed: 4545 });
  const w = qa.w;
  qa.chooseStarter('kobold'); openFeatures(qa);
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; return 1');
  toHome(qa);
  qa.mustClickText('Recruit'); qa.advance(200);

  // --- The two tabs. Draw is where the screen opens; Shop swaps the offer and the pool for the shelves.
  qa.check(qa.lua1(`return ${RECRUIT}.tabs:IsVisible() and ${RECRUIT}.mode`) === 'draw' && qa.lua1(`return ${RECRUIT}.panel:IsVisible() and ${RECRUIT}.machine:IsVisible() and ${RECRUIT}.poolButton:IsVisible()`) === true,
    'Recruit opens on the Draw tab with its two tabs showing');
  const tabs = [rectOf(qa, `${RECRUIT}.tabs`), rectOf(qa, `${RECRUIT}.header`)];
  qa.check(!!tabs[0] && tabs[0].r <= rectOf(qa, 'PuzzlesPeonsFrame').r, 'the tabs are inside the window');
  qa.mustClickText('Shop'); qa.advance(200);
  qa.check(qa.lua1(`return ${RECRUIT}.mode`) === 'shop' && qa.lua1(`return ${RECRUIT}.shop:IsVisible() and not ${RECRUIT}.panel:IsVisible() and not ${RECRUIT}.draw:IsVisible() and not ${RECRUIT}.poolButton:IsVisible() and not ${RECRUIT}.list:IsVisible()`) === true,
    'the Shop tab shows the shelves in place of the machine and its buttons');
  qa.check(qa.containing('All of this is also earned by playing. Tooltips say how.').length === 1, 'the shop says up front that nothing here needs Candles');

  // --- The shelves are the core's list: two headings, every row with its name, count and price.
  const core = qa.lua1(`local out = {} for _, r in ipairs(PP_NS.Shop.list(PuzzlesPeonsDB)) do
    out[#out + 1] = r.section .. ":" .. r.name .. ":" .. r.count .. ":" .. r.price end return table.concat(out, ";")`);
  const shown = qa.lua1(`local out, head = {}, "" for _, it in ipairs(${RECRUIT}.shop.items) do
    if it.head then head = it.head else out[#out + 1] = head .. ":" .. it.name .. ":" .. it.count .. ":" .. it.price end end return table.concat(out, ";")`);
  // Latent tokens (#34) add seven rows under Upgrades, and the Idol of Awakening (#54) one more.
  qa.check(shown === core.replace(/materials:/g, 'Materials:').replace(/supplies:/g, 'Supplies:').replace(/upgrades:/g, 'Upgrades:') && shown.split(';').length === 18,
    `eighteen rows under their three headings, as the core lists them (${shown})`);
  qa.check(/^Materials:Cinder Shard:1:2;.*Supplies:Minor Healing Potion:3:1;/.test(shown), 'a material is 2 Candles, three of a supply are 1');
  const onScreen = qa.lua1(`local n = 0 for _, c in ipairs(${RECRUIT}.shop.cells) do if c:IsVisible() then n = n + 1 end end return n`);
  qa.check(onScreen >= 12, `the first two headings and their ten rows fit without scrolling (${onScreen})`);

  // --- Every row says how to get the same thing without Candles.
  let hows = 0;
  for (const key of shown ? qa.lua1(`local out = {} for _, it in ipairs(${RECRUIT}.shop.items) do if not it.head and not it.key:find("^token_") and it.key ~= "idol_of_awakening" then out[#out + 1] = it.key end end return table.concat(out, ";")`).split(';') : []) {
    const tip = qa.tipOf(`${RECRUIT}.shop.cells[${shopCell(qa, key)}].body`);
    if (/Also found in play: when you win a dungeon you have cleared before, each floor has a 20% chance of one\.|Also sold one at a time for gold under Supplies on the Dungeons screen\./.test(tip)) hows++;
  }
  qa.unhover();
  qa.check(hows === 10, `every row's tooltip gives the way without Candles (${hows} of 10)`);
  // The Idol of Awakening (#54), under Upgrades past the first screen: its way without Candles is any won run.
  qa.wheel(`${RECRUIT}.shop`, -1, 4);
  const idolCell = shopCell(qa, 'idol_of_awakening');
  const idolTip = idolCell ? qa.tipOf(`${RECRUIT}.shop.cells[${idolCell}].body`) : '';
  // #80: one roll a won run (15%, 6% on a lead-up stage or a daily; it was 75% a floor).
  qa.check(/Also found in play: a won run has a 15% chance of one, 6% on a lead-up stage or a daily, first clears included\./.test(idolTip), `the idol row says how it drops (${idolTip.slice(-140)})`);
  qa.unhover();
  qa.wheel(`${RECRUIT}.shop`, 1, 12);

  // --- No Candles: every price button is off and says why; a click buys nothing.
  qa.check(shopRowText(qa, 'material_frost_essence') === 'Rime Pearl | You have 0. Evolves, upgrades Frost. | 2 Candles | true', `a material's row (${shopRowText(qa, 'material_frost_essence')})`);
  qa.check(shopRowText(qa, 'supply_frost_oil') === 'Frost Oil  x3 | You have 0. Supplies sells 3 for 240 gold. | 1 Candle | true', `a supply's row gives the bundle's gold price (${shopRowText(qa, 'supply_frost_oil')})`);
  qa.check(/You need 2 Candles and have 0\./.test(qa.tipOf(`${RECRUIT}.shop.cells[${shopCell(qa, 'material_frost_essence')}].body.buy`)), `the button says why it is off (${qa.tip()})`);
  qa.unhover();
  shopBuy(qa, 'material_frost_essence'); qa.advance(200);
  qa.check(itemCount(qa, 'frost_essence') === 0 && qa.lua1(`return ${ECO} == nil`) === true, 'a click without Candles buys nothing');

  // --- A material: committed at the click, and it makes the Tunneler's evolution ready (the Team badge lights).
  giveCandles(qa, 6);
  qa.lua1('PP_NS.Economy.markSeen(PuzzlesPeonsDB, 999); return 1');   // the gift is set-up: no toast owed for it
  qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
    for _, e in pairs(p.collection) do if e.key == "kobold_tunneler" then e.level = ns.Progression.evolveLevel(e.key) end end
    p.gold = 5000; ns.UI.Refresh(); return 1`);
  qa.check(qa.lua1('return PuzzlesPeonsFrame.nav.teamBadge:IsShown()') === false, 'no evolution is ready yet');
  shopBuy(qa, 'material_frost_essence');
  qa.check(candles(qa) === 4 && itemCount(qa, 'frost_essence') === 1, `the Rime Pearl is bought at the click: 2 Candles, 1 in the items (${candles(qa)}, ${itemCount(qa, 'frost_essence')})`);
  qa.advance(100);
  qa.check(candleHeader(qa) === '4' && shopRowText(qa, 'material_frost_essence').startsWith('Rime Pearl | You have 1.'), `the header and the row follow (${candleHeader(qa)}; ${shopRowText(qa, 'material_frost_essence')})`);
  qa.check(qa.lua1('return PuzzlesPeonsFrame.nav.teamBadge:IsShown()') === true, 'the Team badge lights: the Tunneler can evolve now');

  // --- A supply bundle: three into the bag the gold shop fills.
  shopBuy(qa, 'supply_frost_oil');
  qa.check(candles(qa) === 3 && bagCount(qa, 'frost_oil') === 3, `three Frost Oil for 1 Candle (${candles(qa)}, ${bagCount(qa, 'frost_oil')})`);
  qa.advance(100);
  qa.check(shopRowText(qa, 'supply_frost_oil').startsWith('Frost Oil  x3 | You have 3.'), `the row counts them (${shopRowText(qa, 'supply_frost_oil')})`);
  qa.advance(1500);
  qa.check(qa.lua1('return PP_NS.Toasts.State().shown') === false && qa.lua1('return #PP_NS.Economy.unseen(PuzzlesPeonsDB)') === 0, 'spending in the shop never toasts');
  const tip = qa.tipOf('PuzzlesPeonsFrame.candles');
  qa.check(/-1  Frost Oil x3 \| -2  Rime Pearl/.test(tip), `the balance tooltip lists both purchases (${tip.slice(-140)})`);
  qa.unhover();

  // --- /reload: everything bought is still there, nothing was paid twice, and the screen comes back.
  qa.reload(cov); qa.open();
  qa.check(candles(qa) === 3 && itemCount(qa, 'frost_essence') === 1 && bagCount(qa, 'frost_oil') === 3, `after /reload: 3 Candles, the pearl and the oil (${candles(qa)})`);
  qa.check(qa.screen() === 'recruit', `the window reopens on Recruit (${qa.screen()})`);
  qa.mustClickText('Shop'); qa.advance(200);

  // --- A full bag: the bundle is refused whole and costs nothing.
  qa.lua1('PuzzlesPeonsDB.profile.bag.frost_oil = 97; PP_NS.UI.Refresh(); return 1');
  qa.check(shopRowText(qa, 'supply_frost_oil').endsWith('| true') && /You cannot hold any more of these\./.test(qa.tipOf(`${RECRUIT}.shop.cells[${shopCell(qa, 'supply_frost_oil')}].body.buy`)),
    `three more would not fit in the bag: the button is off and says so (${qa.tip()})`);
  qa.unhover();
  shopBuy(qa, 'supply_frost_oil'); qa.advance(100);
  qa.check(candles(qa) === 3 && bagCount(qa, 'frost_oil') === 97, 'and a click spends nothing');
  qa.lua1('PuzzlesPeonsDB.profile.bag.frost_oil = 3; PP_NS.UI.Refresh(); return 1');

  // --- The hook: a later system registers its own kind and row (here from Lua, as its own file would), and the
  //     same screen lists and sells it.
  qa.lua1(`local ns = PP_NS
    ns.Shop.register("qaToken", {
      describe = function(row) return { name = "Test Token", icon = ns.Theme.Icon("chest"), detail = "For the scenario." } end,
      have = function(db) return db.profile.qaTokens or 0 end,
      check = function(db) if (db.profile.qaTokens or 0) >= 1 then return false, "full" end return true end,
      grant = function(db, row) db.profile.qaTokens = (db.profile.qaTokens or 0) + row.count end,
    })
    ns.Shop.addRow({ key = "qa_token", kind = "qaToken", count = 1, price = 3, section = "upgrades", how = "Also earned by passing this scenario." })
    ns.UI.Refresh(); return 1`);
  const heads = qa.lua1(`local out = {} for _, it in ipairs(${RECRUIT}.shop.items) do if it.head then out[#out + 1] = it.head end end return table.concat(out, ";")`);
  qa.check(heads === 'Materials;Supplies;Upgrades', `the new row gets its section (${heads})`);
  qa.wheel(`${RECRUIT}.shop`, -1, 12);
  qa.check(shopRowText(qa, 'qa_token') === 'Test Token | You have 0. For the scenario. | 3 Candles | false', `the registered row is painted like any other (${shopRowText(qa, 'qa_token')})`);
  qa.check(/Also earned by passing this scenario\./.test(qa.tipOf(`${RECRUIT}.shop.cells[${shopCell(qa, 'qa_token')}].body`)), 'with its own way without Candles');
  qa.unhover();
  shopBuy(qa, 'qa_token'); qa.advance(100);
  qa.check(candles(qa) === 0 && qa.lua1('return PuzzlesPeonsDB.profile.qaTokens') === 1 && shopRowText(qa, 'qa_token') === 'Test Token | You have 1. For the scenario. | 3 Candles | true',
    `and sells through the same button, then refuses by its own rule (${shopRowText(qa, 'qa_token')})`);
  qa.wheel(`${RECRUIT}.shop`, 1, 12);

  // --- The tab is remembered while the window lives, and Draw still works.
  toHome(qa);
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.check(qa.lua1(`return ${RECRUIT}.mode`) === 'shop', 'coming back to Recruit shows the tab that was left');
  qa.mustClickText('Draw'); qa.advance(200);
  qa.check(qa.lua1(`return ${RECRUIT}.panel:IsVisible() and ${RECRUIT}.machine:IsVisible() and not ${RECRUIT}.shop:IsVisible()`) === true && qa.lua1(`return ${RECRUIT}.draw.ppDisabled`) === true,
    'the Draw tab is back, its button off with no Candles left');
  qa.hoverSweep();
  qa.checkIdle('shop end', 500);
  ctx.info.push(`bought a material, a supply bundle and a registered row; ${candles(qa)} Candles left`);
});

// <board7x6>
// ---- Board size #47 / #48: a leader-granted 7x6 board through the real UI, at two UI scales.
// 7-letter row helpers (a 7x6 board has 7 columns): cell (c, r) holds LETTERS[(c + 2r) % 6], which never makes a line of three, so
// quietRows7() is a board with no match anywhere. lineRows7() turns row 6 into F F H F: dragging cell 39 into 38 makes F F F.
const LETTERS7 = ['F', 'I', 'N', 'L', 'D', 'H'];
const quietRows7 = () => [1, 2, 3, 4, 5, 6].map((r) => [1, 2, 3, 4, 5, 6, 7].map((c) => LETTERS7[(c + 2 * r) % 6]).join(''));
const lineRows7 = () => { const rows = quietRows7(); rows[5] = 'FFHF' + rows[5].slice(4); return rows; };
const idx7 = (c, r) => (r - 1) * 7 + c;

function check7x6(ctx, uiScale) {
  const qa = ctx.make({ seed: 2001, uiScale });
  const tag = `UI scale ${uiScale}`;
  qa.chooseStarter('kobold');
  setupTeam(qa, ['gnome_surveyor', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp, e.maxHp = 90000, 90000 end PP_NS.Screens.battle._sync(false) return 1');
  const topUp = () => qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; PP_NS.Screens.battle._sync(false); return 1');
  const pres = (k) => qa.coverage().pres[k] || 0;
  const turn = () => qa.lua1('return PuzzlesPeonsDB.run.turn');
  qa.lua1(`local G = PP_NS.Game; local orig = G.submitMove
    G.submitMove = function(db, path, now, opts)
      local ev, why = orig(db, path, now, opts)
      PP_PROBE.lastCombos, PP_PROBE.why = nil, why
      for _, e in ipairs(ev or {}) do if e.type == "comboTotal" then PP_PROBE.lastCombos = e.combos end end
      return ev, why
    end return 1`);
  const quietEnemy = () => qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do
      if not e.dead then e.pattern = { "sniff" }; e.step = 1; e.override = nil; e.cd = 9
        e.intent = PP_NS.Combat.makeIntent(PuzzlesPeonsDB.run, e, PP_NS.RNG.new(1)) end end
    PP_NS.Screens.battle._sync(false) return 1`);
  const setRows = (rows) => qa.lua1(`local r = PuzzlesPeonsDB.run; r.board = PP_NS.Board.fromRows({ "${rows.join('","')}" })
    PP_NS.Screens.battle._sync(false); return 1`);
  const allViews = () => [qa.lua1(VIEW_HAZARDS), qa.lua1(VIEW_HAZ2), qa.lua1(VIEW_MAPS), qa.lua1(PLUS_VIEW)].join('|');

  // The run's board is 7x6 and the battle drives a 7x6 view: 53 px cells, 371 x 318, centred across and flush with the window's bottom.
  qa.check(qa.lua1('local b = PuzzlesPeonsDB.run.board return b.cols .. "x" .. b.rows') === '7x6', `${tag}: the Surveyor's run has a 7x6 board`);
  const geo = qa.lua1(`local v = PP_NS.Screens.battle._state().view
    return v.cols .. "x" .. v.rows .. " cell " .. v.cs .. " frame " .. v.frame:GetWidth() .. "x" .. v.frame:GetHeight() .. " at " .. v.originX .. "," .. v.originY .. " bottom " .. (v.originY + v.frame:GetHeight())`);
  qa.check(geo === '7x6 cell 53 frame 371x318 at 14,342 bottom 660', `${tag}: the view is 7x6 at 53 px (${geo})`);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().view.frame:IsShown()') === true && qa.lua1('local s = PP_NS.Screens.battle._state(); return s.views["6x5"].frame:IsShown()') === false,
    `${tag}: the 6x5 view is hidden while the 7x6 one is shown`);
  const minScale = qa.lua1('return PP_NS.UI.MinScale()');
  const es = qa.lua1('return UIParent:GetEffectiveScale()');
  const wantMin = Math.min(1, Math.max(0.7, Math.ceil(36 / (53 * es) * 100 - 0.001) / 100));
  qa.check(Math.abs(minScale - wantMin) < 0.011, `${tag}: the window floor follows the 53 px cell (${minScale}, wanted ${wantMin})`);
  const winScale = qa.lua1('return PP_NS.UI.GetScale()');
  qa.check(winScale >= minScale - 0.001, `${tag}: the window is at or above that floor (${winScale})`);
  const cellPx = 53 * winScale * es;
  ctx.info.push(`${tag}: window floor ${minScale}, window scale ${winScale}, 7x6 cell ${cellPx.toFixed(1)} screen px`);
  qa.check(cellPx >= 33.5, `${tag}: a 7x6 cell is at least 33.5 screen px (${cellPx.toFixed(1)})`);
  qa.check(qa.boardRect() && Math.abs(qa.boardRect().width / qa.boardRect().height - 371 / 318) < 0.01, `${tag}: the finder sees the 7x6 frame`);

  // A real drag into the far column and bottom row makes a match, and the view stays the committed board.
  topUp();
  quietEnemy();
  setRows(lineRows7());
  qa.check(qa.lua1('return PP_NS.Board.serialize(PuzzlesPeonsDB.run.board)') === lineRows7().join('/'), `${tag}: the 7-letter rows are the board`);
  const c0 = pres('board');
  qa.drag([idx7(4, 6), idx7(3, 6)]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.lastCombos') >= 1, `${tag}: a drag in the bottom row of a 7x6 board makes a combo (${qa.lua1('return PP_PROBE.lastCombos')})`);
  qa.check(qa.lua1('return PP_PROBE.lastPath') === `${idx7(4, 6)},${idx7(3, 6)}`, `${tag}: the committed path is the dragged one (${qa.lua1('return PP_PROBE.lastPath')})`);
  qa.check(pres('board') > c0 && viewBoard(qa) === modelBoard(qa), `${tag}: the move was presented and the view is the committed 7x6 board`);
  // A long drag across the whole width and down the whole height reaches every column and row it crosses.
  topUp();
  setRows(quietRows7());
  qa.drag([idx7(1, 1), idx7(2, 1), idx7(3, 1), idx7(4, 1), idx7(5, 1), idx7(6, 1), idx7(7, 1), idx7(7, 2), idx7(7, 3), idx7(7, 4), idx7(7, 5), idx7(7, 6)]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.lastPath') === [1, 2, 3, 4, 5, 6, 7, 14, 21, 28, 35, 42].join(','), `${tag}: a drag across the width and down the height commits every step (${qa.lua1('return PP_PROBE.lastPath')})`);

  // Every overlay on one 7x6 board at once: locks, tape (the last column), a cloud, a cover, a dimming, a spinner, water, a bomb and a sparkle.
  topUp();
  quietEnemy();
  setRows(lineRows7());
  qa.lua1(`local r = PuzzlesPeonsDB.run; local B = PP_NS.Board; local b = r.board
    B.lock(b, { 3, 31 })
    B.setCells(b, "tape", { 7, 14, 21, 28, 35, 42 }, 3)
    B.setCells(b, "cloud", { 9, 10, 11, 16, 17, 18 }, 3)
    B.setMod(b, 25, "hidden", 3)
    B.setMod(b, 26, "unmatchable", 3)
    B.setMod(b, 12, "plus", 1)
    B.setCells(b, "spin", { 22, 23 }, 3)
    B.flood(b, B.lineCells(b, "row", 4), 3)
    b.cells[33] = "bomb"; b.meta = { [33] = { fuse = 3, dmg = 40 } }
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.check(allViews() === '|||', `${tag}: every overlay on screen is the committed one (${allViews()})`);
  qa.check(qa.lua1('local v = PP_NS.Screens.battle._state().view; return v.cloudLayer ~= nil and v.tapeLayer ~= nil and v.spinLayer ~= nil and v.waterLayer ~= nil') === true, `${tag}: the layers exist`);
  // The tape column is a wall: a drag that runs into it stops at it; a press on a taped orb does nothing.
  let t0 = turn();
  qa.drag([idx7(5, 6), idx7(6, 6), idx7(7, 6)]);
  qa.settle();
  qa.check(qa.lua1('return PP_PROBE.lastPath') === `${idx7(5, 6)},${idx7(6, 6)}` && turn() === t0 + 1, `${tag}: the drag stops at the taped last column (${qa.lua1('return PP_PROBE.lastPath')})`);
  qa.check(allViews() === '|||', `${tag}: the overlays still agree after the move (${allViews()})`);
  topUp();
  const p0 = qa.lua1('return PP_PROBE.lastPath');
  t0 = turn();
  qa.drag([idx7(7, 3), idx7(6, 3)]);
  qa.settle();
  qa.check(turn() === t0 && qa.lua1('return PP_PROBE.lastPath') === p0, `${tag}: a press on a taped orb picks nothing up`);
  // A locked orb: the same.
  qa.drag([3, 4]);
  qa.settle();
  qa.check(turn() === t0, `${tag}: a press on a locked orb picks nothing up`);
  // A forced start in the far corner: the ring is on that cell and another press is refused.
  topUp();
  qa.lua1('local r = PuzzlesPeonsDB.run; r.startCell = 40; PP_NS.Screens.battle._sync(false); return 1');
  qa.check(qa.lua1(VIEW_HAZ2) === '', `${tag}: the start ring is on cell 40 of the 7x6 board (${qa.lua1(VIEW_HAZ2)})`);
  qa.check(qa.lua1(`local v = PP_NS.Screens.battle._state().view; local x, y = v:CellCenter(40); return math.abs(x - 4.5 * 53) < 0.01 and math.abs(y - 5.5 * 53) < 0.01`) === true,
    `${tag}: cell 40 is the fifth column of the bottom row`);
  t0 = turn();
  qa.drag([idx7(1, 5), idx7(2, 5)]);
  qa.settle();
  qa.check(turn() === t0, `${tag}: another orb is refused while a start is forced`);
  qa.drag([40, 41]);
  qa.settle();
  qa.check(turn() === t0 + 1 && qa.lua1('return PuzzlesPeonsDB.run.startCell') == null, `${tag}: a move from cell 40 counts and uses the mark up`);

  // A spinner across a long drag: the types on screen are the core's for the path so far.
  topUp();
  setRows(quietRows7());
  qa.lua1('local r = PuzzlesPeonsDB.run; r.board.spin = nil; PP_NS.Board.setCells(r.board, "spin", { 36, 37 }, 3); PP_NS.Screens.battle._sync(false); return 1');
  qa.drag([idx7(7, 6), idx7(6, 6), idx7(5, 6)], { stopAfter: 2 });
  const live = qa.lua1(`local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run
    local b = PP_NS.Board.copy(r.board); PP_NS.Board.applyPath(b, { 42, 41, 40 })
    local bad = {}
    for i = 1, 42 do if S.view.cells[i] ~= b.cells[i] then bad[#bad + 1] = i end end
    return table.concat(bad, ",")`);
  qa.check(live === '', `${tag}: mid-drag the view's types are the core's for the path so far on 7x6 (${live})`);
  const upS = qa.cellCenter(qa.boardRect(), idx7(5, 6));
  qa.w.mouseUp(upS[0], upS[1]);
  qa.settle();

  // /reload keeps the board and every overlay.
  topUp();
  setRows(lineRows7());
  qa.lua1(`local r = PuzzlesPeonsDB.run; local B = PP_NS.Board; local b = r.board
    B.lock(b, { 3 }); B.setCells(b, "tape", { 7, 14 }, 3); B.setCells(b, "cloud", { 9, 10 }, 3); B.setMod(b, 25, "hidden", 3); B.setMod(b, 12, "plus", 1)
    r.startCell = 40
    PP_NS.Screens.battle._sync(false) return 1`);
  qa.reload(cov);
  qa.open();
  qa.settle();
  qa.check(qa.screen() === 'battle' && qa.lua1('local b = PuzzlesPeonsDB.run.board return b.cols .. "x" .. b.rows') === '7x6', `${tag}: back on a 7x6 battle after /reload`);
  qa.check(allViews() === '|||' && qa.lua1('return PP_NS.Screens.battle._state().view.cols') === 7, `${tag}: after /reload the 7x6 view shows every overlay (${allViews()})`);
  qa.checkIdle(`${tag}: 7x6 battle`);
  qa.harvest(`board7x6 ${uiScale}`);
  return qa;
}

for (const uiScale of [0.64, 1.0]) scenario(uiScale === 0.64 ? 'board7x6' : 'board7x6ui1', `BOARD SIZE 7x6 (#47, #48) at UI scale ${uiScale}: a leader that grants it starts a 7x6 run through the real UI (53 px cells, 371 x 318 flush with the window bottom, the window floor follows the cell), drags and combos in the far column and row, every overlay at once (locks, tape, cloud, cover, dimming, spinner, water, bomb, sparkle, forced start), and /reload${uiScale === 0.64 ? '; then the 6x5 view and the 64 px floor come back for a normal run' : ''}`, (ctx) => {
  const qa = check7x6(ctx, uiScale);
  if (uiScale !== 0.64) return;
  // The same session then abandons the run and starts a normal team: the 6x5 view and the 64 px floor come back.
  qa.lua1('PuzzlesPeonsDB.run.startCell = nil; return 1');
  const floor7 = qa.lua1('return PP_NS.UI.MinScale()');
  qa.lua1('PP_NS.Game.abandonRun(PuzzlesPeonsDB); PP_NS.Game.ackResult(PuzzlesPeonsDB); PP_NS.UI.Show("home"); return 1');
  qa.advance(400);
  setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer'], 15);
  qa.startDungeon('elwynn');
  qa.settle();
  qa.check(qa.lua1('local b = PuzzlesPeonsDB.run.board return b.cols .. "x" .. b.rows') === '6x5', 'a normal team gets a 6x5 board again');
  qa.check(qa.lua1('local v = PP_NS.Screens.battle._state().view return v.cols .. "x" .. v.rows .. " " .. v.cs') === '6x5 64', 'the 6x5 view (64 px cells) is the one on screen');
  qa.check(qa.lua1('local s = PP_NS.Screens.battle._state(); return s.views["7x6"].frame:IsShown()') === false, 'and the 7x6 view is hidden');
  qa.check(qa.lua1('return PP_NS.UI.MinScale()') <= floor7 + 0.001, 'the window floor is the 64 px one again (never above the 53 px one)');
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(viewBoard(qa) === modelBoard(qa), 'a normal move on the 6x5 board is presented as before');
});
// </board7x6>
// ---------------------------------------------------------------------------------------------------------------
// Shape awakenings (#6), resists, killers and Recover Bind (#7), Awoken Bind (#17), latent awakenings (#34).
// Lua sets up state only (awakening lists on the run's members, known boards, forced intents, tokens); every move is a
// real drag and every panel action a real click.
const AW_BS = 'PP_NS.Screens.battle._state()';
// Advances until a visible string contains `text`; true when it showed.
const awWaitText = (qa, text, maxMs = 9000) => {
  for (let t = 0; t < maxMs; t += 25) {
    qa.advance(25);
    if (qa.containing(text).length > 0) return true;
  }
  return false;
};
// A quiet board without `x` (no three in a line anywhere), as rows of letters; `put` = { cell: letter }.
const awBoard = (x, put = {}) => {
  const L = ['F', 'I', 'N', 'L', 'D'].filter((c) => c !== x);
  const rows = [];
  for (let r = 0; r < 5; r++) {
    let row = '';
    for (let c = 0; c < 6; c++) row += L[(c + 2 * r) % 4];
    rows.push(row.split(''));
  }
  for (const [cell, letter] of Object.entries(put)) {
    const i = Number(cell) - 1;
    rows[Math.floor(i / 6)][i % 6] = letter;
  }
  return rows.map((r) => r.join(''));
};
const awSetBoard = (qa, rows) => qa.lua1(`local r = PuzzlesPeonsDB.run; r.board = PP_NS.Board.fromRows({ "${rows.join('","')}" })
  PP_NS.Screens.battle._sync(false); return 1`);
const awSponge = (qa) => qa.lua1(`local r = PuzzlesPeonsDB.run
  for _, e in ipairs(r.enemies) do if not e.dead then e.hp, e.maxHp, e.cd, e.endure = 500000, 500000, 99, nil end end
  for _, m in ipairs(r.team) do m.bound = 0 end
  r.hp = r.maxHp; r.status.awokenBind = nil
  PP_NS.Screens.battle._sync(false); return 1`);

scenario('awaken2', 'SHAPES, RESISTS, KILLERS, AWOKEN BIND AND LATENTS (#6, #7, #17, #34) through the real UI: a latent token goes into a creature from the Team panel (strip, tooltip, refusal in a run, /reload) and rides into the run; Candles buy a token; real drags make 4 Orbs! (its own single-target attack), Row!, Void Piercer! (the hit goes through the void) and L Heal! (a bound card freed sooner); a KILLER hit lands x3; a bind and a poison are Resisted; Awoken Bind lands (the greyed chip with its count, Extend Time off), survives /reload, a 5+ Heal combo takes a turn off, and a skipped presentation ends on the committed state', (ctx) => {
  const qa = ctx.make({ seed: 6034 });
  qa.chooseStarter('murloc'); openFeatures(qa);
  setupTeam(qa, ['murloc_tidehunter', 'murloc_forager', 'murloc_oracle', 'murloc_coastrunner', 'water_elemental'], 15,
    'p.items.latent_hp, p.items.latent_resist_bind = 2, 1');
  const uid = qa.lua1('local p = PuzzlesPeonsDB.profile; return p.teams[p.activeTeam][1]');

  // --- Latents on the Team screen.
  qa.mustClickText('Team'); qa.advance(300);
  qa.clickRegion(`${TEAMS}.slots[1]`, 'the leader slot'); qa.advance(100);
  qa.check(qa.lua1(`return ${TEAMS}.detail.latent:IsVisible()`) === true, 'the latent strip shows under the portrait');
  const strip = rectOf(qa, `${TEAMS}.detail.latent`), portrait = rectOf(qa, `${TEAMS}.detail.portrait`), up = rectOf(qa, `${TEAMS}.upgrades`);
  qa.check(strip && portrait && up && !overlaps(strip, portrait) && !overlaps(strip, up), `the strip sits between the portrait and Upgrades (${JSON.stringify({ strip, portrait, up })})`);
  let tip = qa.tipOf(`${TEAMS}.detail.latent`);
  qa.check(/Latent slots: 0 of \d filled/.test(tip), `the strip's tooltip counts the slots (${tip})`);
  qa.unhover();
  // #110: the strip carries its own label.
  const stripLabel = plain(qa.lua1(`return ${TEAMS}.detail.latent.label:GetText()`));
  qa.check(/^Latents 0\/\d$/.test(stripLabel), `the strip is labelled (${stripLabel})`);
  qa.clickRegion(`${TEAMS}.detail.latent`, 'the latent strip'); qa.advance(150);
  const panel = `${TEAMS}.latentPanel`;
  qa.check(qa.lua1(`return ${panel}:IsShown()`) === true, 'a click opens the latent panel');
  // #110: the panel leads with putting a token in, and greys the tokens that can't go in.
  qa.check(qa.lua1(`return ${panel}.summary:GetText()`) === 'Click a token to put it in a slot.', 'the panel leads with how a token goes in');
  qa.check(qa.lua1(`return (not ${panel}.tokens[1].icon:IsDesaturated() and ${panel}.tokens[2].icon:IsDesaturated()) and 1 or 0`) === 1,
    'a held token is lit and a missing one greyed');
  // A held killer with one slot free doesn't fit: greyed too, with the reason. A full creature says so on top.
  const fit = qa.lua1(`local p = PuzzlesPeonsDB.profile; local e = p.collection[${uid}]; local n = PP_NS.Latent.slots(e)
    e.latents = {}; for i = 1, n - 1 do e.latents[i] = "latent_rcv" end; p.items.latent_killer_beast = 1
    local f = ${panel}; f:Refresh()
    local k; for _, t in ipairs(f.tokens) do if t.key == "latent_killer_beast" and t:IsShown() then k = t end end
    local out = (k and k.icon:IsDesaturated() and k.reason and "greyed" or "lit") .. "|" .. f.summary:GetText()
    for i = 1, n do e.latents[i] = "latent_rcv" end; f:Refresh(); out = out .. "|" .. f.summary:GetText()
    e.latents = nil; p.items.latent_killer_beast = nil; f:Refresh(); return out`);
  qa.check(fit === 'greyed|Click a token to put it in a slot. Click a filled slot to take its token back.|Every slot is full. Click a filled slot to take its token back.',
    `a held token with no room is greyed, and the summary follows the slots (${fit})`);
  qa.clickRegion(`${panel}.tokens[1]`, 'the Latent HP token'); qa.advance(100);
  qa.check(qa.lua1(`local e = PuzzlesPeonsDB.profile.collection[${uid}]; return e.latents and e.latents[1] == "latent_hp" and PuzzlesPeonsDB.profile.items.latent_hp == 1`) === true,
    'a click on a token puts it in a slot and spends it');
  qa.check(qa.containing('Token added.').length === 1, 'the panel says so');
  qa.clickRegion(`${panel}.tokens[2]`, 'a token the player lacks'); qa.advance(100);
  qa.check(qa.lua1(`return ${panel}.message.text:GetText()`) === 'You have no token of that kind.' && qa.lua1('return PuzzlesPeonsDB.profile.items.latent_atk') == null,
    'a missing token is refused with a reason on the message line (its tooltip says so too)');
  qa.unhover();
  qa.clickRegion(`${panel}.slots[1]`, 'the filled slot'); qa.advance(100);
  qa.check(qa.lua1(`local e = PuzzlesPeonsDB.profile.collection[${uid}]; return e.latents == nil and PuzzlesPeonsDB.profile.items.latent_hp == 2`) === true,
    'a click on a filled slot gives its token back');
  qa.clickRegion(`${panel}.tokens[1]`, 'Latent HP again'); qa.advance(100);
  qa.clickRegion(`${panel}.tokens[4]`, 'Latent Bind Resist'); qa.advance(100);
  qa.clickRegion(`${panel}.done`, 'Done'); qa.advance(100);
  qa.reload(cov); qa.open(); qa.advance(300);
  qa.check(qa.lua1(`local e = PuzzlesPeonsDB.profile.collection[${uid}]; return table.concat(e.latents or {}, ",")`) === 'latent_hp,latent_resist_bind',
    'the two latents survive /reload');

  // --- Candles buy a token (the shop's Upgrades rows).
  qa.lua1('PP_NS.Economy.grant(PuzzlesPeonsDB, "gift", "qa", 4, 1000); PP_NS.UI.Refresh(); return 1');
  toHome(qa);
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.mustClickText('Shop'); qa.advance(200);
  qa.wheel(`${RECRUIT}.shop`, -1, 8);
  qa.check(/Latent HP \| You have 1\. HP \+3%\. \| 2 Candles/.test(shopRowText(qa, 'token_latent_hp')), `the Latent HP row (${shopRowText(qa, 'token_latent_hp')})`);
  qa.check(/each floor has a 10% chance of a latent token/.test(qa.tipOf(`${RECRUIT}.shop.cells[${shopCell(qa, 'token_latent_hp')}].body`)), 'its tooltip says how to get one without Candles');
  qa.unhover();
  shopBuy(qa, 'token_latent_hp'); qa.advance(100);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.items.latent_hp') === 2, 'a purchase adds the token');
  qa.wheel(`${RECRUIT}.shop`, 1, 8);

  // --- Results: dropped tokens share one news line beside the trophy lines.
  showResult(qa, 'r.result = "victory"; r.items = { "fire_essence", "latent_hp", "latent_killer_beast" }');
  qa.check(qa.containing('Latent tokens: Latent HP, Latent Beast Killer').length === 1, 'the results list both tokens on one line');
  qa.check(qa.containing('Cinder Shard').length >= 1 && qa.containing('Trophy: Latent').length === 0, 'the material keeps its own line; no token reads as a trophy');
  checkResultsFit(qa, 'results with tokens');
  qa.leaveResults();
  // A full window (#52's crowded fixture plus two tokens): everything still fits, the material and trophy lines stay, and
  // the token line is the one that gives way when there is no room for it.
  showResult(qa, `r.result = "victory"; r.dungeon = "gnomeregan"; r.hp = 1200; r.firstClear = true; r.xp = 2390; r.gold = 1730
    r.recap.lastHit = nil
    r.items = { "thermaplugg_gyro_core", "frost_essence", "holy_essence", "frost_essence", "latent_hp", "latent_killer_naga" }
    r.medals = { { id = "cleared", name = "Cleared", gold = 300, dungeon = "gnomeregan" }, { id = "swift", name = "Swift", gold = 450, dungeon = "gnomeregan" },
      { id = "restricted", name = "Restricted", gold = 450, dungeon = "gnomeregan" } }
    r.currency = { total = 8, balance = 38, grants = { { source = "firstClear", amount = 3, detail = "gnomeregan" },
      { source = "medal", amount = 1, detail = "gnomeregan:cleared" }, { source = "daily", amount = 2 } } }`);
  checkResultsFit(qa, 'a full result with tokens');
  const fullNews = plain(qa.lua1(`local t = {} for _, l in ipairs(${RES}.news) do if l:IsVisible() then t[#t + 1] = l.text:GetText() end end return table.concat(t, " | ")`));
  // #53: five lines for a four-line box: the trophy line stays, the materials and tokens fold into one line whose
  // tooltip lists them (nothing is dropped).
  qa.check(/Gyro-Core/.test(fullNews) && /Also: 3 materials and 2 latent tokens/.test(fullNews),
    `a full window keeps the trophy and folds the items into one line (${fullNews})`);
  const foldTip = qa.tipOf(`${RES}.news[${qa.lua1(`for i, l in ipairs(${RES}.news) do if l:IsVisible() and l.text:GetText():find("^Also:") then return i end end return 1`)}]`);
  qa.check(/^Also this run/.test(foldTip) && /Material: Rime Pearl x2/.test(foldTip) && /Material: Dawn Crystal/.test(foldTip) && /Latent tokens: Latent HP, Latent Naga Killer/.test(foldTip),
    `the folded line's tooltip lists every material and token (${foldTip})`);
  qa.unhover();
  ctx.info.push(`full result news: ${fullNews}`);
  qa.leaveResults();
  toHome(qa);

  // --- Into a run: the latents ride along; the panel refuses changes mid-run.
  toHome(qa);
  qa.startDungeon('elwynn'); qa.settle();
  qa.check(qa.lua1('return table.concat(PuzzlesPeonsDB.run.team[1].latents or {}, ",")') === 'latent_hp,latent_resist_bind', 'the run snapshot carries the latents');
  const lead = qa.lua1('return PP_NS.Board.LETTER[PuzzlesPeonsDB.run.team[1].attr]');
  const leadAttr = qa.lua1('return PuzzlesPeonsDB.run.team[1].attr');
  qa.lua1(`local r = PuzzlesPeonsDB.run; local e = r.enemies[1]; r.enemies = { e }; r.target = nil
    PP_NS.Screens.battle._sync(false); return 1`);
  awSponge(qa);

  // 1. Two-Pronged Attack: 4 of the leader's colour in a line.
  qa.lua1('local r = PuzzlesPeonsDB.run; r.team[1].awakenings = { "two_pronged" }; return 1');
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 3: lead, 5: lead }));
  qa.drag([5, 4]);
  qa.check(awWaitText(qa, '4 Orbs!'), 'the board calls out 4 Orbs!');
  qa.settle();
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.run; local n = 0 for _, m in ipairs(r.team) do if m.attr == "${leadAttr}" then n = n + 1 end end
    local s = PP_NS.Combat.summarize({ { type = "${leadAttr}", count = 4, shape = "four" } })
    local plan = PP_NS.Combat.planAttacks(r, s); return plan[1].shape == "four" and plan[1].mass == false`) === true,
    'the core plans it as its own single-target attack');

  // 2. Row: a full row of the leader's colour with a Row awakening on a teammate.
  awSponge(qa);
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.team[1].awakenings = nil; r.team[2].awakenings = { "row_${leadAttr}" }; return 1`);
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 3: lead, 5: lead, 6: lead, 10: lead }));
  qa.drag([10, 4]);
  qa.check(awWaitText(qa, 'Row!'), 'the board calls out Row!');
  qa.settle();

  // 3. Void Piercer: a 3x3 box of the leader's colour goes through a damage void.
  awSponge(qa);
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.team[2].awakenings = nil; r.team[1].awakenings = { "void_piercer" }
    r.enemies[1].status.damageVoid = { threshold = 1, turns = 3 }; PP_NS.Screens.battle._sync(false); return 1`);
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 3: lead, 7: lead, 8: lead, 9: lead, 13: lead, 14: lead, 15: lead }));
  const hpBefore = qa.lua1('return PuzzlesPeonsDB.run.enemies[1].hp');
  qa.drag([30, 29]);
  qa.check(awWaitText(qa, 'Void Piercer!'), 'the board calls out Void Piercer!');
  qa.check(awWaitText(qa, 'PIERCE', 4000), 'the hit says PIERCE');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.enemies[1].hp') < hpBefore, 'the box went through the void (the enemy lost HP)');
  qa.lua1('PuzzlesPeonsDB.run.enemies[1].status.damageVoid = nil; return 1');

  // 4. L-Shape Heal: an L of Heal orbs frees a bound card a turn sooner.
  awSponge(qa);
  qa.lua1('local r = PuzzlesPeonsDB.run; r.team[1].awakenings = nil; r.team[3].awakenings = { "l_heal" }; r.team[2].bound = 2; PP_NS.Screens.battle._sync(false); return 1');
  awSetBoard(qa, awBoard(lead, { 1: 'H', 2: 'H', 3: 'H', 7: 'H', 13: 'H' }));
  qa.drag([30, 29]);
  qa.check(awWaitText(qa, 'L Heal!'), 'the board calls out L Heal!');
  qa.check(awWaitText(qa, 'Unbind -1', 5000), 'Unbind -1 over the HP bar');
  qa.settle();
  qa.check(qa.lua1(`return PuzzlesPeonsDB.run.team[2].bound == 0 and ${AW_BS}.vm.team[2].bound == 0`) === true, 'the card is free after one move instead of two');

  // 5. A killer: the enemy is a beast, the leader a Beast Killer.
  awSponge(qa);
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.team[3].awakenings = nil; r.team[1].awakenings = { "killer_beast" }
    r.enemies[1].key = "timber_wolf"; PP_NS.Screens.battle._sync(false); return 1`);
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 4: lead }));
  qa.drag([4, 3]);
  qa.check(awWaitText(qa, 'KILLER', 6000), 'the hit is tagged KILLER');
  qa.settle();

  // 6. Resists: a bind on a member with two Resist Bind, then a poison on a team with five Resist Poison.
  awSponge(qa);
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.team[1].awakenings = nil; r.team[2].awakenings = { "resist_bind", "resist_bind" }
    PP_PROBE.forceIntent(1, "net", 1); r.enemies[1].intent.slot = 2; PP_NS.Screens.battle._sync(false); return 1`);
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 4: lead }));
  qa.drag([4, 3]);
  qa.check(awWaitText(qa, 'Resisted'), 'the card says Resisted');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[2].bound') === 0, 'the member stays free');
  awSponge(qa);
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.team[2].awakenings = { "resist_poison", "resist_poison", "resist_poison", "resist_poison", "resist_poison" }
    PP_PROBE.forceIntent(1, "poison_bite", 1); PP_NS.Screens.battle._sync(false); return 1`);
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 4: lead }));
  qa.drag([4, 3]);
  qa.check(awWaitText(qa, 'Resisted'), 'the team shrugs off the poison');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.poison == nil') === true && qa.exact('Poison 3').length === 0, 'no poison status and no chip');

  // 7. Awoken Bind: the chip, Extend Time off, /reload, a 5+ Heal combo takes a turn off, then a skipped presentation.
  awSponge(qa);
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.team[2].awakenings = { "extend_time" }
    PP_PROBE.forceIntent(1, "awoken_bind", 1); PP_NS.Screens.battle._sync(false); return 1`);
  const mtOn = qa.lua1('return PP_NS.Game.moveTime(PuzzlesPeonsDB)');
  qa.check(qa.containing('awakenings off').length >= 1, 'the intent line says what is coming');
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 4: lead }));
  qa.drag([4, 3]);
  qa.check(awWaitText(qa, 'Awakenings off'), 'Awoken Bind lands with a word over the HP bar');
  qa.settle();
  qa.check(qa.exact('Awakenings off 3').length === 1, 'the debuff chip shows the turns');
  qa.check(qa.lua1(`for _, c in ipairs(${AW_BS}.debuffChips.chips) do if c:IsShown() and c.text:GetText() == "Awakenings off 3" then return c.icon:IsDesaturated() end end return false`) === true,
    'its awakening icon is greyed');
  const mtOff = qa.lua1('return PP_NS.Game.moveTime(PuzzlesPeonsDB)');
  qa.check(mtOff === qa.lua1('return PP_NS.Combat.BASE_MOVE_TIME + PP_NS.Skills.leaderMoveTime(PP_NS.Skills.leaderDefs(PuzzlesPeonsDB.run))') && mtOff < mtOn,
    `Extend Time is off (${mtOn} -> ${mtOff})`);
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.exact('Awakenings off 3').length === 1, 'the chip survives /reload');
  qa.lua1('local r = PuzzlesPeonsDB.run; for _, e in ipairs(r.enemies) do e.cd = 99 end PP_NS.Screens.battle._sync(false); return 1');
  awSetBoard(qa, awBoard(lead, { 1: 'H', 2: 'H', 3: 'H', 4: 'H', 6: 'H' }));
  qa.drag([6, 5]);
  qa.check(awWaitText(qa, 'Awoken Bind -1'), 'a 5-orb Heal combo takes a turn off');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.awokenBind.turns') === 1 && qa.exact('Awakenings off 1').length === 1,
    'one turn for the heal and one for the move: 1 left');
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 4: lead }));
  qa.drag([4, 3]);
  qa.check(awWaitText(qa, 'Awakenings back'), 'it runs out with a word');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.awokenBind == nil') === true && qa.containing('Awakenings off').length === 0, 'the chip is gone');
  qa.lua1(`PP_PROBE.forceIntent(1, "awoken_bind", 1); PP_NS.Screens.battle._sync(false); return 1`);
  awSetBoard(qa, awBoard(lead, { 1: lead, 2: lead, 4: lead }));
  qa.drag([4, 3]);
  qa.clickRegion(`${AW_BS}.skip`, 'skip the presentation'); qa.settle();
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.run; local v = ${AW_BS}.vm; return r.status.awokenBind.turns == v.status.awokenBind.turns`) === true,
    'a skipped presentation ends on the committed Awoken Bind');

  // The latent panel refuses changes during the run.
  qa.lua1(`PP_NS.UI.Show("team", ${uid}); return 1`); qa.advance(200);
  qa.clickRegion(`${TEAMS}.detail.latent`, 'the strip in a run'); qa.advance(150);
  qa.clickRegion(`${TEAMS}.latentPanel.tokens[1]`, 'a token in a run'); qa.advance(100);
  qa.check(qa.lua1(`return table.concat(PuzzlesPeonsDB.profile.collection[${uid}].latents or {}, ",")`) === 'latent_hp,latent_resist_bind', 'nothing changes in a run');
  qa.clickRegion(`${TEAMS}.latentPanel.done`, 'Done'); qa.advance(100);
  qa.checkIdle('awaken2 end', 500);
  qa.harvest('awaken2');
});

// ---------------------------------------------------------------------------------------------------------------
// #9/#37: saved-team sockets and badges, through the real controls.
function chooseAssist(qa,uid) {
  const p='PP_PROBE.screens.team.tactics.picker';
  qa.lua1(`local p=${p}; for i,o in ipairs(PP_NS.UI.Data.assistOptions(p.slot)) do if o.uid==${uid} then p.list:ScrollTo(i-1); break end end; return 1`);
  const cell=qa.lua1(`for i,r in ipairs(${p}.list.cells) do if r.option and r.option.uid==${uid} and r:IsVisible() then return i end end`);
  qa.check(!!cell,'assist candidate is in the scrolled list');
  if(cell) qa.clickRegion(`${p}.list.cells[${cell}].button`,'choose assist');
}
// #110: one Assists button works on the selected team slot: select the slot, then press it.
function openAssist(qa,slot,label) {
  const team='PP_PROBE.screens.team';
  qa.clickRegion(`${team}.slots[${slot}]`,`slot ${slot} for ${label}`);
  qa.clickRegion(`${team}.tactics.assist`,label);
}
function tacticsScenario(ctx,uiScale) {
  const qa=ctx.make({uiScale}); qa.chooseStarter('murloc'); openFeatures(qa);
  const team='PP_PROBE.screens.team',t=team+'.tactics',p=t+'.picker';
  qa.mustClickText('Team');
  qa.check(qa.exact('Assists').length===1 && qa.exact('Assist +').length===0,'one Assists button, not one per card');
  openAssist(qa,1,'empty assist socket');
  qa.check(qa.exact('Choose an assist: slot 1').length>0,'assist picker opens');
  // #53: team members are not listed; with every creature on the team the picker says so instead.
  qa.check(qa.lua1(`return ${p}.list.items and #${p}.list.items or 0`)===0,'team members are not offered as assists');
  qa.check(qa.containing('No creature outside the team can assist yet.').length>0,'the empty picker says why');
  qa.clickRegion(p+'.done','Done');
  qa.check(qa.lua1(`return ${team}.armed`)==null,'assist inspection cancels placement');
  qa.check(qa.lua1(`return ${team}.slots[1].caption:GetText()`)==='Leader','cancel restores the unarmed caption');
  qa.clickRegion(t+'.badge','badge picker'); qa.clickRegion(p+'.list.cells[1].button','locked badge');
  qa.check(qa.containing('Clear Elwynn Forest to unlock.').length>0,'badge unlock explained');
  qa.clickRegion(p+'.done','Done');
  const uids=qa.lua1(`local p=PuzzlesPeonsDB.profile; local a=PP_PROBE.give("kobold_miner",15,2); local b=PP_PROBE.give("riverpaw_mystic",15,1)
    for _,d in ipairs({"elwynn","westfall","deadmines","shadowfang"}) do p.dungeons[d]={unlocked=true,clears=1} end
    p.tutorial.drag=true; return a..","..b`).split(',').map(Number);
  const host=qa.lua1('return PuzzlesPeonsDB.profile.teams[1][1]');
  openAssist(qa,1,'assign first assist'); chooseAssist(qa,uids[0]);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teamConfig[1].assists[1]')===uids[0],'assist committed to slot');
  qa.check(qa.containing('Using Mine Gems from Kobold Miner.').length>0,'detail names inherited skill and source');
  qa.check(qa.lua1(`return ${team}.detail.activeName:GetText()`)==='Active: Mine Gems    Cooldown 5','detail shows skill level plus inherited penalty');
  qa.check(qa.lua1(`return ${team}.detail.skill:GetText()`).includes('cd 7->5'),'skill-level comparison includes inheritance penalty');
  qa.hoverRegion(team+'.slots[1]');
  qa.check(tipFull(qa).includes('Active: Mine Gems  Cooldown 5'),'team card tooltip uses inherited cooldown');
  qa.check(qa.tip().includes('Using Mine Gems from Kobold Miner.'),'team card tooltip names the source'); qa.unhover();
  // #110: the picker row shows the skill's effect, the line the Team detail's active shows; no hover needed.
  openAssist(qa,2,'assign second assist');
  const effect=qa.lua1(`for _,r in ipairs(${p}.list.cells) do if r:IsVisible() and r.option and r.option.uid==${uids[1]} then return r.effect:GetText() end end`);
  qa.check(!!effect && effect===qa.lua1(`local e=PuzzlesPeonsDB.profile.collection[${uids[1]}]; return PP_NS.UI.Data.active(PP_NS.Creatures[e.key].active,e.skill).text`),`an assist row shows its skill's effect (${effect})`);
  const worst=qa.lua1(`local r; for _,c in ipairs(${p}.list.cells) do if c:IsVisible() then r=c; break end end
    local worst,key=0,""
    for k,def in pairs(PP_NS.Creatures) do local a=def.active and PP_NS.UI.Data.active(def.active,1)
      if a and a.text then r.effect:SetText(a.text); local h=PP_NS.Widgets.TextHeight(r.effect); if h>worst then worst,key=h,k end end end
    ${p}:Refresh(); return worst..":"..key`);
  qa.note(`longest assist effect: ${worst}`);
  qa.check(Number(worst.split(':')[0])<=26,`every active's effect fits the row's two lines (${worst})`);
  chooseAssist(qa,uids[1]);
  qa.check(qa.lua1(`return ${t}.marks[1]:IsShown() and 1 or 0`)===1 && qa.lua1(`return ${t}.assist.slot==nil and ${t}.slot or 0`)===2,'the other slot with an assist shows its icon under the card');
  qa.check(qa.lua1('return PP_NS.Game.restrictedCheck(PuzzlesPeonsDB,"deadmines").met')===false,'healing equipped skill breaks no-healers');
  qa.lua1(`PP_NS.UI.Show("team",${uids[0]}); return 1`);
  qa.check(qa.exact('Assisting').length>0,'assisting creature is marked and cannot join');
  qa.clickRegion(team+'.detail.addRemove','try adding assist body');
  qa.check(qa.containing('Remove its assist assignment').length>0,'locked membership explained');
  qa.lua1(`PP_NS.UI.Show("team",${host}); return 1`);
  // The tab's letter is the badge name's first letter (#53): Surveyor's, Mender's, Defender's, Vanguard's.
  for(const [i,key,mark] of [[1,'steady_hands','S'],[2,'field_medic','M'],[3,'stalwart_guard','D'],[4,'quick_start','V']]) {
    qa.clickRegion(t+'.badge','choose badge'); qa.clickRegion(`${p}.list.cells[${i}].button`,key);
    qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teamConfig[1].badge')===key,key+' saved');
    qa.check(qa.lua1(`return ${team}.tabs:TabOf(1).label:GetText()`)==='1'+mark,key+' marked on tab');
    qa.check(qa.lua1(`return ${t}.badge.label:GetText()`)===qa.lua1(`return PP_NS.TeamBadges.${key}.name`),key+' is named on the Team button');
  }
  qa.clickRegion(team+'.tabs:TabOf(2)','copy into Team 2');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.activeTeam')===2,'copied team selected');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teamConfig[2].assists[1]')===uids[0],'copy carries assist');
  openAssist(qa,1,'remove assist in copy'); qa.clickRegion(p+'.remove','Remove assist');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teamConfig[1].assists[1]')===uids[0],'original assist preserved');
  qa.clickRegion(t+'.badge','clear copied badge'); qa.clickRegion(p+'.remove','No badge');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teamConfig[2].badge')==null,'badge can be removed');
  qa.clickRegion(team+'.tabs:TabOf(1)','switch back');
  qa.reload(cov); qa.open(); qa.mustClickText('Team');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.teamConfig[1].badge')==='quick_start','choices survive reload');
  openAssist(qa,1,'reopen inherited choice'); chooseAssist(qa,uids[0]);
  qa.lua1('PP_NS.UI.Show("home"); return 1'); qa.startDungeon('elwynn');
  const S='PP_NS.Screens.battle._state()';
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].active')==='mine_gems','run snapshots inherited active');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].cdMax')===5,'run snapshots penalty');
  // The inherited skill's start charge, the team's Skill Boost awakenings (#5) and the badge's one more turn.
  const wantCd = qa.lua1(`local t = PuzzlesPeonsDB.run.team; local boost = PP_NS.Awaken.skillBoost(PP_NS.Awaken.teamCounts(t))
    return math.max(1, PP_NS.Run.startCd(t[1].cdMax) - boost - 1)`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].cd')===wantCd,`badge starts inherited active one turn closer (want ${wantCd})`);
  qa.hoverRegion(S+'.cards[1]'); qa.check(qa.tip().includes('Using Mine Gems from Kobold Miner.'),'battle tooltip names assist'); qa.unhover();
  qa.lua1(`local r=PuzzlesPeonsDB.run; r.team[1].cd=0; r.enemies[1].hp=1000000; r.enemies[1].maxHp=1000000
    r.enemies[1].cd=50; r.enemies[1].intent=PP_NS.Combat.makeIntent(r,r.enemies[1],PP_NS.RNG.new(937)); PP_NS.Screens.battle._sync(false); return 1`);
  const n=qa.coverage().pres['active:spawn']||0;
  qa.clickRegion(S+'.cards[1]','use inherited active'); qa.settle();
  qa.check((qa.coverage().pres['active:spawn']||0)>n,'inherited spawn effect presented');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].cd')===5,'inherited active resets its full cooldown');
  qa.lua1('PuzzlesPeonsDB.run.team[1].cd=0; PP_NS.Screens.battle._sync(false); return 1');
  qa.clickRegion(S+'.cards[1]','skip inherited active'); qa.lua1('PP_NS.Screens.battle._skip(); return 1'); qa.settle();
  qa.check(viewBoard(qa)===modelBoard(qa),'skipped inherited active ends at committed board');
  qa.reload(cov); qa.open(); qa.check(viewBoard(qa)===modelBoard(qa),'reload retains inherited skill result');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].assist.uid')===uids[0],'reload retains assist snapshot');
  qa.lua1(`PP_NS.UI.Show("team",${host}); return 1`);
  openAssist(qa,1,'assist locked in run');
  qa.check(qa.containing("You can't change the team during a run.").length>0,'assist run lock explained');
  qa.clickRegion(t+'.badge','badge in run'); qa.clickRegion(p+'.list.cells[1].button','locked badge in run');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.badge')==='quick_start','run badge remains unchanged');
  qa.clickRegion(p+'.done','Done'); qa.harvest('tactics');
}
scenario('tactics','assists, badge unlocks, saved teams, inherited skill and reload',ctx=>tacticsScenario(ctx,1));
scenario('tacticsSmall','assist sockets and pickers at minimum window scale',ctx=>tacticsScenario(ctx,0.64));

// #52 Core rules: covered line refusal, clearing flood clocks, plus materials and source ownership.
scenario('integrationCore','integration rule regressions through real battle and Team controls',ctx=>{
  const qa=ctx.make(); qa.chooseStarter('murloc');
  const S='PP_NS.Screens.battle._state()',team='PP_PROBE.screens.team';
  setupTeam(qa,['rime_elemental','earth_elemental'],20);
  qa.startDungeon('elwynn');
  qa.lua1(`local r=PuzzlesPeonsDB.run; r.team[1].cd=0
    PP_NS.Board.flood(r.board,PP_NS.Board.lineCells(r.board,"col",1),2)
    PP_NS.Screens.battle._sync(false); return 1`);
  const rng=qa.lua1('return PuzzlesPeonsDB.run.rng');
  qa.clickRegion(S+'.cards[1]','covered Icebound Wall'); qa.advance(150);
  qa.check(qa.lua1('local _,why=PP_NS.Skills.canUse(PuzzlesPeonsDB.run,1); return PP_NS.UI.Data.reason(why)')==='That line is covered by water or rubble.','covered line reason is available to the presentation hook');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].cd')===0,'refusal keeps the active ready');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.rng')===rng,'refusal leaves RNG untouched');
  qa.lua1('PuzzlesPeonsDB.run.board.fx[1]=nil; PP_NS.Screens.battle._sync(false); return 1');
  qa.clickRegion(S+'.cards[1]','partially exposed Icebound Wall'); qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].cd')>0,'one dry cell permits the active');
  qa.check(viewBoard(qa)===modelBoard(qa),'line presentation matches committed board');
  // Forced one-hit floor and a quiet Nature match: the clearing turn must expire the water.
  qa.lua1(`local r=PuzzlesPeonsDB.run
    r.board=PP_NS.Board.fromRows({"INLDIN","LDINLD","NLDINL","DINLDI","NNHNFL"})
    PP_NS.Board.flood(r.board,{1},1)
    for i,e in ipairs(r.enemies) do e.hp=i==1 and 1 or 0; if i>1 then e.dead=true end end
    PP_NS.Screens.battle._sync(false); return 1`);
  exactDrag(qa,[28,27],'clearing flood');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.floor')===2,'forced floor is cleared');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.board.fx')==null,'water expires on clearing move');
  qa.check(viewBoard(qa)===modelBoard(qa),'clearing tick presentation matches core');
  abandonRun(qa); qa.leaveResults();
  const uid=qa.lua1('local p=PuzzlesPeonsDB.profile; p.gold=10000; p.items={fire_essence=4}; return p.teams[1][1]');
  qa.lua1(`PP_NS.UI.Show("team",${uid}); return 1`); qa.clickRegion(team+'.upgrades','upgrade host');
  qa.clickRegion(team+'.upgradePanel.rows[1].button','spend any-colour material');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.items.fire_essence')===3,'other-colour stock is consumed');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${uid}].plus.hp`)===1,'point committed');
  qa.clickRegion(team+'.upgradePanel.done','Done');
  // Core flag and shared text are the handoff for the presentation agent's continue line.
  qa.lua1(`local p=PuzzlesPeonsDB.profile; p.teams[p.activeTeam]={${uid}}; p.collection[${uid}].level=15
    assert(PP_NS.Game.startRun(PuzzlesPeonsDB,"shadowfang",52)); return 1`);
  qa.check(qa.lua1('return PP_NS.Game.continueInfo(PuzzlesPeonsDB).underleveled')===true,'underlevelled offer flag uses run snapshot');
  qa.check(qa.lua1('return PP_NS.UI.Data.continueWarning()')==='Low team level: a continue may not be enough.','continue warning text is available to the view');
  qa.lua1(`local r=PuzzlesPeonsDB.run
    PP_NS.Skills.applyEffects(r,{{kind="attributeChange",attr="fire",turns=2}},PP_NS.RNG.new(52),r.team[1])
    PP_NS.Economy.grant(PuzzlesPeonsDB,"gift","core52",20,1795017600)
    r.hp=0; r.downed=true; PP_NS.UI.Show("battle"); return 1`);
  qa.answerContinue('continue');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].attr')==='fire','continue keeps the active colour');
  qa.reload(cov); qa.open();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.team[1].attributeChange.source')==='active','source marker survives reload');
  qa.harvest('integration core');
});

// #52 Presentation and text: what the integration review asked the screens to say. Every check reads the real
// widgets; Lua sets up the profile, a results fixture or a battle state (each says so).
const review52Fmt = (n) => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
function review52Scenario(ctx, uiScale) {
  const qa = ctx.make({ seed: 5252, uiScale });
  const at = `scale ${uiScale}`;
  // A one-line text shows in full (wholeText is for wrapped blocks).
  const notCut = (expr) => qa.lua1(`local fs = ${expr}; return fs:IsVisible() and not fs:IsTruncated()`) === true;
  qa.chooseStarter('kobold'); openFeatures(qa);
  setupTeam(qa, ['mekgineer_thermaplugg', 'gnome_jewelcrafter', 'twilight_flamecaller', 'kobold_gemcutter', 'master_tinker'], 20, `
    for _, k in ipairs({ "timber_wolf", "hogger", "black_whelp", "murloc_tidehunter" }) do PP_PROBE.give(k, 20) end
    for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k].clears = 2; p.medals[k] = { cleared = true } end
    p.dungeons.proving_grounds.clears = 0; p.medals.proving_grounds = nil
    p.gold = 123456
    for _, k in ipairs({ "helperHint", "active", "bind", "comboShield", "absorb", "blight", "target", "enhanced", "flood", "locks" }) do p.tutorial[k] = true end
    PP_NS.Economy.grant(PuzzlesPeonsDB, "gift", "review52", 30, 1795017600); PP_NS.Economy.markSeen(PuzzlesPeonsDB, 999)`);
  toHome(qa);

  // ---- Item 9: no material yet, so the tooltips stay as they were; with materials both list all five.
  qa.check(!/Materials:/.test(qa.tipOf(`${HOME}.gold`)), `${at}: without a material the gold tooltip has no materials line`);
  qa.lua1(`local it = PuzzlesPeonsDB.profile.items; it.fire_essence, it.frost_essence, it.nature_essence, it.shadow_essence = 23, 4, 1038, 112
    PP_NS.UI.Refresh(); return 1`);
  qa.unhover();
  const five = /Materials: Cinder Shard 23, Rime Pearl 4, Wildheart Seed 1038, Dawn Crystal 0, Grave Dust 112/;
  qa.check(five.test(qa.tipOf(`${HOME}.gold`)), `${at}: the gold tooltip lists the five materials (${qa.tip()})`);
  tipInside(qa, `${at}, gold tooltip`);
  qa.check(five.test(qa.tipOf('PuzzlesPeonsFrame.candles')), `${at}: so does the Candle tooltip (${qa.tip().slice(0, 80)})`);
  tipInside(qa, `${at}, Candle tooltip`);
  qa.check(/or in the shop, and Commendations at the Quartermaster/.test(qa.tipOf('PuzzlesPeonsFrame.nav.buttons.recruit')), `${at}: the Recruit button's tooltip names the shop and the Quartermaster (#82) (${qa.tip()})`);
  qa.unhover();

  // ---- Item 14: the Proving Grounds card. The numbers come from content, never from this file.
  const ranks = qa.lua1('local t = {} for _, r in ipairs(PP_NS.Dungeons.proving_grounds.ranked.ranks) do t[#t + 1] = r.id .. "=" .. r.min end return table.concat(t, ",")')
    .split(',').map((s) => s.split('='));
  const [topId, topMin] = ranks[0];
  const cardState = () => plain(qa.lua1(`return ${HOME}.list.cells[${qa.homeCell('proving_grounds')}].state:GetText()`));
  qa.check(cardState() === `Scored: grade ${topId} from ${review52Fmt(topMin)} points`, `${at}: before a scored win the card says what the top rank takes (${cardState()})`);
  const cardTip = qa.tipOf(`${HOME}.list.cells[${qa.homeCell('proving_grounds')}]`);
  qa.check(cardTip.includes(`Grades: ${topId} at ${review52Fmt(topMin)} points`) && /A new best score pays 1 Candle, once a week\./.test(cardTip),
    `${at}: its tooltip lists the thresholds and the weekly Candle (${cardTip.slice(0, 200)})`);
  tipInside(qa, `${at}, Proving Grounds tooltip`);
  qa.unhover();
  const [secondId, secondMin] = ranks[1];
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.dungeons.proving_grounds.clears = 2; p.medals.proving_grounds = { cleared = true }
    p.ranked = { proving_grounds = { best = ${Number(secondMin) + 93}, bestRank = "${secondId}", claimed = { ["${secondId}"] = true } } }
    PP_NS.UI.Refresh(); return 1`);
  toHome(qa);
  qa.check(new RegExp(`^Best grade ${secondId}: ${review52Fmt(Number(secondMin) + 93)}( points)? +${topId} from ${review52Fmt(topMin)}$`).test(cardState()),
    `${at}: with a best rank the card names the next one (${cardState()})`);
  qa.check(notCut(`${HOME}.list.cells[${qa.homeCell('proving_grounds')}].state`), `${at}: and the line is not cut off`);
  qa.lua1(`PuzzlesPeonsDB.profile.ranked.proving_grounds.bestRank = "${topId}"; PP_NS.UI.Refresh(); return 1`);
  toHome(qa);
  qa.check(!/ from /.test(cardState()), `${at}: at the top rank there is no next rank (${cardState()})`);

  // ---- Items 6, 9 and 19: Results (fixtures in the core's shape).
  showResult(qa, `r.result = "victory"; r.dungeon = "gnomeregan"; r.hp = 1200; r.firstClear = true; r.xp = 2390; r.gold = 1730
    r.recap.lastHit = nil
    r.items = { "thermaplugg_gyro_core", "frost_essence", "holy_essence", "frost_essence" }
    r.medals = { { id = "cleared", name = "Cleared", gold = 300, dungeon = "gnomeregan" }, { id = "swift", name = "Swift", gold = 450, dungeon = "gnomeregan" },
      { id = "restricted", name = "Restricted", gold = 450, dungeon = "gnomeregan" } }
    r.currency = { total = 8, balance = 38, grants = { { source = "firstClear", amount = 3, detail = "gnomeregan" },
      { source = "medal", amount = 1, detail = "gnomeregan:cleared" }, { source = "medal", amount = 1, detail = "gnomeregan:swift" },
      { source = "medal", amount = 1, detail = "gnomeregan:restricted" }, { source = "daily", amount = 2 } } }`);
  const candleLine = () => plain(qa.lua1(`return ${RES}.candlesBox:IsVisible() and ${RES}.candlesBox.text:GetText() or ""`));
  qa.check(/^\+8 Candles:  first clear 3, .*first win( today)? 2$/.test(candleLine()), `${at}: Results has the Candles line with its sources (${candleLine()})`);
  qa.check(notCut(`${RES}.candlesBox.text`), `${at}: and it is not cut off`);
  const candleTip = qa.tipOf(`${RES}.candlesBox`);
  qa.check(/\+3  First clear: Gnomeregan/.test(candleTip) && /\+1  Swift medal: Gnomeregan/.test(candleTip) && /\+2  First win of the day/.test(candleTip),
    `${at}: its tooltip lists every grant (${candleTip})`);
  tipInside(qa, `${at}, Candles tooltip`);
  qa.unhover();
  const news = plain(qa.lua1(`local t = {} for _, l in ipairs(${RES}.news) do if l:IsVisible() then t[#t + 1] = l.text:GetText() end end return table.concat(t, " | ")`));
  // #53: with the trophy, the first-clear and the Heroic lines the three material lines do not fit: they fold into
  // "Also: 3 materials" and the tooltip names them, the same one once with its count.
  qa.check(/Also: 3 materials/.test(news) && !/Trophy: (Rime Pearl|Dawn Crystal)/.test(news),
    `${at}: materials fold into one line, named as materials (${news})`);
  const foldTip = qa.tipOf(`${RES}.news[${qa.lua1(`for i, l in ipairs(${RES}.news) do if l:IsVisible() and l.text:GetText():find("^Also:") then return i end end return 1`)}]`);
  qa.check(/Material: Rime Pearl x2/.test(foldTip) && /Material: Dawn Crystal/.test(foldTip), `${at}: the fold's tooltip names the same material once with its count (${foldTip})`);
  qa.unhover();
  qa.check(/Gyro-Core/.test(news) && !/Material: Thermaplugg/.test(news), `${at}: a first clear's trophy is still a trophy (${news})`);
  const chips = plain(qa.lua1(`local t = {} for _, c in ipairs(${RES}.medals) do if c:IsVisible() then t[#t + 1] = c.text:GetText() end end return table.concat(t, " | ")`));
  qa.check(/Cleared\s+\+300/.test(chips) && /Swift\s+\+450/.test(chips) && /Restricted\s+\+450/.test(chips), `${at}: three medal chips all keep their gold (${chips})`);
  const chipEnd = qa.lua1(`local c = ${RES}.medals[3]; return c:GetRight() <= ${RES}.medalsBox:GetRight() + 0.5`);
  qa.check(chipEnd === true, `${at}: and the third chip ends inside the row`);
  checkResultsFit(qa, `${at}, a first clear with Candles`);
  qa.hoverSweep();
  // A result too full for the line: it folds into the totals row and keeps its tooltip (the medal lines keep theirs).
  showResult(qa, `r.result = "victory"; r.dungeon = "elwynn"; r.floor = 4; r.floors = 4; r.hp = 900; r.recap.lastHit = nil
    r.recruits = { { key = "timber_wolf", duplicate = false, skill = 0 }, { key = "kobold_miner", duplicate = false, skill = 0 },
      { key = "murloc_forager", duplicate = false, skill = 0 }, { key = "young_forest_bear", duplicate = false, skill = 0 } }
    r.items = { "fire_essence", "shadow_essence" }
    r.medals = { { id = "cleared", name = "Cleared", gold = 50, dungeon = "elwynn" } }
    r.medalsMissed = { { id = "swift", name = "Swift", need = 10, got = 14, met = false, desc = "Win in 10 turns or fewer" },
      { id = "restricted", name = "Restricted", need = "No Fire creatures", got = { "Kobold Geomancer" }, met = false, desc = "No Fire creatures" } }
    r.camp = { xp = 60, count = 3, levelUps = { { key = "hogger", from = 3, level = 4 } } }
    r.supplies = { used = { "frost_oil" }, returned = { "minor_healing_potion" } }
    r.currency = { total = 6, balance = 36, grants = { { source = "firstClear", amount = 3, detail = "elwynn" },
      { source = "medal", amount = 1, detail = "elwynn:cleared" }, { source = "daily", amount = 2 } } }`);
  const folded = qa.lua1(`return ${RES}.layout.candlesFolded`);
  qa.check(folded === true && candleLine() === '' && qa.lua1(`return ${RES}.candlesMini:IsVisible() and ${RES}.candlesMini.text:GetText()`) === '+6',
    `${at}: a full result folds the Candles into the totals row (folded ${folded}, brief ${qa.lua1(`return ${RES}.layout.brief`)})`);
  qa.check(/\+3  First clear: Elwynn Forest/.test(qa.tipOf(`${RES}.candlesMini`)), `${at}: and it keeps the tooltip (${qa.tip()})`);
  qa.unhover();
  const miniClear = qa.lua1(`local m, g, x = ${RES}.candlesMini.text, ${RES}.goldText, ${RES}.xpIcon; return m:GetLeft() >= g:GetRight() and ${RES}.candlesMini.icon:GetRight() <= x:GetLeft()`);
  qa.check(miniClear === true, `${at}: it sits between the gold and the XP without touching either`);
  checkResultsFit(qa, `${at}, a full result`);
  // No Candles: no line. A continued ranked run: the core's parts line, whole.
  showResult(qa, `r.result = "victory"; r.dungeon = "proving_grounds"; r.floor = 5; r.floors = 5; r.hp = 2000; r.continues = 1; r.recap.lastHit = nil
    r.ranked = { rank = "B", score = 1293, parts = { speed = 320, combos = 640, damage = 333, hp = 0, continued = true }, best = false, bestScore = 1693, gold = 0, firstRank = false }`);
  qa.check(candleLine() === '', `${at}: a result that paid no Candles has no Candles line`);
  const parts = plain(qa.lua1(`return ${RES}.rankedBox.parts:GetText()`));
  qa.check(/HP left 0 \(continued\)$/.test(parts) && notCut(`${RES}.rankedBox.parts`), `${at}: a continued run's parts line says so, whole (${parts})`);
  checkResultsFit(qa, `${at}, a continued ranked run`);
  qa.lua1('PuzzlesPeonsDB.lastResult = nil; PP_NS.UI.Show("home"); return 1');
  qa.advance(200);

  // ---- Items 9 and 12 and the plus cap: Team. An evolved form's Evolve tooltip; the Upgrades panel.
  const hogger = qa.lua1(`local p = PuzzlesPeonsDB.profile; p.gold = 123456
    local wolf = PP_NS.Profile.findByKey(p, "timber_wolf"); assert(PP_NS.Game.evolve(PuzzlesPeonsDB, wolf.uid, "winter_wolf"))
    local hog = PP_NS.Profile.findByKey(p, "hogger"); assert(PP_NS.Game.evolve(PuzzlesPeonsDB, hog.uid))
    return hog.uid`);
  qa.lua1(`PP_NS.UI.Show("team", ${hogger}); return 1`);
  qa.advance(200);
  // #110: an evolved form has no Evolve button at all (it only ever said "no further form").
  const evo = qa.lua1(`local d = ${TEAMS}.detail; return (d.evolve:IsShown() and "shown" or "hidden") .. "|" .. tostring(d.evolveLine:GetText() or "")`);
  qa.check(evo === 'hidden|', `${at}: an evolved form shows no Evolve button (${evo})`);
  qa.clickRegion(`${TEAMS}.upgrades`, 'Upgrades');
  qa.advance(150);
  const panel = `${TEAMS}.upgradePanel`;
  const material = plain(qa.lua1(`return ${panel}.material:GetText()`));
  // #80: the Feats this set-up earns pay Cinder Shards (the leader's colour), so the Fire count is read from the bag.
  const fireHeld = qa.lua1('return PuzzlesPeonsDB.profile.items.fire_essence or 0');
  qa.check(new RegExp(`${fireHeld}\\s+4\\s+1036\\s+0\\s+112$`).test(material.replace(/\n/g, ' ')), `${at}: the Upgrades panel shows all five material counts (${material.replace(/\n/g, ' / ')})`);
  const cap = qa.lua1('return PP_NS.Progression.PLUS_MAX');
  const row = plain(qa.lua1(`return ${panel}.rows[1].label:GetText() .. " ; " .. ${panel}.rows[1].cost:GetText() .. " ; " .. ${panel}.limitCost:GetText()`));
  qa.check(row.includes(`HP 0 / ${cap} `) && /1 Wildheart Seed \+ 50 gold/.test(row) && !/essence/i.test(row + material),
    `${at}: a plus row shows the core's cap and the material the next point takes, and nothing says "essence" (${row.replace(/\n/g, ' / ')})`);
  qa.check(/any colour/.test(qa.tipOf(`${panel}.rows[1].button`)), `${at}: the Add point tooltip says any colour counts (${qa.tip()})`);
  qa.unhover();
  qa.hoverSweep();
  qa.clickRegion(`${panel}.done`, 'Done');

  // ---- Item 10: the Book. The branch not taken, and a seen form that says how to reach it.
  qa.mustClickText('Book');
  qa.advance(200);
  const select = (key) => { qa.lua1(`${BOOK}:Select("${key}"); ${BOOK}:ShowSelected(); return 1`); qa.advance(100); };
  select('timber_wolf_ascended');
  qa.check(detailText(qa, 'owned') === 'Branch not taken. Yours became Winter Wolf.' && detailText(qa, 'activeName') !== '' && detailText(qa, 'stats1') !== '',
    `${at}: the form not taken reads as a branch, with its page filled in (${detailText(qa, 'owned')})`);
  qa.check(notCut(`${BOOK}.detail.owned`), `${at}: the branch line is not cut off`);
  const counts = qa.lua1('local c = PP_NS.Book.counts(PuzzlesPeonsDB.profile); return c.owned .. "/" .. c.total .. "/" .. c.seen').split('/');
  qa.check(bookCount(qa) === countText(counts[0], counts[1], counts[2]), `${at}: the header count includes it (${bookCount(qa)})`);
  qa.check(qa.lua1('local p = PuzzlesPeonsDB.profile; return PP_NS.Book.state(p, "timber_wolf_ascended") .. "," .. PP_NS.Book.state(p, "winter_wolf")') === 'branch,owned', `${at}: one form owned, the other a branch`);
  select('murloc_tidecaller');
  qa.check(detailText(qa, 'note') === 'Evolve Murloc Tidehunter to see its stats, skills and story.', `${at}: a seen form says to evolve its base (${detailText(qa, 'note')})`);
  select('hogger_ascended');
  qa.check(detailText(qa, 'leaderName') === 'Leader skill: Dread of Elwynn' && detailText(qa, 'activeName').startsWith('Active: Dread Maul'),
    `${at}: a form's skills have their own names (${detailText(qa, 'leaderName')})`);
  qa.hoverSweep();

  // ---- The draw pool: a copy of a creature at full skill pays a material now.
  qa.lua1(`local e = PP_NS.Profile.lineEntry(PuzzlesPeonsDB.profile, "hogger"); e.skill = PP_NS.Progression.skillCap(e.key); return 1`);
  const drawTip = qa.lua1(`for _, r in ipairs(PP_NS.UI.Data.drawInfo().rows) do if r.key == "hogger" then return r.tip end end return ""`);
  qa.check(drawTip === 'You own it at full skill. Another copy from a draw pays 1 Wildheart Seed.', `${at}: the pool row of a full-skill creature (${drawTip})`);
  qa.mustClickText('Recruit');
  qa.advance(200);
  qa.check(/or pays a material at full skill/.test(plain(qa.lua1(`return ${RECRUIT}.pool.note:GetText()`))), `${at}: the pool panel says so too`);
  qa.hoverSweep();

  // ---- Battle. Heroic Westfall's last floor with the team effects set (forced: natural play needs three dungeons).
  toHome(qa);
  const wf = qa.homeCell('westfall');
  qa.clickRegion(`${HOME}.list.cells[${wf}].mode.halves[2]`, 'Heroic');
  qa.advance(100);
  qa.clickRegion(`${HOME}.list.cells[${qa.homeCell('westfall')}].start`, 'Start');
  qa.advance(1500);
  qa.settle();
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.heroic == true and r.dungeon == "westfall"') === true, `${at}: a Heroic Westfall run started`);
  qa.lua1(`local ns = PP_NS; local run = PuzzlesPeonsDB.run; local B = ns.Board
    run.floor = 5; ns.Run.spawnFloor(run, ns.RNG.new(3), {}, false)
    run.board = B.fromRows({ "FLLDNH", "IFNDHN", "LDIFND", "HNDLIF", "DHFNLI" })
    B.flood(run.board, B.bottomRows(run.board, 1), 2)
    B.lock(run.board, { 26 })
    run.status = { buffs = {}, veil = { mult = 0.5, turns = 2 }, atkDown = { reduce = 0.25, turns = 2 }, rcvDown = { reduce = 0.25, turns = 1 } }
    ns.Combat.swapLeader(run, 3); run.status.leaderSwap = { slot = 3, turns = 2 }
    ns.Combat.attributeChange(run, { 1, 2, 3, 4, 5 }, "shadow", 1)
    for _, m in ipairs(run.team) do if m.attributeChange then m.attributeChange.source = "enemy" end end
    run.enemies[1].status = { damageAbsorb = { threshold = 3000, turns = 2 }, absorb = { attr = "fire", turns = 2 } }
    run.enemies[1].intent = ns.Combat.makeIntent(run, run.enemies[1], ns.RNG.new(11))
    ns.Screens.battle._sync(true); return 1`);
  qa.advance(300);
  // Item 16: the plate.
  const plate = qa.lua1(`local p = ${BS}.slots[1].rulePlates.damageAbsorb; return p:IsVisible() and p.line1:GetText() or ""`);
  qa.check(plate === 'Heals from hits of 3,000+' && notCut(`${BS}.slots[1].rulePlates.damageAbsorb.line1`), `${at}: the threshold absorb plate (${plate})`);
  qa.check(qa.lua1(`local s = ${BS}.slots[1]; return s.absorbPlate:IsVisible() and s.absorbPlate.line1:GetText()`) === 'Absorbs Fire', `${at}: beside "Absorbs Fire", which keeps its wording`);
  qa.check(/Heals from hits of 3,000\+ \(2 turns\)/.test(qa.tipOf(`${BS}.slots[1]`)), `${at}: the enemy's tooltip agrees (${qa.tip().slice(0, 160)})`);
  // Item 18: each cut has its own chip icon; Scramble and the changed colour have chips.
  const chipList = qa.lua1(`local t = {} for _, c in ipairs(${BS}.debuffChips.chips) do if c:IsVisible() then t[#t + 1] = tostring(c.icon:GetTexture()):lower() end end return table.concat(t, ";")`).split(';');
  qa.check(chipList.length === 5 && new Set(chipList).size === 5, `${at}: Weaken, Wither, the Veil, Scramble and the changed colour each have their own chip icon (${chipList.map((s) => s.split(/[\\/]/).pop()).join(', ')})`);
  // Skill Drain (forced here, after the five: a sixth chip would fold the last one into "+1").
  qa.lua1(`local run = PuzzlesPeonsDB.run; run.team[2].cd = run.team[2].cdMax + 2; PP_NS.Screens.battle._sync(true); return 1`);
  qa.advance(200);
  const delayChip = qa.lua1(`for _, c in ipairs(${BS}.debuffChips.chips) do if c:IsVisible() and tostring(c.icon:GetTexture()):lower():find("pocketwatch", 1, true) then return c.text:GetText() end end return ""`);
  qa.check(/\+2$/.test(delayChip), `${at}: a delayed skill adds its own chip (${delayChip})`);
  const hpTip = qa.tipOf(`${BS}.debuffChips.frame`) || qa.tip();
  // Item 3: the cards say what was done to them.
  const tip = (slot) => qa.tipOf(`${BS}.cards[${slot}]`);
  qa.check(/Leading for 2 more turns: an enemy swapped your leader\./.test(tip(1)), `${at}: the swapped-in leader's tooltip (${qa.tip().slice(-150)})`);
  qa.check(/Your leader, swapped out for 2 more turns\./.test(tip(3)), `${at}: the real leader's tooltip (${qa.tip().slice(-150)})`);
  qa.check(/Delayed: an enemy pushed this skill 2 turns past its cooldown\./.test(tip(2)) && /Attacks as Shadow for 1 more turn\. Its own colour is Holy\./.test(qa.tip()),
    `${at}: a delayed skill and a changed colour (${qa.tip().slice(-220)})`);
  tipInside(qa, `${at}, card tooltip`);
  qa.unhover();
  const cdColor = qa.lua1(`local r, g = ${BS}.cards[2].cd:GetTextColor(); return r > 0.9 and g < 0.6`);
  qa.check(cdColor === true, `${at}: the delayed cooldown counts down in red`);
  // Item 17: the flood counter is in the lower left, the padlock keeps the lower right.
  qa.check(qa.lua1(`return (select(1, ${BS}.view.water[26].count:GetPoint()))`) === 'BOTTOMLEFT', `${at}: the flood counter sits lower left`);
  // The core's refusal: Gem Seam while the whole bottom row is under water.
  const gem = qa.lua1('for i, m in ipairs(PuzzlesPeonsDB.run.team) do if m.key == "kobold_gemcutter" then m.cd = 0; return i end end return 0');
  qa.lua1('PP_NS.Screens.battle._sync(true); return 1');
  qa.clickRegion(`${BS}.cards[${gem}]`, 'Gem Seam on a flooded row');
  qa.advance(100);
  qa.check(qa.lua1(`local b = ${BS}.refusalBox; return b ~= nil and b:IsVisible() and b.label:GetText()`) === 'That line is covered by water or rubble.', `${at}: a covered line is refused over the card`);
  qa.advance(2000);
  // Item 3: a one-time hint waits while an enemy label plays in the band over the models (forced label and intent).
  qa.lua1(`local run = PuzzlesPeonsDB.run
    run.status = { buffs = {} }; run.board.fx = nil
    for _, m in ipairs(run.team) do if m.attributeChange then m.attr, m.attributeChange = m.attributeChange.original, nil end end
    run.enemies[1].status = {}
    PuzzlesPeonsDB.profile.tutorial.poisonOrbs = nil
    PP_PROBE.forceIntent(1, "poison_flask", 2)
    PP_NS.BattleUI.enemyCallout(1, "Damage Void", { size = 13, hold = 0.6 })
    PP_NS.Screens.battle._sync(false); return 1`);
  qa.advance(50);
  qa.check(qa.lua1(`local S = ${BS}; return S.hintKey == nil and S.hintWaiting == true and not S.hint:IsShown()`) === true, `${at}: the Poison hint waits while "Damage Void" plays`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.poisonOrbs') == null, `${at}: and its flag is not spent yet`);
  // Leaving through Menu while it waits finishes every tween: the hint must not spend its flag unseen.
  qa.mustClickText('Menu');
  qa.advance(300);
  qa.check(qa.screen() !== 'battle' && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.poisonOrbs') == null, `${at}: leaving while the hint waits does not spend it (${qa.screen()})`);
  toHome(qa);
  qa.clickRegion(`${HOME}.continue`, 'Continue run');
  qa.advance(600);
  qa.check(qa.screen() === 'battle' && qa.lua1(`return ${BS}.hintKey`) === 'poisonOrbs' && qa.lua1(`return ${BS}.hint:IsVisible()`) === true, `${at}: back in the battle the hint shows (${qa.lua1(`return tostring(${BS}.hintKey)`)})`);
  // Again, this time staying: the hint comes by itself when the label has gone.
  qa.lua1(`PuzzlesPeonsDB.profile.tutorial.poisonOrbs = nil
    PP_NS.BattleUI.hideHint()
    PP_NS.BattleUI.enemyCallout(1, "Damage Void", { size = 13, hold = 0.6 })
    PP_NS.Screens.battle._sync(false); return 1`);
  qa.advance(50);
  qa.check(qa.lua1(`local S = ${BS}; return S.hintKey == nil and S.hintWaiting == true`) === true, `${at}: the hint waits again`);
  qa.advance(1600);
  qa.check(qa.lua1(`return ${BS}.hintKey`) === 'poisonOrbs' && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.poisonOrbs') === true, `${at}: it shows once the label is gone (${qa.lua1(`return tostring(${BS}.hintKey)`)})`);
  qa.checkIdle(`${at}, battle idle after the hint`);
  // The continue offer for a team well under the dungeon's level (forced: levels and HP set).
  qa.lua1(`local run = PuzzlesPeonsDB.run
    for _, m in ipairs(run.team) do m.level = 5 end
    run.hp = 0; run.downed = true
    PP_NS.Screens.battle._sync(true); return 1`);
  qa.advance(200);
  const warn = qa.lua1(`local c = ${BS}.continue; return c ~= nil and c:IsVisible() and c.panel.warn:GetText() or ""`);
  qa.check(warn === 'Low team level: a continue may not be enough.' && warn === qa.lua1('return PP_NS.UI.Data.continueWarning()'), `${at}: the continue offer warns an under-levelled team (${warn})`);
  qa.check(qa.lua1(`local p = ${BS}.continue.panel; return p.warn:GetBottom() >= p.accept:GetTop() and p.warn:GetTop() <= p.note:GetBottom() + 0.5`) === true, `${at}: the warning sits between the note and the buttons`);
  qa.answerContinue('giveUp');
  qa.leaveResults();
  qa.harvest('review52');
}
scenario('review52', 'the integration review\'s presentation fixes (#52): materials named and counted, Candles on Results, medal chips, the ranked card, the Book\'s branches, team chips, card tooltips, the absorb plate, the flood counter, a hint that waits for an enemy label, the core\'s refusal, continue warning and draw tooltip', (ctx) => review52Scenario(ctx, 1));
scenario('review52Small', 'the same at UI scale 0.64', (ctx) => review52Scenario(ctx, 0.64));

// ---------------------------------------------------------------------------------------------------------------
// Awakening unlocks (#54). A chip list as lock states, "U" unlocked and "L" locked ("g" when greyed), in the order shown.
const lockChips = (qa, expr) => qa.lua1(`local f = ${expr}; if not (f and f:IsVisible()) then return "" end
  local out = {} for _, c in ipairs(f.chips) do if c:IsVisible() and c.icon:IsShown() then
    out[#out + 1] = (c.lock:IsShown() and "L" or "U") .. (c.icon:GetAlpha() < 0.9 and "g" or "") end end return table.concat(out, ",")`) || '';
const hpOf = (qa, expr) => Number(((plain(qa.lua1(`return ${expr}:GetText()`)).match(/HP ([\d,]+)/) || [0, '0'])[1]).replace(/,/g, ''));
scenario('awaken54', 'AWAKENING UNLOCKS (#54) through the real UI: a new starter\'s awakenings are locked (dimmed chips with a padlock, "Awakenings (0/3)" in the tooltip, no Upgrades yet); the first Idol of Awakening opens Upgrades with a one-time hint; Awaken unlocks one at a time (chips, the move time and HP follow, then "(max)"); refused in a run; a duplicate drop unlocks one and Results says so; evolving keeps the count; a guild helper sent with "a1" plays with one awakening; /reload keeps it', (ctx) => {
  const qa = ctx.make({ seed: 5454, playerName: 'Alice Peon' });
  qa.chooseStarter('murloc');
  qa.lua1('local t = PuzzlesPeonsDB.profile.tutorial; t.drag = true; t.helperHint = true; return 1');
  const panel = `${TEAMS}.upgradePanel`;
  const lead = qa.lua1('return PuzzlesPeonsDB.profile.teams[1][1]');
  const forager = qa.lua1('return PP_PROBE.uidOf("murloc_forager")');
  const entry = (uid) => `PuzzlesPeonsDB.profile.collection[${uid}]`;
  const hint = () => qa.lua1(`local f = ${TEAMS}; return f.helperHint:IsShown() and f.helperHint.text:GetText() or ""`);

  // 1. A new recruit starts locked.
  qa.mustClickText('Team'); qa.advance(300);
  qa.clickRegion(`${TEAMS}.slots[1]`, 'the leader slot'); qa.advance(100);
  qa.check(qa.lua1(`return ${entry(lead)}.awoken`) === 0, 'the starter leader joined with every awakening locked (awoken = 0)');
  let chips = lockChips(qa, `${TEAMS}.detail.awaken`);
  qa.check(chips === 'Lg,Lg,Lg', `the detail panel shows three dimmed, padlocked chips (${chips})`);
  let tip = qa.tipOf(`${TEAMS}.detail.awaken.chips[1]`);
  qa.check(/^Enhanced Frost Orbs \(locked\)/.test(tip) && /Idol of Awakening/.test(tip), `a locked chip's tooltip says so and how to unlock it (${tip})`);
  qa.unhover();
  tip = qa.tipOf(`${TEAMS}.slots[1]`);
  qa.check(/Awakenings \(0\/3\)/.test(tip) && /\(locked\)/.test(tip), `the creature tooltip counts 0/3 and marks them locked (${tip})`);
  qa.unhover();
  qa.check(qa.lua1(`return ${TEAMS}.upgrades:IsShown()`) === false, 'no Upgrades button before an idol or an unlock');
  const hp0 = hpOf(qa, `${TEAMS}.detail.stats`);
  const move = () => plain(qa.lua1(`return ${TEAMS}.totals:GetText()`));
  qa.check(/Move 6 s/.test(move()), `no Extend Time counts yet: Move 6 s (${move()})`);
  qa.harvest('locked start');

  // 2. Idols (state, as a won run pays them) open Upgrades and its one-time hint.
  qa.lua1('PuzzlesPeonsDB.profile.items.idol_of_awakening = 4; PP_NS.UI.Refresh(); return 1');
  qa.check(qa.lua1(`return ${TEAMS}.upgrades:IsShown()`) === true, 'the Upgrades button shows with the first idol');
  qa.check(/^New: awakenings unlock one at a time/.test(hint()), `the one-time hint says how (${hint()})`);
  qa.clickRegion(`${TEAMS}.helperHint.dismiss`, 'Got it');
  qa.check(hint() === '' && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.hint_awaken') === true, 'Got it hides it for good');
  qa.clickRegion(`${TEAMS}.upgrades`, 'Upgrades');
  const title = () => plain(qa.lua1(`return ${panel}.awakenTitle:GetText()`));
  qa.check(qa.lua1(`return ${panel}.awakenBox:IsShown()`) === true && title() === 'Awakenings 0 / 3', `the panel opens on the Awaken row (${title()})`);
  qa.check(/Next: .*Enhanced Frost Orbs/.test(plain(qa.lua1(`return ${panel}.awakenNext:GetText()`))) &&
    plain(qa.lua1(`return ${panel}.awakenCost:GetText()`)) === '1 Idol of Awakening (4 held). No gold.', 'it names the next awakening and the cost');
  qa.check(qa.exact('Plus points').length > 0, 'the plus points still show under it');
  const gold = qa.lua1('return PuzzlesPeonsDB.profile.gold');
  qa.clickRegion(`${panel}.awaken`, 'Awaken');
  qa.check(qa.lua1(`return ${entry(lead)}.awoken`) === 1 && qa.lua1('return PuzzlesPeonsDB.profile.items.idol_of_awakening') === 3 &&
    qa.lua1('return PuzzlesPeonsDB.profile.gold') === gold, 'one idol, no gold: the first awakening is unlocked');
  qa.check(qa.containing('Enhanced Frost Orbs unlocked.').length > 0 && title() === 'Awakenings 1 / 3', `the panel says so (${title()})`);
  qa.clickRegion(`${panel}.awaken`, 'Awaken 2');
  const panelHp = hpOf(qa, `${panel}.summary`);
  qa.clickRegion(`${panel}.awaken`, 'Awaken 3');
  qa.check(qa.lua1(`return ${entry(lead)}.awoken`) === 3 && title() === 'Awakenings 3 / 3 (max)', `all three unlocked, "(max)" (${title()})`);
  qa.check(hpOf(qa, `${panel}.summary`) > panelHp, 'Enhanced HP raised the panel\'s HP');
  qa.check(qa.lua1(`return ${panel}.awaken:IsOn()`) === false && plain(qa.lua1(`return ${panel}.awaken.label:GetText()`)) === 'Unlocked', 'the button reads Unlocked and is off');
  qa.clickRegion(`${panel}.awaken`, 'Awaken at max');
  qa.check(qa.containing('Every awakening is unlocked.').length > 0 && qa.lua1('return PuzzlesPeonsDB.profile.items.idol_of_awakening') === 1, 'at max it says why and spends nothing');
  qa.clickRegion(`${panel}.done`, 'Done');
  chips = lockChips(qa, `${TEAMS}.detail.awaken`);
  qa.check(chips === 'U,U,U', `the chips light up (${chips})`);
  qa.check(hpOf(qa, `${TEAMS}.detail.stats`) > hp0, `the detail HP rose (${hp0} -> ${hpOf(qa, `${TEAMS}.detail.stats`)})`);
  qa.check(/Move 6\.5 s/.test(move()), `Extend Time now counts in the team totals (${move()})`);
  // The forager: one of three, the chips split.
  qa.clickRegion(`${TEAMS}.slots[2]`, 'the forager'); qa.advance(100);
  qa.clickRegion(`${TEAMS}.upgrades`, 'Upgrades for the forager');
  qa.clickRegion(`${panel}.awaken`, 'Awaken the forager');
  qa.clickRegion(`${panel}.done`, 'Done');
  chips = lockChips(qa, `${TEAMS}.detail.awaken`);
  qa.check(/^U(,Lg)+$/.test(chips), `one lit chip, the rest locked (${chips})`);
  qa.harvest('feeding idols');

  // 3. Refused in a run: the panel's button is off, a click says why, nothing changes.
  // A repeat clear (state set-up): a first clear's news (bonus, unlock, trophy) would fold the lines this checks.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.items.idol_of_awakening = 1; p.dungeons.elwynn.clears = 1; p.medals.elwynn = { cleared = true }
    p.dungeons.westfall = { unlocked = true, clears = 0 }; PP_NS.UI.Show("home"); return 1`);
  if (!qa.startDungeon('elwynn')) return;
  qa.check(qa.lua1('return #PuzzlesPeonsDB.run.team[1].awakenings') === 3 &&
    qa.lua1('return #PuzzlesPeonsDB.run.team[2].awakenings') === 1, 'the run took the unlocked awakenings: 3 for the leader, 1 for the forager');
  qa.lua1(`PP_NS.UI.Show("team", ${forager}); return 1`); qa.advance(200);
  qa.clickRegion(`${TEAMS}.upgrades`, 'Upgrades in a run');
  qa.check(qa.lua1(`return ${panel}.awaken:IsOn()`) === false, 'Awaken is off during a run');
  qa.clickRegion(`${panel}.awaken`, 'Awaken in a run');
  qa.check(qa.containing("You can't change the team during a run.").length > 0, 'the click says why, like every other upgrade');
  qa.check(qa.lua1(`return ${entry(forager)}.awoken`) === 1 && qa.lua1('return PuzzlesPeonsDB.profile.items.idol_of_awakening') === 1, 'nothing was spent or unlocked');
  qa.clickRegion(`${panel}.done`, 'Done');

  // 4. A duplicate unlocks one (FORCED: the forager is put in the run's drops), and Results says so.
  qa.lua1('local r = PuzzlesPeonsDB.run; r.earned.drops = { "murloc_forager" }; PP_NS.UI.Show("battle"); return 1');
  qa.settle();
  const res = qa.playRun({ stats: ctx.stats, maxMoves: 80, actives: false, targets: false, hover: false,
    onTurn: () => { qa.lua1('local r = PuzzlesPeonsDB.run; if r then for _, e in ipairs(r.enemies) do if not e.dead then e.hp = 1; e.recruit = nil end end end return 1'); } });
  qa.check(res.result === 'victory', `the run is won (${res.result})`);
  qa.check(qa.lua1(`return ${entry(forager)}.awoken`) === 2, `the duplicate unlocked the forager's second awakening (${qa.lua1(`return ${entry(forager)}.awoken`)})`);
  qa.lua1(`${RES}.timeline:Finish(); return 1`); qa.advance(100);
  qa.check(qa.containing('Awakened: Murloc Forager 2/3').length === 1, 'Results has the unlock line');
  const idols = qa.lua1('local n = 0 for _, k in ipairs(PuzzlesPeonsDB.lastResult.items) do if k == "idol_of_awakening" then n = n + 1 end end return n');
  if (idols > 0) qa.check(qa.containing('Idol of Awakening').length >= 1, `the idols the run dropped are listed (${idols})`);
  else qa.note('this seed dropped no idol on the run');
  tip = qa.tipOf(`${RES}.recruits[1].card`);
  qa.check(/Unlocked [A-Za-z ]+ \(2\/3\)/.test(tip), `the recruit tile's tooltip names the unlock (${tip})`);
  qa.unhover();
  qa.harvest('duplicate on results');
  qa.leaveResults();

  // 5. Evolving keeps the count: 3 of the Tidecaller's 5, the last two locked.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; local e = ${entry(lead)}; e.level = 12; p.items.foe_reaper_core = 1; p.gold = 5000
    PP_NS.UI.Show("team", ${lead}); return 1`);
  qa.clickRegion(`${TEAMS}.detail.evolve`, 'Evolve');
  qa.clickTopText('Evolve');
  qa.check(qa.lua1(`return ${entry(lead)}.key`) === 'murloc_tidecaller' && qa.lua1(`return ${entry(lead)}.awoken`) === 3, 'the Tidecaller keeps the count of 3');
  chips = lockChips(qa, `${TEAMS}.detail.awaken`);
  qa.check(/U/.test(chips) && /Lg/.test(chips), `its chips show the unlocked ones and the locked ones (${chips})`);
  tip = qa.tipOf(`${TEAMS}.slots[1]`);
  qa.check(/Awakenings \(3\/5\)/.test(tip), `the tooltip counts 3/5 (${(tip.match(/Awakenings \([^)]*\)/) || [''])[0]})`);
  qa.unhover();

  // 6. A guild helper sent with "a1" plays with one awakening.
  const P = qa.lua1('return PP_NS.Helpers.PREFIX');
  qa.w.receiveAddonMessage(P, 'H:1:water_elemental:12:0:a1', 'GUILD', 'Jaina Proudmoore'); qa.w.advance(1100);
  qa.check(qa.lua1(`local r = ${NET}.List()[1]; return r and (r.key .. ":" .. tostring(r.awoken))`) === 'water_elemental:1', 'the record keeps the count');
  qa.lua1(`assert(${NET}.Pick(${NET}.List()[1].norm)); return 1`);
  toHome(qa);
  tip = qa.tipOf(`${HOME}.team.cards[6]`);
  qa.check(/Awakenings \(1\/3\)/.test(tip), `the borrowed helper's card counts 1/3 (${(tip.match(/Awakenings \([^)]*\)/) || [''])[0]})`);
  qa.unhover();
  if (!qa.startDungeon('elwynn')) return;
  const helperAw = qa.lua1('local m = PuzzlesPeonsDB.run.team[#PuzzlesPeonsDB.run.team]; return (m.borrowed and m.borrowed.from or "-") .. ":" .. table.concat(m.awakenings or {}, "+")');
  qa.check(helperAw === `Jaina Proudmoore:${qa.lua1('return PP_NS.Creatures.water_elemental.awakenings[1]')}`, `the borrowed helper plays with its first awakening only (${helperAw})`);
  const lead2 = qa.lua1('return table.concat(PuzzlesPeonsDB.run.team[1].awakenings or {}, "+")');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('return table.concat(PuzzlesPeonsDB.run.team[1].awakenings or {}, "+")') === lead2 &&
    qa.lua1(`return ${entry(lead)}.awoken`) === 3 && qa.lua1(`return ${entry(forager)}.awoken`) === 2, '/reload keeps the counts and the run\'s snapshot');
  abandonRun(qa); qa.leaveResults();
  qa.harvest('awaken54');
});

// ---------------------------------------------------------------------------------------------------------------
// #53: the late systems show when they become useful (one hint at a time), one shown-stats number everywhere, no
// upgrade during a run (Train included), badges by name, the Candles line's medal wording, a reset save closed again.
function polish53Scenario(ctx, uiScale) {
  const qa = ctx.make({ uiScale, seed: 5353 });
  qa.chooseStarter('kobold');
  const team = 'PP_PROBE.screens.team', t = team + '.tactics';
  const states = () => qa.lua1(`local s = PP_NS.UI.Data.featureStates(); local out = {}
    for _, k in ipairs(PP_NS.UI.Data.FEATURE_ORDER) do out[#out + 1] = k .. "=" .. tostring(s[k].open) end return table.concat(out, ",")`);
  const hint = () => qa.lua1(`local f = ${team}; return f.helperHint:IsShown() and f.helperHint.text:GetText() or ""`);
  // 1. A fresh save: none of the late systems shows on Team, and the shop has no token rows.
  qa.mustClickText('Team');
  qa.check(states() === 'badges=false,upgrades=false,awaken=false,latents=false,assists=false,tomes=false', `a fresh save has every late system closed (${states()})`);
  qa.check(qa.lua1(`return ${t}.assist:IsShown()`) === false && qa.lua1(`return ${t}.badge:IsShown()`) === false, 'no Assists button and no badge button yet');
  qa.check(qa.lua1(`return ${team}.upgrades:IsShown()`) === false && qa.lua1(`return ${team}.detail.latent:IsShown()`) === false, 'no Upgrades button and no latent strip yet');
  qa.check(qa.exact('Assists').length === 0 && qa.exact('No badge').length === 0 && qa.exact('Upgrades').length === 0, 'none of their labels is on screen');
  qa.hoverSweep(); qa.unhover();
  qa.mustClickText('Recruit'); qa.mustClickText('Shop');
  qa.check(qa.lua1(`local n, tok = 0, false; for _, row in ipairs(PP_NS.UI.Data.shopItems()) do if row.key then n = n + 1 end; if row.key == "token_latent_hp" then tok = true end end return n .. (tok and " tokens" or " no tokens")`) === '11 no tokens'
    && qa.containing('Cinder Shard').length > 0, 'the shop lists its ten material and supply rows and the idol (#54), and no latent tokens before latent slots open');
  // 2. The first Cleared medal opens badges, with its hint in the helper line's place.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.dungeons.elwynn = { unlocked = true, clears = 1 }; p.medals.elwynn = { cleared = true }; p.tutorial.helperHint = true; return 1`);
  qa.mustClickText('Team');
  qa.check(qa.lua1(`return ${t}.badge:IsShown()`) === true && qa.exact('No badge').length > 0, 'the badge button shows once a badge is unlocked, reading No badge');
  qa.check(qa.lua1(`return ${t}.assist:IsShown()`) === false && qa.lua1(`return ${team}.upgrades:IsShown()`) === false, 'the others stay closed');
  qa.check(/^New: team badges/.test(hint()) && qa.lua1(`return ${team}.helperLine:IsShown()`) === false, `the badges hint shows in the helper line's place (${hint()})`);
  qa.clickRegion(`${team}.helperHint.dismiss`, 'Got it');
  qa.check(hint() === '' && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.hint_badges') === true && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.open_badges') === true, 'Got it hides the hint for good and the system stays open');
  // 3. A material, a token and the Westfall clear open the rest: the hints queue one at a time.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.items.fire_essence = 1; p.items.latent_hp = 1; p.dungeons.westfall = { unlocked = true, clears = 1 }; PP_NS.UI.Refresh(); return 1`);
  qa.check(states() === 'badges=true,upgrades=true,awaken=false,latents=true,assists=true,tomes=false', `everything is open now (${states()})`);
  qa.check(qa.lua1(`return ${team}.upgrades:IsShown() and ${team}.detail.latent:IsShown() and ${t}.assist:IsShown()`) === true, 'Upgrades, the latent strip and the Assists button show');
  const order = [];
  for (let k = 0; k < 4 && hint(); k++) { order.push((hint().match(/^New: ([A-Za-z ]+?)[.:]/) || [])[1]); qa.clickRegion(`${team}.helperHint.dismiss`, 'Got it ' + k); }
  qa.check(order.join('|') === 'Upgrades|latent slots|assists', `the hints come one at a time, in order (${order.join('|')})`);
  qa.check(hint() === '' && qa.lua1(`return ${team}.helperLine:IsShown()`) === true, 'the helper line is back after the last hint');
  qa.mustClickText('Recruit'); qa.mustClickText('Shop');
  qa.check(qa.lua1(`for _, row in ipairs(PP_NS.UI.Data.shopItems()) do if row.key == "token_latent_hp" then return true end end return false`) === true, 'the shop lists the tokens once latent slots are open');
  // 4. The badge keeps one name: the button, the picker and the tab letter.
  qa.mustClickText('Team'); qa.clickRegion(`${t}.badge`, 'badge picker'); qa.clickRegion(`${t}.picker.list.cells[1].button`, "Surveyor's Badge");
  qa.check(qa.lua1(`return ${t}.badge.label:GetText()`) === "Surveyor's Badge" && qa.lua1(`return ${team}.tabs:TabOf(1).label:GetText()`) === '1S', 'the badge button and the tab use the badge\'s name');
  // 5. One shown-stats number: the Team detail, the Upgrades panel and the run snapshot agree for a creature with
  // plus points and a latent token.
  const uid = qa.lua1(`local p = PuzzlesPeonsDB.profile; local uid = p.teams[1][1]; local e = p.collection[uid]; e.plus = { hp = 5, atk = 0, rcv = 0 }
    assert(PP_NS.Latent.add(PuzzlesPeonsDB, uid, "latent_hp")); PP_NS.UI.Show("team", uid); return uid`);
  const detailHp = Number((plain(qa.lua1(`return ${team}.detail.stats:GetText()`)).match(/HP ([\d,]+)/) || [])[1].replace(/,/g, ''));
  qa.clickRegion(`${team}.upgrades`, 'Upgrades');
  const panelHp = Number((plain(qa.lua1(`return ${team}.upgradePanel.summary:GetText()`)).match(/HP ([\d,]+)/) || [])[1].replace(/,/g, ''));
  const rowNow = Number((plain(qa.lua1(`return ${team}.upgradePanel.rows[1].label:GetText()`)).match(/([\d,]+) ->/) || [])[1].replace(/,/g, ''));
  qa.check(qa.containing('Any material counts').length > 0, 'the panel says plus points take any material');
  const tip = qa.tipOf(`${team}.upgradePanel.summaryHit`);
  qa.check(/^Stats/.test(tip) && /Latent tokens: HP \+3%/.test(tip) && /In a run:/.test(tip), `the stat tooltip lists the layers (${tip})`);
  qa.unhover(); qa.clickRegion(`${team}.upgradePanel.done`, 'Done');
  qa.lua1('PP_NS.UI.Show("home"); return 1'); qa.startDungeon('elwynn');
  const runHp = qa.lua1('return PuzzlesPeonsDB.run.team[1].hp');
  qa.check(detailHp > 0 && detailHp === panelHp && panelHp === rowNow && rowNow === runHp, `one HP number everywhere: detail ${detailHp}, panel ${panelHp}, row ${rowNow}, run ${runHp}`);
  // 6. No upgrade during a run, Train included, with the same refusal text.
  qa.lua1('PuzzlesPeonsDB.profile.gold = 10000; PP_NS.UI.Show("team", ' + uid + '); return 1');
  qa.check(qa.lua1(`return ${team}.detail.train:IsOn()`) === false, 'Train is off during a run');
  qa.clickRegion(`${team}.detail.train`, 'Train in a run');
  qa.check(qa.containing("You can't change the team during a run.").length > 0, 'the click says the same as every other upgrade');
  qa.check(qa.lua1(`return PuzzlesPeonsDB.profile.collection[${uid}].level`) === qa.lua1(`return PuzzlesPeonsDB.run.team[1].level`), 'no level was bought');
  abandonRun(qa); qa.leaveResults();
  // 7. The Candles line names a lone medal and folds several (level 2 of the sources line).
  const line = (grants, level) => qa.lua1(`return PP_NS.UI.Data.candleSources({ grants = ${grants} }, ${level})`);
  qa.check(line('{ { source = "firstClear", amount = 3, short = "first clear" }, { source = "medal", amount = 1, short = "Cleared medal" }, { source = "daily", amount = 2, short = "first win today" } }', 2) === 'first clear 3, Cleared medal 1, first win 2',
    'one medal keeps its name on the short line');
  qa.check(line('{ { source = "medal", amount = 1, short = "Cleared medal" }, { source = "medal", amount = 1, short = "Swift medal" } }', 2) === 'medals 2', 'two medals fold without a count prefix');
  // 8. /reload keeps the open systems and the dismissed hints; a reset account comes out closed, like a new save.
  qa.reload(cov); qa.open(); qa.mustClickText('Team');
  qa.check(states() === 'badges=true,upgrades=true,awaken=false,latents=true,assists=true,tomes=false' && hint() === '', `open systems and dismissed hints survive /reload (${states()})`);
  qa.lua1('PP_NS.Game.resetAccount(PuzzlesPeonsDB); PP_NS.UI.Refresh(); return 1');
  qa.esc(); qa.chooseStarter('murloc');
  qa.mustClickText('Team');
  qa.check(states() === 'badges=false,upgrades=false,awaken=false,latents=false,assists=false,tomes=false' && qa.exact('Assists').length === 0, `a reset account shows none of the late systems (${states()})`);
  // 9. A save that already uses a system (an old save) opens it with its hint already seen.
  const old = ctx.make({ uiScale, seed: 5354 });
  old.chooseStarter('peon');
  old.lua1(`local p = PuzzlesPeonsDB.profile; local donor = PP_PROBE.give("timber_wolf", 5, 0)
    assert(PP_NS.Game.setAssist(PuzzlesPeonsDB, p.activeTeam, 1, donor)); p.items.latent_atk = 1
    assert(PP_NS.Latent.add(PuzzlesPeonsDB, p.teams[1][1], "latent_atk")); p.tutorial.helperHint = true; return 1`);
  old.mustClickText('Team');
  const oldStates = old.lua1(`local s = PP_NS.UI.Data.featureStates(); return tostring(s.assists.open) .. "/" .. tostring(s.assists.hintSeen) .. "," .. tostring(s.latents.open) .. "/" .. tostring(s.latents.hintSeen) .. "," .. tostring(s.badges.open)`);
  old.check(oldStates === 'true/true,true/true,false', `a save already using assists and latents opens them with the hints seen, the rest closed (${oldStates})`);
  old.check(old.lua1(`local f = ${team}; return f.helperHint:IsShown()`) === false, 'no hint box greets the veteran');
  old.harvest('old save');
  qa.harvest('polish53');
}
scenario('polish53', 'the late systems open when they become useful, one hint at a time; one shown-stats number; no Train in a run; badges by name; Candles wording; a reset closes them again (#53)', (ctx) => polish53Scenario(ctx, 1));
scenario('polish53Small', 'the same at UI scale 0.64', (ctx) => polish53Scenario(ctx, 0.64));

// ---- #58 the PAD-style turn count. Ten (or four) ready matches on the board, so one swap resolves them all; a five-colour
// team led by a static x3 leader with a x2-at-3-combos helper in slot 6 (#62) (test leaders: state set-up only).
const PACE_TEN = ['FFFIII', 'NNNLLL', 'FFFIII', 'NNNLLL', 'DDDHHH'];
const PACE_FOUR = ['FFFIII', 'NNNLLL', 'DINLDI', 'NLDINL', 'DINLDI'];
function paceSetup(qa, rows) {
  qa.lua1(`local ns = PP_NS; local r = PuzzlesPeonsDB.run
    ns.Leaders.qa_pace_lead = { name = "Pace Lead", effects = { { kind = "stat", atk = 3 } } }
    ns.Leaders.qa_pace_help = { name = "Pace Help", effects = { { kind = "combos", n = 3, atk = 2 } } }
    ns.Leaders.qa_pace_none = { name = "None", effects = {} }
    -- A team of six (#62): five own members, then the helper in slot 6.
    local attrs = { "fire", "frost", "nature", "shadow", "holy", "fire" }
    local base = r.team[1]
    for i = 1, 6 do
      local m = ns.Util.deepCopy(base); m.attr = attrs[i]; m.sub = nil; m.atk = 120 + 10 * i; m.bound = 0
      m.helper, m.borrowed = nil, nil
      m.cd = m.cdMax or 5
      m.leader = (i == 1) and "qa_pace_lead" or ((i == 6) and "qa_pace_help" or "qa_pace_none")
      r.team[i] = m
    end
    r.team[6].helper = true; r.team[6].uid = nil; r.team[6].borrowed = { from = "Mira Coppervein", source = "adventurer" }
    for _, e in ipairs(r.enemies) do e.hp, e.maxHp = 900000, 900000; e.cd = 9 end
    r.target = 1
    r.hp = r.maxHp
    r.board = ns.Board.fromRows({ "${rows.join('","')}" })
    local TC = ns.BattleUI.TurnCount
    PP_PROBE.pace = { stamps = {}, flash = 0 }
    if not PP_PROBE.paceHooked then
      PP_PROBE.paceHooked = true
      local st, fl = TC.stamp, TC.bigFlash
      TC.stamp = function(i, slot, label, mult, ...)
        table.insert(PP_PROBE.pace.stamps, slot .. ":" .. label .. " " .. ns.Util.fmtMult(mult))
        return st(i, slot, label, mult, ...)
      end
      TC.bigFlash = function(...) PP_PROBE.pace.flash = PP_PROBE.pace.flash + 1; return fl(...) end
      local G = ns.Game; local orig = G.submitMove
      G.submitMove = function(...) local a, b, c = orig(...); PP_PROBE.paceEvents = a; return a, b, c end
    end
    ns.Screens.battle._sync(false); return 1`);
  qa.advance(200);
}
// One sample of the turn as it plays: banner, subline, cards whose remembered value is not their base stage (read at the
// banner's first frame), whether every attacking card shows its attack total, enemy 1's hit number, busy, the clock.
const PACE_SAMPLE = `local S = PP_NS.Screens.battle._state(); local bn = S.banner
  local up = bn:IsShown() and bn:GetAlpha() > 0.05
  local badBase, all, any = 0, true, false
  for i, c in ipairs(S.cards) do
    local st = S.plan and S.plan.stages and S.plan.stages[i]
    if st and st.total > 0 then
      any = true
      if math.abs((c.shown or 0) - st.base) > 0.01 then badBase = badBase + 1 end
      if not (c.preview:IsShown() and c.preview:GetText() == PP_NS.Util.fmtInt(st.total)) then all = false end
    end
  end
  local hit = ""
  for _, r in ipairs(S.hitLanes and S.hitLanes[1] or {}) do if r.f:IsShown() and not r.f.gone then hit = r.f.text:GetText() end end
  return table.concat({ up and bn.text:GetText() or "", up and bn.sub:GetText() or "", badBase, (any and all) and 1 or 0, hit,
    S.busy and 1 or 0, string.format("%.3f", GetTime()) }, "|")`;
function paceWatch(qa, maxMs = 9000) {
  const out = { banner: '', sub: '', badBase: -1, totals: false, hits: [], bannerAt: null, firstHitAt: null, endAt: null };
  for (let t = 0; t < maxMs; t += 20) {
    qa.advance(20);
    const [bt, sub, badBase, totals, hit, busy, now] = qa.lua1(PACE_SAMPLE).split('|');
    if (bt && out.bannerAt === null) { out.banner = bt; out.sub = sub; out.badBase = Number(badBase); out.bannerAt = Number(now); }
    if (totals === '1') out.totals = true;
    if (hit && (!out.hits.length || out.hits[out.hits.length - 1] !== hit)) {
      out.hits.push(hit);
      if (out.firstHitAt === null) out.firstHitAt = Number(now);
    }
    if (busy === '0' && t > 300) { out.endAt = Number(now); break; }
  }
  return out;
}
// The banner and subline the core's comboTotal event calls for ("11 Combos!", "x3.5 combo bonus").
const paceBanner = (qa) => qa.lua1(`for _, e in ipairs(PP_PROBE.paceEvents or {}) do
    if e.type == "comboTotal" then return e.combos .. " Combos!|" .. PP_NS.Util.fmtMult(e.mult) .. " combo bonus" end
  end return "|"`).split('|');
// The core's damage on enemy 1 this turn (every attack's hits on it, absorbed heals left out).
const paceCoreHit = (qa) => qa.lua1(`local sum = 0
  for _, e in ipairs(PP_PROBE.paceEvents or {}) do
    if e.type == "attack" then for _, t in ipairs(e.targets or {}) do if t.enemy == 1 and not t.absorbed then sum = sum + (t.amount or 0) end end end
  end
  return PP_NS.Util.fmtInt(sum)`);
const paceRest = (qa) => qa.lua1(`local S = PP_NS.Screens.battle._state()
  local n = 0
  for _, f in ipairs(S.stamps or {}) do if f:IsShown() then n = n + 1 end end
  if S.bigFlash and S.bigFlash:IsShown() then n = n + 10 end
  for _, c in ipairs(S.cards) do if c.preview:IsShown() then n = n + 100 end end
  local _, _, _, x, y = S.inner:GetPoint(1)
  if math.abs(x or 0) > 0.01 or math.abs(y or 0) > 0.01 then n = n + 1000 end
  return n`);

scenario('pace58', 'THE TURN COUNT (#58) through the real UI: a 10-combo swap ticks each card up to its share before the multipliers, "10 Combos!" slams in with "x3.25 combo bonus", a white flash, the Leader x3 and Helper x2 stamps on the leader and the helper, the cards race to the core\'s attack totals, enemy 1\'s one hit number counts up to the core\'s sum; a 4-combo turn has no flash; a click mid-count skips to the committed end with nothing left over; reduced and minimal shorten the count; damage numbers off hide the hit number', (ctx) => {
  const qa = ctx.make({ seed: 5801, uiScale: 1 });
  qa.chooseStarter('peon');
  qa.startDungeon('elwynn');
  paceSetup(qa, PACE_TEN);
  const pres0 = qa.lua1('return PP_PROBE.logs');
  qa.drag([29, 30]);
  const ten = paceWatch(qa);
  const want = paceBanner(qa);
  qa.check(ten.banner === want[0] && ten.sub === want[1] && /^1\d Combos!$/.test(ten.banner), `the total banner: "${ten.banner}" / "${ten.sub}" (core: ${want.join(' / ')})`);
  qa.check(ten.badBase === 0, `at the banner every card holds its share before the combo bonus and leader skills (${ten.badBase} off)`);
  qa.check(ten.totals, 'the cards race to the core\'s attack totals before the attacks fly');
  const stamps = qa.lua1('return table.concat(PP_PROBE.pace.stamps, ",")');
  qa.check(stamps === '1:Leader x3,6:Helper x2', `the stamps land on the leader and the helper (${stamps})`);
  qa.check(qa.lua1('return PP_PROBE.pace.flash') === 1, 'a 10+ combo turn flashes once');
  const core = paceCoreHit(qa);
  qa.check(ten.hits.length >= 2 && ten.hits[ten.hits.length - 1] === core, `enemy 1's number counts up to the core's ${core} (${ten.hits.slice(-4).join(' > ')})`);
  qa.check(paceRest(qa) === 0, `at rest after the turn: no stamp, flash, card number or offset (${paceRest(qa)})`);
  const fullHold = ten.firstHitAt - ten.bannerAt;
  ctx.info.push(`full: banner to first hit ${fullHold.toFixed(2)} s, ${ten.hits.length} hit counts`);
  qa.check(qa.lua1('return PP_PROBE.logs') > pres0, 'the turn was presented');

  // A 4-combo turn: the helper still fires (3+ combos), no flash.
  qa.settle();
  qa.advance(2500);
  paceSetup(qa, PACE_FOUR);
  qa.drag([25, 26]);
  const four = paceWatch(qa);
  qa.check(/^\d+ Combos!$/.test(four.banner) && qa.lua1('return PP_PROBE.pace.flash') === 0, `a ${four.banner} turn has no flash`);

  // Skip: a click on the stage while a stamp shows ends the turn on the committed state at once.
  qa.settle();
  paceSetup(qa, PACE_TEN);
  const turn = qa.lua1('return PuzzlesPeonsDB.run.turn');
  const stampUp = 'local S = PP_NS.Screens.battle._state(); return S.stamps and S.stamps[1] and S.stamps[1]:IsShown() or false';
  qa.drag([29, 30]);
  for (let t = 0; t < 4000; t += 20) {
    qa.advance(20);
    if (qa.lua1(stampUp)) break;
  }
  qa.check(qa.lua1(stampUp), 'a stamp is showing before the skip');
  qa.clickRegion('PP_NS.Screens.battle._state().skip', 'the skip catcher');
  qa.advance(100);
  qa.check(!qa.battleBusy(), 'the click skipped to the end');
  qa.check(paceRest(qa) === 0, `skipped: no stamp, flash, card number or offset left (${paceRest(qa)})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.turn') === turn + 1, 'the committed turn stands');
  qa.check(qa.lua1('local S = PP_NS.Screens.battle._state(); return S.slots[1].hp.value == PuzzlesPeonsDB.run.enemies[1].hp'),
    'enemy 1\'s HP bar shows the committed HP');
  qa.harvest('pace58 full');

  // Reduced and minimal: the same turn holds the count for less (k 0.6 and 0.15).
  const holds = { full: fullHold };
  for (const anim of ['reduced', 'minimal']) {
    const q = new QA('pace58-' + anim, { seed: 5801, uiScale: 1, anim });
    q.chooseStarter('peon');
    q.startDungeon('elwynn');
    paceSetup(q, PACE_TEN);
    q.drag([29, 30]);
    const w = paceWatch(q);
    holds[anim] = w.firstHitAt - w.bannerAt;
    q.check(w.banner === paceBanner(q)[0] && w.hits.length >= 1, `${anim}: the banner and the hit number show (${w.banner}, ${w.hits.length})`);
    q.check(q.lua1('return table.concat(PP_PROBE.pace.stamps, ",")') === '1:Leader x3,6:Helper x2', `${anim}: the stamps still land`);
    if (anim === 'minimal') {
      // Damage numbers off: the turn plays without a hit number.
      q.settle();
      q.advance(2500);   // the last turn's number has faded
      q.lua1('PuzzlesPeonsDB.settings.showDamageNumbers = false; return 1');
      paceSetup(q, PACE_FOUR);
      q.drag([25, 26]);
      const off = paceWatch(q);
      q.check(off.hits.length === 0, `damage numbers off: no hit number (${off.hits.join(',')})`);
    }
    q.harvest('pace58 ' + anim);
    qa.checks += q.checks; qa.failed += q.failed; qa.failures.push(...q.failures);
  }
  ctx.info.push(`hold: full ${holds.full.toFixed(2)} s, reduced ${holds.reduced.toFixed(2)} s, minimal ${holds.minimal.toFixed(2)} s`);
  qa.check(holds.full > holds.reduced && holds.reduced > holds.minimal && holds.minimal < 0.5, `the count shortens with the setting (${JSON.stringify(holds)})`);
});

// ---- #59 the walk between floors and the boss WARNING. Each floor is cleared by one real swap: the floor's enemies are
// set to 1 HP with no statuses (state set-up), and the five-colour team of paceSetup hits them.
function paceKillFloor(qa) {
  paceSetup(qa, PACE_FOUR);
  qa.lua1(`local r = PuzzlesPeonsDB.run
    for _, e in ipairs(r.enemies) do e.hp = 1; e.status = {}; e.cd = 9 end
    if not PP_PROBE.warnHooked then
      PP_PROBE.warnHooked = true; PP_PROBE.warns = 0
      local S = PP_NS.Sound; local orig = S.Play
      S.Play = function(key, ...) if key == "bossWarn" then PP_PROBE.warns = PP_PROBE.warns + 1 end return orig(key, ...) end
    end
    PP_PROBE.warns = 0
    PP_NS.Screens.battle._sync(false); return 1`);
  qa.drag([25, 26]);
}
// One sample of the walk and the alert as they play.
const WALK_SAMPLE = `local S = PP_NS.Screens.battle._state()
  local lab = (S.walkLabel and S.walkLabel:IsShown() and S.walkLabel:GetAlpha() > 0.05) and S.walkLabel.text:GetText() or ""
  local bob = 0
  for _, c in ipairs(S.cards) do local _, _, _, _, y = c:GetPoint(1); bob = math.max(bob, math.abs((y or 0) - c.baseY)) end
  local tex = (S.layersPainted and S.layerTex and S.layerTex[1] and S.layerTex[1][1]) or S.stageBg
  local _, _, _, lx = tex:GetPoint(1)
  local a = S.alert
  local alert = (a and a.mid:IsShown()) and a.mid.sub:GetText() or ""
  local bands = (a and a.top:IsShown()) and 1 or 0
  return table.concat({ lab, string.format("%.1f", bob), string.format("%.2f", lx or 0), alert, bands, S.busy and 1 or 0,
    string.format("%.3f", GetTime()), PP_PROBE.warns or 0, S.layersPainted and 1 or 0 }, "|")`;
function walkWatch(qa, { until = null, maxMs = 12000 } = {}) {
  const out = { labels: new Set(), bob: 0, xs: new Set(), alert: '', bands: false, alertFrom: null, alertTo: null, warns: 0, painted: false, stopped: false };
  for (let t = 0; t < maxMs; t += 20) {
    qa.advance(20);
    const [lab, bob, lx, alert, bands, busy, now, warns, painted] = qa.lua1(WALK_SAMPLE).split('|');
    if (lab) out.labels.add(lab);
    out.bob = Math.max(out.bob, Number(bob));
    out.xs.add(lx);
    if (alert) { out.alert = alert; if (out.alertFrom === null) out.alertFrom = Number(now); out.alertTo = Number(now); }
    if (bands === '1') out.bands = true;
    if (painted === '1') out.painted = true;
    out.warns = Number(warns);
    if (until && until({ lab, alert })) { out.stopped = true; return out; }
    if (busy === '0' && t > 300) break;
  }
  return out;
}
// Nothing of the walk or the alert left: label and alert hidden, cards at their base, the floor's enemies shown.
const walkRest = (qa) => qa.lua1(`local S = PP_NS.Screens.battle._state(); local r = PuzzlesPeonsDB.run
  local bad = {}
  if S.walkLabel and S.walkLabel:IsShown() then bad[#bad + 1] = "label" end
  local a = S.alert
  if a and (a.mid:IsShown() or a.top:IsShown() or a.dim:IsShown() or a.red:IsShown()) then bad[#bad + 1] = "alert" end
  for i, c in ipairs(S.cards) do local _, _, _, x, y = c:GetPoint(1); if math.abs(y - c.baseY) > 0.01 then bad[#bad + 1] = "card" .. i end end
  local shown = 0
  for i = 1, 3 do if S.slots[i]:IsShown() and S.slots[i]:GetAlpha() > 0.3 then shown = shown + 1 end end
  if shown ~= #r.enemies then bad[#bad + 1] = "slots " .. shown .. "/" .. #r.enemies end
  if S.floorText:GetText() ~= ("Floor " .. r.floor .. "/" .. r.floors) then bad[#bad + 1] = S.floorText:GetText() end
  return #bad == 0 and "ok" or table.concat(bad, ",")`);
const bossName = (qa) => qa.lua1(`for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.boss then return e.name end end return ""`);

scenario('pace59', 'THE WALK AND THE BOSS ALERT (#59) through the real UI, in the Deadmines: a floor clear walks on (the stage scrolls, the cards bob, "Floor 2 / 6" slides through, the next enemies step in); every boss floor has a red pip, mid-dungeon ones included; before Rhahk\'zor (floor 3) the stage dims, the stripes run, WARNING pulses three times with the alarm and "<boss> approaches" shows; a click mid-walk skips to the committed floor; a /reload mid-alert resumes on the committed floor; the painted Deadmines layers (#60) scroll at their own speeds with no shade over them; the minimal setting keeps a brief flash', (ctx) => {
  const qa = ctx.make({ seed: 5901, uiScale: 1 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['fire_elemental', 'water_elemental', 'earth_elemental', 'human_peasant', 'defias_bandit'], 30);
  // Floors 1 to 5 play on the tinted fallback (the Deadmines entry held back); floor 5 -> 6 walks on #60's painted layers.
  qa.lua1('PP_PROBE.dmArt = PP_NS.StageArt.deadmines; PP_NS.StageArt.deadmines = nil; return 1');
  qa.startDungeon('deadmines');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().layersPainted') === false, 'without an entry the stage is the tinted fallback');
  const pips = qa.lua1('local S = PP_NS.Screens.battle._state(); local out = {} for i, p in ipairs(S.floorPips) do if p:IsShown() and p.isBoss then out[#out + 1] = i end end return table.concat(out, ",")');
  qa.check(pips === '3,5,6', `every boss floor has a red pip, mid-dungeon ones included (${pips})`);

  // Floor 1 -> 2: the walk.
  paceKillFloor(qa);
  const w2 = walkWatch(qa);
  qa.check(w2.labels.has('Floor 2 / 6'), `"Floor 2 / 6" slides through (${[...w2.labels].join(',')})`);
  qa.check(w2.bob >= 2, `the cards bob in step (${w2.bob} px)`);
  qa.check(w2.xs.size >= 5, `the stage scrolls (${w2.xs.size} positions)`);
  qa.check(w2.alert === '' && !w2.bands && w2.warns === 0, 'no alert before a normal floor');
  qa.check(walkRest(qa) === 'ok', `floor 2 at rest (${walkRest(qa)})`);

  // Floor 2 -> 3: Rhahk'zor, a mid-dungeon boss.
  paceKillFloor(qa);
  const w3 = walkWatch(qa);
  const boss3 = bossName(qa);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.floor') === 3 && boss3 !== '', `floor 3 has a boss (${boss3})`);
  qa.check(w3.labels.has('Floor 3 / 6') && w3.alert === `${boss3} approaches` && w3.bands, `the alert: "${w3.alert}", stripes ${w3.bands}`);
  qa.check(w3.warns === 3, `the alarm sounds three times (${w3.warns})`);
  const fullAlert = w3.alertTo - w3.alertFrom;
  qa.check(fullAlert >= 2.2, `the alert holds about 2.6 s at full animation (${fullAlert.toFixed(2)} s)`);
  qa.check(qa.lua1('local S = PP_NS.Screens.battle._state(); return S.banner.text:GetText()') === 'BOSS', 'the BOSS banner still plays after it');
  qa.check(walkRest(qa) === 'ok', `floor 3 at rest (${walkRest(qa)})`);
  const sound = qa.lua1('local k, id = PP_NS.Sound.Resolve("bossWarn"); return tostring(k) .. ":" .. tostring(id)');
  qa.check(sound !== 'nil:nil', `the alarm resolves (${sound})`);

  // Floor 3 -> 4: a click mid-walk skips to the committed floor.
  paceKillFloor(qa);
  const w4 = walkWatch(qa, { until: (s) => s.lab !== '' });
  qa.check(w4.stopped, 'the walk is under way');
  qa.clickRegion('PP_NS.Screens.battle._state().skip', 'the skip catcher');
  qa.advance(150);
  qa.check(!qa.battleBusy() && qa.lua1('return PuzzlesPeonsDB.run.floor') === 4, 'skipped onto floor 4');
  qa.check(walkRest(qa) === 'ok', `skipped: floor 4 at rest (${walkRest(qa)})`);

  // Floor 4 -> 5 (Gilnid): a /reload mid-alert resumes on the committed floor.
  paceKillFloor(qa);
  const w5 = walkWatch(qa, { until: (s) => s.alert !== '' });
  qa.check(w5.stopped, 'the alert is up before the /reload');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run.floor') === 5, 'after /reload: the battle on floor 5');
  qa.check(walkRest(qa) === 'ok', `after /reload: floor 5 at rest (${walkRest(qa)})`);

  // Floor 5 -> 6 on the Deadmines' painted layers (#60, Content/StageArt.lua): they scroll at their own speeds.
  // (The /reload above reloaded Content/StageArt.lua, so the entry may already be back.)
  qa.lua1('PP_NS.StageArt.deadmines = PP_NS.StageArt.deadmines or PP_PROBE.dmArt; PP_NS.Screens.battle._sync(false); return 1');
  const layered = qa.lua1(`local S = PP_NS.Screens.battle._state(); local n = 0
    for li = 1, 3 do for _, t in pairs(S.layerTex[li] or {}) do if t:IsShown() then n = n + 1 end end end
    return (S.layersPainted and 1 or 0) .. ":" .. (S.stageBg:IsShown() and 1 or 0) .. ":" .. n`);
  qa.check(/^1:0:\d+$/.test(layered) && Number(layered.split(':')[2]) >= 6, `the painted layers replace the tinted stage (${layered})`);
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().stageShade:IsShown()') === false, 'no shade over the painted layers');
  qa.check(qa.lua1(`local r, g, b = ${'PP_NS.Screens.battle._state()'}.stageBg:GetVertexColor(); return string.format("%.2f,%.2f,%.2f", r, g, b)`) === '0.55,0.52,0.68',
    'the hidden stage texture keeps the Deadmines tint');
  const before = qa.lua1('local S = PP_NS.Screens.battle._state(); local o = {} for li = 1, 3 do local _, _, _, x = S.layerTex[li][1]:GetPoint(1); o[li] = string.format("%.2f", x) end return table.concat(o, ",")');
  paceKillFloor(qa);
  const w6 = walkWatch(qa);
  const after = qa.lua1('local S = PP_NS.Screens.battle._state(); local o = {} for li = 1, 3 do local _, _, _, x = S.layerTex[li][1]:GetPoint(1); o[li] = string.format("%.2f", x) end return table.concat(o, ",")');
  qa.check(w6.painted && w6.xs.size >= 5 && w6.alert === `${bossName(qa)} approaches`, `the layered walk to the last boss (${w6.xs.size} positions, "${w6.alert}")`);
  // Far 0.25 x 400 = 100 px, middle 0.6 x 400 = 240 px (tiles 1024 wide), floor 400 px (tiles 512 wide): each left of where it was.
  const moved = after.split(',').map(Number).map((x, i) => Number(before.split(',')[i]) - x);
  const want = [100, 240, 400].map((d, i) => [d, [1024, 1024, 512][i]]);
  const okMove = moved.every((m, i) => Math.abs(((m % want[i][1]) + want[i][1]) % want[i][1] - want[i][0]) < 0.5);
  qa.check(okMove, `each layer moved by its own speed (${before} -> ${after})`);
  qa.check(walkRest(qa) === 'ok', `floor 6 at rest (${walkRest(qa)})`);
  qa.harvest('pace59 full');

  // Minimal: the walk is short and the alert is a brief flash with one alarm and no stripes.
  const q = new QA('pace59-minimal', { seed: 5902, uiScale: 1, anim: 'minimal' });
  q.chooseStarter('kobold');
  setupTeam(q, ['fire_elemental', 'water_elemental', 'earth_elemental', 'human_peasant', 'defias_bandit'], 30);
  q.startDungeon('deadmines');
  paceKillFloor(q); walkWatch(q);
  paceKillFloor(q);
  const m3 = walkWatch(q);
  const minAlert = m3.alertTo - m3.alertFrom;
  q.check(m3.alert !== '' && !m3.bands && m3.warns === 1 && minAlert <= 0.4, `minimal: a brief flash (${minAlert.toFixed(2)} s, stripes ${m3.bands}, ${m3.warns} alarm)`);
  q.check(walkRest(q) === 'ok', `minimal: floor 3 at rest (${walkRest(q)})`);
  q.harvest('pace59 minimal');
  qa.checks += q.checks; qa.failed += q.failed; qa.failures.push(...q.failures);
  ctx.info.push(`alert full ${fullAlert.toFixed(2)} s, minimal ${minAlert.toFixed(2)} s; walk bob ${w2.bob} px`);
});

// ---- #64 stages inside dungeons. A new profile meets Elwynn as four stages: the card's "Stage 1/4" chip opens the stage
// list, stage 1 is the only one open, its first clear pays a Candle and opens stage 2, Run again replays the stage, the
// main stage waits for every stage before it, Heroic stays on the main stage, and a locked dungeon's list says why.
const stagesScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 6401 + (scale === 1 ? 0 : 1), uiScale: scale });
  const H = 'PP_PROBE.screens.home';
  const P = `${H}.stagePanel`;
  qa.chooseStarter('kobold');
  const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
  const cellOf = (key) => qa.homeCell(key);
  const e = cellOf('elwynn');
  qa.check(!!e, 'the Elwynn card is listed');
  const chip = `${H}.list.cells[${e}].stagesChip`;
  qa.check(qa.lua1(`return ${chip}:IsShown() and ${chip}.label:GetText()`) === 'Stage 1/4', 'a new profile: the Elwynn card reads "Stage 1/4"');
  qa.check(/First clear: 1 Candle and a bonus/.test(plain(qa.lua1(`return ${H}.list.cells[${e}].state:GetText()`))),
    'its state line says what the first stage pays');
  qa.check(/^Start Elwynn Forest: Northshire Valley \| Stage 1 of 4\./.test(qa.tipOf(`${H}.list.cells[${e}].start`)),
    `the Start tooltip names the stage (${qa.tip().slice(0, 80)})`);
  qa.check(/^Stages \| Elwynn Forest is 4 stages, played in order\./.test(qa.tipOf(chip)), `the chip explains the stages (${qa.tip().slice(0, 80)})`);
  qa.unhover();

  // The chip opens the list; the wheel does not scroll the dungeon list under it, and the "more" tabs go away.
  qa.clickRegion(chip, 'Stage 1/4 chip');
  qa.check(qa.lua1(`return ${P} ~= nil and ${P}:IsShown() and ${H}.stagesOpen`) === 'elwynn', 'the chip opens Elwynn\'s stage list');
  const rows = () => qa.lua1(`local o = {} for i, r in ipairs(${P} and ${P}.rows or {}) do if r:IsShown() then
      o[#o + 1] = r.stage.key .. ":" .. r.start.label:GetText() .. ":" .. (r.tick:IsShown() and "tick" or "-") end end return table.concat(o, " ")`);
  qa.check(rows() === 'northshire:Start:- fargodeep:Locked:- crystal_lake:Locked:- elwynn:Locked:-', `one open stage, three locked (${rows()})`);
  qa.check(qa.lua1(`return ${H}.list.more[1]:IsShown() or ${H}.list.more[2]:IsShown()`) === false, 'the "N more" tabs hide while the list covers the cards');
  const off = qa.lua1(`return ${H}.list.offset`);
  qa.wheel(P, -1, 2);
  qa.check(qa.lua1(`return ${H}.list.offset`) === off, 'the wheel over the stage list leaves the dungeon list alone');
  qa.check(/^Fargodeep Mine \|.*Stage 2 of 4\..*Clear Northshire Valley first\./.test(qa.tipOf(`${P}.rows[2]`)), `a locked row says what opens it (${qa.tip().slice(0, 90)})`);
  qa.check(/^Northshire Valley \|.*First clear bonus: 10 XP, 30 gold and 1 Candle\./.test(qa.tipOf(`${P}.rows[1]`)), `an open row says what it pays (${qa.tip().slice(0, 90)})`);
  qa.unhover();
  qa.clickRegion(`${P}.rows[2].start`, 'a locked stage\'s button');
  qa.check(!qa.runExists() && qa.containing('Clear Northshire Valley first.').length > 0, 'a locked stage does not start; the message says why');

  // Stage 1 from its row: the tutorial run, a /reload keeps the stage, the first clear opens stage 2.
  qa.clickRegion(`${P}.rows[1].start`, 'Northshire Valley Start');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && qa.lua1('local r = PuzzlesPeonsDB.run; return r.stage .. ":" .. r.floors .. ":" .. tostring(r.tutorial ~= nil)') === 'northshire:3:true',
    'Start on the row plays Northshire Valley (3 floors, the tutorial)');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().zoneText:GetText()') === 'Elwynn Forest: Northshire Valley' ||
    qa.lua1('return PP_NS.Screens.battle._state().zoneText:GetText()') === 'Northshire Valley', 'the battle header names the stage');
  qa.drag(qa.plan()); qa.settle();
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.stage') === 'northshire', 'a /reload keeps the stage run');
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `Northshire Valley won (got ${r1.result})`);
  qa.check(qa.lua1('return PP_PROBE.screens.results.dungeon:GetText()') === 'Elwynn Forest: Northshire Valley', 'the result names the stage');
  qa.check(qa.containing('Next stage open: Fargodeep Mine').length === 1, 'the result says the next stage is open');
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.lastResult; local c = r.currency; return c and c.grants[1].source .. ":" .. c.grants[1].amount') === 'firstClear:1',
    'the stage\'s first clear paid 1 Candle');
  // Run again replays the same stage; its second clear pays no first clear.
  qa.leaveResults('Run again');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.stage') === 'northshire', 'Run again replays Northshire Valley');
  const r2 = qa.playRun({ stats: ctx.stats });
  qa.check(r2.result === 'victory' && qa.lua1('return PuzzlesPeonsDB.lastResult.firstClear') === false, 'a replay is no first clear');
  qa.leaveResults('Continue');

  // Home (rebuilt by the /reload, so the list is closed): the card reads 2/4; its list has stage 1 ticked and stage 2
  // next; the Next line names it.
  const e1 = cellOf('elwynn');
  const chip1 = `${H}.list.cells[${e1}].stagesChip`;
  qa.check(qa.screen() === 'home' && qa.lua1(`return ${chip1}.label:GetText()`) === 'Stage 2/4', 'Home: the card reads "Stage 2/4"');
  qa.clickRegion(chip1, 'Stage 2/4 chip');
  qa.check(rows() === 'northshire:Replay:tick fargodeep:Start:- crystal_lake:Locked:- elwynn:Locked:-', `stage 1 ticked, stage 2 open (${rows()})`);
  qa.check(qa.lua1(`return ${P}.chip.label:GetText()`) === 'Stage 2/4', 'the list\'s chip reads 2/4');
  qa.check(/Best: \d+ turns/.test(plain(qa.lua1(`return ${P}.rows[1].detail:GetText()`))), 'the cleared row shows its best turns');
  qa.check(qa.containing('Next: Fargodeep Mine, stage 2 of 4 in Elwynn Forest.').length === 1, 'the Next line names the next stage (#81: no "Next stage:")');
  // The Supplies shop opens over the stage list.
  qa.clickRegion(`${H}.supplyButton`, 'Supplies over the stage list');
  qa.check(qa.lua1(`return ${H}.shop:IsVisible() and ${H}.shop:GetFrameLevel() > ${P}:GetFrameLevel()`) === true, 'the shop draws over the stage list');
  qa.mustClickText('Done');
  qa.clickRegion(`${P}.chip`, 'the list\'s chip');
  qa.check(qa.lua1(`return ${P}:IsShown()`) === false && qa.lua1(`return ${chip1}.label:GetText()`) === 'Stage 2/4', 'the chip closes the list; the card reads 2/4');

  // Stages 2 and 3 cleared from Lua: the card's Start plays the main stage (the dungeon as it was).
  qa.lua1('local s = PuzzlesPeonsDB.profile.dungeons.elwynn.stages; s.fargodeep = { clears = 1 }; s.crystal_lake = { clears = 1 }; return 1');
  qa.startDungeon('elwynn');
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.run; return tostring(r.stage) .. ":" .. r.floors') === 'nil:4', 'then the card plays the main stage, 4 floors');
  qa.check(qa.lua1('return PP_NS.Screens.battle._state().zoneText:GetText()') === 'Elwynn Forest', 'the main stage\'s header is the dungeon');
  const r3 = qa.playRun({ stats: ctx.stats });
  qa.check(r3.result === 'victory' && qa.lua1('return PuzzlesPeonsDB.profile.dungeons.westfall.unlocked') === true, `the main stage opens Westfall (got ${r3.result})`);
  qa.leaveResults('Continue');

  // The Heroic face is the main stage only: no chip. The Westfall card starts at its first stage.
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.medals.elwynn = p.medals.elwynn or {}; p.medals.elwynn.cleared = true; PP_NS.UI.Refresh(); return 1');
  qa.clickText('Team'); qa.advance(200); qa.clickText('Dungeons'); qa.advance(200);
  const e2 = cellOf('elwynn');
  qa.clickRegion(`${H}.list.cells[${e2}].mode.halves[2]`, 'Elwynn Heroic switch');
  qa.check(qa.lua1(`return ${H}.list.cells[${e2}].stagesChip:IsShown()`) === false, 'the Heroic face has no stage chip');
  qa.clickRegion(`${H}.list.cells[${e2}].mode.halves[1]`, 'Elwynn Normal switch');
  qa.check(qa.lua1(`return ${H}.list.cells[${e2}].stagesChip.label:GetText()`) === 'Stage 4/4', 'the normal face reads 4/4 when every stage is cleared');
  const w = cellOf('westfall');
  qa.check(qa.lua1(`return ${H}.list.cells[${w}].stagesChip.label:GetText()`) === 'Stage 1/4', 'Westfall starts at its first stage');

  // A locked dungeon's list: every row locked, the first names the dungeon to clear.
  const dm = cellOf('deadmines');
  qa.clickRegion(`${H}.list.cells[${dm}].stagesChip`, 'Deadmines chip');
  qa.check(rows() === 'the_mine:Locked:- foundry:Locked:- ironclad_cove:Locked:- deadmines:Locked:-', `a locked dungeon's stages are all locked (${rows()})`);
  // #69: Ragefire Chasm now opens the Deadmines.
  qa.check(/Clear Ragefire Chasm first/.test(plain(qa.lua1(`return ${P}.rows[1].detail:GetText()`))), 'and say which dungeon opens them');
  qa.clickRegion(`${P}.chip`, 'Deadmines list chip');
  // The longest stage name in a run: the battle header, the Continue banner and the Settings run line fit (textfit reads them).
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    for _, k in ipairs({ "westfall", "deadmines", "shadowfang" }) do p.dungeons[k] = p.dungeons[k] or {}; p.dungeons[k].unlocked = true; p.dungeons[k].clears = 1 end
    p.dungeons.blackfathom = { unlocked = true, clears = 0 }; PP_PROBE.setLevels(22); return 1`);
  qa.startDungeon('blackfathom');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'forgotten_pool', 'the Blackfathom card plays The Forgotten Pool');
  const zone = qa.lua1('local t = PP_NS.Screens.battle._state().zoneText; return t:GetText()');
  qa.check(zone === 'Blackfathom Deeps: The Forgotten Pool' || zone === 'The Forgotten Pool', `the battle header names the stage (${zone})`);
  qa.mustClickText('Menu'); qa.advance(300);
  const banner = qa.lua1(`return ${H}.continue.label:GetText()`);
  qa.check(banner === 'Continue run: The Forgotten Pool (floor 1 of 3)', `the Continue banner names the stage (${banner})`);
  qa.check(qa.lua1(`local l = ${H}.continue.label; return l:GetStringWidth() <= ${H}.continue:GetWidth() - 8`) === true, 'and fits its button');
  qa.mustClickText('Settings'); qa.advance(300);
  qa.check(qa.containing('The Forgotten Pool').length >= 1, 'Settings names the stage run');
  qa.clickText('Dungeons'); qa.advance(200);
  qa.checkIdle('home idle after the stage list');
  ctx.info.push(`stage runs ${r1.moves}/${r2.moves} moves, main ${r3.moves}`);
};
scenario('stages', 'STAGES (#64) through the real UI: a new profile\'s "Stage 1/4" chip opens the stage list (one open row, three locked, the wheel and "more" tabs held back, row tooltips); a locked row refuses; stage 1 plays from its row with the tutorial, survives /reload, its first clear pays 1 Candle and opens stage 2 (result title and news); Run again replays the stage; Home keeps the list open with a tick and best turns, the Next line names stage 2; with the stages cleared the card plays the main stage, which opens Westfall; the Heroic face has no chip; a locked dungeon\'s list says why', (ctx) => stagesScenario(ctx, 1));
scenario('stagesSmall', 'the same at UI scale 0.64', (ctx) => stagesScenario(ctx, 0.64));

scenario('rank65', 'Adventurer Rank, offline Rested, Results and the added loadout and team slots', (ctx) => {
  const qa = ctx.make({ seed: 6501, anim: 'minimal' });
  qa.chooseStarter('kobold');
  const bar = 'PuzzlesPeonsFrame.adventurerRank';
  qa.check(qa.exact('Rank 1').length === 1, 'Home starts at Rank 1');
  qa.check(qa.tipOf(bar).includes('Rank 5 unlocks +1 Candle'), 'the rank tooltip names the first milestone');
  qa.unhover();
  // #64: the Elwynn card plays its main stage (the 340 base XP below is the main stage's).
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; PP_PROBE.clearStages("elwynn")
    p.adventurerRank.xp = PP_NS.Rank.threshold(20) - 150; return 1`);
  qa.w.logout();
  qa.w.advanceServerTime(8 * 3600);
  qa.w.boot(true);
  qa.open();
  qa.check(qa.exact('Rank 19').length === 1 && qa.lua1(`return ${bar}.rested:IsVisible()`), 'eight hours away shows the blue Rested segment');
  const tip = qa.tipOf(bar);
  qa.check(tip.includes('1 / 3 Rested runs') && tip.includes('+1 supply slot'), 'the tooltip names the Rested reserve and supply slot milestone');
  qa.unhover();
  qa.startDungeon('elwynn');
  for (let i = 0; i < 4 && qa.screen() === 'battle'; i++) {
    paceKillFloor(qa);
    qa.settle();
  }
  qa.check(qa.screen() === 'results', 'the rested run reaches Results');
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; return r and r.xp == 510 and r.adventurerRank.xp == 680`), '340 base XP pays 510 creature XP and 680 Rank EXP');
  const news = qa.lua1(`return ${RES}.news[1].text:GetText()`) || '';
  // #83: the steeper curve stops this run's 680 Rank EXP at Rank 20 (it reached 21 before), the supply milestone's rank.
  qa.check(news.includes('Adventurer Rank 20!') && news.includes('+1 Candle') && news.includes('+1 supply slot'), `Results shows the rank and milestone reward (${news})`);
  qa.check(qa.tipOf(`${RES}.xpTip`).includes('+680 Adventurer Rank EXP'), 'the XP tooltip explains the Rested award');
  qa.unhover();
  // The Candles line names every Candle the run paid, the rank milestone's too, and its total is the balance rise.
  const rankCandles = plain(qa.lua1(`return ${RES}.candlesBox:IsVisible() and ${RES}.candlesBox.text:GetText() or ""`));
  qa.check(/^[+]\d+ Candles?:  .*rank 1/.test(rankCandles), `the Candles line lists the rank milestone's Candle (${rankCandles})`);
  qa.check(qa.lua1(`local c = PuzzlesPeonsDB.lastResult.currency; local n = 0; for _, g in ipairs(c.grants) do n = n + g.amount end
    return c.total == n and c.balance == PP_NS.Economy.balance(PuzzlesPeonsDB)`) === true, 'the total is the sum of the grants and the balance');
  qa.check(qa.lua1(`local fs = ${RES}.candlesBox.text; return fs:IsVisible() and not fs:IsTruncated()`) === true, 'and the Candles line is not cut off');
  qa.check(qa.lua1(`local p = PuzzlesPeonsDB.profile; local n = 0; for _, row in ipairs(p.economy.log) do
    if row.s == "rank" then n = n + row.a end end; return n`) === 1, 'the milestone is credited once to the ledger');
  qa.reload(cov);
  qa.open();
  qa.check(qa.screen() === 'results' && qa.lua1(`return ${RES}.news[1].text:GetText()`) === news, 'Results survives reload without another grant');
  qa.leaveResults();
  qa.check(!qa.lua1(`return ${bar}.rested:IsVisible()`) && qa.lua1(`return ${HOME}.wells[3]:IsVisible()`), 'Rested is spent and Home shows the third supply well');
  qa.clickRegion(`${HOME}.supplyButton`, 'Supplies');
  qa.check(qa.lua1(`return ${HOME}.shop.slots[3].name:GetText()`) === 'Empty slot', 'the shop has a third empty slot');
  qa.esc();
  if (!qa.shown()) qa.open();
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.bag = { elixir_of_the_mongoose = 1, minor_healing_potion = 1, frost_oil = 1 }
    PP_NS.Game.setLoadout(PuzzlesPeonsDB, { "elixir_of_the_mongoose", "minor_healing_potion", "frost_oil" }); PP_NS.UI.Refresh(); return 1`);
  qa.clickRegion(`${HOME}.supplyButton`, 'Supplies');
  qa.check(qa.lua1(`return ${HOME}.shop.slots[3]:IsVisible()`), 'the shop displays the third packed supply');
  qa.esc();
  if (!qa.shown()) qa.open();
  qa.startDungeon('elwynn');
  const supply = 'PP_NS.Screens.battle._state().supplyBtns[3]';
  qa.check(qa.lua1(`return ${supply}:IsVisible()`), 'the third supply appears in battle');
  qa.clickRegion(supply, 'third supply');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.supplies[3].used'), 'the third supply can be used');

  // Set up a rank-30 profile with six saved teams to exercise the strip at its widest.
  qa.lua1(`local db = PuzzlesPeonsDB; local p = db.profile; db.run = nil
    p.adventurerRank.xp = PP_NS.Rank.threshold(30)
    for i = 2, 6 do PP_NS.Game.copyTeam(db, 1, i) end
    PP_NS.UI.Show("team"); return 1`);
  qa.check(qa.lua1(`local f = ${TEAMS}; return f.tabs:GetRight() < f.clearTeam:GetLeft()
    and f.tactics.badge:IsVisible() and f.clearTeam:GetRight() < f.tactics.badge:GetLeft()`), 'the seventh free tab, Clear and the badge fit on one row');
  qa.clickRegion(`${TEAMS}.tabs.tabs[7]`, 'seventh team tab');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.activeTeam') === 7, 'the seventh team can be saved and selected');
  qa.check(qa.lua1(`return ${TEAMS}.tabs:GetRight() < ${TEAMS}.clearTeam:GetLeft()`), 'the full team strip fits beside Clear');

  // A pre-Rank save is granted all earned Candles in one ledger entry.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.adventurerRank = nil
    p.dungeons.elwynn.clears = 1; p.dungeons.westfall.clears = 1
    for _, e in pairs(p.collection) do e.level = 10 end
    return 1`);
  qa.reload(cov);
  qa.open();
  const welcome = `local rows = PuzzlesPeonsDB.profile.economy.log; local n, a = 0, 0
    for _, row in ipairs(rows) do if row.s == "rankWelcome" then n = n + 1; a = a + row.a end end
    return n == 1 and a >= 2`;
  qa.check(qa.lua1(welcome), 'one Welcome back grant covers the legacy milestones');
  qa.reload(cov);
  qa.check(qa.lua1(welcome), 'reload leaves the Welcome back grant alone');
});

scenario('stage60', 'THE PAINTED STAGES (#60) through the real UI: every dungeon\'s run shows its own three painted layers (far, mid, floor) with no shade over them, each at the start of its tile on floor 1, where the dungeon paints its landmark; after a walk the scenery has moved on, and the next run starts back at the landmark', (ctx) => {
  const qa = ctx.make({ seed: 6001, uiScale: 1 });
  qa.chooseStarter('kobold');
  setupTeam(qa, ['fire_elemental', 'water_elemental', 'earth_elemental', 'human_peasant', 'defias_bandit'], 30);
  // #64: setupTeam's unlockAll clears every lead-up stage; drop those records so each card plays its first stage.
  qa.lua1('local p = PuzzlesPeonsDB.profile; for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = p.dungeons[k] or { clears = 0 }; p.dungeons[k].unlocked = true; p.dungeons[k].stages = nil end; return 1');
  const xs = () => qa.lua1(`local S = PP_NS.Screens.battle._state(); local o = {}
    for li = 1, #S.layers do local _, _, _, x = S.layerTex[li][1]:GetPoint(1); o[li] = string.format("%.1f", x) end return table.concat(o, ",")`);
  const keys = qa.lua1('return table.concat(PP_NS.DungeonOrder, ",")').split(',');
  const zones = qa.lua1(`local n = 0
    for _, k in ipairs(PP_NS.DungeonOrder) do if PP_NS.Dungeons[k].kind == "zone" then n = n + 1 end end
    return n`);
  qa.check(keys.length === 21 + zones, `twenty-one dungeons (#76: Wailing Caverns, #77: Razorfen Kraul, #85: the four Scarlet wings, #86: the Downs and Uldaman, #91: Zul'Farrak and Maraudon, #92: the Sunken Temple and Blackrock Depths) plus ${zones} zones (${keys.length})`);
  qa.check(keys.includes('razorfen_kraul'), 'the painted-stage sweep includes Razorfen Kraul');
  for (const key of keys) {
    if (!qa.startDungeon(key)) { if (qa.runExists()) { abandonRun(qa); qa.leaveResults('Continue'); } continue; }
    const look = qa.lua1(`local S = PP_NS.Screens.battle._state(); local o = {}
      for li, l in ipairs(S.layers) do o[li] = (l.tex:match("([%w_]+)$") or "?") .. (S.layerTex[li][1]:IsShown() and "" or "(hidden)") end
      return (S.layersPainted and "painted" or "fallback") .. ":" .. (S.stageShade:IsShown() and "shade" or "clear") .. ":" .. table.concat(o, ",")`);
    qa.check(look === `painted:clear:${key}_far,${key}_mid,${key}_floor`, `${key}: its own painted layers, no shade (${look})`);
    qa.check(xs() === '0.0,0.0,0.0', `${key}: floor 1 shows the start of every layer (${xs()})`);
    // #64: a new profile's card plays the dungeon's first stage, so this is a stage run on its parent dungeon's art.
    const stageKey = qa.lua1('return tostring(PuzzlesPeonsDB.run.stage)');
    qa.check(key === 'proving_grounds' || stageKey !== 'nil', `${key}: the card played a lead-up stage (${stageKey})`);
    if (key === 'deadmines') {
      // One walk moves the far wall 0.25 x 400, the props 0.6 x 400 and the floor 400 px (tiles 1024, 1024, 512 wide).
      paceKillFloor(qa);
      walkWatch(qa);
      qa.check(qa.lua1('return PuzzlesPeonsDB.run.floor') === 2 && xs() === '-100.0,-240.0,-400.0', `deadmines: after the walk the scenery has moved on one walk (${xs()})`);
      // A click mid-walk skips to floor 3 with the scenery two walks in.
      paceKillFloor(qa);
      walkWatch(qa, { until: (st) => st.lab !== '' });
      qa.clickRegion('PP_NS.Screens.battle._state().skip', 'the skip catcher');
      qa.advance(300);
      qa.check(qa.lua1('return PuzzlesPeonsDB.run.floor') === 3 && xs() === '-200.0,-480.0,-288.0', `deadmines: skipped mid-walk, two walks in (${xs()})`);
      // #64: the next stage and the main stage start on floor 1 at the landmark too, on the Deadmines' layers.
      abandonRun(qa);
      qa.leaveResults('Continue');
      for (const [setup, want] of [[`local p = PuzzlesPeonsDB.profile.dungeons.deadmines; p.stages = p.stages or {}
          p.stages[PP_NS.Stages.list("deadmines")[1].key] = { clears = 1 }; return 1`, 'stage 2'],
        ['PP_PROBE.clearStages("deadmines"); return 1', 'the main stage']]) {
        qa.lua1(setup);
        qa.check(qa.startDungeon('deadmines'), `deadmines: ${want} starts`);
        const at = qa.lua1(`local r = PuzzlesPeonsDB.run; local S = PP_NS.Screens.battle._state()
          return tostring(r.stage) .. ":" .. r.floor .. ":" .. (S.layers[1].tex:match("([%w_]+)$") or "?")`);
        qa.check(at.endsWith(':1:deadmines_far') && xs() === '0.0,0.0,0.0', `deadmines ${want}: floor 1 at the landmark (${at}; ${xs()})`);
        if (want === 'the main stage') qa.check(at.startsWith('nil:'), `the main stage has no stage key (${at})`);
        abandonRun(qa);
        qa.leaveResults('Continue');
      }
      continue;
    }
    abandonRun(qa);
    qa.leaveResults('Continue');
  }
  qa.harvest('stage60');
});

// ---- Integration of #64 and #65: a lead-up stage's first clear that also raises the Adventurer Rank and opens the next
// stage, played through the real core, then the same result crowded with items; at UI scale 1.0 and 0.64. The rank line
// leads, "Next stage open" stays above the folded items, every news line ends inside the box and nothing reaches the buttons.
const waveNewsCheck = (qa, where) => {
  checkResultsFit(qa, where);
  const lines = qa.lua1(`local f = ${RES}; local o = {}
    for i, l in ipairs(f.news) do if l:IsVisible() then
      o[#o + 1] = l.text:GetText() .. "@" .. ((l.text:GetRight() <= f.newsBox:GetRight() + 0.5) and "in" or "OUT") end end
    return table.concat(o, " | ")`) || '';
  qa.check(!/@OUT/.test(lines), `${where}: every news line ends inside the box (${lines})`);
  return lines;
};
const waveScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 6601 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('kobold');
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    p.dungeons.elwynn.clears = 1; PP_PROBE.clearStages("elwynn"); p.dungeons.westfall = { unlocked = true, clears = 0 }
    p.medals.elwynn = { cleared = true }; PP_PROBE.setLevels(8)
    p.adventurerRank.xp = PP_NS.Rank.threshold(10) - 20; p.adventurerRank.rest = 8 * 3600; PP_NS.UI.Refresh(); return 1`);
  qa.startDungeon('westfall');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'molsen_farm', 'the Westfall card plays The Molsen Farm');
  for (let i = 0; i < 6 && qa.screen() === 'battle'; i++) { paceKillFloor(qa); qa.settle(); }
  qa.check(qa.screen() === 'results', 'the stage run reaches Results');
  qa.lua1(`${RES}.timeline:Finish(); return 1`); qa.advance(50); qa.unhover();
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; return r.stage == "molsen_farm" and r.firstClear and r.unlockedStage == "jangolode"
    and r.adventurerRank.from == 9 and r.adventurerRank.rank >= 10 and r.adventurerRank.teams == 1 and r.adventurerRank.rested`) === true,
    'a Rested stage first clear that crosses Rank 10 (a saved team) and opens Jangolode Mine');
  const real = waveNewsCheck(qa, 'stage first clear with a rank-up');
  // The Candles line under the totals names the stage's Candle and the rank milestone's, and adds up to the balance.
  const realCandles = plain(qa.lua1(`return ${RES}.candlesBox:IsVisible() and ${RES}.candlesBox.text:GetText() or ""`));
  qa.check(/^[+]\d+ Candles?:  first clear 1, (first win (today )?2, )?rank 1$/.test(realCandles),
    `the Candles line names the first clear and the rank milestone (${realCandles})`);
  qa.check(qa.lua1(`local fs = ${RES}.candlesBox.text; return fs:IsVisible() and not fs:IsTruncated()`) === true, 'and the Candles line is not cut off');
  qa.check(qa.lua1(`local c = PuzzlesPeonsDB.lastResult.currency; local n = 0; for _, g in ipairs(c.grants) do n = n + g.amount end
    return c.total == n and c.balance == PP_NS.Economy.balance(PuzzlesPeonsDB)`) === true, 'its total is the sum of its grants and the balance');
  ctx.info.push(`candles: ${realCandles}`);
  qa.check(/^Adventurer Rank 1\d! \+1 Candle, \+1 team slot@/.test(real) && /Next stage open: Jangolode Mine/.test(real), `the rank line leads and the next stage is named (${real})`);
  qa.check(/First clear bonus collected!/.test(qa.tipOf(`${RES}.news[1]`)), 'the rank line\'s tooltip carries the first clear bonus');
  qa.unhover();
  ctx.info.push(`news: ${real}`);
  qa.leaveResults('Continue');
  // The same result with every item kind: the items fold, the rank and stage lines stay.
  showResult(qa, `r.result = "victory"; r.dungeon = "westfall"; r.stage = "molsen_farm"; r.unlockedStage = "jangolode"; r.firstClear = true
    r.hp = 900; r.xp = 640; r.gold = 210; r.recap.lastHit = nil
    r.adventurerRank = { from = 9, rank = 10, xp = 860, rested = true, candles = 1, teams = 1, supplies = 0 }
    r.items = { "frost_essence", "holy_essence", "fire_essence", "latent_hp", "latent_killer_beast", "idol_of_awakening", "idol_of_awakening" }
    r.currency = { total = 2, balance = 12, grants = { { source = "firstClear", amount = 1, detail = "westfall:molsen_farm" }, { source = "rank", amount = 1, detail = "10" } } }`);
  const crowded = waveNewsCheck(qa, 'a crowded stage first clear with a rank-up');
  qa.check(/^Adventurer Rank 10!/.test(crowded) && /Next stage open: Jangolode Mine/.test(crowded) && /Also: /.test(crowded),
    `crowded: rank first, the next stage kept, the items folded (${crowded})`);
  ctx.info.push(`crowded: ${crowded}`);
  qa.leaveResults();
  // A full column: five own members with level-ups, camp level-ups, two recruits, contract progress, supplies, the first
  // clear and the daily Candles, and the items. The news box shrinks; the rank line stays first and whatever gives way
  // (the stage line included) is listed in a tooltip.
  setupTeam(qa, ['fire_elemental', 'water_elemental', 'earth_elemental', 'human_peasant', 'defias_bandit'], 12);
  showResult(qa, `r.result = "victory"; r.dungeon = "westfall"; r.stage = "molsen_farm"; r.unlockedStage = "jangolode"; r.firstClear = true
    r.floor = 3; r.floors = 3; r.hp = 900; r.xp = 640; r.gold = 210; r.recap.lastHit = nil
    r.adventurerRank = { from = 9, rank = 10, xp = 860, rested = true, candles = 1, teams = 1, supplies = 0 }
    r.levelUps = {}
    for i = 1, 5 do local uid = team[i]; if uid then r.levelUps[#r.levelUps + 1] = { uid = uid, key = p.collection[uid].key, from = 12, level = 13 } end end
    local a = ns.Profile.recruit(p, "defias_pillager", r.runId); a.key = "defias_pillager"
    local b = ns.Profile.recruit(p, "murloc_forager", r.runId); b.key = "murloc_forager"
    r.recruits = { a, b }
    r.contract = { key = "kobold_miner", progress = 2, need = 3, gained = 1, completed = false }
    r.camp = { xp = 90, count = 4, levelUps = { { uid = a.uid, key = "defias_pillager", from = 1, level = 3 } } }
    r.supplies = { used = { "frost_oil" }, returned = { "minor_healing_potion" } }
    r.items = { "frost_essence", "holy_essence", "latent_hp", "idol_of_awakening", "idol_of_awakening" }
    r.currency = { total = 4, balance = 14, grants = { { source = "firstClear", amount = 1, detail = "westfall:molsen_farm" }, { source = "daily", amount = 2 }, { source = "rank", amount = 1, detail = "10" } } }`);
  const full = waveNewsCheck(qa, 'a full column: stage first clear, rank-up, team, recruits, contract');
  const lay = qa.lua1(`local l = ${RES}.layout; return string.format("room %d, compact %s, brief %s, candlesFolded %s", l.room or -1, tostring(l.compact), tostring(l.brief), tostring(l.candlesFolded))`);
  qa.check(/^Adventurer Rank 10!/.test(full), `full: the rank line leads (${full})`);
  const shown = full.split(' | ').length;
  if (!/Next stage open: Jangolode Mine/.test(full)) {
    const tips = qa.lua1(`local o = {} for i, l in ipairs(${RES}.news) do if l:IsVisible() then o[#o + 1] = tostring(i) end end return table.concat(o, ",")`).split(',');
    let found = false;
    for (const i of tips) { if (/Next stage open: Jangolode Mine/.test(qa.tipOf(`${RES}.news[${i}]`))) found = true; qa.unhover(); }
    qa.check(found, `full: "Next stage open" gave way into a tooltip (${full})`);
  }
  ctx.info.push(`full (${lay}, ${shown} lines): ${full}`);
  qa.leaveResults();
  qa.checkIdle('home idle after the results');
};
scenario('wave3', 'INTEGRATION (#64 + #65) through the real core: a Rested stage first clear that reaches Rank 10 and opens the next stage; the rank line leads, "Next stage open" stays, the first clear bonus moves to the rank line\'s tooltip, a crowded copy folds its items, and every news line ends inside the box', (ctx) => waveScenario(ctx, 1));
scenario('wave3Small', 'the same at UI scale 0.64', (ctx) => waveScenario(ctx, 0.64));

// ---- Veterans keep their stage Candles (follow-up to #64/#65): a v9 save that cleared Elwynn meets Save v10, which opens
// its lead-up stages without marking them cleared. Home lists them open with no tick and "First clear: 1 Candle", the card
// still plays the main stage, Rank is not converted again, and the first real win of one stage pays its Candle (counted
// in the Results line with the rank milestone's), shows its tick and does not announce "Next stage open" a second time.
const veteranScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 6701 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('kobold');
  const H = 'PP_PROBE.screens.home';
  const P = `${H}.stagePanel`;
  const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    p.dungeons.elwynn = { unlocked = true, clears = 1, best = 9 }; p.dungeons.elwynn.stages = nil
    p.dungeons.westfall = { unlocked = true, clears = 0 }
    p.medals.elwynn = { cleared = true }; PP_PROBE.setLevels(8)
    p.adventurerRank.xp = PP_NS.Rank.threshold(10) - 20
    PuzzlesPeonsDB.version = 9; return 1`);
  const rankXp = qa.lua1('return PuzzlesPeonsDB.profile.adventurerRank.xp');
  const balance0 = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.version') === qa.lua1('return PP_NS.Save.CURRENT'), 'the v9 save migrated');
  // #83: save v13 moves a pre-v13 rank onto the new curve (Rank.fromV12, same rank and share); the back-fill adds nothing to it.
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.adventurerRank.xp') === qa.lua1(`return (PP_NS.Rank.fromV12(${rankXp}))`), 'the back-fill added no Rank EXP');
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === balance0, 'and no Candles');
  qa.check(qa.lua1(`local s = PuzzlesPeonsDB.profile.dungeons.elwynn.stages.northshire
    return s.clears == 0 and s.backfilled == true`) === true, 'the stage records are back-filled, not cleared');
  const e = qa.homeCell('elwynn');
  const chip = `${H}.list.cells[${e}].stagesChip`;
  qa.check(qa.lua1(`return ${chip}.label:GetText()`) === 'Stage 4/4', 'the card still plays the main stage (Stage 4/4)');
  qa.clickRegion(chip, 'Stage 4/4 chip');
  const rows = () => qa.lua1(`local o = {} for i, r in ipairs(${P} and ${P}.rows or {}) do if r:IsShown() then
      o[#o + 1] = r.stage.key .. ":" .. r.start.label:GetText() .. ":" .. (r.tick:IsShown() and "tick" or "-") end end return table.concat(o, " ")`);
  qa.check(rows() === 'northshire:Start:- fargodeep:Start:- crystal_lake:Start:- elwynn:Replay:tick',
    `three open stages with no tick and the main stage ticked (${rows()})`);
  qa.check(/First clear: .*1 Candle/.test(plain(qa.lua1(`return ${P}.rows[1].detail:GetText()`))), 'an open back-filled row says "First clear: 1 Candle"');
  qa.check(/^Northshire Valley \|.*First clear bonus: 10 XP, 30 gold and 1 Candle\./.test(qa.tipOf(`${P}.rows[1]`)),
    `its tooltip says what the first clear pays (${qa.tip().slice(0, 90)})`);
  qa.unhover();
  qa.check(qa.lua1(`return ${P}.rows[3].start.label:GetText()`) === 'Start', 'a later stage can start without the ones before it');
  // The first real win of Northshire Valley (a Rank 10 crossing): its Candle and the rank milestone's on one line.
  qa.clickRegion(`${P}.rows[1].start`, 'Northshire Valley Start');
  qa.advance(1500);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'northshire', 'Start on the row plays Northshire Valley');
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `Northshire Valley won (got ${r1.result})`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; return r.firstClear == true and r.unlockedStage == nil and r.currency.grants[1].source == "firstClear"
    and r.currency.grants[1].amount == 1 and r.currency.grants[1].detail == "elwynn:northshire"`) === true,
    'the first real win pays the stage\'s first clear (1 Candle) and unlocks nothing: the next stage was open');
  qa.check(qa.containing('Next stage open').length === 0, 'the result does not announce a next stage');
  qa.check(qa.lua1(`local c = PuzzlesPeonsDB.lastResult.currency; local n = 0; for _, g in ipairs(c.grants) do n = n + g.amount end
    return c.total == n and PP_NS.Economy.balance(PuzzlesPeonsDB) == ${balance0} + c.total`) === true,
    'the Candles line adds up to the balance rise');
  // Run again replays the stage: a second win pays no first clear and no stage Candle.
  qa.leaveResults('Run again');
  const r2 = qa.playRun({ stats: ctx.stats });
  qa.check(r2.result === 'victory' && qa.lua1('return PuzzlesPeonsDB.lastResult.firstClear') === false, 'a second win is no first clear');
  qa.check(qa.lua1(`local c = PuzzlesPeonsDB.lastResult.currency; if not c then return true end
    for _, g in ipairs(c.grants) do if g.source == "firstClear" then return false end end return true`) === true, 'and pays no stage Candle');
  qa.leaveResults('Continue');
  qa.clickRegion(`${H}.list.cells[${qa.homeCell('elwynn')}].stagesChip`, 'Stage chip');
  qa.check(rows() === 'northshire:Replay:tick fargodeep:Start:- crystal_lake:Start:- elwynn:Replay:tick', `the won stage ticks, the others stay open (${rows()})`);
  qa.checkIdle('home idle after the veteran stage wins');
  ctx.info.push(`veteran stage wins ${r1.moves}/${r2.moves} moves`);
};
scenario('veteran', 'VETERAN STAGES (#64 follow-up) through the real UI: a v9 save that cleared Elwynn meets Save v10; its lead-up stages are open with no tick and "First clear: 1 Candle", the card plays the main stage, no Rank EXP or Candles from the back-fill; a first real win pays 1 Candle, ticks, announces no "Next stage open" and adds up with the rank milestone on the Candles line', (ctx) => veteranScenario(ctx, 1));
scenario('veteranSmall', 'the same at UI scale 0.64', (ctx) => veteranScenario(ctx, 0.64));

// #69: Ragefire Chasm and the Stockade through the real UI. A v10 save past Westfall and Blackfathom meets Save v11: both
// dungeons open at their first stage with nothing granted, and every dungeon it had open stays open. The cards sit in
// the chain (Ragefire after Westfall, the Stockade after Blackfathom) with their stage lists; a Ragefire stage's first
// clear pays its Candle and opens the next stage; a Stockade floor opens with cell doors (padlocks on screen are the
// core's), and a clearing move opens every cell, after which the view's padlocks are the next floor's doors.
const dungeons69Scenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 6901 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('murloc');
  const H = 'PP_PROBE.screens.home';
  const P = `${H}.stagePanel`;
  const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'murloc_forager', 'murloc_coastrunner', 'water_elemental'], 25);
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, k in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang", "blackfathom" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }; PP_PROBE.clearStages(k) end
    p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
    p.dungeons.ragefire, p.dungeons.stockade = nil, nil
    PuzzlesPeonsDB.version = 10; return 1`);
  const rankXp = qa.lua1('return PuzzlesPeonsDB.profile.adventurerRank.xp');
  const balance0 = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  qa.reload(cov); qa.open(); qa.settle();
  // #76: v12 follows v11 in the same load; the v11 step is what this checks.
  qa.check(qa.lua1('return PuzzlesPeonsDB.version') === qa.lua1('return PP_NS.Save.CURRENT') && qa.lua1('return PP_NS.Save.CURRENT') >= 11, 'the v10 save migrated through v11');
  qa.check(qa.lua1(`local d = PuzzlesPeonsDB.profile.dungeons
    return d.ragefire.unlocked == true and d.ragefire.clears == 0 and d.ragefire.stages == nil
      and d.stockade.unlocked == true and d.stockade.clears == 0 and d.stockade.stages == nil`) === true,
    'Ragefire Chasm and the Stockade are open, uncleared, with no stage record');
  qa.check(qa.lua1(`local p = PuzzlesPeonsDB.profile; for _, k in ipairs({ "deadmines", "shadowfang", "blackfathom", "gnomeregan" }) do
      if not PP_NS.Profile.isUnlocked(p, k) then return k end end return "all"`) === 'all', 'every dungeon the save had open stays open');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.adventurerRank.xp') === rankXp && qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === balance0,
    'the migration added no Rank EXP and no Candles');

  // ---- The cards in the chain and Ragefire's stage list.
  const rf = qa.homeCell('ragefire');
  qa.check(rf > 0 && rf === qa.homeCell('westfall') + 1, `the Ragefire card follows Westfall (${rf})`);
  qa.check(qa.lua1(`return ${H}.list.cells[${rf}].stagesChip.label:GetText()`) === 'Stage 1/3', 'it starts at Stage 1/3');
  qa.clickRegion(`${H}.list.cells[${rf}].stagesChip`, 'Ragefire stage chip');
  const rows = () => qa.lua1(`local o = {} for i, r in ipairs(${P} and ${P}.rows or {}) do if r:IsShown() then
      o[#o + 1] = r.stage.key .. ":" .. r.start.label:GetText() end end return table.concat(o, " ")`);
  qa.check(rows() === 'trogg_tunnels:Start searing_den:Locked ragefire:Locked', `one open stage, two locked (${rows()})`);
  qa.check(/First clear: .*1 Candle/.test(plain(qa.lua1(`return ${P}.rows[1].detail:GetText()`))), 'the open row says "First clear: 1 Candle"');
  // ---- A Ragefire stage, played from its row to its first clear.
  qa.clickRegion(`${P}.rows[1].start`, 'The Trogg Tunnels Start');
  qa.advance(1500);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'trogg_tunnels', 'Start on the row plays The Trogg Tunnels');
  qa.check(qa.containing('Ragefire Chasm: The Trogg Tunnels').length > 0, 'the battle header names the stage');
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `The Trogg Tunnels won (got ${r1.result})`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local g = r.currency and r.currency.grants or {}
    for _, x in ipairs(g) do if x.source == "firstClear" then return r.firstClear == true and r.unlockedStage == "searing_den" and x.amount == 1 and x.detail == "ragefire:trogg_tunnels" end end
    return false`) === true, "its first clear pays 1 Candle and opens The Searing Blade's Den");
  qa.check(qa.containing('Next stage open').length > 0, 'the result says the next stage is open');
  qa.leaveResults('Continue');

  // ---- The Stockade: after Blackfathom; a Long Hall run with its cell doors. Home kept Ragefire's list open: close it.
  if (qa.lua1(`return ${P} ~= nil and ${P}:IsShown()`) === true) qa.clickRegion(`${P}.chip`, 'close the stage list');
  const sk = qa.homeCell('stockade');
  qa.check(sk > 0 && sk === qa.homeCell('blackfathom') + 1, `the Stockade card follows Blackfathom (${sk})`);
  qa.clickRegion(`${H}.list.cells[${sk}].stagesChip`, 'Stockade stage chip');
  qa.check(rows() === 'long_hall:Start east_cells:Locked west_cells:Locked stockade:Locked', `the Stockade's four stages (${rows()})`);
  qa.clickRegion(`${P}.rows[1].start`, 'The Long Hall Start');
  qa.advance(1500);
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'long_hall', 'Start plays The Long Hall');
  qa.check(qa.lua1('return PP_NS.Board.lockedCount(PuzzlesPeonsDB.run.board)') >= 2, `the prisoners' cell doors locked orbs (${lockedList(qa)})`);
  qa.check(qa.lua1(VIEW_HAZARDS) === '', `the padlocks on screen are the core's (${qa.lua1(VIEW_HAZARDS)})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.stockade') === true, "the Stockade's first-floor hint was shown");
  // A clearing move with locks left on the board: the first enemy at 1 HP, the rest dead, a move that avoids the locks.
  qa.lua1(`local r = PuzzlesPeonsDB.run; local first = true
    for _, e in ipairs(r.enemies) do if not e.dead then if first then e.hp, e.def, first = 1, 0, false; e.recruit = nil else e.hp, e.dead = 0, true end end end
    r.board = PP_NS.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "IIHINL" })
    PP_NS.Board.lock(r.board, { 1, 2, 3, 4, 5, 6 })
    PP_NS.Screens.battle._sync(false); return 1`);
  const p0 = qa.coverage().pres['cellsOpen'] || 0;
  qa.drag([28, 27]);
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.floor') === 2, 'the floor was cleared');
  qa.check((qa.coverage().pres['cellsOpen'] || 0) > p0, `the cells opening was presented (${qa.coverage().pres['cellsOpen'] || 0})`);
  qa.check(qa.lua1(VIEW_HAZARDS) === '', `after the walk the padlocks on screen are the next floor's doors (${qa.lua1(VIEW_HAZARDS)})`);
  qa.check(qa.lua1('return PP_NS.Board.lockedCount(PuzzlesPeonsDB.run.board) <= 2 * #PuzzlesPeonsDB.run.enemies') === true, 'no lock from floor 1 is left');
  abandonRun(qa);
  qa.leaveResults('Continue');
  // ---- Wave 4: the Riot (Blood Moon's rule) has its own one-time hint, so a player who saw Shadowfang's still reads it.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.heroic_bloodmoon = true; p.tutorial.heroic_riot = nil
    p.dungeons.stockade.clears = 1; PP_PROBE.clearStages("stockade"); p.medals.stockade = { cleared = true }
    assert(PP_NS.Game.startRun(PuzzlesPeonsDB, "stockade", 6903, { heroic = true })); PP_NS.UI.Show("battle"); return 1`);
  qa.advance(1500);
  qa.settle();
  const riotHint = qa.lua1('local S = PP_NS.Screens.battle._state(); return S.hint:IsShown() and S.hint.text:GetText() or ""');
  qa.check(riotHint.startsWith('Heroic: The Riot.'), `the Riot's hint shows after Blood Moon's was seen (${riotHint})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.heroic_riot') === true, 'it sets its own flag, heroic_riot');
  abandonRun(qa);
  qa.leaveResults('Continue');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('local t = PuzzlesPeonsDB.profile.tutorial; return t.heroic_riot == true and t.heroic_bloodmoon == true') === true,
    'both Heroic hint flags survive a reload');
  qa.checkIdle('home idle after the #69 runs');
  ctx.info.push(`#69: Trogg Tunnels ${r1.moves} moves`);
};
scenario('dungeons69', 'RAGEFIRE CHASM AND THE STOCKADE (#69) through the real UI: a v10 save past Westfall and Blackfathom meets Save v11 (both open at stage 1, nothing granted, nothing locked); the cards follow Westfall and Blackfathom; a Ragefire stage pays its first-clear Candle and opens the next; a Stockade floor opens with cell doors that match the core and a clearing move opens every cell', (ctx) => dungeons69Scenario(ctx, 1));
scenario('dungeons69Small', 'the same at UI scale 0.64', (ctx) => dungeons69Scenario(ctx, 0.64));

// #76: Wailing Caverns through the real UI. A v11 save past Shadowfang Keep (Blackfathom open) meets Save v12: the caverns
// open at their first stage with nothing granted. The card follows Shadowfang; The Cavern Mouth plays from its row to its
// first clear; a Druid of the Fang's Serpent Form lands and the stage swaps its model (kept through a /reload); on
// Mutanus's floor the Disciple of Naralex sings (singer, chip and hint), a move at full HP counts down, a /reload keeps
// the count, a move below half falters, and the last count wakes Naralex: the floor is won and Blackfathom opens.
const wailing76Scenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 7601 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('murloc');
  const H = 'PP_PROBE.screens.home';
  const P = `${H}.stagePanel`;
  const BS = 'PP_NS.Screens.battle._state()';
  const pres = (k) => qa.coverage().pres[k] || 0;
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'murloc_forager', 'murloc_coastrunner', 'water_elemental'], 25);
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }; PP_PROBE.clearStages(k) end
    p.dungeons.blackfathom = { unlocked = true, clears = 0 }
    p.dungeons.wailing_caverns, p.dungeons.stockade, p.dungeons.gnomeregan = nil, nil, nil
    PuzzlesPeonsDB.version = 11; return 1`);
  const balance0 = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.version') === qa.lua1('return PP_NS.Save.CURRENT') && qa.lua1('return PP_NS.Save.CURRENT') >= 12, 'the v11 save migrated to v12 (and on to the current version)');
  qa.check(qa.lua1(`local d = PuzzlesPeonsDB.profile.dungeons.wailing_caverns
    return d ~= nil and d.unlocked == true and d.clears == 0 and d.stages == nil`) === true, 'Wailing Caverns is open, uncleared, with no stage record');
  qa.check(qa.lua1('return PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, "blackfathom")') === true, 'Blackfathom stays open');
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === balance0, 'the migration paid no Candles');

  // ---- The card after Shadowfang and its stage list; The Cavern Mouth from its row to its first clear.
  const wc = qa.homeCell('wailing_caverns');
  qa.check(wc > 0 && wc === qa.homeCell('shadowfang') + 1, `the Wailing Caverns card follows Shadowfang Keep (${wc})`);
  qa.check(qa.lua1(`return ${H}.list.cells[${wc}].stagesChip.label:GetText()`) === 'Stage 1/4', 'it starts at Stage 1/4');
  qa.clickRegion(`${H}.list.cells[${wc}].stagesChip`, 'Wailing Caverns stage chip');
  const rows = () => qa.lua1(`local o = {} for i, r in ipairs(${P} and ${P}.rows or {}) do if r:IsShown() then
      o[#o + 1] = r.stage.key .. ":" .. r.start.label:GetText() end end return table.concat(o, " ")`);
  qa.check(rows() === 'cavern_mouth:Start serpent_pools:Locked fanglords_den:Locked wailing_caverns:Locked', `one open stage, three locked (${rows()})`);
  qa.clickRegion(`${P}.rows[1].start`, 'The Cavern Mouth Start');
  qa.advance(1500);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'cavern_mouth', 'Start on the row plays The Cavern Mouth');
  qa.check(qa.containing('Wailing Caverns: The Cavern Mouth').length > 0, 'the battle header names the stage');
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `The Cavern Mouth won (got ${r1.result})`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; for _, x in ipairs(r.currency and r.currency.grants or {}) do
      if x.source == "firstClear" then return r.unlockedStage == "serpent_pools" and x.amount == 1 end end return false`) === true,
    'its first clear pays 1 Candle and opens The Serpent Pools');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.wailing_caverns') === true, "the caverns' first-floor hint was shown");
  qa.leaveResults('Continue');

  // ---- Serpent Form: a Druid of the Fang below half HP turns where it stands, and stays a serpent through a /reload.
  qa.lua1(`assert(PP_NS.Game.startRun(PuzzlesPeonsDB, "wailing_caverns", 7602, { stage = "cavern_mouth" })); PP_NS.UI.Show("battle"); return 1`);
  qa.advance(1500); qa.settle();
  qa.lua1(`local ns, r = PP_NS, PuzzlesPeonsDB.run
    r.enemies = { ns.Run.makeEnemy("druid_of_the_fang", 1, false), ns.Run.makeEnemy("deviate_stalker", 1, false) }
    for _, e in ipairs(r.enemies) do e.hp, e.maxHp = 40000, 100000; ns.Combat.setNextIntent(r, e, ns.RNG.new(3)) end
    r.enemies[1].fired = { true }; r.enemies[2].cd = 9; r.hp = r.maxHp
    ns.Screens.battle._sync(false); return 1`);
  qa.lua1('PP_PROBE.forceIntent(1, "serpent_form", 1); PP_NS.Screens.battle._sync(false); return 1');
  qa.check(qa.lua1(`return ${BS}.slots[1].modelKey`) === 'druid_of_the_fang', 'before it lands the druid wears its own display');
  const t0 = pres('enemyAction:transform');
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('enemyAction:transform') > t0, 'Serpent Form was presented');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.enemies[1].form') === 'serpent', 'the core made it a serpent');
  qa.check(qa.lua1(`return ${BS}.slots[1].modelKey`) === 'druid_of_the_fang:serpent', 'the stage swapped its model to the serpent');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.enemies[1].intent.key') === 'serpent_bite', 'it bites from now on');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1(`return ${BS}.slots[1].modelKey`) === 'druid_of_the_fang:serpent', 'a /reload keeps the serpent');
  abandonRun(qa);
  qa.leaveResults('Continue');

  // ---- Naralex's Awakening on Mutanus's floor.
  qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile; PP_PROBE.clearStages("wailing_caverns")
    p.tutorial.naralex = nil
    assert(ns.Game.startRun(PuzzlesPeonsDB, "wailing_caverns", 7603)); local r = PuzzlesPeonsDB.run
    r.floor = #ns.Dungeons.wailing_caverns.floors; ns.Run.spawnFloor(r, ns.RNG.new(9), {}, true)
    for _, e in ipairs(r.enemies) do e.cd = 99 end
    ns.UI.Show("battle"); return 1`);
  qa.advance(1500); qa.settle();
  qa.check(qa.lua1('local s = PuzzlesPeonsDB.run.status.song; return s and s.left') === 6, 'the song starts at 6');
  qa.check(qa.lua1(`return ${BS}.singer ~= nil and ${BS}.singer:IsShown() and ${BS}.singer.label:GetText()`) === 'Wakes in 6', 'the Disciple sings at the stage edge: "Wakes in 6"');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.naralex') === true, "the song's one-time hint was shown");
  const s0 = pres('song');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; for _, e in ipairs(r.enemies) do e.cd = 99 end; PP_NS.Screens.battle._sync(false); return 1');
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('song') > s0, 'the count was presented');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.song.left') === 5 && qa.lua1(`return ${BS}.singer.label:GetText()`) === 'Wakes in 5',
    'a move at full HP counts down to 5, on the stage too');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1(`return ${BS}.singer:IsShown() and ${BS}.singer.label:GetText()`) === 'Wakes in 5', 'a /reload keeps the singer and the count');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = math.floor(r.maxHp * 0.3); for _, e in ipairs(r.enemies) do e.cd = 99 end; PP_NS.Screens.battle._sync(false); return 1');
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.status.song.left') === 5, 'below half HP the song falters and the count holds');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; r.status.song.left = 1; for _, e in ipairs(r.enemies) do e.cd = 99 end; PP_NS.Screens.battle._sync(false); return 1');
  const w0 = pres('naralexWakes');
  qa.drag(qa.plan({ weak: true }));
  qa.settle();
  qa.check(pres('naralexWakes') > w0, "Naralex's waking was presented");
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.result == "victory" and r.unlocked == nil') === true,
    'the last count wins the run (Blackfathom was open already)');
  qa.check(qa.lua1(`for _, it in ipairs(PuzzlesPeonsDB.lastResult.items or {}) do if it == "glowing_shard" then return true end end return false`) === true,
    'the first clear pays the Glowing Shard');
  qa.leaveResults('Continue');
  qa.checkIdle('home idle after the #76 runs');
  ctx.info.push(`#76: Cavern Mouth ${r1.moves} moves`);
};
scenario('wailing76', 'WAILING CAVERNS (#76) through the real UI: a v11 save past Shadowfang meets Save v12 (open at stage 1, nothing granted); the card follows Shadowfang; The Cavern Mouth pays its first-clear Candle; a druid\'s Serpent Form swaps its model and survives a /reload; on Mutanus\'s floor the Disciple sings, counts down, keeps the count through a /reload, falters below half HP, and the last count wakes Naralex and wins', (ctx) => wailing76Scenario(ctx, 1));
scenario('wailing76Small', 'the same at UI scale 0.64', (ctx) => wailing76Scenario(ctx, 0.64));

// ---- The Scarlet Monastery (#85): a veteran save past Gnomeregan finds the Graveyard open (Profile.repair, nothing granted);
// its card follows Gnomeregan with its stage list; The Chapel Graves is played from its row and pays its first-clear Candle.
// Then the Cathedral's last floor: Whitemane waits at the altar out of reach (plate, no badge, no target, her hint); a move
// that kills Mograine brings her in (enemyEnters); the state survives a /reload; two quiet moves later Scarlet
// Resurrection raises Mograine at half HP in his slot (enemyAction:revive); the win pays both trophies.
const scarlet85Scenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8501 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('peon');
  const H = 'PP_PROBE.screens.home';
  const P = `${H}.stagePanel`;
  const BS = 'PP_NS.Screens.battle._state()';
  const pres = (k) => qa.coverage().pres[k] || 0;
  setupTeam(qa, ['peon_foreman', 'human_peasant_ascended', 'gnome_tinker_ascended', 'forsaken_gravedigger_ascended', 'twilight_acolyte_ascended'], 36);
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, k in ipairs(PP_NS.DungeonOrder) do
      if k:find("^scarlet_") then p.dungeons[k] = nil
      elseif k ~= "proving_grounds" then p.dungeons[k] = { unlocked = true, clears = 1, best = 14 }; PP_PROBE.clearStages(k) end
    end
    return 1`);
  const balance0 = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1(`local d = PuzzlesPeonsDB.profile.dungeons.scarlet_graveyard
    return d ~= nil and d.unlocked == true and d.clears == 0 and d.stages == nil`) === true, 'the Graveyard is open, uncleared, with no stage record');
  qa.check(qa.lua1('return PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, "scarlet_library")') === false, 'the Library waits for the Graveyard');
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === balance0, 'the repair paid no Candles');

  // ---- The card after Gnomeregan and its stage list; The Chapel Graves from its row to its first clear.
  const gy = qa.homeCell('scarlet_graveyard');
  qa.check(gy > 0 && gy === qa.homeCell('gnomeregan') + 1, `the Graveyard card follows Gnomeregan (${gy})`);
  qa.check(qa.lua1(`return ${H}.list.cells[${gy}].stagesChip.label:GetText()`) === 'Stage 1/3', 'it starts at Stage 1/3');
  qa.clickRegion(`${H}.list.cells[${gy}].stagesChip`, 'Graveyard stage chip');
  const rows = () => qa.lua1(`local o = {} for i, r in ipairs(${P} and ${P}.rows or {}) do if r:IsShown() then
      o[#o + 1] = r.stage.key .. ":" .. r.start.label:GetText() end end return table.concat(o, " ")`);
  qa.check(rows() === 'chapel_graves:Start torture_chamber:Locked scarlet_graveyard:Locked', `one open stage, two locked (${rows()})`);
  qa.clickRegion(`${P}.rows[1].start`, 'The Chapel Graves Start');
  qa.advance(1500);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'chapel_graves', 'Start on the row plays The Chapel Graves');
  qa.check(qa.containing('Scarlet Graveyard: The Chapel Graves').length > 0, 'the battle header names the stage');
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `The Chapel Graves won (got ${r1.result})`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; for _, x in ipairs(r.currency and r.currency.grants or {}) do
      if x.source == "firstClear" then return r.unlockedStage == "torture_chamber" and x.amount == 1 end end return false`) === true,
    'its first clear pays 1 Candle and opens The Torture Chamber');
  qa.leaveResults('Continue');

  // ---- The Cathedral's last floor: Whitemane waits.
  qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile
    for _, k in ipairs({ "scarlet_graveyard", "scarlet_library", "scarlet_armory" }) do p.dungeons[k] = { unlocked = true, clears = 1 }; PP_PROBE.clearStages(k) end
    p.dungeons.scarlet_cathedral = { unlocked = true, clears = 0 }; PP_PROBE.clearStages("scarlet_cathedral")
    p.tutorial.scarlet_whitemane = nil
    assert(ns.Game.startRun(PuzzlesPeonsDB, "scarlet_cathedral", 8503)); local r = PuzzlesPeonsDB.run
    r.floor = #ns.Dungeons.scarlet_cathedral.floors; ns.Run.spawnFloor(r, ns.RNG.new(9), {}, true)
    r.maxHp, r.hp = r.maxHp * 30, r.maxHp * 30
    ns.UI.Show("battle"); return 1`);
  qa.advance(1500); qa.settle();
  const idx = (key) => qa.lua1(`for i, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.key == "${key}" then return i end end return 0`);
  const m = idx('scarlet_commander_mograine'), w = idx('high_inquisitor_whitemane');
  qa.check(m > 0 && w > 0, `Mograine and Whitemane stand on the floor (${m}, ${w})`);
  qa.check(qa.lua1(`local p = ${BS}.slots[${w}].phasePlate; return p:IsShown() and p.line1:GetText() .. " " .. p.line2:GetText()`) === 'Waiting for Mograine',
    'Whitemane shows the Waiting plate');
  qa.check(qa.lua1(`return ${BS}.slots[${w}].badge:IsShown()`) === false, 'she has no countdown badge while she waits');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.scarlet_whitemane') === true, "Whitemane's one-time hint was shown");
  qa.clickRegion(`${BS}.slots[${w}]`, 'Whitemane');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.target') !== w, 'she cannot be targeted');
  // A move that kills Mograine: Whitemane steps in.
  const e0 = pres('enemyEnters');
  qa.lua1(`local r = PuzzlesPeonsDB.run; local e = r.enemies[${m}]; e.hp, e.def, e.status = 1, 0, {}; r.target = ${m}
    PP_NS.Screens.battle._sync(false); return 1`);
  qa.drag(qa.plan({}));
  qa.settle();
  qa.check(pres('enemyEnters') > e0, 'her entrance was presented');
  qa.check(qa.lua1(`local e = PuzzlesPeonsDB.run.enemies[${w}]; return e.waiting == nil and e.intent.key == "scarlet_resurrection" and e.cd`) === 2,
    'she steps in counting down Scarlet Resurrection from 2');
  qa.check(qa.lua1(`return ${BS}.slots[${w}].phasePlate:IsShown() == false and ${BS}.slots[${w}].badge:IsShown()`) === true, 'the plate goes and her badge shows');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1(`local e = PuzzlesPeonsDB.run.enemies[${w}]; return e.waiting == nil and e.cd`) === 2, 'a /reload keeps her in the fight');
  // Two quiet moves: Mograine rises.
  const v0 = pres('enemyAction:revive');
  for (let k = 0; k < 2; k++) {
    qa.lua1(`local r = PuzzlesPeonsDB.run; r.hp = r.maxHp; local e = r.enemies[${w}]; e.hp = e.maxHp; PP_NS.Screens.battle._sync(false); return 1`);
    qa.drag(qa.plan({ weak: true }));
    qa.settle();
  }
  qa.check(pres('enemyAction:revive') > v0, 'Scarlet Resurrection was presented');
  qa.check(qa.lua1(`local e = PuzzlesPeonsDB.run.enemies[${m}]; return not e.dead and e.risen == true and e.hp * 2 == e.maxHp`) === true,
    'Mograine stands again at half HP');
  qa.check(qa.lua1(`return ${BS}.slots[${m}].deadShown == false`) === true, 'his slot shows him alive');
  // The win: both trophies and Mograine's first-clear recruit.
  qa.lua1(`local r = PuzzlesPeonsDB.run; r.enemies[${w}].dead, r.enemies[${w}].hp = true, 0
    local e = r.enemies[${m}]; e.hp, e.def, e.status = 1, 0, {}; r.target = ${m}; PP_NS.Screens.battle._sync(false); return 1`);
  qa.drag(qa.plan({}));
  qa.settle();
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; if not (r and r.result == "victory") then return false end local n = 0
    for _, it in ipairs(r.items or {}) do if it == "mograines_might" or it == "whitemanes_chapeau" then n = n + 1 end end return n`) === 2,
    "the first clear pays Mograine's Might and Whitemane's Chapeau");
  qa.check(qa.lua1('return PP_PROBE.uidOf("scarlet_commander_mograine") ~= nil') === true, 'Mograine joined on the first clear');
  qa.leaveResults('Continue');
  qa.checkIdle('home idle after the #85 runs');
  ctx.info.push(`#85: Chapel Graves ${r1.moves} moves`);
};
scenario('scarlet85', "THE SCARLET MONASTERY (#85) through the real UI: a save past Gnomeregan finds the Graveyard open (nothing granted); the card follows Gnomeregan; The Chapel Graves pays its first-clear Candle; on the Cathedral's last floor Whitemane waits out of reach, steps in when Mograine falls, keeps her place through a /reload, and raises him at half HP; the win pays both trophies", (ctx) => scarlet85Scenario(ctx, 1));
scenario('scarlet85Small', 'the same at UI scale 0.64', (ctx) => scarlet85Scenario(ctx, 0.64));

// ---- Daily dungeons (#67): the weekday Elemental Invasions, the Vault and the Faire. The server clock is pinned to a known
// Monday (2026-11-09), so every check names its day. The banner sits in the Continue banner's place with its countdown; its
// panel lists the two tiers (Lesser open after Westfall, Greater after Shadowfang Keep) and the week. Each weekday's daily
// appears at that day's reset and leaves at the next without a manual refresh (a timer, never an OnUpdate); a run begun
// before the reset plays on and pays after it; a Lesser run shows its daily's title and its borrowed painted stage, pays
// the daily's one first-clear Candle and the day's essence, and counts as a normal victory.
// #94: Pilgrim's Bounty now runs Nov 22 to 29, so the pins that sat in that week moved back two whole weeks (the same weekday and reset phase).
const DAILY_MON = 1794182400, DAILY_DAY = 86400, DAILY_H = 3600;
const DAILY_KEYS = ['invasion_fire', 'invasion_frost', 'invasion_nature', 'invasion_holy', 'invasion_shadow', 'treasure_vault', 'darkmoon_faire'];
const DAILY_TITLES = ['Fire Invasion', 'Frost Invasion', 'Nature Invasion', 'Holy Invasion', 'Shadow Invasion', "Treasure Goblin's Vault", 'Darkmoon Faire'];
const dailyScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 6702 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: DAILY_MON + 18 * DAILY_H });
  qa.chooseStarter('kobold');
  const B = `${HOME}.dailyBanner`, P = `${HOME}.dailyPanel`;
  const bannerTitle = () => plain(qa.lua1(`return ${B}:IsVisible() and ${B}.title:GetText() or ""`));
  const bannerLeft = () => qa.lua1(`return ${B}:IsVisible() and ${B}.left:GetText() or ""`);
  const panelOpen = () => qa.lua1(`return ${P} ~= nil and ${P}:IsVisible()`) === true;
  const rowState = (i) => qa.lua1(`local r = ${P}.rows[${i}]; return r.name:GetText() .. ":" .. r.start.label:GetText()`);
  const fits = (expr) => qa.lua1(`local f = ${expr}; return (f:GetStringWidth() or 0) <= f:GetWidth() + 0.5`) === true;
  const prize = () => plain(qa.lua1(`return ${P}.prize:GetText()`));
  const openPanel = () => { if (!panelOpen()) qa.clickRegion(B, 'daily banner'); };
  // A brand-new player: no banner until Elwynn is cleared.
  toHome(qa);
  qa.check(bannerTitle() === '', 'no daily banner before the first Elwynn clear');
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    p.dungeons.elwynn = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
    p.dungeons.westfall = { unlocked = true, clears = 0 }; PP_PROBE.setLevels(10); return 1`);
  toHome(qa);
  // #81: no locked banner for the ten minutes between Elwynn and Westfall; it arrives when its first tier opens.
  qa.check(bannerTitle() === '', `after Elwynn alone there is still no banner (${bannerTitle()})`);
  // Westfall cleared: Lesser opens.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.dungeons.westfall.clears = 1; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
    p.dungeons.deadmines = { unlocked = true, clears = 0 }; return 1`);
  toHome(qa);
  qa.check(bannerTitle() === 'Fire Invasion    Cinder Shards', `the open banner names the day's essence (${bannerTitle()})`);
  qa.check(bannerLeft() === '21h 0m left', `the countdown runs to the 15:00 UTC reset (${bannerLeft()})`);
  checkHomeLayout(qa, 'home with the daily banner');
  const banner = rectOf(qa, B), list = rectOf(qa, `${HOME}.list`);
  qa.check(banner && list && banner.b >= list.t - 0.5, 'the banner sits above the dungeon list');
  qa.check(fits(`${B}.title`), 'the banner title fits');
  openPanel();
  qa.check(rowState(1) === 'Lesser:Start' && rowState(2) === 'Greater:Locked', `Lesser open, Greater locked (${rowState(1)} ${rowState(2)})`);
  qa.check(/First clear: .*1 Candle/.test(plain(qa.lua1(`return ${P}.rows[1].detail:GetText()`))), 'Lesser says what its first clear pays');
  qa.check(/Opens when you clear Shadowfang Keep\./.test(qa.tipOf(`${P}.rows[2]`)), 'Greater waits for Shadowfang Keep');
  qa.unhover();
  qa.check(qa.lua1(`local o = {} for i, d in ipairs(${P}.days) do o[i] = d.label:GetText() .. (d.day.today and "*" or "") end return table.concat(o, " ")`) ===
    'Mon* Tue Wed Thu Fri Sat Sun', 'the week strip lights Monday');
  for (let i = 1; i <= 2; i++) qa.check(fits(`${P}.rows[${i}].detail`), `tier row ${i} text fits`);
  qa.check(fits(`${P}.prize`), 'the prize line fits');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('home idle with the daily banner and panel');
  // A Lesser run: its title, its borrowed scenery, a normal victory, the daily's Candle and the essence.
  const balance0 = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  qa.lua1('PuzzlesPeonsDB.profile.contract = { key = "timber_wolf", progress = 0, need = 3 }; return 1');
  openPanel();
  qa.clickRegion(`${P}.rows[1].start`, 'Lesser Start');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run.dungeon') === 'invasion_fire_lesser', 'Start plays the Lesser Fire Invasion');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.daily.key') === 'invasion_fire', 'the run carries its day');
  qa.check(qa.lua1('local S = PP_NS.Screens.battle._state(); return S.zoneText:GetText()') === 'Fire Invasion, Lesser', 'the battle header names the tier');
  const look = qa.lua1(`local S = PP_NS.Screens.battle._state(); local o = {}
    for li, l in ipairs(S.layers) do o[li] = (l.tex:match("([%w_]+)$") or "?") end return (S.layersPainted and "painted:" or "fallback:") .. table.concat(o, ",")`);
  qa.check(look === 'painted:ragefire_far,ragefire_mid,ragefire_floor', `the Fire Invasion borrows Ragefire Chasm's painted lava (${look})`);
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `the Lesser invasion is won (got ${r1.result})`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local fc, day = 0, 0
    for _, g in ipairs(r.currency and r.currency.grants or {}) do if g.source == "firstClear" then fc = fc + g.amount elseif g.source == "daily" then day = day + g.amount end end
    return r.firstClear == true and fc == 1 and day == 2 and r.contract ~= nil and r.contract.gained == 1 and r.unlocked == nil and #r.medals == 0`) === true,
    'a normal victory: the daily\'s first-clear Candle, the first win of the day and contract progress; no medal or unlock');
  qa.check(qa.lua1(`local n = 0 for _, it in ipairs(PuzzlesPeonsDB.lastResult.items) do if it == "fire_essence" then n = n + 1 end end
    return n <= (PuzzlesPeonsDB.profile.items.fire_essence or 0)`) === true, 'the Cinder Shards dropped are in the bag'); // #80: Feats add the leader's colour too
  qa.check(qa.containing('Fire Invasion, Lesser').length > 0, 'Results names the tier');
  qa.leaveResults('Continue');
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') > balance0, 'the Candles arrived');
  toHome(qa);
  qa.check(!panelOpen() && bannerTitle() === 'Fire Invasion    Cinder Shards', 'back home: the banner, the panel closed');
  openPanel();
  qa.check(rowState(1) === 'Lesser:Replay', `the won tier replays (${rowState(1)})`);
  // Shadowfang cleared: Greater opens; its first clear pays no second Candle.
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.dungeons.shadowfang = { unlocked = true, clears = 1 }; PP_PROBE.setLevels(20); return 1');
  toHome(qa);
  openPanel();
  qa.check(rowState(2) === 'Greater:Start', `Greater opens after Shadowfang Keep (${rowState(2)})`);
  qa.check(!/Candle/.test(plain(qa.lua1(`return ${P}.rows[2].detail:GetText()`))), 'Greater no longer offers a Candle: the daily paid it');
  // Each weekday's daily appears at its reset and leaves at the next, with Home open and no refresh.
  for (let wd = 1; wd <= 7; wd++) {
    const key = DAILY_KEYS[wd - 1];
    const at = DAILY_MON + (wd - 1) * DAILY_DAY + 15 * DAILY_H;
    qa.w.setServerTime(at - 30);
    toHome(qa);
    const before = DAILY_TITLES[(wd + 5) % 7];
    // #93: Shadowfang is cleared here, so the tournament card takes half the row and the daily goes by its short name.
    const named = (title) => bannerTitle().startsWith(title) || bannerTitle().startsWith(qa.lua1(`for _, d in pairs(PP_NS.DailyDungeons) do if d.title == "${title.replace(/"/g, '\\"')}" then return d.short or d.title end end`) || title);
    qa.check(named(before), `${key}: before the reset the banner still shows ${before} (${bannerTitle()})`);
    qa.check(bannerLeft() === 'under a minute left', `${key}: seconds before the reset (${bannerLeft()})`);
    qa.w.setServerTime(at + 1);   // the clock jumps; the banner wakes when its last minute runs out (30.5 s)
    qa.advance(31000);
    qa.check(named(DAILY_TITLES[wd - 1]), `${key} arrives at the reset on its own (${bannerTitle()})`);
    qa.check(bannerLeft() === '23h 59m left', `${key}: a fresh day (${bannerLeft()})`);
    qa.check(fits(`${B}.title`), `${key}: the banner title fits`);
    openPanel();
    qa.check(panelOpen() && qa.lua1(`return ${P}.name:GetText()`) === DAILY_TITLES[wd - 1], `${key}: the panel shows it`);
    for (let i = 1; i <= 2; i++) qa.check(fits(`${P}.rows[${i}].detail`), `${key}: tier row ${i} fits`);
    qa.check(fits(`${P}.prize`), `${key}: the prize line fits`);
    const row2 = rectOf(qa, `${P}.rows[2]`), week = rectOf(qa, `${P}.weekTitle`), prizeR = rectOf(qa, `${P}.prize`), row1 = rectOf(qa, `${P}.rows[1]`);
    qa.check(row2 && week && row2.b >= week.t - 0.5 && prizeR && row1 && row1.t <= prizeR.b + 0.5,
      `${key}: the tier rows sit between the prize line and the week`);
    qa.check(qa.lua1(`return PP_NS.UI.Data.startDaily("${DAILY_KEYS[(wd + 5) % 7]}_lesser") == nil`) === true, `${key}: yesterday's daily no longer starts`);
  }
  // A run begun seconds before the reset plays on after it and pays.
  qa.w.setServerTime(DAILY_MON + 2 * DAILY_DAY + 15 * DAILY_H - 20);   // Wednesday 14:59:40: Tuesday's Frost Invasion
  toHome(qa);
  openPanel();
  qa.clickRegion(`${P}.rows[1].start`, 'Frost Lesser Start');
  qa.advance(1500);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.dungeon') === 'invasion_frost_lesser', 'a Frost run starts just before the reset');
  qa.w.setServerTime(DAILY_MON + 2 * DAILY_DAY + 16 * DAILY_H);
  const look2 = qa.lua1('local S = PP_NS.Screens.battle._state(); return S.layers[1].tex:match("([%w_]+)$")');
  qa.check(look2 === 'blackfathom_far', `the Frost Invasion borrows Blackfathom's flooded cavern (${look2})`);
  const r2 = qa.playRun({ stats: ctx.stats });
  qa.check(r2.result === 'victory' && qa.lua1(`local r = PuzzlesPeonsDB.lastResult
    for _, g in ipairs(r.currency and r.currency.grants or {}) do if g.source == "firstClear" then return g.amount end end return 0`) === 1,
    `the run that crossed the reset is won and pays its daily's Candle (${r2.result})`);
  qa.leaveResults('Continue');
  toHome(qa);
  qa.check(bannerTitle().startsWith('Nature Invasion'), `after it, Home shows Wednesday's daily (${bannerTitle()})`);
  // The weekend: the Vault's gold line and the Faire's XP, and its own week.
  qa.w.setServerTime(DAILY_MON + 5 * DAILY_DAY + 18 * DAILY_H);
  toHome(qa);
  openPanel();
  qa.check(/^About [\d,]+ gold a run on Lesser, [\d,]+ on Greater$/.test(prize()), `Saturday: the Vault pays in gold (${prize()})`);
  qa.w.setServerTime(DAILY_MON + 6 * DAILY_DAY + 18 * DAILY_H);
  toHome(qa);
  openPanel();
  qa.check(prize() === "Creatures earn double XP, triple in the Faire's week", `Sunday the 29th: double XP (${prize()})`);
  qa.w.setServerTime(1796515200 + 18 * DAILY_H);   // Sunday 2026-12-06, the Faire's week
  toHome(qa);
  openPanel();
  qa.check(prize() === "Creatures earn triple XP: it is the Faire's own week", `Sunday the 6th: triple XP (${prize()})`);
  qa.clickRegion(`${P}.rows[1].start`, 'Faire Lesser Start');
  qa.advance(1500);
  const look3 = qa.lua1('local S = PP_NS.Screens.battle._state(); return S.zoneText:GetText() .. "|" .. S.layers[1].tex:match("([%w_]+)$")');
  qa.check(look3 === 'Darkmoon Faire, Lesser|proving_grounds_far', `the Faire runs under the Proving Grounds' grandstand (${look3})`);
  const r3 = qa.playRun({ stats: ctx.stats });
  qa.check(r3.result === 'victory' && qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local rw = PP_NS.Dungeons.darkmoon_faire_lesser.rewards
    local base = rw.floorXp * 2 + rw.bossXp + (r.firstClear and rw.firstClearXp or 0)
    return r.adventurerRank ~= nil and r.adventurerRank.xp == base and r.xp == base * 3 * (r.adventurerRank.rested and 1.5 or 1)`) === true,
    'the Faire week pays triple creature XP and the usual Rank EXP');
  qa.leaveResults('Run again');
  qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.dungeon') === 'darkmoon_faire_lesser',
    'Run again plays the same daily tier');
  qa.lua1('PP_NS.Game.abandonRun(PuzzlesPeonsDB); PP_NS.Game.ackResult(PuzzlesPeonsDB); PP_NS.UI.Show("home"); return 1');
  toHome(qa);
  qa.checkIdle('home idle after the daily runs');
  ctx.info.push(`daily runs ${r1.moves}/${r2.moves}/${r3.moves} moves`);
};
scenario('daily', 'DAILY DUNGEONS (#67) through the real UI: the banner and its countdown, the tiers and their gates, each weekday\'s daily arriving and leaving at the reset on its own, a run that crosses the reset, the borrowed scenery, a Lesser win that pays the daily\'s Candle and essence, the Vault\'s gold and the Faire\'s XP in and out of its week', (ctx) => dailyScenario(ctx, 1));
scenario('dailySmall', 'the same at UI scale 0.64', (ctx) => dailyScenario(ctx, 0.64));

// ---- The Innkeeper's Ledger (#73): the daily login bonus. This world keeps the ledger's daily stamp on (QA's `ledger`
// option; the older scenarios run with it off). The first Home of a WoW day stamps the next line and opens the page: the
// stamp plays and a click skips it, a click closes the page, the same day stamps nothing more, a missed day pauses the
// ledger, day 7 pays a Candle, and the page turns. The reward is in the save before the page plays (a /reload mid-stamp
// keeps it and does not stamp again).
const LEDGER_T0 = Date.UTC(2026, 10, 10) / 1000 + 18 * 3600;   // 2026-11-10 18:00 UTC, three hours past the daily reset (#94: it was Nov 24, inside Pilgrim's Bounty)
const ledgerScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 7301 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'full', serverTime: LEDGER_T0, ledger: true });
  const L = 'PP_NS.LedgerUI';
  const shown = () => qa.lua1(`return ${L}.IsShown()`) === true;
  const playing = () => qa.lua1(`return ${L}.frame ~= nil and ${L}.frame.timeline:IsPlaying()`) === true;
  const stamps = () => qa.lua1('local l = PuzzlesPeonsDB.profile.ledger; return l and l.stamps or 0');
  const today = () => plain(qa.lua1(`return ${L}.frame.panel.today:GetText()`));
  const fits = (expr) => qa.lua1(`local f = ${expr}; return (f:GetStringWidth() or 0) <= f:GetWidth() + 0.5`) === true;
  const reopen = () => { qa.w.runSlash('/pp'); qa.advance(200); qa.open(); qa.advance(100); };
  const nextDay = (days = 1) => { qa.w.advanceServerTime(days * 86400); reopen(); };
  const finish = () => { if (shown() && playing()) qa.clickRegion(`${L}.frame.panel`, 'the ledger (skip)'); };
  const close = () => { if (shown()) qa.clickRegion(`${L}.frame.panel.ok`, 'Continue'); };
  qa.chooseStarter('murloc');
  // #81: the very first Home is the player's own; the ledger waits for the first run to be over (onboarding81 plays it).
  qa.check(!shown() && stamps() === 0, "the starter's first Home has no ledger");
  qa.lua1('PuzzlesPeonsDB.profile.nextRunId = 2; return 1');   // set-up: as after the first run
  reopen();
  qa.check(shown(), 'the first Home of the day opens the ledger');
  qa.check(stamps() === 1, `day 1 is stamped (${stamps()})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.gold') >= 250, 'its 250 gold is already in the save');
  qa.check(playing(), 'the stamp plays');
  qa.check(qa.containing("The Innkeeper's Ledger").length > 0, 'the page has its title');
  finish();
  qa.check(shown() && !playing(), 'a click skips the stamp to its end and keeps the page');
  qa.check(today() === 'Today: 250 gold', `the page says what today paid (${today()})`);
  qa.check(qa.lua1(`return ${L}.frame.panel.cells[1].seal:IsShown()`) === true, "day 1 carries the innkeeper's seal");
  for (let d = 1; d <= 7; d++) qa.check(fits(`${L}.frame.panel.cells[${d}].what`), `day ${d}'s words fit their cell`);
  qa.check(fits(`${L}.frame.panel.today`), 'the today line fits');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('the ledger page open after its stamp');
  qa.clickRegion(`${L}.frame`, 'the dimmed window (close)');
  qa.check(!shown(), 'a click after the stamp closes the page');
  qa.check(qa.screen() === 'home', 'Home is under it');
  const homeGold = () => Number(plain(qa.lua1(`return ${HOME}.gold.text:GetText()`)).replace(/[^0-9]/g, ''));
  qa.check(homeGold() === qa.lua1('return PuzzlesPeonsDB.profile.gold'), `Home's gold shows what the ledger paid (${homeGold()})`);
  // The same day: nothing more.
  reopen();
  qa.check(!shown() && stamps() === 1, 'reopening the window the same day stamps nothing');
  // Day 2 the next morning, after the reset: two potions.
  nextDay();
  qa.check(shown() && stamps() === 2, `the next day stamps day 2 (${stamps()})`);
  finish();
  qa.check(today() === 'Today: 2 Minor Healing Potions', `day 2 pays two potions (${today()})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.bag.minor_healing_potion') === 2, 'they are in the bag');
  close();
  qa.check(homeGold() === qa.lua1('return PuzzlesPeonsDB.profile.gold'), "Home's gold still matches the save");
  // Three days away: the ledger waits on day 3.
  nextDay(3);
  qa.check(stamps() === 3, `a missed day pauses the ledger: day 3 now (${stamps()})`);
  finish();
  qa.check(/^Today: an? .+/.test(today()), `day 3 pays an essence (${today()})`);
  close();
  // A /reload while today's stamp plays: the reward stays, and no second stamp.
  nextDay();
  qa.check(stamps() === 4 && playing(), 'day 4 stamps and plays');
  const gold4 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
  qa.reload();
  qa.open();
  qa.advance(300);
  qa.check(stamps() === 4 && qa.lua1('return PuzzlesPeonsDB.profile.gold') === gold4 && !shown(),
    'after a /reload mid-stamp the reward stands and nothing stamps twice');
  for (const want of [5, 6]) { nextDay(); finish(); qa.check(stamps() === want, `day ${want}`); close(); }
  // Day 7: a Candle.
  const balance = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  nextDay();
  finish();
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === balance + 1, 'day 7 pays a Candle');
  qa.check(today() === 'Today: 1 Candle', `the page says so (${today()})`);
  qa.check(/a new page starts/.test(plain(qa.lua1(`return ${L}.frame.panel.next:GetText()`))), 'and that a new page starts tomorrow');
  close();
  nextDay();
  finish();
  qa.check(stamps() === 8 && qa.lua1('return PP_NS.UI.Data.ledger().page') === 2 && today() === 'Today: 250 gold',
    'the page turns: page 2 starts again at day 1');
  close();
  qa.checkIdle('home idle after the ledger');
};
scenario('ledger', "THE INNKEEPER'S LEDGER (#73) through the real UI: the first Home of each WoW day stamps the next line with its animation, a click skips and a click closes, the same day stamps nothing, a missed day pauses, a /reload mid-stamp keeps the reward, day 7 pays a Candle and the page turns", (ctx) => ledgerScenario(ctx, 1));
scenario('ledgerSmall', 'the same at UI scale 0.64', (ctx) => ledgerScenario(ctx, 0.64));

// ---- Seasonal holiday events (#73): Hallow's End, the Feast of Winter Veil and the Lunar Festival. Each shows only inside
// its window, arriving and leaving at the daily reset with Home open. Its banner shares the top row with the daily's; its
// panel lists the three stages. A stage run plays on the festival's painted stage, pays its yearly Candle and the gift;
// the next stage opens; and outside the window the dungeon does not start.
const evAt = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * 3600;
const eventsScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 7310 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: evAt(2026, 10, 17) });
  qa.chooseStarter('peon');
  const EB = `${HOME}.eventBanner`, DB = `${HOME}.dailyBanner`, EP = `${HOME}.eventPanel`;
  const eventTitle = () => plain(qa.lua1(`return ${EB}:IsVisible() and ${EB}.title:GetText() or ""`));
  const panelOpen = () => qa.lua1(`return ${EP} ~= nil and ${EP}:IsVisible()`) === true;
  const openPanel = () => { if (!panelOpen()) qa.clickRegion(EB, 'event banner'); };
  const rowState = (i) => qa.lua1(`local r = ${EP}.rows[${i}]; return r.name:GetText() .. ":" .. r.start.label:GetText()`);
  const fits = (expr) => qa.lua1(`local f = ${expr}; return (f:GetStringWidth() or 0) <= f:GetWidth() + 0.5`) === true;
  const liveAt = (t) => { qa.w.setServerTime(t); toHome(qa); return eventTitle(); };
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, k in ipairs({ "elwynn", "westfall" }) do p.dungeons[k] = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
    p.dungeons.ragefire = { unlocked = true, clears = 0 }; PP_PROBE.setLevels(20); return 1`);
  toHome(qa);
  qa.check(eventTitle() === '', "the day before Hallow's End: no event banner");
  const full = rectOf(qa, DB);
  // Hallow's End arrives at the reset on Oct 18 with Home open (the daily banner's reset timer refreshes the screen).
  qa.w.setServerTime(evAt(2026, 10, 18, 15) - 30);
  toHome(qa);
  qa.w.setServerTime(evAt(2026, 10, 18, 15) + 1);
  qa.advance(31000);
  qa.check(eventTitle() === "Hallow's End", `Hallow's End arrives at the reset on its own (${eventTitle()})`);
  const d = rectOf(qa, DB), e = rectOf(qa, EB);
  qa.check(d && e && d.r <= e.l + 0.5 && Math.abs(d.t - e.t) < 1 && (d.r - d.l) < (full.r - full.l) * 0.6, 'the daily and the event share the top row, side by side');
  qa.check(fits(`${EB}.title`) && fits(`${DB}.title`), 'both banner names fit');
  const left = qa.lua1(`return ${EB}.left:GetText()`);
  qa.check(left === '15 days left', `the event counts its days (${left})`);
  checkHomeLayout(qa, 'home with the daily and event banners');
  qa.check(/Shrieking Banshee/.test(qa.tipOf(EB)), 'the banner tooltip names the limited recruit');
  qa.unhover();
  openPanel();
  qa.check(panelOpen(), 'the banner opens the event panel');
  qa.check(rowState(1) === 'Agamand Mills:Start' && rowState(2) === 'Brill Graveyard:Locked' && rowState(3) === 'The Wickerman:Locked',
    `three stages, the first open (${rowState(1)} ${rowState(2)} ${rowState(3)})`);
  qa.check(/This year: 1 Candle/.test(plain(qa.lua1(`return ${EP}.rows[1].detail:GetText()`))), 'the first stage says what it pays this year');
  for (let i = 1; i <= 3; i++) qa.check(fits(`${EP}.rows[${i}].detail`) && fits(`${EP}.rows[${i}].name`), `stage row ${i} fits`);
  qa.check(fits(`${EP}.gift`), 'the gift line fits');
  qa.check(qa.lua1(`return ${EP}.recruitText:GetText()`).includes('Shrieking Banshee'), 'the panel shows the recruit');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('home idle with the event banner and panel');
  // The first stage through Start: the festival's painted stage, a normal win, the yearly Candle and the gift.
  qa.clickRegion(`${EP}.rows[1].start`, 'Agamand Mills Start');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run.dungeon') === 'event_hallows_end', 'Start plays the event');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.event.year') === 2026, 'the run carries its event year');
  const look = qa.lua1(`local S = PP_NS.Screens.battle._state(); local o = {}
    for li, l in ipairs(S.layers) do o[li] = (l.tex:match("([%w_]+)$") or "?") end return (S.layersPainted and "painted:" or "fallback:") .. table.concat(o, ",")`);
  qa.check(look === 'painted:hallows_end_far,hallows_end_mid,hallows_end_floor', `Hallow's End has its own painted stage (${look})`);
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `the stage is won (${r1.result})`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local ev, fc = 0, 0
    for _, g in ipairs(r.currency and r.currency.grants or {}) do if g.source == "event" then ev = ev + g.amount elseif g.source == "firstClear" then fc = fc + g.amount end end
    return ev == 1 and fc == 0 and r.eventGift ~= nil and r.unlockedStage == "brill_graveyard"`) === true,
    'the win pays the yearly event Candle (no one-time first-clear Candle), the gift, and opens the next stage');
  qa.check(qa.containing('Treat Bag:').length > 0, 'Results names the Treat Bag');
  qa.leaveResults('Run again');
  qa.check(qa.screen() === 'battle' && qa.lua1('local r = PuzzlesPeonsDB.run; return r and (r.dungeon .. ":" .. tostring(r.stage))') === 'event_hallows_end:agamand_mills',
    'Run again replays the same event stage (it takes the clock like a daily)');
  qa.lua1('PP_NS.Game.abandonRun(PuzzlesPeonsDB); PP_NS.Game.ackResult(PuzzlesPeonsDB); PP_NS.UI.Show("home"); return 1');
  toHome(qa);
  openPanel();
  qa.check(rowState(1) === 'Agamand Mills:Replay' && rowState(2) === 'Brill Graveyard:Start', `the next stage opens (${rowState(1)} ${rowState(2)})`);
  qa.check(qa.lua1(`return ${EP}.rows[1].tick:IsShown()`) === true, 'the won stage carries a tick');
  // Its last day, and gone at the reset after it; it no longer starts.
  qa.check(liveAt(evAt(2026, 11, 1)) === "Hallow's End", 'Nov 1 is its last day');
  qa.check(liveAt(evAt(2026, 11, 2)) === '', "Nov 2: Hallow's End has left");
  qa.check(qa.lua1('return PP_NS.UI.Data.startEvent("event_hallows_end", "agamand_mills") == nil') === true, 'and its dungeon no longer starts');
  qa.check((rectOf(qa, DB).r - rectOf(qa, DB).l) > (full.r - full.l) - 1, 'the daily banner has the row to itself again');
  // Winter Veil, across New Year, and the Lunar Festival by the lunar new year (2027: Feb 6).
  for (const [t, want, what] of [[evAt(2026, 12, 15), '', 'Dec 15'], [evAt(2026, 12, 16), 'Winter Veil', 'Dec 16'],
    [evAt(2027, 1, 2), 'Winter Veil', 'Jan 2'], [evAt(2027, 1, 3), '', 'Jan 3'], [evAt(2027, 2, 4), '', 'Feb 4'],
    [evAt(2027, 2, 5), 'Lunar Festival', 'Feb 5'], [evAt(2027, 2, 19), 'Lunar Festival', 'Feb 19'], [evAt(2027, 2, 23), '', 'Feb 23']]) {
    const got = liveAt(t);
    qa.check(got === want, `${what}: ${want || 'no event'} (${got})`);
    if (want) {
      openPanel();
      qa.check(panelOpen() && fits(`${EP}.gift`), `${what}: the panel and its gift line`);
      for (let i = 1; i <= 3; i++) qa.check(fits(`${EP}.rows[${i}].detail`), `${what}: stage row ${i} fits`);
      checkHomeLayout(qa, `home on ${what}`);
    }
  }
  qa.checkIdle('home idle after the events');
  ctx.info.push(`event stage ${r1.moves} moves`);
};
scenario('events', "SEASONAL EVENTS (#73) through the real UI: each festival shows only inside its window and arrives at the reset on its own, its banner beside the daily one, its panel and stages, a stage won on the festival's painted stage that pays its yearly Candle and gift and opens the next, and a dungeon that stops starting when the festival leaves", (ctx) => eventsScenario(ctx, 1));
scenario('eventsSmall', 'the same at UI scale 0.64', (ctx) => eventsScenario(ctx, 0.64));

// #94: six more holidays (Content/Events2.lua) through the real UI. Each festival shows only inside its WoW window (the
// date rules in Core/Events.lua), its banner and panel list the three stages and the limited recruit, Start plays it on
// its own painted stage, and when two festivals run together (the Lunar Festival with Love is in the Air, Noblegarden with
// Children's Week) the banner wears a "+1" and the panel switches between them.
const EV94 = [
  // key, banner name, [stage names], recruit, days [before, first, last, after] (null: that end is inside an overlap), dungeon, first stage
  ['love_is_in_the_air', 'Love in the Air', ['The Apothecarium', 'Perfume Cellar', "The Laboratory"], 'Peddlefeet',
    [evAt(2029, 2, 4), evAt(2029, 2, 5), null, null], 'event_love_is_in_the_air', 'apothecarium'],
  ['noblegarden', 'Noblegarden', ['Elwynn Meadow', 'Stonefield Farm', 'The Egg Grove'], 'Noblegarden Bunny',
    [evAt(2026, 4, 5), evAt(2026, 4, 6), evAt(2026, 4, 13), evAt(2026, 4, 14)], 'event_noblegarden', 'goldshire_meadow'],
  ['childrens_week', "Children's Week", ['Orphanage Yard', 'The Toy Shop', 'The Play Field'], 'Mechanical Squirrel',
    [evAt(2026, 4, 26), evAt(2026, 4, 27), evAt(2026, 5, 4), evAt(2026, 5, 5)], 'event_childrens_week', 'orphanage_yard'],
  ['midsummer', 'Midsummer', ['The Bonfire Hills', 'The Melt Pool', "Ahune's Throne"], 'Festival Flamekeeper',
    [evAt(2026, 6, 20), evAt(2026, 6, 21), evAt(2026, 7, 5), evAt(2026, 7, 6)], 'event_midsummer', 'bonfire_hills'],
  ['brewfest', 'Brewfest', ['The Distillery', 'Festival Tent', 'Direbrew Hollow'], 'Brewfest Ram',
    [evAt(2026, 9, 19), evAt(2026, 9, 20), evAt(2026, 10, 6), evAt(2026, 10, 7)], 'event_brewfest', 'thunderbrew_distillery'],
  ['pilgrims_bounty', "Pilgrim's", ['The Cranberry Bog', 'The Pumpkin Patch', 'The Feast Table'], 'Plump Turkey',
    [evAt(2026, 11, 21), evAt(2026, 11, 22), evAt(2026, 11, 29), evAt(2026, 11, 30)], 'event_pilgrims_bounty', 'cranberry_bog'],
];
const events94Scenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 9410 + (scale === 1 ? 0 : 7), uiScale: scale, anim: 'minimal', serverTime: evAt(2029, 2, 4) });
  qa.chooseStarter('peon');
  const EB = `${HOME}.eventBanner`, DB = `${HOME}.dailyBanner`, EP = `${HOME}.eventPanel`;
  const eventTitle = () => plain(qa.lua1(`return ${EB}:IsVisible() and ${EB}.title:GetText() or ""`));
  const badge = () => plain(qa.lua1(`return ${EB}:IsVisible() and ${EB}.more:GetText() or ""`));
  const panelOpen = () => qa.lua1(`return ${EP} ~= nil and ${EP}:IsVisible()`) === true;
  const openPanel = () => { if (!panelOpen()) qa.clickRegion(EB, 'event banner'); };
  const rowState = (i) => qa.lua1(`local r = ${EP}.rows[${i}]; return r.name:GetText() .. ":" .. r.start.label:GetText()`);
  const fits = (expr) => qa.lua1(`local f = ${expr}; return (f:GetStringWidth() or 0) <= f:GetWidth() + 0.5`) === true;
  const liveAt = (t) => { qa.w.setServerTime(t); toHome(qa); return eventTitle(); };
  const abandon = () => {
    qa.lua1('PP_NS.Game.abandonRun(PuzzlesPeonsDB); PP_NS.Game.ackResult(PuzzlesPeonsDB); PP_NS.UI.Show("home"); return 1');
    toHome(qa);
  };
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, k in ipairs({ "elwynn", "westfall" }) do p.dungeons[k] = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
    p.dungeons.ragefire = { unlocked = true, clears = 0 }; PP_PROBE.setLevels(20); return 1`);
  toHome(qa);
  qa.check(eventTitle() === '', 'a day with no festival: no event banner');
  let played = null;
  for (const [key, name, stages, recruit, edges, dungeon, firstStage] of EV94) {
    const [before, first, last, after] = edges;
    qa.check(liveAt(before) === '', `${key}: the day before its window has no banner`);
    const got = liveAt(first);
    qa.check(got.startsWith(name), `${key}: the first day shows "${name}" (${got})`);
    qa.check(badge() === '', `${key}: a lone festival has no +1 badge`);
    if (last) {
      qa.check(liveAt(last).startsWith(name), `${key}: its last day still shows it`);
      qa.check(liveAt(after) === '', `${key}: the day after its window it has left`);
      liveAt(first);
    }
    qa.check(fits(`${EB}.title`) && fits(`${DB}.title`), `${key}: both banner names fit`);
    checkHomeLayout(qa, `home with the ${key} banner`);
    openPanel();
    qa.check(panelOpen(), `${key}: the banner opens the panel`);
    qa.check(rowState(1) === `${stages[0]}:Start` && rowState(2) === `${stages[1]}:Locked` && rowState(3) === `${stages[2]}:Locked`,
      `${key}: three stages, the first open (${rowState(1)} ${rowState(2)} ${rowState(3)})`);
    qa.check(qa.lua1(`return ${EP}.recruitText:GetText()`).includes(recruit), `${key}: the panel shows ${recruit}`);
    qa.check(/Candle/.test(plain(qa.lua1(`return ${EP}.rows[1].detail:GetText()`))), `${key}: the first stage says what it pays this year`);
    for (let i = 1; i <= 3; i++) qa.check(fits(`${EP}.rows[${i}].detail`) && fits(`${EP}.rows[${i}].name`), `${key}: stage row ${i} fits`);
    qa.check(fits(`${EP}.gift`) && fits(`${EP}.name`), `${key}: the gift line and the title fit`);
    qa.check(qa.lua1(`return ${EP}.other:IsShown()`) === false, `${key}: no switch button for a lone festival`);
    qa.hoverSweep();
    qa.unhover();
    // Start plays the festival's painted stage.
    qa.clickRegion(`${EP}.rows[1].start`, `${firstStage} Start`);
    qa.advance(1500);
    qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run.dungeon') === dungeon, `${key}: Start plays the event`);
    const look = qa.lua1(`local S = PP_NS.Screens.battle._state(); local o = {}
      for li, l in ipairs(S.layers) do o[li] = (l.tex:match("([%w_]+)$") or "?") end return (S.layersPainted and "painted:" or "fallback:") .. table.concat(o, ",")`);
    qa.check(look === `painted:${key}_far,${key}_mid,${key}_floor`, `${key} has its own painted stage (${look})`);
    if (key === 'brewfest') {
      const r = qa.playRun({ stats: ctx.stats });
      played = r;
      qa.check(r.result === 'victory', `Brewfest's first stage is won (${r.result})`);
      qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local ev, fc = 0, 0
        for _, g in ipairs(r.currency and r.currency.grants or {}) do if g.source == "event" then ev = ev + g.amount elseif g.source == "firstClear" then fc = fc + g.amount end end
        return ev == 1 and fc == 0 and r.eventGift ~= nil and r.unlockedStage == "festival_grounds"`) === true,
        'the win pays the yearly event Candle, the Brewfest prize, and opens the next stage');
      qa.check(qa.containing('Brewfest Prize:').length > 0, 'Results names the Brewfest Prize');
      qa.leaveResults('Continue');
      toHome(qa);
    } else {
      abandon();
    }
  }
  // Two festivals at once: the Lunar Festival (2027: Feb 5 to 19) with Love is in the Air (Feb 8 to 22), and the end of
  // Noblegarden with the start of Children's Week in 2038 (Easter Apr 25: Noblegarden to May 3; Children's Week from May 3).
  for (const [t, a, b, bName, bDungeon, bStage, what] of [
    [evAt(2027, 2, 10), 'Lunar Festival', 'Love in the Air', 'Love is in the Air', 'event_love_is_in_the_air', 'apothecarium', 'Feb 10 2027'],
    [evAt(2038, 5, 3), 'Noblegarden', "Children's Week", "Children's Week", 'event_childrens_week', 'orphanage_yard', 'May 3 2038']]) {
    const got = liveAt(t);
    qa.check(got.startsWith(a), `${what}: the first festival leads the banner (${got})`);
    qa.check(badge() === '+1', `${what}: the banner wears a +1 (${badge()})`);
    qa.check(qa.tipOf(EB).includes(bName), `${what}: its tooltip names the other festival`);
    qa.unhover();
    checkHomeLayout(qa, `home with two festivals on ${what}`);
    openPanel();
    qa.check(panelOpen() && qa.lua1(`return ${EP}.other:IsShown()`) === true, `${what}: the panel has a switch`);
    qa.check(/^Also:/.test(plain(qa.lua1(`return ${EP}.other.label:GetText()`))), `${what}: the switch names the other festival`);
    qa.check(fits(`${EP}.other.label`), `${what}: the switch label fits`);
    qa.hoverSweep();
    qa.unhover();
    qa.clickRegion(`${EP}.other`, 'the switch');
    const shown = plain(qa.lua1(`return ${EP}.name:GetText()`));
    qa.check(panelOpen() && shown === bName, `${what}: the panel shows ${bName} (${shown})`);
    qa.check(eventTitle().startsWith(b), `${what}: the banner follows (${eventTitle()})`);
    qa.check(fits(`${EP}.rows[1].detail`) && fits(`${EP}.gift`), `${what}: the second festival's panel fits`);
    // The second festival starts too, on its own stage.
    qa.clickRegion(`${EP}.rows[1].start`, `${bStage} Start`);
    qa.advance(1500);
    qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run.dungeon') === bDungeon, `${what}: ${bName} starts from the switched panel`);
    abandon();
    // The switch goes back to the first.
    openPanel();
    qa.clickRegion(`${EP}.other`, 'the switch back');
    qa.check(plain(qa.lua1(`return ${EP}.name:GetText()`)) !== bName, `${what}: the switch goes back`);
    qa.checkIdle(`home idle with two festivals on ${what}`);
  }
  ctx.info.push(`Brewfest stage ${played ? played.moves : 0} moves`);
};
scenario('events94', "SIX MORE HOLIDAYS (#94) through the real UI: Love is in the Air, Noblegarden, Children's Week, Midsummer, Brewfest and Pilgrim's Bounty each show inside their WoW window only, with their banner, three-stage panel and limited recruit, start on their own painted stage, and a stage won pays its Candle and gift; two festivals at once get a +1 badge and a panel switch", (ctx) => events94Scenario(ctx, 1));
scenario('events94Small', 'the same at UI scale 0.64', (ctx) => events94Scenario(ctx, 0.64));

scenario('bountiesFeats', 'weekly posters and Feats through Home, real clears, an achievement alert and the server reset', (ctx) => {
  const qa = ctx.make({ seed: 6804 });
  qa.w.setServerTime(CANDLE_T0);
  qa.chooseStarter('murloc');
  openFeatures(qa);   // #81: the board and Feats are staged (Westfall, the first Feat); this scenario is about them
  toHome(qa);
  qa.mustClickText('Bounties');
  qa.check(qa.screen() === 'bounties' && qa.containing('WANTED').length === 3, 'Home opens three wanted posters');
  const board = () => qa.lua1(`local b = PuzzlesPeonsDB.profile.bounties
    return b.ends .. ":" .. b.rows[1].id .. "," .. b.rows[2].id .. "," .. b.rows[3].id`);
  const first = board();
  qa.mustClickText('Feats');
  // 14 milestone Feats and one "every stage" Feat per listed dungeon.
  const featCount = qa.lua1('return #PP_NS.Feats.list(PuzzlesPeonsDB)');
  qa.check(featCount === qa.lua1('return 14 + #PP_NS.DungeonOrder') && featCount === 35, `the Feats list has a row per chain dungeon (${featCount})`); // #85: 25 before, #86: 29 before, #91: 31 before, #92: 33 before
  qa.check(qa.containing(`0 / ${featCount} earned`).length === 1, 'a new profile can browse the Feats list');
  qa.mustClickText('Back');
  // Play the main-stage run from Home, with the lead-up wins and levels set up as saved progress.
  qa.lua1(`PP_PROBE.openDungeon("elwynn")
    local p = PuzzlesPeonsDB.profile
    p.tutorial.drag = true
    for _, e in pairs(p.collection) do e.level = 10 end
    PP_NS.UI.Refresh()
    return 1`);
  qa.startDungeon('elwynn');
  const result = qa.playRun({ stats: ctx.stats });
  qa.check(result.result === 'victory', 'wins Elwynn through the battle UI');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.feats["stages:elwynn"]') === true,
    'the last stage earns the Elwynn Feat in the commit');
  const featShown = () => qa.lua1('local t = PP_NS.Toasts.State(); return t.shown and t.current.feat') === true;
  // #82: the alert waits for the Results reveal to finish.
  for (let i = 0; i < 120 && !featShown(); i++) qa.advance(200);
  qa.check(featShown(),
    'the Feat alert plays after the move');
  qa.leaveResults();
  qa.mustClickText('Bounties');
  qa.check(board() === first, 'winning and unlocking more stages leaves the current posters in place');
  qa.check(qa.lua1(`local b = PuzzlesPeonsDB.profile.bounties
    for _, r in ipairs(b.rows) do if r.id == "murloc" then return r.progress end end`) === 1,
    'the Murloc leader gets one of three wins');
  qa.mustClickText('Feats');
  // UI pass (#112): unearned Feats list first, so an earned row may sit below the fold; check the list's data.
  qa.check(qa.lua1(`local rows = PP_NS.UI.Data.feats(); for _, r in ipairs(rows) do if r.done then return true end end return false`) === true,
    'the Feats list marks Elwynn earned');
  qa.mustClickText('Weekly');
  const reset = qa.lua1('return PuzzlesPeonsDB.profile.bounties.ends');
  qa.w.setServerTime(reset + 1);
  qa.advance(15200);
  qa.check(board() !== first, 'the board refreshes at the server reset while open');
  qa.check(qa.lua1(`for _, r in ipairs(PuzzlesPeonsDB.profile.bounties.rows) do
    if r.progress ~= 0 then return false end
  end return true`) === true, 'the new posters begin at zero');
});

// ---- Zones (#70, part A) through the real UI. A new player's Home is the chain alone; the first Elwynn clear names the two
// zones it opened (nothing is written for them), and Home groups its list into Dungeons and Zones. Each header counts its
// entries and folds away with its Hide button (remembered over a /reload); an icon in a folded header's strip brings its
// card back. A zone's stages play from its card: the battle header names the stage, a first clear pays 1 Candle and opens
// the next stage, and the last stage (Mo'grosh Stronghold) pays 2 Candles, opens nothing and has no medals.
const zonesScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 7001 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('kobold');
  const L = `${HOME}.list`;
  const header = (id) => qa.lua1(`for i, c in ipairs(${L}.cells) do
    if c:IsVisible() and c.head and c.head:IsShown() and c.head.section.section == "${id}" then return i end end return nil`);
  const headers = () => qa.lua1(`local o = {} for _, it in ipairs(${L}.items) do if it.section then o[#o + 1] = it.section end end
    return table.concat(o, ",")`);
  // Wave 10: up to 60 steps, since Loch Modan's card now sits more than 20 rows down (twenty-one chain cards before it).
  const toTop = () => { for (let k = 0; k < 60 && qa.lua1(`return ${L}.offset`) > 0; k++) qa.wheel(L, 1); qa.unhover(); };
  const firstClearGrant = () => qa.lua1(`local r = PuzzlesPeonsDB.lastResult
    for _, g in ipairs(r and r.currency and r.currency.grants or {}) do if g.source == "firstClear" then return g.amount .. ":" .. g.detail end end
    return ""`);
  toHome(qa);
  qa.check(headers() === '', 'a new player sees the chain alone, with no section headers');

  // ---- Elwynn's main stage, won through the battle UI: Results names the zones it opened.
  qa.lua1(`PP_PROBE.openDungeon("elwynn"); local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, e in pairs(p.collection) do e.level = 8 end; PP_NS.UI.Refresh(); return 1`);
  qa.startDungeon('elwynn');
  const r0 = qa.playRun({ stats: ctx.stats });
  qa.check(r0.result === 'victory', `Elwynn Forest won (got ${r0.result})`);
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.lastResult; return table.concat(r.unlockedZones or {}, ",")') === 'durotar,loch_modan,silverpine',
    'the first Elwynn clear opens Durotar, Loch Modan and Silverpine Forest');
  qa.check(qa.containing('New dungeon unlocked: Westfall, and 3 zones').length > 0, 'Results adds the three zones to the unlock line');
  const zoneTip = qa.tipOf(`${RES}.news[${qa.lua1(`for i, l in ipairs(${RES}.news) do if l:IsShown() and l.text:GetText():find("3 zones", 1, true) then return i end end return 1`)}]`);
  qa.check(/^New zones \| Durotar, Loch Modan, Silverpine Forest/.test(zoneTip), `and its tooltip names them (${zoneTip})`);
  qa.unhover();
  qa.check(qa.lua1('local d = PuzzlesPeonsDB.profile.dungeons; return d.durotar == nil and d.loch_modan == nil and d.silverpine == nil') === true,
    'opening a zone writes nothing to the save');
  qa.leaveResults('Continue');

  // ---- Home, grouped.
  toHome(qa);
  qa.check(headers() === 'dungeon,zone,kalimdor', `the list is grouped: Dungeons, then Zones (${headers()})`);
  qa.check(qa.lua1(`return ${L}.items[1].section`) === 'dungeon' && qa.lua1(`return ${L}.items[2].key`) === 'elwynn',
    'the Dungeons header leads the list, Elwynn under it');
  const lm = qa.homeCell('loch_modan');
  qa.check(!!lm && qa.lua1(`return ${L}.cells[${lm}].stagesChip.label:GetText()`) === 'Stage 1/3', 'Loch Modan starts at Stage 1/3');
  qa.check(/First clear: 1 Candle/.test(plain(qa.lua1(`return ${L}.cells[${lm}].state:GetText()`))), "its card says what the stage's first clear pays");
  const rr = qa.homeCell('redridge');
  qa.check(!!rr && plain(qa.lua1(`return ${L}.cells[${rr}].state:GetText()`)) === 'Locked: clear Ragefire Chasm first',
    `Redridge waits for Ragefire Chasm (${rr && plain(qa.lua1(`return ${L}.cells[${rr}].state:GetText()`))})`);
  // The Zones header sits just above Loch Modan's card: the wheel brings it on screen.
  qa.homeCell('loch_modan');
  for (let k = 0; k < 4 && !header('zone'); k++) qa.wheel(L, 1);
  qa.unhover();
  const zh = header('zone');
  // Every zone is listed, open or locked (part A's three and part B's two).
  const nZones = qa.lua1('return #PP_NS.Zones.order()');
  const nEastern = qa.lua1('return PP_NS.UI.Data.homeSection("zone").total');
  if (qa.check(!!zh, 'the Zones header is on screen over the zone cards')) {
    qa.check(new RegExp(`^Eastern Kingdoms +${nEastern}$`).test(plain(qa.lua1(`return ${L}.cells[${zh}].head.title:GetText()`))), `the Zones header counts its ${nEastern} zones`);
    qa.check(qa.lua1(`local n = 0 for _, c in ipairs(${L}.cells[${zh}].head.chips) do if c:IsShown() then n = n + 1 end end return n`) === nEastern,
      'its strip has an icon for each zone');
    const tip = qa.tipOf(`${L}.cells[${zh}].head.chips[3]`);
    qa.check(/Redridge Mountains/.test(tip) && /Ragefire Chasm/.test(tip), `a locked zone's icon names it and its lock (${tip})`);
    qa.unhover();
  }

  // ---- Fold the Dungeons: the Zones header moves up, and the fold survives a /reload.
  toTop();
  const dh = header('dungeon');
  if (qa.check(!!dh, 'the Dungeons header is on screen at the top')) {
    qa.clickRegion(`${L}.cells[${dh}].head.fold`, 'Hide the dungeons');
    qa.unhover();
    qa.check(qa.lua1('return PuzzlesPeonsDB.settings.foldDungeons') === true, 'Hide folds the Dungeons section');
    qa.check(qa.lua1(`return #${L}.items`) === 3 + nZones && qa.lua1(`return ${L}.items[3].key`) === 'loch_modan',
      'the list is the three headers and the zones');
    qa.check(plain(qa.lua1(`return ${L}.cells[${dh}].head.fold.label:GetText()`)) === 'Show', 'the button now says Show');
  }
  qa.reload(cov); qa.open(); qa.settle(); toHome(qa);
  qa.check(qa.lua1(`return #${L}.items`) === 3 + nZones, 'the fold survives a /reload');
  // The "Next:" line points at a card in the folded section: a click opens the section and lights the card.
  qa.lua1('PuzzlesPeonsDB.profile.gold = 0; PP_NS.UI.Refresh(); return 1');
  toHome(qa);
  const goal = qa.lua1(`local g = ${HOME}.goal; return g and (g.kind .. ":" .. tostring(g.target)) or ""`);
  if (qa.check(goal === 'dungeon:westfall', `the Next line points at Westfall's next stage (${goal})`)) {
    qa.clickRegion(`${HOME}.next`, 'the Next line');
    qa.unhover();
    qa.check(qa.lua1('return PuzzlesPeonsDB.settings.foldDungeons == nil') === true, 'the Next line opens the folded Dungeons section');
    qa.check(qa.lua1(`for _, c in ipairs(${L}.cells) do if c:IsVisible() and c.key == "westfall" then return true end end return false`) === true,
      "and Westfall's card is on screen");
    // The "more" tab below names the hidden cards and the Zones header.
    const moreTip = qa.lua1(`return ${L}.more[2]:IsShown()`) ? qa.tipOf(`${L}.more[2]`) : '';
    qa.check(/Eastern Kingdoms: /.test(moreTip), `the "more" tab's tooltip names the Zones header (${moreTip})`);
    qa.unhover();
  }
  qa.lua1('PP_NS.UI.Data.setSectionFolded("dungeon", true); PP_NS.UI.Refresh(); return 1');
  toHome(qa);
  // A strip icon brings Westfall's card back and unfolds the section.
  const dh2 = header('dungeon');
  if (qa.check(!!dh2, 'the folded Dungeons header is on screen')) {
    qa.clickRegion(`${L}.cells[${dh2}].head.chips[2]`, 'the Westfall icon');
    qa.unhover();
    qa.check(qa.lua1('return PuzzlesPeonsDB.settings.foldDungeons == nil') === true, 'the icon unfolds the section');
    qa.check(qa.lua1(`for _, c in ipairs(${L}.cells) do if c:IsVisible() and c.key == "westfall" then return true end end return false`) === true,
      "and Westfall's card is on screen");
  }

  // ---- Loch Modan's first stage from its card: the battle header, its Candle and the next stage.
  qa.startDungeon('loch_modan');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'silver_stream_mine', "the card plays the zone's first stage");
  qa.check(qa.containing('Loch Modan: Silver Stream Mine').length > 0 || qa.containing('Silver Stream Mine').length > 0,
    'the battle header names the stage');
  const r1 = qa.playRun({ stats: ctx.stats });
  qa.check(r1.result === 'victory', `Silver Stream Mine won (got ${r1.result})`);
  qa.check(firstClearGrant() === '1:loch_modan:silver_stream_mine' && qa.lua1('return PuzzlesPeonsDB.lastResult.unlockedStage') === 'ironband_excavation',
    `its first clear pays 1 Candle and opens Ironband's Excavation Site (${firstClearGrant()})`);
  qa.check(qa.containing('Next stage open').length > 0, 'the result says the next stage is open');
  qa.leaveResults('Continue');

  // ---- The last stage: 2 Candles, nothing opened, no medals.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; PP_NS.Stages.markCleared(p.dungeons.loch_modan, "loch_modan")
    for _, e in pairs(p.collection) do e.level = 20 end; PP_NS.UI.Refresh(); return 1`);
  qa.startDungeon('loch_modan');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.dungeon == "loch_modan" and PuzzlesPeonsDB.run.stage == nil') === true, "the card plays the zone's last stage");
  qa.check(qa.containing("Mo'grosh Stronghold").length > 0, "the battle header names Mo'grosh Stronghold");
  const r2 = qa.playRun({ stats: ctx.stats });
  qa.check(r2.result === 'victory', `Mo'grosh Stronghold won (got ${r2.result})`);
  qa.check(firstClearGrant() === '2:loch_modan', `the zone's last stage pays 2 Candles (${firstClearGrant()})`);
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r.unlocked == nil and r.unlockedZones == nil and #r.medals == 0') === true,
    'it opens nothing and pays no medal');
  qa.leaveResults('Continue');
  const lm2 = qa.homeCell('loch_modan');
  qa.check(!!lm2 && /^Cleared 1 time/.test(plain(qa.lua1(`return ${L}.cells[${lm2}].state:GetText()`))), 'the Loch Modan card says it is cleared');
  qa.check(qa.lua1(`local n = 0 for _, m in ipairs(${L}.cells[${lm2}].medals) do if m:IsShown() then n = n + 1 end end return n`) === 0,
    'a zone card shows no medals');
  qa.checkIdle('home idle after the zones');
  ctx.info.push(`#70: Silver Stream Mine ${r1.moves} moves, Mo'grosh Stronghold ${r2.moves}`);
};
scenario('zones', 'ZONES (#70) through the real UI: a new player has no sections; the first Elwynn clear names the zones it opened and Home groups into Dungeons and Zones; a header folds its section (kept over a /reload) and a strip icon brings a card back; a zone stage pays 1 Candle and opens the next; the last stage pays 2 and opens nothing', (ctx) => zonesScenario(ctx, 1));
scenario('zonesSmall', 'the same at UI scale 0.64', (ctx) => zonesScenario(ctx, 0.64));

// ---- Zones (#70, part B): Duskwood and the Wetlands, both opened by the Deadmines' main-stage clear (Core/Zones.lua).
scenario('zonesB', 'Duskwood and the Wetlands open after the Deadmines, show stage names and Candle rewards, and offer a Book source for the Bluegill Oracle', (ctx) => {
  const qa = ctx.make({ seed: 7002, uiScale: 0.64, anim: 'minimal' });
  qa.chooseStarter('murloc');
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'murloc_forager', 'murloc_coastrunner', 'water_elemental'], 25,
    // An Elwynn clear opens Loch Modan and Silverpine Forest, so Home lists the Zones section (A's grouping).
    'p.dungeons.duskwood, p.dungeons.wetlands = nil, nil; p.dungeons.elwynn.clears = 1');
  const H = 'PP_PROBE.screens.home';
  const P = `${H}.stagePanel`;
  const view = (key) => {
    for (let i = 0; i < 12 && !qa.homeCell(key); i++) qa.wheel(`${H}.list`, -1);
    qa.unhover();
    return qa.homeCell(key);
  };
  toHome(qa);
  const locked = view('duskwood');
  qa.check(locked > 0 && qa.containing('Locked: clear The Deadmines first').length > 0, 'Duskwood names its prerequisite');
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.tutorial.drag, p.tutorial.helperHint = true, true
    for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do
      p.dungeons[k] = { unlocked = true, clears = 1 }
      PP_PROBE.clearStages(k)
    end
    return 1`);
  qa.reload(cov); qa.open(); qa.settle();
  for (const [zone, name, first, next, last, zoneName] of [
    ['duskwood', 'Raven Hill', 'raven_hill', 'rotting_orchard', "Roland's Doom", 'Duskwood'],
    ['wetlands', 'Menethil Harbor', 'menethil_harbor', 'dun_modr', 'Grim Batol Foothills', 'The Wetlands'],
  ]) {
    const cell = view(zone);
    qa.check(cell > 0, `${zone} is visible`);
    qa.clickRegion(`${H}.list.cells[${cell}].stagesChip`, `${zone} stage chip`);
    const rows = () => qa.lua1(`local out = {} for _, r in ipairs(${P}.rows) do if r:IsShown() then
      out[#out + 1] = r.stage.name .. ":" .. r.start.label:GetText() end end return table.concat(out, "|")`);
    qa.check(rows().startsWith(`${name}:Start|`) && rows().endsWith(`|${last}:Locked`), `the zone starts at its first stage (${rows()})`);
    qa.clickRegion(`${P}.rows[1].start`, `${name} Start`);
    qa.advance(1500);
    qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === first, `the row starts ${name}`);
    qa.check(qa.containing(`${zoneName}: ${name}`).length > 0, `the battle header names ${name}`);
    const result = qa.playRun({ stats: ctx.stats });
    qa.check(result.result === 'victory', `${name} won in ${result.moves} moves`);
    qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult
      for _, g in ipairs(r.currency and r.currency.grants or {}) do
        if g.source == "firstClear" then return r.unlockedStage == "${next}" and g.amount == 1 end
      end return false`) === true, 'the win pays 1 Candle and opens the next stage');
    qa.leaveResults('Continue');
    if (qa.lua1(`return ${P}:IsShown()`)) qa.clickRegion(`${P}.chip`, 'close stage list');
    qa.lua1(`PP_PROBE.clearStages("${zone}"); PP_NS.UI.Refresh(); return 1`);
    view(zone);
    qa.startDungeon(zone);
    qa.advance(1500);
    qa.check(qa.containing(`${zoneName}: ${last}`).length > 0, `the final battle names ${last}`);
    qa.lua1(`local ns = PP_NS
      local run = PuzzlesPeonsDB.run
      run.floor = run.floors
      for _, enemy in ipairs(run.enemies) do enemy.hp, enemy.dead = 0, true end
      ns.Game._finishRun(PuzzlesPeonsDB, "victory", {})
      ns.UI.Show("results")
      return 1`);
    qa.advance(1000);
    qa.check(qa.containing('Next stage open').length === 0, 'the zone result opens no next stage');
    qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult
      for _, g in ipairs(r.currency and r.currency.grants or {}) do
        if g.source == "firstClear" then return g.amount == 2 end
      end return false`) === true, 'the final clear pays 2 Candles');
    qa.leaveResults('Continue');
  }
  qa.check(qa.lua1(`local place = PP_NS.Book.places(PuzzlesPeonsDB.profile, "bluegill_oracle", true)[1]
    return place and place.name == "The Wetlands: Menethil Harbor" and place.base == 0.15`) === true, 'the Book points to Menethil Harbor');
});

// #77: the continent strips navigate independently, and the Kraul presents its natural preemptive wall.
function kalimdorScenario(ctx, scale) {
  const qa = ctx.make({ seed: 7773, uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('murloc');
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'murloc_forager', 'murloc_coastrunner', 'water_elemental'], 25,
    `PP_PROBE.setLevels(99); p.dungeons.elwynn.clears = 1; p.dungeons.westfall.clears = 0
     p.dungeons.stockade.clears = 1; p.dungeons.razorfen_kraul, p.dungeons.gnomeregan = nil, nil
     p.tutorial.helperHint = true; PP_NS.Profile.repair(p)
     PP_NS.UI.Data.setSectionFolded("dungeon", true); PP_NS.UI.Data.setSectionFolded("zone", true)
     PP_NS.UI.Data.setSectionFolded("kalimdor", true)`);
  toHome(qa);
  const L = `${HOME}.list`;
  const head = (id) => qa.lua1(`for i, c in ipairs(${L}.cells) do
    if c:IsVisible() and c.head:IsShown() and c.head.section.section == "${id}" then return i end end`);
  const east = head('zone');
  const kal = head('kalimdor');
  if (!qa.check(!!east && !!kal, 'both continent headers are visible when folded')) return;
  const K = `${L}.cells[${kal}].head`;
  qa.check(plain(qa.lua1(`return ${K}.title:GetText()`)) === 'Kalimdor  5', 'Kalimdor counts its five zones (#88 adds Stonetalon, Ashenvale and Thousand Needles)');
  const locked = qa.tipOf(`${K}.chips[2]`);
  qa.check(/The Barrens/.test(locked) && /Clear Westfall/.test(locked), 'the dim Barrens icon names Westfall');
  qa.unhover();
  qa.clickRegion(`${K}.chips[1]`, 'Durotar icon');
  qa.check(qa.lua1('return PuzzlesPeonsDB.settings.foldZones == true and PuzzlesPeonsDB.settings.foldKalimdor == nil') === true,
    'the Durotar icon unfolds Kalimdor alone');
  if (qa.startDungeon('durotar')) {
    qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'valley_of_trials', 'Durotar starts in the Valley of Trials');
    const r = qa.playRun({ stats: ctx.stats });
    qa.check(r.result === 'victory' && qa.lua1('return PuzzlesPeonsDB.lastResult.unlockedStage') === 'razor_hill',
      'the Valley clear opens Razor Hill');
    qa.leaveResults('Continue');
  }

  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.dungeons.westfall.clears = 1
    PP_NS.UI.Data.setSectionFolded("dungeon", false)
    PP_PROBE.openDungeon("razorfen_kraul"); PP_NS.UI.Refresh(); return 1`);
  qa.check(qa.lua1('return PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, "barrens")') === true, 'Westfall opens the Barrens');
  // #83: the Kraul's enemies have x1.2 HP and ATK since the long game; a borrowed helper makes the team of six every balance
  // row plays with (#62), so the scripted planner still wins the run whose wall, trophy and Heroic this scenario checks.
  borrowFor(qa, 'water_elemental', 30);
  if (!qa.startDungeon('razorfen_kraul')) return;
  qa.check(qa.lua1(`return ${BS}.hintKey`) === 'razorfen_kraul', 'the battle explains the thorn walls');
  let testedWall = false;
  const r = qa.playRun({ stats: ctx.stats, onTurn: () => {
    if (testedWall || !tapeList(qa)) return;
    testedWall = true;
    const cells = tapeList(qa).split(',').map(Number);
    qa.check(cells.length === 5 && qa.lua1(VIEW_HAZ2) === '', 'Aggem raises a column, which matches the board view');
    const turn = qa.lua1('return PuzzlesPeonsDB.run.turn');
    const cell = cells[0];
    qa.drag([cell, cell % 6 === 0 ? cell - 1 : cell + 1]);
    qa.settle();
    qa.check(qa.lua1('return PuzzlesPeonsDB.run.turn') === turn, 'a drag starting in the wall uses no turn');
  } });
  qa.check(testedWall, 'a natural thorn wall was presented');
  qa.check(r.result === 'victory', `Razorfen Kraul won (got ${r.result} in ${r.moves} moves, floor ${qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.floor')})`);
  qa.check(qa.lua1(`local res = PuzzlesPeonsDB.lastResult
    return res.unlocked == "gnomeregan" and PuzzlesPeonsDB.profile.items.razorflank_idol == 1`) === true,
    'the first clear awards Razorflank\'s Idol and opens Gnomeregan');
  qa.leaveResults('Continue');
  const row = qa.homeCell('razorfen_kraul');
  if (qa.check(!!row, 'the cleared Kraul card is visible')) {
    qa.clickRegion(`${L}.cells[${row}].mode.halves[2]`, 'Kraul Heroic');
    qa.check(qa.containing('Bristle Fury').length > 0, 'the Heroic face names its modifier');
  }
}
scenario('kalimdor', 'the continent strip, Durotar stage clear, and the Kraul\'s wall, trophy and Heroic', (ctx) => kalimdorScenario(ctx, 1));
scenario('kalimdorSmall', 'the Kalimdor flow at UI scale 0.64', (ctx) => kalimdorScenario(ctx, 0.64));

scenario('commendations', 'release single and bulk copies with protection and confirmation, then buy and see the Quartermaster rotate', (ctx) => {
  const reset = 5 * 86400 + 15 * 3600 + 3000 * 604800;
  const qa = ctx.make({ seed: 7474, serverTime: reset - 120 });
  qa.chooseStarter('kobold');
  const panel = `${TEAMS}.releasePanel`;
  // #110: a starter squad has nothing spare: one line says so, with no list of Kept rows and no Bulk release.
  qa.mustClickText('Team');
  qa.clickRegion(`${TEAMS}.releaseButton`, 'open release with nothing spare');
  qa.check(qa.containing('No spare copies yet. Duplicates from draws and drops show here.').length === 1
    && qa.lua1(`local p = ${panel}; return (p.list:IsShown() or p.bulkButton:IsShown()) and 1 or 0`) === 0,
    'nothing to release: one line, no list and no Bulk release');
  qa.clickText('Done');
  const fixture = `local p = PuzzlesPeonsDB.profile; local add = PP_NS.Profile.addCreature
    PP_RELEASE = { single = add(p, "harvest_golem"), bulk1 = add(p, "hogger"), bulk2 = add(p, "hogger"),
      team = add(p, "harvest_golem"), helper = add(p, "harvest_golem"), last = add(p, "timber_wolf"),
      contract = add(p, "defias_pillager") }
    add(p, "defias_pillager"); add(p, "hogger")
    p.teams[5][1] = PP_RELEASE.team; p.sharedHelper = PP_RELEASE.helper
    p.contract = { key = "defias_pillager", progress = 1, need = 3 }
    for i = 1, 94 do add(p, "gnoll_shaman") end
    return 1`;
  qa.lua1(fixture);
  const balance = () => qa.lua1('return PuzzlesPeonsDB.profile.commendations or 0');
  const candles = () => qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  const before = candles();
  qa.mustClickText('Team');
  qa.check(qa.containing('Collection over 100').length === 1, 'the oversized collection gets a release reminder');
  qa.clickRegion(`${TEAMS}.collectionBar.chips[2]`, 'show the Frost collection');
  qa.check(qa.lua1(`local f = ${TEAMS}
    return f.collectionTitle:GetLeft() + f.collectionTitle:GetStringWidth() < f.collectionBar:GetLeft()
      and f.releaseButton:GetTop() < f.grid:GetBottom()
      and f.releaseButton:GetBottom() > PP_NS.UI.frame.nav:GetTop()`) === true,
    'the filtered count, collection controls and release button fit above navigation');
  qa.clickRegion(`${TEAMS}.collectionBar.chips[2]`, 'show the whole collection again');
  qa.clickRegion(`${TEAMS}.releaseButton`, 'open release');
  const item = (key) => `(function() for _, r in ipairs(${panel}.list.items) do if r.uid == PP_RELEASE.${key} then return r end end end)()`;
  for (const [key, reason] of Object.entries({
    team: 'On a saved team', helper: 'Shared as your helper', contract: 'Active contract', last: 'Last of its line',
  })) {
    qa.check(qa.lua1(`return ${item(key)}.reason`) === reason, `${key} is protected`);
  }
  // #110: the copies that can go come first, then a "Kept (N)" line over the kept ones.
  const order = qa.lua1(`local seen, bad, head, kept = false, false, nil, 0
    for _, r in ipairs(${panel}.list.items) do
      if r.head then head = r.head elseif r.reason then seen = true; kept = kept + 1 elseif seen then bad = true end
    end
    return (bad and "mixed" or "sorted") .. "|" .. tostring(head) .. "|" .. kept`);
  const [sorted, head, kept] = order.split('|');
  qa.check(sorted === 'sorted' && head === `Kept (${kept})` && Number(kept) >= 4, `releasable rows first, then the Kept line (${order})`);
  qa.check(qa.lua1(`return ${panel}.list.items[1].reason == nil and 1 or 0`) === 1, 'the list opens on a row that can be released');
  const pick = (key) => {
    const index = qa.lua1(`for i, c in ipairs(${panel}.list.cells) do
      if c:IsVisible() and c.item.uid == PP_RELEASE.${key} then return i end end`);
    if (qa.check(!!index, `${key} is visible`)) qa.clickRegion(`${panel}.list.cells[${index}].action`, key);
  };
  const clickRelease = () => qa.mustClickText('Release'); // the confirmation covers the Team controls
  pick('single');
  qa.check(qa.containing('gone for good').length === 1 && balance() === 0, 'single release is quoted before commitment');
  qa.mustClickText('Cancel');
  qa.check(balance() === 0, 'cancel leaves the balance alone');
  pick('single');
  clickRelease();
  qa.check(balance() === 1, 'single release pays one Commendation');
  qa.clickRegion(`${panel}.bulkButton`, 'bulk release');
  pick('bulk1');
  pick('bulk2');
  qa.check(qa.containing('2 selected').length === 1, 'bulk mode totals two selections');
  qa.clickRegion(`${panel}.release`, 'review bulk release');
  qa.check(qa.containing('Release 2 creatures?').length === 1 && balance() === 1, 'bulk release needs confirmation');
  clickRelease();
  qa.check(balance() === 25, 'two bosses pay 24 Commendations');
  qa.mustClickText('Done');
  qa.mustClickText('Recruit');
  qa.mustClickText('Quartermaster');
  qa.check(qa.containing('Commendation Quartermaster').length === 1 && qa.containing('25 Commendations').length > 0,
    'the shop displays its own balance');
  qa.check(!qa.lua1(`return ${RECRUIT}.panel:IsVisible()`), 'the Candle draw is hidden in this tab');
  qa.check(!!shopCell(qa, 'gelihast'), 'Gelihast is on sale before reset');
  // #80: the Idol costs 25 Commendations (6 before), so the three buys take 44: the 25 from the releases and 19 more.
  qa.lua1('PuzzlesPeonsDB.profile.commendations = PuzzlesPeonsDB.profile.commendations + 19; PP_NS.UI.Refresh(); return 1');
  shopBuy(qa, 'fire_essence');
  shopBuy(qa, 'idol_of_awakening');
  shopBuy(qa, 'harvest_golem');
  qa.check(balance() === 0 && candles() === before, 'the material, idol and creature use only Commendations');
  qa.check(qa.lua1(`local p = PuzzlesPeonsDB.profile
    return p.items.fire_essence == 1 and p.items.idol_of_awakening == 1
      and p.collection[p.nextUid - 1].acquired == "quartermaster"`) === true, 'all three purchases were granted above the soft limit');
  qa.w.setServerTime(reset + 1);
  qa.advance(1200);
  qa.check(!shopCell(qa, 'gelihast') && !!shopCell(qa, 'hogger'), 'the open shop swaps bosses at the weekly reset');
  qa.mustClickText('Dungeons');
  qa.check(qa.lua1(`return ${RECRUIT}:GetScript("OnUpdate") == nil`) === true, 'leaving the Quartermaster stops the rotation poll');
  qa.startDungeon('elwynn');
  qa.mustClickText('Menu');
  qa.mustClickText('Team');
  qa.clickRegion(`${TEAMS}.releaseButton`, 'release during a run');
  qa.check(!qa.lua1(`return ${panel}:IsVisible()`), 'release is locked during a run');
  qa.reload();
  qa.check(balance() === 0 && candles() === before, 'the spends survive reload');
});

// #83 and #80, the long game: caps of 30 / 40 / 50, Team's Train line at the cap naming the limit break and what it needs
// (Game.capSinks), a bulk Train commit that equals the single Trains (Game.trainLevels; its button is #81's), and the
// Feats that pay materials of the leader's colour instead of an Idol.
scenario('longgame83', 'THE LONG GAME (#83, #80) through the real UI: a creature at the 2-star cap of 30 shows its limit break on the Train line and the disabled button tooltip, then plus points at its final cap; a bulk Train commit levels a creature and Team shows it; the Feats list pays materials', (ctx) => {
  const qa = ctx.make({ seed: 8301 });
  qa.w.setServerTime(CANDLE_T0);
  qa.chooseStarter('murloc');
  toHome(qa);
  const plainText = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '');
  qa.check(qa.lua1('return PP_NS.Progression.maxLevel("murloc_tidehunter") .. "/" .. PP_NS.Progression.maxLevel("murloc_tidecaller") .. "/" .. PP_NS.Progression.maxLevel("hogger")') === '30/50/40',
    'caps: a 2-star 30, the Tidecaller (4-star) 50, Hogger (3-star) 40');
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.collection[1].level, p.collection[1].xp = 30, 0
    p.collection[2].level = 10
    p.items.frost_essence = 2; p.gold = 20000
    PP_NS.UI.Refresh(); return 1`);
  qa.mustClickText('Team');
  qa.advance(300);
  const T = 'PP_PROBE.screens.team';
  const cardOf = (uid) => qa.lua1(`local f = ${T}; for i, c in ipairs(f.grid.cells) do if c:IsVisible() and c.info and c.info.uid == ${uid} then return i end end return nil`);
  qa.clickRegion(`${T}.grid.cells[${cardOf(1)}]`, 'the leader at the cap');
  const line = () => plainText(qa.lua1(`return ${T}.detail.trainLine:GetText()`));
  qa.check(line() === 'Train: at the cap. Limit break: 15,500 gold, Rime Pearl x5.', `the Train line names the limit break (${line()})`);
  // #110: at the cap the Train button is the limit break; off while the Rime Pearls are short, with the reason.
  qa.check(qa.lua1(`return ${T}.detail.train.label:GetText()`) === 'Limit break' && qa.lua1(`return ${T}.detail.train:IsOn() and 1 or 0`) === 0,
    'at the cap the Train button reads Limit break, off without the material');
  qa.clickRegion(`${T}.detail.train`, 'Limit break short of material');
  qa.check(qa.containing('You need more Rime Pearl.').length > 0, 'a click says what is missing');
  qa.check(qa.lua1(`return ${T}.detail.setLeader:IsShown() and 1 or 0`) === 0, 'the leader has no Set as leader button');
  qa.hoverRegion(`${T}.detail.train`);
  qa.check(qa.containing('A limit break in Upgrades raises the cap to 35.').length > 0, 'the tooltip says what the limit break does');
  qa.check(qa.containing('It costs 15,500 gold and Rime Pearl x5. You have 2.').length > 0, 'and what it costs and what is held');
  qa.unhover();
  // With the material, Limit break is the primary action and opens Upgrades.
  qa.lua1('PuzzlesPeonsDB.profile.items.frost_essence = 5; PP_NS.UI.Refresh(); return 1');
  qa.clickRegion(`${T}.grid.cells[${cardOf(1)}]`, 'the leader with its Rime Pearls');
  qa.check(qa.lua1(`return ${T}.detail.train:IsOn() and 1 or 0`) === 1, 'Limit break is on once the material is held');
  qa.clickRegion(`${T}.detail.train`, 'Limit break');
  qa.check(qa.lua1(`return ${T}.upgradePanel ~= nil and ${T}.upgradePanel:IsShown() and 1 or 0`) === 1, 'Limit break opens Upgrades');
  qa.clickRegion(`${T}.upgradePanel.done`, 'Done');
  qa.lua1('PuzzlesPeonsDB.profile.items.frost_essence = 2; PP_NS.UI.Refresh(); return 1');
  qa.lua1('local e = PuzzlesPeonsDB.profile.collection[1]; e.limitBreak, e.level = 10, 40; PP_NS.UI.Refresh(); return 1');
  qa.clickRegion(`${T}.grid.cells[${cardOf(1)}]`, 'the leader at its final cap');
  qa.check(line().startsWith('Train: at its final cap. Plus points in Upgrades: ') && line().endsWith(' gold each.'), `then plus points (${line()})`);
  // Bulk Train: one commit for what single Trains would buy; Team shows the new level.
  const q = qa.lua1('local q = PP_NS.Game.trainQuote(PuzzlesPeonsDB, 2, 3); return q.levels .. ":" .. q.cost');
  const [levels, cost] = q.split(':').map(Number);
  const gold0 = qa.lua1('return PuzzlesPeonsDB.profile.gold');
  qa.check(qa.lua1('local ok = PP_NS.Game.trainLevels(PuzzlesPeonsDB, 2, 3); PP_NS.UI.Refresh(); return ok and 1 or 0') === 1, `a bulk Train of ${levels} levels for ${cost} gold commits`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.collection[2].level') === 10 + levels && qa.lua1('return PuzzlesPeonsDB.profile.gold') === gold0 - cost,
    'the level and the gold moved by the quote');
  qa.clickRegion(`${T}.grid.cells[${cardOf(2)}]`, 'the trained creature');
  qa.check(qa.containing(`Level ${10 + levels} / 30`).length > 0, 'Team shows the new level against the cap of 30');
  // Feats pay materials now. (Wave 8: #81 opens the Bounties screen with the first Feat; one is earned here.)
  qa.lua1('PuzzlesPeonsDB.profile.feats = { first_win = true }; PP_NS.UI.RefreshNav(); return 1');
  qa.mustClickText('Dungeons');
  qa.mustClickText('Bounties');
  qa.mustClickText('Feats');
  qa.check(qa.containing('3 materials').length > 0, 'the Feats list pays materials');
  qa.check(qa.containing('1 Idol').length === 0, 'and no Feat pays an Idol');
});

// ---- #82: the bugs from the #78 review. A borrowed helper is for one run: the pick clears when the run starts, Home asks
// which helper goes along before the next start (the last one picked again at today's level, one click on "Start run";
// "No helper" goes without), and Run again takes the same helper. The "N more" tabs stop short of the Supplies button
// once Rank 20 adds the third supply slot. Smaller ones: no Candle balance on the starter screen, Recruit opens on Draw,
// the Quartermaster's button names its currency, the daily panel's close button reads Back, slot 6 has two captions,
// the helper hint is not said twice, the awakenings hint skips a collection with nothing left to unlock, and a Feat
// alert waits for the Results reveal.
const review82Scenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8201 + (scale === 1 ? 0 : 1), uiScale: scale, helperAsk: true, anim: 'minimal', serverTime: CANDLE_T0 });
  const D = 'PP_NS.UI.Data';
  const panel = `${HOME}.helpers`;
  const panelShown = () => qa.lua1(`local h = ${panel}; return h ~= nil and h:IsShown()`) === true;
  const caption6 = () => plain(qa.lua1(`return ${HOME}.team.cards[6].caption:GetText()`));
  // The run's borrowed member (the team array is packed: a four-creature squad has its helper fifth).
  const helperOf = () => qa.lua1('local r = PuzzlesPeonsDB.run; for _, m in ipairs(r and r.team or {}) do if m.borrowed then return m.key .. "|" .. m.borrowed.from end end return ""');
  // The starter screen: no Candle balance before there is a team to earn one.
  qa.open();
  qa.check(qa.screen() === 'starter' && qa.lua1('return PuzzlesPeonsFrame.candles:IsShown()') === false, 'the starter screen shows no Candle balance');
  qa.esc();
  qa.chooseStarter('kobold');
  qa.check(qa.lua1('return PuzzlesPeonsFrame.candles:IsShown()') === true, 'Home shows the balance');
  // The first run, the tutorial: its Feat alert waits for the reveal.
  if (!qa.startDungeon('elwynn')) return;
  qa.playRun({ stats: ctx.stats });
  let featDuringReveal = false;
  for (let t = 0; t < 30000 && qa.lua1(`return ${RES}.timeline:IsPlaying()`); t += 100) {
    if (qa.lua1('local s = PP_NS.Toasts.State(); return s.shown and s.current ~= nil and s.current.feat == true') === true) featDuringReveal = true;
    qa.advance(100);
  }
  qa.check(!featDuringReveal, 'no Feat alert plays over the Results reveal');
  qa.leaveResults('Continue');
  toHome(qa);
  // The helper hint and the line under the team said the same thing: with the hint up, the line is empty.
  qa.check(qa.lua1(`return ${HOME}.helperHint:IsShown()`) === true && plain(qa.lua1(`return ${HOME}.team.helper:GetText()`)) === '',
    `the helper hint is up and the team's helper line does not repeat it (${plain(qa.lua1(`return ${HOME}.team.helper:GetText()`))})`);
  qa.mustClickText('Got it');
  qa.check(/^No helper yet\./.test(plain(qa.lua1(`return ${HOME}.team.helper:GetText()`))), 'after Got it the line says it once');
  qa.check(caption6() === 'Helper', `slot 6 reads Helper (${caption6()})`);
  // Borrow a guildmate's helper from the slot-6 card (a guild record stays put; the day's adventurers follow the frontier).
  qa.w.receiveAddonMessage(qa.lua1('return PP_NS.Helpers.PREFIX'), 'H:1:black_whelp:9:1:', 'GUILD', 'Ada Lender');
  qa.advance(1100);
  qa.clickRegion(`${HOME}.team.cards[6]`, 'the slot-6 card');
  qa.check(panelShown() && plain(qa.lua1(`return ${panel}.title:GetText()`)) === 'Helpers' && plain(qa.lua1(`return ${panel}.done.label:GetText()`)) === 'Done',
    'the picker opens as before from the card');
  qa.clickRegion(`${panel}.list.cells[1].borrow`, 'Borrow');
  const borrowed = qa.lua1(`local h = ${D}.pickedHelper(); return h and (h.key .. "|" .. h.from) or ""`);
  qa.check(borrowed !== '', `a helper is borrowed (${borrowed})`);
  qa.clickRegion(`${panel}.done`, 'Done');
  qa.check(caption6() === 'Borrowed', `slot 6 reads Borrowed (${caption6()})`);
  qa.mustClickText('Team'); qa.advance(300);
  qa.check(plain(qa.lua1(`return ${TEAMS}.slots[6].caption:GetText()`)) === 'Borrowed', 'so does Team');
  // A pick is a choice already made: the next start asks nothing. The pick goes out with the run and is gone from Home.
  qa.lua1('PP_PROBE.openDungeon("elwynn"); return 1');
  if (!qa.startDungeon('elwynn')) return;
  qa.check(helperOf() === borrowed, `the run has the borrowed helper in slot 6 (${helperOf()})`);
  qa.check(qa.lua1(`return ${D}.pickedHelper() == nil`) === true, 'the borrow is used up when the run starts');
  qa.playRun({ stats: ctx.stats });
  // Run again takes the same helper again.
  qa.leaveResults('Run again');
  qa.check(qa.screen() === 'battle' && helperOf() === borrowed, `Run again goes with the same helper (${helperOf()})`);
  qa.playRun({ stats: ctx.stats });
  qa.leaveResults('Continue');
  toHome(qa);
  qa.check(caption6() === 'Helper' && qa.lua1(`return ${HOME}.team.cards[6].info == nil`) === true, `after the run slot 6 is empty again (${caption6()})`);
  // The next Start asks first, with the last helper picked again.
  qa.clickRegion(`${HOME}.list.cells[${qa.homeCell('elwynn')}].start`, 'Elwynn Start');
  qa.advance(300);
  qa.check(qa.screen() === 'home' && panelShown(), 'Start asks which helper goes along');
  qa.check(plain(qa.lua1(`return ${panel}.title:GetText()`)) === 'Helper for this run' && plain(qa.lua1(`return ${panel}.done.label:GetText()`)) === 'Start run'
    && qa.lua1(`return ${panel}.without:IsShown() and not ${panel}.friends:IsShown()`) === true, 'the panel offers Start run and No helper');
  qa.check(qa.lua1(`local h = ${D}.pickedHelper(); return h and (h.key .. "|" .. h.from) or ""`) === borrowed, 'the last helper is picked again');
  qa.check(/^Same helper as last time: /.test(plain(qa.lua1(`return ${panel}.status:GetText()`))), `the note says so (${plain(qa.lua1(`return ${panel}.status:GetText()`))})`);
  qa.hoverSweep();
  qa.unhover();
  qa.clickRegion(`${panel}.done`, 'Start run');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && helperOf() === borrowed, 'one click starts the run with the same helper');
  qa.playRun({ stats: ctx.stats });
  qa.leaveResults('Continue');
  toHome(qa);
  qa.clickRegion(`${HOME}.list.cells[${qa.homeCell('elwynn')}].start`, 'Elwynn Start');
  qa.advance(300);
  qa.check(panelShown(), 'asked again');
  qa.clickRegion(`${panel}.without`, 'No helper');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && helperOf() === '', `No helper starts without one (${helperOf()})`);
  qa.playRun({ stats: ctx.stats });
  qa.leaveResults('Continue');
  // Rank 20's third supply slot: the "N more" tabs stop short of the Supplies button, at both ends of the list.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.adventurerRank = p.adventurerRank or {}
    -- The rank that adds the third supply slot (Rank 20 today; Core/Rank.lua owns the milestones).
    local third = 20
    for _, m in ipairs(PP_NS.Rank.MILESTONES) do if (m.supplies or 0) > 0 then third = m.rank; break end end
    p.adventurerRank.xp = PP_NS.Rank.threshold(third)
    PP_PROBE.unlockAll()
    p.dungeons.westfall.clears = 1
    p.dungeons.ragefire.clears = 1   -- #81: the Quartermaster opens with Ragefire Chasm
    return 1`);
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.wells[3]:IsShown()`) === true, 'the supplies milestone shows a third supply slot');
  const tabsClear = () => qa.lua1(`local f = ${HOME}; local edge = f.supplyButton:GetLeft()
    for _, b in ipairs(f.list.more) do
      if b:IsShown() and (b:GetRight() > edge or b.label:GetStringWidth() > b:GetWidth()) then return false end
    end return true`) === true;
  const tabsShown = () => qa.lua1(`local n = 0 for _, b in ipairs(${HOME}.list.more) do if b:IsShown() then n = n + 1 end end return n`);
  qa.check(tabsShown() >= 1 && tabsClear(), `the "N more" tab clears the Supplies button (${tabsShown()} shown)`);
  for (let k = 0; k < 4 && tabsShown() < 2; k++) qa.wheel(`${HOME}.list`, -1);
  qa.check(tabsShown() === 2 && tabsClear(), `both tabs clear it mid-list (${tabsShown()} shown)`);
  // The daily panel goes back with "Back".
  if (qa.check(qa.lua1(`return ${HOME}.dailyBanner ~= nil and ${HOME}.dailyBanner:IsShown()`) === true, 'the daily banner is up')) {
    qa.clickRegion(`${HOME}.dailyBanner`, 'the daily banner');
    qa.check(plain(qa.lua1(`return ${HOME}.dailyPanel.close.label:GetText()`)) === 'Back', 'the daily panel closes with Back');
    qa.clickRegion(`${HOME}.dailyPanel.close`, 'Back');
  }
  // Recruit opens on Draw after the Quartermaster was looked at last (#82); the Quartermaster's button names its currency.
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.mustClickText('Quartermaster'); qa.advance(200);
  const qmLabel = plain(qa.lua1(`for _, c in ipairs(${RECRUIT}.shop.cells) do if c:IsVisible() and c.body and c.body:IsShown() and c.body.buy:IsShown() then return c.body.buy.label:GetText() end end return ""`));
  qa.check(/^\d+ Commendations?$/.test(qmLabel), `the Quartermaster's button reads "${qmLabel}"`);
  const qmFit = qa.lua1(`for _, c in ipairs(${RECRUIT}.shop.cells) do local b = c.body and c.body.buy
    if c:IsVisible() and b and b:IsShown() and b.label:GetStringWidth() > b:GetWidth() - 4 then return b.label:GetText() .. " " .. b.label:GetStringWidth() .. "/" .. b:GetWidth() end end return "ok"`);
  qa.check(qmFit === 'ok', `every Quartermaster button label fits (${qmFit})`);
  qa.mustClickText('Dungeons'); qa.advance(200);
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.check(qa.lua1(`return ${RECRUIT}.mode`) === 'draw', `Recruit opens on Draw, not the Quartermaster left last time (${qa.lua1(`return ${RECRUIT}.mode`)})`);
  qa.unhover();
  const tip = qa.tipOf('PuzzlesPeonsFrame.nav.buttons.recruit');
  qa.check(/Quartermaster/.test(tip), `the Recruit button's tooltip names the Quartermaster (${tip})`);
  qa.unhover();
  // The awakenings hint waits for a creature with something left to unlock.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.open_awaken = nil; p.tutorial.hint_awaken = nil
    for _, e in pairs(p.collection) do e.awoken = nil end
    p.items.idol_of_awakening = 3
    return 1`);
  qa.check(qa.lua1(`return ${D}.featureStates().awaken.open`) === false, 'with every awakening unlocked the awakenings hint stays closed');
  qa.lua1('PP_NS.Profile.addCreature(PuzzlesPeonsDB.profile, "hogger", 0); return 1');
  qa.check(qa.lua1(`return ${D}.featureStates().awaken.open`) === true, 'a new creature with locked awakenings opens it');
  qa.mustClickText('Dungeons'); qa.advance(200);
  qa.checkIdle('home after the review82 checks');
};
scenario('review82', 'BUGS FROM #78 (#82): the borrowed helper goes home after one run, Start asks for the next one with the same helper one click away, Run again keeps it, the header tabs clear Supplies at Rank 20, and the small fixes', (ctx) => review82Scenario(ctx, 1));
scenario('review82Small', 'the same at UI scale 0.64', (ctx) => review82Scenario(ctx, 0.64));

// ---- #81: onboarding. A new player's systems open with progress, each once, with its gate on the locked button: the
// Ledger after the first run (never over the first Home), Feats with the first Feat, the Bounty Board and the daily with
// Westfall, the Quartermaster with the first release (or Ragefire Chasm). Home has no medal legend, no "Pick a dungeon"
// paragraph and no locked contract line, and the "Next:" line never says "Next stage" or nags about gold.
const onboardingScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8101 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: LEDGER_T0, ledger: true, away: true });
  const D = 'PP_NS.UI.Data';
  const nav = (k) => `PuzzlesPeonsFrame.nav.buttons.${k}`;
  const on = (expr) => qa.lua1(`return ${expr}:IsOn()`) === true;
  const ledgerShown = () => qa.lua1('return PP_NS.LedgerUI.IsShown()') === true;
  const nextText = () => plain(qa.lua1(`local n = ${HOME}.next; return n:IsShown() and n.text:GetText() or ""`));
  const dot = (k) => qa.lua1(`return PuzzlesPeonsFrame.nav.dots.${k}:IsShown()`) === true;
  qa.chooseStarter('kobold');
  // The first Home: the player's own. No ledger, no away page, the staged systems locked with their gates.
  qa.check(qa.screen() === 'home' && !ledgerShown() && qa.lua1('return PP_NS.AwayUI.IsShown()') === false, 'the first Home is not covered');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tutorial.away_' + qa.lua1('return PP_NS.Onboarding.AWAY')) === true, 'a new save marks the away page seen without it');
  qa.check(nextText() === 'Next: Northshire Valley, stage 1 of 4 in Elwynn Forest.', `the Next line names the stage once (${nextText()})`);
  qa.check(!qa.lua1(`return ${HOME}.legend:IsShown() or ${HOME}.hint:IsShown() or ${HOME}.contract:IsShown()`), 'no medal legend, no paragraph, no locked contract line');
  qa.check(qa.lua1(`return ${HOME}.dailyBanner == nil or not ${HOME}.dailyBanner:IsShown()`) === true, 'no daily banner');
  qa.check(!on(nav('bounties')), 'Bounties is locked');
  qa.check(/Opens with your first Feat\./.test(qa.tipOf(nav('bounties'))), `its tooltip gives the gate (${qa.tip()})`);
  qa.unhover();
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.check(!on(`${RECRUIT}.tabs.buttons[3]`), 'the Quartermaster tab is locked');
  qa.check(/Opens when you release a spare creature or clear Ragefire Chasm\./.test(qa.tipOf(`${RECRUIT}.tabs.buttons[3]`)), `with its gate (${qa.tip()})`);
  qa.unhover();
  qa.clickRegion(`${RECRUIT}.tabs.buttons[3]`, 'the locked Quartermaster tab');
  qa.check(qa.lua1(`return ${RECRUIT}.mode`) === 'draw', 'a click on it changes nothing');
  qa.mustClickText('Dungeons'); qa.advance(200);
  // The first run: the tutorial. After its Results, Home shows the Ledger's first stamp.
  if (!qa.startDungeon('elwynn')) return;
  qa.playRun({ stats: ctx.stats });
  qa.check(qa.lua1(`return ${D}.systemOpen("ledger")`) === true, 'the Ledger opens once the run is over');
  qa.leaveResults('Continue');
  qa.advance(400);
  qa.check(qa.screen() === 'home' && ledgerShown(), 'the Ledger stamps on the Home after the first Results');
  if (qa.lua1('return PP_NS.LedgerUI.frame.timeline:IsPlaying()')) qa.clickRegion('PP_NS.LedgerUI.frame.panel', 'the ledger (skip)');
  if (ledgerShown()) qa.clickRegion('PP_NS.LedgerUI.frame.panel.ok', 'Continue');
  qa.check(!/gold to spend/.test(nextText()) && !/^Next: Next/.test(nextText()), `no gold nag after the first run (${nextText()})`);
  // Feats: open with the first Feat; the button unlocks with a dot, the Weekly tab stays locked.
  const feat = qa.lua1('return next(PuzzlesPeonsDB.profile.feats or {}) ~= nil');
  if (!feat) qa.lua1('PuzzlesPeonsDB.profile.feats = { first_win = true }; PP_NS.UI.RefreshNav(); return 1');
  qa.mustClickText('Team'); qa.advance(200); qa.mustClickText('Dungeons'); qa.advance(200);
  qa.check(on(nav('bounties')) && dot('bounties'), 'with a Feat, Bounties opens and carries a dot');
  qa.clickRegion(nav('bounties'), 'Bounties');
  qa.check(qa.screen() === 'bounties' && qa.lua1(`return PP_PROBE.screens.bounties.feats`) === true, 'it opens on Feats');
  qa.check(!on('PP_PROBE.screens.bounties.boardTab') && /Opens when you clear Westfall\./.test(qa.tipOf('PP_PROBE.screens.bounties.boardTab')), `Weekly is locked until Westfall (${qa.tip()})`);
  qa.unhover();
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.bounties == nil') === true, 'no board is posted before it opens');
  qa.check(!dot('bounties'), 'the visit puts the dot out');
  qa.mustClickText('Dungeons'); qa.advance(200);
  // Westfall: the board (posted at once), the daily banner and the contract panel arrive; the board's notice plays.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.dungeons.elwynn = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
    p.dungeons.westfall = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
    p.dungeons.ragefire = { unlocked = true, clears = 0 }
    PP_PROBE.setLevels(10); return 1`);
  toHome(qa);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.bounties ~= nil') === true, 'the first board goes up when the board opens');
  qa.check(dot('bounties') && on(nav('bounties')), 'Bounties has a new dot');
  let news = '';
  for (let t = 0; t < 8000 && !news; t += 200) {
    news = qa.lua1('local s = PP_NS.Toasts.State(); return (s.shown and s.current and s.current.news) and s.current.title or ""') || '';
    qa.advance(200);
  }
  qa.check(news === 'New: the Bounty Board', `the board's one-time notice plays (${news})`);
  qa.check(qa.lua1(`return ${HOME}.dailyBanner ~= nil and ${HOME}.dailyBanner:IsShown()`) === true, 'the daily banner arrives with its tier');
  qa.check(qa.lua1(`return ${HOME}.contract:IsShown()`) === true, 'and the contract panel');
  qa.check(!on(`PuzzlesPeonsFrame.nav.buttons.recruit`) || !dot('recruit'), 'the Quartermaster is still closed');
  // A first release opens the Quartermaster (a Commendation in hand).
  qa.lua1('PuzzlesPeonsDB.profile.commendations = 1; PP_NS.UI.RefreshNav(); return 1');
  qa.check(dot('recruit'), 'the release lights Recruit');
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.check(on(`${RECRUIT}.tabs.buttons[3]`), 'the Quartermaster tab is open');
  qa.mustClickText('Quartermaster'); qa.advance(200);
  qa.check(!dot('recruit'), 'and the visit puts the dot out');
  qa.mustClickText('Dungeons'); qa.advance(400);
  checkHomeLayout(qa, 'home after Westfall (onboarding)');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('home after the onboarding checks');
};
scenario('onboarding81', 'ONBOARDING (#81) through the real UI: the first Home uncovered and calmer, the Ledger after the first run, Feats with the first Feat, the Bounty Board and the daily with Westfall, the Quartermaster with the first release, each locked with its gate until then', (ctx) => onboardingScenario(ctx, 1));
scenario('onboarding81Small', 'the same at UI scale 0.64', (ctx) => onboardingScenario(ctx, 0.64));

// ---- #81: "While you were away". An established save that has not seen this update's page gets it once on its first
// open, before the Ledger: the new dungeons, zones and stages, the daily, the Bounty Board, Feats, the Ledger and the
// Quartermaster, each with a button. It shows once; Settings opens it again; the systems it names give no notice later.
const awayScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8111 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: LEDGER_T0, ledger: true, away: true });
  qa.chooseStarter('kobold');
  qa.esc();
  // A veteran's save as the update finds it: the chain played to Shadowfang, Ragefire and the Stockade inserted and
  // never entered, no board, no ledger, no Commendations, and the page not seen.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    for _, k in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang" }) do
      p.dungeons[k] = { unlocked = true, clears = 6 }
    end
    p.dungeons.ragefire = { unlocked = true, clears = 0 }
    p.dungeons.stockade = { unlocked = true, clears = 0 }
    p.dungeons.blackfathom = { unlocked = true, clears = 0 }
    p.feats = { first_win = true }
    p.nextRunId = 40
    p.tutorial.drag = true; p.tutorial.helperHint = true
    for k in pairs(p.tutorial) do if k:find("^away_") or k:find("_bounties$") or k:find("_quartermaster$") then p.tutorial[k] = nil end end
    PP_PROBE.setLevels(20)
    return 1`);
  qa.open();
  qa.advance(400);
  const A = 'PP_NS.AwayUI.frame.panel';
  const shown = () => qa.lua1('return PP_NS.AwayUI.IsShown()') === true;
  qa.check(shown(), 'the first open after the update shows While you were away');
  qa.check(qa.lua1('return PP_NS.LedgerUI.IsShown()') === false, 'the Ledger waits behind it');
  const lines = qa.lua1(`local o = {} for _, r in ipairs(${A}.rows) do if r:IsShown() then o[#o + 1] = r.line.id end end return table.concat(o, ",")`);
  // #100: wave 10's endgame, tournament and holidays lines lead the page.
  qa.check(/^endgame,tournament,holidays,dungeons,zones,stages,daily,bounties,feats,ledger,quartermaster$/.test(lines), `its lines (${lines})`);
  const dungeonsRow = qa.lua1(`for i, r in ipairs(${A}.rows) do if r:IsShown() and r.line.id == "dungeons" then return i end end return 1`);
  const dungeons = plain(qa.lua1(`return ${A}.rows[${dungeonsRow}].text:GetText()`));
  qa.check(/Ragefire Chasm/.test(dungeons) && /The Stockade/.test(dungeons), `the new dungeons are named (${dungeons})`);
  const tall = qa.lua1(`for _, r in ipairs(${A}.rows) do if r:IsShown() and r.text:GetStringHeight() > 2 * PP_NS.Theme.LINE + 2 then return r.text:GetText() end end return ""`);
  qa.check(tall === '', `every line fits its two lines (${plain(tall)})`);
  qa.check(qa.lua1(`local p = ${A}; local top, bottom = p:GetTop(), p:GetBottom(); local c = PP_NS.UI.frame.content
    return top <= c:GetTop() + 0.5 and bottom >= c:GetBottom() - 0.5`) === true, 'the page fits the window');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('the away page open');
  // Show: the page closes and the list brings Ragefire's card up.
  qa.clickRegion(`${A}.rows[${dungeonsRow}].go`, 'Show (new dungeons)');
  qa.check(!shown() && qa.screen() === 'home' && qa.lua1(`return ${HOME}.highlight`) === 'ragefire', `Show points at Ragefire Chasm (${qa.lua1(`return ${HOME}.highlight`)})`);
  // Once only; the Ledger stamps on the next open of Home; the board gives no notice of its own later. The Ledger opened as the
  // page closed, so Esc takes two presses (#123).
  escOut(qa); qa.open(); qa.advance(400);
  qa.check(!shown(), 'it does not show again');
  qa.check(qa.lua1('local t = PuzzlesPeonsDB.profile.tutorial; return t.hint_bounties == true and t.seen_bounties == true') === true, 'the board it named gives no notice and no dot later');
  if (qa.lua1('return PP_NS.LedgerUI.IsShown()')) qa.clickRegion('PP_NS.LedgerUI.frame.panel', 'the ledger');
  if (qa.lua1('return PP_NS.LedgerUI.IsShown()')) qa.clickRegion('PP_NS.LedgerUI.frame.panel.ok', 'Continue');
  // Settings keeps it.
  qa.mustClickText('Settings'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.settings.away', "What's new");
  qa.advance(200);
  qa.check(shown() && qa.screen() === 'home', "Settings' What's new opens it again over Home");
  qa.clickRegion(`${A}.ok`, 'Continue');
  qa.check(!shown(), 'Continue closes it');
  // A line's button can go elsewhere: Feats.
  qa.mustClickText('Settings'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.settings.away', "What's new");
  const featsRow = qa.lua1(`for i, r in ipairs(${A}.rows) do if r:IsShown() and r.line.id == "feats" then return i end end return nil`);
  if (qa.check(!!featsRow, 'the Feats line is there')) {
    qa.clickRegion(`${A}.rows[${featsRow}].go`, 'Open (Feats)');
    qa.check(qa.screen() === 'bounties' && qa.lua1('return PP_PROBE.screens.bounties.feats') === true, 'Open goes to the Feats tab');
  }
  qa.mustClickText('Dungeons'); qa.advance(300);
  qa.checkIdle('Home after the away page');
};
scenario('away81', "WHILE YOU WERE AWAY (#81): a veteran's first open after the update lists what is new for that save, before the Ledger, with working buttons; once only; Settings opens it again", (ctx) => awayScenario(ctx, 1));
scenario('away81Small', 'the same at UI scale 0.64', (ctx) => awayScenario(ctx, 0.64));

// ---- #81: the Next line's new kinds through the real UI. Each is forced with a state set-up, shown in full or in its short
// form, fits its line, and its click goes where it says: Train and an Idol open Team on the creature, a draw opens Recruit
// on Draw, the daily opens its panel.
const nextKindsScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8121 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: LEDGER_T0 });
  qa.chooseStarter('kobold');
  const goal = () => qa.lua1(`local g = ${HOME}.goal; return g and (g.kind .. "|" .. tostring(g.target)) or ""`);
  const line = () => plain(qa.lua1(`return ${HOME}.next:IsShown() and ${HOME}.next.text:GetText() or ""`));
  const fits = () => qa.lua1(`local t = ${HOME}.next.text; return t:GetStringHeight() <= t:GetHeight() + 1 and t:GetStringWidth() <= t:GetWidth() * 2 + 1`) === true;
  const follow = (what) => { qa.unhover(); qa.clickRegion(`${HOME}.next`, `the Next line (${what})`); qa.advance(300); };
  // Train: Westfall cleared, Ragefire next (level 9), the team at 6 with gold.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    p.dungeons.elwynn = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
    p.dungeons.westfall = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
    p.dungeons.ragefire = { unlocked = true, clears = 0 }
    for _, e in pairs(p.collection) do e.level = 6 end
    p.gold = 900; p.items.idol_of_awakening = nil
    return 1`);
  toHome(qa);
  let [kind, target] = goal().split('|');
  qa.check(kind === 'train' && /^Next: Train /.test(line()) && fits(), `a team under Ragefire's level is told to train (${line()})`);
  follow('train');
  qa.check(qa.screen() === 'team' && String(qa.lua1(`return ${TEAMS}.selected`)) === target, 'its click opens Team on that creature');
  toHome(qa);
  // An Idol: no gold, three Idols, a locked awakening on the team.
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.gold = 0; p.items.idol_of_awakening = 3; return 1');
  toHome(qa);
  [kind, target] = goal().split('|');
  qa.check(kind === 'awaken' && /Idols of Awakening: unlock an awakening on /.test(line()) && fits(), `with no gold the Idols are the fix (${line()})`);
  follow('awaken');
  qa.check(qa.screen() === 'team' && String(qa.lua1(`return ${TEAMS}.selected`)) === target, 'its click opens Team on that creature');
  toHome(qa);
  // The chain done and every Heroic won: Candles for a draw, then today's daily.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.items.idol_of_awakening = nil
    for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1, heroicClears = 1 }; p.medals[k] = { cleared = true } end
    for _, k in ipairs(PP_NS.DungeonOrder) do PP_NS.Stages.markCleared(p.dungeons[k], k) end
    for _, e in pairs(p.collection) do e.level = 20 end
    PP_NS.Economy.grant(PuzzlesPeonsDB, "gift", "qa81", 6, ${LEDGER_T0})
    return 1`);
  toHome(qa);
  kind = goal().split('|')[0];
  qa.check(kind === 'draw' && line() === 'Next: 6 Candles: enough for a recruit draw.' && fits(), `six Candles: a draw (${line()})`);
  follow('draw');
  qa.check(qa.screen() === 'recruit' && qa.lua1(`return ${RECRUIT}.mode`) === 'draw', 'its click opens Recruit on Draw');
  qa.lua1('PuzzlesPeonsDB.profile.economy.balance = 0; return 1');
  toHome(qa);
  kind = goal().split('|')[0];
  qa.check(kind === 'daily' && /^Next: Today's daily: .+\. Its first win pays a Candle\.$/.test(line()) && fits(), `then today's daily (${line()})`);
  qa.check(/^Interface/.test(String(qa.lua1(`return ${HOME}.next.icon:GetTexture()`))) || typeof qa.lua1(`return ${HOME}.next.icon:GetTexture()`) === 'number',
    `the daily's icon is a texture (${qa.lua1(`return ${HOME}.next.icon:GetTexture()`)})`);
  follow('daily');
  qa.check(qa.lua1(`return ${HOME}.dailyPanel ~= nil and ${HOME}.dailyPanel:IsShown()`) === true, 'its click opens the daily panel');
  qa.clickRegion(`${HOME}.dailyPanel.close`, 'Back');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('home after the Next line kinds');
};
scenario('nextline81', "THE NEXT LINE'S NEW KINDS (#81): Train, an Idol, a draw and today's daily each shown, fitted and followed", (ctx) => nextKindsScenario(ctx, 1));
scenario('nextline81Small', 'the same at UI scale 0.64', (ctx) => nextKindsScenario(ctx, 0.64));

// ---- Wave 8 integration (#81 with #83): Team's bulk Train through its real buttons (one commit each, the quote in the
// tooltip, the row clear of the line and the action row), the Next line at the cap (a limit break to spend on once the
// chain is done; its click opens Team on it), and a save migrated from v12 by a real /reload: While you were away opens
// on "Level caps rose", and the save holds one Rested run, once.
const wave8Scenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8801 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: LEDGER_T0, away: true });
  qa.chooseStarter('murloc');
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    p.collection[1].level, p.collection[1].xp = 30, 0
    p.collection[2].level, p.collection[2].xp = 12, 0
    p.gold = 30000
    return 1`);
  toHome(qa);
  qa.mustClickText('Team');
  qa.advance(300);
  const D = `${TEAMS}.detail`;
  const cardOf = (uid) => qa.lua1(`for i, c in ipairs(${TEAMS}.grid.cells) do if c:IsVisible() and c.info and c.info.uid == ${uid} then return i end end return nil`);
  const pick = (uid, what) => { qa.clickRegion(`${TEAMS}.grid.cells[${cardOf(uid)}]`, what); qa.unhover(); };
  const level = (uid) => qa.lua1(`return PuzzlesPeonsDB.profile.collection[${uid}].level`);
  const gold = () => qa.lua1('return PuzzlesPeonsDB.profile.gold');
  const fmt = (n) => qa.lua1(`return PP_NS.Util.fmtThousands(${n})`);
  const rowFits = () => qa.lua1(`local d = ${D}
    local five, max, line = d.trainFive, d.trainMax, d.trainLine
    if not (five:IsShown() and max:IsShown()) then return "hidden" end
    if five:GetRight() > max:GetLeft() then return "five over max" end
    if line:GetLeft() + line:GetStringWidth() > five:GetLeft() + 0.5 then return "the line runs under the buttons" end
    if max:GetRight() > d:GetRight() - 4 then return "past the panel" end
    if d.evolveLine:GetBottom() < d.train:GetTop() then return "the evolve line reaches the action row" end
    return "ok"`);
  pick(2, 'a level 12 Forager');
  qa.check(rowFits() === 'ok', `"Train x5" and "Train to max" sit on the Train line's row (${rowFits()})`);
  qa.check(qa.lua1(`return ${D}.trainFive.label:GetText() .. "|" .. ${D}.trainMax.label:GetText()`) === 'Train x5|Train to max', 'their labels');
  // Train x5: the tooltip quotes the core, the click commits it.
  const [lv, cost] = qa.lua1('local q = PP_NS.Game.trainQuote(PuzzlesPeonsDB, 2, 5); return q.levels .. ":" .. q.cost').split(':').map(Number);
  qa.hoverRegion(`${D}.trainFive`);
  qa.check(lv === 5 && qa.containing(`Gain 5 levels right away: Lv 12 -> 17 for ${fmt(cost)} gold.`).length > 0, `the Train x5 tooltip quotes ${fmt(cost)} gold`);
  qa.unhover();
  let g0 = gold();
  qa.clickRegion(`${D}.trainFive`, 'Train x5');
  qa.check(level(2) === 17 && gold() === g0 - cost, `Train x5: level 17 for ${cost} gold in one commit`);
  qa.check(qa.containing('reached level 17 (5 levels).').length > 0, 'the message line says so');
  // Train to max with gold for part of the way: the tooltip says how far, the click goes that far.
  qa.lua1('PuzzlesPeonsDB.profile.gold = 20000; PP_NS.UI.Refresh(); return 1');
  pick(2, 'the Forager again');
  const q = qa.lua1('local q = PP_NS.Game.trainQuote(PuzzlesPeonsDB, 2); return q.levels .. ":" .. q.cost .. ":" .. q.to .. ":" .. q.max').split(':').map(Number);
  qa.hoverRegion(`${D}.trainMax`);
  qa.check(q[0] < q[3] && qa.containing(`Your gold covers ${q[0]} of ${q[3]} levels to the cap of 30: Lv 17 -> ${q[2]} for ${fmt(q[1])} gold.`).length > 0,
    `the Train to max tooltip: ${q[0]} of ${q[3]} levels`);
  qa.unhover();
  g0 = gold();
  qa.clickRegion(`${D}.trainMax`, 'Train to max');
  qa.check(level(2) === q[2] && gold() === g0 - q[1], `Train to max: level ${q[2]} for ${q[1]} gold`);
  // #110: gold for fewer than 5 levels hides both; no gold at all says where gold comes from.
  qa.lua1(`PuzzlesPeonsDB.profile.gold = PP_NS.Game.trainCost(PuzzlesPeonsDB, 2) * 2; PP_NS.UI.Refresh(); return 1`);
  pick(2, 'the Forager with gold for two levels');
  qa.check(qa.lua1(`return (${D}.trainFive:IsShown() or ${D}.trainMax:IsShown()) and 1 or 0`) === 0 && qa.lua1(`return ${D}.train:IsOn() and 1 or 0`) === 1,
    'gold for under 5 levels: no bulk buttons, Train still on');
  qa.lua1('PuzzlesPeonsDB.profile.gold = 0; PP_NS.UI.Refresh(); return 1');
  pick(2, 'the Forager with no gold');
  qa.check(qa.lua1(`return (${D}.trainFive:IsShown() or ${D}.trainMax:IsShown()) and 1 or 0`) === 0, 'both are hidden with no gold');
  qa.check(plain(qa.lua1(`return ${D}.trainLine:GetText()`)) === 'Win a run to earn gold for training.', 'the Train line says where gold comes from');
  qa.clickRegion(`${D}.train`, 'Train with no gold');
  qa.check(level(2) === q[2], 'and nothing is bought');
  // At the cap: no bulk buttons.
  pick(1, 'the leader at the cap');
  qa.check(qa.lua1(`return (${D}.trainFive:IsShown() or ${D}.trainMax:IsShown()) and 1 or 0`) === 0, 'no bulk buttons at the cap');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('Team with the bulk Train row');

  // ---- The Next line at the cap: the chain done, the leader alone at 30 with Rime Pearls and gold for its limit break.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    for _, k in ipairs(PP_NS.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1, heroicClears = 1 }; p.medals[k] = { cleared = true } end
    for _, k in ipairs(PP_NS.DungeonOrder) do PP_NS.Stages.markCleared(p.dungeons[k], k) end
    p.teams[p.activeTeam] = { 1 }
    p.items.frost_essence = 6; p.gold = 40000; p.items.idol_of_awakening = nil
    return 1`);
  toHome(qa);
  const goal = qa.lua1(`local g = ${HOME}.goal; return g and (g.kind .. "|" .. tostring(g.target)) or ""`);
  const line = plain(qa.lua1(`return ${HOME}.next:IsShown() and ${HOME}.next.text:GetText() or ""`));
  const fits = qa.lua1(`local t = ${HOME}.next.text; return t:GetStringHeight() <= t:GetHeight() + 1 and t:GetStringWidth() <= t:GetWidth() * 2 + 1`) === true;
  qa.check(goal === 'limitBreak|1' && line === 'Next: Limit break Murloc Tidehunter: 15,500 gold and Rime Pearl x5 raise its cap to 35.' && fits,
    `a capped team's Next line is its limit break, never Train (${goal}: ${line})`);
  qa.hoverRegion(`${HOME}.next`);
  qa.check(qa.containing('The limit break is in Upgrades.').length > 0, 'its tooltip says where');
  qa.unhover();
  qa.clickRegion(`${HOME}.next`, 'the Next line (limit break)');
  qa.advance(300);
  qa.check(qa.screen() === 'team' && qa.lua1(`return ${TEAMS}.selected`) === 1, 'its click opens Team on the leader');

  // ---- A save from before #83: version 12, no welcome markers, the page not seen. A /reload migrates it.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    PuzzlesPeonsDB.version = 12
    p.restWelcome = nil; p.tutorial.news_caps = nil
    p.adventurerRank.rest = 0; p.adventurerRank.awaySince = nil
    for k in pairs(p.tutorial) do if k:find("^away_") then p.tutorial[k] = nil end end
    return 1`);
  qa.esc();
  qa.reload(cov);
  qa.open();
  qa.mustClickText('Dungeons'); // the page waits for Home's first show; the reload reopened on Team
  qa.advance(400);
  const A = 'PP_NS.AwayUI.frame.panel';
  qa.check(qa.lua1('return PP_NS.AwayUI.IsShown()') === true, 'the migrated save opens on While you were away');
  const first = plain(qa.lua1(`return ${A}.rows[1].text:GetText()`));
  qa.check(first === 'Level caps rose: 2-star to 30, 3-star to 40, and a new 4-star tier reaches 50.', `its first line is the caps (${first})`);
  qa.check(qa.lua1(`local r = ${A}.rows[1]; return r.text:GetStringHeight() <= 2 * PP_NS.Theme.LINE + 2`) === true, 'in two lines');
  qa.check(qa.lua1('return PP_NS.Rank.summary(PuzzlesPeonsDB.profile).restedRuns') === 3, 'and all three Rested runs are waiting (#100)');
  qa.clickRegion(`${A}.rows[1].go`, 'Open (caps)');
  qa.check(qa.screen() === 'team', 'Open goes to Team');
  qa.esc();
  qa.reload(cov);
  qa.open();
  qa.mustClickText('Dungeons');
  qa.advance(400);
  qa.check(qa.lua1('return PP_NS.AwayUI.IsShown()') === false, 'once only');
  qa.check(qa.lua1('return PP_NS.Rank.summary(PuzzlesPeonsDB.profile).restedRuns') === 3, 'and the Rested welcome is not paid twice');
};
scenario('wave8', "WAVE 8 (#81 with #83): bulk Train on Team through its buttons, the Next line's limit break at the cap, and a migrated save's caps line and Rested welcome", (ctx) => wave8Scenario(ctx, 1));
scenario('wave8Small', 'the same at UI scale 0.64', (ctx) => wave8Scenario(ctx, 0.64));

// ---- #100 (review 2, finding 6): what wave 10 added, told to a returning player. A wave 9 save at Uldaman (the chain
// cleared through it, Zul'Farrak open, the wave 8 page seen when it was new) opens on While you were away inside Winter
// Veil: the endgame, the tournament and the holidays lead it, with no caps line; Home under it sits on Zul'Farrak, the
// frontier; the tournament and holiday buttons open their panels. Then the same page for a save that skipped wave 8 with
// every kind of line at once: the caps line leads it, twelve rows fit the window in two lines each, and the next
// update's page no longer leads with the caps.
const AWAY100_T = Date.UTC(2026, 11, 22) / 1000 + 18 * 3600; // 2026-12-22 18:00 UTC: Winter Veil
const away100Scenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 10001 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: AWAY100_T, away: true });
  qa.chooseStarter('kobold');
  qa.esc();
  qa.lua1(`local ns = PP_NS; local p = PuzzlesPeonsDB.profile
    for _, k in ipairs(ns.DungeonOrder) do
      if k == "zul_farrak" then p.dungeons[k] = { unlocked = true, clears = 0 }; break end
      p.dungeons[k] = { unlocked = true, clears = 3 }
      ns.Stages.markCleared(p.dungeons[k], k)
    end
    p.feats = { first_win = true }
    p.nextRunId = 400
    p.ledger = { stamps = 28 }
    p.commendations = 40
    p.tutorial.drag = true; p.tutorial.helperHint = true
    for k in pairs(p.tutorial) do if k:find("^away_") or k:find("^caps_") then p.tutorial[k] = nil end end
    p.tutorial.news_caps = nil
    p.tutorial.away_wave8 = true
    p.tutorial.seen_bounties = true; p.tutorial.seen_quartermaster = true
    PP_PROBE.setLevels(38)
    return 1`);
  qa.open();
  qa.advance(400);
  const A = 'PP_NS.AwayUI.frame.panel';
  const shown = () => qa.lua1('return PP_NS.AwayUI.IsShown()') === true;
  const ids = () => qa.lua1(`local o = {} for _, r in ipairs(${A}.rows) do if r:IsShown() then o[#o + 1] = r.line.id end end return table.concat(o, ",")`);
  const rowOf = (id) => qa.lua1(`for i, r in ipairs(${A}.rows) do if r:IsShown() and r.line.id == "${id}" then return i end end return 0`);
  const fits = (label) => {
    const tall = qa.lua1(`for _, r in ipairs(${A}.rows) do if r:IsShown() and (r.text:GetStringHeight() > 2 * PP_NS.Theme.LINE + 2 or r.text:GetStringHeight() > r:GetHeight()) then return r.text:GetText() end end return ""`);
    qa.check(tall === '', `${label}: every line fits its two lines (${plain(tall)})`);
    qa.check(qa.lua1(`local p = ${A}; local c = PP_NS.UI.frame.content
      return p:GetTop() <= c:GetTop() + 0.5 and p:GetBottom() >= c:GetBottom() - 0.5`) === true, `${label}: the page fits the window`);
    const overlap = qa.lua1(`local last
      for _, r in ipairs(${A}.rows) do if r:IsShown() then if last and r:GetTop() > last:GetBottom() + 0.5 then return 1 end last = r end end
      return last and (last:GetBottom() >= ${A}.ok:GetTop() - 0.5) and 0 or 1`);
    qa.check(overlap === 0, `${label}: the rows do not overlap each other or Continue`);
  };
  qa.check(shown(), 'the wave 9 save opens on While you were away (a new page id)');
  const l1 = ids();
  qa.check(/^endgame,tournament,holidays(,|$)/.test(l1) && !/caps/.test(l1), `wave 10's lines lead it, with no caps line (${l1})`);
  const text = (id) => plain(qa.lua1(`return ${A}.rows[${rowOf(id)}].text:GetText()`));
  qa.check(text('endgame') === "Endgame: Zul'Farrak is open. Maraudon and 2 more follow.", `the endgame line (${text('endgame')})`);
  qa.check(text('tournament') === 'Ranking Tournament: a scored dungeon each week, prizes by grade.', `the tournament line (${text('tournament')})`);
  qa.check(text('holidays') === '9 holidays a year, each with stages. On now: Feast of Winter Veil.', `the holidays line names the live one (${text('holidays')})`);
  fits('the wave 9 page');
  // Every holiday's title in the longer form of the line (a date with none live) fits the same row in two lines.
  const worst = qa.lua1(`local r = ${A}.rows[${rowOf('holidays')}]; local keep = r.text:GetText(); local bad = ""
    for _, k in ipairs(PP_NS.EventOrder) do
      local s = "9 holidays a year, each with stages. Next: " .. PP_NS.EventDefs[k].title .. ", in 28 days."
      r.text:SetText(s); if r.text:GetStringHeight() > 2 * PP_NS.Theme.LINE + 2 then bad = s end
    end
    r.text:SetText(keep); return bad`);
  qa.check(worst === '', `every holiday's line fits two lines (${worst})`);
  qa.check(qa.lua1(`return ${HOME}.frontier`) === 'zul_farrak', `Home under it opens on the frontier, Zul'Farrak (${qa.lua1(`return ${HOME}.frontier`)})`);
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('the wave 10 away page');
  qa.clickRegion(`${A}.rows[${rowOf('endgame')}].go`, 'Show (endgame)');
  qa.check(!shown() && qa.screen() === 'home' && qa.lua1(`return ${HOME}.highlight`) === 'zul_farrak', `Show points at Zul'Farrak (${qa.lua1(`return ${HOME}.highlight`)})`);
  qa.mustClickText('Settings'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.settings.away', "What's new");
  qa.advance(200);
  qa.clickRegion(`${A}.rows[${rowOf('tournament')}].go`, 'Open (tournament)');
  qa.check(!shown() && qa.screen() === 'home' && qa.lua1(`return ${HOME}.tournamentOpen`) === true, 'Open closes the page and opens the tournament');
  qa.mustClickText('Settings'); qa.advance(200);
  qa.clickRegion('PP_PROBE.screens.settings.away', "What's new");
  qa.advance(200);
  qa.check(shown() && ids() === l1, "Settings' What's new shows the same page");
  qa.clickRegion(`${A}.rows[${rowOf('holidays')}].go`, 'Open (holidays)');
  qa.check(!shown() && qa.lua1(`return ${HOME}.eventOpen`) === true, 'Open on the holidays line opens Winter Veil');
  escOut(qa); qa.open(); qa.advance(400);
  qa.check(!shown(), 'once only');

  // A save that skipped wave 8 (migrated to v13, never saw its page), with every line kind at once.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    for k in pairs(p.tutorial) do
      if k:find("^away_") or k:find("^caps_") or k:find("^seen_") or k:find("^open_") or k:find("^hint_") then p.tutorial[k] = nil end
    end
    p.tutorial.news_caps = true
    p.ledger = nil; p.commendations = 0; p.bounties = nil
    p.dungeons.ragefire.clears = 0; p.dungeons.ragefire.stages = nil
    -- Shown at once: the nav's dots would open (and post) the board again before a click on Settings got there.
    return PP_NS.AwayUI.Show() and 1 or 0`);
  qa.advance(200);
  const l2 = ids();
  qa.check(l2 === 'caps,endgame,tournament,holidays,dungeons,zones,stages,daily,bounties,feats,ledger,quartermaster', `twelve lines, the caps first (${l2})`);
  fits('twelve lines');
  qa.check(qa.lua1(`local t = PuzzlesPeonsDB.profile.tutorial; return t["caps_" .. PP_NS.Onboarding.AWAY] == true and t["away_" .. PP_NS.Onboarding.CAPS_AWAY] == true`) === true,
    'the page that told the caps marks them told');
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('the twelve-line away page');
  qa.clickRegion(`${A}.ok`, 'Continue');
  qa.check(qa.lua1(`local O = PP_NS.Onboarding; local saved = O.AWAY; O.AWAY = "later"; local l = PP_NS.AwayUI.Lines(); O.AWAY = saved
    return l[1] and l[1].id or ""`) !== 'caps', "the next update's page does not lead with the caps");
  qa.check(qa.lua1(`return PP_NS.AwayUI.Lines()[1].id`) === 'caps', "and What's new still does");
};
scenario('away100', "WHILE YOU WERE AWAY, WAVE 10 (#100): a wave 9 save at Uldaman hears about the endgame, the tournament and the holidays, Home sits on the frontier, the buttons open their panels; a save that skipped wave 8 gets the caps line once, and twelve lines fit", (ctx) => away100Scenario(ctx, 1));
scenario('away100Small', 'the same at UI scale 0.64', (ctx) => away100Scenario(ctx, 0.64));

// ---- Wave 8, the gentle early curve: the Next line's "behind" goal through the real UI. A team more than a level under
// Ragefire Chasm with no gold for a Train level is told to replay the cleared stage a level under it with the best XP a
// minute (Elwynn Forest's main stage); the line fits, shows Elwynn's icon and a tooltip that says a click starts it; the
// click asks for the helper when that is due and starts Elwynn's main stage; the win's XP lifts the team to within a level
// and the line goes back to the stage. With gold for a level the line says Train instead.
const behindScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8811 + (scale === 1 ? 0 : 1), uiScale: scale, helperAsk: true, anim: 'minimal', serverTime: LEDGER_T0 });
  qa.chooseStarter('kobold');
  const goal = () => qa.lua1(`local g = ${HOME}.goal; return g and (g.kind .. "|" .. tostring(g.target) .. "|" .. tostring(g.stage)) or ""`);
  const line = () => plain(qa.lua1(`return ${HOME}.next:IsShown() and ${HOME}.next.text:GetText() or ""`));
  const fits = () => qa.lua1(`local t = ${HOME}.next.text; return t:GetStringHeight() <= t:GetHeight() + 1 and t:GetStringWidth() <= t:GetWidth() * 2 + 1`) === true;
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    p.dungeons.elwynn = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
    p.dungeons.westfall = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
    p.dungeons.ragefire = { unlocked = true, clears = 0 }; PP_NS.Stages.markCleared(p.dungeons.ragefire, "ragefire")
    for _, e in pairs(p.collection) do e.level, e.xp = 7, 300 end
    p.gold = 0; p.items.idol_of_awakening = nil
    return 1`);
  toHome(qa);
  qa.check(goal() === 'replay|elwynn|elwynn' && line() === 'Next: Replay Elwynn Forest for XP: about 1 more win until Ragefire Chasm (level 9).' && fits(),
    `a team two levels under Ragefire Chasm with no gold is told to replay Elwynn Forest, one win from the stage (#99) (${goal()}: ${line()})`);
  qa.check(qa.lua1(`return ${HOME}.next.icon:GetTexture() == PP_NS.UI.Data.dungeonIcon(PP_NS.UI.Data.dungeon("elwynn"))`) === true, "the line shows Elwynn's icon");
  qa.hoverRegion(`${HOME}.next`);
  qa.check(qa.containing('Click to start that stage.').length > 0, 'its tooltip says a click starts the stage');
  qa.unhover();
  qa.check(qa.lua1('return PP_NS.HomeUI.goalShort(PP_NS.Game.nextGoal(PuzzlesPeonsDB))') === 'Replay Elwynn Forest: about 1 more win.', 'its short form, with the count (#99)');
  // The click: the helper question first (this player has borrowed before, and the last helper is not on offer), then
  // Elwynn's main stage. Wave 8: the question picks the wandering adventurer whose leader skill suits the team best, so
  // "Start run" takes a helper.
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.helperBorrowed = true; PP_NS.UI.Data.forgetLastHelper(); PP_NS.UI.Data.clearHelperPick(); return 1');
  qa.clickRegion(`${HOME}.next`, 'the Next line (replay)');
  qa.advance(300);
  const asked = qa.lua1(`local h = ${HOME}.helpers; return h ~= nil and h:IsShown() and h.runStart ~= nil`) === true;
  const best = qa.lua1(`local D, H = PP_NS.UI.Data, PP_NS.Helpers; local best, fit
    for _, r in ipairs(D.helperList()) do if r.source == "adventurer" then
      local f = H.adventurerFit(PuzzlesPeonsDB.profile, { key = r.key, level = r.level, skill = r.skill, awoken = r.awoken })
      if not fit or f > fit + 1e-9 then best, fit = r, f end end end
    return best and best.key or ""`);
  const pickedKey = qa.lua1('local h = PP_NS.UI.Data.pickedHelper(); return h and h.key or ""');
  const note = plain(qa.lua1(`return ${HOME}.helpers and ${HOME}.helpers.status:GetText() or ""`));
  qa.check(asked && best !== '' && pickedKey === best && /^Your last helper is not on offer\. Start run takes .+, Lv \d+\.$/.test(note),
    `the helper question picks the best-fitting adventurer (${pickedKey}, best ${best}): "${note}"`);
  qa.check(qa.lua1(`local t = ${HOME}.helpers.status; return t:GetStringWidth() <= t:GetWidth() * 2 + 1`) === true, 'the note fits');
  // The longest creature name (23 letters) at level 30 still fits the note's two lines.
  const keepNote = qa.lua1(`return ${HOME}.helpers.status:GetText()`);
  qa.lua1(`${HOME}:HelperNote("Your last helper is not on offer. Start run takes Nightbane Shadow Weaver, Lv 30.", "good"); return 1`);
  qa.check(qa.lua1(`local t = ${HOME}.helpers.status; return t:GetStringWidth() <= t:GetWidth() * 2 + 1 and t:GetStringHeight() <= t:GetHeight() + 1`) === true,
    'the note fits with the longest creature name');
  qa.lua1(`${HOME}:HelperNote(${JSON.stringify(keepNote)}, "good"); return 1`);
  if (asked) qa.clickRegion(`${HOME}.helpers.done`, 'Start run');
  qa.advance(1500);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.run; for _, m in ipairs(r and r.team or {}) do if m.borrowed then return m.key end end return ""`) === best,
    'the run has that adventurer in slot 6');
  qa.check(qa.screen() === 'battle' && qa.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.dungeon == "elwynn" and r.stage == nil') === true,
    `the click starts Elwynn's main stage (${qa.lua1('local r = PuzzlesPeonsDB.run; return r and (r.dungeon .. ":" .. tostring(r.stage)) or "no run"')})`);
  qa.playRun({ stats: ctx.stats });
  const won = qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.result or ""');
  qa.leaveResults('Continue');
  // An Idol the win may have dropped, or its gold for a Train level, comes first on the line; this check is about the level.
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.items.idol_of_awakening = nil; p.gold = 0; return 1');
  toHome(qa);
  const avg = qa.lua1(`local p = PuzzlesPeonsDB.profile; local s, n = 0, 0
    for sl = 1, 5 do local uid = p.teams[p.activeTeam][sl]; local e = uid and p.collection[uid]; if e then s = s + e.level; n = n + 1 end end
    return math.floor(s / n + 0.5)`);
  if (won === 'victory') {
    qa.check(avg >= 8 && goal().split('|')[0] === 'dungeon' && /^Next: Clear Ragefire Chasm/.test(line()),
      `the win's XP lifts the team to level ${avg}, within a level: the line is the stage again (${line()})`);
  } else {
    qa.check(goal().split('|')[0] === 'replay', `after a defeat the team is still behind and the line still says replay (${line()})`);
  }
  // The longest replay goal: the longest stage name on both sides (23 letters each), the most wins the count says
  // (Goals.WINS_MAX, three digits; #99) and a two-digit level. It fits the line's two lines, or the line shows its short form.
  qa.lua1(`local G = PP_NS.Game; PP_BEHIND_NG = G.nextGoal
    G.nextGoal = function() return { kind = "replay", target = "ragefire", stage = "searing_den", level = 28, want = 30, source = "prepare",
      text = "Replay The Searing Blade's Den for XP: about 300 more wins until The Searing Blade's Den (level 30)." } end
    return 1`);
  toHome(qa);
  qa.check(fits() && /^Next: Replay The Searing Blade's Den for XP/.test(line()), `the longest replay goal fits (${line()})`);
  qa.lua1('PP_NS.Game.nextGoal = PP_BEHIND_NG; return 1');
  // With gold for a Train level, Train comes first.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; for _, e in pairs(p.collection) do e.level, e.xp = 7, 0 end; p.gold = 5000; return 1`);
  toHome(qa);
  qa.check(goal().split('|')[0] === 'train' && /^Next: Train /.test(line()), `with gold for a level the line says Train (${line()})`);
  qa.hoverSweep();
  qa.unhover();
  qa.checkIdle('home after the behind goal');
};
scenario('behind8', "THE NEXT LINE'S BEHIND GOAL (wave 8): a team more than a level under the frontier stage with no gold is told to replay the cleared stage with the best XP a minute; the line fits, its click starts that stage (asking for the helper when due), the win brings the line back to the stage, and gold for a level says Train", (ctx) => behindScenario(ctx, 1));
scenario('behind8Small', 'the same at UI scale 0.64', (ctx) => behindScenario(ctx, 0.64));

const downsUldamanScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8601, uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('murloc');
  const H = 'PP_PROBE.screens.home';
  const S = 'PP_NS.Screens.battle._state()';
  const pres = () => qa.coverage().pres.reinforcements || 0;
  qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile
    for _, k in ipairs(ns.DungeonOrder) do
      if k == "razorfen_downs" then break end
      p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }
      PP_PROBE.clearStages(k)
    end
    p.tutorial.drag, p.tutorial.helperHint = true, true
    return 1`);
  const balance = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.version') === 13, 'uses the existing save version');
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === balance, 'repair grants no Candles');
  const cell = qa.homeCell('razorfen_downs');
  qa.check(cell > 0, 'a veteran past the Scarlet Cathedral can enter the Downs');
  qa.clickRegion(`${H}.list.cells[${cell}].stagesChip`, 'Razorfen Downs stages');
  qa.check(qa.lua1(`return ${H}.stagePanel.rows[1].stage.key`) === 'the_gong', 'the first stage is The Gong');
  qa.check(qa.lua1(`return ${H}.stagePanel.rows[2].start.label:GetText()`) === 'Locked', 'the next stage waits for a clear');
  qa.clickRegion(`${H}.stagePanel.rows[1].start`, 'The Gong Start');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'the_gong', 'the row starts The Gong');
  qa.lua1(`local ns, r = PP_NS, PuzzlesPeonsDB.run
    r.floor = 3
    ns.Run.spawnFloor(r, ns.RNG.new(86), {}, true)
    r.board = ns.Board.fromRows({"LLFLLI", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL"})
    r.status.noSkyfall = { turns = 1 }
    ns.Screens.battle._sync(false); return 1`);
  qa.check(qa.lua1(`return ${S}.slots[1].modelKey == "withered_quilguard" and not ${S}.slots[2]:IsShown()`) === true,
    'the sentry starts alone');
  const before = pres();
  exactDrag(qa, [9, 3], 'ring the gong');
  qa.check(pres() > before, 'the gong arrival played');
  qa.check(qa.lua1(`return ${S}.slots[2]:IsVisible() and ${S}.slots[2].modelKey`) === 'tuten_kash', "Tuten'kash joins onscreen");
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.earned.gold') === 200, 'the gong banks 200 gold');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1(`return ${S}.slots[2].modelKey`) === 'tuten_kash', "Tuten'kash is still present after reload");
  abandonRun(qa);
  qa.leaveResults('Continue');

  qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile
    p.dungeons.razorfen_downs.clears = 1
    PP_PROBE.clearStages("razorfen_downs")
    p.dungeons.uldaman = { unlocked = true, clears = 0 }
    PP_PROBE.clearStages("uldaman")
    local r = assert(ns.Game.startRun(ns.db, "uldaman", 86))
    r.floor = r.floors; ns.Run.spawnFloor(r, ns.RNG.new(86), {}, true)
    r.enemies[1].cd = 99
    ns.UI.Show("battle"); return 1`);
  qa.settle();
  const awaken = (hp, label) => {
    qa.lua1(`local ns, r = PP_NS, PuzzlesPeonsDB.run
      r.enemies[1].hp = r.enemies[1].maxHp * ${hp}
      r.board = ns.Board.fromRows({"FINLDH", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL"})
      ns.Screens.battle._sync(false); return 1`);
    const count = pres();
    exactDrag(qa, [1, 2], label);
    qa.check(pres() > count, `${label} played`);
  };
  awaken(0.69, 'Stone Guardian wakes');
  qa.check(qa.lua1(`return ${S}.slots[2]:IsVisible() and ${S}.slots[2].modelKey`) === 'stone_guardian', 'the first guardian fills slot 2');
  awaken(0.34, 'Stone Steward wakes');
  qa.check(qa.lua1(`return ${S}.slots[3]:IsVisible() and ${S}.slots[3].modelKey`) === 'stone_steward', 'the second guardian fills slot 3');
  qa.checkIdle('Uldaman with both guardians');
};
scenario('downs86', 'the v13 chain repair, gong bonus and both guardians through battle presentation', (ctx) => downsUldamanScenario(ctx, 1));
scenario('downs86Small', 'the same at UI scale 0.64', (ctx) => downsUldamanScenario(ctx, 0.64));

// #91: Zul'Farrak and Maraudon through the real UI. A veteran past Uldaman finds Zul'Farrak open with nothing granted; the
// stairs show Bly's crew and a wave coming down into a fallen troll's place (kept over a /reload); a kill brings the Mallet's
// Gahz'rilla; Maraudon's water seeps Poison into the board; killing Celebras redeems him, clears the Poison and heals.
const zfMaraudonScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 9101, uiScale: scale, anim: 'minimal' });
  qa.chooseStarter('murloc');
  const H = 'PP_PROBE.screens.home';
  const S = 'PP_NS.Screens.battle._state()';
  const pres = (k) => qa.coverage().pres[k] || 0;
  qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile
    for _, k in ipairs(ns.DungeonOrder) do
      if k == "zul_farrak" then break end
      p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }
      PP_PROBE.clearStages(k)
    end
    p.tutorial.drag, p.tutorial.helperHint = true, true
    return 1`);
  const balance = qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.version') === 13, 'no save version bump');
  qa.check(qa.lua1('return PP_NS.Economy.balance(PuzzlesPeonsDB)') === balance, 'the repair grants no Candles');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.dungeons.maraudon == nil') === true, "Maraudon waits for Zul'Farrak");
  const cell = qa.homeCell('zul_farrak');
  qa.check(cell > 0, "a veteran past Uldaman can enter Zul'Farrak");
  qa.clickRegion(`${H}.list.cells[${cell}].stagesChip`, "Zul'Farrak stages");
  qa.check(qa.lua1(`return ${H}.stagePanel.rows[1].stage.key`) === 'basilisk_pit', 'the first stage is The Basilisk Pit');
  qa.check(qa.lua1(`return ${H}.stagePanel.rows[2].start.label:GetText()`) === 'Locked', 'the next stage waits for a clear');
  qa.clickRegion(`${H}.stagePanel.rows[1].start`, 'The Basilisk Pit Start');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'basilisk_pit', 'the row starts The Basilisk Pit');
  abandonRun(qa);
  qa.leaveResults('Continue');

  const onFloor = (dungeon, floor, extra = '') => {
    qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile
      p.dungeons.${dungeon} = p.dungeons.${dungeon} or { unlocked = true, clears = 0 }
      p.dungeons.${dungeon}.unlocked = true
      PP_PROBE.clearStages("${dungeon}")
      local r = assert(ns.Game.startRun(ns.db, "${dungeon}", 91))
      r.floor = ${floor}; ns.Run.spawnFloor(r, ns.RNG.new(91), {}, r.firstClear)
      r.hp, r.maxHp = 90000, 90000 -- short enough for the Results recap line
      for _, e in ipairs(r.enemies) do e.cd = 99 end
      ${extra}
      ns.UI.Show("battle"); return 1`);
    qa.settle();
  };
  const noMatch = (where) => {
    qa.lua1(`local ns, r = PP_NS, PuzzlesPeonsDB.run
      r.board = ns.Board.fromRows({"FINLDH", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL"}); r.status.noSkyfall = { turns = 1 }
      for _, e in ipairs(r.enemies) do if not e.dead then e.cd = 99 end end
      ns.Screens.battle._sync(false); return 1`);
    exactDrag(qa, [1, 2], where);
  };

  // The stairs.
  onFloor('zul_farrak', 5);
  qa.check(qa.lua1(`return ${S}.slots[1].modelKey == "sandfury_axe_thrower" and ${S}.slots[2].modelKey == "sandfury_blood_drinker" and not ${S}.slots[3]:IsShown()`) === true,
    'the stairs open on the first wave');
  qa.check(qa.lua1(`return PP_NS.BattleUI.allyKey(${S}.vm)`) === 'bly_crew', "Bly's crew fights on the stairs");
  const strikes = pres('allyStrike');
  noMatch('a move on the stairs');
  qa.check(pres('allyStrike') > strikes, "Bly's crew strikes after the move");
  qa.lua1(`local ns, r = PP_NS, PuzzlesPeonsDB.run
    r.enemies[1].hp, r.enemies[1].dead, r.enemies[1].intent = 0, true, nil
    for _, e in ipairs(r.enemies) do e.joined = r.turn - 2 end
    ns.Screens.battle._sync(false); return 1`);
  const waves = pres('reinforcements');
  noMatch('the next wave');
  qa.check(pres('reinforcements') > waves, 'the wave arrival played');
  qa.check(qa.lua1(`return ${S}.slots[1]:IsVisible() and ${S}.slots[1].modelKey`) === 'sandfury_witch_doctor', "a newcomer takes the fallen troll's place");
  qa.check(qa.lua1(`return ${S}.slots[3]:IsVisible() and ${S}.slots[3].modelKey`) === 'sandfury_shadowhunter', 'the other fills the free place');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1(`return ${S}.slots[3].modelKey`) === 'sandfury_shadowhunter', 'the wave is still there after a reload');
  abandonRun(qa);
  qa.leaveResults('Continue');

  // The Mallet.
  onFloor('zul_farrak', 4, `r.enemies[1].hp, r.enemies[1].def = 1, 0
    r.board = ns.Board.fromRows({"IIFIIL", "DHINFL", "LFHDIN", "INDHLF", "NDIFHL"}); r.status.noSkyfall = { turns = 1 }`);
  qa.check(qa.lua1(`return ${S}.slots[1].modelKey == "hydromancer_velratha" and not ${S}.slots[2]:IsShown()`) === true, 'Velratha guards the pool alone');
  exactDrag(qa, [9, 3], 'Velratha falls');
  qa.check(qa.lua1(`return ${S}.slots[2]:IsVisible() and ${S}.slots[2].modelKey`) === 'gahz_rilla', "the Mallet brings Gahz'rilla");
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.floor') === 4, 'the floor goes on');
  abandonRun(qa);
  qa.leaveResults('Continue');

  // Maraudon: the water, then Celebras.
  qa.lua1('PuzzlesPeonsDB.profile.dungeons.zul_farrak.clears = 1; return 1');
  onFloor('maraudon', 1);
  const seeps = pres('watersSeep');
  noMatch('a move in Maraudon');
  qa.check(pres('watersSeep') > seeps, 'the water seeps into the board');
  qa.check(qa.lua1('return PP_NS.Board.counts(PuzzlesPeonsDB.run.board).poison or 0') >= 1, 'a Poison orb is on the board');
  qa.check(modelBoard(qa) === viewBoard(qa), 'the board view matches the model after the seep');
  abandonRun(qa);
  qa.leaveResults('Continue');
  onFloor('maraudon', 4, `r.enemies[1].hp, r.enemies[1].def = 1, 0
    r.board = ns.Board.fromRows({"IIFIIL", "DHINPL", "LFHDIN", "INDHLP", "NDIFHL"}); r.status.noSkyfall = { turns = 1 }`);
  const redeemed = pres('redeemed');
  exactDrag(qa, [9, 3], 'Celebras falls');
  qa.check(pres('redeemed') > redeemed, 'the redemption played');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.ally') === 'celebras', 'Celebras is with the team');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.floor') === 5, 'the floor cleared');
  qa.check(qa.lua1('return PP_NS.Board.counts(PuzzlesPeonsDB.run.board).poison == nil') === true, 'no Poison left on the board');
  qa.lua1('local r = PuzzlesPeonsDB.run; r.hp = math.floor(r.maxHp / 2); PP_NS.Screens.battle._sync(false); return 1');
  const heals = pres('allyHeal');
  noMatch('a move with Celebras');
  qa.check(pres('allyHeal') > heals, 'Celebras heals after the move');
  qa.check(qa.lua1('return PP_NS.Board.counts(PuzzlesPeonsDB.run.board).poison == nil') === true, 'the water runs clean');
  qa.checkIdle('Maraudon with Celebras');
};
scenario('zf91', "ZUL'FARRAK AND MARAUDON (#91): the chain repair, the stairs' waves with Bly's crew over a /reload, the Mallet, the poisoned water and Celebras redeemed", (ctx) => zfMaraudonScenario(ctx, 1));
scenario('zf91Small', 'the same at UI scale 0.64', (ctx) => zfMaraudonScenario(ctx, 0.64));
const templeDepthsScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 9201, uiScale: scale, anim: 'minimal' });
  const S = 'PP_NS.Screens.battle._state()';
  const header = () => qa.lua1(`return ${S}.zoneText:GetText()`);
  qa.chooseStarter('murloc');
  qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile
    for _, key in ipairs(ns.DungeonOrder) do
      if key == "sunken_temple" then break end
      p.dungeons[key] = { unlocked = true, clears = 1, best = 12 }
      PP_PROBE.clearStages(key)
    end
    p.tutorial.drag, p.tutorial.helperHint = true, true
    return 1`);
  qa.reload(cov); qa.open(); qa.settle();
  const cell = qa.homeCell('sunken_temple');
  qa.check(cell > 0, 'the old save opens the Temple');
  const panel = 'PP_PROBE.screens.home.stagePanel';
  qa.clickRegion(`PP_PROBE.screens.home.list.cells[${cell}].stagesChip`, 'Temple stages');
  qa.check(qa.lua1(`return ${panel}.rows[2].start.label:GetText()`) === 'Locked', 'Sanctum waits for the circle');
  qa.clickRegion(`${panel}.rows[1].start`, 'The Statue Circle Start');
  qa.settle();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.stage') === 'statue_circle', 'starts the right stage');

  const setup = (dungeon, floor, heroic = false) => {
    qa.lua1(`local ns, p = PP_NS, PuzzlesPeonsDB.profile
      ns.db.run, ns.db.lastResult = nil, nil
      ns.UI.Show("home")
      p.dungeons["${dungeon}"] = { unlocked = true, clears = ${heroic ? 1 : 0} }
      p.medals["${dungeon}"] = { cleared = ${heroic} }
      PP_PROBE.clearStages("${dungeon}")
      local r = assert(ns.Game.startRun(ns.db, "${dungeon}", 95203, { heroic = ${heroic} }))
      r.floor = ${floor}
      ns.Run.spawnFloor(r, ns.RNG.new(95203), {}, r.firstClear)
      for _, e in ipairs(r.enemies) do e.cd = 99 end
      r.hp, r.maxHp = 100000, 100000
      ns.UI.Show("battle"); return 1`);
    qa.settle();
  };
  const move = (a, b, match, label) => {
    qa.lua1(`local ns, r = PP_NS, PuzzlesPeonsDB.run
      r.board = ns.Board.fromRows({"${a}", "${b}", "LFHDIN", "INDHLF", "NDIFHL"})
      r.status.noSkyfall = { turns = 1 }
      ns.Screens.battle._sync(false); return 1`);
    if (label) exactDrag(qa, match ? [9, 3] : [1, 2], label);
    else { qa.drag([1, 2]); qa.settle(); }
  };
  const waitTurn = () => move('FINLDH', 'DHLNFI', false, 'wait one turn');
  qa.lua1(`local ns, r = PP_NS, PuzzlesPeonsDB.run
    r.floor = 2
    ns.Run.spawnFloor(r, ns.RNG.new(92), {}, r.firstClear)
    r.enemies[1].cd = 99
    ns.Screens.battle._sync(false); return 1`);
  qa.check(header().includes('Match Nature'), 'the first statue names its color');
  move('NNFLDI', 'DHNLFI', true, 'Nature statue');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(header().includes('1/3') && header().includes('Frost'), 'the next statue survives reload');
  move('IIFLDH', 'DHINFL', true, 'Frost statue');
  qa.check(header().includes('2/3') && header().includes('Holy'), 'the last statue asks for Holy');
  move('LLFLLI', 'DHLNFI', true, 'Holy statue');
  qa.check(qa.lua1(`return ${S}.slots[2].modelKey`) === 'atalalarion', "Atal'alarion arrives on the last match");

  setup('sunken_temple', 6, true);
  waitTurn();
  qa.check(header().includes('1/2') && header().includes('Heal'), 'Heroic blood shows the warning');
  move('HHFLDI', 'DLHNFI', true, 'drain the blood');
  qa.check(header().includes('0/2'), 'Heal empties the blood counter');
  const hp = qa.lua1('return PuzzlesPeonsDB.run.hp');
  waitTurn(); waitTurn();
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.hp') < hp, 'full blood lands its strike');

  setup('blackrock_depths', 1);
  qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do e.hp = 1 end return 1');
  move('IIFIIL', 'DHINFL', true, 'open the Ring gate');
  const challenger = qa.lua1(`return ${S}.slots[1].modelKey`);
  qa.check(['gorosh', 'grizzle', 'eviscerator', 'okthor'].includes(challenger), 'one challenger enters the Ring');
  qa.reload(cov); qa.open(); qa.settle();
  qa.check(qa.lua1(`return ${S}.slots[1].modelKey`) === challenger, 'an open Ring run keeps its challenger');

  setup('blackrock_depths', 5, true);
  qa.check(header().includes('Moira joins in 3'), 'Heroic countdown starts at three');
  qa.check(qa.lua1(`return ${S}.slots[2].phasePlate:IsShown()`), 'Moira is out of reach');
  waitTurn(); waitTurn(); waitTurn();
  qa.check(!qa.lua1(`return ${S}.slots[2].phasePlate:IsShown()`), 'Moira joins and can be targeted');
  setup('blackrock_depths', 5);
  qa.lua1('PuzzlesPeonsDB.run.enemies[1].hp = 1; return 1');
  move('IIILFD', 'DHNLFI', false);
  qa.check(qa.lua1('return PP_PROBE.lastPath') === '1,2', 'the finishing drag reached the core');
  qa.check(qa.lua1('return PuzzlesPeonsDB.lastResult and PuzzlesPeonsDB.lastResult.result') === 'victory',
    'defeating Dagran quickly wins the finale');
  qa.check((qa.coverage().pres.moiraLeaves || 0) > 0, 'Moira stands down on screen');
};
scenario('temple92', 'Statue order, the blood clock, a persistent Ring challenger, and both exits from the throne room',
  (ctx) => templeDepthsScenario(ctx, 1));
scenario('temple92Small', 'the same at UI scale 0.64', (ctx) => templeDepthsScenario(ctx, 0.64));

// ---- Wave 9, Tomes of Knowledge (#87) through the real UI: Team's Upgrades opens the Tomes panel; a bench creature is fed one
// tome and then as many as it can use through the buttons, a creature at its cap refuses, the Scribe turns essences into a Minor
// Tome and spends the week's stock, the Quartermaster lists the veteran stock locked by rank and sells it, and a bounty poster
// names its tome. Every line fits its box.
const tomesScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 8710 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: LEDGER_T0 });
  qa.chooseStarter('murloc'); openFeatures(qa);
  const TP = `${TEAMS}.tomesPanel`, UP = `${TEAMS}.upgradePanel`;
  const items = () => qa.lua1(`local p = PuzzlesPeonsDB.profile; return (p.items.tome_minor or 0) .. "," .. (p.items.tome_greater or 0) .. "," .. (p.items.tome_grand or 0)`);
  const fits = (expr) => qa.lua1(`local t = ${expr}; return t:GetStringWidth() <= t:GetWidth() + 1 and t:GetStringHeight() <= t:GetHeight() + 1`) === true;
  const msg = () => plain(qa.lua1(`return ${TP}.message.text and ${TP}.message.text:GetText() or ""`));
  const uid = qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true
    local uid = PP_PROBE.give("harvest_golem", 5); local e = p.collection[uid]; e.level = 5; e.xp = 0
    p.adventurerRank = { xp = PP_NS.Rank.threshold(50), rest = 0 }
    p.items.tome_minor, p.items.tome_greater, p.items.tome_grand = 5, 2, 1
    p.items.fire_essence, p.items.holy_essence = 12, 80
    return uid`);
  qa.lua1(`PP_NS.UI.Show("team", ${uid}); return 1`);
  qa.advance(300);
  qa.clickRegion(`${TEAMS}.upgrades`, 'Upgrades');
  qa.check(qa.lua1(`return ${UP}:IsShown()`) === true, 'Upgrades opens for a creature on the bench');
  qa.check(plain(qa.lua1(`return ${UP}.tomes.label:GetText()`)) === 'Tomes (8)', 'the Tomes button names how many are held');
  qa.hoverRegion(`${UP}.tomes`);
  qa.check(qa.tip().includes('80,000 XP'), `its tooltip totals the XP (${qa.tip().slice(0, 90)})`);
  qa.unhover();
  qa.clickRegion(`${UP}.tomes`, 'Tomes');
  qa.check(qa.lua1(`return ${TP}:IsShown()`) === true && qa.exact('Tomes of Knowledge').length > 0, 'the Tomes panel opens');
  const cap = qa.lua1(`return PP_NS.Progression.levelCap(PuzzlesPeonsDB.profile.collection[${uid}])`);
  const summary = () => plain(qa.lua1(`return ${TP}.summary:GetText()`));
  qa.check(summary().startsWith(`Harvest Golem   Level 5 / ${cap}`), `the panel names the creature and its level (${summary()})`);
  qa.check(fits(`${TP}.summary`), 'the summary fits');
  for (let i = 1; i <= 3; i++) {
    qa.check(qa.lua1(`local r = ${TP}.rows[${i}]; local room = r.feedOne:GetLeft() - r:GetLeft() - 42
      return r.name:GetStringWidth() < room and r.detail:GetStringWidth() < room`) === true, `row ${i}'s text clears its buttons`);
  }
  qa.check(plain(qa.lua1(`return ${TP}.rows[2].detail:GetText()`)) === '10,000 XP   |   2 held', 'a row names the XP and how many are held');
  qa.hoverRegion(`${TP}.rows[1].feedOne`);
  qa.check(qa.tip().includes('+2,000 XP'), `Feed 1's tooltip quotes the XP (${qa.tip().slice(0, 80)})`);
  qa.unhover();
  // Feed one Minor Tome: 2,000 XP is more than the early table's first eight levels (1,820) at level 5.
  qa.clickRegion(`${TP}.rows[1].feedOne`, 'Feed 1 Minor Tome');
  const lvl = () => qa.lua1(`return PuzzlesPeonsDB.profile.collection[${uid}].level`);
  qa.check(items() === '4,2,1' && lvl() > 5, `one Minor Tome is spent and the bench creature levels up (${items()}, level ${lvl()})`);
  qa.check(/^Fed a Minor Tome\. Level 5 to \d+\.$/.test(msg()), `the message says what happened (${msg()})`);
  // Feed max Greater Tomes: only as many as the creature can use.
  const toCap = () => qa.lua1(`return PP_NS.Tomes.xpToCap(PuzzlesPeonsDB.profile.collection[${uid}])`);
  const before = toCap();
  qa.clickRegion(`${TP}.rows[2].feedAll`, 'Feed max Greater Tomes');
  qa.check(items() === '4,0,1' && toCap() === before - 20000, `Feed max spends both Greater Tomes (${items()})`);
  // A creature at its cap takes none, and says so.
  qa.lua1(`local e = PuzzlesPeonsDB.profile.collection[${uid}]; e.level = PP_NS.Progression.levelCap(e); e.xp = 0; ${TP}:Refresh(); return 1`);
  qa.check(qa.lua1(`return ${TP}.rows[3].feedOne:IsOn()`) === false && /At its level cap/.test(summary()), 'at its cap the buttons are off and the summary says why');
  qa.clickRegion(`${TP}.rows[3].feedOne`, 'Feed a Grand Tome at the cap');
  qa.check(items() === '4,0,1' && /level cap/.test(msg()), `a creature at its cap spends nothing (${msg()})`);
  qa.lua1(`local e = PuzzlesPeonsDB.profile.collection[${uid}]; e.level = 12; e.xp = 0; ${TP}:Refresh(); return 1`);
  qa.clickRegion(`${TP}.rows[3].feedOne`, 'Feed a Grand Tome');
  qa.check(items() === '4,0,0' && lvl() > 12, `a Grand Tome is fed to a level 12 creature (${items()}, level ${lvl()})`);
  // The Scribe: 80 holy essences make Minor Tomes (25 each, three a week).
  qa.check(fits(`${TP}.scribeText`), `the Scribe's text fits (${plain(qa.lua1(`return ${TP}.scribeText:GetText()`)).replace(/\n/g, ' / ')})`);
  qa.clickRegion(`${TP}.scribeOne`, 'Scribe 1');
  qa.check(qa.lua1(`local p = PuzzlesPeonsDB.profile; return p.items.holy_essence .. "," .. p.items.tome_minor`) === '55,5', 'the Scribe turns 25 holy essences into a Minor Tome');
  qa.clickRegion(`${TP}.scribeAll`, 'Scribe max');
  qa.check(qa.lua1(`local p = PuzzlesPeonsDB.profile; return p.items.holy_essence .. "," .. p.items.tome_minor`) === '5,7', 'Scribe max makes what the week allows (two more)');
  qa.check(qa.lua1(`return ${TP}.scribeOne:IsOn()`) === false && /ink is spent/.test(plain(qa.lua1(`return ${TP}.message.text and ${TP}.message.text:GetText() or ""`)) + plain(qa.lua1(`return PP_NS.UI.Data.scribe().reason`))), 'with the week used up the Scribe is off and says why');
  qa.hoverSweep(); qa.unhover();
  qa.clickRegion(`${TP}.done`, 'Done');
  qa.clickRegion(`${UP}.done`, 'Done');
  // Reload keeps it all.
  qa.reload(); qa.open();
  qa.check(items() === '7,0,0' && qa.lua1(`return PuzzlesPeonsDB.profile.scribed.count`) === 3, "tomes and the Scribe's week survive a reload");
  // The Quartermaster: the veteran stock, locked by rank, then sold.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.commendations = 1000; p.adventurerRank = { xp = PP_NS.Rank.threshold(60), rest = 0 }
    p.tutorial.open_quartermaster = true; p.tutorial.hint_quartermaster = true; p.tutorial.seen_quartermaster = true; return 1`);
  toHome(qa);
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.mustClickText('Quartermaster'); qa.advance(300);
  qa.check(qa.containing('Veteran stock').length > 0, 'the Quartermaster lists the veteran stock under its own heading');
  // The list scrolls: wheel down until the row is on screen.
  const row = (key) => {
    for (let k = 0; k < 8 && !shopCell(qa, key); k++) qa.wheel(`${RECRUIT}.shop`, -1, 1);
    return plain(shopRowText(qa, key));
  };
  qa.check(/^Grand Tome of Knowledge \| You have 0\. Opens at Rank 70 \|/.test(row('tome_grand')) && /true$/.test(row('tome_grand')), `the Grand Tome row is locked by rank (${row('tome_grand')})`);
  qa.check(/^Greater Tome of Knowledge \| You have 0\. 10,000 XP \| 1 of 1 left \| 100 Commendations \| false$/.test(row('tome_greater')), `the Greater Tome row (${row('tome_greater')})`);
  qa.check(/^Minor Tome of Knowledge \| You have 7\. 2,000 XP \| 3 of 3 left \| 20 Commendations \| false$/.test(row('tome_minor')), `the Minor Tome row (${row('tome_minor')})`);
  qa.check(shopBuy(qa, 'tome_minor') && qa.lua1('return PuzzlesPeonsDB.profile.commendations') === 980 && itemCount(qa, 'tome_minor') === 8, 'a Minor Tome costs 20 Commendations');
  qa.check(/2 of 3 left/.test(row('tome_minor')), 'the stock row counts down');
  for (let i = 0; i < 2; i++) shopBuy(qa, 'tome_minor');
  qa.check(/0 of 3 left/.test(row('tome_minor')) && /true$/.test(row('tome_minor')), "the week's stock runs out and the row turns off");
  qa.hoverSweep(); qa.unhover();
  // The bounty poster names its tome.
  qa.lua1('PP_NS.Bounties.board(PuzzlesPeonsDB, PP_NS.UI.Data.clock()); return 1');
  qa.mustClickText('Dungeons'); qa.mustClickText('Bounties'); qa.advance(300);
  qa.check(qa.containing('2 materials  Tome').length > 0, 'a bounty poster names its Minor Tome from rank 50');
  // Results lists a drop as a tome, two of a kind folded into one line.
  qa.lua1(`local p = PuzzlesPeonsDB.profile
    p.dungeons.gnomeregan = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.gnomeregan, "gnomeregan")
    assert(PP_NS.Game.startRun(PuzzlesPeonsDB, "gnomeregan", 4410))
    PuzzlesPeonsDB.run.earned.items = { "tome_greater", "tome_greater", "fire_essence" }
    PP_NS.Game._finishRun(PuzzlesPeonsDB, "victory", {}, { now = PP_NS.UI.Data.clock() })
    PP_NS.UI.Show("results"); return 1`);
  qa.advance(9000);
  qa.check(qa.exact('Tome: Greater Tome of Knowledge x2').length > 0, 'Results names two dropped tomes in one line (not as a trophy)');
  qa.check(qa.containing('Trophy: Greater Tome').length === 0, 'a tome is not a trophy');
  qa.leaveResults('Continue');
  toHome(qa);
  qa.checkIdle('home after the tomes');
  qa.harvest('tomes');
};
scenario('tomes87', 'TOMES OF KNOWLEDGE (#87) through the real UI: Upgrades opens the Tomes panel, a bench creature is fed one tome and then all it can use, a creature at its cap refuses, the Scribe makes Minor Tomes from essences, the Quartermaster lists the rank-gated veteran stock and sells it by the week, and a bounty poster names its tome', (ctx) => tomesScenario(ctx, 1));
scenario('tomes87Small', 'the same at UI scale 0.64', (ctx) => tomesScenario(ctx, 0.64));

// ---- #102: late rewards that do something. The holidays' Greater tier (levels 30 to 40, opened by Gnomeregan): the panel's
// Lesser / Greater tabs, its locked state, a Greater stage won on the festival's painted stage with no Candles and five
// times the gift's gold, and its limited recruit joining at level 30. Then the Tomes panel's "Feed a bench creature" at the
// cap, and the Quartermaster's Idol row that hides while every owned awakening is open.
const greaterScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 10210 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: evAt(2026, 12, 20) });
  qa.chooseStarter('murloc');
  const EB = `${HOME}.eventBanner`, EP = `${HOME}.eventPanel`;
  const panelOpen = () => qa.lua1(`return ${EP} ~= nil and ${EP}:IsVisible()`) === true;
  const openPanel = () => { if (!panelOpen()) qa.clickRegion(EB, 'event banner'); };
  const rowState = (i) => qa.lua1(`local r = ${EP}.rows[${i}]; return r.name:GetText() .. ":" .. r.start.label:GetText()`);
  const detail = (i) => plain(qa.lua1(`return ${EP}.rows[${i}].detail:GetText()`));
  const tab = (i) => plain(qa.lua1(`return ${EP}.tabs[${i}].label:GetText()`));
  const fits = (expr) => qa.lua1(`local f = ${expr}; return (f:GetStringWidth() or 0) <= f:GetWidth() + 0.5`) === true;
  const checkPanel = (where) => {
    for (let i = 1; i <= 3; i++) {
      qa.check(fits(`${EP}.rows[${i}].detail`) && fits(`${EP}.rows[${i}].name`), `${where}: stage row ${i} fits`);
      const row = rectOf(qa, `${EP}.rows[${i}]`), panel = rectOf(qa, EP);
      qa.check(row && panel && row.b >= panel.b - 0.5, `${where}: stage row ${i} sits inside the panel`);
    }
    for (let i = 1; i <= 2; i++) {
      qa.check(qa.lua1(`local b = ${EP}.tabs[${i}]; return b.label:GetStringWidth() <= b:GetWidth() - 4`) === true, `${where}: tab ${i}'s label fits`);
      qa.check(!overlaps(rectOf(qa, `${EP}.tabs[${i}]`), rectOf(qa, `${EP}.rows[1]`)), `${where}: tab ${i} clears the first row`);
    }
    qa.check(fits(`${EP}.gift`), `${where}: the gift line fits`);
  };
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, k in ipairs({ "elwynn", "westfall" }) do p.dungeons[k] = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
    PP_PROBE.setLevels(30); return 1`);
  toHome(qa);
  openPanel();
  qa.check(panelOpen(), 'the Winter Veil panel opens');
  qa.check(tab(1) === 'Lesser   Lv 9 to 20' && tab(2) === 'Greater   Locked, Lv 30 to 40', `the panel has a tab for each tier (${tab(1)} / ${tab(2)})`);
  qa.check(qa.lua1(`return ${EP}.tabs[1].ppSelected`) === true, 'the Lesser tier shows first');
  qa.check(rowState(1) === 'The Snowy Road:Start', `the Lesser stages as before (${rowState(1)})`);
  checkPanel('the Lesser tab');
  qa.check(/Opens when you clear Gnomeregan/.test(qa.tipOf(`${EP}.tabs[2]`)), 'the Greater tab says what opens it');
  qa.unhover();
  qa.clickRegion(`${EP}.tabs[2]`, 'Greater tab');
  qa.check(qa.lua1(`return ${EP}.tabs[2].ppSelected`) === true, 'the Greater tab is selected');
  qa.check(rowState(1) === 'The Snowy Road:Locked' && /Clear Gnomeregan first/.test(detail(1)), `a locked Greater tier names its gate (${rowState(1)}: ${detail(1)})`);
  qa.check(qa.lua1('local r, why = PP_NS.UI.Data.startEvent("event_winter_veil_greater", "snowy_road_greater"); return why') === 'Clear Gnomeregan to open the Greater tier.',
    'a start before Gnomeregan is refused with the reason');
  checkPanel('the locked Greater tab');
  // Gnomeregan cleared: the Greater tier opens.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.dungeons.gnomeregan = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.gnomeregan, "gnomeregan"); return 1`);
  toHome(qa);
  openPanel();
  qa.check(qa.lua1(`return ${EP}.tabs[2].ppSelected`) === true, 'the panel keeps the Greater tab');
  qa.check(tab(2) === 'Greater   Lv 30 to 40', `the Greater tab opens (${tab(2)})`);
  qa.check(rowState(1) === 'The Snowy Road:Start' && rowState(2) === 'Alterac Foothills:Locked', `its first stage starts (${rowState(1)} ${rowState(2)})`);
  qa.check(/First win: 340 gold/.test(detail(1)) && !/Candle/.test(detail(1)), `the Greater stage says its level and first clear, no Candles (${detail(1)})`);
  const giftLine = plain(qa.lua1(`return ${EP}.gift:GetText()`));
  qa.check(/1,000 gold/.test(giftLine), `the gift line quotes five times the gold (${giftLine})`);
  qa.check(/at level 30/.test(plain(qa.lua1(`return ${EP}.recruitText:GetText()`))), 'the recruit line says it joins at level 30');
  checkPanel('the open Greater tab');
  qa.hoverSweep();
  qa.unhover();
  // The first Greater stage through Start, on the festival's painted stage.
  qa.clickRegion(`${EP}.rows[1].start`, 'The Snowy Road (Greater) Start');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run.dungeon .. ":" .. PuzzlesPeonsDB.run.stage') === 'event_winter_veil_greater:snowy_road_greater', 'Start plays the Greater stage');
  const look = qa.lua1(`local S = PP_NS.Screens.battle._state(); local o = {}
    for li, l in ipairs(S.layers) do o[li] = (l.tex:match("([%w_]+)$") or "?") end return (S.layersPainted and "painted:" or "fallback:") .. table.concat(o, ",")`);
  qa.check(look === 'painted:winter_veil_far,winter_veil_mid,winter_veil_floor', `the Greater tier plays on Winter Veil's painted stage (${look})`);
  const weak = () => { qa.lua1('local r = PuzzlesPeonsDB.run; if r then for _, e in ipairs(r.enemies) do if not e.dead then e.hp = 1; e.def = 0; e.atk = 0; e.status = {}; e.cd = 9 end end r.hp = r.maxHp end return 1'); };
  weak();
  const r1 = qa.playRun({ stats: ctx.stats, maxMoves: 60, actives: false, targets: false, hover: false, onTurn: weak });
  qa.check(r1.result === 'victory', `the Greater stage is won (${r1.result}, ${r1.moves} moves, ${JSON.stringify(r1).slice(0, 200)})`);
  qa.check(qa.lua1(`local r = PuzzlesPeonsDB.lastResult; local n = 0
    for _, g in ipairs(r.currency and r.currency.grants or {}) do if g.source == "event" or g.source == "firstClear" then n = n + g.amount end end
    return n == 0 and r.eventGift ~= nil and r.unlockedStage == "alterac_foothills_greater" and PuzzlesPeonsDB.profile.events == nil`) === true,
    'the win pays no event or first-clear Candle, brings the gift and opens the next Greater stage');
  qa.check(qa.containing('Gaily Wrapped Present:').length > 0, 'Results names the present');
  qa.leaveResults('Continue');
  // The last Greater stage: the Greench brings Metzen at level 30.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; local d = p.dungeons.event_winter_veil_greater or { unlocked = true, clears = 0 }
    p.dungeons.event_winter_veil_greater = d; d.stages = d.stages or {}; d.stages.alterac_foothills_greater = { clears = 1, best = 7 }
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "poison", "atkDown", "lock" }) do p.tutorial[k] = true end
    assert(PP_NS.Game.startRun(PuzzlesPeonsDB, "event_winter_veil_greater", 10211, { now = PP_NS.UI.Data.clock() }))
    PP_NS.UI.Show("battle"); return 1`);
  qa.settle();
  weak();
  const r2 = qa.playRun({ stats: ctx.stats, maxMoves: 80, actives: false, targets: false, hover: false, onTurn: weak });
  qa.check(r2.result === 'victory', `the Greench is beaten (${r2.result})`);
  const metzen = qa.lua1(`for _, rec in ipairs(PuzzlesPeonsDB.lastResult.recruits) do if rec.key == "metzen_the_reindeer" then
    local e = PuzzlesPeonsDB.profile.collection[rec.uid]; return (rec.duplicate and "dup:" or "new:") .. e.level end end return "none"`);
  qa.check(metzen === 'new:30', `Metzen joins at level 30 (${metzen})`);
  qa.lua1(`${RES}.timeline:Finish(); return 1`); qa.advance(100);
  qa.check(qa.containing('Metzen').length > 0, 'Results lists Metzen');
  qa.leaveResults('Continue');
  toHome(qa);
  openPanel();
  qa.check(qa.lua1(`return ${EP}.rows[1].tick:IsShown()`) === false && /Best: \d+ turns|Cleared/.test(detail(1)), `a won Greater stage shows its best, not a yearly tick (${detail(1)})`);
  qa.clickRegion(`${EP}.tabs[1]`, 'Lesser tab');
  qa.check(qa.lua1(`return ${EP}.tabs[1].ppSelected`) === true && /This year: 1 Candle/.test(detail(1)), `the Lesser tier still holds the year's Candles (${detail(1)})`);
  checkPanel('back on the Lesser tab');
  qa.checkIdle('home idle after the Greater tier');

  // The Tomes panel at the cap points to a bench creature.
  const TP = `${TEAMS}.tomesPanel`, UP = `${TEAMS}.upgradePanel`;
  const lead = qa.lua1(`local p = PuzzlesPeonsDB.profile; local uid = PP_NS.Profile.teamUids(p)[1]; local e = p.collection[uid]
    e.level = PP_NS.Progression.levelCap(e); e.xp = 0
    p.adventurerRank = { xp = PP_NS.Rank.threshold(50), rest = 0 }; p.items.tome_minor = 3
    PP_PROBE.give("harvest_golem", 1)
    PP_BENCH = PP_NS.UI.Data.tomeBenchPick(uid).uid; return uid`);
  const benchName = qa.lua1('return PP_NS.UI.Data.tomeBenchPick(PP_NS.Profile.teamUids(PuzzlesPeonsDB.profile)[1]).name');
  const benchLevel = qa.lua1('return PuzzlesPeonsDB.profile.collection[PP_BENCH].level');
  qa.lua1(`PP_NS.UI.Show("team", ${lead}); return 1`);
  qa.advance(300);
  qa.clickRegion(`${TEAMS}.upgrades`, 'Upgrades');
  qa.clickRegion(`${UP}.tomes`, 'Tomes');
  qa.check(qa.lua1(`return ${TP}:IsShown() and ${TP}.bench:IsShown()`) === true, 'a creature at its cap gets "Feed a bench creature"');
  qa.check(qa.lua1(`local b = ${TP}.bench; return b.label:GetStringWidth() <= b:GetWidth() - 4`) === true, 'its label fits');
  qa.check(!overlaps(rectOf(qa, `${TP}.bench`), rectOf(qa, `${TP}.title`)), 'it clears the title');
  qa.check(qa.tipOf(`${TP}.bench`).includes(`${benchName} is level ${benchLevel}`), `its tooltip names the bench creature (${benchName})`);
  qa.unhover();
  qa.clickRegion(`${TP}.bench`, 'Feed a bench creature');
  qa.check(qa.lua1(`return ${TP}.uid == PP_BENCH and not ${TP}.bench:IsShown()`) === true, 'the panel turns to the bench creature');
  qa.check(plain(qa.lua1(`return ${TP}.summary:GetText()`)).startsWith(`${benchName}   Level ${benchLevel}`), 'and names it');
  qa.clickRegion(`${TP}.rows[1].feedOne`, 'Feed 1 Minor Tome');
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.items.tome_minor') === 2 && qa.lua1(`local e = PuzzlesPeonsDB.profile.collection[PP_BENCH]; return e.level > ${benchLevel} or e.xp > 0`) === true,
    'the bench creature takes the tome');
  qa.clickRegion(`${TP}.done`, 'Done');
  qa.check(qa.lua1(`return ${UP}:IsShown() and ${UP}.uid == PP_BENCH`) === true, 'Done goes back to Upgrades for the bench creature');
  qa.clickRegion(`${UP}.done`, 'Done');

  // The Quartermaster's Idol row: shown while an awakening is locked, hidden once every one is open.
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.commendations = 100
    p.tutorial.open_quartermaster = true; p.tutorial.hint_quartermaster = true; p.tutorial.seen_quartermaster = true; return 1`);
  toHome(qa);
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.mustClickText('Quartermaster'); qa.advance(300);
  const idolListed = () => qa.lua1(`for _, it in ipairs(${RECRUIT}.shop.items) do if it.key == "idol_of_awakening" then return true end end return false`) === true;
  qa.check(idolListed(), 'with locked awakenings the Quartermaster sells the Idol');
  qa.lua1(`for _, e in pairs(PuzzlesPeonsDB.profile.collection) do e.awoken = nil end PP_NS.UI.Refresh(); return 1`);
  qa.mustClickText('Dungeons'); qa.advance(100);
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.mustClickText('Quartermaster'); qa.advance(300);
  qa.check(!idolListed(), 'with every awakening open the Idol row is gone');
  qa.check(!!shopCell(qa, 'fire_essence'), 'the rest of the stock stays');
  qa.lua1('local p = PuzzlesPeonsDB.profile; local uid = PP_PROBE.give("timber_wolf", 1); p.collection[uid].awoken = 0; PP_NS.UI.Refresh(); return 1');
  qa.mustClickText('Dungeons'); qa.advance(100);
  qa.mustClickText('Recruit'); qa.advance(200);
  qa.mustClickText('Quartermaster'); qa.advance(300);
  qa.check(idolListed(), 'a new creature with a locked awakening brings the Idol back');
  qa.hoverSweep(); qa.unhover();
  toHome(qa);
  qa.checkIdle('home after the late rewards');
  qa.harvest('greater102');
};
scenario('greater102', "LATE REWARDS (#102) through the real UI: a holiday's Greater tier behind Gnomeregan with its own tab, a Greater stage won on the festival's painted stage with no Candles and five times the gift's gold, the limited recruit joining at level 30; the Tomes panel turning to a bench creature at the cap; the Quartermaster's Idol row hiding while every awakening is open", (ctx) => greaterScenario(ctx, 1));
scenario('greater102Small', 'the same at UI scale 0.64', (ctx) => greaterScenario(ctx, 0.64));


// ---- Zones for levels 25 to 40 (#88): Hillsbrad, Arathi and Stranglethorn (Eastern Kingdoms), the Stonetalon Mountains,
// Ashenvale and Thousand Needles (Kalimdor). They open after the Stockade, the Kraul and Gnomeregan (Core/Zones.lua reads
// the clears; nothing is written). A stage played by the bot pays its Candle; the Gurubashi Arena is four boss fights and
// the Shimmering Flats marks the starting line before the first move.
scenario('zones88', 'ZONES 25-40 (#88) through the real UI: the six zones open after the Stockade, the Kraul and Gnomeregan, a Hillsbrad stage won by the bot pays its Candle and names its stage, the arena is four boss fights and the race marks the start orb on turn one', (ctx) => {
  const qa = ctx.make({ seed: 8808, uiScale: 1, anim: 'minimal' });
  qa.chooseStarter('murloc');
  setupTeam(qa, ['murloc_tidecaller', 'murloc_oracle', 'murloc_forager', 'murloc_coastrunner', 'water_elemental'], 30,
    `PP_PROBE.setLevels(99); p.tutorial.helperHint = true
     for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "wailing_caverns", "blackfathom" }) do
       p.dungeons[k] = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
     p.dungeons.stockade, p.dungeons.razorfen_kraul, p.dungeons.gnomeregan = { unlocked = true, clears = 0 }, nil, nil
     PP_NS.Profile.repair(p)`);
  toHome(qa);
  const NEW = ['hillsbrad', 'arathi', 'stranglethorn', 'stonetalon', 'ashenvale', 'thousand_needles'];
  const open = () => qa.lua1(`local out = {} for _, z in ipairs({ "${NEW.join('", "')}" }) do
    if PP_NS.Profile.isUnlocked(PuzzlesPeonsDB.profile, z) then out[#out + 1] = z end end return table.concat(out, ",")`);
  qa.check(open() === '', `before the Stockade no new zone is open (${open()})`);
  // The chain's next three clears open two zones each.
  for (const [k, want] of [['stockade', 'hillsbrad,stonetalon'], ['razorfen_kraul', 'ashenvale,thousand_needles'], ['gnomeregan', 'arathi,stranglethorn']]) {
    const got = qa.lua1(`local ns, db = PP_NS, PuzzlesPeonsDB
      db.profile.dungeons["${k}"] = db.profile.dungeons["${k}"] or { clears = 0 }
      db.profile.dungeons["${k}"].unlocked = true; ns.Stages.markCleared(db.profile.dungeons["${k}"], "${k}")
      assert(ns.Game.startRun(db, "${k}", 8801))
      while db.run do
        for i, e in ipairs(db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0; e.recruit = nil else e.dead, e.hp = true, 0 end end end
        db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board); db.run.startCell = nil
        ns.Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path)
      end
      local z = db.lastResult.unlockedZones; ns.Game.ackResult(db)
      return z and table.concat(z, ",") or ""`);
    qa.check(got === want, `the ${k} clear opens ${want} (${got})`);
  }
  qa.check(open() === NEW.join(','), `all six are open (${open()})`);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.dungeons.hillsbrad == nil') === true, 'opening wrote nothing to the save');
  qa.reload(cov); qa.open(); qa.settle();
  toHome(qa);
  // Hillsbrad's first stage from its card, played by the bot.
  const H = 'PP_PROBE.screens.home';
  qa.lua1(`${H}:ShowCard("hillsbrad"); return 1`);
  qa.advance(300);
  qa.startDungeon('hillsbrad');
  qa.advance(1500);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run and PuzzlesPeonsDB.run.stage') === 'eastern_strand', 'the card starts the Eastern Strand');
  qa.check(qa.containing('Hillsbrad Foothills: The Eastern Strand').length > 0, 'the battle header names the stage');
  const r = qa.playRun({ stats: ctx.stats });
  qa.check(r.result === 'victory', `the Eastern Strand won in ${r.moves} moves`);
  qa.check(qa.lua1(`local res = PuzzlesPeonsDB.lastResult
    for _, g in ipairs(res.currency and res.currency.grants or {}) do
      if g.source == "firstClear" then return res.unlockedStage == "dun_garok" and g.amount == 1 end
    end return false`) === true, 'the win pays 1 Candle and opens Dun Garok');
  qa.leaveResults('Continue');
  // The Gurubashi Arena: Stranglethorn's last stage, four boss fights.
  qa.lua1('PP_PROBE.clearStages("stranglethorn"); PP_NS.UI.Refresh(); return 1');
  qa.lua1(`${H}:ShowCard("stranglethorn"); return 1`);
  qa.advance(300);
  qa.startDungeon('stranglethorn');
  qa.advance(1500);
  qa.check(qa.containing('Stranglethorn Vale: Gurubashi Arena').length > 0 || qa.containing('Gurubashi Arena').length > 0, 'the battle header names the arena');
  qa.check(qa.lua1('local r = PuzzlesPeonsDB.run; local n = 0; for _, f in ipairs(r.floorDefs or PP_NS.Stages.main("stranglethorn").floors) do if f.boss then n = n + 1 end end return n') === 4, 'four boss floors');
  qa.lua1('PP_NS.Game.abandonRun(PuzzlesPeonsDB); PP_NS.Game.ackResult(PuzzlesPeonsDB); PP_NS.UI.Show("home"); return 1');
  toHome(qa);
  // The Shimmering Flats: the pit crew mark the starting line before the first move.
  qa.lua1('PP_PROBE.clearStages("thousand_needles"); PP_NS.UI.Refresh(); return 1');
  qa.lua1(`${H}:ShowCard("thousand_needles"); return 1`);
  qa.advance(300);
  qa.startDungeon('thousand_needles');
  qa.advance(2000);
  qa.check(qa.containing('The Shimmering Flats').length > 0, 'the battle header names the Shimmering Flats');
  qa.check(qa.lua1('return PuzzlesPeonsDB.run.startCell or 0') > 0, 'the start orb is marked on turn one');
  const r2 = qa.playRun({ stats: ctx.stats });
  qa.check(r2.result === 'victory', `the race won in ${r2.moves} moves`);
  qa.leaveResults('Continue');
  qa.checkIdle('home idle after the zones for 25 to 40');
  ctx.info.push(`#88: the Eastern Strand ${r.moves} moves, the Shimmering Flats ${r2.moves}`);
});

// #93: Ranking Tournaments. Two linked clients in one guild with the real addon on both sides, a Puzzles friend's whisper
// and raw untrusted messages (world.receiveAddonMessage). The card on Home, its panel and board, a real run through the
// panel's Start, Results' score box and board place, the score going out over the wire, a /reload, and the week's end.
const TNET = 'PP_NS.TournamentNet';
const tdrop = (qa, reason) => qa.lua1(`return ${TNET}._state().dropped["${reason}"] or 0`) || 0;
const tboard = (qa) => qa.lua1(`local t = PuzzlesPeonsDB.profile.tournament; local o = {}
  for k, e in pairs(t and t.board or {}) do o[#o + 1] = k .. "=" .. e.score .. ":" .. e.via end table.sort(o) return table.concat(o, ";")`) || '';
// A week whose rule is "open": the pinned clock moves a week at a time until one comes.
function openWeek(qa, ...peers) {
  for (let i = 0; i < 30; i++) {
    const ok = qa.lua1(`local w = PP_NS.Tournament.week(PuzzlesPeonsDB, PP_NS.UI.Data.clock())
      return PP_NS.Tournament.build(w.id).rule.id == "open"`);
    if (ok) return true;
    qa.w.advanceServerTime(604800);
    for (const p of peers) p.w.advanceServerTime(604800);
  }
  return false;
}
const tourneyReady = (qa, level = 25) => qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true
  for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 9 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
  for _, e in pairs(p.collection) do e.level = ${level} end
  PP_NS.UI.Refresh(); return 1`);

scenario('tournament93', "RANKING TOURNAMENTS (#93): the Home card and panel, a guildmate's score over the wire and a friend's whisper on the board, bad messages dropped, a run from the panel scored on Results with its board place, our score sent, /reload, and the week's end", (ctx) => {
  const peer = new QA('tournament-peer', { seed: 931, playerName: 'Gromm Stonebreaker' });
  peer.chooseStarter('kobold');
  tourneyReady(peer);
  peer.esc();
  const qa = ctx.make({ seed: 930, playerName: 'Alice Peon' });
  qa.chooseStarter('murloc');
  qa.check(qa.lua1(`return ${TNET}.Available() and ${TNET}._state().registered`) === true, 'the tournament prefix is registered at login');
  qa.check(qa.lua1(`return C_ChatInfo.IsAddonMessagePrefixRegistered(${TNET}.PREFIX)`) === true && qa.lua1(`return ${TNET}.PREFIX ~= PP_NS.Helpers.PREFIX`) === true, 'on a prefix of its own');
  // Before Shadowfang: no card.
  qa.lua1('PuzzlesPeonsDB.profile.tutorial.drag = true; PP_NS.UI.Refresh(); return 1');
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.tournamentBanner:IsShown()`) === false, 'no tournament card before Shadowfang Keep');
  tourneyReady(qa);
  qa.check(openWeek(qa, peer), 'found an open-rule week');
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.tournamentBanner:IsShown()`) === true, 'the card shows once Shadowfang Keep is cleared');
  qa.check(qa.lua1(`return ${HOME}.dailyBanner:IsShown()`) === true, 'beside the daily banner');
  const bw = qa.lua1(`return math.floor(${HOME}.tournamentBanner:GetWidth())`);
  qa.check(bw === 190, `half the row beside the daily (${bw})`);
  qa.check(/ left$/.test(plain(qa.lua1(`return ${HOME}.tournamentBanner.left:GetText()`))), 'with no score yet the card counts down to the reset');

  // --- The guild: Gromm has a score this week; linking sends it and Alice files it.
  qa.w.link(peer.w);
  peer.lua1(`local db = PuzzlesPeonsDB; local w = PP_NS.Tournament.week(db, PP_NS.UI.Data.clock()).id
    PP_NS.Tournament.settleTo(db.profile, w); local t = db.profile.tournament; t.best, t.grade, t.champion = 1880, "A", 2
    ${TNET}.Sync(true); return 1`);
  tickBoth(qa, peer, 30000);
  qa.check(tboard(qa) === 'gromm-stonebreaker=1880:guild', `Alice's board has Gromm (${tboard(qa)})`);
  // --- A Puzzles friend's whisper is filed as a friend's; a stranger's whisper is not.
  qa.lua1('PP_NS.HelperNet.SetFriend("Alda-OtherRealm"); return 1');
  const P = qa.lua1(`return ${TNET}.PREFIX`);
  const week = qa.lua1(`return ${TNET}.Week()`);
  const raw = (text, sender = 'Troll Face', channel = 'GUILD') => { qa.w.receiveAddonMessage(P, text, channel, sender); qa.w.advance(1100); };
  // #101: a message's version is its week's draw (1 before Tournament.DRAW_FROM, 2 from it), so the real clock may give either.
  const tv = (w) => qa.lua1(`return PP_NS.Tournament.wireVersion(${w})`);
  const v = tv(week);
  raw(`S:${v}:${week}:2050:c1`, 'Alda-OtherRealm', 'WHISPER');
  raw(`S:${v}:${week}:2300:`, 'Stranger', 'WHISPER');
  raw('garbage');
  raw(`S:${tv(week + 1)}:${week + 1}:2000:`);
  raw(`S:${v}:${week}:2401:`);
  raw(`S:9:${week}:100:`);
  raw(`S:${v}:${week}:100:` + 'x'.repeat(300));
  raw(`S:${v}:${week}:2000:`, 'Alice Peon');
  qa.w.receiveAddonMessage(P, `S:${v}:${week}:1500:`, 'GUILD', 'Speedy'); qa.w.receiveAddonMessage(P, `S:${v}:${week}:1600:`, 'GUILD', 'Speedy'); qa.w.advance(1100);
  qa.check(tboard(qa) === 'alda-otherrealm=2050:friend;gromm-stonebreaker=1880:guild;speedy=1500:guild', `only good scores are filed (${tboard(qa)})`);
  for (const r of ['notFriend', 'malformed', 'notThisWeek', 'badScore', 'version', 'tooLong', 'self', 'rateLimited']) {
    qa.check(tdrop(qa, r) >= 1, `dropped as ${r} (${tdrop(qa, r)})`);
  }
  qa.harvest('untrusted tournament messages');

  // --- The panel: the week's dungeon, the rule, the grades and the board.
  qa.clickRegion(`${HOME}.tournamentBanner`, 'the tournament card');
  qa.advance(300);
  qa.check(qa.lua1(`return ${HOME}.tournamentPanel ~= nil and ${HOME}.tournamentPanel:IsShown()`) === true, 'the card opens the panel');
  qa.check(qa.containing('This week:').length > 0 && qa.containing('Bring any team').length > 0, 'the panel names the week and its rule');
  qa.check(qa.lua1(`local n = 0 for _, r in ipairs(${HOME}.tournamentPanel.board.rows) do if r:IsShown() then n = n + 1 end end return n`) === 3, 'three rows on the board');
  qa.check(qa.exact('Friend').length === 1 && qa.exact('Guild').length === 2, 'friend and guild tags');
  const tip = qa.tipOf(`${HOME}.tournamentPanel.chips[1]`);
  qa.check(/Prize: 16 Commendations, 1 Candle and the Champion title/.test(tip), `the S chip's tooltip names its prize (${tip})`);
  qa.unhover();
  const sentBefore = qa.w.addonLog.filter((e) => e.prefix === P && e.result === 0).length;

  // --- A run from the panel's Start.
  qa.clickRegion(`${HOME}.tournamentPanel.start`, 'Start');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && qa.lua1('return PuzzlesPeonsDB.run.tournament ~= nil') === true, 'Start begins a tournament run');
  qa.check(qa.lua1('for _, e in ipairs(PuzzlesPeonsDB.run.enemies) do if e.recruit then return false end end return true') === true, 'no enemy recruits');
  // A /reload mid-run keeps the week's dungeon.
  const floors = qa.lua1('return PuzzlesPeonsDB.run.floors');
  qa.reload(cov);
  qa.check(qa.lua1('return PuzzlesPeonsDB.run ~= nil and PuzzlesPeonsDB.run.floors') === floors, 'the run survives a /reload');
  qa.open();
  if (qa.screen() !== 'battle') { qa.clickText('Continue run'); qa.advance(800); }
  const r = qa.playRun({ stats: ctx.stats });
  // The peer's clock stood still during the run: let what Alice sent meanwhile arrive before her score does.
  peer.w.advance(2000);
  qa.check(r.result === 'victory', `the tournament won in ${r.moves} moves`);
  const score = qa.lua1('return PuzzlesPeonsDB.lastResult.tournament and PuzzlesPeonsDB.lastResult.tournament.score');
  qa.check(typeof score === 'number' && score > 0, `the run is scored (${score})`);
  qa.advance(6000);
  qa.check(qa.containing('Grade ').length > 0 && qa.containing('Your board: ').length > 0, 'Results shows the grade and the board place');
  qa.check(qa.containing(' prize: ').length + qa.containing('Grades C to ').length > 0, 'Results lists the grade prizes');
  qa.leaveResults('Continue');
  toHome(qa);
  tickBoth(qa, peer, 30000);
  const sent = qa.w.addonLog.filter((e) => e.prefix === P && e.result === 0 && e.text.startsWith('S:'));
  qa.check(sent.length > 0 && qa.w.addonLog.filter((e) => e.prefix === P && e.result === 0).length > sentBefore, `our score went out (${sent.map((e) => e.text).join(' ')})`);
  qa.check(peer.lua1('local t = PuzzlesPeonsDB.profile.tournament; return t.board["alice-peon"] and t.board["alice-peon"].score') === score, 'Gromm filed our score');
  const gaps = qa.w.addonLog.filter((e) => e.result === 0).map((e) => e.time);
  qa.check(gaps.every((t, i) => i === 0 || t - gaps[i - 1] >= 4.9), `helper and tournament sends share the send gap (${gaps.map((t) => t.toFixed(1)).join(', ')})`);
  // A /reload keeps the board.
  const before = tboard(qa);
  qa.reload(cov);
  qa.check(tboard(qa) === before, 'the board survives a /reload');
  qa.open(); toHome(qa);
  // --- 1.0: hide Gromm from the board (right-click, then a confirm that Esc cancels before the panel), his resent score is
  // dropped, then show him again and Ask again: his score comes back.
  qa.clickRegion(`${HOME}.tournamentBanner`, 'the tournament card');
  qa.advance(300);
  const rowOf = (norm) => qa.lua1(`for i, r in ipairs(${HOME}.tournamentPanel.board.rows) do
    if r:IsShown() and r.data and r.data.norm == "${norm}" then return i end end return 0`);
  const gi = rowOf('gromm-stonebreaker');
  qa.check(gi > 0, `Gromm has a row on the board (${gi})`);
  const grommRow = `${HOME}.tournamentPanel.board.rows[${gi}]`;
  qa.check(qa.tipOf(grommRow).includes('Right-click to hide this player'), "Gromm's row says how to hide him");
  const myRow = rowOf('');
  qa.check(myRow > 0 && !qa.tipOf(`${HOME}.tournamentPanel.board.rows[${myRow}]`).includes('Right-click'), 'our own row offers no hide');
  const rightClick = (expr) => { const c = qa.centerOf(expr); qa.w.click(c[0], c[1], 'RightButton'); qa.advance(50); };
  rightClick(`${HOME}.tournamentPanel.board.rows[${myRow}]`);
  qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === false, 'a right-click on our own row asks nothing');
  rightClick(grommRow);
  qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === true && qa.exact('Hide Gromm Stonebreaker?').length === 1, 'a right-click on Gromm asks first');
  qa.esc();
  qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === false && qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`) === true,
    'Esc closes the confirm only; the panel stays');
  qa.check(tboard(qa).includes('gromm-stonebreaker'), 'Esc hid nobody');
  rightClick(grommRow);
  qa.mustClickText('Hide');
  qa.advance(300);
  qa.check(!tboard(qa).includes('gromm-stonebreaker'), `Gromm left the board (${tboard(qa)})`);
  qa.check(qa.lua1(`local b = ${HOME}.tournamentPanel.board.hidden; return b:IsShown() and b.label:GetText() or ""`) === 'Hidden (1)', 'the board shows Hidden (1)');
  qa.check(qa.tipOf(`${HOME}.tournamentPanel.board.hidden`).includes('Gromm Stonebreaker'), "Hidden's tooltip names Gromm");
  const hiddenDrops = () => qa.lua1('return PP_NS.TournamentNet.Status().dropped.hidden or 0');
  const d0 = hiddenDrops();
  peer.lua1('PP_NS.TournamentNet.Sync(true) return 1');
  tickBoth(qa, peer, 30000);
  qa.check(!tboard(qa).includes('gromm-stonebreaker') && hiddenDrops() > d0, `Gromm's resent score is dropped (${hiddenDrops()} dropped as hidden)`);
  qa.reload(cov);
  qa.check(qa.lua1('local h = PuzzlesPeonsDB.profile.tournament.hidden; return h and h["gromm-stonebreaker"] or ""') === 'Gromm Stonebreaker', 'the hidden list survives a /reload');
  qa.open(); toHome(qa);
  qa.clickRegion(`${HOME}.tournamentBanner`, 'the tournament card');
  qa.advance(300);
  qa.clickRegion(`${HOME}.tournamentPanel.board.hidden`, 'Hidden (1)');
  qa.check(qa.exact('Show hidden players?').length === 1, 'Hidden asks first');
  qa.mustClickText('Show them');
  qa.advance(300);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tournament.hidden == nil') === true
    && qa.lua1(`return ${HOME}.tournamentPanel.board.hidden:IsShown()`) === false, 'nobody is hidden; the Hidden button goes');
  tickBoth(qa, peer, 61000); // past the request gap (the panel asked when it opened)
  qa.clickRegion(`${HOME}.tournamentPanel.board.ask`, 'Ask again');
  tickBoth(qa, peer, 30000);
  qa.check(tboard(qa).includes('gromm-stonebreaker=1880'), `Ask again brings Gromm's score back (${tboard(qa)})`);
  qa.clickRegion(`${HOME}.tournamentBanner`, 'the tournament card (close)');
  qa.advance(300);
  // --- The week's end: four others and us; first place is shown and pays nothing (1.0).
  qa.lua1('local t = PuzzlesPeonsDB.profile.tournament; t.best = 2400; t.board.extra = { name = "Extra", score = 100, via = "guild" }; return 1');
  const gold = qa.lua1('return PuzzlesPeonsDB.profile.gold');
  qa.w.advanceServerTime(604800); peer.w.advanceServerTime(604800);
  qa.lua1('PP_NS.UI.Refresh(); return 1'); qa.advance(300);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.tournament.last.place') === 1 && qa.lua1('return PuzzlesPeonsDB.profile.gold') === gold, 'the week settles: first place, no gold paid');
  qa.check(tboard(qa) === '', 'the new week starts with an empty board');
  qa.checkIdle('home idle after the tournament');
  ctx.info.push(`#93: tournament score ${score} in ${r.moves} moves`);
});

// #93, the longest texts (for textfit): the week with the longest week line, a barred team with five offenders, a
// 28-character name on the board, a first win at grade S (four prize lines on Results), a continued run's "not scored"
// line, and the icon tile with a grade letter beside the daily and a holiday banner.
scenario('tournament93text', "RANKING TOURNAMENTS (#93), the longest texts: the longest week line, five offenders, a 28-character name, an S win's four prizes, a continued run, and the icon tile", (ctx) => {
  const qa = ctx.make({ seed: 932, playerName: 'Verylongfirstname Verylong' });
  qa.chooseStarter('peon');
  tourneyReady(qa);
  // The week whose line ("This week: A, B, then Boss") is the longest within a year, with a rule that is not "open".
  const t0 = qa.lua1('return PP_NS.UI.Data.now()');
  const best = qa.lua1(`local T = PP_NS.Tournament; local t0 = ${t0}; local bestT, bestN = t0, 0
    for i = 0, 52 do local t = t0 + i * 604800; local b = T.build(T.week(nil, t).id)
      local n = #(b.themes[1].name .. b.themes[2].name .. PP_NS.Enemies[b.boss].name)
      if n > bestN then bestT, bestN = t, n end end
    return bestT`);
  qa.w.setServerTime(best);
  toHome(qa);
  qa.clickRegion(`${HOME}.tournamentBanner`, 'the tournament card');
  qa.advance(300);
  qa.check(qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`) === true, 'the panel shows the longest week');
  const weekLine = plain(qa.lua1(`return ${HOME}.tournamentPanel.week:GetText()`));
  qa.check(!weekLine.endsWith('...'), `the longest week line keeps the boss's whole name (${weekLine})`);
  // A No healers week with five healers on the team: five offenders, two named on the line or only counted. Wave 10 took
  // One family out of the rotation; No healers has the longest rule name left. #95: searched from the week on screen, so
  // the clock only moves forward (with No healers a week in three, the first one from t0 can come before it).
  const heal = qa.lua1(`local T = PP_NS.Tournament; local t0 = PP_NS.UI.Data.now()
    for i = 0, 200 do local t = t0 + i * 604800; if T.build(T.week(nil, t).id).rule.id == "noHealers" then return t end end`);
  if (qa.check(typeof heal === 'number', 'some week is No healers')) {
    qa.lua1(`local p = PuzzlesPeonsDB.profile; local team = p.teams[p.activeTeam]
      for i, k in ipairs({ "high_inquisitor_whitemane", "celebras", "sandfury_witch_doctor", "scarlet_high_clerist", "druid_of_the_fang" }) do
        team[i] = PP_PROBE.give(k, 24, 0) end
      return 1`);
    qa.w.setServerTime(heal);
    qa.lua1('PP_NS.UI.Refresh(); return 1'); qa.advance(300);
    if (!qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`)) { qa.clickRegion(`${HOME}.tournamentBanner`, 'the card'); qa.advance(300); }
    const rule = plain(qa.lua1(`return ${HOME}.tournamentPanel.rule:GetText()`));
    qa.check(/Your team breaks it(: .+ and \d+ more| \(\d+ creatures\)\.)$/.test(rule), `the offenders named or counted, whole (${rule})`);
    qa.lua1(`local p = PuzzlesPeonsDB.profile; local team = p.teams[p.activeTeam]; for i = 1, 5 do team[i] = nil end
      team[1] = PP_PROBE.uidOf("orc_peon"); team[2] = PP_PROBE.uidOf("human_peasant"); team[3] = PP_PROBE.uidOf("gnome_tinker")
      team[4] = PP_PROBE.uidOf("forsaken_gravedigger"); return 1`);
  }
  // An open week: a 28-character name on the board, then an S win with every prize at once.
  qa.check(openWeek(qa), 'an open week');
  qa.lua1(`local T, db = PP_NS.Tournament, PuzzlesPeonsDB; local c = PP_NS.UI.Data.clock(); PP_NS.Game.settleTournament(db, c)
    local w = T.week(db, c).id
    T.hear(db.profile, w, "Abcdefghijklmn Opqrstuvwxyzab", "Abcdefghijklmn Opqrstuvwxyzab", 2350, 12, "friend", c.now)
    for i, s in ipairs({ 1500, 1600, 1700 }) do T.hear(db.profile, w, "Peer" .. i, "Peer" .. i, s, nil, "guild", c.now) end
    PP_NS.UI.Refresh(); return 1`);
  qa.advance(300);
  if (!qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`)) { qa.clickRegion(`${HOME}.tournamentBanner`, 'the card'); qa.advance(300); }
  const longRow = plain(qa.lua1(`for _, r in ipairs(${HOME}.tournamentPanel.board.rows) do if r:IsShown() and r.data and r.data.score == 2350 then return r.name:GetText() end end`));
  qa.check(longRow.startsWith('Abcdefghijklmn'), `the 28-character name is on the board (${longRow})`);
  const rowsWith = (score) => qa.lua1(`local n = 0 for _, r in ipairs(${HOME}.tournamentPanel.board.rows) do if r:IsShown() and r.data and r.data.score == ${score} then n = n + 1 end end return n`);
  // 1.0: the hide confirm for the 28-character name, and a full hidden list ("Hidden (50)" and its tooltip's cap).
  const longIdx = qa.lua1(`for i, r in ipairs(${HOME}.tournamentPanel.board.rows) do if r:IsShown() and r.data and r.data.score == 2350 then return i end end return 0`);
  qa.hoverRegion(`${HOME}.tournamentPanel.board.rows[${longIdx}]`);
  const lc = qa.centerOf(`${HOME}.tournamentPanel.board.rows[${longIdx}]`);
  qa.w.click(lc[0], lc[1], 'RightButton');
  qa.advance(300);
  const longName = qa.lua1(`return ${HOME}.tournamentPanel.board.rows[${longIdx}].data.name`);
  qa.check(qa.exact(`Hide ${longName}?`).length === 1, `the hide confirm names the 28-character player (${longName})`);
  qa.esc();
  qa.check(qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`) === true, `Esc closed the confirm only (${qa.lua1('return PP_NS.UI.current')}, ${qa.lua1(`return ${HOME}.tournamentOpen and 1 or 0`)})`);
  qa.lua1(`local T, p = PP_NS.Tournament, PuzzlesPeonsDB.profile
    for i = 1, T.HIDDEN_MAX do T.hide(p, string.format("Abcdefghijklmn Opqrstuvwxy%02d", i), string.format("Abcdefghijklmn Opqrstuvwxy%02d", i)) end
    PP_NS.UI.Refresh(); return 1`);
  qa.advance(300);
  if (!qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`)) { qa.clickRegion(`${HOME}.tournamentBanner`, 'the card'); qa.advance(300); }
  qa.check(qa.lua1(`return ${HOME}.tournamentPanel.board.hidden.label:GetText()`) === 'Hidden (50)', `Hidden (50) (${qa.lua1(`return ${HOME}.tournamentPanel.board.hidden.label:GetText()`)}, ${qa.lua1('local _, n = PP_NS.Tournament.hiddenNames(PuzzlesPeonsDB.profile); return n')}, ${qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`)})`);
  const htip = qa.tipOf(`${HOME}.tournamentPanel.board.hidden`);
  qa.check(htip.includes('and 40 more') && htip.includes('Click to show them again.'), 'the Hidden tooltip lists ten and counts the rest');
  // Past the cap Hide refuses, and says so.
  const fullIdx = qa.lua1(`for i, r in ipairs(${HOME}.tournamentPanel.board.rows) do if r:IsShown() and r.data and r.data.score == 2350 then return i end end return 0`);
  const fc = qa.centerOf(`${HOME}.tournamentPanel.board.rows[${fullIdx}]`);
  qa.w.click(fc[0], fc[1], 'RightButton');
  qa.advance(300);
  qa.mustClickText('Hide');
  qa.advance(100);
  qa.check(qa.containing('You can hide 50 players at most.').length === 1 && rowsWith(2350) === 1, 'a 51st hide is refused with a message, the row stays');
  qa.clickRegion(`${HOME}.tournamentPanel.board.hidden`, 'Hidden (50)');
  qa.advance(300);
  qa.check(qa.exact('Show hidden players?').length === 1, 'the show confirm for fifty players');
  qa.esc();
  qa.lua1('PP_NS.Tournament.unhideAll(PuzzlesPeonsDB.profile); PP_NS.UI.Refresh(); return 1');
  qa.advance(300);
  if (!qa.lua1(`return ${HOME}.tournamentPanel:IsShown()`)) { qa.clickRegion(`${HOME}.tournamentBanner`, 'the card'); qa.advance(300); }
  const win = (setup) => {
    qa.lua1(`local ns = PP_NS; assert(ns.Game.startRun(PuzzlesPeonsDB, "tournament", 9301, { now = ns.UI.Data.clock() })); ns.UI.Show("battle"); return 1`);
    qa.advance(1500);
    qa.lua1(`local ns, db = PP_NS, PuzzlesPeonsDB
      while db.run do
        db.run.stats = db.run.stats or {}
        ${setup}
        for i, e in ipairs(db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
        db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path, ns.UI.Data.clock())
      end
      ns.UI.Show("results"); return 1`);
    qa.advance(8000);
  };
  win('db.run.turn = 0; db.run.stats.bestCombo = 9; db.run.stats.totalDamage = 50000');
  qa.check(qa.lua1('return PuzzlesPeonsDB.lastResult.tournament.grade') === 'S', 'an S win');
  qa.check(qa.containing('Grades C to S: 40 Commendations and 2 Candles').length === 1, 'one line for the four prizes');
  qa.check(qa.containing('Tournament Champion this week!').length === 1, 'and one for the title');
  qa.leaveResults('Continue');
  // A continued run: not scored, and Results says so.
  win('db.run.continues = 1');
  qa.check(qa.containing('is not scored').length === 1, 'Results says a continued run is not scored');
  qa.leaveResults('Continue');
  // Winter Veil: the daily, the festival and the icon tile with the best grade.
  qa.w.setServerTime(Date.UTC(2026, 11, 20) / 1000 + 18 * 3600);
  qa.lua1(`local T, db = PP_NS.Tournament, PuzzlesPeonsDB; local c = PP_NS.UI.Data.clock(); PP_NS.Game.settleTournament(db, c)
    local t = db.profile.tournament; t.best, t.grade = 2100, "S"; PP_NS.UI.Refresh(); return 1`);
  toHome(qa);
  qa.check(qa.lua1(`return ${HOME}.eventBanner:IsShown() and ${HOME}.dailyBanner:IsShown() and ${HOME}.tournamentBanner:IsShown()`) === true, 'three banners');
  qa.check(qa.lua1(`return ${HOME}.tournamentBanner.grade:GetText()`) === 'S', 'the tile wears the grade');
  qa.checkIdle('home idle with three banners');
});

// #101: from Tournament.DRAW_FROM the rule never repeats the week before's, and a panel whose team breaks the rule offers a
// way in: "Use Team 2" when a saved team meets it, "Build a team" (opens Team) when none does. The wire from DRAW_FROM on is
// version 2: an older client's version 1 score for such a week is dropped, a version 2 one is filed.
scenario('tournament101', "TOURNAMENT RULE DRAW (#101): no rule twice in a row from week 2972, a No Fire week with an all-Fire team, Use Team 2 switches to a team that passes, Build a team opens Team, and an older client's score for the week dropped", (ctx) => {
  const qa = ctx.make({ seed: 1011, playerName: 'Alice Peon' });
  qa.chooseStarter('kobold');
  tourneyReady(qa);
  const repeats = qa.lua1(`local T, n = PP_NS.Tournament, 0
    for w = T.DRAW_FROM, T.DRAW_FROM + 103 do if T.build(w).rule.id == T.build(w - 1).rule.id then n = n + 1 end end return n`);
  qa.check(repeats === 0, `no rule repeats over two years from the cutover (${repeats})`);
  // The first No Fire week from the cutover, and never before the week on the clock (a saved week only moves forward).
  const t = qa.lua1(`local T = PP_NS.Tournament; local from = math.max(T.DRAW_FROM, T.week(nil, PP_NS.UI.Data.now()).id + 1)
    for w = from, from + 40 do if T.build(w).rule.id == "noFire" then return (w - 1) * T.WEEK + T.WEEK_OFFSET + 2 * 86400 end end`);
  qa.w.setServerTime(t);
  qa.lua1(`local p = PuzzlesPeonsDB.profile; local team = {}
    for i, k in ipairs({ "murloc_tidehunter", "orc_peon", "human_peasant", "forsaken_gravedigger" }) do team[i] = PP_PROBE.give(k, 25, 0) end
    p.teams[2] = team; PP_NS.UI.Refresh(); return 1`);
  toHome(qa);
  qa.clickRegion(`${HOME}.tournamentBanner`, 'the tournament card');
  qa.advance(300);
  const panel = `${HOME}.tournamentPanel`;
  qa.check(qa.lua1(`return ${panel}:IsShown()`) === true, 'the panel shows');
  const rule = plain(qa.lua1(`return ${panel}.rule:GetText()`));
  qa.check(/^Rule: No Fire\. Your team breaks it/.test(rule), `the all-Fire team breaks No Fire (${rule})`);
  const need = plain(qa.lua1(`return ${panel}.need:GetText()`));
  qa.check(need === 'Needs: no Fire creature, helper included.', `one line says what the rule needs (${need})`);
  qa.check(qa.lua1(`return ${panel}.fix:IsShown()`) === true && plain(qa.lua1(`return ${panel}.fix.label:GetText()`)) === 'Use Team 2', 'the button offers Team 2');
  qa.check(qa.lua1(`return ${panel}.start:IsOn()`) === false, 'Start is off');
  qa.clickRegion(`${panel}.fix`, 'Use Team 2');
  qa.advance(300);
  qa.check(qa.lua1('return PuzzlesPeonsDB.profile.activeTeam') === 2, 'Team 2 is the active team');
  qa.check(qa.lua1(`return ${panel}:IsShown() and not ${panel}.fix:IsShown() and not ${panel}.need:IsShown()`) === true, 'the row goes once the team qualifies');
  qa.check(qa.lua1(`return ${panel}.start:IsOn()`) === true, 'Start is on');
  qa.check(plain(qa.lua1(`return ${panel}.rule:GetText()`)) === 'Rule: No Fire. Your team qualifies.', 'the rule line says so');
  // A Fire helper: only the helper breaks the rule, so the button opens the helper list; no helper clears the row.
  qa.check(borrowFor(qa, 'kobold_geomancer', 20), 'borrowed a Fire helper');
  qa.lua1('PP_NS.UI.Refresh(); return 1');
  qa.advance(300);
  if (!qa.lua1(`return ${panel}:IsShown()`)) { qa.clickRegion(`${HOME}.tournamentBanner`, 'the card'); qa.advance(300); }
  qa.check(plain(qa.lua1(`return ${panel}.fix.label:GetText()`)) === 'Change helper', 'only the helper breaks it: Change helper');
  qa.clickRegion(`${panel}.fix`, 'Change helper');
  qa.advance(300);
  qa.check(qa.lua1(`return ${HOME}.helpers ~= nil and ${HOME}.helpers:IsShown()`) === true, 'Change helper opens the helper list');
  qa.lua1(`PP_NS.UI.Data.clearHelperPick(); ${HOME}:CloseHelpers(); PP_NS.UI.Refresh(); return 1`);
  qa.advance(300);
  if (!qa.lua1(`return ${panel}:IsShown()`)) { qa.clickRegion(`${HOME}.tournamentBanner`, 'the card'); qa.advance(300); }
  qa.check(qa.lua1(`return ${panel}.fix:IsShown()`) === false && qa.lua1(`return ${panel}.start:IsOn()`) === true, 'with no helper the team qualifies again');
  // No saved team passes: Build a team opens Team.
  qa.lua1('assert(PP_NS.UI.Data.switchTeam(1)); PuzzlesPeonsDB.profile.teams[2] = {}; PP_NS.UI.Refresh(); return 1');
  qa.advance(300);
  if (!qa.lua1(`return ${panel}:IsShown()`)) { qa.clickRegion(`${HOME}.tournamentBanner`, 'the card'); qa.advance(300); }
  qa.check(plain(qa.lua1(`return ${panel}.fix.label:GetText()`)) === 'Build a team', 'with no team that passes, Build a team');
  qa.clickRegion(`${panel}.fix`, 'Build a team');
  qa.advance(400);
  qa.check(qa.screen() === 'team', `Build a team opens Team (${qa.screen()})`);
  // The wire for this week: version 2. An older client's version 1 score is dropped, a version 2 one filed.
  toHome(qa);
  const P = qa.lua1(`return ${TNET}.PREFIX`);
  const week = qa.lua1(`return ${TNET}.Week()`);
  qa.check(qa.lua1(`return PP_NS.Tournament.wireVersion(${week})`) === 2, 'this week is on version 2');
  qa.lua1(`PP_NS.Game.settleTournament(PuzzlesPeonsDB, PP_NS.UI.Data.clock()); return 1`);
  const before = tdrop(qa, 'version');
  qa.w.receiveAddonMessage(P, `S:1:${week}:1900:`, 'GUILD', 'Old Client'); qa.w.advance(1100);
  qa.w.receiveAddonMessage(P, `S:2:${week}:1800:`, 'GUILD', 'New Client'); qa.w.advance(1100);
  qa.check(tdrop(qa, 'version') === before + 1, 'the older client\'s score is dropped as version');
  qa.check(tboard(qa) === 'new-client=1800:guild', `only the version 2 score is filed (${tboard(qa)})`);
  qa.checkIdle('home idle after #101');
});

// Playtest report: the battleground win jingle (sounds.victory, pvpvictoryalliancemono.ogg) sounded several times at once
// at the end of a win. The battle's Victory banner, the Results screen and each Feat toast all asked for it. Counted at
// the client call (PlaySoundFile / PlaySound), so a throttle inside ns.Sound is what is measured, not the requests.
scenario('winSound', 'THE WIN JINGLE plays once per run end through the real UI: a won run (the battle banner, the Results screen and any Feat toast), then a lost run (the defeat sound once)', (ctx) => {
  const qa = ctx.make({ seed: 9701 });
  qa.chooseStarter('kobold');
  qa.lua1(`PP_PROBE.vic, PP_PROBE.def = 0, 0
    local f = PlaySoundFile
    PlaySoundFile = function(id, ...) if id == 567408 then PP_PROBE.vic = PP_PROBE.vic + 1 elseif id == 648421 then PP_PROBE.def = PP_PROBE.def + 1 end return f(id, ...) end
    local kit = PlaySound
    PlaySound = function(id, ...) if id == SOUNDKIT.IG_QUEST_LIST_COMPLETE or id == 50111 then PP_PROBE.vicKit = (PP_PROBE.vicKit or 0) + 1 end return kit(id, ...) end
    return 1`);
  qa.check(qa.lua1('local k, id = PP_NS.Sound.Resolve("victory"); return k .. ":" .. id') === 'file:567408', 'the victory key is the PvP win jingle file');
  qa.startDungeon('elwynn');
  const r = qa.playRun({ stats: ctx.stats });
  qa.check(r.result === 'victory', `Elwynn won (${r.result})`);
  for (let t = 0; t < 30000 && qa.lua1('return PP_PROBE.screens.results.timeline:IsPlaying()'); t += 100) qa.advance(100);
  qa.advance(6000); // any Feat toast
  const vic = qa.lua1('return PP_PROBE.vic');
  ctx.info.push(`win jingles ${vic}`);
  qa.check(vic === 1, `the win jingle plays once (${vic})`);
  qa.leaveResults('Continue');
  // Ten seconds on, the next win plays it again: the guard is about one run end, not a mute.
  qa.advance(10000);
  qa.lua1('PP_PROBE.vic = 0; PP_NS.Sound.Play("victory"); return 1');
  qa.check(qa.lua1('return PP_PROBE.vic') === 1, 'a later win plays it again');
  // A loss: the defeat sound once (the battle banner and the Results screen both ask for it).
  qa.startDungeon('elwynn');
  qa.settle();
  qa.lua1('PP_PROBE.def = 0; return 1');
  fall(qa);
  qa.answerContinue('giveUp'); // the first clear paid Candles, so the offer may be up
  qa.advance(2500);
  const r2 = qa.lua1('local r = PuzzlesPeonsDB.lastResult; return r and r.result or "none"');
  qa.check(r2 === 'defeat', `the forced loss is a defeat (${r2})`);
  for (let t = 0; t < 30000 && qa.screen() === 'results' && qa.lua1('return PP_PROBE.screens.results.timeline:IsPlaying()'); t += 100) qa.advance(100);
  const def = qa.lua1('return PP_PROBE.def');
  ctx.info.push(`defeat sounds ${def}`);
  qa.check(def === 1, `the defeat sound plays once (${def})`);
});

// #99: the Next line after the chain. A finished save (every chain main stage cleared with its Cleared medal, every daily
// won once, a team of five non-evolving level-50 creatures that meet this week's tournament rule) walks the new goals in
// order: a new form from the bench, the week's first Heroic, the tournament, a Restricted medal a saved team meets (named
// when it is not the active one), the team to build, and the longest texts. Each goal is obeyed and the line moves on.
const endgameScenario = (ctx, scale) => {
  const qa = ctx.make({ seed: 9901 + (scale === 1 ? 0 : 1), uiScale: scale, anim: 'minimal', serverTime: LEDGER_T0 });
  qa.chooseStarter('kobold');
  const goal = () => qa.lua1(`local g = ${HOME}.goal; return g and (g.kind .. "|" .. tostring(g.target)) or ""`);
  const core = () => qa.lua1('return PP_NS.Game.nextGoal(PuzzlesPeonsDB, PP_NS.UI.Data.clock()).text');
  const fits = () => qa.lua1(`local t = ${HOME}.next.text; return t:GetStringHeight() <= t:GetHeight() + 1 and t:GetStringWidth() <= t:GetWidth() * 2 + 1`) === true;
  const short = () => qa.lua1('local g = PP_NS.UI.Data.nextGoal(); return g and PP_NS.HomeUI.goalShort(g) or ""');
  const hint = (want, label) => {
    qa.hoverRegion(`${HOME}.next`);
    qa.check(qa.containing(want).length > 0, `${label}: its tooltip says "${want}"`);
    qa.unhover();
  };
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, key in ipairs(PP_NS.DungeonOrder) do
      if not PP_NS.Dungeons[key].ranked then
        p.dungeons[key] = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons[key], key)
        p.medals[key] = p.medals[key] or {}; p.medals[key].cleared = true
      end
    end
    for key in pairs(PP_NS.Dungeons) do if PP_NS.Daily.isDaily(key) then p.dungeons[key] = { unlocked = true, clears = 1 } end end
    local w = PP_NS.Tournament.week(PuzzlesPeonsDB, PP_NS.UI.Data.clock())
    local rule = PP_NS.Progression.RESTRICTIONS[PP_NS.Tournament.build(w.id).rule.id]
    local keys = {}
    for key, c in pairs(PP_NS.Creatures) do
      if (c.maxLevel or 1) >= 50 and not c.evolvesTo and not c.limited and not c.retired and c.attr ~= "fire" and c.sub ~= "fire"
        and (not rule or rule({ PP_NS.Run.member({ key = key, level = 50 }) })) then keys[#keys + 1] = key end
    end
    table.sort(keys)
    local t = p.teams[p.activeTeam]
    for s = 1, 5 do
      if not t[s] then t[s] = PP_NS.Profile.recruit(p, keys[s]).uid end
      local e = p.collection[t[s]]; e.key, e.level, e.xp = keys[s], 50, 0
    end
    p.gold = 0; p.items.idol_of_awakening = nil; p.economy = nil
    return 1`);
  toHome(qa);
  qa.check(qa.lua1('return PP_NS.Goals.chainDone(PuzzlesPeonsDB.profile)') === true, 'the chain is done');

  // 1. A new form: a bench creature that can evolve, with the gold for it.
  const evo = qa.lua1(`local p = PuzzlesPeonsDB.profile; local P = PP_NS.Progression; local best
    local function gold(k) return PP_NS.Creatures[k].evolveGold or 0 end
    for key, c in pairs(PP_NS.Creatures) do
      if c.evolvesTo and not c.evolutionChoices and not c.limited and not c.retired and not c.evolveAtCap and P.evolveLevel(key) <= (c.maxLevel or 1)
        and (not best or gold(key) < gold(best) or (gold(key) == gold(best) and key < best)) then best = key end
    end
    local uid = PP_NS.Profile.recruit(p, best).uid
    p.collection[uid].level = P.evolveLevel(best)
    local item = PP_NS.Creatures[best].evolveItem; if item then p.items[item] = 1 end
    p.gold = gold(best) + 50
    return uid`);
  toHome(qa);
  qa.check(goal() === `evolve|${evo}` && nextLine(qa) === `Next: ${core()}` && /^Next: Evolve .+ into .+ for [\d,]+ gold: a new form\.$/.test(nextLine(qa)) && fits(),
    `a new form from the bench leads the line (${goal()}: ${nextLine(qa)})`);
  qa.check(/^Evolve .+: a new form\.$/.test(short()), `its short form (${short()})`);
  qa.check(qa.lua1(`return ${HOME}.next.icon:GetTexture() == PP_NS.UI.Data.icon(PuzzlesPeonsDB.profile.collection[${evo}].key)`) === true, "the line shows the creature's icon");
  hint('Click to open the Team screen with it selected.', 'new form');
  qa.clickRegion(`${HOME}.next`, 'the Next line (new form)');
  qa.advance(200);
  qa.check(qa.screen() === 'team' && qa.lua1(`return ${TEAMS}.selected`) === evo, 'its click opens Team with that creature selected');
  qa.check(qa.lua1(`return PP_NS.Game.evolve(PuzzlesPeonsDB, ${evo})`) === true, 'obeyed: it evolves');
  toHome(qa);

  // 2. The week's first Heroic.
  qa.check(goal() === 'heroic|elwynn' && nextLine(qa) === 'Next: Heroic Elwynn Forest: win it this week for 2 Candles.' && fits(),
    `with no new form to buy, the week's first Heroic (${goal()}: ${nextLine(qa)})`);
  qa.check(short() === 'Win Heroic Elwynn Forest this week.', `its short form (${short()})`);
  qa.check(qa.lua1(`return ${HOME}.next.icon:GetTexture() == PP_NS.UI.Data.dungeonIcon(PP_NS.UI.Data.dungeon("elwynn"))`) === true, "the line shows Elwynn's icon");
  hint('Click to start the Heroic run.', 'heroic');
  qa.lua1('local db = PuzzlesPeonsDB; PP_NS.Economy.earn(db, "heroic", "heroic:elwynn", PP_NS.UI.Data.clock(), { detail = "elwynn" }); return 1');
  toHome(qa);
  qa.check(goal() === 'heroic|westfall', `the Candle a win pays moves the line to the next Heroic (${nextLine(qa)})`);

  // 3. Every Heroic won this week: the tournament, whose rule the team meets.
  qa.lua1(`local db = PuzzlesPeonsDB
    for _, key in ipairs(PP_NS.DungeonOrder) do if PP_NS.Dungeons[key].heroic then PP_NS.Economy.earn(db, "heroic", "heroic:" .. key, PP_NS.UI.Data.clock(), { detail = key }) end end
    db.profile.economy.balance = 0; return 1`);
  toHome(qa);
  qa.check(goal() === 'tournament|tournament' && /^Next: Ranking Tournament: (your team fits this week's rule \(.+\)|any team may enter this week)\. Play it for a grade and Candles\.$/.test(nextLine(qa)) && fits(),
    `then the Ranking Tournament (${goal()}: ${nextLine(qa)})`);
  qa.check(short() === "Play this week's Ranking Tournament.", `its short form (${short()})`);
  hint('Click to open the Ranking Tournament.', 'tournament');
  qa.clickRegion(`${HOME}.next`, 'the Next line (tournament)');
  qa.advance(200);
  qa.check(qa.lua1(`return ${HOME}.tournamentPanel ~= nil and ${HOME}.tournamentPanel:IsShown()`) === true, 'its click opens the tournament panel');
  qa.lua1(`local p = PuzzlesPeonsDB.profile; local w = PP_NS.Tournament.week(PuzzlesPeonsDB, PP_NS.UI.Data.clock()).id
    PP_NS.Tournament.settleTo(p, w); p.tournament.best = 900; p.tournament.grade = PP_NS.Tournament.gradeFor(900).id
    -- Every medal but Elwynn's Restricted one: the rest of this walk is about that medal.
    for _, key in ipairs(PP_NS.DungeonOrder) do
      if not PP_NS.Dungeons[key].ranked then p.medals[key].swift = true; if key ~= "elwynn" then p.medals[key].restricted = true end end
    end
    ${HOME}:CloseTournament(); return 1`);
  toHome(qa);

  // 4. A Restricted medal the active team meets; then one only Team 3 meets; then none (the team to build).
  const restrictedText = qa.lua1('return PP_NS.Dungeons.elwynn.medals.restricted.text');
  qa.check(goal() === 'medal|elwynn' && nextLine(qa) === `Next: Elwynn Forest medal Restricted: ${restrictedText}.`,
    `a score this week: Elwynn's Restricted medal, which the team meets (${nextLine(qa)})`);
  qa.lua1(`local p = PuzzlesPeonsDB.profile; local t = p.teams[1]; local keys = {}
    for key, c in pairs(PP_NS.Creatures) do if c.attr == "fire" and not c.limited then keys[#keys + 1] = key end end
    table.sort(keys); PP_KEEP99 = p.collection[t[2]].key; p.collection[t[2]].key = keys[1]
    p.teams[3] = { t[1], t[3], t[4] }; return 1`);
  toHome(qa);
  qa.check(goal() === 'medal|elwynn' && nextLine(qa) === `Next: Elwynn Forest medal Restricted: ${restrictedText}. Team 3 qualifies.`,
    `a Fire creature on the active team: the line names Team 3 (${nextLine(qa)})`);
  qa.check(short() === 'Elwynn Forest medal Restricted: Team 3 qualifies.', `its short form keeps the team (${short()})`);
  qa.lua1('PuzzlesPeonsDB.profile.teams[3] = {}; return 1');
  toHome(qa);
  qa.check(goal() === 'medal|elwynn' && nextLine(qa) === 'Next: Build a team with no Fire creatures for the Restricted medal in Elwynn Forest.' && fits(),
    `no saved team qualifies: the line says what to build (${nextLine(qa)})`);
  qa.check(short() === 'Build a team for the Restricted medal in Elwynn Forest.', `its short form (${short()})`);
  hint('Click to see the medal and what it asks for.', 'build');
  qa.lua1('local p = PuzzlesPeonsDB.profile; p.collection[p.teams[1][2]].key = PP_KEEP99; PP_KEEP99 = nil; return 1');
  toHome(qa);
  qa.check(goal() === 'medal|elwynn' && /Restricted/.test(nextLine(qa)) && !/^Next: Build/.test(nextLine(qa)), `the team built, the medal is the goal again (${nextLine(qa)})`);
  qa.hoverSweep();

  // 5. The longest texts fit the line's two lines, or the line shows its short form.
  const longest = [
    ['evolve', "Evolve Nightbane Shadow Weaver into Nightbane Shadow Weaver for 12,345 gold: a new form.", `key = "kobold_geomancer", into = "kobold_candlekeeper", ready = true, target = ${evo}`],
    ['heroic', "Heroic The Searing Blade's Den: win it this week for 2 Candles.", 'target = "blackrock_depths", heroic = true'],
    ['tournament', "Ranking Tournament: your team fits this week's rule (No healers). Play it for a grade and Candles.", 'target = "tournament"'],
    ['medal', 'Build a team of 4 or fewer, helper included, for the Restricted medal in Blackrock Depths.', 'target = "blackrock_depths", medal = "restricted", build = true'],
    ['medal', `Scarlet Cathedral medal Restricted: ${restrictedText}. Team 10 qualifies.`, 'target = "scarlet_cathedral", medal = "restricted"'],
  ];
  qa.lua1('PP_END99_NG = PP_NS.Game.nextGoal; return 1');
  for (const [kind, text, fields] of longest) {
    qa.lua1(`PP_NS.Game.nextGoal = function() return { kind = "${kind}", source = "x", ${fields}, text = ${JSON.stringify(text)} } end; return 1`);
    toHome(qa);
    qa.check(fits() && nextLine(qa).startsWith('Next: '), `the longest ${kind} goal fits (${nextLine(qa)})`);
  }
  qa.lua1('PP_NS.Game.nextGoal = PP_END99_NG; PP_END99_NG = nil; return 1');
  // The short forms (the line when Home has room for one line only, as on a late save) fit one line at their longest.
  const oneLine = (text) => qa.lua1(`local t = ${HOME}.next.text; local keep = t:GetText(); t:SetText("Next: " .. ${JSON.stringify(text)})
    local w = t:GetStringWidth() <= t:GetWidth() + 1; t:SetText(keep); return w`) === true;
  for (const text of ["Replay The Searing Blade's Den: about 300 more wins.", 'Evolve Nightbane Shadow Weaver: a new form.',
    'Scarlet Cathedral medal Restricted: Team 10 qualifies.', 'Build a team for the Restricted medal in Blackrock Depths.',
    "Win Heroic The Searing Blade's Den this week.", "Play this week's Ranking Tournament.", 'Reach grade S in The Proving Grounds.']) {
    qa.check(oneLine(text), `the short form fits one line: "${text}"`);
  }

  // 6. The Heroic's click starts the Heroic run (last: it leaves Home).
  qa.lua1(`local p = PuzzlesPeonsDB.profile; p.economy.keys["heroic:blackrock_depths"] = nil
    for _, k in ipairs(PP_NS.DungeonOrder) do if p.medals[k] then p.medals[k].restricted = true end end
    return 1`);
  toHome(qa);
  qa.check(goal() === 'heroic|blackrock_depths', `the Depths' Heroic not won this week (${nextLine(qa)})`);
  qa.clickRegion(`${HOME}.next`, 'the Next line (heroic)');
  qa.advance(1500);
  qa.check(qa.screen() === 'battle' && qa.lua1('local r = PuzzlesPeonsDB.run; return r ~= nil and r.dungeon == "blackrock_depths" and r.heroic == true') === true,
    `its click starts the Heroic run (${qa.lua1('local r = PuzzlesPeonsDB.run; return r and (r.dungeon .. ":" .. tostring(r.heroic)) or "no run"')})`);
};
scenario('endgame99', "THE NEXT LINE AFTER THE CHAIN (#99): a new form from the bench, the week's Heroics, the tournament, a Restricted medal a saved team meets (named when it is not the active one) and the team to build, each obeyed in turn, the longest texts, and the clicks", (ctx) => endgameScenario(ctx, 1));
scenario('endgame99Small', 'the same at UI scale 0.64', (ctx) => endgameScenario(ctx, 0.64));

// ---- #103: an endgame defeat names its floor's mechanic. Each of the four endgame dungeons (main stage and Heroic, and the
// lead-up stages that share a mechanic floor) gets its own tip on Results when the core's cause is a general one (the HP ran
// down, poison) or a big hit that is the mechanic itself; a specific cause keeps its own tip, and a floor with no mechanic
// keeps the stock one. The longest tips, with the unused-potion line added, fit the recap panel.
scenario('recap103', "ENDGAME DEFEAT TIPS (#103): Zul'Farrak, Maraudon, the Sunken Temple and Blackrock Depths name their floor's mechanic on a defeat (main stages, Heroics and the lead-up stages that share a mechanic floor); specific causes keep their own tips", (ctx) => {
  const qa = ctx.make({ seed: 10301, anim: 'minimal' });
  qa.chooseStarter('kobold');
  qa.lua1('PP_PROBE.setLevels(50); return 1');
  const cause = (c, info = '{}') => `r.recap.cause = "${c}"; r.recap.causeInfo = ${info}`;
  const at = (dungeon, floor, floors, more = '') => `r.dungeon = "${dungeon}"; r.floor = ${floor}; r.floors = ${floors}; ${more}`;
  const big = (enemy, text) => cause('bigHit', `{ enemy = "${enemy}", text = "${text}", amount = 1500, pct = 0.6 }`);
  const CASES = [
    ["Zul'Farrak 4: the Mallet", at('zul_farrak', 4, 7), cause('attrition'), /^When Velratha falls, the Mallet rings and Gahz'rilla rises at once\./],
    ["Zul'Farrak 5: the stairs", at('zul_farrak', 5, 7), cause('attrition'), /^The trolls come down the stairs in 3 waves, 2 moves apart\. .*Bly's crew wears them down, but the kills are yours\.$/],
    ["Zul'Farrak 1: no mechanic", at('zul_farrak', 1, 7), cause('attrition'), /^Your HP ran down over the whole fight\./],
    ["Zul'Farrak Heroic 1: Scorching Sands", at('zul_farrak', 1, 7, 'r.heroic = true'), cause('attrition'), /^On Heroic a quarter fewer Heal orbs fall\./],
    ["Zul'Farrak 4: a big hit keeps its tip", at('zul_farrak', 4, 7), big("Gahz'rilla", 'Gahz Bite'), /^Gahz'rilla's Gahz Bite took 60% of your HP in one go\./],
    ['the Sacred Pool stage: the Mallet', at('zul_farrak', 3, 3, 'r.stage = "sacred_pool"'), cause('attrition'), /^When Velratha falls, the Mallet rings/],
    ['Maraudon 2: the water, Celebras ahead', at('maraudon', 2, 7), cause('attrition'), /^The water is poisoned: an orb turns to Poison after every move, and matching Poison costs HP\. Defeat Celebras to free him\./],
    ['Maraudon 4: Celebras himself', at('maraudon', 4, 7), cause('poison', '{ amount = 600, ticks = 3 }'), /Defeat Celebras to free him\. He turns the Poison to Heal and the water runs clean\./],
    ['Maraudon 6: the water is clean', at('maraudon', 6, 7), cause('attrition'), /^Your HP ran down over the whole fight\./],
    ['Maraudon Heroic 2: Foul Waters before him', at('maraudon', 2, 7, 'r.heroic = true'), cause('attrition'), /^The water is poisoned, and on Heroic it stays that way after Celebras is free\. Defeat him early/],
    ['Maraudon Heroic 6: Foul Waters after him', at('maraudon', 6, 7, 'r.heroic = true'), cause('attrition'), /^On Heroic the water stays poisoned after Celebras is free\. Match around the Poison orbs/],
    ['Foulspore Cavern: no Celebras on the stage', at('maraudon', 3, 3, 'r.stage = "foulspore_cavern"'), cause('attrition'), /costs HP\. Match around the Poison orbs and keep matching Heal\.$/],
    ['the Wicked Grotto: Celebras ends it', at('maraudon', 3, 3, 'r.stage = "wicked_grotto"'), cause('attrition'), /Defeat Celebras to free him\./],
    ['Maraudon 2: a combo shield keeps its tip', at('maraudon', 2, 7), cause('comboShield', '{ enemy = "Razorlash", turns = 3, combos = 4 }'), /^Razorlash's shield stops every move/],
    ['the Temple 1: the statues', at('sunken_temple', 1, 6), cause('attrition'), /^Light the statues in order, one match per move: Nature, then Frost, then Holy\. Atal'alarion comes with the last one/],
    ['the Statue Circle stage', at('sunken_temple', 2, 2, 'r.stage = "statue_circle"'), cause('attrition'), /^Light the statues in order/],
    ["the Temple 6: Hakkar's blood", at('sunken_temple', 6, 6), big('Avatar of Hakkar', 'Blood of Hakkar'), /^Every move without a Heal match adds a mark to Hakkar's blood\. At 3 marks .* at least once every 3 moves, even at full HP\./],
    ['the Temple Heroic 6: two marks', at('sunken_temple', 6, 6, 'r.heroic = true'), cause('attrition'), /At 2 marks he strikes on top of his attacks, so match Heal at least once every 2 moves/],
    ['the Temple 3: no mechanic', at('sunken_temple', 3, 6), cause('attrition'), /^Your HP ran down over the whole fight\./],
    ['the Depths 2: the Ring', at('blackrock_depths', 2, 5), cause('attrition'), /^The Ring of Law draws a challenger each run/],
    ['the Ring of Law stage', at('blackrock_depths', 2, 2, 'r.stage = "ring_of_law"'), cause('attrition'), /^The Ring of Law draws a challenger each run/],
    ['the Depths 2: a big hit keeps its tip', at('blackrock_depths', 2, 5), big('Gorosh the Dervish', 'Whirlwind'), /^Gorosh the Dervish's Whirlwind took 60%/],
    ['the Depths 5: Moira', at('blackrock_depths', 5, 5), big('Emperor Dagran Thaurissan', 'Ironfoe'), /^Moira steps in if Thaurissan still stands after 5 moves, and she heals him\./],
    ['the Depths Heroic 5: Moira sooner', at('blackrock_depths', 5, 5, 'r.heroic = true'), cause('attrition'), /after 3 moves/],
    ['the Depths Heroic 4: Incendius absorbs', at('blackrock_depths', 4, 5, 'r.heroic = true'), cause('absorb', '{ enemy = "Lord Incendius", attr = "fire", turns = 2, amount = 900 }'), /^Lord Incendius absorbs Fire damage/],
  ];
  for (const [where, place, why, want] of CASES) {
    showResult(qa, `${place}; ${why}`);
    const tip = tipLine(qa);
    qa.check(want.test(tip.replace(/^Tip: /, '')), `${where}: ${tip}`);
    checkResultsFit(qa, where);
  }
  // The longest tips with the unused potion's line: the water before Celebras, Hakkar's blood, the stairs, the Heroic water.
  for (const [where, place] of [['the water', at('maraudon', 2, 7)], ['the blood', at('sunken_temple', 6, 6)], ['the stairs', at('zul_farrak', 5, 7)], ['the Heroic water', at('maraudon', 2, 7, 'r.heroic = true')]]) {
    showResult(qa, `${place}; ${cause('attrition')}; r.recap.lastHit.amount = 300; r.supplies = { used = {}, returned = { "minor_healing_potion" } }`);
    const tip = tipLine(qa);
    qa.check(/Your unused Minor Healing Potion would have kept you standing\.$/.test(tip), `${where} with the potion line: ${tip}`);
    checkResultsFit(qa, `${where} with the potion line`);
  }
  // Westfall's Heroic has the same fewer-Heal-orbs rule: the endgame tip stays with the hard dungeons.
  showResult(qa, `${at('westfall', 3, 4, 'r.heroic = true')}; ${cause('attrition')}`);
  qa.check(/^Tip: Your HP ran down/.test(tipLine(qa)), `a Westfall Heroic defeat keeps the stock tip (${tipLine(qa)})`);
});

// ---- #103: first-hour polish. The festival banner waits for its event to open and reads "Pilgrim's Bounty" when narrow;
// "No helper yet" shows only before the first borrow; a Feat earned in a run waits for the Results reveal at normal speed
// and still plays after it; "Same again" on a completed contract sets the same creature again in one click, whether the
// reveal played out or was skipped.
scenario('polish103', "FIRST-HOUR POLISH (#103) through the real UI: no festival banner before its event opens and \"Pilgrim's Bounty\" in full when narrow, the helper line gone after the first borrow, a Feat alert held until the Results reveal ends at normal speed, and Same again on a completed contract", (ctx) => {
  // --- The festival banner, inside Pilgrim's Bounty (Nov 22 to 29, 2026).
  {
    const qa = ctx.make({ seed: 10311, anim: 'minimal', serverTime: evAt(2026, 11, 24) });
    qa.chooseStarter('kobold');
    const EB = `${HOME}.eventBanner`;
    const title = () => plain(qa.lua1(`return ${EB}:IsVisible() and ${EB}.title:GetText() or ""`));
    qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
      p.dungeons.elwynn = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
      p.dungeons.westfall = { unlocked = true, clears = 0 }; PP_PROBE.setLevels(8); return 1`);
    toHome(qa);
    qa.check(qa.lua1('local i = PP_NS.UI.Data.eventInfo(); return i ~= nil and i.shown and not i.open') === true, "Elwynn cleared, Westfall not: Pilgrim's Bounty is live but not open");
    qa.check(title() === '' && qa.containing('opens after').length === 0, `no locked festival banner before Westfall (${title()})`);
    qa.lua1(`local p = PuzzlesPeonsDB.profile; p.dungeons.westfall.clears = 1; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
      p.dungeons.deadmines = { unlocked = true, clears = 0 }; return 1`);
    toHome(qa);
    const t = title();
    const narrow = qa.lua1(`return ${EB}:GetWidth() < ${HOME}:GetWidth() * 0.7`) === true;
    qa.check(t.startsWith("Pilgrim's Bounty"), `Westfall cleared: the banner arrives and reads "Pilgrim's Bounty" (${t}, ${narrow ? 'narrow' : 'full width'})`);
    qa.check(narrow, 'it shares the top row with the daily (the narrow form)');
    qa.check(qa.lua1(`local f = ${EB}.title; return (f:GetStringWidth() or 0) <= f:GetWidth() + 0.5`) === true, 'the name fits the narrow banner');
    checkHomeLayout(qa, "home with the Pilgrim's Bounty banner");
  }

  // --- The helper line: there before the first borrow, gone after it.
  {
    const qa = ctx.make({ seed: 10312, anim: 'minimal' });
    qa.chooseStarter('kobold');
    qa.lua1(`local p = PuzzlesPeonsDB.profile; p.tutorial.drag = true; p.tutorial.helperHint = true
      p.dungeons.elwynn = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn"); return 1`);
    toHome(qa);
    const line = () => plain(qa.lua1(`return ${HOME}.team.helper:GetText() or ""`));
    qa.check(/^No helper yet\./.test(line()), `before any borrow the line says "No helper yet" (${line()})`);
    qa.check(qa.lua1(`local D = PP_NS.UI.Data; local l = D.helperList(); return l[1] ~= nil and (D.pickHelper(l[1].norm)) == true`) === true, 'a helper is borrowed for the next run');
    qa.check(qa.startDungeon('elwynn'), 'the run starts with it');
    qa.check(qa.lua1('local r = PuzzlesPeonsDB.run; for _, m in ipairs(r.team) do if m.borrowed then return true end end return false') === true
      && qa.lua1('return PuzzlesPeonsDB.profile.tutorial.helperBorrowed') === true, 'the run took the helper and the borrow is remembered');
    qa.lua1('PP_NS.Game.abandonRun(PuzzlesPeonsDB); PP_NS.Game.ackResult(PuzzlesPeonsDB); PP_NS.UI.Show("home"); return 1');
    toHome(qa);
    qa.check(qa.lua1('return PP_NS.UI.Data.pickedHelper() == nil') === true && line() === '', `between runs after a borrow the line stays empty (${line()})`);
    qa.check(qa.containing('No helper yet').length === 0, 'Home never says "No helper yet" again');
    qa.mustClickText('Team'); qa.advance(200);
    qa.check(qa.containing('No helper yet').length === 0, 'nor does Team');
    qa.w.reload(); qa.open(); toHome(qa);
    qa.check(qa.containing('No helper yet').length === 0, 'nor after a /reload');
  }

  // --- A Feat earned in the run, at normal animation speed: on a middle move and on the last floor.
  for (const when of ['middle', 'last']) {
    const qa = ctx.make({ seed: 10313 });
    qa.open(); qa.esc(); qa.chooseStarter('kobold');
    // Sample every frame: a Feat alert on screen while the Results reveal plays, and whether one showed at all. Candle toasts
    // are off (Settings), so the first win's Candles do not fill the reveal and hide what the Feat alert does.
    qa.lua1(`PuzzlesPeonsDB.settings.toasts = false; PP_PROBE.feat103 = { during = 0, after = 0 }; local f = CreateFrame("Frame", nil, UIParent)
      f:SetScript("OnUpdate", function()
        local s = PP_NS.Toasts.State(); local R = PP_PROBE.screens and PP_PROBE.screens.results
        if s.shown and s.current and s.current.feat then
          if PP_NS.UI.current == "results" and R and R.timeline:IsPlaying() then PP_PROBE.feat103.during = PP_PROBE.feat103.during + 1
          else PP_PROBE.feat103.after = PP_PROBE.feat103.after + 1 end
        end
      end)
      local F = PP_NS.Feats; local orig = F.observe
      F.observe = function(p, best) if PP_PROBE.forceFeat then PP_PROBE.forceFeat = nil; p.featBestCombo = 10; return true end return orig(p, best) end
      return 1`);
    if (!qa.startDungeon('elwynn')) continue;
    let forced = false;
    const r = qa.playRun({ onTurn: (moves) => {
      const fl = qa.lua1('local r = PuzzlesPeonsDB.run; return r and (r.floor .. "/" .. r.floors) or ""').split('/');
      if (!forced && ((when === 'middle' && moves === 1) || (when === 'last' && fl[0] === fl[1]))) { forced = true; qa.lua1('PP_PROBE.forceFeat = true; return 1'); }
      return null;
    } });
    qa.check(r.result === 'victory' && forced, `${when}: the tutorial run is won with a Feat on the ${when} ${when === 'last' ? 'floor' : 'move'}`);
    for (let t = 0; t < 30000 && qa.lua1(`return ${RES}.timeline:IsPlaying()`); t += 100) qa.advance(100);
    for (let t = 0; t < 12000; t += 100) qa.advance(100);
    const seen = qa.lua1('return PP_PROBE.feat103.during .. "/" .. PP_PROBE.feat103.after').split('/').map(Number);
    qa.check(qa.lua1('return PuzzlesPeonsDB.profile.feats.combo10') === true, `${when}: the Feat is earned`);
    qa.check(seen[0] === 0, `${when}: no Feat alert while the reveal plays (${seen[0]} frames)`);
    qa.check(seen[1] > 0, `${when}: the Feat alert plays after the reveal, not dropped (${seen[1]} frames)`);
  }

  // --- Same again on a completed contract: after the reveal plays out, and after it is skipped.
  {
    const qa = ctx.make({ seed: 10314, anim: 'minimal' });
    qa.chooseStarter('kobold');
    setupTeam(qa, ['kobold_geomancer', 'kobold_tunneler', 'kobold_vermin', 'kobold_laborer', 'murloc_forager'], 15,
      'p.dungeons.westfall.clears = 1; p.tutorial.helperHint = true');
    goHome(qa);
    const again = `${RES}.contract.again`;
    for (const how of ['watched', 'skipped']) {
      qa.lua1('local ok = PP_NS.Game.setContract(PuzzlesPeonsDB, "kobold_miner"); local c = PuzzlesPeonsDB.profile.contract; c.progress = c.need - 1; return 1');
      goHome(qa);
      qa.startDungeon('elwynn');
      const r = qa.playRun({ stats: ctx.stats });
      qa.check(r.result === 'victory', `${how}: Elwynn won (${r.result})`);
      if (how === 'watched') {
        for (let t = 0; t < 30000 && qa.lua1(`return ${RES}.timeline:IsPlaying()`); t += 100) qa.advance(100);
      } else {
        qa.lua1(`${RES}.timeline:Finish(); return 1`); qa.advance(50);
      }
      qa.unhover();
      qa.check(qa.lua1('return PuzzlesPeonsDB.profile.contract == nil') === true, `${how}: the contract completed and is cleared`);
      qa.check(qa.lua1(`return ${again}:IsVisible() and not ${RES}.contract.bar:IsVisible()`) === true, `${how}: Same again takes the bar's place on the completed line`);
      const tip = qa.tipOf(again);
      qa.check(/Make Kobold Miner your next contract: \d+ victories\./.test(tip) && /Owned/.test(tip), `${how}: its tooltip says what the next one gives (${tip})`);
      qa.clickRegion(again, 'Same again');
      const c = qa.lua1('local c = PuzzlesPeonsDB.profile.contract; return c and (c.key .. ":" .. c.progress .. "/" .. c.need) or "none"');
      qa.check(/^kobold_miner:0\/\d+$/.test(c), `${how}: one click makes the same creature the next contract (${c})`);
      qa.check(/^Contract set: /.test(plain(qa.lua1(`return ${RES}.contract.text:GetText()`))) && !qa.lua1(`return ${again}:IsVisible()`), `${how}: the line says so and the button goes`);
      qa.leaveResults('Continue');
      qa.check(qa.exact('Choose a contract').length === 0 && qa.lua1(`return ${HOME}.contract.bar.text:GetText()`) === `0 / ${c.split('/')[1]} victories`, `${how}: Home shows the new contract at 0`);
    }
    // A contract already set elsewhere: no Same again (it would replace that one).
    qa.lua1('local c = PuzzlesPeonsDB.profile.contract; c.progress = c.need - 1; return 1');
    qa.startDungeon('elwynn');
    qa.playRun({ stats: ctx.stats });
    qa.lua1('PP_NS.Game.setContract(PuzzlesPeonsDB, "timber_wolf"); PP_NS.UI.Show("home"); PP_NS.UI.Show("results"); return 1');
    qa.advance(200);
    qa.lua1(`${RES}.timeline:Finish(); return 1`); qa.advance(50);
    qa.check(qa.screen() === 'results' && qa.lua1(`return ${RES}.contract:IsVisible()`) === true, 'the completed line shows again');
    qa.check(qa.lua1(`return ${again}:IsVisible()`) === false, 'with a new contract already set, no Same again');
  }
});

// ---------------------------------------------------------------------------------------------------------------
// #115: in the real client the board stopped taking input after a borrowed helper's active (Living Flame, a buff).
// The emulator never reproduced it; these keep the path covered and prove the input watchdog (Battle/Watchdog.lua).
const S115 = 'PP_NS.Screens.battle._state()';
const turnOf = (qa) => qa.lua1('local r = PuzzlesPeonsDB.run or PuzzlesPeonsDB.lastResult; return r and r.turn');
// Readies slot 6 (the helper) from the saved run (state set-up), then syncs so the card says READY.
const readyHelper = (qa) => qa.lua1(`local r = PuzzlesPeonsDB.run; r.team[6].cd = 0; r.team[6].bound = 0
  PP_NS.Screens.battle._sync(false) return r.team[6].helper and 1 or 0`) === 1;
// One planned move through real mouse events; true when it reached the core (a turn passed).
function moveTakes(qa, where) {
  const t0 = turnOf(qa);
  qa.drag(qa.plan());
  const ok = qa.check(turnOf(qa) === t0 + 1, `${where}: the drag reached the core (turn ${t0} -> ${turnOf(qa)})`);
  qa.settle();
  return ok;
}
function helperRun(qa) {
  qa.chooseStarter('kobold');
  setupTeam(qa, ['kobold_vermin', 'murloc_forager', 'murloc_oracle', 'kobold_tunneler', 'murloc_tidehunter'], 12);
  borrowFor(qa, 'fire_elemental', 12, 'Fenna Coalbrook');
  qa.startDungeon('westfall');
  qa.settle();
  qa.check(/^6:.*,fire_elemental\*$/.test(teamShape(qa)), `the run has the borrowed Fire Elemental in slot 6 (${teamShape(qa)})`);
}

scenario('helperactive115', "#115: a borrowed helper's active (Living Flame) after a move, then a real drag; and a press on the board while the active still plays", (ctx) => {
  const qa = ctx.make({ seed: 115 });
  helperRun(qa);
  for (let round = 1; round <= 3 && qa.runExists(); round++) {
    moveTakes(qa, `round ${round}, the move before the active`);
    if (!qa.runExists()) break;
    qa.check(readyHelper(qa), `round ${round}: slot 6 is the borrowed helper`);
    const used = qa.lua1('return PP_PROBE.actives');
    qa.clickRegion(`${S115}.cards[6]`, 'the helper card');
    qa.check(qa.lua1('return PP_PROBE.actives') === used + 1, `round ${round}: the click used Living Flame`);
    ctx.stats.actives.add('living_flame');
    if (round === 2) {
      // The race: the next press lands on the board while the active still plays (it skips, and the same press drags).
      qa.advance(120);
      qa.check(qa.lua1(`return ${S115}.busy`) === true, 'round 2: the active is still playing when the board is pressed');
    } else {
      qa.settle();
      qa.check(qa.lua1(`local S = ${S115}; return not S.busy and S.view.inputEnabled and not S.skip:IsShown()`) === true,
        `round ${round}: idle after the active (busy off, input on, no skip catcher)`);
    }
    if (!moveTakes(qa, `round ${round}, the move after the active`)) break;
  }
  const w115 = qa.lua1('local w = PuzzlesPeonsDB.inputWatch; if not w then return "none" end local l = w.last; return w.count .. " " .. l.what .. " | " .. l.state .. " | " .. l.action .. " | " .. l.events .. " | " .. tostring(l.focus)');
  qa.check(w115 === 'none', `the input watchdog never had to step in (${w115})`);
  if (qa.runExists()) qa.checkIdle('battle idle after the helper actives');
});

// Fault injection: each stuck state the real client might reach, set from Lua, then real presses on the board.
scenario('watchdog115', '#115: the input watchdog recovers each stuck board state (set up from Lua) and records which one it was', (ctx) => {
  const qa = ctx.make({ seed: 1150 });
  helperRun(qa);
  const pressAt = (cell) => { const [x, y] = qa.cellCenter(qa.boardRect(), cell); qa.w.mouseMove(x, y); qa.w.mouseDown(x, y); qa.advance(16); return [x, y]; };
  const record = () => qa.lua1('local w = PuzzlesPeonsDB.inputWatch; return w and w.last and w.last.what or "none"');
  const clear = () => qa.lua1('PuzzlesPeonsDB.inputWatch = nil return 1');
  const dragging = () => qa.lua1(`return ${S115}.view:IsDragging()`) === true;
  const release = (xy) => { qa.w.mouseUp(xy[0], xy[1]); qa.advance(50); qa.settle(); };
  // A press that should pick up an orb at once (the watchdog recovers inside the same press).
  const sameP = (what, setup) => {
    if (!qa.runExists()) return;
    qa.lua1(setup + ' return 1');
    const xy = pressAt(qa.plan()[0]);
    qa.check(dragging(), `${what}: the same press picks up an orb`);
    qa.check(record().startsWith('refused:'), `${what}: recorded (${record()})`);
    release(xy);
    clear();
    moveTakes(qa, `${what}: then a move`);
  };
  sameP('input off', `local S = ${S115}; S.view:SetInputEnabled(false)`);
  sameP('busy with nothing playing', `local S = ${S115}; S.busy = true; S.skip:Show(); S.view:SetInputEnabled(false)`);
  sameP('sequencer stuck finishing', `local S = ${S115}; S.busy = true; S.seq.running = true; S.seq.finishing = true; S.view:SetInputEnabled(false)`);
  sameP('resolving while asleep', `local v = ${S115}.view; v.resolving = true; v:_at(60, function() end); v.awake = false; v.frame:SetScript("OnUpdate", nil)`);
  // A drag whose release never arrived and whose OnUpdate stopped: the next press takes over.
  if (qa.runExists()) {
    const xy = pressAt(qa.plan()[0]);
    qa.check(dragging(), 'stale drag: a drag starts');
    qa.lua1(`local v = ${S115}.view; v.frame:SetScript("OnUpdate", nil); v.awake = false return 1`);
    // The button comes up where the board never hears it (no OnMouseUp).
    qa.w.buttonsDown.delete('LeftButton'); qa.w.mouseDownFrames.delete('LeftButton');
    qa.check(dragging(), 'stale drag: the view still thinks it drags');
    pressAt(qa.plan()[0]);
    qa.check(dragging() && record() === 'refused:dragging', `stale drag: the next press recovers and drags (${record()})`);
    release(xy); clear();
    moveTakes(qa, 'stale drag: then a move');
  }
  // Timed: busy left on with nothing playing and no press at all is put back after about 2 s.
  if (qa.runExists()) {
    qa.lua1(`local S = ${S115}; S.busy = true; S.skip:Show(); S.view:SetInputEnabled(false); PP_NS.BattleUI.watchWake() return 1`);
    qa.advance(1500);
    qa.check(qa.lua1(`return ${S115}.busy`) === true && record() === 'none', 'busy timer: nothing happens before 2 s');
    qa.advance(1000);
    qa.check(qa.lua1(`local S = ${S115}; return not S.busy and S.view.inputEnabled and not S.skip:IsShown()`) === true && record() === 'busy',
      `busy timer: put back after 2 s (${record()})`);
    const st = qa.lua1('local w = PuzzlesPeonsDB.inputWatch; return w and w.last.state or ""');
    qa.check(/busy=1/.test(st) && /in=0/.test(st), `busy timer: the record keeps the state it found (${st})`);
    clear();
    moveTakes(qa, 'busy timer: then a move');
  }
  // A mouse-enabled frame of the addon's, invisible, over the board: two presses that never reach it are recorded.
  if (qa.runExists()) {
    qa.lua1(`local S = ${S115}; local f = CreateFrame("Frame", nil, S.inner); f:SetAllPoints(S.view.frame)
      f:SetFrameLevel(S.view.frame:GetFrameLevel() + 60); f:EnableMouse(true); PP_OVERLAY = f return 1`);
    const cell = qa.plan()[0];
    for (let k = 0; k < 2; k++) { const xy = pressAt(cell); qa.advance(300); qa.w.mouseUp(xy[0], xy[1]); qa.advance(100); }
    const focus = qa.lua1('local w = PuzzlesPeonsDB.inputWatch; return w and w.last.focus or ""') || '';
    qa.check(record() === 'noPress', `overlay: two presses the board never got are recorded (${record()})`);
    qa.check(/^Frame 3\d\dx3\d\d$/.test(focus), `overlay: the record names the frame that took them (${focus})`);
    qa.lua1('PP_OVERLAY:Hide() PP_OVERLAY = nil return 1');
    clear();
    moveTakes(qa, 'overlay gone: then a move');
  }
  // The screen's hiding flag left on while the window shows, with no press: put back after about 2 s. (A move clears a
  // stale flag as it starts, so the timer is for a board left alone; scenario hiding115 covers the rest.)
  if (qa.runExists()) {
    qa.lua1(`${S115}.hiding = true; PP_NS.BattleUI.watchWake() return 1`);
    qa.advance(1500);
    qa.check(qa.lua1(`return ${S115}.hiding`) === true && record() === 'none', 'hiding stuck: nothing happens before 2 s');
    qa.advance(1000);
    qa.check(record() === 'hiding' && qa.lua1(`local S = ${S115}; return not S.hiding and not S.busy and S.view.inputEnabled`) === true,
      `hiding stuck: recorded and put back (${record()})`);
    qa.settle(); clear();
    moveTakes(qa, 'hiding stuck: then a move');
  }
  // The client says the button is up while the board is pressed: every pickup drops at once. After two, the view
  // trusts OnMouseUp alone and the third press drags.
  if (qa.runExists()) {
    const cell = qa.plan()[0];
    for (let k = 0; k < 2; k++) {
      const xy = pressAt(cell); qa.w.buttonsDown.delete('LeftButton'); qa.advance(100);
      qa.check(!dragging(), `fallback ${k + 1}: the pickup dropped at once`);
      qa.w.mouseUp(xy[0], xy[1]); qa.advance(100);
    }
    qa.check(record() === 'fallback' && qa.lua1(`return ${S115}.view.noFallback`) === true, `fallback: two drops recorded, the fallback off (${record()})`);
    clear();
    const t0 = turnOf(qa);
    const path = qa.plan();
    const [x0, y0] = qa.cellCenter(qa.boardRect(), path[0]);
    qa.w.mouseMove(x0, y0); qa.w.mouseDown(x0, y0); qa.w.buttonsDown.delete('LeftButton'); qa.advance(100);
    let [x, y] = [x0, y0];
    for (const c of path.slice(1)) { [x, y] = qa.cellCenter(qa.boardRect(), c); qa.w.mouseMove(x, y); qa.advance(40); }
    qa.w.mouseUp(x, y); qa.advance(50);
    qa.check(turnOf(qa) === t0 + 1, `fallback off: a drag with the button reported up still makes a move (turn ${t0} -> ${turnOf(qa)})`);
    qa.settle();
    qa.lua1(`${S115}.view.noFallback = nil return 1`);
    clear();
  }
  // The record has the last log's event types and the action, and /pp check prints it.
  if (qa.runExists()) {
    qa.check(readyHelper(qa), 'record: slot 6 is the helper');
    qa.clickRegion(`${S115}.cards[6]`, 'the helper card');
    qa.settle();
    qa.lua1(`${S115}.view:SetInputEnabled(false) return 1`);
    const xy = pressAt(qa.plan()[0]);
    release(xy);
    const rec = qa.lua1('local w = PuzzlesPeonsDB.inputWatch; local l = w.last; return l.what .. "|" .. l.action .. "|" .. l.events .. "|" .. tostring(w.count) .. "|" .. tostring(l.at ~= nil)');
    qa.check(/^refused:input\|active 6 helper\|active(,|\|)/.test(rec) && /\|1\|true$/.test(rec), `record: what, the helper's active and its events, the count and the time (${rec})`);
    const chat0 = qa.w.getChat().length;
    qa.w.runSlash('/pp check');
    for (let t = 0; t < 90000 && !qa.lua1('return PuzzlesPeonsDB.selfCheck and PuzzlesPeonsDB.selfCheck.done == true'); t += 250) qa.advance(250);
    const lines = qa.w.getChat().slice(chat0).map((c) => c.text).filter((l) => /board input/.test(l));
    qa.check(lines.length === 1 && /restored 1 time\(s\), last refused:input after active/.test(lines[0]), `/pp check prints the record (${lines.join(' / ')})`);
    clear();
  }
  qa.check(qa.lua1('return PuzzlesPeonsDB.inputWatch == nil') === true, 'no record left behind');
  if (qa.runExists()) qa.checkIdle('battle idle after the watchdog checks (its ticker sleeps)');
});

// #115, the client's record (2026-11-28): "hiding" after a floor-clearing move, with the window up. The battle frame's own
// OnHide sets the screen's hiding flag and only Battle.show clears it, so a hide and show of the frame (or a parent) that
// does not go through the shell left it on, and the next move's presentation never synced: a dead board until the
// watchdog's 2 s. Which client path does that is not known (every shell path is clean here, in any OnShow/OnHide order),
// so these set it up directly: the flag is cleared as soon as it is found, each with its own record and the trail of
// shows and hides that led there.
scenario('hiding115', "#115: a hide and show of the battle frame that skips the shell, mid-move and idle, an OnHide that comes while the frame shows, and a stale flag at the next move: each is cleared at once, recorded with its trail, and the next move ends idle with no watchdog", (ctx) => {
  const qa = ctx.make({ seed: 1151 });
  helperRun(qa);
  const rec = () => qa.lua1('local w = PuzzlesPeonsDB.inputWatch; return w and w.last and w.last.what or "none"');
  const trail = () => qa.lua1('local w = PuzzlesPeonsDB.inputWatch; return w and w.last and w.last.trail or ""') || '';
  const clear = () => qa.lua1('PuzzlesPeonsDB.inputWatch = nil return 1');
  const flag = () => qa.lua1(`local S = ${S115}; return (S.hiding and "H" or "-") .. (S.frame:IsVisible() and "V" or "-")`);
  // The next move plays through and ends idle well inside the watchdog's 2 s grace after its presentation.
  const moveEndsIdle = (what) => {
    const t0 = turnOf(qa);
    qa.drag(qa.plan());
    qa.check(turnOf(qa) === t0 + 1, `${what}: the next move reaches the core`);
    const waited = qa.settle();
    qa.check(waited < 15000 && qa.lua1(`local S = ${S115}; return not S.hiding and not S.busy and S.view.inputEnabled`) === true,
      `${what}: the next move ends idle (${flag()}, ${waited} ms)`);
    qa.check(rec() === 'none', `${what}: the watchdog never stepped in (${rec()})`);
  };
  const bounces = {
    'the battle frame': `local f = ${S115}.frame; f:Hide(); f:Show()`,
    'its parent': `local p = ${S115}.frame:GetParent(); p:Hide(); p:Show()`,
  };
  for (const [where, lua] of Object.entries(bounces)) {
    for (const when of ['mid-move', 'idle']) {
      if (!qa.runExists()) break;
      const what = `${where} hidden and shown ${when}`;
      if (when === 'mid-move') { qa.drag(qa.plan()); qa.advance(150); qa.check(qa.lua1(`return ${S115}.busy`) === true, `${what}: a move is playing`); }
      qa.lua1(lua + ' return 1');
      qa.advance(50);
      qa.check(flag() === '-V', `${what}: the flag is off a frame later (${flag()})`);
      qa.check(rec() === 'hiding:shown', `${what}: recorded as hiding:shown (${rec()})`);
      const t = trail();
      qa.check(/onHide/.test(t) && /onShow/.test(t) && /heal/.test(t), `${what}: the record's trail has the OnHide, the OnShow and the heal (${t})`);
      qa.settle(); clear();
      moveEndsIdle(what);
    }
  }
  // An OnHide that arrives while the frame shows (a late one, after the show that should have followed it): ignored.
  if (qa.runExists()) {
    qa.lua1(`local f = ${S115}.frame; f:GetScript("OnHide")(f) return 1`);
    qa.check(flag() === '-V' && rec() === 'staleOnHide', `a late OnHide: no flag, recorded as staleOnHide (${flag()}, ${rec()})`);
    clear();
    moveEndsIdle('a late OnHide');
  }
  // The flag on with no show or hide at all: the next move clears it as it starts.
  if (qa.runExists()) {
    qa.lua1(`${S115}.hiding = true return 1`);
    const t0 = turnOf(qa);
    qa.drag(qa.plan());
    qa.check(turnOf(qa) === t0 + 1 && rec() === 'hiding:present', `a stale flag at a move: the move clears it and is recorded (${rec()})`);
    const waited = qa.settle();
    qa.check(waited < 15000 && qa.lua1(`local S = ${S115}; return not S.hiding and not S.busy and S.view.inputEnabled`) === true,
      `a stale flag at a move: the move ends idle (${flag()}, ${waited} ms)`);
    clear();
    moveEndsIdle('after a stale flag');
  }
  // The ordinary ways out and back in leave no record: Esc and reopen, a screen switch, a close mid-drag that commits.
  if (qa.runExists()) {
    qa.drag(qa.plan()); qa.advance(150);
    escOut(qa); qa.open(); qa.settle();
    qa.lua1('PP_NS.UI.Show("team") return 1'); qa.advance(100);
    qa.lua1('PP_NS.UI.Show("battle") return 1'); qa.settle();
    const path = qa.plan();
    qa.drag(path, { stopAfter: Math.min(2, path.length - 1) });
    escOut(qa); qa.open(); qa.settle();
    qa.check(rec() === 'none' && flag() === '-V', `ordinary closes and screen switches leave no record (${rec()}, ${flag()})`);
    qa.w.mouseUp(2, 2); qa.advance(50); qa.settle();
    if (qa.runExists()) moveEndsIdle('after the ordinary closes');
  }
  qa.check(qa.lua1('return PuzzlesPeonsDB.inputWatch == nil') === true, 'no record left behind');
});

// 1.0 (#123): Esc closes one layer at a time. A panel over a screen registers with MainFrame's overlay stack; while one is up
// the window's UISpecialFrames entry is swapped for the invisible PuzzlesPeonsOverlayCatcher, and no frame ever takes the
// keyboard. Every Esc here is a real key press through the emulated CloseSpecialWindows.
// escState: shown|depth|which entry is listed (1 = the window's, 10 = the catcher's)|catcher shown
const escState = (qa) => qa.lua1(`local n = 0 for _, v in ipairs(UISpecialFrames) do if v == "PuzzlesPeonsFrame" then n = n + 1 elseif v == "PuzzlesPeonsOverlayCatcher" then n = n + 10 end end
  return string.format("%s|%d|%d|%s", tostring(PuzzlesPeonsFrame:IsShown()), PP_NS.UI.OverlayDepth(), n, tostring(PuzzlesPeonsOverlayCatcher:IsShown()))`);
const escExpect = (qa, depth, what) => {
  const want = depth > 0 ? `true|${depth}|10|true` : 'true|0|1|false';
  const got = escState(qa);
  qa.check(got === want, `${what}: window up, ${depth} panel(s) for Esc, ${depth > 0 ? 'the catcher' : "the window's own entry"} listed (${got}, want ${want})`);
};
const noKeyboard = (qa, what) => {
  const n = qa.w.frames.filter((f) => f.keyboardEnabled && f.isVisible()).length;
  qa.check(n === 0, `${what}: no visible frame takes the keyboard (${n})`);
};
const releaseRow = (qa) => qa.lua1(`local p = ${TEAMS}.releasePanel
  for i, c in ipairs(p.list.cells or {}) do if c:IsShown() and c.item and not c.item.head and not c.item.reason and c.action:IsShown() then return i end end return 0`);

function escLayers(ctx, combat) {
  const qa = ctx.make({ seed: 1230 });
  qa.chooseStarter('peon');
  openFeatures(qa);
  qa.lua1(`PuzzlesPeonsDB.profile.tutorial.drag = true; PuzzlesPeonsDB.profile.tutorial.helperHint = true
    PP_PROBE.give("footman", 1); PP_PROBE.give("footman", 1); return 1`);
  if (combat) {
    qa.lua1('PuzzlesPeonsDB.settings.combat = "stay"; return 1');
    qa.w.setCombat(true); qa.advance(100);
    qa.check(qa.shown() === true, 'combat with "Stay open": the window stays up');
  }
  const tag = combat ? 'in combat' : 'out of combat';
  toHome(qa);
  escExpect(qa, 0, `Home, nothing open (${tag})`);
  noKeyboard(qa, `Home (${tag})`);

  // Home: the helper panel, then Friends with its name box focused. Esc: the box lets go, Friends, the panel, the window.
  qa.clickRegion(`${HOME}.team.cards[6]`, 'the slot-6 card');
  qa.check(qa.lua1(`return ${HOME}.helpers ~= nil and ${HOME}.helpers:IsShown()`) === true, 'the helper panel opens');
  escExpect(qa, 1, `helper panel (${tag})`);
  qa.clickRegion(`${HOME}.helpers.friends`, 'Friends');
  const friends = `${HOME}.helpers.friendsPanel`;
  qa.check(qa.lua1(`return ${friends} ~= nil and ${friends}:IsShown()`) === true, 'Friends opens over the helper panel');
  escExpect(qa, 2, `Friends over the helper panel (${tag})`);
  qa.lua1(`${friends}.input:SetFocus(); return 1`);
  qa.esc();
  qa.check(qa.lua1(`return ${friends}:IsShown() and not ${friends}.input:HasFocus()`) === true, 'Esc in the name box only lets go of the box');
  qa.esc();
  qa.check(qa.lua1(`return not ${friends}:IsShown() and ${HOME}.helpers:IsShown()`) === true, 'Esc closes Friends; the helper list is back');
  escExpect(qa, 1, `after Esc on Friends (${tag})`);
  qa.esc();
  qa.check(qa.lua1(`return not ${HOME}.helpers:IsShown()`) === true, 'Esc closes the helper panel');
  escExpect(qa, 0, `after Esc on the helper panel (${tag})`);
  noKeyboard(qa, `after the helper panels (${tag})`);

  // Team: the Release panel, then its Confirm. Esc cancels the Confirm (nothing released), closes Release, then the window.
  qa.mustClickText('Team'); qa.advance(300);
  const owned = () => qa.lua1('local n = 0 for _ in pairs(PuzzlesPeonsDB.profile.collection) do n = n + 1 end return n');
  const before = owned();
  qa.clickRegion(`${TEAMS}.releaseButton`, 'Release');
  qa.check(qa.lua1(`return ${TEAMS}.releasePanel:IsShown()`) === true, 'the Release panel opens');
  escExpect(qa, 1, `Release panel (${tag})`);
  const row = releaseRow(qa);
  if (qa.check(row > 0, `a spare copy is listed for release (row ${row})`)) {
    qa.clickRegion(`${TEAMS}.releasePanel.list.cells[${row}].action`, 'release a spare');
    qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === true, 'the Confirm opens over Release');
    escExpect(qa, 2, `Confirm over Release (${tag})`);
    noKeyboard(qa, `Confirm over Release (${tag})`);
    qa.esc();
    qa.check(qa.lua1('return PP_NS.Widgets.ConfirmShown()') === false && qa.lua1(`return ${TEAMS}.releasePanel:IsShown()`) === true,
      'Esc closes the Confirm only; Release stays');
    qa.check(owned() === before, `Esc on the Confirm cancels: nothing released (${owned()} creatures, was ${before})`);
    escExpect(qa, 1, `after Esc on the Confirm (${tag})`);
  }
  qa.esc();
  qa.check(qa.lua1(`return not ${TEAMS}.releasePanel:IsShown()`) === true && qa.screen() === 'team', 'Esc closes Release; Team stays');
  escExpect(qa, 0, `after Esc on Release (${tag})`);

  // A panel left open while the window closes: the window's entry comes back; on reopen the panel is on the stack again.
  qa.clickRegion(`${TEAMS}.releaseButton`, 'Release');
  qa.clickRegion('PuzzlesPeonsFrame.closeButton', 'the X');
  qa.check(qa.shown() === false, 'the X closes the window over an open panel');
  qa.check(escState(qa) === 'false|0|1|false', `closed: no catcher, the window's own entry (${escState(qa)})`);
  qa.open();
  const back = qa.lua1(`return ${TEAMS}.releasePanel:IsVisible()`) === true;
  escExpect(qa, back ? 1 : 0, `reopened (${back ? 'Release still up' : 'Release closed with the window'}, ${tag})`);
  if (back) qa.esc();

  // Nothing open: Esc closes the window, as before.
  qa.esc();
  qa.check(qa.shown() === false, 'Esc with no panel up closes the window');
  qa.check(escState(qa) === 'false|0|1|false', `the window's own entry is listed again (${escState(qa)})`);
  noKeyboard(qa, `closed (${tag})`);
  if (combat) {
    qa.w.setCombat(false); qa.advance(200);
    return;
  }
  // Combat with "Hide the window" while a panel is up: the window hides, the catcher with it; reopened after combat, Esc
  // still closes one layer at a time.
  qa.open(); qa.advance(200);
  if (qa.screen() !== 'team') { qa.mustClickText('Team'); qa.advance(300); }
  if (!qa.lua1(`return ${TEAMS}.releasePanel:IsShown()`)) qa.clickRegion(`${TEAMS}.releaseButton`, 'Release');
  escExpect(qa, 1, 'Release before combat');
  qa.w.setCombat(true); qa.advance(100);
  qa.check(escState(qa) === 'false|0|1|false', `hidden by combat: no catcher, the window's entry back (${escState(qa)})`);
  qa.w.setCombat(false); qa.advance(200);
  qa.open(); qa.advance(200);
  const open = qa.lua1(`return ${TEAMS}.releasePanel:IsVisible()`) === true;
  escExpect(qa, open ? 1 : 0, 'reopened after combat');
  if (open) { qa.esc(); escExpect(qa, 0, 'Esc closes the panel after combat'); }
  qa.esc();
  qa.check(qa.shown() === false, 'then Esc closes the window');
}

scenario('escLayers', 'ESC ONE LAYER AT A TIME (#123): Friends over the helper panel (Esc in its name box first), a Confirm over Release (Esc cancels it), the X and a combat hide with a panel open, then Esc closing the window when nothing is up; no frame takes the keyboard', (ctx) => escLayers(ctx, false));
scenario('escCombat', 'ESC IN COMBAT WITH "STAY OPEN" (#123): the same layers with the window up in combat, never a keyboard frame', (ctx) => escLayers(ctx, true));

// 1.0 (#123): the title bar's "?" and Settings' How to play and Report a problem. Until #119 and #121 land, the "?" is hidden
// and the two buttons are greyed with a reason; with stand-ins for whatever is missing, each one calls its target.
scenario('helpButtons', 'HELP AND REPORT BUTTONS (#123): hidden or greyed while the Help screen and the report do not exist, then wired to UI.Show("help") and ns.ReportUI.Show(); Menu, "?" and X in order in battle; never a "?" on the starter or Results screens', (ctx) => {
  const qa = ctx.make({ seed: 1231 });
  qa.chooseStarter('peon');
  openFeatures(qa);
  const S = 'PP_PROBE.screens.settings';
  const real = qa.lua1('return PP_NS.Screens.help ~= nil and type(PP_NS.Screens.help.create) == "function"') === true;
  const realReport = qa.lua1('return PP_NS.ReportUI ~= nil and type(PP_NS.ReportUI.Show) == "function"') === true;
  qa.mustClickText('Settings'); qa.advance(300);
  if (!real) {
    qa.check(qa.lua1('return PuzzlesPeonsFrame.helpButton:IsShown()') === false, 'no "?" while How to play does not exist');
    qa.check(qa.lua1(`return ${S}.howTo:IsOn()`) === false, 'How to play is greyed out while its screen does not exist');
    const tip = plain(qa.tipOf(`${S}.howTo`));
    qa.check(/not in this version yet/.test(tip), `and says why (${tip})`);
  }
  if (!realReport) {
    qa.check(qa.lua1(`return ${S}.report:IsOn()`) === false, 'Report a problem is greyed out while the report does not exist');
    const tip = plain(qa.tipOf(`${S}.report`));
    qa.check(/not in this version yet/.test(tip), `and says why (${tip})`);
  }
  qa.unhover();
  // Stand-ins (only for what is missing): a Help screen with a create, and a report that counts its calls.
  qa.lua1(`if not (PP_NS.Screens.help and PP_NS.Screens.help.create) then
      PP_NS.Screens.help = { create = function(parent) local f = CreateFrame("Frame", nil, parent); f:SetAllPoints(parent); return f end }
    end
    PP_NS.ReportUI = PP_NS.ReportUI or {}
    local show = PP_NS.ReportUI.Show
    PP_NS.ReportUI.Show = function(...) PP_REPORTED = (rawget(_G, "PP_REPORTED") or 0) + 1 if show then return show(...) end end
    PP_NS.UI.Show("settings"); return 1`);
  qa.advance(200);
  qa.check(qa.lua1(`return ${S}.howTo:IsOn() and ${S}.report:IsOn()`) === true, 'both buttons come on once their screens exist');
  qa.check(qa.lua1('return PuzzlesPeonsFrame.helpButton:IsShown()') === true, 'the "?" shows once How to play exists');
  qa.clickRegion(`${S}.report`, 'Report a problem');
  qa.check(qa.lua1('return rawget(_G, "PP_REPORTED")') === 1, 'Report a problem calls ns.ReportUI.Show()');
  qa.lua1('local R = PP_NS.ReportUI; if R.Hide then R.Hide() elseif R.Close then R.Close() end PP_NS.UI.Show("settings"); return 1');
  qa.advance(200);
  qa.clickRegion(`${S}.howTo`, 'How to play');
  qa.check(qa.screen() === 'help', `How to play opens the Help screen (${qa.screen()})`);
  qa.lua1('PP_NS.UI.Show("home"); return 1');
  qa.advance(200);
  qa.clickRegion('PuzzlesPeonsFrame.helpButton', 'the "?"');
  qa.check(qa.screen() === 'help', `the "?" opens the Help screen (${qa.screen()})`);
  // 1.0: the "?" closes the panels on the Esc stack first (here the report), so Help is never under them.
  qa.lua1('PP_NS.UI.Show("home"); PP_NS.ReportUI.Show(); return 1');
  qa.advance(300);
  qa.clickRegion('PuzzlesPeonsFrame.helpButton', 'the "?" over the report');
  qa.check(qa.screen() === 'help' && qa.lua1('return PP_NS.ReportUI.IsShown()') === false && qa.lua1('return PP_NS.UI.OverlayDepth()') === 0,
    `the "?" over the report closes it and opens Help on top (${qa.screen()}, depth ${qa.lua1('return PP_NS.UI.OverlayDepth()')})`);
  // A new player on the starter screen, with How to play in place: still no "?" (Help's nav strip would lead past the choice).
  const fresh = new QA('helpButtons-starter', { seed: 1232 });
  fresh.open();
  fresh.lua1(`if not (PP_NS.Screens.help and PP_NS.Screens.help.create) then
      PP_NS.Screens.help = { create = function(parent) local f = CreateFrame("Frame", nil, parent); f:SetAllPoints(parent); return f end }
    end PP_NS.UI.Show("starter"); return 1`);
  fresh.advance(200);
  qa.check(fresh.screen() === 'starter' && fresh.lua1('return PuzzlesPeonsFrame.helpButton:IsShown()') === false, `no "?" on the starter screen (${fresh.screen()})`);
  // In battle the "?" sits between Menu and the X, clear of the Candles; on Results it is hidden.
  toHome(qa);
  if (!qa.startDungeon('elwynn')) return;
  qa.check(qa.lua1('return PuzzlesPeonsFrame.helpButton:IsShown() and PuzzlesPeonsFrame.menuButton:IsShown()') === true, 'battle: Menu and the "?" both show');
  const order = qa.lua1(`local F = PuzzlesPeonsFrame; local m, h, x = F.menuButton, F.helpButton, F.closeButton
    local c = F.candles; local cr = c:IsShown() and c:GetRight() or 0
    local ok = m:GetRight() <= h:GetLeft() and h:GetRight() <= x:GetLeft() and cr <= m:GetLeft()
    return ok and "ok" or string.format("candles %d, menu %d-%d, ? %d-%d, X %d", cr, m:GetLeft(), m:GetRight(), h:GetLeft(), h:GetRight(), x:GetLeft())`);
  qa.check(order === 'ok', `battle title bar: Candles, Menu, "?", X with no overlap (${order})`);
  qa.lua1('PuzzlesPeonsDB.run.earned.xp = 100; PP_NS.UI.Data.game("abandonRun"); PP_NS.UI.Show("results"); return 1');
  qa.advance(300);
  if (qa.check(qa.screen() === 'results', `the abandoned run shows Results (${qa.screen()})`)) {
    qa.check(qa.lua1('return PuzzlesPeonsFrame.helpButton:IsShown()') === false, 'no "?" on Results');
  }
});

// Every registered panel: opened (from Lua, as its own button does), then one real Esc closes it and leaves the window up.
scenario('escPanels', "ESC ON EVERY PANEL (#123): the Ledger, Supplies, the contract picker, a stage list, the daily, the holiday and the tournament panels, Upgrades, Tomes (Esc goes back to Upgrades), latents, assists and Release each close on one Esc with the window still up; a parent hide is not an Esc", (ctx) => {
  // Hallow's End is on, so the daily, holiday and tournament banners all show (tourneyReady clears up to Shadowfang Keep).
  const qa = ctx.make({ seed: 1233, serverTime: evAt(2026, 10, 20) });
  qa.chooseStarter('peon');
  openFeatures(qa);
  tourneyReady(qa, 10);
  const uid = qa.lua1(`local p = PuzzlesPeonsDB.profile; p.gold = 50000
    for _, k in ipairs({ "tomes", "supplies", "contracts", "tournament", "events", "zones" }) do p.tutorial["open_" .. k] = true; p.tutorial["hint_" .. k] = true; p.tutorial["seen_" .. k] = true end
    p.items.tome_minor = 3
    return PP_PROBE.give("footman", 5)`);
  toHome(qa);
  const tryPanel = (what, open, shownExpr, after = null) => {
    const ok = qa.lua1(`local ok, err = pcall(function() ${open} end) if not ok then return tostring(err) end return (${shownExpr}) and true or false`);
    if (!qa.check(ok === true, `${what} opens (${ok})`)) return;
    qa.advance(100);
    escExpect(qa, 1, `${what} up`);
    qa.esc();
    qa.check(qa.lua1(`return (${shownExpr}) and true or false`) === false && qa.shown() === true, `one Esc closes ${what}; the window stays`);
    if (after) after(); else escExpect(qa, 0, `after Esc on ${what}`);
  };
  tryPanel('the Ledger', 'PP_NS.LedgerUI.Show()', 'PP_NS.LedgerUI.IsShown()');
  tryPanel('Supplies', `${HOME}:OpenSupplies()`, `${HOME}:SuppliesShown()`);
  tryPanel('the contract picker', `${HOME}:OpenPicker()`, `${HOME}:PickerShown()`);
  tryPanel('the stage list', `${HOME}:OpenStages("elwynn")`, `${HOME}.stagePanel ~= nil and ${HOME}.stagePanel:IsVisible()`);
  tryPanel('the daily panel', `${HOME}:OpenDaily()`, `${HOME}.dailyPanel ~= nil and ${HOME}.dailyPanel:IsVisible()`);
  tryPanel('the holiday panel', `${HOME}:OpenEvent()`, `${HOME}.eventPanel ~= nil and ${HOME}.eventPanel:IsVisible()`);
  tryPanel('the tournament panel', `${HOME}:OpenTournament()`, `${HOME}.tournamentPanel ~= nil and ${HOME}.tournamentPanel:IsVisible()`);

  // Alt+Z (UIParent hides and comes back) with a panel up. The window's OnHide runs the screen's hide(), which closes the
  // screen's panels as it always has; afterwards the Esc entry is the window's again.
  qa.lua1('PP_NS.LedgerUI.Show(); return 1');
  qa.lua1('UIParent:Hide(); return 1'); qa.advance(50);
  qa.lua1('UIParent:Show(); return 1'); qa.advance(50);
  escExpect(qa, qa.lua1('return PP_NS.LedgerUI.IsShown()') === true ? 1 : 0, 'after UIParent hid and came back');
  if (qa.lua1('return PP_NS.LedgerUI.IsShown()') === true) qa.esc();
  // The catcher's OnHide while it is still shown (its parent hid, in whatever order the client fires) is not an Esc.
  qa.lua1('PP_CLOSED = nil; PP_ESC_CLOSE = function() PP_CLOSED = true end; PP_NS.UI.PushOverlay(PP_ESC_CLOSE); return 1');
  escExpect(qa, 1, 'a close-only entry');
  qa.lua1('local c = PuzzlesPeonsOverlayCatcher; c:GetScript("OnHide")(c); return 1');
  qa.check(qa.lua1('return rawget(_G, "PP_CLOSED") == nil') === true, 'the catcher OnHide with the catcher still shown closes nothing');
  escExpect(qa, 1, 'the entry is still there');
  qa.esc();
  qa.check(qa.lua1('return PP_CLOSED') === true, 'a real Esc runs the close-only entry');
  escExpect(qa, 0, 'after Esc on the close-only entry');

  qa.lua1(`PP_NS.UI.Show("team", ${uid}); return 1`);
  qa.advance(300);
  tryPanel('Upgrades', `${TEAMS}:OpenUpgrades()`, `${TEAMS}.upgradePanel:IsShown()`);
  // Tomes from Upgrades: Esc goes back to Upgrades (one layer), then closes it.
  tryPanel('Tomes', `${TEAMS}:OpenUpgrades(); if not ${TEAMS}.tomesPanel then ${TEAMS}.tomesPanel = PP_NS.TomesUI.create(${TEAMS}) end ${TEAMS}.upgradePanel:Hide(); ${TEAMS}.tomesPanel:Open(${uid})`,
    `${TEAMS}.tomesPanel ~= nil and ${TEAMS}.tomesPanel:IsShown()`, () => {
      qa.check(qa.lua1(`return ${TEAMS}.upgradePanel:IsShown()`) === true, 'Esc on Tomes goes back to Upgrades');
      escExpect(qa, 1, 'Upgrades again');
      qa.esc();
      escExpect(qa, 0, 'after Esc on Upgrades');
    });
  tryPanel('the latents panel', `if not ${TEAMS}.latentPanel then ${TEAMS}.latentPanel = PP_NS.LatentsUI.create(${TEAMS}) end ${TEAMS}.latentPanel:Open(${uid})`, `${TEAMS}.latentPanel:IsShown()`);
  // Assists: the real button under slot 1.
  openAssist(qa, 1, 'Assists');
  qa.check(qa.exact('Choose an assist: slot 1').length > 0, 'the assist picker opens');
  escExpect(qa, 1, 'the assist picker up');
  qa.esc();
  qa.check(qa.exact('Choose an assist: slot 1').length === 0 && qa.shown() === true, 'one Esc closes the assist picker; the window stays');
  tryPanel('Release', `${TEAMS}.releasePanel:Open(${uid})`, `${TEAMS}.releasePanel:IsShown()`);
  qa.esc();
  qa.check(qa.shown() === false, 'with every panel closed, Esc closes the window');
});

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
