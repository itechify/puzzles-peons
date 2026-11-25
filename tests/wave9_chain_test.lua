local T, ns = ...
-- Wave 9 integration: #85's Scarlet Monastery and #86's Razorfen Downs and Uldaman in one chain after Gnomeregan, an old
-- save past Gnomeregan finding the six new dungeons opening in order with every first clear still to earn, and the
-- weekly Candle ceiling derived from the content.
local Board, Game, Profile, Save, Stages, Util = ns.Board, ns.Game, ns.Profile, ns.Save, ns.Stages, ns.Util

local NEW = { "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral", "razorfen_downs", "uldaman" }
local LEVELS = { 31, 32, 34, 36, 38, 39 } -- wave 9 balance: Uldaman 39
-- #91: Uldaman opens Zul'Farrak, and Zul'Farrak and Maraudon come before the Proving Grounds (tests/zf_maraudon_test.lua).
local AFTER = { uldaman = "zul_farrak" }
local ENDGAME = 4 -- #92: the Sunken Temple and Blackrock Depths after Maraudon (wave 10 merge)

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end

-- The next move clears what stands: one enemy at 1 HP (not a waiting one), the rest dead. A floor that calls more
-- (the gong's Tuten'kash) is played again by the caller's loop. The team outlasts any preemptive hit.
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
  run.board = Board.fromRows(ns.Dungeons.elwynn.tutorial.board)
  run.startCell = nil
  Game.submitMove(db, ns.Dungeons.elwynn.tutorial.path)
end

local function winStage(db, dungeon, stage)
  assert(Game.startRun(db, dungeon, 9, { stage = Stages.runKey(stage) }))
  local moves = 0
  while db.run do
    winFloor(db)
    moves = moves + 1
    assert(moves < 40, dungeon .. " never ended")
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

