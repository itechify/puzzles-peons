local T, ns = ...
-- Wailing Caverns (#76): its place in the chain, its content (enemies on verified displays, the recruit and its trophy
-- evolution), the snake forms (enemy action `transform`), Naralex's Awakening (the song on the last floor), Save v12
-- and the one-time Candles it adds.
local Game, Board, Stages, Util, Save, Combat, Run, RNG = ns.Game, ns.Board, ns.Stages, ns.Util, ns.Save, ns.Combat,
  ns.Run, ns.RNG

local TUTORIAL_BOARD = ns.Dungeons.elwynn.tutorial.board
local TUTORIAL_PATH = ns.Dungeons.elwynn.tutorial.path
-- A board with no ready match, and a drag that makes none (a move that deals no damage at all).
local QUIET = { "FDLHNI", "DLHNIF", "LHNIFD", "HNIFDL", "NIFDLH" }
local QUIET_PATH = { 1, 2 }

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "murloc")
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  return db
end

local function camel(key)
  return (key:gsub("_(%w)", function(c) return c:upper() end))
end

-- The next move kills the floor (one enemy at 1 HP, the rest dead, a 3-combo board).
local function winFloor(db)
  local first = true
  for _, e in ipairs(db.run.enemies) do
    if not e.dead then
      if first then e.hp, e.def, e.status, first = 1, 0, {}, false; e.recruit = nil
      else e.dead, e.hp = true, 0 end
    end
  end
  db.run.board = Board.fromRows(TUTORIAL_BOARD)
  return Game.submitMove(db, TUTORIAL_PATH)
end

-- A move that hurts nobody: a board with no match. Enemies are made harmless unless `hurt` is set.
local function quietMove(db, keepEnemies)
  if not keepEnemies then
    for _, e in ipairs(db.run.enemies) do e.cd = 99 end
  end
  db.run.board = Board.fromRows(QUIET)
  return Game.submitMove(db, QUIET_PATH)
end

