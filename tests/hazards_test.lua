local T, ns = ...
-- Locked orbs (#18) and Poison orbs (#19): board rules, the drag wall, enemy actions, effects, the turn order
-- and the Heroic placement. docs/DESIGN.md, "Board mechanics".
local Board, RNG, Combat, Game, Skills, DragPath, Describe, Run =
  ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Skills, ns.DragPath, ns.Describe, ns.Run

ns.EnemyActions.t_lock = { action = "lock", name = "Lock", n = 3 }
ns.EnemyActions.t_lock_type = { action = "lock", name = "Lock Type", of = "fire" }
ns.EnemyActions.t_taint = { action = "poisonOrbs", name = "Taint", n = 3 }
ns.EnemyActions.t_wait = { action = "wait", name = "Waits" }

local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }
local function quiet() return Board.fromRows(QUIET) end
local COLS, ROWS = 6, 5
local function idx(c, r) return (r - 1) * COLS + c end

local function ofType(events, t, what)
  local out = {}
  for _, e in ipairs(events) do
    if e.type == t and (not what or e.what == what or e.action == what) then out[#out + 1] = e end
  end
  return out
end

local function lockedCells(b)
  local out = {}
  for i = 1, Board.size(b) do if Board.isLocked(b, i) then out[#out + 1] = i end end
  return out
end

------------------------------------------------------------------------ locked orbs: the board

T.test("locks: set, read, count, cap and unlock", function()
  local b = quiet()
  T.eq(Board.lock(b, { 9, 3, 3, 7 }), { 3, 7, 9 })
  T.eq(lockedCells(b), { 3, 7, 9 })
  T.eq(Board.lockedCount(b), 3)
  T.eq(Board.lock(b, { 3 }), {}, "an already locked orb is not locked again")
  b.cells[20] = nil
  T.eq(Board.lock(b, { 20 }), {}, "an empty cell cannot be locked")
  -- The cap: 12 at once, lowest cells first.
  local all = {}
  for i = 1, 30 do all[#all + 1] = i end
  local got = Board.lock(b, all)
  T.eq(Board.lockedCount(b), Board.LOCK_MAX)
  T.eq(#got, Board.LOCK_MAX - 3)
  T.eq(Board.unlockAll(b)[1], 1)
  T.eq(b.mods, nil, "a board with no locks goes back to its plain shape")
  T.eq(Board.unlockAll(b), {})
end)

T.test("locks never leave the board without a legal swap, even at the cap", function()
  local rng = RNG.new(31)
  for _ = 1, 300 do
    local b = Board.fill(Board.new(COLS, ROWS), rng)
    local cells = {}
    for i = 1, 30 do cells[i] = i end
    rng:shuffle(cells)
    local pick = {}
    for k = 1, Board.LOCK_MAX do pick[k] = cells[k] end
    Board.lock(b, pick)
    local ok = false
    for i = 1, 30 do
      for j = 1, 30 do
        if not Board.isLocked(b, i) and not Board.isLocked(b, j) and Board.adjacent(b, i, j) then ok = true end
      end
    end
    T.ok(ok, "two free neighbours exist")
  end
end)

T.test("lockRandom and lockType: draws, picks and the cap", function()
  local b = quiet()
  local r1, r2 = RNG.new(9), RNG.new(9)
  local a = Board.lockRandom(b, r1, 4)
  T.eq(#a, 4)
  local c = Board.copy(quiet())
  T.eq(Board.lockRandom(c, r2, 4), a, "same seed, same cells")
  T.eq(r1.state, r2.state)
  -- it does not pick locked orbs again
  local more = Board.lockRandom(b, r1, 3)
  for _, i in ipairs(more) do for _, j in ipairs(a) do T.ok(i ~= j) end end
  -- every orb of a type
  local d = quiet()
  local ices = 0
  for i = 1, 30 do if d.cells[i] == "frost" then ices = ices + 1 end end
  T.eq(#Board.lockType(d, "frost"), math.min(ices, Board.LOCK_MAX))
  T.eq(Board.lockType(quiet(), "poison"), {}, "no orbs of that type")
end)

T.test("a lock rides with its orb through gravity, is kept by a type change and goes when matched", function()
  local b = Board.fromRows({ "......", "......", "I.....", "L.....", "D....." })
  Board.lock(b, { idx(1, 3) })
  b.cells[idx(1, 5)] = nil -- the bottom orb goes: the lock falls one cell with its orb
  b.cells[idx(1, 4)], b.cells[idx(1, 3)] = "holy", "frost"
  b.mods = { [idx(1, 3)] = { lock = 1 } }
  Board.gravity(b)
  T.ok(Board.isLocked(b, idx(1, 4)), "the lock fell with its orb")
  T.ok(not Board.isLocked(b, idx(1, 3)))
  Board.setType(b, idx(1, 4), "heal")
  T.ok(Board.isLocked(b, idx(1, 4)), "a type change keeps the lock")
  -- a match removes it
  local m = Board.fromRows({ "FFF...", "......", "......", "......", "......" })
  Board.lock(m, { 2 })
  local combos = Board.findCombos(m)
  T.eq(#combos, 1, "a locked orb still matches")
  Board.clear(m, combos)
  T.eq(m.mods, nil)
end)

T.test("gravity can line locked orbs up into a match, which unlocks them", function()
  -- Column 1: F F . F with the three Fire orbs locked. Clearing the gap (row 3) is not needed: a Heal orb in
  -- row 3 is cleared by hand, the Fire orb above falls, and the three locked Fire orbs line up.
  local b = Board.fromRows({ "FIN...", "FDL...", "HNL...", "F.....", "......" })
  Board.lock(b, { idx(1, 1), idx(1, 2), idx(1, 4) })
  b.cells[idx(1, 3)] = nil
  Board.gravity(b)
  T.eq(b.cells[idx(1, 3)], "fire")
  T.eq(lockedCells(b), { idx(1, 3), idx(1, 4), idx(1, 5) }, "the locks fell with their orbs")
  local res = Board.resolve(b, RNG.new(1), { noSkyfall = true })
  T.eq(#res.combos, 1, "three locked Fire orbs in a column match")
  T.eq(b.mods, nil, "their locks went with them")
end)

T.test("serialize round-trips locks and the Poison letter; a plain board is unchanged", function()
  local b = quiet()
  b.cells[1] = "poison"
  Board.lock(b, { 4, 11 })
  local s = Board.serialize(b)
  T.ok(s:find("^PNLDIN", 1) or s:find("^PNLD"), s)
  T.ok(s:find(";o=4:lock=1,11:lock=1", 1, true), s)
  local back = Board.deserialize(s)
  T.eq(back.cells[1], "poison")
  T.eq(lockedCells(back), { 4, 11 })
  T.eq(Board.serialize(back), s)
  T.eq(Board.serialize(quiet()), table.concat(QUIET, "/"))
end)

T.test("a reroll drops every lock", function()
  local run = { board = quiet(), status = {}, enemies = {}, team = {} }
  Board.lock(run.board, { 1, 2, 3 })
  Skills.applyEffects(run, { { kind = "reroll" } }, RNG.new(3))
  T.eq(run.board.mods, nil)
end)

------------------------------------------------------------------------ locked orbs: the drag wall

-- The tracker with a set of locked cells, fed one straight line in `n` calls. Returns the path.
local function drag(locked, start, pts, n)
  local blocked = function(c) return locked[c] end
  local t = DragPath.new(COLS, ROWS, start, pts[1][1], pts[1][2], blocked)
  for k = 2, #pts do
    local x0, y0, x1, y1 = pts[k - 1][1], pts[k - 1][2], pts[k][1], pts[k][2]
    for s = 1, n do
      local f = s / n
      t:moveTo(x0 + (x1 - x0) * f, y0 + (y1 - y0) * f)
    end
  end
  return t.path
end

T.test("the held orb stops at a locked cell, like the board edge", function()
  local locked = { [idx(3, 2)] = true }
  local path = drag(locked, idx(1, 2), { { 0.5, 1.5 }, { 5.5, 1.5 } }, 40)
  T.eq(path, { idx(1, 2), idx(2, 2) }, "row 2: it stops before the lock")
  for _, c in ipairs(path) do T.ok(not locked[c]) end
  -- and it can go around: down, along, up
  local around = drag(locked, idx(1, 2), { { 0.5, 1.5 }, { 1.5, 2.5 }, { 3.5, 2.5 }, { 4.5, 1.5 } }, 20)
  for _, c in ipairs(around) do T.ok(not locked[c]) end
  T.eq(around[#around], idx(5, 2), "it reaches the far side by going round")
end)

T.test("a blocked diagonal slides along the free side", function()
  local locked = { [idx(2, 2)] = true }
  -- From (1,1) towards (3,3) in one call: the diagonal (2,2) is locked, so it slides (2,1) then (3,2)...
  local t = DragPath.new(COLS, ROWS, idx(1, 1), 0.5, 0.5, function(c) return locked[c] end)
  local entered = {}
  for k, v in ipairs(t:moveTo(2.5, 2.5)) do entered[k] = v end
  for _, c in ipairs(t.path) do T.ok(not locked[c], "never enters the lock") end
  T.ok(#entered >= 1, "it still moves along the wall")
  -- a fully walled start does not move or hang
  local walls = { [idx(2, 1)] = true, [idx(1, 2)] = true, [idx(2, 2)] = true }
  local u = DragPath.new(COLS, ROWS, idx(1, 1), 0.5, 0.5, function(c) return walls[c] end)
  u:moveTo(3.5, 3.5)
  u:moveTo(0.5, 2.5)
  T.eq(u.path, { idx(1, 1) })
end)

T.test("a gesture over a lock gives the same path however it is cut into segments", function()
  local locked = { [idx(3, 2)] = true, [idx(4, 3)] = true, [idx(2, 4)] = true }
  local gesture = { { 0.5, 1.5 }, { 5.5, 1.5 }, { 5.5, 2.5 }, { 0.5, 3.5 }, { 4.5, 4.5 } }
  local base = drag(locked, idx(1, 2), gesture, 1)
  for _, n in ipairs({ 3, 7, 50 }) do
    T.eq(drag(locked, idx(1, 2), gesture, n), base, "cut into " .. n)
  end
  for _, c in ipairs(base) do T.ok(not locked[c]) end
  -- every step is still one cell
  local b = Board.new(COLS, ROWS)
  for k = 2, #base do T.ok(Board.adjacent(b, base[k - 1], base[k])) end
end)

T.test("without a blocked function the tracker behaves exactly as before", function()
  local rng = RNG.new(5)
  for _ = 1, 40 do
    local start = rng:int(1, 30)
    local a = DragPath.new(COLS, ROWS, start, 0.5, 0.5)
    local b = DragPath.new(COLS, ROWS, start, 0.5, 0.5, nil)
    for _ = 1, 20 do
      local x, y = rng:int(0, 60) / 10, rng:int(0, 50) / 10
      a:moveTo(x, y)
      b:moveTo(x, y)
    end
    T.eq(a.path, b.path)
  end
end)

------------------------------------------------------------------------ the commit layer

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

T.test("Game.submitMove rejects a path that starts on or enters a lock: no turn, no RNG", function()
  local db, run = setup(5)
  Board.lock(run.board, { 2 })
  local board, rngState, turn = Board.serialize(run.board), run.rng, run.turn
  for _, path in ipairs({ { 2, 3 }, { 1, 2 }, { 1, 7, 8, 2, 3 } }) do
    local ev, why = Game.submitMove(db, path)
    T.eq(#ev, 0)
    T.eq(why, "locked")
    T.eq(Board.serialize(run.board), board)
    T.eq(run.rng, rngState)
    T.eq(run.turn, turn)
  end
  local ev, why = Game.submitMove(db, { 8, 9 })
  T.ok(#ev > 0 and not why, "a path beside the lock is fine")
  T.ok(Board.isLocked(db.run.board, 2), "and the lock stays where it was")
end)

T.test("a move that matches a locked orb frees it; the log's board strings show the lock going", function()
  local db, run = setup(5)
  run.board = quiet()
  local c = run.board.cells
  c[25], c[26], c[27], c[28] = "fire", "fire", "heal", "fire"
  Board.lock(run.board, { 26 })
  local ev = Game.submitMove(db, { 28, 27 })
  local board = ofType(ev, "board")[1]
  T.ok(board.before:find(";o=26:lock=1", 1, true), board.before)
  T.ok(not board.after:find(";o=", 1, true), "no locks left after the match: " .. board.after)
  T.eq(db.run.board.mods, nil)
end)

------------------------------------------------------------------------ enemy actions

local function mkRun(pattern, atk)
  local e = { key = "kobold_vermin", attr = "fire", hp = 9000, maxHp = 9000, atk = atk or 100, def = 0, cd = 1, cdMax = 1,
    step = 1, pattern = pattern, status = {}, dead = false }
  local run = { team = { { key = "murloc_tidehunter", attr = "frost", atk = 10, hp = 100, rcv = 10, leader = "murloc_tide",
    cd = 0, cdMax = 3, bound = 0 } }, enemies = { e }, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 50,
    board = quiet(), earned = { xp = 0, gold = 0, drops = {}, items = {} } }
  e.intent = Combat.makeIntent(run, e, RNG.new(1))
  return run, e
end

T.test("lock intents are honest and the action locks that many random orbs", function()
  local run, e = mkRun({ "t_lock" })
  T.eq(e.intent.action, "lock")
  T.eq(e.intent.n, 3)
  T.eq(Describe.intent(e.intent), "Lock: locks 3 orbs")
  local rng = RNG.new(4)
  local events = {}
  Combat.enemyAct(run, 1, rng, events)
  local ev = events[1]
  T.eq(ev.action, "lock")
  T.eq(#ev.locked, 3)
  T.eq(ev.changed, nil, "a lock is not a type change")
  T.eq(lockedCells(run.board), ev.locked)
  -- by type
  local run2, e2 = mkRun({ "t_lock_type" })
  T.eq(Describe.intent(e2.intent), "Lock Type: locks every Fire orb")
  run2.board.cells[5], run2.board.cells[17] = "fire", "fire"
  local ev2 = {}
  Combat.enemyAct(run2, 1, RNG.new(4), ev2)
  T.eq(ev2[1].locked, { 5, 17 })
  T.eq(ev2[1].of, "fire")
end)

T.test("a lock by type draws no RNG; a random lock draws like a shuffle", function()
  local run = mkRun({ "t_lock_type" })
  local rng = RNG.new(12)
  local before = rng.state
  Combat.enemyAct(run, 1, rng, {})
  T.eq(rng.state, before)
end)

T.test("the unlock effect removes every lock and keeps the orbs", function()
  local run = { board = quiet(), status = {}, enemies = {}, team = {} }
  Board.lock(run.board, { 5, 6, 12 })
  local before = table.concat(Board.toRows(run.board), "/")
  local fx = Skills.applyEffects(run, { { kind = "unlock" } }, RNG.new(1))
  T.eq(fx[1], { kind = "unlock", cells = { 5, 6, 12 } })
  T.eq(run.board.mods, nil)
  T.eq(table.concat(Board.toRows(run.board), "/"), before)
  T.eq(Describe.activeEffects("spectral_wail"),
    "Delay all enemies by 1 turn. Turn Blight and Poison orbs into Heal and cure poison. Unlock every locked orb.")
end)

------------------------------------------------------------------------ poison orbs

T.test("Poison is a board type that never falls from the sky", function()
  local has = false
  for _, t in ipairs(Board.ALL_TYPES) do if t == "poison" then has = true end end
  T.ok(has)
  for _, t in ipairs(Board.SKY_TYPES) do T.ok(t ~= "poison") end
  local rng = RNG.new(8)
  local b = Board.fill(Board.new(COLS, ROWS), rng)
  for _ = 1, 40 do
    local combos = Board.findCombos(b)
    if #combos == 0 then b = Board.fill(Board.new(COLS, ROWS), rng) end
    Board.resolve(b, rng, { weights = { poison = 50, fire = 1, frost = 1, nature = 1, holy = 1, shadow = 1, heal = 1, blight = 1 } })
    for i = 1, 30 do T.ok(b.cells[i] ~= "poison", "weights cannot make poison fall") end
    -- scramble a little so the next resolve has something to do
    Board.swap(b, rng:int(1, 29), 30)
  end
end)

T.test("placePoison converts random orbs, caps the board and draws nothing at the cap", function()
  local b = quiet()
  local ch = Board.placePoison(b, RNG.new(2), 3)
  T.eq(#ch, 3)
  for _, i in ipairs(ch) do T.eq(b.cells[i], "poison") end
  Board.placePoison(b, RNG.new(3), 20)
  T.eq(Board.counts(b).poison, Board.POISON_MAX)
  local rng = RNG.new(7)
  T.eq(Board.placePoison(b, rng, 3), {})
  T.eq(rng.state, RNG.new(7).state, "no draw at the cap")
end)

T.test("a poison intent, its action and its text", function()
  local run, e = mkRun({ "t_taint" })
  T.eq(e.intent.n, 3)
  T.eq(Describe.intent(e.intent), "Taint: 3 Poison orbs")
  T.eq(Describe.intentShort(e.intent), "Taint: 3 Poison orbs")
  local events = {}
  Combat.enemyAct(run, 1, RNG.new(6), events)
  T.eq(#events[1].changed, 3)
  T.eq(events[1].to, "poison")
  T.eq(Board.counts(run.board).poison, 3)
end)

-- Three Poison orbs and a quiet board: path { 28, 27 } makes P P P along row 5 (cells 25-27).
local function poisonBoard(run, n)
  run.board = quiet()
  local c = run.board.cells
  c[25], c[26], c[27], c[28] = "poison", "poison", "heal", "poison"
  if n == 4 then c[27] = "poison" end
end

T.test("matching Poison orbs hurts the team by a share of max HP per orb, never below 1 HP", function()
  local db, run = setup(5)
  poisonBoard(run)
  local before = run.hp
  local ev = Game.submitMove(db, { 28, 27 })
  local hit = ofType(ev, "poisonOrbs")[1]
  T.ok(hit, "the event")
  T.eq(hit.orbs, 3)
  local per = math.max(1, math.floor(run.maxHp * Combat.POISON_ORB_PCT))
  T.eq(hit.amount, per * 3)
  T.eq(hit.hp, before - per * 3)
  T.eq(hit.hpBefore, before)
  T.eq(run.hp, before - per * 3)
  T.eq(ofType(ev, "statusTick", "poison")[1], nil, "it is not the poison status")
  T.eq(ofType(ev, "comboTotal")[1].combos, 1, "it still counts as a combo")
  -- never lethal
  local db2, run2 = setup(5)
  run2.hp = 5
  poisonBoard(run2)
  local ev2 = Game.submitMove(db2, { 28, 27 })
  T.eq(ofType(ev2, "poisonOrbs")[1].hp, 1)
  T.eq(db2.run.hp, 1)
  T.ok(db2.run, "the run goes on")
end)

T.test("the poison orb damage ignores the team shield and does not heal or attack", function()
  local db, run = setup(5)
  run.status.shield = { reduce = 0.9, turns = 3 }
  poisonBoard(run)
  local ev = Game.submitMove(db, { 28, 27 })
  local per = math.max(1, math.floor(run.maxHp * Combat.POISON_ORB_PCT))
  T.eq(ofType(ev, "poisonOrbs")[1].amount, per * 3)
  T.eq(#ofType(ev, "attack"), 0, "Poison is not an attribute: nobody attacks")
  T.eq(#ofType(ev, "heal"), 0)
end)

T.test("Poison never counts toward big-match or rainbow conditions", function()
  local s = Combat.summarize({ { type = "poison", count = 5, cells = {} } })
  T.eq(s.maxCount, 0)
  T.eq(s.distinct, 0)
  T.eq(s.total, 1)
  T.eq(s.orbs.poison, 5)
end)

T.test("a normal run never grows locks, Poison orbs or their events", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 2024)
  local rng = RNG.new(77)
  for _ = 1, 12 do
    if not db.run then break end
    local i = rng:int(1, 29)
    local j = (i % 6 == 0) and i - 1 or i + 1
    local ev = Game.submitMove(db, { i, j })
    for _, x in ipairs(ev) do T.ok(x.type ~= "poisonOrbs" and not x.locked, "no hazard events") end
    if db.run then
      T.eq(db.run.board.mods, nil)
      T.eq(Board.counts(db.run.board).poison, nil)
    end
  end
end)

------------------------------------------------------------------------ cleanse

T.test("cleanse turns Blight and Poison into Heal; with no Poison its list is the old one", function()
  local run = { board = quiet(), status = { poison = { dmg = 5, turns = 2 } }, enemies = {}, team = {} }
  run.board.cells[3], run.board.cells[9] = "blight", "blight"
  local fx = Skills.applyEffects(run, { { kind = "cleanse" } }, RNG.new(1))[1]
  T.eq(fx.changed, { 3, 9 }, "exactly the Blight cells, in order")
  T.eq(fx.cured, true)
  T.eq(fx.to, "heal")
  run.board.cells[3], run.board.cells[7], run.board.cells[20] = "blight", "poison", "poison"
  fx = Skills.applyEffects(run, { { kind = "cleanse" } }, RNG.new(1))[1]
  T.eq(fx.changed, { 3, 7, 20 }, "Blight and Poison together, sorted")
  T.eq(Board.counts(run.board).poison, nil)
  T.eq(run.board.cells[7], "heal")
  T.eq(Describe.activeEffects("scrub_down"), "Turn Blight and Poison orbs into Heal and cure poison. Create 3 Nature orbs.")
end)

T.test("a locked Poison orb stays locked when cleansed into Heal", function()
  local run = { board = quiet(), status = {}, enemies = {}, team = {} }
  run.board.cells[5] = "poison"
  Board.lock(run.board, { 5 })
  Skills.applyEffects(run, { { kind = "cleanse" } }, RNG.new(1))
  T.eq(run.board.cells[5], "heal")
  T.ok(Board.isLocked(run.board, 5))
end)

------------------------------------------------------------------------ Heroic placement and saves

T.test("the hazards ride only on the Heroic enemies named in the dungeon's heroic spec", function()
  for _, case in ipairs({ { "westfall", "defias_watchman", "poison_flask", 4 },
    { "shadowfang", "commander_springvale", "chains_of_justice", 4 } }) do
    local d, key, action, floor = case[1], case[2], case[3], case[4]
    local base = ns.Enemies[key].pattern
    local normal = { dungeon = d, floor = floor, team = {}, heroic = nil }
    local heroic = { dungeon = d, floor = floor, team = {}, heroic = true, modifier = ns.Util.deepCopy(ns.Dungeons[d].heroic.modifier) }
    local function find(run)
      for _, e in ipairs(Run.floorEnemies(run, RNG.new(3), false)) do if e.key == key then return e end end
    end
    local n, h = find(normal), find(heroic)
    T.ok(n and h, key .. " spawns on floor " .. floor)
    T.eq(n.pattern, base, "normal: the shipped pattern")
    T.eq(#h.pattern, #base + 1)
    T.eq(h.pattern[1], action, "the hazard opens the Heroic cycle")
    local rest = {}
    for k = 2, #h.pattern do rest[#rest + 1] = h.pattern[k] end
    T.eq(rest, base, "then the shipped cycle")
    T.eq(ns.Enemies[key].pattern, base, "content untouched")
  end
end)

T.test("a saved run keeps locks and Poison orbs; malformed locks are dropped", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  local run = db.run
  run.board.cells[3] = "poison"
  Board.lock(run.board, { 3, 8 })
  run.board.mods[9] = { lock = 0 }
  run.board.mods[100] = { lock = 1 }
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.ok(copy.run, "a Poison orb is a valid orb")
  T.eq(copy.run.board.cells[3], "poison")
  T.eq(lockedCells(copy.run.board), { 3, 8 })
  T.eq(copy.run.board.mods[9], nil)
  T.eq(copy.run.board.mods[100], nil)
end)
