local T, ns = ...
-- Per-run board size (#46): a run's board carries its own cols and rows. 6x5 and 7x6 are the only sizes a run
-- may carry; the optional maps (flood, bombs, modifiers) survive a save at any cell of either board.
local Board, RNG, Run, Game, Util = ns.Board, ns.RNG, ns.Run, ns.Game, ns.Util

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- A random board of the given size with no ready matches (Board.fill avoids them).
local function sized(cols, rows, seed)
  return Board.fill(Board.new(cols, rows), RNG.new(seed))
end

-- Cell i = (c + 2r) mod 6 type: no three in a line anywhere, on any size. Used for a known quiet 7x6 board.
local TYPES = { "fire", "frost", "nature", "holy", "shadow", "heal" }
local function quiet7x6()
  local b = Board.new(7, 6)
  for r = 1, 6 do
    for c = 1, 7 do b.cells[Board.idx(b, c, r)] = TYPES[((c + 2 * r) % 6) + 1] end
  end
  return b
end

T.test("the board sizes a run may carry are exactly 6x5 and 7x6", function()
  T.ok(Run.isBoardSize(6, 5))
  T.ok(Run.isBoardSize(7, 6))
  for _, s in ipairs({ { 5, 6 }, { 6, 6 }, { 7, 5 }, { 5, 4 }, { 6, 4 }, { 8, 6 }, { 7, 7 }, { 30, 1 }, { 1, 30 } }) do
    T.ok(not Run.isBoardSize(s[1], s[2]), s[1] .. "x" .. s[2] .. " is refused")
  end
  T.ok(not Run.isBoardSize(nil, nil), "no size is refused")
  T.ok(not Run.isBoardSize("7", 6), "a string is not a size")
  T.eq({ Run.COLS, Run.ROWS }, { 6, 5 }, "a new run still defaults to 6x5")
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  T.eq({ db.run.board.cols, db.run.board.rows }, { 6, 5 })
end)

T.test("a 7x6 board round trips its cells, flood, bombs and modifiers past cell 30", function()
  local b = sized(7, 6, 21)
  b.cells[41] = "bomb"
  b.meta = { [41] = { fuse = 2, dmg = 50 } }
  b.fx = { [36] = { kind = "flooded", turns = 2 }, [42] = { kind = "flooded", turns = 1 } }
  Board.setMod(b, 40, "plus", 2)
  Board.setMod(b, 31, "lock", 1)
  local s = Board.serialize(b)
  local back = Board.deserialize(s)
  T.eq({ back.cols, back.rows }, { 7, 6 }, "the size is read from the rows")
  T.eq(back.cells, b.cells, "cells")
  T.eq(back.fx, b.fx, "flood")
  T.eq(back.meta, b.meta, "bombs")
  T.eq(back.mods, b.mods, "modifiers")
  T.eq(Board.serialize(back), s, "a second serialize is the same string")
  local copy = Board.copy(b)
  T.eq(copy.fx, b.fx, "copy keeps the flood map")
  T.eq(copy.mods, b.mods, "copy keeps the modifiers")
end)

T.test("a saved 7x6 run keeps its maps through Game.init", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 7)
  local run = db.run
  run.board = sized(7, 6, 5)
  run.board.cells[41] = "bomb"
  run.board.meta = { [41] = { fuse = 2, dmg = 50 } }
  run.board.fx = { [36] = { kind = "flooded", turns = 2 } }
  Board.setMod(run.board, 42, "plus", 1)
  T.ok(Run.validate(run), "a 7x6 run is valid")
  local reloaded = Game.init(Util.deepCopy(db))
  T.ok(reloaded.run, "the 7x6 run resumes")
  local b = reloaded.run.board
  T.eq({ b.cols, b.rows }, { 7, 6 })
  T.eq(b.fx, { [36] = { kind = "flooded", turns = 2 } })
  T.eq(b.meta, { [41] = { fuse = 2, dmg = 50 } })
  T.eq(b.mods, { [42] = { plus = 1 } })
end)

