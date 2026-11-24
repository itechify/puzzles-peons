// Stages inside dungeons (#64): the Home stage list, collapsed and expanded, at UI scale 1.0 and 0.64. A new profile
// (Elwynn at stage 1/4), part way (two stages cleared, best turns), a cleared dungeon (every tick, Replay), a locked
// dungeon's list, the tooltips of the chip and a stage row, a stage run's battle header and its result.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_stages.mjs [outDir=_scratch/shots-stages]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-stages';
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `stages-${tag}`, { scale });
  try {
    await h.start('kobold');
    const H = 'PP_SCREEN.home';
    const cell = async (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
    await h.lua('local p = PP_NS.db.profile; p.tutorial.helperHint = true; p.tutorial.drag = true; PP_NS.UI.Refresh(); return 1');
    await h.goHome();
    const e1 = await cell('elwynn');
    h.expect(e1 > 0, 'the Elwynn card is on screen');
    h.expect(await h.lua(`return ${H}.list.cells[${e1}].stagesChip:IsShown() and ${H}.list.cells[${e1}].stagesChip.label:GetText()`) === 'Stage 1/4',
      'a new profile shows "Stage 1/4" on the Elwynn card');
    await h.shot('stages-01-new-collapsed', 250);
    await h.hover(`${H}.list.cells[${e1}].stagesChip`);
    await h.shot('stages-02-chip-tooltip', 200, 340);
    await h.unhover();
    await h.click(`${H}.list.cells[${e1}].stagesChip`);
    await h.unhover();
    h.expect(await h.lua(`return ${H}.stagePanel ~= nil and ${H}.stagePanel:IsShown() and ${H}.stagesOpen`) === 'elwynn', 'the chip opens the stage list');
    await h.shot('stages-03-new-expanded', 250);
    await h.hover(`${H}.stagePanel.rows[2]`);
    await h.shot('stages-04-locked-row-tooltip', 200, 340);
    await h.hover(`${H}.stagePanel.rows[1]`);
    await h.shot('stages-05-open-row-tooltip', 200, 340);
    await h.unhover();
    await h.click(`${H}.stagePanel.chip`);
    await h.unhover();
    h.expect(await h.lua(`return ${H}.stagePanel:IsShown()`) === false, 'the chip on the list closes it');

    // Part way: two stages cleared with best turns.
    await h.lua(`local p = PP_NS.db.profile
      p.dungeons.elwynn.stages = { northshire = { clears = 3, best = 5 }, fargodeep = { clears = 1, best = 7 } }
      for _, e in pairs(p.collection) do e.level = 3 end
      return 1`);
    await h.goHome();
    await h.shot('stages-06-partway-collapsed', 250);
    await h.click(`${H}.list.cells[${await cell('elwynn')}].stagesChip`);
    await h.unhover();
    await h.shot('stages-07-partway-expanded', 250);
    await h.click(`${H}.stagePanel.chip`);
    await h.unhover();

    // A cleared dungeon (every stage ticked, Replay), the next one at its first stage, and a locked one.
    await h.lua(`local p = PP_NS.db.profile
      p.dungeons.elwynn = { unlocked = true, clears = 2, best = 8 }
      PP_NS.Stages.markCleared(p.dungeons.elwynn, "elwynn")
      p.dungeons.elwynn.stages.northshire = { clears = 3, best = 5 }
      p.dungeons.westfall = { unlocked = true, clears = 0, stages = { molsen_farm = { clears = 1, best = 6 } } }
      p.medals.elwynn = { cleared = true }
      for _, e in pairs(p.collection) do e.level = 6 end
      return 1`);
    await h.goHome();
    await h.shot('stages-08-cleared-and-next-collapsed', 250);
    await h.click(`${H}.list.cells[${await cell('elwynn')}].stagesChip`);
    await h.unhover();
    await h.shot('stages-09-cleared-expanded', 250);
    await h.click(`${H}.stagePanel.chip`);
    await h.unhover();
    await h.click(`${H}.list.cells[${await cell('westfall')}].stagesChip`);
    await h.unhover();
    await h.shot('stages-10-westfall-expanded', 250);
    await h.click(`${H}.stagePanel.chip`);
    await h.unhover();
    await h.wheel(`${H}.list`, -1, 1);
    await h.unhover();
    await h.repaint('home');
    const dm = await cell('deadmines');
    h.expect(dm > 0, 'the Deadmines card is on screen');
    await h.click(`${H}.list.cells[${dm}].stagesChip`);
    await h.unhover();
    await h.shot('stages-11-locked-dungeon-expanded', 250);
    await h.click(`${H}.stagePanel.chip`);
    await h.unhover();

    // A stage run from the list: the battle header names the stage; its first clear opens the next stage.
    await h.wheel(`${H}.list`, 1, 2);
    await h.unhover();
    await h.click(`${H}.list.cells[${await cell('westfall')}].stagesChip`);
    await h.unhover();
    await h.click(`${H}.stagePanel.rows[2].start`);
    await h.adv(1500);
    h.expect(await h.lua('local r = PP_NS.db.run; return r and r.stage') === 'jangolode', 'Start on row 2 plays Jangolode Mine');
    await h.shot('stages-12-stage-battle', 300);
    await h.lua(`local run = PP_NS.db.run; for _, e in ipairs(run.enemies) do e.hp = 0; e.dead = true end
      run.floor = run.floors; return 1`);
    await h.lua(`local run = PP_NS.db.run; local events = {}
      PP_NS.Game._finishRun(PP_NS.db, "victory", events); PP_NS.UI.Show("results"); return 1`);
    await h.adv(4000);
    await h.shot('stages-13-stage-result', 400);
    h.expect(await h.lua('local r = PP_NS.db.lastResult; return r and r.unlockedStage') === 'longshore', 'the result opened The Longshore');
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
