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
  elseif k == "cleanse" then return "Turn Blight orbs into Heal and cure poison"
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
  elseif k == "defuse" then return "Defuse every bomb into a " .. orbName(e.to or "fire") .. " orb"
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
  local cd = ns.Progression.cdMax(key, opts.skill or 0)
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
  elseif k == "moveTime" then return "+" .. seconds(e.seconds) .. " move time"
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
  elseif a == "comboShield" then body = "immune below " .. fmtInt(intent.combos) .. " combos, " .. turns(intent.turns)
  elseif a == "haste" then body = "-" .. seconds(intent.seconds) .. " move time, " .. turns(intent.turns)
  elseif a == "heal" then body = "heals " .. fmtInt(intent.amount) .. " HP"
  elseif a == "convert" then body = "every " .. orbName(intent.from) .. " orb turns " .. orbName(intent.to)
  elseif a == "phase" then body = "can't be hit, " .. turns(intent.turns)
  elseif a == "veil" then body = "Heal orbs heal " .. pct(1 - (intent.mult or 1)) .. " less, " .. turns(intent.turns)
  elseif a == "flood" then body = "floods " .. Describe.floodWhere(intent) .. ", " .. turns(intent.turns or 1)
  elseif a == "bombs" then
    body = fmtInt(intent.n or 0) .. (intent.n == 1 and " bomb, " or " bombs, ") .. fmtInt(intent.amount or 0)
      .. " dmg each after " .. turns(intent.fuse or 1)
  elseif a == "wait" then return name
  else body = a end
  return name .. ": " .. body
end

-- Where a flood intent lands: "the bottom row", "the bottom 2 rows", "6 cells".
function Describe.floodWhere(intent)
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
  elseif a == "comboShield" then body = "needs " .. fmtInt(intent.combos) .. " combos"
  elseif a == "haste" then body = "-" .. seconds(intent.seconds) .. " move time"
  elseif a == "convert" then body = orbName(intent.from) .. " to " .. orbName(intent.to)
  elseif a == "phase" then body = "out of reach"
  elseif a == "veil" then body = "Heal -" .. pct(1 - (intent.mult or 1))
  elseif a == "flood" then
    body = (intent.rows and (intent.rows == 1 and "bottom row" or ("bottom " .. fmtInt(intent.rows) .. " rows"))
      or (fmtInt(intent.n or 0) .. " cells")) .. ", " .. turns(intent.turns or 1)
  elseif a == "bombs" then
    body = fmtInt(intent.n or 0) .. " bombs, " .. fmtInt(intent.amount or 0) .. " dmg in " .. turns(intent.fuse or 1)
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
  if st.absorb then out[#out + 1] = "Absorbs " .. orbName(st.absorb.attr) .. " (" .. turns(st.absorb.turns) .. ")" end
  if st.comboShield then out[#out + 1] = "Immune below " .. fmtInt(st.comboShield.combos) .. " combos (" .. turns(st.comboShield.turns) .. ")" end
  if st.phased then out[#out + 1] = "Out of reach: can't be hit (" .. turns(st.phased.turns) .. ")" end
  if st.enraged then out[#out + 1] = "Enraged: ATK " .. fmtMult(ns.Combat.ENRAGE_MULT) end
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
  if r.gold then return "Max skill: +" .. fmtInt(r.gold) .. " gold" end
  if r.cdFrom and r.cdTo then
    return "Skill Lv " .. fmtInt(r.skill or 0) .. ": cd " .. fmtInt(r.cdFrom) .. "->" .. fmtInt(r.cdTo)
  end
  return "Skill Lv " .. fmtInt(r.skill or 0)
end

-- Evolution card text: "Needs: level 12 + Hogger's Trophy Paw", or nil when the creature does
-- not evolve. Second return: the gold cost ("500 gold"), or nil when free.
function Describe.evolveNeeds(key)
  local c = ns.Creatures[key]
  if not c or not c.evolvesTo then return nil end
  local item = c.evolveItem and ns.Items and ns.Items[c.evolveItem]
  local text = "Needs: level " .. fmtInt(ns.Progression.evolveLevel(key)) .. (item and (" + " .. item.name) or "")
  local gold = (c.evolveGold or 0) > 0 and (Util.fmtThousands(c.evolveGold) .. " gold") or nil
  return text, gold
end

-- What a trophy is for: "Evolves Wolf Master Nandos", or nil when no creature evolves with it.
function Describe.itemUse(itemKey)
  local keys = ns.Progression.evolvesWith(itemKey)
  if #keys == 0 then return nil end
  local names = {}
  for i, key in ipairs(keys) do names[i] = ns.Creatures[key].name end
  return "Evolves " .. table.concat(names, " or ")
end

------------------------------------------------------------------------ awakenings (#5)

-- "5%" and " (10% with 5+ orbs)" for an orb awakening with n copies.
local function orbPct(a, n)
  local extra = ""
  if a.big and a.bigPct and a.bigPct ~= a.pct then extra = " (" .. pct(a.bigPct * n) .. " with " .. fmtInt(a.big) .. "+ orbs)" end
  return pct((a.pct or 0) * n), extra
end

-- What one copy of an awakening does: name, text. nil for an unknown key.
function Describe.awakening(key)
  local a = ns.Awakenings and ns.Awakenings[key]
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
  else
    text = ""
  end
  return a.name or key, text
end

-- What n copies on a team add up to, in a few words: "+1.5 s to move", "Fire combos +10% (+20% with 5+ orbs)".
-- creatures = how many members carry it (for the awakenings that only help their own creature).
function Describe.awakeningTotal(key, n, creatures)
  local a = ns.Awakenings and ns.Awakenings[key]
  if not a or not n or n <= 0 then return "" end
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
      local a = ns.Awakenings[k]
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
function Describe.dungeonDrops(dungeonKey, profile)
  local d = ns.Dungeons[dungeonKey]
  if not d then return {} end
  local pity = profile and ns.Profile.pityCopy(profile) or {}
  local prog = profile and type(profile.dungeons) == "table" and profile.dungeons[dungeonKey]
  local firstClear = not prog or (prog.clears or 0) == 0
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
  for f, spec in ipairs(d.floors) do
    if spec.boss then add(spec.boss, f) end
    if spec.elite then add(spec.elite, f) end
    for _, k in ipairs(spec.adds or {}) do add(k, f) end
    for _, k in ipairs(spec.pool or {}) do add(k, f) end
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
