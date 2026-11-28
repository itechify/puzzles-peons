local T, ns = ...
-- #93: Ranking Tournaments. The week number and the weekly dungeon, the team rule, the score and grades, the grade
-- prizes inside the weekly Candle cap, a fake guild and friends sending scores over the wire, the board and the week's
-- end with the player's place (1.0: it pays nothing), hidden players, and a run that crosses the reset.
local Game, Board, Tour, Economy = ns.Game, ns.Board, ns.Tournament, ns.Economy

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local WEEK = 604800
-- Tuesday 2025-11-25 12:00 UTC: three hours before the fallback weekly reset, Tuesday 15:00 UTC.
local NOW = 1764072000
local ENDS = 1764082800

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  for _, e in pairs(db.profile.collection) do e.level = 25 end
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 1 }
  return db
end

local function winFloor(db, clock)
  local alive = {}
  for _, e in ipairs(db.run.enemies) do if not e.dead then alive[#alive + 1] = e end end
  for i, e in ipairs(alive) do
    if i == 1 then e.hp, e.def, e.status = 1, 0, {} else e.dead, e.hp = true, 0 end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH, clock)
end

local function winRun(db, clock, seed, finishClock)
  local run, why = Game.startRun(db, "tournament", seed or 5, { now = clock })
  assert(run, why)
  while db.run do winFloor(db, finishClock or clock) end
  return db.lastResult
end

local function candles(result, source)
  local n = 0
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if g.source == source then n = n + g.amount end
  end
  return n
end

local function stats(score)
  -- A win whose score is exactly `score` when score is a multiple of 40 below 960: speed points only.
  return { turns = 24 - math.floor(score / 40), bestCombo = 0, totalDamage = 0, hp = 0, maxHp = 100 }
end

local function fakeRun(week) return { tournament = { week = week, rule = Tour.build(week).rule.id }, dungeon = "tournament" } end

-- A clock inside the first week from NOW whose rule the profile's team meets.
local function openNow(db)
  for i = 0, 60 do
    local t = NOW + i * WEEK
    if Tour.teamAllowed(Tour.build(Tour.week(nil, t).id).rule.id, ns.Run.teamMembers(db.profile)) then return t end
  end
  error("no week the team may enter")
end

------------------------------------------------------------------------ the week

T.test("the week number: the Tuesday 15:00 UTC grid, the same with or without the client's reset, and fmtInt on the wire", function()
  local id = Tour.weekNumber(ENDS)
  T.eq(id, math.floor((ENDS - Tour.WEEK_OFFSET) / WEEK + 0.5))
  T.eq(Tour.week(nil, NOW).id, id, "no hint: Economy's fallback reset")
  T.eq(Tour.week(nil, { now = NOW, weekEnds = ENDS }).id, id, "the client's own reset")
  -- An EU-style reset (Wednesday 07:00 UTC, 16 hours later) and an earlier one both land on the same number.
  T.eq(Tour.week(nil, { now = NOW, weekEnds = ENDS + 16 * 3600 }).id, id)
  T.eq(Tour.week(nil, { now = NOW, weekEnds = ENDS - 20 * 3600 }).id, id)
  T.eq(Tour.week(nil, NOW + WEEK).id, id + 1)
  T.eq(Tour.week(nil, nil), nil, "no clock, no week")
  T.eq(Tour.encodeRequest(id + 0.0), "Q:1:" .. string.format("%d", id), "a float week is written as a whole number")
end)

