local ADDON, ns = ...
-- The orb board: a cols x rows grid of orb type strings (nil = empty).
-- Cell index i = (r - 1) * cols + c, with r = 1 the TOP row and c = 1 the LEFT column.
-- Pure: no WoW API. Every change happens through functions here and returns what changed,
-- so the UI can animate exactly what the rules did.

local Board = {}
ns.Board = Board

-- Canonical orb order (deterministic iteration and random picks).
Board.ORBS = { "fire", "frost", "nature", "holy", "shadow", "heal" }
Board.ALL_TYPES = { "fire", "frost", "nature", "holy", "shadow", "heal", "blight" }

-- One-letter codes for tests and compact saves.
Board.LETTER = { fire = "F", frost = "I", nature = "N", holy = "L", shadow = "D", heal = "H", blight = "B" }
Board.FROM_LETTER = {}
for k, v in pairs(Board.LETTER) do Board.FROM_LETTER[v] = k end

Board.DEFAULT_WEIGHTS = { fire = 1, frost = 1, nature = 1, holy = 1, shadow = 1, heal = 1 }

function Board.new(cols, rows)
  return { cols = cols or 6, rows = rows or 5, cells = {} }
end

function Board.size(b) return b.cols * b.rows end
function Board.idx(b, c, r) return (r - 1) * b.cols + c end
function Board.cr(b, i)
  local r = math.floor((i - 1) / b.cols) + 1
  return i - (r - 1) * b.cols, r
end
function Board.inBounds(b, c, r) return c >= 1 and c <= b.cols and r >= 1 and r <= b.rows end

function Board.copy(b)
  local out = Board.new(b.cols, b.rows)
  for i = 1, Board.size(b) do out.cells[i] = b.cells[i] end
  return out
end

