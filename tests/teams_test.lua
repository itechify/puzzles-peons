local T, ns = ...
-- Saved teams: profile.teams (five places), profile.activeTeam, Game.setActiveTeam / copyTeam / clearTeam /
-- teams / restrictedCheck, the v7 migration, and every "the team" path following the active team.
local Game, Save, Profile, Progression, Util = ns.Game, ns.Save, ns.Profile, ns.Progression, ns.Util

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function give(db, key, level)
  local uid = Profile.addCreature(db.profile, key, 0)
  db.profile.collection[uid].level = level or 1
  return uid
end

-- The first creature key (sorted, so the pick is the same on every run) that passes `want`.
local function creature(want)
  local keys = {}
  for key in pairs(ns.Creatures) do keys[#keys + 1] = key end
  table.sort(keys)
  for _, key in ipairs(keys) do
    if want(ns.Creatures[key], key) then return key end
  end
  error("no creature matches")
end

local function has(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

T.test("a profile has five team places; the starter squad is team 1 and the active team", function()
  local fresh = Game.init(nil)
  T.eq(Profile.MAX_TEAMS, 5)
  T.eq(fresh.profile.teams, { {}, {}, {}, {}, {} })
  T.eq(fresh.profile.activeTeam, 1)
  local db = newDb("kobold")
  local p = db.profile
  T.eq(p.teams, { { 1, 2, 3, 4 }, {}, {}, {}, {} })
  T.eq(p.activeTeam, 1)
  T.eq(Profile.teamEmpty(p, 1), false)
  T.eq(Profile.teamEmpty(p, 2), true)
  T.eq(Profile.teamEmpty(p, 9), true, "a place that does not exist counts as empty")
  local list = Game.teams(db)
  T.eq(#list, 5)
  T.eq(list[1].index, 1)
  T.eq(list[1].active, true)
  T.eq(list[1].empty, false)
  T.eq(list[1].count, 4)
  T.eq(list[1].leader, "kobold_geomancer")
  T.eq(list[1].members[2], { slot = 2, uid = 2, key = "kobold_tunneler" })
  T.eq(list[3], { index = 3, active = false, empty = true, count = 0, members = {} })
end)

T.test("setTeamSlot takes teams 1 to 5 only", function()
  local db = newDb()
  T.ok(Game.setTeamSlot(db, 5, 1, 2))
  T.eq(db.profile.teams[5], { 2 })
  for _, bad in ipairs({ 0, 6, 1.5, "2" }) do
    T.eq(select(2, Game.setTeamSlot(db, bad, 1, 2)), "badTeam")
  end
  T.eq(select(2, Game.setTeamSlot(db, nil, 1, 2)), "badTeam")
end)

T.test("copyTeam copies slot for slot, holes included, into a table of its own", function()
  local db = newDb()
  local p = db.profile
  local whelp = give(db, "black_whelp")
  T.ok(Game.setTeamSlot(db, 1, 5, whelp))
  T.ok(Game.setTeamSlot(db, 1, 3, nil))
  T.ok(Game.copyTeam(db, 1, 3))
  T.eq(p.teams[3][1], 1)
  T.eq(p.teams[3][2], 2)
  T.eq(p.teams[3][3], nil, "the hole in slot 3 is copied")
  T.eq(p.teams[3][4], 4)
  T.eq(p.teams[3][5], whelp, "and so is slot 5")
  T.ok(p.teams[3] ~= p.teams[1], "the copy is another table")
  -- changing the copy leaves the original alone, and the other way round
  T.ok(Game.setTeamSlot(db, 3, 3, 3))
  T.ok(Game.setTeamSlot(db, 1, 4, nil))
  T.eq(p.teams[1][3], nil)
  T.eq(p.teams[3][4], 4)
  -- a copy replaces whatever the target held
  T.ok(Game.copyTeam(db, 1, 3))
  T.eq(p.teams[3][3], nil)
  T.eq(p.teams[3][4], nil)
  T.eq(Game.teamPreview(db, 3).members[3].uid, whelp, "slot 5 is a member of the copy (#62)")
  T.eq(p.activeTeam, 1, "copying does not switch")
  -- refusals change nothing
  local before = Util.deepCopy(p.teams)
  T.eq(select(2, Game.copyTeam(db, 1, 1)), "badTeam")
  T.eq(select(2, Game.copyTeam(db, 1, 6)), "badTeam")
  T.eq(select(2, Game.copyTeam(db, 0, 2)), "badTeam")
  T.eq(select(2, Game.copyTeam(db, 1.5, 2)), "badTeam")
  T.eq(select(2, Game.copyTeam(db, 2, 4)), "emptyTeam")
  T.eq(p.teams, before)
end)

T.test("setActiveTeam: a saved team only, and never during a run", function()
  local db = newDb()
  local p = db.profile
  for _, bad in ipairs({ 0, 6, 2.5, "2" }) do
    T.eq(select(2, Game.setActiveTeam(db, bad)), "badTeam")
  end
  T.eq(select(2, Game.setActiveTeam(db, nil)), "badTeam")
  T.eq(select(2, Game.setActiveTeam(db, 2)), "emptyTeam")
  T.eq(p.activeTeam, 1)
  T.ok(Game.copyTeam(db, 1, 2))
  T.ok(Game.setActiveTeam(db, 2))
  T.eq(p.activeTeam, 2)
  T.ok(Game.setActiveTeam(db, 2), "choosing the active team again is fine")
  -- during a run every team change is refused and nothing moves
  T.ok(Game.startRun(db, "elwynn", 5))
  local before = Util.deepCopy(p.teams)
  T.eq(select(2, Game.setActiveTeam(db, 1)), "inRun")
  T.eq(select(2, Game.copyTeam(db, 2, 3)), "inRun")
  T.eq(select(2, Game.clearTeam(db, 1)), "inRun")
  T.eq(select(2, Game.clearTeam(db, 2)), "inRun")
  T.ok(Game.setActiveTeam(db, 2), "the active team is still the active team")
  T.eq(p.activeTeam, 2)
  T.eq(p.teams, before)
  Game.abandonRun(db)
  T.ok(Game.setActiveTeam(db, 1))
  T.eq(p.activeTeam, 1)
end)

T.test("clearTeam frees a place; the active team hands over to its nearest neighbour; the last team stays", function()
  local db = newDb()
  local p = db.profile
  T.eq(select(2, Game.clearTeam(db, 1)), "lastTeam")
  T.eq(p.teams[1], { 1, 2, 3, 4 })
  T.eq(select(2, Game.clearTeam(db, 0)), "badTeam")
  T.eq(select(2, Game.clearTeam(db, 6)), "badTeam")
  T.ok(Game.clearTeam(db, 4), "clearing an empty place is fine")
  T.ok(Game.copyTeam(db, 1, 2))
  T.ok(Game.copyTeam(db, 1, 3))
  T.ok(Game.copyTeam(db, 1, 5))
  -- a team that is not active: just gone
  T.ok(Game.clearTeam(db, 5))
  T.eq(p.teams[5], {})
  T.eq(p.activeTeam, 1)
  -- the active team in the middle: the one before it takes over
  T.ok(Game.setActiveTeam(db, 3))
  T.ok(Game.clearTeam(db, 3))
  T.eq(p.teams[3], {})
  T.eq(p.activeTeam, 2)
  -- the first team: the next saved one takes over
  T.ok(Game.setActiveTeam(db, 1))
  T.ok(Game.clearTeam(db, 1))
  T.eq(p.teams[1], {})
  T.eq(p.activeTeam, 2)
  T.eq(select(2, Game.clearTeam(db, 2)), "lastTeam")
  T.eq(p.activeTeam, 2)
  -- nothing left the collection, and the freed places are tables again
  for uid = 1, 4 do T.ok(p.collection[uid]) end
  T.eq(p.teams, { {}, { 1, 2, 3, 4 }, {}, {}, {} })
  T.eq(select(2, Game.setActiveTeam(db, 1)), "emptyTeam")
end)

T.test("runs, previews and goals follow the active team", function()
  local db = newDb("peon")
  local p = db.profile
  local wolf, bear = give(db, "timber_wolf", 3), give(db, "young_forest_bear", 2)
  T.ok(Game.setTeamSlot(db, 2, 1, wolf))
  T.ok(Game.setTeamSlot(db, 2, 5, bear))
  T.eq(Game.teamPreview(db).members[1].key, "orc_peon")
  T.eq(Game.leaderEvolution(db).key, "orc_peon")
  T.ok(Game.setActiveTeam(db, 2))
  T.eq(Profile.teamUids(p), { wolf, bear })
  local preview = Game.teamPreview(db)
  T.eq(#preview.members, 2)
  T.eq(preview.members[1].key, "timber_wolf")
  T.eq(preview.helperUid, nil, "slot 5 is the team's own fifth member, not a helper (#62)")
  T.eq(Game.teamPreview(db, 1).members[1].key, "orc_peon", "another team can still be previewed by index")
  T.eq(Game.leaderEvolution(db).key, "timber_wolf")
  local run = Game.startRun(db, "elwynn", 7)
  T.eq(#run.team, 2)
  T.eq(run.team[1].uid, wolf)
  T.eq(run.team[2].uid, bear)
  T.eq(run.team[2].helper, nil)
  T.eq(run.maxHp, preview.hp)
  -- the run's team earns the run XP; team 1, off this run, gets camp XP
  local xpBefore = p.collection[1].xp + p.collection[1].level * 1000
  Game.abandonRun(db)
  T.ok(db.lastResult)
  T.eq(p.activeTeam, 2, "finishing a run leaves the active team alone")
  T.ok(p.collection[1].xp + p.collection[1].level * 1000 >= xpBefore)
  -- the evolve-prep goal reads the active team's leader
  Game.ackResult(db)
  p.dungeons.shadowfang = { unlocked = true, clears = 0 }
  p.items.vancleef_bandana = 1
  T.ok(Game.setActiveTeam(db, 1))
  local goal = Game.nextGoal(db)
  T.eq(goal.kind, "evolve")
  T.eq(goal.target, 1)
  T.ok(Game.setActiveTeam(db, 2))
  goal = Game.nextGoal(db)
  T.ok(not (goal.kind == "evolve" and goal.target == 1), "team 2's leader is not the Orc Peon")
end)

T.test("an empty active team is safe everywhere it is read", function()
  local db = Game.init(nil)
  T.eq(#Game.teamPreview(db).members, 0)
  T.eq(Game.leaderEvolution(db), nil)
  T.eq(Game.restrictedCheck(db, "elwynn").met, false)
  T.eq(select(2, Game.startRun(db, "elwynn", nil, { stage = ns.Stages.list("elwynn")[1].key })), "noTeam")
  T.eq(Game.nextGoal(db).kind, "none")
  -- a team emptied behind the core's back (a hand-edited save) still refuses to start a run
  local db2 = newDb()
  db2.profile.teams[1] = {}
  T.eq(select(2, Game.startRun(db2, "elwynn")), "noTeam")
  T.eq(#Game.teamPreview(db2).members, 0)
end)

-- Team 1 of a fresh murloc save, rebuilt from these creature keys (slot 5 = the helper when five are given).
local function teamOf(db, idx, keys)
  db.profile.teams[idx] = {}
  for slot, key in pairs(keys) do
    db.profile.teams[idx][slot] = give(db, key, 5)
  end
end

T.test("restrictedCheck agrees with the medal the commit would grant, for every rule", function()
  local fire = creature(function(c) return c.attr == "fire" and not c.retired end)
  local subFire = creature(function(c) return c.sub == "fire" and c.attr ~= "fire" and not c.retired end)
  local shadow = creature(function(c) return (c.attr == "shadow" or c.sub == "shadow") and not c.retired end)
  local healer = creature(function(c) return Progression.activeHeals(c.active) and not c.retired end)
  local plain = creature(function(c)
    return c.attr ~= "fire" and c.sub ~= "fire" and c.attr ~= "shadow" and c.sub ~= "shadow"
      and not Progression.activeHeals(c.active) and c.family == "murloc" and not c.retired
  end)
  local other = creature(function(c)
    return c.attr ~= "fire" and c.sub ~= "fire" and c.attr ~= "shadow" and c.sub ~= "shadow"
      and not Progression.activeHeals(c.active) and c.family ~= "murloc" and not c.retired
  end)
  local cases = {
    { "elwynn", "noFire", fire }, { "elwynn", "noFire", subFire }, { "westfall", "oneFamily", other },
    { "deadmines", "noHealers", healer }, { "shadowfang", "noShadow", shadow },
  }
  for _, case in ipairs(cases) do
    local dungeon, rule, offender = case[1], case[2], case[3]
    T.eq(ns.Dungeons[dungeon].medals.restricted.rule, rule)
    -- three shapes: a clean team, an offender in the middle, an offender only as the helper
    for shape, keys in pairs({
      clean = { plain, plain }, middle = { plain, offender, plain }, helper = { [1] = plain, [5] = offender },
    }) do
      local db = newDb()
      for _, key in ipairs(ns.DungeonOrder) do db.profile.dungeons[key] = { unlocked = true, clears = 1 } end
      teamOf(db, 1, keys)
      local check = Game.restrictedCheck(db, dungeon)
      local where = dungeon .. " " .. shape .. " (" .. offender .. ")"
      T.eq(check.rule, rule, where)
      T.eq(check.need, ns.Dungeons[dungeon].medals.restricted.text, where)
      T.eq(check.met, shape == "clean", where)
      if shape == "clean" then
        T.eq(check.offenders, {}, where)
      else
        T.eq(check.offenders, { ns.Creatures[offender].name }, where)
      end
      local run = Game.startRun(db, dungeon, 11)
      T.ok(run, where)
      T.eq(has(Progression.medalsMet(dungeon, run), "restricted"), check.met, where .. ": the commit judges the same")
    end
  end
end)

T.test("restrictedCheck judges the team it is asked about; the active team by default", function()
  local fire = creature(function(c) return c.attr == "fire" and not c.retired end)
  local frost = creature(function(c) return c.attr == "frost" and c.sub ~= "fire" and not c.retired end)
  local db = newDb()
  teamOf(db, 1, { fire, frost })
  teamOf(db, 2, { frost })
  T.eq(Game.restrictedCheck(db, "elwynn").met, false)
  T.eq(Game.restrictedCheck(db, "elwynn", 1).met, false)
  T.eq(Game.restrictedCheck(db, "elwynn", 2).met, true)
  T.eq(Game.restrictedCheck(db, "elwynn", 3).met, false, "an empty team earns nothing")
  T.eq(Game.restrictedCheck(db, "elwynn", 3).offenders, {})
  T.ok(Game.setActiveTeam(db, 2))
  T.eq(Game.restrictedCheck(db, "elwynn").met, true)
  T.eq(Game.restrictedCheck(db, "nowhere"), nil)
  -- and the run started now is the one that would earn it
  local run = Game.startRun(db, "elwynn", 3)
  T.eq(has(Progression.medalsMet("elwynn", run), "restricted"), true)
end)

T.test("an evolution shows in every saved team that holds the creature", function()
  local db = newDb("kobold")
  local p = db.profile
  T.ok(Game.copyTeam(db, 1, 2))
  p.collection[1].level = ns.Progression.maxLevel("kobold_geomancer")
  p.items.hogger_paw = 1
  p.gold = 5000
  T.ok(Game.evolve(db, 1))
  T.eq(Game.teams(db)[1].leader, "kobold_candlekeeper")
  T.eq(Game.teams(db)[2].leader, "kobold_candlekeeper")
end)

-- A db as the v6 build saved it: profile.teams holds one team.
local function v6Db(midRun)
  local db = newDb("kobold")
  local p = db.profile
  local whelp = give(db, "black_whelp", 4)
  p.teams = { { 1, 2, nil, 4, whelp } }
  p.gold = 77
  if midRun then Game.startRun(db, "elwynn", 9) end
  db.version = 6
  return Util.deepCopy(db), whelp
end

T.test("v6 -> v7: team 1 is kept as it is, four empty places are added, nothing else changes", function()
  T.ok(Save.CURRENT >= 7, "v7 or later (Blackfathom and Gnomeregan add v8)")
  local saved, whelp = v6Db(true)
  local db = Game.init(Util.deepCopy(saved))
  T.eq(db.version, Save.CURRENT)
  T.eq(db.profile.activeTeam, 1)
  T.eq(#db.profile.teams, 5)
  local t = db.profile.teams[1]
  T.eq({ t[1], t[2], t[3], t[4], t[5] }, { 1, 2, nil, 4, whelp })
  for i = 2, 5 do T.eq(db.profile.teams[i], {}) end
  T.eq(db.run, saved.run, "the run in progress is untouched")
  T.eq(db.profile.gold, 77)
  T.eq(db.profile.collection, saved.profile.collection)
  -- migrating twice changes nothing more
  local again = Game.init(Util.deepCopy(db))
  T.eq(again, db)
  -- the migrated save can use its new places
  Game.abandonRun(db)
  T.ok(Game.copyTeam(db, 1, 2))
  T.ok(Game.setActiveTeam(db, 2))
end)

T.test("v6 -> v7: odd team data is repaired without losing a team", function()
  -- a second team an older core call made, and it was the active one
  local db = v6Db()
  db.profile.teams[2] = { 3 }
  db.profile.activeTeam = 2
  db = Game.init(db)
  T.eq(db.profile.teams[2], { 3 })
  T.eq(db.profile.activeTeam, 2)
  T.eq(db.profile.teams[1][1], 1)
  -- junk in the team list and in activeTeam
  for _, active in ipairs({ 9, 0, 2.5, "1", false }) do
    local junk = v6Db()
    junk.profile.teams[2] = 7
    junk.profile.teams[4] = "x"
    junk.profile.activeTeam = active
    junk = Game.init(junk)
    T.eq(junk.profile.activeTeam, 1)
    T.eq(junk.profile.teams[1][1], 1)
    for i = 2, 5 do T.eq(junk.profile.teams[i], {}) end
  end
  -- no team list at all
  local none = v6Db()
  none.profile.teams, none.profile.activeTeam = nil, nil
  none = Game.init(none)
  T.eq(none.profile.teams, { {}, {}, {}, {}, {} })
  T.eq(none.profile.activeTeam, 1)
  -- a v6 save whose profile is gone migrates to a fresh one
  local lost = Game.init({ version = 6, profile = "gone" })
  T.eq(lost.version, Save.CURRENT)
  T.eq(lost.profile.teams, { {}, {}, {}, {}, {} })
end)

T.test("repair cleans every saved team: unknown uids and repeats are dropped", function()
  local db = newDb()
  local p = db.profile
  p.teams[2] = { 1, 1, 99, 4 }
  p.teams[5] = { [2] = 3, [5] = 3 }
  Game.init(db)
  local t2, t5 = p.teams[2], p.teams[5]
  T.eq({ t2[1], t2[2], t2[3], t2[4] }, { 1, nil, nil, 4 })
  T.eq({ t5[2], t5[5] }, { 3, nil })
  -- a save from a newer build with more places keeps them, but this build stays on teams 1 to 5
  local future = Game.init({ version = 99, profile = { starter = "murloc",
    collection = { [1] = { key = "murloc_tidehunter" } }, teams = { { 1 }, {}, {}, {}, {}, { 1 } }, activeTeam = 6 } })
  T.eq(future.profile.teams[6], { 1 })
  T.eq(future.profile.activeTeam, 1)
end)

T.test("setTeamSlot refuses during a run", function()
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  ns.Game.startRun(db, "elwynn", 3)
  local ok, why = ns.Game.setTeamSlot(db, 1, 2, nil)
  T.eq(ok, false); T.eq(why, "runInProgress")
end)
