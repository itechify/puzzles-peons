local T, ns = ...
-- Awakening unlocks (#54, Core/Awoken.lua): the count, what the run snapshot reads, repair, evolution, the feed
-- commit, duplicates, the drop and its own stream, the shop row, guild helpers and old saves.
local Game, Awoken, Profile, Run, Helpers, Draws, Economy, Shop, Util =
  ns.Game, ns.Awoken, ns.Profile, ns.Run, ns.Helpers, ns.Draws, ns.Economy, ns.Shop, ns.Util

local NOW = 1795017600
local IDOL = "idol_of_awakening"

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function leader(db) return db.profile.collection[db.profile.teams[1][1]] end

-- Leaves one enemy at 1 HP and plays the tutorial's scripted move, which always makes combos (game_test's helper).
local function winFloor(db)
  local first = true
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then
      if first then e.hp, e.def, e.status, e.recruit, first = 1, 0, {}, nil, false
      else e.dead, e.hp = true, 0 end
    end
  end
  db.run.board = ns.Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
  return Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path)
end

local function winRun(db, dungeon, seed)
  assert(Game.startRun(db, dungeon, seed or 5))
  local guard = 0
  while db.run and guard < 20 do winFloor(db); guard = guard + 1 end
  return db.lastResult
end

------------------------------------------------------------------------ content

