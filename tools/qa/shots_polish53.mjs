// Screenshots for #53: a fresh save's Team screen with the late systems closed, the first-time hints as each system
// opens, the assist picker with the collection bar and its empty state, the latent panel with labels and its empty
// state, the Upgrades panel with one stat number, the Team header's awakening count, Train refused in a run, and a
// Results whose news lines fold into one with a tooltip. Real clicks; Lua only sets up state (marked forced).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_polish53.mjs [outDir] [scale=1]
import { launch } from './shots_harness.mjs';
import { openDungeonLua } from './shots_harness.mjs';
const scale = process.argv[3] || '1';
const h = await launch(process.argv[2] || ('_scratch/shots-polish53' + (scale === '1' ? '' : '-064')), 'polish53-' + scale.replace('.', ''));
const TM = 'PP_SCREEN.team';
try {
  await h.start('kobold');
  if (scale !== '1') { await h.lua(`PuzzlesPeonsDB.window.scale = ${scale}; PP_NS.UI.ApplyWindow(true); return 1`); await h.sleep(200); }
  await h.setPaused(true);
  await h.lua('PP_NS.UI.Show("team"); return 1'); await h.adv(200); await h.unhover();
  await h.shot('01-team-fresh-closed', 150);
  // Forced: the Elwynn clear (the first badge), with the helper hint already seen so the badge hint is next.
  await h.lua(`local p = PP_NS.db.profile; p.dungeons.elwynn = { unlocked = true, clears = 1 }; p.medals.elwynn = { cleared = true }
    p.tutorial.helperHint = true; PP_NS.UI.Refresh(); return 1`);
  await h.adv(150); await h.shot('02-team-badges-open-hint', 150);
  await h.click(`${TM}.helperHint.dismiss`); await h.adv(150);
  // Forced: a material, a token and the Westfall clear.
  await h.lua(`local p = PP_NS.db.profile; p.items.fire_essence = 1; p.items.latent_hp = 1; p.dungeons.westfall = { unlocked = true, clears = 1 }; PP_NS.UI.Refresh(); return 1`);
  await h.adv(150); await h.shot('03-team-all-open-upgrades-hint', 150);
  await h.click(`${TM}.helperHint.dismiss`); await h.adv(100); await h.shot('04-team-latents-hint', 100);
  await h.click(`${TM}.helperHint.dismiss`); await h.adv(100); await h.shot('05-team-assists-hint', 100);
  await h.click(`${TM}.helperHint.dismiss`); await h.adv(100); await h.unhover(); await h.shot('06-team-all-open-no-hint', 100);
  // The assist picker on a team with no outsider: the empty state and the collection bar.
  await h.click(`${TM}.slots[1]`); await h.adv(150); await h.click(`${TM}.tactics.assist`); await h.adv(200); await h.unhover(); await h.shot('07-assist-picker-empty', 100); // #110: one Assists button for the selected slot
  await h.evaluate(`T.clickText('Done')`); await h.adv(100);
  // The latent panel with one token, labels under the icons by kind; then with no token at all.
  await h.click(`${TM}.detail.latent`); await h.adv(200); await h.unhover(); await h.shot('08-latent-panel-labels', 100);
  await h.lua('PP_NS.db.profile.items.latent_hp = nil; PP_SCREEN.team.latentPanel:Refresh(); return 1'); await h.adv(100);
  await h.shot('09-latent-panel-empty', 100);
  await h.evaluate(`T.clickText('Done')`); await h.adv(100);
  // A late team (forced): a full team, an evolved leader with awakenings, plus points and a latent token, two assists
  // and a badge: the header count, the stat tooltip and the Upgrades panel's one number.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for key, it in pairs(ns.Items) do p.items[key] = (it.kind == "material") and 40 or (it.kind == "latent" and 3 or 1) end
    for i, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 4, best = 14 + i }; p.medals[k] = { cleared = true } end
    local function give(k, lv) local uid = ns.Profile.addCreature(p, k, 0); p.collection[uid].level = lv; return uid end
    local lead = give("hogger_ascended", 40); local e = p.collection[lead]; e.limitBreak = 10; e.plus = { hp = 30, atk = 30, rcv = 30 }
    e.latents = { "latent_killer_beast", "latent_hp", "latent_resist_bind" }
    local t = p.teams[p.activeTeam]
    t[1], t[2], t[3], t[4], t[5] = lead, give("shadowfang_moonwalker", 20), give("murloc_forager", 20), give("gnome_surveyor", 20), give("twilight_flamecaller", 20)
    local wolf, miner = give("timber_wolf", 15), give("kobold_miner", 15)
    assert(ns.Game.setAssist(ns.db, p.activeTeam, 1, wolf)); assert(ns.Game.setAssist(ns.db, p.activeTeam, 2, miner))
    assert(ns.Game.setTeamBadge(ns.db, p.activeTeam, "quick_start"))
    p.gold = 250000; PP_LEAD = lead; ns.UI.Show("team", lead); return 1`);
  await h.adv(200); await h.unhover(); await h.shot('10-team-late-everything', 150);
  await h.hover(`${TM}.awaken`); await h.adv(150); await h.shot('11-header-awakenings-tooltip', 80, 340); await h.unhover();
  await h.hover(`${TM}.detail.statsHit`); await h.adv(150); await h.shot('12-detail-stats-tooltip', 80, 340); await h.unhover();
  await h.click(`${TM}.upgrades`); await h.adv(200); await h.unhover(); await h.shot('13-upgrades-panel', 100);
  await h.hover(`${TM}.upgradePanel.summaryHit`); await h.adv(150); await h.shot('14-upgrades-stats-tooltip', 80, 340); await h.unhover();
  await h.evaluate(`T.clickText('Done')`); await h.adv(100);
  await h.click(`${TM}.slots[1]`); await h.adv(150); await h.click(`${TM}.tactics.assist`); await h.adv(200); await h.unhover(); await h.shot('15-assist-picker-late', 100);
  await h.evaluate(`T.clickText('Done')`); await h.adv(100);
  await h.click(`${TM}.tactics.badge`); await h.adv(200); await h.unhover(); await h.shot('16-badge-picker', 100);
  await h.evaluate(`T.clickText('Done')`); await h.adv(100);
  // Train during a run: off, with the shared refusal.
  await h.lua(`${openDungeonLua('elwynn')} assert(PP_NS.Game.startRun(PP_NS.db, "elwynn", 53)); PP_NS.UI.Show("team", PP_LEAD); return 1`);
  await h.adv(200);
  await h.lua(`local p = PP_NS.db.profile; local t = p.teams[1]; p.collection[t[3]].level = 10; p.gold = 250000; PP_NS.UI.Show("team", t[3]); return 1`); await h.adv(150);
  await h.hover(`${TM}.detail.train`); await h.adv(150); await h.shot('17-train-in-run-tooltip', 80, 340); await h.unhover();
  await h.click(`${TM}.detail.train`); await h.adv(150); await h.shot('18-train-in-run-click', 100);
  await h.lua('PP_NS.Game.abandonRun(PP_NS.db); return 1');
  // Results with more news than lines (forced fixture): the fold line and its tooltip.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; local team = p.teams[p.activeTeam]
    ns.db.lastResult = { result = "victory", runId = "shot53", dungeon = "gnomeregan", floor = 6, floors = 6, turns = 14, hp = 1200, maxHp = 2000,
      xp = 2390, gold = 1730, firstClear = true, unlocked = nil, levelUps = {}, recruits = {},
      items = { "thermaplugg_gyro_core", "frost_essence", "holy_essence", "frost_essence", "latent_hp", "latent_killer_naga" },
      recap = { bestCombo = 5, totalDamage = 9000, bestHit = 2000, lowestHp = 400 }, camp = { xp = 36, count = 2, levelUps = {} },
      medals = { { id = "cleared", name = "Cleared", gold = 300, dungeon = "gnomeregan" }, { id = "swift", name = "Swift", gold = 450, dungeon = "gnomeregan" } },
      medalsMissed = {}, supplies = { used = {}, returned = {} },
      currency = { total = 6, balance = 38, grants = { { source = "firstClear", amount = 3, detail = "gnomeregan" }, { source = "medal", amount = 1, detail = "gnomeregan:cleared" }, { source = "daily", amount = 2 } } } }
    ns.UI.Show("results"); return 1`);
  await h.adv(9000); await h.unhover(); await h.shot('19-results-folded-news', 100);
  const idx = await h.lua(`local R; for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.news then R = c end end
    PP_SCREEN.results = R
    for i, l in ipairs(R and R.news or {}) do if l:IsVisible() and l.text:GetText():find("^Also:") then return i end end return 0`);
  if (idx) { await h.hover(`PP_SCREEN.results.news[${idx}]`); await h.adv(150); await h.shot('20-results-fold-tooltip', 80, 340); await h.unhover(); }
  else h.expect(false, 'the folded news line is on the Results screen');
  const errs = await h.evaluate('T.errors()');
  h.expect(!errs || errs.length === 0, 'no Lua errors: ' + JSON.stringify(errs));
  process.exitCode = await h.close() ? 1 : 0;
} catch (e) { h.kill(); throw e; }
