local ADDON, ns = ...
-- Tomes of Knowledge (#87): XP fodder for the bench, and what feeds the late sinks. Pure.
--
-- A tome (Content/Tomes.lua: minor 2,000 XP, greater 10,000, grand 50,000) is an item in profile.items. Team's Tomes panel
-- feeds them to any creature, bench creatures included: Game.feedTomes commits the XP in one go (Progression.addXp, so a level
-- up and the cap behave as for run XP) and returns one event. XP past the cap is never spent: feeding takes only the tomes a
-- creature can use, and a creature at its cap takes none.
--
-- Where they come from (each one a few a week, so tomes help the bench catch up without shortening the chain, DESIGN.md
-- "Tomes of Knowledge"):
--   * the Darkmoon Faire (Sunday daily): a Greater Tome on the first win of the day on the Greater tier, a Grand Tome in
--     the Faire's own week, from Rank OPEN_RANK (Tomes.faireItems; the Lesser tier pays none, a tome would be many levels at
--     the early curve);
--   * the Bounty Board: a Minor Tome for each poster, and a Greater Tome when the last of the week's three is done
--     (Tomes.bountyPrizes), from Adventurer Rank OPEN_RANK;
--   * the Quartermaster, for Commendations, a rank tier each, a few a week (Content/Quartermaster.lua, Core/Commendations.lua);
--   * rarely a drop on a repeat clear of a dungeon at or above DROP_LEVEL (Tomes.roll, a stream of its own: run.tomeRng);
--   * the Scribe: SCRIBE_ESSENCES essences of the colour you hold most make a Minor Tome, SCRIBE_WEEKLY a week (Game.scribeTome).
-- Every grant is capped at HOLD_MAX of a kind; a grant past it is lost and never listed.

local Tomes = {}
ns.Tomes = Tomes

local floor = math.floor

