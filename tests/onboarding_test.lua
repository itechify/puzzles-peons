local T, ns = ...
-- #81: onboarding. When each system opens (Core/Onboarding.lua), the away page's lines, and the "Next:" line's order
-- (Core/Goals.lua).
local Game, O, Goals = ns.Game, ns.Onboarding, ns.Goals

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "kobold")
  return db
end
local function clear(p, key) p.dungeons[key] = p.dungeons[key] or {}; p.dungeons[key].unlocked = true; p.dungeons[key].clears = 1 end
-- 2026-11-24 18:00 UTC, a Tuesday three hours past the daily reset (the clock the UI passes: Daily.date reads it).
local NOW = { now = 1795975200, resetHour = 15 }

------------------------------------------------------------------------ the gates

T.test("onboarding: a new save has every staged system closed", function()
  local db = newDb()
  for _, name in ipairs(O.ORDER) do
    T.eq(O.ready(name, db), false, name .. " is not ready")
    T.eq(O.used(name, db), false, name .. " is not used")
    T.ok(type(O.gate(name)) == "string" and O.gate(name):find("^Opens "), name .. " names its gate")
  end
end)

T.test("onboarding: the Ledger opens once a run is over, not while one is in progress", function()
  local db = newDb()
  T.eq(O.ready("ledger", db), false)
  local run = Game.startRun(db, "elwynn", 1, { stage = "northshire" })
  T.ok(run, "the tutorial run starts")
  T.eq(O.ready("ledger", db), false, "not during the first run")
  Game.abandonRun(db)
  T.eq(O.ready("ledger", db), true, "after it")
end)

T.test("onboarding: Feats open with the first Feat, Bounties and the daily with Westfall", function()
  local db = newDb()
  local p = db.profile
  p.feats = { first_win = true }
  T.eq(O.ready("feats", db), true)
  T.eq(O.ready("bounties", db), false)
  clear(p, "elwynn")
  T.eq(O.ready("bounties", db), false, "Elwynn is not enough")
  T.eq(O.ready("daily", db), false, "the daily waits for its first tier")
  clear(p, "westfall")
  T.eq(O.ready("bounties", db), true)
  T.eq(O.ready("daily", db), true)
  T.eq(O.used("bounties", db), false, "no board posted yet")
  p.bounties = { ends = 1, rows = {} }
  T.eq(O.used("bounties", db), true)
end)

T.test("onboarding: the Quartermaster opens with the first Commendation or with Ragefire Chasm", function()
  local db = newDb()
  local p = db.profile
  T.eq(O.ready("quartermaster", db), false)
  p.commendations = 3
  T.eq(O.ready("quartermaster", db), true, "a release paid Commendations")
  T.eq(O.used("quartermaster", db), false, "a Commendation opens it; it does not count as having seen it")
  p.commendations = nil
  clear(p, "westfall")
  T.eq(O.ready("quartermaster", db), false, "Westfall is not enough")
  clear(p, "ragefire")
  T.eq(O.ready("quartermaster", db), true, "Ragefire Chasm opens it")
  T.eq(O.used("quartermaster", db), false)
end)

------------------------------------------------------------------------ the away page

T.test("away: a new save is not established and has nothing to hear", function()
  local db = newDb()
  T.eq(O.established(db.profile), false, "the UI marks the page seen without showing it")
end)

