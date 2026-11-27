local T, ns = ...
local G, P = ns.Game, ns.Progression
local function fixture(key)
  local db = G.init(nil)
  G.chooseStarter(db, "murloc"); T.openStages(db.profile)
  local uid = ns.Profile.addCreature(db.profile, key, 0)
  local e = db.profile.collection[uid]
  e.level, e.xp, e.skill = 12, 40, 1
  db.profile.gold = 5000
  return db, uid, e
end
T.test("materials gate evolution and preserve identity, level, xp and skill", function()
  local db, uid, e = fixture("riverpaw_brute")
  T.eq(select(2, G.evolve(db, uid)), "missingItem")
  T.ok(G.grantMaterial(db, "nature_essence", 2))
  local before = P.stats(e.key, e.level)
  local ok, events = G.evolve(db, uid)
  T.ok(ok); T.eq(events[1].type, "evolve")
  T.eq(e.key, "riverpaw_brute_ascended")
  T.eq({e.uid, e.level, e.xp, e.skill}, {uid, 12, 40, 1})
  T.eq(db.profile.items.nature_essence, 1)
  T.eq(db.profile.gold, 4400)
  T.ok(P.stats(e.key, e.level).hp > before.hp)
  T.ok(P.cdMax(ns.Creatures[e.key].active, 1) < P.cdMax("rampage", 1))
  T.eq(select(2, G.evolve(db, uid)), "noEvolution")
end)
T.test("branches require a valid explicit choice and spend once", function()
  for _, target in ipairs({ "timber_wolf_ascended", "winter_wolf" }) do
    local db, uid, e = fixture("timber_wolf")
    G.grantMaterial(db, "nature_essence", 1)
    T.eq(select(2, G.evolve(db, uid)), "choiceRequired")
    T.eq(select(2, G.evolve(db, uid, "hogger")), "noEvolution")
    T.eq(db.profile.gold, 5000); T.eq(db.profile.items.nature_essence, 1)
    T.ok(G.evolve(db, uid, target)); T.eq(e.key, target)
    T.eq(ns.Book.state(db.profile, "timber_wolf"), "owned")
    T.eq(select(2, ns.Book.owned(db.profile, "timber_wolf")), target)
    T.eq(db.profile.items.nature_essence, 0)
    T.ok(db.profile.seen.winter_wolf)
  end
end)
T.test("material inventory repair is optional and preserves unknown keys", function()
  local p = ns.Profile.new()
  p.items = { nature_essence = -2, fire_essence = "3.7", frost_essence = {}, holy_essence = 1/0, shadow_essence = 0/0, future_item = 17 }
  ns.Profile.repair(p)
  T.eq(p.items, { nature_essence = 0, fire_essence = 3, frost_essence = 0, holy_essence = 0, shadow_essence = 0, future_item = 17 })
  p.items = nil; ns.Profile.repair(p); T.eq(p.items, {})
end)
T.test("material rolls are deterministic, isolated and only reached on repeat runs", function()
  local a = { seed = 12, rng = 889, materialEligible = true }
  local b = ns.Util.deepCopy(a)
  local drops = 0
  for _ = 1, 1000 do
    local key = G.rollMaterial(a)
    T.eq(key, G.rollMaterial(b))
    if key then drops = drops + 1; T.eq(ns.Items[key].kind, "material") end
  end
  T.ok(drops > 140 and drops < 260); T.eq(a.rng, 889)
  local fresh = { seed = 12, rng = 889 }
  T.eq(G.rollMaterial(fresh), nil); T.eq(fresh.materialRng, nil)
end)
T.test("grant hook rejects other items and malformed amounts", function()
  local db = G.init(nil)
  for _, count in ipairs({0, -1, 1/0, 0/0, "2"}) do T.eq(G.grantMaterial(db, "fire_essence", count), false) end
  T.eq(G.grantMaterial(db, "hogger_paw", 1), false)
end)

