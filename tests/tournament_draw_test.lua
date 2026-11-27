local T, ns = ...
-- #101: the tournament's rule and boss never repeat the week before's from Tournament.DRAW_FROM on, and old and new
-- clients never mix their scores. OLD below is a frozen copy of the a40b86c draw and wire check (the #93 code that every
-- client before #101 runs). It runs beside the new code: the two must agree on every week before DRAW_FROM, and from
-- DRAW_FROM on neither may read the other's messages.
local Tour, Game = ns.Tournament, ns.Game

local OLD = {}
-- Tournament.build at a40b86c, verbatim apart from the cache.
function OLD.build(week)
  local fmtInt = ns.Util.fmtInt
  local rng = ns.RNG.new(ns.RNG.seedFrom("tournament", fmtInt(week)))
  for _ = 1, 4 do rng:nextRaw() end
  local pools = ns.TournamentPools
  local ia = rng:int(1, #pools)
  local ib = rng:int(1, #pools - 1)
  if ib >= ia then ib = ib + 1 end
  local a, b = pools[ia], pools[ib]
  local elite = ns.TournamentElites[rng:int(1, #ns.TournamentElites)]
  local boss = ns.TournamentBosses[rng:int(1, #ns.TournamentBosses)]
  local r = ns.TournamentRules[rng:int(1, #ns.TournamentRules)]
  local add = (rng:int(1, 2) == 1 and a or b).pool
  add = add[rng:int(1, #add)]
  local shape = ns.TournamentShape
  local floors = {
    { pool = a.pool, count = shape[1].count },
    { pool = b.pool, count = shape[2].count },
    { elite = elite, pool = a.pool, count = shape[3].count },
    { pool = b.pool, count = shape[4].count },
    { boss = boss, adds = { add } },
  }
  return { week = week, themes = { a, b }, elite = elite, boss = boss, rule = r, floors = floors }
end
-- Tournament.decode's version check at a40b86c: version 1 only.
function OLD.reads(text)
  local kind, ver = text:match("^([SQ]):(%d%d?%d?):")
  return kind ~= nil and tonumber(ver) == 1
end

local FROM = Tour.DRAW_FROM
local YEARS = 520

T.test("#101: blocks are drawn from their own seeds: a far week cold, then again after every week before it", function()
  local far = FROM + 3001
  local r1, b1 = Tour.drawn(far)
  for w = FROM, far do Tour.drawn(w) end
  local r2, b2 = Tour.drawn(far)
  T.eq(r1.id, r2.id)
  T.eq(b1, b2)
  T.eq(Tour.drawn(FROM - 1), nil, "no blocks before DRAW_FROM")
  T.ok(#ns.TournamentRules >= 3 and #ns.TournamentBosses >= 3, "the swap keeps a block's last entry with three or more")
end)

T.test("#101: old and new clients build the same dungeon every week before DRAW_FROM", function()
  T.eq(FROM, 2972, "the week that starts Tuesday 2026-12-15")
  T.eq(os.date("!%Y-%m-%d %H:%M", (FROM - 1) * Tour.WEEK + Tour.WEEK_OFFSET), "2026-12-15 15:00", "week FROM starts as week FROM - 1 ends")
  for week = FROM - YEARS, FROM - 1 do
    local old, new = OLD.build(week), Tour.build(week)
    T.eq(new.draw, 1)
    T.eq(new.rule.id, old.rule.id, "week " .. week)
    T.eq(new.boss, old.boss, "week " .. week)
    T.eq(new.elite, old.elite)
    T.eq({ new.themes[1].key, new.themes[2].key }, { old.themes[1].key, old.themes[2].key })
    T.eq(new.floors, old.floors, "week " .. week)
  end
end)

T.test("#101: from DRAW_FROM the rule and the boss change; the themes, elite and add stay the week's own", function()
  local differ = 0
  for week = FROM, FROM + YEARS - 1 do
    local old, new = OLD.build(week), Tour.build(week)
    T.eq(new.draw, 2)
    T.eq(new.elite, old.elite)
    T.eq({ new.themes[1].key, new.themes[2].key }, { old.themes[1].key, old.themes[2].key })
    T.eq(new.floors[5].adds, old.floors[5].adds)
    T.eq(new.floors[5].boss, new.boss)
    if new.rule.id ~= old.rule.id or new.boss ~= old.boss then differ = differ + 1 end
  end
  T.ok(differ > YEARS / 2, "most weeks differ from the old draw (" .. differ .. ")")
end)

T.test("#101: over 520 weeks no rule or boss repeats the week before's, DRAW_FROM's first week included", function()
  local count = {}
  for week = FROM, FROM + YEARS - 1 do
    local before, now = Tour.build(week - 1), Tour.build(week)
    T.ok(now.rule.id ~= before.rule.id, "rule repeats at week " .. week)
    T.ok(now.boss ~= before.boss, "boss repeats at week " .. week)
    count[now.rule.id] = (count[now.rule.id] or 0) + 1
  end
  for _, r in ipairs(ns.TournamentRules) do
    local share = (count[r.id] or 0) / YEARS
    T.ok(math.abs(share - 1 / 3) <= 0.03, r.id .. " takes " .. share)
  end
  -- Each three weeks from DRAW_FROM hold each rule once; each fifteen, each boss once.
  for k = 0, 9 do
    local seen = {}
    for i = 0, #ns.TournamentBosses - 1 do seen[Tour.build(FROM + k * #ns.TournamentBosses + i).boss] = true end
    local n = 0
    for _ in pairs(seen) do n = n + 1 end
    T.eq(n, #ns.TournamentBosses)
  end
  -- The old draw's streak from Dec 22 is gone: no rule twice in a row in the coming year.
  local run, longest = 0, 0
  for week = FROM, FROM + 51 do
    if Tour.build(week).rule.id == "noFire" then run = run + 1 else run = 0 end
    longest = math.max(longest, run)
  end
  T.eq(longest, 1)
end)

T.test("#101: the wire: version 1 before DRAW_FROM, version 2 from it; neither client reads the other's after", function()
  for _, week in ipairs({ FROM - 300, FROM - 1, FROM, FROM + 1, FROM + 400 }) do
    local s, q = Tour.encodeScore(week, 1888, 2), Tour.encodeRequest(week)
    local v = week < FROM and 1 or 2
    T.eq(Tour.wireVersion(week), v)
    T.eq(s, string.format("S:%d:%d:1888:c2", v, week))
    T.eq(q, string.format("Q:%d:%d", v, week))
    T.eq({ Tour.decode(s) }, { "score", { week = week, score = 1888, champ = 2 } }, "a new client reads its own")
    T.eq({ Tour.decode(q) }, { "request", { week = week } })
    -- An old client reads every new message before DRAW_FROM and none after.
    T.eq(OLD.reads(s), week < FROM, "old client and S for week " .. week)
    T.eq(OLD.reads(q), week < FROM, "old client and Q for week " .. week)
    -- An old client's messages: what it sends is version 1 for every week.
    local oldS, oldQ = string.format("S:1:%d:1700:", week), string.format("Q:1:%d", week)
    if week < FROM then
      T.eq({ Tour.decode(oldS) }, { "score", { week = week, score = 1700 } })
      T.eq({ Tour.decode(oldQ) }, { "request", { week = week } })
    else
      T.eq({ Tour.decode(oldS) }, { nil, "version" }, "an old client's score from another dungeon")
      T.eq({ Tour.decode(oldQ) }, { nil, "version" })
    end
  end
  T.eq({ Tour.decode(string.format("S:2:%d:1700:", FROM - 1)) }, { nil, "version" }, "version 2 before DRAW_FROM")
  T.eq({ Tour.decode(string.format("S:3:%d:1700:", FROM)) }, { nil, "version" }, "a later version")
  T.eq({ Tour.decode(string.format("S:0:%d:1700:", FROM - 1)) }, { nil, "version" })
end)

------------------------------------------------------------------------ saves and runs across the update

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  for _, e in pairs(db.profile.collection) do e.level = 25 end
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 1 }
  return db
end

local function oldRecord(week)
  return { week = week, best = 1900, grade = "A", parts = { speed = 600, combos = 400, damage = 500, hp = 400 }, turns = 9,
    wins = 2, claimed = { C = true, B = true, A = true }, candled = { A = true }, champion = 3,
    board = { gromm = { name = "Gromm", score = 2000, via = "guild" } },
    last = { week = week - 1, score = 1700, grade = "B", place = 2, of = 4 } }
end

T.test("#101: a record an old client saved for a week from DRAW_FROM loses its score and board, keeps what it paid", function()
  local t = Tour.repair(oldRecord(FROM + 2))
  T.eq(t.draw, Tour.DRAW)
  T.eq({ t.best, t.grade, t.parts, t.turns }, {})
  T.eq(t.board, {})
  T.eq(t.claimed, { C = true, B = true, A = true }, "paid grades stay paid")
  T.eq(t.candled, { A = true })
  T.eq(t.champion, 3)
  T.eq(t.wins, 2)
  T.eq(t.last.place, 2)
  -- The same record made by this build keeps everything; so does an old one for a week before DRAW_FROM.
  local mine = oldRecord(FROM + 2)
  mine.draw = Tour.DRAW
  T.eq(Tour.repair(mine).best, 1900)
  T.eq(Tour.repair(mine).board.gromm.score, 2000)
  local before = Tour.repair(oldRecord(FROM - 1))
  T.eq(before.best, 1900)
  T.eq(before.board.gromm.score, 2000)
  T.eq(before.draw, Tour.DRAW)
  -- Never sent, should one get past repair.
  local p = { tournament = oldRecord(FROM + 2) }
  T.eq(Tour.encodeOwn(p, FROM + 2), nil)
  p.tournament.draw = Tour.DRAW
  T.eq(Tour.encodeOwn(p, FROM + 2), string.format("S:2:%d:1900:c3", FROM + 2))
  T.eq(Tour.encodeOwn({ tournament = oldRecord(FROM - 1) }, FROM - 1), string.format("S:1:%d:1900:c3", FROM - 1))
  -- And through the save's own repair.
  local db = newDb()
  db.profile.tournament = oldRecord(FROM + 2)
  db = ns.Save.migrate(ns.Util.deepCopy(db))
  T.eq(db.profile.tournament.best, nil)
  T.eq(db.profile.tournament.draw, Tour.DRAW)
end)

T.test("#101: a run an old client began in a week from DRAW_FROM is not scored; one this build began is", function()
  local db = newDb()
  local week = FROM + 4
  local stats = { turns = 10, bestCombo = 4, totalDamage = 8000, hp = 50, maxHp = 100 }
  local oldRun = { tournament = { week = week, rule = OLD.build(week).rule.id }, dungeon = "tournament" }
  local res = Tour.record(db, oldRun, stats, nil)
  T.eq(res.redrawn, true)
  T.eq(res.score, nil)
  T.eq(db.profile.tournament and db.profile.tournament.best, nil)
  local stamp = Tour.stamp(week)
  T.eq(stamp, { week = week, rule = Tour.build(week).rule.id, draw = Tour.DRAW })
  res = Tour.record(db, { tournament = stamp, dungeon = "tournament" }, stats, nil)
  T.ok(res.score ~= nil and not res.redrawn, "scored")
  -- Before DRAW_FROM an old client's run is the same dungeon, so it scores.
  local db2 = newDb()
  res = Tour.record(db2, { tournament = { week = FROM - 2, rule = OLD.build(FROM - 2).rule.id }, dungeon = "tournament" },
    stats, nil)
  T.ok(res.score ~= nil, "an old run before DRAW_FROM scores")
end)
