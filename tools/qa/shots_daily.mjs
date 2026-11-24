// Daily dungeons (#67): the Home banner and its panel for every day of the week, locked, part open and fully open, their
// tooltips, the Faire's own week, a daily run's first floor and boss floor for each daily (its enemies on its borrowed
// scenery), a daily result, and Home with a daily run in progress. UI scale 1.0 and 0.64. The server clock is pinned.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_daily.mjs [outDir=_scratch/shots-daily]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-daily';
const MON = 1795392000, DAY = 86400, H = 3600;          // 2026-11-23, a Monday (the reset is 15:00 UTC)
const FAIRE_SUN = 1796515200;                            // 2026-12-06, the first Sunday of December
const KEYS = ['invasion_fire', 'invasion_frost', 'invasion_nature', 'invasion_holy', 'invasion_shadow', 'treasure_vault', 'darkmoon_faire'];
const DAYS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const H_ = 'PP_SCREEN.home';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `daily-${tag}`, { scale });
  const at = (t) => h.evaluate(`T.w().setServerTime(${t}); true`);
  const panelOpen = async () => (await h.lua(`return ${H_}.dailyPanel ~= nil and ${H_}.dailyPanel:IsShown()`)) === true;
  const open = async () => { if (!(await panelOpen())) { await h.click(`${H_}.dailyBanner`); await h.unhover(); } };
  const close = async () => { if (await panelOpen()) { await h.click(`${H_}.dailyPanel.close`); await h.unhover(); } };
  try {
    await at(MON + 18 * H);
    await h.start('kobold');
    await h.lua(`local p = PP_NS.db.profile; p.tutorial.helperHint = true; p.tutorial.drag = true
      p.dungeons.elwynn = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
      p.dungeons.westfall = { unlocked = true, clears = 0 }
      for _, e in pairs(p.collection) do e.level = 8 end; PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    // Before Westfall: the banner says what opens the daily.
    h.expect(await h.lua(`return ${H_}.dailyBanner:IsShown()`) === true, 'the banner shows after the first Elwynn clear');
    await h.shot('daily-01-locked-banner', 250);
    await open();
    await h.shot('daily-02-locked-panel', 250);
    await h.hover(`${H_}.dailyPanel.rows[1]`);
    await h.shot('daily-03-locked-row-tooltip', 200, 340);
    await h.unhover();
    await close();
    // Westfall cleared: Lesser open, Greater locked.
    await h.lua(`local p = PP_NS.db.profile; p.dungeons.westfall.clears = 1; PP_NS.Stages.markCleared(p.dungeons.westfall, "westfall")
      p.dungeons.deadmines = { unlocked = true, clears = 0 }; for _, e in pairs(p.collection) do e.level = 10 end; return 1`);
    await h.goHome();
    await h.shot('daily-04-open-banner', 250);
    await h.hover(`${H_}.dailyBanner`);
    await h.shot('daily-05-banner-tooltip', 200, 340);
    await h.unhover();
    await open();
    await h.shot('daily-06-panel-lesser-open', 250);
    await h.hover(`${H_}.dailyPanel.rows[1]`);
    await h.shot('daily-07-lesser-row-tooltip', 200, 340);
    await h.hover(`${H_}.dailyPanel.rows[2]`);
    await h.shot('daily-08-greater-locked-tooltip', 200, 340);
    await h.hover(`${H_}.dailyPanel.days[4]`);
    await h.shot('daily-09-week-day-tooltip', 200, 340);
    await h.unhover();
    // A Lesser run from the panel: the battle, then a win's result.
    await h.click(`${H_}.dailyPanel.rows[1].start`);
    await h.adv(1500);
    h.expect(await h.lua('local r = PP_NS.db.run; return r and r.dungeon') === 'invasion_fire_lesser', 'Start plays the Lesser Fire Invasion');
    await h.shot('daily-10-fire-lesser-battle', 300);
    await h.goHome();
    await h.shot('daily-11-home-run-in-progress', 250);
    await h.lua(`local run = PP_NS.db.run; for _, e in ipairs(run.enemies) do e.hp = 0; e.dead = true end
      run.floor = run.floors; run.turn = 5; run.earned.items = { "fire_essence", "fire_essence", "idol_of_awakening" }
      local events = {}; PP_NS.Game._finishRun(PP_NS.db, "victory", events, { now = PP_NS.UI.Data.clock() }); PP_NS.UI.Show("results"); return 1`);
    await h.adv(4000);
    await h.shot('daily-12-fire-lesser-result', 400);
    h.expect(await h.lua(`local r = PP_NS.db.lastResult; for _, g in ipairs(r.currency and r.currency.grants or {}) do
      if g.source == "firstClear" then return g.amount end end return 0`) === 1, "the result pays the daily's Candle");
    await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // A veteran: both tiers open, every day of the week, then the Faire's own week.
    await h.lua(`local p = PP_NS.db.profile; p.dungeons.shadowfang = { unlocked = true, clears = 1 }
      for _, e in pairs(p.collection) do e.level = 20 end; return 1`);
    for (let wd = 1; wd <= 7; wd++) {
      await at(MON + (wd - 1) * DAY + 18 * H);
      await h.goHome();
      await close();
      await h.goHome();
      if (wd === 6) await h.shot('daily-13-sat-banner', 250);
      await open();
      await h.shot(`daily-${String(13 + wd).padStart(2, '0')}-${DAYS[wd - 1]}-panel`, 250);
    }
    await at(FAIRE_SUN + 18 * H);
    await h.goHome();
    await close();
    await h.goHome();
    await h.shot('daily-21-faire-week-banner', 250);
    await open();
    await h.shot('daily-22-faire-week-panel', 250);
    await close();
    // A Faire win in its own week, plain and Rested: Results' XP line and its tooltip.
    for (const rested of [false, true]) {
      await h.lua(`local r = PP_NS.db.profile.adventurerRank; if r then r.rest = ${rested ? '8 * 3600' : '0'} end
        assert(PP_NS.UI.Data.startDaily("darkmoon_faire_lesser")); local run = PP_NS.db.run
        for _, e in ipairs(run.enemies) do e.hp = 0; e.dead = true end; run.floor = run.floors; run.turn = 6
        run.earned.xp = 80
        local events = {}; PP_NS.Game._finishRun(PP_NS.db, "victory", events, { now = PP_NS.UI.Data.clock() }); PP_NS.UI.Show("results"); return 1`);
      await h.adv(4000);
      const name = rested ? 'daily-22c-faire-result-rested' : 'daily-22a-faire-result';
      await h.shot(name, 400);
      await h.lua('for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.xpTip then PP_RES = c end end return 1');
      await h.hover('PP_RES.xpTip');
      await h.shot(name + '-xp-tooltip', 200, 340);
      await h.unhover();
      const tip = await h.lua('return PP_NS.db.lastResult.dailyXpMult');
      h.expect(tip === 3, `the Faire week result carries x3 (${tip})`);
      await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    }
    // Each daily's first floor and boss floor, Greater tier, on its own day.
    for (let wd = 1; wd <= 7; wd++) {
      const key = KEYS[wd - 1] + '_greater';
      await at(MON + (wd - 1) * DAY + 18 * H);
      const ok = await h.lua(`return PP_NS.UI.Data.startDaily("${key}") ~= nil`);
      h.expect(ok === true, `${key} starts on its day`);
      await h.lua('PP_NS.UI.Show("battle"); return 1');
      await h.adv(1500);
      await h.shot(`daily-${String(23 + (wd - 1) * 2)}-${DAYS[wd - 1]}-greater-floor1`, 300);
      await h.lua(`local run = PP_NS.db.run; run.floor = run.floors
        local rng = PP_NS.RNG.new(run.rng); local evs = {}; PP_NS.Run.spawnFloor(run, rng, evs, false); run.rng = rng.state
        PP_NS.Profile.markEnemiesSeen(PP_NS.db.profile, run.enemies); PP_NS.UI.Show("home"); PP_NS.UI.Show("battle"); return 1`);
      await h.adv(1500);
      await h.shot(`daily-${String(24 + (wd - 1) * 2)}-${DAYS[wd - 1]}-greater-boss`, 300);
      await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    }
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
