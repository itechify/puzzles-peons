-- Dependency-free test runner. Usage: lua5.1 tests/run.lua tests/a_test.lua tests/b_test.lua ...
-- Each test file is called with (T, ns): T registers tests and asserts, ns is a freshly loaded core.
local root = (arg[0]:gsub("[/\\]?tests[/\\]run%.lua$", ""))
if root == "" then root = "." end
local loadCore = assert(loadfile(root .. "/tests/loader.lua"))(root)

local T = {}
local results = { passed = 0, failed = 0, failures = {} }
local current

function T.test(name, fn) table.insert(current, { name = name, fn = fn }) end

local function show(v)
  if type(v) == "string" then return string.format("%q", v) end
  if type(v) == "table" then
    local parts = {}
    for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. show(x) end
    table.sort(parts)
    return "{" .. table.concat(parts, ", ") .. "}"
  end
  return tostring(v)
end
T.show = show

local function deepEqual(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  for k, v in pairs(a) do if not deepEqual(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

function T.ok(v, msg) if not v then error(msg or "expected a truthy value", 2) end end
function T.eq(actual, expected, msg)
  if not deepEqual(actual, expected) then
    error(string.format("%sexpected %s, got %s", msg and (msg .. ": ") or "", show(expected), show(actual)), 2)
  end
end
function T.near(actual, expected, tol, msg)
  tol = tol or 1e-6
  if type(actual) ~= "number" or math.abs(actual - expected) > tol then
    error(string.format("%sexpected %s +/- %s, got %s", msg and (msg .. ": ") or "", show(expected), show(tol), show(actual)), 2)
  end
end
function T.raises(fn, pattern)
  local ok, err = pcall(fn)
  if ok then error("expected an error", 2) end
  if pattern and not tostring(err):find(pattern) then error("error " .. show(tostring(err)) .. " does not match " .. show(pattern), 2) end
end
T.loadCore = loadCore
-- Awakening unlocks (#54): a new creature starts with its awakenings locked. A test about another system that
-- means "today's team" (every awakening on) unlocks them all first: nil = fully unlocked.
function T.awakenAll(p)
  for _, e in pairs(p.collection) do e.awoken = nil end
  return p
end
-- Stages (#64): a dungeon's main stage opens once its lead-up stages are cleared. A test about another system that
-- plays a dungeon "as it was" (its main stage) clears every lead-up stage first. Only the stage records are written:
-- the dungeons' own clears, unlocks and first clears are untouched. A dungeon with no entry yet gets a locked one.
function T.openStages(p)
  for _, key in ipairs(p and T.ns.DungeonOrder or {}) do
    if #T.ns.Stages.list(key) > 1 then
      local prog = p.dungeons[key]
      if type(prog) ~= "table" then prog = { clears = 0 }; p.dungeons[key] = prog end
      T.ns.Stages.markCleared(prog, key)
    end
  end
  return p
end
-- A reward list without the Idols of Awakening every victory may drop (#54), for tests about other drops.
function T.noIdols(list)
  local out = {}
  for _, k in ipairs(list or {}) do if k ~= "idol_of_awakening" then out[#out + 1] = k end end
  return out
end

for i = 1, #arg do
  local path = arg[i]
  current = {}
  local chunk, err = loadfile(path)
  if not chunk then
    results.failed = results.failed + 1
    table.insert(results.failures, path .. ": " .. tostring(err))
  else
    -- T.ns: this file's namespace, for helpers such as T.openStages (each file loads its own).
    local ok, loadErr = xpcall(function() T.ns = loadCore(); chunk(T, T.ns) end, debug.traceback)
    if not ok then
      results.failed = results.failed + 1
      table.insert(results.failures, path .. ": " .. tostring(loadErr))
    end
    for _, t in ipairs(current) do
      local passed, failure = xpcall(t.fn, debug.traceback)
      if passed then
        results.passed = results.passed + 1
      else
        results.failed = results.failed + 1
        table.insert(results.failures, path .. " :: " .. t.name .. "\n    " .. tostring(failure):gsub("\n", "\n    "))
      end
    end
  end
end

for _, f in ipairs(results.failures) do print("FAIL " .. f) end
print(string.format("%d passed, %d failed", results.passed, results.failed))
os.exit(results.failed == 0 and 0 or 1)
