local T, ns = ...
-- #107: the replay rotation (Goals.replayOptions, Goals.rotationPick, Goals.replayStage) and the first win of the day in
-- each dungeon (Goals.recordPlay, profile.replayDay, Game.finishRun).
local Game, Goals, Board, Economy = ns.Game, ns.Goals, ns.Board, ns.Economy

local MON = 1795392000          -- 2026-11-23, a Monday (midnight UTC)
local H, DAY = 3600, 86400
local NOW = { now = MON + 18 * H } -- Monday 18:00: the Fire invasion is today's daily
local SUN_FAIRE = { now = 1796515200 + 18 * H } -- 2026-12-06, the Faire's Sunday

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function chainTo(p, frontier)
  for _, key in ipairs(ns.DungeonOrder) do
    if key == frontier then p.dungeons[key] = { unlocked = true, clears = 0 }; break end
    p.dungeons[key] = { unlocked = true, clears = 1 }
  end
  T.openStages(p)
end

local function ids(list)
  local out = {}
  for _, o in ipairs(list) do out[#out + 1] = o.id end
  return out
end

local function has(list, id)
  for _, o in ipairs(list) do if o.id == id then return o end end
  return nil
end

local function winFloor(db, clock)
  local first = true
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then
      if first then e.hp, e.def, e.status, first = 1, 0, {}, false; e.recruit = nil
      else e.dead, e.hp = true, 0 end
    end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH, clock)
end

local function winRun(db, key, clock, opts)
  opts = opts or {}
  opts.now = clock
  local run, why = Game.startRun(db, key, 5, opts)
  assert(run, why)
  while db.run do winFloor(db, clock) end
  local res = db.lastResult
  Game.ackResult(db)
  return res
end

------------------------------------------------------------------------ the band

-- Every dungeon won today: the band without the first-win bonus.
local function allWon(p, now)
  local won = {}
  for _, key in ipairs(ns.DungeonOrder) do won[key] = true end
  p.replayDay = { day = Goals.dayOf(now), plays = {}, won = won }
end

T.test("rotation: shut until Uldaman's main stage is cleared, then every stage within 15% of the best", function()
  local p = newDb().profile
  chainTo(p, "uldaman")
  -- Before Uldaman's clear: the one best stage, with a clock too (the line of before #107).
  T.eq(ids(Goals.replayOptions(p, 40, NOW)), { "scarlet_cathedral/scarlet_cathedral" })
  T.eq(Goals.rotationOpen(p), false)
  chainTo(p, "zul_farrak")
  T.eq(Goals.rotationOpen(p), true)
  allWon(p, NOW)
  local opts = Goals.replayOptions(p, 40, NOW)
  -- Level 40 (39 with the margin): the Cathedral pays the most; the Armory, the Downs and the Library are within 15%.
  T.eq(ids(opts), { "scarlet_cathedral/scarlet_cathedral", "scarlet_armory/scarlet_armory",
    "razorfen_downs/razorfen_downs", "scarlet_library/scarlet_library" })
  for _, o in ipairs(opts) do T.ok(o.rate >= opts[1].rate * Goals.ROTATION_BAND, o.id) end
  -- Uldaman's main stage (132.5 a turn against the Cathedral's 156.7) is just outside.
  T.eq(has(opts, "uldaman/uldaman"), nil)
  -- No clock: the best stage.
  T.eq(ids(Goals.replayOptions(p, 40)), { "scarlet_cathedral/scarlet_cathedral" })
  T.eq(Goals.replayStage(p, 40).id, "scarlet_cathedral/scarlet_cathedral")
end)

