local ADDON, ns = ...
-- ns.UI.Data: dungeons and runs, contracts and medals, Heroic dungeons.
local Theme = ns.Theme
local floor = math.floor
local max = math.max
local min = math.min
local D = ns.UI.Data
local fmtInt = ns.Util.fmtInt

------------------------------------------------------------------------ dungeons and runs

-- Dungeon defs in play order.
function D.dungeons()
  local all, out = ns.Dungeons, {}
  if type(all) ~= "table" then return out end
  if type(ns.DungeonOrder) == "table" then
    for _, key in ipairs(ns.DungeonOrder) do
      if all[key] then out[#out + 1] = all[key] end
    end
    if #out > 0 then return out end
  end
  for key, def in pairs(all) do
    if type(def) == "table" then out[#out + 1] = def end
  end
  table.sort(out, function(a, b)
    if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
    return tostring(a.name) < tostring(b.name)
  end)
  return out
end

-- The key of a dungeon def (content sets def.key; this also covers a def without one).
function D.dungeonKey(def)
  if def.key then return def.key end
  for key, other in pairs(ns.Dungeons or {}) do
    if other == def then return key end
  end
  return nil
end

function D.dungeon(key)
  return key and ns.Dungeons and ns.Dungeons[key] or nil
end

function D.dungeonName(key)
  local def = D.dungeon(key)
  return def and def.name or tostring(key or "?")
end

-- #86: the gong hint lasts until Tuten'kash has entered his floor.
function D.gongWaiting(view)
  local stage = ns.Stages.get(view.dungeon, view.stage)
  local floor = stage and stage.floors[view.floor]
  if not (floor and floor.gong) then return false end
  for _, e in ipairs(view.enemies) do
    if e.key == floor.boss then return false end
  end
  return true
end

-- #91: the view's current floor spec when it has `field` (Zul'Farrak's stairs `waves`, the Mallet's `summon`), else nil.
function D.floorSpec(view, field)
  local stage = view and ns.Stages.get(view.dungeon, view.stage)
  local floor = stage and stage.floors[view.floor or 0]
  return type(floor) == "table" and floor[field] ~= nil and floor or nil
end

-- #92: floor-local scenery and the encounter clock in the battle header.
function D.endgameScenery(view)
  if view.dungeon ~= "sunken_temple" and view.dungeon ~= "blackrock_depths" then return nil end
  local stage = ns.Stages.get(view.dungeon, view.stage)
  local spec = stage and stage.floors[view.floor]
  return spec and (spec.scenery or stage.art.background)
end

function D.endgameClock(view)
  if not view or not view.endgame then return nil end
  local spec = ns.Stages.floors(view)[view.floor]
  local step = view.endgame.step
  if spec.statues and spec.statues[step + 1] then
    return "Statues " .. fmtInt(step) .. "/" .. fmtInt(#spec.statues) .. "  Match "
      .. ns.Orbs.info[spec.statues[step + 1]].name, "statues"
  elseif spec.blood then
    local cap = view.heroic and spec.blood.heroicCap or spec.blood.cap
    return "Blood " .. fmtInt(step) .. "/" .. fmtInt(cap) .. "  Match Heal", "blood"
  elseif spec.moira and view.enemies[2] and view.enemies[2].waiting then
    local left = (view.heroic and spec.moira.heroicTurns or spec.moira.turns) - step
    return "Moira joins in " .. fmtInt(left), "moira"
  end
end

-- What matters in a dungeon, in one sentence: the rule that beats the team, not the level number. A
-- dungeon's own `advice` field wins when the content has one.
local DUNGEON_ADVICE = {
  elwynn = "Match 3 or more orbs, chain combos, and keep Heal orbs coming.",
  westfall = "The Watchman's Smoke Bomb needs 3 combos per move. The Foe Reaper absorbs Fire, so match other colours.",
  deadmines = "Bosses need 3-4 combos per move (Rhahk'Zor 3, VanCleef 4). Chain several small matches.",
  shadowfang = "Curse of the Worgen turns Heal orbs to Shadow, so heal before it lands. Arugal ports out of reach right before his biggest hit.",
  blackfathom = "Orbs under water can't match. Aku'mai floods the bottom row, then two rows below half HP, so build your lines higher up.",
  gnomeregan = "Bombs go off when their count runs out and hit the whole team. Match three in a line to defuse them.",
}

-- What to bring, for a dungeon that punishes a team that comes unprepared (Revision 6). No Shadowfang
-- enemy makes Blight, so the Purification Draught is not named: only full heals and the curse's answer.
local DUNGEON_PREP = {
  shadowfang = "The curse and the veil cut your healing: pack a Minor Healing Potion, or bring Shadowfang Darksoul.",
  blackfathom = "Water blocks the bottom of the board: bring a Blackfathom Sea Witch to drain it.",
  gnomeregan = "Bombs leave Blight behind: pack a Purification Draught, or bring a Mechano-Tank to defuse them.",
}

function D.dungeonPrep(key)
  local def = D.dungeon(key)
  if def and type(def.prep) == "string" and def.prep ~= "" then return def.prep end
  return DUNGEON_PREP[key]
end

function D.dungeonAdvice(key)
  local def = D.dungeon(key)
  if def and type(def.advice) == "string" and def.advice ~= "" then return def.advice end
  return DUNGEON_ADVICE[key]
end

local DUNGEON_ICON = { elwynn = "gnoll", westfall = "golem", deadmines = "defias", shadowfang = "worgen",
  blackfathom = "hydra", gnomeregan = "mechanical" }

-- A dungeon tuned against evolved leaders (Shadowfang and later): its card says "Best with an evolved leader".
function D.dungeonHard(key)
  local def = D.dungeon(key)
  return def ~= nil and def.hard == true
end

function D.dungeonIcon(def)
  if def and def.art and def.art.icon then return def.art.icon end
  return Theme.Icon(def and DUNGEON_ICON[D.dungeonKey(def) or ""] or "chest")
end

-- { unlocked, clears, best (fewest turns of a clear, or nil), unlockedBy (name of the dungeon to clear) }
function D.dungeonState(key)
  local p = D.profile()
  local prog = p and p.dungeons and p.dungeons[key] or nil
  -- #70: a zone is open once its opener has a clear (the core's rule; the save holds no flag for it).
  local zoneOpen = p ~= nil and ns.Zones ~= nil and ns.Zones.isZone(key) and ns.Zones.isOpen(p, key)
  local state = {
    unlocked = zoneOpen or (prog ~= nil and prog.unlocked == true),
    clears = prog and prog.clears or 0,
    best = prog and prog.best or nil,
  }
  if not state.unlocked and type(ns.Dungeons) == "table" then
    -- A dungeon this one opens (`unlock`) names the lock; a dungeon with `openedBy` names its opener (Revision 9).
    local def = ns.Dungeons[key]
    local opener = type(def) == "table" and (def.openedBy or (ns.Zones and ns.Zones.opener(key))) or nil
    opener = opener and ns.Dungeons[opener] or nil
    if type(opener) == "table" then state.unlockedBy = opener.name or def.openedBy end
    for otherKey, other in pairs(ns.Dungeons) do
      if type(other) == "table" and other.unlock == key then state.unlockedBy = other.name or otherKey end
    end
  end
  return state
end

-- The score-ranked state of a dungeon (Revision 9, #38): { best, bestRank } from the profile (nil before a
-- scored win), or nil when the dungeon is not ranked.
function D.ranked(key)
  local def = D.dungeon(key)
  if not (def and type(def.ranked) == "table" and type(def.ranked.ranks) == "table") then return nil end
  local p = D.profile()
  local rec = p and type(p.ranked) == "table" and p.ranked[key] or nil
  if type(rec) ~= "table" then rec = {} end
  return { best = tonumber(rec.best), bestRank = type(rec.bestRank) == "string" and rec.bestRank or nil }
end

-- "S at 1,975 points, A at 1,820 points, B at 1,650 points, C for any other win" for a ranked dungeon (Revision 9),
-- from its content; "" when the dungeon is not ranked.
function D.rankThresholds(key)
  local def = D.dungeon(key)
  local list = def and type(def.ranked) == "table" and def.ranked.ranks or nil
  if type(list) ~= "table" then return "" end
  local parts = {}
  for i, r in ipairs(list) do
    if i < #list then parts[#parts + 1] = r.id .. " at " .. ns.Util.fmtThousands(r.min) .. " points"
    else parts[#parts + 1] = r.id .. " for any other win" end
  end
  return table.concat(parts, ", ")
end

-- The rank to aim for in a ranked dungeon (#52): the one above the best rank earned, or the top rank before any
-- scored win. { id, min } from content, or nil (not ranked, or the top rank is already earned).
function D.rankNext(key)
  local def = D.dungeon(key)
  local list = def and type(def.ranked) == "table" and def.ranked.ranks or nil
  if type(list) ~= "table" or #list == 0 then return nil end
  local best = D.ranked(key)
  local at = nil
  for i, r in ipairs(list) do
    if best and best.bestRank == r.id then at = i end
  end
  if at == nil then return { id = list[1].id, min = list[1].min or 0 } end
  if at <= 1 then return nil end
  return { id = list[at - 1].id, min = list[at - 1].min or 0 }
end

-- "A new best score pays 1 Candle, once a week." for a ranked dungeon, or nil without the currency.
function D.rankCandleLine()
  local spec = ns.Economy and ns.Economy.SOURCES and ns.Economy.SOURCES.rankedBest
  if not (spec and ns.Describe and ns.Describe.candles) then return nil end
  return "A new best score pays " .. ns.Describe.candles(spec.amount) .. ", once a week."
end

-- The recruits a dungeon can give, best chance first (pity and the boss's first-clear guarantee included):
-- { { key, name, chance, base, pity, boss, firstClear, owned, skill, maxed, ... } }, and the core's one-line
-- summary ("Likely drops: Hogger 100%, Timber Wolf 20%").
-- heroic (optional): a D.heroic entry. The list is then the Heroic run's: the boss recruits at the Heroic
-- bossDrop chance (plus pity) and never as a first clear, as Run.makeEnemy sets it for a Heroic run.
-- stage (optional, #64): a lead-up stage's key; its own floors and first clear.
function D.drops(key, heroic, stage)
  local Game, db, Describe = ns.Game, ns.db, ns.Describe
  if not (Game and Game.likelyDrops and db and db.profile) then return {}, "" end
  local ok, list
  if stage ~= nil and not heroic then ok, list = pcall(Game.likelyDrops, db, key, stage)
  else ok, list = pcall(Game.likelyDrops, db, key) end
  if not ok or type(list) ~= "table" then return {}, "" end
  if heroic and heroic.bossDrop then
    local step = ns.Combat and tonumber(ns.Combat.PITY_STEP) or 0.05
    local copy = {}
    for i, drop in ipairs(list) do
      local d = drop
      if type(drop) == "table" and drop.boss then
        d = {}
        for k, v in pairs(drop) do d[k] = v end
        d.base = heroic.bossDrop
        d.chance = min(1, heroic.bossDrop + step * (tonumber(drop.pity) or 0))
        d.firstClear = false
      end
      copy[i] = d
    end
    list = copy
    table.sort(list, function(a, b)
      if (a.chance or 0) ~= (b.chance or 0) then return (a.chance or 0) > (b.chance or 0) end
      return tostring(a.name) < tostring(b.name)
    end)
  end
  local line = Describe and Describe.dropsLine and Describe.dropsLine(list) or ""
  return list, line
end

-- "25%" for a 0..1 chance.
function D.percent(x)
  return fmtInt(floor((x or 0) * 100 + 0.5)) .. "%"
end

-- "5%": what one missed recruit roll adds to that creature's drop chance (the core's pity step).
function D.pityStep()
  local Combat = ns.Combat
  return D.percent(Combat and Combat.PITY_STEP or 0.05)
end

-- { key, stage, dungeonName, floor, floors, heroic, title } for the run in progress, or nil. title = the name
-- with its difficulty: "The Deadmines" or "The Deadmines, Heroic"; a lead-up stage's run is the stage's own name
-- ("The Mine", #64), which the Continue banner and Settings have room for.
function D.run()
  local db = ns.db
  local run = db and db.run
  if type(run) ~= "table" then return nil end
  local name = D.dungeonName(run.dungeon)
  local heroic = run.heroic == true
  local _, stageName = D.stageOf(run.dungeon, run.stage)
  if stageName and run.stage == run.dungeon then stageName = nil end
  -- #70: a zone's last stage is a named sub-zone ("Mo'grosh Stronghold").
  if not stageName and not heroic and D.zoneFinalName then stageName = D.zoneFinalName(run.dungeon) end
  return { key = run.dungeon, stage = run.stage, dungeonName = name, floor = run.floor or 1, floors = run.floors or 1,
    heroic = heroic, title = heroic and (name .. ", Heroic") or (stageName or name) }
end

-- One line about what is waiting, for the AddonCompartment tooltip. nil when there is nothing to say.
function D.statusLine()
  local db = ns.db
  if not db then return nil end
  if db.lastResult then return "Rewards are waiting for you." end
  local run = D.run()
  if run then
    return "Run in progress: " .. run.title .. ", floor " .. fmtInt(run.floor) .. " of " .. fmtInt(run.floors) .. "."
  end
  local p = db.profile
  if p and not p.starter then return "Pick your starter squad to begin." end
  return nil
end

------------------------------------------------------------------------ contracts and medals (Revision 2)
-- Every function here tolerates a core without Revision 2: the screens then hide the feature.

local CONTRACT_REASONS = {
  locked = "Contracts are still locked.",
  unknown = "That creature does not exist.",
  notContractable = "That creature can't be a contract target.",
}

-- "2 / 3 victories"
function D.victories(progress, need)
  return fmtInt(progress or 0) .. " / " .. fmtInt(need or 0) .. ((need or 0) == 1 and " victory" or " victories")
end

-- Victories a contract needs: for a normal creature, and for a 3-star one.
function D.contractNeeds()
  local P = ns.Progression
  return P and P.CONTRACT_NEED or 3, P and P.CONTRACT_NEED_BOSS or 5
end

-- true / false, or nil when this core has no contracts at all.
function D.contractsUnlocked()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.contractsUnlocked and Game.contractOptions and Game.setContract and db and db.profile) then
    return nil
  end
  local ok, unlocked = pcall(Game.contractsUnlocked, db)
  if not ok then return nil end
  return unlocked and true or false
end

-- The dungeon whose first clear unlocks contracts (the core's rule: Westfall).
function D.contractUnlockName()
  return D.dungeonName("westfall")
end

-- The contract in progress: { key, name, progress, need, left, frac, text = "2 / 3 victories" }, or nil.
-- A target this build does not know counts as no contract.
function D.contract()
  local p = D.profile()
  local c = p and p.contract
  if type(c) ~= "table" or type(c.key) ~= "string" or not D.def(c.key) then return nil end
  local need = floor(tonumber(c.need) or 0)
  if need < 1 then
    local P = ns.Progression
    need = P and P.contractNeed and P.contractNeed(c.key) or 3
  end
  local progress = max(0, min(need, floor(tonumber(c.progress) or 0)))
  return { key = c.key, name = D.name(c.key), progress = progress, need = need, left = need - progress,
    frac = progress / need, text = D.victories(progress, need) }
end

-- The creatures a contract can target, in the core's order (rarity, then name):
-- { { key, name, need, owned, skill, skillCap, rarity, maxed, level, current, drops } }.
-- drops (Revision 3) = where the creature also drops, best chance first: { { dungeon, name, chance } }.
-- An empty list means "only from a contract"; nil means this core does not say.
function D.contractOptions()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.contractOptions and db and db.profile) then return {} end
  local ok, list = pcall(Game.contractOptions, db)
  if not ok or type(list) ~= "table" then return {} end
  local cur = D.contract()
  local Profile = ns.Profile
  local out = {}
  for _, o in ipairs(list) do
    if type(o) == "table" and D.def(o.key) then
      local skill, cap = tonumber(o.skill) or 0, tonumber(o.skillCap) or 0
      -- The owned creature of this line (an evolved form counts), for its level in the tooltip.
      local entry = o.owned and Profile and Profile.lineEntry and Profile.lineEntry(db.profile, o.key) or nil
      out[#out + 1] = {
        key = o.key, name = o.name or D.name(o.key), need = tonumber(o.need) or 3,
        owned = o.owned and true or false, skill = skill, skillCap = cap,
        maxed = (o.owned and skill >= cap) and true or false,
        rarity = tonumber(o.rarity) or 1, level = entry and entry.level or nil,
        current = cur ~= nil and cur.key == o.key,
        drops = D.dropPlaces(o.drops),
      }
    end
  end
  return out
end

-- The core's { { dungeon = key, chance = p } } as { { dungeon, name, chance } }, best chance first. nil when
-- the core gave no list; entries for dungeons this build does not know are dropped.
function D.dropPlaces(list)
  if type(list) ~= "table" then return nil end
  local out = {}
  for _, d in ipairs(list) do
    if type(d) == "table" and type(d.dungeon) == "string" and D.dungeon(d.dungeon) then
      out[#out + 1] = { dungeon = d.dungeon, name = D.dungeonName(d.dungeon), chance = tonumber(d.chance) or 0 }
    end
  end
  table.sort(out, function(a, b)
    if a.chance ~= b.chance then return a.chance > b.chance end
    return a.name < b.name
  end)
  return out
end

-- One line for a picker card: "Also drops in Westfall (15%)", "... and 1 more", or "Only from a contract";
-- and a colour key. nil when the core does not say where a creature drops.
function D.dropPlacesLine(places)
  if type(places) ~= "table" then return nil end
  if #places == 0 then return "Only from a contract", "good" end
  local text = "Also drops in " .. places[1].name .. " (" .. D.percent(places[1].chance) .. ")"
  if #places > 1 then text = text .. " and " .. fmtInt(#places - 1) .. " more" end
  return text, "dim"
end

-- What finishing a contract on this option gives: text, colour key.
function D.contractOutcome(o)
  if not o.owned then return "New: it joins your collection.", "good" end
  -- #54: while the owned one has a locked awakening, the copy unlocks the next one too.
  local p = D.profile and D.profile()
  local e = p and ns.Profile and ns.Profile.lineEntry and ns.Profile.lineEntry(p, o.key) or nil
  local also = (e and ns.Awoken and not ns.Awoken.full(e)) and " It also unlocks an awakening." or ""
  if o.maxed then
    local P = ns.Progression
    local gold = P and P.duplicateGold and P.duplicateGold(o.key) or nil
    return "Owned at its highest skill level: it pays " .. (gold and (fmtInt(gold) .. " gold") or "gold") .. " instead." .. also, "gold"
  end
  return "Owned: its skill level rises to " .. fmtInt(o.skill + 1) .. " (the active recharges one turn sooner)." .. also, "skill"
end

-- Sets the contract target. Returns true, or false and a sentence.
function D.setContract(key)
  local ok, reason = D.game("setContract", key)
  if ok then return true end
  return false, CONTRACT_REASONS[reason] or D.reason(reason)
end

function D.medalIcon(id)
  return Theme.Icon(Theme.MEDAL_ICON[id] or "chest")
end

-- A dungeon's medals in display order: { { id, name, desc, gold, earned, icon } }. {} when this core has none.
-- A Restricted medal still to earn also has teamLines: whether the active team qualifies (D.restrictedLines).
function D.medals(key)
  local Game, db = ns.Game, ns.db
  if not (Game and Game.dungeonMedals and db and db.profile and key) then return {} end
  local ok, list = pcall(Game.dungeonMedals, db, key)
  if not ok or type(list) ~= "table" then return {} end
  local out = {}
  for _, m in ipairs(list) do
    if type(m) == "table" and m.id then
      out[#out + 1] = { id = m.id, name = m.name or tostring(m.id), desc = m.desc or "",
        gold = tonumber(m.gold) or 0, earned = m.earned and true or false, icon = D.medalIcon(m.id),
        -- Revision 4: the Heroic medal while Heroic is still closed.
        locked = m.id == "heroic" and m.unlocked == false,
        teamLines = (m.id == "restricted" and not m.earned and D.restrictedLines) and D.restrictedLines(key) or nil }
    end
  end
  return out
end

-- Tooltip for a medal: title, body. `m` is a D.medals entry (earned may be nil: no earned line then).
function D.medalTooltip(m)
  local body = {}
  if m.desc and m.desc ~= "" then body[#body + 1] = m.desc .. "." end
  local pay = (m.gold and m.gold > 0) and ("+" .. ns.Util.fmtThousands(m.gold) .. " gold, ") or ""
  body[#body + 1] = { pay .. "+1 contract progress", "gold" }
  for _, line in ipairs(m.teamLines or {}) do body[#body + 1] = line end
  if m.earned == true then
    body[#body + 1] = { "Earned.", "good" }
  elseif m.earned == false then
    body[#body + 1] = { "Not earned yet. A medal pays once.", "dim" }
    if m.locked then body[#body + 1] = { D.HEROIC_LOCKED, "dim" } end
  end
  return m.name .. " medal", body
end

------------------------------------------------------------------------ Heroic dungeons (Revision 4)
D.HEROIC_LOCKED = "Heroic unlocks with the Cleared medal."
-- A core without Game.heroicUnlocked, or a dungeon without a `heroic` table, answers nil here, and the
-- screens then show no Heroic at all (no toggle, no tag, no badge).

-- "x1.5" for a multiplier (an ASCII x: the client font may lack the multiplication sign).
function D.mult(x)
  local Util = ns.Util
  if Util and Util.fmtMult then return Util.fmtMult(x) end
  return "x" .. string.format("%.1f", x)
end

-- A modifier table from the core as { key, name, text }, or nil. `source` is what Describe.modifier takes
-- (a run, a result or a dungeon def); its line is "Name: text", and the text alone is what the shell shows
-- next to the name.
local function modifierInfo(m, source)
  if type(m) ~= "table" or type(m.name) ~= "string" or m.name == "" then return nil end
  local text = type(m.text) == "string" and m.text or ""
  local Describe = ns.Describe
  if Describe and Describe.modifier and source ~= nil then
    local ok, line = pcall(Describe.modifier, source)
    if ok and type(line) == "string" and line ~= "" then
      if line:sub(1, #m.name + 2) == m.name .. ": " then line = line:sub(#m.name + 3) end
      if line ~= "" then text = line end
    end
  end
  return { key = type(m.key) == "string" and m.key or "", name = m.name, text = text,
    hint = type(m.hint) == "string" and m.hint ~= "" and m.hint or nil }
end

-- The Heroic version of a dungeon: { unlocked, modifier = { key, name, text }, recommended (or nil: the
-- content names no level), hpMult, atkMult, rewardMult, contractGain, bossDrop, medalGold, clears, best,
-- summary ("Enemies have 60% more HP ...", "" when the core has no such line) }, or nil.
function D.heroic(key)
  local Game, db = ns.Game, ns.db
  local def = D.dungeon(key)
  local h = def and def.heroic
  if not (Game and Game.heroicUnlocked and db and db.profile and type(h) == "table") then return nil end
  local modifier = modifierInfo(h.modifier, def)
  if not modifier then return nil end
  local ok, unlocked = pcall(Game.heroicUnlocked, db, key)
  local prog = db.profile.dungeons and db.profile.dungeons[key] or nil
  local summary = ""
  local Describe = ns.Describe
  if Describe and Describe.heroic then
    local okLine, line = pcall(Describe.heroic, def)
    if okLine and type(line) == "string" then summary = line end
  end
  local recommended = tonumber(h.recommended)
  return {
    unlocked = ok and unlocked == true, modifier = modifier,
    recommended = recommended and floor(recommended) or nil,
    hpMult = tonumber(h.hpMult) or 1, atkMult = tonumber(h.atkMult) or 1,
    rewardMult = tonumber(h.rewardMult) or 1, contractGain = max(1, floor(tonumber(h.contractGain) or 1)),
    bossDrop = tonumber(h.bossDrop), medalGold = type(h.medal) == "table" and tonumber(h.medal.gold) or 0,
    clears = type(prog) == "table" and max(0, floor(tonumber(prog.heroicClears) or 0)) or 0,
    best = type(prog) == "table" and tonumber(prog.heroicBest) or nil,
    summary = summary,
  }
end

-- The modifier of the run in progress, when it is a Heroic run: { key, name, text }, or nil.
function D.runModifier()
  local db = ns.db
  local run = db and db.run
  if type(run) ~= "table" or run.heroic ~= true then return nil end
  local m = run.modifier
  if type(m) ~= "table" or not m.name then
    local def = D.dungeon(run.dungeon)
    m = def and type(def.heroic) == "table" and def.heroic.modifier or nil
  end
  return modifierInfo(m, run)
end

------------------------------------------------------------------------ stages (#64)

-- The stages of a dungeon for its card and the Home stage list, in play order, or nil on a core without stages:
-- { { key, runKey (what Game.startRun takes: nil for the main stage), index, count, name, main, floors (a count),
--     recommended, blurb, rewards, endsOn ("boss" | "elite" | nil), cleared, clears, best, open, current (the stage the
--     card's Start plays),
--     before (the name of the stage to clear first, when the stage before it is not cleared) } }
function D.stages(key)
  local S, p = ns.Stages, D.profile()
  if not (S and S.list and p) then return nil end
  local ok, list = pcall(S.list, key)
  if not ok or type(list) ~= "table" or #list == 0 then return nil end
  local frontier = S.frontier(p, key)
  local unlocked = D.dungeonState(key).unlocked
  local out = {}
  for i, s in ipairs(list) do
    local stats = S.stats(p, key, s.key)
    local last = type(s.floors) == "table" and s.floors[#s.floors] or nil
    local open = unlocked and S.isOpen(p, key, s.key) and true or false
    out[i] = {
      key = s.key, runKey = S.runKey(s), index = s.index, count = s.count, name = s.name, main = s.main and true or false,
      floors = type(s.floors) == "table" and #s.floors or 0, recommended = tonumber(s.recommended) or 1, blurb = s.blurb,
      rewards = type(s.rewards) == "table" and s.rewards or {},
      endsOn = type(last) == "table" and (last.boss and "boss" or (last.elite and "elite")) or nil,
      cleared = S.cleared(p, key, s.key) and true or false, clears = stats.clears or 0, best = stats.best,
      open = open, current = frontier ~= nil and frontier.key == s.key,
      before = (unlocked and not open and i > 1) and list[i - 1].name or nil,
    }
  end
  return out
end

-- The stage a card plays, from a D.stages list: the current one, or nil.
function D.currentStage(stages)
  for _, s in ipairs(stages or {}) do
    if s.current then return s end
  end
  return nil
end

-- "+1 Candle" for a lead-up stage's first clear, or nil on a core without stages or Candles.
function D.stageCandles()
  local S, Describe = ns.Stages, ns.Describe
  if not (S and S.FIRST_CLEAR_CANDLES and Describe and Describe.candles and ns.Economy) then return nil end
  return Describe.candles(S.FIRST_CLEAR_CANDLES)
end

-- The run's place for the Continue banner and the battle: "Elwynn Forest: Northshire Valley" on a lead-up stage, the
-- dungeon's name on its main stage.
function D.placeName(dungeonKey, stageKey)
  local name = D.dungeonName(dungeonKey)
  local _, stageName = D.stageOf(dungeonKey, stageKey)
  if stageName and stageKey ~= dungeonKey then return name .. ": " .. stageName end
  -- #70: a zone's last stage names its sub-zone too: "Loch Modan: Mo'grosh Stronghold".
  local final = D.zoneFinalName and D.zoneFinalName(dungeonKey)
  if final then return name .. ": " .. final end
  return name
end

-- A stage of a dungeon, for a result or a run (#64): its key and name, or nil when there is none (stageKey nil) or this
-- build does not know it. The main stage's key is the dungeon's own.
function D.stageOf(dungeonKey, stageKey)
  local S = ns.Stages
  if stageKey == nil or not (S and S.get) then return nil end
  local s = S.get(dungeonKey, stageKey)
  if not s then return nil end
  return s.key, s.name
end

-- The stage a dungeon card's Start plays (#64): the first stage not cleared yet, or the main stage once all are.
-- Returns the stage key Game.startRun takes (nil for the main stage), or nil on a core without stages.
function D.frontierStage(key)
  local S, p = ns.Stages, D.profile()
  if not (S and S.frontier and p) then return nil end
  local ok, s = pcall(S.frontier, p, key)
  return ok and S.runKey(s) or nil
end

-- Starts a run (Heroic when asked for and this core has one for the dungeon). Returns what Game.startRun
-- returns: run, events or nil, reason. stage (optional, #64): a stage key; without one a normal run plays the
-- dungeon's next stage (D.frontierStage). Heroic is the main stage's only.
function D.startRun(key, heroic, stage)
  -- #67: a daily dungeon starts with the clock (Results' "Run again" comes here too).
  if D.startDaily and ns.Daily and ns.Daily.isDaily(key) then return D.startDaily(key) end
  -- #73: so does a holiday event's stage (stage nil: its last stage).
  if D.startEvent and D.isEvent and D.isEvent(key) then return D.startEvent(key, stage ~= key and stage or nil) end
  -- #93: and the Ranking Tournament (this week's dungeon).
  if D.startTournament and D.isTournament and D.isTournament(key) then return D.startTournament() end
  local seed = time and time() or nil
  local opts = nil
  if heroic and D.heroic(key) then opts = { heroic = true }
  else
    local s = stage
    if s == nil then s = D.frontierStage(key) end
    if s ~= nil and s ~= key then opts = { stage = s } end
  end
  -- A helper picked for this run (#39) rides in opts; without one the call is exactly as before. #82: it goes home
  -- after this run (D.withRunHelper clears the pick once the run has started).
  return D.withRunHelper(function(helper)
    if helper then
      opts = opts or {}
      opts.helper = helper
    end
    if opts then return D.game("startRun", key, seed, opts) end
    return D.game("startRun", key, seed)
  end)
end

-- The one-time hint for a Heroic modifier (profile.tutorial["heroic_" .. its `hint` or its key], the shell's own
-- flag like the other hints): the text to show once, or nil when it has been shown or there is no modifier.
-- Asking marks it as shown. A modifier that reuses another's rule under its own name (the Stockade's Riot is
-- Blood Moon's rule) names its own `hint`, so a player who saw the first one still sees it.
function D.heroicHint()
  local p = D.profile()
  local m = D.runModifier()
  if not (p and m) or m.key == "" or type(p.tutorial) ~= "table" then return nil end
  local flag = "heroic_" .. (m.hint or m.key)
  if p.tutorial[flag] then return nil end
  p.tutorial[flag] = true
  local text = "Heroic: " .. m.name .. "."
  if m.text ~= "" then text = text .. " " .. m.text end
  return text
end

