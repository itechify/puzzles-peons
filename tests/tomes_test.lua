local T, ns = ...
-- Tomes of Knowledge (#87): the three items, feeding them to any creature, where they come from (the Faire, bounties,
-- the Quartermaster's rank tiers, late drops, the Scribe) and that each source is a trickle, so the bench catches up and the
-- main chain keeps its pace (the hour table is in DESIGN.md; here are the rules that bound it).
local Game, Tomes, P, C, Daily, Board = ns.Game, ns.Tomes, ns.Progression, ns.Commendations, ns.Daily, ns.Board

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local H, DAY, WEEK = 3600, 86400, ns.Economy.WEEK
local MON = 1795392000          -- 2026-11-23, a Monday
local SUN_LATE = 1795910400     -- 2026-11-29, a Sunday outside the Faire's week
local SUN_FAIRE = 1796515200    -- 2026-12-06, the first Sunday of the month: the Faire's own week
local TUESDAY = 5 * ns.Economy.DAY + 15 * 3600 + 3000 * WEEK

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end
local function rankUp(db, rank)
  db.profile.adventurerRank = { xp = ns.Rank.threshold(rank), rest = 0 }
  return db
end
local function clear(db, key)
  local p = db.profile
  p.dungeons[key] = p.dungeons[key] or { unlocked = true, clears = 0 }
  p.dungeons[key].unlocked = true
  p.dungeons[key].clears = math.max(1, p.dungeons[key].clears or 0)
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
local function winRun(db, key, clock, seed)
  local run, why = Game.startRun(db, key, seed or 5, { now = clock })
  assert(run, why)
  while db.run do winFloor(db, clock) end
  return db.lastResult
end
local function benchCreature(db, key, level)
  local uid = ns.Profile.addCreature(db.profile, key or "harvest_golem")
  db.profile.collection[uid].level = level or 1
  return uid
end
local function give(db, key, n) db.profile.items[key] = n end
local function tomeKeys(list)
  local out = {}
  for _, k in ipairs(list or {}) do if Tomes.isTome(k) then out[#out + 1] = k end end
  return out
end

------------------------------------------------------------------------ the items

T.test("three tomes: minor, greater and grand, each a fixed amount of XP, in order", function()
  T.eq(ns.TomeOrder, { "tome_minor", "tome_greater", "tome_grand" })
  local last = 0
  for _, key in ipairs(ns.TomeOrder) do
    local it = ns.Items[key]
    T.eq(it.kind, "tome")
    T.eq(it.key, key)
    T.ok(it.name:find("Tome of Knowledge"), key)
    T.ok(type(it.icon) == "string" and it.icon ~= "", key .. " has an icon")
    T.ok(it.flavor and it.flavor ~= "", key .. " has a line")
    T.ok(Tomes.xp(key) > last, key .. " is worth more than the one before")
    last = Tomes.xp(key)
  end
  T.eq({ Tomes.xp("tome_minor"), Tomes.xp("tome_greater"), Tomes.xp("tome_grand") }, { 2000, 10000, 50000 })
  T.eq(Tomes.xp("fire_essence"), 0)
  T.eq(Tomes.isTome("tome_minor"), true)
  T.eq(Tomes.isTome("fire_essence"), false)
end)

T.test("the item text is plain ASCII and no longer than a tooltip line wants", function()
  for _, key in ipairs(ns.TomeOrder) do
    local it = ns.Items[key]
    for _, s in ipairs({ it.name, it.flavor }) do
      T.ok(not s:find("[\128-\255]"), key .. " is ASCII")
      T.ok(not s:find("%-%-") and not s:find("%.%.%."), key .. " has no dashes or ellipsis")
    end
    T.ok(#it.name <= 28, key .. "'s name fits a row: " .. #it.name)
  end
end)

------------------------------------------------------------------------ feeding

T.test("feeding a bench creature: one commit, XP in, tomes out, a level-up event", function()
  local db = newDb()
  local uid = benchCreature(db, "harvest_golem", 12)
  give(db, "tome_greater", 3)
  local e = db.profile.collection[uid]
  local before = P.xpTotal(e.level) + e.xp
  local q = assert(Tomes.quote(db, uid, "tome_greater", 1))
  T.eq({ q.count, q.xp, q.from, q.held }, { 1, 10000, 12, 3 })
  local ok, events = Game.feedTomes(db, uid, "tome_greater", 1)
  T.ok(ok)
  T.eq(#events, 1)
  local ev = events[1]
  T.eq({ ev.type, ev.uid, ev.tome, ev.count, ev.xp, ev.from, ev.level, ev.wasted }, { "tomeFeed", uid, "tome_greater", 1, 10000, 12, e.level, 0 })
  T.eq(q.to, e.level, "the quote said where it would end")
  T.eq(P.xpTotal(e.level) + e.xp - before, 10000, "exactly the tome's XP went in")
  T.eq(db.profile.items.tome_greater, 2)
  T.ok(e.level > 12)
end)

T.test("a tome is as good on the bench as on the team, and the numbers are the same each time", function()
  local function feed(onTeam)
    local db = newDb()
    local uid = onTeam and db.profile.teams[1][1] or benchCreature(db, "murloc_forager", 1)
    db.profile.collection[uid].level = 12
    db.profile.collection[uid].xp = 100
    give(db, "tome_minor", 5)
    assert(Game.feedTomes(db, uid, "tome_minor", 5))
    local e = db.profile.collection[uid]
    return e.level, e.xp
  end
  local a1, a2 = feed(true)
  local b1, b2 = feed(false)
  T.eq({ a1, a2 }, { b1, b2 })
  T.eq({ feed(true) }, { a1, a2 })
end)

T.test("feeding takes only the tomes a creature can use, and XP past the cap is never spent", function()
  local db = newDb()
  local uid = benchCreature(db, "harvest_golem", 1)
  local e = db.profile.collection[uid]
  local cap = P.levelCap(e)
  e.level = cap - 1
  e.xp = 0
  give(db, "tome_grand", 4)
  local need = P.xpToNext(cap - 1)
  T.ok(need < 50000, "one grand more than covers the last level")
  local q = assert(Tomes.quote(db, uid, "tome_grand", nil))
  T.eq(q.count, 1, "it asks for one tome, not four")
  T.eq(q.max, 1)
  T.eq(q.wasted, 50000 - need, "and tells what is lost")
  local ok, events = Game.feedTomes(db, uid, "tome_grand", 4)
  T.ok(ok)
  T.eq(events[1].count, 1)
  T.eq(db.profile.items.tome_grand, 3)
  T.eq({ e.level, e.xp }, { cap, 0 })
  local ok2, why = Game.feedTomes(db, uid, "tome_grand", 1)
  T.eq({ ok2, why }, { false, "maxLevel" })
  T.eq(db.profile.items.tome_grand, 3, "a creature at its cap takes none")
end)

T.test("a limit break opens room for tomes again", function()
  local db = newDb()
  local uid = benchCreature(db, "harvest_golem", 1)
  local e = db.profile.collection[uid]
  e.level = P.levelCap(e)
  give(db, "tome_minor", 1)
  T.eq(select(2, Game.feedTomes(db, uid, "tome_minor", 1)), "maxLevel")
  e.limitBreak = 5
  T.ok(Game.feedTomes(db, uid, "tome_minor", 1))
  T.ok(e.xp > 0 or e.level > P.maxLevel(e.key))
end)

T.test("feeding refuses in a run, for an unknown creature or tome, and with none held", function()
  local db = newDb()
  local uid = benchCreature(db, "harvest_golem", 5)
  local before = ns.Util.deepCopy(db.profile)
  T.eq({ Game.feedTomes(db, uid, "tome_minor", 1) }, { false, "noTome" })
  give(db, "tome_minor", 2)
  before = ns.Util.deepCopy(db.profile)
  T.eq({ Game.feedTomes(db, 9999, "tome_minor", 1) }, { false, "unknown" })
  T.eq({ Game.feedTomes(db, uid, "fire_essence", 1) }, { false, "unknownTome" })
  T.eq({ Game.feedTomes(db, uid, "nope", 1) }, { false, "unknownTome" })
  T.eq(db.profile, before, "a refusal changes nothing")
  T.openStages(db.profile)
  assert(Game.startRun(db, "elwynn", 1))
  T.eq({ Game.feedTomes(db, uid, "tome_minor", 1) }, { false, "inRun" })
  T.eq(db.profile.items.tome_minor, 2)
end)

T.test("a count of zero or less feeds one, and a count above what is held feeds what is held", function()
  local db = newDb()
  local uid = benchCreature(db, "harvest_golem", 1)
  give(db, "tome_minor", 3)
  T.eq(select(2, Game.feedTomes(db, uid, "tome_minor", 0))[1].count, 1)
  T.eq(select(2, Game.feedTomes(db, uid, "tome_minor", 99))[1].count, 2)
  T.eq(db.profile.items.tome_minor, nil, "an empty stack is gone from the save")
end)

T.test("feeding is not a run: no Rank EXP, no gold, no candles, no contract progress", function()
  local db = newDb()
  rankUp(db, 3)
  local uid = benchCreature(db, "harvest_golem", 5)
  give(db, "tome_grand", 1)
  local rank, gold, candles = db.profile.adventurerRank.xp, db.profile.gold, ns.Economy.balance(db)
  assert(Game.feedTomes(db, uid, "tome_grand", 1))
  T.eq({ db.profile.adventurerRank.xp, db.profile.gold, ns.Economy.balance(db) }, { rank, gold, candles })
end)

------------------------------------------------------------------------ the Faire

T.test("the Faire's Greater tier pays a Greater Tome on the first win of the day, and only then", function()
  local db = rankUp(newDb(), Tomes.OPEN_RANK)
  clear(db, "westfall"); clear(db, "shadowfang")
  local clock = { now = SUN_LATE + 18 * H }
  local first = winRun(db, "darkmoon_faire_greater", clock, 5)
  T.eq(tomeKeys(first.items), { "tome_greater" })
  T.eq(db.profile.items.tome_greater, 1)
  local second = winRun(db, "darkmoon_faire_greater", clock, 6)
  T.eq(tomeKeys(second.items), {}, "a second win the same day pays none")
  T.eq(db.profile.items.tome_greater, 1)
  local next = winRun(db, "darkmoon_faire_greater", { now = SUN_LATE + 14 * DAY + 18 * H }, 7)
  T.eq(tomeKeys(next.items), { "tome_greater" }, "the next Sunday pays again")
  T.eq(db.profile.items.tome_greater, 2)
end)

T.test("in the Faire's own week the Greater tier pays a Grand Tome", function()
  local db = rankUp(newDb(), Tomes.OPEN_RANK)
  clear(db, "westfall"); clear(db, "shadowfang")
  local r = winRun(db, "darkmoon_faire_greater", { now = SUN_FAIRE + 18 * H }, 5)
  T.eq(tomeKeys(r.items), { "tome_grand" })
  T.eq(db.profile.items.tome_grand, 1)
end)

T.test("the Lesser tier pays no tome (the early curve cannot take one), nor does a defeat", function()
  local db = rankUp(newDb(), Tomes.OPEN_RANK)
  clear(db, "westfall"); clear(db, "shadowfang")
  local r = winRun(db, "darkmoon_faire_lesser", { now = SUN_FAIRE + 18 * H }, 5)
  T.eq(tomeKeys(r.items), {})
  T.eq(db.profile.faireTomeDay, nil, "and it does not use up the day")
  local run = assert(Game.startRun(db, "darkmoon_faire_greater", 5, { now = { now = SUN_LATE + 18 * H } }))
  Game._finishRun(db, "defeat", {}, { now = { now = SUN_LATE + 18 * H } })
  T.eq(db.profile.faireTomeDay, nil, "a defeat pays nothing and keeps the day")
  T.eq(db.profile.items.tome_greater, nil)
end)

T.test("below the opening rank the Faire pays no tome and keeps the day", function()
  local db = rankUp(newDb(), Tomes.OPEN_RANK - 1)
  clear(db, "westfall"); clear(db, "shadowfang")
  local r = winRun(db, "darkmoon_faire_greater", { now = SUN_LATE + 18 * H }, 5)
  T.eq(tomeKeys(r.items), {})
  T.eq(db.profile.faireTomeDay, nil)
end)

T.test("an invasion is not the Faire", function()
  local db = newDb()
  clear(db, "westfall"); clear(db, "shadowfang")
  local r = winRun(db, "invasion_fire_greater", { now = MON + 18 * H }, 5)
  T.eq(tomeKeys(r.items), {})
end)

------------------------------------------------------------------------ bounties

local function board(db, ids, clock)
  local b = ns.Bounties.board(db, clock)
  b.rows = {}
  for i, id in ipairs(ids) do b.rows[i] = { id = id, progress = 0 } end
  return b
end
local bountyClock = { now = 1700000000, weekEnds = 1700003600 }

T.test("a bounty poster pays a Minor Tome from the opening rank, and the last of the three a Greater one too", function()
  local db = rankUp(newDb(), Tomes.OPEN_RANK)
  local b = board(db, { "clear", "patrol", "combo" }, bountyClock)
  local run = { dungeon = "elwynn", team = {} }
  -- One of three done: a Minor Tome, listed on Results, named in the bounty event.
  local events, reward = {}, { items = {}, gold = 0 }
  ns.Bounties.win(db, b, run, reward, {}, events, bountyClock)
  T.eq(b.rows[1].progress, 1)
  T.eq(db.profile.items.tome_minor, 1)
  T.eq(events[1].tomes, { "tome_minor" })
  T.eq(tomeKeys(reward.items), { "tome_minor" })
  T.eq(db.profile.items.tome_greater, nil, "one of three is not the board")
  -- Two of three done: still no Greater Tome.
  local ev2, rw2 = {}, { items = {}, gold = 0 }
  b.rows[2].progress = 2
  ns.Bounties.win(db, b, run, rw2, {}, ev2, bountyClock)
  T.eq(b.rows[2].progress, 3)
  T.eq(db.profile.items.tome_minor, 2)
  T.eq(db.profile.items.tome_greater, nil, "two of three is not the board")
  -- The third poster completes the board.
  local ev3, rw3 = {}, { items = {}, gold = 0 }
  ns.Bounties.move(db, ev3, 0, 4, bountyClock)
  T.eq(b.rows[3].progress, 4)
  T.eq(db.profile.items.tome_minor, 3)
  T.eq(db.profile.items.tome_greater, 1, "the last poster of the board adds a Greater Tome")
  T.eq(ev3[1].tomes, { "tome_minor", "tome_greater" })
end)

T.test("below the opening rank a bounty pays what it paid before: no tome", function()
  local db = newDb()
  local b = board(db, { "clear", "patrol", "combo" }, bountyClock)
  local events, reward = {}, { items = {}, gold = 0 }
  ns.Bounties.win(db, b, { dungeon = "elwynn", team = {} }, reward, {}, events, bountyClock)
  T.eq(db.profile.items.tome_minor, nil)
  T.eq(events[1].tomes, nil)
  T.eq(tomeKeys(reward.items), {})
end)

------------------------------------------------------------------------ late drops

local function drops(level, n, opts)
  local seen = { tome_minor = 0, tome_greater = 0, tome_grand = 0 }
  local total = 0
  for seed = 1, n do
    local run = { dungeon = opts and opts.dungeon or "gnomeregan", seed = seed * 7919, materialEligible = true, heroic = opts and opts.heroic }
    local key = Tomes.roll(run)
    if key then seen[key] = seen[key] + 1; total = total + 1 end
  end
  return seen, total
end

T.test("late dungeons drop a tome rarely, on a repeat clear, never on a first clear or an early dungeon", function()
  local seen, total = drops(30, 4000)
  T.ok(total >= 4000 * Tomes.DROP_CHANCE * 0.6 and total <= 4000 * Tomes.DROP_CHANCE * 1.5, "about " .. Tomes.DROP_CHANCE * 100 .. "% a floor: " .. total)
  T.ok(seen.tome_minor > seen.tome_greater and seen.tome_greater > 0, "mostly minor, some greater")
  T.eq(Tomes.roll({ dungeon = "gnomeregan", seed = 1, materialEligible = nil }), nil, "a first clear drops none")
  local _, early = drops(0, 2000, { dungeon = "deadmines" })
  T.eq(early, 0, "the Deadmines (12) drops none")
  local _, shadowfang = drops(0, 2000, { dungeon = "shadowfang" })
  T.eq(shadowfang, 0, "nor does Shadowfang Keep (18)")
  local _, daily = drops(0, 2000, { dungeon = "darkmoon_faire_greater" })
  T.eq(daily, 0, "nor a daily")
end)

T.test("a Grand Tome never drops: the Faire's week and the Quartermaster have them", function()
  local mid = drops(0, 6000, { dungeon = "stockade" })
  T.eq(mid.tome_grand, 0, "level 24")
  local top = drops(0, 20000)
  T.eq(top.tome_grand, 0, "level 30")
  T.ok(top.tome_greater > 0, "a Greater Tome does, at level 30")
  -- Blackfathom Deeps is level 22 and its Heroic level 24: only the Heroic can drop one.
  local _, normal = drops(0, 6000, { dungeon = "blackfathom" })
  local _, heroic = drops(0, 6000, { dungeon = "blackfathom", heroic = true })
  T.eq(normal, 0, "Blackfathom (22) drops none")
  T.ok(heroic > 0, "its Heroic (24) does: " .. heroic)
end)

T.test("the drop has a stream of its own: it moves no other roll, and it saves and resumes", function()
  local run = { dungeon = "gnomeregan", seed = 7, materialEligible = true, materialRng = 12345, latentRng = 23456, awakenRng = 34567 }
  Tomes.roll(run)
  T.eq({ run.materialRng, run.latentRng, run.awakenRng }, { 12345, 23456, 34567 })
  T.ok(run.tomeRng ~= nil, "the stream state is kept on the run")
  local a = { dungeon = "gnomeregan", seed = 9, materialEligible = true }
  local b = { dungeon = "gnomeregan", seed = 9, materialEligible = true }
  local seqA, seqB = {}, {}
  for i = 1, 200 do seqA[i] = Tomes.roll(a) or false end
  for i = 1, 100 do seqB[i] = Tomes.roll(b) or false end
  local c = { dungeon = "gnomeregan", seed = 9, materialEligible = true, tomeRng = b.tomeRng }
  for i = 101, 200 do seqB[i] = Tomes.roll(c) or false end
  T.eq(seqA, seqB, "a run saved halfway rolls on exactly as it would have")
  local db = newDb()
  T.openStages(db.profile)
  assert(Game.startRun(db, "elwynn", 1))
  db.run.tomeRng = 1.5
  ns.Run.validate(db.run)
  T.eq(db.run.tomeRng, nil, "a bad stream state is dropped")
  db.run.tomeRng = 4242
  ns.Run.validate(db.run)
  T.eq(db.run.tomeRng, 4242, "a good one is kept")
end)

T.test("a win in a late dungeon grants and lists the tomes it dropped; a full stack is lost and not listed", function()
  local db = newDb()
  T.openStages(db.profile)
  clear(db, "gnomeregan")
  db.profile.items.tome_minor = Tomes.HOLD_MAX
  local run = assert(Game.startRun(db, "gnomeregan", 3))
  run.earned.items = { "tome_minor", "tome_grand" }
  local rewards = Game._finishRun(db, "victory", {}, { now = { now = TUESDAY } })
  T.eq(tomeKeys(rewards.items), { "tome_grand" }, "the minor tome past the stack cap is not listed")
  T.eq(db.profile.items.tome_minor, Tomes.HOLD_MAX)
  T.eq(db.profile.items.tome_grand, 1)
end)

------------------------------------------------------------------------ the Quartermaster

T.test("the Quartermaster's tome rows are tiers: rank, weekly stock and a price", function()
  local seen = {}
  for _, row in ipairs(ns.Quartermaster.permanent) do
    if row.kind == "tome" then
      seen[#seen + 1] = row.item
      T.ok(Tomes.isTome(row.item), row.item)
      T.ok(row.rank and row.rank >= Tomes.OPEN_RANK, row.item .. " opens with a rank")
      T.ok(row.weekly and row.weekly >= 1, row.item .. " has a weekly stock")
      T.ok(row.price and row.price >= 1, row.item .. " has a price")
    end
  end
  T.eq(seen, { "tome_minor", "tome_greater", "tome_grand" })
  local rows = ns.Quartermaster.permanent
  local ranks = {}
  for _, row in ipairs(rows) do if row.kind == "tome" then ranks[#ranks + 1] = row.rank end end
  T.ok(ranks[1] < ranks[2] and ranks[2] < ranks[3], "each tier needs a higher rank")
  -- The weekly XP the Quartermaster can sell is a trickle next to a late level (31,050 XP at level 30).
  -- The tiers a player meets while the chain lasts (rank under 60: the economy model has the team there by hour 13) sell at
  -- most 20,000 XP a week between them; the tier after that, the late sink for Commendations, is the rest.
  local xp, early, comm = 0, 0, 0
  for _, row in ipairs(rows) do
    if row.kind == "tome" then
      xp, comm = xp + row.weekly * Tomes.xp(row.item), comm + row.weekly * row.price
      if row.rank < 60 then early = early + row.weekly * Tomes.xp(row.item) end
    end
  end
  T.ok(early <= 20000, "at most 20,000 XP a week while the chain lasts: " .. early)
  T.ok(xp <= 120000, "at most 120,000 XP a week in all: " .. xp)
  T.ok(xp / comm <= 120, "no more than about 100 XP a Commendation: " .. xp / comm)
end)

T.test("a tier opens with its rank and refuses below it", function()
  local db = newDb()
  db.profile.commendations = 5000
  local ranks = {}
  for _, r in ipairs(ns.Quartermaster.permanent) do if r.kind == "tome" then ranks[r.item] = r.rank end end
  local function row(key)
    for _, r in ipairs((C.shop(db, TUESDAY))) do if r.key == key then return r end end
  end
  T.eq({ row("tome_minor").enabled, row("tome_minor").reason, row("tome_minor").rank }, { false, "rankLocked", ranks.tome_minor })
  T.eq({ Game.buyQuartermaster(db, "tome_minor", TUESDAY) }, { false, "rankLocked" })
  T.eq(C.balance(db), 5000, "nothing was spent")
  rankUp(db, ranks.tome_minor)
  T.eq(row("tome_minor").enabled, true)
  T.eq(row("tome_greater").reason, "rankLocked")
  rankUp(db, ranks.tome_greater - 1)
  T.eq(row("tome_greater").reason, "rankLocked", "one rank short")
  rankUp(db, ranks.tome_greater)
  T.eq(row("tome_greater").enabled, true)
  T.eq(row("tome_grand").reason, "rankLocked")
  rankUp(db, ranks.tome_grand)
  T.eq(row("tome_grand").enabled, true)
end)

T.test("a tier sells its weekly stock, then waits for the Tuesday reset", function()
  local db = rankUp(newDb(), 60)
  db.profile.commendations = 10000
  local minor = ns.Quartermaster.permanent[#ns.Quartermaster.permanent - 2]
  T.eq(minor.item, "tome_minor")
  for i = 1, minor.weekly do
    local ok, events = Game.buyQuartermaster(db, "tome_minor", TUESDAY)
    T.ok(ok, "purchase " .. i)
    T.eq({ events[1].type, events[1].kind, events[1].price }, { "quartermasterBuy", "tome", minor.price })
  end
  T.eq(db.profile.items.tome_minor, minor.weekly)
  T.eq(C.balance(db), 10000 - minor.weekly * minor.price)
  T.eq({ Game.buyQuartermaster(db, "tome_minor", TUESDAY + 3 * DAY) }, { false, "quartermasterStock" }, "the same week")
  for _, r in ipairs((C.shop(db, TUESDAY))) do
    if r.key == "tome_minor" then T.eq({ r.left, r.weekly, r.enabled }, { 0, minor.weekly, false }) end
  end
  T.ok(Game.buyQuartermaster(db, "tome_minor", TUESDAY + WEEK), "the next Tuesday restocks")
  T.eq(db.profile.qmBought.week, C.week(TUESDAY + WEEK))
  -- A recruit's stock has no weekly limit.
  for _ = 1, 3 do T.ok(Game.buyQuartermaster(db, "harvest_golem", TUESDAY)) end
  T.eq({ Game.buyQuartermaster(db, "tome_minor", nil) }, { false, "quartermasterStock" }, "with no clock there is no stock")
end)

T.test("a tome row refuses a full stack and a poor player, and spends nothing", function()
  local db = rankUp(newDb(), 50)
  db.profile.commendations = 10
  T.eq({ Game.buyQuartermaster(db, "tome_minor", TUESDAY) }, { false, "noCommendations" })
  db.profile.commendations = 10000
  db.profile.items.tome_minor = Tomes.HOLD_MAX
  T.eq({ Game.buyQuartermaster(db, "tome_minor", TUESDAY) }, { false, "full" })
  T.eq(C.balance(db), 10000)
end)

T.test("the saved week's purchases repair; a bad record is dropped", function()
  local p = { commendations = 5, qmBought = { week = 3, tome_minor = 2, junk = "x", tome_grand = -4 }, items = {} }
  C.repair(p)
  T.eq(p.qmBought, { week = 3, tome_minor = 2 })
  p.qmBought = { week = "x" }
  C.repair(p)
  T.eq(p.qmBought, nil)
  p.qmBought = 7
  C.repair(p)
  T.eq(p.qmBought, nil)
end)

------------------------------------------------------------------------ the Scribe

T.test("the Scribe turns the essences held most into Minor Tomes, a few a week, from the opening rank", function()
  local db = newDb()
  local cost = Tomes.SCRIBE_ESSENCES
  db.profile.items.fire_essence, db.profile.items.holy_essence = 30, 8 * cost
  T.eq({ Game.scribeTome(db, TUESDAY, 1) }, { false, "tomeRank" })
  rankUp(db, Tomes.OPEN_RANK)
  local week = Tomes.SCRIBE_WEEKLY
  local q = Game.scribeQuote(db, TUESDAY)
  T.eq({ q.open, q.essence, q.have, q.cost, q.left, q.max }, { true, "holy_essence", 8 * cost, cost, week, week })
  local ok, events = Game.scribeTome(db, TUESDAY, 2)
  T.ok(ok)
  T.eq({ events[1].type, events[1].count, events[1].essence, events[1].essences }, { "scribe", 2, "holy_essence", 2 * cost })
  T.eq({ db.profile.items.holy_essence, db.profile.items.tome_minor, db.profile.items.fire_essence }, { 6 * cost, 2, 30 })
  ok, events = Game.scribeTome(db, TUESDAY + DAY, 9)
  T.eq(events[1].count, week - 2, "what the week has left")
  T.eq({ Game.scribeTome(db, TUESDAY + 2 * DAY, 1) }, { false, "scribeWeek" })
  T.eq(db.profile.items.tome_minor, week)
  ok, events = Game.scribeTome(db, TUESDAY + WEEK, 1)
  T.ok(ok, "a new week")
  T.eq(db.profile.scribed, { week = C.week(TUESDAY + WEEK), count = 1 })
end)

T.test("the Scribe needs a full cost of one colour, a clock and no run", function()
  local db = rankUp(newDb(), Tomes.OPEN_RANK)
  local cost = Tomes.SCRIBE_ESSENCES
  db.profile.items.fire_essence, db.profile.items.frost_essence = cost - 1, cost - 1
  T.eq({ Game.scribeTome(db, TUESDAY, 1) }, { false, "missingMaterial" })
  db.profile.items.frost_essence = cost
  T.eq({ Game.scribeTome(db, nil, 1) }, { false, "noClock" })
  T.openStages(db.profile)
  assert(Game.startRun(db, "elwynn", 1))
  local held = db.profile.items.frost_essence
  T.eq({ Game.scribeTome(db, TUESDAY, 1) }, { false, "inRun" })
  T.eq(db.profile.items.frost_essence, held, "nothing was taken")
end)

------------------------------------------------------------------------ the save

T.test("saved tome stacks and the Faire's day repair", function()
  local db = newDb()
  db.profile.items.tome_minor = 5000
  db.profile.items.tome_greater = -3
  db.profile.items.tome_grand = "x"
  db.profile.faireTomeDay = "soon"
  db.profile.scribed = { week = 2 }
  local back = ns.Save.migrate(db)
  T.eq(back.profile.items.tome_minor, Tomes.HOLD_MAX)
  T.eq(back.profile.items.tome_greater, nil)
  T.eq(back.profile.items.tome_grand, nil)
  T.eq(back.profile.faireTomeDay, nil)
  T.eq(back.profile.scribed, nil)
  local ok = newDb()
  ok.profile.items.tome_minor = 4
  ok.profile.faireTomeDay = 20000
  ok.profile.scribed = { week = 3000, count = 2 }
  local again = ns.Save.migrate(ns.Util.deepCopy(ok))
  T.eq({ again.profile.items.tome_minor, again.profile.faireTomeDay, again.profile.scribed }, { 4, 20000, { week = 3000, count = 2 } })
  T.eq(again.version, ns.Save.CURRENT, "no new save version")
end)

T.test("an old save has no tomes and nothing else changes", function()
  local db = newDb()
  local back = ns.Save.migrate(ns.Util.deepCopy(db))
  T.eq(Tomes.total(back.profile), 0)
  T.eq(back.profile.faireTomeDay, nil)
  T.eq(back.profile.qmBought, nil)
  T.eq(back.profile.scribed, nil)
end)

T.test("grants stop at the stack cap and an unknown key grants nothing", function()
  local p = newDb().profile
  T.eq(Tomes.grant(p, "tome_minor", 5), 5)
  T.eq(Tomes.grant(p, "tome_minor", 2000), Tomes.HOLD_MAX - 5)
  T.eq(Tomes.grant(p, "tome_minor", 1), 0)
  T.eq(Tomes.grant(p, "fire_essence", 1), 0)
  T.eq({ Tomes.total(p) }, { Tomes.HOLD_MAX, Tomes.HOLD_MAX * 2000 })
end)

T.test("an item list from the core never names a tome the content lacks", function()
  for _, row in ipairs(ns.Quartermaster.permanent) do
    if row.kind == "tome" then T.ok(ns.Items[row.item], row.item) end
  end
  for _, tier in pairs({ Tomes.FAIRE_PRIZE, Tomes.FAIRE_WEEK_PRIZE }) do
    for _, key in pairs(tier) do T.ok(Tomes.isTome(key), key) end
  end
  for _, row in ipairs(Tomes.DROP_TABLE) do
    for _, w in ipairs(row[2]) do T.ok(Tomes.isTome(w[1]), w[1]) end
  end
end)
