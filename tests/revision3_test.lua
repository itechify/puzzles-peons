local T, ns = ...
-- Revision 3: supplies (bag, loadout, use, return exactly once), the v3 -> v4 save migration, defeat
-- causes, missed medals, the next goal, contract drop info, leader affinity, the Westfall elite and
-- Rhahk'Zor's shield phase, and the three-move tutorial floor.
local Game, Board, Util, Save, P, RNG = ns.Game, ns.Board, ns.Util, ns.Save, ns.Progression, ns.RNG

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path -- lines up Fire, Frost and Holy

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }
    db.profile.dungeons[k].unlocked = true
  end
  return db
end

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

-- Makes the next move kill the current floor (one living enemy at 1 HP, a 3-combo board).
local function winFloor(db)
  local run = db.run
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first then
        e.hp, e.def, e.status, first = 1, 0, {}, false
        e.recruit, e.endure = nil, nil
      else
        e.dead, e.hp = true, 0
      end
    end
  end
  run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

local function winRun(db, dungeon, seed, opts)
  opts = opts or {}
  Game.startRun(db, dungeon, seed or 5)
  if opts.before then opts.before(db) end
  while db.run do
    if db.run.floor == db.run.floors and opts.turn then db.run.turn = opts.turn end
    winFloor(db)
  end
  return db.lastResult
end

-- A 1-swap path that creates no match on the current board.
local function idlePath(board)
  for i = 1, 29 do
    local j = i + 1
    if Board.adjacent(board, i, j) and board.cells[i] ~= board.cells[j] then
      local b = Board.copy(board)
      Board.swap(b, i, j)
      if #Board.findCombos(b) == 0 then return { i, j } end
    end
  end
  return { 1, 2 }
end

local function give(db, key, n)
  db.profile.bag[key] = (db.profile.bag[key] or 0) + (n or 1)
end

------------------------------------------------------------------------ supplies: content

