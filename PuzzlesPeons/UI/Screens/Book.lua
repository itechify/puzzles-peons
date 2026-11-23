local ADDON, ns = ...
-- The Creature Book (#36): every creature of the roster as a grid of cards, in one list or grouped by family or
-- by dungeon (a setting), with a detail panel for the selected one. Three card states: unknown (a dark tile
-- and "???": nothing of the creature shows, not even its colours), seen (its look, name and where it was met)
-- and owned (everything). Reads the saved game only through UI.Data (Data/Book.lua); changes nothing.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local LINE = Theme.LINE
local INNER = 400 - G * 2            -- 384
local MODE_Y, MODE_H = -28, 22
local DETAIL_Y, DETAIL_H = MODE_Y - MODE_H - 6, 262
local GRID_Y = DETAIL_Y - DETAIL_H - 6
local CELL, CELL_GAP_X, CELL_GAP_Y = 44, 9, 3
local GRID_COLS = 7
local GRID_ROWS = 6                  -- six rows end 17 px above the nav strip
local GRID_W = CELL * GRID_COLS + CELL_GAP_X * (GRID_COLS - 1)   -- 362
local GRID_X = math.floor((400 - GRID_W) / 2)

local fmtInt = ns.Util.fmtInt

---------------------------------------------------------------------------------------------------
-- Book card: a square tile with three looks
---------------------------------------------------------------------------------------------------

local function setTexColor(t, key, alpha)
  local c = Theme.colors[key] or key
  t:SetColorTexture(c[1], c[2], c[3], alpha or c[4] or 1)
end

-- card:SetEntry(entry | nil)  entry = a Book entry ({ key, state, ... }); card:SetSelected(bool)
local function BookCard(parent, size, onClick)
  local c = CreateFrame("Button", nil, parent)
  c:SetSize(size, size)

  c.bg = c:CreateTexture(nil, "BACKGROUND")
  c.bg:SetAllPoints()
  setTexColor(c.bg, "inset", 1)

  c.icon = c:CreateTexture(nil, "BORDER")
  c.icon:SetPoint("TOPLEFT", 3, -3)
  c.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  local function edge(p1, p2, w, h)
    local t = c:CreateTexture(nil, "ARTWORK")
    t:SetPoint(p1, c, p1, 0, 0)
    t:SetPoint(p2, c, p2, 0, 0)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    return t
  end
  c.edgeTop = edge("TOPLEFT", "TOPRIGHT", nil, 2)
  c.edgeLeft = edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
  c.edgeBottom = edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
  c.edgeRight = edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)

  c.outline = {}
  local function outlineEdge(p1, x1, y1, p2, x2, y2, w, h)
    local t = c:CreateTexture(nil, "OVERLAY")
    t:SetPoint(p1, c, p1, x1, y1)
    t:SetPoint(p2, c, p2, x2, y2)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    t:SetColorTexture(1, 0.92, 0.45, 1)
    t:Hide()
    c.outline[#c.outline + 1] = t
  end
  outlineEdge("TOPLEFT", -3, 3, "TOPRIGHT", 3, 3, nil, 2)
  outlineEdge("BOTTOMLEFT", -3, -3, "BOTTOMRIGHT", 3, -3, nil, 2)
  outlineEdge("TOPLEFT", -3, 3, "BOTTOMLEFT", -3, -3, 2, nil)
  outlineEdge("TOPRIGHT", 3, 3, "BOTTOMRIGHT", 3, -3, 2, nil)

  c.strip = c:CreateTexture(nil, "ARTWORK")
  c.strip:SetPoint("BOTTOMLEFT", 2, 2)
  c.strip:SetPoint("BOTTOMRIGHT", -2, 2)
  c.strip:SetHeight(13)
  c.strip:SetColorTexture(0, 0, 0, 0.68)
  c.level = W.Text(c, "small", nil, "white")
  c.level:SetPoint("BOTTOMLEFT", 3, 3)

  c.plusBg = c:CreateTexture(nil, "ARTWORK")
  c.plusBg:SetSize(30, 12)
  c.plusBg:SetPoint("TOPRIGHT", -2, -15)
  c.plusBg:SetColorTexture(0, 0, 0, 0.85)
  c.plusPoints = W.Text(c, "small", nil, "goldBright")
  c.plusPoints:SetPoint("TOPRIGHT", -3, -16)

  c.stars = {}
  for i = 1, 4 do
    local star = c:CreateTexture(nil, "OVERLAY")
    star:SetTexture(Theme.Tex("star"))
    star:SetBlendMode("ADD")
    star:SetSize(13, 13)
    star:SetPoint("TOPLEFT", 1 + (i - 1) * 9, -1)
    Theme.SetColor(star, "goldBright")
    c.stars[i] = star
  end

  -- The unknown look: a question mark, dark and flat (never the creature's own art), and "???".
  c.mark = W.Text(c, "normal", UI.Data.BOOK_UNKNOWN, "dim")
  c.mark:SetPoint("CENTER", 0, 0)

  c.hover = c:CreateTexture(nil, "OVERLAY")
  c.hover:SetAllPoints()
  c.hover:SetColorTexture(1, 1, 1, 0.14)
  c.hover:Hide()

  local function paintEdges(mainColor, subColor)
    c.edgeTop:SetColorTexture(mainColor[1], mainColor[2], mainColor[3], 1)
    c.edgeLeft:SetColorTexture(mainColor[1], mainColor[2], mainColor[3], 1)
    c.edgeBottom:SetColorTexture(subColor[1], subColor[2], subColor[3], 1)
    c.edgeRight:SetColorTexture(subColor[1], subColor[2], subColor[3], 1)
  end

  function c:SetEntry(entry)
    local D = UI.Data
    self.entry = entry
    -- Decide from the label itself: the client's GetText gives nil for an empty string, never "".
    local plus = D.plusLabel(entry and entry.state == "owned" and entry.entry or nil)
    self.plusPoints:SetText(plus)
    self.plusBg:SetShown(plus ~= "")
    if not entry or entry.state == "unknown" then
      self.icon:SetTexture(Theme.Icon("unknown"))
      self.icon:SetDesaturated(true)
      self.icon:SetVertexColor(0.22, 0.20, 0.18, 1)
      self.icon:SetShown(entry ~= nil)
      self.icon:SetAlpha(0.6)
      self.strip:Hide()
      self.level:SetText("")
      for i = 1, 4 do self.stars[i]:Hide() end
      self.mark:SetShown(entry ~= nil)
      paintEdges(Theme.colors.borderDim, Theme.colors.borderDim)
      return
    end
    local def = D.def(entry.key)
    self.mark:Hide()
    self.icon:SetTexture(D.icon(entry.key))
    self.icon:SetDesaturated(false)
    self.icon:SetVertexColor(1, 1, 1, 1)
    self.icon:Show()
    local mainColor = Theme.AttrColor(entry.attr)
    local subColor = entry.sub and Theme.AttrColor(entry.sub) or mainColor
    paintEdges(mainColor, subColor)
    for i = 1, 4 do self.stars[i]:SetShown(i <= (entry.rarity or 1)) end
    if entry.state == "owned" and entry.entry then
      self.icon:SetAlpha(1)
      self.strip:Show()
      self.level:SetText("Lv " .. fmtInt(entry.entry.level or 1))
    elseif entry.state == "branch" then
      -- The branch not taken: everything about it is known, but it has no level (it is not in the collection).
      self.icon:SetAlpha(0.85)
      self.strip:Hide()
      self.level:SetText("")
    else
      -- Seen: the look is known, the rest is not.
      self.icon:SetAlpha(0.55)
      self.strip:Hide()
      self.level:SetText("")
    end
    if not def then self.icon:SetTexture(Theme.Icon("unknown")) end
  end

  function c:SetSelected(selected)
    for i = 1, #self.outline do self.outline[i]:SetShown(selected and true or false) end
  end

  c:SetScript("OnEnter", function(self)
    self.hover:Show()
    if self.entry then
      local title, body = UI.Data.bookCardTooltip(self.entry)
      W.Tooltip.Show(self, title, body)
    end
  end)
  c:SetScript("OnLeave", function(self)
    self.hover:Hide()
    W.Tooltip.Hide()
  end)
  c:SetScript("OnHide", function(self) self.hover:Hide() end)
  c:SetScript("OnClick", function(self)
    if self.entry and onClick then
      W.Sound("click")
      W.Safe(onClick, self.entry)
    end
  end)

  c:SetEntry(nil)
  return c
end

---------------------------------------------------------------------------------------------------
-- Grid rows: a group header, or up to GRID_COLS cards
---------------------------------------------------------------------------------------------------

local function createRow(f, parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(GRID_W, CELL)

  row.cards = {}
  for i = 1, GRID_COLS do
    local card = BookCard(row, CELL, function(entry) f:Select(entry.key) end)
    card:SetPoint("TOPLEFT", (i - 1) * (CELL + CELL_GAP_X), 0)
    row.cards[i] = card
  end

  -- A header row: the group's name, its count and a rule, with a tooltip.
  row.head = CreateFrame("Frame", nil, row)
  row.head:SetAllPoints()
  row.head.title = W.Text(row.head, "normal", nil, "gold")
  row.head.title:SetPoint("BOTTOMLEFT", 2, 15)
  row.head.title:SetJustifyH("LEFT")
  row.head.count = W.Text(row.head, "small", nil, "dim")
  row.head.count:SetPoint("BOTTOMRIGHT", -2, 16)
  row.head.count:SetJustifyH("RIGHT")
  row.head.rule = W.Line(row.head, "goldDim", 0.7)
  row.head.rule:SetPoint("BOTTOMLEFT", 2, 11)
  row.head.rule:SetPoint("BOTTOMRIGHT", -2, 11)
  W.Tooltip.Attach(row.head, function(self)
    return UI.Data.bookGroupTooltip(self.group, f.modeKey)
  end)

  function row:SetItem(item, selectedKey)
    if item.group then
      self.head.group = item.group
      self.head.title:SetText(item.group.name)
      self.head.count:SetText(UI.Data.bookCountText(item.group))
      self.head:Show()
      for i = 1, GRID_COLS do self.cards[i]:Hide() end
    else
      self.head:Hide()
      for i = 1, GRID_COLS do
        local card, entry = self.cards[i], item.entries[i]
        if entry then
          card:SetEntry(entry)
          card:SetSelected(entry.key == selectedKey)
          card:Show()
        else
          card:Hide()
        end
      end
    end
  end

  return row
end

-- The grid's rows from the groups: a header per group (grouped modes only) and the group's cards, seven a row.
local function rowsFor(groups, mode)
  local rows = {}
  for _, g in ipairs(groups) do
    if mode ~= "all" then rows[#rows + 1] = { group = g } end
    local cur
    for i, e in ipairs(g.entries) do
      if (i - 1) % GRID_COLS == 0 then
        cur = { entries = {} }
        rows[#rows + 1] = cur
      end
      cur.entries[#cur.entries + 1] = e
    end
  end
  return rows
end

---------------------------------------------------------------------------------------------------
-- Detail panel
---------------------------------------------------------------------------------------------------

local function createDetail(f)
  local d = W.Panel(f, "leather")
  d:SetSize(INNER, DETAIL_H)

  local PADX = G + 2
  local FULL = INNER - PADX * 2      -- 364
  local X = 100
  local TW = INNER - X - PADX        -- 274

  d.portrait = W.Portrait(d, 80, 96)
  d.portrait:SetPoint("TOPLEFT", PADX, -G - 2)

  d.name = W.Text(d, "header", nil, "text")
  d.name:SetPoint("TOPLEFT", X, -G - 2)
  d.name:SetJustifyH("LEFT")
  d.name:SetWidth(TW)
  if d.name.SetWordWrap then d.name:SetWordWrap(false) end

  d.kind = W.Text(d, "small", nil, "text")
  d.kind:SetPoint("TOPLEFT", X, -30)
  d.kind:SetJustifyH("LEFT")
  -- Awakenings (#54): chips at the right of the attribute line, as on the Team detail; locked ones dimmed with a padlock.
  d.awaken = W.AwakeningChips(d, { size = 16, gap = 2, cols = 5, rows = 1, align = "RIGHT" })
  d.awaken:SetPoint("TOPRIGHT", -PADX, -28)

  -- Stats at level 1 and at the level cap.
  d.statsHit = CreateFrame("Frame", nil, d)
  d.statsHit:SetPoint("TOPLEFT", X, -45)
  d.statsHit:SetSize(TW, LINE * 2 + 2)
  d.stats1 = W.Text(d.statsHit, "small", nil, "text")
  d.stats1:SetPoint("TOPLEFT", 0, 0)
  d.stats1:SetJustifyH("LEFT")
  d.statsMax = W.Text(d.statsHit, "small", nil, "text")
  d.statsMax:SetPoint("TOPLEFT", 0, -LINE - 1)
  d.statsMax:SetJustifyH("LEFT")
  W.Tooltip.Attach(d.statsHit, "Stats", "HP, attack and recovery at level 1 and at this creature's level cap. Stats grow evenly between the two.")

  d.owned = W.Text(d, "small", nil, "skill")
  d.owned:SetPoint("TOPLEFT", X, -75)
  d.owned:SetJustifyH("LEFT")
  d.owned:SetWidth(TW)
  if d.owned.SetWordWrap then d.owned:SetWordWrap(false) end

  -- Where it appears: up to two lines with the full list in a tooltip.
  d.placesHit = CreateFrame("Frame", nil, d)
  d.placesHit:SetPoint("TOPLEFT", X, -89)
  d.placesHit:SetSize(TW, LINE * 2)
  d.places = W.TextBlock(d.placesHit, "small", TW, LINE * 2, "dim")
  d.places:SetPoint("TOPLEFT", 0, 0)
  W.Tooltip.Attach(d.placesHit, function()
    local lines = UI.Data.bookPlaceLines(f.detailData)
    if #lines == 0 then return nil end
    local body = {}
    for i, l in ipairs(lines) do body[i] = l end
    body[#body + 1] = { "Drop chances include your pity bonus for that creature.", "dim" }
    return "Where it appears", body
  end)

  -- Active and leader skills (owned only).
  d.activeName = W.Text(d, "normalSmall", nil, "gold")
  d.activeName:SetPoint("TOPLEFT", PADX, -116)
  d.activeName:SetJustifyH("LEFT")
  d.activeText = W.TextBlock(d, "small", FULL, LINE * 2, "text")
  d.activeText:SetPoint("TOPLEFT", PADX, -130)

  d.leaderName = W.Text(d, "normalSmall", nil, "gold")
  d.leaderName:SetPoint("TOPLEFT", PADX, -160)
  d.leaderName:SetJustifyH("LEFT")
  d.leaderText = W.TextBlock(d, "small", FULL, LINE * 2, "text")
  d.leaderText:SetPoint("TOPLEFT", PADX, -174)

  -- The bottom of the panel flows (flowDetail): the evolution line (one line; the requirement is its tooltip),
  -- the (empty) awakenings line, then the flavor text in what is left.
  d.evolveHit = CreateFrame("Frame", nil, d)
  d.evolveHit:SetPoint("TOPLEFT", PADX, -202)
  d.evolveHit:SetSize(FULL, LINE)
  d.evolve = W.Text(d.evolveHit, "small", nil, "goldBright")
  d.evolve:SetPoint("TOPLEFT", 0, 0)
  d.evolve:SetJustifyH("LEFT")
  d.evolve:SetWidth(FULL)
  if d.evolve.SetWordWrap then d.evolve:SetWordWrap(false) end
  W.Tooltip.Attach(d.evolveHit, function()
    local line = UI.Data.bookEvolveLine(f.detailData)
    if not line then return nil end
    return "Evolution", { line, { "Evolving keeps the level, XP and skill level. The Team screen does it.", "dim" } }
  end)

  -- A flowing line kept for later use: it stays empty, and 1 px high (the awakenings are chips beside the attribute line, #54).
  d.awakenings = W.TextBlock(d, "small", FULL, 1, "text")
  d.awakenings:SetPoint("TOPLEFT", d.evolveHit, "BOTTOMLEFT", 0, -1)

  d.flavor = W.TextBlock(d, "small", FULL, LINE * 2, "dim")
  d.flavor:SetPoint("TOPLEFT", d.awakenings, "BOTTOMLEFT", 0, -3)

  -- What a seen or unknown creature shows instead of the skills.
  d.note = W.TextBlock(d, "highlight", FULL, LINE * 3, "dim")
  d.note:SetPoint("TOPLEFT", PADX, -130)

  d.empty = W.TextBlock(d, "highlight", INNER - G * 6, 60, "dim")
  d.empty:SetPoint("CENTER", 0, 10)
  d.empty:SetJustifyH("CENTER")
  d.empty:SetText(UI.Data.BOOK_EMPTY)

  return d
end

local function clearDetail(d)
  if d.awaken then d.awaken:SetList({}) end
  for _, fs in ipairs({ d.name, d.kind, d.stats1, d.statsMax, d.owned, d.places, d.activeName, d.activeText,
    d.leaderName, d.leaderText, d.evolve, d.awakenings, d.flavor, d.note }) do
    fs:SetText("")
  end
end

-- Sizes the flowing lines at the panel's bottom from their text: an empty awakenings line takes no room, and
-- the flavor text gets whatever is left above the panel's bottom padding (two lines today, one once the
-- awakenings line is in use).
local function flowDetail(d)
  local awH = W.TextHeight(d.awakenings, 2)
  d.awakenings:SetHeight(awH > 0 and awH or 1)
  local top = 202 + LINE + 1 + (awH > 0 and awH or 1) + 3
  local room = DETAIL_H - 6 - top
  local lines = math.max(1, math.min(2, math.floor(room / LINE)))
  d.flavor:SetHeight(lines * LINE)
end

local function updateDetail(f)
  local D = UI.Data
  local d = f.detail
  local data = f.selected and D.bookDetail(f.selected) or nil
  f.detailData = data
  clearDetail(d)
  d.empty:SetShown(data == nil)
  d.portrait:SetShown(data ~= nil)
  if not data then
    d.portrait:SetCreature(nil)
    return
  end
  if data.state == "unknown" then
    d.portrait:SetCreature(nil)
    d.name:SetText(D.BOOK_UNKNOWN)
    Theme.SetColor(d.name, "dim")
    d.note:SetText("You have not met this creature yet. " .. D.BOOK_UNKNOWN_HOW)
    return
  end
  d.portrait:SetCreature(data.key)
  d.name:SetText(D.bookName(data))
  Theme.SetColor(d.name, "text")
  d.kind:SetText(D.bookKindLine(data))
  local summary = D.bookPlaceSummary(data)
  if not summary and data.state == "seen" then
    local where = D.bookWhereLine(data)
    summary = where and (where .. ".") or nil
  end
  d.places:SetText(summary or "")
  if data.state == "seen" then
    d.note:SetText(D.bookSeenHow(data))
    return
  end
  local s1, sMax = D.bookStatLines(data)
  d.stats1:SetText(s1 or "")
  d.statsMax:SetText(sMax or "")
  d.owned:SetText(D.bookOwnedLine(data) or "")
  if data.active then
    d.activeName:SetText("Active: " .. data.active.name .. " (cooldown " .. fmtInt(data.active.cd or 0) .. ")")
    d.activeText:SetText(data.active.text or "")
  end
  if data.leader then
    d.leaderName:SetText("Leader skill: " .. data.leader.name)
    d.leaderText:SetText(data.leader.text or "")
  end
  d.evolve:SetText(D.bookEvolveShort(data) or "")
  d.awaken:SetList(D.bookAwakenings and D.bookAwakenings(data) or {})
  if data.flavor then d.flavor:SetText("\"" .. data.flavor .. "\"") end
  flowDetail(d)
end

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()

  f.header = W.Header(f, "Creature Book", INNER)
  f.header:SetPoint("TOPLEFT", G, -G + 2)

  f.countHit = CreateFrame("Frame", nil, f)
  f.countHit:SetSize(200, 16)
  f.countHit:SetPoint("TOPRIGHT", -G, -G + 2)
  f.count = W.Text(f.countHit, "highlight", nil, "text")
  f.count:SetPoint("RIGHT", 0, 0)
  f.count:SetJustifyH("RIGHT")
  W.Tooltip.Attach(f.countHit, "Your book", UI.Data.BOOK_COUNT_TIP)

  f.mode = W.Choice(f, {
    options = UI.Data.BOOK_MODES, width = INNER, height = MODE_H,
    get = function() return UI.Data.bookMode() end,
    set = function(key)
      UI.Data.setSetting("bookMode", key)
      f:Refresh()
      f.grid:ScrollTo(0)
      f:ShowSelected()
    end,
  })
  f.mode:SetPoint("TOPLEFT", G, MODE_Y)

  f.detail = createDetail(f)
  f.detail:SetPoint("TOPLEFT", G, DETAIL_Y)

  local gridH = CELL * GRID_ROWS + CELL_GAP_Y * (GRID_ROWS - 1)
  f.grid = W.ScrollList(f, {
    width = 400 - GRID_X, height = gridH, rowHeight = CELL, gap = CELL_GAP_Y, columns = 1, colWidth = GRID_W,
    create = function(gridParent) return createRow(f, gridParent) end,
    update = function(row, item) row:SetItem(item, f.selected) end,
  })
  f.grid:SetPoint("TOPLEFT", GRID_X, GRID_Y)

  function f:Select(key)
    self.selected = key
    self.grid:Refresh()
    updateDetail(self)
  end

  -- Scrolls the grid so the selected creature's row is on screen.
  function f:ShowSelected()
    if not self.selected then return end
    for i, item in ipairs(self.grid.items) do
      for _, e in ipairs(item.entries or {}) do
        if e.key == self.selected then self.grid:EnsureVisible(i); return end
      end
    end
  end

  function f:Refresh()
    local D = UI.Data
    self.mode:Refresh()
    local mode = D.bookMode()
    self.modeKey = mode
    local groups = D.bookGroups(mode)
    self.groups = groups
    self.count:SetText(D.bookCountText(D.bookCounts()))
    -- Keep the selection if the creature is still listed; else start on the first owned creature (the first
    -- entry at all when nothing is owned yet), so the panel is never empty.
    local found, first, firstOwned = false, nil, nil
    for _, g in ipairs(groups) do
      for _, e in ipairs(g.entries) do
        first = first or e.key
        if e.state == "owned" then firstOwned = firstOwned or e.key end
        if e.key == self.selected then found = true end
      end
    end
    if not found then self.selected = firstOwned or first end
    self.grid:SetItems(rowsFor(groups, mode))
    updateDetail(self)
  end

  return f
end

-- key (optional): the creature to open on.
local function show(f, key)
  if key and UI.Data.def(key) then f.selected = key end
  f:Refresh()
  f:ShowSelected()
end

local function hide(f)
  W.Tooltip.Hide()
end

ns.Screens.book = { create = create, show = show, hide = hide }
