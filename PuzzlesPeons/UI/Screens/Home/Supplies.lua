local ADDON, ns = ...
-- Home screen: the supply slots in the header row and the Supplies shop.
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local LINE = HU.LINE
local WELL = HU.WELL
local PICK_LEVEL = HU.PICK_LEVEL
local SUP_W = HU.SUP_W
local SUP_ROW_H = HU.SUP_ROW_H
local SUP_ROW_GAP = HU.SUP_ROW_GAP
local SUP_LIST_H = HU.SUP_LIST_H
local SUP_COL_W = HU.SUP_COL_W
local SUP_SLOT_H = HU.SUP_SLOT_H
local SUP_LIST_Y = HU.SUP_LIST_Y
local SUP_H = HU.SUP_H
local SUP_BUTTON_W = HU.SUP_BUTTON_W
local fmtInt = ns.Util.fmtInt
local fmt = HU.fmt

---------------------------------------------------------------------------------------------------
-- Supplies: the slots in the header row and the shop
---------------------------------------------------------------------------------------------------

-- What a supply slot says about itself: tooltip title and body. `s` is a D.loadoutSlots entry or false.
local function slotTooltip(s, inShop)
  local D = UI.Data
  if not s then
    return "Empty supply slot", {
      "Bring up to " .. fmtInt(D.loadoutMax()) .. " supplies into a dungeon: potions and oils for the hard moments.",
      { D.SUPPLY_HOW, "goldBright" },
      { inShop and "Press Bring on a supply below." or "Click to open Supplies.", "good" } }
  end
  local extra
  if s.stocked then
    extra = { inShop and "Packed for your next run. Click to leave it behind." or "Packed for your next run. Click to change it.", "good" }
  elseif s.onRun then
    extra = { "With you on the run in progress. If you don't use it, it comes back to your bag.", "dim" }
  else
    extra = { "Out of stock: you have none left, so it stays behind. Buy one and it comes along again" ..
      (inShop and ", or click to free the slot." or "."), "bad" }
  end
  return D.supplyTooltip(s, extra)
end

-- Marks the slots whose supply is out of stock only because the run in progress is carrying it.
local function loadoutSlots()
  local D = UI.Data
  local slots = D.loadoutSlots()
  local db = ns.db
  local run = db and db.run
  local carried = {}
  for _, s in ipairs(run and type(run.supplies) == "table" and run.supplies or {}) do
    if type(s) == "table" and s.key and not s.used then carried[s.key] = (carried[s.key] or 0) + 1 end
  end
  for i = 1, #slots do
    local s = slots[i]
    if s and not s.stocked and (carried[s.key] or 0) > 0 then
      carried[s.key] = carried[s.key] - 1
      s.onRun = true
    end
  end
  return slots
end

-- A small square showing one loadout slot (header row).
local function createWell(f, index)
  local w = CreateFrame("Button", nil, f)
  w:SetSize(WELL, WELL)
  w.edge = w:CreateTexture(nil, "BACKGROUND")
  w.edge:SetAllPoints()
  w.bg = w:CreateTexture(nil, "BORDER")
  w.bg:SetPoint("TOPLEFT", 1, -1)
  w.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  w.bg:SetColorTexture(0.04, 0.03, 0.02, 1)
  w.icon = w:CreateTexture(nil, "ARTWORK")
  w.icon:SetPoint("TOPLEFT", 1, -1)
  w.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  w.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  w.plus = W.Text(w, "small", "+", "dim")
  w.plus:SetPoint("CENTER", 0, 0)
  w.hover = w:CreateTexture(nil, "OVERLAY")
  w.hover:SetAllPoints()
  w.hover:SetColorTexture(1, 1, 1, 0.18)
  w.hover:Hide()
  w:SetScript("OnEnter", function(self)
    self.hover:Show()
    W.Tooltip.Show(self, slotTooltip(self.slot, false))
  end)
  w:SetScript("OnLeave", function(self)
    self.hover:Hide()
    W.Tooltip.Hide()
  end)
  w:SetScript("OnHide", function(self) self.hover:Hide() end)
  w:SetScript("OnClick", function()
    W.Sound("click")
    W.Safe(f.OpenSupplies, f)
  end)
  w.index = index
  return w
end

