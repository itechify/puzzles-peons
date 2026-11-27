local ADDON, ns = ...
-- The persistent profile: collection, teams, gold, items, dungeon progress. Pure.
-- Only Core/Game.lua calls the mutating helpers here (inside a commit).

local Profile = {}
ns.Profile = Profile

-- A team is five of the player's own creatures (slots 1 to 5, slot 1 the leader) plus a helper on the right (#62).
-- Saved teams hold only the five own slots. The helper is never one of the player's creatures: it is borrowed for one
-- run (a friend's, a guildmate's or a wandering adventurer's record, Game.startRun opts.helper), so it has no place
-- in profile.teams. Its leader skill applies alongside the slot-1 leader's.
Profile.TEAM_SIZE = 5     -- own slots in a saved team
Profile.HELPER_SLOT = 6   -- the borrowed helper's place at the right end of a team row
Profile.ROW_SIZE = 6      -- the most members a run can have: five own creatures and the helper
Profile.MAX_TEAMS = 5     -- starting number of saved teams

function Profile.teamCount(p)
  return Profile.MAX_TEAMS + ns.Rank.slotBonus(p, "teams")
end

function Profile.new()
  return {
    starter = nil,
    gold = 0, nextUid = 1, nextRunId = 1,
    collection = {},
    teams = { {}, {}, {}, {}, {} }, activeTeam = 1,   -- MAX_TEAMS teams; activeTeam is the one runs use
    items = {},
    -- [dungeonKey] = { unlocked, clears, best, heroicClears, heroicBest, stages } (heroic*: Revision 4, set by the
    -- first Heroic win; read them as `tonumber(prog.heroicClears) or 0`. stages: #64, { [stageKey] = { clears,
    -- best } } for the lead-up stages, nil until one is won; see Core/Stages.lua)
    dungeons = { elwynn = { unlocked = true, clears = 0 } },
    claimed = {},
    tutorial = { drag = false, active = false, target = false, helperHint = false }, -- helperHint: UI-owned (Revision 2)
    pity = {},   -- [creatureKey] = recruit drop misses since its last drop (see Combat.PITY_STEP)
    contract = nil, -- nil | { key = creatureKey, progress = n, need = 3|5 } (Revision 2)
    medals = {},    -- [dungeonKey] = { cleared = true, swift = true, restricted = true } (Revision 2)
    bag = {},       -- [supplyKey] = count (Revision 3)
    loadout = {},   -- up to LOADOUT_MAX supply keys brought on the next run (a preference, Revision 3)
    lastSpend = nil, -- profile.nextRunId when gold was last spent (Game.nextGoal)
    seen = {},      -- [creatureKey] = true once the creature was met as an enemy, shown as a drop or recruited
                    -- (the Creature Book, #36). Optional: nil on an older save, filled by Profile.repair.
    draws = nil,     -- recruit draws: { rng, pity, count } (Core/Draws.lua); nil until the first draw
    economy = nil,   -- Candles: balance, meter, weekly caps, keys and ledger (Core/Economy.lua); nil until the first grant
    adventurers = nil, -- wandering adventurers (#62, Core/Adventurers.lua): { seed, day }; nil until the UI first stamps a day
  }
end

-- Marks a creature as seen in the book, with every form it evolves into (a tooltip names the next form,
-- so the book may too). Keys this build does not know are ignored. Returns true when something was new.
function Profile.markSeen(p, key)
  if type(p.seen) ~= "table" then p.seen = {} end
  local new = false
  local guard = 0
  while type(key) == "string" and ns.Creatures and ns.Creatures[key] and guard < 8 do
    if not p.seen[key] then p.seen[key] = true; new = true end
    for _, branch in ipairs(ns.Creatures[key].evolutionChoices or {}) do
      if ns.Creatures[branch] and not p.seen[branch] then p.seen[branch] = true; new = true end
    end
    key = ns.Creatures[key].evolvesTo
    guard = guard + 1
  end
  return new
end

-- Marks every creature a floor's enemies show: the recruit each one can drop, and the enemy itself
-- when it shares a creature's key (Lady Sarevess and the Crowd Pummeler stand on their own floors).
function Profile.markEnemiesSeen(p, enemies)
  if type(enemies) ~= "table" then return end
  local changed
  for _, e in ipairs(enemies) do
    if type(e) == "table" then
      changed = Profile.markSeen(p, e.recruit) or changed
      changed = Profile.markSeen(p, e.key) or changed
    end
  end
  return changed
end

-- Cleans the seen table (string keys, `true` values; unknown keys from a newer build are kept) and keeps
-- every owned creature seen. On a save from before the book (no table at all) the field is rebuilt: every
-- owned creature and every creature that can appear in a dungeon the profile has cleared counts as seen.
function Profile.repairSeen(p)
  local fresh = type(p.seen) ~= "table"
  if fresh then p.seen = {} end
  for k, v in pairs(p.seen) do
    if type(k) ~= "string" or v ~= true then p.seen[k] = nil end
  end
  for _, e in pairs(p.collection) do
    if type(e) == "table" then Profile.markSeen(p, e.key) end
  end
  if fresh and ns.Dungeons and ns.Enemies then
    for key, d in pairs(ns.Dungeons) do
      local prog = type(p.dungeons) == "table" and p.dungeons[key]
      if type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1 then
        for _, spec in ipairs(d.floors or {}) do
          local keys = {}
          if spec.boss then keys[#keys + 1] = spec.boss end
          if spec.elite then keys[#keys + 1] = spec.elite end
          for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
          for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
          for _, k in ipairs(spec.waiting or {}) do keys[#keys + 1] = k end -- #85
          for _, k in ipairs(keys) do
            local en = ns.Enemies[k]
            if en then Profile.markSeen(p, en.recruit) end
            Profile.markSeen(p, k)
          end
        end
      end
    end
  end
  return p.seen
end

Profile.LOADOUT_MAX = 2  -- starting supply loadout size

function Profile.loadoutMax(p)
  return Profile.LOADOUT_MAX + ns.Rank.slotBonus(p, "supplies")
end
Profile.BAG_MAX = 99     -- of each supply in the bag

-- Cleans the bag: string keys, positive integer counts (capped at BAG_MAX). Unknown keys (a newer
-- build's supply) are kept.
function Profile.repairBag(bag)
  if type(bag) ~= "table" then return {} end
  for k, v in pairs(bag) do
    local n = tonumber(v)
    if type(k) ~= "string" or not n or n < 1 then
      bag[k] = nil
    else
      bag[k] = math.min(Profile.BAG_MAX, math.floor(n))
    end
  end
  return bag
end

-- Cleans the loadout up to the profile's capacity (holes and non-strings dropped).
function Profile.repairLoadout(list, p)
  local out = {}
  if type(list) ~= "table" then return out end
  local cap = Profile.loadoutMax(p)
  for i = 1, cap + 4 do
    local k = list[i]
    if type(k) == "string" and #out < cap then out[#out + 1] = k end
  end
  return out
end

-- Cleans a contract: nil unless it is a table with a string key. A key this build does not know
-- (a newer build's creature) is kept; game code skips it. Returns the contract or nil.
function Profile.repairContract(c)
  if type(c) ~= "table" or type(c.key) ~= "string" then return nil end
  c.progress = math.max(0, math.floor(tonumber(c.progress) or 0))
  local need = math.floor(tonumber(c.need) or 0)
  if need < 1 then need = ns.Progression.contractNeed(c.key) end
  c.need = need
  return c
end

-- Cleans the medals table: string dungeon keys, tables of `id = true`. Unknown ids are kept.
function Profile.repairMedals(m)
  if type(m) ~= "table" then return {} end
  for k, v in pairs(m) do
    if type(k) ~= "string" or type(v) ~= "table" then
      m[k] = nil
    else
      for id, flag in pairs(v) do
        if flag ~= true then v[id] = nil end
      end
    end
  end
  return m
end

-- A clean copy of the pity table (string keys, non-negative integer values only).
function Profile.pityCopy(p)
  local out = {}
  if type(p) == "table" and type(p.pity) == "table" then
    for k, v in pairs(p.pity) do
      local n = tonumber(v)
      if type(k) == "string" and n and n > 0 then out[k] = math.floor(n) end
    end
  end
  return out
end

-- A saved-team index, using the starting count when no profile is supplied.
function Profile.validTeam(teamIdx, p)
  return type(teamIdx) == "number" and teamIdx >= 1 and teamIdx <= Profile.teamCount(p) and teamIdx == math.floor(teamIdx)
end

-- A team with no creature of the collection in any slot is empty: a free place for a new team.
function Profile.teamEmpty(p, teamIdx)
  local team = type(p.teams) == "table" and p.teams[teamIdx] or nil
  if type(team) ~= "table" then return true end
  for slot = 1, Profile.TEAM_SIZE do
    local uid = team[slot]
    if uid ~= nil and p.collection[uid] then return false end
  end
  return true
end

-- Fills missing or wrongly typed fields with defaults; keeps everything else. Returns profile.
function Profile.repair(p)
  if type(p) ~= "table" then p = Profile.new() end
  local d = Profile.new()
  if type(p.gold) ~= "number" or p.gold < 0 then p.gold = math.max(0, tonumber(p.gold) or 0) end
  p.gold = math.floor(p.gold)
  if type(p.collection) ~= "table" then p.collection = {} end
  -- Drop malformed collection entries; recompute nextUid from what is there. Entries with a creature
  -- key this build does not know (a newer build's creature) are kept untouched: game code skips them.
  local maxUid = 0
  for uid, e in pairs(p.collection) do
    if type(uid) ~= "number" or type(e) ~= "table" or type(e.key) ~= "string" then
      p.collection[uid] = nil
    else
      e.uid = uid
      if ns.Creatures[e.key] then ns.Progression.repairUpgrades(e) end
      e.level = math.max(1, math.floor(tonumber(e.level) or 1))
      e.xp = math.max(0, math.floor(tonumber(e.xp) or 0))
      e.skill = math.max(0, math.min(ns.Progression.SKILL_MAX, math.floor(tonumber(e.skill) or 0)))
      e.acquired = e.acquired or 0
      -- Awakening unlocks (#54): optional count, nil = every awakening unlocked (Core/Awoken.lua).
      if ns.Awoken then ns.Awoken.repair(e) end
      if uid > maxUid then maxUid = uid end
    end
  end
  if type(p.nextUid) ~= "number" or p.nextUid <= maxUid then p.nextUid = maxUid + 1 end
  if type(p.nextRunId) ~= "number" or p.nextRunId < 1 then p.nextRunId = 1 end
  if type(p.teams) ~= "table" then p.teams = {} end
  for t, team in pairs(p.teams) do
    if type(team) ~= "table" then
      p.teams[t] = {}
    else
      local seen = {}
      for slot = 1, Profile.TEAM_SIZE do
        local uid = team[slot]
        if uid ~= nil and (not p.collection[uid] or seen[uid]) then team[slot] = nil end
        if team[slot] then seen[team[slot]] = true end
      end
    end
  end
  if type(p.items) ~= "table" then p.items = {} end
  for key, item in pairs(ns.Items or {}) do
    if item.kind == "material" and p.items[key] ~= nil then
      local n = tonumber(p.items[key])
      p.items[key] = n and n == n and n < math.huge and math.min(9999, math.max(0, math.floor(n))) or 0
    end
  end
  if type(p.dungeons) ~= "table" then p.dungeons = {} end
  for key, prog in pairs(p.dungeons) do
    if type(prog) ~= "table" then p.dungeons[key] = nil
    else
      prog.clears = math.max(0, math.floor(tonumber(prog.clears) or 0))
      if prog.heroicClears ~= nil then
        prog.heroicClears = math.max(0, math.floor(tonumber(prog.heroicClears) or 0))
      end
      if prog.heroicBest ~= nil then
        local n = tonumber(prog.heroicBest)
        prog.heroicBest = n and math.floor(n) or nil
      end
      -- Stages (#64): optional { [stageKey] = { clears, best } } for the lead-up stages (Core/Stages.lua).
      if ns.Stages then ns.Stages.repair(prog) end
    end
  end
  if not p.dungeons.elwynn then p.dungeons.elwynn = d.dungeons.elwynn end
  p.dungeons.elwynn.unlocked = true
  -- #77: existing saves past Razorfen Kraul keep their access to Gnomeregan and can play the new stages.
  -- Only open the card. The first real clears still pay all of their rewards.
  local stockade, gnomeregan = p.dungeons.stockade, p.dungeons.gnomeregan
  if ns.Dungeons.razorfen_kraul and ((stockade and stockade.clears > 0) or (gnomeregan and gnomeregan.unlocked == true)) then
    local kraul = p.dungeons.razorfen_kraul or { clears = 0 }
    kraul.unlocked = true
    p.dungeons.razorfen_kraul = kraul
  end
  -- #85: a save that cleared Gnomeregan before the Scarlet Monastery existed finds the Graveyard open at its first stage.
  -- Only the card opens: every first clear, Candle, medal and trophy is still to win.
  if ns.Dungeons.scarlet_graveyard and gnomeregan and (tonumber(gnomeregan.clears) or 0) > 0 then
    local graveyard = p.dungeons.scarlet_graveyard or { clears = 0 }
    graveyard.unlocked = true
    p.dungeons.scarlet_graveyard = graveyard
  end
  -- #86: a veteran who already cleared the predecessor can enter at stage one. It reads the chain link, so the Downs open
  -- after the Scarlet Cathedral and Uldaman after the Downs (wave 9). Rewards still require a win.
  for _, key in ipairs(ns.DungeonOrder) do
    local nextKey = ns.Dungeons[key].unlock
    local previous = p.dungeons[key]
    -- #91: and Zul'Farrak after Uldaman, Maraudon after Zul'Farrak; #92: the Sunken Temple after Maraudon and
    -- Blackrock Depths after the Temple (wave 10 merge). No save version and no first-clear grants.
    local late = nextKey == "razorfen_downs" or nextKey == "uldaman" or nextKey == "zul_farrak" or nextKey == "maraudon"
      or nextKey == "sunken_temple" or nextKey == "blackrock_depths"
    if previous and (tonumber(previous.clears) or 0) > 0 and late then
      local progress = p.dungeons[nextKey] or { clears = 0 }
      progress.unlocked = true
      p.dungeons[nextKey] = progress
    end
  end
  -- A dungeon with `openedBy` (Revision 9) opens once that dungeon has a clear: a save that cleared it before
  -- the dungeon existed finds it open. Nothing else is granted.
  for key, def in pairs(ns.Dungeons or {}) do
    local by = type(def) == "table" and def.openedBy and p.dungeons[def.openedBy]
    if type(by) == "table" and (tonumber(by.clears) or 0) >= 1 then
      local prog = p.dungeons[key]
      if type(prog) ~= "table" then prog = { clears = 0 }; p.dungeons[key] = prog end
      prog.unlocked = true
    end
  end
  -- Score-ranked dungeons (Revision 9): the personal bests and the claimed ranks. Optional, so an old save has none.
  p.ranked = ns.Ranked.repair(p.ranked)
  if type(p.claimed) ~= "table" then p.claimed = {} end
  p.pity = Profile.pityCopy(p)
  p.contract = Profile.repairContract(p.contract)
  p.medals = Profile.repairMedals(p.medals)
  p.bag = Profile.repairBag(p.bag)
  -- Candles (Core/Economy.lua): optional, nil until the first one is earned.
  if p.economy ~= nil and ns.Economy then p.economy = ns.Economy.repair(p.economy) end
  -- #73: the Innkeeper's Ledger and the holiday events' yearly wins: optional, nil until the first stamp or event win.
  if p.ledger ~= nil and ns.Ledger then p.ledger = ns.Ledger.repair(p.ledger) end
  if p.events ~= nil and ns.Events then p.events = ns.Events.repair(p.events) end
  if p.tournament ~= nil and ns.Tournament then p.tournament = ns.Tournament.repair(p.tournament) end -- #93
  ns.Rank.repair(p)
  for t = 1, Profile.teamCount(p) do
    if type(p.teams[t]) ~= "table" then p.teams[t] = {} end
  end
  if not Profile.validTeam(p.activeTeam, p) then p.activeTeam = 1 end
  p.loadout = Profile.repairLoadout(p.loadout, p)
  -- Recruit draws (Core/Draws.lua): optional, nil until the first draw.
  if p.draws ~= nil and ns.Draws then p.draws = ns.Draws.repair(p.draws) end
  -- Wandering adventurers (#62): optional seed and day stamp.
  if p.adventurers ~= nil and ns.Adventurers then p.adventurers = ns.Adventurers.repair(p.adventurers) end
  if p.lastSpend ~= nil then
    local n = tonumber(p.lastSpend)
    p.lastSpend = n and math.floor(n) or nil
  end
  if type(p.tutorial) ~= "table" then p.tutorial = d.tutorial end
  for k, v in pairs(d.tutorial) do if type(p.tutorial[k]) ~= "boolean" then p.tutorial[k] = v end end
  ns.TeamConfig.repair(p)
  Profile.repairSeen(p)
  -- The creature shared as a guild helper (#39): optional; dropped when it is no longer owned (the
  -- leader is shared then, see Helpers.own).
  if p.sharedHelper ~= nil and not p.collection[p.sharedHelper] then p.sharedHelper = nil end
  -- #74: older profiles have no Commendation balance.
  if (p.commendations ~= nil or p.qmBought ~= nil) and ns.Commendations then ns.Commendations.repair(p) end
  -- #87: tome stacks, the Faire's day and the Scribe's week (all optional).
  if ns.Tomes then ns.Tomes.repair(p) end
  -- #107: the replay rotation's day record (optional).
  if p.replayDay ~= nil and ns.Goals then p.replayDay = ns.Goals.repairDay(p.replayDay) end
  -- An unknown starter key is kept (it still means "a starter was chosen").
  if p.starter ~= nil and type(p.starter) ~= "string" then p.starter = "unknown" end
  return p
end

function Profile.addCreature(p, key, runId)
  local uid = p.nextUid
  p.nextUid = uid + 1
  -- awoken = 0: a new creature's awakenings start locked (#54, Core/Awoken.lua).
  p.collection[uid] = { uid = uid, key = key, level = 1, xp = 0, skill = 0, acquired = runId or 0, awoken = 0 }
  Profile.markSeen(p, key)
  return uid
end

-- Lowest-uid entry with this creature key (deterministic regardless of pairs order).
function Profile.findByKey(p, key)
  local best
  for uid, e in pairs(p.collection) do
    if e.key == key and (not best or uid < best) then best = uid end
  end
  return best and p.collection[best] or nil
end

-- Sorted list of uids in the collection.
function Profile.uids(p)
  local out = {}
  for uid in pairs(p.collection) do out[#out + 1] = uid end
  table.sort(out)
  return out
end

-- #74: duplicates stay in the collection, including across branches of the same evolution line.
function Profile.lineRoot(key)
  while ns.Creatures[key] and ns.Creatures[key].evolvedFrom do
    key = ns.Creatures[key].evolvedFrom
  end
  return key
end

-- The oldest owned entry of a creature line, regardless of form. nil if not owned.
function Profile.lineEntry(p, key)
  local root, oldest = Profile.lineRoot(key), nil
  for uid, entry in pairs(p.collection) do
    if (not oldest or uid < oldest) and Profile.lineRoot(entry.key) == root then oldest = uid end
  end
  return oldest and p.collection[oldest] or nil
end

-- A recruit: a new creature, or a duplicate. A duplicate unlocks the owned entry's next awakening (#54) and
-- also raises the skill level (or becomes gold once the creature's skill is maxed, see Progression.skillCap).
-- Returns { uid, key, duplicate, skill, gold, cdFrom, cdTo, awokenFrom, awokenTo, awakening } (cdFrom/cdTo: the
-- active's base cooldown and its cooldown at the new skill level; awokenFrom/awokenTo/awakening: only when a
-- duplicate unlocked something, with the key it unlocked).
function Profile.recruit(p, key, runId)
  -- An evolved form counts as the same creature line for duplicates.
  local existing = Profile.lineEntry(p, key)
  if existing then
    -- #74: keep the new copy as well as the existing duplicate rewards.
    Profile.addCreature(p, key, runId)
    local P = ns.Progression
    local skill = existing.skill or 0
    local c = ns.Creatures and ns.Creatures[existing.key]
    local active = c and c.active
    local r = { uid = existing.uid, key = key, duplicate = true, skill = skill }
    if ns.Awoken and c then r.awokenFrom, r.awokenTo, r.awakening = ns.Awoken.unlockOne(existing) end
    if skill < P.skillCap(existing.key) then
      existing.skill = skill + 1
      r.skill, r.cdFrom, r.cdTo = existing.skill, P.cdMax(active, 0), P.cdMax(active, existing.skill)
      return r
    end
    local gold = P.duplicateGold(existing.key)
    p.gold = p.gold + gold
    r.gold = gold
    return r
  end
  local uid = Profile.addCreature(p, key, runId)
  return { uid = uid, key = key, duplicate = false, skill = 0 }
end

-- The active team's uids, compacted (holes and creatures unknown to this build removed), leader first.
function Profile.teamUids(p, teamIdx)
  local team = p.teams[teamIdx or p.activeTeam] or {}
  local out = {}
  for slot = 1, Profile.TEAM_SIZE do
    local uid = team[slot]
    local e = uid and p.collection[uid]
    if e and ns.Creatures and ns.Creatures[e.key] then out[#out + 1] = uid end
  end
  return out
end

function Profile.isUnlocked(p, dungeonKey)
  -- #70: a zone is open once its opener has a clear (Zones.isOpen reads it; the save is not written).
  if ns.Zones and ns.Zones.isZone(dungeonKey) then return ns.Zones.isOpen(p, dungeonKey) end
  -- #73: an event dungeon opens with its gate (Events.isOpen); its window is Events.canStart's, at the run's start.
  if ns.Events and ns.Events.isEvent(dungeonKey) then return ns.Events.isOpen(p, dungeonKey) end
  -- #93: the Ranking Tournament opens with its gate (Tournament.isOpen); its week is Tournament.canStart's.
  if ns.Tournament and ns.Tournament.isTournament(dungeonKey) then return ns.Tournament.isOpen(p) end
  local d = p.dungeons[dungeonKey]
  return d ~= nil and d.unlocked == true
end
