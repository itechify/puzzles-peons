local ADDON, ns = ...
-- Results screen: the recap text (what happened, and a tip after a defeat).
local RU = ns.ResultsUI
local Theme = ns.Theme
local UI = ns.UI
local Util = ns.Util
local fmtInt = ns.Util.fmtInt
local fmt = RU.fmt

---------------------------------------------------------------------------------------------------
-- Recap text
---------------------------------------------------------------------------------------------------

local function percent(x)
  return fmtInt(math.floor(x * 100 + 0.5)) .. "%"
end

-- "Hogger's Savage Maul", "Hogger's attack", "An enemy attack".
local function hitName(hit)
  if hit.enemy and hit.text then return hit.enemy .. "'s " .. hit.text end
  if hit.enemy then return hit.enemy .. "'s attack" end
  return hit.text or "An enemy attack"
end

-- One sentence on what happened.
local function causeText(res)
  local floors = fmtInt(res.floors)
  if res.outcome == "victory" then
    local text = "All " .. floors .. " floors cleared"
    if res.turns > 0 then text = text .. " in " .. fmtInt(res.turns) .. (res.turns == 1 and " turn" or " turns") end
    return text .. "."
  end
  local where = "floor " .. fmtInt(res.floor) .. " of " .. floors
  if res.outcome == "abandoned" then
    if res.corrupt then return "The run was closed on " .. where .. "." end
    return "You left the run on " .. where .. "."
  end
  local hit = res.recap.lastHit
  if not hit then return "Your team fell on " .. where .. "." end
  local text = hitName(hit) .. " finished your team on " .. where
  if hit.amount > 0 then
    text = text .. " (" .. fmt(hit.amount) .. " damage"
    if hit.hits and hit.hits > 1 then text = text .. " in " .. fmtInt(hit.hits) .. " hits" end
    text = text .. ")"
  end
  return text .. "."
end

-- A single enemy action that takes this share of the team's maximum HP is "a big hit": the lesson is to
-- respect that countdown. Below it the team was worn down, and the lesson is healing.
local BIG_HIT = 0.25

-- The name of the supply whose effect is of this kind ("delay" -> "Frost Oil"), or nil when this core
-- sells none: a tip only names a supply the player can really buy.
local function supplyFor(kind)
  local D = UI.Data
  if not D.suppliesOn() then return nil end
  for _, s in ipairs(D.supplies()) do
    local def = ns.Supplies[s.key]
    for _, e in ipairs(type(def.effects) == "table" and def.effects or {}) do
      if type(e) == "table" and e.kind == kind then return s.name end
    end
  end
  return nil
end

-- The name of a heal supply the run packed and never used (rewards.supplies.returned) when the hit that
-- finished the team was small enough for it to have kept the team standing, else nil. The core does not
-- record the team's HP before the hit (an optional `hpBefore` on the last hit is used when it does): without
-- it, the heal has to cover the whole hit.
local function savingPotion(res)
  local hit = res.recap.lastHit
  local maxHp = res.maxHp or 0
  if not (hit and hit.amount > 0 and maxHp > 0 and res.supplies and ns.Supplies) then return nil end
  for _, s in ipairs(res.supplies.returned) do
    local def = ns.Supplies[s.key]
    for _, e in ipairs(def and type(def.effects) == "table" and def.effects or {}) do
      if type(e) == "table" and e.kind == "healPct" then
        local heal = (tonumber(e.pct) or 0) * maxHp
        if (hit.hpBefore or 0) + heal > hit.amount then return s.name end
      end
    end
  end
  return nil
end

-- "Your team is level 5 and Westfall recommends 7: ..." when the team is clearly under level, else nil.
local function levelNote(res)
  local D = UI.Data
  local def = D.dungeon(res.dungeon)
  local recommended = res.recommended or (def and def.recommended) or 1   -- #64: the stage's level
  local teamLevel, members = D.teamLevel()
  if members > 0 and teamLevel < recommended - 1 then
    return "Your team is level " .. fmtInt(teamLevel) .. " and " .. (res.placeName or res.dungeonName) .. " recommends " ..
      fmtInt(recommended) .. ": train, or replay an earlier dungeon."
  end
  return nil
