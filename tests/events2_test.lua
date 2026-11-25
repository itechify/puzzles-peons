local T, ns = ...
-- #94: six more holidays on #73's framework (Content/Events2.lua, the window rules in Core/Events.lua): Love is in the Air,
-- Noblegarden, Children's Week, the Midsummer Fire Festival, Brewfest and Pilgrim's Bounty. The window rules against the dates
-- WoW announced (see docs/DESIGN.md "Six more holidays" for the sources), the overlap of two events, the yearly Candles,
-- the limited recruits, each twist's actions, and a run of every new dungeon.
local Game, Board, Events, Economy, Stages = ns.Game, ns.Board, ns.Events, ns.Economy, ns.Stages

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local H, DAY = 3600, 86400

local NEW = { "love_is_in_the_air", "noblegarden", "childrens_week", "midsummer", "brewfest", "pilgrims_bounty" }

local function at(y, m, d, hour)
  return { now = Events._dayOf(y, m, d) * DAY + (hour or 18) * H }
end

local function ymd(day) return { Events.civil(day) } end

-- The window of an event in a year as { { y, m, d }, { y, m, d } }.
local function win(key, year)
  local a, b = Events.window(ns.EventDefs[key], year)
  return { ymd(a), ymd(b) }
end

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  for _, e in pairs(db.profile.collection) do e.level = 25 end
  db.profile.dungeons.westfall = { unlocked = true, clears = 1 }
  return db
end

local function winFloor(db, clock, keep)
  local alive = {}
  for _, e in ipairs(db.run.enemies) do if not e.dead then alive[#alive + 1] = e end end
  table.sort(alive, function(a, b) return (a.boss and 1 or 0) > (b.boss and 1 or 0) end)
  for i, e in ipairs(alive) do
    if i == 1 then
      e.hp, e.def, e.status = 1, 0, {}
      if not keep then e.recruit = nil end
    else e.dead, e.hp = true, 0 end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH, clock)
end

local function winRun(db, key, stage, clock, keep)
  local run, why = Game.startRun(db, key, 5, { now = clock, stage = stage })
  assert(run, why)
  while db.run do winFloor(db, clock, keep) end
  return db.lastResult
end

local function candles(result, source)
  local n = 0
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if g.source == source then n = n + g.amount end
  end
  return n
end

------------------------------------------------------------------------ the date rules

T.test("Western Easter, US Thanksgiving and the weekday helper agree with the calendar", function()
  local easter = { [2018] = { 4, 1 }, [2022] = { 4, 17 }, [2023] = { 4, 9 }, [2024] = { 3, 31 }, [2025] = { 4, 20 },
    [2026] = { 4, 5 }, [2027] = { 3, 28 }, [2038] = { 4, 25 }, [2040] = { 4, 1 } }
  for y, md in pairs(easter) do T.eq(ymd(Events.easter(y)), { y, md[1], md[2] }, "Easter " .. y) end
  local thanks = { [2022] = 24, [2023] = 23, [2024] = 28, [2025] = 27, [2026] = 26, [2027] = 25, [2028] = 23 }
  for y, d in pairs(thanks) do T.eq(ymd(Events.thanksgiving(y)), { y, 11, d }, "Thanksgiving " .. y) end
  -- 0 = Sunday: Jan 1 2026 was a Thursday, Easter is always a Sunday.
  T.eq(Events._weekdayOf(Events._dayOf(2026, 1, 1)), 4)
  for y = 1990, 2060 do T.eq(Events._weekdayOf(Events.easter(y)), 0, "Easter " .. y .. " is a Sunday") end
  for y = 1990, 2060 do
    local t = Events.thanksgiving(y)
    T.eq(Events._weekdayOf(t), 4, "Thanksgiving " .. y .. " is a Thursday")
    local _, _, d = Events.civil(t)
    T.ok(d >= 22 and d <= 28, "the fourth Thursday of November falls on the 22nd to the 28th")
  end
  -- The first Monday on or after Feb 3: the day itself when it is a Monday.
  T.eq(ymd(Events.weekdayOnOrAfter(2025, 2, 3, 1)), { 2025, 2, 3 })
  T.eq(ymd(Events.weekdayOnOrAfter(2026, 2, 3, 1)), { 2026, 2, 9 })
end)

