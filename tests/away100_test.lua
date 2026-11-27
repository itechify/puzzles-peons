local T, ns = ...
-- #100 (review 2, finding 6): the away page tells a returning player what wave 10 added. A new id (Onboarding.AWAY), and
-- three lines that lead it, each only when it applies: the endgame dungeons (open and coming), the Ranking Tournament and
-- the holidays (the one live now, else the next). The wave 8 caps line still reaches a save that never saw its page, once.
local Game, O = ns.Game, ns.Onboarding

-- 2026-11-29 18:00 UTC (onboarding_test's clock), and the review's two dates at the same hour.
local NOW = { now = 1795975200, resetHour = 15 }
local VEIL = { now = 1797962400, resetHour = 15 }  -- 2026-12-22: Winter Veil
local PLAIN = { now = 1799431200, resetHour = 15 } -- 2027-01-08: no holiday, the Lunar Festival next (Feb 5)

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  return db
end

-- Every chain dungeon before `frontier` cleared (stages won), `frontier` open and not cleared.
local function chainTo(p, frontier)
  for _, key in ipairs(ns.DungeonOrder) do
    if key == frontier then p.dungeons[key] = { unlocked = true, clears = 0 }; break end
    p.dungeons[key] = { unlocked = true, clears = 1 }
  end
  T.openStages(p)
end

local function lines(db, now)
  local by, ids = {}, {}
  for _, l in ipairs(O.away(db, now)) do by[l.id] = l; ids[#ids + 1] = l.id end
  return by, table.concat(ids, ",")
end

-- The wave 9 veteran: the chain cleared through Uldaman, Zul'Farrak open, born on wave 9 (it saw the wave 8 page at its
-- first Home and was never migrated, so no caps news).
local function wave9Save()
  local db = newDb()
  local p = db.profile
  chainTo(p, "zul_farrak")
  p.feats = { first_win = true }
  p.tutorial.away_wave8 = true
  p.tutorial.seen_bounties, p.tutorial.seen_quartermaster = true, true
  p.ledger = { stamps = 28 }
  p.commendations = 40
  return db, p
end

T.test("#100 away: a new id, and the caps line keeps its own", function()
  T.eq(O.AWAY, "v1_0") -- 1.0 (#119) bumped it again for the release notes
  T.eq(O.CAPS_AWAY, "wave8")
end)

T.test("#100 away: the wave 9 veteran hears about the endgame, the tournament and the holidays first", function()
  local db = wave9Save()
  local by, ids = lines(db, VEIL)
  T.ok(ids:find("^endgame,tournament,holidays") ~= nil, ids)
  T.eq(by.caps, nil, "it saw the wave 8 page: no caps line")
  T.eq(by.endgame.text, "Endgame: Zul'Farrak is open. Maraudon and 2 more follow.")
  T.eq({ by.endgame.action, by.endgame.target }, { "show", "zul_farrak" })
  T.eq(by.tournament.text, "Ranking Tournament: a scored dungeon each week, prizes by grade.")
  T.eq(by.tournament.action, "tournament")
  local n = #ns.EventOrder
  T.eq(n, 9)
  T.eq(by.holidays.text, "9 holidays a year, each with stages. On now: Feast of Winter Veil.")
  T.eq({ by.holidays.action, by.holidays.target }, { "event", "winter_veil" })
  -- Zul'Farrak is on the endgame line, not the generic one.
  T.ok(not (by.dungeons and by.dungeons.text:find("Zul'Farrak", 1, true)), "no Zul'Farrak on the dungeons line")
  for _, l in pairs(by) do
    T.ok(not l.text:find("[\128-\255]"), l.id .. " is ASCII")
    T.ok(not l.text:find("%-%-"), l.id .. " has no dashes")
  end
end)

T.test("#100 away: on a date with no holiday the line names the next one; with no clock it still says something", function()
  local db = wave9Save()
  local by = lines(db, PLAIN)
  T.eq(by.holidays.text, "9 holidays a year, each with stages. Next: Lunar Festival, in 28 days.")
  T.eq(by.holidays.action, nil, "nothing to open yet")
  local nolock = lines(db, nil)
  T.eq(nolock.holidays.text, "9 holidays a year, each with its own stages.")
  T.eq(nolock.holidays.action, nil)
  T.ok(nolock.endgame and nolock.tournament, "the other lines need no clock")
end)

T.test("#100 away: the endgame line follows the save: all coming, some open, none left", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "razorfen_downs")
  local by = lines(db, NOW)
  T.eq(by.endgame.text, "4 endgame dungeons past Uldaman: Zul'Farrak, Maraudon and 2 more.")
  T.eq(by.endgame.target, "zul_farrak", "Show points at the first, locked")
  chainTo(p, "blackrock_depths")
  p.dungeons.blackrock_depths.clears = 0
  by = lines(db, NOW)
  T.eq(by.endgame.text, "Endgame: Blackrock Depths is open.")
  T.eq(by.endgame.target, "blackrock_depths")
  p.dungeons.blackrock_depths.clears = 1
  by = lines(db, NOW)
  T.eq(by.endgame, nil, "every endgame dungeon cleared: no line")
end)

T.test("#100 away: the tournament line names its gate while locked, and goes once the save has a score", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "shadowfang")
  local by = lines(db, NOW)
  T.eq(by.tournament.text, "Ranking Tournament: a scored dungeon each week, after Shadowfang Keep.")
  T.eq(by.tournament.action, nil, "no button while locked")
  db = wave9Save()
  db.profile.tournament = { week = 2975, best = 1680 }
  T.eq(lines(db, NOW).tournament, nil, "a score this week")
  db.profile.tournament = { week = 2976, last = { week = 2975, score = 1680 } }
  T.eq(lines(db, NOW).tournament, nil, "last week's score")
  db.profile.tournament = { week = 2976 }
  T.ok(lines(db, NOW).tournament ~= nil, "posted but never played: still news")
end)

