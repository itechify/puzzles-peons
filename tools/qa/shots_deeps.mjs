// Blackfathom Deeps and Gnomeregan: their Home cards (open and locked, tooltips, Heroic faces) and the key boss turns:
// Aku'mai's flood (one row, then two below half HP), Kelris's Sleep on two cards, Thermaplugg's bombs and his frenzy,
// and a hit landing while an enemy's action callout shows (separate lanes).
// Real drags and clicks; Lua only sets up the profile, jumps to a floor, forces an intent, sets an HP or places orbs.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/shots_deeps.mjs [outDir=_scratch/shots-deeps]
import { launch, openDungeonLua } from './shots_harness.mjs';
const h = await launch(process.argv[2] || '_scratch/shots-deeps', 'deeps');
const BS = 'PP_NS.Screens.battle._state()';
const H = 'PP_SCREEN.home';
try {
  await h.start('murloc');
  const cell = async (key) => h.lua(`for i, c in ipairs(${H}.list.cells) do if c:IsShown() and c.key == "${key}" then return i end end return 0`);
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    for _, k in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 2, best = 15 } end
    p.dungeons.blackfathom = { unlocked = true, clears = 0 }
    ${openDungeonLua('blackfathom')} -- the card's Start plays the main stage (#64)
    p.dungeons.gnomeregan = nil
    p.medals = { elwynn = { cleared = true }, westfall = { cleared = true }, deadmines = { cleared = true }, shadowfang = { cleared = true } }
    p.gold = 1500
    -- An evolved leader and a helper: the Tidecaller leads, Gelihast helps; the Sea Witch drains the water.
    local t = {}
    for i, k in ipairs({ "murloc_tidecaller", "murloc_oracle", "blackfathom_sea_witch", "murloc_forager", "gelihast" }) do
      t[i] = ns.Profile.addCreature(p, k, 0)
    end
    p.teams[p.activeTeam] = t
    for _, e in pairs(p.collection) do e.level = 25 end
    for _, e in pairs(p.collection) do e.level = math.min(e.level, ns.Progression.maxLevel(e.key)) end
    p.tutorial.helperHint = true; p.tutorial.drag = true
    for _, k in ipairs({ "active", "bind", "comboShield", "absorb", "blight", "target" }) do p.tutorial[k] = true end
    function PP_FLOOR(n)
      local run = ns.db.run
      run.floor = n; run.status = { buffs = {} }; run.hp = run.maxHp
      run.board.fx, run.board.meta = nil, nil
      ns.Run.spawnFloor(run, ns.RNG.new(900 + n), {}, false)
      for _, e in ipairs(run.enemies) do e.hp = e.maxHp end
      ns.Screens.battle._sync(true)
    end
    function PP_FORCE(i, key, cd)
      local run = ns.db.run; local e = run.enemies[i]
      e.override = key; e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(7)); e.cd = cd or 1
      ns.Screens.battle._sync(false)
    end
    function PP_BOSS(key) for i, e in ipairs(ns.db.run.enemies) do if e.key == key then return i end end end
    -- A board whose top row matches when cell 4 is dragged onto cell 3 (c c D c -> c c c D, c = the orb letter);
    -- keeps water and bombs.
    function PP_MATCHBOARD(c)
      c = c or "F"
      local run = ns.db.run; local b = ns.Board.fromRows({ c .. c .. "D" .. c .. "LH", "DLHHFN", "LFNDIH", "NDLIDN", "FDDLFN" })
      b.fx, b.meta = run.board.fx, run.board.meta
      if b.meta then for i in pairs(b.meta) do b.cells[i] = "bomb" end end
      run.board = b; ns.Screens.battle._sync(false)
    end
    ns.UI.Refresh(); return 1`);

  // --- Home: Blackfathom open (the list opens on it), Gnomeregan locked under it.
  await h.goHome();
  h.expect((await cell('blackfathom')) > 0, 'Home opens with the newly opened Blackfathom card on screen');
  await h.shot('home-01-blackfathom-open', 250);
  await h.hover(`${H}.list.cells[${await cell('blackfathom')}]`);
  await h.shot('home-02-blackfathom-tooltip', 200, 340);
  await h.unhover();
  if ((await cell('gnomeregan')) === 0) { await h.wheel(`${H}.list`, -1, 1); await h.unhover(); await h.repaint('home'); }
  await h.hover(`${H}.list.cells[${await cell('gnomeregan')}]`);
  await h.shot('home-03-gnomeregan-locked-tooltip', 200, 340);
  await h.unhover();

  // --- Blackfathom in battle: the stage and the first floor's hint.
  await h.click(`${H}.list.cells[${await cell('blackfathom')}].start`);
  await h.sleep(1800);
  h.expect(await h.lua('return PP_NS.db.run ~= nil and PP_NS.db.run.dungeon == "blackfathom"'), 'the Blackfathom run started from its card');
  await h.setPaused(true);
  const idle = () => h.advUntil(`return not ${BS}.busy`, 12000, 100);
  await h.adv(600);
  await h.unhover();
  await h.shot('battle-01-blackfathom-stage-and-hint', 200);

  // --- Kelris (floor 5): Sleep binds two members.
  await h.lua('PP_FLOOR(5); PP_FORCE(PP_BOSS("twilight_lord_kelris"), "kelris_sleep", 1); return 1');
  await h.adv(500);
  await h.shot('battle-02-kelris-sleep-intent', 200);
  await h.drag([1, 2]);
  await idle();
  await h.adv(300);
  h.expect(await h.lua('local n = 0 for _, m in ipairs(PP_NS.db.run.team) do if (m.bound or 0) > 0 then n = n + 1 end end return n') === 2, 'two members are asleep');
  await h.shot('battle-03-two-cards-asleep', 200);

  // --- Aku'mai (floor 6): his opening flood, then the second phase below half HP.
  await h.lua('PP_FLOOR(6); return 1');
  await h.adv(700);
  h.expect(await h.lua('local n = 0 for _ in pairs(PP_NS.db.run.board.fx or {}) do n = n + 1 end return n') === 6, 'the bottom row is under water');
  await h.shot('battle-04-akumai-floods-the-bottom-row', 200);
  await h.hover(`${BS}.slots[1]`);
  await h.shot('battle-05-akumai-tooltip', 200, 340);
  await h.unhover();
  // Just above half HP: the next real move takes him below it and the tide rises.
  await h.lua(`local e = PP_NS.db.run.enemies[1]; e.hp = math.floor(e.maxHp * 0.51); e.cd = 3; PP_MATCHBOARD("I") return 1`);
  await h.drag([4, 3]);
  await idle();
  await h.adv(300);
  h.expect(await h.lua('local e = PP_NS.db.run.enemies[1]; return e.dead or (e.fired and e.fired[1]) == true'), 'Aku\'mai is in his second phase');
  await h.shot('battle-06-akumai-second-phase-intent', 200);
  await h.lua('local e = PP_NS.db.run.enemies[1]; e.hp = math.max(e.hp, math.floor(e.maxHp * 0.4)); e.cd = 1; PP_NS.Screens.battle._sync(false) return 1');
  await h.drag([1, 2]);
  await idle();
  await h.adv(300);
  await h.shot('battle-07-akumai-floods-two-rows', 200);

  // --- Gnomeregan: open it, Home card and tooltip, then Thermaplugg.
  await h.lua(`local ns = PP_NS; local p = ns.db.profile
    if ns.db.run then ns.Game.abandonRun(ns.db) end
    ns.Game.ackResult(ns.db)
    p.dungeons.blackfathom = { unlocked = true, clears = 1, best = 16 }
    p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
    ${openDungeonLua('gnomeregan')} -- the card's Start plays the main stage (#64)
    p.medals.blackfathom = { cleared = true }
    local t = p.teams[p.activeTeam]
    t[3] = ns.Profile.addCreature(p, "mechano_tank", 0); p.collection[t[3]].level = 20
    ns.UI.Show("home"); return 1`);
  await h.setPaused(false);
  await h.goHome();
  h.expect((await cell('gnomeregan')) > 0, 'Home opens with the newly opened Gnomeregan card on screen');
  await h.shot('home-04-gnomeregan-open', 250);
  await h.hover(`${H}.list.cells[${await cell('gnomeregan')}]`);
  await h.shot('home-05-gnomeregan-tooltip', 200, 340);
  await h.unhover();
  await h.click(`${H}.list.cells[${await cell('blackfathom')}].mode.halves[2]`);
  await h.unhover();
  await h.repaint('home');
  await h.shot('home-06-blackfathom-heroic-face', 250);
  await h.click(`${H}.list.cells[${await cell('gnomeregan')}].start`);
  await h.sleep(1800);
  h.expect(await h.lua('return PP_NS.db.run ~= nil and PP_NS.db.run.dungeon == "gnomeregan"'), 'the Gnomeregan run started from its card');
  await h.setPaused(true);
  await h.adv(600);
  await h.unhover();
  await h.shot('battle-08-gnomeregan-stage-and-hint', 200);

  // Thermaplugg (floor 6): bombs land, then the frenzy below half HP.
  await h.lua('PP_FLOOR(6); PP_FORCE(1, "thermaplugg_bombs", 1); return 1');
  await h.adv(500);
  await h.shot('battle-09-thermaplugg-bombs-intent', 200);
  await h.drag([1, 2]);
  await idle();
  await h.adv(300);
  h.expect(await h.lua('local n = 0 for _ in pairs(PP_NS.db.run.board.meta or {}) do n = n + 1 end return n') >= 3, 'bombs on the board');
  await h.shot('battle-10-bombs-on-the-board', 200);
  await h.lua(`local e = PP_NS.db.run.enemies[1]; e.hp = math.floor(e.maxHp * 0.51); e.cd = 3; PP_MATCHBOARD("N") return 1`);
  await h.drag([4, 3]);
  await idle();
  await h.adv(300);
  h.expect(await h.lua('local e = PP_NS.db.run.enemies[1]; return e.dead or (e.fired and e.fired[1]) == true'), 'Thermaplugg is in his second phase');
  await h.shot('battle-11-thermaplugg-frenzy-intent', 200);
  // A hit landing while his callout shows: the number keeps to its own lane.
  await h.lua('local e = PP_NS.db.run.enemies[1]; e.hp = math.max(e.hp, math.floor(e.maxHp * 0.4)); e.cd = 1; PP_NS.Screens.battle._sync(false) return 1');
  await h.lua('PP_MATCHBOARD("N") return 1');
  await h.drag([4, 3]);
  await h.advUntil(`for _, f in ipairs({ ${BS}.fx:GetChildren() }) do if f:IsShown() and f.text and f.text:GetText() == "Bomb Frenzy" and f:GetAlpha() > 0.8 then return true end end return false`, 8000, 20);
  await h.shot('battle-12-hit-number-and-callout-lanes', 60);
  await idle();
  await h.adv(300);
  await h.shot('battle-13-frenzy-bombs', 200);
} finally {
  process.exitCode = await h.close();
}
