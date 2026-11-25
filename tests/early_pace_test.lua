local T, ns = ...
-- Wave 8, the gentle early curve: first clears alone carry a team to each early chain dungeon at about its recommended
-- level, the early Train prices match a run's gold, and the Next line's "behind" goal (Goals "replay") sends a team that is
-- more than a level under the frontier stage to the cleared stage with the best XP a minute.
local Game, Goals, P = ns.Game, ns.Goals, ns.Progression

local NOW = { now = 1795975200, resetHour = 15 }

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "kobold")
  return db
end

-- Every chain dungeon before `frontier` cleared, every lead-up stage won (T.openStages), `frontier` open and not cleared.
local function chainTo(p, frontier)
  for _, key in ipairs(ns.DungeonOrder) do
    if key == frontier then p.dungeons[key] = { unlocked = true, clears = 0 }; break end
    p.dungeons[key] = { unlocked = true, clears = 1 }
  end
  T.openStages(p)
end

local function teamAt(p, level)
  for slot = 1, 5 do
    local uid = p.teams[p.activeTeam][slot]
    if uid then p.collection[uid].level, p.collection[uid].xp = level, 0 end
  end
end

------------------------------------------------------------------------ the curve and first clears

-- A level with its share of the way to the next: 9.34 is level 9 and a third.
local function levelAt(xp)
  local level = 1
  while xp >= P.xpToNext(level) do xp = xp - P.xpToNext(level); level = level + 1 end
  return level + xp / P.xpToNext(level)
end

T.test("first clears alone bring a team to each early chain dungeon at about its recommended level", function()
  local xp, arrived = 0, {}
  for _, key in ipairs({ "elwynn", "westfall", "ragefire", "deadmines" }) do
    for _, s in ipairs(ns.Stages.list(key)) do
      if s.main then arrived[key] = levelAt(xp) end
      local rw = s.rewards
      xp = xp + #s.floors * (rw.floorXp or 0) + (rw.bossXp or 0) + (rw.firstClearXp or 0)
    end
  end
  T.ok(arrived.elwynn >= ns.Dungeons.elwynn.recommended)
  for _, key in ipairs({ "westfall", "ragefire", "deadmines" }) do
    local rec = ns.Dungeons[key].recommended
    T.ok(arrived[key] >= rec - 0.5 and arrived[key] <= rec + 1,
      key .. string.format(" arrives at %.2f, recommended %d", arrived[key], rec))
  end
end)

T.test("an early stage's first clear pays about a Train level at the level before its own", function()
  for _, key in ipairs({ "westfall", "ragefire", "deadmines" }) do
    for _, s in ipairs(ns.Stages.list(key)) do
      if not s.main then
        local rw = s.rewards
        local gold = #s.floors * (rw.floorGold or 0) + (rw.bossGold or 0) + (rw.firstClearGold or 0)
        T.ok(gold >= P.trainCost(s.recommended - 1), key .. ":" .. s.key .. " pays " .. gold)
      end
    end
  end
  -- The slowdown: from level 12 a Train level is the long-game price.
  T.ok(P.trainCost(12) > 20 * P.trainCost(11))
end)

------------------------------------------------------------------------ the "behind" goal

T.test("behind goal: more than a level under the frontier stage and no Train level affordable: replay for XP", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "ragefire") -- its lead-up stages won: the frontier is Ragefire Chasm itself (recommended 9)
  teamAt(p, 7)
  p.gold = 0
  local g = Goals.next(db, NOW)
  T.eq(g.source, "prepare")
  T.eq(g.kind, "replay")
  -- A replay is a level under the team (Goals.REPLAY_MARGIN), a near-certain win: Westfall (7) is not offered at level 7,
  -- and Elwynn Forest's main stage pays the most XP a minute among the rest (220 XP in 4 floors).
  T.eq(g.target, "elwynn", "Elwynn Forest pays the most XP a minute a level under 7")
  T.eq(g.stage, "elwynn", "its main stage")
  T.eq(g.text, "Replay Elwynn Forest for XP: your team is level 7 and Ragefire Chasm asks for level 9.")
  -- The model's question gets the same answer.
  local again = Goals.replayGoal(db)
  T.eq({ again.kind, again.target, again.stage }, { "replay", "elwynn", "elwynn" })
  -- At level 8 Westfall (470 XP in 5 floors) is a level under and the best, but 8 is within a level of Ragefire: no goal.
  T.eq(Goals.replayStage(p, 8).dungeon, "westfall")
end)

T.test("behind goal: Train first when gold pays a level; quiet within a level of the stage", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "ragefire")
  teamAt(p, 7)
  p.gold = 5000
  T.eq(Goals.next(db, NOW).kind, "train")
  T.eq(Goals.replayGoal(db), nil)
  p.gold = 0
  teamAt(p, 8) -- 8 = 9 - 1: not behind enough; the line is the stage
  local g = Goals.next(db, NOW)
  T.eq(g.source, "frontier")
  T.eq(g.kind, "dungeon")
  T.eq(Goals.replayGoal(db), nil)
  -- The team's level is the rounded average: 7.5 rounds to 8.
  local t = p.teams[p.activeTeam]
  p.collection[t[1]].level, p.collection[t[2]].level = 7, 7
  p.collection[t[3]].level, p.collection[t[4]].level = 8, 8
  T.eq(Goals.next(db, NOW).kind, "dungeon")
  p.collection[t[4]].level = 7
  T.eq(Goals.next(db, NOW).kind, "replay")
end)

