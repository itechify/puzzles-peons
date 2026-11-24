// The progression wave together (#64 stages, #65 rank, #60 stage art), at UI scale 1.0 and 0.64: Home with the rank bar
// (Rested showing) over a dungeon card's open stage list, a lead-up stage run's battle on its parent dungeon's painted
// scenery at floor 1, and the Results of a Rested stage first clear that ranks up and opens the next stage.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_wave3.mjs [outDir=_scratch/shots-wave3]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-wave3';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `wave3-${tag}`, { scale });
  try {
    await h.start('kobold');
    const H = 'PP_SCREEN.home';
    const cell = async (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
    // Elwynn done, Westfall open with one stage cleared; Rank 9 a little short of 10, one Rested run banked.
    await h.lua(`local p = PP_NS.db.profile; p.tutorial.helperHint = true; p.tutorial.drag = true
      p.dungeons.elwynn = { unlocked = true, clears = 1, best = 9 }; PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
      p.medals.elwynn = { cleared = true }
      p.dungeons.westfall = { unlocked = true, clears = 0 }
      for _, e in pairs(p.collection) do e.level = 8 end
      p.adventurerRank.xp = PP_NS.Rank.threshold(10) - 40; p.adventurerRank.rest = 8 * 3600
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    const w = await cell('westfall');
    h.expect(w > 0, 'the Westfall card is on screen');
    h.expect(await h.lua('return PuzzlesPeonsFrame.adventurerRank.rested:IsVisible()') === true, 'the rank bar shows Rested');
    await h.shot('wave3-01-home-rank-and-stages', 250);
    await h.click(`${H}.list.cells[${w}].stagesChip`);
    await h.unhover();
    h.expect(await h.lua(`return ${H}.stagePanel:IsShown() and ${H}.stagesOpen`) === 'westfall', 'the chip opens the Westfall stage list');
    await h.shot('wave3-02-home-stage-list-open', 250);
    await h.hover('PuzzlesPeonsFrame.adventurerRank');
    await h.shot('wave3-03-rank-tooltip-over-list', 200, 340);
    await h.unhover();

    // The first stage from its row: the battle on the Westfall layers, at the start of every tile.
    await h.click(`${H}.stagePanel.rows[1].start`);
    await h.adv(1500);
    const at = await h.lua(`local r = PP_NS.db.run; local S = PP_NS.Screens.battle._state(); local o = {}
      for li = 1, #S.layers do local _, _, _, x = S.layerTex[li][1]:GetPoint(1); o[li] = string.format("%.1f", x) end
      return tostring(r.stage) .. ":" .. r.floor .. ":" .. (S.layers[1].tex:match("([%w_]+)$") or "?") .. ":" .. table.concat(o, ",")`);
    h.expect(at === 'molsen_farm:1:westfall_far:0.0,0.0,0.0', `The Molsen Farm on Westfall's art at its landmark (${at})`);
    await h.shot('wave3-04-stage-battle', 300);

    // Its first clear through the real commit: Rested, a rank-up, the next stage open.
    await h.lua(`local run = PP_NS.db.run; for _, e in ipairs(run.enemies) do e.hp = 0; e.dead = true end
      run.floor = run.floors; run.earned.xp = 120; return 1`);
    await h.lua(`PP_NS.Game._finishRun(PP_NS.db, "victory", {}); PP_NS.UI.Show("results"); return 1`);
    await h.adv(5000);
    const r = await h.lua(`local r = PP_NS.db.lastResult; return r.stage .. ":" .. tostring(r.unlockedStage) .. ":" .. r.adventurerRank.from .. ">" .. r.adventurerRank.rank .. ":" .. tostring(r.adventurerRank.rested)`);
    h.expect(/^molsen_farm:jangolode:9>1\d:true$/.test(r), `a Rested stage first clear that ranks up (${r})`);
    await h.shot('wave3-05-results-stage-rankup', 400);
    // The same result crowded with every item kind: the items fold into "Also", the rank and stage lines stay.
    await h.lua(`local r = PP_NS.Util.deepCopy(PP_NS.db.lastResult); r.runId = "wave3crowd"
      r.items = { "frost_essence", "holy_essence", "fire_essence", "latent_hp", "latent_killer_beast", "idol_of_awakening", "idol_of_awakening" }
      PP_NS.db.lastResult = r; PP_NS.UI.Show("home"); PP_NS.UI.Show("results"); return 1`);
    await h.adv(5000);
    await h.shot('wave3-06-results-crowded', 400);
    // A full column: five members leveling, camp, recruits, contract progress, supplies, the daily Candles.
    await h.lua(`local ns = PP_NS; local p = ns.db.profile; local t = {}
      for i, k in ipairs({ "fire_elemental", "water_elemental", "earth_elemental", "human_peasant", "defias_bandit" }) do
        local e = ns.Profile.addCreature(p, k); p.collection[e].level = 12; t[i] = e end
      p.teams[p.activeTeam] = t
      local r = ns.Util.deepCopy(ns.db.lastResult); r.runId = "wave3full"
      r.levelUps = {}
      for i = 1, 5 do r.levelUps[i] = { uid = t[i], key = p.collection[t[i]].key, from = 12, level = 13 } end
      local a = ns.Profile.recruit(p, "defias_pillager", r.runId); a.key = "defias_pillager"
      local b = ns.Profile.recruit(p, "murloc_forager", r.runId); b.key = "murloc_forager"
      r.recruits = { a, b }
      r.contract = { key = "kobold_miner", progress = 2, need = 3, gained = 1, completed = false }
      r.camp = { xp = 90, count = 4, levelUps = { { uid = a.uid, key = "defias_pillager", from = 1, level = 3 } } }
      r.supplies = { used = { "frost_oil" }, returned = { "minor_healing_potion" } }
      r.items = { "frost_essence", "holy_essence", "latent_hp", "idol_of_awakening", "idol_of_awakening" }
      r.currency = { total = 4, balance = 14, grants = { { source = "firstClear", amount = 1, detail = "westfall:molsen_farm" }, { source = "daily", amount = 2 }, { source = "rank", amount = 1, detail = "10" } } }
      ns.db.lastResult = r; ns.UI.Show("home"); ns.UI.Show("results"); return 1`);
    await h.adv(6000);
    await h.shot('wave3-07-results-full-column', 400);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
