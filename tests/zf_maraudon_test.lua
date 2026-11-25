local T, ns = ...
-- #91: Zul'Farrak and Maraudon. The chain after Uldaman, the stairs' waves with Bly's crew, the Mallet's summon,
-- Zum'rah's graves, Maraudon's corrupted waters, Celebras redeemed, and the two 4-star evolutions.
local Board, Game, Profile, Run, Stages, Util = ns.Board, ns.Game, ns.Profile, ns.Run, ns.Stages, ns.Util

local function newDb()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  db.profile.tutorial.drag = true
  return db
end

local function onFloor(key, floor, opts)
  local db = newDb()
  db.profile.dungeons[key] = { unlocked = true, clears = opts and opts.heroic and 1 or 0 }
  Stages.markCleared(db.profile.dungeons[key], key)
  if opts and opts.heroic then db.profile.medals[key] = { cleared = true } end
  local run = assert(Game.startRun(db, key, 91, opts))
  run.floor = floor
  Run.spawnFloor(run, ns.RNG.new(91), {}, run.firstClear)
  run.hp, run.maxHp = 10 ^ 7, 10 ^ 7
  return db, run
end

local function event(events, key)
  for _, entry in ipairs(events) do if entry.type == key then return entry end end
end

local function count(events, key)
  local n = 0
  for _, entry in ipairs(events) do if entry.type == key then n = n + 1 end end
  return n
end