-- Every window WoW announced that the rules were fitted to (docs/DESIGN.md lists the sources), plus the fixed ones.
T.test("each rule reproduces the announced windows", function()
  -- Love is in the Air: a Monday, two weeks (2023 Feb 6 to 20, 2024 Feb 5 to 19, 2025 Feb 3 to 17, 2026 Feb 9 to 23).
  T.eq(win("love_is_in_the_air", 2023), { { 2023, 2, 6 }, { 2023, 2, 20 } })
  T.eq(win("love_is_in_the_air", 2024), { { 2024, 2, 5 }, { 2024, 2, 19 } })
  T.eq(win("love_is_in_the_air", 2025), { { 2025, 2, 3 }, { 2025, 2, 17 } })
  T.eq(win("love_is_in_the_air", 2026), { { 2026, 2, 9 }, { 2026, 2, 23 } })
  -- Noblegarden: Easter Monday for a week (2024 Apr 1 to 8, 2014 and 2025 Apr 21 to 28, 2026 Apr 6 to 13).
  T.eq(win("noblegarden", 2024), { { 2024, 4, 1 }, { 2024, 4, 8 } })
  T.eq(win("noblegarden", 2025), { { 2025, 4, 21 }, { 2025, 4, 28 } })
  T.eq(win("noblegarden", 2014), { { 2014, 4, 21 }, { 2014, 4, 28 } })
  T.eq(win("noblegarden", 2026), { { 2026, 4, 6 }, { 2026, 4, 13 } })
  -- Children's Week: a Monday, a week (2024 Apr 29 to May 6, 2025 Apr 28 to May 5, 2026 Apr 27 to May 4). An undated
  -- Blizzard post says Apr 30 to May 7; it fits the rule if it is 2018 and is not counted.
  T.eq(win("childrens_week", 2024), { { 2024, 4, 29 }, { 2024, 5, 6 } })
  T.eq(win("childrens_week", 2025), { { 2025, 4, 28 }, { 2025, 5, 5 } })
  T.eq(win("childrens_week", 2026), { { 2026, 4, 27 }, { 2026, 5, 4 } })
  -- Midsummer and Brewfest are fixed dates.
  for _, y in ipairs({ 2023, 2026, 2031 }) do
    T.eq(win("midsummer", y), { { y, 6, 21 }, { y, 7, 5 } })
    T.eq(win("brewfest", y), { { y, 9, 20 }, { y, 10, 6 } })
  end
  -- Pilgrim's Bounty: the Sunday before Thanksgiving to the Sunday after (2022 Nov 20 to 27, 2023 Nov 19 to 26,
  -- 2025 Nov 23 to 30, 2026 Nov 22 to 29).
  T.eq(win("pilgrims_bounty", 2022), { { 2022, 11, 20 }, { 2022, 11, 27 } })
  T.eq(win("pilgrims_bounty", 2023), { { 2023, 11, 19 }, { 2023, 11, 26 } })
  T.eq(win("pilgrims_bounty", 2025), { { 2025, 11, 23 }, { 2025, 11, 30 } })
  T.eq(win("pilgrims_bounty", 2026), { { 2026, 11, 22 }, { 2026, 11, 29 } })
end)

T.test("every new window is a Monday-to-Monday or Sunday-to-Sunday span that never leaves its season, for 60 years", function()
  for y = 2000, 2060 do
    local a, b = Events.window(ns.EventDefs.love_is_in_the_air, y)
    T.eq({ Events._weekdayOf(a), Events._weekdayOf(b), b - a }, { 1, 1, 14 })
    local _, m, d = Events.civil(a)
    T.ok(m == 2 and d >= 3 and d <= 9, "Love starts Feb 3 to 9 in " .. y)
    a, b = Events.window(ns.EventDefs.noblegarden, y)
    T.eq({ Events._weekdayOf(a), Events._weekdayOf(b), b - a }, { 1, 1, 7 })
    _, m = Events.civil(a)
    T.ok(m == 3 or m == 4, "Noblegarden starts in March or April in " .. y)
    a, b = Events.window(ns.EventDefs.childrens_week, y)
    T.eq({ Events._weekdayOf(a), Events._weekdayOf(b), b - a }, { 1, 1, 7 })
    _, m, d = Events.civil(a)
    T.ok((m == 4 and d >= 27) or (m == 5 and d <= 3), "Children's Week starts Apr 27 to May 3 in " .. y)
    a, b = Events.window(ns.EventDefs.pilgrims_bounty, y)
    T.eq({ Events._weekdayOf(a), Events._weekdayOf(b), b - a }, { 0, 0, 7 })
  end
end)

