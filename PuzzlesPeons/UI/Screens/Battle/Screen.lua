local ADDON, ns = ...
-- Battle screen: Battle.create and the screen contract (show, hide, interrupt).
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local CW = BU.CW
local CH = BU.CH
local S
BU.onState(function(s) S = s end)
local tooltipHide = BU.tooltipHide
local after = BU.after
local newTweener = BU.newTweener
local buildHeader = BU.buildHeader
local buildStage = BU.buildStage
local buildTeam = BU.buildTeam
local buildHp = BU.buildHp
local buildSupplies = BU.buildSupplies
local buildBoard = BU.buildBoard
local buildFx = BU.buildFx
local setBusy = BU.setBusy

function Battle.create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  local s = { frame = f }
  S = s
  BU.setState(s)
  -- Everything lives in `inner` so screen shake can move it without touching the shell's anchors.
  local inner = CreateFrame("Frame", nil, f)
  inner:SetSize(CW, CH)
  inner:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  s.inner = inner
  s.tw = newTweener(f)
  s.seq = ns.Sequencer.new(f)
  buildHeader(s)
  buildStage(s)
  buildTeam(s)
  buildHp(s)
  buildSupplies(s)
  buildBoard(s)
  buildFx(s)
  if BU.buildWatch then BU.buildWatch(s) end   -- the input watchdog (Battle/Watchdog.lua, #115)
  -- Esc / combat hide the window without a screen switch: the shell calls hide(), but make sure.
  f:SetScript("OnHide", function() Battle._onFrameHide() end)
  return f
end

------------------------------------------------------------------------ screen contract

function Battle.show(frame)
  local s = S
  if not s then return end
  s.hiding = false
  s.seq:Clear()
  s.tw:FinishAll()
  s.inner:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
  Battle._sync(true)
  if not (ns.db and ns.db.run) then
    -- Nothing to fight: let the shell route (results or home) once this show completes.
    after(0, function()
      if S.frame:IsVisible() and not (ns.db and ns.db.run) and ns.UI and ns.UI.Route and ns.UI.Show then
        local to = ns.UI.Route()
        if to ~= "battle" then ns.UI.Show(to) end
      end
    end)
  end
end

-- Idempotent: runs from the shell's hide() and from the frame's own OnHide.
function Battle._interrupt()
  local s = S
  if not s then return end
  s.hiding = true
  s.hintWaiting = nil   -- a hint held back for an enemy label is offered again by the next show's sync
  if s.view:IsDragging() then Battle._handleDragInterrupt() end
  if s.seq:IsRunning() then s.seq:FinishAll() end
  s.tw:FinishAll()
  s.view:FinishAnimations()
  s.inner:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, 0)
  setBusy(false)
  tooltipHide()
end

-- Read-only access for development fixtures (tools/art/dev); not used by the addon.
function Battle._state() return S end

-- True while a move is being dragged or resolved. The Candle toasts wait for it (UI/Toasts.lua).
function Battle.IsBusy()
  local s = S
  if not s then return false end
  return (s.busy or (s.view and (s.view:IsDragging() or s.view:IsAnimating()))) and true or false
end

function Battle.hide(frame)
  Battle._interrupt()
end

function Battle._onFrameHide()
  Battle._interrupt()
end
