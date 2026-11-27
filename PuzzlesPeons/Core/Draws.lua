local ADDON, ns = ...
-- Recruit draws: spend Candles on one random creature from a fixed pool. Pure, and a commit layer like
-- Core/Game and Core/Economy: Draws.draw changes db synchronously and returns an event log, and a
-- refusal returns false plus a reason and changes nothing (no Candle spent, no random number drawn).
--
-- The pool is every creature an enemy can drop, of 2 stars or more, in its base form. Left out on
-- purpose: 1-star creatures (they drop freely in the first dungeons, so a Candle would be wasted on
-- them), starter-only creatures and the contract-only ones (contracts are their source), evolved forms
-- (evolution is theirs) and retired creatures. Draws.pool() is the one place that decides this; the
-- draw screen lists what it returns and the roll picks from the same list, so shown and real odds
-- cannot drift apart.
--
-- #106, prefer unowned: the rarity roll and the pity are the same for everyone. The creature is then picked
-- evenly among the player's unowned creatures of that rarity (by creature line, as duplicates are counted), or
-- among all of them once every one is owned. Draws.pool(profile) gives those per-player odds; Draws.pool() with
-- no profile is the whole catalogue at its plain rates (tests and tools).
--
-- #106, the pool grows with progress: a creature joins a profile's pool once a place it drops in is open (a dungeon's
-- recruits join when the dungeon opens; Profile.isUnlocked decides), so an endgame boss is not drawn in the first
-- hour. A rarity with no creature in the pool yet gives its share to the others: while no 3-star is in, a 3-star roll
-- gives a 2-star, and the pity keeps counting (held at its last tick), so the first 3-star comes as soon as one joins.
--
-- State lives in db.profile.draws (optional, nil until the first draw): { rng, pity, count }.
--   rng    the generator's state (ns.RNG), saved after every draw, so a /reload cannot re-roll
--   pity   draws since the last 3-star; at Draws.PITY - 1 the next draw is a certain 3-star
--   count  draws made

local Draws = {}
ns.Draws = Draws

local floor = math.floor

-- The chance of each rarity; creatures of one rarity share it equally.
Draws.RATES = { [3] = 0.10, [2] = 0.90 }
Draws.TOP = 3          -- the rarity the pity guarantees
Draws.PITY = 15        -- a 3-star at the latest on this draw after the last one

function Draws.price()
  return ns.Economy.PRICE.draw
end

-- Can a draw give this creature?
function Draws.eligible(key)
  local c = ns.Creatures and ns.Creatures[key]
  -- #73: a holiday event's recruit (`limited`) comes only with its event, never from a draw.
  if not c or c.retired or c.contractOnly or c.evolvedFrom or c.limited then return false end
  if not Draws.RATES[c.rarity or 1] then return false end
  for _, place in ipairs(ns.Book.appearances(key)) do
    if place.drop then return true end
  end
  return false
end

-- #106: is the creature in this profile's pool? It must be drawable and drop somewhere the profile has open.
function Draws.inPool(p, key)
  if not Draws.eligible(key) then return false end
  if type(p) ~= "table" or type(p.dungeons) ~= "table" then return false end
  for _, place in ipairs(ns.Book.appearances(key)) do
    if place.drop and ns.Profile.isUnlocked(p, place.dungeon) then return true end
  end
  return false
end