end

-- #103: the endgame floor's own mechanic (res.mechanic, UI.Data.defeatMechanic), in a line: what it does and how to beat
-- it. nil for a kind this build does not know.
local function mechanicTip(m)
  local kind = m.kind
  if kind == "blood" then
    local n = fmtInt(m.cap)
    return "Every move without a Heal match adds a mark to " .. (m.boss or "Hakkar") .. "'s blood. At " .. n ..
      " marks he strikes on top of his attacks, so match Heal at least once every " .. n .. " moves, even at full HP."
  elseif kind == "moira" then
    return (m.waiting or "Moira") .. " steps in if " .. (m.boss or "Thaurissan") .. " still stands after " .. fmtInt(m.turns) ..
      " moves, and she heals him. Save your skills for a fast kill before she arrives."
  elseif kind == "statues" then
    return "Light the statues in order, one match per move: " .. table.concat(m.order, ", then ") .. ". " ..
      (m.boss or "The guardian") .. " comes with the last one, so heal up before you light it."
  elseif kind == "ring" then
    return "The Ring of Law draws a challenger each run, and each one fights its own way. If this one beat you, the " ..
      "next run may draw another."
  elseif kind == "mallet" then
    return "When " .. (m.add or "Velratha") .. " falls, the Mallet rings and " .. (m.boss or "Gahz'rilla") ..
      " rises at once. Heal up before you finish her."
  elseif kind == "stairs" then
    local text = "The trolls come down the stairs in " .. fmtInt(m.waves) .. " waves, " .. fmtInt(m.every) ..
      " moves apart. Kill each wave fast so they do not pile up."
    if m.crew then text = text .. " Bly's crew wears them down, but the kills are yours." end
    return text
  elseif kind == "waters" then
    local who = m.freer or "Celebras"
    if m.heroic and m.freer then
      if m.before then
        return "The water is poisoned, and on Heroic it stays that way after " .. who .. " is free. Defeat him early " ..
          "anyway: he turns the board's Poison to Heal once and heals you after every move."
      end
      return "On Heroic the water stays poisoned after " .. who .. " is free. Match around the Poison orbs: every one " ..
        "you match costs HP."
    end
    local text = "The water is poisoned: an orb turns to Poison after every move, and matching Poison costs HP."
    if m.freer then
      return text .. " Defeat " .. who .. " to free him. He turns the Poison to Heal and the water runs clean."
    end
    return text .. " Match around the Poison orbs and keep matching Heal."
  elseif kind == "scorched" then
    local fewer = m.heal >= 0.74 and m.heal <= 0.76 and "a quarter fewer Heal orbs fall"
      or m.heal >= 0.49 and m.heal <= 0.51 and "Heal orbs fall half as often" or "fewer Heal orbs fall"
    return "On Heroic " .. fewer .. ". Match Heal whenever it shows up, and keep a healing skill ready."
  end
  return nil
end

-- #103: the core's causes a floor's mechanic explains better. The specific ones (a combo shield, an absorb, a void,
-- Resolve) name what to do already and stay. A big hit stays too, except where the mechanic is the hit: the blood's
-- strike, and Thaurissan's hits once Moira has joined (a defeat on that floor means she did).
local MECHANIC_BIG_HIT = { blood = true, moira = true }

