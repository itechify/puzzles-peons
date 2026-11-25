// Tomes of Knowledge (#87): every new visual state, at UI scale 1 and 0.64. The Team screen's new-feature hint, Upgrades with its
// Tomes button, the Tomes panel (fresh, after feeding one, after Feed max, at the cap, after the Scribe), the Quartermaster's veteran
// stock (a tier open, one locked by rank, one sold out), the Bounty Board poster, the Faire's banner tooltip and a Results list
// with a tome drop. The server clock is pinned to the first Sunday of December 2026 (the Faire's own week).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_tomes.mjs [outDir=_scratch/shots-tomes]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-tomes';
const SUN_FAIRE = 1796515200, H = 3600;
const T = 'PP_SCREEN.team', HOME = 'PP_SCREEN.home';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `tomes-${tag}-${process.pid}`, { scale });
  try {
    await h.evaluate(`T.w().setServerTime(${SUN_FAIRE + 18 * H}); true`);
    await h.start('murloc');
    await h.setPaused(true);
    // A veteran at rank 20 with a bench creature, tomes and essences; every other system's hint is already seen.
    const uid = await h.lua(`local p = PP_NS.db.profile; p.tutorial.drag = true
      local t = p.tutorial
      for _, k in ipairs({ "assists", "badges", "upgrades", "latents", "awaken" }) do t["open_" .. k] = true; t["hint_" .. k] = true end
      for _, k in ipairs({ "ledger", "feats", "bounties", "quartermaster", "daily" }) do t["open_" .. k] = true; t["hint_" .. k] = true; t["seen_" .. k] = true end
      t.helperHint = true
      for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do
        p.dungeons[k] = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons[k], k)
      end
      local uid = PP_NS.Profile.addCreature(p, "harvest_golem"); p.collection[uid].level = 5
      p.adventurerRank = { xp = PP_NS.Rank.threshold(60), rest = 0 }
      p.items.tome_minor, p.items.tome_greater, p.items.tome_grand = 5, 2, 1
      p.items.fire_essence, p.items.holy_essence = 12, 31
      p.commendations = 1000
      PP_NS.UI.Show("team", uid); return uid`);
    await h.adv(400);
    h.expect((await h.lua(`return PP_NS.UI.Data.featureHintDue() ~= nil and PP_NS.UI.Data.featureHintDue().name`)) === 'tomes', 'the tomes hint is due');
    await h.shot('01-team-tomes-hint', 300);
    await h.lua(`PP_NS.UI.Data.featureHintDone("tomes"); ${T}:Refresh(); return 1`);
    await h.click(`${T}.upgrades`);
    await h.adv(200);
    await h.shot('02-upgrades-with-tomes-button', 300);
    await h.hover(`${T}.upgradePanel.tomes`);
    await h.shot('03-tomes-button-tooltip', 200, 340);
    await h.unhover();
    await h.click(`${T}.upgradePanel.tomes`);
    await h.adv(200);
    await h.unhover();
    await h.shot('04-tomes-panel', 300);
    await h.hover(`${T}.tomesPanel.rows[2].feedOne`);
    await h.shot('05-feed-one-tooltip', 200, 340);
    await h.unhover();
    await h.click(`${T}.tomesPanel.rows[1].feedOne`);
    await h.unhover();
    await h.shot('06-after-feed-one', 300);
    await h.click(`${T}.tomesPanel.rows[2].feedAll`);
    await h.unhover();
    await h.shot('07-after-feed-max-greater', 300);
    await h.click(`${T}.tomesPanel.scribeAll`);
    await h.unhover();
    await h.shot('08-after-scribe-max', 300);
    await h.lua(`local p = PP_NS.db.profile; local e = p.collection[${uid}]; e.level = PP_NS.Progression.levelCap(e); e.xp = 0; ${T}.tomesPanel:Refresh(); return 1`);
    await h.click(`${T}.tomesPanel.rows[3].feedOne`);
    await h.unhover();
    await h.shot('09-at-the-cap', 300);
    await h.lua(`local p = PP_NS.db.profile; p.items.tome_minor, p.items.tome_greater, p.items.tome_grand = 0, 0, 0; p.items.holy_essence, p.items.fire_essence = 3, 2
      local e = p.collection[${uid}]; e.level = 12; ${T}.tomesPanel:Refresh(); return 1`);
    await h.adv(200);
    await h.shot('10-nothing-held', 300);
    await h.click(`${T}.tomesPanel.done`);
    await h.click(`${T}.upgradePanel.done`);
    // The Quartermaster: the Minor tier open and part sold, the Greater open, the Grand locked by rank.
    await h.lua(`PP_NS.UI.Show("recruit", "quartermaster"); return 1`);
    await h.adv(400);
    await h.lua(`local f = PP_NS.UI.frame; for _, c in ipairs({ f.content:GetChildren() }) do if c:IsShown() and c.shop then PP_SCREEN.recruit = c end end return PP_SCREEN.recruit ~= nil`);
    for (let k = 0; k < 6; k++) await h.wheel('PP_SCREEN.recruit.shop', -1, 1);
    await h.unhover();
    await h.shot('11-quartermaster-veteran-stock', 300);
    const buy = async (key) => {
      const i = await h.lua(`for i, c in ipairs(PP_SCREEN.recruit.shop.cells) do if c:IsVisible() and c.item and c.item.key == "${key}" then return i end end return 0`);
      if (i) await h.click(`PP_SCREEN.recruit.shop.cells[${i}].body.buy`);
      await h.unhover();
      return i;
    };
    h.expect(await buy('tome_minor'), 'Minor row on screen');
    h.expect(await buy('tome_minor'), 'Minor row on screen again');
    h.expect(await buy('tome_minor'), 'Minor row on screen a third time');
    await h.shot('12-quartermaster-minor-sold-out', 300);
    // The Bounty Board.
    await h.lua(`PP_NS.Bounties.board(PP_NS.db, PP_NS.UI.Data.clock()); PP_NS.UI.Show("bounties"); return 1`);
    await h.adv(300);
    await h.shot('13-bounty-board-tome', 300);
    // The Faire's banner tooltip (Sunday, the Faire's own week): the Greater tier's tome.
    await h.lua(`PP_NS.UI.Show("home"); return 1`);
    await h.adv(300);
    await h.repaint('home');
    await h.hover(`${HOME}.dailyBanner`);
    await h.shot('14-faire-banner-tooltip', 250, 340);
    await h.unhover();
    // A Results list with a tome drop and the bounty tome: a Gnomeregan repeat clear.
    await h.lua(`local p = PP_NS.db.profile
      p.dungeons.gnomeregan = { unlocked = true, clears = 1 }; PP_NS.Stages.markCleared(p.dungeons.gnomeregan, "gnomeregan")
      assert(PP_NS.Game.startRun(PP_NS.db, "gnomeregan", 4410))
      PP_NS.db.run.earned.items = { "tome_greater", "fire_essence" }
      local events = {}
      PP_NS.Game._finishRun(PP_NS.db, "victory", events, { now = PP_NS.UI.Data.clock() })
      PP_NS.UI.Show("results"); return 1`);
    await h.adv(9000);
    await h.shot('15-results-with-a-tome', 300);
  } catch (e) {
    console.log('ERROR', e.message);
    failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
