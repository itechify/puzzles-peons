// #83 and #80, the long game: Team's Train line once a creature reaches its cap (Game.capSinks: the limit break and what it
// needs, then plus points at the final cap), the disabled Train button's tooltip, and an ordinary Train line below the cap.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_longgame.mjs [outDir=_scratch/shots-longgame]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-longgame', 'longgame');
const T = 'PP_SCREEN.team';
const select = async (uid) => {
  const i = await h.lua(`for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and c.info.uid == ${uid} then return i end end return 0`);
  h.expect(i > 0, `creature ${uid} has a card`);
  await h.click(`${T}.grid.cells[${i}]`);
  await h.unhover();
};
const line = () => h.lua(`return (${T}.detail.trainLine:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")`);
try {
  await h.start('murloc');
  // The leader at the 2-star cap of 30, two Rime Pearls of the five its first limit break needs.
  await h.lua(`local p = PP_NS.db.profile
    p.collection[1].level, p.collection[1].xp = 30, 0
    p.collection[2].level = 12
    p.items.frost_essence = 2; p.gold = 12000
    PP_NS.UI.Show("team"); return 1`);
  await select(1);
  const capped = await line();
  console.log(`  at the cap: ${capped}`);
  h.expect(capped.includes('Limit break: 15,500 gold, Rime Pearl x5.'), 'the Train line names the limit break and what it needs');
  await h.shot('longgame-01-train-at-cap', 250);
  await h.hover(`${T}.detail.train`);
  await h.shot('longgame-02-train-at-cap-tooltip', 200, 340);
  await h.unhover();
  // Both limit breaks bought and at its final cap: plus points.
  await h.lua(`local e = PP_NS.db.profile.collection[1]; e.limitBreak, e.level = 10, 40; PP_NS.UI.Refresh(); return 1`);
  await select(1);
  const final = await line();
  console.log(`  at the final cap: ${final}`);
  h.expect(final.includes('at its final cap. Plus points in Upgrades:'), 'at the final cap it names plus points');
  await h.shot('longgame-03-train-final-cap', 250);
  // Below the cap: the ordinary Train line, priced from the curve.
  await select(2);
  const below = await line();
  console.log(`  below the cap: ${below}`);
  const price = await h.lua('local p = PP_NS.db.profile; return PP_NS.Util.fmtThousands((PP_NS.Progression.trainCostFor(p, p.collection[2])))');
  h.expect(below.includes(`${price} gold`), `the level 12 line shows the core's price (${price}, the catch-up price under a level 30 leader)`);
  await h.shot('longgame-04-train-below-cap', 250);
} finally {
  process.exitCode = await h.close();
}
