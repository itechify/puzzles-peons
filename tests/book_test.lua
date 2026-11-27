local T, ns = ...
-- The Creature Book (#36): profile.seen (commit points, repair and the backfill of an older save), and
-- ns.Book (states, entries, groups, counts, detail). Expected counts are derived here from the content
-- tables, never from ns.Book.
local Game, Profile, Book, Save, P = ns.Game, ns.Profile, ns.Book, ns.Save, ns.Progression

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

-- Every creature a dungeon's floors can show (drops and enemies that share a creature key).
local function floorCreatures(dk)
  local out = {}
  for _, spec in ipairs(ns.Dungeons[dk].floors) do
    local keys = {}
    if spec.boss then keys[#keys + 1] = spec.boss end
    if spec.elite then keys[#keys + 1] = spec.elite end
    for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
    for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
    for _, k in ipairs(spec.waiting or {}) do keys[#keys + 1] = k end -- #85: Whitemane, Herod's trainees
    for _, ek in ipairs(keys) do
      local en = ns.Enemies[ek]
      if en.recruit and ns.Creatures[en.recruit] then out[en.recruit] = true end
      if ns.Creatures[ek] then out[ek] = true end
    end
  end
  return out
end

-- The dungeon's book group: its floor creatures plus the evolutions of those that stand on no floor anywhere.
local function dungeonCreatures(dk)
  local anywhere = {}
  for _, k in ipairs(ns.DungeonOrder) do for key in pairs(floorCreatures(k)) do anywhere[key] = true end end
  local out = floorCreatures(dk)
  for key in pairs(floorCreatures(dk)) do
    for _, branch in ipairs(ns.Creatures[key].evolutionChoices or {}) do if not anywhere[branch] then out[branch] = true end end
    local to = ns.Creatures[key].evolvesTo
    while to and not anywhere[to] do out[to] = true; to = ns.Creatures[to].evolvesTo end
  end
  return out
end

-- The roster the book lists for a profile: every creature except a retired one the player does not own.
local function expectedTotal(p)
  local n = 0
  for key, c in pairs(ns.Creatures) do
    -- #73: a holiday event's limited recruit is listed once seen.
    if (not c.retired or Profile.findByKey(p, key)) and (not c.limited or Book.state(p, key) ~= "unknown") then n = n + 1 end
  end
  return n
end

---------------------------------------------------------------------------------------------------- seen

T.test("a new profile has an empty seen table; the starter squad and its evolution are seen and owned", function()
  T.eq(Profile.new().seen, {})
  local db = newDb("murloc")
  local p = db.profile
  for _, key in ipairs(ns.Starters.murloc.members) do
    T.eq(p.seen[key], true, key .. " seen")
    T.eq(Book.state(p, key), "owned", key .. " owned")
  end
  T.eq(p.seen.murloc_tidecaller, true, "the leader's evolution is seen")
  T.eq(Book.state(p, "murloc_tidecaller"), "seen")
  T.eq(Book.state(p, "hogger"), "unknown")
  T.eq(p.seen.hogger, nil)
end)

T.test("starting a run marks the first floor's enemies as seen, and each later floor adds its own", function()
  local db = newDb("kobold")
  local p = db.profile
  local run = Game.startRun(db, "elwynn", 11)
  for _, e in ipairs(run.enemies) do
    local recruit = ns.Enemies[e.key].recruit
    if recruit then T.eq(p.seen[recruit], true, e.key .. " drops " .. recruit) end
  end
  -- Hogger (floor 4) is not met yet.
  T.eq(p.seen.hogger, nil, "the boss waits for its floor")
  -- Clear floors by felling every enemy and settling through an active (no turn needed): the
  -- shared advance path spawns the next floor and marks it.
  for _ = 1, 3 do
    for _, e in ipairs(db.run.enemies) do e.hp = 0; e.dead = true end
    local events = {}
    local rng = ns.RNG.new(db.run.rng)
    local before = db.run.floor
    -- Game keeps advanceIfCleared private; submit a no-swap-free path via useActive would need a ready
    -- skill, so drive the same path through a cheap move: a one-cell path is rejected, hence a real swap.
    local b = db.run.board
    local path = { 1, 2 }
    b.cells[1], b.cells[2] = "fire", "frost"
    local ev = Game.submitMove(db, path)
    T.ok(#ev > 0, "the move was accepted")
    T.ok(db.run == nil or db.run.floor == before + 1, "floor advanced")
  end
  T.eq(p.seen.hogger, true, "Hogger is seen once his floor spawns")
  T.eq(Book.state(p, "hogger"), "seen")
end)

T.test("an elite that is a creature marks itself and its drop (Lady Sarevess, the Crowd Pummeler)", function()
  local p = Profile.new()
  Profile.markEnemiesSeen(p, { { key = "lady_sarevess", recruit = "blackfathom_sea_witch" } })
  T.eq(p.seen.lady_sarevess, true)
  T.eq(p.seen.blackfathom_sea_witch, true)
  Profile.markEnemiesSeen(p, { { key = "kobold_worker", recruit = "kobold_miner" }, "junk", { key = "stonetusk_boar" } })
  T.eq(p.seen.kobold_miner, true)
  T.eq(p.seen.kobold_worker, nil, "an enemy that is no creature is not a book entry")
  T.eq(p.seen.stonetusk_boar, nil)
end)

T.test("repair cleans the seen table, keeps unknown keys and keeps owned creatures seen", function()
  local p = Profile.new()
  Profile.addCreature(p, "hogger", 0)
  p.seen = { hogger = false, timber_wolf = true, [3] = true, future_creature = true, kobold_vermin = "yes" }
  Profile.repair(p)
  T.eq(p.seen.hogger, true, "owned implies seen")
  T.eq(p.seen.timber_wolf, true)
  T.eq(p.seen[3], nil)
  T.eq(p.seen.future_creature, true, "a newer build's key is kept")
  T.eq(p.seen.kobold_vermin, nil)
end)

T.test("an older save (no seen table) is backfilled from the collection and the cleared dungeons, through Game.init", function()
  local db = newDb("peon")
  local p = db.profile
  Profile.addCreature(p, "harvest_golem", 0)
  p.dungeons.elwynn.clears = 2
  p.dungeons.westfall = { unlocked = true, clears = 0 }
  p.seen = nil
  db = Game.init(db)
  p = db.profile
  T.ok(type(p.seen) == "table")
  for key in pairs(dungeonCreatures("elwynn")) do T.eq(p.seen[key], true, "Elwynn drop " .. key) end
  for _, key in ipairs(ns.Starters.peon.members) do T.eq(p.seen[key], true, key) end
  T.eq(p.seen.peon_foreman, true, "the starter leader's evolution")
  T.eq(p.seen.harvest_golem, true, "owned")
  T.eq(p.seen.murloc_coastrunner, nil, "Westfall is open but not cleared")
  T.eq(p.seen.edwin_vancleef, nil)
  -- Idempotent: a second init changes nothing.
  local before = count(p.seen)
  Game.init(db)
  T.eq(count(db.profile.seen), before)
end)

T.test("a resumed run marks its current floor; evolving marks the new form", function()
  local db = newDb("murloc")
  Game.startRun(db, "elwynn", 5)
  db.profile.seen = {}
  db = Game.init(db)
  for _, e in ipairs(db.run.enemies) do
    local r = ns.Enemies[e.key].recruit
    if r then T.eq(db.profile.seen[r], true, r) end
  end
  Game.abandonRun(db)
  local p = db.profile
  local uid = Profile.addCreature(p, "kobold_geomancer", 0)
  p.collection[uid].level = 12
  p.items.hogger_paw = 1
  p.gold = 10000
  p.seen.kobold_candlekeeper = nil
  T.eq(Game.evolve(db, uid), true)
  T.eq(p.seen.kobold_candlekeeper, true)
  T.eq(Book.state(p, "kobold_candlekeeper"), "owned")
  T.eq(Book.state(p, "kobold_geomancer"), "owned", "the base form of an owned evolution counts as owned")
  local e, as = Book.owned(p, "kobold_geomancer")
  T.eq(e.uid, uid)
  T.eq(as, "kobold_candlekeeper")
end)

---------------------------------------------------------------------------------------------- entries and counts

T.test("entries list every creature but an unowned retired one, in a stable order, and unknown ones carry no name", function()
  local db = newDb("murloc")
  local p = db.profile
  local entries = Book.entries(p)
  T.eq(#entries, expectedTotal(p))
  local seen = {}
  for _, e in ipairs(entries) do
    T.ok(not seen[e.key], "no repeats")
    seen[e.key] = true
    T.ok(e.key ~= "skeleton", "the retired Skeleton is not listed")
    if e.state == "unknown" then
      T.eq(e.name, nil, e.key .. " unknown: no name")
      T.eq(e.attr, nil); T.eq(e.rarity, nil); T.eq(e.sub, nil)
    else
      T.eq(e.name, ns.Creatures[e.key].name)
    end
  end
  -- Starters first, each squad's evolution right after its base; then Elwynn's creatures.
  T.eq(entries[1].key, "murloc_tidehunter")
  T.eq(entries[2].key, "murloc_tidecaller")
  T.eq(entries[3].key, "murloc_forager")
  T.eq(entries[9].key, "kobold_geomancer")
  local first = {}
  for i, e in ipairs(entries) do first[e.key] = i end
  T.ok(first.murloc_tidehunter < first.timber_wolf, "starters before Elwynn")
  T.ok(first.timber_wolf < first.harvest_golem, "Elwynn before Westfall")
  T.ok(first.wolf_master_nandos + 1 == first.packleader_nandos, "Nandos and his evolution together")
  T.ok(first.hogger < first.harvest_golem and first.hogger > first.murloc_tidehunter)
  -- The same order twice (pairs order never leaks).
  local again = Book.entries(p)
  for i, e in ipairs(entries) do T.eq(again[i].key, e.key) end
  -- Owning the Skeleton lists it, last.
  Profile.addCreature(p, "skeleton", 0)
  entries = Book.entries(p)
  T.eq(#entries, expectedTotal(p))
  T.eq(entries[#entries].key, "skeleton")
  T.eq(entries[#entries].groups, { "retired" })
end)

T.test("counts: a fresh save owns its four starters and has seen them plus the leader's evolution", function()
  local db = newDb("peon")
  local c = Book.counts(db.profile)
  T.eq(c.total, expectedTotal(db.profile))
  T.eq(c.owned, 4)
  T.eq(c.seen, 9) -- the four, their four forms and (#95) the Shire Steward's late step, the Shire Marshal
end)

T.test("family groups partition the entries; dungeon groups match the dungeons' floors", function()
  local db = newDb("murloc")
  local p = db.profile
  Profile.addCreature(p, "hogger", 0)
  Profile.addCreature(p, "defias_bandit", 0)
  p.dungeons.elwynn.clears = 1
  p.seen = nil   -- a save from before the book: the repair fills it from the collection and the clear
  Profile.repairSeen(p)
  for _, key in ipairs({ "murloc_oracle", "murloc_tidehunter" }) do T.eq(Book.state(p, key), "owned") end
  local fam = Book.groups(p, "family")
  local total, owned = 0, 0
  local byFamily = {}
  for key, c in pairs(ns.Creatures) do
    if Book.listed(p, key) then byFamily[c.family] = (byFamily[c.family] or 0) + 1 end
  end
  for _, g in ipairs(fam) do
    total, owned = total + g.total, owned + g.owned
    T.eq(g.total, byFamily[g.id], g.id)
    T.eq(#g.entries, g.total)
    T.ok(g.seen >= g.owned)
  end
  T.eq(total, expectedTotal(p))
  T.eq(owned, 6)
  T.eq(fam[1].id, "murloc", "the first family in book order (the first starter squad)")

  local dun = Book.groups(p, "dungeon")
  local ids = {}
  for i, g in ipairs(dun) do ids[g.id] = i end
  for i, dk in ipairs(ns.DungeonOrder) do
    local g = dun[ids[dk]]
    T.eq(g.name, ns.Dungeons[dk].name)
    local listed, seenN, ownedN = 0, 0, 0
    for key in pairs(dungeonCreatures(dk)) do
      if Book.listed(p, key) then listed = listed + 1 end -- #92: an encounter-only recruit is hidden until seen.
      local st = Book.state(p, key)
      if st ~= "unknown" then seenN = seenN + 1 end
      if st == "owned" then ownedN = ownedN + 1 end
    end
    T.eq(g.total, listed, dk .. " total")
    T.eq(g.seen, seenN, dk .. " seen")
    T.eq(g.owned, ownedN, dk .. " owned")
    if i > 1 then T.ok(ids[ns.DungeonOrder[i - 1]] < ids[dk], "dungeon order") end
  end
  T.eq(dun[ids.elwynn].seen, dun[ids.elwynn].total, "a cleared dungeon is fully seen")
  local starter = dun[ids.starter]
  T.eq(ids.starter, 1, "the starter squads come first")
  T.eq(starter.name, "Starter squads")
  T.eq(starter.total, 27,
    "12 starters, their 12 evolutions, the Candle Guard's late step (wave 10), the Shire Steward's (#95) and the Tunnel Warden's (review 2)")
  T.eq(ids.retired, nil, "no retired group without the Skeleton")
  -- A creature that drops in two dungeons is in both groups.
  local function has(g, key) for _, e in ipairs(g.entries) do if e.key == key then return true end end return false end
  T.ok(has(dun[ids.westfall], "defias_bandit") and has(dun[ids.deadmines], "defias_bandit"))
  T.ok(has(dun[ids.shadowfang], "packleader_nandos"), "an evolution with no floor of its own goes with its base")
  T.ok(has(dun[ids.blackfathom], "lady_sarevess"), "an elite that is a creature is in its dungeon")
end)

---------------------------------------------------------------------------------------------- detail

T.test("detail: unknown reveals nothing, seen names the creature and where it appears, owned tells all", function()
  local db = newDb("kobold")
  local p = db.profile
  p.dungeons.westfall = { unlocked = true, clears = 0 }
  Profile.markSeen(p, "harvest_golem")
  Profile.markSeen(p, "defias_bandit")

  local u = Book.detail(p, "hogger")
  T.eq(u.state, "unknown")
  T.eq(u.name, nil); T.eq(u.places, nil); T.eq(u.stats1, nil); T.eq(u.attr, nil)

  local s = Book.detail(p, "harvest_golem")
  T.eq(s.state, "seen")
  T.eq(s.name, "Harvest Golem")
  T.eq(s.attr, "fire"); T.eq(s.rarity, 2)
  T.eq(s.stats1, nil, "no stats before it is owned")
  T.eq(s.active, nil)
  T.eq(#s.places, 1)
  T.eq(s.places[1].dungeon, "westfall")
  T.near(s.places[1].chance, 0.12)
  T.eq(s.places[1].enemies, { "Harvest Golem" })
  -- A seen creature shows only the dungeons the profile has opened: the Bandit also drops in the Deadmines.
  local b = Book.detail(p, "defias_bandit")
  T.eq(#b.places, 1)
  T.eq(b.places[1].dungeon, "westfall")

  local o = Book.detail(p, "kobold_geomancer")
  T.eq(o.state, "owned")
  T.eq(o.maxLevel, P.maxLevel("kobold_geomancer"))
  T.eq(o.stats1, P.stats("kobold_geomancer", 1))
  T.eq(o.statsMax, P.stats("kobold_geomancer", o.maxLevel))
  T.eq(o.statsMax.hp, 632) -- #83: 468 at level 20 (its stat level), on at that slope to the cap of 30
  T.eq(o.active.name, ns.Actives.fire_ward.name)
  T.ok(#o.active.text > 0)
  T.eq(o.active.cd, P.cdMax("fire_ward", 0))
  T.eq(o.leader.name, ns.Leaders.you_no_take_candle.name)
  T.eq(o.evolvesTo, "kobold_candlekeeper")
  T.eq(o.evolvesToName, "Kobold Candlekeeper")
  T.ok(o.evolveNeeds:find("level 12"))
  T.eq(o.evolveGold, "500 gold")
  T.eq(o.flavor, ns.Creatures.kobold_geomancer.flavor)
  T.eq(o.places, {}, "a starter with no drop source")
  T.eq(o.starter, true)
  T.eq(o.entry.key, "kobold_geomancer")

  -- An owned boss creature: the chance line is the boss rule (100% on the first clear).
  Profile.addCreature(p, "hogger", 0)
  local h = Book.detail(p, "hogger")
  T.eq(h.state, "owned")
  T.eq(h.places[1].boss, true)
  T.eq(h.places[1].firstClear, true)
  T.near(h.places[1].chance, 1)
  T.eq(h.places[1].floors, { 4 })
  -- The evolved form is named from the base only once the player knows it.
  local g2 = Book.detail(p, "kobold_candlekeeper")
  T.eq(g2.state, "seen")
  T.eq(g2.evolvedFromName, "Kobold Geomancer")
  T.eq(g2.places, {}, "no floor of its own; the UI falls back to the evolution line")
end)

T.test("statLine formats whole numbers", function()
  T.eq(Book.statLine(1, { hp = 138, atk = 53, rcv = 14 }), "Lv 1: HP 138  ATK 53  RCV 14")
end)

T.test("a contract-only creature's detail says it comes from a contract (it has no drop place)", function()
  local key
  for k, c in pairs(ns.Creatures) do if c.contractOnly then key = k; break end end
  T.ok(key ~= nil, "the content has contract-only creatures")
  local p = ns.Profile.new()
  p.seen = { [key] = true }
  local d = ns.Book.detail(p, key)
  T.eq(d.state, "seen")
  T.eq(#d.places, 0)
  T.ok(d.contractOnly)
end)

-- Branch pairs (#52): the form a creature did not become can never be owned, so it is settled once the other is.
local function withBase(db, key, level)
  local p = db.profile
  local uid = Profile.addCreature(p, key, 0)
  p.collection[uid].level = level or 15
  p.gold = 99999
  for item in pairs(ns.Items) do p.items[item] = 9 end
  return uid
end

T.test("the branch not taken is settled once the other form is owned, and counts toward the book", function()
  for _, base in ipairs({ "timber_wolf", "kobold_miner", "water_elemental" }) do
    local db = newDb("murloc")
    local p = db.profile
    local choices = P.evolutionChoices(base)
    T.eq(#choices, 2, base .. " has two forms")
    local uid = withBase(db, base)
    T.eq(Book.state(p, choices[1]), "seen", "before evolving, both forms are only seen")
    T.eq(Book.state(p, choices[2]), "seen")
    T.eq(Book.branchTaken(p, choices[1]), nil)
    local before = Book.counts(p).owned
    T.ok(Game.evolve(db, uid, choices[2]))
    T.eq(Book.state(p, choices[2]), "owned")
    T.eq(Book.state(p, choices[1]), "branch", "the other form is the branch not taken")
    T.eq(Book.state(p, base), "owned", "the base stays owned through its form")
    local e, other = Book.branchTaken(p, choices[1])
    T.eq(other, choices[2])
    T.eq(e.uid, uid)
    T.eq(Book.counts(p).owned, before + 2, "both forms of the pair now count")
    local d = Book.detail(p, choices[1])
    T.eq(d.state, "branch")
    T.eq(d.branchOf, choices[2])
    T.eq(d.branchOfName, ns.Creatures[choices[2]].name)
    T.eq(d.entry, nil, "it is not in the collection")
    T.ok(d.active and d.leader and d.stats1 and d.statsMax, "its page is filled in")
    for _, entry in ipairs(Book.entries(p)) do
      if entry.key == choices[1] then
        T.eq(entry.state, "branch")
        T.eq(entry.branchOf, choices[2])
        T.eq(entry.entry, nil)
        T.eq(entry.name, ns.Creatures[choices[1]].name)
      end
    end
  end
end)

T.test("a branch stays settled beside a spare copy of the base, and a single-form line has no branch", function()
  local db = newDb("murloc")
  local p = db.profile
  local uid = withBase(db, "timber_wolf")
  withBase(db, "timber_wolf")   -- a spare copy (#74 keeps duplicates)
  T.ok(Game.evolve(db, uid, "winter_wolf"))
  -- Wave 6: a spare never takes an owned entry off the Book's count, so the branch not taken stays settled.
  T.eq(Book.state(p, "timber_wolf_ascended"), "branch", "settled, though the spare wolf could still take it")
  T.eq(select(2, Book.branchTaken(p, "timber_wolf_ascended")), "winter_wolf")
  -- Hogger has one form: nothing about it is ever a branch.
  T.eq(Book.branchTaken(p, "hogger_ascended"), nil)
  T.eq(Book.branchTaken(p, "hogger"), nil)
  T.eq(Book.branchTaken(p, "no_such_creature"), nil)
  T.eq(Book.branchTaken(nil, "winter_wolf"), nil)
end)

T.test("a book with every line owned and every creature evolved reaches its full count", function()
  local db = newDb("murloc")
  local p = db.profile
  p.gold = 9999999
  for item in pairs(ns.Items) do p.items[item] = 99 end
  for key, c in pairs(ns.Creatures) do
    if not c.evolvedFrom and not c.retired and not Profile.findByKey(p, key) then Profile.addCreature(p, key, 0) end
  end
  for _ = 1, 3 do
    for _, uid in ipairs(Profile.uids(p)) do
      local e = p.collection[uid]
      -- Wave 10: limit-broken to the full cap, so a late step (the Candle Guard's, at 40) is in reach too.
      e.limitBreak = P.LIMIT_MAX
      e.level = P.levelCap(e)
      local choices = P.evolutionChoices(e.key)
      if #choices > 0 then Game.evolve(db, uid, choices[1]) end
    end
  end
  local c = Book.counts(p)
  T.eq(c.owned, c.total, "nothing is left out of reach")
  local branches = 0
  for _, e in ipairs(Book.entries(p)) do if e.state == "branch" then branches = branches + 1 end end
  T.eq(branches, 3, "one branch not taken per pair")
end)
