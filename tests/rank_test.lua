local T, ns = ...
local G, P, R, E = ns.Game, ns.Profile, ns.Rank, ns.Economy
local HOUR = 3600
local NOW = 1795017600

local function profile()
  local db = G.init(nil)
  G.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  T.openStages(db.profile) -- #64: these runs play Elwynn's main stage, so its lead-up stages are cleared first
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
  -- #83: n x (50 + 90 x (n - 1)), n = rank - 1 (882 and 6,322 before).
  T.eq(R.threshold(10), 6930)
  T.eq(R.threshold(30), 74530)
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
  T.eq(result.adventurerRank, { from = 1, rank = 30, xp = R.threshold(30), rested = false, candles = 6, teams = 2, supplies = 1 })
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
  T.eq(E.balance(db), 12) -- includes the Rank 50 Feat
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
  -- The legacy EXP is counted on the v12 curve and moved onto #83's at the same rank and share (Rank.fromV12).
  T.eq(p.adventurerRank.xp, (R.fromV12(650 * 2 + 350 + 15 * 5 * 9 + 30)))
  T.eq(rank, select(2, R.fromV12(2355)))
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

------------------------------------------------------------------------ with stages (#64, integrated)

T.test("a lead-up stage run feeds Rank with its own XP, first clear included, and spends Rested like any run", function()
  local db = G.init(nil)
  G.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  local run = assert(G.startRun(db, "elwynn", 42, { stage = "northshire" }))
  T.eq(run.stage, "northshire")
  run.earned.xp = 40
  local rested = ns.Util.deepCopy(db)
  rested.profile.adventurerRank.rest = 8 * HOUR
  local plain = G._finishRun(db, "victory", {})
  local base = plain.xp
  T.ok(plain.stage == "northshire" and plain.firstClear, "the stage's first clear")
  T.ok(base > 40, "the stage's boss and first-clear XP count")
  T.eq({ plain.adventurerRank.xp, db.profile.adventurerRank.xp }, { base, base })
  local boosted = G._finishRun(rested, "victory", {})
  T.eq({ boosted.xp, boosted.adventurerRank.xp, boosted.adventurerRank.rested }, { base + math.floor(base / 2), 2 * base, true })
  T.eq(R.summary(rested.profile).restedRuns, 0)
end)

T.test("Welcome back counts a cleared dungeon once: v10's back-filled stage records add nothing", function()
  local db, p = profile()
  p.adventurerRank = nil
  p.dungeons.elwynn.clears = 1
  local withStages = G.init(ns.Util.deepCopy(db)) -- the stage records T.openStages wrote, as Save v10 back-fills them
  for _, prog in pairs(p.dungeons) do prog.stages = nil end
  local without = G.init(ns.Util.deepCopy(db))
  -- A kobold starter's four level-1 creatures add no legacy EXP, so the grant is the Elwynn clear's 650 alone (v12 units,
  -- moved onto #83's curve by Rank.fromV12).
  local creatures = 0
  T.eq(withStages.profile.adventurerRank.xp, (R.fromV12(650 + creatures)))
  T.eq(without.profile.adventurerRank.xp, withStages.profile.adventurerRank.xp)
  -- A v9 save: the migration marks Elwynn's stages cleared and the grant still counts Elwynn once.
  db.version = 9
  local migrated = G.init(ns.Util.deepCopy(db))
  T.eq(migrated.profile.dungeons.elwynn.stages.northshire, { clears = 0, backfilled = true })
  T.eq(migrated.profile.adventurerRank.xp, (R.fromV12(650 + creatures)))
  -- Lead-up stages cleared without the main stage count nothing either.
  p.dungeons.elwynn.clears = 0
  p.dungeons.elwynn.stages = { northshire = { clears = 3 }, fargodeep = { clears = 1 } }
  T.eq(G.init(ns.Util.deepCopy(db)).profile.adventurerRank.xp, (R.fromV12(creatures)))
end)

T.test("the rank milestones pay the 11 one-time Candles DESIGN.md counts", function()
  local candles = 0
  for _, m in ipairs(R.MILESTONES) do candles = candles + m.candles end
  T.eq(candles, 11)
  local f = assert(io.open("docs/DESIGN.md", "r"))
  local text = f:read("*a")
  f:close()
  T.ok(text:find("11 from rank milestones", 1, true), "DESIGN.md's one-time total names the rank share")
  -- 71 before wave 4, #69's 19 (Ragefire Chasm and the Stockade), #76's 10 (Wailing Caverns), #77's 10 (Razorfen Kraul),
  -- #67's daily Candles, #68's Feats and the zones (#70's, and #77's Durotar and the Barrens), #85's 35 (the Scarlet
  -- Monastery: four first clears, sixteen medals, seven lead-up stages) and #86's 20 (Razorfen Downs and Uldaman: two first
  -- clears, eight medals, six lead-up stages).
  -- #91 adds 20 like #86 (Zul'Farrak and Maraudon).
  T.eq(tonumber(text:match("hold (%d+) Candles once")),
    71 + 19 + 10 + 10 + 35 + 20 + 20 + 21 + ns.Daily.oneTimeCandles() + ns.Feats.candleTotal() + ns.Zones.oneTimeCandles()) -- #92: 21
end)

