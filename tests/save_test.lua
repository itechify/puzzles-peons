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
  T.eq(db.version, Save.CURRENT)
  local junk = Save.migrate({ settings = "x", profile = 7, run = "y", lastResult = 3 })
  T.eq(junk.settings.anim, "full")
  T.eq(junk.settings.moveTime, nil)
  T.eq(junk.run, nil)
  T.eq(junk.lastResult, nil)
  T.eq(type(junk.profile.collection), "table")
end)

T.test("#118: the repair drops an old settings.moveTime, keeps the version and is idempotent", function()
  for _, old in ipairs({ "relaxed", "standard", "brisk", "junk", 8 }) do
    local db = Save.migrate({ version = Save.CURRENT, settings = { moveTime = old, anim = "reduced", sound = false } })
    T.eq(db.version, Save.CURRENT)
    T.eq(db.settings.moveTime, nil, "dropped: " .. tostring(old))
    T.eq(db.settings.anim, "reduced", "the other settings stay")
    T.eq(db.settings.sound, false)
    local again = Save.migrate(Util.deepCopy(db))
    T.eq(again, db, "a second repair changes nothing")
  end
  T.eq(Save.DEFAULT_SETTINGS.moveTime, nil)
  -- An older save (v12) goes through its migrations and loses the field the same way.
  local old = Save.migrate({ version = 12, settings = { moveTime = "brisk" } })
  T.eq(old.version, Save.CURRENT)
  T.eq(old.settings.moveTime, nil)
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
  T.eq(db.version, Save.CURRENT)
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
  T.eq(select(2, Game.startRun(db, "elwynn", nil, { stage = ns.Stages.list("elwynn")[1].key })), "noTeam",
    "unknown creatures are skipped, not crashed on")
end)

T.test("a repaired profile never reuses a claimed run id", function()
  local fresh = Game.init(nil)
  Game.chooseStarter(fresh, "murloc"); T.openStages(fresh.profile)
  fresh.profile.claimed = { r1 = true, r2 = true }
  local run = Game.startRun(fresh, "elwynn", 1)
  T.eq(run.id, "r3")
  T.eq(fresh.profile.nextRunId, 4)
end)

T.test("init twice is a no-op", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  Game.startRun(db, "elwynn", 3)
  local once = Util.deepCopy(Game.init(db))
  T.eq(Game.init(db), once)
end)

T.test("init abandons a corrupt run safely and records why", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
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
    Game.chooseStarter(d, "peon"); T.openStages(d.profile)
    Game.startRun(d, "elwynn", 4)
    breakIt(d.run)
    Game.init(d)
    T.eq(d.run, nil)
  end
  -- a healthy run survives init untouched
  local ok = Game.init(nil)
  Game.chooseStarter(ok, "peon"); T.openStages(ok.profile)
  Game.startRun(ok, "elwynn", 4)
  local copy = Util.deepCopy(ok.run)
  Game.init(ok)
  T.eq(ok.run, copy)
end)

