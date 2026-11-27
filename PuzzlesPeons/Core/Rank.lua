local ADDON, ns = ...
-- Account progression and Rested. Epoch seconds come from the session owner.
local Rank = {}
ns.Rank = Rank

local floor, min, max = math.floor, math.min, math.max
local REST_RUN = 8 * 3600
local REST_CAP = 3 * REST_RUN
local XP_MAX = 100000000000 -- #83: room for any v12 total converted onto the steeper curve (1e9 old EXP is about 1.5e10 new)

-- #83: re-timed for the steeper curve, so the milestones spread over the long game (the #78 economy model reaches rank 10
-- in the first hour, 30 near hour 5, 50 near hour 10, 60 near hour 13 and 80 near hour 19). The slot milestones keep their
-- ranks (10, 20, 30), so no save loses a slot; the Candle milestones that sat at 65, 80 and 100 moved down to 60, 70 and 80,
-- each to a rank at or below its old one. A save converted at rank R is paid once for the milestones at or under R that it
-- had not reached on the old table (Rank.convertV12, `owed`), so each of the 11 Candles still pays exactly once.
local milestones = {
  { rank = 5, candles = 1 },
  { rank = 10, candles = 1, teams = 1 },
  { rank = 15, candles = 1 },
  { rank = 20, candles = 1, supplies = 1 },
  { rank = 25, candles = 1 },
  { rank = 30, candles = 1, teams = 1 },
  { rank = 40, candles = 1 },
  { rank = 50, candles = 1 },
  { rank = 60, candles = 1 },
  { rank = 70, candles = 1 },
  { rank = 80, candles = 1 },
}
-- Read-only for the docs test that totals the one-time Candles (tests/stages_test.lua, DESIGN.md "Candles").
Rank.MILESTONES = milestones
-- The milestone ranks before #83 (Candles only; the slot ranks did not move), for the v13 conversion.
Rank.MILESTONES_V12 = { 5, 10, 15, 20, 25, 30, 40, 50, 65, 80, 100 }

local function integer(value, cap)
  local n = tonumber(value)
  if not n or n ~= n or n <= 0 or n == math.huge then return 0 end
  return min(floor(n), cap)
end

local function timestamp(value)
  local n = tonumber(value)
  if n and n > 0 and n < math.huge then return n + 0.0 end
end