T.test("rotation: a dungeon with no win today counts its first-win bonus toward the bar", function()
  local p = newDb().profile
  chainTo(p, "zul_farrak")
  local opts = Goals.replayOptions(p, 40, NOW)
  -- Uldaman (132.5 x 1.25) and the Graveyard (127.8 x 1.25) join for one visit; the bar stays the Cathedral's plain rate,
  -- and a visit counts no more than the Cathedral pays (156.7), so the Cathedral still leads.
  local u = has(opts, "uldaman/uldaman")
  T.ok(u ~= nil and has(opts, "scarlet_graveyard/scarlet_graveyard") ~= nil, table.concat(ids(opts), " "))
  T.near(u.score, opts[1].rate, 1e-9)
  T.eq(opts[1].id, "scarlet_cathedral/scarlet_cathedral")
  T.near(Goals.visitRate(100, 200), 100 * (1 + Goals.FIRST_WIN_SHARE), 1e-9)
  -- The Cathedral's own stages get no bonus score: it is the best stage's dungeon.
  T.eq(has(opts, "scarlet_cathedral/chapel_gardens"), nil)
  T.eq(has(opts, "gnomeregan/gnomeregan"), nil)
  -- Once Uldaman has a win today it leaves.
  p.replayDay = { day = Goals.dayOf(NOW), plays = {}, won = { uldaman = true } }
  T.eq(has(Goals.replayOptions(p, 40, NOW), "uldaman/uldaman"), nil)
end)

T.test("rotation: the stage played least today, ties to the best", function()
  local p = newDb().profile
  chainTo(p, "zul_farrak")
  allWon(p, NOW)
  local opts = Goals.replayOptions(p, 40, NOW)
  T.eq(Goals.rotationPick(opts, {}).id, "scarlet_cathedral/scarlet_cathedral")
  T.eq(Goals.rotationPick(opts, { ["scarlet_cathedral/scarlet_cathedral"] = 1 }).id, "scarlet_armory/scarlet_armory")
  T.eq(Goals.rotationPick(opts, { ["scarlet_cathedral/scarlet_cathedral"] = 1, ["scarlet_armory/scarlet_armory"] = 1,
    ["razorfen_downs/razorfen_downs"] = 1, ["scarlet_library/scarlet_library"] = 1 }).id, "scarlet_cathedral/scarlet_cathedral")
  -- replayStage reads today's record; another day's record reads as none.
  p.replayDay.plays = { ["scarlet_cathedral/scarlet_cathedral"] = 2 }
  T.eq(Goals.replayStage(p, 40, NOW).id, "scarlet_armory/scarlet_armory")
  T.eq(Goals.replayStage(p, 40, { now = NOW.now + DAY }).id, "scarlet_cathedral/scarlet_cathedral")
end)

T.test("rotation: with ROTATION_EXTRAS, a dungeon's Heroic joins once a week, not again the day it was played", function()
  Goals.ROTATION_EXTRAS = true
  local p = newDb().profile
  chainTo(p, "zul_farrak")
  allWon(p, NOW)
  p.medals.scarlet_cathedral = { cleared = true }
  p.medals.scarlet_armory = { cleared = true }
  p.medals.gnomeregan = { cleared = true } -- its stages are outside the band: no Heroic
  local opts = Goals.replayOptions(p, 40, NOW)
  local h = has(opts, "scarlet_cathedral/heroic")
  T.ok(h and h.heroic, "the Cathedral's Heroic joins")
  T.ok(has(opts, "scarlet_armory/heroic") ~= nil, "the Armory's Heroic joins")
  T.eq(has(opts, "gnomeregan/heroic"), nil)
  T.eq(h.xp, math.floor(2820 * 1.5))
  -- The normal stages in the band are the same: the Heroic's 1.5 times does not raise the bar.
  T.ok(has(opts, "scarlet_library/scarlet_library") ~= nil)
  -- Too far: the Cathedral's Heroic (recommended 37) is out at level 37 (36 with the margin).
  T.eq(has(Goals.replayOptions(p, 37, NOW), "scarlet_cathedral/heroic"), nil)
  -- Played today (a loss): not again today.
  p.replayDay.plays["scarlet_cathedral/heroic"] = 1
  T.eq(has(Goals.replayOptions(p, 40, NOW), "scarlet_cathedral/heroic"), nil)
  p.replayDay.plays = {}
  -- Won this week (its weekly Candle key): it leaves.
  p.economy = Economy.new()
  p.economy.keys["heroic:scarlet_cathedral"] = NOW.now + DAY
  T.eq(has(Goals.replayOptions(p, 40, NOW), "scarlet_cathedral/heroic"), nil)
  -- ROTATION_EXTRAS off: no Heroic.
  Goals.ROTATION_EXTRAS = false
  local off = Goals.replayOptions(p, 40, NOW)
  T.eq(has(off, "scarlet_armory/heroic"), nil)
end)

