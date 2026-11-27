local ADDON, ns = ...
-- Home screen: the recruitment contract panel and its picker.
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local LINE = HU.LINE
local INNER = HU.INNER
local CONTRACT_H = HU.CONTRACT_H
local CONTRACT_LOCKED_H = HU.CONTRACT_LOCKED_H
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

local function createContract(f)
  local c = W.Panel(f, "leather")
  c:SetSize(INNER, CONTRACT_H)
  W.Tooltip.Attach(c, function(self)
    return "Recruitment contracts", contractTip(self.state)
  end)

  -- Locked: one dim line.
  c.lockIcon = c:CreateTexture(nil, "ARTWORK")
  c.lockIcon:SetSize(16, 16)
  c.lockIcon:SetPoint("LEFT", G + 2, 0)
  c.lockIcon:SetTexture(Theme.Icon("contract"))
  c.lockIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  if c.lockIcon.SetDesaturated then c.lockIcon:SetDesaturated(true) end
  c.lockIcon:SetAlpha(0.7)
  c.lockText = W.Text(c, "small", nil, "dim")
  c.lockText:SetPoint("LEFT", c.lockIcon, "RIGHT", 6, 0)

  -- No contract: the scroll, two lines of text and the button.
  c.well = W.Panel(c, "inset")
  c.well:SetSize(42, 42)
  c.well:SetPoint("TOPLEFT", G, -G)
  c.wellIcon = c.well:CreateTexture(nil, "ARTWORK")
  c.wellIcon:SetPoint("TOPLEFT", 3, -3)
  c.wellIcon:SetPoint("BOTTOMRIGHT", -3, 3)
  c.wellIcon:SetTexture(Theme.Icon("contract"))
  c.wellIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  c.title = W.Text(c, "normal", nil, "gold")
  c.title:SetPoint("TOPLEFT", 58, -9)
  c.title:SetJustifyH("LEFT")

  c.sub = W.TextBlock(c, "small", INNER - 58 - 148 - 18, LINE * 2, "text")
  c.sub:SetPoint("TOPLEFT", 58, -25)

  c.choose = W.Button(c, {
    text = "Choose a contract", width = 148, height = 34, style = "primary",
    tooltip = "Choose a contract",
    tooltipBody = "Pick the creature you want. It joins you after a few victories in any dungeon.",
    onClick = function() f:OpenPicker() end,
  })
  c.choose:SetPoint("RIGHT", -G - 2, 0)

  -- A contract in progress: the target, a progress bar and Change.
  c.card = W.CreatureCard(c, 42, { compact = true, onClick = function() f:OpenPicker() end })
  c.card:SetPoint("TOPLEFT", G, -G)

  c.bar = W.ProgressBar(c, INNER - 58 - 76 - 20, 16, "contract")
  c.bar:SetPoint("TOPLEFT", 58, -30)

  c.change = W.Button(c, {
    text = "Change", width = 76, height = 26, font = "small",
    tooltip = "Change contract",
    tooltipBody = { "Pick another creature.", { "The progress made on this one is lost.", "bad" } },
    onClick = function() f:OpenPicker() end,
  })
  c.change:SetPoint("RIGHT", -G - 2, 0)

  return c
end

-- Shows one of the panel's three states and returns its height (0 when this core has no contracts).
local function updateContract(f)
  local D = UI.Data
  local c = f.contract
  local unlocked = D.contractsUnlocked()
  if unlocked == nil then
    c:Hide()
    return 0
  end
  -- #81: no locked line on a new player's Home for the twenty minutes before Westfall: the panel arrives when it opens.
  if not unlocked then
    c:Hide()
    return 0
  end
  local cur = unlocked and D.contract() or nil
  local state = (not unlocked) and "locked" or (cur and "active" or "none")
  c.state = state
  c:Show()

  c.lockIcon:SetShown(state == "locked")
  c.lockText:SetShown(state == "locked")
  c.well:SetShown(state == "none")
  c.sub:SetShown(state == "none")
  c.choose:SetShown(state == "none")
  c.card:SetShown(state == "active")
  c.bar:SetShown(state == "active")
  c.change:SetShown(state == "active")
  c.title:SetShown(state ~= "locked")
  W.TintPanel(c, state == "locked" and "leatherDark" or "leather")

  if state == "locked" then
    c.lockText:SetText("Recruitment contracts: clear " .. D.contractUnlockName() .. " to unlock")
    c:SetHeight(CONTRACT_LOCKED_H)
    return CONTRACT_LOCKED_H
  end

  c:SetHeight(CONTRACT_H)
  if state == "none" then
    local need = D.contractNeeds()
    c.title:SetText("Recruitment contract")
    c.sub:SetText("Pick any creature. It joins you after " .. fmtInt(need) .. " victories.")
    return CONTRACT_H
  end

  local def = D.def(cur.key)
  local owned = ns.Profile and ns.Profile.lineEntry and ns.db and ns.Profile.lineEntry(ns.db.profile, cur.key) or nil
  -- #54: the owned creature's unlocks, or a preview's (all locked).
  c.card:SetCreature({ key = cur.key, level = owned and owned.level or 1, skill = owned and owned.skill or 0,
    awoken = (owned and owned.key == cur.key) and owned.awoken or 0 })
  c.card.extraTip = "Your contract target: " .. fmtInt(cur.left) .. (cur.left == 1 and " more victory" or " more victories") ..
    " and it joins you. Click to change it."
  c.title:SetText(Theme.Paint("gold", "Contract: ") ..
    Theme.Paint(Theme.rarity[def and def.rarity or 1] or Theme.colors.text, cur.name))
  c.bar:SetValue(cur.frac, false)
  c.bar:SetText(cur.text)
  return CONTRACT_H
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
  return shade
end

-- The home screen's contract methods (f:OpenPicker, f:PickContract ...), added by create (Home/Screen.lua).
local function addContractMethods(f)
  -------------------------------------------------------------------------------------------- contracts

  -- #103: the picker's list under the "New only" filter: every option, or the unowned ones and the current target.
  -- f.contractNewOnly is the player's choice for this session (nil: the default, on while any creature is new).
  -- Returns the list, how many are new, and whether the filter is on.
  local function pickerOptions(all, choice)
    local new = 0
    for _, o in ipairs(all) do if not o.owned then new = new + 1 end end
    if new == 0 or choice == false then return all, new, false end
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
