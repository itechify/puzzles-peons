local ADDON, ns = ...
-- Score-ranked dungeons (Revision 9, #38). A victory in a dungeon whose content has `ranked` is scored from
-- the run's own numbers and sets a rank (Content/Dungeons.lua, `ranked.ranks`, highest first). Pure.
--
-- Score = speed + combos + damage + HP left, each a whole number of points:
--   speed   = max(0, SPEED_TURNS - turns) x SPEED_PER_TURN            (SPEED_TURNS or more turns: 0)
--   combos  = min(best combo in one move, COMBO_CAP) x COMBO_PER_COMBO
--   damage  = min(DAMAGE_CAP, floor(total damage dealt / DAMAGE_PER_POINT))
--   hp      = floor(HP_POINTS x HP left at the end / max HP)
-- The rank is the first rank in content whose `min` the score reaches.
--
-- Rewards are per profile: each rank pays its gold once, the first run that earns that rank
-- (profile.ranked[key].claimed[rank]). profile.ranked[key].best is the personal best score and .bestRank the
-- highest rank earned. Only Game's commit calls Ranked.record (it mutates the profile).
-- Premium currency (planned, not built): rank.premium is recorded in the result as a hook. Nothing grants it yet.
-- Guild sharing (#39): Ranked.share below is the one read a sharing feature needs.

local Ranked = {}
ns.Ranked = Ranked

Ranked.SPEED_TURNS = 24        -- turns at which the speed points run out
Ranked.SPEED_PER_TURN = 40     -- points per turn under SPEED_TURNS
Ranked.COMBO_CAP = 8           -- combos in one move beyond this count for nothing more
Ranked.COMBO_PER_COMBO = 80    -- points per combo in the best move
Ranked.DAMAGE_PER_POINT = 100  -- total damage per point
Ranked.DAMAGE_CAP = 400        -- most damage points
Ranked.HP_POINTS = 400         -- points for a team at full HP at the end

local function whole(x, low)
  x = math.floor(tonumber(x) or 0)
  if low and x < low then x = low end
  return x
end

-- Stats: { turns, bestCombo, totalDamage, hp, maxHp, continues? }. Returns parts and total.
function Ranked.parts(stats)
  stats = type(stats) == "table" and stats or {}
  local turns = whole(stats.turns, 0)
  local speed = math.max(0, Ranked.SPEED_TURNS - turns) * Ranked.SPEED_PER_TURN
  local combos = math.min(whole(stats.bestCombo, 0), Ranked.COMBO_CAP) * Ranked.COMBO_PER_COMBO
  local damage = math.min(Ranked.DAMAGE_CAP, math.floor(whole(stats.totalDamage, 0) / Ranked.DAMAGE_PER_POINT))
  local maxHp = whole(stats.maxHp, 1)
  local hp = whole(stats.hp, 0)
  if hp > maxHp then hp = maxHp end
  local hpPoints = math.floor(Ranked.HP_POINTS * hp / maxHp)
  local continued = (tonumber(stats.continues) or 0) > 0
  if continued then hpPoints = 0 end
  local parts = { speed = speed, combos = combos, damage = damage, hp = hpPoints }
  if continued then parts.continued = true end
  return parts, speed + combos + damage + hpPoints
end

-- The score alone, with its parts: score, parts.
function Ranked.score(stats)
  local parts, total = Ranked.parts(stats)
  return total, parts
end

-- The rank a score earns in a dungeon's ranked content: the rank entry { id, min, gold, premium }, or nil
-- when the dungeon is not ranked.
function Ranked.rankFor(def, score)
  local list = def and def.ranked and def.ranked.ranks
  if type(list) ~= "table" then return nil end
  for _, rank in ipairs(list) do
    if score >= (rank.min or 0) then return rank end
  end
  return nil
end

-- The position of a rank id in the content (1 = highest), or nil.
function Ranked.rankIndex(def, id)
  local list = def and def.ranked and def.ranked.ranks
  if type(list) ~= "table" then return nil end
  for i, rank in ipairs(list) do
    if rank.id == id then return i end
  end
  return nil
end

-- Records a scored victory in the profile and returns what it earned (the rewards entry, Game adds the gold).
-- stats = { turns, bestCombo, totalDamage, hp, maxHp, continues? }. Returns nil when the dungeon is not ranked.
-- { rank, score, parts, best (a personal best, or the first score), bestScore, bestRank, gold (paid now),
--   firstRank (this rank's reward was not paid before), premium (the hook, not granted) }
function Ranked.record(p, dungeonKey, def, stats)
  if not (def and def.ranked) then return nil end
  local score, parts = Ranked.score(stats)
  local rank = Ranked.rankFor(def, score)
  if not rank then return nil end
  if type(p.ranked) ~= "table" then p.ranked = {} end
  local rec = p.ranked[dungeonKey]
  if type(rec) ~= "table" then rec = {}; p.ranked[dungeonKey] = rec end
  if type(rec.claimed) ~= "table" then rec.claimed = {} end
  local prevBest = rec.best
  local best = prevBest == nil or score > prevBest
  if best then rec.best = score end
  local idx, bestIdx = Ranked.rankIndex(def, rank.id), Ranked.rankIndex(def, rec.bestRank)
  if not bestIdx or idx < bestIdx then rec.bestRank = rank.id end
  local firstRank = rec.claimed[rank.id] ~= true
  local gold = 0
  if firstRank then
    rec.claimed[rank.id] = true
    gold = math.floor(tonumber(rank.gold) or 0)
  end
  return { rank = rank.id, score = score, parts = parts, best = best, bestScore = rec.best,
    bestRank = rec.bestRank, gold = gold, firstRank = firstRank, premium = tonumber(rank.premium) or 0 }
end

-- The personal-best record of a ranked dungeon for guild sharing (#39): { dungeon, best, rank }, or nil.
function Ranked.share(p, dungeonKey)
  local rec = type(p.ranked) == "table" and p.ranked[dungeonKey] or nil
  if type(rec) ~= "table" or rec.best == nil then return nil end
  return { dungeon = dungeonKey, best = rec.best, rank = rec.bestRank }
end

-- Cleans profile.ranked: string dungeon keys, tables with a non-negative integer best, a rank id string
-- and a claimed table of rank ids set to true. Unknown ids are kept (a newer build's ranks).
function Ranked.repair(list)
  if type(list) ~= "table" then return {} end
  for key, rec in pairs(list) do
    if type(key) ~= "string" or type(rec) ~= "table" then
      list[key] = nil
    else
      local best = tonumber(rec.best)
      rec.best = (best and best >= 0) and math.floor(best) or nil
      if type(rec.bestRank) ~= "string" then rec.bestRank = nil end
      if type(rec.claimed) ~= "table" then rec.claimed = {} end
      for id, flag in pairs(rec.claimed) do
        if type(id) ~= "string" or flag ~= true then rec.claimed[id] = nil end
      end
    end
  end
  return list
end
