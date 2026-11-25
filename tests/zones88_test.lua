local T, ns = ...
-- #88: the zones for levels 25 to 40 (Content/ZonesC.lua and Content/ZonesD.lua): Hillsbrad Foothills, the Arathi
-- Highlands and Stranglethorn Vale in the Eastern Kingdoms; the Stonetalon Mountains, Ashenvale and Thousand Needles in
-- Kalimdor. The contract itself is checked for every zone in tests/zones_test.lua; these are the six zones' own rules:
-- their bands and openers, the Gurubashi Arena and the Shimmering Flats, the recruits, the Candles and the small XP.
local Game, Board, Stages, Zones, Util, Progression = ns.Game, ns.Board, ns.Stages, ns.Zones, ns.Util, ns.Progression

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local MINE = { "hillsbrad", "arathi", "stranglethorn", "stonetalon", "ashenvale", "thousand_needles" }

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
  db.run.startCell = nil
  return Game.submitMove(db, TUTORIAL_PATH)
end

local function winRun(db, dungeon, stage, seed)
  local run, why = Game.startRun(db, dungeon, seed or 5, stage and { stage = stage } or nil)
  assert(run, why)
  while db.run do winFloor(db) end
  return db.lastResult
end

local function firstClearCandles(res)
  local n = 0
  for _, g in ipairs(res.currency and res.currency.grants or {}) do
    if g.source == "firstClear" then n = n + g.amount end
  end
  return n
end

------------------------------------------------------------------------ content

T.test("zones 25-40: bands, openers, stages, bosses and elites", function()
  local want = {
    hillsbrad = { continent = "eastern", opener = "stockade", band = { 25, 28 },
      stages = { "eastern_strand", "dun_garok", "hillsbrad" },
      bosses = { "lady_zephris", "captain_ironhill", "jimmy_the_bleeder" }, elites = {}, final = "Durnholde Keep" },
    arathi = { continent = "eastern", opener = "gnomeregan", band = { 31, 36 },
      stages = { "witherbark_village", "drywhisker_gorge", "arathi" },
      bosses = { "zalas_witherbark", "geomancer_flintdagger", "lord_falconcrest" }, elites = { "kovork" },
      final = "Stromgarde Keep" },
    stranglethorn = { continent = "eastern", opener = "gnomeregan", band = { 31, 40 },
      stages = { "kurzens_compound", "zul_kunda", "mosh_ogg_mound", "stranglethorn" },
      bosses = { "colonel_kurzen", "gan_zulah", "roloch", "tethis", "verifonix", "captain_keelhaul", "fleet_master_firallon" },
      elites = {}, final = "Gurubashi Arena" },
    stonetalon = { continent = "kalimdor", opener = "stockade", band = { 25, 28 },
      stages = { "windshear_crag", "charred_vale", "stonetalon" },
      bosses = { "gerenzo_wrenchwhistle", "sister_riven", "nal_taszar" }, elites = {}, final = "Stonetalon Peak" },
    ashenvale = { continent = "kalimdor", opener = "razorfen_kraul", band = { 28, 30 },
      stages = { "thistlefur_village", "raynewood_retreat", "ashenvale" },
      bosses = { "oakpaw", "sharptalon", "akkrilus" }, elites = {}, final = "Satyrnaar" },
    thousand_needles = { continent = "kalimdor", opener = "razorfen_kraul", band = { 29, 33 },
      stages = { "screeching_canyon", "weathered_nook", "thousand_needles" },
      bosses = { "harb_foulmountain", "rok_alim", "goblin_racer" }, elites = { "vile_sting" }, final = "The Shimmering Flats" },
  }
  for _, z in ipairs(MINE) do
    local w, d = want[z], ns.Dungeons[z]
    T.ok(Zones.isZone(z), z .. " is a zone")
    T.eq(d.continent, w.continent, z .. " continent")
    T.eq(Zones.opener(z), w.opener, z .. " opener")
    T.eq({ Zones.band(z) }, w.band, z .. " band")
    T.eq(Zones.finalName(z), w.final, z .. " last stage")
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
end)

