local ADDON, ns = ...
-- Home screen: the dungeon list. Three cards show at a time, whatever the number of dungeons. The mouse
-- wheel moves the list one card; a slim rail in the right gutter shows where it is, and small "N more" tabs
-- in the header row, beside the "Dungeons" title, say how many cards are above and below and move the list
-- when clicked. They sit in that row because the gaps around the list are too thin to hold them without
-- covering a card's border (the fullest Home has about 20 px to spare in all).
-- The list opens on the dungeon the player is up to and then stays where the player leaves it (focusList).
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local INNER = HU.INNER
local ROW_H = HU.ROW_H
local ROW_GAP = HU.ROW_GAP
local LIST_H = HU.LIST_H
local fmtInt = ns.Util.fmtInt

local MORE_W, MORE_H = 52, 16
local MORE_GAP = 3
local RAIL_W = 4
-- The header row's free stretch: from the title to the Supplies button (or, without supplies, to the
-- gold amount), in the screen's own x. #82: the button moves left with each supply slot (HU.suppliesLeft).
local GOLD_LEFT = 400 - G - 96

-- One line for a card that is off screen: its name and whether it can be played.
local function hiddenLine(def)
  local D = UI.Data
  if def.section then return HU.sectionLine(def) end -- #70: a section header
  local key = D.dungeonKey(def)
  local state = D.dungeonState(key)
  local name = def.name or tostring(key)
  if not state.unlocked then
    return { name .. ": locked. Clear " .. (state.unlockedBy or "the previous dungeon") .. " first.", "dim" }
  end
  if state.clears > 0 then return { name .. ": cleared", "good" } end
  return { name .. ": not cleared yet", "goldBright" }
end

local function paintMore(b)
  local c = b.over and { 0.36, 0.26, 0.09 } or { 0.13, 0.10, 0.06 }
  b.bg:SetColorTexture(c[1], c[2], c[3], 0.96)
  local e = b.over and Theme.colors.borderBright or Theme.colors.goldDim
  b.edge:SetColorTexture(e[1], e[2], e[3], 1)
  Theme.SetColor(b.label, b.over and "white" or "goldBright")
end

