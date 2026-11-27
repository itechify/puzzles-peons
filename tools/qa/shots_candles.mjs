// Candles (#42): the balance in the window header (empty, part-full meter, five digits beside six-digit gold), its
// tooltip with the recent earnings, the toast (alone at the top of the screen with the window closed, docked
// beside the open window, several rewards in one, the weekly limit), the header on the battle and results screens,
// and the Settings switch. World events come from the emulator's world helpers; Lua only sets up the profile.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_candles.mjs [outDir=_scratch/shots-candles]
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-candles', 'candles');
const W = (code) => h.evaluate(`(() => { const w = T.w(); ${code}; return true; })()`);
// A Feat alert has a title and no text line, so the text is optional.
const toast = () => h.lua('local s = PP_NS.Toasts.State(); return (s.shown and s.current) and ((s.current.title or "") .. " / " .. (s.current.text or "")) or ""');
// Lets the toast on screen (and any behind it) finish.
const drain = async () => { for (let i = 0; i < 80 && ((await toast()) !== '' || (await h.lua('return PP_NS.Toasts.State().queued')) > 0); i++) await h.adv(250); await h.adv(600); };
try {
  await h.start('kobold');
  await h.setPaused(true);
  await W('w.setServerTime(1795017600)');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, e in pairs(p.collection) do e.level = 12 end
    p.gold = 1250
    ns.UI.Refresh(); return 1`);

  // --- The header before anything is earned, and its tooltip.
  await h.goHome();
  await h.shot('01-home-header-empty', 250);
  await h.hover('PuzzlesPeonsFrame.candles');
  h.expect(/Nothing earned yet/.test(await h.lua('local t = {} for i = 1, GameTooltip:NumLines() do t[#t + 1] = _G["GameTooltipTextLeft" .. i]:GetText() end return table.concat(t, " | ")')), 'the empty tooltip says nothing is earned yet');
  await h.shot('02-header-tooltip-empty', 200, 300);
  await h.unhover();

  // --- With the window closed: kills fill the meter, the 50th pays, and the toast shows at the top of the screen.
  await h.evaluate(`T.w().runSlash('/pp')`);
  await h.adv(200);
  await W('for (let i = 0; i < 50; i++) w.killUnit({ name: "Kobold Vermin", xp: 45 })');
  await h.adv(900);
  h.expect((await toast()) === '+1 Candle / Kills and quests', `the meter toast shows (${await toast()})`);
  await h.shotScreen('03-toast-window-closed', 200);
  await drain();

  // --- Window open: a dungeon boss toast docks beside it; the header shows the balance and a part-full meter.
  await h.evaluate(`T.w().runSlash('/pp')`);
  await h.adv(400);
  await W('w.setPlayer({ level: 20 }); w.turnInQuest(101, 500, 100); w.levelUp(21); w.discoverArea("Sentinel Hill", 40)');
  await W('w.setInstance("party"); w.killBoss(1144, "Edwin VanCleef", { level: 21 })');
  await h.adv(900);
  h.expect((await toast()) === '+1 Candle / Dungeon boss: Edwin VanCleef', `the boss toast shows (${await toast()})`);
  await h.shot('04-toast-docked-boss', 200, 260);
  await drain();

  // --- Several rewards at once share a toast.
  await W('w.killBoss(1145, "Cookie", { level: 21 }); w.killBoss(1146, "Mr. Smite", { level: 21 }); w.setInstance("raid"); w.killBoss(3000, "Onyxia", { level: -1, size: 40 })');
  await h.adv(900);
  h.expect((await toast()) === '+4 Candles / From 3 rewards', `the merged toast shows (${await toast()})`);
  await h.shot('05-toast-merged', 200, 260);
  await drain();

  // --- The weekly limit: the last earnings, then the limit's own toast.
  await W('w.setInstance("party"); for (let i = 0; i < 30; i++) w.killBoss(2000 + i, "Boss " + i, { level: -1 })');
  await h.adv(900);
  await h.shot('06-toast-before-limit', 200, 260);
  for (let i = 0; i < 60 && !/Weekly limit/.test(await toast()); i++) await h.adv(250);
  await h.adv(400);
  h.expect(/^Weekly limit reached \/ Dungeon bosses pay again/.test(await toast()), `the limit toast shows (${await toast()})`);
  await h.shot('07-toast-weekly-limit', 200, 260);
  await drain();
  await W('w.setInstance(null)');

  // --- The tooltip with the meter, the week and the recent earnings.
  await h.goHome();
  await h.hover('PuzzlesPeonsFrame.candles');
  await h.shot('08-header-tooltip-recent', 200, 300);
  await h.unhover();

  // --- Battle: the balance sits left of the Menu button. Results: a won run's Candles and their toast.
  await h.openDungeon('elwynn');
  await h.lua(`local ns = PP_NS
    ns.Game.startRun(ns.db, "elwynn", 77); ns.UI.Show("battle"); return 1`);
  await h.adv(1500);
  await h.shot('09-battle-header', 250);
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    run.floor = run.floors
    ns.Run.spawnFloor(run, ns.RNG.new(5), {}, false)
    local first = true
    for _, e in ipairs(run.enemies) do
      if first then e.hp, e.def, e.status, e.recruit, first = 1, 0, {}, nil, false else e.dead, e.hp = true, 0 end
    end
    run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
    ns.Screens.battle._sync(false); return 1`);
  await h.adv(300);
  await h.drag(await h.lua('return table.concat(PP_NS.Dungeons.elwynn.tutorial.path, ",")').then((s) => s.split(',').map(Number)));
  for (let i = 0; i < 80 && (await h.lua('return PP_NS.UI.current')) !== 'results'; i++) await h.adv(250);
  h.expect((await h.lua('return PP_NS.UI.current')) === 'results', 'the run was won');
  for (let i = 0; i < 20 && (await toast()) === ''; i++) await h.adv(200);
  // #111: Results lists the run's Candles, so no toast repeats them.
  h.expect((await toast()) === '', `no Candle toast on the results screen (${await toast()})`);
  await h.adv(3000);
  await h.shot('10-results-header-toast', 200, 260);
  await drain();
  await h.evaluate(`T.clickText('Continue')`);
  await h.adv(600);

  // --- Settings: the switch.
  await h.evaluate(`T.clickText('Settings')`);
  await h.adv(300);
  await h.shot('11-settings-candle-toasts', 250);

  // --- The widest header: five-digit Candles above six-digit gold, a full meter.
  await h.lua(`local ns = PP_NS; local e = ns.db.profile.economy
    e.balance = 99999; e.meter = 99; ns.db.profile.gold = 987654; return 1`);
  await h.goHome();
  await h.shot('12-home-header-widest', 250);
  await h.lua(`PP_NS.UI.Show("team"); return 1`);
  await h.adv(300);
  await h.shot('13-team-header-widest', 250);
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
