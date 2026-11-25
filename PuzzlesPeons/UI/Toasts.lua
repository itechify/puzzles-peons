local ADDON, ns = ...
-- Candle toasts: a small notice for Candles earned, one at a time.
--
--   ns.Toasts.Poke()        show what the ledger has that the player has not seen, if now is a good time
--   ns.Toasts.SetCombat(b)  Main.lua reports combat starting and ending
--   ns.Toasts.Hold()        the battle screen reports a drag or a move starting
--   ns.Toasts.Blocked()     "combat" | "battle" | nil
--
-- The Candles are already in the saved game when a toast is asked for (the core commits first), so a toast
-- that never shows loses nothing. Rules:
--   - never during combat: a toast on screen when a fight starts is put back and shown after it;
--   - never while the battle screen is resolving a move or the player is dragging: a toast on screen
--     when either starts is put back the same way;
--   - everything earned while it waited comes as one toast, and a weekly limit gets its own; a toast
--     also waits a moment (BATCH) before it shows, so Candles that arrive together share one;
--   - with "Candle toasts" off in Settings nothing shows and nothing piles up.
-- The frame belongs to UIParent, because most Candles are earned with the window closed. It takes no
-- mouse input. It docks beside the window when the window is open, else near the top of the screen.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI

local Toasts = {}
ns.Toasts = Toasts

local WIDTH, PAD, ICON = 236, 8, 30
local TEXT_W = WIDTH - PAD * 3 - ICON
local HOLD, HOLD_QUEUED = 3.6, 2.2    -- seconds a toast stays; shorter while more are waiting
local FADE_IN, FADE_OUT = 0.2, 0.5
local RETRY = 0.5                     -- how often a toast held back by the battle screen looks again
local BATCH = 0.4                     -- how long a new toast waits for more Candles to arrive
local TOP_OFFSET = -60                -- window closed: under the top-centre widgets, over the error text

local queue = {}        -- { title, text, cap|amount } waiting to be shown
local feats = {}        -- achievement alerts wait for the addon window
local current = nil     -- the toast on screen
local token = 0         -- bumps whenever the toast on screen changes, so stale timers do nothing
local inCombat = false
local retrying = false
local gathering = false
local frame

local function build()
  local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  f:SetSize(WIDTH, ICON + PAD * 2)
  -- Its own strata, not the window's (HIGH): the window raises itself above everything in its strata when
  -- it opens, and a toast sitting there would lift it over its own nav strip.
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(false)
  f:Hide()
  Theme.ApplyBackdrop(f, "panel")
  -- #68: frame an achievement icon in gold and give the alert its own nameplate.
  f.featFill = f:CreateTexture(nil, "BACKGROUND")
  f.featFill:SetPoint("TOPLEFT", 3, -3)
  f.featFill:SetPoint("BOTTOMRIGHT", -3, 3)
  f.featFill:SetTexture(Theme.Tex("parchment"))
  f.featFill:SetVertexColor(0.37, 0.23, 0.12)
  f.featRim = f:CreateTexture(nil, "BORDER")
  f.featRim:SetSize(ICON + 4, ICON + 4)
  f.featRim:SetPoint("TOPLEFT", PAD - 2, -PAD + 2)
  f.featRim:SetColorTexture(0.84, 0.65, 0.29, 1)
  f.featReward = W.Text(f, "small", nil, "gold")
  f.featReward:SetPoint("BOTTOMLEFT", PAD * 2 + ICON, 6)
  f.featReward:SetWidth(TEXT_W)
  f.featReward:SetJustifyH("LEFT")
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(ICON, ICON)
  f.icon:SetPoint("TOPLEFT", PAD, -PAD)
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.title = W.Text(f, "normal", nil, "goldBright")
  f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", PAD, 0)
  f.title:SetWidth(TEXT_W)
  f.title:SetJustifyH("LEFT")
  if f.title.SetWordWrap then f.title:SetWordWrap(false) end
  f.text = W.TextBlock(f, "small", TEXT_W, nil, "text")
  f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
  return f
end

-- Beside the window while it is open (right of it when the screen has room, else left), so it never
-- covers the board or a card; otherwise near the top of the screen.
local function place(f)
  f:ClearAllPoints()
  local win = UI.frame
  if win and win:IsShown() then
    local scale, ws = f:GetEffectiveScale(), win:GetEffectiveScale()
    local left, right, top = win:GetLeft(), win:GetRight(), win:GetTop()
    if scale and scale > 0 and ws and left and right and top then
      local screenW = (UIParent:GetWidth() or 0) * (UIParent:GetEffectiveScale() or 1) / scale
      local l, r, t = left * ws / scale, right * ws / scale, top * ws / scale
      if r + 6 + WIDTH <= screenW then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r + 6, t)
        return
      elseif l - 6 - WIDTH >= 0 then
        f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l - 6, t)
        return
      end
    end
  end
  f:SetPoint("TOP", UIParent, "TOP", 0, TOP_OFFSET)
end

local function battleBusy()
  if not (UI.IsShown and UI.IsShown()) or UI.current ~= "battle" then return false end
  local battle = ns.Screens and ns.Screens.battle
  if battle and battle.IsBusy then return battle.IsBusy() and true or false end
  return false
end

function Toasts.Blocked()
  if inCombat or (InCombatLockdown and InCombatLockdown()) then return "combat" end
  if battleBusy() then return "battle" end
  return nil
end