-- dir: -1 = the tab on the top edge (cards above), 1 = the one on the bottom edge.
local function createMore(list, dir)
  local b = CreateFrame("Button", nil, list)
  b:SetSize(MORE_W, MORE_H)
  b:SetFrameLevel(list:GetFrameLevel() + 12)   -- over the cards and the panel under the list
  b.dir = dir
  b.edge = b:CreateTexture(nil, "BACKGROUND")
  b.edge:SetAllPoints()
  b.bg = b:CreateTexture(nil, "BORDER")
  b.bg:SetPoint("TOPLEFT", 1, -1)
  b.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  b.arrow = b:CreateTexture(nil, "ARTWORK")
  b.arrow:SetTexture(ns.OrbArt.Media("chevron"))
  b.arrow:SetSize(9, 9)
  b.arrow:SetPoint("LEFT", 3, 0)
  -- The chevron art points right: a quarter turn makes it point up or down.
  if b.arrow.SetRotation then b.arrow:SetRotation(dir < 0 and math.pi / 2 or -math.pi / 2) end
  b.arrow:SetVertexColor(1, 0.85, 0.3)
  b.label = W.Text(b, "small", nil, "goldBright")
  b.label:SetPoint("LEFT", b.arrow, "RIGHT", 2, 0)
  b:SetScript("OnEnter", function(self)
    self.over = true
    paintMore(self)
    local body = {}
    for i = 1, #(self.hidden or {}) do body[#body + 1] = hiddenLine(self.hidden[i]) end
    body[#body + 1] = { "Scroll with the mouse wheel, or click here.", "dim" }
    W.Tooltip.Show(self, self.dir < 0 and "More dungeons above" or "More dungeons below", body)
  end)
  b:SetScript("OnLeave", function(self)
    self.over = false
    paintMore(self)
    W.Tooltip.Hide()
  end)
  b:SetScript("OnHide", function(self) self.over = false end)
  b:SetScript("OnClick", function(self)
    W.Sound("tab")
    W.Tooltip.Hide()
    list:ScrollBy(self.dir)
  end)
  paintMore(b)
  b:Hide()
  return b
end

-- Shows each tab when cards are hidden on its side, with their number, side by side right of the title.
-- When the two do not fit the row's free stretch they drop the word "more" (the tooltip names the cards).
-- Runs after every repaint of the list.
local function updateMore(list)
  if not list.more then return end
  local above, below = list:Hidden()
  local items = list.items
  local screen = list.screen
  local title = screen and screen.header
  local x0 = G + ((title and title.GetStringWidth) and title:GetStringWidth() or 64) + 6
  local supplies = screen and screen.supplyButton and screen.supplyButton:IsShown()
  local x1 = supplies and (HU.suppliesLeft(UI.Data.loadoutMax()) - 4) or GOLD_LEFT
  local function size(b, n, short)
    b.label:SetText(short and fmtInt(n) or (fmtInt(n) .. " more"))
    local w = 3 + 9 + 2 + (b.label.GetStringWidth and b.label:GetStringWidth() or 40) + 4
    b:SetWidth(math.max(short and 0 or MORE_W, math.ceil(w)))
    return b:GetWidth()
  end
  local shown = {}
  -- #64: an open stage list covers the cards, so there is nothing to scroll to.
  local covered = screen ~= nil and (screen.stagesOpen ~= nil or screen.dailyOpen == true or screen.eventOpen == true
    or screen.tournamentOpen == true)   -- #67: or the daily's panel; #93: the tournament's
  for _, b in ipairs(list.more) do
    local n = (not covered) and (b.dir < 0 and above or below) or 0
    b:SetShown(n > 0)
    if n > 0 then
      b.hidden, b.count = {}, n
      local first = b.dir < 0 and 1 or (#items - n + 1)
      for i = first, first + n - 1 do b.hidden[#b.hidden + 1] = items[i] end
      shown[#shown + 1] = b
    end
  end
  for _, short in ipairs({ false, true }) do
    local total = 0
    for i, b in ipairs(shown) do total = total + size(b, b.count, short) + (i > 1 and MORE_GAP or 0) end
    if x0 + total <= x1 then break end
  end
  local x = x0
  for _, b in ipairs(shown) do
    b:ClearAllPoints()
    if title then
      b:SetPoint("LEFT", title, "LEFT", x - G, 0)
    else
      b:SetPoint("TOPLEFT", list, "TOPLEFT", x - G, MORE_H + 6)
    end
    x = x + b:GetWidth() + MORE_GAP
    paintMore(b)
  end
end

-- #109: the card the "Next:" line pointed at (screen.highlight) keeps a steady gold rim and a faint warm wash until
-- the screen is left. Painted after every repaint, over what the row drew, so it follows the card through scrolling.
local RIM_WASH = 0.07
local function paintMarked(list)
  local key = list.screen and list.screen.highlight
  if not key then return end
  local c = Theme.colors.goldBright
  for _, row in ipairs(list.cells) do
    if row:IsShown() and row.key == key then
      row:SetBackdropBorderColor(c[1], c[2], c[3], 1)
      if row.glow then
        W.StopAnimations(row)
        row.glow:SetAlpha(RIM_WASH)
      end
    end
  end
end

-- screen: the home screen frame (rows call back into it).
local function createList(screen)
  local list = W.ScrollList(screen, {
    width = INNER + G - 1, height = LIST_H, rowHeight = ROW_H, gap = ROW_GAP, colWidth = INNER, trackWidth = RAIL_W,
    create = function(listParent) return HU.createRow(listParent, screen) end,
    update = HU.updateRow,
    onRefresh = function(l)
      updateMore(l)
      paintMarked(l)
    end,
  })
  list.screen = screen
  list.more = { createMore(list, -1), createMore(list, 1) }
  updateMore(list)
  return list
end

-- The card the list should open on: the dungeon the "Next:" line names (a dungeon to clear, a medal to
-- earn), else the frontier: the furthest open chain dungeon not cleared yet. P&D opens on its newest
-- content; here the newest card is often locked or long done, so the list opens on the player's next step.
-- #100: the furthest, not the first: an update that inserts a dungeon early in the chain (Ragefire Chasm,
-- the Stockade) left a veteran's Home opening on Elwynn, Westfall and Ragefire instead of where they play.
-- Zones and the scored dungeon are not the chain: with the chain's open dungeons all cleared, the first open
-- card not cleared (as before #100). #109: with everything open cleared, a finished save no longer opens at the top
-- on Elwynn and Westfall. It opens on the card of the dungeon its "Next:" line names (a Heroic to win this week, a
-- grade, a replay), else on the end of the chain: the last dungeons and the scored one, where a level 50 team plays
-- its Heroics. Returns the key and its index.
local function focusTarget(screen)
  local D = UI.Data
  local items = screen.list.items
  local goal = screen.goal
  local want = goal and (goal.kind == "dungeon" or goal.kind == "medal") and goal.target or nil
  local chain = {}
  for _, def in ipairs(D.dungeons()) do
    if not def.ranked then chain[D.dungeonKey(def) or ""] = true end
  end
  local frontier, first
  for i = 1, #items do
    local key = D.dungeonKey(items[i])
    if key and key == want then return key, i end
    if key and (chain[key] or not first) then
      local state = D.dungeonState(key)
      if state.unlocked and state.clears == 0 then
        if chain[key] then frontier = i end
        first = first or i
      end
    end
  end
  local at = frontier or first
  if at then return D.dungeonKey(items[at]), at end
  local named = goal and goal.target or nil
  local last
  for i = 1, #items do
    local key = D.dungeonKey(items[i])
    if key and key == named then return key, i end
    if key and chain[key] and D.dungeonState(key).unlocked then last = i end
  end
  -- The scored dungeon follows the chain when the list holds it; it closes the view under the last dungeon.
  for i = (last or #items) + 1, #items do
    local def = items[i]
    if not def.section and def.ranked and D.dungeonState(D.dungeonKey(def)).unlocked then last = i end
  end
  if last then return D.dungeonKey(items[last]), last end
  return nil   -- nothing to point at (no chain card listed): the list opens at the top
end

-- Where the list opens (called when the screen is shown, after its Refresh). The card of focusTarget is
-- brought on screen the first time and again whenever the target changes; a run in progress always has
-- its card on screen. Otherwise the list stays where the player left it.
local function focusList(screen)
  local D = UI.Data
  local list = screen.list
  local items = list.items
  local target, at = focusTarget(screen)
  if target and target ~= screen.frontier then
    screen.frontier = target
    list:EnsureVisible(at)
  end
  local run = D.run()
  if run then
    for i = 1, #items do
      if D.dungeonKey(items[i]) == run.key then list:EnsureVisible(i) end
    end
  end
end

HU.createList = createList
HU.focusList = focusList
