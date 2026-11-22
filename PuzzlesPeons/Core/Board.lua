local ADDON, ns = ...
-- The orb board: a cols x rows grid of orb type strings (nil = empty).
-- Cell index i = (r - 1) * cols + c, with r = 1 the TOP row and c = 1 the LEFT column.
-- Pure: no WoW API. Every change happens through functions here and returns what changed,
-- so the UI can animate exactly what the rules did.
--
-- Optional maps ride on the board. Both are nil on a board that never used them (and go back to
-- nil when emptied), so old saves and normal runs keep their exact shape:
--   b.fx[i]   = { kind = "flooded", turns = n }   a cell effect (Rising Water). It belongs to the CELL:
--               swaps, gravity and refill move orbs through it, and it never moves.
--   b.meta[i] = { fuse = n, dmg = d, src = actionKey, from = enemyKey }   per-orb state (Volatile Bombs).
--               It belongs to the ORB: every function here that moves an orb moves its meta, and every
--               function that changes an orb's type away from "bomb" drops it.
--   b.mods[i] = { plus = 1, lock = 1, ... }   per-orb modifiers (enhanced, locked, hidden and so on; the keys
--               are the mechanics' own, each a positive integer). Like meta it belongs to the ORB and moves with
--               it. A type change keeps modifiers except plus on non-enhanceable orbs; matching (clear),
--               a reroll or Board.setMod also removes keys.
--               Kept apart from meta so the bomb rules never see it. Serialized as ";o=".
--   b.tape[i], b.cloud[i], b.spin[i] = turns   more cell effects (tape, clouds, spinners), each a map cell -> moves left.
--               Like fx they belong to the CELL (orbs move through them; they never move) and are checked by
--               Board.CELL_KINDS. Serialized as ";t=", ";c=" and ";s=".

local Board = {}
ns.Board = Board

-- Canonical orb order (deterministic iteration and random picks).
Board.ORBS = { "fire", "frost", "nature", "holy", "shadow", "heal" }
Board.ALL_TYPES = { "fire", "frost", "nature", "holy", "shadow", "heal", "blight", "bomb", "poison" }
-- What fill and skyfall may draw. Bombs and Poison orbs never fall in. (This is the list every build before
-- bombs drew from, so a normal run's RNG stream is unchanged.)
Board.SKY_TYPES = { "fire", "frost", "nature", "holy", "shadow", "heal", "blight" }

-- One-letter codes for tests and compact saves.
Board.LETTER = { fire = "F", frost = "I", nature = "N", holy = "L", shadow = "D", heal = "H", blight = "B", bomb = "X", poison = "P" }
Board.FROM_LETTER = {}
for k, v in pairs(Board.LETTER) do Board.FROM_LETTER[v] = k end

Board.DEFAULT_WEIGHTS = { fire = 1, frost = 1, nature = 1, holy = 1, shadow = 1, heal = 1 }

local ENHANCEABLE = {}
for _, t in ipairs(Board.ORBS) do ENHANCEABLE[t] = true end
function Board.isEnhanceable(t) return ENHANCEABLE[t or ""] == true end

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

local function copyMap(m)
  if not m then return nil end
  local out
  for i, rec in pairs(m) do
    out = out or {}
    local c = {}
    for k, v in pairs(rec) do c[k] = v end
    out[i] = c
  end
  return out
end

-- Cell effects that are plain maps cell -> moves left: field name on the board -> serialized letter.
Board.CELL_KINDS = { tape = "t", cloud = "c", spin = "s" }
local CELL_KIND_ORDER = { "tape", "cloud", "spin" }
local CELL_FROM_LETTER = {}
for kind, letter in pairs(Board.CELL_KINDS) do CELL_FROM_LETTER[letter] = kind end

local function copyNumMap(m)
  if not m then return nil end
  local out
  for i, v in pairs(m) do
    out = out or {}
    out[i] = v
  end
  return out
end

function Board.copy(b)
  local out = Board.new(b.cols, b.rows)
  for i = 1, Board.size(b) do out.cells[i] = b.cells[i] end
  out.fx = copyMap(b.fx)
  out.meta = copyMap(b.meta)
  out.mods = copyMap(b.mods)
  for _, kind in ipairs(CELL_KIND_ORDER) do out[kind] = copyNumMap(b[kind]) end
  return out
end

-- Drops an empty fx / meta / mods / cell-effect map, so a board that no longer has any keeps its plain shape.
local function tidy(b)
  if b.fx and next(b.fx) == nil then b.fx = nil end
  if b.meta and next(b.meta) == nil then b.meta = nil end
  if b.mods and next(b.mods) == nil then b.mods = nil end
  for _, kind in ipairs(CELL_KIND_ORDER) do
    if b[kind] and next(b[kind]) == nil then b[kind] = nil end
  end
end

local function sortedKeys(m)
  local keys = {}
  for i in pairs(m or {}) do if type(i) == "number" then keys[#keys + 1] = i end end
  table.sort(keys)
  return keys
end

-- Sets cell i to type t. An orb that stops being a bomb loses its fuse.
function Board.setType(b, i, t)
  b.cells[i] = t
  if not Board.isEnhanceable(t) and b.mods and b.mods[i] then
    b.mods[i].plus = nil
    if next(b.mods[i]) == nil then b.mods[i] = nil end
    tidy(b)
  end
  local m = b.meta
  if m and m[i] and t ~= "bomb" then
    m[i] = nil
    tidy(b)
  end
end

-- Is cell i under water?
function Board.flooded(b, i)
  local e = b.fx and b.fx[i]
  return e ~= nil and e.kind == "flooded"
end

-- The bomb state of the orb on cell i (or nil).
function Board.metaAt(b, i)
  return b.meta and b.meta[i] or nil
end

-- The modifiers of the orb on cell i (a table, or nil when it has none).
function Board.modsAt(b, i)
  return b.mods and b.mods[i] or nil
end

-- One modifier of the orb on cell i (nil when absent).
function Board.mod(b, i, key)
  local m = b.mods and b.mods[i]
  return m and m[key] or nil
end

-- Sets (value = positive integer) or removes (value = nil) one modifier of the orb on cell i.
function Board.setMod(b, i, key, value)
  if key == "plus" and not Board.isEnhanceable(b.cells[i]) then value = nil end
  if value ~= nil then
    b.mods = b.mods or {}
    b.mods[i] = b.mods[i] or {}
    b.mods[i][key] = value
  elseif b.mods and b.mods[i] then
    b.mods[i][key] = nil
    if next(b.mods[i]) == nil then b.mods[i] = nil end
    tidy(b)
  end
end

------------------------------------------------------------------------ Locked orbs (orb modifier "lock")

-- A locked orb cannot be picked up and cannot be entered by the held orb (the drag stops at it, like the
-- board edge). It still matches when other orbs or gravity line it up, and matching it removes the lock
-- (Board.clear drops every modifier of a cleared orb). The lock stays until then or until Board.unlockAll.
-- The value is always 1: there is no timer. A type change keeps the lock (the orb stays locked).
Board.LOCK = "lock"
-- At most this many orbs are locked at once on a 6 x 5 board (40% of it); Board.lockMax(b) scales that share to the board's own
-- size (17 on 7 x 6). Any free cells beyond a king-move independent set (at most half a row and half a column of cells) hold two that
-- touch each other (8 ways), so a legal swap always exists. Locking stops at the cap.
Board.LOCK_MAX = 12

function Board.lockMax(b)
  return math.floor(Board.size(b) * Board.LOCK_MAX / 30 + 0.5)
end

-- Is the orb on cell i locked? (An out-of-range or empty cell is not.)
function Board.isLocked(b, i)
  return b.mods ~= nil and b.mods[i] ~= nil and b.cells[i] ~= nil and b.mods[i].lock ~= nil
end

function Board.lockedCount(b)
  local n = 0
  for i in pairs(b.mods or {}) do
    if type(i) == "number" and Board.isLocked(b, i) then n = n + 1 end
  end
  return n
end

-- Locks the given cells (skipping empty ones, locked ones, and anything past Board.LOCK_MAX, lowest index
-- first). Returns the cells newly locked, sorted.
function Board.lock(b, cells)
  local list = {}
  for _, i in ipairs(cells or {}) do list[#list + 1] = i end
  table.sort(list)
  local room = Board.lockMax(b) - Board.lockedCount(b)
  local out = {}
  for _, i in ipairs(list) do
    if room <= 0 then break end
    if b.cells[i] ~= nil and not Board.isLocked(b, i) then
      Board.setMod(b, i, "lock", 1)
      -- With tape on the board a lock could leave no legal swap: stop before that one.
      if b.tape and not Board.hasLegalSwap(b) then
        Board.setMod(b, i, "lock", nil)
        break
      end
      out[#out + 1] = i
      room = room - 1
    end
  end
  return out
end

-- Locks up to n random orbs that are not locked yet. Draws like Board.convertRandom (one shuffle of the
-- candidates), so the draw count depends only on the board. Returns the cells locked, sorted.
function Board.lockRandom(b, rng, n)
  local candidates = {}
  for i = 1, Board.size(b) do
    if b.cells[i] ~= nil and not Board.isLocked(b, i) then candidates[#candidates + 1] = i end
  end
  rng:shuffle(candidates)
  local pick = {}
  for k = 1, math.min(math.max(0, math.floor(tonumber(n) or 0)), #candidates) do pick[#pick + 1] = candidates[k] end
  return Board.lock(b, pick)
end

-- Locks every orb of type `t` (no RNG), up to the cap. Returns the cells locked, sorted.
function Board.lockType(b, t)
  local pick = {}
  for i = 1, Board.size(b) do
    if b.cells[i] == t then pick[#pick + 1] = i end
  end
  return Board.lock(b, pick)
end

-- Removes every lock. Returns the cells that were unlocked, sorted. No RNG.
function Board.unlockAll(b)
  local out = {}
  for _, i in ipairs(sortedKeys(b.mods)) do
    if b.mods[i].lock ~= nil then out[#out + 1] = i end
  end
  for _, i in ipairs(out) do Board.setMod(b, i, "lock", nil) end
  return out
end

------------------------------------------------------------------------ Dimmed orbs (orb modifier "unmatchable")

-- A dimmed orb cannot be part of a match for N turns: Board.findCombos leaves it out, so it breaks a line exactly like
-- an orb on a flooded cell. It still moves, swaps and falls, and still keeps its other modifiers. The value is the turns
-- left (Board.tickMods counts it down, one per move, and removes it at 0); a clear or a reroll drops it with the orb.
Board.DIM = "unmatchable"

-- Does the orb on cell i sit out of every line (dimmed)?
function Board.isDim(b, i)
  return b.mods ~= nil and b.mods[i] ~= nil and b.cells[i] ~= nil and b.mods[i][Board.DIM] ~= nil
end

-- Is cell i unable to take part in a line: under water or holding a dimmed orb?
function Board.inert(b, i)
  return Board.flooded(b, i) or Board.isDim(b, i)
end

-- Sets modifier `key` = turns on up to n random orbs that do not have it yet (any orb type, locked or not). Draws like
-- Board.convertRandom: one shuffle of the candidates. Returns the cells, sorted.
function Board.markRandom(b, rng, key, n, turns)
  local candidates = {}
  for i = 1, Board.size(b) do
    if b.cells[i] ~= nil and Board.mod(b, i, key) == nil then candidates[#candidates + 1] = i end
  end
  rng:shuffle(candidates)
  turns = math.max(1, math.floor(tonumber(turns) or 1))
  local out = {}
  for k = 1, math.min(math.max(0, math.floor(tonumber(n) or 0)), #candidates) do
    Board.setMod(b, candidates[k], key, turns)
    out[#out + 1] = candidates[k]
  end
  table.sort(out)
  return out
end

-- Hidden orbs (orb modifier "hidden", value = moves left): the model knows the orb's type, only the board view covers it.
-- Nothing in the rules changes: a hidden orb moves, swaps, falls and matches like any other, and a match (or a reroll) takes the
-- modifier with the orb. Board.tickMods counts it down once per move and the cover comes off at 0.
Board.HIDE = "hidden"

function Board.isHidden(b, i)
  return b.mods ~= nil and b.mods[i] ~= nil and b.cells[i] ~= nil and b.mods[i][Board.HIDE] ~= nil
end

-- Covers up to n random orbs for `turns` moves. One shuffle, like Board.dimRandom. Returns the cells, sorted.
function Board.hideRandom(b, rng, n, turns)
  return Board.markRandom(b, rng, Board.HIDE, n, turns)
end

-- Dims up to n random orbs for `turns` moves (see above). Returns the cells, sorted.
function Board.dimRandom(b, rng, n, turns)
  return Board.markRandom(b, rng, Board.DIM, n, turns)
end

-- One turn passes for every orb carrying modifier `key` (a turn count). Returns left = { {cell, turns}, ... } (still
-- counting, sorted) and gone = { cells } (those that reached 0 and lost it), or nil, nil when no orb has the key (so a
-- board without it adds nothing to the event log).
function Board.tickMods(b, key)
  if not b.mods then return nil, nil end
  local left, gone, any = {}, {}, false
  for _, i in ipairs(sortedKeys(b.mods)) do
    local v = b.mods[i][key]
    if v ~= nil then
      any = true
      v = v - 1
      if v <= 0 then
        Board.setMod(b, i, key, nil)
        gone[#gone + 1] = i
      else
        b.mods[i][key] = v
        left[#left + 1] = { cell = i, turns = v }
      end
    end
  end
  if not any then return nil, nil end
  return left, gone
end

------------------------------------------------------------------------ Cell effects: tape, clouds, spinners

-- Turns left of cell effect `kind` on cell i (nil when none).
function Board.cellTurns(b, kind, i)
  return b[kind] and b[kind][i] or nil
end

-- Puts effect `kind` on `cells` for `turns` moves (a cell that has it keeps the longer count). Returns the cells, sorted.
function Board.setCells(b, kind, cells, turns)
  turns = math.max(1, math.floor(tonumber(turns) or 1))
  local out = {}
  for _, i in ipairs(cells or {}) do
    b[kind] = b[kind] or {}
    if turns > (b[kind][i] or 0) then b[kind][i] = turns end
    out[#out + 1] = i
  end
  table.sort(out)
  return out
end

-- One move passes for effect `kind`. Returns left = { {cell, turns} } (sorted) and gone = { cells } (those that reached 0), or
-- nil, nil when the board has none of it (so a board without it adds nothing to the event log).
function Board.tickCells(b, kind)
  local m = b[kind]
  if not m or next(m) == nil then return nil, nil end
  local left, gone = {}, {}
  for _, i in ipairs(sortedKeys(m)) do
    local v = (tonumber(m[i]) or 1) - 1
    if v <= 0 then
      m[i] = nil
      gone[#gone + 1] = i
    else
      m[i] = v
      left[#left + 1] = { cell = i, turns = v }
    end
  end
  tidy(b)
  return left, gone
end

-- Is the cell taped? A taped column or row is a wall like a locked orb: nothing there can be picked up or entered by the
-- held orb, but its orbs still match and fall.
function Board.isTaped(b, i)
  return b.tape ~= nil and b.tape[i] ~= nil
end

-- Can the held orb neither start on nor enter cell i? (a locked orb or a taped cell)
function Board.isWall(b, i)
  return Board.isTaped(b, i) or Board.isLocked(b, i)
end

-- Can a move start on cell i? It needs an orb that is not a wall and at least one neighbour that is a free orb too (else the
-- held orb could not swap with anything). Used for a forced start, which must never leave the player without a legal move.
function Board.canStartFrom(b, i)
  if b.cells[i] == nil or Board.isWall(b, i) then return false end
  local c, r = Board.cr(b, i)
  for dc = -1, 1 do
    for dr = -1, 1 do
      if (dc ~= 0 or dr ~= 0) and Board.inBounds(b, c + dc, r + dr) then
        local j = Board.idx(b, c + dc, r + dr)
        if b.cells[j] ~= nil and not Board.isWall(b, j) then return true end
      end
    end
  end
  return false
end

-- True when two neighbouring cells are both free of walls, so some swap exists.
function Board.hasLegalSwap(b)
  for i = 1, Board.size(b) do
    if b.cells[i] ~= nil and not Board.isWall(b, i) then
      local c, r = Board.cr(b, i)
      for dc = -1, 1 do
        for dr = -1, 1 do
          if (dc ~= 0 or dr ~= 0) and Board.inBounds(b, c + dc, r + dr) then
            local j = Board.idx(b, c + dc, r + dr)
            if b.cells[j] ~= nil and not Board.isWall(b, j) then return true end
          end
        end
      end
    end
  end
  return false
end

-- Clouds (a cell effect, b.cloud[cell] = moves left): an enemy covers a w x h rectangle of the board. Presentation only: the
-- rules do not change, so covered orbs still move, swap, fall and match. The board view draws a cloud over the cell and the player
-- cannot read the orbs under it (the core still can). The rectangle is placed with two draws (column, then row of its top-left
-- cell); one that does not fit the board is cut down to the board. Returns the cells (sorted) and the rectangle { c, r, w, h }.
function Board.cloudRect(b, rng, w, h, turns)
  w = math.max(1, math.min(b.cols, math.floor(tonumber(w) or 1)))
  h = math.max(1, math.min(b.rows, math.floor(tonumber(h) or 1)))
  local c0 = rng:int(1, b.cols - w + 1)
  local r0 = rng:int(1, b.rows - h + 1)
  local cells = {}
  for r = r0, r0 + h - 1 do
    for c = c0, c0 + w - 1 do cells[#cells + 1] = Board.idx(b, c, r) end
  end
  return Board.setCells(b, "cloud", cells, turns), { c = c0, r = r0, w = w, h = h }
end

-- Is the cell under a cloud?
function Board.isCloudy(b, i)
  return b.cloud ~= nil and b.cloud[i] ~= nil
end

-- Tape: `n` random lines (columns when axis is "col", rows when "row") are taped for `turns` moves. At most 2 lines at once,
-- fewer if a legal swap would be lost (with locks on the board). Draws one shuffle of the line numbers, whatever happens
-- after. Returns the taped cells (sorted) and the lines taped (sorted).
function Board.tapeLines(b, rng, axis, n, turns)
  local count = axis == "row" and b.rows or b.cols
  local lines = {}
  for k = 1, count do lines[k] = k end
  rng:shuffle(lines)
  n = math.min(math.max(0, math.floor(tonumber(n) or 0)), 2, count)
  local chosen = {}
  for k = 1, n do chosen[k] = lines[k] end
  while #chosen > 0 do
    local probe = Board.copy(b)
    local cells = {}
    for _, line in ipairs(chosen) do
      for _, i in ipairs(Board.lineCells(b, axis == "row" and "row" or "col", line)) do cells[#cells + 1] = i end
    end
    Board.setCells(probe, "tape", cells, turns)
    if Board.hasLegalSwap(probe) then
      table.sort(chosen)
      return Board.setCells(b, "tape", cells, turns), chosen
    end
    chosen[#chosen] = nil
  end
  return {}, {}
end

------------------------------------------------------------------------ Enhanced orbs (orb modifier "plus")

-- An enhanced orb (P&D's plus orb) adds Combat.PLUS_PCT to its combo's damage (or heal), once per enhanced orb in
-- the combo. Board.findCombos counts them into combo.plus. The value is always 1. Like every modifier it rides on
-- its orb through swaps and falls, survives a type change, and goes when the orb is matched or the board is
-- rerolled. Only orb types in Board.ORBS (the five attributes and Heal) can be enhanced.
Board.PLUS = "plus"

-- Is the orb on cell i enhanced? (An empty cell is not.)
function Board.isEnhanced(b, i)
  return b.mods ~= nil and b.mods[i] ~= nil and Board.isEnhanceable(b.cells[i]) and b.mods[i].plus ~= nil
end

-- Enhances the given cells (skipping empty cells, cells already enhanced and orbs that cannot be enhanced).
-- Returns the cells newly enhanced, sorted. No RNG.
function Board.enhance(b, cells)
  local list = {}
  for _, i in ipairs(cells or {}) do list[#list + 1] = i end
  table.sort(list)
  local out = {}
  for _, i in ipairs(list) do
    if ENHANCEABLE[b.cells[i] or ""] and not Board.isEnhanced(b, i) then
      Board.setMod(b, i, "plus", 1)
      out[#out + 1] = i
    end
  end
  return out
end

-- Enhances every orb whose type is in `types` (a type or a list of types). No RNG. Returns the cells, sorted.
function Board.enhanceType(b, types)
  local set = {}
  if type(types) == "table" then
    for _, t in ipairs(types) do set[t] = true end
  elseif types ~= nil then
    set[types] = true
  end
  local pick = {}
  for i = 1, Board.size(b) do
    if set[b.cells[i] or ""] then pick[#pick + 1] = i end
  end
  return Board.enhance(b, pick)
end

-- Enhances up to n random orbs that can be enhanced and are not yet. One shuffle of the candidates (like
-- Board.convertRandom), so the draw count depends only on the board. Returns the cells enhanced, sorted.
function Board.enhanceRandom(b, rng, n)
  local candidates = {}
  for i = 1, Board.size(b) do
    if ENHANCEABLE[b.cells[i] or ""] and not Board.isEnhanced(b, i) then candidates[#candidates + 1] = i end
  end
  rng:shuffle(candidates)
  local pick = {}
  for k = 1, math.min(math.max(0, math.floor(tonumber(n) or 0)), #candidates) do pick[#pick + 1] = candidates[k] end
  return Board.enhance(b, pick)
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

local function int(v) return string.format("%d", math.floor(tonumber(v) or 0)) end

-- Compact string for event logs and tests: "FFINLH/..." (rows, top first). A board with cell effects
-- or orb state adds sections after the rows: ";w=<cell>:<turns>,..." (flooded cells) and
-- ";m=<cell>:<fuse>:<dmg>:<src>:<from>,..." (bombs; src and from may be empty) and
-- ";o=<cell>:<key>=<n>:<key>=<n>,..." (orb modifiers, keys sorted). A plain board's string
-- is exactly what builds before these mechanics wrote, and those strings still read.
function Board.serialize(b)
  local s = table.concat(Board.toRows(b), "/")
  if b.fx and next(b.fx) then
    local parts = {}
    for _, i in ipairs(sortedKeys(b.fx)) do
      local e = b.fx[i]
      if e.kind == "flooded" then parts[#parts + 1] = int(i) .. ":" .. int(e.turns) end
    end
    if #parts > 0 then s = s .. ";w=" .. table.concat(parts, ",") end
  end
  if b.meta and next(b.meta) then
    local parts = {}
    for _, i in ipairs(sortedKeys(b.meta)) do
      local m = b.meta[i]
      parts[#parts + 1] = int(i) .. ":" .. int(m.fuse) .. ":" .. int(m.dmg) .. ":" .. tostring(m.src or "")
        .. ":" .. tostring(m.from or "")
    end
    s = s .. ";m=" .. table.concat(parts, ",")
  end
  if b.mods and next(b.mods) then
    local parts = {}
    for _, i in ipairs(sortedKeys(b.mods)) do
      local keys = {}
      for k in pairs(b.mods[i]) do keys[#keys + 1] = k end
      table.sort(keys)
      local item = int(i)
      for _, k in ipairs(keys) do item = item .. ":" .. k .. "=" .. int(b.mods[i][k]) end
      if #keys > 0 then parts[#parts + 1] = item end
    end
    if #parts > 0 then s = s .. ";o=" .. table.concat(parts, ",") end
  end
  for _, kind in ipairs(CELL_KIND_ORDER) do
    if b[kind] and next(b[kind]) then
      local parts = {}
      for _, i in ipairs(sortedKeys(b[kind])) do parts[#parts + 1] = int(i) .. ":" .. int(b[kind][i]) end
      s = s .. ";" .. Board.CELL_KINDS[kind] .. "=" .. table.concat(parts, ",")
    end
  end
  return s
end

function Board.deserialize(s)
  local head = s:match("^[^;]*")
  local rows = {}
  for part in string.gmatch(head, "[^/]+") do rows[#rows + 1] = part end
  local b = Board.fromRows(rows)
  for sec in string.gmatch(s:sub(#head + 1), ";([^;]+)") do
    local key, body = sec:match("^(%a)=(.*)$")
    if key == "w" then
      for i, t in string.gmatch(body, "(%d+):(%d+)") do
        b.fx = b.fx or {}
        b.fx[tonumber(i)] = { kind = "flooded", turns = tonumber(t) }
      end
    elseif key == "m" then
      for item in string.gmatch(body, "[^,]+") do
        local i, fuse, dmg, src, from = item:match("^(%d+):(%d+):(%d+):([%w_]*):([%w_]*)$")
        if i then
          b.meta = b.meta or {}
          b.meta[tonumber(i)] = { fuse = tonumber(fuse), dmg = tonumber(dmg),
            src = src ~= "" and src or nil, from = from ~= "" and from or nil }
        end
      end
    elseif key and CELL_FROM_LETTER[key] then
      local kind = CELL_FROM_LETTER[key]
      for i, t in string.gmatch(body, "(%d+):(%d+)") do
        b[kind] = b[kind] or {}
        b[kind][tonumber(i)] = tonumber(t)
      end
    elseif key == "o" then
      for item in string.gmatch(body, "[^,]+") do
        local i = item:match("^(%d+)")
        if i then
          for k, v in string.gmatch(item, ":(%a+)=(%d+)") do
            Board.setMod(b, tonumber(i), k, tonumber(v))
          end
        end
      end
    end
  end
  return b
end

-- True when i and j are distinct neighbours (8-way: diagonals allowed, as in P&D).
function Board.adjacent(b, i, j)
  if i == j then return false end
  local c1, r1 = Board.cr(b, i)
  local c2, r2 = Board.cr(b, j)
  return math.abs(c1 - c2) <= 1 and math.abs(r1 - r2) <= 1
end

-- Swaps two cells' orbs (and the orbs' meta). Cell effects stay where they are.
function Board.swap(b, i, j)
  b.cells[i], b.cells[j] = b.cells[j], b.cells[i]
  local m = b.meta
  if m then m[i], m[j] = m[j], m[i] end
  local o = b.mods
  if o then o[i], o[j] = o[j], o[i] end
end

-- Spinners (a cell effect, b.spin[cell] = moves left): the orb on a spinner cell advances one type along Board.SPIN_ORDER
-- after EVERY swap of a move, so its final type depends only on the board and the path (never on time): the same move on the
-- same saved board always gives the same result, and a /reload replays it. The cycle is the five attributes and Heal, in
-- Board.ORBS order: Fire, Frost, Nature, Holy, Shadow, Heal, then Fire again. Blight, bombs and Poison are not in the cycle and
-- stay as they are. The orb keeps its modifiers and its place; only its type changes (Board.setType).
Board.SPIN_ORDER = Board.ORBS
local SPIN_NEXT = {}
for k, t in ipairs(Board.SPIN_ORDER) do SPIN_NEXT[t] = Board.SPIN_ORDER[k % #Board.SPIN_ORDER + 1] end

-- The type after one spin (nil for an orb type that does not spin).
function Board.spinNext(t)
  return SPIN_NEXT[t]
end

-- Advances every orb that sits on a spinner one type. Returns the changed cells (sorted, each once). No RNG.
function Board.spin(b)
  local changed = {}
  if not b.spin then return changed end
  for _, i in ipairs(sortedKeys(b.spin)) do
    local nxt = SPIN_NEXT[b.cells[i]]
    if nxt then
      Board.setType(b, i, nxt)
      changed[#changed + 1] = i
    end
  end
  return changed
end

-- Applies a drag path (list of cell indices, path[1] = where the orb was picked up).
-- Each step swaps the held orb with the orb in the next cell, and then every spinner turns its orb one type (Board.spin).
-- Returns the number of swaps. Errors on a non-adjacent step: the UI must only produce valid paths.
function Board.applyPath(b, path)
  local swaps = 0
  for k = 2, #path do
    local a, z = path[k - 1], path[k]
    if a ~= z then
      assert(Board.adjacent(b, a, z), "path step is not adjacent")
      Board.swap(b, a, z)
      swaps = swaps + 1
      if b.spin then Board.spin(b) end
    end
  end
  return swaps
end

-- Puts spinners on up to n random cells that have an orb and no spinner yet, for `turns` moves. One shuffle of the candidates
-- (like convertRandom). Returns the cells, sorted.
function Board.spinRandom(b, rng, n, turns)
  local candidates = {}
  for i = 1, Board.size(b) do
    if b.cells[i] ~= nil and not (b.spin and b.spin[i]) then candidates[#candidates + 1] = i end
  end
  rng:shuffle(candidates)
  local pick = {}
  for k = 1, math.min(math.max(0, math.floor(tonumber(n) or 0)), #candidates) do pick[k] = candidates[k] end
  return Board.setCells(b, "spin", pick, turns)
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
      for _, t in ipairs(Board.SKY_TYPES) do
        if makesRun(b, c, r, t) then exclude[t] = true end
      end
      local t = rng:pickWeighted(Board.SKY_TYPES, weights, exclude)
        or rng:pickWeighted(Board.SKY_TYPES, weights)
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
-- Rising Water: an orb on a flooded cell never counts. The cell breaks a line like an empty one, so
-- "FFF~F" (~ = flooded) is a 3-match of the first three, and a line needs 3 dry orbs in a row.
-- Dimmed orbs (the "unmatchable" modifier) are the same: a dimmed orb never counts and breaks a line.
function Board.findCombos(b, unmatchable)
  local cols, rows, cells = b.cols, b.rows, b.cells
  if (b.fx and next(b.fx)) or (b.mods and next(b.mods)) then
    local dry = {}
    for i = 1, cols * rows do
      if not Board.inert(b, i) then dry[i] = cells[i] end
    end
    cells = dry
  end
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
      -- Enhanced orbs: combo.plus = how many of its orbs are enhanced (set only when there is at least one, so a
      -- board without them gives exactly the combos it always did).
      if b.mods then
        local plus = 0
        for _, ci in ipairs(combo.cells) do
          local o = b.mods[ci]
          if o and o.plus then plus = plus + 1 end
        end
        if plus > 0 then combo.plus = plus end
      end
    end
  end

  -- Shape facts used by skills (row enhance, cross, L, 3x3, multi-line).
  local hRuns, vRuns = {}, {}
  for _, combo in ipairs(combos) do combo.lines = 0; hRuns[combo] = {}; vRuns[combo] = {} end
  for _, run in ipairs(horizontalRuns) do
    local combo = comboOf[run[1]]
    combo.lines = combo.lines + 1
    hRuns[combo][#hRuns[combo] + 1] = run
    if #run == cols then combo.fullRow = true; combo.fullRows = (combo.fullRows or 0) + 1 end
  end
  for _, run in ipairs(verticalRuns) do
    local combo = comboOf[run[1]]
    combo.lines = combo.lines + 1
    vRuns[combo][#vRuns[combo] + 1] = run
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
      -- An L: exactly one horizontal and one vertical line of 3 that share an end cell (a corner).
      local h, v = hRuns[combo], vRuns[combo]
      if not combo.cross and #h == 1 and #v == 1 and #h[1] == 3 and #v[1] == 3 then
        local hEnds = { [h[1][1]] = true, [h[1][3]] = true }
        if hEnds[v[1][1]] or hEnds[v[1][3]] then combo.L = true end
      end
    elseif combo.count == 9 then
      -- A 3x3 box: nine cells spanning exactly three columns and three rows.
      local c0, c1, r0, r1 = cols, 1, rows, 1
      for _, i in ipairs(combo.cells) do
        local c, r = Board.cr(b, i)
        if c < c0 then c0 = c end
        if c > c1 then c1 = c end
        if r < r0 then r0 = r end
        if r > r1 then r1 = r end
      end
      if c1 - c0 == 2 and r1 - r0 == 2 then combo.box = true end
    end
    combo.shape = Board.shapeOf(combo)
  end
  return combos
end

-- One word for a combo's most notable shape, for the log and the presentation: "box" (3x3), "cross",
-- "L", "row" (a full row), "four" (exactly 4 orbs), or nil. Shapes pay nothing by themselves: awakenings
-- and leader skills read them.
function Board.shapeOf(combo)
  if combo.box then return "box" end
  if combo.cross then return "cross" end
  if combo.L then return "L" end
  if combo.fullRow then return "row" end
  if combo.count == 4 then return "four" end
  return nil
end

-- Clears matched cells. A matched bomb is defused: its orb and its fuse go together.
function Board.clear(b, combos)
  local m, o = b.meta, b.mods
  for _, combo in ipairs(combos) do
    for _, i in ipairs(combo.cells) do
      b.cells[i] = nil
      if m then m[i] = nil end
      if o then o[i] = nil end
    end
  end
  tidy(b)
end

-- Drops orbs into empty cells below them. Returns falls: { {from=i, to=j, type=t}, ... }.
-- A falling orb takes its meta along; cell effects stay put (orbs fall into and through water).
function Board.gravity(b)
  local falls = {}
  local m, o = b.meta, b.mods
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
          if m then m[j], m[i] = m[i], nil end
          if o then o[j], o[i] = o[i], nil end
          falls[#falls + 1] = { from = i, to = j, type = t }
        end
        write = write - 1
      end
    end
  end
  return falls
end

-- The orb a cell shows for line-finding: nil off the board, on an empty cell, on a flooded one or on a dimmed orb
-- (neither counts, exactly like Board.findCombos).
local function lineType(b, c, r)
  if not Board.inBounds(b, c, r) then return nil end
  local i = Board.idx(b, c, r)
  if Board.inert(b, i) then return nil end
  return b.cells[i]
end

-- Would an orb of type t on cell i make a line of 3+ with the cells around it as they are now? Empty and
-- flooded cells break a line. Looks in all four directions, so it is right for a cell filled in any order.
function Board.wouldMatch(b, i, t)
  if Board.inert(b, i) then return false end
  local c, r = Board.cr(b, i)
  local function run(dc, dr)
    local n = 0
    while lineType(b, c + dc * (n + 1), r + dr * (n + 1)) == t do n = n + 1 end
    return n
  end
  return run(-1, 0) + run(1, 0) >= 2 or run(0, -1) + run(0, 1) >= 2
end

-- The sky types that would make a line on cell i right now, as an exclude set for pickWeighted (nil when none).
-- At most two types are blocked per direction, so a sky type is always left.
function Board.matchTypes(b, i)
  local out
  for _, t in ipairs(Board.SKY_TYPES) do
    if Board.wouldMatch(b, i, t) then
      out = out or {}
      out[t] = true
    end
  end
  return out
end

-- Fills empty cells from the sky. Returns spawns: { {to=i, type=t, drop=d, plus=1?}, ... } where `drop` is
-- how many empty cells sat above-and-including this one in its column (the fall distance in cells).
-- Draws from Board.SKY_TYPES only: a bomb never falls in, whatever the weights say.
-- plusChance (optional, Enhanced orbs): { [type] = chance in 0..1 } that a falling orb of that type arrives enhanced.
-- Draw order per cell: the type draw first, then ONE rng:chance draw only when plusChance[type] > 0. A nil table, an
-- empty one or a zero chance draws nothing extra, so the RNG stream is exactly the one without it.
function Board.refill(b, rng, weights, avoidMatches, plusChance)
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
        local t
        if avoidMatches then
          -- No Skyfall: the same single draw, with the types that would make a line left out.
          t = rng:pickWeighted(Board.SKY_TYPES, weights, Board.matchTypes(b, i))
            or rng:pickWeighted(Board.SKY_TYPES, weights)
        else
          t = rng:pickWeighted(Board.SKY_TYPES, weights)
        end
        b.cells[i] = t
        local sp = { to = i, type = t, drop = empty }
        local p = plusChance and tonumber(plusChance[t])
        if p and p > 0 and ENHANCEABLE[t] and rng:chance(p) then
          Board.setMod(b, i, "plus", 1)
          sp.plus = 1
        end
        spawns[#spawns + 1] = sp
      end
    end
  end
  return spawns
end

-- Resolves the board after a move: match, clear, fall, refill, repeat until stable.
-- opts: { weights = skyfall weights, unmatchable = set, noSkyfall = bool, avoidMatches = bool, maxSteps = n,
--         plusChance = { [type] = chance } (enhanced skyfall, see Board.refill) }
-- avoidMatches (the active skill "noSkyfall"): a refilled orb never joins a line of 3 with the orbs around it,
-- so skyfall alone starts no cascade (orbs that merely fall into line still do).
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
    if not opts.noSkyfall then spawns = Board.refill(b, rng, opts.weights, opts.avoidMatches, opts.plusChance) end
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
-- A bomb converted to anything else is defused (its fuse goes).
function Board.convert(b, from, to)
  local changed = {}
  for i = 1, Board.size(b) do
    local t = b.cells[i]
    if t and t ~= to and (from == "*" or t == from) then
      Board.setType(b, i, to)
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
    Board.setType(b, candidates[k], to)
    changed[#changed + 1] = candidates[k]
  end
  table.sort(changed)
  return changed
end

-- Rerolls the whole board with no matches (P&D "board change"). Returns the new cells.
-- Bombs are replaced like every other orb (their fuses go); the water stays on its cells.
function Board.reroll(b, rng, weights)
  for i = 1, Board.size(b) do b.cells[i] = nil end
  b.meta = nil
  b.mods = nil
  return Board.fill(b, rng, weights)
end

-- Board change (the active skill "boardChange"): every orb becomes one of `types` (equal weights), filled in
-- reading order. Unless opts.matches is true the new board has no ready match: each cell leaves out the types
-- that would finish a line with the cells before it, and a whole-board retry (up to 8) catches the rare dead
-- end. If every retry fails, a fixed diagonal pattern is used. One type cannot avoid matches: the board
-- becomes that type. Orbs change through Board.setType, so a bomb loses its fuse and modifiers stay on their
-- cells; water stays where it is. Returns the changed cells (sorted). Draws from rng for the random fill only.
function Board.changeAll(b, rng, types, opts)
  opts = opts or {}
  local list, seen = {}, {}
  for _, t in ipairs(types or {}) do
    if not seen[t] then
      seen[t] = true
      list[#list + 1] = t
    end
  end
  if #list == 0 then return {} end
  local n = Board.size(b)
  local weights = {}
  for _, t in ipairs(list) do weights[t] = 1 end
  local avoid = #list >= 2 and not opts.matches

  local function randomFill()
    local cells = {}
    local probe = { cols = b.cols, rows = b.rows, cells = cells }
    for r = 1, b.rows do
      for c = 1, b.cols do
        local exclude
        if avoid then
          exclude = {}
          for _, t in ipairs(list) do
            if makesRun(probe, c, r, t) then exclude[t] = true end
          end
        end
        cells[Board.idx(b, c, r)] = rng:pickWeighted(list, weights, exclude) or rng:pickWeighted(list, weights)
      end
    end
    return cells
  end

  local cells
  for _ = 1, avoid and 8 or 1 do
    cells = randomFill()
    if not avoid or #Board.findCombos({ cols = b.cols, rows = b.rows, cells = cells }) == 0 then break end
    cells = nil
  end
  if not cells then
    -- Diagonal stripes never make a line of 3 with two or more types.
    cells = {}
    for r = 1, b.rows do
      for c = 1, b.cols do cells[Board.idx(b, c, r)] = list[((c + r) % #list) + 1] end
    end
  end

  local changed = {}
  for i = 1, n do
    if b.cells[i] ~= cells[i] then
      Board.setType(b, i, cells[i])
      changed[#changed + 1] = i
    end
  end
  return changed
end

-- The cells of a row (`index`: 1 = top, -1 = bottom, -2 = the one above it) or a column (1 = left, -1 = right),
-- clamped to the board, in reading order.
function Board.lineCells(b, kind, index)
  local count = kind == "col" and b.cols or b.rows
  local k = math.floor(tonumber(index) or 1)
  if k < 0 then k = count + 1 + k end
  k = math.max(1, math.min(count, k))
  local out = {}
  if kind == "col" then
    for r = 1, b.rows do out[#out + 1] = Board.idx(b, k, r) end
  else
    for c = 1, b.cols do out[#out + 1] = Board.idx(b, c, k) end
  end
  return out
end

-- Makes a whole row or column one orb type (the active skills "makeRow" / "makeCol"). Returns the changed
-- cells (those that were not `to` already, sorted) and the whole line. No RNG. The line is a ready match: it
-- clears on the player's next move like any other.
function Board.makeLine(b, kind, index, to)
  local line = Board.lineCells(b, kind, index)
  local changed = {}
  for _, i in ipairs(line) do
    if b.cells[i] ~= to then
      Board.setType(b, i, to)
      changed[#changed + 1] = i
    end
  end
  table.sort(changed)
  return changed, line
end

------------------------------------------------------------------------ Poison orbs (an orb type)

-- At most this many Poison orbs sit on the board at once; casts stop at the cap (so the board never turns into
-- one big hazard). They never fall from the sky (SKY_TYPES): only an enemy action makes them.
Board.POISON_MAX = 8

-- The cap for this board: the same share of the cells (8 of 30 on 6 x 5, 11 of 42 on 7 x 6).
function Board.poisonMax(b)
  return math.floor(Board.size(b) * Board.POISON_MAX / 30 + 0.5)
end

-- Turns up to n random orbs that are not Poison into Poison, keeping the board under Board.POISON_MAX. Draws from
-- rng exactly like Board.convertRandom, and draws nothing when the board is already at the cap. Returns the
-- changed cells (sorted). A converted bomb loses its fuse; a lock stays on its orb.
function Board.placePoison(b, rng, n)
  local have = Board.counts(b).poison or 0
  n = math.min(math.max(0, math.floor(tonumber(n) or 0)), Board.poisonMax(b) - have)
  if n <= 0 then return {} end
  return Board.convertRandom(b, rng, n, "poison")
end

------------------------------------------------------------------------ Rising Water (cell effects)

-- The cells of the bottom n rows, sorted (no RNG).
function Board.bottomRows(b, n)
  local out = {}
  n = math.max(0, math.min(b.rows, math.floor(tonumber(n) or 0)))
  for r = b.rows - n + 1, b.rows do
    for c = 1, b.cols do out[#out + 1] = Board.idx(b, c, r) end
  end
  return out
end

-- Cave-in (Deadmines Heroic): the cells outside a 5x4 area, which on a 6x5 board is cols 2..6, rows 2..5 (flush
-- bottom-right, since a 5x4 cannot be centred there). The rubble covers the top row and the left column:
-- cols + rows - 1 cells, 10 on 6x5. Sorted, no RNG.
--   X X X X X X     X = buried (flooded), . = dry
--   X . . . . .
--   X . . . . .
--   X . . . . .
--   X . . . . .
function Board.caveInCells(b)
  local out = {}
  for r = 1, b.rows do out[#out + 1] = Board.idx(b, 1, r) end
  for c = 2, b.cols do out[#out + 1] = Board.idx(b, c, 1) end
  table.sort(out)
  return out
end

-- Up to n random cells that are not flooded yet, sorted. Draws from rng (only a random flood does).
function Board.randomDryCells(b, rng, n)
  local candidates = {}
  for i = 1, Board.size(b) do
    if not Board.flooded(b, i) then candidates[#candidates + 1] = i end
  end
  rng:shuffle(candidates)
  local out = {}
  for k = 1, math.min(n or 0, #candidates) do out[#out + 1] = candidates[k] end
  table.sort(out)
  return out
end

-- Floods `cells` for `turns` turns. A cell already under water keeps the longer of the two counts.
-- Returns the cells (sorted).
function Board.flood(b, cells, turns)
  local out = {}
  turns = math.max(1, math.floor(tonumber(turns) or 1))
  for _, i in ipairs(cells or {}) do
    b.fx = b.fx or {}
    local cur = b.fx[i]
    if cur and cur.kind == "flooded" then
      if turns > (cur.turns or 0) then cur.turns = turns end
    else
      b.fx[i] = { kind = "flooded", turns = turns }
    end
    out[#out + 1] = i
  end
  table.sort(out)
  return out
end

-- Removes every flood. Returns the drained cells (sorted).
function Board.drain(b)
  local out = {}
  for _, i in ipairs(sortedKeys(b.fx)) do
    if b.fx[i].kind == "flooded" then
      b.fx[i] = nil
      out[#out + 1] = i
    end
  end
  tidy(b)
  return out
end

-- One turn passes for the water. Returns flooded = { {cell, turns}, ... } (what is left, sorted) and
-- receded = { cells } (those that reached 0 and are dry again).
function Board.tickFlood(b)
  local flooded, receded = {}, {}
  for _, i in ipairs(sortedKeys(b.fx)) do
    local e = b.fx[i]
    if e.kind == "flooded" then
      e.turns = (tonumber(e.turns) or 1) - 1
      if e.turns <= 0 then
        b.fx[i] = nil
        receded[#receded + 1] = i
      else
        flooded[#flooded + 1] = { cell = i, turns = e.turns }
      end
    end
  end
  tidy(b)
  return flooded, receded
end

------------------------------------------------------------------------ Volatile Bombs (orb state)

-- Turns up to n random orbs that are not bombs into bombs with this fuse and damage. Returns the
-- changed cells (sorted). Draws from rng exactly like Board.convertRandom.
function Board.placeBombs(b, rng, n, fuse, dmg, src, from)
  local changed = Board.convertRandom(b, rng, n, "bomb")
  fuse = math.max(1, math.floor(tonumber(fuse) or 1))
  dmg = math.max(0, math.floor(tonumber(dmg) or 0))
  for _, i in ipairs(changed) do
    b.meta = b.meta or {}
    b.meta[i] = { fuse = fuse, dmg = dmg, src = src, from = from }
  end
  return changed
end

-- One turn passes for every fuse. A bomb that reaches 0 explodes and becomes Blight. Returns
-- fuses = { {cell, fuse}, ... } (bombs still ticking, sorted) and exploded = { {cell, dmg, src, from}, ... }.
function Board.tickFuses(b)
  local fuses, exploded = {}, {}
  local meta = b.meta
  for _, i in ipairs(sortedKeys(meta)) do
    local m = meta[i]
    if b.cells[i] ~= "bomb" then
      meta[i] = nil -- stray state on a cell that is no longer a bomb
    else
      m.fuse = (tonumber(m.fuse) or 1) - 1
      if m.fuse <= 0 then
        exploded[#exploded + 1] = { cell = i, dmg = tonumber(m.dmg) or 0, src = m.src, from = m.from }
        b.cells[i] = "blight"
        meta[i] = nil
      else
        fuses[#fuses + 1] = { cell = i, fuse = m.fuse }
      end
    end
  end
  tidy(b)
  return fuses, exploded
end