T.test("#100 away: the caps line reaches a save that skipped wave 8, once, and stays for Settings", function()
  -- The old v8 veteran: migrated to v13 (news_caps), never saw the wave 8 page.
  local db = newDb()
  local p = db.profile
  chainTo(p, "shadowfang")
  p.tutorial.news_caps = true
  local by, ids = lines(db, NOW)
  T.ok(ids:find("^caps,endgame,tournament,holidays") ~= nil, ids)
  T.eq(by.endgame.text, "4 endgame dungeons past Uldaman: Zul'Farrak, Maraudon and 2 more.")
  -- The page that told it (UI/Away.lua) marks caps_<AWAY> and away_<CAPS_AWAY>: Settings keeps the line.
  p.tutorial["away_" .. O.AWAY] = true
  p.tutorial["caps_" .. O.AWAY] = true
  p.tutorial["away_" .. O.CAPS_AWAY] = true
  T.eq(O.away(db, NOW)[1].id, "caps", "What's new still leads with it")
  -- The update after that does not.
  local saved = O.AWAY
  O.AWAY = "later"
  local later = O.away(db, NOW)
  O.AWAY = saved
  for _, l in ipairs(later) do T.ok(l.id ~= "caps", "no caps line under a later id") end
  -- A save that saw the wave 8 page never gets it again.
  local seen = newDb()
  chainTo(seen.profile, "shadowfang")
  seen.profile.tutorial.news_caps = true
  seen.profile.tutorial.away_wave8 = true
  for _, l in ipairs(O.away(seen, NOW)) do T.ok(l.id ~= "caps", "it saw the wave 8 page") end
end)

T.test("#100 away: every kind at once fits the page's twelve rows", function()
  local db = newDb()
  local p = db.profile
  for _, key in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang" }) do p.dungeons[key] = { unlocked = true, clears = 1 } end
  p.dungeons.ragefire = { unlocked = true, clears = 0 }
  p.dungeons.stockade = { unlocked = true, clears = 0 }
  p.feats = { first_win = true }
  p.tutorial.news_caps = true
  local _, ids = lines(db, VEIL)
  local n = select(2, ids:gsub(",", ",")) + 1
  T.eq(ids, "caps,endgame,tournament,holidays,dungeons,zones,stages,daily,bounties,feats,ledger,quartermaster")
  T.ok(n <= 12, ids)
end)
