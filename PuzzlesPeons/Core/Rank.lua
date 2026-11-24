local ADDON, ns = ...
-- Account progression and Rested. Epoch seconds come from the session owner.
local Rank = {}
ns.Rank = Rank

local floor, min, max = math.floor, math.min, math.max
local REST_RUN = 8 * 3600
local REST_CAP = 3 * REST_RUN
local XP_MAX = 1000000000

local milestones = {
  { rank = 5, candles = 1 },
  { rank = 10, candles = 1, teams = 1 },
  { rank = 15, candles = 1 },
  { rank = 20, candles = 1, supplies = 1 },
  { rank = 25, candles = 1 },
  { rank = 30, candles = 1, teams = 1 },
  { rank = 40, candles = 1 },
  { rank = 50, candles = 1 },
  { rank = 65, candles = 1 },
  { rank = 80, candles = 1 },
  { rank = 100, candles = 1 },
}
-- Read-only for the docs test that totals the one-time Candles (tests/stages_test.lua, DESIGN.md "Candles").
Rank.MILESTONES = milestones

local function integer(value, cap)
  local n = tonumber(value)
  if not n or n ~= n or n <= 0 or n == math.huge then return 0 end
  return min(floor(n), cap)
end

local function timestamp(value)
  local n = tonumber(value)
  if n and n > 0 and n < math.huge then return n + 0.0 end
end

function Rank.threshold(rank)
  local n = rank - 1
  return n * (50 + 6 * (n - 1))
end

local function levelAt(xp)
  return 1 + floor((math.sqrt(44 * 44 + 24.0 * xp) - 44) / 12)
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

-- Called after the profile's old progress and Candle ledger are repaired.
-- Writing the converted XP and the aggregate grant together makes reloads idempotent.
function Rank.repair(p)
  local r = p.adventurerRank
  if type(r) ~= "table" then
    r = { xp = legacyXp(p), rest = 0 }
    p.adventurerRank = r
    local rank = level(p)
    ns.Economy.grantRank(p, "rankWelcome", unlocks(1, rank).candles, rank)
  else
    r.xp = integer(r.xp, XP_MAX)
    r.rest = integer(r.rest, REST_CAP)
    r.awaySince = timestamp(r.awaySince)
  end
end

function Rank.logout(db, now)
  local r = db.profile.adventurerRank
  if r then r.awaySince = timestamp(now) end
end

function Rank.login(db, now)
  local r, t = db.profile.adventurerRank, timestamp(now)
  if not r or not r.awaySince or not t then return end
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
