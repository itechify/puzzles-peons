// Awakenings (#5): the icon row on the Team detail panel and a chip's tooltip, a creature tooltip with its awakenings,
// the team's totals on the Team header and on Home (one team, then five teams), and the move timer in battle.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_awakenings.mjs [outDir=_scratch/shots-awakenings]
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-awakenings', 'awaken');
try {
  await h.start('murloc');
  const T = 'PP_SCREEN.team', H = 'PP_SCREEN.home';
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, e in pairs(p.collection) do e.level = 14 end
    local uid = ns.Profile.addCreature(p, "water_elemental", 0)
    p.collection[uid].level = 14
    p.teams[1][5] = uid
    p.tutorial.helperHint = true; p.tutorial.drag = true
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  await h.shot('awaken-01-home-one-team', 250);
  await h.hover(`${H}.team.awaken.chips[1]`);
  await h.shot('awaken-02-home-chip-tooltip', 200, 340);
  await h.hover(`${H}.team.awaken.chips[6]`);
  await h.shot('awaken-03-home-more-tooltip', 200, 340);
  await h.unhover();

  await h.lua('PP_NS.UI.Show("team"); return 1');
  await h.click(`${T}.slots[1]`);
  await h.unhover();
  await h.repaint('team');
  await h.shot('awaken-04-team-leader-selected', 250);
  await h.hover(`${T}.detail.awaken.chips[1]`);
  await h.shot('awaken-05-detail-chip-tooltip', 200, 340);
  await h.hover(`${T}.awaken`);
  await h.shot('awaken-06-header-chip-tooltip', 200, 340);
  await h.hover(`${T}.slots[2]`);
  await h.shot('awaken-07-creature-tooltip', 200, 340);
  await h.unhover();

  // An evolved leader with five awakenings, the gold in five figures and five saved teams.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    local lead = p.collection[p.teams[1][1]]
    lead.key = "murloc_tidecaller"
    p.gold = 12345
    for i = 2, 5 do p.teams[i] = { p.teams[1][1], p.teams[1][2] } end
    ns.UI.Refresh(); return 1`);
  await h.lua('PP_NS.UI.Show("team"); return 1');
  await h.click(`${T}.slots[1]`);
  await h.unhover();
  await h.repaint('team');
  await h.shot('awaken-08-team-evolved-five-teams', 250);
  await h.goHome();
  await h.shot('awaken-09-home-five-teams', 250);

  // Battle: the move timer with the team's Extend Time (Tidecaller, Coastrunner, Water Elemental).
  await h.openDungeon('elwynn');
  await h.lua('PP_NS.Game.startRun(PP_NS.db, "elwynn", 42); PP_NS.UI.Show("battle"); return 1');
  await h.adv(1500);
  await h.shot('awaken-10-battle', 250);
  await h.lua('PP_NS.Game.abandonRun(PP_NS.db); PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
} finally {
  process.exitCode = await h.close();
}
