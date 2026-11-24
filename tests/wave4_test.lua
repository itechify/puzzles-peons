local T, ns = ...
-- Progression wave 4 integration (#67, #68, #69 together): the bounty pool meets the inserted dungeons, and a daily
-- dungeon's win counts for the win posters like any other victory.
local B, G, E, Board = ns.Bounties, ns.Game, ns.Economy, ns.Board

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
local MON = 1795392000 -- 2026-11-23, a Monday (UTC midnight): the Fire Invasion is live from 15:00
local H = 3600

local function fresh()
  local db = G.init()
  G.chooseStarter(db, "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  for _, e in pairs(db.profile.collection) do e.level = 20 end
  return db
end

-- The next move kills the floor (one enemy at 1 HP, the rest dead, a 3-combo board).
local function winFloor(db, clock)
  local first = true
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then
      if first then e.hp, e.def, e.status, first = 1, 0, {}, false; e.recruit = nil
      else e.dead, e.hp = true, 0 end
    end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return G.submitMove(db, TUTORIAL_PATH, clock)
end

T.test("bounties: Ragefire Chasm and the Stockade join the Swift and Restricted pool once their main stage opens", function()
  local db = fresh()
  local p = db.profile
  local function draw(weeks)
    local seen = {}
    for w = 0, weeks do
      p.bounties = nil
      local board = B.board(db, { now = 1700000000 + w * E.WEEK, weekEnds = 1700003600 + w * E.WEEK })
      for _, r in ipairs(board.rows) do seen[r.id] = true end
    end
    return seen
  end
  local seen = draw(40)
  for _, id in ipairs({ "swift:ragefire", "restricted:ragefire", "swift:stockade", "restricted:stockade" }) do
    T.ok(B.definition(id), id .. " is a poster")
    T.ok(not seen[id], id .. " waits for its main stage")
  end
  for _, k in ipairs({ "ragefire", "stockade" }) do
    p.dungeons[k] = { unlocked = true, clears = 0 }
    ns.Stages.markCleared(p.dungeons[k], k)
  end
  seen = draw(120)
  T.ok(seen["swift:ragefire"] and seen["swift:stockade"], "both post a Swift job once their main stage is open")
  for id in pairs(seen) do
    local _, key = id:match("^(%a+):(.+)$")
    T.ok(not key or not ns.Dungeons[key].daily, id .. " names no daily dungeon")
  end
end)

T.test("bounties: a daily dungeon's win counts for the win posters as a normal victory", function()
  local db = fresh()
  local p = db.profile
  p.dungeons.westfall = { unlocked = true, clears = 1 } -- the Lesser tier's gate
  local clock = { now = MON + 18 * H }
  local board = B.board(db, clock)
  board.rows = { { id = "clear", progress = 0 }, { id = "patrol", progress = 0 }, { id = "murloc", progress = 0 } }
  local run, why = G.startRun(db, "invasion_fire_lesser", 5, { now = clock })
  T.ok(run, tostring(why))
  while db.run do winFloor(db, clock) end
  T.eq(db.lastResult.result, "victory")
  T.eq({ board.rows[1].progress, board.rows[2].progress, board.rows[3].progress }, { 1, 1, 1 })
end)
