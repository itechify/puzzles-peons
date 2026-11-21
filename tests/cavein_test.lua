local T, ns = ...
-- Cave-in (Deadmines Heroic): the Defias Overseer's flood of the top row and left column. The cells, the enemy
-- action (no RNG), the water rules on the buried cells, the intent wording, and the Heroic-only pattern.
local Board, RNG, Combat, Describe, Run, Util = ns.Board, ns.RNG, ns.Combat, ns.Describe, ns.Run, ns.Util

-- A board with no matches anywhere (see boardmech_test).
local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }

local function mkRun(pattern, extra)
  local e = { key = "kobold_vermin", attr = "fire", hp = 9000, maxHp = 9000, atk = 100, def = 0, cd = 1, cdMax = 1,
    step = 1, pattern = pattern, status = {}, dead = false }
  local run = { team = { { key = "murloc_tidehunter", attr = "frost", atk = 10, hp = 100, rcv = 10, leader = "murloc_tide",
    cd = 0, cdMax = 3, bound = 0 } }, enemies = { e }, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50,
    board = Board.fromRows(QUIET), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  for k, v in pairs(extra or {}) do run[k] = v end
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  return run, e
end

------------------------------------------------------------------------ the cells

T.test("the cave-in buries the top row and left column: 10 cells on 6x5, cols + rows - 1 in general", function()
  local b = Board.fromRows(QUIET)
  T.eq(Board.caveInCells(b), { 1, 2, 3, 4, 5, 6, 7, 13, 19, 25 })
  T.eq(#Board.caveInCells(b), 10)
  T.eq(#Board.caveInCells(Board.new(7, 6)), 12, "7x6: cols + rows - 1")
  -- The dry cells are exactly the 5x4 at cols 2-6, rows 2-5.
  local buried = {}
  for _, i in ipairs(Board.caveInCells(b)) do buried[i] = true end
  for r = 2, 5 do
    for c = 2, 6 do T.ok(not buried[Board.idx(b, c, r)], "dry cell " .. c .. "," .. r) end
  end
  T.eq(Board.caveInCells(b), Board.caveInCells(Board.fromRows(QUIET)), "no RNG: the same cells every time")
end)

------------------------------------------------------------------------ the intent and the action

T.test("the cave-in intent names the area; the action buries exactly those cells and draws nothing", function()
  local run, e = mkRun({ "cave_in" })
  T.eq(e.intent.action, "flood")
  T.eq(e.intent.area, "cavein")
  T.eq(e.intent.rows, nil)
  T.eq(e.intent.n, nil)
  T.eq(Describe.intent(e.intent, run), "Cave-in: buries the top row and left column, 2 turns")
  T.eq(Describe.intentShort(e.intent, run), "Cave-in: top and left, 2 turns")
  local rng = RNG.new(42)
  local events = {}
  Combat.enemyAct(run, 1, rng, events)
  T.eq(rng.state, RNG.new(42).state, "no draw: the area is fixed")
  local act = events[1]
  T.eq(act.action, "flood")
  T.eq(act.cells, { 1, 2, 3, 4, 5, 6, 7, 13, 19, 25 })
  T.eq(act.turns, 2)
  for _, i in ipairs(act.cells) do T.eq(run.board.fx[i], { kind = "flooded", turns = 2 }) end
  T.ok(run.board.fx[8] == nil, "a dry cell stays dry")
end)

T.test("the Rising Water intents keep their wording (the cave-in branch changes nothing else)", function()
  local run, e = mkRun({ "rising_water" })
  T.eq(e.intent.area, nil)
  T.eq(Describe.intent(e.intent, run), "Rising Water: floods the bottom row, 2 turns")
  local frun, f = mkRun({ "flash_flood" })
  T.eq(Describe.intentShort(f.intent, frun), "Flash Flood: 6 cells, 2 turns")
end)

------------------------------------------------------------------------ the water rules on the buried cells

T.test("buried cells never match, dry cells still do, and the rubble recedes after two turns", function()
  local b = Board.fromRows(QUIET)
  -- Row 2, cols 2-4 (cells 8-10) fire on dry ground: a line that must still match.
  b.cells[8], b.cells[9], b.cells[10] = "fire", "fire", "fire"
  -- Row 1 fire too: all six would match, but the whole row is buried.
  for c = 1, 6 do b.cells[c] = "fire" end
  Board.flood(b, Board.caveInCells(b), 2)
  local dry, buried = false, false
  for _, cmb in ipairs(Board.findCombos(b)) do
    for _, i in ipairs(cmb.cells) do
      if Board.flooded(b, i) then buried = true end
    end
    if cmb.type == "fire" and table.concat(cmb.cells, ",") == "8,9,10" then dry = true end
  end
  T.ok(not buried, "no combo uses a buried cell")
  T.ok(dry, "the dry row still matches")
  local flooded, receded = Board.tickFlood(b)
  T.eq(#receded, 0)
  T.eq(#flooded, 10, "one turn left on every buried cell")
  flooded, receded = Board.tickFlood(b)
  T.eq(#receded, 10, "all ten dry out after two turns")
  T.ok(b.fx == nil, "the board carries no stale cave-in")
end)

------------------------------------------------------------------------ Heroic only

T.test("the Overseer's cave-in is Heroic only: a Deadmines Heroic run swaps the pattern at spawn, a normal run keeps it", function()
  T.eq(ns.Enemies.defias_overseer.pattern, { "slash", "rally" })
  T.eq(ns.Enemies.defias_overseer.heroicPattern, { "slash", "cave_in", "rally" })
  -- Force the floor-2 pool to the Overseer so the spawn does not depend on the picks.
  ns.Dungeons.deadmines.floors[2].pool = { "defias_overseer" }
  local function spawn(heroic)
    local run = { dungeon = "deadmines", floor = 2, floors = 6, team = { { key = "murloc_tidehunter", attr = "frost",
      atk = 10, hp = 100, rcv = 10, leader = "murloc_tide", cd = 0, cdMax = 3, bound = 0 } },
      status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50 }
    if heroic then
      run.heroic = true
      run.modifier = Util.deepCopy(ns.Dungeons.deadmines.heroic.modifier)
    end
    return Run.floorEnemies(run, RNG.new(5), false)
  end
  local normal, hero = spawn(false), spawn(true)
  T.eq(#normal, 2)
  T.eq(normal[1].pattern, { "slash", "rally" }, "normal runs keep the Overseer's pattern")
  T.eq(normal[2].pattern, { "slash", "rally" })
  T.eq(hero[1].pattern, { "slash", "cave_in", "rally" }, "Heroic adds the cave-in")
  T.eq(hero[2].pattern, { "slash", "cave_in", "rally" })
  -- Every Heroic-only move is a known action, like every normal one (content_test checks the rest).
  for key, d in pairs(ns.Enemies) do
    for _, a in ipairs(d.heroicPattern or {}) do T.ok(ns.EnemyActions[a], key .. " heroicPattern " .. a) end
  end
end)