-- The creature lines a profile owns, by line root (Profile.recruit's test for a duplicate).
local function ownedLines(p)
  local out = {}
  if type(p) ~= "table" or type(p.collection) ~= "table" then return out end
  for _, e in pairs(p.collection) do
    if type(e) == "table" and type(e.key) == "string" then out[ns.Profile.lineRoot(e.key)] = true end
  end
  return out
end

-- The pool: { list = { { key, rarity, rate, owned } } (3-stars first, then by name), byRarity = { [r] = { keys } }
-- (sorted by key), candidates = { [r] = { keys } } (the keys the roll indexes: byRarity's unowned ones, or all of
-- them once none is unowned), rates = { [r] = chance }, locked = n (#106: drawable creatures not in the pool yet) }. A rarity with no creature gives its share to the others,
-- so the rates always add up to 1 (an empty pool has an empty list). `rate` is a creature's real chance on the next
-- draw: its rarity's share over the candidates, 0 for an owned creature while its rarity has an unowned one.
-- p: the profile whose odds these are (#106), or nil for the whole catalogue with no creature owned.
function Draws.pool(p)
  local owned = ownedLines(p)
  local byRarity, total, locked = {}, 0, 0
  for key in pairs(ns.Creatures or {}) do
    if p ~= nil and Draws.eligible(key) and not Draws.inPool(p, key) then
      locked = locked + 1 -- #106: its dungeon is not open yet
    elseif Draws.eligible(key) then
      local r = ns.Creatures[key].rarity
      byRarity[r] = byRarity[r] or {}
      table.insert(byRarity[r], key)
    end
  end
  local rarities, candidates, isCandidate = {}, {}, {}
  for r, keys in pairs(byRarity) do
    table.sort(keys)
    rarities[#rarities + 1] = r
    total = total + Draws.RATES[r]
    local fresh = {}
    for _, key in ipairs(keys) do if not owned[key] then fresh[#fresh + 1] = key end end
    candidates[r] = #fresh > 0 and fresh or keys
    for _, key in ipairs(candidates[r]) do isCandidate[key] = true end
  end
  table.sort(rarities, function(a, b) return a > b end)
  local rates, list = {}, {}
  for _, r in ipairs(rarities) do
    rates[r] = Draws.RATES[r] / total
    for _, key in ipairs(byRarity[r]) do
      list[#list + 1] = { key = key, rarity = r, rate = isCandidate[key] and rates[r] / #candidates[r] or 0,
        owned = owned[key] or nil }
    end
  end
  table.sort(list, function(a, b)
    if a.rarity ~= b.rarity then return a.rarity > b.rarity end
    local an, bn = ns.Creatures[a.key].name, ns.Creatures[b.key].name
    if an ~= bn then return an < bn end
    return a.key < b.key
  end)
  return { list = list, byRarity = byRarity, candidates = candidates, rates = rates, rarities = rarities, locked = locked }
end

-- Cleans saved draw state in place. nil for anything that is not a table (nil = no draw yet).
function Draws.repair(d)
  if type(d) ~= "table" then return nil end
  local rng = tonumber(d.rng)
  d.rng = (rng and rng == rng and rng >= 1) and rng or nil
  local pity = floor(tonumber(d.pity) or 0)
  if pity ~= pity or pity < 0 then pity = 0 end
  if pity > Draws.PITY - 1 then pity = Draws.PITY - 1 end
  d.pity = pity
  local count = floor(tonumber(d.count) or 0)
  d.count = (count == count and count > 0) and count or 0
  d.reveal = Draws.repairReveal(d.reveal)
  return d
end

-- d.reveal (#55, optional, written by the UI): the last draw's result while its show waits to be dismissed, so a
-- show cut short by a close, combat or /reload opens on its last frame. Presentation only: no rule reads it.
-- { count, key, rarity, pity, recruit = { the recruit event's plain fields } }. Anything else is dropped.
function Draws.repairReveal(r)
  if type(r) ~= "table" or type(r.key) ~= "string" or not (ns.Creatures and ns.Creatures[r.key]) then return nil end
  local rarity, count = tonumber(r.rarity), tonumber(r.count)
  if not rarity or rarity ~= rarity or not count or count ~= count or type(r.recruit) ~= "table" then return nil end
  local rec = {}
  for k, v in pairs(r.recruit) do
    local t = type(v)
    if type(k) == "string" and (t == "string" or t == "number" or t == "boolean") then rec[k] = v end
  end
  return { count = floor(count), key = r.key, rarity = floor(rarity), pity = r.pity == true or nil, recruit = rec }
end

-- Presentation (#55): whether a 3-star's capsule starts silver and turns gold on screen. Decided by the draw's
-- count, never by chance, so a skip or a reload shows the same capsule: about one 3-star in three. A 2-star never
-- teases (a shaking capsule always means gold).
function Draws.teases(count, rarity)
  return (tonumber(rarity) or 0) >= Draws.TOP and floor(tonumber(count) or 0) % 3 == 0
end

local function state(db)
  local p = type(db) == "table" and db.profile or nil
  if type(p) ~= "table" then return nil end
  return type(p.draws) == "table" and p.draws or nil
end

-- What the draw screen shows: { price, balance, affordable, count, pity, pityAt, guaranteedIn, pool, topInPool }.
-- guaranteedIn: a 3-star is certain within this many draws from now (1 = the next draw). topInPool (#106): false while
-- no 3-star is in the profile's pool, when the pity cannot give one.
function Draws.info(db)
  local d = state(db)
  local pity = d and d.pity or 0
  local price = Draws.price()
  local balance = ns.Economy.balance(db)
  local pool = Draws.pool(db.profile) -- #106: its odds and its gate
  return { price = price, balance = balance, affordable = balance >= price, count = d and d.count or 0,
    pity = pity, pityAt = Draws.PITY, guaranteedIn = Draws.PITY - pity, pool = pool,
    topInPool = pool.byRarity[Draws.TOP] ~= nil }
end

-- One roll: a rarity by the rates (or the guaranteed one), then a creature of that rarity's candidates (#106: the
-- unowned ones while there are any). Always two random numbers, so the stream does not depend on whether the pity
-- fired or how many candidates there are.
local function roll(pool, rng, forced)
  local x = rng:float()
  local rarity = pool.rarities[#pool.rarities]
  local acc = 0
  for _, r in ipairs(pool.rarities) do
    acc = acc + pool.rates[r]
    if x < acc then rarity = r break end
  end
  if forced and pool.byRarity[forced] then rarity = forced end
  local keys = (pool.candidates and pool.candidates[rarity]) or pool.byRarity[rarity]
  return keys[rng:int(1, #keys)], rarity
end
Draws._roll = roll

-- Makes one draw. now: the clock for the ledger (optional). seed: only used to start the generator on the
-- very first draw (the UI passes the time); without one it is derived from the profile.
-- Returns true, events: the spend ({ type = "currencySpend", ... }), then
--   { type = "draw", key, rarity, pity = true|nil, price, balance, count, guaranteedIn }
--   { type = "recruit", uid, key, duplicate, skill, gold?, cdFrom?, cdTo?, awokenFrom?, awokenTo?, awakening?, draw = true }
-- or false, "noProfile" | "noStarter" | "emptyPool" | "funds".
function Draws.draw(db, now, seed)
  local p = type(db) == "table" and db.profile or nil
  if type(p) ~= "table" then return false, "noProfile" end
  if not p.starter then return false, "noStarter" end
  local pool = Draws.pool(p) -- #106: this player's odds
  if #pool.list == 0 then return false, "emptyPool" end
  local price = Draws.price()
  if not ns.Economy.canAfford(db, price) then return false, "funds" end

  local d = Draws.repair(p.draws) or { pity = 0, count = 0 }
  local ok, spent = ns.Economy.spend(db, price, "Recruit draw", now)
  if not ok then return false, spent end
  p.draws = d
  local rng = ns.RNG.new(d.rng or seed or ns.RNG.seedFrom("draw", p.nextUid, p.nextRunId, p.gold, p.starter))
  local forced = d.pity >= Draws.PITY - 1 and pool.byRarity[Draws.TOP] and Draws.TOP or nil
  local key, rarity = roll(pool, rng, forced)
  d.rng = rng.state
  d.count = d.count + 1
  -- #106: with no 3-star in the pool the count keeps going, held at the last tick, so one comes as soon as it joins.
  d.pity = rarity >= Draws.TOP and 0 or math.min(d.pity + 1, Draws.PITY - 1)

  local r = ns.Profile.recruit(p, key, "draw")
  -- Only Candle draws exchange a full-skill duplicate's ordinary gold for a material.
  -- This stays inside this commit, before any event or presentation can observe the reward.
  if r.gold and r.gold > 0 then
    p.gold = p.gold - r.gold; r.gold = nil
    local item = ns.Progression.upgradeMaterial(key)
    ns.Game.grantMaterial(db, item, 1)
    r.material, r.materialCount = item, 1
  end
  local events = {}
  for i = 1, #spent do events[#events + 1] = spent[i] end
  events[#events + 1] = { type = "draw", key = key, rarity = rarity, pity = forced and true or nil, price = price,
    balance = ns.Economy.balance(db), count = d.count, guaranteedIn = Draws.PITY - d.pity }
  events[#events + 1] = { type = "recruit", uid = r.uid, key = key, duplicate = r.duplicate, skill = r.skill,
    gold = r.gold, material = r.material, materialCount = r.materialCount,
    cdFrom = r.cdFrom, cdTo = r.cdTo, awokenFrom = r.awokenFrom, awokenTo = r.awokenTo, awakening = r.awakening,
    draw = true }
  ns.Feats.commit(db, events, nil, now)
  return true, events
end
