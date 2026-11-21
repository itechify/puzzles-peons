// Forced enemy intents, real drags, and the real presenter. No fabricated event logs.
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-enemy-rules', 'enemy-rules-' + Date.now());
const BS = 'PP_NS.Screens.battle._state()';
try {
  await h.start('kobold');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.active = true
    p.teams[p.activeTeam] = { ns.Profile.addCreature(p, "kobold_geomancer", 0) }
    for _, e in pairs(p.collection) do e.level = 15 end
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  await h.click('PP_SCREEN.home.list.cells[1].start');
  await h.sleep(1200); await h.setPaused(true); await h.adv(1000);
  h.expect(await h.lua('return PP_NS.db.run ~= nil'), 'run started');
  for (const [key, action] of [['damageVoid', 'damage_void'], ['damageAbsorb', 'damage_absorb'], ['resolve', 'last_stand']]) {
    await h.lua(`local ns = PP_NS; local r = ns.db.run; local e = r.enemies[1]; r.enemies = { e }
      e.status = {}; e.hp, e.maxHp, e.atk, e.cd, e.endure = 50000, 60000, 0, 1, nil
      e.override = "${action}"; e.intent = ns.Combat.makeIntent(r, e, ns.RNG.new(7))
      r.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
      ns.Screens.battle._sync(false); return 1`);
    await h.shot(`${key}-intent`);
    await h.drag([1,2]); await h.advUntil(`return not ${BS}.busy`, 12000, 100);
    h.expect(await h.lua(`return PP_NS.db.run.enemies[1].status.${key} ~= nil`), key + ' applied');
    await h.adv(1500); await h.shot(`${key}-plate`);
    await h.lua(`local ns = PP_NS; local r = ns.db.run; local e = r.enemies[1]; e.cd = 99
      e.status.${key}.threshold = ${key === 'resolve' ? '0.5' : '1'}
      e.hp, e.maxHp = ${key === 'resolve' ? '10, 10' : '50000, 60000'}
      r.board = ns.Board.fromRows({ "INLDIN", "LDINLD", "NLDINL", "DINLDI", "FFHFNL" })
      ns.Screens.battle._sync(false); return 1`);
    await h.drag([28,27]);
    await h.advUntil(`return ${BS}.vm.enemies[1].hp ~= ${key === 'resolve' ? 10 : 50000} or (${BS}.ruleShown and ${BS}.ruleShown.v1)`, 8000, 50);
    await h.adv(50); await h.shot(`${key}-cue`, 50);
    await h.advUntil(`return not ${BS}.busy`, 12000, 100); await h.adv(1500);
  }
  process.exitCode = await h.close() ? 1 : 0;
} catch (e) { h.kill(); throw e; }