T.test("rotation: with ROTATION_EXTRAS, today's daily joins when it pays as well, until it is won today", function()
  Goals.ROTATION_EXTRAS = true
  local p = newDb().profile
  chainTo(p, "zul_farrak")
  -- A team at level 21 on the Faire's Sunday: the Greater Faire pays three times its XP, more than any stage under 20.
  local opts = Goals.replayOptions(p, 21, SUN_FAIRE)
  local d = opts[1]
  T.eq(d.daily, true)
  T.eq(d.dungeon, "darkmoon_faire_greater")
  T.eq(Goals.replayStage(p, 21, SUN_FAIRE).dungeon, "darkmoon_faire_greater")
  -- An invasion pays a plain stage's XP: on Monday it is not in the band at level 40.
  for _, o in ipairs(Goals.replayOptions(p, 40, NOW)) do T.ok(not o.daily, o.id) end
  -- Won today: it leaves until the reset.
  p.replayDay = { day = Goals.dayOf(SUN_FAIRE), plays = {}, won = { darkmoon_faire_greater = true } }
  for _, o in ipairs(Goals.replayOptions(p, 21, SUN_FAIRE)) do T.ok(not o.daily, o.id) end
  Goals.ROTATION_EXTRAS = false
end)

------------------------------------------------------------------------ the day record and the first win

T.test("first win: plays counted; a visit's first win pays the bonus, cut to the best stage's rate; no clock writes nothing", function()
  local p = newDb().profile
  chainTo(p, "zul_farrak")
  local team = {}
  for _, uid in ipairs(ns.Profile.teamUids(p)) do
    p.collection[uid].level = 40
    team[#team + 1] = { uid = uid }
  end
  local function run(dungeon, stage, extra)
    local r = { dungeon = dungeon, stage = stage, team = team }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
  end
  -- Level 40: the Cathedral's main stage is the best (156.7 a turn, 18 turns with the 3 between runs: 2,820 XP).
  local cath, armory = run("scarlet_cathedral"), run("scarlet_armory")
  T.eq(Goals.recordPlay(p, armory, true, false, 2645), 0)
  T.eq(p.replayDay, nil)
  -- A loss is counted and pays nothing.
  T.eq(Goals.recordPlay(p, armory, false, false, 400, NOW), 0)
  T.eq(p.replayDay.plays["scarlet_armory/scarlet_armory"], 1)
  -- The Armory (2,645 over the same 18) is cut to the Cathedral's 2,820: 175, not a quarter of 2,645.
  T.eq(Goals.recordPlay(p, armory, true, false, 2645, NOW), 175)
  T.eq(Goals.recordPlay(p, armory, true, false, 2645, NOW), 0)
  T.eq(p.replayDay.plays["scarlet_armory/scarlet_armory"], 3)
  -- Uldaman's main stage (3,180 over 24 turns; the Cathedral's rate pays 3,760 there): a quarter of 2,000 fits.
  T.eq(Goals.recordPlay(p, run("uldaman"), true, false, 2000, NOW), 500)
  -- The best stage's own dungeon pays none: staying there is no visit.
  T.eq(Goals.recordPlay(p, cath, true, false, 2820, NOW), 0)
  T.eq(p.replayDay.won.scarlet_cathedral, true)
  -- A Heroic win pays none and still is that dungeon's win today.
  T.eq(Goals.recordPlay(p, run("scarlet_library", nil, { heroic = true }), true, false, 3700, NOW), 0)
  T.eq(p.replayDay.plays["scarlet_library/heroic"], 1)
  T.eq(Goals.recordPlay(p, run("scarlet_library"), true, false, 2470, NOW), 0)
  -- A first clear is the day's win there and pays its own first-clear XP instead.
  T.eq(Goals.recordPlay(p, run("zul_farrak", "basilisk_pit"), true, true, 1000, NOW), 0)
  T.eq(Goals.recordPlay(p, run("zul_farrak", "basilisk_pit"), true, false, 700, NOW), 0)
  -- The Proving Grounds is not in the rotation: no bonus.
  for _, key in ipairs(ns.DungeonOrder) do
    if ns.Dungeons[key].ranked then T.eq(Goals.recordPlay(p, run(key), true, false, 1000, NOW), 0) end
  end
  -- The next day starts a new record.
  local tomorrow = { now = NOW.now + DAY }
  T.eq(Goals.recordPlay(p, armory, true, false, 2645, tomorrow), 175)
  T.eq(p.replayDay.day, Goals.dayOf(tomorrow))
  T.eq(p.replayDay.plays["scarlet_armory/scarlet_armory"], 1)
  -- Before Uldaman's clear the plays are counted and no win pays it.
  local q = newDb().profile
  chainTo(q, "uldaman")
  T.eq(Goals.recordPlay(q, { dungeon = "scarlet_armory", team = team }, true, false, 2645, NOW), 0)
  T.eq(q.replayDay.won, { scarlet_armory = true })
end)

