// Ranking Tournaments (#93): the Home card beside the daily (half the row) and beside the daily and a holiday (the narrow
// end), its tooltip, the panel with a board of guildmates and friends, a grade chip's tooltip, a barred team, a battle in
// the week's dungeon, Results with the grade, the board place and the prizes, and the card after the win. UI scale 1.0
// and 0.64. The server clock is pinned inside an open-rule week (and inside Winter Veil for the three-banner row).
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_tournament.mjs [outDir=_scratch/shots-tournament]
import { launch } from './shots_harness.mjs';

const base = process.argv[2] || '_scratch/shots-tournament';
const H = 3600;
const at = (y, m, d, hour = 18) => Date.UTC(y, m - 1, d) / 1000 + hour * H;
const HS = 'PP_SCREEN.home';
const READY = `local p = PP_NS.db.profile; p.tutorial.drag = true
  for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 1, best = 9 }; PP_NS.Stages.markCleared(p.dungeons[k], k) end
  for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown" }) do p.tutorial[k] = true end
  for _, e in pairs(p.collection) do e.level = 24 end
  PP_NS.UI.Refresh(); return 1`;
// The first week from `t` whose rule is "open" (so the murlocs may enter): its clock.
const OPEN_WEEK = (t) => `local T = PP_NS.Tournament; local t = ${t}
  for i = 0, 40 do local w = T.week(nil, t + i * 604800); if T.build(w.id).rule.id == "open" then return t + i * 604800 end end`;
const BOARD = `local T, p = PP_NS.Tournament, PP_NS.db.profile; local w = T.week(PP_NS.db, PP_NS.UI.Data.clock()).id
  PP_NS.Game.settleTournament(PP_NS.db, PP_NS.UI.Data.clock())
  for _, e in ipairs({ { "Gromm Stonebreaker", 1940, 2, "guild" }, { "Alda-Silvermoon", 2085, 4, "friend" }, { "Kessa Ironvein", 1702, nil, "guild" },
    { "Brik", 1515, nil, "guild" }, { "Mira Dawnsong", 1850, 1, "friend" }, { "Verylongfirstname Verylongsurname", 1301, nil, "guild" } }) do
    T.hear(p, w, e[1], e[1], e[2], e[3], e[4], PP_NS.UI.Data.now())
  end
  PP_NS.UI.Refresh(); return 1`;

