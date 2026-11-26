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
Progression.CAMP_SHARE = 0.3       -- owned creatures not on the run's team get this share of the run's XP
Progression.CATCHUP_GAP = 2        -- training is cheap below (the collection's highest level - CATCHUP_GAP)
Progression.EVOLVE_LEVEL = 12      -- evolution needs this level (or the creature's cap, if lower)
Progression.CONTRACT_NEED = 3      -- contract victories for a creature...
Progression.CONTRACT_NEED_BOSS = 5 -- ...and for a 3-star (boss) creature

function Progression.creature(key)
  return ns.Creatures and ns.Creatures[key]
end

function Progression.maxLevel(key)
  local c = Progression.creature(key)
  return c and c.maxLevel or 1
end

Progression.LIMIT_MAX = 10
Progression.LIMIT_STEP = 5
Progression.PLUS_MAX = 30
Progression.PLUS_VALUE = { hp = 10, atk = 5, rcv = 3 }
local function bounded(n, cap)
  n = tonumber(n)
  if not n or n ~= n or n == math.huge or n == -math.huge then return 0 end
  return math.max(0, math.min(cap, floor(n)))
end
function Progression.limitBonus(entry)
  return floor(bounded(entry and entry.limitBreak, Progression.LIMIT_MAX) / 5) * 5
end
function Progression.levelCap(entry)
  return Progression.maxLevel(entry and entry.key) + Progression.limitBonus(entry)
end
function Progression.plusCount(entry, stat)
  local p = entry and type(entry.plus) == "table" and entry.plus or {}
  if stat then return Progression.PLUS_VALUE[stat] and bounded(p[stat], Progression.PLUS_MAX) or 0 end
  return bounded(p.hp,Progression.PLUS_MAX) + bounded(p.atk,Progression.PLUS_MAX) + bounded(p.rcv,Progression.PLUS_MAX)
end
-- Optional save fields: do not add zero-valued fields to an old creature.
function Progression.repairUpgrades(entry)
  if entry.limitBreak ~= nil then
    local n = Progression.limitBonus(entry); entry.limitBreak = n > 0 and n or nil
  end
  if entry.plus ~= nil then
    if type(entry.plus) ~= "table" then entry.plus = nil
    else
      for stat in pairs(Progression.PLUS_VALUE) do
        if entry.plus[stat] ~= nil then
          local n = Progression.plusCount(entry,stat); entry.plus[stat] = n > 0 and n or nil
        end
      end
      if next(entry.plus) == nil then entry.plus = nil end
    end
  end
  -- Latent awakenings (#34): optional list, repaired in place (Core/Latent.lua).
  if entry.latents ~= nil and ns.Latent then ns.Latent.repair(entry) end
end

-- Linear growth from range[1] at level 1 to range[2] at maxLevel.
function Progression.statAt(range, level, maxLevel)
  if type(range) == "number" then return range end
  if maxLevel <= 1 then return range[1] end
  local t = (level - 1) / (maxLevel - 1)
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  return floor(range[1] + (range[2] - range[1]) * t + 0.5)
end

-- #83: the level a creature's stat range ends at (its `statLevel`, else its rarity's ns.RarityStatLevel: the caps before
-- #83), never above its cap. Growth keeps the range's slope from there up to the cap.
function Progression.statLevel(key)
  local c = Progression.creature(key)
  if not c then return 1 end
  local s = tonumber(c.statLevel) or (ns.RarityStatLevel and ns.RarityStatLevel[c.rarity]) or c.maxLevel
  return math.max(1, math.min(floor(s), c.maxLevel))
end

-- Base stats of a creature at a level: { hp, atk, rcv }. Linear from range[1] at level 1 through range[2] at the stat level
-- and on at that slope to the cap (#83); past the cap (a limit break) each level adds a quarter of the slope, counted from
-- the cap's unrounded value.
function Progression.stats(key, level, entry)
  local c = Progression.creature(key)
  if not c then return { hp = 1, atk = 0, rcv = 0 } end
  local m = c.maxLevel
  local span = Progression.statLevel(key)
  level = math.max(1, math.min(level or 1, m + Progression.limitBonus(entry)))
  local out = {}
  for _, stat in ipairs({"hp", "atk", "rcv"}) do
    local range = c[stat]
    local value
    if type(range) ~= "table" or span <= 1 then
      value = Progression.statAt(range, level, span)
    else
      -- The same expression as before #83 up to the stat level, so those levels give the same numbers byte for byte.
      value = floor(range[1] + (range[2] - range[1]) * ((math.min(level, m) - 1) / (span - 1)) + 0.5)
      if level > m then
        local top = m == span and range[2] or (range[1] + (range[2] - range[1]) * ((m - 1) / (span - 1)))
        value = floor(top + (range[2]-range[1])/(span-1) * 0.25 * (level-m) + 0.5)
      end
    end
    out[stat] = value + Progression.plusCount(entry,stat) * Progression.PLUS_VALUE[stat]
  end
  return out
end

-- Owned stats before awakenings/leader effects. Those layers can build on this one entry point.
function Progression.entryStats(entry)
  return Progression.stats(entry.key, entry.level, entry)
end

function Progression.upgradeMaterial(key)
  local c = Progression.creature(key)
  return c and (c.attr .. "_essence") or nil
end
-- #80: a limit break's gold follows the XP curve at the creature's rarity cap: half a level's XP there for the first
-- (rounded to 100), twice that for the second. A 1-star (cap 15) pays 6,300 and 12,600 (5,200 and 10,400 before wave 8's
-- flat 12 to 17), a 2-star (30) 15,500 and 31,000, a 4-star (50) 37,100 and 74,200 (1,000 and 2,000 before #80: four
-- minutes of Gnomeregan, the #78 review found).
Progression.LIMIT_GOLD = 0.5
function Progression.limitCost(entry)
  local second = Progression.limitBonus(entry) >= 5
  local first = math.max(100, floor(Progression.xpToNext(Progression.maxLevel(entry.key)) * Progression.LIMIT_GOLD / 100 + 0.5) * 100)
  return { item = Progression.upgradeMaterial(entry.key), count = second and 10 or 5,
    gold = second and 2 * first or first, cap = math.min(Progression.maxLevel(entry.key)+10, Progression.levelCap(entry)+5) }
end
-- #80: the material a Feat or a bounty pays: the colour of the current team's leader, the one its first limit break needs
-- (the first in ns.MaterialOrder when there is no team).
function Progression.leaderMaterial(profile)
  local p = type(profile) == "table" and profile or {}
  local team = type(p.teams) == "table" and p.teams[tonumber(p.activeTeam) or 1]
  local uid = type(team) == "table" and team[1]
  local e = uid and type(p.collection) == "table" and p.collection[uid]
  return (e and Progression.upgradeMaterial(e.key)) or (ns.MaterialOrder and ns.MaterialOrder[1]) or nil
end
-- Consume the most plentiful known material, with ties broken by MaterialOrder.
function Progression.plusMaterial(profile)
  local items = type(profile)=="table" and type(profile.items)=="table" and profile.items or {}
  local chosen, most = nil, 0
  for _, item in ipairs(ns.MaterialOrder or {}) do
    local count = bounded(items[item],9999)
    if count > most then chosen, most = item, count end
  end
  return chosen
end
function Progression.plusCost(entry, stat, profile)
  if not Progression.PLUS_VALUE[stat] then return nil end
  return { item = Progression.plusMaterial(profile), count = 1, anyMaterial = true,
    gold = 50 + 10 * Progression.plusCount(entry,stat) }
end

-- XP needed to go from `level` to level + 1 (wave 8: a gentle early curve in front of #83's long game). Two parts:
--   - levels 1 to #XP_EARLY (11): the XP_EARLY table. First clears alone (no replays) carry a new team to each early chain
--     dungeon at about its recommended level: Westfall 7, Ragefire Chasm 9, the Deadmines 12 (DESIGN.md "Pacing targets").
--   - from level 12: #83's long-game curve, 30 x level x XP_LONG x (level + 16), with levels XP_FLAT_FROM (13) to 16
--     raised to its value at XP_FLAT_TO (17). Level 12 costs #83's 7,560, then every level to 17 costs 12,620: the
--     slowdown before Shadowfang Keep (recommended 18), where replays (the Next line's "behind" goal) pay for the levels.
--     From 17 on the curve is #83's, unchanged.
-- 30, 60, 100, 160, 230, 320, 420, 500, 520, 540, 560 (level 11), 7,560 (12), 12,620 (13 to 17), 13,770 (18), 16,200 (20),
-- 31,050 (30), 50,400 (40). Never decreasing (Training keeps the XP already earned, Game.train). Rounded to tens. The curve before #83
-- was 30 x level (Save v13 moves a creature's XP onto the current one at the same share of its level). Tuned with
-- tools/qa/review78_economy.lua against DESIGN.md "Pacing targets" (its PROG knob tries other numbers).
Progression.XP_EARLY = { 30, 60, 100, 160, 230, 320, 420, 500, 520, 540, 560 }
Progression.XP_LONG = 0.75
Progression.XP_FLAT_FROM = 13
Progression.XP_FLAT_TO = 17
-- The long-game curve at `level` (no early table, no floor): 30 x level x XP_LONG x (level + 16), rounded to tens.
function Progression.xpLong(level)
  level = math.max(1, floor(tonumber(level) or 1))
  return floor(30 * level * Progression.XP_LONG * (level + 16) / 10 + 0.5) * 10
end
function Progression.xpToNext(level)
  level = math.max(1, floor(tonumber(level) or 1))
  local early = Progression.XP_EARLY
  if level <= #early then return early[level] end
  if level < Progression.XP_FLAT_FROM then return Progression.xpLong(level) end
  return Progression.xpLong(math.max(level, Progression.XP_FLAT_TO))
end
-- XP from level 1 to `level` (0 at level 1).
function Progression.xpTotal(level)
  local total = 0
  for l = 1, math.max(1, floor(tonumber(level) or 1)) - 1 do total = total + Progression.xpToNext(l) end
  return total
end

-- Adds XP to a collection entry. Returns the list of levels reached (may be empty).
-- XP past the cap is discarded and the entry's xp stays 0 at max level.
function Progression.addXp(entry, xp)
  local gained = {}
  local cap = Progression.levelCap(entry)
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

-- Gold for one Training level (instant level-up) from `level` (#83: priced from the XP curve, so gold keeps pace with
-- the climb and stays the main sink): TRAIN_GOLD gold per XP of the level, rounded to fives (three quarters); half a gold
-- (TRAIN_GOLD_EARLY) on the early table's levels (wave 8), so a run's gold buys about a level while the team is behind
-- there. With `highest` (the collection's highest level, Progression.highestLevel), a creature below highest -
-- CATCHUP_GAP trains at the catch-up price, CATCHUP_SHARE of that. Second return: true when the catch-up price applies.
-- (Before #83: 20 + 15 x level, catch-up 10 + 5 x level, above the cap 200 + 40 x level.)
Progression.TRAIN_GOLD = 0.75
Progression.TRAIN_GOLD_EARLY = 0.5
Progression.CATCHUP_SHARE = 0.25
Progression.TRAIN_GOLD_ABOVE_CAP = 1   -- gold per XP for the levels a limit break opens
local function fives(x) return math.max(5, floor(x / 5 + 0.5) * 5) end
function Progression.trainCost(level, highest)
  level = level or 1
  local rate = level <= #Progression.XP_EARLY and Progression.TRAIN_GOLD_EARLY or Progression.TRAIN_GOLD
  local full = fives(Progression.xpToNext(level) * rate)
  if highest and level < highest - Progression.CATCHUP_GAP then
    return fives(full * Progression.CATCHUP_SHARE), true
  end
  return full, false
end

-- The highest level in a profile's collection (creatures this build knows). 1 when empty.
function Progression.highestLevel(profile)
  local best = 1
  local coll = type(profile) == "table" and type(profile.collection) == "table" and profile.collection or {}
  for _, e in pairs(coll) do
    if type(e) == "table" and Progression.creature(e.key) and (tonumber(e.level) or 1) > best then
      best = tonumber(e.level)
    end
  end
  return best
end

-- Training cost of a collection entry in its profile: cost, catchUp (bool).
function Progression.trainCostFor(profile, entry)
  if entry and (entry.level or 1) >= Progression.maxLevel(entry.key) then
    return fives(Progression.xpToNext(entry.level) * Progression.TRAIN_GOLD_ABOVE_CAP), false
  end
  return Progression.trainCost(entry and entry.level or 1, Progression.highestLevel(profile))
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

-- The level a creature must reach to evolve: EVOLVE_LEVEL (or c.evolveLevel), never above its cap.
-- nil when it does not evolve.
function Progression.evolveLevel(key)
  local c = Progression.creature(key)
  if not c or not c.evolvesTo then return nil end
  -- Wave 10: a late step (`evolveAtCap`, the Candle Guard's) waits for the creature's limit-broken cap. #95: a number is
  -- how many levels past the first cap it waits (the Shire Steward's 5: one limit break).
  if c.evolveAtCap then return c.maxLevel + (tonumber(c.evolveAtCap) or Progression.LIMIT_MAX) end
  return math.min(c.evolveLevel or Progression.EVOLVE_LEVEL, c.maxLevel)
end

-- Ordered targets, including both branches when the base has a choice.
function Progression.evolutionChoices(key)
  local c = Progression.creature(key)
  return c and (c.evolutionChoices or (c.evolvesTo and { c.evolvesTo })) or {}
end

-- Can this collection entry evolve now? Returns ok, reason. The reason for a low level is still
-- "notMaxLevel" (the code the UI maps), although the bar is now Progression.evolveLevel.
function Progression.canEvolve(profile, entry, target)
  local c = Progression.creature(entry.key)
  if not c or not c.evolvesTo then return false, "noEvolution" end
  if target then
    local found = false
    for _, key in ipairs(Progression.evolutionChoices(entry.key)) do if target == key then found = true end end
    if not found then return false, "noEvolution" end
  end
  if (entry.level or 1) < Progression.evolveLevel(entry.key) then return false, "notMaxLevel" end
  if c.evolveItem and ((profile.items or {})[c.evolveItem] or 0) < 1 then return false, "missingItem" end
  if (profile.gold or 0) < (c.evolveGold or 0) then return false, "gold" end
  return true
end

-- The creatures that evolve with an item, sorted by key ({} for an item no evolution uses).
function Progression.evolvesWith(itemKey)
  local out = {}
  for key, c in pairs(ns.Creatures or {}) do
    if c.evolveItem == itemKey and itemKey ~= nil then out[#out + 1] = key end
  end
  table.sort(out)
  return out
end

------------------------------------------------------------------------ contracts (Revision 2)

-- Can a contract target this creature? Every creature that is not an evolved form and not retired
-- (starter-only creatures included).
function Progression.contractable(key)
  local c = Progression.creature(key)
  -- #73: a holiday event's recruit (`limited`) is never a contract target: it comes only with its event.
  return c ~= nil and not c.evolvedFrom and not c.retired and not c.limited
end

-- Victories a contract on this creature needs: 5 for a 3-star (boss) creature, else 3.
function Progression.contractNeed(key)
  local c = Progression.creature(key)
  if c and (c.rarity or 1) >= 3 then return Progression.CONTRACT_NEED_BOSS end
  return Progression.CONTRACT_NEED
end

------------------------------------------------------------------------ medals (Revision 2)

local function activeHeals(activeKey)
  local a = ns.Actives and ns.Actives[activeKey]
  for _, e in ipairs(a and a.effects or {}) do
    if e.kind == "heal" or e.kind == "healPct" then return true end
  end
  return false
end
Progression.activeHeals = activeHeals

-- A temporary attack colour never changes recruitment/medal identity.
local function originalAttr(m)
  return type(m.attributeChange)=="table" and m.attributeChange.original or m.attr
end

-- #68: use the same unmodified lineup attributes as the Restricted medals.
function Progression.holyTeam(team)
  for _, m in ipairs(team) do
    if originalAttr(m) ~= "holy" then return false end
  end
  return #team > 0
end

-- Restricted-medal rules: RESTRICTIONS[id](team) -> bool, where team is a run's team snapshot
-- (run.team: present members only, the helper included; empty slots simply are not there).
Progression.RESTRICTIONS = {
  -- No member whose main or sub attribute is Fire.
  noFire = function(team)
    for _, m in ipairs(team) do
      if originalAttr(m) == "fire" or m.sub == "fire" then return false end
    end
    return true
  end,
  -- Every member shares one family.
  oneFamily = function(team)
    local fam
    for _, m in ipairs(team) do
      if fam == nil then fam = m.family elseif m.family ~= fam then return false end
    end
    return fam ~= nil
  end,
  -- No member whose active has a heal or healPct effect.
  noHealers = function(team)
    for _, m in ipairs(team) do
      if activeHeals(m.active) then return false end
    end
    return true
  end,
  -- No member whose main or sub attribute is Shadow (Revision 5, Shadowfang Keep).
  noShadow = function(team)
    for _, m in ipairs(team) do
      if originalAttr(m) == "shadow" or m.sub == "shadow" then return false end
    end
    return true
  end,
  -- No member whose main or sub attribute is Frost (Blackfathom Deeps).
  noFrost = function(team)
    for _, m in ipairs(team) do
      if originalAttr(m) == "frost" or m.sub == "frost" then return false end
    end
    return true
  end,
  -- At most Progression.SMALL_TEAM members, the helper included (Gnomeregan).
  smallTeam = function(team)
    return #team <= Progression.SMALL_TEAM
  end,
}
-- #62: 4 with a team of six (it was 3 of 5). The sim's opt-in "smallteam" rows: after the retune, four bodies in Gnomeregan
-- at level 24 win about as often as three did before it.
Progression.SMALL_TEAM = 4

-- The medal ids a won run earns (whether or not already owned), in ns.MedalOrder order.
-- run = the finished run (its team snapshot and turn count).
function Progression.medalsMet(dungeonKey, run)
  local d = ns.Dungeons and ns.Dungeons[dungeonKey]
  local medals = d and d.medals
  if not medals then return {} end
  local team = type(run.team) == "table" and run.team or {}
  local out = {}
  for _, id in ipairs(ns.MedalOrder or {}) do
    local m = medals[id]
    local met = false
    if m then
      if id == "cleared" then met = true
      -- Swift is for a run won in one go: a continued run (run.continues) never earns it.
      elseif id == "swift" then
        met = (tonumber(run.turn) or math.huge) <= (m.turns or 0) and (tonumber(run.continues) or 0) == 0
      elseif id == "restricted" then
        local rule = Progression.RESTRICTIONS[m.rule]
        met = rule ~= nil and #team > 0 and rule(team)
      end
    end
    if met then out[#out + 1] = id end
  end
  return out
end

-- The members that break a restricted-medal rule (Revision 3: "Restricted: No Fire creatures, you
-- brought Fire Elemental"). Same team shape as RESTRICTIONS. oneFamily: members whose family differs
-- from the leader's (slot 1). nil for an unknown rule.
Progression.OFFENDERS = {
  noFire = function(team)
    local out = {}
    for _, m in ipairs(team) do
      if originalAttr(m) == "fire" or m.sub == "fire" then out[#out + 1] = m end
    end
    return out
  end,
  oneFamily = function(team)
    local out = {}
    local fam = team[1] and team[1].family
    for _, m in ipairs(team) do
      if m.family ~= fam then out[#out + 1] = m end
    end
    return out
  end,
  noHealers = function(team)
    local out = {}
    for _, m in ipairs(team) do
      if activeHeals(m.active) then out[#out + 1] = m end
    end
    return out
  end,
  noShadow = function(team)
    local out = {}
    for _, m in ipairs(team) do
      if originalAttr(m) == "shadow" or m.sub == "shadow" then out[#out + 1] = m end
    end
    return out
  end,
  noFrost = function(team)
    local out = {}
    for _, m in ipairs(team) do
      if originalAttr(m) == "frost" or m.sub == "frost" then out[#out + 1] = m end
    end
    return out
  end,
  -- smallTeam: every member after the SMALL_TEAM-th, in slot order (the ones to leave behind).
  smallTeam = function(team)
    local out = {}
    for i, m in ipairs(team) do
      if i > Progression.SMALL_TEAM then out[#out + 1] = m end
    end
    return out
  end,
}

function Progression.restrictionOffenders(rule, team)
  local f = Progression.OFFENDERS[rule]
  if not f then return nil end
  return f(type(team) == "table" and team or {})
end

-- Every medal of a dungeon with what it needs and what this run got, in ns.MedalOrder order:
-- { {id, need, got, met} }. met = the run met the medal's own condition (a defeat may meet Swift's turn
-- count and still not earn it). cleared: need/got nil, met = false (only a victory clears).
-- swift: need = N turns, got = run.turn. restricted: need = rule text, got = offending creature names.
function Progression.medalProgress(dungeonKey, run)
  local d = ns.Dungeons and ns.Dungeons[dungeonKey]
  local medals = d and d.medals
  local out = {}
  if not medals or type(run) ~= "table" then return out end
  local team = {}
  for _, m in ipairs(type(run.team) == "table" and run.team or {}) do
    if type(m) == "table" then team[#team + 1] = m end
  end
  for _, id in ipairs(ns.MedalOrder or {}) do
    local m = medals[id]
    if m then
      local rec = { id = id, met = false }
      if id == "swift" then
        rec.need = m.turns or 0
        rec.got = math.floor(tonumber(run.turn) or 0)
        rec.continued = (tonumber(run.continues) or 0) > 0 or nil
        rec.met = rec.got <= rec.need and not rec.continued
      elseif id == "restricted" then
        rec.need = m.text or ""
        local offenders = Progression.restrictionOffenders(m.rule, team) or {}
        rec.got = {}
        for _, member in ipairs(offenders) do
          local c = Progression.creature(member.key)
          rec.got[#rec.got + 1] = c and c.name or tostring(member.key)
        end
        rec.met = #team > 0 and Progression.RESTRICTIONS[m.rule] ~= nil and #offenders == 0
      end
      out[#out + 1] = rec
    end
  end
  return out
end