-- The Scarlet Monastery (#85) joins the chain at about 31 and up. Each first stage here is 31 or lower, so no chain dungeon
-- at 31 or above can become a zone's opener.
T.test("zones 25-40: every first stage is at most 31, so a chain dungeon at 31 or above never changes an opener", function()
  for _, z in ipairs(MINE) do
    T.ok((Zones.band(z)) <= 31, z .. " starts at " .. tostring((Zones.band(z))))
  end
end)

T.test("zones 25-40: the Gurubashi Arena is four boss fights in a row, Bloodsail pirates at the end", function()
  local arena = Stages.main("stranglethorn")
  T.eq(arena.name, "Gurubashi Arena")
  T.eq(#arena.floors, 4)
  for i, f in ipairs(arena.floors) do
    T.ok(f.boss and ns.Enemies[f.boss].boss, "floor " .. i .. " is a boss fight")
    T.eq(f.pool, nil, "floor " .. i .. " has no random pool")
  end
  -- Captain Keelhaul rolls his powder kegs (bombs) onto the board as he enters.
  local keelhaul = ns.Enemies.captain_keelhaul
  T.eq(keelhaul.preemptive, "powder_kegs")
  T.eq(ns.EnemyActions.powder_kegs.action, "bombs")
  local last = arena.floors[4]
  T.eq(last.boss, "fleet_master_firallon")
  for _, a in ipairs(last.adds) do T.ok(a:find("^bloodsail_"), a .. " is a Bloodsail pirate") end
  -- No other zone stage has more than one boss floor.
  for _, z in ipairs(Zones.order()) do
    for _, s in ipairs(Stages.list(z)) do
      if not (z == "stranglethorn" and s.main) then
        local n = 0
        for _, f in ipairs(s.floors) do if f.boss then n = n + 1 end end
        T.eq(n, 1, s.key .. " has one boss floor")
      end
    end
  end
end)

T.test("zones 25-40: the Shimmering Flats is a race: the starting line lands on turn one, then wheels and nitro", function()
  local flats = Stages.main("thousand_needles")
  T.eq(flats.name, "The Shimmering Flats")
  T.eq(ns.EnemyActions.starting_line.action, "forceStart")
  T.eq(ns.EnemyActions.spinning_wheels.action, "spinners")
  T.eq(ns.EnemyActions.nitro_boost.action, "haste")
  T.eq(ns.Enemies.goblin_pit_crewman.preemptive, "starting_line")
  T.eq(flats.floors[1].pool, { "goblin_pit_crewman" }, "floor 1 is the pit crew alone, so the line is always marked")
  T.eq(ns.Enemies.goblin_racer.preemptive, "starting_line")
  T.eq(flats.floors[1].pool[1], "goblin_pit_crewman")
  T.eq(flats.floors[3].boss, "goblin_racer")
  -- The first floor's pit crew mark the starting line before the first move (a preemptive, no Heroic needed).
  local db = newDb()
  local p = db.profile
  T.openStages(p)
  p.dungeons.razorfen_kraul = { unlocked = true, clears = 1 }
  p.dungeons.thousand_needles = { unlocked = true, clears = 0 }
  Stages.markCleared(p.dungeons.thousand_needles, "thousand_needles")
  local run = assert(Game.startRun(db, "thousand_needles", 9))
  T.eq(run.stage, nil, "the main stage")
  T.ok(type(run.startCell) == "number", "the starting line is marked on turn one")
  T.ok(Board.canStartFrom(run.board, run.startCell), "on an orb a move can start from")
  for seed = 1, 40 do
    Game.abandonRun(db); Game.ackResult(db)
    local r = assert(Game.startRun(db, "thousand_needles", 100 + seed))
    T.ok(type(r.startCell) == "number", "seed " .. (100 + seed) .. " marks the line")
  end
  -- The last floor's racers carry the wheels (spinners) and the nitro (haste).
  local function has(key, action)
    for _, a in ipairs(ns.Enemies[key].pattern) do if a == action then return true end end
    return false
  end
  T.ok(has("goblin_racer", "spinning_wheels") and has("goblin_racer", "nitro_boost"))
  T.ok(has("gnome_racer", "spinning_wheels"))
end)

T.test("zones 25-40: one or two 2-star recruits each, from an enemy of their colour", function()
  local want = { hillsbrad = { "dun_garok_priest" }, arathi = { "boulderfist_magus" },
    stranglethorn = { "kurzen_headshrinker", "bloodsail_mage" }, stonetalon = { "bloodfury_storm_witch" },
    ashenvale = { "xavian_hellcaller" }, thousand_needles = { "gravelsnout_surveyor" } }
  for _, z in ipairs(MINE) do
    for _, key in ipairs(want[z]) do
      local c, e = ns.Creatures[key], ns.Enemies[key]
      T.eq(c.rarity, 2, key .. " is 2-star")
      T.eq(e.recruit, key, key .. " drops itself")
      T.eq(e.dropRate, 0.15)
      T.eq(c.attr, e.attr, key .. " keeps its enemy's colour")
      T.eq(c.icon, e.icon, key .. " wears its enemy's portrait")
      T.eq(ns.Book.dungeonGroups(key), { z }, key .. " is listed under " .. z)
      -- Its enemy spawns on every run of its stage (alone in its pool, or a boss floor's add), at the base 15%.
      local place = ns.Book.places(newDb().profile, key)[1]
      T.eq({ place.dungeon, place.base }, { z, 0.15 }, key .. "'s place and base chance")
      local spec = Stages.get(z, place.stage) or Stages.main(z)
      local always = false
      for _, f in ipairs(spec.floors) do
        for _, a in ipairs(f.adds or {}) do if a == key then always = true end end
        if f.pool and #f.pool == 1 and f.pool[1] == key then always = true end
        if f.pool and f.count and f.count[1] >= #f.pool then
          for _, k in ipairs(f.pool) do if k == key and #f.pool == 1 then always = true end end
        end
      end
      if key ~= "dun_garok_priest" and key ~= "xavian_hellcaller" then T.ok(always, key .. " spawns on every run") end
      -- Leader skills stay plain x1.5 attribute leads.
      local atk = 1
      for _, eff in ipairs(ns.Leaders[c.leader].effects) do atk = atk * (eff.atk or 1) end
      T.eq(atk, 1.5, key .. "'s leader is x1.5 ATK")
    end
  end
end)

------------------------------------------------------------------------ opening

T.test("zones 25-40: the Stockade opens Hillsbrad and Stonetalon, the Kraul Ashenvale and Thousand Needles, Gnomeregan the rest", function()
  local db = newDb()
  local p = db.profile
  T.openStages(p)
  for _, z in ipairs(MINE) do T.eq(ns.Profile.isUnlocked(p, z), false, z .. " starts closed") end
  local opened = {}
  for _, k in ipairs({ "stockade", "razorfen_kraul", "gnomeregan" }) do
    p.dungeons[k] = p.dungeons[k] or { clears = 0 }
    p.dungeons[k].unlocked = true
    Stages.markCleared(p.dungeons[k], k)
    local res = winRun(db, k)
    opened[k] = res.unlockedZones
    T.eq(winRun(db, k).unlockedZones, nil, k .. "'s replay names no zone")
  end
  T.eq(opened.stockade, { "hillsbrad", "stonetalon" })
  T.eq(opened.razorfen_kraul, { "ashenvale", "thousand_needles" })
  T.eq(opened.gnomeregan, { "arathi", "stranglethorn" })
  for _, z in ipairs(MINE) do
    T.ok(ns.Profile.isUnlocked(p, z), z .. " is open")
    T.eq(p.dungeons[z], nil, z .. ": opening writes nothing")
  end
  -- A veteran's save (Gnomeregan cleared before #88) finds all six open on load, and nothing is added to it.
  local vet = newDb()
  for _, k in ipairs({ "stockade", "razorfen_kraul", "gnomeregan" }) do vet.profile.dungeons[k] = { unlocked = true, clears = 1 } end
  local before = Util.deepCopy(vet.profile.dungeons)
  local loaded = Game.init(Util.deepCopy(vet))
  for _, z in ipairs(MINE) do T.ok(ns.Profile.isUnlocked(loaded.profile, z), z .. " is open for a veteran") end
  -- Wave 9: #85's repair opens the Scarlet Graveyard for a save past Gnomeregan; the zones add nothing of their own.
  before.scarlet_graveyard = { unlocked = true, clears = 0 }
  T.eq(loaded.profile.dungeons, before, "and no zone field was added")
end)

------------------------------------------------------------------------ Candles and XP

T.test("zones 25-40: 25 one-time Candles, a stage Candle each and one more per zone, nothing on a replay", function()
  local total = 0
  for _, z in ipairs(MINE) do
    local db = newDb()
    local p = db.profile
    p.dungeons[ns.Dungeons[z].opensAfter] = { unlocked = true, clears = 1 }
    local list = Stages.list(z)
    local paid = 0
    for i, s in ipairs(list) do
      local res = winRun(db, z, not s.main and s.key or nil, 40 + i)
      T.eq(firstClearCandles(res), s.main and 2 or 1, s.key)
      T.eq(#res.medals, 0)
      paid = paid + firstClearCandles(res)
      T.eq(firstClearCandles(winRun(db, z, not s.main and s.key or nil, 60 + i)), 0, s.key .. " replay")
    end
    T.eq(paid, Zones.candles(z))
    total = total + paid
  end
  T.eq(total, 25)
end)

-- "Small XP, so the zones never skip the main chain's pacing": a stage pays far less than a chain stage at its level,
-- and every first clear of the six together is under a tenth of one level at 25.
T.test("zones 25-40: the zones pay small XP next to the chain at their level", function()
  local function stageXp(dungeon, s)
    local r = s.rewards or ns.Dungeons[dungeon].rewards
    local floors = s.floors or ns.Dungeons[dungeon].floors
    return r.floorXp * #floors + r.bossXp + r.firstClearXp
  end
  local all = 0
  for _, z in ipairs(MINE) do
    for _, s in ipairs(Stages.list(z)) do
      local xp = stageXp(z, s)
      all = all + xp
      T.ok(xp <= 200, s.key .. " pays " .. xp .. " XP, under a third of a Kraul lead-up stage")
    end
  end
  -- The Kraul's lead-up stages, at 26 and 27, pay about 600 XP each.
  for _, s in ipairs(Stages.list("razorfen_kraul")) do
    if not s.main then T.ok(stageXp("razorfen_kraul", s) >= 500, s.key) end
  end
  T.ok(all < Progression.xpToNext(25) / 10, "the six zones' first clears pay " .. all .. " XP")
end)
