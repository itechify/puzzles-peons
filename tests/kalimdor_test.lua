local T, ns = ...
local Board, Game, Profile, Run, Save, Stages = ns.Board, ns.Game, ns.Profile, ns.Run, ns.Save, ns.Stages
local KRAUL = "razorfen_kraul"

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  db.profile.tutorial.drag = true
  return db
end

local function winFloor(db)
  local run = db.run
  for i, e in ipairs(run.enemies) do
    if i == 1 then e.hp, e.def, e.status = 1, 0, {}
    else e.hp, e.dead = 0, true end
  end
  run.board = Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
  Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path)
end

local function winStage(db, dungeon, stage)
  assert(Game.startRun(db, dungeon, 77, { stage = Stages.runKey(stage) }))
  while db.run do winFloor(db) end
  T.eq(db.lastResult.result, "victory")
  return db.lastResult
end

local function firstCandles(result)
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if g.source == "firstClear" then return g.amount end
  end
  return 0
end

T.test("#77: each Kalimdor zone has four local stages, a recruit and small first-clear XP", function()
  for _, spec in ipairs({
    { key = "durotar", gate = "elwynn", recruit = "razormane_scout", xp = 130,
      bosses = { "sarkoth", "lieutenant_benedict", "death_flayer", "zalazane" } },
    { key = "barrens", gate = "westfall", recruit = "kolkar_stormer", xp = 213,
      bosses = { "takk_the_leaper", "hezrul_bloodmark", "baron_longshore", "prospector_khazgorm" } },
  }) do
    local db = newDb()
    local p = db.profile
    T.eq(ns.Zones.opener(spec.key), spec.gate)
    T.eq(Profile.isUnlocked(p, spec.key), false)
    p.dungeons[spec.gate] = { unlocked = true, clears = 1 }
    T.eq(Profile.isUnlocked(p, spec.key), true)
    T.eq(p.dungeons[spec.key], nil)
    local xp, candles = 0, 0
    local places = ns.Book.places(p, spec.recruit, true)
    T.ok(places[1] and places[1].base == 0.15)
    for i, stage in ipairs(Stages.list(spec.key)) do
      T.eq(stage.floors[#stage.floors].boss, spec.bosses[i])
      local result = winStage(db, spec.key, stage)
      xp, candles = xp + result.xp, candles + firstCandles(result)
      T.eq(result.medals, {})
      T.eq(result.unlocked, nil)
    end
    T.eq(xp, spec.xp)
    T.eq(candles, 5)
  end
end)

T.test("#77: past saves open the Kraul with no rewards, even on the current save version", function()
  for _, gate in ipairs({ "stockade", "gnomeregan" }) do
    local db = newDb()
    db.profile.dungeons[gate] = { unlocked = true, clears = gate == "stockade" and 1 or 0 }
    local p = Save.migrate(db).profile
    T.eq(db.version, Save.CURRENT)
    T.eq(p.dungeons[KRAUL], { unlocked = true, clears = 0 })
    T.eq(p.dungeons[gate].unlocked, true)
    T.eq(p.medals[KRAUL], nil)
    T.eq(p.items.razorflank_idol, nil)
    T.eq(ns.Economy.balance(db), 0)
    T.eq(Stages.frontier(p, KRAUL).key, "thorn_gate")
    T.eq(Save.migrate(db).profile.dungeons[KRAUL], { unlocked = true, clears = 0 })
  end
  T.eq(Profile.isUnlocked(newDb().profile, KRAUL), false)
end)

T.test("#77: first-clear rewards stay available and the Kraul opens Gnomeregan", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.stockade = { unlocked = true, clears = 1 }
  Save.migrate(db)
  local xp, candles = 0, 0
  for _, s in ipairs(Stages.list(KRAUL)) do
    local r = winStage(db, KRAUL, s)
    xp, candles = xp + r.xp, candles + firstCandles(r)
    if not s.main then
      T.eq(r.unlocked, nil)
      T.eq(Profile.isUnlocked(p, "gnomeregan"), false)
      T.eq(p.items.razorflank_idol, nil)
    end
  end
  T.eq({ xp, candles }, { 540 + 559 + 575 + 2600, 6 }) -- #83: the Kraul pays XP between the Stockade and Gnomeregan (528 before)
  T.eq(db.lastResult.unlocked, "gnomeregan")
  T.eq(p.items.razorflank_idol, 1)
  T.ok(p.medals[KRAUL].cleared)
  local replay = winStage(db, KRAUL, Stages.main(KRAUL))
  T.eq(firstCandles(replay), 0)
  T.eq(p.items.razorflank_idol, 1)
  local uid = Profile.addCreature(p, "razorfen_totemic")
  p.collection[uid].level, p.gold = 18, 1400
  assert(Game.evolve(db, uid))
  T.eq(p.collection[uid].key, "razorfen_earthcaller")
  T.eq(p.items.razorflank_idol, 0)
end)

T.test("#77: normal thorn walls block drag cells and Heroic Charlga adds a crossing wall", function()
  for _, heroic in ipairs({ false, true }) do
    local db = newDb()
    db.profile.dungeons[KRAUL] = { unlocked = true, clears = 1 }
    db.profile.medals[KRAUL] = { cleared = true }
    local run = assert(Game.startRun(db, KRAUL, 77, { heroic = heroic }))
    run.floor = run.floors
    local events = {}
    Run.spawnFloor(run, ns.RNG.new(77), events, false)
    local walls, blocked, first = 0, 0
    for _, e in ipairs(events) do
      if e.type == "enemyAction" and e.action == "tape" and e.preemptive then walls = walls + 1 end
    end
    for cell, turns in pairs(run.board.tape) do
      T.eq(turns, 2)
      blocked, first = blocked + 1, cell
    end
    T.eq(walls, heroic and 2 or 1)
    T.eq(blocked, heroic and run.board.cols + run.board.rows - 1 or run.board.rows)
    T.ok(Board.hasLegalSwap(run.board))
    local adjacent = first % run.board.cols == 0 and first - 1 or first + 1
    local move, why = Game.submitMove(db, { first, adjacent })
    T.eq(move, {})
    T.eq(why, "taped")
    T.eq(run.turn, 0)
  end
end)
