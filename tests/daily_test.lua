local T, ns = ...
-- Daily dungeons (#67): the weekday Elemental Invasions, the Treasure Goblin's Vault (Saturday) and the Darkmoon Faire
-- (Sunday). The schedule and the day from the server clock, the tier gates, what a daily run pays (its essence, the
-- Faire's XP, the one first-clear Candle per daily), that a daily victory is a normal one, and the content's shape.
local Game, Board, Daily, Economy = ns.Game, ns.Board, ns.Daily, ns.Economy

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path

-- Midnight UTC of a few days (epoch seconds). 2026-11-23 is a Monday; 2026-12-06 is the first Sunday of December.
local MON = 1795392000          -- 2026-11-23
local SUN_LATE = 1795910400     -- 2026-11-29, a Sunday outside the Faire's week
local SUN_FAIRE = 1796515200    -- 2026-12-06, the first Sunday of the month
local H = 3600
local DAY = 86400

-- A clock in the middle of a weekday's daily period (the fallback reset is 15:00 UTC): weekday 1 = Monday .. 7.
local function on(weekday, hour)
  return { now = MON + (weekday - 1) * DAY + (hour or 18) * H }
end

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  for _, e in pairs(db.profile.collection) do e.level = 20 end
  return db
end

local function clear(db, key)
  local p = db.profile
  p.dungeons[key] = p.dungeons[key] or { unlocked = true, clears = 0 }
  p.dungeons[key].unlocked = true
  p.dungeons[key].clears = math.max(1, p.dungeons[key].clears or 0)
end

-- The next move kills the floor (one enemy at 1 HP, the rest dead, a 3-combo board).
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

local function winRun(db, key, clock, seed, finishClock)
  local run, why = Game.startRun(db, key, seed or 5, { now = clock })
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

------------------------------------------------------------------------ the schedule and the day

T.test("schedule: Fire, Frost, Nature, Holy, Shadow on the weekdays; the Vault on Saturday, the Faire on Sunday", function()
  local want = { "invasion_fire", "invasion_frost", "invasion_nature", "invasion_holy", "invasion_shadow", "treasure_vault",
    "darkmoon_faire" }
  local week = Daily.schedule()
  T.eq(#week, 7)
  for wd = 1, 7 do
    T.eq(week[wd].spec.key, want[wd], Daily.WEEKDAYS[wd])
    local spec, date = Daily.today(on(wd))
    T.eq(spec.key, want[wd], "today on " .. Daily.WEEKDAYS[wd])
    T.eq(date.weekday, wd)
  end
  T.eq({ ns.DailyDungeons.invasion_fire.element, ns.DailyDungeons.invasion_frost.element, ns.DailyDungeons.invasion_nature.element,
    ns.DailyDungeons.invasion_holy.element, ns.DailyDungeons.invasion_shadow.element },
    { "fire", "frost", "nature", "holy", "shadow" })
end)

T.test("the day is the daily reset period: it changes at the reset, not at midnight", function()
  -- Monday 14:59 UTC is still Sunday's period (the fallback reset is 15:00 UTC); 15:00 opens Monday's.
  local before = Daily.date(MON + 15 * H - 1)
  T.eq(before.weekday, 7, "before the reset: Sunday")
  T.eq(before.left, 1, "one second to the reset")
  local after = Daily.date(MON + 15 * H)
  T.eq(after.weekday, 1, "at the reset: Monday")
  T.eq(after.left, DAY)
  T.eq({ after.year, after.month, after.monthDay }, { 2026, 11, 23 })
  -- The client's own reset wins when it reports one (here 09:00 UTC).
  local hinted = Daily.date({ now = MON + 10 * H, dayEnds = MON + DAY + 9 * H })
  T.eq(hinted.weekday, 1, "after the client's 09:00 reset it is Monday")
  T.eq(hinted.ends, MON + DAY + 9 * H)
  -- A plain number works too; no clock is no day.
  T.eq(Daily.date(MON + 20 * H).weekday, 1)
  T.eq(Daily.date(nil), nil)
  T.eq(Daily.today(nil), nil)
end)

T.test("civil dates: leap days, month ends and the Faire's week", function()
  local function ymd(t) local d = Daily.date(t + 16 * H); return { d.year, d.month, d.monthDay, d.weekday } end
  T.eq(ymd(1709164800), { 2024, 2, 29, 4 }, "a leap day, a Thursday")
  T.eq(ymd(1798934400), { 2027, 1, 3, 7 }, "a new year's first Sunday")
  T.ok(Daily.faireWeek(Daily.date(SUN_FAIRE + 16 * H)), "the 6th is in the Faire's week")
  T.ok(not Daily.faireWeek(Daily.date(SUN_LATE + 16 * H)), "the 29th is not")
  T.ok(Daily.faireWeek(Daily.date(1793491200 + 16 * H)), "Sunday the 1st is")
end)

------------------------------------------------------------------------ content

T.test("content: each daily has a Lesser and a Greater tier, short, off the dungeon list, with verified art", function()
  local inOrder = {}
  for _, k in ipairs(ns.DungeonOrder) do inOrder[k] = true end
  T.eq(#ns.DailyOrder, 7)
  local seen = {}
  for _, key in ipairs(ns.DailyOrder) do
    local spec = ns.DailyDungeons[key]
    T.eq(spec.key, key)
    T.ok(not seen[spec.weekday], key .. " has a weekday of its own")
    seen[spec.weekday] = true
    T.ok(ns.StageArt[spec.scenery], key .. " borrows a painted stage")
    for _, tier in ipairs(Daily.TIERS) do
      local dk = spec.tiers[tier]
      local d = ns.Dungeons[dk]
      T.ok(d, key .. " " .. tier)
      T.eq(d.daily, key)
      T.eq(d.tier, tier)
      T.ok(not inOrder[dk], dk .. " is not a chain dungeon")
      T.ok(#d.floors >= 2 and #d.floors <= 3, dk .. " is 2 to 3 floors")
      T.ok(d.floors[#d.floors].boss, dk .. " ends on a boss")
      T.ok(not d.medals and not d.heroic and not d.unlock and not d.stages and not d.rewards.trophy, dk .. " is plain")
      T.ok(ns.StageArt[dk], dk .. " shows painted scenery")
      T.eq(ns.StageArt[dk], ns.StageArt[spec.scenery], dk .. " shows its daily's scenery")
      T.eq(Daily.spec(dk), spec)
      T.eq(Daily.tierOf(dk), tier)
      for _, f in ipairs(d.floors) do
        local keys = { f.boss }
        for _, e in ipairs(f.pool or {}) do keys[#keys + 1] = e end
        for _, e in ipairs(f.adds or {}) do keys[#keys + 1] = e end
        for _, ek in ipairs(keys) do
          local e = ns.Enemies[ek]
          T.ok(e, dk .. " enemy " .. ek)
          T.ok(not e.recruit, ek .. " recruits nothing")
          local camel = e.asset:gsub("_(%w)", function(c) return c:upper() end)
          T.ok(ns.AssetIds.creatures[camel], ek .. " has a verified display: " .. e.asset)
        end
      end
    end
    T.eq(ns.Dungeons[spec.tiers.lesser].recommended, 9)
    T.eq(ns.Dungeons[spec.tiers.greater].recommended, 20)
  end
  T.eq(ns.DailyGates, { lesser = "westfall", greater = "shadowfang" })
end)

T.test("content: the Vault's goblins are harmless and pay in gold", function()
  local vault = ns.DailyDungeons.treasure_vault
  for _, tier in ipairs(Daily.TIERS) do
    local d = ns.Dungeons[vault.tiers[tier]]
    T.eq(#d.floors, 2, "a short run")
    local gold = d.rewards.floorGold * #d.floors + d.rewards.bossGold
    local fire = ns.Dungeons[ns.DailyDungeons.invasion_fire.tiers[tier]].rewards
    T.ok(gold > 3 * (fire.floorGold * 3 + fire.bossGold), tier .. " pays far more gold than an invasion")
  end
  for _, ek in ipairs({ "goblin_coinbearer", "vault_shredder", "treasure_goblin" }) do
    for _, a in ipairs(ns.Enemies[ek].pattern) do
      local act = ns.EnemyActions[a].action
      T.ok(act == "wait" or act == "shield", ek .. " never strikes: " .. a)
    end
  end
end)

------------------------------------------------------------------------ opening

T.test("gates: Lesser opens with a Westfall clear, Greater with Shadowfang Keep; only today's daily starts", function()
  local db = newDb()
  local p = db.profile
  local monday = on(1)
  local lesser, greater = "invasion_fire_lesser", "invasion_fire_greater"
  T.eq({ Daily.canStart(p, lesser, monday) }, { false, "tierLocked" })
  T.eq(select(3, Daily.tierOpen(p, lesser)), "westfall")
  T.eq({ Game.startRun(db, lesser, 5, { now = monday }) }, { nil, "tierLocked" })
  clear(db, "westfall")
  T.ok(Daily.canStart(p, lesser, monday), "Lesser opens")
  T.eq({ Daily.canStart(p, greater, monday) }, { false, "tierLocked" })
  T.eq(select(3, Daily.tierOpen(p, greater)), "shadowfang")
  clear(db, "shadowfang")
  T.ok(Daily.canStart(p, greater, monday), "Greater opens")
  -- Another day's daily, no clock, or a key that is not a daily.
  T.eq({ Daily.canStart(p, "invasion_frost_lesser", monday) }, { false, "notToday" })
  T.eq({ Game.startRun(db, "invasion_frost_lesser", 5, { now = monday }) }, { nil, "notToday" })
  T.eq({ Game.startRun(db, lesser, 5) }, { nil, "noClock" })
  T.eq({ Daily.canStart(p, "elwynn", monday) }, { false, "unknownDungeon" })
  -- The daily is never "unlocked" in the chain's sense, and nothing in the chain changed.
  T.eq(p.dungeons[lesser], nil)
  -- Tuesday morning before the reset is still Monday's period.
  T.ok(Daily.canStart(p, lesser, { now = MON + DAY + 14 * H }), "Monday's invasion until the reset")
  T.eq({ Daily.canStart(p, lesser, { now = MON + DAY + 15 * H }) }, { false, "notToday" })
end)

------------------------------------------------------------------------ playing

T.test("a daily run: a normal victory for contracts, Rank and the first win of the day; no medal, trophy or unlock", function()
  local db = newDb()
  clear(db, "westfall")
  db.profile.contract = { key = "timber_wolf", progress = 0, need = 3 }
  local rankBefore = db.profile.adventurerRank and db.profile.adventurerRank.xp or 0
  local r = winRun(db, "invasion_fire_lesser", on(1))
  T.eq(r.result, "victory")
  T.eq(r.firstClear, true)
  T.eq(r.dungeon, "invasion_fire_lesser")
  T.eq(r.contract.gained, 1, "contract progress")
  T.ok(db.profile.adventurerRank.xp > rankBefore, "Rank EXP")
  T.eq(candles(r, "daily"), 2, "the first win of the day")
  T.eq(candles(r, "firstClear"), Daily.FIRST_CLEAR_CANDLES, "the daily's first clear")
  T.eq(#r.medals, 0)
  T.eq(r.unlocked, nil)
  T.eq(r.unlockedStage, nil)
  T.eq(#r.medalsMissed, 0)
  local rw = ns.Dungeons.invasion_fire_lesser.rewards
  T.eq(r.gold, rw.floorGold * 2 + rw.bossGold + rw.firstClearGold, "the tier's own first-clear gold")
  T.eq(db.profile.dungeons.invasion_fire_lesser.clears, 1)
  -- Replays: no stamina, any number of times; no more first clear.
  local r2 = winRun(db, "invasion_fire_lesser", on(1, 20), 9)
  T.eq(r2.firstClear, false)
  T.eq(candles(r2, "firstClear"), 0)
  T.eq(candles(r2, "daily"), 0, "the first win of the day pays once a day")
  T.eq(db.profile.dungeons.invasion_fire_lesser.clears, 2)
end)

T.test("first-clear Candle: once per daily, ever, whichever tier wins first", function()
  local db = newDb()
  clear(db, "westfall")
  clear(db, "shadowfang")
  -- Greater first this Monday: it pays.
  local r1 = winRun(db, "invasion_fire_greater", on(1))
  T.eq(candles(r1, "firstClear"), 1)
  -- Lesser next Monday (the Economy key would have expired by then): its own first-clear bonus, no second Candle.
  local nextMonday = { now = MON + 7 * DAY + 18 * H }
  local r2 = winRun(db, "invasion_fire_lesser", nextMonday)
  T.eq(r2.firstClear, true, "the tier's own first clear")
  T.eq(candles(r2, "firstClear"), 0, "the daily paid already")
  -- Another daily pays its own.
  local r3 = winRun(db, "invasion_frost_lesser", on(2))
  T.eq(candles(r3, "firstClear"), 1)
  T.ok(Daily.cleared(db.profile, "invasion_fire"))
  T.ok(not Daily.cleared(db.profile, "invasion_nature"))
  T.eq(Daily.oneTimeCandles(), 7)
end)

T.test("a run begun before the reset plays on after it and pays", function()
  local db = newDb()
  clear(db, "westfall")
  local beforeReset = { now = MON + DAY + 14 * H + 3000 }   -- Tuesday 14:50 UTC, Monday's period
  local afterReset = { now = MON + DAY + 16 * H }            -- Tuesday's period: Monday's invasion has left
  local r = winRun(db, "invasion_fire_lesser", beforeReset, 5, afterReset)
  T.eq(r.result, "victory")
  T.eq(candles(r, "firstClear"), 1)
  T.eq({ Game.startRun(db, "invasion_fire_lesser", 5, { now = afterReset }) }, { nil, "notToday" }, "but no new one")
end)

T.test("essence: an invasion's floors drop the day's essence on every run, on their own stream", function()
  local function rate(key, n)
    local hits = 0
    for seed = 1, n do
      local run = { dungeon = key, seed = seed }
      for _ = 1, 4 do
        local got = Daily.rollEssence(run)
        if got then
          T.eq(got, ns.DailyDungeons[Daily.spec(key).key].essence)
          hits = hits + 1
        end
      end
    end
    return hits / (n * 4)
  end
  T.near(rate("invasion_frost_lesser", 400), 0.5, 0.05, "Lesser")
  T.near(rate("invasion_frost_greater", 400), 0.75, 0.05, "Greater")
  T.eq(Daily.rollEssence({ dungeon = "treasure_vault_lesser", seed = 3 }), nil, "the Vault has no essence")
  T.ok(not Daily.dropsEssence({ dungeon = "darkmoon_faire_greater" }), "nor the Faire")
  T.ok(not Daily.dropsEssence({ dungeon = "westfall" }))
  -- A first clear drops it too, and the run's other streams are untouched.
  local db = newDb()
  clear(db, "westfall")
  local got = 0
  for seed = 1, 6 do
    local r = winRun(db, "invasion_holy_lesser", on(4), seed)
    for _, it in ipairs(r.items) do if it == "holy_essence" then got = got + 1 end end
    for _, it in ipairs(T.noIdols(r.items)) do T.eq(it, "holy_essence", "only the day's essence") end
  end
  T.ok(got >= 3, "about one in two floors: " .. got)
  T.ok(db.profile.items.holy_essence == got)
end)

T.test("the Darkmoon Faire: double creature XP, triple in its week; Rank EXP is the base; Rested stacks", function()
  local function run(clock, rested)
    local db = newDb()
    clear(db, "westfall")
    for _, e in pairs(db.profile.collection) do e.level = 1; e.xp = 0 end
    if rested then
      db.profile.adventurerRank = db.profile.adventurerRank or { xp = 0, rest = 0 }
      db.profile.adventurerRank.rest = ns.Rank.REST_RUN or 8 * 3600
    end
    local before = db.profile.adventurerRank and db.profile.adventurerRank.xp or 0
    local r = winRun(db, "darkmoon_faire_lesser", clock)
    return r, db.profile.adventurerRank.xp - before
  end
  local rw = ns.Dungeons.darkmoon_faire_lesser.rewards
  local base = rw.floorXp * 2 + rw.bossXp + rw.firstClearXp
  local late, rankLate = run({ now = SUN_LATE + 18 * H })
  T.eq(late.xp, base * 2, "double creature XP")
  T.eq(late.dailyXpMult, 2, "the result names the multiplier")
  T.eq(rankLate, base, "Rank EXP is the base")
  local faire, rankFaire = run({ now = SUN_FAIRE + 18 * H })
  T.eq(faire.xp, base * 3, "triple in the Faire's week")
  T.eq(rankFaire, base)
  local rested, rankRested = run({ now = SUN_LATE + 18 * H }, true)
  T.eq(rested.xp, (base + math.floor(base / 2)) * 2, "Rested's +50% then the Faire's x2")
  T.eq(rankRested, base * 2, "Rested doubles Rank EXP as usual")
  -- An invasion has no multiplier.
  local db = newDb()
  clear(db, "westfall")
  local inv = winRun(db, "invasion_fire_lesser", on(1))
  local irw = ns.Dungeons.invasion_fire_lesser.rewards
  T.eq(inv.xp, irw.floorXp * 2 + irw.bossXp + irw.firstClearXp)
end)

T.test("a Faire run keeps the week it began in", function()
  local db = newDb()
  clear(db, "westfall")
  local run = assert(Game.startRun(db, "darkmoon_faire_lesser", 5, { now = SUN_FAIRE + 18 * H }))
  T.eq(run.daily.xpMult, 3)
  T.eq(run.daily.faire, true)
  T.eq(run.daily.key, "darkmoon_faire")
  T.eq(run.daily.tier, "lesser")
end)

T.test("a saved daily run survives a reload", function()
  local db = newDb()
  clear(db, "westfall")
  assert(Game.startRun(db, "invasion_nature_lesser", 5, { now = on(3) }))
  local saved = ns.Util.deepCopy(db)
  local back = Game.init(saved)
  T.ok(back.run and back.run.dungeon == "invasion_nature_lesser", "the run is still there")
  T.eq(back.run.daily.key, "invasion_nature")
end)

T.test("bossScale: a daily tier scales its boss; a floor without it keeps the boss unscaled", function()
  local function bossHp(key, clock)
    local db = newDb()
    clear(db, "westfall")
    clear(db, "shadowfang")
    assert(Game.startRun(db, key, 5, { now = clock }))
    local run = db.run
    run.floor = run.floors
    local spec = ns.Stages.floors(run)[run.floor]
    for _, e in ipairs(ns.Run.floorEnemies(run, ns.RNG.new(3), false)) do
      if e.boss then return e.maxHp, spec end
    end
  end
  for _, key in ipairs({ "invasion_shadow_lesser", "invasion_shadow_greater" }) do
    local hp, spec = bossHp(key, on(5))
    T.ok(spec.bossScale and spec.bossScale ~= 1, key .. " has a boss scale")
    T.eq(hp, math.floor(ns.Enemies.void_reaver.hp * spec.bossScale + 0.5), key .. " boss HP")
  end
  local lesser = bossHp("invasion_shadow_lesser", on(5))
  local greater = bossHp("invasion_shadow_greater", on(5))
  T.ok(greater > 2 * lesser, "Greater's boss is far sturdier")
  -- A chain dungeon's boss floor has no bossScale: Hogger is as written.
  T.eq(ns.Dungeons.elwynn.floors[4].bossScale, nil)
  local e = ns.Run.makeEnemy("hogger", 1, true)
  T.eq(e.maxHp, ns.Enemies.hogger.hp)
end)

-- Wave 4 integration: Ragefire Chasm is painted (#69), so the Fire Invasion borrows its lava.
T.test("the Fire Invasion borrows Ragefire Chasm's painted stage", function()
  T.eq(ns.DailyDungeons.invasion_fire.scenery, "ragefire")
  T.eq(ns.StageArt.invasion_fire_lesser, ns.StageArt.ragefire)
  T.eq(ns.StageArt.invasion_fire_greater, ns.StageArt.ragefire)
end)
