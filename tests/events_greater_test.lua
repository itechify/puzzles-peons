local T, ns = ...
-- #102: the holidays' Greater tier (Core/Events.lua, Content/Events.lua), the way the dailies have Lesser and Greater: its
-- gate, its levels, no yearly Candles, its gift's gold, the limited recruit's level; and the Quartermaster's Idol row
-- (Content/Quartermaster.lua) that hides while every owned awakening is open.
local Game, Board, Events, Stages = ns.Game, ns.Board, ns.Events, ns.Stages

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local H, DAY = 3600, 86400

local function at(y, m, d, hour)
  return { now = Events._dayOf(y, m, d) * DAY + (hour or 18) * H }
end

local function newDb(level)
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  for _, e in pairs(db.profile.collection) do e.level = level or 30 end
  return db
end

local function clear(db, key)
  db.profile.dungeons[key] = { unlocked = true, clears = 1 }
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

local function winRun(db, key, stage, clock, seed, keep)
  local run, why = Game.startRun(db, key, seed or 5, { now = clock, stage = stage })
  assert(run, why)
  while db.run do winFloor(db, clock, keep) end
  return db.lastResult
end

local function candles(result, source)
  local n = 0
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if not source or g.source == source then n = n + g.amount end
  end
  return n
end

local WV = at(2026, 12, 20)

