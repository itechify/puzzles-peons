-- Run under real Lua 5.1 and under the emulator; stdout/chat must match line for line.
local out = {}
local function p(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end print(table.concat(t, " ")) end

-- Park-Miller and LCG style arithmetic with products above 2^31 (and above 2^53 for the LCG)
local s = 12345
local sum = 0
for i = 1, 3000 do s = (s * 16807) % 2147483647 sum = (sum + s) % 1000000007 end
p("pm", s, sum)
local x = 1
for i = 1, 50 do x = (x * 1103515245 + 12345) % 2147483648 end
p("lcg", x)
p("bigmod", (2^40 + 7) % 1000, -7 % 3, 7 % -3, 5.5 % 2)
p("tostring", 3 / 1, 2^31, 2^31 + 1, 0.1, 1 / 3, -0, 100000000000000, 1e15, 2^53, "x" .. 7, 10 / 4)
p("format", string.format("%d %d %5.2f %s %x %g %g %e %.3g", 2.5, 3e9, 1 / 3, 7, 255, 1e20, 0.0001, 12345.678, 2/3))
p("format2", string.format("%i|%3d|%-4d|", -2.7, 42, 5), ("%d"):format(7))
p("floor", math.floor(3.7), math.ceil(3.2), math.floor(-3.5), math.max(1, 2.5), math.min(3, 2))
local t = {}
t[1.0] = "a" t[2] = "b" t[3.0] = "c"
p("keys", #t, t[1], t[2.0], t[3])
local n = 0 for i, v in ipairs(t) do n = n + i end
p("ipairs", n)
local acc = {} for i = 1, 3, 0.5 do acc[#acc + 1] = i end
p("forloop", table.concat(acc, ","))
p("tonumber", tonumber("10"), tonumber("0x10"), tonumber("1e2"), tonumber("z", 36), tonumber(" 5 "))
p("strings", #"abc", ("abc"):len(), string.byte("A"), select("#", 1, 2, 3), string.rep("ab", 3))
p("concat", 1 .. "", 1.5 .. "", (2^31) .. "")
p("int-div", 7 / 2, math.floor(7 / 2), 2^31 * 4, 4294967296 * 4294967296)
-- leniency: print only whether each call succeeded
local function ok(f) return (pcall(f)) and "ok" or "fail" end
p("lenient", ok(function() return string.format("%s", nil) end), ok(function() return string.format("%s", true) end),
  ok(function() return string.format("%s", {}) end), ok(function() return string.format("%d", nil) end),
  ok(function() return string.format("%5s|", 12) end))
p("hex", string.format("%x %X %08x %o %#x", 4294967295, 3000000000, 255, 8, 255))
p("rep", ok(function() return ("x"):rep(2.5) end), ok(function() return ("abc"):sub(1.5) end))
local t2 = { 1, 2 }
p("insert", ok(function() table.insert(t2, 5, "v") end), ok(function() table.insert(t2, 1, "v") end))
