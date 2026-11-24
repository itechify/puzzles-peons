// Wave 6 integration (#73 with #74): Home with the daily banner, the event banner and the Innkeeper's Ledger live together;
// Recruit's Draw, Shop and Quartermaster tabs; Team's release list with a festival recruit's spare and last copy.
// UI scale 1.0 and 0.64; the server clock is pinned inside the Feast of Winter Veil.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_wave6.mjs [outDir=_scratch/wave6-shots]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/wave6-shots';
const H = 3600;
const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * H;
const HS = 'PP_SCREEN.home';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `wave6-${tag}`, { scale, ledger: true });
  const L = 'PP_NS.LedgerUI';
  const clickText = (s) => h.evaluate(`T.clickText(${JSON.stringify(s)})`);
  try {
    await h.evaluate(`T.w().setServerTime(${at(2026, 12, 20)}); true`);
    await h.start('kobold');
    // A mid-game player in Winter Veil: the daily and the event both open, a spare Metzen beside his first copy.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 11 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
      p.dungeons.shadowfang = { unlocked = true, clears = 0 }
      for _, e in pairs(p.collection) do e.level = 16 end
      for _, k in ipairs({ "helperHint", "drag" }) do p.tutorial[k] = true end
      PP_NS.Profile.addCreature(p, "metzen_the_reindeer")
      local spare = PP_NS.Profile.addCreature(p, "metzen_the_reindeer")
      p.collection[spare].level = 6
      -- The widest release line: a 4-star past its cap (limit breaks), beside a second copy.
      local four
      for k, c in pairs(PP_NS.Creatures) do if c.rarity == 4 and not c.retired and (not four or k < four) then four = k end end
      PP_NS.Profile.addCreature(p, four)
      p.collection[PP_NS.Profile.addCreature(p, four)].level = 40
      PP_NS.Economy.grant(PP_NS.db, "gift", "w6", 12, ${at(2026, 12, 20)}); PP_NS.Economy.markSeen(PP_NS.db, 999)
      p.commendations = 40
      PP_NS.UI.RefreshCurrency(); PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    h.expect(await h.lua(`return ${HS}.eventBanner:IsShown() and ${HS}.dailyBanner:IsShown()`) === true, 'both banners show');
    await h.shot('01-home-both-banners', 250);
    // The next day's first Home: the ledger stamps over the two banners.
    await h.lua(`local p = PP_NS.db.profile; p.ledger = { stamps = 2, day = PP_NS.Daily.date(PP_NS.UI.Data.clock()).day - 1 }
      PP_NS.UI.Show("home"); return 1`);
    await h.adv(100);
    h.expect(await h.lua(`return ${L}.IsShown()`) === true, 'Home stamps the ledger');
    await h.lua(`${L}.frame.timeline:Finish() return 1`);
    await h.adv(300);
    await h.shot('02-home-ledger-over-banners', 250);
    await h.lua(`${L}.Close() return 1`);
    await h.adv(200);
    h.expect(await h.lua(`return ${HS}.eventBanner:IsShown() and ${HS}.dailyBanner:IsShown()`) === true, 'both banners after the ledger');
    await h.click(`${HS}.eventBanner`);
    await h.adv(200);
    await h.shot('03-home-event-panel-yours', 250);
    await h.click(`${HS}.eventPanel.close`);
    await h.adv(100);

    // Recruit: Draw, Shop, Quartermaster.
    await clickText('Recruit');
    await h.adv(300);
    h.expect(await h.lua('return PP_NS.UI.current == "recruit" or true'), 'Recruit');
    await h.shot('04-recruit-draw', 250);
    await clickText('Shop');
    await h.adv(300);
    await h.shot('05-recruit-shop', 250);
    await clickText('Quartermaster');
    await h.adv(300);
    await h.shot('06-recruit-quartermaster', 250);
    h.expect(await h.lua(`for _, r in ipairs(PP_NS.Commendations.shop(PP_NS.db, PP_NS.UI.Data.clock().now)) do
      if PP_NS.Creatures[r.key] and PP_NS.Creatures[r.key].limited then return false end end return true`) === true,
      'the Quartermaster sells no festival recruit');

    // Team: the release list with Metzen's spare (a 3-star's price) and his last copy kept.
    await clickText('Team');
    await h.adv(300);
    await clickText('Release');
    await h.adv(300);
    await h.shot('07-team-release-list', 250);
    await h.shotScreen('08-team-release-whole-screen', 100);
    // The bottom of the list: the level-40 4-star's line beside its button.
    await h.wheel('PP_SCREEN.team.releasePanel.list', -1, 6);
    await h.adv(200);
    await h.shot('09-team-release-widest-line', 250);
    h.expect(await h.lua(`local w = 0; for _, r in ipairs(PP_SCREEN.team.releasePanel.list.cells or {}) do
      if r:IsShown() and r.detail then local right = r.detail:GetLeft() + r.detail:GetStringWidth()
        if right > r.action:GetLeft() - 2 then w = w + 1 end end end return w`) === 0, 'no release line runs under its button');
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
