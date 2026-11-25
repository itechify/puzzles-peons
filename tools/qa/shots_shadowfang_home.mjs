// Home with four dungeons: locked Shadowfang (not scrolled, scrolled), the "N more" tabs and their tooltip,
// Shadowfang open (the list opens on it), its Heroic face (Blood Moon), a run in progress with a contract.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_shadowfang_home.mjs [outDir=_scratch/shots-shadowfang-home]
import { launch } from './shots_harness.mjs';
import { openDungeonLua } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-shadowfang-home', 'sfk-home');
try {
  await h.start('peon');
  const H = 'PP_SCREEN.home';
  const cell = async (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.dungeons.elwynn = { unlocked = true, clears = 6, best = 9 }
    p.dungeons.westfall = { unlocked = true, clears = 2, best = 13 }
    p.dungeons.deadmines = { unlocked = true, clears = 0 }
    p.medals = { elwynn = { cleared = true, swift = true }, westfall = { cleared = true } }
    p.gold = 640
    for _, e in pairs(p.collection) do e.level = 12 end
    p.tutorial.helperHint = true; p.tutorial.drag = true
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  await h.shot('home-01-four-dungeons-top', 250);
  await h.hover(`${H}.list.more[2]`);
  await h.shot('home-02-more-tab-tooltip', 200, 340);
  await h.unhover();
  // #69: Ragefire Chasm comes before the Deadmines, so the list may open a row down; the top tab returns it there.
  const offset0 = await h.lua(`return ${H}.list.offset`);
  await h.wheel(`${H}.list`, -1, 1);
  await h.unhover();
  await h.repaint('home');
  await h.shot('home-03-scrolled-locked-shadowfang', 250);
  await h.hover(`${H}.list.cells[${await h.seekCell('shadowfang')}]`);
  await h.shot('home-04-locked-shadowfang-tooltip', 200, 340);
  await h.unhover();
  // The top tab scrolls back with a click.
  await h.click(`${H}.list.more[1]`);
  await h.unhover();
  h.expect(await h.lua(`return ${H}.list.offset`) === offset0, 'a click on the top tab scrolls the list back up');

  // The Deadmines cleared: Shadowfang opens, and the list opens on it.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.dungeons.deadmines = { unlocked = true, clears = 3, best = 16 }
    p.dungeons.shadowfang = { unlocked = true, clears = 0 }
    p.medals.deadmines = { cleared = true }
    for _, e in pairs(p.collection) do e.level = 18 end
    return 1`);
  await h.goHome();
  h.expect((await cell('shadowfang')) > 0, 'Home opens with the newly opened Shadowfang card on screen');
  await h.shot('home-05-shadowfang-open', 250);
  await h.hover(`${H}.list.cells[${await h.seekCell('shadowfang')}]`);
  await h.shot('home-06-shadowfang-tooltip', 200, 340);
  await h.unhover();

  // Cleared with the Heroic open: the Blood Moon face.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.dungeons.shadowfang = { unlocked = true, clears = 2, best = 17 }
    p.medals.shadowfang = { cleared = true }
    for _, e in pairs(p.collection) do e.level = 20 end
    return 1`);
  await h.goHome();
  await h.click(`${H}.list.cells[${await h.seekCell('shadowfang')}].mode.halves[2]`); // #76: a longer list
  await h.unhover();
  await h.repaint('home');
  await h.shot('home-07-shadowfang-heroic-face', 250);
  await h.hover(`${H}.list.cells[${await h.seekCell('shadowfang')}]`);
  await h.shot('home-08-shadowfang-heroic-tooltip', 200, 340);
  await h.unhover();

  // The fullest Home: a run in progress (banner), a contract, the helper hint.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.tutorial.helperHint = nil
    ns.Game.setContract(ns.db, "kobold_miner")
    ${openDungeonLua('shadowfang')}
    ns.Game.startRun(ns.db, "shadowfang", 77)
    return 1`);
  await h.goHome();
  await h.shot('home-09-run-in-progress-tight', 250);
  await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
} finally {
  process.exitCode = await h.close();
}
