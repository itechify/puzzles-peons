local ADDON, ns = ...
local COLS, ROWS, CELL = ns.COLS, ns.ROWS, ns.CELL

local board, cells, held, heldTex, values
local stats = { swaps = 0, enters = 0, timerFired = 0, animFinished = 0 }
ns.stats = stats

---------------------------------------------------------------- main window
local main = CreateFrame("Frame", "GridFixtureFrame", UIParent, "BackdropTemplate")
main:SetSize(COLS * CELL + 40, ROWS * CELL + 100)
main:SetPoint("CENTER")
main:SetFrameStrata("DIALOG")
main:SetBackdrop({
  bgFile = "Interface\\Buttons\\WHITE8x8",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
main:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
main:SetMovable(true)
main:EnableMouse(true)
main:SetClampedToScreen(true)
main:RegisterForDrag("LeftButton")
main:SetScript("OnDragStart", main.StartMoving)
main:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local p, _, rp, x, y = self:GetPoint()
  GridFixtureDB.pos = { p, rp, x, y }
end)
tinsert(UISpecialFrames, "GridFixtureFrame")

local title = main:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 0, -14)
title:SetText("Grid |cff88ccffFixture|r")

-- client-art icon, tinted through SetVertexColor (exercises image tinting in the renderer)
local icon = main:CreateTexture("GridFixtureIcon", "ARTWORK")
icon:SetSize(24, 24)
icon:SetPoint("TOPLEFT", 14, -10)
icon:SetTexture("Interface\\Icons\\INV_Misc_Head_Murloc_01")
icon:SetVertexColor(1, 0.45, 0.45)

local close = CreateFrame("Button", nil, main, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -4, -4)

local movesText = main:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
movesText:SetPoint("TOPLEFT", 20, -40)

local bar = CreateFrame("StatusBar", nil, main)
bar:SetSize(120, 10)
bar:SetPoint("TOPRIGHT", -20, -42)
bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
bar:SetStatusBarColor(0.2, 0.8, 0.3)
bar:SetMinMaxValues(0, 10)
bar:SetValue(0)

---------------------------------------------------------------- board
board = CreateFrame("Frame", "GridFixtureBoard", main)
board:SetSize(COLS * CELL, ROWS * CELL)
board:SetPoint("BOTTOM", 0, 20)
board:EnableMouse(true)

local bg = board:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0.12, 0.1, 0.08, 1)

cells = {}
for r = 1, ROWS do
  cells[r] = {}
  for c = 1, COLS do
    local t = board:CreateTexture(nil, "ARTWORK")
    t:SetSize(CELL - 6, CELL - 6)
    t:SetPoint("TOPLEFT", (c - 1) * CELL + 3, -(r - 1) * CELL - 3)
    local mask = board:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    mask:SetAllPoints(t)
    t:AddMaskTexture(mask)
    cells[r][c] = t
  end
end

heldTex = board:CreateTexture(nil, "OVERLAY")
heldTex:SetSize(CELL, CELL)
heldTex:Hide()

local function paint()
  for r = 1, ROWS do
    for c = 1, COLS do
      local col = ns.COLORS[values[r][c]]
      cells[r][c]:SetColorTexture(col[1], col[2], col[3], 1)
      cells[r][c]:SetAlpha((held and held.r == r and held.c == c) and 0.35 or 1)
    end
  end
  movesText:SetText(string.format("Moves: %d  Swaps: %d", GridFixtureDB.moves, stats.swaps))
  bar:SetValue(GridFixtureDB.moves % 10)
end

local function cellAtCursor()
  local x, y = GetCursorPosition()
  local s = board:GetEffectiveScale()
  x, y = x / s, y / s
  local c = math.floor((x - board:GetLeft()) / CELL) + 1
  local r = math.floor((board:GetTop() - y) / CELL) + 1
  if c >= 1 and c <= COLS and r >= 1 and r <= ROWS then return r, c end
end

board:SetScript("OnMouseDown", function(self, button)
  if button ~= "LeftButton" then return end
  local r, c = cellAtCursor()
  if not r then return end
  held = { r = r, c = c }
  local col = ns.COLORS[values[r][c]]
  heldTex:SetColorTexture(col[1], col[2], col[3], 0.9)
  heldTex:Show()
  paint()
end)

board:SetScript("OnUpdate", function(self)
  if not held then return end
  if not IsMouseButtonDown("LeftButton") then return end
  local x, y = GetCursorPosition()
  local s = self:GetEffectiveScale()
  heldTex:ClearAllPoints()
  heldTex:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
  local r, c = cellAtCursor()
  if r and (r ~= held.r or c ~= held.c) then
    values[r][c], values[held.r][held.c] = values[held.r][held.c], values[r][c]
    held.r, held.c = r, c
    stats.swaps = stats.swaps + 1
    PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
    paint()
  end
end)

