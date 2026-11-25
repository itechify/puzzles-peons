local ADDON, ns = ...
-- Battle screen: the floor header and the enemy stage (slots, plates, intents, status chips) and their tooltips.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local min = math.min
local floor = math.floor
local pi = math.pi
local max = math.max
local CW = BU.CW
local HEADER_H = BU.HEADER_H
local STAGE_Y = BU.STAGE_Y
local STAGE_H = BU.STAGE_H
local SKULL = BU.SKULL
local ZONE_TINT = BU.ZONE_TINT
local ACTION_ICON = BU.ACTION_ICON
local fmtInt = BU.fmtInt
local FONT = BU.FONT
local MIN_FONT = BU.MIN_FONT
local animK = BU.animK
local TARGET_H = 152 -- the target frame's height: from the name down past the HP bar (slot y 134..148)
local S
BU.onState(function(s) S = s end)
local orbColor = BU.orbColor
local enemyDef = BU.enemyDef
local tooltipShow = BU.tooltipShow
local tooltipHide = BU.tooltipHide
local heroicPaint = BU.heroicPaint
local outQuad = BU.outQuad
local text = BU.text
local solid = BU.solid
local newHpBar = BU.newHpBar
local newChips = BU.newChips
local slotLayout = BU.slotLayout
local phased = BU.phased
local Pace = BU.Pace

------------------------------------------------------------------------ construction

local function buildHeader(s)
  local h = CreateFrame("Frame", nil, s.inner)
  h:SetSize(CW, HEADER_H)
  h:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 0, 0)
  local bg = solid(h, "BACKGROUND", 0, 0, 0, 0.55)
  bg:SetAllPoints()
  s.floorText = text(h, 12, "OUTLINE")
  s.floorText:SetPoint("LEFT", 8, 0)
  s.floorText:SetTextColor(1, 0.82, 0.2)
  s.zoneText = text(h, 11, "OUTLINE")
  s.zoneText:SetPoint("CENTER", 0, 0)
  s.zoneText:SetTextColor(0.9, 0.86, 0.75)
  s.turnText = text(h, 11, "OUTLINE")
  s.turnText:SetPoint("RIGHT", -8, 0)
  s.turnText:SetTextColor(0.7, 0.66, 0.58)
  -- Heroic runs: the centre text names the modifier, and pointing at it explains it. The frame covers the
  -- text only, and sits under the click-to-skip catcher, so it never takes a skip click.
  local tip = CreateFrame("Frame", nil, h)
  tip:SetPoint("TOPLEFT", s.zoneText, "TOPLEFT", -4, 3)
  tip:SetPoint("BOTTOMRIGHT", s.zoneText, "BOTTOMRIGHT", 4, -3)
  tip:EnableMouse(true)
  tip:SetScript("OnEnter", function(self) Battle._modifierTooltip(self) end)
  tip:SetScript("OnLeave", tooltipHide)
  tip:Hide()
  s.modTip = tip
  s.header = h
end

