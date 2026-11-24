local T, ns = ...
-- Enhanced orbs (#8) and the actives enhance / attributeChange (#29): the "plus" orb modifier, its damage and heal
-- bonus, the enhanced-skyfall hook (Combat.plusSkyfall), the effects, and the two contract-only creatures.
local Board, RNG, Combat, Game, Skills, Describe, Run =
  ns.Board, ns.RNG, ns.Combat, ns.Game, ns.Skills, ns.Describe, ns.Run

local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }
local function quiet() return Board.fromRows(QUIET) end
local COLS = 6
local function idx(c, r) return (r - 1) * COLS + c end

ns.Leaders.t_plus_none = { name = "None", effects = {} }

local function member(extra)
  local m = { key = "murloc_tidehunter", attr = "fire", family = "murloc", atk = 100, hp = 100, rcv = 10,
    leader = "t_plus_none", cd = 0, cdMax = 4, bound = 0 }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function mkRun(team, board)
  return { team = team or { member() }, enemies = {}, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 100,
    board = board or quiet(), turn = 1 }
end

-- A summary from hand-made combos ({type, count, plus}).
local function summary(list)
  local combos = {}
  for _, c in ipairs(list) do combos[#combos + 1] = { type = c[1], count = c[2], plus = c[3] } end
  return Combat.summarize(combos)
end

local function rawOf(run, s)
  local total = 0
  for _, a in ipairs(Combat.planAttacks(run, s)) do total = total + a.raw end
  return total
end

------------------------------------------------------------------------ the board

T.test("enhance: by type, by list, random; skips empty, Blight and already enhanced orbs", function()
  local b = Board.fromRows({ "FFBHLL", "INLDIN", "LDINLD", "NLDINL", "DINLDI" })
  T.eq(Board.enhanceType(b, "fire"), { 1, 2 })
  T.ok(Board.isEnhanced(b, 1) and Board.mod(b, 1, "plus") == 1)
  T.eq(Board.enhanceType(b, "fire"), {}, "already enhanced")
  T.eq(Board.enhanceType(b, { "heal", "blight" }), { 4 }, "Blight cannot be enhanced")
  T.eq(Board.enhance(b, { 3 }), {}, "Blight cannot be enhanced")
  b.cells[5] = nil
  T.eq(Board.enhance(b, { 5, 6 }), { 6 }, "an empty cell cannot be enhanced")
  local r1, r2 = RNG.new(5), RNG.new(5)
  local b2 = Board.copy(b)
  local a = Board.enhanceRandom(b, r1, 4)
  T.eq(#a, 4)
  T.eq(Board.enhanceRandom(b2, r2, 4), a, "deterministic")
  for _, i in ipairs(a) do T.ok(b.cells[i] ~= "blight" and b.cells[i] ~= nil) end
end)

T.test("an enhanced orb rides its orb through swaps and falls, keeps through a type change, goes when matched", function()
  local b = quiet()
  Board.enhance(b, { idx(1, 1) })
  Board.applyPath(b, { idx(1, 1), idx(2, 1), idx(2, 2) })
  T.ok(Board.isEnhanced(b, idx(2, 2)) and not Board.isEnhanced(b, idx(1, 1)))
  Board.setType(b, idx(2, 2), "fire")
  T.ok(Board.isEnhanced(b, idx(2, 2)), "a type change keeps it")
  -- Round trip through the save string and the run repair.
  local s = Board.serialize(b)
  T.ok(s:find(";o=8:plus=1", 1, true), s)
  local back = Board.deserialize(s)
  Run._repairBoardMaps(back)
  T.ok(Board.isEnhanced(back, idx(2, 2)))
  -- A falling orb takes it along; a matched one loses it.
  local g = Board.fromRows({ "INLDIN", "FFFDIN", "NLDINL", "DINLDI", "LDINLD" })
  Board.enhance(g, { idx(1, 1), idx(2, 2) })
  local combos = Board.findCombos(g)
  T.eq(#combos, 1)
  T.eq(combos[1].plus, 1)
  Board.clear(g, combos)
  Board.gravity(g)
  T.ok(Board.isEnhanced(g, idx(1, 2)), "fell one row")
  T.ok(not Board.isEnhanced(g, idx(2, 2)))
  Board.reroll(g, RNG.new(2))
  T.eq(g.mods, nil, "a reroll drops it")
end)

T.test("findCombos counts enhanced orbs only when there are some (a plain board gives the old combos)", function()
  local b = Board.fromRows({ "FFFDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" })
  local plain = Board.findCombos(b)
  T.eq(plain[1].plus, nil)
  Board.enhance(b, { 1, 3 })
  T.eq(Board.findCombos(b)[1].plus, 2)
  T.eq(Board.findCombos({ cols = 6, rows = 5, cells = b.cells })[1].plus, nil, "a bare board table works")
end)

------------------------------------------------------------------------ damage and heal

T.test("damage: +6% per enhanced orb in a combo, 0/1/3 enhanced; no enhanced orbs = the old numbers exactly", function()
  local run = mkRun()
  local s0 = summary({ { "fire", 3 } })
  T.eq(s0.plus, nil)
  T.eq(s0.plusOrbs, nil)
  T.eq(rawOf(run, s0), 100)
  T.near(rawOf(run, summary({ { "fire", 3, 1 } })), 106, 1e-9)
  T.near(rawOf(run, summary({ { "fire", 3, 3 } })), 118, 1e-9)
  -- Per combo: a 4-orb combo with 3 enhanced and a plain 3-orb combo, x1.25 for two combos.
  local s = summary({ { "fire", 4, 3 }, { "fire", 3 } })
  T.eq(s.plusOrbs.fire, 3)
  T.eq(s.plus.fire, { [1] = 3 })
  T.near(rawOf(run, s), 100 * (1.25 * 1.18 + 1) * 1.25, 1e-9)
  -- Other attributes do not get it.
  T.eq(rawOf(run, summary({ { "frost", 3, 3 } })), 0)
  -- A sub attack of another attribute gets its combo's bonus too (it reads the same factors).
  local sub = mkRun({ member({ attr = "frost", sub = "fire" }) })
  T.near(rawOf(sub, summary({ { "fire", 3, 2 } })), 100 * 1.12 / 3, 1e-9)
end)

T.test("heal: +6% per enhanced Heal orb, the same rule", function()
  local run = mkRun()
  T.eq(Combat.planHeal(run, summary({ { "heal", 3 } })), 100)
  T.eq(Combat.planHeal(run, summary({ { "heal", 3, 1 } })), 106)
  T.eq(Combat.planHeal(run, summary({ { "heal", 3, 3 } })), 118)
  T.eq(Combat.planHeal(run, summary({ { "heal", 4, 2 }, { "heal", 3 } })), math.floor(100 * (1.25 * 1.12 + 1) * 1.25))
end)

------------------------------------------------------------------------ the skyfall hook

local function holed(seed)
  local rng = RNG.new(seed)
  local b = Board.fill(Board.new(6, 5), rng)
  for i = 1, 30 do if rng:chance(0.5) then b.cells[i] = nil end end
  Board.gravity(b)
  return b
end

T.test("plusChance nil, {} or zero draws nothing extra; a chance enhances the orbs that fall in", function()
  for seed = 1, 40 do
    local ref = holed(seed)
    local rr = RNG.new(seed * 3)
    local spRef = Board.refill(Board.copy(ref), rr)
    for _, chance in ipairs({ {}, { fire = 0 }, { fire = 0, heal = 0, blight = 1 } }) do
      local b = Board.copy(ref)
      local r = RNG.new(seed * 3)
      local sp = Board.refill(b, r, nil, false, chance)
      T.eq(r.state, rr.state, "no extra draw")
      T.eq(sp, spRef)
      T.eq(b.mods, nil)
    end
    local b = Board.copy(ref)
    local r = RNG.new(seed * 3)
    local sp = Board.refill(b, r, nil, false, { fire = 1 })
    local fires = 0
    for k, s in ipairs(sp) do
      T.eq(s.to, spRef[k].to)
      if s.type == "fire" then
        fires = fires + 1
        T.eq(s.plus, 1)
        T.ok(Board.isEnhanced(b, s.to))
      else
        T.eq(s.plus, nil)
      end
    end
    -- One extra draw per Fire orb, after its type draw: the stream moves on by exactly that many.
    local check = RNG.new(seed * 3)
    for _ = 1, #sp + fires do check:nextRaw() end
    T.eq(r.state, check.state)
  end
end)

T.test("Combat.plusSkyfall is nil by default and Game.submitMove hands it to the resolve", function()
  T.eq(Combat.plusSkyfall({ team = {} }), nil)
  local function game(seed)
    local db = Game.init(nil)
    Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
    db.profile.tutorial.drag = true
    local run = assert(Game.startRun(db, "elwynn", seed))
    for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.cd = 1000000, 1000000, 50 end
    run.board = Board.fromRows({ "FFIFNL", "NLDINL", "LDINLD", "INLDIN", "LDINLD" })
    return db
  end
  local plainDb, zeroDb, oneDb = game(4), game(4), game(4)
  local plain = Game.submitMove(plainDb, { 4, 3 })
  local saved = Combat.plusSkyfall
  Combat.plusSkyfall = function() return { fire = 0, frost = 0 } end
  local zero = Game.submitMove(zeroDb, { 4, 3 })
  Combat.plusSkyfall = function() return { fire = 1, frost = 1, nature = 1, holy = 1, shadow = 1, heal = 1 } end
  local ok, one = pcall(Game.submitMove, oneDb, { 4, 3 })
  Combat.plusSkyfall = saved
  T.ok(ok, tostring(one))
  T.eq(zero, plain, "a zero chance changes nothing in the log")
  T.eq(zeroDb.run.rng, plainDb.run.rng)
  local spawned, enhanced = 0, 0
  for _, ev in ipairs(one) do
    if ev.type == "board" then
      for _, st in ipairs(ev.steps) do
        for _, s in ipairs(st.spawns) do
          spawned = spawned + 1
          if s.plus then enhanced = enhanced + 1 end
        end
      end
      T.ok(ev.after:find(";o=", 1, true), "the board string carries them")
    end
  end
  T.ok(spawned > 0 and enhanced > 0)
end)

------------------------------------------------------------------------ the turn: damage through submitMove

T.test("a move matching enhanced orbs: the combo carries plus and the attack is 6% bigger per orb", function()
  local function play(plusCells)
    local db = Game.init(nil)
    Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
    db.profile.tutorial.drag = true
    local run = assert(Game.startRun(db, "elwynn", 9))
    for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.def, e.cd = 1000000, 1000000, 0, 50 end
    -- Frost: the murloc starter's attribute. Moving cell 4 to 3 makes a row of three Frost orbs.
    run.board = Board.fromRows({ "IIFINL", "NLDFNL", "LDINLD", "FNLDFN", "LDFNLD" })
    Board.enhance(run.board, plusCells)
    local events = Game.submitMove(db, { 4, 3 })
    local raw, combo = {}, nil
    for _, ev in ipairs(events) do
      if ev.type == "attack" and ev.attr == "frost" and not ev.sub then raw[ev.slot] = ev.raw end
      if ev.type == "board" then combo = ev.steps[1].combos[1] end
    end
    return raw, combo
  end
  local raw0, c0 = play({})
  local raw2, c2 = play({ 1, 2 })
  T.eq(c0.type, "frost")
  T.eq(c0.plus, nil)
  T.eq(c2.plus, 2)
  local any = false
  for slot, r in pairs(raw0) do
    any = true
    -- raw is floored in the event; the bonus is 12% of the unfloored number.
    T.ok(raw2[slot] >= math.floor(r * 1.12) - 1 and raw2[slot] <= math.floor((r + 1) * 1.12), slot .. ": " .. raw2[slot] .. " vs " .. r)
  end
  T.ok(any, "a Frost member attacked")
end)

------------------------------------------------------------------------ the effects

T.test("enhance effect: every orb of a type with no RNG, or n random orbs with one shuffle", function()
  local run = mkRun(nil, Board.fromRows({ "LLFINL", "NLDINL", "LDINLD", "INLDIN", "LDINLD" }))
  local rng = RNG.new(7)
  local s0 = rng.state
  local fx = Skills.applyEffects(run, { { kind = "enhance", of = "holy" } }, rng)[1]
  T.eq(rng.state, s0, "no RNG")
  T.eq(fx.kind, "enhance")
  T.eq(fx.of, "holy")
  local holy = {}
  for i = 1, 30 do if run.board.cells[i] == "holy" then holy[#holy + 1] = i end end
  T.eq(fx.cells, holy)
  local fx2 = Skills.applyEffects(run, { { kind = "enhance", n = 5 } }, rng)[1]
  T.eq(#fx2.cells, 5)
  for _, i in ipairs(fx2.cells) do T.ok(run.board.cells[i] ~= "holy", "already enhanced orbs are skipped") end
end)

T.test("attributeChange effect: the team attacks as the new attribute, ticks down and comes back", function()
  local a, b, c = member({ attr = "frost" }), member({ attr = "fire" }), member({ attr = "shadow", sub = "holy" })
  local run = mkRun({ a, b, c })
  local fx = Skills.applyEffects(run, { { kind = "attributeChange", attr = "fire", turns = 2 } }, RNG.new(1))[1]
  T.eq(fx.kind, "attributeChange")
  T.eq(fx.slots, { 1, 3 }, "a member that already is Fire is left alone")
  T.eq(a.attr, "fire")
  T.eq(a.attributeChange, { original = "frost", turns = 2, source = "active" })
  T.eq(b.attributeChange, nil)
  T.eq(c.attr, "fire")
  T.eq(c.sub, "holy", "the sub attribute stays")
  T.near(rawOf(run, summary({ { "fire", 3 } })), 300 + 0, 1e-9)
  local ev = {}
  Combat.tickStatuses(run, ev)
  T.eq(a.attr, "fire")
  Combat.tickStatuses(run, ev)
  T.eq(a.attr, "frost")
  T.eq(c.attr, "shadow")
  T.eq(a.attributeChange, nil)
  local expired = 0
  for _, e in ipairs(ev) do if e.what == "attributeChange" and e.expired then expired = expired + 1 end end
  T.eq(expired, 2)
end)

T.test("attributeChange over an enemy's change keeps the true original; self only changes the user", function()
  local a, b = member({ attr = "frost" }), member({ attr = "nature" })
  local run = mkRun({ a, b })
  Combat.attributeChange(run, { 1, 2 }, "shadow", 3) -- an enemy's curse
  Skills.applyEffects(run, { { kind = "attributeChange", attr = "fire", turns = 1, target = "self" } }, RNG.new(1), b)
  T.eq(a.attr, "shadow")
  T.eq(b.attr, "fire")
  T.eq(b.attributeChange, { original = "nature", turns = 1, source = "active" })
  -- HP and RCV never follow a temporary attribute.
  local hp, rcv = Run.teamTotals(run.team)
  T.eq(hp, 200)
  T.eq(rcv, 20)
  -- A saved run with the change repairs cleanly.
  Combat.tickStatuses(run, {})
  T.eq(b.attr, "nature")
end)

------------------------------------------------------------------------ content, text, Game

T.test("the new creatures are contract-only and carry enhance and attributeChange", function()
  local kinds = {}
  for _, key in ipairs({ "gnome_jewelcrafter", "twilight_flamecaller" }) do
    local c = ns.Creatures[key]
    T.ok(c and c.contractOnly and ns.Actives[c.active] and ns.Leaders[c.leader], key)
    T.ok(ns.Progression.contractable(key), key .. " is a contract target")
    for _, e in ipairs(ns.Actives[c.active].effects) do kinds[e.kind] = true end
  end
  T.ok(kinds.enhance and kinds.attributeChange)
end)

T.test("Describe: the new effects in plain ASCII", function()
  T.eq(Describe.activeEffects("brilliant_cut"), "Enhance every Holy orb (+6% to its combo when matched).")
  T.eq(Describe.activeEffects("kindle_the_ranks"), "Your team attacks as Fire for 2 turns.")
  ns.Actives.t_plus_text = { name = "T", cd = 3, icon = "x", effects = { { kind = "enhance", n = 4 },
    { kind = "attributeChange", attr = "shadow", turns = 1, target = "self" } } }
  T.eq(Describe.activeEffects("t_plus_text"),
    "Enhance 4 random orbs (+6% to their combos when matched). Attack as Shadow for 1 turn.")
  for _, key in ipairs({ "brilliant_cut", "kindle_the_ranks" }) do
    local s = Describe.active(key)
    T.ok(not s:find("[^%w%s%.,:'%-%%/%(%)%+]"), key .. " is plain ASCII: " .. s)
  end
end)

local function gameWith(keys, seed)
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  for slot, key in ipairs(keys) do
    local uid = ns.Profile.addCreature(db.profile, key, 0)
    Game.setTeamSlot(db, 1, slot, uid)
  end
  local run = assert(Game.startRun(db, "elwynn", seed or 11))
  for _, e in ipairs(run.enemies) do e.hp, e.maxHp, e.def, e.cd, e.cdMax = 1000000, 1000000, 0, 50, 50 end
  for _, m in ipairs(run.team) do m.cd = 0 end
  return db, run
end

T.test("Game.useActive: Brilliant Cut and Kindle the Ranks commit before the log plays, and survive Run.validate", function()
  local db = gameWith({ "gnome_jewelcrafter", "twilight_flamecaller", "murloc_tidehunter" })
  local ok, events = Game.useActive(db, 1)
  T.ok(ok)
  T.eq(events[1].type, "active")
  local fx = events[1].effects[1]
  T.eq(fx.kind, "enhance")
  for _, i in ipairs(fx.cells) do T.ok(Board.isEnhanced(db.run.board, i)) end
  ok, events = Game.useActive(db, 2)
  T.ok(ok)
  fx = events[1].effects[1]
  T.eq(fx.kind, "attributeChange")
  T.eq(fx.slots[1], 1)
  T.eq(fx.slots[2], 3, "the Flamecaller is Fire already")
  for _, m in ipairs(db.run.team) do T.eq(m.attr, "fire") end
  T.eq(db.run.team[3].attr, "fire")
  T.eq(db.run.team[3].attributeChange.original, "frost")
  local copy = ns.Util.deepCopy(db.run)
  T.ok(Run.validate(copy))
  T.eq(copy.team[3].attr, "fire")
  T.eq(copy.board.mods, db.run.board.mods)
end)
