// What Candles buy (#43, #44). The Recruit screen (the offer, the pool and its rates, a row's tooltip, the button
// without the Candles), the reveal (a new recruit, the certain 3-star of the pity, a duplicate), and the continue
// offer on the battle screen (first and last), the banner after a continue, and results that say a run continued.
// Real clicks and drags; Lua only sets up the profile, the generator's state or a lethal enemy turn.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_spend.mjs [outDir=_scratch/shots-spend]
import { launch } from './shots_harness.mjs';
import { openDungeonLua } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-spend', 'spend');
const R = 'PP_SCREEN.recruit';
const BS = 'PP_NS.Screens.battle._state()';
const clickText = (s) => h.evaluate(`T.clickText(${JSON.stringify(s)})`);
try {
  await h.start('kobold');
  await h.setPaused(true);
  await h.evaluate('T.w().setServerTime(1795017600); true');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    p.tutorial.drag = true; p.tutorial.helperHint = true
    for _, e in pairs(p.collection) do e.level = 12 end
    p.gold = 1250
    PP_SCREEN.recruit = nil
    ns.UI.Refresh(); return 1`);
  const grab = () => h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.show and c.machine then PP_SCREEN.recruit = c end end return PP_SCREEN.recruit ~= nil`);
  const give = (n, key) => h.lua(`PP_NS.Economy.grant(PP_NS.db, "gift", "${key}", ${n}, 1795017600); PP_NS.Economy.markSeen(PP_NS.db, 999); PP_NS.UI.RefreshCurrency(); PP_NS.UI.Refresh(); return 1`);

  // --- The nav strip with its five buttons, and the Recruit screen without Candles.
  await h.goHome();
  await h.shot('01-home-nav-five', 250);
  await clickText('Recruit');
  await h.adv(300);
  h.expect(await grab(), 'the Recruit screen is up');
  await h.shot('02-recruit-no-candles', 250);
  await h.hover(`${R}.draw`);
  await h.shot('03-recruit-button-reason', 200, 300);
  await h.unhover();

  // --- With Candles: the screen, a row's tooltip, the list scrolled to its end.
  await give(40, 'a');
  await h.shot('04-recruit-ready', 250);
  await h.click(`${R}.poolButton`);
  await h.adv(100);
  await h.hover(`${R}.list.cells[2]`);
  await h.shot('05-recruit-row-tooltip', 200, 300);
  await h.unhover();
  await h.wheel(`${R}.list`, -1, 30);
  await h.shot('06-recruit-pool-end', 250);
  await h.wheel(`${R}.list`, 1, 30);
  await h.unhover();
  await h.click(`${R}.pool.close`);
  await h.adv(100);

  // --- A draw: mid-reveal, then its end.
  await h.click(`${R}.draw`);
  await h.adv(380);
  await h.shot('07-reveal-midway', 60);
  await h.adv(5500);
  await h.shot('08-reveal-new-recruit', 200);
  await h.click(`${R}.reveal.again`);
  await h.adv(200);

  // --- The pity: the line at 14, then the certain 3-star.
  await h.lua(`PP_NS.db.profile.draws.pity = 14; PP_NS.UI.Refresh(); return 1`);
  await h.shot('09-recruit-pity-next', 250);
  await h.click(`${R}.draw`);
  await h.adv(5500);
  await h.shot('10-reveal-certain-3-star', 200);
  await h.click(`${R}.reveal.again`);
  await h.adv(200);

  // --- A duplicate (the generator set to an owned creature), with the Candles for one more draw gone.
  await h.lua(`local ns = PP_NS; local D = ns.Draws; local pool = D.pool(); local p = ns.db.profile
    for seed = 1, 5000 do
      local key = D._roll(pool, ns.RNG.new(seed), nil)
      local e = ns.Profile.findByKey(p, key)
      if e and (e.skill or 0) < ns.Progression.skillCap(key) then p.draws.rng = seed; break end
    end
    ns.Economy.spend(ns.db, ns.Economy.balance(ns.db) - 6, "set-up")
    ns.UI.Refresh(); return 1`);
  await h.click(`${R}.draw`);
  await h.adv(5500);
  await h.shot('11-reveal-duplicate-last-candle', 200);
  await h.click(`${R}.reveal.again`);
  await h.adv(200);
  await h.shot('12-recruit-owned-rows', 250);

  // --- The continue offer.
  await give(9, 'b');
  await h.lua(`local ns = PP_NS; ${openDungeonLua('elwynn')} ns.Game.startRun(ns.db, "elwynn", 77); ns.UI.Show("battle"); return 1`);
  await h.adv(1500);
  const fall = async () => {
    await h.lua(`local ns = PP_NS; local run = ns.db.run; run.hp = 1
      for _, e in ipairs(run.enemies) do
        if not e.dead then e.cd = 1; e.intent = { key = "bite", action = "attack", text = "Bite", amount = 99999, hits = 1 } end
      end
      ns.Screens.battle._sync(false); return 1`);
    await h.drag([8, 9]);
    for (let i = 0; i < 60 && (await h.lua(`return ${BS}.busy`)); i++) await h.adv(200);
    await h.adv(600);
  };
  await h.lua(`local run = PP_NS.db.run
    run.status.poison = { dmg = 3, turns = 5 }; run.team[2].bound = 3
    PP_NS.Screens.battle._sync(false); return 1`);
  await fall();
  h.expect(await h.lua(`local c = ${BS}.continue; return c ~= nil and c:IsVisible()`), 'the continue offer is up');
  await h.shot('13-continue-offer', 250);
  await h.hover(`${BS}.continue.panel.accept`);
  await h.shot('14-continue-tooltip', 200, 300);
  await h.unhover();
  await h.click(`${BS}.continue.panel.accept`);
  await h.adv(350);
  await h.shot('15-continue-banner', 60);
  for (let i = 0; i < 40 && (await h.lua(`return ${BS}.busy`)); i++) await h.adv(200);
  await h.adv(1500);
  await h.shot('16-after-continue', 250);
  await fall();
  await h.shot('17-continue-offer-last', 250);
  await h.click(`${BS}.continue.panel.accept`);
  for (let i = 0; i < 40 && (await h.lua(`return ${BS}.busy`)); i++) await h.adv(200);
  await h.adv(1200);

  // --- A third defeat is final: the results say the run continued twice.
  await fall();
  for (let i = 0; i < 60 && (await h.lua('return PP_NS.UI.current')) !== 'results'; i++) await h.adv(250);
  h.expect((await h.lua('return PP_NS.UI.current')) === 'results', 'the third defeat goes to the results');
  await h.adv(6000);
  await h.shot('18-results-defeat-continued-twice', 250);
  await clickText('Continue');
  await h.adv(600);

  // --- A continued win: "Continued once" and the Swift line that rules it out.
  await h.lua(`local ns = PP_NS; ${openDungeonLua('elwynn')} ns.Game.startRun(ns.db, "elwynn", 78); ns.UI.Show("battle"); return 1`);
  await h.adv(1500);
  await fall();
  await h.click(`${BS}.continue.panel.accept`);
  for (let i = 0; i < 40 && (await h.lua(`return ${BS}.busy`)); i++) await h.adv(200);
  await h.adv(1200);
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
  h.expect((await h.lua('return PP_NS.UI.current')) === 'results', 'the continued run was won');
  await h.adv(8000);
  await h.shot('19-results-victory-continued-once', 250);
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
