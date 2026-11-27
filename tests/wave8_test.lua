local T, ns = ...
-- Wave 8 integration (#81/#82 with #83/#80): the Next line at the cap (Goals "atCap" and "spend" read Game.capSinks),
-- Rested runs for a save migrated to v13 (#100: all three), and the away page's caps line.
local Game, Goals, Save = ns.Game, ns.Goals, ns.Save

-- 2026-11-24 18:00 UTC (onboarding_test's clock).
local NOW = { now = 1795975200, resetHour = 15 }
local ONE_STARS = { "skeleton" } -- a 1-star (cap 15) with no evolution, so "evolve" never answers first

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "kobold")
  return db
end

-- Every chain dungeon before `frontier` cleared (stages won), `frontier` open and not cleared. nil: the whole chain.
local function chainTo(p, frontier)
  for _, key in ipairs(ns.DungeonOrder) do
    if key == frontier then p.dungeons[key] = { unlocked = true, clears = 0 }; break end
    p.dungeons[key] = { unlocked = true, clears = 1 }
  end
  T.openStages(p)
end

-- A team of five 1-stars (cap 15) at `level`, with `limitBreak` already bought; returns their uids in slot order.
local function oneStarTeam(p, level, limitBreak)
  local team, uids = p.teams[p.activeTeam], {}
  for slot = 1, 5 do
    local uid = ns.Profile.addCreature(p, ONE_STARS[(slot - 1) % #ONE_STARS + 1], 0)
    local e = p.collection[uid]
    e.limitBreak = limitBreak
    e.level = level
    e.xp = 0
    team[slot] = uid
    uids[slot] = uid
  end
  return uids
end

local function materials(p, n)
  for _, item in ipairs(ns.MaterialOrder) do p.items[item] = n end
end

------------------------------------------------------------------------ the Next line at the cap

T.test("wave 8 goals: a capped team behind the frontier is told its limit break, never Train", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "wailing_caverns") -- recommended 20; five 1-stars capped at 15 are behind on level
  local uids = oneStarTeam(p, 15)
  p.gold = 50000
  materials(p, 20)
  local g = Goals.next(db, NOW)
  T.eq(g.source, "prepare")
  T.eq(g.kind, "limitBreak")
  T.eq(g.target, uids[1], "the lowest member, slot order on a tie")
  T.eq(g.cap, 20)
  T.ok(g.text:find("^Limit break ") and g.text:find("raise its cap to 20.", 1, true), g.text)
  T.ok(g.text:find("6,300 gold", 1, true), "the core's price: " .. g.text)
  -- One member below its cap that gold can train: Train comes first (it raises the average now).
  p.collection[uids[3]].limitBreak = 5
  g = Goals.next(db, NOW)
  T.eq(g.kind, "train")
  T.eq(g.target, uids[3])
end)

T.test("wave 8 goals: a limit break it cannot pay for is quiet; the line falls through to the stage", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "wailing_caverns")
  oneStarTeam(p, 15)
  p.gold = 50000
  p.items = {}
  local g = Goals.next(db, NOW)
  T.ok(g.kind ~= "limitBreak" and g.kind ~= "train", "no material, no limit break (" .. g.kind .. ")")
  T.eq(g.source, "frontier")
  -- Materials but not the gold.
  materials(p, 20)
  p.gold = 100
  g = Goals.next(db, NOW)
  T.eq(g.source, "frontier", "materials without the gold: " .. g.kind)
end)

T.test("wave 8 goals: at the final cap and behind, plus points; quiet without a material", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "razorfen_kraul") -- recommended 27; 1-stars top out at 25
  local uids = oneStarTeam(p, 25, 10)
  p.gold = 5000
  materials(p, 3)
  local g = Goals.next(db, NOW)
  T.eq(g.source, "prepare")
  T.eq(g.kind, "plus")
  T.eq(g.target, uids[1])
  T.ok(g.text:find("^Plus points for ") and g.text:find("50 gold and one material each.", 1, true), g.text)
  -- A limit break still open on another member outranks plus points.
  local e = p.collection[uids[4]]
  e.limitBreak, e.level = 5, 20
  p.gold = 50000
  materials(p, 20) -- the second limit break: 10,400 gold and 10 of its material
  g = Goals.next(db, NOW)
  T.eq(g.kind, "limitBreak")
  T.eq(g.target, uids[4])
  -- Nothing to pay with: quiet.
  e.limitBreak, e.level = 10, 25
  p.items = {}
  g = Goals.next(db, NOW)
  T.eq(g.source, "frontier", "no material: " .. g.kind)
end)

T.test("wave 8 goals: nothing ahead of a frontier stage when the team is not behind", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "westfall") -- recommended 7
  oneStarTeam(p, 15)
  p.gold = 50000
  materials(p, 20)
  local g = Goals.next(db, NOW)
  T.eq(g.source, "frontier")
  T.eq(g.kind, "dungeon")
end)

