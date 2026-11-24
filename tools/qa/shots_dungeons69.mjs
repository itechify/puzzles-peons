// Ragefire Chasm and the Stockade (#69): every new visual state. Home with the two cards in the chain (Ragefire after
// Westfall, the Stockade after Blackfathom) and their stage lists; the battles on the painted stages (Ragefire's first
// floor, the warlock with his voidwalker, Bazzalan, Taragaman's Fire Nova intent; the Stockade's cell doors on floor 1
// with its first-floor hint, the cells opening on a floor clear, Dextren Ward's shout, Bazil Thredd behind his Smoke
// Bomb); each dungeon's first-clear result with its trophy; the Heroic faces; the Book pages of the two recruits and the
// two trophy forms, and their Team cards.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_dungeons69.mjs [outDir=_scratch/shots-69] [uiScale=1]
// Emulator rendering only: models are portraits and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const scale = Number(process.argv[3] || 1);
const tag = String(scale).replace('.', '');
const h = await launch(process.argv[2] || '_scratch/shots-69', 'd69-' + tag, { scale });
const H = 'PP_SCREEN.home';
const TM = 'PP_SCREEN.team';
const BS = 'PP_NS.Screens.battle._state()';
const nav = async (key) => { await h.click(`PuzzlesPeonsFrame.nav.buttons.${key}`); await h.adv(250); await h.unhover(); };
const cell = (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
const idle = () => h.advUntil(`return not ${BS}.busy`, 20000, 100);
const portraits = () => h.lua(`for _, slot in ipairs(${BS}.slots) do if slot:IsShown() and slot.model then slot.model:_showPortrait() end end return 1`);
// Starts a run of `key` (its stage `stage`, nil = the main stage) on floor `floor`, the enemies re-spawned there and
// enemy i's intent forced to `action` when given.
const battle = async (key, stage, floor, force) => {
  await h.lua(`local ns = PP_NS; ns.db.run = nil; ns.UI.Show("home")
    assert(ns.Game.startRun(ns.db, "${key}", 6900, ${stage ? `{ stage = "${stage}" }` : 'nil'}))
    local run = ns.db.run
    if ${floor} > 1 then run.floor = ${floor}; ns.Run.spawnFloor(run, ns.RNG.new(77), {}, false) end
    ${force ? `for i, e in ipairs(run.enemies) do if e.key == "${force[0]}" then e.override = "${force[1]}"; e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(5)); e.cd = 1 end end` : ''}
    ns.UI.Show("battle"); return 1`);
  await h.adv(1500);
  await idle();
  await h.unhover();
  await portraits();
  await h.adv(100);
};