------------------------------------------------------------------------ #100: the welcome-back grant carries its time

-- A save from before the rank record, whose Candle ledger last saw a clock 14 days before this login.
local function welcomeSave()
  local db, p = profile()
  p.adventurerRank = nil
  p.dungeons.elwynn.clears = 100
  p.dungeons.westfall = { clears = 1 }
  local old = NOW - 14 * 24 * HOUR
  E.grantMilestone(p, "feat", 1, "old", old) -- an older earning: its time is the ledger's clock
  return db, p, old
end

local function welcomeEntry(db)
  for _, entry in ipairs(E.summary(db).log) do
    if entry.source == "rankWelcome" then return entry end
  end
end

T.test("#100: the welcome-back Candles are stamped with the first login's time, not the ledger's last clock", function()
  local db, p, old = welcomeSave()
  db = G.init(db)
  local entry = welcomeEntry(db)
  T.ok(entry and entry.amount > 0, "the welcome grant is paid")
  T.eq(entry.t, old, "paid before the session has a clock: the ledger's last time")
  T.ok(p.adventurerRank.stamp ~= nil, "the rank record keeps the entry to stamp")
  R.login(db, NOW) -- no awaySince: the stamp does not wait for the Rested check
  T.eq(welcomeEntry(db).t, NOW + 0.0)
  T.eq(p.adventurerRank.stamp, nil, "stamped once")
  T.eq(ns.Describe.currencyLines(E.summary(db, NOW), NOW)[3].text, "Recent (latest " .. ns.Describe.ago(NOW, NOW) .. ")")
  -- A later login leaves it as it was.
  R.login(db, NOW + 5 * HOUR)
  T.eq(welcomeEntry(db).t, NOW + 0.0)
  -- The other entries keep their own times.
  local feat
  for _, e in ipairs(E.summary(db).log) do if e.source == "feat" then feat = e end end
  T.eq(feat.t, old)
end)

T.test("#100: the stamp survives a reload without a clock, and a bad or missing entry is dropped quietly", function()
  local db = welcomeSave()
  db = G.init(db)
  R.login(db, nil)
  db = G.init(db) -- a reload before any clocked login: paid once, the marker kept
  local n = 0
  for _, e in ipairs(E.summary(db).log) do if e.source == "rankWelcome" then n = n + 1 end end
  T.eq(n, 1)
  T.ok(db.profile.adventurerRank.stamp ~= nil)
  R.login(db, NOW)
  T.eq(welcomeEntry(db).t, NOW + 0.0)
  -- A marker whose entry has left the ledger, or a broken one, changes nothing and is cleared.
  db.profile.adventurerRank.stamp = 999999
  R.login(db, NOW + HOUR)
  T.eq(db.profile.adventurerRank.stamp, nil)
  T.eq(welcomeEntry(db).t, NOW + 0.0)
  db.profile.adventurerRank.stamp = "x"
  db = G.init(db)
  T.eq(db.profile.adventurerRank.stamp, nil)
end)
