local T, ns = ...
local G, P, R, E = ns.Game, ns.Profile, ns.Rank, ns.Economy
local HOUR = 3600
local NOW = 1795017600

local function profile()
  local db = G.init(nil)
  G.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  return db, db.profile
end

local function finish(db, outcome, xp)
  local run = assert(G.startRun(db, "elwynn", 42))
  run.earned.xp = xp
  local events = {}
  return G._finishRun(db, outcome, events), events, run
end

T.test("rank curve crosses each boundary using the current run's base XP", function()
  local db, p = profile()
  T.eq(R.threshold(10), 882)
  T.eq(R.threshold(30), 6322)
  for rank = 2, 130 do
    p.adventurerRank.xp = R.threshold(rank) - 1
    local info = R.summary(p)
    T.eq(info.rank, rank - 1)
    T.eq(info.xp, info.nextXp - 1)
    p.adventurerRank.xp = p.adventurerRank.xp + 1
    T.eq(R.summary(p).rank, rank)
  end
  p.adventurerRank.xp = 0
  local loss = finish(db, "defeat", 101)
  T.eq({ loss.xp, loss.adventurerRank.xp, loss.adventurerRank.rank }, { 50, 50, 2 })
  local win = finish(db, "victory", 160)
  T.eq({ win.xp, win.adventurerRank.xp, p.adventurerRank.xp }, { 340, 340, 390 })
end)

T.test("rest accrues across logout, carries fractional hours and caps at three runs", function()
  local db, p = profile()
  R.login(db, NOW + 10 * HOUR)
  T.eq(R.summary(p).restedRuns, 0)
  R.logout(db, NOW)
  R.login(db, NOW + 7 * HOUR)
  R.login(db, NOW + 8 * HOUR)
  T.eq(R.summary(p).restedRuns, 0)
  R.logout(db, NOW + 8 * HOUR)
  R.login(db, NOW + 9 * HOUR)
  T.eq(R.summary(p).restedRuns, 1)
  R.logout(db, NOW + 9 * HOUR)
  R.login(db, NOW + 8 * HOUR)
  T.eq(p.adventurerRank.rest, 8 * HOUR)
  R.logout(db, NOW + 9 * HOUR)
  R.login(db, nil)
  T.eq(p.adventurerRank.awaySince, NOW + 9 * HOUR)
  R.login(db, NOW + 50 * HOUR)
  T.eq(R.summary(p).restedRuns, 3)
end)

T.test("rested defeat and victory boost rank, team and camp once inside the run claim", function()
  local db, p = profile()
  local lead = p.collection[p.teams[1][1]]
  local bench = P.addCreature(p, "timber_wolf")
  R.logout(db, NOW)
  R.login(db, NOW + 16 * HOUR)
  local zero = finish(db, "defeat", 0)
  T.eq(zero.adventurerRank, nil)
  T.eq(R.summary(p).restedRuns, 2)
  local loss, _, run = finish(db, "defeat", 42)
  T.eq({ loss.xp, loss.adventurerRank.xp, loss.camp.xp }, { 31, 42, 9 })
  T.eq({ lead.level, lead.xp, p.collection[bench].xp }, { 2, 1, 9 })
  T.eq(R.summary(p).restedRuns, 1)
  db.run = run
  T.eq(G._finishRun(db, "defeat", {}), nil)
  T.eq(R.summary(p).restedRuns, 1)
  local win = finish(db, "victory", 160)
  T.eq({ win.xp, win.adventurerRank.xp, win.camp.xp }, { 510, 680, 153 })
  T.eq(R.summary(p).restedRuns, 0)
  local next = finish(db, "defeat", 42)
  T.eq({ next.xp, next.adventurerRank.xp }, { 21, 21 })
end)

T.test("crossed milestones pay once, outside weekly caps, and unlock saved team and supply operations", function()
  local db, p = profile()
  local oil = "frost_oil"
  p.bag[oil] = 3
  T.eq(#G.teams(db), 5)
  T.eq({ G.copyTeam(db, 1, 6) }, { false, "badTeam" })
  T.eq({ G.setLoadout(db, { oil, oil, oil }) }, { false, "tooMany" })
  p.economy = E.new()
  p.economy.week.used.world = E.CAPS.world
  local result, events = finish(db, "defeat", 2 * R.threshold(30))
  T.eq(E.balance(db), 6)
  T.eq(p.economy.week.used.world, E.CAPS.world)
  T.eq(result.adventurerRank, { from = 1, rank = 30, xp = 6322, rested = false, candles = 6, teams = 2, supplies = 1 })
  local rankUp
  for _, ev in ipairs(events) do if ev.type == "rankUp" then rankUp = ev end end
  T.eq(rankUp, { type = "rankUp", from = 1, rank = 30, candles = 6, teams = 2, supplies = 1 })
  T.eq(#G.teams(db), 7)
  T.ok(G.copyTeam(db, 1, 7))
  T.ok(G.setActiveTeam(db, 7))
  T.ok(G.setLoadout(db, { oil, oil, oil }))
  db = G.init(db)
  T.eq(db.profile.activeTeam, 7)
  T.eq(#db.profile.loadout, 3)
  T.eq(E.balance(db), 6)
  local nextRun = assert(G.startRun(db, "elwynn", 42))
  T.eq(#nextRun.supplies, 3)
  T.eq(#G.init(db).run.supplies, 3)
  db.run.earned.xp = 2 * (R.threshold(100) - R.threshold(30))
  local later = G._finishRun(db, "defeat", {})
  T.eq(later.adventurerRank.candles, 5)
  T.eq(E.balance(db), 11)
  T.eq(R.summary(db.profile).milestone, nil)
end)

T.test("legacy conversion uses distinct known clears, top five levels and extra recruits once", function()
  local db, p = profile()
  p.adventurerRank = nil
  p.dungeons.elwynn.clears, p.dungeons.elwynn.heroicClears = 100, 4
  p.dungeons.westfall = { clears = 1 }
  p.dungeons.future = { clears = 50 }
  P.addCreature(p, "timber_wolf")
  for _, e in pairs(p.collection) do e.level = 10 end
  P.addCreature(p, "kobold_miner")
  db = G.init(db)
  local rank = R.summary(db.profile).rank
  T.eq(p.adventurerRank.xp, 650 * 2 + 350 + 15 * 5 * 9 + 30)
  local log = E.summary(db).log
  T.eq(#log, 1)
  T.eq({ log[1].source, log[1].amount, log[1].detail }, { "rankWelcome", 3, tostring(rank) })
  T.eq(#E.summary(G.init(db)).log, 1)
  T.eq(db.version, ns.Save.CURRENT)
end)

T.test("malformed optional rank fields are repaired without paying milestones on reload", function()
  local db, p = profile()
  p.adventurerRank = { xp = "bad", rest = math.huge, awaySince = -3 }
  G.init(db)
  T.eq(p.adventurerRank, { xp = 0, rest = 0 })
  T.eq(E.balance(db), 0)
  p.adventurerRank = { xp = tostring(R.threshold(20)), rest = 999999 }
  G.init(db)
  T.eq(R.summary(p).restedRuns, 3)
  T.eq(P.loadoutMax(p), 3)
  T.eq(E.balance(db), 0)
end)