T.test("#102: every holiday has a Greater tier: the same stages at levels 30, 35 and 40, its own keys, outside the chain", function()
  T.eq(ns.EventGates, { lesser = "westfall", greater = "gnomeregan" })
  T.eq(ns.Dungeons.gnomeregan.recommended, 30, "the gate sits at the Greater tier's first level")
  for _, key in ipairs(ns.EventOrder) do
    local spec = ns.EventDefs[key]
    local gk = spec.tiers and spec.tiers.greater
    T.eq(gk, spec.dungeon .. "_greater", key .. " has a Greater dungeon")
    T.eq(spec.tiers.lesser, spec.dungeon)
    T.ok(Events.isEvent(gk) and Events.isGreater(gk) and not Events.isGreater(spec.dungeon), key .. " tiers")
    T.eq(Events.spec(gk), spec, "the Greater dungeon names its event")
    T.eq(Events.tierDungeon(key, "greater"), gk)
    T.eq(Events.tierDungeon(gk, "lesser"), spec.dungeon)
    local lesser, greater = Stages.list(spec.dungeon), Stages.list(gk)
    T.eq(#greater, #lesser, key .. ": the same number of stages")
    local levels = {}
    for i, s in ipairs(greater) do
      levels[i] = s.recommended
      T.eq(s.name, lesser[i].name, key .. ": the same stage names")
      T.eq(#s.floors, #lesser[i].floors, key .. ": the same floors")
      if not s.main then T.eq(s.key, lesser[i].key .. "_greater", key .. ": its own stage keys") end
      T.ok(s.rewards.floorXp > lesser[i].rewards.floorXp and s.rewards.floorGold > lesser[i].rewards.floorGold,
        key .. ": scaled XP and gold")
      for f, floor in ipairs(s.floors) do
        T.ok(floor.scale > lesser[i].floors[f].scale, key .. ": scaled enemies")
      end
    end
    T.eq(levels, { 30, 35, 40 })
    T.eq(ns.Dungeons[gk].name, spec.title .. ", Greater")
    T.ok(ns.StageArt[gk] ~= nil and ns.StageArt[gk] == ns.StageArt[spec.dungeon], key .. ": the Lesser tier's painted stage")
    for _, d in ipairs(ns.DungeonOrder) do T.ok(d ~= gk, "not a chain step") end
  end
  -- Events.dungeons still lists one dungeon an event (the Lesser), so the Book and the Candle budget count each once.
  T.eq(#Events.dungeons(), #ns.EventOrder)
end)

T.test("#102: the Greater tier opens with a Gnomeregan clear, inside the window, its stages in order", function()
  local db = newDb()
  local gk = "event_winter_veil_greater"
  clear(db, "westfall")
  T.eq({ Game.startRun(db, gk, 1, { now = WV }) }, { nil, "eventTierLocked" })
  T.eq(Events.isOpen(db.profile, "event_winter_veil"), true, "the Lesser tier opened with Westfall")
  clear(db, "gnomeregan")
  T.eq(Events.isOpen(db.profile, gk), true)
  T.eq({ Game.startRun(db, gk, 1, { now = at(2026, 11, 1) }) }, { nil, "eventOver" })
  T.eq({ Game.startRun(db, gk, 1, { now = WV }) }, { nil, "stageLocked" }, "the last stage waits for the two before it")
  local run = Game.startRun(db, gk, 1, { now = WV, stage = "snowy_road_greater" })
  T.ok(run ~= nil, "the first stage starts")
  T.eq(run.event, { key = "winter_veil", year = 2026 })
end)

T.test("#102: a Greater win pays its XP, gold and gift but no Candles; the Lesser keeps the year's 36", function()
  local db = newDb()
  clear(db, "westfall")
  clear(db, "gnomeregan")
  local r = winRun(db, "event_winter_veil_greater", "snowy_road_greater", WV)
  T.eq(r.result, "victory")
  T.eq(candles(r, "event"), 0, "no yearly Candles")
  T.eq(candles(r, "firstClear"), 0, "no stage first-clear Candle either")
  T.eq(db.profile.events, nil, "and the year's record is not written")
  T.ok(r.firstClear and r.gold >= ns.Dungeons.event_winter_veil_greater.stages[1].rewards.firstClearGold, "its first clear's gold")
  -- The Lesser stage still pays its Candle that year.
  local l = winRun(db, "event_winter_veil", "snowy_road", WV)
  T.eq(candles(l, "event"), 1)
  T.eq(Events.yearCandles(), 36, "the yearly event budget")
  T.eq(Events.yearlyCandles(db.profile, { dungeon = "event_hallows_end_greater", event = { key = "hallows_end", year = 2026 } }), 0)
end)

T.test("#102: the gift's gold is five times the Lesser's on the Greater tier, items unchanged", function()
  T.eq(Events.giftMult("event_winter_veil"), 1)
  T.eq(Events.giftMult("event_winter_veil_greater"), 5)
  T.eq(Events.giftMult("elwynn"), 1)
  for seed = 1, 40 do
    local a = Events.rollGift({ dungeon = "event_winter_veil", seed = seed })
    local b = Events.rollGift({ dungeon = "event_winter_veil_greater", seed = seed })
    if a.gold then T.eq(b.gold, a.gold * 5) else T.eq(b.item, a.item) end
  end
  local db = newDb()
  clear(db, "westfall")
  clear(db, "gnomeregan")
  local r = winRun(db, "event_lunar_festival_greater", "nighthaven_greater", at(2027, 2, 10))
  T.eq(r.eventGift, { name = "Elder coins", gold = 40 * 3 * 5 })
end)

T.test("#102: the limited recruit won on the Greater tier joins at level 30; on the Lesser at level 1; a duplicate keeps its level", function()
  local db = newDb(40)
  clear(db, "westfall")
  clear(db, "gnomeregan")
  local gk = "event_winter_veil_greater"
  T.eq(Events.recruitLevel(gk, "metzen_the_reindeer"), 30)
  T.eq(Events.recruitLevel(gk, "tiny_snowman"), nil, "only the event's own recruit")
  T.eq(Events.recruitLevel("event_winter_veil", "metzen_the_reindeer"), nil)
  winRun(db, gk, "snowy_road_greater", WV)
  winRun(db, gk, "alterac_foothills_greater", WV)
  local r = winRun(db, gk, nil, WV, 5, true)
  local got
  for _, rec in ipairs(r.recruits) do if rec.key == "metzen_the_reindeer" then got = rec end end
  T.ok(got and not got.duplicate, "the boss brings Metzen on the first win")
  local e = db.profile.collection[got.uid]
  T.eq({ e.level, e.xp }, { 30, 0 })
  -- A Lesser win of the same recruit is a duplicate: the first copy keeps its level, the new copy stays at 1.
  local db2 = newDb(25)
  clear(db2, "westfall")
  winRun(db2, "event_winter_veil", "snowy_road", WV)
  winRun(db2, "event_winter_veil", "alterac_foothills", WV)
  local l = winRun(db2, "event_winter_veil", nil, WV, 5, true)
  for _, rec in ipairs(l.recruits) do
    if rec.key == "metzen_the_reindeer" then T.eq(db2.profile.collection[rec.uid].level, 1, "a Lesser recruit joins at 1") end
  end
end)

T.test("#102: the Quartermaster's Idol row is marked to show only while an awakening is locked", function()
  local idol
  for _, row in ipairs(ns.Quartermaster.permanent) do if row.item == "idol_of_awakening" then idol = row end end
  T.ok(idol and idol.whileLocked == true, "the Idol row carries whileLocked")
  for _, row in ipairs(ns.Quartermaster.permanent) do
    if row.item ~= "idol_of_awakening" then T.ok(not row.whileLocked, row.item .. " always shows") end
  end
end)
