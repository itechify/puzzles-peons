local ADDON, ns = ...
-- ns.UI.Data, part 1: settings, profile, creatures, team, training and evolution.
-- Data/Dungeons, Data/Skills, Data/Supplies and Data/Results add the rest to the same table.
local Theme = ns.Theme
local UI = ns.UI
local floor = math.floor


---------------------------------------------------------------------------------------------------
-- ns.UI.Data: the one place the shell reads the core's data shapes
---------------------------------------------------------------------------------------------------
-- Screens ask this adapter instead of reaching into db, ns.Creatures, ns.Progression and so on, so a change
-- to a core shape (db.lastResult above all) is a change here and nowhere else. Everything is looked up when
-- called, and every function tolerates a missing core by returning something displayable.

local D = {}
UI.Data = D

local fmtInt = ns.Util.fmtInt

local SETTING_DEFAULTS = {
  sound = true, anim = "full", moveTime = "standard", combat = "hide",
  reopenAfterCombat = false, showDamageNumbers = true,
  collectionSort = "rarity", collectionFilter = "all", toasts = true,
  bookMode = "all",
}

function D.setting(key)
  local db = ns.db
  local s = db and db.settings
  local v = nil
  if type(s) == "table" then v = s[key] end
  if v == nil then
    local defaults = ns.Save and ns.Save.DEFAULT_SETTINGS
    if defaults then v = defaults[key] end
    if v == nil then v = SETTING_DEFAULTS[key] end
  end
  return v
end

-- Settings are presentation preferences: the shell writes them straight into db.settings (there is no
-- Game setter). Everything else in db changes only through ns.Game.
function D.setSetting(key, value)
  local db = ns.db
  if not db then return end
  if type(db.settings) ~= "table" then db.settings = {} end
  db.settings[key] = value
end

function D.profile()
  local db = ns.db
  return db and db.profile or nil
end

function D.gold()
  local p = D.profile()
  return p and p.gold or 0
end

-- Calls ns.Game[name](db, ...). Returns nil, "noCore" when the core is not there.
function D.game(name, ...)
  local Game, db = ns.Game, ns.db
  if not (Game and Game[name] and db) then return nil, "noCore" end
  local value, extra = Game[name](db, ...)
  if D.presentProgress then D.presentProgress(extra) end
  return value, extra
end

-- Reason codes returned by ns.Game, as sentences.
local REASONS = {
  noCore = "The game core is not loaded.",
  alreadyChosen = "You have already picked a starter squad.",
  unknownStarter = "That squad does not exist.",
  runInProgress = "A run is already in progress.",
  unknownDungeon = "That dungeon does not exist.",
  locked = "That dungeon is still locked.",
  heroicLocked = "Heroic is still locked. Earn this dungeon's Cleared medal first.",
  noTeam = "Your team is empty. Add a creature first.",
  noRun = "There is no run in progress.",
  unknown = "That creature is not in your collection.",
  maxLevel = "Already at maximum level.",
  gold = "Not enough gold.",
  noEvolution = "This creature does not evolve.",
  choiceRequired = "Choose an evolved form first.",
  notMaxLevel = "Its level is too low to evolve.",
  missingItem = "You need the boss trophy first.",
  assistBusy = "Remove its assist assignment before adding it to this team.",
  badSlot = "That is not a team slot.",
  badTeam = "That is not a team.",
  leaderRequired = "A team needs a leader. Put another creature in the leader slot first.",
  inRun = "You can't change the team during a run.",
  noTarget = "No enemy can be hit right now.",
  funds = "Not enough Candles.",
  unknownRow = "The shop does not sell that.",
  unknownKind = "The shop cannot sell that yet.",
  noStarter = "Pick your starter squad first.",
  emptyPool = "There is nothing to draw right now.",
  downed = "Your team is down. Continue or give up first.",
  notDowned = "Your team is still standing.",
  noContinues = "This run has used its continues.",
  nothingToCharge = "No other skill needs charging.",
  lineCovered = "That line is covered by water or rubble.",
  missingAnyMaterial = "You need one material of any colour.",
  badHelper = "That helper can't be used. Pick another one.",
  helperTutorial = "Finish your first run in Elwynn Forest before borrowing a helper.",
}

