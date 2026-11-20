local T, ns = ...
-- Save.migrate and Game.init: nil, garbage, partial, old and future dbs; corrupt runs.
local Save, Game, Util = ns.Save, ns.Game, ns.Util

T.test("migrate(nil) and garbage give a fresh current db with default settings", function()
  for _, input in ipairs({ false, "hello", 42 }) do
    local db = Save.migrate(input)
    T.eq(db.version, Save.CURRENT)
    T.eq(db.settings, Save.DEFAULT_SETTINGS)
    T.eq(db.profile.starter, nil)
    T.eq(db.profile.gold, 0)
    T.eq(db.profile.dungeons.elwynn.unlocked, true)
    T.eq(db.profile.tutorial.drag, false)
    T.eq(db.run, nil)
  end
  local db = Save.migrate(nil)
  T.eq(db.version, 1)
  local junk = Save.migrate({ settings = "x", profile = 7, run = "y", lastResult = 3 })
  T.eq(junk.settings.moveTime, "standard")
  T.eq(junk.run, nil)
  T.eq(junk.lastResult, nil)
  T.eq(type(junk.profile.collection), "table")
end)

T.test("a partial db keeps its data and gains missing fields", function()
  local db = Save.migrate({
    version = 1,
    settings = { sound = false, anim = "sparkly", scale = 9 },
    profile = { gold = 50, starter = "peon", collection = { [3] = { key = "orc_peon", level = 4 },
      [4] = { key = "not_a_creature" }, [5] = "junk" }, teams = { { 3, 9 } } },
    window = { x = 10 },
    custom = "kept",
  })
  T.eq(db.settings.sound, false)
  T.eq(db.settings.anim, "full")
  T.eq(db.settings.scale, 1.0)
  T.eq(db.profile.gold, 50)
  T.eq(db.profile.starter, "peon")
  T.eq(db.profile.collection[3].level, 4)
  T.eq(db.profile.collection[3].skill, 0)
  T.eq(db.profile.collection[4].key, "not_a_creature", "a newer build's creature is kept")
  T.eq(db.profile.collection[5], nil, "a non-table entry is dropped")
  T.eq(db.profile.nextUid, 5)
  T.eq(db.profile.teams[1], { 3 })
  T.eq(db.window, { x = 10 })
  T.eq(db.custom, "kept")
end)

T.test("v0 -> v1 moves top-level profile fields and the old run key", function()
  local db = Save.migrate({ gold = 25, starter = "murloc", collection = { [1] = { key = "murloc_tidehunter", level = 2 } },
    teams = { { 1 } }, currentRun = { id = "r1" } })
  T.eq(db.version, 1)
  T.eq(db.profile.gold, 25)
  T.eq(db.profile.starter, "murloc")
  T.eq(db.profile.collection[1].key, "murloc_tidehunter")
  T.eq(db.gold, nil)
  T.eq(db.currentRun, nil)
  T.eq(db.run.id, "r1")
end)

T.test("a db from a newer build keeps its version and unknown fields", function()
  local db = Save.migrate({ version = 99, futureThing = { a = 1 }, profile = { gold = 7, starter = "naga",
    collection = { [1] = { key = "future_creature", level = 30 } }, teams = { { 1 } } } })
  T.eq(db.version, 99)
  T.eq(db.futureThing, { a = 1 })
  T.eq(db.profile.gold, 7)
  T.eq(db.profile.starter, "naga", "an unknown starter still blocks a second starter")
  T.eq(db.profile.collection[1].level, 30)
  T.eq(select(2, Game.chooseStarter(db, "murloc")), "alreadyChosen")
  T.eq(select(2, Game.startRun(db, "elwynn")), "noTeam", "unknown creatures are skipped, not crashed on")
end)

T.test("a repaired profile never reuses a claimed run id", function()
  local fresh = Game.init(nil)
  Game.chooseStarter(fresh, "murloc")
  fresh.profile.claimed = { r1 = true, r2 = true }
  local run = Game.startRun(fresh, "elwynn", 1)
  T.eq(run.id, "r3")
  T.eq(fresh.profile.nextRunId, 4)
end)

T.test("init twice is a no-op", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  Game.startRun(db, "elwynn", 3)
  local once = Util.deepCopy(Game.init(db))
  T.eq(Game.init(db), once)
end)

T.test("init abandons a corrupt run safely and records why", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  Game.startRun(db, "elwynn", 3)
  db.run.earned.xp = 40
  db.run.board = nil
  Game.init(db)
  T.eq(db.run, nil)
  T.eq(db.lastResult.result, "abandoned")
  T.eq(db.lastResult.corrupt, true)
  T.eq(db.lastResult.xp, 20)
  T.ok(db.profile.claimed.r1)

  -- missing everything but an id
  local db2 = Game.init({ profile = { starter = "kobold" }, run = { id = "r9" } })
  T.eq(db2.run, nil)
  T.ok(db2.profile.claimed.r9)
  -- garbage board cells, unknown enemy action
  for _, breakIt in ipairs({
    function(run) run.board.cells[4] = "chocolate" end,
    function(run) run.enemies[1].pattern = { "no_such_action" } end,
    function(run) run.team = {} end,
    function(run) run.dungeon = "moonglade" end,
    function(run) run.rng = "abc" end,
  }) do
    local d = Game.init(nil)
    Game.chooseStarter(d, "peon")
    Game.startRun(d, "elwynn", 4)
    breakIt(d.run)
    Game.init(d)
    T.eq(d.run, nil)
  end
  -- a healthy run survives init untouched
  local ok = Game.init(nil)
  Game.chooseStarter(ok, "peon")
  Game.startRun(ok, "elwynn", 4)
  local copy = Util.deepCopy(ok.run)
  Game.init(ok)
  T.eq(ok.run, copy)
end)
