local T, ns = ...
-- Wave 11 (#106): the Prize-o-Matic prefers creatures the player does not own. The rarity roll and the pity are
-- unchanged, every draw still takes two random numbers, and "Pool and rates" shows the odds the roll uses.
local Game, Draws, Economy, Profile, RNG = ns.Game, ns.Draws, ns.Economy, ns.Profile, ns.RNG

local NOW = 1795017600

-- Every chain dungeon and zone open, so the whole catalogue is in the profile's pool (the gate has its own tests).
local function openAll(p)
  for _, key in ipairs(ns.DungeonOrder) do
    p.dungeons[key] = p.dungeons[key] or { clears = 0 }
    p.dungeons[key].unlocked = true
  end
  for _, key in ipairs(ns.Zones.order()) do
    p.dungeons[key] = p.dungeons[key] or { clears = 0 }
    p.dungeons[key].unlocked = true
  end
  return p
end

local function newDb(candles, gated)
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  if not gated then openAll(db.profile) end
  db.profile.tutorial.drag = true
  if (candles or 0) > 0 then Economy.grant(db, "gift", "test", candles, NOW) end
  return db
end

local function ofType(events, t)
  for _, e in ipairs(events) do if e.type == t then return e end end
end

local function rowOf(pool, key)
  for _, e in ipairs(pool.list) do if e.key == key then return e end end
end

T.test("#106: with no profile the pool is the whole catalogue at its plain rates", function()
  local pool = Draws.pool()
  for r, keys in pairs(pool.byRarity) do T.eq(pool.candidates[r], keys) end
  for _, e in ipairs(pool.list) do
    T.near(e.rate, pool.rates[e.rarity] / #pool.byRarity[e.rarity], 1e-12, e.key)
    T.eq(e.owned, nil)
  end
end)

T.test("#106: a profile's pool gives its owned creatures 0 and shares the rarity among the unowned", function()
  local db = newDb()
  local p = db.profile
  local all = Draws.pool()
  local twos = {}
  for _, key in ipairs(all.byRarity[2]) do if not Profile.lineEntry(p, key) then twos[#twos + 1] = key end end
  local start3 = #Draws.pool(p).candidates[3]
  -- Own two more creatures, one of them only through its evolved form (a line counts whatever its form).
  Profile.addCreature(p, twos[1], "test")
  local evolved
  for _, key in ipairs(all.byRarity[3]) do
    local c = ns.Creatures[key]
    if c.evolvesTo and ns.Creatures[c.evolvesTo] then evolved = key; Profile.addCreature(p, c.evolvesTo, "test"); break end
  end
  T.ok(evolved, "a drawable 3-star with a form")
  local pool = Draws.pool(p)
  T.eq(rowOf(pool, twos[1]).rate, 0); T.eq(rowOf(pool, twos[1]).owned, true)
  T.eq(rowOf(pool, evolved).rate, 0); T.eq(rowOf(pool, evolved).owned, true)
  T.eq(#pool.candidates[2], #twos - 1)
  T.eq(#pool.candidates[3], start3 - 1)
  local sum = 0
  for _, e in ipairs(pool.list) do
    sum = sum + e.rate
    if not e.owned then T.near(e.rate, pool.rates[e.rarity] / #pool.candidates[e.rarity], 1e-12, e.key) end
  end
  T.near(sum, 1, 1e-9, "the shown odds add up to 1")
  -- The rarity shares are the plain ones: owning creatures never moves the rarity roll.
  T.near(pool.rates[3], 0.10, 1e-12); T.near(pool.rates[2], 0.90, 1e-12)
  -- Once a rarity is all owned, the roll picks among all of it again, evenly.
  for _, key in ipairs(all.byRarity[3]) do Profile.addCreature(p, key, "test") end
  pool = Draws.pool(p)
  T.eq(pool.candidates[3], pool.byRarity[3])
  for _, key in ipairs(all.byRarity[3]) do T.near(rowOf(pool, key).rate, 0.10 / #all.byRarity[3], 1e-12, key) end
end)

T.test("#106: the roll follows the shown per-player odds", function()
  local db = newDb()
  local all = Draws.pool()
  for i = 1, #all.byRarity[2], 2 do Profile.addCreature(db.profile, all.byRarity[2][i], "test") end
  local pool = Draws.pool(db.profile)
  local rng, byKey, N = RNG.new(4242), {}, 30000
  for _ = 1, N do
    local key = Draws._roll(pool, rng, nil)
    byKey[key] = (byKey[key] or 0) + 1
  end
  for _, e in ipairs(pool.list) do
    if e.rate == 0 then T.eq(byKey[e.key], nil, e.key .. " is owned and never comes")
    else T.near((byKey[e.key] or 0) / N, e.rate, 0.012, e.key) end
  end
end)

T.test("#106: every draw takes exactly two random numbers, however many candidates are left", function()
  local db = newDb(5 * 160)
  for i = 1, 160 do
    local before = db.profile.draws and db.profile.draws.rng or 777
    local ok = Draws.draw(db, NOW, 777)
    T.eq(ok, true)
    local expect = RNG.new(before)
    expect:float(); expect:float()
    T.eq(db.profile.draws.rng, expect.state, "draw " .. i)
  end
  -- One candidate left: still two numbers.
  local db2 = newDb(5)
  local all = Draws.pool()
  for _, key in ipairs(all.byRarity[2]) do if key ~= all.byRarity[2][1] then Profile.addCreature(db2.profile, key, "test") end end
  T.eq(#Draws.pool(db2.profile).candidates[2], 1)
  local seed = 5
  while select(2, Draws._roll(all, RNG.new(seed), nil)) ~= 2 do seed = seed + 1 end
  db2.profile.draws = { rng = seed, pity = 0, count = 0 }
  local _, events = Draws.draw(db2, NOW)
  T.eq(ofType(events, "draw").key, all.byRarity[2][1])
  local expect = RNG.new(seed); expect:float(); expect:float()
  T.eq(db2.profile.draws.rng, expect.state)
end)

T.test("#106: the rarity and the pity are what the old roll gives; no duplicate while its rarity has an unowned creature", function()
  local db = newDb(5 * 300)
  local all = Draws.pool()
  local since = 0
  for i = 1, 300 do
    local state = db.profile.draws and db.profile.draws.rng or 99
    local pity = db.profile.draws and db.profile.draws.pity or 0
    local before = Draws.pool(db.profile)
    local forced = pity >= Draws.PITY - 1 and 3 or nil
    local _, rarity = Draws._roll(all, RNG.new(state), forced)
    local _, events = Draws.draw(db, NOW, 99)
    local d, r = ofType(events, "draw"), ofType(events, "recruit")
    T.eq(d.rarity, rarity, "draw " .. i .. ": the same rarity as the catalogue roll")
    since = d.rarity == 3 and 0 or since + 1
    T.eq(db.profile.draws.pity, since)
    local fresh = #before.candidates[d.rarity] < #before.byRarity[d.rarity] or rowOf(before, d.key).owned == nil
    if fresh then T.eq(r.duplicate, false, "draw " .. i .. " (" .. d.key .. ") is new") end
  end
  -- 300 draws own the whole pool, and the duplicates start only then.
  local pool = Draws.pool(db.profile)
  for _, e in ipairs(pool.list) do T.eq(e.owned, true, e.key) end
end)

------------------------------------------------------------------------ the pool grows with progress

T.test("#106: a creature joins the pool when a place it drops in opens", function()
  local db = newDb(0, true)
  local p = db.profile
  -- A new profile: Elwynn's recruits only; everything else is counted as not in the pool yet.
  local pool = Draws.pool(p)
  local keys = {}
  for _, e in ipairs(pool.list) do
    keys[#keys + 1] = e.key
    local open = false
    for _, place in ipairs(ns.Book.appearances(e.key)) do
      if place.drop and Profile.isUnlocked(p, place.dungeon) then open = true end
    end
    T.ok(open, e.key .. " drops somewhere open")
  end
  table.sort(keys)
  T.eq(keys, { "hogger", "murloc_forager" })
  T.eq(pool.locked, #Draws.pool().list - 2)
  T.eq(Draws.inPool(p, "celebras"), false)
  T.eq(Draws.inPool(p, "hogger"), true)
  -- Maraudon opens: Celebras, Theradras and the Dryad join, at their rarity's share.
  p.dungeons.maraudon = p.dungeons.maraudon or { clears = 0 }
  p.dungeons.maraudon.unlocked = true
  pool = Draws.pool(p)
  T.eq(Draws.inPool(p, "celebras"), true)
  T.eq(#pool.byRarity[3], 3); T.eq(#pool.byRarity[2], 2)
  T.eq(pool.locked, #Draws.pool().list - 5)
  -- A zone opens with its opener's clear: its recruits join too.
  local zone
  for _, z in ipairs(ns.Zones.order()) do if ns.Zones.opener(z) then zone = z break end end
  local zkey
  for _, e in ipairs(Draws.pool().list) do
    for _, place in ipairs(ns.Book.appearances(e.key)) do if place.drop and place.dungeon == zone then zkey = e.key end end
  end
  T.ok(zkey, "a drawable creature drops in " .. zone)
  T.eq(Draws.inPool(p, zkey), false)
  p.dungeons[ns.Zones.opener(zone)] = { unlocked = true, clears = 1 }
  T.eq(Draws.inPool(p, zkey), true)
  -- Never a creature the catalogue leaves out.
  for key in pairs(ns.Creatures) do
    if Draws.inPool(p, key) then T.ok(Draws.eligible(key), key) end
  end
end)

T.test("#106: the draw only gives creatures from the profile's pool", function()
  local db = newDb(5 * 60, true)
  for _ = 1, 60 do
    local _, events = Draws.draw(db, NOW, 31)
    local d = ofType(events, "draw")
    T.ok(d.key == "hogger" or d.key == "murloc_forager", d.key)
  end
  local info = Draws.info(db)
  T.eq(info.topInPool, true)
  T.eq(ns.Describe.drawLocked(info.pool.locked), string.format("%d more creatures join the pool as you open new dungeons.", info.pool.locked))
  T.eq(ns.Describe.drawLocked(1), "1 more creature joins the pool as you open new dungeons.")
  T.eq(ns.Describe.drawLocked(0), nil)
end)

T.test("#106: with no 3-star in the pool a 3-star roll gives a 2-star, and the pity holds for the first one", function()
  local db = newDb(5 * 40, true)
  local p = db.profile
  -- A pool with no 3-star (a set-up no real save reaches, since Elwynn opens with the starter): Elwynn closed and
  -- only the Stockade open, whose one drawable recruit is a 2-star.
  p.dungeons.elwynn.unlocked = false
  p.dungeons.stockade = p.dungeons.stockade or { clears = 0 }
  p.dungeons.stockade.unlocked = true
  local pool = Draws.pool(p)
  T.eq(pool.byRarity[3], nil, "no 3-star")
  T.eq(pool.rates[2], 1)
  local info = Draws.info(db)
  T.eq(info.topInPool, false)
  T.eq(ns.Describe.drawPity(info), "No 3-star is in the pool yet. They join as you open dungeons.")
  -- A roll that would be a 3-star gives the 2-star; still two numbers; the count keeps going but holds at 14.
  local seed = 1
  while select(2, Draws._roll(Draws.pool(), RNG.new(seed), nil)) ~= 3 do seed = seed + 1 end
  p.draws = { rng = seed, pity = 3, count = 3 }
  local _, events = Draws.draw(db, NOW)
  local d = ofType(events, "draw")
  T.eq(d.rarity, 2); T.eq(d.key, "defias_insurgent"); T.eq(d.pity, nil)
  local expect = RNG.new(seed); expect:float(); expect:float()
  T.eq(p.draws.rng, expect.state)
  T.eq(p.draws.pity, 4)
  for _ = 1, 20 do Draws.draw(db, NOW) end
  T.eq(p.draws.pity, Draws.PITY - 1, "held at the last tick")
  T.eq(Draws.info(db).guaranteedIn, 1)
  -- A 3-star joins (Elwynn opens again): the next draw is that certain 3-star.
  p.dungeons.elwynn.unlocked = true
  local _, ev2 = Draws.draw(db, NOW)
  local d2 = ofType(ev2, "draw")
  T.eq(d2.key, "hogger"); T.eq(d2.rarity, 3); T.eq(d2.pity, true)
  T.eq(p.draws.pity, 0)
end)
