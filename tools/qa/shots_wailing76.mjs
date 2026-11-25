// Wailing Caverns (#76): every new visual state. Home with its card after Shadowfang Keep and its stage list; the battles
// on the painted stage (the cavern mouth with its first-floor hint, Kresh, Lady Anacondra, Skum, Lord Pythas, the faerie
// dragon, Lord Cobrahn telegraphing Serpent Form and in it, a druid turning into a serpent mid-presentation, Verdan's
// vines, Lord Serpentis); Mutanus's floor with the Disciple of Naralex singing (the chip, the hint, the count), a move
// that falters, Naralex waking; the first-clear result with the Glowing Shard; the Heroic face; the Book pages and Team
// cards of the Druid of the Fang and the Fanglord.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_wailing76.mjs [outDir=_scratch/shots-76] [uiScale=1]
// Emulator rendering only: models are portraits and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const scale = Number(process.argv[3] || 1);
const tag = String(scale).replace('.', '');
const h = await launch(process.argv[2] || '_scratch/shots-76', 'wc76-' + tag, { scale });
const H = 'PP_SCREEN.home';
const TM = 'PP_SCREEN.team';
const BS = 'PP_NS.Screens.battle._state()';
const nav = async (key) => { await h.click(`PuzzlesPeonsFrame.nav.buttons.${key}`); await h.adv(250); await h.unhover(); };
const cell = (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
const idle = () => h.advUntil(`return not ${BS}.busy`, 20000, 100);
const portraits = () => h.lua(`for _, slot in ipairs(${BS}.slots) do if slot:IsShown() and slot.model then slot.model:_showPortrait() end end
  if ${BS}.singer and ${BS}.singer:IsShown() then ${BS}.singer.model:_showPortrait() end return 1`);
// Starts a run of `key` (its stage `stage`, nil = the main stage) on floor `floor`, the enemies re-spawned there; `lua`
// (optional) runs on the run before the battle screen shows.
const battle = async (key, stage, floor, lua) => {
  await h.lua(`local ns = PP_NS; ns.db.run = nil; ns.UI.Show("home")
    assert(ns.Game.startRun(ns.db, "${key}", 7600, ${stage ? `{ stage = "${stage}" }` : 'nil'}))
    local run = ns.db.run
    if ${floor} > 1 then run.floor = ${floor}; ns.Run.spawnFloor(run, ns.RNG.new(77), {}, false) end
    ${lua || ''}
    ns.UI.Show("battle"); return 1`);
  await h.adv(1500);
  await idle();
  await h.unhover();
  await portraits();
  await h.adv(100);
};
const forceOn = (enemy, action) => `for i, e in ipairs(run.enemies) do if e.key == "${enemy}" then e.override = "${action}"
  e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(5)); e.cd = 1 end end`;

try {
  await h.start('murloc');
  await h.setPaused(true);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown", "locks", "haste" }) do p.tutorial[k] = true end
    for _, k in ipairs({ "elwynn", "westfall", "ragefire", "deadmines", "shadowfang" }) do
      p.dungeons[k] = { unlocked = true, clears = 1, best = 12 }; ns.Stages.markCleared(p.dungeons[k], k) end
    p.dungeons.wailing_caverns = { unlocked = true, clears = 0, stages = { cavern_mouth = { clears = 1, best = 7 } } }
    for _, e in pairs(p.collection) do e.level = 20 end
    p.tutorial.wailing_caverns = true; p.tutorial.naralex = true
    ns.UI.Refresh(); return 1`);

  // ---- Home: Wailing Caverns after Shadowfang, at stage 2/4, and its stage list; Blackfathom locked behind it.
  await h.goHome();
  await h.unhover();
  await h.repaint('home');
  // Both cards on screen: Shadowfang above Wailing Caverns.
  for (let n = 0; n < 6 && !((await cell('shadowfang')) > 0 && (await cell('wailing_caverns')) > 0); n++) {
    await h.wheel(`${H}.list`, (await cell('shadowfang')) > 0 ? -1 : 1, 1);
    await h.unhover();
  }
  await h.repaint('home');
  const wc = await cell('wailing_caverns');
  h.expect(wc > 0 && wc === (await cell('shadowfang')) + 1, 'the Wailing Caverns card follows Shadowfang Keep');
  const chip = await h.lua(`return ${H}.list.cells[${wc}].stagesChip.label:GetText()`);
  h.expect(chip === 'Stage 2/4', `Wailing Caverns is at stage 2 of 4 (${chip})`);
  await h.shot('wc76-01-home', 250);
  await h.click(`${H}.list.cells[${wc}].stagesChip`);
  await h.unhover();
  await h.shot('wc76-02-stages', 250);
  await h.hover(`${H}.stagePanel.rows[4]`);
  await h.shot('wc76-03-main-row-tooltip', 200, 340);
  await h.unhover();
  await h.click(`${H}.stagePanel.chip`);
  await h.unhover();
  await h.hover(`${H}.list.cells[${await cell('wailing_caverns')}]`);
  await h.shot('wc76-04-card-tooltip', 200, 340);
  await h.unhover();

  // ---- The lead-up stages.
  await battle('wailing_caverns', 'cavern_mouth', 1);
  await h.lua(`local ns = PP_NS; ns.db.profile.tutorial.wailing_caverns = false; ns.Screens.battle._sync(false); return 1`);
  await h.adv(400);
  await portraits();
  h.expect(await h.lua(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText():find("serpents", 1, true) ~= nil`), 'the first-floor hint names the serpent forms');
  await h.shot('wc76-05-cavern-mouth-hint', 200);
  await h.lua(`PP_NS.db.profile.tutorial.wailing_caverns = true; ${BS}.hint:Hide(); return 1`);
  await battle('wailing_caverns', 'cavern_mouth', 2);
  await h.shot('wc76-06-kresh', 200);
  await battle('wailing_caverns', 'cavern_mouth', 3);
  await h.shot('wc76-07-anacondra', 200);
  await h.lua(`local p = PP_NS.db.profile; p.dungeons.wailing_caverns.stages.serpent_pools = { clears = 1, best = 8 }; return 1`);
  await battle('wailing_caverns', 'serpent_pools', 2);
  await h.shot('wc76-08-skum', 200);
  await battle('wailing_caverns', 'serpent_pools', 3);
  await h.shot('wc76-09-pythas', 200);
  await battle('wailing_caverns', 'fanglords_den', 2);
  await h.shot('wc76-10-faerie-dragon', 200);
  await battle('wailing_caverns', 'fanglords_den', 3, `for _, e in ipairs(run.enemies) do if e.key == "lord_cobrahn" then e.hp = math.floor(e.maxHp * 0.25) end end
    ${forceOn('lord_cobrahn', 'serpent_form')}`);
  h.expect(await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do if e.key == "lord_cobrahn" then return e.intent.key end end') === 'serpent_form', 'Cobrahn telegraphs Serpent Form');
  await h.shot('wc76-11-cobrahn-telegraph', 200);
  await battle('wailing_caverns', 'fanglords_den', 3, `for i, e in ipairs(run.enemies) do if e.key == "lord_cobrahn" then
      e.hp = math.floor(e.maxHp * 0.25); e.fired = { true }
      e.override = "serpent_form"; e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(5)); ns.Combat.enemyAct(run, i, ns.RNG.new(5), {})
      e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(5)) end end`);
  h.expect(await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do if e.key == "lord_cobrahn" then return e.form end end') === 'serpent', 'Cobrahn in serpent form');
  h.expect(await h.lua(`for i, e in ipairs(PP_NS.db.run.enemies) do if e.key == "lord_cobrahn" then return ${BS}.slots[i].modelKey end end`) === 'lord_cobrahn:serpent', 'the stage wears the serpent display');
  await h.shot('wc76-12-cobrahn-serpent', 200);

  // ---- A druid turns mid-presentation (the main stage's first floor, its Serpent Form landing on the next move).
  await h.lua('PP_NS.db.profile.dungeons.wailing_caverns.stages = nil; return 1');
  await h.openDungeon('wailing_caverns');
  await battle('wailing_caverns', null, 1, `run.enemies = { ns.Run.makeEnemy("druid_of_the_fang", 0.8, false), ns.Run.makeEnemy("deviate_stalker", 0.8, false) }
    for _, e in ipairs(run.enemies) do ns.Combat.setNextIntent(run, e, ns.RNG.new(3)); e.hp = math.floor(e.maxHp * 0.4) end
    run.enemies[1].override = "serpent_form"; run.enemies[1].intent = ns.Combat.makeIntent(run, run.enemies[1], ns.RNG.new(5)); run.enemies[1].cd = 1
    run.enemies[2].cd = 9`);
  await h.shot('wc76-13-druid-telegraph', 200);
  await h.lua(`local ns = PP_NS; local run = ns.db.run; run.board = ns.Board.fromRows({ "FDLHNI", "DLHNIF", "LHNIFD", "HNIFDL", "NIFDLH" })
    ns.Screens.battle._sync(false); PP76_FORM = nil
    local S = ${BS}; local orig = PP_NS.BattleUI.transformCue
    PP_NS.BattleUI.transformCue = function(...) PP76_FORM = true; return orig(...) end
    return 1`);
  await h.drag([1, 2]);
  let turned = false;
  for (let t = 0; t < 200 && !turned; t++) {
    await h.adv(25);
    turned = await h.lua('return PP76_FORM == true');
  }
  h.expect(turned, 'the transform was presented');
  await h.adv(150);
  await h.shot('wc76-14-druid-turns', 0);
  await idle();
  await portraits();
  await h.shot('wc76-15-druid-serpent', 200);

  // ---- The main stage's bosses.
  await battle('wailing_caverns', null, 2, forceOn('verdan_the_everliving', 'grasping_vines'));
  await h.shot('wc76-16-verdan-vines-intent', 200);
  await h.lua(`local ns = PP_NS; local run = ns.db.run; for i, e in ipairs(run.enemies) do if e.key == "verdan_the_everliving" then
      ns.Combat.enemyAct(run, i, ns.RNG.new(5), {}) end end ns.Screens.battle._sync(false); return 1`);
  await h.adv(200);
  h.expect(await h.lua('return PP_NS.Board.lockedCount(PP_NS.db.run.board)') >= 3, "Verdan's vines locked orbs");
  await h.shot('wc76-17-verdan-vines', 200);
  await battle('wailing_caverns', null, 4);
  await h.shot('wc76-18-serpentis', 200);

  // ---- Naralex's Awakening: Mutanus's floor, the singer and the chip; the one-time hint.
  await battle('wailing_caverns', null, 5);
  h.expect(await h.lua('return PP_NS.db.run.status.song ~= nil and PP_NS.db.run.status.song.left == 6'), 'the song starts at 6');
  h.expect(await h.lua(`return ${BS}.singer ~= nil and ${BS}.singer:IsShown()`), 'the Disciple of Naralex stands on the stage');
  await h.shot('wc76-19-mutanus-song', 200);
  await h.lua(`local ns = PP_NS; ns.db.profile.tutorial.naralex = false; ns.Screens.battle._sync(false); return 1`);
  await h.adv(400);
  await portraits();
  h.expect(await h.lua(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText():find("Naralex", 1, true) ~= nil`), 'the song hint');
  await h.shot('wc76-20-song-hint', 200);
  await h.lua(`PP_NS.db.profile.tutorial.naralex = true; ${BS}.hint:Hide(); return 1`);
  await h.hover(`${BS}.singer`);
  await h.shot('wc76-21-singer-tooltip', 200, 340);
  await h.unhover();
  await h.hover(`${BS}.hp`);
  await h.shot('wc76-22-team-hp-tooltip', 200, 340);
  await h.unhover();
  // A move below half HP: the song falters.
  await h.lua(`local ns = PP_NS; local run = ns.db.run; run.hp = math.floor(run.maxHp * 0.4)
    for _, e in ipairs(run.enemies) do e.cd = 9 end
    run.board = ns.Board.fromRows({ "FDLHNI", "DLHNIF", "LHNIFD", "HNIFDL", "NIFDLH" }); ns.Screens.battle._sync(false); return 1`);
  await h.drag([1, 2]);
  await h.adv(400);
  await h.shot('wc76-23-song-falters', 0);
  await idle();
  h.expect(await h.lua('return PP_NS.db.run.status.song.left') === 6, 'the count held');
  // The last count: Naralex wakes.
  await h.lua(`local ns = PP_NS; local run = ns.db.run; run.hp = run.maxHp; run.status.song.left = 1
    for _, e in ipairs(run.enemies) do e.cd = 9 end
    run.board = ns.Board.fromRows({ "FDLHNI", "DLHNIF", "LHNIFD", "HNIFDL", "NIFDLH" }); ns.Screens.battle._sync(false); return 1`);
  await portraits();
  await h.shot('wc76-24-song-last-count', 200);
  await h.lua(`PP76_WAKE = nil; local B = PP_NS.BattleUI; local orig = B.banner
    B.banner = function(str, ...) if str == "Naralex wakes!" then PP76_WAKE = true end return orig(str, ...) end; return 1`);
  await h.drag([1, 2]);
  let woke = false;
  for (let t = 0; t < 200 && !woke; t++) {
    await h.adv(25);
    woke = await h.lua('return PP76_WAKE == true');
  }
  h.expect(woke, 'Naralex wakes on screen');
  await h.adv(300);
  await h.shot('wc76-25-naralex-wakes', 0);
  await h.adv(6000);
  h.expect(await h.lua('local r = PP_NS.db.lastResult; return r ~= nil and r.result == "victory" and r.unlocked == "blackfathom"'), 'the first clear opens Blackfathom');
  await h.shot('wc76-26-first-clear', 400);

  // ---- The Heroic face.
  await h.lua(`local ns = PP_NS; ns.db.profile.medals.wailing_caverns = { cleared = true }; ns.db.lastResult = nil; ns.UI.Show("home"); ns.UI.Refresh(); return 1`);
  await h.goHome();
  for (let n = 0; n < 6 && !((await cell('wailing_caverns')) > 0); n++) { await h.wheel(`${H}.list`, 1, 1); await h.unhover(); }
  const i = await cell('wailing_caverns');
  if (h.expect(i > 0, 'the card is on screen')) {
    await h.lua(`${H}:SetHeroic("wailing_caverns", true); return 1`);
    await h.adv(100);
    await h.repaint('home');
    await h.shot('wc76-27-heroic', 250);
    await h.lua(`${H}:SetHeroic("wailing_caverns", false); return 1`);
  }

  // ---- Book pages and Team cards: the recruit and its trophy form.
  const KEYS = ['druid_of_the_fang', 'fanglord'];
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    PP76 = {}
    for _, k in ipairs({ ${KEYS.map((k) => `"${k}"`).join(', ')} }) do
      local uid = ns.Profile.addCreature(p, k, 0)
      p.collection[uid].level = ns.Progression.maxLevel(k)
      ns.Profile.markSeen(p, k)
      PP76[k] = uid
    end
    ns.UI.Refresh(); return 1`);
  await nav('team');
  for (const key of KEYS) {
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      local team = p.teams[p.activeTeam]
      for i = #team, 1, -1 do if team[i] == PP76["${key}"] then table.remove(team, i) end end
      team[1] = PP76["${key}"]
      ns.UI.Refresh(); return 1`);
    await h.adv(200);
    await h.click(`${TM}.slots[1]`); await h.adv(250); await h.unhover();
    await h.shot(`wc76-28-team-${key}`, 200);
  }
  await nav('book');
  h.expect(await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Select and c.ShowSelected then PP_SCREEN.book = c end end return PP_SCREEN.book ~= nil`), 'the Book is up');
  for (const key of KEYS) {
    await h.lua(`local B = PP_SCREEN.book; B:Select("${key}"); B:ShowSelected(); return 1`);
    await h.adv(200); await h.unhover();
    await h.shot(`wc76-29-book-${key}`, 200);
  }
} catch (e) {
  console.log('EXCEPTION ' + e.stack);
  h.failed++;
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
