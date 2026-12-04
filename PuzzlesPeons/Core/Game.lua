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

-- XP and gold multiplier of a run (Revision 4: Heroic rewardMult, else 1). Applied once, to the run's
-- final XP and gold in finishRun (camp XP follows; medal and duplicate gold are not scaled).
local function rewardMult(run)
  local h = ns.Run.heroicSpec(run)
  return h and tonumber(h.rewardMult) or 1
end
Game._rewardMult = rewardMult

local function isFirstClear(profile, dungeonKey, stageKey)
  -- #64: a lead-up stage's first clear is its own (Core/Stages.lua); the main stage's is the dungeon's, as before.
  if stageKey ~= nil then return not ns.Stages.cleared(profile, dungeonKey, stageKey) end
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

-- Defeat-cause counters (Revision 3) for the current floor: st.fc = { floor, blocked = {[enemy] =
-- {turns, last, combos}}, absorbed = {[enemy] = {turns, last, amount}}, big = {pct, amount, enemy, key,
-- text}, poison = {amount, ticks} }. Reset whenever the run is on another floor (enemy indices repeat).
local function floorCounters(st, run)
  local fc = st.fc
  if type(fc) ~= "table" or fc.floor ~= run.floor then
    fc = { floor = run.floor, blocked = {}, absorbed = {}, poison = { amount = 0, ticks = 0 } }
    st.fc = fc
  end
  if type(fc.blocked) ~= "table" then fc.blocked = {} end
  if type(fc.absorbed) ~= "table" then fc.absorbed = {} end
  if type(fc.poison) ~= "table" then fc.poison = { amount = 0, ticks = 0 } end
  return fc
end

-- One hit record (attack or strike target) into the floor counters: nullified by a combo shield
-- (counted once per turn and enemy), absorbed.
local function countTarget(fc, run, t)
  local i = tonumber(t.enemy)
  if not i then return end
  local turn = tonumber(run.turn) or 0
  if t.voided or t.damageAbsorbed or t.resolved then
    local key = t.voided and "damageVoid" or (t.resolved and "resolve" or "damageAbsorb")
    fc[key] = fc[key] or {}
    local rec = fc[key][i] or { turns = 0 }
    fc[key][i] = rec
    if rec.last ~= turn then rec.turns, rec.last = rec.turns + 1, turn end
  elseif t.nullified then
    local b = fc.blocked[i] or { turns = 0 }
    fc.blocked[i] = b
    if b.last ~= turn then b.turns, b.last = b.turns + 1, turn end
    if t.need then b.combos = t.need end
  elseif t.absorbed then
    local a = fc.absorbed[i] or { turns = 0, amount = 0 }
    fc.absorbed[i] = a
    if a.last ~= turn then a.turns, a.last = a.turns + 1, turn end
    a.amount = a.amount + (tonumber(t.amount) or 0)
  end
end

local function enemyName(run, i)
  local e = run.enemies and run.enemies[i]
  local def = e and ns.Enemies[e.key]
  return def and def.name or (e and e.key) or "?", e and e.key or nil
end