T.test("a 6x5 save keeps its shape and maps; cell 31 on 6x5 is still off the board", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 3)
  local b = db.run.board
  Board.setMod(b, 30, "lock", 1)
  b.fx = { [30] = { kind = "flooded", turns = 2 } }
  local reloaded = Game.init(Util.deepCopy(db))
  local rb = reloaded.run.board
  T.eq({ rb.cols, rb.rows }, { 6, 5 })
  T.eq(rb.cells, b.cells, "cells")
  T.eq(rb.fx, { [30] = { kind = "flooded", turns = 2 } })
  T.eq(rb.mods, { [30] = { lock = 1 } })
  T.eq(#Board.toRows(rb), 5)
  -- Cell 31 is not on a 6x5 board: a map entry there is dropped on repair, as before.
  rb.fx = { [31] = { kind = "flooded", turns = 2 } }
  T.ok(Run.validate(reloaded.run))
  T.eq(rb.fx, nil)
  -- A plain 6x5 board stays plain: only the three keys it always had.
  local plain = Board.fromRows({ "FFINLH", "HDLNIF", "NLDHIF", "IDNHFL", "LHFIND" })
  T.eq(Board.serialize(plain), "FFINLH/HDLNIF/NLDHIF/IDNHFL/LHFIND")
end)

T.test("a run whose board is any other size is refused", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 4)
  for _, s in ipairs({ { 5, 6 }, { 6, 6 }, { 7, 5 }, { 5, 4 }, { 8, 6 }, { 7, 7 } }) do
    db.run.board = sized(s[1], s[2], 1)
    local ok, why = Run.validate(db.run)
    T.ok(not ok, s[1] .. "x" .. s[2] .. " is refused")
    T.eq(why, "board", s[1] .. "x" .. s[2] .. " reason")
  end
  -- 5x6 has 30 cells, the same as 6x5: only the size pair tells them apart.
  db.run.board = sized(5, 6, 1)
  T.eq(select(2, Run.validate(db.run)), "board")
  -- A 7x6 header over a 6x5 cell list (30 cells) is refused: the cells must fill the board.
  local short = sized(7, 6, 1)
  for i = 31, 42 do short.cells[i] = nil end
  db.run.board = short
  T.eq(select(2, Run.validate(db.run)), "board", "7x6 with 30 cells")
  -- A missing or non-number size is refused.
  local noCols = sized(7, 6, 1)
  noCols.cols = nil
  db.run.board = noCols
  T.eq(select(2, Run.validate(db.run)), "board", "no cols")
  local strCols = sized(7, 6, 1)
  strCols.cols = "7"
  db.run.board = strCols
  T.eq(select(2, Run.validate(db.run)), "board", "string cols")
  -- A good 7x6 board is accepted again.
  db.run.board = sized(7, 6, 1)
  T.ok(Run.validate(db.run), "7x6 is accepted")
end)

T.test("a 7x6 run resolves a move end to end, through a cell past 30", function()
  local db = newDb()
  Game.startRun(db, "elwynn", 9)
  db.run.board = quiet7x6()
  db.run.enemies[1].hp = 100000
  db.run.enemies[1].maxHp = 100000
  -- Bottom row (cells 36..42): fire, fire, heal, fire. Swapping cells 41 and 42 lines up three fire in a row.
  local board = db.run.board
  board.cells[39], board.cells[40], board.cells[41], board.cells[42] = "fire", "fire", "heal", "fire"
  T.eq(#Board.findCombos(board), 0, "the board starts with no combo")
  local pick = { 41, 42 }
  local events, why = Game.submitMove(db, pick)
  T.eq(why, nil, "the move is accepted")
  T.eq(db.run.turn, 1, "one turn passed")
  T.eq(#Board.toRows(db.run.board), 6)
  T.eq(db.run.board.cols, 7)
  local boardEvent
  for _, e in ipairs(events) do if e.type == "board" then boardEvent = e end end
  T.ok(boardEvent and #boardEvent.steps > 0 and #boardEvent.steps[1].combos > 0, "the move made a combo")
  T.ok(Run.validate(db.run), "the run is still valid after the move")
  -- Every cell is refilled (no holes past cell 30 either).
  for i = 1, 42 do T.ok(db.run.board.cells[i] ~= nil, "cell " .. i .. " is filled") end
  -- The save after the move reloads on the same board.
  local before = Board.serialize(db.run.board)
  local reloaded = Game.init(Util.deepCopy(db))
  T.eq(Board.serialize(reloaded.run.board), before)
end)
