-- Tutorial floor (Revision 3) per starter squad and play style, through the real Game.* path: the
-- scripted first move, then idle / novice / middle / greedy bots (random paths, best of 0 / 4 / 12 / 40
-- by combo count). Usage: bash scripts/lua.sh tools/sim/tutorial.lua [seeds] [leftHp rightHp]
-- Columns: clr1/clr2 = floor 1 cleared on move 1/2 (no hint 3), len2-3 = ended on move 3, len4+ = later,
-- hit2 = the right enemy hit on move 2, hint3 = still on floor 1 after move 2, minHp = lowest team HP
-- on floor 1 (12 moves max), hpAfter8 = lowest HP after 8 moves still on floor 1.
local root = (arg and arg[0] or ""):gsub("[/\]?tools[/\]sim[/\]tutorial%.lua$", "")
if root == "" then root = "." end
local loadCore = assert(loadfile(root .. "/tests/loader.lua"))(root)
local ns = loadCore()
local Board, RNG, Game = ns.Board, ns.RNG, ns.Game
local tut = ns.Dungeons.elwynn.tutorial
local SEEDS = tonumber(arg and arg[1]) or 300
if arg[2] then tut.leftHp = tonumber(arg[2]); tut.rightHp = tonumber(arg[3]) end
print("leftHp", tut.leftHp, "rightHp", tut.rightHp)
local DIRS = { { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 } }
local function randomPath(b, rng, maxLen)
  local cur = rng:int(1, 30); local path = { cur }; local prev
  for _ = 1, rng:int(3, maxLen) do
    local c, r = Board.cr(b, cur); local opts = {}
    for _, d in ipairs(DIRS) do local nc, nr = c + d[1], r + d[2]
      if Board.inBounds(b, nc, nr) then local j = Board.idx(b, nc, nr); if j ~= prev then opts[#opts+1] = j end end end
    local nxt = opts[rng:int(1, #opts)]; path[#path+1] = nxt; prev, cur = cur, nxt
  end
  return path
end
local function pick(run, rng, n)
  if n == 0 then return { 1, 2, 1 } end
  local bp, bs
  for _ = 1, n do
    local p = randomPath(run.board, rng, 10)
    local b = Board.copy(run.board); Board.applyPath(b, p)
    local res = Board.resolve(b, rng, { noSkyfall = true })
    local s = #res.combos
    if not bs or s > bs then bp, bs = p, s end
  end
  return bp
end
print(string.format("%-7s %-7s %6s %6s %6s %6s %6s %6s %6s %8s", "starter", "style", "clr1", "clr2", "len2-3", "len4+", "hit2", "hint3", "minHp", "hpAfter8"))
for _, st in ipairs({ "murloc", "kobold", "peon" }) do
  for _, style in ipairs({ { "idle", 0 }, { "novice", 4 }, { "middle", 12 }, { "greedy", 40 } }) do
    local clr1, clr2, mid, long, hit2, hint3, minHp, after8 = 0, 0, 0, 0, 0, 0, 1, {}
    local hpRange
    for seed = 1, SEEDS do
      local db = Game.init(nil); Game.chooseStarter(db, st)
      Game.startRun(db, "elwynn", seed * 7919, { stage = "northshire" }) -- #64: the tutorial is Elwynn's first stage
      local run = db.run
      if seed == 1 then hpRange = string.format("hp %d/%d", run.enemies[1].maxHp, run.enemies[2].maxHp) end
      local rng = RNG.new(seed * 31 + 7)
      local moves, lowest = 0, 1
      local hitOn2 = false
      while db.run and db.run.floor == 1 and moves < 12 do
        local path = moves == 0 and tut.path or pick(db.run, rng, style[2])
        local evs = Game.submitMove(db, path)
        moves = moves + 1
        for _, ev in ipairs(evs) do
          if ev.type == "enemyAction" and moves == 2 and ev.hits then hitOn2 = true end
        end
        if db.run and db.run.floor == 1 then
          lowest = math.min(lowest, db.run.hp / db.run.maxHp)
          if moves == 2 then hint3 = hint3 + 1 end
          if moves == 8 then after8[#after8 + 1] = db.run.hp / db.run.maxHp end
        end
        if not db.run then lowest = 0 end
      end
      if moves == 1 then clr1 = clr1 + 1 elseif moves == 2 then clr2 = clr2 + 1
      elseif moves <= 3 then mid = mid + 1 else long = long + 1 end
      if hitOn2 then hit2 = hit2 + 1 end
      if lowest < minHp then minHp = lowest end
    end
    table.sort(after8)
    local a8 = #after8 > 0 and string.format("%d%%", math.floor(after8[1] * 100)) or "-"
    local function pc(n) return string.format("%d%%", math.floor(n / SEEDS * 100 + 0.5)) end
    print(string.format("%-7s %-7s %6s %6s %6s %6s %6s %6s %5d%% %8s  %s", st, style[1], pc(clr1), pc(clr2), pc(mid), pc(long), pc(hit2),
      pc(hint3), math.floor(minHp * 100), a8, hpRange))
  end
end