Tomes.HOLD_MAX = 999
Tomes.OPEN_RANK = 50          -- Adventurer Rank (about hour 10, the chain's last stretch) at which the Faire's and bounties' tomes, the Scribe
                              -- and the Quartermaster's first tier open
Tomes.DROP_LEVEL = 24         -- a repeat clear of a dungeon recommended at this level or above can drop one
Tomes.DROP_CHANCE = 0.006     -- per cleared floor
Tomes.SCRIBE_ESSENCES = 25    -- essences (of the colour held most) for one Minor Tome
Tomes.SCRIBE_WEEKLY = 3       -- Minor Tomes the Scribe makes in a week (the week of the Quartermaster: Tuesday reset)
-- Which tome a drop is, by the level of the dungeon: the rows are { from level, { tome, weight } ... }, the last row that fits.
Tomes.DROP_TABLE = {
  { 24, { { "tome_minor", 90 }, { "tome_greater", 10 } } },
  { 30, { { "tome_minor", 75 }, { "tome_greater", 25 } } },   -- a Grand Tome never drops: the Faire's week and the Quartermaster
}
-- The Faire's prize: [tier] = tome on the day's first win; [faire week] replaces it in the Faire's own week.
Tomes.FAIRE_PRIZE = { greater = "tome_greater" }
Tomes.FAIRE_WEEK_PRIZE = { greater = "tome_grand" }

------------------------------------------------------------------------ the items

function Tomes.order() return ns.TomeOrder or {} end
function Tomes.isTome(key)
  local it = ns.Items and ns.Items[key]
  return type(key) == "string" and it ~= nil and it.kind == "tome"
end
function Tomes.xp(key)
  local it = Tomes.isTome(key) and ns.Items[key] or nil
  return it and floor(tonumber(it.xp) or 0) or 0
end

local function items(p) return type(p) == "table" and type(p.items) == "table" and p.items or {} end
function Tomes.held(p, key)
  local n = tonumber(items(p)[key])
  return n and n == n and n > 0 and n < math.huge and floor(n) or 0
end
-- All the tomes held, and the XP they are worth.
function Tomes.total(p)
  local n, xp = 0, 0
  for _, key in ipairs(Tomes.order()) do
    local h = Tomes.held(p, key)
    n, xp = n + h, xp + h * Tomes.xp(key)
  end
  return n, xp
end

-- Adds `count` of a tome, up to HOLD_MAX. Returns how many were added (0 for a full stack or an unknown key).
function Tomes.grant(p, key, count)
  if not Tomes.isTome(key) or type(p.items) ~= "table" then return 0 end
  count = floor(tonumber(count) or 1)
  local have = Tomes.held(p, key)
  local add = math.max(0, math.min(count, Tomes.HOLD_MAX - have))
  if add > 0 then p.items[key] = have + add end
  return add
end

-- Save repair: a stack is a whole number from 1 to HOLD_MAX or absent; the Scribe's and the Faire's counters are
-- plain numbers or absent.
function Tomes.repair(p)
  if type(p.items) == "table" then
    for key, item in pairs(ns.Items or {}) do
      if item.kind == "tome" and p.items[key] ~= nil then
        local n = tonumber(p.items[key])
        n = n and n == n and n < math.huge and math.min(Tomes.HOLD_MAX, math.max(0, floor(n))) or 0
        p.items[key] = n > 0 and n or nil
      end
    end
  end
  if p.faireTomeDay ~= nil then
    local d = tonumber(p.faireTomeDay)
    p.faireTomeDay = d and d == d and d > 0 and d < math.huge and floor(d) or nil
  end
  if p.scribed ~= nil then
    local s = p.scribed
    if type(s) ~= "table" then p.scribed = nil
    else
      local w, n = tonumber(s.week), tonumber(s.count)
      if not (w and n and w == floor(w) and n >= 1 and n < math.huge) then p.scribed = nil
      else p.scribed = { week = w, count = floor(n) } end
    end
  end
end

-- The Adventurer Rank the profile has (1 for a profile with none).
function Tomes.rank(p)
  local ok, s = pcall(ns.Rank.summary, p)
  return ok and type(s) == "table" and tonumber(s.rank) or 1
end
function Tomes.isOpen(p) return Tomes.rank(p) >= Tomes.OPEN_RANK end

------------------------------------------------------------------------ feeding

-- XP a creature still takes before its cap (what is left of this level's, and every level after it).
function Tomes.xpToCap(entry)
  local P = ns.Progression
  local cap, level = P.levelCap(entry), entry.level or 1
  if level >= cap then return 0 end
  local need = -(tonumber(entry.xp) or 0)
  for l = level, cap - 1 do need = need + P.xpToNext(l) end
  return math.max(0, need)
end

-- What feeding `count` of a tome to a creature does: { tome, count, xp, from, to, levels, held, max, wasted } or nil, why.
-- count = nil asks for as many as the creature can use (and you hold). `max` is how many it could use at most.
-- Reasons: "inRun" | "unknown" | "unknownTome" | "noTome" | "maxLevel".
function Tomes.quote(db, uid, key, count)
  if db.run then return nil, "inRun" end
  local e = db.profile.collection[uid]
  if not e or not ns.Creatures[e.key] then return nil, "unknown" end
  if not Tomes.isTome(key) then return nil, "unknownTome" end
  local held = Tomes.held(db.profile, key)
  if held < 1 then return nil, "noTome" end
  local toCap, each = Tomes.xpToCap(e), Tomes.xp(key)
  if toCap <= 0 or each <= 0 then return nil, "maxLevel" end
  local max = math.ceil(toCap / each)
  local n = math.min(max, held, count and math.max(1, floor(count)) or held)
  local copy = { key = e.key, level = e.level, xp = e.xp, limitBreak = e.limitBreak }
  ns.Progression.addXp(copy, n * each)
  return { tome = key, count = n, xp = n * each, from = e.level, to = copy.level, levels = copy.level - e.level,
    held = held, max = max, wasted = math.max(0, n * each - toCap) }
end

-- Feeds tomes to a creature (any in the collection, a team member or not). One commit: the tomes leave the bag and the XP
-- goes in. Returns true, { { type = "tomeFeed", uid, key, tome, count, xp, from, level, levels, wasted } } or false, why.
function ns.Game.feedTomes(db, uid, key, count)
  local q, why = Tomes.quote(db, uid, key, count)
  if not q then return false, why end
  local p = db.profile
  local e = p.collection[uid]
  p.items[key] = Tomes.held(p, key) - q.count
  if p.items[key] < 1 then p.items[key] = nil end
  ns.Progression.addXp(e, q.xp)
  return true, { { type = "tomeFeed", uid = uid, key = e.key, tome = key, count = q.count, xp = q.xp, from = q.from,
    level = e.level, levels = e.level - q.from, wasted = q.wasted } }
end

------------------------------------------------------------------------ drops

-- The level a run is tuned at: its stage's recommended level, or the Heroic's.
function Tomes.runLevel(run)
  local d = type(run) == "table" and ns.Dungeons and ns.Dungeons[run.dungeon]
  if not d then return 0 end
  if run.heroic and type(d.heroic) == "table" and d.heroic.recommended then return d.heroic.recommended end
  local s = ns.Stages and ns.Stages.ofRun(run)
  return tonumber(s and s.recommended) or tonumber(d.recommended) or 0
end

-- Called once for each cleared floor, like materials and latent tokens: a repeat clear (materialEligible) of a dungeon at
-- or above DROP_LEVEL. Its own stream (run.tomeRng), so it never moves combat, recruit, material, latent or idol numbers.
-- Returns the tome key or nil.
function Tomes.roll(run)
  if run.materialEligible ~= true then return nil end
  local level = Tomes.runLevel(run)
  if level < Tomes.DROP_LEVEL then return nil end
  local rng = ns.RNG.new(run.tomeRng or ns.RNG.seedFrom("tomes", ns.Util.fmtInt(run.seed or 1)))
  local key
  if rng:float() < Tomes.DROP_CHANCE then
    local row
    for _, r in ipairs(Tomes.DROP_TABLE) do if level >= r[1] then row = r[2] end end
    local total = 0
    for _, w in ipairs(row) do total = total + w[2] end
    local x = rng:int(1, total)
    for _, w in ipairs(row) do
      if x <= w[2] then key = w[1]; break end
      x = x - w[2]
    end
  end
  run.tomeRng = rng.state
  return key
end

-- The Darkmoon Faire's prize for this win (a list of tome keys, possibly empty), once a day: the first win of the day on a
-- tier that has one. Records the day, so call it once, on a victory, inside the run's commit.
function Tomes.faireItems(db, run)
  local d = type(run) == "table" and type(run.daily) == "table" and run.daily or nil
  if not (d and d.key == "darkmoon_faire" and d.day) then return {} end
  local p = db.profile
  if not Tomes.isOpen(p) or p.faireTomeDay == d.day then return {} end
  local key = (d.faire and Tomes.FAIRE_WEEK_PRIZE or Tomes.FAIRE_PRIZE)[d.tier or ""]
  if not key then return {} end
  p.faireTomeDay = d.day
  return { key }
end

-- A bounty poster's prize (called as it pays): a Minor Tome from OPEN_RANK, and a Greater Tome when it is the last of the
-- board's three. Grants them and returns the keys that were added.
function Tomes.bountyPrizes(db, board)
  local p, out = db.profile, {}
  if not Tomes.isOpen(p) then return out end
  if Tomes.grant(p, "tome_minor", 1) > 0 then out[#out + 1] = "tome_minor" end
  local done = 0
  for _, row in ipairs(type(board) == "table" and board.rows or {}) do
    local spec = ns.Bounties.definition(row.id)
    if spec and row.progress >= spec.need then done = done + 1 end
  end
  if done >= (ns.Bounties.COUNT or 3) and Tomes.grant(p, "tome_greater", 1) > 0 then out[#out + 1] = "tome_greater" end
  return out
end

------------------------------------------------------------------------ the Scribe

-- The Scribe: SCRIBE_ESSENCES essences of the colour held most (ties in ns.MaterialOrder) make one Minor Tome, up to
-- SCRIBE_WEEKLY a week. Game.scribeQuote(db, now) -> { open, rank, left, week, essence, have, cost, max } (max = how many
-- the essences held and the week allow); Game.scribeTome(db, now, count) -> true, { { type = "scribe", count, essence,
-- essences, held } } or false, "inRun" | "tomeRank" | "noClock" | "scribeWeek" | "missingMaterial" | "full".
local function weekOf(now)
  return ns.Commendations and ns.Commendations.week(now) or nil
end
local function scribedThisWeek(p, week)
  local s = p.scribed
  return type(s) == "table" and s.week == week and s.count or 0
end
-- How many tomes the essences held make, taking the colour held most each time (the loop Game.scribeTome runs).
local function essenceTomes(p, limit)
  local have = {}
  for _, item in ipairs(ns.MaterialOrder or {}) do have[item] = math.max(0, floor(tonumber(p.items[item]) or 0)) end
  local n = 0
  while n < limit do
    local best, most = nil, 0
    for _, item in ipairs(ns.MaterialOrder or {}) do
      if have[item] > most then best, most = item, have[item] end
    end
    if not best or most < Tomes.SCRIBE_ESSENCES then break end
    have[best] = have[best] - Tomes.SCRIBE_ESSENCES
    n = n + 1
  end
  return n
end
function ns.Game.scribeQuote(db, now)
  local p = db.profile
  local week = weekOf(now)
  local item = ns.Progression.plusMaterial(p)
  local have = item and (tonumber(p.items[item]) or 0) or 0
  local left = week and math.max(0, Tomes.SCRIBE_WEEKLY - scribedThisWeek(p, week)) or 0
  local makeable = essenceTomes(p, math.min(left, math.max(0, Tomes.HOLD_MAX - Tomes.held(p, "tome_minor"))))
  return { open = Tomes.isOpen(p), rank = Tomes.rank(p), left = left, week = week, essence = item, have = have,
    cost = Tomes.SCRIBE_ESSENCES, max = makeable }
end
function ns.Game.scribeTome(db, now, count)
  if db.run then return false, "inRun" end
  local p = db.profile
  if not Tomes.isOpen(p) then return false, "tomeRank" end
  local week = weekOf(now)
  if not week then return false, "noClock" end
  local q = ns.Game.scribeQuote(db, now)
  if q.left < 1 then return false, "scribeWeek" end
  if Tomes.held(p, "tome_minor") >= Tomes.HOLD_MAX then return false, "full" end
  local want = count and math.max(1, floor(count)) or 1
  local n, spent, first = 0, 0, nil
  while n < want and n < q.left and Tomes.held(p, "tome_minor") < Tomes.HOLD_MAX do
    local item = ns.Progression.plusMaterial(p)
    if not item or (tonumber(p.items[item]) or 0) < Tomes.SCRIBE_ESSENCES then break end
    p.items[item] = p.items[item] - Tomes.SCRIBE_ESSENCES
    first = first or item
    Tomes.grant(p, "tome_minor", 1)
    n, spent = n + 1, spent + Tomes.SCRIBE_ESSENCES
  end
  if n < 1 then return false, "missingMaterial" end
  p.scribed = { week = week, count = scribedThisWeek(p, week) + n }
  return true, { { type = "scribe", count = n, essence = first, essences = spent, held = Tomes.held(p, "tome_minor") } }
end

------------------------------------------------------------------------ the Quartermaster's row kind

-- A Quartermaster row of kind "tome" sells one tome (Core/Commendations.lua: rank, weekly stock and price are its own).
ns.Shop.register("tome", {
  describe = function(row)
    local it = ns.Items and ns.Items[row.item]
    return { name = it and it.name or tostring(row.item), icon = it and it.icon or nil, detail = "Feed it to any creature." }
  end,
  have = function(db, row) return Tomes.held(db.profile, row.item) end,
  check = function(db, row)
    if not Tomes.isTome(row.item) then return false, "unknown" end
    if Tomes.held(db.profile, row.item) >= Tomes.HOLD_MAX then return false, "full" end
    return true
  end,
  grant = function(db, row) Tomes.grant(db.profile, row.item, 1) end,
})