-- #82: a Feat alert waits until the Results reveal has finished, so it never plays over the run's own news.
local function revealBusy()
  if not (UI.IsShown and UI.IsShown()) or UI.current ~= "results" then return false end
  local results = ns.Screens and ns.Screens.results
  return results ~= nil and results.IsRevealing ~= nil and results.IsRevealing() == true
end

local function after(seconds, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, fn)
    return true
  end
  return false
end

local function hide()
  token = token + 1
  current = nil
  if frame then
    W.StopAnimations(frame)
    frame:Hide()
  end
end

local showNext, showSafely

local function show(toast)
  frame = frame or build()
  local f = frame
  current = toast
  token = token + 1
  local mine = token
  local data = UI.Data
  local feat = toast.feat
  f.featFill:SetShown(feat == true)
  f.featRim:SetShown(feat == true)
  f.featReward:SetShown(feat == true)
  f.featReward:SetText(toast.reward or "")
  Theme.ApplyBackdrop(f, "panel", nil, feat and Theme.colors.borderBright or nil)
  f.icon:SetTexture(feat and Theme.Icon("medalCleared") or toast.icon or data.currency().icon)
  f.title:SetText(feat and (toast.welcome and "Welcome back" or "Feat earned") or toast.title or "")
  Theme.SetColor(f.title, toast.cap and "warn" or "goldBright")
  f.text:SetText(feat and toast.title or toast.text or "")
  local textH = W.TextHeight(f.text, 2)
  f.text:SetHeight(math.max(textH, Theme.LINE))
  local height = 14 + 3 + math.max(textH, Theme.LINE) + (feat and 17 or 0)
  f:SetHeight(math.max(ICON, height) + PAD * 2)
  place(f)
  W.StopAnimations(f)
  f:SetAlpha(0)
  f:Show()
  if feat then W.Sound("victory") elseif not toast.cap then W.Sound("coin") end
  W.Animate(f, FADE_IN, function(p) f:SetAlpha(p) end)
  local hold = #queue > 0 and HOLD_QUEUED or HOLD
  local function leave()
    if token ~= mine then return end
    W.Animate(f, FADE_OUT, function(p) f:SetAlpha(1 - p) end, function()
      if token ~= mine then return end
      hide()
      showSafely()
    end)
  end
  if not after(hold, leave) then leave() end
end

showNext = function()
  if current then return end
  local data = UI.Data
  if not (data and data.toasts) then return end
  if data.setting("toasts") == false then
    -- Switched off: forget waiting Candle notices. Feats have their own alerts.
    for i = #queue, 1, -1 do queue[i] = nil end
    local _, serial = data.toasts()
    data.toastsSeen(serial)
  end
  local why = Toasts.Blocked()
  if why then
    -- Combat ends with an event (SetCombat). The battle screen has none, so look again shortly.
    if why == "battle" and not retrying then
      retrying = after(RETRY, function()
        retrying = false
        Toasts.Poke()
      end)
    end
    return
  end
  if #queue == 0 then
    local list, serial = data.toasts()
    for i = 1, #list do queue[#queue + 1] = list[i] end
    data.toastsSeen(serial)
  end
  local toast = table.remove(queue, 1)
  if not toast and UI.IsShown() and #feats > 0 then
    if revealBusy() then
      if not retrying then
        retrying = after(RETRY, function()
          retrying = false
          Toasts.Poke()
        end)
      end
      return
    end
    toast = table.remove(feats, 1)
  end
  if toast then show(toast) end
end

showSafely = function()
  local ok, err = pcall(showNext)
  if not ok then
    hide()
    local report = geterrorhandler and geterrorhandler()
    if report then pcall(report, err) end
  end
end

function Toasts.AddFeat(title, reward, welcome)
  feats[#feats + 1] = { feat = true, title = title, reward = reward, welcome = welcome }
end

-- #81: a system has opened ("New: the Bounty Board"). Waits for the window like a Feat alert.
function Toasts.AddNews(title, text, icon)
  feats[#feats + 1] = { news = true, title = title, text = text, icon = icon }
end

-- Called after anything that may have earned Candles, and whenever a reason to wait may be over.
function Toasts.Poke()
  if UI.RefreshCurrency then UI.RefreshCurrency() end
  if current or gathering then return end
  local data = UI.Data
  if #queue == 0 and not (#feats > 0 and UI.IsShown())
    and not (data and data.toastsWaiting and data.toastsWaiting()) then return end
  gathering = after(BATCH, function()
    gathering = false
    showSafely()
  end)
  if not gathering then showSafely() end
end

-- Takes the toast on screen away and puts it back at the head of the queue.
local function putBack()
  if not current then return false end
  table.insert(current.feat and feats or queue, 1, current)
  hide()
  return true
end

function Toasts.WindowClosed()
  if current and current.feat then putBack() end
end

function Toasts.SetCombat(on)
  inCombat = on and true or false
  if inCombat then
    putBack()        -- a fight started: the toast comes back after it
  else
    Toasts.Poke()
  end
end

-- A drag or a move started on the battle screen: the toast steps aside until the board is idle again.
function Toasts.Hold()
  if putBack() then Toasts.Poke() end   -- blocked now, so this starts the wait for the battle screen
end

-- For QA and /pp check: the frame (nil until the first toast), what is showing and how many wait.
function Toasts.State()
  return { frame = frame, current = current, queued = #queue + #feats, shown = (frame and frame:IsShown()) and true or false }
end
