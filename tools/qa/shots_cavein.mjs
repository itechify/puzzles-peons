// Cave-in (Deadmines Heroic): the forced intent, the buried board, a drag through the buried row, a dry line, and
// three enemies' intent lines. Real drags and the real presenter; Lua sets up the run and the forced intent only.
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-cavein', 'cavein-' + Date.now());
const BS = 'PP_NS.Screens.battle._state()';
const ROWS = ['FFLFLF', 'DFFLFD', 'LDINLD', 'NLDINL', 'DINLDI'];
// A forced intent (state only): the action set as the override, its intent made by the core, countdown `cd`.
const force = (i, key, cd) => `do local r = PP_NS.db.run; local e = r.enemies[${i}]; e.override = "${key}"; e.cd = ${cd}
  e.intent = PP_NS.Combat.makeIntent(r, e, PP_NS.RNG.new(7)) end`;
const setRows = (rows) => `local ns = PP_NS; local r = ns.db.run; local b = ns.Board.fromRows({ "${rows.join('","')}" })
  if r.board.fx then b.fx = r.board.fx end
  r.board = b; ns.Screens.battle._sync(false); return 1`;
try {
  await h.start('kobold');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.active = true
    p.teams[p.activeTeam] = { ns.Profile.addCreature(p, "kobold_geomancer", 0) }
    for _, e in pairs(p.collection) do e.level = 15 end
    for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = p.dungeons[k] or { clears = 0 }; p.dungeons[k].unlocked = true end
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  // #69: Ragefire Chasm comes before the Deadmines, so bring their card on screen first.
  await h.lua(`local l = PP_SCREEN.home.list; for i, d in ipairs(l.items) do if d.key == "deadmines" then l:EnsureVisible(i) end end return 1`);
  await h.repaint('home');
  const idx = await h.lua(`for i, row in ipairs(PP_SCREEN.home.list.cells) do if row:IsShown() and row.key == "deadmines" then return i end end return 3`);
  await h.click(`PP_SCREEN.home.list.cells[${idx}].start`);
  await h.sleep(1200); await h.setPaused(true); await h.adv(1000);
  h.expect(await h.lua('return PP_NS.db.run ~= nil and PP_NS.db.run.dungeon == "deadmines"'), 'a Deadmines run started');
  // The run is flagged Heroic (state set-up; the spawn sets the same fields), and every enemy is sturdy.
  await h.lua(`local ns = PP_NS; local r = ns.db.run; r.heroic = true; r.modifier = ns.Util.deepCopy(ns.Dungeons.deadmines.heroic.modifier)
    for _, e in ipairs(r.enemies) do e.hp, e.maxHp = 50000, 60000 end
    for _, e in ipairs(r.enemies) do e.pattern = { "sniff" }; e.step = 1; e.override = nil; e.cd = 9
      e.intent = ns.Combat.makeIntent(r, e, ns.RNG.new(1)) end
    r.team[1].cd = 0; ns.Screens.battle._sync(false); return 1`);
  // The forced cave-in on the first enemy, next turn; a drag starts it.
  await h.lua(setRows(ROWS));
  await h.lua(`${force(1, 'cave_in', 1)} PP_NS.Screens.battle._sync(false); return 1`);
  await h.adv(400);
  await h.shot('cavein-intent');
  // Move A: a quiet swap low down; the cave-in lands in the enemy phase after it.
  await h.drag([16, 17]);
  await h.advUntil(`return not ${BS}.busy`, 12000, 100); await h.adv(1500);
  h.expect(await h.lua('local t = {} for i in pairs(PP_NS.db.run.board.fx or {}) do t[#t + 1] = i end table.sort(t) return table.concat(t, ",")') === '1,2,3,4,5,6,7,13,19,25', 'the top row and left column are buried');
  await h.shot('cavein-buried');
  // Move B: a drag through the buried row: no match.
  await h.lua('local r = PP_NS.db.run; r.hp = r.maxHp; PP_NS.Screens.battle._sync(false); return 1');
  await h.drag([3, 4]);
  await h.advUntil(`return not ${BS}.busy`, 12000, 100); await h.adv(1500);
  await h.shot('cavein-no-match');
  // Three enemies with long intents beside two floods (the narrow intent column).
  await h.lua(`local ns = PP_NS; local run = PP_NS.db.run; local base = run.enemies[1]
    for k = 1, 3 do local c = ns.Util.deepCopy(base); c.dead = false; c.status = {}; c.atk = 2400; run.enemies[k] = c end
    ${force(1, 'cave_in', 2)} ${force(2, 'rising_tide', 2)} ${force(3, 'flash_flood', 2)}
    ns.Screens.battle._sync(false); return 1`);
  await h.adv(400);
  await h.shot('cavein-three');
  process.exitCode = await h.close() ? 1 : 0;
} catch (e) { h.kill(); throw e; }
