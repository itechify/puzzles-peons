// Stress states no other shot set covers, for the visual audit: a full collection (every creature, some
// duplicates) scrolled top and bottom, five saved teams, all six dungeons cleared with Heroic open (Home top and
// scrolled), Settings (no run and during a run), the in-battle Menu button, and a floor with three enemies that
// all carry statuses while a hint shows.
// Real clicks, hovers and wheel; Lua only sets up the profile, a floor and statuses (no addon code is changed).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_stress.mjs [outDir=_scratch/shots-stress]
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-stress', 'stress');
const BS = 'PP_NS.Screens.battle._state()';
const H = 'PP_SCREEN.home';
const TM = 'PP_SCREEN.team';
const nav = async (label) => { await h.evaluate(`T.clickText(${JSON.stringify(label)})`); await h.sleep(200); };
try {
  await h.start('peon');

  // --- Profile: every creature owned (levels spread), a few duplicates, five saved teams, all six dungeons
  // cleared on Normal (Cleared medal = Heroic open), plenty of gold and supplies.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    local keys = {}
    for k in pairs(ns.Creatures) do keys[#keys + 1] = k end
    table.sort(keys)
    PP_KEYS = keys
    local uids = {}
    for i, k in ipairs(keys) do
      local uid = ns.Profile.addCreature(p, k, 0)
      p.collection[uid].level = math.min(1 + (i * 7) % 40, ns.Progression.maxLevel(k))
      uids[#uids + 1] = uid
    end
    -- Duplicates of the first few keys.
    for i = 1, 6 do
      local uid = ns.Profile.addCreature(p, keys[i], 0)
      p.collection[uid].level = math.min(3 + i, ns.Progression.maxLevel(keys[i]))
      uids[#uids + 1] = uid
    end
    -- Five saved teams, each with five members (the last one with holes).
    for t = 1, 5 do
      local team = {}
      for s = 1, 5 do
        if not (t == 5 and (s == 2 or s == 4)) then team[s] = uids[((t - 1) * 5 + s - 1) % #uids + 1] end
      end
      p.teams[t] = team
    end
    p.activeTeam = 2
    p.medals = {}
    for i, k in ipairs(ns.DungeonOrder) do
      p.dungeons[k] = { unlocked = true, clears = 3 + i, best = 9 + i }
      p.medals[k] = { cleared = true, swift = (i % 2 == 0) or nil }
    end
    p.gold = 98765
    p.bag = { frost_oil = 3 }
    for _, k in ipairs({ "helperHint", "drag", "active", "bind", "comboShield", "absorb", "blight", "target" }) do p.tutorial[k] = true end
    ns.UI.Refresh(); return #keys`);
  const nKeys = await h.lua('return #PP_KEYS');
  h.expect(nKeys >= 40, `every creature key owned (${nKeys})`);

  // --- a) Full collection: Team screen, top and bottom of the grid; a card tooltip at the bottom.
  await nav('Team');
  await h.repaint('team');
  await h.unhover();
  await h.shot('team-01-full-collection-top', 300);
  await h.wheel(`${TM}.grid`, -1, 40);
  await h.unhover();
  await h.repaint('team');
  h.expect(await h.lua(`return ${TM}.grid.offset > 0`), 'the collection grid scrolled');
  await h.shot('team-02-full-collection-bottom', 250);
  await h.hover(`${TM}.grid.cells[#${TM}.grid.cells]`);
  await h.shot('team-03-collection-bottom-card-tooltip', 200, 340);
  await h.click(`${TM}.grid.cells[#${TM}.grid.cells]`);
  await h.unhover();
  await h.shot('team-04-collection-bottom-card-selected', 200);
  await h.wheel(`${TM}.grid`, 1, 40);
  await h.unhover();

  // --- c) Five saved teams: the tabs, a tab tooltip, and switching to the one with holes.
  await h.shot('team-05-five-saved-teams', 250);
  const tabs = await h.lua(`PP_TAB = {} for t = 1, 5 do PP_TAB[t] = ${TM}.tabs:TabOf(t) end
    local n = 0 for t = 1, 5 do if PP_TAB[t] then n = n + 1 end end return n`);
  if (tabs >= 5) {
    await h.hover('PP_TAB[5]');
    await h.shot('team-06-saved-team-tab-tooltip', 200, 340);
    await h.click('PP_TAB[5]');
    await h.unhover();
    await h.shot('team-07-team-with-holes', 250);
  } else {
    console.log('note: team tabs not found by .teamIndex (' + tabs + '), tooltip shots skipped');
  }

  // --- b) All six dungeons cleared, Heroic open: Home top, scrolled, expanded.
  await nav('Dungeons');
  await h.repaint('home');
  // The list opens on the newest dungeon (the bottom of the list): wheel to the top first.
  await h.wheel(`${H}.list`, 1, 6);
  await h.unhover();
  await h.repaint('home');
  h.expect(await h.lua(`return ${H}.list.offset == 0`), 'the dungeon list is at the top');
  await h.shot('home-01-six-cleared-top', 300);
  await h.wheel(`${H}.list`, -1, 6);
  await h.unhover();
  await h.repaint('home');
  await h.shot('home-02-six-cleared-scrolled', 250);
  const more = await h.evaluate(`(() => { const w = T.w(); const hits = w.findRegions((r) => r.objectType === 'FontString' && r.isVisible() && /more$/.test(r.plainText())); if (!hits[0]) return false; w.click(...w.centerOf(hits[0].parent)); w.advance(100); return hits[0].plainText(); })()`);
  if (more) { await h.unhover(); await h.repaint('home'); await h.shot('home-03-more-tab-clicked', 250); }
  await h.wheel(`${H}.list`, 1, 6);
  await h.unhover();
  // Heroic face on the top card.
  await h.click(`${H}.list.cells[1].mode.halves[2]`);
  await h.unhover();
  await h.repaint('home');
  await h.shot('home-04-heroic-face-all-cleared', 250);
  await h.click(`${H}.list.cells[1].mode.halves[1]`);
  await h.unhover();

  // --- e) Settings without a run.
  await nav('Settings');
  await h.unhover();
  await h.shot('settings-01-no-run', 300);

  // --- Battle: start a run from the first card, then the Menu button and Settings during a run.
  await nav('Dungeons');
  await h.repaint('home');
  await h.click(`${H}.list.cells[1].start`);
  await h.sleep(1800);
  h.expect(await h.lua('return PP_NS.db.run ~= nil'), 'a run started');
  await h.setPaused(true);
  await h.adv(600);
  await h.hover('PP_NS.UI.frame.menuButton');
  await h.shot('menu-01-battle-menu-tooltip', 200, 340);
  await h.click('PP_NS.UI.frame.menuButton');
  await h.unhover();
  await h.repaint('home');
  await h.shot('menu-02-after-menu-home-in-run', 250);
  await nav('Settings');
  await h.unhover();
  await h.shot('settings-02-during-run', 300);
  await nav('Dungeons');
  await h.repaint('home');
  await h.click(`${H}.continue`);
  await h.adv(400);
  h.expect(await h.lua(`return ${BS}.view.frame:IsVisible()`), 'back in the battle through Continue run');

  // --- d) Three enemies, each with statuses, plus a hint (the "several enemies" one).
  const found = await h.lua(`local ns = PP_NS; local run = ns.db.run
    local order = { "gnomeregan", "blackfathom", "shadowfang", "deadmines", "westfall", "elwynn" }
    for _, dk in ipairs(order) do
      local d = ns.Dungeons[dk]
      for fl = 1, #d.floors do
        for seed = 1, 40 do
          run.dungeon = dk; run.floor = fl; run.status = { buffs = {} }; run.hp = run.maxHp
          run.board.fx, run.board.meta = nil, nil
          ns.Run.spawnFloor(run, ns.RNG.new(seed), {}, false)
          if #run.enemies == 3 then return dk .. ":" .. fl end
        end
      end
    end
    return "none"`);
  console.log('three-enemy floor: ' + found);
  h.expect(found !== 'none', 'a floor with three enemies');
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    run.tutorial = nil
    run.status = { buffs = { { attr = "fire", atkMult = 1.5, turns = 2 } }, poison = { dmg = 40, turns = 3 },
      shield = { reduce = 0.4, turns = 2 } }
    run.hp = math.floor(run.maxHp * 0.45)
    local E = run.enemies
    for _, e in ipairs(E) do e.hp = math.floor(e.maxHp * 0.7) end
    E[1].boss = true
    E[1].status = { shield = { reduce = 0.5, turns = 2 }, absorb = { attr = "frost", turns = 3 }, enraged = true }
    E[2].status = { comboShield = { combos = 4, turns = 2 }, enraged = true, shield = { reduce = 0.5, turns = 1 } }
    E[3].status = { absorb = { attr = "nature", turns = 2 }, shield = { reduce = 0.3, turns = 3 } }
    E[1].cd, E[2].cd, E[3].cd = 1, 2, 3
    for i, e in ipairs(E) do e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(10 + i)) end
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight" }) do ns.db.profile.tutorial[k] = true end
    ns.db.profile.tutorial.target = false
    ns.Screens.battle._sync(true); return 1`);
  await h.adv(600);
  await h.unhover();
  await h.shot('battle-01-three-enemies-statuses-hint', 200);
  await h.hover(`${BS}.slots[2]`);
  await h.shot('battle-02-three-enemies-middle-tooltip', 200, 340);
  await h.unhover();
  // The same floor once the hint is gone (focus one enemy: the hint's own instruction).
  const before = await h.lua('return tostring(PP_NS.db.run.target)');
  await h.click(`${BS}.slots[3]`);
  await h.adv(400);
  await h.unhover();
  const after = await h.lua('return tostring(PP_NS.db.run.target)');
  console.log(`target before ${before}, after clicking slot 3: ${after}`);
  h.expect(after === '3', 'clicking the third enemy targets it');
  await h.shot('battle-03-three-enemies-target-set', 200);
} finally {
  process.exitCode = await h.close();
}
