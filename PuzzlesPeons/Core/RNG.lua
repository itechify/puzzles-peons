local ADDON, ns = ...
-- Reproducible, serializable random numbers (Park-Miller minimal standard generator).
-- All products stay below 2^53, so results are identical on WoW's Lua 5.1 (doubles) and
-- Fengari's Lua 5.3 (integers). The whole state is one number: save `rng.state`, restore with RNG.new(state).

local RNG = {}
RNG.__index = RNG
ns.RNG = RNG

-- Float constants on purpose: Fengari's integers are 32-bit, so integer products would overflow there.
-- As floats every product stays below 2^53 and is exact on both runtimes.
local M = 2147483647.0
local A = 16807.0

local function normalizeSeed(seed)
  seed = math.floor(tonumber(seed) or 1) % M
  if seed <= 0 then seed = seed + M - 1 end
  return seed
end

function RNG.new(seed)
  return setmetatable({ state = normalizeSeed(seed) }, RNG)
end

-- Mixes an arbitrary string or number into a seed, e.g. RNG.seedFrom("deadmines", runCount).
function RNG.seedFrom(...)
  local h = 5381.0
  for i = 1, select("#", ...) do
    local s = tostring(select(i, ...))
    for j = 1, #s do
      h = (h * 33.0 + s:byte(j)) % M
    end
    h = (h * 31.0 + 7) % M
  end
  return normalizeSeed(h)
end

function RNG:nextRaw()
  self.state = (self.state * A) % M
  return self.state
end

-- Float in [0, 1).
function RNG:float()
  return (self:nextRaw() - 1) / (M - 1)
end

-- Integer in [lo, hi].
function RNG:int(lo, hi)
  if hi < lo then lo, hi = hi, lo end
  return lo + math.floor(self:float() * (hi - lo + 1))
end

function RNG:chance(p)
  return self:float() < p
end

-- Picks from an ordered list of keys using a weight table: pickWeighted({"a","b"}, {a=1,b=3}).
-- Keys with zero or missing weight are skipped. `exclude` (optional set) removes keys.
function RNG:pickWeighted(order, weights, exclude)
  local total = 0
  for i = 1, #order do
    local k = order[i]
    if not (exclude and exclude[k]) then total = total + (weights[k] or 0) end
  end
  if total <= 0 then return nil end
  local roll = self:float() * total
  local last
  for i = 1, #order do
    local k = order[i]
    if not (exclude and exclude[k]) then
      local w = weights[k] or 0
      if w > 0 then
        last = k
        if roll < w then return k end
        roll = roll - w
      end
    end
  end
  return last
end

function RNG:shuffle(list)
  for i = #list, 2, -1 do
    local j = self:int(1, i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end
