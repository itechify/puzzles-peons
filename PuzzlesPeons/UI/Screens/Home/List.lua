local ADDON, ns = ...
-- Home screen: the dungeon list. Three cards show at a time, whatever the number of dungeons. The mouse
-- wheel moves the list one card; a slim rail in the right gutter shows where it is, and a small "N more"
-- tab on an edge with cards beyond it says how many there are and moves the list when clicked.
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

local MORE_W, MORE_H = 72, 14
local RAIL_W = 4

-- One line for a card that is off screen: its name and whether it can be played.
local function hiddenLine(def)
  local D = UI.Data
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
  b.arrow:SetSize(10, 10)
  b.arrow:SetPoint("LEFT", 6, 0)
  -- The chevron art points right: a quarter turn makes it point up or down.
  if b.arrow.SetRotation then b.arrow:SetRotation(dir < 0 and math.pi / 2 or -math.pi / 2) end
  b.arrow:SetVertexColor(1, 0.85, 0.3)
  b.label = W.Text(b, "small", nil, "goldBright")
  b.label:SetPoint("LEFT", b.arrow, "RIGHT", 4, 0)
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

-- Shows each tab when cards are hidden on its side, with their number. Runs after every repaint of the list.
local function updateMore(list)
  if not list.more then return end
  local above, below = list:Hidden()
  local items = list.items
  for _, b in ipairs(list.more) do
    local n = b.dir < 0 and above or below
    b:SetShown(n > 0)
    if n > 0 then
      b.hidden = {}
      local first = b.dir < 0 and 1 or (#items - n + 1)
      for i = first, first + n - 1 do b.hidden[#b.hidden + 1] = items[i] end
      b.label:SetText(fmtInt(n) .. " more")
      local w = 6 + 10 + 4 + (b.label.GetStringWidth and b.label:GetStringWidth() or 40) + 7
      b:SetWidth(math.max(MORE_W, math.floor(w + 0.5)))
      paintMore(b)
    end
  end
end

-- screen: the home screen frame (rows call back into it).
local function createList(screen)
  local list = W.ScrollList(screen, {
    width = INNER + G - 1, height = LIST_H, rowHeight = ROW_H, gap = ROW_GAP, colWidth = INNER, trackWidth = RAIL_W,
    create = function(listParent) return HU.createRow(listParent, screen) end,
    update = HU.updateRow,
    onRefresh = updateMore,
  })
  list.more = { createMore(list, -1), createMore(list, 1) }
  -- Each tab straddles its edge of the list, in the middle of the gap to the next section: it covers
  -- card and panel borders only.
  list.more[1]:SetPoint("CENTER", list, "TOPLEFT", INNER / 2, 2)
  list.more[2]:SetPoint("CENTER", list, "BOTTOMLEFT", INNER / 2, -3)
  updateMore(list)
  return list
end

-- Where the list opens (called when the screen is shown, after its Refresh). The newest open dungeon is
-- brought on screen the first time and again whenever another one opens; a run in progress always has its
-- card on screen. Otherwise the list stays where the player left it.
local function focusList(screen)
  local D = UI.Data
  local list = screen.list
  local items = list.items
  local frontier, frontierAt
  for i = 1, #items do
    local key = D.dungeonKey(items[i])
    if key and D.dungeonState(key).unlocked then frontier, frontierAt = key, i end
  end
  if frontier and frontier ~= screen.frontier then
    screen.frontier = frontier
    list:EnsureVisible(frontierAt)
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