T.test("every evolved form has at least as many awakenings as the form it comes from", function()
  local checked = 0
  for key, c in pairs(ns.Creatures) do
    local forms = {}
    if c.evolvesTo then forms[#forms + 1] = c.evolvesTo end
    for _, k in ipairs(c.evolutionChoices or {}) do forms[#forms + 1] = k end
    for _, to in ipairs(forms) do
      local n, m = #(c.awakenings or {}), #(ns.Creatures[to].awakenings or {})
      T.ok(m >= n, key .. " (" .. n .. ") evolves into " .. to .. " (" .. m .. ")")
      checked = checked + 1
    end
  end
  T.ok(checked >= 40, "evolutions checked: " .. checked)
end)

T.test("the Idol of Awakening is an item of its own kind with a verified icon", function()
  local it = ns.Items[IDOL]
  T.eq(it.kind, "awakening")
  T.eq(it.icon:lower(), ns.AssetIds.icons.hydraFigurine:lower())
  T.eq(Awoken.ITEM, IDOL)
end)

------------------------------------------------------------------------ the count

T.test("a new creature starts locked; nil means every awakening is unlocked", function()
  local db = newDb("murloc")
  local e = leader(db)
  T.eq(e.awoken, 0)
  local p = db.profile
  local uid = Profile.addCreature(p, "water_elemental", 0)
  T.eq(p.collection[uid].awoken, 0)
  T.eq(Awoken.count(e), 0)
  T.eq(Awoken.list(e), nil)
  T.eq(Awoken.nextKey(e), ns.Creatures[e.key].awakenings[1])
  e.awoken = 2
  T.eq(Awoken.list(e), { ns.Creatures[e.key].awakenings[1], ns.Creatures[e.key].awakenings[2] })
  e.awoken = nil
  T.eq(Awoken.count(e), #ns.Creatures[e.key].awakenings)
  T.eq(Awoken.full(e), true)
  T.eq(Awoken.list(e), ns.Creatures[e.key].awakenings)
  T.eq(Awoken.nextKey(e), nil)
end)

T.test("shownStats and the run snapshot use only the unlocked awakenings", function()
  local db = newDb("murloc")
  local e = leader(db) -- Tidehunter: Enhanced Frost, Extend Time, HP+
  e.level = 10
  local base = ns.Progression.stats(e.key, 10, e)
  local s0 = Run.shownStats(e)
  T.eq({ s0.hp, s0.atk, s0.rcv }, { base.hp, base.atk, base.rcv })
  T.eq(s0.awakenings, nil)
  e.awoken = 3
  local s3 = Run.shownStats(e)
  T.ok(s3.hp > base.hp, "HP+ counts once unlocked")
  e.awoken = nil
  local sFull = Run.shownStats(e)
  T.eq({ s3.hp, s3.atk, s3.rcv }, { sFull.hp, sFull.atk, sFull.rcv })
  e.awoken = 1
  local m = Run.member(e)
  T.eq(m.awakenings, { "enhanced_frost" })
  T.eq(m.awoken, 1)
  -- Team totals count only unlocked copies.
  T.eq(ns.Awaken.teamCounts({ m }), { enhanced_frost = 1 })
end)

T.test("repair clamps the count, keeps nil, and keeps an unknown creature's count", function()
  local db = newDb("murloc")
  local p = db.profile
  local e = leader(db)
  e.awoken = 99
  Profile.repair(p)
  T.eq(e.awoken, 3)
  e.awoken = -4
  Profile.repair(p)
  T.eq(e.awoken, 0)
  e.awoken = "2.7"
  Profile.repair(p)
  T.eq(e.awoken, 2)
  e.awoken = "junk"
  Profile.repair(p)
  T.eq(e.awoken, nil)
  e.awoken = 0 / 0
  Profile.repair(p)
  T.eq(e.awoken, nil)
  local future = { key = "future_creature", level = 3, awoken = 7 }
  p.collection[500] = future
  Profile.repair(p)
  T.eq(future.awoken, 7)
end)

T.test("evolving keeps the count, capped at the new form's list", function()
  local db = newDb("murloc")
  local p = db.profile
  local e = leader(db)
  e.level, e.awoken = 12, 2
  p.items.foe_reaper_core = 1
  p.gold = 100000
  T.ok(Game.evolve(db, e.uid))
  T.eq(e.key, "murloc_tidecaller")
  T.eq(e.awoken, 2)
  -- The evolved form's list does not start with the base form's: the count reads the new list.
  T.eq(Awoken.list(e), { ns.Creatures.murloc_tidecaller.awakenings[1], ns.Creatures.murloc_tidecaller.awakenings[2] })
  e.awoken = nil
  local tw = Profile.addCreature(p, "timber_wolf", 0)
  local w = p.collection[tw]
  w.awoken = 50
  Awoken.repair(w)
  T.eq(w.awoken, #ns.Creatures.timber_wolf.awakenings)
end)

------------------------------------------------------------------------ feeding an idol

T.test("feeding an idol unlocks the next awakening for no gold, and is refused in a run, at max and without one", function()
  local db = newDb("murloc")
  local p = db.profile
  local e = leader(db)
  T.eq({ Game.awaken(db, e.uid) }, { false, "noItem" })
  T.eq({ Game.awaken(db, 999) }, { false, "unknown" })
  p.items[IDOL] = 2
  local gold = p.gold
  local ok, ev = Game.awaken(db, e.uid)
  T.ok(ok)
  T.eq(ev, { { type = "awaken", uid = e.uid, key = e.key, from = 0, to = 1, awakening = "enhanced_frost", held = 1 } })
  T.eq(e.awoken, 1)
  T.eq(p.gold, gold)
  T.eq(p.items[IDOL], 1)
  ok, ev = Game.awaken(db, e.uid)
  T.eq(ev[1].awakening, "extend_time")
  T.eq(p.items[IDOL], nil)
  -- During a run nothing changes.
  p.items[IDOL] = 5
  assert(Game.startRun(db, "elwynn", 4))
  T.eq({ Game.awaken(db, e.uid) }, { false, "inRun" })
  T.eq(e.awoken, 2)
  T.eq(p.items[IDOL], 5)
  db.run = nil
  T.ok(Game.awaken(db, e.uid))
  T.eq({ Game.awaken(db, e.uid) }, { false, "awokenMax" })
  T.eq(p.items[IDOL], 4)
  e.awoken = nil
  T.eq({ Game.awaken(db, e.uid) }, { false, "awokenMax" })
end)

T.test("a run in progress keeps its snapshot when the entry changes", function()
  local db = newDb("murloc")
  local e = leader(db)
  e.awoken = 1
  assert(Game.startRun(db, "elwynn", 4))
  T.eq(db.run.team[1].awakenings, { "enhanced_frost" })
  e.awoken = 3
  T.ok(Run.validate(db.run))
  T.eq(db.run.team[1].awakenings, { "enhanced_frost" })
  T.eq(db.run.team[1].awoken, 1)
  db.run.team[1].awoken = "x"
  T.ok(Run.validate(db.run))
  T.eq(db.run.team[1].awoken, nil)
end)

------------------------------------------------------------------------ duplicates

T.test("a duplicate unlocks the next awakening and still raises the skill, or pays gold at max skill", function()
  local db = newDb("murloc")
  local p = db.profile
  local forager = Profile.findByKey(p, "murloc_forager")
  local r = Profile.recruit(p, "murloc_forager", "r1")
  T.eq(r.duplicate, true)
  T.eq({ r.awokenFrom, r.awokenTo, r.awakening }, { 0, 1, ns.Creatures.murloc_forager.awakenings[1] })
  T.eq(r.skill, 1)
  T.eq(forager.awoken, 1)
  forager.skill = ns.Progression.skillCap(forager.key)
  local gold = p.gold
  r = Profile.recruit(p, "murloc_forager", "r2")
  T.ok(r.gold and r.gold > 0)
  T.eq(p.gold, gold + r.gold)
  T.eq(r.awokenTo, 2)
  -- Everything unlocked: no unlock fields, the rest as before.
  forager.awoken = nil
  r = Profile.recruit(p, "murloc_forager", "r3")
  T.eq(r.awokenFrom, nil)
  T.eq(r.awokenTo, nil)
  -- A new creature is not a duplicate: it joins locked.
  r = Profile.recruit(p, "timber_wolf", "r4")
  T.eq(r.duplicate, false)
  T.eq(p.collection[r.uid].awoken, 0)
  -- A duplicate of a base form unlocks its evolved form's next awakening (the line's owned entry).
  local tide = Profile.findByKey(p, "murloc_tidehunter")
  tide.key, tide.awoken = "murloc_tidecaller", 3
  r = Profile.recruit(p, "murloc_tidehunter", "r5")
  T.eq({ r.uid, r.awokenFrom, r.awokenTo, r.awakening }, { tide.uid, 3, 4, ns.Creatures.murloc_tidecaller.awakenings[4] })
end)

T.test("a Candle draw duplicate reports the unlock on its recruit event", function()
  local db = newDb("murloc")
  Economy.grant(db, "gift", "test", 1000, NOW) -- #106: draws prefer unowned creatures, so duplicates come later
  local found
  for i = 1, 200 do
    local ok, events = Draws.draw(db, NOW, 100 + i)
    T.ok(ok)
    for _, ev in ipairs(events) do
      if ev.type == "recruit" and ev.duplicate and ev.awokenTo then found = ev end
    end
    if found then break end
  end
  T.ok(found, "some draw was a duplicate with something to unlock")
  T.eq(found.awokenTo, found.awokenFrom + 1)
  T.ok(ns.Awakenings[found.awakening], found.awakening)
  T.ok(ns.Describe.recruitAwaken(found, 3):find("^Unlocked "), ns.Describe.recruitAwaken(found, 3))
end)

------------------------------------------------------------------------ the drop

T.test("idols drop on any victory, one roll a run on its last floor (#80), first clears included, and are paid on the win", function()
  local saved = Awoken.CHANCE
  Awoken.CHANCE = 1
  local db = newDb("murloc")
  T.awakenAll(db.profile)
  local res = winRun(db, "elwynn", 7)
  Awoken.CHANCE = saved
  T.eq(res.result, "victory")
  T.eq(res.firstClear, true)
  local n = 0
  for _, k in ipairs(res.items) do if k == IDOL then n = n + 1 end end
  T.eq(n, 1)
  T.eq(db.profile.items[IDOL], n) -- the Elwynn stages Feat pays materials since #80, not an Idol
end)

T.test("the idol roll has a stream of its own: nothing else in the run moves", function()
  local function play(chance)
    local saved = Awoken.CHANCE
    Awoken.CHANCE = chance
    local db = newDb("kobold")
    T.awakenAll(db.profile)
    db.profile.dungeons.westfall = { unlocked = true, clears = 1 }
    assert(Game.startRun(db, "westfall", 77))
    winFloor(db); winFloor(db)
    Awoken.CHANCE = saved
    local run = db.run
    local other = {}
    for _, k in ipairs(run.earned.items) do if k ~= IDOL then other[#other + 1] = k end end
    return { rng = run.rng, material = run.materialRng, latent = run.latentRng, floor = run.floor, hp = run.hp,
      board = ns.Board.serialize(run.board), items = other }, run.awakenRng
  end
  local a, sa = play(0)
  local b, sb = play(1)
  T.eq(a, b)
  T.eq(sa, sb)
  T.ok(sa ~= nil, "the stream is saved on the run")
end)

T.test("a drop past the 999 cap is lost and not listed", function()
  local saved = Awoken.CHANCE
  Awoken.CHANCE = 1
  local db = newDb("murloc")
  T.awakenAll(db.profile)
  db.profile.items[IDOL] = Awoken.HOLD_MAX
  local res = winRun(db, "elwynn", 7)
  Awoken.CHANCE = saved
  T.eq(db.profile.items[IDOL], Awoken.HOLD_MAX)
  for _, k in ipairs(res.items) do T.ok(k ~= IDOL, "not listed") end
end)

T.test("run repair keeps a good idol stream and drops a bad one", function()
  local db = newDb("murloc")
  assert(Game.startRun(db, "elwynn", 4))
  db.run.awakenRng = 12345
  T.ok(Run.validate(db.run))
  T.eq(db.run.awakenRng, 12345)
  db.run.awakenRng = "nope"
  T.ok(Run.validate(db.run))
  T.eq(db.run.awakenRng, nil)
end)

------------------------------------------------------------------------ the shop

T.test("the Candle shop sells an idol for 2 Candles and refuses one past the cap", function()
  local db = newDb("murloc")
  Economy.grant(db, "gift", "test", 10, NOW)
  local ok, events = Shop.buy(db, IDOL, NOW)
  T.ok(ok, tostring(events))
  T.eq(db.profile.items[IDOL], 1)
  T.eq(events[#events].have, 1)
  db.profile.items[IDOL] = Awoken.HOLD_MAX
  T.eq({ Shop.buy(db, IDOL, NOW) }, { false, "full" })
end)

------------------------------------------------------------------------ guild helpers

T.test("a helper record carries the count in its extra field; empty means fully unlocked", function()
  T.eq(Helpers.encode({ key = "black_whelp", level = 7, skill = 1, awoken = 1 }), "H:1:black_whelp:7:1:a1")
  T.eq(Helpers.encode({ key = "black_whelp", level = 7, skill = 1 }), "H:1:black_whelp:7:1:")
  T.eq(Helpers.encode({ key = "black_whelp", level = 7, skill = 1, awoken = 40 }), "H:1:black_whelp:7:1:a2")
  local kind, r = Helpers.decode("H:1:black_whelp:7:1:a1")
  T.eq(kind, "record")
  T.eq(r.awoken, 1)
  kind, r = Helpers.decode("H:1:black_whelp:7:1:")
  T.eq(r.awoken, nil)
  kind, r = Helpers.decode("H:1:black_whelp:7:1:future,a2")
  T.eq(r.awoken, 2)
  kind, r = Helpers.decode("H:1:black_whelp:7:1:zz")
  T.eq(r.awoken, nil)
  T.eq(Helpers.VERSION, 1)
  -- A fresh record with an empty field replaces an older count (the peer unlocked everything or is older).
  local roster = Helpers.newRoster()
  Helpers.receive(roster, "Thrall", "H:1:black_whelp:7:1:a1", 100, "Me")
  T.eq(Helpers.get(roster, "thrall", 100).awoken, 1)
  Helpers.receive(roster, "Thrall", "H:1:black_whelp:7:1:", 200, "Me")
  T.eq(Helpers.get(roster, "thrall", 200).awoken, nil)
end)

T.test("a borrowed helper with a1 plays with one awakening", function()
  local db = newDb("murloc")
  T.awakenAll(db.profile)
  local rec = Helpers.sanitize({ key = "water_elemental", level = 12, skill = 0, awoken = 1, from = "Jaina" })
  T.eq(rec.awoken, 1)
  local team = Run.teamMembers(db.profile, nil, rec)
  local m = team[#team]
  T.eq(m.borrowed.from, "Jaina")
  T.eq(m.awakenings, { ns.Creatures.water_elemental.awakenings[1] })
  local full = Run.teamMembers(db.profile, nil, Helpers.sanitize({ key = "water_elemental", level = 12, skill = 0, from = "Jaina" }))
  T.eq(full[#full].awakenings, ns.Creatures.water_elemental.awakenings)
  assert(Game.startRun(db, "elwynn", 5, { helper = rec }))
  T.eq(Game.borrowedHelper(db.run).awoken, 1)
end)

------------------------------------------------------------------------ old saves

T.test("a creature saved before #54 (no count) keeps every awakening and its stats", function()
  local db = newDb("peon")
  local p = db.profile
  for _, e in pairs(p.collection) do e.awoken = nil end
  local before = {}
  for uid, e in pairs(p.collection) do before[uid] = Util.deepCopy(Run.shownStats(e)) end
  Profile.repair(p)
  for uid, e in pairs(p.collection) do
    T.eq(e.awoken, nil)
    T.eq(Run.shownStats(e), before[uid])
    T.eq(Run.shownStats(e).awakenings, ns.Creatures[e.key].awakenings)
  end
end)