T.test("behind goal: a lead-up stage as the frontier is named, and the pick is by XP a minute from the best wins", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "deadmines")
  p.dungeons.deadmines.stages = nil -- The Mine (recommended 9) is the frontier
  teamAt(p, 7)
  p.gold = 0
  local g = Goals.next(db, NOW)
  T.eq(g.kind, "replay")
  T.eq(g.text, "Replay Elwynn Forest for XP: your team is level 7 and The Mine asks for level 9.")
  -- XP a minute counts 3 turns a floor (plus 3 between runs), never the player's best win, so a fast win does not pin a stage.
  p.dungeons.westfall.stages.longshore.best = 1
  local pick = Goals.replayStage(p, 7)
  T.eq({ pick.dungeon, pick.stage, pick.runKey, pick.name, pick.xp, pick.turns }, { "elwynn", "elwynn", nil, "Elwynn Forest", 220, 12 })
  -- A lead-up stage is named by its own name when it pays the most: only The Longshore cleared below level 7.
  local only = { dungeons = { westfall = { unlocked = true, clears = 0, stages = { molsen_farm = { clears = 1 },
    jangolode = { clears = 1 }, longshore = { clears = 1 } } } } }
  pick = Goals.replayStage(only, 7)
  T.eq({ pick.dungeon, pick.stage, pick.runKey, pick.name, pick.xp, pick.turns }, { "westfall", "longshore", "longshore", "The Longshore", 105, 9 })
  -- Only stages a level under the team's, and only cleared ones.
  T.eq(Goals.replayStage(p, 1), nil)
  local lead = Goals.replayStage({ dungeons = { elwynn = { unlocked = true, clears = 0 } } }, 30)
  T.eq(lead, nil)
end)

T.test("behind goal: quiet when every member is at its cap, in a run, or with an Idol to place", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "wailing_caverns") -- recommended 20
  local t = p.teams[p.activeTeam]
  for slot = 1, 5 do
    local uid = ns.Profile.addCreature(p, "skeleton", 0) -- a 1-star, cap 15, no evolution
    p.collection[uid].level = 15
    t[slot] = uid
  end
  p.gold = 0
  local g = Goals.next(db, NOW)
  T.ok(g.kind ~= "replay", "all capped: " .. g.kind)
  T.eq(Goals.replayGoal(db), nil)
  -- One member with room (a limit break bought): XP helps it, so the line says replay.
  p.collection[t[3]].limitBreak = 5
  g = Goals.next(db, NOW)
  T.eq(g.kind, "replay")
  T.ok(ns.Dungeons[g.target].recommended <= 14)
  -- An Idol and a locked awakening: that comes first (the awaken fix).
  if ns.Awoken then
    ns.Awoken.grant(p, 1)
    T.eq(Goals.next(db, NOW).kind, "awaken")
    T.eq(Goals.replayGoal(db), nil)
    p.items.idol_of_awakening = 0
  end
  -- In a run: nothing to do on Home.
  db.run = { dungeon = "deadmines" }
  T.eq(Goals.replayGoal(db), nil)
end)

T.test("behind goal: ahead of the leader's evolution when nothing can be paid, after it when Train can", function()
  local db = newDb()
  local p = db.profile
  chainTo(p, "shadowfang") -- hard content (recommended 18); its lead-up stages won
  teamAt(p, 12)
  p.items.hogger_paw = 1 -- the leader's trophy: only the 500 gold is missing
  p.gold = 0
  local lead = ns.Game.leaderEvolution(db)
  T.eq(lead.evolved, false)
  local g = Goals.next(db, NOW)
  T.eq(g.kind, "replay", "a replay earns the gold the evolution needs: " .. g.text)
  T.eq(g.target, "ragefire", "Ragefire Chasm (9) pays the most XP a minute a level under 12")
  T.eq(g.text, "Replay Ragefire Chasm for XP: your team is level 12 and Shadowfang Keep asks for level 18.")
  teamAt(p, 13)
  T.eq(Goals.next(db, NOW).target, "deadmines", "at 13 the Deadmines (12) is a level under: it pays the most")
  teamAt(p, 12)
  -- With gold for a Train level, #81's order holds: the leader's evolution first (it needs level 12).
  p.collection[p.teams[p.activeTeam][1]].level = 11
  p.gold = 20000
  g = Goals.next(db, NOW)
  T.eq(g.kind, "evolve")
  T.eq(g.ready, false)
  -- The leader ready: its evolution, before anything else.
  p.collection[p.teams[p.activeTeam][1]].level = 12
  g = Goals.next(db, NOW)
  T.eq({ g.kind, g.ready }, { "evolve", true })
end)

------------------------------------------------------------------------ the helper a new player takes

T.test("adventurer fit: a leader skill that reaches the team scores higher than one that does not", function()
  local db = newDb("kobold")
  local p = db.profile
  local H = ns.Helpers
  -- The Geomancer's leader skill lifts kobolds; a murloc leader's reaches no kobold.
  local kobold = H.adventurerFit(p, { key = "kobold_geomancer", level = 9 })
  local murloc = H.adventurerFit(p, { key = "murloc_coastrunner", level = 9 })
  T.ok(kobold > murloc, string.format("kobold %.2f, murloc %.2f", kobold, murloc))
  -- One term per member (the helper too), each at least 1: a skill that reaches nobody scores the member count.
  T.ok(murloc >= #ns.Run.teamMembers(p, nil, H.sanitize({ key = "murloc_coastrunner", level = 9 })) - 1e-9)
  T.eq(H.adventurerFit(p, { key = "no_such_creature", level = 9 }), 0)
end)
