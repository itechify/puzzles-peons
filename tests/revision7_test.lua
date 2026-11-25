local T, ns = ...
-- Blackfathom Deeps and Gnomeregan: the two-member bind (Kelris's Sleep), threshold patterns (Aku'mai's two-row
-- flood, Thermaplugg's bomb frenzy), the Heroic modifiers The Tide Rises and Fallout, the noFrost and smallTeam
-- medal rules, second families (the Gnome Tinker), the new content, and the v7 -> v8 save migration.
local Game, Board, Util, Save, Combat, Run, RNG, Skills, Describe, P =
  ns.Game, ns.Board, ns.Util, ns.Save, ns.Combat, ns.Run, ns.RNG, ns.Skills, ns.Describe, ns.Progression

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path

ns.EnemyActions.t7_hit = { action = "attack", name = "Hit", mult = 1 }
ns.EnemyActions.t7_wait = { action = "wait", name = "Wait" }
ns.Leaders.t7_none = { name = "None", effects = {} }

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

local function member(key, extra)
  local c = ns.Creatures[key or "murloc_tidehunter"]
  local m = { key = key or "murloc_tidehunter", attr = c.attr, sub = c.sub, family = c.family, family2 = c.family2,
    atk = 100, hp = 100, rcv = 10, leader = "t7_none", cd = 0, cdMax = 3, bound = 0 }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function enemy(pattern, extra)
  local e = { key = "kobold_vermin", attr = "fire", hp = 1000, maxHp = 1000, atk = 100, def = 0, cd = 2, cdMax = 2,
    step = 1, pattern = pattern or { "t7_hit" }, status = {}, dead = false }
  for k, v in pairs(extra or {}) do e[k] = v end
  return e
end

local function mkRun(team, enemies, extra)
  local run = { team = team, enemies = enemies, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 100,
    board = Board.fill(Board.new(6, 5), RNG.new(3)), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  for k, v in pairs(extra or {}) do run[k] = v end
  local rng = RNG.new(1)
  for _, e in ipairs(enemies) do
    if not e.intent then e.intent = Combat.makeIntent(run, e, rng) end
  end
  return run
end

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }
    db.profile.dungeons[k].unlocked = true
  end
  return db
end

local function winFloor(db)
  local run = db.run
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first then
        e.hp, e.def, e.status, first = 1, 0, {}, false
        e.recruit, e.endure = e.keepRecruit, nil
      else
        e.dead, e.hp = true, 0
      end
    end
  end
  run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

-- keep = keep the enemies' recruits (boss drops are certain on a first clear).
local function winRun(db, dungeon, seed, opts, keep)
  T.openStages(db.profile) -- #64: these wins are the dungeons' main stages
  local run, why = Game.startRun(db, dungeon, seed or 5, opts)
  assert(run, why)
  while db.run do
    if keep then
      for _, e in ipairs(db.run.enemies) do e.keepRecruit = e.recruit end
      winFloor(db)
    else
      winFloor(db)
    end
  end
  return db.lastResult
end

local function team(keys)
  local out = {}
  for _, k in ipairs(keys) do
    local c = ns.Creatures[k]
    out[#out + 1] = { key = k, attr = c.attr, sub = c.sub, family = c.family, family2 = c.family2, active = c.active }
  end
  return out
end

------------------------------------------------------------------------ Sleep: a bind of two members

T.test("bind n = 2: two different members, the first drawn exactly as a one-member bind, both bound", function()
  local function teamOf(n)
    local t = {}
    for i = 1, n do t[i] = member("murloc_tidehunter") end
    return t
  end
  local spec = ns.EnemyActions.kelris_sleep
  T.eq(spec.action, "bind")
  T.eq(spec.n, 2)
  -- The first pick is the same single draw a one-member bind makes, so existing binds keep their RNG stream.
  for seed = 1, 20 do
    local one = mkRun(teamOf(5), { enemy({ "net" }) })
    local two = mkRun(teamOf(5), { enemy({ "kelris_sleep" }) })
    local r1, r2 = RNG.new(seed), RNG.new(seed)
    local i1 = Combat.makeIntent(one, one.enemies[1], r1)
    local i2 = Combat.makeIntent(two, two.enemies[1], r2)
    T.eq(i1.slots, nil, "a one-member bind has no slot list")
    T.ok(i2.slots[1] == i2.slot or i2.slots[2] == i2.slot, "the first slot is one of the two")
    T.eq(i2.slot, i1.slot, "same first draw")
    T.eq(#i2.slots, 2)
    T.ok(i2.slots[1] < i2.slots[2], "two different slots, in order")
  end
  -- Never more members than the team has.
  local solo = mkRun(teamOf(1), { enemy({ "kelris_sleep" }) })
  local it = Combat.makeIntent(solo, solo.enemies[1], RNG.new(4))
  T.eq(it.slot, 1)
  T.eq(it.slots, nil)
  -- Landing binds both; slot / status.bind keep the first for an older presenter.
  local run = mkRun({ member("murloc_tidehunter"), member("murloc_forager"), member("murloc_oracle") },
    { enemy({ "kelris_sleep" }) })
  local e = run.enemies[1]
  e.intent = Combat.makeIntent(run, e, RNG.new(9))
  local slots, first = e.intent.slots, e.intent.slot
  T.eq(Describe.intent(e.intent, run), "Sleep: binds " .. ns.Creatures[run.team[slots[1]].key].name .. " and "
    .. ns.Creatures[run.team[slots[2]].key].name .. ", 2 turns")
  T.eq(Describe.intentShort(e.intent, run, true), "binds 2, 2 turns")
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(1), events)
  local ev = events[1]
  T.eq(ev.slots, slots)
  T.eq(ev.slot, first, "slot keeps the first pick")
  T.eq(ev.status.bind, { slot = first, turns = 2 })
  T.eq(ev.status.binds, { { slot = slots[1], turns = 2 }, { slot = slots[2], turns = 2 } })
  for _, s in ipairs(slots) do T.eq(run.team[s].bound, 2) end
  local bound = 0
  for _, m in ipairs(run.team) do if m.bound > 0 then bound = bound + 1 end end
  T.eq(bound, 2)
  -- Both tick out like any bind.
  events = {}
  Combat.tickStatuses(run, events)
  Combat.tickStatuses(run, events)
  local ticks = {}
  for _, t in ipairs(ofType(events, "statusTick")) do if t.what == "bind" then ticks[#ticks + 1] = t.slot end end
  T.eq(ticks, slots)
end)

------------------------------------------------------------------------ threshold patterns

T.test("a threshold pattern: Aku'mai floods two rows below half HP, from then on, after the threshold's own action", function()
  local akumai = Run.makeEnemy("akumai", 1, false)
  T.eq(akumai.pattern[1], "rising_water")
  local run = mkRun({ member() }, { akumai })
  local rng = RNG.new(5)
  akumai.intent = Combat.makeIntent(run, akumai, rng)
  T.eq(akumai.intent.rows, 1)
  T.eq(Describe.intent(akumai.intent), "Rising Water: floods the bottom row, 2 turns")
  akumai.hp = math.floor(akumai.maxHp * 0.45)
  local events = {}
  Combat.checkThresholds(run, events)
  T.eq(events[1], { type = "enemyStatus", enemy = 1, status = "threshold", action = "rising_tide", phase = true })
  T.eq(akumai.pattern, { "akumai_bite", "akumai_crush", "akumai_bite", "rising_tide" })
  Combat.refreshDirty(run, rng, events)
  T.eq(akumai.intent.key, "rising_tide")
  T.eq(akumai.intent.rows, 2)
  -- The override lands, then the new pattern runs from its first action.
  local seen = {}
  for _ = 1, 5 do
    seen[#seen + 1] = akumai.intent.key
    events = {}
    Combat.enemyAct(run, 1, rng, events)
    Combat.setNextIntent(run, akumai, rng)
  end
  T.eq(seen, { "rising_tide", "akumai_bite", "akumai_crush", "akumai_bite", "rising_tide" }, "never two tides in a row")
  -- When the old intent lands on the turn the threshold fires, the new pattern still starts at its first action.
  local e = enemy({ "t7_hit" }, { thresholds = { { below = 0.5, action = "t7_wait", pattern = { "t7_hit", "t7_wait" } } } })
  local run2 = mkRun({ member() }, { e })
  e.hp = 100
  Combat.checkThresholds(run2, {})
  Combat.enemyAct(run2, 1, rng, {})            -- the old intent (t7_hit) lands
  Combat.setNextIntent(run2, e, rng)
  T.eq(e.intent.key, "t7_wait", "the threshold's own action")
  Combat.enemyAct(run2, 1, rng, {})
  Combat.setNextIntent(run2, e, rng)
  T.eq(e.intent.key, "t7_hit", "then the new pattern from its first action")
  -- Thermaplugg: below half HP, five bombs on a shorter fuse.
  local th = ns.Enemies.mekgineer_thermaplugg.thresholds[1]
  T.eq(th.action, "thermaplugg_volley")
  local a, b = ns.EnemyActions.thermaplugg_bombs, ns.EnemyActions.thermaplugg_volley
  T.ok(b.n > a.n and b.fuse < a.fuse, "more bombs, shorter fuses")
  T.eq(th.pattern[#th.pattern], "thermaplugg_volley", "the frenzy ends the new cycle, after the threshold's own")
  -- Every threshold pattern ends on its threshold action: the override is never followed by itself.
  for key, e in pairs(ns.Enemies) do
    for _, t in ipairs(e.thresholds or {}) do
      if t.pattern then T.ok(t.pattern[1] ~= t.action, key .. ": the new pattern does not open with the threshold action") end
    end
  end
end)

------------------------------------------------------------------------ Heroic modifiers

T.test("The Tide Rises: every flood lasts one turn longer on Heroic; a normal run is unchanged", function()
  local function floodIntent(heroic)
    local run = mkRun({ member() }, { enemy({ "rising_water" }) })
    if heroic then run.heroic, run.modifier = true, Util.deepCopy(ns.Dungeons.blackfathom.heroic.modifier) end
    return Combat.makeIntent(run, run.enemies[1], RNG.new(1))
  end
  T.eq(floodIntent(false).turns, 2)
  T.eq(floodIntent(true).turns, 3)
  T.eq(ns.Dungeons.blackfathom.heroic.modifier.key, "tide")
  T.eq(Describe.modifier("blackfathom"), "The Tide Rises: Every flood lasts one turn longer.")
  -- In a real Heroic run Aku'mai's preemptive flood is three turns deep.
  local db = newDb("kobold")
  db.profile.medals.blackfathom = { cleared = true }
  local run = Game.startRun(db, "blackfathom", 3, { heroic = true })
  T.eq(run.modifier.key, "tide")
  T.eq(Combat.skyfallWeights(run), nil, "the tide changes no skyfall")
end)

T.test("Fallout: Blight falls in and fuses are 1 shorter (never below 1) on Heroic; a normal run is unchanged", function()
  local mod = ns.Dungeons.gnomeregan.heroic.modifier
  T.eq(mod.key, "fallout")
  local function bombIntent(heroic, action)
    local run = mkRun({ member() }, { enemy({ action }) })
    if heroic then run.heroic, run.modifier = true, Util.deepCopy(mod) end
    return Combat.makeIntent(run, run.enemies[1], RNG.new(1)), run
  end
  local normal, nrun = bombIntent(false, "bomb_toss")
  local heroic, hrun = bombIntent(true, "bomb_toss")
  T.eq(normal.fuse, 3)
  T.eq(heroic.fuse, 2)
  T.eq(heroic.amount, normal.amount, "the blast is the same")
  ns.EnemyActions.t7_short = { action = "bombs", name = "Short", n = 1, fuse = 1, mult = 1, icon = "x" }
  T.eq(bombIntent(true, "t7_short").fuse, 1, "never below 1")
  T.eq(Combat.skyfallWeights(nrun), nil)
  local w = Combat.skyfallWeights(hrun)
  T.eq(w.blight, mod.weight)
  T.eq(w.fire, Board.DEFAULT_WEIGHTS.fire)
  T.eq(Describe.modifier("gnomeregan"), "Fallout: " .. mod.text)
end)

------------------------------------------------------------------------ medal rules

T.test("noFrost and smallTeam: the rules, their offenders, and the medal verdict agree", function()
  T.eq(P.RESTRICTIONS.noFrost(team({ "kobold_geomancer", "orc_peon" })), true)
  T.eq(P.RESTRICTIONS.noFrost(team({ "kobold_geomancer", "gnome_tinker" })), false, "a Frost sub counts")
  local off = P.restrictionOffenders("noFrost", team({ "kobold_geomancer", "murloc_tidehunter", "gnome_tinker" }))
  T.eq(#off, 2)
  T.eq(off[1].key, "murloc_tidehunter")
  T.eq(off[2].key, "gnome_tinker")
  T.eq(P.SMALL_TEAM, 4, "#62: four of a team of six")
  local three = team({ "kobold_geomancer", "kobold_vermin", "hogger", "kobold_tunneler" })
  local five = team({ "kobold_geomancer", "kobold_vermin", "kobold_tunneler", "kobold_laborer", "hogger", "timber_wolf" })
  T.eq(P.RESTRICTIONS.smallTeam(three), true)
  T.eq(P.RESTRICTIONS.smallTeam(five), false)
  T.eq(P.restrictionOffenders("smallTeam", three), {})
  off = P.restrictionOffenders("smallTeam", five)
  T.eq(#off, 2, "the members after the fourth")
  T.eq(off[1].key, "hogger")
  T.eq(off[2].key, "timber_wolf")
  -- medalProgress (the cards' verdict) reads the offenders: it must agree with the rule both ways.
  local function verdict(dungeon, t)
    for _, rec in ipairs(P.medalProgress(dungeon, { team = t, turn = 1 })) do
      if rec.id == "restricted" then return rec.met end
    end
  end
  T.eq(verdict("gnomeregan", three), true)
  T.eq(verdict("gnomeregan", five), false)
  T.eq(verdict("blackfathom", team({ "kobold_geomancer" })), true)
  T.eq(verdict("blackfathom", team({ "murloc_tidehunter" })), false)
  T.eq(Describe.medalDesc("gnomeregan", "restricted"), "Bring at most 4 creatures (helper included)")
  T.eq(Describe.medalDesc("blackfathom", "restricted"), "No Frost creatures (main or sub attribute, helper included)")
end)

T.test("a Gnomeregan win with four creatures earns Restricted; with five, or four and a helper, it does not (#62)", function()
  local db = newDb("kobold")
  local p = db.profile
  local t = p.teams[p.activeTeam]
  t[5] = nil
  local rw = winRun(db, "gnomeregan", 7)
  local ids = {}
  for _, m in ipairs(rw.medals) do ids[m.id] = true end
  T.ok(ids.cleared and ids.restricted, "cleared and restricted with 4")
  local db2 = newDb("kobold")
  db2.profile.teams[1][5] = ns.Profile.addCreature(db2.profile, "hogger", 0)
  rw = winRun(db2, "gnomeregan", 7)
  ids = {}
  for _, m in ipairs(rw.medals) do ids[m.id] = true end
  T.ok(ids.cleared and not ids.restricted, "not with 5")
  local check = Game.restrictedCheck(db2, "gnomeregan")
  T.eq(check.met, false)
  T.eq(check.offenders, { "Hogger" })
  -- The borrowed helper counts: four own creatures and a helper are five bodies.
  local db3 = newDb("kobold")
  check = Game.restrictedCheck(db3, "gnomeregan", nil, { helper = { key = "timber_wolf", level = 5, skill = 0, from = "Ona Thistlefoot" } })
  T.eq(check.met, false)
  T.eq(check.offenders, { "Timber Wolf" })
end)

------------------------------------------------------------------------ second families

T.test("family2: the Gnome Tinker is a Peon and a Gnome; leaders count either, the oneFamily medal reads the first", function()
  local tinker = ns.Creatures.gnome_tinker
  T.eq(tinker.family, "peon")
  T.eq(tinker.family2, "gnome")
  local m = member("gnome_tinker")
  local function x(leader, mem)
    return Skills.staticMults(ns.Leaders[leader], mem)
      * Skills.condAtkMult(ns.Leaders[leader], mem, Combat.summarize({ { type = "fire", count = 3 } }))
  end
  T.eq(x("king_of_gnomeregan", m), 2, "a Gnome for King of Gnomeregan")
  T.eq(x("zug_zug", m), 1, "still a Peon: Zug Zug needs 3 attributes")
  T.eq(x("work_complete", m), 2, "and Work Complete! counts it")
  T.eq(x("king_of_gnomeregan", member("human_peasant")), 1)
  T.eq(x("king_of_gnomeregan", member("electrocutioner_6000")), 2, "a machine")
  T.eq(x("king_of_gnomeregan", member("mekgineer_thermaplugg")), 2)
  -- The worst pair the balance test allows: Thermaplugg and the Peon Foreman on the Tinker, x10 before the cap.
  local defs = { ns.Leaders.work_complete, ns.Leaders.king_of_gnomeregan }
  local sat = Combat.summarize({ { type = "fire", count = 3 }, { type = "frost", count = 3 }, { type = "nature", count = 3 },
    { type = "holy", count = 3 }, { type = "shadow", count = 3 } })
  T.eq(Skills.staticMults(defs, m) * Skills.condAtkMult(defs, m, sat), 10)
  T.eq((Skills.leaderAtk(defs, m, sat)), Skills.LEADER_ATK_CAP)
  -- The run snapshot carries it.
  local db = newDb("peon")
  Game.startRun(db, "elwynn", 1)
  local found
  for _, mm in ipairs(db.run.team) do if mm.key == "gnome_tinker" then found = mm end end
  T.eq(found.family2, "gnome")
  T.eq(P.RESTRICTIONS.oneFamily(team({ "orc_peon", "human_peasant", "gnome_tinker" })), true)
  T.eq(Describe.creatureLine("gnome_tinker"), "Fire / Frost  Peon/Gnome  2-star")
  T.eq(Describe.family("mechanical"), "Machine")
  T.eq(Describe.leaderAffinity("king_of_gnomeregan"), { "Gnomes", "Machines" })
end)

------------------------------------------------------------------------ the new creatures

T.test("the new recruits: actives, leaders and their text", function()
  T.eq(Describe.activeEffects("ebb_tide"), "Drain the water from every flooded cell. Create 3 Frost orbs.")
  T.eq(Describe.activeEffects("defusal_kit"), "Defuse every bomb into a Fire orb. Turn Blight orbs into Fire.")
  T.eq(Describe.activeEffects("megavolt"), "Deal 20% of every enemy's current HP.")
  T.eq(Describe.leaderEffects("ancient_shell"), "Team HP x1.3. Take 30% less damage.")
  T.eq(Describe.leaderEffects("murloc_warlord"), "Murloc HP x1.3. Murloc ATK x2.5, x3.25 at 5+ combos.")
  T.eq(Describe.leaderEffects("king_of_gnomeregan"), "Gnome and Machine ATK x2, x2.5 at 5+ combos. Take 15% less damage.")
  -- Ebb Tide drains the water, Defusal Kit clears bombs and Blight into Fire.
  local run = mkRun({ member() }, { enemy() })
  Board.flood(run.board, Board.bottomRows(run.board, 2), 2)
  local fx = Skills.applyEffects(run, ns.Actives.ebb_tide.effects, RNG.new(1))
  T.eq(fx[1].kind, "drain")
  T.eq(run.board.fx, nil)
  run.board = Board.fromRows({ "XXIXLD", "LDINLD", "BBINLD", "DINLDI", "LDINLD" })
  run.board.meta = { [1] = { fuse = 2, dmg = 50 }, [2] = { fuse = 2, dmg = 50 }, [4] = { fuse = 1, dmg = 50 } }
  fx = Skills.applyEffects(run, ns.Actives.defusal_kit.effects, RNG.new(1))
  T.eq(run.board.meta, nil)
  local c = Board.counts(run.board)
  T.eq(c.bomb, nil)
  T.eq(c.blight, nil)
  T.eq(run.board.cells[1], "fire")
  T.eq(run.board.cells[13], "fire")
  -- Gelihast beats the Tidecaller line when the team chains combos, and the pair stays at x10 or less.
  local g, tc = ns.Leaders.murloc_warlord, ns.Leaders.mrglglgl_tide
  local mm = member("murloc_forager")
  local five = Combat.summarize({ { type = "fire", count = 3 }, { type = "frost", count = 3 }, { type = "nature", count = 3 },
    { type = "holy", count = 3 }, { type = "heal", count = 3 } })
  local ga = Skills.staticMults(g, mm) * Skills.condAtkMult(g, mm, five)
  local ta = Skills.staticMults(tc, mm) * Skills.condAtkMult(tc, mm, five)
  T.ok(ga > ta, "Gelihast x" .. ga .. " beats the Tidecaller x" .. ta .. " at 5 combos")
  T.ok(ga * ta <= 10, "the pair stays at x10 or less")
  -- Every new creature and enemy has a verified display: the camelCase form of its asset key is in AssetIds.
  local new = { "gelihast", "ghamoo_ra", "blackfathom_sea_witch", "twilight_acolyte", "lady_sarevess",
    "mekgineer_thermaplugg", "mechano_tank", "electrocutioner_6000", "leper_gnome", "crowd_pummeler_9_60" }
  for _, k in ipairs(new) do T.ok(ns.Creatures[k], k) end
  local newEnemies = {}
  for _, d in ipairs({ "blackfathom", "gnomeregan" }) do
    for _, spec in ipairs(ns.Dungeons[d].floors) do
      local keys = { spec.boss, spec.elite }
      for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
      for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
      for _, k in pairs(keys) do newEnemies[#newEnemies + 1] = ns.Enemies[k] end
    end
  end
  for _, k in ipairs(new) do newEnemies[#newEnemies + 1] = ns.Creatures[k] end
  for _, def in ipairs(newEnemies) do
    local camel = def.asset:gsub("_(%w)", function(ch) return ch:upper() end)
    local a = ns.AssetIds.creatures[camel]
    T.ok(a and type(a.display) == "number", def.key .. " asset " .. def.asset .. " resolves to " .. camel)
  end
  -- Evolutions: the trophies of the two new dungeons each evolve one of their recruits.
  T.eq(ns.Creatures.blackfathom_sea_witch.evolvesTo, "lady_sarevess")
  T.eq(ns.Creatures.blackfathom_sea_witch.evolveItem, ns.Dungeons.blackfathom.rewards.trophy)
  T.eq(ns.Creatures.mechano_tank.evolvesTo, "crowd_pummeler_9_60")
  T.eq(ns.Creatures.mechano_tank.evolveItem, ns.Dungeons.gnomeregan.rewards.trophy)
  T.eq(Describe.itemUse("fathom_core"), "Evolves Blackfathom Sea Witch")
  T.eq(Describe.itemUse("thermaplugg_gyro_core"), "Evolves Mechano-Tank")
  T.eq(ns.Progression.contractNeed("gelihast"), 5)
  T.eq(ns.Progression.contractable("lady_sarevess"), false, "an evolved form is not a contract target")
end)

------------------------------------------------------------------------ content

T.test("content: Blackfathom Deeps and Gnomeregan follow Shadowfang, with their beats and recruits", function()
  -- #69: Ragefire Chasm comes before the Deadmines and the Stockade between Blackfathom and Gnomeregan.
  -- #76: Wailing Caverns comes between Shadowfang and Blackfathom. #77: Razorfen Kraul between the Stockade and Gnomeregan.
  T.eq(ns.DungeonOrder[7], "blackfathom")
  T.eq(ns.DungeonOrder[10], "gnomeregan")
  local bf, gn = ns.Dungeons.blackfathom, ns.Dungeons.gnomeregan
  T.eq(bf.order, 7)
  T.eq(gn.order, 10)
  T.eq(ns.Dungeons.shadowfang.unlock, "wailing_caverns")
  T.eq(ns.Dungeons.wailing_caverns.unlock, "blackfathom")
  T.eq(bf.unlock, "stockade")
  T.eq(ns.Dungeons.stockade.unlock, "razorfen_kraul")
  T.eq(ns.Dungeons.razorfen_kraul.unlock, "gnomeregan")
  T.eq(gn.unlock, "scarlet_graveyard") -- #85 (nil before); #86's Downs follow the Scarlet Cathedral
  T.eq(#bf.floors, 6)
  T.eq(#gn.floors, 6)
  T.ok(bf.hard and gn.hard and ns.Dungeons.shadowfang.hard, "tuned against evolved leaders")
  T.eq(bf.medals.restricted.rule, "noFrost")
  T.eq(gn.medals.restricted.rule, "smallTeam")
  -- Rising Water is met before Aku'mai leans on it; bombs before Thermaplugg.
  local function floodsOn(d)
    local out = {}
    for f, spec in ipairs(d.floors) do
      local keys = { spec.boss, spec.elite }
      for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
      for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
      for _, k in pairs(keys) do
        for _, a in ipairs(ns.Enemies[k].pattern) do
          local act = ns.EnemyActions[a].action
          if act == "flood" or act == "bombs" then out[f] = true end
        end
      end
    end
    return out
  end
  local bff, gnf = floodsOn(bf), floodsOn(gn)
  T.ok(bff[3] and bff[6], "floods on floor 3 and on Aku'mai's floor")
  T.ok(gnf[3] and gnf[6], "bombs on floor 3 and on Thermaplugg's floor")
  T.eq(ns.Enemies.akumai.preemptive, "rising_water")
  T.eq(ns.Enemies.twilight_lord_kelris.pattern[1], "kelris_sleep")
  -- Each recruit drops in its dungeon; the bosses are certain on a first clear.
  local function drops(key)
    local out = {}
    for _, r in ipairs(Describe.dungeonDrops(key, nil)) do out[r.key] = r end
    return out
  end
  local d1, d2 = drops("blackfathom"), drops("gnomeregan")
  for _, k in ipairs({ "gelihast", "ghamoo_ra", "blackfathom_sea_witch", "twilight_acolyte" }) do T.ok(d1[k], k .. " drops in Blackfathom") end
  for _, k in ipairs({ "mekgineer_thermaplugg", "mechano_tank", "electrocutioner_6000", "leper_gnome" }) do T.ok(d2[k], k .. " drops in Gnomeregan") end
  T.eq(d1.gelihast.chance, 1)
  T.eq(d1.ghamoo_ra.chance, 1)
  T.eq(d2.mekgineer_thermaplugg.chance, 1)
  T.eq(d2.electrocutioner_6000.chance, 1)
  -- Long names have a short form for the battle row.
  for _, k in ipairs({ "blackfathom_myrmidon", "blackfathom_tide_priestess", "twilight_lord_kelris", "mekgineer_thermaplugg",
    "crowd_pummeler_9_60", "electrocutioner_6000" }) do
    T.ok(type(ns.Enemies[k].short) == "string" and #ns.Enemies[k].short < #ns.Enemies[k].name, k .. " short name")
  end
end)

T.test("first clears: each pays its trophy and boss recruit and opens the next dungeon; hardTarget walks the chain", function()
  local db = newDb("kobold")
  local p = db.profile
  p.dungeons.blackfathom = { unlocked = true, clears = 0 }
  p.dungeons.stockade, p.dungeons.gnomeregan = nil, nil
  local rw = winRun(db, "blackfathom", 13, nil, true)
  T.eq(rw.result, "victory")
  T.eq(T.noIdols(rw.items), { "fathom_core" })
  T.eq(rw.unlocked, "stockade", "#69: the Stockade comes between Blackfathom and Gnomeregan")
  local got = {}
  for _, r in ipairs(rw.recruits) do got[r.key] = true end
  T.ok(got.gelihast and got.ghamoo_ra, "both Blackfathom bosses join on the first clear")
  -- Since #69 the Stockade's clear opens Gnomeregan (tests/dungeons69_test.lua); open it here.
  p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
  rw = winRun(db, "gnomeregan", 17, nil, true)
  T.eq(T.noIdols(rw.items), { "thermaplugg_gyro_core" })
  T.eq(rw.unlocked, nil)
  got = {}
  for _, r in ipairs(rw.recruits) do got[r.key] = true end
  T.ok(got.mekgineer_thermaplugg and got.electrocutioner_6000, "both Gnomeregan bosses join on the first clear")
  -- hardTarget: Shadowfang, then Blackfathom, then Gnomeregan while each is open and uncleared.
  local db2 = newDb("peon")
  for _, k in ipairs(ns.DungeonOrder) do db2.profile.dungeons[k].clears = 1 end
  db2.profile.dungeons.blackfathom.clears = 0
  db2.profile.dungeons.gnomeregan = nil
  T.eq({ Game.hardTarget(db2) }, { "blackfathom", false })
  db2.profile.dungeons.shadowfang.clears = 0
  T.eq({ Game.hardTarget(db2) }, { "shadowfang", false })
end)

------------------------------------------------------------------------ save v8

T.test("v7 -> v8: Blackfathom opens for a save that cleared Shadowfang, Gnomeregan stays locked; runs untouched", function()
  local function v7(sfClears)
    local db = Game.init(nil)
    Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
    db.profile.tutorial.drag = true
    for _, k in ipairs({ "westfall", "deadmines", "shadowfang" }) do db.profile.dungeons[k] = { unlocked = true, clears = 1 } end
    db.profile.dungeons.shadowfang.clears = sfClears
    db.profile.dungeons.blackfathom, db.profile.dungeons.gnomeregan = nil, nil
    db.profile.dungeons.wailing_caverns = nil
    Game.startRun(db, "westfall", 5)
    db.version = 7
    return db
  end
  local saved = v7(2)
  local m = Game.init(Util.deepCopy(saved))
  T.eq(Save.CURRENT >= 8, true)
  T.eq(m.version, Save.CURRENT)
  -- #76: the v8 rule opens the dungeon a Shadowfang clear opens today, Wailing Caverns; Blackfathom waits for it.
  T.eq(m.profile.dungeons.wailing_caverns, { unlocked = true, clears = 0 })
  T.eq(m.profile.dungeons.blackfathom, nil)
  T.eq(m.profile.dungeons.gnomeregan, nil)
  T.eq(ns.Profile.isUnlocked(m.profile, "gnomeregan"), false)
  T.eq(m.run, saved.run, "the run in progress is untouched")
  T.eq(m.profile.gold, saved.profile.gold, "nothing granted")
  local fresh = Game.init(v7(0))
  T.eq(fresh.profile.dungeons.blackfathom, nil)
  T.eq(fresh.profile.dungeons.wailing_caverns, nil)
  T.eq(ns.Profile.isUnlocked(fresh.profile, "blackfathom"), false)
  -- Migrating again changes nothing.
  T.eq(Save.migrate(Util.deepCopy(m)).profile, m.profile)
  -- A v7 save that somehow already holds a Blackfathom clear finds the next dungeon open too: since #69 that is the
  -- Stockade, which opens Gnomeregan in turn.
  local odd = v7(1)
  odd.profile.dungeons.blackfathom = { unlocked = true, clears = 1 }
  local oddM = Game.init(odd)
  T.eq({ oddM.profile.dungeons.stockade.unlocked, oddM.profile.dungeons.stockade.clears }, { true, 0 })
  T.eq(oddM.profile.dungeons.gnomeregan, nil)
  -- Garbage does not break it.
  local junk = Save.migrate({ version = 7, profile = { dungeons = { shadowfang = "x" } } })
  T.eq(junk.version, Save.CURRENT)
  -- Older saves pass through every migration to the current version.
  local v5 = v7(1)
  v5.version = 5
  local mm = Game.init(v5)
  T.eq(mm.version, Save.CURRENT)
  T.eq(mm.profile.dungeons.wailing_caverns, { unlocked = true, clears = 0 }) -- #76
end)

T.test("a saved run in a boss's second phase, or with a two-member bind pending, still validates and resumes", function()
  local db = newDb("murloc")
  Game.startRun(db, "blackfathom", 9)
  local run = db.run
  local akumai = Run.makeEnemy("akumai", 1, false)
  local kelris = Run.makeEnemy("twilight_lord_kelris", 1, false)
  run.enemies = { akumai, kelris }
  akumai.hp = math.floor(akumai.maxHp * 0.45)
  local rng = RNG.new(4)
  for _, e in ipairs(run.enemies) do e.intent = Combat.makeIntent(run, e, rng) end
  Combat.checkThresholds(run, {})
  Combat.refreshDirty(run, rng, {})
  T.ok(akumai.fresh and akumai.override == "rising_tide", "mid-swap state")
  kelris.override = "kelris_sleep"
  kelris.intent = Combat.makeIntent(run, kelris, rng)
  T.eq(#kelris.intent.slots, 2)
  local saved = Util.deepCopy(db)
  local back = Game.init(saved)
  T.ok(back.run ~= nil, "the run survives Game.init")
  T.eq(back.run.enemies[1].pattern, akumai.pattern)
  T.eq(back.run.enemies[1].fresh, true)
  T.eq(back.run.enemies[2].intent.slots, kelris.intent.slots)
  -- And it plays on: the next move goes through.
  local events = Game.submitMove(back, { 1, 2 })
  T.ok(#events > 0, "a move resolves")
end)
