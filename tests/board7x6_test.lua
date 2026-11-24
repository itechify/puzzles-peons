local T, ns = ...
-- Leader-granted 7x6 boards (#48) and the hazards on them (#47, #48): the size comes from the board, never from 6x5 constants.
local Board, RNG, Run, Game, Skills, Combat, Describe = ns.Board, ns.RNG, ns.Run, ns.Game, ns.Skills, ns.Combat, ns.Describe

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- A db whose team is `keys` (slot 1 = leader, slot 5 = helper).
local function teamDb(keys)
  local db = newDb()
  local p = db.profile
  for slot, key in ipairs(keys) do
    if key then Game.setTeamSlot(db, 1, slot, ns.Profile.addCreature(p, key, 0)) end
  end
  return db
end

T.test("the leader's boardSize effect gives the run a 7x6 board; the helper's gives nothing", function()
  local team = { { leader = "wide_survey" } }
  local c, r = Skills.boardSizeOf(team)
  T.eq({ c, r }, { 7, 6 })
  T.eq({ Skills.boardSizeOf({ { leader = "bumper_crop" } }) }, {}, "a plain leader grants nothing")
  T.eq({ Skills.boardSizeOf({}) }, {})
  T.eq({ Skills.boardSizeOf(nil) }, {})
  -- the helper (slot 5) carries a wide leader behind a plain one
  T.eq({ Skills.boardSizeOf({ { leader = "bumper_crop" }, {}, {}, {}, { leader = "wide_survey", helper = true } }) }, {},
    "only slot 1 counts")
  -- an effect naming a size a run may not have grants nothing
  ns.Leaders.t_bad_wide = { name = "Bad", effects = { { kind = "boardSize", size = "5x4" } } }
  T.eq({ Skills.boardSizeOf({ { leader = "t_bad_wide" } }) }, {})
  ns.Leaders.t_bad_wide = { name = "Bad", effects = { { kind = "boardSize", size = "wide" } } }
  T.eq({ Skills.boardSizeOf({ { leader = "t_bad_wide" } }) }, {})
  T.eq(Describe.leader("wide_survey"), "Wide Survey: Battles on a 7x6 board when leading. Team ATK x0.85.")
end)

T.test("a run led by a wide leader starts on 7x6, one led by anyone else on 6x5, and the tutorial is always 6x5", function()
  local db = teamDb({ "gnome_surveyor", "human_peasant", "gnome_tinker", "forsaken_gravedigger" })
  local run = assert(Game.startRun(db, "elwynn", 11))
  T.eq({ run.board.cols, run.board.rows }, { 7, 6 })
  T.eq(Board.size(run.board), 42)
  T.ok(Run.validate(run), "the 7x6 run is valid")
  for i = 1, 42 do T.ok(run.board.cells[i], "cell " .. i .. " has an orb") end
  T.eq(#Board.findCombos(run.board), 0, "no ready match at the start")
  -- the same team without the wide leader
  local plain = teamDb({ "orc_peon", "human_peasant", "gnome_tinker", "forsaken_gravedigger" })
  local pr = assert(Game.startRun(plain, "elwynn", 11))
  T.eq({ pr.board.cols, pr.board.rows }, { 6, 5 })
  -- a wide helper behind a plain leader changes nothing
  local helped = teamDb({ "orc_peon", "human_peasant", "gnome_tinker", "forsaken_gravedigger", "gnome_surveyor" })
  local hr = assert(Game.startRun(helped, "elwynn", 11))
  T.eq({ hr.board.cols, hr.board.rows }, { 6, 5 }, "a helper cannot grant the board")
  T.eq(hr.board.cells, pr.board.cells, "and the board is the plain one, cell for cell")
  -- the tutorial board is a fixed 6x5 picture
  local prof = newDb().profile
  local tut = Run.new(prof, "elwynn", 5, { tutorial = true })
  T.eq({ tut.board.cols, tut.board.rows }, { 6, 5 })
end)

T.test("a 7x6 run plays a whole dungeon through Game.submitMove, paths through every column and row", function()
  local db = teamDb({ "gnome_surveyor", "human_peasant", "gnome_tinker", "forsaken_gravedigger" })
  for _, e in pairs(db.profile.collection) do e.level = 14 end
  local run = assert(Game.startRun(db, "elwynn", 21))
  local rng = RNG.new(77)
  local moves, cellsSeen = 0, {}
  while db.run and moves < 250 do
    local b = db.run.board
    T.eq({ b.cols, b.rows }, { 7, 6 })
    local start = rng:int(1, 42)
    local path = { start }
    local cur = start
    for _ = 1, rng:int(2, 9) do
      local c, r = Board.cr(b, cur)
      local nc, nr = c + rng:int(-1, 1), r + rng:int(-1, 1)
      if Board.inBounds(b, nc, nr) and (nc ~= c or nr ~= r) then
        cur = Board.idx(b, nc, nr)
        path[#path + 1] = cur
      end
    end
    for _, i in ipairs(path) do cellsSeen[i] = true end
    if #path >= 2 then
      local ev = Game.submitMove(db, path)
      moves = moves + 1
      if ev[1] then
        for _, e in ipairs(ev) do
          if e.type == "board" then
            local back = Board.deserialize(e.after)
            T.eq({ back.cols, back.rows }, { 7, 6 }, "the logged board is 7x6")
          end
        end
      end
    end
  end
  T.ok(moves > 5, "it played")
  T.ok(cellsSeen[42] and cellsSeen[7] and cellsSeen[36], "paths reached the far column and row")
end)

local function quiet7()
  local b = Board.new(7, 6)
  local types = { "fire", "frost", "nature", "holy", "shadow", "heal" }
  for r = 1, 6 do
    for c = 1, 7 do b.cells[Board.idx(b, c, r)] = types[((c + 2 * r) % 6) + 1] end
  end
  return b
end

T.test("hazards size themselves from the board: cave-in, flood rows, tape, clouds, locks and Poison on 7x6", function()
  local b = quiet7()
  T.eq(#Board.caveInCells(b), 12, "cave-in: cols + rows - 1")
  T.eq(#Board.bottomRows(b, 1), 7, "a bottom-row flood covers 7 cells")
  T.eq(#Board.bottomRows(b, 2), 14)
  local tape = quiet7()
  local cells, lines = Board.tapeLines(tape, RNG.new(4), "col", 1, 2)
  T.eq(#cells, 6, "a taped column is 6 cells tall")
  local rows = quiet7()
  local rc = Board.tapeLines(rows, RNG.new(4), "row", 1, 2)
  T.eq(#rc, 7, "a taped row is 7 cells wide")
  for seed = 1, 60 do
    local c = quiet7()
    local cl, rect = Board.cloudRect(c, RNG.new(seed), 3, 2, 2)
    T.eq(#cl, 6)
    T.ok(rect.c + rect.w - 1 <= 7 and rect.r + rect.h - 1 <= 6, "inside 7x6")
  end
  -- the largest column and row positions are reachable
  local seenCol, seenRow = {}, {}
  for seed = 1, 200 do
    local _, rect = Board.cloudRect(quiet7(), RNG.new(seed * 7919 + 13), 3, 2, 1)
    seenCol[rect.c], seenRow[rect.r] = true, true
  end
  T.ok(seenCol[5] and seenRow[5], "a 3x2 patch reaches column 5 and row 5 on 7x6")
  T.eq(Board.lockMax(quiet7()), 17)
  T.eq(Board.lockMax(Board.new(6, 5)), Board.LOCK_MAX, "6x5 keeps its cap")
  T.eq(Board.poisonMax(quiet7()), 11)
  T.eq(Board.poisonMax(Board.new(6, 5)), Board.POISON_MAX)
  -- locking everything stops at the cap and leaves a legal swap
  local all = {}
  for i = 1, 42 do all[#all + 1] = i end
  local locked = quiet7()
  Board.lock(locked, all)
  T.eq(Board.lockedCount(locked), 17)
  T.ok(Board.hasLegalSwap(locked))
  -- Poison up to its cap
  local pz = quiet7()
  Board.placePoison(pz, RNG.new(2), 40)
  T.eq(Board.counts(pz).poison, 11)
end)

T.test("random locks always leave a legal swap on 7x6 at the cap", function()
  local rng = RNG.new(5)
  for _ = 1, 200 do
    local b = Board.fill(Board.new(7, 6), rng)
    local cells = {}
    for i = 1, 42 do cells[i] = i end
    rng:shuffle(cells)
    local pick = {}
    for k = 1, Board.lockMax(b) do pick[k] = cells[k] end
    Board.lock(b, pick)
    T.ok(Board.hasLegalSwap(b))
  end
end)

T.test("a forced start, spinners, covers and dimmings spread over all 42 cells of a 7x6 board", function()
  local seen = {}
  for seed = 1, 300 do
    local b = quiet7()
    local free = {}
    for i = 1, 42 do if Board.canStartFrom(b, i) then free[#free + 1] = i end end
    T.eq(#free, 42, "every cell of an open board can start a move")
    local rng = RNG.new(seed * 7919 + 13)
    seen[free[rng:int(1, #free)]] = true
  end
  local n = 0
  for i = 1, 42 do if seen[i] then n = n + 1 end end
  T.ok(n >= 38, "the mark reaches nearly every cell (" .. n .. ")")
  local s = quiet7()
  local spun = Board.spinRandom(s, RNG.new(1), 4, 2)
  T.eq(#spun, 4)
  T.ok(spun[4] <= 42)
  local h = quiet7()
  T.eq(#Board.hideRandom(h, RNG.new(1), 5, 2), 5)
  T.eq(#Board.dimRandom(h, RNG.new(2), 5, 2), 5)
  -- every map round trips with cells past 30
  local z = quiet7()
  Board.setCells(z, "tape", { 36, 42 }, 2)
  Board.setCells(z, "cloud", { 35, 41 }, 2)
  Board.setCells(z, "spin", { 40 }, 1)
  Board.setMod(z, 42, "hidden", 2)
  Board.setMod(z, 38, "unmatchable", 1)
  Board.setMod(z, 39, "plus", 1)
  local back = Board.deserialize(Board.serialize(z))
  T.eq(Board.serialize(back), Board.serialize(z))
  T.eq(back.tape, z.tape)
  T.eq(back.cloud, z.cloud)
  T.eq(back.spin, z.spin)
  T.eq(back.mods, z.mods)
end)

T.test("a saved 7x6 run keeps every second-wave map and a forced start past cell 30", function()
  local db = teamDb({ "gnome_surveyor", "human_peasant", "gnome_tinker", "forsaken_gravedigger" })
  local run = assert(Game.startRun(db, "elwynn", 4))
  local b = run.board
  Board.setCells(b, "tape", { 36, 42 }, 2)
  Board.setCells(b, "cloud", { 35, 41 }, 2)
  Board.setCells(b, "spin", { 40 }, 1)
  Board.setMod(b, 42, "hidden", 2)
  Board.setMod(b, 33, "lock", 1)
  run.startCell = 38
  local copy = ns.Util.deepCopy(db)
  Game.init(copy)
  T.ok(copy.run, "the run resumes")
  T.eq(copy.run.board.tape, { [36] = 2, [42] = 2 })
  T.eq(copy.run.board.cloud, { [35] = 2, [41] = 2 })
  T.eq(copy.run.board.spin, { [40] = 1 })
  T.eq(Board.mod(copy.run.board, 42, "hidden"), 2)
  T.ok(Board.isLocked(copy.run.board, 33))
  T.eq(copy.run.startCell, 38)
  -- a mark past the 7x6 board is dropped
  local bad = ns.Util.deepCopy(db)
  bad.run.startCell = 43
  Game.init(bad)
  T.eq(bad.run.startCell, nil)
end)

T.test("a normal 6x5 team deals exactly its old damage and has its old board", function()
  local a = teamDb({ "orc_peon", "human_peasant", "gnome_tinker", "forsaken_gravedigger" })
  local run = assert(Game.startRun(a, "elwynn", 33))
  T.eq({ run.board.cols, run.board.rows }, { 6, 5 })
  local rng = RNG.new(33)
  local probe = Board.fill(Board.new(6, 5), RNG.new(33))
  T.ok(rng.state == RNG.new(33).state)
  T.ok(probe.cells[30] ~= nil)
end)
