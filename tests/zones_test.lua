local T, ns = ...
-- Zones (#70): Classic zones as optional stage chains beside the dungeon chain. The contract every zone keeps (Core/Zones.lua,
-- checked for every zone in the content, so a later zone file is held to it too), the three zones of part A (Loch Modan,
-- Silverpine Forest, Redridge Mountains), opening, Candles, recruits, the Book, and the chain left as it was.
local Game, Board, Stages, Zones, Util = ns.Game, ns.Board, ns.Stages, ns.Zones, ns.Util

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local MINE = { "loch_modan", "silverpine", "redridge" }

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

local function indexOf(list, v)
  for i, x in ipairs(list) do if x == v then return i end end
  return nil
end

local function camel(key)
  return (key:gsub("_(%w)", function(c) return c:upper() end))
end

-- Every enemy key of a zone's stages, sorted.
local function enemiesOf(z)
  local out, seen = {}, {}
  for _, s in ipairs(Stages.list(z)) do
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

------------------------------------------------------------------------ the contract (every zone)

T.test("contract: a zone is a dungeon spec with kind, continent, opensAfter and 3 to 4 stages, outside the chain", function()
  local zones = Zones.order()
  T.ok(#zones >= 3, "the zones are found by kind (" .. #zones .. ")")
  local stageKeys = {}
  for _, z in ipairs(zones) do
    local d = ns.Dungeons[z]
    T.eq(d.kind, "zone", z)
    T.eq(d.key, z, z .. " key")
    T.ok(Zones.CONTINENTS[d.continent], z .. " continent " .. tostring(d.continent))
    T.eq(indexOf(ns.DungeonOrder, z), nil, z .. " is not a chain step")
    local opener = Zones.opener(z)
    T.ok(opener and indexOf(ns.DungeonOrder, opener) and not Zones.isZone(opener), z .. " opens after a chain dungeon")
    for _, field in ipairs({ "unlock", "openedBy", "medals", "heroic", "hard", "ranked", "daily" }) do
      T.eq(d[field], nil, z .. " has no " .. field)
    end
    T.eq(d.rewards.trophy, nil, z .. " has no trophy")
    for _, k in ipairs(ns.DungeonOrder) do T.ok(ns.Dungeons[k].unlock ~= z, k .. " never unlocks a zone") end
    local list = Stages.list(z)
    T.ok(#list >= 3 and #list <= 4, z .. " has 3 to 4 stages (" .. #list .. ")")
    T.ok(list[#list].main and list[#list].name ~= d.name, z .. "'s last stage names its sub-zone")
    T.eq(d.recommended, list[#list].recommended, z .. " is recommended at its last stage's level")
    for i, s in ipairs(list) do
      T.ok(not stageKeys[s.key], s.key .. " is a unique stage key")
      stageKeys[s.key] = true
      if not s.main then T.eq(ns.Dungeons[s.key], nil, s.key .. " is not a dungeon key") end
      if i > 1 then T.ok(s.recommended >= list[i - 1].recommended, s.key .. " levels climb") end
      local last = s.floors[#s.floors]
      T.ok(#s.floors >= 2 and #s.floors <= 4, s.key .. " is a short stage")
      T.ok(last.boss and ns.Enemies[last.boss].boss, s.key .. " ends on a named boss")
    end
    T.ok(d.art and d.art.icon:find("^Interface\\Icons\\Achievement_Zone_"), z .. " wears its zone achievement icon")
    T.ok(ns.StageArt[d.art.background] and #ns.StageArt[d.art.background].layers == 3, z .. " has a painted stage")
  end
end)

-- The issue: "each zone unlocks after the main dungeon just below its band". The band starts at the zone's first stage; its
-- opener is the chain dungeon with the highest recommended level below that (the score-ranked one aside).
T.test("contract: a zone opens after the main dungeon just below its level band", function()
  for _, z in ipairs(Zones.order()) do
    local low = Zones.band(z)
    local best
    for _, k in ipairs(ns.DungeonOrder) do
      local d = ns.Dungeons[k]
      if not d.ranked and d.recommended < low and (not best or d.recommended > ns.Dungeons[best].recommended) then best = k end
    end
    T.eq(Zones.opener(z), best, z .. " (band from " .. low .. ")")
  end
end)

T.test("contract: zones sort by level, after the chain, and the chain stays as it was", function()
  T.eq(ns.DungeonOrder, { "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "wailing_caverns", "blackfathom",
    "stockade", "razorfen_kraul", "gnomeregan", "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral",
    "razorfen_downs", "uldaman", "zul_farrak", "maraudon", "sunken_temple", "blackrock_depths", "proving_grounds" })
    -- #91, #92: the endgame; #76: Wailing Caverns after Shadowfang, #77: the Kraul after the Stockade
  local zones = Zones.order()
  for i = 2, #zones do
    T.ok(ns.Dungeons[zones[i]].recommended >= ns.Dungeons[zones[i - 1]].recommended, zones[i] .. " sorts by level")
  end
  local listed = Zones.listed()
  T.eq(#listed, #ns.DungeonOrder + #zones)
  for i, k in ipairs(ns.DungeonOrder) do T.eq(listed[i], k) end
  for _, k in ipairs(ns.DungeonOrder) do T.ok(Zones.rank(k) < Zones.rank(zones[1]), k .. " ranks before the zones") end
  -- Feats keep one "every stage" row per chain dungeon (#68).
  T.eq(#ns.Feats.list(newDb()), 14 + #ns.DungeonOrder)
end)

------------------------------------------------------------------------ part A's three zones

T.test("content: Loch Modan, Silverpine Forest and Redridge Mountains, their bands, stages and bosses", function()
  local want = {
    loch_modan = { opener = "elwynn", band = { 6, 10 }, stages = { "silver_stream_mine", "ironband_excavation", "loch_modan" },
      bosses = { "grizlak", "boss_galgosh", "chok_sul" }, elites = { "magosh", "emogg_the_crusher" } },
    silverpine = { opener = "elwynn", band = { 6, 10 }, stages = { "dead_field", "pyrewood_village", "silverpine" },
      bosses = { "ivar_the_foul", "nightlash", "archmage_ataeric" }, elites = { "moonrage_elder" } },
    redridge = { opener = "ragefire", band = { 12, 16 }, stages = { "lakeshire", "lake_everstill", "renders_rock", "redridge" },
      bosses = { "bellygrub", "squiddic", "kazon", "gath_ilzogg" }, elites = { "tharil_zun" } },
  }
  for _, z in ipairs(MINE) do
    local w, d = want[z], ns.Dungeons[z]
    T.eq(d.continent, "eastern", z)
    T.eq(Zones.opener(z), w.opener, z .. " opener")
    T.eq({ Zones.band(z) }, w.band, z .. " band")
    local keys, bosses, elites = {}, {}, {}
    for _, s in ipairs(Stages.list(z)) do
      keys[#keys + 1] = s.key
      for _, spec in ipairs(s.floors) do
        if spec.boss then bosses[#bosses + 1] = spec.boss end
        if spec.elite then elites[#elites + 1] = spec.elite end
      end
    end
    T.eq(keys, w.stages, z .. " stages")
    T.eq(bosses, w.bosses, z .. " bosses")
    T.eq(elites, w.elites, z .. " elites")
  end
  T.eq(Stages.main("loch_modan").name, "Mo'grosh Stronghold")
  T.eq(Stages.main("silverpine").name, "Ambermill")
  T.eq(Stages.main("redridge").name, "Stonewatch Keep")
  T.eq(Zones.finalName("redridge"), "Stonewatch Keep")
  T.eq(Zones.finalName("westfall"), nil)
end)

T.test("content: every zone enemy stands on a verified display, with its actions, a short name and a flavor that fits", function()
  for _, z in ipairs(Zones.order()) do
    for _, k in ipairs(enemiesOf(z)) do
      local e = ns.Enemies[k]
      T.ok(e, k)
      T.ok(ns.AssetIds.creatures[camel(e.asset)], k .. ": display " .. e.asset .. " is in AssetIds")
      T.ok(type(e.family) == "string" and type(e.icon) == "string" and #e.flavor > 10 and #e.flavor <= 90, k .. " flavor")
      for _, a in ipairs(e.pattern) do T.ok(ns.EnemyActions[a], k .. " action " .. a) end
      for _, th in ipairs(e.thresholds or {}) do T.ok(th.enrage or ns.EnemyActions[th.action], k .. " threshold") end
      if #e.name > 18 then T.ok(e.short and #e.short < #e.name, k .. " has a short name for the battle row") end
      if e.boss or e.elite then T.eq(e.recruit, nil, k .. ": bosses and elites recruit nothing") end
    end
  end
  -- Part A: each enemy has a display row of its own name (tools/extract/dungeon_assets.json), never a stand-in.
  for _, z in ipairs(MINE) do
    for _, k in ipairs(enemiesOf(z)) do T.eq(ns.Enemies[k].asset, k, k .. " wears its own display row") end
  end
end)

T.test("content: one or two 2-star recruits per zone, in the colour of the enemy they drop from", function()
  local want = { loch_modan = { "stonesplinter_seer" }, silverpine = { "dalaran_apprentice" },
    redridge = { "blackrock_shadowcaster" } }
  for _, z in ipairs(Zones.order()) do
    local got = {}
    for _, k in ipairs(enemiesOf(z)) do
      local e = ns.Enemies[k]
      if e.recruit then
        local c = ns.Creatures[e.recruit]
        T.ok(c and (c.rarity or 1) <= 2, z .. ": " .. e.recruit .. " is 2-star at most")
        T.eq(c.attr, e.attr, e.recruit .. " has its enemy's main colour")
        T.ok((e.dropRate or 0) > 0, k .. " drops it")
        got[e.recruit] = true
      end
    end
    local n = 0
    for _ in pairs(got) do n = n + 1 end
    T.ok(n >= 1 and n <= 2, z .. " has one or two recruits (" .. n .. ")")
    for _, r in ipairs(want[z] or {}) do T.ok(got[r], z .. " recruits " .. r) end
  end
end)

------------------------------------------------------------------------ opening

T.test("opening: Elwynn's first clear opens Durotar, Loch Modan and Silverpine, Ragefire's opens Redridge, and nothing is written", function()
  local db = newDb()
  local p = db.profile
  for _, z in ipairs(MINE) do T.eq(ns.Profile.isUnlocked(p, z), false, z .. " starts closed") end
  T.eq(select(2, Game.startRun(db, "loch_modan", 3)), "locked")
  T.openStages(p)
  local res = winRun(db, "elwynn")
  T.eq(res.unlocked, "westfall", "the chain goes on as before")
  T.eq(res.unlockedZones, { "durotar", "loch_modan", "silverpine" }, "the result names the zones it opened")
  T.ok(ns.Profile.isUnlocked(p, "loch_modan") and ns.Profile.isUnlocked(p, "silverpine"), "both are open")
  T.eq(ns.Profile.isUnlocked(p, "redridge"), false, "Redridge waits for Ragefire Chasm")
  T.eq(p.dungeons.loch_modan, nil, "opening writes nothing to the save")
  -- A replay of Elwynn names no zone again.
  T.eq(winRun(db, "elwynn").unlockedZones, nil)
  -- A save that cleared Ragefire Chasm before the zones finds Redridge open on load, and the profile is unchanged.
  p.dungeons.ragefire = { unlocked = true, clears = 1 }
  local before = Util.deepCopy(p)
  local loaded = Game.init(Util.deepCopy(db))
  T.ok(ns.Profile.isUnlocked(loaded.profile, "redridge"), "Redridge is open for a veteran")
  T.eq(loaded.profile.dungeons, before.dungeons, "and no save field was added")
end)

T.test("opening: a zone's stages open one after another, and clearing a zone opens nothing", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.elwynn.clears = 1
  for _, e in pairs(p.collection) do e.level = 10 end
  T.eq(Stages.frontier(p, "loch_modan").key, "silver_stream_mine")
  T.eq(select(2, Game.startRun(db, "loch_modan", 3, { stage = "ironband_excavation" })), "stageLocked")
  local r1 = winRun(db, "loch_modan", "silver_stream_mine")
  T.eq(r1.unlockedStage, "ironband_excavation")
  T.eq(r1.unlockedZones, nil)
  winRun(db, "loch_modan", "ironband_excavation")
  local res = winRun(db, "loch_modan")
  T.eq(res.unlocked, nil, "a zone is not a chain step")
  T.eq(res.unlockedZones, nil)
  T.eq(Stages.progress(p, "loch_modan"), 3)
  T.eq(Game.dungeonMedals(db, "loch_modan"), {}, "no medals")
  T.eq(Game.heroicUnlocked(db, "loch_modan"), false, "no Heroic")
  T.eq(p.medals.loch_modan, nil)
end)

------------------------------------------------------------------------ Candles

T.test("candles: each stage's first clear pays 1, the last stage 2 (the stage and the zone), replays nothing", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.elwynn.clears = 1
  local function firstClearCandles(res)
    local n = 0
    for _, g in ipairs(res.currency and res.currency.grants or {}) do
      if g.source == "firstClear" then n = n + g.amount end
    end
    return n
  end
  T.eq(firstClearCandles(winRun(db, "silverpine", "dead_field")), 1)
  T.eq(firstClearCandles(winRun(db, "silverpine", "pyrewood_village")), 1)
  T.eq(firstClearCandles(winRun(db, "silverpine")), 2)
  T.eq(firstClearCandles(winRun(db, "silverpine")), 0, "a replay pays no first clear")
  T.eq(firstClearCandles(winRun(db, "silverpine", "dead_field")), 0)
  T.eq(Zones.finalCandles(), 2)
  T.eq(Zones.candles("loch_modan"), 4)
  T.eq(Zones.candles("silverpine"), 4)
  T.eq(Zones.candles("redridge"), 5)
  T.eq(Zones.candles("westfall"), 0, "a dungeon is not a zone")
end)

------------------------------------------------------------------------ the Book, the draw and the contract

T.test("book: each zone recruit has an entry under its zone, its place named by stage, and can be drawn", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.elwynn.clears = 1
  local where = { stonesplinter_seer = { "loch_modan", "Loch Modan: Ironband's Excavation Site" },
    dalaran_apprentice = { "silverpine", "Silverpine Forest: Ambermill" },
    blackrock_shadowcaster = { "redridge", "Redridge Mountains: Stonewatch Keep" } }
  for key, w in pairs(where) do
    T.ok(indexOf(ns.Book.dungeonGroups(key), w[1]), key .. " is listed under " .. w[1])
    local names = {}
    for _, place in ipairs(ns.Book.places(p, key)) do names[#names + 1] = place.name end
    T.ok(indexOf(names, w[2]), key .. " appears in " .. w[2] .. " (" .. table.concat(names, "; ") .. ")")
    T.ok(ns.Draws.eligible(key), key .. " is in the draw pool")
  end
  local groups = {}
  for _, g in ipairs(ns.Book.groups(p, "dungeon")) do groups[#groups + 1] = g.id end
  for _, z in ipairs(MINE) do
    T.ok(indexOf(groups, z) and indexOf(groups, z) > indexOf(groups, "proving_grounds"), z .. " is a Book group after the chain")
  end
  -- The contract picker names the zone a recruit drops in.
  for _, o in ipairs(Game.contractOptions(db)) do
    if where[o.key] then T.eq(o.drops[1] and o.drops[1].dungeon, where[o.key][1], o.key .. " drops in its zone") end
  end
end)

T.test("goals: the Next line, the hard target and the adventurers' frontier never point at a zone", function()
  local db = newDb()
  local p = db.profile
  for _, k in ipairs(ns.DungeonOrder) do
    p.dungeons[k] = { unlocked = true, clears = 1 }
    Stages.markCleared(p.dungeons[k], k)
  end
  -- A zone record with a clear, as after playing one, must not pull the chain's pointers onto it.
  p.dungeons.loch_modan = { unlocked = true, clears = 1 }
  local goal = Game.nextGoal(db)
  T.ok(not Zones.isZone(goal.target or ""), "the Next line stays on the chain (" .. tostring(goal.text) .. ")")
  local hard = Game.hardTarget(db)
  T.ok(hard == nil or not Zones.isZone(hard), "the hard target stays on the chain (" .. tostring(hard) .. ")")
  for _, z in ipairs(MINE) do T.ok(ns.Profile.isUnlocked(p, z), z .. " is open") end
  -- The adventurers for a zone run are pitched at the zone's level (not the chain's frontier); without a dungeon the
  -- frontier is a chain dungeon, never a zone.
  local zoneAdv = ns.Helpers.adventurers(p, "loch_modan")
  T.eq(#zoneAdv, ns.Adventurers.COUNT)
  for _, a in ipairs(zoneAdv) do
    T.ok(math.abs(a.level - ns.Dungeons.loch_modan.recommended) <= 1 or a.level == ns.Progression.maxLevel(a.key),
      a.key .. " at about Loch Modan's level (" .. a.level .. ")")
  end
  local frontierAdv = ns.Helpers.adventurers(p, nil)
  local last = ns.Dungeons[ns.DungeonOrder[#ns.DungeonOrder - 1]].recommended -- the last chain dungeon before the scored one
  for _, a in ipairs(frontierAdv) do
    T.ok(math.abs(a.level - last) <= 1 or a.level == ns.Progression.maxLevel(a.key), a.key .. " at the chain's frontier (" .. a.level .. ")")
  end
end)
