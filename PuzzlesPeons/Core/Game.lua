local ADDON, ns = ...
-- The commit layer: the only code that mutates db. Every function mutates db synchronously and
-- returns an event log (see docs/ARCHITECTURE.md). Pure: no WoW API, no clock.
-- Randomness comes only from the run's RNG (run.rng); every function that draws writes it back.

local Game = {}
ns.Game = Game

local Util = ns.Util
local fmtInt = ns.Util.fmtInt

------------------------------------------------------------------------ helpers

local function newRng(run) return ns.RNG.new(run.rng) end
local function saveRng(run, rng) run.rng = rng.state end

local function isFirstClear(profile, dungeonKey)
  local d = profile.dungeons[dungeonKey]
  return not d or (d.clears or 0) == 0
end

-- The one place rewards are granted. Guarded by profile.claimed[run.id]. Tolerates partial runs.
-- result = "victory" | "defeat" | "abandoned". Appends events; sets db.lastResult; clears db.run.
-- Running numbers for the results recap, folded from a move's events (plain fields, saved with the run).
local function addDamage(st, slot, total)
  if not slot or total <= 0 then return end
  st.damage[slot] = (st.damage[slot] or 0) + total
  st.totalDamage = (st.totalDamage or 0) + total
  if total > (st.bestHit or 0) then st.bestHit, st.bestHitSlot = total, slot end
end

