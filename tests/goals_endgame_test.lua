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
local function obey(db)
  local p = db.profile
  local n = 0
  while Goals.next(db, NOW).kind == "replay" and n < 1000 do
    local pick = Goals.replayStage(p, Goals.context(db).level)
    for slot = 1, 5 do
      local uid = p.teams[p.activeTeam][slot]
      if uid then P.addXp(p.collection[uid], pick.xp) end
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
