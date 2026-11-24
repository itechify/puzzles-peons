local ADDON, ns = ...
-- Home screen: the list's section headers (#70). Once a zone is open the list is grouped by kind: a "Dungeons" header over
-- the chain's cards and a "Zones" header over the zones' (UI.Data.homeList). A header takes one card's place in the list
-- and is drawn on a card row's own frame (so the list keeps three rows of one height): its emblem, its title and count,
-- a summary line, a Hide/Show button that folds the section, and a strip with one small icon per entry. The strip keeps
-- a folded section scannable: each icon shows its entry's state (bright and ticked when cleared, gold-edged when there is
-- something to play, dim when locked), names it in its tooltip, and a click brings that card on screen.
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local INNER = HU.INNER
local ROW_H = HU.ROW_H
local TEXT_X = HU.TEXT_X
local TEXT_W = HU.TEXT_W
local fmtInt = ns.Util.fmtInt

local CHIP, CHIP_GAP = 20, 4
local FOLD_W, FOLD_H = 62, 20
local MAX_CHIPS = math.floor((TEXT_W + CHIP_GAP) / (CHIP + CHIP_GAP))   -- 12

local STATE_TEXT = { cleared = "Cleared", open = "Ready to play", locked = "Locked" }

local function paintChip(c)
  local e = c.entry
  if not e then return end
  local over = c.over
  local edge = (e.state == "open") and Theme.colors.borderBright or (over and Theme.colors.gold or Theme.colors.borderDim)
  c.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
  c.icon:SetTexture(e.icon)
  if c.icon.SetDesaturated then c.icon:SetDesaturated(e.state == "locked") end
  c.icon:SetAlpha(e.state == "locked" and (over and 0.75 or 0.45) or 1)
  c.tick:SetShown(e.state == "cleared")
end

