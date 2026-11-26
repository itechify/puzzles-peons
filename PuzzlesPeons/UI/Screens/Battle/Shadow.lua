local ADDON, ns = ...
-- Battle screen: the Shadowfang Keep mechanics (Revision 5).
--   Shadow Port: an enemy that is out of reach has a ghosted model, an "Out of reach" plate over its HP bar
--     and no target marks; a click on it says so, and so does a move whose attacks pass it by.
--   Veil of Shadow: the "Veiled" chip on the team HP bar and the tag on the smaller heal numbers.
--   Blood Moon (Heroic): a mark on each enemy's HP bar where it will enrage.
--   Intent lines too long for their two rows fall back to a shorter wording (the tooltip has all of it).
-- Everything here paints from the view-model, so a skipped presentation and a /reload show the same thing.
local BU = ns.BattleUI
local floor = math.floor
local max = math.max
local min = math.min
local CW = BU.CW
local STAGE_Y = BU.STAGE_Y
local ACTION_ICON = BU.ACTION_ICON
local fmtInt = BU.fmtInt
local S
BU.onState(function(s) S = s end)
local floatText = BU.floatText
local burst = BU.burst
local enemyCenter = BU.enemyCenter

ACTION_ICON.convert = "Interface\\Icons\\Ability_Creature_Cursed_02"
ACTION_ICON.phase = "Interface\\Icons\\Spell_Shadow_Teleport"
ACTION_ICON.veil = "Interface\\Icons\\Spell_Shadow_GatherShadows"

local VIOLET = { 0.66, 0.48, 1 }
local GHOST_ALPHA = 0.32

-- e.status.phased ({ turns }) while the enemy is alive and out of reach, else nil. #85: a waiting enemy (e.waiting) is
-- out of reach too: { waiting = <the key it waits for> }.
local function phased(e)
  if type(e) ~= "table" or e.dead then return nil end
  if e.waiting then return { waiting = e.waiting } end
  if type(e.status) ~= "table" then return nil end
  return e.status.phased or nil
end

local function orbName(attr)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[attr]
  return info and info.name or tostring(attr or "?")
end

------------------------------------------------------------------------ Shadow Port

