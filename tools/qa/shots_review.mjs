// The presentation fixes of the integration review (#52): the Candles line and the "Material:" lines on Results, medal
// chips that keep their gold, the Proving Grounds card with the next rank and its tooltip, the gold and Candle
// tooltips with the five materials, the Upgrades panel with all five counts, the Evolve tooltip of a creature with
// no further form, the Book's "branch not taken" and "Evolve X to see" pages, the guild helpers panel, the shop's
// Materials section, and in battle: team chips with their own icons, card tooltips for a delayed skill, a changed
// colour and a swapped leader, the threshold absorb plate, and the flood counter beside a padlock.
// Real clicks and hovers; Lua sets up the profile, a result fixture or a forced battle state (each says so).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_review.mjs [outDir=_scratch/shots-review]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-review', 'review');
const H = 'PP_SCREEN.home';
const TM = 'PP_SCREEN.team';
const RES = 'PP_SCREEN.results';
const BS = 'PP_NS.Screens.battle._state()';
const nav = async (key) => { await h.click(`PuzzlesPeonsFrame.nav.buttons.${key}`); await h.adv(250); await h.unhover(); };
const clickText = (s, nth = 0) => h.evaluate(`T.clickText(${JSON.stringify(s)}, ${nth})`);
const homeCell = async (key) => {
  const find = () => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  // #86: a grouped list can put a card more than 14 rows away; wheel at most once per row (as lib.mjs homeCell does).
  const rows = await h.lua(`return #${H}.list.items`);
  for (let k = 0; k < rows && !(await find()); k++) {
    // Wheel toward the card: up when it sits above the cards on screen, else down.
    const dir = await h.lua(`local l = ${H}.list
      for i, d in ipairs(l.items) do if PP_NS.UI.Data.dungeonKey(d) == "${key}" then return (i - 1 < l.offset) and 1 or -1 end end return 0`);
    if (!dir) break;
    await h.wheel(`${H}.list`, dir, 1);
  }
  await h.unhover();
  return find();
};
const inject = (text, sender) => h.evaluate(`(() => { const w = window.emu.world; w.receiveAddonMessage([...w.addonPrefixes][0] || 'PzlPeons', ${JSON.stringify(text)}, 'GUILD', ${JSON.stringify(sender)}); w.advance(1100); return true; })()`);

// A result the core would write (shots_ranked does the same), shown with the reveal finished.
async function presentResult(name, fields) {
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    local team = p.teams[p.activeTeam]
    PP_FIXTURE_N = (rawget(_G, "PP_FIXTURE_N") or 900) + 1
    local r = { result = "victory", runId = "r" .. PP_FIXTURE_N, dungeon = "blackfathom", floor = 6, floors = 6, turns = 14,
      hp = 2310, maxHp = 3120, xp = 1410, gold = 630, firstClear = false, levelUps = {}, recruits = {}, items = {},
      recap = { bestCombo = 7, totalDamage = 61234, bestHit = 9100, lowestHp = 640,
        mvp = { slot = 1, key = p.collection[team[1]].key, uid = team[1], damage = 22209 } },
      camp = { xp = 423, count = 5, levelUps = {} }, medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} } }
    ${fields}
    ns.db.lastResult = r
    ns.UI.Show("results"); return 1`);
  await h.sleep(300);
  await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Present then PP_SCREEN.results = c end end
    PP_SCREEN.results.timeline:Finish(); return 1`);
  await h.unhover();
  const room = await h.lua(`return ${RES}.layout.room`);
  console.log(`  ${name}: room above the buttons ${room} px`);
  h.expect(room >= 0, `${name}: every section fits above the buttons (room ${room})`);
  await h.shot(name, 250);
}

