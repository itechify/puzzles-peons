local ADDON, ns = ...
-- Home's helper picker, opened from the helper card. The Friends panel shares this modal's shade.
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
local OWN_Y = INTRO_Y - LINE * 2 - 8
local OWN_H = 38
local LIST_TITLE_Y = OWN_Y - OWN_H - 8                -- -124
local LIST_Y = LIST_TITLE_Y - 18                      -- -142
local FOOT_H = 24
local PANEL_H = -LIST_Y + LIST_H + 10 + LINE * 2 + 6 + FOOT_H + 12   -- 514: two status lines above the foot buttons
local BUTTON_W = 66
local CARD = 34

function HU.setHelperName(label, name)
  label:SetText(name)
  local room = label:GetWidth()
  local last = #name
  while label:GetStringWidth() > room and last > 0 do
    repeat last = last - 1 until last == 0 or (name:byte(last + 1) or 0) < 128 or name:byte(last + 1) >= 192
    label:SetText(name:sub(1, last) .. "...")
  end
end

local function helperTooltip(row)
  local h = row.helper
  if not h then return end
  local title, body = UI.Data.creatureTooltip({ key = h.key, level = h.level, skill = h.skill, awoken = h.awoken })
  body[#body + 1] = " "
  body[#body + 1] = { h.from .. " (" .. UI.Data.helperSource(h) .. ")", "goldBright" }
  body[#body + 1] = { h.picked and "Your helper for the next run. Click Borrowed to go without one."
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
  row.source = W.Text(row, "small", nil, "skill")
  row.source:SetPoint("TOPLEFT", textX, -29)
  row.source:SetWidth(textW)
  row.source:SetJustifyH("LEFT")
  if row.source.SetWordWrap then row.source:SetWordWrap(false) end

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
  HU.setHelperName(row.from, "from " .. h.from)
  row.source:SetText(UI.Data.helperSource(h))
  row.borrow:SetLabel(h.picked and "Borrowed" or "Borrow")
  row.borrow:SetStyle(h.picked and "primary" or "default")
  row.borrow:SetTip(h.picked and "Borrowed" or "Borrow", h.picked
    and "Click to put it back and go without a helper."
    or ("Borrow " .. h.name .. " for your next run."))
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

  shade.title = W.Text(box, "header", "Helpers", "gold")
  shade.title:SetPoint("TOPLEFT", G + 4, -12)

  shade.intro = W.TextBlock(box, "small", PANEL_W - 28, LINE * 2, "text")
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
      "Share the next member of your team with friends and guildmates.",
      { "You share your leader until you choose another creature.", "dim" } },
    onClick = function() f:ShareNext() end,
  })
  own.next:SetPoint("RIGHT", -4, 0)
  shade.own = own

  shade.listTitle = W.Text(box, "normalSmall", "Available helpers", "gold")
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

  -- Two lines, never cut: a borrowed helper's note names a creature and a player.
  shade.status = W.TextBlock(box, "small", PANEL_W - 28, LINE * 2, "dim")
  shade.status:SetPoint("BOTTOMLEFT", G + 4, G + FOOT_H + 8)
  shade.status:SetJustifyV("TOP")

  shade.ask = W.Button(box, {
    text = "Ask again", width = 80, height = FOOT_H, font = "small",
    tooltip = "Ask again", tooltipBody = "Ask friends and guildmates to send their helpers.",
    onClick = function() f:AskHelpers() end,
  })
  shade.ask:SetPoint("BOTTOMLEFT", G, G + 2)
  shade.friends = W.Button(box, {
    text = "Friends", width = 70, height = FOOT_H, font = "small",
    onClick = function() f:OpenFriends() end,
  })
  shade.friends:SetPoint("LEFT", shade.ask, "RIGHT", 6, 0)
  shade.done = W.Button(box, {
    text = "Done", width = 86, height = 28,
    tooltip = "Done", tooltipBody = "Back to the dungeon list. The helper you borrowed goes with your next run.",
    onClick = function() if shade.runStart then f:HelperStartRun() else f:CloseHelpers() end end,
  })
  shade.done:SetPoint("BOTTOMRIGHT", -G, G + 2)
  -- #82: asked before a run, the panel starts it. "No helper" goes without one in a click; Friends waits for Home.
  shade.without = W.Button(box, {
    text = "No helper", width = 80, height = FOOT_H, font = "small",
    tooltip = "No helper", tooltipBody = "Start this run without a helper. Slot 6 stays empty.",
    onClick = function() f:HelperStartRun(true) end,
  })
  shade.without:SetPoint("LEFT", shade.ask, "RIGHT", 6, 0)
  shade.without:Hide()

  shade:SetScript("OnClick", function() f:CloseHelpers() end)
  shade:Hide()
  UI.PushOverlay(function() f:CloseHelpers() end, shade) -- Esc closes it first (MainFrame's overlay stack)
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
    if not panel.noteHeld then self:HelperNote(D.helperStatusLine(), "dim") end
    panel.noteHeld = false
  end

  -- start (optional, #82): the run to start once the helper is settled. The panel then asks "which helper for this
  -- run?": the last run's helper is picked again at today's level (one click on Start run takes it), and the foot
  -- offers "No helper" in Friends' place.
  function f:OpenHelpers(start)
    local D = UI.Data
    if not D.helpersOn() then return end
    self:ClosePicker()
    self:CloseSupplies()
    if not self.helpers then self.helpers = createHelpers(self) end
    local panel = self.helpers
    panel.runStart = start
    panel.title:SetText(start and "Helper for this run" or "Helpers")
    panel.done:SetLabel(start and "Start run" or "Done")
    panel.done:SetStyle(start and "primary" or "default")
    panel.done:SetTip(start and "Start run" or "Done", start
      and "Start the run with the helper you borrowed. It goes home after the run."
      or "Back to the dungeon list. The helper you borrowed goes with your next run.")
    panel.friends:SetShown(not start)
    panel.without:SetShown(start ~= nil)
    W.Tooltip.Hide()
    panel:Show()
    if start then
      local ok, row = D.repickLastHelper()
      panel.noteHeld = true
      if ok and row then
        self:HelperNote("Same helper as last time: " .. row.name .. ", Lv " .. fmtInt(row.level) .. ". Start run takes it.", "good")
      else
        -- Wave 8: the last helper is not on offer (a new frontier brings new lenders): the wandering adventurer whose leader
        -- skill suits the team best is picked, so "Start run" never goes without a helper by default. "No helper" still
        -- starts without one.
        local picked, adv = false, nil
        if D.pickBestAdventurer then picked, adv = D.pickBestAdventurer() end
        if picked and adv then
          self:HelperNote("Your last helper is not on offer. Start run takes " .. adv.name .. ", Lv " .. fmtInt(adv.level) .. ".", "good")
        else
          self:HelperNote("Pick a helper for this run, or start without one.", "dim")
        end
      end
    end
    self:RefreshHelpers()
    self:CoverTeamText()
  end

  function f:CloseHelpers()
    if self:HelpersShown() then
      self:CloseFriends()
      W.Tooltip.Hide()
      self.helpers:Hide()
    end
    if self.helpers then self.helpers.runStart = nil end
    self:CoverTeamText()
  end

  -- #82: runs go(), asking for the helper first when that is due (UI.Data.helperAskDue).
  function f:WithHelper(go)
    if UI.Data.helperAskDue() and self.OpenHelpers then
      self:OpenHelpers(go)
    else
      go()
    end
  end

  -- #82: Start run (or No helper) in the panel asked before a run.
  function f:HelperStartRun(without)
    local panel = self.helpers
    local go = panel and panel.runStart
    if without then UI.Data.clearHelperPick() end
    self:CloseHelpers()
    if go then go() end
  end

  function f:OpenFriends()
    local panel = self.helpers
    if not panel.friendsPanel then
      panel.friendsPanel = HU.createFriends(panel, self)
      UI.PushOverlay(function() self:CloseFriends() end, panel.friendsPanel) -- Esc: back to the helper list
    end
    W.Tooltip.Hide()
    panel.box:Hide()
    panel.friendsPanel:Refresh()
    panel.friendsPanel:Show()
  end

  function f:CloseFriends()
    local panel = self.helpers
    if panel.friendsPanel and panel.friendsPanel:IsShown() then
      W.Tooltip.Hide()
      panel.friendsPanel.input:ClearFocus()
      panel.friendsPanel:Hide()
      panel.box:Show()
      self:RefreshHelpers()
    end
  end

  function f:HelperCardClick()
    if UI.Data.helpersOn() then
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
    self:Refresh()
    self:RefreshHelpers()
  end

  function f:ShareNext()
    local D = UI.Data
    local ok, what = D.shareNextTeamMember()
    self.helpers.noteHeld = true
    if ok then
      W.Sound("tab")
      self:HelperNote("Now sharing " .. what .. ".", "good")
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
