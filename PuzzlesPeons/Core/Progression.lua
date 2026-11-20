local ADDON, ns = ...
-- Levels, stats, XP, training, skill levels and evolution rules. Pure.
-- Content tables (ns.Creatures, ns.Actives, ...) are read at call time, never at load time.

local Progression = {}
ns.Progression = Progression

local floor = math.floor

Progression.SKILL_MAX = 2          -- duplicates raise the skill level up to this
Progression.MIN_CD = 2             -- skill levels never push a cooldown below this
Progression.DUPLICATE_GOLD = 50    -- a duplicate of a maxed-skill creature becomes gold (x rarity)
Progression.DEFEAT_SHARE = 0.5     -- defeat/abandon keeps this share of floor XP and gold

function Progression.creature(key)
  return ns.Creatures and ns.Creatures[key]
end

function Progression.maxLevel(key)
  local c = Progression.creature(key)
  return c and c.maxLevel or 1
end

-- Linear growth from range[1] at level 1 to range[2] at maxLevel.
function Progression.statAt(range, level, maxLevel)
  if type(range) == "number" then return range end
  if maxLevel <= 1 then return range[1] end
  local t = (level - 1) / (maxLevel - 1)
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  return floor(range[1] + (range[2] - range[1]) * t + 0.5)
end

-- Base stats of a creature at a level: { hp, atk, rcv }.
function Progression.stats(key, level)
  local c = Progression.creature(key)
  if not c then return { hp = 1, atk = 0, rcv = 0 } end
  local m = c.maxLevel
  level = math.max(1, math.min(level or 1, m))
  return {
    hp = Progression.statAt(c.hp, level, m),
    atk = Progression.statAt(c.atk, level, m),
    rcv = Progression.statAt(c.rcv, level, m),
  }
end

-- XP needed to go from `level` to level + 1.
function Progression.xpToNext(level)
  return 30 * level
end

-- Adds XP to a collection entry. Returns the list of levels reached (may be empty).
-- XP past the cap is discarded and the entry's xp stays 0 at max level.
function Progression.addXp(entry, xp)
  local gained = {}
  local cap = Progression.maxLevel(entry.key)
  entry.level = entry.level or 1
  entry.xp = (entry.xp or 0) + floor(xp)
  while entry.level < cap and entry.xp >= Progression.xpToNext(entry.level) do
    entry.xp = entry.xp - Progression.xpToNext(entry.level)
    entry.level = entry.level + 1
    gained[#gained + 1] = entry.level
  end
  if entry.level >= cap then entry.xp = 0 end
  return gained
end

-- Gold for one Training level (instant level-up) from `level`.
function Progression.trainCost(level)
  return 20 + 15 * level
end

-- Active cooldown after skill levels.
function Progression.cdMax(activeKey, skill)
  local a = ns.Actives and ns.Actives[activeKey]
  if not a then return 0 end
  local base = a.cd or 0
  local minCd = math.min(base, Progression.MIN_CD)
  return math.max(minCd, base - (skill or 0))
end

-- The highest useful skill level of a creature: SKILL_MAX, or fewer when the cooldown floor is
-- reached sooner (a level that would not shorten the cooldown is never granted).
function Progression.skillCap(key)
  local c = Progression.creature(key)
  local a = c and ns.Actives and ns.Actives[c.active]
  if not a then return 0 end
  local base = a.cd or 0
  local room = base - math.min(base, Progression.MIN_CD)
  return math.max(0, math.min(Progression.SKILL_MAX, room))
end

-- Gold for a duplicate of a creature whose skill is already maxed.
function Progression.duplicateGold(key)
  local c = Progression.creature(key)
  return Progression.DUPLICATE_GOLD * ((c and c.rarity) or 1)
end

-- Can this collection entry evolve now? Returns ok, reason.
function Progression.canEvolve(profile, entry)
  local c = Progression.creature(entry.key)
  if not c or not c.evolvesTo then return false, "noEvolution" end
  if (entry.level or 1) < c.maxLevel then return false, "notMaxLevel" end
  if c.evolveItem and ((profile.items or {})[c.evolveItem] or 0) < 1 then return false, "missingItem" end
  if (profile.gold or 0) < (c.evolveGold or 0) then return false, "gold" end
  return true
end
