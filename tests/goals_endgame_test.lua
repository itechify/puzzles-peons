local T, ns = ...
-- #99: the Next line in the endgame and after the chain (Core/Goals.lua). The replay goal says how many wins are left, and
-- a finished player gets goals they can act on now.
local Game, Goals, P = ns.Game, ns.Goals, ns.Progression

local NOW = { now = 1795975200, resetHour = 15 }

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "kobold")
  return db
end

-- Every chain dungeon before `frontier` cleared, every lead-up stage won, `frontier` open and not cleared.
local function chainTo(p, frontier)
  for _, key in ipairs(ns.DungeonOrder) do
    if key == frontier then p.dungeons[key] = { unlocked = true, clears = 0 }; break end
    p.dungeons[key] = { unlocked = true, clears = 1 }
  end
  T.openStages(p)
end

-- Five creatures that do not evolve and reach at least `cap`, sorted by key: the team's slots take them, so a test at a
-- high level is not stopped by a starter's cap or a ready evolution.
local function bigTeam(p, cap)
  local keys = {}
  for key, c in pairs(ns.Creatures) do
    if (c.maxLevel or 1) >= cap and not c.evolvesTo and not c.limited and not c.retired then keys[#keys + 1] = key end
  end
  table.sort(keys)
  local team = p.teams[p.activeTeam]
  for slot = 1, 5 do
    local uid = team[slot]
    if not uid then
      uid = ns.Profile.recruit(p, keys[slot]).uid
      team[slot] = uid
    end
    p.collection[uid].key = keys[slot]
  end
end

local function teamAt(p, level)
  for slot = 1, 5 do
    local uid = p.teams[p.activeTeam][slot]
    if uid then p.collection[uid].level, p.collection[uid].xp = level, 0 end
  end
end

-- Plays the replay goal's wins one at a time (the XP of the stage the line names at the team's level, to every member)
-- until the line says something else. Returns the wins played.
-- #107: the line's stage is the rotation's pick, so each win is counted under today's plays (base XP: the first-win bonus
-- is left out, as the count leaves it out).
local function obey(db)
  local p = db.profile
  local n = 0
  while Goals.next(db, NOW).kind == "replay" and n < 1000 do
    local pick = Goals.replayStage(p, Goals.context(db).level, NOW)
    for slot = 1, 5 do
      local uid = p.teams[p.activeTeam][slot]
      if uid then P.addXp(p.collection[uid], pick.xp) end
    end
    Goals.recordPlay(p, { dungeon = pick.dungeon, stage = pick.runKey, heroic = pick.heroic }, true, false, 0, NOW)
    if pick.heroic then
      p.economy = p.economy or ns.Economy.new()
      p.economy.keys["heroic:" .. pick.dungeon] = NOW.now + 86400
    end
    n = n + 1
  end
  return n
end

------------------------------------------------------------------------ the replay goal's count

T.test("replay count: the wins the line asks for, from Ragefire at 12 to Shadowfang Keep (18), stage changes included", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "shadowfang")
  teamAt(p, 12)
  p.items.hogger_paw = 1
  p.gold = 0
  local g = Goals.next(db, NOW)
  T.eq(g.kind, "replay")
  T.eq(g.target, "ragefire")
  T.ok(g.wins and g.wins > 1, "a count: " .. g.text)
  T.eq(g.text, "Replay Ragefire Chasm for XP: about " .. g.wins .. " more wins until Shadowfang Keep (level 18).")
  -- Reading the goal changes nothing.
  local e = p.collection[p.teams[p.activeTeam][1]]
  T.eq({ e.level, e.xp }, { 12, 0 })
  -- The line lets go after exactly that many wins (it names a better stage on the way: the count follows it).
  T.eq(obey(db), g.wins)
  T.eq(Goals.next(db, NOW).kind ~= "replay", true)
end)

