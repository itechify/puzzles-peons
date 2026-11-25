// #77: the two continent groups at both UI scales, plus each new stage and the Kraul's Heroic.
import { launch, openDungeonLua } from './shots_harness.mjs';

const OUT = process.argv[2] || '_scratch/shots-kalimdor';
const HOME = 'PP_SCREEN.home';
const BATTLE = 'PP_NS.Screens.battle._state()';
const PLACES = ['durotar', 'barrens', 'razorfen_kraul'];
const portraits = (h) => h.lua(`local s = ${BATTLE}; s.hint:Hide()
  for _, slot in ipairs(s.slots) do if slot:IsShown() and slot.model then slot.model:_showPortrait() end end
  return 1`);
let failed = 0;

for (const scale of [1, 0.64]) {
  const h = await launch(OUT, `kalimdor-${scale}-${process.pid}`, { scale });
  try {
    await h.start('murloc');
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1 } end
      for _, e in pairs(p.collection) do e.level = 20 end
      for _, k in ipairs({ "drag", "active", "helperHint" }) do p.tutorial[k] = true end
      for _, id in ipairs({ "dungeon", "zone", "kalimdor" }) do ns.UI.Data.setSectionFolded(id, true) end
      ns.UI.Refresh(); return 1`);
    await h.goHome();
    await h.unhover();
    await h.shot(`home-continent-headers-${scale}`);
    const kal = await h.lua(`for i, c in ipairs(${HOME}.list.cells) do
      if c:IsShown() and c.head:IsShown() and c.head.section.section == "kalimdor" then return i end end`);
    if (h.expect(!!kal, 'the Kalimdor header is visible')) {
      await h.click(`${HOME}.list.cells[${kal}].head.fold`);
      await h.wheel(`${HOME}.list`, -1, 8);
      await h.unhover();
      await h.shot(`home-kalimdor-zones-${scale}`);
      await h.lua('PP_NS.db.profile.dungeons.westfall.clears = 0; PP_NS.UI.Refresh(); return 1');
      await h.shot(`home-barrens-locked-${scale}`);
      await h.lua('PP_NS.db.profile.dungeons.westfall.clears = 1; PP_NS.UI.Refresh(); return 1');
      await h.wheel(`${HOME}.list`, -1, 8);
      await h.lua(`${HOME}:ShowCard("barrens"); return 1`); // #88: Kalimdor's list now ends on Thousand Needles
      await h.adv(300);
      const cell = await h.lua(`for i, c in ipairs(${HOME}.list.cells) do
        if c:IsShown() and c.key == "barrens" then return i end end`);
      if (h.expect(!!cell, 'the Barrens card is visible')) {
        await h.click(`${HOME}.list.cells[${cell}].stagesChip`);
        await h.unhover();
        await h.shot(`home-barrens-stage-list-${scale}`);
      }
    }
    if (scale !== 1) continue;

    for (const place of PLACES) {
      await h.openDungeon(place);
      const stageKeys = await h.lua(`local keys = {}
        for _, s in ipairs(PP_NS.Stages.list("${place}")) do keys[#keys + 1] = s.key end
        return table.concat(keys, ",")`);
      for (const stage of stageKeys.split(',')) {
        for (const last of [false, true]) {
          await h.lua(`local ns = PP_NS
            local s = assert(ns.Stages.get("${place}", "${stage}"))
            local run = assert(ns.Game.startRun(ns.db, "${place}", 7704, { stage = ns.Stages.runKey(s) }))
            if ${last} then
              run.floor = run.floors
              ns.Run.spawnFloor(run, ns.RNG.new(7706), {}, false)
            end
            ns.UI.Show("battle"); return 1`);
          await h.adv(2200);
          const back = await h.lua(`return ${BATTLE}.layers[1].tex:match("([%w_]+)$")`);
          h.expect(back === `${place}_far`, `${stage} uses the painted ${place} stage`);
          await portraits(h);
          await h.shot(`battle-${stage}-${last ? 'boss' : 'start'}`);
          await h.lua('local ns = PP_NS; ns.Game.abandonRun(ns.db); ns.Game.ackResult(ns.db); ns.UI.Show("home"); return 1');
        }
      }
    }

    // Each mid-dungeon boss on the normal main stage, then Charlga with both Heroic walls.
    for (const [floor, boss] of [[2, 'aggem'], [3, 'jargba'], [4, 'ramtusk'], [5, 'agathelos'], [6, 'charlga-heroic']]) {
      const heroic = floor === 6;
      await h.lua(`local ns = PP_NS; local p = ns.db.profile
        ${openDungeonLua('razorfen_kraul')}
        p.medals.razorfen_kraul = { cleared = true }
        local run = assert(ns.Game.startRun(ns.db, "razorfen_kraul", 7705, { heroic = ${heroic} }))
        run.floor = ${floor}; ns.Run.spawnFloor(run, ns.RNG.new(7707), {}, false)
        ns.UI.Show("battle"); return 1`);
      await h.adv(2200);
      await portraits(h);
      await h.shot(`battle-kraul-${boss}`);
      await h.lua('local ns = PP_NS; ns.Game.abandonRun(ns.db); ns.Game.ackResult(ns.db); ns.UI.Show("home"); return 1');
    }

    // A first-clear result from the real commit, followed by the newly available Heroic card.
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      p.dungeons.razorfen_kraul = { unlocked = true, clears = 0 }
      p.dungeons.gnomeregan, p.medals.razorfen_kraul = nil, nil
      ${openDungeonLua('razorfen_kraul')}
      assert(ns.Game.startRun(ns.db, "razorfen_kraul", 7708))
      while ns.db.run do
        local run = ns.db.run
        for i, e in ipairs(run.enemies) do
          if i == 1 then e.hp, e.def, e.status = 1, 0, {}
          else e.hp, e.dead = 0, true end
        end
        run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path)
      end
      ns.UI.Show("results"); return 1`);
    await h.adv(10000);
    await h.shot('results-kraul-first-clear');
    const kraul = await h.lua(`local ns = PP_NS
      ns.Game.ackResult(ns.db); ns.UI.Show("home"); ${HOME}:ShowCard("razorfen_kraul")
      for i, c in ipairs(${HOME}.list.cells) do if c:IsShown() and c.key == "razorfen_kraul" then return i end end`);
    if (h.expect(!!kraul, 'the Kraul card is visible')) {
      await h.click(`${HOME}.list.cells[${kraul}].mode.halves[2]`);
      await h.unhover();
      await h.shot('home-kraul-heroic');
    }

    // Capture the new recruit source text, and the trophy evolution target in the Book.
    await h.evaluate("T.clickText('Book')");
    await h.adv(300);
    const book = await h.lua(`for _, f in ipairs({PP_NS.UI.frame.content:GetChildren()}) do
      if f:IsShown() and f.ShowSelected then PP_KAL_BOOK = f; return true end end`);
    if (h.expect(book, 'the Book is visible')) {
      for (const key of ['razormane_scout', 'kolkar_stormer', 'razorfen_totemic', 'razorfen_earthcaller']) {
        await h.lua(`PP_NS.Profile.addCreature(PP_NS.db.profile, "${key}", 0)
          PP_KAL_BOOK:Select("${key}"); PP_KAL_BOOK:ShowSelected(); return 1`);
        await h.adv(300);
        await h.shot(`book-${key}`);
      }
    }
  } catch (e) {
    console.log(e.stack);
    h.failed++;
  } finally {
    failed += await h.close();
  }
}
process.exit(failed ? 1 : 0);
