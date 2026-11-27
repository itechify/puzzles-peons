// Wave 11 (#105): Celebras's form takes the Scepter of Celebras, Maraudon's second first-clear trophy. Maraudon's Home card
// tooltip before its first clear (both trophies and what they evolve), and Team with Celebras at his cap: the evolve line
// without the Scepter, then ready with it, then the evolved form with its leader skill, Clean Falls. Lua only sets up the profile.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_celebras105.mjs [outDir=_scratch/shots/celebras105]
import { launch } from './shots_harness.mjs';

const h = await launch(process.argv[2] || '_scratch/shots/celebras105', 'celebras105');
const H = 'PP_SCREEN.home';
const T = 'PP_SCREEN.team';
const plain = (s) => (s || '').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, '').replace(/\|T[^|]*\|t/g, '');
try {
  await h.start('murloc');
  await h.setPaused(true);
  await h.lua(`local ns, p = PP_NS, PP_NS.db.profile
    for _, k in ipairs(ns.DungeonOrder) do
      p.dungeons[k] = { unlocked = true, clears = 1, best = 16 }
      ns.Stages.markCleared(p.dungeons[k], k)
    end
    for _, k in ipairs({ "drag", "active", "target", "helperHint", "locks", "poison", "blight" }) do p.tutorial[k] = true end
    p.dungeons.maraudon.clears = 0
    for _, k in ipairs({ "sunken_temple", "blackrock_depths" }) do p.dungeons[k] = nil end
    local uid = ns.Profile.addCreature(p, "celebras", 0)
    p.collection[uid].level = ns.Progression.evolveLevel("celebras")
    p.gold = 6000
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  const cell = await h.seekCell('maraudon');
  if (h.expect(cell > 0, 'Maraudon has a Home card')) {
    await h.hover(`${H}.list.cells[${cell}]`);
    await h.adv(250);
    // The tooltip's lines (both trophies and what each evolves) are checked on the shot.
    await h.shot('01-maraudon-card-tooltip', 150, 300);
    await h.unhover();
  }
  const select = async (key = 'celebras') => {
    const i = await h.lua(`PP_NS.UI.Show("team"); for i, c in ipairs(${T}.grid.cells) do if c:IsVisible() and c.info and c.info.key == "${key}" then return i end end return 0`);
    if (!h.expect(i > 0, `${key} has a card on Team`)) return false;
    await h.click(`${T}.grid.cells[${i}]`);
    await h.unhover();
    return true;
  };
  const line = async () => plain(await h.lua(`return ${T}.detail.evolveLine:GetText()`));
  if (await select()) {
    console.log('  without the Scepter: ' + await line());
    h.expect((await line()).includes('Scepter of Celebras'), 'the evolve line names the Scepter');
    h.expect(await h.lua(`local l = ${T}.detail.evolveLine; return (l:GetStringWidth() or 0) <= (l:GetWidth() or 0) + 0.5`) === true, 'the evolve line fits its box');
    await h.shot('02-team-celebras-no-scepter', 250);
    await h.lua('PP_NS.db.profile.items.scepter_of_celebras = 1; PP_NS.UI.Refresh(); return 1');
    await select();
    console.log('  with the Scepter: ' + await line());
    await h.shot('03-team-celebras-ready', 250);
    // Evolved: Celebras, Keeper of the Grove, and his leader skill Clean Falls.
    await h.lua('local p = PP_NS.db.profile; for uid, e in pairs(p.collection) do if e.key == "celebras" then PP_NS.Game.evolve(PP_NS.db, uid) end end PP_NS.UI.Refresh(); return 1');
    if (await select('celebras_ascended')) {
      console.log('  evolved leader: ' + plain(await h.lua(`return (${T}.detail.leaderName:GetText() or "") .. " | " .. (${T}.detail.leaderText and ${T}.detail.leaderText:GetText() or "")`)));
      await h.shot('04-team-grove-keeper-clean-falls', 250);
    }
  }
} finally {
  process.exitCode = await h.close();
}