-- Folds events[from..] into run.stats (call before a run can finish, then again for events added later).
local function trackStats(run, events, from)
  local st = type(run.stats) == "table" and run.stats or {}
  run.stats = st
  st.damage = type(st.damage) == "table" and st.damage or {}
  for k = from or 1, #events do
    local ev = events[k]
    if ev.type == "active" then
      local total = 0
      for _, fx in ipairs(ev.effects or {}) do
        for _, t in ipairs(type(fx.targets) == "table" and fx.targets or {}) do total = total + (tonumber(t.amount) or 0) end
      end
      addDamage(st, ev.slot, total)
    elseif ev.type == "comboTotal" then
      if (ev.combos or 0) > (st.bestCombo or 0) then st.bestCombo = ev.combos end
    elseif ev.type == "attack" then
      local total = 0
      for _, t in ipairs(ev.targets or {}) do total = total + (tonumber(t.amount) or 0) end
      addDamage(st, ev.slot, total)
    elseif ev.type == "enemyAction" and type(ev.hits) == "table" and #ev.hits > 0 then
      local amount = 0
      for _, h in ipairs(ev.hits) do amount = amount + (tonumber(h) or 0) end
      local e = run.enemies[ev.enemy]
      local def = e and ns.Enemies[e.key]
      st.lastHit = { enemy = def and def.name or (e and e.key) or "?", text = ev.text, amount = amount,
        floor = run.floor, boss = def and def.boss or nil, key = ev.key, hits = #ev.hits }
    end
    if ev.hp and (ev.type == "enemyAction" or ev.type == "statusTick") then
      if not st.lowestHp or ev.hp < st.lowestHp then st.lowestHp = ev.hp end
    end
  end
end

local function finishRun(db, result, events, opts)
  opts = opts or {}
  local run, p = db.run, db.profile
  db.run = nil
  if type(run) ~= "table" then return nil end
  local id = type(run.id) == "string" and run.id or nil
  if id and p.claimed[id] then return nil end -- already granted: never twice
  if id then
    p.claimed[id] = true
    -- Run ids only grow (profile.nextRunId), so old claims can be dropped: keep the last 50.
    local n = tonumber(id:match("^r(%d+)$"))
    if n then
      for k in pairs(p.claimed) do
        local m = type(k) == "string" and tonumber(k:match("^r(%d+)$"))
        if m and m < n - 50 then p.claimed[k] = nil end
      end
    end
  end

  local dungeon = ns.Dungeons[run.dungeon]
  local rw = dungeon and dungeon.rewards or {}
  local earned = type(run.earned) == "table" and run.earned or {}
  local floorXp = tonumber(earned.xp) or 0
  local floorGold = tonumber(earned.gold) or 0
  local victory = result == "victory"
  local firstClear = victory and isFirstClear(p, run.dungeon)

  local xp, gold
  if victory then
    xp = floorXp + (rw.bossXp or 0) + (firstClear and (rw.firstClearXp or 0) or 0)
    gold = floorGold + (rw.bossGold or 0) + (firstClear and (rw.firstClearGold or 0) or 0)
  else
    xp = math.floor(floorXp * ns.Progression.DEFEAT_SHARE)
    gold = math.floor(floorGold * ns.Progression.DEFEAT_SHARE)
  end

  local rewards = {
    result = result, runId = id, dungeon = run.dungeon, floor = run.floor, floors = run.floors,
    turns = run.turn, xp = xp, gold = gold, firstClear = firstClear or false,
    hp = tonumber(run.hp), maxHp = tonumber(run.maxHp),
    levelUps = {}, recruits = {}, items = {}, unlocked = nil, corrupt = opts.corrupt or nil,
  }
  -- Recap: why the run ended. mvp = { slot, key, damage }; lastHit = the enemy action that landed last.
  local st = type(run.stats) == "table" and run.stats or {}
  local recap = { bestCombo = st.bestCombo, totalDamage = st.totalDamage, lowestHp = st.lowestHp,
    bestHit = st.bestHit, lastHit = st.lastHit }
  local bestSlot, bestDmg
  for slot, dmg in pairs(type(st.damage) == "table" and st.damage or {}) do
    if not bestDmg or dmg > bestDmg then bestSlot, bestDmg = slot, dmg end
  end
  local m = bestSlot and type(run.team) == "table" and run.team[bestSlot]
  if m then recap.mvp = { slot = bestSlot, key = m.key, uid = m.uid, damage = bestDmg } end
  rewards.recap = recap
  local after = {}

  p.gold = p.gold + gold
  -- Recruit pity. Victory: the run's pity table (misses counted, drops reset). Otherwise the drops
  -- are lost, so only this run's misses are added.
  if type(p.pity) ~= "table" then p.pity = {} end
  if victory then
    for k, v in pairs(type(run.pity) == "table" and run.pity or {}) do
      local n = tonumber(v)
      if type(k) == "string" and n then p.pity[k] = n > 0 and math.floor(n) or nil end
    end
  else
    for k, v in pairs(type(run.misses) == "table" and run.misses or {}) do
      local n = tonumber(v)
      if type(k) == "string" and n and n > 0 then p.pity[k] = (tonumber(p.pity[k]) or 0) + math.floor(n) end
    end
  end
  -- XP to every team member still in the collection (slot order).
  if type(run.team) == "table" then
    for _, m in ipairs(run.team) do
      local entry = type(m) == "table" and p.collection[m.uid] or nil
      if entry then
        local levels = ns.Progression.addXp(entry, xp)
        if #levels > 0 then
          local lv = levels[#levels]
          table.insert(rewards.levelUps, { uid = entry.uid, key = entry.key, from = levels[1] - 1, level = lv })
          after[#after + 1] = { type = "levelUp", uid = entry.uid, key = entry.key, level = lv, from = levels[1] - 1 }
        end
      end
    end
  end

  -- Camp XP (Revision 2): every owned creature that was not on this run's team gets CAMP_SHARE of
  -- the XP the team got (victory or defeat alike). Membership comes from the run's snapshot.
  local campXp = math.floor(xp * ns.Progression.CAMP_SHARE)
  local camp = { xp = campXp, count = 0, levelUps = {} }
  rewards.camp = camp
  if campXp > 0 and type(run.team) == "table" then
    local onTeam = {}
    for _, m in ipairs(run.team) do
      if type(m) == "table" and m.uid ~= nil then onTeam[m.uid] = true end
    end
    for _, uid in ipairs(ns.Profile.uids(p)) do
      local entry = p.collection[uid]
      if not onTeam[uid] and ns.Creatures[entry.key] and entry.level < ns.Progression.maxLevel(entry.key) then
        camp.count = camp.count + 1
        local levels = ns.Progression.addXp(entry, campXp)
        if #levels > 0 then
          table.insert(camp.levelUps, { uid = uid, key = entry.key, from = levels[1] - 1, level = levels[#levels] })
        end
      end
    end
  end

  rewards.medals = {}
  if victory then
    -- Drops (rolled when each enemy fell), in order.
    for _, key in ipairs(type(earned.drops) == "table" and earned.drops or {}) do
      if ns.Creatures[key] then
        local r = ns.Profile.recruit(p, key, id)
        table.insert(rewards.recruits, r)
        after[#after + 1] = { type = "recruit", uid = r.uid, key = key, duplicate = r.duplicate,
          skill = r.skill, gold = r.gold, cdFrom = r.cdFrom, cdTo = r.cdTo }
      end
    end
    -- Trophy (first clear only) and other items.
    local items = {}
    if rw.trophy and firstClear then items[#items + 1] = rw.trophy end
    for _, it in ipairs(type(earned.items) == "table" and earned.items or {}) do items[#items + 1] = it end
    for _, it in ipairs(items) do
      p.items[it] = (p.items[it] or 0) + 1
      table.insert(rewards.items, it)
    end
    local prog = p.dungeons[run.dungeon] or { unlocked = true, clears = 0 }
    p.dungeons[run.dungeon] = prog
    prog.clears = (prog.clears or 0) + 1
    if not prog.best or (run.turn or 0) < prog.best then prog.best = run.turn end
    if dungeon and dungeon.unlock then
      local nxt = p.dungeons[dungeon.unlock] or { clears = 0 }
      if not nxt.unlocked then
        nxt.unlocked = true
        rewards.unlocked = dungeon.unlock
      end
      p.dungeons[dungeon.unlock] = nxt
    end
    -- Medals (Revision 2): each pays its gold once, judged from the run's team and turn count.
    local defs = dungeon and dungeon.medals or {}
    local have = type(p.medals[run.dungeon]) == "table" and p.medals[run.dungeon] or {}
    for _, mid in ipairs(ns.Progression.medalsMet(run.dungeon, run)) do
      if not have[mid] then
        have[mid] = true
        local g = math.floor(tonumber(defs[mid] and defs[mid].gold) or 0)
        p.gold = p.gold + g
        table.insert(rewards.medals, { id = mid, name = ns.MedalNames and ns.MedalNames[mid] or mid, gold = g,
          dungeon = run.dungeon })
      end
    end
    if next(have) ~= nil then p.medals[run.dungeon] = have end
    -- Contract (Revision 2): +1 for the victory and +1 per new medal. On completion the creature
    -- joins through the normal recruit path (a duplicate gives a skill level or gold), and the
    -- contract is cleared so the player picks the next one. Progress past `need` is dropped.
    local c = p.contract
    if type(c) == "table" and ns.Progression.contractable(c.key) then
      local gained = 1 + #rewards.medals
      c.progress = math.min(c.need, c.progress + gained)
      local info = { key = c.key, progress = c.progress, need = c.need, gained = gained, completed = false }
      if c.progress >= c.need then
        local r = ns.Profile.recruit(p, c.key, id)
        info.completed = true
        info.recruit = r
        p.contract = nil
        after[#after + 1] = { type = "recruit", uid = r.uid, key = c.key, duplicate = r.duplicate,
          skill = r.skill, gold = r.gold, cdFrom = r.cdFrom, cdTo = r.cdTo, contract = true }
      end
      rewards.contract = info
    end
  else
    rewards.lostDrops = Util.deepCopy(type(earned.drops) == "table" and earned.drops or {})
  end

  db.lastResult = rewards
  events[#events + 1] = { type = result == "victory" and "victory" or "defeat", result = result,
    rewards = Util.deepCopy(rewards) }
  for _, ev in ipairs(after) do events[#events + 1] = ev end
  return rewards
end
Game._finishRun = finishRun

-- If every enemy is dead: floor clear, then the next floor or victory. Shared by moves and actives.
local function advanceIfCleared(db, rng, events)
  local run = db.run
  if ns.Combat.alive(run) > 0 then return false end
  local rw = ns.Dungeons[run.dungeon].rewards or {}
  run.earned.xp = run.earned.xp + (rw.floorXp or 0)
  run.earned.gold = run.earned.gold + (rw.floorGold or 0)
  run.earned.floors = (run.earned.floors or 0) + 1
  events[#events + 1] = { type = "floorClear", floor = run.floor, floors = run.floors,
    xp = run.earned.xp, gold = run.earned.gold }
  if run.floor >= run.floors then
    saveRng(run, rng)
    finishRun(db, "victory", events)
    return true
  end
  run.floor = run.floor + 1
  -- Floor-scoped statuses on the team carry over; enemy-side state is per floor.
  ns.Run.spawnFloor(run, rng, events, run.firstClear)
  return true
end

------------------------------------------------------------------------ API

-- Migrates and repairs db. A run that cannot be resumed is abandoned safely (rewards guarded).
function Game.init(db)
  db = ns.Save.migrate(db)
  if db.run ~= nil then
    local ok = ns.Run.validate(db.run)
    if ok and db.profile.claimed[db.run.id] then ok = false end
    if not ok then
      local events = {}
      finishRun(db, "abandoned", events, { corrupt = true })
      db.run = nil
    end
  end
  return db
end

function Game.chooseStarter(db, starterKey)
  local p = db.profile
  if p.starter then return {}, "alreadyChosen" end
  local squad = ns.Starters[starterKey]
  if not squad then return {}, "unknownStarter" end
  p.starter = starterKey
  local events, team = {}, {}
  for slot, key in ipairs(squad.members) do
    local uid = ns.Profile.addCreature(p, key, 0)
    team[slot] = uid
    events[#events + 1] = { type = "recruit", uid = uid, key = key, duplicate = false, skill = 0, starter = true }
  end
  p.teams[1] = team
  p.activeTeam = 1
  return events
end

-- Starts a run. seed is optional (the UI passes time(); the default is derived from the run id).
-- Returns run, events  or  nil, reason.
function Game.startRun(db, dungeonKey, seed)
  local p = db.profile
  if db.run then return nil, "runInProgress" end
  local dungeon = ns.Dungeons[dungeonKey]
  if not dungeon then return nil, "unknownDungeon" end
  if not ns.Profile.isUnlocked(p, dungeonKey) then return nil, "locked" end
  if #ns.Profile.teamUids(p) == 0 then return nil, "noTeam" end
  -- Never reuse a claimed id (a repaired profile may have lost nextRunId).
  local id = "r" .. fmtInt(p.nextRunId)
  while p.claimed[id] do
    p.nextRunId = p.nextRunId + 1
    id = "r" .. fmtInt(p.nextRunId)
  end
  p.nextRunId = p.nextRunId + 1
  seed = seed or ns.RNG.seedFrom(dungeonKey, id, fmtInt(p.nextUid))
  local tutorial = (not p.tutorial.drag) and dungeon.tutorial ~= nil
  local run = ns.Run.new(p, dungeonKey, seed, { id = id, tutorial = tutorial,
    firstClear = isFirstClear(p, dungeonKey) })
  db.run = run
  db.lastResult = nil
  local events = {}
  local rng = newRng(run)
  ns.Run.spawnFloor(run, rng, events, run.firstClear)
  saveRng(run, rng)
  table.insert(events, 1, { type = "runStart", runId = id, dungeon = dungeonKey,
    board = ns.Board.serialize(run.board), hp = run.hp, maxHp = run.maxHp, tutorial = run.tutorial and true or nil })
  return run, events
end

-- Uses the active of team slot `slot`. Costs no turn. Returns true, events  or  false, reason.
function Game.useActive(db, slot)
  local run = db.run
  if not run then return false, "noRun" end
  local ok, reason = ns.Skills.canUse(run, slot)
  if not ok then return false, reason end
  local rng = newRng(run)
  local member = run.team[slot]
  local effects, after = ns.Skills.useActive(run, slot, rng)
  local events = { { type = "active", slot = slot, skill = member.active, effects = effects,
    cd = member.cd, hp = run.hp } }
  for _, ev in ipairs(after) do events[#events + 1] = ev end
  ns.Combat.checkThresholds(run, events)
  trackStats(run, events)
  local mark = #events
  local cleared = advanceIfCleared(db, rng, events)
  if db.run then trackStats(db.run, events, mark + 1) end
  if not cleared then
    ns.Combat.refreshDirty(run, rng, events)
  end
  if db.run then saveRng(db.run, rng) end
  return true, events
end

function Game.setTarget(db, enemyIndex)
  local run = db.run
  if not run then return end
  local e = enemyIndex and run.enemies[enemyIndex]
  if e and not e.dead then run.target = enemyIndex else run.target = nil end
end

function Game.moveTime(db)
  return ns.Combat.moveTime(db.run, db.settings and db.settings.moveTime)
end

-- Validates a drag path against the board without touching it. Returns swaps or nil, reason.
local function checkPath(board, path)
  if type(path) ~= "table" or #path < 2 then return nil, "noSwap" end
  local n = ns.Board.size(board)
  for k = 1, #path do
    local i = path[k]
    if type(i) ~= "number" or i < 1 or i > n or i ~= math.floor(i) then return nil, "badPath" end
  end
  local swaps = 0
  for k = 2, #path do
    if path[k] ~= path[k - 1] then
      if not ns.Board.adjacent(board, path[k - 1], path[k]) then return nil, "badPath" end
      swaps = swaps + 1
    end
  end
  if swaps == 0 then return nil, "noSwap" end
  return swaps
end

-- Plays one turn. Returns events (empty plus a reason when the move was rejected: no turn passes).
function Game.submitMove(db, path)
  local run = db.run
  if not run then return {}, "noRun" end
  local swaps, why = checkPath(run.board, path)
  if not swaps then return {}, why end

  local Board, Combat = ns.Board, ns.Combat
  local events = {}
  local rng = newRng(run)
  Board.applyPath(run.board, path)
  local before = Board.serialize(run.board)
  local res = Board.resolve(run.board, rng)
  local n = 0
  for _, step in ipairs(res.steps) do
    for _, c in ipairs(step.combos) do n = n + 1; c.n = n end
  end
  run.turn = run.turn + 1
  events[#events + 1] = { type = "board", before = before, steps = res.steps, after = Board.serialize(run.board),
    swaps = swaps }
  local summary = Combat.summarize(res.combos)
  events[#events + 1] = { type = "comboTotal", combos = summary.total, mult = Combat.comboMult(summary.total) }

  -- 2. attacks, 3. heal
  Combat.applyAttacks(run, summary, rng, events)
  Combat.checkThresholds(run, events)
  Combat.applyHeal(run, summary, events)
  -- 4. statuses
  Combat.tickStatuses(run, events)
  -- 5. enemies
  if Combat.alive(run) > 0 then
    Combat.enemyPhase(run, rng, events)
  end
  Combat.tickEndOfTurn(run, events)

  -- Tutorial progress: the first real move teaches the drag.
  if not db.profile.tutorial.drag then db.profile.tutorial.drag = true end
  -- One hint per move (hints[step] is shown before move `step`); the tutorial ends after the last.
  if run.tutorial then
    local d = ns.Dungeons[run.dungeon].tutorial
    run.tutorial.step = (run.tutorial.step or 1) + 1
    run.tutorial.path = nil
    if not d or run.tutorial.step > #d.hints then run.tutorial = nil end
  end

  trackStats(run, events)

  -- 6. defeat, 7. floor clear
  if run.hp <= 0 then
    saveRng(run, rng)
    finishRun(db, "defeat", events)
    return events
  end
  local mark = #events
  advanceIfCleared(db, rng, events)
  if db.run then
    trackStats(db.run, events, mark + 1) -- preemptive actions on the next floor
    saveRng(db.run, rng)
  end
  return events
end

function Game.abandonRun(db)
  if not db.run then return {}, "noRun" end
  local events = {}
  finishRun(db, "abandoned", events)
  return events
end

function Game.ackResult(db)
  db.lastResult = nil
end

-- Gold for one Training level of a collection entry: cost, catchUp (bool), or nil when the creature
-- is unknown or at its cap. Below the collection's highest level - 2 the catch-up price applies.
function Game.trainCost(db, uid)
  local p = db.profile
  local e = p.collection[uid]
  if not e or not ns.Creatures[e.key] or e.level >= ns.Progression.maxLevel(e.key) then return nil end
  return ns.Progression.trainCostFor(p, e)
end

-- Training: one instant level for gold. XP already earned toward the next level is kept.
function Game.train(db, uid)
  local p = db.profile
  local e = p.collection[uid]
  if not e then return false, "unknown" end
  if e.level >= ns.Progression.maxLevel(e.key) then return false, "maxLevel" end
  local cost, catchUp = ns.Progression.trainCostFor(p, e)
  if p.gold < cost then return false, "gold" end
  p.gold = p.gold - cost
  e.level = e.level + 1
  -- e.xp stays: it was below xpToNext(old level), which is below xpToNext(new level).
  if e.level >= ns.Progression.maxLevel(e.key) then e.xp = 0 end
  return true, { { type = "levelUp", uid = uid, key = e.key, level = e.level, from = e.level - 1, cost = cost,
    catchUp = catchUp or nil } }
end

function Game.evolve(db, uid)
  local p = db.profile
  local e = p.collection[uid]
  if not e then return false, "unknown" end
  local ok, reason = ns.Progression.canEvolve(p, e)
  if not ok then return false, reason end
  local c = ns.Creatures[e.key]
  p.gold = p.gold - (c.evolveGold or 0)
  if c.evolveItem then p.items[c.evolveItem] = p.items[c.evolveItem] - 1 end
  local from = e.key
  e.key = c.evolvesTo
  -- The new form keeps level, XP and skill level; its higher cap leaves room to grow.
  return true, { { type = "evolve", uid = uid, from = from, key = e.key } }
end

-- Puts uid (or nil to clear) into a team slot. The leader slot cannot be emptied. A uid already
-- in the team swaps places with the slot's current member.
function Game.setTeamSlot(db, teamIdx, slot, uid)
  local p = db.profile
  if type(slot) ~= "number" or slot < 1 or slot > ns.Profile.TEAM_SIZE or slot ~= math.floor(slot) then
    return false, "badSlot"
  end
  if type(teamIdx) ~= "number" or teamIdx < 1 or teamIdx ~= math.floor(teamIdx) then return false, "badTeam" end
  if teamIdx > #p.teams + 1 then return false, "badTeam" end
  local team = p.teams[teamIdx] or {}
  if uid == nil then
    if slot == 1 then return false, "leaderRequired" end
    team[slot] = nil
    p.teams[teamIdx] = team
    return true
  end
  if not p.collection[uid] then return false, "unknown" end
  local current = team[slot]
  for s = 1, ns.Profile.TEAM_SIZE do
    if team[s] == uid and s ~= slot then
      if s == 1 and current == nil then return false, "leaderRequired" end
      team[s] = current
    end
  end
  team[slot] = uid
  p.teams[teamIdx] = team
  return true
end

-- Team preview for the team screen: { hp, rcv, moveTime, members = {...}, leader, leaderName,
-- leaderText, helper, helperName, helperText, helperSlot, helperUid }. The helper is the slot-5
-- creature (members[i].helper == true); its leader skill applies alongside the leader's.
function Game.teamPreview(db, teamIdx)
  local p = db.profile
  teamIdx = teamIdx or p.activeTeam
  local members = ns.Run.teamMembers(p, teamIdx)
  local hp, rcv = ns.Run.teamTotals(members)
  local leaderKey = members[1] and members[1].leader
  local helper = ns.Skills.helperOf(members)
  local helperKey = helper and helper.leader
  local fake = { team = members, status = {} }
  local function name(k) return k and ns.Leaders[k] and ns.Leaders[k].name or nil end
  local function text(k) return k and ns.Describe and ns.Describe.leader(k) or nil end
  return {
    hp = hp, rcv = rcv, members = members,
    moveTime = ns.Combat.moveTime(fake, db.settings and db.settings.moveTime),
    leader = leaderKey, leaderName = name(leaderKey), leaderText = text(leaderKey),
    helper = helperKey, helperName = name(helperKey), helperText = text(helperKey),
    helperSlot = helper and ns.Profile.HELPER_SLOT or nil, helperUid = helper and helper.uid or nil,
  }
end

-- The recruits a dungeon can give, with their current chance (pity included): see
-- Describe.dungeonDrops. For the dungeon cards ("Likely drops").
function Game.likelyDrops(db, dungeonKey)
  return ns.Describe.dungeonDrops(dungeonKey, db.profile)
end

------------------------------------------------------------------------ Revision 2: contracts and medals

-- Contracts unlock with the first Westfall clear.
function Game.contractsUnlocked(db)
  local w = db.profile.dungeons.westfall
  return type(w) == "table" and (tonumber(w.clears) or 0) >= 1
end

-- Every creature a contract can target: { key, name, need, owned, skill, skillCap, rarity }, sorted
-- by rarity then name. owned/skill describe the owned creature line (an evolved form counts).
function Game.contractOptions(db)
  local p = db.profile
  local out = {}
  for key, c in pairs(ns.Creatures) do
    if ns.Progression.contractable(key) then
      local entry = ns.Profile.lineEntry(p, key)
      out[#out + 1] = { key = key, name = c.name, need = ns.Progression.contractNeed(key), owned = entry ~= nil,
        skill = entry and entry.skill or 0, skillCap = ns.Progression.skillCap(entry and entry.key or key),
        rarity = c.rarity or 1 }
    end
  end
  table.sort(out, function(a, b)
    if a.rarity ~= b.rarity then return a.rarity < b.rarity end
    return a.name < b.name
  end)
  return out
end

-- Picks the contract target. Choosing the current target again keeps its progress; switching to
-- another starts at 0 (the UI confirms first). Returns true or false, reason
-- ("locked" | "unknown" | "notContractable").
function Game.setContract(db, key)
  local p = db.profile
  if not Game.contractsUnlocked(db) then return false, "locked" end
  if type(key) ~= "string" or not ns.Creatures[key] then return false, "unknown" end
  if not ns.Progression.contractable(key) then return false, "notContractable" end
  if type(p.contract) == "table" and p.contract.key == key then return true end
  p.contract = { key = key, progress = 0, need = ns.Progression.contractNeed(key) }
  return true
end

-- The medals of a dungeon for its card: { {id, name, desc, gold, earned}, ... } in display order.
function Game.dungeonMedals(db, dungeonKey)
  local d = ns.Dungeons[dungeonKey]
  local out = {}
  if not d or not d.medals then return out end
  local have = db.profile.medals[dungeonKey] or {}
  for _, mid in ipairs(ns.MedalOrder) do
    local m = d.medals[mid]
    if m then
      out[#out + 1] = { id = mid, name = ns.MedalNames[mid] or mid, desc = ns.Describe.medalDesc(dungeonKey, mid),
        gold = m.gold or 0, earned = have[mid] == true }
    end
  end
  return out
end
