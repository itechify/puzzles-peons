local ADDON, ns = ...
-- Turns cursor movement into the sequence of cells the held orb enters. Pure: no WoW API.
--
-- Coordinates are board-local, in CELL UNITS: x grows to the right from the board's left edge,
-- y grows DOWN from the board's top edge. Cell (c, r) covers x in [c-1, c) and y in [r-1, r).
-- The UI converts from WoW's bottom-left screen coordinates before calling moveTo.
--
--   local t = DragPath.new(cols, rows, startCell [, x, y [, blocked]])
--   local entered = t:moveTo(x, y)   -- cells newly entered by this move, in order (may be empty)
--   t.path                            -- { startCell, ... } every cell visited, ready for Board.applyPath
--   t.cell                            -- the cell the held orb is in now
--   t:swaps()                         -- #path - 1
--   blocked(cell) -> true             -- optional (locked orbs): the held orb never enters a blocked cell
--
-- Guarantees:
--  * Every step is to an 8-adjacent cell (never the same cell), so Board.applyPath never errors.
--  * Movement is followed exactly along each straight segment: a step happens where the segment
--    crosses a hysteresis or corner line, never at a sample point. Fast movement skips no cell, and
--    the same gesture gives the same path however many segments (frames) it is cut into.
--  * Points outside the board are clamped to it: the move continues along the nearest edge cell.
--  * Hysteresis: a neighbour is entered only once the point is MARGIN deep into it on every axis
--    that changes, so jitter on a border does not swap back and forth.
--  * Corners: an orthogonal step is deferred while the point sits in the small square next to a
--    corner shared with a diagonal neighbour. Crossing near a corner therefore yields one diagonal
--    step instead of two orthogonal ones.
--
--  * Blocked cells (Locked orbs, Core/Board.lua): the tracker never steps into one, so the drag stops at it like it
--    stops at the board edge. A step toward a blocked diagonal slides along the free side instead (as along an
--    edge); when every way is blocked the held orb stays where it is. The target is still worked out from the
--    cursor alone, so the same gesture gives the same path however it is cut into segments.
--
-- `entered` is a table owned by the tracker and reused by every moveTo call (no per-frame garbage).
-- Copy it if you need to keep it.

local DragPath = {}
ns.DragPath = DragPath

DragPath.MARGIN = 0.12     -- depth into a neighbour needed to enter it (inner region = 1 - 2 * MARGIN)
DragPath.CORNER = 0.33     -- corner triangle where orthogonal steps wait for a diagonal (see _target)
DragPath.EPS = 1e-6

local floor = math.floor

local Tracker = {}
Tracker.__index = Tracker

local function sign(v)
  if v > 0 then return 1 elseif v < 0 then return -1 end
  return 0
end

function DragPath.new(cols, rows, startCell, x, y, blocked)
  assert(cols and rows and startCell, "DragPath.new(cols, rows, startCell)")
  local c = (startCell - 1) % cols + 1
  local r = floor((startCell - 1) / cols) + 1
  assert(r >= 1 and r <= rows, "startCell out of range")
  local t = setmetatable({
    cols = cols, rows = rows,
    c = c, r = r, cell = startCell,
    path = { startCell },
    entered = {},
    blocked = blocked,
  }, Tracker)
  if x and y then
    t.rawX, t.rawY = x, y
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

-- The next cell (column, row) one 8-adjacent step from the current one towards (tc, tr), or nil when every
-- way that gets closer is blocked. The straight (diagonal) step comes first; a blocked diagonal slides along
-- the free side. Without blocked cells this is always the plain step.
function Tracker:_next(tc, tr)
  local dc, dr = sign(tc - self.c), sign(tr - self.r)
  local blocked = self.blocked
  local nc, nr = self.c + dc, self.r + dr
  if not (blocked and blocked((nr - 1) * self.cols + nc)) then return nc, nr end
  if dc ~= 0 and dr ~= 0 then
    if not blocked((self.r - 1) * self.cols + nc) then return nc, self.r end
    if not blocked((nr - 1) * self.cols + self.c) then return self.c, nr end
  end
  return nil
end

-- Walks one 8-adjacent step at a time towards the target of point (x, y) (normally one step), stopping at
-- a blocked cell. Returns whether it moved.
function Tracker:_walkTo(x, y)
  local tc, tr = self:_target(x, y)
  local moved = false
  while tc ~= self.c or tr ~= self.r do
    local nc, nr = self:_next(tc, tr)
    if not nc then break end
    self:_step(nc, nr)
    moved = true
  end
  return moved
end

