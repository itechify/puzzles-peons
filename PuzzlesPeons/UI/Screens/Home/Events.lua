local ADDON, ns = ...
-- Home screen: the holiday event (#73). While an event is live its banner shares the top row with the daily banner (#67:
-- the Continue banner's place, which both give back while a run is in progress): the daily on the left, the event on
-- the right, or the event alone across the row. The banner wears the festival's colours, a glow behind its icon and a few
-- twinkling sparks (looping alpha animations, no OnUpdate). Clicking it opens the event's panel over the dungeon list:
-- the festival's dates, the limited recruit, the gift, and its three stages with Start, what each pays this year, and
-- their best turns. The data is UI.Data.eventInfo (UI/Data/Events.lua, Core/Events.lua underneath).
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local INNER = HU.INNER
local LIST_H = HU.LIST_H
local BANNER_H = HU.BANNER_H
local fmtInt = ns.Util.fmtInt
local fmt = HU.fmt

local ICON = 24
local ROW_H, ROW_GAP = 40, 4
local TAB_H = 18 -- #102: the Lesser / Greater tabs over the stage rows
local BTN_W, BTN_H = 74, 24
local ROW_W = INNER - G * 2
-- The sparks on the banner: x as a share of its width, y from its centre, size, the twinkle's period.
local SPARKS = { { 0.6, 7, 9, 0.9 }, { 0.84, -8, 7, 1.3 }, { 0.76, 6, 8, 1.1 }, { 0.93, 7, 6, 1.6 }, { 0.5, -9, 6, 1.45 } }

local function col(info, key, k)
  local c = info and info.colors and info.colors[key] or Theme.colors.gold
  k = k or 1
  return { c[1] * k, c[2] * k, c[3] * k }
end

-- A soft tint of a festival colour toward white, for text on the dark fills.
local function light(c) return { c[1] * 0.55 + 0.45, c[2] * 0.55 + 0.45, c[3] * 0.55 + 0.45 } end

local function hex(c)
  return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

------------------------------------------------------------------------ the banner

-- Lays out a top-row banner's two texts (the daily's and the event's): across the whole row, the name on the left and
-- the time left on the right; at half the row (the two banners side by side), the name on top and the time left under
-- it. Returns the width the name may take.
function HU.layoutBannerText(b, width, icon)
  local compact = width < INNER * 0.8
  b.title:ClearAllPoints()
  b.left:ClearAllPoints()
  if compact then
    b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 7, 3)
    b.left:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -1)
    b.left:SetJustifyH("LEFT")
    return width - 10 - icon - 7 - 10 - 9 - 6, true
  end
  b.title:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
  b.left:SetPoint("RIGHT", b.arrow, "LEFT", -6, 0)
  b.left:SetJustifyH("RIGHT")
  return width - 10 - icon - 7 - 10 - 9 - 6 - (b.left:GetStringWidth() or 60) - 8, false
end

