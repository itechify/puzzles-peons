// #62: the six-member team row in battle, on Home and on the Team screen (five own creatures and the borrowed helper on
// the right, set apart), at UI scale 1.0 and 0.64. Each scale gets its own folder.
// Usage: node tools/emulator/build.mjs && node tools/qa/shots_teamsix.mjs [outDir]
// Rendering in the emulator only: models are placeholders and fonts approximate the client's.
import { launch } from './shots_harness.mjs';
import { openDungeonLua } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-teamsix';
let failed = false;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/scale${tag}`, `teamsix${tag}`, { scale });
  try {
    await h.start('murloc');
    await h.setPaused(true);
    // A Westfall-ready profile: the Murloc squad plus a Kobold Miner in slot 5, the Book holding Elwynn, the hints seen.
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      p.tutorial.drag = true; p.tutorial.helperHint = true
      for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1 } end
      local miner = ns.Profile.addCreature(p, "kobold_miner", 0)
      p.teams[1][5] = miner
      for _, e in pairs(p.collection) do e.level = 8 end
      ns.Game.adventurerDay(ns.db, 20415, 62)
      return true`);
    // A guildmate's helper picked for the next run (the picker's job, #61): it fills slot 6 on Home and Team.
    const picked = await h.lua(`local ns = PP_NS; local Net = ns.HelperNet
      if not (Net and Net.Available and Net.Available()) then return "no net" end
      ns.Helpers.receive(Net._roster(), "Gromm Stonebreaker", "H:1:black_whelp:12:1:", GetTime(), "Someone Else")
      return Net.Pick("gromm-stonebreaker") and "picked" or "gone"`);
    h.expect(picked === 'picked', `a helper is picked for the next run (${picked})`);
    await h.goHome();
    await h.adv(400);
    await h.shotScreen('01-home-six');
    // Team screen: five own slots, the helper set apart on the right.
    await h.lua('PP_NS.UI.Show("team"); return true');
    await h.adv(400);
    await h.shotScreen('02-team-six');
    // Without a pick: the dim "+ Helper" place.
    await h.lua('PP_NS.HelperNet.ClearPick(); PP_NS.UI.Show("team"); return true');
    await h.adv(300);
    await h.shotScreen('03-team-no-helper');
    // Battle: five own and an adventurer in slot 6.
    const adv = await h.lua(`local ns = PP_NS
      local rec = ns.Helpers.adventurers(ns.db.profile, "westfall")[1]
      ${openDungeonLua('westfall')}
      assert(ns.Game.startRun(ns.db, "westfall", 62, { helper = rec }))
      ns.UI.Show("battle"); return rec.key .. " " .. rec.from`);
    await h.adv(1800);
    h.expect(await h.lua('return #PP_NS.db.run.team == 6 and PP_NS.db.run.team[6].helper == true'), `six members, the adventurer last (${adv})`);
    h.expect(await h.lua(`local S = PP_NS.Screens.battle._state()
      return S.cards[6]:IsVisible() and S.cards[6].baseX > S.cards[5].baseX + S.cards[5]:GetWidth() + 6`), 'the helper card stands apart');
    await h.shotScreen('04-battle-six');
    await h.hover('PP_NS.Screens.battle._state().cards[6]');
    await h.shotScreen('05-battle-helper-tooltip');
    // Four own creatures and the helper: the helper keeps the right-hand place, slot 5 stays dim.
    await h.lua(`local ns = PP_NS; ns.Game.abandonRun(ns.db); ns.Game.ackResult(ns.db)
      ns.db.profile.teams[1][5] = nil
      local rec = ns.Helpers.adventurers(ns.db.profile, "westfall")[2]
      ${openDungeonLua('westfall')}
      assert(ns.Game.startRun(ns.db, "westfall", 63, { helper = rec }))
      ns.UI.Show("battle"); return true`);
    await h.adv(1800);
    h.expect(await h.lua(`local S = PP_NS.Screens.battle._state()
      return #PP_NS.db.run.team == 5 and S.cards[5].baseX == S.cards[6].baseX and S.emptySlots[5]:IsVisible() and not S.emptySlots[6]:IsVisible()`),
      'a four-own team keeps the helper in place 6');
    await h.shotScreen('06-battle-four-plus-helper');
  } catch (e) {
    console.error(e);
    failed = true;
  } finally {
    if (await h.close()) failed = true;
  }
}
if (failed) process.exitCode = 1;
