local ADDON, ns = ...
-- Turns cursor movement into the sequence of cells the held orb enters. Pure: no WoW API.
--
-- Coordinates are board-local, in CELL UNITS: x grows to the right from the board's left edge,
-- y grows DOWN from the board's top edge. Cell (c, r) covers x in [c-1, c) and y in [r-1, r).
-- The UI converts from WoW's bottom-left screen coordinates before calling moveTo.
--
--   local t = DragPath.new(cols, rows, startCell [, x, y])
--   local entered = t:moveTo(x, y)   -- cells newly entered by this move, in order (may be empty)
--   t.path                            -- { startCell, ... } every cell visited, ready for Board.applyPath
--   t.cell                            -- the cell the held orb is in now
--   t:swaps()                         -- #path - 1
--
-- Guarantees:
--  * Every step is to an 8-adjacent cell (never the same cell), so Board.applyPath never errors.
--  * Fast movement is sampled along the segment (at most SAMPLE cells apart), so no cell is skipped.
--  * Points outside the board are clamped to it: the move continues along the nearest edge cell.
--  * Hysteresis: a neighbour is entered only once the point is MARGIN deep into it on every axis
--    that changes, so jitter on a border does not swap back and forth.
--  * Corners: an orthogonal step is deferred while the point sits in the small square next to a
--    corner shared with a diagonal neighbour. Crossing near a corner therefore yields one diagonal
--    step instead of two orthogonal ones.
--
-- `entered` is a table owned by the tracker and reused by every moveTo call (no per-frame garbage).
-- Copy it if you need to keep it.

local DragPath = {}
ns.DragPath = DragPath

DragPath.SAMPLE = 0.05     -- max distance between samples along a segment, in cells
DragPath.MARGIN = 0.12     -- depth into a neighbour needed to enter it (inner region = 1 - 2 * MARGIN)
DragPath.CORNER = 0.4      -- corner triangle where orthogonal steps wait for a diagonal (see _target)
DragPath.EPS = 1e-6

local floor, sqrt, ceil = math.floor, math.sqrt, math.ceil

local Tracker = {}
Tracker.__index = Tracker

local function sign(v)
  if v > 0 then return 1 elseif v < 0 then return -1 end
  return 0
end

function DragPath.new(cols, rows, startCell, x, y)
  assert(cols and rows and startCell, "DragPath.new(cols, rows, startCell)")
  local c = (startCell - 1) % cols + 1
  local r = floor((startCell - 1) / cols) + 1
  assert(r >= 1 and r <= rows, "startCell out of range")
  local t = setmetatable({
    cols = cols, rows = rows,
    c = c, r = r, cell = startCell,
    path = { startCell },
    entered = {},
  }, Tracker)
  if x and y then
    t.lastX, t.lastY = t:clamp(x, y)
  end
  return t
end

-- Clamps a point into the board rectangle (open on the far edges).
function Tracker:clamp(x, y)
  local e = DragPath.EPS
  if x < e then x = e elseif x > self.cols - e then x = self.cols - e end
  if y < e then y = e elseif y > self.rows - e then y = self.rows - e end
  return x, y
end

function Tracker:swaps() return #self.path - 1 end

function Tracker:_step(nc, nr)
  self.c, self.r = nc, nr
  local i = (nr - 1) * self.cols + nc
  self.cell = i
  self.path[#self.path + 1] = i
  local e = self.entered
  e[#e + 1] = i
end

-- Decides which cell the held orb should be in for one sample point, given the current cell.
-- Returns the target column/row (possibly the current cell).
function Tracker:_target(x, y)
  local c, r = self.c, self.r
  local pc, pr = floor(x) + 1, floor(y) + 1
  if pc == c and pr == r then return c, r end
  local m = DragPath.MARGIN
  -- Per-axis hysteresis: an axis only changes once the point is MARGIN deep past the border.
  local tc, tr = c, r
  if pc > c then
    if x - (pc - 1) >= m or pc > c + 1 then tc = pc end
  elseif pc < c then
    if pc - x >= m or pc < c - 1 then tc = pc end
  end
  if pr > r then
    if y - (pr - 1) >= m or pr > r + 1 then tr = pr end
  elseif pr < r then
    if pr - y >= m or pr < r - 1 then tr = pr end
  end
  if tc == c and tr == r then return c, r end

  -- Corner deferral: an orthogonal step waits while the point is near a corner it shares with a
  -- diagonal neighbour that exists, since the gesture may be a diagonal one. "Near" is a triangle:
  -- (depth into the new cell) + (distance to the other border) < CORNER. For a 45-degree line that
  -- sum is constant, so any diagonal passing within CORNER/2 of the corner becomes one diagonal step,
  -- while a straight move along the middle of a row or column is never delayed.
  local k = DragPath.CORNER
  if tc ~= c and tr == r then
    local depth = (tc > c) and (x - (tc - 1)) or (tc - x)
    local fy = y - (r - 1)
    if (r > 1 and depth + fy < k) or (r < self.rows and depth + (1 - fy) < k) then return c, r end
  elseif tr ~= r and tc == c then
    local depth = (tr > r) and (y - (tr - 1)) or (tr - y)
    local fx = x - (c - 1)
    if (c > 1 and depth + fx < k) or (c < self.cols and depth + (1 - fx) < k) then return c, r end
  end
  return tc, tr
end

function Tracker:_sample(x, y)
  local tc, tr = self:_target(x, y)
  -- Walk one 8-adjacent step at a time towards the target (normally a single step).
  while tc ~= self.c or tr ~= self.r do
    self:_step(self.c + sign(tc - self.c), self.r + sign(tr - self.r))
  end
end

-- Moves the cursor to (x, y). Returns the reused list of cells entered by this move.
function Tracker:moveTo(x, y)
  local e = self.entered
  for k = #e, 1, -1 do e[k] = nil end
  x, y = self:clamp(x, y)
  local lx, ly = self.lastX, self.lastY
  if not lx then
    -- First point: treat the start cell's centre as where the drag came from.
    lx, ly = self.c - 0.5, self.r - 0.5
  end
  local dx, dy = x - lx, y - ly
  local dist = sqrt(dx * dx + dy * dy)
  local n = ceil(dist / DragPath.SAMPLE)
  if n < 1 then n = 1 end
  for s = 1, n do
    local f = s / n
    self:_sample(lx + dx * f, ly + dy * f)
  end
  self.lastX, self.lastY = x, y
  return e
end

-- Cell index under a board-local point (clamped), or nil when the board is empty.
function DragPath.cellAt(cols, rows, x, y)
  local e = DragPath.EPS
  if x < e then x = e elseif x > cols - e then x = cols - e end
  if y < e then y = e elseif y > rows - e then y = rows - e end
  return (floor(y)) * cols + floor(x) + 1
end

