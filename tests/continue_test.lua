local T, ns = ...
-- Continue after a defeat (Game.continueRun, Game.giveUp): the downed state and when it is offered, what
-- a continue restores and what it leaves, the per-run limit, reloads, and what a continued run can earn.
local Game, Economy, Board, Combat, Run, Util, Describe = ns.Game, ns.Economy, ns.Board, ns.Combat, ns.Run, ns.Util, ns.Describe

local NOW = 1795017600
local OFFER = { offerContinue = true }
local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path

local function newDb(candles, starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "kobold"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }
    db.profile.dungeons[k].unlocked = true
  end
  if (candles or 0) > 0 then Economy.grant(db, "gift", "test", candles, NOW) end
  return db
end

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

-- A 1-swap path that makes no match on the current board.
local function idlePath(board)
  for i = 1, 29 do
    local j = i + 1
    if Board.adjacent(board, i, j) and board.cells[i] ~= board.cells[j] then
      local b = Board.copy(board)
      Board.applyPath(b, { i, j })
      if #Board.findCombos(b) == 0 then return { i, j } end
    end
  end
  return { 1, 2 }
end

-- Plays a move that kills the team: 1 HP left and every enemy about to hit hard.
local function lethalMove(db, opts)
  local run = db.run
  run.hp = 1
  run.status.shield = nil
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      e.cd = 1
      e.intent = { key = "bite", action = "attack", text = "Bite", amount = 99999, hits = 1 }
    end
  end
  return Game.submitMove(db, idlePath(run.board), NOW, opts)
end

-- Makes the next move kill the current floor.
local function readyFloor(db)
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
end

local function winFrom(db, now)
  while db.run do readyFloor(db); Game.submitMove(db, TUTORIAL_PATH, now, OFFER) end
  return db.lastResult
end

-- An enemy action applied to the team right now (as tests/team_effects_test.lua does).
local function act(run, key, slots)
  local e = run.enemies[1]
  e.override = key
  e.intent = Combat.makeIntent(run, e, ns.RNG.new(42))
  if slots then e.intent.slots = slots end
  if e.intent.turns then e.intent.turns = 3 end
  Combat.enemyAct(run, 1, ns.RNG.new(7), {})
end

------------------------------------------------------------------------ the offer

