// Six more holidays (#94): each festival's Home banner and panel, its painted stage in the real battle window (the first
// stage and the boss floor of the last), the Results gift, and the two overlap days (the Lunar Festival with Love is in the
// Air, Noblegarden with Children's Week): the banner's +1 and the panel's switch. UI scale 1.0 and 0.64. The server clock
// is pinned inside each festival.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_events94.mjs [outDir=_scratch/shots-events94]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-events94';
const H = 3600;
const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * H;
const HS = 'PP_SCREEN.home';
// key, a day inside its window, stage keys (the lead-up stages), the last stage's boss floor is floor 4
const FEST = [
  ['love_is_in_the_air', at(2029, 2, 8), ['apothecarium', 'valentine_cellar']],
  ['noblegarden', at(2026, 4, 8), ['goldshire_meadow', 'stonefield_farm']],
  ['childrens_week', at(2026, 4, 29), ['orphanage_yard', 'toy_shop']],
  ['midsummer', at(2026, 6, 25), ['bonfire_hills', 'melt_pool']],
  ['brewfest', at(2026, 9, 25), ['thunderbrew_distillery', 'festival_grounds']],
  ['pilgrims_bounty', at(2026, 11, 24), ['cranberry_bog', 'pumpkin_patch']],
];
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `events94-${tag}`, { scale });
  try {
    await h.evaluate(`T.w().setServerTime(${FEST[4][1]}); true`);
    await h.start('kobold');
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 11 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      for _, e in pairs(p.collection) do e.level = 22 end
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown", "dim", "hide" }) do p.tutorial[k] = true end
      PP_NS.UI.Refresh(); return 1`);
    for (const [key, t, stages] of FEST) {
      await h.evaluate(`T.w().setServerTime(${t}); true`);
      await h.lua('PP_NS.UI.Refresh() return 1');
      await h.goHome();
      h.expect(await h.lua(`return ${HS}.eventBanner:IsShown()`) === true, `${key}: the banner shows`);
      await h.shot(`${key}-01-home`, 250);
      await h.click(`${HS}.eventBanner`);
      await h.adv(200);
      await h.shot(`${key}-02-panel`, 250);
      await h.click(`${HS}.eventPanel.close`);
      await h.adv(100);
      // The first stage on its painted stage.
      await h.lua(`assert(PP_NS.Game.startRun(PP_NS.db, "event_${key}", 9401, { now = PP_NS.UI.Data.clock(), stage = "${stages[0]}" }))
        PP_NS.UI.Show("battle"); return 1`);
      await h.adv(2500);
      await h.shot(`${key}-03-battle-first`, 300);
      await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
      // The last stage's boss floor: the lead-up stages count as cleared.
      await h.lua(`local p = PP_NS.db.profile; local st = {}
        for _, k in ipairs({ "${stages[0]}", "${stages[1]}" }) do st[k] = { clears = 1, best = 6 } end
        p.dungeons.event_${key} = { unlocked = true, clears = 0, stages = st }
        local run = assert(PP_NS.Game.startRun(PP_NS.db, "event_${key}", 9402, { now = PP_NS.UI.Data.clock() }))
        local ns = PP_NS
        for _ = 1, 3 do
          for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
          ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
          ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path, ns.UI.Data.clock())
        end
        ns.UI.Show("battle"); return 1`);
      await h.adv(2500);
      h.expect(await h.lua('return PP_NS.db.run and PP_NS.db.run.floor') === 4, `${key}: the boss floor`);
      await h.shot(`${key}-04-battle-boss`, 300);
      await h.lua(`local ns = PP_NS
        while ns.db.run do
          for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if e.boss then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
          ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
          ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path, ns.UI.Data.clock())
        end
        ns.UI.Show("results"); return 1`);
      await h.adv(6000);
      const gift = await h.lua('local r = PP_NS.db.lastResult; return r and r.eventGift and r.eventGift.name or ""');
      h.expect(gift !== '', `${key}: the win brings a gift (${gift})`);
      await h.shot(`${key}-05-results`, 300);
      await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    }
    // Two festivals at once.
    for (const [tag2, t, a, b] of [['lunar-love', at(2027, 2, 10), 'lunar_festival', 'love_is_in_the_air'],
      ['noblegarden-children', at(2038, 5, 3), 'noblegarden', 'childrens_week']]) {
      await h.evaluate(`T.w().setServerTime(${t}); true`);
      await h.lua('PP_NS.UI.Refresh() return 1');
      await h.goHome();
      await h.shot(`overlap-${tag2}-01-home`, 250);
      await h.hover(`${HS}.eventBanner`);
      await h.adv(200);
      await h.shot(`overlap-${tag2}-02-tooltip`, 150, 260);
      await h.unhover();
      await h.click(`${HS}.eventBanner`);
      await h.adv(200);
      await h.shot(`overlap-${tag2}-03-panel-${a}`, 250);
      await h.click(`${HS}.eventPanel.other`);
      await h.adv(200);
      await h.shot(`overlap-${tag2}-04-panel-${b}`, 250);
      await h.click(`${HS}.eventPanel.close`);
      await h.adv(100);
      await h.shot(`overlap-${tag2}-05-home-switched`, 250);
    }
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
