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
}
function Describe.family(f) return FAMILY[f] or (f and (f:sub(1, 1):upper() .. f:sub(2)) or "") end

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

local function who(e)
  if e.families then
    local names = {}
    for _, f in ipairs(e.families) do names[#names + 1] = Describe.family(f) end
    return table.concat(names, " and ") .. " "
  end
  if e.family then return Describe.family(e.family) .. " " end
  if e.attr then return orbName(e.attr) .. " " end
  if e.forAttr then return orbName(e.forAttr) .. " " end
  return ""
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
  elseif k == "buff" then return who(e) .. "ATK " .. fmtMult(e.atkMult) .. " for " .. turns(e.turns)
  elseif k == "moveTime" then return "+" .. seconds(e.seconds) .. " move time for " .. turns(e.turns)
  elseif k == "gravity" then return "Deal " .. pct(e.pct) .. " of every enemy's current HP"
  elseif k == "strike" then
    local attr = e.attr and (orbName(e.attr) .. " ") or ""
    if ctx and ctx.atk then
      return "Strike the target for " .. fmtInt(ctx.atk * e.atkMult) .. " " .. attr .. "damage"
    end
    return "Strike the target for " .. fmtMult(e.atkMult) .. " ATK " .. attr .. "damage"
  elseif k == "reroll" then return "Replace the whole board"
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
  elseif k == "combos" then
    local s = who(e) .. "ATK " .. fmtMult(e.atk) .. " at " .. fmtInt(e.n) .. "+ combos"
    if e.step then s = s .. " (+" .. fmtMult(e.step):sub(2) .. " per extra combo" ..
      (e.max and (", up to " .. fmtMult(e.max)) or "") .. ")" end
    return s
  elseif k == "bigMatch" then
    return "ATK " .. fmtMult(e.atk) .. " when matching " .. fmtInt(e.n) .. "+ " ..
      (e.attr and (orbName(e.attr) .. " ") or "") .. "orbs at once"
  elseif k == "rainbow" then
    return "ATK " .. fmtMult(e.atk) .. " when " .. fmtInt(e.n) .. "+ orb types are matched"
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

function Describe.leaderEffects(key)
  local l = ns.Leaders[key]
  if not l then return "" end
  local parts = {}
  for _, e in ipairs(l.effects) do parts[#parts + 1] = leaderEffectText(e) end
  return table.concat(parts, ". ") .. "."
end

------------------------------------------------------------------------ enemy intents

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
    local m = run and run.team and run.team[intent.slot]
    local target = m and ns.Creatures[m.key] and ns.Creatures[m.key].name or ("slot " .. fmtInt(intent.slot or 0))
    body = "binds " .. target .. ", " .. turns(intent.turns)
  elseif a == "shield" then body = "takes " .. pct(intent.reduce) .. " less damage, " .. turns(intent.turns)
  elseif a == "absorb" then body = "absorbs " .. orbName(intent.attr) .. ", " .. turns(intent.turns)
  elseif a == "comboShield" then body = "immune below " .. fmtInt(intent.combos) .. " combos, " .. turns(intent.turns)
  elseif a == "haste" then body = "-" .. seconds(intent.seconds) .. " move time, " .. turns(intent.turns)
  elseif a == "heal" then body = "heals " .. fmtInt(intent.amount) .. " HP"
  elseif a == "wait" then return name
  else body = a end
  return name .. ": " .. body
end

------------------------------------------------------------------------ statuses

-- Team status lines: { "Poisoned: 30/turn (2 turns)", ... }
function Describe.teamStatus(run)
  local out = {}
  local st = run and run.status or {}
  if st.poison then out[#out + 1] = "Poisoned: " .. fmtInt(st.poison.dmg) .. "/turn (" .. turns(st.poison.turns) .. ")" end
  if st.shield then out[#out + 1] = "Shielded: " .. pct(st.shield.reduce) .. " less damage (" .. turns(st.shield.turns) .. ")" end
  if st.haste then out[#out + 1] = "Hasted: -" .. seconds(st.haste.seconds) .. " move time (" .. turns(st.haste.turns) .. ")" end
  if st.moveBonus then out[#out + 1] = "Focused: +" .. seconds(st.moveBonus.seconds) .. " move time (" .. turns(st.moveBonus.turns) .. ")" end
  for _, b in ipairs(st.buffs or {}) do
    out[#out + 1] = "Empowered: " .. who(b) .. "ATK " .. fmtMult(b.atkMult) .. " (" .. turns(b.turns) .. ")"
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
  return attrs .. "  " .. Describe.family(c.family) .. "  " .. fmtInt(c.rarity) .. "-star"
end

-- Full tooltip lines for a creature (collection entry or key + level).
function Describe.creature(key, level, skill)
  local c = ns.Creatures[key]
  if not c then return {} end
  local lines = { c.name, Describe.creatureLine(key), Describe.statLine(key, level or 1) }
  lines[#lines + 1] = "Active - " .. Describe.active(c.active, { skill = skill })
  if (skill or 0) > 0 then lines[#lines + 1] = "Skill level " .. fmtInt(skill) end
  lines[#lines + 1] = "Leader - " .. Describe.leader(c.leader)
  if c.flavor then lines[#lines + 1] = c.flavor end
  return lines
end

-- "Drop chance 15%" for an enemy instance or def.
function Describe.dropChance(e)
  if not e.recruit or not e.dropRate or e.dropRate <= 0 then return nil end
  local c = ns.Creatures[e.recruit]
  return "Recruit " .. (c and c.name or e.recruit) .. ": " .. pct(e.dropRate)
end