-- A run the repair cannot read must cost the run, never the whole save: Game.init abandons it like any other corrupt run.
-- (A save with run.floor = 1.5 used to throw inside the repair, so the profile would not load at all.)
T.test("init abandons a run whose floor is not a whole floor, and a run whose repair throws", function()
  -- The repair itself refuses such a floor (without throwing), and still takes a whole one.
  for _, bad in ipairs({ 1.5, 0 / 0, 1 / 0, -1 / 0 }) do
    local d = Game.init(nil)
    Game.chooseStarter(d, "peon"); T.openStages(d.profile)
    Game.startRun(d, "elwynn", 4)
    d.run.floor = bad
    local fine, ok, why = pcall(ns.Run.validate, d.run)
    T.ok(fine, "validate does not throw on floor " .. tostring(bad) .. ": " .. tostring(ok))
    T.eq(ok, false, "floor " .. tostring(bad) .. " refused")
    T.eq(why, "floor")
  end
  local whole = Game.init(nil)
  Game.chooseStarter(whole, "peon"); T.openStages(whole.profile)
  Game.startRun(whole, "elwynn", 4)
  whole.run.floor = 1.0
  T.eq(ns.Run.validate(whole.run), true, "floor 1.0 is a whole floor")
  for _, bad in ipairs({ 1.5, 0 / 0, 1 / 0, -1 / 0 }) do
    local d = Game.init(nil)
    Game.chooseStarter(d, "peon"); T.openStages(d.profile)
    Game.startRun(d, "elwynn", 4)
    d.run.earned.xp = 40
    d.run.floor = bad
    local ok, err = pcall(Game.init, d)
    T.ok(ok, "init does not throw on floor " .. tostring(bad) .. ": " .. tostring(err))
    T.eq(d.run, nil, "the run is gone (floor " .. tostring(bad) .. ")")
    T.eq(d.lastResult and d.lastResult.corrupt, true, "recorded as corrupt (floor " .. tostring(bad) .. ")")
    T.eq(d.profile.starter, "peon", "the profile stays")
    T.eq(#Game.initErrors, 0, "a refused floor is no error")
  end
  -- Whatever else in a run makes the repair itself throw: the run is abandoned, the profile loads.
  local d = Game.init(nil)
  Game.chooseStarter(d, "kobold"); T.openStages(d.profile)
  Game.startRun(d, "elwynn", 4)
  local realValidate = ns.Run.validate
  ns.Run.validate = function() error("boom") end
  local ok, err = pcall(Game.init, d)
  ns.Run.validate = realValidate
  T.ok(ok, "init does not throw when the run's repair does: " .. tostring(err))
  T.eq(d.run, nil)
  T.eq(d.lastResult and d.lastResult.corrupt, true)
  T.eq(#Game.initErrors, 1)
  T.ok(tostring(Game.initErrors[1]):find("could not be read", 1, true) and tostring(Game.initErrors[1]):find("boom", 1, true),
    "the error is kept for the report: " .. tostring(Game.initErrors[1]))
  -- And if even the abandon throws (the run is too broken to pay out), the run is dropped; it is cleared and claimed first, so it pays at most once.
  local d2 = Game.init(nil)
  Game.chooseStarter(d2, "kobold"); T.openStages(d2.profile)
  Game.startRun(d2, "elwynn", 4)
  local gold = d2.profile.gold
  -- The abandon reads run.earned: this one throws on any read.
  d2.run.earned = setmetatable({}, { __index = function() error("unreadable") end })
  ns.Run.validate = function() error("boom") end
  local ok2, err2 = pcall(Game.init, d2)
  ns.Run.validate = realValidate
  T.ok(ok2, "init does not throw when the abandon does: " .. tostring(err2))
  T.eq(d2.run, nil)
  T.eq(d2.profile.starter, "kobold")
  T.eq(d2.profile.gold, gold, "no rewards: this abandon threw before paying anything")
  T.ok(d2.profile.claimed.r1, "the run is claimed, so it can never pay later")
  T.eq(d2.lastResult, nil, "no result for a run that could not be closed")
  T.eq(#Game.initErrors, 2, "both errors are kept")
  T.ok(tostring(Game.initErrors[2]):find("could not be closed", 1, true), tostring(Game.initErrors[2]))
  -- The next load is clean again.
  Game.init(d2)
  T.eq(#Game.initErrors, 0)
end)

-- A db as the v1 build (HEAD before Revision 1) saved it, mid-run: no pity anywhere, no helper flag,
-- the Kobold Tunneler still Nature, the Human Peasant still on "More Work?" (an active this build
-- no longer has), a Mine Skeleton (retired) in the team and a Black Whelp in slot 5.
local function v1Db()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  local p = db.profile
  p.tutorial.drag = true
  local peasant = ns.Profile.addCreature(p, "human_peasant", "r1")
  local skeleton = ns.Profile.addCreature(p, "skeleton", "r2")
  local whelp = ns.Profile.addCreature(p, "black_whelp", "r3")
  p.collection[peasant].skill = 1
  p.teams[1] = { 1, 2, peasant, skeleton, whelp }
  p.gold = 321
  Game.startRun(db, "elwynn", 77)
  -- v1 shapes
  db.version = 1
  p.pity = nil
  local run = db.run
  run.pity, run.misses = nil, nil
  for _, e in ipairs(run.enemies) do e.chance = nil end
  run.enemies[1].recruit, run.enemies[1].dropRate = "skeleton", 0.15 -- a Mine Skeleton that still recruited
  for _, m in ipairs(run.team) do
    m.helper = nil
    m.cd = m.cdMax -- v1 started every active at its full cooldown
  end
  run.team[2].attr = "nature"
  run.team[3].active, run.team[3].cdMax, run.team[3].cd = "more_work", 2, 2
  ns.Actives.more_work = nil
  return Util.deepCopy(db)
end

T.test("v1 -> v2: a v1 save mid-run keeps its run, gains pity, re-snapshots reworked members", function()
  local db = v1Db()
  T.eq(db.version, 1)
  local runId, hp, turn, board = db.run.id, db.run.hp, db.run.turn, db.run.board
  Game.init(db)
  T.eq(db.version, Save.CURRENT)
  T.eq(db.profile.pity, {})
  T.eq(db.profile.gold, 321)
  T.ok(db.run, "the run survives the migration")
  T.eq(db.run.id, runId)
  T.eq(db.run.hp, hp)
  T.eq(db.run.turn, turn)
  T.eq(db.run.board, board)
  T.eq(db.run.pity, {})
  T.eq(db.run.misses, {})
  local team = db.run.team
  T.eq(team[2].attr, "frost", "Tunneler re-snapshotted")
  T.eq(team[3].active, "rally")
  T.eq(team[3].cdMax, ns.Progression.cdMax("rally", 1))
  T.ok(team[3].cd <= team[3].cdMax)
  T.eq(team[4].key, "skeleton", "a retired creature still plays")
  T.eq(team[5].helper, true, "slot 5 becomes the helper")
  T.eq(#ns.Skills.leaderDefs(db.run), 2)
  T.eq(db.run.enemies[1].recruit, nil, "the retired Skeleton no longer drops")
  -- the migrated run plays on and finishes cleanly
  local events = Game.submitMove(db, { 1, 2, 3 })
  T.ok(#events > 0)
  Game.abandonRun(db)
  T.eq(db.lastResult.result, "abandoned")
  T.ok(db.profile.claimed[runId])
  -- migrating again is a no-op
  local once = Util.deepCopy(Game.init(db))
  T.eq(Game.init(db), once)
end)

T.test("v1 -> v2 without a run, and with junk pity", function()
  local db = v1Db()
  db.run = nil
  db.profile.pity = { timber_wolf = "3", hogger = -2, [7] = 1, wolf2 = "x" }
  Game.init(db)
  T.eq(db.profile.pity, { timber_wolf = 3 })
end)
