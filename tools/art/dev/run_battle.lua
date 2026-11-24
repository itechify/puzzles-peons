-- Headless battle-screen exercise on the fake WoW API (tools/art/dev/wowstub.lua).
-- Usage (repo root):
--   scripts/lua.sh tools/art/dev/run_battle.lua [uiScale] [windowScale] [seed] [parentFirst|childFirst] [full|reduced|minimal]
-- Loads every TOC file, starts an Elwynn run, then drives real drags with the cursor, plays the turn
-- presentations, and checks the invariants the battle screen promises:
--   * the held orb sits exactly under the cursor (any UI/window scale)
--   * the drag's path is what the cursor did, and the board after the turn equals db.run.board
--   * no OnUpdate runs when idle
--   * hide mid-drag (user: commit; combat: cancel+restore), hide mid-presentation, click-to-skip
local root = "."
local W = dofile(root .. "/tools/art/dev/wowstub.lua")

local uiScale = tonumber(arg[1]) or 0.64
local winScale = tonumber(arg[2]) or 1.3
local seed = tonumber(arg[3]) or 7
local hideOrder = arg[4] or "parentFirst"   -- or "childFirst": OnHide order is not documented
local animSetting = arg[5] or "full"
W.hideOrder = hideOrder
W.install(1920, 1080, uiScale)

local failures = 0
local function check(cond, msg)
  if not cond then
    failures = failures + 1
    print("CHECK FAILED: " .. msg)
  end
end

-- Load the addon in TOC order.
local ns = {}
local f = assert(io.open(root .. "/PuzzlesPeons/PuzzlesPeons.toc"))
for line in f:lines() do
  line = line:gsub("\r", ""):gsub("%s+$", "")
  if line ~= "" and not line:find("^#") then
    local path = root .. "/PuzzlesPeons/" .. line:gsub("\\", "/")
    local chunk, err = loadfile(path)
    if not chunk then error(err) end
    local ok, e = xpcall(function() chunk("PuzzlesPeons", ns) end, debug.traceback)
    if not ok then print("LOAD ERROR in " .. line .. ": " .. tostring(e)) end
  end
end
f:close()

W.fire("ADDON_LOADED", "PuzzlesPeons")
assert(ns.db, "db not loaded: " .. tostring(ns.loadError))
local db = ns.db
db.settings.anim = animSetting

local Game = ns.Game
local events, why = Game.chooseStarter(db, "murloc")
assert(not why, why)
W.openDungeon(ns, db, "elwynn")
local run, why2 = Game.startRun(db, "elwynn", seed)
assert(run, why2)

ns.UI.Open()
ns.UI.frame:SetScale(winScale)
W.tick(0.016)
check(ns.UI.current == "battle", "battle screen is current (got " .. tostring(ns.UI.current) .. ")")

local Battle = ns.Screens.battle
local S = Battle._state()
local view = S.view
local cs = 64

local function boardStr(cells)
  local t = {}
  for i = 1, 30 do t[i] = cells[i] and ns.Board.LETTER[cells[i]] or "." end
  return table.concat(t)
end

local function cellCenter(i)
  local c = (i - 1) % 6 + 1
  local r = math.floor((i - 1) / 6) + 1
  return (c - 0.5) * cs, (r - 0.5) * cs
end

-- Held orb's on-screen centre vs the cursor (both in screen units).
local function heldError(bx, by)
  local held = view.held
  if not held then return 0 end
  local r = W.rect(held)
  local hx, hy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
  -- Expected: cursor, clamped to the board by half a cell.
  local ex = math.max(cs / 2, math.min(6 * cs - cs / 2, bx))
  local ey = math.max(cs / 2, math.min(5 * cs - cs / 2, by))
  W.cursorAt(view.frame, ex, ey)
  local dx, dy = hx - W.cursorX, hy - W.cursorY
  W.cursorAt(view.frame, bx, by)
  return math.sqrt(dx * dx + dy * dy)
end

local maxHeldErr = 0
-- Drags along board-pixel waypoints; `steps` frames per segment. Returns the view's path.
local function drag(points, steps, release)
  steps = steps or 6
  W.cursorAt(view.frame, points[1][1], points[1][2])
  W.mouseDown = true
  view.frame:GetScript("OnMouseDown")(view.frame, "LeftButton")
  W.tick(1 / 60)
  local path
  for k = 2, #points do
    local x0, y0 = points[k - 1][1], points[k - 1][2]
    local x1, y1 = points[k][1], points[k][2]
    for s = 1, steps do
      local fx, fy = x0 + (x1 - x0) * s / steps, y0 + (y1 - y0) * s / steps
      W.cursorAt(view.frame, fx, fy)
      W.tick(1 / 60)
      if view.tracker then path = view.tracker.path end
      local e = heldError(fx, fy)
      if e > maxHeldErr then maxHeldErr = e end
    end
  end
  local copy = {}
  for k, v in ipairs(path or {}) do copy[k] = v end
  if release ~= false then
    W.mouseDown = false
    local up = view.frame:GetScript("OnMouseUp")
    if up then up(view.frame, "LeftButton") end
    W.tick(1 / 60)
  end
  return copy
