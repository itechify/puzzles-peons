local T, ns = ...
-- Tape (#22): a column or row taped for N moves is a wall (like a locked orb), but its orbs still match and fall.
local Board, RNG, Combat, Game, Describe, DragPath = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Describe, ns.DragPath

ns.EnemyActions.t_tape = { action = "tape", name = "Tape", axis = "col", n = 1, turns = 2 }
ns.EnemyActions.t_tape_rows = { action = "tape", name = "Tape Rows", axis = "row", n = 2, turns = 3 }
ns.EnemyActions.t_wait = { action = "wait", name = "Waits" }

local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }
local function quiet() return Board.fromRows(QUIET) end
local function idx(c, r) return (r - 1) * 6 + c end

local function ofType(events, t, what)
  local out = {}
  for _, e in ipairs(events) do
    if e.type == t and (not what or e.what == what or e.action == what) then out[#out + 1] = e end
  end
  return out
end

T.test("tapeLines tapes whole columns or rows, caps at 2 lines and draws one shuffle", function()
  local b = quiet()
  local cells, lines = Board.tapeLines(b, RNG.new(3), "col", 1, 2)
  T.eq(#cells, 5)
  T.eq(#lines, 1)
  for _, i in ipairs(cells) do T.eq(Board.cellTurns(b, "tape", i), 2) end
  local c = quiet()
  local cells2, lines2 = Board.tapeLines(c, RNG.new(3), "row", 5, 3)
  T.eq(#lines2, 2, "never more than two lines")
  T.eq(#cells2, 12)
  local r1, r2 = RNG.new(8), RNG.new(8)
  Board.tapeLines(quiet(), r1, "col", 1, 2)
  r2:shuffle({ 1, 2, 3, 4, 5, 6 })
  T.eq(r1.state, r2.state, "one shuffle of the line numbers")
end)

T.test("a taped cell is a wall; walls and locks both count; a legal swap always remains", function()
  local b = quiet()
  Board.setCells(b, "tape", { 3 }, 2)
  T.ok(Board.isTaped(b, 3) and Board.isWall(b, 3) and not Board.isWall(b, 4))
  Board.setMod(b, 4, "lock", 1)
  T.ok(Board.isWall(b, 4))
  -- tape two columns and lock everything else: no legal swap, and lock() refuses the move that would end it
  local d = quiet()
  Board.tapeLines(d, RNG.new(1), "col", 2, 2)
  local all = {}
  for i = 1, 30 do all[#all + 1] = i end
  Board.lock(d, all)
  T.ok(Board.hasLegalSwap(d), "locking stops before the last legal swap goes")
  -- tape can be refused when locks already leave only a couple of free orbs
  local e = quiet()
  local free = { idx(1, 1), idx(2, 1) }
  local lockThese = {}
  for i = 1, 30 do if i ~= free[1] and i ~= free[2] then lockThese[#lockThese + 1] = i end end
  for _, i in ipairs(lockThese) do Board.setMod(e, i, "lock", 1) end
  T.ok(Board.hasLegalSwap(e))
  local cells = Board.tapeLines(e, RNG.new(2), "col", 1, 2)
  T.ok(Board.hasLegalSwap(e), "tape that would end every swap is not cast")
  T.ok(#cells == 0 or Board.hasLegalSwap(e))
end)

T.test("tape ticks down, comes off at 0 and says nothing on a board without it", function()
  local b = quiet()
  T.eq({ Board.tickCells(b, "tape") }, {})
  Board.setCells(b, "tape", { 5, 6 }, 2)
  Board.setCells(b, "tape", { 6 }, 1)
  T.eq(b.tape[6], 2, "a longer count wins")
  local left, gone = Board.tickCells(b, "tape")
  T.eq(left, { { cell = 5, turns = 1 }, { cell = 6, turns = 1 } })
  T.eq(gone, {})
  left, gone = Board.tickCells(b, "tape")
  T.eq(gone, { 5, 6 })
  T.eq(b.tape, nil)
end)

T.test("taped orbs still match and fall, and the tape stays on its cell", function()
  local b = Board.fromRows({ "FIN...", "FDL...", "FNL...", "......", "......" })
  Board.setCells(b, "tape", { 1, 7, 13 }, 2)
  local combos = Board.findCombos(b)
  T.eq(#combos, 1, "three taped Fire orbs in a column match")
  Board.clear(b, combos)
  local falls = Board.gravity(b)
  T.eq(b.tape[7], 2, "the tape did not move")
  local g = Board.fromRows({ "F.....", "I.....", "......", "......", "......" })
  Board.setCells(g, "tape", { 1 }, 2)
  Board.gravity(g)
  T.eq(g.cells[25], "frost")
  T.eq(g.tape[1], 2)
  T.ok(#falls >= 0)
end)

T.test("serialize round-trips tape, clouds and spinners; a plain board is unchanged", function()
  local b = quiet()
  Board.setCells(b, "tape", { 4, 10 }, 2)
  Board.setCells(b, "cloud", { 1, 2 }, 3)
  Board.setCells(b, "spin", { 30 }, 1)
  local s = Board.serialize(b)
  T.ok(s:find(";t=4:2,10:2;c=1:3,2:3;s=30:1", 1, true), s)
  local back = Board.deserialize(s)
  T.eq(back.tape, { [4] = 2, [10] = 2 })
  T.eq(back.cloud, { [1] = 3, [2] = 3 })
  T.eq(back.spin, { [30] = 1 })
  T.eq(Board.serialize(back), s)
  T.eq(Board.serialize(Board.copy(back)), s)
  T.eq(Board.serialize(quiet()), table.concat(QUIET, "/"))
end)

T.test("the drag tracker stops at taped cells with the same wall predicate as locks", function()
  local b = quiet()
  Board.setCells(b, "tape", { 3, 9, 15, 21, 27 }, 2)   -- column 3
  Board.setMod(b, 11, "lock", 1)
  local wall = function(c) return Board.isWall(b, c) end
  local t = DragPath.new(6, 5, 1, 0.5, 0.5, wall)
  for s = 1, 40 do t:moveTo(0.5 + s * 0.125, 0.5) end
  T.eq(t.path, { 1, 2 }, "stopped before the taped column")
  local u = DragPath.new(6, 5, 12, 5.5, 1.5, wall)
  for s = 1, 20 do u:moveTo(5.5 - s * 0.1, 1.5) end
  for _, c in ipairs(u.path) do T.ok(not wall(c)) end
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

T.test("Game.submitMove rejects a path that starts on or enters tape: reason taped, no turn, no RNG", function()
  local db, run = setup(5)
  Board.setCells(run.board, "tape", { 2, 8, 14, 20, 26 }, 2)
  local board, rngState, turn = Board.serialize(run.board), run.rng, run.turn
  for _, path in ipairs({ { 2, 3 }, { 1, 2 }, { 1, 7, 8, 9 } }) do
    local ev, why = Game.submitMove(db, path)
    T.eq(#ev, 0)
    T.eq(why, "taped")
    T.eq(Board.serialize(run.board), board)
    T.eq(run.rng, rngState)
    T.eq(run.turn, turn)
  end
  local ev, why = Game.submitMove(db, { 3, 4 })
  T.ok(#ev > 0 and not why, "a path clear of the tape is fine")
end)

T.test("a move through taped orbs still matches them", function()
  local db, run = setup(5)
  local c = run.board.cells
  c[25], c[26], c[27], c[28] = "fire", "fire", "heal", "fire"
  Board.setCells(run.board, "tape", { 25, 26 }, 2)
  local ev = Game.submitMove(db, { 28, 27 })
  T.ok(ofType(ev, "comboTotal")[1].combos >= 1, "F F F with two taped orbs matched")
end)

T.test("the tape intent is honest; the action tapes lines; tape cast in the enemy phase lasts exactly N moves", function()
  local db, run = setup(5)
  local e = run.enemies[1]
  e.override = "t_tape"
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  e.cd = 1
  T.eq(e.intent.axis, "col")
  T.eq(Describe.intent(e.intent), "Tape: tapes a column, 2 turns")
  local ev = Game.submitMove(db, { 1, 2 })
  local act = ofType(ev, "enemyAction", "tape")[1]
  T.ok(act and #act.taped == 5 and #act.lines == 1, "five cells of one column")
  T.eq(act.axis, "col")
  T.eq(#ofType(ev, "statusTick", "tape"), 0, "it does not tick the turn it lands")
  -- find a path clear of the tape for the next two moves; each ticks the tape down
  local function clear()
    for i = 1, 29 do
      if not Board.isTaped(run.board, i) and not Board.isTaped(run.board, i + 1) and i % 6 ~= 0 then return { i, i + 1 } end
    end
  end
  for move = 1, 2 do
    ev = Game.submitMove(db, clear())
    local tick = ofType(ev, "statusTick", "tape")[1]
    T.ok(tick, "the tape ticks after the move")
    if move == 1 then T.eq(tick.taped[1].turns, 1) else T.eq(#tick.expired, 5) end
  end
  T.eq(run.board.tape, nil)
  local rows = { Describe.tapeWhat({ n = 2, axis = "row" }), Describe.tapeWhat({ n = 1, axis = "col" }) }
  T.eq(rows, { "2 rows", "a column" })
end)

T.test("a normal run never grows tape or its events", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do T.ok(not x.taped and x.what ~= "tape", "no tape events") end
    if db.run then T.eq(db.run.board.tape, nil) end
  end
end)

T.test("a saved run keeps tape; malformed entries are dropped", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  local b = db.run.board
  Board.setCells(b, "tape", { 4, 10 }, 2)
  b.tape[99] = 2
  b.tape[5] = 0
  b.tape[6] = "x"
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.ok(copy.run)
  T.eq(copy.run.board.tape, { [4] = 2, [10] = 2 })
end)

T.test("Heroic Deadmines' Goblin Engineer opens with Duct Tape; normal runs keep their pattern", function()
  local base = ns.Enemies.goblin_engineer.pattern
  local function find(heroic)
    local run = { dungeon = "deadmines", floor = 1, team = {}, heroic = heroic or nil,
      modifier = heroic and ns.Util.deepCopy(ns.Dungeons.deadmines.heroic.modifier) or nil }
    for seed = 1, 60 do
      for _, e in ipairs(ns.Run.floorEnemies(run, RNG.new(seed), false)) do if e.key == "goblin_engineer" then return e end end
    end
  end
  local n, h = find(false), find(true)
  T.ok(n and h, "the engineer spawns on floor 1")
  T.eq(n.pattern, base)
  T.eq(h.pattern[1], "duct_tape")
  T.eq(#h.pattern, #base + 1)
end)