-- The "Out of reach" plate (slot.phasePlate, a two-line plate like the combo shield's). Returns true when
-- it shows; the rule plates then stack on top of it.
local function paintPhasePlate(slot, e)
  local p = slot.phasePlate
  local ph = phased(e)
  if not ph then p:Hide() return false end
  local turns = floor(tonumber(ph.turns) or 1)
  p.icon:SetTexture(ACTION_ICON.phase)
  p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p.line1:SetText("Out of reach")
  p.line2:SetText("for " .. fmtInt(turns) .. (turns == 1 and " turn" or " turns"))
  if ph.waiting then -- #85: it steps in when the one it waits for falls
    p.line1:SetText("Waiting")
    p.line2:SetText("for " .. (BU.waitingFor and BU.waitingFor(e) or "the boss"))
    if e.key == "princess_moira" then p.line2:SetText("Untargetable") end -- #92
  end
  p.edge:SetColorTexture(VIOLET[1], VIOLET[2], VIOLET[3], 1)
  p.line1:SetTextColor(0.88, 0.80, 1)
  p.line2:SetTextColor(0.78, 0.74, 0.86)
  p:Show()
  return true
end

-- The model of an enemy that is out of reach is a ghost; its name greys. The countdown, HP bar and intent
-- keep their full strength: it still acts.
local function paintGhost(slot, e)
  local ghost = phased(e) ~= nil
  if slot.ghostShown == ghost then return end
  slot.ghostShown = ghost
  slot.model:SetAlpha(ghost and GHOST_ALPHA or 1)
  slot.attr:SetAlpha(ghost and 0.5 or 1)
end

-- Enemy i is out of reach: its plate flashes (the plate already says "Out of reach", so nothing floats over
-- it). Only an enemy with no plate showing gets the floating words.
local function phaseCue(i)
  local slot = S.slots[i]
  if not slot then return end
  local p = slot.phasePlate
  if p:IsShown() then
    if p.flashTween then p.flashTween.dead = true end
    p.flash:SetColorTexture(VIOLET[1], VIOLET[2], VIOLET[3], 1)
    p.flashTween = S.tw:Add(0.6, function(q) p.flash:SetAlpha(0.85 * (1 - q)) end, nil, nil, true)
    return
  end
  local x = enemyCenter(i)
  floatText("Out of reach", x, STAGE_Y + 84, { size = 15, r = 0.82, g = 0.70, b = 1, rise = 10, hold = 0.7 })
end

-- A move's attacks pass every enemy that is out of reach: once per enemy per turn, when the turn had
-- something to attack with (an attack event, or a combo in a colour the team uses).
local function passCue()
  local vm, plan = S.vm, S.plan
  if not (vm and plan) then return end
  local attacking = next(plan.total) ~= nil
  if not attacking then
    for _, c in ipairs(plan.combos or {}) do
      for _, m in ipairs(vm.team) do
        if (m.bound or 0) <= 0 and (m.attr == c.type or m.sub == c.type) then attacking = true end
      end
    end
  end
  if not attacking then return end
  S.ruleShown = S.ruleShown or {}
  for i, e in ipairs(vm.enemies) do
    if phased(e) and not S.ruleShown["p" .. i] then
      S.ruleShown["p" .. i] = true
      phaseCue(i)
    end
  end
end

-- An enemy went out of reach (Shadow Port landed) or came back: a puff where it stands.
local function phaseBurst(i)
  local x, y = enemyCenter(i)
  burst(x, y, VIOLET[1], VIOLET[2], VIOLET[3], 130, 0.4)
end

------------------------------------------------------------------------ Veil of Shadow

-- The chip for the team HP bar (a debuff), or nil.
local function veilEntry(status)
  local v = type(status) == "table" and status.veil or nil
  if type(v) ~= "table" then return nil end
  local turns = fmtInt(v.turns or 0)
  return { ACTION_ICON.veil, "Veiled " .. turns, turns, debuff = true }
end

-- Style of a Heal-orb heal number: under the veil it is tagged with what the veil took ("VEILED -50%").
local function healStyle(status)
  local style = { size = 20, r = 0.45, g = 1, b = 0.5, rise = 30 }
  local v = type(status) == "table" and status.veil or nil
  if type(v) == "table" and tonumber(v.mult) and v.mult < 1 then
    style.r, style.g, style.b = 0.62, 0.86, 0.66
    style.tag = "VEILED -" .. fmtInt(floor((1 - v.mult) * 100 + 0.5)) .. "%"
    style.tagColor = { 0.80, 0.66, 1 }
    style.tagSize = 12
  end
  return style
end

------------------------------------------------------------------------ Blood Moon

-- Where enemy e will enrage, as a fraction of its HP bar, or nil: a Blood Moon run only, and only until
-- the enrage has fired.
local function enrageAt(e)
  local mod = S.vm and S.vm.heroic
  if not (mod and mod.key == "bloodmoon") or e.dead then return nil end
  if type(e.status) == "table" and e.status.enraged then return nil end
  for k, th in ipairs(type(e.thresholds) == "table" and e.thresholds or {}) do
    if type(th) == "table" and th.enrage and tonumber(th.below) and not (type(e.fired) == "table" and e.fired[k]) then
      return th.below
    end
  end
  return nil
end

-- A thin red mark across the enemy's HP bar at its enrage point.
local function paintEnrageMark(slot, e)
  local at = enrageAt(e)
  local mark = slot.enrageMark
  if not at then
    if mark then mark:Hide() end
    return
  end
  if not mark then
    mark = slot.hp:CreateTexture(nil, "ARTWORK", nil, 3)
    mark:SetColorTexture(1, 0.30, 0.18, 1)
    mark:SetWidth(2)
    slot.enrageMark = mark
  end
  mark:ClearAllPoints()
  local x = 1 + floor((slot.hp.w - 2) * at + 0.5)
  mark:SetPoint("TOP", slot.hp, "TOPLEFT", x, 2)
  mark:SetPoint("BOTTOM", slot.hp, "BOTTOMLEFT", x, -2)
  mark:Show()
end

-- The share of HP the run's Blood Moon enrages at (from the run's own copy of the modifier, else the content).
local function moonBelow()
  local run = ns.db and ns.db.run
  local m = run and type(run.modifier) == "table" and run.modifier or nil
  if not (m and m.below) then
    local d = S.vm and ns.Dungeons and ns.Dungeons[S.vm.dungeon]
    m = d and type(d.heroic) == "table" and d.heroic.modifier or nil
  end
  return type(m) == "table" and tonumber(m.below) or nil
end

-- Extra tooltip lines for an enemy: where it will enrage. The Blood Moon is named only for the mark it
-- set: an enemy that enrages by its own rule (Nandos, at half) keeps that rule under the moon.
local function enemyNotes(e)
  local at = enrageAt(e)
  if not at then return {} end
  local text = "Enrages below " .. fmtInt(floor(at * 100 + 0.5)) .. "% HP."
  local moon = moonBelow()
  if moon and math.abs(moon - at) < 0.0001 then text = "Blood Moon: " .. text:sub(1, 1):lower() .. text:sub(2) end
  return { { text, "bad" } }
end

------------------------------------------------------------------------ intent lines

-- A shorter wording for the Revision 5 intents, or nil.
local function shortIntent(it)
  local name = it.text or ""
  if it.action == "convert" then
    return name .. ": " .. orbName(it.from) .. " to " .. orbName(it.to)
  elseif it.action == "veil" and tonumber(it.mult) then
    return name .. ": Heal -" .. fmtInt(floor((1 - it.mult) * 100 + 0.5)) .. "%"
  elseif it.action == "phase" then
    return name .. ": out of reach"
  end
  return nil
