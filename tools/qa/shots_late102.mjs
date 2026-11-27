// #102, late rewards: a holiday's Greater tier (the panel's Lesser / Greater tabs, locked and open), a Greater stage in
// battle and its Results (the present's gold and the limited recruit at level 30), the Tomes panel's "Feed a bench
// creature" at the cap, and the Quartermaster with and without the Idol row. UI scale 1.0 and 0.64. Winter Veil, Dec 20.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_late102.mjs [outDir=_scratch/shots/late102]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots/late102';
const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * 3600;
const HS = 'PP_SCREEN.home', TS = 'PP_SCREEN.team';
// Wins the run's floors through the core with the tutorial board (enemies at 1 HP), stopping before `stopFloor`.
const winLua = (stopFloor) => `local ns = PP_NS
  while ns.db.run and ${stopFloor ? `ns.db.run.floor < ${stopFloor}` : 'true'} do
    for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 or e.boss then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
    ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
    ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path, ns.UI.Data.clock())
  end
  return 1`;
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `late102-${tag}`, { scale });
  try {
    await h.evaluate(`T.w().setServerTime(${at(2026, 12, 20)}); true`);
    await h.start('murloc');
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 11 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      for _, e in pairs(p.collection) do e.level = 30 end
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown", "lock" }) do p.tutorial[k] = true end
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    await h.click(`${HS}.eventBanner`);
    await h.adv(200);
    await h.shot('late102-01-panel-lesser', 250);
    await h.click(`${HS}.eventPanel.tabs[2]`);
    await h.adv(200);
    await h.shot('late102-02-panel-greater-locked', 250);
    await h.hover(`${HS}.eventPanel.tabs[2]`);
    await h.adv(200);
    await h.shot('late102-03-greater-tab-tooltip', 150, 260);
    await h.unhover();
    // Gnomeregan cleared: the Greater tier opens.
    await h.lua(`local p = PP_NS.db.profile; p.dungeons.gnomeregan = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.gnomeregan, "gnomeregan")
      PP_NS.UI.Refresh(); return 1`);
    await h.adv(200);
    if (!await h.lua(`return ${HS}.eventPanel:IsShown()`)) await h.click(`${HS}.eventBanner`);
    await h.adv(200);
    h.expect(await h.lua(`return ${HS}.eventPanel.tabs[2].ppSelected`) === true, 'the Greater tab is still selected');
    await h.shot('late102-04-panel-greater-open', 250);
    await h.hover(`${HS}.eventPanel.rows[3]`);
    await h.adv(200);
    await h.shot('late102-05-greater-stage-tooltip', 150, 260);
    await h.unhover();
    // The Greench's lair on the Greater tier: battle on the boss floor, then Results with Metzen at level 30.
    await h.lua(`local p = PP_NS.db.profile; p.dungeons.event_winter_veil_greater = { unlocked = false, clears = 0,
        stages = { snowy_road_greater = { clears = 1, best = 6 }, alterac_foothills_greater = { clears = 1, best = 7 } } }
      assert(PP_NS.Game.startRun(PP_NS.db, "event_winter_veil_greater", 10221, { now = PP_NS.UI.Data.clock() }))
      return 1`);
    await h.lua(winLua(4));
    await h.lua('PP_NS.UI.Show("battle"); return 1');
    await h.adv(2500);
    h.expect(await h.lua('return PP_NS.db.run and PP_NS.db.run.floor') === 4, 'the boss floor');
    await h.shot('late102-06-battle-greater-greench', 300);
    await h.lua(winLua(null));
    await h.lua('PP_NS.UI.Show("results"); return 1');
    await h.adv(6000);
    const metzen = await h.lua(`for _, r in ipairs(PP_NS.db.lastResult.recruits) do if r.key == "metzen_the_reindeer" then return PP_NS.db.profile.collection[r.uid].level end end return 0`);
    h.expect(metzen === 30, `Metzen joins at level 30 (${metzen})`);
    await h.shot('late102-07-results-greater', 300);
    await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // The Tomes panel at the cap points to a bench creature.
    const lead = await h.lua(`local p = PP_NS.db.profile; local uid = PP_NS.Profile.teamUids(p)[1]; local e = p.collection[uid]
      e.level = PP_NS.Progression.levelCap(e); e.xp = 0
      p.adventurerRank = { xp = PP_NS.Rank.threshold(50), rest = 0 }; p.items.tome_minor, p.items.tome_greater = 3, 1
      return uid`);
    await h.lua(`PP_NS.UI.Show("team", ${lead}); return 1`);
    await h.adv(300);
    await h.click(`${TS}.upgrades`);
    await h.adv(200);
    await h.click(`${TS}.upgradePanel.tomes`);
    await h.adv(200);
    h.expect(await h.lua(`return ${TS}.tomesPanel.bench:IsShown()`) === true, 'the bench button shows at the cap');
    await h.shot('late102-08-tomes-at-cap', 250);
    await h.hover(`${TS}.tomesPanel.bench`);
    await h.adv(200);
    await h.shot('late102-09-bench-tooltip', 150, 260);
    await h.unhover();
    await h.click(`${TS}.tomesPanel.bench`);
    await h.adv(200);
    await h.shot('late102-10-tomes-bench-creature', 250);
    await h.click(`${TS}.tomesPanel.done`);
    await h.adv(100);
    await h.click(`${TS}.upgradePanel.done`);
    // The Quartermaster with every awakening open: no Idol row.
    await h.lua(`local p = PP_NS.db.profile; p.commendations = 100
      p.tutorial.open_quartermaster = true; p.tutorial.hint_quartermaster = true; p.tutorial.seen_quartermaster = true
      for _, e in pairs(p.collection) do e.awoken = nil end; PP_NS.UI.Show("home"); return 1`);
    await h.evaluate(`T.clickText('Recruit')`);
    await h.adv(300);
    await h.evaluate(`T.clickText('Quartermaster')`);
    await h.adv(400);
    await h.shot('late102-11-quartermaster-no-idol', 250);
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