local function buildStage(s)
  local st = CreateFrame("Frame", nil, s.inner)
  st:SetSize(CW, STAGE_H + 2)
  st:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 0, -STAGE_Y)
  if st.SetClipsChildren then st:SetClipsChildren(true) end
  -- The tinted stage texture: copy 1 of the fallback parallax layer (#59, Battle/Walk.lua places it and its copies, or
  -- hides it under a dungeon's painted layers).
  local bg = st:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture(ns.OrbArt.Media("stage"))
  bg:SetSize(CW, STAGE_H + 2)
  bg:SetPoint("TOPLEFT", st, "TOPLEFT", 0, 0)
  s.stageBg = bg
  -- A light shade over the tinted fallback only: painted scenery (#60) keeps its text zones dark itself, and the hit
  -- numbers read the same with or without it there, so Walk.apply hides it under painted layers.
  local shade = st:CreateTexture(nil, "BACKGROUND", nil, 1)
  shade:SetAllPoints()
  shade:SetColorTexture(0, 0, 0, 0.15)
  s.stageShade = shade
  s.stage = st
  -- Click on empty stage clears the target.
  st:EnableMouse(false)
  s.slots = {}
  for i = 1, 3 do s.slots[i] = Battle._buildEnemySlot(s, st, i) end
end

function Battle._buildEnemySlot(s, parent, i)
  local slot = CreateFrame("Button", nil, parent)
  slot:SetSize(130, STAGE_H)
  slot:RegisterForClicks("LeftButtonUp")
  slot.index = i

  local name = text(slot, 12, "OUTLINE")
  name:SetPoint("TOP", slot, "TOP", 8, -3)
  name:SetWidth(120)
  name:SetHeight(15)
  name:SetWordWrap(false)
  slot.name = name
  local attr = slot:CreateTexture(nil, "OVERLAY")
  attr:SetSize(15, 15)
  attr:SetPoint("RIGHT", name, "LEFT", 0, 0)
  slot.attr = attr
  -- BOSS tag: a small pill inside the stage, top-left of the model (never under the header).
  local bossTag = CreateFrame("Frame", nil, slot)
  bossTag:SetSize(38, 15)
  bossTag:SetPoint("TOPLEFT", slot, "TOPLEFT", 3, -20)
  bossTag:SetFrameLevel(slot:GetFrameLevel() + 13)
  local bossBg = solid(bossTag, "BACKGROUND", 0.45, 0.05, 0.03, 0.92)
  bossBg:SetAllPoints()
  local boss = text(bossTag, 11, "OUTLINE")
  boss:SetPoint("CENTER", 0, 0)
  boss:SetText("BOSS")
  boss:SetTextColor(1, 0.85, 0.6)
  bossTag.label, bossTag.bg = boss, bossBg
  bossTag:Hide()
  slot.bossTag = bossTag

  slot.model = ns.Models.Create(slot, 130, 114, { portraitSize = 80, camScale = 1.2 })
  slot.model.frame:SetPoint("TOP", slot, "TOP", 0, -18)

  -- Target marker: a gold chevron pointing down over the name.
  local tgt = slot:CreateTexture(nil, "OVERLAY")
  tgt:SetTexture(ns.OrbArt.Media("chevron"))
  tgt:SetSize(16, 16)
  if tgt.SetRotation then tgt:SetRotation(-pi / 2) end
  tgt:SetVertexColor(1, 0.85, 0.2)
  tgt:SetPoint("TOP", slot, "TOP", 0, 10)
  tgt:Hide()
  slot.targetMark = tgt
  -- A gold frame around the targeted enemy's column (name down to the HP bar): only the target has one.
  local frame = {}
  local function edge(anchor, y, w, h)
    local t = slot:CreateTexture(nil, "OVERLAY", nil, 6)
    t:SetColorTexture(1, 0.82, 0.25, 1)
    t:SetSize(w or 2, h or 2)
    t:SetPoint(anchor, slot, anchor, 0, y)
    t:Hide()
    frame[#frame + 1] = t
    return t
  end
  local top, bottom = edge("TOPLEFT", 0), edge("TOPLEFT", -(TARGET_H - 2))
  edge("TOPLEFT", 0, 2, TARGET_H)
  edge("TOPRIGHT", 0, 2, TARGET_H)
  frame.top, frame.bottom = top, bottom
  slot.targetFrame = frame
  local ring = slot:CreateTexture(nil, "BACKGROUND", nil, 2)
  ring:SetTexture(ns.OrbArt.Media("glow"))
  ring:SetBlendMode("ADD")
  ring:SetVertexColor(1, 0.8, 0.3, 0.35)
  ring:SetSize(150, 60)
  ring:SetPoint("CENTER", slot, "TOP", 0, -122)
  ring:Hide()
  slot.targetRing = ring

  -- Countdown badge.
  local badge = CreateFrame("Frame", nil, slot)
  badge:SetSize(36, 36)
  badge:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -2, -20)
  badge:SetFrameLevel(slot:GetFrameLevel() + 12)
  local bt = badge:CreateTexture(nil, "ARTWORK")
  bt:SetTexture(ns.OrbArt.Media("badge"))
  bt:SetAllPoints()
  local bglow = badge:CreateTexture(nil, "BACKGROUND")
  bglow:SetTexture(ns.OrbArt.Media("glow"))
  bglow:SetBlendMode("ADD")
  bglow:SetSize(60, 60)
  bglow:SetPoint("CENTER")
  bglow:SetVertexColor(1, 0.2, 0.1)
  bglow:SetAlpha(0)
  badge.glow = bglow
  local cd = text(badge, 18, "THICKOUTLINE")
  cd:SetPoint("CENTER", 0, 1)
  badge.text = cd
  slot.badge = badge

  -- Strong / weak arrow (shown while dragging), under the BOSS tag.
  local arrow = CreateFrame("Frame", nil, slot)
  arrow:SetSize(44, 20)
  arrow:SetPoint("TOPLEFT", slot, "TOPLEFT", 3, -38)
  arrow:SetFrameLevel(slot:GetFrameLevel() + 12)
  local at = arrow:CreateTexture(nil, "OVERLAY")
  at:SetTexture(ns.OrbArt.Media("chevron"))
  at:SetSize(16, 16)
  at:SetPoint("LEFT")
  local atxt = text(arrow, 12, "OUTLINE")
  atxt:SetPoint("LEFT", at, "RIGHT", 1, 0)
  arrow.tex, arrow.text = at, atxt
  arrow:Hide()
  slot.arrow = arrow

  slot.hp = newHpBar(slot, 120, 14, s.tw, 11)
  slot.hp:SetPoint("TOP", slot, "TOP", 0, -134)

  -- Rule plates over the foot of the model, just above the HP bar: the combo shield ("Needs 4 combos" /
  -- "you have N", live during the drag and the resolve), the absorb ("Absorbs Fire" in its colour) and,
  -- under both, "Out of reach" while the enemy cannot be hit (Revision 5, Battle/Shadow.lua).
  slot.shieldPlate = Battle._newPlate(slot, 2)
  slot.absorbPlate = Battle._newPlate(slot, 1)
  slot.phasePlate = Battle._newPlate(slot, 2)
  slot.rulePlates = {}
  for _, key in ipairs({ "damageVoid", "damageAbsorb", "resolve" }) do slot.rulePlates[key] = Battle._newPlate(slot, 1) end

  -- Intent: icon + text (two lines). Lethal intents turn red with a skull.
  local ii = slot:CreateTexture(nil, "OVERLAY")
  ii:SetSize(15, 15)
  ii:SetPoint("TOPLEFT", slot.hp, "BOTTOMLEFT", 0, -3)
  ii:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  slot.intentIcon = ii
  local it = text(slot, 11, "OUTLINE")
  it:SetPoint("TOPLEFT", ii, "TOPRIGHT", 3, 1)
  it:SetWidth(104)
  it:SetJustifyH("LEFT")
  it:SetJustifyV("TOP")
  it:SetHeight(27)
  it:SetTextColor(1, 0.9, 0.7)
  slot.intentText = it

  -- Status chips (shield / absorb / combo shield / enraged): two rows, then compact, then "+N".
  slot.chips = newChips(slot, 124, 2, "LEFT")
  slot.chips.frame:SetPoint("TOPLEFT", slot.hp, "BOTTOMLEFT", 0, -32)

  slot:SetScript("OnClick", function() Battle._onEnemyClick(i) end)
  slot:SetScript("OnEnter", function(self) Battle._enemyTooltip(self, i) end)
  slot:SetScript("OnLeave", tooltipHide)
  slot:Hide()
  return slot
end

-- A plate: coloured edge, dark fill, an icon and one or two centred lines. lines = 1 | 2.
function Battle._newPlate(slot, lines)
  local p = CreateFrame("Frame", nil, slot)
  p:SetFrameLevel(slot:GetFrameLevel() + 11)
  p:SetHeight(lines == 2 and 31 or 19)
  p.edge = solid(p, "BACKGROUND", 1, 1, 1, 1)
  p.edge:SetAllPoints()
  p.bg = solid(p, "BORDER", 0.05, 0.03, 0.02, 0.92)
  p.bg:SetPoint("TOPLEFT", 1, -1)
  p.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  p.flash = solid(p, "ARTWORK", 1, 1, 1, 1, 1)
  p.flash:SetPoint("TOPLEFT", 1, -1)
  p.flash:SetPoint("BOTTOMRIGHT", -1, 1)
  p.flash:SetAlpha(0)
  local isz = lines == 2 and 20 or 15
  p.icon = p:CreateTexture(nil, "ARTWORK", nil, 2)
  p.icon:SetSize(isz, isz)
  p.icon:SetPoint("LEFT", 3, 0)
  p.line1 = text(p, lines == 2 and 12 or 11, "OUTLINE")
  p.line1:SetWordWrap(false)
  p.line1:SetJustifyH("CENTER")
  if lines == 2 then
    p.line1:SetPoint("LEFT", p.icon, "RIGHT", 1, 6)
    p.line1:SetPoint("RIGHT", p, "RIGHT", -3, 6)
    p.line2 = text(p, 11, "OUTLINE")
    p.line2:SetWordWrap(false)
    p.line2:SetJustifyH("CENTER")
    p.line2:SetPoint("LEFT", p.icon, "RIGHT", 1, -7)
    p.line2:SetPoint("RIGHT", p, "RIGHT", -3, -7)
  else
    p.line1:SetPoint("LEFT", p.icon, "RIGHT", 1, 0)
    p.line1:SetPoint("RIGHT", p, "RIGHT", -3, 0)
  end
  p:Hide()
  return p
end

------------------------------------------------------------------------ refresh from the view-model

-- One pip per floor after "Floor 2/4": cleared floors gold, the current one bright and larger, the ones
-- ahead dim, and every boss floor (its spec names a boss, #59: mid-dungeon bosses too) red. p.isBoss says which.
-- Returns the pips' width, for the centre text's room.
local PIP, PIP_CUR, PIP_GAP = 6, 8, 3
local function refreshPips(vm)
  local n = vm and floor(vm.floors or 0) or 0
  if n > 12 then n = 0 end
  local cur = vm and floor(vm.floor or 1) or 1
  -- #64: the floors of the run's stage (the main stage's are the dungeon's own).
  local def = vm and ns.Stages and ns.Stages.get(vm.dungeon, vm.stage) or (ns.Dungeons and vm and ns.Dungeons[vm.dungeon])
  local bossSet = Pace.bossFloors(def)
  local pips = S.floorPips
  if not pips then pips = {}; S.floorPips = pips end
  local x = 7
  for i = 1, max(n, #pips) do
    local p = pips[i]
    if i <= n then
      if not p then
        p = S.header:CreateTexture(nil, "ARTWORK")
        pips[i] = p
      end
      local size = (i == cur) and PIP_CUR or PIP
      p:SetSize(size, size)
      p:ClearAllPoints()
      p:SetPoint("LEFT", S.floorText, "RIGHT", x, 0)
      x = x + size + PIP_GAP
      local boss = bossSet[i] and true or false
      p.isBoss = boss
      if i < cur then p:SetColorTexture(1, 0.82, 0.2, 0.95)
      elseif i == cur then
        if boss then p:SetColorTexture(1, 0.38, 0.28, 1) else p:SetColorTexture(1, 0.97, 0.85, 1) end
      elseif boss then p:SetColorTexture(0.72, 0.18, 0.14, 0.95)
      else p:SetColorTexture(0.42, 0.37, 0.3, 0.9) end
      p:Show()
    elseif p then
      p:Hide()
    end
  end
  return n > 0 and (x - PIP_GAP) or 0
end

local function refreshHeader()
  local vm = S.vm
  local d = ns.Dungeons and vm and ns.Dungeons[vm.dungeon]
  S.floorText:SetText(vm and ("Floor " .. fmtInt(vm.floor or 1) .. "/" .. fmtInt(vm.floors or 1)) or "")
  local pipW = refreshPips(vm)
  S.turnText:SetText(vm and ("Turn " .. fmtInt((vm.turn or 0) + 1)) or "")
  local name = d and d.name or ""
  local mod = vm and vm.heroic
  if mod then
    -- "The Deadmines  Heroic: Fog of the Foundry". When the three texts would touch, the dungeon's name
    -- goes first (the stage shows where you are), then the modifier's (the tooltip still has it).
    local side = max((S.floorText.GetStringWidth and S.floorText:GetStringWidth() or 70) + pipW,
      S.turnText.GetStringWidth and S.turnText:GetStringWidth() or 60)
    local room = CW - 2 * (side + 8 + 10)
    local function fits(str)
      S.zoneText:SetText(str)
      return (S.zoneText.GetStringWidth and S.zoneText:GetStringWidth() or 0) <= room
    end
    local tag = heroicPaint("Heroic: " .. mod.name)
    if not fits(name .. "  " .. tag) and not fits(tag) then S.zoneText:SetText(heroicPaint("Heroic")) end
  else
    -- #64: a lead-up stage names itself: "Elwynn Forest: Northshire Valley", or the stage alone when that is too wide.
    local stage = vm and vm.stage and ns.Stages and ns.Stages.get(vm.dungeon, vm.stage) or nil
    -- #70: a zone's last stage names its sub-zone too ("Loch Modan: Mo'grosh Stronghold").
    if not stage and vm and ns.Zones and ns.Zones.finalName(vm.dungeon) then stage = ns.Stages.main(vm.dungeon) end
    S.zoneText:SetText(stage and (name .. ": " .. stage.name) or name)
    if stage then
      local side = max((S.floorText.GetStringWidth and S.floorText:GetStringWidth() or 70) + pipW,
        S.turnText.GetStringWidth and S.turnText:GetStringWidth() or 60)
      if (S.zoneText.GetStringWidth and S.zoneText:GetStringWidth() or 0) > CW - 2 * (side + 8 + 10) then
        S.zoneText:SetText(stage.name)
      end
    end
  end
  S.modTip:SetShown(mod ~= nil)
  local clock = ns.UI.Data.endgameClock(vm) -- #92
  if clock then S.zoneText:SetText(clock) end
  local tint = ZONE_TINT[d and d.art and d.art.background or ""] or ZONE_TINT[vm and vm.dungeon or ""] or { 0.7, 0.7, 0.7 }
  -- The parallax layers (#59): the dungeon's painted ones when ns.StageArt has them, else the tinted stage. The stage
  -- texture keeps the zone tint either way (hidden under painted layers).
  S.stageBg:SetVertexColor(tint[1], tint[2], tint[3])
  local key = vm and (ns.UI.Data.endgameScenery(vm) or vm.dungeon) -- #92
  local artKey = tostring(key) .. ":" .. tostring(ns.StageArt and key and ns.StageArt[key])
  if S.layersKey ~= artKey or not S.layers then
    S.layersKey = artKey
    BU.Walk.apply(key, tint)
  else
    BU.Walk.tint(tint)
  end
end

-- Status chip entries for an enemy (its own buffs: green border).
local function statusEntries(e)
  local out = {}
  local st = e.status or {}
  if st.resolve then out[#out + 1] = { ACTION_ICON.shield, "Resolve", "R", color = { 1, 0.85, 0.4 } } end
  if st.shield then
    out[#out + 1] = { ACTION_ICON.shield, "Guard " .. fmtInt(st.shield.turns), fmtInt(st.shield.turns),
      color = { 0.7, 0.85, 1 } }
  end
  -- Absorb and the combo shield are rules the player must act on: they get plates on the model
  -- (paintPlates), not chips.
  if st.enraged then
    out[#out + 1] = { ACTION_ICON.enraged, "Enraged", "!", color = { 1, 0.45, 0.35 } }
  end
  local zeal = BU.zealEntry and BU.zealEntry(e) -- #85: Scarlet Zeal (Battle/Scarlet.lua)
  if zeal then out[#out + 1] = zeal end
  return out
end

-- The combo shield plate: "Needs 4 combos" / "you have N". N is S.comboLive: the combos on the board
-- while you drag (first step, no cascades), then the running count as combos pop, then the turn's
-- total; nil when idle (shown as 0). Green once N reaches the need.
local function paintShieldPlate(slot, e)
  local p = slot.shieldPlate
  local cs = (not e.dead) and e.status and e.status.comboShield
  if not cs then p:Hide() return false end
  local need = cs.combos or 0
  local have = S.comboLive
  p.icon:SetTexture(ACTION_ICON.comboShield)
  p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p.line1:SetText("Needs " .. fmtInt(need) .. " combos")
  p.line2:SetText("you have " .. fmtInt(have or 0))
  if have and have >= need then
    p.edge:SetColorTexture(0.3, 0.9, 0.3, 1)
    p.line1:SetTextColor(0.65, 1, 0.6)
    p.line2:SetTextColor(0.5, 1, 0.45)
  elseif have and have > 0 then
    p.edge:SetColorTexture(1, 0.55, 0.15, 1)
    p.line1:SetTextColor(1, 0.85, 0.4)
    p.line2:SetTextColor(1, 0.92, 0.75)
  else
    p.edge:SetColorTexture(0.85, 0.4, 0.12, 1)
    p.line1:SetTextColor(1, 0.82, 0.3)
    p.line2:SetTextColor(0.78, 0.74, 0.68)
  end
  p.met = have and have >= need or false
  p:Show()
  return true
end

-- The absorb plate: "Absorbs Fire" with the attribute's icon, edge and text colour.
local function paintAbsorbPlate(slot, e, above)
  local p = slot.absorbPlate
  local ab = (not e.dead) and e.status and e.status.absorb
  if not ab then p:Hide() return end
  ns.OrbArt.Apply(p.icon, ab.attr)
  local r, g, b = orbColor(ab.attr)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[ab.attr]
  p.line1:SetText("Absorbs " .. (info and info.name or tostring(ab.attr)))
  p.line1:SetTextColor(0.55 + 0.45 * r, 0.55 + 0.45 * g, 0.55 + 0.45 * b)
  p.edge:SetColorTexture(r, g, b, 1)
  p:ClearAllPoints()
  p:SetPoint("BOTTOM", above, "TOP", 0, 2)
  p:Show()
end

local function paintPlates(i)
  local slot = S.slots[i]
  local e = S.vm and S.vm.enemies[i]
  if not slot then return end
  for _, p in pairs(slot.rulePlates) do p:Hide() end
  if not e then
    slot.shieldPlate:Hide()
    slot.absorbPlate:Hide()
    slot.phasePlate:Hide()
    return
  end
  -- Bottom up: out of reach, the combo shield, the absorb.
  local base = BU.paintPhasePlate(slot, e) and slot.phasePlate or slot.hp
  slot.shieldPlate:ClearAllPoints()
  slot.shieldPlate:SetPoint("BOTTOM", base, "TOP", 0, 2)
  local shielded = paintShieldPlate(slot, e)
  paintAbsorbPlate(slot, e, shielded and slot.shieldPlate or base)
  local above = slot.absorbPlate:IsShown() and slot.absorbPlate or (shielded and slot.shieldPlate or base)
  for _, key in ipairs({ "damageVoid", "damageAbsorb", "resolve" }) do
    local s = not e.dead and e.status and e.status[key]
    local p = slot.rulePlates[key]
    if s then
      p:SetWidth(min(slot:GetWidth() - 6, 132))
      p.icon:SetTexture(ACTION_ICON.shield)
      if key == "damageAbsorb" then
        -- "Heals from hits of 3,000+": a different rule from "Absorbs Fire", so it never says "absorb" (#52). The
        -- plate may grow to 170 px for it; in a narrow column the wording shortens instead.
        local n = ns.Util.fmtThousands(s.threshold)
        local room = min(slot:GetWidth() - 6, 170)
        for _, label in ipairs({ "Heals from hits of " .. n .. "+", "Heals: hits " .. n .. "+", "Heals at " .. n .. "+" }) do
          p.line1:SetText(label)
          local w = (p.line1.GetStringWidth and p.line1:GetStringWidth() or 0) + 24
          if w <= room then
            p:SetWidth(max(w, min(room, 132)))
            break
          end
        end
      else
        p.line1:SetText(key == "resolve" and ("Resolve > " .. fmtInt(s.threshold * 100) .. "%") or ("Void >= " .. fmtInt(s.threshold)))
      end
      p.line1:SetTextColor(1, 0.85, 0.5)
      p.edge:SetColorTexture(0.85, 0.6, 0.3, 1)
      p:ClearAllPoints(); p:SetPoint("BOTTOM", above, "TOP", 0, 2); p:Show()
      above = p
    end
  end
end

-- Repaints the combo shield plates only (called on every swap while dragging and on every combo pop).
local function paintComboCount()
  local vm = S.vm
  if not vm then return end
  for i = 1, #vm.enemies do
    local e = vm.enemies[i]
    if e and not e.dead and e.status and e.status.comboShield then paintShieldPlate(S.slots[i], e) end
  end
end

local function anyComboShield()
  local vm = S.vm
  if not vm then return false end
  for _, e in ipairs(vm.enemies) do
    if not e.dead and e.status and e.status.comboShield then return true end
  end
  return false
end

-- Combos on the board the view shows now (first step only, as the core would find them).
local function liveCombos()
  local Board = ns.Board
  local view = S.view
  if not (Board and Board.findCombos and view) then return 0 end
  -- Flooded cells (Rising Water) never match: the count reads the view's water too.
  local ok, list = pcall(Board.findCombos, { cols = view.cols or 6, rows = view.rows or 5, cells = view:GetCells(),
    fx = view.GetFx and view:GetFx() or nil, mods = view.GetMods and view:GetMods() or nil })
  return ok and type(list) == "table" and #list or 0
end

-- Damage the intent would deal to the team (all hits). Uses the core's mitigated figure when it
-- provides one (intent.expected, or ns.Combat.intentDamage), else the intent's own numbers.
local function intentDamage(it, run)
  if not it or it.action ~= "attack" then return 0 end
  if type(it.expected) == "number" then return it.expected end
  local Combat = ns.Combat
  if Combat and Combat.intentDamage and run then
    local ok, v = pcall(Combat.intentDamage, run, it)
    if ok and type(v) == "number" then return v end
  end
  return (it.amount or 0) * (it.hits or 1)
end

-- Intent icon and text; red with a skull when it would defeat the team at its current HP.
local function refreshIntent(i)
  local slot = S.slots[i]
  local e = S.vm and S.vm.enemies[i]
  if not slot or not e then return end
  local it = not (e.waiting and e.key == "princess_moira") and e.intent -- #92: Moira starts out of the fight.
  if it and not e.dead then
    local txt = ns.Describe and ns.Describe.intent(it, ns.db and ns.db.run) or (it.text or "")
    local lethal = it.action == "attack" and intentDamage(it, ns.db and ns.db.run) >= (S.vm.hp or 0)
    if lethal then
      slot.intentIcon:SetTexture(SKULL)
      slot.intentText:SetFont(FONT, MIN_FONT, "THICKOUTLINE")
      slot.intentText:SetTextColor(1, 0.5, 0.42)
    else
      slot.intentIcon:SetTexture(it.icon or ACTION_ICON[it.action] or ACTION_ICON.wait)
      slot.intentText:SetFont(FONT, MIN_FONT, "OUTLINE")
      slot.intentText:SetTextColor(1, 0.9, 0.7)
    end
    slot.lethal = lethal
    slot.intentIcon:Show()
    BU.setIntentText(slot.intentText, it, txt)
    slot.intentText:Show()
  else
    slot.lethal = false
    slot.intentIcon:Hide()
    slot.intentText:Hide()
  end
end

local function refreshEnemy(i)
  local slot = S.slots[i]
  local e = S.vm and S.vm.enemies[i]
  if not slot then return end
  for _, p in pairs(slot.rulePlates) do p:Hide() end
  if not e then slot:Hide() return end
  slot:Show()
  -- A long name steps down a size or two, then gives its short form (content `short`); 5% headroom.
  local def = enemyDef(e.key)
  local full = e.name or (def and def.name) or e.key
  local tries = { { full, 12 }, { full, 11 } }
  if def and def.short then tries[3], tries[4] = { def.short, 12 }, { def.short, 11 } end
  for _, t in ipairs(tries) do
    slot.name:SetFont(FONT, max(MIN_FONT, t[2]), "OUTLINE")
    slot.name:SetText(t[1])
    if (slot.name:GetStringWidth() or 0) <= slot.name:GetWidth() * 0.95 then break end
  end
  if e.boss then slot.name:SetTextColor(1, 0.55, 0.3) else slot.name:SetTextColor(1, 1, 1) end
  -- BOSS, or ELITE for a floor's named elite (Revision 3: e.elite).
  local tag = (e.boss and "BOSS") or (e.elite and "ELITE") or nil
  if tag then
    slot.bossTag.label:SetText(tag)
    slot.bossTag:SetWidth(tag == "ELITE" and 44 or 38)
    if e.boss then slot.bossTag.bg:SetColorTexture(0.45, 0.05, 0.03, 0.92)
    else slot.bossTag.bg:SetColorTexture(0.4, 0.25, 0.04, 0.92) end
  end
  slot.bossTag:SetShown(tag ~= nil and not e.dead)
  ns.OrbArt.Apply(slot.attr, e.attr)
  slot.hp:Set(e.hp, e.maxHp, false)
  slot.hp.label:SetShown(not e.dead)
  slot.badge.text:SetText(fmtInt(e.cd or 0))
  if (e.cd or 0) <= 1 then slot.badge.text:SetTextColor(1, 0.3, 0.2) else slot.badge.text:SetTextColor(1, 0.92, 0.7) end
  slot.badge:SetShown(not e.dead and not e.waiting) -- #85: a waiting enemy does not count down
  refreshIntent(i)
  slot.chips:Set(e.dead and {} or statusEntries(e))
  paintPlates(i)
  BU.paintEnrageMark(slot, e)
  -- An enemy that is out of reach shows no target marks: attacks go elsewhere until it is back.
  local target = S.vm.target
  local isTarget = (target == i) and not e.dead and not phased(e)
  slot.targetMark:SetShown(isTarget)
  slot.targetRing:SetShown(isTarget)
  for _, t in ipairs(slot.targetFrame) do t:SetShown(isTarget) end
  if slot.deadShown ~= (e.dead and true or false) then
    slot.deadShown = e.dead and true or false
    slot.model:SetDead(slot.deadShown, false)
  end
  BU.paintGhost(slot, e)
  slot:SetAlpha(e.dead and 0.35 or 1)
end

-- Lethal warnings depend on the team's HP too (intent only: HP bar animations keep playing).
local function refreshIntents()
  local vm = S.vm
  if not vm then return end
  for i = 1, #vm.enemies do refreshIntent(i) end
end

local function layoutEnemies(animateIn)
  local vm = S.vm
  local n = vm and #vm.enemies or 0
  local xs, w = slotLayout(n)
  for i = 1, 3 do
    local slot = S.slots[i]
    if slot.fadeTween then slot.fadeTween.dead = true; slot.fadeTween = nil end
    if slot.inTween then slot.inTween.dead = true; slot.inTween = nil end
    if i <= n then
      slot:SetWidth(w)
      slot.cx = xs[i]
      slot:ClearAllPoints()
      slot:SetPoint("TOP", S.stage, "TOPLEFT", xs[i], 0)
      slot.model.frame:SetWidth(w)
      slot.targetFrame.top:SetWidth(w)
      slot.targetFrame.bottom:SetWidth(w)
      -- The chips' rule (HP bar's left edge to the slot's right, 3 px in), less the icon's 18 px.
      slot.intentText:SetWidth(floor((w + 120) / 2) - 3 - 18)
      slot.chips:SetWidth(floor((w + 120) / 2) - 3) -- from the HP bar's left edge to the slot's right
      slot.shieldPlate:SetWidth(min(w - 6, 132))
      slot.absorbPlate:SetWidth(min(w - 6, 132))
      slot.phasePlate:SetWidth(min(w - 6, 132))
      slot.phasePlate:ClearAllPoints()
      slot.phasePlate:SetPoint("BOTTOM", slot.hp, "TOP", 0, 2)
      local e = vm.enemies[i]
      local d = enemyDef(e.key)
      -- #76: an enemy in a snake form wears its form's display (Battle/Naralex.lua).
      local modelKey = BU.enemyModelKey and BU.enemyModelKey(e) or e.key
      if slot.modelKey ~= modelKey or animateIn then
        slot.modelKey = modelKey
        slot.deadShown = false
        slot.ghostShown = nil
        slot.model:SetCreature(BU.enemyAsset and BU.enemyAsset(e) or (d and d.asset) or e.key, d and d.icon)
      end
      refreshEnemy(i)
      if animateIn then
        slot:SetAlpha(0)
        local k = animK()
        local target = e.dead and 0.35 or 1
        slot.inTween = S.tw:Add(0.3 * k, function(p)
          slot:SetAlpha(target * p)
          slot:SetPoint("TOP", S.stage, "TOPLEFT", xs[i] + (1 - outQuad(p)) * 60, 0)
        end, nil, (i - 1) * 0.06 * k, true)
      end
    else
      slot:Hide()
      slot.cx = nil
    end
  end
end

-- The Heroic tag in the header: what the modifier does, and what Heroic changes besides.
function Battle._modifierTooltip(owner)
  local mod = S.vm and S.vm.heroic
  if not mod then return end
  local lines = {}
  if mod.text ~= "" then lines[#lines + 1] = { mod.text, "goldBright" } end
  local D = ns.UI and ns.UI.Data
  local h = D and D.heroic and D.heroic(S.vm.dungeon) or nil
  if h then
    if h.summary ~= "" then lines[#lines + 1] = h.summary end
    if h.contractGain > 1 then
      lines[#lines + 1] = { "A win adds " .. fmtInt(h.contractGain) .. " contract progress.", "gold" }
    end
  end
  tooltipShow(owner, "Heroic: " .. mod.name, lines)
end

-- "Weak to Frost, resists Fire" from the attribute chart (ns.Orbs.mult).
local function matchupLine(defAttr)
  local Orbs = ns.Orbs
  if not (Orbs and Orbs.mult and defAttr) then return nil end
  local weak, strong = {}, {}
  for _, a in ipairs(Orbs.attackers or Orbs.list or {}) do
    local m = Orbs.mult(a, defAttr)
    local name = Orbs.info and Orbs.info[a] and Orbs.info[a].name or a
    if m > 1 then weak[#weak + 1] = name elseif m < 1 then strong[#strong + 1] = name end
  end
  local parts = {}
  if #weak > 0 then parts[#parts + 1] = "Weak to " .. table.concat(weak, ", ") end
  if #strong > 0 then parts[#parts + 1] = "resists " .. table.concat(strong, ", ") end
  if #parts == 0 then return nil end
  local line = table.concat(parts, "; ")
  return line:sub(1, 1):upper() .. line:sub(2)
end

function Battle._enemyTooltip(owner, i)
  local s = S
  if s.view:IsDragging() then return end
  local e = s.vm and s.vm.enemies[i]
  if not e then return end
  local lines = {}
  local info = ns.Orbs and ns.Orbs.info[e.attr]
  lines[#lines + 1] = (info and info.name or e.attr or "") .. "  HP " .. fmtInt(e.hp) .. " / " .. fmtInt(e.maxHp)
  local mu = matchupLine(e.attr)
  if mu then lines[#lines + 1] = { mu, "gold" } end
  local D = ns.Describe
  if D and e.intent and not e.dead then
    local cd = floor(e.cd or 0)
    lines[#lines + 1] = { "In " .. fmtInt(cd) .. (cd == 1 and " turn: " or " turns: ") .. D.intent(e.intent, ns.db and ns.db.run), "gold" }
    if s.slots[i] and s.slots[i].lethal then
      lines[#lines + 1] = { "This attack can defeat your team. Heal, shield or kill it first.", "bad" }
    end
  end
  if D then
    for _, l in ipairs(D.enemyStatus(e)) do lines[#lines + 1] = l end
    for _, l in ipairs(BU.enemyNotes(e)) do lines[#lines + 1] = l end
    local drop = D.dropChance(e, ns.db and ns.db.run)
    if drop then lines[#lines + 1] = { drop, "good" } end
  end
  lines[#lines + 1] = { BU.targetLine(e, s.vm.target == i), "dim" }
  tooltipShow(owner, e.name or e.key, lines)
end


BU.buildHeader = buildHeader
BU.buildStage = buildStage
BU.refreshHeader = refreshHeader
BU.paintComboCount = paintComboCount
BU.anyComboShield = anyComboShield
BU.liveCombos = liveCombos
BU.refreshEnemy = refreshEnemy
BU.refreshIntents = refreshIntents
BU.layoutEnemies = layoutEnemies