local function ofType(events, t)
  local out = {}
  for _, ev in ipairs(events) do if ev.type == t then out[#out + 1] = ev end end
  return out
end

-- A Wailing Caverns main-stage run brought to Mutanus's floor.
local function atMutanus(db, opts)
  db.profile.dungeons.wailing_caverns = { unlocked = true, clears = 0 }
  T.openStages(db.profile)
  Stages.markCleared(db.profile.dungeons.wailing_caverns, "wailing_caverns")
  assert(Game.startRun(db, "wailing_caverns", 7, opts))
  local n = #ns.Dungeons.wailing_caverns.floors
  while db.run and db.run.floor < n do winFloor(db) end
  return db.run
end

------------------------------------------------------------------------ the chain

T.test("content: Wailing Caverns follows Shadowfang Keep and opens Blackfathom Deeps", function()
  local order = ns.DungeonOrder
  local function at(k) for i, v in ipairs(order) do if v == k then return i end end end
  T.eq(at("wailing_caverns"), at("shadowfang") + 1)
  T.eq(at("blackfathom"), at("wailing_caverns") + 1)
  T.eq(ns.Dungeons.shadowfang.unlock, "wailing_caverns")
  T.eq(ns.Dungeons.wailing_caverns.unlock, "blackfathom")
  local d = ns.Dungeons.wailing_caverns
  T.eq(d.order, at("wailing_caverns"))
  T.ok(d.recommended > ns.Dungeons.shadowfang.recommended and d.recommended < ns.Dungeons.blackfathom.recommended,
    "placed by its Classic mob range between the two")
  T.ok(d.hard, "tuned against evolved leaders with a helper")
  for i, k in ipairs(order) do T.eq(ns.Dungeons[k].order, i, k .. " order") end
end)

T.test("content: three lead-up stages and the main stage, each ending on its boss; the Fanglords and the rest", function()
  local list = Stages.list("wailing_caverns")
  T.eq(#list, 4)
  T.ok(list[4].main, "the last is the main stage")
  local bosses, elites = {}, {}
  for _, st in ipairs(list) do
    for _, spec in ipairs(st.floors) do
      if spec.boss then bosses[#bosses + 1] = spec.boss end
      if spec.elite then elites[#elites + 1] = spec.elite end
    end
    T.ok(st.floors[#st.floors].boss, (st.key or "main") .. " ends on a boss")
  end
  T.eq(bosses, { "lady_anacondra", "lord_pythas", "lord_cobrahn", "verdan_the_everliving", "lord_serpentis",
    "mutanus_the_devourer" })
  T.eq(elites, { "kresh", "skum", "deviate_faerie_dragon" })
  local prev = ns.Dungeons.shadowfang.recommended
  for _, st in ipairs(list) do
    local r = st.recommended or ns.Dungeons.wailing_caverns.recommended
    T.ok(r >= prev, "recommended levels climb")
    prev = r
  end
  local d = ns.Dungeons.wailing_caverns
  T.eq(d.rewards.trophy, "glowing_shard")
  T.eq(d.medals.restricted.rule, "noHealers")
  T.eq(d.heroic.modifier.key, "fog")
  T.eq(d.heroic.modifier.hint, "nightmare", "a one-time Heroic hint of its own")
  T.eq(d.floors[#d.floors].song, { turns = 6, below = 0.5 })
end)

T.test("content: every new enemy stands on a verified display, the HD humanoids and new meshes included", function()
  local keys = { "deviate_stalker", "deviate_ravager", "deviate_lurker", "deviate_crocolisk", "deviate_viper",
    "deviate_shambler", "deviate_dreadfang", "deviate_venomwing", "deviate_faerie_dragon", "druid_of_the_fang",
    "lady_anacondra", "lord_cobrahn", "lord_pythas", "lord_serpentis", "kresh", "skum", "verdan_the_everliving",
    "mutanus_the_devourer" }
  for _, k in ipairs(keys) do
    local e = ns.Enemies[k]
    T.ok(e, k)
    local a = ns.AssetIds.creatures[camel(e.asset)]
    T.ok(a and type(a.display) == "number", k .. " has a verified display")
    T.ok(e.boss or e.elite or e.recruit == nil or k == "druid_of_the_fang", k .. ": only the druid recruits")
    if e.boss then T.eq(e.recruit, nil, k .. ": bosses recruit nothing") end
    for name, f in pairs(e.forms or {}) do
      T.ok(ns.AssetIds.creatures[camel(f.asset)], k .. "'s " .. name .. " form is a verified display")
      for _, act in ipairs(f.pattern) do T.ok(ns.EnemyActions[act], k .. " form action " .. act) end
    end
  end
  T.ok(ns.AssetIds.creatures.discipleOfNaralex, "the Disciple of Naralex (the tauren druid) is verified")
  T.eq(ns.AssetIds.creatures.ladyAnacondra.model, "character\\nightelf\\female\\nightelffemale_hd.m2")
  T.eq(ns.AssetIds.creatures.deviateStalker.model, "creature\\raptor\\raptor.m2")
end)

T.test("content: the Druid of the Fang is a 2-star Nature recruit and the Glowing Shard evolves it into the Fanglord", function()
  local c, e = ns.Creatures.druid_of_the_fang, ns.Enemies.druid_of_the_fang
  T.eq(c.rarity, 2)
  T.eq(c.attr, e.attr)
  T.eq(e.recruit, "druid_of_the_fang")
  T.eq(e.dropRate, 0.15)
  T.eq(c.evolvesTo, "fanglord")
  T.eq(c.evolveItem, "glowing_shard")
  T.eq(ns.Items.glowing_shard.kind, "trophy")
  T.eq(ns.Items.glowing_shard.dungeon, "wailing_caverns")
  local f = ns.Creatures.fanglord
  T.eq(f.rarity, 3)
  T.eq(f.evolvedFrom, "druid_of_the_fang")
  T.ok(ns.Actives[c.active] and ns.Actives[f.active] and ns.Leaders[c.leader] and ns.Leaders[f.leader])
  -- The recruit drops on the first stage already (the druids stand at the cavern mouth).
  local seen = false
  for _, spec in ipairs(Stages.list("wailing_caverns")[1].floors) do
    for _, p in ipairs(spec.pool or {}) do if p == "druid_of_the_fang" then seen = true end end
  end
  T.ok(seen, "farmable from The Cavern Mouth")
end)

------------------------------------------------------------------------ the snake forms

T.test("the snake form: below half HP a Druid of the Fang telegraphs Serpent Form, then turns", function()
  local db = newDb()
  db.profile.dungeons.wailing_caverns = { unlocked = true, clears = 0 }
  assert(Game.startRun(db, "wailing_caverns", 3, { stage = "cavern_mouth" }))
  local run = db.run
  local e = Run.makeEnemy("druid_of_the_fang", 1, false)
  run.enemies = { e }
  local rng = RNG.new(5)
  Combat.setNextIntent(run, e, rng)
  local atk0 = e.atk
  e.hp = math.floor(e.maxHp * 0.45)
  local events = {}
  Combat.checkThresholds(run, events)
  Combat.refreshDirty(run, rng, events)
  T.eq(e.intent.key, "serpent_form", "the next intent is the telegraph")
  T.eq(e.intent.action, "transform")
  T.eq(e.intent.mult, 1.3)
  T.eq(e.form, nil, "not a serpent yet")
  T.ok(ns.Describe.intent(e.intent):find("Serpent Form: becomes a serpent, ATK x1.3", 1, true), ns.Describe.intent(e.intent))
  events = {}
  Combat.enemyAct(run, 1, rng, events)
  T.eq(e.form, "serpent")
  T.eq(e.atk, math.floor(atk0 * 1.3 + 0.5))
  T.eq(e.pattern, { "serpent_bite", "serpent_venom" })
  T.eq(events[#events].form, "serpent")
  Combat.setNextIntent(run, e, rng)
  T.eq(e.intent.key, "serpent_bite", "it bites from its form's first action")
  -- Once only: a second Serpent Form changes nothing.
  e.override = "serpent_form"
  e.intent = Combat.makeIntent(run, e, rng)
  local atk1 = e.atk
  Combat.enemyAct(run, 1, rng, {})
  T.eq(e.atk, atk1)
  -- The form survives a save; a form the definition lacks is dropped.
  local back = Game.init(Util.deepCopy(db))
  T.eq(back.run.enemies[1].form, "serpent")
  local bad = Util.deepCopy(db)
  bad.run.enemies[1].form = "dragon"
  T.eq(Game.init(bad).run.enemies[1].form, nil)
end)

T.test("the snake form draws no RNG and Lord Cobrahn turns at 30%", function()
  local db = newDb()
  db.profile.dungeons.wailing_caverns = { unlocked = true, clears = 0 }
  assert(Game.startRun(db, "wailing_caverns", 3, { stage = "cavern_mouth" }))
  local run = db.run
  local e = Run.makeEnemy("lord_cobrahn", 1, false)
  run.enemies = { e }
  local rng = RNG.new(9)
  Combat.setNextIntent(run, e, rng)
  e.hp = math.floor(e.maxHp * 0.4)
  Combat.checkThresholds(run, {})
  T.ok(e.override == nil, "not at 40%")
  e.hp = math.floor(e.maxHp * 0.29)
  Combat.checkThresholds(run, {})
  T.eq(e.override, "serpent_form")
  e.intent = Combat.makeIntent(run, e, rng)
  local before = rng.state
  Combat.enemyAct(run, 1, rng, {})
  T.eq(rng.state, before, "no RNG drawn")
  T.eq(e.form, "serpent")
  T.eq(ns.Enemies.lord_cobrahn.forms.serpent.asset, "cobrahn_snake_form")
end)

------------------------------------------------------------------------ Naralex's Awakening

T.test("the song starts on Mutanus's floor only, and holds or falters with the team's HP", function()
  local db = newDb()
  db.profile.dungeons.wailing_caverns = { unlocked = true, clears = 0 }
  T.openStages(db.profile)
  Stages.markCleared(db.profile.dungeons.wailing_caverns, "wailing_caverns")
  assert(Game.startRun(db, "wailing_caverns", 7))
  T.eq(db.run.status.song, nil, "no song on floor 1")
  local n = #ns.Dungeons.wailing_caverns.floors
  local start
  while db.run.floor < n do
    local evs = winFloor(db)
    for _, ev in ipairs(ofType(evs, "floorStart")) do start = ev end
  end
  local run = db.run
  T.eq(run.status.song, { left = 6, turns = 6, below = 0.5 })
  T.eq(start.song, { left = 6, turns = 6, below = 0.5 }, "the floorStart event carries it")
  run.hp = run.maxHp
  local evs = quietMove(db)
  T.eq(ofType(evs, "song")[1].left, 5)
  T.eq(ofType(evs, "song")[1].faltered, nil)
  T.eq(run.status.song.left, 5)
  -- Below half HP: the song falters and the count holds.
  run.hp = math.floor(run.maxHp * 0.49)
  evs = quietMove(db)
  T.eq(ofType(evs, "song")[1].faltered, true)
  T.eq(run.status.song.left, 5)
  -- Exactly half holds.
  run.hp = math.ceil(run.maxHp * 0.5)
  quietMove(db)
  T.eq(run.status.song.left, 4)
  -- Actives and supplies pass no turn and never tick it.
  local before = run.status.song.left
  for slot = 1, #run.team do run.team[slot].cd = 0; Game.useActive(db, slot) end
  if db.run then T.eq(db.run.status.song.left, before, "actives do not tick the song") end
end)

T.test("Naralex wakes: the last count banishes every enemy left and wins the run, with rewards paid once", function()
  local db = newDb()
  local run = atMutanus(db)
  local mutanus
  for _, e in ipairs(run.enemies) do if e.key == "mutanus_the_devourer" then mutanus = e end end
  T.ok(mutanus and not mutanus.dead)
  run.status.song.left = 1
  run.hp = run.maxHp
  local gold0 = db.profile.gold
  local rngBefore = run.rng
  local evs = quietMove(db)
  local wake = ofType(evs, "naralexWakes")
  T.eq(#wake, 1)
  local defeated = ofType(evs, "enemyDefeated")
  T.ok(#defeated >= 1 and defeated[1].banished == true, "the enemies fall, banished")
  T.eq(defeated[1].drop, nil, "no drop roll for a banished enemy")
  T.eq(#ofType(evs, "victory"), 1)
  T.eq(db.run, nil, "the run is over")
  local res = db.lastResult
  T.eq(res.result, "victory")
  T.eq(res.firstClear, true)
  T.ok(db.profile.gold > gold0, "paid")
  T.eq(db.profile.dungeons.wailing_caverns.clears, 1)
  T.ok(ns.Profile.isUnlocked(db.profile, "blackfathom"), "the clear opens Blackfathom")
  T.eq(res.unlocked, "blackfathom")
  local hasShard = false
  for _, it in ipairs(res.items or {}) do if it == "glowing_shard" then hasShard = true end end
  T.ok(hasShard, "the trophy")
  T.ok(rngBefore ~= nil)
  -- Order of the log: the song's last tick, the wake, the banished enemies, then the floor clear and the victory.
  local idx = {}
  for i, ev in ipairs(evs) do if not idx[ev.type] then idx[ev.type] = i end end
  T.ok(idx.song < idx.naralexWakes and idx.naralexWakes < idx.enemyDefeated and idx.enemyDefeated < idx.floorClear
    and idx.floorClear < idx.victory, "song, wake, banished, floor clear, victory")
end)

T.test("Naralex's song: killing Mutanus first wins without it, and a team that falls on the last count loses", function()
  -- Killing Mutanus: the move clears the floor before the song is reached.
  local db = newDb()
  local run = atMutanus(db)
  run.status.song.left = 1
  local evs = winFloor(db)
  T.eq(#ofType(evs, "song"), 0, "the song is not reached")
  T.eq(#ofType(evs, "naralexWakes"), 0)
  T.eq(db.lastResult.result, "victory")
  -- The team falls on the move the song would end: defeat wins.
  local db2 = newDb()
  local run2 = atMutanus(db2)
  run2.status.song.left = 1
  for _, e in ipairs(run2.enemies) do
    if not e.dead then
      e.cd, e.override = 1, "devour"
      e.intent = Combat.makeIntent(run2, e, RNG.new(1))
      e.intent.amount = run2.maxHp * 10
    end
  end
  run2.hp = 10
  evs = quietMove(db2, true)
  T.eq(#ofType(evs, "naralexWakes"), 0)
  T.eq(db2.lastResult.result, "defeat")
end)

T.test("Naralex's song survives a /reload and a continue, and a malformed one is dropped", function()
  local db = newDb()
  local run = atMutanus(db)
  run.hp = run.maxHp
  quietMove(db)
  local back = Game.init(Util.deepCopy(db))
  T.eq(back.run.status.song, { left = 5, turns = 6, below = 0.5 })
  local bad = Util.deepCopy(db)
  bad.run.status.song = { left = "x" }
  T.eq(Game.init(bad).run.status.song, nil)
  local bad2 = Util.deepCopy(db)
  bad2.run.status.song = { left = 9, turns = 6, below = 0.5 }
  T.eq(Game.init(bad2).run.status.song, nil, "a count above its length is dropped")
  -- A continue keeps the song (it is not a debuff).
  ns.Economy.grant(db, "gift", "test", 10, 1795017600)
  db.run.downed = true
  db.run.hp = 0
  local ok, why = Game.continueRun(db, 1795017600)
  T.ok(ok, "the continue went through (" .. tostring(why) .. ")")
  T.eq(db.run.status.song.left, 5, "the continue keeps the count")
end)

T.test("the song is a strict no-op elsewhere: no events, no state, the same RNG", function()
  local db = newDb()
  db.profile.dungeons.shadowfang = { unlocked = true, clears = 0 }
  T.openStages(db.profile)
  assert(Game.startRun(db, "shadowfang", 4))
  local evs = quietMove(db)
  T.eq(#ofType(evs, "song"), 0)
  T.eq(db.run.status.song, nil)
  -- The Heroic Wailing Caverns has the song too.
  local h = newDb()
  h.profile.dungeons.wailing_caverns = { unlocked = true, clears = 1 }
  h.profile.medals.wailing_caverns = { cleared = true }
  T.openStages(h.profile)
  assert(Game.startRun(h, "wailing_caverns", 7, { heroic = true }))
  while h.run.floor < #ns.Dungeons.wailing_caverns.floors do winFloor(h) end
  T.eq(h.run.status.song.left, 6)
end)

------------------------------------------------------------------------ Save v12

T.test("v11 -> v12: a profile past Shadowfang finds Wailing Caverns open, nothing granted, every stage to play", function()
  T.ok(Save.CURRENT >= 12) -- v13 (#83) came after
  local function v11(fn)
    local db = newDb()
    db.profile.dungeons.wailing_caverns = nil
    fn(db.profile)
    db.version = 11
    return db
  end
  local saved = v11(function(p)
    for _, k in ipairs({ "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 1 } end
    p.dungeons.blackfathom = { unlocked = true, clears = 0 }
  end)
  Game.startRun(saved, "westfall", 5)
  local m = Game.init(Util.deepCopy(saved))
  T.eq(m.version, Save.CURRENT)
  T.eq(m.profile.dungeons.wailing_caverns, { unlocked = true, clears = 0 })
  T.eq(m.profile.gold, saved.profile.gold, "nothing granted")
  T.eq(m.profile.economy, saved.profile.economy, "no Candles")
  T.eq(m.profile.medals.wailing_caverns, nil)
  T.eq(m.run, saved.run, "the run in progress is untouched")
  T.eq(Stages.frontier(m.profile, "wailing_caverns").key, "cavern_mouth", "it starts at its first stage")
  T.ok(ns.Profile.isUnlocked(m.profile, "blackfathom"), "Blackfathom stays open")
  T.eq(Save.migrate(Util.deepCopy(m)).profile, m.profile, "migrating again changes nothing")
  -- Blackfathom open without a Shadowfang clear on record: past it all the same.
  local odd = v11(function(p) p.dungeons.blackfathom = { unlocked = true, clears = 0 } end)
  T.eq(Game.init(odd).profile.dungeons.wailing_caverns, { unlocked = true, clears = 0 })
  -- Not past it: closed.
  local fresh = Game.init(v11(function(p) p.dungeons.shadowfang = { unlocked = true, clears = 0 } end))
  T.eq(fresh.profile.dungeons.wailing_caverns, nil)
  T.eq(ns.Profile.isUnlocked(fresh.profile, "wailing_caverns"), false)
  T.eq(Save.migrate({ version = 11, profile = { dungeons = { shadowfang = "x", blackfathom = 3 } } }).version, Save.CURRENT)
end)

T.test("a veteran's opened Wailing Caverns still pays its one-time Candles: 1 per stage, 3 for the first clear, medals", function()
  local db = newDb()
  local p = db.profile
  for _, k in ipairs({ "westfall", "ragefire", "deadmines", "shadowfang" }) do p.dungeons[k] = { unlocked = true, clears = 1 } end
  p.dungeons.wailing_caverns = nil
  db.version = 11
  db = Game.init(db)
  p = db.profile
  local firstClears, medals = 0, 0
  for _, s in ipairs(Stages.list("wailing_caverns")) do
    assert(Game.startRun(db, "wailing_caverns", 50 + s.index, { stage = Stages.runKey(s) }))
    while db.run do winFloor(db) end
    local rw = db.lastResult
    T.eq(rw.firstClear, true, (s.key or "main") .. " is a first clear")
    local stageCandles = 0
    for _, g in ipairs(rw.currency and rw.currency.grants or {}) do
      if g.source == "firstClear" then stageCandles = stageCandles + g.amount end
      if g.source == "medal" then medals = medals + g.amount end
    end
    T.eq(stageCandles, s.main and ns.Economy.SOURCES.firstClear.amount or Stages.FIRST_CLEAR_CANDLES, s.key or "main")
    firstClears = firstClears + stageCandles
    if s.main then
      T.eq(T.noIdols(rw.items), { "glowing_shard" }, "the trophy is still there to win")
      T.ok(p.medals.wailing_caverns and p.medals.wailing_caverns.cleared, "the Cleared medal")
    end
  end
  T.eq(firstClears, 3 * Stages.FIRST_CLEAR_CANDLES + ns.Economy.SOURCES.firstClear.amount, "3 stages and the dungeon")
  T.ok(medals >= ns.Economy.SOURCES.medal.amount, "at least the Cleared medal's Candle")
end)
