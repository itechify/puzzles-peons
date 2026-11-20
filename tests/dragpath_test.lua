local T, ns = ...
local DragPath, Board, RNG = ns.DragPath, ns.Board, ns.RNG

local COLS, ROWS = 6, 5
local function idx(c, r) return (r - 1) * COLS + c end
local function centre(c, r) return c - 0.5, r - 0.5 end

-- Copies the entered list (the tracker reuses it).
local function moveTo(t, x, y)
  local out = {}
  for k, v in ipairs(t:moveTo(x, y)) do out[k] = v end
  return out
end

local function assertAdjacentPath(path, label)
  local b = Board.new(COLS, ROWS)
  for k = 2, #path do
    T.ok(Board.adjacent(b, path[k - 1], path[k]),
      (label or "") .. " step " .. k .. " " .. path[k - 1] .. "->" .. path[k] .. " is not 8-adjacent")
  end
end

-- Moves along a straight line in `n` small calls.
local function sweep(t, x0, y0, x1, y1, n)
  for s = 1, n do
    local f = s / n
    t:moveTo(x0 + (x1 - x0) * f, y0 + (y1 - y0) * f)
  end
end

T.test("starts on the pickup cell with no swaps", function()
  local t = DragPath.new(COLS, ROWS, idx(3, 2))
  T.eq(t.path, { idx(3, 2) })
  T.eq(t:swaps(), 0)
  T.eq(moveTo(t, centre(3, 2)), {})
  T.eq(moveTo(t, 2.7, 1.8), {}, "moving inside the start cell enters nothing")
  T.eq(t.cell, idx(3, 2))
end)

T.test("an orthogonal move enters the neighbour once it is a margin deep", function()
  local t = DragPath.new(COLS, ROWS, idx(1, 1), centre(1, 1))
  T.eq(moveTo(t, 1.05, 0.5), {}, "just past the border is not enough")
  T.eq(moveTo(t, 1.2, 0.5), { idx(2, 1) })
  T.eq(t.path, { idx(1, 1), idx(2, 1) })
  T.eq(t:swaps(), 1)
end)

T.test("jitter across a border does not swap back and forth", function()
  local t = DragPath.new(COLS, ROWS, idx(2, 3), centre(2, 3))
  t:moveTo(2.3, 2.5) -- enter (3, 3)
  T.eq(t.cell, idx(3, 3))
  for k = 1, 40 do
    local x = 2.0 + ((k % 2 == 0) and 0.08 or -0.08)
    t:moveTo(x, 2.5 + ((k % 3) - 1) * 0.02)
  end
  T.eq(t.path, { idx(2, 3), idx(3, 3) }, "border jitter of +/-0.08 cell is absorbed")
end)

T.test("backtracking swaps back through the same cells", function()
  local t = DragPath.new(COLS, ROWS, idx(1, 3), centre(1, 3))
  sweep(t, 0.5, 2.5, 3.5, 2.5, 30)
  sweep(t, 3.5, 2.5, 0.5, 2.5, 30)
  T.eq(t.path, { idx(1, 3), idx(2, 3), idx(3, 3), idx(4, 3), idx(3, 3), idx(2, 3), idx(1, 3) })
  local b = Board.fromRows({ "FINLDH", "HDLNIF", "FINLDH", "HDLNIF", "FINLDH" })
  local before = Board.serialize(b)
  Board.applyPath(b, t.path)
  T.eq(Board.serialize(b), before, "a there-and-back path restores the board")
end)

T.test("a fast horizontal sweep in one call skips no cell", function()
  local t = DragPath.new(COLS, ROWS, idx(1, 2), centre(1, 2))
  T.eq(moveTo(t, 5.5, 1.5), { idx(2, 2), idx(3, 2), idx(4, 2), idx(5, 2), idx(6, 2) })
end)

