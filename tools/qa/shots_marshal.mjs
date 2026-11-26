// #95: the Shire Steward's late step on Team, and the Shire Marshal's Muster the Shire in Maraudon. At its first cap (40) the
// evolve line says the step waits for a limit break; at 45, limit-broken once, with a Dawn Crystal and the gold it is ready;
// after the step the Shire Marshal's card shows its 4-star cap and its skill. In Maraudon the skill turns the board's
// Poison orbs Holy. UI scale 1.0 and 0.64.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_marshal.mjs [outDir=_scratch/shots-marshal]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-marshal';
const T = 'PP_SCREEN.team';
const plain = (s) => (s || '').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, '');
const fits = (label) => `local l = ${label}; return (l:GetStringWidth() or 0) <= (l:GetWidth() or 0) + 0.5`;
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `marshal-${tag}`, { scale });
  const select = async (key) => {
    const i = await h.lua(`for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and c.info.key == "${key}" then return i end end return 0`);
    h.expect(i > 0, `${key} has a card`);
    await h.click(`${T}.grid.cells[${i}]`);
    await h.unhover();
  };
  const evoLine = async () => plain(await h.lua(`return ${T}.detail.evolveLine:GetText()`));
  try {
    await h.start('peon');
    // The Shire Steward (slot 2) at its first cap.
    await h.lua(`local p = PP_NS.db.profile; local e = p.collection[p.teams[1][2]]
      e.key, e.level, e.xp = "human_peasant_ascended", 40, 0
      p.items.holy_essence = 1; p.gold = 5000
      PP_NS.UI.Show("team"); return 1`);
    await select('human_peasant_ascended');
    const at40 = await evoLine();
    console.log(`  ${tag} at 40: ${at40}`);
    h.expect(at40.includes('level 45 (limit breaks first)'), 'the evolve line says a limit break comes first');
    h.expect(await h.lua(fits(`${T}.detail.evolveLine`)) === true, 'the evolve line fits its box');
    await h.shot('marshal-01-steward-at-40', 250);
    // Limit-broken once and at 45: ready.
    await h.lua(`local p = PP_NS.db.profile; local e = p.collection[p.teams[1][2]]; e.limitBreak, e.level = 5, 45; PP_NS.UI.Refresh(); return 1`);
    await select('human_peasant_ascended');
    const at45 = await evoLine();
    console.log(`  ${tag} at 45: ${at45}`);
    h.expect(at45.includes('(ready)') && !at45.includes('limit breaks first'), 'at 45, limit-broken once, the step is ready');
    h.expect(await h.lua(fits(`${T}.detail.evolveLine`)) === true, 'the ready line fits its box');
    await h.shot('marshal-02-steward-ready', 250);
    await h.hover(`${T}.detail.evolve`);
    await h.adv(200);
    await h.shot('marshal-03-evolve-tooltip', 150, 300);
    await h.unhover();
    // The step, committed through the core: the Shire Marshal's card.
    await h.lua(`local p = PP_NS.db.profile; assert(PP_NS.Game.evolve(PP_NS.db, p.teams[1][2])); PP_NS.UI.Refresh(); return 1`);
    await select('human_peasant_marshal');
    h.expect(await h.lua(`local p = PP_NS.db.profile; return p.collection[p.teams[1][2]].key`) === 'human_peasant_marshal', 'the Shire Marshal');
    const skill = plain(await h.lua(`return ${T}.detail.activeText:GetText()`));
    console.log(`  ${tag} skill: ${skill}`);
    h.expect(/Poison orbs into Holy/.test(skill), 'the card names the water\'s answer');
    await h.shot('marshal-04-marshal', 250);
    // Maraudon, floor 2, with Poison orbs on the board: Muster the Shire turns them Holy.
    await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "poison", "atkDown" }) do p.tutorial[k] = true end
      for _, e in pairs(p.collection) do e.level = 45; e.limitBreak = 10 end
      p.dungeons.maraudon = { unlocked = true, clears = 0 }; ns.Stages.markCleared(p.dungeons.maraudon, "maraudon")
      local r = assert(ns.Game.startRun(ns.db, "maraudon", 95))
      r.floor = 2; ns.Run.spawnFloor(r, ns.RNG.new(95), {}, r.firstClear)
      r.hp, r.maxHp = 90000, 90000
      r.board = ns.Board.fromRows({"FINLDH", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL"})
      for _, i in ipairs({ 3, 8, 15, 22, 27 }) do r.board.cells[i] = "poison" end
      r.team[2].cd = 0
      ns.UI.Show("battle"); return 1`);
    await h.adv(1600);
    await h.shot('marshal-05-poison-board', 300);
    await h.lua('PP_NS.Screens.battle._onCardClick(2); return 1');
    await h.adv(2500);
    const left = await h.lua('return PP_NS.Board.counts(PP_NS.db.run.board).poison or 0');
    h.expect(left === 0, `${tag}: no Poison orb left after Muster the Shire (${left})`);
    await h.shot('marshal-06-after-muster', 300);
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
