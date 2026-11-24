local T, ns = ...
-- A team of six (#62): five own creatures and a borrowed helper in slot 6, the wandering adventurers
-- (Core/Adventurers.lua) and the v8 -> v9 save migration.
local Game, Helpers, Profile, Save, Adv, Util = ns.Game, ns.Helpers, ns.Profile, ns.Save, ns.Adventurers, ns.Util

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- Marks every creature of a dungeon's floors seen (enemies and their recruits), as a clear would.
local function seeDungeon(p, key)
  for _, spec in ipairs(ns.Dungeons[key].floors) do
    local keys = { spec.boss, spec.elite }
    for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
    for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
    for _, k in pairs(keys) do
      local e = ns.Enemies[k]
      if e then Profile.markSeen(p, e.recruit) end
      Profile.markSeen(p, k)
    end
  end
end

local function keysOf(list)
  local out = {}
  for i, r in ipairs(list) do out[i] = r.key end
  return table.concat(out, ",")
end

------------------------------------------------------------------------ adventurers

T.test("adventurers: three records Game.startRun takes as they are, seen base forms at about the recommended level", function()
  local db = newDb("kobold")
  local p = db.profile
  for _, d in ipairs({ "elwynn", "westfall", "deadmines" }) do seeDungeon(p, d) end
  T.ok(Game.adventurerDay(db, 20400, 77))
  for _, d in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang", "gnomeregan" }) do
    local list = Helpers.adventurers(p, d)
    T.eq(#list, Adv.COUNT, d)
    local level = ns.Dungeons[d].recommended
    local names, keys = {}, {}
    for _, r in ipairs(list) do
      local c = ns.Creatures[r.key]
      T.ok(c and not c.retired and c.evolvedFrom == nil, r.key .. " is a known base form")
      T.ok(not keys[r.key], "no creature twice")
      keys[r.key] = true
      T.eq(r.source, "adventurer")
      T.eq(r.id, "adventurer:" .. r.key)
      T.ok(r.level >= 1 and r.level <= ns.Progression.maxLevel(r.key))
      T.ok(r.level >= math.min(level - 1, ns.Progression.maxLevel(r.key)) and r.level <= level + 1, d .. " level " .. r.level)
      T.ok(r.skill >= 0 and r.skill <= ns.Progression.skillCap(r.key))
      T.ok(#r.from <= Helpers.NAME_MAX and not r.from:find("-", 1, true) and r.from:find("^[%w ]+$"), r.from)
      T.ok(not names[r.from], "three different names")
      names[r.from] = true
      -- Helpers.sanitize returns the record unchanged (the fields a run reads), so the picker can pass it as is.
      local s = Helpers.sanitize(r)
      T.eq({ s.key, s.level, s.skill, s.awoken, s.from }, { r.key, r.level, r.skill, r.awoken, r.from })
    end
    -- Every one comes from the Book when the Book has enough that reach the level.
    local reach = 0
    for k in pairs(p.seen) do
      local c = ns.Creatures[k]
      if c and not c.retired and not c.evolvedFrom and c.maxLevel >= level - Adv.REACH then reach = reach + 1 end
    end
    if reach >= Adv.COUNT then
      for _, r in ipairs(list) do
        T.ok(p.seen[r.key], r.key .. " was seen")
        T.ok(ns.Creatures[r.key].maxLevel >= level - Adv.REACH, r.key .. " can reach about " .. level)
      end
    end
  end
  -- A run takes one as its slot-6 helper.
  local rec = Helpers.adventurers(p, "westfall")[2]
  p.dungeons.westfall = { unlocked = true, clears = 0 }
  T.openStages(p)
  local run = Game.startRun(db, "westfall", 3, { helper = rec })
  T.ok(run)
  T.eq(run.team[#run.team].key, rec.key)
  T.eq(run.team[#run.team].borrowed, { from = rec.from, source = "adventurer" })
end)

T.test("adventurers: the same day gives the same three, a new day re-rolls, and a /reload changes nothing", function()
  local db = newDb("peon")
  local p = db.profile
  for _, d in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang" }) do seeDungeon(p, d) end
  T.ok(Game.adventurerDay(db, 20000, 1234))
  local first = Helpers.adventurers(p, "deadmines")
  T.eq(Helpers.adventurers(p, "deadmines"), first, "same profile, same day")
  local ok, changed = Game.adventurerDay(db, 20000, 999)
  T.ok(ok)
  T.eq(changed, false)
  T.eq(Helpers.adventurers(p, "deadmines"), first, "the seed is kept once set")
  -- Saved and loaded again: the same three.
  local loaded = Game.init(Util.deepCopy(db))
  T.eq(Helpers.adventurers(loaded.profile, "deadmines"), first)
  -- Other days: some list differs (the draw is per day).
  local differs = false
  for day = 20001, 20006 do
    T.ok(select(2, Game.adventurerDay(db, day)))
    if keysOf(Helpers.adventurers(p, "deadmines")) ~= keysOf(first) then differs = true end
  end
  T.ok(differs, "a new day draws other adventurers")
  -- Another profile seed draws another list on the same day (at least once over a few days).
  local other = newDb("peon")
  for _, d in ipairs({ "elwynn", "westfall", "deadmines", "shadowfang" }) do seeDungeon(other.profile, d) end
  local apart = false
  for day = 20001, 20006 do
    Game.adventurerDay(other, day, 4321)
    Game.adventurerDay(db, day)
    if keysOf(Helpers.adventurers(other.profile, "deadmines")) ~= keysOf(Helpers.adventurers(p, "deadmines")) then apart = true end
  end
  T.ok(apart)
end)

T.test("adventurers: always three, on a fresh save, an unknown dungeon and a profile that has seen nothing that reaches the level", function()
  -- Before any starter: the starter squads fill in.
  local blank = Game.init(nil)
  local list = Helpers.adventurers(blank.profile, "elwynn")
  T.eq(#list, 3)
  -- A brand-new player: only the squad is seen.
  local db = newDb("murloc")
  T.eq(#Helpers.adventurers(db.profile, "elwynn"), 3)
  -- Gnomeregan with only Elwynn seen: nobody seen reaches 24, so the highest caps step in, then the squads.
  seeDungeon(db.profile, "elwynn")
  local late = Helpers.adventurers(db.profile, "gnomeregan")
  T.eq(#late, 3)
  for _, r in ipairs(late) do T.ok(r.level <= ns.Progression.maxLevel(r.key)) end
  -- No dungeon or an unknown one: the furthest open dungeon (Elwynn here).
  T.eq(Helpers.adventurers(db.profile, nil), Helpers.adventurers(db.profile, "elwynn"))
  T.eq(Helpers.adventurers(db.profile, "atlantis"), Helpers.adventurers(db.profile, "elwynn"))
  db.profile.dungeons.westfall = { unlocked = true, clears = 0 }
  T.eq(Helpers.adventurers(db.profile, nil), Helpers.adventurers(db.profile, "westfall"))
  -- Never a retired creature or an unknown key, even when the Book holds them.
  db.profile.seen.skeleton, db.profile.seen.future_beast = true, true
  for _, d in ipairs(ns.DungeonOrder) do
    for _, r in ipairs(Helpers.adventurers(db.profile, d)) do
      T.ok(r.key ~= "skeleton" and r.key ~= "future_beast")
    end
  end
  -- Heroic levels: the Heroic's recommended level.
  local h = ns.Dungeons.westfall.heroic.recommended
  seeDungeon(db.profile, "westfall")
  for _, r in ipairs(Helpers.adventurers(db.profile, "westfall", { heroic = true })) do
    T.ok(r.level >= math.min(h - 1, ns.Progression.maxLevel(r.key)) and r.level <= h + 1, "heroic level " .. r.level)
  end
end)

T.test("adventurers: the names list is safe to show", function()
  local seen = {}
  T.ok(#Adv.NAMES >= Adv.COUNT)
  for _, n in ipairs(Adv.NAMES) do
    T.ok(#n <= Helpers.NAME_MAX and n:find("^[%w ]+$") and not seen[n], n)
    T.eq(Helpers.displayName(n), n)
    seen[n] = true
  end
end)

T.test("adventurer day: stamps only whole days, keeps its seed, and repairs garbage", function()
  local db = newDb("kobold")
  local p = db.profile
  T.eq(p.adventurers, nil, "nothing saved until the first stamp")
  T.eq({ Game.adventurerDay(db, -1) }, { false, "badDay" })
  T.eq({ Game.adventurerDay(db, "x") }, { false, "badDay" })
  T.eq({ Game.adventurerDay(db, 1e12) }, { false, "badDay" })
  T.eq(p.adventurers, nil)
  T.eq({ Game.adventurerDay(db, 19999.7, 5) }, { true, true })
  T.eq(p.adventurers.day, 19999)
  local seed = p.adventurers.seed
  T.ok(type(seed) == "number" and seed >= 1)
  T.eq({ Game.adventurerDay(db, 19999) }, { true, false })
  T.eq({ Game.adventurerDay(db, 20000) }, { true, true })
  T.eq(p.adventurers.seed, seed)
  -- Repair: bad fields drop, an empty table goes.
  p.adventurers = { seed = "junk", day = -4 }
  Profile.repair(p)
  T.eq(p.adventurers, nil)
  p.adventurers = { seed = 42, day = 3.9, extra = true }
  Profile.repair(p)
  T.eq(p.adventurers, { seed = 42, day = 3 })
  p.adventurers = "no"
  Profile.repair(p)
  T.eq(p.adventurers, nil)
  T.eq(#Helpers.adventurers(p, "westfall"), 3, "still three without a stamp")
end)

------------------------------------------------------------------------ save v9

-- A v8 save: the murloc squad plus a whelp in slot 5 (the helper until v9), an assist on it, and a dismissed hint.
local function v8Save(withRun, borrowed)
  local db = newDb("murloc")
  local p = db.profile
  local whelp = Profile.addCreature(p, "black_whelp", 0)
  local wolf = Profile.addCreature(p, "timber_wolf", 0)
  p.teams[1][5] = whelp
  p.dungeons.westfall = { unlocked = true, clears = 1 }
  ns.TeamConfig.setAssist(p, 1, 5, wolf)
  p.tutorial.helperHint = true
  if withRun then
    local run = Game.startRun(db, "elwynn", 5, borrowed and { helper = borrowed } or nil)
    -- As a v8 build saved it: five members at most, the slot-5 creature flagged as the helper unless one was borrowed.
    if not borrowed then run.team[5].helper = true
    else
      table.remove(run.team, 5)
    end
    run.maxHp = ns.Run.teamTotals(run.team)
    run.hp = run.maxHp
  end
  db.version = 8
  return Util.deepCopy(db), whelp, wolf
end

T.test("v8 -> v9: saved teams keep their five slots, slot 5 becomes a plain member with its assist, the hint shows again", function()
  local saved, whelp, wolf = v8Save(false)
  local db = Game.init(Util.deepCopy(saved))
  T.ok(Save.CURRENT >= 9, "v9 or later (stages add v10, #64)")
  T.eq(db.version, Save.CURRENT)
  T.eq(db.profile.teams, saved.profile.teams, "nothing moves")
  T.eq(db.profile.teams[1][5], whelp)
  T.eq(ns.TeamConfig.assistUid(db.profile, 1, 5), wolf)
  T.eq(db.profile.tutorial.helperHint, false, "the helper hint shows once more")
  -- Unchanged, but for the lead-up stages Save v10 back-fills open behind a cleared dungeon (#64).
  local westfall = Util.deepCopy(db.profile.dungeons.westfall)
  T.eq(westfall.stages.molsen_farm, { clears = 0, backfilled = true })
  westfall.stages = nil
  T.eq(westfall, saved.profile.dungeons.westfall)
  local preview = Game.teamPreview(db)
  T.eq(#preview.members, 5)
  T.eq(preview.members[5].key, "black_whelp")
  T.eq(preview.members[5].helper, nil)
  T.eq(preview.helper, nil, "no helper until one is borrowed")
  -- A v9 save loads unchanged (the hint stays dismissed).
  db.profile.tutorial.helperHint = true
  local again = Game.init(Util.deepCopy(db))
  T.eq(again.profile.tutorial.helperHint, true)
  -- A save that never saw the hint keeps it unseen.
  saved.profile.tutorial.helperHint = false
  T.eq(Game.init(Util.deepCopy(saved)).profile.tutorial.helperHint, false)
end)

T.test("v8 -> v9: a run in progress plays on from its snapshot, its own or borrowed helper kept", function()
  local saved = v8Save(true)
  local db = Game.init(Util.deepCopy(saved))
  T.ok(db.run, "the run is still there")
  T.eq(#db.run.team, 5)
  T.eq(db.run.team[5].helper, true, "the own slot-5 helper keeps its leader skill until the run ends")
  T.eq(#ns.Skills.leaderDefs(db.run), 2)
  T.eq(db.run.maxHp, saved.run.maxHp)
  -- A move still resolves.
  local events = Game.submitMove(db, { 1, 2, 3, 4 })
  T.ok(type(events) == "table")
  -- A borrowed helper in slot 5 of a v8 run carries over too.
  local rec = { key = "water_elemental", level = 8, skill = 1, from = "Gromm Stonebreaker" }
  local savedB = v8Save(true, rec)
  T.eq(#savedB.run.team, 5)
  local dbB = Game.init(Util.deepCopy(savedB))
  T.ok(dbB.run)
  T.eq(dbB.run.team[5].borrowed, { from = "Gromm Stonebreaker" })
  T.eq(dbB.run.team[5].helper, true)
  T.eq(Game.borrowedHelper(dbB.run).key, "water_elemental")
end)
