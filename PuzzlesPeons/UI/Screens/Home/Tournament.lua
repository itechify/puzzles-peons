local ADDON, ns = ...
-- Home screen: the Ranking Tournament (#93). Once Shadowfang Keep is cleared, its card shares the top row with the daily's
-- and the event's banners (the Continue banner's place, which they all give back while a run is in progress): across the
-- row alone, half of it beside one, or an icon tile with the week's best grade at the right end beside both. It names the week's standing and the time left
-- to the weekly reset. Clicking it opens the tournament's panel over the dungeon list: the week's dungeon and rule, the
-- grades and which prizes this week has paid, the board of scores heard from guildmates and friends, and Start.
-- The data is UI.Data.tournamentInfo (UI/Data/Tournament.lua, Core/Tournament.lua underneath).
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local INNER = HU.INNER
local LIST_H = HU.LIST_H
local BANNER_H = HU.BANNER_H
local fmtInt = ns.Util.fmtInt
local fmtK = ns.Util.fmtThousands

local ICON = 24
HU.TOURNAMENT_NARROW = 44       -- beside both other banners the card is an icon tile (its tooltip says the rest)
local BOARD_ROWS = 6
local BOARD_ROW_H = 17
local HIDDEN_TIP_NAMES = 10 -- names in the Hidden button's tooltip
local ROW_W = INNER - G * 2
local CHIP_GAP = 4
local CHIP_W = math.floor((ROW_W - CHIP_GAP * 3) / 4)
local GRADE_COLOR = { S = "goldBright", A = "gold", B = "good", C = "text" }
-- #108 (audit F12): Back alone in the corner; the week's block (two lines at most) with Start beside it, full size. While
-- the team breaks the rule, the button that fixes it takes Start's place.
local LINE = HU.LINE
local ACT_W, ACT_H = 104, 28
local WEEK_Y = -54
local WEEK_W = ROW_W - 4 - ACT_W - 8
local RULE_Y = -86
-- #101: the row under the rule when the team breaks it says what the rule needs. It pushes the chips and the board down
-- by FIX_H.
local FIX_H = 20
local CHIPS_Y = -104
local BOARD_Y = -130
local FIX_LABEL = { helper = "Change helper", build = "Build a team" }

-- Sets a one-line text, shortened with "..." until it fits its width (a 28-character name does not always). Colour codes
-- survive the cut: a half code is dropped, and an open colour is closed.
local function fitText(fs, text)
  fs:SetText(text)
  local w = fs:GetWidth() or 0
  if w <= 0 or (fs:GetStringWidth() or 0) <= w then return end
  for n = #text - 1, 1, -1 do
    local cut = text:sub(1, n):gsub("|c%x*$", ""):gsub("|$", ""):gsub("%s+$", "")
    local _, opened = cut:gsub("|c%x%x%x%x%x%x%x%x", "")
    local _, closed = cut:gsub("|r", "")
    fs:SetText(cut .. "..." .. (opened > closed and "|r" or ""))
    if (fs:GetStringWidth() or 0) <= w then return end
  end
end

-- The card's colours: tournament bronze, with a gold rim.
local BRONZE = { 0.55, 0.36, 0.14 }
local GOLD = { 1, 0.82, 0.3 }

------------------------------------------------------------------------ the card