T.test("first win: the day record is optional and repaired on load", function()
  T.eq(Goals.repairDay(nil), nil)
  T.eq(Goals.repairDay("x"), nil)
  T.eq(Goals.repairDay({ day = -3 }), nil)
  local r = Goals.repairDay({ day = 20415.5, plays = { a = 2.7, b = -1, [3] = 4, c = "x", d = 1e9 },
    won = { a = true, b = 1, [2] = true } })
  T.eq(r, { day = 20415, plays = { a = 2, d = Goals.PLAYS_MAX }, won = { a = true } })
  local db = newDb()
  db.profile.replayDay = { day = "junk" }
  ns.Profile.repair(db.profile)
  T.eq(db.profile.replayDay, nil)
  db.profile.replayDay = { day = 20000, plays = { ["x/x"] = 1 } }
  ns.Profile.repair(db.profile)
  T.eq(db.profile.replayDay, { day = 20000, plays = { ["x/x"] = 1 }, won = {} })
end)

T.test("first win: Game.finishRun pays it inside the commit, in XP only (no Candles)", function()
  local function play(share)
    local keep = Goals.FIRST_WIN_SHARE
    Goals.FIRST_WIN_SHARE = share
    local db = newDb()
    local p = db.profile
    chainTo(p, "zul_farrak")
    for _, e in pairs(p.collection) do e.level = 30 end
    local first = winRun(db, "ragefire", NOW)
    local second = winRun(db, "ragefire", NOW)
    Goals.FIRST_WIN_SHARE = keep
    return first, second, db
  end
  local first, second, db = play(0.25)
  local plain1, plain2 = play(0)
  T.ok(first.dayBonusXp and first.dayBonusXp > 0, "the first win today pays the bonus")
  T.eq(first.dayBonusXp, math.floor(plain1.xp * 0.25))
  T.eq(first.xp, plain1.xp + first.dayBonusXp)
  T.eq(second.dayBonusXp, nil)
  T.eq(second.xp, plain2.xp)
  T.eq(db.profile.replayDay.plays["ragefire/ragefire"], 2)
  T.eq(db.profile.replayDay.won, { ragefire = true })
  -- The same Candles with and without it: the bonus is creature XP only.
  T.eq(Economy.balance(db), Economy.balance(select(3, play(0))))
end)
