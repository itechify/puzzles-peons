local ADDON, ns = ...
-- SavedVariables schema and migrations. Pure.
-- Save.migrate(db) accepts nil, garbage, partial or older dbs and returns a valid current db.
-- It never wipes existing profile data and keeps unknown fields.

local Save = {}
ns.Save = Save

Save.CURRENT = 13

Save.DEFAULT_SETTINGS = {
  sound = true,
  anim = "full",            -- "full" | "reduced" | "minimal"
  combat = "hide",          -- "hide" | "stay"
  reopenAfterCombat = false,
  scale = 1.0,
  showDamageNumbers = true,
  collectionSort = "rarity",  -- the Team screen's collection order (UI.Data.COLLECTION_SORTS)
  collectionFilter = "all",   -- "all" or one colour
  toasts = true,              -- the notice when Candles are earned (UI/Toasts.lua)
}

local ENUMS = {
  anim = { full = true, reduced = true, minimal = true },
  combat = { hide = true, stay = true },
  collectionSort = { rarity = true, level = true, attr = true, family = true, new = true },
  collectionFilter = { all = true, fire = true, frost = true, nature = true, holy = true, shadow = true },
}

-- Migrations: MIGRATIONS[v] upgrades a db from version v-1 to v, in place.
-- Version 0 is any db without a version (e.g. a pre-release build that stored the profile fields
-- at the top level). Add MIGRATIONS[2] etc. when the schema changes; never edit a shipped one.
Save.MIGRATIONS = {
  [1] = function(db)
    -- v0 -> v1: early builds kept profile fields (gold, collection, starter) at the top level
    -- and called the run `currentRun`. Move them into db.profile / db.run.
    if type(db.profile) ~= "table" then
      local moved = false
      local p = {}
      for _, k in ipairs({ "starter", "gold", "collection", "teams", "activeTeam", "items", "dungeons",
                           "claimed", "tutorial", "nextUid", "nextRunId" }) do
        if db[k] ~= nil then p[k] = db[k]; db[k] = nil; moved = true end
      end
      if moved then db.profile = p end
    end
    if db.run == nil and type(db.currentRun) == "table" then db.run = db.currentRun end
    db.currentRun = nil
  end,

  [2] = function(db)
    -- v1 -> v2 (Revision 1): recruit pity in the profile; a run in progress re-snapshots each
    -- member's creature-defined fields (actives and leaders were reworked, the Kobold Tunneler
    -- changed attribute), keeps its cooldown progress, flags the slot-5 helper and gains pity.
    local p = db.profile
    if type(p) == "table" and type(p.pity) ~= "table" then p.pity = {} end
    local run = db.run
    if type(run) ~= "table" or type(run.team) ~= "table" then return end
    local helperUid
    if type(p) == "table" and type(p.teams) == "table" then
      local team = p.teams[tonumber(p.activeTeam) or 1]
      if type(team) == "table" then helperUid = team[5] end
    end
    for i, m in ipairs(run.team) do
      local c = type(m) == "table" and ns.Creatures and ns.Creatures[m.key]
      if c then
        m.attr, m.sub, m.family, m.leader = c.attr, c.sub, c.family, c.leader
        if m.active ~= c.active then
          m.active = c.active
          m.cdMax = ns.Progression.cdMax(c.active, tonumber(m.skill) or 0)
          m.cd = math.min(tonumber(m.cd) or 0, m.cdMax)
        end
        if i > 1 and helperUid ~= nil and m.uid == helperUid then m.helper = true end
      end
    end
    if type(run.pity) ~= "table" then
      run.pity = (type(p) == "table" and ns.Profile.pityCopy(p)) or {}
    end
    if type(run.misses) ~= "table" then run.misses = {} end
    -- The Skeleton no longer drops: strip it from enemies already spawned.
    for _, e in ipairs(type(run.enemies) == "table" and run.enemies or {}) do
      if type(e) == "table" and ns.Creatures and ns.Creatures[e.recruit] and ns.Creatures[e.recruit].retired then
        e.recruit, e.dropRate, e.chance = nil, nil, nil
      end
    end
  end,

  [3] = function(db)
    -- v2 -> v3 (Revision 2): contracts and medals in the profile. No medal is granted here: medals
    -- (and their gold) are only ever granted inside a run's guarded commit, so a dungeon cleared
    -- before v3 earns its Cleared medal on its next victory. A run in progress needs nothing new:
    -- medals are judged from its existing team snapshot and turn count, camp XP from its team uids,
    -- and the reworked Elemental Fury / Mine Gems are read from content by key at call time.
    local p = db.profile
    if type(p) ~= "table" then return end
    if type(p.medals) ~= "table" then p.medals = {} end
    if p.contract ~= nil and type(p.contract) ~= "table" then p.contract = nil end
  end,

  [4] = function(db)
    -- v3 -> v4 (Revision 3): supplies. The profile gains an empty bag and loadout; a run in progress
    -- brought nothing. Its stats gain the defeat-cause counters lazily (Game tolerates their absence),
    -- and new enemy actions and floors (the Westfall elite, Rhahk'Zor's Ogre Wall) only add content:
    -- an enemy already spawned keeps its saved pattern and thresholds.
    local p = db.profile
    if type(p) == "table" then
      if type(p.bag) ~= "table" then p.bag = {} end
      if type(p.loadout) ~= "table" then p.loadout = {} end
    end
    if type(db.run) == "table" and type(db.run.supplies) ~= "table" then db.run.supplies = {} end
  end,

  [5] = function(db)
    -- v4 -> v5 (Revision 4): Heroic dungeons. The profile only gains optional fields, written by the
    -- first Heroic win: profile.dungeons[key].heroicClears / heroicBest and profile.medals[key].heroic
    -- (absent = 0 / none). Nothing is granted here: a profile with a Cleared medal simply finds Heroic
    -- open. A run in progress was started by a build without Heroic, so it stays a normal run (stray
    -- heroic fields are dropped) and finishes with normal rewards.
    if type(db.run) == "table" then db.run.heroic, db.run.modifier = nil, nil end
  end,

  [6] = function(db)
    -- v5 -> v6 (Revision 5): a fourth dungeon, Shadowfang Keep, opened by a Deadmines victory. A profile
    -- that has already cleared a dungeon gets the dungeon that clear now unlocks, so a save that beat the
    -- Deadmines before this build finds Shadowfang open; one that has not still has to. Nothing else is
    -- granted (no gold, medal or rewards.unlocked notice). A run in progress needs nothing: it keeps its
    -- spawned enemies, and the new enemy actions and statuses only appear in Shadowfang.
    local p = db.profile
    if type(p) ~= "table" or type(p.dungeons) ~= "table" then return end
    for _, key in ipairs(ns.DungeonOrder or {}) do
      local prog, d = p.dungeons[key], ns.Dungeons and ns.Dungeons[key]
      if type(prog) == "table" and d and d.unlock and (tonumber(prog.clears) or 0) >= 1 then
        local nxt = p.dungeons[d.unlock]
        if type(nxt) ~= "table" then
          nxt = { clears = 0 }
          p.dungeons[d.unlock] = nxt
        end
        nxt.unlocked = true
      end
    end
  end,

  [7] = function(db)
    -- v6 -> v7: saved teams. profile.teams always holds Profile.MAX_TEAMS team tables (an empty one is a
    -- free place) and profile.activeTeam is an integer in that range. Team 1 is kept as it is, and so is
    -- any other team table the save already had; the rest start empty. Nothing is granted. A run in
    -- progress needs nothing: it plays from its own team snapshot.
    local p = db.profile
    if type(p) ~= "table" then return end
    if type(p.teams) ~= "table" then p.teams = {} end
    for t = 1, ns.Profile.MAX_TEAMS do
      if type(p.teams[t]) ~= "table" then p.teams[t] = {} end
    end
    if not ns.Profile.validTeam(p.activeTeam) then p.activeTeam = 1 end
  end,

  [8] = function(db)
    -- v7 -> v8: two more dungeons, Blackfathom Deeps (opened by a Shadowfang victory) and Gnomeregan (opened
    -- by a Blackfathom victory). The same rule as v6: a profile that has already cleared a dungeon gets the
    -- dungeon that clear now unlocks, so a save that beat Shadowfang finds Blackfathom open and Gnomeregan
    -- still locked. Nothing is granted, and a run in progress needs nothing.
    local p = db.profile
    if type(p) ~= "table" or type(p.dungeons) ~= "table" then return end
    for _, key in ipairs(ns.DungeonOrder or {}) do
      local prog, d = p.dungeons[key], ns.Dungeons and ns.Dungeons[key]
      if type(prog) == "table" and d and d.unlock and (tonumber(prog.clears) or 0) >= 1 then
        local nxt = p.dungeons[d.unlock]
        if type(nxt) ~= "table" then
          nxt = { clears = 0 }
          p.dungeons[d.unlock] = nxt
        end
        nxt.unlocked = true
      end
    end
  end,

  [9] = function(db)
    -- v8 -> v9 (#62): a team of six, five of the player's own creatures and a borrowed helper on the right. Saved teams
    -- already hold slots 1 to 5, so nothing moves: the creature in slot 5, the helper until now, becomes the team's
    -- fifth member (its leader skill no longer applies) and keeps its assist. The helper is now borrowed for each run
    -- in slot 6 (a friend's, a guildmate's or a wandering adventurer's record), so the one-time helper hint shows
    -- again. Nothing is granted. A run in progress plays on from its own snapshot: a borrowed helper stays its
    -- helper, and an own slot-5 helper keeps its leader skill until that run ends.
    local p = db.profile
    if type(p) == "table" and type(p.tutorial) == "table" and p.tutorial.helperHint == true then
      p.tutorial.helperHint = false
    end
  end,

  [10] = function(db)
    -- v9 -> v10 (#64): stages inside dungeons. A dungeon is now a list of short stages that open one after another, and
    -- the dungeon as it was is the last (main) stage. Every lead-up stage of a dungeon this profile has already cleared
    -- is back-filled `{ clears = 0, backfilled = true }`: open, so a cleared dungeon stays reachable, but not cleared,
    -- so each stage still pays its first clear (and its Candle) on the player's first real win. The migration grants
    -- nothing itself. A dungeon that is open but not cleared now starts at its first stage.
    -- A run in progress was started before stages: it has no `stage`, so it is the main stage and plays on as it is.
    local p = db.profile
    if type(p) ~= "table" or type(p.dungeons) ~= "table" or not ns.Stages then return end
    for key, prog in pairs(p.dungeons) do
      if type(key) == "string" and type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1 then
        ns.Stages.backfill(prog, key)
      end
    end
  end,

  [11] = function(db)
    -- v10 -> v11 (#69): two dungeons inserted into the chain. Ragefire Chasm follows Westfall and opens the Deadmines;
    -- the Stockade follows Blackfathom Deeps and opens Gnomeregan. A profile already past one gets it opened: the
    -- dungeon before it has a clear, or the dungeon after it is already open. Every dungeon the profile had open stays
    -- open. Nothing is granted and no stage record is written, so the inserted dungeon starts at its first stage with
    -- every first clear, Candle, medal and trophy still to win. A run in progress needs nothing.
    local p = db.profile
    if type(p) ~= "table" or type(p.dungeons) ~= "table" or not ns.Dungeons then return end
    for _, key in ipairs({ "ragefire", "stockade" }) do
      local d = ns.Dungeons[key]
      if d then
        local past = false
        for before, def in pairs(ns.Dungeons) do
          local prog = p.dungeons[before]
          if type(def) == "table" and def.unlock == key and type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1 then
            past = true
          end
        end
        -- #77: keep v11's original successor after the Stockade so pre-v11 saves still backfill it.
        local successor = key == "stockade" and "gnomeregan" or d.unlock
        local after = successor and p.dungeons[successor]
        if type(after) == "table" and after.unlocked == true then past = true end
        if past then
          local prog = p.dungeons[key]
          if type(prog) ~= "table" then prog = { clears = 0 }; p.dungeons[key] = prog end
          prog.unlocked = true
        end
      end
    end
  end,

  [12] = function(db)
    -- v11 -> v12 (#76): Wailing Caverns is inserted into the chain after Shadowfang Keep, and opens Blackfathom Deeps. The
    -- v11 rule: a profile already past it (Shadowfang cleared, or Blackfathom already open) finds it open at its first
    -- stage. Nothing is granted and no stage record is written, so every first clear, Candle, medal and the trophy are
    -- still to win, and nothing the profile had open closes. A run in progress needs nothing.
    local p = db.profile
    if type(p) ~= "table" or type(p.dungeons) ~= "table" or not ns.Dungeons or not ns.Dungeons.wailing_caverns then return end
    local before, after = p.dungeons.shadowfang, p.dungeons.blackfathom
    local past = (type(before) == "table" and (tonumber(before.clears) or 0) >= 1)
      or (type(after) == "table" and after.unlocked == true)
    if past then
      local prog = p.dungeons.wailing_caverns
      if type(prog) ~= "table" then prog = { clears = 0 }; p.dungeons.wailing_caverns = prog end
      prog.unlocked = true
    end
  end,

  [13] = function(db)
    -- v12 -> v13 (#83, the long game): creature XP and Adventurer Rank EXP move onto the new, slower curves. Every
    -- creature keeps its level and the same share of the way to its next one (its XP on the old curve, 30 x level, is
    -- rescaled to Progression.xpToNext). The rank keeps its number and its share of the way to the next rank, and the
    -- Candle milestones that moved down to it are owed once (Rank.convertV12; Rank.repair pays them). Caps only rose, so
    -- no level is lost and nothing else changes. A saved run plays on: its snapshot holds levels, not XP. A save with
    -- no rank yet gets one from Rank.repair, which converts its legacy EXP the same way.
    local p = db.profile
    if type(p) ~= "table" then return end
    if type(p.collection) == "table" then
      for _, e in pairs(p.collection) do
        local level, xp = type(e) == "table" and tonumber(e.level), type(e) == "table" and tonumber(e.xp)
        if level and xp and xp == xp and xp > 0 and level >= 1 and level < math.huge then
          level = math.floor(level)
          local old = 30 * level
          e.xp = math.floor(math.min(xp, old - 1) / old * ns.Progression.xpToNext(level))
        end
      end
    end
    if type(p.adventurerRank) == "table" then ns.Rank.convertV12(p.adventurerRank) end
    -- Wave 8: a played save gets two one-time markers. restWelcome is one Rested run (Rank.repair adds it and clears the
    -- marker, so it is paid once whatever the save's rank record looks like). tutorial.news_caps stays: the away page
    -- (Onboarding.away) tells this save that the caps rose, and a save born on v13 never has it.
    if p.starter ~= nil then
      p.restWelcome = true
      if type(p.tutorial) ~= "table" then p.tutorial = {} end
      p.tutorial.news_caps = true
    end
  end,
}

local function repairSettings(s)
  if type(s) ~= "table" then s = {} end
  for k, v in pairs(Save.DEFAULT_SETTINGS) do
    if type(s[k]) ~= type(v) then s[k] = v end
  end
  for k, set in pairs(ENUMS) do
    if not set[s[k]] then s[k] = Save.DEFAULT_SETTINGS[k] end
  end
  if s.scale < 0.7 or s.scale > 1.4 then s.scale = 1.0 end
  -- #118: the move time is no longer a setting. The one field this repair removes rather than keeps, so an old
  -- "relaxed" or "brisk" save plays at the same 6 s as everyone (no version bump; it runs on every load).
  s.moveTime = nil
  return s
end

-- Returns a valid current-version db (the same table when it was a table).
function Save.migrate(db)
  if type(db) ~= "table" then db = {} end
  local version = tonumber(db.version) or 0
  version = math.floor(version)
  if version < 0 then version = 0 end
  -- A db from a newer build: keep its data and version, only repair what this build needs.
  for v = version + 1, Save.CURRENT do
    local m = Save.MIGRATIONS[v]
    if m then m(db) end
    db.version = v
  end
  if version >= Save.CURRENT then db.version = version end
  db.settings = repairSettings(db.settings)
  db.profile = ns.Profile.repair(db.profile)
  if ns.Helpers then ns.Helpers.repairFriends(db) end
  if db.run ~= nil and type(db.run) ~= "table" then db.run = nil end
  if db.lastResult ~= nil and type(db.lastResult) ~= "table" then db.lastResult = nil end
  if db.window ~= nil and type(db.window) ~= "table" then db.window = nil end
  return db
end

function Save.newDb()
  return Save.migrate(nil)
end
