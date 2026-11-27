local T, ns = ...
-- Recruit draws (Core/Draws.lua): the pool and its rates, the roll, the hard pity, duplicates, the saved
-- generator, refusals that change nothing, and the text the draw screen shows.
local Game, Draws, Economy, Profile, Util, RNG, Describe = ns.Game, ns.Draws, ns.Economy, ns.Profile, ns.Util, ns.RNG, ns.Describe

local NOW = 1795017600

local function newDb(candles, starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  if (candles or 0) > 0 then Economy.grant(db, "gift", "test", candles, NOW) end
  return db
end

local function ofType(events, t)
  for _, e in ipairs(events) do if e.type == t then return e end end
end

local function owns(db, key)
  local n = 0
  for _, e in pairs(db.profile.collection) do if e.key == key then n = n + 1 end end
  return n
end

------------------------------------------------------------------------ the pool

T.test("the pool is every droppable creature of 2 stars or more, and nothing else", function()
  local pool = Draws.pool()
  T.ok(#pool.list >= 20, "the pool has creatures")
  local seen, sum = {}, 0
  for _, entry in ipairs(pool.list) do
    local c = ns.Creatures[entry.key]
    T.ok(c, entry.key)
    T.ok(not seen[entry.key], entry.key .. " listed twice")
    seen[entry.key] = true
    T.ok(not c.contractOnly, entry.key .. " is contract-only")
    T.ok(not c.retired, entry.key .. " is retired")
    T.ok(not c.evolvedFrom, entry.key .. " is an evolved form")
    T.ok(c.rarity >= 2, entry.key .. " is a 1-star")
    T.eq(entry.rarity, c.rarity)
    local drops = false
    for _, place in ipairs(ns.Book.appearances(entry.key)) do if place.drop then drops = true end end
    T.ok(drops, entry.key .. " has no drop source")
    sum = sum + entry.rate
  end
  T.near(sum, 1, 1e-9, "the rates add up to 1")
  -- Every creature that qualifies is in it, and the ones that must stay out are out.
  for key, c in pairs(ns.Creatures) do
    T.eq(Draws.eligible(key), seen[key] == true, key)
  end
  for _, key in ipairs({ "harvest_reaper", "kobold_gemcutter", "tidewall_elemental", "master_tinker", "wailing_banshee" }) do
    T.ok(not seen[key], key .. " (contract-only) is not in the pool")
  end
  for _, key in ipairs({ "murloc_tidehunter", "kobold_geomancer", "orc_peon", "gnome_tinker" }) do
    T.ok(not seen[key], key .. " (starter-only) is not in the pool")
  end
  for _, key in ipairs({ "murloc_tidecaller", "packleader_nandos", "lady_sarevess", "skeleton", "kobold_vermin", "timber_wolf" }) do
    T.ok(not seen[key], key .. " is not in the pool")
  end
  for _, key in ipairs({ "hogger", "edwin_vancleef", "mekgineer_thermaplugg", "murloc_forager", "black_whelp", "leper_gnome" }) do
    T.ok(seen[key], key .. " is in the pool")
  end
  -- Rates: 10% for the 3-stars together, 90% for the 2-stars, shared equally inside a rarity.
  T.near(pool.rates[3], 0.10, 1e-9); T.near(pool.rates[2], 0.90, 1e-9)
  local n3, n2 = #pool.byRarity[3], #pool.byRarity[2]
  for _, entry in ipairs(pool.list) do
    T.near(entry.rate, entry.rarity == 3 and 0.10 / n3 or 0.90 / n2, 1e-9)
  end
  -- Listed 3-stars first, then by name.
  for i = 2, #pool.list do
    local a, b = pool.list[i - 1], pool.list[i]
    T.ok(a.rarity > b.rarity or (a.rarity == b.rarity and ns.Creatures[a.key].name <= ns.Creatures[b.key].name))
  end
end)

T.test("the roll follows the shown rates", function()
  local pool = Draws.pool()
  local rng = RNG.new(12345)
  local byRarity, byKey, N = {}, {}, 20000
  for _ = 1, N do
    local key, rarity = Draws._roll(pool, rng, nil)
    byRarity[rarity] = (byRarity[rarity] or 0) + 1
    byKey[key] = (byKey[key] or 0) + 1
  end
  T.near(byRarity[3] / N, 0.10, 0.01)
  T.near(byRarity[2] / N, 0.90, 0.01)
  for _, entry in ipairs(pool.list) do
    T.near((byKey[entry.key] or 0) / N, entry.rate, 0.012, entry.key)
  end
  -- A forced roll is always the top rarity and draws the same two numbers.
  local a, b = RNG.new(77), RNG.new(77)
  local _, r = Draws._roll(pool, a, 3)
  Draws._roll(pool, b, nil)
  T.eq(r, 3); T.eq(a.state, b.state)
end)

-- Playtest report: "duplicates multiple times" (a Black Whelp twice in a row in five draws). The creatures of a
-- rarity come up evenly (a chi-squared bound), and one draw does not lean towards the creature before it: the
-- back-to-back repeat rate is what independent draws give (sum of each creature's share squared), from the time
-- seed the draw screen passes. Measured at 200,000 draws on four seeds: 1.84 to 1.90% against 1.92%.
T.test("draws are even within a rarity and independent of the draw before", function()
  local pool = Draws.pool()
  local rng = RNG.new(1795662228)
  local N, byKey, byRarity, prev, repeats = 60000, {}, {}, nil, 0
  for _ = 1, N do
    local key, rarity = Draws._roll(pool, rng, nil)
    byKey[key] = (byKey[key] or 0) + 1
    byRarity[rarity] = (byRarity[rarity] or 0) + 1
    if key == prev then repeats = repeats + 1 end
    prev = key
  end
  local chi, expectRepeat = 0, 0
  for _, entry in ipairs(pool.list) do
    local exp = byRarity[entry.rarity] / #pool.byRarity[entry.rarity]
    chi = chi + ((byKey[entry.key] or 0) - exp) ^ 2 / exp
    expectRepeat = expectRepeat + entry.rate * entry.rate
  end
  -- df = creatures - rarities; the 99.9% point of chi-squared is about df + 4.5 * sqrt(2 * df).
  local df = #pool.list - #pool.rarities
  T.ok(chi < df + 4.5 * math.sqrt(2 * df), string.format("chi-squared %.1f, df %d", chi, df))
  T.near(repeats / (N - 1), expectRepeat, 0.004, "back-to-back repeats")
end)

------------------------------------------------------------------------ a draw

T.test("a draw spends 5 Candles, recruits the creature and saves the generator", function()
  local db = newDb(12)
  T.eq(db.profile.draws, nil)
  T.eq(Economy.PRICE.draw, 5); T.eq(Draws.price(), 5)
  local info = Draws.info(db)
  T.eq(info.price, 5); T.eq(info.balance, 12); T.eq(info.affordable, true); T.eq(info.count, 0)
  T.eq(info.guaranteedIn, 15); T.eq(info.pityAt, 15)
  T.eq(db.profile.draws, nil, "reading creates nothing")

  local size = 0
  for _ in pairs(db.profile.collection) do size = size + 1 end
  local ok, events = Draws.draw(db, NOW, 4242)
  T.eq(ok, true)
  T.eq(events[1].type, "currencySpend"); T.eq(events[1].amount, 5); T.eq(events[1].reason, "Recruit draw")
  local d, r = ofType(events, "draw"), ofType(events, "recruit")
  T.ok(Draws.eligible(d.key))
  T.eq(d.rarity, ns.Creatures[d.key].rarity)
  T.eq(d.price, 5); T.eq(d.balance, 7); T.eq(d.count, 1)
  T.eq(r.key, d.key); T.eq(r.draw, true)
  T.eq(Economy.balance(db), 7)
  T.eq(db.profile.draws.count, 1)
  T.ok(type(db.profile.draws.rng) == "number")
  if not r.duplicate then
    local after = 0
    for _ in pairs(db.profile.collection) do after = after + 1 end
    T.eq(after, size + 1)
    T.eq(db.profile.collection[r.uid].key, d.key)
    T.eq(db.profile.collection[r.uid].level, 1)
  end
  T.eq(db.profile.seen[d.key], true, "the creature book knows it")
  T.eq(Economy.summary(db, NOW).log[1].detail, "Recruit draw")
  T.eq(#Economy.unseen(db), 1, "only the gift is unannounced: a spend never toasts")
end)

T.test("the same seed and state give the same creature: a reload cannot re-roll", function()
  local a, b = newDb(50), newDb(50)
  local _, ea = Draws.draw(a, NOW, 999)
  local _, eb = Draws.draw(b, NOW, 999)
  T.eq(ofType(ea, "draw").key, ofType(eb, "draw").key)
  -- From here the saved state decides, whatever seed is passed.
  local copy = Game.init(Util.deepCopy(a))
  T.eq(copy.profile.draws, a.profile.draws)
  local _, e1 = Draws.draw(a, NOW, 1)
  local _, e2 = Draws.draw(copy, NOW, 2)
  T.eq(ofType(e1, "draw").key, ofType(e2, "draw").key)
  T.eq(a.profile.draws.rng, copy.profile.draws.rng)
  -- Without a seed the first draw still works and is the same for the same profile.
  local c, d = newDb(5), newDb(5)
  local _, ec = Draws.draw(c)
  local _, ed = Draws.draw(d)
  T.eq(ofType(ec, "draw").key, ofType(ed, "draw").key)
  -- A draw never touches a run's generator.
  local e = newDb(5)
  Game.startRun(e, "elwynn", 7)
  local rng = e.run.rng
  Draws.draw(e, NOW, 3)
  T.eq(e.run.rng, rng)
end)

T.test("a refused draw changes nothing and draws no random number", function()
  local db = newDb(4)
  local before = Util.deepCopy(db)
  T.eq({ Draws.draw(db, NOW, 1) }, { false, "funds" })
  T.eq(db, before)
  T.eq({ Draws.draw({}, NOW, 1) }, { false, "noProfile" })
  local fresh = Game.init(nil)
  Economy.grant(fresh, "gift", "g", 10, NOW)
  local snap = Util.deepCopy(fresh)
  T.eq({ Draws.draw(fresh, NOW, 1) }, { false, "noStarter" })
  T.eq(fresh, snap)
  -- With state already there: the generator and the pity stay where they were.
  local db2 = newDb(7)
  Draws.draw(db2, NOW, 5)
  local state = Util.deepCopy(db2.profile.draws)
  T.eq({ Draws.draw(db2, NOW, 5) }, { false, "funds" })
  T.eq(db2.profile.draws, state)
  T.eq(Economy.balance(db2), 2)
end)

------------------------------------------------------------------------ pity

T.test("the hard pity: the 15th draw after the last 3-star is a certain 3-star", function()
  local db = newDb(5 * 400)
  local since, worst, threes, forced = 0, 0, 0, 0
  local featCandles = 0 -- wave 9: with the bigger pool, 400 draws reach a collection Feat that pays a Candle
  for i = 1, 400 do
    local info = Draws.info(db)
    T.eq(info.guaranteedIn, 15 - since, "the shown number is the rule")
    local _, events = Draws.draw(db, NOW, 31337)
    for _, e in ipairs(events) do if e.type == "currency" and e.source == "feat" then featCandles = featCandles + e.amount end end
    local d = ofType(events, "draw")
    if d.rarity == 3 then
      threes = threes + 1
      if d.pity then
        forced = forced + 1
        T.eq(since, 14, "the pity fires on the 15th draw exactly")
      end
      since = 0
    else
      T.eq(d.pity, nil)
      since = since + 1
      if since > worst then worst = since end
    end
    T.eq(db.profile.draws.pity, since)
    T.eq(d.guaranteedIn, 15 - since)
  end
  T.ok(worst <= 14, "never 15 draws in a row without a 3-star (worst " .. worst .. ")")
  T.ok(threes >= 400 / 15, "at least one 3-star every 15 draws")
  T.ok(forced >= 1, "the pity fired at least once in 400 draws")
  T.eq(Economy.balance(db), featCandles, "every draw spent its 5; only Feats paid any back")
end)

T.test("the pity boundary, its reset and a save round trip", function()
  local db = newDb(100)
  db.profile.draws = { rng = 5, pity = 13, count = 13 }
  -- Find a state whose natural roll is a 2-star, so the boundary is not passed by luck.
  local pool = Draws.pool()
  local seed = 5
  while select(2, Draws._roll(pool, RNG.new(seed), nil)) ~= 2 do seed = seed + 1 end
  db.profile.draws.rng = seed
  local _, events = Draws.draw(db, NOW)
  T.eq(ofType(events, "draw").rarity, 2)
  T.eq(db.profile.draws.pity, 14)
  T.eq(Draws.info(db).guaranteedIn, 1)
  -- The count survives a reload, so the next draw is still the certain one.
  local loaded = Game.init(Util.deepCopy(db))
  T.eq(loaded.profile.draws.pity, 14)
  local next = loaded.profile.draws.rng
  while select(2, Draws._roll(pool, RNG.new(next), nil)) ~= 2 do next = next + 1 end
  loaded.profile.draws.rng = next
  local _, ev2 = Draws.draw(loaded, NOW)
  local d = ofType(ev2, "draw")
  T.eq(d.rarity, 3); T.eq(d.pity, true)
  T.eq(loaded.profile.draws.pity, 0)
  T.eq(d.guaranteedIn, 15)
  -- A natural 3-star resets the count too.
  local db2 = newDb(100)
  local s = 1
  while select(2, Draws._roll(pool, RNG.new(s), nil)) ~= 3 do s = s + 1 end
  db2.profile.draws = { rng = s, pity = 9, count = 9 }
  local _, ev3 = Draws.draw(db2, NOW)
  T.eq(ofType(ev3, "draw").rarity, 3); T.eq(ofType(ev3, "draw").pity, nil)
  T.eq(db2.profile.draws.pity, 0)
end)

------------------------------------------------------------------------ duplicates and repair

T.test("a duplicate follows the drop rule: a skill level, then a material", function()
  local db = newDb(100)
  local pool = Draws.pool()
  -- Pin the generator so the same creature comes three times. #106: draws prefer unowned creatures, so every other
  -- creature of its rarity is owned first: the first draw has one candidate, and the next ones pick from all of them.
  local seed = 3
  local key, rarity = Draws._roll(pool, RNG.new(seed), nil)
  -- #106: every dungeon and zone open, so the whole catalogue is in this profile's pool.
  for _, k in ipairs(ns.DungeonOrder) do db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }; db.profile.dungeons[k].unlocked = true end
  for _, k in ipairs(ns.Zones.order()) do db.profile.dungeons[k] = db.profile.dungeons[k] or { clears = 0 }; db.profile.dungeons[k].unlocked = true end
  for _, other in ipairs(pool.byRarity[rarity]) do
    if other ~= key then Profile.addCreature(db.profile, other, "test") end
  end
  local cap = ns.Progression.skillCap(key)
  local item = ns.Progression.upgradeMaterial(key)
  local gold, held
  local results = {}
  for i = 1, cap + 2 do
    -- #106: owning the rarity's every creature can pay collection Feats, so the last draw is measured on its own.
    if i == cap + 2 then gold, held = db.profile.gold, db.profile.items[item] or 0 end
    db.profile.draws = { rng = seed, pity = 0, count = i - 1 }
    local _, events = Draws.draw(db, NOW)
    T.eq(ofType(events, "draw").key, key)
    results[i] = ofType(events, "recruit")
  end
  T.eq(results[1].duplicate, false)
  T.eq(owns(db, key), cap + 2)
  for i = 2, cap + 1 do
    T.eq(results[i].duplicate, true); T.eq(results[i].skill, i - 1); T.eq(results[i].gold, nil)
    T.ok(results[i].cdTo <= results[i].cdFrom)
  end
  local last = results[cap + 2]
  T.eq(last.duplicate, true); T.eq(last.gold, nil)
  T.eq(last.material,item); T.eq(last.materialCount,1); T.eq(db.profile.items[item],held+1)
  T.eq(db.profile.gold, gold)
  T.eq(db.profile.collection[results[1].uid].skill, cap, "the oldest copy gets all skill levels")
  T.eq(Describe.recruit(results[1]), "New recruit")
end)

T.test("repair cleans saved draw state; the profile keeps it optional", function()
  T.eq(Draws.repair(nil), nil); T.eq(Draws.repair(3), nil)
  T.eq(Draws.repair({ rng = "x", pity = 99, count = -4 }), { pity = 14, count = 0 })
  T.eq(Draws.repair({ rng = 77.0, pity = 3.9, count = 12.2, future = true }), { rng = 77, pity = 3, count = 12, future = true })
  local db = newDb(5)
  T.eq(Game.init(Util.deepCopy(db)).profile.draws, nil)
  db.profile.draws = "junk"
  T.eq(Game.init(Util.deepCopy(db)).profile.draws, nil)
  db.profile.draws = { pity = -1 }
  T.eq(Game.init(Util.deepCopy(db)).profile.draws, { pity = 0, count = 0 })
  T.eq(Game.init(Util.deepCopy(db)).version, ns.Save.CURRENT)
  -- A draw repairs what it finds before it rolls.
  T.eq((Draws.draw(db, NOW, 9)), true)
  T.eq(db.profile.draws.count, 1)
end)

T.test("#55: the saved reveal keeps only a valid result's plain fields", function()
  T.eq(Draws.repairReveal(nil), nil)
  T.eq(Draws.repairReveal("x"), nil)
  T.eq(Draws.repairReveal({ key = "no_such_creature", rarity = 2, count = 1, recruit = {} }), nil)
  T.eq(Draws.repairReveal({ key = "hogger", rarity = "x", count = 1, recruit = {} }), nil)
  T.eq(Draws.repairReveal({ key = "hogger", rarity = 3, count = 4 }), nil)
  T.eq(Draws.repairReveal({ key = "hogger", rarity = 3.0, count = 4.5, pity = "yes",
    recruit = { uid = 7, duplicate = true, skill = 2, junk = {}, [1] = "x" } }),
    { key = "hogger", rarity = 3, count = 4, recruit = { uid = 7, duplicate = true, skill = 2 } })
  T.eq(Draws.repairReveal({ key = "hogger", rarity = 3, count = 4, pity = true, recruit = {} }).pity, true)
  -- Through the profile repair: kept when valid, dropped when not, the rest of the draw state untouched.
  local d = Draws.repair({ pity = 2, count = 5, reveal = { key = "hogger", rarity = 3, count = 5, recruit = { uid = 1 } } })
  T.eq(d.reveal.key, "hogger"); T.eq(d.pity, 2)
  T.eq(Draws.repair({ pity = 2, count = 5, reveal = 9 }).reveal, nil)
end)

T.test("#55: a tease is decided by the draw count, about one 3-star in three, never a 2-star", function()
  local n = 0
  for count = 1, 30 do
    T.eq(Draws.teases(count, 2), false)
    if Draws.teases(count, 3) then n = n + 1 end
    T.eq(Draws.teases(count, 3), Draws.teases(count, 3))
  end
  T.eq(n, 10)
  T.eq(Draws.teases(nil, 3), true)
end)

------------------------------------------------------------------------ text

T.test("Describe renders rates and the pity line", function()
  T.eq(Describe.drawRate(0.0125), "1.25%"); T.eq(Describe.drawRate(0.05), "5%"); T.eq(Describe.drawRate(0.9), "90%")
  T.eq(Describe.drawRate(0.9 / 17), "5.29%"); T.eq(Describe.drawRate(0.1), "10%"); T.eq(Describe.drawRate(0.005), "0.5%")
  -- What the screen shows adds up to 100% within rounding (each row is off by less than 0.005).
  local shown = 0
  for _, entry in ipairs(Draws.pool().list) do shown = shown + tonumber((Describe.drawRate(entry.rate):gsub("%%", ""))) end
  T.near(shown, 100, 0.005 * #Draws.pool().list)
  T.eq(Describe.drawPity({ guaranteedIn = 15 }), "A 3-star is certain within 15 draws.")
  T.eq(Describe.drawPity({ guaranteedIn = 2 }), "A 3-star is certain within 2 draws.")
  T.eq(Describe.drawPity({ guaranteedIn = 1 }), "Your next draw is a certain 3-star.")
  local pool = Draws.pool()
  local text = Describe.drawPool(pool)
  T.ok(text:find("^" .. #pool.list .. " creatures: 3%-star 10%%, 2%-star 90%%"), text)
end)