T.test("replay count: the endgame case, level 39 under The Troll Graveyard (41)", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "zul_farrak")
  p.dungeons.zul_farrak.stages = { basilisk_pit = { clears = 1 } }
  bigTeam(p, 50)
  teamAt(p, 39)
  p.gold = 0
  local g = Goals.next(db, NOW)
  T.eq(g.kind, "replay", g.text)
  T.eq(g.want, 41)
  T.eq(g.text, "Replay " .. Goals.replayStage(p, 39).name .. " for XP: about " .. g.wins ..
    " more wins until The Troll Graveyard (level 41).")
  -- The line goes back to the stage at level 40 (Goals.farBehind), long before the team reaches 41.
  local pick = Goals.replayStage(p, 39)
  local faceValue = math.ceil((P.xpTotal(41) - P.xpTotal(39)) / pick.xp)
  T.ok(g.wins < faceValue, g.wins .. " wins to the line's level 40, " .. faceValue .. " to level 41")
  T.eq(obey(db), g.wins)
  T.eq(Goals.context(db).level, 40)
end)

T.test("replay count: one win left is said as one; no count when caps stop the team short", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "zul_farrak")
  p.dungeons.zul_farrak.stages = { basilisk_pit = { clears = 1 } }
  bigTeam(p, 50)
  teamAt(p, 39)
  p.gold = 0
  -- Four members a hair under level 40: the next win takes the team to 40.
  local team = p.teams[p.activeTeam]
  for slot = 1, 4 do p.collection[team[slot]].xp = P.xpToNext(39) - 1 end
  local g = Goals.next(db, NOW)
  T.eq(g.wins, 1)
  T.ok(g.text:find("about 1 more win until", 1, true) ~= nil, g.text)
  -- Four members held at level 30 by their cap: the average never reaches 40, so the old sentence stays.
  teamAt(p, 39)
  for slot = 1, 4 do
    local e = p.collection[team[slot]]
    e.key, e.level = "kobold_geomancer", 30
  end
  p.collection[team[5]].level = 30
  local ctx = Goals.context(db)
  T.eq(Goals.winsLeft(ctx, 41), nil)
  g = Goals.next(db, NOW)
  if g.kind == "replay" then
    T.eq(g.wins, nil)
    T.ok(g.text:find("asks for level 41", 1, true) ~= nil, g.text)
  end
end)

------------------------------------------------------------------------ after the chain

-- Every chain dungeon cleared (main stage and lead-up stages) with its Cleared medal, so every Heroic is open. A team of
-- five non-evolving level-50 creatures; no gold, no Candles, no Idols.
local function finished(db)
  local p = db.profile
  for _, key in ipairs(ns.DungeonOrder) do
    if not ns.Dungeons[key].ranked then
      p.dungeons[key] = { unlocked = true, clears = 1 }
      p.medals[key] = p.medals[key] or {}
      p.medals[key].cleared = true
    end
  end
  -- Every daily dungeon won once, so today's daily (whose first win pays a Candle) is not the goal.
  for key in pairs(ns.Dungeons) do
    if ns.Daily.isDaily(key) then p.dungeons[key] = { unlocked = true, clears = 1 } end
  end
  T.openStages(p)
  bigTeam(p, 50)
  teamAt(p, 50)
  p.gold = 0
  p.items.idol_of_awakening = nil
  return p
end

-- A bench creature that evolves, at its evolve level, with its trophy when it needs one. Returns its uid.
local function benchEvolver(p, key)
  local uid = ns.Profile.recruit(p, key).uid
  local e = p.collection[uid]
  e.level = P.evolveLevel(key)
  local c = ns.Creatures[key]
  if c.evolveItem then p.items[c.evolveItem] = (p.items[c.evolveItem] or 0) + 1 end
  return uid
end

