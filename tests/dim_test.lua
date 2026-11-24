local T, ns = ...
-- Dimmed (unmatchable) orbs (#24): the "unmatchable" orb modifier with a turn count.
local Board, RNG, Combat, Game, Describe = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Describe

ns.EnemyActions.t_dim = { action = "dim", name = "Dim", n = 3, turns = 2 }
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

T.test("a dimmed orb never counts in a line and breaks it, like an orb under water", function()
  local b = Board.fromRows({ "FFFINL", "LDINLD", "NLDINL", "DINLDI", "LDINLD" })
  T.eq(#Board.findCombos(b), 1)
  Board.setMod(b, 2, Board.DIM, 2)
  T.eq(#Board.findCombos(b), 0, "the dimmed middle breaks the line")
  Board.setMod(b, 2, Board.DIM, nil)
  Board.setMod(b, 3, Board.DIM, 2)
  T.eq(#Board.findCombos(b), 0, "two normal orbs are not a line")
  -- FFFF with the last one dimmed is still a 3-match of the first three
  local c = Board.fromRows({ "FFFFNL", "LDINLD", "NLDINL", "DINLDI", "LDINLD" })
  Board.setMod(c, 4, Board.DIM, 1)
  local combos = Board.findCombos(c)
  T.eq(#combos, 1)
  T.eq(combos[1].cells, { 1, 2, 3 })
  -- a dimmed orb never joins a vertical combo through adjacency either
  for _, cb in ipairs(combos) do for _, i in ipairs(cb.cells) do T.ok(not Board.isDim(c, i)) end end
end)

T.test("a dimmed orb moves, swaps and falls with its dimming and keeps its other modifiers", function()
  local b = quiet()
  Board.setMod(b, 1, Board.DIM, 3)
  Board.setMod(b, 1, "lock", 1)
  Board.swap(b, 1, 2)
  T.ok(Board.isDim(b, 2) and not Board.isDim(b, 1))
  T.eq(Board.mod(b, 2, Board.DIM), 3)
  Board.setType(b, 2, "fire")
  T.eq(Board.mod(b, 2, Board.DIM), 3, "a type change keeps it")
  local g = Board.fromRows({ "F.....", "I.....", "......", "......", "......" })
  Board.setMod(g, 1, Board.DIM, 2)
  Board.gravity(g)
  T.ok(Board.isDim(g, 25) or Board.isDim(g, 19), "it fell with its orb")
  T.eq(g.mods and g.mods[1], nil)
end)

T.test("dimRandom marks that many orbs, draws like a shuffle and never marks one twice", function()
  local b = quiet()
  local r1, r2 = RNG.new(9), RNG.new(9)
  local a = Board.dimRandom(b, r1, 4, 2)
  T.eq(#a, 4)
  T.eq(Board.dimRandom(Board.copy(quiet()), r2, 4, 2), a, "same seed, same cells")
  T.eq(r1.state, r2.state)
  local more = Board.dimRandom(b, r1, 3, 5)
  for _, i in ipairs(more) do for _, j in ipairs(a) do T.ok(i ~= j) end end
  T.eq(Board.mod(b, more[1], Board.DIM), 5)
end)

T.test("tickMods counts down, removes at 0 and says nothing on a board with no dimming", function()
  local b = quiet()
  T.eq({ Board.tickMods(b, Board.DIM) }, {}, "no mods at all")
  Board.setMod(b, 4, "lock", 1)
  T.eq({ Board.tickMods(b, Board.DIM) }, {}, "mods without the key")
  Board.setMod(b, 5, Board.DIM, 2)
  Board.setMod(b, 9, Board.DIM, 1)
  local left, gone = Board.tickMods(b, Board.DIM)
  T.eq(left, { { cell = 5, turns = 1 } })
  T.eq(gone, { 9 })
  T.ok(not Board.isDim(b, 9))
  left, gone = Board.tickMods(b, Board.DIM)
  T.eq(left, {})
  T.eq(gone, { 5 })
  T.eq(b.mods and b.mods[4], { lock = 1 }, "the lock is untouched")
end)

T.test("serialize round-trips a dimming; a clear or a reroll drops it", function()
  local b = quiet()
  Board.setMod(b, 7, Board.DIM, 2)
  local s = Board.serialize(b)
  T.ok(s:find(";o=7:unmatchable=2", 1, true), s)
  T.ok(Board.isDim(Board.deserialize(s), 7))
  Board.reroll(b, RNG.new(2))
  T.eq(b.mods, nil)
end)

T.test("the dim intent is honest and the action dims that many orbs", function()
  local e = { key = "kobold_vermin", attr = "fire", hp = 9000, maxHp = 9000, atk = 100, def = 0, cd = 1, cdMax = 1,
    step = 1, pattern = { "t_dim" }, status = {}, dead = false }
  local run = { team = { { key = "murloc_tidehunter", attr = "frost", atk = 10, hp = 100, rcv = 10, leader = "murloc_tide",
    cd = 0, cdMax = 3, bound = 0 } }, enemies = { e }, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50,
    board = quiet(), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  T.eq(e.intent.n, 3)
  T.eq(e.intent.turns, 2)
  T.eq(Describe.intent(e.intent), "Dim: dims 3 orbs, 2 turns")
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(4), events)
  T.eq(#events[1].dimmed, 3)
  T.eq(events[1].turns, 2)
  T.eq(events[1].changed, nil, "a dimming is not a type change")
end)

------------------------------------------------------------------------ the turn order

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

T.test("a dimming cast in the enemy phase blocks exactly the next N moves, then ticks away", function()
  local db, run = setup(5)
  local e = run.enemies[1]
  e.override = "t_dim"
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  e.cd = 1
  local ev = Game.submitMove(db, { 1, 2 })
  local act = ofType(ev, "enemyAction", "dim")[1]
  T.ok(act and #act.dimmed == 3, "the dimming landed")
  T.eq(#ofType(ev, "statusTick", "dim"), 0, "it does not tick the turn it lands")
  -- Row 5: F F H F, the drag lines up F F F on cells 25-27; dim cell 26 so the line cannot form.
  local function matchBoard()
    run.board = quiet()
    local c = run.board.cells
    c[25], c[26], c[27], c[28] = "fire", "fire", "heal", "fire"
    Board.setMod(run.board, 26, Board.DIM, nil)
  end
  for move = 1, 2 do
    matchBoard()
    Board.setMod(run.board, 26, Board.DIM, 3 - move)
    local before = Board.mod(run.board, 26, Board.DIM)
    ev = Game.submitMove(db, { 28, 27 })
    T.eq(ofType(ev, "comboTotal")[1].combos, 0, "move " .. move .. ": the dimmed orb breaks the line")
    local tick = ofType(ev, "statusTick", "dim")[1]
    T.ok(tick, "the dimming ticks after the move")
    T.eq(before - 1 <= 0 and tick.expired[1] == 26 or tick.dimmed[1].turns == before - 1, true)
  end
  matchBoard()
  ev = Game.submitMove(db, { 28, 27 })
  T.ok(ofType(ev, "comboTotal")[1].combos >= 1, "undimmed again: the same move matches")
end)

T.test("a normal run never grows a dimming or its event", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do T.ok(not x.dimmed and x.what ~= "dim", "no dim events") end
    if db.run then T.eq(db.run.board.mods, nil) end
  end
end)

T.test("a dimmed orb survives a saved run", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  Board.setMod(db.run.board, 8, Board.DIM, 2)
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.ok(copy.run)
  T.eq(Board.mod(copy.run.board, 8, Board.DIM), 2)
end)

T.test("Heroic Shadowfang's Tormented Spirit opens with Numbing Chill; normal runs keep their pattern", function()
  local base = ns.Enemies.tormented_spirit.pattern
  local function find(heroic)
    local run = { dungeon = "shadowfang", floor = 1, team = {}, heroic = heroic or nil,
      modifier = heroic and ns.Util.deepCopy(ns.Dungeons.shadowfang.heroic.modifier) or nil }
    for _ = 1, 40 do
      for _, e in ipairs(ns.Run.floorEnemies(run, RNG.new(_), false)) do if e.key == "tormented_spirit" then return e end end
    end
  end
  local n, h = find(false), find(true)
  T.ok(n and h, "the spirit spawns on floor 1")
  T.eq(n.pattern, base)
  T.eq(h.pattern[1], "numbing_chill")
  T.eq(#h.pattern, #base + 1)
end)
