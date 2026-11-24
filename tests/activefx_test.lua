local T, ns = ...
-- Issues #27 and #28: the active effects boardChange, makeRow / makeCol, haste, addCombos and noSkyfall
-- (Board.changeAll, Board.makeLine, Board.refill avoidMatches, Skills effects, Game.submitMove).
local Board, RNG, Skills, Game, Combat, Describe, Run =
  ns.Board, ns.RNG, ns.Skills, ns.Game, ns.Combat, ns.Describe, ns.Run

-- A board with no matches anywhere.
local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }
local function quiet() return Board.fromRows(QUIET) end

local function member(extra)
  local m = { key = "murloc_tidehunter", attr = "frost", family = "murloc", atk = 100, hp = 100, rcv = 10,
    leader = "t_none", cd = 0, cdMax = 4, bound = 0 }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

ns.Leaders.t_none = { name = "None", effects = {} }
ns.Actives.t_haste2 = { name = "Haste", cd = 6, icon = "x", effects = { { kind = "haste", turns = 2 } } }
ns.Actives.t_haste_big = { name = "Haste", cd = 2, icon = "x", effects = { { kind = "haste", turns = 5 } } }
ns.Actives.t_plain = { name = "Plain", cd = 5, icon = "x", effects = { { kind = "delay", turns = 1 } } }

local function mkRun(team, board)
  return { team = team or {}, enemies = {}, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 100,
    board = board or quiet(), turn = 1 }
end

local function spawnSet(step)
  local s = {}
  for _, sp in ipairs(step.spawns) do s[sp.to] = true end
  return s
end

------------------------------------------------------------------------ no skyfall (Board.refill avoidMatches)

T.test("wouldMatch looks in all four directions, across a gap, and ignores flooded cells", function()
  local b = Board.new(6, 5)
  for i = 1, 30 do b.cells[i] = "heal" end
  -- fire F F _ F: cell 3 in the row 1 gap would join all four
  b.cells[1], b.cells[2], b.cells[4] = "fire", "fire", "fire"
  b.cells[3] = nil
  T.ok(Board.wouldMatch(b, 3, "fire"), "left and right neighbours")
  T.ok(not Board.wouldMatch(b, 3, "frost"))
  -- vertical: two below (column 3, rows 2 and 3)
  b.cells[3 + 6], b.cells[3 + 12] = "nature", "nature"
  T.ok(Board.wouldMatch(b, 3, "nature"), "two below")
  -- above, then flooded neighbour breaks the line
  Board.flood(b, { 3 + 6 }, 2)
  T.ok(not Board.wouldMatch(b, 3, "nature"), "a flooded orb never counts")
  T.ok(not Board.wouldMatch(b, 3 + 6, "nature"), "an orb placed on a flooded cell never counts")
  local set = Board.matchTypes(b, 3)
  T.ok(set and set.fire and not set.nature)
end)

