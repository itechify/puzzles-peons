// Wave 10: the Candle Guard's late step on Team. At its first cap (30) the evolve line says the level comes after limit
// breaks; at 40, limit-broken, with the essence and the gold it is ready; after the step the Candle Captain's card shows
// its cap of 40 and its next limit breaks. UI scale 1.0 and 0.64.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_captain.mjs [outDir=_scratch/shots-captain]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-captain';
const T = 'PP_SCREEN.team';
const plain = (s) => (s || '').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, '');
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `captain-${tag}`, { scale });
  const select = async (key) => {
    const i = await h.lua(`for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and c.info.key == "${key}" then return i end end return 0`);
    h.expect(i > 0, `${key} has a card`);
    await h.click(`${T}.grid.cells[${i}]`);
    await h.unhover();
  };
  const evoLine = async () => plain(await h.lua(`return ${T}.detail.evolveLine:GetText()`));
  try {
    await h.start('kobold');
    // The Candle Guard (slot 3) at its first cap.
    await h.lua(`local p = PP_NS.db.profile; local e = p.collection[p.teams[1][3]]
      e.key, e.level, e.xp = "kobold_vermin_ascended", 30, 0
      p.items.fire_essence = 1; p.gold = 5000
      PP_NS.UI.Show("team"); return 1`);
    await select('kobold_vermin_ascended');
    const at30 = await evoLine();
    console.log(`  at 30: ${at30}`);
    h.expect(at30.includes('level 40 (limit breaks first)'), 'the evolve line says limit breaks come first');
    h.expect(await h.lua(`local l = ${T}.detail.evolveLine; return (l:GetStringWidth() or 0) <= (l:GetWidth() or 0) + 0.5`) === true,
      'the evolve line fits its box');
    await h.shot('captain-01-guard-at-30', 250);
    await h.hover(`${T}.detail.evolve`);
    await h.adv(200);
    await h.shot('captain-02-evolve-tooltip-at-30', 150, 300);
    await h.unhover();
    // Limit-broken twice and at 40: ready.
    await h.lua(`local p = PP_NS.db.profile; local e = p.collection[p.teams[1][3]]; e.limitBreak, e.level = 10, 40; PP_NS.UI.Refresh(); return 1`);
    await select('kobold_vermin_ascended');
    const at40 = await evoLine();
    console.log(`  at 40: ${at40}`);
    h.expect(at40.includes('(ready)') && !at40.includes('limit breaks first'), 'at 40, limit-broken, the step is ready');
    h.expect(await h.lua(`local l = ${T}.detail.evolveLine; return (l:GetStringWidth() or 0) <= (l:GetWidth() or 0) + 0.5`) === true,
      'the ready line fits its box');
    await h.shot('captain-03-guard-ready', 250);
    await h.hover(`${T}.detail.evolve`);
    await h.adv(200);
    await h.shot('captain-04-evolve-tooltip-ready', 150, 300);
    await h.unhover();
    // The step, committed through the core: the Captain's card.
    await h.lua(`local p = PP_NS.db.profile; assert(PP_NS.Game.evolve(PP_NS.db, p.teams[1][3])); PP_NS.UI.Refresh(); return 1`);
    await select('kobold_vermin_captain');
    h.expect(await h.lua(`local p = PP_NS.db.profile; return p.collection[p.teams[1][3]].key`) === 'kobold_vermin_captain', 'the Candle Captain');
    await h.shot('captain-05-captain', 250);
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