T.test("every material form has a higher cap, stronger retained stats and quicker active", function()
  local count = 0
  for key, c in pairs(ns.Creatures) do
    local base = c.evolvedFrom and ns.Creatures[c.evolvedFrom]
    if base and ns.Items[base.evolveItem].kind == "material" then
      count = count + 1
      T.ok(not base.contractOnly and not base.retired)
      T.ok(c.maxLevel > base.maxLevel, key .. " cap")
      -- Wave 10: a late step (`evolveAtCap`, the Candle Captain) is retained at the base's limit-broken cap, against the
      -- base limit-broken to it.
      local from, to = 12, base.maxLevel
      if base.evolveAtCap then from, to = P.evolveLevel(base.key), P.evolveLevel(base.key) end
      for level = from, to do
        local a = P.stats(key, level)
        local b = P.stats(base.key, level, base.evolveAtCap and { key = base.key, level = level, limitBreak = P.LIMIT_MAX } or nil)
        for _, stat in ipairs({"hp", "atk", "rcv"}) do T.ok(a[stat] > b[stat], key .. " " .. stat) end
      end
      -- Wave 10: the late step keeps its base's cooldown (it is for the level cap; DESIGN "Wave 10 integration").
      if base.evolveAtCap then T.eq(P.cdMax(c.active, 0), P.cdMax(base.active, 0), key .. " cooldown")
      else T.ok(P.cdMax(c.active, 0) < P.cdMax(base.active, 0), key .. " cooldown") end
      T.eq(ns.Actives[c.active].key, c.active)
      T.eq(ns.Leaders[c.leader].key, c.leader)
      -- Awakenings (#5): the base's list plus one more (the form's orb), never past five.
      -- (#6, #7) plus one shape, resist or killer awakening for the forms in ns.FormAwakenings.
      local extra = ns.FormAwakenings and ns.FormAwakenings[key] and 1 or 0
      T.ok(#c.awakenings == math.min(5, #base.awakenings + 1 + extra), key .. " awakenings")
      for i, k in ipairs(base.awakenings) do T.eq(c.awakenings[i], k, key .. " keeps its base's awakenings") end
    end
  end
  T.eq(count, 39) -- wave 10: and the Candle Guard's late step, the Candle Captain; #95: the Shire Marshal; review 2: the Tunnel Breaker (#105: Celebras's form takes a trophy now)
end)

T.test("run repair tolerates old runs and drops malformed material state", function()
  local db = fixture("riverpaw_brute")
  db.profile.tutorial.drag = true
  T.ok(G.startRun(db, "elwynn", 9))
  T.eq(db.run.materialEligible, nil)
  T.eq(db.run.materialRng, nil)
  db.run.materialEligible, db.run.materialRng = "yes", 0/0
  T.ok(ns.Run.validate(db.run))
  T.eq(db.run.materialEligible, nil); T.eq(db.run.materialRng, nil)
  db.run.materialEligible, db.run.materialRng = true, 12345
  local resumed = G.init(ns.Util.deepCopy(db))
  T.ok(resumed.run); T.eq(resumed.run.materialRng, 12345)
end)

T.test("repeat floor materials commit only on victory and claims cannot pay twice", function()
  local function run(db)
    db.profile.tutorial.drag = true
    db.profile.dungeons.elwynn.clears = 1
    T.ok(G.startRun(db, "elwynn", 8))
    T.eq(db.run.materialEligible, true)
    -- Force the separate material stream's next roll below 20%, without changing combat RNG.
    db.run.materialRng = 1
    for _, e in ipairs(db.run.enemies) do e.hp = 1; e.def = 0 end
    db.run.team[1].active, db.run.team[1].cd = "fireball", 0
    -- Kill with the real commit path, then finish this fixture as a victory.
    T.ok(G.useActive(db, 1))
    T.ok(#db.run.earned.items >= 1)
  end
  local db = fixture("riverpaw_brute")
  run(db)
  local saved = ns.Util.deepCopy(db.run)
  local items = ns.Util.deepCopy(db.profile.items)
  local key = saved.earned.items[1]
  G._finishRun(db, "defeat", {})
  T.eq(db.profile.items, items)
  db.run = saved; db.profile.claimed[saved.id] = nil
  G._finishRun(db, "victory", {})
  T.eq(db.profile.items[key], (items[key] or 0) + 1)
  db.run = saved; G._finishRun(db, "victory", {})
  T.eq(db.profile.items[key], (items[key] or 0) + 1)
end)
