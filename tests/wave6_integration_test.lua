local T, ns = ...
-- Wave 6 integration: #73's holiday recruits against #74's release and Quartermaster, and #74's spare copies against
-- everything that counts the collection (Feats, the Book, Welcome back, the Rank conversion, the event's "yours").
local G, P, C, R = ns.Game, ns.Profile, ns.Commendations, ns.Rank
local TUESDAY = 5 * ns.Economy.DAY + 15 * 3600 + 3000 * ns.Economy.WEEK

local function newDb()
  local db = G.init(nil)
  G.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  return db, db.profile
end

local function limitedKeys()
  local out = {}
  for key, c in pairs(ns.Creatures) do if c.limited then out[#out + 1] = key end end
  table.sort(out)
  return out
end

local function featProgress(db, id)
  for _, row in ipairs(ns.Feats.list(db)) do if row.id == id then return row.progress end end
end

------------------------------------------------------------------------ holiday recruits and #74

T.test("limited recruits stay out of the draw pool, the contracts and the Quartermaster's stock", function()
  local keys = limitedKeys()
  T.eq(#keys, 12, "three holidays from #73, six from #94 and #92's three endgame bosses")
  local pool = {}
  for _, e in ipairs(ns.Draws.pool().list) do pool[e.key] = true end
  local stock = {}
  for _, row in ipairs(ns.Quartermaster.permanent) do stock[row.item] = true end
  for _, row in ipairs(ns.Quartermaster.rotation) do stock[row.item] = true end
  for _, key in ipairs(keys) do
    T.ok(not pool[key], key .. " is not in the draw pool")
    T.ok(not ns.Progression.contractable(key), key .. " is not a contract target")
    T.ok(not stock[key], key .. " is not in the Quartermaster's stock")
  end
end)

T.test("the Quartermaster refuses a holiday recruit even when a stock row names one", function()
  local db = newDb()
  db.profile.commendations = 500
  local row = { item = "shrieking_banshee", kind = "creature", price = 15 }
  table.insert(ns.Quartermaster.permanent, row)
  local ok, rows = pcall(C.shop, db, TUESDAY)
  local bought, why = G.buyQuartermaster(db, "shrieking_banshee", TUESDAY)
  table.remove(ns.Quartermaster.permanent)
  T.ok(ok)
  local shown
  for _, r in ipairs(rows) do if r.key == "shrieking_banshee" then shown = r end end
  T.eq({ shown.enabled, bought, why }, { false, false, "unknown" })
  T.eq(db.profile.commendations, 500)
  T.eq(P.findByKey(db.profile, "shrieking_banshee"), nil)
end)

T.test("a spare holiday recruit releases as a 3-star; the last copy is protected", function()
  local db, p = newDb()
  local a = P.addCreature(p, "metzen_the_reindeer")
  local b = P.addCreature(p, "metzen_the_reindeer")
  p.collection[b].level = 11
  -- The same price as any 3-star at that level.
  local other
  for key, c in pairs(ns.Creatures) do
    if c.rarity == 3 and not c.limited and not c.evolvedFrom and not c.retired and (not other or key < other) then other = key end
  end
  local o1 = P.addCreature(p, other)
  local o2 = P.addCreature(p, other)
  p.collection[o2].level = 11
  local _, spare = C.releaseOptions(db, { b })
  local _, plain = C.releaseOptions(db, { o2 })
  T.eq({ spare.gold, spare.commendations }, { plain.gold, plain.commendations })
  T.eq({ spare.gold, spare.commendations }, { 25 * 3 + 5 * 10, 12 + 2 })
  T.ok(G.releaseCreatures(db, { b }))
  T.eq(p.commendations, 14)
  local ok, why = G.releaseCreatures(db, { a })
  T.eq({ ok, why }, { false, "releaseLast" })
  T.ok(p.collection[a] and p.collection[o1])
end)

T.test("the event's 'yours' holds with spare copies and after releasing one", function()
  local db, p = newDb()
  T.eq(P.lineEntry(p, "elder_stormbrow"), nil)
  local first = P.addCreature(p, "elder_stormbrow")
  -- A second win's drop: #74 keeps it as a spare and still unlocks the owned entry's next awakening.
  P.recruit(p, "elder_stormbrow", 7)
  local n = 0
  for _, e in pairs(p.collection) do if e.key == "elder_stormbrow" then n = n + 1 end end
  T.eq(n, 2)
  T.eq(P.lineEntry(p, "elder_stormbrow").uid, first)
  local spare
  for uid, e in pairs(p.collection) do if e.key == "elder_stormbrow" and uid ~= first then spare = uid end end
  T.ok(G.releaseCreatures(db, { first }))
  T.eq(P.lineEntry(p, "elder_stormbrow").uid, spare)
end)

------------------------------------------------------------------------ spare copies do not count twice

T.test("spare copies do not move the Book's counts or the own-N Feats", function()
  local db, p = newDb()
  P.addCreature(p, "harvest_golem")
  local before = ns.Book.counts(p)
  local feat = featProgress(db, "owned10")
  for _ = 1, 4 do P.addCreature(p, "harvest_golem") end
  T.eq(ns.Book.counts(p), before)
  T.eq(featProgress(db, "owned10"), feat)
  -- Nine spares and one more creature never earn "Own 10 Book entries" on a Welcome back.
  for _ = 1, 9 do P.addCreature(p, "defias_pillager") end
  p.feats = nil
  local events = {}
  ns.Feats.commit(db, events, true, TUESDAY)
  T.ok(not (p.feats or {}).owned10, "ten copies are not ten creatures")
end)

T.test("a spare copy of a branch base keeps the branch not taken settled in the Book", function()
  local db, p = newDb()
  local base
  for key, c in pairs(ns.Creatures) do
    if type(c.evolutionChoices) == "table" and #c.evolutionChoices == 2 and (not base or key < base) then base = key end
  end
  local taken, other = ns.Creatures[base].evolutionChoices[1], ns.Creatures[base].evolutionChoices[2]
  P.addCreature(p, taken)
  T.eq(ns.Book.state(p, other), "branch")
  local owned = ns.Book.counts(p).owned
  P.addCreature(p, base)
  T.eq(ns.Book.state(p, other), "branch")
  T.eq(ns.Book.counts(p).owned, owned)
  -- Evolving the spare into the other form makes it owned outright; the count stays.
  P.addCreature(p, other)
  T.eq(ns.Book.state(p, other), "owned")
  T.eq(ns.Book.counts(p).owned, owned)
end)

T.test("two copies evolved into the same form are one 'different creature' for the evolve Feats", function()
  local db, p = newDb()
  local form
  for key, c in pairs(ns.Creatures) do if c.evolvedFrom and not c.retired and (not form or key < form) then form = key end end
  P.addCreature(p, form)
  local one = featProgress(db, "evolve5")
  P.addCreature(p, form)
  T.eq(featProgress(db, "evolve5"), one)
end)

T.test("the Rank conversion of an old save counts creature lines, not copies", function()
  local function convert(copies)
    local db, p = newDb()
    for _ = 1, copies do P.addCreature(p, "timber_wolf") end
    for _, e in pairs(p.collection) do e.level = 10 end
    p.adventurerRank = nil
    G.init(db)
    return p.adventurerRank.xp
  end
  T.eq(convert(4), convert(1))
end)
