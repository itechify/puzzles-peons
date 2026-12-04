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
  f:SetScript("OnShow", function() Battle._onFrameShow() end)
  return f
end

------------------------------------------------------------------------ the trail (#115)

-- The last few shows and hides of the screen, for the input watchdog's records: "<GetTime> <what> w<window shown>
-- p<UIParent shown> <UI.hideReason>". The client once left the hiding flag on with the window up (2026-11-28) and the
-- path is still unknown; the next record says which shows and hides led there.
local TRAIL = 10

local function mark(what)
  local s = S
  if not s then return end
  local t = s.trail
  if not t then t = {}; s.trail = t end
  local win = ns.UI and ns.UI.frame
  local ui = ns.UI and ns.UI.hideReason
  t[#t + 1] = string.format("%.1f %s w%s p%s %s", GetTime and GetTime() or 0, what,
    (win and win:IsShown()) and "1" or "0", (UIParent and UIParent:IsShown()) and "1" or "0", tostring(ui or "-"))
  if #t > TRAIL then table.remove(t, 1) end
end
BU.markTrail = mark

local function watchNote(what)
  if BU.watchNote then BU.watchNote(what) end
end

------------------------------------------------------------------------ screen contract

function Battle.show(frame)
  local s = S
  if not s then return end
  mark("show")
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

local function interrupt(s)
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

-- Idempotent: runs from the shell's hide() and from the frame's own OnHide. s.tearing is on while it runs, so a move
-- that a close commits (Battle._handleDragInterrupt) is not taken for a stale flag.
function Battle._interrupt()
  local s = S
  if not s then return end
  s.tearing = true
  local ok, err = pcall(interrupt, s)
  s.tearing = false
  if not ok then error(err, 0) end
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
  mark("hide")
  Battle._interrupt()
end

-- An OnHide that comes while the frame still shows is late (the frame was shown again before it ran): tearing the
-- screen down then would leave the hiding flag on with the board in view (#115), so it is only recorded.
function Battle._onFrameHide()
  local s = S
  if s and s.frame:IsVisible() then
    mark("onHide late")
    watchNote("staleOnHide")
    return
  end
  mark("onHide")
  Battle._interrupt()
end

-- The frame shows again. The shell's own show (Battle.show) follows in the same call, so look one frame later: a
-- hiding flag still on with the frame in view means the frame came back without the shell (#115). Do what the shell's
-- show does, so the next move syncs; with no run, only the flag goes (routing stays the shell's).
function Battle._onFrameShow()
  mark("onShow")
  after(0, function()
    local s = S
    if not (s and s.hiding and not s.tearing and s.frame:IsVisible()) then return end
    mark("heal")
    watchNote("hiding:shown")
    if ns.db and ns.db.run then Battle.show(s.frame) else s.hiding = false end
  end)
end
