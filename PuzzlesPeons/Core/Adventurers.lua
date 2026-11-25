local ADDON, ns = ...
-- Wandering adventurers (#62): three helpers anyone can borrow, so every team can always have a helper in slot 6.
-- Pure. Each is a creature the player has seen in the Book, at about the dungeon's recommended level, lent by a
-- named stranger. The three are drawn from the profile's own seed and the day the UI last stamped
-- (Game.adventurerDay), so they change once a day and a /reload never re-rolls them.
--
-- Contract (#61's picker reads it): ns.Helpers.adventurers(profile, dungeonKey[, opts]) returns a list of
-- Adventurers.COUNT records { key, level, skill, awoken, from = "<name>", source = "adventurer", id }, each one
-- that Helpers.sanitize returns unchanged (key, level, skill, awoken, from), so Game.startRun takes it as
-- opts.helper. opts.heroic = true pitches the levels at the Heroic's recommended level. A nil or unknown
-- dungeonKey means the furthest dungeon the profile has open.
--
-- The draw: every eligible creature gets a score from (seed, day, dungeon, creature) and the lowest three win
-- (rendezvous hashing). A creature seen later in the day only joins when its score beats one of the three, so the
-- list rarely changes within a day. Eligible: a base form (not an evolved one), not retired, known to this build,
-- seen, and able to reach within REACH levels of the recommended level. Too few of those: the seen base forms with the highest level caps
-- fill in, then the starter squads' creatures, so there are always three.

local Adv = {}
ns.Adventurers = Adv

local floor = math.floor

Adv.COUNT = 3
Adv.SOURCE = "adventurer"
Adv.DAY_MAX = 10000000 -- days since 1970 stay far below this for a few thousand years
Adv.REACH = 2          -- a creature whose level cap is this far under the recommended level still qualifies

-- The strangers who lend them. Plain ASCII, at most Helpers.NAME_MAX (28) characters, no "-" (a helper name
-- shows "-" as a space).
Adv.NAMES = {
  "Aldo Brightwater", "Mira Coppervein", "Tobin Marsh", "Hesk the Quiet", "Lysa Dunmore", "Garret Finch",
  "Ona Thistlefoot", "Brakka Stoneward", "Pell Underhill", "Sorrel Vane", "Dagny Frostbeard", "Corin Ashwood",
  "Ilsa Rookwell", "Merrit Hale", "Tamsin Reed", "Jory Kettle", "Vesna Thorn", "Bram Oakhollow", "Nell Grimsby",
  "Orin Saltmarsh", "Wyn Halloway", "Fenna Coalbrook", "Rusk the Lantern", "Edda Pinecrest",
}

local function validDay(day)
  day = tonumber(day)
  if not day or day ~= day or day < 0 or day >= Adv.DAY_MAX then return nil end
  return floor(day)
end

-- A clean { seed, day } or nil. A bad seed or day is dropped (the draw then falls back to the derived seed or day 0).
function Adv.repair(a)
  if type(a) ~= "table" then return nil end
  local seed = tonumber(a.seed)
  if not seed or seed ~= seed or seed < 1 or seed >= 2147483647 then seed = nil else seed = floor(seed) end
  local out = { seed = seed, day = validDay(a.day) }
  if out.seed == nil and out.day == nil then return nil end
  return out
end

-- Stamps the day on the profile (Game.adventurerDay is the only caller). The first stamp also fixes the seed:
-- `seed` when given, else one derived from the profile. Returns true, changed  or  false, "badDay".
function Adv.stamp(p, day, seed)
  day = validDay(day)
  if not day or type(p) ~= "table" then return false, "badDay" end
  local a = Adv.repair(p.adventurers) or {}
  local changed = a.day ~= day
  if not a.seed then
    a.seed = ns.RNG.new(tonumber(seed) or ns.RNG.seedFrom("adventurers", p.starter, p.nextUid, p.nextRunId)).state
  end
  a.day = day
  p.adventurers = a
  return true, changed
end

local function seedOf(p)
  local a = type(p) == "table" and Adv.repair(p.adventurers) or nil
  return (a and a.seed) or ns.RNG.seedFrom("adventurers", type(p) == "table" and p.starter or nil)
end

local function dayOf(p)
  local a = type(p) == "table" and Adv.repair(p.adventurers) or nil
  return (a and a.day) or 0
end

-- The furthest dungeon the profile has open, in ns.DungeonOrder (Elwynn when nothing else is).
local function frontier(p)
  local best = "elwynn"
  local dungeons = type(p) == "table" and type(p.dungeons) == "table" and p.dungeons or {}
  for _, k in ipairs(ns.DungeonOrder or {}) do
    local prog = dungeons[k]
    local d = ns.Dungeons[k]
    if d and not d.ranked and type(prog) == "table" and prog.unlocked == true then best = k end
  end
  return best
end

-- The level the three are pitched at: the dungeon's recommended level (its Heroic's with opts.heroic).
local function targetLevel(d, opts)
  local h = type(opts) == "table" and opts.heroic and type(d.heroic) == "table" and d.heroic or nil
  return math.max(1, floor(tonumber(h and h.recommended or d.recommended) or 1))
end

local function baseForm(key)
  local c = type(key) == "string" and ns.Creatures[key] or nil
  return c ~= nil and not c.retired and c.evolvedFrom == nil
end

-- The candidates in draw order (best first): eligible seen creatures, then the seen ones that cannot reach the
-- level (highest cap first), then the starter squads. Each list is ranked by its score; duplicates skipped.
local function candidates(p, level, score)
  local seen = type(p) == "table" and type(p.seen) == "table" and p.seen or {}
  local reach, short = {}, {}
  for key, v in pairs(seen) do
    if v == true and baseForm(key) then
      if ns.Creatures[key].maxLevel >= level - Adv.REACH then reach[#reach + 1] = key else short[#short + 1] = key end
    end
  end
  local function byScore(a, b)
    local sa, sb = score(a), score(b)
    if sa ~= sb then return sa < sb end
    return a < b
  end
  table.sort(reach, byScore)
  table.sort(short, function(a, b)
    local ca, cb = ns.Creatures[a].maxLevel, ns.Creatures[b].maxLevel
    if ca ~= cb then return ca > cb end
    return byScore(a, b)
  end)
  local starters = {}
  for _, s in ipairs(ns.Starters and ns.Starters.order or {}) do
    for _, key in ipairs(ns.Starters[s].members) do
      if baseForm(key) then starters[#starters + 1] = key end
    end
  end
  table.sort(starters, byScore)
  local out, used = {}, {}
  for _, list in ipairs({ reach, short, starters }) do
    for _, key in ipairs(list) do
      if not used[key] then used[key] = true; out[#out + 1] = key end
    end
  end
  return out
end

-- The day's adventurers for a dungeon (see the contract above). Never fewer than COUNT while the starter squads
-- exist.
function Adv.list(profile, dungeonKey, opts)
  if not (ns.Dungeons and ns.Dungeons[dungeonKey]) then dungeonKey = frontier(profile) end
  local d = ns.Dungeons[dungeonKey]
  if not d then return {} end
  local seed, day = seedOf(profile), dayOf(profile)
  local level = targetLevel(d, opts)
  local cache = {}
  local function score(key)
    local s = cache[key]
    if not s then s = ns.RNG.seedFrom(seed, day, dungeonKey, key); cache[key] = s end
    return s
  end
  local keys = candidates(profile, level, score)
  local out, names = {}, {}
  local P = ns.Progression
  for i = 1, math.min(Adv.COUNT, #keys) do
    local key = keys[i]
    local rng = ns.RNG.new(score(key))
    -- About the recommended level: one below to one above, inside the creature's cap.
    local lv = math.max(1, math.min(P.maxLevel(key), level + rng:int(-1, 1)))
    -- Skill level: up to half its cap. Awakenings: one per five recommended levels (none in Elwynn).
    local skill = rng:int(0, floor((P.skillCap(key) or 0) / 2))
    local awoken = math.min(ns.Awoken.max(key), floor(level / 5))
    -- A name not already used by this list: walk the name list from the drawn one.
    local n = rng:int(1, #Adv.NAMES)
    while names[n] do n = n % #Adv.NAMES + 1 end
    names[n] = true
    out[#out + 1] = { key = key, level = lv, skill = skill, awoken = awoken, from = Adv.NAMES[n],
      source = Adv.SOURCE, id = Adv.SOURCE .. ":" .. key }
  end
  return out
end

-- Wave 8: how well a helper's leader skill suits the profile's active team, read the way tools/sim/sim.lua's helperFit reads
-- it (the sim keeps its own copy, so its table stays put): for each member (the helper too), the product of the skill's ATK
-- and HP multipliers that reach it (a conditional one counted at its first tier, as if met), summed. Higher is better. The
-- helper question picks the best-fitting wandering adventurer with it when the last helper is not on offer (UI.Data).
function Adv.fit(profile, record)
  local rec = ns.Helpers and ns.Helpers.sanitize(record)
  local c = rec and ns.Creatures[rec.key]
  if not (c and ns.Run and ns.Run.teamMembers and ns.Skills) then return 0 end
  local def = ns.Leaders and ns.Leaders[c.leader]
  local ok, members = pcall(ns.Run.teamMembers, profile, nil, rec)
  if not ok or type(members) ~= "table" then return 0 end
  local total = 0
  for _, m in ipairs(members) do
    local v = 1
    for _, e in ipairs(def and def.effects or {}) do
      if e.kind == "stat" and ns.Skills.matches(e, m) then
        v = v * (e.atk or 1) * (e.hp or 1)
      elseif ns.Skills.CONDITIONAL[e.kind] and e.atk
        and ns.Skills.matches({ family = e.family, families = e.families, attr = e.forAttr }, m) then
        v = v * e.atk
      end
    end
    total = total + v
  end
  return total
end

if ns.Helpers then
  ns.Helpers.adventurers = Adv.list
  ns.Helpers.adventurerFit = Adv.fit
end
