// The Scarlet Monastery (#85): every new visual state. Home with the Graveyard after Gnomeregan and its stage list; each
// wing's painted stage (the Graveyard, the Library, the Armory, the Cathedral nave) with its first-floor zeal chips and the
// zeal hint; Vishas and Thalnos; Loksey with his hounds and Doan in his Arcane Bubble; Herod with his trainees waiting, his
// Whirlwind telegraph and the spinners it leaves, the trainees stepping in; the Cathedral's two phases (Whitemane waiting
// at the altar with her hint, Mograine falling, Whitemane stepping in with Scarlet Resurrection counting down, Mograine
// rising, both with zeal); the first clear with two trophies; the Heroic face; Team cards and Book pages of the recruits,
// their trophy forms and the 4-star pair.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_scarlet85.mjs [outDir=_scratch/shots-85] [uiScale=1]
// Emulator rendering only: models are portraits and fonts approximate the client's.
import { launch } from './shots_harness.mjs';

const scale = Number(process.argv[3] || 1);
const tag = String(scale).replace('.', '');
const h = await launch(process.argv[2] || '_scratch/shots-85', 'sm85-' + tag, { scale });
const H = 'PP_SCREEN.home';
const TM = 'PP_SCREEN.team';
const BS = 'PP_NS.Screens.battle._state()';
const QUIET = '{ "FDLHNI", "DLHNIF", "LHNIFD", "HNIFDL", "NIFDLH" }';
const nav = async (key) => { await h.click(`PuzzlesPeonsFrame.nav.buttons.${key}`); await h.adv(250); await h.unhover(); };
const cell = (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
const idle = () => h.advUntil(`return not ${BS}.busy`, 20000, 100);
const portraits = () => h.lua(`for _, slot in ipairs(${BS}.slots) do if slot:IsShown() and slot.model then slot.model:_showPortrait() end end return 1`);
// Starts a run of `key` (its stage `stage`, nil = the main stage) on floor `floor`, the enemies re-spawned there; `lua`
// (optional) runs on the run before the battle screen shows. The team is made sturdy so a shot never ends the run.
const battle = async (key, stage, floor, lua) => {
  await h.lua(`local ns = PP_NS; ns.db.run = nil; ns.UI.Show("home")
    assert(ns.Game.startRun(ns.db, "${key}", 8500, ${stage ? `{ stage = "${stage}" }` : 'nil'}))
    local run = ns.db.run
    if ${floor} > 1 then run.floor = ${floor}; ns.Run.spawnFloor(run, ns.RNG.new(85), {}, run.firstClear) end
    run.maxHp, run.hp = run.maxHp * 20, run.maxHp * 20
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
// Waits for a presenter hook (BattleUI[fn]) or a banner with `text` to fire after a drag.
const waitFor = async (flag, ms = 5000) => {
  for (let t = 0; t < ms / 25; t++) {
    await h.adv(25);
    if (await h.lua(`return ${flag} == true`)) return true;
  }
  return false;
};
const hint = async (key, word, name) => {
  await h.lua(`local ns = PP_NS; ns.db.profile.tutorial.${key} = false; ns.Screens.battle._sync(false); return 1`);
  await h.adv(400);
  await portraits();
  h.expect(await h.lua(`return ${BS}.hint:IsShown() and ${BS}.hint.text:GetText():find("${word}", 1, true) ~= nil`), `the ${key} hint`);
  await h.shot(name, 200);
  await h.lua(`PP_NS.db.profile.tutorial.${key} = true; ${BS}.hint:Hide(); return 1`);
};

try {
  await h.start('peon');
  await h.setPaused(true);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target", "helperHint", "drag", "poison", "atkDown",
      "locks", "haste", "phased", "spinners", "scarlet_zeal", "scarlet_waiting", "scarlet_whitemane", "scarlet_whirlwind", "leaderSwap",
      "skillDelay", "awokenBind", "rcvDown", "enraged" }) do p.tutorial[k] = true end
    for _, k in ipairs(ns.DungeonOrder) do
      if k == "scarlet_graveyard" then break end
      p.dungeons[k] = { unlocked = true, clears = 1, best = 14 }; ns.Stages.markCleared(p.dungeons[k], k) end
    p.dungeons.scarlet_graveyard = { unlocked = true, clears = 0, stages = { chapel_graves = { clears = 1, best = 7 } } }
    for _, e in pairs(p.collection) do e.level = 30 end
    ns.UI.Refresh(); return 1`);

  // ---- Home: the Graveyard after Gnomeregan, at stage 2/3, and its stage list.
  await h.goHome();
  await h.unhover();
  await h.repaint('home');
  for (let n = 0; n < 8 && !((await cell('gnomeregan')) > 0 && (await cell('scarlet_graveyard')) > 0); n++) {
    await h.wheel(`${H}.list`, (await cell('gnomeregan')) > 0 ? -1 : 1, 1);
    await h.unhover();
  }
  await h.repaint('home');
  const gy = await cell('scarlet_graveyard');
  h.expect(gy > 0 && gy === (await cell('gnomeregan')) + 1, 'the Graveyard card follows Gnomeregan');
  const chip = await h.lua(`return ${H}.list.cells[${gy}].stagesChip.label:GetText()`);
  h.expect(chip === 'Stage 2/3', `the Graveyard is at stage 2 of 3 (${chip})`);
  await h.shot('sm85-01-home', 250);
  await h.click(`${H}.list.cells[${gy}].stagesChip`);
  await h.unhover();
  await h.shot('sm85-02-stages', 250);
  await h.click(`${H}.stagePanel.chip`);
  await h.unhover();
  await h.hover(`${H}.list.cells[${await cell('scarlet_graveyard')}]`);
  await h.shot('sm85-03-card-tooltip', 200, 340);
  await h.unhover();

  // ---- The Graveyard: its stages, zeal and its hint, Vishas, Thalnos.
  await battle('scarlet_graveyard', 'torture_chamber', 1);
  await hint('scarlet_zeal', 'Scarlet', 'sm85-04-graveyard-zeal-hint');
  await battle('scarlet_graveyard', 'chapel_graves', 3);
  await h.shot('sm85-05-ironspine', 200);
  await battle('scarlet_graveyard', 'torture_chamber', 3);
  await h.shot('sm85-06-vishas', 200);
  await h.hover(`${BS}.slots[1]`);
  await h.shot('sm85-07-zeal-tooltip', 200, 340);
  await h.unhover();
  await h.lua('PP_NS.db.profile.dungeons.scarlet_graveyard.stages = { chapel_graves = { clears = 1 }, torture_chamber = { clears = 1 } }; return 1');
  await battle('scarlet_graveyard', null, 5, forceOn('bloodmage_thalnos', 'thalnos_nova'));
  await h.shot('sm85-08-thalnos-nova', 200);

  // ---- The Library: Loksey and his hounds, the stacks, Doan in his bubble.
  await h.lua(`local p = PP_NS.db.profile; p.dungeons.scarlet_graveyard.clears = 1
    p.dungeons.scarlet_library = { unlocked = true, clears = 0 }; PP_NS.Stages.markCleared(p.dungeons.scarlet_library, "scarlet_library"); return 1`);
  await battle('scarlet_library', null, 1);
  await h.shot('sm85-09-library', 200);
  await battle('scarlet_library', null, 2);
  await h.shot('sm85-10-loksey-hounds', 200);
  await battle('scarlet_library', 'the_stacks', 3);
  await h.shot('sm85-11-chaplain', 200);
  await battle('scarlet_library', null, 5, `for i, e in ipairs(run.enemies) do if e.key == "arcanist_doan" then
      e.hp = math.floor(e.maxHp * 0.45); e.fired = { true }
      e.override = "arcane_bubble"; e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(5)); ns.Combat.enemyAct(run, i, ns.RNG.new(5), {})
      e.pattern = { "detonation", "arcane_missiles" }; e.step = 1; ns.Combat.setNextIntent(run, e, ns.RNG.new(5)) end end`);
  await h.shot('sm85-12-doan-bubble', 200);

  // ---- The Armory: the hall, Herod with his trainees waiting, the Whirlwind and its spinners, the trainees stepping in.
  await h.lua(`local p = PP_NS.db.profile; p.dungeons.scarlet_library.clears = 1
    p.dungeons.scarlet_armory = { unlocked = true, clears = 0 }; PP_NS.Stages.markCleared(p.dungeons.scarlet_armory, "scarlet_armory"); return 1`);
  await battle('scarlet_armory', 'training_grounds', 3);
  await h.shot('sm85-13-armory-protector', 200);
  await battle('scarlet_armory', null, 5, forceOn('herod', 'herod_whirlwind'));
  h.expect(await h.lua('local n = 0 for _, e in ipairs(PP_NS.db.run.enemies) do if e.waiting == "herod" then n = n + 1 end end return n') === 2, 'two trainees wait');
  h.expect(await h.lua(`return ${BS}.slots[2].phasePlate:IsShown() and ${BS}.slots[2].phasePlate.line1:GetText()`) === 'Waiting', 'a trainee shows the Waiting plate');
  await h.shot('sm85-14-herod-whirlwind-telegraph', 200);
  await hint('scarlet_whirlwind', 'Whirlwind', 'sm85-15-whirlwind-hint');
  await hint('scarlet_waiting', 'waits', 'sm85-16-waiting-hint');
  await h.hover(`${BS}.slots[2]`);
  await h.shot('sm85-17-trainee-tooltip', 200, 340);
  await h.unhover();
  await h.lua(`local ns = PP_NS; local run = ns.db.run; run.board = ns.Board.fromRows(${QUIET}); ns.Screens.battle._sync(false); return 1`);
  await h.drag([1, 2]);
  await idle();
  await portraits();
  h.expect(await h.lua('return PP_NS.db.run.board.spin ~= nil and next(PP_NS.db.run.board.spin) ~= nil'), 'the Whirlwind left spinners');
  await h.shot('sm85-18-whirlwind-spinners', 200);
  // Herod falls: the trainees step in, with zeal.
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    for i, e in ipairs(run.enemies) do if e.key == "herod" then e.hp, e.def, e.status = 1, 0, {}; run.target = i end end
    run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board); PP85_ENTER = nil
    local P = ns.BattleUI.Present; local orig = P.enemyEnters
    P.enemyEnters = function(ev, seq) seq:Add(function() PP85_ENTER = true end, 0); return orig(ev, seq) end
    ns.Screens.battle._sync(false); return 1`);
  await h.drag(await h.lua('local p = PP_NS.Dungeons.elwynn.tutorial.path; return "[" .. table.concat(p, ",") .. "]"').then(JSON.parse));
  h.expect(await waitFor('PP85_ENTER'), 'the trainees stepped in on screen');
  await h.adv(250);
  await h.shot('sm85-19-trainees-step-in', 0);
  await idle();
  await portraits();
  await h.shot('sm85-20-trainees-zeal', 200);

  // ---- The Cathedral: the nave, the Champion, Fairbanks; then Mograine and Whitemane.
  await h.lua(`local p = PP_NS.db.profile; p.dungeons.scarlet_armory.clears = 1
    p.dungeons.scarlet_cathedral = { unlocked = true, clears = 0, stages = { chapel_gardens = { clears = 1 } } }; return 1`);
  await battle('scarlet_cathedral', 'chapel_gardens', 1);
  await h.shot('sm85-21-cathedral', 200);
  await battle('scarlet_cathedral', 'chapel_gardens', 3);
  await h.shot('sm85-22-champion', 200);
  await battle('scarlet_cathedral', 'inquisitors_cell', 3);
  await h.shot('sm85-23-fairbanks', 200);
  await h.lua('PP_NS.Stages.markCleared(PP_NS.db.profile.dungeons.scarlet_cathedral, "scarlet_cathedral"); return 1');
  await battle('scarlet_cathedral', null, 5);
  h.expect(await h.lua(`return ${BS}.slots[2].phasePlate:IsShown() and ${BS}.slots[2].phasePlate.line2:GetText()`) === 'for Mograine', 'Whitemane waits for Mograine');
  await h.shot('sm85-24-whitemane-waits', 200);
  await hint('scarlet_whitemane', 'Whitemane', 'sm85-25-whitemane-hint');
  await h.hover(`${BS}.slots[2]`);
  await h.shot('sm85-26-whitemane-tooltip', 200, 340);
  await h.unhover();
  // Mograine falls: Whitemane steps in with Scarlet Resurrection.
  await h.lua(`local ns = PP_NS; local run = ns.db.run
    for i, e in ipairs(run.enemies) do if e.key == "scarlet_commander_mograine" then e.hp, e.def, e.status = 1, 0, {}; run.target = i end end
    run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board); PP85_ENTER = nil
    ns.Screens.battle._sync(false); return 1`);
  await h.drag(await h.lua('local p = PP_NS.Dungeons.elwynn.tutorial.path; return "[" .. table.concat(p, ",") .. "]"').then(JSON.parse));
  h.expect(await waitFor('PP85_ENTER'), 'Whitemane stepped in on screen');
  await h.adv(250);
  await h.shot('sm85-27-whitemane-steps-in', 0);
  await idle();
  await portraits();
  h.expect(await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do if e.key == "high_inquisitor_whitemane" then return e.intent.key end end') === 'scarlet_resurrection', 'she counts down to Scarlet Resurrection');
  await h.shot('sm85-28-resurrection-countdown', 200);
  // Two quiet moves: Mograine rises.
  await h.lua(`local ns = PP_NS; local run = ns.db.run; run.board = ns.Board.fromRows(${QUIET}); PP85_RISE = nil
    local B = ns.BattleUI; local orig = B.banner
    B.banner = function(str, ...) if tostring(str):find("rises", 1, true) then PP85_RISE = true end return orig(str, ...) end
    ns.Screens.battle._sync(false); return 1`);
  await h.drag([1, 2]);
  await idle();
  await h.lua(`local ns = PP_NS; ns.db.run.board = ns.Board.fromRows(${QUIET}); ns.Screens.battle._sync(false); return 1`);
  await h.drag([1, 2]);
  h.expect(await waitFor('PP85_RISE'), 'Mograine rises on screen');
  await h.adv(300);
  await h.shot('sm85-29-mograine-rises', 0);
  await idle();
  await h.adv(3000);
  await portraits();
  h.expect(await h.lua('for _, e in ipairs(PP_NS.db.run.enemies) do if e.key == "scarlet_commander_mograine" then return not e.dead and e.risen end end') === true, 'Mograine stands again');
  await h.shot('sm85-30-both-with-zeal', 200);
  // Win the floor: the first clear and its two trophies.
  await h.lua(`local ns = PP_NS; local run = ns.db.run; local first = true
    for _, e in ipairs(run.enemies) do if not e.dead then if first then e.hp, e.def, e.status = 1, 0, {}; first = false else e.dead, e.hp = true, 0 end end end
    run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board); ns.Screens.battle._sync(false); return 1`);
  await h.drag(await h.lua('local p = PP_NS.Dungeons.elwynn.tutorial.path; return "[" .. table.concat(p, ",") .. "]"').then(JSON.parse));
  await h.adv(8000);
  h.expect(await h.lua(`local r = PP_NS.db.lastResult; if not r then return false end local n = 0
    for _, it in ipairs(r.items or {}) do if it == "mograines_might" or it == "whitemanes_chapeau" then n = n + 1 end end return n == 2`), 'the first clear pays both trophies');
  await h.shot('sm85-31-first-clear', 400);

  // ---- The Heroic face.
  await h.lua(`local ns = PP_NS; ns.db.profile.medals.scarlet_cathedral = { cleared = true }; ns.db.lastResult = nil; ns.UI.Show("home"); ns.UI.Refresh(); return 1`);
  await h.goHome();
  for (let n = 0; n < 8 && !((await cell('scarlet_cathedral')) > 0); n++) { await h.wheel(`${H}.list`, 1, 1); await h.unhover(); }
  if (h.expect((await cell('scarlet_cathedral')) > 0, 'the Cathedral card is on screen')) {
    await h.lua(`${H}:SetHeroic("scarlet_cathedral", true); return 1`);
    await h.adv(100);
    await h.repaint('home');
    await h.shot('sm85-32-heroic', 250);
    await h.lua(`${H}:SetHeroic("scarlet_cathedral", false); return 1`);
  }

  // ---- Team cards and Book pages: the recruits, their trophy forms and the pair.
  const KEYS = ['scarlet_sentry', 'scarlet_cavalier', 'scarlet_adept', 'scarlet_high_clerist', 'scarlet_myrmidon', 'scarlet_praetorian',
    'scarlet_commander_mograine', 'grand_commander_mograine', 'high_inquisitor_whitemane', 'grand_inquisitor_whitemane'];
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    PP85 = {}
    for _, k in ipairs({ ${KEYS.map((k) => `"${k}"`).join(', ')} }) do
      local uid = ns.Profile.addCreature(p, k, 0)
      p.collection[uid].level = ns.Progression.maxLevel(k)
      ns.Profile.markSeen(p, k)
      PP85[k] = uid
    end
    ns.UI.Refresh(); return 1`);
  await nav('team');
  for (const key of KEYS) {
    await h.lua(`local ns = PP_NS; local p = ns.db.profile
      local team = p.teams[p.activeTeam]
      for i = #team, 1, -1 do if team[i] == PP85["${key}"] then table.remove(team, i) end end
      team[1] = PP85["${key}"]
      ns.UI.Refresh(); return 1`);
    await h.adv(200);
    await h.click(`${TM}.slots[1]`); await h.adv(250); await h.unhover();
    await h.shot(`sm85-33-team-${key}`, 200);
  }
  await nav('book');
  h.expect(await h.lua(`for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and c.Select and c.ShowSelected then PP_SCREEN.book = c end end return PP_SCREEN.book ~= nil`), 'the Book is up');
  for (const key of ['scarlet_sentry', 'grand_commander_mograine', 'grand_inquisitor_whitemane']) {
    await h.lua(`local B = PP_SCREEN.book; B:Select("${key}"); B:ShowSelected(); return 1`);
    await h.adv(200); await h.unhover();
    await h.shot(`sm85-34-book-${key}`, 200);
  }
} catch (e) {
  console.log('EXCEPTION ' + e.stack);
  h.failed++;
} finally {
  process.exitCode = (await h.close()) ? 1 : 0;
}
