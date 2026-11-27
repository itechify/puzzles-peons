local ADDON, ns = ...
-- Battle screen: the board and the input handlers (drag, enemy and card clicks).
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local pi = math.pi
local CW = BU.CW
local TIMER_H = BU.TIMER_H
local BOARD_Y = BU.BOARD_Y
local BOARD_X = BU.BOARD_X
local S
BU.onState(function(s) S = s end)
local play = BU.play
local orbGlow = BU.orbGlow
local tooltipHide = BU.tooltipHide
local paintComboCount = BU.paintComboCount
local anyComboShield = BU.anyComboShield
local liveCombos = BU.liveCombos
local refreshEnemy = BU.refreshEnemy
local refreshTutorial = BU.refreshTutorial
local showContextHint = BU.showContextHint
local hideHint = BU.hideHint
local setBusy = BU.setBusy

-- This screen can show the continue offer, so a lethal move may leave the run downed instead of ending it.
local OFFER = { offerContinue = true }

-- The clock for the Candles a victory pays (the core has no clock).
local function clock()
  local data = ns.UI and ns.UI.Data
  return data and data.clock and data.clock() or nil
end

-- The board area of the battle window is 384 x 320 at (BOARD_X, BOARD_Y): a 6 x 5 board takes it whole with 64 px cells, a 7 x 6
-- board (a run whose leader grants it, #48) fits it with 53 px cells (371 x 318), centred across and flush with the bottom edge.
-- One BoardView per size is built the first time that size is needed and kept; BU.useBoard swaps which one the screen drives.
local AREA_W, AREA_H = 384, 320

local function cellFor(cols, rows)
  return math.floor(math.min(AREA_W / cols, AREA_H / rows))
end

local function originFor(cols, rows)
  local cell = cellFor(cols, rows)
  return BOARD_X + math.floor((AREA_W - cols * cell) / 2), BOARD_Y + (AREA_H - rows * cell)
end

local function buildView(s, cols, rows)
  local cell = cellFor(cols, rows)
  local view = ns.BoardView.new(s.inner, { cols = cols, rows = rows, cell = cell })
  local ox, oy = originFor(cols, rows)
  view.frame:SetPoint("TOPLEFT", s.inner, "TOPLEFT", ox, -oy)
  view.originX, view.originY = ox, oy
  s.views = s.views or {}
  s.views[cols .. "x" .. rows] = view
  -- The move timer is a thin bar between the team HP bar and the board: HP stays readable while
  -- you decide between healing and attacking.
  local timer = view:GetTimerFrame()
  timer:ClearAllPoints()
  timer:SetPoint("TOPLEFT", s.hp, "BOTTOMLEFT", 0, -2)
  timer:SetPoint("TOPRIGHT", s.hp, "BOTTOMRIGHT", 0, -2)
  timer:SetHeight(TIMER_H)
  timer:SetFrameLevel(s.hp:GetFrameLevel() + 10)
  view:SetTimerWidth(CW - 12)
  view:SetTimerCompact(true)
  -- A mouse-down on the board during a presentation skips it, so the same press starts the drag.
  -- The re-sync after that skip shows no one-time hint: the same press picks up an orb, which would
  -- hide it in the same frame and spend its flag unseen. It shows at the next idle instead.
  view.onBoardMouseDown = function()
    if BU.watchWake then BU.watchWake() end   -- the input watchdog watches the drag this press starts (#115)
    if S.busy then
      S.pressSkip = true
      local ok, err = pcall(Battle._skip)
      S.pressSkip = false
      if not ok then error(err, 0) end
    end
  end

  view.onPickup = function(cell, t) Battle._onPickup(t) end
  view.onLockedTouch = function() Battle._onLockedTouch() end
  view.onSwap = function() Battle._onSwap() end
  view.onMoveFinished = function(path) Battle._onMoveFinished(path) end
  view.onDragCancelled = function() Battle._onDragEnd(true) end
  view.onHideDuringDrag = function() Battle._handleDragInterrupt() end
  view.onPressRefused = function(why) if BU.pressRefused then BU.pressRefused(why) end end -- the watchdog (#115)
  view.onReleaseFallback = function(swaps, heldFor) if BU.releaseFallback then BU.releaseFallback(view, swaps, heldFor) end end
  return view
end

local function buildBoard(s)
  s.view = buildView(s, 6, 5)
end

-- Makes the view for a cols x rows board the one the screen drives (built on first use). The old one is hidden; both keep their
-- own state, so going back and forth never rebuilds anything. Called by the sync before it shows or fills the board.
function BU.useBoard(cols, rows)
  local s = S
  if not s then return end
  cols, rows = tonumber(cols) or 6, tonumber(rows) or 5
  if s.view and s.view.cols == cols and s.view.rows == rows then return end
  local nextView = s.views and s.views[cols .. "x" .. rows] or buildView(s, cols, rows)
  if s.view and s.view ~= nextView then s.view.frame:Hide() end
  s.view = nextView
  -- The window's smallest scale follows the board's cell: a 53 px cell needs a larger window than a 64 px one at the same UI scale.
  if ns.UI and ns.UI.SetBoardCell then ns.UI.SetBoardCell(nextView.cs) end
end

-- Where the current board's top-left corner is, in the battle's own coordinates (for effects that fly from a cell).
function BU.boardXY()
  local v = S and S.view
  return v and v.originX or BOARD_X, v and v.originY or BOARD_Y
end

------------------------------------------------------------------------ input

function Battle._onPickup(t)
  local s = S
  tooltipHide()
  if ns.Toasts then ns.Toasts.Hold() end   -- nor beside a drag
  -- Hints never sit over the board while you drag: a context hint is spent, a tutorial hint comes back
  -- if the drag ends without a move.
  if s.hintKey then hideHint() else s.hint:Hide() end
  Battle._hintFocus(nil)
  -- The last turn's combo banner may still be fading over the board: it goes as soon as an orb is held.
  local bn = s.banner
  if bn and bn:IsShown() then
    if bn.tween then bn.tween.dead = true; bn.tween = nil end
    bn:Hide()
  end
  if anyComboShield() then
    s.comboLive = liveCombos()
    paintComboCount()
  end
  -- Strong / weak arrows against each enemy for the held orb's attribute.
  local vm = s.vm
  -- t is nil for a covered orb (hidden): no arrows and no lit cards, which would give its colour away.
  if vm and ns.Orbs and t then
    for i, e in ipairs(vm.enemies) do
      local slot = s.slots[i]
      local mult = (not e.dead and not BU.phased(e)) and ns.Orbs.mult(t, e.attr) or 1
      if mult ~= 1 then
        local up = mult > 1
        slot.arrow.tex:SetVertexColor(up and 0.3 or 1, up and 1 or 0.35, up and 0.3 or 0.3)
        if slot.arrow.tex.SetRotation then slot.arrow.tex:SetRotation(up and pi / 2 or -pi / 2) end
        slot.arrow.text:SetText(up and "x2" or "x0.5")
        slot.arrow.text:SetTextColor(up and 0.4 or 1, up and 1 or 0.4, 0.4)
        slot.arrow:Show()
      else
        slot.arrow:Hide()
      end
    end
    -- Cards that the held colour would fire light up softly.
    for k, m in ipairs(vm.team) do
      local c = s.cards[k]
      if m.attr == t or m.sub == t then
        local r, g, b = orbGlow(t)
        c.glow:SetVertexColor(r, g, b)
        c.glow:SetAlpha(0.45)
      else
        c.glow:SetAlpha(0)
      end
    end
  end
end

-- A press on a locked orb (the orb shook): the one-time lock hint is offered again if it never found room.
function Battle._onLockedTouch()
  if S.busy or S.hintKey then return end
  showContextHint()
end

-- The held orb entered a new cell: recount the combos for the shield plates (cheap; only when shielded).
function Battle._onSwap()
  if not anyComboShield() then return end
  S.comboLive = liveCombos()
  paintComboCount()
end

-- showHints: only for a drag that ended without a move (the board is idle again). After a move,
-- hints wait for the idle sync, so a flag is never spent on a hint nobody saw.
function Battle._onDragEnd(showHints)
  for i = 1, 3 do S.slots[i].arrow:Hide() end
  for _, c in ipairs(S.cards) do c.glow:SetAlpha(0) end
  if showHints then
    -- Cancelled (no swap): back to idle.
    S.comboLive = nil
    paintComboCount()
    if not refreshTutorial() and not S.busy then showContextHint() end
  end
end

function Battle._onMoveFinished(path)
  local s = S
  Battle._onDragEnd()
  local db = ns.db
  if not db or not db.run or not ns.Game then return end
  s.lastAction = "move"   -- for the input watchdog's record (#115)
  setBusy(true)
  s.view:SetStartCell(nil)   -- the forced start is used up (or refused: the sync below puts it back)
  local events, reason = ns.Game.submitMove(db, path, clock(), OFFER)
  if reason or not events or #events == 0 then
    -- Rejected (no turn passed): show the committed board again.
    Battle._sync(false)
    return
  end
  Battle._present(events)
end

-- Hide while dragging. Deliberate close with >= 1 swap commits the move (presentation skipped);
-- no swap, or an involuntary (combat) hide, cancels and restores the board.
function Battle._handleDragInterrupt()
  local s = S
  if not s or not s.view:IsDragging() then return end
  local involuntary = ns.UI and ns.UI.hideReason == "combat"
  local path = s.view:CancelDrag(involuntary)
  Battle._onDragEnd()
  if path and not involuntary and ns.db and ns.db.run and ns.Game then
    local events = ns.Game.submitMove(ns.db, path, clock(), OFFER)
    ns.UI.Data.presentProgress(events, true)
  end
end

function Battle._onEnemyClick(i)
  local s = S
  if s.busy or s.view:IsDragging() or not s.vm then return end
  local e = s.vm.enemies[i]
  if not e or e.dead then return end
  -- Clicking the current target clears it. (Not `cond and nil or i`: that is always i in Lua.)
  local new = i
  if s.vm.target == i then new = nil end
  if ns.Game and ns.db then ns.Game.setTarget(ns.db, new) end
  local run = ns.db and ns.db.run
  -- The core has the last word: it refuses an enemy that is out of reach and clears the target.
  if run then s.vm.target = run.target else s.vm.target = new end
  if BU.phased(e) then BU.phaseCue(i) end
  play("click")
  if s.hintKey == "target" then hideHint() end
  for k = 1, #s.vm.enemies do refreshEnemy(k) end
end

-- One click uses a ready active (no confirm): the card glows and says READY, and the tooltip
-- explains it. A card that isn't ready just clicks.
function Battle._onCardClick(slotIdx)
  local s = S
  if s.busy or s.view:IsDragging() or not s.vm then return end
  local m = s.vm.team[slotIdx]
  if not m or not m.active or not (ns.Actives and ns.Actives[m.active]) then return end
  local ready = (m.cd or 0) <= 0 and (m.bound or 0) <= 0
  if not ready then
    play("click")
    return
  end
  tooltipHide()
  if s.hintKey == "active" then hideHint() end
  s.lastAction = "active " .. slotIdx .. (m.helper and " helper" or "")   -- for the input watchdog's record (#115)
  local ok, events = ns.Game.useActive(ns.db, slotIdx, clock())
  if not ok then
    Battle._sync(false)
    -- A skill that only hits is refused while nothing can be hit (it stays READY): say so over the card. So is a
    -- haste with nothing to charge, and a row or column skill whose whole line is under water or rubble (#52).
    if events == "noTarget" or events == "nothingToCharge" or events == "lineCovered" then BU.refusal(slotIdx, events) end
    return
  end
  Battle._present(events)
end


BU.buildBoard = buildBoard
BU.cellFor = cellFor
