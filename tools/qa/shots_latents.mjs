// Screenshots of shape awakenings (#6), resists and killers (#7), Awoken Bind (#17) and latent awakenings (#34), through
// real clicks and drags and the real presenter: the latent strip on the Team detail, its tooltip, the latent panel and a
// token going in, the shop's Upgrades rows, the "4 Orbs!" board callout and its single-target hit, a KILLER hit, the
// greyed Awoken Bind chip and its tooltip, Awoken Bind landing, a resisted bind, and an L of Heal orbs unbinding a card.
// Usage (repo root): node tools/qa/shots_latents.mjs [outDir]
import { launch } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-latents', 'latents-' + Date.now());
const BS = 'PP_NS.Screens.battle._state()';
const idle = () => h.advUntil(`return not ${BS}.busy`, 15000, 100);
// Advances the paused clock until a visible string contains `text`.
const waitText = async (text, maxMs = 8000) => {
  for (let t = 0; t < maxMs; t += 30) {
    await h.adv(30);
    if (await h.evaluate(`T.w().findRegions((r) => r.objectType === 'FontString' && r.isVisible() && r.plainText().includes(${JSON.stringify(text)})).length > 0`)) return true;
  }
  return false;
};
try {
  await h.start('murloc');
  await h.lua(`local ns = PP_NS; local p = ns.db.profile; p.tutorial.drag = true; p.tutorial.helperHint = true; p.tutorial.active = true
    local t = {}
    for i, k in ipairs({ "murloc_tidecaller", "murloc_forager", "murloc_oracle", "murloc_coastrunner", "water_elemental" }) do
      t[i] = ns.Profile.addCreature(p, k, 0)
      p.collection[t[i]].level = 14
    end
    p.teams[p.activeTeam] = t
    p.items.latent_hp, p.items.latent_resist_bind, p.items.latent_killer_beast, p.items.latent_atk = 3, 2, 1, 1
    p.collection[t[1]].latents = { "latent_killer_naga", "latent_hp" }
    PP_LAT_UID = t[1]
    ns.UI.Show("team", t[1]); return 1`);
  await h.adv(200);
  await h.shot('01-team-strip', 100);
  await h.hover('PP_SCREEN.team.detail.latent'); await h.adv(150);
  await h.shot('02-strip-tooltip', 100, 340);
  await h.unhover();
  await h.click('PP_SCREEN.team.detail.latent'); await h.adv(150);
  h.expect(await h.lua('return PP_SCREEN.team.latentPanel ~= nil and PP_SCREEN.team.latentPanel:IsShown()'), 'the latent panel opens');
  await h.shot('03-latent-panel', 100);
  await h.hover('PP_SCREEN.team.latentPanel.tokens[4]'); await h.adv(150);
  await h.shot('04-token-tooltip', 100, 340);
  await h.click('PP_SCREEN.team.latentPanel.tokens[4]'); await h.adv(150);
  h.expect(await h.lua('local e = PP_NS.db.profile.collection[PP_LAT_UID]; return e.latents[3] == "latent_resist_bind"'), 'a token went in');
  await h.unhover();
  await h.shot('05-token-added', 100);
  await h.click('PP_SCREEN.team.latentPanel.slots[1]'); await h.adv(150);
  await h.unhover();
  await h.shot('06-killer-removed', 100);
  await h.click('PP_SCREEN.team.latentPanel.done'); await h.adv(100);

  // The shop's Upgrades section.
  await h.evaluate(`T.clickText('Recruit')`); await h.adv(200);
  await h.evaluate(`T.clickText('Shop')`); await h.adv(200);
  await h.lua('PP_NS.UI.Refresh(); return 1');
  await h.evaluate(`(() => { const w = T.w(); const r = w.findRegions((x) => x.objectType === 'FontString' && x.isVisible() && x.plainText() === 'Supplies')[0]; if (r) { w.mouseMove(...w.centerOf(r.parent)); for (let k = 0; k < 8; k++) { w.mouseWheel(-1); w.advance(16); } } return true; })()`);
  await h.adv(200);
  await h.shot('07-shop-upgrades', 100);

  // The results with a material and two tokens.
  await h.lua(`local p = PP_NS.db.profile; local team = p.teams[p.activeTeam]
    PP_NS.db.lastResult = { result = "victory", runId = "shot1", dungeon = "westfall", floor = 5, floors = 5, turns = 12, hp = 900, maxHp = 2000,
      xp = 300, gold = 200, firstClear = false, levelUps = {}, recruits = {}, items = { "fire_essence", "latent_hp", "latent_killer_beast" },
      recap = { bestCombo = 5, totalDamage = 9000, bestHit = 2000, lowestHp = 400 }, camp = { xp = 36, count = 2, levelUps = {} },
      medals = {}, medalsMissed = {}, supplies = { used = {}, returned = {} } }
    PP_NS.UI.Show("results"); return 1`);
  await h.adv(6000);
  await h.shot('07b-results-tokens', 100);
  await h.evaluate(`T.clickText('Continue')`); await h.adv(800);

  // --- Battle.
  await h.goHome();
  await h.click('PP_SCREEN.home.list.cells[1].start');
  await h.sleep(1200); await h.setPaused(true); await h.adv(1000);
  h.expect(await h.lua('return PP_NS.db.run ~= nil'), 'run started');
  await idle();
  const sponge = () => h.lua(`local r = PP_NS.db.run
    for _, e in ipairs(r.enemies) do e.hp, e.maxHp, e.cd, e.cdMax, e.endure = 50000, 60000, 50, 50, nil end
    PP_NS.Screens.battle._sync(false) return 1`);
  await sponge();
  // Two-Pronged Attack and a killer for the first enemy's family on the leader (Frost): a 4-orb Frost line.
  await h.lua(`local r = PP_NS.db.run; local fam = PP_NS.Enemies[r.enemies[1].key].family
    PP_NS.Enemies[r.enemies[1].key].family = "beast"
    r.team[1].awakenings = { "two_pronged", "killer_beast" }
    r.board = PP_NS.Board.fromRows({ "IIILIN", "DFNLDH", "NLDFNL", "DFNLDF", "LDFNLD" })
    PP_NS.Screens.battle._sync(false) return 1`);
  await h.drag([5, 4]);
  h.expect(await waitText('4 Orbs!'), 'the board says 4 Orbs!');
  await h.adv(120);
  await h.shot('08-four-orbs-callout', 0);
  h.expect(await waitText('KILLER', 6000), 'a KILLER hit');
  await h.adv(60);
  await h.shot('09-killer-hit', 0);
  await idle(); await h.adv(400);

  // The Awoken Bind chip (greyed awakening icon and the turns) and its line in the team tooltip.
  await sponge();
  await h.lua(`local r = PP_NS.db.run; r.status.awokenBind = { turns = 2 }; PP_NS.Screens.battle._sync(false) return 1`);
  await h.adv(100);
  await h.shot('10-awoken-bind-chip', 100);
  await h.hover(`${BS}.hp`); await h.adv(200);
  await h.shot('11-team-status-tooltip', 100, 340);
  await h.unhover();

  // Awoken Bind landing: the enemy casts it at the end of a move.
  await h.lua(`local r = PP_NS.db.run; r.status.awokenBind = nil
    local e = r.enemies[1]; local spec = PP_NS.EnemyActions.awoken_bind
    e.intent = { key = "awoken_bind", action = "awokenBind", text = spec.name, icon = spec.icon, turns = spec.turns }; e.cd = 1
    r.board = PP_NS.Board.fromRows({ "IILIDN", "DFNLDH", "NLDFNL", "DFNLDF", "LDFNLD" })
    PP_NS.Screens.battle._sync(false) return 1`);
  await h.shot('12-awoken-bind-intent', 100);
  await h.drag([4, 3]);
  h.expect(await waitText('Awakenings off', 9000), 'Awoken Bind lands');
  await h.adv(80);
  await h.shot('13-awoken-bind-lands', 0);
  await idle(); await h.adv(300);

  // A resisted bind: the second card carries two Resist Bind.
  await sponge();
  await h.lua(`local r = PP_NS.db.run; r.status.awokenBind = nil
    r.team[2].awakenings = { "resist_bind", "resist_bind" }
    local e = r.enemies[1]; local spec = PP_NS.EnemyActions.net
    e.intent = { key = "net", action = "bind", text = spec.name, icon = spec.icon, turns = 2, slot = 2 }; e.cd = 1
    r.board = PP_NS.Board.fromRows({ "IILIDN", "DFNLDH", "NLDFNL", "DFNLDF", "LDFNLD" })
    PP_NS.Screens.battle._sync(false) return 1`);
  await h.drag([4, 3]);
  h.expect(await waitText('Resisted', 9000), 'the bind is resisted');
  await h.adv(80);
  await h.shot('14-bind-resisted', 0);
  await idle(); await h.adv(300);

  // An L of Heal orbs with L-Shape Heal: "L Heal!" and a bound card freed a turn sooner.
  await sponge();
  await h.lua(`local r = PP_NS.db.run
    r.team[3].awakenings = { "l_heal" }; r.team[4].bound = 2
    r.board = PP_NS.Board.fromRows({ "HHHIDN", "HFNLDF", "HLDFNL", "DFNLDF", "LDFNLD" })
    PP_NS.Screens.battle._sync(false) return 1`);
  await h.adv(100);
  await h.shot('15-before-l', 100);
  await h.drag([6, 12]);
  h.expect(await waitText('L Heal!', 9000), 'the board says L Heal!');
  await h.adv(80);
  await h.shot('16-l-heal', 0);
  h.expect(await waitText('Unbind', 6000), 'Unbind over the HP bar');
  await h.adv(60);
  await h.shot('17-unbind', 0);
  await idle(); await h.adv(300);
  await h.shot('18-after-l', 100);
  const errs = await h.evaluate('T.errors()');
  h.expect(!errs || errs.length === 0, 'no Lua errors: ' + JSON.stringify(errs));
  process.exitCode = await h.close() ? 1 : 0;
} catch (e) { h.kill(); throw e; }
