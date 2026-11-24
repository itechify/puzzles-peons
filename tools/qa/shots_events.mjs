// The Innkeeper's Ledger and the holiday events (#73): the ledger's stamp mid-fall and landed, a day-7 page, the event
// banner beside the daily one (and before Westfall), each festival's panel, a battle on an event stage (the Greench's
// gift-wrapped orbs) and its Results. UI scale 1.0 and 0.64. The server clock is pinned inside each festival.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_events.mjs [outDir=_scratch/shots-events]
import { launch, openDungeonLua } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-events';
const H = 3600, DAY = 86400;
const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * H;
const HS = 'PP_SCREEN.home';
const FEST = [['hallows_end', at(2026, 10, 25)], ['winter_veil', at(2026, 12, 20)], ['lunar_festival', at(2027, 2, 10)]];
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `events-${tag}`, { scale, ledger: true });
  const L = 'PP_NS.LedgerUI';
  try {
    await h.evaluate(`T.w().setServerTime(${at(2026, 12, 20)}); true`);
    await h.start('kobold');
    // The starter's first Home stamped day 1 (the harness's screen grab has closed its page since): the page as it stands.
    h.expect(await h.lua('return PP_NS.db.profile.ledger and PP_NS.db.profile.ledger.stamps') === 1, 'the first Home stamps day 1');
    h.expect(await h.lua(`return ${L}.Show()`) === true, 'the page opens without a stamp');
    await h.shot('ledger-01-first-day', 200);
    await h.lua(`${L}.Close() return 1`);
    // Day 4 the next morning: the stamp mid-fall, at the thud and landed.
    await h.setPaused(true);
    await h.lua(`local p = PP_NS.db.profile; p.ledger = { stamps = 3, day = PP_NS.Daily.date(PP_NS.UI.Data.clock()).day - 1 }
      PP_NS.UI.Show("home"); return 1`);
    await h.adv(50);
    h.expect(await h.lua(`return ${L}.IsShown()`) === true, 'Home stamps the next day');
    await h.adv(560);
    await h.shot('ledger-02-stamp-falling', 100);
    await h.adv(200);
    await h.shot('ledger-03-stamp-thud', 100);
    await h.adv(1500);
    await h.shot('ledger-04-stamped', 100);
    await h.setPaused(false);
    await h.lua(`${L}.Close() return 1`);
    // Day 7: the Candle.
    await h.lua(`local p = PP_NS.db.profile; p.ledger = { stamps = 6, day = PP_NS.Daily.date(PP_NS.UI.Data.clock()).day - 1 }
      ${L}.Check(); ${L}.frame.timeline:Finish(); return 1`);
    await h.shot('ledger-05-day-seven', 200);
    await h.lua(`${L}.Close() return 1`);

    // Home before Westfall: the daily and the event both say what opens them.
    await h.lua(`local p = PP_NS.db.profile; ${openDungeonLua('elwynn')}; p.dungeons.elwynn.clears = 1; p.dungeons.westfall = { unlocked = true, clears = 0 }
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    await h.shot('events-01-home-before-westfall', 250);
    // A mid-game player during Winter Veil: both banners up, side by side.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "westfall", "ragefire", "deadmines" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 11 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      p.dungeons.shadowfang = { unlocked = true, clears = 0 }
      for _, e in pairs(p.collection) do e.level = 16 end
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    h.expect(await h.lua(`return ${HS}.eventBanner:IsShown() and ${HS}.dailyBanner:IsShown()`) === true, 'both banners show');
    await h.shot('events-02-home-banners', 250);
    await h.hover(`${HS}.eventBanner`);
    await h.adv(200);
    await h.shot('events-03-banner-tooltip', 150, 260);
    await h.unhover();
    await h.click(`${HS}.eventBanner`);
    await h.adv(200);
    h.expect(await h.lua(`return ${HS}.eventPanel and ${HS}.eventPanel:IsShown()`) === true, 'the banner opens the event panel');
    await h.shot('events-04-panel-winter-veil', 250);
    // The first stage won this year: its tick and the next stage open.
    await h.lua(`local p = PP_NS.db.profile; p.dungeons.event_winter_veil = { unlocked = true, clears = 0, stages = { snowy_road = { clears = 1, best = 6 } } }
      p.events = { winter_veil = { year = 2026, won = { snowy_road = true } } }
      PP_NS.UI.Refresh(); return 1`);
    await h.adv(200);
    if (!await h.lua(`return ${HS}.eventPanel:IsShown()`)) await h.click(`${HS}.eventBanner`);
    await h.adv(200);
    await h.shot('events-05-panel-stage-won', 250);
    await h.hover(`${HS}.eventPanel.rows[3]`);
    await h.adv(200);
    await h.shot('events-06-stage-tooltip', 150, 260);
    await h.unhover();
    // The Greench's lair: the boss's gift-wrapped orbs.
    await h.lua(`local p = PP_NS.db.profile; PP_NS.Stages.markCleared(p.dungeons.event_winter_veil, "event_winter_veil")
      for _, e in pairs(p.collection) do e.level = 22 end
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown" }) do p.tutorial[k] = true end
      local run = assert(PP_NS.Game.startRun(PP_NS.db, "event_winter_veil", 7301, { now = PP_NS.UI.Data.clock() }))
      return 1`);
    await h.lua(`local ns = PP_NS
      for _ = 1, 3 do
        for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
        ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path, ns.UI.Data.clock())
      end
      ns.UI.Show("battle"); return 1`);
    await h.adv(2500);
    h.expect(await h.lua('return PP_NS.db.run and PP_NS.db.run.floor') === 4, 'the boss floor');
    await h.shot('events-07-battle-greench', 300);
    await h.lua(`local ns = PP_NS
      while ns.db.run do
        for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if e.boss then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
        ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path, ns.UI.Data.clock())
      end
      ns.UI.Show("results"); return 1`);
    await h.adv(6000);
    const gift = await h.lua('local r = PP_NS.db.lastResult; return r and r.eventGift and r.eventGift.name or ""');
    h.expect(gift === 'Gaily Wrapped Present', `the win brings a present (${gift})`);
    await h.shot('events-08-results', 300);
    await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // The other two festivals' panels.
    for (const [key, t] of [FEST[0], FEST[2]]) {
      await h.evaluate(`T.w().setServerTime(${t}); true`);
      await h.lua(`${L}.AUTO = false; PP_NS.UI.Refresh() return 1`);
      await h.goHome();
      await h.shot(`events-09-home-${key}`, 250);
      await h.click(`${HS}.eventBanner`);
      await h.adv(200);
      await h.shot(`events-10-panel-${key}`, 250);
      await h.click(`${HS}.eventPanel.close`);
      await h.adv(100);
      // The festival's painted stage in the battle window: its first stage, then back home.
      const first = { hallows_end: 'agamand_mills', lunar_festival: 'nighthaven' }[key];
      await h.lua(`assert(PP_NS.Game.startRun(PP_NS.db, "event_${key}", 7302, { now = PP_NS.UI.Data.clock(), stage = "${first}" }))
        PP_NS.UI.Show("battle"); return 1`);
      await h.adv(2500);
      await h.shot(`events-12-battle-${key}`, 300);
      await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
      await h.goHome();
    }
    // No event today: the daily banner has the row to itself again.
    await h.evaluate(`T.w().setServerTime(${at(2026, 11, 24)}); true`);
    await h.lua('PP_NS.UI.Refresh() return 1');
    await h.goHome();
    h.expect(await h.lua(`return ${HS}.eventBanner:IsShown()`) === false, 'no event banner outside the windows');
    await h.shot('events-11-home-no-event', 250);
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
