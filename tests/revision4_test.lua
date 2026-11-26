local T, ns = ...
-- Revision 9: the chain of dungeons these checks were written for. The score-ranked Proving Grounds has no
-- boss, Heroic or full medal set; tests/ranked_test.lua checks it.
local function chainOrder()
  local out = {}
  for _, k in ipairs(ns.DungeonOrder) do if not ns.Dungeons[k].ranked then out[#out + 1] = k end end
  return out
end
-- Revision 4: Heroic dungeons. Unlock gating, scaled enemy stats, the three modifiers (Blight skyfall,
-- restless countdowns, fog), rewards (x1.5, contract +2, the Heroic medal, boss drop), separate heroic
-- clears, exactly-once across reloads, Describe lines and the v4 -> v5 save migration.
local Game, Board, Util, Save, Combat, Run = ns.Game, ns.Board, ns.Util, ns.Save, ns.Combat, ns.Run

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path -- lines up Fire, Frost and Holy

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

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

-- Makes the next move kill the current floor (one living enemy at 1 HP, a 3-combo board).
local function winFloor(db)
  local run = db.run
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first then
        e.hp, e.def, e.status, first = 1, 0, {}, false
        e.recruit, e.endure = nil, nil
      else
        e.dead, e.hp = true, 0
      end
    end
  end
  for _, m in ipairs(run.team) do
    if m.attributeChange then m.attr, m.attributeChange = m.attributeChange.original, nil end
  end
  run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

-- Wins a whole run. opts.heroic starts the Heroic version; opts.turn sets the turn count before the
-- last floor (999 = never Swift).
local function winRun(db, dungeon, seed, opts)
  opts = opts or {}
  local run, why = Game.startRun(db, dungeon, seed or 5, opts.heroic and { heroic = true } or nil)
  assert(run, why)
  while db.run do
    if db.run.floor == db.run.floors and opts.turn then db.run.turn = opts.turn end
    winFloor(db)
  end
  return db.lastResult
end

-- A 1-swap path that creates no match on the current board.
local function idlePath(board)
  for i = 1, 29 do
    local j = i + 1
    if Board.adjacent(board, i, j) and board.cells[i] ~= board.cells[j] then
      local b = Board.copy(board)
      Board.applyPath(b, { i, j })
      if #Board.findCombos(b) == 0 then return { i, j } end
    end
  end
  return { 1, 2 }
end

local function medalIds(rw)
  local out = {}
  for _, m in ipairs(rw.medals or {}) do out[#out + 1] = m.id end
  return out
end

------------------------------------------------------------------------ content and unlock

T.test("content: every dungeon has a Heroic version with the DESIGN numbers and a modifier", function()
  local keys = { elwynn = "blightSkyfall", westfall = "scorched", deadmines = "fog", shadowfang = "bloodmoon",
    blackfathom = "tide", gnomeregan = "fallout", ragefire = "restless", stockade = "bloodmoon",
    wailing_caverns = "fog", razorfen_kraul = "bloodmoon", -- #76, #77
    scarlet_graveyard = "restless", scarlet_library = "fog", scarlet_armory = "bloodmoon", scarlet_cathedral = "zealous", -- #85
    razorfen_downs = "fallout", uldaman = "earlyGuardians", -- #86
    zul_farrak = "scorched", maraudon = "foulWaters", -- #91
    sunken_temple = "templeBlood", blackrock_depths = "depthsImperial" } -- #92
  for _, d in ipairs(chainOrder()) do
    local h = ns.Dungeons[d].heroic
    T.ok(type(h) == "table", d)
    -- tuned per dungeon (tools/sim/sim.lua ... heroic), never softer than DESIGN's x1.6 / x1.35. Shadowfang
    -- (Revision 5) tunes its normal mode against evolved leaders, so its Heroic only adds x1.25 / x1.15.
    local minHp, minAtk = 1.6, 1.35
    -- Shadowfang and later are tuned against evolved leaders, so their Heroics add only a little on top. Blackfathom
    -- and Gnomeregan (Revision 7.1) let the modifier carry the Heroic: the sim loses 10 to 20 points to a x1.1 / x1.05
    -- bump alone, so their ATK may be x1.0 (never softer than normal).
    if ns.Dungeons[d].hard then minHp, minAtk = 1.0, 1.0 end
    T.ok(h.hpMult >= minHp, d .. " hpMult")
    T.ok(h.atkMult >= minAtk, d .. " atkMult")
    T.eq(h.rewardMult, 1.5, d)
    local recommended = ns.Dungeons[d].recommended
    T.ok(h.recommended > recommended or (recommended == 50 and h.recommended == 50), d .. " recommended level")
    T.eq(h.contractGain, 2, d)
    T.eq(h.bossDrop, 0.5, d)
    T.ok((h.medal.gold or 0) > 0, d .. " medal gold")
    T.eq(h.modifier.key, keys[d], d)
    T.ok(type(h.modifier.name) == "string" and #h.modifier.name > 0, d)
    T.ok(type(h.modifier.text) == "string" and #h.modifier.text > 0, d)
    -- the client font may lack these (AGENTS.md)
    for _, str in ipairs({ h.modifier.name, h.modifier.text }) do
      T.ok(not str:find("\226\128[\147\148\156\157\152\153\166]"), d .. ": no dashes, curly quotes or ellipses")
    end
  end
  T.eq(ns.Dungeons.elwynn.heroic.modifier.weight, 0.6)
  T.eq(ns.MedalNames.heroic, "Heroic")
  T.eq(ns.MedalOrder, { "cleared", "swift", "restricted" }, "the Heroic medal is not in MedalOrder")
end)

T.test("unlock: Heroic opens with the dungeon's Cleared medal; a locked start touches nothing", function()
  local db = newDb("murloc")
  local p = db.profile
  p.bag.minor_healing_potion = 1
  p.loadout = { "minor_healing_potion" }
  T.eq(Game.heroicUnlocked(db, "elwynn"), false)
  T.eq(Game.heroicUnlocked(db, "moonglade"), false)
  local nextRunId = p.nextRunId
  local run, why = Game.startRun(db, "elwynn", 7, { heroic = true })
  T.eq(run, nil)
  T.eq(why, "heroicLocked")
  T.eq(db.run, nil)
  T.eq(p.nextRunId, nextRunId, "no run id spent")
  T.eq(p.bag.minor_healing_potion, 1, "the bag is untouched")
  -- clears alone do not open it (pre-v3 saves earn Cleared on their next win)
  p.dungeons.elwynn.clears = 3
  T.eq(Game.heroicUnlocked(db, "elwynn"), false)
  -- a locked dungeon reports "locked" first
  local db2 = newDb("murloc")
  db2.profile.dungeons.westfall.unlocked = false
  T.eq(select(2, Game.startRun(db2, "westfall", 1, { heroic = true })), "locked")

  local rw = winRun(db, "elwynn", 11)
  T.eq(rw.result, "victory")
  T.eq(p.medals.elwynn.cleared, true)
  T.eq(Game.heroicUnlocked(db, "elwynn"), true)
  T.eq(Game.heroicUnlocked(db, "westfall"), false, "per dungeon")
  local events
  run, events = Game.startRun(db, "elwynn", 12, { heroic = true })
  T.ok(run, "starts once unlocked")
  T.eq(run.heroic, true)
  T.eq(run.modifier.key, "blightSkyfall")
  T.eq(run.modifier.name, ns.Dungeons.elwynn.heroic.modifier.name)
  T.eq(run.modifier.text, ns.Dungeons.elwynn.heroic.modifier.text)
  T.eq(run.tutorial, nil)
  T.eq(run.firstClear, nil)
  T.eq(events[1].type, "runStart")
  T.eq(events[1].heroic, true)
  T.eq(events[1].modifier.key, "blightSkyfall")
  T.eq(run.supplies, { { key = "minor_healing_potion", used = false } })
  Game.abandonRun(db)
  -- normal starts are unchanged (no opts, or heroic = false)
  run = Game.startRun(db, "elwynn", 13)
  T.eq(run.heroic, nil)
  T.eq(run.modifier, nil)
  Game.abandonRun(db)
  run = Game.startRun(db, "elwynn", 13, { heroic = false })
  T.eq(run.heroic, nil)
end)

------------------------------------------------------------------------ stats

local function heroicDb(starter)
  local db = newDb(starter)
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.medals[k] = { cleared = true }
    db.profile.dungeons[k].clears = 1
  end
  return db
end

T.test("stats: every enemy has HP x hpMult and ATK x atkMult at spawn, and intents show the scaled numbers", function()
  for _, d in ipairs(ns.DungeonOrder) do
    local spec = ns.Dungeons[d]
    for seed = 1, 4 do
      local normal, heroic = heroicDb(), heroicDb()
      Game.startRun(normal, d, seed)
      Game.startRun(heroic, d, seed, { heroic = true })
      while normal.run and heroic.run do
        local f = heroic.run.floor
        local fs = spec.floors[f]
        -- floor 1 picks match; later ones may not (Heroic Elwynn's skyfall shifts the RNG stream)
        if f == 1 then T.eq(#heroic.run.enemies, #normal.run.enemies, d .. " same picks") end
        for i, e in ipairs(heroic.run.enemies) do
          if f == 1 then T.eq(e.key, normal.run.enemies[i].key) end
          local def = ns.Enemies[e.key]
          local boss = fs.boss == e.key or (fs.bossPool and e.boss) -- #92: the Ring has one scaled challenger.
          local scale = boss and (fs.bossScale or 1) or (fs.scale or 1)
          T.eq(e.maxHp, math.floor(def.hp * scale * spec.heroic.hpMult + 0.5), d .. " " .. e.key .. " hp")
          T.eq(e.atk, math.floor(def.atk * scale * spec.heroic.atkMult + 0.5), d .. " " .. e.key .. " atk")
          T.ok(e.hp == e.maxHp or e.hp < e.maxHp, "hp")
          if e.intent and e.intent.action == "attack" then
            local espec = ns.EnemyActions[e.intent.key]
            local enr = e.status.enraged and Combat.ENRAGE_MULT or 1
            -- #85: a Scarlet enemy's intent carries its zeal (x1 everywhere else).
            local zeal = Combat.zealMult(heroic.run, e)
            T.eq(e.intent.amount, math.floor(e.atk * enr * zeal * (espec.mult or 1) + 0.5), "intent amount")
          end
        end
        -- the floorStart copy carries the same numbers
        winFloor(normal)
        winFloor(heroic)
      end
    end
  end
end)

T.test("boss drop: 50% on Heroic (never a first clear), pity still adds", function()
  local db = heroicDb()
  db.profile.dungeons.elwynn.clears = 0 -- even a profile with the medal but no counted clear
  Game.startRun(db, "elwynn", 3, { heroic = true })
  T.eq(db.run.firstClear, nil)
  while db.run.floor < db.run.floors do winFloor(db) end
  local hogger
  for _, e in ipairs(db.run.enemies) do if e.key == "hogger" then hogger = e end end
  T.ok(hogger, "Hogger on the last floor")
  T.eq(hogger.dropRate, 0.5)
  T.eq(hogger.chance, 0.5)
  T.eq(Combat.dropChance({ pity = { hogger = 2 } }, hogger), 0.5 + 2 * Combat.PITY_STEP)
  T.eq(hogger.maxHp, math.floor(ns.Enemies.hogger.hp * ns.Dungeons.elwynn.heroic.hpMult + 0.5))
end)

------------------------------------------------------------------------ modifiers

T.test("blightSkyfall: Blight falls only on Heroic Elwynn; the starting board stays clean", function()
  T.eq(Combat.skyfallWeights(nil), nil)
  T.eq(Combat.skyfallWeights({ dungeon = "elwynn" }), nil)
  T.eq(Combat.skyfallWeights({ heroic = true, modifier = { key = "restless" } }), nil)
  local w = Combat.skyfallWeights({ heroic = true, modifier = { key = "blightSkyfall", weight = 0.6 } })
  T.eq(w, { fire = 1, frost = 1, nature = 1, holy = 1, shadow = 1, heal = 1, blight = 0.6 })
  T.eq(Board.DEFAULT_WEIGHTS.blight, nil, "the defaults are not mutated")

  local function blightSpawns(dungeon, heroic, seed)
    local db = heroicDb()
    Game.startRun(db, dungeon, seed, heroic and { heroic = true } or nil)
    T.eq(Board.counts(db.run.board).blight, nil, "the floor's first board has no Blight")
    local spawned, total = 0, 0
    for _ = 1, 25 do
      local run = db.run
      run.hp = 1e9
      for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.cd = 1e9, 1e9, 99 end
      run.board = Board.fromRows(TUTORIAL_BOARD)
      local events = Game.submitMove(db, TUTORIAL_PATH)
      for _, ev in ipairs(ofType(events, "board")) do
        for _, step in ipairs(ev.steps) do
          for _, sp in ipairs(step.spawns) do
            total = total + 1
            if sp.type == "blight" then spawned = spawned + 1 end
          end
        end
      end
    end
    return spawned, total
  end
  local n, total = blightSpawns("elwynn", true, 21)
  T.ok(n > 0, "Heroic Elwynn skyfall drops Blight")
  -- 0.6 / 6.6 of spawns, about 9%: a loose band over a few hundred orbs
  T.ok(n / total > 0.04 and n / total < 0.16, string.format("blight share %d / %d", n, total))
  T.eq((blightSpawns("elwynn", false, 21)), 0, "normal Elwynn")
  T.eq((blightSpawns("westfall", true, 21)), 0, "Heroic Westfall")
  T.eq((blightSpawns("deadmines", true, 21)), 0, "Heroic Deadmines")
end)

T.test("restless (a spare modifier): countdowns are 1 lower at spawn and on reset, minimum 1", function()
  -- No dungeon uses "restless" now (Westfall Heroic is "scorched"), so lend it to Westfall for this test.
  local h = ns.Dungeons.westfall.heroic
  local saved = h.modifier
  h.modifier = { key = "restless", name = "Restless Harvest", cd = 1, text = "Enemy countdowns are 1 lower." }
  local ok, err = pcall(function()
    local restless = { heroic = true, modifier = { key = "restless", cd = 1 } }
    T.eq(Combat.countdown(restless, 3), 2)
    T.eq(Combat.countdown(restless, 2), 1)
    T.eq(Combat.countdown(restless, 1), 1, "minimum 1")
    T.eq(Combat.countdown({ heroic = true, modifier = { key = "fog" } }, 3), 3)
    T.eq(Combat.countdown(nil, 3), 3)
    local sawOne, sawLower = false, false
    for seed = 1, 6 do
      local normal, heroic = heroicDb(), heroicDb()
      Game.startRun(normal, "westfall", seed)
      Game.startRun(heroic, "westfall", seed, { heroic = true })
      while normal.run and heroic.run do
        for i, e in ipairs(heroic.run.enemies) do
          local n = normal.run.enemies[i]
          T.eq(e.cd, math.max(1, n.cd - 1), "spawn countdown of " .. e.key)
          if n.cd == 1 then sawOne = true end
          if n.cd > 1 then sawLower = true end
        end
        winFloor(normal)
        winFloor(heroic)
      end
    end
    T.ok(sawOne and sawLower, "covers both a countdown of 1 and a longer one")
    -- on reset: the next intent's countdown after an action
    local db = heroicDb()
    Game.startRun(db, "westfall", 4, { heroic = true })
    local run = db.run
    for _, e in ipairs(run.enemies) do
      local intent = Combat.setNextIntent(run, e, ns.RNG.new(1))
      local base = ns.EnemyActions[intent.key].cd or e.cdMax
      T.eq(e.cd, math.max(1, base - 1), "reset countdown of " .. e.key)
    end
    -- and through a real enemy phase: an enemy that acts gets a reduced countdown in its intent event
    run.hp = 1e9
    for _, e in ipairs(run.enemies) do e.cd = 1 end
    local events = Game.submitMove(db, idlePath(run.board))
    local intents = ofType(events, "intent")
    T.ok(#intents > 0)
    for _, ev in ipairs(intents) do
      local base = ns.EnemyActions[ev.intent.key].cd or db.run.enemies[ev.enemy].cdMax
      T.eq(ev.cd, math.max(1, base - 1))
    end
  end)
  h.modifier = saved
  if not ok then error(err, 0) end
end)

T.test("fog: Deadmines Heroic has 1 s less move time and boss combo shields need 1 more combo", function()
  local normal, heroic = heroicDb(), heroicDb()
  Game.startRun(normal, "deadmines", 8)
  Game.startRun(heroic, "deadmines", 8, { heroic = true })
  T.eq(Game.moveTime(heroic), Game.moveTime(normal) - 1)
  T.eq(Combat.moveTime(nil), Combat.MOVE_TIMES.standard)
  -- the minimum still holds
  T.eq(Combat.moveTime({ heroic = true, modifier = { key = "fog", seconds = 1 }, team = {}, status = { haste = { seconds = 9 } } }),
    Combat.MIN_MOVE_TIME)
  -- Rhahk'Zor's preemptive Ogre Wall (floor 3)
  while heroic.run.floor < 3 do winFloor(heroic) end
  while normal.run.floor < 3 do winFloor(normal) end
  local function boss(db)
    for i, e in ipairs(db.run.enemies) do if e.key == "rhahkzor" then return e, i end end
  end
  local hb, nb = boss(heroic), boss(normal)
  T.eq(nb.status.comboShield.combos, 3)
  T.eq(hb.status.comboShield.combos, 4, "preemptive shield +1")
  -- the threshold shield (a later, override path) too
  hb.override = "ogre_wall"
  local intent = Combat.makeIntent(heroic.run, hb, ns.RNG.new(1))
  T.eq(intent.combos, 4)
  -- a non-boss shield (the Westfall elite's Smoke Bomb) is unchanged even in fog
  local watchman = Run.makeEnemy("defias_watchman", 1)
  watchman.status = {}
  T.eq(Combat.makeIntent(heroic.run, watchman, ns.RNG.new(1)).combos, ns.EnemyActions.smoke_bomb.combos)
  -- the status nullifies a 3-combo hit
  local hit = Combat.hitEnemy(heroic.run, select(2, boss(heroic)), 500, "fire", { total = 3 })
  T.eq(hit.nullified, true)
  T.eq(hit.need, 4)
  -- VanCleef's Cloak of Shadows: 4 -> 5
  while heroic.run.floor < heroic.run.floors do winFloor(heroic) end
  local vc
  for _, e in ipairs(heroic.run.enemies) do if e.key == "edwin_vancleef" then vc = e end end
  T.eq(vc.status.comboShield.combos, ns.EnemyActions.vancleef_vanish.combos + 1)
  -- other modifiers do not touch move time
  local w = heroicDb()
  Game.startRun(w, "westfall", 8, { heroic = true })
  local wn = heroicDb()
  Game.startRun(wn, "westfall", 8)
  T.eq(Game.moveTime(w), Game.moveTime(wn))
end)

------------------------------------------------------------------------ rewards

T.test("rewards: Heroic XP and gold x1.5, no first-clear bonus, separate heroic clears, medal once", function()
  local db = newDb("murloc")
  local p = db.profile
  local first = winRun(db, "elwynn", 31, { turn = 999 })
  T.eq(first.firstClear, true)
  T.eq(first.heroic, nil)
  local rw = ns.Dungeons.elwynn.rewards
  local floors = #ns.Dungeons.elwynn.floors
  -- a normal repeat clear, for comparison
  local normal = winRun(db, "elwynn", 32, { turn = 999 })
  T.eq(normal.xp, floors * rw.floorXp + rw.bossXp)
  T.eq(normal.gold, floors * rw.floorGold + rw.bossGold)

  local gold0 = p.gold
  local itemsBefore = Util.deepCopy(p.items)
  local h = winRun(db, "elwynn", 33, { heroic = true, turn = 999 })
  T.eq(h.result, "victory")
  T.eq(h.heroic, true)
  T.eq(h.firstClear, false)
  T.eq(h.xp, math.floor(normal.xp * 1.5))
  T.eq(h.gold, math.floor(normal.gold * 1.5))
  -- Return-trip drops only: evolution materials, latent tokens (#34) and idols (#54), no trophy.
  for _, key in ipairs(h.items) do
    local kind = ns.Items[key].kind
    T.ok(kind == "material" or kind == "latent" or kind == "awakening", "no trophy")
  end
  for key, n in pairs(itemsBefore) do if key ~= "idol_of_awakening" then T.eq(p.items[key], n) end end
  T.eq(medalIds(h), { "heroic" })
  T.eq(h.medals[1].gold, ns.Dungeons.elwynn.heroic.medal.gold)
  T.eq(h.medals[1].heroic, true)
  T.eq(p.medals.elwynn.heroic, true)
  T.eq(p.gold, gold0 + h.gold + ns.Dungeons.elwynn.heroic.medal.gold)
  T.eq(h.camp.xp, math.floor(h.xp * ns.Progression.CAMP_SHARE))
  T.eq(h.medalsMissed and #h.medalsMissed, 1, "only Swift is left")
  local prog = p.dungeons.elwynn
  T.eq(prog.clears, 2, "normal clears untouched")
  T.eq(prog.heroicClears, 1)
  T.eq(prog.heroicBest, h.turns)
  -- the second Heroic win: no medal again
  local gold1 = p.gold
  local h2 = winRun(db, "elwynn", 34, { heroic = true })
  T.eq(medalIds(h2), { "swift" }, "a Heroic win can still earn a normal medal it meets")
  T.eq(prog.heroicClears, 2)
  T.eq(prog.heroicBest, h2.turns)
  T.eq(p.gold, gold1 + h2.gold + ns.Dungeons.elwynn.medals.swift.gold)
  local h3 = winRun(db, "elwynn", 35, { heroic = true })
  T.eq(medalIds(h3), {})
  T.eq(p.gold, gold1 + h2.gold + ns.Dungeons.elwynn.medals.swift.gold + h3.gold)
  -- the medal list shows Heroic earned
  local list = Game.dungeonMedals(db, "elwynn")
  T.eq(list[4].id, "heroic")
  T.eq(list[4].earned, true)
  T.eq(list[4].unlocked, true)
  T.eq(list[4].gold, ns.Dungeons.elwynn.heroic.medal.gold)
  T.eq(list[4].desc, "Win the Heroic version")
  T.eq(list[4].name, "Heroic")
end)

T.test("rewards: floorClear totals, defeat share and abandon on Heroic", function()
  local db = heroicDb()
  Game.startRun(db, "westfall", 41, { heroic = true })
  local events = winFloor(db)
  local fc = ofType(events, "floorClear")[1]
  local rw = ns.Dungeons.westfall.rewards
  T.eq(fc.xp, math.floor(rw.floorXp * 1.5))
  T.eq(fc.gold, math.floor(rw.floorGold * 1.5))
  T.eq(db.run.earned.xp, rw.floorXp, "the run keeps unscaled totals")
  winFloor(db)
  Game.abandonRun(db)
  local res = db.lastResult
  T.eq(res.result, "abandoned")
  T.eq(res.heroic, true)
  T.eq(res.xp, math.floor(math.floor(2 * rw.floorXp * ns.Progression.DEFEAT_SHARE) * 1.5))
  T.eq(res.gold, math.floor(math.floor(2 * rw.floorGold * ns.Progression.DEFEAT_SHARE) * 1.5))
  T.eq(db.profile.dungeons.westfall.heroicClears, nil, "no clear counted")
  -- the Heroic medal is listed as still to earn after a Heroic loss, never after a normal one
  local ids = {}
  for _, m in ipairs(res.medalsMissed) do ids[#ids + 1] = m.id end
  T.eq(ids[#ids], "heroic")
  T.eq(res.medalsMissed[#res.medalsMissed].desc, "Win the Heroic version")
  Game.startRun(db, "westfall", 42)
  Game.abandonRun(db)
  for _, m in ipairs(db.lastResult.medalsMissed) do T.ok(m.id ~= "heroic") end
  T.eq(db.lastResult.heroic, nil)
end)

T.test("contract: +2 per Heroic victory (medals add theirs), exactly once across reloads", function()
  local db = heroicDb("murloc")
  local p = db.profile
  p.dungeons.westfall.clears = 1 -- contracts open
  p.medals.elwynn = { cleared = true, swift = true, restricted = true }
  T.ok(Game.setContract(db, "edwin_vancleef"))
  T.eq(p.contract.need, 5)
  -- first Heroic win: +2 and +1 for the new Heroic medal
  local rw = winRun(db, "elwynn", 51, { heroic = true })
  T.eq(rw.contract.gained, 3)
  T.eq(p.contract.progress, 3)
  -- the second, saved just before its final move
  Game.startRun(db, "elwynn", 52, { heroic = true })
  for _ = 1, db.run.floors - 1 do winFloor(db) end
  local stale = Util.deepCopy(db)
  local staleRun = Util.deepCopy(db.run)
  winFloor(db)
  rw = db.lastResult
  T.eq(rw.contract.gained, 2)
  T.eq(rw.contract.completed, true)
  T.eq(p.contract, nil)
  local snapshot = Util.deepCopy(p)
  -- the commit cannot run twice
  db.run = Util.deepCopy(staleRun)
  T.eq(Game._finishRun(db, "victory", {}), nil)
  T.eq(db.profile, snapshot)
  -- a stale save whose run id was already claimed is dropped on load
  stale.profile = Util.deepCopy(snapshot)
  Game.init(stale)
  T.eq(stale.run, nil)
  T.eq(stale.profile, snapshot)
  -- a SavedVariables round trip
  local reloaded = Game.init(Util.deepCopy(db))
  T.eq(reloaded.profile, snapshot)
  T.eq(reloaded.lastResult.heroic, true)
  -- a normal victory still gives 1
  T.ok(Game.setContract(db, "hogger"))
  rw = winRun(db, "elwynn", 53)
  T.eq(rw.contract.gained, 1)
end)

T.test("a Heroic run survives a reload mid-run and keeps its modifier", function()
  local db = heroicDb()
  Game.startRun(db, "deadmines", 61, { heroic = true })
  winFloor(db)
  local copy = Game.init(Util.deepCopy(db))
  T.ok(copy.run, "resumed")
  T.eq(copy.run.heroic, true)
  T.eq(copy.run.modifier, db.run.modifier)
  T.eq(Game.moveTime(copy), Game.moveTime(db))
  -- a lost modifier is re-copied from content; a junk flag is dropped
  local broken = Util.deepCopy(db)
  broken.run.modifier = nil
  broken = Game.init(broken)
  T.eq(broken.run.modifier.key, "fog")
  local junk = Util.deepCopy(db)
  junk.run.heroic = "yes"
  junk = Game.init(junk)
  T.ok(junk.run)
  T.eq(junk.run.heroic, nil)
  T.eq(junk.run.modifier, nil)
end)

------------------------------------------------------------------------ Describe

T.test("Describe.modifier and Describe.heroic", function()
  local m = ns.Dungeons.westfall.heroic.modifier
  local line = m.name .. ": " .. m.text
  T.eq(ns.Describe.modifier("westfall"), line)
  T.eq(ns.Describe.modifier(ns.Dungeons.westfall), line)
  T.eq(ns.Describe.modifier({ heroic = true, dungeon = "westfall", modifier = Util.deepCopy(m) }), line)
  T.eq(ns.Describe.modifier({ heroic = true, dungeon = "westfall" }), line, "a result: from content")
  T.eq(ns.Describe.modifier({ dungeon = "westfall" }), "", "a normal run")
  T.eq(ns.Describe.modifier(nil), "")
  T.eq(ns.Describe.modifier("moonglade"), "")
  local h = ns.Dungeons.elwynn.heroic
  T.eq(ns.Describe.heroic("elwynn"), "Enemy HP " .. Util.fmtMult(h.hpMult) .. " and attack " .. Util.fmtMult(h.atkMult) ..
    ". XP and gold x1.5.")
  T.eq(ns.Describe.heroic({ heroic = { hpMult = 1.6, atkMult = 1.35, rewardMult = 1.5 } }),
    "Enemy HP x1.6 and attack x1.35. XP and gold x1.5.")
  T.eq(ns.Describe.heroic("moonglade"), "")
  T.eq(ns.Describe.medalDesc("deadmines", "heroic"), "Win the Heroic version")
end)

T.test("dungeonMedals: the Heroic entry says whether Heroic is open; nextGoal skips it", function()
  local db = newDb("murloc")
  local list = Game.dungeonMedals(db, "westfall")
  T.eq(#list, 4)
  T.eq(list[4].id, "heroic")
  T.eq(list[4].unlocked, false)
  T.eq(list[4].earned, false)
  T.eq(list[4].heroic, true)
  for _, k in ipairs(ns.DungeonOrder) do db.profile.medals[k] = { cleared = true, swift = true, restricted = true } end
  T.eq(Game.dungeonMedals(db, "westfall")[4].unlocked, true)
  T.ok(Game.nextGoal(db).kind ~= "medal", "an unearned Heroic medal is not a Next goal")
end)

------------------------------------------------------------------------ save v5

T.test("v4 -> v5: a v4 save mid-run is unchanged, finishes as a normal run, and Heroic opens", function()
  local db = newDb("murloc")
  local p = db.profile
  p.medals.elwynn = { cleared = true }
  p.dungeons.elwynn.clears = 1
  Game.startRun(db, "elwynn", 71)
  winFloor(db)
  db.version = 4
  db.run.heroic, db.run.modifier = nil, nil
  local saved = Util.deepCopy(db)
  local m = Game.init(Util.deepCopy(saved))
  T.eq(m.version, Save.CURRENT)
  T.ok(Save.CURRENT >= 5, "v5 or later (Revision 5 adds v6)")
  -- Wave 8: the v13 welcome (one Rested run) and the away page's caps marker are the only additions.
  local want = Util.deepCopy(saved.profile)
  want.tutorial.news_caps = true
  want.adventurerRank.rest = math.min(3 * 8 * 3600, want.adventurerRank.rest + 8 * 3600)
  T.eq(m.profile, want, "the profile gains nothing until a Heroic win")
  T.eq(m.run, saved.run, "the run is untouched")
  while m.run do winFloor(m) end
  local rw = m.lastResult
  T.eq(rw.result, "victory")
  T.eq(rw.heroic, nil)
  local d = ns.Dungeons.elwynn
  local base = #d.floors * d.rewards.floorXp + d.rewards.bossXp
  T.eq(rw.adventurerRank.rested, true, "wave 8: the migrated save's welcome Rested run")
  T.eq(rw.xp, base + math.floor(base / 2), "x1 rewards, Rested's +50%")
  T.eq(m.profile.dungeons.elwynn.heroicClears, nil)
  T.eq(Game.heroicUnlocked(m, "elwynn"), true)
  T.ok(Game.startRun(m, "elwynn", 72, { heroic = true }))
  -- a v4 run carrying stray heroic fields (impossible from a v4 build) stays normal
  local odd = Util.deepCopy(saved)
  odd.run.heroic, odd.run.modifier = true, { key = "fog" }
  odd = Game.init(odd)
  T.eq(odd.run.heroic, nil)
  T.eq(odd.run.modifier, nil)
  -- repair keeps heroic progress clean
  local r = Util.deepCopy(saved)
  r.version = 5
  r.profile.dungeons.elwynn.heroicClears = "3"
  r.profile.dungeons.elwynn.heroicBest = 12.7
  r = Game.init(r)
  T.eq(r.profile.dungeons.elwynn.heroicClears, 3)
  T.eq(r.profile.dungeons.elwynn.heroicBest, 12)
end)


T.test("scorched: Westfall Heroic skyfall drops Heal orbs at half rate, normal runs unchanged", function()
  local w = ns.Combat.skyfallWeights({ heroic = true, modifier = { key = "scorched", heal = 0.5 } })
  T.eq(w.heal, 0.5)
  T.eq(w.fire, 1)
  T.eq(w.blight, nil)
  T.eq(ns.Combat.skyfallWeights({ heroic = false }), nil)
  -- Over many refills, heal share is about half of an ordinary orb's.
  local rng = ns.RNG.new(4)
  local counts = {}
  for _ = 1, 4000 do
    local t = rng:pickWeighted(ns.Board.ALL_TYPES, w)
    counts[t] = (counts[t] or 0) + 1
  end
  T.ok(counts.heal < counts.fire * 0.65 and counts.heal > counts.fire * 0.35, "heal about half as common")
end)
