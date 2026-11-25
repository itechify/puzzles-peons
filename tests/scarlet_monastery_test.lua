local T, ns = ...
-- The Scarlet Monastery (#85): the four wings in the chain after Gnomeregan, their content (verified displays, the
-- recruits, their trophy forms and the 4-star pair), Scarlet Zeal, waiting enemies and Scarlet Resurrection (the
-- Cathedral's two-phase fight), Herod's Whirlwind, the save repair and the one-time Candles they add.
local Game, Board, Stages, Util, Combat, RNG = ns.Game, ns.Board, ns.Stages, ns.Util, ns.Combat, ns.RNG

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
-- A board with no ready match, and a drag that makes none (a move that deals no damage at all).
local QUIET = { "FDLHNI", "DLHNIF", "LHNIFD", "HNIFDL", "NIFDLH" }
local QUIET_PATH = { 1, 2 }
local WINGS = { "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral" }

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function camel(key)
  return (key:gsub("_(%w)", function(c) return c:upper() end))
end

local function ofType(events, t)
  local out = {}
  for _, ev in ipairs(events) do if ev.type == t then out[#out + 1] = ev end end
  return out
end

-- The next move kills the floor (one enemy at 1 HP, the rest dead, a 3-combo board).
local function winFloor(db)
  local first = true
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then
      if first and not e.waiting then e.hp, e.def, e.status, first = 1, 0, {}, false
      else e.dead, e.hp = true, 0 end
    end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

-- A move that hurts nobody. Enemies keep their countdowns unless `calm` is set (then they never act).
local function quietMove(db, calm)
  if calm then for _, e in ipairs(db.run.enemies) do e.cd = 99 end end
  db.run.hp = db.run.maxHp
  db.run.board = Board.fromRows(QUIET)
  return Game.submitMove(db, QUIET_PATH)
end

-- A move whose 3-combo kills exactly the enemy at index i (set to 1 HP and targeted); the others are untouched.
local function killOne(db, i)
  local e = db.run.enemies[i]
  e.hp, e.def, e.status = 1, 0, {}
  for j, o in ipairs(db.run.enemies) do
    if j ~= i and not o.dead then o.hp, o.maxHp = 10 ^ 9, 10 ^ 9 end
  end
  db.run.target = i
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

-- A main-stage run of `dungeon` brought to its last floor.
local function atLastFloor(db, dungeon, opts)
  db.profile.dungeons[dungeon] = db.profile.dungeons[dungeon] or { unlocked = true, clears = 0 }
  db.profile.dungeons[dungeon].unlocked = true
  T.openStages(db.profile)
  assert(Game.startRun(db, dungeon, 11, opts))
  while db.run and db.run.floor < #ns.Dungeons[dungeon].floors do winFloor(db) end
  db.run.maxHp, db.run.hp = 10 ^ 9, 10 ^ 9 -- a team that outlasts any test
  return db.run
end

local function indexOf(run, key)
  for i, e in ipairs(run.enemies) do if e.key == key then return i end end
end

------------------------------------------------------------------------ the chain and the content

T.test("chain: Gnomeregan opens the Graveyard, then the Library, the Armory and the Cathedral, from 31 to 36", function()
  T.eq(ns.Dungeons.gnomeregan.unlock, "scarlet_graveyard")
  local levels = { 31, 32, 34, 36 }
  local start
  for i, k in ipairs(ns.DungeonOrder) do if k == "scarlet_graveyard" then start = i end end
  for i, key in ipairs(WINGS) do
    local d = ns.Dungeons[key]
    T.eq(ns.DungeonOrder[start + i - 1], key, key .. " in the chain")
    T.eq(d.order, start + i - 1, key .. " order")
    T.eq(d.recommended, levels[i], key .. " level")
    T.ok(d.hard, key .. " is tuned against evolved teams")
    T.eq(d.zeal, { per = 0.15 }, key .. " has Scarlet Zeal")
    T.eq(d.unlock, WINGS[i + 1] or "razorfen_downs", key .. " opens the next wing (the Cathedral: #86's Razorfen Downs)")
    for _, s in ipairs(Stages.list(key)) do
      if not s.main then
        T.ok(s.recommended <= d.recommended and s.recommended >= levels[i] - 1, key .. ": " .. s.key .. " level")
        T.ok(#s.floors == 3, s.key .. " has three floors")
      end
    end
    T.eq(#d.floors, 5, key .. " main stage")
    T.ok(ns.Items[d.rewards.trophy] and ns.Items[d.rewards.trophy].kind == "trophy", key .. " trophy")
    T.ok(d.heroic and d.heroic.recommended == d.recommended + 1, key .. " Heroic one level up")
  end
  T.eq(#Stages.list("scarlet_armory"), 2, "the Armory has one lead-up stage")
end)

T.test("content: every enemy and form stands on a verified display; the Scarlet humans are HD", function()
  local n = 0
  for key, e in pairs(ns.Enemies) do
    local a = ns.AssetIds.creatures[camel(e.asset)]
    local mine = false
    for _, w in ipairs(WINGS) do
      for _, s in ipairs(Stages.list(w)) do
        for _, f in ipairs(s.floors or ns.Dungeons[w].floors) do
          if f.boss == key or f.elite == key then mine = true end
          for _, list in ipairs({ f.pool or {}, f.adds or {}, f.waiting or {} }) do
            for _, k in ipairs(list) do if k == key then mine = true end end
          end
        end
      end
    end
    if mine then
      n = n + 1
      T.ok(a and type(a.display) == "number", key .. " has a verified display")
      if e.family == "scarlet" then T.ok(a.model:find("human\\", 1, true), key .. " is an HD human") end
      if e.boss and e.recruit then
        T.ok(key == "scarlet_commander_mograine" or key == "high_inquisitor_whitemane", key .. ": only the pair recruits")
      end
    end
  end
  T.eq(n, 32, "32 enemies")
  for _, key in ipairs({ "scarlet_cavalier", "scarlet_high_clerist", "scarlet_praetorian", "grand_commander_mograine",
    "grand_inquisitor_whitemane" }) do
    T.ok(ns.AssetIds.creatures[camel(ns.Creatures[key].asset)], key .. " form display")
  end
  T.eq(ns.AssetIds.creatures.highInquisitorWhitemane.model, "character\\human\\female\\humanfemale_hd.m2")
  T.eq(ns.AssetIds.creatures.herod.model, "character\\human\\male\\humanmale_hd.m2")
end)

T.test("content: one 2-star recruit a wing, each evolved by its wing's trophy; the Cathedral's pair is 4-star", function()
  local recruits = { scarlet_graveyard = { "scarlet_sentry", "scarlet_cavalier", "fire" },
    scarlet_library = { "scarlet_adept", "scarlet_high_clerist", "holy" },
    scarlet_armory = { "scarlet_myrmidon", "scarlet_praetorian", "frost" } }
  for wing, r in pairs(recruits) do
    local c, e, form = ns.Creatures[r[1]], ns.Enemies[r[1]], ns.Creatures[r[2]]
    T.eq(c.rarity, 2, r[1])
    T.eq(c.attr, r[3], r[1] .. " colour")
    T.eq(e.attr, c.attr, r[1] .. " matches the enemy it drops from")
    T.eq(e.recruit, r[1])
    T.eq(e.dropRate, 0.15)
    T.eq(c.evolveItem, ns.Dungeons[wing].rewards.trophy, r[1] .. " evolves with " .. wing .. "'s trophy")
    T.eq(c.evolvesTo, r[2])
    T.eq(form.rarity, 3)
    T.eq(form.evolvedFrom, r[1])
    T.eq(c.family, "scarlet")
  end
  local rw = ns.Dungeons.scarlet_cathedral.rewards
  T.eq({ rw.trophy, rw.trophy2 }, { "mograines_might", "whitemanes_chapeau" })
  for base, form in pairs({ scarlet_commander_mograine = "grand_commander_mograine",
    high_inquisitor_whitemane = "grand_inquisitor_whitemane" }) do
    T.eq(ns.Creatures[base].rarity, 3, base)
    T.eq(ns.Creatures[base].evolvesTo, form)
    T.eq(ns.Creatures[form].rarity, 4, form)
    T.eq(ns.Progression.maxLevel(form), 50, form .. " cap")
    T.eq(ns.Latent.slots({ key = form }), 6, form .. " latent slots")
  end
  -- The pair leads together: his ATK, her HP and RCV, both for the Scarlet family, and under the x8 cap together.
  local g = ns.Leaders.grand_commander
  T.eq(g.effects[2].family, "scarlet")
  T.eq(ns.Leaders.grand_inquisitor.effects[1].rcv, 1.6)
end)

------------------------------------------------------------------------ Scarlet Zeal

T.test("zeal: a Scarlet enemy hits 15% harder for every other Scarlet enemy standing, and the intent shows it", function()
  local run = { dungeon = "scarlet_cathedral", enemies = {} }
  for k = 1, 3 do run.enemies[k] = ns.Run.makeEnemy("scarlet_centurion", 1) end
  run.enemies[4] = ns.Run.makeEnemy("high_inquisitor_fairbanks", 1) -- undead: neither counts nor gains
  T.eq(Combat.zealMult(run, run.enemies[1]), 1.3)
  T.eq(Combat.zealMult(run, run.enemies[4]), 1)
  run.enemies[2].dead = true
  T.near(Combat.zealMult(run, run.enemies[1]), 1.15)
  run.enemies[3].waiting = "x"
  T.eq(Combat.zealMult(run, run.enemies[1]), 1, "a waiting enemy does not count")
  -- Elsewhere it is x1, and the Cathedral's Heroic doubles it.
  T.eq(Combat.zealMult({ dungeon = "gnomeregan", enemies = run.enemies }, run.enemies[1]), 1)
  run.enemies[3].waiting = nil
  T.near(Combat.zealMult({ dungeon = "scarlet_cathedral", heroic = true, modifier = { key = "zealous", per = 0.3 },
    enemies = run.enemies }, run.enemies[1]), 1.3)
end)

T.test("zeal: when a Scarlet enemy falls the others' intents drop at once, with no RNG", function()
  local db = newDb()
  db.profile.dungeons.scarlet_library = { unlocked = true, clears = 0 }
  T.openStages(db.profile)
  assert(Game.startRun(db, "scarlet_library", 3))
  local run = db.run
  -- Floor 1: two Scarlet enemies (Adepts, Monks, Gallants): each at x1.15.
  T.eq(#run.enemies, 2)
  for _, e in ipairs(run.enemies) do
    T.eq(e.intent.zeal, 1.15, e.key .. " zeal")
    local spec = ns.EnemyActions[e.intent.key]
    if spec.action == "attack" then T.eq(e.intent.amount, math.floor(e.atk * 1.15 * (spec.mult or 1) + 0.5)) end
  end
  local evs = killOne(db, 1)
  local other = db.run.enemies[2]
  T.eq(other.intent.zeal, nil, "alone, no zeal")
  local refreshed = false
  for _, ev in ipairs(ofType(evs, "intent")) do if ev.enemy == 2 and ev.intent.zeal == nil then refreshed = true end end
  T.ok(refreshed, "an intent event tells the view")
  local spec = ns.EnemyActions[other.intent.key]
  if spec.action == "attack" then T.eq(other.intent.amount, math.floor(other.atk * (spec.mult or 1) + 0.5)) end
  -- The refresh itself draws nothing.
  local state = db.run.rng
  Combat.refreshZeal(db.run, {})
  T.eq(db.run.rng, state)
end)

T.test("zeal is a strict no-op elsewhere: the same events and RNG as before", function()
  local db = newDb()
  db.profile.dungeons.gnomeregan = { unlocked = true, clears = 0 }
  T.openStages(db.profile)
  assert(Game.startRun(db, "gnomeregan", 4))
  for _, e in ipairs(db.run.enemies) do T.eq(e.intent.zeal, nil) end
  local before = #db.run.enemies
  local evs = quietMove(db, true)
  T.eq(#ofType(evs, "enemyEnters"), 0)
  T.eq(#db.run.enemies, before)
  T.eq(Combat.zealPer(db.run), nil)
end)

------------------------------------------------------------------------ the Cathedral's two phases

T.test("Whitemane waits at the altar: out of reach, not counting down, while Mograine stands", function()
  local db = newDb()
  local run = atLastFloor(db, "scarlet_cathedral")
  T.eq(#run.enemies, 2)
  local m, w = indexOf(run, "scarlet_commander_mograine"), indexOf(run, "high_inquisitor_whitemane")
  T.eq(run.enemies[w].waiting, "scarlet_commander_mograine")
  T.ok(not Combat.targetable(run.enemies[w]), "out of reach")
  T.eq(Combat.currentTarget(run), m)
  Game.setTarget(db, w)
  T.eq(run.target, nil, "she cannot be targeted")
  T.eq(run.enemies[w].intent.key, "scarlet_resurrection")
  T.eq(run.enemies[m].intent.zeal, nil, "a waiting Whitemane gives Mograine no zeal")
  T.eq(run.enemies[w].intent.zeal, nil, "and takes none while she waits")
  local cd = run.enemies[w].cd
  local evs = quietMove(db)
  T.eq(db.run.enemies[w].cd, cd, "no countdown while she waits")
  for _, ev in ipairs(ofType(evs, "countdown")) do T.ok(ev.enemy ~= w, "no countdown event for her") end
  for _, ev in ipairs(ofType(evs, "enemyAction")) do T.ok(ev.enemy ~= w, "she does not act") end
end)

T.test("Mograine falls, Whitemane steps in, and two moves later Scarlet Resurrection raises him at half HP", function()
  local db = newDb()
  local run = atLastFloor(db, "scarlet_cathedral")
  local m, w = indexOf(run, "scarlet_commander_mograine"), indexOf(run, "high_inquisitor_whitemane")
  local evs = killOne(db, m)
  run = db.run
  T.ok(run, "the floor is not cleared")
  local enters = ofType(evs, "enemyEnters")
  T.eq(#enters, 1)
  T.eq(enters[1].enemy, w)
  T.eq(enters[1].intent.key, "scarlet_resurrection")
  T.eq(run.enemies[w].waiting, nil)
  T.ok(Combat.targetable(run.enemies[w]), "she can be hit now")
  T.eq(run.enemies[w].cd, 2, "her countdown did not tick on the move she arrived")
  -- The first defeat rolled Mograine's first-clear drop.
  T.eq(run.earned.drops, { "scarlet_commander_mograine" })
  run.enemies[w].hp = run.enemies[w].maxHp
  quietMove(db)
  T.eq(db.run.enemies[w].cd, 1)
  T.ok(db.run.enemies[m].dead, "still down")
  local evs2 = quietMove(db)
  run = db.run
  local rise
  for _, ev in ipairs(ofType(evs2, "enemyAction")) do if ev.action == "revive" then rise = ev end end
  T.ok(rise, "Scarlet Resurrection landed")
  T.eq(rise.enemy, w)
  T.eq(rise.target, m)
  local mo = run.enemies[m]
  T.eq(mo.dead, false)
  T.eq(mo.hp, math.floor(mo.maxHp * 0.5 + 0.5))
  T.eq(mo.risen, true)
  T.eq(mo.recruit, nil, "he drops nothing a second time")
  T.ok(mo.intent and mo.intent.key == "mograine_strike", "a fresh intent from the top of his pattern")
  T.eq(mo.intent.zeal, 1.15, "both stand: zeal")
  T.eq(rise.intent.key, "mograine_strike")
  -- Whitemane turns to her second pattern: Deep Sleep first.
  T.eq(run.enemies[w].intent.key, "deep_sleep")
  -- He rises once: killed again, he stays down, and the floor clears with both.
  killOne(db, m)
  T.ok(db.run.enemies[m].dead)
  for _ = 1, 6 do quietMove(db, true) end
  T.ok(db.run.enemies[m].dead, "no second resurrection")
  killOne(db, w)
  T.eq(db.run, nil, "the run is won")
  T.eq(db.lastResult.result, "victory")
  local items = T.noIdols(db.lastResult.items)
  T.eq(items, { "mograines_might", "whitemanes_chapeau" }, "both trophies on the first clear")
  local got = {}
  for _, r in ipairs(db.lastResult.recruits or {}) do got[r.key] = true end
  T.ok(got.scarlet_commander_mograine and got.high_inquisitor_whitemane, "both bosses recruited on the first clear")
end)

T.test("kill Whitemane before her countdown ends and Mograine stays down", function()
  local db = newDb()
  local run = atLastFloor(db, "scarlet_cathedral")
  local m, w = indexOf(run, "scarlet_commander_mograine"), indexOf(run, "high_inquisitor_whitemane")
  killOne(db, m)
  local evs = killOne(db, w)
  T.eq(db.run, nil, "the floor clears and the run is won")
  for _, ev in ipairs(ofType(evs, "enemyAction")) do T.ok(ev.action ~= "revive", "no resurrection") end
  T.eq(db.lastResult.result, "victory")
end)

T.test("an active that kills Mograine also brings Whitemane in", function()
  local db = newDb()
  local run = atLastFloor(db, "scarlet_cathedral")
  local m, w = indexOf(run, "scarlet_commander_mograine"), indexOf(run, "high_inquisitor_whitemane")
  run.enemies[m].hp, run.enemies[m].def, run.enemies[m].status = 1, 0, {}
  local member = run.team[1]
  member.active, member.cd, member.bound = "savage_rend", 0, 0
  local ok, evs = Game.useActive(db, 1)
  T.ok(ok, tostring(evs))
  T.ok(db.run.enemies[m].dead, "the strike killed him")
  T.eq(#ofType(evs, "enemyEnters"), 1)
  T.eq(db.run.enemies[w].waiting, nil)
  T.eq(db.run.enemies[w].arrived, db.run.turn)
end)

T.test("a waiting enemy takes nothing: a skill that hits every enemy and a mass attack pass it by", function()
  local db = newDb()
  local run = atLastFloor(db, "scarlet_cathedral")
  local m, w = indexOf(run, "scarlet_commander_mograine"), indexOf(run, "high_inquisitor_whitemane")
  local member = run.team[1]
  member.active, member.cd, member.bound = "megavolt", 0, 0
  T.eq(ns.Actives.megavolt.effects[1].kind, "gravity")
  assert(Game.useActive(db, 1))
  T.ok(db.run.enemies[m].hp < db.run.enemies[m].maxHp, "Mograine took the hit")
  T.eq(db.run.enemies[w].hp, db.run.enemies[w].maxHp, "Whitemane did not")
  -- A mass attack hits every targetable enemy: not her.
  local events = {}
  local hit = {}
  for i, e in ipairs(db.run.enemies) do if Combat.targetable(e) then hit[#hit + 1] = i end end
  T.eq(hit, { m })
  Combat.applyAttacks(db.run, { total = 0, combos = {}, byType = {} }, RNG.new(1), events)
  T.eq(db.run.enemies[w].hp, db.run.enemies[w].maxHp)
end)

T.test("waiting, arrival and a rising survive a /reload; a malformed record is dropped", function()
  local db = newDb()
  local run = atLastFloor(db, "scarlet_cathedral")
  local w = indexOf(run, "high_inquisitor_whitemane")
  local back = Game.init(Util.deepCopy(db))
  T.eq(back.run.enemies[w].waiting, "scarlet_commander_mograine")
  local bad = Util.deepCopy(db)
  bad.run.enemies[w].waiting = 7
  bad.run.enemies[w].arrived = "soon"
  bad.run.enemies[w].risen = "yes"
  local fixed = Game.init(bad).run.enemies[w]
  T.eq({ fixed.waiting, fixed.arrived, fixed.risen }, { nil, nil, nil })
end)

------------------------------------------------------------------------ Herod

T.test("Herod: Whirlwind is a 3-turn telegraph that hits three times and leaves orbs spinning", function()
  local spec = ns.EnemyActions.herod_whirlwind
  T.eq({ spec.action, spec.hits, spec.cd, spec.spin }, { "attack", 3, 3, 4 })
  local db = newDb()
  local run = atLastFloor(db, "scarlet_armory")
  local h = indexOf(run, "herod")
  local herod = run.enemies[h]
  herod.override = "herod_whirlwind"
  Combat.setNextIntent(run, herod, RNG.new(3))
  T.eq(herod.cd, 3, "a 3-turn countdown")
  T.eq(herod.intent.hits, 3)
  T.eq(herod.intent.spin, 4)
  for _ = 1, 2 do quietMove(db) end
  db.run.hp = db.run.maxHp * 100
  db.run.maxHp = db.run.hp
  local evs = quietMove(db)
  local whirl
  for _, ev in ipairs(ofType(evs, "enemyAction")) do if ev.key == "herod_whirlwind" then whirl = ev end end
  T.ok(whirl, "it landed")
  T.eq(#whirl.hits, 3)
  T.eq(#whirl.spun, 4, "four cells spin")
  T.ok(db.run.board.spin, "the board has spinners")
end)

T.test("Herod's trainees wait at the back and rush in when he falls", function()
  local db = newDb()
  local run = atLastFloor(db, "scarlet_armory")
  T.eq(#run.enemies, 3)
  local h = indexOf(run, "herod")
  local waiting = 0
  for _, e in ipairs(run.enemies) do if e.waiting == "herod" then waiting = waiting + 1 end end
  T.eq(waiting, 2)
  T.eq(run.enemies[h].intent.zeal, nil, "waiting trainees give Herod no zeal")
  local evs = killOne(db, h)
  T.eq(#ofType(evs, "enemyEnters"), 2)
  T.ok(db.run, "the trainees still have to be beaten")
  for i, e in ipairs(db.run.enemies) do
    if i ~= h then T.eq(e.intent.zeal, 1.15, "the trainees zeal each other") end
  end
end)

------------------------------------------------------------------------ saves and Candles

T.test("repair: a save that cleared Gnomeregan finds the Graveyard open at its first stage, nothing granted", function()
  local db = newDb()
  db.profile.dungeons.gnomeregan = { unlocked = true, clears = 2 }
  db.profile.dungeons.scarlet_graveyard = nil
  local gold = db.profile.gold
  local m = Game.init(Util.deepCopy(db))
  T.eq(m.profile.dungeons.scarlet_graveyard, { unlocked = true, clears = 0 })
  T.eq(m.profile.gold, gold)
  T.eq(Stages.frontier(m.profile, "scarlet_graveyard").key, "chapel_graves")
  T.eq(ns.Profile.isUnlocked(m.profile, "scarlet_library"), false)
  -- Not cleared: closed.
  local fresh = newDb()
  fresh.profile.dungeons.gnomeregan = { unlocked = true, clears = 0 }
  T.eq(ns.Profile.isUnlocked(Game.init(fresh).profile, "scarlet_graveyard"), false)
end)

T.test("the Scarlet Monastery adds 35 one-time Candles: 7 lead-up stages, 4 first clears and 16 medals", function()
  local stages, firstClears, medals = 0, 0, 0
  for _, key in ipairs(WINGS) do
    local d = ns.Dungeons[key]
    stages = stages + (#Stages.list(key) - 1) * Stages.FIRST_CLEAR_CANDLES
    firstClears = firstClears + ns.Economy.SOURCES.firstClear.amount
    for _ in pairs(d.medals) do medals = medals + ns.Economy.SOURCES.medal.amount end
    if d.heroic.medal then medals = medals + ns.Economy.SOURCES.medal.amount end
  end
  T.eq({ stages, firstClears, medals, stages + firstClears + medals }, { 7, 12, 16, 35 })
end)
