local ADDON, ns = ...
-- Home screen: the recruitment contract panel and its picker.
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local LINE = HU.LINE
local INNER = HU.INNER
local PICK_H = HU.PICK_H
local PICK_W = HU.PICK_W
local PICK_ROW_H = HU.PICK_ROW_H
local PICK_ROW_GAP = HU.PICK_ROW_GAP
local PICK_LIST_H = HU.PICK_LIST_H
local PICK_COL_W = HU.PICK_COL_W
local PICK_LEVEL = HU.PICK_LEVEL
local fmtInt = ns.Util.fmtInt

---------------------------------------------------------------------------------------------------
-- Recruitment contract: the panel
---------------------------------------------------------------------------------------------------

-- What contracts are, for the panel's tooltip. state: "locked" | "none" | "active".
local function contractTip(state)
  local D = UI.Data
  local need, needBoss = D.contractNeeds()
  local lines = {
    "Pick one creature as your contract target. Every dungeon you clear adds 1 progress, and so does every new medal.",
    "At " .. fmtInt(need) .. " (" .. fmtInt(needBoss) .. " for a 3-star creature) it joins you. If you already own it, " ..
      "its skill level goes up instead.",
    { "Random drops still happen as a bonus.", "dim" },
  }
  if state == "locked" then
    lines[#lines + 1] = { "Unlocks when you clear " .. D.contractUnlockName() .. " for the first time.", "bad" }
  elseif state == "active" then
    lines[#lines + 1] = { "Changing the target loses the progress made on this one.", "dim" }
  else
    lines[#lines + 1] = { "You have no contract, so your victories add no progress.", "goldBright" }
  end
  return lines
end

-- #109: the contract is one line, the header strip on top of the team panel (Screen.lua stacks it there). It was a
-- 58 px panel with a full-size primary button; the line is the same facts at half the height, and a click anywhere on
-- it opens the picker. No contract: the scroll, what a contract does and "Choose a contract" (QA clicks that label).
-- A contract: the target's tile, its name, the progress bar and "Change".
local STRIP_H = 32
local TILE = 22
local CHOOSE_W, CHANGE_W, BUTTON_H = 124, 64, 26
local BAR_W, BAR_H = 88, 14
HU.CONTRACT_STRIP_H = STRIP_H

local function createContract(f)
  local c = W.Panel(f, "leather")
  c:SetSize(INNER, STRIP_H)
  W.TintPanel(c, "leatherDark")

  -- The whole strip takes the click; the tile and the buttons sit above it and keep their own.
  c.hit = CreateFrame("Button", nil, c)
  c.hit:SetAllPoints(c)
  c.hit:SetFrameLevel(c:GetFrameLevel() + 1)
  c.hit:SetScript("OnEnter", function(self)
    local bc = Theme.colors.borderBright
    c:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
    W.Tooltip.Show(self, "Recruitment contracts", contractTip(c.state))
  end)
  c.hit:SetScript("OnLeave", function()
    local bc = Theme.colors.border
    c:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
    W.Tooltip.Hide()
  end)
  c.hit:SetScript("OnClick", function()
    W.Sound("click")
    W.Safe(f.OpenPicker, f)
  end)
  local above = c:GetFrameLevel() + 3

  -- No contract: the scroll icon, one line and the button.
  c.wellIcon = c:CreateTexture(nil, "ARTWORK")
  c.wellIcon:SetSize(TILE, TILE)
  c.wellIcon:SetPoint("LEFT", G - 1, 0)
  c.wellIcon:SetTexture(Theme.Icon("contract"))
  c.wellIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  c.sub = W.Text(c, "small", nil, "text")
  c.sub:SetPoint("LEFT", G - 1 + TILE + 7, 0)
  c.sub:SetJustifyH("LEFT")
  c.sub:SetWidth(INNER - (G - 1 + TILE + 7) - CHOOSE_W - G - 6)
  if c.sub.SetWordWrap then c.sub:SetWordWrap(false) end

  c.choose = W.Button(c, {
    text = "Choose a contract", width = CHOOSE_W, height = BUTTON_H, font = "small",
    tooltip = "Choose a contract",
    tooltipBody = "Pick the creature you want. It joins you after a few victories in any dungeon.",
    onClick = function() f:OpenPicker() end,
  })
  c.choose:SetPoint("RIGHT", -G + 3, 0)
  c.choose:SetFrameLevel(above)

  -- A contract in progress: the target's tile, its name, the bar and Change.
  c.card = W.CreatureCard(c, TILE, { compact = true, onClick = function() f:OpenPicker() end })
  c.card:SetPoint("LEFT", G - 1, 0)
  c.card:SetFrameLevel(above)

  c.change = W.Button(c, {
    text = "Change", width = CHANGE_W, height = BUTTON_H, font = "small",
    tooltip = "Change contract",
    tooltipBody = { "Pick another creature.", { "The progress made on this one is lost.", "bad" } },
    onClick = function() f:OpenPicker() end,
  })
  c.change:SetPoint("RIGHT", -G + 3, 0)
  c.change:SetFrameLevel(above)

  c.bar = W.ProgressBar(c, BAR_W, BAR_H, "contract")
  c.bar:SetPoint("RIGHT", c.change, "LEFT", -8, 0)
  c.bar:SetFrameLevel(above)

  c.title = W.Text(c, "highlight", nil, "gold")
  c.title:SetPoint("LEFT", G - 1 + TILE + 7, 0)
  c.title:SetJustifyH("LEFT")
  c.title:SetWidth(INNER - (G - 1 + TILE + 7) - CHANGE_W - BAR_W - 8 - G - 8)
  if c.title.SetWordWrap then c.title:SetWordWrap(false) end

  return c
end

-- Shows the strip's state and returns its height (0 when it hides: a core without contracts, or contracts still
-- locked; #81: a new player's Home has no locked line for the twenty minutes before Westfall).
local function updateContract(f)
  local D = UI.Data
  local c = f.contract
  if D.contractsUnlocked() ~= true then
    c.state = nil
    c:Hide()
    return 0
  end
  local cur = D.contract()
  local state = cur and "active" or "none"
  c.state = state
  c:Show()

  c.wellIcon:SetShown(state == "none")
  c.sub:SetShown(state == "none")
  c.choose:SetShown(state == "none")
  c.card:SetShown(state == "active")
  c.bar:SetShown(state == "active")
  c.change:SetShown(state == "active")
  c.title:SetShown(state == "active")

  if state == "none" then
    local need = D.contractNeeds()
    c.sub:SetText(Theme.Paint("gold", "Contract: ") .. "recruit a creature in " .. fmtInt(need) .. " wins.")
    return STRIP_H
  end

  local def = D.def(cur.key)
  local owned = ns.Profile and ns.Profile.lineEntry and ns.db and ns.Profile.lineEntry(ns.db.profile, cur.key) or nil
  -- #54: the owned creature's unlocks, or a preview's (all locked).
  c.card:SetCreature({ key = cur.key, level = owned and owned.level or 1, skill = owned and owned.skill or 0,
    awoken = (owned and owned.key == cur.key) and owned.awoken or 0 })
  c.card.extraTip = "Your contract target: " .. fmtInt(cur.left) .. (cur.left == 1 and " more victory" or " more victories") ..
    " and it joins you. Click to change it."
  -- "Contract: Timber Wolf", or the name alone when a long one would run into the bar.
  local name = Theme.Paint(Theme.rarity[def and def.rarity or 1] or Theme.colors.text, cur.name)
  c.title:SetText(Theme.Paint("gold", "Contract: ") .. name)
  if (c.title:GetStringWidth() or 0) > (c.title:GetWidth() or 0) then c.title:SetText(name) end
  c.bar:SetValue(cur.frac, false)
  c.bar:SetText(cur.text)
  return STRIP_H
end

---------------------------------------------------------------------------------------------------
-- Recruitment contract: the picker
---------------------------------------------------------------------------------------------------

-- "New!", "Owned · Skill 1/2", "Owned · max skill" or "Owned", and a colour key.
local function ownedText(o)
  if not o.owned then return "New!", "good" end
  if o.skillCap <= 0 then return "Owned", "text" end
  local dot = " \194\183 "   -- a middle dot (UTF-8), kept as escapes so the file stays ASCII
  if o.maxed then return "Owned" .. dot .. "max skill", "gold" end
  return "Owned" .. dot .. "Skill " .. fmtInt(o.skill) .. "/" .. fmtInt(o.skillCap), "skill"
end

local function optionTooltip(o)
  local D = UI.Data
  local title, body = D.creatureTooltip({ key = o.key, level = o.level or 1, skill = o.skill, awoken = D.previewAwoken(o.key) })
  body[#body + 1] = " "
  body[#body + 1] = { "Contract: " .. fmtInt(o.need) .. " victories.", "gold" }
  local text, color = D.contractOutcome(o)
  body[#body + 1] = { text, color }
  -- Where it also drops: a creature that drops nowhere is the one a contract is really for.
  if o.drops then
    if #o.drops == 0 then
      body[#body + 1] = { "It drops in no dungeon: a contract is the only way to get it.", "good" }
    else
      body[#body + 1] = { "Also drops in (chance for each one you defeat):", "dim" }
      for _, d in ipairs(o.drops) do
        body[#body + 1] = { "  " .. d.name .. "  " .. D.percent(d.chance), "text" }
      end
    end
  end
  if o.current then
    body[#body + 1] = { "This is your current contract.", "goldBright" }
  else
    body[#body + 1] = { "Click to make it your contract.", "good" }
  end
  return title, body
end

local function paintOption(row)
  local o = row.option
  local current = o and o.current
  local c = current and Theme.colors.borderBright or (row.ppHover and Theme.colors.border or Theme.colors.borderDim)
  row:SetBackdropBorderColor(c[1], c[2], c[3], 1)
  if current then
    row.bg:SetColorTexture(0.30, 0.21, 0.06, 0.95)
  elseif row.ppHover then
    row.bg:SetColorTexture(0.22, 0.17, 0.11, 0.95)
  else
    row.bg:SetColorTexture(0.09, 0.07, 0.05, 0.92)
  end
end

local function createOption(parent, f)
  local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
  row:SetSize(PICK_COL_W, PICK_ROW_H)
  Theme.ApplyBackdrop(row, "thin", nil, Theme.colors.borderDim)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetPoint("TOPLEFT", 2, -2)
  row.bg:SetPoint("BOTTOMRIGHT", -2, 2)

  -- The tile shows the icon, the attribute colours (border) and the rarity stars; the row takes the mouse.
  row.card = W.CreatureCard(row, 38, { compact = true })
  row.card:SetPoint("LEFT", 5, 0)
  row.card:EnableMouse(false)

  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("TOPLEFT", 50, -6)
  row.name:SetJustifyH("LEFT")

  row.kind = W.Text(row, "small", nil, "text")
  row.kind:SetPoint("TOPLEFT", 50, -23)
  row.kind:SetJustifyH("LEFT")

  row.status = W.Text(row, "small", nil, "good")
  row.status:SetPoint("TOPRIGHT", -8, -7)
  row.status:SetJustifyH("RIGHT")

  row.need = W.Text(row, "small", nil, "dim")
  row.need:SetPoint("TOPRIGHT", -8, -23)
  row.need:SetJustifyH("RIGHT")

  -- Third line: where the creature also drops ("Also drops in Westfall (15%)" / "Only from a contract").
  row.drops = W.Text(row, "small", nil, "dim")
  row.drops:SetPoint("TOPLEFT", 50, -38)
  row.drops:SetJustifyH("LEFT")
  row.drops:SetWidth(PICK_COL_W - 50 - 8)
  if row.drops.SetWordWrap then row.drops:SetWordWrap(false) end

  row:SetScript("OnEnter", function(self)
    self.ppHover = true
    paintOption(self)
    if self.option then
      local title, body = optionTooltip(self.option)
      W.Tooltip.Show(self, title, body)
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.ppHover = false
    paintOption(self)
    W.Tooltip.Hide()
  end)
  row:SetScript("OnHide", function(self) self.ppHover = false end)
  row:SetScript("OnClick", function(self)
    if not self.option then return end
    W.Sound("click")
    W.Safe(f.PickContract, f, self.option)
  end)
  return row
end

local function updateOption(row, o)
  local D = UI.Data
  local def = D.def(o.key)
  row.option = o
  row.card:SetCreature({ key = o.key, level = o.level or 1, skill = o.skill, awoken = D.previewAwoken(o.key) })
  row.name:SetText(o.name)
  Theme.SetColor(row.name, Theme.rarity[o.rarity] or "text")
  row.kind:SetText(D.attrText(def) .. "   " .. Theme.Paint("dim", D.familyName(def and def.family)))
  local text, color = ownedText(o)
  row.status:SetText(text)
  Theme.SetColor(row.status, color)
  if o.current then
    local cur = D.contract()
    row.need:SetText("Current: " .. (cur and cur.text or ""))
    Theme.SetColor(row.need, "goldBright")
  else
    row.need:SetText(fmtInt(o.need) .. " victories")
    Theme.SetColor(row.need, "dim")
  end
  local dropText, dropColor = D.dropPlacesLine(o.drops)
  row.drops:SetText(dropText or "")
  if dropText then Theme.SetColor(row.drops, dropColor) end
  paintOption(row)
end

local function createPicker(f)
  local host = (UI.frame and UI.frame.content) or f
  local shade = CreateFrame("Button", nil, host)
  shade:SetAllPoints(host)
  shade:SetFrameLevel(host:GetFrameLevel() + PICK_LEVEL)
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  local sc = Theme.colors.shade
  dim:SetColorTexture(sc[1], sc[2], sc[3], sc[4])

  local box = W.Panel(shade, "leather")
  box:SetSize(PICK_W, PICK_H)
  box:SetPoint("CENTER", 0, 0)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")
  shade.box = box

  shade.title = W.Text(box, "header", "Choose a contract", "gold")
  shade.title:SetPoint("TOP", 0, -12)

  -- #103: "New only" lists the creatures not owned yet (and the current target). On by default while any remain; one
  -- click turns it off to pick an owned creature, whose contract raises its skill level instead.
  shade.newOnly = W.Checkbox(box, {
    label = "New only", width = 92,
    tooltip = "New only",
    tooltipBody = { "Shows only the creatures you do not own yet.",
      { "Turn it off to pick one you own: its contract raises its skill level instead.", "dim" } },
    get = function() return shade.filtered == true end,
    set = function(on)
      f.contractNewOnly = on and true or false
      W.Safe(f.FillPicker, f)
    end,
  })
  shade.newOnly:SetPoint("TOPRIGHT", -G, -10)

  shade.intro = W.TextBlock(box, "small", PICK_W - 40, LINE * 2, "text")
  shade.intro:SetPoint("TOP", 0, -34)
  shade.intro:SetJustifyH("CENTER")

  shade.list = W.ScrollList(box, {
    width = PICK_COL_W + 12, height = PICK_LIST_H, rowHeight = PICK_ROW_H, gap = PICK_ROW_GAP, colWidth = PICK_COL_W,
    create = function(listParent) return createOption(listParent, f) end,
    update = updateOption,
  })
  shade.list:SetPoint("TOPLEFT", G, -66)

  -- Count and scroll hint, or why a pick did not work.
  shade.note = W.Text(box, "small", nil, "dim")
  shade.note:SetPoint("BOTTOMLEFT", G + 4, G + 9)
  shade.note:SetJustifyH("LEFT")
  shade.note:SetWidth(PICK_W - 110 - G * 3)
  if shade.note.SetWordWrap then shade.note:SetWordWrap(false) end

  shade.cancel = W.Button(box, {
    text = "Cancel", width = 110, height = 28,
    tooltip = "Cancel", tooltipBody = "Close the list without changing your contract.",
    onClick = function() f:ClosePicker() end,
  })
  shade.cancel:SetPoint("BOTTOMRIGHT", -G, G + 2)

  -- A click on the dimmed area closes the list.
  shade:SetScript("OnClick", function() f:ClosePicker() end)
  shade:Hide()
  UI.PushOverlay(function() f:ClosePicker() end, shade) -- Esc closes it first (MainFrame's overlay stack)
  return shade
end

-- The home screen's contract methods (f:OpenPicker, f:PickContract ...), added by create (Home/Screen.lua).
local function addContractMethods(f)
  -------------------------------------------------------------------------------------------- contracts

  -- #103: the picker's list under the "New only" filter: every option, or the unowned ones and the current target.
  -- f.contractNewOnly is the player's choice for this session (nil: the default, on while any creature is new).
  -- Returns the list, how many are new, and whether the filter is on.
  -- #109 (F15): the full list puts the rows a contract still pays for first. Owned copies below their max skill
  -- lead (the filter was turned off to find one, or every creature is owned and the filter is gone), then the new
  -- creatures, then the rest (max skill, or no skill to raise). Each group keeps the core's order.
  local function byUse(all)
    local groups = { {}, {}, {} }
    for _, o in ipairs(all) do
      local g = (not o.owned) and 2 or ((o.skillCap or 0) > 0 and not o.maxed and 1 or 3)
      local list = groups[g]
      list[#list + 1] = o
    end
    local out = {}
    for _, list in ipairs(groups) do
      for _, o in ipairs(list) do out[#out + 1] = o end
    end
    return out
  end

  local function pickerOptions(all, choice)
    local new = 0
    for _, o in ipairs(all) do if not o.owned then new = new + 1 end end
    if new == 0 or choice == false then return byUse(all), new, false end
    local out = {}
    for _, o in ipairs(all) do
      if not o.owned or o.current then out[#out + 1] = o end
    end
    return out, new, true
  end
  HU.contractPickerOptions = pickerOptions

  -- Fills the open picker's list, its count line and the filter box.
  function f:FillPicker()
    local picker = self.picker
    if not picker then return end
    local all = UI.Data.contractOptions()
    local options, new, filtered = pickerOptions(all, self.contractNewOnly)
    picker.filtered = filtered
    picker.newOnly:SetShown(new > 0)
    picker.newOnly:Refresh()
    if filtered then
      picker.note:SetText(fmtInt(new) .. " new of " .. fmtInt(#all) .. ". Scroll with the mouse wheel.")
    else
      picker.note:SetText(fmtInt(#all) .. " creatures. Scroll with the mouse wheel.")
    end
    Theme.SetColor(picker.note, "dim")
    picker.list:SetItems(options)
    return options
  end

  function f:OpenPicker()
    local D = UI.Data
    if D.contractsUnlocked() ~= true then return end
    self:CloseSupplies()
    if not self.picker then self.picker = createPicker(self) end
    local picker = self.picker
    local need, needBoss = D.contractNeeds()
    picker.intro:SetText("Every victory adds 1 progress, and every new medal 1 more. The creature joins you at " ..
      fmtInt(need) .. " (" .. fmtInt(needBoss) .. " for a 3-star creature).")
    W.Tooltip.Hide()
    picker:Show()
    local options = self:FillPicker()
    -- Open on the current target, a couple of rows down so its neighbours show.
    local at = 0
    for i = 1, #options do
      if options[i].current then at = i - 3 end
    end
    picker.list:ScrollTo(at)
  end

  function f:ClosePicker()
    if self.picker and self.picker:IsShown() then
      W.Tooltip.Hide()
      self.picker:Hide()
    end
  end

  function f:PickerShown()
    return self.picker ~= nil and self.picker:IsShown()
  end

  -- A click on a creature in the picker. Switching away from a contract that has progress asks first.
  function f:PickContract(option)
    local D = UI.Data
    local cur = D.contract()
    if cur and cur.key == option.key then
      self:ClosePicker()
      self.message:Say(option.name .. " is already your contract.", "gold")
      return
    end
    local function apply()
      local ok, reason = D.setContract(option.key)
      if ok then
        self:ClosePicker()
        W.Sound("reward")
        self:Refresh()
        self.message:Say("Contract set: " .. option.name .. " joins after " .. fmtInt(option.need) .. " victories.", "good")
      else
        W.Sound("error")
        if self:PickerShown() then
          self.picker.note:SetText(reason or D.reason(nil))
          Theme.SetColor(self.picker.note, "bad")
        else
          self.message:Say(reason or D.reason(nil))
        end
        self:Refresh()
      end
    end
    if cur and cur.progress > 0 then
      W.Confirm({
        title = "Change contract?",
        text = "Your progress on " .. cur.name .. " (" .. cur.text .. ") will be lost. " ..
          option.name .. " starts at 0.",
        acceptText = "Change", cancelText = "Keep it", danger = true,
        onAccept = apply,
      })
    else
      apply()
    end
  end
end

HU.createContract = createContract
HU.updateContract = updateContract
HU.addContractMethods = addContractMethods
