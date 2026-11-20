local T, ns = ...
-- Board mechanics (docs/DESIGN.md, "Board mechanics"): Rising Water (cell effects, board.fx) and
-- Volatile Bombs (orb state, board.meta). Board rules, enemy actions, the turn order and saves.
local Board, RNG, Combat, Game, Skills, Describe = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Skills, ns.Describe

-- Test-only actions (ns is a fresh namespace per test file).
ns.EnemyActions.t_flood = { action = "flood", name = "Water", rows = 1, turns = 2 }
ns.EnemyActions.t_flood_cells = { action = "flood", name = "Spill", cells = 5, turns = 3 }
ns.EnemyActions.t_bombs = { action = "bombs", name = "Bombs", n = 3, fuse = 2, mult = 2 }
ns.EnemyActions.t_bombs_flat = { action = "bombs", name = "Charges", n = 2, fuse = 3, dmg = 77 }
ns.EnemyActions.t_wait = { action = "wait", name = "Waits" }

-- A board with no matches anywhere (rows cycle so no column repeats three times).
local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }
local function quiet() return Board.fromRows(QUIET) end

local function ofType(events, t, what)
  local out = {}
  for _, e in ipairs(events) do
    if e.type == t and (not what or e.what == what or e.action == what) then out[#out + 1] = e end
  end
  return out
end

local function cellsOf(combos)
  local out = {}
  for _, c in ipairs(combos) do out[#out + 1] = c.type .. ":" .. table.concat(c.cells, ",") end
  return out
end

------------------------------------------------------------------------ Rising Water: matching

T.test("an orb on a flooded cell never counts toward a line", function()
  local b = quiet()
  -- Row 1: F F F at cells 1-3.
  b.cells[1], b.cells[2], b.cells[3] = "fire", "fire", "fire"
  T.eq(cellsOf(Board.findCombos(b)), { "fire:1,2,3" })
  Board.flood(b, { 2 }, 1)
  T.eq(#Board.findCombos(b), 0, "the flooded middle breaks the line")
  b.fx = nil
  Board.flood(b, { 3 }, 1)
  T.eq(#Board.findCombos(b), 0, "two dry orbs are not a line")
end)

T.test("a dry line of 3 beside a flooded orb still matches, without the flooded one", function()
  local b = quiet()
  for i = 1, 4 do b.cells[i] = "fire" end -- F F F F
  Board.flood(b, { 4 }, 2)
  T.eq(cellsOf(Board.findCombos(b)), { "fire:1,2,3" })
  -- F F F ~ F F (6 wide, 4 flooded): only the first three.
  b.cells[5], b.cells[6] = "fire", "fire"
  T.eq(cellsOf(Board.findCombos(b)), { "fire:1,2,3" })
  -- Vertical: column 1 F F F with row 2 flooded: no match there, the row still matches.
  b.cells[7], b.cells[13] = "fire", "fire"
  Board.flood(b, { 7 }, 2)
  T.eq(cellsOf(Board.findCombos(b)), { "fire:1,2,3" })
  -- A flooded orb never joins a combo through adjacency either (cell 4 touches 3 and stays).
  for _, c in ipairs(Board.findCombos(b)) do
    for _, i in ipairs(c.cells) do T.ok(not Board.flooded(b, i), "no flooded cell in a combo") end
  end
end)

T.test("dragging through water moves orbs; the water stays on its cells", function()
  local b = quiet()
  Board.flood(b, { 8, 9 }, 2)
  local held = b.cells[7]
  Board.applyPath(b, { 7, 8, 9, 10 })
  T.eq(b.cells[10], held)
  T.ok(Board.flooded(b, 8) and Board.flooded(b, 9) and not Board.flooded(b, 10))
  T.eq(b.fx[8].turns, 2)
  -- Orbs fall into and through flooded cells; the water does not fall.
  local c = quiet()
  Board.flood(c, { 25, 26, 27, 28, 29, 30 }, 2)
  c.cells[1], c.cells[2], c.cells[3] = "fire", "fire", "fire"
  local res = Board.resolve(c, RNG.new(5))
  T.eq(res.combos[1].type, "fire")
  T.eq(#Board.bottomRows(c, 1), 6)
  for _, i in ipairs(Board.bottomRows(c, 1)) do T.eq(c.fx[i].turns, 2, "the bottom row is still under water") end
  for i = 1, 30 do T.ok(c.cells[i] ~= nil and c.cells[i] ~= "bomb") end
end)

T.test("a dragged orb that lands on water cannot complete a line there", function()
  local b = quiet()
  -- Row 5 F F H F N L: swapping 28 (F) into 27 makes F F F at 25-27.
  b.cells[25], b.cells[26], b.cells[27], b.cells[28] = "fire", "fire", "heal", "fire"
  local dry = Board.copy(b)
  Board.applyPath(dry, { 28, 27 })
  T.eq(cellsOf(Board.findCombos(dry)), { "fire:25,26,27" })
  Board.flood(b, { 27 }, 1)
  Board.applyPath(b, { 28, 27 })
  T.eq(#Board.findCombos(b), 0)
end)

T.test("floods tick down, recede at 0, keep the longer count and drain", function()
  local b = quiet()
  Board.flood(b, { 1, 2 }, 2)
  Board.flood(b, { 2, 3 }, 1) -- cell 2 keeps 2 turns
  T.eq(b.fx[2].turns, 2)
  T.eq(b.fx[3].turns, 1)
  local flooded, receded = Board.tickFlood(b)
  T.eq(flooded, { { cell = 1, turns = 1 }, { cell = 2, turns = 1 } })
  T.eq(receded, { 3 })
  flooded, receded = Board.tickFlood(b)
  T.eq(flooded, {})
  T.eq(receded, { 1, 2 })
  T.eq(b.fx, nil, "an empty map goes away")
  Board.flood(b, Board.bottomRows(b, 2), 3)
  T.eq(Board.bottomRows(b, 2), { 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30 })
  T.eq(Board.drain(b), { 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30 })
  T.eq(b.fx, nil)
  T.eq(Board.drain(b), {})
end)

------------------------------------------------------------------------ Volatile Bombs: orb state

local function bomb(b, i, fuse, dmg)
  b.cells[i] = "bomb"
  b.meta = b.meta or {}
  b.meta[i] = { fuse = fuse, dmg = dmg or 100, src = "t_bombs", from = "kobold_vermin" }
end

T.test("a fuse travels with its orb along the drag path", function()
  local b = quiet()
  bomb(b, 7, 3)
  Board.applyPath(b, { 7, 8, 14, 15 })
  T.eq(b.cells[15], "bomb")
  T.eq(b.meta[15].fuse, 3)
  T.eq(b.meta[7], nil)
  -- The orb the bomb passed lands where the bomb was one step before, with no fuse.
  T.ok(b.cells[14] ~= "bomb" and b.meta[14] == nil)
  -- Swapping two bombs swaps their fuses.
  bomb(b, 16, 1)
  Board.swap(b, 15, 16)
  T.eq(b.meta[15].fuse, 1)
  T.eq(b.meta[16].fuse, 3)
end)

T.test("a fuse falls with its orb, and skyfall never brings bombs", function()
  local b = quiet()
  bomb(b, 1, 2) -- top of column 1
  b.cells[13], b.cells[14], b.cells[15] = "fire", "fire", "fire" -- row 3 match under it
  local res = Board.resolve(b, RNG.new(9), { weights = { fire = 1, bomb = 1000 } })
  T.eq(res.combos[1].type, "fire")
  T.eq(b.cells[7], "bomb", "the bomb fell one row")
  T.eq(b.meta[7].fuse, 2)
  T.eq(b.meta[1], nil)
  local n = 0
  for i = 1, 30 do if b.cells[i] == "bomb" then n = n + 1 end end
  T.eq(n, 1, "no bomb fell from the sky")
  -- A fresh fill and many refills never draw a bomb, whatever the weights.
  local w = { fire = 1, frost = 1, bomb = 50 }
  local f = Board.fill(Board.new(6, 5), RNG.new(4), w)
  for i = 1, 30 do T.ok(f.cells[i] ~= "bomb") end
end)

T.test("three bombs in a line clear like any match and are defused", function()
  local b = quiet()
  bomb(b, 13, 1); bomb(b, 14, 2); bomb(b, 16, 3)
  -- Swap 16 into 15: B B B at 13-15.
  Board.applyPath(b, { 16, 15 })
  local res = Board.resolve(b, RNG.new(2))
  T.eq(res.combos[1].type, "bomb")
  T.eq(res.combos[1].count, 3)
  T.eq(b.meta, nil, "every fuse went with its bomb")
  local s = Combat.summarize(res.combos)
  T.eq(s.total, #res.combos, "a bomb match counts as a combo")
  T.eq(s.distinct, 0, "but not as an attribute")
  T.eq(s.maxCount, 0, "and not for big-match leader skills")
end)

T.test("conversions and rerolls drop a bomb's state; placing bombs sets it", function()
  local b = quiet()
  local changed = Board.placeBombs(b, RNG.new(3), 4, 3, 250, "t_bombs", "kobold_vermin")
  T.eq(#changed, 4)
  for _, i in ipairs(changed) do
    T.eq(b.cells[i], "bomb")
    T.eq(b.meta[i], { fuse = 3, dmg = 250, src = "t_bombs", from = "kobold_vermin" })
  end
  Board.convert(b, "bomb", "frost")
  T.eq(b.meta, nil)
  Board.placeBombs(b, RNG.new(3), 4, 3, 250)
  Board.convertRandom(b, RNG.new(8), 30, "heal")
  T.eq(b.meta, nil, "a random conversion that hits a bomb defuses it")
  Board.placeBombs(b, RNG.new(3), 2, 3, 250)
  Board.flood(b, { 1 }, 2)
  Board.reroll(b, RNG.new(6))
  T.eq(b.meta, nil)
  T.ok(Board.flooded(b, 1), "the water stays through a reroll")
  -- Board.setType keeps state on a cell that stays a bomb.
  bomb(b, 5, 2)
  Board.setType(b, 5, "bomb")
  T.eq(b.meta[5].fuse, 2)
end)

T.test("fuses tick down and a bomb at 0 explodes into Blight", function()
  local b = quiet()
  bomb(b, 3, 1, 120); bomb(b, 9, 2, 80)
  local fuses, exploded = Board.tickFuses(b)
  T.eq(fuses, { { cell = 9, fuse = 1 } })
  T.eq(exploded, { { cell = 3, dmg = 120, src = "t_bombs", from = "kobold_vermin" } })
  T.eq(b.cells[3], "blight")
  fuses, exploded = Board.tickFuses(b)
  T.eq(fuses, {})
  T.eq(#exploded, 1)
  T.eq(b.meta, nil)
  -- Stray state on a non-bomb cell is dropped, not exploded.
  b.meta = { [1] = { fuse = 1, dmg = 5 } }
  fuses, exploded = Board.tickFuses(b)
  T.eq(#exploded, 0)
  T.eq(b.meta, nil)
end)

------------------------------------------------------------------------ serialization

T.test("serialize round-trips cell effects and orb state; plain strings are unchanged", function()
  local b = quiet()
  local plain = Board.serialize(b)
  T.eq(plain, table.concat(QUIET, "/"), "a plain board writes exactly the old format")
  bomb(b, 4, 2, 333)
  b.meta[4].from = nil
  bomb(b, 30, 1, 7)
  Board.flood(b, { 1, 2, 30 }, 2)
  b.fx[2].turns = 1
  local s = Board.serialize(b)
  T.eq(s, "INLXIN/LDINLD/NLDINL/DINLDI/LDINLX;w=1:2,2:1,30:2;m=4:2:333:t_bombs:,30:1:7:t_bombs:kobold_vermin")
  local r = Board.deserialize(s)
  T.eq(r.cells, b.cells)
  T.eq(r.fx, b.fx)
  T.eq(r.meta, b.meta)
  T.eq(Board.serialize(r), s)
  -- A string from before these mechanics (HEAD) reads as a plain board with no maps.
  local old = Board.deserialize("FFINLH/HLNIFF/FFINLH/HLNIFF/BBINLH")
  T.eq(old.fx, nil)
  T.eq(old.meta, nil)
  T.eq(old.cells[25], "blight")
  -- Board.copy is deep: changing the copy leaves the original alone.
  local c = Board.copy(b)
  c.meta[4].fuse = 9
  c.fx[1].turns = 9
  T.eq(b.meta[4].fuse, 2)
  T.eq(b.fx[1].turns, 2)
  T.eq(Board.copy(quiet()).fx, nil)
end)

------------------------------------------------------------------------ enemy actions, intents, effects

local function mkRun(pattern, atk)
  local e = { key = "kobold_vermin", attr = "fire", hp = 9000, maxHp = 9000, atk = atk or 100, def = 0, cd = 1, cdMax = 1,
    step = 1, pattern = pattern, status = {}, dead = false }
  local run = { team = { { key = "murloc_tidehunter", attr = "frost", atk = 10, hp = 100, rcv = 10, leader = "murloc_tide",
    cd = 0, cdMax = 3, bound = 0 } }, enemies = { e }, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50,
    board = quiet(), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  return run, e
end

T.test("flood intents are honest, and a row flood draws no RNG", function()
  local run, e = mkRun({ "t_flood" })
  T.eq(e.intent.rows, 1)
  T.eq(e.intent.turns, 2)
  T.eq(Describe.intent(e.intent, run), "Water: floods the bottom row, 2 turns")
  T.eq(Describe.intentShort(e.intent, run), "Water: bottom row, 2 turns")
  local rng = RNG.new(42)
  local events = {}
  Combat.enemyAct(run, 1, rng, events)
  T.eq(rng.state, RNG.new(42).state, "no draw")
  T.eq(events[1].action, "flood")
  T.eq(events[1].cells, { 25, 26, 27, 28, 29, 30 })
  T.eq(events[1].turns, 2)
  -- Random cells: drawn when it lands, only from dry cells.
  local run2, e2 = mkRun({ "t_flood_cells" })
  T.eq(e2.intent.n, 5)
  T.eq(e2.intent.rows, nil)
  T.eq(Describe.intent(e2.intent, run2), "Spill: floods 5 cells, 3 turns")
  Board.flood(run2.board, Board.bottomRows(run2.board, 4), 1)
  events = {}
  Combat.enemyAct(run2, 1, RNG.new(3), events)
  T.eq(#events[1].cells, 5)
  for _, i in ipairs(events[1].cells) do
    T.ok(i <= 6, "only the dry top row was left")
    T.eq(run2.board.fx[i].turns, 3)
  end
end)

T.test("bomb intents carry count, fuse and damage; the action places them", function()
  local run, e = mkRun({ "t_bombs" }, 150)
  T.eq(e.intent.n, 3)
  T.eq(e.intent.fuse, 2)
  T.eq(e.intent.amount, 300, "ATK x mult")
  T.eq(Describe.intent(e.intent, run), "Bombs: 3 bombs, 300 dmg each after 2 turns")
  T.eq(Describe.intentShort(e.intent, run), "Bombs: 3 bombs, 300 dmg in 2 turns")
  e.status.enraged = true
  T.eq(Combat.makeIntent(run, e, RNG.new(1)).amount, 450, "enrage raises it like an attack")
  e.status.enraged = nil
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(11), events)
  local ev = events[1]
  T.eq(ev.action, "bombs")
  T.eq(#ev.changed, 3)
  T.eq(ev.to, "bomb")
  T.eq(ev.fuse, 2)
  T.eq(ev.dmg, 300)
  for _, i in ipairs(ev.changed) do
    T.eq(run.board.meta[i], { fuse = 2, dmg = 300, src = "t_bombs", from = "kobold_vermin" })
  end
  local run2, e2 = mkRun({ "t_bombs_flat" })
  T.eq(e2.intent.amount, 77, "a flat dmg wins over ATK")
end)

T.test("the board tick: water and fuses, explosions through the team's mitigation", function()
  local run = mkRun({ "t_wait" })
  local events = {}
  Combat.tickBoard(run, events)
  T.eq(#events, 0, "a plain board emits nothing")
  Board.flood(run.board, { 1, 2 }, 1)
  Board.flood(run.board, { 3 }, 2)
  bomb(run.board, 10, 1, 300); bomb(run.board, 11, 1, 300); bomb(run.board, 12, 2, 300)
  run.status.shield = { reduce = 0.5, turns = 2 }
  Combat.tickBoard(run, events)
  local fl = ofType(events, "statusTick", "flood")[1]
  T.eq(fl.receded, { 1, 2 })
  T.eq(fl.flooded, { { cell = 3, turns = 1 } })
  T.eq(fl.expired, nil)
  local fu = ofType(events, "statusTick", "fuse")[1]
  T.eq(fu.fuses, { { cell = 12, fuse = 1 } })
  local ex = ofType(events, "explode")[1]
  T.eq(ex.cells, { 10, 11 })
  T.eq(ex.hits, { 150, 150 }, "the team shield halves each blast")
  T.eq(ex.amount, 300)
  T.eq(ex.hp, 700)
  T.eq(ex.hpBefore, 1000)
  T.eq(ex.to, "blight")
  T.eq(ex.text, "Bombs")
  T.eq(ex.from, "kobold_vermin")
  T.eq(run.hp, 700)
  T.eq(run.board.cells[10], "blight")
  events = {}
  run.hp = 100
  Combat.tickBoard(run, events)
  T.eq(ofType(events, "statusTick", "flood")[1].expired, true)
  T.eq(ofType(events, "explode")[1].hp, 0, "a blast can take the team to 0")
  T.eq(run.board.fx, nil)
  T.eq(run.board.meta, nil)
end)

T.test("drain and defuse effects; a set conversion defuses too", function()
  local run = mkRun({ "t_wait" })
  Board.flood(run.board, { 5, 6 }, 2)
  bomb(run.board, 1, 2); bomb(run.board, 20, 3)
  run.board.cells[2] = "blight"
  local effects = Skills.applyEffects(run, { { kind = "drain" }, { kind = "defuse" } }, RNG.new(1))
  T.eq(effects[1], { kind = "drain", cells = { 5, 6 } })
  T.eq(effects[2], { kind = "defuse", to = "fire", changed = { 1, 20 } })
  T.eq(run.board.fx, nil)
  T.eq(run.board.meta, nil)
  T.eq(run.board.cells[20], "fire")
  T.eq(Describe.active and true, true)
  bomb(run.board, 3, 2)
  local e2 = Skills.applyEffects(run, { { kind = "convert", from = { "bomb", "blight" }, to = "fire" } }, RNG.new(1))
  T.eq(e2[1].changed, { 2, 3 })
  T.eq(run.board.meta, nil)
  bomb(run.board, 4, 2)
  T.eq(Skills.applyEffects(run, { { kind = "defuse", to = "holy" } }, RNG.new(1))[1].changed, { 4 })
  T.eq(run.board.cells[4], "holy")
end)

------------------------------------------------------------------------ the turn order (Game)

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  db.profile.tutorial.drag = true
  return db
end

-- One living enemy that cannot be killed or hurt the team, and a known quiet board.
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

-- Row 5 F F H F N L: the path {28, 27} makes F F F at 25-27 (and nothing else on the board).
local MATCH_PATH = { 28, 27 }
local function matchBoard(run)
  local fx = run.board.fx
  run.board = quiet()
  run.board.fx = fx
  local c = run.board.cells
  c[25], c[26], c[27], c[28] = "fire", "fire", "heal", "fire"
end

T.test("a flood of N turns blocks exactly the next N moves (cast in the enemy phase)", function()
  local db, run = setup(5)
  local e = run.enemies[1]
  e.override = "t_flood"
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  e.cd = 1
  local ev = Game.submitMove(db, { 1, 2 })
  local act = ofType(ev, "enemyAction", "flood")[1]
  T.ok(act, "the flood landed in the enemy phase")
  T.eq(act.cells, { 25, 26, 27, 28, 29, 30 })
  T.eq(#ofType(ev, "statusTick", "flood"), 0, "it does not tick the turn it lands")
  for move = 1, 2 do
    matchBoard(run)
    ev = Game.submitMove(db, MATCH_PATH)
    T.eq(ofType(ev, "comboTotal")[1].combos, 0, "move " .. move .. " under water: no match")
    local tick = ofType(ev, "statusTick", "flood")[1]
    T.ok(tick, "the water ticks after the move")
    if move == 1 then T.eq(tick.flooded[1].turns, 1) else T.eq(tick.receded, { 25, 26, 27, 28, 29, 30 }); T.eq(tick.expired, true) end
  end
  T.eq(run.board.fx, nil)
  matchBoard(run)
  ev = Game.submitMove(db, MATCH_PATH)
  T.ok(ofType(ev, "comboTotal")[1].combos >= 1, "dry again: the same move matches")
  T.eq(#ofType(ev, "statusTick", "flood"), 0, "and the log has no water events")
end)

T.test("a preemptive flood also covers exactly N moves", function()
  local db, run = setup(6)
  local e = run.enemies[1]
  e.intent = Combat.makeIntent(run, { key = e.key, atk = 1, pattern = { "t_flood" }, step = 1, maxHp = 1, status = {} }, RNG.new(1))
  Combat.enemyAct(run, 1, RNG.new(1), {}, true)
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  e.cd = 5
  local results = {}
  for move = 1, 3 do
    matchBoard(run)
    results[move] = ofType(Game.submitMove(db, MATCH_PATH), "comboTotal")[1].combos
  end
  T.eq(results[1], 0)
  T.eq(results[2], 0)
  T.ok(results[3] >= 1)
end)

T.test("bombs: fuses burn after the move, then explode for team damage and leave Blight", function()
  local db, run = setup(7)
  local e = run.enemies[1]
  e.override = "t_bombs_flat"
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  e.cd = 1
  local ev = Game.submitMove(db, { 1, 2 })
  local act = ofType(ev, "enemyAction", "bombs")[1]
  T.eq(#act.changed, 2)
  local cells = {}
  for i in pairs(run.board.meta) do cells[#cells + 1] = i end
  T.eq(#cells, 2)
  -- Move with no match (column 6 rows 1-2 never matter on the quiet layout).
  local hp0 = run.hp
  ev = Game.submitMove(db, { 6, 12 })
  local tick = ofType(ev, "statusTick", "fuse")[1]
  T.ok(tick and #tick.fuses == 2 and tick.fuses[1].fuse == 2, "fuse 3 -> 2 after the first move")
  ev = Game.submitMove(db, { 6, 12 })
  T.eq(#ofType(ev, "explode"), 0)
  -- Order: the fuse ticks after the board resolves and before the enemy phase.
  local order = {}
  for _, x in ipairs(ev) do order[#order + 1] = x.type .. (x.what and (":" .. x.what) or "") end
  local s = table.concat(order, " ")
  T.ok(s:find("board.-comboTotal.-statusTick:fuse.-countdown"), s)
  ev = Game.submitMove(db, { 6, 12 })
  local ex = ofType(ev, "explode")[1]
  T.ok(ex, "fuse 3: it goes off after the third move")
  T.eq(#ex.cells, 2)
  T.eq(ex.amount, 154)
  T.eq(run.hp, hp0 - 154)
  for _, i in ipairs(ex.cells) do T.eq(run.board.cells[i], "blight") end
  T.eq(run.board.meta, nil)
end)

T.test("matching bombs defuses them: no explosion later", function()
  local db, run = setup(8)
  bomb(run.board, 13, 1, 500); bomb(run.board, 14, 1, 500); bomb(run.board, 16, 1, 500)
  local hp0 = run.hp
  local ev = Game.submitMove(db, { 16, 15 })
  local combos = ofType(ev, "board")[1].steps[1].combos
  T.eq(combos[1].type, "bomb")
  T.ok(ofType(ev, "comboTotal")[1].combos >= 1)
  T.eq(#ofType(ev, "explode"), 0)
  T.eq(#ofType(ev, "statusTick", "fuse"), 0, "no bombs left: no fuse event")
  T.eq(run.board.meta, nil)
  T.eq(run.hp, hp0)
end)

T.test("an explosion can defeat the team; the enemies then do not act", function()
  local db, run = setup(9)
  run.enemies[1].cd = 1
  bomb(run.board, 1, 1, 99999)
  local ev = Game.submitMove(db, { 6, 12 })
  T.ok(ofType(ev, "explode")[1])
  T.eq(#ofType(ev, "enemyAction"), 0)
  T.eq(#ofType(ev, "countdown"), 0)
  T.ok(ofType(ev, "defeat")[1])
  T.eq(db.run, nil)
  local rc = db.lastResult.recap
  T.eq(rc.cause, "bigHit")
  T.eq(rc.causeInfo.text, "Bombs")
  T.eq(rc.lastHit.text, "Bombs")
end)

T.test("a move that clears the floor stops the clock: no fuse or water tick that turn", function()
  local db, run = setup(10)
  local e = run.enemies[1]
  e.hp, e.def, e.status = 1, 0, {}
  run.board = Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
  -- A bomb and water on cells the tutorial move leaves alone are irrelevant: the tick is what matters.
  bomb(run.board, 30, 1, 99999)
  Board.flood(run.board, { 29 }, 1)
  local ev = Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path)
  T.ok(ofType(ev, "floorClear")[1], "the floor was cleared")
  T.eq(#ofType(ev, "explode"), 0)
  T.eq(#ofType(ev, "statusTick", "fuse"), 0)
  T.eq(#ofType(ev, "statusTick", "flood"), 0)
  T.ok(db.run and db.run.hp > 0)
  -- Water and bombs are board state: they carry to the next floor with the orbs, counts unchanged.
  T.eq(db.run.floor, 2)
  T.eq(db.run.board.fx[29], { kind = "flooded", turns = 1 })
  T.eq(db.run.board.meta[30].fuse, 1)
end)

T.test("a normal run never grows the maps or the new events", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do
      T.ok(x.type ~= "explode" and x.what ~= "flood" and x.what ~= "fuse", "no board-mechanic events")
    end
    if db.run then
      T.eq(db.run.board.fx, nil)
      T.eq(db.run.board.meta, nil)
    end
  end
end)

------------------------------------------------------------------------ saves

T.test("a saved run keeps water and bombs through Game.init; bad state is repaired", function()
  local db, run = setup(11)
  Board.flood(run.board, { 1, 2 }, 2)
  bomb(run.board, 7, 2, 300)
  run.board.cells[8] = "bomb" -- a bomb with no state
  run.board.meta[9] = { fuse = 1, dmg = 5 } -- state on a cell that is not a bomb
  run.board.fx[40] = { kind = "flooded", turns = 2 } -- off the board
  run.board.fx[3] = { kind = "lava", turns = 2 } -- unknown kind
  db = Game.init(db)
  T.ok(db.run, "the run resumes")
  local b = db.run.board
  T.eq(b.fx, { [1] = { kind = "flooded", turns = 2 }, [2] = { kind = "flooded", turns = 2 } })
  T.eq(b.meta[7].fuse, 2)
  T.eq(b.meta[8], { fuse = 2, dmg = 0 }, "a bomb with no state gets a short harmless fuse")
  T.eq(b.meta[9], nil)
  -- A board with no maps keeps exactly its old shape.
  local db2 = newDb()
  Game.startRun(db2, "elwynn", 3)
  db2 = Game.init(db2)
  local keys = {}
  for k in pairs(db2.run.board) do keys[#keys + 1] = k end
  table.sort(keys)
  T.eq(keys, { "cells", "cols", "rows" })
end)