T.test("wave 9: Gnomeregan, the four Scarlet wings, Razorfen Downs and Uldaman remain in order", function()
  local at
  for i, k in ipairs(ns.DungeonOrder) do if k == "gnomeregan" then at = i end end
  for i, key in ipairs(NEW) do
    local d = ns.Dungeons[key]
    T.eq(ns.DungeonOrder[at + i], key, key .. " in the chain")
    T.eq(d.order, at + i, key .. " order")
    T.eq(d.recommended, LEVELS[i], key .. " level")
    T.eq(d.unlock, NEW[i + 1] or AFTER[key], key .. " opens " .. tostring(NEW[i + 1] or AFTER[key]))
  end
  T.eq(ns.Dungeons.gnomeregan.unlock, "scarlet_graveyard")
  T.eq(ns.DungeonOrder[at + #NEW + ENDGAME + 1], "proving_grounds")
  T.eq(ns.Dungeons.proving_grounds.order, at + #NEW + ENDGAME + 1)
  T.eq(#ns.DungeonOrder, ns.Dungeons.proving_grounds.order)
end)

T.test("wave 9: a v13 save past Gnomeregan opens the six new dungeons in order, every first clear still to earn", function()
  T.eq(Save.CURRENT, 13, "no version bump in wave 9")
  local db = newDb()
  local p = db.profile
  for _, k in ipairs(ns.DungeonOrder) do
    if k == "scarlet_graveyard" then break end
    p.dungeons[k] = { unlocked = true, clears = 1 }
    Stages.markCleared(p.dungeons[k], k)
    p.medals[k] = { cleared = true }
  end
  for _, k in ipairs(NEW) do p.dungeons[k] = nil end
  db.version = 13
  local saved = Util.deepCopy(db)
  local m = Game.init(Util.deepCopy(saved))
  local mp = m.profile
  T.eq(mp.dungeons.scarlet_graveyard, { unlocked = true, clears = 0 }, "the Graveyard opens at its first stage")
  T.eq(Stages.frontier(mp, "scarlet_graveyard").key, Stages.list("scarlet_graveyard")[1].key)
  for i = 2, #NEW do T.eq(Profile.isUnlocked(mp, NEW[i]), false, NEW[i] .. " still shut") end
  T.eq(mp.gold, saved.profile.gold, "nothing granted")
  T.eq(mp.economy, saved.profile.economy, "no Candles")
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
    T.eq(last.unlocked, NEW[i + 1] or AFTER[key], key .. "'s main stage names what it opens")
    local rw = ns.Dungeons[key].rewards
    for _, trophy in ipairs({ rw.trophy, rw.trophy2 }) do
      T.eq(mp.items[trophy], 1, key .. " pays " .. trophy)
    end
    T.eq(mp.dungeons[key].clears, 1, key .. " cleared once")
    if NEW[i + 1] then T.ok(Profile.isUnlocked(mp, NEW[i + 1]), NEW[i + 1] .. " opens after " .. key) end
  end
end)

T.test("the weekly Candle ceiling in DESIGN.md is the content's", function()
  local E = ns.Economy
  local heroics, ranked, chainHeroics = 0, 0, 0
  for key, d in pairs(ns.Dungeons) do
    if type(d.heroic) == "table" then heroics = heroics + 1 end
    if d.ranked then ranked = ranked + 1 end
  end
  for _, key in ipairs(ns.DungeonOrder) do
    if type(ns.Dungeons[key].heroic) == "table" then chainHeroics = chainHeroics + 1 end
  end
  T.eq(heroics, chainHeroics, "only chain dungeons have a Heroic")
  T.eq(heroics, 20, "ten before wave 9, the four Scarlet wings, the Downs and Uldaman, then #91's and #92's four")
  -- Each Heroic once a week, the first win of each day, a new best in each ranked dungeon once a week, the bounty cap,
  -- and the Innkeeper's Ledger's one Candle (a page takes seven days).
  local hero = heroics * E.SOURCES.heroic.amount
  local daily = 7 * E.SOURCES.daily.amount
  local week = hero + daily + ranked * E.SOURCES.rankedBest.amount + E.CAPS.bounty + 1
  T.eq({ hero, daily, ranked, week }, { 40, 14, 1, 59 }) -- #91: 32 and 51 before Zul'Farrak and Maraudon; #92: +4
  local f = assert(io.open("docs/DESIGN.md", "r"))
  local text = f:read("*a")
  f:close()
  T.ok(text:find(string.format("pay up to %d per week: %d from the twenty Heroics", week, hero), 1, true),
    "DESIGN.md quotes the weekly ceiling")
end)

T.test("wave 9: the Kobold forms' new colours: the Tunnel Warden takes Fire, the Candle Guard Frost, nothing else moves", function()
  local C = ns.Creatures
  T.eq({ C.kobold_tunneler_ascended.attr, C.kobold_tunneler_ascended.sub }, { "frost", "fire" })
  T.eq({ C.kobold_vermin_ascended.attr, C.kobold_vermin_ascended.sub }, { "fire", "frost" })
  -- The bases keep one colour, and every other generated form keeps its base's sub (or its branch colour).
  T.eq({ C.kobold_tunneler.sub, C.kobold_vermin.sub }, { nil, nil })
  for key in pairs(ns.FormSubs) do T.ok(C[key] and C[key].evolvedFrom, key .. " is a generated form") end
  local n = 0
  for _ in pairs(ns.FormSubs) do n = n + 1 end
  T.eq(n, 2, "only the two Kobold forms")
  T.eq(C.kobold_laborer_ascended.sub, "fire", "the Ore Hauler kept its base's Fire")
  -- Candle Is Mine! (the Candlekeeper's leader) raises Fire Kobolds: it now reaches the Tunnel Warden, as it reaches the
  -- Ore Hauler through its Fire sub; the base Tunneler stays outside it.
  local def = ns.Leaders[C.kobold_candlekeeper.leader]
  local big
  for _, e in ipairs(def.effects) do if e.kind == "bigMatch" then big = e end end
  local filter = { family = big.family, attr = big.forAttr }
  T.ok(ns.Skills.matches(filter, C.kobold_tunneler_ascended), "the Warden is raised")
  T.ok(ns.Skills.matches(filter, C.kobold_vermin_ascended), "the Candle Guard still is")
  T.ok(not ns.Skills.matches(filter, C.kobold_tunneler), "the base Tunneler is not")
  -- The Candle Guard's Frost is a sub attack: a third of its ATK on Frost matches, strong against Nature.
  T.eq(ns.Orbs.mult("frost", "nature"), 2)
end)