board:SetScript("OnMouseUp", function(self, button)
  if not held then return end
  held = nil
  heldTex:Hide()
  GridFixtureDB.moves = GridFixtureDB.moves + 1
  GridFixtureDB.board = ns.BoardString(values)
  paint()
  C_Timer.After(0.25, function() stats.timerFired = stats.timerFired + 1 end)
end)

---------------------------------------------------------------- shuffle button + animation + tooltip
local shuffle = CreateFrame("Button", "GridFixtureShuffle", main, "UIPanelButtonTemplate")
shuffle:SetSize(90, 22)
shuffle:SetPoint("TOPLEFT", 20, -58)
shuffle:SetText("Shuffle")

local pulse = board:CreateAnimationGroup()
local fadeOut = pulse:CreateAnimation("Alpha")
fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0.2); fadeOut:SetDuration(0.2); fadeOut:SetOrder(1)
local fadeIn = pulse:CreateAnimation("Alpha")
fadeIn:SetFromAlpha(0.2); fadeIn:SetToAlpha(1); fadeIn:SetDuration(0.2); fadeIn:SetOrder(2)
pulse:SetScript("OnFinished", function() stats.animFinished = stats.animFinished + 1 end)
ns.pulse = pulse

shuffle:SetScript("OnClick", function()
  GridFixtureDB.seed = (GridFixtureDB.seed * 48271) % 2147483647
  values = ns.NewBoard(GridFixtureDB.seed)
  GridFixtureDB.board = ns.BoardString(values)
  pulse:Play()
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
  paint()
end)
shuffle:SetScript("OnEnter", function(self)
  stats.enters = stats.enters + 1
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText("Shuffle")
  GameTooltip:AddLine("Re-rolls the board from the saved seed.", 1, 1, 1, true)
  GameTooltip:Show()
end)
shuffle:SetScript("OnLeave", function() GameTooltip:Hide() end)

---------------------------------------------------------------- events, slash, compartment
local wasShownBeforeCombat = false
main:RegisterEvent("ADDON_LOADED")
main:RegisterEvent("PLAYER_REGEN_DISABLED")
main:RegisterEvent("PLAYER_REGEN_ENABLED")
main:RegisterEvent("PLAYER_LOGOUT")
main:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    GridFixtureDB = GridFixtureDB or { moves = 0, seed = 12345, loads = 0 }
    GridFixtureDB.loads = (GridFixtureDB.loads or 0) + 1
    values = ns.NewBoard(GridFixtureDB.seed)
    if GridFixtureDB.board then
      local r = 1
      for row in string.gmatch(GridFixtureDB.board, "[^/]+") do
        for c = 1, COLS do values[r][c] = tonumber(string.sub(row, c, c)) end
        r = r + 1
      end
    end
    if GridFixtureDB.pos then
      local p = GridFixtureDB.pos
      self:ClearAllPoints()
      self:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    paint()
  elseif event == "PLAYER_REGEN_DISABLED" then
    wasShownBeforeCombat = self:IsShown()
    GridFixtureDB.combatLockdownDuringEvent = InCombatLockdown()
    self:Hide()
  elseif event == "PLAYER_REGEN_ENABLED" then
    if wasShownBeforeCombat then self:Show() end
  elseif event == "PLAYER_LOGOUT" then
    GridFixtureDB.loggedOut = true
  end
end)

SLASH_GRIDFIXTURE1 = "/grid"
SLASH_GRIDFIXTURE2 = "/gf"
SlashCmdList.GRIDFIXTURE = function(msg)
  if msg == "reset" then
    GridFixtureDB.moves = 0
    paint()
    print("Grid fixture reset")
  else
    main:SetShown(not main:IsShown())
  end
end

function GridFixture_OnCompartmentClick() main:SetShown(not main:IsShown()) end
function GridFixture_OnCompartmentEnter(_, button)
  GameTooltip:SetOwner(button, "ANCHOR_LEFT")
  GameTooltip:SetText("Grid Fixture")
  GameTooltip:Show()
end
function GridFixture_OnCompartmentLeave() GameTooltip:Hide() end

-- Test hook (prefixed with the addon name so it is an allowed global).
function GridFixture_State()
  return ns.BoardString(values), stats.swaps, stats.timerFired, stats.animFinished, stats.enters
end
