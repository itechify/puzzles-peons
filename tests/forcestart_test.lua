local T, ns = ...
-- Fixed start position (#25): an enemy forces the next move to start from one marked cell (run.startCell).
local Board, RNG, Combat, Game, Describe = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Describe

ns.EnemyActions.t_force = { action = "forceStart", name = "Pin" }
ns.EnemyActions.t_lock_all = { action = "lock", name = "Lock", n = 12 }
ns.EnemyActions.t_lock_heal = { action = "lock", name = "Lock Heal", of = "heal" }
ns.EnemyActions.t_wait = { action = "wait", name = "Waits" }

local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }
local function quiet() return Board.fromRows(QUIET) end

local function ofType(events, t, what)
  local out = {}
  for _, e in ipairs(events) do
    if e.type == t and (not what or e.what == what or e.action == what) then out[#out + 1] = e end
  end
  return out
end

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function setup(seed)
  local db = newDb()
  Game.startRun(db, "elwynn", seed or 5)
  local run = db.run
  for i, e in ipairs(run.enemies) do
    if i == 1 then
      e.hp, e.maxHp, e.atk, e.status, e.thresholds, e.recruit = 900000, 900000, 1, {}, nil, nil
      e.pattern, e.step, e.override = { "t_wait" }, 1, nil
      e.intent = Combat.makeIntent(run, e, RNG.new(1))
      e.cd = 5
    else
      e.dead, e.hp, e.intent = true, 0, nil
    end
  end
  run.status = { buffs = {} }
  run.hp = run.maxHp
  run.board = quiet()
  return db, run
end

T.test("a move that does not start on the forced cell is rejected with the reason start: no turn, no RNG", function()
  local db, run = setup(5)
  run.startCell = 8
  local board, rngState, turn = Board.serialize(run.board), run.rng, run.turn
  for _, path in ipairs({ { 1, 2 }, { 9, 8 }, { 2, 8, 9 } }) do
    local ev, why = Game.submitMove(db, path)
    T.eq(#ev, 0)
    T.eq(why, "start")
    T.eq(Board.serialize(run.board), board)
    T.eq(run.rng, rngState)
    T.eq(run.turn, turn)
    T.eq(run.startCell, 8, "the mark stays")
  end
  local ev, why = Game.submitMove(db, { 8, 9 })
  T.ok(#ev > 0 and not why, "a path from the marked cell is fine")
  T.eq(run.startCell, nil, "an accepted move uses the mark up")
end)

T.test("other rejections still win: a locked marked cell, a non-adjacent path", function()
  local db, run = setup(5)
  run.startCell = 8
  local _, why = Game.submitMove(db, { 8, 20 })
  T.eq(why, "badPath")
  local _, why2 = Game.submitMove(db, { 8 })
  T.eq(why2, "noSwap")
end)

T.test("the forceStart intent is honest and the action marks one free orb with one draw", function()
  local db, run = setup(5)
  local e = run.enemies[1]
  e.pattern = { "t_force" }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  T.eq(Describe.intent(e.intent), "Pin: your next move starts on a marked orb")
  T.eq(Describe.intentShort(e.intent), "Pin: marks your next start")
  local rng = RNG.new(21)
  local events = {}
  Combat.enemyAct(run, 1, rng, events)
  local ev = events[1]
  T.eq(ev.action, "forceStart")
  T.ok(ev.cell and ev.cell >= 1 and ev.cell <= 30)
  T.eq(run.startCell, ev.cell)
  local probe = RNG.new(21)
  probe:int(1, 30)
  T.eq(rng.state, probe.state, "exactly one draw")
end)

T.test("the marked cell is never a locked orb or taped cell", function()
  for seed = 1, 60 do
    local _, run = setup(5)
    Board.lock(run.board, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 })
    Board.setCells(run.board, "tape", { 13, 14, 15, 16, 17, 18 }, 2)
    local e = run.enemies[1]
    e.pattern = { "t_force" }
    e.intent = Combat.makeIntent(run, e, RNG.new(1))
    Combat.enemyAct(run, 1, RNG.new(seed), {})
    T.ok(run.startCell and not Board.isWall(run.board, run.startCell), "a free orb")
  end
end)

T.test("a marked cell always has a free neighbour: an orb walled in by locks and tape is never picked, and the mark clears if it becomes one", function()
  -- Cell 1 (a corner) has neighbours 2, 7 and 8. Lock 2 and 7 and tape 8: nothing to swap with.
  local b = quiet()
  Board.setMod(b, 2, "lock", 1)
  Board.setMod(b, 7, "lock", 1)
  Board.setCells(b, "tape", { 8 }, 2)
  T.ok(not Board.canStartFrom(b, 1), "walled in")
  T.ok(Board.canStartFrom(b, 14), "an open cell")
  for seed = 1, 60 do
    local _, run = setup(5)
    run.board = Board.copy(b)
    local e = run.enemies[1]
    e.pattern = { "t_force" }
    e.intent = Combat.makeIntent(run, e, RNG.new(1))
    Combat.enemyAct(run, 1, RNG.new(seed), {})
    T.ok(run.startCell and Board.canStartFrom(run.board, run.startCell), "never a walled-in orb")
  end
  -- the mark goes when its last free neighbour is locked in the same phase
  local _, run = setup(5)
  run.board = quiet()
  Board.setMod(run.board, 2, "lock", 1)
  Board.setMod(run.board, 7, "lock", 1)
  run.startCell = 1
  local e = run.enemies[1]
  run.board.cells[8] = "heal"   -- the only Heal orb: the lock below takes exactly cell 8, 1's last free neighbour
  e.pattern = { "t_lock_heal" }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(2), events)
  T.eq(run.startCell, nil)
  T.eq(events[1].startCleared, true)
  -- and a saved run with a walled-in mark loses it
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  db.run.board = quiet()
  Board.setMod(db.run.board, 2, "lock", 1)
  Board.setMod(db.run.board, 7, "lock", 1)
  Board.setMod(db.run.board, 8, "lock", 1)
  db.run.startCell = 1
  Game.init(db)
  T.eq(db.run.startCell, nil)
end)

T.test("a lock or tape that lands on the marked cell later in the same phase clears the mark", function()
  local db, run = setup(5)
  run.startCell = 4
  local e = run.enemies[1]
  e.pattern = { "t_lock_all" }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(2), events)
  T.ok(Board.isLocked(run.board, 4), "the lock took the marked orb")
  T.eq(run.startCell, nil)
  T.eq(events[1].startCleared, true)
end)

