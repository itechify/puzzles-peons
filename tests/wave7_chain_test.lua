local T, ns = ...
-- Wave 7: #76 (Wailing Caverns, Save v12) and #77 (Razorfen Kraul, Profile.repair without a bump) both insert a dungeon
-- into the main chain. These cover the merged chain and an old save past both insertions.
local Board, Game, Profile, Save, Stages, Util = ns.Board, ns.Game, ns.Profile, ns.Save, ns.Stages, ns.Util

local CHAIN = { "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "wailing_caverns", "blackfathom", "stockade",
  "razorfen_kraul", "gnomeregan",
  "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral", -- #85
  "razorfen_downs", "uldaman", -- #86
  "zul_farrak", "maraudon", -- #91
  "sunken_temple", "blackrock_depths", -- #92 (after Maraudon at the wave 10 merge)
  "proving_grounds" }

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  db.profile.tutorial.drag = true
  return db
end

local function winFloor(db)
  local run = db.run
  run.status.song = nil
  for i, e in ipairs(run.enemies) do
    if i == 1 then e.hp, e.def, e.status = 1, 0, {}
    else e.hp, e.dead = 0, true end
  end
  run.board = Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
  Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path)
end

local function winStage(db, dungeon, stage)
  assert(Game.startRun(db, dungeon, 77, { stage = Stages.runKey(stage) }))
  while db.run do winFloor(db) end
  T.eq(db.lastResult.result, "victory")
  return db.lastResult
end

local function grants(result, source)
  local n = 0
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if g.source == source then n = n + g.amount end
  end
  return n
end

T.test("wave 7: the chain runs Shadowfang, Wailing Caverns, Blackfathom, the Stockade, the Kraul, Gnomeregan", function()
  T.eq(ns.DungeonOrder, CHAIN)
  for i, key in ipairs(CHAIN) do
    local d = ns.Dungeons[key]
    T.eq(d.order, i, key .. " order")
    T.eq(d.kind, nil, key .. " is a chain dungeon")
  end
  -- Each dungeon's main stage opens the next one until Blackrock Depths, which ends the chain (#91, #92; Uldaman after
  -- #85 and #86, Gnomeregan before). The Proving Grounds sits beside it.
  for i = 1, #CHAIN - 2 do T.eq(ns.Dungeons[CHAIN[i]].unlock, CHAIN[i + 1], CHAIN[i] .. " opens " .. CHAIN[i + 1]) end
  T.eq(ns.Dungeons.blackrock_depths.unlock, nil)
  T.eq(ns.Dungeons.proving_grounds.unlock, nil)
  -- The Kalimdor zones keep their openers early in the chain.
  T.eq(ns.Zones.opener("durotar"), "elwynn")
  T.eq(ns.Zones.opener("barrens"), "westfall")
end)

T.test("wave 7: a v11 save past both inserted dungeons opens them at their first stage, with every first clear to earn", function()
  T.ok(Save.CURRENT >= 12) -- v13 (#83) came after
  local db = newDb()
  local p = db.profile
  for _, k in ipairs({ "westfall", "ragefire", "deadmines", "shadowfang", "blackfathom", "stockade" }) do
    p.dungeons[k] = { unlocked = true, clears = 1 }
    Stages.markCleared(p.dungeons[k], k)
  end
  p.dungeons.gnomeregan = { unlocked = true, clears = 0 }
  p.dungeons.wailing_caverns, p.dungeons.razorfen_kraul = nil, nil
  db.version = 11
  Game.startRun(db, "gnomeregan", 5)
  local saved = Util.deepCopy(db)
  local m = Game.init(Util.deepCopy(saved))
  local mp = m.profile
  T.eq(m.version, Save.CURRENT)
  for _, key in ipairs({ "wailing_caverns", "razorfen_kraul" }) do
    T.eq(mp.dungeons[key], { unlocked = true, clears = 0 }, key .. " open, uncleared, stage-less")
    T.eq(mp.medals[key], nil, key .. " has no medal")
    T.eq(Stages.frontier(mp, key).key, Stages.list(key)[1].key, key .. " starts at its first stage")
  end
  for _, key in ipairs({ "westfall", "ragefire", "deadmines", "shadowfang", "blackfathom", "stockade", "gnomeregan" }) do
    T.ok(Profile.isUnlocked(mp, key), key .. " stays open")
  end
  T.eq(mp.gold, saved.profile.gold, "nothing granted")
  T.eq(mp.economy, saved.profile.economy, "no Candles")
  T.eq(m.run, saved.run, "the Gnomeregan run in progress is untouched")
  T.eq(Save.migrate(Util.deepCopy(m)).profile, mp, "loading again changes nothing")

  -- Both still pay their one-time Candles: 1 per lead-up stage, 3 for the main stage's first clear, and the Cleared medal.
  m.run = nil
  for _, key in ipairs({ "wailing_caverns", "razorfen_kraul" }) do
    local stageCandles, first = 0, 0
    for _, s in ipairs(Stages.list(key)) do
      local r = winStage(m, key, s)
      first = first + grants(r, "firstClear")
      if s.main then
        T.eq(grants(r, "medal") >= 1, true, key .. " pays its Cleared medal")
      else
        stageCandles = stageCandles + 1
      end
    end
    T.eq(first, stageCandles + ns.Economy.SOURCES.firstClear.amount, key .. " first clears")
    T.ok(mp.medals[key] and mp.medals[key].cleared, key .. " Cleared")
  end
end)

T.test("wave 7: a save past one insertion only opens that one", function()
  -- Past Wailing Caverns (Shadowfang cleared), short of the Kraul (the Stockade not cleared, Gnomeregan shut).
  local db = newDb()
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 1 }
  db.profile.dungeons.wailing_caverns = nil
  db.version = 11
  local p = Game.init(db).profile
  T.eq(p.dungeons.wailing_caverns, { unlocked = true, clears = 0 })
  T.eq(Profile.isUnlocked(p, "razorfen_kraul"), false)
  -- A v10 save from before #69 that reached Gnomeregan gets all four inserted dungeons opened.
  local old = newDb()
  for _, k in ipairs({ "westfall", "deadmines", "shadowfang", "blackfathom" }) do
    old.profile.dungeons[k] = { unlocked = true, clears = 1 }
  end
  old.profile.dungeons.gnomeregan = { unlocked = true, clears = 0 }
  for _, k in ipairs({ "ragefire", "stockade", "wailing_caverns", "razorfen_kraul" }) do old.profile.dungeons[k] = nil end
  old.version = 10
  local op = Game.init(old).profile
  for _, k in ipairs({ "ragefire", "stockade", "wailing_caverns", "razorfen_kraul" }) do
    T.eq(op.dungeons[k], { unlocked = true, clears = 0 }, k .. " opened for the v10 save")
  end
end)
