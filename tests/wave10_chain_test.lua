local T, ns = ...
-- Wave 10 integration: #91's Zul'Farrak and Maraudon and #92's Sunken Temple and Blackrock Depths in one chain after
-- Uldaman, an old save past Uldaman finding the four opening in turn with every first clear still to earn, and the Candle
-- budgets derived from the content: once (274), a week (61, with #93's tournament family) and a year (36, #94's events).
local Board, Game, Profile, Save, Stages, Util = ns.Board, ns.Game, ns.Profile, ns.Save, ns.Stages, ns.Util

local NEW = { "zul_farrak", "maraudon", "sunken_temple", "blackrock_depths" }
local LEVELS = { 42, 45, 48, 50 }
local HEROIC_LEVELS = { 43, 46, 49, 50 }

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- A board whose swap of cells 9 and 3 matches `kind` (the Temple tests' boards), for the statue circle's ordered matches.
local STATUE_ROWS = {
  nature = { "NNIFLD", "IINHLF" },
  frost = { "IIFLDH", "DHINFL" },
  holy = { "LLFLLI", "DHLNFI" },
}

-- The next move clears what stands: one enemy at 1 HP (not a waiting one), the rest dead. A floor that calls more (the
-- stairs' waves, the Mallet, the statue circle) is played again by the caller's loop. The team outlasts any hit.
local function winFloor(db)
  local run = db.run
  run.status.song = nil
  run.maxHp, run.hp = 10 ^ 9, 10 ^ 9
  local first = true
  for _, e in ipairs(run.enemies) do
    if not e.dead then
      if first and not e.waiting then e.hp, e.def, e.status, first = 1, 0, {}, false
      else e.hp, e.dead = 0, true end
    end
  end
  local spec = Stages.floors(run)[run.floor]
  local statue = spec.statues and run.endgame and spec.statues[run.endgame.step + 1]
  if statue then
    local rows = STATUE_ROWS[statue]
    run.board = Board.fromRows({ rows[1], rows[2], "LFHDIN", "INDHLF", "NDIFHL" })
    run.status.noSkyfall = { turns = 1 }
    run.startCell = nil
    Game.submitMove(db, { 9, 3 })
  else
    run.board = Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
    run.startCell = nil
    Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path)
  end
end

local function winStage(db, dungeon, stage)
  assert(Game.startRun(db, dungeon, 10, { stage = Stages.runKey(stage) }))
  local moves = 0
  while db.run do
    winFloor(db)
    moves = moves + 1
    assert(moves < 60, dungeon .. " " .. stage.key .. " never ended")
  end
  T.eq(db.lastResult.result, "victory", dungeon .. " " .. stage.key .. " won")
  return db.lastResult
end

local function grants(result, source)
  local n = 0
  for _, g in ipairs(result.currency and result.currency.grants or {}) do
    if g.source == source then n = n + g.amount end
  end
  return n
end

T.test("wave 10: Uldaman, Zul'Farrak, Maraudon, the Sunken Temple, Blackrock Depths, then the Proving Grounds", function()
  local at
  for i, k in ipairs(ns.DungeonOrder) do if k == "uldaman" then at = i end end
  T.eq(ns.Dungeons.uldaman.unlock, NEW[1], "Uldaman opens Zul'Farrak")
  for i, key in ipairs(NEW) do
    local d = ns.Dungeons[key]
    T.eq(ns.DungeonOrder[at + i], key, key .. " in the chain")
    T.eq(d.order, at + i, key .. " order")
    T.eq(d.recommended, LEVELS[i], key .. " level")
    T.eq(d.heroic.recommended, HEROIC_LEVELS[i], key .. " Heroic level")
    T.eq(d.unlock, NEW[i + 1], key .. " opens " .. tostring(NEW[i + 1]))
    T.eq(d.kind, nil, key .. " is a chain dungeon")
    -- Every lead-up stage sits above the last dungeon's main stage and at or under its own.
    for _, s in ipairs(Stages.list(key)) do
      if not s.main then
        T.ok(s.recommended <= d.recommended, key .. " " .. s.key .. " at or under its main stage")
        T.ok(s.recommended > (i == 1 and 39 or LEVELS[i - 1]) - 3, key .. " " .. s.key .. " above the dungeon before")
      end
    end
  end
  T.eq(ns.DungeonOrder[#ns.DungeonOrder], "proving_grounds")
  T.eq(ns.Dungeons.proving_grounds.order, #ns.DungeonOrder)
  T.eq(ns.Dungeons.proving_grounds.openedBy, "shadowfang")
end)

T.test("wave 10: a v13 save past Uldaman opens the four endgame dungeons in turn, every first clear still to earn", function()
  T.eq(Save.CURRENT, 13, "no version bump in wave 10")
  local db = newDb()
  local p = db.profile
  for _, k in ipairs(ns.DungeonOrder) do
    if k == NEW[1] then break end
    p.dungeons[k] = { unlocked = true, clears = 1 }
    Stages.markCleared(p.dungeons[k], k)
    p.medals[k] = { cleared = true }
  end
  for _, k in ipairs(NEW) do p.dungeons[k] = nil end
  db.version = 13
  local saved = Util.deepCopy(db)
  local m = Game.init(Util.deepCopy(saved))
  local mp = m.profile
  T.eq(mp.dungeons.zul_farrak, { unlocked = true, clears = 0 }, "Zul'Farrak opens at its first stage")
  T.eq(Stages.frontier(mp, "zul_farrak").key, Stages.list("zul_farrak")[1].key)
  for i = 2, #NEW do T.eq(Profile.isUnlocked(mp, NEW[i]), false, NEW[i] .. " still shut") end
  T.eq(mp.gold, saved.profile.gold, "nothing granted")
  T.eq(mp.economy, saved.profile.economy, "no Candles")
  T.eq(mp.medals.zul_farrak, nil, "no medal")
  for _, key in ipairs(NEW) do
    local rw = ns.Dungeons[key].rewards
    for _, trophy in ipairs({ rw.trophy, rw.trophy2 }) do T.eq(mp.items[trophy], nil, "no " .. trophy .. " yet") end
  end
  T.eq(Save.migrate(Util.deepCopy(m)).profile, mp, "loading again changes nothing")

  -- Each opens only when the one before is cleared, and pays its one-time Candles (1 a lead-up stage, 3 for the main
  -- stage's first clear, at least the Cleared medal) and its trophies.
  for i, key in ipairs(NEW) do
    T.ok(Profile.isUnlocked(mp, key), key .. " is open")
    if NEW[i + 1] then T.eq(Profile.isUnlocked(mp, NEW[i + 1]), false, NEW[i + 1] .. " waits for " .. key) end
    local stages, first, last = 0, 0, nil
    for _, s in ipairs(Stages.list(key)) do
      local r = winStage(m, key, s)
      first = first + grants(r, "firstClear")
      if s.main then
        last = r
        T.ok(grants(r, "medal") >= 1, key .. " pays its Cleared medal")
      else
        stages = stages + 1
      end
    end
    T.eq(first, stages + ns.Economy.SOURCES.firstClear.amount, key .. " first-clear Candles")
    T.eq(last.unlocked, NEW[i + 1], key .. "'s main stage names what it opens")
    local rw = ns.Dungeons[key].rewards
    for _, trophy in ipairs({ rw.trophy, rw.trophy2 }) do
      T.eq(mp.items[trophy], 1, key .. " pays " .. trophy)
    end
    T.eq(mp.dungeons[key].clears, 1, key .. " cleared once")
    if NEW[i + 1] then T.ok(Profile.isUnlocked(mp, NEW[i + 1]), NEW[i + 1] .. " opens after " .. key) end
  end
  -- A second clear pays no first-clear Candles again.
  local again = winStage(m, "blackrock_depths", Stages.list("blackrock_depths")[1])
  T.eq(grants(again, "firstClear"), 0, "a replay pays no first clear")
end)

T.test("wave 10: the one-time Candles are 274, the four endgame dungeons' 41 on wave 9's 233", function()
  local E = ns.Economy
  local share = { lead = 0, first = 0, medals = 0 }
  for _, key in ipairs(NEW) do
    local d = ns.Dungeons[key]
    share.first = share.first + E.SOURCES.firstClear.amount
    for _ in pairs(d.medals or {}) do share.medals = share.medals + E.SOURCES.medal.amount end
    if type(d.heroic) == "table" and d.heroic.medal then share.medals = share.medals + E.SOURCES.medal.amount end
    for _, s in ipairs(Stages.list(key)) do
      if not s.main then share.lead = share.lead + Stages.FIRST_CLEAR_CANDLES end
    end
  end
  -- #91: two first clears (6), eight medals (8), six lead-ups (6); #92: 6, 8 and seven lead-ups (7).
  T.eq(share, { lead = 13, first = 12, medals = 16 })
  local f = assert(io.open("docs/DESIGN.md", "r"))
  local text = f:read("*a")
  f:close()
  T.eq(tonumber(text:match("hold (%d+) Candles once")), 233 + 13 + 12 + 16, "DESIGN.md quotes 274 (tests/stages_test.lua sums it all)")
end)

T.test("wave 10: the weekly Candle ceiling (61) and the yearly event budget (36) in DESIGN.md are the content's", function()
  local E = ns.Economy
  local heroics, ranked, chainHeroics = 0, 0, 0
  for _, d in pairs(ns.Dungeons) do
    if type(d.heroic) == "table" then heroics = heroics + 1 end
    if d.ranked then ranked = ranked + 1 end
  end
  for _, key in ipairs(ns.DungeonOrder) do
    if type(ns.Dungeons[key].heroic) == "table" then chainHeroics = chainHeroics + 1 end
  end
  T.eq(heroics, chainHeroics, "only chain dungeons have a Heroic")
  T.eq(heroics, 20, "sixteen through wave 9, then #91's and #92's four")
  -- Each Heroic once a week, the first win of each day, a new best in each ranked dungeon once a week, the bounty cap, the
  -- Innkeeper's Ledger's one Candle (a page takes seven days) and #93's tournament family (an A and an S grade).
  local hero = heroics * E.SOURCES.heroic.amount
  local daily = 7 * E.SOURCES.daily.amount
  local tournament = E.CAPS.tournament
  local week = hero + daily + ranked * E.SOURCES.rankedBest.amount + E.CAPS.bounty + 1 + tournament
  T.eq({ hero, daily, ranked, tournament, week }, { 40, 14, 1, 2, 61 }) -- 51 + #91's 4 + #92's 4 + #93's 2
  local f = assert(io.open("docs/DESIGN.md", "r"))
  local text = f:read("*a")
  f:close()
  T.ok(text:find(string.format("pay up to %d per week: %d from the twenty Heroics", week, hero), 1, true),
    "DESIGN.md quotes the weekly ceiling")
  T.ok(text:find(string.format("%d from the Ranking Tournament", tournament), 1, true), "and the tournament's share")
  -- The events repeat each year: nine of them, 4 Candles each (#73's three and #94's six), outside the one-time total.
  local year = ns.Events.yearCandles()
  T.eq(year, 36)
  T.ok(text:find(string.format("%d a year for the nine", year), 1, true), "DESIGN.md quotes the yearly event budget")
end)

T.test("wave 10: the Candle Guard's late step waits for its limit-broken cap, then the Candle Captain limit-breaks to 50", function()
  local P, C = ns.Progression, ns.Creatures
  local guard, captain = C.kobold_vermin_ascended, C.kobold_vermin_captain
  T.eq({ guard.rarity, guard.maxLevel, guard.evolvesTo, guard.evolveItem, guard.evolveAtCap },
    { 2, 30, "kobold_vermin_captain", "fire_essence", true })
  T.eq({ captain.rarity, captain.maxLevel, captain.evolvedFrom, captain.evolvesTo, captain.family, captain.attr, captain.sub },
    { 3, 40, "kobold_vermin_ascended", nil, "kobold", "fire", "frost" })
  T.eq(P.evolveLevel("kobold_vermin_ascended"), 40, "the Guard's cap plus its limit breaks")
  -- Every other evolution keeps its level rule (the step is opt-in; #95 adds the Shire Steward's, endgame95_test.lua; review 2
  -- the Tunnel Warden's, review2_breaker_test.lua).
  for key, c in pairs(C) do
    if c.evolvesTo and key ~= "kobold_vermin_ascended" and key ~= "human_peasant_ascended" and key ~= "kobold_tunneler_ascended" then
      T.ok(P.evolveLevel(key) <= c.maxLevel, key .. " evolves at or under its own cap")
    end
  end
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  local p = db.profile
  local uid = p.teams[1][3]
  local e = p.collection[uid]
  e.key = "kobold_vermin_ascended"
  p.items.fire_essence, p.gold = 1, 5000
  e.level = 30
  T.eq(select(2, P.canEvolve(p, e)), "notMaxLevel", "at its first cap, no step")
  e.limitBreak, e.level = 5, 35
  T.eq(select(2, P.canEvolve(p, e)), "notMaxLevel", "one limit break is not enough")
  e.limitBreak, e.level = 10, 40
  T.eq(P.canEvolve(p, e), true)
  T.ok(Game.evolve(db, uid))
  T.eq({ e.key, e.level, p.gold }, { "kobold_vermin_captain", 40, 3000 }) -- 2,000 gold and the essence (a Feat may pay more)
  T.eq(P.levelCap(e), 50, "the Captain's own cap and limit breaks reach 50")
  -- Stronger at the retained level, and an evolved form: never drawn, contracted or stocked.
  local a = P.stats("kobold_vermin_captain", 40)
  local b = P.stats("kobold_vermin_ascended", 40, { key = "kobold_vermin_ascended", level = 40, limitBreak = 10 })
  for _, stat in ipairs({ "hp", "atk", "rcv" }) do T.ok(a[stat] > b[stat], "Captain " .. stat) end
  T.eq(ns.Draws.eligible("kobold_vermin_captain"), false)
  T.eq(P.contractable("kobold_vermin_captain"), false)
  T.ok(ns.AssetIds.creatures.kobold_vermin_captain and ns.AssetIds.creatures.kobold_vermin_captain.display == 2152,
    "its verified display (tools/extract/evolution-assets.json)")
end)

T.test("wave 10: Emperor Thaurissan's Imperial Decree delays every skill 2 turns, above half health only", function()
  local E, A = ns.Enemies.emperor_thaurissan, ns.EnemyActions.depths_decree
  T.eq({ A.action, A.amount, A.n }, { "skillDelay", 2, nil })
  T.eq(E.pattern, { "depths_avatar", "depths_decree", "depths_ironfoe", "fireball" })
  T.eq(E.thresholds[1].below, 0.5)
  T.eq(E.thresholds[1].pattern, { "depths_ironfoe", "fireball" }, "below half: the Ironfoe pattern, no decree")
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  db.profile.dungeons.blackrock_depths = { unlocked = true, clears = 0 }
  Stages.markCleared(db.profile.dungeons.blackrock_depths, "blackrock_depths")
  local run = assert(Game.startRun(db, "blackrock_depths", 10))
  run.floor = 5
  ns.Run.spawnFloor(run, ns.RNG.new(10), {}, run.firstClear)
  T.eq(run.enemies[1].key, "emperor_thaurissan")
  local before = {}
  for i, m in ipairs(run.team) do before[i] = m.cd or 0 end
  local e = run.enemies[1]
  e.override = "depths_decree"
  e.intent = ns.Combat.makeIntent(run, e, ns.RNG.new(1))
  e.override = nil
  T.eq(#e.intent.slots, #run.team, "every slot")
  local events = {}
  ns.Combat.enemyAct(run, 1, ns.RNG.new(1), events)
  for i, m in ipairs(run.team) do
    if m.active then T.eq(m.cd, before[i] + 2, "slot " .. i .. " waits 2 more turns") end
  end
end)

T.test("wave 10: a Candle Guard leader under its limit breaks gets no evolve goal asking for a level it cannot train to", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  local p = db.profile
  local uid = p.teams[1][3]
  local e = p.collection[uid]
  e.key, e.level = "kobold_vermin_ascended", 30
  p.teams[1][1], p.teams[1][3] = p.teams[1][3], p.teams[1][1]
  p.items.fire_essence, p.gold = 1, 0
  for _, k in ipairs(ns.DungeonOrder) do p.dungeons[k] = { unlocked = true, clears = 0 } end
  local prep = ns.Goals.FIXES.evolvePrep
  T.eq(prep(ns.Goals.context(db)), nil, "no evolve line at 30 of 30")
  e.limitBreak, e.level = 10, 35
  local goal = prep(ns.Goals.context(db))
  T.ok(goal and goal.text:find("needs level 40", 1, true), "limit-broken, the line asks for 40 (" .. tostring(goal and goal.text) .. ")")
end)