-- Folds events[from..] into run.stats (call before a run can finish, then again for events added later).
local function trackStats(run, events, from)
  local st = type(run.stats) == "table" and run.stats or {}
  run.stats = st
  st.damage = type(st.damage) == "table" and st.damage or {}
  local fc = floorCounters(st, run)
  local turnDamage, realCombos = 0, nil -- #68: same landed damage and real combos as the recap
  for k = from or 1, #events do
    local ev = events[k]
    if ev.swapSlot then
      local slot = ev.swapSlot
      st.damage[1], st.damage[slot] = st.damage[slot], st.damage[1]
      if st.bestHitSlot == 1 then st.bestHitSlot = slot
      elseif st.bestHitSlot == slot then st.bestHitSlot = 1 end
    end
    if ev.type == "active" or ev.type == "supply" then
      local total = 0
      for _, fx in ipairs(ev.effects or {}) do
        for _, t in ipairs(type(fx.targets) == "table" and fx.targets or {}) do
          if not t.absorbed then total = total + (tonumber(t.amount) or 0) end
          countTarget(fc, run, t)
        end
      end
      if ev.type == "active" then addDamage(st, ev.slot, total) end
    elseif ev.type == "comboTotal" then
      local real = (ev.combos or 0) - (ev.bonus or 0) -- skill-added combos are not an achievement
      realCombos = real
      if real > (st.bestCombo or 0) then st.bestCombo = real end
    elseif ev.type == "attack" then
      local total = 0
      for _, t in ipairs(ev.targets or {}) do
        if not t.absorbed then total = total + (tonumber(t.amount) or 0) end
        countTarget(fc, run, t)
      end
      addDamage(st, ev.slot, total)
      turnDamage = turnDamage + total
    elseif ev.type == "enemyAction" and type(ev.hits) == "table" and #ev.hits > 0 then
      local amount = 0
      for _, h in ipairs(ev.hits) do amount = amount + (tonumber(h) or 0) end
      local e = run.enemies[ev.enemy]
      local def = e and ns.Enemies[e.key]
      st.lastHit = { enemy = def and def.name or (e and e.key) or "?", text = ev.text, amount = amount,
        floor = run.floor, boss = def and def.boss or nil, key = ev.key, hits = #ev.hits,
        hpBefore = ev.hpBefore } -- team HP just before this action landed
      local pctHit = amount / math.max(1, tonumber(run.maxHp) or 1)
      if not fc.big or pctHit > (fc.big.pct or 0) then
        fc.big = { pct = pctHit, amount = amount, enemy = st.lastHit.enemy, key = e and e.key or nil, text = ev.text }
      end
    elseif ev.type == "explode" and (tonumber(ev.amount) or 0) > 0 then
      -- Volatile Bombs: an explosion is a hit from the enemy that planted the bombs.
      local def = ev.from and ns.Enemies[ev.from]
      local name = def and def.name or "Bomb"
      st.lastHit = { enemy = name, text = ev.text, amount = ev.amount, floor = run.floor, boss = def and def.boss or nil,
        key = ev.key, hits = #(ev.hits or {}), hpBefore = ev.hpBefore }
      local pctHit = ev.amount / math.max(1, tonumber(run.maxHp) or 1)
      if not fc.big or pctHit > (fc.big.pct or 0) then
        fc.big = { pct = pctHit, amount = ev.amount, enemy = name, key = ev.from, text = ev.text }
      end
    elseif ev.type == "statusTick" and ev.what == "poison" then
      fc.poison.amount = fc.poison.amount + (tonumber(ev.amount) or 0)
      fc.poison.ticks = fc.poison.ticks + 1
    end
    if ev.hp and (ev.type == "enemyAction" or ev.type == "statusTick" or ev.type == "explode" or ev.type == "poisonOrbs") then
      if not st.lowestHp or ev.hp < st.lowestHp then st.lowestHp = ev.hp end
    end
  end
  return turnDamage, realCombos
end

-- Why the team fell (Revision 3), from the counters of the floor it fell on. Precedence follows
-- docs/DESIGN.md: comboShield, absorb, bigHit, poison, attrition. Returns cause, info.
Game.CAUSE_SHIELD_TURNS = 2   -- a combo-shielded enemy blocked hits on this many turns
Game.CAUSE_BIG_HIT = 0.4      -- one enemy action took this share of max HP
Game.CAUSE_POISON = 0.15      -- poison ticks on the floor added up to this share of max HP
local function defeatCause(run, st)
  local fc = type(st) == "table" and st.fc or nil
  if type(fc) ~= "table" or fc.floor ~= run.floor then return "attrition", {} end
  local maxHp = math.max(1, tonumber(run.maxHp) or 1)
  -- The enemy with the most blocked (or absorbed) turns, lowest index on a tie.
  local function most(list, minTurns)
    local bestI, best
    for i, rec in pairs(type(list) == "table" and list or {}) do
      local n = tonumber(rec.turns) or 0
      if type(i) == "number" and n >= minTurns and (not best or n > best.turns or (n == best.turns and i < bestI)) then
        bestI, best = i, rec
      end
    end
    return bestI, best
  end
  local i, b = most(fc.blocked, Game.CAUSE_SHIELD_TURNS)
  if i then
    local name, key = enemyName(run, i)
    return "comboShield", { enemy = name, key = key, turns = b.turns, combos = b.combos }
  end
  for _, cause in ipairs({ "damageVoid", "damageAbsorb", "resolve" }) do
    local ei, rec = most(fc[cause], cause == "damageVoid" and 2 or 1)
    if ei then
      local name, key = enemyName(run, ei)
      return cause, { enemy = name, key = key, turns = rec.turns }
    end
  end
  local ai, a = most(fc.absorbed, 1)
  if ai then
    local name, key = enemyName(run, ai)
    local e = run.enemies and run.enemies[ai]
    local attr = e and type(e.status) == "table" and e.status.absorb and e.status.absorb.attr or nil
    if not attr and e and type(e.pattern) == "table" then
      for _, k in ipairs(e.pattern) do
        local spec = ns.EnemyActions[k]
        if spec and spec.action == "absorb" then attr = spec.attr end
      end
    end
    return "absorb", { enemy = name, key = key, attr = attr, turns = a.turns, amount = a.amount }
  end
  local big = fc.big
  if type(big) == "table" and (tonumber(big.pct) or 0) >= Game.CAUSE_BIG_HIT then
    return "bigHit", { enemy = big.enemy, key = big.key, text = big.text, amount = big.amount, pct = big.pct }
  end
  local poison = fc.poison
  if type(poison) == "table" and (tonumber(poison.amount) or 0) >= maxHp * Game.CAUSE_POISON then
    return "poison", { amount = poison.amount, ticks = poison.ticks }
  end
  return "attrition", {}
end
Game._defeatCause = defeatCause

-- The dungeon's medals the profile still lacks, with what each needs and what this run got
-- (rewards.medalsMissed; see docs/ARCHITECTURE.md, Revision 3).
local function medalsMissed(p, run, result)
  local out = {}
  local have = type(p.medals[run.dungeon]) == "table" and p.medals[run.dungeon] or {}
  for _, m in ipairs(ns.Progression.medalProgress(run.dungeon, run)) do
    if not have[m.id] and (m.id ~= "cleared" or result ~= "victory") then
      m.name = ns.MedalNames and ns.MedalNames[m.id] or m.id
      m.desc = ns.Describe.medalDesc(run.dungeon, m.id)
      out[#out + 1] = m
    end
  end
  -- A Heroic run (Revision 4) also lists the Heroic medal while the profile lacks it.
  local h = ns.Run.heroicSpec(run)
  if h and type(h.medal) == "table" and not have.heroic then
    out[#out + 1] = { id = "heroic", name = ns.MedalNames and ns.MedalNames.heroic or "heroic",
      desc = ns.Describe.medalDesc(run.dungeon, "heroic"), met = false }
  end
  return out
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
  -- #64: a lead-up stage (run.stage) pays its own rewards and first clear; medals, the trophy, the dungeon unlocks
  -- and the score stay on the main stage (`main` below). Without stages every run is a main-stage run.
  local stage = ns.Stages.ofRun(run)
  local main = stage == nil or stage.main
  local rw = (stage and stage.rewards) or (dungeon and dungeon.rewards) or {}
  local earned = type(run.earned) == "table" and run.earned or {}
  local floorXp = tonumber(earned.xp) or 0
  local floorGold = tonumber(earned.gold) or 0
  local victory = result == "victory"
  local heroic = ns.Run.heroicSpec(run) -- Revision 4: the dungeon's heroic spec on a Heroic run, else nil
  -- #68: select this week's posters using progress before this victory.
  local bounties = victory and ns.Bounties.active(db, opts.now)
  local firstClear = victory and (not heroic) and isFirstClear(p, run.dungeon, run.stage)

  local xp, gold
  if victory then
    xp = floorXp + (rw.bossXp or 0) + (firstClear and (rw.firstClearXp or 0) or 0)
    gold = floorGold + (rw.bossGold or 0) + (firstClear and (rw.firstClearGold or 0) or 0)
  else
    xp = math.floor(floorXp * ns.Progression.DEFEAT_SHARE)
    gold = math.floor(floorGold * ns.Progression.DEFEAT_SHARE)
  end
  local mult = rewardMult(run)
  if mult ~= 1 then xp, gold = math.floor(xp * mult), math.floor(gold * mult) end

  local rewards = {
    result = result, runId = id, dungeon = run.dungeon, stage = run.stage, floor = run.floor, floors = run.floors,
    turns = run.turn, xp = xp, gold = gold, firstClear = firstClear or false,
    hp = tonumber(run.hp), maxHp = tonumber(run.maxHp),
    levelUps = {}, recruits = {}, items = {}, unlocked = nil, corrupt = opts.corrupt or nil,
    heroic = heroic and true or nil,
    continues = (tonumber(run.continues) or 0) > 0 and run.continues or nil,
    helper = Game.borrowedHelper(run),   -- #39: the borrowed guild helper, nil on the player's own team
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
  if result == "defeat" then recap.cause, recap.causeInfo = defeatCause(run, st) end
  rewards.recap = recap
  local after = {}
  local tourneyEvents -- #93: the Candle events of a tournament win's grade prizes

  -- Supplies (Revision 3): unused ones go back to the bag. Inside the claimed guard, so exactly once.
  if type(p.bag) ~= "table" then p.bag = {} end
  local supplies = { used = {}, returned = {} }
  for _, s in ipairs(ns.Run.repairSupplies(run.supplies)) do
    if s.used then
      supplies.used[#supplies.used + 1] = s.key
    else
      p.bag[s.key] = math.min(ns.Profile.BAG_MAX, (tonumber(p.bag[s.key]) or 0) + 1)
      supplies.returned[#supplies.returned + 1] = s.key
    end
  end
  rewards.supplies = supplies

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
  xp = ns.Rank.commit(db, rewards, after, opts.now) -- Rank uses base XP, then Rested can raise creature XP.
  -- #67: the Darkmoon Faire multiplies the creature XP (Rank EXP stays the base).
  if ns.Daily and run.daily then
    xp = ns.Daily.creatureXp(run, xp)
    rewards.xp = xp
    rewards.dailyXpMult = tonumber(run.daily.xpMult) -- Results' XP tooltip names it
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
      if not onTeam[uid] and ns.Creatures[entry.key] and entry.level < ns.Progression.levelCap(entry) then
        camp.count = camp.count + 1
        local levels = ns.Progression.addXp(entry, campXp)
        if #levels > 0 then
          table.insert(camp.levelUps, { uid = uid, key = entry.key, from = levels[1] - 1, level = levels[#levels] })
        end
      end
    end
  end

  rewards.medals = {}
  local medalsMet = {}
  if victory then
    -- Drops (rolled when each enemy fell), in order.
    for _, key in ipairs(type(earned.drops) == "table" and earned.drops or {}) do
      if ns.Creatures[key] then
        local r = ns.Profile.recruit(p, key, id)
        -- #102: a holiday's limited recruit won in the Greater tier joins at that tier's level (Core/Events.lua).
        local lv = (not r.duplicate) and run.event and ns.Events and ns.Events.recruitLevel(run.dungeon, key) or nil
        local fresh = lv and p.collection[r.uid]
        if fresh then fresh.level, fresh.xp = math.min(lv, ns.Progression.levelCap(fresh)), 0 end
        table.insert(rewards.recruits, r)
        after[#after + 1] = { type = "recruit", uid = r.uid, key = key, duplicate = r.duplicate,
          skill = r.skill, gold = r.gold, cdFrom = r.cdFrom, cdTo = r.cdTo,
          awokenFrom = r.awokenFrom, awokenTo = r.awokenTo, awakening = r.awakening }
      end
    end
    -- Trophy (first clear only) and other items.
    local items = {}
    if rw.trophy and firstClear then items[#items + 1] = rw.trophy end
    if rw.trophy2 and firstClear then items[#items + 1] = rw.trophy2 end -- #85: the Scarlet Cathedral pays two
    -- #105 (wave 11): Maraudon's second trophy, the Scepter of Celebras, is new. A save that cleared Maraudon before it
    -- existed gets it on its next normal Maraudon win instead. nil means never paid; spending it on the evolution leaves
    -- 0, so this pays once.
    if rw.trophy2 == "scepter_of_celebras" and not firstClear and not heroic and p.items.scepter_of_celebras == nil then
      items[#items + 1] = rw.trophy2
    end
    for _, it in ipairs(type(earned.items) == "table" and earned.items or {}) do items[#items + 1] = it end
    -- #73: a holiday event's gift on every win (Core/Events.lua, its own stream): gold, or an item granted below.
    local gift = run.event and ns.Events and ns.Events.rollGift(run) or nil
    if gift then
      rewards.eventGift = gift
      if gift.item then items[#items + 1] = gift.item end
      if gift.gold and gift.gold > 0 then p.gold = p.gold + gift.gold; rewards.gold = rewards.gold + gift.gold end
    end
    -- #87: the Darkmoon Faire's prize, once a day (Core/Tomes.lua): a tome, granted below with the other items.
    if ns.Tomes then for _, tome in ipairs(ns.Tomes.faireItems(db, run)) do items[#items + 1] = tome end end
    for _, it in ipairs(items) do
      local listed = true
      if ns.Items[it] and ns.Items[it].kind == "material" then Game.grantMaterial(db, it, 1)
      elseif ns.Items[it] and ns.Items[it].kind == "tome" and ns.Tomes then
        -- #87: a tome past the cap is lost, and Results never lists what was not granted.
        listed = ns.Tomes.grant(p, it, 1) > 0
      elseif ns.Items[it] and ns.Items[it].kind == "latent" and ns.Latent then
        -- #34: a token past the cap is lost, and Results never lists what was not granted (#53).
        local have = ns.Latent.tokens(p, it)
        if have >= ns.Latent.TOKEN_MAX then listed = false else p.items[it] = have + 1 end
      elseif ns.Items[it] and ns.Items[it].kind == "awakening" and ns.Awoken then
        -- #54: an idol past the cap is lost and not listed, like a latent token.
        listed = ns.Awoken.grant(p, 1) > 0
      else p.items[it] = (p.items[it] or 0) + 1 end
      if listed then table.insert(rewards.items, it) end
    end
    local prog = p.dungeons[run.dungeon] or { unlocked = true, clears = 0 }
    p.dungeons[run.dungeon] = prog
    -- The best turn count stands next to the Swift medal's goal, so like Swift it ignores continued runs.
    local continued = (tonumber(run.continues) or 0) > 0
    if not main then
      -- #64: a lead-up stage keeps its own clears and best; its first clear opens the next stage.
      -- The next stage is only "unlocked" when this win opens it: a back-filled stage (Save v10) was passed already.
      local wasPassed = ns.Stages.passed(p, run.dungeon, stage and stage.key)
      ns.Stages.recordWin(prog, run.stage, run.turn, continued)
      local nextStage = firstClear and not wasPassed and stage and ns.Stages.list(run.dungeon)[stage.index + 1] or nil
      if nextStage then rewards.unlockedStage = nextStage.key end
    elseif heroic then
      -- Heroic clears count separately (Revision 4); clears/best (first clear, contracts) are untouched.
      prog.heroicClears = (tonumber(prog.heroicClears) or 0) + 1
      if not continued and (not prog.heroicBest or (run.turn or 0) < prog.heroicBest) then prog.heroicBest = run.turn end
    else
      prog.clears = (prog.clears or 0) + 1
      if not continued and (not prog.best or (run.turn or 0) < prog.best) then prog.best = run.turn end
    end
    if main and dungeon and dungeon.unlock then
      local nxt = p.dungeons[dungeon.unlock] or { clears = 0 }
      if not nxt.unlocked then
        nxt.unlocked = true
        rewards.unlocked = dungeon.unlock
      end
      p.dungeons[dungeon.unlock] = nxt
    end
    -- Dungeons this clear also opens (Revision 9, `openedBy`): the news line names rewards.unlocked, and a
    -- second one goes in rewards.unlockedAlso.
    for _, key in ipairs(ns.DungeonOrder) do
      local od = ns.Dungeons[key]
      if main and od and od.openedBy == run.dungeon then
        local opened = p.dungeons[key] or { clears = 0 }
        if not opened.unlocked then
          opened.unlocked = true
          if rewards.unlocked then rewards.unlockedAlso = rewards.unlockedAlso or key
          else rewards.unlocked = key end
        end
        p.dungeons[key] = opened
      end
    end
    -- #70: the zones this first clear opens (a zone's `opensAfter`, Zones.isOpen: nothing is written). They never block
    -- the chain.
    if main and firstClear and ns.Zones then
      local zones = ns.Zones.openedBy(run.dungeon)
      if #zones > 0 then rewards.unlockedZones = zones end
    end
    -- Medals (Revision 2): each pays its gold once, judged from the run's team and turn count.
    local defs = dungeon and dungeon.medals or {}
    local have = type(p.medals[run.dungeon]) == "table" and p.medals[run.dungeon] or {}
    if main then medalsMet = ns.Progression.medalsMet(run.dungeon, run) end
    for _, mid in ipairs(medalsMet) do
      if not have[mid] then
        have[mid] = true
        local g = math.floor(tonumber(defs[mid] and defs[mid].gold) or 0)
        p.gold = p.gold + g
        table.insert(rewards.medals, { id = mid, name = ns.MedalNames and ns.MedalNames[mid] or mid, gold = g,
          dungeon = run.dungeon })
      end
    end
    -- The Heroic medal (Revision 4): won once, on any Heroic victory.
    if heroic and type(heroic.medal) == "table" and not have.heroic then
      have.heroic = true
      local g = math.floor(tonumber(heroic.medal.gold) or 0)
      p.gold = p.gold + g
      table.insert(rewards.medals, { id = "heroic", name = ns.MedalNames and ns.MedalNames.heroic or "heroic", gold = g,
        dungeon = run.dungeon, heroic = true })
    end
    if next(have) ~= nil then p.medals[run.dungeon] = have end
    -- Score-ranked dungeons (Revision 9, #38): the victory is scored and ranked; the rank's gold is paid once
    -- per profile (Ranked.record). Heroic has no ranked version, so this is a normal run.
    if main and dungeon and dungeon.ranked and not heroic then
      local ranked = ns.Ranked.record(p, run.dungeon, dungeon,
        { turns = run.turn, bestCombo = st.bestCombo, totalDamage = st.totalDamage, hp = run.hp, maxHp = run.maxHp,
          continues = run.continues })
      if ranked then
        p.gold = p.gold + ranked.gold
        rewards.ranked = ranked
      end
    end
    -- #93: a tournament win is scored for the week it began in, and pays its grade prizes (Core/Tournament.lua).
    if run.tournament and ns.Tournament then
      rewards.tournament, tourneyEvents = ns.Tournament.record(db, run,
        { turns = run.turn, bestCombo = st.bestCombo, totalDamage = st.totalDamage, hp = run.hp, maxHp = run.maxHp,
          continues = run.continues }, opts.now)
    end
    -- Contract (Revision 2): +1 for the victory (Heroic: heroic.contractGain) and +1 per new medal. On completion the creature
    -- joins through the normal recruit path (a duplicate gives a skill level or gold), and the
    -- contract is cleared so the player picks the next one. Progress past `need` is dropped.
    local c = p.contract
    if type(c) == "table" and ns.Progression.contractable(c.key) then
      local gained = (heroic and math.floor(tonumber(heroic.contractGain) or 1) or 1) + #rewards.medals
      c.progress = math.min(c.need, c.progress + gained)
      local info = { key = c.key, progress = c.progress, need = c.need, gained = gained, completed = false }
      if c.progress >= c.need then
        local r = ns.Profile.recruit(p, c.key, id)
        info.completed = true
        info.recruit = r
        p.contract = nil
        after[#after + 1] = { type = "recruit", uid = r.uid, key = c.key, duplicate = r.duplicate,
          skill = r.skill, gold = r.gold, cdFrom = r.cdFrom, cdTo = r.cdTo, contract = true,
          awokenFrom = r.awokenFrom, awokenTo = r.awokenTo, awakening = r.awakening }
      end
      rewards.contract = info
    end
  else
    rewards.lostDrops = Util.deepCopy(type(earned.drops) == "table" and earned.drops or {})
  end
  rewards.medalsMissed = (main and dungeon and type(p.medals) == "table") and medalsMissed(p, run, result) or {}

  -- #68: bonuses share the run's claim guard. This also checks the clears, rank and Book after rewards.
  if victory then ns.Bounties.win(db, bounties, run, rewards, medalsMet, after, opts.now) end
  ns.Feats.observe(p, st.bestCombo)
  if not opts.corrupt then ns.Feats.commit(db, after, nil, opts.now) end
  if victory then
    for _, ev in ipairs(events) do
      if ev.type == "bounty" then
        rewards.gold = rewards.gold + ev.gold
        if ev.idols > 0 then rewards.items[#rewards.items + 1] = ns.Awoken.ITEM end
        -- #80 (#83's block): a bounty pays materials of the leader's colour now; Results lists them with the run's items.
        for _ = 1, (ev.item and ev.materials or 0) do rewards.items[#rewards.items + 1] = ev.item end
      end
    end
  end

  -- Candles (the earned currency, Core/Economy.lua): a first clear, each new medal, each dungeon's Heroic
  -- once a week, a new best score in a ranked dungeon once a week, and the first win of the day. Inside the
  -- claimed guard like every other reward, and each with its own key. The last three need a clock (opts.now);
  -- without one they are skipped.
  if victory and ns.Economy then
    local Economy, now = ns.Economy, opts.now
    local list, total = {}, 0
    local function include(ev)
      if ev.type == "currency" and ev.amount > 0 then
        list[#list + 1] = { source = ev.source, amount = ev.amount, detail = ev.detail }
        total = total + ev.amount
      end
    end
    local prior = #after
    -- amount (optional): a grant of that many instead of the source's own (#64: a lead-up stage's first clear).
    local function pay(source, key, detail, amount)
      local evs = amount and Economy.grant(db, source, key, amount, now, { detail = detail })
        or Economy.earn(db, source, key, now, { detail = detail })
      for _, ev in ipairs(evs) do
        include(ev)
        after[#after + 1] = ev
      end
    end
    local daily = ns.Daily and ns.Daily.spec(run.dungeon) -- #67: a daily pays its own first-clear Candle, once
    local eventSpec = ns.Events and ns.Events.spec(run.dungeon) -- #73: an event stage pays once per event year instead
    if eventSpec then
      -- The stage counts as won this year only once the Candles are paid (or their key shows they were): a win without a
      -- clock, or against a weekly cap or a full balance, leaves them to the next win.
      local amount, ekey, year, skey = ns.Events.yearlyCandles(p, run)
      if amount > 0 then
        local evs, why = Economy.grant(db, "event", string.format("event:%s:%d:%s", ekey, year, skey), amount, now,
          { detail = ekey .. ":" .. skey, life = ns.Events.KEY_LIFE })
        local paid = 0
        for _, ev in ipairs(evs) do
          include(ev); after[#after + 1] = ev
          if ev.type == "currency" then paid = paid + ev.amount end
        end
        if paid > 0 or why == "duplicate" then ns.Events.markWon(p, ekey, year, skey) end
      end
    elseif run.tournament then
      -- #93: no first-clear Candle; the grades pay (their events were made by Tournament.record above).
      for _, ev in ipairs(tourneyEvents or {}) do include(ev); after[#after + 1] = ev end
    elseif daily then
      if ns.Daily.paysFirstClear(p, run.dungeon, firstClear) then
        pay("firstClear", "clear:" .. daily.key, run.dungeon, ns.Daily.FIRST_CLEAR_CANDLES)
      end
    elseif firstClear and main then
      -- #70: a zone's last stage pays its stage Candle and the zone's, not a dungeon's first clear.
      local zone = ns.Zones and ns.Zones.isZone(run.dungeon)
      pay("firstClear", "clear:" .. run.dungeon, run.dungeon, zone and ns.Zones.finalCandles() or nil)
    end
    if firstClear and not main and not eventSpec then
      local where = run.dungeon .. ":" .. run.stage
      pay("firstClear", "clear:" .. where, where, ns.Stages.FIRST_CLEAR_CANDLES)
    end
    for _, m in ipairs(rewards.medals) do
      pay("medal", "medal:" .. run.dungeon .. ":" .. m.id, run.dungeon .. ":" .. m.id)
    end
    if heroic then pay("heroic", "heroic:" .. run.dungeon, run.dungeon) end
    -- A new personal best in a score-ranked dungeon (#52): once a week per dungeon (the key lives until the reset).
    if rewards.ranked and rewards.ranked.best then pay("rankedBest", "rankedBest:" .. run.dungeon, run.dungeon) end
    pay("daily", "daily")
    for _, ev in ipairs(events) do include(ev) end
    for i = 1, prior do include(after[i]) end
    if total > 0 then rewards.currency = { total = total, balance = Economy.balance(db), grants = list } end
  end

  db.lastResult = rewards
  events[#events + 1] = { type = result == "victory" and "victory" or "defeat", result = result,
    rewards = Util.deepCopy(rewards) }
  for _, ev in ipairs(after) do events[#events + 1] = ev end
  return rewards
end
Game._finishRun = finishRun

-- #86: both move damage and direct-damage actives can call reinforcements.
local function reinforce(db, rng, events, now, combos)
  ns.Allies.checkRedeem(db.run, events) -- #91: a fallen Celebras is redeemed before the floor can clear
  if ns.Run.reinforce(db.run, rng, events, combos)
    and ns.Profile.markEnemiesSeen(db.profile, db.run.enemies) then
    ns.Feats.commit(db, events, nil, now)
  end
end

-- If every enemy is dead: floor clear, then the next floor or victory. Shared by moves and actives.
local function advanceIfCleared(db, rng, events, now)
  local run = db.run
  if ns.Combat.alive(run) > 0 then return false end
  if run.endgame and ns.TempleDepths.awaitingStatues(run, ns.Stages.floors(run)[run.floor]) then return false end -- #92
  local rw = ns.Stages.rewards(run) -- #64: the stage's floor rewards (the main stage's are the dungeon's)
  run.earned.xp = run.earned.xp + (rw.floorXp or 0)
  run.earned.gold = run.earned.gold + (rw.floorGold or 0)
  run.earned.floors = (run.earned.floors or 0) + 1
  local material
  if ns.Daily and ns.Daily.dropsEssence(run) then material = ns.Daily.rollEssence(run) -- #67: the day's essence
  else material = Game.rollMaterial(run) end
  if material then run.earned.items[#run.earned.items + 1] = material end
  local latent = Game.rollLatent(run)
  if latent then run.earned.items[#run.earned.items + 1] = latent end
  -- #54: an Idol of Awakening, on every run (first clears too), on its own stream (Core/Awoken.lua).
  local idol = Game.rollAwakening and Game.rollAwakening(run) or nil
  if idol then run.earned.items[#run.earned.items + 1] = idol end
  -- #87: a Tome of Knowledge, rarely, on a repeat clear of a late dungeon (its own stream, Core/Tomes.lua).
  local tome = ns.Tomes and ns.Tomes.roll(run) or nil
  if tome then run.earned.items[#run.earned.items + 1] = tome end
  -- xp/gold: the running totals so far, with the Heroic multiplier (what a victory would pay for them).
  local mult = rewardMult(run)
  events[#events + 1] = { type = "floorClear", floor = run.floor, floors = run.floors,
    xp = math.floor(run.earned.xp * mult), gold = math.floor(run.earned.gold * mult) }
  if run.floor >= run.floors then
    saveRng(run, rng)
    finishRun(db, "victory", events, { now = now })
    return true
  end
  -- #69: a dungeon with `cells` (the Stockade) opens every orb still locked before the next floor spawns.
  local def = ns.Dungeons[run.dungeon]
  if def and def.cells and type(run.board) == "table" then
    local opened = ns.Board.unlockAll(run.board)
    if #opened > 0 then events[#events + 1] = { type = "cellsOpen", floor = run.floor, cells = opened } end
  end
  run.floor = run.floor + 1
  -- Floor-scoped statuses on the team carry over; enemy-side state is per floor.
  ns.Run.spawnFloor(run, rng, events, run.firstClear)
  if ns.Profile.markEnemiesSeen(db.profile, run.enemies) then ns.Feats.commit(db, events, nil, now) end
  return true
end

-- #76, Naralex's Awakening (the Wailing Caverns' last floor; Run.startSong sets run.status.song). After a move the team
-- survived, with enemies still standing, the song counts down by 1 when the team's HP is at `below` of its max or more,
-- and falters (the count holds) when it is lower. At 0 Naralex wakes and banishes every enemy left on the floor: each
-- falls without a drop roll (no RNG), and the floor clear that follows (advanceIfCleared) wins the run. A move that
-- clears the floor never reaches the song, and actives and supplies (no turn passes) never tick it.
function Game.tickSong(run, events)
  local s = type(run.status) == "table" and run.status.song or nil
  if type(s) ~= "table" or run.hp <= 0 or ns.Combat.alive(run) == 0 then return end
  local held = run.hp >= run.maxHp * (s.below or 0.5)
  if held then s.left = s.left - 1 end
  events[#events + 1] = { type = "song", left = s.left, turns = s.turns, below = s.below, faltered = (not held) or nil }
  if s.left > 0 then return end
  run.status.song = nil
  local banished = {}
  for i, e in ipairs(run.enemies) do
    if not e.dead then banished[#banished + 1] = i end
  end
  events[#events + 1] = { type = "naralexWakes", enemies = banished }
  for _, i in ipairs(banished) do
    local e = run.enemies[i]
    e.dead, e.hp, e.intent = true, 0, nil
    if run.target == i then run.target = nil end
    events[#events + 1] = { type = "enemyDefeated", enemy = i, banished = true }
  end
end

-- The tail shared by actives and supplies (no turn passes): `after` (enemyDefeated events) follow
-- the first event, then thresholds, stats, a floor clear (or victory), refreshed intents, the RNG.
local function settleEffects(db, rng, events, after, now)
  local run = db.run
  for _, ev in ipairs(after or {}) do events[#events + 1] = ev end
  ns.Combat.checkThresholds(run, events)
  ns.TempleDepths.moira(run, events) -- #92: an active or supply can save Moira too.
  -- #85: a kill by an active or a supply can bring in a waiting enemy and changes the Scarlet zeal (no-ops elsewhere).
  ns.Combat.checkWaiting(run, events)
  ns.Combat.refreshZeal(run, events)
  trackStats(run, events)
  local mark = #events
  reinforce(db, rng, events, now)
  local cleared = advanceIfCleared(db, rng, events, now)
  if db.run then trackStats(db.run, events, mark + 1) end
  if not cleared then
    ns.Combat.refreshDirty(run, rng, events)
  end
  if db.run then saveRng(db.run, rng) end
end

------------------------------------------------------------------------ API

-- The errors the last Game.init caught and recovered from (a saved run's repair or abandon that threw), as strings,
-- for the shell to log (Main.lua, /pp report). Not saved.
Game.initErrors = {}

-- Migrates and repairs db. A run that cannot be resumed is abandoned safely (rewards guarded). A run costs at most
-- itself: if its repair throws, it is abandoned like any corrupt run, and if even the abandon throws, the run is
-- dropped; it is cleared (and claimed) first, so whatever the abandon paid before it threw is paid once, and there is no result.
-- Either error goes to Game.initErrors.
function Game.init(db)
  Game.initErrors = {}
  db = ns.Save.migrate(db)
  if db.run ~= nil then
    local readable, ok = pcall(ns.Run.validate, db.run)
    if not readable then
      Game.initErrors[#Game.initErrors + 1] = "the saved run could not be read: " .. tostring(ok)
      ok = false
    end
    if ok and db.profile.claimed[db.run.id] then ok = false end
    if not ok then
      local events = {}
      local closed, err = pcall(finishRun, db, "abandoned", events, { corrupt = true })
      if not closed then Game.initErrors[#Game.initErrors + 1] = "the saved run could not be closed: " .. tostring(err) end
      db.run = nil
    else
      -- A run saved by a build without the book: its current floor counts as met.
      ns.Profile.markEnemiesSeen(db.profile, db.run.enemies)
    end
  end
  -- #68: a veteran's saved milestones are settled in one grant on upgrade.
  local p, events = db.profile, {}
  local active = type(db.run) == "table" and db.run.stats
  local last = type(db.lastResult) == "table" and db.lastResult.recap
  ns.Feats.observe(p, type(active) == "table" and tonumber(active.bestCombo) or nil)
  ns.Feats.observe(p, type(last) == "table" and tonumber(last.bestCombo) or nil)
  ns.Feats.commit(db, events, p.feats == nil)
  return db, events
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

-- Whether the Heroic version of a dungeon is open (Revision 4): the dungeon has one and the profile
-- holds its Cleared medal.
function Game.heroicUnlocked(db, dungeonKey)
  local d = ns.Dungeons[dungeonKey]
  if not (d and type(d.heroic) == "table") then return false end
  local have = db.profile.medals and db.profile.medals[dungeonKey]
  return type(have) == "table" and have.cleared == true
end

-- A helper record made safe for a run or a preview (#39, #62): Helpers.sanitize's record, plus its source
-- ("adventurer", "friend", "guild": a short lower-case word the screens may name) when it has one. nil when unusable.
function Game.helperRecord(record)
  if not ns.Helpers then return nil end
  local r = ns.Helpers.sanitize(record)
  if not r then return nil end
  local source = type(record) == "table" and record.source or nil
  if type(source) == "string" and #source <= 16 and source:find("^%l+$") then r.source = source end
  return r
end

-- Starts a run. seed is optional (the UI passes time(); the default is derived from the run id).
-- opts (optional): { heroic = true } starts the Heroic version (Revision 4); { stage = key } a lead-up stage (#64,
-- Core/Stages.lua; nil or the dungeon key is the main stage, the dungeon itself).
-- Returns run, events  or  nil, reason ("stageLocked": the stage before it is not cleared; "heroicStage": Heroic is
-- the main stage's only; "unknownStage").
function Game.startRun(db, dungeonKey, seed, opts)
  local p = db.profile
  opts = type(opts) == "table" and opts or {}
  local heroic = opts.heroic == true
  if db.run then return nil, "runInProgress" end
  local dungeon = ns.Dungeons[dungeonKey]
  if not dungeon then return nil, "unknownDungeon" end
  -- #67: a daily dungeon (Core/Daily.lua) opens by its own rule: today's daily, its tier's gate. opts.now is the clock.
  local daily = ns.Daily and ns.Daily.isDaily(dungeonKey)
  -- #73: a holiday event's dungeon (Core/Events.lua) starts only inside its window; its stages open in order as any.
  local event = ns.Events and ns.Events.isEvent(dungeonKey)
  -- #93: the Ranking Tournament (Core/Tournament.lua) opens with its gate and plays the current week's dungeon.
  local tourney = ns.Tournament and ns.Tournament.isTournament(dungeonKey)
  local tourneyWeek
  if tourney then
    local ok, w = ns.Tournament.canStart(db, opts.now)
    if not ok then return nil, w end
    tourneyWeek = w.id
    ns.Tournament.install(tourneyWeek)
  end
  if daily then
    local ok, why = ns.Daily.canStart(p, dungeonKey, opts.now)
    if not ok then return nil, why end
  elseif event then
    local ok, why = ns.Events.canStart(p, dungeonKey, opts.now)
    if not ok then return nil, why end
  elseif not ns.Profile.isUnlocked(p, dungeonKey) then return nil, "locked" end
  local stage = ns.Stages.get(dungeonKey, opts.stage)
  if not stage then return nil, "unknownStage" end
  local stageKey = ns.Stages.runKey(stage)
  if heroic and stageKey then return nil, "heroicStage" end
  if not daily and not ns.Stages.isOpen(p, dungeonKey, stage.key) then return nil, "stageLocked" end
  if heroic and not Game.heroicUnlocked(db, dungeonKey) then return nil, "heroicLocked" end
  if #ns.Profile.teamUids(p) == 0 then return nil, "noTeam" end
  local tutorial = (not heroic) and (not p.tutorial.drag) and dungeon.tutorial ~= nil
  -- The helper (#39, #62) borrowed for this run, slot 6: re-checked here (the record may have come over the wire),
  -- never on the tutorial run (its calibration assumes the player's own team), and only with a leader to help.
  local borrowed = nil
  if opts.helper ~= nil then
    if not ns.Helpers then return nil, "badHelper" end
    borrowed = Game.helperRecord(opts.helper)
    if not borrowed then return nil, "badHelper" end
    if tutorial then return nil, "helperTutorial" end
    if #ns.Run.teamMembers(p, nil, borrowed) == 0 then return nil, "noTeam" end
  end
  -- #93: the week's team rule, judged once on the team as it starts (the borrowed helper included).
  if tourney then
    local allowed = ns.Tournament.teamAllowed(ns.Tournament.stamp(tourneyWeek).rule, ns.Run.teamMembers(p, nil, borrowed))
    if not allowed then return nil, "tournamentRule" end
    ns.Tournament.settle(db, opts.now)
  end
  -- Never reuse a claimed id (a repaired profile may have lost nextRunId).
  local id = "r" .. fmtInt(p.nextRunId)
  while p.claimed[id] do
    p.nextRunId = p.nextRunId + 1
    id = "r" .. fmtInt(p.nextRunId)
  end
  p.nextRunId = p.nextRunId + 1
  if stageKey then seed = seed or ns.RNG.seedFrom(dungeonKey, stageKey, id, fmtInt(p.nextUid)) end
  seed = seed or ns.RNG.seedFrom(dungeonKey, id, fmtInt(p.nextUid))
  -- A Heroic run is never a first clear (no 100% boss drop, no first-clear bonus or trophy).
  local run = ns.Run.new(p, dungeonKey, seed, { id = id, tutorial = tutorial, heroic = heroic, stage = stageKey,
    firstClear = (not heroic) and isFirstClear(p, dungeonKey, stageKey) or nil, borrowed = borrowed })
  run.materialEligible = not isFirstClear(p, dungeonKey, stageKey) or nil
  if tourney then run.tournament = ns.Tournament.stamp(tourneyWeek) end -- #93: the week, kept across the reset
  if daily then run.daily = ns.Daily.stamp(dungeonKey, opts.now) end -- #67: the day's terms, kept across the reset
  if event then run.event = ns.Events.stamp(dungeonKey, opts.now) end -- #73: the event year, kept past the window
  -- Supplies (Revision 3): the loadout, as far as the bag holds it, leaves the bag for the run.
  run.supplies = {}
  if type(p.bag) ~= "table" then p.bag = {} end
  for _, key in ipairs(type(p.loadout) == "table" and p.loadout or {}) do
    local n = tonumber(p.bag[key]) or 0
    if ns.Supplies and ns.Supplies[key] and n >= 1 then
      p.bag[key] = n > 1 and (n - 1) or nil
      run.supplies[#run.supplies + 1] = { key = key, used = false }
    end
  end
  db.run = run
  db.lastResult = nil
  local events = {}
  local rng = newRng(run)
  ns.Run.spawnFloor(run, rng, events, run.firstClear)
  if ns.Profile.markEnemiesSeen(p, run.enemies) then ns.Feats.commit(db, events) end
  saveRng(run, rng)
  table.insert(events, 1, { type = "runStart", runId = id, dungeon = dungeonKey, stage = stageKey,
    board = ns.Board.serialize(run.board), hp = run.hp, maxHp = run.maxHp, tutorial = run.tutorial and true or nil,
    heroic = run.heroic, modifier = run.modifier and Util.deepCopy(run.modifier) or nil,
    helper = borrowed and { from = borrowed.from, key = borrowed.key, level = borrowed.level } or nil })
  return run, events
end

-- The borrowed helper of a run (#39, #62): { from, key, level, skill, awoken, source } or nil for a run without one.
function Game.borrowedHelper(run)
  for _, m in ipairs(type(run) == "table" and type(run.team) == "table" and run.team or {}) do
    if type(m) == "table" and type(m.borrowed) == "table" then
      return { from = m.borrowed.from, key = m.key, level = m.level, skill = m.skill, awoken = m.awoken,
        source = m.borrowed.source }
    end
  end
  return nil
end

-- The creature this player shares with the guild (#39): Helpers.own plus its name.
-- { uid, key, level, skill, default } or nil with nothing to share.
function Game.sharedHelper(db)
  if not ns.Helpers then return nil end
  return ns.Helpers.own(db.profile)
end

-- Shares a collection creature with the guild; nil goes back to the default (the active team's leader).
-- Returns true, or false, "unknown".
function Game.setSharedHelper(db, uid)
  local p = db.profile
  if uid ~= nil and not (p.collection[uid] and ns.Creatures[p.collection[uid].key]) then return false, "unknown" end
  p.sharedHelper = uid
  return true
end

-- Stamps the day the wandering adventurers (#62, Core/Adventurers.lua) are drawn for. `day` is a whole day
-- number from the UI's clock (the core has none); `seed` (optional, the UI passes time()) starts the profile's
-- own seed the first time. A new day gives three new adventurers; the same day changes nothing.
-- Returns true (and whether the day changed), or false, "badDay".
function Game.adventurerDay(db, day, seed)
  if not ns.Adventurers then return false, "badDay" end
  return ns.Adventurers.stamp(db.profile, day, seed)
end

-- Uses the active of team slot `slot`. Costs no turn. Returns true, events  or  false, reason.
-- now (optional, here and in useSupply and submitMove): the clock for the Candles a victory pays
-- (see Core/Economy.lua); the UI passes it, and without it the clock-bound grants are skipped.
function Game.useActive(db, slot, now)
  local run = db.run
  if not run then return false, "noRun" end
  if run.downed then return false, "downed" end
  local ok, reason = ns.Skills.canUse(run, slot)
  if not ok then return false, reason end
  local rng = newRng(run)
  local member = run.team[slot]
  local effects, after = ns.Skills.useActive(run, slot, rng)
  local events = { { type = "active", slot = slot, skill = member.active, effects = effects,
    cd = member.cd, hp = run.hp } }
  settleEffects(db, rng, events, after, now)
  return true, events
end

-- Uses supply `index` of run.supplies (Revision 3). Costs no turn, like an active, and is consumed.
-- Returns true, events  or  false, reason ("noRun" | "badIndex" | "used" | "unknown").
function Game.useSupply(db, index, now)
  local run = db.run
  if not run then return false, "noRun" end
  if run.downed then return false, "downed" end
  local list = type(run.supplies) == "table" and run.supplies or {}
  local s = type(index) == "number" and list[index] or nil
  if type(s) ~= "table" then return false, "badIndex" end
  if s.used then return false, "used" end
  local def = ns.Supplies and ns.Supplies[s.key]
  if not def then return false, "unknown" end
  local rng = newRng(run)
  s.used = true
  local effects, after = ns.Skills.applyEffects(run, def.effects, rng)
  local events = { { type = "supply", index = index, key = s.key, effects = effects, hp = run.hp } }
  settleEffects(db, rng, events, after, now)
  return true, events
end

function Game.setTarget(db, enemyIndex)
  local run = db.run
  if not run then return end
  local e = enemyIndex and run.enemies[enemyIndex]
  -- A phased enemy (Revision 5, Shadow Port) cannot be selected.
  if e and ns.Combat.targetable(e) then run.target = enemyIndex else run.target = nil end
end

function Game.moveTime(db)
  return ns.Combat.moveTime(db.run)
end

-- Validates a drag path against the board without touching it. Returns swaps or nil, reason.
-- Locked orbs (Board.isLocked) are walls: a path that starts on a locked orb, or enters a locked cell, is
-- rejected with "locked" (no turn, no RNG drawn), not cut short. BoardView and DragPath never produce one,
-- so a rejection here means a scripted or stale path. Locked cells never move during a path (only the held
-- orb and the orbs it swaps with do, and neither is locked), so checking the board as it is now is exact.
-- A forced start (run.startCell, an enemy's Charge): the path must begin on that cell, else "start" (no turn, no RNG).
local function checkPath(board, path, startCell)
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
  if board.mods then
    for k = 1, #path do
      if ns.Board.isLocked(board, path[k]) then return nil, "locked" end
    end
  end
  if startCell and path[1] ~= startCell then return nil, "start" end
  -- Tape (a cell effect, Board.isTaped) is a wall in the same way: reason "taped".
  if board.tape then
    for k = 1, #path do
      if ns.Board.isTaped(board, path[k]) then return nil, "taped" end
    end
  end
  return swaps
end

-- Plays one turn. Returns events (empty plus a reason when the move was rejected: no turn passes).
-- opts (optional): { offerContinue = true }. With it a lethal move leaves the run downed (0 HP, the
-- floor kept) when a continue can be bought, instead of ending it: the last event is then `downed` and
-- the caller must follow with Game.continueRun or Game.giveUp. Only the battle screen asks for this;
-- without the option a lethal move ends the run as it always did.
function Game.submitMove(db, path, now, opts)
  local run = db.run
  if not run then return {}, "noRun" end
  if run.downed then return {}, "downed" end
  local swaps, why = checkPath(run.board, path, run.startCell)
  if not swaps then return {}, why end
  run.startCell = nil   -- the forced start is used up by an accepted move; an enemy may force the next one

  local Board, Combat = ns.Board, ns.Combat
  local events = {}
  local rng = newRng(run)
  Board.applyPath(run.board, path)
  local before = Board.serialize(run.board)
  -- No Skyfall (active skill): while run.status.noSkyfall lasts, refilled orbs never make a match.
  -- Enhanced skyfall (Combat.plusSkyfall): nil today, so no extra draw.
  local res = Board.resolve(run.board, rng, { weights = Combat.skyfallWeights(run),
    avoidMatches = run.status.noSkyfall ~= nil or nil, plusChance = Combat.plusSkyfall(run) })
  local n = 0
  for _, step in ipairs(res.steps) do
    for _, c in ipairs(step.combos) do n = n + 1; c.n = n end
  end
  run.turn = run.turn + 1
  events[#events + 1] = { type = "board", before = before, steps = res.steps, after = Board.serialize(run.board),
    swaps = swaps }
  local summary = Combat.summarize(res.combos)
  -- Shapes that pay this turn (#6): combo.paid on the board event's own combos, for the board's callout.
  Combat.markShapes(run, res.combos, summary)
  -- Extra combos (active skill "addCombos"): banked combos join the count of the next move that makes a combo.
  -- They raise the combo multiplier, leader combo conditions and combo shields (summary.total), and are listed
  -- apart in the event so the UI can say "+2 skill" and the stats count only real combos.
  local bonus = 0
  if run.status.bonusCombos and summary.total > 0 then
    bonus = math.max(0, math.floor(tonumber(run.status.bonusCombos) or 0))
    run.status.bonusCombos = nil
    summary.total = summary.total + bonus
    summary.bonus = bonus
  end
  events[#events + 1] = { type = "comboTotal", combos = summary.total, mult = Combat.comboMult(summary.total),
    bonus = bonus > 0 and bonus or nil }

  -- 2. attacks, 3. heal
  Combat.applyAttacks(run, summary, rng, events)
  Combat.checkThresholds(run, events)
  ns.TempleDepths.moira(run, events, true) -- #92: the Emperor gets the last blow before Moira's deadline.
  -- #85: a waiting enemy steps in when the one it waits for has fallen, and the Scarlet zeal follows who is standing.
  -- Both are no-ops (no event, no RNG) in every other dungeon.
  Combat.checkWaiting(run, events)
  Combat.refreshZeal(run, events)
  Combat.applyHeal(run, summary, events)
  Combat.applyUnbind(run, summary, events)
  Combat.applyPoisonOrbs(run, summary, events)
  -- 4. statuses, then board hazards. Floods tick on every move; other board clocks only tick while
  -- the floor is being fought. After poison, so poison's 1 HP floor never undoes an explosion.
  Combat.tickStatuses(run, events)
  Combat.tickBoard(run, events, { floodOnly = Combat.alive(run) == 0 })
  if run.hp > 0 then ns.TempleDepths.blood(run, res.combos, rng, events) end -- #92
  -- 5. enemies (not when an explosion already felled the team)
  if Combat.alive(run) > 0 and run.hp > 0 then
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

  local damage, combos = trackStats(run, events)
  -- #68: turn posters and the combo Feat can complete even on a turn that ends in defeat.
  ns.Bounties.move(db, events, damage, combos, now)
  if ns.Feats.observe(db.profile, run.stats.bestCombo) then ns.Feats.commit(db, events, nil, now) end

  -- 6. defeat, 7. floor clear
  if run.hp <= 0 then
    saveRng(run, rng)
    local offer = type(opts) == "table" and opts.offerContinue and Game.continueInfo(db) or nil
    if offer and offer.left > 0 and offer.affordable then
      run.hp, run.downed = 0, true
      events[#events + 1] = { type = "downed", price = offer.price, balance = offer.balance, used = offer.used,
        left = offer.left }
      return events
    end
    finishRun(db, "defeat", events)
    return events
  end
  Game.tickSong(run, events) -- #76: Naralex's Awakening (a no-op on every floor without the song)
  ns.Allies.tick(run, rng, events) -- #91: Maraudon's waters and the allies (a no-op, no RNG, everywhere else)
  local mark = #events
  reinforce(db, rng, events, now, res.combos)
  advanceIfCleared(db, rng, events, now)
  if db.run then
    trackStats(db.run, events, mark + 1) -- preemptive actions on the next floor
    saveRng(db.run, rng)
  end
  return events
end

-- Starts the whole game over: every bit of progress goes (starter, collection, teams, gold, Candles, materials,
-- dungeons, medals, contracts, the run and any waiting result), as if the addon were new. Kept: the settings and
-- the window (they are preferences, not progress), and the Candles bookkeeping that stops farming (the keys
-- that say what was already paid, and this week's caps), so starting over never pays the same quest, level or
-- boss twice nor refills a week's cap. The db table is reset in place (SavedVariables keeps the same table).
-- Returns events.
function Game.resetAccount(db)
  local keep = { settings = db.settings, window = db.window }
  local old = db.profile and db.profile.economy
  local fresh = ns.Save.newDb()
  for k in pairs(db) do db[k] = nil end
  for k, v in pairs(fresh) do db[k] = v end
  if type(keep.settings) == "table" then db.settings = keep.settings end
  if type(keep.window) == "table" then db.window = keep.window end
  if type(old) == "table" and ns.Economy then
    local e = ns.Economy.new()
    e.keys, e.keyCount, e.clock = old.keys, old.keyCount, old.clock
    if type(old.week) == "table" then e.week = { ends = old.week.ends, used = old.week.used, told = {} } end
    db.profile.economy = ns.Economy.repair(e)
  end
  return { { type = "accountReset" } }
end

function Game.abandonRun(db)
  if not db.run then return {}, "noRun" end
  local events = {}
  -- Leaving a downed run is the defeat it already was.
  finishRun(db, db.run.downed and "defeat" or "abandoned", events)
  return events
end

------------------------------------------------------------------------ continue after a defeat

Game.MAX_CONTINUES = 2   -- per run; the price is ns.Economy.PRICE.continue

-- Team debuffs a continue clears (run.status). The team's own buffs (shield, move bonus, attack buffs,
-- banked combos, no-skyfall) stay, and so do the board, its hazards and the enemies.
local CONTINUE_CLEARS = { "poison", "haste", "veil", "atkDown", "rcvDown", "awokenBind" }

-- The continue of the run in progress: { price, balance, affordable, used, max, left, downed }.
-- nil without a run.
function Game.continueInfo(db)
  local run = db.run
  if not run then return nil end
  local price = ns.Economy.PRICE.continue
  local balance = ns.Economy.balance(db)
  local used = math.floor(tonumber(run.continues) or 0)
  local dungeon = ns.Dungeons[run.dungeon]
  local heroic = run.heroic and dungeon and dungeon.heroic
  local stage = ns.Stages.ofRun(run) -- #64: a lead-up stage has its own recommended level
  local recommended = tonumber(heroic and heroic.recommended) or tonumber(stage and stage.recommended)
    or tonumber(dungeon and dungeon.recommended)
  local levels, count = 0, 0
  for _, member in ipairs(run.team or {}) do
    levels, count = levels + (tonumber(member.level) or 1), count + 1
  end
  local underleveled = recommended ~= nil and count > 0 and levels / count <= recommended - 3
  return { price = price, balance = balance, affordable = balance >= price, used = used,
    max = Game.MAX_CONTINUES, left = math.max(0, Game.MAX_CONTINUES - used), downed = run.downed == true,
    underleveled = underleveled }
end

-- Buys a continue for a downed run: the price is spent and the team stands up again in one step.
-- Full HP on the same floor; binds, skill delays, poison, the move-time cut, the veil, the attack and
-- recovery cuts and changed attributes are cleared, and a swapped leader goes back to slot 1.
-- Returns true, events (the spend, then { type = "continue", n, price, balance, hp, maxHp, cleared = { names },
-- swapSlot?, team, teamStatus, rcv }) or false, "noRun" | "notDowned" | "noContinues" | "funds".
function Game.continueRun(db, now)
  local run = db.run
  if not run then return false, "noRun" end
  if not run.downed then return false, "notDowned" end
  local info = Game.continueInfo(db)
  if info.left <= 0 then return false, "noContinues" end
  local ok, spent = ns.Economy.spend(db, info.price, "Continue", now)
  if not ok then return false, spent end

  local st = run.status
  local cleared, swapSlot = {}, nil
  -- The leader first: team HP depends on who leads.
  if st.leaderSwap then
    swapSlot = st.leaderSwap.slot
    ns.Combat.swapLeader(run, swapSlot)
    st.leaderSwap = nil
    cleared[#cleared + 1] = "leaderSwap"
  end
  local bound, changed, delayed = false, false, false
  for _, m in ipairs(run.team) do
    if (m.bound or 0) > 0 then m.bound = 0; bound = true end
    if m.attributeChange and m.attributeChange.source ~= "active" then
      m.attr, m.attributeChange = m.attributeChange.original, nil; changed = true
    end
    if m.active and m.cdMax and (m.cd or 0) > m.cdMax then m.cd = m.cdMax; delayed = true end
  end
  if bound then cleared[#cleared + 1] = "bind" end
  if changed then cleared[#cleared + 1] = "attributeChange" end
  if delayed then cleared[#cleared + 1] = "skillDelay" end
  for _, key in ipairs(CONTINUE_CLEARS) do
    if st[key] then st[key] = nil; cleared[#cleared + 1] = key end
  end
  run.maxHp, run.rcv = ns.Run.teamTotals(run.team, run.badge)
  run.hp = run.maxHp
  run.downed = nil
  run.continues = info.used + 1

  local events = {}
  for i = 1, #spent do events[#events + 1] = spent[i] end
  events[#events + 1] = { type = "continue", n = run.continues, price = info.price, balance = ns.Economy.balance(db),
    hp = run.hp, maxHp = run.maxHp, rcv = run.rcv, cleared = cleared, swapSlot = swapSlot,
    team = Util.deepCopy(run.team), teamStatus = Util.deepCopy(run.status) }
  trackStats(run, events)   -- a leader swapped back moves its damage tally with it
  return true, events
end

-- Turns the continue down: the downed run ends as a defeat. Returns events, or {} plus "noRun" | "notDowned".
function Game.giveUp(db)
  local run = db.run
  if not run then return {}, "noRun" end
  if not run.downed then return {}, "notDowned" end
  local events = {}
  finishRun(db, "defeat", events)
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
  if not e or not ns.Creatures[e.key] or e.level >= ns.Progression.levelCap(e) then return nil end
  return ns.Progression.trainCostFor(p, e)
end

-- Training: one instant level for gold. XP already earned toward the next level is kept.
function Game.train(db, uid)
  -- No upgrade during a run (#53): the run keeps its snapshot, so a level bought now would not show until the
  -- next run; Train refuses like evolve, limit break and plus points do.
  if db.run then return false, "inRun" end
  local p = db.profile
  local e = p.collection[uid]
  if not e then return false, "unknown" end
  if e.level >= ns.Progression.levelCap(e) then return false, "maxLevel" end
  local cost, catchUp = ns.Progression.trainCostFor(p, e)
  if p.gold < cost then return false, "gold" end
  p.gold = p.gold - cost
  p.lastSpend = p.nextRunId
  e.level = e.level + 1
  -- e.xp stays: it was below xpToNext(old level), which is below xpToNext(new level).
  if e.level >= ns.Progression.levelCap(e) then e.xp = 0 end
  return true, { { type = "levelUp", uid = uid, key = e.key, level = e.level, from = e.level - 1, cost = cost,
    catchUp = catchUp or nil } }
end

-- Shared grant hook for dungeon rewards and the future Candles shop. No currency is spent here.
function Game.grantMaterial(db, key, count)
  local item = ns.Items[key]
  if not item or item.kind ~= "material" or type(count) ~= "number" or count ~= count or count == math.huge or count < 1 then return false end
  db.profile.items = db.profile.items or {}
  db.profile.items[key] = math.min(9999, (db.profile.items[key] or 0) + math.floor(count))
  return true
end

-- Called once for each cleared floor. Its stream never advances combat or recruiting RNG.
function Game.rollMaterial(run)
  if run.materialEligible ~= true then return nil end
  local rng = ns.RNG.new(run.materialRng or ns.RNG.seedFrom("materials", ns.Util.fmtInt(run.seed or 1)))
  local key
  if rng:float() < 0.2 then key = ns.MaterialOrder[rng:int(1, #ns.MaterialOrder)] end
  run.materialRng = rng.state
  return key
end

-- Latent tokens (#34): called once for each cleared floor, like materials and on the same terms (a dungeon cleared
-- before), on a stream of its own (run.latentRng), so it never moves combat, recruiting or material numbers.
-- Each floor has Game.LATENT_CHANCE of one token, chosen equally from ns.LatentOrder.
Game.LATENT_CHANCE = 0.1
function Game.rollLatent(run)
  if run.materialEligible ~= true or type(ns.LatentOrder) ~= "table" or #ns.LatentOrder == 0 then return nil end
  local rng = ns.RNG.new(run.latentRng or ns.RNG.seedFrom("latents", ns.Util.fmtInt(run.seed or 1)))
  local key
  if rng:float() < Game.LATENT_CHANCE then key = ns.LatentOrder[rng:int(1, #ns.LatentOrder)] end
  run.latentRng = rng.state
  return key
end

function Game.evolve(db, uid, target)
  if db.run then return false, "inRun" end
  local p = db.profile
  local e = p.collection[uid]
  if not e then return false, "unknown" end
  if not target and #ns.Progression.evolutionChoices(e.key) > 1 then return false, "choiceRequired" end
  local ok, reason = ns.Progression.canEvolve(p, e, target)
  if not ok then return false, reason end
  local c = ns.Creatures[e.key]
  p.gold = p.gold - (c.evolveGold or 0)
  if (c.evolveGold or 0) > 0 then p.lastSpend = p.nextRunId end
  if c.evolveItem then p.items[c.evolveItem] = p.items[c.evolveItem] - 1 end
  local from = e.key
  e.key = target or c.evolvesTo
  -- #54: the unlock count carries over, capped at the new form's list (nil stays nil: all unlocked).
  if ns.Awoken then ns.Awoken.repair(e) end
  ns.Profile.markSeen(p, e.key)
  -- The new form keeps level, XP and skill level; its higher cap leaves room to grow.
  local events = { { type = "evolve", uid = uid, from = from, key = e.key } }
  ns.Feats.commit(db, events)
  return true, events
end

-- Puts uid (or nil to clear) into a team slot. The leader slot cannot be emptied. A uid already
-- in the team swaps places with the slot's current member.
function Game.setTeamSlot(db, teamIdx, slot, uid)
  local p = db.profile
  if db.run then return false, "runInProgress" end -- the run keeps its own team snapshot
  if type(slot) ~= "number" or slot < 1 or slot > ns.Profile.TEAM_SIZE or slot ~= math.floor(slot) then
    return false, "badSlot"
  end
  if not ns.Profile.validTeam(teamIdx, p) then return false, "badTeam" end
  local team = p.teams[teamIdx] or {}
  if uid == nil then
    if slot == 1 then return false, "leaderRequired" end
    team[slot] = nil
    ns.TeamConfig.setAssist(p, teamIdx, slot, nil)
    p.teams[teamIdx] = team
    return true
  end
  if not p.collection[uid] then return false, "unknown" end
  if ns.TeamConfig.assistSlot(p, teamIdx, uid) then return false, "assistBusy" end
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

------------------------------------------------------------------------ saved teams

-- The saved teams for the team tabs, one record per available place:
-- { index, active, empty, count, leader = creatureKey|nil, members = { { slot, uid, key } } }.
-- members are in slot order and hold only creatures this build knows; leader is the slot-1 creature.
function Game.teams(db)
  local p = db.profile
  local out = {}
  for t = 1, ns.Profile.teamCount(p) do
    local team = type(p.teams[t]) == "table" and p.teams[t] or {}
    local rec = { index = t, active = t == p.activeTeam, empty = ns.Profile.teamEmpty(p, t), members = {} }
    for slot = 1, ns.Profile.TEAM_SIZE do
      local e = team[slot] and p.collection[team[slot]]
      if e and ns.Creatures[e.key] then
        rec.members[#rec.members + 1] = { slot = slot, uid = e.uid, key = e.key }
        if slot == 1 then rec.leader = e.key end
      end
    end
    rec.count = #rec.members
    out[t] = rec
  end
  return out
end

-- Makes a saved team the one runs use. Refused during a run ("inRun": the screens show the profile team
-- beside a run that plays its own snapshot) and for an empty team ("emptyTeam": once a starter is chosen
-- the active team always has someone in it). Returns true or false, reason.
function Game.setActiveTeam(db, teamIdx)
  local p = db.profile
  if not ns.Profile.validTeam(teamIdx, p) then return false, "badTeam" end
  if teamIdx == p.activeTeam then return true end
  if db.run then return false, "inRun" end
  if ns.Profile.teamEmpty(p, teamIdx) then return false, "emptyTeam" end
  p.activeTeam = teamIdx
  return true
end

-- Copies team `from` over team `to`, slot for slot (holes included); whatever `to` held is replaced.
-- Returns true or false, reason ("badTeam", also for from == to; "inRun"; "emptyTeam" when `from` is empty).
function Game.copyTeam(db, from, to)
  local p = db.profile
  if not (ns.Profile.validTeam(from, p) and ns.Profile.validTeam(to, p)) or from == to then return false, "badTeam" end
  if db.run then return false, "inRun" end
  if ns.Profile.teamEmpty(p, from) then return false, "emptyTeam" end
  local src, copy = p.teams[from], {}
  for slot = 1, ns.Profile.TEAM_SIZE do copy[slot] = src[slot] end
  p.teams[to] = copy
  ns.TeamConfig.copy(p, from, to)
  return true
end

-- Empties a saved team (its creatures stay in the collection). Clearing the active team hands over to the
-- nearest saved team, the one before it first; the last saved team cannot be cleared ("lastTeam").
-- Returns true or false, reason ("badTeam" | "inRun" | "lastTeam").
function Game.clearTeam(db, teamIdx)
  local p = db.profile
  if not ns.Profile.validTeam(teamIdx, p) then return false, "badTeam" end
  if db.run then return false, "inRun" end
  if teamIdx == p.activeTeam then
    local nxt
    for t = teamIdx - 1, 1, -1 do
      if not ns.Profile.teamEmpty(p, t) then nxt = t break end
    end
    for t = teamIdx + 1, ns.Profile.teamCount(p) do
      if nxt then break end
      if not ns.Profile.teamEmpty(p, t) then nxt = t end
    end
    if not nxt then return false, "lastTeam" end
    p.activeTeam = nxt
  end
  p.teams[teamIdx] = {}
  ns.TeamConfig.clear(p, teamIdx)
  return true
end

-- Would a saved team (default: the active one) earn this dungeon's Restricted medal if it won now?
-- { rule, need = the rule's text, met, offenders = { creature names } }, or nil when the dungeon has no
-- such medal. The same judgement as the commit's (Progression.medalProgress on the team's members).
-- A borrowed helper for a preview (#39): opts.helper sanitized, or nil. Judged and shown exactly as the run
-- would be built with it (slot 6, after the team's own five).
local function previewBorrowed(opts)
  if type(opts) ~= "table" or opts.helper == nil then return nil end
  return Game.helperRecord(opts.helper)
end

-- opts (optional): { helper = record } judges the team with that helper in slot 6 (#39, #62).
function Game.restrictedCheck(db, dungeonKey, teamIdx, opts)
  local d = ns.Dungeons[dungeonKey]
  local m = d and d.medals and d.medals.restricted
  if not m then return nil end
  local members = ns.Run.teamMembers(db.profile, teamIdx, previewBorrowed(opts))
  for _, rec in ipairs(ns.Progression.medalProgress(dungeonKey, { team = members, turn = 0 })) do
    if rec.id == "restricted" then
      return { rule = m.rule, need = rec.need, met = rec.met, offenders = rec.got }
    end
  end
  return nil
end

-- Team preview for the team screen: { hp, rcv, moveTime, members = {...}, leader, leaderName,
-- leaderText, helper, helperName, helperText, helperSlot, helperUid }. The helper is the borrowed slot-6
-- creature (members[i].helper == true, #62); its leader skill applies alongside the leader's. Without
-- opts.helper the team has no helper and the helper fields are nil.
-- opts (optional): { helper = record } previews the team with that helper in slot 6 (#39, #62); the preview's
-- `borrowed` is then { from, key, level, source } and the helper fields describe the borrowed creature.
function Game.teamPreview(db, teamIdx, opts)
  local p = db.profile
  teamIdx = teamIdx or p.activeTeam
  local borrowed = previewBorrowed(opts)
  local members = ns.Run.teamMembers(p, teamIdx, borrowed)
  local badge = ns.TeamConfig.badge(p, teamIdx)
  local hp, rcv = ns.Run.teamTotals(members, badge)
  local leaderKey = members[1] and members[1].leader
  local helper = ns.Skills.helperOf(members)
  local helperKey = helper and helper.leader
  local fake = { team = members, status = {}, badge = badge }
  local function name(k) return k and ns.Leaders[k] and ns.Leaders[k].name or nil end
  local function text(k) return k and ns.Describe and ns.Describe.leader(k) or nil end
  return {
    hp = hp, rcv = rcv, members = members, badge = badge,
    moveTime = ns.Combat.moveTime(fake),
    leader = leaderKey, leaderName = name(leaderKey), leaderText = text(leaderKey),
    helper = helperKey, helperName = name(helperKey), helperText = text(helperKey),
    helperSlot = helper and ns.Profile.HELPER_SLOT or nil, helperUid = helper and helper.uid or nil,
    borrowed = (borrowed and helper) and { from = borrowed.from, key = borrowed.key, level = borrowed.level,
      source = borrowed.source } or nil,
  }
end

-- The recruits a dungeon can give, with their current chance (pity included): see
-- Describe.dungeonDrops. For the dungeon cards ("Likely drops").
-- stageKey (optional, #64): a lead-up stage's floors instead of the main stage's.
function Game.likelyDrops(db, dungeonKey, stageKey)
  return ns.Describe.dungeonDrops(dungeonKey, db.profile, stageKey)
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
  -- Where each creature also drops (Revision 3): the best base chance per dungeon, without pity
  -- (a boss: 1 before the profile's first clear, BOSS_REPEAT_DROP after).
  local dropsBy = {}
  for _, dk in ipairs(ns.DungeonOrder) do
    for _, r in ipairs(ns.Describe.dungeonDrops(dk, p)) do
      dropsBy[r.key] = dropsBy[r.key] or {}
      table.insert(dropsBy[r.key], { dungeon = dk, chance = r.base })
    end
  end
  -- #70: a zone's recruits drop in its stages; the zone is listed once, at its best chance.
  for _, dk in ipairs(ns.Zones and ns.Zones.order() or {}) do
    local best = {}
    for _, s in ipairs(ns.Stages.list(dk)) do
      for _, r in ipairs(ns.Describe.dungeonDrops(dk, p, s.key)) do
        if not best[r.key] or r.base > best[r.key] then best[r.key] = r.base end
      end
    end
    for key, chance in pairs(best) do
      dropsBy[key] = dropsBy[key] or {}
      table.insert(dropsBy[key], { dungeon = dk, chance = chance })
    end
  end
  for key, c in pairs(ns.Creatures) do
    if ns.Progression.contractable(key) then
      local entry = ns.Profile.lineEntry(p, key)
      out[#out + 1] = { key = key, name = c.name, need = ns.Progression.contractNeed(key), owned = entry ~= nil,
        skill = entry and entry.skill or 0, skillCap = ns.Progression.skillCap(entry and entry.key or key),
        rarity = c.rarity or 1, drops = dropsBy[key] or {} }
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
  -- Revision 4: the Heroic medal last, when the dungeon has a Heroic version. unlocked = Heroic is open.
  local h = d.heroic
  if type(h) == "table" and type(h.medal) == "table" then
    out[#out + 1] = { id = "heroic", name = ns.MedalNames.heroic or "Heroic",
      desc = ns.Describe.medalDesc(dungeonKey, "heroic"), gold = h.medal.gold or 0, earned = have.heroic == true,
      heroic = true, unlocked = Game.heroicUnlocked(db, dungeonKey) }
  end
  return out
end

-- The ranked state of a score-ranked dungeon (Revision 9) for its card and the Next line, or nil when the
-- dungeon is not ranked: { best, bestRank, nextRank (the rank above bestRank, nil at S or before a win) }.
function Game.rankedInfo(db, dungeonKey)
  local d = ns.Dungeons[dungeonKey]
  if not (d and d.ranked and type(d.ranked.ranks) == "table") then return nil end
  local rec = type(db.profile.ranked) == "table" and db.profile.ranked[dungeonKey] or {}
  local idx = ns.Ranked.rankIndex(d, rec.bestRank)
  local info = { best = rec.best, bestRank = rec.bestRank, nextRank = nil }
  if idx and idx > 1 then info.nextRank = d.ranked.ranks[idx - 1] end
  return info
end

------------------------------------------------------------------------ Revision 3: supplies and goals

-- The shop and loadout picker: { key, name, icon, cost, desc, count, loadout = times in the loadout }
-- in ns.SupplyOrder.
function Game.supplies(db)
  local p = db.profile
  local bag = type(p.bag) == "table" and p.bag or {}
  local inLoadout = {}
  for _, k in ipairs(type(p.loadout) == "table" and p.loadout or {}) do inLoadout[k] = (inLoadout[k] or 0) + 1 end
  local out = {}
  for _, key in ipairs(ns.SupplyOrder or {}) do
    local s = ns.Supplies[key]
    if s then
      out[#out + 1] = { key = key, name = s.name, icon = s.icon, cost = s.cost, desc = s.desc,
        count = tonumber(bag[key]) or 0, loadout = inLoadout[key] or 0 }
    end
  end
  return out
end

-- Buys n (default 1) of a supply into the bag. Returns true or false, reason
-- ("unknown" | "badCount" | "gold" | "full").
function Game.buySupply(db, key, n)
  local p = db.profile
  local s = type(key) == "string" and ns.Supplies and ns.Supplies[key] or nil
  if not s then return false, "unknown" end
  n = n == nil and 1 or n
  if type(n) ~= "number" or n < 1 or n ~= math.floor(n) then return false, "badCount" end
  if type(p.bag) ~= "table" then p.bag = {} end
  local have = tonumber(p.bag[key]) or 0
  if have + n > ns.Profile.BAG_MAX then return false, "full" end
  local cost = s.cost * n
  if p.gold < cost then return false, "gold" end
  p.gold = p.gold - cost
  p.bag[key] = have + n
  p.lastSpend = p.nextRunId
  return true
end

-- Sets the supplies brought on the next run: {} (none), {k1} or {k1, k2} (a key may repeat). Every key
-- must be in the bag as many times as it is listed. Returns true or false, reason
-- ("badLoadout" | "tooMany" | "unknown" | "notOwned").
function Game.setLoadout(db, list)
  local p = db.profile
  if type(list) ~= "table" then return false, "badLoadout" end
  local cap = ns.Profile.loadoutMax(p)
  local keys, need = {}, {}
  for i = 1, cap + 1 do
    local k = list[i]
    if k ~= nil then
      if #keys >= cap then return false, "tooMany" end
      if type(k) ~= "string" or not ns.Supplies[k] then return false, "unknown" end
      keys[#keys + 1] = k
      need[k] = (need[k] or 0) + 1
    end
  end
  for k in pairs(list) do
    if type(k) ~= "number" or k < 1 or k > cap + 1 or k ~= math.floor(k) then
      return false, "badLoadout"
    end
  end
  -- Only newly added entries must be in the bag: a kept entry whose stock ran out stays as a preference
  -- (run start takes only what the bag holds), so the player can always edit the other slot.
  local bag = type(p.bag) == "table" and p.bag or {}
  local kept = {}
  for _, k in ipairs(type(p.loadout) == "table" and p.loadout or {}) do kept[k] = (kept[k] or 0) + 1 end
  for k, n in pairs(need) do
    if n > math.max(tonumber(bag[k]) or 0, kept[k] or 0) then return false, "notOwned" end
  end
  p.loadout = keys
  return true
end

-- The active team's leader and its evolution: { uid, key, evolved, evolvesTo, ready, reason } or nil when
-- slot 1 is empty. evolved = it is an evolved form; ready/reason come from Progression.canEvolve.
function Game.leaderEvolution(db)
  local p = db.profile
  local team = p.teams and p.teams[p.activeTeam or 1]
  local uid = team and team[1]
  local e = uid and p.collection[uid]
  local c = e and ns.Creatures[e.key]
  if not c then return nil end
  local info = { uid = uid, key = e.key, evolved = c.evolvedFrom ~= nil, evolvesTo = c.evolvesTo }
  if c.evolvesTo then
    local ok, reason = ns.Progression.canEvolve(p, e)
    info.ready, info.reason = ok and true or false, reason
  end
  return info
end

-- The hard content a team is heading for, where an evolved leader matters (the sim's cliff, Revision 6):
-- the first `hard` dungeon (Shadowfang, Blackfathom, Gnomeregan) that is open and uncleared, else (every
-- dungeon open) the first open Heroic not yet won. Returns dungeonKey, heroic, or nil.
function Game.hardTarget(db)
  local p = db.profile
  for _, key in ipairs(ns.DungeonOrder) do
    local d, prog = ns.Dungeons[key], p.dungeons and p.dungeons[key]
    if d and d.hard and ns.Profile.isUnlocked(p, key) and (prog and prog.clears or 0) == 0 then
      return key, false
    end
  end
  for _, key in ipairs(ns.DungeonOrder) do
    if not ns.Profile.isUnlocked(p, key) then return nil end
  end
  for _, key in ipairs(ns.DungeonOrder) do
    local d = p.dungeons[key]
    if Game.heroicUnlocked(db, key) and (d and d.heroicClears or 0) == 0 then return key, true end
  end
  return nil
end

-- The one "Next:" line for Home: { kind, text, target, ..., source }. #81: the priority table lives in Core/Goals.lua
-- (Goals.ORDER); `now` is the UI's clock, for the daily. See docs/DESIGN.md "The Next line".
function Game.nextGoal(db, now)
  return ns.Goals.next(db, now)
end

-- #73: the Innkeeper's Ledger (Core/Ledger.lua). Stamps today's line and pays it; `now` is the UI's clock. Returns the
-- stamp event ({ type = "ledgerStamp", day, page, line, paid }) and the whole event list, or nil and a reason ("noStarter",
-- "noClock", "stamped").
function Game.stampLedger(db, now)
  if not ns.Ledger then return nil, "noCore" end
  local events, why = ns.Ledger.stamp(db, now)
  if not events then return nil, why end
  return events[1], events
end
