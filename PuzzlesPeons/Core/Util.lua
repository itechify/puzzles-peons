local ADDON, ns = ...
-- Small pure helpers shared by Core, Content and UI. Standard Lua only.

local Util = {}
ns.Util = Util

local floor = math.floor

function Util.round(x)
  return floor(x + 0.5)
end

function Util.clamp(x, lo, hi)
  if x < lo then return lo end
  if x > hi then return hi end
  return x
end

-- Integer display that prints "3", never "3.0", on Lua 5.1 and 5.3 alike.
function Util.fmtInt(x)
  return string.format("%d", floor((x or 0) + 0.5))
end

-- 12345 -> "12,345"
function Util.fmtThousands(x)
  local s = Util.fmtInt(x)
  local neg = s:sub(1, 1) == "-"
  if neg then s = s:sub(2) end
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  if out:sub(1, 1) == "," then out = out:sub(2) end
  return (neg and "-" or "") .. out
end

-- 1.5 -> "x1.5", 2 -> "x2"
function Util.fmtMult(x)
  local r = floor(x * 100 + 0.5) / 100
  if r == floor(r) then return "x" .. Util.fmtInt(r) end
  local s = string.format("%.2f", r):gsub("0$", "")
  return "x" .. s
end

function Util.copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = v end
  return out
end

function Util.deepCopy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[Util.deepCopy(k)] = Util.deepCopy(v) end
  return out
end

function Util.indexOf(list, value)
  for i = 1, #list do
    if list[i] == value then return i end
  end
  return nil
end

function Util.sum(list, fn)
  local total = 0
  for i = 1, #list do total = total + (fn and fn(list[i]) or list[i]) end
  return total
end

function Util.keys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
  return out
end
