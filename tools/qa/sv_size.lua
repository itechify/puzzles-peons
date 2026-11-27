-- #122 (1.0 audit, finding 9): how big the SavedVariables file gets after months of play.
-- Runs the economy model (tools/qa/review78_economy.lua, the real Game.* commits and the balance sim's bot) and, at the end
-- of the sessions that reach AT hours of play, measures `db` written in WoW's SavedVariables format: the collection
-- count, the spare copies (owned creatures beyond one per evolution line), the bytes, the biggest parts of the profile,
-- and how long Lua takes to load the text back (a stand-in for the /reload cost).
-- Usage: bash scripts/lua.sh tools/qa/sv_size.lua [plan=45x1] [policy=model] [starter=kobold] [seed=1]
--   plan    the model's "<days>x<hours>" plan (one session a day)
--   policy  "model": the model's player, who releases spare copies at the end of every session;
--           "keep":  the same player who never releases (Game.releaseCreatures refuses). An upper bound: the run
--                    plays out differently from there (no release rewards), so it is not the same player's save.
-- Env: AT (hours to measure, default "10,20,45"), DUMP (a directory: writes each measured save there as
--   sv_<policy>_<plan>_h<hours>.lua). The model's own env knobs (TURN_S, RUN_S, SAMPLES, ...) pass through.
-- The model's output is captured; its "hour N" lines for the measured hours are echoed for a cross-check of the counts.
local unpack = unpack or table.unpack
local root = (arg and arg[0] or ""):gsub("[/\\]?tools[/\\]qa[/\\]sv_size%.lua$", "")
if root == "" then root = "." end

local PLAN = arg[1] or "45x1"
local POLICY = arg[2] or "model"
local STARTER = arg[3] or "kobold"
local SEED = arg[4] or "1"
assert(POLICY == "model" or POLICY == "keep", "policy is model or keep")
local days, perDay = PLAN:match("^(%d+)x([%d%.]+)$")
days, perDay = tonumber(days), tonumber(perDay)
assert(days and perDay, "plan is <days>x<hours>")
local AT = {}
for h in (os.getenv("AT") or "10,20,45"):gmatch("%d+") do AT[#AT + 1] = tonumber(h) end
local DUMP = os.getenv("DUMP")

------------------------------------------------------------------------ WoW's SavedVariables format
-- As the client writes it: tabs, ["key"] = value, and the array part as values with a "-- [n]" comment.

local function writeValue(v, indent, out)
  local t = type(v)
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2 ^ 53 then out[#out + 1] = string.format("%d", v)
    else out[#out + 1] = string.format("%.14g", v) end
  elseif t == "string" then
    out[#out + 1] = string.format("%q", v):gsub("\\\n", "\\n")
  elseif t == "boolean" then
    out[#out + 1] = v and "true" or "false"
  elseif t == "table" then
    out[#out + 1] = "{\n"
    local inner = indent .. "\t"
    local n = #v
    for i = 1, n do
      out[#out + 1] = inner
      writeValue(v[i], inner, out)
      out[#out + 1] = string.format(", -- [%d]\n", i)
    end
    local keys = {}
    for k in pairs(v) do
      if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) then keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b)
      if type(a) == type(b) then return a < b end
      return type(a) == "number"
    end)
    for _, k in ipairs(keys) do
      out[#out + 1] = inner .. "["
      writeValue(k, "", out)
      out[#out + 1] = "] = "
      writeValue(v[k], inner, out)
      out[#out + 1] = ",\n"
    end
    out[#out + 1] = indent .. "}"
  else
    out[#out + 1] = "nil"
  end
end

local function savedVariables(db)
  local out = { "\nPuzzlesPeonsDB = " }
  writeValue(db, "", out)
  out[#out + 1] = "\n"
  return table.concat(out)
end

local function sizeOf(v)
  local out = {}
  writeValue(v, "", out)
  return #table.concat(out)
end

local function deepEqual(a, b)
  if a == b then return true end
  if type(a) == "number" and type(b) == "number" then return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(a)) end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  for k, x in pairs(a) do if type(x) ~= "function" and not deepEqual(x, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

------------------------------------------------------------------------ one measurement

local rows = {}
local beforeRelease = 0 -- the collection count when the last session's releases started (the model policy's peak)

local function kb(n) return string.format("%.1f KB", n / 1024) end

local function measure(ns, db, hours)
  local p = db.profile
  local owned, lines = 0, {}
  for _, e in pairs(p.collection) do
    owned = owned + 1
    local line = ns.Profile.lineRoot(e.key)
    lines[line] = (lines[line] or 0) + 1
  end
  local nLines, biggestLine, biggestN = 0, nil, 0
  for line, n in pairs(lines) do
    nLines = nLines + 1
    if n > biggestN or (n == biggestN and line < biggestLine) then biggestLine, biggestN = line, n end
  end
  local text = savedVariables(db)
  -- Round trip: the text loads back to the same table. The load time stands in for the /reload cost.
  local t0 = os.clock()
  local chunk = assert(loadstring(text))
  local env = {}
  setfenv(chunk, env)
  chunk()
  local loadMs = (os.clock() - t0) * 1000
  assert(deepEqual(db, env.PuzzlesPeonsDB), "the SavedVariables text does not load back to the same table")
  local parts = {}
  for k, v in pairs(p) do parts[#parts + 1] = { key = tostring(k), bytes = sizeOf(v) } end
  table.sort(parts, function(a, b) return a.bytes > b.bytes end)
  local top = {}
  for i = 1, math.min(5, #parts) do top[i] = string.format("%s %s", parts[i].key, kb(parts[i].bytes)) end
  rows[#rows + 1] = {
    hours = hours, owned = owned, peak = math.max(owned, beforeRelease), lines = nLines, spares = owned - nLines, biggestLine = biggestLine, biggestN = biggestN,
    bytes = #text, collection = sizeOf(p.collection), loadMs = loadMs, top = table.concat(top, ", "),
  }
  if DUMP then
    local f = assert(io.open(string.format("%s/sv_%s_%s_h%d.lua", DUMP, POLICY, PLAN, hours), "w"))
    f:write(text)
    f:close()
  end
end

------------------------------------------------------------------------ the model, hooked

-- The model builds its own namespace from tests/loader.lua; the hook patches that namespace before the model runs:
-- a measurement after the session that reaches each AT hour (Rank.logout ends every session, after the releases),
-- and, for policy "keep", no releases.
local function patch(ns)
  local release = ns.Game.releaseCreatures
  ns.Game.releaseCreatures = function(db, ...)
    local n = 0
    for _ in pairs(db.profile.collection) do n = n + 1 end
    beforeRelease = n
    if POLICY == "keep" then return false, "keep" end
    return release(db, ...)
  end
  local logout, session, done = ns.Rank.logout, 0, {}
  ns.Rank.logout = function(db, now, ...)
    local r = { logout(db, now, ...) }
    session = session + 1
    if POLICY == "keep" then beforeRelease = 0 end
    for _, h in ipairs(AT) do
      if not done[h] and session * perDay >= h then done[h] = true; measure(ns, db, h) end
    end
    return unpack(r)
  end
end

local realLoadfile = loadfile
loadfile = function(path, ...)
  local chunk, err = realLoadfile(path, ...)
  if chunk and tostring(path):match("tests[/\\]loader%.lua$") then
    return function(...)
      local make = chunk(...)
      return function(...)
        local ns = make(...)
        patch(ns)
        return ns
      end
    end
  end
  return chunk, err
end

local captured = {}
local realPrint = print
print = function(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
  captured[#captured + 1] = table.concat(parts, "\t")
end
local modelPath = root .. "/tools/qa/review78_economy.lua"
arg = { [0] = modelPath, STARTER, PLAN, SEED }
local ok, err = pcall(assert(realLoadfile(modelPath)))
print, loadfile = realPrint, realLoadfile
if not ok then
  for i = math.max(1, #captured - 20), #captured do print(captured[i]) end
  error(err, 0)
end

------------------------------------------------------------------------ the report

print(string.format("== save size: %s squad, plan %s, seed %s, policy %s", STARTER, PLAN, SEED, POLICY))
print("owned: creatures saved; peak: before that session's releases; spares: owned beyond one per evolution line")
print(string.format("%-6s %6s %6s %6s %6s %10s %12s %9s  %s", "hours", "owned", "peak", "lines", "spares", "save", "collection",
  "load", "biggest line"))
for _, r in ipairs(rows) do
  print(string.format("%-6d %6d %6d %6d %6d %10s %12s %7.1fms  %s x%d", r.hours, r.owned, r.peak, r.lines, r.spares, kb(r.bytes),
    kb(r.collection), r.loadMs, r.biggestLine or "-", r.biggestN))
end
for _, r in ipairs(rows) do print(string.format("  biggest parts at %d h: %s", r.hours, r.top)) end
for _, r in ipairs(rows) do
  if r.owned > 1000 then print(string.format("NOTE: the collection passes 1,000 entries (%d at %d h)", r.owned, r.hours)) end
end
local want = {}
for _, h in ipairs(AT) do want[string.format("hour %d", h)] = true end
print("the model's own lines for those hours (owned should match the table, give or take the session's last runs):")
for _, line in ipairs(captured) do
  local label = line:match("^(hour %d+)%s")
  if label and want[label] then print("  " .. line) end
end
