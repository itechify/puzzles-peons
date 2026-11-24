local T, ns = ...
-- Spinners (#23): the orb on a spinner advances one type per swap of the move (Board.SPIN_ORDER), so the result depends
-- only on the board and the path.
local Board, RNG, Combat, Game, Describe = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Describe

ns.EnemyActions.t_spin = { action = "spinners", name = "Spin", n = 3, turns = 2 }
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

T.test("the cycle is the five attributes then Heal, in Board.ORBS order; other orbs do not spin", function()
  T.eq(Board.SPIN_ORDER, { "fire", "frost", "nature", "holy", "shadow", "heal" })
  local seen, t = {}, "fire"
  for _ = 1, 6 do seen[#seen + 1] = t; t = Board.spinNext(t) end
  T.eq(seen, Board.SPIN_ORDER)
  T.eq(t, "fire", "six spins come back round")
  T.eq(Board.spinNext("blight"), nil)
  T.eq(Board.spinNext("bomb"), nil)
  T.eq(Board.spinNext("poison"), nil)
end)

T.test("Board.spin advances every orb on a spinner and nothing else", function()
  local b = quiet()
  Board.setCells(b, "spin", { 1, 14 }, 2)
  local before1, before14 = b.cells[1], b.cells[14]
  local changed = Board.spin(b)
  T.eq(changed, { 1, 14 })
  T.eq(b.cells[1], Board.spinNext(before1))
  T.eq(b.cells[14], Board.spinNext(before14))
  T.eq(b.cells[2], "nature", "a plain cell is unchanged")
  b.cells[1] = "blight"
  T.eq(Board.spin(b), { 14 }, "a Blight orb on a spinner stays")
end)

T.test("a path of k swaps spins the orb on the spinner k times; the same path always gives the same board", function()
  for k = 1, 9 do
    local b = quiet()
    Board.setCells(b, "spin", { 30 }, 3)
    local start = b.cells[30]
    -- a path that never touches cell 30: shuffle the top-left corner back and forth k times
    local path = { 1 }
    for s = 1, k do path[#path + 1] = (s % 2 == 1) and 2 or 1 end
    local swaps = Board.applyPath(b, path)
    T.eq(swaps, k)
    local want = start
    for _ = 1, k do want = Board.spinNext(want) end
    T.eq(b.cells[30], want, "after " .. k .. " swaps")
  end
  local a, b = quiet(), quiet()
  Board.setCells(a, "spin", { 8, 9, 20 }, 2)
  Board.setCells(b, "spin", { 8, 9, 20 }, 2)
  local path = { 1, 2, 8, 14, 15, 9 }
  Board.applyPath(a, path)
  Board.applyPath(b, path)
  T.eq(Board.serialize(a), Board.serialize(b))
end)

T.test("the held orb spins when it enters a spinner; a swap that moves nothing does not spin", function()
  local b = Board.fromRows({ "FIN...", "......", "......", "......", "......" })
  Board.setCells(b, "spin", { 2 }, 2)
  -- 1 -> 2: swap F with I, then the orb on cell 2 (the held Fire) becomes Frost
  Board.applyPath(b, { 1, 2 })
  T.eq(b.cells[1], "frost")
  T.eq(b.cells[2], "frost", "the held Fire advanced to Frost")
  local c = Board.fromRows({ "FIN...", "......", "......", "......", "......" })
  Board.setCells(c, "spin", { 2 }, 2)
  Board.applyPath(c, { 1, 1 })
  T.eq(c.cells[2], "frost", "no swap, no spin")
end)

T.test("a spinner keeps an enhanced orb enhanced", function()
  local b = quiet()
  Board.setMod(b, 5, "plus", 1)
  Board.setCells(b, "spin", { 5 }, 2)
  local before = b.cells[5]
  Board.spin(b)
  T.eq(b.cells[5], Board.spinNext(before))
  T.ok(Board.isEnhanced(b, 5), "the sparkle stays on the orb through its change of colour")
  -- and through a whole move: the enhanced orb is carried into a spinner and keeps its plus
  local c = quiet()
  Board.setMod(c, 1, "plus", 1)
  Board.setCells(c, "spin", { 2 }, 2)
  Board.applyPath(c, { 1, 2 })
  T.ok(Board.isEnhanced(c, 2), "the enhanced orb moved to cell 2 and spun there")
end)

T.test("a spinner keeps the orb's modifiers; a type change does not move the cell effect", function()
  local b = quiet()
  Board.setMod(b, 5, "lock", 1)
  Board.setMod(b, 5, Board.DIM, 2)
  Board.setCells(b, "spin", { 5 }, 2)
  Board.spin(b)
  T.ok(Board.isLocked(b, 5) and Board.isDim(b, 5))
  T.eq(b.spin[5], 2)
end)

T.test("spinRandom draws one shuffle and never doubles a spinner; spinners tick down and expire", function()
  local b = quiet()
  local r1, r2 = RNG.new(5), RNG.new(5)
  local a = Board.spinRandom(b, r1, 4, 3)
  T.eq(#a, 4)
  local cands = {}
  for i = 1, 30 do cands[i] = i end
  r2:shuffle(cands)
  T.eq(r1.state, r2.state)
  local more = Board.spinRandom(b, r1, 3, 2)
  for _, i in ipairs(more) do for _, j in ipairs(a) do T.ok(i ~= j) end end
  T.eq({ Board.tickCells(quiet(), "spin") }, {}, "none on the board, nothing to say")
  local left, gone = Board.tickCells(b, "spin")
  T.eq(#left, 7)
  T.eq(gone, {})
  left, gone = Board.tickCells(b, "spin")
  T.eq(#gone, 3, "the 2-move spinners are done after the second tick")
end)

T.test("the spinners intent is honest and the action puts them on the board", function()
  local e = { key = "kobold_vermin", attr = "fire", hp = 9000, maxHp = 9000, atk = 100, def = 0, cd = 1, cdMax = 1,
    step = 1, pattern = { "t_spin" }, status = {}, dead = false }
  local run = { team = { { key = "murloc_tidehunter", attr = "frost", atk = 10, hp = 100, rcv = 10, leader = "murloc_tide",
    cd = 0, cdMax = 3, bound = 0 } }, enemies = { e }, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50,
    board = quiet(), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  T.eq(Describe.intent(e.intent), "Spin: spins 3 cells, 2 turns")
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(4), events)
  T.eq(#events[1].spun, 3)
  T.eq(events[1].turns, 2)
  T.eq(events[1].changed, nil)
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

T.test("a spinner makes the move's result depend on the path length, and a saved run replays it identically", function()
  -- Row 5: F F H F N L. Cell 27 is a spinner: dragging 28 into 27 then back out spins it twice.
  local function play(path)
    local db, run = setup(5)
    local c = run.board.cells
    c[25], c[26], c[27], c[28] = "fire", "fire", "heal", "fire"
    Board.setCells(run.board, "spin", { 27 }, 3)
    local copy = ns.Util.deepCopy(db)
    local ev = Game.submitMove(db, path)
    return db, ev, copy
  end
  -- 28 -> 27: swap puts Fire on 27, then it spins to Frost: no F F F any more
  local db1, ev1 = play({ 28, 27 })
  T.eq(ofType(ev1, "comboTotal")[1].combos, 0, "the spinner turned the line's Fire into Frost")
  T.eq(ofType(ev1, "statusTick", "spin")[1].spun[1].cell, 27)
  -- Replaying the same move from the saved copy gives the same events and board.
  local db2, ev2, copy = play({ 28, 27 })
  local replay = Game.init(copy)
  local evR = Game.submitMove(replay, { 28, 27 })
  T.eq(Board.serialize(replay.run.board), Board.serialize(db1.run.board))
  T.eq(#evR, #ev1)
  T.eq(replay.run.rng, db1.run.rng)
end)

T.test("the spin lasts exactly the turns it was given: it ticks after each move and goes at 0", function()
  local db, run = setup(5)
  Board.setCells(run.board, "spin", { 30 }, 2)
  local ev = Game.submitMove(db, { 1, 2 })
  local t1 = ofType(ev, "statusTick", "spin")[1]
  T.eq(t1.spun, { { cell = 30, turns = 1 } })
  ev = Game.submitMove(db, { 1, 2 })
  local t2 = ofType(ev, "statusTick", "spin")[1]
  T.eq(t2.expired, { 30 })
  T.eq(run.board.spin, nil)
  ev = Game.submitMove(db, { 1, 2 })
  T.eq(#ofType(ev, "statusTick", "spin"), 0)
end)

T.test("a normal run never grows a spinner or its events", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do T.ok(not x.spun and x.what ~= "spin", "no spin events") end
    if db.run then T.eq(db.run.board.spin, nil) end
  end
end)

T.test("a saved run keeps its spinners", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  Board.setCells(db.run.board, "spin", { 3, 4 }, 2)
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.eq(copy.run.board.spin, { [3] = 2, [4] = 2 })
end)

T.test("Heroic Blackfathom's Twilight Aquamancer opens with Whirlpool; normal runs keep their pattern", function()
  local base = ns.Enemies.twilight_aquamancer.pattern
  local function find(heroic)
    local run = { dungeon = "blackfathom", floor = 5, team = {}, heroic = heroic or nil,
      modifier = heroic and ns.Util.deepCopy(ns.Dungeons.blackfathom.heroic.modifier) or nil }
    for seed = 1, 80 do
      for _, e in ipairs(ns.Run.floorEnemies(run, RNG.new(seed), false)) do if e.key == "twilight_aquamancer" then return e end end
    end
  end
  local n, h = find(false), find(true)
  T.ok(n and h, "the aquamancer spawns on floor 5")
  T.eq(n.pattern, base)
  T.eq(h.pattern[1], "whirlpool")
  T.eq(#h.pattern, #base + 1)
end)
