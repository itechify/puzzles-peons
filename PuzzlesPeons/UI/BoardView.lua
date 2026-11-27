local ADDON, ns = ...
-- The orb board: drag input, swap feedback, the move timer and the resolve animations.
--
--   local view = ns.BoardView.new(parent, { cols = 6, rows = 5, cell = 64 })   -- 7 x 6 at 53 px when the run's leader grants it
--   view.frame                       -- the board frame (cols*cell x rows*cell); anchor it yourself
--   view:SetBoard(board)             -- show a board ({cols, rows, cells}) immediately
--   view:SetInputEnabled(bool)
--   view:SetMoveTime(seconds)        -- move window; starts on the FIRST swap
--   view.onPickup(cell, type)        -- callbacks (all optional)
--   view.onSwap(n, cell)             -- n = swaps so far
--   view.onMoveFinished(path)        -- release or timeout after >= 1 swap
--   view.onDragCancelled()           -- release with no swap
--   view.onHideDuringDrag(view)      -- the board was hidden mid-drag; the owner decides (CancelDrag)
--   view:CancelDrag(restore)         -- ends a drag without onMoveFinished. Returns the path when >= 1
--                                    -- swap happened, else nil. The board returns to how it was at
--                                    -- pickup when there was no swap or `restore` is true.
--   view:IsDragging() / view:IsAnimating()
--   view:PlaySteps(steps, opts, onCombo, onDone) -> seconds
--       steps = Board.resolve(...).steps. opts.before = board or serialized board to start from.
--       onCombo(combo, n, x, y) fires as each combo pops (x, y = centre in board pixels, y down).
--       opts.comboStyle(n) -> size, r, g, b (optional): the style of the n-th "N Combo!" label.
--       onDone() fires once at the end, also when skipped with FinishAnimations.
--   view:PlayChanged(cells, toType, onDone) -> seconds   (conversions: morph flash; toType may be
--                                    a table cell -> type, e.g. for a reroll)
--   view:SetTimerWidth(w)            -- when the timer frame is re-anchored at another width
--   view:SetTimerCompact(bool)       -- thin-bar timer: short label, small spark
--   view.onBoardMouseDown()          -- called on every left mouse-down on the board, before a drag can
--                                    -- start (e.g. to fast-forward a presentation so the drag starts)
--   view.onPressRefused(why)         -- a left press the view refused for its own state ("input", "dragging",
--                                    -- "resolving", "cursor", "noOrb"); view.lastPressAt = GetTime() of the last left press
--   view:FinishAnimations()          -- snap to the final state and fire pending onDone callbacks
--   view:ShowGuide(path [, text]) / view:HideGuide()   -- tutorial ghost path with a pointer
--   view:CellCenter(i) -> x, y       -- board pixels from the top-left, y down
--   view:ClearLabels()               -- the combo labels still showing go now (e.g. when the turn's total shows)
--   view:GetTimerFrame()             -- re-anchor the timer bar (e.g. over the team HP bar)
--
-- Board mechanics (UI/BoardHazards.lua): the view keeps two maps beside its cells, filled by SetBoard
-- from board.fx / board.meta and moved by the drag and the resolve steps like the core moves them:
--   self.flood[i] = turns (Rising Water; drawn as a water overlay over the orbs, under the held orb)
--   self.meta[i]  = fuse  (Volatile Bombs; drawn as a number on the orb, so it travels with the sprite)
--   view:PlayFlood(cells, turns) / view:PlayFloodTick(flooded, receded) / view:PlayDrain(cells)
--   view:SetFuses(list) / view:PlayExplode(cells, onDone) -> seconds / view:GetFx() (board.fx shape)
--   view:PlayChanged(cells, toType, onDone, fuses)   -- fuses: cell -> fuse when toType is "bomb"
-- Forced start (UI/BoardCellFx.lua): view:SetStartCell(cell|nil [, animate]) marks the one cell the move may start on with a pulsing gold
-- ring; a press on any other orb shakes it, shows "Start from the glow" and calls view.onStartRefused(cell).
-- Clouds (UI/BoardCellFx.lua): self.cloud[i] = turns. A tile per cell on its own layer (over the orbs and the water, under tape, spinners, the start
-- ring and the held orb): the orbs under it are drawn as cloud, but still move and match. The held orb is drawn normally above it (as in the
-- genre, you can see what you hold). :PlayCloud(cells, turns) / :TickCloud(left, gone)
-- Hidden orbs (UI/BoardCellFx.lua): self.hid[i] = turns left. The orb sprite draws the cover (orb:SetHidden) so its colour, glow, ghost and the
-- strong/weak arrows never show it, and the live combo count leaves covered orbs out. The model (the core, and view.cells) still knows the type.
--   :PlayHide(cells, turns) / :TickHide(left, revealed)
-- Spinners (UI/BoardCellFx.lua): self.spin[i] = turns. A ring overlay with the count; _swapInto calls _spinOrbs after each swap, which
-- advances the orb on every spinner one type along Board.SPIN_ORDER (the same rule as Board.applyPath, so the committed board matches).
--   :PlaySpin(cells, turns) / :TickSpin(left, gone)
-- Tape (UI/BoardCellFx.lua): self.tape[i] = turns. A strip overlay on its own layer (over the orbs, under the held orb) with the
-- count; a taped cell is a wall like a locked orb (lockWall, the pickup refusal, _wallClamp). :PlayTape / :TickTape / :IsWall(i).
-- Locked orbs (UI/BoardHazards.lua): self.lock[i] = true for a locked orb (read from board.mods; drawn as a steel
-- ring and a padlock on the sprite, so it travels with the orb). A locked orb cannot be picked up (view.onLockedTouch(cell)
-- fires instead) and the held orb never enters one: the tracker is given the wall, and the held sprite stops at the
-- lock's edge (View:_wallClamp), like at the board edge.
--   view:PlayLock(cells) / view:PlayUnlock(cells) / view:SetLocks(set) / view:IsLocked(i)
-- Enhanced orbs (UI/BoardHazards.lua): self.plus[i] = true for an enhanced orb (board.mods "plus"; a gold sparkle on
-- the sprite). Unlike a lock it moves in a drag, so it is swapped, snapshotted and restored like a fuse.
--   view:PlayEnhance(cells) / view:SetPlusMap(set) / view:SetModsFrom(board)
--
-- OnUpdate runs only while dragging, animating or showing the guide (the guide's pointer loops a few
-- times and then parks until the cursor enters the board). Animation speed follows
-- db.settings.anim ("full" | "reduced" | "minimal"); the drag itself is never slowed.
-- The move timer is a deadline (GetTime() + move time, set on the first swap), so frame hitches
-- count in full. Sparkles and floating text are cosmetic: they never delay onDone or IsAnimating().
-- Board labels ("3 Combo!", "Defused") each take a spot of their own on the board (self.labels): a new label
-- moves off the ones still showing, and only when the board has no free spot does it take the place of the
-- older labels there (they go at once). FinishAnimations and ClearLabels leave none behind.
-- An error inside the per-frame tick is reported once through geterrorhandler(); the view then
-- snaps to its model, fires pending onDone callbacks and goes idle instead of erroring every frame.

local BoardView = {}
ns.BoardView = BoardView

local View = {}
View.__index = View
BoardView._View = View   -- UI/BoardHazards.lua adds the board-mechanic methods

local floor, min, max, sqrt, abs, sin, pi = math.floor, math.min, math.max, math.sqrt, math.abs, math.sin, math.pi
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

-- The client's standard font (follows font-replacing UI skins), else Friz Quadrata.
local FONT = (GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()) or "Fonts\\FRIZQT__.TTF"

-- Timings (seconds, at "full" intensity).
local T = {
  swapSlide = 0.07,
  drop = 0.07,
  flash = 0.08,
  pop = 0.10,
  comboStagger = 0.08,
  afterCombos = 0.04,
  fallBase = 0.07,
  fallPerCell = 0.035,
  bounce = 0.05,
  afterStep = 0.03,
  morph = 0.20,
  morphStagger = 0.03,
}
-- Each cascade step plays faster than the one before (step 1, 2, 3, 4+).
local CASCADE_SPEED = { 1.0, 0.85, 0.7, 0.6 }
local GUIDE_LOOPS = 3   -- tutorial pointer loops before it parks (resumes when the cursor enters)

local HELD_SCALE = 1.14

-- --------------------------------------------------------------- easing

local function outQuad(p) return 1 - (1 - p) * (1 - p) end
local function inQuad(p) return p * p end
local function outBack(p)
  local s = 1.70158
  p = p - 1
  return p * p * ((s + 1) * p + s) + 1
end

local function intensity()
  local db = ns.db
  local a = db and db.settings and db.settings.anim
  local K = ns.Theme and ns.Theme.ANIM or { full = 1, reduced = 0.6, minimal = 0.15 }
  if a == "minimal" then return K.minimal, "minimal" end
  if a == "reduced" then return K.reduced, "reduced" end
  return K.full, "full"
end

local function now()
  return GetTime and GetTime() or 0
end

-- Errors inside OnUpdate are reported through the client's handler a few times per session at most.
local reported = 0
local function report(err)
  reported = reported + 1
  if reported > 3 then return end
  local h = geterrorhandler and geterrorhandler()
  if h then pcall(h, err) end
end
BoardView._report = report

local function play(key, n)
  if ns.Sound and ns.Sound.Play then ns.Sound.Play(key, n) end
end

-- --------------------------------------------------------------- construction

function BoardView.new(parent, opts)
  opts = opts or {}
  local self = setmetatable({}, View)
  self.cols = opts.cols or 6
  self.rows = opts.rows or 5
  self.cs = opts.cell or 64
  self.orbSize = floor(self.cs * 0.92 + 0.5)
  self.width, self.height = self.cols * self.cs, self.rows * self.cs
  self.cells = {}
  self.orbs = {}
  self.pool = {}
  self.fxPool = {}
  self.textPool = {}
  self.tweens = {}
  self.fxTweens = {}
  self.timeline = {}
  self.clock = 0
  self.inputEnabled = true
  self.moveTime = 5
  self.pendingDone = {}
  self.labels = {}  -- board labels showing: { f, w (tween), l, r, t, b } in board pixels
  self.flood = {}   -- cell -> turns (Rising Water)
  self.meta = {}    -- cell -> fuse (Volatile Bombs)
  self.lock = {}    -- cell -> true (Locked orbs)
  self.dim = {}     -- cell -> turns left (Dimmed orbs: the "unmatchable" modifier; moves with its orb)
  self.hid = {}     -- cell -> turns left (Hidden orbs: the "hidden" modifier; moves with its orb; the sprite shows the cover)
  self.cloud = {}   -- cell -> turns left (Clouds: a cell effect; the orbs under it are drawn as a cloud)
  self.tape = {}    -- cell -> turns left (Tape: a cell effect; the cell is a wall)
  self.spin = {}    -- cell -> turns left (Spinners: a cell effect; its orb advances a type per swap of the move)
  self.startCell = nil   -- the one cell the move may start on (a forced start, #25); the owner sets it from the run
  self.plus = {}    -- cell -> true (Enhanced orbs)
  self.lockWall = function(cell) return (self.lock[cell] and self.cells[cell] ~= nil) or self.tape[cell] ~= nil end

  local f = CreateFrame("Frame", nil, parent)
  self.frame = f
  f:SetSize(self.width, self.height)
  f:EnableMouse(true)

  -- Cell tiles in a soft checkerboard.
  self.tiles = {}
  for r = 1, self.rows do
    for c = 1, self.cols do
      local t = f:CreateTexture(nil, "BACKGROUND")
      t:SetTexture(ns.OrbArt.Media("cell"))
      t:SetSize(self.cs, self.cs)
      t:SetPoint("TOPLEFT", f, "TOPLEFT", (c - 1) * self.cs, -(r - 1) * self.cs)
      if (r + c) % 2 == 0 then t:SetVertexColor(1, 0.96, 0.9) else t:SetVertexColor(0.78, 0.74, 0.7) end
      self.tiles[#self.tiles + 1] = t
    end
  end

  local base = f:GetFrameLevel()

  -- Orbs live in a clipping layer so skyfall can start above the board.
  local clip = CreateFrame("Frame", nil, f)
  clip:SetAllPoints(f)
  clip:SetFrameLevel(base + 1)
  if clip.SetClipsChildren then clip:SetClipsChildren(true) end
  self.clip = clip

  -- Ghost marking the held orb's slot (drawn under the orbs).
  self.ghost = clip:CreateTexture(nil, "ARTWORK")
  self.ghost:SetSize(self.orbSize, self.orbSize)
  self.ghost:SetAlpha(0.3)
  self.ghost:Hide()
  self.ghostRing = clip:CreateTexture(nil, "ARTWORK", nil, 1)
  self.ghostRing:SetTexture(ns.OrbArt.Media("ring"))
  self.ghostRing:SetSize(self.orbSize * 1.05, self.orbSize * 1.05)
  self.ghostRing:SetVertexColor(1, 0.9, 0.6, 0.55)
  self.ghostRing:Hide()

  -- Effects (sparkles, combo text) above the orbs, not clipped.
  local fx = CreateFrame("Frame", nil, f)
  fx:SetAllPoints(f)
  fx:SetFrameLevel(base + 12)
  self.fx = fx

  -- Tutorial guide.
  local guide = CreateFrame("Frame", nil, f)
  guide:SetAllPoints(f)
  guide:SetFrameLevel(base + 16)
  guide:Hide()
  self.guide = guide
  self.guideDots = {}

  -- The held orb rides on its own layer above everything else on the board.
  local drag = CreateFrame("Frame", nil, f)
  drag:SetAllPoints(f)
  drag:SetFrameLevel(base + 20)
  self.dragLayer = drag

  -- Flooded cells: water over the orbs, under the effects and the held orb (UI/BoardHazards.lua).
  self:_buildWater(base + 8)
  self:_buildCloud(base + 9)
  self:_buildTape(base + 10)
  self:_buildSpin(base + 11)
  self:_buildStartMark(base + 13)

  self:_buildTimer()

  f:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    self.lastPressAt = now()   -- the battle's input watchdog (#115) checks that a press over the board reached it
    if self.onBoardMouseDown then self.onBoardMouseDown() end
    self:_beginDrag()
  end)
  -- A parked tutorial pointer starts moving again when the cursor comes over the board.
  f:SetScript("OnEnter", function()
    if self.guideActive and self.guideParked then
      self.guideParked = false
      self:_resetGuidePointer()
      self:_wake()
    end
  end)
  f:SetScript("OnMouseUp", function(_, button)
    if button == "LeftButton" and self.dragging then self:_endDrag("release") end
  end)
  f:SetScript("OnHide", function() self:_onHide() end)

  self._onUpdate = function(_, elapsed) self:_tick(elapsed) end
  return self
end

function View:_buildTimer()
  local t = CreateFrame("Frame", nil, self.frame)
  t:SetSize(self.width, 14)
  t:SetPoint("BOTTOMLEFT", self.frame, "TOPLEFT", 0, 2)
  t:SetFrameLevel(self.frame:GetFrameLevel() + 25)
  t:Hide()
  local bg = t:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.03, 0.02, 0.01, 0.97)
  local fill = t:CreateTexture(nil, "ARTWORK")
  fill:SetTexture(ns.OrbArt.Media("bar"))
  fill:SetPoint("TOPLEFT", t, "TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 1, 1)
  fill:SetWidth(self.width - 2)
  local spark = t:CreateTexture(nil, "OVERLAY")
  spark:SetTexture(ns.OrbArt.Media("spark"))
  spark:SetBlendMode("ADD")
  spark:SetSize(18, 26)
  spark:SetPoint("CENTER", fill, "RIGHT", 0, 0)
  local text = t:CreateFontString(nil, "OVERLAY")
  text:SetFont(FONT, 12, "OUTLINE")
  text:SetPoint("CENTER", t, "CENTER", 0, 0)
  text:SetTextColor(1, 1, 1)
  -- Compact mode: the seconds sit on a small dark plate at the bar's right end, past the fill.
  local plate = t:CreateTexture(nil, "BORDER")
  plate:SetColorTexture(0.03, 0.02, 0.01, 0.97)
  plate:Hide()
  t.fill, t.spark, t.text, t.bg, t.plate = fill, spark, text, bg, plate
  self.timer = t
end

-- Compact = a thin bar: the label shrinks to the seconds left, on a plate at the bar's right end (the fill
-- stops short of it, so the number never sits on the bar's edge or the moving spark).
local TIMER_PLATE_W = 34
function View:SetTimerCompact(b)
  local t = self.timer
  self.timerCompact = b and true or false
  t.text:ClearAllPoints()
  t.plate:ClearAllPoints()
  t.plate:SetShown(self.timerCompact)
  if b then
    t.text:SetFont(FONT, 12, "OUTLINE")
    t.plate:SetPoint("RIGHT", t, "RIGHT", 0, 0)
    t.plate:SetSize(TIMER_PLATE_W, 14)
    t.text:SetPoint("CENTER", t.plate, "CENTER", 0, 0)
    t.spark:SetSize(10, 14)
  else
    t.text:SetFont(FONT, 12, "OUTLINE")
    t.text:SetPoint("CENTER", t, "CENTER", 0, 0)
    t.spark:SetSize(18, 26)
  end
  self.timerTextKey = nil
end

function View:GetTimerFrame() return self.timer end

-- Width of the timer fill when the timer frame is re-anchored to something other than the board.
function View:SetTimerWidth(w) self.timerWidth = w end

-- --------------------------------------------------------------- geometry

function View:CellCenter(i)
  local c = (i - 1) % self.cols + 1
  local r = floor((i - 1) / self.cols) + 1
  return (c - 0.5) * self.cs, (r - 0.5) * self.cs
end

-- Positions an orb by its centre in board pixels (top-left origin, y down).
local function place(orb, layer, x, y)
  orb.x, orb.y = x, y
  orb:SetPoint("CENTER", layer, "TOPLEFT", x, -y)
end

-- Cursor position in board pixels (top-left origin, y down), or nil before layout.
function View:_cursor()
  local left, top = self.frame:GetLeft(), self.frame:GetTop()
  if not left or not top then return nil end
  local cx, cy = GetCursorPosition()
  local s = self.frame:GetEffectiveScale()
  return cx / s - left, top - cy / s
end

-- --------------------------------------------------------------- orb pool

function View:_acquire(t)
  local orb = table.remove(self.pool)
  if not orb then
    orb = ns.OrbArt.CreateOrb(self.clip, self.orbSize)
  else
    orb:SetParent(self.clip)
    orb:SetFrameLevel(self.clip:GetFrameLevel() + 1)
  end
  orb:SetOrbSize(self.orbSize)
  orb:SetAlpha(1)
  orb.glow:Hide()
  orb.shadow:Hide()
  orb.flash:SetAlpha(0)
  orb.tween = nil
  orb:SetType(t)
  orb:SetFuse(nil)
  orb:SetLocked(false)
  orb:SetDim(nil)
  orb:SetHidden(false)
  orb:SetPlus(false)
  orb:Show()
  return orb
end

function View:_release(orb)
  if not orb then return end
  if orb.tween then orb.tween.dead = true; orb.tween = nil end
  orb:Hide()
  orb:ClearAllPoints()
  self.pool[#self.pool + 1] = orb
end

-- --------------------------------------------------------------- board

local function boardOf(b)
  if type(b) == "string" then return ns.Board.deserialize(b) end
  return b
end

function View:SetBoard(board)
  board = boardOf(board)
  if not board then return end
  self:_killAnimations()
  if self.dragging then self:_abortDrag() end
  for i = 1, self.cols * self.rows do
    self.cells[i] = board.cells[i]
  end
  self:_readMaps(board)
  self:_layout()
end

-- Rebuilds every orb sprite from self.cells (no animation).
function View:_layout()
  local n = self.cols * self.rows
  for i = 1, n do
    local t = self.cells[i]
    local orb = self.orbs[i]
    if t then
      if not orb then
        orb = self:_acquire(t)
        self.orbs[i] = orb
      else
        if orb.tween then orb.tween.dead = true; orb.tween = nil end
        if orb:GetParent() ~= self.clip then
          orb:SetParent(self.clip)
          orb:SetFrameLevel(self.clip:GetFrameLevel() + 1)
        end
        orb:SetOrbSize(self.orbSize)
        orb:SetAlpha(1)
        orb.glow:Hide()
        orb.shadow:Hide()
        orb.flash:SetAlpha(0)
        if orb.type ~= t then orb:SetType(t) end
        orb:Show()
      end
      local x, y = self:CellCenter(i)
      place(orb, self.clip, x, y)
      orb:SetFuse(t == "bomb" and self.meta[i] or nil)
      orb:SetLocked(self.lock[i])
      orb:SetDim(self.dim[i])
      orb:SetHidden(self.hid[i] ~= nil)
      orb:SetPlus(self.plus[i])
    elseif orb then
      self:_release(orb)
      self.orbs[i] = nil
    end
  end
  self:_paintWater()
  self:_paintCloud()
  self:_paintTape()
  self:_paintSpin()
  -- Stray sprites (popped orbs, skyfall in flight) go back to the pool.
  if self.loose then
    for orb in pairs(self.loose) do self:_release(orb) end
    self.loose = nil
  end
  self.ghost:Hide()
  self.ghostRing:Hide()
end

function View:GetCells() return self.cells end

function View:SetInputEnabled(b)
  self.inputEnabled = b and true or false
end

function View:SetMoveTime(s)
  self.moveTime = s or 5
end

function View:IsDragging() return self.dragging and true or false end

-- True while orbs move or a resolve/morph is scheduled. Cosmetic fx (sparkles, text) don't count.
function View:IsAnimating()
  return #self.tweens > 0 or #self.timeline > 0
end

-- --------------------------------------------------------------- update driver

function View:_wake()
  if not self.awake then
    self.awake = true
    self.frame:SetScript("OnUpdate", self._onUpdate)
  end
end

function View:_sleepIfIdle()
  if self.awake and not self.dragging and not (self.guideActive and not self.guideParked)
    and not self:IsAnimating() and #self.fxTweens == 0 then
    self.awake = false
    self.frame:SetScript("OnUpdate", nil)
  end
end

-- Advances one tween list by `elapsed`.
local function runTweens(tw, elapsed)
  local k = 1
  while k <= #tw do
    local w = tw[k]
    if w.dead then
      table.remove(tw, k)
    else
      w.t = w.t + elapsed
      if w.t >= 0 then
        local p = w.t / w.dur
        if p >= 1 then p = 1 end
        w.fn(p)
        if p >= 1 then
          table.remove(tw, k)
          w.dead = true
          if w.done then w.done() end
        else
          k = k + 1
        end
      else
        k = k + 1
      end
    end
  end
end

function View:_tickBody(elapsed)
  if elapsed > 0.1 then elapsed = 0.1 end -- a hitch must not teleport animations (the move timer uses GetTime)
  self.clock = self.clock + elapsed
  if self.dragging then self:_updateDrag() end
  -- Timeline actions due now (they may schedule more).
  while #self.timeline > 0 and self.timeline[1].at <= self.clock do
    local a = table.remove(self.timeline, 1)
    a.fn()
  end
  runTweens(self.tweens, elapsed)
  runTweens(self.fxTweens, elapsed)
  if self.guideActive and not self.guideParked then self:_updateGuide(elapsed) end
  if #self.timeline == 0 and #self.tweens == 0 and #self.pendingDone > 0 and not self.dragging then
    self:_firePendingDone()
  end
  self:_sleepIfIdle()
end

function View:_tick(elapsed)
  local ok, err = pcall(self._tickBody, self, elapsed)
  if not ok then self:_tickFailed(err) end
end

-- After an error in the tick: report it, snap to the model, fire pending callbacks, go idle.
function View:_tickFailed(err)
  report(err)
  if self.dragging then
    pcall(self.CancelDrag, self, true)
    if self.onDragCancelled then pcall(self.onDragCancelled) end
  end
  self.dragging = false
  pcall(self._killAnimations, self)
  pcall(self._layout, self)
  local list = self.pendingDone
  self.pendingDone = {}
  for _, cb in ipairs(list) do pcall(cb) end
  self.guideParked = true
  self.awake = false
  self.frame:SetScript("OnUpdate", nil)
end

-- Starts a tween: fn(p) with p in 0..1 over `dur` seconds after `delay`. Returns the tween.
-- cosmetic = true: an effect that never delays onDone and is not counted by IsAnimating().
function View:_tween(dur, fn, done, delay, cosmetic)
  local w = { t = -(delay or 0), dur = max(dur, 0.001), fn = fn, done = done }
  local list = cosmetic and self.fxTweens or self.tweens
  list[#list + 1] = w
  self:_wake()
  return w
end

-- Schedules fn at `delay` seconds from now (keeps the list sorted).
function View:_at(delay, fn)
  local at = self.clock + delay
  local tl = self.timeline
  local pos = #tl + 1
  for k = 1, #tl do
    if tl[k].at > at then pos = k break end
  end
  table.insert(tl, pos, { at = at, fn = fn })
  self:_wake()
end

-- Moves an orb to (x, y) on its layer over `dur`, replacing any move it was doing.
function View:_moveOrb(orb, layer, x, y, dur, ease, done, delay)
  if orb.tween then orb.tween.dead = true end
  local x0, y0 = orb.x or x, orb.y or y
  ease = ease or outQuad
  local w
  w = self:_tween(dur, function(p)
    local e = ease(p)
    place(orb, layer, x0 + (x - x0) * e, y0 + (y - y0) * e)
  end, function()
    if orb.tween == w then orb.tween = nil end
    if done then done() end
  end, delay)
  orb.tween = w
  return w
end

function View:_killAnimations()
  for _, w in ipairs(self.tweens) do w.dead = true end
  for _, w in ipairs(self.fxTweens) do w.dead = true end
  self.tweens = {}
  self.fxTweens = {}
  self.timeline = {}
  self.resolving = false
  for i = 1, self.cols * self.rows do
    local orb = self.orbs[i]
    if orb then orb.tween = nil end
  end
  self:_releaseFx()
end

function View:_firePendingDone()
  local list = self.pendingDone
  self.pendingDone = {}
  for _, cb in ipairs(list) do cb() end
end

-- Snaps everything to the final state and fires pending onDone callbacks.
function View:FinishAnimations()
  self:_killAnimations()
  self:_layout()
  self:_firePendingDone()
  self:_sleepIfIdle()
end

-- --------------------------------------------------------------- effects (sparkles, text)

function View:_fxTexture()
  local t = table.remove(self.fxPool)
  if not t then
    t = self.fx:CreateTexture(nil, "OVERLAY")
    t:SetBlendMode("ADD")
  end
  t:Show()
  self.fxActive = self.fxActive or {}
  self.fxActive[t] = true
  return t
end

function View:_fxRelease(t)
  t:Hide()
  t:ClearAllPoints()
  if self.fxActive then self.fxActive[t] = nil end
  self.fxPool[#self.fxPool + 1] = t
end

function View:_text()
  local f = table.remove(self.textPool)
  if not f then
    f = CreateFrame("Frame", nil, self.fx)
    f:SetSize(10, 10)
    -- A soft dark backing keeps the text readable over bright orbs.
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetTexture(ns.OrbArt.Media("glow"))
    f.back:SetVertexColor(0, 0, 0, 0.75)
    f.back:SetPoint("CENTER")
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetFont(FONT, 22, "THICKOUTLINE")
    f.text:SetPoint("CENTER")
  end
  -- Above every orb layer (orbs, the held orb and the guide), whatever levels the client assigned.
  f:SetFrameLevel(self.dragLayer:GetFrameLevel() + 5)
  f:SetScale(1)
  f:SetAlpha(1)
  f:Show()
  self.textActive = self.textActive or {}
  self.textActive[f] = true
  return f
end

function View:_textRelease(f)
  f:Hide()
  f:ClearAllPoints()
  if self.textActive then self.textActive[f] = nil end
  self.textPool[#self.textPool + 1] = f
end

function View:_releaseFx()
  if self.fxActive then
    for t in pairs(self.fxActive) do
      t:Hide()
      self.fxPool[#self.fxPool + 1] = t
    end
    self.fxActive = {}
  end
  if self.textActive then
    for f in pairs(self.textActive) do
      f:Hide()
      self.textPool[#self.textPool + 1] = f
    end
    self.textActive = {}
  end
  self.labels = {}
end

-- The board labels still showing go now.
function View:ClearLabels()
  local list = self.labels or {}
  self.labels = {}
  for _, rec in ipairs(list) do
    if rec.w then rec.w.dead = true end
    if self.textActive and self.textActive[rec.f] then self:_textRelease(rec.f) end
  end
end

-- A spot for a board label of half-size (hw, hh) that rises by `rise`, near (x, y): the first spot, from the
-- one asked for outward, that no label still showing uses. Every spot keeps the label inside the board. With
-- no free spot, the labels at (x, y) go now and the new one takes their place.
local LABEL_PEAK = 1.27   -- the pop's widest moment (0.5 + 0.7 * outBack's peak)
function View:_labelSpot(x, y, hw, hh, rise)
  local W, H = self.width, self.height
  local function clamp(v, lo, hi) if lo > hi then return (lo + hi) / 2 end return min(hi, max(lo, v)) end
  local function rectAt(cx, cy)
    cx = clamp(cx, hw, W - hw)
    cy = clamp(cy, rise + hh, H - hh)
    return { l = cx - hw, r = cx + hw, t = cy - rise - hh, b = cy + hh, x = cx, y = cy }
  end
  local function clash(a, b) return a.l < b.r and b.l < a.r and a.t < b.b and b.t < a.b end
  local step = 2 * hh + 2
  for _, dy in ipairs({ 0, -1, 1, -2, 2, -3, 3, -4, 4 }) do
    for _, dx in ipairs({ 0, -1, 1, -2, 2 }) do
      local rc = rectAt(x + dx * self.cs, y + dy * step)
      local free = true
      for _, rec in ipairs(self.labels) do
        if clash(rc, rec) then free = false break end
      end
      if free then return rc end
    end
  end
  local rc = rectAt(x, y)
  local keep = {}
  for _, rec in ipairs(self.labels) do
    if clash(rc, rec) then
      if rec.w then rec.w.dead = true end
      if self.textActive and self.textActive[rec.f] then self:_textRelease(rec.f) end
    else
      keep[#keep + 1] = rec
    end
  end
  self.labels = keep
  return rc
end

-- A frame positioned at (x, y) in board pixels at scale s (offsets are in the scaled frame's units).
local function placeScaled(f, layer, x, y, s)
  f:SetScale(s)
  f:SetPoint("CENTER", layer, "TOPLEFT", x / s, -y / s)
end

-- Expanding, fading sparkle at (x, y).
function View:_sparkle(x, y, r, g, b, size, dur, delay)
  local t = self:_fxTexture()
  t:SetTexture(ns.OrbArt.Media("flash"))
  t:SetVertexColor(r, g, b)
  t:SetPoint("CENTER", self.fx, "TOPLEFT", x, -y)
  t:SetAlpha(0)
  local s0, s1 = size * 0.4, size * 1.25
  local rot0 = (x + y) % 1.5
  self:_tween(dur, function(p)
    local e = outQuad(p)
    local s = s0 + (s1 - s0) * e
    t:SetSize(s, s)
    t:SetAlpha(p < 0.25 and p / 0.25 or (1 - p) / 0.75)
    if t.SetRotation then t:SetRotation(rot0 + e * 0.8) end
  end, function() self:_fxRelease(t) end, delay, true)
end

-- Floating text: pops in with an overshoot, rises, fades.
function View:_floatText(str, x, y, r, g, b, size, hold, delay)
  local f = self:_text()
  f.text:SetFont(FONT, size or 22, "THICKOUTLINE")
  f.text:SetText(str)
  f.text:SetTextColor(r, g, b)
  local tw = f.text.GetStringWidth and f.text:GetStringWidth() or 80
  if not tw or tw <= 0 then tw = 80 end
  local th = f.text.GetStringHeight and f.text:GetStringHeight() or 0
  if not th or th <= 0 then th = size or 22 end
  f.back:SetSize(max(60, tw * 1.5), (size or 22) * 2.2)
  f:SetAlpha(0)
  local life = 0.22 + (hold or 0.45) + 0.25
  local spot = self:_labelSpot(x, y, tw * LABEL_PEAK / 2, th * LABEL_PEAK / 2, (life - 0.22) * 22)
  x, y = spot.x, spot.y
  spot.f = f
  self.labels[#self.labels + 1] = spot
  placeScaled(f, self.fx, x, y, 0.5)
  spot.w = self:_tween(life, function(p)
    local t = p * life
    local s, a, dy
    if t < 0.22 then
      local q = t / 0.22
      s = 0.5 + 0.7 * outBack(q)
      a = q
      dy = 0
    else
      s = 1.2 - min(0.2, (t - 0.22) * 1.5)
      local fadeStart = 0.22 + (hold or 0.45)
      a = t < fadeStart and 1 or max(0, 1 - (t - fadeStart) / 0.25)
      dy = (t - 0.22) * 22
    end
    f:SetAlpha(a)
    placeScaled(f, self.fx, x, y - dy, s)
  end, function()
    self:_textRelease(f)
    for i = #self.labels, 1, -1 do
      if self.labels[i] == spot then table.remove(self.labels, i) end
    end
  end, delay, true)
end

-- --------------------------------------------------------------- drag

-- A press the view turned away for a reason of its own state (not a forced start, a lock or tape): the owner may
-- know better (#115). view.onPressRefused(why), why = "input" | "dragging" | "resolving" | "cursor" | "noOrb".
local function refuse(self, why)
  if self.onPressRefused then self.onPressRefused(why) end
end

function View:_beginDrag()
  if not self.inputEnabled then return refuse(self, "input") end
  if self.dragging then return refuse(self, "dragging") end
  if self:IsAnimating() then
    -- Only the tail of a drop animation may be interrupted; resolve animations block input.
    if self.resolving then return refuse(self, "resolving") end
    self:FinishAnimations()
  end
  local x, y = self:_cursor()
  if not x then return refuse(self, "cursor") end
  local cell = ns.DragPath.cellAt(self.cols, self.rows, x / self.cs, y / self.cs)
  local orb = self.orbs[cell]
  if not orb or not self.cells[cell] then return refuse(self, "noOrb") end
  -- A forced start (#25): any other orb is refused with a short note.
  if self.startCell and cell ~= self.startCell then
    self:_startRefuse(cell)
    if self.onStartRefused then self.onStartRefused(cell) end
    return
  end
  -- A locked orb or an orb on tape cannot be picked up: it shakes, and the owner may say why (a one-time hint).
  if self.lock[cell] or self.tape[cell] then
    self:_lockedBump(cell)
    if self.onLockedTouch then self.onLockedTouch(cell, self.lock[cell] and "lock" or "tape") end
    return
  end

  self.dragging = true
  self.pickedAt = now()
  self.swaps = 0
  self.timerRunning = false
  self.deadline = nil
  self.timeLeft = self.moveTime
  self.warned = false
  self.startCells = {}
  for i = 1, self.cols * self.rows do self.startCells[i] = self.cells[i] end
  self.startMeta = {}
  for i, v in pairs(self.meta) do self.startMeta[i] = v end
  self.startDim = {}
  for i, v in pairs(self.dim) do self.startDim[i] = v end
  self.startHid = {}
  for i, v in pairs(self.hid) do self.startHid[i] = v end
  self.startPlus = {}
  for i, v in pairs(self.plus) do self.startPlus[i] = v end
  self.tracker = ns.DragPath.new(self.cols, self.rows, cell, x / self.cs, y / self.cs, self.lockWall)
  self.held = orb
  self.heldCell = cell

  if orb.tween then orb.tween.dead = true; orb.tween = nil end
  orb:SetParent(self.dragLayer)
  orb:SetFrameLevel(self.dragLayer:GetFrameLevel() + 1)
  orb:SetOrbSize(floor(self.orbSize * HELD_SCALE + 0.5))
  local covered = self.hid[cell] ~= nil   -- a covered orb stays covered in the hand: no colour glow, ghost or arrows
  orb.glow:SetVertexColor(ns.OrbArt.Glow(covered and "hidden" or orb.type))
  orb.glow:Show()
  orb.glow:SetAlpha(0.55)
  orb.shadow:Show()
  self:_placeHeld(x, y)

  ns.OrbArt.Apply(self.ghost, covered and "hidden" or orb.type)
  self:_moveGhost(cell)
  self.ghost:Show()
  self.ghostRing:Show()

  self:_showTimer(false)
  play("pickup")
  if self.onPickup then self.onPickup(cell, (not covered) and orb.type or nil) end
  self:_wake()
end

function View:_moveGhost(cell)
  local gx, gy = self:CellCenter(cell)
  self.ghost:SetPoint("CENTER", self.clip, "TOPLEFT", gx, -gy)
  self.ghostRing:SetPoint("CENTER", self.clip, "TOPLEFT", gx, -gy)
end

-- The held orb follows the cursor exactly, clamped so it stays fully on the board.
function View:_placeHeld(x, y)
  local h = self.cs * 0.5
  if x < h then x = h elseif x > self.width - h then x = self.width - h end
  if y < h then y = h elseif y > self.height - h then y = self.height - h end
  place(self.held, self.dragLayer, x, y)
end

-- True once the move window has closed (the timer runs from the first swap).
function View:_expired()
  return self.timerRunning and self.deadline ~= nil and now() >= self.deadline
end

-- Feeds the cursor position to the tracker: the held orb follows it and entered cells swap.
-- Shared by the per-frame update and the release (so the last movement before mouse-up counts).
function View:_sampleCursor()
  local x, y = self:_cursor()
  if not x then return end
  local entered = self.tracker:moveTo(x / self.cs, y / self.cs)
  for k = 1, #entered do
    self:_swapInto(entered[k])
  end
  self:_placeHeld(self:_wallClamp(x, y))
end

function View:_timeUp()
  self.timeLeft = 0
  self:_updateTimer()
  play("timeUp")
  self:_endDrag("timeout")
end

function View:_updateDrag()
  -- Movement after the deadline never counts: check expiry before sampling.
  if self:_expired() then
    self:_timeUp()
    return
  end
  -- Fallback for a missed OnMouseUp (released outside the client, focus changes, ...). The owner hears of it
  -- (onReleaseFallback(swaps, heldFor)) and may turn it off (noFallback) if the client reports a held button as up (#115).
  if IsMouseButtonDown and not self.noFallback and not IsMouseButtonDown("LeftButton") then
    if self.onReleaseFallback then self.onReleaseFallback(self.swaps or 0, now() - (self.pickedAt or now())) end
    self:_endDrag("release")
    return
  end
  self:_sampleCursor()
  if self.timerRunning then
    self.timeLeft = self.deadline - now()
    self:_updateTimer()
  end
end

-- The held orb moves into `cell`; the orb there slides into the held orb's previous slot.
function View:_swapInto(cell)
  local from = self.heldCell
  local displaced = self.orbs[cell]
  self.orbs[from] = displaced
  self.orbs[cell] = self.held
  self.cells[from], self.cells[cell] = self.cells[cell], self.cells[from]
  self.meta[from], self.meta[cell] = self.meta[cell], self.meta[from]   -- a fuse rides on its orb
  self.dim[from], self.dim[cell] = self.dim[cell], self.dim[from]       -- and so does a dimming
  self.hid[from], self.hid[cell] = self.hid[cell], self.hid[from]       -- and a cover
  self.plus[from], self.plus[cell] = self.plus[cell], self.plus[from]   -- and so does an enhancement
  self.heldCell = cell
  if displaced then
    local x, y = self:CellCenter(from)
    self:_moveOrb(displaced, self.clip, x, y, T.swapSlide, outQuad)
  end
  self:_moveGhost(cell)
  -- Spinners (#23): after every swap each spinner advances its orb one type, exactly like Board.applyPath.
  if next(self.spin) ~= nil then self:_spinOrbs() end
  self.swaps = self.swaps + 1
  play("swap")
  if self.swaps == 1 then
    self.timerRunning = true
    self.deadline = now() + self.moveTime
    self.timeLeft = self.moveTime
    self:_showTimer(true)
  end
  if self.onSwap then self.onSwap(self.swaps, cell) end
end

-- Ends the drag: the held orb settles into its slot. reason = "release" | "timeout".
function View:_endDrag(reason)
  if not self.dragging then return end
  if reason == "release" then
    if self:_expired() then
      -- Released after the window closed: the move ends where it was at the deadline.
      reason = "timeout"
      play("timeUp")
    else
      -- The cursor may have moved since the last frame: count that movement before the path is taken.
      self:_sampleCursor()
    end
  end
  local path = self.tracker and self.tracker.path
  local swaps = self.swaps or 0
  self:_dropHeld(true)
  if swaps > 0 then
    local copy = {}
    for k = 1, #path do copy[k] = path[k] end
    if reason ~= "timeout" then play("drop") end
    if self.onMoveFinished then self.onMoveFinished(copy, reason) end
  else
    if self.onDragCancelled then self.onDragCancelled() end
  end
  self:_sleepIfIdle()
end

-- Common teardown of the drag state. animate = settle the held orb with a short tween.
function View:_dropHeld(animate)
  local orb, cell = self.held, self.heldCell
  self.dragging = false
  self.tracker = nil
  self.held = nil
  self.timerRunning = false
  self.deadline = nil
  self:_hideTimer()
  self.ghost:Hide()
  self.ghostRing:Hide()
  if not orb then return end
  -- Back onto the clipped layer at the same visual spot.
  local x, y = orb.x, orb.y
  orb:SetParent(self.clip)
  orb:SetFrameLevel(self.clip:GetFrameLevel() + 2)
  orb.glow:Hide()
  orb.shadow:Hide()
  orb:SetOrbSize(self.orbSize)
  place(orb, self.clip, x or 0, y or 0)
  local cx, cy = self:CellCenter(cell)
  if animate then
    self:_moveOrb(orb, self.clip, cx, cy, T.drop, outQuad, function()
      orb:SetFrameLevel(self.clip:GetFrameLevel() + 1)
    end)
  else
    place(orb, self.clip, cx, cy)
    orb:SetFrameLevel(self.clip:GetFrameLevel() + 1)
  end
end

-- Ends a drag with no callbacks; used for cancellation and for SetBoard during a drag.
function View:_abortDrag()
  self:_dropHeld(false)
end

function View:CancelDrag(restore)
  if not self.dragging then return nil end
  local swaps = self.swaps or 0
  local path
  if swaps > 0 then
    path = {}
    for k = 1, #self.tracker.path do path[k] = self.tracker.path[k] end
  end
  self:_dropHeld(false)
  if swaps == 0 or restore then
    for i = 1, self.cols * self.rows do self.cells[i] = self.startCells[i] end
    self.meta = {}
    for i, v in pairs(self.startMeta or {}) do self.meta[i] = v end
    self.dim = {}
    for i, v in pairs(self.startDim or {}) do self.dim[i] = v end
    self.hid = {}
    for i, v in pairs(self.startHid or {}) do self.hid[i] = v end
    self.plus = {}
    for i, v in pairs(self.startPlus or {}) do self.plus[i] = v end
    self:_killAnimations()
    self:_layout()
  end
  self:_sleepIfIdle()
  return path
end

function View:_onHide()
  if self.dragging then
    if self.onHideDuringDrag then
      self.onHideDuringDrag(self)
    end
    if self.dragging then self:CancelDrag(true) end
  end
  -- Hidden frames get no OnUpdate: snap any animation so a re-show is consistent.
  if self:IsAnimating() then self:FinishAnimations() end
  if self.guideActive then self:_resetGuidePointer() end
end

-- --------------------------------------------------------------- timer

function View:_showTimer(running)
  local t = self.timer
  t:Show()
  t:SetAlpha(running and 1 or 0.55)
  self:_updateTimer()
end

function View:_hideTimer()
  self.timer:Hide()
end

function View:_updateTimer()
  local t = self.timer
  local total = max(self.moveTime, 0.01)
  local left = max(0, self.timeLeft or total)
  local frac = left / total
  local w = max(1, ((self.timerWidth or self.width) - 2 - (self.timerCompact and TIMER_PLATE_W or 0)) * frac)
  t.fill:SetWidth(w)
  t.fill:SetTexCoord(0, frac, 0, 1)
  -- Green -> yellow -> red, with a pulse in the final second.
  local r, g, b
  if frac > 0.5 then
    local q = (frac - 0.5) / 0.5
    r, g, b = 1 - 0.7 * q, 0.85, 0.2
  else
    local q = frac / 0.5
    r, g, b = 1, 0.25 + 0.6 * q, 0.15
  end
  t.fill:SetVertexColor(r, g, b)
  if self.timerRunning and left <= 1 then
    local pulse = 0.5 + 0.5 * sin(self.clock * 18)
    t.bg:SetColorTexture(0.35 * pulse, 0, 0, 0.97)
    if self.held then
      self.held.glow:SetVertexColor(1, 0.2 + 0.2 * pulse, 0.1)
      self.held.glow:SetAlpha(0.6 + 0.4 * pulse)
    end
    if not self.warned then
      self.warned = true
      play("timerWarn")
    end
  else
    t.bg:SetColorTexture(0.03, 0.02, 0.01, 0.97)
  end
  t.spark:SetShown(self.timerRunning and frac > 0.01)
  -- Only rebuild the label when the shown tenth changes (no per-frame string garbage).
  local tenths = floor(left * 10 + 0.5)
  local key = self.timerRunning and tenths or (-1 - floor(total * 10 + 0.5))
  if key ~= self.timerTextKey then
    self.timerTextKey = key
    if self.timerRunning then
      t.text:SetText(string.format("%.1f", tenths / 10))
    elseif self.timerCompact then
      t.text:SetText(string.format("%.1fs", total))
    else
      t.text:SetText(string.format("%.1fs (starts on your first move)", total))
    end
  end
end

-- --------------------------------------------------------------- resolve animation

-- Applies the steps to self.cells (the model) without animating.
-- Fuses move like the core moves them: a matched bomb loses its fuse, a falling orb takes its fuse along.
function View:_applySteps(steps)
  local cells, meta, lock, dim, hid, plus = self.cells, self.meta, self.lock, self.dim, self.hid, self.plus
  for _, step in ipairs(steps) do
    for _, combo in ipairs(step.combos or {}) do
      for _, i in ipairs(combo.cells) do cells[i] = nil; meta[i] = nil; lock[i] = nil; dim[i] = nil; hid[i] = nil; plus[i] = nil end
    end
    for _, f in ipairs(step.falls or {}) do
      cells[f.to] = f.type or cells[f.from]
      cells[f.from] = nil
      meta[f.to], meta[f.from] = meta[f.from], nil
      lock[f.to], lock[f.from] = lock[f.from], nil
      dim[f.to], dim[f.from] = dim[f.from], nil
      hid[f.to], hid[f.from] = hid[f.from], nil
      plus[f.to], plus[f.from] = plus[f.from], nil
    end
    for _, s in ipairs(step.spawns or {}) do
      cells[s.to] = s.type; meta[s.to] = nil; lock[s.to] = nil; dim[s.to] = nil; hid[s.to] = nil
      plus[s.to] = s.plus and true or nil   -- an orb may fall in enhanced
    end
  end
end

function View:_sameAs(board)
  for i = 1, self.cols * self.rows do
    if self.cells[i] ~= board.cells[i] then return false end
  end
  return self:_sameMaps(board)
end

function View:PlaySteps(steps, opts, onCombo, onDone)
  opts = opts or {}
  if self.dragging then self:_abortDrag() end
  self:FinishAnimations()
  if opts.before then
    local b = boardOf(opts.before)
    if b and not self:_sameAs(b) then self:SetBoard(b) end
  end
  steps = steps or {}
  if onDone then self.pendingDone[#self.pendingDone + 1] = onDone end

  -- Visual state: start from the current sprites; the model jumps to the final board now.
  self:_applySteps(steps)

  local k, mode = intensity()
  if opts.speed then k = k * opts.speed end
  self.comboStyle = opts.comboStyle   -- optional fn(n) -> size, r, g, b of the "N Combo!" label (the battle's ladder, #58)
  local t = 0
  local comboN = 0
  self.resolving = true
  local base = k
  for si, step in ipairs(steps) do
    k = base * CASCADE_SPEED[min(si, #CASCADE_SPEED)]
    local combos = step.combos or {}
    local stagger = T.comboStagger * k
    if #combos > 6 then stagger = stagger * 6 / #combos end
    for _, combo in ipairs(combos) do
      comboN = comboN + 1
      local n = combo.n or comboN
      self:_at(t, function() self:_popCombo(combo, n, k, mode, onCombo) end)
      t = t + stagger
    end
    t = t + (T.pop + T.afterCombos) * k
    local stepRef = step
    local fallTime = self:_fallDuration(step, k)
    self:_at(t, function() self:_fallStep(stepRef, k) end)
    t = t + fallTime + T.afterStep * k
  end
  self:_at(t, function()
    self.resolving = false
    self:_layout()
  end)
  return t + 0.01
end

function View:_popCombo(combo, n, k, mode, onCombo)
  local r, g, b = ns.OrbArt.Glow(combo.type)
  local sx, sy, cnt = 0, 0, 0
  for _, i in ipairs(combo.cells) do
    local orb = self.orbs[i]
    local x, y = self:CellCenter(i)
    sx, sy, cnt = sx + x, sy + y, cnt + 1
    if orb then
      self.orbs[i] = nil
      self.loose = self.loose or {}
      self.loose[orb] = true
      if orb.tween then orb.tween.dead = true; orb.tween = nil end
      orb:SetFrameLevel(self.clip:GetFrameLevel() + 3)
      orb:SetFuse(nil)
      orb:SetDim(nil)
      orb:SetHidden(false)   -- a matched covered orb shows what it was as it pops
      if orb.locked then self:_breakLock(orb, i) end
      orb.glow:Show()
      orb.glow:SetVertexColor(r, g, b)
      local size0 = self.orbSize
      local flashT, popT = T.flash * k, T.pop * k
      self:_tween(flashT + popT, function(p)
        local t = p * (flashT + popT)
        if t < flashT then
          local q = t / flashT
          orb.flash:SetAlpha(q)
          orb.glow:SetAlpha(q)
          orb:SetOrbSize(size0 * (1 + 0.15 * outQuad(q)))
        else
          local q = (t - flashT) / popT
          orb.flash:SetAlpha(1 - q)
          orb:SetAlpha(1 - q)
          orb:SetOrbSize(size0 * (1.15 + 0.25 * q))
        end
      end, function()
        if self.loose then self.loose[orb] = nil end
        self:_release(orb)
      end)
    end
    if mode ~= "minimal" then
      self:_sparkle(x, y, r, g, b, self.cs * 1.1, 0.32 * max(k, 0.6), T.flash * k)
    end
  end
  local cx, cy = sx / max(cnt, 1), sy / max(cnt, 1)
  play("combo", n)
  local size, lr, lg, lb = 24, 1, 0.86, 0.3
  if self.comboStyle then size, lr, lg, lb = self.comboStyle(n) end
  self:_floatText(string.format("%d Combo!", n), cx, cy, lr, lg, lb, size, 0.2 + 0.2 * k, 0)
  if combo.type == "bomb" then
    self:_floatText("Defused", cx, cy + 24, 0.55, 0.9, 1, 18, 0.35 + 0.2 * k, 0.06)
  elseif combo.type == "poison" then
    self:_floatText("Poisoned", cx, cy + 24, 0.7, 1, 0.3, 18, 0.35 + 0.2 * k, 0.06)
  elseif (combo.plus or 0) > 0 then
    -- Enhanced orbs in the combo (Core: combo.plus): "+2 enhanced" under the combo label.
    self:_floatText(string.format("+%d enhanced", combo.plus), cx, cy + 24, 1, 0.92, 0.55, 16, 0.35 + 0.2 * k, 0.06)
  end
  -- A shape that paid through an awakening (#6, Core: combo.paid): "4 Orbs!", "Row!", "L Heal!", "Void Piercer!".
  -- It takes a free spot of its own (the label spots never overlap).
  local word = combo.paid and ns.Describe and ns.Describe.shapeCallout and ns.Describe.shapeCallout(combo.paid)
  if word then
    self:_floatText(word, cx, cy + ((combo.plus or 0) > 0 and 46 or 24), 1, 0.7, 0.3, 18, 0.45 + 0.2 * k, 0.08)
  end
  if onCombo then onCombo(combo, n, cx, cy) end
end

function View:_fallDuration(step, k)
  local longest = 0
  for _, f in ipairs(step.falls or {}) do
    local d = abs(floor((f.to - 1) / self.cols) - floor((f.from - 1) / self.cols))
    if d > longest then longest = d end
  end
  for _, s in ipairs(step.spawns or {}) do
    local d = s.drop or 1
    if d > longest then longest = d end
  end
  if longest == 0 then return 0 end
  return (T.fallBase + T.fallPerCell * longest + T.bounce) * k
end

-- Falls with an ease-in and a tiny bounce on landing.
function View:_fall(orb, x, y0, y1, k)
  local dist = (y1 - y0) / self.cs
  local fallT = (T.fallBase + T.fallPerCell * dist) * k
  local bounceT = T.bounce * k
  local amp = min(5, 2 + dist)
  place(orb, self.clip, x, y0)
  if orb.tween then orb.tween.dead = true end
  local w
  w = self:_tween(fallT + bounceT, function(p)
    local t = p * (fallT + bounceT)
    local y
    if t < fallT then
      y = y0 + (y1 - y0) * inQuad(t / fallT)
    else
      local q = (t - fallT) / bounceT
      y = y1 - amp * sin(q * pi)
    end
    place(orb, self.clip, x, y)
  end, function() if orb.tween == w then orb.tween = nil end end)
  orb.tween = w
end

function View:_fallStep(step, k)
  -- Gravity: existing orbs move down (process in an order that never overwrites a sprite).
  local moves = {}
  for _, f in ipairs(step.falls or {}) do
    moves[#moves + 1] = { orb = self.orbs[f.from], from = f.from, to = f.to }
  end
  for _, m in ipairs(moves) do
    if self.orbs[m.from] == m.orb then self.orbs[m.from] = nil end
  end
  for _, m in ipairs(moves) do
    if m.orb then
      self.orbs[m.to] = m.orb
      local x, y1 = self:CellCenter(m.to)
      local _, y0 = self:CellCenter(m.from)
      self:_fall(m.orb, x, y0, y1, k)
    end
  end
  -- Skyfall: new orbs drop in from above the board.
  for _, s in ipairs(step.spawns or {}) do
    local old = self.orbs[s.to]
    if old then self:_release(old) end
    local orb = self:_acquire(s.type)
    orb:SetPlus(s.plus)
    self.orbs[s.to] = orb
    local x, y1 = self:CellCenter(s.to)
    local y0 = y1 - (s.drop or 1) * self.cs
    self:_fall(orb, x, y0, y1, k)
  end
end

-- --------------------------------------------------------------- conversions

-- toType is one orb type, or a table cell -> type (e.g. a board reroll). fuses (optional): cell -> fuse
-- for cells that become bombs. A cell that becomes anything else loses its fuse.
function View:PlayChanged(cells, toType, onDone, fuses)
  self:FinishAnimations()
  if onDone then self.pendingDone[#self.pendingDone + 1] = onDone end
  cells = cells or {}
  local k, mode = intensity()
  local map = type(toType) == "table" and toType or nil
  local t = 0
  for _, i in ipairs(cells) do
    local to = map and map[i] or toType
    local r, g, b = ns.OrbArt.Glow(to)
    -- A covered orb (hidden, or under a cloud) changes behind its cover: no glow or sparkle in the new colour.
    local covered = self.hid[i] ~= nil or self.cloud[i] ~= nil
    if covered then r, g, b = ns.OrbArt.Glow("hidden") end
    self.cells[i] = to
    self.meta[i] = (to == "bomb" and fuses) and fuses[i] or nil
    local orb = self.orbs[i]
    if not orb then
      orb = self:_acquire(to)
      self.orbs[i] = orb
      local x, y = self:CellCenter(i)
      place(orb, self.clip, x, y)
    end
    local x, y = self:CellCenter(i)
    local size0 = self.orbSize
    local dur = T.morph * k
    local swapped = false
    orb.glow:Show()
    orb.glow:SetVertexColor(r, g, b)
    self:_tween(dur, function(p)
      if p < 0.45 then
        local q = p / 0.45
        orb:SetOrbSize(size0 * (1 - 0.45 * inQuad(q)))
        orb.flash:SetAlpha(q)
        orb.glow:SetAlpha(q * 0.8)
      else
        if not swapped then
          swapped = true
          orb:SetType(to)
          orb:SetFuse(self.meta[i])
          orb.glow:SetVertexColor(r, g, b)
        end
        local q = (p - 0.45) / 0.55
        orb:SetOrbSize(size0 * (0.55 + 0.45 * outBack(q)))
        orb.flash:SetAlpha(1 - q)
        orb.glow:SetAlpha(0.8 * (1 - q))
      end
    end, function()
      if not swapped then orb:SetType(to); orb:SetFuse(self.meta[i]) end
      orb:SetOrbSize(size0)
      orb.flash:SetAlpha(0)
      orb.glow:Hide()
    end, t)
    if mode ~= "minimal" and not covered then self:_sparkle(x, y, r, g, b, self.cs, 0.3 * max(k, 0.6), t + dur * 0.4) end
    t = t + T.morphStagger * k
  end
  if #cells > 0 then play("convert") end
  local total = t + T.morph * k
  self:_at(total, function() self:_layout() end)
  return total + 0.01
end

-- --------------------------------------------------------------- tutorial guide

function View:_guideTex(layer)
  self.guideTex = self.guideTex or {}
  local t = table.remove(self.guideTex)
  if not t then t = self.guide:CreateTexture(nil, layer or "ARTWORK") end
  t:Show()
  self.guideUsed = self.guideUsed or {}
  self.guideUsed[#self.guideUsed + 1] = t
  return t
end

function View:ShowGuide(path, text)
  self:HideGuide()
  if not path or #path < 2 then return end
  self.guidePath = path
  local cs = self.cs
  -- Dots along the path and a chevron at each cell boundary.
  for k = 2, #path do
    local x0, y0 = self:CellCenter(path[k - 1])
    local x1, y1 = self:CellCenter(path[k])
    local dx, dy = x1 - x0, y1 - y0
    local len = sqrt(dx * dx + dy * dy)
    local n = max(1, floor(len / 11))
    for s = 1, n - 1 do
      local f = s / n
      local d = self:_guideTex("ARTWORK")
      d:SetTexture(ns.OrbArt.Media("spark"))
      d:SetBlendMode("ADD")
      d:SetVertexColor(1, 0.92, 0.55, 0.85)
      d:SetSize(9, 9)
      d:SetPoint("CENTER", self.guide, "TOPLEFT", x0 + dx * f, -(y0 + dy * f))
    end
    local a = self:_guideTex("OVERLAY")
    a:SetTexture(ns.OrbArt.Media("chevron"))
    a:SetBlendMode("BLEND")
    a:SetVertexColor(1, 0.85, 0.35, 0.95)
    a:SetSize(24, 24)
    a:SetPoint("CENTER", self.guide, "TOPLEFT", x0 + dx * 0.5, -(y0 + dy * 0.5))
    -- Screen y is up, board y is down: negate dy for the rotation.
    if a.SetRotation then a:SetRotation(atan2(-dy, dx)) end
  end
  -- Start ring and end ring.
  local sx, sy = self:CellCenter(path[1])
  local ring = self:_guideTex("OVERLAY")
  ring:SetTexture(ns.OrbArt.Media("ring"))
  ring:SetBlendMode("ADD")
  ring:SetVertexColor(1, 0.85, 0.3)
  ring:SetSize(cs, cs)
  ring:SetPoint("CENTER", self.guide, "TOPLEFT", sx, -sy)
  self.guideRing = ring
  local ex, ey = self:CellCenter(path[#path])
  local endRing = self:_guideTex("OVERLAY")
  endRing:SetTexture(ns.OrbArt.Media("ring"))
  endRing:SetBlendMode("ADD")
  endRing:SetVertexColor(0.5, 1, 0.5, 0.8)
  endRing:SetSize(cs * 0.8, cs * 0.8)
  endRing:SetPoint("CENTER", self.guide, "TOPLEFT", ex, -ey)
  -- Ghost orb + pointer that travel the path on a loop.
  if not self.guideGhost then
    self.guideGhost = self.guide:CreateTexture(nil, "OVERLAY", nil, 1)
    self.guidePointer = self.guide:CreateTexture(nil, "OVERLAY", nil, 2)
    self.guidePointer:SetTexture(ns.OrbArt.Media("pointer"))
    self.guidePointer:SetSize(34, 34)
    self.guideText = self.guide:CreateFontString(nil, "OVERLAY")
    self.guideText:SetFont(FONT, 13, "OUTLINE")
    self.guideText:SetPoint("TOP", self.guide, "TOP", 0, -4)
    self.guideText:SetWidth(self.width - 20)
    self.guideText:SetTextColor(1, 0.95, 0.75)
  end
  ns.OrbArt.Apply(self.guideGhost, self.cells[path[1]])
  self.guideGhost:SetSize(self.orbSize * 0.9, self.orbSize * 0.9)
  self.guideGhost:SetAlpha(0.55)
  self.guideGhost:Show()
  self.guidePointer:Show()
  self.guideText:SetText(text or "")
  self.guideText:SetShown(text ~= nil and text ~= "")
  self.guide:Show()
  self.guideActive = true
  self.guideParked = false
  self:_resetGuidePointer()
  self:_wake()
end

function View:_resetGuidePointer()
  self.guideT = 0
end

-- Parks the pointer at the start of the path; OnUpdate can sleep until the cursor enters the board.
function View:_parkGuide()
  self.guideParked = true
  local x, y = self:CellCenter(self.guidePath[1])
  self.guideGhost:SetPoint("CENTER", self.guide, "TOPLEFT", x, -y)
  self.guidePointer:SetPoint("TOPLEFT", self.guide, "TOPLEFT", x - 6, -(y + 2))
  self.guideGhost:Show()
  self.guidePointer:Show()
  if self.guideRing then
    self.guideRing:SetSize(self.cs, self.cs)
    self.guideRing:SetAlpha(0.9)
  end
end

function View:HideGuide()
  if self.guideUsed then
    for _, t in ipairs(self.guideUsed) do
      t:Hide()
      t:ClearAllPoints()
      if t.SetRotation then t:SetRotation(0) end
      self.guideTex[#self.guideTex + 1] = t
    end
    self.guideUsed = {}
  end
  self.guideActive = false
  self.guidePath = nil
  self.guide:Hide()
  self:_sleepIfIdle()
end

function View:_updateGuide(elapsed)
  local path = self.guidePath
  if not path then return end
  -- Hide the travelling pointer while the player is dragging; keep the path visible.
  local hidePointer = self.dragging
  self.guideGhost:SetShown(not hidePointer)
  self.guidePointer:SetShown(not hidePointer)
  self.guideT = (self.guideT or 0) + elapsed
  local perStep = 0.32
  local hold = 0.6
  local total = hold + perStep * (#path - 1) + hold
  if self.guideT >= total * GUIDE_LOOPS and not self.dragging then
    self:_parkGuide()
    return
  end
  local t = self.guideT % total
  local x, y
  if t < hold then
    x, y = self:CellCenter(path[1])
  elseif t > total - hold then
    x, y = self:CellCenter(path[#path])
  else
    local s = (t - hold) / perStep
    local k = floor(s) + 1
    local f = s - floor(s)
    local x0, y0 = self:CellCenter(path[k])
    local x1, y1 = self:CellCenter(path[min(k + 1, #path)])
    f = f * f * (3 - 2 * f)
    x, y = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f
  end
  self.guideGhost:SetPoint("CENTER", self.guide, "TOPLEFT", x, -y)
  self.guidePointer:SetPoint("TOPLEFT", self.guide, "TOPLEFT", x - 6, -(y + 2))
  local pulse = 0.5 + 0.5 * sin(self.clock * 5)
  if self.guideRing then
    local s = self.cs * (0.95 + 0.12 * pulse)
    self.guideRing:SetSize(s, s)
    self.guideRing:SetAlpha(0.55 + 0.45 * pulse)
  end
end