-- Every line that can change _target's answer for the current cell, as { a, b, d } meaning a*x + b*y = d
-- (written into the reused scratch table; returns the count). Between two consecutive crossings of
-- these lines along a straight segment, the target is constant.
--   * cell borders one and two cells out (which neighbour the point is in, and "more than one away"),
--   * the hysteresis lines MARGIN past each border,
--   * the four corner-triangle diagonals (x + y and x - y at +/- CORNER around the cell's corner lines).
local LINES = {}
for k = 1, 16 do LINES[k] = { 0, 0, 0 } end
local function put(n, a, b, d)
  local l = LINES[n]
  l[1], l[2], l[3] = a, b, d
end
function Tracker:_lines()
  local c, r, m, k = self.c, self.r, DragPath.MARGIN, DragPath.CORNER
  put(1, 1, 0, c - 2); put(2, 1, 0, c - 1 - m); put(3, 1, 0, c - 1)
  put(4, 1, 0, c); put(5, 1, 0, c + m); put(6, 1, 0, c + 1)
  put(7, 0, 1, r - 2); put(8, 0, 1, r - 1 - m); put(9, 0, 1, r - 1)
  put(10, 0, 1, r); put(11, 0, 1, r + m); put(12, 0, 1, r + 1)
  put(13, 1, 1, c + r - 1 + k); put(14, 1, 1, c + r - 1 - k)
  put(15, 1, -1, c - r + k); put(16, 1, -1, c - r - k)
  return 16
end

local CROSS = {}  -- reused list of crossing parameters

-- Follows the straight segment (x0, y0) -> (x1, y1) (already inside the board) from t = 0 to 1,
-- stepping exactly where the target changes. The result depends only on the line, not on how
-- a gesture is cut into segments.
function Tracker:_segment(x0, y0, x1, y1)
  local dx, dy = x1 - x0, y1 - y0
  local t0 = 0
  for _ = 1, 64 do -- each pass steps at least once or ends; 64 is far more than a board needs
    local n = self:_lines()
    local nc = 0
    for i = 1, n do
      local l = LINES[i]
      local den = l[1] * dx + l[2] * dy
      if den ~= 0 then
        local t = (l[3] - l[1] * x0 - l[2] * y0) / den
        if t > t0 and t < 1 then
          nc = nc + 1
          CROSS[nc] = t
        end
      end
    end
    for k = #CROSS, nc + 1, -1 do CROSS[k] = nil end
    table.sort(CROSS)
    nc = nc + 1
    CROSS[nc] = 1
    -- The first open interval (prev, CROSS[i]) whose target differs from the current cell.
    local prev, stepped = t0, false
    for i = 1, nc do
      local t = CROSS[i]
      if t > prev then
        local mid = (prev + t) * 0.5
        local px, py = x0 + dx * mid, y0 + dy * mid
        local tc, tr = self:_target(px, py)
        if tc ~= self.c or tr ~= self.r then
          -- A blocked target leaves the cell unchanged: the scan then moves on along the segment.
          if self:_walkTo(px, py) then
            t0, stepped = prev, true
            break
          end
        end
        prev = t
      end
    end
    if not stepped then
      -- The end point itself (a segment may stop exactly on a line).
      if t0 < 1 then self:_walkTo(x1, y1) end
      return
    end
  end
end

local SPLIT = {}  -- reused list of board-edge crossing parameters
local function cut(ns, den, num)
  if den ~= 0 then
    local t = num / den
    if t > 0 and t < 1 then ns = ns + 1; SPLIT[ns] = t end
  end
  return ns
end

-- Moves the cursor to (x, y). Returns the reused list of cells entered by this move.
function Tracker:moveTo(x, y)
  local e = self.entered
  for k = #e, 1, -1 do e[k] = nil end
  local lx, ly = self.rawX, self.rawY
  if not lx then
    lx, ly = self.lastX, self.lastY
    if not lx then
      -- First point: treat the start cell's centre as where the drag came from.
      lx, ly = self.c - 0.5, self.r - 0.5
    end
  end
  -- Points outside the board are clamped. Clamping is linear on each piece of the segment between
  -- its crossings of the clamp lines, so split there and follow each clamped piece exactly.
  local eps = DragPath.EPS
  local dx, dy = x - lx, y - ly
  local ns = 0
  ns = cut(ns, dx, eps - lx); ns = cut(ns, dx, self.cols - eps - lx)
  ns = cut(ns, dy, eps - ly); ns = cut(ns, dy, self.rows - eps - ly)
  for k = #SPLIT, ns + 1, -1 do SPLIT[k] = nil end
  table.sort(SPLIT)
  ns = ns + 1
  SPLIT[ns] = 1
  local px, py = self:clamp(lx, ly)
  for i = 1, ns do
    local t = SPLIT[i]
    local qx, qy = self:clamp(lx + dx * t, ly + dy * t)
    if i == ns then qx, qy = self:clamp(x, y) end
    self:_segment(px, py, qx, qy)
    px, py = qx, qy
  end
  self.rawX, self.rawY = x, y
  self.lastX, self.lastY = self:clamp(x, y)
  return e
end

-- Cell index under a board-local point (clamped), or nil when the board is empty.
function DragPath.cellAt(cols, rows, x, y)
  local e = DragPath.EPS
  if x < e then x = e elseif x > cols - e then x = cols - e end
  if y < e then y = e elseif y > rows - e then y = rows - e end
  return (floor(y)) * cols + floor(x) + 1
end