T.test("away: a veteran save hears about the dungeons, zones and stages it has not touched", function()
  local db = newDb()
  local p = db.profile
  for _, key in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang" }) do clear(p, key) end
  -- Ragefire and the Stockade arrived mid-chain: open, never played.
  p.dungeons.ragefire = { unlocked = true, clears = 0 }
  p.dungeons.stockade = { unlocked = true, clears = 0 }
  p.feats = { first_win = true, creature_keeper = true }
  T.eq(O.established(p), true)
  local by = {}
  for _, l in ipairs(O.away(db, NOW)) do by[l.id] = l end
  T.ok(by.dungeons and by.dungeons.text:find("Ragefire Chasm", 1, true) and by.dungeons.text:find("The Stockade", 1, true), by.dungeons and by.dungeons.text)
  T.eq(by.dungeons.action, "show")
  T.ok(by.zones and by.zones.text:find("zones open", 1, true), by.zones and by.zones.text)
  T.ok(by.stages and by.stages.text:find("stages to win", 1, true), by.stages and by.stages.text)
  T.ok(by.daily and by.daily.text:find("Today: ", 1, true), "the daily, with today's")
  T.ok(by.bounties, "the Bounty Board")
  T.eq(by.feats.text, "Feats: you have earned 2 already. See what is left.")
  T.ok(by.ledger and by.quartermaster, "the Ledger and the Quartermaster")
  for _, l in pairs(by) do
    T.ok(not l.text:find("[\128-\255]"), l.id .. " is ASCII")
    T.ok(#l.text <= 110, l.id .. " is short enough for two lines: " .. l.text)
  end
end)

T.test("away: what the save already uses is not news", function()
  local db = newDb()
  local p = db.profile
  clear(p, "elwynn"); clear(p, "westfall")
  p.tutorial.seen_bounties = true
  p.commendations = 5
  p.ledger = { stamps = 2 }
  local ids = {}
  for _, l in ipairs(O.away(db, NOW)) do ids[l.id] = true end
  T.eq(ids.bounties, nil)
  T.eq(ids.quartermaster, nil)
  T.eq(ids.ledger, nil)
end)

------------------------------------------------------------------------ the Next line

T.test("goals: one ordered table, and the first goal names its source", function()
  T.eq(Goals.ORDER, { "prepare", "frontier", "spend", "daily", "evolve", "medal", "grade", "contract", "collection" })
  local db = newDb()
  local g = Goals.next(db, NOW)
  T.eq(g.source, "frontier")
  T.eq(g.kind, "dungeon")
  T.eq(g.text, "Northshire Valley, stage 1 of 4 in Elwynn Forest.")
  T.ok(not g.text:find("Next", 1, true), "never \"Next: Next stage\"")
end)

T.test("goals: no gold nag after the first run, and gold alone is never a goal", function()
  local db = newDb()
  local p = db.profile
  T.openStages(p)
  p.gold = 5000
  p.nextRunId = 3
  local g = Goals.next(db, NOW)
  T.eq(g.kind, "dungeon", "the frontier, with 5,000 gold in the bag")
  T.eq(g.text, "Clear Elwynn Forest to open Westfall.")
end)

T.test("goals: a team under the frontier's level is told to train, unless it is at its cap", function()
  local db = newDb()
  local p = db.profile
  for _, key in ipairs({ "elwynn", "westfall" }) do clear(p, key) end
  T.openStages(p)
  p.dungeons.ragefire = { unlocked = true, clears = 0 }
  T.openStages(p)
  p.gold = 50000
  local g = Goals.next(db, NOW)
  T.eq(g.source, "prepare")
  T.eq(g.kind, "train")
  T.ok(g.text:find("^Train ") and g.text:find("gold a level", 1, true), g.text)
  -- Every member at its cap: never "Train".
  for _, e in pairs(p.collection) do e.level = ns.Progression.levelCap(e) end
  g = Goals.next(db, NOW)
  T.ok(g.kind ~= "train", "a capped team is not told to train (" .. g.kind .. ")")
end)

T.test("goals: the next stage outranks a bench evolution; a team one comes after the daily", function()
  local db = newDb("murloc")
  local p = db.profile
  -- A bench creature ready to evolve.
  local uid = ns.Profile.addCreature(p, "murloc_tidehunter", 0)
  local e = p.collection[uid]
  e.level = ns.Progression.evolveLevel(e.key)
  p.items.foe_reaper_core = 1
  p.gold = 5000
  local g = Goals.next(db, NOW)
  T.eq(g.source, "frontier", "the bench evolution waits")
  -- Every dungeon cleared and the team's leader ready: its evolution is the goal, from "evolve" once nothing above it
  -- applies (no Candles, no Idols, no clock for the daily, no hard content left).
  for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1, heroicClears = 1 } end
  T.openStages(p)
  p.items = { foe_reaper_core = 1 }
  local lead = p.collection[p.teams[p.activeTeam][1]]
  lead.level = ns.Progression.evolveLevel(lead.key)
  g = Goals.next(db, nil)
  T.eq(g.source, "evolve")
  T.eq(g.target, p.teams[p.activeTeam][1])
end)

T.test("goals: Candles for a draw and today's daily come after the frontier", function()
  local db = newDb()
  local p = db.profile
  for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 1 } end
  T.openStages(p)
  for _, e in pairs(p.collection) do e.level = ns.Progression.levelCap(e) end
  p.items = {}
  ns.Economy.grant(db, "gift", "t", ns.Draws.price(), 1795017600)
  local g = Goals.next(db, NOW)
  T.eq(g.source, "spend")
  T.eq(g.kind, "draw")
  T.ok(g.text:find("enough for a recruit draw", 1, true), g.text)
end)

T.test("goals: a source fed in by another system takes its place in the order", function()
  local db = newDb()
  local saved = {}
  for i, n in ipairs(Goals.ORDER) do saved[i] = n end
  Goals.add("probe", function() return { kind = "none", text = "Probe." } end, "frontier")
  local ok, err = pcall(function()
    T.eq(Goals.ORDER[2], "probe")
    T.eq(Goals.next(db, NOW).source, "probe")
  end)
  Goals.SOURCES.probe = nil
  Goals.ORDER = saved
  T.ok(ok, tostring(err))
end)
