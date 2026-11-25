local T, ns = ...
local B, F, G, E = ns.Bounties, ns.Feats, ns.Game, ns.Economy
local clock = { now = 1700000000, weekEnds = 1700003600 }

local function fresh(starter)
  local db = G.init()
  G.chooseStarter(db, starter or "murloc")
  return db
end

local function fixture(db, a, b, c)
  local board = B.board(db, clock)
  board.rows = { { id = a, progress = 0 }, { id = b, progress = 0 }, { id = c, progress = 0 } }
  return board.rows
end

T.test("weekly board is seeded, has three eligible posters and holds them to the server reset", function()
  local db, other = fresh("kobold"), fresh("kobold")
  T.eq(B.board(db), nil)
  local board = B.board(db, clock)
  T.eq(board, B.board(other, clock))
  T.eq(#board.rows, 3)
  for _, row in ipairs(board.rows) do
    T.ok(({ holy = true, clear = true, patrol = true, combo = true })[row.id], row.id)
  end
  G.init(db)
  db.profile.dungeons.proving_grounds = { unlocked = true }
  T.eq(B.board(db, { now = clock.now + 10, weekEnds = clock.weekEnds + 500 }), board)
  T.eq(board.ends, clock.weekEnds)
  board.rows[1].progress = 1
  local next = B.board(db, { now = clock.weekEnds, weekEnds = clock.weekEnds + E.WEEK })
  T.eq(next.ends, clock.weekEnds + E.WEEK)
  T.eq(next.rows[1].progress, 0)
end)

T.test("win bounties reuse the medal rules after medals have been claimed", function()
  local db = fresh()
  T.openStages(db.profile)
  local run = assert(G.startRun(db, "elwynn", 1))
  run.turn, run.continues = 8, 1
  local rows = fixture(db, "swift:elwynn", "restricted:elwynn", "murloc")
  db.profile.medals.elwynn = { swift = true, restricted = true, cleared = true }
  local frost = ns.Creatures.murloc_tidehunter
  run.team = { frost }
  G._finishRun(db, "victory", {}, { now = clock })
  T.eq({ rows[1].progress, rows[2].progress, rows[3].progress }, { 0, 1, 1 })
  run = assert(G.startRun(db, "elwynn", 1))
  run.turn, run.team = 7, { frost }
  local reward = G._finishRun(db, "victory", {}, { now = clock })
  T.eq({ rows[1].progress, rows[2].progress, rows[3].progress }, { 1, 1, 2 })
  T.eq(reward.currency.grants[#reward.currency.grants].source, "bounty")
  db.run = run
  T.eq(G._finishRun(db, "victory", {}, { now = clock }), nil)
  T.eq(rows[3].progress, 2)
end)

T.test("rank, holy lineup, original leader, and turns use the resolved run facts", function()
  local db = fresh()
  local rows = fixture(db, "proving", "holy", "murloc")
  local board = db.profile.bounties
  local reward = { items = {}, gold = 0, ranked = { rank = "A" } }
  local team = { { attr = "holy" }, { attr = "shadow", attributeChange = { original = "holy" } } }
  local run = { dungeon = "proving_grounds", team = team }
  B.win(db, board, run, reward, {}, {}, clock)
  T.eq({ rows[1].progress, rows[2].progress }, { 0, 1 })
  reward.ranked.rank = "S"
  team[2] = { family = "murloc", attr = "frost" }
  run.status = { leaderSwap = { slot = 2 } }
  for _ = 1, 4 do B.win(db, board, run, reward, {}, {}, clock) end
  T.eq({ rows[1].progress, rows[2].progress, rows[3].progress }, { 1, 1, 3 })
  T.eq(E.balance(db), 3)
  T.eq(reward.gold, 3 * B.GOLD)
  T.eq(#reward.items, 3 * B.MATERIALS) -- #80: each bounty pays materials of the leader's colour (an Idol before)
  T.eq(reward.items[1], ns.Progression.leaderMaterial(db.profile))
  T.eq(ns.Progression.holyTeam(team), false)
  T.eq(ns.Progression.holyTeam({}), false)

  rows = fixture(db, "damage", "combo", "clear")
  B.move(db, {}, 6000, 3, clock)
  B.move(db, {}, 6000, 2, clock)
  T.eq({ rows[1].progress, rows[2].progress }, { 6000, 3 })
  B.move(db, {}, 10000, 4, clock)
  T.eq({ rows[1].progress, rows[2].progress }, { 10000, 4 })
  T.eq(E.balance(db), 3) -- account-wide weekly cap even with a different set of posters
end)

T.test("veteran Feats use saved Book, stage, Heroic, rank, evolution and combo data in one grant", function()
  local db = fresh()
  local p = db.profile
  for key, c in pairs(ns.Creatures) do
    ns.Profile.markSeen(p, key)
    if c.evolvedFrom then ns.Profile.addCreature(p, key) end
  end
  for _, key in ipairs(ns.DungeonOrder) do
    p.dungeons[key] = { unlocked = true, clears = 1, heroicClears = 1 }
  end
  T.openStages(p)
  p.adventurerRank.xp = ns.Rank.threshold(50)
  db.lastResult = { recap = { bestCombo = 10 } }
  local _, events = G.init(db)
  T.eq(F.candleTotal(), 5)
  T.eq(E.balance(db), 5)
  T.eq(#events, 2)
  T.eq(events[1].source, "featWelcome")
  T.eq(events[2].count, #F.list(db))
  for _, row in ipairs(F.list(db)) do T.ok(row.earned, row.id) end
  local _, again = G.init(db)
  T.eq(#again, 0)
  T.eq(E.balance(db), 5)
end)

T.test("Feat progress requires real clears and a real ten-combo move", function()
  local db = fresh()
  db.profile.dungeons.elwynn.clears = 1
  ns.Stages.backfill(db.profile.dungeons.elwynn, "elwynn")
  local events = {}
  F.observe(db.profile, 9)
  F.commit(db, events)
  T.eq(db.profile.feats.combo10, nil)
  T.eq(db.profile.feats["stages:elwynn"], nil)
  T.openStages(db.profile)
  T.ok(F.observe(db.profile, 10))
  F.commit(db, events)
  T.eq(db.profile.feats.combo10, true)
  T.eq(db.profile.feats["stages:elwynn"], true)
  T.eq(#events, 2)
  F.commit(db, events)
  T.eq(#events, 2)
end)

T.test("starter clear and patrol fallbacks count stage wins and reset with the cap", function()
  local db = fresh()
  local rows = fixture(db, "clear", "patrol", "restricted:elwynn")
  for i = 1, 3 do
    assert(G.startRun(db, "elwynn", i, { stage = "northshire" }))
    G._finishRun(db, "victory", {}, { now = clock })
  end
  T.eq({ rows[1].progress, rows[2].progress, rows[3].progress }, { 1, 3, 0 })
  T.eq(db.profile.economy.week.used.bounty, 2)
  local rollover = { now = clock.weekEnds, weekEnds = clock.weekEnds + E.WEEK }
  local after = B.board(db, rollover)
  T.eq(after.rows[2].progress, 0)
  T.eq(#E.earn(db, "bounty", "bounty:clear", rollover), 1)
  T.eq(db.profile.economy.week.used.bounty, 1)
end)

T.test("a resolved move sums landed damage across members and excludes absorbed hits", function()
  local db = fresh()
  local row = fixture(db, "damage", "patrol", "murloc")[1]
  T.openStages(db.profile)
  local run = assert(G.startRun(db, "elwynn", 9))
  local tutorial = ns.Dungeons.elwynn.tutorial
  local attacks = ns.Combat.applyAttacks
  ns.Combat.applyAttacks = function(_, _, _, events)
    events[#events + 1] = { type = "attack", slot = 1,
      targets = { { i = 1, amount = 6000 }, { i = 1, amount = 6000, absorbed = true } } }
    events[#events + 1] = { type = "attack", slot = 2,
      targets = { { i = 1, amount = run.turn == 2 and 4000 or 0 } } }
  end
  run.board = ns.Board.fromRows(tutorial.board)
  G.submitMove(db, tutorial.path, clock)
  T.eq(row.progress, 6000)
  run.board = ns.Board.fromRows(tutorial.board)
  G.submitMove(db, tutorial.path, clock)
  ns.Combat.applyAttacks = attacks
  T.eq(row.progress, 10000)
  T.eq(E.balance(db), 1)
end)
