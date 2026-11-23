local ADDON, ns = ...
-- Home: the Guild helpers panel (#39), a modal over the content area like the Supplies shop. It lists the
-- helpers guildmates shared (ns.UI.Data.helperList), lets the player borrow one for the next run or go back
-- to their own slot 5, shows which creature they share themselves (with "Share next" cycling through the
-- team), and asks the guild again. Opened from the slot-5 card in the team panel once helpers have arrived.
-- Every change goes through ns.UI.Data (which talks to ns.HelperNet and ns.Game); this file only re-reads.
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local LINE = HU.LINE
local PICK_LEVEL = HU.PICK_LEVEL
local fmtInt = ns.Util.fmtInt

local PANEL_W = 368
local COL_W = PANEL_W - 16 - 12                       -- 340: beside the scroll track
local ROW_H, ROW_GAP, ROWS = 44, 4, 6
local LIST_H = ROW_H * ROWS + ROW_GAP * (ROWS - 1)    -- 284
local INTRO_Y = -36
local OWN_Y = INTRO_Y - LINE * 4 - 6                 -- -90: four lines of intro, then the share row
local OWN_H = 38
local LIST_TITLE_Y = OWN_Y - OWN_H - 8                -- -124
local LIST_Y = LIST_TITLE_Y - 18                      -- -142
local FOOT_H = 24
local PANEL_H = -LIST_Y + LIST_H + 10 + LINE * 2 + 6 + FOOT_H + 12   -- 514: two status lines above the foot buttons
local BUTTON_W = 66
local CARD = 34

local function helperTooltip(row)
  local h = row.helper
  if not h then return end
  local title, body = UI.Data.creatureTooltip({ key = h.key, level = h.level, skill = h.skill, awoken = h.awoken })
  body[#body + 1] = " "
  body[#body + 1] = { "Shared by " .. h.from .. ".", "goldBright" }
  body[#body + 1] = { h.picked and "Your helper for the next run. Click Borrowed to use your own instead."
    or "Click Borrow to take it as your helper for the next run.", "good" }
  W.Tooltip.Show(row, title, body)
end

local function createRow(parent, f)
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(COL_W, ROW_H)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  local c = Theme.colors.inset
  row.bg:SetColorTexture(c[1], c[2], c[3], c[4])
  row.hover = row:CreateTexture(nil, "HIGHLIGHT")
  row.hover:SetAllPoints()
  row.hover:SetColorTexture(1, 1, 1, 0.06)

  row.card = W.CreatureCard(row, CARD, { compact = true })
  row.card:SetPoint("LEFT", 4, 0)
  row.card:EnableMouse(false)   -- the row's own tooltip names the helper and its owner

  local textX = CARD + 12
  local textW = COL_W - textX - BUTTON_W - 12
  row.name = W.Text(row, "normalSmall", nil, "text")
  row.name:SetPoint("TOPLEFT", textX, -4)
  row.name:SetWidth(textW)
  row.name:SetJustifyH("LEFT")
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end
  row.from = W.Text(row, "small", nil, "dim")
  row.from:SetPoint("TOPLEFT", textX, -17)
  row.from:SetWidth(textW)
  row.from:SetJustifyH("LEFT")
  if row.from.SetWordWrap then row.from:SetWordWrap(false) end
  row.skill = W.Text(row, "small", nil, "skill")
  row.skill:SetPoint("TOPLEFT", textX, -29)
  row.skill:SetWidth(textW)
  row.skill:SetJustifyH("LEFT")
  if row.skill.SetWordWrap then row.skill:SetWordWrap(false) end

  row.borrow = W.Button(row, {
    text = "Borrow", width = BUTTON_W, height = 22, font = "small",
    onClick = function() f:BorrowHelper(row.helper) end,
  })
  row.borrow:SetPoint("RIGHT", -4, 0)

  row:SetScript("OnEnter", function(self) helperTooltip(self) end)
  row:SetScript("OnLeave", function() W.Tooltip.Hide() end)
  return row
end

local function updateRow(row, h)
  row.helper = h
  row.card:SetCreature({ key = h.key, level = h.level, skill = h.skill, awoken = h.awoken })
  row.name:SetText(h.name .. "  " .. Theme.Paint("dim", "Lv " .. fmtInt(h.level)))
  row.from:SetText("from " .. h.from)
  row.skill:SetText(h.leaderName and ("Leader skill: " .. h.leaderName) or "")
  row.borrow:SetLabel(h.picked and "Borrowed" or "Borrow")
  row.borrow:SetStyle(h.picked and "primary" or "default")
  row.borrow:SetTip(h.picked and "Borrowed" or "Borrow", h.picked
    and "Your helper for the next run. Click to use your own slot 5 instead."
    or ("Takes " .. h.name .. " as your helper for the next run, in place of your own slot 5."))
  row.borrow:SetOn(true)
end

local function createHelpers(f)
  local host = (UI.frame and UI.frame.content) or f
  local shade = CreateFrame("Button", nil, host)
  shade:SetAllPoints(host)
  shade:SetFrameLevel(host:GetFrameLevel() + PICK_LEVEL)
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  local sc = Theme.colors.shade
  dim:SetColorTexture(sc[1], sc[2], sc[3], sc[4])

  local box = W.Panel(shade, "leather")
  box:SetSize(PANEL_W, PANEL_H)
  box:SetPoint("CENTER", 0, 10)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")
  shade.box = box

  shade.title = W.Text(box, "header", "Guild helpers", "gold")
  shade.title:SetPoint("TOPLEFT", G + 4, -12)

  shade.intro = W.TextBlock(box, "small", PANEL_W - 28, LINE * 4, "text")
  shade.intro:SetPoint("TOPLEFT", G + 4, INTRO_Y)
  shade.intro:SetText(UI.Data.HELPERS_INTRO)

  -- The creature this player shares.
  local own = CreateFrame("Frame", nil, box)
  own:SetSize(COL_W, OWN_H)
  own:SetPoint("TOPLEFT", G, OWN_Y)
  own.bg = own:CreateTexture(nil, "BACKGROUND")
  own.bg:SetAllPoints()
  local ic = Theme.colors.inset
  own.bg:SetColorTexture(ic[1], ic[2], ic[3], ic[4])
  own.card = W.CreatureCard(own, CARD - 4, { compact = true })
  own.card:SetPoint("LEFT", 4, 0)
  own.card:EnableMouse(false)
  own.label = W.Text(own, "small", "You share", "gold")
  own.label:SetPoint("TOPLEFT", CARD + 8, -4)
  own.name = W.Text(own, "small", nil, "text")
  own.name:SetPoint("TOPLEFT", CARD + 8, -19)
  own.name:SetWidth(COL_W - CARD - 8 - 90 - 10)
  own.name:SetJustifyH("LEFT")
  if own.name.SetWordWrap then own.name:SetWordWrap(false) end
  own.next = W.Button(own, {
    text = "Share next", width = 90, height = 22, font = "small",
    tooltip = "Share next", tooltipBody = {
      "Shares the next member of your team with the guild instead.",
      { "Your leader is shared until you choose another. Guildmates see the change within a few seconds.", "dim" } },
    onClick = function() f:ShareNext() end,
  })
  own.next:SetPoint("RIGHT", -4, 0)
  shade.own = own

  shade.listTitle = W.Text(box, "normalSmall", "Shared by your guild", "gold")
  shade.listTitle:SetPoint("TOPLEFT", G + 4, LIST_TITLE_Y)
  shade.count = W.Text(box, "small", nil, "dim")
  shade.count:SetPoint("LEFT", shade.listTitle, "RIGHT", 8, 0)

  shade.list = W.ScrollList(box, {
    width = COL_W + 12, height = LIST_H, rowHeight = ROW_H, gap = ROW_GAP, colWidth = COL_W,
    create = function(listParent) return createRow(listParent, f) end,
    update = updateRow,
  })
  shade.list:SetPoint("TOPLEFT", G, LIST_Y)

  -- Shown in the list's place while nothing has arrived.
  shade.empty = W.TextBlock(box, "small", COL_W - 40, LINE * 3, "dim")
  shade.empty:SetPoint("TOP", shade.list, "TOP", 0, -40)
  shade.empty:SetJustifyH("CENTER")
  shade.empty:SetText(UI.Data.HELPERS_EMPTY)

  -- The link to the guild, and what the last click did.
  -- Two lines, never cut: a borrowed helper's note names a creature and a player.
  shade.status = W.TextBlock(box, "small", PANEL_W - 28, LINE * 2, "dim")
  shade.status:SetPoint("BOTTOMLEFT", G + 4, G + FOOT_H + 8)
  shade.status:SetJustifyV("TOP")

  shade.ask = W.Button(box, {
    text = "Ask again", width = 84, height = FOOT_H, font = "small",
    tooltip = "Ask again", tooltipBody = "Asks every guildmate with the addon to send their helper again.",
    onClick = function() f:AskHelpers() end,
  })
  shade.ask:SetPoint("BOTTOMLEFT", G, G + 2)
  shade.mine = W.Button(box, {
    text = "Use mine", width = 84, height = FOOT_H, font = "small",
    tooltip = "Use mine", tooltipBody = "Your own slot 5 plays the next run; the borrowed helper is put back.",
    onClick = function() f:UseOwnHelper() end,
  })
  shade.mine:SetPoint("LEFT", shade.ask, "RIGHT", 6, 0)
  shade.done = W.Button(box, {
    text = "Done", width = 96, height = 28,
    tooltip = "Done", tooltipBody = "Back to the dungeon list. The helper you borrowed goes with your next run.",
    onClick = function() f:CloseHelpers() end,
  })
  shade.done:SetPoint("BOTTOMRIGHT", -G, G + 2)

  shade:SetScript("OnClick", function() f:CloseHelpers() end)
  shade:Hide()
  return shade
end

-- The home screen's helper methods (f:OpenHelpers, f:BorrowHelper ...), added by create (Home/Screen.lua).
local function addHelperMethods(f)
  -------------------------------------------------------------------------------------------- helpers

  function f:HelpersShown()
    return self.helpers ~= nil and self.helpers:IsShown()
  end

  function f:HelperNote(text, colorKey)
    if not self.helpers then return end
    self.helpers.status:SetText(text or "")
    Theme.SetColor(self.helpers.status, colorKey or "dim")
  end

  -- Re-reads the panel: the list, the player's own helper, the status line.
  function f:RefreshHelpers()
    if not self:HelpersShown() then return end
    local D = UI.Data
    local panel = self.helpers
    local list = D.helperList()
    panel.list:SetItems(list)
    panel.list:SetShown(#list > 0)
    panel.empty:SetShown(#list == 0)
    panel.count:SetText(#list > 0 and ("(" .. fmtInt(#list) .. ")") or "")
    local own = D.sharedHelper()
    if own then
      panel.own.card:SetCreature({ key = own.key, level = own.level, awoken = own.awoken })
      -- "your leader" is on the caption: beside a long name it was cut off ("..., your le...").
      panel.own.label:SetText(own.default and "You share your leader" or "You share")
      panel.own.name:SetText(own.name .. "  " .. Theme.Paint("dim", "Lv " .. fmtInt(own.level)))
    else
      panel.own.card:SetCreature(nil)
      panel.own.label:SetText("You share")
      panel.own.name:SetText(Theme.Paint("dim", "Nothing to share yet."))
    end
    panel.own.next:SetOn(own ~= nil and not D.run(), D.reason(own and "inRun" or "noTeam"))
    panel.mine:SetOn(D.pickedHelper() ~= nil, "Your own slot 5 already plays the next run.")
    if not panel.noteHeld then self:HelperNote(D.helperStatusLine(), "dim") end
    panel.noteHeld = false
  end

  function f:OpenHelpers()
    local D = UI.Data
    if not D.helpersOn() then return end
    self:ClosePicker()
    self:CloseSupplies()
    if not self.helpers then self.helpers = createHelpers(self) end
    W.Tooltip.Hide()
    self.helpers:Show()
    self:RefreshHelpers()
    self:CoverTeamText()
  end

  function f:CloseHelpers()
    if self:HelpersShown() then
      W.Tooltip.Hide()
      self.helpers:Hide()
    end
    self:CoverTeamText()
  end

  -- The slot-5 card on Home: the helper panel once guildmates have shared something, else the Team screen as before.
  function f:HelperCardClick()
    local D = UI.Data
    if D.helpersOn() and (D.helperCount() > 0 or D.pickedHelper() ~= nil) then
      self:OpenHelpers()
    else
      UI.Show("team")
    end
  end

  -- Borrow or, when it is the borrowed one, put it back.
  function f:BorrowHelper(h)
    local D = UI.Data
    if not h then return end
    local ok, text
    if h.picked then ok, text = D.clearHelperPick() else ok, text = D.pickHelper(h.norm) end
    if ok then W.Sound("tab") else W.Sound("error") end
    self.helpers.noteHeld = true
    self:HelperNote(text, ok and "good" or "bad")
    self:Refresh()            -- the slot-5 card, the totals, the skill lines and the cards' medal verdicts follow the pick
    self:RefreshHelpers()
  end

  function f:UseOwnHelper()
    local D = UI.Data
    if not D.pickedHelper() then return end
    local _, text = D.clearHelperPick()
    W.Sound("tab")
    self.helpers.noteHeld = true
    self:HelperNote(text, "good")
    self:Refresh()
    self:RefreshHelpers()
  end

  function f:ShareNext()
    local D = UI.Data
    local ok, what = D.shareNextTeamMember()
    self.helpers.noteHeld = true
    if ok then
      W.Sound("tab")
      self:HelperNote("Now sharing " .. what .. " with the guild.", "good")
    else
      W.Sound("error")
      self:HelperNote(what, "bad")
    end
    self:RefreshHelpers()
  end

  function f:AskHelpers()
    local D = UI.Data
    local ok, why = D.requestHelpers()
    self.helpers.noteHeld = true
    if ok then
      W.Sound("click")
      self:HelperNote("Asked. Helpers arrive over the next few seconds.", "good")
    else
      W.Sound("error")
      self:HelperNote(why, "bad")
    end
    self:RefreshHelpers()
  end
end

HU.createHelpers = createHelpers
HU.addHelperMethods = addHelperMethods