-- Total EXP for `rank` (#83): n x (50 + 90 x (n - 1)) with n = rank - 1, so rank r + 1 takes 180 x r - 130 more than r.
-- Rank 10 at 6,930, 20 at 31,730, 30 at 74,530, 50 at 214,130, 80 at 558,530 (before #83: n x (50 + 6 x (n - 1)), rank 100
-- at 63,162).
-- Float constants on purpose (as Core/RNG.lua's): Fengari's integers are 32-bit, and with integer ranks the product would
-- wrap past rank 4,884; as floats every product stays exact below 2^53.
Rank.STEP = 90.0
function Rank.threshold(rank)
  local n = rank - 1.0
  return n * (50.0 + Rank.STEP * (n - 1.0))
end

-- The rank a total of EXP reaches: the inverse of threshold, corrected for float rounding either way.
local function levelAt(xp)
  xp = math.max(0, tonumber(xp) or 0)
  local s = Rank.STEP
  local r = 1 + floor(((s - 50) + math.sqrt((s - 50) ^ 2 + 4 * s * xp)) / (2 * s))
  while r > 1 and Rank.threshold(r) > xp do r = r - 1 end
  while Rank.threshold(r + 1) <= xp do r = r + 1 end
  return r
end
Rank.levelAt = levelAt

-- The curve before #83 (save v12 and older): its threshold and inverse.
local function thresholdV12(rank)
  local n = rank - 1.0
  return n * (50.0 + 6.0 * (n - 1.0))
end
local function levelAtV12(xp)
  local r = 1 + floor((math.sqrt(44 * 44 + 24.0 * xp) - 44) / 12)
  while r > 1 and thresholdV12(r) > xp do r = r - 1 end
  while thresholdV12(r + 1) <= xp do r = r + 1 end
  return r
end
local function candlesUpTo(ranks, rank)
  local n = 0
  for _, m in ipairs(ranks) do if m <= rank then n = n + 1 end end
  return n
end
-- Converts EXP earned on the v12 curve to this one: the same rank and the same share of the way to the next.
-- Returns the new EXP, the rank, and the Candles owed for milestones the new table puts at or under that rank
-- that the old one did not (never negative: every milestone moved down or stayed).
function Rank.fromV12(xp)
  xp = math.max(0, math.min(XP_MAX, floor(tonumber(xp) or 0)))
  local rank = levelAtV12(xp)
  local lo, hi = thresholdV12(rank), thresholdV12(rank + 1)
  local share = (xp - lo) / (hi - lo)
  local newXp = Rank.threshold(rank) + floor(share * (Rank.threshold(rank + 1) - Rank.threshold(rank)))
  local ranks = {}
  for _, m in ipairs(milestones) do ranks[#ranks + 1] = m.rank end
  local owed = math.max(0, candlesUpTo(ranks, rank) - candlesUpTo(Rank.MILESTONES_V12, rank))
  return math.min(XP_MAX, newXp), rank, owed
end
-- Save v13 (Core/Save.lua): converts a saved rank record in place. Rank.repair pays what it owes.
function Rank.convertV12(r)
  if type(r) ~= "table" then return end
  local xp, _, owed = Rank.fromV12(r.xp)
  r.xp = xp
  r.owed = owed > 0 and owed or nil
end

local function level(p)
  return levelAt(p and p.adventurerRank and p.adventurerRank.xp or 0)
end

local function unlocks(from, to)
  local gains = { candles = 0, teams = 0, supplies = 0 }
  for _, m in ipairs(milestones) do
    if m.rank > to then break end
    if m.rank > from then
      gains.candles = gains.candles + m.candles
      gains.teams = gains.teams + (m.teams or 0)
      gains.supplies = gains.supplies + (m.supplies or 0)
    end
  end
  return gains
end

function Rank.slotBonus(p, kind)
  local rank, bonus = level(p), 0
  for _, m in ipairs(milestones) do
    if m.rank > rank then break end
    bonus = bonus + (m[kind] or 0)
  end
  return bonus
end

local function legacyXp(p)
  local xp, levels = 0, {}
  for key, record in pairs(p.dungeons) do
    if ns.Dungeons[key] then
      if record.clears > 0 then xp = xp + 650 end
      if (record.heroicClears or 0) > 0 then xp = xp + 350 end
    end
  end
  -- One level per creature line, its best copy's: #74's spare copies are not more creatures. (Saves from before #74
  -- held one entry per line, so their conversion is unchanged.)
  local best = {}
  for _, entry in pairs(p.collection) do
    if ns.Creatures[entry.key] then
      local line = ns.Profile.lineRoot(entry.key)
      best[line] = max(best[line] or 0, min(entry.level, ns.Progression.levelCap(entry)))
    end
  end
  for _, level in pairs(best) do levels[#levels + 1] = level end
  table.sort(levels, function(a, b) return a > b end)
  for i = 1, min(5, #levels) do xp = xp + 15 * (levels[i] - 1) end
  return xp + 30 * max(0, #levels - ns.Profile.TEAM_SIZE)
end

-- #100: the welcome-back grant is paid while the save loads, before the session has a clock (Game.init takes none), so
-- its ledger entry carries the last time the save saw and the Candle tooltip said "latest 14d ago" above it. The rank
-- record keeps the entry's serial (r.stamp) and Rank.login, the first call with a clock, writes the time it was paid.
local function welcome(r, event)
  if type(event) == "table" and tonumber(event.n) then r.stamp = floor(tonumber(event.n)) end
end

local function stampWelcome(p, n, t)
  local e = type(p.economy) == "table" and p.economy or nil
  local log = e and type(e.log) == "table" and e.log or {}
  for i = #log, 1, -1 do
    local entry = log[i]
    if type(entry) == "table" and entry.n == n then
      if entry.s == "rankWelcome" then entry.t = t end
      return
    end
  end
end

-- Called after the profile's old progress and Candle ledger are repaired.
-- Writing the converted XP and the aggregate grant together makes reloads idempotent.
function Rank.repair(p)
  local r = p.adventurerRank
  if type(r) ~= "table" then
    -- legacyXp is counted in the units of the curve it was written for (v12's); #83 moves it onto this one.
    r = { xp = (Rank.fromV12(legacyXp(p))), rest = 0 }
    p.adventurerRank = r
    local rank = level(p)
    welcome(r, ns.Economy.grantRank(p, "rankWelcome", unlocks(1, rank).candles, rank))
  else
    r.xp = integer(r.xp, XP_MAX)
    r.rest = integer(r.rest, REST_CAP)
    r.awaySince = timestamp(r.awaySince)
    local stamp = integer(r.stamp, 2147483647) -- #100: optional, the serial of the welcome entry to stamp
    r.stamp = stamp > 0 and stamp or nil
    -- #83 (save v13): the milestones that moved down to a converted rank pay once, here, with the welcome-back alert.
    local owed = integer(r.owed, #milestones)
    r.owed = nil
    if owed > 0 then
      local rank = level(p)
      welcome(r, ns.Economy.grantRank(p, "rankWelcome", owed, rank))
    end
  end
  -- Wave 8: a save migrated to v13 (Save.lua's marker) gets Rested runs, once. #100: all three (the cap), not one: the
  -- first review asked for a full Rested bar for a returning player, and a migrated save has been away the longest.
  if p.restWelcome ~= nil then
    if p.restWelcome == true then r.rest = REST_CAP end
    p.restWelcome = nil
  end
end

function Rank.logout(db, now)
  local r = db.profile.adventurerRank
  if r then r.awaySince = timestamp(now) end
end

function Rank.login(db, now)
  local r, t = db.profile.adventurerRank, timestamp(now)
  if not r or not t then return end
  -- #100: before the Rested check, which a save that never logged out (no awaySince) does not reach.
  if r.stamp then
    stampWelcome(db.profile, r.stamp, t)
    r.stamp = nil
  end
  if not r.awaySince then return end
  r.rest = min(REST_CAP, r.rest + max(0, floor(t - r.awaySince)))
  r.awaySince = nil
end

function Rank.summary(p)
  local r = p.adventurerRank
  local xp, rank = r and r.xp or 0, level(p)
  local upcoming
  for _, m in ipairs(milestones) do
    if m.rank > rank then upcoming = m; break end
  end
  return {
    rank = rank, xp = xp - Rank.threshold(rank), nextXp = Rank.threshold(rank + 1) - Rank.threshold(rank),
    restedRuns = floor((r and r.rest or 0) / REST_RUN), restCap = REST_CAP / REST_RUN, milestone = upcoming,
  }
end

-- Inside finishRun's claimed guard. Return the creature XP to use for team and camp.
function Rank.commit(db, rewards, after, now)
  local base = rewards.xp
  if base <= 0 or rewards.corrupt then return base end
  local p = db.profile
  local r = p.adventurerRank or { xp = 0, rest = 0 }
  p.adventurerRank = r
  local from = levelAt(r.xp)
  local rested = r.rest >= REST_RUN
  if rested then r.rest = r.rest - REST_RUN end
  local gained = min(XP_MAX - r.xp, rested and 2.0 * base or base)
  r.xp = r.xp + gained
  rewards.xp = base + (rested and floor(base / 2) or 0)
  local to = levelAt(r.xp)
  local gain = unlocks(from, to)
  if to > from then
    local grant = ns.Economy.grantRank(p, "rank", gain.candles, to, now)
    gain.candles = grant and grant.amount or 0
    if grant then after[#after + 1] = grant end
    after[#after + 1] = { type = "rankUp", from = from, rank = to, candles = gain.candles,
      teams = gain.teams, supplies = gain.supplies }
  end
  rewards.adventurerRank = { from = from, rank = to, xp = gained, rested = rested,
    candles = gain.candles, teams = gain.teams, supplies = gain.supplies }
  return rewards.xp
end
