local T, ns = ...
-- Hidden orbs (#20): the "hidden" orb modifier. The core knows the colour; nothing in the rules changes. Only the view covers it.
local Board, RNG, Combat, Game, Describe = ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Describe

ns.EnemyActions.t_hide = { action = "hide", name = "Hide", n = 4, turns = 2 }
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

T.test("a hidden orb matches, moves and falls exactly like any other: only its modifier differs", function()
  local b = Board.fromRows({ "FFFINL", "LDINLD", "NLDINL", "DINLDI", "LDINLD" })
  local plain = Board.findCombos(b)
  Board.setMod(b, 2, Board.HIDE, 2)
  local covered = Board.findCombos(b)
  T.eq(#covered, #plain)
  T.eq(covered[1].cells, plain[1].cells, "a covered orb is part of the line")
  T.ok(Board.isHidden(b, 2))
  Board.clear(b, covered)
  T.eq(b.mods, nil, "matching takes the cover with the orb")
  local g = Board.fromRows({ "F.....", "I.....", "......", "......", "......" })
  Board.setMod(g, 1, Board.HIDE, 2)
  Board.gravity(g)
  T.ok(Board.isHidden(g, 19), "it fell with its orb")
  local s = quiet()
  Board.setMod(s, 1, Board.HIDE, 2)
  Board.swap(s, 1, 2)
  T.ok(Board.isHidden(s, 2) and not Board.isHidden(s, 1), "and swaps with it")
end)

T.test("hideRandom draws one shuffle, never covers an orb twice and keeps other modifiers", function()
  local b = quiet()
  Board.setMod(b, 5, "lock", 1)
  local r1, r2 = RNG.new(9), RNG.new(9)
  local a = Board.hideRandom(b, r1, 4, 2)
  T.eq(#a, 4)
  local cands = {}
  for i = 1, 30 do cands[i] = i end
  r2:shuffle(cands)
  T.eq(r1.state, r2.state)
  local more = Board.hideRandom(b, r1, 3, 3)
  for _, i in ipairs(more) do for _, j in ipairs(a) do T.ok(i ~= j) end end
  T.ok(Board.isLocked(b, 5))
end)

T.test("the cover ticks down, comes off at 0 and says nothing on a board with none", function()
  local b = quiet()
  T.eq({ Board.tickMods(b, Board.HIDE) }, {})
  Board.setMod(b, 4, Board.HIDE, 2)
  Board.setMod(b, 8, Board.HIDE, 1)
  local left, gone = Board.tickMods(b, Board.HIDE)
  T.eq(left, { { cell = 4, turns = 1 } })
  T.eq(gone, { 8 })
  left, gone = Board.tickMods(b, Board.HIDE)
  T.eq(gone, { 4 })
  T.eq(b.mods, nil)
end)

T.test("serialize round-trips the cover", function()
  local b = quiet()
  Board.setMod(b, 7, Board.HIDE, 3)
  local s = Board.serialize(b)
  T.ok(s:find(";o=7:hidden=3", 1, true), s)
  T.ok(Board.isHidden(Board.deserialize(s), 7))
end)

T.test("the hide intent is honest and the action covers that many orbs", function()
  local e = { key = "kobold_vermin", attr = "fire", hp = 9000, maxHp = 9000, atk = 100, def = 0, cd = 1, cdMax = 1,
    step = 1, pattern = { "t_hide" }, status = {}, dead = false }
  local run = { team = { { key = "murloc_tidehunter", attr = "frost", atk = 10, hp = 100, rcv = 10, leader = "murloc_tide",
    cd = 0, cdMax = 3, bound = 0 } }, enemies = { e }, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50,
    board = quiet(), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  T.eq(Describe.intent(e.intent), "Hide: hides 4 orbs, 2 turns")
  T.eq(Describe.intentShort(e.intent), "Hide: hides 4 orbs, 2 turns")
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(4), events)
  T.eq(#events[1].hidden, 4)
  T.eq(events[1].turns, 2)
  T.eq(events[1].changed, nil)
  -- The event names the cells and the turns, never the colours.
  for k, v in pairs(events[1]) do T.ok(k ~= "types" and k ~= "colors", "no colour field: " .. tostring(k)) end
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

T.test("a cover cast in the enemy phase lasts exactly N moves and a covered orb still matches", function()
  local db, run = setup(5)
  local e = run.enemies[1]
  e.override = "t_hide"
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  e.cd = 1
  local ev = Game.submitMove(db, { 1, 2 })
  T.ok(ofType(ev, "enemyAction", "hide")[1], "the cover landed")
  T.eq(#ofType(ev, "statusTick", "hide"), 0, "it does not tick the turn it lands")
  -- a covered line still matches
  local function matchBoard()
    run.board = quiet()
    local c = run.board.cells
    c[25], c[26], c[27], c[28] = "fire", "fire", "heal", "fire"
    Board.setMod(run.board, 26, Board.HIDE, 2)
  end
  matchBoard()
  ev = Game.submitMove(db, { 28, 27 })
  T.ok(ofType(ev, "comboTotal")[1].combos >= 1, "F F F with a covered orb matched")
  -- ticks
  run.board = quiet()
  Board.setMod(run.board, 30, Board.HIDE, 2)
  ev = Game.submitMove(db, { 1, 2 })
  T.eq(ofType(ev, "statusTick", "hide")[1].hidden, { { cell = 30, turns = 1 } })
  ev = Game.submitMove(db, { 1, 2 })
  T.eq(ofType(ev, "statusTick", "hide")[1].revealed, { 30 })
end)

T.test("a normal run never grows a cover or its events", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do T.ok(not x.hidden and x.what ~= "hide", "no cover events") end
    if db.run then T.eq(db.run.board.mods, nil) end
  end
end)

T.test("a saved run keeps its covers", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  Board.setMod(db.run.board, 8, Board.HIDE, 2)
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.eq(Board.mod(copy.run.board, 8, Board.HIDE), 2)
end)

T.test("Heroic Deadmines' Edwin VanCleef opens with Smokescreen; normal runs keep their pattern", function()
  local base = ns.Enemies.edwin_vancleef.pattern
  local function find(heroic)
    local run = { dungeon = "deadmines", floor = 6, team = {}, heroic = heroic or nil,
      modifier = heroic and ns.Util.deepCopy(ns.Dungeons.deadmines.heroic.modifier) or nil }
    for _, e in ipairs(ns.Run.floorEnemies(run, RNG.new(3), false)) do if e.key == "edwin_vancleef" then return e end end
  end
  local n, h = find(false), find(true)
  T.ok(n and h, "VanCleef spawns on floor 6")
  T.eq(n.pattern, base)
  T.eq(h.pattern[1], "smokescreen")
  T.eq(#h.pattern, #base + 1)
end)
