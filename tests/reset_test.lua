local T, ns = ...
-- Starting over (Settings, "Start over"): Game.resetAccount wipes every bit of progress in place, keeps the
-- settings and the window, and keeps the Candles bookkeeping that stops a reset from paying anything twice.
local Game, Economy, Save, Profile = ns.Game, ns.Economy, ns.Save, ns.Profile

local NOW = 1795017600

local function playedDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  db.profile.gold = 12345
  db.profile.tutorial.drag = true
  Profile.addCreature(db.profile, "hogger", 10)
  db.profile.dungeons.westfall = { unlocked = true, clears = 2 }
  db.settings.moveTime = "relaxed"
  db.settings.scale = 1.2
  db.window = { point = "CENTER", x = 40, y = -20, scale = 1.2 }
  Economy.grant(db, "boss", "b:1-A:1144", 1, NOW)
  Economy.grant(db, "quest", "q:1-A:101", 2, NOW)
  assert(Game.startRun(db, "elwynn", 77))
  return db
end

T.test("starting over wipes all progress and leaves a new player's db, in the same table", function()
  local db = playedDb()
  local same = db
  local events = Game.resetAccount(db)
  T.eq(events, { { type = "accountReset" } })
  T.ok(db == same, "the SavedVariables table is reset in place")
  T.eq(db.run, nil)
  T.eq(db.lastResult, nil)
  T.eq(db.profile.starter, nil)
  T.eq(db.profile.gold, Save.newDb().profile.gold)
  T.eq(next(db.profile.collection), nil)
  T.eq(db.profile.dungeons.westfall and db.profile.dungeons.westfall.clears or 0, 0)
  T.eq(Economy.balance(db), 0)
  T.eq(db.version, Save.CURRENT)
  -- It plays like a new save: the starter screen is next, then Elwynn's first stage (#64).
  T.ok(Game.chooseStarter(db, "murloc"))
  T.eq(select(2, Game.startRun(db, "elwynn", 5)), "stageLocked", "the dungeon's main stage waits for its stages")
  T.ok(Game.startRun(db, "elwynn", 5, { stage = ns.Stages.list("elwynn")[1].key }))
end)

T.test("starting over keeps the settings and the window", function()
  local db = playedDb()
  Game.resetAccount(db)
  T.eq(db.settings.moveTime, "relaxed")
  T.eq(db.settings.scale, 1.2)
  T.eq(db.window, { point = "CENTER", x = 40, y = -20, scale = 1.2 })
end)

T.test("starting over never pays a quest or a boss twice, nor refills this week's cap", function()
  local db = playedDb()
  local usedBefore = db.profile.economy.week.used.dungeon
  Game.resetAccount(db)
  T.eq(Economy.balance(db), 0)
  local again, why = Economy.grant(db, "boss", "b:1-A:1144", 1, NOW + 60)
  T.eq(again, {}); T.eq(why, "duplicate")
  local q, qwhy = Economy.grant(db, "quest", "q:1-A:101", 2, NOW + 60)
  T.eq(q, {}); T.eq(qwhy, "duplicate")
  T.eq(db.profile.economy.week.used.dungeon, usedBefore)
  -- Something new still pays.
  local fresh = Economy.grant(db, "boss", "b:1-A:1145", 1, NOW + 60)
  T.eq(#fresh, 1)
  T.eq(Economy.balance(db), 1)
end)

T.test("starting over a save that never earned Candles leaves no economy table", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "peon"); T.openStages(db.profile)
  Game.resetAccount(db)
  T.eq(db.profile.economy, nil)
end)

T.test("a reset db survives a save round trip (migrate) unchanged", function()
  local db = playedDb()
  Game.resetAccount(db)
  local copy = ns.Util.deepCopy(db)
  T.eq(Save.migrate(copy), db)
end)