T.test("a saved run keeps a valid mark and drops a bad one", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  db.run.startCell = 7
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.eq(copy.run.startCell, 7)
  for _, bad in ipairs({ 0, 31, 2.5, "x", true }) do
    local c2 = ns.Util.deepCopy(db)
    c2.run.startCell = bad
    Game.init(c2)
    T.ok(c2.run, "the run survives")
    T.eq(c2.run.startCell, nil)
  end
  local c3 = ns.Util.deepCopy(db)
  Board.lock(c3.run.board, { 7 })
  Game.init(c3)
  T.eq(c3.run.startCell, nil, "a mark on a locked orb is dropped")
end)

T.test("a normal run never has a forced start", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do T.ok(x.action ~= "forceStart" and not x.cell, "no forced start") end
    if db.run then T.eq(db.run.startCell, nil) end
  end
end)

T.test("Heroic Elwynn's Stonetusk Boar opens with Charge; normal runs keep their pattern", function()
  local base = ns.Enemies.stonetusk_boar.pattern
  local function find(heroic)
    local run = { dungeon = "elwynn", floor = 3, team = {}, heroic = heroic or nil,
      modifier = heroic and ns.Util.deepCopy(ns.Dungeons.elwynn.heroic.modifier) or nil }
    for seed = 1, 80 do
      for _, e in ipairs(ns.Run.floorEnemies(run, RNG.new(seed), false)) do if e.key == "stonetusk_boar" then return e end end
    end
  end
  local n, h = find(false), find(true)
  T.ok(n and h, "the boar spawns on floor 3")
  T.eq(n.pattern, base)
  T.eq(h.pattern[1], "charge_mark")
  T.eq(#h.pattern, #base + 1)
end)