function D.reason(code)
  if REASONS[code] then return REASONS[code] end
  if type(code) == "string" and code ~= "" then return code end
  return "That did not work."
end

-- Kept separate from layout so the continue-offer view can add one warning line.
function D.continueWarning(info)
  if not info and ns.Game and ns.db then info = ns.Game.continueInfo(ns.db) end
  return info and info.underleveled and "Low team level: a continue may not be enough." or nil
end

------------------------------------------------------------------------ creatures

function D.def(key)
  local c = ns.Creatures
  return key and c and c[key] or nil
end

function D.name(key)
  local def = D.def(key)
  return def and def.name or tostring(key or "?")
end

-- The creature's own icon, else the icon of its asset entry, else a question mark.
function D.icon(key)
  local def = D.def(key)
  if def then
    if def.icon then return def.icon end
    local assets = ns.AssetIds and ns.AssetIds.creatures
    if assets and def.asset then
      local a = assets[def.asset]
      if not a then
        -- Asset keys are camelCase; content keys are snake_case.
        local camel = def.asset:gsub("_(%a)", function(ch) return ch:upper() end)
        a = assets[camel]
      end
      if a and a.icon then return a.icon end
    end
  end
  return Theme.Icon("unknown")
end

function D.familyName(family)
  if not family then return "" end
  local Describe = ns.Describe
  if Describe and Describe.family then return Describe.family(family) end
  return family:sub(1, 1):upper() .. family:sub(2)
end

-- A creature's family with its second one, if any: "Peon/Gnome" (the Gnome Tinker).
function D.familyText(def)
  if type(def) ~= "table" then return "" end
  local s = D.familyName(def.family)
  if def.family2 then s = s .. "/" .. D.familyName(def.family2) end
  return s
end

function D.attrName(attr)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[attr]
  return info and info.name or tostring(attr or "")
end

-- "Frost" or "Frost / Nature", in the orb colours.
function D.attrText(def)
  if not def then return "" end
  local function paint(attr)
    if ns.Orbs and ns.Orbs.colorCode then return ns.Orbs.colorCode(attr, D.attrName(attr)) end
    return D.attrName(attr)
  end
  local text = paint(def.attr)
  if def.sub then text = text .. " / " .. paint(def.sub) end
  return text
end

function D.maxLevel(key)
  local P = ns.Progression
  if P and P.maxLevel then return P.maxLevel(key) end
  local def = D.def(key)
  return def and def.maxLevel or 1
end

-- The highest skill level this creature can reach (0 when its cooldown cannot drop any further).
function D.skillCap(key)
  local P = ns.Progression
  if P and P.skillCap then return P.skillCap(key) end
  return 0
end

-- Skill level of a collection entry: { level, cap, maxed, text }. text is the core's wording
-- ("Skill Lv 2: cd 5->3"), or "Skill Lv 0" before the first duplicate; nil when the creature has no cap.
function D.skill(entry)
  if not entry then return nil end
  local cap = D.skillCap(entry.key)
  local level = entry.skill or 0
  if cap <= 0 and level <= 0 then return nil end
  local Describe = ns.Describe
  local text = Describe and Describe.skillLevel and Describe.skillLevel(entry.key, level) or nil
  if not text then text = "Skill Lv " .. fmtInt(level) end
  return { level = level, cap = cap, maxed = level >= cap, text = text }
end

