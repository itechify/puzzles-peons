local ADDON, ns = ...
-- Home screen: today's daily dungeon (#67). A banner at the top of Home (the Continue banner's place, which it gives
-- back while a run is in progress) names the day's daily, what it is for and the time left to the daily reset.
-- Clicking it opens the daily's panel over the dungeon list: its two tiers (Lesser and Greater) with Start, what the day
-- drops, and the week's schedule. The banner counts down by itself and changes at the reset. The data is
-- UI.Data.daily (UI/Data/Daily.lua, Core/Daily.lua underneath).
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
local BTN_W, BTN_H = 74, 24
local ROW_W = INNER - G * 2
local DAY_W = math.floor(ROW_W / 7)

-- The daily's colour: its element's orb colour, the Vault's gold.
local function tint(info)
  if info and info.kind == "gold" then return Theme.colors.goldBright end
  return Theme.AttrColor(info and info.element or "")
end

-- Mixes a colour toward black (k = 0) or keeps it (k = 1).
local function shade(c, k) return { c[1] * k, c[2] * k, c[3] * k } end

------------------------------------------------------------------------ the banner

local function bannerTip(info)
  local D = UI.Data
  local body = {}
  if info.blurb and info.blurb ~= "" then body[#body + 1] = { info.blurb, "dim" } end
  if info.essence then
    body[#body + 1] = { "Drops " .. D.dailyPrize(info) .. " on most floors.", "goldBright" }
  elseif info.kind == "gold" then
    body[#body + 1] = { "The goblins pay out lots of gold and never strike back.", "goldBright" }
  elseif info.kind == "xp" then
    body[#body + 1] = { "Your creatures earn " .. (info.xpMult == 3 and "triple" or "double") .. " XP here.", "goldBright" }
    -- #87: the day's tome, once a day, on the Greater tier.
    if info.tome then
      body[#body + 1] = { "The Greater tier's first win of the day also pays a " .. info.tome.name .. (info.tome.locked and " (from Adventurer Rank " .. fmtInt(ns.Tomes.OPEN_RANK) .. ")." or info.tome.taken and " (taken today)." or "."), "goldBright" }
    end
  end
  for _, t in ipairs(info.tiers) do
    local line = t.name .. ": level " .. fmtInt(t.recommended) .. ", " .. fmtInt(t.floors) .. " floors"
    if not t.open then line = line .. ". Opens when you clear " .. (t.gateName or "more dungeons") .. "." else line = line .. "." end
    body[#body + 1] = { line, t.open and "text" or "dim" }
  end
  body[#body + 1] = { "Leaves at the daily reset, in " .. D.dailyLeft(info.left) .. ".", "dim" }
  body[#body + 1] = { "Click to see the tiers and the week.", "dim" }
  return info.title, body
end

local function paintBanner(b)
  local info = b.info
  local c = tint(info)
  local open = info and info.open
  local k = b.over and 0.42 or 0.30
  if not open then k = b.over and 0.26 or 0.18 end
  local f = shade(c, k)
  b.bg:SetColorTexture(f[1] + 0.05, f[2] + 0.04, f[3] + 0.03, 0.96)
  local e = (b.over or b.lit) and Theme.colors.borderBright or Theme.colors.border
  b:SetBackdropBorderColor(e[1], e[2], e[3], 1)
  b.accent:SetColorTexture(c[1], c[2], c[3], open and 1 or 0.5)
  b.arrow:SetVertexColor(1, 0.85, 0.3, 1)
end

local function createBanner(screen)
  local b = CreateFrame("Button", nil, screen, "BackdropTemplate")
  b:SetSize(INNER, BANNER_H)
  Theme.ApplyBackdrop(b, "frame")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetPoint("TOPLEFT", 3, -3)
  b.bg:SetPoint("BOTTOMRIGHT", -3, 3)
  b.accent = b:CreateTexture(nil, "BORDER")
  b.accent:SetPoint("TOPLEFT", 3, -3)
  b.accent:SetPoint("BOTTOMLEFT", 3, 3)
  b.accent:SetWidth(3)

  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(ICON, ICON)
  b.icon:SetPoint("LEFT", 10, 0)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  b.title = W.Text(b, "highlight", nil, "white")
  b.title:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
  b.title:SetJustifyH("LEFT")
  if b.title.SetWordWrap then b.title:SetWordWrap(false) end

  b.arrow = b:CreateTexture(nil, "ARTWORK")
  b.arrow:SetTexture(ns.OrbArt.Media("chevron"))
  b.arrow:SetSize(9, 9)
  b.arrow:SetPoint("RIGHT", -10, 0)
  b.left = W.Text(b, "small", nil, "dim")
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
    screen:ToggleDaily()
  end)
  b.screen = screen
  -- The countdown has no OnUpdate (an idle Home runs none): a timer wakes it when the shown minute runs out
  -- (scheduleTick), and the reset brings the next daily (a full Refresh). Hiding the banner drops the timer.
  b:SetScript("OnHide", function(self)
    self.over = false
    self.gen = (self.gen or 0) + 1
  end)
  b:Hide()
  return b
end

-- Wakes the banner when the minute it shows runs out: it updates the time left, or at the reset refreshes the screen
-- (the next daily). One timer at a time; a newer one or hiding the banner (gen) drops the old one.
local function scheduleTick(b)
  b.gen = (b.gen or 0) + 1
  local gen = b.gen
  if not (C_Timer and C_Timer.After and b.info) then return end
  local wait = math.max(1, ((tonumber(b.info.left) or 0) % 60) + 0.5)
  C_Timer.After(wait, function()
    if b.gen ~= gen or not b:IsVisible() then return end
    local screen = b.screen
    local info = UI.Data.daily()
    if not info or info.day ~= b.info.day then
      W.Safe(function() screen:Refresh() end)
      return
    end
    b.info.left = info.left
    b.left:SetText(UI.Data.dailyLeft(info.left) .. " left")
    local p = screen.dailyPanel
    if p and p:IsShown() then p.left:SetText(screen.dailyLeftLine(info)) end
    scheduleTick(b)
  end)
end

-- Fills the banner: "Fire Invasion  Cinder Shards" and the time left. A daily whose tiers are all locked says what
-- opens it.
local function updateBanner(b, info, open, width)
  local D = UI.Data
  b:SetWidth(width or INNER) -- #73: the row is shared with a holiday event's banner
  b.info = info
  b.lit = open
  b.icon:SetTexture(info.icon)
  if b.icon.SetDesaturated then b.icon:SetDesaturated(not info.open) end
  local c = tint(info)
  -- #73: beside an event's banner the daily goes by its short name ("Treasure Vault").
  local compact = (width or INNER) < INNER * 0.8
  local lead = Theme.Paint(info.open and c or "dim", compact and (info.short or info.title) or info.title)
  local tail
  if info.open then
    tail = Theme.Paint("goldBright", D.dailyPrize(info))
  else
    tail = Theme.Paint("dim", "opens after " .. (info.tiers[1].gateName or "Westfall"))
  end
  b.left:SetText(D.dailyLeft(info.left) .. " left")
  local room = (width or INNER) - 10 - ICON - 7 - 10 - 9 - 6 - (b.left:GetStringWidth() or 60) - 8
  -- #73: beside a holiday event's banner the name and the time left take two lines (Home/Events.lua).
  if HU.layoutBannerText then room = HU.layoutBannerText(b, width or INNER, ICON) end
  local tries = { lead .. "    " .. tail, lead .. "  " .. tail, lead }
  for i = 1, #tries do
    b.title:SetText(tries[i])
    if (b.title:GetStringWidth() or 0) <= room then break end
  end
  b.title:SetWidth(room)
  if b.arrow.SetRotation then b.arrow:SetRotation(open and math.pi / 2 or -math.pi / 2) end
  paintBanner(b)
  scheduleTick(b)
end

------------------------------------------------------------------------ the panel

-- One tier's line: floors and level, then its state.
local function tierDetail(t, info)
  local D = UI.Data
  local base = fmtInt(t.floors) .. " floors    Lv " .. fmtInt(t.recommended)
  local state
  if not t.open then
    state = Theme.Paint("dim", "Clear " .. (t.gateName or "more dungeons") .. " first")
    return { state .. "    " .. Theme.Paint("dim", "Lv " .. fmtInt(t.recommended)), state }
  elseif t.firstCandle and not t.cleared then
    local candles = ns.Describe and ns.Describe.candles and ns.Describe.candles(ns.Daily.FIRST_CLEAR_CANDLES) or nil
    state = Theme.Paint("goldBright", candles and ("First clear: " .. candles) or "First clear bonus")
  elseif not t.cleared then
    state = Theme.Paint("goldBright", "First clear bonus")
  elseif info.kind == "gold" then
    state = Theme.Paint("good", "About " .. fmt(t.gold) .. " gold a run")
  else
    state = Theme.Paint("good", t.best and ("Best: " .. fmtInt(t.best) .. " turns") or "Cleared")
  end
  return { base .. "    " .. state, fmtInt(t.floors) .. " floors    " .. state, state }
end

local function tierTip(row)
  local D = UI.Data
  local t, info = row.tier, row.info
  if not (t and info) then return nil end
  local lines = {}
  local rw = t.rewards or {}
  local length = fmtInt(t.floors) .. " floors, ending in " .. (t.boss or "a boss") .. "."
  if rw.floorXp or rw.floorGold then length = length .. " Each floor: " .. fmt(rw.floorXp) .. " XP, " .. fmt(rw.floorGold) .. " gold." end
  if rw.bossXp or rw.bossGold then length = length .. " Boss: " .. fmt(rw.bossXp) .. " XP, " .. fmt(rw.bossGold) .. " gold." end
  lines[#lines + 1] = length
  if info.essence then
    local chance = tonumber(info.essence.chance[t.tier]) or 0
    lines[#lines + 1] = { info.essence.name .. ": " .. D.percent(chance) .. " on each floor, every run.", "goldBright" }
  elseif info.kind == "xp" then
    lines[#lines + 1] = { "Your creatures earn " .. (info.xpMult == 3 and "triple" or "double") .. " XP. Adventurer Rank counts the usual XP.", "goldBright" }
  end
  local teamLevel, members = D.teamLevel()
  if members > 0 then
    local ok = teamLevel >= t.recommended
    lines[#lines + 1] = { "Recommended level " .. fmtInt(t.recommended) .. ". Your team averages level " .. fmtInt(teamLevel) .. ".",
      ok and "dim" or (teamLevel >= t.recommended - 2 and "warn" or "bad") }
  end
  if not t.cleared and (rw.firstClearXp or rw.firstClearGold) then
    local candles = t.firstCandle and ns.Describe and ns.Describe.candles and ns.Describe.candles(ns.Daily.FIRST_CLEAR_CANDLES) or nil
    lines[#lines + 1] = { "First clear bonus: " .. fmt(rw.firstClearXp) .. " XP, " .. fmt(rw.firstClearGold) .. " gold" ..
      (candles and (" and " .. candles) or "") .. ".", "good" }
  end
  if t.firstCandle then
    lines[#lines + 1] = { "The first win of either tier pays the Candle, once.", "dim" }
  end
  lines[#lines + 1] = { "No limit: run it as often as you like today. Every win counts for your contract and the first win of the day.", "dim" }
  if t.clears > 0 then
    local text = "Cleared " .. fmtInt(t.clears) .. (t.clears == 1 and " time." or " times.")
    if t.best then text = text .. " Best: " .. fmtInt(t.best) .. " turns." end
    lines[#lines + 1] = { text, "good" }
  elseif not t.open then
    lines[#lines + 1] = { "Opens when you clear " .. (t.gateName or "more dungeons") .. ".", "bad" }
  end
  return t.fullName, lines
end

local function createRow(panel, screen)
  local row = W.Panel(panel, "inset")
  row:SetSize(ROW_W, ROW_H)
  row.badge = W.Panel(row, "leather")
  row.badge:SetSize(62, 22)
  row.badge:SetPoint("LEFT", 8, 0)
  row.name = W.Text(row.badge, "small", nil, "gold")
  row.name:SetPoint("CENTER", 0, 0)
  row.detail = W.Text(row, "small", nil, "text")
  row.detail:SetPoint("LEFT", row.badge, "RIGHT", 10, 0)
  row.detail:SetJustifyH("LEFT")
  row.detail:SetWidth(ROW_W - 8 - 62 - 10 - BTN_W - 16)
  if row.detail.SetWordWrap then row.detail:SetWordWrap(false) end
  row.start = W.Button(row, {
    text = "Start", width = BTN_W, height = BTN_H, font = "small", -- the style: updateRow (#108)
    onClick = function() if row.tier then screen:StartDaily(row.tier.key) end end,
    onBlocked = function(_, reason) if reason then screen.message:Say(reason) end end,
  })
  row.start:SetPoint("RIGHT", -8, 0)
  W.Tooltip.Attach(row, function(self) return tierTip(self) end)
  return row
end

-- primary (#108): this row has the panel's one main button.
local function updateRow(row, t, info, run, primary)
  row.tier, row.info = t, info
  row.name:SetText(t.name)
  Theme.SetColor(row.name, t.open and "gold" or "dim")
  W.TintPanel(row.badge, t.open and "leather" or "leatherDark")
  local tries = tierDetail(t, info)
  for i = 1, #tries do
    row.detail:SetText(tries[i])
    if (row.detail:GetStringWidth() or 0) <= row.detail:GetWidth() then break end
  end
  Theme.SetColor(row.detail, t.open and "text" or "dim")
  local bc = t.open and Theme.colors.border or Theme.colors.borderDim
  row:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
  row.start:SetTip("Start " .. t.fullName, { "Begins a run with your current team. You can leave at any time and come back to the same turn." })
  if not t.open then
    row.start:SetLabel("Locked")
    row.start:SetOn(false, "Clear " .. (t.gateName or "more dungeons") .. " first.")
  elseif run then
    local own = run.key == t.key
    row.start:SetLabel(own and "In progress" or "In a run")
    row.start:SetOn(false, own and ("Your run is waiting on floor " .. fmtInt(run.floor) .. ". Continue run takes you back.") or
      ("Finish or abandon your current run first (" .. run.title .. ")."))
  else
    row.start:SetLabel(t.cleared and "Replay" or "Start")
    row.start:SetOn(true)
  end
  row.start:SetStyle(primary and "primary" or "default")
end

-- One day of the week strip: its icon and short name; today's is lit.
local function createDay(panel)
  local d = CreateFrame("Frame", nil, panel, "BackdropTemplate")
  d:SetSize(DAY_W - 4, 40)
  Theme.ApplyBackdrop(d, "thin")
  d.bg = d:CreateTexture(nil, "BACKGROUND")
  d.bg:SetPoint("TOPLEFT", 2, -2)
  d.bg:SetPoint("BOTTOMRIGHT", -2, 2)
  d.icon = d:CreateTexture(nil, "ARTWORK")
  d.icon:SetSize(18, 18)
  d.icon:SetPoint("TOP", 0, -4)
  d.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  d.label = W.Text(d, "small", nil, "dim")
  d.label:SetPoint("BOTTOM", 0, 3)
  d:EnableMouse(true)
  d:SetScript("OnEnter", function(self)
    if not self.day then return end
    local body = { { self.day.title, "text" } }
    if self.day.today then body[#body + 1] = { "Today, until the daily reset.", "good" } end
    W.Tooltip.Show(self, self.day.name, body)
  end)
  d:SetScript("OnLeave", function() W.Tooltip.Hide() end)
  return d
end

local function updateDay(d, day)
  d.day = day
  d.icon:SetTexture(day.icon)
  if d.icon.SetDesaturated then d.icon:SetDesaturated(not day.today) end
  d.icon:SetAlpha(day.today and 1 or 0.55)
  d.label:SetText(day.short)
  Theme.SetColor(d.label, day.today and "white" or "dim")
  local c = day.kind == "gold" and Theme.colors.goldBright or Theme.AttrColor(day.element or "")
  local f = shade(c, day.today and 0.4 or 0.12)
  d.bg:SetColorTexture(f[1] + 0.03, f[2] + 0.03, f[3] + 0.02, 0.95)
  local e = day.today and Theme.colors.borderBright or Theme.colors.borderDim
  d:SetBackdropBorderColor(e[1], e[2], e[3], 1)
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
  p.left = W.Text(p, "small", nil, "dim")
  p.left:SetPoint("TOPLEFT", G + 38 + 8, -27)
  p.left:SetJustifyH("LEFT")

  p.close = W.Button(p, {
    -- #82: "Back", not "Dungeons": the nav button, the screen title and the section header already say that.
    text = "Back", width = 84, height = 20, font = "small",
    tooltip = "Back to the dungeons", tooltipBody = "Closes this panel. The banner above opens it again.",
    onClick = function() screen:CloseDaily() end,
  })
  p.close:SetPoint("TOPRIGHT", -G, -G + 2)

  p.blurb = W.TextBlock(p, "small", INNER - G * 2 - 4, nil, "dim")
  p.blurb:SetPoint("TOPLEFT", G + 2, -52)

  p.prizeIcon = p:CreateTexture(nil, "ARTWORK")
  p.prizeIcon:SetSize(16, 16)
  p.prizeIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  p.prize = W.Text(p, "small", nil, "goldBright")
  p.prize:SetJustifyH("LEFT")
  p.prize:SetPoint("LEFT", p.prizeIcon, "RIGHT", 5, 0)
  p.prize:SetWidth(INNER - G * 2 - 26)
  if p.prize.SetWordWrap then p.prize:SetWordWrap(false) end

  p.rows = { createRow(p, screen), createRow(p, screen) }

  p.weekTitle = W.Text(p, "small", "This week", "gold")
  p.days = {}
  for i = 1, 7 do p.days[i] = createDay(p) end
  p:Hide()
  UI.PushOverlay(function() screen:CloseDaily() end, p) -- Esc closes it first (MainFrame's overlay stack)
  return p
end

-- "Monday's daily. It leaves at the reset, in 7h 12m."
local function leftLine(info)
  return info.dayName .. "'s daily. It leaves at the reset, in " .. UI.Data.dailyLeft(info.left) .. "."
end

-- What the day drops or pays, in one line (the tier rows' tooltips have the rest).
local function prizeLine(info)
  local D = UI.Data
  if info.essence then
    local ch = info.essence.chance
    return info.essence.icon, info.essence.name .. ": " .. D.percent(ch.lesser) .. " a floor on Lesser, " ..
      D.percent(ch.greater) .. " on Greater"
  end
  if info.kind == "gold" then
    return D.itemIcon("gold"), "About " .. fmt(info.tiers[1].gold) .. " gold a run on Lesser, " .. fmt(info.tiers[2].gold) ..
      " on Greater"
  end
  if info.kind == "xp" then
    local text = "Creatures earn " .. (info.xpMult == 3 and "triple" or "double") .. " XP"
    if info.faire then text = text .. ": it is the Faire's own week" else text = text .. ", triple in the Faire's week" end
    return info.icon, text
  end
  return info.icon, ""
end

local function refreshPanel(screen, info)
  local p = screen.dailyPanel
  if not p then return end
  local D = UI.Data
  local run = D.run()
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", screen.list, "TOPLEFT", 0, 0)
  local c = tint(info)
  p.icon:SetTexture(info.icon)
  p.well:SetBackdropBorderColor(c[1], c[2], c[3], 1)
  p.name:SetText(info.title)
  p.name:SetTextColor(c[1] * 0.6 + 0.4, c[2] * 0.6 + 0.4, c[3] * 0.6 + 0.4)
  p.name:SetWidth(INNER - G * 2 - 46 - 90)
  p.left:SetText(leftLine(info))
  p.blurb:SetText(info.blurb or "")
  local blurbH = W.TextHeight(p.blurb, 2)
  p.blurb:SetHeight(blurbH)
  local y = -52 - blurbH - 6
  local icon, text = prizeLine(info)
  p.prizeIcon:SetTexture(icon)
  p.prizeIcon:ClearAllPoints()
  p.prizeIcon:SetPoint("TOPLEFT", G + 2, y)
  p.prize:SetText(text)
  y = y - 16 - 6
  -- The week sits along the panel's bottom edge; the tier rows share what is left above it and its title (a blurb of
  -- two lines leaves them a little less height).
  local bottom = -(LIST_H - G - 40)
  local room = y - (bottom + 18)
  local rowH = math.min(ROW_H, math.floor((room - ROW_GAP * #p.rows) / #p.rows))
  -- #108 (audit F1): one main button, on the first open tier not cleared yet; Replay is never it.
  local primary
  for i = 1, #p.rows do
    local t = info.tiers[i]
    if not primary and not run and t and t.open and not t.cleared then primary = i end
  end
  for i, row in ipairs(p.rows) do
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", G, y)
    row:SetHeight(rowH)
    updateRow(row, info.tiers[i], info, run, i == primary)
    y = y - rowH - ROW_GAP
  end
  p.weekTitle:ClearAllPoints()
  p.weekTitle:SetPoint("BOTTOMLEFT", p, "TOPLEFT", G + 2, bottom + 2)
  for i, d in ipairs(p.days) do
    local day = D.dailyWeek(info.weekday)[i]
    d:ClearAllPoints()
    d:SetPoint("TOPLEFT", p, "TOPLEFT", G + (i - 1) * DAY_W + 2, bottom)
    updateDay(d, day)
  end
  p:Show()
end

------------------------------------------------------------------------ screen methods

-- The screen's daily methods: DailyInfo(), RefreshDaily(y), OpenDaily(), CloseDaily(), ToggleDaily(),
-- StartDaily(tierKey). Screen.lua calls DailyInfo and RefreshDaily from Refresh.
function HU.addDailyMethods(f)
  f.dailyLeftLine = leftLine
  f.dailyBanner = createBanner(f)

  -- The daily the banner shows, or nil when it hides (no clock, no starter, Elwynn not cleared yet).
  function f:DailyInfo()
    local info = UI.Data.daily and UI.Data.daily() or nil
    if info and info.shown then return info end
    return nil
  end

  -- y: where the banner goes (the Continue banner's place), or nil to hide it (a run is in progress). width: its share
  -- of the row (#73: a holiday event's banner takes the rest), the whole row when nil.
  function f:RefreshDaily(y, info, width)
    local b = self.dailyBanner
    info = info or (y and self:DailyInfo()) or nil
    if not (y and info) then
      b:Hide()
      if self.dailyOpen then self:CloseDaily(true) end
      return
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self, "TOPLEFT", G, y)
    updateBanner(b, info, self.dailyOpen == true, width)
    b:Show()
    if self.dailyOpen and self.stagesOpen then self:CloseDaily(true) end
    if self.dailyOpen then refreshPanel(self, info) elseif self.dailyPanel then self.dailyPanel:Hide() end
  end

  function f:OpenDaily()
    local info = self:DailyInfo()
    if not info then return end
    if self.CloseStages then self:CloseStages() end
    if self.CloseEvent then self:CloseEvent(true) end -- #73
    if not self.dailyPanel then self.dailyPanel = createPanel(self) end
    self.dailyOpen = true
    self:Refresh()
  end

  -- quiet: from a refresh (the caller repaints).
  function f:CloseDaily(quiet)
    if not self.dailyOpen then return end
    self.dailyOpen = nil
    if self.dailyPanel then self.dailyPanel:Hide() end
    if not quiet then self:Refresh() end
  end

  function f:ToggleDaily()
    if self.dailyOpen then self:CloseDaily() else self:OpenDaily() end
  end

  function f:StartDaily(tierKey)
    local D = UI.Data
    -- #82: the helper question first, when it is due (Home/Helpers.lua).
    self:WithHelper(function()
      local run, reason = D.startDaily(tierKey)
      if run then
        self:CloseDaily(true)
        UI.Show("battle")
      else
        self.message:Say(reason)
        W.Sound("error")
        self:Refresh()
      end
    end)
  end
end
