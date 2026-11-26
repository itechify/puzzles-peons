// Wave 10 balance: Emperor Thaurissan's Imperial Decree (a skill delay in his pattern). The throne room with the decree as
// his next action, its intent tooltip, and the team's skills after it lands (each cooldown 2 turns longer). UI scale 1.0 and
// 0.64. Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_decree.mjs [outDir=_scratch/shots-decree]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-decree';
const S = 'PP_NS.Screens.battle._state()';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `decree-${tag}`, { scale });
  try {
    await h.start('kobold');
    await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "poison", "atkDown" }) do p.tutorial[k] = true end
      for _, e in pairs(p.collection) do e.level = 50; e.limitBreak = 10 end
      p.dungeons.blackrock_depths = { unlocked = true, clears = 0 }; ns.Stages.markCleared(p.dungeons.blackrock_depths, "blackrock_depths")
      local r = assert(ns.Game.startRun(ns.db, "blackrock_depths", 10))
      r.floor = 5; ns.Run.spawnFloor(r, ns.RNG.new(10), {}, r.firstClear)
      r.hp, r.maxHp = 90000, 90000
      -- The Emperor's next action is the decree, due now; Moira waits at the back.
      local e = r.enemies[1]; e.override = "depths_decree"; e.intent = ns.Combat.makeIntent(r, e, ns.RNG.new(10)); e.override = nil; e.cd = 1
      ns.UI.Show("battle"); return 1`);
    await h.adv(1600);
    h.expect(await h.lua(`return PP_NS.db.run.enemies[1].intent.key`) === 'depths_decree', `${tag}: the decree is the Emperor's intent`);
    await h.shot('decree-01-intent', 300);
    await h.hover(`${S}.slots[1]`);
    await h.adv(200);
    await h.shot('decree-02-enemy-tooltip', 150, 300);
    await h.unhover();
    const before = await h.lua(`local t = {} for i, m in ipairs(PP_NS.db.run.team) do t[#t + 1] = tostring(m.cd or 0) end return table.concat(t, ",")`);
    // A move that matches nothing: the decree lands in the enemy phase.
    await h.lua(`local ns, r = PP_NS, PP_NS.db.run
      r.board = ns.Board.fromRows({"FINLDH", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL"}); r.status.noSkyfall = { turns = 1 }
      ns.Screens.battle._sync(false); return 1`);
    await h.drag([1, 2]);
    await h.adv(4000);
    const after = await h.lua(`local t = {} for i, m in ipairs(PP_NS.db.run.team) do t[#t + 1] = tostring(m.cd or 0) end return table.concat(t, ",")`);
    console.log(`  ${tag}: cooldowns ${before} -> ${after}`);
    h.expect(before !== after, `${tag}: the decree lengthened the team's cooldowns`);
    await h.shot('decree-03-after', 300);
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
