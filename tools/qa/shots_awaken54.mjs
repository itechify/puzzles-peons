// Screenshots for #54 (awakenings start locked): a new starter's locked chips and their tooltips, the one-time hint with the
// first Idol of Awakening, the Upgrades panel's Awaken row at 0/3, 1/3 and (max), the lit and split chips, an evolved form
// at 3/5, a Results screen with the idol line and a duplicate's unlock line (and the recruit tile's tooltip), the Book's
// awakenings line for a creature you do not own, and the idol row in the Candle shop. Real clicks; Lua only sets up state.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_awaken54.mjs [outDir] [scale=1]
import { launch } from './shots_harness.mjs';
const scale = process.argv[3] || '1';
const h = await launch(process.argv[2] || ('_scratch/shots-awaken54' + (scale === '1' ? '' : '-064')), 'awaken54-' + scale.replace('.', ''));
const TM = 'PP_SCREEN.team';
const UP = `${TM}.upgradePanel`;
try {
  await h.start('murloc');
  if (scale !== '1') { await h.lua(`PuzzlesPeonsDB.window.scale = ${scale}; PP_NS.UI.ApplyWindow(true); return 1`); await h.sleep(200); }
  await h.setPaused(true);
  await h.lua('PP_NS.db.profile.tutorial.helperHint = true; PP_NS.UI.Show("team", PP_NS.db.profile.teams[1][1]); return 1'); await h.adv(200); await h.unhover();
  await h.shot('01-team-new-starter-locked', 150);
  await h.hover(`${TM}.detail.awaken.chips[1]`); await h.adv(150); await h.shot('02-locked-chip-tooltip', 80, 340); await h.unhover();
  await h.hover(`${TM}.slots[1]`); await h.adv(150); await h.shot('03-creature-tooltip-0of3', 80, 340); await h.unhover();
  // State: four idols, as won runs pay them. The Upgrades button and the one-time hint appear.
  await h.lua('PP_NS.db.profile.items.idol_of_awakening = 4; PP_NS.UI.Refresh(); return 1'); await h.adv(150);
  await h.shot('04-team-first-idol-hint', 100);
  await h.click(`${TM}.helperHint.dismiss`); await h.adv(100);
  await h.click(`${TM}.upgrades`); await h.adv(200); await h.unhover(); await h.shot('05-upgrades-awaken-row-0of3', 100);
  await h.click(`${UP}.awaken`); await h.adv(150); await h.unhover(); await h.shot('06-upgrades-awaken-1of3', 100);
  await h.hover(`${UP}.awakenNextHit`); await h.adv(150); await h.shot('07-next-awakening-tooltip', 80, 340); await h.unhover();
  await h.click(`${UP}.awaken`); await h.adv(100); await h.click(`${UP}.awaken`); await h.adv(150); await h.unhover();
  await h.shot('08-upgrades-awaken-max', 100);
  await h.evaluate(`T.clickText('Done')`); await h.adv(100); await h.unhover();
  await h.shot('09-team-chips-lit', 100);
  // The forager with one of three.
  await h.lua(`local p = PP_NS.db.profile; p.collection[p.teams[1][2]].awoken = 1; PP_NS.UI.Show("team", p.teams[1][2]); return 1`); await h.adv(150); await h.unhover();
  await h.shot('10-team-chips-split', 100);
  // The leader evolved (state): the Tidecaller keeps 3 of its 5.
  await h.lua(`local p = PP_NS.db.profile; local e = p.collection[p.teams[1][1]]; e.level = 12; p.items.foe_reaper_core = 1; p.gold = 5000
    PP_NS.UI.Show("team", e.uid); return 1`); await h.adv(150);
  // (The scenario awaken54 evolves through the Evolve button and its confirm; here the commit is state.)
  await h.lua('local p = PP_NS.db.profile; assert(PP_NS.Game.evolve(PP_NS.db, p.teams[1][1])); PP_NS.UI.Show("team", p.teams[1][1]); return 1'); await h.adv(200); await h.unhover();
  await h.shot('11-evolved-3of5', 100);
  await h.hover(`${TM}.slots[1]`); await h.adv(150); await h.shot('12-evolved-tooltip-3of5', 80, 340); await h.unhover();
  // Results (forced fixture): a repeat win with three idols and a duplicate that unlocked the forager's second awakening.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; local fu = p.teams[1][2]; p.collection[fu].awoken = 2
    ns.db.lastResult = { result = "victory", runId = "shot54", dungeon = "westfall", floor = 5, floors = 5, turns = 12, hp = 900, maxHp = 1400,
      xp = 470, gold = 205, firstClear = false, levelUps = {},
      recruits = { { uid = fu, key = "murloc_forager", duplicate = true, skill = 1, cdFrom = 4, cdTo = 3, awokenFrom = 1, awokenTo = 2,
        awakening = ns.Creatures.murloc_forager.awakenings[2] } },
      items = { "idol_of_awakening", "idol_of_awakening", "fire_essence", "idol_of_awakening" },
      recap = { bestCombo = 5, totalDamage = 9000, bestHit = 2000, lowestHp = 400 }, camp = { xp = 141, count = 0, levelUps = {} },
      medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} } }
    ns.UI.Show("results"); return 1`);
  await h.adv(9000); await h.unhover(); await h.shot('13-results-idols-and-unlock', 100);
  await h.lua(`local R; for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.news then R = c end end
    PP_SCREEN.results = R; return 1`);
  await h.hover('PP_SCREEN.results.recruits[1].card'); await h.adv(150); await h.shot('14-results-recruit-tooltip', 80, 340); await h.unhover();
  await h.lua('PP_NS.Game.ackResult(PP_NS.db); return 1');
  // The Book: the forager (owned, 2 of 3 unlocked; a creature you have not recruited shows no details at all), then its tooltip.
  await h.lua(`local p = PP_NS.db.profile; PP_NS.Profile.markSeen(p, "water_elemental"); p.seen.water_elemental = true
    p.dungeons.westfall = { unlocked = true, clears = 1 }
    PP_NS.UI.Show("book"); local B; for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.detail and c.grid then B = c end end
    PP_SCREEN.book = B; return 1`); await h.adv(200);
  await h.lua(`local B = PP_SCREEN.book; if B.Select then B:Select("murloc_forager") elseif B.ShowDetail then B:ShowDetail("murloc_forager") end return 1`); await h.adv(200); await h.unhover();
  await h.shot('15-book-awakenings-line', 100);
  await h.hover('PP_SCREEN.book.detail.awaken.chips[3]'); await h.adv(150); await h.shot('16-book-locked-chip-tooltip', 80, 340); await h.unhover();
  // Recruit > Shop: the idol under Upgrades.
  await h.lua('PP_NS.UI.Show("recruit"); return 1'); await h.adv(200);
  await h.evaluate(`T.clickText('Shop')`); await h.adv(200);
  await h.lua(`local R; for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.shop then R = c end end
    PP_SCREEN.recruit = R; if R and R.shop and R.shop.list and R.shop.list.ScrollTo then R.shop.list:ScrollTo(99) end return 1`); await h.adv(150);
  await h.wheel && await h.wheel('PP_SCREEN.recruit.shop', -1, 6); await h.adv(150); await h.unhover();
  await h.shot('17-shop-idol-row', 100);
  const errs = await h.evaluate('T.errors()');
  h.expect(!errs || errs.length === 0, 'no Lua errors: ' + JSON.stringify(errs));
  process.exitCode = await h.close() ? 1 : 0;
} catch (e) { h.kill(); throw e; }