local function updateWell(w, s)
  w.slot = s
  w.icon:SetShown(s and true or false)
  w.plus:SetShown(not s)
  local c = Theme.colors.borderDim
  if s then
    w.icon:SetTexture(s.icon)
    local dimmed = not s.stocked
    if w.icon.SetDesaturated then w.icon:SetDesaturated(dimmed) end
    w.icon:SetAlpha(dimmed and 0.45 or 1)
    c = s.stocked and Theme.colors.borderBright or (s.onRun and Theme.colors.border or Theme.colors.bad)
  end
  w.edge:SetColorTexture(c[1], c[2], c[3], 1)
end

-- One of the shop's "bringing" slots: the icon, the name and what a click does.
local function createShopSlot(parent, f, index)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetHeight(SUP_SLOT_H)
  Theme.ApplyBackdrop(b, "thin", nil, Theme.colors.borderDim)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetPoint("TOPLEFT", 2, -2)
  b.bg:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(28, 28)
  b.icon:SetPoint("LEFT", 6, 0)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.name = W.Text(b, "small", nil, "text")
  b.name:SetPoint("TOPLEFT", 40, -6)
  b.name:SetJustifyH("LEFT")
  if b.name.SetWordWrap then b.name:SetWordWrap(false) end
  b.sub = W.Text(b, "small", nil, "dim")
  b.sub:SetPoint("TOPLEFT", 40, -21)
  b.sub:SetJustifyH("LEFT")
  if b.sub.SetWordWrap then b.sub:SetWordWrap(false) end
  local function paint(self)
    local s = self.slot
    local c = Theme.colors.borderDim
    if s and s.stocked then c = Theme.colors.borderBright elseif s and not s.onRun then c = Theme.colors.bad end
    if self.ppHover and s then c = Theme.colors.white end
    self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
    if s then self.bg:SetColorTexture(0.20, 0.15, 0.08, 0.95) else self.bg:SetColorTexture(0.06, 0.05, 0.04, 0.9) end
  end
  b.Paint = paint
  b:SetScript("OnEnter", function(self)
    self.ppHover = true
    paint(self)
    W.Tooltip.Show(self, slotTooltip(self.slot, true))
  end)
  b:SetScript("OnLeave", function(self)
    self.ppHover = false
    paint(self)
    W.Tooltip.Hide()
  end)
  b:SetScript("OnHide", function(self) self.ppHover = false end)
  b:SetScript("OnClick", function(self)
    if not self.slot then return end
    W.Sound("click")
    W.Safe(f.Unpack, f, index)
  end)
  return b
end

local function updateShopSlot(b, s, narrow)
  b.slot = s
  b.icon:SetShown(s and true or false)
  if s then
    b.icon:SetTexture(s.icon)
    if b.icon.SetDesaturated then b.icon:SetDesaturated(not s.stocked) end
    b.icon:SetAlpha(s.stocked and 1 or 0.45)
    b.name:SetText(narrow and s.shortName or s.name)
    Theme.SetColor(b.name, s.stocked and "text" or "dim")
    if s.stocked then
      b.sub:SetText(narrow and "Click to leave" or "Click to leave it behind")
      Theme.SetColor(b.sub, "dim")
    elseif s.onRun then
      b.sub:SetText(narrow and "On this run" or "On the run in progress")
      Theme.SetColor(b.sub, "dim")
    else
      b.sub:SetText(narrow and "Out of stock" or "Out: click to clear")
      Theme.SetColor(b.sub, "bad")
    end
  else
    b.name:SetText("Empty slot")
    Theme.SetColor(b.name, "dim")
    b.sub:SetText(narrow and "Press Bring" or "Press Bring on a supply")
    Theme.SetColor(b.sub, "dim")
  end
  b.name:ClearAllPoints()
  local left = s and (narrow and 32 or 40) or 10
  b.icon:SetSize(narrow and 22 or 28, narrow and 22 or 28)
  b.name:SetPoint("TOPLEFT", left, -6)
  b.name:SetWidth(b:GetWidth() - left - 4)
  b.sub:ClearAllPoints()
  b.sub:SetPoint("TOPLEFT", left, -21)
  b.sub:SetWidth(b:GetWidth() - left - 4)
  b:Paint()
end

