local T, ns = ...
-- Clouds (#21): a w x h patch of the board is covered for N moves. Presentation only: the rules do not change.
local Board, RNG, Combat, Game, Describe = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Describe

ns.EnemyActions.t_cloud = { action = "clouds", name = "Cloud", w = 3, h = 2, turns = 2 }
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

T.test("cloudRect covers a whole w x h rectangle inside the board with two draws", function()
  for seed = 1, 80 do
    local b = quiet()
    local rng = RNG.new(seed)
    local cells, rect = Board.cloudRect(b, rng, 3, 2, 2)
    T.eq(#cells, 6)
    T.ok(rect.c >= 1 and rect.c + rect.w - 1 <= b.cols and rect.r >= 1 and rect.r + rect.h - 1 <= b.rows, "inside the board")
    for _, i in ipairs(cells) do
      local c, r = Board.cr(b, i)
      T.ok(c >= rect.c and c < rect.c + rect.w and r >= rect.r and r < rect.r + rect.h)
      T.eq(Board.cellTurns(b, "cloud", i), 2)
    end
    local probe = RNG.new(seed)
    probe:int(1, 4)
    probe:int(1, 4)
    T.eq(rng.state, probe.state, "exactly two draws")
  end
  local b = quiet()
  local cells, rect = Board.cloudRect(b, RNG.new(1), 9, 9, 1)
  T.eq(#cells, 30, "a patch bigger than the board is cut down to it")
  T.eq(rect.w, 6)
  T.eq(rect.h, 5)
end)

T.test("clouds change no rule: the same combos, the same moves, the same resolve", function()
  local b = Board.fromRows({ "FFFINL", "LDINLD", "NLDINL", "DINLDI", "LDINLD" })
  local plain = Board.findCombos(b)
  Board.setCells(b, "cloud", { 1, 2, 3, 7, 8, 9 }, 2)
  local clouded = Board.findCombos(b)
  T.eq(clouded, plain)
  local a, c = Board.copy(b), Board.copy(b)
  c.cloud = nil
  Board.applyPath(a, { 1, 7 })
  Board.applyPath(c, { 1, 7 })
  T.eq(a.cells, c.cells)
  local ra = Board.resolve(a, RNG.new(3))
  local rc = Board.resolve(c, RNG.new(3))
  T.eq(#ra.combos, #rc.combos)
  T.eq(a.cells, c.cells, "the board resolves identically with and without cloud")
  T.eq(a.cloud[1], 2, "the cloud stays on its cells")
end)

T.test("clouds tick down once per move and clear at 0; nothing is said on a board without them", function()
  local b = quiet()
  T.eq({ Board.tickCells(b, "cloud") }, {})
  Board.setCells(b, "cloud", { 1, 2 }, 2)
  local left, gone = Board.tickCells(b, "cloud")
  T.eq(left, { { cell = 1, turns = 1 }, { cell = 2, turns = 1 } })
  left, gone = Board.tickCells(b, "cloud")
  T.eq(gone, { 1, 2 })
  T.eq(b.cloud, nil)
end)

T.test("the clouds intent is honest and the action covers one patch", function()
  local e = { key = "kobold_vermin", attr = "fire", hp = 9000, maxHp = 9000, atk = 100, def = 0, cd = 1, cdMax = 1,
    step = 1, pattern = { "t_cloud" }, status = {}, dead = false }
  local run = { team = { { key = "murloc_tidehunter", attr = "frost", atk = 10, hp = 100, rcv = 10, leader = "murloc_tide",
    cd = 0, cdMax = 3, bound = 0 } }, enemies = { e }, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50,
    board = quiet(), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  T.eq(e.intent.w, 3)
  T.eq(e.intent.h, 2)
  T.eq(Describe.intent(e.intent), "Cloud: covers a 3x2 patch, 2 turns")
  T.eq(Describe.intentShort(e.intent), "Cloud: clouds 3x2, 2 turns")
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(4), events)
  T.eq(#events[1].clouded, 6)
  T.eq(events[1].rect.w, 3)
  T.eq(events[1].turns, 2)
  -- the event says where, never what is underneath
  for k in pairs(events[1]) do T.ok(k ~= "types" and k ~= "colors" and k ~= "cells", "no colour field: " .. tostring(k)) end
end)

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

T.test("a cloud cast in the enemy phase lasts exactly N moves, and a move through it matches as usual", function()
  local db, run = setup(5)
  local e = run.enemies[1]
  e.override = "t_cloud"
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  e.cd = 1
  local ev = Game.submitMove(db, { 1, 2 })
  T.ok(ofType(ev, "enemyAction", "clouds")[1], "the cloud landed")
  T.eq(#ofType(ev, "statusTick", "cloud"), 0, "it does not tick the turn it lands")
  local c = run.board.cells
  run.board = quiet()
  c = run.board.cells
  c[25], c[26], c[27], c[28] = "fire", "fire", "heal", "fire"
  Board.setCells(run.board, "cloud", { 25, 26, 27 }, 2)
  ev = Game.submitMove(db, { 28, 27 })
  T.ok(ofType(ev, "comboTotal")[1].combos >= 1, "the line under the cloud matched")
  ev = Game.submitMove(db, { 1, 2 })
  T.eq(ofType(ev, "statusTick", "cloud")[1].expired ~= nil, true)
end)

T.test("a normal run never grows a cloud or its events", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do T.ok(not x.clouded and x.what ~= "cloud", "no cloud events") end
    if db.run then T.eq(db.run.board.cloud, nil) end
  end
end)

T.test("a saved run keeps its clouds", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  Board.setCells(db.run.board, "cloud", { 3, 4, 9, 10 }, 2)
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.eq(copy.run.board.cloud, { [3] = 2, [4] = 2, [9] = 2, [10] = 2 })
end)

T.test("Heroic Westfall's Dust Devil opens with Dust Cloud; normal runs keep their pattern", function()
  local base = ns.Enemies.dust_devil.pattern
  local function find(heroic)
    local run = { dungeon = "westfall", floor = 2, team = {}, heroic = heroic or nil,
      modifier = heroic and ns.Util.deepCopy(ns.Dungeons.westfall.heroic.modifier) or nil }
    for seed = 1, 80 do
      for _, e in ipairs(ns.Run.floorEnemies(run, RNG.new(seed), false)) do if e.key == "dust_devil" then return e end end
    end
  end
  local n, h = find(false), find(true)
  T.ok(n and h, "the Dust Devil spawns on floor 2")
  T.eq(n.pattern, base)
  T.eq(h.pattern[1], "dust_cloud")
  T.eq(#h.pattern, #base + 1)
end)
