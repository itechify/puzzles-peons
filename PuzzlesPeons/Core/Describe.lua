local ADDON, ns = ...
-- Human-readable text for tooltips: actives, leader skills, enemy intents, statuses, stat lines.
-- Pure. Numbers always go through Util.fmt* (never tostring), so Lua 5.1 and 5.3 print the same.

local Describe = {}
ns.Describe = Describe

local Util = ns.Util
local fmtInt, fmtMult = Util.fmtInt, Util.fmtMult

local function orbName(t)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[t]
  return info and info.name or tostring(t)
end

local FAMILY = {
  murloc = "Murloc", kobold = "Kobold", gnoll = "Gnoll", beast = "Beast", elemental = "Elemental",
  undead = "Undead", dragonkin = "Dragonkin", defias = "Defias", peon = "Peon", ogre = "Ogre",
  worgen = "Worgen", naga = "Naga", twilight = "Twilight", gnome = "Gnome", mechanical = "Machine",
}
function Describe.family(f) return FAMILY[f] or (f and (f:sub(1, 1):upper() .. f:sub(2)) or "") end

-- A creature's family, and its second family when it has one: "Peon/Gnome".
function Describe.familyText(c)
  if type(c) ~= "table" then return "" end
  local s = Describe.family(c.family)
  if c.family2 then s = s .. "/" .. Describe.family(c.family2) end
  return s
end

local function pct(x) return fmtInt(x * 100) .. "%" end

local function seconds(x)
  local r = math.floor(x * 10 + 0.5) / 10
  if r == math.floor(r) then return fmtInt(r) .. " s" end
  return string.format("%.1f s", r)
end
Describe.seconds = seconds

local function turns(n)
  return fmtInt(n) .. (n == 1 and " turn" or " turns")
end
Describe.turns = turns