-- One supply in the shop: icon, name, what it does, how many are in the bag, Buy and Bring.
local function createSupplyRow(parent, f)
  local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  row:SetSize(SUP_COL_W, SUP_ROW_H)
  Theme.ApplyBackdrop(row, "thin", nil, Theme.colors.borderDim)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetPoint("TOPLEFT", 2, -2)
  row.bg:SetPoint("BOTTOMRIGHT", -2, 2)
  row.bg:SetColorTexture(0.09, 0.07, 0.05, 0.92)

  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(38, 38)
  row.icon:SetPoint("LEFT", 7, 0)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  -- How many the bag holds, on the icon's corner.
  row.countBg = row:CreateTexture(nil, "OVERLAY")
  row.countBg:SetSize(20, 13)
  row.countBg:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 0, 0)
  row.countBg:SetColorTexture(0, 0, 0, 0.8)
  row.count = W.Text(row, "small", nil, "white")
  row.count:SetPoint("CENTER", row.countBg, "CENTER", 0, 0)

  local textW = SUP_COL_W - 52 - SUP_BUTTON_W - 14
  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("TOPLEFT", 52, -6)
  row.name:SetJustifyH("LEFT")
  row.name:SetWidth(textW)
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end
  row.text = W.TextBlock(row, "small", textW, LINE * 2, "text")
  row.text:SetPoint("TOPLEFT", 52, -22)

  local function blocked(_, reason)
    if reason then f:SupplyNote(reason, "bad") end
  end
  row.buy = W.Button(row, {
    text = "Buy", width = SUP_BUTTON_W, height = 22, font = "small", icon = Theme.Icon("gold"),
    onClick = function() f:Buy(row.supply) end, onBlocked = blocked,
  })
  row.buy:SetPoint("TOPRIGHT", -5, -4)
  row.bring = W.Button(row, {
    text = "Bring", width = SUP_BUTTON_W, height = 22, font = "small",
    onClick = function() f:Pack(row.supply) end, onBlocked = blocked,
  })
  row.bring:SetPoint("BOTTOMRIGHT", -5, 4)

  -- The row itself explains the supply on hover.
  W.Tooltip.Attach(row, function(self)
    if not self.supply then return nil end
    return UI.Data.supplyTooltip(self.supply)
  end)
  return row
end

-- The loadout slot a new supply replaces when both are taken: the first whose supply ran out (one that is
-- only with the run in progress goes last, since it comes back to the bag). nil when every slot is stocked.
local function replaceableSlot()
  local slots = loadoutSlots()
  local fallback
  for i = 1, #slots do
    local slot = slots[i]
    if slot and not slot.stocked then
      if not slot.onRun then return i, slot end
      fallback = fallback or i
    end
  end
  if fallback then return fallback, slots[fallback] end
  return nil
end

local function updateSupplyRow(row, s)
  local D = UI.Data
  row.supply = s
  row.icon:SetTexture(s.icon)
  row.count:SetText("x" .. fmtInt(s.count))
  Theme.SetColor(row.count, s.count > 0 and "white" or "dim")
  row.name:SetText(s.name)
  row.text:SetText(s.text)

  row.buy:SetLabel("Buy " .. fmt(s.cost))
  row.buy:SetTip("Buy " .. s.name, {
    fmt(s.cost) .. " gold for one. It goes into your bag and stays there until you use it in a dungeon.",
    { "You have " .. fmt(D.gold()) .. " gold and " .. fmtInt(s.count) .. " of these.", "dim" } })
  row.buy:SetOn(s.afford, "Not enough gold: it costs " .. fmt(s.cost) .. " and you have " .. fmt(D.gold()) .. ".")

  -- A slot whose supply has run out still holds its place (it fills again when one is bought). Bring takes
  -- an empty slot, or else replaces a slot that ran out. The label says why it is off, no hovering needed.
  local packedCount, cap = #D.loadout(), D.loadoutMax()
  row.bring:SetTip("Bring " .. s.name, {
    "Packs one for your next run. You can bring up to " .. fmtInt(cap) .. " supplies, and the same one twice.",
    { "It takes an empty slot, or replaces one whose supply ran out.", "dim" },
    { D.SUPPLY_HOW, "goldBright" }, { D.SUPPLY_BACK, "dim" } })
  local label = "Bring"
  -- None in the bag: no Bring button at all (a dead button on every row said only "buy first"); Buy moves
  -- to the row's middle. The count on the icon reads "x0".
  local none = s.count <= 0
  row.bring:SetShown(not none)
  row.buy:ClearAllPoints()
  if none then
    row.buy:SetPoint("RIGHT", -5, 0)
  else
    row.buy:SetPoint("TOPRIGHT", -5, -4)
  end
  if s.free <= 0 then
    local why = "You have none in your bag. Buy one first."
    label = "Buy first"
    if s.count > 0 then
      why = "Every one you have is already packed. Buy another to bring two."
      label = "Packed"
    elseif s.packed > 0 then
      why = "It has a slot but you have none left. Buy one and it comes along."
    end
    row.bring:SetOn(false, why)
  elseif packedCount >= cap and not replaceableSlot() then
    label = "Slots full"
    row.bring:SetOn(false, "Your supply slots are taken. Click one above to leave it behind.")
  else
    row.bring:SetOn(true)
  end
  row.bring:SetLabel(label)
  -- Bought but not packed: Bring is the next click.
  row.bring:SetStyle((row.bring:IsOn() and s.packed == 0) and "primary" or "default")