try {
  await h.start('kobold');
  await h.setPaused(true);
  await h.evaluate('T.w().setServerTime(1795017600); true');
  // The late profile: every base creature at its cap, materials, trophies, gold, Candles, every dungeon cleared.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for k, c in pairs(ns.Creatures) do
      if not c.retired and not c.evolvedFrom then
        local e = ns.Profile.findByKey(p, k)
        local uid = e and e.uid or ns.Profile.addCreature(p, k, 0)
        p.collection[uid].level = ns.Progression.maxLevel(k)
        ns.Profile.markSeen(p, k)
      end
    end
    p.items.fire_essence, p.items.frost_essence, p.items.nature_essence, p.items.holy_essence, p.items.shadow_essence = 23, 4, 38, 0, 112
    for key, it in pairs(ns.Items) do if it.kind ~= "material" then p.items[key] = 1 end end
    p.medals = p.medals or {}
    for i, k in ipairs(ns.DungeonOrder) do
      p.dungeons[k] = { unlocked = true, clears = 4, best = 14 + i }
      p.medals[k] = { cleared = true }
    end
    p.dungeons.proving_grounds = { unlocked = true, clears = 0 }
    p.medals.proving_grounds = nil
    p.gold = 12345
    for _, k in ipairs({ "helperHint", "drag", "active", "bind", "comboShield", "absorb", "blight", "target", "enhanced", "flood", "locks" }) do p.tutorial[k] = true end
    ns.Economy.grant(ns.db, "gift", "review", 37, 1795017600); ns.Economy.markSeen(ns.db, 999)
    ns.UI.RefreshCurrency(); ns.UI.Refresh(); return 1`);
  await h.goHome();

  // ---- Item 14: the Proving Grounds card before a scored win, its tooltip, and with a best rank.
  let pg = await homeCell('proving_grounds');
  h.expect(pg > 0, 'the Proving Grounds card is listed');
  await h.shot('review-01-proving-card-unscored', 250);
  await h.hover(`${H}.list.cells[${pg}]`);
  await h.shot('review-02-proving-card-tooltip', 250, 340);
  await h.unhover();
  await h.lua(`local p = PP_NS.db.profile
    p.dungeons.proving_grounds = { unlocked = true, clears = 2, best = 12 }
    p.medals.proving_grounds = { cleared = true }
    p.ranked = { proving_grounds = { best = 1693, bestRank = "A", claimed = { A = true, B = true } } }
    PP_NS.UI.Refresh(); return 1`);
  await h.goHome();
  pg = await homeCell('proving_grounds');
  await h.shot('review-03-proving-card-next-rank', 250);

  // ---- Item 9: the gold tooltip and the Candle tooltip list the five materials.
  await h.hover(`${H}.gold`);
  await h.shot('review-04-gold-tooltip-materials', 250, 340);
  await h.hover('PuzzlesPeonsFrame.candles');
  await h.shot('review-05-candle-tooltip-materials', 250, 340);
  await h.unhover();

  // ---- Item 19: the Recruit button's tooltip names both tabs; the shop's section is "Materials".
  await h.hover('PuzzlesPeonsFrame.nav.buttons.recruit');
  await h.shot('review-06-recruit-nav-tooltip', 250, 340);
  await nav('recruit');
  await clickText('Shop'); await h.adv(300); await h.unhover();
  await h.shot('review-07-shop-materials', 250);

  // ---- Items 9 and 12: Team. The Upgrades panel with all five counts; the Evolve tooltip of a form.
  await nav('team');
  await h.click(`${TM}.slots[1]`); await h.adv(150); await h.unhover();
  await h.click(`${TM}.upgrades`); await h.adv(250); await h.unhover();
  await h.shot('review-08-upgrades-five-materials', 250);
  await clickText('Done'); await h.adv(200);
  await h.hover(`${TM}.gold`);
  await h.shot('review-09-team-gold-tooltip', 250, 340);
  await h.unhover();
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, key in ipairs({ "kobold_geomancer", "timber_wolf", "black_whelp", "harvest_golem" }) do
      local e = ns.Profile.lineEntry(p, key)
      ns.Game.evolve(ns.db, e.uid, key == "timber_wolf" and "winter_wolf" or nil)
    end
    ns.UI.Refresh(); return 1`);
  await h.click(`${TM}.slots[1]`); await h.adv(150);
  // #110: Evolve is hidden on a form with nowhere further to go; the shot shows the detail without it.
  await h.shot('review-10-evolve-tooltip-no-further-form', 250, 340);
  await h.unhover();

  // ---- Items 10 and 11: the Book. The branch not taken, a seen evolved form, a form with named skills.
  await nav('book');
  h.expect(await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Select and c.ShowSelected then PP_SCREEN.book = c end end return PP_SCREEN.book ~= nil`), 'the Book is up');
  const page = async (key, name) => {
    await h.lua(`local B = PP_SCREEN.book; B:Select("${key}"); B:ShowSelected(); return 1`);
    await h.adv(200); await h.unhover();
    await h.shot(name, 200);
  };
  await page('timber_wolf_ascended', 'review-11-book-branch-not-taken');
  const branchCard = await h.lua(`local B = PP_SCREEN.book
    for r, row in ipairs(B.grid.cells) do
      if row:IsVisible() then for c, card in ipairs(row.cards) do
        if card:IsVisible() and card.entry and card.entry.key == "timber_wolf_ascended" then PP_BRANCH_CARD = card; return 1 end
      end end
    end
    return 0`);
  if (branchCard) { await h.hover('PP_BRANCH_CARD'); await h.shot('review-12-book-branch-card-tooltip', 250, 340); await h.unhover(); }
  await page('murloc_tidecaller', 'review-13-book-seen-form-evolve-to-see');
  await page('black_whelp_ascended', 'review-14-book-form-named-skills');
  await page('harvest_golem_ascended', 'review-15-book-harvest-reaper');
  await page('harvest_reaper', 'review-16-book-harvest-watcher');

  // ---- Item 19: the guild helpers panel with a long own name.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    local e = ns.Profile.findByKey(p, "mekgineer_thermaplugg"); p.teams[p.activeTeam][1] = e.uid; ns.UI.Refresh(); return 1`);
  await inject('H:1:winter_wolf:20:1:', 'Verylongfirstname Verylongsurnamehere');
  await inject('H:1:murloc_tidecaller:25:2:', 'Thrallina');
  await h.goHome(); await h.adv(300);
  await h.click(`${H}.team.cards[6]`); await h.adv(300); await h.unhover();
  await h.shot('review-17-helpers-you-share-your-leader', 250);
  await h.click(`${H}.helpers.done`); await h.adv(200);

  // ---- Items 6, 9 and 19: Results (fixtures). Many Candle sources, materials, two medal chips with gold.
  await presentResult('review-18-results-candles-materials', `
    r.items = { "frost_essence", "holy_essence", "frost_essence" }
    r.medals = { { id = "swift", name = "Swift", gold = 400, dungeon = "blackfathom" }, { id = "restricted", name = "Restricted", gold = 400, dungeon = "blackfathom" } }
    r.currency = { total = 4, balance = 41, grants = { { source = "medal", amount = 1, detail = "blackfathom:swift" },
      { source = "medal", amount = 1, detail = "blackfathom:restricted" }, { source = "daily", amount = 2 } } }`);
  await h.hover(`${RES}.candlesBox`);
  await h.shot('review-19-results-candles-tooltip', 250, 340);
  await h.unhover();
  await presentResult('review-20-results-first-clear-everything', `
    r.dungeon = "gnomeregan"; r.firstClear = true; r.xp = 2390; r.gold = 1730
    r.items = { "thermaplugg_gyro_core" }
    r.medals = { { id = "cleared", name = "Cleared", gold = 300, dungeon = "gnomeregan" }, { id = "swift", name = "Swift", gold = 450, dungeon = "gnomeregan" },
      { id = "restricted", name = "Restricted", gold = 450, dungeon = "gnomeregan" } }
    r.currency = { total = 8, balance = 45, grants = { { source = "firstClear", amount = 3, detail = "gnomeregan" },
      { source = "medal", amount = 1, detail = "gnomeregan:cleared" }, { source = "medal", amount = 1, detail = "gnomeregan:swift" },
      { source = "medal", amount = 1, detail = "gnomeregan:restricted" }, { source = "daily", amount = 2 } } }`);
  await presentResult('review-21-results-ranked-new-best', `
    r.dungeon = "proving_grounds"; r.floor = 5; r.floors = 5; r.xp = 1010; r.gold = 430
    r.items = { "shadow_essence" }
    r.ranked = { rank = "A", score = 1693, parts = { speed = 320, combos = 640, damage = 333, hp = 400 }, best = true, bestScore = 1693, gold = 0, firstRank = false }
    r.currency = { total = 1, balance = 38, grants = { { source = "rankedBest", amount = 1, detail = "proving_grounds" } } }`);
  await presentResult('review-22-results-no-candles', `r.items = {}`);
  // The core half of #52: a continued run scores 0 for HP left, and the parts line says so.
  await presentResult('review-22b-results-ranked-continued', `
    r.dungeon = "proving_grounds"; r.floor = 5; r.floors = 5; r.xp = 1010; r.gold = 430; r.continues = 1
    r.ranked = { rank = "B", score = 1293, parts = { speed = 320, combos = 640, damage = 333, hp = 0, continued = true }, best = false, bestScore = 1693, gold = 0, firstRank = false }`);
  await h.lua('PP_NS.db.lastResult = nil; PP_NS.UI.Show("home"); return 1');

  // ---- Battle (forced state): one enemy with the threshold absorb, a swapped leader, a changed colour, a delayed
  // skill, Weaken, Wither and the Veil, and a locked orb on a flooded cell.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; local t = p.teams[p.activeTeam]
    local keys = { "wolf_master_nandos", "gnome_jewelcrafter", "twilight_flamecaller", "wailing_banshee", "master_tinker" }
    for s = 1, 5 do t[s] = ns.Profile.lineEntry(p, keys[s]).uid end
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  const wf = await homeCell('westfall');
  await h.click(`${H}.list.cells[${wf}].mode.halves[2]`); await h.adv(150);
  await h.click(`${H}.list.cells[${wf}].start`); await h.adv(1500); await h.unhover();
  h.expect(await h.lua('return PP_NS.db.run ~= nil and PP_NS.db.run.heroic == true'), 'a Heroic Westfall run started');
  await h.advUntil(`local S = ${BS}; return S and not S.busy`, 8000);
  await h.lua(`local ns = PP_NS; local run = ns.db.run; local B = ns.Board
    run.floor = 5; ns.Run.spawnFloor(run, ns.RNG.new(3), {}, false)
    run.board = B.fromRows({ "FLLDNH", "IFNDHN", "LDIFND", "HNDLIF", "DHFNLI" })
    local b = run.board
    B.flood(b, B.bottomRows(b, 1), 2)
    B.lock(b, { 26, 28, 14 })
    B.enhance(b, { 26, 15 })
    run.status = { buffs = { { attr = "fire", atkMult = 1.5, turns = 2 } }, veil = { mult = 0.5, turns = 2 },
      atkDown = { reduce = 0.25, turns = 2 }, rcvDown = { reduce = 0.25, turns = 1 } }
    ns.Combat.swapLeader(run, 3); run.status.leaderSwap = { slot = 3, turns = 2 }
    ns.Combat.attributeChange(run, { 1, 2, 3, 4, 5 }, "shadow", 1)
    run.team[4].cd = run.team[4].cdMax + 2
    local e = run.enemies[1]
    e.status = { damageAbsorb = { threshold = 3000, turns = 2 }, absorb = { attr = "fire", turns = 2 } }
    e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(11))
    ns.Screens.battle._sync(true); return 1`);
  await h.adv(600); await h.unhover();
  await h.shot('review-23-battle-chips-plates-flood-lock', 250);
  for (const [slot, name] of [[1, 'leading'], [3, 'swapped-out-leader'], [4, 'delayed-skill'], [2, 'changed-colour']]) {
    await h.hover(`${BS}.cards[${slot}]`);
    await h.shot(`review-24-card-tooltip-${name}`, 250, 340);
  }
  await h.hover(`${BS}.slots[1]`);
  await h.shot('review-25-enemy-tooltip-heals-from-hits', 250, 340);
  await h.unhover();
  // The core half of #52: a line skill refused while its whole line is under water, said over the card.
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    run.status.leaderSwap = nil; ns.Combat.swapLeader(run, 3)
    for _, m in ipairs(run.team) do if m.attributeChange then m.attr, m.attributeChange = m.attributeChange.original, nil end end
    local e = ns.Profile.lineEntry(ns.db.profile, "kobold_gemcutter")
    local m = ns.Run.member(e); m.cd = 0
    run.team[2] = m
    ns.Screens.battle._sync(true); return 1`);
  await h.adv(300);
  await h.click(`${BS}.cards[2]`); await h.adv(250); await h.unhover();
  h.expect(await h.lua(`return ${BS}.refusalBox ~= nil and ${BS}.refusalBox:IsShown()`), 'Gem Seam on a flooded bottom row is refused over the card');
  await h.shot('review-25b-line-skill-refused-under-water', 100);
  // The team's own attribute change is a buff chip (Kindle the Ranks), an enemy's a debuff.
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    for s, m in ipairs(run.team) do if m.key == "twilight_flamecaller" then m.cd = 0; PP_KINDLE = s end end
    ns.Screens.battle._sync(true); return 1`);
  await h.adv(1800);
  await h.click(`${BS}.cards[${await h.lua('return PP_KINDLE')}]`);
  await h.advUntil(`local S = ${BS}; return S and not S.busy`, 8000); await h.adv(1200); await h.unhover();
  await h.shot('review-25c-own-attribute-change-is-a-buff-chip', 150);
  // Three enemies: the plate's wording shortens in a narrow column.
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    for seed = 1, 60 do
      run.floor = 3; ns.Run.spawnFloor(run, ns.RNG.new(seed), {}, false)
      if #run.enemies == 3 then break end
    end
    for i, e in ipairs(run.enemies) do
      e.status = { damageAbsorb = { threshold = 3000, turns = 2 } }
      e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(20 + i))
    end
    run.status = { buffs = {} }
    ns.Screens.battle._sync(true); return #run.enemies`);
  await h.adv(400); await h.unhover();
  await h.shot('review-26-absorb-plate-three-enemies', 250);
  // The continue offer for a team well under the dungeon's level: the warning line (forced: levels and HP set).
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    for _, m in ipairs(run.team) do m.level = 5 end
    run.hp = 0; run.downed = true
    ns.Screens.battle._sync(true); return 1`);
  await h.adv(400); await h.unhover();
  h.expect(await h.lua(`return ${BS}.continue ~= nil and ${BS}.continue:IsShown() and (${BS}.continue.panel.warn:GetText() or "") ~= ""`), 'the continue offer warns an under-levelled team');
  await h.shot('review-27-continue-offer-warning', 250);
  await h.lua('PP_NS.Game.giveUp(PP_NS.db); PP_NS.db.lastResult = nil; PP_NS.UI.Show("home"); return 1');
  // The draw pool row of a creature owned at full skill: a copy pays a material now.
  await h.lua(`local ns = PP_NS; local e = ns.Profile.lineEntry(ns.db.profile, "hogger"); e.skill = ns.Progression.skillCap(e.key); ns.UI.Refresh(); return 1`);
  await nav('recruit');
  await clickText('Draw'); await h.adv(300);
  // #55: the pool sits behind "Pool and rates"; scroll its list to Hogger's row.
  await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.reveal and c.draw then PP_SCREEN.recruit = c end end return 1`);
  await h.click('PP_SCREEN.recruit.poolButton'); await h.adv(300); await h.unhover();
  await h.lua(`local l = PP_SCREEN.recruit.list
    for i, it in ipairs(l.items or {}) do if it.key == "hogger" then l:EnsureVisible(i) end end return 1`);
  await h.adv(200);
  h.expect(await h.lua(`for i, c in ipairs(PP_SCREEN.recruit.list.cells) do if c:IsVisible() and c.item and c.item.key == "hogger" then PP_HOGGER_ROW = c; return true end end return false`), 'the Hogger pool row is on screen');
  await h.hover('PP_HOGGER_ROW');
  await h.shot('review-28-draw-full-skill-pays-material', 250, 340);
  await h.unhover();
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
