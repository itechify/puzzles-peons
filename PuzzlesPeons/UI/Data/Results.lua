local ADDON, ns = ...
-- ns.UI.Data: starters and the results screen's view of db.lastResult.
local min = math.min
local max = math.max
local D = ns.UI.Data

------------------------------------------------------------------------ starters

-- { { key, name, blurb, leader, members = { creature keys } }, ... } in display order.
function D.starters()
  local S, out = ns.Starters, {}
  if type(S) ~= "table" then return out end
  local order = S.order
  if type(order) ~= "table" then
    order = {}
    for key, v in pairs(S) do
      if type(v) == "table" and v.members then order[#order + 1] = key end
    end
    table.sort(order)
  end
  for _, key in ipairs(order) do
    local s = S[key]
    if type(s) == "table" and type(s.members) == "table" then
      out[#out + 1] = {
        key = key, name = s.name or key, blurb = s.blurb or "",
        leader = s.leader or s.members[1], members = s.members,
      }
    end
  end
  return out
end

------------------------------------------------------------------------ results

-- db.lastResult, normalized for the results screen. This is the only code that knows the core's
-- reward shape (Core/Game.lua finishRun):
--   { result, runId, dungeon, floor, floors, turns, hp, maxHp, xp, gold, firstClear,
--     levelUps = { {uid, key, from, level} }, recruits = { {uid, key, duplicate, skill, gold, cdFrom, cdTo} },
--     items = { itemKey }, unlocked = dungeonKey | nil, lostDrops = { creatureKey } | nil, corrupt,
--     recap = { bestCombo, totalDamage, bestHit, lowestHp, mvp = { slot, key, uid, damage },
--               lastHit = { enemy = name, text, amount, floor, boss } },
--     contract = { key, progress, need, gained, completed, recruit = <recruit entry> } | nil,
--     camp = { xp, count, levelUps = { {uid, key, from, level} } }, medals = { {id, name, gold, dungeon} } }
-- Returns nil when there is no result. The XP "before" state is rebuilt from the "after" state, because
-- the core stores only the amount and the level-ups. Every recap field is optional: a result saved by an
-- older build has no recap, and an abandoned or unresumable run may have an empty one.
-- An enemy's short name ("Velratha"), or its name, or nil.
local function enemyShort(key)
  local e = type(key) == "string" and ns.Enemies and ns.Enemies[key] or nil
  return e and (e.short or e.name) or nil
end

-- #103: the endgame mechanic of the floor a defeat fell on, read from the stage's floor spec so a lead-up stage with the
-- same floor gets the same tip. nil for a floor without one (a tournament's floors are pools, with none).
--   { kind = "blood", boss, cap }           the Avatar of Hakkar's blood (cap: the marks before he strikes; Heroic's)
--   { kind = "moira", boss, waiting, turns } Moira joins Thaurissan after `turns` moves (Heroic's)
--   { kind = "statues", boss, order }       the statue circle: attributes to match in order, then the boss arrives
--   { kind = "ring" }                       the Ring of Law's drawn challenger
--   { kind = "mallet", boss, add }          Gahz'rilla rises when Velratha falls
--   { kind = "stairs", waves, every, crew } the Sandfury waves on Bly's stairs (crew: an ally fights beside the team)
--   { kind = "waters", heroic, freer, before } Maraudon's poisoned water. freer: the enemy whose fall clears it (Celebras),
--                                           nil when this stage has none; before: the team fell on or before his floor
--   { kind = "scorched", heal }             a hard dungeon's Heroic with fewer Heal orbs (heal: their rate), Zul'Farrak's
function D.defeatMechanic(r, stageDef)
  if type(r) ~= "table" then return nil end
  local floors = stageDef and type(stageDef.floors) == "table" and stageDef.floors or nil
  local at = math.floor(tonumber(r.floor) or 0)
  local spec = floors and floors[at]
  if type(spec) ~= "table" then return nil end
  local heroic = r.heroic == true
  if type(spec.blood) == "table" then
    return { kind = "blood", boss = enemyShort(spec.boss), cap = tonumber(heroic and spec.blood.heroicCap or spec.blood.cap) or 3 }
  end
  if type(spec.moira) == "table" then
    return { kind = "moira", boss = enemyShort(spec.boss), waiting = enemyShort(spec.waiting and spec.waiting[1]),
      turns = tonumber(heroic and spec.moira.heroicTurns or spec.moira.turns) or 5 }
  end
  if type(spec.statues) == "table" then
    local order = {}
    for i, attr in ipairs(spec.statues) do order[i] = D.attrName(attr) end
    return { kind = "statues", boss = enemyShort(spec.boss), order = order }
  end
  if spec.bossPool then return { kind = "ring" } end
  if spec.summon == "mallet" then return { kind = "mallet", boss = enemyShort(spec.boss), add = enemyShort(spec.adds and spec.adds[1]) } end
  if type(spec.waves) == "table" then
    return { kind = "stairs", waves = #spec.waves, every = tonumber(spec.every) or 2, crew = spec.ally ~= nil }
  end
  local def = D.dungeon(r.dungeon)
  if def and type(def.waters) == "table" then
    local freer, freerAt
    for i, f in ipairs(floors) do
      local e = type(f) == "table" and f.boss and ns.Enemies[f.boss] or nil
      if e and e.redeems then freer, freerAt = enemyShort(f.boss), i end
    end
    -- On a normal run the water runs clean once he is free: a floor past his fell to something else.
    if heroic or not freerAt or at <= freerAt then
      return { kind = "waters", heroic = heroic, freer = freer, before = freerAt ~= nil and at <= freerAt }
    end
  end
  -- Westfall's Heroic has the same rule; the endgame tip is for the hard dungeons (its own defeats keep the level note).
  local h = heroic and def and def.hard and def.heroic
  if type(h) == "table" and type(h.modifier) == "table" and h.modifier.key == "scorched" then
    return { kind = "scorched", heal = tonumber(h.modifier.heal) or 0.75 }
  end
  return nil
end

function D.result()
  local db = ns.db
  local r = db and db.lastResult
  if type(r) ~= "table" then return nil end
  local outcome = r.result
  if outcome ~= "victory" and outcome ~= "defeat" and outcome ~= "abandoned" then outcome = "defeat" end
  local floors = tonumber(r.floors) or 0
  local floor = tonumber(r.floor) or 0
  local out = {
    outcome = outcome,
    dungeon = r.dungeon,
    dungeonName = D.dungeonName(r.dungeon),
    floors = floors,
    floor = max(1, min(floors > 0 and floors or 1, floor)),
    floorsCleared = outcome == "victory" and floors or max(0, min(floors, floor - 1)),
    turns = tonumber(r.turns) or 0,
    hp = tonumber(r.hp), maxHp = tonumber(r.maxHp),
    gold = tonumber(r.gold) or 0,
    xp = tonumber(r.xp) or 0,
    adventurerRank = D.adventurerRankResult(r),
    dailyXpMult = tonumber(r.dailyXpMult),   -- #67: the Darkmoon Faire's creature XP multiplier
    firstClear = r.firstClear and true or false,
    continues = math.max(0, math.floor(tonumber(r.continues) or 0)),   -- continues bought during the run
    corrupt = r.corrupt and true or false,
    members = {}, recruits = {}, items = {}, lost = {},
    unlocked = r.unlocked, unlockedName = r.unlocked and D.dungeonName(r.unlocked) or nil,
    unlockedAlso = r.unlockedAlso, unlockedAlsoName = r.unlockedAlso and D.dungeonName(r.unlockedAlso) or nil,
  }
  -- #64: the stage the run played (nil = the dungeon's main stage) and the stage its first clear opened.
  out.stage, out.stageName = D.stageOf(r.dungeon, r.stage)
  out.unlockedStage, out.unlockedStageName = D.stageOf(r.dungeon, r.unlockedStage)
  -- The result's title ("Elwynn Forest: Northshire Valley"), the place a level tip names and the level it recommends.
  out.title = D.placeName(r.dungeon, r.stage)
  out.placeName = out.stageName or (D.zoneFinalName and D.zoneFinalName(r.dungeon)) or out.dungeonName
  -- #73: a holiday event's gift ("Gaily Wrapped Present: 200 gold"), for its news line.
  if r.eventGift and D.eventGiftNews then out.eventGift = D.eventGiftNews(r.eventGift, r.dungeon) end
  -- #70: the zones this first clear opened ("New zones: Loch Modan, Silverpine Forest").
  if type(r.unlockedZones) == "table" and #r.unlockedZones > 0 then
    local names = {}
    for _, k in ipairs(r.unlockedZones) do names[#names + 1] = D.dungeonName(k) end
    out.unlockedZones, out.unlockedZonesText = r.unlockedZones, table.concat(names, ", ")
  end
  local stageDef = ns.Stages and ns.Stages.get and ns.Stages.get(r.dungeon, r.stage) or nil
  local def = D.dungeon(r.dungeon)
  out.recommended = tonumber(stageDef and stageDef.recommended) or tonumber(def and def.recommended) or 1
  -- Revision 4: a Heroic run. heroic = { modifier = { key, name, text }, rewardMult, contractGain }; nil for
  -- a normal run, and for a Heroic result this build's content no longer has a Heroic version for.
  if r.heroic == true then
    local h = D.heroic(r.dungeon)
    if h then
      out.heroic = { modifier = h.modifier, rewardMult = h.rewardMult, contractGain = h.contractGain, summary = h.summary }
    end
  end

  -- Recap: why the run went the way it did.
  local rc = type(r.recap) == "table" and r.recap or {}
  local recap = {
    bestCombo = tonumber(rc.bestCombo), totalDamage = tonumber(rc.totalDamage),
    bestHit = tonumber(rc.bestHit), lowestHp = tonumber(rc.lowestHp),
  }
  local mvp = type(rc.mvp) == "table" and rc.mvp or nil
  if mvp and (tonumber(mvp.damage) or 0) > 0 then
    -- By uid first: the slot is a run slot, which says nothing once the run is gone.
    local entry = D.entry(mvp.uid)
    local key = entry and entry.key or mvp.key
    if key and D.def(key) then
      local damage = tonumber(mvp.damage)
      recap.mvp = { key = key, name = D.name(key), damage = damage, level = entry and entry.level or nil,
        share = (recap.totalDamage and recap.totalDamage > 0) and min(1, damage / recap.totalDamage) or nil }
    end
  end
  -- The last enemy hit that landed. It is what finished the team only when the outcome is a defeat.
  local hit = type(rc.lastHit) == "table" and rc.lastHit or nil
  if hit and (hit.text or hit.enemy) then
    recap.lastHit = {
      enemy = hit.enemy and tostring(hit.enemy) or nil, text = hit.text and tostring(hit.text) or nil,
      amount = tonumber(hit.amount) or 0, floor = tonumber(hit.floor), boss = hit.boss and true or false,
      -- Optional (not in the core's recap yet): the action key and its hit count.
      key = type(hit.key) == "string" and hit.key or nil, hits = tonumber(hit.hits),
      -- Optional: the team's HP just before the hit (the core does not record it yet).
      hpBefore = tonumber(hit.hpBefore),
    }
  end
  -- Revision 3: why the team fell ("comboShield" | "absorb" | "bigHit" | "poison" | "attrition"; defeats
  -- only) and the core's detail for it: { enemy, key, turns, combos, attr, text, amount, pct, ticks }.
  if outcome == "defeat" and type(rc.cause) == "string" then
    recap.cause = rc.cause
    local ci = type(rc.causeInfo) == "table" and rc.causeInfo or {}
    recap.causeInfo = {
      enemy = type(ci.enemy) == "string" and ci.enemy or nil, key = type(ci.key) == "string" and ci.key or nil,
      turns = tonumber(ci.turns), combos = tonumber(ci.combos),
      attr = type(ci.attr) == "string" and ci.attr or nil, text = type(ci.text) == "string" and ci.text or nil,
      amount = tonumber(ci.amount), pct = tonumber(ci.pct), ticks = tonumber(ci.ticks),
    }
  end
  out.recap = recap
  -- #103: the endgame mechanic of the floor the team fell on, for the defeat tip (UI/Screens/Results/Recap.lua).
  if outcome == "defeat" then out.mechanic = D.defeatMechanic(r, stageDef) end

  -- Revision 3: the supplies the run brought: { used = { {key, name, icon} }, returned = { ... } }.
  out.supplies = { used = {}, returned = {} }
  local sup = type(r.supplies) == "table" and r.supplies or {}
  for _, which in ipairs({ "used", "returned" }) do
    for _, key in ipairs(type(sup[which]) == "table" and sup[which] or {}) do
      local s = D.supply(key)
      if s then out.supplies[which][#out.supplies[which] + 1] = s end
    end
  end

  local leveled = {}
  for _, lu in ipairs(type(r.levelUps) == "table" and r.levelUps or {}) do
    if type(lu) == "table" and lu.uid then leveled[lu.uid] = lu end
  end

  -- XP went to the run's team, which is still the active team (it cannot be edited during a run or
  -- while a result is waiting): its own five slots (#62). A borrowed helper (slot 6) earned nothing and is named in
  -- the title instead.
  out.helper = (type(r.helper) == "table" and type(r.helper.from) == "string")
    and { from = r.helper.from, key = r.helper.key, name = D.name(r.helper.key), level = tonumber(r.helper.level) } or nil
  local team = D.team()
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    if entry then
      local level = entry.level or 1
      local cap = D.entryCap(entry)
      local lu = leveled[entry.uid]
      local fromLevel = lu and tonumber(lu.from) or level
      if fromLevel > level then fromLevel = level end
      -- XP held before the run = XP held now + XP of the levels gained - XP earned.
      local spent = 0
      for l = fromLevel, level - 1 do spent = spent + (D.xpToNext(l) or 0) end
      local needBefore = D.xpToNext(fromLevel)
      local xpBefore = (entry.xp or 0) + spent - out.xp
      if xpBefore < 0 then xpBefore = 0 end
      if needBefore and xpBefore > needBefore then xpBefore = needBefore end
      local needAfter = level < cap and D.xpToNext(level) or nil
      out.members[#out.members + 1] = {
        uid = entry.uid, key = entry.key, name = D.name(entry.key), plus = entry.plus, limitBreak = entry.limitBreak,
        latents = entry.latents, awoken = entry.awoken,
        fromLevel = fromLevel, level = level, atCap = level >= cap,
        fromFrac = (fromLevel < cap and needBefore and needBefore > 0) and (xpBefore / needBefore) or 1,
        frac = (needAfter and needAfter > 0) and ((entry.xp or 0) / needAfter) or 1,
        gained = (fromLevel < cap) and out.xp or 0,
        xp = entry.xp or 0, need = needAfter,   -- where it stands in its level now (need nil at the cap)
      }
    end
  end

  local function recruitItem(rec)
    local entry = D.entry(rec.uid)
    local Describe = ns.Describe
    local item = {
      key = rec.key, uid = rec.uid, name = D.name(rec.key),
      duplicate = rec.duplicate and true or false,
      skill = rec.skill or 0, gold = rec.gold, cdFrom = rec.cdFrom, cdTo = rec.cdTo,
      level = entry and entry.level or 1, awoken = entry and entry.awoken,
      awokenFrom = rec.awokenFrom, awokenTo = rec.awokenTo, awakening = rec.awakening,
    }
    -- #54: the awakening a duplicate unlocked, in the core's words ("Unlocked Enhanced Fire Orbs (2/3)").
    item.awakenText = Describe and Describe.recruitAwaken and
      Describe.recruitAwaken(rec, entry and ns.Awoken and ns.Awoken.max(entry.key) or nil) or nil
    -- The core's wording: "New recruit", "Skill Lv 2: cd 5->3", "Max skill: +100 gold".
    item.text = Describe and Describe.recruit and Describe.recruit(item) or
      (item.duplicate and "Duplicate" or "New recruit")
    return item
  end

  -- Revision 2, all optional (a result saved by an older build has none of it).
  -- Medals earned by this run: { id, name, gold, icon, desc }.
  out.medals = {}
  for _, m in ipairs(type(r.medals) == "table" and r.medals or {}) do
    if type(m) == "table" and m.id then
      local Describe = ns.Describe
      out.medals[#out.medals + 1] = {
        id = m.id, name = m.name or tostring(m.id), gold = tonumber(m.gold) or 0, icon = D.medalIcon(m.id),
        desc = Describe and Describe.medalDesc and Describe.medalDesc(m.dungeon or r.dungeon, m.id) or "",
      }
    end
  end

  -- Revision 3: the dungeon's medals still to earn, with what each needs and what this run did:
  -- { id, name, desc, need, got, icon, text }. After a win, the ones the run missed. After a defeat,
  -- every one but Cleared (which only says "win"), worded as goals for the next try. An abandoned run
  -- lists none.
  out.medalsMissed = {}
  if outcome == "victory" or outcome == "defeat" then
    local won = outcome == "victory"
    for _, m in ipairs(type(r.medalsMissed) == "table" and r.medalsMissed or {}) do
      local listed = type(m) == "table" and type(m.id) == "string"
      if listed and won then listed = not m.met end
      if listed and not won then listed = m.id ~= "cleared" end
      -- The Heroic medal is a goal of Heroic runs only.
      if listed and m.id == "heroic" then listed = out.heroic ~= nil end
      if listed then
        local Describe = ns.Describe
        local item = {
          id = m.id, name = type(m.name) == "string" and m.name or m.id,
          desc = type(m.desc) == "string" and m.desc or
            (Describe and Describe.medalDesc and Describe.medalDesc(r.dungeon, m.id) or ""),
          need = m.need, got = m.got, icon = D.medalIcon(m.id), earned = false, continued = m.continued and true or nil,
        }
        local def = D.dungeon(r.dungeon)
        local spec = def and type(def.medals) == "table" and def.medals[m.id] or nil
        if m.id == "heroic" then spec = def and type(def.heroic) == "table" and def.heroic.medal or nil end
        item.gold = type(spec) == "table" and tonumber(spec.gold) or 0
        item.text = D.medalMissedText(item, won)
        out.medalsMissed[#out.medalsMissed + 1] = item
      end
    end
  end

  -- Revision 9 (#38): a scored victory in a ranked dungeon. ranked = { rank, score, parts = { speed, combos, damage,
  -- hp }, best (a personal best or the first score), bestScore, gold (paid now), firstRank (this rank was new) }.
  local rk = type(r.ranked) == "table" and r.ranked or nil
  if rk and outcome == "victory" and type(rk.rank) == "string" then
    local parts = type(rk.parts) == "table" and rk.parts or {}
    out.ranked = {
      rank = rk.rank, score = tonumber(rk.score) or 0,
      parts = { speed = tonumber(parts.speed) or 0, combos = tonumber(parts.combos) or 0,
        damage = tonumber(parts.damage) or 0, hp = tonumber(parts.hp) or 0,
        continued = parts.continued == true or nil },   -- #52: a continued run scores 0 for HP left
      best = rk.best == true, bestScore = tonumber(rk.bestScore) or 0,
      gold = tonumber(rk.gold) or 0, firstRank = rk.firstRank == true,
    }
  end

  -- #93: a Ranking Tournament win fills the same score box (UI/Data/Tournament.lua), with its grade, prizes and board place.
  if D.tournamentResult and outcome == "victory" then
    out.ranked = D.tournamentResult(r) or out.ranked
    out.tournamentUnscored = D.tournamentUnscored(r)
  end

  -- Camp XP for the creatures that stayed behind: { xp, count, levelUps = { {key, name, from, level} } }.
  local camp = type(r.camp) == "table" and r.camp or nil
  if camp and (tonumber(camp.xp) or 0) > 0 and (tonumber(camp.count) or 0) > 0 then
    out.camp = { xp = tonumber(camp.xp), count = tonumber(camp.count), levelUps = {} }
    for _, lu in ipairs(type(camp.levelUps) == "table" and camp.levelUps or {}) do
      if type(lu) == "table" and lu.key and D.def(lu.key) then
        out.camp.levelUps[#out.camp.levelUps + 1] = { key = lu.key, name = D.name(lu.key),
          from = tonumber(lu.from) or 1, level = tonumber(lu.level) or 1 }
      end
    end
  end

  -- The contract this run advanced: { key, name, short, need, from, progress, gained, completed, recruit }.
  -- The core reports where the progress stands and how much this run added (the victory and one per new
  -- medal); a result without `gained` gets the same sum worked out here.
  local contract = type(r.contract) == "table" and r.contract or nil
  local contractDef = contract and contract.key and D.def(contract.key)
  local contractRecruit = nil
  if contractDef then
    -- math.floor by name: `floor` is this function's local for the run's floor number.
    local need = max(1, math.floor(tonumber(contract.need) or 1))
    local progress = max(0, min(need, math.floor(tonumber(contract.progress) or 0)))
    local completed = contract.completed and true or false
    if completed then progress = need end
    -- What the victory itself is worth: 1, or the Heroic contractGain.
    local victoryGain = out.heroic and out.heroic.contractGain or 1
    local gained = tonumber(contract.gained) or (victoryGain + #out.medals)
    local from = max(0, min(progress, progress - gained))
    out.contract = { key = contract.key, name = D.name(contract.key),
      short = contractDef.short or D.shortName(contract.key), need = need, from = from,
      progress = progress, gained = progress - from, completed = completed, victoryGain = victoryGain }
    if completed and type(contract.recruit) == "table" then
      contractRecruit = contract.recruit
      local item = recruitItem({ key = contractRecruit.key or contract.key, uid = contractRecruit.uid,
        duplicate = contractRecruit.duplicate, skill = contractRecruit.skill, gold = contractRecruit.gold,
        cdFrom = contractRecruit.cdFrom, cdTo = contractRecruit.cdTo, awokenFrom = contractRecruit.awokenFrom,
        awokenTo = contractRecruit.awokenTo, awakening = contractRecruit.awakening })
      item.contract = true
      out.contract.recruit = item
      -- First in the row, so the six-tile limit can never cut it.
      out.recruits[#out.recruits + 1] = item
    end
  end

  for _, rec in ipairs(type(r.recruits) == "table" and r.recruits or {}) do
    -- The core keeps the contract's recruit out of `recruits`; should a core ever list it there too
    -- (the same table, or an entry it marks), it is still shown once.
    if type(rec) == "table" and rec.key and rec ~= contractRecruit and not (contractRecruit and rec.contract) then
      out.recruits[#out.recruits + 1] = recruitItem(rec)
    end
  end
  for _, key in ipairs(type(r.items) == "table" and r.items or {}) do
    local def = ns.Items and ns.Items[key]
    out.items[#out.items + 1] = { key = key, name = D.itemName(key), icon = D.itemIcon(key), use = D.itemUse(key),
      material = def and def.kind == "material" or false,
      latent = def and def.kind == "latent" or nil, idol = def and def.kind == "awakening" or nil,
      tome = def and def.kind == "tome" or nil }   -- #87: a Tome of Knowledge
  end
  -- Candles this run paid (#52; rewards.currency from the commit): { total, grants = { { source, amount, text,
  -- short } } } with the ledger's wording (text) and a few words for the results line (short). nil when it paid none.
  local cur = type(r.currency) == "table" and r.currency or nil
  if cur and outcome == "victory" and (tonumber(cur.total) or 0) > 0 then
    local grants = {}
    for _, g in ipairs(type(cur.grants) == "table" and cur.grants or {}) do
      if type(g) == "table" and (tonumber(g.amount) or 0) > 0 then
        grants[#grants + 1] = { source = g.source, amount = math.floor(tonumber(g.amount)),
          text = (ns.Describe and ns.Describe.currencySource) and ns.Describe.currencySource(g) or tostring(g.source),
          short = D.candleSourceShort(g) }
      end
    end
    if #grants > 0 then out.candles = { total = math.floor(tonumber(cur.total)), grants = grants } end
  end
  for _, key in ipairs(type(r.lostDrops) == "table" and r.lostDrops or {}) do
    out.lost[#out.lost + 1] = { key = key, name = D.name(key) }
  end
  return out
end