local function orbList(from)
  if type(from) == "table" then
    local names = {}
    for _, t in ipairs(from) do names[#names + 1] = orbName(t) end
    return table.concat(names, " and ")
  end
  return orbName(from)
end

-- "Murloc ", "Beast and Gnoll ", "Fire ", "Kobold Fire " or "" (everyone).
local function who(e)
  local s = ""
  if e.families then
    local names = {}
    for _, f in ipairs(e.families) do names[#names + 1] = Describe.family(f) end
    s = table.concat(names, " and ") .. " "
  elseif e.family then
    s = Describe.family(e.family) .. " "
  end
  local attr = e.attr or e.forAttr
  if attr then s = s .. orbName(attr) .. " " end
  return s
end

------------------------------------------------------------------------ actives

-- ctx (optional) = { atk = the user's ATK, rcv = the team's RCV } for live numbers.
local function effectText(e, ctx)
  local k = e.kind
  if k == "convert" then return "Turn " .. orbList(e.from) .. " orbs into " .. orbName(e.to)
  elseif k == "spawn" then return "Create " .. fmtInt(e.n) .. " " .. orbName(e.type) .. " orbs"
  elseif k == "delay" then return "Delay all enemies by " .. turns(e.turns)
  elseif k == "shield" then return "Take " .. pct(e.reduce) .. " less damage for " .. turns(e.turns)
  elseif k == "heal" then
    if ctx and ctx.rcv then return "Heal " .. fmtInt(math.floor(ctx.rcv * e.rcvMult)) .. " HP" end
    return "Heal " .. fmtMult(e.rcvMult) .. " team RCV"
  elseif k == "healPct" then return "Heal " .. pct(e.pct) .. " of max HP"
  elseif k == "cure" then return "Cure poison"
  elseif k == "cleanse" then return "Turn Blight and Poison orbs into Heal and cure poison"
  elseif k == "buff" then
    local subject = who(e)
    if subject == "" then subject = "Team " end
    return subject .. "ATK " .. fmtMult(e.atkMult) .. " for " .. turns(e.turns)
  elseif k == "moveTime" then return "+" .. seconds(e.seconds) .. " move time for " .. turns(e.turns)
  elseif k == "gravity" then return "Deal " .. pct(e.pct) .. " of every enemy's current HP"
  elseif k == "strike" then
    local attr = e.attr and (orbName(e.attr) .. " ") or ""
    if ctx and ctx.atk then
      return "Strike the target for " .. fmtInt(ctx.atk * e.atkMult) .. " " .. attr .. "damage"
    end
    return "Strike the target for " .. fmtMult(e.atkMult) .. " ATK " .. attr .. "damage"
  elseif k == "reroll" then return "Replace the whole board"
  elseif k == "drain" then return "Drain the water from every flooded cell"
  elseif k == "unlock" then return "Unlock every locked orb"
  elseif k == "defuse" then return "Defuse every bomb into a " .. orbName(e.to or "fire") .. " orb"
  elseif k == "boardChange" then
    local names = {}
    for _, t in ipairs(e.types or {}) do names[#names + 1] = orbName(t) end
    local list = #names <= 1 and (names[1] or "") or (table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names])
    return "Turn the whole board into " .. list .. " orbs"
  elseif k == "makeRow" then
    local r = e.row or 1
    local where = (r == -1 and "the bottom row") or (r == 1 and "the top row")
      or (r < 0 and ("row " .. fmtInt(-r) .. " from the bottom")) or ("row " .. fmtInt(r))
    return "Make " .. where .. " all " .. orbName(e.type) .. " orbs"
  elseif k == "makeCol" then
    local c = e.col or 1
    local where = (c == 1 and "the left column") or (c == -1 and "the right column")
      or (c < 0 and ("column " .. fmtInt(-c) .. " from the right")) or ("column " .. fmtInt(c))
    return "Make " .. where .. " all " .. orbName(e.type) .. " orbs"
  elseif k == "haste" then return "Charge the team's other skills by " .. turns(e.turns)
  elseif k == "addCombos" then return "Your next move counts " .. fmtInt(e.n) .. " extra combos"
  elseif k == "noSkyfall" then return "Skyfall makes no new matches for " .. turns(e.turns)
  elseif k == "enhance" then
    local pctText = fmtInt(((ns.Combat and ns.Combat.PLUS_PCT) or 0.06) * 100) .. "%"
    if e.of ~= nil then return "Enhance every " .. orbList(e.of) .. " orb (+" .. pctText .. " to its combo when matched)" end
    return "Enhance " .. fmtInt(e.n or 0) .. " random orbs (+" .. pctText .. " to their combos when matched)"
  elseif k == "attributeChange" then
    if e.target == "self" then return "Attack as " .. orbName(e.attr) .. " for " .. turns(e.turns) end
    return "Your team attacks as " .. orbName(e.attr) .. " for " .. turns(e.turns)
  end
  return k
end

-- "Tide Call: Create 4 Frost orbs. Cooldown 5."
-- opts.skill = skill level (reduces the cooldown); opts.member (a run member, for strike damage) and
-- opts.rcv (team RCV, for heals) add live numbers.
function Describe.active(key, opts)
  opts = opts or {}
  local a = ns.Actives[key]
  if not a then return "" end
  local ctx = { atk = opts.member and opts.member.atk, rcv = opts.rcv }
  local parts = {}
  for _, e in ipairs(a.effects) do parts[#parts + 1] = effectText(e, ctx) end
  local cd = (opts.member and opts.member.cdMax) or ns.Progression.cdMax(key, opts.skill or 0)
  return a.name .. ": " .. table.concat(parts, ". ") .. ". Cooldown " .. fmtInt(cd) .. "."
end

-- Just the effect sentence, without name and cooldown. member (run member) and teamRcv (run.rcv) are
-- optional and add live numbers: "Heal 440 HP" instead of "Heal x4 team RCV".
function Describe.activeEffects(key, member, teamRcv)
  local a = ns.Actives[key]
  if not a then return "" end
  local ctx = { atk = member and member.atk, rcv = teamRcv }
  local parts = {}
  for _, e in ipairs(a.effects) do parts[#parts + 1] = effectText(e, ctx) end
  return table.concat(parts, ". ") .. "."
end

------------------------------------------------------------------------ leaders

-- Who a conditional leader effect applies to (bigMatch's own `attr` is the combo, not a filter).
local function condWho(e)
  return who({ family = e.family, families = e.families, attr = e.forAttr })
end

local function joinAnd(list)
  if #list <= 1 then return list[1] or "" end
  return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- "x1.5 / x2.5 / x3.5 at 3 / 4 / 5" for an effect that steps up from n, until max or `top`.
local function steps(e, top)
  local mults, counts = {}, {}
  for n = e.n, top do
    local m = e.atk + (e.step or 0) * (n - e.n)
    if e.max and m > e.max then m = e.max end
    mults[#mults + 1] = fmtMult(m)
    counts[#counts + 1] = fmtInt(n)
    if e.max and m >= e.max then break end
  end
  return table.concat(mults, " / ") .. " at " .. table.concat(counts, " / ")
end

local function leaderEffectText(e)
  local k = e.kind
  if k == "stat" then
    local bits = {}
    if e.atk and e.atk ~= 1 then bits[#bits + 1] = "ATK " .. fmtMult(e.atk) end
    if e.hp and e.hp ~= 1 then bits[#bits + 1] = "HP " .. fmtMult(e.hp) end
    if e.rcv and e.rcv ~= 1 then bits[#bits + 1] = "RCV " .. fmtMult(e.rcv) end
    local subject = who(e)
    if subject == "" then subject = "Team " end
    return subject .. table.concat(bits, ", ")
  elseif k == "combos" or k == "bigMatch" or k == "rainbow" or k == "attrsAll" or k == "multiCombo" then
    local subject = condWho(e)
    if subject == "" then subject = "Team " end
    local head = subject .. "ATK " .. ((e.base and e.base ~= 1) and (fmtMult(e.base) .. ", ") or "")
    if k == "combos" then
      local s = head .. fmtMult(e.atk) .. " at " .. fmtInt(e.n) .. "+ combos"
      if e.step then s = s .. " (+" .. fmtMult(e.step):sub(2) .. " per extra combo" ..
        (e.max and (", up to " .. fmtMult(e.max)) or "") .. ")" end
      return s
    elseif k == "bigMatch" then
      return head .. fmtMult(e.atk) .. " when a " .. (e.attr and (orbName(e.attr) .. " ") or "") ..
        "combo has " .. fmtInt(e.n) .. "+ orbs"
    elseif k == "rainbow" then
      if e.step then return head .. steps(e, 5) .. " attributes matched" end
      return head .. fmtMult(e.atk) .. " when " .. fmtInt(e.n) .. "+ attributes are matched"
    elseif k == "multiCombo" then
      return head .. fmtMult(e.atk) .. " at " .. fmtInt(e.n) .. "+ separate " .. orbName(e.attr) .. " combos"
    end
    local names = {}
    for _, t in ipairs(e.attrs or {}) do names[#names + 1] = orbName(t) end
    return head .. fmtMult(e.atk) .. " when " .. joinAnd(names) ..
      (#names == 2 and " are both matched" or " are all matched")
  elseif k == "rows" or k == "connected" or k == "shape" or k == "hpAbove" or k == "hpBelow" then
    local condition
    if k == "rows" then condition = fmtInt(e.n) .. "+ full " .. orbName(e.attr) .. " rows"
    elseif k == "connected" then condition = fmtInt(e.n) .. "+ connected " .. orbName(e.attr) .. " orbs"
    elseif k == "shape" then condition = "a " .. orbName(e.attr) .. " " .. e.shape
    else condition = "HP " .. (k == "hpAbove" and "above " or "below ") .. pct(e.pct) end
    if e.reduce then
      return "Take " .. pct(e.reduce) .. " less damage with " .. condition ..
        (e.base and ("; otherwise " .. pct(e.base) .. " less") or "")
    end
    local subject = condWho(e)
    if subject == "" then subject = "Team " end
    return subject .. "ATK " .. fmtMult(e.base or 1) .. ", " .. fmtMult(e.atk) .. " with " .. condition
  elseif k == "followUp" then
    return "Deal " .. fmtInt(e.amount) .. (e.attr and (" " .. orbName(e.attr)) or " fixed") .. " damage after " .. fmtInt(e.n) .. "+ combos"
  elseif k == "autoHeal" then return "Heal " .. fmtInt(e.amount) .. " HP after a turn with a match"
  elseif k == "moveTime" then return "+" .. seconds(e.seconds) .. " move time"
  elseif k == "boardSize" then return "Battles on a " .. tostring(e.size) .. " board when leading"
  elseif k == "damageReduction" then return "Take " .. pct(e.pct) .. " less damage"
  elseif k == "healMult" then return "Heal " .. fmtMult(e.mult)
  end
  return k
end

-- "Mrglglgl!: Murloc ATK x2, HP x1.3."
function Describe.leader(key)
  local l = ns.Leaders[key]
  if not l then return "" end
  local parts = {}
  for _, e in ipairs(l.effects) do parts[#parts + 1] = leaderEffectText(e) end
  return l.name .. ": " .. table.concat(parts, ". ") .. "."
end

-- Who a leader skill favours, for the helper line "Works best with: Gnolls, Beasts" (Revision 3): the
-- family (plural) and attribute names its effects filter on, in effect order, without repeats. Empty
-- when every effect applies to the whole team. bigMatch's own `attr` is the combo, not a filter.
local FAMILY_PLURAL = {
  murloc = "Murlocs", kobold = "Kobolds", gnoll = "Gnolls", beast = "Beasts", elemental = "Elementals",
  undead = "Undead", dragonkin = "Dragonkin", defias = "Defias", peon = "Peons", ogre = "Ogres",
  worgen = "Worgen", naga = "Naga", twilight = "Twilight", gnome = "Gnomes", mechanical = "Machines",
  quilboar = "Quilboar", -- #77
  scarlet = "Scarlet", -- #85
}
function Describe.familyPlural(f)
  return FAMILY_PLURAL[f] or (Describe.family(f) .. "s")
end

function Describe.leaderAffinity(key)
  local l = ns.Leaders and ns.Leaders[key]
  local out, seen = {}, {}
  local function add(name)
    if name and name ~= "" and not seen[name] then seen[name] = true; out[#out + 1] = name end
  end
  for _, e in ipairs(l and l.effects or {}) do
    if e.families then for _, f in ipairs(e.families) do add(Describe.familyPlural(f)) end end
    if e.family then add(Describe.familyPlural(e.family)) end
    local attr = e.forAttr
    if e.kind == "stat" then attr = e.attr end
    if attr then add(orbName(attr)) end
  end
  return out
end

function Describe.leaderEffects(key)
  local l = ns.Leaders[key]
  if not l then return "" end
  local parts = {}
  for _, e in ipairs(l.effects) do parts[#parts + 1] = leaderEffectText(e) end
  return table.concat(parts, ". ") .. "."
end

------------------------------------------------------------------------ enemy intents

-- "A and B", "A, B and C".
local function joinAndNames(list)
  if #list <= 1 then return list[1] or "" end
  return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- Short intent text: "Savage Maul: 540 dmg", "Twin Slash: 2x 60 dmg", "Plague: 3 Blight orbs".
-- run (optional) names the bound team member.
function Describe.intent(intent, run)
  if not intent then return "" end
  local a, name = intent.action, intent.text or ""
  local body
  if a == "attack" then
    if (intent.hits or 1) > 1 then
      body = fmtInt(intent.hits) .. "x " .. fmtInt(intent.amount) .. " dmg"
    else
      body = fmtInt(intent.amount) .. " dmg"
    end
    -- #85: Herod's Whirlwind also leaves orbs spinning.
    if intent.spin then body = body .. ", then " .. fmtInt(intent.spin) .. " orbs spin" end
  elseif a == "revive" then body = Describe.reviveWhat(intent) -- #85
  elseif a == "blight" then body = fmtInt(intent.n) .. " Blight orbs"
  elseif a == "poison" then body = "poison " .. fmtInt(intent.amount) .. "/turn, " .. turns(intent.turns)
  elseif a == "bind" then
    local function nameOf(slot)
      local m = run and run.team and run.team[slot]
      return m and ns.Creatures[m.key] and ns.Creatures[m.key].name or ("slot " .. fmtInt(slot or 0))
    end
    if type(intent.slots) == "table" and #intent.slots > 1 then
      local names = {}
      for _, slot in ipairs(intent.slots) do names[#names + 1] = nameOf(slot) end
      body = "binds " .. joinAndNames(names) .. ", " .. turns(intent.turns)
    else
      body = "binds " .. nameOf(intent.slot) .. ", " .. turns(intent.turns)
    end
  elseif a == "shield" then body = "takes " .. pct(intent.reduce) .. " less damage, " .. turns(intent.turns)
  elseif a == "absorb" then body = "absorbs " .. orbName(intent.attr) .. ", " .. turns(intent.turns)
  elseif a == "damageVoid" then body = "voids hits >= " .. fmtInt(intent.threshold) .. ", " .. turns(intent.turns)
  elseif a == "damageAbsorb" then body = "heals from hits of " .. Util.fmtThousands(intent.threshold) .. "+, " .. turns(intent.turns)
  elseif a == "resolve" then body = "survives lethal hits above " .. fmtInt(intent.threshold * 100) .. "% HP, " .. turns(intent.turns)
  elseif a == "comboShield" then body = "immune below " .. fmtInt(intent.combos) .. " combos, " .. turns(intent.turns)
  elseif a == "haste" then body = "-" .. seconds(intent.seconds) .. " move time, " .. turns(intent.turns)
  elseif a == "heal" then body = "heals " .. fmtInt(intent.amount) .. " HP"
  elseif a == "convert" then body = "every " .. orbName(intent.from) .. " orb turns " .. orbName(intent.to)
  elseif a == "phase" then body = "can't be hit, " .. turns(intent.turns)
  elseif a == "skillDelay" then body = "skills delayed " .. turns(intent.amount)
  elseif a == "leaderSwap" then body = "swaps leader, " .. turns(intent.turns)
  elseif a == "atkDown" then body = "ATK -" .. pct(intent.reduce) .. ", " .. turns(intent.turns)
  elseif a == "rcvDown" then body = "RCV -" .. pct(intent.reduce) .. ", " .. turns(intent.turns)
  elseif a == "awokenBind" then body = "awakenings off, " .. turns(intent.turns)
  elseif a == "attributeChange" then body = "team becomes " .. (intent.attr or "shadow") .. ", " .. turns(intent.turns)
  elseif a == "veil" then body = "Heal orbs heal " .. pct(1 - (intent.mult or 1)) .. " less, " .. turns(intent.turns)
  elseif a == "flood" then
    -- The cave-in buries cells (rubble over the water overlay); every other flood floods.
    local verb = intent.area == "cavein" and "buries " or "floods "
    body = verb .. Describe.floodWhere(intent) .. ", " .. turns(intent.turns or 1)
  elseif a == "bombs" then
    body = fmtInt(intent.n or 0) .. (intent.n == 1 and " bomb, " or " bombs, ") .. fmtInt(intent.amount or 0)
      .. " dmg each after " .. turns(intent.fuse or 1)
  elseif a == "lock" then body = Describe.lockWhat(intent)
  elseif a == "poisonOrbs" then body = fmtInt(intent.n or 0) .. " Poison orbs"
  elseif a == "dim" then body = "dims " .. fmtInt(intent.n or 0) .. (intent.n == 1 and " orb, " or " orbs, ") .. turns(intent.turns or 1)
  elseif a == "tape" then body = "tapes " .. Describe.tapeWhat(intent) .. ", " .. turns(intent.turns or 1)
  elseif a == "clouds" then body = "covers a " .. fmtInt(intent.w or 0) .. "x" .. fmtInt(intent.h or 0) .. " patch, " .. turns(intent.turns or 1)
  elseif a == "hide" then body = "hides " .. fmtInt(intent.n or 0) .. (intent.n == 1 and " orb, " or " orbs, ") .. turns(intent.turns or 1)
  elseif a == "spinners" then body = "spins " .. fmtInt(intent.n or 0) .. " cells, " .. turns(intent.turns or 1)
  elseif a == "forceStart" then body = "your next move starts on a marked orb"
  elseif a == "transform" then body = "becomes a " .. (intent.form or "beast") .. ", ATK " .. fmtMult(intent.mult or 1) -- #76
  elseif a == "wait" then return name
  else body = a end
  return name .. ": " .. body
end

-- #85: an enemy key's short name ("Mograine"), for intents and the waiting line.
function Describe.enemyShort(key)
  local d = key and ns.Enemies and ns.Enemies[key]
  return d and (d.short or d.name) or tostring(key or "?")
end

-- #85, Scarlet Resurrection: "Mograine rises with 50% HP".
function Describe.reviveWhat(intent)
  return Describe.enemyShort(intent.target) .. " rises with " .. pct(intent.pct or 0.5) .. " HP"
end

-- What a tape intent tapes: "a column", "2 rows".
function Describe.tapeWhat(intent)
  local n = intent.n or 1
  local word = intent.axis == "row" and "row" or "column"
  if n == 1 then return "a " .. word end
  return fmtInt(n) .. " " .. word .. "s"
end

-- What a lock intent locks: "locks 3 orbs", "locks every Heal orb".
function Describe.lockWhat(intent)
  if intent.of then return "locks every " .. orbName(intent.of) .. " orb" end
  local n = intent.n or 0
  return "locks " .. fmtInt(n) .. (n == 1 and " orb" or " orbs")
end

-- Where a flood intent lands: "the bottom row", "the bottom 2 rows", "6 cells".
function Describe.floodWhere(intent)
  if intent.area == "cavein" then return "the top row and left column" end
  if intent.rows then
    if intent.rows == 1 then return "the bottom row" end
    return "the bottom " .. fmtInt(intent.rows) .. " rows"
  end
  return fmtInt(intent.n or 0) .. " cells"
end

-- The same intent in fewer words, for an intent line too narrow for Describe.intent ("Hunker Down: -50% damage,
-- 2 turns"). bodyOnly = without the action's name (the icon beside it still says what it is).
function Describe.intentShort(intent, run, bodyOnly)
  if not intent then return "" end
  local a, name = intent.action, intent.text or ""
  local body
  if a == "attack" or a == "blight" or a == "heal" then
    body = Describe.intent(intent, run):sub(#name + 3)
  elseif a == "poison" then body = "poison " .. fmtInt(intent.amount) .. "/turn"
  elseif a == "bind" then
    local n = type(intent.slots) == "table" and #intent.slots or 1
    body = (n > 1 and ("binds " .. fmtInt(n) .. ", ") or "bind, ") .. turns(intent.turns)
  elseif a == "shield" then body = "-" .. pct(intent.reduce) .. " damage, " .. turns(intent.turns)
  elseif a == "absorb" then body = "absorbs " .. orbName(intent.attr)
  elseif a == "damageVoid" then body = "void >= " .. fmtInt(intent.threshold)
  elseif a == "damageAbsorb" then body = "heals at " .. Util.fmtThousands(intent.threshold) .. "+"
  elseif a == "resolve" then body = "Resolve above " .. fmtInt(intent.threshold * 100) .. "%"
  elseif a == "comboShield" then body = "needs " .. fmtInt(intent.combos) .. " combos"
  elseif a == "haste" then body = "-" .. seconds(intent.seconds) .. " move time"
  elseif a == "convert" then body = orbName(intent.from) .. " to " .. orbName(intent.to)
  elseif a == "phase" then body = "out of reach"
  elseif a == "skillDelay" then body = "skills delayed " .. turns(intent.amount)
  elseif a == "leaderSwap" then body = "swaps leader, " .. turns(intent.turns)
  elseif a == "atkDown" then body = "ATK -" .. pct(intent.reduce) .. ", " .. turns(intent.turns)
  elseif a == "rcvDown" then body = "RCV -" .. pct(intent.reduce) .. ", " .. turns(intent.turns)
  elseif a == "awokenBind" then body = "awakenings off, " .. turns(intent.turns)
  elseif a == "attributeChange" then body = "team becomes " .. (intent.attr or "shadow") .. ", " .. turns(intent.turns)
  elseif a == "veil" then body = "Heal -" .. pct(1 - (intent.mult or 1))
  elseif a == "flood" then
    local where = intent.area == "cavein" and "top and left"
      or (intent.rows and (intent.rows == 1 and "bottom row" or ("bottom " .. fmtInt(intent.rows) .. " rows"))
        or (fmtInt(intent.n or 0) .. " cells"))
    body = where .. ", " .. turns(intent.turns or 1)
  elseif a == "bombs" then
    body = fmtInt(intent.n or 0) .. " bombs, " .. fmtInt(intent.amount or 0) .. " dmg in " .. turns(intent.fuse or 1)
  elseif a == "lock" then body = intent.of and ("locks " .. orbName(intent.of)) or Describe.lockWhat(intent)
  elseif a == "poisonOrbs" then body = fmtInt(intent.n or 0) .. " Poison orbs"
  elseif a == "dim" then body = "dims " .. fmtInt(intent.n or 0) .. " orbs, " .. turns(intent.turns or 1)
  elseif a == "tape" then body = "tapes " .. Describe.tapeWhat(intent) .. ", " .. turns(intent.turns or 1)
  elseif a == "clouds" then body = "clouds " .. fmtInt(intent.w or 0) .. "x" .. fmtInt(intent.h or 0) .. ", " .. turns(intent.turns or 1)
  elseif a == "hide" then body = "hides " .. fmtInt(intent.n or 0) .. " orbs, " .. turns(intent.turns or 1)
  elseif a == "spinners" then body = "spins " .. fmtInt(intent.n or 0) .. " cells, " .. turns(intent.turns or 1)
  elseif a == "forceStart" then body = "marks your next start"
  elseif a == "transform" then body = "ATK " .. fmtMult(intent.mult or 1) -- #76
  elseif a == "revive" then body = "raises " .. Describe.enemyShort(intent.target) -- #85
  elseif a == "wait" then return name
  else body = a end
  if bodyOnly then return body end
  return name .. ": " .. body
end

------------------------------------------------------------------------ statuses

-- Team status lines: { "Poisoned: 30/turn (2 turns)", ... }
function Describe.teamStatus(run)
  local out = {}
  local st = run and run.status or {}
  if st.poison then out[#out + 1] = "Poisoned: " .. fmtInt(st.poison.dmg) .. "/turn (" .. turns(st.poison.turns) .. ")" end
  if st.shield then out[#out + 1] = "Shielded: " .. pct(st.shield.reduce) .. " less damage (" .. turns(st.shield.turns) .. ")" end
  if st.haste then out[#out + 1] = "Rushed: -" .. seconds(st.haste.seconds) .. " move time (" .. turns(st.haste.turns) .. ")" end
  if st.moveBonus then out[#out + 1] = "Focused: +" .. seconds(st.moveBonus.seconds) .. " move time (" .. turns(st.moveBonus.turns) .. ")" end
  for _, key in ipairs({ "atkDown", "rcvDown" }) do
    local effect = st[key]
    if effect then out[#out + 1] = (key == "atkDown" and "ATK -" or "RCV -") .. pct(effect.reduce) .. " (" .. turns(effect.turns) .. ")" end
  end
  if st.leaderSwap then out[#out + 1] = "Leader swapped (" .. turns(st.leaderSwap.turns) .. ")" end
  -- #76: Naralex's Awakening on the Wailing Caverns' last floor.
  if st.song then
    out[#out + 1] = "Naralex's song: he wakes in " .. turns(st.song.left) .. ". The song holds while your HP stays at "
      .. pct(st.song.below or 0.5) .. " or more."
  end
  if st.awokenBind then
    out[#out + 1] = "Awakenings off (" .. turns(st.awokenBind.turns) .. "). A Heal combo of 5+ ends it a turn sooner."
  end
  for slot, m in ipairs(run.team or {}) do
    if m.attributeChange then out[#out + 1] = "Slot " .. fmtInt(slot) .. ": " .. m.attr .. " (" .. turns(m.attributeChange.turns) .. ")" end
  end
  if st.veil then out[#out + 1] = "Veiled: Heal orbs heal " .. pct(1 - (st.veil.mult or 1)) .. " less (" .. turns(st.veil.turns) .. ")" end
  for _, b in ipairs(st.buffs or {}) do
    local subject = who(b)
    if subject == "" then subject = "Team " end
    out[#out + 1] = "Empowered: " .. subject .. "ATK " .. fmtMult(b.atkMult) .. " (" .. turns(b.turns) .. ")"
  end
  for _, m in ipairs(run and run.team or {}) do
    if (m.bound or 0) > 0 then
      local c = ns.Creatures[m.key]
      out[#out + 1] = "Bound: " .. (c and c.name or m.key) .. " (" .. turns(m.bound) .. ")"
    end
  end
  return out
end

-- Enemy status lines.
function Describe.enemyStatus(e)
  local out = {}
  local st = e and e.status or {}
  if st.shield then out[#out + 1] = "Guarded: takes " .. pct(st.shield.reduce) .. " less damage (" .. turns(st.shield.turns) .. ")" end
  if st.damageVoid then out[#out + 1] = "Void >= " .. fmtInt(st.damageVoid.threshold) .. " (" .. turns(st.damageVoid.turns) .. ")" end
  if st.damageAbsorb then out[#out + 1] = "Heals from hits of " .. Util.fmtThousands(st.damageAbsorb.threshold) .. "+ (" .. turns(st.damageAbsorb.turns) .. ")" end
  if st.resolve then out[#out + 1] = "Resolve > " .. fmtInt(st.resolve.threshold * 100) .. "% (" .. turns(st.resolve.turns) .. ")" end
  if st.absorb then out[#out + 1] = "Absorbs " .. orbName(st.absorb.attr) .. " (" .. turns(st.absorb.turns) .. ")" end
  if st.comboShield then out[#out + 1] = "Immune below " .. fmtInt(st.comboShield.combos) .. " combos (" .. turns(st.comboShield.turns) .. ")" end
  if st.phased then out[#out + 1] = "Out of reach: can't be hit (" .. turns(st.phased.turns) .. ")" end
  if st.enraged then out[#out + 1] = "Enraged: ATK " .. fmtMult(ns.Combat.ENRAGE_MULT) end
  -- #85: Scarlet Zeal (it rides on the intent) and an enemy waiting at the back of the floor.
  local zeal = e and type(e.intent) == "table" and tonumber(e.intent.zeal)
  if zeal and zeal > 1 then
    out[#out + 1] = "Zeal: hits " .. pct(zeal - 1) .. " harder while other Scarlet enemies stand"
  end
  if e and e.waiting then
    out[#out + 1] = "Waiting: out of reach, and its countdown waits too, until " .. Describe.enemyShort(e.waiting)
      .. " falls"
  end
  return out
end

------------------------------------------------------------------------ creatures

-- "Lv 5  HP 300  ATK 90  RCV 30"
function Describe.statLine(key, level)
  local s = ns.Progression.stats(key, level)
  return "Lv " .. fmtInt(level) .. "  HP " .. fmtInt(s.hp) .. "  ATK " .. fmtInt(s.atk) .. "  RCV " .. fmtInt(s.rcv)
end

-- "Frost / Nature  Murloc  2-star"
function Describe.creatureLine(key)
  local c = ns.Creatures[key]
  if not c then return "" end
  local attrs = orbName(c.attr)
  if c.sub then attrs = attrs .. " / " .. orbName(c.sub) end
  return attrs .. "  " .. Describe.familyText(c) .. "  " .. fmtInt(c.rarity) .. "-star"
end

-- "Skill Lv 2: cd 5->3" (the active's base cooldown and its cooldown now). nil at skill 0.
-- Second return: true when the creature is at its skill cap (further duplicates become gold).
function Describe.skillLevel(key, skill)
  local c = ns.Creatures[key]
  skill = skill or 0
  if not c or skill <= 0 then return nil end
  local P = ns.Progression
  return "Skill Lv " .. fmtInt(skill) .. ": cd " .. fmtInt(P.cdMax(c.active, 0)) .. "->" ..
    fmtInt(P.cdMax(c.active, skill)), skill >= P.skillCap(key)
end

-- What a recruit did, for the results screen: "New recruit", "Skill Lv 2: cd 5->3",
-- "Max skill: +100 gold". r = a rewards.recruits entry or a recruit event.
function Describe.recruit(r)
  if not r then return "" end
  if not r.duplicate then return "New recruit" end
  if r.material then
    local item = ns.Items and ns.Items[r.material]
    return "Max skill: +" .. fmtInt(r.materialCount or 1) .. " " .. (item and item.name or r.material)
  end
  if r.gold then return "Max skill: +" .. fmtInt(r.gold) .. " gold" end
  if r.cdFrom and r.cdTo then
    return "Skill Lv " .. fmtInt(r.skill or 0) .. ": cd " .. fmtInt(r.cdFrom) .. "->" .. fmtInt(r.cdTo)
  end
  return "Skill Lv " .. fmtInt(r.skill or 0)
end

-- The awakening a duplicate unlocked (#54): "Unlocked Enhanced Fire Orbs (2/3)", or nil when it unlocked none.
-- r = a recruit result or event (awokenFrom, awokenTo, awakening); the total is the owned form's list (uid's entry).
function Describe.recruitAwaken(r, total)
  if type(r) ~= "table" or not r.awokenTo or not r.awakening then return nil end
  local a = ns.Awakenings and ns.Awakenings[r.awakening]
  local name = a and a.name or tostring(r.awakening)
  return "Unlocked " .. name .. (total and total > 0 and (" (" .. fmtInt(r.awokenTo) .. "/" .. fmtInt(total) .. ")") or "")
end

-- Compact, effect-only text for comparing evolution choices. Actual retained skill cooldown included.
function Describe.evolutionSkills(key, skill)
  local c = ns.Creatures[key]
  if not c then return "", "" end
  return "Active: " .. Describe.activeEffects(c.active) .. " CD " .. fmtInt(ns.Progression.cdMax(c.active, skill or 0)) .. ".",
    "Leader: " .. Describe.leaderEffects(c.leader)
end

-- Evolution card text: "Needs: level 12 + Hogger's Trophy Paw", or nil when the creature does
-- not evolve. Second return: the gold cost ("500 gold"), or nil when free.
function Describe.evolveNeeds(key)
  local c = ns.Creatures[key]
  if not c or not c.evolvesTo then return nil end
  local item = c.evolveItem and ns.Items and ns.Items[c.evolveItem]
  -- Wave 10: a late step (`evolveAtCap`) needs the creature's limit-broken level, past its first cap.
  local level = fmtInt(ns.Progression.evolveLevel(key)) .. (c.evolveAtCap and " (limit breaks first)" or "")
  local text = "Needs: level " .. level .. (item and (" + " .. item.name) or "")
  local gold = (c.evolveGold or 0) > 0 and (Util.fmtThousands(c.evolveGold) .. " gold") or nil
  return text, gold
end

-- What a trophy is for: "Evolves Wolf Master Nandos", or nil when no creature evolves with it.
function Describe.itemUse(itemKey)
  -- A latent token (#34): what it gives, for the results list.
  if ns.Latents and ns.Latents[itemKey] then return Describe.latentBrief(itemKey) end
  -- #87: a Tome of Knowledge, for the results list: its XP and where it goes.
  local it = ns.Items and ns.Items[itemKey]
  if it and it.kind == "tome" then return "Feed it to any creature: +" .. Util.fmtThousands(it.xp or 0) .. " XP." end
  local keys = ns.Progression.evolvesWith(itemKey)
  if #keys == 0 then return nil end
  local names = {}
  for i, key in ipairs(keys) do names[i] = ns.Creatures[key].name end
  if #names > 3 then return "Evolves " .. fmtInt(#names) .. " creatures. Open Team to choose one." end
  return "Evolves " .. table.concat(names, " or ")
end

------------------------------------------------------------------------ awakenings (#5)

-- "5%" and " (10% with 5+ orbs)" for an orb awakening with n copies.
local function orbPct(a, n)
  local extra = ""
  if a.big and a.bigPct and a.bigPct ~= a.pct then extra = " (" .. pct(a.bigPct * n) .. " with " .. fmtInt(a.big) .. "+ orbs)" end
  return pct((a.pct or 0) * n), extra
end

-- The board's word for a shape that paid this turn (#6, combo.paid, Combat.markShapes), or nil.
local SHAPE_CALLOUT = { four = "4 Orbs!", row = "Row!", L = "L Heal!", box = "Void Piercer!" }
function Describe.shapeCallout(paid)
  return SHAPE_CALLOUT[paid]
end

-- A latent awakening (#34) in a few words, for a narrow line (the shop row): "HP +3%.", "Team Blight resist +5%.",
-- "x1.5 on Beasts.".
local RESIST_NAME = { bind = "Bind", blight = "Blight", poison = "Poison", haste = "Rush" }
function Describe.latentBrief(key)
  local a = ns.Latents and ns.Latents[key]
  if not a then return "" end
  if a.kind == "stat" then return string.upper(a.stat or "") .. " +" .. fmtInt((a.pct or 0) * 100) .. "%." end
  if a.kind == "resist" then
    return (a.scope == "self" and "" or "Team ") .. (RESIST_NAME[a.status] or "") .. " resist +" .. fmtInt((a.pct or 0) * 100) .. "%."
  end
  if a.kind == "killer" then return fmtMult(a.mult or 1) .. " on " .. Describe.familyPlural(a.family) .. "." end
  return ""
end

-- What a resist shrugs off, in a few words.
local RESIST_WHAT = { bind = "a bind", blight = "Blight orbs", poison = "poison", haste = "a rush (less move time)" }

-- What one copy of an awakening (or a latent awakening, #34) does: name, text. nil for an unknown key.
function Describe.awakening(key)
  local a = ns.Awaken and ns.Awaken.def(key) or (ns.Awakenings and ns.Awakenings[key])
  if not a then return nil end
  local text
  if a.kind == "orb" then
    if a.orb == "heal" then
      local p, extra = orbPct(a, 1)
      text = "Heal combos heal " .. p .. " more" .. extra .. ". Team-wide."
    else
      local p, extra = orbPct(a, 1)
      text = orbName(a.orb) .. " combos hit " .. p .. " harder" .. extra .. ". Team-wide."
    end
  elseif a.kind == "combos" then
    text = "This creature hits " .. fmtMult(a.mult or 1) .. " harder on a turn of " .. fmtInt(a.n or 7) .. "+ combos."
  elseif a.kind == "time" then
    text = "+" .. seconds(a.seconds or 0) .. " to move orbs. Team-wide."
  elseif a.kind == "skillBoost" then
    text = "Every active starts the run " .. turns(a.turns or 1) .. " closer to ready. Team-wide."
  elseif a.kind == "stat" then
    text = "This creature's " .. string.upper(a.stat or "") .. " +" .. pct(a.pct or 0) .. "."
  elseif a.kind == "fourOrb" then
    text = "A combo of exactly 4 orbs in this creature's colour hits one enemy for " .. fmtMult(a.mult or 1) .. "."
  elseif a.kind == "row" then
    text = "Each full row of " .. orbName(a.orb) .. " orbs adds " .. pct(a.pct or 0) .. " to " .. orbName(a.orb) ..
      " attacks. Team-wide."
  elseif a.kind == "lHeal" then
    text = "An L of Heal orbs heals " .. pct(a.pct or 0) .. " more and shortens binds by " .. turns(a.unbind or 1) ..
      ". Team-wide."
  elseif a.kind == "voidPierce" then
    text = "A 3x3 square in this creature's colour breaks through damage void."
  elseif a.kind == "resist" then
    text = pct(a.pct or 0) .. " chance to shrug off " .. (RESIST_WHAT[a.status] or tostring(a.status)) ..
      (a.scope == "self" and " on this creature." or ". Team-wide.")
  elseif a.kind == "recoverBind" then
    text = "A Heal combo of " .. fmtInt(a.orbs or 5) .. "+ orbs shortens every bind by " .. turns(a.turns or 1) .. ". Team-wide."
  elseif a.kind == "killer" then
    text = "This creature deals " .. fmtMult(a.mult or 1) .. " damage to " .. Describe.familyPlural(a.family) .. "."
  else
    text = ""
  end
  return a.name or key, text
end

-- What n copies on a team add up to, in a few words: "+1.5 s to move", "Fire combos +10% (+20% with 5+ orbs)".
-- creatures = how many members carry it (for the awakenings that only help their own creature).
function Describe.awakeningTotal(key, n, creatures)
  local a = ns.Awaken and ns.Awaken.def(key) or (ns.Awakenings and ns.Awakenings[key])
  if not a or not n or n <= 0 then return "" end
  local on = (creatures or 1) == 1 and "1 creature" or (fmtInt(creatures) .. " creatures")
  if a.kind == "orb" then
    local p, extra = orbPct(a, n)
    return (a.orb == "heal" and "Heal" or orbName(a.orb)) .. " combos +" .. p .. extra
  elseif a.kind == "combos" then
    return fmtMult(a.mult or 1) .. " at " .. fmtInt(a.n or 7) .. "+ combos for " ..
      ((creatures or 1) == 1 and "1 creature" or (fmtInt(creatures) .. " creatures"))
  elseif a.kind == "time" then
    return "+" .. seconds((a.seconds or 0) * n) .. " to move"
  elseif a.kind == "skillBoost" then
    return "Actives start " .. turns((a.turns or 1) * n) .. " closer to ready"
  elseif a.kind == "stat" then
    return string.upper(a.stat or "") .. " +" .. pct(a.pct or 0) .. " each on " ..
      ((creatures or 1) == 1 and "1 creature" or (fmtInt(creatures) .. " creatures"))
  elseif a.kind == "fourOrb" then
    return fmtMult(a.mult or 1) .. " on 4-orb combos for " .. on
  elseif a.kind == "row" then
    return orbName(a.orb) .. " attacks +" .. pct((a.pct or 0) * n) .. " per full row"
  elseif a.kind == "lHeal" then
    return "L of Heal: +" .. pct((a.pct or 0) * n) .. " heal, binds -" .. fmtInt((a.unbind or 1) * n)
  elseif a.kind == "voidPierce" then
    return "3x3 square breaks damage void for " .. on
  elseif a.kind == "resist" then
    if a.scope == "self" then return pct(a.pct or 0) .. " bind resist each on " .. on end
    return pct(math.min(1, (a.pct or 0) * n)) .. " chance to shrug off " .. (RESIST_WHAT[a.status] or tostring(a.status))
  elseif a.kind == "recoverBind" then
    return "Heal combo of " .. fmtInt(a.orbs or 5) .. "+: binds -" .. turns((a.turns or 1) * n)
  elseif a.kind == "killer" then
    return fmtMult(a.mult or 1) .. " on " .. Describe.familyPlural(a.family) .. " for " .. on
  end
  return ""
end

-- A creature's awakenings, each key once with its copies, in display order: { {key, n}, ... }.
function Describe.awakeningList(src)
  local counts = ns.Awaken.counts(src)
  local out = {}
  for _, k in ipairs(ns.Awaken.order()) do
    if counts[k] then out[#out + 1] = { key = k, n = counts[k] } end
  end
  return out
end

-- The team's awakenings: { {key, n, creatures, team = true|nil}, ... }, team-wide ones first, then the ones that
-- help only their own creature, each group in display order. members = run snapshots or creature defs.
function Describe.teamAwakenings(members)
  local total, carriers = {}, {}
  for _, m in ipairs(members or {}) do
    for k, n in pairs(ns.Awaken.counts(m)) do
      total[k] = (total[k] or 0) + n
      carriers[k] = (carriers[k] or 0) + 1
    end
  end
  local out = {}
  for pass = 1, 2 do
    for _, k in ipairs(ns.Awaken.order()) do
      local a = ns.Awaken.def(k)
      local isTeam = a.scope == "team"
      if total[k] and ((pass == 1) == isTeam) then
        out[#out + 1] = { key = k, n = total[k], creatures = carriers[k], team = isTeam or nil }
      end
    end
  end
  return out
end

-- Full tooltip lines for a creature (collection entry or key + level).
function Describe.creature(key, level, skill)
  local c = ns.Creatures[key]
  if not c then return {} end
  local lines = { c.name, Describe.creatureLine(key), Describe.statLine(key, level or 1) }
  lines[#lines + 1] = "Active skill " .. Describe.active(c.active, { skill = skill })
  local sl = Describe.skillLevel(key, skill)
  if sl then lines[#lines + 1] = sl end
  lines[#lines + 1] = "Leader skill " .. Describe.leader(c.leader)
  local evo, evoGold = Describe.evolveNeeds(key)
  if evo then
    local to = ns.Creatures[c.evolvesTo]
    lines[#lines + 1] = "Evolves into " .. (to and to.name or c.evolvesTo) .. ". " .. evo ..
      (evoGold and (" (" .. evoGold .. ")") or "")
  end
  if c.flavor then lines[#lines + 1] = c.flavor end
  return lines
end

-- "Recruit Timber Wolf: 25% (+10% pity)" for an enemy instance or def. run (optional) supplies the
-- pity table; without it the instance's own `chance` (kept current by Combat) is used.
function Describe.dropChance(e, run)
  if not e.recruit or not e.dropRate or e.dropRate <= 0 then return nil end
  local c = ns.Creatures[e.recruit]
  local chance = run and ns.Combat.dropChance(run, e) or e.chance or e.dropRate
  local text = "Recruit " .. (c and c.name or e.recruit) .. ": " .. pct(chance)
  local bonus = math.floor((chance - e.dropRate) * 100 + 0.5)
  if bonus > 0 then text = text .. " (+" .. fmtInt(bonus) .. "% pity)" end
  return text
end

-- The recruits a dungeon can give: a list of { key, name, chance, base, pity, boss, firstClear,
-- owned, skill, maxed, enemies = {enemyKeys}, floors = {n} }, best chance first. `chance` includes
-- pity and the boss's first-clear guarantee. profile (optional) supplies pity, clears and ownership.
-- stageKey (optional, #64): a lead-up stage's floors and first clear; nil is the main stage (the dungeon's own).
function Describe.dungeonDrops(dungeonKey, profile, stageKey)
  local d = ns.Dungeons[dungeonKey]
  if not d then return {} end
  local stage = ns.Stages and ns.Stages.get(dungeonKey, stageKey) or nil
  if stageKey ~= nil and not stage then return {} end
  local pity = profile and ns.Profile.pityCopy(profile) or {}
  local prog = profile and type(profile.dungeons) == "table" and profile.dungeons[dungeonKey]
  local firstClear = not prog or (prog.clears or 0) == 0
  if stage and not stage.main then firstClear = not (profile and ns.Stages.cleared(profile, dungeonKey, stage.key)) end
  local byKey, order = {}, {}
  local function add(enemyKey, f)
    local en = ns.Enemies[enemyKey]
    if not (en and en.recruit and ns.Creatures[en.recruit]) then return end
    local base = en.dropRate or 0
    if en.boss then base = firstClear and 1 or ns.BOSS_REPEAT_DROP end
    if base <= 0 then return end
    local key = en.recruit
    local chance = math.min(1, base + ns.Combat.PITY_STEP * (pity[key] or 0))
    local r = byKey[key]
    if not r then
      local entry = profile and type(profile.collection) == "table" and ns.Profile.lineEntry(profile, key) or nil
      r = { key = key, name = ns.Creatures[key].name, chance = 0, base = 0, pity = pity[key] or 0,
        boss = false, firstClear = false, owned = entry ~= nil, skill = entry and entry.skill or 0,
        enemies = {}, floors = {} }
      r.maxed = entry ~= nil and r.skill >= ns.Progression.skillCap(entry.key)
      byKey[key] = r
      order[#order + 1] = key
    end
    if chance > r.chance then r.chance = chance end
    if base > r.base then r.base = base end
    if en.boss then r.boss, r.firstClear = true, firstClear end
    local seen = false
    for _, k in ipairs(r.enemies) do if k == enemyKey then seen = true end end
    if not seen then r.enemies[#r.enemies + 1] = enemyKey end
    if r.floors[#r.floors] ~= f then r.floors[#r.floors + 1] = f end
  end
  for f, spec in ipairs(stage and stage.floors or d.floors) do
    if spec.boss then add(spec.boss, f) end
    for _, k in ipairs(spec.bossPool or {}) do add(k, f) end -- #92: Ring of Law
    if spec.elite then add(spec.elite, f) end
    for _, k in ipairs(spec.adds or {}) do add(k, f) end
    for _, k in ipairs(spec.pool or {}) do add(k, f) end
    for _, k in ipairs(spec.waiting or {}) do add(k, f) end -- #85: Whitemane, Herod's trainees
  end
  local out = {}
  for _, key in ipairs(order) do out[#out + 1] = byKey[key] end
  table.sort(out, function(a, b)
    if a.chance ~= b.chance then return a.chance > b.chance end
    return a.name < b.name
  end)
  return out
end

-- "Likely drops: Hogger 100%, Timber Wolf 20%, Kobold Miner 15%" (at most `max` entries, default 4).
function Describe.dropsLine(list, max)
  local parts = {}
  for i, r in ipairs(list or {}) do
    if i > (max or 4) then break end
    parts[#parts + 1] = r.name .. " " .. pct(r.chance)
  end
  if #parts == 0 then return "" end
  return "Likely drops: " .. table.concat(parts, ", ")
end

------------------------------------------------------------------------ contracts and medals (Revision 2)

-- "Murloc Tidehunter: 2 / 3 victories" for profile.contract or a rewards.contract. "" for nil.
function Describe.contractLine(contract)
  if type(contract) ~= "table" or not contract.key then return "" end
  local c = ns.Creatures[contract.key]
  local need = contract.need or ns.Progression.contractNeed(contract.key)
  return (c and c.name or contract.key) .. ": " .. fmtInt(contract.progress or 0) .. " / " .. fmtInt(need) ..
    (need == 1 and " victory" or " victories")
end

-- A medal's description for a dungeon card: "Win the dungeon", "Win in 14 turns or fewer", or
-- the restricted rule text. "" when the dungeon has no such medal.
function Describe.medalDesc(dungeonKey, id)
  local d = ns.Dungeons[dungeonKey]
  if id == "heroic" then
    return (d and type(d.heroic) == "table" and d.heroic.medal) and "Win the Heroic version" or ""
  end
  local m = d and d.medals and d.medals[id]
  if not m then return "" end
  if id == "cleared" then return "Win the dungeon" end
  if id == "swift" then return "Win in " .. fmtInt(m.turns or 0) .. " turns or fewer" end
  return m.text or ""
end

------------------------------------------------------------------------ supplies (Revision 3)

-- "Minor Healing Potion: Heal 30% of max HP." (the same wording as actives). "" for an unknown key.
function Describe.supply(key)
  local sp = ns.Supplies and ns.Supplies[key]
  if not sp then return "" end
  local parts = {}
  for _, e in ipairs(sp.effects or {}) do parts[#parts + 1] = effectText(e) end
  return sp.name .. ": " .. table.concat(parts, ". ") .. "."
end

------------------------------------------------------------------------ heroic dungeons (Revision 4)

-- The heroic modifier ({ key, name, text, ... }) of a run, a rewards table (heroic = true, dungeon = key),
-- a dungeon definition or a dungeon key. nil for a normal run or a dungeon without a Heroic version.
local function heroicModifier(x)
  if type(x) == "string" then x = ns.Dungeons[x] end
  if type(x) ~= "table" then return nil end
  if type(x.heroic) == "table" then return x.heroic.modifier end -- a dungeon definition
  if x.heroic == true then                                        -- a run or a result
    if type(x.modifier) == "table" then return x.modifier end
    local d = ns.Dungeons[x.dungeon]
    return d and type(d.heroic) == "table" and d.heroic.modifier or nil
  end
  return nil
end

-- "Kobold Candlesmoke: Blight orbs fall in with the rest. ..." for a Heroic run, result, dungeon or
-- dungeon key. "" for a normal run or a dungeon without a Heroic version.
function Describe.modifier(x)
  local m = heroicModifier(x)
  if type(m) ~= "table" or not m.name then return "" end
  return m.name .. ": " .. (m.text or "")
end

-- "Enemy HP x4.5 and attack x3.5. XP and gold x1.5." for a dungeon (definition or key), from its heroic
-- numbers. "" when it has no Heroic version.
function Describe.heroic(x)
  local d = type(x) == "string" and ns.Dungeons[x] or x
  local h = type(d) == "table" and type(d.heroic) == "table" and d.heroic or nil
  if not h then return "" end
  return "Enemy HP " .. fmtMult(h.hpMult or 1) .. " and attack " .. fmtMult(h.atkMult or 1) ..
    ". XP and gold " .. fmtMult(h.rewardMult or 1) .. "."
end

------------------------------------------------------------------------ Candles (Core/Economy.lua)

-- "1 Candle", "12 Candles", and with sign = true "+3 Candles".
function Describe.candles(n, sign)
  n = math.floor((tonumber(n) or 0) + 0.5)
  local E = ns.Economy
  local word = n == 1 and (E and E.NAME_ONE or "Candle") or (E and E.NAME or "Candles")
  return ((sign and n >= 0) and "+" or "") .. fmtInt(n) .. " " .. word
end

local CURRENCY_FAMILY = { world = "Kills and quests", dungeon = "Dungeon bosses", raid = "Raid bosses",
  pvp = "Battlegrounds" }
function Describe.currencyFamily(family)
  if family == "bounty" then return "Bounties" end
  if family == "ledger" then return "Innkeeper's Ledger" end -- #73
  if family == "event" then return "Holiday events" end       -- #73
  if family == "tournament" then return "Ranking Tournament" end -- #93
  return CURRENCY_FAMILY[family] or Describe.family(family)
end

local function dungeonName(key)
  local d = key and ns.Dungeons and ns.Dungeons[key]
  if not d and type(key) == "string" and ns.Stages then
    -- #64: a lead-up stage's ledger detail is "dungeonKey:stageKey"; it reads as the stage's name.
    local dk, sk = key:match("^(.-):(.+)$")
    local stage = dk and ns.Dungeons[dk] and ns.Stages.get(dk, sk) or nil
    if stage then return stage.name end
  end
  return d and d.name or tostring(key or "")
end

local function withDetail(label, detail)
  if type(detail) == "string" and detail ~= "" then return label .. ": " .. detail end
  return label
end

-- What a ledger entry ({ source, detail }, from Economy.summary or Economy.unseen) was for.
function Describe.currencySource(entry)
  if type(entry) ~= "table" then return "" end
  local source, detail = entry.source, entry.detail
  if source == "meter" then return CURRENCY_FAMILY.world end
  if source == "boss" then return withDetail("Dungeon boss", detail) end
  if source == "raidBoss" then return withDetail("Raid boss", detail) end
  if source == "battleground" then return "Battleground finished" end
  if source == "firstClear" then return "First clear: " .. dungeonName(detail) end
  if source == "heroic" then return "Heroic win: " .. dungeonName(detail) end
  if source == "daily" then return "First win of the day" end
  if source == "bounty" then return "Weekly bounty" end
  -- #73: the Innkeeper's Ledger's day 7, and a holiday event stage's yearly first win (detail "eventKey:stageKey").
  if source == "ledger" then return "Innkeeper's Ledger" end
  if source == "event" then
    local ek, sk = tostring(detail or ""):match("^(.-):(.+)$")
    local spec = ek and ns.EventDefs and ns.EventDefs[ek] or nil
    local stage = spec and ns.Stages and ns.Stages.get(spec.dungeon, sk) or nil
    if spec then return spec.title .. ": " .. (stage and stage.name or spec.title) end
    return "Holiday event"
  end
  -- #93: a Ranking Tournament grade's weekly prize (detail "tournament:<grade>").
  if source == "tournament" then
    local g = tostring(detail or ""):match("^tournament:(%w+)$")
    return g and ("Tournament grade " .. g) or "Ranking Tournament"
  end
  if source == "feat" then return "Feat earned" end
  if source == "featWelcome" then return "Welcome back! Feats earned" end
  if source == "rankedBest" then return "New best score: " .. dungeonName(detail) end
  if source == "rank" then return "Adventurer Rank " .. tostring(detail or "") end
  if source == "rankWelcome" then return "Welcome back! Adventurer Rank " .. tostring(detail or "") end
  if source == "medal" then
    local key, id = tostring(detail or ""):match("^(.-):(.+)$")
    local name = ns.MedalNames and ns.MedalNames[id] or id
    if not key then return "Medal" end
    return tostring(name) .. " medal: " .. dungeonName(key)
  end
  if source == "cap" then return Describe.currencyFamily(detail) .. ": weekly limit reached" end
  if source == "spend" then return (type(detail) == "string" and detail ~= "") and detail or "Spent" end
  return withDetail(tostring(source or ""), detail)
end

-- How long ago, short enough for one tooltip line: "just now", "5m ago", "2h ago", "3d ago". "" without both times.
function Describe.ago(t, now)
  t, now = tonumber(t), tonumber(now)
  if not t or not now or t <= 0 then return "" end
  local s = now - t
  if s < 60 then return "just now" end
  if s < 3600 then return fmtInt(math.floor(s / 60)) .. "m ago" end
  if s < 86400 then return fmtInt(math.floor(s / 3600)) .. "h ago" end
  return fmtInt(math.floor(s / 86400)) .. "d ago"
end

-- The toasts for a batch of unseen ledger entries (Economy.unseen): every earning in one toast, then one
-- per weekly limit. Each is { title, text, amount } or { title, text, cap = family }.
local CURRENCY_MANY = { boss = "Dungeon bosses", raidBoss = "Raid bosses", medal = "Medals", battleground = "Battlegrounds" }
function Describe.currencyToasts(entries)
  local out, total, count, first, same, source, oneSource = {}, 0, 0, nil, true, nil, true
  for _, entry in ipairs(entries or {}) do
    if (entry.amount or 0) > 0 and entry.source ~= "feat" and entry.source ~= "featWelcome" then
      total, count = total + entry.amount, count + 1
      local text = Describe.currencySource(entry)
      if not first then first, source = text, entry.source end
      if text ~= first then same = false end
      if entry.source ~= source then oneSource = false end
    end
  end
  if count > 0 then
    -- One reward, or several with the same wording, keeps its own text; several of one kind are named
    -- as a group ("Dungeon bosses"); a mix is counted.
    local text = same and first or (oneSource and CURRENCY_MANY[source]) or ("From " .. fmtInt(count) .. " rewards")
    out[1] = { title = Describe.candles(total, true), amount = total, text = text }
  end
  for _, entry in ipairs(entries or {}) do
    if entry.source == "cap" then
      out[#out + 1] = { title = "Weekly limit reached", cap = entry.detail,
        text = Describe.currencyFamily(entry.detail) .. " pay again after the weekly reset." }
    end
  end
  return out
end

-- The lines under the balance's tooltip title, from Economy.summary: how Candles are earned, the meter,
-- this week's caps that have been touched, and the recent earnings. Each is { text, kind } with kind
-- "how" | "meter" | "caps" | "head" | "entry" | "none".
function Describe.currencyLines(summary, now)
  local lines = {}
  local function add(text, kind) lines[#lines + 1] = { text = text, kind = kind } end
  -- #82: the addon's own sources first; in the first hours every Candle comes from them.
  add("First clears, medals and your first win each day pay Candles. So does playing WoW: kills that give " ..
    "experience, quests, new levels and areas, and bosses.", "how")
  if type(summary) ~= "table" then return lines end
  add("Next Candle from kills and quests: " .. fmtInt(summary.meter or 0) .. " / " .. fmtInt(summary.meterSize or 100), "meter")
  local caps = {}
  for _, c in ipairs(summary.caps or {}) do
    if (c.used or 0) > 0 then
      caps[#caps + 1] = Describe.currencyFamily(c.family):lower() .. " " .. fmtInt(c.used) .. " / " .. fmtInt(c.max)
    end
  end
  if #caps > 0 then add("This week: " .. table.concat(caps, ", "), "caps") end
  -- Newest first. Only the heading carries a time: an age on every entry wraps in the narrow tooltip.
  local shown = 0
  for _, entry in ipairs(summary.log or {}) do
    if shown < 6 and entry.source ~= "cap" then
      if shown == 0 then
        local ago = Describe.ago(entry.t, now)
        add("Recent" .. (ago ~= "" and (" (latest " .. ago .. ")") or ""), "head")
      end
      shown = shown + 1
      local amount = (entry.amount >= 0 and "+" or "") .. fmtInt(entry.amount)
      add(amount .. "  " .. Describe.currencySource(entry), "entry")
    end
  end
  if shown == 0 then add("Nothing earned yet.", "none") end
  return lines
end

------------------------------------------------------------------------ recruit draws (Core/Draws.lua)

-- A draw rate to two decimals, without trailing zeros: "10%", "1.25%", "5.29%".
function Describe.drawRate(rate)
  local hundredths = math.floor((tonumber(rate) or 0) * 10000 + 0.5)
  local s = string.format("%d.%02d", math.floor(hundredths / 100), hundredths % 100)
  s = s:gsub("0+$", ""):gsub("%.$", "")
  return s .. "%"
end

-- "25 creatures: 3-star 10%, 2-star 90%" for Draws.pool().
function Describe.drawPool(pool)
  local parts = {}
  for _, r in ipairs(pool.rarities or {}) do
    parts[#parts + 1] = fmtInt(r) .. "-star " .. Describe.drawRate(pool.rates[r])
  end
  local n = #(pool.list or {})
  return fmtInt(n) .. (n == 1 and " creature: " or " creatures: ") .. table.concat(parts, ", ")
end

-- #106: the one line on what is not in the pool yet (Draws.pool(profile).locked), or nil when everything is in.
function Describe.drawLocked(n)
  n = math.floor(tonumber(n) or 0)
  if n <= 0 then return nil end
  return fmtInt(n) .. (n == 1 and " more creature joins" or " more creatures join") .. " the pool as you open new dungeons."
end

-- The pity line for Draws.info(): how soon a 3-star is certain.
function Describe.drawPity(info)
  -- #106: no 3-star is in the pool yet (the pity keeps counting for when one joins).
  if info and info.topInPool == false then return "No 3-star is in the pool yet. They join as you open dungeons." end
  local n = math.floor(tonumber(info and info.guaranteedIn) or 0)
  if n <= 1 then return "Your next draw is a certain 3-star." end
  return "A 3-star is certain within " .. fmtInt(n) .. " draws."
end

-- Shared ranked-parts wording, including the reason a continued run has no HP points.
function Describe.rankedParts(parts)
  parts = parts or {}
  return "Speed " .. fmtInt(parts.speed or 0) .. "    Combos " .. fmtInt(parts.combos or 0) ..
    "    Damage " .. fmtInt(parts.damage or 0) .. "    HP left " .. fmtInt(parts.hp or 0) ..
    (parts.continued and " (continued)" or "")
end

------------------------------------------------------------------------ continue after a defeat (Game.continueRun)

-- The offer on the battle screen, from Game.continueInfo(): { what, cost, swift, left }.
function Describe.continueOffer(info)
  local out = {}
  out.what = "Stand up with full HP on this floor. Binds and debuffs are cleared."
  out.cost = "A continue costs " .. Describe.candles(info.price) .. ". You have " .. fmtInt(info.balance) .. "."
  out.swift = "A run you continue cannot earn the Swift medal."
  out.left = (info.left or 0) <= 1 and "This is the last continue of this run."
    or ("You can continue " .. fmtInt(info.max or info.left) .. " times in one run.")
  return out
end

-- "once", "twice", "3 times".
function Describe.times(n)
  n = math.floor(tonumber(n) or 0)
  if n == 1 then return "once" end
  if n == 2 then return "twice" end
  return fmtInt(n) .. " times"
end