T.test("wave 8 goals: with the chain done, a limit break is something to spend on; plus points are not", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, nil)
  local uids = oneStarTeam(p, 15)
  p.gold = 50000
  materials(p, 20)
  local g = Goals.next(db, NOW)
  T.eq(g.source, "spend")
  T.eq(g.kind, "limitBreak")
  T.eq(g.target, uids[1])
  -- Every limit break bought: plus points never take the spend slot (they would bury the medals and the contract).
  for _, uid in ipairs(uids) do local e = p.collection[uid]; e.limitBreak, e.level = 10, 25 end
  g = Goals.next(db, NOW)
  T.ok(g.kind ~= "plus" and g.kind ~= "limitBreak" and g.kind ~= "train", "after the limit breaks: " .. g.kind)
  T.ok(g.source ~= "spend" and g.source ~= "prepare", g.source)
end)

T.test("wave 8 goals: the order table carries atCap after train, and replay before evolvePrep", function()
  T.eq(Goals.FIX_ORDER, { "evolveReady", "replay", "evolvePrep", "train", "atCap", "awaken" })
  T.eq(Goals.ORDER, { "prepare", "evolve", "frontier", "forms", "spend", "daily", "heroic", "tournament", "medal", "grade", "build", "contract", "collection" })
end)

------------------------------------------------------------------------ Rested for a migrated save

local REST_RUN = 8 * 3600

-- A played v12 save: the profile a v12 build left, with a rank record (or none, older still).
local function v12Db(withRank, rest)
  local db = newDb()
  db.version = 12
  local p = db.profile
  p.dungeons.elwynn = { unlocked = true, clears = 1 }
  p.restWelcome = nil
  if type(p.tutorial) == "table" then p.tutorial.news_caps = nil end
  if withRank then p.adventurerRank = { xp = 400, rest = rest or 0 } else p.adventurerRank = nil end
  return db
end

T.test("wave 8 rested (#100): a migrated v12 save gets all three Rested runs, once", function()
  local db = Save.migrate(v12Db(true, 0))
  local p = db.profile
  T.eq(db.version, Save.CURRENT)
  T.eq(p.adventurerRank.rest, 3 * REST_RUN)
  T.eq(ns.Rank.summary(p).restedRuns, 3)
  T.eq(p.restWelcome, nil, "the marker is spent")
  -- A reload (migrate again on the current version) pays nothing again: a run spent stays spent.
  p.adventurerRank.rest = REST_RUN
  Save.migrate(db)
  T.eq(db.profile.adventurerRank.rest, REST_RUN)
end)

T.test("wave 8 rested (#100): a full bar whatever the save held, never past the three-run cap", function()
  local db = Save.migrate(v12Db(true, REST_RUN + 100))
  T.eq(db.profile.adventurerRank.rest, 3 * REST_RUN)
  db = Save.migrate(v12Db(true, 3 * REST_RUN))
  T.eq(db.profile.adventurerRank.rest, 3 * REST_RUN)
end)

T.test("wave 8 rested: a save older than the rank record gets it too; a new save does not", function()
  local db = Save.migrate(v12Db(false))
  T.eq(db.profile.adventurerRank.rest, 3 * REST_RUN)
  local fresh = newDb()
  T.eq(fresh.profile.adventurerRank and fresh.profile.adventurerRank.rest or 0, 0)
  T.eq(fresh.profile.restWelcome, nil)
end)

------------------------------------------------------------------------ the away page's caps line

T.test("wave 8 away: a migrated save hears the caps rose, first; a save born on v13 does not", function()
  local db = Save.migrate(v12Db(true))
  local lines = ns.Onboarding.away(db, NOW)
  T.eq(lines[1].id, "caps")
  T.eq(lines[1].text, "Level caps rose: 2-star to 30, 3-star to 40, and a new 4-star tier reaches 50.")
  T.eq(lines[1].action, "team")
  -- It stays for Settings > What's new.
  Save.migrate(db)
  T.eq(ns.Onboarding.away(db, NOW)[1].id, "caps")
  local fresh = newDb()
  fresh.profile.dungeons.elwynn = { unlocked = true, clears = 1 }
  for _, line in ipairs(ns.Onboarding.away(fresh, NOW)) do T.ok(line.id ~= "caps", "no caps line for a new save") end
  -- A later update's page (a new AWAY id) does not lead with this update's caps line once a page told it (#100: the page
  -- marks the wave 8 id seen; a save that skipped it still hears it, tests/away100_test.lua).
  db.profile.tutorial["away_" .. ns.Onboarding.CAPS_AWAY] = true
  local saved = ns.Onboarding.AWAY
  ns.Onboarding.AWAY = "later"
  local later = ns.Onboarding.away(db, NOW)
  ns.Onboarding.AWAY = saved
  for _, line in ipairs(later) do T.ok(line.id ~= "caps", "no caps line under a later AWAY id") end
end)