try {
  await h.start('peon');
  await h.setPaused(true);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown" }) do p.tutorial[k] = true end
    p.dungeons.elwynn = { unlocked = true, clears = 3, best = 7 }; ns.Stages.markCleared(p.dungeons.elwynn, "elwynn")
    p.dungeons.westfall = { unlocked = true, clears = 1, best = 9 }; ns.Stages.markCleared(p.dungeons.westfall, "westfall")
    p.dungeons.ragefire = { unlocked = true, clears = 0, stages = { trogg_tunnels = { clears = 1, best = 4 } } }
    for _, e in pairs(p.collection) do e.level = 10 end
    ns.UI.Refresh(); return 1`);

  // ---- Home: Ragefire after Westfall, at stage 2/3, and its stage list; the Deadmines locked behind it.
  await h.goHome();
  const rf = await cell('ragefire');
  h.expect(rf > 0 && rf === (await cell('westfall')) + 1, 'the Ragefire card follows Westfall');
  const chip = await h.lua(`return ${H}.list.cells[${rf}].stagesChip.label:GetText()`);
  h.expect(chip === 'Stage 2/3', `Ragefire is at stage 2 of 3 (${chip})`);
  await h.shot('d69-01-home-ragefire', 250);
  await h.click(`${H}.list.cells[${rf}].stagesChip`);
  await h.unhover();
  await h.shot('d69-02-ragefire-stages', 250);
  await h.hover(`${H}.stagePanel.rows[3]`);
  await h.shot('d69-03-ragefire-main-row-tooltip', 200, 340);
  await h.unhover();
  await h.click(`${H}.stagePanel.chip`);
  await h.unhover();
  await h.hover(`${H}.list.cells[${rf}]`);
  await h.shot('d69-04-ragefire-card-tooltip', 200, 340);
  await h.unhover();

  // ---- Ragefire battles.
  await battle('ragefire', 'trogg_tunnels', 1);
  h.expect(await h.lua('return PP_NS.db.run.stage') === 'trogg_tunnels', 'a Trogg Tunnels run');
  await h.shot('d69-05-ragefire-trogg-tunnels', 200);
  await battle('ragefire', 'searing_den', 3);
  await h.shot('d69-06-ragefire-jergosh', 200);
  await h.lua('PP_NS.db.profile.dungeons.ragefire.stages = nil; return 1');
  await h.openDungeon('ragefire'); // the shared opener: the main stage, the dungeon as it is
  await battle('ragefire', null, 3);
  await h.shot('d69-07-ragefire-bazzalan', 200);
  await battle('ragefire', null, 4);
  await h.shot('d69-08-ragefire-warlock-voidwalker', 200);
  await battle('ragefire', null, 5, ['taragaman_the_hungerer', 'fire_nova']);
  h.expect(await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do if e.key == "taragaman_the_hungerer" then return e.intent.action end end') === 'attack', 'Taragaman shows his Fire Nova');
  await h.shot('d69-09-ragefire-taragaman-fire-nova', 200);
  // His first clear: the trophy, the Deadmines opened.
  await h.lua(`local ns = PP_NS; local run = ns.db.run; for _, e in ipairs(run.enemies) do e.hp = 0; e.dead = true end
    ns.Game._finishRun(ns.db, "victory", {}); ns.UI.Show("results"); return 1`);
  await h.adv(4000);
  h.expect(await h.lua('local r = PP_NS.db.lastResult; return r.unlocked == "deadmines" and r.items[1] == "searing_grimoire"'), 'Ragefire\'s first clear: the grimoire, the Deadmines open');
  await h.shot('d69-10-ragefire-first-clear', 400);

  // ---- The Stockade: Home after Blackfathom (a hard card), its stage list, the battles.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs({ "deadmines", "shadowfang", "blackfathom" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 14 }; ns.Stages.markCleared(p.dungeons[k], k) end
    p.dungeons.ragefire.clears = 1
    p.dungeons.stockade = { unlocked = true, clears = 0 }
    for _, e in pairs(p.collection) do e.level = 20 end
    ns.db.lastResult = nil; ns.UI.Show("home"); ns.UI.Refresh(); return 1`);
  await h.goHome();
  await h.wheel(`${H}.list`, -1, 3);
  await h.unhover();
  await h.repaint('home');
  // #76: Wailing Caverns lengthens the list; find the Stockade with Blackfathom above it.
  let sk = await h.seekCell('stockade');
  if ((await cell('blackfathom')) === 0) { await h.wheel(`${H}.list`, 1, 1); await h.unhover(); await h.repaint('home'); sk = await cell('stockade'); }
  h.expect(sk > 0 && sk === (await cell('blackfathom')) + 1, 'the Stockade card follows Blackfathom');
  await h.shot('d69-11-home-stockade', 250);
  await h.click(`${H}.list.cells[${sk}].stagesChip`);
  await h.unhover();
  await h.shot('d69-12-stockade-stages', 250);
  await h.click(`${H}.stagePanel.chip`);
  await h.unhover();
  await h.hover(`${H}.list.cells[${sk}]`);
  await h.shot('d69-13-stockade-card-tooltip', 200, 340);
  await h.unhover();

  await battle('stockade', 'long_hall', 1);
  await h.lua(`${BS}.hint:Hide(); return 1`);
  h.expect(await h.lua('return PP_NS.Board.lockedCount(PP_NS.db.run.board)') >= 2, 'the cell doors locked orbs on floor 1');
  await h.shot('d69-14-stockade-cell-doors', 200);
  // The first-floor hint, as a new player sees it.
  await h.lua(`local ns = PP_NS; ns.db.profile.tutorial.stockade = false; ns.Screens.battle._sync(false); return 1`);
  await h.adv(400);
  await h.shot('d69-15-stockade-hint', 200);
  await h.lua(`local ns = PP_NS; ns.db.profile.tutorial.stockade = true; ${BS}.hint:Hide(); return 1`);
  // A clearing move with locks left: the cells open before the walk.
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    local first = true
    for _, e in ipairs(run.enemies) do if not e.dead then if first then e.hp, e.def, first = 1, 0, false; e.recruit = nil else e.hp = 0; e.dead = true end end end
    local mods = ns.Util.deepCopy(run.board.mods) or {}
    for _, i in ipairs({ 1, 7, 13 }) do mods[i] = nil end -- the drag path must be free (a locked orb cannot be held)
    run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board); run.board.mods = mods
    ns.Board.lock(run.board, { 28, 29, 30 })
    ns.Screens.battle._sync(false); return 1`);
  await h.adv(200);
  await h.shot('d69-16-stockade-before-clear', 200);
  await h.lua(`local v = ${BS}.view; PP69_UNLOCK = nil
    if not PP69_HOOKED then PP69_HOOKED = true; local orig = v.PlayUnlock
      v.PlayUnlock = function(self, cells) PP69_UNLOCK = #(cells or {}); return orig(self, cells) end end
    return 1`);
  await h.drag([13, 7, 1]);
  let opened = 0;
  for (let t = 0; t < 200 && !opened; t++) {
    await h.adv(25);
    opened = await h.lua('return PP69_UNLOCK or 0');
  }
  h.expect(opened >= 3, `the cells open during the floor clear (${opened} padlocks come off)`);
  await h.adv(120);
  await h.shot('d69-17-stockade-cells-open', 0);
  await idle();
  await h.adv(300);
  await h.shot('d69-18-stockade-floor2-new-doors', 200);
  await h.lua(`local p = PP_NS.db.profile; p.dungeons.stockade.stages = { long_hall = { clears = 1, best = 6 }, east_cells = { clears = 1, best = 8 } }; return 1`);
  await battle('stockade', 'west_cells', 3);
  await h.shot('d69-19-stockade-hamhock', 200);
  await h.openDungeon('stockade');
  await battle('stockade', null, 3, ['dextren_ward', 'intimidating_shout']);
  await h.shot('d69-20-stockade-dextren-shout', 200);
  await battle('stockade', null, 5);
  h.expect(await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do if e.key == "bazil_thredd" then return e.status and e.status.comboShield ~= nil end end return false'), 'Bazil Thredd opens behind his Smoke Bomb');
  await h.shot('d69-21-stockade-bazil-smoke-bomb', 200);
  await h.lua(`local ns = PP_NS; local run = ns.db.run; for _, e in ipairs(run.enemies) do e.hp = 0; e.dead = true end
    ns.Game._finishRun(ns.db, "victory", {}); ns.UI.Show("results"); return 1`);
  await h.adv(4000);
  h.expect(await h.lua('local r = PP_NS.db.lastResult; return r.unlocked == "razorfen_kraul" and r.items[1] == "wardens_keys"'), 'the Stockade\'s first clear: the key ring, Razorfen Kraul open');
  await h.shot('d69-22-stockade-first-clear', 400);

  // ---- Heroic faces (the Cleared medals).
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.medals.ragefire = { cleared = true }; p.medals.stockade = { cleared = true }
    ns.db.lastResult = nil; ns.UI.Show("home"); ns.UI.Refresh(); return 1`);
  await h.goHome();
  const flip = async (key, name) => {
    const i = await cell(key);
    if (!h.expect(i > 0, `${key} card on screen`)) return;
    await h.lua(`${H}:SetHeroic("${key}", true); return 1`);
    await h.adv(100);
    await h.repaint('home');
    await h.shot(name, 250);
    await h.lua(`${H}:SetHeroic("${key}", false); return 1`);
  };
  await h.wheel(`${H}.list`, 1, 4);
  await h.unhover();
  await flip('ragefire', 'd69-23-ragefire-heroic');
  await h.wheel(`${H}.list`, -1, 3);
  await h.unhover();
  await flip('stockade', 'd69-24-stockade-heroic');

  // ---- Book pages and Team cards: the two recruits and the two trophy forms.
  const KEYS = ['molten_elemental', 'defias_insurgent', 'twilight_invoker', 'defias_ringleader'];
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    PP69 = {}
    for _, k in ipairs({ ${KEYS.map((k) => `"${k}"`).join(', ')} }) do
      local uid = ns.Profile.addCreature(p, k, 0)
      p.collection[uid].level = ns.Progression.maxLevel(k)
      ns.Profile.markSeen(p, k)
      PP69[k] = uid
    end
    ns.UI.Refresh(); return 1`);
  await nav('team');
  for (const key of KEYS) {
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      local team = p.teams[p.activeTeam]
      for i = #team, 1, -1 do if team[i] == PP69["${key}"] then table.remove(team, i) end end
      team[1] = PP69["${key}"]
      ns.UI.Refresh(); return 1`);
    await h.adv(200);
    await h.click(`${TM}.slots[1]`); await h.adv(250); await h.unhover();
    await h.shot(`d69-25-team-${key}`, 200);
  }
  await nav('book');
  h.expect(await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Select and c.ShowSelected then PP_SCREEN.book = c end end return PP_SCREEN.book ~= nil`), 'the Book is up');
  for (const key of KEYS) {
    await h.lua(`local B = PP_SCREEN.book; B:Select("${key}"); B:ShowSelected(); return 1`);
    await h.adv(200); await h.unhover();
    await h.shot(`d69-26-book-${key}`, 200);
  }
} catch (e) {
  console.log('EXCEPTION ' + e.stack);
  h.failed++;
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
