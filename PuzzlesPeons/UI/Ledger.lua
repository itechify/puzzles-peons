local ADDON, ns = ...
-- The Innkeeper's Ledger (#73): the daily login bonus's panel. The first time Home shows in a daily period (the window's
-- first open of the WoW day), the core stamps the next line of the ledger and pays it (Core/Ledger.lua, a commit: the
-- reward is saved before anything plays). Then this panel opens over the window: a parchment page of seven days in a
-- leather frame, the days already stamped carry the innkeeper's red wax seal, and today's seal comes down on its day
-- with a thud, a ring of dust and the reward rising out of the cell. A click anywhere skips the stamp to its end; a click
-- after that (or Continue) closes the page. Nothing here changes the game: the stamp was committed before the panel
-- opened, so closing it at any point loses nothing.
local UI = ns.UI
local W = ns.Widgets
local Theme = ns.Theme
local fmtInt = ns.Util.fmtInt

local UIL = {}
ns.LedgerUI = UIL

-- The stamp on Home's first show of the day. Always on for players; tools/qa/lib.mjs patches it off in memory for the
-- scenarios that predate the ledger (their gold and screens stay as they were), and the ledger's own scenarios turn it
-- back on. It is not a setting.
UIL.AUTO = true

local PANEL_W, PANEL_H = 352, 330
local CELL_W, CELL_H, CELL_GAP = 76, 74, 6
local SEAL = 38
local SEAL_TEX = "Interface\\AddOns\\PuzzlesPeons\\Media\\Ledger\\seal"
local LEVEL = 30   -- above the nav strip (+20) and the pickers (+25), below the confirm dialog (+40)

local function cellPos(day)
  -- Days 1 to 4 on the first row; 5 and 6 on the second, with day 7 a double cell beside them.
  local x0 = math.floor((PANEL_W - (CELL_W * 4 + CELL_GAP * 3)) / 2)
  if day <= 4 then return x0 + (day - 1) * (CELL_W + CELL_GAP), 0, CELL_W end
  if day <= 6 then return x0 + (day - 5) * (CELL_W + CELL_GAP), 1, CELL_W end
  return x0 + 2 * (CELL_W + CELL_GAP), 1, CELL_W * 2 + CELL_GAP
end

local function createCell(page, day)
  local c = CreateFrame("Frame", nil, page, "BackdropTemplate")
  local x, row, w = cellPos(day)
  c:SetSize(w, CELL_H)
  c.home = { x = x, y = -(row * (CELL_H + CELL_GAP)) }
  c:SetPoint("TOPLEFT", page, "TOPLEFT", c.home.x, c.home.y)
  Theme.ApplyBackdrop(c, "thin")
  c.bg = c:CreateTexture(nil, "BACKGROUND")
  c.bg:SetPoint("TOPLEFT", 2, -2)
  c.bg:SetPoint("BOTTOMRIGHT", -2, 2)
  c.label = W.Text(c, "small", "Day " .. fmtInt(day), "dim")
  c.label:SetPoint("TOP", 0, -5)
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetSize(28, 28)
  c.icon:SetPoint("CENTER", 0, 2)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.amount = W.Text(c, "small", nil, "white", "OVERLAY")
  c.amount:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", 2, -1)
  c.what = W.Text(c, "small", nil, "text")
  c.what:SetPoint("BOTTOM", 0, 5)
  c.what:SetWidth(w - 6)
  if c.what.SetWordWrap then c.what:SetWordWrap(false) end
  c.seal = c:CreateTexture(nil, "OVERLAY", nil, 2)
  c.seal:SetTexture(SEAL_TEX)
  c.seal:SetSize(SEAL, SEAL)
  c.seal:SetPoint("CENTER", c, "CENTER", math.floor(w / 2) - 16, 10)
  if c.seal.SetRotation then c.seal:SetRotation(-0.26) end
  c.seal:Hide()
  c.dust = c:CreateTexture(nil, "OVERLAY", nil, 1)
  c.dust:SetTexture(ns.OrbArt.Media("ring"))
  c.dust:SetBlendMode("ADD")
  c.dust:SetVertexColor(1, 0.78, 0.45)
  c.dust:SetPoint("CENTER", c.seal, "CENTER", 0, 0)
  c.dust:Hide()
  return c
end

-- stamping: today's seal is about to come down (the animation shows it); otherwise a stamped day shows its seal.
local function paintCell(c, line, isToday, stamping)
  c.line = line
  c.icon:SetTexture(line.icon)
  c.amount:SetText(line.amount or "")
  c.what:SetText(line.short or "")
  local seven = line.day == 7
  local gold = Theme.colors.goldBright
  if seven then
    c.bg:SetColorTexture(0.32, 0.22, 0.06, 0.92)
  elseif line.stamped then
    c.bg:SetColorTexture(0.2, 0.15, 0.1, 0.9)
  else
    c.bg:SetColorTexture(0.12, 0.09, 0.06, 0.88)
  end
  local e = (isToday or seven) and gold or Theme.colors.borderDim
  c:SetBackdropBorderColor(e[1], e[2], e[3], 1)
  Theme.SetColor(c.label, isToday and "goldBright" or (seven and "gold" or "dim"))
  Theme.SetColor(c.what, line.stamped and "dim" or "text")
  if c.icon.SetDesaturated then c.icon:SetDesaturated(line.stamped and not isToday) end
  c.icon:SetAlpha((line.stamped and not isToday) and 0.6 or 1)
  c.seal:SetShown(line.stamped and not (isToday and stamping))
  c.seal:SetSize(SEAL, SEAL)
  c.seal:SetAlpha(0.95)
  c.dust:Hide()
