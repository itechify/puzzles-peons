// Progression wave 4 together (#67 daily dungeons, #68 Bounties and Feats, #69 Ragefire Chasm and the Stockade): Home with
// every dungeon open (the rank bar, the daily banner, the nine cards, six nav buttons), the list scrolled to its end, the
// Stockade's four-stage panel, the daily panel, Home with a run in progress, the Feats tab, the Fire Invasion on Ragefire's
// lava, and hit numbers over Ragefire's brightened far wall. UI scale 1.0 and 0.64. The server clock is pinned to a Monday.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_wave4.mjs [outDir=_scratch/shots-wave4]
import { launch, openDungeonLua } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-wave4';
const MON = 1795392000, H = 3600;                       // 2026-11-23, a Monday (the reset is 15:00 UTC)
const HS = 'PP_SCREEN.home';
const BS = 'PP_NS.Screens.battle._state()';
const CHAIN = ['elwynn', 'westfall', 'ragefire', 'deadmines', 'shadowfang', 'blackfathom', 'stockade', 'gnomeregan'];
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `wave4-${tag}`, { scale });
  const cell = (key) => h.lua(`for i, c in ipairs(${HS}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  try {
    await h.evaluate(`T.w().setServerTime(${MON + 18 * H}); true`);
    await h.start('murloc');
    // A veteran: every chain dungeon cleared but Gnomeregan, the Proving Grounds open, the team at 25.
    await h.lua(`local p = PP_NS.db.profile
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown" }) do p.tutorial[k] = true end
      for _, k in ipairs({ ${CHAIN.map((k) => `"${k}"`).join(', ')} }) do
        p.dungeons[k] = { unlocked = true, clears = k == "gnomeregan" and 0 or 1, best = 12 }; PP_NS.Stages.markCleared(p.dungeons[k], k)
      end
      p.dungeons.proving_grounds = { unlocked = true, clears = 0 }
      p.adventurerRank.xp = PP_NS.Rank.threshold(24) + 40
      for _, e in pairs(p.collection) do e.level = 25 end
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    const navShown = await h.lua('local n = 0 for _, b in pairs(PP_NS.UI.frame.nav.buttons) do if b:IsShown() then n = n + 1 end end return n');
    h.expect(navShown === 6, `six nav buttons (${navShown})`);
    h.expect(await h.lua(`return ${HS}.dailyBanner:IsShown()`) === true, 'the daily banner shows');
    await h.shot('wave4-01-home-veteran', 250);
    await h.shotScreen('wave4-01b-home-veteran-screen', 250);
    // The list scrolled to its end: the Stockade, Gnomeregan and the Proving Grounds.
    await h.wheel(`${HS}.list`, -1, 12);
    await h.adv(300);
    await h.shot('wave4-02-home-list-end', 250);
    const sk = await h.seekCell('stockade'); // #76: the list grew by one
    if (h.expect(sk > 0, 'the Stockade card is on screen')) {
      await h.click(`${HS}.list.cells[${sk}].stagesChip`);
      await h.unhover();
      await h.shot('wave4-03-stockade-stages', 250);
      await h.click(`${HS}.stagePanel.chip`);
      await h.unhover();
    }
    await h.wheel(`${HS}.list`, 1, 12);
    await h.adv(300);
    await h.click(`${HS}.dailyBanner`);
    await h.unhover();
    await h.shot('wave4-04-daily-panel', 250);
    await h.click(`${HS}.dailyPanel.close`);
    await h.unhover();
        h.expect(await h.evaluate("T.clickText('Bounties')"), 'Bounties opens');
    await h.adv(150);
    // The posters the inserted dungeons add to the pool, on one board.
    await h.lua(`local b = PP_NS.Bounties.board(PP_NS.db, PP_NS.UI.Data.clock())
      b.rows = { { id = "swift:ragefire", progress = 0 }, { id = "restricted:ragefire", progress = 0 }, { id = "restricted:stockade", progress = 0 } }
      PP_NS.UI.Refresh(); return 1`);
    await h.adv(150);
    await h.unhover();
    await h.shot('wave4-05a-new-posters', 250);
    h.expect(await h.evaluate("T.clickText('Feats')"), 'Feats tab');
    await h.adv(150);
    await h.unhover();
    await h.shot('wave4-05-feats', 250);
    await h.goHome();
    // The Fire Invasion (Greater) on Ragefire's lava.
    h.expect(await h.lua('return PP_NS.UI.Data.startDaily("invasion_fire_greater") ~= nil') === true, 'the Fire Invasion starts');
    await h.lua('PP_NS.UI.Show("battle"); return 1');
    await h.adv(1500);
    const tex = await h.lua(`return ${BS}.layers[1].tex:match("([%w_]+)$")`);
    h.expect(tex === 'ragefire_far', `the Fire Invasion wears Ragefire's art (${tex})`);
    await h.lua(`${BS}.hint:Hide(); return 1`);
    await h.shot('wave4-06-fire-invasion', 300);
    // Home with a run in progress: the Continue banner takes the daily banner's place.
    await h.lua('PP_NS.UI.Show("home"); return 1');
    await h.adv(300);
    await h.repaint('home');
    h.expect(await h.lua('return PP_NS.UI.current') === 'home' && await h.lua(`return ${HS}.dailyBanner:IsShown()`) === false,
      'Home with the run in progress, the daily banner gives way');
    await h.shot('wave4-07-home-run-in-progress', 250);
    await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    // Ragefire's main stage: hit numbers over the brightened far wall and the lava fall.
    await h.lua(`${openDungeonLua('ragefire')} assert(PP_NS.Game.startRun(PP_NS.db, "ragefire", 4401)); PP_NS.UI.Show("battle"); return 1`);
    await h.adv(1500);
    await h.lua(`local ns = PP_NS; local run = ns.db.run; ${BS}.hint:Hide()
      run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board); ns.Screens.battle._sync(false); return 1`);
    await h.adv(200);
    await h.drag([13, 7, 1]);
    for (const [i, ms] of [500, 250, 250, 300, 300, 300, 300, 300].entries()) {
      await h.adv(ms);
      await h.shot(`wave4-08-ragefire-hits-${i + 1}`, 0);
    }
    await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
