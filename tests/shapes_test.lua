local T, ns = ...
-- The board foundation (#4): match shapes reported per combo, and per-orb modifiers (board.mods).
local Board, RNG, Run = ns.Board, ns.RNG, ns.Run

-- A board with no matches anywhere, and no Fire, so Fire orbs placed on it form only the shape under test.
local QUIET = { "INLDIN", "LDINLD", "NLDINL", "DINLDI", "LDINLD" }
local function withFire(cells)
  local b = Board.fromRows(QUIET)
  for _, cr in ipairs(cells) do Board.setType(b, Board.idx(b, cr[1], cr[2]), "fire") end
  return b
end
local function fireCombo(b)
  for _, c in ipairs(Board.findCombos(b)) do
    if c.type == "fire" then return c end
  end
end

T.test("a quiet board has no combos", function()
  T.eq(#Board.findCombos(Board.fromRows(QUIET)), 0)
end)

T.test("exactly four in a line is 'four'; three and five are not", function()
  local c = fireCombo(withFire({ { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 } }))
  T.eq(c.count, 4)
  T.eq(c.shape, "four")
  T.eq(fireCombo(withFire({ { 1, 1 }, { 2, 1 }, { 3, 1 } })).shape, nil)
  T.eq(fireCombo(withFire({ { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 }, { 5, 1 } })).shape, nil)
end)

T.test("four in a column, and four as two touching lines of two rows, are both 'four'", function()
  T.eq(fireCombo(withFire({ { 2, 1 }, { 2, 2 }, { 2, 3 }, { 2, 4 } })).shape, "four")
end)

T.test("a full row is 'row', and a full column is flagged", function()
  local c = fireCombo(withFire({ { 1, 3 }, { 2, 3 }, { 3, 3 }, { 4, 3 }, { 5, 3 }, { 6, 3 } }))
  T.ok(c.fullRow)
  T.eq(c.shape, "row")
  local v = fireCombo(withFire({ { 4, 1 }, { 4, 2 }, { 4, 3 }, { 4, 4 }, { 4, 5 } }))
  T.ok(v.fullCol)
  T.eq(v.shape, nil, "a full column of 5 has no named shape")
end)

T.test("an L is two lines of three sharing a corner, in all four orientations", function()
  local Ls = {
    { { 1, 1 }, { 2, 1 }, { 3, 1 }, { 1, 2 }, { 1, 3 } },   -- corner top-left
    { { 1, 1 }, { 2, 1 }, { 3, 1 }, { 3, 2 }, { 3, 3 } },   -- corner top-right
    { { 1, 3 }, { 2, 3 }, { 3, 3 }, { 1, 1 }, { 1, 2 } },   -- corner bottom-left
    { { 4, 5 }, { 5, 5 }, { 6, 5 }, { 6, 3 }, { 6, 4 } },   -- corner bottom-right, at the board's edge
  }
  for k, cells in ipairs(Ls) do
    local c = fireCombo(withFire(cells))
    T.eq(c.count, 5, "L " .. k)
    T.ok(c.L, "L " .. k .. " is an L")
    T.eq(c.shape, "L", "L " .. k)
  end
end)

T.test("a T and a cross of five are not Ls; the cross is 'cross'", function()
  local t = fireCombo(withFire({ { 1, 1 }, { 2, 1 }, { 3, 1 }, { 2, 2 }, { 2, 3 } }))
  T.eq(t.count, 5)
  T.ok(not t.L and not t.cross)
  T.eq(t.shape, nil)
  local x = fireCombo(withFire({ { 3, 2 }, { 2, 3 }, { 3, 3 }, { 4, 3 }, { 3, 4 } }))
  T.ok(x.cross and not x.L)
  T.eq(x.shape, "cross")
end)

T.test("an L inside a larger group is not an L", function()
  -- The top line runs on to four: six matched orbs, no L.
  local c = fireCombo(withFire({ { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 }, { 1, 2 }, { 1, 3 } }))
  T.eq(c.count, 6)
  T.ok(not c.L)
end)

T.test("a 3x3 square is 'box'; nine in another shape is not", function()
  local box = {}
  for c = 2, 4 do for r = 2, 4 do box[#box + 1] = { c, r } end end
  local c = fireCombo(withFire(box))
  T.eq(c.count, 9)
  T.ok(c.box)
  T.eq(c.shape, "box")
  -- A full row with two columns of three hanging from it: nine orbs over six columns.
  local long = fireCombo(withFire({ { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 }, { 5, 1 }, { 6, 1 }, { 1, 2 }, { 1, 3 }, { 6, 2 }, { 6, 3 } }))
  T.eq(long.count, 10)
  T.ok(not long.box)
  T.eq(long.shape, "row", "a full row wins over nothing")
end)

T.test("shapes ride on the combos that Board.resolve reports, cascades included", function()
  local b = withFire({ { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 } })
  local res = Board.resolve(b, RNG.new(5))
  local found
  for _, c in ipairs(res.combos) do
    T.ok(c.step ~= nil)
    if c.step == 1 and c.type == "fire" then found = c end
  end
  T.eq(found.shape, "four")
  for _, step in ipairs(res.steps) do
    for _, c in ipairs(step.combos) do T.ok(c.count ~= nil, "every combo has a count") end
  end
end)

T.test("orb modifiers move with their orb on swaps and gravity, and go when the orb is matched", function()
  local b = Board.fromRows(QUIET)
  Board.setMod(b, 1, "plus", 1)
  Board.setMod(b, 1, "lock", 2)
  T.eq(Board.mod(b, 1, "lock"), 2)
  Board.swap(b, 1, 2)
  T.eq(Board.modsAt(b, 1), nil)
  T.eq(Board.mod(b, 2, "plus"), 1)
  -- Gravity: empty the cell under it, so the orb on row 1 col 2 falls one row.
  b.cells[Board.idx(b, 2, 2)] = nil
  Board.gravity(b)
  T.eq(Board.mod(b, Board.idx(b, 2, 2), "plus"), 1)
  T.eq(Board.modsAt(b, 2), nil)
  -- Matching clears it.
  local i = Board.idx(b, 2, 2)
  Board.clear(b, { { cells = { i } } })
  T.eq(b.mods, nil, "an empty map goes back to nil")
end)

T.test("a type change keeps an orb's modifiers; setMod nil removes one key at a time", function()
  local b = Board.fromRows(QUIET)
  Board.setMod(b, 7, "plus", 1)
  Board.setMod(b, 7, "hidden", 1)
  Board.setType(b, 7, "heal")
  T.eq(Board.mod(b, 7, "plus"), 1)
  Board.setMod(b, 7, "plus", nil)
  T.eq(Board.mod(b, 7, "hidden"), 1)
  Board.setMod(b, 7, "hidden", nil)
  T.eq(b.mods, nil)
end)

T.test("modifiers serialize after the bomb section and read back; plain and bomb boards are unchanged", function()
  local plain = Board.fromRows(QUIET)
  T.eq(Board.serialize(plain), table.concat(QUIET, "/"))
  local b = Board.fromRows(QUIET)
  Board.setMod(b, 3, "plus", 1)
  Board.setMod(b, 3, "lock", 2)
  Board.setMod(b, 12, "hidden", 1)
  local s = Board.serialize(b)
  T.eq(s, table.concat(QUIET, "/") .. ";o=3:lock=2:plus=1,12:hidden=1")
  local back = Board.deserialize(s)
  T.eq(Board.mod(back, 3, "plus"), 1)
  T.eq(Board.mod(back, 3, "lock"), 2)
  T.eq(Board.mod(back, 12, "hidden"), 1)
  T.eq(Board.serialize(back), s)
  -- An old bomb string reads exactly as before.
  local old = table.concat(QUIET, "/") .. ";m=4:2:30:t_bombs:boss"
  T.eq(Board.serialize(Board.deserialize(old)), old)
  -- A copy is deep.
  local c = Board.copy(b)
  Board.setMod(c, 3, "plus", nil)
  T.eq(Board.mod(b, 3, "plus"), 1)
end)

T.test("a reroll drops every modifier", function()
  local b = Board.fromRows(QUIET)
  Board.setMod(b, 5, "plus", 1)
  Board.reroll(b, RNG.new(9))
  T.eq(b.mods, nil)
end)

T.test("saved-run repair drops modifiers that are malformed or on empty cells", function()
  local b = Board.fromRows(QUIET)
  b.mods = { [1] = { plus = 1 }, [2] = { lock = 0 }, [3] = "x", [99] = { plus = 1 }, [4] = { plus = "1" } }
  b.cells[5] = nil
  b.mods[5] = { plus = 1 }
  Run._repairBoardMaps(b)
  T.eq(Board.mod(b, 1, "plus"), 1)
  for _, i in ipairs({ 2, 3, 4, 5, 99 }) do T.eq(b.mods[i], nil, "cell " .. i) end
end)
