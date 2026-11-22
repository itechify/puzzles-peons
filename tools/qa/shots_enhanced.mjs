// Screenshots of enhanced orbs (#8) and the actives enhance / attributeChange (#29), through real clicks and drags and
// the real presenter: Brilliant Cut's sparkles (mid-animation and settled, on Holy gold and next to a padlock), the
// "+3 enhanced" combo label, Kindle the Ranks turning the cards Fire, and the tooltips.
// Usage (repo root): node tools/qa/shots_enhanced.mjs [outDir]
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-enhanced', 'enhanced-' + Date.now());
const BS = 'PP_NS.Screens.battle._state()';
const idle = () => h.advUntil(`return not ${BS}.busy`, 15000, 100);
try {
  await h.start('murloc');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.active = true
    p.tutorial.enhanced = true; p.tutorial.locks = true
    local t = {}
    for i, k in ipairs({ "gnome_jewelcrafter", "twilight_flamecaller", "murloc_tidehunter", "tidewall_elemental", "kobold_gemcutter" }) do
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
    for _, m in ipairs(r.team) do m.cd = 0 end
    PP_NS.Screens.battle._sync(false) return 1`);
  await idle(); await sponge();
  // A Holy row one swap from a match, and a padlock on a Holy orb (cell 10) to see the two overlays together.
  await h.lua(`local r = PP_NS.db.run
    r.board = PP_NS.Board.fromRows({ "LLNLFI", "IDINLD", "NFDINL", "DINLDI", "FDINLD" })
    PP_NS.Board.lock(r.board, { 11 })
    PP_NS.Screens.battle._sync(false) return 1`);
  await h.hover(`${BS}.cards[1]`); await h.adv(200);
  await h.shot('01-tooltip-brilliant-cut', 100, 340);
  await h.hover(`${BS}.cards[2]`); await h.adv(200);
  await h.shot('02-tooltip-kindle', 100, 340);
  await h.unhover();
  await h.shot('03-start', 100);

  // 1. Brilliant Cut: sparkles pop onto every Holy orb.
  await h.click(`${BS}.cards[1]`);
  await h.adv(420);
  await h.shot('04-enhance-playing', 0);
  await idle(); await h.adv(500);
  h.expect(await h.lua(`local b = PP_NS.db.run.board; for i = 1, 30 do if (b.cells[i] == "holy") ~= PP_NS.Board.isEnhanced(b, i) then return false end end return true`), 'every Holy orb enhanced');
  await h.shot('05-enhance-done', 100);

  // 2. The enhanced row matches: "+3 enhanced" under the combo label.
  await sponge();
  await h.drag([4, 3]);
  let seen = false;
  for (let t = 0; t < 12000 && !seen; t += 30) {
    await h.adv(30);
    seen = await h.evaluate(`T.w().findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().includes('enhanced')).length > 0`);
  }
  h.expect(seen, 'the combo label says "+N enhanced"');
  await h.adv(200);
  await h.shot('06-enhanced-combo-label', 0);
  await idle(); await h.adv(600);
  await h.shot('07-after-move', 100);

  // 3. Kindle the Ranks: every card turns Fire.
  await sponge();
  await h.click(`${BS}.cards[2]`);
  await h.adv(380);
  await h.shot('08-attribute-change-playing', 0);
  await idle(); await h.adv(600);
  h.expect(await h.lua('for _, m in ipairs(PP_NS.db.run.team) do if m.attr ~= "fire" then return false end end return true'), 'the team is Fire');
  await h.shot('09-attribute-change-done', 100);
  await h.hover(`${BS}.hp`); await h.adv(200);
  await h.shot('10-team-status-tooltip', 100, 340);
  await h.unhover();
  const errs = await h.evaluate('T.errors()');
  h.expect(!errs || errs.length === 0, 'no Lua errors: ' + JSON.stringify(errs));
  process.exitCode = await h.close() ? 1 : 0;
} catch (e) { h.kill(); throw e; }
