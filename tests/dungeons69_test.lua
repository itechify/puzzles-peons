local T, ns = ...
-- Ragefire Chasm and the Stockade (#69): two dungeons inserted into the chain. Their place and links, their content
-- (enemies on verified displays, one 2-star recruit each in its enemy's colour, a trophy that evolves an existing
-- creature), the Stockade's cells, Save v11 (a profile past an inserted dungeon finds it open and can still earn all of
-- its one-time Candles) and the one-time Candle count.
local Game, Board, Stages, Util, Save, Economy = ns.Game, ns.Board, ns.Stages, ns.Util, ns.Save, ns.Economy

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local NEW = { "ragefire", "stockade" }

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- The next move kills the floor (one enemy at 1 HP, the rest dead, a 3-combo board). `keepLocks`: the board keeps the
-- locks it had (the scripted move does not touch the bottom row).
local function winFloor(db, keepLocks)
  local first = true
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then
      if first then e.hp, e.def, e.status, first = 1, 0, {}, false; e.recruit = nil
      else e.dead, e.hp = true, 0 end
    end
  end
  local mods = keepLocks and Util.deepCopy(db.run.board.mods) or nil
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  if mods then db.run.board.mods = mods end
  return Game.submitMove(db, TUTORIAL_PATH)
end

local function winRun(db, dungeon, stage, seed)
  local run, why = Game.startRun(db, dungeon, seed or 5, stage and { stage = stage } or nil)
  assert(run, why)
  while db.run do winFloor(db) end
  return db.lastResult
end

local function indexOf(list, v)
  for i, x in ipairs(list) do if x == v then return i end end
  return nil
end

local function camel(key)
  return (key:gsub("_(%w)", function(c) return c:upper() end))
end