end

-- Attacks and the like read "Void Slam" over "522 dmg": the name on the first row, the figure and its unit on
-- the second, so a unit never wraps to a row of its own. A name too long for its row is cut with "..".
local STACKED = { attack = true, blight = true, heal = true, poison = true }

-- Sets an intent line (two rows of text). A sentence that needs a third row gives way to the core's shorter
-- wording (Describe.intentShort), then to that without the action's name; the tooltip has all of it.
local function setIntentText(fs, it, full)
  fs:SetText(full)
  local W = ns.Widgets
  if not (W and W.TextHeight and ns.Theme and ns.Theme.LINE) then return end
  local Describe = ns.Describe
  local run = ns.db and ns.db.run
  local h = fs:GetHeight()
  local function fits() return W.TextHeight(fs) <= 2 * ns.Theme.LINE end
  if STACKED[it.action] and Describe and Describe.intentShort then
    local name = it.text or ""
    local body = Describe.intentShort(it, run, true)
    if name ~= "" and body ~= "" then
      local shown = name
      for _ = 1, #name do
        fs:SetText(shown .. "\n" .. body)
        if fits() then fs:SetHeight(h) return end
        name = name:sub(1, #name - 1):gsub("%s+$", "")
        if #name < 4 then break end
        shown = name .. ".."
      end
    end
    fs:SetText(body)
    fs:SetHeight(h)
    return
  end
  local tries = {}
  if Describe and Describe.intentShort then
    tries[1] = Describe.intentShort(it, run)
    tries[2] = Describe.intentShort(it, run, true)
  else
    tries[1] = shortIntent(it)
  end
  for _, t in ipairs(tries) do
    if fits() then break end
    if t and t ~= "" then fs:SetText(t) end
  end
  fs:SetHeight(h)
end

-- A ready skill the core refused (reason "noTarget": it only hits, and nothing can be hit): a small boxed note
-- over the card (dark fill, amber edge), which stays READY.
local function refusalBox()
  local box = S.refusalBox
  if box then return box end
  box = CreateFrame("Frame", nil, S.fx)
  box:SetSize(250, 22)
  box.edge = BU.solid(box, "BACKGROUND", 0.95, 0.65, 0.3, 1)
  box.edge:SetAllPoints()
  box.bg = BU.solid(box, "BORDER", 0.07, 0.04, 0.02, 0.95)
  box.bg:SetPoint("TOPLEFT", 1, -1)
  box.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  box.label = BU.text(box, 12, "OUTLINE")
  box.label:SetPoint("CENTER", 0, 0)
  box.label:SetTextColor(1, 0.85, 0.6)
  box:Hide()
  S.refusalBox = box
  return box
end

local function refusal(slotIdx, reason)
  local D = ns.UI and ns.UI.Data
  local x, y = BU.cardCenter(slotIdx)
  local msg = D and D.reason and D.reason(reason) or "No enemy can be hit right now."
  local box = refusalBox()
  box.label:SetText(msg)
  local w = floor((box.label:GetStringWidth() or 190) + 20)
  box:SetWidth(max(120, min(CW - 16, w)))
  box:ClearAllPoints()
  box:SetPoint("CENTER", S.inner, "TOPLEFT", max(box:GetWidth() / 2 + 8, min(CW - box:GetWidth() / 2 - 8, x)), -(y - 6))
  box:SetFrameLevel(S.fx:GetFrameLevel() + 6)
  box:Show()
  box:SetAlpha(1)
  if box.tween then box.tween.dead = true end
  box.tween = S.tw:Add(1.5, function(p)
    box:SetAlpha(p < 0.75 and 1 or (1 - p) / 0.25)
  end, function() box:Hide() end, nil, true)
  if ns.Widgets and ns.Widgets.Sound then ns.Widgets.Sound("error") end
end

-- The last line of an enemy's tooltip: what a click does.
local function targetLine(e, isTarget)
  if e and e.waiting and BU.waitingFor then
    return "It can't be targeted. It steps in when " .. BU.waitingFor(e) .. " falls."
  end
  if phased(e) then return "It can't be targeted until it comes back." end
  return isTarget and "Targeted. Click to clear." or "Click to target."
end

BU.phased = phased
BU.paintPhasePlate = paintPhasePlate
BU.paintGhost = paintGhost
BU.phaseCue = phaseCue
BU.passCue = passCue
BU.phaseBurst = phaseBurst
BU.veilEntry = veilEntry
BU.healStyle = healStyle
BU.paintEnrageMark = paintEnrageMark
BU.enemyNotes = enemyNotes
BU.setIntentText = setIntentText
BU.targetLine = targetLine
BU.refusal = refusal