-- A move that matches nothing: the turn passes, the enemies act, nothing is hit.
local function move(db)
  local run = db.run
  run.board = Board.fromRows({ "FINLDH", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL" })
  run.status.noSkyfall = { turns = 1 }
  for _, e in ipairs(run.enemies) do
    if not e.dead then e.cd = 99 end -- the enemies wait, so a long test never ends in a defeat or a bind
  end
  return Game.submitMove(db, { 1, 2 })
end

local function kill(run, i)
  local e = run.enemies[i]
  e.hp, e.dead, e.intent = 0, true, nil
end

-- An active that finishes enemy i (1 HP left): the way a kill reaches Run.reinforce outside a move.
local function finish(db, i)
  local run = db.run
  run.enemies[i].hp, run.enemies[i].def, run.enemies[i].status = 1, 0, {}
  run.target = i
  run.team[1].active, run.team[1].cd, run.team[1].atk = "coin_operated", 0, 10 ^ 6
  local ok, events = Game.useActive(db, 1)
  T.eq(ok, true)
  return events
end

T.test("#91: Uldaman opens Zul'Farrak and Zul'Farrak opens Maraudon, before the Proving Grounds", function()
  local order = {}
  for i, k in ipairs(ns.DungeonOrder) do order[k] = i end
  T.eq(order.zul_farrak, order.uldaman + 1)
  T.eq(order.maraudon, order.zul_farrak + 1)
  T.eq(order.sunken_temple, order.maraudon + 1) -- wave 10 merge: #92's Sunken Temple and Blackrock Depths follow
  T.eq(order.proving_grounds, #ns.DungeonOrder)
  T.eq(ns.Dungeons.zul_farrak.order, order.zul_farrak)
  T.eq(ns.Dungeons.maraudon.order, order.maraudon)
  T.eq(ns.Dungeons.uldaman.unlock, "zul_farrak")
  T.eq(ns.Dungeons.zul_farrak.unlock, "maraudon")
  T.eq(ns.Dungeons.maraudon.unlock, "sunken_temple", "Maraudon opens the Sunken Temple (wave 10 merge)")
  local levels = {}
  for _, s in ipairs(Stages.list("zul_farrak")) do levels[#levels + 1] = s.recommended end
  for _, s in ipairs(Stages.list("maraudon")) do levels[#levels + 1] = s.recommended end
  T.eq(levels, { 40, 41, 41, 42, 43, 44, 44, 45 })
  T.eq({ ns.Dungeons.zul_farrak.heroic.recommended, ns.Dungeons.maraudon.heroic.recommended }, { 43, 46 })
end)

T.test("#91: a save past Uldaman finds Zul'Farrak open at its first stage, with nothing granted", function()
  local db = newDb()
  local p = db.profile
  p.dungeons.uldaman = { unlocked = true, clears = 0 }
  T.eq(Game.init(db).profile.dungeons.zul_farrak, nil)
  p.dungeons.uldaman.clears = 1
  local before = Util.deepCopy(p)
  db = Game.init(db)
  p = db.profile
  T.eq(db.version, ns.Save.CURRENT)
  T.eq(p.dungeons.zul_farrak, { unlocked = true, clears = 0 })
  T.eq(Stages.frontier(p, "zul_farrak").key, "basilisk_pit")
  T.eq(p.dungeons.maraudon, nil)
  T.eq(p.gold, before.gold)
  T.eq(p.economy, before.economy)
  T.eq(p.items, before.items)
  T.eq(Game.init(Util.deepCopy(db)).profile, p, "loading again changes nothing")
  p.dungeons.zul_farrak.clears = 1
  T.eq(Game.init(db).profile.dungeons.maraudon, { unlocked = true, clears = 0 })
end)

T.test("#91: Maraudon's main stage stays the Next goal until it is won, then the Sunken Temple is next", function()
  local db = newDb()
  local p = db.profile
  for _, key in ipairs(ns.DungeonOrder) do
    if key == "sunken_temple" then break end -- wave 10 merge: Maraudon opens #92's Temple
    p.dungeons[key] = { unlocked = true, clears = key == "maraudon" and 0 or 1 }
    Stages.markCleared(p.dungeons[key], key)
  end
  p.gold = 0
  for _, entry in pairs(p.collection) do entry.level = 50 end
  local goal = Game.nextGoal(db)
  T.eq(goal.target, "maraudon")
  T.eq(goal.text, "Clear Maraudon to open The Sunken Temple.")
  p.dungeons.maraudon.clears = 1
  db = Game.init(db)
  T.eq(ns.Goals.context(db).frontier.key, "sunken_temple")
end)

T.test("#91: the stairs start with the first wave and Bly's crew wears the trolls down without a kill", function()
  local db, run = onFloor("zul_farrak", 5)
  T.eq(#run.enemies, 2)
  T.eq(run.enemies[1].key, "sandfury_axe_thrower")
  T.eq(run.enemies[2].key, "sandfury_blood_drinker")
  T.eq(run.enemies[1].wave, 1)
  local top = run.enemies[1].hp >= run.enemies[2].hp and 1 or 2
  local before = run.enemies[top].hp
  local events = move(db)
  local strike = event(events, "allyStrike")
  T.eq(strike.ally, "bly_crew")
  T.eq(strike.enemy, top, "the crew strikes the troll with the most HP")
  T.eq(strike.amount, math.floor(run.enemies[top].maxHp * ns.AllyDefs.bly_crew.strike))
  T.eq(run.enemies[top].hp, before - strike.amount)
  T.eq(strike.who, ns.AllyDefs.bly_crew.crew[(run.turn % 5) + 1].name, "the crew takes turns")
  run.enemies[top].hp = 2
  for i, e in ipairs(run.enemies) do if i ~= top then e.hp = 1 end end
  move(db)
  for _, e in ipairs(run.enemies) do T.ok(not e.dead and e.hp >= 1, "a crew strike never kills") end
end)

T.test("#91: each wave comes down on time, waits while the stage is full, and fills the fallen trolls' places", function()
  local db, run = onFloor("zul_farrak", 5)
  T.eq(event(move(db), "reinforcements"), nil, "turn 1: the next wave is not due")
  T.eq(event(move(db), "reinforcements"), nil, "turn 2: due, but two trolls stand and one place is free")
  kill(run, 1)
  local events = move(db)
  local joined = event(events, "reinforcements")
  T.eq({ joined.wave, joined.waves }, { 2, 3 })
  T.eq(joined.joined[1].slot, 1, "the first newcomer takes the fallen troll's place")
  T.eq(joined.joined[2].slot, 3, "the second takes the free place")
  T.eq(run.enemies[1].key, "sandfury_witch_doctor")
  T.eq(run.enemies[3].key, "sandfury_shadowhunter")
  T.eq(#run.enemies, Run.MAX_ENEMIES)
  T.eq(run.enemies[1].cd, run.enemies[1].cdMax, "newcomers get their full countdown")
  -- A reload in the middle of the stairs changes nothing.
  db = Game.init(Util.deepCopy(db))
  T.eq(db.run.enemies, run.enemies)
  run = db.run
  -- An empty stage brings the next wave at once, even by an active.
  kill(run, 2)
  kill(run, 3)
  events = finish(db, 1)
  joined = event(events, "reinforcements")
  T.eq(joined.wave, 3)
  T.eq(event(events, "floorClear"), nil, "the stairs hold while waves remain")
  T.eq(run.floor, 5)
  T.eq({ run.enemies[1].key, run.enemies[2].key }, { "nekrum_gutchewer", "shadowpriest_sezz_ziz" })
  -- The last wave down: the floor clears and Bly turns on you.
  kill(run, 2)
  events = finish(db, 1)
  T.eq(event(events, "reinforcements"), nil)
  T.ok(event(events, "floorClear"), "the stairs are held")
  T.eq(run.floor, 6)
  T.eq(run.enemies[2].key, "sergeant_bly")
end)

T.test("#91: the stairs name every wave enemy as boss and adds for the Book and the drops", function()
  local spec = ns.Dungeons.zul_farrak.floors[5]
  local listed = { [spec.boss] = true }
  for _, k in ipairs(spec.adds) do listed[k] = true end
  for _, wave in ipairs(spec.waves) do
    T.ok(#wave <= Run.MAX_ENEMIES, "a wave fits the stage")
    for _, k in ipairs(wave) do T.ok(listed[k], k .. " is listed") end
  end
  T.ok(listed.sandfury_witch_doctor, "the Witch Doctor drops from the stairs")
end)

T.test("#91: the Mallet rings when Velratha falls, and Gahz'rilla rises without a floor clear", function()
  local db, run = onFloor("zul_farrak", 4)
  T.eq(#run.enemies, 1)
  T.eq(run.enemies[1].key, "hydromancer_velratha")
  T.eq(event(move(db), "reinforcements"), nil)
  local events = finish(db, 1)
  local joined = event(events, "reinforcements")
  T.eq(joined.summon, "mallet")
  T.eq(joined.joined[1].enemy.key, "gahz_rilla")
  T.eq(event(events, "floorClear"), nil)
  T.eq(run.floor, 4)
  T.eq(run.enemies[2].chance, 1, "a first clear's boss recruit is certain")
end)

T.test("#91: Zum'rah raises a zombie at 70% and a dead hero at 35%", function()
  local db, run = onFloor("zul_farrak", 3)
  run.enemies[1].hp = run.enemies[1].maxHp * 0.69
  local joined = event(move(db), "reinforcements")
  T.eq(joined.joined[1].enemy.key, "zul_farrak_zombie")
  run.enemies[1].hp = run.enemies[1].maxHp * 0.3
  joined = event(move(db), "reinforcements")
  T.eq(joined.joined[1].enemy.key, "zul_farrak_dead_hero")
end)

T.test("#91: Maraudon's water turns orbs to Poison after each move, up to the board's cap", function()
  local db, run = onFloor("maraudon", 1)
  local events = move(db)
  local seep = event(events, "watersSeep")
  T.eq(#seep.changed, ns.Dungeons.maraudon.waters.orbs)
  for _, i in ipairs(seep.changed) do T.eq(run.board.cells[i], "poison") end
  -- At the cap nothing more turns.
  for _ = 1, 12 do move(db) end
  T.ok((Board.counts(run.board).poison or 0) <= Board.poisonMax(run.board))
  -- No other dungeon has water: Uldaman draws nothing and logs nothing.
  local udb, urun = onFloor("uldaman", 1)
  T.eq(ns.Allies.watersOrbs(urun), 0)
  T.eq(count(move(udb), "watersSeep"), 0)
  -- Heroic Foul Waters keeps the water foul after Celebras is free.
  local _, hrun = onFloor("maraudon", 1, { heroic = true })
  T.eq(ns.Allies.watersOrbs(hrun), 1)
  hrun.ally = "celebras"
  T.eq(ns.Allies.watersOrbs(hrun), 1, "Foul Waters outlasts the redemption")
end)

T.test("#91: Celebras falls, is redeemed and cleans the water; he heals the team for the rest of the run", function()
  local db, run = onFloor("maraudon", 4)
  T.eq(run.enemies[1].key, "celebras_the_cursed")
  run.board = Board.fromRows({ "PINLDH", "DHLPFI", "LFHDIN", "INDHLF", "NDIFHP" })
  local events = finish(db, 1)
  local redeemed = event(events, "redeemed")
  T.eq(redeemed.ally, "celebras")
  T.eq(#redeemed.changed, 3, "every Poison orb turns to Heal")
  T.eq(Board.counts(run.board).poison, nil)
  T.eq(run.ally, "celebras")
  T.ok(event(events, "floorClear"), "the floor clears after the redemption")
  T.eq(run.earned.drops[1], "celebras", "the first clear brings Celebras the Redeemed")
  -- The next floor: no more poison, and Celebras heals after each move.
  run.hp = run.maxHp - 10 ^ 6
  events = move(db)
  T.eq(count(events, "watersSeep"), 0, "the water runs clean")
  local heal = event(events, "allyHeal")
  T.eq(heal.amount, math.floor(run.maxHp * ns.AllyDefs.celebras.heal))
  T.eq(ns.Allies.watersOrbs(run), 0)
  -- He stays after a reload; an ally this build does not know is dropped.
  db = Game.init(Util.deepCopy(db))
  T.eq(db.run.ally, "celebras")
  db.run.ally = "nobody"
  T.eq(Run.validate(db.run), true)
  T.eq(db.run.ally, nil)
end)

T.test("#91: Gahz'rilla and Theradras evolve with their dungeons' trophies into 4-stars", function()
  local db = newDb()
  for _, row in ipairs({ { "zul_farrak", "gahz_rilla", "mallet_of_zul_farrak", 42 },
                        { "maraudon", "princess_theradras", "gemshard_heart", 45 } }) do
    local key, boss, trophy, level = unpack(row)
    db.profile.dungeons[key] = { unlocked = true, clears = 0 }
    Stages.markCleared(db.profile.dungeons[key], key)
    assert(Game.startRun(db, key, 91))
    Game._finishRun(db, "victory", {})
    T.eq(db.profile.items[trophy], 1)
    local uid = Profile.addCreature(db.profile, boss, 0)
    db.profile.collection[uid].level = level
    db.profile.gold = 10000
    T.eq(Game.evolve(db, uid), true)
    local evolved = db.profile.collection[uid]
    T.eq(evolved.key, boss .. "_ascended")
    T.eq(ns.Creatures[evolved.key].rarity, 4)
    T.eq(ns.Progression.maxLevel(evolved.key), 50)
    T.eq(ns.Latent.slots(evolved), 6)
  end
end)

T.test("#91: the stairs and the double-cross carry their own banners", function()
  local f = ns.Dungeons.zul_farrak.floors
  T.ok(f[5].banner and f[5].banner.title, "the stairs")
  T.ok(f[6].banner and f[6].banner.title, "Bly's double-cross")
  T.eq(f[6].boss, "sergeant_bly")
end)