T.test("without the option a lethal move ends the run as it always did, Candles or not", function()
  local db = newDb(50)
  Game.startRun(db, "elwynn", 5)
  local events = lethalMove(db)
  T.eq(db.run, nil)
  T.eq(db.lastResult.result, "defeat")
  T.eq(#ofType(events, "defeat"), 1); T.eq(#ofType(events, "downed"), 0)
  T.eq(Economy.balance(db), 50)
  T.eq(db.lastResult.continues, nil)
end)

T.test("with the option and the Candles for it, the run waits downed on its floor", function()
  local db = newDb(5)
  Game.startRun(db, "deadmines", 6)
  local floor, turn = db.run.floor, db.run.turn
  local events = lethalMove(db, OFFER)
  local run = db.run
  T.ok(run ~= nil, "the run is still there")
  T.eq(db.lastResult, nil)
  T.eq(run.downed, true); T.eq(run.hp, 0); T.eq(run.floor, floor); T.eq(run.turn, turn + 1)
  T.eq(#ofType(events, "defeat"), 0)
  local d = events[#events]
  T.eq(d.type, "downed"); T.eq(d.price, 2); T.eq(d.balance, 5); T.eq(d.used, 0); T.eq(d.left, 2)
  T.eq(Game.continueInfo(db), { price = 2, balance = 5, affordable = true, used = 0, max = 2, left = 2, downed = true,
    underleveled = true })
  T.eq(Economy.PRICE.continue, 2); T.eq(Game.MAX_CONTINUES, 2)
  -- Nothing can be played while downed, and a refusal changes nothing.
  local snap = Util.deepCopy(db)
  T.eq({ Game.submitMove(db, idlePath(run.board), NOW, OFFER) }, { {}, "downed" })
  T.eq({ Game.useActive(db, 1, NOW) }, { false, "downed" })
  T.eq({ Game.useSupply(db, 1, NOW) }, { false, "downed" })
  T.eq(db, snap)
  T.eq(Economy.balance(db), 5, "nothing is spent until the player accepts")
end)

T.test("no offer without the Candles: the defeat is final at once", function()
  local db = newDb(1)
  Game.startRun(db, "elwynn", 7)
  local events = lethalMove(db, OFFER)
  T.eq(db.run, nil)
  T.eq(db.lastResult.result, "defeat")
  T.eq(#ofType(events, "defeat"), 1)
  T.eq(Economy.balance(db), 1)
  -- And none at all without Candles ever earned (no economy table is made for asking).
  local db2 = newDb(0)
  Game.startRun(db2, "elwynn", 7)
  lethalMove(db2, OFFER)
  T.eq(db2.lastResult.result, "defeat")
  T.eq(db2.profile.economy, nil)
  T.eq(Game.continueInfo(db2), nil)
end)

------------------------------------------------------------------------ what a continue does

T.test("a continue costs 2 Candles and restores full HP on the same floor", function()
  local db = newDb(5)
  Game.startRun(db, "deadmines", 8)
  readyFloor(db); Game.submitMove(db, TUTORIAL_PATH, NOW, OFFER)   -- reach floor 2
  T.eq(db.run.floor, 2)
  lethalMove(db, OFFER)
  local run = db.run
  local board, turn, rng = Board.serialize(run.board), run.turn, run.rng
  local enemies = Util.deepCopy(run.enemies)
  local earned = Util.deepCopy(run.earned)
  local ok, events = Game.continueRun(db, NOW + 30)
  T.eq(ok, true)
  T.eq(events[1].type, "currencySpend"); T.eq(events[1].amount, 2); T.eq(events[1].reason, "Continue")
  local c = events[#events]
  T.eq(c.type, "continue"); T.eq(c.n, 1); T.eq(c.price, 2); T.eq(c.balance, 3)
  T.eq(c.hp, run.maxHp); T.eq(c.maxHp, run.maxHp); T.eq(c.cleared, {})
  T.eq(#c.team, #run.team)
  T.eq(Economy.balance(db), 3)
  T.eq(run.hp, run.maxHp); T.eq(run.downed, nil); T.eq(run.continues, 1)
  T.eq(run.floor, 2); T.eq(run.turn, turn); T.eq(run.rng, rng, "no random number is drawn")
  T.eq(Board.serialize(run.board), board); T.eq(run.enemies, enemies); T.eq(run.earned, earned)
  T.eq(Economy.summary(db, NOW + 30).log[1].detail, "Continue")
  -- The run plays on (the enemies are held back so this move is not another defeat).
  for _, e in ipairs(run.enemies) do e.cd = 5 end
  local more = Game.submitMove(db, idlePath(run.board), NOW, OFFER)
  T.ok(#more > 0)
  T.eq(Game.continueInfo(db).left, 1)
  T.eq({ Game.continueRun(db, NOW) }, { false, "notDowned" })
  T.eq({ Game.giveUp(db) }, { {}, "notDowned" })
end)

T.test("a continue clears binds and team debuffs and keeps the team's own buffs and the board", function()
  local db = newDb(10)
  Game.startRun(db, "elwynn", 9)
  local run = db.run
  local attrs = {}
  for i, m in ipairs(run.team) do attrs[i] = m.attr end
  act(run, "weaken_team"); act(run, "wither_team"); act(run, "shadow_team"); act(run, "skill_drain")
  run.team[2].bound = 3
  run.status.poison = { dmg = 5, turns = 3 }
  run.status.haste = { seconds = 1, turns = 2 }
  run.status.veil = { mult = 0.5, turns = 2 }
  for _, m in ipairs(run.team) do if m.active then m.cd = m.cdMax + 4 end end
  -- The team's own: a shield, a move bonus, an attack buff, banked combos and no-skyfall.
  run.status.moveBonus = { seconds = 2, turns = 5 }
  run.status.buffs = { { attr = "fire", atkMult = 1.5, turns = 5 } }
  run.status.bonusCombos = 2
  run.status.noSkyfall = { turns = 5 }
  -- The board's hazards.
  Board.flood(run.board, Board.bottomRows(run.board, 1), 5)
  T.ok(run.status.atkDown and run.status.rcvDown and run.team[1].attributeChange, "the debuffs are on")
  lethalMove(db, OFFER)
  T.eq(run.downed, true)
  local fx = Util.deepCopy(run.board.fx)
  local ok, events = Game.continueRun(db, NOW)
  T.eq(ok, true)
  local st = run.status
  T.eq(st.poison, nil); T.eq(st.haste, nil); T.eq(st.veil, nil); T.eq(st.atkDown, nil); T.eq(st.rcvDown, nil)
  for i, m in ipairs(run.team) do
    T.eq(m.bound or 0, 0); T.eq(m.attributeChange, nil); T.eq(m.attr, attrs[i])
    if m.active then T.ok(m.cd <= m.cdMax, "a delayed skill is back at its normal cooldown") end
  end
  local cleared = {}
  for _, k in ipairs(events[#events].cleared) do cleared[k] = true end
  T.eq(cleared, { bind = true, attributeChange = true, skillDelay = true, poison = true, haste = true, veil = true,
    atkDown = true, rcvDown = true })
  T.ok(st.moveBonus and st.noSkyfall and #st.buffs == 1 and st.bonusCombos == 2, "the team's own buffs stay")
  T.eq(run.board.fx, fx, "the water stays")
  T.eq(run.hp, run.maxHp)
  T.ok(Run.validate(run))
end)

T.test("a continue puts a swapped leader back first, and the damage tally follows", function()
  local db = newDb(10)
  Game.startRun(db, "elwynn", 10)
  local run = db.run
  local leader, maxHp = run.team[1].key, run.maxHp
  run.stats = { damage = { 100, 20, 30, 40 }, bestHitSlot = 1 }
  act(run, "scramble_leader")
  local slot = run.status.leaderSwap.slot
  T.ok(run.team[1].key ~= leader and run.team[slot].key == leader, "the leader was swapped away")
  -- (the tally as the game would hold it after the swap)
  run.stats.damage[1], run.stats.damage[slot] = run.stats.damage[slot], run.stats.damage[1]
  run.stats.bestHitSlot = slot
  lethalMove(db, OFFER)
  local ok, events = Game.continueRun(db, NOW)
  T.eq(ok, true)
  local c = events[#events]
  T.eq(c.swapSlot, slot)
  T.eq(run.team[1].key, leader); T.eq(run.status.leaderSwap, nil)
  T.eq(c.team[1].key, leader)
  T.eq(run.maxHp, maxHp); T.eq(run.hp, maxHp)
  T.eq(run.stats.damage[1], 100, "the leader's damage is the leader's again")
  T.eq(run.stats.bestHitSlot, 1)
  local cleared = {}
  for _, k in ipairs(c.cleared) do cleared[k] = true end
  T.ok(cleared.leaderSwap)
end)

------------------------------------------------------------------------ limits and refusals

T.test("two continues in a run; the third defeat is final", function()
  local db = newDb(20)
  Game.startRun(db, "elwynn", 11)
  for n = 1, 2 do
    lethalMove(db, OFFER)
    T.eq(db.run.downed, true)
    T.eq(Game.continueInfo(db).left, 3 - n)
    T.eq((Game.continueRun(db, NOW)), true)
    T.eq(db.run.continues, n)
  end
  T.eq(Economy.balance(db), 16)
  T.eq(Game.continueInfo(db).left, 0)
  local events = lethalMove(db, OFFER)
  T.eq(db.run, nil)
  T.eq(#ofType(events, "defeat"), 1)
  T.eq(db.lastResult.result, "defeat"); T.eq(db.lastResult.continues, 2)
  T.eq(Economy.balance(db), 16)
end)

T.test("continue refusals change nothing", function()
  local db = newDb(5)
  T.eq({ Game.continueRun(db, NOW) }, { false, "noRun" })
  T.eq({ Game.giveUp(db) }, { {}, "noRun" })
  Game.startRun(db, "elwynn", 12)
  T.eq({ Game.continueRun(db, NOW) }, { false, "notDowned" })
  lethalMove(db, OFFER)
  -- The Candles went elsewhere while the offer was up.
  Economy.spend(db, 4, "Recruit draw", NOW)
  local snap = Util.deepCopy(db)
  T.eq({ Game.continueRun(db, NOW) }, { false, "funds" })
  T.eq(db, snap)
  T.eq(db.run.downed, true)
  -- A run that somehow holds more continues than allowed cannot buy another.
  Economy.grant(db, "gift", "more", 10, NOW)
  db.run.continues = 2
  snap = Util.deepCopy(db)
  T.eq({ Game.continueRun(db, NOW) }, { false, "noContinues" })
  T.eq(db, snap)
end)

T.test("giving up, or abandoning a downed run, is the same defeat as before", function()
  local function play(how)
    local db = newDb(5)
    Game.startRun(db, "deadmines", 13)
    readyFloor(db); Game.submitMove(db, TUTORIAL_PATH, NOW, OFFER)
    if how == "plain" then
      lethalMove(db)
    else
      lethalMove(db, OFFER)
      local events = how == "giveUp" and Game.giveUp(db) or Game.abandonRun(db)
      T.eq(#ofType(events, "defeat"), 1)
    end
    T.eq(db.run, nil)
    return db
  end
  local plain, gave, left = play("plain"), play("giveUp"), play("abandon")
  T.eq(gave.lastResult, plain.lastResult)
  T.eq(left.lastResult, plain.lastResult)
  T.eq(gave.profile, plain.profile)
  T.eq(plain.lastResult.result, "defeat")
  T.ok(plain.lastResult.xp > 0, "half the floor XP is kept")
  T.eq(Economy.balance(gave), 5)
end)

T.test("a downed run survives a reload and can still be continued or given up", function()
  local db = newDb(5)
  Game.startRun(db, "elwynn", 14)
  lethalMove(db, OFFER)
  local loaded = Game.init(Util.deepCopy(db))
  T.ok(loaded.run ~= nil, "the downed run is kept")
  T.eq(loaded.run.downed, true); T.eq(loaded.run.hp, 0)
  T.eq(loaded.lastResult, nil)
  T.eq((Game.continueRun(loaded, NOW)), true)
  T.eq(loaded.run.hp, loaded.run.maxHp)
  local again = Game.init(Util.deepCopy(loaded))
  T.eq(again.run.continues, 1)
  -- Damaged flags: downed with HP is just a run; 0 HP without the flag is not a run.
  local odd = Util.deepCopy(db)
  odd.run.hp = 40
  T.eq(Game.init(odd).run.downed, nil)
  local dead = Util.deepCopy(db)
  dead.run.downed = nil
  local g = Game.init(dead)
  T.eq(g.run, nil); T.eq(g.lastResult.result, "abandoned")
  local junk = Util.deepCopy(loaded)
  junk.run.continues = "many"
  T.eq(Game.init(junk).run.continues, nil)
end)

------------------------------------------------------------------------ what a continued run earns

T.test("a continued win keeps its rewards but not the Swift medal or the best-turns record", function()
  local db = newDb(5)
  Game.startRun(db, "elwynn", 15)
  lethalMove(db, OFFER)
  Game.continueRun(db, NOW)
  local rw = winFrom(db, NOW)
  T.eq(rw.result, "victory"); T.eq(rw.continues, 1)
  T.ok(rw.turns <= ns.Dungeons.elwynn.medals.swift.turns, "fast enough for Swift otherwise")
  local got = {}
  for _, m in ipairs(rw.medals) do got[m.id] = true end
  T.eq(got.cleared, true); T.eq(got.swift, nil)
  T.eq(db.profile.medals.elwynn.swift, nil)
  local missed
  for _, m in ipairs(rw.medalsMissed) do if m.id == "swift" then missed = m end end
  T.ok(missed, "Swift is listed as missed")
  T.eq(missed.met, false); T.eq(missed.continued, true)
  T.eq(rw.firstClear, true)
  T.eq(db.profile.dungeons.elwynn.clears, 1)
  T.eq(db.profile.dungeons.elwynn.best, nil, "a continued run sets no best")
  T.ok(rw.currency and rw.currency.total >= 3, "the first clear still pays its Candles")
  T.eq(ns.Progression.medalsMet("elwynn", { team = {}, turn = 1, continues = 1 })[2], nil)
  -- The same run without a continue earns Swift and sets the best.
  local db2 = newDb(5)
  Game.startRun(db2, "elwynn", 15)
  local rw2 = winFrom(db2, NOW)
  local got2 = {}
  for _, m in ipairs(rw2.medals) do got2[m.id] = true end
  T.eq(got2.swift, true); T.eq(rw2.continues, nil)
  T.eq(db2.profile.dungeons.elwynn.best, rw2.turns)
  -- A later clean win still can.
  Game.startRun(db, "elwynn", 16)
  local rw3 = winFrom(db, NOW)
  local got3 = {}
  for _, m in ipairs(rw3.medals) do got3[m.id] = true end
  T.eq(got3.swift, true)
  T.eq(db.profile.dungeons.elwynn.best, rw3.turns)
end)

T.test("Describe words the offer and how often a run continued", function()
  local o = Describe.continueOffer({ price = 2, balance = 7, left = 2, max = 2 })
  T.eq(o.what, "Stand up with full HP on this floor. Binds and debuffs are cleared.")
  T.eq(o.cost, "A continue costs 2 Candles. You have 7.")
  T.eq(o.swift, "A run you continue cannot earn the Swift medal.")
  T.eq(o.left, "You can continue 2 times in one run.")
  T.eq(Describe.continueOffer({ price = 1, balance = 1, left = 1, max = 2 }).left, "This is the last continue of this run.")
  T.eq(Describe.continueOffer({ price = 1, balance = 1, left = 1, max = 2 }).cost, "A continue costs 1 Candle. You have 1.")
  T.eq(Describe.times(1), "once"); T.eq(Describe.times(2), "twice"); T.eq(Describe.times(3), "3 times")
end)
