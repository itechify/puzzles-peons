// Lua prelude run once per VM before the addon. It is NOT rewritten (it may use Lua 5.3 features internally),
// receives the JS helper table `emu` as its single vararg and returns a table of hooks the JS side calls.
export const PRELUDE = String.raw`
local emu = ...
local type, tostring, tonumber, select, pairs, ipairs, next = type, tostring, tonumber, select, pairs, ipairs, next
local rawget, rawset, setmetatable, getmetatable, error, pcall = rawget, rawset, setmetatable, getmetatable, error, pcall
local mfloor, mceil, sfmt, sgsub, sfind, ssub, slen, tconcat, tinsert_, tremove_ =
  math.floor, math.ceil, string.format, string.gsub, string.find, string.sub, string.len, table.concat, table.insert, table.remove
local tunpack = table.unpack
local G = _G

---------------------------------------------------------------- numbers: keep everything a double (Lua 5.1)
local mtype = math.type
local function F(x) if mtype(x) == "integer" then return x + 0.0 end return x end
math.floor = function(x) return F(mfloor(x)) end
math.ceil = function(x) return F(mceil(x)) end
local rnd = math.random
math.random = function(m, n)
  if m == nil then return rnd() end
  if n == nil then return F(rnd(mfloor(m))) end
  return F(rnd(mfloor(m), mfloor(n)))
end
local tonumber_ = tonumber
-- 5.1 treats base 10 like no base (so "1e1" and " 5 " still parse); 5.3 parses digits only when a base is given.
tonumber = function(v, base) if base == 10 then base = nil end local r = tonumber_(v, base); if r == nil then return nil end return F(r) end
G.tonumber = tonumber
-- Lua 5.1's math.log and math.atan take one argument; 5.3's take an optional base / x. Keep the 5.3 versions
-- for the prelude's own log10/atan2 and make the public ones ignore the extra argument like 5.1 does.
local mlog53, matan53 = math.log, math.atan
math.log = function(x) return mlog53(x) end
math.atan = function(x) return matan53(x) end
local abs_ = math.abs
math.abs = function(x) return F(abs_(x)) end
local mmax, mmin = math.max, math.min
math.max = function(...) return F(mmax(...)) end
math.min = function(...) return F(mmin(...)) end
math.mod = math.fmod
math.pow = function(a, b) return a ^ b end
math.log10 = function(x) return mlog53(x, 10) end
math.ldexp = function(m, e) return m * 2.0 ^ e end
math.frexp = function(x)
  if x == 0 then return 0.0, 0.0 end
  local e = mfloor(mlog53(abs_(x), 2)) + 1
  local m = x / 2.0 ^ e
  if abs_(m) >= 1 then m = m / 2; e = e + 1 end
  return m, F(e)
end
local slen_ = string.len
string.len = function(s) return F(slen_(s)) end
-- Lua 5.1 (x64 client) truncates non-integral numbers where an integer is expected; 5.3 raises an error.
local function I(x) if type(x) == "number" and x ~= mfloor(x) and x == x then if x >= 0 then return mfloor(x) end return mceil(x) end return x end
local ssub_, srep_, schar_, sfind_, smatch_ = string.sub, string.rep, string.char, string.find, string.match
string.sub = function(s, i, j) return ssub_(s, I(i), I(j)) end
-- 5.1's string.rep has no separator argument (5.2+): a third argument is ignored.
string.rep = function(s, n) return srep_(s, I(n)) end
string.char = function(...) local a = { ... } for k = 1, select("#", ...) do a[k] = I(a[k]) end return schar_(tunpack(a, 1, select("#", ...))) end
string.find = function(s, pat, init, plain) local r = { sfind_(s, pat, I(init), plain) } for k = 1, 2 do if r[k] then r[k] = r[k] + 0.0 end end return tunpack(r) end
string.match = function(s, pat, init) return smatch_(s, pat, I(init)) end
local tconcat_ = table.concat
table.concat = function(t, sep, i, j) return tconcat_(t, sep, I(i), I(j)) end
local tunpack51 = function(t, i, j) return tunpack(t, I(i), I(j)) end
-- table.insert / table.remove with Lua 5.1 semantics (no "position out of bounds" errors)
table.insert = function(t, ...)
  local n = select("#", ...)
  if type(t) ~= "table" then error("bad argument #1 to 'insert' (table expected, got " .. (t == nil and "no value" or type(t)) .. ")", 2) end
  if n == 1 then rawset(t, #t + 1, (...)) return end
  if n ~= 2 then error("wrong number of arguments to 'insert'", 2) end
  local pos, v = ...
  if type(pos) ~= "number" then error("bad argument #2 to 'insert' (number expected, got " .. type(pos) .. ")", 2) end
  pos = I(pos)
  local e = #t + 1
  if pos > e then e = pos end
  for i = e, pos + 1, -1 do rawset(t, i, rawget(t, i - 1)) end
  rawset(t, pos, v)
end
table.remove = function(t, pos)
  if type(t) ~= "table" then error("bad argument #1 to 'remove' (table expected, got " .. (t == nil and "no value" or type(t)) .. ")", 2) end
  local e = #t
  if pos == nil then pos = e else pos = I(pos) end
  if not (1 <= pos and pos <= e) then return end
  local v = rawget(t, pos)
  for i = pos, e - 1 do rawset(t, i, rawget(t, i + 1)) end
  rawset(t, e, nil)
  return v
end
local sbyte = string.byte
string.byte = function(s, i, j)
  local r = { sbyte(s, I(i), I(j)) }
  for k = 1, #r do r[k] = r[k] + 0.0 end
  return tunpack(r)
end

-- tostring/string.format follow WoW's Lua 5.1 on Windows: numbers print with "%.14g"; %d truncates
-- non-integral values and an out-of-range value becomes -2147483648 (the MSVC double->int conversion).
local numstr, fmtfloat, fmtuint = emu.numstr, emu.fmtfloat, emu.fmtuint
local tostring_ = tostring
tostring = function(v) if type(v) == "number" then return numstr(v) end return tostring_(v) end
G.tostring = tostring
local function trunc(x) if x >= 0 then return mfloor(x) end return mceil(x) end
string.format = function(fmt, ...)
  if type(fmt) ~= "string" and type(fmt) ~= "number" then return sfmt(fmt, ...) end
  fmt = tostring(fmt)
  if not sfind(fmt, "%%") then return fmt end
  local n = select("#", ...)
  local args = { ... }
  local out, pos, argi = {}, 1, 0
  while true do
    local s, e, flags, width, prec, conv = sfind(fmt, "%%([-+ #0]*)(%d*)(%.?%d*)(.?)", pos)
    if not s then out[#out + 1] = ssub(fmt, pos) break end
    out[#out + 1] = ssub(fmt, pos, s - 1)
    pos = e + 1
    if conv == "%" then
      out[#out + 1] = "%"
    else
      argi = argi + 1
      if argi > n then error("bad argument #" .. (argi + 1) .. " to 'format' (no value)", 2) end
      local v = args[argi]
      local spec = "%" .. flags .. width .. prec
      if conv == "d" or conv == "i" or conv == "u" or conv == "c" or conv == "x" or conv == "X" or conv == "o" then
        local x = tonumber_(v)
        if x == nil then error("bad argument #" .. (argi + 1) .. " to 'format' (number expected, got " .. type(v) .. ")", 2) end
        x = (x ~= x) and -2147483648 or trunc(x)
        if conv == "d" or conv == "i" or conv == "u" then
          if x >= 2147483648 or x < -2147483648 then x = -2147483648 end
          out[#out + 1] = sfmt(spec .. "d", mfloor(x))
        elseif conv == "c" then
          out[#out + 1] = sfmt(spec .. "c", mfloor(x % 256))
        else
          if x < 0 then x = x + 4294967296 end
          out[#out + 1] = fmtuint(flags, width, prec, conv, x % 4294967296)
        end
      elseif conv == "g" or conv == "G" or conv == "e" or conv == "E" then
        local x = tonumber_(v)
        if x == nil then error("bad argument #" .. (argi + 1) .. " to 'format' (number expected, got " .. type(v) .. ")", 2) end
        out[#out + 1] = fmtfloat(flags, width, prec, conv, x)
      elseif conv == "s" or conv == "q" then
        local tv = type(v)
        if tv == "number" then v = numstr(v)
        elseif tv ~= "string" then error("bad argument #" .. (argi + 1) .. " to 'format' (string expected, got " .. (v == nil and "nil" or tv) .. ")", 2) end
        out[#out + 1] = sfmt(spec .. conv, v)
      elseif conv == "" then
        error("invalid option '%' to 'format'", 2)
      elseif (conv == "f" or conv == "F") and type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge) then
        out[#out + 1] = fmtfloat(flags, width, prec, "g", v) -- not JavaScript's "Infinity"
      else
        out[#out + 1] = sfmt(spec .. conv, v)
      end
    end
  end
  return tconcat(out)
end

---------------------------------------------------------------- Lua 5.1 compatibility
unpack = tunpack51
table.getn = function(t) return F(#t) end
table.setn = function() end
table.maxn = function(t) local m = 0 for k in pairs(t) do if type(k) == "number" and k > m then m = k end end return F(m) end
table.foreach = function(t, f) for k, v in pairs(t) do local r = f(k, v) if r ~= nil then return r end end end
table.foreachi = function(t, f) for i = 1, #t do local r = f(i, t[i]) if r ~= nil then return r end end end
loadstring = function(s, name) return emu.loadstring(s, name) end
gcinfo = function() return collectgarbage("count") end
string.gfind = string.gmatch
local selectReal = select
select = function(n, ...)
  if n == "#" then return F(selectReal("#", ...)) end
  return selectReal(I(n), ...)
end
G.select = select

-- 5.1's ipairs/pairs read the table raw and accept only tables; 5.3's ipairs goes through __index (so it also
-- "works" on strings) and pairs honours __pairs. One shared iterator keeps ipairs as cheap as the builtin.
local function ipairsIter(t, i)
  i = i + 1
  local v = rawget(t, i)
  if v == nil then return nil end
  return i, v
end
local function checkTable(t, fname)
  if type(t) ~= "table" then
    error("bad argument #1 to '" .. fname .. "' (table expected, got " .. (t == nil and "nil" or type(t)) .. ")", 3)
  end
end
ipairs = function(t) checkTable(t, "ipairs") return ipairsIter, t, 0.0 end
pairs = function(t) checkTable(t, "pairs") return next, t, nil end
G.ipairs, G.pairs = ipairs, pairs
-- 5.1 ignores __len on tables and has no __pairs/__ipairs, so code that relies on them would silently do
-- something else in the client. The emulator refuses them instead.
local setmetatable_ = setmetatable
setmetatable = function(t, mt)
  if type(mt) == "table" then
    local k = (rawget(mt, "__len") ~= nil and "__len") or (rawget(mt, "__pairs") ~= nil and "__pairs") or (rawget(mt, "__ipairs") ~= nil and "__ipairs")
    if k then error("metamethod " .. k .. " does not work on tables in WoW's Lua 5.1", 2) end
  end
  return setmetatable_(t, mt)
end
G.setmetatable = setmetatable
-- 5.1's coroutine.running returns nil on the main thread (5.3 returns the main coroutine and true).
local crunning = coroutine.running
coroutine.running = function() local co, main = crunning() if main then return nil end return co end

-- Things Lua 5.3 has but WoW's Lua 5.1 does not: remove so the emulator fails like the client would.
table.pack, table.unpack, table.move = nil, nil, nil
math.type, math.tointeger, math.ult, math.maxinteger, math.mininteger = nil, nil, nil, nil, nil
string.pack, string.unpack, string.packsize = nil, nil, nil
utf8, require, package, io, dofile, loadfile, load, rawlen = nil, nil, nil, nil, nil, nil, nil, nil

-- WoW keeps a few os functions as globals and removes the os table.
local os_ = os
date = os_.date
time = function(t) return F(os_.time(t)) end
difftime = os_.difftime
os = nil

---------------------------------------------------------------- WoW Lua library extras
strlen, strsub, strupper, strlower, strfind, strmatch, strrep, strbyte, strchar, strrev, gsub, gmatch, format =
  string.len, string.sub, string.upper, string.lower, string.find, string.match, string.rep, string.byte, string.char, string.reverse, string.gsub, string.gmatch, string.format
abs, ceil, floor, max, min, sqrt, exp, log, log10, mod, fmod, random, sin, cos, tan, asin, acos, atan, atan2, deg, rad, frexp, ldexp, PI =
  math.abs, math.ceil, math.floor, math.max, math.min, math.sqrt, math.exp, math.log, math.log10, math.fmod, math.fmod, math.random,
  function(d) return math.sin(math.rad(d)) end, function(d) return math.cos(math.rad(d)) end, function(d) return math.tan(math.rad(d)) end,
  function(x) return math.deg(math.asin(x)) end, function(x) return math.deg(math.acos(x)) end, function(x) return math.deg(math.atan(x)) end,
  function(y, x) return math.deg(matan53(y, x)) end, math.deg, math.rad, math.frexp, math.ldexp, math.pi
math.atan2 = function(y, x) return matan53(y, x) end
tinsert, tremove, sort, getn, foreach, foreachi = table.insert, table.remove, table.sort, table.getn, table.foreach, table.foreachi
fastrandom = math.random

function wipe(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe

function strtrim(s, chars)
  if chars then
    local set = "[" .. sgsub(chars, "[%]%[%^%-%%]", "%%%0") .. "]"
    s = sgsub(s, "^" .. set .. "+", "")
    return (sgsub(s, set .. "+$", ""))
  end
  return (sgsub(sgsub(s, "^[%s]+", ""), "[%s]+$", ""))
end

function strsplit(delims, s, pieces)
  local set = "[" .. sgsub(delims, "[%]%[%^%-%%]", "%%%0") .. "]"
  local out, pos, count = {}, 1, 1
  while true do
    if pieces and count >= pieces then out[#out + 1] = ssub(s, pos); break end
    local a, b = sfind(s, set, pos)
    if not a then out[#out + 1] = ssub(s, pos); break end
    out[#out + 1] = ssub(s, pos, a - 1)
    pos = b + 1
    count = count + 1
  end
  return tunpack(out)
end
function strsplittable(delims, s, pieces) return { strsplit(delims, s, pieces) } end

function strjoin(sep, ...) return tconcat({ ... }, sep) end
function strconcat(...) return tconcat({ ... }) end
function strcmputf8i(a, b) a, b = string.lower(a), string.lower(b) if a < b then return -1.0 elseif a > b then return 1.0 end return 0.0 end
string.trim, string.split, string.join = strtrim, strsplit, strjoin
function tostringall(...) local t = { n = select("#", ...), ... } for i = 1, t.n do t[i] = tostring(t[i]) end return tunpack(t, 1, t.n) end

bit = {
  band = emu.band, bor = emu.bor, bxor = emu.bxor, bnot = emu.bnot,
  lshift = emu.lshift, rshift = emu.rshift, arshift = emu.arshift, mod = function(a, b) return a % b end,
}

function print(...)
  local n = select("#", ...)
  local t = {}
  for i = 1, n do t[i] = tostring((select(i, ...))) end
  emu.chat(tconcat(t, " "))
end

---------------------------------------------------------------- FrameXML-ish utilities (pure Lua)
function Mixin(object, ...)
  for i = 1, select("#", ...) do
    local mixin = select(i, ...)
    for k, v in pairs(mixin) do object[k] = v end
  end
  return object
end
function CreateFromMixins(...) return Mixin({}, ...) end
function CreateAndInitFromMixin(mixin, ...) local o = CreateFromMixins(mixin) o:Init(...) return o end

function tContains(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
function tInvert(t) local r = {} for k, v in pairs(t) do r[v] = k end return r end
function tIndexOf(t, v) for i = 1, #t do if t[i] == v then return i end end end
function tDeleteItem(t, v) local n = 0 local i = 1 while t[i] do if t[i] == v then tremove_(t, i) n = n + 1 else i = i + 1 end end return n end
function tFilter(t, pred, isIndexTable) local r = {} for k, v in pairs(t) do if pred(v) then if isIndexTable then r[#r+1] = v else r[k] = v end end end return r end
function tAppendAll(t, src) for i = 1, #src do t[#t + 1] = src[i] end end
function tCount(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n + 0.0 end
function CopyTable(t, shallow)
  local r = {}
  for k, v in pairs(t) do
    if type(v) == "table" and not shallow then r[k] = CopyTable(v) else r[k] = v end
  end
  return r
end
function MergeTable(dst, src) for k, v in pairs(src) do dst[k] = v end return dst end
function Clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
function Saturate(v) return Clamp(v, 0.0, 1.0) end
function Lerp(a, b, t) return a + (b - a) * t end
function ClampedPercentageBetween(v, lo, hi) if hi <= lo then return 0.0 end return Saturate((v - lo) / (hi - lo)) end
function Round(v) return math.floor(v + 0.5) end
function FrameDeltaLerp(a, b, amount) return Lerp(a, b, amount) end
function ApproximatelyEqual(a, b, eps) return math.abs(a - b) <= (eps or 0.000001) end
function GenerateClosure(f, ...) local a = { n = select("#", ...), ... } return function(...) local b = { ... } local all = {} for i = 1, a.n do all[i] = a[i] end for i = 1, select("#", ...) do all[a.n + i] = b[i] end return f(tunpack(all, 1, a.n + select("#", ...))) end end
function nop() end

ColorMixin = {}
function ColorMixin:OnLoad(r, g, b, a) self:SetRGBA(r, g, b, a) end
function ColorMixin:SetRGBA(r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a end
function ColorMixin:SetRGB(r, g, b) self:SetRGBA(r, g, b, nil) end
function ColorMixin:GetRGB() return self.r, self.g, self.b end
function ColorMixin:GetRGBA() return self.r, self.g, self.b, self.a or 1.0 end
function ColorMixin:GetRGBAsBytes() return Round(self.r * 255), Round(self.g * 255), Round(self.b * 255) end
function ColorMixin:IsEqualTo(o) return self.r == o.r and self.g == o.g and self.b == o.b and self.a == o.a end
function ColorMixin:GenerateHexColor() return sfmt("ff%02x%02x%02x", Round(self.r * 255), Round(self.g * 255), Round(self.b * 255)) end
function ColorMixin:GenerateHexColorMarkup() return "|c" .. self:GenerateHexColor() end
function ColorMixin:WrapTextInColorCode(text) return WrapTextInColorCode(text, self:GenerateHexColor()) end
function CreateColor(r, g, b, a) local c = CreateFromMixins(ColorMixin) c:OnLoad(r, g, b, a) return c end
function WrapTextInColorCode(text, hex) return "|c" .. hex .. text .. "|r" end
function WrapTextInColor(text, color) return color:WrapTextInColorCode(text) end
NORMAL_FONT_COLOR = CreateColor(1.0, 0.82, 0.0)
HIGHLIGHT_FONT_COLOR = CreateColor(1.0, 1.0, 1.0)
RED_FONT_COLOR = CreateColor(1.0, 0.1, 0.1)
GREEN_FONT_COLOR = CreateColor(0.1, 1.0, 0.1)
GRAY_FONT_COLOR = CreateColor(0.5, 0.5, 0.5)
DISABLED_FONT_COLOR = CreateColor(0.5, 0.5, 0.5)
YELLOW_FONT_COLOR = CreateColor(1.0, 1.0, 0.0)
WHITE_FONT_COLOR = CreateColor(1.0, 1.0, 1.0)
BLACK_FONT_COLOR = CreateColor(0.0, 0.0, 0.0)
ORANGE_FONT_COLOR = CreateColor(1.0, 0.5, 0.25)
LIGHTBLUE_FONT_COLOR = CreateColor(0.53, 0.67, 1.0)
EPIC_PURPLE_COLOR = CreateColor(0.64, 0.21, 0.93)
ITEM_QUALITY_COLORS = {}
for i, c in ipairs({ {0.62,0.62,0.62}, {1,1,1}, {0.12,1,0}, {0,0.44,0.87}, {0.64,0.21,0.93}, {1,0.5,0}, {0.9,0.8,0.5}, {0,0.8,1} }) do
  local col = CreateColor(c[1], c[2], c[3])
  ITEM_QUALITY_COLORS[i - 1] = { r = c[1], g = c[2], b = c[3], hex = "|c" .. col:GenerateHexColor(), color = col }
end

-- Object pools (modern Blizzard_SharedXMLBase pools, simplified)
local Pool = {}
Pool.__index = Pool
local function newPool(create, reset)
  return setmetatable({ create = create, reset = reset, active = {}, inactive = {}, numActive = 0 }, Pool)
end
function Pool:Acquire()
  local o = tremove_(self.inactive)
  local isNew = false
  if not o then o = self.create(self); isNew = true end
  self.active[o] = true
  self.numActive = self.numActive + 1
  return o, isNew
end
function Pool:Release(o)
  if not self.active[o] then return false end
  self.active[o] = nil
  self.numActive = self.numActive - 1
  if self.reset then self.reset(self, o) end
  tinsert_(self.inactive, o)
  return true
end
function Pool:ReleaseAll() for o in pairs(self.active) do self:Release(o) end end
function Pool:EnumerateActive() return pairs(self.active) end
function Pool:GetNumActive() return self.numActive + 0.0 end
function Pool:IsActive(o) return self.active[o] == true end
local function hideReset(_, o) o:Hide() if o.ClearAllPoints then o:ClearAllPoints() end end
function CreateObjectPool(create, reset) return newPool(function(p) return create(p) end, reset) end
function CreateFramePool(frameType, parent, template, reset)
  return newPool(function() return CreateFrame(frameType, nil, parent, template) end, reset or hideReset)
end
function CreateTexturePool(parent, layer, sublevel, template, reset)
  return newPool(function() return parent:CreateTexture(nil, layer, template, sublevel) end, reset or hideReset)
end
function CreateFontStringPool(parent, layer, sublevel, template, reset)
  return newPool(function() return parent:CreateFontString(nil, layer, template) end, reset or hideReset)
end

-- hooksecurefunc([table,] name, hook)
function hooksecurefunc(t, name, hook)
  if type(t) == "string" then t, name, hook = G, t, name end
  local orig = t[name]
  if type(orig) ~= "function" then error("hooksecurefunc(): " .. tostring(name) .. " is not a function", 2) end
  t[name] = function(...)
    local r = { n = select("#", ...) }
    local res = { orig(...) }
    hook(...)
    return tunpack(res)
  end
end
function securecall(f, ...)
  if type(f) == "string" then f = G[f] end
  local ok, a, b, c, d, e = pcall(f, ...)
  if not ok then emu.reportError(a) return end
  return a, b, c, d, e
end
function securecallfunction(f, ...) return securecall(f, ...) end
function secureexecuterange(t, f, ...) for k, v in pairs(t) do securecall(f, k, v, ...) end end
function geterrorhandler() return function(msg) emu.reportError(msg) end end
function seterrorhandler() end
function debugstack() return emu.debugstack() end
function issecretvalue() return false end
function issecure() return true end
function forceinsecure() end
function canaccessvalue() return true end
function canaccesstable() return true end

function DevTools_Dump(v, name)
  local seen = {}
  local function dump(x, indent, depth)
    if type(x) ~= "table" then
      if type(x) == "string" then return sfmt("%q", x) end
      return tostring(x)
    end
    if seen[x] then return "<cycle>" end
    if depth > 6 then return "{...}" end
    seen[x] = true
    local lines = { "{" }
    for k, val in pairs(x) do
      lines[#lines + 1] = indent .. "  [" .. (type(k) == "string" and sfmt("%q", k) or tostring(k)) .. "] = " .. dump(val, indent .. "  ", depth + 1) .. ","
    end
    lines[#lines + 1] = indent .. "}"
    seen[x] = nil
    return tconcat(lines, "\n")
  end
  emu.chat((name and (name .. " = ") or "") .. dump(v, "", 0))
end

---------------------------------------------------------------- UI glue the client provides in FrameXML
UISpecialFrames = {}
SlashCmdList = {}
UIPanelWindows = {}
local function closeSpecial()
  local found = false
  for _, name in ipairs(UISpecialFrames) do
    local f = G[name]
    if f and f.IsShown and f:IsShown() then f:Hide() found = true end
  end
  return found
end
CloseSpecialWindows = closeSpecial

SlashCmdList.EMU_RUN = function(msg)
  local f, err = emu.loadstring(msg, "=(/run)")
  if not f then emu.reportError(err) return end
  local ok, e = pcall(f)
  if not ok then emu.reportError(e) end
end
SLASH_EMU_RUN1, SLASH_EMU_RUN2 = "/run", "/script"
SlashCmdList.EMU_DUMP = function(msg)
  local f, err = emu.loadstring("return " .. msg, "=(/dump)")
  if not f then emu.reportError(err) return end
  local r = { pcall(f) }
  if not r[1] then emu.reportError(r[2]) return end
  if #r == 1 then emu.chat("Dump: " .. msg .. " = nil") end
  for i = 2, #r do DevTools_Dump(r[i], "[" .. (i - 1) .. "]") end
end
SLASH_EMU_DUMP1 = "/dump"

local function runSlash(text)
  local cmd, rest = string.match(text, "^(/%S+)%s*(.-)%s*$")
  if not cmd then return false end
  cmd = string.lower(cmd)
  for key, handler in pairs(SlashCmdList) do
    local i = 1
    while true do
      local alias = rawget(G, "SLASH_" .. key .. i)
      if not alias then break end
      if string.lower(alias) == cmd then
        handler(rest, nil)
        return true
      end
      i = i + 1
    end
  end
  return false
end

---------------------------------------------------------------- missing-global tracking (non-throwing)
local allowNil = emu.allowNilGlobals
setmetatable(G, { __index = function(_, k)
  if type(k) == "string" and not allowNil(k) then emu.nilGlobal(k) end
  return nil
end })

---------------------------------------------------------------- SavedVariables writer (WTF-style Lua)
local function serialize(names)
  local mhuge = math.huge
  local function numstr(n)
    if n ~= n then return "0/0" elseif n == mhuge then return "math.huge" elseif n == -mhuge then return "-math.huge" end
    if n == mfloor(n) and n > -9007199254740992 and n < 9007199254740992 then return sfmt("%.0f", n) end
    return sfmt("%.17g", n)
  end
  local function keystr(k)
    local t = type(k)
    if t == "string" then return "[" .. sfmt("%q", k) .. "]" end
    if t == "number" then return "[" .. numstr(k) .. "]" end
    if t == "boolean" then return "[" .. tostring(k) .. "]" end
  end
  local function order(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == "boolean" then return tostring(a) < tostring(b) end
    return a < b
  end
  local function val(v, indent, seen)
    local t = type(v)
    if t == "string" then return sfmt("%q", v) end
    if t == "number" then return numstr(v) end
    if t == "boolean" then return tostring(v) end
    if t ~= "table" then return nil end
    if type(rawget(v, 0)) == "userdata" then return nil end
    if seen[v] then emu.warn("SavedVariables: a table refers to itself; the cyclic reference was not saved") return nil end
    seen[v] = true
    local keys = {}
    for k in pairs(v) do if keystr(k) then keys[#keys + 1] = k end end
    table.sort(keys, order)
    local lines = { "{" }
    for _, k in ipairs(keys) do
      local s = val(v[k], indent .. "\t", seen)
      if s then lines[#lines + 1] = indent .. "\t" .. keystr(k) .. " = " .. s .. "," end
    end
    lines[#lines + 1] = indent .. "}"
    seen[v] = nil
    return tconcat(lines, "\n")
  end
  local out = {}
  for _, name in ipairs(names) do
    local v = rawget(G, name)
    if v ~= nil then
      local s = val(v, "", {})
      if s then out[#out + 1] = name .. " = " .. s end
    end
  end
  return tconcat(out, "\n") .. "\n"
end

return runSlash, closeSpecial, serialize
`;