local function bannerTip(info)
  local D = UI.Data
  local body = {}
  if info.blurb then body[#body + 1] = { info.blurb, "dim" } end
  body[#body + 1] = { info.dateRange .. ". " .. D.eventLeft(info) .. ".", "text" }
  if info.recruit then
    body[#body + 1] = { "Limited recruit: " .. info.recruit.name .. (info.recruit.owned and " (yours)" or "") .. ".", "goldBright" }
  end
  if info.candlesLeft > 0 then
    body[#body + 1] = { ns.Describe.candles(info.candlesLeft) .. " still to win this year.", "goldBright" }
  else
    body[#body + 1] = { "Every Candle won this year. The gift still comes with every win.", "good" }
  end
  if not info.open then body[#body + 1] = { "Opens when you clear " .. info.gateName .. ".", "bad" } end
  -- #94: two festivals can run together; the panel switches between them.
  if info.others and info.others[1] then
    body[#body + 1] = { "Also on: " .. info.others[1].title .. ". Open the stages to switch.", "goldBright" }
  end
  body[#body + 1] = { "Click to see the stages.", "dim" }
  return info.title, body
end

local function paintBanner(b)
  local info = b.info
  if not info then return end
  local over = b.over or b.lit
  local main, accent = col(info, "main"), col(info, "accent")
  local k = info.open and (b.over and 0.46 or 0.36) or (b.over and 0.26 or 0.2)
  b.bg:SetColorTexture(main[1] * k + 0.04, main[2] * k + 0.03, main[3] * k + 0.03, 0.97)
  b.band:SetColorTexture(accent[1] * k, accent[2] * k, accent[3] * k, 0.9)
  b.bandEdge:SetColorTexture(accent[1] * 0.6 + 0.4, accent[2] * 0.6 + 0.4, accent[3] * 0.6 + 0.4, info.open and 0.9 or 0.4)
  b.ribbonTop:SetColorTexture(accent[1], accent[2], accent[3], info.open and 0.85 or 0.4)
  b.ribbonBottom:SetColorTexture(accent[1], accent[2], accent[3], info.open and 0.85 or 0.4)
  local e = over and Theme.colors.goldBright or Theme.colors.borderBright
  b:SetBackdropBorderColor(e[1], e[2], e[3], 1)
  local g = col(info, "glow")
  b.halo:SetVertexColor(g[1], g[2], g[3], info.open and (b.over and 0.9 or 0.65) or 0.25)
  b.arrow:SetVertexColor(1, 0.85, 0.3, 1)
end

local function createBanner(screen)
  local b = CreateFrame("Button", nil, screen, "BackdropTemplate")
  b:SetSize(INNER, BANNER_H)
  Theme.ApplyBackdrop(b, "frame")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetPoint("TOPLEFT", 3, -3)
  b.bg:SetPoint("BOTTOMRIGHT", -3, 3)
  -- The festival's second colour as a band along the right part of the banner.
  b.band = b:CreateTexture(nil, "BACKGROUND", nil, 1)
  b.band:SetPoint("TOPRIGHT", -3, -3)
  b.band:SetPoint("BOTTOMRIGHT", -3, 3)
  b.bandEdge = b:CreateTexture(nil, "BORDER", nil, 2)
  b.bandEdge:SetPoint("TOPRIGHT", b.band, "TOPLEFT", 0, 0)
  b.bandEdge:SetPoint("BOTTOMRIGHT", b.band, "BOTTOMLEFT", 0, 0)
  b.bandEdge:SetWidth(2)
  -- A ribbon edge: thin accent lines inside the frame, top and bottom.
  b.ribbonTop = b:CreateTexture(nil, "BORDER")
  b.ribbonTop:SetPoint("TOPLEFT", 4, -4)
  b.ribbonTop:SetPoint("TOPRIGHT", -4, -4)
  b.ribbonTop:SetHeight(1)
  b.ribbonBottom = b:CreateTexture(nil, "BORDER")
  b.ribbonBottom:SetPoint("BOTTOMLEFT", 4, 4)
  b.ribbonBottom:SetPoint("BOTTOMRIGHT", -4, 4)
  b.ribbonBottom:SetHeight(1)

  b.halo = b:CreateTexture(nil, "BORDER", nil, 1)
  b.halo:SetTexture(ns.OrbArt.Media("glow"))
  b.halo:SetBlendMode("ADD")
  b.halo:SetSize(ICON * 2.4, ICON * 2.4)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(ICON, ICON)
  b.icon:SetPoint("LEFT", 10, 0)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.halo:SetPoint("CENTER", b.icon, "CENTER", 0, 0)
  if b.halo.CreateAnimationGroup then
    local ag = b.halo:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.55)
    a:SetToAlpha(1)
    a:SetDuration(1.4)
    ag:SetLooping("BOUNCE")
    b.haloAnim = ag
  end

  b.sparks = {}
  for i, s in ipairs(SPARKS) do
    local t = b:CreateTexture(nil, "ARTWORK", nil, 1)
    t:SetTexture(ns.OrbArt.Media("spark"))
    t:SetBlendMode("ADD")
    t:SetSize(s[3], s[3])
    if t.CreateAnimationGroup then
      local ag = t:CreateAnimationGroup()
      local a = ag:CreateAnimation("Alpha")
      a:SetFromAlpha(0.1)
      a:SetToAlpha(1)
      a:SetDuration(s[4])
      ag:SetLooping("BOUNCE")
      t.anim = ag
    end
    b.sparks[i] = t
  end

  -- #94: "+1" over the icon while a second festival is live.
  b.more = W.Text(b, "small", nil, "goldBright")
  b.more:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 5, -3)
  b.more:SetJustifyH("RIGHT")
  b.more:SetDrawLayer("OVERLAY", 3)

  b.title = W.Text(b, "highlight", nil, "white")
  b.title:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
  b.title:SetJustifyH("LEFT")
  if b.title.SetWordWrap then b.title:SetWordWrap(false) end

  b.arrow = b:CreateTexture(nil, "ARTWORK", nil, 2)
  b.arrow:SetTexture(ns.OrbArt.Media("chevron"))
  b.arrow:SetSize(9, 9)
  b.arrow:SetPoint("RIGHT", -10, 0)
  b.left = W.Text(b, "small", nil, "text")
  b.left:SetPoint("RIGHT", b.arrow, "LEFT", -6, 0)
  b.left:SetJustifyH("RIGHT")

  b:SetScript("OnEnter", function(self)
    self.over = true
    paintBanner(self)
    if self.info then W.Tooltip.Show(self, bannerTip(self.info)) end
  end)
  b:SetScript("OnLeave", function(self)
    self.over = false
    paintBanner(self)
    W.Tooltip.Hide()
  end)
  b:SetScript("OnClick", function()
    W.Sound("tab")
    W.Tooltip.Hide()
    screen:ToggleEvent()
  end)
  b.screen = screen
  b:SetScript("OnHide", function(self)
    self.over = false
    self.gen = (self.gen or 0) + 1
    if self.haloAnim then self.haloAnim:Stop() end
    for _, s in ipairs(self.sparks) do if s.anim then s.anim:Stop() end end
  end)
  b:Hide()
  return b
end

-- Wakes the banner at the daily reset: the time left changes there, and the event may end. One timer at a time.
local function scheduleTick(b)
  b.gen = (b.gen or 0) + 1
  local gen = b.gen
  if not (C_Timer and C_Timer.After and b.info) then return end
  local left = tonumber(b.info.left) or 0
  -- On its last day the banner counts minutes, like the daily's; before that it changes once a day.
  local wait = b.info.daysLeft >= 1 and ((left % 86400) + 1) or ((left % 60) + 0.5)
  C_Timer.After(math.max(1, wait), function()
    if b.gen ~= gen or not b:IsVisible() then return end
    W.Safe(function() b.screen:Refresh() end)
  end)
end

local function sparkle(b, on)
  local w = b:GetWidth() or INNER
  for i, s in ipairs(b.sparks) do
    local spec = SPARKS[i]
    s:ClearAllPoints()
    s:SetPoint("CENTER", b, "LEFT", math.floor(w * spec[1]), spec[2])
    -- A narrow banner (beside the daily's) keeps the sparks clear of its text: only the ones over the band.
    local show = on and (w >= INNER * 0.8 or spec[1] >= 0.8)
    s:SetShown(show)
    if s.anim then if show then s.anim:Play() else s.anim:Stop() end end
  end
  if b.haloAnim then if on then b.haloAnim:Play() else b.haloAnim:Stop() end end
end

-- #103: a short form that reads as cut off on a narrow banner ("Pilgrim's") gets a fuller one. Content keeps its own
-- `short` (Content/Events2.lua); the banner and the panel's switch read the name through here.
local SHORT_NAMES = { pilgrims_bounty = "Pilgrim's Bounty" }
local function shortName(key, short)
  return SHORT_NAMES[key] or short
end

local function updateBanner(b, info, open, width)
  local D = UI.Data
  b.info = info
  b.lit = open
  b:SetWidth(width)
  -- The second colour's band: past the name and the time left (half the row: past the time under the name).
  b.band:SetWidth(math.floor(width * (width < INNER * 0.8 and 0.22 or 0.3)))
  b.icon:SetTexture(info.icon)
  if b.icon.SetDesaturated then b.icon:SetDesaturated(not info.open) end
  local name = Theme.Paint(info.open and light(col(info, "glow")) or "dim", width < INNER * 0.8 and shortName(info.key, info.short) or info.title)
  local tail
  if not info.open then
    tail = Theme.Paint("dim", "opens after " .. info.gateName)
  elseif info.candlesLeft > 0 then
    tail = Theme.Paint("goldBright", ns.Describe.candles(info.candlesLeft) .. " to win")
  else
    tail = Theme.Paint("goldBright", info.prize or "")
  end
  b.left:SetText(D.eventLeft(info))
  local extra = info.others and #info.others or 0
  b.more:SetText(extra > 0 and ("+" .. ns.Util.fmtInt(extra)) or "")
  local room, compact = HU.layoutBannerText(b, width, ICON)
  -- Wave 10: the stacked (compact) name rises into the top ribbon line, so a half or third banner drops the ribbon.
  b.ribbonTop:SetShown(not compact)
  b.ribbonBottom:SetShown(not compact)
  local tries = compact and { name } or { name .. "    " .. tail, name .. "  " .. tail, name }
  for i = 1, #tries do
    b.title:SetText(tries[i])
    if (b.title:GetStringWidth() or 0) <= room then break end
  end
  b.title:SetWidth(room)
  if b.arrow.SetRotation then b.arrow:SetRotation(open and math.pi / 2 or -math.pi / 2) end
  paintBanner(b)
  sparkle(b, info.open)
  scheduleTick(b)
end

------------------------------------------------------------------------ the panel

-- One stage's line: floors and level, then what it pays this year.
local function stageDetail(s, info)
  local base = fmtInt(s.floors) .. " floors    Lv " .. fmtInt(s.recommended)
  local state
  if not s.open then
    state = Theme.Paint("dim", s.index == 1 and ("Clear " .. (info.tierGateName or info.gateName) .. " first") or "Win the stage before it")
    return { state .. "    " .. Theme.Paint("dim", "Lv " .. fmtInt(s.recommended)), state }
  elseif s.greater then
    -- #102: the Greater tier pays no Candles: its first clear's gold, then the best turns.
    local fc = s.rewards and s.rewards.firstClearGold
    if not s.cleared and fc then
      state = Theme.Paint("goldBright", "First win: " .. fmt(fc) .. " gold")
    else
      state = Theme.Paint("good", s.best and ("Best: " .. fmtInt(s.best) .. " turns") or "Cleared")
    end
  elseif not s.wonThisYear then
    state = Theme.Paint("goldBright", "This year: " .. ns.Describe.candles(s.candles))
  else
    state = Theme.Paint("good", s.best and ("Best: " .. fmtInt(s.best) .. " turns") or "Won this year")
  end
  return { base .. "    " .. state, fmtInt(s.floors) .. " floors    " .. state, state }
end

local function stageTip(row)
  local s, info = row.stage, row.info
  if not (s and info) then return nil end
  local lines = {}
  if s.blurb then lines[#lines + 1] = { s.blurb, "dim" } end
  local rw = s.rewards or {}
  local length = fmtInt(s.floors) .. " floors, ending in " .. (s.boss or "a boss") .. "."
  if rw.floorXp or rw.floorGold then length = length .. " Each floor: " .. fmt(rw.floorXp) .. " XP, " .. fmt(rw.floorGold) .. " gold." end
  lines[#lines + 1] = length
  local teamLevel, members = UI.Data.teamLevel()
  if members > 0 then
    local ok = teamLevel >= s.recommended
    lines[#lines + 1] = { "Recommended level " .. fmtInt(s.recommended) .. ". Your team averages level " .. fmtInt(teamLevel) .. ".",
      ok and "dim" or (teamLevel >= s.recommended - 2 and "warn" or "bad") }
  end
  if not s.wonThisYear and (s.candles or 0) > 0 then
    lines[#lines + 1] = { "First win this year: " .. ns.Describe.candles(s.candles) .. ". The festival pays it again next year.", "good" }
  end
  if s.greater then lines[#lines + 1] = { "The Greater tier pays no Candles. Its Lesser tier does.", "dim" } end -- #102
  if not s.cleared and (rw.firstClearXp or rw.firstClearGold) then
    lines[#lines + 1] = { "First clear bonus: " .. fmt(rw.firstClearXp) .. " XP, " .. fmt(rw.firstClearGold) .. " gold.", "good" }
  end
  if s.main and info.recruit then
    local lv = s.greater and info.greater and info.greater.recruitLevel -- #102
    lines[#lines + 1] = { s.boss .. " brings " .. info.recruit.name .. " on your first win here" ..
      (lv and (", at level " .. fmtInt(lv) .. ".") or "."), "goldBright" }
  end
  if info.gift then lines[#lines + 1] = { "Every win: a " .. info.gift.name .. ".", "goldBright" } end
  if s.clears > 0 then
    local text = "Cleared " .. fmtInt(s.clears) .. (s.clears == 1 and " time." or " times.")
    if s.best then text = text .. " Best: " .. fmtInt(s.best) .. " turns." end
    lines[#lines + 1] = { text, "good" }
  end
  return info.title .. ": " .. s.name, lines
end

local function createRow(panel, screen)
  local row = W.Panel(panel, "inset")
  row:SetSize(ROW_W, ROW_H)
  row.badge = W.Panel(row, "leather")
  row.badge:SetSize(104, 22)
  row.badge:SetPoint("LEFT", 8, 0)
  row.name = W.Text(row.badge, "small", nil, "gold")
  row.name:SetPoint("CENTER", 0, 0)
  row.name:SetWidth(98)
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end
  row.tick = row:CreateTexture(nil, "OVERLAY")
  row.tick:SetSize(14, 14)
  row.tick:SetPoint("CENTER", row.badge, "TOPLEFT", 2, -2)
  row.tick:SetTexture(ns.OrbArt.Media("tick"))
  row.detail = W.Text(row, "small", nil, "text")
  row.detail:SetPoint("LEFT", row.badge, "RIGHT", 8, 0)
  row.detail:SetJustifyH("LEFT")
  row.detail:SetWidth(ROW_W - 8 - 104 - 8 - BTN_W - 14)
  if row.detail.SetWordWrap then row.detail:SetWordWrap(false) end
  row.start = W.Button(row, {
    text = "Start", width = BTN_W, height = BTN_H, font = "small", -- the style: updateRow (#108)
    onClick = function() if row.stage then screen:StartEvent(row.stage.stage) end end,
    onBlocked = function(_, reason) if reason then screen.message:Say(reason) end end,
  })
  row.start:SetPoint("RIGHT", -8, 0)
  W.Tooltip.Attach(row, function(self) return stageTip(self) end)
  return row
end

-- primary (#108): this row has the panel's one main button.
local function updateRow(row, s, info, run, primary)
  row.stage, row.info = s, info
  row.name:SetText(s.name)
  Theme.SetColor(row.name, s.open and "gold" or "dim")
  W.TintPanel(row.badge, s.open and "leather" or "leatherDark")
  row.tick:SetShown(s.wonThisYear == true)
  local tries = stageDetail(s, info)
  for i = 1, #tries do
    row.detail:SetText(tries[i])
    if (row.detail:GetStringWidth() or 0) <= row.detail:GetWidth() then break end
  end
  Theme.SetColor(row.detail, s.open and "text" or "dim")
  local bc = s.open and Theme.colors.border or Theme.colors.borderDim
  row:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
  row.start:SetTip("Start " .. s.name, { "Begins a run with your current team. You can leave at any time and come back to the same turn." })
  if not s.open then
    row.start:SetLabel("Locked")
    row.start:SetOn(false, s.index == 1 and ("Clear " .. (info.tierGateName or info.gateName) .. " first.") or "Win the stage before it first.")
  elseif run then
    local own = run.key == info.dungeon and (run.stage or nil) == s.stage
    row.start:SetLabel(own and "In progress" or "In a run")
    row.start:SetOn(false, own and ("Your run is waiting on floor " .. fmtInt(run.floor) .. ". Continue run takes you back.") or
      ("Finish or abandon your current run first (" .. run.title .. ")."))
  else
    row.start:SetLabel(s.cleared and "Replay" or "Start")
    row.start:SetOn(true)
  end
  row.start:SetStyle(primary and "primary" or "default")
end

local function createPanel(screen)
  local p = W.Panel(screen, "leather")
  p:SetSize(INNER, LIST_H)
  p:SetFrameLevel(screen.list:GetFrameLevel() + 10)
  p:EnableMouse(true)
  if p.EnableMouseWheel then
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function() end)
  end
  -- The festival's colour washes the top of the panel, under the header.
  p.wash = p:CreateTexture(nil, "BACKGROUND", nil, 1)
  p.wash:SetPoint("TOPLEFT", 3, -3)
  p.wash:SetPoint("TOPRIGHT", -3, -3)
  p.wash:SetHeight(46)
  p.washLine = p:CreateTexture(nil, "BORDER")
  p.washLine:SetPoint("TOPLEFT", p.wash, "BOTTOMLEFT", 0, 0)
  p.washLine:SetPoint("TOPRIGHT", p.wash, "BOTTOMRIGHT", 0, 0)
  p.washLine:SetHeight(1)

  local well = W.Panel(p, "inset")
  well:SetSize(38, 38)
  well:SetPoint("TOPLEFT", G, -G + 2)
  p.well = well
  p.icon = well:CreateTexture(nil, "ARTWORK")
  p.icon:SetPoint("TOPLEFT", 3, -3)
  p.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  p.name = W.Text(p, "header", nil, "gold")
  p.name:SetPoint("TOPLEFT", G + 38 + 8, -6)
  p.name:SetJustifyH("LEFT")
  if p.name.SetWordWrap then p.name:SetWordWrap(false) end
  p.left = W.Text(p, "small", nil, "text")
  p.left:SetPoint("TOPLEFT", G + 38 + 8, -27)
  p.left:SetJustifyH("LEFT")

  p.close = W.Button(p, {
    -- #82: "Back", not "Dungeons": the nav button, the screen title and the section header already say that.
    text = "Back", width = 84, height = 20, font = "small",
    tooltip = "Back to the dungeons", tooltipBody = "Closes this panel. The banner above opens it again.",
    onClick = function() screen:CloseEvent() end,
  })
  p.close:SetPoint("TOPRIGHT", -G, -G + 2)

  -- #94: while a second festival is live, a button under Back switches the panel to it.
  p.other = W.Button(p, {
    text = "", width = 140, height = 18, font = "small",
    tooltip = "Switch festival", tooltipBody = "Two festivals are on at once. This shows the other one.",
    onClick = function() screen:NextEvent() end,
  })
  p.other:SetPoint("TOPRIGHT", -G, -G - 20)
  p.other:Hide()

  -- The limited recruit: its portrait in a gold-edged well, and what it is.
  p.recruitWell = W.Panel(p, "inset")
  p.recruitWell:SetSize(34, 34)
  p.recruitIcon = p.recruitWell:CreateTexture(nil, "ARTWORK")
  p.recruitIcon:SetPoint("TOPLEFT", 3, -3)
  p.recruitIcon:SetPoint("BOTTOMRIGHT", -3, 3)
  p.recruitIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  p.recruitTick = p.recruitWell:CreateTexture(nil, "OVERLAY")
  p.recruitTick:SetSize(14, 14)
  p.recruitTick:SetPoint("BOTTOMRIGHT", 4, -4)
  p.recruitTick:SetTexture(ns.OrbArt.Media("tick"))
  p.recruitText = W.TextBlock(p, "small", INNER - G * 2 - 44, nil, "text")
  p.recruitText:SetPoint("LEFT", p.recruitWell, "RIGHT", 8, 0)
  p.recruitWell:EnableMouse(true)
  W.Tooltip.Attach(p.recruitWell, function()
    local info = p.info
    local r = info and info.recruit
    if not r then return nil end
    local c = ns.Creatures[r.key]
    return r.name, { { c and c.flavor or "", "dim" },
      { "Limited: it only comes with " .. info.title .. ", and comes back with it every year.", "goldBright" } }
  end)

  p.giftIcon = p:CreateTexture(nil, "ARTWORK")
  p.giftIcon:SetSize(16, 16)
  p.giftIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  p.gift = W.Text(p, "small", nil, "goldBright")
  p.gift:SetJustifyH("LEFT")
  p.gift:SetPoint("LEFT", p.giftIcon, "RIGHT", 5, 0)
  p.gift:SetWidth(INNER - G * 2 - 26)
  if p.gift.SetWordWrap then p.gift:SetWordWrap(false) end

  -- #102: the tier tabs, Lesser and Greater, over the stage rows (Home/Events.lua's only tier control).
  local tabW = math.floor((ROW_W - 4) / 2)
  p.tabs = {}
  for i, tier in ipairs({ "lesser", "greater" }) do
    local tab = W.Button(p, { text = "", width = tabW, height = TAB_H, font = "small", style = "quiet",
      onClick = function() screen:EventTier(tier) end })
    tab.tier = tier
    p.tabs[i] = tab
  end
  p.rows = { createRow(p, screen), createRow(p, screen), createRow(p, screen) }
  p:Hide()
  UI.PushOverlay(function() screen:CloseEvent() end, p) -- Esc closes it first (MainFrame's overlay stack)
  return p
end

-- #102: the tabs' labels, tips and the one selected. Returns the height they take (0 without a Greater tier).
local function layoutTabs(p, info, y)
  local g = info.greater
  for _, tab in ipairs(p.tabs) do tab:SetShown(g ~= nil) end
  if not g then return 0 end
  local lesser, greater = p.tabs[1], p.tabs[2]
  lesser:ClearAllPoints()
  lesser:SetPoint("TOPLEFT", G, y)
  greater:ClearAllPoints()
  greater:SetPoint("LEFT", lesser, "RIGHT", 4, 0)
  local lo = ns.Stages.list(ns.EventDefs[info.key].dungeon)
  lesser:SetLabel("Lesser   Lv " .. fmtInt(lo[1] and lo[1].recommended or 1) .. " to " .. fmtInt(lo[#lo] and lo[#lo].recommended or 1))
  greater:SetLabel((g.open and "Greater   Lv " or "Greater   Locked, Lv ") .. fmtInt(g.from) .. " to " .. fmtInt(g.to))
  lesser:SetSelected(info.tier == "lesser")
  greater:SetSelected(info.tier == "greater")
  lesser:SetTip("Lesser tier", { "The festival's stages at levels " .. fmtInt(lo[1] and lo[1].recommended or 1) .. " to " ..
    fmtInt(lo[#lo] and lo[#lo].recommended or 1) .. ".", { "Each stage's first win of the year pays its Candles.", "goldBright" } })
  local body = { "The same stages for a stronger team, at levels " .. fmtInt(g.from) .. " to " .. fmtInt(g.to) .. ".",
    { "More XP and gold, and " .. fmtInt(g.giftMult or 1) .. " times the gold in the gift. No Candles.", "goldBright" } }
  if g.recruitLevel then body[#body + 1] = { "The recruit won here joins at level " .. fmtInt(g.recruitLevel) .. ".", "goldBright" } end
  if not g.open then body[#body + 1] = { "Opens when you clear " .. g.gateName .. ".", "bad" } end
  greater:SetTip("Greater tier", body)
  return TAB_H + ROW_GAP
end

-- "Oct 18 to Nov 1. 6 days left."
local function leftLine(info)
  return info.dateRange .. ". " .. UI.Data.eventLeft(info) .. "."
end

local function refreshPanel(screen, info)
  local p = screen.eventPanel
  if not p then return end
  local D = UI.Data
  local run = D.run()
  p.info = info
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", screen.list, "TOPLEFT", 0, 0)
  local main, accent = col(info, "main", 0.42), col(info, "accent")
  p.wash:SetColorTexture(main[1], main[2], main[3], 0.85)
  p.washLine:SetColorTexture(accent[1], accent[2], accent[3], 0.9)
  p.icon:SetTexture(info.icon)
  p.well:SetBackdropBorderColor(accent[1], accent[2], accent[3], 1)
  p.name:SetText(info.title)
  local g = light(col(info, "glow"))
  p.name:SetTextColor(g[1], g[2], g[3])
  p.name:SetWidth(INNER - G * 2 - 46 - 90)
  p.left:SetText(leftLine(info))
  local other = info.others and info.others[1] or nil
  if other then
    p.other:SetLabel("Also: " .. shortName(other.key, other.short))
    p.other:SetTip("Switch festival", { other.title .. " is on too. Click to see its stages." })
    p.other:Show()
  else
    p.other:Hide()
  end
  local y = -54
  if info.recruit then
    p.recruitWell:ClearAllPoints()
    p.recruitWell:SetPoint("TOPLEFT", G, y)
    p.recruitIcon:SetTexture(info.recruit.icon)
    local ac = Theme.AttrColor(info.recruit.attr or "")
    p.recruitWell:SetBackdropBorderColor(ac[1], ac[2], ac[3], 1)
    p.recruitTick:SetShown(info.recruit.owned)
    local text = hex(g) .. info.recruit.name .. "|r, this festival's recruit. "
    local boss = info.stages[#info.stages].boss or "The boss"
    local lv = info.tier == "greater" and info.greater and info.greater.recruitLevel -- #102
    text = text .. (info.recruit.owned and "Yours already. More copies raise its skill." or
      (lv and (boss .. " brings it here at level " .. fmtInt(lv) .. ".") or (boss .. " brings it on your first win of the last stage.")))
    p.recruitText:SetText(text)
    p.recruitText:SetHeight(W.TextHeight(p.recruitText, 2))
    p.recruitWell:Show()
    y = y - 34 - 6
  else
    p.recruitWell:Hide()
  end
  p.giftIcon:SetTexture(info.gift and info.gift.icon or info.icon)
  p.giftIcon:ClearAllPoints()
  p.giftIcon:SetPoint("TOPLEFT", G + 2, y)
  p.gift:SetText(D.eventGiftLine(info))
  y = y - 16 - 6
  y = y - layoutTabs(p, info, y) -- #102
  local room = (LIST_H - G) + y
  local rowH = math.min(ROW_H, math.floor((room - ROW_GAP * (#p.rows - 1)) / #p.rows))
  -- #108 (audit F1): one main button, on the first open stage not cleared yet; Replay is never it.
  local primary
  for i = 1, #p.rows do
    local s = info.stages[i]
    if not primary and not run and s and s.open and not s.cleared then primary = i end
  end
  for i, row in ipairs(p.rows) do
    local s = info.stages[i]
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", G, y)
    row:SetHeight(rowH)
    if s then
      updateRow(row, s, info, run, i == primary)
      row:Show()
    else
      row:Hide()
    end
    y = y - rowH - ROW_GAP
  end
  p:Show()
end

------------------------------------------------------------------------ screen methods

-- The screen's event methods: EventInfo(), RefreshEvent(y, info, x, width), OpenEvent(), CloseEvent(), ToggleEvent(),
-- StartEvent(stageKey). Screen.lua calls EventInfo and RefreshEvent from Refresh.
function HU.addEventMethods(f)
  f.eventBanner = createBanner(f)

  -- The event the banner shows, or nil when it hides (no clock, no starter, no event today, Elwynn not cleared yet).
  -- #102: self.eventTier picks the tier the panel shows.
  -- #103: and until the event opens (Events.GATE, Westfall): no locked banner on a new player's Home, as #81 did for the
  -- daily. The banner arrives with the event's first open Home. info.open is the Lesser tier's gate for either tier.
  function f:EventInfo()
    local info = UI.Data.eventInfo and UI.Data.eventInfo(nil, self.eventKey, self.eventTier) or nil
    if info and info.shown and info.open then return info end
    return nil
  end

  -- #94: the other live festival (when two run together) takes the banner and the panel.
  function f:NextEvent()
    local info = self:EventInfo()
    local other = info and info.others and info.others[1] or nil
    if not other then return end
    W.Sound("tab")
    self.eventKey = other.key
    self:Refresh()
  end

  -- y: the banner row (the Continue banner's place), or nil to hide it. x, width: its share of the row.
  function f:RefreshEvent(y, info, x, width)
    local b = self.eventBanner
    if not (y and info) then
      b:Hide()
      if self.eventOpen then self:CloseEvent(true) end
      return
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self, "TOPLEFT", x or G, y)
    updateBanner(b, info, self.eventOpen == true, width or INNER)
    b:Show()
    if self.eventOpen and (self.stagesOpen or self.dailyOpen) then self:CloseEvent(true) end
    if self.eventOpen then refreshPanel(self, info) elseif self.eventPanel then self.eventPanel:Hide() end
  end

  function f:OpenEvent()
    local info = self:EventInfo()
    if not info then return end
    if self.CloseStages then self:CloseStages() end
    if self.CloseDaily then self:CloseDaily(true) end
    if not self.eventPanel then self.eventPanel = createPanel(self) end
    self.eventOpen = true
    self:Refresh()
  end

  -- quiet: from a refresh (the caller repaints).
  function f:CloseEvent(quiet)
    if not self.eventOpen then return end
    self.eventOpen = nil
    if self.eventPanel then self.eventPanel:Hide() end
    if not quiet then self:Refresh() end
  end

  -- #102: shows a tier's stages in the panel.
  function f:EventTier(tier)
    if self.eventTier == tier or (tier == "lesser" and not self.eventTier) then return end
    W.Sound("tab")
    self.eventTier = tier ~= "lesser" and tier or nil
    self:Refresh()
  end

  function f:ToggleEvent()
    if self.eventOpen then self:CloseEvent() else self:OpenEvent() end
  end

  function f:StartEvent(stageKey)
    local D = UI.Data
    local info = self:EventInfo()
    if not info then return end
    -- #82: the helper question first, when it is due (Home/Helpers.lua).
    self:WithHelper(function()
      local run, reason = D.startEvent(info.dungeon, stageKey)
      if run then
        self:CloseEvent(true)
        UI.Show("battle")
      else
        self.message:Say(reason)
        W.Sound("error")
        self:Refresh()
      end
    end)
  end
end