local function bannerTip(info)
  local D = UI.Data
  local body = {}
  body[#body + 1] = { "A new scored dungeon each week. Your best score counts and goes to your guild and friends.", "dim" }
  body[#body + 1] = { "This week: " .. info.themes[1] .. " and " .. info.themes[2] .. ", then " .. info.boss .. ".", "text" }
  body[#body + 1] = { "Rule: " .. info.rule.text, info.allowed and "text" or "bad" }
  if info.best then
    body[#body + 1] = { "Your best: grade " .. info.grade .. ", " .. fmtK(info.best) .. " points.", "goldBright" }
    if info.place and info.of > 1 then
      body[#body + 1] = { D.ordinal(info.place) .. " of " .. fmtInt(info.of) .. " on your board.", "goldBright" }
    end
  else
    body[#body + 1] = { "No score yet this week.", "goldBright" }
  end
  body[#body + 1] = { "The week ends at the weekly reset, in " .. info.leftText .. ".", "dim" }
  body[#body + 1] = { "Click to see the board and the grades.", "dim" }
  return info.title, body
end

local function paintBanner(b)
  local over = b.over or b.lit
  local k = b.over and 0.5 or 0.36
  b.bg:SetColorTexture(BRONZE[1] * k + 0.04, BRONZE[2] * k + 0.03, BRONZE[3] * k + 0.02, 0.97)
  b.rim:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], over and 0.95 or 0.65)
  local e = over and Theme.colors.goldBright or Theme.colors.borderBright
  b:SetBackdropBorderColor(e[1], e[2], e[3], 1)
  b.arrow:SetVertexColor(1, 0.85, 0.3, 1)
end

local function createBanner(screen)
  local b = CreateFrame("Button", nil, screen, "BackdropTemplate")
  b:SetSize(INNER, BANNER_H)
  Theme.ApplyBackdrop(b, "frame")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetPoint("TOPLEFT", 3, -3)
  b.bg:SetPoint("BOTTOMRIGHT", -3, 3)
  -- A gold rim along the bottom, like a trophy plaque.
  b.rim = b:CreateTexture(nil, "BORDER")
  b.rim:SetPoint("BOTTOMLEFT", 4, 4)
  b.rim:SetPoint("BOTTOMRIGHT", -4, 4)
  b.rim:SetHeight(1)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(ICON, ICON)
  b.icon:SetPoint("LEFT", 8, 0)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.title = W.Text(b, "highlight", nil, "goldBright")
  b.title:SetJustifyH("LEFT")
  if b.title.SetWordWrap then b.title:SetWordWrap(false) end
  b.arrow = b:CreateTexture(nil, "ARTWORK", nil, 2)
  b.arrow:SetTexture(ns.OrbArt.Media("chevron"))
  b.arrow:SetSize(9, 9)
  b.arrow:SetPoint("RIGHT", -8, 0)
  b.left = W.Text(b, "small", nil, "text")
  if b.left.SetWordWrap then b.left:SetWordWrap(false) end
  -- The tile's grade letter, over the icon's corner.
  b.grade = W.Text(b, "small", nil, "goldBright", "OVERLAY")
  b.grade:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 3, -3)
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
    screen:ToggleTournament()
  end)
  b.screen = screen
  b:SetScript("OnHide", function(self)
    self.over = false
    self.gen = (self.gen or 0) + 1
  end)
  b:Hide()
  return b
end

-- Wakes the card when its shown time left changes (hours, then minutes on the last hour) and at the reset.
local function scheduleTick(b)
  b.gen = (b.gen or 0) + 1
  local gen = b.gen
  if not (C_Timer and C_Timer.After and b.info) then return end
  local left = tonumber(b.info.left) or 0
  local wait = left >= 86400 and ((left % 3600) + 1) or ((left % 60) + 0.5)
  C_Timer.After(math.max(1, wait), function()
    if b.gen ~= gen or not b:IsVisible() then return end
    W.Safe(function() b.screen:Refresh() end)
  end)
end

local function updateBanner(b, info, open, width)
  local D = UI.Data
  b.info = info
  b.lit = open
  b:SetWidth(width)
  b.icon:SetTexture(info.icon)
  b.title:ClearAllPoints()
  b.left:ClearAllPoints()
  b.icon:ClearAllPoints()
  local tile = width < 80
  b.title:SetShown(not tile)
  b.left:SetShown(not tile)
  b.arrow:SetShown(not tile)
  b.grade:SetText(tile and info.grade or "")
  if tile then
    b.icon:SetPoint("CENTER", 0, 0)
    paintBanner(b)
    scheduleTick(b)
    return
  end
  b.icon:SetPoint("LEFT", 8, 0)
  local textX = 8 + ICON + 6
  local room = width - textX - 8 - 9 - 4
  local standing = D.tournamentStanding(info)
  if width >= INNER * 0.8 then
    -- Across the row: the name and the standing on the left, the time left on the right.
    b.left:SetText(info.leftText .. " left")
    b.left:SetPoint("RIGHT", b.arrow, "LEFT", -6, 0)
    b.left:SetJustifyH("RIGHT")
    b.title:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    room = room - (b.left:GetStringWidth() or 60) - 8
    local name = Theme.Paint("goldBright", info.title)
    for _, text in ipairs({ name .. "    " .. Theme.Paint("text", standing), name .. "  " .. Theme.Paint("text", standing), name }) do
      b.title:SetText(text)
      if (b.title:GetStringWidth() or 0) <= room then break end
    end
  else
    -- A share of the row: the name on top, the standing (or the time left) under it.
    b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 6, 3)
    b.left:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -1)
    b.left:SetJustifyH("LEFT")
    b.title:SetText(Theme.Paint("goldBright", width >= 150 and info.title or "Tournament"))
    if (b.title:GetStringWidth() or 0) > room then b.title:SetText(Theme.Paint("goldBright", "Tournament")) end
    local tries = info.best and { standing, "Best " .. (info.grade or "") .. " " .. fmtK(info.best), info.leftText .. " left",
      info.leftText } or { info.leftText .. " left", info.leftText }
    for _, text in ipairs(tries) do
      b.left:SetText(text)
      if (b.left:GetStringWidth() or 0) <= room then break end
    end
    b.left:SetWidth(room)
  end
  b.title:SetWidth(room)
  if b.arrow.SetRotation then b.arrow:SetRotation(open and math.pi / 2 or -math.pi / 2) end
  paintBanner(b)
  scheduleTick(b)
end

------------------------------------------------------------------------ the panel

local function gradeTip(chip)
  local g, info = chip.grade, chip.info
  if not g then return nil end
  local lines = {
    { g.id == "C" and "Any win." or ("A score of " .. fmtK(g.min) .. " or more."), "text" },
    { "Prize: " .. g.prize .. ", once a week.", "gold" },
  }
  if g.paid then lines[#lines + 1] = { "Paid this week.", "good" } end
  if g.id == "S" and info and (info.champion or 0) > 0 then
    lines[#lines + 1] = { "Champion weeks so far: " .. fmtInt(info.champion) .. ".", "goldBright" }
  end
  return "Grade " .. g.id, lines
end

local function createChip(p)
  local c = W.Panel(p, "inset")
  c:SetSize(CHIP_W, 20)
  c.text = W.Text(c, "small", nil, "text")
  c.text:SetPoint("CENTER", -4, 0)
  c.tick = c:CreateTexture(nil, "OVERLAY")
  c.tick:SetSize(12, 12)
  c.tick:SetPoint("RIGHT", -4, 0)
  c.tick:SetTexture(ns.OrbArt.Media("tick"))
  c:EnableMouse(true)
  W.Tooltip.Attach(c, function(self) return gradeTip(self) end)
  return c
end

local function rowTip(row)
  local r = row.data
  if not r then return nil end
  local D = UI.Data
  local lines = { { "Grade " .. (r.grade or "") .. ", " .. fmtK(r.score) .. " points this week.", "text" } }
  if r.me then
    lines[#lines + 1] = { "Your best score this week.", "goldBright" }
  else
    lines[#lines + 1] = { r.via == "friend" and "A friend's score, sent by whisper." or "A guildmate's score.", "dim" }
  end
  if (r.champ or 0) > 0 then
    lines[#lines + 1] = { "Tournament Champion " .. fmtInt(r.champ) .. (r.champ == 1 and " week." or " weeks."), "goldBright" }
  end
  if not r.me then lines[#lines + 1] = { "Right-click to hide this player from your board.", "dim" } end
  return D.ordinal(row.at) .. ": " .. r.name, lines
end

local function createBoardRow(box)
  local row = CreateFrame("Frame", nil, box)
  row:SetSize(ROW_W - 8, BOARD_ROW_H)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.place = W.Text(row, "small", nil, "dim")
  row.place:SetPoint("LEFT", 4, 0)
  row.place:SetWidth(30)
  row.place:SetJustifyH("LEFT")
  row.badge = row:CreateTexture(nil, "ARTWORK")
  row.badge:SetSize(13, 13)
  row.badge:SetPoint("LEFT", 34, 0)
  row.badge:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  row.name = W.Text(row, "small", nil, "text")
  row.name:SetPoint("LEFT", 50, 0)
  row.name:SetWidth(170)
  row.name:SetJustifyH("LEFT")
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end
  row.via = W.Text(row, "small", nil, "dim")
  row.via:SetPoint("LEFT", 224, 0)
  row.via:SetWidth(52)
  row.via:SetJustifyH("LEFT")
  row.grade = W.Text(row, "small", nil, "gold")
  row.grade:SetPoint("LEFT", 280, 0)
  row.score = W.Text(row, "small", nil, "text")
  row.score:SetPoint("RIGHT", -4, 0)
  row.score:SetJustifyH("RIGHT")
  row:EnableMouse(true)
  W.Tooltip.Attach(row, function(self) return rowTip(self) end)
  -- 1.0: right-click hides another player (a forged or unwanted score). The screen asks first.
  row:SetScript("OnMouseUp", function(self, button)
    local screen = box.screen
    if button == "RightButton" and self.data and not self.data.me and screen and screen.AskHideTournamentPlayer then
      screen:AskHideTournamentPlayer(self.data)
    end
  end)
  return row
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
  p.wash = p:CreateTexture(nil, "BACKGROUND", nil, 1)
  p.wash:SetPoint("TOPLEFT", 3, -3)
  p.wash:SetPoint("TOPRIGHT", -3, -3)
  p.wash:SetHeight(46)
  p.wash:SetColorTexture(BRONZE[1] * 0.42, BRONZE[2] * 0.42, BRONZE[3] * 0.42, 0.9)
  p.washLine = p:CreateTexture(nil, "BORDER")
  p.washLine:SetPoint("TOPLEFT", p.wash, "BOTTOMLEFT", 0, 0)
  p.washLine:SetPoint("TOPRIGHT", p.wash, "BOTTOMRIGHT", 0, 0)
  p.washLine:SetHeight(1)
  p.washLine:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.8)

  local well = W.Panel(p, "inset")
  well:SetSize(38, 38)
  well:SetPoint("TOPLEFT", G, -G + 2)
  well:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
  p.icon = well:CreateTexture(nil, "ARTWORK")
  p.icon:SetPoint("TOPLEFT", 3, -3)
  p.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  p.name = W.Text(p, "header", nil, "goldBright")
  p.name:SetPoint("TOPLEFT", G + 38 + 8, -6)
  p.name:SetJustifyH("LEFT")
  p.name:SetWidth(INNER - G * 2 - 46 - 92)
  if p.name.SetWordWrap then p.name:SetWordWrap(false) end
  p.left = W.Text(p, "small", nil, "text")
  p.left:SetPoint("TOPLEFT", G + 38 + 8, -27)
  p.left:SetJustifyH("LEFT")
  p.left:SetWidth(INNER - G * 2 - 46 - 92)
  if p.left.SetWordWrap then p.left:SetWordWrap(false) end

  p.close = W.Button(p, {
    text = "Back", width = 84, height = 20, font = "small",
    tooltip = "Back to the dungeons", tooltipBody = "Closes this panel. The card above opens it again.",
    onClick = function() screen:CloseTournament() end,
  })
  p.close:SetPoint("TOPRIGHT", -G, -G + 2)
  p.start = W.Button(p, {
    text = "Start", width = ACT_W, height = ACT_H, style = "primary",
    onClick = function() screen:StartTournament() end,
    onBlocked = function(_, reason) if reason then screen.message:Say(reason) end end,
  })
  p.start:SetPoint("TOPRIGHT", -G, WEEK_Y + 3)

  -- The week wraps to a second line beside Start rather than lose the boss's name.
  p.week = W.TextBlock(p, "small", WEEK_W, nil, "goldBright")
  p.week:SetPoint("TOPLEFT", G + 2, WEEK_Y)
  p.rule = W.Text(p, "small", nil, "text")
  p.rule:SetPoint("TOPLEFT", G + 2, RULE_Y)
  p.rule:SetWidth(ROW_W - 4)
  p.rule:SetJustifyH("LEFT")
  if p.rule.SetWordWrap then p.rule:SetWordWrap(false) end
  -- A FontString takes no mouse: a frame over the line carries its tooltip.
  p.ruleHit = CreateFrame("Frame", nil, p)
  p.ruleHit:SetPoint("TOPLEFT", p.rule, "TOPLEFT", 0, 2)
  p.ruleHit:SetPoint("BOTTOMRIGHT", p.rule, "BOTTOMRIGHT", 0, -2)
  p.ruleHit:EnableMouse(true)
  W.Tooltip.Attach(p.ruleHit, function()
    local info = p.info
    if not info then return nil end
    local lines = { { info.rule.text, "text" } }
    if not info.allowed and #info.offenders > 0 then
      lines[#lines + 1] = { "Breaks it: " .. table.concat(info.offenders, ", ") .. ".", "bad" }
      local fix = info.fix -- #101
      if fix and fix.action == "team" then
        lines[#lines + 1] = { fix.name .. " meets it. The button below switches to it.", "good" }
      elseif fix and fix.action == "helper" then
        lines[#lines + 1] = { "Only your helper breaks it. Pick another helper, or none.", "dim" }
      elseif fix then
        lines[#lines + 1] = { "None of your saved teams meets it. Build one on the Team screen.", "dim" }
      else
        lines[#lines + 1] = { "Change your team on the Team screen to enter.", "dim" }
      end
    end
    return "This week's rule", lines
  end)

  -- #101: what the rule needs and the button that fixes it, shown only when the team breaks the rule.
  p.need = W.Text(p, "small", nil, "text")
  p.need:SetPoint("TOPLEFT", G + 2, CHIPS_Y - 3)
  p.need:SetWidth(ROW_W - 4)
  p.need:SetJustifyH("LEFT")
  if p.need.SetWordWrap then p.need:SetWordWrap(false) end
  p.fix = W.Button(p, {
    text = "Build a team", width = ACT_W, height = ACT_H, style = "primary",
    onClick = function() screen:FixTournamentTeam() end,
  })
  p.fix:SetPoint("TOPRIGHT", -G, WEEK_Y + 3)

  p.chips = {}
  for i = 1, 4 do
    local c = createChip(p)
    c:SetPoint("TOPLEFT", G + (i - 1) * (CHIP_W + CHIP_GAP), CHIPS_Y)
    p.chips[i] = c
  end

  local box = W.Panel(p, "inset")
  box:SetPoint("TOPLEFT", G, BOARD_Y)
  box:SetSize(ROW_W, LIST_H + BOARD_Y - G + 2)
  p.board = box
  box.screen = screen
  box.title = W.Text(box, "small", nil, "gold")
  box.title:SetPoint("TOPLEFT", 8, -5)
  box.title:SetJustifyH("LEFT")
  box.ask = W.Button(box, {
    text = "Ask again", width = 76, height = 16, font = "small",
    tooltip = "Ask for scores", tooltipBody = "Asks your guild and your online friends to send their best scores of the week.",
    onClick = function()
      local net = ns.TournamentNet
      local ok, why = false, "unavailable"
      if net and net.Request then ok, why = net.Request() end
      if ok then screen.message:Say("Asked your guild and friends for their scores.")
      elseif why == "soon" then screen.message:Say("You asked a moment ago. Scores arrive as players answer.")
      else screen.message:Say("Scores can't be sent or asked for right now.") end
    end,
  })
  box.ask:SetPoint("TOPRIGHT", -4, -3)
  -- 1.0: the players hidden from the board, shown only when there are any. Its tooltip names them.
  box.hidden = W.Button(box, {
    text = "Hidden", width = 76, height = 16, font = "small",
    onClick = function() screen:AskShowTournamentPlayers() end,
  })
  box.hidden:SetPoint("RIGHT", box.ask, "LEFT", -4, 0)
  box.hidden:Hide()
  box.empty = W.TextBlock(box, "small", ROW_W - 16, nil, "dim")
  box.empty:SetPoint("TOPLEFT", 8, -26)
  box.rows = {}
  for i = 1, BOARD_ROWS do
    local row = createBoardRow(box)
    row:SetPoint("TOPLEFT", 4, -22 - (i - 1) * BOARD_ROW_H)
    box.rows[i] = row
  end
  p:Hide()
  UI.PushOverlay(function() screen:CloseTournament() end, p) -- Esc closes it first (MainFrame's overlay stack)
  return p
end

-- The board's rows: the top `n`, and the player's own row last when it would fall below them.
local function boardRows(info, n)
  local rows = info.rows or {}
  local out = {}
  for i = 1, math.min(#rows, n) do out[i] = { place = i, data = rows[i] } end
  if info.place and info.place > n then
    out[n] = { place = info.place, data = rows[info.place] }
  end
  return out
end

-- #101: the fix row (what the rule needs and its button), and the chips and board under it moved to make room. Returns
-- how many board rows fit.
local function layoutFix(p, info)
  local fix = info.fix
  local dy = fix and FIX_H or 0
  p.need:SetShown(fix ~= nil)
  p.fix:SetShown(fix ~= nil)
  p.start:SetShown(fix == nil) -- #108: the fix takes Start's place (Start keeps its state: it is off while the rule is broken)
  if fix then
    fitText(p.need, Theme.Paint("gold", "Needs: ") .. fix.need)
    local label = fix.action == "team" and ("Use " .. fix.name) or FIX_LABEL[fix.action]
    p.fix:SetLabel(label)
    if fix.action == "team" then
      p.fix:SetTip(label, { fix.name .. " meets this week's rule. Runs use it from now on.",
        { "Your current team stays saved as it is.", "dim" } })
    elseif fix.action == "helper" then
      p.fix:SetTip(label, { "Only your helper breaks this week's rule. Pick another helper, or none." })
    else
      p.fix:SetTip(label, { "None of your saved teams meets this week's rule.",
        { "Opens Team, where you can save one that does.", "dim" } })
    end
  end
  for i, c in ipairs(p.chips) do
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", G + (i - 1) * (CHIP_W + CHIP_GAP), CHIPS_Y - dy)
  end
  local box = p.board
  box:ClearAllPoints()
  box:SetPoint("TOPLEFT", G, BOARD_Y - dy)
  local h = LIST_H + BOARD_Y - dy - G + 2
  box:SetHeight(h)
  return math.max(1, math.min(BOARD_ROWS, math.floor((h - 22) / BOARD_ROW_H)))
end

local function refreshPanel(screen, info)
  local p = screen.tournamentPanel
  if not p then return end
  local D = UI.Data
  local run = D.run()
  p.info = info
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", screen.list, "TOPLEFT", 0, 0)
  p.icon:SetTexture(info.icon)
  p.name:SetText(info.title)
  p.left:SetText("The week ends in " .. info.leftText .. ".")
  -- A long week loses its "This week:" before anything else.
  local weekText = info.themes[1] .. ", " .. info.themes[2] .. ", then " .. info.boss
  p.week:SetText("This week: " .. weekText)
  if W.TextHeight(p.week) > LINE * 2 then p.week:SetText(weekText) end
  p.week:SetHeight(LINE * 2)
  local ruleText = Theme.Paint("gold", "Rule: ") .. info.rule.name .. ". "
  if info.rule.id == "open" then
    ruleText = Theme.Paint("gold", "Rule: ") .. Theme.Paint("good", "none this week. Bring any team.")
  elseif info.allowed then
    ruleText = ruleText .. Theme.Paint("good", "Your team qualifies.")
  else
    -- Two names at most on the line, or only the count when they do not fit; the tooltip lists them all.
    local names = info.offenders
    local list = table.concat(names, ", ", 1, math.min(2, #names))
    if #names > 2 then list = list .. " and " .. fmtInt(#names - 2) .. " more" end
    local full = ruleText .. Theme.Paint("bad", "Your team breaks it: " .. list)
    p.rule:SetText(full)
    if (p.rule:GetStringWidth() or 0) > (p.rule:GetWidth() or 0) then
      full = ruleText .. Theme.Paint("bad", "Your team breaks it (" .. fmtInt(#names) .. (#names == 1 and " creature)." or " creatures)."))
    end
    ruleText = full
  end
  fitText(p.rule, ruleText)

  local fitRows = layoutFix(p, info) -- #101

  for i, c in ipairs(p.chips) do
    local g = info.grades[i]
    c.grade, c.info = g, info
    local label = g.id .. (g.id == "C" and "  any win" or ("  " .. fmtK(g.min)))
    c.text:SetText(Theme.Paint(GRADE_COLOR[g.id] or "text", label))
    c.tick:SetShown(g.paid)
    local e = (info.grade == g.id) and Theme.colors.goldBright or Theme.colors.border
    c:SetBackdropBorderColor(e[1], e[2], e[3], 1)
  end

  if run then
    local own = run.key == "tournament"
    p.start:SetLabel(own and "In progress" or "In a run")
    p.start:SetOn(false, own and ("Your run is waiting on floor " .. fmtInt(run.floor) .. ". Continue run takes you back.")
      or ("Finish or abandon your current run first (" .. run.title .. ")."))
  elseif not info.allowed then
    p.start:SetLabel("Start")
    p.start:SetOn(false, "Your team breaks this week's rule (" .. info.rule.name .. ").")
  else
    p.start:SetLabel(info.best and "Try again" or "Start")
    p.start:SetOn(true)
    p.start:SetTip("Start the tournament", { "Five floors. Your score: fewer turns, bigger combos, more damage and more HP left.",
      "Your best score of the week counts." })
  end

  local box = p.board
  local count = #(info.rows or {})
  box.title:SetText("Your board" .. (count > 0 and (" (" .. fmtInt(count) .. ")") or ""))
  local nHidden = info.hiddenCount or 0
  if nHidden > 0 then
    box.hidden:SetLabel("Hidden (" .. fmtInt(nHidden) .. ")")
    local names = info.hidden or {}
    local body = {}
    for i = 1, math.min(#names, HIDDEN_TIP_NAMES) do body[#body + 1] = { names[i], "text" } end
    if #names > HIDDEN_TIP_NAMES then body[#body + 1] = { "and " .. fmtInt(#names - HIDDEN_TIP_NAMES) .. " more", "dim" } end
    body[#body + 1] = { "Click to show them again.", "dim" }
    box.hidden:SetTip("Hidden players", body)
    box.hidden:Show()
  else
    box.hidden:Hide()
  end
  local list = boardRows(info, fitRows)
  for i, row in ipairs(box.rows) do
    local item = list[i]
    if item and item.data then
      local r = item.data
      row.data, row.at = r, item.place
      row.place:SetText(D.ordinal(item.place))
      fitText(row.name, r.name or "")
      Theme.SetColor(row.name, r.me and "goldBright" or "text")
      row.via:SetText(r.me and "You" or (r.via == "friend" and "Friend" or "Guild"))
      row.grade:SetText(r.grade or "")
      Theme.SetColor(row.grade, GRADE_COLOR[r.grade] or "text")
      row.score:SetText(fmtK(r.score))
      row.badge:SetTexture(info.icon)
      row.badge:SetShown((r.champ or 0) > 0)
      if r.me then row.bg:SetColorTexture(0.5, 0.36, 0.1, 0.25) else row.bg:SetColorTexture(0, 0, 0, i % 2 == 0 and 0.18 or 0) end
      row:Show()
    else
      row.data = nil
      row:Hide()
    end
  end
  local lastLine = D.tournamentLastLine(info)
  if count == 0 then
    box.empty:SetText("No scores yet. Win a run to post yours. Guildmates and friends with the addon send theirs." ..
      (lastLine and ("\n" .. lastLine) or ""))
    box.empty:Show()
  elseif count < fitRows and lastLine then
    box.empty:SetText(lastLine)
    box.empty:ClearAllPoints()
    box.empty:SetPoint("TOPLEFT", 8, -24 - count * BOARD_ROW_H - 4)
    box.empty:Show()
  else
    box.empty:Hide()
  end
  if count == 0 then
    box.empty:ClearAllPoints()
    box.empty:SetPoint("TOPLEFT", 8, -26)
  end
  box.empty:SetHeight(W.TextHeight(box.empty, 6)) -- the empty board and last week's bonus line: up to five lines
  -- #101: under the board's rows, last week's line shows only when it fits above the box's bottom edge (the fix row makes
  -- the box shorter).
  if count > 0 and box.empty:IsShown()
    and 24 + count * BOARD_ROW_H + 4 + (box.empty:GetStringHeight() or 0) > (box:GetHeight() or 0) - 3 then
    box.empty:Hide()
  end
  p:Show()
end

------------------------------------------------------------------------ screen methods

-- The screen's tournament methods: TournamentInfo(), RefreshTournament(y, info, x, width), OpenTournament(),
-- CloseTournament(), ToggleTournament(), StartTournament(). Screen.lua calls TournamentInfo and RefreshTournament from
-- Refresh.
function HU.addTournamentMethods(f)
  f.tournamentBanner = createBanner(f)

  function f:TournamentInfo()
    local info = UI.Data.tournamentInfo and UI.Data.tournamentInfo() or nil
    if info and info.shown then return info end
    return nil
  end

  function f:RefreshTournament(y, info, x, width)
    local b = self.tournamentBanner
    if not (y and info) then
      b:Hide()
      if self.tournamentOpen then self:CloseTournament(true) end
      return
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self, "TOPLEFT", x or G, y)
    updateBanner(b, info, self.tournamentOpen == true, width or INNER)
    b:Show()
    if self.tournamentOpen and (self.stagesOpen or self.dailyOpen or self.eventOpen) then self:CloseTournament(true) end
    if self.tournamentOpen then refreshPanel(self, info) elseif self.tournamentPanel then self.tournamentPanel:Hide() end
  end

  function f:OpenTournament()
    if not self:TournamentInfo() then return end
    if self.CloseStages then self:CloseStages() end
    if self.CloseDaily then self:CloseDaily(true) end
    if self.CloseEvent then self:CloseEvent(true) end
    if not self.tournamentPanel then self.tournamentPanel = createPanel(self) end
    self.tournamentOpen = true
    local net = ns.TournamentNet
    if net and net.Request then pcall(net.Request) end
    self:Refresh()
  end

  -- 1.0: hide a player from the board, after a confirm.
  function f:AskHideTournamentPlayer(r)
    if not (r and r.norm and r.norm ~= "") then return end
    W.Confirm({
      title = "Hide " .. (r.name or r.norm) .. "?",
      text = "Their scores leave your board, this week and in later weeks. To show them again, click Hidden at the top of the board.",
      acceptText = "Hide",
      onAccept = function()
        local ok, why = UI.Data.tournamentHide(r.norm, r.name)
        if ok then self.message:Say((r.name or r.norm) .. " is hidden from your board.", "good")
        elseif why == "full" then self.message:Say("You can hide 50 players at most. Show the hidden ones again first.") end
        self:Refresh()
      end,
    })
  end

  -- 1.0: show every hidden player again, after a confirm.
  function f:AskShowTournamentPlayers()
    local info = self:TournamentInfo()
    local n = info and info.hiddenCount or 0
    if n < 1 then return end
    W.Confirm({
      title = "Show hidden players?",
      text = "Show the " .. (n == 1 and "player" or (fmtInt(n) .. " players")) .. " you hid? Their scores come back when they next send one, or when you click Ask again.",
      acceptText = "Show them",
      onAccept = function()
        UI.Data.tournamentShowHidden()
        self.message:Say("Hidden players come back when they next send a score.", "good")
        self:Refresh()
      end,
    })
  end

  -- quiet: from a refresh (the caller repaints).
  function f:CloseTournament(quiet)
    if not self.tournamentOpen then return end
    self.tournamentOpen = nil
    if self.tournamentPanel then self.tournamentPanel:Hide() end
    if not quiet then self:Refresh() end
  end

  -- #101: the fix row's button: switch to the saved team that meets the rule, pick another helper, or open Team.
  function f:FixTournamentTeam()
    local info = self:TournamentInfo()
    local fix = info and info.fix
    if not fix then return end
    if fix.action == "team" then
      local ok, why = UI.Data.switchTeam(fix.team)
      if ok then
        self.message:Say("Switched to " .. fix.name .. ". It meets this week's rule.")
      else
        W.Sound("error")
        self.message:Say(why)
      end
      self:Refresh()
    elseif fix.action == "helper" and self.OpenHelpers then
      self:OpenHelpers()
    else
      UI.Show("team")
    end
  end

  function f:ToggleTournament()
    if self.tournamentOpen then self:CloseTournament() else self:OpenTournament() end
  end

  function f:StartTournament()
    local D = UI.Data
    if not self:TournamentInfo() then return end
    self:WithHelper(function()
      local run, reason = D.startTournament()
      if run then
        self:CloseTournament(true)
        UI.Show("battle")
      else
        self.message:Say(reason)
        W.Sound("error")
        self:Refresh()
      end
    end)
  end

  -- The board changes as scores arrive: repaint the open panel or the card.
  if ns.TournamentNet and ns.TournamentNet.OnChange then
    ns.TournamentNet.OnChange(function()
      if f:IsVisible() then W.Safe(function() f:Refresh() end) end
    end)
  end
end
