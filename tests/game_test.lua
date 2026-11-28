local T, ns = ...
-- The commit layer end to end: runs, floors, rewards, reloads, determinism, profile actions.
local Game, Board, RNG, Util = ns.Game, ns.Board, ns.RNG, ns.Util

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path -- lines up Fire, Frost and Holy

local function newDb(starter, opts)
  opts = opts or {}
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  -- These tests are about other systems: the squad plays with every awakening on (#54 locks a new one).
  T.awakenAll(db.profile)
  if not opts.tutorial then db.profile.tutorial.drag = true end
  return db
end

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

-- Makes the next move kill the current floor: one living enemy with 1 HP, a board with a
-- 3-combo drag. Every starter has a Fire, Frost or Holy attacker.
local function winFloor(db)
  local run = db.run
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first then
        e.hp, e.def, e.status, first = 1, 0, {}, false
        e.recruit = nil
      else
        e.dead, e.hp = true, 0
      end
    end
  end
  run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

-- A 1-swap path that creates no match on the current board (so no turn damage from us).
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

T.test("starter choice gives four creatures once, leader first", function()
  local db = Game.init(nil)
  local events = Game.chooseStarter(db, "kobold")
  T.eq(#events, 4)
  T.eq(events[1].key, "kobold_geomancer")
  T.eq(db.profile.starter, "kobold")
  T.eq(ns.Profile.teamUids(db.profile), { 1, 2, 3, 4 })
  local again, reason = Game.chooseStarter(db, "murloc")
  T.eq(#again, 0)
  T.eq(reason, "alreadyChosen")
  T.eq(db.profile.collection[1].key, "kobold_geomancer")
  local db2 = Game.init(nil)
  T.eq(select(2, Game.chooseStarter(db2, "dragons")), "unknownStarter")
end)

T.test("startRun builds a run with intents, partly charged actives and a team snapshot", function()
  local db = newDb("murloc")
  local run, events = Game.startRun(db, "elwynn", 1234)
  T.ok(run and db.run == run)
  T.eq(run.id, "r1")
  T.eq(events[1].type, "runStart")
  T.eq(ofType(events, "floorStart")[1].floor, 1)
  T.eq(#run.team, 4)
  -- The Murloc squad carries two Skill Boosts (Forager, Oracle): every active starts 2 turns more charged, never below 1.
  local boost = ns.Awaken.skillBoost(ns.Awaken.teamCounts(run.team))
  T.eq(boost, 2, "two Skill Boosts on the Murloc squad")
  for _, m in ipairs(run.team) do
    T.eq(m.cd, math.max(1, math.max(1, m.cdMax - 2) - boost), "starts charged: max(1, cd - 2), then Skill Boost")
  end
  for _, e in ipairs(run.enemies) do
    T.ok(e.intent and e.intent.text, "intent shown before the first move")
  end
  T.eq(run.hp, run.maxHp)
  T.eq(select(2, Game.startRun(db, "elwynn")), "runInProgress")
  T.eq(select(2, Game.startRun(newDb(), "deadmines")), "locked")
  -- the floorStart copy is not the live state
  ofType(events, "floorStart")[1].enemies[1].hp = -5
  T.ok(run.enemies[1].hp > 0)
end)

T.test("a path with zero swaps or an invalid path does not consume a turn", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 7)
  local before = Util.deepCopy(db.run)
  local events, reason = Game.submitMove(db, { 5 })
  T.eq(#events, 0)
  T.eq(reason, "noSwap")
  events, reason = Game.submitMove(db, { 5, 5, 5 })
  T.eq(reason, "noSwap")
  events, reason = Game.submitMove(db, { 1, 3 })
  T.eq(reason, "badPath")
  events, reason = Game.submitMove(db, { 1, 2, 99 })
  T.eq(reason, "badPath")
  T.eq(db.run, before, "nothing changed, no RNG drawn")
end)

T.test("a move resolves the board and emits events in turn order", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 99)
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  for _, e in ipairs(db.run.enemies) do e.hp, e.maxHp = 100000, 100000 end
  local events = Game.submitMove(db, TUTORIAL_PATH)
  T.eq(events[1].type, "board")
  T.eq(events[1].before, "HDLDII/FFFDIF/IIIFFI/INLFLL/FFLHNI")
  T.ok(#events[1].steps >= 1)
  T.eq(events[1].steps[1].combos[1].n, 1)
  T.eq(events[2].type, "comboTotal")
  T.ok(events[2].combos >= 3)
  local order = {}
  for _, ev in ipairs(events) do order[#order + 1] = ev.type end
  local text = table.concat(order, ",")
  T.ok(text:find("attack"), text)
  T.ok(text:find("cooldowns"), text)
  T.ok(text:find("attack") < text:find("cooldowns"), "attacks before statuses")
  T.ok(text:find("cooldowns") < text:find("countdown"), "statuses before countdowns")
  T.eq(db.run.turn, 1)
  for _, m in ipairs(db.run.team) do T.eq(m.cd, math.max(0, math.max(1, math.max(1, m.cdMax - 2) - 2) - 1)) end
end)

T.test("floors advance with new enemies; the last floor is the boss; victory claims rewards", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 4242)
  local floors = db.run.floors
  local hpBefore = db.run.hp
  for f = 1, floors - 1 do
    local events = winFloor(db)
    T.eq(ofType(events, "floorClear")[1].floor, f)
    local start = ofType(events, "floorStart")[1]
    T.eq(start.floor, f + 1)
    T.eq(db.run.floor, f + 1)
    for _, e in ipairs(db.run.enemies) do T.ok(not e.dead and e.intent) end
  end
  local bossFound = false
  for _, e in ipairs(db.run.enemies) do if e.key == "hogger" then bossFound = true end end
  T.ok(bossFound, "Hogger on the last floor")
  T.ok(db.run.hp <= hpBefore, "floors do not heal")
  local runId = db.run.id
  local team = Util.deepCopy(db.run.team)
  local events = winFloor(db)
  local v = ofType(events, "victory")[1]
  T.ok(v, "victory event")
  T.eq(db.run, nil)
  T.eq(db.lastResult.result, "victory")
  T.eq(db.lastResult.firstClear, true)
  local rw = ns.Dungeons.elwynn.rewards
  local xp = rw.floorXp * floors + rw.bossXp + rw.firstClearXp
  T.eq(v.rewards.xp, xp)
  local medalGold = 0
  for _, m in ipairs(v.rewards.medals) do medalGold = medalGold + m.gold end
  T.ok(medalGold > 0, "the first clear earns at least the Cleared medal")
  T.eq(db.profile.gold, rw.floorGold * floors + rw.bossGold + rw.firstClearGold + medalGold)
  T.ok(db.profile.claimed[runId])
  T.eq(db.profile.items.hogger_paw, 1)
  T.eq(db.profile.dungeons.elwynn.clears, 1)
  T.eq(db.profile.dungeons.westfall.unlocked, true)
  T.eq(db.lastResult.unlocked, "westfall")
  -- every team member got the XP
  for _, m in ipairs(team) do
    local e = db.profile.collection[m.uid]
    local total = e.xp
    for l = 1, e.level - 1 do total = total + ns.Progression.xpToNext(l) end
    T.eq(total, xp)
  end
  T.ok(#ofType(events, "levelUp") == 4)
end)

T.test("rewards are claimed exactly once, even across calls and reloads", function()
  local db = newDb("peon")
  Game.startRun(db, "elwynn", 11)
  for _ = 1, db.run.floors do winFloor(db) end
  T.eq(db.lastResult.result, "victory")
  local snapshot = Util.deepCopy(db.profile)
  -- calling Game functions again changes nothing
  T.eq(select(2, Game.submitMove(db, { 1, 2 })), "noRun")
  T.eq(select(2, Game.abandonRun(db)), "noRun")
  T.eq(select(2, Game.useActive(db, 1)), "noRun")
  Game.init(db)
  T.eq(db.profile, snapshot)
  -- a "reload": SavedVariables round trip, then init again
  local reloaded = Game.init(Util.deepCopy(db))
  T.eq(reloaded.profile, snapshot)
  T.eq(reloaded.lastResult.result, "victory")
  Game.ackResult(reloaded)
  T.eq(reloaded.lastResult, nil)
  -- a stale copy of the run (saved before the victory) whose id was already claimed is dropped
  local db2 = newDb("peon")
  Game.startRun(db2, "elwynn", 11)
  local stale = Util.deepCopy(db2)
  for _ = 1, db2.run.floors do winFloor(db2) end
  stale.profile = Util.deepCopy(db2.profile)
  local gold = stale.profile.gold
  Game.init(stale)
  T.eq(stale.run, nil)
  T.eq(stale.profile.gold, gold)
end)

T.test("defeat keeps half the floor XP, loses drops, ends the run", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 77)
  winFloor(db)
  local earnedXp = db.run.earned.xp
  T.eq(earnedXp, ns.Dungeons.elwynn.rewards.floorXp)
  table.insert(db.run.earned.drops, "timber_wolf")
  -- the team is at 1 HP and an enemy hits this turn
  db.run.hp = 1
  local e = db.run.enemies[1]
  e.cd = 1
  e.intent = { key = "bite", action = "attack", text = "Bite", amount = 50, hits = 1 }
  db.run.board = Board.fill(Board.new(6, 5), RNG.new(5))
  for _, en in ipairs(db.run.enemies) do en.hp, en.maxHp = 100000, 100000 end
  local events = Game.submitMove(db, idlePath(db.run.board))
  local d = ofType(events, "defeat")[1]
  T.ok(d, "defeat event")
  T.eq(d.rewards.result, "defeat")
  T.eq(d.rewards.xp, math.floor(earnedXp * 0.5))
  T.eq(d.rewards.lostDrops, { "timber_wolf" })
  T.eq(db.run, nil)
  T.eq(db.lastResult.result, "defeat")
  T.eq(ns.Profile.findByKey(db.profile, "timber_wolf"), nil)
  T.eq(db.profile.dungeons.elwynn.clears, 0)
end)

T.test("abandoning keeps half the floor XP and gold", function()
  local db = newDb("kobold")
  Game.startRun(db, "elwynn", 5)
  winFloor(db)
  local rw = ns.Dungeons.elwynn.rewards
  local events = Game.abandonRun(db)
  T.eq(events[1].type, "defeat")
  T.eq(events[1].rewards.result, "abandoned")
  T.eq(db.lastResult.xp, math.floor(rw.floorXp / 2))
  T.eq(db.profile.gold, math.floor(rw.floorGold / 2))
  T.eq(db.run, nil)
end)

-- Plays `n` moves with paths drawn from a separate RNG on the current board.
local function play(db, pathRng, n)
  local log = {}
  for _ = 1, n do
    if not db.run then break end
    local path = { pathRng:int(1, 30) }
    for _ = 1, pathRng:int(3, 9) do
      local c, r = Board.cr(db.run.board, path[#path])
      local nc, nr = c + pathRng:int(-1, 1), r + pathRng:int(-1, 1)
      if Board.inBounds(db.run.board, nc, nr) and Board.idx(db.run.board, nc, nr) ~= path[#path] then
        path[#path + 1] = Board.idx(db.run.board, nc, nr)
      end
    end
    for slot = 1, (db.run and #db.run.team or 0) do
      if db.run and ns.Skills.canUse(db.run, slot) then Game.useActive(db, slot) end
    end
    if db.run then log[#log + 1] = Game.submitMove(db, path) end
  end
  return log
end

T.test("mid-run reload is equivalent: a saved copy continues identically, across floors", function()
  local db = newDb("peon")
  Game.startRun(db, "elwynn", 2024)
  db.run.hp, db.run.maxHp = 50000, 50000 -- random moves must not lose the run before it changes floors
  local pr = RNG.new(31)
  play(db, pr, 4)
  local copy = Util.deepCopy(db)
  local prCopy = RNG.new(pr.state)
  Game.init(copy)
  T.eq(copy, db, "init on a healthy mid-run db changes nothing")
  local function continue(d, r)
    local log = play(d, r, 6)
    log[#log + 1] = winFloor(d) -- spawns the next floor from the run RNG (enemies, intents, preemptives)
    local more = play(d, r, 6)
    for _, l in ipairs(more) do log[#log + 1] = l end
    log[#log + 1] = d.run and winFloor(d) or {}
    return log
  end
  local logA = continue(db, pr)
  local logB = continue(copy, prCopy)
  T.ok(#logA >= 10, "moves were played")
  local starts = 0
  for _, l in ipairs(logA) do starts = starts + #ofType(l, "floorStart") end
  T.ok(starts >= 2, "the run left floor 1")
  T.eq(logB, logA)
  T.eq(copy, db)
end)

T.test("the intent shown before a move is exactly what lands (honest preview)", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 31337)
  for _, e in ipairs(db.run.enemies) do e.hp, e.maxHp, e.cd = 100000, 100000, 1 end
  db.run.status.shield = nil
  local shown = {}
  for i, e in ipairs(db.run.enemies) do shown[i] = Util.deepCopy(e.intent) end
  local hpBefore = db.run.hp
  local events = Game.submitMove(db, idlePath(db.run.board))
  local acts = ofType(events, "enemyAction")
  T.eq(#acts, #db.run.enemies)
  local total = 0
  for _, a in ipairs(acts) do
    local it = shown[a.enemy]
    T.eq(a.key, it.key)
    if it.action == "attack" then
      T.eq(#a.hits, it.hits)
      for _, h in ipairs(a.hits) do T.eq(h, it.amount); total = total + h end
    end
  end
  T.eq(db.run.hp, hpBefore - total)
end)

T.test("preemptive actions fire on spawn without consuming the first pattern step", function()
  local db = newDb("kobold")
  db.profile.dungeons.deadmines = { unlocked = true, clears = 0 }
  T.openStages(db.profile)
  Game.startRun(db, "deadmines", 12)
  for _ = 1, 4 do winFloor(db) end
  T.eq(db.run.floor, 5)
  local events = winFloor(db)
  T.eq(db.run.floor, 6)
  local start
  for k, ev in ipairs(events) do if ev.type == "floorStart" then start = k end end
  local pre = events[start + 1]
  T.eq(pre.type, "enemyAction")
  T.eq(pre.preemptive, true)
  T.eq(pre.key, "vancleef_vanish")
  local boss = db.run.enemies[pre.enemy]
  T.eq(boss.key, "edwin_vancleef")
  T.eq(boss.status.comboShield.combos, ns.EnemyActions.vancleef_vanish.combos)
  T.eq(boss.intent.key, ns.Enemies.edwin_vancleef.pattern[1])
  T.eq(boss.step, 1)
  T.eq(events[start + 2].type, "intent")
end)

T.test("same seed and same paths give the same run (RNG determinism)", function()
  local a, b = newDb("kobold"), newDb("kobold")
  Game.startRun(a, "elwynn", 555)
  Game.startRun(b, "elwynn", 555)
  T.eq(a.run, b.run)
  T.eq(play(a, RNG.new(8), 10), play(b, RNG.new(8), 10))
  T.eq(a, b)
  local c = newDb("kobold")
  Game.startRun(c, "elwynn", 556)
  local d = newDb("kobold")
  Game.startRun(d, "elwynn", 555)
  T.ok(Board.serialize(c.run.board) ~= Board.serialize(d.run.board), "a different seed gives a different board")
end)

T.test("the first Elwynn run is the scripted tutorial; the first move completes the drag lesson", function()
  local db = newDb("murloc", { tutorial = true })
  T.eq(db.profile.tutorial.drag, false)
  local run = Game.startRun(db, "elwynn", 1)
  T.eq(run.tutorial.step, 1)
  T.eq(run.tutorial.path, TUTORIAL_PATH)
  T.eq(Board.toRows(run.board), TUTORIAL_BOARD)
  T.eq(#run.enemies, #ns.Dungeons.elwynn.tutorial.enemies)
  local events = Game.submitMove(db, TUTORIAL_PATH)
  T.ok(ofType(events, "comboTotal")[1].combos >= 3)
  T.eq(db.profile.tutorial.drag, true)
  if db.run then
    T.eq(db.run.tutorial.step, 2, "one hint per move")
    T.eq(db.run.tutorial.path, nil)
    for _ = 2, #ns.Dungeons.elwynn.tutorial.hints do
      if db.run then Game.submitMove(db, idlePath(db.run.board)) end
    end
    if db.run then T.eq(db.run.tutorial, nil, "tutorial ends after the last hint") end
  end
  Game.abandonRun(db)
  local run2 = Game.startRun(db, "elwynn", 2)
  T.eq(run2.tutorial, nil)
end)

T.test("actives: cooldown, skill level, bound slot, and a killing strike advances the floor", function()
  local db = newDb("kobold")
  db.profile.collection[3].skill = 2 -- Kobold Vermin: Candle Flare cd 4 -> 2
  Game.startRun(db, "elwynn", 3)
  local vermin = db.run.team[3]
  T.eq(vermin.active, "candle_flare")
  T.eq(vermin.cdMax, 2)
  T.eq(select(2, Game.useActive(db, 3)), "cooldown")
  vermin.cd = 0
  vermin.bound = 1
  T.eq(select(2, Game.useActive(db, 3)), "bound")
  vermin.bound = 0
  for i, e in ipairs(db.run.enemies) do
    e.status = {}
    if i == 1 then e.hp, e.def = 1, 0 else e.dead, e.hp = true, 0 end
  end
  local ok, events = Game.useActive(db, 3)
  T.ok(ok)
  T.eq(events[1].type, "active")
  T.eq(events[1].effects[1].kind, "strike")
  T.eq(ofType(events, "floorClear")[1].floor, 1)
  T.eq(db.run.floor, 2)
  T.eq(db.run.turn, 0, "actives cost no turn")
  T.eq(db.run.team[3].cd, 2)
  T.eq(select(2, Game.useActive(db, 9)), "noMember")
end)

T.test("actives: convert, spawn, delay, shield and heal change the run as described", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 8)
  local run = db.run
  for _, m in ipairs(run.team) do m.cd = 0 end
  -- Riptide: Heal -> Nature
  local heals = Board.counts(run.board).heal or 0
  local ok, ev = Game.useActive(db, 4)
  T.ok(ok)
  T.eq(#ev[1].effects[1].changed, heals)
  T.eq(Board.counts(run.board).heal, nil)
  -- Tide Call: 4 Frost orbs
  local frost = Board.counts(run.board).frost or 0
  ok, ev = Game.useActive(db, 1)
  T.eq(#ev[1].effects[1].changed, 4)
  T.eq(Board.counts(run.board).frost, frost + 4)
  -- Frost Shock: delay all by 1
  local cds = {}
  for i, e in ipairs(run.enemies) do cds[i] = e.cd end
  Game.useActive(db, 3)
  for i, e in ipairs(run.enemies) do T.eq(e.cd, cds[i] + 1) end
  -- Forage: heal 4x RCV, cure poison
  run.hp = 1
  run.status.poison = { dmg = 5, turns = 2 }
  ok, ev = Game.useActive(db, 2)
  T.eq(ev[1].effects[1].amount, run.rcv * 2)
  T.eq(run.status.poison, nil)
  -- a shield active from the kobold squad halves the next enemy phase
  local db2 = newDb("kobold")
  Game.startRun(db2, "elwynn", 8)
  db2.run.team[2].cd = 0
  Game.useActive(db2, 2)
  T.eq(db2.run.status.shield.reduce, 0.5)
  T.eq(db2.run.status.shield.turns, 2)
end)

T.test("moveTime combines the 6 s base, the leader and statuses", function()
  local db = newDb("kobold")
  Game.startRun(db, "elwynn", 8)
  -- 6 s base + 1.5 s leader + 0.5 s for the Geomancer's Extend Time awakening.
  T.eq(ns.Combat.BASE_MOVE_TIME, 6)
  T.eq(Game.moveTime(db), 8)
  db.run.status.haste = { seconds = 1, turns = 1 }
  T.eq(Game.moveTime(db), 7)
end)

T.test("#118: the move time ignores an old settings.moveTime, in battle and on the team preview", function()
  local db = newDb("kobold")
  local preview = Game.teamPreview(db).moveTime
  Game.startRun(db, "elwynn", 8)
  local base = Game.moveTime(db)
  for _, old in ipairs({ "relaxed", "brisk", "standard", "junk", 3 }) do
    db.settings.moveTime = old
    T.eq(Game.moveTime(db), base, "battle, settings.moveTime = " .. tostring(old))
    T.eq(Game.teamPreview(db).moveTime, preview, "preview, settings.moveTime = " .. tostring(old))
  end
  T.eq(preview, base)
end)

T.test("setTarget picks a living enemy and ignores dead or missing ones", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 8)
  db.run.enemies[2] = db.run.enemies[2] or Util.deepCopy(db.run.enemies[1])
  Game.setTarget(db, 2)
  T.eq(db.run.target, 2)
  db.run.enemies[2].dead = true
  Game.setTarget(db, 2)
  T.eq(db.run.target, nil)
  Game.setTarget(db, 7)
  T.eq(db.run.target, nil)
end)

T.test("duplicates raise the skill level up to 2, then become gold", function()
  local db = newDb("murloc")
  local p = db.profile
  local r1 = ns.Profile.recruit(p, "timber_wolf", "r1")
  T.eq(r1.duplicate, false)
  local r2 = ns.Profile.recruit(p, "timber_wolf", "r2")
  T.eq(r2.duplicate, true)
  T.eq(r2.skill, 1)
  T.eq(r2.uid, r1.uid)
  ns.Profile.recruit(p, "timber_wolf", "r3")
  local gold = p.gold
  local r4 = ns.Profile.recruit(p, "timber_wolf", "r4")
  T.eq(r4.skill, 2)
  T.eq(p.gold, gold + ns.Progression.DUPLICATE_GOLD)
  -- a recruit drop is granted on victory
  Game.startRun(db, "elwynn", 6)
  table.insert(db.run.earned.drops, "murloc_forager")
  for _ = 1, db.run.floors do winFloor(db) end
  local rec = db.lastResult.recruits
  local found
  for _, r in ipairs(rec) do if r.key == "murloc_forager" then found = r end end
  T.ok(found and found.duplicate and found.skill == 1)
end)

T.test("training costs gold and stops at the level cap", function()
  local db = newDb("peon")
  local p = db.profile
  T.eq(select(2, Game.train(db, 1)), "gold")
  p.gold = 10000
  local ok, ev = Game.train(db, 1)
  T.ok(ok)
  T.eq(ev[1].level, 2)
  T.eq(p.gold, 10000 - ns.Progression.trainCost(1))
  p.collection[1].level = ns.Progression.maxLevel("orc_peon")
  T.eq(select(2, Game.train(db, 1)), "maxLevel")
  T.eq(select(2, Game.train(db, 999)), "unknown")
end)

T.test("training is refused during a run, like every other upgrade (#53)", function()
  local db = newDb("peon")
  local p = db.profile
  p.gold = 10000
  p.tutorial.drag = true
  T.ok(Game.startRun(db, "elwynn", 11))
  local level = p.collection[1].level
  local ok, why = Game.train(db, 1)
  T.eq(ok, false)
  T.eq(why, "inRun")
  T.eq(p.collection[1].level, level)
  T.eq(p.gold, 10000)
  Game.abandonRun(db)
  Game.ackResult(db)
  T.ok(Game.train(db, 1))
end)

T.test("evolution needs max level, the trophy and gold; keeps level and skill", function()
  local db = newDb("kobold")
  local p = db.profile
  local e = p.collection[1]
  T.eq(select(2, Game.evolve(db, 2)), "notMaxLevel")
  T.eq(select(2, Game.evolve(db, 1)), "notMaxLevel")
  e.level = ns.Progression.maxLevel("kobold_geomancer")
  e.skill = 1
  T.eq(select(2, Game.evolve(db, 1)), "missingItem")
  p.items.hogger_paw = 1
  T.eq(select(2, Game.evolve(db, 1)), "gold")
  p.gold = 1000
  local ok, ev = Game.evolve(db, 1)
  T.ok(ok)
  T.eq(ev[1].key, "kobold_candlekeeper")
  T.eq(e.key, "kobold_candlekeeper")
  T.eq(e.level, ns.Progression.maxLevel("kobold_geomancer"))
  T.eq(e.skill, 1)
  T.eq(p.items.hogger_paw, 0)
  T.eq(p.gold, 1000 - ns.Creatures.kobold_geomancer.evolveGold)
  T.eq(Game.teamPreview(db).leader, "candle_is_mine")
  -- a drop of the base form counts as a duplicate of the evolved one
  local r = ns.Profile.recruit(p, "kobold_geomancer", "rX")
  T.eq(r.duplicate, true)
  T.eq(r.uid, 1)
end)

T.test("team slots: valid uids only, leader required, moving swaps", function()
  local db = newDb("murloc")
  local p = db.profile
  local wolf = ns.Profile.addCreature(p, "timber_wolf", 0)
  T.eq(select(2, Game.setTeamSlot(db, 1, 6, wolf)), "badSlot")
  T.eq(select(2, Game.setTeamSlot(db, 1, 0, wolf)), "badSlot")
  T.eq(select(2, Game.setTeamSlot(db, 1, 5, 999)), "unknown")
  T.eq(select(2, Game.setTeamSlot(db, 1, 1, nil)), "leaderRequired")
  T.eq(select(2, Game.setTeamSlot(db, 9, 1, wolf)), "badTeam")
  T.ok(Game.setTeamSlot(db, 1, 5, wolf))
  T.eq(p.teams[1][5], wolf)
  -- moving the wolf into the leader slot swaps the old leader into slot 5
  T.ok(Game.setTeamSlot(db, 1, 1, wolf))
  T.eq(p.teams[1][1], wolf)
  T.eq(p.teams[1][5], 1)
  T.ok(Game.setTeamSlot(db, 1, 3, nil))
  T.eq(ns.Profile.teamUids(p), { wolf, 2, 4, 1 })
  local preview = Game.teamPreview(db, 1)
  T.eq(#preview.members, 4)
  T.eq(preview.leader, "pack_hunter")
  T.ok(preview.leaderText:find("Pack Hunter"))
  T.ok(preview.hp > 0 and preview.rcv > 0)
  -- a second team can be created
  T.ok(Game.setTeamSlot(db, 2, 1, 3))
  T.eq(p.teams[2][1], 3)
end)

T.test("helper (#62): slot 5 is a plain member; a borrowed helper in slot 6 brings its leader skill, even with holes", function()
  local db = newDb("murloc")
  local p = db.profile
  local whelp = ns.Profile.addCreature(p, "black_whelp", 0)
  local before = Game.teamPreview(db)
  T.eq(before.helper, nil)
  T.eq(before.helperText, nil)
  T.ok(Game.setTeamSlot(db, 1, 5, whelp))
  T.ok(Game.setTeamSlot(db, 1, 3, nil))
  T.ok(Game.setTeamSlot(db, 1, 4, nil))
  -- The own slot-5 whelp is a fifth member: no helper skill.
  local own = Game.teamPreview(db)
  T.eq(#own.members, 3)
  T.eq(own.members[3].key, "black_whelp")
  T.eq(own.members[3].helper, nil)
  T.eq(own.helper, nil)
  T.eq(own.helperSlot, nil)
  -- A borrowed whelp in slot 6 is the helper.
  local rec = { key = "black_whelp", level = 4, skill = 0, from = "Wyn Halloway", source = "adventurer" }
  local preview = Game.teamPreview(db, nil, { helper = rec })
  T.eq(preview.leader, "mrglglgl")
  T.eq(preview.helper, "dragons_hunger")
  T.eq(preview.helperName, "Dragon's Hunger")
  T.ok(preview.helperText:find("^Dragon's Hunger: "), preview.helperText)
  T.eq(preview.helperSlot, 6)
  T.eq(preview.helperUid, nil)
  T.eq(#preview.members, 4)
  T.eq(preview.members[4].helper, true)
  T.eq(preview.borrowed, { from = "Wyn Halloway", key = "black_whelp", level = 4, source = "adventurer" })
  local run = Game.startRun(db, "elwynn", 5, { helper = rec })
  T.eq(run.maxHp, preview.hp, "the preview's HP is the run's")
  T.eq(run.rcv, preview.rcv)
  T.eq(Game.moveTime(db), preview.moveTime)
  T.eq(run.team[3].key, "black_whelp")
  T.eq(run.team[3].helper, nil)
  T.eq(run.team[4].helper, true)
  T.eq(run.team[4].borrowed, { from = "Wyn Halloway", source = "adventurer" })
  T.eq(#ns.Skills.leaderDefs(run), 2)
  T.eq(Game.borrowedHelper(run).source, "adventurer")
  Game.abandonRun(db)
  -- Without a helper the team plays alone, its own five at most.
  T.eq(#ns.Skills.leaderDefs({ team = Game.teamPreview(db).members }), 1)
end)

T.test("a team of six at most: five own slots and the helper; a seventh member is refused on load", function()
  local db = newDb("murloc")
  local p = db.profile
  T.eq(ns.Profile.TEAM_SIZE, 5)
  T.eq(ns.Profile.HELPER_SLOT, 6)
  T.eq(select(2, Game.setTeamSlot(db, 1, 6, 1)), "badSlot", "slot 6 is never an own creature's")
  p.teams[1][5] = ns.Profile.addCreature(p, "kobold_miner", 0)
  local run = Game.startRun(db, "elwynn", 5, { helper = { key = "timber_wolf", level = 2, skill = 0, from = "Ona Thistlefoot" } })
  T.eq(#run.team, 6)
  T.eq(run.team[6].helper, true)
  T.ok(ns.Run.validate(run))
  local seven = Util.deepCopy(run)
  seven.team[7] = Util.deepCopy(run.team[2])
  T.eq(select(2, ns.Run.validate(seven)), "team")
end)

T.test("pity is committed with the run: victory keeps resets, defeat keeps only the misses", function()
  local db = newDb("kobold")
  db.profile.pity = { timber_wolf = 2, kobold_miner = 1 }
  Game.startRun(db, "elwynn", 21)
  T.eq(db.run.pity, { timber_wolf = 2, kobold_miner = 1 })
  db.run.pity.timber_wolf, db.run.misses.timber_wolf = 0, 1 -- missed once, then dropped
  db.run.pity.young_forest_bear, db.run.misses.young_forest_bear = 2, 2
  table.insert(db.run.earned.drops, "timber_wolf")
  for _ = 1, db.run.floors do winFloor(db) end
  T.eq(db.lastResult.result, "victory")
  T.eq(db.profile.pity, { kobold_miner = 1, young_forest_bear = 2 })
  -- defeat: the drop is lost, so its pity is not reset; misses still count
  Game.ackResult(db)
  Game.startRun(db, "elwynn", 22)
  db.run.pity.kobold_miner, db.run.misses.kobold_miner = 0, 3
  db.run.pity.young_forest_bear, db.run.misses.young_forest_bear = 3, 1
  Game.abandonRun(db)
  T.eq(db.profile.pity, { kobold_miner = 4, young_forest_bear = 3 })
  -- a partial run does not break the commit
  db.run = { id = "r99" }
  Game.abandonRun(db)
  T.eq(db.profile.pity, { kobold_miner = 4, young_forest_bear = 3 })
  -- dungeon cards read the committed pity
  local drops = Game.likelyDrops(db, "elwynn")
  for _, r in ipairs(drops) do
    if r.key == "kobold_miner" then T.near(r.chance, ns.Enemies.kobold_worker.dropRate + 0.2, 1e-9) end
  end
end)

T.test("trophies come from the first clear only; boss recruits drop 100% on it", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 4)
  local hogger
  for _ = 1, db.run.floors - 1 do winFloor(db) end
  for _, e in ipairs(db.run.enemies) do if e.key == "hogger" then hogger = e end end
  T.eq(hogger.dropRate, 1)
  winFloor(db)
  T.eq(T.noIdols(db.lastResult.items), { "hogger_paw" })
  T.eq(db.profile.items.hogger_paw, 1)
  Game.ackResult(db)
  Game.startRun(db, "elwynn", 5)
  for _ = 1, db.run.floors do winFloor(db) end
  T.eq(db.lastResult.firstClear, false)
  for _, key in ipairs(T.noIdols(db.lastResult.items)) do T.eq(ns.Items[key].kind, "material") end
  T.eq(db.profile.items.hogger_paw, 1)
end)

T.test("duplicates report the cooldown change; at max skill they become gold", function()
  local db = newDb("murloc")
  local p = db.profile
  local r1 = ns.Profile.recruit(p, "murloc_forager", "r1") -- forage cd 4: 4 -> 3 -> 2
  T.eq({ r1.duplicate, r1.skill, r1.cdFrom, r1.cdTo }, { true, 1, 4, 3 })
  local r2 = ns.Profile.recruit(p, "murloc_forager", "r2")
  T.eq({ r2.skill, r2.cdFrom, r2.cdTo }, { 2, 4, 2 })
  T.eq(ns.Describe.recruit(r2), "Skill Lv 2: cd 4->2")
  local gold = p.gold
  local r3 = ns.Profile.recruit(p, "murloc_forager", "r3")
  T.eq(r3.gold, ns.Progression.DUPLICATE_GOLD * ns.Creatures.murloc_forager.rarity)
  T.eq(r3.skill, 2)
  T.eq(p.gold, gold + r3.gold)
  -- a creature whose cooldown floor is reached sooner caps sooner
  ns.Actives.t_cd3 = { name = "Quick", cd = 3, effects = { { kind = "cure" } } }
  ns.Creatures.t_quick = { name = "Quick", family = "beast", attr = "fire", rarity = 1, maxLevel = 15,
    hp = { 1, 2 }, atk = { 1, 2 }, rcv = { 1, 2 }, active = "t_cd3", leader = "pack_hunter" }
  T.eq(ns.Progression.skillCap("t_quick"), 1)
  ns.Profile.addCreature(p, "t_quick", 0)
  T.eq(ns.Profile.recruit(p, "t_quick", "r4").skill, 1)
  T.ok(ns.Profile.recruit(p, "t_quick", "r5").gold, "skill 1 is already this creature's max")
  ns.Creatures.t_quick, ns.Actives.t_cd3 = nil, nil
  -- the recruit event carries the cooldown change
  Game.startRun(db, "elwynn", 6)
  table.insert(db.run.earned.drops, "murloc_oracle")
  for _ = 1, db.run.floors do winFloor(db) end
  local ev
  for _, r in ipairs(ns.Util.deepCopy(db.lastResult.recruits)) do if r.key == "murloc_oracle" then ev = r end end
  T.eq({ ev.duplicate, ev.skill, ev.cdFrom, ev.cdTo }, { true, 1, 6, 5 })
end)

T.test("the result carries a recap: who finished the team, MVP, best combo", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 77)
  winFloor(db)
  T.ok(db.run.stats.bestCombo >= 3, "best combo tracked")
  db.run.hp = 1
  local e = db.run.enemies[1]
  e.cd = 1
  e.intent = { key = "bite", action = "attack", text = "Bite", amount = 50, hits = 1 }
  db.run.board = Board.fill(Board.new(6, 5), RNG.new(5))
  for _, en in ipairs(db.run.enemies) do en.hp, en.maxHp = 100000, 100000 end
  Game.submitMove(db, idlePath(db.run.board))
  local recap = db.lastResult.recap
  T.ok(recap, "recap present")
  T.eq(recap.lastHit.text, "Bite")
  T.eq(recap.lastHit.enemy, ns.Enemies[e.key].name)
  T.eq(recap.lastHit.floor, 2)
  T.eq(recap.lastHit.hpBefore, 1, "the team had 1 HP before the fatal bite")
  T.ok(recap.bestCombo >= 3)
  T.ok(recap.mvp and recap.mvp.damage > 0 and recap.mvp.key, "MVP from floor 1 damage")
  T.ok(recap.lowestHp <= 0)
end)

T.test("attack events name their multipliers", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 5)
  local events = winFloor(db)
  local atk = ofType(events, "attack")[1]
  T.ok(atk.breakdown, "breakdown")
  T.ok(atk.breakdown.combo >= 1 and atk.breakdown.leader >= 1)
end)

T.test("active damage counts toward the recap", function()
  local db = newDb("kobold")
  Game.startRun(db, "elwynn", 9)
  local slot
  for i, m in ipairs(db.run.team) do
    local a = ns.Actives[m.active]
    for _, e in ipairs(a and a.effects or {}) do if e.kind == "strike" then slot = i end end
  end
  T.ok(slot, "kobold squad has a strike active")
  db.run.team[slot].cd = 0
  for _, e in ipairs(db.run.enemies) do e.hp, e.maxHp = 100000, 100000 end
  local ok, events = Game.useActive(db, slot)
  T.ok(ok, tostring(events))
  T.ok((db.run.stats.damage[slot] or 0) > 0, "strike damage tracked")
end)