T.test("each new event is live inside its window only, and the banner's event follows the date", function()
  local function liveKeys(clock)
    local out = {}
    for _, o in ipairs((Events.live(clock))) do out[#out + 1] = o.key end
    return out
  end
  T.eq(liveKeys(at(2026, 11, 24)), { "pilgrims_bounty" }, "today is inside Pilgrim's Bounty")
  T.eq(liveKeys(at(2026, 11, 21)), {})
  T.eq(liveKeys(at(2026, 11, 22)), { "pilgrims_bounty" })
  T.eq(liveKeys(at(2026, 11, 29)), { "pilgrims_bounty" }, "its last day")
  T.eq(liveKeys(at(2026, 11, 30)), {})
  T.eq(liveKeys(at(2027, 6, 20)), {})
  T.eq(liveKeys(at(2027, 6, 21)), { "midsummer" })
  T.eq(liveKeys(at(2027, 7, 5)), { "midsummer" })
  T.eq(liveKeys(at(2027, 9, 19)), {})
  T.eq(liveKeys(at(2027, 9, 20)), { "brewfest" })
  T.eq(liveKeys(at(2027, 10, 6)), { "brewfest" })
  T.eq(liveKeys(at(2026, 4, 5)), {}, "Easter Sunday itself is not Noblegarden (Easter Monday starts it)")
  T.eq(liveKeys(at(2026, 4, 6)), { "noblegarden" })
  T.eq(liveKeys(at(2026, 4, 27)), { "childrens_week" })
  T.eq(liveKeys(at(2026, 5, 4)), { "childrens_week" })
  T.eq(liveKeys(at(2026, 5, 5)), {})
  -- The same reset rule as the first three: before the reset the old day's period is still live.
  T.eq(liveKeys(at(2026, 11, 22, 14)), {}, "before the reset that opens Pilgrim's Bounty")
  T.eq(liveKeys(at(2026, 11, 30, 14)), { "pilgrims_bounty" }, "until the reset after its last day")
  local u = Events.upcoming(at(2026, 11, 30))
  T.eq({ u.key, u.year }, { "winter_veil", 2026 }, "after Pilgrim's Bounty the next one is Winter Veil")
  T.eq(Events.upcoming(at(2027, 5, 10)).key, "midsummer")
end)

------------------------------------------------------------------------ two events at once

T.test("overlaps: only the Lunar Festival with Love is the Air and Noblegarden with Children's Week ever coincide; never three", function()
  local seen, most = {}, 0
  for y = 2024, 2040 do
    local from, to = Events._dayOf(y, 1, 1), Events._dayOf(y, 12, 31)
    for day = from, to do
      local y2, m2, d2 = Events.civil(day)
      local date = ns.Daily.date(at(y2, m2, d2))
      local keys = {}
      for _, key in ipairs(ns.EventOrder) do
        if Events.liveOn(ns.EventDefs[key], date) then keys[#keys + 1] = key end
      end
      most = math.max(most, #keys)
      if #keys == 2 then seen[table.concat(keys, "+")] = (seen[table.concat(keys, "+")] or 0) + 1 end
    end
  end
  T.eq(most, 2, "never more than two at once")
  -- And never more than two different events in any seven days, so the event family's weekly guard cap (8 = two events' 4
  -- each) holds.
  local weekMost = 0
  for y = 2024, 2040 do
    for day = Events._dayOf(y, 1, 1), Events._dayOf(y, 12, 31) do
      local liveKeys = {}
      for k = 0, 6 do
        local y2, m2, d2 = Events.civil(day + k)
        local date = ns.Daily.date(at(y2, m2, d2))
        for _, key in ipairs(ns.EventOrder) do
          if Events.liveOn(ns.EventDefs[key], date) then liveKeys[key] = true end
        end
      end
      local n = 0
      for _ in pairs(liveKeys) do n = n + 1 end
      weekMost = math.max(weekMost, n)
    end
  end
  T.ok(weekMost <= 2, "at most two events in any seven days, got " .. weekMost)
  for pair in pairs(seen) do
    T.ok(pair == "lunar_festival+love_is_in_the_air" or pair == "noblegarden+childrens_week", "unexpected overlap " .. pair)
  end
  T.ok(seen["lunar_festival+love_is_in_the_air"], "the Lunar Festival and Love is in the Air do meet in some years")
  -- Both are listed, in ns.EventOrder (the Lunar Festival first), each with its own occurrence.
  local list = Events.live(at(2026, 2, 18))
  T.eq({ list[1].key, list[2].key }, { "lunar_festival", "love_is_in_the_air" })
  T.eq({ list[1].year, list[2].year }, { 2026, 2026 })
  T.eq(Events.current(at(2026, 2, 18)).key, "lunar_festival")
  T.eq(Events.liveNow("love_is_in_the_air", at(2026, 2, 18)).key, "love_is_in_the_air")
  -- Both stay playable on that day, and each pays its own yearly Candles into the event family's guard cap.
  local db = newDb()
  local clock = at(2026, 2, 18)
  local r1 = winRun(db, "event_lunar_festival", "nighthaven", clock)
  local r2 = winRun(db, "event_love_is_in_the_air", "apothecarium", clock)
  T.eq({ candles(r1, "event"), candles(r2, "event") }, { 1, 1 })
  T.eq(db.profile.events.lunar_festival.year, 2026)
  T.eq(db.profile.events.love_is_in_the_air.year, 2026)
  T.ok(Economy.CAPS.event >= 2 * Events.candles("love_is_in_the_air"), "the weekly guard holds two events' Candles")
end)

------------------------------------------------------------------------ the dungeons and the yearly Candles

T.test("each new event is a staged event dungeon outside the chain, with its own scenery, boss recruit and gift", function()
  for _, key in ipairs(NEW) do
    local spec = ns.EventDefs[key]
    T.ok(spec, key .. " is defined")
    T.eq(spec.key, key)
    local d = ns.Dungeons[spec.dungeon]
    T.ok(d, key .. " has its dungeon")
    T.eq({ d.kind, d.event, #d.stages }, { "event", key, 3 })
    T.eq(d.art.background, key)
    T.ok(ns.StageArt[spec.dungeon], key .. " has painted stage layers")
    for _, layer in ipairs(ns.StageArt[spec.dungeon].layers) do T.ok(layer.tex:find(key, 1, true), key .. " layer " .. layer.tex) end
    T.eq(d.medals, nil)
    T.eq(d.heroic, nil)
    T.eq(d.unlock, nil)
    for _, k in ipairs(ns.DungeonOrder) do T.ok(k ~= spec.dungeon, key .. " is not a chain step") end
    T.ok(spec.window, key .. " has a window")
    T.ok(spec.gift and spec.gift.name and spec.gift.icon, key .. " has a gift")
    -- The last stage's boss brings the limited recruit, and it shares the boss's main colour.
    local last = Stages.main(spec.dungeon).floors
    local boss = ns.Enemies[last[#last].boss]
    T.eq(boss.recruit, spec.recruit, key .. "'s boss drops its recruit")
    T.eq(ns.Creatures[spec.recruit].limited, key)
    T.eq(ns.Creatures[spec.recruit].rarity, 3)
    for _, a in ipairs(ns.Creatures[spec.recruit].awakenings) do T.ok(ns.Awakenings[a], a .. " exists") end
    T.ok(ns.Actives[ns.Creatures[spec.recruit].active], key .. "'s recruit has its active")
    T.ok(ns.Leaders[ns.Creatures[spec.recruit].leader], key .. "'s recruit has its leader")
    T.eq(Events.candles(key), 4, key .. " pays 4 Candles a year")
    T.ok(not ns.Progression.contractable(spec.recruit), "the limited recruit is not a contract target")
  end
  T.eq(Events.yearCandles(), 36, "nine events, 4 a year each")
  T.eq(Events.candles("hallows_end") + Events.candles("winter_veil") + Events.candles("lunar_festival"), 12)
  local n = 0
  for _, key in ipairs(NEW) do n = n + Events.candles(key) end
  T.eq(n, 24, "the six new events add 24 a year")
  -- The pool of three-star draws never offers a limited recruit.
  for _, key in ipairs(NEW) do
    for _, k in ipairs(ns.Draws and ns.Draws.pool and ns.Draws.pool(3) or {}) do T.ok(k ~= ns.EventDefs[key].recruit) end
  end
end)

T.test("every enemy of every new event has a verified display and uses actions that exist", function()
  local function camel(s) return (s:gsub("_(%w)", function(c) return c:upper() end)) end
  for _, key in ipairs(NEW) do
    for _, s in ipairs(Stages.list(ns.EventDefs[key].dungeon)) do
      for _, f in ipairs(s.floors) do
        local names = {}
        for _, e in ipairs(f.pool or {}) do names[#names + 1] = e end
        if f.boss then names[#names + 1] = f.boss end
        if f.elite then names[#names + 1] = f.elite end
        for _, e in ipairs(f.adds or {}) do names[#names + 1] = e end
        for _, ek in ipairs(names) do
          local e = ns.Enemies[ek]
          T.ok(e, ek .. " exists")
          T.ok(ns.AssetIds.creatures[camel(e.asset)], ek .. ": " .. e.asset .. " is a verified display")
          for _, ak in ipairs(e.pattern) do T.ok(ns.EnemyActions[ak], ek .. " uses " .. ak) end
          if e.preemptive then T.ok(ns.EnemyActions[e.preemptive], ek .. " opens with " .. e.preemptive) end
        end
      end
    end
    local c = ns.Creatures[ns.EventDefs[key].recruit]
    T.ok(ns.AssetIds.creatures[camel(c.asset)], c.key .. " has a verified display")
  end
end)

------------------------------------------------------------------------ the twists

local function bossOf(key)
  local last = Stages.main(ns.EventDefs[key].dungeon).floors
  return ns.Enemies[last[#last].boss]
end

local function usesAction(e, action)
  if e.preemptive == action then return true end
  for _, a in ipairs(e.pattern) do if a == action then return true end end
  return false
end

T.test("each twist is a rule the game already has, on the event's last boss: perfume and cologne, hidden eggs, ice and flame, a spinning brew, a feast table", function()
  local hummel = bossOf("love_is_in_the_air")
  T.ok(usesAction(hummel, "perfume_spray") and usesAction(hummel, "cologne_cloud"), "Hummel buffs and debuffs")
  T.eq(ns.EnemyActions.perfume_spray, { action = "convert", name = "Perfume Spray", from = "frost", to = "heal", icon = ns.EnemyActions.perfume_spray.icon })
  T.eq(ns.EnemyActions.cologne_cloud.action, "blight")
  local rabbit = bossOf("noblegarden")
  T.ok(usesAction(rabbit, "egg_hunt"))
  T.eq(ns.EnemyActions.egg_hunt.action, "hide")
  T.eq(ns.EventDefs.noblegarden.gift.perFloor, 55, "the egg hunt pays 55 gold a floor, a little over the elders' 40")
  T.ok(ns.EventDefs.noblegarden.gift.perFloor > ns.EventDefs.lunar_festival.gift.perFloor)
  local ahune = bossOf("midsummer")
  T.ok(usesAction(ahune, "ice_block") and usesAction(ahune, "keepers_flame"), "ice to melt and a flame to melt it")
  T.eq(ns.EnemyActions.ice_block.action, "lock")
  T.eq({ ns.EnemyActions.keepers_flame.from, ns.EnemyActions.keepers_flame.to }, { "frost", "fire" })
  local coren = bossOf("brewfest")
  T.ok(usesAction(coren, "hops_haze") and usesAction(coren, "direbrew_kegs"))
  T.eq(ns.EnemyActions.hops_haze.action, "spinners")
  T.eq(ns.EnemyActions.keg_toss.action, "bombs")
  T.eq(ns.EnemyActions.direbrew_kegs.action, "bombs")
  T.ok(ns.EnemyActions.keg_toss.n * ns.EnemyActions.keg_toss.mult < ns.EnemyActions.direbrew_kegs.n * ns.EnemyActions.direbrew_kegs.mult, "the trash mobs' kegs are lighter than Coren's")
  local tom = bossOf("pilgrims_bounty")
  T.ok(usesAction(tom, "feast_table"))
  T.eq({ ns.EnemyActions.feast_table.from, ns.EnemyActions.feast_table.to }, { "nature", "heal" })
  -- The twists are the last stages' only: the lead-up stages bring their own, smaller ones.
  local gentle = bossOf("childrens_week")
  T.ok(gentle.atk < hummel.atk, "Children's Week is the gentle one")
end)

------------------------------------------------------------------------ playing them

T.test("each new event dungeon plays through: the stages open in order, pay yearly Candles once, and the last drops the recruit", function()
  local clocks = { love_is_in_the_air = at(2026, 2, 12), noblegarden = at(2026, 4, 8), childrens_week = at(2026, 4, 29),
    midsummer = at(2026, 6, 25), brewfest = at(2026, 9, 25), pilgrims_bounty = at(2026, 11, 24) }
  local nextClocks = { love_is_in_the_air = at(2027, 2, 12), noblegarden = at(2027, 4, 1), childrens_week = at(2027, 5, 5),
    midsummer = at(2027, 6, 25), brewfest = at(2027, 9, 25), pilgrims_bounty = at(2027, 11, 24) }
  for _, key in ipairs(NEW) do
    local spec = ns.EventDefs[key]
    local db = newDb()
    local clock = clocks[key]
    local stages = Stages.list(spec.dungeon)
    local _, why = Game.startRun(newDb(), spec.dungeon, 5, { now = clock })
    T.eq(why, "stageLocked", key .. ": the last stage waits")
    T.eq({ Game.startRun(db, spec.dungeon, 5, { now = at(2026, 1, 5) }) }, { nil, "eventOver" }, key .. " closed outside its window")
    local total = 0
    for i, s in ipairs(stages) do
      local r = winRun(db, spec.dungeon, (not s.main) and s.key or nil, clock, true)
      T.eq(r.result, "victory", key .. " stage " .. i)
      total = total + candles(r, "event")
      T.ok(r.eventGift, key .. " pays a gift on every win")
    end
    T.eq(total, 4, key .. " pays 4 Candles the first time")
    T.ok(ns.Profile.lineEntry(db.profile, spec.recruit), key .. "'s boss brought " .. spec.recruit)
    -- A second pass the same year pays no Candles.
    local again = winRun(db, spec.dungeon, nil, clock)
    T.eq(candles(again, "event"), 0, key .. ": the same year pays none")
    -- Next year pays again.
    local nextYear = nextClocks[key]
    T.eq(candles(winRun(db, spec.dungeon, stages[1].key, nextYear), "event"), 1, key .. ": the next year pays again")
  end
end)

T.test("the gifts: gold or an item on every win, the Noblegarden eggs per floor", function()
  local db = newDb()
  Game.startRun(db, "event_noblegarden", 5, { now = at(2026, 4, 8), stage = "goldshire_meadow" })
  local gift = Events.rollGift(db.run)
  T.eq(gift.name, "Brightly Colored Egg")
  T.eq(gift.gold, 55 * #Stages.floors(db.run))
  db = newDb()
  Game.startRun(db, "event_brewfest", 5, { now = at(2026, 9, 25), stage = "thunderbrew_distillery" })
  gift = Events.rollGift(db.run)
  T.ok(gift.gold or gift.item, "a roll")
  T.eq(gift.name, "Brewfest Prize")
end)
