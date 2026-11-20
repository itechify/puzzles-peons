-- Standard-library behaviour where Lua 5.3 is more forgiving than WoW's Lua 5.1 (or just different).
-- Run under real Lua 5.1 and under the emulator; stdout/chat must match line for line. Only values and
-- ok/fail are printed: error message wording differs between the two and is not compared.
local function p(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end print(table.concat(t, " ")) end
local function ok(f, ...) local r = { pcall(f, ...) } if not r[1] then return "fail" end return "ok:" .. tostring(r[2]) end

p("select", ok(function() return select(-1, "a", "b") end), ok(function() return select(0, "a") end),
  ok(function() return select(5, "a") end), ok(function() return select(2.7, "a", "b", "c") end))
p("rep", string.rep("ab", 3, ","), ("-"):rep(0), ok(function() return ("x"):rep(nil) end))
p("log", string.format("%.6f %.6f %.6f", math.log(8, 2), math.atan(1, 2), math.log10(1000)))
p("atan2", string.format("%.6f", math.atan2(1, -1)))
p("gsub", (string.gsub("abc", "%w", function(c) if c == "b" then return false end return c:upper() end)),
  (string.gsub("abc", "%w", { a = "1", b = false })), (string.gsub("abc", "%w", function() end)))
p("ipairs", ok(function() for _ in ipairs("abc") do end end), ok(function() for _ in ipairs(nil) do end end),
  ok(function() local n = 0 for _ in ipairs(setmetatable({}, { __index = { 1, 2, 3 } })) do n = n + 1 end return n end),
  ok(function() local n = 0 for i, v in ipairs({ 1, 2, nil, 4 }) do n = n + i end return n end))
p("pairs", ok(function() for _ in pairs(nil) do end end), ok(function() for _ in pairs("abc") do end end))
p("coroutine", coroutine.running(), ok(function() return coroutine.wrap(function() return coroutine.running() ~= nil end)() end))
p("tonumber", tonumber("1e1", 10), tonumber(" 5 ", 10), tonumber("ff", 16), tonumber("8", 8), ok(function() return tonumber("1", 99) end))
p("format", ok(function() return string.format("%s", nil) end), ok(function() return string.format("%s", false) end),
  ok(function() return string.format("%d", true) end), ok(function() return string.format("%d", "12") end),
  ok(function() return string.format("%d", 2.9) end), ok(function() return string.format("%d", -2.9) end),
  ok(function() return string.format("%5.1f|%s", "2.25", 3) end), ok(function() return string.format("%d") end))
p("unpack", ok(function() return select("#", unpack({ 1, 2, 3 }, 2)) end), ok(function() return unpack({ 1, 2 }, -1, 0) end))