T.test("a fast diagonal sweep in one call yields only diagonal steps", function()
  local t = DragPath.new(COLS, ROWS, idx(1, 1), centre(1, 1))
  T.eq(moveTo(t, 4.5, 4.5), { idx(2, 2), idx(3, 3), idx(4, 4), idx(5, 5) })
  local u = DragPath.new(COLS, ROWS, idx(6, 5), centre(6, 5))
  T.eq(moveTo(u, 1.5, 0.5), { idx(5, 4), idx(4, 3), idx(3, 2), idx(2, 1) })
end)

T.test("crossing near a corner yields one diagonal step", function()
  -- Lines that pass up to ~0.2 cell beside the exact corner still read as diagonals.
  for _, off in ipairs({ 0, 0.08, -0.08, 0.15, -0.15, 0.2, -0.2 }) do
    local t = DragPath.new(COLS, ROWS, idx(2, 2), centre(2, 2))
    -- From the centre of (2,2) through the point (2+off, 2) to the centre of (3,3) and beyond.
    local x0, y0 = 1.5, 1.5
    local x1, y1 = 2.5 + off, 2.5 - off
    sweep(t, x0, y0, x1, y1, 12)
    T.eq(t.path, { idx(2, 2), idx(3, 3) }, "offset " .. off)
  end
end)

T.test("a line clearly beside the corner gives two orthogonal steps", function()
  local t = DragPath.new(COLS, ROWS, idx(2, 2), centre(2, 2))
  -- Right along the middle of row 2, then down the middle of column 3.
  sweep(t, 1.5, 1.5, 2.5, 1.5, 10)
  sweep(t, 2.5, 1.5, 2.5, 2.5, 10)
  T.eq(t.path, { idx(2, 2), idx(3, 2), idx(3, 3) })
end)

T.test("a straight sweep hugging a row border gives only orthogonal steps", function()
  -- Moving along y = 1.97 (just above the border between rows 2 and 3) stays in row 2.
  local t = DragPath.new(COLS, ROWS, idx(1, 2), 0.5, 1.97)
  sweep(t, 0.5, 1.97, 5.5, 1.97, 60)
  T.eq(t.path, { idx(1, 2), idx(2, 2), idx(3, 2), idx(4, 2), idx(5, 2), idx(6, 2) })
  -- Same just below the border: starts in row 3 and stays there.
  local u = DragPath.new(COLS, ROWS, idx(1, 3), 0.5, 2.03)
  sweep(u, 0.5, 2.03, 5.5, 2.03, 60)
  T.eq(u.path, { idx(1, 3), idx(2, 3), idx(3, 3), idx(4, 3), idx(5, 3), idx(6, 3) })
end)

T.test("orthogonal steps along a board edge are not deferred", function()
  -- Along the very top of row 1 there is no diagonal neighbour above, so nothing waits.
  local t = DragPath.new(COLS, ROWS, idx(1, 1), 0.5, 0.05)
  T.eq(moveTo(t, 1.15, 0.05), { idx(2, 1) })
end)

T.test("the cursor outside the board clamps to the nearest edge cell and the move continues", function()
  local t = DragPath.new(COLS, ROWS, idx(5, 3), centre(5, 3))
  T.eq(moveTo(t, 9.0, 2.5), { idx(6, 3) }, "far right clamps to the last column")
  T.eq(moveTo(t, 40.0, 2.5), {}, "further out changes nothing")
  T.eq(moveTo(t, 12.0, -6.0), { idx(6, 2), idx(6, 1) }, "up and out walks the edge column")
  T.eq(moveTo(t, -3.0, -3.0), { idx(5, 1), idx(4, 1), idx(3, 1), idx(2, 1), idx(1, 1) }, "walks the top edge")
  T.eq(moveTo(t, -3.0, 99), { idx(1, 2), idx(1, 3), idx(1, 4), idx(1, 5) }, "down the left edge")
  T.eq(moveTo(t, 0.5, 4.5), {}, "coming back inside the corner cell")
  assertAdjacentPath(t.path)
end)