let failed = 0;
for (const scale of [1, 0.64]) {
  const tag = scale === 1 ? '100' : '064';
  const h = await launch(`${base}/${tag}`, `tournament-${tag}`, { scale });
  try {
    await h.evaluate(`T.w().setServerTime(${at(2026, 11, 25)}); true`);
    await h.start('murloc');
    const open = await h.lua(OPEN_WEEK(at(2026, 11, 25)));
    await h.evaluate(`T.w().setServerTime(${open}); true`);
    await h.lua(READY);
    await h.goHome();
    h.expect(await h.lua(`return ${HS}.tournamentBanner:IsShown()`) === true, 'the card shows');
    await h.shot('tournament-01-home-card', 250);
    await h.hover(`${HS}.tournamentBanner`);
    await h.adv(200);
    await h.shot('tournament-02-card-tooltip', 150, 260);
    await h.unhover();
    // The board: guildmates and friends.
    await h.lua(BOARD);
    await h.click(`${HS}.tournamentBanner`);
    await h.adv(250);
    h.expect(await h.lua(`return ${HS}.tournamentPanel and ${HS}.tournamentPanel:IsShown()`) === true, 'the card opens the panel');
    await h.shot('tournament-03-panel-board', 250);
    await h.hover(`${HS}.tournamentPanel.chips[1]`);
    await h.adv(200);
    await h.shot('tournament-04-grade-tooltip', 150, 260);
    await h.hover(`${HS}.tournamentPanel.board.rows[1]`);
    await h.adv(200);
    await h.shot('tournament-05-row-tooltip', 150, 260);
    await h.unhover();
    // A run in the week's dungeon: the first floor, then a quick win.
    await h.click(`${HS}.tournamentPanel.start`);
    await h.adv(2500);
    h.expect(await h.lua('return PP_NS.db.run and PP_NS.db.run.tournament ~= nil') === true, 'Start begins a tournament run');
    await h.shot('tournament-06-battle', 300);
    await h.lua(`local ns = PP_NS
      while ns.db.run do
        -- A fast, big-combo win: grade S, so Results shows every prize and the title.
        ns.db.run.stats = ns.db.run.stats or {}; ns.db.run.turn = 0; ns.db.run.stats.bestCombo = 9; ns.db.run.stats.totalDamage = 50000
        for i, e in ipairs(ns.db.run.enemies) do if not e.dead then if i == 1 then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end end end
        ns.db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
        ns.Game.submitMove(ns.db, ns.Dungeons.elwynn.tutorial.path, ns.UI.Data.clock())
      end
      ns.UI.Show("results"); return 1`);
    await h.adv(7000);
    h.expect(await h.lua('local r = PP_NS.db.lastResult; return r and r.tournament and r.tournament.score ~= nil') === true, 'the win is scored');
    await h.shot('tournament-07-results', 300);
    await h.lua(`PP_SCREEN = rawget(_G, "PP_SCREEN") or {}
      for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.rankedBox then PP_SCREEN.results = c end end return 1`);
    await h.hover('PP_SCREEN.results.rankedBox');
    await h.adv(200);
    await h.shot('tournament-08-results-tooltip', 150, 260);
    await h.unhover();
    await h.lua('PP_NS.Game.ackResult(PP_NS.db); PP_NS.UI.Show("home"); return 1');
    await h.goHome();
    await h.shot('tournament-09-home-after-win', 250);
    await h.click(`${HS}.tournamentBanner`);
    await h.adv(250);
    await h.shot('tournament-10-panel-after-win', 250);
    // A rule week that bars the team.
    await h.lua(`local T = PP_NS.Tournament; local t = PP_NS.UI.Data.now()
      for i = 1, 40 do local w = T.week(nil, t + i * 604800); local r = T.build(w.id).rule.id
        if r ~= "open" and not T.teamAllowed(r, PP_NS.Run.teamMembers(PP_NS.db.profile)) then _G.PP_BARRED = t + i * 604800; break end end
      return 1`);
    const barred = await h.lua('return PP_BARRED');
    if (barred) {
      await h.evaluate(`T.w().setServerTime(${barred}); true`);
      await h.lua('PP_NS.UI.Refresh() return 1');
      await h.adv(250);
      if (!await h.lua(`return ${HS}.tournamentPanel:IsShown()`)) await h.click(`${HS}.tournamentBanner`);
      await h.adv(250);
      await h.shot('tournament-11-panel-barred-last-week', 250);
    }
    await h.click(`${HS}.tournamentPanel.close`);
    await h.adv(150);
    // Three banners: Winter Veil, the daily and the tournament.
    await h.evaluate(`T.w().setServerTime(${at(2026, 12, 20)}); true`);
    await h.lua(`local db = PP_NS.db; PP_NS.Game.settleTournament(db, PP_NS.UI.Data.clock())
      local t = db.profile.tournament; t.best, t.grade = 2100, "S"; PP_NS.UI.Refresh() return 1`);
    await h.goHome();
    h.expect(await h.lua(`return ${HS}.eventBanner:IsShown() and ${HS}.dailyBanner:IsShown() and ${HS}.tournamentBanner:IsShown()`) === true, 'three banners share the row');
    await h.shot('tournament-12-home-three-banners', 250);
    await h.hover(`${HS}.tournamentBanner`);
    await h.adv(200);
    await h.shot('tournament-13-narrow-card-tooltip', 150, 260);
    await h.unhover();
  } catch (e) {
    console.log('ERROR', e.stack || e);
    h.failed++;
  }
  failed += await h.close();
}
process.exit(failed ? 1 : 0);
