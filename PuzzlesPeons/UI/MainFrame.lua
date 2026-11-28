local ADDON, ns = ...
-- The window (PuzzlesPeonsFrame) and screen switching.
--
--   ns.UI.frame            the window; ns.UI.frame.content is the 400 x 660 area screens are built in
--   ns.UI.Show(name, ...)  switch screens (opens the window if it is closed)
--   ns.UI.Open(quiet) / Close() / Toggle() / IsShown()   quiet = no open sound (reopening after combat)
--   ns.UI.MinScale()       the smallest window scale allowed right now (depends on the UI scale)
--   ns.UI.Refresh()        re-run show() on the current screen
--   ns.UI.RefreshCurrency() repaint the Candle balance in the title bar
--   ns.UI.Route()          which screen the saved state calls for
--   ns.UI.ResetWindow()    default position and scale
--   ns.UI.hideReason       "user" (close button, Esc) or "combat" (set by Main.lua) while a screen's hide()
--                          runs because the window closed; nil when hide() runs because of a screen switch
--   ns.UI.NAV_H            height of the nav strip that overlays the bottom of the content area on the
--                          screens in NAV_SCREENS; those screens keep that strip empty
--
-- The window size never changes. The saved geometry is db.window = { x, y, scale, screen }: x, y is the
-- top-left corner in UIParent units, so the corner stays put while the grip changes the scale.
--
-- Scale limits: SCALE_FLOOR..MAX_SCALE is what a saved scale may be at all; anything else is not a scale
-- this window ever saved, so it is replaced by the default. Inside that range the window is also kept at
-- or above UI.MinScale(), the scale at which a 64 px board cell is still MIN_CELL_PX screen pixels wide. A 7 x 6 board has 53 px cells,
-- so while one is on screen the floor uses 53 (UI.SetBoardCell): at UI scale 1.0 the window can still shrink to 0.70 (37 px cells);
-- at UI scale 0.64 the floor would be 1.06, which the window cannot exceed, so it stops at 1.0 and the cell is 34 px (2 px under
-- MIN_CELL_PX, accepted: the cell is still 34 x 34 and the drag hysteresis 4 px).

local Theme = ns.Theme
local W = ns.Widgets

local UI = ns.UI or {}
ns.UI = UI
ns.Screens = ns.Screens or {}

local CONTENT_W, CONTENT_H = 400, 660
local PAD = 12          -- the dialog border's thickness around the content
local TITLE_H = 28
local FRAME_W = CONTENT_W + PAD * 2
local FRAME_H = CONTENT_H + TITLE_H + PAD * 2
local SCALE_FLOOR, MAX_SCALE = 0.7, 1.4
local BOARD_CELL, MIN_CELL_PX = 64, 36
local boardCell = BOARD_CELL   -- the cell of the board on show: 64 px (6 x 5), or 53 px while a 7 x 6 run is on screen
local CANDLE_METER_W = 36     -- width of the meter line under the Candle balance

UI.CONTENT_W, UI.CONTENT_H = CONTENT_W, CONTENT_H
UI.NAV_H = 40
UI.MIN_SCALE, UI.MAX_SCALE = SCALE_FLOOR, MAX_SCALE

-- Screens that show the nav strip, and are remembered as "where the player was".
local NAV_SCREENS = { home = true, dungeons = true, team = true, recruit = true, book = true, settings = true, bounties = true,
  help = true } -- 1.0 (T2): How to play keeps the nav strip

local function clamp(x, lo, hi)
  if x < lo then return lo end
  if x > hi then return hi end
  return x
end

---------------------------------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------------------------------

local frame = CreateFrame("Frame", "PuzzlesPeonsFrame", UIParent, "BackdropTemplate")
UI.frame = frame
frame:Hide()
frame:SetSize(FRAME_W, FRAME_H)
frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
frame:SetFrameStrata("HIGH")
frame:SetToplevel(true)        -- a click anywhere on the window raises it
frame:EnableMouse(true)        -- and never falls through to the world
frame:SetMovable(true)
frame:SetClampedToScreen(true)
-- The wheel over the window must not zoom the game camera. Scroll lists have their own handler, which
-- takes the wheel first because they are children; everywhere else it stops here and does nothing.
frame:EnableMouseWheel(true)
frame:SetScript("OnMouseWheel", function() end)

-- Fill: the parchment grain, tinted to dark wood. The border is the classic dialog border. Both fill
-- textures stay on the BACKGROUND layer: the backdrop's edge pieces are on BORDER and must draw over them.
do
  local fill = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
  fill:SetPoint("TOPLEFT", 10, -10)
  fill:SetPoint("BOTTOMRIGHT", -10, 10)
  fill:SetColorTexture(0.05, 0.04, 0.03, 1)
  local grain = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  grain:SetPoint("TOPLEFT", 10, -10)
  grain:SetPoint("BOTTOMRIGHT", -10, 10)
  grain:SetTexture(Theme.Tex("parchment"))
  grain:SetVertexColor(0.30, 0.22, 0.15, 0.55)
  Theme.ApplyBackdrop(frame, "windowFrame", nil, { 1, 1, 1, 1 })
end