end

local function create()
  local f = CreateFrame("Button", nil, UI.frame and UI.frame.content or UIParent)
  f:SetAllPoints()
  f:SetFrameLevel(f:GetParent():GetFrameLevel() + LEVEL)
  f:EnableMouse(true)
  if f.EnableMouseWheel then
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function() end)
  end
  f.dim = f:CreateTexture(nil, "BACKGROUND")
  f.dim:SetAllPoints()
  f.dim:SetColorTexture(0, 0, 0, 0.62)

  local p = W.Panel(f, "leather")
  p:SetSize(PANEL_W, PANEL_H)
  p:SetPoint("CENTER", 0, 18)
  f.panel = p
  -- A warm lamp-light glow at the top of the page, like the light over the innkeeper's counter.
  p.lamp = p:CreateTexture(nil, "BORDER")
  p.lamp:SetTexture(ns.OrbArt.Media("glow"))
  p.lamp:SetBlendMode("ADD")
  p.lamp:SetVertexColor(1, 0.7, 0.32, 0.38)
  p.lamp:SetSize(PANEL_W * 0.9, 120)
  p.lamp:SetPoint("TOP", 0, 30)

  p.iconWell = W.Panel(p, "inset")
  p.iconWell:SetSize(40, 40)
  p.iconWell:SetPoint("TOPLEFT", 12, -12)
  local gb = Theme.colors.goldBright
  p.iconWell:SetBackdropBorderColor(gb[1], gb[2], gb[3], 1)
  p.icon = p.iconWell:CreateTexture(nil, "ARTWORK")
  p.icon:SetPoint("TOPLEFT", 3, -3)
  p.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  p.icon:SetTexture(Theme.Icon("innkeeper"))

  p.title = W.Text(p, "header", "The Innkeeper's Ledger", "goldBright")
  p.title:SetPoint("TOPLEFT", p.iconWell, "TOPRIGHT", 10, -2)
  p.sub = W.Text(p, "small", nil, "text")
  p.sub:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -3)
  p.sub:SetWidth(PANEL_W - 12 - 40 - 10 - 12)
  p.sub:SetJustifyH("LEFT")
  if p.sub.SetWordWrap then p.sub:SetWordWrap(false) end

  p.rule = W.Line(p, "gold", 0.6)
  p.rule:SetPoint("TOPLEFT", 14, -60)
  p.rule:SetPoint("TOPRIGHT", -14, -60)

  p.page = CreateFrame("Frame", nil, p)
  p.page:SetSize(PANEL_W, CELL_H * 2 + CELL_GAP)
  p.page:SetPoint("TOPLEFT", 0, -70)
  p.cells = {}
  for day = 1, 7 do p.cells[day] = createCell(p.page, day) end

  p.today = W.Text(p, "normal", nil, "goldBright")
  p.today:SetPoint("TOP", p.page, "BOTTOM", 0, -10)
  p.today:SetWidth(PANEL_W - 24)
  p.next = W.TextBlock(p, "small", PANEL_W - 28, nil, "text")
  p.next:SetPoint("TOP", p.today, "BOTTOM", 0, -4)
  p.next:SetJustifyH("CENTER")

  -- The reward rising out of today's cell.
  p.reward = W.Text(p, "normal", nil, "goldBright", "OVERLAY")
  p.reward:Hide()

  p.ok = W.Button(p, {
    text = "Continue", width = 120, height = 24, style = "primary",
    tooltip = "Continue", tooltipBody = "Closes the ledger. Come back tomorrow for the next line.",
    onClick = function() UIL.Close() end,
  })
  p.ok:SetPoint("BOTTOM", 0, 12)
  p.hint = W.Text(p, "small", "Click anywhere to skip.", "dim")
  p.hint:SetPoint("BOTTOM", p.ok, "TOP", 0, 4)

  f:SetScript("OnClick", function() UIL.Click() end)
  p:EnableMouse(true)
  p:SetScript("OnMouseUp", function() UIL.Click() end)
  f.timeline = W.Timeline(f)
  f:Hide()
  UI.PushOverlay(function() UIL.Close() end, f) -- Esc closes it first (MainFrame's overlay stack)
  return f
end

local function frame()
  if not UIL.frame then UIL.frame = create() end
  return UIL.frame
end

function UIL.IsShown()
  return UIL.frame ~= nil and UIL.frame:IsShown()
end

-- A click: skips the stamp to its end while it plays, closes the page after.
function UIL.Click()
  local f = UIL.frame
  if not f then return end
  if f.timeline:IsPlaying() then f.timeline:Finish() else UIL.Close() end
end

function UIL.Close()
  local f = UIL.frame
  if not f or not f:IsShown() then return end
  f.timeline:Stop()
  W.Sound("close")
  f:Hide()
end

-- Plays today's stamp on its cell (the end state is the same if it is skipped at any point).
local function playStamp(f, c, text)
  local p = f.panel
  local tl = f.timeline
  tl:Stop()
  f:SetAlpha(0)
  c.seal:Show()
  c.seal:SetAlpha(0)
  p.reward:SetText(text)
  p.reward:ClearAllPoints()
  p.reward:SetPoint("BOTTOM", c, "TOP", 0, -14)
  p.reward:SetAlpha(0)
  p.reward:Show()
  local sx, sy = c.home.x, c.home.y
  tl:Add(0, 0.22, function(t) f:SetAlpha(t) end)
  -- The seal comes down from above the page, big and faint, and lands hard.
  tl:Add(0.45, 0.28, function(t)
    local e = t * t
    local size = SEAL * (2.6 - 1.6 * e)
    c.seal:SetSize(size, size)
    c.seal:SetAlpha(math.min(0.95, 0.15 + e))
  end)
  -- The thud: a ring of dust and a short shake of the cell.
  tl:Add(0.73, 0.45, function(t)
    if t >= 1 then c.dust:Hide() return end
    c.dust:Show()
    local size = SEAL * (1 + 1.6 * t)
    c.dust:SetSize(size, size)
    c.dust:SetAlpha(0.85 * (1 - t))
  end)
  tl:Add(0.73, 0.2, function(t)
    local k = (1 - t) * 3
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", c:GetParent(), "TOPLEFT", sx + math.floor(math.sin(t * 30) * k + 0.5), sy)
  end)
  tl:Add(0.73, 0, function()
    if tl:IsPlaying() then W.Sound("coin") end
    c.icon:SetDesaturated(false)
  end)
  -- The reward rises out of the cell and fades (the line under the page keeps saying what today paid).
  tl:Add(0.85, 1.1, function(t)
    p.reward:ClearAllPoints()
    p.reward:SetPoint("BOTTOM", c, "TOP", 0, -14 + math.floor(18 * W.EaseOut(math.min(1, t * 2))))
    p.reward:SetAlpha(t < 0.3 and t / 0.3 or math.max(0, (1 - t) / 0.7))
    p.reward:SetShown(t < 1)
  end)
  tl:Add(1.35, 0, function() p.hint:SetText("") end)
  tl:Play()
end

-- Opens the page. ev: the stamp just committed (Game.stampLedger's event), or nil to show the page as it stands.
function UIL.Show(ev)
  local D = UI.Data
  local info = D.ledger and D.ledger() or nil
  if not info then return false end
  local f = frame()
  local p = f.panel
  f.timeline:Stop()
  local todayDay = ev and ev.day or (info.today and info.done or nil)
  p.sub:SetText("Page " .. fmtInt(info.page) .. ". A line for every day you stop by.")
  for day, c in ipairs(p.cells) do
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", c:GetParent(), "TOPLEFT", c.home.x, c.home.y)
    paintCell(c, info.lines[day], day == todayDay, ev ~= nil)
  end
  local nextLine = info.lines[(todayDay or info.done) % 7 + 1]
  if ev then
    p.today:SetText("Today: " .. D.ledgerPaidText(ev))
  elseif info.today then
    p.today:SetText("Today's line is stamped.")
  else
    p.today:SetText("Today's line waits for you.")
  end
  local nextText = todayDay == 7 and "Tomorrow a new page starts with " or "Tomorrow: "
  p.next:SetText(nextText .. (nextLine and nextLine.short or "") .. ". Miss a day and the ledger waits; it never starts over.")
  p.next:SetHeight(W.TextHeight(p.next, 2))
  p.reward:Hide()
  p.hint:SetText(ev and "Click anywhere to skip." or "")
  f:SetAlpha(1)
  f:Show()
  if ev and todayDay then
    playStamp(f, p.cells[todayDay], "+" .. D.ledgerPaidText(ev))
  end
  return true
end

-- Home's first show of the day: stamps today's line and opens the page. Quietly does nothing when the stamp is not due
-- (already stamped, no clock yet, no starter) or the auto-stamp is off.
function UIL.Check()
  if not UIL.AUTO then return false end
  local D = UI.Data
  if not (D.ledgerDue and D.ledgerDue()) then return false end
  -- #81: never over a Home the new player has not seen yet: the Ledger opens once the first run is over.
  if D.systemOpen and not D.systemOpen("ledger") then return false end
  if W.ConfirmShown and W.ConfirmShown() then return false end
  local ev = D.stampLedger()
  if not ev then return false end
  if UI.RefreshCurrency then UI.RefreshCurrency() end
  return UIL.Show(ev)
end
