local ADDON, ns = ...
-- Run construction: team snapshot, floor spawning, validation. Pure.
-- A run holds only plain tables (no references to Content tables), so it survives SavedVariables.

local Run = {}
ns.Run = Run

local floor = math.floor
local Util = ns.Util

-- The default board size of a new run. Each run's board carries its own cols and rows (Core/Board.lua), so a
-- saved run keeps its size; the only sizes a run may carry are listed here (refused otherwise, see Run.validate).
Run.COLS, Run.ROWS = 6, 5
Run.BOARD_SIZES = { { 6, 5 }, { 7, 6 } }

function Run.isBoardSize(cols, rows)
  for _, s in ipairs(Run.BOARD_SIZES) do
    if cols == s[1] and rows == s[2] then return true end
  end
  return false
end

-- Actives start a run partly charged: cd = max(1, cdMax - START_CHARGE).
Run.START_CHARGE = 2

function Run.startCd(cdMax)
  return math.max(1, (cdMax or 0) - Run.START_CHARGE)
end

-- The stats a creature brings to a run, the one source every screen shows (#53): its level stats with plus
-- points and limit break (Progression.stats), then its stat awakenings and stat latents in one rounding pass
-- (Awaken.applyStats). `level` (optional) previews another level of the same entry (Train's "Lv 20 -> 21").
-- Returns { hp, atk, rcv, base = { hp, atk, rcv }, awakenings = list|nil, latents = list|nil } where `base` is
-- the stats before awakenings and latents, for a tooltip breakdown. An entry without a known creature gets zeros.
-- Only the unlocked awakenings count (#54): `entry.awoken` of them, from the start of the list (nil = all of them).
function Run.shownStats(entry, level)
  local c = ns.Creatures[entry.key]
  if not c then return { hp = 0, atk = 0, rcv = 0, base = { hp = 0, atk = 0, rcv = 0 } } end
  local awakenings
  if ns.Awoken then awakenings = ns.Awoken.list(entry) else awakenings = ns.Awaken.copyList(c.awakenings) end
  -- Latent awakenings (#34): the entry's own list; its stat latents count like stat awakenings.
  local latents = ns.Awaken.copyList(entry.latents)
  local base = ns.Progression.stats(entry.key, level or entry.level or 1, entry)
  local s = base
  if awakenings or latents then s = ns.Awaken.applyStats({ awakenings = awakenings, latents = latents }, base) end
  return { hp = s.hp, atk = s.atk, rcv = s.rcv, base = { hp = base.hp, atk = base.atk, rcv = base.rcv },
    awakenings = awakenings, latents = latents }
end

-- Snapshot of one collection entry as a team member. Awakenings (#5): the creature's unlocked ones are copied
-- (`awakenings`, nil when none are) and its stat awakenings are in hp / atk / rcv (Run.shownStats). `awoken` is
-- the entry's count (#54, nil = all), kept so a screen showing the member shows the same awakenings.
function Run.member(entry)
  local c = ns.Creatures[entry.key]
  local s = Run.shownStats(entry)
  local awakenings, latents = s.awakenings, s.latents
  local cdMax = ns.Progression.cdMax(c.active, entry.skill or 0)
  return {
    uid = entry.uid, key = entry.key, level = entry.level or 1, skill = entry.skill or 0,
    hp = s.hp, atk = s.atk, rcv = s.rcv,
    attr = c.attr, sub = c.sub, family = c.family, family2 = c.family2,
    active = c.active, leader = c.leader, cd = Run.startCd(cdMax), cdMax = cdMax, bound = 0,
    plus = entry.plus and Util.deepCopy(entry.plus) or nil, limitBreak = entry.limitBreak,
    awakenings = awakenings, latents = latents, awoken = entry.awoken,
  }
end

-- Skill Boost (#5): every active of the team starts `boost` turns more charged, but never ready before the
-- first move (at least 1, the rule Run.startCd keeps). Members are run snapshots; changes them in place.
function Run.applySkillBoost(team)
  local boost = ns.Awaken.skillBoost(ns.Awaken.teamCounts(team))
  if boost <= 0 then return 0 end
  for _, m in ipairs(team) do
    if type(m.cd) == "number" and m.cd > 1 then m.cd = math.max(1, m.cd - boost) end
  end
  return boost
end

-- Members for a list of uids (leader first). Missing uids are skipped. None of them is the helper: the helper is
-- always borrowed (#62, Run.borrowedMember).
function Run.members(profile, uids)
  local out = {}
  for _, uid in ipairs(uids) do
    local entry = profile.collection[uid]
    if entry and ns.Creatures[entry.key] then out[#out + 1] = Run.member(entry) end
  end
  return out
end

-- A borrowed helper (#39, #62) as a team member: the record's creature at its level and skill level, every stat
-- recomputed here from Content. No uid (it is not in the collection, so it earns no XP), flagged as the
-- helper, and `borrowed = { from = name }` says whose it is (`source`, when the record says, is kept:
-- "adventurer" for a wandering adventurer). The record must already be Helpers.sanitize'd.
function Run.borrowedMember(record)
  -- awoken (#54): the record's count; nil (an older peer) means every awakening is unlocked.
  local m = Run.member({ key = record.key, level = record.level, skill = record.skill, awoken = record.awoken })
  m.uid = nil
  m.helper = true
  m.borrowed = { from = record.from, source = record.source }
  return m
end

-- The members of a profile team (leader first): the team's own slots 1 to 5, then, with `borrowed` (a sanitized
-- helper record), the helper as the last member (#62: a team of six). A team with nobody of its own gets no helper
-- (an empty list, so the run is refused as usual). Without `borrowed` the team plays without a helper.
function Run.teamMembers(profile, teamIdx, borrowed)
  -- Skill Boost awakenings (#5) charge every member first; then the team's assists and badge (#9, #37):
  -- an assisted member restarts from its inherited skill with the same awakening charge, so nobody is boosted twice.
  local out = Run.members(profile, ns.Profile.teamUids(profile, teamIdx))
  if borrowed and #out > 0 then out[#out + 1] = Run.borrowedMember(borrowed) end
  Run.applySkillBoost(out)
  return ns.TeamConfig.applyMembers(profile, teamIdx, out)
end

-- Team totals under the leader and helper static multipliers: maxHp, rcv (both integers).
function Run.teamTotals(members, badge)
  local defs = ns.Skills.teamLeaderDefs(members)
  local hp, rcv = 0, 0
  for _, m in ipairs(members) do
    -- Temporary attack attributes do not rewrite the HP/RCV snapshot during a leader swap.
    local statsMember = m
    if m.attributeChange then
      statsMember = Util.copy(m)
      statsMember.attr = m.attributeChange.original
    end
    local _, hm, rm = ns.Skills.staticMults(defs, statsMember)
    hp = hp + floor(m.hp * hm)
    rcv = rcv + m.rcv * rm
  end
  return ns.TeamConfig.totals(hp, floor(rcv + 0.5), badge)
end

-- One enemy instance. scale multiplies HP and ATK (atkScale, when given, replaces it for ATK).
-- firstClear: bosses drop at 100%. bossDrop (optional): a recruiting boss's chance otherwise
-- (default ns.BOSS_REPEAT_DROP; Heroic runs pass dungeon.heroic.bossDrop).
function Run.makeEnemy(key, scale, firstClear, atkScale, bossDrop)
  local d = ns.Enemies[key]
  scale = scale or 1
  atkScale = atkScale or scale
  local hp = floor(d.hp * scale + 0.5)
  local dropRate = d.dropRate
  if d.boss and d.recruit then dropRate = firstClear and 1 or (bossDrop or ns.BOSS_REPEAT_DROP) end
  local e = {
    key = key, name = d.name, attr = d.attr, boss = d.boss or nil,
    hp = hp, maxHp = hp, atk = floor(d.atk * atkScale + 0.5), def = d.def or 0, elite = d.elite or nil,
    cd = d.cd or 2, cdMax = d.cd or 2, step = 1, dead = false,
    pattern = Util.deepCopy(d.pattern), thresholds = d.thresholds and Util.deepCopy(d.thresholds) or nil,
    recruit = d.recruit, dropRate = dropRate, chance = d.recruit and dropRate or nil,
    status = {},
  }
  return e
end

-- The dungeon's heroic spec when the run is a Heroic run (Revision 4), else nil.
function Run.heroicSpec(run)
  if type(run) ~= "table" or run.heroic ~= true then return nil end
  local d = ns.Dungeons[run.dungeon]
  return d and type(d.heroic) == "table" and d.heroic or nil
end

-- Heroic hazards (locked and Poison orbs): `heroic.hazards = { [enemyKey] = { actionKey, ... } }` puts those
-- actions at the front of that enemy's pattern for a Heroic run (a floor lasts two or three moves, so a hazard at
-- the back would rarely get cast). Normal runs never reach this (h is nil), so their
-- enemies, patterns and RNG draws are untouched. No RNG.
function Run.applyHazards(h, e)
  local list = type(h) == "table" and type(h.hazards) == "table" and h.hazards[e.key] or nil
  if type(list) ~= "table" then return end
  for k, key in ipairs(list) do table.insert(e.pattern, k, key) end
end

local function scaledEnemy(run, key, scale, firstClear)
  local h = Run.heroicSpec(run)
  local e = Run.makeEnemy(key, scale * (h and h.hpMult or 1), firstClear,
    scale * (h and h.atkMult or 1), h and h.bossDrop or nil)
  -- #93: a tournament enemy takes its floor's strength and never recruits (Core/Tournament.lua).
  if run.tournament and ns.Tournament then ns.Tournament.shape(run, e) end
  if run.heroic and ns.Enemies[key].heroicPattern then
    e.pattern = Util.deepCopy(ns.Enemies[key].heroicPattern)
  end
  ns.Combat.applyBloodmoon(run, e)
  Run.applyHazards(h, e)
  return e
end

-- Picks and builds the enemies of the run's current floor. Returns the list (without intents).
-- A Heroic run multiplies every enemy's HP and ATK (bosses included) by the heroic hpMult/atkMult.
-- The floor is the run's stage's (#64, Core/Stages.lua; the main stage's floors are the dungeon's own).
function Run.floorEnemies(run, rng, firstClear)
  local dungeon = ns.Dungeons[run.dungeon]
  local spec = ns.Stages.floors(run)[run.floor]
  local keys, scales = {}, {}
  local waits -- #85: [index] = the key that enemy waits for
  if run.floor == 1 and run.tutorial and dungeon.tutorial then
    -- The tutorial floor (Revision 3): sturdier but weak enemies with scripted first countdowns.
    local tut = dungeon.tutorial
    local out = {}
    local leader = run.team and run.team[1]
    local pair = tut.enemiesBy and leader and tut.enemiesBy[leader.attr] or tut.enemies
    for k, key in ipairs(pair) do
      local e = Run.makeEnemy(key, tut.hpScale or tut.scale or 1, firstClear, tut.atkScale or tut.scale or 1)
      e.firstCd = tut.firstCd and tut.firstCd[k] or nil
      e.endure = tut.endure and tut.endure[k] or nil
      out[k] = e
    end
    return out
  elseif spec.waves then
    -- #91: the stairs. Only the first wave stands at the start; Run.reinforce brings the rest.
    for _, k in ipairs(spec.waves[1]) do
      keys[#keys + 1] = k
      scales[#scales + 1] = k == spec.boss and (spec.bossScale or 1) or (spec.scale or 1)
    end
  elseif spec.boss or spec.bossPool then -- #92: the Ring of Law picks once when the floor spawns.
    local boss = spec.boss or spec.bossPool[rng:int(1, #spec.bossPool)]
    for _, k in ipairs(spec.adds or {}) do
      keys[#keys + 1] = k
      scales[#scales + 1] = spec.scale or 1
    end
    -- The boss stands in the middle when there are adds on both sides, else first.
    -- #86: only the sentry is present until the gong floor calls its boss.
    -- #91: likewise the Mallet's floor, until the pool's keeper has fallen; #92: and the statue circle's Atal'alarion.
    if not spec.gong and not spec.summon and not spec.statues then
      table.insert(keys, (#keys >= 2) and 2 or 1, boss)
      table.insert(scales, (#scales >= 2) and 2 or 1, spec.bossScale or 1) -- #67: a boss is unscaled unless its floor says so
    end
    -- #85: `waiting` enemies stand at the back (after the rest) until the boss falls (Combat.checkWaiting). A waiting
    -- boss (Whitemane) is scaled like the boss, any other like the adds.
    for _, k in ipairs(spec.waiting or {}) do
      keys[#keys + 1] = k
      scales[#scales + 1] = ns.Enemies[k].boss and (spec.bossScale or 1) or (spec.scale or 1)
      waits = waits or {}
      waits[#keys] = boss
    end
  else
    -- An elite (Revision 3) always spawns first, next to the pool picks.
    if spec.elite then
      keys[#keys + 1] = spec.elite
      scales[#scales + 1] = spec.scale or 1
    end
    local n = rng:int(spec.count[1], spec.count[2])
    for _ = 1, n do
      keys[#keys + 1] = spec.pool[rng:int(1, #spec.pool)]
      scales[#scales + 1] = spec.scale or 1
    end
  end
  local out = {}
  for k, key in ipairs(keys) do
    out[k] = scaledEnemy(run, key, scales[k], firstClear)
    if waits and waits[k] then out[k].waiting = waits[k] end -- #85
    if spec and spec.waves then out[k].wave, out[k].joined = 1, run.turn end -- #91
  end
  return out
end

-- #91: the stage shows at most this many enemies; a wave that would not fit waits on the stairs.
Run.MAX_ENEMIES = 3

-- #86: join after the enemy phase, so newcomers get their full visible countdown.
-- The slots themselves record which enemies have joined, including dead ones. Nothing can respawn on reload.
function Run.reinforce(run, rng, events, combos)
  local spec = ns.Stages.floors(run)[run.floor]
  if not (spec and (spec.gong or spec.guardians or spec.summon or spec.waves or spec.statues)) then return false end
  local Combat = ns.Combat
  local joined, boss = {}, nil
  local present = {}
  for _, e in ipairs(run.enemies) do
    present[e.key] = true
    if e.key == spec.boss then boss = e end
  end
  local function join(key, scale, slot, wave)
    local e = scaledEnemy(run, key, scale, run.firstClear)
    if wave then e.wave, e.joined = wave, run.turn end
    Combat.setNextIntent(run, e, rng)
    slot = slot or #run.enemies + 1
    run.enemies[slot] = e
    joined[#joined + 1] = { slot = slot, enemy = Util.deepCopy(e) }
  end

  local gold, wave
  if spec.waves then
    -- #91, the stairs: the next wave comes down `every` turns after the last one did, or at once when no enemy is
    -- standing. It takes the places of fallen enemies first (the stage holds Run.MAX_ENEMIES), and waits on the stairs
    -- while it would not fit. The wave numbers and arrival turns are saved on the enemies, so a reload changes nothing.
    local last, lastTurn, free = 0, 0, {}
    for i, e in ipairs(run.enemies) do
      local w = tonumber(e.wave) or 1
      if w > last then last = w end
      if (tonumber(e.joined) or 0) > lastTurn then lastTurn = tonumber(e.joined) or 0 end
      if e.dead then free[#free + 1] = i end
    end
    local nxt = spec.waves[last + 1]
    local due = nxt and (Combat.alive(run) == 0 or run.turn - lastTurn >= (spec.every or 2))
    if due and #free + (Run.MAX_ENEMIES - #run.enemies) >= #nxt then
      wave = last + 1
      for k, key in ipairs(nxt) do
        join(key, key == spec.boss and (spec.bossScale or 1) or (spec.scale or 1), free[k], wave) -- as floors scale a boss
      end
    end
  elseif spec.statues and not boss then -- #92: only the last statue calls Atal'alarion.
    if ns.TempleDepths.statues(run, spec, combos, events) then join(spec.boss, spec.bossScale or 1) end
  elseif (spec.gong or spec.summon) and not boss then
    for _, combo in ipairs(spec.gong and combos or {}) do
      if combo.type == "holy" and #combo.cells >= spec.gong.orbs then
        gold = spec.gong.gold
        break
      end
    end
    if gold or Combat.alive(run) == 0 then
      join(spec.boss, spec.bossScale or 1)
      run.earned.gold = run.earned.gold + (gold or 0)
    end
  elseif spec.guardians and boss and not boss.dead then
    for _, guardian in ipairs(spec.guardians) do
      local below = (run.heroic and guardian.heroicBelow) or guardian.below
      if not present[guardian.key] and boss.hp <= boss.maxHp * below then
        join(guardian.key, spec.bossScale or 1)
      end
    end
  end
  if #joined == 0 then return false end
  -- #91: newcomers' recruit chances include the pity (no RNG; the wave Witch Doctors drop at their real rate).
  Combat.refreshChances(run)
  for _, entry in ipairs(joined) do entry.enemy.chance = run.enemies[entry.slot].chance end
  events[#events + 1] = { type = "reinforcements", joined = joined, gong = spec.gong ~= nil, gold = gold,
    summon = spec.summon, wave = wave, waves = wave and #spec.waves or nil, -- #91: summon, wave and waves
    statues = spec.statues and true or nil } -- #92
  return true
end

-- Spawns the current floor: enemies, preemptive actions, intents. Appends floorStart (and any
-- preemptive enemyAction / intent) events.
function Run.spawnFloor(run, rng, events, firstClear)
  run.enemies = Run.floorEnemies(run, rng, firstClear)
  run.target = nil
  local Combat = ns.Combat
  Combat.refreshChances(run)
  for _, e in ipairs(run.enemies) do
    Combat.setNextIntent(run, e, rng)
    local d = ns.Enemies[e.key]
    -- setNextIntent already applied Combat.countdown (Heroic "restless"); a first countdown replaces it.
    if e.firstCd then e.cd = Combat.countdown(run, e.firstCd); e.firstCd = nil
    elseif d.firstCd then e.cd = Combat.countdown(run, d.firstCd) end
  end
  if run.floor == 1 and run.tutorial and ns.Dungeons[run.dungeon].tutorial then
    Run.calibrateTutorial(run, rng.state)
  end
  Run.startSong(run)
  local spec = ns.Stages.floors(run)[run.floor]
  ns.TempleDepths.start(run, spec) -- #92
  events[#events + 1] = { type = "floorStart", floor = run.floor, floors = run.floors,
    enemies = Util.deepCopy(run.enemies), song = run.status and Util.deepCopy(run.status.song) or nil,
    endgame = run.endgame and Util.deepCopy(run.endgame) or nil, ring = spec.bossPool and true or nil }
  for i, e in ipairs(run.enemies) do
    local d = ns.Enemies[e.key]
    local actions = {}
    local first = run.heroic and d.heroicPreemptive or d.preemptive
    if first then actions[#actions + 1] = first end
    if run.heroic and d.heroicTeamAction then actions[#actions + 1] = d.heroicTeamAction end
    for _, preemptive in ipairs(actions) do
      local keepIntent, keepCd = e.intent, e.cd
      e.override = preemptive
      e.intent = Combat.makeIntent(run, e, rng)
      Combat.enemyAct(run, i, rng, events, true)
      e.intent, e.cd = keepIntent, keepCd
      events[#events + 1] = { type = "intent", enemy = i, intent = Util.deepCopy(e.intent), cd = e.cd }
    end
  end
end

-- #76, Naralex's Awakening (Wailing Caverns): a floor with `song = { turns, below }` starts the Disciple's song on the
-- team (run.status.song = { left, turns, below }); any other floor ends it. Game.submitMove counts it down. No RNG.
function Run.startSong(run)
  if type(run.status) ~= "table" then return end
  local spec = ns.Stages.floors(run)[run.floor]
  local song = type(spec) == "table" and type(spec.song) == "table" and spec.song or nil
  local n = song and tonumber(song.turns)
  if n and n >= 1 then
    run.status.song = { left = floor(n), turns = floor(n), below = tonumber(song.below) or 0.5 }
  else
    run.status.song = nil
  end
end

-- A saved song (Run.validate): a malformed one is dropped, never a reason to drop the run.
function Run.repairSong(st)
  local s = st.song
  if s == nil then return end
  local left, n, below = type(s) == "table" and tonumber(s.left), type(s) == "table" and tonumber(s.turns),
    type(s) == "table" and tonumber(s.below)
  if left and n and below and left >= 1 and n >= left and n <= 99 and below > 0 and below < 1 then
    st.song = { left = floor(left), turns = floor(n), below = below }
  else
    st.song = nil
  end
end

-- The tutorial floor's HP (Revision 3). The scripted first move's damage differs 3-5x between the
-- starter squads (and with the skyfall it happens to get), so the enemies' HP is sized from an exact
-- dry run of that move: the same board, path and RNG state submitMove will use. The left enemy (the
-- default target) keeps `tutorial.leftHp` (> 1) times what the scripted move does to it, so
-- move 1 never clears the floor; the right enemy, which hits on move 2, gets `tutorial.rightHp` times
-- what the whole move would do to it. Never below the enemy's own scaled HP. rngState = the run's
-- RNG state at the end of the spawn (spawning tutorial enemies draws nothing).
function Run.calibrateTutorial(run, rngState)
  local tut = ns.Dungeons[run.dungeon].tutorial
  if not (tut and tut.path and tut.leftHp and tut.rightHp) then return end
  local Board, Combat = ns.Board, ns.Combat
  local b = Board.copy(run.board)
  Board.applyPath(b, tut.path)
  local res = Board.resolve(b, ns.RNG.new(rngState))
  local summary = Combat.summarize(res.combos)
  local plan = Combat.planAttacks(run, summary)
  -- Damage each enemy would take with endless HP: single-target attacks hit the leftmost enemy.
  local function onEnemy(i, singleToo)
    local e = run.enemies[i]
    local total = 0
    for _, a in ipairs(plan) do
      if a.mass or singleToo then
        total = total + math.max(1, floor(a.raw * ns.Orbs.mult(a.attr, e.attr) - (e.def or 0)))
      end
    end
    return total
  end
  for i, e in ipairs(run.enemies) do
    local hp
    if i == 1 then hp = onEnemy(1, true) * tut.leftHp
    else hp = onEnemy(i, true) * tut.rightHp + onEnemy(i, false) end
    hp = math.max(e.maxHp, floor(hp + 0.5))
    e.hp, e.maxHp = hp, hp
  end
end

-- A new run (state only; Game.startRun handles ids, the profile and events).
-- opts: { id, tutorial, firstClear, heroic, borrowed, stage } (heroic: the dungeon's Heroic version, Revision 4;
-- borrowed: a sanitized helper record that joins as slot 6 for this run, #39 and #62; stage: a lead-up stage key,
-- #64, nil for the main stage).
function Run.new(profile, dungeonKey, seed, opts)
  opts = opts or {}
  local dungeon = ns.Dungeons[dungeonKey]
  local stage = ns.Stages.get(dungeonKey, opts.stage)
  local team = Run.teamMembers(profile, nil, opts.borrowed)
  local badge = ns.TeamConfig.badge(profile)
  local maxHp, rcv = Run.teamTotals(team, badge)
  local run = {
    id = opts.id, dungeon = dungeonKey, stage = ns.Stages.runKey(stage), floor = 1, floors = #stage.floors, turn = 0,
    rng = ns.RNG.new(seed).state, seed = seed,
    tutorial = opts.tutorial and { step = 1 } or nil,
    hp = maxHp, maxHp = maxHp, rcv = rcv,
    team = team, target = nil, enemies = {}, badge = badge,
    status = { buffs = {} },
    earned = { xp = 0, gold = 0, drops = {}, items = {}, floors = 0 },
    pity = ns.Profile.pityCopy(profile), misses = {},
    firstClear = opts.firstClear or nil,
  }
  if opts.heroic and type(dungeon.heroic) == "table" then
    run.heroic = true
    run.modifier = Util.deepCopy(dungeon.heroic.modifier or {})
  end
  local rng = ns.RNG.new(run.rng)
  if run.tutorial and dungeon.tutorial then
    run.board = ns.Board.fromRows(dungeon.tutorial.board)
    run.tutorial.path = Util.copy(dungeon.tutorial.path)
  else
    -- The board's size: 6 x 5, or the 7 x 6 a leader grants (Skills.boardSizeOf, #48). The tutorial board above is always 6 x 5.
    local cols, rows = ns.Skills.boardSizeOf(team)
    run.board = ns.Board.fill(ns.Board.new(cols or Run.COLS, rows or Run.ROWS), rng)
  end
  run.rng = rng.state
  return run
end

------------------------------------------------------------------------ validation

local VALID_ORB = {}
for _, t in ipairs({ "fire", "frost", "nature", "holy", "shadow", "heal", "blight", "bomb", "poison" }) do VALID_ORB[t] = true end

-- Repairs the optional board maps (Core/Board.lua): drops malformed flood records, gives a bomb with no
-- state a short fuse and no damage (it still has to be dealt with, but cannot hurt), and drops state on
-- orbs that are not bombs. A board without the maps is left exactly as it is.
local function repairBoardMaps(b)
  local n = b.cols * b.rows
  if b.fx ~= nil then
    if type(b.fx) ~= "table" then b.fx = nil
    else
      for i, e in pairs(b.fx) do
        local ok = type(i) == "number" and i >= 1 and i <= n and type(e) == "table" and e.kind == "flooded"
          and type(e.turns) == "number" and e.turns >= 1
        if not ok then b.fx[i] = nil end
      end
      if next(b.fx) == nil then b.fx = nil end
    end
  end
  if b.meta ~= nil and type(b.meta) ~= "table" then b.meta = nil end
  for i = 1, n do
    local m = b.meta and b.meta[i]
    if b.cells[i] == "bomb" then
      if type(m) ~= "table" or type(m.fuse) ~= "number" or m.fuse < 1 then
        b.meta = b.meta or {}
        b.meta[i] = { fuse = 2, dmg = type(m) == "table" and tonumber(m.dmg) or 0 }
      elseif type(m.dmg) ~= "number" then m.dmg = 0 end
    elseif m ~= nil then
      b.meta[i] = nil
    end
  end
  if b.meta then
    for i in pairs(b.meta) do
      if type(i) ~= "number" or i < 1 or i > n then b.meta[i] = nil end
    end
    if next(b.meta) == nil then b.meta = nil end
  end
  -- Cell effects that are plain maps cell -> moves left (tape, clouds, spinners): in range, positive whole numbers.
  for kind in pairs(ns.Board.CELL_KINDS) do
    if b[kind] ~= nil then
      if type(b[kind]) ~= "table" then b[kind] = nil
      else
        for i, v in pairs(b[kind]) do
          if type(i) ~= "number" or i < 1 or i > n or i ~= math.floor(i) or type(v) ~= "number" or v < 1 or v ~= math.floor(v) then
            b[kind][i] = nil
          end
        end
        if next(b[kind]) == nil then b[kind] = nil end
      end
    end
  end
  -- Orb modifiers: only on a cell with an orb, only positive integer values.
  if b.mods ~= nil and type(b.mods) ~= "table" then b.mods = nil end
  if b.mods then
    for i, m in pairs(b.mods) do
      if type(i) ~= "number" or i < 1 or i > n or b.cells[i] == nil or type(m) ~= "table" then
        b.mods[i] = nil
      else
        for k, v in pairs(m) do
          if type(k) ~= "string" or type(v) ~= "number" or v < 1 then m[k] = nil end
          if k == "plus" and not ns.Board.isEnhanceable(b.cells[i]) then m[k] = nil end
        end
        if next(m) == nil then b.mods[i] = nil end
      end
    end
    if next(b.mods) == nil then b.mods = nil end
  end
end
Run._repairBoardMaps = repairBoardMaps

-- Is this run structurally sound enough to resume? Returns ok, reason.
function Run.validate(run)
  if type(run) ~= "table" then return false, "notTable" end
  if type(run.id) ~= "string" then return false, "id" end
  if not (ns.Dungeons and ns.Dungeons[run.dungeon]) then return false, "dungeon" end
  local d = ns.Dungeons[run.dungeon]
  -- #64: the run's stage (nil = the main stage, as every run saved before stages); one this build lacks is refused.
  if run.stage ~= nil and type(run.stage) ~= "string" then return false, "stage" end
  local stage = ns.Stages.ofRun(run)
  if not stage then return false, "stage" end
  local floors = stage.floors
  -- A whole floor of this stage (1.5, NaN and the infinities index no floor and used to throw further down).
  if type(run.floor) ~= "number" or run.floor ~= floor(run.floor) or run.floor < 1 or run.floor > #floors then
    return false, "floor"
  end
  if type(run.rng) ~= "number" then return false, "rng" end
  -- A downed run (the team fell and a continue is on offer, Game.continueRun) waits at 0 HP.
  if run.downed ~= nil and (run.downed ~= true or run.hp ~= 0) then run.downed = nil end
  if type(run.hp) ~= "number" or type(run.maxHp) ~= "number" or (run.hp <= 0 and not run.downed) then return false, "hp" end
  if run.continues ~= nil then
    local n = tonumber(run.continues)
    run.continues = (n and n >= 1) and math.floor(n) or nil
  end
  if type(run.rcv) ~= "number" then return false, "rcv" end
  if type(run.turn) ~= "number" then return false, "turn" end
  if run.floors ~= #floors then return false, "floors" end
  local b = run.board
  if type(b) ~= "table" or not Run.isBoardSize(b.cols, b.rows) or type(b.cells) ~= "table" then
    return false, "board"
  end
  for i = 1, b.cols * b.rows do
    if not VALID_ORB[b.cells[i]] then return false, "board" end
  end
  repairBoardMaps(b)
  -- A forced start (#25) must still be an orb a move can start from (a free orb with a free neighbour); anything else is dropped.
  if run.startCell ~= nil then
    local c = run.startCell
    if type(c) ~= "number" or c ~= math.floor(c) or c < 1 or c > b.cols * b.rows or not ns.Board.canStartFrom(b, c) then
      run.startCell = nil
    end
  end
  -- At most five own creatures and the helper (#62); a run saved before #62 has five members at most.
  if type(run.team) ~= "table" or #run.team == 0 or #run.team > ns.Profile.ROW_SIZE then return false, "team" end
  for _, m in ipairs(run.team) do
    if type(m) ~= "table" or not ns.Creatures[m.key] then return false, "team" end
    for _, f in ipairs({ "hp", "atk", "rcv" }) do
      if type(m[f]) ~= "number" then return false, "team" end
    end
    ns.Progression.repairUpgrades(m)
    if m.active and not ns.Actives[m.active] then return false, "team" end
    m.cd = tonumber(m.cd) or 0
    m.cdMax = tonumber(m.cdMax) or 0
    m.bound = tonumber(m.bound) or 0
    -- A borrowed helper (#39): the marker is optional; a malformed one is dropped, a kept one means no
    -- collection entry can be paid for this member (its uid is cleared, so it never earns XP).
    if m.borrowed ~= nil then
      if type(m.borrowed) ~= "table" or type(m.borrowed.from) ~= "string" then m.borrowed = nil
      else
        m.uid = nil
        if m.borrowed.source ~= nil and type(m.borrowed.source) ~= "string" then m.borrowed.source = nil end
      end
    end
    -- Awakenings (#5) are optional: a malformed list is repaired (strings only, nil when empty), never a reason
    -- to drop the run. An unknown key (a newer build's) is kept; the formulas skip it.
    m.awakenings = ns.Awaken.copyList(m.awakenings)
    m.latents = ns.Awaken.copyList(m.latents)
    -- The count of #54 is display only here (the list above is what plays): a bad one is dropped.
    if m.awoken ~= nil then
      local n = tonumber(m.awoken)
      m.awoken = (n and n == n and n >= 0 and n < 100) and floor(n) or nil
    end
  end
  if type(run.enemies) ~= "table" or #run.enemies == 0 then return false, "enemies" end
  local living = 0
  for _, e in ipairs(run.enemies) do
    if type(e) ~= "table" or not ns.Enemies[e.key] then return false, "enemies" end
    for _, f in ipairs({ "hp", "maxHp", "atk", "step", "cdMax" }) do
      if type(e[f]) ~= "number" then return false, "enemies" end
    end
    if type(e.pattern) ~= "table" or #e.pattern == 0 then return false, "enemies" end
    for _, k in ipairs(e.pattern) do if not ns.EnemyActions[k] then return false, "enemies" end end
    if not e.dead then
      living = living + 1
      if type(e.intent) ~= "table" or not ns.EnemyActions[e.intent.key] then return false, "intent" end
      if type(e.cd) ~= "number" then return false, "enemies" end
    end
    if type(e.status) ~= "table" then e.status = {} end
    -- #85: a waiting enemy names an enemy key; when it stepped in (a turn number); whether it has risen once.
    if e.waiting ~= nil and not (type(e.waiting) == "string" and ns.Enemies[e.waiting]) then e.waiting = nil end
    if e.arrived ~= nil and type(e.arrived) ~= "number" then e.arrived = nil end
    if e.risen ~= nil and e.risen ~= true then e.risen = nil end
    -- #91: the stairs' wave number and arrival turn (numbers, else dropped: the enemy counts as the first wave).
    if e.wave ~= nil and type(e.wave) ~= "number" then e.wave = nil end
    if e.joined ~= nil and type(e.joined) ~= "number" then e.joined = nil end
    -- #76: a form (the snake forms) names one of its definition's forms, else it is dropped (the default display).
    if e.form ~= nil then
      local forms = ns.Enemies[e.key].forms
      if type(e.form) ~= "string" or type(forms) ~= "table" or type(forms[e.form]) ~= "table" then e.form = nil end
    end
    for _, key in ipairs({ "damageVoid", "damageAbsorb", "resolve" }) do
      local s = e.status[key]
      if s ~= nil then
        if type(s) ~= "table" or type(s.threshold) ~= "number" or s.threshold ~= s.threshold
          or s.threshold <= 0 or s.threshold == math.huge or (key == "resolve" and s.threshold >= 1)
          or type(s.turns) ~= "number" or s.turns ~= s.turns or s.turns <= 0 or s.turns == math.huge then
          e.status[key] = nil
        else s.turns = math.max(1, floor(s.turns)) end
      end
    end
  end
  ns.TempleDepths.repair(run, floors[run.floor]) -- #92: an intact circle holds the floor even after the sentry falls.
  if living == 0 and not ns.TempleDepths.awaitingStatues(run, floors[run.floor]) then return false, "enemies" end
  -- Heroic (Revision 4): only `true` counts; the modifier is re-copied from content when it was lost.
  if run.heroic ~= nil and run.heroic ~= true then run.heroic = nil end
  if run.heroic then
    if type(d.heroic) ~= "table" then return false, "heroic" end
    if type(run.modifier) ~= "table" or type(run.modifier.key) ~= "string" then
      run.modifier = Util.deepCopy(d.heroic.modifier or {})
    end
  else
    run.modifier = nil
  end
  if type(run.status) ~= "table" then run.status = {} end
  if type(run.status.buffs) ~= "table" then run.status.buffs = {} end
  Run.repairTeamEffects(run)
  Run.repairSong(run.status) -- #76
  if ns.Allies then ns.Allies.repair(run) end -- #91: an ally this build does not know is dropped
  -- Active-skill statuses (optional; nil = none): banked extra combos and the no-skyfall timer.
  local bonus = tonumber(run.status.bonusCombos)
  run.status.bonusCombos = (bonus and bonus >= 1) and math.min(20, math.floor(bonus)) or nil
  local ns_ = run.status.noSkyfall
  local nsTurns = type(ns_) == "table" and tonumber(ns_.turns) or nil
  run.status.noSkyfall = (nsTurns and nsTurns >= 1) and { turns = math.min(20, math.floor(nsTurns)) } or nil
  run.materialEligible = run.materialEligible == true or nil
  local materialRng = tonumber(run.materialRng)
  run.materialRng = materialRng and materialRng == math.floor(materialRng) and materialRng >= 1 and materialRng < 2147483647 and materialRng or nil
  local latentRng = tonumber(run.latentRng)
  run.latentRng = latentRng and latentRng == math.floor(latentRng) and latentRng >= 1 and latentRng < 2147483647 and latentRng or nil
  local awakenRng = tonumber(run.awakenRng)
  run.awakenRng = awakenRng and awakenRng == math.floor(awakenRng) and awakenRng >= 1 and awakenRng < 2147483647 and awakenRng or nil
  local tomeRng = tonumber(run.tomeRng) -- #87: Core/Tomes.lua's drop stream
  run.tomeRng = tomeRng and tomeRng == math.floor(tomeRng) and tomeRng >= 1 and tomeRng < 2147483647 and tomeRng or nil
  if type(run.earned) ~= "table" then run.earned = {} end
  run.earned.xp = tonumber(run.earned.xp) or 0
  run.earned.gold = tonumber(run.earned.gold) or 0
  if type(run.earned.drops) ~= "table" then run.earned.drops = {} end
  if type(run.earned.items) ~= "table" then run.earned.items = {} end
  if type(run.pity) ~= "table" then run.pity = {} end
  if type(run.misses) ~= "table" then run.misses = {} end
  run.supplies = Run.repairSupplies(run.supplies)
  ns.TeamConfig.repairRun(run)
  return true
end

-- Cleans run.supplies: a list of { key = string, used = bool } (malformed entries dropped). A key this
-- build does not know is kept (it still goes back to the bag) but cannot be used.
function Run.repairSupplies(list)
  local out = {}
  if type(list) ~= "table" then return out end
  for _, s in ipairs(list) do
    if type(s) == "table" and type(s.key) == "string" then
      out[#out + 1] = { key = s.key, used = s.used == true }
    end
  end
  return out
end

-- Optional team effects need no migration. Repair never re-applies a saved swap.
function Run.repairTeamEffects(run)
  local function turns(s)
    return type(s) == "table" and type(s.turns) == "number" and s.turns == s.turns
      and s.turns >= 1 and s.turns < math.huge
  end
  for _, key in ipairs({ "atkDown", "rcvDown" }) do
    local s = run.status[key]
    if s ~= nil then
      if not turns(s) or type(s.reduce) ~= "number" or s.reduce ~= s.reduce or s.reduce < 0 or s.reduce > 1 then
        run.status[key] = nil
      else s.turns = floor(s.turns) end
    end
  end
  -- Awoken Bind (#17): optional { turns }.
  if run.status.awokenBind ~= nil then
    if turns(run.status.awokenBind) then run.status.awokenBind = { turns = math.min(99, floor(run.status.awokenBind.turns)) }
    else run.status.awokenBind = nil end
  end
  local swap = run.status.leaderSwap
  if swap ~= nil then
    local slot = type(swap) == "table" and swap.slot
    local validSlot = type(slot) == "number" and slot == floor(slot) and slot > 1
      and run.team[slot] and not run.team[slot].helper
    if not validSlot or not turns(swap) then
      if validSlot then ns.Combat.swapLeader(run, slot) end
      run.status.leaderSwap = nil
    else swap.turns = floor(swap.turns) end
  end
  for _, m in ipairs(run.team) do
    local s = m.attributeChange
    if s ~= nil then
      if not turns(s) or not ns.Combat.ATTRS[s.original] or not ns.Combat.ATTRS[m.attr] then
        m.attr, m.attributeChange = ns.Creatures[m.key].attr, nil
      else
        s.turns = floor(s.turns)
        if s.source ~= "active" and s.source ~= "enemy" then s.source = nil end
      end
    end
    -- Delayed cooldowns may legitimately exceed cdMax.
    if m.cd ~= m.cd or m.cd == math.huge or m.cd < 0 then m.cd = 0 end
    m.cd = floor(m.cd)
  end
end