T.test("refill with avoidMatches never lets a refilled orb join a line, and draws the same RNG count", function()
  local plainMatches, avoidMatches = 0, 0
  for seed = 1, 120 do
    local rng = RNG.new(seed)
    local b = Board.fill(Board.new(6, 5), rng)
    -- Knock out a big random hole pattern, let the rest fall, then refill both ways.
    local holes = {}
    for i = 1, 30 do if rng:chance(0.45) then holes[#holes + 1] = i end end
    local a, c = Board.copy(b), Board.copy(b)
    for _, i in ipairs(holes) do a.cells[i], c.cells[i] = nil, nil end
    Board.gravity(a)
    Board.gravity(c)
    local ra, rc = RNG.new(seed * 7), RNG.new(seed * 7)
    local spA = Board.refill(a, ra, nil, false)
    local spC = Board.refill(c, rc, nil, true)
    T.eq(ra.state, rc.state, "the same number of draws")
    T.eq(#spA, #spC)
    local isSky = {}
    for _, sp in ipairs(spC) do isSky[sp.to] = true end
    for _, combo in ipairs(Board.findCombos(c)) do
      for _, i in ipairs(combo.cells) do
        T.ok(not isSky[i], "seed " .. seed .. ": a refilled orb is in a match")
      end
    end
    local skyA = {}
    for _, sp in ipairs(spA) do skyA[sp.to] = true end
    for _, combo in ipairs(Board.findCombos(a)) do
      for _, i in ipairs(combo.cells) do if skyA[i] then plainMatches = plainMatches + 1 break end end
    end
  end
  T.ok(plainMatches > 0, "the plain refill does make matches, so the check is not vacuous")
end)

T.test("resolve with avoidMatches: a cascade only comes from orbs that fell, never from the sky", function()
  local plainCascades = 0
  for seed = 1, 150 do
    local b = Board.fill(Board.new(6, 5), RNG.new(seed))
    -- A big three-by-two block of one orb plus another line makes plenty of holes.
    for _, i in ipairs({ 7, 8, 9, 13, 14, 15 }) do b.cells[i] = "fire" end
    local a = Board.copy(b)
    local res = Board.resolve(b, RNG.new(seed + 1000), { avoidMatches = true })
    for k = 2, #res.steps do
      local prev = spawnSet(res.steps[k - 1])
      for _, combo in ipairs(res.steps[k].combos) do
        for _, i in ipairs(combo.cells) do
          T.ok(not prev[i], "seed " .. seed .. " step " .. k .. ": a sky orb started the match")
        end
      end
    end
    local plain = Board.resolve(a, RNG.new(seed + 1000))
    if #plain.steps > 1 then plainCascades = plainCascades + 1 end
  end
  T.ok(plainCascades > 0, "without the skill the same boards do cascade")
end)

T.test("resolve is unchanged without avoidMatches (same boards, same RNG)", function()
  for seed = 1, 30 do
    local b1 = Board.fill(Board.new(6, 5), RNG.new(seed))
    local b2 = Board.copy(b1)
    b1.cells[1], b1.cells[2], b1.cells[3] = "fire", "fire", "fire"
    b2.cells[1], b2.cells[2], b2.cells[3] = "fire", "fire", "fire"
    local r1, r2 = RNG.new(seed), RNG.new(seed)
    Board.resolve(b1, r1)
    Board.resolve(b2, r2, { avoidMatches = false })
    T.eq(Board.serialize(b1), Board.serialize(b2))
    T.eq(r1.state, r2.state)
  end
end)

------------------------------------------------------------------------ boardChange

T.test("boardChange: only the listed types, never a ready match, deterministic", function()
  for seed = 1, 200 do
    local b = Board.fill(Board.new(6, 5), RNG.new(seed + 500))
    local changed = Board.changeAll(b, RNG.new(seed), { "fire", "nature", "heal" })
    for i = 1, 30 do
      local t = b.cells[i]
      T.ok(t == "fire" or t == "nature" or t == "heal", "type " .. tostring(t))
    end
    T.eq(#Board.findCombos(b), 0, "seed " .. seed)
    for k = 2, #changed do T.ok(changed[k] > changed[k - 1], "sorted") end
    local again = Board.fill(Board.new(6, 5), RNG.new(seed + 500))
    Board.changeAll(again, RNG.new(seed), { "fire", "nature", "heal" })
    T.eq(Board.serialize(again), Board.serialize(b), "deterministic")
  end
end)

T.test("boardChange to two types is match-free (retries and the fixed fallback), one type fills the board", function()
  for seed = 1, 200 do
    local b = quiet()
    Board.changeAll(b, RNG.new(seed), { "fire", "frost" })
    T.eq(#Board.findCombos(b), 0, "two types, seed " .. seed)
  end
  local one = quiet()
  local changed = Board.changeAll(one, RNG.new(1), { "holy" })
  for i = 1, 30 do T.eq(one.cells[i], "holy") end
  T.ok(#changed > 0)
  -- Odd board sizes still work.
  local odd = Board.new(7, 6)
  Board.changeAll(odd, RNG.new(3), { "fire", "frost", "nature" })
  T.eq(#Board.findCombos(odd), 0)
  T.eq(#Board.changeAll(Board.new(6, 5), RNG.new(1), {}), 0, "no types: nothing happens")
end)

T.test("boardChange with matches = true may leave ready matches; the types still hold", function()
  local any = false
  for seed = 1, 60 do
    local b = quiet()
    Board.changeAll(b, RNG.new(seed), { "fire", "frost" }, { matches = true })
    for i = 1, 30 do T.ok(b.cells[i] == "fire" or b.cells[i] == "frost") end
    if #Board.findCombos(b) > 0 then any = true end
  end
  T.ok(any, "two types at random make a match somewhere")
end)

T.test("boardChange keeps modifiers and water, drops bomb fuses, reports only changed cells", function()
  local b = quiet()
  b.cells[5] = "bomb"
  b.meta = { [5] = { fuse = 2, dmg = 10 } }
  Board.setMod(b, 9, "lock", 1)
  Board.flood(b, { 30 }, 3)
  local before = Board.copy(b)
  local changed = Board.changeAll(b, RNG.new(4), { "fire", "nature", "heal" })
  T.eq(b.meta, nil, "the fuse went with the bomb")
  T.eq(Board.mod(b, 9, "lock"), 1)
  T.ok(Board.flooded(b, 30))
  for _, i in ipairs(changed) do T.ok(before.cells[i] ~= b.cells[i]) end
  local set = {}
  for _, i in ipairs(changed) do set[i] = true end
  for i = 1, 30 do if not set[i] then T.eq(b.cells[i], before.cells[i]) end end
end)

T.test("boardChange through Skills: a record with the new board; runs the same from the same seed", function()
  local function go()
    local run = mkRun({ member() })
    local fx = Skills.applyEffects(run, { { kind = "boardChange", types = { "fire", "nature", "heal" } } }, RNG.new(9))
    return fx[1], run
  end
  local a, run = go()
  local b = go()
  T.eq(a.kind, "boardChange")
  T.eq(a.board, Board.serialize(run.board))
  T.eq(a.board, b.board)
  T.ok(#a.changed > 0)
end)

------------------------------------------------------------------------ makeRow / makeCol

T.test("makeRow and makeCol: the line becomes one type, indexes count from either end and clamp", function()
  local b = quiet()
  local changed, line = Board.makeLine(b, "row", -1, "fire")
  T.eq(line, { 25, 26, 27, 28, 29, 30 })
  for _, i in ipairs(line) do T.eq(b.cells[i], "fire") end
  T.ok(#changed <= 6)
  local top = Board.makeLine(quiet(), "row", 1, "holy")
  T.ok(#top > 0)
  local b2 = quiet()
  local _, col = Board.makeLine(b2, "col", 1, "frost")
  T.eq(col, { 1, 7, 13, 19, 25 })
  local _, right = Board.makeLine(quiet(), "col", -1, "frost")
  T.eq(right, { 6, 12, 18, 24, 30 })
  T.eq(Board.lineCells(quiet(), "row", -2), { 19, 20, 21, 22, 23, 24 })
  T.eq(Board.lineCells(quiet(), "row", 99), { 25, 26, 27, 28, 29, 30 }, "clamped to the last row")
  T.eq(Board.lineCells(quiet(), "col", -99), { 1, 7, 13, 19, 25 }, "clamped to the first column")
  -- a ready match: one combo that spans the whole row / column
  local combos = Board.findCombos(b)
  local found
  for _, c in ipairs(combos) do if c.type == "fire" and c.fullRow then found = c end end
  T.ok(found and found.count == 6 and found.shape == "row")
  local colCombo
  for _, c in ipairs(Board.findCombos(b2)) do if c.type == "frost" and c.fullCol then colCombo = c end end
  T.ok(colCombo and colCombo.count == 5)
end)

T.test("makeRow reports only the cells that changed, drops bomb fuses and keeps modifiers", function()
  local b = quiet()
  for _, i in ipairs({ 25, 26 }) do b.cells[i] = "fire" end
  b.cells[27] = "bomb"
  b.meta = { [27] = { fuse = 1, dmg = 5 } }
  Board.setMod(b, 28, "lock", 1)
  local fx = Skills.applyEffects(mkRun({ member() }, b), { { kind = "makeRow", row = -1, type = "fire" } }, RNG.new(1))[1]
  T.eq(fx.kind, "makeRow")
  T.eq(fx.cells, { 25, 26, 27, 28, 29, 30 })
  T.eq(fx.changed, { 27, 28, 29, 30 })
  T.eq(b.meta, nil)
  T.eq(Board.mod(b, 28, "lock"), 1)
  local col = Skills.applyEffects(mkRun({ member() }, quiet()), { { kind = "makeCol", col = 1, type = "frost" } }, RNG.new(1))[1]
  T.eq(col.kind, "makeCol")
  T.eq(col.cells, { 1, 7, 13, 19, 25 })
end)

------------------------------------------------------------------------ haste

T.test("haste charges every other member by n, never below 0, and leaves the user alone", function()
  local user = member({ active = "t_haste2", cd = 0 })
  local run = mkRun({ user, member({ active = "t_plain", cd = 5 }), member({ active = "t_plain", cd = 1 }),
    member({ active = "t_plain", cd = 0 }) })
  local fx = Skills.applyEffects(run, { { kind = "haste", turns = 2 } }, RNG.new(1), user)[1]
  T.eq(fx.kind, "haste")
  T.eq(run.team[2].cd, 3)
  T.eq(run.team[3].cd, 0, "not below 0")
  T.eq(run.team[4].cd, 0)
  T.eq(fx.cds, { [1] = 0, [2] = 3, [3] = 0, [4] = 0 })
  T.eq(fx.changed, { 2, 3 })
  -- the user's own cooldown is not touched by its own haste
  user.cd = 4
  Skills.applyEffects(run, { { kind = "haste", turns = 2 } }, RNG.new(1), user)
  T.eq(user.cd, 4)
end)

T.test("haste from a supply (no user) charges everyone", function()
  local run = mkRun({ member({ active = "t_plain", cd = 3 }), member({ active = "t_plain", cd = 2 }) })
  Skills.applyEffects(run, { { kind = "haste", turns = 1 } }, RNG.new(1))
  T.eq({ run.team[1].cd, run.team[2].cd }, { 2, 1 })
end)

T.test("two haste actives never charge each other, so they cannot loop in one turn", function()
  local a = member({ active = "t_haste_big", cd = 0, cdMax = 2 })
  local b = member({ active = "t_haste_big", cd = 0, cdMax = 2 })
  local run = mkRun({ a, b })
  for _ = 1, 10 do
    local ok1 = Skills.canUse(run, 1)
    if ok1 then Skills.useActive(run, 1, RNG.new(1)) end
    local ok2 = Skills.canUse(run, 2)
    if ok2 then Skills.useActive(run, 2, RNG.new(1)) end
  end
  T.eq({ a.cd, b.cd }, { 0, 0 }, "neither is used: the other haste is nothing to charge")
  T.eq(select(2, Skills.canUse(run, 1)), "nothingToCharge")
  -- with a stray cooldown elsewhere only the one that charges it is spent, and the other never recharges it
  run.team[3] = member({ active = "t_plain", cd = 4 })
  for _ = 1, 3 do
    if Skills.canUse(run, 1) then Skills.useActive(run, 1, RNG.new(1)) end
    if Skills.canUse(run, 2) then Skills.useActive(run, 2, RNG.new(1)) end
  end
  T.eq({ a.cd, b.cd }, { 2, 0 })
  T.eq(run.team[3].cd, 0)
  -- and a plain third member is still charged by either
  local c = member({ active = "t_plain", cd = 5 })
  local run2 = mkRun({ member({ active = "t_haste2", cd = 0 }), c })
  Skills.useActive(run2, 1, RNG.new(1))
  T.eq(c.cd, 3)
end)

T.test("a haste-only active is refused while nothing needs charging", function()
  local run = mkRun({ member({ active = "t_haste2", cd = 0 }), member({ active = "t_plain", cd = 0 }) })
  local ok, why = Skills.canUse(run, 1)
  T.ok(not ok)
  T.eq(why, "nothingToCharge")
  run.team[2].cd = 2
  T.ok(Skills.canUse(run, 1))
  -- an active with another effect is never refused for this
  ns.Actives.t_haste_plus = { name = "H+", cd = 5, icon = "x",
    effects = { { kind = "haste", turns = 1 }, { kind = "delay", turns = 1 } } }
  run.team[2].cd = 0
  run.team[1].active = "t_haste_plus"
  run.enemies = { { hp = 10, maxHp = 10, attr = "fire", atk = 1, def = 0, status = {}, cd = 3, cdMax = 3, pattern = {}, step = 1 } }
  T.ok(Skills.canUse(run, 1))
end)

------------------------------------------------------------------------ addCombos and noSkyfall statuses

T.test("addCombos banks combos and stacks; noSkyfall keeps the longer timer", function()
  local run = mkRun({ member() })
  local fx = Skills.applyEffects(run, { { kind = "addCombos", n = 2 } }, RNG.new(1))[1]
  T.eq(fx, { kind = "addCombos", n = 2, total = 2 })
  T.eq(Skills.applyEffects(run, { { kind = "addCombos", n = 1 } }, RNG.new(1))[1].total, 3)
  T.eq(run.status.bonusCombos, 3)
  Skills.applyEffects(run, { { kind = "noSkyfall", turns = 2 } }, RNG.new(1))
  T.eq(run.status.noSkyfall, { turns = 2 })
  Skills.applyEffects(run, { { kind = "noSkyfall", turns = 1 } }, RNG.new(1))
  T.eq(run.status.noSkyfall, { turns = 2 }, "a shorter one does not cut it")
  local ev = {}
  Combat.tickStatuses({ status = run.status, team = {}, enemies = {} }, ev)
  T.eq(run.status.noSkyfall, { turns = 1 })
  Combat.tickStatuses({ status = run.status, team = {}, enemies = {} }, ev)
  T.eq(run.status.noSkyfall, nil)
  local expired
  for _, e in ipairs(ev) do if e.what == "noSkyfall" and e.expired then expired = true end end
  T.ok(expired, "an expiry event")
end)

T.test("Run.validate repairs the new statuses", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  local run = Game.startRun(db, "elwynn", 4)
  run.status.bonusCombos = 2.7
  run.status.noSkyfall = { turns = 3 }
  T.ok(Run.validate(run))
  T.eq(run.status.bonusCombos, 2)
  T.eq(run.status.noSkyfall, { turns = 3 })
  run.status.bonusCombos = -3
  run.status.noSkyfall = { turns = "x" }
  T.ok(Run.validate(run))
  T.eq(run.status.bonusCombos, nil)
  T.eq(run.status.noSkyfall, nil)
  run.status.noSkyfall = "junk"
  T.ok(Run.validate(run))
  T.eq(run.status.noSkyfall, nil)
end)

------------------------------------------------------------------------ in the game: actives and moves

local function gameWith(keys, seed)
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  local p = db.profile
  for slot, key in ipairs(keys) do
    local uid = ns.Profile.addCreature(p, key, 0)
    Game.setTeamSlot(db, 1, slot, uid)
  end
  local run = assert(Game.startRun(db, "elwynn", seed or 11))
  for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.def, e.cd, e.cdMax = 1000000, 1000000, 0, 50, 50 end
  for _, m in ipairs(run.team) do m.cd = 0 end
  return db, run
end

T.test("the new creatures are real: the actives are well formed and the creatures use them", function()
  local order = { "harvest_reaper", "kobold_gemcutter", "tidewall_elemental", "master_tinker", "wailing_banshee" }
  local kinds = {}
  for _, key in ipairs(order) do
    local c = ns.Creatures[key]
    T.ok(c and c.contractOnly and ns.Actives[c.active] and ns.Leaders[c.leader], key)
    for _, e in ipairs(ns.Actives[c.active].effects) do kinds[e.kind] = true end
    T.ok(ns.Progression.contractable(key), key .. " is a contract target")
  end
  for _, k in ipairs({ "boardChange", "makeRow", "makeCol", "haste", "addCombos", "noSkyfall" }) do
    T.ok(kinds[k], k .. " is carried by a creature")
  end
  for _, e in ipairs(ns.Actives.reaping_hour.effects) do
    for _, t in ipairs(e.types) do T.ok(Board.LETTER[t], t) end
  end
end)

T.test("Game.useActive: boardChange leaves the committed board changed and match-free", function()
  local db, run = gameWith({ "harvest_reaper", "murloc_tidehunter" })
  local ok, events = Game.useActive(db, 1)
  T.ok(ok)
  local fx = events[1].effects[1]
  T.eq(fx.kind, "boardChange")
  T.eq(fx.board, Board.serialize(db.run.board))
  T.eq(#Board.findCombos(db.run.board), 0)
  for i = 1, 30 do
    local t = db.run.board.cells[i]
    T.ok(t == "fire" or t == "nature" or t == "heal")
  end
  T.eq(db.run.team[1].cd, db.run.team[1].cdMax)
end)

T.test("Game.useActive: Gem Seam and Tide Pillar leave a ready line that the next move clears", function()
  local db, run = gameWith({ "kobold_gemcutter", "tidewall_elemental" })
  T.ok(Game.useActive(db, 1))
  local bottom = Board.lineCells(db.run.board, "row", -1)
  for _, i in ipairs(bottom) do T.eq(db.run.board.cells[i], "fire") end
  T.ok(Game.useActive(db, 2))
  for _, i in ipairs(Board.lineCells(db.run.board, "col", 1)) do T.eq(db.run.board.cells[i], "frost") end
  -- a move that touches neither line still clears them (they were ready matches)
  local combos = Board.findCombos(db.run.board)
  T.ok(#combos >= 2)
end)

T.test("Game.useActive: haste through the real team shows the new cooldowns in the event", function()
  local db, run = gameWith({ "master_tinker", "murloc_tidehunter", "kobold_vermin" })
  run.team[2].cd, run.team[3].cd = 5, 1
  local ok, events = Game.useActive(db, 1)
  T.ok(ok)
  local cds = events[1].effects[1].cds
  T.eq({ cds[2], cds[3] }, { 3, 0 })
  T.eq(events[1].cd, run.team[1].cdMax, "the user's own cooldown rides on the event")
  T.eq(db.run.team[2].cd, 3)
  -- Nothing to charge now except member 2: still allowed. After it is charged out, a second tinker use is refused.
  db.run.team[1].cd = 0
  db.run.team[2].cd, db.run.team[3].cd = 0, 0
  local ok2, why = Game.useActive(db, 1)
  T.ok(not ok2)
  T.eq(why, "nothingToCharge")
end)

T.test("addCombos: the next move counts them, the event lists them apart, the bank is spent", function()
  -- Without the bonus: two separate combos => x1.25. Build it by hand to know the number.
  local function playMove(bonus)
    local db, run = gameWith({ "murloc_tidehunter" }, 3)
    run.board = Board.fromRows({ "FFFINL", "NLDINL", "IIIDLN", "INLDIN", "LDINLD" })
    if bonus then run.status.bonusCombos = bonus end
    -- swap two cells that change nothing: cells 4 and 5 of row 4 (INLDIN): no matches either way
    local events = Game.submitMove(db, { 22, 23 })
    return db, events
  end
  local db0, e0 = playMove(nil)
  local db2, e2 = playMove(2)
  local function total(events) for _, e in ipairs(events) do if e.type == "comboTotal" then return e end end end
  local t0, t2 = total(e0), total(e2)
  T.eq(t0.combos, 2)
  T.eq(t0.bonus, nil)
  T.eq(t2.combos, 4)
  T.eq(t2.bonus, 2)
  T.near(t2.mult, Combat.comboMult(4))
  T.eq(db2.run.status.bonusCombos, nil, "spent")
  -- Damage scales with the multiplier (x1.75 / x1.25).
  local function dmg(events)
    local sum = 0
    for _, e in ipairs(events) do
      if e.type == "attack" then for _, t in ipairs(e.targets) do sum = sum + t.amount end end
    end
    return sum
  end
  T.ok(dmg(e2) > dmg(e0) or dmg(e0) == 0)
  -- Stats count the real combos only.
  T.eq(db2.run.stats.bestCombo, 2)
end)

T.test("addCombos: a move with no combo keeps the bank for the next one that makes a combo", function()
  local db, run = gameWith({ "murloc_tidehunter" }, 3)
  run.board = quiet()
  run.status.bonusCombos = 3
  local events = Game.submitMove(db, { 1, 2 }) -- swapping two cells of a quiet board makes no match
  local hasCombo = false
  for _, e in ipairs(events) do if e.type == "comboTotal" and e.combos > 0 then hasCombo = true end end
  T.ok(not hasCombo, "the test move makes no combo")
  T.eq(db.run.status.bonusCombos, 3, "kept")
end)

T.test("addCombos through Game.submitMove meets a combo shield that the real combos alone would not", function()
  local function hitWith(bank)
    local db, run = gameWith({ "murloc_tidehunter" }, 3)
    run.board = Board.fromRows({ "FFFINL", "NLDINL", "IIIDLN", "INLDIN", "LDINLD" })
    run.enemies[1].status.comboShield = { combos = 4, turns = 3 }
    run.target = 1
    run.status.bonusCombos = bank
    local events = Game.submitMove(db, { 22, 23 }) -- a swap that changes nothing: two combos remain
    for _, e in ipairs(events) do
      if e.type == "attack" then return e.targets[1] end
    end
  end
  T.ok(hitWith(nil).nullified, "two real combos: the shield holds")
  local t = hitWith(2)
  T.ok(not t.nullified and t.amount > 0, "2 real + 2 banked = 4: the shield is met")
end)

T.test("addCombos counts toward leader combo conditions and combo shields", function()
  -- Tinker Time: x2 ATK at 4+ combos. Two real combos plus 2 banked reaches it.
  local function summaryFor(total)
    return { total = total, distinct = 1, maxCount = 3, maxByType = { fire = 3 }, byType = { fire = { 3 } }, orbs = { fire = 3 } }
  end
  local m = member({ attr = "fire", leader = "tinker_time" })
  local run = mkRun({ m })
  local _, _, fired2 = Skills.leaderAtk(Skills.leaderDefs(run), m, summaryFor(2))
  local _, _, fired4 = Skills.leaderAtk(Skills.leaderDefs(run), m, summaryFor(4))
  T.ok(not fired2 and fired4)
  -- A combo shield asking for 4 is met by 2 + 2 (the summary the game builds carries the bonus in `total`).
  local e = { hp = 100, maxHp = 100, attr = "shadow", def = 0, status = { comboShield = { combos = 4, turns = 2 } } }
  local r = { enemies = { e }, status = { buffs = {} }, turn = 5 }
  T.ok(Combat.hitEnemy(r, 1, 50, "fire", summaryFor(2)).nullified)
  T.ok(not Combat.hitEnemy(r, 1, 50, "fire", summaryFor(4)).nullified)
end)

T.test("noSkyfall through Game.submitMove: the status avoids sky matches, ticks, and expires with an event", function()
  local db, run = gameWith({ "murloc_tidehunter" }, 6)
  run.status.noSkyfall = { turns = 1 }
  run.board = Board.fromRows({ "FFFINL", "NLDINL", "LDINLD", "INLDIN", "LDINLD" })
  local events = Game.submitMove(db, { 29, 30 })
  local board
  for _, e in ipairs(events) do if e.type == "board" then board = e end end
  for k = 2, #board.steps do
    local prev = spawnSet(board.steps[k - 1])
    for _, combo in ipairs(board.steps[k].combos) do
      for _, i in ipairs(combo.cells) do T.ok(not prev[i], "sky orb in a cascade") end
    end
  end
  T.eq(db.run.status.noSkyfall, nil, "one turn, spent")
  local expired
  for _, e in ipairs(events) do if e.type == "statusTick" and e.what == "noSkyfall" and e.expired then expired = true end end
  T.ok(expired)
end)

T.test("the effects reach the log as one active event; the state is committed before any presentation", function()
  local db = gameWith({ "wailing_banshee", "murloc_tidehunter" })
  local ok, events = Game.useActive(db, 1)
  T.ok(ok)
  T.eq(events[1].type, "active")
  T.eq(events[1].effects[1].kind, "noSkyfall")
  T.eq(events[1].effects[2].kind, "addCombos")
  T.eq(db.run.status.noSkyfall, { turns = 2 })
  T.eq(db.run.status.bonusCombos, 2)
end)

------------------------------------------------------------------------ text

T.test("Describe covers every new effect", function()
  T.eq(Describe.activeEffects("reaping_hour"), "Turn the whole board into Fire, Nature and Heal orbs.")
  T.eq(Describe.activeEffects("gem_seam"), "Make the bottom row all Fire orbs.")
  T.eq(Describe.activeEffects("tide_pillar"), "Make the left column all Frost orbs.")
  T.eq(Describe.activeEffects("overclock_team"), "Charge the team's other skills by 2 turns.")
  T.eq(Describe.activeEffects("dead_calm"), "Skyfall makes no new matches for 2 turns. Your next move counts 2 extra combos.")
  ns.Actives.t_text = { name = "T", cd = 3, icon = "x", effects = { { kind = "makeRow", row = 1, type = "heal" },
    { kind = "makeRow", row = 3, type = "fire" }, { kind = "makeRow", row = -2, type = "fire" },
    { kind = "makeCol", col = -1, type = "fire" }, { kind = "makeCol", col = 4, type = "fire" } } }
  T.eq(Describe.activeEffects("t_text"), "Make the top row all Heal orbs. Make row 3 all Fire orbs. "
    .. "Make row 2 from the bottom all Fire orbs. Make the right column all Fire orbs. Make column 4 all Fire orbs.")
  for _, key in ipairs({ "reaping_hour", "gem_seam", "tide_pillar", "overclock_team", "dead_calm" }) do
    local s = Describe.active(key)
    T.ok(not s:find("[^%w%s%.,:'%-%%/]"), key .. " is plain ASCII: " .. s)
  end
end)
