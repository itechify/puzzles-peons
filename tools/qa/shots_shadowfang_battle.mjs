// Shadowfang Keep in battle: the stage tint, the curse (intent, hint, landing), the veil (chip, hint, tagged heal),
// Shadow Port (ghost, plate, click, attacks passing by, the refused skill), and Blood Moon (header, hint, marks).
// Real drags and clicks; Lua only sets up the profile, jumps to a floor, forces an intent or places orbs.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_shadowfang_battle.mjs [outDir=_scratch/shots-shadowfang-battle]
import { launch, openDungeonLua } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-shadowfang-battle', 'sfk-battle');
const BS = 'PP_NS.Screens.battle._state()';
try {
  await h.start('peon');
  const H = 'PP_SCREEN.home';
  const cell = async (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 2, best = 15 } end
    p.dungeons.shadowfang = { unlocked = true, clears = 0 }
    ${openDungeonLua('shadowfang')} -- the card's Start plays the main stage (#64)
    p.medals = { elwynn = { cleared = true }, westfall = { cleared = true }, deadmines = { cleared = true } }
    p.gold = 900
    for _, e in pairs(p.collection) do e.level = 22 end
    local uid = ns.Profile.addCreature(p, "hogger", 0); p.collection[uid].level = 22
    ns.Game.setTeamSlot(ns.db, p.activeTeam, 5, uid)
    p.tutorial.helperHint = true; p.tutorial.drag = true
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target" }) do p.tutorial[k] = true end
    -- Jumps the run to floor n with fresh enemies (the core's own spawn), full HP, no statuses.
    function PP_FLOOR(n)
      local run = ns.db.run
      run.floor = n; run.status = { buffs = {} }; run.hp = run.maxHp
      ns.Run.spawnFloor(run, ns.RNG.new(900 + n), {}, false)
      for _, e in ipairs(run.enemies) do e.hp = e.maxHp end
      ns.Screens.battle._sync(true)
    end
    function PP_FORCE(i, key, cd)
      local run = ns.db.run; local e = run.enemies[i]
      e.override = key; e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(7)); e.cd = cd or 1
      ns.Screens.battle._sync(false)
    end
    -- Writes orb types into the committed board: { [cell] = type }.
    function PP_ORBS(t)
      local run = ns.db.run
      for i, v in pairs(t) do run.board.cells[i] = v end
      ns.Screens.battle._sync(false)
    end
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  await h.click(`${H}.list.cells[${await h.seekCell('shadowfang')}].start`);
  await h.sleep(1800);
  h.expect(await h.lua('return PP_NS.db.run ~= nil and PP_NS.db.run.dungeon == "shadowfang"'), 'the Shadowfang run started from its card');
  await h.setPaused(true);
  const idle = () => h.advUntil(`return not ${BS}.busy`, 12000, 100);
  await h.adv(600);
  await h.unhover();
  await h.shot('battle-01-shadowfang-stage', 200);

  // --- Curse of the Worgen: Rethilgore opens with it (countdown 2).
  await h.lua('PP_FLOOR(2); return 1');
  await h.adv(700);
  await h.shot('battle-02-curse-intent-and-hint', 200);
  await h.hover(`${BS}.slots[1]`);
  await h.shot('battle-03-curse-intent-tooltip', 200, 340);
  await h.unhover();
  // Heal orbs on the board, the countdown at 1, then a real move: the curse lands.
  await h.lua('PP_ORBS({ [3] = "heal", [9] = "heal", [16] = "heal", [20] = "heal", [23] = "heal", [29] = "heal" }); PP_NS.db.run.enemies[1].cd = 1; PP_NS.Screens.battle._sync(false); return 1');
  await h.adv(100);
  await h.shot('battle-04-before-the-curse', 200);
  await h.drag([1, 2]);
  await h.advUntil(`local c = ${BS}.view:GetCells(); local run = PP_NS.db.run
    for i = 1, 30 do if c[i] ~= "heal" and (i == 9 or i == 20 or i == 29) then return true end end return false`, 12000, 40);
  await h.shot('battle-05-the-curse-lands', 120);
  await idle();
  await h.adv(300);
  await h.shot('battle-06-after-the-curse', 200);

  // --- Veil of Shadow: Silverlaine opens with it (countdown 1).
  await h.lua('PP_FLOOR(3); return 1');
  await h.adv(700);
  await h.shot('battle-07-veil-intent', 200);
  await h.drag([1, 2]);
  await idle();
  await h.adv(400);
  h.expect(await h.lua('return PP_NS.db.run.status.veil ~= nil'), 'the veil is on the team');
  await h.shot('battle-08-veiled-chip-and-hint', 200);
  await h.hover(`${BS}.hp`);
  await h.shot('battle-09-veiled-team-tooltip', 200, 340);
  await h.unhover();
  // A Heal match under the veil: the number is tagged.
  await h.lua('local run = PP_NS.db.run; run.hp = math.floor(run.maxHp * 0.4); PP_ORBS({ [25] = "heal", [26] = "heal", [27] = "heal", [1] = "fire", [2] = "frost", [7] = "nature", [8] = "holy" }); return 1');
  await h.adv(100);
  const hp0 = await h.lua('return PP_NS.db.run.hp');
  await h.drag([1, 2]);
  await h.advUntil(`return (${BS}.vm.hp or 0) > ${hp0}`, 12000, 40);
  await h.adv(160);
  await h.shot('battle-10-veiled-heal', 60);
  await idle();

  // --- Shadow Port: Arugal between two voidwalkers. Target him, then he ports.
  await h.lua('PP_FLOOR(6); return 1');
  await h.adv(700);
  await h.click(`${BS}.slots[2]`);
  await h.unhover();
  await h.lua('PP_FORCE(2, "shadow_port", 1); return 1');
  await h.adv(100);
  await h.shot('battle-11-shadow-port-intent-arugal-targeted', 200);
  await h.drag([1, 2]);
  await idle();
  await h.adv(400);
  h.expect(await h.lua('local e = PP_NS.db.run.enemies[2]; return e.status.phased ~= nil'), 'Arugal is out of reach');
  await h.shot('battle-12-shadow-port-out-of-reach', 200);
  await h.hover(`${BS}.slots[2]`);
  await h.shot('battle-13-out-of-reach-tooltip', 200, 340);
  await h.unhover();
  await h.click(`${BS}.slots[2]`);
  await h.unhover();
  await h.adv(220);
  h.expect(await h.lua('return PP_NS.db.run.target == nil'), 'a click on the phased enemy clears the target');
  await h.shot('battle-14-click-out-of-reach', 60);
  await h.adv(1500);
  // Every living enemy out of reach (state set-up): a skill that only hits is refused.
  await h.lua(`local run = PP_NS.db.run
    for i, e in ipairs(run.enemies) do e.status = e.status or {}; e.status.phased = { turns = 1 } end
    for _, m in ipairs(run.team) do m.cd = (m.active == "savage_rend") and 0 or 3 end
    PP_NS.Screens.battle._sync(false); return 1`);
  const rend = await h.lua('for i, m in ipairs(PP_NS.db.run.team) do if m.active == "savage_rend" then return i end end return 0');
  await h.adv(100);
  await h.click(`${BS}.cards[${rend}]`);
  await h.unhover();
  await h.adv(260);
  h.expect(await h.lua(`return PP_NS.db.run.team[${rend}].cd`) === 0, 'the refused skill is still ready');
  await h.shot('battle-15-skill-refused-no-target', 60);
  await h.adv(1800);
  // Only Arugal out of reach again; a move with attacks: they pass him by.
  await h.lua(`local run = PP_NS.db.run
    run.enemies[1].status.phased = nil; run.enemies[3].status.phased = nil
    for _, e in ipairs(run.enemies) do e.cd = 3 end
    PP_ORBS({ [25] = "nature", [26] = "nature", [27] = "nature", [28] = "fire", [29] = "fire", [30] = "fire", [1] = "frost", [2] = "holy", [7] = "shadow", [8] = "frost" }); return 1`);
  await h.adv(100);
  await h.drag([1, 2]);
  await h.advUntil(`local r = ${BS}.ruleShown; return r ~= nil and r.p2 == true`, 12000, 40);
  await h.adv(330);
  await h.shot('battle-16-attacks-pass-the-ghost', 60);
  await idle();
  await h.adv(500);
  h.expect(await h.lua('return PP_NS.db.run == nil or PP_NS.db.run.enemies[2].status.phased == nil'), 'Arugal is back in reach after the move');
  await h.shot('battle-17-back-in-reach', 200);

  // --- Blood Moon (Heroic): header, one-time hint, the enrage marks.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    if ns.db.run then ns.Game.abandonRun(ns.db) end
    ns.Game.ackResult(ns.db)
    p.dungeons.shadowfang = { unlocked = true, clears = 1, best = 18 }
    p.medals.shadowfang = { cleared = true }
    ns.UI.Show("home"); return 1`);
  await h.setPaused(false);
  await h.goHome();
  await h.click(`${H}.list.cells[${await h.seekCell('shadowfang')}].mode.halves[2]`);
  await h.click(`${H}.list.cells[${await h.seekCell('shadowfang')}].start`);
  await h.sleep(1800);
  h.expect(await h.lua('local r = PP_NS.db.run; return r ~= nil and r.heroic == true and r.dungeon == "shadowfang"'), 'the Blood Moon run started from the Heroic face');
  await h.unhover();
  await h.shot('battle-18-blood-moon-header-and-hint', 300);
  await h.hover(`${BS}.modTip`);
  await h.shot('battle-19-blood-moon-header-tooltip', 200, 340);
  await h.hover(`${BS}.slots[1]`);
  await h.shot('battle-20-blood-moon-enemy-tooltip', 200, 340);
  await h.unhover();
  // One enemy pushed under three quarters by state set-up plus a real move: it enrages, its mark goes.
  await h.setPaused(true);
  await h.lua('local e = PP_NS.db.run.enemies[1]; e.hp = math.floor(e.maxHp * 0.76); for _, x in ipairs(PP_NS.db.run.enemies) do x.cd = 3 end; PP_ORBS({ [25] = "nature", [26] = "nature", [27] = "nature", [28] = "fire", [29] = "fire", [30] = "fire", [1] = "frost", [2] = "holy", [7] = "shadow", [8] = "frost" }); return 1');
  await h.adv(100);
  await h.drag([1, 2]);
  await idle();
  await h.adv(500);
  await h.shot('battle-21-blood-moon-enraged', 200);
} finally {
  process.exitCode = await h.close();
}