-- Esc closes the window. While a panel is up over a screen, the overlay code below swaps this entry for its catcher.
if type(UISpecialFrames) == "table" then
  table.insert(UISpecialFrames, "PuzzlesPeonsFrame")
end

-- The Key Bindings menu (Bindings.xml): its own section with one key, "Open or close the window".
BINDING_HEADER_PUZZLESPEONS = "Puzzles & Peons"
BINDING_NAME_PUZZLESPEONS_TOGGLE = "Open or close the window"

local function windowTable()
  local db = ns.db
  if not db then return nil end
  if type(db.window) ~= "table" then db.window = {} end
  return db.window
end

local function parentSize()
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  if not w or w <= 0 then w = 1024 end
  if not h or h <= 0 then h = 768 end
  return w, h
end

-- The smallest scale the window may have: a board cell must stay at least MIN_CELL_PX pixels wide, so the
-- floor rises as the game's UI scale drops (0.88 at UI scale 0.64). Never above 1.0. Asked for when it is
-- needed, never cached: UIParent's scale is not final while the addon loads and the player can change it.
function UI.MinScale()
  local es = UIParent:GetEffectiveScale()
  if not es or es <= 0 then return SCALE_FLOOR end
  local s = math.ceil(MIN_CELL_PX / (boardCell * es) * 100 - 0.001) / 100
  return clamp(s, SCALE_FLOOR, 1)
end

-- The largest scale up to 1 at which the whole window fits on screen.
local function defaultScale()
  local _, h = parentSize()
  return clamp(math.floor((h - 40) / FRAME_H * 100) / 100, UI.MinScale(), 1)
end

-- Puts the window's top-left corner at (x, y) UIParent units, at scale s.
local function place(x, y, s)
  frame:SetScale(s)
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
end

local function placeDefault()
  local s = defaultScale()
  frame:SetScale(s)
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

-- Top-left corner in UIParent units, from the live frame (nil before the first layout).
local function corner()
  local s = frame:GetScale()
  local left, top = frame:GetLeft(), frame:GetTop()
  if not left or not top then return nil end
  return left * s, top * s, s
end

local function saveWindow()
  local win = windowTable()
  if not win then return end
  local x, y, s = corner()
  if x then
    win.x, win.y = x, y
  end
  win.scale = s or frame:GetScale()
  -- db.window.scale is the one the shell restores; settings.scale (in the save schema) mirrors it.
  local db = ns.db
  if type(db.settings) == "table" then db.settings.scale = win.scale end
end

-- Restores the saved position and scale. A position that would leave the title bar off screen (a smaller
-- monitor, a different UI scale) falls back to the centre.
-- final: UIParent has its real size and scale (the first show), so a corrected scale may be written back.
-- The call at ADDON_LOADED only positions the frame.
function UI.ApplyWindow(final)
  local win = windowTable()
  local x, y, s = win and tonumber(win.x), win and tonumber(win.y), win and tonumber(win.scale)
  -- A missing or impossible scale (hand-edited or damaged data) is not clamped to the nearest limit: the
  -- player never chose 1.4, so they get the default. A real saved scale that is now too small for the
  -- current UI scale is raised to the minimum.
  if not s or s ~= s or s < SCALE_FLOOR - 0.001 or s > MAX_SCALE + 0.001 then
    s = defaultScale()
  end
  s = clamp(s, UI.MinScale(), MAX_SCALE)
  if final and win then
    if win.scale ~= nil then win.scale = s end
    -- settings.scale (in the save schema) mirrors the scale in use.
    local db = ns.db
    if db and type(db.settings) == "table" then db.settings.scale = s end
  end
  local pw, ph = parentSize()
  if x and y and x > -FRAME_W * s + 120 and x < pw - 120 and y > 120 and y < ph + 8 then
    place(x, y, s)
  else
    frame:SetScale(s)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    -- Forget the position only once the screen size is known for sure.
    if win and final then win.x, win.y = nil, nil end
  end
  UI.windowApplied = true
end

-- Tells the window which board cell is on show (nil = the standard 64 px). A larger floor lifts the window now.
function UI.SetBoardCell(px)
  boardCell = (tonumber(px) and tonumber(px) > 0) and tonumber(px) or BOARD_CELL
  if frame:GetScale() < UI.MinScale() - 0.001 then
    local x, y = corner()
    if x then place(x, y, UI.MinScale()) else frame:SetScale(UI.MinScale()) end
    saveWindow()
  end
end

function UI.ResetWindow()
  local win = windowTable()
  if win then win.x, win.y, win.scale = nil, nil, nil end
  placeDefault()
  local db = ns.db
  if db and type(db.settings) == "table" then db.settings.scale = frame:GetScale() end
  UI.windowApplied = true
end

function UI.GetScale()
  return frame:GetScale()
end

---------------------------------------------------------------------------------------------------
-- Title bar: icon, title, close button; drag to move
---------------------------------------------------------------------------------------------------

local titleBar = CreateFrame("Frame", nil, frame)
titleBar:SetPoint("TOPLEFT", PAD, -PAD)
titleBar:SetPoint("TOPRIGHT", -PAD, -PAD)
titleBar:SetHeight(TITLE_H - 2)
titleBar:EnableMouse(true)
titleBar:RegisterForDrag("LeftButton")
frame.titleBar = titleBar