end

local presentTimes = {}
local function waitIdle(limit)
  local t = 0
  local was = S.busy
  while S.busy and t < (limit or 30) do
    W.tick(1 / 60)
    t = t + 1 / 60
  end
  if was then presentTimes[#presentTimes + 1] = t end
  W.run(0.5)
  return not S.busy
end

local function viewMatchesRun(label)
  if not db.run then return end
  local a, b = boardStr(view:GetCells()), boardStr(db.run.board.cells)
  check(a == b, label .. ": view board " .. a .. " ~= run board " .. b)
  -- Every cell has exactly one visible sprite at its centre.
  for i = 1, 30 do
    local orb = view.orbs[i]
    check(orb ~= nil and orb:IsShown(), label .. ": cell " .. i .. " has a sprite")
    if orb then
      local x, y = cellCenter(i)
      check(math.abs(orb.x - x) < 0.01 and math.abs(orb.y - y) < 0.01, label .. ": sprite " .. i .. " at its cell")
      check(orb.type == view.cells[i], label .. ": sprite " .. i .. " type")
    end
  end
end

local function idleUpdates(label)
  local n, names = W.activeUpdates()
  check(n == 0, label .. ": " .. n .. " OnUpdate scripts running while idle: " .. table.concat(names, ","))
end

------------------------------------------------------------------------ 0. model fallbacks
do
  local m = ns.Models.Create(UIParent, 120, 120)
  m:SetCreature("kobold_vermin")         -- snake_case key resolves to AssetIds.creatures.koboldVermin
  W.run(0.2)
  if animSetting == "minimal" then
    check(m:IsPortrait(), "minimal animations use the portrait")
  else
    check(not m:IsPortrait(), "a known display loads as a model")
  end
  W.badDisplay = 617
  m:SetCreature("murloc")                -- display 617 never reports loaded in the stub
  W.run(2.0)
  check(m:IsPortrait(), "a model that never loads falls back to the portrait")
  W.badDisplay = nil
  m:SetCreature("no_such_creature", "Interface\Icons\INV_Misc_QuestionMark")
  check(m:IsPortrait(), "an unknown asset uses the portrait")
  m:PlayAnim("Attack1H"); m:Flash(1, 0, 0); m:SetDead(true); m:SetAlpha(0.5)
  W.run(1.5)
  m:Hide()
end

------------------------------------------------------------------------ 1. tutorial move
check(view.guideActive, "tutorial guide is shown on the first turn")
local tut = ns.Dungeons.elwynn.tutorial
local pts = {}
for _, i in ipairs(tut.path) do local x, y = cellCenter(i); pts[#pts + 1] = { x, y } end
local p = drag(pts, 8)
check(table.concat(p, ",") == table.concat(tut.path, ","), "tutorial drag path " .. table.concat(p, ",") .. " == " .. table.concat(tut.path, ","))
check(S.busy, "presentation runs after the move")
local done = waitIdle()
check(done, "presentation finished")
viewMatchesRun("after tutorial move")
idleUpdates("after tutorial move")

------------------------------------------------------------------------ 2. a fast flick across the board in few frames
if db.run then
  local x0, y0 = cellCenter(25)
  local x1, y1 = cellCenter(6)
  local path = drag({ { x0, y0 }, { x1, y1 } }, 3)
  local b = ns.Board.new(6, 5)
  for k = 2, #path do check(ns.Board.adjacent(b, path[k - 1], path[k]), "flick step adjacent") end
  check(#path >= 6, "flick produced a full path (" .. #path .. " cells)")
  waitIdle()
  viewMatchesRun("after flick")
end

------------------------------------------------------------------------ 3. drag far outside the board: clamps, continues
if db.run then
  local x0, y0 = cellCenter(8)
  drag({ { x0, y0 }, { -200, y0 }, { -200, -300 }, { 900, -300 } }, 6)
  waitIdle()
  viewMatchesRun("after out-of-board drag")
end

------------------------------------------------------------------------ 4. release without swapping: no turn
if db.run then
  local turn = db.run.turn
  local x0, y0 = cellCenter(15)
  drag({ { x0, y0 }, { x0 + 5, y0 + 5 } }, 4)
  check(db.run.turn == turn, "no-swap release passes no turn")
  check(not S.busy, "no presentation after a cancelled pickup")
  W.run(0.2) -- the dropped orb settles back into its cell
  viewMatchesRun("after cancelled pickup")
end

------------------------------------------------------------------------ 5. combat hide mid-drag: cancel and restore
if db.run then
  local turn = db.run.turn
  local before = boardStr(db.run.board.cells)
  local x0, y0 = cellCenter(14)
  local x1, y1 = cellCenter(16)
  drag({ { x0, y0 }, { x1, y1 } }, 6, false)
  check(view:IsDragging(), "dragging before combat")
  ns.UI.hideReason = "combat"
  ns.UI.Close()
  W.mouseDown = false
  W.run(0.2)
  check(db.run.turn == turn, "combat hide passes no turn")
  check(boardStr(db.run.board.cells) == before, "combat hide leaves the saved board")
  idleUpdates("hidden after combat")
  ns.UI.Open()
  W.run(0.6)
  check(boardStr(view:GetCells()) == before, "board restored after combat")
  viewMatchesRun("after combat reopen")
end

------------------------------------------------------------------------ 6. Esc mid-drag after a swap: the move is committed
if db.run then
  local turn = db.run.turn
  local x0, y0 = cellCenter(20)
  local x1, y1 = cellCenter(21)
  local x2, y2 = cellCenter(27)
  drag({ { x0, y0 }, { x1, y1 }, { x2, y2 } }, 6, false)
  ns.UI.Close()   -- Esc: the shell sets hideReason = "user"
  W.mouseDown = false
  W.run(0.2)
  check((db.run == nil) or db.run.turn == turn + 1, "Esc after swaps commits the move")
  ns.UI.Open()
  W.run(0.6)
  viewMatchesRun("after Esc commit")
end

------------------------------------------------------------------------ 7. hide mid-presentation, and skip by click
if db.run then
  local x0, y0 = cellCenter(1)
  local x1, y1 = cellCenter(30)
  drag({ { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } }, 10)
  W.run(0.3)
  ns.UI.Close()
  W.run(0.1)
  idleUpdates("hidden mid-presentation")
  ns.UI.Open()
  W.run(0.6)
  viewMatchesRun("after hide mid-presentation")
end
if db.run and ns.UI.current == "battle" then
  local x0, y0 = cellCenter(7)
  local x1, y1 = cellCenter(12)
  drag({ { x0, y0 }, { x1, y1 }, { x1, y1 + 64 }, { x0, y1 + 64 } }, 8)
  W.run(0.2)
  if S.busy then S.skip:Click() end
  W.run(0.3)
  check(not S.busy, "click skips the presentation")
  viewMatchesRun("after skip")
end

------------------------------------------------------------------------ 8. play on until the run ends
local rngState = seed
local function rnd(n)
  rngState = (rngState * 16807) % 2147483647
  return rngState % n + 1
end
local turns = 0
while db.run and turns < 60 and ns.UI.current == "battle" do
  turns = turns + 1
  -- Click a ready active sometimes (twice: arm + confirm).
  for slot = 1, 5 do
    local m = db.run and db.run.team[slot]
    if m and (m.cd or 1) <= 0 and (m.bound or 0) <= 0 and rnd(3) == 1 then
      S.cards[slot]:Click()
      S.cards[slot]:Click()
      waitIdle()
      viewMatchesRun("after active " .. slot)
      break
    end
  end
  if not db.run or ns.UI.current ~= "battle" then break end
  -- A wandering path of 4-10 waypoints.
  local start = rnd(30)
  local x, y = cellCenter(start)
  local wps = { { x, y } }
  for _ = 1, 3 + rnd(7) do
    x = math.max(10, math.min(374, x + (rnd(5) - 3) * 40))
    y = math.max(10, math.min(310, y + (rnd(5) - 3) * 40))
    wps[#wps + 1] = { x, y }
  end
  if rnd(4) == 1 then S.slots[1]:Click() end
  drag(wps, 4)
  waitIdle()
  viewMatchesRun("turn " .. turns)
  if db.run then idleUpdates("turn " .. turns) end
end
print(string.format("played %d extra turns; run %s; screen %s; lastResult %s", turns,
  db.run and "in progress" or "ended", tostring(ns.UI.current), db.lastResult and db.lastResult.result or "nil"))

if #presentTimes > 0 then
  local sum, mx = 0, 0
  for _, t in ipairs(presentTimes) do sum = sum + t; if t > mx then mx = t end end
  print(string.format("presentations: %d, mean %.2f s, max %.2f s", #presentTimes, sum / #presentTimes, mx))
end
print(string.format("max held-orb offset from cursor: %.4f screen units (uiScale %.2f, window %.2f)", maxHeldErr, uiScale, winScale))
check(maxHeldErr < 0.01, "held orb follows the cursor exactly")

local unknown = {}
for k in pairs(W.unknown) do unknown[#unknown + 1] = k end
table.sort(unknown)
if #unknown > 0 then print("methods not modelled by the stub (review): " .. table.concat(unknown, ", ")) end
print(string.format("sounds played: %d", #W.sounds))
print(failures == 0 and "OK" or (failures .. " checks failed"))
os.exit(failures == 0 and 0 or 1)
