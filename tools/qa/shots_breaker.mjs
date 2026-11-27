// #104: the Tunnel Warden's late step to the Tunnel Breaker, with its own art. On Team: the Warden at 48 (both limit breaks)
// with a Rime Pearl and the gold is ready; the Evolve button opens the confirmation; after it the Breaker's card shows its
// own model entry (display 129961) and portrait. In the Sunken Temple: Rockfall through the real card click, several frames
// across its strike and the Fire orbs it spawns. UI scale 1.0 and 0.64.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_breaker.mjs [outDir=_scratch/shots/breaker]
// Emulator rendering only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots/breaker';
const T = 'PP_SCREEN.team';
const plain = (s) => (s || '').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, '');
const fits = (label) => `local l = ${label}; return (l:GetStringWidth() or 0) <= (l:GetWidth() or 0) + 0.5`;
let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `breaker-${tag}`, { scale });
  const select = async (key) => {
    const i = await h.lua(`for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and c.info.key == "${key}" then return i end end return 0`);
    h.expect(i > 0, `${key} has a card`);
    await h.click(`${T}.grid.cells[${i}]`);
    await h.unhover();
  };
  try {
    await h.start('kobold');
    // The Tunnel Warden (slot 2) at 48, limit-broken twice, with a Rime Pearl and the gold.
    await h.lua(`local p = PP_NS.db.profile; local e = p.collection[p.teams[1][2]]
      e.key, e.level, e.xp, e.limitBreak = "kobold_tunneler_ascended", 48, 0, 10
      p.items.frost_essence = 1; p.gold = 5000
      PP_NS.UI.Show("team"); return 1`);
    await select('kobold_tunneler_ascended');
    const ready = plain(await h.lua(`return ${T}.detail.evolveLine:GetText()`));
    console.log(`  ${tag} at 48: ${ready}`);
    h.expect(ready.includes('Tunnel Breaker') || ready.includes('(ready)'), 'the Warden is ready to step');
    h.expect(await h.lua(fits(`${T}.detail.evolveLine`)) === true, 'the evolve line fits its box');
    await h.shot('breaker-01-warden-ready', 250);
    // The real Evolve button: one form, so the confirmation opens.
    await h.click(`${T}.detail.evolve`);
    await h.adv(300);
    await h.shot('breaker-02-confirm', 250);
    // The dialog's Evolve: the topmost "Evolve" text (the detail panel has a button of the same name).
    await h.evaluate(`{ const hits = T.w().findRegions(r => r.objectType === 'FontString' && r.isVisible() && r.plainText() === 'Evolve');
      hits.sort((a, b) => b.parent.GetFrameLevel() - a.parent.GetFrameLevel()); T.w().click(...T.w().centerOf(hits[0].parent)); } true`);
    await h.adv(600);
    h.expect(await h.lua(`local p = PP_NS.db.profile; return p.collection[p.teams[1][2]].key`) === 'kobold_tunneler_breaker', 'the confirmation made the Tunnel Breaker');
    await h.shot('breaker-03-evolved', 250);
    await select('kobold_tunneler_breaker');
    const entry = await h.lua(`local e = PP_NS.Models.Entry("kobold_tunneler_breaker"); return e and e.display or 0`);
    h.expect(entry === 129961, `the Breaker's model entry is its own (${entry})`);
    const skill = plain(await h.lua(`return ${T}.detail.activeText:GetText()`));
    console.log(`  ${tag} skill: ${skill}`);
    await h.shot('breaker-04-breaker-card', 250);
    // The Sunken Temple, its first floor, with the Breaker's skill charged: Rockfall through the card.
    await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true
      for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "poison", "atkDown" }) do p.tutorial[k] = true end
      for _, e in pairs(p.collection) do e.level = 48; e.limitBreak = 10 end
      p.dungeons.sunken_temple = { unlocked = true, clears = 0 }; ns.Stages.markCleared(p.dungeons.sunken_temple, "sunken_temple")
      local r = assert(ns.Game.startRun(ns.db, "sunken_temple", 104))
      r.hp, r.maxHp = 90000, 90000
      for _, e in ipairs(r.enemies) do e.hp, e.maxHp = 60000, 60000 end
      r.board = ns.Board.fromRows({"DHLNDI", "NDHLIN", "LNDHNL", "INLDHD", "DLNIDH"})
      r.team[2].cd = 0
      ns.UI.Show("battle"); return 1`);
    await h.adv(1600);
    await h.shot('breaker-05-battle-ready', 300);
    const fire0 = await h.lua('return PP_NS.Board.counts(PP_NS.db.run.board).fire or 0');
    const hp0 = await h.lua('return PP_NS.db.run.enemies[1].hp');
    await h.lua('PP_NS.Screens.battle._onCardClick(2); return 1');
    // Frames at 150, 300, 450 and 700 ms into the skill.
    for (const [i, step] of [[1, 150], [2, 150], [3, 150], [4, 250]]) {
      await h.adv(step);
      await h.shot(`breaker-06-cavein-${i}`, 100);
    }
    await h.adv(2000);
    const fire1 = await h.lua('return PP_NS.Board.counts(PP_NS.db.run.board).fire or 0');
    const hp1 = await h.lua('return PP_NS.db.run.enemies[1].hp');
    console.log(`  ${tag} Rockfall: Fire ${fire0} -> ${fire1}, enemy HP ${hp0} -> ${hp1}`);
    h.expect(fire1 === fire0 + 3 && hp1 < hp0, `${tag}: Rockfall struck and spawned 3 Fire orbs`);
    await h.shot('breaker-07-after-cavein', 300);
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
