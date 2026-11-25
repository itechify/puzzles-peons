local T, ns = ...
-- Revision 9: the chain of dungeons these checks were written for. The score-ranked Proving Grounds has no
-- boss, Heroic or full medal set; tests/ranked_test.lua checks it.
local function chainOrder()
  local out = {}
  for _, k in ipairs(ns.DungeonOrder) do if not ns.Dungeons[k].ranked then out[#out + 1] = k end end
  return out
end
-- Revision 2: recruitment contracts, camp XP, catch-up training, evolution at level 12, medals,
-- the v2 -> v3 save migration, and rewards granted exactly once with all of them.
local Game, Board, Util, Save, P = ns.Game, ns.Board, ns.Util, ns.Save, ns.Progression

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path -- lines up Fire, Frost and Holy

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }
    db.profile.dungeons[k].unlocked = true
  end
  return db
end

local function unlockContracts(db)
  db.profile.dungeons.westfall.clears = math.max(1, db.profile.dungeons.westfall.clears or 0)
end

local function ofType(events, t)
  local out = {}
  for _, e in ipairs(events) do if e.type == t then out[#out + 1] = e end end
  return out
end

-- Makes the next move kill the current floor (one living enemy at 1 HP, a 3-combo board).
local function winFloor(db)
  local run = db.run
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first then
        e.hp, e.def, e.status, first = 1, 0, {}, false
        e.recruit = nil
      else
        e.dead, e.hp = true, 0
      end
    end
  end
  run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

-- Wins a whole run. opts.turn sets run.turn before the last move (to miss or make Swift);
-- opts.before(db) runs right after startRun. Returns rewards, all events.
local function winRun(db, dungeon, seed, opts)
  opts = opts or {}
  Game.startRun(db, dungeon, seed or 5)
  if opts.before then opts.before(db) end
  local all = {}
  while db.run do
    if db.run.floor == db.run.floors and opts.turn then db.run.turn = opts.turn end
    for _, ev in ipairs(winFloor(db)) do all[#all + 1] = ev end
  end
  return db.lastResult, all
end

local function medalIds(rewards)
  local out = {}
  for _, m in ipairs(rewards.medals or {}) do out[#out + 1] = m.id end
  return out
end

local function swiftN(d) return ns.Dungeons[d].medals.swift.turns end

------------------------------------------------------------------------ content

T.test("medal data: every dungeon has cleared, swift and restricted with gold and a known rule", function()
  T.eq(ns.MedalOrder, { "cleared", "swift", "restricted" })
  for _, d in ipairs(chainOrder()) do
    local m = ns.Dungeons[d].medals
    T.ok(m and m.cleared and m.swift and m.restricted, d)
    for _, id in ipairs(ns.MedalOrder) do T.ok((m[id].gold or 0) > 0, d .. " " .. id .. " gold") end
    T.ok(m.swift.turns >= #ns.Dungeons[d].floors, d .. " swift N: at least one move per floor")
    T.ok(P.RESTRICTIONS[m.restricted.rule], d .. " rule")
    T.ok(type(m.restricted.text) == "string" and #m.restricted.text > 0, d .. " rule text")
  end
  T.eq(ns.Dungeons.elwynn.medals.restricted.rule, "noFire")
  T.eq(ns.Dungeons.westfall.medals.restricted.rule, "oneFamily")
  T.eq(ns.Dungeons.deadmines.medals.restricted.rule, "noHealers")
end)

T.test("Elemental Fury and Mine Gems (Revision 2 tuning)", function()
  local fury = ns.Leaders.elemental_fury.effects[1]
  T.eq({ fury.base, fury.atk }, { 1.5, 3.5 })
  local run = { board = Board.fromRows({ "FDLDII", "IFFDIF", "HIIFFI", "INLFLL", "FFLHNI" }), team = {}, enemies = {},
    status = {} }
  run.board.cells[2] = "blight"
  run.board.cells[4] = "blight"
  run.team[1] = { key = "kobold_miner", active = "mine_gems", cd = 0, cdMax = 5, bound = 0, atk = 10 }
  local fireBefore = Board.counts(run.board).fire or 0
  local effects = ns.Skills.useActive(run, 1, ns.RNG.new(3))
  T.eq(effects[1].kind, "convert")
  T.eq(effects[1].changed, { 2, 4 })
  T.eq(effects[2].kind, "spawn")
  T.eq(#effects[2].changed, 3)
  T.eq(Board.counts(run.board).fire, fireBefore + 5)
  T.eq(Board.counts(run.board).blight, nil)
end)

------------------------------------------------------------------------ contracts

T.test("contracts unlock with the first Westfall clear", function()
  local db = newDb("murloc")
  T.eq(Game.contractsUnlocked(db), false)
  T.eq({ Game.setContract(db, "timber_wolf") }, { false, "locked" })
  winRun(db, "elwynn", 3)
  T.eq(Game.contractsUnlocked(db), false, "an Elwynn clear is not enough")
  local rw = winRun(db, "westfall", 4)
  T.eq(rw.result, "victory")
  T.eq(rw.contract, nil, "no contract yet, so no progress")
  T.eq(Game.contractsUnlocked(db), true)
  T.ok(Game.setContract(db, "timber_wolf"))
end)

T.test("contract options: every non-evolved creature, starter-only ones included, sorted", function()
  local db = newDb("murloc")
  local opts = Game.contractOptions(db)
  local byKey = {}
  for i, o in ipairs(opts) do
    byKey[o.key] = o
    if i > 1 then
      local a = opts[i - 1]
      T.ok(a.rarity < o.rarity or (a.rarity == o.rarity and a.name <= o.name), "sorted at " .. o.key)
    end
  end
  T.ok(byKey.orc_peon and byKey.kobold_geomancer and byKey.gnome_tinker, "other squads' starter-only creatures")
  T.eq(byKey.murloc_tidecaller, nil, "evolved forms are not offered")
  T.eq(byKey.skeleton, nil, "retired creatures are not offered")
  T.eq(byKey.murloc_tidehunter.owned, true)
  T.eq(byKey.timber_wolf.owned, false)
  T.eq(byKey.hogger.need, 5)
  T.eq(byKey.edwin_vancleef.need, 5)
  T.eq(byKey.timber_wolf.need, 3)
  T.eq(byKey.orc_peon.need, 3)
  T.eq(byKey.timber_wolf.skillCap, P.skillCap("timber_wolf"))
  local n = 0
  -- #73: a holiday event's limited recruit comes only with its event.
  for k, c in pairs(ns.Creatures) do if not c.evolvedFrom and not c.retired and not c.limited then n = n + 1 end end
  T.eq(#opts, n)
end)

T.test("setContract: set, re-pick keeps progress, switch resets, bad keys refused", function()
  local db = newDb("murloc")
  unlockContracts(db)
  local p = db.profile
  T.ok(Game.setContract(db, "orc_peon"))
  T.eq(p.contract, { key = "orc_peon", progress = 0, need = 3 })
  p.contract.progress = 2
  T.ok(Game.setContract(db, "orc_peon"))
  T.eq(p.contract.progress, 2, "picking the same target keeps its progress")
  T.ok(Game.setContract(db, "hogger"))
  T.eq(p.contract, { key = "hogger", progress = 0, need = 5 }, "switching starts over")
  T.eq({ Game.setContract(db, "murloc_tidecaller") }, { false, "notContractable" })
  T.eq({ Game.setContract(db, "skeleton") }, { false, "notContractable" })
  T.eq({ Game.setContract(db, "not_a_creature") }, { false, "unknown" })
  T.eq({ Game.setContract(db, nil) }, { false, "unknown" })
  T.eq(p.contract.key, "hogger", "a refused pick changes nothing")
  T.eq(ns.Describe.contractLine(p.contract), "Hogger: 0 / 5 victories")
  T.eq(ns.Describe.contractLine({ key = "orc_peon", progress = 2, need = 3 }), "Orc Peon: 2 / 3 victories")
  T.eq(ns.Describe.contractLine(nil), "")
end)

T.test("contract progress comes from victories only (+1 per new medal)", function()
  local db = newDb("kobold") -- Fire creatures: no Elwynn restricted medal
  unlockContracts(db)
  local p = db.profile
  Game.setContract(db, "hogger")
  -- defeat and abandon: nothing
  Game.startRun(db, "elwynn", 8)
  winFloor(db)
  Game.abandonRun(db)
  T.eq(db.lastResult.contract, nil)
  T.eq(p.contract.progress, 0)
  Game.startRun(db, "elwynn", 9)
  db.run.hp = 1
  local e = db.run.enemies[1]
  e.cd, e.intent = 1, ns.Combat.makeIntent(db.run, e, ns.RNG.new(1))
  e.intent.action, e.intent.amount, e.intent.hits = "attack", 999, 1
  db.run.board = Board.fromRows({ "FDLDIF", "DIFDIF", "LHNLHN", "FDLDIF", "DIFDIF" })
  local events = Game.submitMove(db, { 1, 2 })
  T.eq(db.lastResult.result, "defeat")
  T.eq(ofType(events, "defeat")[1].rewards.contract, nil)
  T.eq(p.contract.progress, 0)
  -- first victory: +1, +1 Cleared, +1 Swift (the kobolds hold Fire, so no Restricted)
  local rw = winRun(db, "elwynn", 10)
  T.eq(medalIds(rw), { "cleared", "swift" })
  T.eq(rw.contract, { key = "hogger", progress = 3, need = 5, gained = 3, completed = false })
  T.eq(p.contract.progress, 3)
  -- a slow repeat clear: +1 only
  rw = winRun(db, "elwynn", 11, { turn = swiftN("elwynn") + 5 })
  T.eq(medalIds(rw), {})
  T.eq(rw.contract.progress, 4)
  T.eq(rw.contract.gained, 1)
  -- the victory in any dungeon counts
  rw = winRun(db, "deadmines", 12, { turn = 99 })
  T.eq(rw.contract.completed, true)
end)

T.test("contract completion recruits through the normal recruit path and clears the contract", function()
  local db = newDb("murloc")
  unlockContracts(db)
  local p = db.profile
  -- a creature not owned yet: a new recruit
  Game.setContract(db, "orc_peon")
  p.contract.progress = 2
  local nextUid = p.nextUid
  local rw, events = winRun(db, "elwynn", 20, { turn = 99 })
  T.eq(rw.contract.completed, true)
  T.eq(rw.contract.progress, 3)
  T.eq(rw.contract.recruit, { uid = nextUid, key = "orc_peon", duplicate = false, skill = 0 })
  T.eq(p.collection[nextUid].key, "orc_peon")
  T.eq(p.collection[nextUid].acquired, rw.runId)
  T.eq(p.contract, nil, "the player picks the next target")
  local rec = ofType(events, "recruit")
  T.eq(#rec, 1)
  T.eq(rec[1].contract, true)
  T.eq(rec[1].key, "orc_peon")
  for _, r in ipairs(rw.recruits) do T.ok(r.key ~= "orc_peon", "not listed again among the drops") end
  -- 2/3 plus the victory and two new medals (+3) completed once; the overflow was dropped
  T.eq(rw.contract.gained, 3)
  -- an owned creature: a duplicate raises the skill level
  Game.setContract(db, "murloc_forager")
  p.contract.progress = 2
  rw = winRun(db, "elwynn", 21, { turn = 99 })
  T.eq(rw.contract.recruit.duplicate, true)
  T.eq(rw.contract.recruit.skill, 1)
  T.eq(p.collection[2].skill, 1)
  T.ok(rw.contract.recruit.cdFrom and rw.contract.recruit.cdTo)
  -- at the skill cap: gold
  p.collection[2].skill = P.skillCap("murloc_forager")
  Game.setContract(db, "murloc_forager")
  p.contract.progress = 2
  local gold = p.gold
  rw = winRun(db, "elwynn", 22, { turn = 99 })
  T.eq(rw.contract.recruit.gold, P.duplicateGold("murloc_forager"))
  T.eq(p.gold, gold + rw.gold + rw.contract.recruit.gold)
  -- an evolved form counts as the same line
  p.collection[1].key = "murloc_tidecaller"
  Game.setContract(db, "murloc_tidehunter")
  p.contract.progress = 2
  rw = winRun(db, "elwynn", 23, { turn = 99 })
  T.eq(rw.contract.recruit.uid, 1)
  T.eq(rw.contract.recruit.duplicate, true)
end)

T.test("a 3-star boss creature needs 5 victories", function()
  local db = newDb("kobold")
  unlockContracts(db)
  db.profile.medals.elwynn = { cleared = true, swift = true, restricted = true }
  Game.setContract(db, "edwin_vancleef")
  T.eq(db.profile.contract.need, 5)
  for k = 1, 4 do
    local rw = winRun(db, "elwynn", 30 + k)
    T.eq(rw.contract.progress, k)
    T.eq(rw.contract.completed, false)
  end
  local rw = winRun(db, "elwynn", 40)
  T.eq(rw.contract.completed, true)
  T.ok(ns.Profile.findByKey(db.profile, "edwin_vancleef"))
  T.eq(P.contractNeed("hogger"), 5)
  T.eq(P.contractNeed("rhahkzor"), 5)
  T.eq(P.contractNeed("kobold_miner"), 3)
end)

------------------------------------------------------------------------ medals

T.test("medals: each is awarded once, only when earned, and pays its gold", function()
  local db = newDb("murloc") -- no Fire: Elwynn's Restricted medal
  local p = db.profile
  local defs = ns.Dungeons.elwynn.medals
  -- a slow first clear: Cleared and Restricted, not Swift
  local gold = p.gold
  local rw = winRun(db, "elwynn", 50, { turn = swiftN("elwynn") })
  T.eq(rw.turns, swiftN("elwynn") + 1)
  T.eq(medalIds(rw), { "cleared", "restricted" })
  T.eq(rw.medals[1], { id = "cleared", name = "Cleared", gold = defs.cleared.gold, dungeon = "elwynn" })
  T.eq(p.gold, gold + rw.gold + defs.cleared.gold + defs.restricted.gold)
  T.eq(p.medals.elwynn, { cleared = true, restricted = true })
  -- exactly N turns earns Swift; the others are not paid again
  gold = p.gold
  rw = winRun(db, "elwynn", 51, { turn = swiftN("elwynn") - 1 })
  T.eq(rw.turns, swiftN("elwynn"))
  T.eq(medalIds(rw), { "swift" })
  T.eq(p.gold, gold + rw.gold + defs.swift.gold)
  -- nothing left to earn
  rw = winRun(db, "elwynn", 52)
  T.eq(medalIds(rw), {})
  -- defeat earns nothing
  local db2 = newDb("murloc")
  Game.startRun(db2, "elwynn", 53)
  Game.abandonRun(db2)
  T.eq(db2.lastResult.medals, {})
  T.eq(db2.profile.medals, {})
  -- the card view
  local list = Game.dungeonMedals(db, "elwynn")
  T.eq(#list, 4, "three medals plus Heroic (Revision 4)")
  T.eq(list[4].id, "heroic")
  T.eq(list[4].earned, false)
  table.remove(list, 4)
  T.eq(list[2].id, "swift")
  T.eq(list[2].desc, "Win in " .. ns.Util.fmtInt(swiftN("elwynn")) .. " turns or fewer")
  T.eq(list[3].desc, defs.restricted.text)
  T.eq(list[1].desc, "Win the dungeon")
  for _, m in ipairs(list) do T.eq(m.earned, true) end
  for _, m in ipairs(Game.dungeonMedals(db2, "westfall")) do T.eq(m.earned, false) end
  T.eq(Game.dungeonMedals(db, "moonglade"), {})
end)

T.test("restricted rules: sub-attribute Fire, empty slots, the helper counts", function()
  local R = P.RESTRICTIONS
  local function team(keys, helperIdx)
    local out = {}
    for i, k in ipairs(keys) do
      out[i] = ns.Run.member({ uid = i, key = k, level = 1, skill = 0 })
      if i == helperIdx then out[i].helper = true end
    end
    return out
  end
  -- noFire
  T.eq(R.noFire(team({ "murloc_tidehunter", "murloc_forager" })), true)
  T.eq(R.noFire(team({ "murloc_tidehunter", "kobold_laborer" })), false, "Holy/Fire: a Fire sub attribute")
  T.eq(R.noFire(team({ "murloc_tidehunter", "harvest_golem" })), false, "Fire/Nature")
  T.eq(R.noFire(team({ "murloc_tidehunter", "murloc_forager", "black_whelp" }, 3)), false, "a Fire helper")
  -- oneFamily
  T.eq(R.oneFamily(team({ "murloc_tidehunter", "murloc_oracle" })), true)
  T.eq(R.oneFamily(team({ "murloc_tidehunter", "murloc_oracle", "timber_wolf" }, 3)), false, "an off-family helper")
  T.eq(R.oneFamily(team({ "hogger", "riverpaw_brute", "riverpaw_mystic" }, 3)), true)
  T.eq(R.oneFamily({}), false)
  -- noHealers: heal / healPct actives only
  T.eq(R.noHealers(team({ "kobold_geomancer", "kobold_tunneler", "kobold_vermin", "kobold_laborer" })), true,
    "Haul makes Heal orbs but does not heal")
  T.eq(R.noHealers(team({ "murloc_tidehunter", "murloc_forager" })), false, "Forage heals")
  T.eq(R.noHealers(team({ "defias_bandit", "riverpaw_mystic" }, 2)), false, "a healing helper")
  -- through a real run: holes in the team are just absent, and the helper is a member
  local db = newDb("murloc")
  local p = db.profile
  p.teams[1] = { 1, nil, 3, nil, nil }
  local rw = winRun(db, "westfall", 60, { turn = 99 })
  T.eq(medalIds(rw), { "cleared", "restricted" }, "two Murlocs with empty slots are one family")
  local whelp = ns.Profile.addCreature(p, "black_whelp", 0)
  p.teams[1][5] = whelp
  local db2 = Util.deepCopy(db)
  db2.profile.medals = {}
  rw = winRun(db2, "elwynn", 61, { turn = 99 })
  T.eq(medalIds(rw), { "cleared" }, "the Fire helper breaks Elwynn's rule")
  -- Deadmines: no healers, judged from the run's snapshot even if the profile team changes mid-run
  local db3 = newDb("kobold")
  rw = winRun(db3, "deadmines", 62, { turn = 99, before = function(d)
    local mystic = ns.Profile.addCreature(d.profile, "riverpaw_mystic", 0)
    d.profile.teams[1][5] = mystic
  end })
  T.eq(medalIds(rw), { "cleared", "restricted" })
  local db4 = newDb("murloc")
  rw = winRun(db4, "deadmines", 63, { turn = 99 })
  T.eq(medalIds(rw), { "cleared" }, "Murloc Forager heals")
end)

------------------------------------------------------------------------ camp XP

T.test("camp XP: owned creatures off the run's team get 30% of the run's XP", function()
  local db = newDb("murloc")
  local p = db.profile
  local wolf = ns.Profile.addCreature(p, "timber_wolf", 0)
  local bear = ns.Profile.addCreature(p, "young_forest_bear", 0)
  local miner = ns.Profile.addCreature(p, "kobold_miner", 0)
  local future = ns.Profile.addCreature(p, "future_creature", 0)
  p.collection[miner].level = P.maxLevel("kobold_miner")
  p.collection[bear].xp = 25
  local rw = winRun(db, "elwynn", 70, { before = function(d)
    -- changing the profile team mid-run does not change who was on the run's team
    d.profile.teams[1][5] = wolf
    table.insert(d.run.earned.drops, "riverpaw_brute")
  end })
  local xp = rw.xp
  local camp = math.floor(xp * P.CAMP_SHARE)
  T.eq(rw.camp.xp, camp)
  T.eq(rw.camp.count, 2, "the wolf and the bear: not the maxed miner, not an unknown creature")
  -- team members got the full XP, the bench got the camp share
  local tide = p.collection[1]
  local teamCheck = { key = "murloc_tidehunter", level = 1, xp = 0 }
  P.addXp(teamCheck, xp)
  T.eq({ tide.level, tide.xp }, { teamCheck.level, teamCheck.xp })
  local w = { key = "timber_wolf", level = 1, xp = 0 }
  local wl = P.addXp(w, camp)
  T.eq({ p.collection[wolf].level, p.collection[wolf].xp }, { w.level, w.xp })
  local b = { key = "young_forest_bear", level = 1, xp = 25 }
  P.addXp(b, camp)
  T.eq({ p.collection[bear].level, p.collection[bear].xp }, { b.level, b.xp })
  T.eq(p.collection[miner].xp, 0)
  T.eq(p.collection[future].level, 1)
  T.eq(p.collection[future].xp, 0, "a newer build's creature is left untouched")
  -- the run's drop joined after camp XP: no share for it
  local brute = ns.Profile.findByKey(p, "riverpaw_brute")
  T.eq({ brute.level, brute.xp }, { 1, 0 })
  -- level-ups recorded (uid order), not as events
  T.ok(#wl > 0)
  T.eq(rw.camp.levelUps[1], { uid = wolf, key = "timber_wolf", from = 1, level = w.level })
  for _, lu in ipairs(rw.levelUps) do T.ok(lu.uid ~= wolf and lu.uid ~= bear, "camp level-ups are not team level-ups") end
  -- defeat: the same share of the (halved) XP the team got
  Game.startRun(db, "elwynn", 71)
  winFloor(db)
  local before = p.collection[bear].xp + 0
  local beforeLevel = p.collection[bear].level
  Game.abandonRun(db)
  local r2 = db.lastResult
  T.eq(r2.camp.xp, math.floor(r2.xp * P.CAMP_SHARE))
  T.ok(r2.camp.xp > 0)
  local b2 = { key = "young_forest_bear", level = beforeLevel, xp = before }
  P.addXp(b2, r2.camp.xp)
  T.eq({ p.collection[bear].level, p.collection[bear].xp }, { b2.level, b2.xp })
  -- no XP, no camp
  Game.startRun(db, "elwynn", 72)
  Game.abandonRun(db)
  T.eq(db.lastResult.camp, { xp = 0, count = 0, levelUps = {} })
end)

------------------------------------------------------------------------ training and evolution

T.test("catch-up training: a quarter of the price below the highest level - 2, and XP is kept", function()
  local db = newDb("peon")
  local p = db.profile
  p.gold = 100000
  p.collection[1].level = 10
  local low, edge = p.collection[2], p.collection[3]
  low.level, low.xp = 7, 100
  edge.level = 8
  -- Wave 8: half a gold per XP of the level on the early levels (xpToNext 7 = 420, 8 = 500), rounded to fives; catch-up
  -- a quarter of that.
  local CATCH, FULL7, FULL8 = 55, 210, 250
  T.eq({ P.trainCost(7, 10) }, { CATCH, true })
  T.eq({ P.trainCost(8, 10) }, { FULL8, false }, "level 8 is not below 10 - 2")
  T.eq({ P.trainCost(7) }, { FULL7, false }, "without a profile: the normal price")
  T.eq(P.highestLevel(p), 10)
  T.eq({ Game.trainCost(db, 2) }, { CATCH, true })
  T.eq({ Game.trainCost(db, 3) }, { FULL8, false })
  T.eq(Game.trainCost(db, 999), nil)
  local gold = p.gold
  local ok, ev = Game.train(db, 2)
  T.ok(ok)
  T.eq(p.gold, gold - CATCH)
  T.eq(ev[1].cost, CATCH)
  T.eq(ev[1].catchUp, true)
  T.eq(low.level, 8)
  T.eq(low.xp, 100, "XP toward the next level is kept")
  -- now at the edge: the normal price
  T.eq({ Game.trainCost(db, 2) }, { FULL8, false })
  ok, ev = Game.train(db, 2)
  T.eq(ev[1].catchUp, nil)
  T.eq(p.gold, gold - CATCH - FULL8)
  T.eq(low.xp, 100)
  -- earned XP still levels as before after training
  local lv = P.addXp(low, P.xpToNext(9) - 100)
  T.eq(lv, { 10 })
  T.eq(low.xp, 0)
  -- training into the cap clears XP (the cap rule)
  edge.level, edge.xp = P.maxLevel(edge.key) - 1, 40
  T.ok(Game.train(db, 3))
  T.eq(edge.xp, 0)
  T.eq(select(2, Game.train(db, 3)), "maxLevel")
  -- the highest level ignores creatures this build does not know
  local f = ns.Profile.addCreature(p, "future_creature", 0)
  p.collection[f].level = 40
  T.eq(P.highestLevel(p), P.maxLevel(edge.key))
end)

T.test("evolution at level 12 plus trophy and gold; keeps level, XP and skill", function()
  local db = newDb("murloc")
  local p = db.profile
  local e = p.collection[1]
  T.eq(P.evolveLevel("murloc_tidehunter"), 12)
  T.eq(P.evolveLevel("skeleton"), nil)
  e.level, e.xp, e.skill = 11, 200, 1
  p.items.foe_reaper_core = 1
  p.gold = 5000
  T.eq(select(2, Game.evolve(db, 1)), "notMaxLevel")
  e.level = 12
  local ok, ev = Game.evolve(db, 1)
  T.ok(ok)
  T.eq(ev[1], { type = "evolve", uid = 1, from = "murloc_tidehunter", key = "murloc_tidecaller" })
  T.eq({ e.key, e.level, e.xp, e.skill }, { "murloc_tidecaller", 12, 200, 1 })
  T.eq(p.items.foe_reaper_core, 0)
  T.eq(p.gold, 5000 - ns.Creatures.murloc_tidehunter.evolveGold)
end)

------------------------------------------------------------------------ save v2 -> v3

-- A db as the v2 build saved it, mid-run (floor 2 of Elwynn): no contract, no medals.
local function v2Db()
  local db = newDb("murloc")
  local p = db.profile
  p.gold = 444
  p.dungeons.elwynn.clears = 2
  p.dungeons.westfall.clears = 1
  local wolf = ns.Profile.addCreature(p, "timber_wolf", "r1")
  Game.startRun(db, "elwynn", 90)
  winFloor(db)
  db.version = 2
  p.contract, p.medals = nil, nil
  return Util.deepCopy(db), wolf
end

T.test("v2 -> v3: a v2 save mid-run keeps everything, gains contract and medal fields, plays on", function()
  local db, wolf = v2Db()
  local run = Util.deepCopy(db.run)
  local profileBefore = Util.deepCopy(db.profile)
  Game.init(db)
  T.eq(db.version, Save.CURRENT)
  T.ok(Save.CURRENT >= 3)
  T.eq(db.run, run, "the run is untouched")
  T.eq(db.profile.medals, {})
  T.eq(db.profile.contract, nil)
  T.eq(db.profile.gold, 444, "no medal gold is granted outside a run's commit")
  for k, v in pairs(profileBefore) do
    if k ~= "medals" and k ~= "contract" and k ~= "items" and k ~= "tutorial" and k ~= "adventurerRank" then T.eq(db.profile[k], v, "profile." .. k) end
  end
  -- Wave 8: the v13 welcome (one Rested run) and the away page's caps marker; the rest of both is as it was.
  local tutorial = Util.deepCopy(profileBefore.tutorial); tutorial.news_caps = true
  T.eq(db.profile.tutorial, tutorial, "profile.tutorial")
  T.eq(db.profile.adventurerRank.rest, math.min(3 * 8 * 3600, (profileBefore.adventurerRank.rest or 0) + 8 * 3600), "one Rested run")
  -- #80: the veteran Feat grant pays materials of the leader's colour (two Feats, three each; it was an Idol each).
  T.eq(db.profile.items, { [ns.Progression.leaderMaterial(db.profile)] = 2 * ns.Feats.MATERIALS }, "the veteran Feat grant")
  -- contracts are open (Westfall was cleared), and the migrated run finishes with all of Revision 2
  T.eq(Game.contractsUnlocked(db), true)
  T.ok(Game.setContract(db, "kobold_miner"))
  while db.run do winFloor(db) end
  local rw = db.lastResult
  T.eq(rw.result, "victory")
  T.eq(medalIds(rw), { "cleared", "swift", "restricted" }, "a dungeon cleared before v3 earns Cleared on its next win")
  T.eq(rw.contract.completed, true, "1 victory + 3 medals")
  T.ok(ns.Profile.findByKey(db.profile, "kobold_miner"))
  T.eq(rw.camp.count, 1)
  T.ok(db.profile.collection[wolf].xp > 0 or db.profile.collection[wolf].level > 1)
  -- migrating again is a no-op
  local once = Util.deepCopy(Game.init(db))
  T.eq(Game.init(db), once)
end)

T.test("v2 -> v3 repairs junk contract and medal fields", function()
  local db = v2Db()
  db.run = nil
  db.profile.contract = "hogger"
  db.profile.medals = { elwynn = { cleared = true, swift = "yes" }, [3] = { cleared = true }, westfall = 7 }
  Game.init(db)
  T.eq(db.profile.contract, nil)
  T.eq(db.profile.medals, { elwynn = { cleared = true } })
  -- a v3 contract with odd numbers is repaired in place; an unknown (newer) creature is kept but inert
  db.profile.contract = { key = "orc_peon", progress = "2", need = 0 }
  Game.init(db)
  T.eq(db.profile.contract, { key = "orc_peon", progress = 2, need = 3 })
  db.profile.contract = { key = "future_creature", progress = 1, need = 3 }
  Game.init(db)
  T.eq(db.profile.contract.key, "future_creature")
  local rw = winRun(db, "elwynn", 95)
  T.eq(rw.contract, nil)
  T.eq(db.profile.contract.progress, 1)
end)

------------------------------------------------------------------------ exactly once

T.test("rewards with contract, medals and camp XP are granted exactly once, across reloads", function()
  local db = newDb("murloc")
  unlockContracts(db)
  local p = db.profile
  local wolf = ns.Profile.addCreature(p, "timber_wolf", 0)
  Game.setContract(db, "orc_peon")
  Game.startRun(db, "elwynn", 99)
  for _ = 1, db.run.floors - 1 do winFloor(db) end
  local stale = Util.deepCopy(db)         -- saved before the final move
  local staleRun = Util.deepCopy(db.run)
  winFloor(db)
  local rw = db.lastResult
  T.eq(rw.result, "victory")
  T.eq(#rw.medals, 3)
  T.eq(rw.contract.completed, true)
  T.eq(rw.camp.count, 1)
  local snapshot = Util.deepCopy(db.profile)
  -- the commit cannot run twice for the same run id
  db.run = Util.deepCopy(staleRun)
  T.eq(Game._finishRun(db, "victory", {}), nil)
  T.eq(db.run, nil)
  T.eq(db.profile, snapshot)
  -- a stale saved run whose id was already claimed is dropped on load, granting nothing
  stale.profile = Util.deepCopy(snapshot)
  Game.init(stale)
  T.eq(stale.run, nil)
  T.eq(stale.profile, snapshot)
  -- a SavedVariables round trip, then init again
  local reloaded = Game.init(Util.deepCopy(db))
  T.eq(reloaded.profile, snapshot)
  T.eq(reloaded.lastResult.contract.completed, true)
  T.eq(reloaded.profile.medals.elwynn, { cleared = true, swift = true, restricted = true })
  T.eq(reloaded.profile.collection[wolf], snapshot.collection[wolf])
end)