-- Board.fromRows({"FFINLH", ...}) builds a board from letter rows (top row first). "." = empty.
function Board.fromRows(rows)
  local b = Board.new(#rows[1], #rows)
  for r = 1, #rows do
    for c = 1, #rows[r] do
      local ch = rows[r]:sub(c, c)
      b.cells[Board.idx(b, c, r)] = Board.FROM_LETTER[ch]
    end
  end
  return b
end

function Board.toRows(b)
  local out = {}
  for r = 1, b.rows do
    local line = {}
    for c = 1, b.cols do
      local t = b.cells[Board.idx(b, c, r)]
      line[c] = t and Board.LETTER[t] or "."
    end
    out[r] = table.concat(line)
  end
  return out
end

-- Compact string for SavedVariables: "FFINLH/..."
function Board.serialize(b) return table.concat(Board.toRows(b), "/") end
function Board.deserialize(s)
  local rows = {}
  for part in string.gmatch(s, "[^/]+") do rows[#rows + 1] = part end
  return Board.fromRows(rows)
end

-- True when i and j are distinct neighbours (8-way: diagonals allowed, as in P&D).
function Board.adjacent(b, i, j)
  if i == j then return false end
  local c1, r1 = Board.cr(b, i)
  local c2, r2 = Board.cr(b, j)
  return math.abs(c1 - c2) <= 1 and math.abs(r1 - r2) <= 1
end

function Board.swap(b, i, j)
  b.cells[i], b.cells[j] = b.cells[j], b.cells[i]
end

-- Applies a drag path (list of cell indices, path[1] = where the orb was picked up).
-- Each step swaps the held orb with the orb in the next cell. Returns the number of swaps.
-- Errors on a non-adjacent step: the UI must only produce valid paths.
function Board.applyPath(b, path)
  local swaps = 0
  for k = 2, #path do
    local a, z = path[k - 1], path[k]
    if a ~= z then
      assert(Board.adjacent(b, a, z), "path step is not adjacent")
      Board.swap(b, a, z)
      swaps = swaps + 1
    end
  end
  return swaps
end

-- Would placing `t` at (c, r) complete a run of three with the two cells to the left or above?
local function makesRun(b, c, r, t)
  local cells = b.cells
  if c >= 3 and cells[Board.idx(b, c - 1, r)] == t and cells[Board.idx(b, c - 2, r)] == t then return true end
  if r >= 3 and cells[Board.idx(b, c, r - 1)] == t and cells[Board.idx(b, c, r - 2)] == t then return true end
  return false
end

-- Fills every cell with no pre-existing matches. weights: {fire=1,...}; missing = DEFAULT_WEIGHTS.
function Board.fill(b, rng, weights)
  weights = weights or Board.DEFAULT_WEIGHTS
  for r = 1, b.rows do
    for c = 1, b.cols do
      local exclude = {}
      for _, t in ipairs(Board.ALL_TYPES) do
        if makesRun(b, c, r, t) then exclude[t] = true end
      end
      local t = rng:pickWeighted(Board.ALL_TYPES, weights, exclude)
        or rng:pickWeighted(Board.ALL_TYPES, weights)
      b.cells[Board.idx(b, c, r)] = t
    end
  end
  return b
end

-- Finds every combo on the board.
-- Rule (as in Puzzle & Dragons): a cell is "matched" when it is part of a horizontal or vertical
-- line of 3+ same-type orbs. Matched cells of the same type that touch orthogonally form ONE combo.
-- Returns combos in reading order of their first cell:
--   { type=, cells={sorted indices}, count=n, fullRow=bool, fullCol=bool, cross=bool, lines=k }
-- `unmatchable` (optional set of types) never match.
function Board.findCombos(b, unmatchable)
  local cols, rows, cells = b.cols, b.rows, b.cells
  local marked = {}
  local horizontalRuns, verticalRuns = {}, {}

  for r = 1, rows do
    local c = 1
    while c <= cols do
      local t = cells[Board.idx(b, c, r)]
      local e = c
      while e + 1 <= cols and t ~= nil and cells[Board.idx(b, e + 1, r)] == t do e = e + 1 end
      if t ~= nil and not (unmatchable and unmatchable[t]) and e - c + 1 >= 3 then
        local run = {}
        for k = c, e do
          local i = Board.idx(b, k, r)
          marked[i] = true
          run[#run + 1] = i
        end
        horizontalRuns[#horizontalRuns + 1] = run
      end
      c = e + 1
    end
  end
  for c = 1, cols do
    local r = 1
    while r <= rows do
      local t = cells[Board.idx(b, c, r)]
      local e = r
      while e + 1 <= rows and t ~= nil and cells[Board.idx(b, c, e + 1)] == t do e = e + 1 end
      if t ~= nil and not (unmatchable and unmatchable[t]) and e - r + 1 >= 3 then
        local run = {}
        for k = r, e do
          local i = Board.idx(b, c, k)
          marked[i] = true
          run[#run + 1] = i
        end
        verticalRuns[#verticalRuns + 1] = run
      end
      r = e + 1
    end
  end

  local comboOf = {}
  local combos = {}
  for i = 1, cols * rows do
    if marked[i] and not comboOf[i] then
      local t = cells[i]
      local combo = { type = t, cells = {} }
      combos[#combos + 1] = combo
      local stack = { i }
      comboOf[i] = combo
      while #stack > 0 do
        local cur = table.remove(stack)
        combo.cells[#combo.cells + 1] = cur
        local c, r = Board.cr(b, cur)
        local nbrs = { { c - 1, r }, { c + 1, r }, { c, r - 1 }, { c, r + 1 } }
        for _, n in ipairs(nbrs) do
          if Board.inBounds(b, n[1], n[2]) then
            local j = Board.idx(b, n[1], n[2])
            if marked[j] and not comboOf[j] and cells[j] == t then
              comboOf[j] = combo
              stack[#stack + 1] = j
            end
          end
        end
      end
      table.sort(combo.cells)
      combo.count = #combo.cells
    end
  end

  -- Shape facts used by skills (row enhance, cross, multi-line).
  for _, combo in ipairs(combos) do combo.lines = 0 end
  for _, run in ipairs(horizontalRuns) do
    local combo = comboOf[run[1]]
    combo.lines = combo.lines + 1
    if #run == cols then combo.fullRow = true end
  end
  for _, run in ipairs(verticalRuns) do
    local combo = comboOf[run[1]]
    combo.lines = combo.lines + 1
    if #run == rows then combo.fullCol = true end
  end
  for _, combo in ipairs(combos) do
    if combo.count == 5 then
      -- A plus shape: one centre cell with all four orthogonal neighbours in the combo.
      local inCombo = {}
      for _, i in ipairs(combo.cells) do inCombo[i] = true end
      for _, i in ipairs(combo.cells) do
        local c, r = Board.cr(b, i)
        if c > 1 and c < cols and r > 1 and r < rows
          and inCombo[i - 1] and inCombo[i + 1] and inCombo[i - cols] and inCombo[i + cols] then
          combo.cross = true
        end
      end
    end
  end
  return combos
end

function Board.clear(b, combos)
  for _, combo in ipairs(combos) do
    for _, i in ipairs(combo.cells) do b.cells[i] = nil end
  end
end

-- Drops orbs into empty cells below them. Returns falls: { {from=i, to=j, type=t}, ... }.
function Board.gravity(b)
  local falls = {}
  for c = 1, b.cols do
    local write = b.rows
    for r = b.rows, 1, -1 do
      local i = Board.idx(b, c, r)
      local t = b.cells[i]
      if t ~= nil then
        if r ~= write then
          local j = Board.idx(b, c, write)
          b.cells[j] = t
          b.cells[i] = nil
          falls[#falls + 1] = { from = i, to = j, type = t }
        end
        write = write - 1
      end
    end
  end
  return falls
end

-- Fills empty cells from the sky. Returns spawns: { {to=i, type=t, drop=d}, ... } where `drop` is
-- how many empty cells sat above-and-including this one in its column (the fall distance in cells).
function Board.refill(b, rng, weights)
  weights = weights or Board.DEFAULT_WEIGHTS
  local spawns = {}
  for c = 1, b.cols do
    local empty = 0
    for r = 1, b.rows do
      if b.cells[Board.idx(b, c, r)] == nil then empty = empty + 1 end
    end
    for r = 1, b.rows do
      local i = Board.idx(b, c, r)
      if b.cells[i] == nil then
        local t = rng:pickWeighted(Board.ALL_TYPES, weights)
        b.cells[i] = t
        spawns[#spawns + 1] = { to = i, type = t, drop = empty }
      end
    end
  end
  return spawns
end

-- Resolves the board after a move: match, clear, fall, refill, repeat until stable.
-- opts: { weights = skyfall weights, unmatchable = set, noSkyfall = bool, maxSteps = n }
-- Returns { steps = { {combos=, falls=, spawns=}, ... }, combos = all combos (each has .step) }.
function Board.resolve(b, rng, opts)
  opts = opts or {}
  local result = { steps = {}, combos = {} }
  local maxSteps = opts.maxSteps or 40
  for step = 1, maxSteps do
    local combos = Board.findCombos(b, opts.unmatchable)
    if #combos == 0 then break end
    for _, combo in ipairs(combos) do
      combo.step = step
      result.combos[#result.combos + 1] = combo
    end
    Board.clear(b, combos)
    local falls = Board.gravity(b)
    local spawns = {}
    if not opts.noSkyfall then spawns = Board.refill(b, rng, opts.weights) end
    result.steps[#result.steps + 1] = { combos = combos, falls = falls, spawns = spawns }
  end
  return result
end

-- Count of each type on the board (useful for skills and AI).
function Board.counts(b)
  local out = {}
  for i = 1, Board.size(b) do
    local t = b.cells[i]
    if t then out[t] = (out[t] or 0) + 1 end
  end
  return out
end

-- Converts every orb of type `from` (or any type when from == "*") to `to`. Returns changed indices.
function Board.convert(b, from, to)
  local changed = {}
  for i = 1, Board.size(b) do
    local t = b.cells[i]
    if t and t ~= to and (from == "*" or t == from) then
      b.cells[i] = to
      changed[#changed + 1] = i
    end
  end
  return changed
end

-- Converts up to n random orbs (not already `to`, optionally only of `fromSet`) into `to`.
function Board.convertRandom(b, rng, n, to, fromSet)
  local candidates = {}
  for i = 1, Board.size(b) do
    local t = b.cells[i]
    if t and t ~= to and (not fromSet or fromSet[t]) then candidates[#candidates + 1] = i end
  end
  rng:shuffle(candidates)
  local changed = {}
  for k = 1, math.min(n, #candidates) do
    b.cells[candidates[k]] = to
    changed[#changed + 1] = candidates[k]
  end
  table.sort(changed)
  return changed
end

-- Rerolls the whole board with no matches (P&D "board change"). Returns the new cells.
function Board.reroll(b, rng, weights)
  for i = 1, Board.size(b) do b.cells[i] = nil end
  return Board.fill(b, rng, weights)
end