end

local function createSupplies(f)
  local host = (UI.frame and UI.frame.content) or f
  local shade = CreateFrame("Button", nil, host)
  shade:SetAllPoints(host)
  shade:SetFrameLevel(host:GetFrameLevel() + PICK_LEVEL)
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  local sc = Theme.colors.shade
  dim:SetColorTexture(sc[1], sc[2], sc[3], sc[4])

  local box = W.Panel(shade, "leather")
  box:SetSize(SUP_W, SUP_H)
  box:SetPoint("CENTER", 0, 10)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")
  shade.box = box

  shade.title = W.Text(box, "header", "Supplies", "gold")
  shade.title:SetPoint("TOPLEFT", G + 4, -12)
  shade.gold = W.Gold(box, "highlight")
  shade.gold:SetPoint("TOPRIGHT", -G - 4, -13)
  W.Tooltip.Attach(shade.gold, "Gold", "Earned in dungeons and from medals.")

  shade.intro = W.TextBlock(box, "small", SUP_W - 28, LINE * 2, "text")
  shade.intro:SetPoint("TOPLEFT", G + 4, -36)

  shade.bringing = W.Text(box, "normalSmall", "Bringing on your next run", "gold")
  shade.bringing:SetPoint("TOPLEFT", G + 4, -70)
  shade.slots = {}
  for i = 1, 3 do shade.slots[i] = createShopSlot(box, f, i) end

  shade.list = W.ScrollList(box, {
    width = SUP_COL_W + 12, height = SUP_LIST_H, rowHeight = SUP_ROW_H, gap = SUP_ROW_GAP, colWidth = SUP_COL_W,
    create = function(listParent) return createSupplyRow(listParent, f) end,
    update = updateSupplyRow,
  })
  shade.list:SetPoint("TOPLEFT", G, SUP_LIST_Y)

  -- What the last click did, or why it did nothing.
  -- Two lines, never cut: the reason a Bring is refused has to be readable without hovering.
  shade.note = W.TextBlock(box, "small", SUP_W - 96 - G * 3, LINE * 2, "dim")
  shade.note:SetPoint("BOTTOMLEFT", G + 4, G + 4)
  shade.note:SetJustifyV("MIDDLE")

  shade.done = W.Button(box, {
    text = "Done", width = 96, height = 28,
    tooltip = "Done", tooltipBody = "Back to the dungeon list. What you packed goes with your next run.",
    onClick = function() f:CloseSupplies() end,
  })
  shade.done:SetPoint("BOTTOMRIGHT", -G, G + 2)

  shade:SetScript("OnClick", function() f:CloseSupplies() end)
  shade:Hide()
  UI.PushOverlay(function() f:CloseSupplies() end, shade) -- Esc closes it first (MainFrame's overlay stack)
  return shade
end

-- The home screen's supply methods (f:OpenSupplies, f:Buy, f:Pack ...), added by create (Home/Screen.lua).
local function addSupplyMethods(f)
  -------------------------------------------------------------------------------------------- supplies

  function f:SuppliesShown()
    return self.shop ~= nil and self.shop:IsShown()
  end

  function f:SupplyNote(text, colorKey)
    if not self.shop then return end
    self.shop.note:SetText(text or "")
    Theme.SetColor(self.shop.note, colorKey or "dim")
  end

  -- Re-reads the shop from the saved game (after a buy, a pack, or anything else that moved gold).
  function f:RefreshSupplies()
    if not self:SuppliesShown() then return end
    local D = UI.Data
    local shop = self.shop
    shop.gold:SetAmount(D.gold())
    local slots = loadoutSlots()
    local cap, gap = D.loadoutMax(), 6
    local width = math.floor((SUP_COL_W - (cap - 1) * gap) / cap)
    for i, slot in ipairs(shop.slots) do
      slot:SetShown(i <= cap)
      if i <= cap then
        slot:ClearAllPoints()
        slot:SetPoint("TOPLEFT", G + (i - 1) * (width + gap), -86)
        slot:SetWidth(width)
        updateShopSlot(slot, slots[i] or false, cap > 2)
      end
    end
    shop.list:SetItems(D.supplies())
  end

  function f:OpenSupplies()
    local D = UI.Data
    if not D.suppliesOn() then return end
    self:ClosePicker()
    if not self.shop then self.shop = createSupplies(self) end
    local shop = self.shop
    shop.intro:SetText("Bring up to " .. fmtInt(D.loadoutMax()) .. " into a dungeon and use one on the battle screen. " ..
      "It costs no turn, and what you don't use comes back.")
    W.Tooltip.Hide()
    shop:Show()
    self:CoverTeamText()
    if D.run() then
      self:SupplyNote("Run in progress: what you pack is for the next run.", "dim")
    else
      self:SupplyNote("Point at a supply to see what it does.", "dim")
    end
    self:RefreshSupplies()
  end

  function f:CloseSupplies()
    if self:SuppliesShown() then
      W.Tooltip.Hide()
      self.shop:Hide()
    end
    self:CoverTeamText()
  end

  -- The shop ends level with the team panel's skill lines, and through the dimmer those lines read as cut
  -- by its bottom edge: they step aside while it is open.
  function f:CoverTeamText()
    local a = (self:SuppliesShown() or (self.HelpersShown and self:HelpersShown())) and 0 or 1
    self.team.leader:SetAlpha(a)
    self.team.helper:SetAlpha(a)
  end

  -- Buy one. The gold, the goal line and the Team badge can all change with it.
  function f:Buy(s)
    local D = UI.Data
    if not s then return end
    local ok, reason = D.buySupply(s.key)
    if ok then
      W.Sound("coin")
      self:Refresh()
      local free = #D.loadout() < D.loadoutMax()
      local packed = false
      for _, key in ipairs(D.loadout()) do
        if key == s.key then packed = true end
      end
      if packed then
        self:SupplyNote("Bought " .. s.name .. ". It is packed for your next run.", "good")
      elseif free then
        self:SupplyNote("Bought " .. s.name .. ". Press Bring to take it along.", "good")
      else
        self:SupplyNote("Bought " .. s.name .. ". It waits in your bag.", "good")
      end
    else
      W.Sound("error")
      self:SupplyNote(reason, "bad")
      self:Refresh()
    end
  end

  -- Bring one more of a supply on the next run. With a slot free it goes there; with both taken it replaces
  -- the first slot whose supply ran out. A stocked slot is never replaced: that is a click on the slot.
  function f:Pack(s)
    local D = UI.Data
    if not s then return end
    local slots = loadoutSlots()
    local keys, replaced = {}, nil
    for i = 1, #slots do
      if slots[i] then keys[#keys + 1] = slots[i].key end
    end
    if #keys >= D.loadoutMax() then
      local index, gone = replaceableSlot()
      if not index then
        self:SupplyNote("Your supply slots are taken. Click one above to leave it behind.", "bad")
        W.Sound("error")
        return
      end
      -- `keys` is dense, so find the entry by walking the slots in order.
      local at = 0
      for i = 1, index do
        if slots[i] then at = at + 1 end
      end
      keys[at] = s.key
      replaced = gone
    else
      keys[#keys + 1] = s.key
    end
    local ok, reason = D.setLoadout(keys)
    if ok then
      self:Refresh()
      if replaced then
        self:SupplyNote(s.name .. " replaces " .. replaced.name .. ", which ran out.", "good")
      else
        self:SupplyNote(s.name .. " is packed for your next run.", "good")
      end
    else
      W.Sound("error")
      self:SupplyNote(reason, "bad")
      self:Refresh()
    end
  end

  -- Leave the supply in loadout slot `index` behind (it stays in the bag).
  function f:Unpack(index)
    local D = UI.Data
    local slots = D.loadoutSlots()
    local gone = slots[index]
    if not gone then return end
    local keys = {}
    for i, slot in ipairs(slots) do
      if i ~= index and slot then keys[#keys + 1] = slot.key end
    end
    local ok, reason = D.setLoadout(keys)
    if ok then
      self:Refresh()
      self:SupplyNote(gone.name .. " stays behind. It is still in your bag.", "dim")
    else
      W.Sound("error")
      self:SupplyNote(reason, "bad")
      self:Refresh()
    end
  end
end

HU.loadoutSlots = loadoutSlots
HU.createWell = createWell
HU.updateWell = updateWell
HU.addSupplyMethods = addSupplyMethods