do
  local bg = titleBar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  local c = Theme.colors.titleBar
  bg:SetColorTexture(c[1], c[2], c[3], 1)
  local sheen = titleBar:CreateTexture(nil, "BORDER")
  sheen:SetPoint("TOPLEFT", 0, 0)
  sheen:SetPoint("BOTTOMRIGHT", titleBar, "RIGHT", 0, 0)
  sheen:SetColorTexture(1, 1, 1, 0.06)
  local rule = W.Line(titleBar, "titleBarEdge", 1)
  rule:SetPoint("BOTTOMLEFT", 0, 0)
  rule:SetPoint("BOTTOMRIGHT", 0, 0)
  rule:SetHeight(2)

  local icon = titleBar:CreateTexture(nil, "ARTWORK")
  icon:SetSize(20, 20)
  icon:SetPoint("LEFT", 6, 1)
  icon:SetTexture(Theme.Icon("murloc"))
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  local title = W.Text(titleBar, "normal", "Puzzles & Peons", "gold")
  title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
  frame.title = title

  -- Candles (the earned currency, Core/Economy.lua): the balance and, under it, a thin line for the meter
  -- that kills and quests fill. Hover it for the recent earnings. It sits left of the Menu and close
  -- buttons on every screen, straight above the gold on Home and Team.
  local candles = CreateFrame("Frame", nil, titleBar)
  candles:SetSize(60, 20)
  candles:SetPoint("RIGHT", -92, 1)
  candles.icon = candles:CreateTexture(nil, "ARTWORK")
  candles.icon:SetSize(16, 16)
  candles.icon:SetPoint("RIGHT", 0, 0)
  candles.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  candles.text = W.Text(candles, "highlight", "0", "goldBright")
  candles.text:SetPoint("RIGHT", candles.icon, "LEFT", -4, 0)
  candles.track = candles:CreateTexture(nil, "BACKGROUND")
  candles.track:SetSize(CANDLE_METER_W, 2)
  candles.track:SetPoint("BOTTOMRIGHT", candles.icon, "BOTTOMLEFT", -4, -3)
  candles.track:SetColorTexture(0, 0, 0, 0.55)
  candles.fill = candles:CreateTexture(nil, "BORDER")
  candles.fill:SetHeight(2)
  candles.fill:SetPoint("LEFT", candles.track, "LEFT", 0, 0)
  local cg = Theme.colors.goldBright
  candles.fill:SetColorTexture(cg[1], cg[2], cg[3], 1)
  W.Tooltip.Attach(candles, function()
    local title, body = UI.Data.currencyTip()
    if type(body) == "table" and UI.CanRecruit() then
      body[#body + 1] = { "Click to spend them on a draw or in the shop.", "goldBright" }
    end
    return title, body
  end)
  -- A click on the balance opens the Recruit screen from any screen with the nav strip.
  candles:SetScript("OnMouseUp", function(_, button)
    if button and button ~= "LeftButton" then return end
    if UI.CanRecruit() and UI.current ~= "recruit" then
      W.Sound("tab")
      UI.Show("recruit")
    end
  end)
  candles:Hide()
  frame.candles = candles

  local rank = CreateFrame("Frame", nil, titleBar)
  rank:SetSize(86, 20)
  rank:SetPoint("RIGHT", candles, "LEFT", -8, 0)
  rank.text = W.Text(rank, "small", nil, "goldBright")
  rank.text:SetPoint("TOP", 0, 0)
  rank.track = rank:CreateTexture(nil, "BACKGROUND")
  rank.track:SetSize(86, 3)
  rank.track:SetPoint("BOTTOMLEFT", 0, 0)
  rank.track:SetColorTexture(0, 0, 0, 0.65)
  rank.xp = rank:CreateTexture(nil, "BORDER")
  rank.xp:SetHeight(3)
  rank.xp:SetPoint("LEFT", rank.track, "LEFT")
  rank.xp:SetColorTexture(0.94, 0.67, 0.25, 1)
  rank.rested = rank:CreateTexture(nil, "ARTWORK")
  rank.rested:SetHeight(3)
  local blue = Theme.colors.rested
  rank.rested:SetColorTexture(blue[1], blue[2], blue[3], 1)
  W.Tooltip.Attach(rank, function() return UI.Data.adventurerRankTip() end)
  rank:Hide()
  frame.adventurerRank = rank

  -- Right-aligned status; screens may set it with UI.SetStatus.
  local status = W.Text(titleBar, "small", "", "dim")
  status:SetPoint("RIGHT", candles, "LEFT", -8, 0)
  frame.status = status
end

local moving = false

local function stopMoving()
  if not moving then return end
  moving = false
  frame:StopMovingOrSizing()
  -- Our own db.window is the only record of the position: keep the client's layout cache out of it.
  if frame.SetUserPlaced then frame:SetUserPlaced(false) end
  local x, y, s = corner()
  if x then place(x, y, s) end
  saveWindow()
end

titleBar:SetScript("OnDragStart", function()
  moving = true
  frame:StartMoving()
end)
titleBar:SetScript("OnDragStop", stopMoving)
titleBar:SetScript("OnMouseUp", stopMoving)
titleBar:SetScript("OnEnter", function(self)
  W.Tooltip.Show(self, "Puzzles & Peons", "Drag to move the window.", "ANCHOR_TOPLEFT")
end)
titleBar:SetScript("OnLeave", W.Tooltip.Hide)

local closeButton = W.Button(titleBar, {
  text = "X", width = 24, height = 22, style = "danger", font = "small", sound = false,
  tooltip = "Close", tooltipBody = "Closes the window (Esc). Your progress is saved; /pp brings it back.",
  onClick = function() frame:Hide() end,
})
closeButton:SetPoint("RIGHT", -3, 1)
frame.closeButton = closeButton

-- The battle screen has no nav strip, so this is the way out of it: to the hub, where the Continue banner
-- leads back and the nav reaches Team and Settings (and Abandon run). Shown only during battle.
local menuButton = W.Button(titleBar, {
  text = "Menu", width = 54, height = 22, style = "quiet", font = "small", sound = "tab",
  tooltip = "Menu", tooltipBody = {
    "Dungeons, team and settings.",
    { "Your run stays as it is. \"Continue run\" brings you back.", "dim" },
  },
  onClick = function() UI.Show("home") end,
})
menuButton:SetPoint("RIGHT", closeButton, "LEFT", -4, 0)
menuButton:Hide()
frame.menuButton = menuButton

-- 1.0: "?" opens How to play (UI.Show("help")). It shows only once that screen exists, and never on the starter or
-- Results screens: Help has the nav strip, which would lead out of them.
local helpButton = W.Button(titleBar, {
  text = "?", width = 22, height = 22, style = "quiet", font = "small", sound = "tab",
  tooltip = "How to play", tooltipBody = "The rules of a run and what each screen is for.",
  -- 1.0: the open panels (the finale, the report, the away page, a picker) close first, so Help is not under them.
  onClick = function()
    if UI.CloseOverlays then UI.CloseOverlays() end
    if UI.current ~= "help" then UI.Show("help") end
  end,
})
helpButton:SetPoint("RIGHT", closeButton, "LEFT", -4, 0)
helpButton:Hide()
frame.helpButton = helpButton

local NO_HELP_BUTTON = { starter = true, results = true }
local CANDLES_X, CANDLES_X_WIDE = -92, -118

-- The right end of the title bar, right to left: close, "?" (when Help exists), Menu (battle only), then the Candles.
local function layoutTitleRight(name, helpOn)
  helpButton:SetShown(helpOn)
  menuButton:ClearAllPoints()
  menuButton:SetPoint("RIGHT", helpOn and helpButton or closeButton, "LEFT", -4, 0)
  menuButton:SetShown(name == "battle")
  frame.candles:ClearAllPoints()
  frame.candles:SetPoint("RIGHT", (helpOn and name == "battle") and CANDLES_X_WIDE or CANDLES_X, 1)
end

function UI.SetStatus(text)
  frame.status:SetText(text or "")
end

-- Can the Recruit screen be opened from where the player is? Only from the screens with the nav strip
-- (never out of a battle or a results screen), and only when this core has draws.
function UI.CanRecruit()
  local data = UI.Data
  return NAV_SCREENS[UI.current or ""] == true and data ~= nil and data.drawsOn ~= nil and data.drawsOn()
    and ns.Screens.recruit ~= nil
end

-- Repaints the Candle balance and its meter line. Nothing to do while the window is closed: OnShow calls it.
function UI.RefreshCurrency()
  local c = frame.candles
  if not c or not frame:IsShown() then return end
  local data = UI.Data
  local rank = frame.adventurerRank
  local infoRank = UI.current == "home" and data and data.adventurerRank()
  rank:SetShown(infoRank and true or false)
  if infoRank then
    rank.text:SetText("Rank " .. ns.Util.fmtInt(infoRank.rank))
    local width = rank.track:GetWidth()
    local xp = width * infoRank.xp / infoRank.nextXp
    local rested = (width - xp) * infoRank.restedRuns / infoRank.restCap
    rank.xp:SetWidth(math.max(0.01, xp))
    rank.xp:SetShown(xp > 0)
    rank.rested:ClearAllPoints()
    rank.rested:SetPoint("LEFT", rank.track, "LEFT", xp, 0)
    rank.rested:SetWidth(math.max(0.01, rested))
    rank.rested:SetShown(rested > 0)
  end
  -- #82: no balance on the starter screen, before the player has a team that can earn one.
  if not (data and data.hasCurrency and data.hasCurrency()) or UI.current == "starter" then
    c:Hide()
    return
  end
  local info = data.currency()
  c.icon:SetTexture(info.icon)
  c.text:SetText(info.text)
  c:SetWidth(math.max(CANDLE_METER_W, c.text:GetStringWidth() or 0) + 20)
  local w = info.meterSize > 0 and CANDLE_METER_W * info.meter / info.meterSize or 0
  c.fill:SetShown(w >= 1)
  c.fill:SetWidth(math.max(1, w))
  c:Show()
end

---------------------------------------------------------------------------------------------------
-- Scale grip (bottom-right corner): drag to scale between UI.MinScale() and 1.4, top-left corner fixed
---------------------------------------------------------------------------------------------------

-- The grip sits on the border's corner and reaches only a few pixels into the content area, so it can
-- never take a click meant for the bottom-right orb of the battle board.
local grip = CreateFrame("Button", nil, frame)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", -1, 1)
grip:SetFrameLevel(frame:GetFrameLevel() + 30)
frame.grip = grip

do
  -- A dark plate keeps the mark readable on the gold border.
  local plate = grip:CreateTexture(nil, "ARTWORK")
  plate:SetPoint("BOTTOMRIGHT", -1, 1)
  plate:SetSize(14, 14)
  plate:SetColorTexture(0, 0, 0, 0.6)
  -- Six dots in a triangle, the usual resize mark.
  grip.dots = {}
  local spots = { { 3, 3 }, { 7, 3 }, { 11, 3 }, { 3, 7 }, { 7, 7 }, { 3, 11 } }
  for i = 1, #spots do
    local dot = grip:CreateTexture(nil, "OVERLAY")
    dot:SetSize(2, 2)
    dot:SetPoint("BOTTOMRIGHT", -spots[i][1], spots[i][2])
    grip.dots[i] = dot
  end
end

local function paintGrip(hot)
  local c = hot and Theme.colors.white or Theme.colors.goldBright
  for i = 1, #grip.dots do grip.dots[i]:SetColorTexture(c[1], c[2], c[3], 1) end
end
paintGrip(false)

local function cursorInParent()
  local cx, cy = GetCursorPosition()
  local es = UIParent:GetEffectiveScale()
  if not cx or not es or es <= 0 then return nil end
  return cx / es, cy / es
end

local scaling

local function gripUpdate()
  local st = scaling
  if not st then
    grip:SetScript("OnUpdate", nil)
    return
  end
  local cx, cy = cursorInParent()
  if not cx then return end
  -- Distance of the cursor from the fixed corner, relative to where the drag started.
  local reach = (cx - st.x) + (st.y - cy)
  local s = clamp(st.scale * reach / st.reach, UI.MinScale(), MAX_SCALE)
  s = math.floor(s * 100 + 0.5) / 100
  if s ~= st.last then
    st.last = s
    place(st.x, st.y, s)
    if UI.onScaleChanged then UI.onScaleChanged(s) end
  end
end

local function stopScaling()
  if not scaling then return end
  scaling = nil
  grip:SetScript("OnUpdate", nil)
  saveWindow()
end

grip:SetScript("OnMouseDown", function(_, button)
  if button and button ~= "LeftButton" then return end
  local x, y, s = corner()
  local cx, cy = cursorInParent()
  if not x or not cx then return end
  local reach = (cx - x) + (y - cy)
  if reach <= 1 then return end
  scaling = { x = x, y = y, scale = s, reach = reach, last = s }
  place(x, y, s)
  grip:SetScript("OnUpdate", gripUpdate)   -- exists only while the grip is held
end)
grip:SetScript("OnMouseUp", stopScaling)
grip:SetScript("OnHide", stopScaling)
grip:SetScript("OnEnter", function(self)
  paintGrip(true)
  W.Tooltip.Show(self, "Resize", {
    "Drag to scale the window (" .. string.format("%d", math.floor(UI.MinScale() * 100 + 0.5)) .. "% to " ..
      string.format("%d", math.floor(MAX_SCALE * 100 + 0.5)) .. "%).",
    { "The smallest size keeps the orbs big enough to drag. Settings has a reset button.", "dim" },
  }, "ANCHOR_TOPLEFT")
end)
grip:SetScript("OnLeave", function()
  paintGrip(false)
  W.Tooltip.Hide()
end)

---------------------------------------------------------------------------------------------------
-- Content area and nav strip
---------------------------------------------------------------------------------------------------

local content = CreateFrame("Frame", nil, frame)
content:SetSize(CONTENT_W, CONTENT_H)
content:SetPoint("TOPLEFT", PAD, -(PAD + TITLE_H))
frame.content = content

local nav = CreateFrame("Frame", nil, content)
nav:SetPoint("BOTTOMLEFT", 0, 0)
nav:SetPoint("BOTTOMRIGHT", 0, 0)
nav:SetHeight(UI.NAV_H)
nav:SetFrameLevel(content:GetFrameLevel() + 20)
nav:Hide()
frame.nav = nav

local NAV_ITEMS = {
  { key = "home", label = "Dungeons", width = 68, tip = "Pick a dungeon and start a run." },
  { key = "team", label = "Team", width = 52, tip = "Edit your team, browse your collection, train and evolve creatures." },
  { key = "recruit", label = "Recruit", width = 60, tip = "Spend Candles on a recruit draw or in the shop, and Commendations at the Quartermaster." },
  { key = "book", label = "Book", width = 54, tip = "Every creature in the game, with what you own and what you have met so far." },
  { key = "bounties", label = "Bounties", width = 64, tip = "See this week's wanted posters and your Feats." },
  { key = "settings", label = "Settings", width = 60, tip = "Sound, animation and combat behaviour." },
}

do
  local rule = W.Line(nav, "goldDim", 0.6)
  rule:SetPoint("TOPLEFT", 0, 0)
  rule:SetPoint("TOPRIGHT", 0, 0)
  nav.buttons = {}
  local gap = 6
  local x = gap
  for _, item in ipairs(NAV_ITEMS) do
    local b = W.Button(nav, {
      text = item.label, width = item.width, height = 28, style = "quiet", sound = "tab",
      tooltip = item.label, tooltipBody = item.tip,
      onClick = function() UI.Show(item.key) end,
    })
    b:SetPoint("BOTTOMLEFT", x, 5)
    x = x + item.width + gap
    nav.buttons[item.key] = b
  end

  -- Team: a badge in the button's corner while a creature can evolve, and a line in its tooltip.
  local team = nav.buttons.team
  local badge = CreateFrame("Frame", nil, team)
  badge:SetSize(16, 16)
  badge:SetPoint("TOPRIGHT", 3, 4)
  badge:SetFrameLevel(team:GetFrameLevel() + 2)
  local edge = badge:CreateTexture(nil, "BACKGROUND")
  edge:SetAllPoints()
  edge:SetColorTexture(0.10, 0.06, 0.02, 1)
  local fill = badge:CreateTexture(nil, "BORDER")
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  local c = Theme.colors.goldBright
  fill:SetColorTexture(c[1], c[2], c[3], 1)
  local mark = W.Text(badge, "normalSmall", "!", { 0.25, 0.10, 0.02 })
  mark:SetPoint("CENTER", 0, 0)
  badge:Hide()
  nav.teamBadge = badge

  -- #81: a small "new" dot on a button whose system has just opened (Bounties, Recruit), out once its screen is seen.
  nav.dots = {}
  for _, key in ipairs({ "bounties", "recruit" }) do
    local dot = CreateFrame("Frame", nil, nav.buttons[key])
    dot:SetSize(10, 10)
    dot:SetPoint("TOPRIGHT", 2, 3)
    dot:SetFrameLevel(nav.buttons[key]:GetFrameLevel() + 2)
    local rim = dot:CreateTexture(nil, "BACKGROUND")
    rim:SetAllPoints()
    rim:SetColorTexture(0.10, 0.06, 0.02, 1)
    local core = dot:CreateTexture(nil, "BORDER")
    core:SetPoint("TOPLEFT", 2, -2)
    core:SetPoint("BOTTOMRIGHT", -2, 2)
    core:SetColorTexture(c[1], c[2], c[3], 1)
    dot:Hide()
    nav.dots[key] = dot
  end
  team:SetTip(function()
    local body = { NAV_ITEMS[2].tip }
    if nav.evolveName then
      body[#body + 1] = { nav.evolveName .. " can evolve now: pick it and press Evolve.", "goldBright" }
    end
    return NAV_ITEMS[2].label, body
  end)
end

-- Re-reads what the nav strip shows about the saved game (the Team badge). Screens call it after anything
-- that can make an evolution ready or use one up: training, evolving, spending gold.
function UI.RefreshNav()
  local uid, name = nil, nil
  local data = UI.Data
  if data and data.evolveReady then
    local ok, a, b = pcall(data.evolveReady)
    if ok then uid, name = a, b end
  end
  nav.evolveUid, nav.evolveName = uid, name
  nav.teamBadge:SetShown(uid ~= nil)
  -- #81: the staged systems. Bounties holds the weekly board and Feats: locked (with its gate in the tooltip) until
  -- one of them opens. A dot marks a system that opened since its screen was last seen, and its notice is queued.
  if data and data.systemOpen then
    local ok = pcall(function()
      local open = data.systemOpen("bounties") or data.systemOpen("feats")
      nav.buttons.bounties:SetOn(open, data.systemGate("feats"))
      nav.dots.bounties:SetShown(data.systemFresh("bounties") or data.systemFresh("feats"))
      nav.dots.recruit:SetShown(data.systemFresh("quartermaster"))
      if data.systemNews() > 0 and ns.Toasts then ns.Toasts.Poke() end
    end)
    if not ok then nav.buttons.bounties:SetOn(true) end
  end
end

---------------------------------------------------------------------------------------------------
-- Screens
---------------------------------------------------------------------------------------------------

local built = {}      -- [screen def] = frame (keyed by def, so an alias such as dungeons = home shares it)
local current         -- { name, def, frame }
local active = false  -- the current screen has had show() and not yet hide()
local pending         -- { name, args } requested while the window was closed

local function available(name)
  local def = ns.Screens[name]
  return def ~= nil and type(def.create) == "function"
end

local function leave()
  if not current then return end
  if active then
    active = false
    if current.def.hide then W.Safe(current.def.hide, current.frame) end
  end
  current.frame:Hide()
end

local function navKey(name)
  if name == "dungeons" then return "home" end
  return name
end

local function enter(name, ...)
  local def = ns.Screens[name]
  local screen = built[def]
  if not screen then
    local ok, made = W.Safe(def.create, content)
    if not ok or not made then return false end
    if made.GetNumPoints and made:GetNumPoints() == 0 then made:SetAllPoints(content) end
    built[def] = made
    screen = made
  end

  current = { name = name, def = def, frame = screen }
  UI.current = name

  local showNav = NAV_SCREENS[name] and true or false
  nav:SetShown(showNav)
  layoutTitleRight(name, available("help") and not NO_HELP_BUTTON[name])
  if showNav then
    local key = navKey(name)
    for k, b in pairs(nav.buttons) do b:SetSelected(k == key) end
    local win = windowTable()
    if win then win.screen = key end
    UI.RefreshNav()
  end

  screen:Show()
  active = true
  if def.show then W.Safe(def.show, screen, ...) end
  -- A screen change is when Candles from a finished run become visible, and a good moment for their toast.
  if ns.Toasts then ns.Toasts.Poke() else UI.RefreshCurrency() end
  return true
end

-- Which screen the saved state calls for when the window opens.
function UI.Route()
  local db = ns.db
  -- Without a loaded game there is nothing to route on: home explains what went wrong.
  if not db or not db.profile or not ns.Game then return "home" end
  if db.lastResult and available("results") then return "results" end
  if db.run and available("battle") then return "battle" end
  local profile = db.profile
  if not db.run and not (profile and profile.starter) and available("starter") then return "starter" end
  local last = type(db.window) == "table" and db.window.screen
  if not db.run and last and NAV_SCREENS[last] and available(last) then return last end
  return "home"
end

-- Switches to a screen. Extra arguments go to the screen's show(). An unknown or broken screen falls back to
-- home, so a missing battle screen still leaves the player somewhere useful.
function UI.Show(name, ...)
  if not frame:IsShown() then
    pending = { name = name, args = { n = select("#", ...), ... } }
    frame:Show()
    return
  end
  W.HideConfirm()
  W.Tooltip.Hide()
  if not available(name) then
    if name == "home" then return end
    name = "home"
    if not available(name) then return end
    leave()
    enter(name)
    return
  end
  leave()
  if not enter(name, ...) and name ~= "home" and available("home") then
    enter("home")
  end
end

function UI.Refresh()
  if frame:IsShown() and current and active and current.def.show then
    W.Safe(current.def.show, current.frame)
  end
end

-- quiet: no open sound. Main.lua passes it when the window comes back by itself after combat.
function UI.Open(quiet)
  if frame:IsShown() then return end
  UI.quietShow = quiet and true or nil
  frame:Show()
  UI.quietShow = nil
end

---------------------------------------------------------------------------------------------------
-- Overlays: Esc closes the top panel first
---------------------------------------------------------------------------------------------------
-- A panel over a screen (the Ledger, a picker, the Release panel, a Confirm) registers itself with
--   UI.PushOverlay(close, panel)   close(): closes it the way its own close button does; panel: its frame
-- and is on the overlay stack while it is visible: the panel's OnShow puts it on top and its OnHide takes it off, so
-- registering once (when the panel is made) covers every way it opens and closes. Without a panel, the entry stays until
-- UI.PopOverlay(close) or until Esc uses it. UI.PopOverlay(close or panel) takes an entry off.
-- Esc with a panel up closes the top panel and the window stays; with none, Esc closes the window as before.
--
-- No frame takes the keyboard: with "Stay open" the window stays up in combat, and a keyboard frame could swallow keys.
-- Instead, while a panel is up, the window's entry in UISpecialFrames is swapped for an invisible named catcher
-- frame. The client's Esc hides every shown frame in that list; the catcher's OnHide closes the top panel, then shows the
-- catcher again if another panel is still up, or swaps the window's entry back. The swap rewrites the value in its slot
-- and never inserts or removes, because it can happen while the client is walking that table.

local WINDOW_NAME, CATCHER_NAME = "PuzzlesPeonsFrame", "PuzzlesPeonsOverlayCatcher"
local overlays = {}      -- { close = fn, panel = frame or nil }, the top one last
local catcher = CreateFrame("Frame", CATCHER_NAME, UIParent)
catcher:Hide()
local catcherQuiet = false   -- true while the overlay code shows or hides the catcher itself (not an Esc)

local function swapEscEntry(useCatcher)
  local list = UISpecialFrames
  if type(list) ~= "table" then return end
  local want = useCatcher and CATCHER_NAME or WINDOW_NAME
  local other = useCatcher and WINDOW_NAME or CATCHER_NAME
  local slot
  for k, v in pairs(list) do
    if v == want then return end
    if v == other then slot = k end
  end
  if slot ~= nil then list[slot] = want end
end

local function live(e)
  return e.panel == nil or (e.panel:IsVisible() and true or false)
end

local function topOverlay()
  for i = #overlays, 1, -1 do
    if live(overlays[i]) then return overlays[i], i end
  end
  return nil
end

local function dropOverlay(key)
  for i = #overlays, 1, -1 do
    local e = overlays[i]
    if e.close == key or (e.panel ~= nil and e.panel == key) then table.remove(overlays, i) end
  end
end

-- Puts the catcher in or out to match the stack. Entries whose panel is hidden are dropped here too, in case a hook missed
-- one. A registered panel keeps its close function while hidden, so its next OnShow puts it back on top.
local function syncOverlays()
  for i = #overlays, 1, -1 do
    local p = overlays[i].panel
    if p ~= nil and not p:IsShown() then table.remove(overlays, i) end
  end
  local on = frame:IsShown() and topOverlay() ~= nil
  swapEscEntry(on)
  if on ~= (catcher:IsShown() and true or false) then
    catcherQuiet = true
    if on then catcher:Show() else catcher:Hide() end
    catcherQuiet = false
  end
end

catcher:SetScript("OnHide", function(self)
  -- Only an explicit Hide is an Esc. UIParent hiding (Alt+Z, a cinematic) also fires OnHide, with the catcher still shown.
  if catcherQuiet or self:IsShown() then return end
  -- Esc. The entry leaves the stack before its close runs, so every Esc makes progress even if a close misbehaves.
  local e, i = topOverlay()
  if e then
    table.remove(overlays, i)
    W.Safe(e.close)
  end
  syncOverlays()
end)

local function onPanelShown(panel)
  local close = panel.ppOverlayClose
  if not close then return end
  dropOverlay(panel)
  overlays[#overlays + 1] = { close = close, panel = panel }
  syncOverlays()
end

local function onPanelHidden(panel)
  dropOverlay(panel)
  syncOverlays()
end

function UI.PushOverlay(close, panel)
  if type(close) ~= "function" then return end
  if panel ~= nil and type(panel) == "table" and panel.IsVisible then
    panel.ppOverlayClose = close
    if not panel.ppOverlayHooked and panel.HookScript then
      panel.ppOverlayHooked = true
      panel:HookScript("OnShow", onPanelShown)
      panel:HookScript("OnHide", onPanelHidden)
    end
    if panel:IsVisible() then onPanelShown(panel) else onPanelHidden(panel) end
    return
  end
  dropOverlay(close)
  overlays[#overlays + 1] = { close = close }
  syncOverlays()
end

function UI.PopOverlay(key)
  if key == nil then return end
  if type(key) == "table" then key.ppOverlayClose = nil end
  dropOverlay(key)
  syncOverlays()
end

-- Closes every panel on the stack, top first, as repeated Esc presses would (the "?" button, 1.0).
function UI.CloseOverlays()
  for _ = 1, 32 do
    local top = topOverlay()
    if not top then break end
    W.Safe(top.close)
    if topOverlay() == top then dropOverlay(top.close) end
  end
  syncOverlays()
end

-- How many panels Esc would close before the window (QA and /pp check).
function UI.OverlayDepth()
  local n = 0
  for _, e in ipairs(overlays) do if live(e) then n = n + 1 end end
  return n
end

-- Is the window reachable by Esc: its own entry, or the catcher's while a panel is up (/pp check).
function UI.EscListed()
  if type(UISpecialFrames) ~= "table" then return false end
  for _, v in pairs(UISpecialFrames) do
    if v == WINDOW_NAME or (v == CATCHER_NAME and catcher:IsShown()) then return true end
  end
  return false
end

function UI.Close()
  if frame:IsShown() then frame:Hide() end
end

function UI.Toggle()
  if frame:IsShown() then frame:Hide() else frame:Show() end
end

function UI.IsShown()
  return frame:IsShown()
end

local unpack = unpack or table.unpack

frame:SetScript("OnShow", function()
  UI.hideReason = nil
  UI.hiddenByCombat = false
  -- Once more on the first show: by now UIParent has its final size, so the fit-to-screen default and
  -- the off-screen check use real numbers.
  if not UI.windowApplied or not UI.windowChecked then
    UI.windowChecked = true
    UI.ApplyWindow(true)
  elseif frame:GetScale() < UI.MinScale() - 0.001 then
    -- The game's UI scale dropped since the window was last placed: grow back to a draggable size.
    local x, y = corner()
    if x then place(x, y, UI.MinScale()) else frame:SetScale(UI.MinScale()) end
    saveWindow()
  end
  frame:Raise()
  -- Coming back by itself after combat is not something the player did: no sound for it.
  if not UI.quietShow then W.Sound("open") end
  local want = pending
  pending = nil
  if want and available(want.name) then
    UI.Show(want.name, unpack(want.args, 1, want.args.n))
  else
    UI.Show(UI.Route())
  end
  syncOverlays()
end)

frame:SetScript("OnHide", function()
  stopMoving()
  stopScaling()
  -- Esc and the close button both land here. Main.lua sets "combat" before it hides the window.
  if UI.hideReason ~= "combat" then UI.hideReason = "user" end
  W.HideConfirm()
  W.Tooltip.Hide()
  if current and active then
    active = false
    if current.def.hide then W.Safe(current.def.hide, current.frame) end
  end
  -- Hidden by combat: the player is busy, and a click sound for something they did not do is noise.
  if ns.Toasts then ns.Toasts.WindowClosed() end
  if UI.hideReason ~= "combat" then W.Sound("close") end
  -- The panels' own OnHide took them off the stack; the window's Esc entry comes back.
  syncOverlays()
end)