-- The tip for the core's cause of the defeat (recap.cause): what happened, what to do about it, and one
-- more thing that helps (levels when the team is under level, otherwise a supply). nil for a cause this
-- build does not know.
local function causeTip(res)
  local rc = res.recap
  local info = rc.causeInfo or {}
  local enemy = info.enemy
  local cause = rc.cause
  local mech = res.mechanic
  if mech and (cause == "attrition" or cause == "poison" or (cause == "bigHit" and MECHANIC_BIG_HIT[mech.kind])) then
    local tip = mechanicTip(mech)
    if tip then return tip end
  end
  if cause == "comboShield" then
    local who = enemy and (enemy .. "'s shield") or "A combo shield"
    local need = info.combos and fmtInt(info.combos) or nil
    local text = who .. " stops every move with fewer than " .. (need and (need .. " combos") or "the combos it asks for")
    if info.turns and info.turns > 0 then
      text = text .. ": " .. fmtInt(info.turns) .. " of your moves did nothing"
    end
    text = text .. ". Go for " .. (need or "more") .. " small matches in one move; the banner on its portrait counts them."
    local potion = supplyFor("moveTime")
    if potion then text = text .. " A " .. potion .. " gives you more time to do it." end
    return text
  elseif cause == "damageVoid" then
    return (enemy or "An enemy") .. " voided your big hits. Make smaller matches or wait for its void to expire."
  elseif cause == "damageAbsorb" then
    return (enemy or "An enemy") .. " healed from your big hits. Keep each hit below its threshold or wait for the absorb to expire."
  elseif cause == "resolve" then
    return (enemy or "An enemy") .. " survived a lethal hit with Resolve. Bring it below half HP first, or follow up with another hit."
  elseif cause == "absorb" then
    local attr = info.attr and UI.Data.attrName(info.attr) or nil
    local text
    if attr then
      text = (enemy or "An enemy") .. " absorbs " .. attr .. " damage: your " .. attr .. " hits healed it"
      if info.amount and info.amount > 0 then text = text .. " for " .. fmt(info.amount) end
      text = text .. ". While \"Absorbs " .. attr .. "\" shows on its portrait, match your other colours" ..
        " and keep the " .. attr .. " orbs for later."
    else
      text = (enemy or "An enemy") .. " absorbed your damage and healed from it. While \"Absorbs\" shows on its " ..
        "portrait, match the colours it does not name."
    end
    return text
  elseif cause == "bigHit" then
    local what = "One enemy attack"
    if enemy and info.text then what = enemy .. "'s " .. info.text elseif enemy then what = enemy .. "'s attack" end
    local text = what .. " took " .. (info.pct and percent(info.pct) or "most") .. " of your HP in one go. " ..
      "Its countdown says when it lands. Be near full HP by then"
    -- Name the shield the team really owns ("Thick Hide"), else the general advice.
    local shield = UI.Data.teamShield()
    if shield then
      text = text .. ", or press " .. shield.skill .. " first: it " .. shield.text .. "."
    else
      text = text .. ", or use a shield skill."
    end
    local extra = levelNote(res)
    local oil = supplyFor("delay")
    if extra then text = text .. " " .. extra
    elseif oil then text = text .. " " .. oil .. " pushes every enemy back a turn." end
    return text
  elseif cause == "poison" then
    local text = "Poison did it"
    if info.amount and info.amount > 0 then
      text = "Poison took " .. fmt(info.amount) .. " HP"
      if info.ticks and info.ticks > 1 then text = text .. " over " .. fmtInt(info.ticks) .. " turns" end
    end
    text = text .. ". It bites every turn until it wears off, so match Heal orbs early."
    local draught = supplyFor("cleanse")
    local extra = levelNote(res)
    if draught then text = text .. " A " .. draught .. " cures it on the spot."
    elseif extra then text = text .. " " .. extra end
    return text
  elseif cause == "attrition" then
    local text = "Your HP ran down over the whole fight. Match Heal orbs before you drop " ..
      "below half, and take out the enemy with the lowest countdown first."
    local extra = levelNote(res)
    local potion = supplyFor("healPct")
    if extra then text = text .. " " .. extra
    elseif potion and not savingPotion(res) then text = text .. " A " .. potion .. " covers one bad turn." end
    return text
  end
  return nil
end

-- One line of advice after a defeat, from what the result says about it. nil for other outcomes.
local tipBody
local function tipText(res)
  if res.outcome ~= "defeat" then return nil end
  local tip = tipBody(res)
  -- A packed heal that was never used and would have covered the last hit: say so (poison is no single hit).
  local saver = res.recap.cause ~= "poison" and savingPotion(res) or nil
  if saver then tip = tip .. " Your unused " .. saver .. " would have kept you standing." end
  return tip
