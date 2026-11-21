local ADDON, ns = ...

-- Park-Miller "minimal standard" RNG. Products exceed 2^31, which is exactly where a 32-bit-integer Lua
-- (Fengari without the emulator's float rewrite) would diverge from WoW's Lua 5.1.
local RNG = {}
RNG.__index = RNG
function ns.NewRNG(seed)
  return setmetatable({ state = seed % 2147483647 }, RNG)
end
function RNG:Next()
  self.state = (self.state * 16807) % 2147483647
  return self.state
end
function RNG:Int(n)
  return math.floor(self:Next() / 2147483647 * n) + 1
end

ns.COLS, ns.ROWS, ns.CELL = 6, 5, 48
ns.COLORS = {
  { 0.90, 0.25, 0.20 }, { 0.20, 0.55, 1.00 }, { 0.30, 0.85, 0.30 },
  { 1.00, 0.82, 0.20 }, { 0.70, 0.35, 0.90 }, { 1.00, 0.55, 0.80 },
}

function ns.NewBoard(seed)
  local rng = ns.NewRNG(seed)
  local b = {}
  for r = 1, ns.ROWS do
    b[r] = {}
    for c = 1, ns.COLS do b[r][c] = rng:Int(#ns.COLORS) end
  end
  return b, rng.state
end

function ns.BoardString(b)
  local rows = {}
  for r = 1, ns.ROWS do rows[r] = table.concat(b[r], "") end
  return table.concat(rows, "/")
end