T.test("supplies: the five supplies exist with name, icon, cost, desc and active-vocabulary effects", function()
  T.eq(#ns.SupplyOrder, 5)
  local kinds = { healPct = true, buff = true, moveTime = true, cleanse = true, delay = true, unlock = true }
  local seen = {}
  for _, key in ipairs(ns.SupplyOrder) do
    local s = ns.Supplies[key]
    T.ok(s, key)
    T.eq(s.key, key)
    T.ok(type(s.name) == "string" and s.name ~= "", key .. " name")
    T.ok(type(s.icon) == "string" and s.icon:find("^Interface\\Icons\\"), key .. " icon")
    T.ok(type(s.cost) == "number" and s.cost > 0 and s.cost == math.floor(s.cost), key .. " cost")
    T.ok(type(s.desc) == "string" and s.desc ~= "", key .. " desc")
    T.ok(#s.effects >= 1, key .. " effects")
    for _, e in ipairs(s.effects) do T.ok(kinds[e.kind], key .. " effect " .. tostring(e.kind)) end
    local d = ns.Describe.supply(key)
    T.ok(d:find(s.name, 1, true) == 1 and not d:find("nil"), d)
    seen[key] = true
  end
  for key in pairs(ns.Supplies) do T.ok(seen[key], key .. " in SupplyOrder") end
  T.eq(ns.Supplies.minor_healing_potion.cost, 60)
  T.eq(ns.Supplies.elixir_of_the_mongoose.cost, 90)
  T.eq(ns.Supplies.swiftness_potion.cost, 50)
  T.eq(ns.Supplies.purification_draught.cost, 70)
  T.eq(ns.Supplies.frost_oil.cost, 80)
  T.eq(ns.Describe.supply("minor_healing_potion"), "Minor Healing Potion: Heal 30% of max HP.")
  T.eq(ns.Describe.supply("nope"), "")
end)

------------------------------------------------------------------------ supplies: buy and loadout

T.test("buySupply: spends gold into the bag; rejects unknown keys, bad counts, short gold and a full bag", function()
  local db = newDb()
  local p = db.profile
  p.gold = 500
  T.eq({ Game.buySupply(db, "nope") }, { false, "unknown" })
  T.eq({ Game.buySupply(db, "frost_oil", 0) }, { false, "badCount" })
  T.eq({ Game.buySupply(db, "frost_oil", 1.5) }, { false, "badCount" })
  T.eq({ Game.buySupply(db, "frost_oil", "2") }, { false, "badCount" })
  T.eq(p.lastSpend, nil)
  T.eq(Game.buySupply(db, "frost_oil"), true)
  T.eq(p.gold, 420)
  T.eq(p.bag.frost_oil, 1)
  T.eq(p.lastSpend, p.nextRunId)
  T.eq(Game.buySupply(db, "minor_healing_potion", 3), true)
  T.eq(p.gold, 240)
  T.eq(p.bag.minor_healing_potion, 3)
  T.eq({ Game.buySupply(db, "elixir_of_the_mongoose", 3) }, { false, "gold" })
  T.eq(p.gold, 240)
  T.eq(p.bag.elixir_of_the_mongoose, nil)
  p.gold = 100000
  p.bag.swiftness_potion = ns.Profile.BAG_MAX - 1
  T.eq({ Game.buySupply(db, "swiftness_potion", 2) }, { false, "full" })
  T.eq(Game.buySupply(db, "swiftness_potion", 1), true)
  T.eq(p.bag.swiftness_potion, ns.Profile.BAG_MAX)
  local list = Game.supplies(db)
  T.eq(#list, 5)
  T.eq(list[1].key, "minor_healing_potion")
  T.eq(list[1].count, 3)
  T.eq(list[2].count, 0)
end)

T.test("setLoadout: up to two owned supplies (a repeat needs two); bad input keeps the old loadout", function()
  local db = newDb()
  local p = db.profile
  give(db, "frost_oil", 1)
  give(db, "minor_healing_potion", 2)
  T.eq({ Game.setLoadout(db, "x") }, { false, "badLoadout" })
  T.eq({ Game.setLoadout(db, { "nope" }) }, { false, "unknown" })
  T.eq({ Game.setLoadout(db, { "swiftness_potion" }) }, { false, "notOwned" })
  T.eq({ Game.setLoadout(db, { "frost_oil", "frost_oil" }) }, { false, "notOwned" })
  T.eq({ Game.setLoadout(db, { "frost_oil", "minor_healing_potion", "minor_healing_potion" }) }, { false, "tooMany" })
  T.eq({ Game.setLoadout(db, { foo = "frost_oil" }) }, { false, "badLoadout" })
  T.eq(p.loadout, {})
  T.eq(Game.setLoadout(db, { "minor_healing_potion", "minor_healing_potion" }), true)
  T.eq(p.loadout, { "minor_healing_potion", "minor_healing_potion" })
  T.eq(Game.supplies(db)[1].loadout, 2)
  T.eq(Game.setLoadout(db, { "frost_oil", "minor_healing_potion" }), true)
  T.eq(p.loadout, { "frost_oil", "minor_healing_potion" })
  T.eq(Game.setLoadout(db, {}), true)
  T.eq(p.loadout, {})
end)

T.test("startRun takes the loadout from the bag (as far as it goes); a rejected start touches nothing", function()
  local db = newDb()
  local p = db.profile
  give(db, "frost_oil", 1)
  give(db, "minor_healing_potion", 1)
  T.eq(Game.setLoadout(db, { "frost_oil", "minor_healing_potion" }), true)
  p.dungeons.westfall.unlocked = false
  T.eq(Game.startRun(db, "westfall"), nil)
  T.eq(Game.startRun(db, "nowhere"), nil)
  T.eq(p.bag, { frost_oil = 1, minor_healing_potion = 1 })
  local run = Game.startRun(db, "elwynn", 7)
  T.eq(run.supplies, { { key = "frost_oil", used = false }, { key = "minor_healing_potion", used = false } })
  T.eq(p.bag, {})
  T.eq({ Game.startRun(db, "elwynn") }, { nil, "runInProgress" })
  T.eq(p.bag, {})
  T.eq(p.loadout, { "frost_oil", "minor_healing_potion" }, "the loadout is kept as a preference")
  Game.abandonRun(db)
  T.eq(p.bag, { frost_oil = 1, minor_healing_potion = 1 })
  -- With one potion left, a loadout of two brings one.
  p.loadout = { "minor_healing_potion", "minor_healing_potion" }
  run = Game.startRun(db, "elwynn", 8)
  T.eq(run.supplies, { { key = "minor_healing_potion", used = false } })
  T.eq(p.bag, { frost_oil = 1 })
end)

------------------------------------------------------------------------ supplies: use

local function runWith(keys, dungeon, seed)
  local db = newDb("kobold")
  for _, k in ipairs(keys) do give(db, k, 1) end
  T.eq(Game.setLoadout(db, keys), true)
  Game.startRun(db, dungeon or "westfall", seed or 11)
  return db
end

T.test("useSupply: each supply applies its effect, costs no turn and no cooldown, and is used once", function()
  local db = runWith({ "minor_healing_potion", "elixir_of_the_mongoose" })
  local run = db.run
  local cds = {}
  for i, m in ipairs(run.team) do cds[i] = m.cd end
  run.hp = 10
  local ok, events = Game.useSupply(db, 1)
  T.eq(ok, true)
  T.eq(events[1].type, "supply")
  T.eq(events[1].index, 1)
  T.eq(events[1].key, "minor_healing_potion")
  T.eq(events[1].effects[1].kind, "heal")
  T.eq(run.hp, 10 + math.floor(run.maxHp * 0.3))
  T.eq(events[1].hp, run.hp)
  T.eq(run.turn, 0)
  for i, m in ipairs(run.team) do T.eq(m.cd, cds[i], "cooldowns untouched") end
  T.eq(run.supplies[1].used, true)
  T.eq({ Game.useSupply(db, 1) }, { false, "used" })
  T.eq({ Game.useSupply(db, 3) }, { false, "badIndex" })
  T.eq({ Game.useSupply(db, "1") }, { false, "badIndex" })
  ok, events = Game.useSupply(db, 2)
  T.eq(ok, true)
  T.eq(events[1].effects[1], { kind = "buff", atkMult = 1.5, turns = 2 })
  T.eq(run.status.buffs[#run.status.buffs].atkMult, 1.5)
  T.eq(ns.Skills.buffMult(run, run.team[1]), 1.5, "team-wide: no attr or family filter")
  Game.abandonRun(db)
  T.eq({ Game.useSupply(db, 1) }, { false, "noRun" })
end)

T.test("useSupply: swiftness adds move time, purification cleanses, frost oil delays every enemy", function()
  local db = runWith({ "swiftness_potion", "purification_draught" })
  local run = db.run
  local base = Game.moveTime(db)
  T.eq(Game.useSupply(db, 1), true)
  T.eq(Game.moveTime(db), base + 2)
  run.board.cells[1], run.board.cells[2] = "blight", "blight"
  run.status.poison = { dmg = 5, turns = 3 }
  local _, events = Game.useSupply(db, 2)
  T.eq(events[1].effects[1].kind, "cleanse")
  T.eq(events[1].effects[1].cured, true)
  T.eq(run.status.poison, nil)
  T.ok(run.board.cells[1] == "heal" and run.board.cells[2] == "heal")
  Game.abandonRun(db)

  db = runWith({ "frost_oil" })
  run = db.run
  local before = {}
  for i, e in ipairs(run.enemies) do before[i] = e.cd end
  _, events = Game.useSupply(db, 1)
  T.eq(events[1].effects[1].kind, "delay")
  for i, e in ipairs(run.enemies) do T.eq(e.cd, before[i] + 1) end
  -- A supply this build does not know cannot be used, but it still goes back to the bag.
  db.run.supplies[2] = { key = "future_potion", used = false }
  T.eq({ Game.useSupply(db, 2) }, { false, "unknown" })
  Game.abandonRun(db)
  T.eq(db.profile.bag.future_potion, 1)
end)

------------------------------------------------------------------------ supplies: exactly once

T.test("unused supplies return exactly once: victory, defeat, abandon, double finish, reload, corrupt repair", function()
  -- Victory: the used one is gone, the unused one is back; rewards say which.
  local db = runWith({ "frost_oil", "minor_healing_potion" }, "elwynn")
  Game.useSupply(db, 1)
  while db.run do winFloor(db) end
  local rw = db.lastResult
  T.eq(rw.result, "victory")
  T.eq(rw.supplies, { used = { "frost_oil" }, returned = { "minor_healing_potion" } })
  T.eq(db.profile.bag, { minor_healing_potion = 1 })

  -- Defeat.
  db = runWith({ "frost_oil" }, "deadmines")
  db.run.hp = 1
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then e.cd = 1; e.intent = { key = "bite", action = "attack", text = "Bite", amount = 50, hits = 1 } end
  end
  Game.submitMove(db, idlePath(db.run.board))
  T.eq(db.lastResult.result, "defeat")
  T.eq(db.lastResult.supplies.returned, { "frost_oil" })
  T.eq(db.profile.bag.frost_oil, 1)

  -- Double finish: the second call grants nothing.
  db = runWith({ "frost_oil" }, "elwynn")
  local run = db.run
  local events = {}
  Game._finishRun(db, "abandoned", events)
  T.eq(db.profile.bag.frost_oil, 1)
  db.run = run
  T.eq(Game._finishRun(db, "abandoned", events), nil)
  T.eq(db.profile.bag.frost_oil, 1)
  -- A finished run put back into db.run (an old SavedVariables copy) is dropped by init, not re-granted.
  db.run = run
  Game.init(db)
  T.eq(db.run, nil)
  T.eq(db.profile.bag.frost_oil, 1)

  -- Reload mid-run (the db goes through SavedVariables, then init): returned once at the end.
  db = runWith({ "frost_oil", "swiftness_potion" }, "elwynn")
  local reloaded = Game.init(Util.deepCopy(db))
  T.eq(reloaded.run.supplies, { { key = "frost_oil", used = false }, { key = "swiftness_potion", used = false } })
  T.eq(reloaded.profile.bag, {})
  Game.abandonRun(reloaded)
  T.eq(reloaded.profile.bag, { frost_oil = 1, swiftness_potion = 1 })
  T.eq(Game.abandonRun(reloaded), {})
  T.eq(reloaded.profile.bag, { frost_oil = 1, swiftness_potion = 1 })

  -- A corrupt run is abandoned by init and still hands its supplies back, once.
  db = runWith({ "frost_oil" }, "elwynn")
  db.run.board = "garbage"
  Game.init(db)
  T.eq(db.run, nil)
  T.eq(db.lastResult.corrupt, true)
  T.eq(db.profile.bag.frost_oil, 1)
  Game.init(db)
  T.eq(db.profile.bag.frost_oil, 1)
end)

------------------------------------------------------------------------ save v3 -> v4

T.test("v3 -> v4: a v3 save mid-Deadmines (Rhahk'Zor spawned) keeps its run, gains bag/loadout/supplies, plays on", function()
  local db = newDb("peon")
  db.profile.gold = 321
  Game.startRun(db, "deadmines", 77)
  winFloor(db)
  winFloor(db)
  T.eq(db.run.floor, 3)
  -- As the v3 build saved it: Rhahk'Zor with his old thresholds, no supplies, no cause counters.
  local boss
  for _, e in ipairs(db.run.enemies) do if e.key == "rhahkzor" then boss = e end end
  T.ok(boss, "Rhahk'Zor is on floor 3")
  boss.thresholds = { { below = 0.5, enrage = true } }
  db.run.supplies = nil
  db.run.stats = { damage = {} }
  db.version = 3
  db.profile.bag, db.profile.loadout, db.profile.lastSpend = nil, nil, nil
  local saved = Util.deepCopy(db)

  local m = Game.init(Util.deepCopy(saved))
  T.eq(m.version, Save.CURRENT)
  T.ok(Save.CURRENT >= 4)
  T.eq(m.profile.bag, {})
  T.eq(m.profile.loadout, {})
  T.eq(m.profile.gold, 321)
  T.ok(m.run, "the run survives")
  T.eq(m.run.supplies, {})
  T.eq(m.run.floor, 3)
  T.eq(m.run.id, saved.run.id)
  T.eq(m.run.enemies, saved.run.enemies, "spawned enemies keep their saved pattern and thresholds")
  -- It plays to the end, and the finish (cause, medals, supplies) works without the new counters.
  local events = Game.submitMove(m, idlePath(m.run.board))
  T.ok(#events > 0)
  m.run.hp = 1
  for _, e in ipairs(m.run.enemies) do
    if not e.dead then e.cd = 1; e.intent = { key = "slash", action = "attack", text = "Slash", amount = 9999, hits = 1 } end
  end
  Game.submitMove(m, idlePath(m.run.board))
  T.eq(m.lastResult.result, "defeat")
  T.eq(m.lastResult.supplies, { used = {}, returned = {} })
  T.ok(m.lastResult.recap.cause, "a cause")

  -- A v3 save with a malformed bag or loadout from a newer build is cleaned, not wiped.
  local odd = Util.deepCopy(saved)
  odd.run = nil
  odd.profile.bag = { frost_oil = "3", junk = -1, [5] = 2, future = 2.7 }
  odd.profile.loadout = { "frost_oil", 7, "future", "x", "y" }
  local o = Game.init(odd)
  T.eq(o.profile.bag, { frost_oil = 3, future = 2 })
  T.eq(o.profile.loadout, { "frost_oil", "future" })
end)

------------------------------------------------------------------------ defeat cause

-- A Westfall run whose only living enemy is a dummy with `opts`: hp, status, a bite of `atk` every
-- `cd` turns. The team's HP starts at opts.hp (default max).
local function staged(opts)
  local db = newDb("murloc")
  Game.startRun(db, "westfall", opts.seed or 3)
  local run = db.run
  for i, e in ipairs(run.enemies) do
    if i == 1 then
      e.hp, e.maxHp, e.def, e.thresholds, e.recruit = 1000000, 1000000, 0, nil, nil
      e.status = opts.status or {}
      e.pattern, e.step, e.cdMax = { "bite" }, 1, opts.cd or 1
      e.atk = opts.atk
      e.intent = { key = "bite", action = "attack", text = "Bite", amount = opts.atk, hits = 1 }
      e.cd = opts.cd or 1
    else
      e.dead, e.hp, e.intent = true, 0, nil
    end
  end
  run.hp = opts.hp or run.maxHp
  return db
end

local function playUntilDefeat(db, scripted)
  local guard = 0
  while db.run and guard < 40 do
    guard = guard + 1
    if scripted then
      db.run.board = Board.fromRows(TUTORIAL_BOARD)
      Game.submitMove(db, TUTORIAL_PATH)
    else
      Game.submitMove(db, idlePath(db.run.board))
    end
  end
  return db.lastResult
end

T.test("defeat cause: comboShield when a shielded enemy blocked hits on 2+ turns", function()
  local db = newDb("murloc")
  Game.startRun(db, "westfall", 3)
  local maxHp = db.run.maxHp
  db = staged({ atk = maxHp * 10, cd = 2, status = { comboShield = { combos = 9, turns = 9 } } })
  local rw = playUntilDefeat(db, true)
  T.eq(rw.result, "defeat")
  T.eq(rw.turns, 2)
  T.eq(rw.recap.cause, "comboShield", "precedes bigHit (the last hit was 100%)")
  T.eq(rw.recap.causeInfo.turns, 2)
  T.eq(rw.recap.causeInfo.combos, 9)
  T.eq(rw.recap.causeInfo.key, rw.recap.causeInfo.key and db.lastResult.recap.causeInfo.key)
  T.ok(type(rw.recap.causeInfo.enemy) == "string")
  -- One blocked turn is not enough.
  db = staged({ atk = 1000000, cd = 1, status = { comboShield = { combos = 9, turns = 9 } } })
  rw = playUntilDefeat(db, true)
  T.eq(rw.turns, 1)
  T.eq(rw.recap.cause, "bigHit")
end)

T.test("defeat cause: absorb, bigHit, poison and attrition", function()
  -- absorb: Frost attacks feed the enemy, then a lethal hit.
  local db = staged({ atk = 1000000, cd = 1, status = { absorb = { attr = "frost", turns = 9 } } })
  db.run.enemies[1].hp = 500000
  local rw = playUntilDefeat(db, true)
  T.eq(rw.recap.cause, "absorb")
  T.eq(rw.recap.causeInfo.attr, "frost")
  T.ok(rw.recap.causeInfo.amount > 0)
  T.ok(rw.recap.totalDamage == nil or rw.recap.totalDamage >= 0)

  -- bigHit: one hit of 45% of max HP.
  db = staged({ atk = 1, cd = 1 })
  local maxHp = db.run.maxHp
  db = staged({ atk = math.floor(maxHp * 0.45), cd = 1, hp = math.floor(maxHp * 0.3) })
  rw = playUntilDefeat(db)
  T.eq(rw.recap.cause, "bigHit")
  T.near(rw.recap.causeInfo.pct, math.floor(maxHp * 0.45) / maxHp, 1e-9)
  T.eq(rw.recap.causeInfo.text, "Bite")

  -- poison: 10% a turn, worn down by small hits.
  db = staged({ atk = math.floor(maxHp * 0.05), cd = 1 })
  db.run.status.poison = { dmg = math.floor(maxHp * 0.1), turns = 50 }
  rw = playUntilDefeat(db)
  T.eq(rw.recap.cause, "poison")
  T.ok(rw.recap.causeInfo.amount >= maxHp * 0.15)
  T.ok(rw.recap.causeInfo.ticks >= 2)

  -- A little poison (< 15% of max HP) is not the cause.
  db = staged({ atk = math.floor(maxHp * 0.2), cd = 1 })
  db.run.status.poison = { dmg = math.floor(maxHp * 0.03), turns = 2 }
  rw = playUntilDefeat(db)
  T.eq(rw.recap.cause, "attrition")

  -- attrition: many small hits.
  db = staged({ atk = math.floor(maxHp * 0.12), cd = 1 })
  rw = playUntilDefeat(db)
  T.eq(rw.recap.cause, "attrition")
  T.eq(rw.recap.causeInfo, {})

  -- No cause on a victory or an abandon.
  db = staged({ atk = 1, cd = 5 })
  Game.abandonRun(db)
  T.eq(db.lastResult.recap.cause, nil)
end)

T.test("defeat cause: counters belong to the floor the team fell on (enemy indices repeat)", function()
  local db = newDb("murloc")
  Game.startRun(db, "westfall", 21)
  local run = db.run
  local maxHp = run.maxHp
  -- Floor 1: enemy 1 blocks two turns, but the floor is won.
  local e = run.enemies[1]
  e.hp, e.maxHp, e.status, e.cd, e.thresholds = 1000000, 1000000, { comboShield = { combos = 9, turns = 2 } }, 9, nil
  for i = 2, #run.enemies do run.enemies[i].cd = 9 end
  for _ = 1, 2 do
    run.board = Board.fromRows(TUTORIAL_BOARD)
    Game.submitMove(db, TUTORIAL_PATH)
  end
  T.eq(run.stats.fc.blocked[1].turns, 2)
  winFloor(db)
  T.eq(db.run.floor, 2)
  T.eq(db.run.stats.fc.floor, 2)
  -- Floor 2: worn down by small hits.
  for i, en in ipairs(db.run.enemies) do
    en.hp, en.maxHp, en.def, en.thresholds, en.status = 1000000, 1000000, 0, nil, {}
    en.pattern, en.step, en.cd, en.cdMax, en.atk = { "bite" }, 1, 1, 1, math.floor(maxHp * 0.05)
    en.intent = { key = "bite", action = "attack", text = "Bite", amount = en.atk, hits = 1 }
    if i > 1 then en.dead, en.intent = true, nil end
  end
  local rw = playUntilDefeat(db)
  T.eq(rw.recap.cause, "attrition")
end)

------------------------------------------------------------------------ missed medals

local function names(keys)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = ns.Creatures[k].name end
  return out
end

T.test("medalsMissed: Swift need 7 got 13; Restricted names the offending members; Cleared after a defeat", function()
  local db = newDb("kobold")
  local rw = winRun(db, "elwynn", 4, { turn = 12 })
  T.eq(rw.result, "victory")
  T.eq(rw.turns, 13)
  local missed = rw.medalsMissed
  T.eq(#missed, 2)
  T.eq(missed[1].id, "swift")
  T.eq(missed[1].need, 7)
  T.eq(missed[1].got, 13)
  T.eq(missed[1].met, false)
  T.eq(missed[1].name, "Swift")
  T.eq(missed[1].desc, "Win in 7 turns or fewer")
  T.eq(missed[2].id, "restricted")
  T.eq(missed[2].need, ns.Dungeons.elwynn.medals.restricted.text)
  T.eq(missed[2].got, names({ "kobold_geomancer", "kobold_vermin", "kobold_laborer" }))
  T.eq(missed[2].met, false)
  -- The same team wins Swift next time: only Restricted is still missing.
  rw = winRun(db, "elwynn", 5, { turn = 3 })
  T.eq(#rw.medalsMissed, 1)
  T.eq(rw.medalsMissed[1].id, "restricted")

  -- A defeat lists every medal still missing, Cleared included; met says what this run managed.
  db = newDb("murloc")
  Game.startRun(db, "elwynn", 6)
  db.run.hp = 1
  for _, e in ipairs(db.run.enemies) do e.cd = 1; e.intent = { key = "bite", action = "attack", text = "Bite", amount = 50, hits = 1 } end
  Game.submitMove(db, idlePath(db.run.board))
  missed = db.lastResult.medalsMissed
  T.eq(#missed, 3)
  T.eq(missed[1].id, "cleared")
  T.eq(missed[1].need, nil)
  T.eq(missed[2].got, 1)
  T.eq(missed[2].met, true)
  T.eq(missed[3].got, {})
  T.eq(missed[3].met, true, "the Murloc team has no Fire")

  -- Every medal earned: nothing missed.
  db = newDb("murloc")
  winRun(db, "elwynn", 7, { turn = 1 })
  T.eq(db.lastResult.medalsMissed, {})
end)

T.test("restriction offenders agree with the rules for every starter and the helper", function()
  for _, st in ipairs(ns.Starters.order) do
    local db = newDb(st)
    local team = ns.Run.teamMembers(db.profile)
    for rule, f in pairs(P.RESTRICTIONS) do
      local off = P.restrictionOffenders(rule, team)
      T.eq(#off == 0, f(team), st .. " " .. rule)
    end
  end
  T.eq(P.restrictionOffenders("nope", {}), nil)
  -- oneFamily: members whose family differs from the leader's.
  local team = { { key = "timber_wolf", family = "beast" }, { key = "hogger", family = "gnoll" },
    { key = "young_forest_bear", family = "beast" } }
  local off = P.restrictionOffenders("oneFamily", team)
  T.eq(#off, 1)
  T.eq(off[1].key, "hogger")
end)

------------------------------------------------------------------------ next goal

T.test("nextGoal (#81): frontier > team evolve > medal > contract > none, and gold is never a goal by itself", function()
  local db = Game.init(nil)
  T.eq(Game.nextGoal(db), { kind = "none", text = "", source = "none" })
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  local p = db.profile
  local g = Game.nextGoal(db)
  T.eq(g.kind, "dungeon")
  T.eq(g.target, "elwynn")
  T.eq(g.unlocks, "westfall")
  T.eq(g.text, "Clear Elwynn Forest to open Westfall.")

  -- #81: no gold nag. The old line asked for 300 gold to be spent; now gold is spent through Train when the team is
  -- under the frontier's level (Elwynn asks for level 1 here, so nothing to train for).
  p.gold = 5000
  T.eq(Game.nextGoal(db).kind, "dungeon")
  p.gold = 0

  -- Medal: every dungeon unlocked, its stages cleared, and the last main stage won.
  for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 0 } end
  p.dungeons.blackrock_depths.clears = 1 -- #86: the end of the chain has its own first-clear goal (#91, #92: Blackrock Depths now).
  T.openStages(p)
  for _, e in pairs(p.collection) do e.level = P.levelCap(e) end
  g = Game.nextGoal(db)
  T.eq(g.kind, "medal")
  T.eq(g.target, "elwynn")
  T.eq(g.medal, "cleared")
  p.medals.elwynn = { cleared = true, swift = true }
  g = Game.nextGoal(db)
  T.eq(g.medal, "restricted")
  T.eq(g.text, "Elwynn Forest medal Restricted: " .. ns.Dungeons.elwynn.medals.restricted.text .. ".")

  -- A team evolution ready now comes before the medals.
  local leader = p.collection[1]
  leader.level = P.evolveLevel(leader.key)
  p.items.foe_reaper_core = 1
  p.gold = 5000
  g = Game.nextGoal(db)
  T.eq(g.kind, "evolve")
  T.eq(g.source, "prepare", "Shadowfang is unplayed and the leader not evolved: the evolution prepares for it")
  T.eq(g.target, 1)
  T.eq(g.key, "murloc_tidehunter")
  T.eq(g.text, "Murloc Tidehunter can evolve! Open Team to evolve it.")
  p.items.foe_reaper_core = nil
  p.gold = 0

  -- Contract once every medal is earned (contracts unlocked by a Westfall clear).
  for _, k in ipairs(ns.DungeonOrder) do p.medals[k] = { cleared = true, swift = true, restricted = true } end
  g = Game.nextGoal(db)
  T.eq(g.kind, "none", "contracts still locked")
  T.ok(g.text:find("^Collection: %d+ / %d+ creatures%.$"), g.text)
  p.dungeons.westfall.clears = 1
  g = Game.nextGoal(db)
  T.eq(g.kind, "contract")
  T.eq(g.contract, nil)
  T.eq(g.target, nil)
  T.eq(Game.setContract(db, "black_whelp"), true)
  g = Game.nextGoal(db)
  T.eq(g.contract, "black_whelp")
  T.eq(g.text, "Contract: Black Whelp: 0 / 3 victories.")
end)

------------------------------------------------------------------------ contract drops, leader affinity

T.test("contractOptions: drops lists each dungeon a creature drops in, base chance without pity", function()
  local db = newDb("murloc")
  local byKey = {}
  for _, o in ipairs(Game.contractOptions(db)) do byKey[o.key] = o end
  T.eq(byKey.timber_wolf.drops, { { dungeon = "elwynn", chance = 0.15 } })
  T.eq(byKey.orc_peon.drops, {}, "starter-only creatures never drop")
  T.eq(byKey.hogger.drops, { { dungeon = "elwynn", chance = 1 } }, "the boss before the first clear")
  T.eq(byKey.riverpaw_brute.drops, { { dungeon = "elwynn", chance = 0.12 }, { dungeon = "westfall", chance = 0.15 } })
  T.eq(byKey.defias_bandit.drops, { { dungeon = "westfall", chance = 0.2 }, { dungeon = "deadmines", chance = 0.12 } },
    "the Westfall elite's chance beats the Trapper's")
  db.profile.dungeons.elwynn.clears = 1
  db.profile.pity.timber_wolf = 4
  byKey = {}
  for _, o in ipairs(Game.contractOptions(db)) do byKey[o.key] = o end
  T.eq(byKey.hogger.drops, { { dungeon = "elwynn", chance = ns.BOSS_REPEAT_DROP } })
  T.eq(byKey.timber_wolf.drops[1].chance, 0.15, "no pity")
end)

T.test("leaderAffinity names the families and attributes a leader skill favours", function()
  local D = ns.Describe
  T.eq(D.leaderAffinity("pack_hunter"), { "Beasts", "Gnolls" })
  T.eq(D.leaderAffinity("big_bad_hogger"), { "Gnolls", "Beasts" })
  T.eq(D.leaderAffinity("elemental_fury"), { "Elementals" })
  T.eq(D.leaderAffinity("rising_tide"), { "Frost" })
  T.eq(D.leaderAffinity("torch_the_fields"), { "Fire", "Shadow" })
  T.eq(D.leaderAffinity("restless_dead"), { "Undead" })
  T.eq(D.leaderAffinity("dragons_hunger"), {}, "bigMatch's attr is the combo, not a filter")
  T.eq(D.leaderAffinity("slow_and_steady"), { "Nature" })
  T.eq(D.leaderAffinity("nope"), {})
  for key in pairs(ns.Leaders) do
    for _, name in ipairs(D.leaderAffinity(key)) do
      T.ok(type(name) == "string" and name ~= "" and not name:find("nil"), key)
    end
  end
end)

------------------------------------------------------------------------ elite and shield phase

T.test("Westfall floor 4: the elite spawns first with a telegraphed 3-combo Smoke Bomb", function()
  for seed = 1, 12 do
    local db = newDb("peon")
    Game.startRun(db, "westfall", seed)
    for _ = 1, 3 do winFloor(db) end
    local run = db.run
    T.eq(run.floor, 4)
    local e = run.enemies[1]
    T.eq(e.key, "defias_watchman")
    T.eq(e.elite, true)
    T.eq(#run.enemies, 2)
    T.eq(e.intent.action, "comboShield")
    T.eq(e.intent.combos, 3)
    T.eq(e.cd, 1)
    if seed == 1 then
      -- It lands after the next move and lasts two moves.
      Game.submitMove(db, idlePath(run.board))
      T.eq(e.status.comboShield, { combos = 3, turns = 2 })
      run.board = Board.fromRows(TUTORIAL_BOARD)
      local blocked = 0
      for _, ev in ipairs(Game.submitMove(db, TUTORIAL_PATH)) do
        if ev.type == "attack" then
          for _, t in ipairs(ev.targets) do if t.enemy == 1 and t.nullified then blocked = blocked + 1 end end
        end
      end
      T.eq(blocked, 0, "3 combos get through a 3-combo shield")
    end
  end
  T.eq(ns.Describe.dungeonDrops("westfall")[1] ~= nil, true)
end)

T.test("Rhahk'Zor opens behind Ogre Wall: a preemptive 3-combo shield, so burst teams meet the lesson", function()
  local db = newDb("murloc")
  Game.startRun(db, "deadmines", 9)
  winFloor(db)
  local events = winFloor(db)
  local run = db.run
  local bi
  for i, e in ipairs(run.enemies) do if e.key == "rhahkzor" then bi = i end end
  local boss = run.enemies[bi]
  T.ok(boss and boss.status.comboShield, "he spawns shielded")
  T.eq(boss.status.comboShield.combos, 3)
  local seen = false
  for _, ev in ipairs(events or {}) do
    if ev.type == "enemyAction" and ev.enemy == bi and ev.preemptive and ev.status and ev.status.comboShield then seen = true end
  end
  T.ok(seen or events == nil, "the spawn shield is announced as a preemptive action")
  T.ok(boss.intent and boss.intent.key ~= "ogre_wall", "his real first intent is untouched")
end)

T.test("Rhahk'Zor: below 60% HP the next intent is Ogre Wall (3-combo shield), then he enrages at 50%", function()
  local db = newDb("murloc")
  Game.startRun(db, "deadmines", 9)
  winFloor(db)
  winFloor(db)
  local run = db.run
  local bi
  for i, e in ipairs(run.enemies) do if e.key == "rhahkzor" then bi = i end end
  local boss = run.enemies[bi]
  boss.hp = math.floor(boss.maxHp * 0.6) - 1
  local events = {}
  ns.Combat.checkThresholds(run, events)
  ns.Combat.refreshDirty(run, RNG.new(1), events)
  T.eq(events[1], { type = "enemyStatus", enemy = bi, status = "threshold", action = "ogre_wall" })
  T.eq(boss.intent.key, "ogre_wall")
  T.eq(boss.intent.action, "comboShield")
  T.eq(boss.intent.combos, 3)
  T.eq(ns.Describe.intent(boss.intent), "Ogre Wall: immune below 3 combos, 2 turns")
  boss.hp = math.floor(boss.maxHp * 0.5) - 1
  events = {}
  ns.Combat.checkThresholds(run, events)
  T.eq(events[1].status, "enraged")
end)

------------------------------------------------------------------------ tutorial

local function tutorialDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter); T.openStages(db.profile)
  return db
end

T.test("tutorial: every squad survives the scripted move on floor 1, gets hit on move 2, sees hints 2 and 3", function()
  local hints = #ns.Dungeons.elwynn.tutorial.hints
  T.eq(hints, 3)
  for _, st in ipairs(ns.Starters.order) do
    for seed = 1, 25 do
      local db = tutorialDb(st)
      local run = Game.startRun(db, "elwynn", seed * 104729)
      T.ok(run.tutorial, st)
      T.eq(#run.enemies, 2)
      T.eq(run.enemies[2].cd, 2, "the right enemy hits on move 2")
      T.ok(run.enemies[1].cd >= 4, "the left one waits")
      local events = Game.submitMove(db, TUTORIAL_PATH)
      T.ok(ofType(events, "comboTotal")[1].combos >= 3)
      T.ok(db.run and db.run.floor == 1, st .. " seed " .. seed .. ": the scripted move does not clear floor 1")
      T.eq(db.run.tutorial.step, 2)
      -- Move 2: whatever the player does, the right enemy hits once (small), and the floor stands.
      local hp = db.run.hp
      events = Game.submitMove(db, idlePath(db.run.board))
      local acts = ofType(events, "enemyAction")
      T.eq(#acts, 1)
      T.eq(acts[1].enemy, 2)
      T.ok(hp - db.run.hp <= db.run.maxHp * 0.12, st .. ": a small hit (" .. (hp - db.run.hp) .. ")")
      T.ok(hp - db.run.hp > 0)
      T.eq(db.run.floor, 1)
      T.eq(db.run.tutorial.step, 3, "hint 3 shows before move 3")
      Game.submitMove(db, idlePath(db.run.board))
      T.eq(db.run.tutorial, nil, "the tutorial ends after its last hint")
    end
  end
end)

T.test("tutorial: move 1 never teaches RESIST: no attack of the scripted move is weak on the default target", function()
  for _, st in ipairs(ns.Starters.order) do
    for seed = 1, 10 do
      local db = tutorialDb(st)
      local run = Game.startRun(db, "elwynn", seed * 7919)
      local lead = run.team[1]
      local events = Game.submitMove(db, TUTORIAL_PATH)
      local seen, leaderSeen = 0, 0
      for _, ev in ipairs(ofType(events, "attack")) do
        for _, t in ipairs(ev.targets) do
          seen = seen + 1
          T.ok(t.mult ~= "weak", st .. " seed " .. seed .. ": slot " .. ev.slot .. " " .. ev.attr .. " reads RESIST")
          if ev.slot == 1 and not ev.sub then leaderSeen = leaderSeen + 1 end
        end
      end
      T.ok(seen >= 1, st .. ": something hits on move 1")
      -- A leader whose main attribute is on the scripted board hits an enemy it is strong against.
      if lead.attr == "frost" or lead.attr == "fire" then
        T.ok(leaderSeen >= 1, st .. ": the leader hits on move 1")
      end
    end
  end
end)

T.test("tutorial: a strong move 2 cannot clear the floor before the hit lands (endure)", function()
  for _, st in ipairs(ns.Starters.order) do
    local db = tutorialDb(st)
    Game.startRun(db, "elwynn", 99)
    Game.submitMove(db, TUTORIAL_PATH)
    local run = db.run
    run.board = Board.fromRows(TUTORIAL_BOARD)
    for _, e in ipairs(run.enemies) do e.hp = math.min(e.hp, 2) end
    local events = Game.submitMove(db, TUTORIAL_PATH)
    T.eq(db.run and db.run.floor, 1, st)
    T.eq(run.enemies[1].dead, true)
    T.eq(run.enemies[2].hp, 1)
    T.eq(#ofType(events, "enemyAction"), 1)
    local endured = false
    for _, ev in ipairs(ofType(events, "attack")) do
      for _, t in ipairs(ev.targets) do if t.endured then endured = true end end
    end
    T.ok(endured, "the capped hit is flagged")
    -- Move 3: anything that hits finishes it.
    run.board = Board.fromRows(TUTORIAL_BOARD)
    Game.submitMove(db, TUTORIAL_PATH)
    T.eq(db.run.floor, 2)
  end
end)

T.test("tutorial: idle play never brings any squad near death within eight moves", function()
  for _, st in ipairs(ns.Starters.order) do
    for seed = 1, 5 do
      local db = tutorialDb(st)
      Game.startRun(db, "elwynn", seed)
      for _ = 1, 8 do Game.submitMove(db, idlePath(db.run.board)) end
      T.ok(db.run and db.run.floor == 1)
      T.ok(db.run.hp >= db.run.maxHp * 0.35, st .. ": " .. db.run.hp .. " / " .. db.run.maxHp)
    end
  end
end)

T.test("the next goal, medal and supply texts render cleanly", function()
  local texts = {}
  for _, key in ipairs(ns.SupplyOrder) do
    texts[#texts + 1] = ns.Supplies[key].desc
    texts[#texts + 1] = ns.Describe.supply(key)
  end
  local db = newDb("peon")
  db.profile.gold = 1234
  texts[#texts + 1] = Game.nextGoal(db).text
  for _, d in ipairs(ns.DungeonOrder) do
    for _, m in ipairs(Game.dungeonMedals(db, d)) do texts[#texts + 1] = m.desc end
  end
  for _, s in ipairs(texts) do
    T.ok(type(s) == "string" and s ~= "" and not s:find("nil"), s)
    T.ok(not s:find("%d%.0[^%d]") and not s:find("%d%.0$"), "no 5.3-style floats: " .. s)
  end
end)

T.test("a loadout entry whose stock ran out doesn't block editing the other slot", function()
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.gold = 1000
  local keys = {}
  for _, k in ipairs(ns.SupplyOrder) do keys[#keys + 1] = k end
  T.ok(ns.Game.buySupply(db, keys[1], 1))
  T.ok(ns.Game.buySupply(db, keys[2], 1))
  T.ok(ns.Game.setLoadout(db, { keys[1], keys[2] }))
  db.profile.bag[keys[1]] = 0 -- used up
  T.ok(ns.Game.buySupply(db, keys[3], 1))
  T.ok(ns.Game.setLoadout(db, { keys[1], keys[3] }), "kept entry stays allowed")
  local ok, why = ns.Game.setLoadout(db, { keys[1], keys[1] })
  T.eq(ok, false); T.eq(why, "notOwned")
  T.ok(ns.Game.setLoadout(db, { keys[3] }))
end)