-- The cheapest-to-evolve creatures that do not branch, cheapest first (ties by key).
local function evolvers()
  local list = {}
  for key, c in pairs(ns.Creatures) do
    if c.evolvesTo and not c.evolutionChoices and not c.limited and not c.retired and not c.evolveAtCap
      and P.evolveLevel(key) <= (c.maxLevel or 1) then
      list[#list + 1] = key
    end
  end
  table.sort(list, function(a, b)
    local ga, gb = ns.Creatures[a].evolveGold or 0, ns.Creatures[b].evolveGold or 0
    if ga ~= gb then return ga < gb end
    return a < b
  end)
  return list
end

T.test("after the chain: Goals.chainDone needs every chain main stage, not the Proving Grounds", function()
  local db = newDb()
  local p = finished(db)
  T.eq(Goals.chainDone(p), true)
  T.eq(Goals.context(db).done, true)
  T.eq(Goals.context(db).frontier, nil)
  p.dungeons.blackrock_depths.clears = 0
  T.eq(Goals.chainDone(p), false)
  T.eq(Goals.next(db, NOW).source, "frontier")
end)

T.test("after the chain: a new form, cheapest first, from the bench too; it clears once evolved", function()
  local db = newDb()
  local p = finished(db)
  local list = evolvers()
  local cheap, dear = list[1], list[#list]
  local uDear = benchEvolver(p, dear)
  local uCheap = benchEvolver(p, cheap)
  p.gold = 1000000
  local g = Goals.next(db, NOW)
  T.eq(g.source, "forms")
  T.eq({ g.kind, g.ready, g.target, g.key, g.into }, { "evolve", true, uCheap, cheap, ns.Creatures[cheap].evolvesTo })
  local c = ns.Creatures[cheap]
  T.ok(g.text:find("^Evolve " .. c.name:gsub("%p", "%%%0") .. " into ") ~= nil, g.text)
  T.ok(g.text:find(" gold: a new form.", 1, true) ~= nil, g.text)
  -- Not while the chain has a frontier: the stage is the goal.
  p.dungeons.blackrock_depths.clears = 0
  T.eq(Goals.next(db, NOW).source, "frontier")
  p.dungeons.blackrock_depths.clears = 1
  -- Obeyed: the cheap one evolves, and the line moves on to the dear one.
  T.eq(Game.evolve(db, uCheap), true)
  g = Goals.next(db, NOW)
  T.eq({ g.source, g.target }, { "forms", uDear })
  -- A form already owned is no goal: a second copy of the cheap creature does not light it again.
  T.eq(Game.evolve(db, uDear), true)
  benchEvolver(p, cheap)
  T.eq(Goals.next(db, NOW).source ~= "forms", true)
  -- Not without the gold.
  p.gold = 0
  local again = benchEvolver(p, list[2])
  T.ok(Goals.next(db, NOW).source ~= "forms" or Goals.next(db, NOW).target ~= again)
end)

T.test("after the chain: the next Heroic not won this week; a win's Candle key clears it until the reset", function()
  local db = newDb()
  local p = finished(db)
  local g = Goals.next(db, NOW)
  T.eq(g.source, "heroic")
  T.eq({ g.kind, g.target }, { "heroic", "elwynn" })
  T.eq(g.text, "Heroic Elwynn Forest: win it this week for 2 Candles.")
  -- Without a clock the week is unknown: quiet.
  T.ok(Goals.next(db, nil).source ~= "heroic")
  -- The Candle a Heroic win pays (Game's commit: Economy "heroic", key "heroic:<dungeon>") moves the line on.
  local evs = ns.Economy.earn(db, "heroic", "heroic:elwynn", NOW, { detail = "elwynn" })
  T.ok(#evs > 0)
  T.eq(Goals.next(db, NOW).target, "westfall")
  -- A week later Elwynn's Heroic is a goal again.
  T.eq(Goals.next(db, { now = NOW.now + 8 * 86400 }).target, "elwynn")
  -- A Heroic more than a level above the team is skipped.
  teamAt(p, 6)
  T.eq(Goals.next(db, NOW).target ~= "westfall", true)
end)

-- Writes every Heroic's weekly key, as if each was won this week.
local function allHeroics(db, now)
  for _, key in ipairs(ns.DungeonOrder) do
    if ns.Dungeons[key].heroic then ns.Economy.earn(db, "heroic", "heroic:" .. key, now, { detail = key }) end
  end
  db.profile.economy.balance = 0 -- the Candles they paid would make a draw the goal
end

-- The first week from NOW (scanning forward) whose rule passes test(rule), and its clock.
local function weekWith(test)
  local Tour = ns.Tournament
  for k = 0, 60 do
    local now = { now = NOW.now + k * 7 * 86400 }
    local w = Tour.week({ profile = {} }, now)
    local rule = Tour.build(w.id).rule
    if test(rule) then return now, w, rule end
  end
end

T.test("after the chain: the Ranking Tournament when the team meets this week's rule, until a score this week", function()
  local Tour = ns.Tournament
  local db = newDb()
  local p = finished(db)
  local members = ns.Run.members(p, ns.Profile.teamUids(p))
  -- A ruled week the team breaks: no tournament goal.
  local nowBad = weekWith(function(r) return r.id ~= "open" and not Tour.teamAllowed(r.id, members) end)
  T.ok(nowBad ~= nil, "a week whose rule this team breaks")
  allHeroics(db, nowBad)
  T.ok(Goals.next(db, nowBad).source ~= "tournament")
  -- A ruled week the team meets.
  local now, w, rule = weekWith(function(r) return r.id ~= "open" and Tour.teamAllowed(r.id, members) end)
  T.ok(now ~= nil, "a week whose rule this team meets")
  allHeroics(db, now)
  local g = Goals.next(db, now)
  T.eq({ g.source, g.kind }, { "tournament", "tournament" })
  T.eq(g.text, "Ranking Tournament: your team fits this week's rule (" .. rule.name .. "). Play it for a grade and Candles.")
  -- A leader that breaks the rule: no tournament goal.
  local breaker
  local keys = {}
  for key in pairs(ns.Creatures) do keys[#keys + 1] = key end
  table.sort(keys)
  for _, key in ipairs(keys) do
    if not ns.Progression.RESTRICTIONS[rule.id]({ ns.Run.member({ key = key, level = 1 }) }) then breaker = key; break end
  end
  local lead = p.collection[p.teams[p.activeTeam][1]]
  local keep = lead.key
  lead.key = breaker
  T.ok(Goals.next(db, now).source ~= "tournament")
  lead.key = keep
  -- An open week: any team.
  local nowOpen, wOpen = weekWith(function(r) return r.id == "open" end)
  allHeroics(db, nowOpen)
  g = Goals.next(db, nowOpen)
  T.eq(g.source, "tournament")
  T.eq(g.text, "Ranking Tournament: any team may enter this week. Play it for a grade and Candles.")
  -- A score this week ends it; last week's score does not.
  p.tournament = { week = wOpen.id - 1, best = 900 }
  T.eq(Goals.next(db, nowOpen).source, "tournament")
  p.tournament = { week = wOpen.id, best = 900 }
  T.ok(Goals.next(db, nowOpen).source ~= "tournament")
  -- Reading the line never makes the record.
  p.tournament = nil
  Goals.next(db, nowOpen)
  T.eq(p.tournament, nil)
end)

------------------------------------------------------------------------ Restricted medals after the chain

-- A finished player with nothing else to do this week: every Heroic won, a tournament score, every Swift medal.
local function idle(db)
  local p = finished(db)
  allHeroics(db, NOW)
  local w = ns.Tournament.week(db, NOW)
  p.tournament = { week = w.id, best = 900 }
  for _, key in ipairs(ns.DungeonOrder) do
    if not ns.Dungeons[key].ranked then p.medals[key].swift = true end
  end
  return p
end

T.test("after the chain: a Restricted medal is a goal only when a saved team meets its rule, and names that team", function()
  local db = newDb()
  local p = idle(db)
  -- The level-50 team has no Fire creature: Elwynn's medal (No Fire) is the goal, as it was before #99.
  local g = Goals.next(db, NOW)
  T.eq({ g.source, g.kind, g.target, g.medal, g.team }, { "medal", "medal", "elwynn", "restricted", 1 })
  T.eq(g.text, "Elwynn Forest medal Restricted: " .. ns.Dungeons.elwynn.medals.restricted.text .. ".")
  -- A Fire creature in the active team: the medal is no longer a goal for team 1 ...
  local team1 = p.teams[1]
  local keep = p.collection[team1[2]].key
  local fire
  local keys = {}
  for key, c in pairs(ns.Creatures) do if c.attr == "fire" and not c.limited then keys[#keys + 1] = key end end
  table.sort(keys)
  fire = keys[1]
  p.collection[team1[2]].key = fire
  -- ... but a saved team 3 without one is named.
  p.teams[3] = { team1[1], team1[3], team1[4] }
  g = Goals.next(db, NOW)
  T.eq({ g.source, g.target, g.team }, { "medal", "elwynn", 3 })
  T.eq(g.text, "Elwynn Forest medal Restricted: " .. ns.Dungeons.elwynn.medals.restricted.text .. ". Team 3 qualifies.")
  -- No saved team qualifies: the line names what to build, below every goal that can be done now.
  p.teams[3] = {}
  g = Goals.next(db, NOW)
  T.ok(not (g.source == "medal" and g.target == "elwynn" and g.medal == "restricted"), g.text)
  local built = Goals.SOURCES.build(Goals.context(db, NOW))
  T.eq({ built.kind, built.target, built.medal, built.build, built.rule }, { "medal", "elwynn", "restricted", true, "noFire" })
  T.eq(built.text, "Build a team with no Fire creatures for the Restricted medal in Elwynn Forest.")
  -- Obeyed: the team built, the medal is the goal; earned, the next dungeon's medal comes up.
  p.collection[team1[2]].key = keep
  T.eq(Goals.next(db, NOW).target, "elwynn")
  p.medals.elwynn.restricted = true
  T.ok(Goals.next(db, NOW).target ~= "elwynn")
  -- Every rule has words for the build goal.
  for _, key in ipairs(ns.DungeonOrder) do
    local m = ns.Dungeons[key].medals and ns.Dungeons[key].medals.restricted
    if m then
      T.ok(Goals.BUILD[m.rule] ~= nil or m.rule == "smallTeam", key .. ": " .. tostring(m.rule))
    end
  end
end)

T.test("after the chain: the build goal ranks below a Proving Grounds grade and above the contract", function()
  local db = newDb()
  local p = idle(db)
  local fireKeys = {}
  for key, c in pairs(ns.Creatures) do if c.attr == "fire" and not c.limited then fireKeys[#fireKeys + 1] = key end end
  table.sort(fireKeys)
  for slot = 1, 5 do p.collection[p.teams[1][slot]].key = fireKeys[slot] end
  -- Every other medal earned, so Elwynn's Restricted medal (No Fire) is the one left: build.
  for _, key in ipairs(ns.DungeonOrder) do
    if not ns.Dungeons[key].ranked and key ~= "elwynn" then p.medals[key].restricted = true end
  end
  local order = Goals.ORDER
  local at = {}
  for i, n in ipairs(order) do at[n] = i end
  T.ok(at.grade < at.build and at.build < at.contract)
  local g = Goals.next(db, NOW)
  T.eq({ g.source, g.target }, { "build", "elwynn" })
  -- Not before the chain is done: the medal is said as it always was (and the stage comes first anyway).
  p.dungeons.blackrock_depths.clears = 0
  T.eq(Goals.SOURCES.build(Goals.context(db, NOW)), nil)
  local m = Goals.SOURCES.medal(Goals.context(db, NOW))
  T.eq({ m.target, m.medal, m.team }, { "elwynn", "restricted", nil })
end)

T.test("after the chain: the Restricted check is asked once per rule in one line, and a new line asks again", function()
  local db = newDb()
  local p = idle(db)
  local calls = 0
  local orig = Game.restrictedCheck
  Game.restrictedCheck = function(...) calls = calls + 1; return orig(...) end
  local ctx = Goals.context(db, NOW)
  local a = Goals.restrictedTeam(ctx, "elwynn")
  local after = calls
  T.eq(Goals.restrictedTeam(ctx, "ragefire"), a, "Ragefire Chasm has Elwynn's rule (No Fire)")
  T.eq(calls, after, "the second dungeon with the same rule is not checked again")
  -- A new context (the next Home refresh) sees a changed team.
  local team1 = p.teams[1]
  local keys = {}
  for key, c in pairs(ns.Creatures) do if c.attr == "fire" and not c.limited then keys[#keys + 1] = key end end
  table.sort(keys)
  p.collection[team1[1]].key = keys[1]
  T.eq(Goals.restrictedTeam(Goals.context(db, NOW), "elwynn"), nil)
  Game.restrictedCheck = orig
end)