-- { hp, atk, rcv } at a level: what the creature brings to a run (Run.shownStats, #53): the level's stats with the
-- entry's plus points and limit break, then its stat awakenings and stat latents. Every screen shows this number.
-- `entry` may be a collection entry, a run member or a plain { key, level, skill } (then no plus, no latents).
function D.stats(key, level, entry)
  local Run = ns.Run
  if Run and Run.shownStats then
    local e = entry
    -- Without an entry of this creature: a preview, with a fresh recruit's awakenings (#54: all locked).
    if type(e) ~= "table" or e.key ~= key then e = { key = key, level = level or 1, awoken = 0 } end
    return Run.shownStats(e, level or e.level or 1)
  end
  local P = ns.Progression
  if P and P.stats then
    local s = P.stats(key, level or 1, entry)
    local def = D.def(key)
    if def and ns.Awaken and ns.Awaken.applyStats then s = ns.Awaken.applyStats(def, s) end
    return s
  end
  local def = D.def(key)
  local function first(range)
    if type(range) == "table" then return range[1] or 0 end
    return tonumber(range) or 0
  end
  if not def then return { hp = 0, atk = 0, rcv = 0 } end
  return { hp = first(def.hp), atk = first(def.atk), rcv = first(def.rcv) }
end

-- Tooltip for a creature's stat line: title, body. The layers of D.stats one per line, so the one number every
-- screen shows can be checked: level stats with plus points, the stat awakenings, the stat latents, the total.
function D.statsTip(key, level, entry)
  local s = D.stats(key, level, entry)
  local base = s.base or s
  local function line(label, v) return label .. Theme.Paint("hp", "HP ") .. fmtInt(v.hp) .. "   " .. Theme.Paint("atk", "ATK ") .. fmtInt(v.atk) .. "   " .. Theme.Paint("rcv", "RCV ") .. fmtInt(v.rcv) end
  local plus = (ns.Progression and ns.Progression.plusCount and type(entry) == "table") and ns.Progression.plusCount(entry) or 0
  local body = { line("Level " .. fmtInt(level or 1) .. (plus > 0 and (", +" .. fmtInt(plus) .. " points") or "") .. ":  ", base) }
  local function mults(list, label)
    if not (list and ns.Awaken and ns.Awaken.statMults) then return end
    local hm, am, rm = ns.Awaken.statMults({ awakenings = label == "Awakenings" and list or nil, latents = label == "Latent tokens" and list or nil })
    if hm == 1 and am == 1 and rm == 1 then return end
    local parts = {}
    local function pct(m, name) if m ~= 1 then parts[#parts + 1] = name .. " +" .. fmtInt(math.floor((m - 1) * 100 + 0.5)) .. "%" end end
    pct(hm, "HP"); pct(am, "ATK"); pct(rm, "RCV")
    body[#body + 1] = { label .. ": " .. table.concat(parts, ", "), "dim" }
  end
  mults(s.awakenings, "Awakenings")
  mults(s.latents, "Latent tokens")
  if #body > 1 then body[#body + 1] = line("In a run:  ", s) end
  body[#body + 1] = { "The same number on the Team screen, in Upgrades, in battle and on Results.", "dim" }
  return "Stats", body
end

function D.xpToNext(level)
  local P = ns.Progression
  if P and P.xpToNext then return P.xpToNext(level) end
  return nil
end

-- Current XP and the XP the next level needs; need is nil at the level cap.
function D.xp(entry)
  if not entry then return 0, nil end
  if (entry.level or 1) >= D.entryCap(entry) then return 0, nil end
  return entry.xp or 0, D.xpToNext(entry.level or 1)
end

-- { name, text, cd, icon } for an active skill at a skill level.
function D.active(key, skill)
  local a = ns.Actives and ns.Actives[key]
  if not a then return nil end
  local Describe, P = ns.Describe, ns.Progression
  return {
    name = a.name or key,
    text = Describe and Describe.activeEffects and Describe.activeEffects(key) or "",
    cd = P and P.cdMax and P.cdMax(key, skill or 0) or a.cd,
    icon = a.icon,
  }
end

-- { name, text } for a leader skill.
function D.leader(key)
  local l = ns.Leaders and ns.Leaders[key]
  if not l then return nil end
  local Describe = ns.Describe
  return {
    name = l.name or key,
    text = Describe and Describe.leaderEffects and Describe.leaderEffects(key) or "",
  }
end

function D.entry(uid)
  local p = D.profile()
  return uid and p and p.collection and p.collection[uid] or nil
end

-- The collection as a list: highest rarity first, then by name, then oldest first.
-- The collection's sort orders and attribute filters, in the order the Team screen's buttons cycle them.
D.COLLECTION_SORTS = {
  { key = "rarity", label = "Rarity", tip = "Rarest first, then by name." },
  { key = "level", label = "Level", tip = "Highest level first." },
  { key = "attr", label = "Colour", tip = "By colour: Fire, Frost, Nature, Holy, Shadow." },
  { key = "family", label = "Family", tip = "By family, so Murlocs sit together." },
  { key = "new", label = "Newest", tip = "Most recently recruited first." },
}
D.COLLECTION_FILTERS = { "fire", "frost", "nature", "holy", "shadow" }

local ATTR_RANK = { fire = 1, frost = 2, nature = 3, holy = 4, shadow = 5 }

-- All owned creatures. sortKey (default "rarity") is a D.COLLECTION_SORTS key; filterAttr (optional) keeps
-- only creatures of that colour, as main or second colour. Every order ends on name, then uid, so it is stable.
function D.collection(sortKey, filterAttr)
  local p = D.profile()
  local out = {}
  if filterAttr == "all" then filterAttr = nil end
  if p and type(p.collection) == "table" then
    for _, entry in pairs(p.collection) do
      local def = D.def(entry.key)
      if not filterAttr or (def and (def.attr == filterAttr or def.sub == filterAttr)) then
        out[#out + 1] = entry
      end
    end
  end
  local function rarity(e) local d = D.def(e.key); return d and d.rarity or 0 end
  local function tail(a, b)
    local na, nb = D.name(a.key), D.name(b.key)
    if na ~= nb then return na < nb end
    return (a.uid or 0) < (b.uid or 0)
  end
  local less
  if sortKey == "level" then
    less = function(a, b)
      local la, lb = a.level or 1, b.level or 1
      if la ~= lb then return la > lb end
      local ra, rb = rarity(a), rarity(b)
      if ra ~= rb then return ra > rb end
      return tail(a, b)
    end
  elseif sortKey == "attr" then
    less = function(a, b)
      local da, db = D.def(a.key), D.def(b.key)
      local xa, xb = ATTR_RANK[da and da.attr or ""] or 9, ATTR_RANK[db and db.attr or ""] or 9
      if xa ~= xb then return xa < xb end
      local ra, rb = rarity(a), rarity(b)
      if ra ~= rb then return ra > rb end
      return tail(a, b)
    end
  elseif sortKey == "family" then
    less = function(a, b)
      local da, db = D.def(a.key), D.def(b.key)
      local fa, fb = D.familyName(da and da.family), D.familyName(db and db.family)
      if fa ~= fb then return fa < fb end
      local ra, rb = rarity(a), rarity(b)
      if ra ~= rb then return ra > rb end
      return tail(a, b)
    end
  elseif sortKey == "new" then
    less = function(a, b) return (a.uid or 0) > (b.uid or 0) end
  else
    less = function(a, b)
      local ra, rb = rarity(a), rarity(b)
      if ra ~= rb then return ra > rb end
      return tail(a, b)
    end
  end
  table.sort(out, less)
  return out
end

-- The number of creatures owned (the filter does not change it).
function D.collectionCount()
  local p = D.profile()
  local n = 0
  if p and type(p.collection) == "table" then
    for _ in pairs(p.collection) do n = n + 1 end
  end
  return n
end

function D.teamSize()
  return ns.Profile and ns.Profile.TEAM_SIZE or 5
end

-- The active team: a table of uids by slot (with holes) and its index.
function D.team()
  local p = D.profile()
  if not p or type(p.teams) ~= "table" then return {}, 1 end
  local idx = p.activeTeam or 1
  return p.teams[idx] or {}, idx
end

function D.teamSlotOf(uid)
  local team = D.team()
  for slot = 1, D.teamSize() do
    if team[slot] == uid then return slot end
  end
  return nil
end

-- Average level of the active team's members (rounded to the nearest level), and how many there are.
function D.teamLevel()
  local team = D.team()
  local sum, n = 0, 0
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    if entry then sum, n = sum + (entry.level or 1), n + 1 end
  end
  if n == 0 then return 0, 0 end
  return floor(sum / n + 0.5), n
end

-- The first member of the active team whose active skill is a damage shield, as
-- { skill = "Thick Hide", creature = "Young Forest Bear", text = "cuts the damage you take by 40% for 3 turns" },
-- or nil when no one has one.
function D.teamShield()
  local team = D.team()
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    local def = entry and D.def(entry.key)
    local active = def and def.active and ns.Actives and ns.Actives[def.active]
    for _, e in ipairs(active and type(active.effects) == "table" and active.effects or {}) do
      if type(e) == "table" and e.kind == "shield" and (tonumber(e.reduce) or 0) > 0 then
        local pct = floor((tonumber(e.reduce) or 0) * 100 + 0.5)
        local turns = tonumber(e.turns) or 1
        local text = pct >= 50 and "halves the damage you take" or ("cuts the damage you take by " .. fmtInt(pct) .. "%")
        text = text .. " for " .. fmtInt(turns) .. (turns == 1 and " turn" or " turns")
        return { skill = active.name or def.active, creature = D.name(entry.key), text = text }
      end
    end
  end
  return nil
end

-- The helper (#62): slot 6, borrowed for each run, never one of the player's own creatures.
D.HELPER_TIP = "Slot 6 holds a helper you borrow for each run. Its leader skill works alongside your leader's."
D.HELPER_HOW = "Pick one from friends, guildmates or wandering adventurers."

function D.helperSlot()
  return ns.Profile and ns.Profile.HELPER_SLOT or 5
end

-- { hp, rcv, moveTime, leader, leaderName, leaderText, helper, helperName, helperText, helperSlot,
--   helperUid } for the active team, or nil. leaderText / helperText are the core's full sentences
-- ("Mrglglgl!: Murloc HP x1.3. ..."); helper* are nil while no helper is borrowed for slot 6.
function D.teamPreview()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.teamPreview and db and db.profile) then return nil end
  -- A helper picked for the next run (#39) previews in slot 6; nil keeps the call as before.
  local helper = D.pickedHelperRecord and D.pickedHelperRecord() or nil
  local ok, preview = pcall(Game.teamPreview, db, nil, helper and { helper = helper } or nil)
  if ok and type(preview) == "table" then return preview end
  return nil
end

-- Tooltip for a creature: title, body lines. info = { key=, level=, skill=, awoken= } (a collection entry works as is).
-- awoken (#54): the unlock count, nil = all unlocked; a preview of a creature the player does not own passes 0.
function D.creatureTooltip(info)
  local def = D.def(info.key)
  local body = {}
  if not def then return D.name(info.key), body end
  local level = info.level or 1
  local s = D.stats(info.key, level, info)
  local stars = string.rep("*", def.rarity or 1)
  body[#body + 1] = D.attrText(def) .. "  " .. D.familyText(def) .. "  " .. Theme.Paint("gold", stars)
  body[#body + 1] = { "Level " .. fmtInt(level) .. " / " .. fmtInt(D.entryCap(info)), "dim" }
  body[#body + 1] = "HP " .. fmtInt(s.hp) .. "   ATK " .. fmtInt(s.atk) .. "   RCV " .. fmtInt(s.rcv)
  -- Awakenings (#5): one line each, icon first (UI/Data/Awakenings.lua); locked ones (#54) dimmed, the count in the heading.
  local awakenings = D.awakeningLines and D.awakeningLines(info) or {}
  if #awakenings > 0 then
    body[#body + 1] = " "
    body[#body + 1] = { D.awakeningHeading and D.awakeningHeading(info) or "Awakenings", "gold" }
    for _, line in ipairs(awakenings) do body[#body + 1] = line end
  end
  local equipped = info.uid and D.teamActive and D.teamActive(info)
  local active = equipped and equipped.active or D.active(def.active, info.skill)
  if active then
    body[#body + 1] = " "
    body[#body + 1] = { "Active: " .. active.name .. " (cooldown " .. fmtInt(active.cd or 0) .. ")", "gold" }
    body[#body + 1] = active.text
    if equipped then body[#body + 1] = equipped.line end
    local skill = D.skill(info)
    if equipped then skill = equipped.skill end
    if skill then
      body[#body + 1] = { skill.text .. (skill.maxed and " (max)" or (" (max Lv " .. fmtInt(skill.cap) .. ")")), "skill" }
    end
  end
  local leader = D.leader(def.leader)
  if leader then
    body[#body + 1] = " "
    body[#body + 1] = { "Leader skill: " .. leader.name, "gold" }
    body[#body + 1] = leader.text
  end
  local evoText, evoGold = D.evolveNeeds(info.key)
  if evoText then
    body[#body + 1] = " "
    body[#body + 1] = { "Evolves into " .. D.name(def.evolvesTo) .. ". " .. evoText ..
      (evoGold and (" + " .. evoGold) or "") .. ".", "goldBright" }
  end
  if def.flavor then
    body[#body + 1] = " "
    body[#body + 1] = { "\"" .. def.flavor .. "\"", "dim" }
  end
  local c = Theme.rarity[def.rarity or 1] or Theme.colors.text
  return Theme.Paint(c, def.name or info.key), body
end

------------------------------------------------------------------------ training and evolution

-- The core's one-line evolution requirement ("Needs: level 12 + Hogger's Trophy Paw") and its gold cost
-- ("500 gold" or nil). nil when the creature does not evolve.
function D.evolveNeeds(key)
  local Describe = ns.Describe
  if Describe and Describe.evolveNeeds then return Describe.evolveNeeds(key) end
  return nil
end

-- The level a creature must reach to evolve: the core's rule, else the level its requirement line names,
-- else its level cap (the rule before Revision 2).
function D.evolveLevel(key)
  local P = ns.Progression
  if P and P.evolveLevel then
    local ok, level = pcall(P.evolveLevel, key)
    if ok and type(level) == "number" then return level end
  end
  local needs = D.evolveNeeds(key)
  local named = type(needs) == "string" and tonumber(needs:match("level (%d+)")) or nil
  return named or D.maxLevel(key)
end

function D.itemName(key)
  local it = ns.Items and ns.Items[key]
  return it and it.name or tostring(key or "?")
end

function D.itemIcon(key)
  local it = ns.Items and ns.Items[key]
  return it and it.icon or Theme.Icon("chest")
end

-- Does any creature evolve with this item?
function D.itemEvolves(key)
  for _, c in pairs(ns.Creatures or {}) do
    if type(c) == "table" and c.evolveItem == key then return true end
  end
  return false
end

-- What an item is for, from the core ("Evolves Wolf Master Nandos"), or nil.
function D.itemUse(key)
  local Describe = ns.Describe
  if not (Describe and Describe.itemUse) then return nil end
  local ok, text = pcall(Describe.itemUse, key)
  return ok and type(text) == "string" and text or nil
end

-- { cost, can, reason, catchUp, full } for one Training level, or nil when the creature is unknown.
-- The price is the core's own (Game.trainCost: the one Game.train charges). catchUp = the cheaper price for
-- a creature well below the collection's highest level; full = the normal price it replaces.
function D.train(uid)
  local entry, P = D.entry(uid), ns.Progression
  if not entry or not (P and P.trainCost) then return nil end
  local level = entry.level or 1
  local cost, catchUp
  local Game, db = ns.Game, ns.db
  if Game and Game.trainCost and db then
    local ok, c, cheap = pcall(Game.trainCost, db, uid)
    if ok and type(c) == "number" then cost, catchUp = c, cheap and true or false end
  end
  local full = P.trainCost(level)
  if cost == nil then cost = full end   -- a core without catch-up prices, or a creature at its cap
  local info = { cost = cost, can = true, level = level, catchUp = catchUp and cost < full or false, full = full }
  if level >= D.entryCap(entry) then
    info.can, info.reason, info.cost = false, D.reason("maxLevel"), nil
  elseif D.run() then
    -- No upgrade during a run (#53): the same refusal as evolve, limit break and plus points.
    info.can, info.reason = false, D.reason("inRun")
    local now, nxt = D.stats(entry.key, level, entry), D.stats(entry.key, level + 1, entry)
    info.toLevel = level + 1
    info.gain = { hp = nxt.hp - now.hp, atk = nxt.atk - now.atk, rcv = nxt.rcv - now.rcv }
  else
    -- What the level buys: the next level and the stats it adds.
    local now, nxt = D.stats(entry.key, level, entry), D.stats(entry.key, level + 1, entry)
    info.toLevel = level + 1
    info.gain = { hp = nxt.hp - now.hp, atk = nxt.atk - now.atk, rcv = nxt.rcv - now.rcv }
    if D.gold() < info.cost then
      info.can, info.reason = false, D.reason("gold")
    end
  end
  return info
end

-- #80: what gold still buys once Train has closed at the cap (Game.capSinks), for Team's Train line and the disabled
-- button's tooltip: { line, tip = { lines }, reason }, or nil while the creature can still train (or without the core call).
function D.trainCap(uid)
  local Game, db = ns.Game, ns.db
  if not (Game and Game.capSinks and db) then return nil end
  local ok, sinks = pcall(Game.capSinks, db, uid)
  if not ok or type(sinks) ~= "table" then return nil end
  local fmt = ns.Util.fmtThousands
  local function itemName(key) local it = key and ns.Items and ns.Items[key] return it and it.name or tostring(key) end
  local line, tip, reason = "at its final cap.", { "At its final level cap, with every plus point bought." }, nil
  for _, s in ipairs(sinks) do
    if s.kind == "limitBreak" then
      -- What is held goes in the tooltip: the line stays inside 364 px with the longest material name and 5-digit gold.
      line = "at the cap. Limit break: " .. fmt(s.gold) .. " gold, " .. itemName(s.item) .. " x" .. fmt(s.count) .. "."
      tip = { "At the level cap. A limit break in Upgrades raises the cap to " .. fmt(s.cap) .. ".",
        "It costs " .. fmt(s.gold) .. " gold and " .. itemName(s.item) .. " x" .. fmt(s.count) .. ". You have " .. fmt(s.have) .. "." }
      reason = "Train opens again after a limit break."
      break
    elseif s.kind == "plus" then
      line = "at its final cap. Plus points in Upgrades: " .. fmt(s.gold) .. " gold each."
      tip = { "At its final level cap.",
        "Plus points in Upgrades still raise its stats: " .. fmt(s.gold) .. " gold and one material each." }
      break
    end
  end
  return { line = line, tip = tip, reason = reason }
end

-- Wave 8: a bulk Train quote (Game.trainQuote) for Team's "Train x5" (n = 5) and "Train to max" (n = nil):
-- { from, to, levels, cost, max, catchUp, can, reason, asked }, or nil at the cap (or without the core call). During a run
-- the quote is { levels = 0, can = false, reason } (#110: Team then hides the bulk buttons). levels may be fewer than asked:
-- the cap or the gold stops it; can = false when not even one level is paid for.
function D.trainBulk(uid, n)
  local Game, db = ns.Game, ns.db
  if not (Game and Game.trainQuote and db) then return nil end
  local ok, q, why = pcall(Game.trainQuote, db, uid, n)
  if not ok then return nil end
  if type(q) ~= "table" then
    if why == "inRun" then return { levels = 0, cost = 0, can = false, reason = D.reason("inRun"), asked = n } end
    return nil
  end
  q.asked = n
  q.can = (q.levels or 0) >= 1
  if not q.can then q.reason = D.reason("gold") end
  return q
end

-- Evolution requirements, or nil when the creature has no evolution:
-- { to, toName, needLevel, level, item, itemName, itemHave, gold, can, reason, lines = { {text, met} } }
function D.evolve(uid, target)
  local entry = D.entry(uid)
  local def = entry and D.def(entry.key)
  if not def or not def.evolvesTo then return nil end
  local p = D.profile()
  local info = {
    to = target or def.evolvesTo, toName = D.name(target or def.evolvesTo),
    needLevel = D.evolveLevel(entry.key), level = entry.level or 1,
    item = def.evolveItem, gold = def.evolveGold or 0, lines = {},
  }
  -- Wave 11: the skill the evolution trades away and the one it brings, by name, for the confirm (every form renames it).
  local fromA, toA = ns.Actives[def.active], ns.Actives[(D.def(info.to) or {}).active]
  if fromA and toA and fromA.name ~= toA.name then info.fromSkill, info.toSkill = fromA.name, toA.name end
  info.choices = ns.Progression.evolutionChoices(entry.key)
  info.results = {}
  for _, key in ipairs(info.choices) do
    local c = D.def(key)
    local stats = ns.Progression.stats(key, entry.level, entry)
    local activeText, leaderText = ns.Describe.evolutionSkills(key, entry.skill)
    info.results[#info.results + 1] = { key = key, name = D.name(key), icon = c.icon,
      activeText = activeText, leaderText = leaderText,
      summary = "HP " .. fmtInt(stats.hp) .. "  ATK " .. fmtInt(stats.atk) .. "  RCV " .. fmtInt(stats.rcv),
      detail = "Level cap " .. fmtInt(c.maxLevel + ns.Progression.limitBonus(entry)) .. ". Active: " .. ns.Describe.active(c.active) ..
        " Leader: " .. ns.Describe.leader(c.leader) }
  end
  info.needs, info.needsGold = D.evolveNeeds(entry.key)
  local levelMet = info.level >= info.needLevel
  -- Wave 10: a late step (`evolveAtCap`) says its level comes after limit breaks.
  info.atCap = def.evolveAtCap and true or nil
  info.lines[#info.lines + 1] = { "Level " .. fmtInt(info.needLevel) .. (info.atCap and ", after limit breaks" or "") ..
    " (now " .. fmtInt(info.level) .. ")", levelMet }
  if info.item then
    info.itemName = D.itemName(info.item)
    info.itemHave = p and p.items and p.items[info.item] or 0
    info.lines[#info.lines + 1] = { info.itemName, info.itemHave >= 1 }
  end
  if info.gold > 0 then
    info.lines[#info.lines + 1] = { ns.Util.fmtThousands(info.gold) .. " gold", D.gold() >= info.gold }
  end
  local P = ns.Progression
  if P and P.canEvolve and p then
    local ok, reason = P.canEvolve(p, entry)
    info.can = ok and true or false
    if not ok then
      -- The core's code for a low level is still "notMaxLevel", whatever the level it asks for.
      info.reason = (not levelMet) and ((info.atCap and "Limit-break it and reach level " or "It must reach level ")
        .. fmtInt(info.needLevel) .. " first.") or D.reason(reason)
      if reason == "missingItem" and ns.Items[info.item] and ns.Items[info.item].kind == "material" then
        info.reason = "Missing: " .. info.itemName .. "."
      end
    end
  else
    info.can, info.reason = false, D.reason("noCore")
  end
  -- No upgrade during a run (#53): the button says so instead of lighting up for a refusal.
  if info.can and D.run() then info.can, info.reason = false, D.reason("inRun") end
  return info
end

