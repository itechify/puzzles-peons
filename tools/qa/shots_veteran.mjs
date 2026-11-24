// A veteran's back-filled stages and the Candles line on a rank-up (follow-up to #64/#65), at UI scale 1.0 and 0.64:
//  - Home for a save that cleared Elwynn before stages: the stage list shows the lead-up stages open (no tick, "First clear:
//    1 Candle"), the main stage cleared with its tick;
//  - the first real win of one back-filled stage that also ranks up: the Results Candles line names every Candle the run
//    paid ("+2 Candles: first clear 1, rank 1"), there is no "Next stage open" (it was open already), and the row ticks.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_veteran.mjs [outDir=_scratch/shots-veteran]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-veteran';
const plain = (s) => String(s || '').replace(/\|c[0-9a-fA-F]{8}|\|r/g, '').replace(/\|T[^|]*\|t ?/g, '');
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `veteran-${tag}`, { scale });
  try {
    await h.start('kobold');
    const H = 'PP_SCREEN.home';
    const cell = async (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
    // A v9 save's Elwynn: cleared once, medal won, then Save v10's back-fill. Rank 9, a little short of 10.
    await h.lua(`local p = PP_NS.db.profile; p.tutorial.helperHint = true; p.tutorial.drag = true
      p.dungeons.elwynn = { unlocked = true, clears = 1, best = 9 }; PP_NS.Stages.backfill(p.dungeons.elwynn, "elwynn")
      p.medals.elwynn = { cleared = true }
      p.dungeons.westfall = { unlocked = true, clears = 0 }
      for _, e in pairs(p.collection) do e.level = 8 end
      p.adventurerRank.xp = PP_NS.Rank.threshold(10) - 40
      PP_NS.UI.Refresh(); return 1`);
    await h.goHome();
    const e = await cell('elwynn');
    h.expect(e > 0, 'the Elwynn card is on screen');
    await h.click(`${H}.list.cells[${e}].stagesChip`);
    await h.unhover();
    h.expect(await h.lua(`return ${H}.stagePanel:IsShown() and ${H}.stagesOpen`) === 'elwynn', 'the chip opens the Elwynn stage list');
    const rows = await h.lua(`local o = {} for i, r in ipairs(${H}.stagePanel.rows) do if r:IsShown() then
      o[#o + 1] = r.stage.key .. ":" .. r.start.label:GetText() .. ":" .. (r.tick:IsShown() and "tick" or "-") end end return table.concat(o, " ")`);
    h.expect(rows === 'northshire:Start:- fargodeep:Start:- crystal_lake:Start:- elwynn:Replay:tick',
      `a veteran: three open stages with no tick, the main stage ticked (${rows})`);
    const detail = plain(await h.lua(`return ${H}.stagePanel.rows[1].detail:GetText()`));
    h.expect(/First clear: .*1 Candle/.test(detail), `an open back-filled row says "First clear: 1 Candle" (${detail})`);
    await h.shot('veteran-01-home-open-stages', 250);

    // Its first real win: the Candle and the rank-up, no "Next stage open".
    const before = await h.lua('return PP_NS.Economy.balance(PP_NS.db)');
    await h.click(`${H}.stagePanel.rows[1].start`);
    await h.adv(1500);
    await h.lua(`local run = PP_NS.db.run; for _, e in ipairs(run.enemies) do e.hp = 0; e.dead = true end
      run.floor = run.floors; run.earned.xp = 120; return 1`);
    await h.lua('PP_NS.Game._finishRun(PP_NS.db, "victory", {}); PP_NS.UI.Show("results"); return 1');
    await h.adv(5000);
    const r = await h.lua(`local r = PP_NS.db.lastResult; return r.stage .. ":" .. tostring(r.unlockedStage) .. ":" .. tostring(r.firstClear) .. ":" .. r.adventurerRank.from .. ">" .. r.adventurerRank.rank`);
    h.expect(/^northshire:nil:true:9>1\d$/.test(r), `a back-filled stage's first win ranks up and unlocks nothing (${r})`);
    const line = plain(await h.lua(`local o
      for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c.candlesBox and c:IsShown() then o = c.candlesBox.text:GetText() end end return o`));
    h.expect(/^\+\d+ Candles?:  first clear 1, .*rank 1$/.test(line), `the Candles line names the first clear and the rank milestone (${line})`);
    const after = await h.lua('return PP_NS.Economy.balance(PP_NS.db)');
    const total = await h.lua('return PP_NS.db.lastResult.currency.total');
    h.expect(after - before === total, `the line's total is the balance rise (${before} -> ${after}, +${total})`);
    console.log(`candles line: ${line}`);
    await h.shot('veteran-02-results-candles-line', 400);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
