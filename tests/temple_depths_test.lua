local T, ns = ...
local Game, Run, Stages = ns.Game, ns.Run, ns.Stages

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  return db
end

local function onFloor(key, floor, opts)
  local db = newDb()
  db.profile.dungeons[key] = { unlocked = true, clears = opts and opts.heroic and 1 or 0 }
  Stages.markCleared(db.profile.dungeons[key], key)
  db.profile.medals[key] = { cleared = opts and opts.heroic or nil }
  local run = assert(Game.startRun(db, key, 92, opts))
  run.floor = floor
  Run.spawnFloor(run, ns.RNG.new(92), {}, run.firstClear)
  run.hp, run.maxHp = 100000, 100000
  for _, e in ipairs(run.enemies) do e.cd = 99 end
  return db, run
end

local function event(events, name, key)
  for _, e in ipairs(events) do if e.type == name and (not key or e.key == key) then return e end end
end

local function move(db, kind)
  local boards = {
    nature = { "NNIFLD", "IINHLF" }, -- The swap makes both Nature and Frost.
    frost = { "IIFLDH", "DHINFL" },
    holy = { "LLFLLI", "DHLNFI" },
    heal = { "HHFLDI", "DLHNFI" },
  }
  local rows = boards[kind] or { "FINLDH", "DHLNFI" }
  db.run.board = ns.Board.fromRows({ rows[1], rows[2], "LFHDIN", "INDHLF", "NDIFHL" })
  db.run.status.noSkyfall = { turns = 1 }
  return assert(Game.submitMove(db, kind and { 9, 3 } or { 1, 2 }))
end

local function strike(db)
  local lead = db.run.team[1]
  lead.active, lead.cd, lead.atk = "coin_operated", 0, 100000
  local ok, events = Game.useActive(db, 1)
  T.ok(ok)
  return events
end

T.test("#92: repair follows the chain, does not pay rewards and leaves the save schema alone", function()
  local db = newDb()
  local p = db.profile
  local predecessor
  for _, key in ipairs(ns.DungeonOrder) do
    if ns.Dungeons[key].unlock == "sunken_temple" then predecessor = key end
  end
  T.ok(predecessor)
  p.dungeons[predecessor] = { unlocked = true, clears = 0 }
  Game.init(db)
  T.eq(p.dungeons.sunken_temple, nil)
  p.dungeons[predecessor].clears = 1
  local before = ns.Util.deepCopy(p)
  Game.init(db)
  T.eq(db.version, 13)
  T.eq(p.dungeons.sunken_temple, { unlocked = true, clears = 0 })
  T.eq(Stages.frontier(p, "sunken_temple").key, "statue_circle")
  T.eq(p.dungeons.blackrock_depths, nil)
  T.eq({ p.economy, p.items, p.medals }, { before.economy, before.items, before.medals })
  p.dungeons.sunken_temple.clears = 1
  Game.init(db)
  T.eq(Stages.frontier(p, "blackrock_depths").key, "detention_block")
  T.eq(Game.init(ns.Util.deepCopy(db)).profile, p)
end)