T.test("the weekly dungeon: the same for everyone, five floors, valid enemies, changes week to week", function()
  local a, b = Tour.build(2970), Tour.build(2970)
  T.eq(a, b)
  -- A fixed week against a literal, so a change to the draw (or a 5.3 float) shows here.
  local w = Tour.build(2970)
  T.eq({ w.themes[1].key, w.themes[2].key, w.elite, w.boss, w.rule.id, w.floors[5].adds[1] },
    { "defias", "riverpaw", "commander_springvale", "wolf_master_nandos", "open", "coastal_elemental" })
  local seen = {}
  for week = 2960, 3000 do
    local x = Tour.build(week)
    T.eq(#x.floors, Tour.FLOORS)
    T.ok(x.themes[1] ~= x.themes[2], "two different themes")
    for _, f in ipairs(x.floors) do
      for _, k in ipairs(f.pool or {}) do T.ok(ns.Enemies[k], "pool enemy " .. k) end
      for _, k in ipairs(f.adds or {}) do T.ok(ns.Enemies[k], "add " .. k) end
      if f.boss then T.ok(ns.Enemies[f.boss], "boss " .. f.boss) end
      if f.elite then T.ok(ns.Enemies[f.elite], "elite " .. f.elite) end
    end
    seen[x.boss .. x.rule.id .. x.themes[1].key] = true
    T.ok(x.rule.id == "open" or ns.Progression.RESTRICTIONS[x.rule.id], "rule " .. x.rule.id)
  end
  local n = 0
  for _ in pairs(seen) do n = n + 1 end
  T.ok(n >= 30, "41 weeks give many different dungeons (" .. n .. ")")
  -- Neighbouring weeks do not share their first theme by habit.
  local firsts = {}
  for week = 2960, 2969 do firsts[Tour.build(week).themes[1].key] = true end
  local k = 0
  for _ in pairs(firsts) do k = k + 1 end
  T.ok(k >= 5, "ten weeks open with at least five different themes (" .. k .. ")")
end)

-- Wave 10 (the lead's call): One family is out of the rotation. Its weeks won S grades 5% of the time against 13% in open
-- weeks. #95: No Frost and No Shadow left too (S 4% and 6% against 12% on the same ten weeks); No Fire and No healers stay
-- (12% and 11%), and open weeks still come one in three.
T.test("#95: the rule rotation is open, No Fire and No healers; never One family, No Frost or No Shadow", function()
  local ids = {}
  for _, r in ipairs(ns.TournamentRules) do
    ids[#ids + 1] = r.id
    T.ok(r.id == "open" or ns.Progression.RESTRICTIONS[r.id], "a Restricted medal's rule: " .. r.id)
  end
  T.eq(ids, { "open", "noFire", "noHealers" })
  local count = {}
  for week = 2600, 3640 do
    local id = Tour.build(week).rule.id
    count[id] = (count[id] or 0) + 1
  end
  for _, id in ipairs({ "oneFamily", "noFrost", "noShadow" }) do T.eq(count[id], nil, "twenty years of weeks without " .. id) end
  for _, id in ipairs({ "open", "noFire", "noHealers" }) do
    T.ok((count[id] or 0) > 1041 / 4 and count[id] < 1041 * 0.42, id .. " comes about one week in three (" .. count[id] .. " of 1041)")
  end
end)

T.test("every listed enemy exists, and the dungeon is off the chain with no medals, Heroic or first-clear pay", function()
  for _, pool in ipairs(ns.TournamentPools) do
    for _, k in ipairs(pool.pool) do T.ok(ns.Enemies[k], k) end
  end
  for _, k in ipairs(ns.TournamentElites) do T.ok(ns.Enemies[k], k) end
  for _, k in ipairs(ns.TournamentBosses) do T.ok(ns.Enemies[k] and ns.Enemies[k].boss, k) end
  local d = ns.Dungeons.tournament
  for _, k in ipairs(ns.DungeonOrder) do T.ok(k ~= "tournament") end
  T.eq({ d.medals, d.heroic, d.unlock, d.ranked, d.rewards.firstClearXp, d.rewards.firstClearGold }, {})
  T.eq(Tour.MAX_SCORE, 2400)
end)

------------------------------------------------------------------------ playing it

T.test("opening and the rule: locked before Shadowfang, no clock refused, a rule breaker refused", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  T.eq(select(2, Game.startRun(db, "tournament", 1, { now = NOW })), "tournamentLocked")
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 1 }
  T.eq(select(2, Game.startRun(db, "tournament", 1, {})), "noClock")
  -- Find a No Fire week and bring the Kobold squad (a Fire leader).
  local week
  for w = 2900, 3100 do if Tour.build(w).rule.id == "noFire" then week = w break end end
  T.ok(week, "some week is No Fire")
  local clock = { now = NOW + (week - Tour.week(nil, NOW).id) * WEEK }
  T.eq(Tour.week(nil, clock).id, week)
  T.eq(select(2, Game.startRun(db, "tournament", 1, { now = clock })), "tournamentRule")
  local ok, offenders = Tour.teamAllowed("noFire", ns.Run.teamMembers(db.profile))
  T.eq(ok, false)
  T.ok(#offenders >= 1)
  T.eq(Tour.teamAllowed("open", {}), true)
end)

T.test("a run: reshaped enemies that never recruit, scored on the Proving Grounds' formula, no first-clear Candle", function()
  local db = newDb()
  local START = openNow(db)
  local week = Tour.week(nil, START).id
  local rule = Tour.build(week).rule.id
  local run = assert(Game.startRun(db, "tournament", 7, { now = START }))
  T.eq(run.tournament, { week = week, rule = rule, draw = Tour.DRAW }) -- #101: the draw rides along
  T.eq(run.floors, 5)
  local shape = ns.TournamentShape[1]
  local total = 0
  for _, e in ipairs(run.enemies) do
    T.eq(e.recruit, nil)
    total = total + e.maxHp
  end
  T.near(total / #run.enemies, shape.hp, shape.hp * 0.45, "floor 1 averages near its shape")
  while db.run do winFloor(db, START) end
  local r = db.lastResult
  T.eq(r.result, "victory")
  T.ok(r.tournament and r.tournament.score, "scored")
  T.eq(r.tournament.week, week)
  T.eq(candles(r, "firstClear"), 0)
  local _, score = ns.Ranked.parts({ turns = r.turns, bestCombo = r.recap.bestCombo, totalDamage = r.recap.totalDamage,
    hp = r.hp, maxHp = r.maxHp })
  T.eq(r.tournament.score, score)
  T.eq(db.profile.tournament.best, score)
  T.eq(db.profile.tournament.week, week)
end)

T.test("the boss floor: the boss and its add take the floor's numbers", function()
  local db = newDb()
  for w = 2900, 3100 do
    local x = Tour.build(w)
    if Tour.teamAllowed(x.rule.id, ns.Run.teamMembers(db.profile)) then
      local clock = NOW + (w - Tour.week(nil, NOW).id) * WEEK
      assert(Game.startRun(db, "tournament", 3, { now = clock }))
      for _ = 1, 4 do winFloor(db, clock) end
      local s = ns.TournamentShape[5]
      T.eq(db.run.floor, 5)
      for _, e in ipairs(db.run.enemies) do
        if e.key == x.boss then T.eq({ e.maxHp, e.atk }, { s.bossHp, s.bossAtk }) end
        T.eq(e.recruit, nil)
      end
      Game.abandonRun(db)
      return
    end
  end
  error("no open week")
end)

T.test("a run that crosses the reset plays and scores the week it began in, also after a reload", function()
  local db = newDb()
  local START = openNow(db)
  local week = Tour.week(nil, START).id
  assert(Game.startRun(db, "tournament", 9, { now = START }))
  winFloor(db, START)
  -- Next week's dungeon is installed (the Home card), then the run goes on: its own week comes back.
  Tour.install(week + 1)
  T.eq(ns.Run.validate(db.run), true)
  local floor2 = Tour.build(week).floors[2].pool
  local copy = ns.Util.deepCopy(db)
  local later = START + WEEK
  while db.run do winFloor(db, later) end
  T.eq(db.lastResult.tournament.week, week)
  T.eq(ns.Stages.floors({ dungeon = "tournament", tournament = { week = week } })[2].pool, floor2)
  -- The saved copy (a /reload in the new week) carries on the same dungeon.
  local saved = ns.Save.migrate(copy)
  Tour.install(week + 1)
  T.eq(ns.Run.validate(saved.run), true)
  T.eq(ns.Stages.floors(saved.run)[2].pool, floor2)
end)

T.test("a continued run is not scored", function()
  local db = newDb()
  local res = Tour.record(db, fakeRun(Tour.week(nil, NOW).id), { turns = 3, bestCombo = 5, totalDamage = 9000, hp = 10,
    maxHp = 10, continues = 1 }, NOW)
  T.eq(res.continued, true)
  T.eq(res.score, nil)
  T.eq(db.profile.tournament, nil)
end)

T.test("a new week heard during a tournament run waits: the run scores its own week, the next look closes it", function()
  local db = newDb()
  local START = openNow(db)
  local week = Tour.week(nil, START).id
  Tour.settle(db, START)
  assert(Game.startRun(db, "tournament", 11, { now = START }))
  winFloor(db, START)
  -- A guildmate's message of the next week arrives (TournamentNet settles first): the week stays open for the run.
  T.eq(#Tour.settle(db, START + WEEK), 0)
  T.eq(db.profile.tournament.week, week)
  while db.run do winFloor(db, START + WEEK) end
  local r = db.lastResult.tournament
  T.eq({ r.week, r.late }, { week, nil })
  T.ok(r.score, "scored for its own week")
  -- With the run over, the next look closes the week.
  local evs = Tour.settle(db, START + WEEK)
  T.eq(evs[1] and evs[1].week, week)
  T.eq(db.profile.tournament.week, week + 1)
end)

T.test("a tie for first counts as first", function()
  local db = newDb()
  local week = Tour.week(nil, NOW).id
  Tour.record(db, fakeRun(week), { turns = 4, bestCombo = 5, totalDamage = 20000, hp = 90, maxHp = 100 }, NOW)
  local mine = db.profile.tournament.best
  for i, s in ipairs({ mine, 1000, 1100, 1200 }) do Tour.hear(db.profile, week, "peer" .. i, "Peer " .. i, s, nil, "guild", NOW) end
  local evs = Tour.settle(db, NOW + WEEK)
  T.eq({ evs[1].place, evs[1].of }, { 1, 5 })
end)

-- Plays the floor `n` of a week: wins the floors before it, then lets its enemies act through their whole pattern, past
-- their HP thresholds, with the team kept alive. Returns the keys of the enemies that acted.
local function exercise(week, n)
  local db = newDb()
  local t = NOW + (week - Tour.week(nil, NOW).id) * WEEK
  local rule = Tour.build(week).rule.id
  if not Tour.teamAllowed(rule, ns.Run.teamMembers(db.profile)) then return nil end
  assert(Game.startRun(db, "tournament", 13, { now = t }))
  for _ = 1, n - 1 do winFloor(db, t) end
  local run = db.run
  T.eq(run.floor, n)
  local acted = {}
  for e_i, e in ipairs(run.enemies) do
    e.hp, e.maxHp = 1000000, 1000000
    acted[#acted + 1] = e.key
  end
  for turn = 1, 10 do
    if not db.run then break end
    db.run.maxHp, db.run.hp = 10000000, 10000000
    if turn == 5 then for _, e in ipairs(db.run.enemies) do if not e.dead then e.hp = math.floor(e.maxHp * 0.3) end end end
    db.run.board = Board.fromRows(TUTORIAL_BOARD)
    Game.submitMove(db, TUTORIAL_PATH, t)
  end
  T.ok(db.run ~= nil and db.run.floor == n, "the floor is still being played")
  Game.abandonRun(db)
  return acted
end

T.test("every boss, elite and pool enemy acts through its pattern and thresholds under the tournament's shape", function()
  local want = {}
  for _, k in ipairs(ns.TournamentBosses) do want[k] = 5 end
  for _, k in ipairs(ns.TournamentElites) do want[k] = 3 end
  for _, pool in ipairs(ns.TournamentPools) do for _, k in ipairs(pool.pool) do want[k] = want[k] or 0 end end
  local seen = {}
  local week0 = Tour.week(nil, NOW).id
  for week = week0, week0 + 400 do
    local w = Tour.build(week)
    -- A week is worth playing when it has a boss, an elite or a theme not yet seen.
    local new = not seen[w.boss] or not seen[w.elite]
    for _, th in ipairs(w.themes) do for _, k in ipairs(th.pool) do new = new or not seen[k] end end
    if new then
      for _, n in ipairs({ 1, 2, 3, 5 }) do
        for _, k in ipairs(exercise(week, n) or {}) do seen[k] = true end
      end
    end
    local done = true
    for k in pairs(want) do if not seen[k] then done = false end end
    if done then break end
  end
  local missing = {}
  for k in pairs(want) do if not seen[k] then missing[#missing + 1] = k end end
  table.sort(missing)
  T.eq(missing, {}, "enemies never exercised")
end)

------------------------------------------------------------------------ grades and prizes

T.test("grades by fixed thresholds; each grade's prize once a week, lower grades filled in; two Candles at most", function()
  local db = newDb()
  local week = Tour.week(nil, NOW).id
  local run = fakeRun(week)
  T.eq(Tour.gradeFor(2015).id, "S")
  T.eq(Tour.gradeFor(2014).id, "A")
  T.eq(Tour.gradeFor(1650).id, "B")
  T.eq(Tour.gradeFor(0).id, "C")
  local before = Economy.balance(db)
  -- A C win: 4 Commendations.
  local r1 = Tour.record(db, run, stats(400), NOW)
  T.eq({ r1.grade, r1.commendations, r1.candles }, { "C", 4, 0 })
  -- A straight S (speed alone cannot reach it: use the parts directly).
  local s = { turns = 1, bestCombo = 8, totalDamage = 40000, hp = 100, maxHp = 100 }
  local r2, evs = Tour.record(db, run, s, NOW)
  T.eq(r2.grade, "S")
  T.eq(r2.commendations, 16 + 12 + 8)
  T.eq(r2.candles, 2)
  T.eq(r2.champion, true)
  T.eq(#evs >= 2, true)
  T.eq(Economy.balance(db), before + 2)
  T.eq(db.profile.commendations, 4 + 36)
  T.eq(db.profile.tournament.champion, 1)
  -- Again in the same week: nothing.
  local r3 = Tour.record(db, run, s, NOW + 60)
  T.eq({ r3.commendations, r3.candles, r3.champion, #r3.prizes }, { 0, 0, nil, 0 })
  T.eq(r3.best, nil)
  -- The weekly family cap is the whole of it.
  T.eq(Economy.CAPS.tournament, 2)
  -- Next week pays again, and the title counts a second week.
  local r4 = Tour.record(db, fakeRun(week + 1), s, NOW + WEEK)
  T.eq({ r4.candles, r4.commendations, r4.champion }, { 2, 40, true })
  T.eq(db.profile.tournament.champion, 2)
  T.eq(ns.Describe.currencySource({ source = "tournament", detail = "tournament:S" }), "Tournament grade S")
end)

T.test("a Candle the cap or a missing clock withheld is paid by a later win that week", function()
  local db = newDb()
  local week = Tour.week(nil, NOW).id
  local s = { turns = 1, bestCombo = 8, totalDamage = 40000, hp = 100, maxHp = 100 }
  local r1 = Tour.record(db, fakeRun(week), s, nil)
  T.eq(r1.candles, 0)
  T.eq(r1.commendations, 40)
  T.eq(db.profile.tournament.candled, {})
  local r2 = Tour.record(db, fakeRun(week), s, NOW)
  T.eq({ r2.candles, r2.commendations }, { 2, 0 })
end)

------------------------------------------------------------------------ the wire and the board

T.test("the wire: encode and decode, every bad message dropped with a reason, the grade never read", function()
  local week = 2970
  T.eq(Tour.encodeScore(week, 1888, 3), "S:1:2970:1888:c3")
  T.eq(Tour.encodeScore(week, 1888), "S:1:2970:1888:")
  T.eq({ Tour.decode("S:1:2970:1888:c3") }, { "score", { week = 2970, score = 1888, champ = 3 } })
  T.eq({ Tour.decode("S:1:2970:1888:") }, { "score", { week = 2970, score = 1888 } })
  T.eq({ Tour.decode("S:1:2970:1888:c3,zz9,A") }, { "score", { week = 2970, score = 1888, champ = 3 } }, "unknown parts ignored")
  T.eq({ Tour.decode("Q:1:2970") }, { "request", { week = 2970 } })
  T.eq({ Tour.decode("S:1:2970:2401:") }, { nil, "badScore" })
  T.eq({ Tour.decode("S:2:2970:100:") }, { nil, "version" })
  T.eq({ Tour.decode("S:1:2970:-5:") }, { nil, "malformed" })
  T.eq({ Tour.decode("S:1:2970:1e3:") }, { nil, "malformed" })
  T.eq({ Tour.decode("S:1:29700000:10:") }, { nil, "malformed" })
  T.eq({ Tour.decode("S:1:2970:10:|cffff0000x") }, { nil, "malformed" })
  T.eq({ Tour.decode("H:1:hogger:5:0:") }, { nil, "malformed" })
  T.eq({ Tour.decode(string.rep("S", 300)) }, { nil, "tooLong" })
  T.eq({ Tour.decode(nil) }, { nil, "notString" })
  T.eq(Tour.encodeScore(week, 2401), nil)
end)

T.test("a fake guild and friends send scores: the board ranks them, keeps the best, drops the wrong week", function()
  local db = newDb()
  local p = db.profile
  local week = Tour.week(nil, NOW).id
  Tour.settle(db, NOW)
  local peers = {
    { "Gromm Stonebreaker", 1900, "guild" }, { "Alda", 2050, "friend" }, { "Kessa Ironvein", 1700, "guild" },
    { "Brik", 1500, "guild" }, { "Mira-OtherRealm", 1990, "friend" },
  }
  for _, peer in ipairs(peers) do
    -- The sender encodes as the addon would; the receiver decodes and files it.
    local text = Tour.encodeScore(week, peer[2], peer[1] == "Alda" and 2 or nil)
    local kind, msg = Tour.decode(text)
    T.eq(kind, "score")
    T.eq(Tour.hear(p, week, ns.Helpers.normName(peer[1]), peer[1], msg.score, msg.champ, peer[3], NOW), true)
  end
  -- An older, lower message from Alda does not lower her score; a higher one raises it.
  T.eq({ Tour.hear(p, week, "alda", "Alda", 1000, nil, "friend", NOW) }, { false, "notBetter" })
  T.eq(Tour.hear(p, week, "alda", "Alda", 2100, 2, "friend", NOW), true)
  T.eq({ Tour.hear(p, week + 1, "zed", "Zed", 2000, nil, "guild", NOW) }, { false, "notThisWeek" })
  T.eq({ Tour.hear(p, week, "zed", "Zed", 9999, nil, "guild", NOW) }, { false, "badScore" })
  T.eq({ Tour.hear(p, week, "|r", "|r", 100, nil, "guild", NOW) }, { false, "badSender" })
  -- Our own score: 1950.
  Tour.record(db, fakeRun(week), { turns = 1, bestCombo = 6, totalDamage = 10000, hp = 50, maxHp = 100 }, NOW)
  local mine = p.tournament.best
  local rows, place, n = Tour.standings(p, "Me")
  T.eq(n, 6)
  T.eq(rows[1].name, "Alda")
  T.eq(rows[1].champ, 2)
  local expected = 1
  for _, peer in ipairs(peers) do if (peer[1] == "Alda" and 2100 or peer[2]) > mine then expected = expected + 1 end end
  T.eq(place, expected)
  T.eq(rows[place].me, true)
  T.eq(rows[1].grade, "S")
  -- The board survives a save round trip (a /reload).
  local saved = ns.Save.migrate(ns.Util.deepCopy(db))
  T.eq(saved.profile.tournament.board, p.tournament.board)
  T.eq(Tour.encodeOwn(p, week), Tour.encodeScore(week, mine, p.tournament.champion))
end)

T.test("the board keeps at most 50 names: a lower score than the lowest is not filed, a higher one replaces it", function()
  local db = newDb()
  local p = db.profile
  local week = Tour.week(nil, NOW).id
  for i = 1, Tour.BOARD_MAX do T.eq(Tour.hear(p, week, "p" .. i, "P" .. i, 1000 + i, nil, "guild", NOW), true) end
  T.eq({ Tour.hear(p, week, "late", "Late", 1001, nil, "guild", NOW) }, { false, "full" })
  T.eq(Tour.hear(p, week, "late", "Late", 1500, nil, "guild", NOW), true)
  T.eq(p.tournament.board.p1, nil)
  local n = 0
  for _ in pairs(p.tournament.board) do n = n + 1 end
  T.eq(n, Tour.BOARD_MAX)
end)

------------------------------------------------------------------------ the week's end

T.test("the week's end: the place is kept and nothing is paid for it (1.0)", function()
  local function board(db, scores, week)
    for i, s in ipairs(scores) do Tour.hear(db.profile, week, "peer" .. i, "Peer " .. i, s, nil, "guild", NOW) end
  end
  local week = Tour.week(nil, NOW).id
  local best = { turns = 1, bestCombo = 8, totalDamage = 40000, hp = 100, maxHp = 100 }
  -- First of five.
  local db = newDb()
  Tour.record(db, fakeRun(week), best, NOW)
  board(db, { 1500, 1600, 1700, 1800 }, week)
  local gold, comm = db.profile.gold, db.profile.commendations
  local evs = Tour.settle(db, NOW + WEEK)
  T.eq(evs[1].type, "tournamentSettled")
  T.eq({ evs[1].place, evs[1].of, evs[1].bonus, evs[1].gold }, { 1, 5, nil, nil })
  T.eq(db.profile.gold, gold, "first place pays no gold")
  T.eq(db.profile.commendations, comm, "nor Commendations")
  T.eq(ns.TournamentTop, nil, "the bonus table is gone")
  T.eq(db.profile.tournament.last.bonus, nil)
  T.eq(db.profile.tournament.week, week + 1)
  T.eq(db.profile.tournament.board, {})
  T.eq(db.profile.tournament.last.place, 1)
  T.eq(db.profile.tournament.champion, 1, "the title count stays")
  -- Settling again changes nothing.
  T.eq(#Tour.settle(db, NOW + WEEK + 60), 0)
  T.eq(db.profile.gold, gold)
  -- Four entries.
  local db2 = newDb()
  Tour.record(db2, fakeRun(week), best, NOW)
  board(db2, { 1500, 1600, 1700 }, week)
  local e2 = Tour.settle(db2, NOW + WEEK)
  T.eq({ e2[1].place, e2[1].of, e2[1].bonus }, { 1, 4, nil })
  -- Second of six.
  local db3 = newDb()
  Tour.record(db3, fakeRun(week), best, NOW)
  board(db3, { 1500, 1600, 1700, 1800, 2400 }, week)
  local e3 = Tour.settle(db3, NOW + WEEK)
  T.eq({ e3[1].place, e3[1].of, e3[1].bonus }, { 2, 6, nil })
  -- A clock that goes back a week reopens nothing.
  T.eq(#Tour.settle(db3, NOW), 0)
  T.eq(db3.profile.tournament.week, week + 1)
end)

T.test("a win whose week was already closed is not scored", function()
  local db = newDb()
  local week = Tour.week(nil, NOW).id
  Tour.settle(db, NOW + WEEK)
  local res = Tour.record(db, fakeRun(week), stats(400), NOW + WEEK)
  T.eq(res.late, true)
  T.eq(res.score, nil)
end)

------------------------------------------------------------------------ repair

T.test("repair: bad fields dropped, the board re-validated and capped, an old save without the field untouched", function()
  local t = Tour.repair({ week = 2970.0, best = 99999, grade = "Z", wins = -3, claimed = { S = true, [3] = true, A = "yes" },
    champion = 5, board = {
      ["gromm-stonebreaker"] = { name = "|cffff0000Gromm|r", score = 1900, via = "friend" },
      ["Bad Key"] = { name = "x", score = 100 },
      bob = { name = "Bob", score = 5000 },
      ann = "nope",
    }, last = { week = 2969, score = 1800, grade = "A", place = 1, of = 6, bonus = true, gold = 300 } })
  T.eq(t.week, 2970)
  T.eq(t.best, nil)
  T.eq(t.grade, nil)
  T.eq(t.wins, 0)
  T.eq(t.claimed, { S = true })
  T.eq(t.champion, 5)
  T.eq(t.board, { ["gromm-stonebreaker"] = { name = "Gromm", score = 1900, via = "friend" } })
  T.eq(t.last.place, 1)
  T.eq({ t.last.bonus, t.last.gold }, { true, 300 }, "a week paid before 1.0 keeps its line")
  T.eq(t.hidden, nil, "a save without hidden players has none")
  T.eq(Tour.repair({ best = 10 }), nil, "no week, nothing kept")
  T.eq(Tour.repair("x"), nil)
  local db = ns.Save.migrate(ns.Util.deepCopy(newDb()))
  T.eq(db.profile.tournament, nil)
end)

------------------------------------------------------------------------ hidden players (1.0)

T.test("hide: the entry goes, the place and count follow, later scores are dropped, yourself cannot be hidden", function()
  local db = newDb()
  local week = Tour.week(nil, NOW).id
  Tour.record(db, fakeRun(week), { turns = 4, bestCombo = 5, totalDamage = 20000, hp = 90, maxHp = 100 }, NOW)
  local mine = db.profile.tournament.best
  Tour.hear(db.profile, week, "cheat-realm", "Cheat", Tour.MAX_SCORE, nil, "guild", NOW)
  Tour.hear(db.profile, week, "ann-realm", "Ann", mine - 1, nil, "guild", NOW)
  local _, place, of = Tour.standings(db.profile, "Me")
  T.eq({ place, of }, { 2, 3 })
  T.eq({ Game.hideTournamentPlayer(db, "cheat-realm", "Cheat") }, { true })
  T.eq(db.profile.tournament.board["cheat-realm"], nil)
  _, place, of = Tour.standings(db.profile, "Me")
  T.eq({ place, of }, { 1, 2 })
  T.eq({ Tour.hear(db.profile, week, "cheat-realm", "Cheat", Tour.MAX_SCORE, nil, "guild", NOW + 5) }, { false, "hidden" })
  T.eq({ Tour.hear(db.profile, week, "Cheat-Realm", "Cheat", Tour.MAX_SCORE, nil, "guild", NOW + 6) }, { false, "hidden" },
    "the key is normalized")
  T.eq({ Tour.hiddenNames(db.profile) }, { { "Cheat" }, 1 })
  -- Hiding twice keeps one name; the player's own row ("") and nonsense are refused.
  T.eq(Tour.hide(db.profile, "cheat-realm", "Other"), true)
  T.eq({ Tour.hiddenNames(db.profile) }, { { "Cheat" }, 1 })
  T.eq({ Tour.hide(db.profile, "", "Me") }, { false, "badSender" })
  T.eq({ Tour.hide(db.profile, nil) }, { false, "badSender" })
  T.eq(db.profile.tournament.best, mine, "own score untouched")
end)

T.test("hide: the list survives the week's end and is capped; showing them again lets scores back in", function()
  local db = newDb()
  local week = Tour.week(nil, NOW).id
  Tour.settle(db, NOW)
  for i = 1, Tour.HIDDEN_MAX do T.eq(Tour.hide(db.profile, "p" .. i, "P" .. i), true) end
  T.eq({ Tour.hide(db.profile, "one-more", "One") }, { false, "full" })
  Tour.settle(db, NOW + WEEK)
  T.eq(db.profile.tournament.week, week + 1)
  local _, n = Tour.hiddenNames(db.profile)
  T.eq(n, Tour.HIDDEN_MAX, "still hidden next week")
  T.eq({ Tour.hear(db.profile, week + 1, "p1", "P1", 100, nil, "guild", NOW + WEEK) }, { false, "hidden" })
  T.eq(Game.showTournamentPlayers(db), Tour.HIDDEN_MAX)
  T.eq(db.profile.tournament.hidden, nil)
  T.eq(Tour.hear(db.profile, week + 1, "p1", "P1", 100, nil, "guild", NOW + WEEK), true)
  T.eq(Game.showTournamentPlayers(db), 0)
end)

T.test("repair: the hidden list is cleaned, capped, kept across a draw change, and drops hidden names from the board", function()
  local hidden = { ["bad key"] = "x", [3] = "y", ["Upper"] = "z", gromm = "|cffff0000Gromm|r", bob = 42 }
  for i = 1, Tour.HIDDEN_MAX + 5 do hidden["n" .. string.format("%03d", i)] = "N" .. i end
  local t = Tour.repair({ week = 2975, draw = Tour.DRAW, board = { gromm = { name = "Gromm", score = 1500 },
    ann = { name = "Ann", score = 1400 } }, hidden = hidden })
  local count = 0
  for k in pairs(t.hidden) do count = count + 1; T.ok(k == k:lower() and not k:find(" "), "clean key " .. tostring(k)) end
  T.eq(count, Tour.HIDDEN_MAX)
  T.eq(t.hidden.gromm, "Gromm", "colour codes stripped")
  T.eq(t.hidden.bob, "bob", "a name that is not text falls back to the key")
  T.eq(t.board.gromm, nil, "a hidden name leaves the board")
  T.eq(t.board.ann.score, 1400)
  -- A save from the older draw loses its board but keeps the hidden list.
  local old = Tour.repair({ week = 2975, draw = 1, board = { ann = { name = "Ann", score = 1400 } }, hidden = { gromm = "Gromm" } })
  T.eq(old.hidden, { gromm = "Gromm" })
end)
