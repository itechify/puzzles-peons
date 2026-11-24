-- Pushes fabricated events (shapes from docs/ARCHITECTURE.md) through the battle presentation for
-- the cases random play rarely reaches. Each log runs once played to the end and once skipped.
-- Usage (repo root): scripts/lua.sh tools/art/dev/fabricated.lua
local W = dofile("./tools/art/dev/wowstub.lua")
W.install(1920, 1080, 1)
local ns = {}
for line in io.lines("./PuzzlesPeons/PuzzlesPeons.toc") do
  line = line:gsub("\r", ""):gsub("%s+$", "")
  if line ~= "" and not line:find("^#") then
    assert(loadfile("./PuzzlesPeons/" .. line:gsub("\\", "/")))("PuzzlesPeons", ns)
  end
end
W.fire("ADDON_LOADED", "PuzzlesPeons")
local db = ns.db
ns.Game.chooseStarter(db, "peon")
db.profile.tutorial.drag = true
W.openDungeon(ns, db, "elwynn")
ns.Game.startRun(db, "elwynn", 5)
ns.UI.Open()
W.run(0.8)
local Battle = ns.Screens.battle
local S = Battle._state()
local run = db.run
local e1 = run.enemies[1]

local rerolled = ns.Board.copy(run.board)
for i = 1, 30 do rerolled.cells[i] = ns.Board.ORBS[(i % 6) + 1] end

local logs = {
  { name = "active: buff, cleanse, gravity, reroll",
    events = {
      { type = "active", slot = 1, skill = run.team[1].active, cd = 5, hp = run.hp, effects = {
        { kind = "buff", attr = "nature", atkMult = 1.5, turns = 2 },
        { kind = "cleanse", to = "heal", changed = { 1, 2, 3, 8 }, cured = true },
        { kind = "gravity", pct = 0.15, targets = { { enemy = 1, amount = 20, hp = e1.hp - 20 } } },
        { kind = "reroll", board = ns.Board.serialize(rerolled) },
        { kind = "cure", cured = true },
      } },
    } },
  { name = "combo shield, nullified hit, expiries",
    events = {
      { type = "enemyAction", enemy = 1, action = "comboShield", key = "blade_ward", text = "Blade Ward",
        status = { comboShield = { combos = 4, turns = 2 } }, hp = run.hp },
      { type = "intent", enemy = 1, intent = { action = "comboShield", text = "Blade Ward", combos = 4, turns = 2 }, cd = 2 },
      { type = "comboTotal", combos = 2, mult = 1.25 },
      { type = "attack", slot = 1, attr = "nature", raw = 100, targets = { { enemy = 1, amount = 0, hp = e1.hp, nullified = true } } },
      { type = "statusTick", what = "comboShield", expired = true, enemy = 1 },
      { type = "statusTick", what = "buff", expired = true, attr = "nature" },
      { type = "enemyStatus", enemy = 1, status = "threshold", action = "x" },
    } },
  { name = "multi-hit attack and a preemptive blight",
    events = {
      { type = "enemyAction", enemy = 1, action = "attack", key = "flurry", text = "Blade Flurry", hits = { 30, 30, 30 }, hp = run.hp - 90 },
      { type = "enemyAction", enemy = 1, action = "blight", key = "slag", text = "Molten Slag", changed = { 4, 9, 22 }, to = "blight", hp = run.hp - 90, preemptive = true },
    } },
}

local failures = 0
for _, log in ipairs(logs) do
  for _, mode in ipairs({ "played", "skipped" }) do
    local errs = {}
    local ok, err = xpcall(function()
      Battle._present(log.events)
      if mode == "skipped" then
        W.run(0.1)
        S.skip:Click()
      end
      local t = 0
      while S.busy and t < 30 do W.tick(1 / 60); t = t + 1 / 60 end
      W.run(0.5)
    end, debug.traceback)
    local cells = S.view:GetCells()
    local same = true
    for i = 1, 30 do if cells[i] ~= db.run.board.cells[i] then same = false end end
    local status = (ok and not S.busy and same) and "ok" or "FAIL"
    if status ~= "ok" then failures = failures + 1 end
    print(string.format("%-45s %-8s %s%s", log.name, mode, status, ok and "" or ("\n" .. tostring(err))))
  end
end
-- Sounds without PlaySoundFile (it is not in the generated API docs): kits must still resolve.
do
  local saved = PlaySoundFile
  PlaySoundFile = nil
  SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_FIRST_TRAIT = 54126
  SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_RANKUP = 54129
  for _, key in ipairs({ "swap", "combo", "pickup", "drop", "timerWarn", "victory" }) do
    local kind, id = ns.Sound.Resolve(key, 2)
    local ok = kind == "kit" and id ~= nil
    if not ok then failures = failures + 1 end
    print(string.format("sound %-10s without PlaySoundFile -> %s %s %s", key, tostring(kind), tostring(id), ok and "ok" or "FAIL"))
  end
  PlaySoundFile = saved
  local kind = ns.Sound.Resolve("swap")
  print("sound swap with PlaySoundFile -> " .. tostring(kind))
end

print(failures == 0 and "OK" or (failures .. " failed"))
os.exit(failures == 0 and 0 or 1)
