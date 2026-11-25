local T, ns = ...
-- Stages inside dungeons (#64): the content shape, the unlock chain, what a lead-up stage pays and keeps, the main
-- stage as the dungeon it was, Save v10 and the one-time Candle count DESIGN.md quotes (rank milestones included, #65).
local Game, Board, Stages, Util, Save, Economy = ns.Game, ns.Board, ns.Stages, ns.Util, ns.Save, ns.Economy

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- The next move kills the floor (one enemy at 1 HP, the rest dead, a 3-combo board).
local function winFloor(db)
  local first = true
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then
      if first then e.hp, e.def, e.status, first = 1, 0, {}, false; e.recruit = nil
      else e.dead, e.hp = true, 0 end
    end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

local function winRun(db, dungeon, stage, seed)
  local run, why = Game.startRun(db, dungeon, seed or 5, stage and { stage = stage } or nil)
  assert(run, why)
  while db.run do winFloor(db) end
  return db.lastResult
end

local function chain()
  local out = {}
  for _, k in ipairs(ns.DungeonOrder) do if not ns.Dungeons[k].ranked then out[#out + 1] = k end end
  return out
end

------------------------------------------------------------------------ content

T.test("content: every chain dungeon is a list of stages that ends on the dungeon itself", function()
  local keys = {}
  for _, k in ipairs(ns.DungeonOrder) do keys[k] = true end
  local leadUps = 0
  for _, k in ipairs(chain()) do
    local d = ns.Dungeons[k]
    local list = Stages.list(k)
    T.ok(#list >= 2, k .. " has lead-up stages")
    local mains = 0
    for _, src in ipairs(d.stages) do if src.main then mains = mains + 1 end end
    T.eq(mains, 1, k .. " lists its main stage once")
    T.ok(d.stages[#d.stages].main, k .. ": the main stage is last")
    local main = list[#list]
    T.ok(main.main and main.key == k, k .. " main stage keeps the dungeon key")
    T.ok(main.floors == d.floors and main.rewards == d.rewards and main.recommended == d.recommended,
      k .. ": the main stage is the dungeon as it was")
    local prev = 0
    for i, s in ipairs(list) do
      T.eq(s.index, i)
      T.eq(s.count, #list)
      if not s.main then
        leadUps = leadUps + 1
        T.ok(not keys[s.key], s.key .. " is not a dungeon key")
        keys[s.key] = true
        T.ok(type(s.name) == "string" and s.name ~= "" and not s.name:find("[^%w%s',%-]"), s.key .. " name")
        T.ok(type(s.blurb) == "string" and #s.blurb > 10 and #s.blurb <= 70, s.key .. " blurb")
        T.ok(#s.floors >= 2 and #s.floors <= 4, s.key .. " is a short run of 2 to 4 floors")
        T.ok(s.recommended >= prev and s.recommended <= d.recommended, s.key .. " recommended level climbs to the dungeon's")
        prev = s.recommended
        for _, f in ipairs({ "floorXp", "floorGold", "bossXp", "bossGold", "firstClearXp", "firstClearGold" }) do
          T.ok(type(s.rewards[f]) == "number" and s.rewards[f] > 0, s.key .. " rewards." .. f)
          T.ok(s.rewards[f] < (d.rewards[f] or math.huge), s.key .. " pays less than the main stage: " .. f)
        end
        T.eq(s.rewards.trophy, nil, s.key .. ": the trophy stays on the main stage")
        for _, spec in ipairs(s.floors) do
          local list2 = { spec.boss, spec.elite }
          for _, e in ipairs(spec.bossPool or {}) do list2[#list2 + 1] = e end -- #92
          for _, e in ipairs(spec.adds or {}) do list2[#list2 + 1] = e end
          for _, e in ipairs(spec.pool or {}) do list2[#list2 + 1] = e end
          T.ok(spec.boss or spec.pool or spec.bossPool, s.key .. " floor shape")
          if spec.pool then T.ok(spec.count and spec.count[1] >= 1 and spec.count[2] >= spec.count[1], s.key .. " pool count") end
          for _, e in pairs(list2) do T.ok(ns.Enemies[e], s.key .. " enemy " .. tostring(e)) end
        end
      end
    end
  end
  T.eq(Stages.leadUpCount(), leadUps)
  -- The score-ranked Proving Grounds is one stage.
  T.eq(#Stages.list("proving_grounds"), 1)
  T.eq(Stages.list("nowhere"), {})
end)

T.test("content: a stage's recruits are ones its dungeon's main stage already drops (the Book and contracts stay true)", function()
  for _, k in ipairs(chain()) do
    local main = {}
    for _, r in ipairs(ns.Describe.dungeonDrops(k, nil)) do main[r.key] = true end
    for _, s in ipairs(Stages.list(k)) do
      if not s.main then
        for _, r in ipairs(ns.Describe.dungeonDrops(k, nil, s.key)) do
          T.ok(main[r.key], s.key .. " drops " .. r.key .. ", which the main stage of " .. k .. " does not")
        end
      end
    end
  end
end)

------------------------------------------------------------------------ unlocking

T.test("a new profile starts each dungeon at its first stage; the next stage opens with a clear", function()
  local db = newDb()
  local p = db.profile
  local list = Stages.list("elwynn")
  T.eq(Stages.frontier(p, "elwynn").key, list[1].key)
  T.eq({ Stages.progress(p, "elwynn") }, { 0, #list })
  T.ok(Stages.isOpen(p, "elwynn", list[1].key))
  T.eq(select(2, Stages.isOpen(p, "elwynn", list[2].key)), "stageLocked")
  T.eq(select(2, Game.startRun(db, "elwynn", 1, { stage = list[2].key })), "stageLocked")
  T.eq(select(2, Game.startRun(db, "elwynn", 1)), "stageLocked", "the main stage waits for the lead-up stages")
  T.eq(select(2, Game.startRun(db, "elwynn", 1, { stage = "no_such_stage" })), "unknownStage")
  T.eq(select(2, Game.startRun(db, "westfall", 1, { stage = Stages.list("westfall")[1].key })), "locked",
    "a closed dungeon keeps its stages closed")
  -- Stage by stage to the main stage.
  for i = 1, #list - 1 do
    local rw = winRun(db, "elwynn", list[i].key, 10 + i)
    T.eq(rw.result, "victory")
    T.eq(rw.stage, list[i].key)
    T.eq(rw.unlockedStage, list[i + 1].key, "the news names the stage it opened (the last one opens the main stage)")
    T.ok(Stages.isOpen(p, "elwynn", list[i + 1].key), list[i + 1].key .. " opens")
    T.eq(rw.unlocked, nil, "a lead-up stage opens no dungeon")
    T.eq(p.dungeons.westfall, nil)
  end
  T.eq(Stages.frontier(p, "elwynn").key, "elwynn")
  T.eq(p.dungeons.elwynn.clears, 0, "the dungeon itself is not cleared yet")
  local rw = winRun(db, "elwynn", nil, 99)
  T.eq(rw.stage, nil)
  T.eq(rw.unlocked, "westfall", "the main stage opens the next dungeon, as before")
  T.eq(rw.firstClear, true)
  T.eq(p.dungeons.elwynn.clears, 1)
  T.eq(Stages.frontier(p, "westfall").key, Stages.list("westfall")[1].key, "the next dungeon starts at its first stage")
end)

T.test("a cleared main stage passes every lead-up stage of its dungeon, but their first clears are still to win", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.westfall = { unlocked = true, clears = 1 }
  for _, s in ipairs(Stages.list("westfall")) do
    T.ok(Stages.passed(p, "westfall", s.key), s.key .. " is passed")
    T.ok(Stages.isOpen(p, "westfall", s.key), s.key .. " is open")
    T.eq(Stages.cleared(p, "westfall", s.key), s.main, s.key .. ": only the main stage is really cleared")
  end
  T.eq(Stages.frontier(p, "westfall").main, true)
  local first = Stages.list("westfall")[1]
  T.eq(Stages.stats(p, "westfall", first.key), { clears = 0, best = nil })
  T.ok(Game.startRun(db, "westfall", 3, { stage = first.key }))
  T.eq(db.run.firstClear, true, "the first clear is still there to win")
end)

------------------------------------------------------------------------ what a lead-up stage pays and keeps

T.test("a lead-up stage's first clear pays its own XP, gold and 1 Candle; medals, trophy and the score stay on the main stage", function()
  local db = newDb()
  local p = db.profile
  local s = Stages.list("elwynn")[1]
  local gold0 = p.gold
  local rw = winRun(db, "elwynn", s.key, 7)
  local r = s.rewards
  T.eq(rw.firstClear, true)
  T.eq(rw.xp, #s.floors * r.floorXp + r.bossXp + r.firstClearXp)
  T.eq(rw.gold, #s.floors * r.floorGold + r.bossGold + r.firstClearGold)
  T.eq(rw.floors, #s.floors)
  T.eq(p.gold, gold0 + rw.gold)
  T.eq(rw.medals, {}, "no medal on a lead-up stage")
  T.eq(rw.medalsMissed, {})
  T.eq(p.medals.elwynn, nil)
  T.eq(p.items.hogger_paw, nil, "no trophy")
  T.eq(p.dungeons.elwynn.stages[s.key].clears, 1)
  T.eq(p.dungeons.elwynn.stages[s.key].best, rw.turns)
  -- Candles: the stage's first clear through Economy's first-clear source (no clock: the daily win is skipped).
  T.eq(rw.currency.total, Stages.FIRST_CLEAR_CANDLES)
  T.eq(rw.currency.grants, { { source = "firstClear", amount = 1, detail = "elwynn:" .. s.key } })
  T.eq(Economy.balance(db), 1)
  T.eq(ns.Describe.currencySource({ source = "firstClear", detail = "elwynn:" .. s.key }), "First clear: " .. s.name)
  -- A replay pays no first clear, no Candle, and keeps the best turns unless it beats them.
  local rw2 = winRun(db, "elwynn", s.key, 8)
  T.eq(rw2.firstClear, false)
  T.eq(rw2.xp, #s.floors * r.floorXp + r.bossXp)
  T.eq(rw2.currency, nil)
  T.eq(rw2.unlockedStage, nil)
  T.eq(p.dungeons.elwynn.stages[s.key].clears, 2)
  T.eq(Economy.balance(db), 1)
  -- The stage record is the guard: with the Candle key long gone a replay still pays nothing.
  p.economy.keys = {}
  local rw3 = winRun(db, "elwynn", s.key, 9)
  T.eq(rw3.currency, nil)
  T.eq(Economy.balance(db), 1)
end)

T.test("a lead-up stage: no Heroic, its own recommended level, drops, seed and a defeat that records nothing", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.westfall = { unlocked = true, clears = 0 }
  p.medals.westfall = { cleared = true }
  local s = Stages.list("westfall")[1]
  T.eq(select(2, Game.startRun(db, "westfall", 1, { stage = s.key, heroic = true })), "heroicStage")
  local run, events = Game.startRun(db, "westfall", nil, { stage = s.key })
  T.ok(run)
  T.eq(run.stage, s.key)
  T.eq(run.floors, #s.floors)
  T.eq(events[1].type, "runStart")
  T.eq(events[1].stage, s.key)
  T.eq(run.firstClear, true)
  T.eq(run.materialEligible, nil)
  -- continueInfo reads the stage's level: a team three under it is underleveled.
  for _, m in ipairs(run.team) do m.level = s.recommended - 3 end
  T.eq(Game.continueInfo(db).underleveled, true)
  for _, m in ipairs(run.team) do m.level = s.recommended - 2 end
  T.eq(Game.continueInfo(db).underleveled, false)
  -- A reload mid-run keeps the stage.
  local again = Game.init(Util.deepCopy(db))
  T.ok(again.run and again.run.stage == s.key and again.run.floors == #s.floors)
  -- Defeat: nothing recorded.
  Game.abandonRun(db)
  T.eq(db.lastResult.stage, s.key)
  T.eq(p.dungeons.westfall.stages, nil)
  -- The card's drops for that stage.
  local drops = Game.likelyDrops(db, "westfall", s.key)
  T.ok(#drops > 0)
  T.eq(Game.likelyDrops(db, "westfall", "no_such_stage"), {})
end)

T.test("a run whose stage this build lacks is ended safely on load", function()
  local db = newDb()
  T.ok(Game.startRun(db, "elwynn", 4, { stage = Stages.list("elwynn")[1].key }))
  db.run.stage = "a_newer_stage"
  local loaded = Game.init(Util.deepCopy(db))
  T.eq(loaded.run, nil)
  T.ok(loaded.lastResult and loaded.lastResult.corrupt)
end)

T.test("nextGoal names the next stage of an open dungeon", function()
  local db = newDb()
  local g = Game.nextGoal(db)
  local s = Stages.list("elwynn")[1]
  T.eq(g.kind, "dungeon")
  T.eq(g.target, "elwynn")
  T.eq(g.stage, s.key)
  T.eq(g.text, s.name .. ", stage 1 of " .. #Stages.list("elwynn") .. " in Elwynn Forest.")
  T.openStages(db.profile)
  g = Game.nextGoal(db)
  T.eq(g.stage, nil)
  T.eq(g.text, "Clear Elwynn Forest to open Westfall.")
end)

------------------------------------------------------------------------ saves

T.test("Save v10: a cleared dungeon's stages are back-filled open (not cleared), nothing is granted, and a run keeps playing", function()
  local db = newDb()
  local p = db.profile
  T.ok(Game.startRun(db, "elwynn", 6, { stage = Stages.list("elwynn")[1].key }))
  db.run.stage = nil   -- a v9 run is its dungeon's main stage
  db.run.floors = #ns.Dungeons.elwynn.floors
  p.dungeons.elwynn.clears = 1
  p.dungeons.westfall = { unlocked = true, clears = 0 }
  p.dungeons.deadmines = { unlocked = true, clears = 2, best = 14 }
  db.version = 9
  local gold, balance = p.gold, Economy.balance(db)
  local m = Game.init(Util.deepCopy(db))
  T.eq(m.version, Save.CURRENT)
  T.ok(Save.CURRENT >= 10)
  for _, k in ipairs({ "elwynn", "deadmines" }) do
    for _, s in ipairs(Stages.list(k)) do
      if not s.main then
        T.eq(m.profile.dungeons[k].stages[s.key], { clears = 0, backfilled = true }, k .. ":" .. s.key .. " back-filled")
        T.ok(Stages.passed(m.profile, k, s.key) and not Stages.cleared(m.profile, k, s.key), k .. ":" .. s.key .. " is open, not cleared")
        T.ok(Stages.isOpen(m.profile, k, s.key), k .. ":" .. s.key .. " can start")
      end
    end
  end
  T.eq(m.profile.dungeons.deadmines.clears, 2)
  T.eq(m.profile.dungeons.deadmines.best, 14)
  T.eq(m.profile.dungeons.westfall.stages, nil, "an open dungeon not cleared starts at its first stage")
  T.eq(Stages.frontier(m.profile, "westfall").index, 1)
  T.eq(m.profile.gold, gold)
  T.eq(Economy.balance(m), balance)
  T.ok(m.run and m.run.stage == nil and m.run.floor == db.run.floor, "the run in progress plays on")
  -- A save already at v10 is not back-filled again: a stage record keeps its clears and best.
  m.profile.dungeons.elwynn.stages[Stages.list("elwynn")[1].key] = { clears = 4, best = 3 }
  local again = Game.init(Util.deepCopy(m))
  T.eq(again.profile.dungeons.elwynn.stages[Stages.list("elwynn")[1].key], { clears = 4, best = 3 })
  -- The migration also keeps a lead-up stage the player already won before the update (a record with clears).
  db.profile.dungeons.elwynn.stages = { northshire = { clears = 2, best = 9 } }
  local kept = Game.init(Util.deepCopy(db))
  T.eq(kept.profile.dungeons.elwynn.stages.northshire, { clears = 2, best = 9 })
end)

T.test("a veteran's back-filled stage pays its first clear and 1 Candle on the first real win, then no more", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.elwynn.clears = 1
  db.version = 9
  db = Game.init(Util.deepCopy(db))
  p = db.profile
  p.adventurerRank.rest = 0 -- wave 8's one Rested run for a migrated save is not this test's subject (its XP is pinned)
  local list = Stages.list("elwynn")
  local s = list[1]
  local balance = Economy.balance(db)
  T.eq(p.dungeons.elwynn.stages[s.key], { clears = 0, backfilled = true })
  T.eq(Stages.stats(p, "elwynn", s.key), { clears = 0, best = nil }, "no clears shown for a back-filled stage")
  T.eq(Stages.frontier(p, "elwynn").main, true, "Start keeps playing the dungeon as it was")
  T.eq(Stages.progress(p, "elwynn"), 1, "only the main stage is cleared")
  -- Its first clear is still there.
  local rw = winRun(db, "elwynn", s.key, 7)
  T.eq(rw.firstClear, true)
  T.eq(rw.xp, #s.floors * s.rewards.floorXp + s.rewards.bossXp + s.rewards.firstClearXp)
  T.eq(rw.currency.grants[1], { source = "firstClear", amount = 1, detail = "elwynn:" .. s.key })
  T.eq(Economy.balance(db), balance + Stages.FIRST_CLEAR_CANDLES + rw.adventurerRank.candles)
  T.eq(rw.unlockedStage, nil, "the next stage was open already")
  T.eq(p.dungeons.elwynn.stages[s.key].clears, 1)
  T.eq(p.dungeons.elwynn.stages[s.key].backfilled, nil, "a real win replaces the mark")
  T.ok(Stages.cleared(p, "elwynn", s.key))
  -- The second win of the same stage pays nothing more.
  local rw2 = winRun(db, "elwynn", s.key, 8)
  T.eq(rw2.firstClear, false)
  T.eq(rw2.currency, nil)
  -- A stage the veteran never played still counts as open: the chain and the main stage stay reachable.
  T.ok(Stages.isOpen(p, "elwynn", list[#list].key))
end)

T.test("Profile.repair keeps the back-fill mark only on a stage not won yet", function()
  local db = newDb()
  db.profile.dungeons.elwynn.stages = { northshire = { clears = 0, backfilled = true }, fargodeep = { clears = 2, backfilled = true },
    other = { clears = 0, backfilled = "yes" } }
  local m = Game.init(Util.deepCopy(db))
  local s = m.profile.dungeons.elwynn.stages
  T.eq(s.northshire, { clears = 0, backfilled = true })
  T.eq(s.fargodeep, { clears = 2 })
  T.eq(s.other, { clears = 0 })
  T.ok(Stages.passed(m.profile, "elwynn", "northshire") and not Stages.cleared(m.profile, "elwynn", "northshire"))
end)

T.test("Profile.repair cleans stage records and keeps unknown stage keys", function()
  local db = newDb()
  db.profile.dungeons.elwynn.stages = { northshire = { clears = "2", best = 7.6 }, [3] = { clears = 1 },
    bad = "x", future_stage = { clears = 1, best = -2 } }
  db.profile.dungeons.westfall = { unlocked = true, clears = 0, stages = "junk" }
  local m = Game.init(Util.deepCopy(db))
  T.eq(m.profile.dungeons.elwynn.stages, { northshire = { clears = 2, best = 7 }, future_stage = { clears = 1 } })
  T.eq(m.profile.dungeons.westfall.stages, nil)
end)

------------------------------------------------------------------------ the one-time Candles (DESIGN.md "Candles")

-- #70 part B: Duskwood and the Wetlands (Content/ZonesB.lua) open with the Deadmines' main-stage clear, as Core/Zones.lua
-- reads it (nothing is written to the save), and pay 1 Candle per stage and 1 more for the zone.
T.test("side zones open for new and old clears and pay four first-clear Candles apiece", function()
  local total = 0
  for _, key in ipairs({ "duskwood", "wetlands" }) do
    local db = newDb()
    local d = ns.Dungeons[key]
    local gate = d.opensAfter
    T.eq(gate, "deadmines", key .. " opens after the Deadmines")
    local chainNext = ns.Dungeons[gate].unlock
    local list = Stages.list(key)
    T.eq(d.kind, "zone")
    T.eq(d.continent, "eastern")
    T.eq(d.unlock, nil)
    T.eq(d.medals, nil)
    T.eq(d.heroic, nil)
    T.eq(#list, 3)
    T.eq(select(2, Stages.isOpen(db.profile, key, list[1].key)), "locked")
    db.profile.dungeons[gate] = { unlocked = true, clears = 0 }
    Stages.markCleared(db.profile.dungeons[gate], gate)
    local chainWin = winRun(db, gate, nil, 70)
    T.eq(chainWin.unlocked, chainNext, "the chain still opens its next dungeon")
    T.ok(ns.Profile.isUnlocked(db.profile, key), "the prerequisite's main stage opens the zone")
    -- A save from before the zones finds the zone open without a migration, and nothing is granted.
    local balance = Economy.balance(db)
    db = Game.init(Util.deepCopy(db))
    T.eq(Economy.balance(db), balance)
    T.ok(ns.Profile.isUnlocked(db.profile, key), key .. " is still open after a reload")
    T.eq(select(2, Stages.isOpen(db.profile, key, list[2].key)), "stageLocked")
    for i, stage in ipairs(list) do
      T.ok(#stage.floors >= 2 and #stage.floors <= 3)
      T.ok(ns.Enemies[stage.floors[#stage.floors].boss].boss)
      local result = winRun(db, key, stage.key, 70 + i)
      local amount = 0
      for _, g in ipairs(result.currency and result.currency.grants or {}) do
        if g.source == "firstClear" then amount = amount + g.amount end
      end
      T.eq(amount, stage.main and 2 or 1)
      total = total + amount
      T.eq(result.unlockedStage, list[i + 1] and list[i + 1].key or nil)
      T.eq(result.unlocked, nil)
      T.eq(#result.medals, 0)
      local replay = winRun(db, key, stage.key, 80 + i)
      T.eq(replay.firstClear, false)
      for _, g in ipairs(replay.currency and replay.currency.grants or {}) do T.ok(g.source ~= "firstClear") end
    end
    T.eq(ns.Zones.candles(key), 4, key .. "'s one-time Candles")
  end
  T.eq(total, 8)
end)

T.test("the Book gives both zone recruits their own stage and base drop chance", function()
  local p = newDb().profile
  for _, site in ipairs({
    { "duskwood", "nightbane_shadow_weaver", "Duskwood: Roland's Doom" },
    { "wetlands", "bluegill_oracle", "The Wetlands: Menethil Harbor" },
  }) do
    local dungeon, key, stage = site[1], site[2], site[3]
    T.eq(ns.Book.dungeonGroups(key), { dungeon })
    local place = ns.Book.places(p, key)[1]
    T.eq({ place.name, place.dungeon, place.base }, { stage, dungeon, 0.15 })
    T.eq(ns.Creatures[key].rarity, 2)
    T.eq(ns.Enemies[key].attr, ns.Creatures[key].attr)
  end
end)

T.test("the one-time Candle count in DESIGN.md is the content's", function()
  local firstClears, medals = 0, 0
  for _, k in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[k]
    firstClears = firstClears + Economy.SOURCES.firstClear.amount
    for _ in pairs(d.medals or {}) do medals = medals + Economy.SOURCES.medal.amount end
    if type(d.heroic) == "table" and d.heroic.medal then medals = medals + Economy.SOURCES.medal.amount end
  end
  local stages = Stages.leadUpCount() * Stages.FIRST_CLEAR_CANDLES
  -- #65: Adventurer Rank's milestones pay one-time Candles too (outside the weekly caps).
  local rank = 0
  for _, m in ipairs(ns.Rank.MILESTONES) do rank = rank + m.candles end
  -- #67: each daily dungeon pays one first-clear Candle, once. #68: some Feats pay one.
  local daily = ns.Daily.oneTimeCandles()
  local feats = ns.Feats.candleTotal()
  -- #70: each zone stage's first clear pays one, and each zone's last stage one more (Core/Zones.lua).
  local zones = ns.Zones.oneTimeCandles()
  local total = firstClears + medals + stages + rank + daily + feats + zones
  local f = assert(io.open("docs/DESIGN.md", "r"))
  local text = f:read("*a")
  f:close()
  local quoted = text:match("hold (%d+) Candles once")
  T.eq(tonumber(quoted), total, "DESIGN.md quotes the one-time total")
  T.ok(text:find(string.format("%d from stage first clears", stages), 1, true), "and the stages' share")
  T.ok(text:find(string.format("%d from rank milestones", rank), 1, true), "and the rank milestones' share")
  T.ok(text:find(string.format("That is %d draws", math.floor(total / ns.Economy.PRICE.draw)), 1, true), "and the draws it buys")
  T.ok(text:find(string.format("%d from daily first clears", daily), 1, true), "and the daily dungeons' share")
  T.ok(text:find(string.format("%d from Feats", feats), 1, true), "and the Feats' share")
  T.ok(text:find(string.format("%d from the zones", zones), 1, true), "and the zones' share")
  -- Wave 4 on the 71 before it: #69's Ragefire Chasm and the Stockade add 19 (2 first clears, 8 medals, 5 lead-up
  -- stages), #67's 7 daily dungeons 7 and #68's Feats 5.
  -- #70's five zones add 21: part A's 13 (Loch Modan 4, Silverpine Forest 4, Redridge Mountains 5) and part B's 8
  -- (Duskwood 4, the Wetlands 4).
  -- #76's Wailing Caverns adds 10: its first clear 3, 4 medals and 3 lead-up stages. #77's Razorfen Kraul adds the same
  -- 10, and its two Kalimdor zones five each.
  -- #85's Scarlet Monastery adds 35: four first clears (12), sixteen medals (16) and seven lead-up stages (7).
  -- #86's Razorfen Downs and Uldaman add 20: each three lead-ups, a main first clear and four medals.
  -- #88: the six zones for levels 25 to 40 add 25: Hillsbrad, Arathi, Stonetalon, Ashenvale and Thousand Needles 4 each
  -- (3 stages and the zone's own), Stranglethorn 5. Wave 9: 153 + 35 + 20 + 25 = 233.
  -- #91's Zul'Farrak and Maraudon add 20 like #86's pair: two first clears (6), eight medals (8), six lead-ups (6).
  -- #92's Sunken Temple and Blackrock Depths add 21: seven lead-ups, two main first clears and eight medals.
  -- Wave 10: 233 + 20 + 21 = 274.
  T.eq({ firstClears, stages, medals, rank, daily, feats, zones, total }, { 63, 51, 81, 11, 7, 5, 56, 274 })
end)

T.test("content: every stage-only enemy has a verified display of its own name and recruits nothing", function()
  local onMain = {}
  for _, k in ipairs(ns.DungeonOrder) do
    for _, spec in ipairs(ns.Dungeons[k].floors) do
      if spec.boss then onMain[spec.boss] = true end
      for _, e in ipairs(spec.bossPool or {}) do onMain[e] = true end -- #92
      if spec.elite then onMain[spec.elite] = true end
      for _, e in ipairs(spec.adds or {}) do onMain[e] = true end
      for _, e in ipairs(spec.pool or {}) do onMain[e] = true end
    end
  end
  local n = 0
  for _, k in ipairs(chain()) do
    for _, s in ipairs(Stages.list(k)) do
      for _, spec in ipairs(s.main and {} or s.floors) do
        local keys = { spec.boss, spec.elite }
        for _, e in ipairs(spec.bossPool or {}) do keys[#keys + 1] = e end -- #92
        for _, e in ipairs(spec.adds or {}) do keys[#keys + 1] = e end
        for _, e in ipairs(spec.pool or {}) do keys[#keys + 1] = e end
        for _, key in pairs(keys) do
          if not onMain[key] then
            onMain[key] = true
            n = n + 1
            local def = ns.Enemies[key]
            local camel = def.asset:gsub("_(%w)", function(ch) return ch:upper() end)
            local a = ns.AssetIds.creatures[def.asset] or ns.AssetIds.creatures[camel]
            T.ok(a and type(a.display) == "number", key .. ": asset " .. def.asset .. " is a verified display (" .. camel .. ")")
            T.eq(def.recruit, nil, key .. " recruits nothing")
            T.ok(#def.flavor <= 90, key .. " flavor fits its tooltip line")
          end
        end
      end
    end
  end
  T.ok(n >= 20, "the stages bring their own enemies (" .. n .. ")")
end)
