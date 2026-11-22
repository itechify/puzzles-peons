// Screenshots of the new active effects (#27, #28), through real clicks and drags and the real presenter:
// board change, a bottom row, a left column, haste on the cooldown badges and its refusal, Dead Calm's chips,
// the "+2 from skill" banner on the next move, and the tooltips.
// Usage (repo root): node tools/qa/shots_active_fx.mjs [outDir]
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-active-fx', 'active-fx-' + Date.now());
const BS = 'PP_NS.Screens.battle._state()';
const idle = () => h.advUntil(`return not ${BS}.busy`, 15000, 100);
try {
  await h.start('murloc');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.active = true
    local t = {}
    for i, k in ipairs({ "harvest_reaper", "kobold_gemcutter", "tidewall_elemental", "master_tinker", "wailing_banshee" }) do
      t[i] = ns.Profile.addCreature(p, k, 0)
      p.collection[t[i]].level = 15
    end
    p.teams[p.activeTeam] = t
    ns.UI.Refresh(); return 1`);
  await h.goHome();
  await h.click('PP_SCREEN.home.list.cells[1].start');
  await h.sleep(1200); await h.setPaused(true); await h.adv(1000);
  h.expect(await h.lua('return PP_NS.db.run ~= nil'), 'run started');
  const sponge = () => h.lua(`local r = PP_NS.db.run
    for _, e in ipairs(r.enemies) do e.hp, e.maxHp, e.cd, e.cdMax, e.endure = 50000, 60000, 50, 50, nil end
    PP_NS.Screens.battle._sync(false) return 1`);
  const cds = (list) => h.lua(`local r = PP_NS.db.run; local c = {${list.join(',')}}
    for i, m in ipairs(r.team) do m.cd = c[i] or 0 end PP_NS.Screens.battle._sync(false) return 1`);
  await idle(); await sponge(); await cds([0, 0, 0, 0, 0]);
  await h.hover(`${BS}.cards[1]`); await h.adv(200);
  await h.shot('01-team-tooltip-board-change', 100, 340);
  await h.unhover();
  await h.shot('02-start', 100);

  // 1. Board change (mid-animation, then settled).
  await h.click(`${BS}.cards[1]`);
  await h.adv(450);
  await h.shot('03-board-change-playing', 0);
  await idle(); await h.adv(500);
  h.expect(await h.lua(`local b = PP_NS.db.run.board; for i = 1, 30 do local t = b.cells[i]; if t ~= "fire" and t ~= "nature" and t ~= "heal" then return false end end return #PP_NS.Board.findCombos(b) == 0`), 'board change: only Fire, Nature and Heal, no match');
  await h.shot('04-board-change-done', 100);

  // 2. Bottom row of Fire, then a left column of Frost.
  await h.click(`${BS}.cards[2]`);
  await h.adv(400);
  await h.shot('05-row-playing', 0);
  await idle(); await h.adv(400);
  await h.shot('06-row-done', 100);
  await h.click(`${BS}.cards[3]`);
  await idle(); await h.adv(500);
  await h.shot('07-column-done', 100);

  // 3. Haste on the cooldown badges.
  await cds([5, 1, 0, 0, 3]);
  await h.shot('08-before-haste', 100);
  await h.click(`${BS}.cards[4]`);
  await h.adv(350);
  await h.shot('09-haste-playing', 0);
  await idle(); await h.adv(600);
  await h.shot('10-haste-done', 100);
  // Nothing to charge: refused.
  await cds([0, 0, 0, 0, 0]);
  await h.click(`${BS}.cards[4]`);
  await h.adv(300);
  await h.shot('11-haste-refused', 0);
  await h.adv(1800);

  // 4. Dead Calm: chips, then the next move spends the combos.
  await h.click(`${BS}.cards[5]`);
  await idle(); await h.adv(700);
  await h.shot('12-dead-calm-chips', 100);
  await h.hover(`${BS}.cards[5]`); await h.adv(200);
  await h.shot('13-dead-calm-tooltip', 100, 340);
  await h.unhover();
  await sponge();
  await h.drag([1, 2, 8]);
  let seen = false;
  for (let t = 0; t < 12000 && !seen; t += 40) {
    await h.adv(40);
    seen = await h.evaluate(`T.w().findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().includes('from skill')).length > 0`);
  }
  h.expect(seen, 'the banner says "+N from skill"');
  await h.adv(160);
  await h.shot('14-extra-combos-banner', 0);
  await idle(); await h.adv(600);
  await h.shot('15-after-move-calm-left', 100);
  const errs = await h.evaluate('T.errors()');
  h.expect(!errs || errs.length === 0, 'no Lua errors: ' + JSON.stringify(errs));
  process.exitCode = await h.close() ? 1 : 0;
} catch (e) { h.kill(); throw e; }
