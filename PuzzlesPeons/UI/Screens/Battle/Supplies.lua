local ADDON, ns = ...
-- Battle screen: the supply buttons at the ends of the team HP bar (Revision 3).
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local floor = math.floor
local min = math.min
local CW = BU.CW
local HP_Y = BU.HP_Y
local SUP = BU.SUP
local S
BU.onState(function(s) S = s end)
local play = BU.play
local tooltipShow = BU.tooltipShow
local tooltipHide = BU.tooltipHide
local solid = BU.solid

-- Supplies flank the team HP bar. The third slot sits next to the first.
local function buildSupplies(s)
  s.supplyBtns = {}
  for idx = 1, 3 do
    local b = CreateFrame("Button", nil, s.inner)
    b:SetSize(SUP, SUP)
    if idx ~= 2 then
      b:SetPoint("TOPLEFT", s.inner, "TOPLEFT", 6 + (idx == 3 and SUP + 4 or 0), -(HP_Y - 2))
    else
      b:SetPoint("TOPRIGHT", s.inner, "TOPLEFT", CW - 6, -(HP_Y - 2))
    end
    b:RegisterForClicks("LeftButtonUp")
    b.edge = solid(b, "BACKGROUND", 0.85, 0.66, 0.28, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.shade = solid(b, "OVERLAY", 0, 0, 0, 0.5)
    b.shade:SetPoint("TOPLEFT", 1, -1)
    b.shade:SetPoint("BOTTOMRIGHT", -1, 1)
    b.shade:Hide()
    -- #111: how many of this supply the run still has, as a bag slot's stack number (bottom right, not a ring:
    -- rings on this screen are cooldowns and enemy turns).
    b.count = b:CreateFontString(nil, "OVERLAY", ns.Theme.fonts.number)
    b.count:SetPoint("BOTTOMRIGHT", 0, 1)
    b.count:SetJustifyH("RIGHT")
    b.index = idx
    b:SetScript("OnClick", function() Battle._onSupplyClick(idx) end)
    b:SetScript("OnEnter", function(self) Battle._supplyTooltip(self, idx) end)
    b:SetScript("OnLeave", tooltipHide)
    b:Hide()
    s.supplyBtns[idx] = b
  end
end

-- The supply buttons from vm.supplies (nil when the core has no supplies): the HP bar is inset while
-- the run carries any, so the buttons never crowd the team strip or the bar's label.
local function refreshSupplies()
  local s = S
  local list = s.vm and s.vm.supplies
  local n = list and min(#s.supplyBtns, #list) or 0
  local barW = CW - 12
  if n > 0 then barW = CW - 12 - 2 * (SUP + 4) end
  if n > 2 then barW = barW - 2 * (SUP + 4) end
  s.hp:SetBarWidth(barW)
  s.hp:ClearAllPoints()
  s.hp:SetPoint("TOPLEFT", s.inner, "TOPLEFT", floor((CW - barW) / 2), -HP_Y)
  local side = floor((barW - 96) / 2)
  s.debuffChips:SetWidth(side)
  s.buffChips:SetWidth(side)
  s.view:SetTimerWidth(barW)
  -- Unused supplies of each kind: two Minor Healing Potions both read 2, then 1 once one is drunk.
  local left = {}
  for i = 1, n do
    local entry = list[i]
    if not entry.used then left[entry.key] = (left[entry.key] or 0) + 1 end
  end
  for idx, b in ipairs(s.supplyBtns) do
    local entry = list and list[idx]
    if entry then
      local def = ns.Supplies and ns.Supplies[entry.key]
      local usable = def and not entry.used
      b.icon:SetTexture(def and def.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      b.icon:SetDesaturated(not usable)
      b.shade:SetShown(not usable)
      if usable then b.edge:SetColorTexture(0.85, 0.66, 0.28, 1) else b.edge:SetColorTexture(0.35, 0.33, 0.3, 1) end
      b.usable = usable and true or false
      -- A used slot shows no number: its own use is gone, and any twin keeps the count.
      b.count:SetText(usable and string.format("%d", left[entry.key] or 0) or "")
      b:Show()
    else
      b.usable = false
      b.count:SetText("")
      b:Hide()
    end
  end
end

-- One click uses a supply (no confirm, like an active) while the board is idle.
function Battle._onSupplyClick(idx)
  local s = S
  if s.busy or s.view:IsDragging() or not s.vm then return end
  local entry = s.vm.supplies and s.vm.supplies[idx]
  if not entry or entry.used or not (ns.Game and ns.Game.useSupply and ns.Supplies and ns.Supplies[entry.key]) then
    play("click")
    return
  end
  tooltipHide()
  local data = ns.UI and ns.UI.Data
  local ok, events = ns.Game.useSupply(ns.db, idx, data and data.clock and data.clock() or nil)
  if not ok or type(events) ~= "table" then
    play("click")
    Battle._sync(false)
    return
  end
  Battle._present(events)
end

------------------------------------------------------------------------ tooltips

-- "Heal 30% of max HP." from Describe.supply ("Name: effect.") when the core has it, else the data's desc.
local function supplyText(key, def)
  local D = ns.Describe
  if D and D.supply then
    local ok, v = pcall(D.supply, key)
    if ok and type(v) == "string" and v ~= "" then
      local name = def and def.name
      if name and v:sub(1, #name + 2) == name .. ": " then v = v:sub(#name + 3) end
      return v
    end
  end
  return def and def.desc
end

function Battle._supplyTooltip(owner, idx)
  local s = S
  if s.view:IsDragging() then return end
  local entry = s.vm and s.vm.supplies and s.vm.supplies[idx]
  if not entry then return end
  local def = ns.Supplies and ns.Supplies[entry.key]
  local lines = {}
  local desc = supplyText(entry.key, def)
  if desc then lines[#lines + 1] = { desc, "gold" } end
  if not def then
    lines[#lines + 1] = { "This supply is from a newer version and can't be used here.", "bad" }
  elseif entry.used then
    lines[#lines + 1] = { "Used this run.", "dim" }
  else
    lines[#lines + 1] = { "Click to use it now. It doesn't use up your move.", "good" }
    lines[#lines + 1] = { "Unused supplies go back to your bag after the run.", "dim" }
  end
  tooltipShow(owner, def and def.name or tostring(entry.key), lines)
end


BU.buildSupplies = buildSupplies
BU.refreshSupplies = refreshSupplies
