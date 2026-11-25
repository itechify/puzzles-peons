local T, ns = ...
local Board, Game, Run, Stages = ns.Board, ns.Game, ns.Run, ns.Stages

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  return db
end

local function onFloor(key, floor, opts)
  local db = newDb()
  db.profile.dungeons[key] = { unlocked = true, clears = opts and opts.heroic and 1 or 0 }
  Stages.markCleared(db.profile.dungeons[key], key)
  if opts and opts.heroic then db.profile.medals[key] = { cleared = true } end
  local run = assert(Game.startRun(db, key, 86, opts))
  run.floor = floor
  Run.spawnFloor(run, ns.RNG.new(86), {}, run.firstClear)
  run.hp, run.maxHp = 100000, 100000
  return db, run
end

local function event(events, key)
  for _, entry in ipairs(events) do if entry.type == key then return entry end end
end

local function move(db, ring)
  local run = db.run
  run.board = Board.fromRows({
    ring and "LLFLLI" or "FINLDH",
    "DHLNFI",
    "LFHDIN",
    "INDHLF",
    "NDIFHL",
  })
  run.status.noSkyfall = { turns = 1 }
  return Game.submitMove(db, ring and { 9, 3 } or { 1, 2 })
end

T.test("#86: v13 repair opens the next first stage without paying or resetting progress", function()
  local db = newDb()
  local p = db.profile
  -- Wave 9: the Scarlet Cathedral (#85) is the Downs' predecessor in the merged chain.
  p.dungeons.scarlet_cathedral = { unlocked = true, clears = 0 }
  T.eq(Game.init(db).profile.dungeons.razorfen_downs, nil)
  p.dungeons.scarlet_cathedral.clears = 1
  local before = ns.Util.deepCopy(p)
  db = Game.init(db)
  p = db.profile
  T.eq(db.version, 13)
  T.eq(p.dungeons.razorfen_downs, { unlocked = true, clears = 0 })
  T.eq(Stages.frontier(p, "razorfen_downs").key, "the_gong")
  T.eq(p.dungeons.uldaman, nil)
  T.eq(p.gold, before.gold)
  T.eq(p.economy, before.economy)
  T.eq(p.items, before.items)
  T.eq(p.medals, before.medals)
  T.eq(Game.init(ns.Util.deepCopy(db)).profile, p)
  p.dungeons.razorfen_downs.clears = 1
  T.eq(Game.init(db).profile.dungeons.uldaman, { unlocked = true, clears = 0 })
end)

T.test("#86: Uldaman stays a Next and replay goal until won", function()
  local db = newDb()
  local p = db.profile
  for _, key in ipairs(ns.DungeonOrder) do
    if key == ns.Dungeons.uldaman.unlock then break end -- #91: Uldaman opens Zul'Farrak; #92: leave it locked.
    p.dungeons[key] = { unlocked = true, clears = key == "uldaman" and 0 or 1 }
    Stages.markCleared(p.dungeons[key], key)
  end
  p.gold = 0
  for _, entry in pairs(p.collection) do entry.level = 28 end
  local ctx = ns.Goals.context(db)
  T.eq(ctx.frontier.key, "uldaman")
  T.eq(ctx.frontier.stage.main, true)
  T.ok(ns.Goals.farBehind(ctx))
  T.eq(ns.Goals.replayGoal(db).kind, "replay")
  for _, entry in pairs(p.collection) do entry.level = 40 end
  local nextGoal = Game.nextGoal(db)
  T.eq(nextGoal.target, "uldaman")
  T.eq(nextGoal.text, "Clear Uldaman to open Zul'Farrak.")
  p.dungeons.uldaman.clears = 1
  T.eq(ns.Goals.context(db).frontier.unlocks, "zul_farrak")
  Game.init(db) -- #92: the new chain link opens even for a save that already cleared Uldaman.
  T.eq(ns.Goals.context(db).frontier.key, ns.Dungeons.uldaman.unlock)
  for _, key in ipairs({ "zul_farrak", "maraudon", "sunken_temple", "blackrock_depths" }) do -- #91, #92 (wave 10 merge)
    p.dungeons[key] = { unlocked = true, clears = 1 }
  end
  T.eq(ns.Goals.context(db).frontier, nil)
end)

T.test("#86: only main wins open the next dungeon, each boss trophy evolves with the four-star caps", function()
  local db = newDb()
  -- Wave 9: the Scarlet Cathedral (#85) opens the Downs in the merged chain.
  db.profile.dungeons.scarlet_cathedral = { unlocked = true, clears = 0 }
  Stages.markCleared(db.profile.dungeons.scarlet_cathedral, "scarlet_cathedral")
  assert(Game.startRun(db, "scarlet_cathedral", 86))
  Game._finishRun(db, "victory", {})
  T.eq(db.lastResult.unlocked, "razorfen_downs")
  T.eq(Stages.isOpen(db.profile, "razorfen_downs", "the_gong"), true)
  T.eq(Stages.isOpen(db.profile, "razorfen_downs"), false)
  assert(Game.startRun(db, "razorfen_downs", 86, { stage = "the_gong" }))
  Game._finishRun(db, "victory", {})
  T.eq(db.lastResult.unlockedStage, "bone_pile")
  T.eq(db.profile.dungeons.uldaman, nil)

  for _, row in ipairs({ { "razorfen_downs", "amnennar", "amnennar_phylactery", 38 },
                        { "uldaman", "archaedas", "plates_of_uldaman", 40 } }) do
    local key, boss, trophy, level = unpack(row)
    Stages.markCleared(db.profile.dungeons[key], key)
    assert(Game.startRun(db, key, 86))
    Game._finishRun(db, "victory", {})
    T.eq(db.profile.items[trophy], 1)
    if key == "razorfen_downs" then T.eq(db.lastResult.unlocked, "uldaman") end
    local uid = ns.Profile.addCreature(db.profile, boss, 0)
    db.profile.collection[uid].level = level
    db.profile.gold = 10000
    T.eq(Game.evolve(db, uid), true)
    local evolved = db.profile.collection[uid]
    T.eq(evolved.key, boss .. "_ascended")
    T.eq(evolved.level, level)
    T.eq(ns.Progression.maxLevel(evolved.key), 50)
    T.eq(ns.Latent.slots(evolved), 6)
    T.eq(db.profile.items[trophy], 0)
  end
end)

T.test("#86: a five-Holy set wakes Tuten'kash early, banks bonus gold once and survives a reload", function()
  local db, run = onFloor("razorfen_downs", 3, { stage = "the_gong" })
  T.eq(#run.enemies, 1)
  T.eq(run.enemies[1].key, "withered_quilguard")
  local before = run.earned.gold
  local joined = event(move(db, true), "reinforcements")
  T.eq(joined.gold, 200)
  T.eq(run.earned.gold, before + 200)
  T.eq(run.enemies[2].key, "tuten_kash")
  T.ok(not run.enemies[1].dead)
  T.eq(run.enemies[2].cd, run.enemies[2].cdMax, "new enemies do not tick on arrival")
  db = Game.init(ns.Util.deepCopy(db))
  T.eq(db.run.enemies, run.enemies)
  T.eq(event(move(db, true), "reinforcements"), nil)
  T.eq(db.run.earned.gold, before + 200)
end)

T.test("#86: the gong floor waits for Tuten'kash even if damage kills the sentry first", function()
  local db, run = onFloor("razorfen_downs", 2)
  T.eq(event(move(db, false), "reinforcements"), nil)
  run.enemies[1].hp = 1
  run.team[1].active, run.team[1].cd, run.team[1].atk = "coin_operated", 0, 100000
  local ok, events = Game.useActive(db, 1)
  T.eq(ok, true)
  local joined = event(events, "reinforcements")
  T.eq(joined.joined[1].enemy.key, "tuten_kash")
  T.eq(joined.gold, nil)
  T.eq(run.earned.gold, 0)
  T.eq(event(events, "floorClear"), nil)
  T.eq(run.floor, 2)
end)

T.test("#86: Grave Rot gives Amnennar an Ice Tomb opener and a live Blight weight", function()
  local _, run = onFloor("razorfen_downs", 5, { heroic = true })
  T.eq(run.enemies[1].intent.key, "ice_tomb")
  T.eq(run.enemies[1].intent.n, 4)
  T.eq(ns.Combat.skyfallWeights(run).blight, 0.025)
end)

T.test("#86: Archaedas wakes each guardian once and surviving guardians hold the floor", function()
  local db, run = onFloor("uldaman", 7)
  local boss = run.enemies[1]
  boss.hp = boss.maxHp * 0.75
  T.eq(event(move(db, false), "reinforcements"), nil)
  run.team[1].active, run.team[1].cd = "megavolt", 0
  local ok, events = Game.useActive(db, 1)
  T.eq(ok, true)
  local joined = event(events, "reinforcements")
  T.eq(joined.joined[1].enemy.key, "stone_guardian")
  T.eq(#run.enemies, 2)
  run.enemies[2].dead, run.enemies[2].hp = true, 0
  db = Game.init(ns.Util.deepCopy(db))
  run, boss = db.run, db.run.enemies[1]
  boss.hp = boss.maxHp * 0.34
  joined = event(move(db, false), "reinforcements")
  T.eq(#joined.joined, 1)
  T.eq(joined.joined[1].enemy.key, "stone_steward")
  T.ok(run.enemies[2].dead)
  boss.dead, boss.hp = true, 0
  T.eq(event(move(db, false), "victory"), nil)
  T.eq(run.enemies[3].key, "stone_steward")
end)

T.test("#86: Heroic wakes both guardians on a single crossing, scaled and with full countdowns", function()
  local db, run = onFloor("uldaman", 7, { heroic = true })
  run.enemies[1].hp = run.enemies[1].maxHp * 0.59
  local joined = event(move(db, false), "reinforcements")
  T.eq(#joined.joined, 2)
  for _, entry in ipairs(joined.joined) do
    local e = entry.enemy
    T.eq(e.hp, math.floor(ns.Enemies[e.key].hp * ns.Dungeons.uldaman.heroic.hpMult + 0.5))
    T.eq(e.cd, e.cdMax)
  end
end)
