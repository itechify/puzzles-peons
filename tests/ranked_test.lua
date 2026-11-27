local T, ns = ...
-- Revision 9 (#38): the score-ranked dungeon. The score formula and its caps, the rank thresholds, each rank's
-- gold paid once, the personal best, the openedBy unlock (also for an old save), and the rewards of a
-- scored victory through the commit (Game._finishRun, as the revision tests do).
local Game, Ranked, Profile = ns.Game, ns.Ranked, ns.Profile
local PG = ns.Dungeons.proving_grounds

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- A ranked run's stats as the commit reads them (turns, best combo, damage dealt, HP left, max HP).
local function stats(turns, combo, dmg, hp, maxHp)
  return { turns = turns, bestCombo = combo, totalDamage = dmg, hp = hp, maxHp = maxHp or 400 }
end

------------------------------------------------------------------------ the score

T.test("ranked score: the four parts and their caps", function()
  -- 10 turns: (24 - 10) x 40 = 560; best move 5 combos x 80 = 400; 12,345 damage = 123 points; 300 of 400 HP = 300.
  local parts, total = Ranked.parts(stats(10, 5, 12345, 300, 400))
  T.eq(parts, { speed = 560, combos = 400, damage = 123, hp = 300 })
  T.eq(total, 1383)
  -- The most points: no turns, 8 combos (the cap), damage at the 400 cap, full HP.
  T.eq(Ranked.score(stats(0, 99, 10 ^ 9, 400, 400)), 960 + 640 + 400 + 400)
  -- Speed runs out at SPEED_TURNS, and never goes negative.
  T.eq(Ranked.parts(stats(24, 0, 0, 0, 400)).speed, 0)
  T.eq(Ranked.parts(stats(40, 0, 0, 0, 400)).speed, 0)
  -- HP left never exceeds the max, and a missing stat counts as nothing.
  T.eq(Ranked.parts(stats(0, 0, 0, 999, 400)).hp, 400)
  T.eq(Ranked.parts(stats(0, 0, 0, 200, 400)).hp, 200)
  T.eq(Ranked.score({}), 960)
end)

T.test("ranked score: damage is whole points of 100 and caps at 400", function()
  T.eq(Ranked.parts(stats(0, 0, 99, 0, 400)).damage, 0)
  T.eq(Ranked.parts(stats(0, 0, 100, 0, 400)).damage, 1)
  T.eq(Ranked.parts(stats(0, 0, 39999, 0, 400)).damage, 399)
  T.eq(Ranked.parts(stats(0, 0, 40000, 0, 400)).damage, 400)
  T.eq(Ranked.parts(stats(0, 0, 90000, 0, 400)).damage, 400)
end)

------------------------------------------------------------------------ the ranks

T.test("ranked content: ranks run from S down to C, and the lowest rank takes every win", function()
  local ids, last = {}, math.huge
  for i, r in ipairs(PG.ranked.ranks) do
    ids[i] = r.id
    T.ok(r.min < last, "ranks are sorted by min, highest first: " .. r.id)
    T.ok((r.gold or 0) > 0, r.id .. " pays gold")
    T.eq(r.premium, 0, r.id .. " premium hook is 0 until the currency exists")
    last = r.min
  end
  T.eq(ids, { "S", "A", "B", "C" })
  T.eq(last, 0, "the lowest rank starts at 0")
end)

T.test("ranked thresholds: each score lands on the right rank", function()
  local function rankOf(score) return Ranked.rankFor(PG, score).id end
  -- The thresholds come from the sim (DESIGN.md "Score ranks"); read them so a retune does not touch this test.
  local min = {}
  for _, r in ipairs(PG.ranked.ranks) do min[r.id] = r.min end
  T.eq(rankOf(2400), "S")
  T.eq(rankOf(min.S), "S")
  T.eq(rankOf(min.S - 1), "A")
  T.eq(rankOf(min.A), "A")
  T.eq(rankOf(min.A - 1), "B")
  T.eq(rankOf(min.B), "B")
  T.eq(rankOf(min.B - 1), "C")
  T.eq(rankOf(0), "C")
end)

T.test("ranked: a dungeon without ranked content has no rank", function()
  T.eq(Ranked.rankFor(ns.Dungeons.elwynn, 2400), nil)
  T.eq(Ranked.record({}, "elwynn", ns.Dungeons.elwynn, stats(5, 5, 5000, 400, 400)), nil)
end)

------------------------------------------------------------------------ the profile: records and rewards

T.test("ranked record: each rank pays its gold once, the first time it is earned", function()
  local p = { ranked = {} }
  -- The top score first: S pays 600 once.
  local r1 = Ranked.record(p, "proving_grounds", PG, stats(0, 99, 10 ^ 9, 400, 400))
  T.eq(r1.rank, "S")
  T.eq(r1.gold, 600)
  T.eq(r1.firstRank, true)
  T.eq(r1.best, true)
  -- The same rank again: no gold, and no new best (a tie is not a best).
  local r2 = Ranked.record(p, "proving_grounds", PG, stats(0, 99, 10 ^ 9, 400, 400))
  T.eq(r2.rank, "S")
  T.eq(r2.gold, 0)
  T.eq(r2.firstRank, false)
  T.eq(r2.best, false)
  -- A lower rank is its own first time: C pays 75 even though S was earned before.
  local r3 = Ranked.record(p, "proving_grounds", PG, stats(30, 0, 0, 0, 400))
  T.eq(r3.rank, "C")
  T.eq(r3.gold, 75)
  T.eq(r3.firstRank, true)
  T.eq(r3.best, false)
  T.eq(r3.bestRank, "S", "the best rank stays the highest one earned")
  T.eq(r3.bestScore, 2400, "the personal best stays the top score")
end)

T.test("ranked record: the personal best and the best rank follow the highest result", function()
  local p = { ranked = {} }
  local r1 = Ranked.record(p, "proving_grounds", PG, stats(8, 6, 30000, 300, 400))    -- 1720, B
  T.eq({ r1.rank, r1.score, r1.best, r1.bestScore, r1.bestRank }, { "B", 1720, true, 1720, "B" })
  local r2 = Ranked.record(p, "proving_grounds", PG, stats(8, 6, 30000, 400, 400))    -- 1820, A
  T.eq({ r2.rank, r2.score, r2.best, r2.bestScore, r2.bestRank }, { "A", 1820, true, 1820, "A" })
  local r3 = Ranked.record(p, "proving_grounds", PG, stats(14, 3, 3000, 100, 400))     -- 770, C: lower, not a best
  T.eq({ r3.rank, r3.best, r3.bestScore, r3.bestRank }, { "C", false, 1820, "A" })
  T.eq(Ranked.share(p, "proving_grounds"), { dungeon = "proving_grounds", best = 1820, rank = "A" })
  T.eq(Ranked.share(p, "elwynn"), nil)
end)

T.test("ranked repair: bad entries are dropped, and a save without profile.ranked is fine", function()
  local list = Ranked.repair({
    proving_grounds = { best = -5, bestRank = 7, claimed = { S = true, A = "yes", [3] = true } },
    [5] = {},
    elwynn = "nope",
  })
  T.eq(list.proving_grounds.best, nil)
  T.eq(list.proving_grounds.bestRank, nil)
  T.eq(list.proving_grounds.claimed, { S = true })
  T.eq(list[5], nil)
  T.eq(list.elwynn, nil)
  T.eq(Ranked.repair(nil), {})
  local p = Profile.repair({})
  T.eq(p.ranked, {})
end)

------------------------------------------------------------------------ the unlock

T.test("openedBy: Proving Grounds is a second way in from Shadowfang, not a chain step", function()
  T.eq(ns.DungeonOrder[#ns.DungeonOrder], "proving_grounds")
  T.eq(PG.openedBy, "shadowfang")
  T.eq(PG.unlock, nil)
  -- #76: Wailing Caverns now follows Shadowfang and opens Blackfathom.
  T.eq(ns.Dungeons.shadowfang.unlock, "wailing_caverns", "Shadowfang opens the next chain step")
  T.eq(ns.Dungeons.wailing_caverns.unlock, "blackfathom")
  -- #69: the Stockade now follows Blackfathom; the Proving Grounds are still not a chain step.
  T.eq(ns.Dungeons.blackfathom.unlock, "stockade", "the chain goes on past Blackfathom")
  T.eq(ns.Dungeons.razorfen_kraul.unlock, "gnomeregan")
end)

T.test("openedBy: a Shadowfang victory opens the Proving Grounds, and the news names the first unlock", function()
  local db = newDb()
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 0 }
  T.openStages(db.profile)
  Game.startRun(db, "shadowfang", 9)
  db.run.turn = 15
  local events = {}
  Game._finishRun(db, "victory", events)
  T.eq(db.profile.dungeons.proving_grounds.unlocked, true)
  T.eq(db.profile.dungeons.wailing_caverns.unlocked, true) -- #76: the chain's next step after Shadowfang
  T.eq(db.lastResult.unlocked, "wailing_caverns")
  T.eq(db.lastResult.unlockedAlso, "proving_grounds")
  T.eq(db.lastResult.ranked, nil, "Shadowfang is not ranked")
end)

T.test("openedBy: an old save that already cleared Shadowfang finds the Proving Grounds open", function()
  local p = Profile.repair({ dungeons = { elwynn = { unlocked = true, clears = 1 }, shadowfang = { unlocked = true, clears = 2 } } })
  T.eq(p.dungeons.proving_grounds.unlocked, true)
  local q = Profile.repair({ dungeons = { shadowfang = { unlocked = true, clears = 0 } } })
  T.eq(q.dungeons.proving_grounds, nil, "not cleared yet: still locked")
  T.eq(Profile.isUnlocked(q, "proving_grounds"), false)
end)

------------------------------------------------------------------------ the commit

T.test("ranked commit: a scored win pays the rank once, records the best and reports the score", function()
  local db = newDb()
  db.profile.dungeons.proving_grounds = { unlocked = true, clears = 0 }
  local gold0 = db.profile.gold
  Game.startRun(db, "proving_grounds", 21)
  local run = db.run
  run.turn = 8
  run.stats = { bestCombo = 6, totalDamage = 30000, damage = {}, fc = nil }
  run.hp = run.maxHp
  local events = {}
  Game._finishRun(db, "victory", events)
  local r = db.lastResult.ranked
  T.eq(r.score, 640 + 480 + 300 + 400, "speed 8 turns, a 6-combo move, 30,000 damage, full HP")
  T.eq(r.rank, "A")
  T.eq(r.gold, 300)
  T.eq(r.firstRank, true)
  T.ok(db.profile.gold >= gold0 + 300, "the rank gold is in the purse")
  T.eq(db.profile.ranked.proving_grounds.best, 1820)
  T.eq(db.profile.ranked.proving_grounds.bestRank, "A")
  T.eq(db.profile.dungeons.proving_grounds.clears, 1)
  T.eq(db.profile.medals.proving_grounds.cleared, true)

  -- The same rank on a second win: no more rank gold, still a clear.
  Game.startRun(db, "proving_grounds", 22)
  db.run.turn = 8
  db.run.stats = { bestCombo = 6, totalDamage = 30000, damage = {} }
  db.run.hp = db.run.maxHp
  local gold1 = db.profile.gold
  Game._finishRun(db, "victory", {})
  T.eq(db.lastResult.ranked.gold, 0)
  T.eq(db.lastResult.ranked.firstRank, false)
  T.eq(db.profile.gold >= gold1, true)
  T.eq(db.profile.dungeons.proving_grounds.clears, 2)
end)

T.test("ranked commit: a defeat is not scored, and a Shadowfang win has no rank", function()
  local db = newDb()
  db.profile.dungeons.proving_grounds = { unlocked = true, clears = 0 }
  Game.startRun(db, "proving_grounds", 3)
  db.run.turn = 4
  Game._finishRun(db, "defeat", {})
  T.eq(db.lastResult.ranked, nil)
  T.eq(db.profile.ranked.proving_grounds, nil)
end)

T.test("rankedInfo: the next rank above the best, none at S", function()
  local db = newDb()
  local info = Game.rankedInfo(db, "proving_grounds")
  T.eq(info.best, nil)
  T.eq(info.nextRank, nil, "no scored win yet")
  db.profile.ranked = { proving_grounds = { best = 1600, bestRank = "A", claimed = { A = true } } }
  info = Game.rankedInfo(db, "proving_grounds")
  T.eq(info.nextRank.id, "S")
  T.eq(info.nextRank.min, PG.ranked.ranks[1].min)
  db.profile.ranked.proving_grounds.bestRank = "S"
  T.eq(Game.rankedInfo(db, "proving_grounds").nextRank, nil)
  T.eq(Game.rankedInfo(db, "elwynn"), nil)
end)

T.test("nextGoal: a scored dungeon points at the next rank once the goals before it are done", function()
  local db = newDb()
  local p = db.profile
  -- Every chain dungeon cleared with its medals and its Heroic run won, no gold, so no earlier goal applies.
  for _, k in ipairs(ns.DungeonOrder) do
    p.dungeons[k] = { unlocked = true, clears = 1, heroicClears = 1 }
    if k ~= "proving_grounds" then p.medals[k] = { cleared = true, swift = true, restricted = true } end
  end
  p.medals.proving_grounds = { cleared = true }
  p.gold = 0
  p.ranked = { proving_grounds = { best = 1563, bestRank = "A", claimed = { A = true } } }
  local goal = Game.nextGoal(db)
  T.eq(goal.kind, "rank")
  T.eq(goal.target, "proving_grounds")
  T.eq(goal.rank, "S")
  T.eq(goal.text, "The Proving Grounds: reach grade S for " .. ns.Util.fmtThousands(PG.ranked.ranks[1].min) .. " points. Your best is 1,563.")
  -- At S there is nothing to reach: the goal moves on.
  p.ranked.proving_grounds.bestRank = "S"
  T.ok(Game.nextGoal(db).kind ~= "rank", "no rank goal at S")
end)

------------------------------------------------------------------------ the weekly Candle for a new best (#52)

local NOW = 1795017600   -- the QA clock: 2026-11-18 16:00 UTC, a Wednesday
local WEEK = ns.Economy.WEEK

-- A scored Proving Grounds win with this best combo (the score rises with it), at time `now` (nil: no clock).
local function scoredWin(db, seed, combo, now)
  Game.startRun(db, "proving_grounds", seed)
  db.run.turn = 12
  db.run.stats = { bestCombo = combo, totalDamage = 10000, damage = {} }
  db.run.hp = db.run.maxHp
  Game._finishRun(db, "victory", {}, { now = now })
  return db.lastResult
end

local function candlesFor(result, source)
  local n = 0
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if g.source == source then n = n + g.amount end
  end
  return n
end

T.test("a new best score pays one Candle, once a week per dungeon", function()
  local db = newDb()
  db.profile.dungeons.proving_grounds = { unlocked = true, clears = 0 }
  T.eq(ns.Economy.SOURCES.rankedBest.amount, 1)
  -- The first scored win is a best.
  local first = scoredWin(db, 31, 3, NOW)
  T.eq(first.ranked.best, true)
  T.eq(candlesFor(first, "rankedBest"), 1)
  for _, g in ipairs(first.currency.grants) do
    if g.source == "rankedBest" then T.eq(g.detail, "proving_grounds") end
  end
  -- A better score in the same week is a best again, but the week has paid.
  local second = scoredWin(db, 32, 5, NOW + 3600)
  T.eq(second.ranked.best, true)
  T.eq(candlesFor(second, "rankedBest"), 0)
  -- A win that is no best pays nothing, in any week.
  local worse = scoredWin(db, 33, 2, NOW + WEEK + 3600)
  T.eq(worse.ranked.best, false)
  T.eq(candlesFor(worse, "rankedBest"), 0)
  -- After the weekly reset a new best pays again.
  local later = scoredWin(db, 34, 7, NOW + WEEK + 7200)
  T.eq(later.ranked.best, true)
  T.eq(candlesFor(later, "rankedBest"), 1)
  T.eq(ns.Describe.currencySource({ source = "rankedBest", detail = "proving_grounds" }), "New best score: The Proving Grounds")
end)

T.test("the best-score Candle needs a clock, and a dungeon without a score never pays it", function()
  local db = newDb()
  db.profile.dungeons.proving_grounds = { unlocked = true, clears = 0 }
  local noClock = scoredWin(db, 41, 4, nil)
  T.eq(noClock.ranked.best, true)
  T.eq(candlesFor(noClock, "rankedBest"), 0)
  T.eq({ ns.Economy.earn(db, "rankedBest", "rankedBest:proving_grounds", nil) }, { {}, "noClock" })
  -- Elwynn has no ranked content.
  Game.startRun(db, "elwynn", 42)
  Game._finishRun(db, "victory", {}, { now = NOW })
  T.eq(db.lastResult.ranked, nil)
  T.eq(candlesFor(db.lastResult, "rankedBest"), 0)
end)