-- Every enemy key on a dungeon's floors, its lead-up stages' included.
local function enemiesOf(d)
  local out, seen = {}, {}
  for _, s in ipairs(Stages.list(d)) do
    for _, spec in ipairs(s.floors) do
      local keys = { spec.boss, spec.elite }
      for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
      for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
      for _, k in pairs(keys) do
        if not seen[k] then seen[k] = true; out[#out + 1] = k end
      end
    end
  end
  table.sort(out)
  return out
end

------------------------------------------------------------------------ the chain

T.test("content: Ragefire Chasm follows Westfall and the Stockade follows Blackfathom, each opening the next", function()
  local order = ns.DungeonOrder
  T.eq(indexOf(order, "ragefire"), indexOf(order, "westfall") + 1)
  T.eq(indexOf(order, "deadmines"), indexOf(order, "ragefire") + 1)
  T.eq(indexOf(order, "stockade"), indexOf(order, "blackfathom") + 1)
  T.eq(indexOf(order, "razorfen_kraul"), indexOf(order, "stockade") + 1)
  T.eq(ns.Dungeons.westfall.unlock, "ragefire")
  T.eq(ns.Dungeons.ragefire.unlock, "deadmines")
  T.eq(ns.Dungeons.blackfathom.unlock, "stockade")
  T.eq(ns.Dungeons.stockade.unlock, "razorfen_kraul")
  -- `order` is the place in the list, and recommended levels climb along the chain.
  for i, k in ipairs(order) do T.eq(ns.Dungeons[k].order, i, k .. " order") end
  T.ok(ns.Dungeons.westfall.recommended < ns.Dungeons.ragefire.recommended
    and ns.Dungeons.ragefire.recommended < ns.Dungeons.deadmines.recommended, "Ragefire's level sits between")
  T.ok(ns.Dungeons.blackfathom.recommended < ns.Dungeons.stockade.recommended
    and ns.Dungeons.stockade.recommended < ns.Dungeons.gnomeregan.recommended, "the Stockade's level sits between")
  T.eq(ns.Dungeons.stockade.hard, true, "tuned against evolved leaders, like the dungeons round it")
  T.eq(ns.Dungeons.ragefire.hard, nil)
end)

T.test("content: the stages, bosses, medals and Heroic of both dungeons", function()
  T.eq(#Stages.list("ragefire"), 3, "two lead-up stages and the main stage")
  T.eq(#Stages.list("stockade"), 4, "three lead-up stages and the main stage")
  local function bosses(d)
    local out = {}
    for _, s in ipairs(Stages.list(d)) do
      for _, spec in ipairs(s.floors) do if spec.boss then out[spec.boss] = true end end
    end
    return out
  end
  local rf, sk = bosses("ragefire"), bosses("stockade")
  for _, k in ipairs({ "oggleflint", "jergosh_the_invoker", "bazzalan", "taragaman_the_hungerer" }) do T.ok(rf[k], k) end
  for _, k in ipairs({ "targorr_the_dread", "kam_deepfury", "hamhock", "dextren_ward", "bazil_thredd" }) do T.ok(sk[k], k) end
  T.eq(ns.Dungeons.ragefire.floors[#ns.Dungeons.ragefire.floors].boss, "taragaman_the_hungerer")
  T.eq(ns.Dungeons.stockade.floors[#ns.Dungeons.stockade.floors].boss, "bazil_thredd")
  for _, d in ipairs(NEW) do
    local def = ns.Dungeons[d]
    for _, m in ipairs(ns.MedalOrder) do T.ok(def.medals[m] and def.medals[m].gold > 0, d .. " medal " .. m) end
    T.ok(ns.Progression.RESTRICTIONS[def.medals.restricted.rule], d .. " restricted rule")
    T.ok(def.heroic and def.heroic.medal and def.heroic.recommended > def.recommended, d .. " Heroic")
    T.ok(ns.StageArt[d] and #ns.StageArt[d].layers == 3, d .. " painted stage")
  end
end)

------------------------------------------------------------------------ enemies, recruits and trophies

T.test("content: every new enemy stands on a verified display and has a Classic name, family and icon", function()
  for _, d in ipairs(NEW) do
    for _, k in ipairs(enemiesOf(d)) do
      local e = ns.Enemies[k]
      T.ok(e, k)
      T.ok(ns.AssetIds.creatures[camel(e.asset)], k .. ": display " .. e.asset .. " is in AssetIds")
      T.ok(type(e.family) == "string" and type(e.icon) == "string" and #e.flavor > 10, k)
      for _, a in ipairs(e.pattern) do T.ok(ns.EnemyActions[a], k .. " action " .. a) end
      if e.preemptive then T.ok(ns.EnemyActions[e.preemptive], k .. " preemptive") end
      for _, th in ipairs(e.thresholds or {}) do T.ok(th.enrage or ns.EnemyActions[th.action], k .. " threshold") end
      if #e.name > 18 then T.ok(e.short and #e.short < #e.name, k .. " has a short name for the battle row") end
    end
  end
  for _, h in pairs({ ns.Dungeons.ragefire.heroic.hazards, ns.Dungeons.stockade.heroic.hazards }) do
    for enemy, list in pairs(h) do
      T.ok(ns.Enemies[enemy], enemy)
      for _, a in ipairs(list) do T.ok(ns.EnemyActions[a], a) end
    end
  end
end)

T.test("content: one 2-star recruit per dungeon, in the colour of the enemy it drops from, with a Book entry", function()
  local want = { ragefire = "molten_elemental", stockade = "defias_insurgent" }
  for _, d in ipairs(NEW) do
    local recruits, from = {}, {}
    for _, k in ipairs(enemiesOf(d)) do
      local e = ns.Enemies[k]
      if e.recruit then recruits[#recruits + 1] = e.recruit; from[#from + 1] = e end
      if e.boss then T.eq(e.recruit, nil, k .. ": bosses recruit nothing") end
    end
    T.eq(recruits, { want[d] }, d .. " has exactly one recruit")
    local c = ns.Creatures[want[d]]
    T.eq(c.rarity, 2)
    T.eq(c.attr, from[1].attr, "the colour rule: the recruit's main colour is its enemy's")
    T.ok(from[1].dropRate >= 0.12 and from[1].dropRate <= 0.2, "a normal recruit drop rate")
    T.ok(not c.contractOnly and ns.Progression.contractable(want[d]))
    T.ok(ns.Actives[c.active] and ns.Leaders[c.leader], "kit")
    T.ok(indexOf(ns.Book.dungeonGroups(want[d]), d), "the Book lists it under " .. d)
  end
  -- Distinct portraits: no other creature wears either recruit's icon.
  for key, c in pairs(ns.Creatures) do
    if key ~= "molten_elemental" and key ~= "defias_insurgent" then
      T.ok(c.icon ~= ns.Creatures.molten_elemental.icon and c.icon ~= ns.Creatures.defias_insurgent.icon, key)
    end
  end
end)

T.test("content: each first-clear trophy evolves an existing creature into a stronger form", function()
  local want = { ragefire = { "searing_grimoire", "twilight_flamecaller", "twilight_invoker" },
                 stockade = { "wardens_keys", "defias_conjurer", "defias_ringleader" } }
  for _, d in ipairs(NEW) do
    local item, base, form = want[d][1], want[d][2], want[d][3]
    T.eq(ns.Dungeons[d].rewards.trophy, item)
    T.eq(ns.Items[item].kind, "trophy")
    T.eq(ns.Items[item].dungeon, d)
    T.eq(ns.Progression.evolvesWith(item), { base })
    T.eq(ns.Creatures[base].evolvesTo, form)
    T.eq(ns.Creatures[form].evolvedFrom, base)
    T.ok(ns.Creatures[base].contractOnly, base .. " is an existing contract creature")
    T.ok(#ns.Creatures[form].awakenings > #ns.Creatures[base].awakenings)
    T.ok(ns.AssetIds.creatures[camel(ns.Creatures[form].asset)], form .. " display")
    T.eq(ns.Progression.contractable(form), false, "an evolved form is not a contract target")
  end
  -- The evolution itself, through the real Game.evolve.
  local db = newDb()
  local p = db.profile
  local uid = ns.Profile.addCreature(p, "defias_conjurer", 0)
  p.collection[uid].level = 12
  p.gold = 5000
  T.eq(select(2, Game.evolve(db, uid)), "missingItem")
  p.items.wardens_keys = 1
  T.ok(Game.evolve(db, uid))
  T.eq(p.collection[uid].key, "defias_ringleader")
  T.eq(p.items.wardens_keys, 0)
  T.eq(p.gold, 5000 - ns.Creatures.defias_conjurer.evolveGold)
end)

------------------------------------------------------------------------ first clears open the chain

T.test("a new player's Westfall clear opens Ragefire, whose clear opens the Deadmines; Blackfathom, the Stockade, Razorfen Kraul", function()
  local db = newDb("kobold")
  local p = db.profile
  p.dungeons.westfall = { unlocked = true, clears = 0 }
  Stages.markCleared(p.dungeons.westfall, "westfall")
  local rw = winRun(db, "westfall", nil, 11)
  T.eq(rw.unlocked, "ragefire")
  T.eq(p.dungeons.deadmines and p.dungeons.deadmines.unlocked or false, false, "the Deadmines wait for Ragefire")
  T.eq(Stages.frontier(p, "ragefire").key, Stages.list("ragefire")[1].key, "Ragefire starts at its first stage")
  for _, s in ipairs(Stages.list("ragefire")) do
    rw = winRun(db, "ragefire", Stages.runKey(s), 20 + s.index)
    T.eq(rw.result, "victory")
  end
  T.eq(rw.unlocked, "deadmines")
  T.eq(T.noIdols(rw.items), { "searing_grimoire" })
  T.eq(p.items.searing_grimoire, 1)
  p.dungeons.blackfathom = { unlocked = true, clears = 0 }
  Stages.markCleared(p.dungeons.blackfathom, "blackfathom")
  rw = winRun(db, "blackfathom", nil, 31)
  T.eq(rw.unlocked, "stockade")
  Stages.markCleared(p.dungeons.stockade, "stockade")
  rw = winRun(db, "stockade", nil, 32)
  T.eq(rw.unlocked, "razorfen_kraul")
  T.eq(T.noIdols(rw.items), { "wardens_keys" })
end)

------------------------------------------------------------------------ the Stockade's cells

T.test("the Stockade: cell doors lock orbs on every floor, and every lock opens when the floor is cleared", function()
  local db = newDb("peon")
  local p = db.profile
  for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1 } end
  T.openStages(p)
  assert(Game.startRun(db, "stockade", 41))
  T.ok(Board.lockedCount(db.run.board) >= 2, "the prisoners slam their cell doors as the floor starts")
  -- Lock the bottom row's right half too (the scripted move's cascades stop short of it), then clear the floor.
  Board.lock(db.run.board, { 28, 29, 30 })
  local was = {}
  for i = 1, 30 do if Board.isLocked(db.run.board, i) then was[i] = true end end
  local events = winFloor(db, true)
  local opened
  for _, ev in ipairs(events) do if ev.type == "cellsOpen" then opened = ev end end
  T.ok(opened, "a cellsOpen event")
  T.eq(opened.floor, 1)
  T.ok(#opened.cells >= 1, "the locks left on the board open")
  for _, i in ipairs(opened.cells) do T.ok(was[i], "only cells that were locked open: " .. i) end
  -- What is locked now is the next floor's own doors (2 per prisoner, Bruegal locks none), none of the old locks.
  T.ok(Board.lockedCount(db.run.board) <= 2 * #db.run.enemies, "only the new floor's cell doors")
  local order = {}
  for _, ev in ipairs(events) do order[#order + 1] = ev.type end
  local fc, co, fs = indexOf(order, "floorClear"), indexOf(order, "cellsOpen"), indexOf(order, "floorStart")
  T.ok(fc and co and fs and fc < co and co < fs, "floor clear, then the cells open, then the next floor")
  T.eq(db.run.floor, 2)
end)

T.test("the cells rule is the Stockade's alone: locks in another dungeon stay until they are matched", function()
  local db = newDb("peon")
  local p = db.profile
  for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1 } end
  T.openStages(p)
  assert(Game.startRun(db, "deadmines", 41))
  Board.lock(db.run.board, { 28, 29, 30 })
  local events = winFloor(db, true)
  for _, ev in ipairs(events) do T.ok(ev.type ~= "cellsOpen", "no cells outside the Stockade") end
  T.eq(db.run.floor, 2)
  T.eq(Board.isLocked(db.run.board, 28) and Board.isLocked(db.run.board, 29) and Board.isLocked(db.run.board, 30), true)
end)

------------------------------------------------------------------------ Save v11

local function v10(setup)
  local db = newDb("murloc")
  setup(db.profile)
  db.version = 10
  return db
end

T.test("v10 -> v11: a profile past an inserted dungeon finds it open, with nothing granted and every stage to play", function()
  T.ok(Save.CURRENT >= 11, "v11 or later (#76: v12 inserts Wailing Caverns)")
  -- Past Westfall (the Deadmines open, Shadowfang open): Ragefire opens; the Stockade does not.
  local saved = v10(function(p)
    for _, k in ipairs({ "westfall", "deadmines" }) do p.dungeons[k] = { unlocked = true, clears = 2 } end
    p.dungeons.shadowfang = { unlocked = true, clears = 0 }
    p.dungeons.ragefire = nil
    p.dungeons.stockade = nil
  end)
  Game.startRun(saved, "westfall", 5)
  local m = Game.init(Util.deepCopy(saved))
  T.eq(m.version, Save.CURRENT)
  T.eq(m.profile.dungeons.ragefire, { unlocked = true, clears = 0 })
  T.eq(m.profile.dungeons.stockade, nil)
  T.eq(m.profile.gold, saved.profile.gold, "nothing granted")
  T.eq(m.profile.economy, saved.profile.economy, "no Candles")
  T.eq(m.profile.medals.ragefire, nil)
  T.eq(m.run, saved.run, "the run in progress is untouched")
  T.eq(Stages.frontier(m.profile, "ragefire").key, Stages.list("ragefire")[1].key, "it starts at its first stage")
  T.ok(ns.Profile.isUnlocked(m.profile, "deadmines") and ns.Profile.isUnlocked(m.profile, "shadowfang"),
    "nothing the profile had open is locked")
  -- Migrating again changes nothing.
  T.eq(Save.migrate(Util.deepCopy(m)).profile, m.profile)
  -- Past Blackfathom: the Stockade opens too.
  local deep = v10(function(p)
    for _, k in ipairs({ "westfall", "deadmines", "shadowfang", "blackfathom" }) do p.dungeons[k] = { unlocked = true, clears = 1 } end
    p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
  end)
  local dm = Game.init(deep)
  T.eq(dm.profile.dungeons.ragefire.unlocked, true)
  T.eq(dm.profile.dungeons.stockade, { unlocked = true, clears = 0 })
  -- Only the dungeon after it open (a cleared Blackfathom record lost): past it all the same.
  local odd = v10(function(p)
    p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
    p.dungeons.blackfathom = { unlocked = true, clears = 0 }
  end)
  T.eq(Game.init(odd).profile.dungeons.stockade, { unlocked = true, clears = 0 })
  -- Not past either: both stay closed.
  local fresh = Game.init(v10(function(p) p.dungeons.westfall = { unlocked = true, clears = 0 } end))
  T.eq(fresh.profile.dungeons.ragefire, nil)
  T.eq(ns.Profile.isUnlocked(fresh.profile, "ragefire"), false)
  -- Garbage does not break it.
  T.eq(Save.migrate({ version = 10, profile = { dungeons = { westfall = "x", blackfathom = { clears = "lots" } } } }).version, Save.CURRENT)
end)

T.test("a v9 save past Westfall meets v10 and v11 in one load: back-filled Westfall stages, Ragefire open from stage 1", function()
  local db = newDb("murloc")
  local p = db.profile
  p.dungeons.westfall = { unlocked = true, clears = 1 }
  p.dungeons.deadmines = { unlocked = true, clears = 0 }
  p.dungeons.ragefire = nil
  for _, prog in pairs(p.dungeons) do prog.stages = nil end
  db.version = 9
  local m = Game.init(Util.deepCopy(db))
  T.eq(m.profile.dungeons.ragefire, { unlocked = true, clears = 0 }, "no stage record: nothing back-filled")
  T.eq(m.profile.dungeons.westfall.stages.molsen_farm, { clears = 0, backfilled = true })
end)

T.test("a veteran's opened Ragefire still pays every one-time Candle: 1 per stage, 3 for the first clear, its medals", function()
  local saved = v10(function(p)
    for _, k in ipairs({ "westfall", "deadmines" }) do p.dungeons[k] = { unlocked = true, clears = 1 } end
    p.dungeons.ragefire = nil
  end)
  local db = Game.init(saved)
  local p = db.profile
  local balance = Economy.balance(db)
  local paid, firstClears, medals = 0, 0, 0
  for _, s in ipairs(Stages.list("ragefire")) do
    local rw = winRun(db, "ragefire", Stages.runKey(s), 50 + s.index)
    T.eq(rw.firstClear, true, s.key .. " is a first clear")
    local stageCandles = 0
    for _, g in ipairs(rw.currency and rw.currency.grants or {}) do
      if g.source == "firstClear" then stageCandles = stageCandles + g.amount end
      if g.source == "medal" then medals = medals + g.amount end
    end
    T.eq(stageCandles, s.main and Economy.SOURCES.firstClear.amount or Stages.FIRST_CLEAR_CANDLES, s.key)
    firstClears = firstClears + stageCandles
    if s.main then
      T.eq(rw.unlocked, nil, "the Deadmines were open already")
      T.eq(T.noIdols(rw.items), { "searing_grimoire" }, "the trophy is still there to win")
      T.ok(p.medals.ragefire and p.medals.ragefire.cleared, "the Cleared medal")
    end
  end
  T.eq(firstClears, 2 * Stages.FIRST_CLEAR_CANDLES + Economy.SOURCES.firstClear.amount, "1 + 1 for the stages, 3 for the dungeon")
  T.ok(medals >= Economy.SOURCES.medal.amount, "at least the Cleared medal's Candle")
  paid = firstClears + medals
  T.ok(Economy.balance(db) >= balance + paid)
end)

------------------------------------------------------------------------ the one-time Candles

T.test("the two dungeons add 19 one-time Candles to the 71 before them", function()
  local added = 0
  for _, d in ipairs(NEW) do
    local def = ns.Dungeons[d]
    added = added + Economy.SOURCES.firstClear.amount
    for _ in pairs(def.medals) do added = added + Economy.SOURCES.medal.amount end
    added = added + Economy.SOURCES.medal.amount -- the Heroic medal
    added = added + (#Stages.list(d) - 1) * Stages.FIRST_CLEAR_CANDLES
  end
  T.eq(added, 19)
end)

-- Wave 4 integration: the Riot reuses Blood Moon's rule (key "bloodmoon") but has a one-time hint of its own, so a
-- player who saw Shadowfang's hint still reads the Stockade's (UI.Data.heroicHint keys the flag on `hint` or `key`).
T.test("the Riot has its own one-time hint flag, apart from Blood Moon's", function()
  local riot, moon = ns.Dungeons.stockade.heroic.modifier, ns.Dungeons.shadowfang.heroic.modifier
  T.eq(riot.key, moon.key)
  local flags = {}
  for _, k in ipairs(ns.DungeonOrder) do
    local h = ns.Dungeons[k].heroic
    local m = type(h) == "table" and h.modifier
    if m then
      local flag = "heroic_" .. (m.hint or m.key)
      T.ok(not flags[flag], k .. "'s Heroic hint flag " .. flag .. " is its own (also " .. tostring(flags[flag]) .. ")")
      flags[flag] = k
    end
  end
end)