local function createChip(head, screen, i)
  local c = CreateFrame("Button", nil, head)
  c:SetSize(CHIP, CHIP)
  c:SetPoint("TOPLEFT", head, "TOPLEFT", TEXT_X + (i - 1) * (CHIP + CHIP_GAP), -50)
  c.edge = c:CreateTexture(nil, "BACKGROUND")
  c.edge:SetAllPoints()
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetPoint("TOPLEFT", 1, -1)
  c.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.tick = c:CreateTexture(nil, "OVERLAY")
  c.tick:SetTexture(ns.OrbArt.Media("tick"))
  c.tick:SetSize(12, 12)
  c.tick:SetPoint("BOTTOMRIGHT", 3, -3)
  c.tick:SetVertexColor(0.45, 0.95, 0.4, 1)
  c:SetScript("OnEnter", function(self)
    self.over = true
    paintChip(self)
    local e = self.entry
    if not e then return end
    local body = { { STATE_TEXT[e.state] or "", e.state == "locked" and "bad" or (e.state == "open" and "goldBright" or "good") } }
    if e.state == "locked" then
      body[#body + 1] = { "Clear " .. (e.unlockedBy or "the dungeon before it") .. " to open it.", "dim" }
    end
    body[#body + 1] = { "Click to show its card.", "dim" }
    W.Tooltip.Show(self, e.name, body)
  end)
  c:SetScript("OnLeave", function(self)
    self.over = false
    paintChip(self)
    W.Tooltip.Hide()
  end)
  c:SetScript("OnHide", function(self) self.over = false end)
  c:SetScript("OnClick", function(self)
    if not self.entry then return end
    W.Sound("tab")
    W.Tooltip.Hide()
    screen:ShowCard(self.entry.key)
  end)
  c:Hide()
  return c
end

-- Builds a card row's header face (hidden until the row draws a header item).
function HU.createSectionHead(row, screen)
  local head = CreateFrame("Frame", nil, row)
  head:SetAllPoints(row)
  head:SetFrameLevel(row:GetFrameLevel() + 2)

  head.well = W.Panel(head, "inset")
  head.well:SetSize(52, 52)
  head.well:SetPoint("TOPLEFT", G, -G)
  head.icon = head.well:CreateTexture(nil, "ARTWORK")
  head.icon:SetPoint("TOPLEFT", 3, -3)
  head.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  head.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  head.title = W.Text(head, "header", nil, "gold")
  head.title:SetPoint("TOPLEFT", TEXT_X, -7)
  head.title:SetJustifyH("LEFT")
  if head.title.SetWordWrap then head.title:SetWordWrap(false) end

  head.summary = W.Text(head, "small", nil, "dim")
  head.summary:SetPoint("TOPLEFT", TEXT_X, -30)
  head.summary:SetJustifyH("LEFT")
  head.summary:SetWidth(TEXT_W)
  if head.summary.SetWordWrap then head.summary:SetWordWrap(false) end

  head.more = W.Text(head, "small", nil, "dim")

  head.fold = W.Button(head, {
    text = "Hide", width = FOLD_W, height = FOLD_H, font = "small",
    onClick = function()
      local id = head.section and head.section.section
      if id then screen:FoldSection(id, not head.section.folded) end
    end,
  })
  head.fold:SetPoint("TOPRIGHT", -G - 2, -8)

  head.chips = {}
  for i = 1, MAX_CHIPS do head.chips[i] = createChip(head, screen, i) end
  head:Hide()
  return head
end

-- A row shows either a dungeon card or a header. The card's own parts hide while the row is a header; when it is a card
-- again the header face hides and updateRow shows the rest of the card's parts as the card needs them.
function HU.setCardShown(row, on)
  for _, part in ipairs({ row.well, row.name, row.info, row.start }) do part:SetShown(on) end
  if row.head then row.head:SetShown(not on and row.head.section ~= nil) end
  if on then return end
  for _, part in ipairs({ row.mode, row.modText, row.stagesChip, row.evo, row.dropLabel, row.dropMore, row.state }) do
    part:Hide()
  end
  for _, m in ipairs(row.medals) do m:Hide() end
  for _, d in ipairs(row.drops) do d.icon:Hide(); d.text:Hide() end
end

-- Draws a header item (UI.Data.homeSection) on the row's header face.
function HU.updateSectionHead(row, s)
  row.key, row.def, row.stage, row.face = nil, nil, nil, nil
  W.StopAnimations(row)
  row.glow:SetAlpha(0)
  local head = row.head
  head.section = s
  HU.setCardShown(row, false)
  head.icon:SetTexture(s.icon)
  head.title:SetText(s.title .. "  " .. Theme.Paint("dim", fmtInt(s.total)))
  head.summary:SetText(s.summary)
  local what = s.section == "zone" and "zones" or "dungeons"
  head.fold:SetLabel(s.folded and "Show" or "Hide")
  head.fold:SetTip(s.folded and ("Show the " .. what) or ("Hide the " .. what), {
    s.folded and ("Puts the " .. what .. " back in the list.") or ("Folds the " .. what .. " away to shorten the list."),
    { "The icons below stay. Click one to show its card.", "dim" } })
  local n = #s.entries
  local shown = n
  if n > MAX_CHIPS then shown = MAX_CHIPS - 1 end
  for i, c in ipairs(head.chips) do
    c.entry = i <= shown and s.entries[i] or nil
    c:SetShown(c.entry ~= nil)
    paintChip(c)
  end
  head.more:SetShown(n > shown)
  if n > shown then
    head.more:SetText("+" .. fmtInt(n - shown))
    head.more:ClearAllPoints()
    head.more:SetPoint("LEFT", head.chips[shown], "RIGHT", CHIP_GAP + 2, 0)
  end
  W.TintPanel(row, "leatherDark")
  local bc = Theme.colors.borderDim
  row:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
  head:Show()
end

-- One "N more" tooltip line for a header that is off screen.
function HU.sectionLine(s)
  return { s.title .. ": " .. s.summary:gsub("^[^:]*: ", ""):gsub("%.$", "") .. (s.folded and " (hidden)" or ""), "gold" }
end

-- Screen methods: fold a section, and bring a card on screen (unfolding its section first).
function HU.addSectionMethods(f)
  function f:FoldSection(id, folded)
    UI.Data.setSectionFolded(id, folded)
    W.Sound("tab")
    self:Refresh()
  end

  function f:ShowCard(key)
    local D = UI.Data
    local id = D.sectionOf(key)
    if D.sectionFolded(id) then D.setSectionFolded(id, false) end
    if self.stagesOpen and self.CloseStages then self:CloseStages() end
    self:Refresh()
    local items = self.list.items
    for i = 1, #items do
      if D.dungeonKey(items[i]) == key then
        -- The card goes to the top of the list, or as near it as the end of the list allows.
        self.list:ScrollTo(i - 1)
        if self.Highlight then self:Highlight(key) end
        return
      end
    end
  end
end