end

function tipBody(res)
  local D = UI.Data
  -- The core's own verdict on why the team fell comes first (Revision 3).
  if res.recap.cause then
    local tip = causeTip(res)
    if tip then return tip end
  end
  local hit = res.recap.lastHit
  local maxHp = res.maxHp or 0
  local share = (hit and maxHp > 0) and (hit.amount / maxHp) or 0

  -- The core may name the action (optional field): a telegraphed heavy attack is the clearest lesson.
  local action = hit and hit.key and ns.EnemyActions and ns.EnemyActions[hit.key] or nil
  if action and action.action == "attack" and (action.mult or 1) >= 2 then
    return hitName(hit) .. " hits for " .. Util.fmtMult(action.mult) ..
      " its normal damage. Heal up or use a shield skill before its countdown reaches 0."
  end

  local def = D.dungeon(res.dungeon)
  local recommended = res.recommended or (def and def.recommended) or 1   -- #64: the stage's level
  local teamLevel, members = D.teamLevel()
  if members > 0 and teamLevel < recommended - 1 then
    return "Your team averages level " .. fmtInt(teamLevel) .. " and " .. (res.placeName or res.dungeonName) .. " recommends level " ..
      fmtInt(recommended) .. ". Train on the Team screen, or replay an earlier dungeon for XP."
  end
  if hit and share >= BIG_HIT then
    if hit.boss then
      return hitName(hit) .. " took " .. percent(share) .. " of your HP in one go. Watch the countdown beside " ..
        "the boss: heal up or use a shield skill before it reaches 0."
    end
    return hitName(hit) .. " took " .. percent(share) .. " of your HP in one go. Bring that enemy down first, " ..
      "or delay it with a skill, before its countdown reaches 0."
  end
  if hit then
    return "You were worn down a little at a time. Match Heal orbs before your HP gets low, and match " ..
      "5 or more of a colour to hit every enemy at once."
  end
  return "Watch the countdown beside each enemy, and match Heal orbs when your HP drops below half."
end

-- "Best combo 6    HP left 420 / 650" (victory) or "Best combo 4    Damage dealt 12,345    Lowest HP 35".
local function statsText(res)
  local rc = res.recap
  local parts = {}
  local function add(label, value)
    parts[#parts + 1] = Theme.Paint("dim", label .. " ") .. value
  end
  if rc.bestCombo and rc.bestCombo > 0 then add("Best combo", fmtInt(rc.bestCombo)) end
  if res.outcome == "victory" then
    if res.hp and res.maxHp and res.maxHp > 0 then
      local frac = res.hp / res.maxHp
      local color = frac >= 0.5 and "good" or (frac >= 0.25 and "warn" or "bad")
      add("HP left", Theme.Paint(color, fmt(res.hp) .. " / " .. fmt(res.maxHp)))
    end
    -- A continued run fell to 0 by definition: "Continued twice" stands where "Lowest 0" would.
    if (res.continues or 0) > 0 then
      add("Continued", ns.Describe.times(res.continues))
    elseif rc.lowestHp and res.hp and rc.lowestHp < res.hp then
      add("Lowest", fmt(math.max(0, rc.lowestHp)))
    end
  else
    if res.turns > 0 then add("Turns", fmtInt(res.turns)) end
    if rc.totalDamage and rc.totalDamage > 0 then add("Damage dealt", fmt(rc.totalDamage)) end
    if (res.continues or 0) > 0 then add("Continued", ns.Describe.times(res.continues)) end
    if res.outcome == "abandoned" and res.hp and res.maxHp and res.maxHp > 0 then
      add("HP", fmt(res.hp) .. " / " .. fmt(res.maxHp))
    end
  end
  return table.concat(parts, "     ")
end


RU.percent = percent
RU.causeText = causeText
RU.tipText = tipText
RU.statsText = statsText
