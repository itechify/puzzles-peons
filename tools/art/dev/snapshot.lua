-- Dumps battle-screen snapshots at interesting moments for tools/art/dev/render.py.
-- Usage (repo root): scripts/lua.sh tools/art/dev/snapshot.lua <outdir>
-- then:              python -I tools/art/dev/render.py <outdir>/<name>.tsv <outdir>/<name>.png <window rect>
local W = dofile("./tools/art/dev/wowstub.lua")
local outdir = arg[1] or "_scratch/snap"
W.install(1920, 1080, 1.0)

local ns = {}
for line in io.lines("./PuzzlesPeons/PuzzlesPeons.toc") do
  line = line:gsub("\r", ""):gsub("%s+$", "")
  if line ~= "" and not line:find("^#") then
    local chunk = assert(loadfile("./PuzzlesPeons/" .. line:gsub("\\", "/")))
    chunk("PuzzlesPeons", ns)
  end
end
W.fire("ADDON_LOADED", "PuzzlesPeons")
local db = ns.db
ns.Game.chooseStarter(db, "murloc")
W.openDungeon(ns, db, "elwynn")
ns.Game.startRun(db, "elwynn", 7)
ns.UI.Open()
ns.UI.frame:SetScale(1)
W.run(1.0)

local S = ns.Screens.battle._state()
local view = S.view
local function cellCenter(i)
  local c = (i - 1) % 6 + 1
  local r = math.floor((i - 1) / 6) + 1
  return (c - 0.5) * 64, (r - 0.5) * 64
end

local shots = {}
local function shot(name)
  W.dump(outdir .. "/" .. name .. ".tsv")
  shots[#shots + 1] = name
end

-- Window rect for the renderer.
local r = W.rect(ns.UI.frame)
local f = io.open(outdir .. "/window.txt", "w")
f:write(string.format("%.2f %.2f %.2f %.2f\n", r[1], r[2], r[3], r[4]))
f:close()

shot("01_idle_tutorial")

-- Mid-drag along the tutorial path, paused between cells 7 and 1.
local tut = ns.Dungeons.elwynn.tutorial
local x, y = cellCenter(tut.path[1])
W.cursorAt(view.frame, x, y)
W.mouseDown = true
view.frame:GetScript("OnMouseDown")(view.frame, "LeftButton")
W.tick(1 / 60)
shot("02_pickup")
local x2, y2 = cellCenter(tut.path[2])
for s = 1, 8 do
  W.cursorAt(view.frame, x + (x2 - x) * s / 8, y + (y2 - y) * s / 8)
  W.tick(1 / 60)
end
local x3, y3 = cellCenter(tut.path[3])
W.cursorAt(view.frame, x2 + 20, (y2 + y3) / 2 + 6)
W.tick(1 / 60)
W.run(0.03)
shot("03_dragging")
W.cursorAt(view.frame, x3, y3)
W.run(4.1)
shot("04_timer_low")
W.mouseDown = false
view.frame:GetScript("OnMouseUp")(view.frame, "LeftButton")
-- Presentation frames.
for k, t in ipairs({ 0.12, 0.3, 0.6, 0.9, 1.3, 1.7, 2.2, 2.8 }) do
  local now = W.time
  while W.time < now + (t - (k > 1 and ({ 0.12, 0.3, 0.6, 0.9, 1.3, 1.7, 2.2, 2.8 })[k - 1] or 0)) do W.tick(1 / 60) end
  shot(string.format("%02d_present_%.2f", 4 + k, t))
end
W.run(6)
shot("20_after_turn")

local list = io.open(outdir .. "/shots.txt", "w")
list:write(table.concat(shots, "\n") .. "\n")
list:close()
print("shots: " .. #shots)