T.test("#92: the statue circle needs ordered matches on distinct moves and holds even after the sentry dies", function()
  local db, run = onFloor("sunken_temple", 2, { stage = "statue_circle" })
  T.eq(#run.enemies, 1)
  T.eq(event(move(db, "holy"), "endgameClock"), nil)
  run.enemies[1].hp = 1
  T.eq(event(strike(db), "floorClear"), nil)
  T.ok(run.enemies[1].dead)
  move(db, "nature")
  T.eq(run.endgame.step, 1, "a Nature and Frost move lights only the Nature statue")
  db = Game.init(ns.Util.deepCopy(db))
  run = db.run
  T.eq(run.endgame.step, 1)
  T.eq(event(move(db, "holy"), "endgameClock"), nil)
  T.eq(event(move(db, "frost"), "endgameClock").step, 2)
  local arrival = event(move(db, "holy"), "reinforcements")
  T.eq(arrival.joined[1].enemy.key, "atalalarion")
  T.eq(run.enemies[2].cd, run.enemies[2].cdMax)
  T.eq(event(move(db, "holy"), "reinforcements"), nil)
end)

T.test("#92: defeat Dagran on the Heroic deadline to spare Moira", function()
  local db, run = onFloor("blackrock_depths", 5, { heroic = true })
  move(db)
  move(db)
  run.enemies[1].hp = 1
  local events = move(db, "frost")
  T.ok(event(events, "moiraLeaves"))
  T.eq(event(events, "enemyEnters"), nil)
  T.eq(db.lastResult.result, "victory")
end)

T.test("#92: Hakkar's blood bursts at its cap and Heal clears it even at full HP", function()
  for _, heroic in ipairs({ false, true }) do
    local db, run = onFloor("sunken_temple", 6, { heroic = heroic })
    local cap = heroic and 2 or 3
    local intent = run.enemies[1].intent
    for i = 1, cap - 1 do
      T.eq(event(move(db), "enemyAction", "temple_blood_burst"), nil)
      T.eq(run.endgame.step, i)
    end
    run.hp = run.maxHp
    T.eq(event(move(db, "heal"), "endgameClock").step, 0)
    for _ = 1, cap - 1 do move(db) end
    local burst = event(move(db), "enemyAction", "temple_blood_burst")
    T.ok(burst and burst.hp < burst.hpBefore)
    T.eq(run.endgame.step, 0)
    T.eq(run.enemies[1].intent, intent)
  end
end)

T.test("#92: Heroic Hakkar and Incendius open with Fire absorb", function()
  for _, setup in ipairs({ { "sunken_temple", 6 }, { "blackrock_depths", 4 } }) do
    local _, normal = onFloor(setup[1], setup[2])
    local _, heroic = onFloor(setup[1], setup[2], { heroic = true })
    T.eq(normal.enemies[1].status.absorb, nil)
    T.eq(heroic.enemies[1].status.absorb, { attr = "fire", turns = 2 })
  end
end)

T.test("#92: the Ring draws one seeded boss from the pool, then reload preserves the challenger", function()
  local db, run = onFloor("blackrock_depths", 2)
  local seen = {}
  for seed = 1, 15 do
    local events = {}
    Run.spawnFloor(run, ns.RNG.new(seed * 70133), events, true)
    T.ok(event(events, "floorStart").ring)
    T.eq(#run.enemies, 1)
    T.ok(run.enemies[1].boss)
    seen[run.enemies[1].key] = true
  end
  for _, key in ipairs(ns.Dungeons.blackrock_depths.floors[2].bossPool) do T.ok(seen[key]) end
  local reloaded = Game.init(ns.Util.deepCopy(db))
  T.eq(reloaded.run.enemies, run.enemies)
  T.eq(reloaded.run.rng, run.rng)
end)

T.test("#92: Moira waits out of reach, then heals Dagran on the deadline and acts on later turns", function()
  for _, heroic in ipairs({ false, true }) do
    local db, run = onFloor("blackrock_depths", 5, { heroic = heroic })
    local deadline = heroic and 3 or 5
    local emperor, moira = run.enemies[1], run.enemies[2]
    emperor.hp = math.floor(emperor.maxHp * 0.6)
    moira.cd = moira.cdMax
    T.eq(ns.Combat.targetable(moira), false)
    Game.setTarget(db, 2)
    T.eq(run.target, nil)
    for _ = 1, deadline - 1 do T.eq(event(move(db), "enemyEnters"), nil) end
    db = Game.init(ns.Util.deepCopy(db))
    run = db.run
    local before = run.enemies[1].hp
    local enters = event(move(db), "enemyEnters")
    T.eq(enters.emperorHp, before + math.floor(run.enemies[1].maxHp * 0.22))
    T.eq(run.enemies[2].cd, moira.cdMax)
    T.eq(ns.Combat.targetable(run.enemies[2]), true)
    T.eq(event(move(db), "enemyEnters"), nil)
  end
end)

T.test("#92: a finishing blow before Moira steps in spares her and pays the two finale trophies once", function()
  local db, run = onFloor("blackrock_depths", 5)
  run.endgame.step = 4
  run.enemies[1].hp = 1
  local events = strike(db)
  T.ok(event(events, "moiraLeaves"))
  T.eq(event(events, "enemyEnters"), nil)
  T.eq(db.lastResult.result, "victory")
  T.eq(db.profile.items.imperial_seal, 1)
  T.eq(db.profile.items.ember_of_incendius, 1)
  assert(Game.startRun(db, "blackrock_depths", 93))
  Game._finishRun(db, "victory", {})
  T.eq(db.profile.items.imperial_seal, 1)
  T.eq(db.profile.items.ember_of_incendius, 1)
  for _, key in ipairs({ "emperor_thaurissan", "lord_incendius", "shade_eranikus" }) do
    local def = ns.Creatures[key]
    T.eq(ns.Creatures[def.evolvesTo].maxLevel, 50)
    T.eq(ns.Latent.slots({ key = def.evolvesTo }), 6)
    T.ok(ns.AssetIds.creatures[key].display)
    T.eq(ns.Items[def.evolveItem].kind, "trophy")
    if key == "shade_eranikus" then
      db.profile.dungeons.sunken_temple = { unlocked = true, clears = 0 }
      Stages.markCleared(db.profile.dungeons.sunken_temple, "sunken_temple")
      assert(Game.startRun(db, "sunken_temple", 94))
      Game._finishRun(db, "victory", {})
    end
    local uid = ns.Profile.addCreature(db.profile, key, 0)
    db.profile.collection[uid].level = 40
    db.profile.gold = 10000
    T.eq(Game.evolve(db, uid), true)
    T.eq(db.profile.collection[uid].key, def.evolvesTo)
    T.eq(db.profile.items[def.evolveItem], 0)
  end
end)
