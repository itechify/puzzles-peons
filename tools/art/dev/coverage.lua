-- Event-coverage run for the battle screen on the fake WoW API.
-- Usage (repo root): scripts/lua.sh tools/art/dev/coverage.lua <starter> <dungeon> <level> <seed>
-- Plays a whole run (random drags, actives as soon as they are ready) and prints, one per line,
-- "seen <kind> <name>" for every event type, active effect kind and enemy action presented, plus
-- CHECK FAILED lines when the board after a turn differs from db.run.board.
local W = dofile("./tools/art/dev/wowstub.lua")
local starter, dungeon = arg[1] or "murloc", arg[2] or "elwynn"
local level, seed = tonumber(arg[3]) or 1, tonumber(arg[4]) or 1
W.install(1920, 1080, 0.9)

local ns = {}
for line in io.lines("./PuzzlesPeons/PuzzlesPeons.toc") do
  line = line:gsub("\r", ""):gsub("%s+$", "")
  if line ~= "" and not line:find("^#") then
    assert(loadfile("./PuzzlesPeons/" .. line:gsub("\\", "/")))("PuzzlesPeons", ns)
  end
end
W.fire("ADDON_LOADED", "PuzzlesPeons")
local db = ns.db
local failures = 0
local function check(c, msg) if not c then failures = failures + 1; print("CHECK FAILED: " .. msg) end end

local seen = {}
local function tally(events)
  for _, ev in ipairs(events or {}) do
    seen["event " .. ev.type] = true
    if ev.type == "enemyAction" then seen["action " .. tostring(ev.action)] = true end
    if ev.type == "active" then
      for _, e in ipairs(ev.effects or {}) do seen["effect " .. tostring(e.kind)] = true end
    end
    if ev.type == "statusTick" then seen["tick " .. tostring(ev.what)] = true end
    if ev.type == "attack" then
      for _, t in ipairs(ev.targets or {}) do
        if t.absorbed then seen["hit absorbed"] = true end
        if t.nullified then seen["hit nullified"] = true end
        if t.mult then seen["hit " .. t.mult] = true end
      end
      if ev.mass then seen["hit mass"] = true end
    end
  end
end
local submit, use = ns.Game.submitMove, ns.Game.useActive
ns.Game.submitMove = function(...) local ev, r = submit(...); tally(ev); return ev, r end
ns.Game.useActive = function(...) local ok, ev = use(...); if ok then tally(ev) end; return ok, ev end

ns.Game.chooseStarter(db, starter)
db.profile.tutorial.drag = true
for key in pairs(ns.Dungeons) do
  db.profile.dungeons[key] = db.profile.dungeons[key] or { clears = 0 }
  db.profile.dungeons[key].unlocked = true
end
for _, e in pairs(db.profile.collection) do
  e.level = math.min(level, ns.Progression.maxLevel(e.key))
end
W.openDungeon(ns, db, dungeon)
local run, why = ns.Game.startRun(db, dungeon, seed)
assert(run, why)
ns.UI.Open()
W.run(0.8)
local S = ns.Screens.battle._state()
local view = S.view

local function cellCenter(i)
  return ((i - 1) % 6 + 0.5) * 64, (math.floor((i - 1) / 6) + 0.5) * 64
end
local function drag(points)
  W.cursorAt(view.frame, points[1][1], points[1][2])
  W.mouseDown = true
  view.frame:GetScript("OnMouseDown")(view.frame, "LeftButton")
  W.tick(1 / 60)
  for k = 2, #points do
    for s = 1, 4 do
      local x = points[k - 1][1] + (points[k][1] - points[k - 1][1]) * s / 4
      local y = points[k - 1][2] + (points[k][2] - points[k - 1][2]) * s / 4
      W.cursorAt(view.frame, x, y)
      W.tick(1 / 60)
    end
  end
  W.mouseDown = false
  view.frame:GetScript("OnMouseUp")(view.frame, "LeftButton")
  W.tick(1 / 60)
end
local function waitIdle()
  local t = 0
  while S.busy and t < 40 do W.tick(1 / 30); t = t + 1 / 30 end
  W.run(0.3)
end
local function boardStr(c)
  local t = {}
  for i = 1, 30 do t[i] = c[i] and ns.Board.LETTER[c[i]] or "." end
  return table.concat(t)
end
local function verify(label)
  if not db.run or ns.UI.current ~= "battle" then return end
  check(boardStr(view:GetCells()) == boardStr(db.run.board.cells), label .. ": board matches the run")
  check(not S.busy, label .. ": idle")
end

local st = seed
local function rnd(n) st = (st * 16807) % 2147483647; return st % n + 1 end
local turns = 0
while db.run and ns.UI.current == "battle" and turns < 90 do
  turns = turns + 1
  for slot = 1, 5 do
    local m = db.run and db.run.team[slot]
    if m and (m.cd or 1) <= 0 and (m.bound or 0) <= 0 then
      S.cards[slot]:Click()
      S.cards[slot]:Click()
      waitIdle()
      verify("active " .. slot)
    end
  end
  if not db.run or ns.UI.current ~= "battle" then break end
  local x, y = cellCenter(rnd(30))
  local pts = { { x, y } }
  for _ = 1, 4 + rnd(8) do
    x = math.max(10, math.min(374, x + (rnd(5) - 3) * 48))
    y = math.max(10, math.min(310, y + (rnd(5) - 3) * 48))
    pts[#pts + 1] = { x, y }
  end
  drag(pts)
  waitIdle()
  verify("turn " .. turns)
end

local keys = {}
for k in pairs(seen) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do print("seen " .. k) end
print(string.format("RESULT %s %s lv%d seed%d: %d turns, %s, floor %s", starter, dungeon, level, seed, turns,
  db.lastResult and db.lastResult.result or "running", db.lastResult and tostring(db.lastResult.floor) or "?"))
os.exit(failures == 0 and 0 or 1)