T.test("one big move and many small moves along the same line agree", function()
  local lines = {
    { 0.5, 0.5, 5.5, 4.5 }, { 5.5, 0.5, 0.5, 3.7 }, { 0.2, 2.5, 5.9, 2.4 },
    { 3.5, 4.5, 3.6, 0.1 }, { 0.5, 4.5, 4.2, 0.3 },
  }
  for _, l in ipairs(lines) do
    local start = DragPath.cellAt(COLS, ROWS, l[1], l[2])
    local a = DragPath.new(COLS, ROWS, start, l[1], l[2])
    a:moveTo(l[3], l[4])
    -- The result must not depend much on the frame rate: same end cell, valid steps, and the
    -- same number of swaps give or take one (sample points land differently near corners).
    for _, calls in ipairs({ 3, 7, 23, 47, 101 }) do
      local b = DragPath.new(COLS, ROWS, start, l[1], l[2])
      sweep(b, l[1], l[2], l[3], l[4], calls)
      local label = "line " .. table.concat(l, ",") .. " in " .. calls .. " calls"
      T.eq(b.cell, a.cell, label)
      assertAdjacentPath(b.path, label)
      T.ok(math.abs(#b.path - #a.path) <= 1, label .. ": " .. T.show(b.path) .. " vs " .. T.show(a.path))
    end
  end
end)

T.test("random walks: every step is 8-adjacent and applyPath never errors", function()
  local rng = RNG.new(4242)
  for trial = 1, 300 do
    local start = rng:int(1, COLS * ROWS)
    local c, r = Board.cr(Board.new(COLS, ROWS), start)
    local t = DragPath.new(COLS, ROWS, start, c - 0.5, r - 0.5)
    local x, y = c - 0.5, r - 0.5
    for _ = 1, 60 do
      local mode = rng:int(1, 10)
      if mode == 1 then
        -- Teleport (a frame hitch), sometimes far outside the board.
        x, y = rng:float() * 14 - 4, rng:float() * 12 - 4
      elseif mode == 2 then
        -- Jitter.
        x, y = x + (rng:float() - 0.5) * 0.1, y + (rng:float() - 0.5) * 0.1
      else
        x, y = x + (rng:float() - 0.5) * 1.6, y + (rng:float() - 0.5) * 1.6
      end
      local entered = t:moveTo(x, y)
      for k = 1, #entered do T.ok(entered[k] >= 1 and entered[k] <= COLS * ROWS) end
    end
    assertAdjacentPath(t.path, "trial " .. trial)
    T.eq(t.cell, t.path[#t.path])
    local b = Board.fill(Board.new(COLS, ROWS), RNG.new(trial))
    local swaps = Board.applyPath(b, t.path)
    T.eq(swaps, t:swaps())
  end
end)

T.test("the entered list is reused between calls", function()
  local t = DragPath.new(COLS, ROWS, idx(1, 1), centre(1, 1))
  local a = t:moveTo(1.5, 0.5)
  local b = t:moveTo(1.6, 0.5)
  T.ok(a == b, "same table")
  T.eq(#b, 0, "cleared on the next call")
end)

T.test("cellAt clamps and indexes in reading order", function()
  T.eq(DragPath.cellAt(COLS, ROWS, 0.1, 0.1), 1)
  T.eq(DragPath.cellAt(COLS, ROWS, 5.9, 0.1), 6)
  T.eq(DragPath.cellAt(COLS, ROWS, 0.1, 1.1), 7)
  T.eq(DragPath.cellAt(COLS, ROWS, 99, 99), 30)
  T.eq(DragPath.cellAt(COLS, ROWS, -5, -5), 1)
  T.eq(DragPath.cellAt(COLS, ROWS, 6, 5), 30, "the far edges belong to the last cell")
end)
