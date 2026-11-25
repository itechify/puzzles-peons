local ADDON, ns = ...
-- The Creature Book (#36): every creature of the roster with what the player knows about it. Pure; reads
-- the profile and the content, writes nothing (the `seen` field is kept by Profile.markSeen inside commits).
--
-- States: "owned" (the creature or the form it evolved into is in the collection), "seen" (profile.seen:
-- met as an enemy, shown as a drop, recruited, or the next form of a known creature), "unknown". An unknown
-- entry carries only its key, its state and the groups it is listed under; a seen one adds its name, look
-- and where it appears; an owned one adds everything (stats, skills, evolution, flavor).
--
-- Groups (Book.groups): by family (a creature's first family), or by dungeon (every dungeon where one of its
-- enemies drops it or where it stands as an enemy itself), with "starter" for the starter squads and their
-- evolutions, and "retired" for a retired creature the player owns. A creature can be in several dungeon
-- groups, so dungeon counts do not add up to the total.

local Book = {}
ns.Book = Book

local Util = ns.Util
local fmtInt = Util.fmtInt

local SOURCE_RANK = { starter = 0, retired = 999 }

-- ---------------------------------------------------------------------------------------------- content index

local index -- built once from the content tables: appearances by creature key

local function build()
  if index then return index end
  index = { appear = {}, starters = {} }
  for _, squad in ipairs(ns.Starters and ns.Starters.order or {}) do
    local s = ns.Starters[squad]
    for _, key in ipairs(s and s.members or {}) do index.starters[key] = squad end
  end
  -- stage (#70): a zone's appearances are kept per stage (floor numbers start again in each), nil for a dungeon's.
  local function add(creatureKey, dk, f, enemyKey, asDrop, stage)
    if not (creatureKey and ns.Creatures and ns.Creatures[creatureKey]) then return end
    local list = index.appear[creatureKey] or {}
    index.appear[creatureKey] = list
    local rec
    for _, r in ipairs(list) do if r.dungeon == dk and r.stage == stage then rec = r end end
    if not rec then
      rec = { dungeon = dk, stage = stage, floors = {}, enemies = {}, drop = false, self = false }
      list[#list + 1] = rec
    end
    if rec.floors[#rec.floors] ~= f then rec.floors[#rec.floors + 1] = f end
    local known = false
    for _, k in ipairs(rec.enemies) do if k == enemyKey then known = true end end
    if not known then rec.enemies[#rec.enemies + 1] = enemyKey end
    if asDrop then rec.drop = true else rec.self = true end
  end
  local function scan(dk, floors, stage)
    for f, spec in ipairs(floors or {}) do
      local keys = {}
      if spec.boss then keys[#keys + 1] = spec.boss end
      for _, k in ipairs(spec.bossPool or {}) do keys[#keys + 1] = k end -- #92: Ring of Law
      if spec.elite then keys[#keys + 1] = spec.elite end
      for _, k in ipairs(spec.adds or {}) do keys[#keys + 1] = k end
      for _, k in ipairs(spec.pool or {}) do keys[#keys + 1] = k end
      for _, k in ipairs(spec.waiting or {}) do keys[#keys + 1] = k end -- #85: Whitemane, Herod's trainees
      for _, ek in ipairs(keys) do
        local en = ns.Enemies and ns.Enemies[ek]
        if en and en.recruit and ((en.dropRate or 0) > 0 or en.boss) then add(en.recruit, dk, f, ek, true, stage) end
        if ns.Creatures and ns.Creatures[ek] then add(ek, dk, f, ek, false, stage) end
      end
    end
  end
  for _, dk in ipairs(ns.DungeonOrder or {}) do
    local d = ns.Dungeons and ns.Dungeons[dk]
    scan(dk, d and d.floors)
  end
  -- #70: every stage of every zone (a zone recruit may drop only in one of its earlier stages).
  for _, dk in ipairs(ns.Zones and ns.Zones.order() or {}) do
    for _, s in ipairs(ns.Stages.list(dk)) do scan(dk, s.floors, s.key) end
  end
  -- #73: every stage of every holiday event (its limited recruit is listed once seen, Book.listed).
  for _, dk in ipairs(ns.Events and ns.Events.dungeons() or {}) do
    for _, s in ipairs(ns.Stages.list(dk)) do scan(dk, s.floors, s.key) end
  end
  return index
end

-- The root of an evolution chain (the form that drops or starts a squad).
local function root(key)
  local guard = 0
  while ns.Creatures[key] and ns.Creatures[key].evolvedFrom and guard < 8 do
    key = ns.Creatures[key].evolvedFrom
    guard = guard + 1
  end
  return key
end

-- A dungeon's place in the book's order: the chain's `order`, then the zones (#70, Zones.rank).
local function dungeonRank(dk)
  -- #73: the holiday events after the zones, in ns.EventOrder.
  if ns.Events and ns.Events.isEvent(dk) then return 300 + (tonumber(ns.Dungeons[dk].order) or 0) end
  if ns.Zones then return ns.Zones.rank(dk) end
  local d = ns.Dungeons[dk]
  return d and d.order or 99
end

-- Where a creature appears in the content: { {dungeon, stage, order, floors, enemies, drop, self}, ... } in dungeon
-- order. `stage` (#70) is a zone stage's key (the zone's own key for its last stage), nil for a dungeon.
function Book.appearances(key)
  local list = build().appear[key] or {}
  local out = {}
  for _, r in ipairs(list) do
    local s = r.stage and ns.Stages.get(r.dungeon, r.stage) or nil
    out[#out + 1] = { dungeon = r.dungeon, stage = r.stage, order = dungeonRank(r.dungeon), stageIndex = s and s.index or 0,
      floors = r.floors, enemies = r.enemies, drop = r.drop, self = r.self }
  end
  table.sort(out, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.stageIndex < b.stageIndex
  end)
  return out
end

function Book.isStarter(key)
  return build().starters[root(key)] ~= nil
end

-- The groups a creature is listed under in dungeon mode: dungeon keys, "starter", "retired".
-- An evolved form with no floor of its own goes where its base form goes.
function Book.dungeonGroups(key)
  local c = ns.Creatures[key]
  if not c then return {} end
  local out = {}
  if Book.isStarter(key) then out[#out + 1] = "starter" end
  local k, guard = key, 0
  while k and guard < 8 do
    local apps = Book.appearances(k)
    if #apps > 0 then
      for _, a in ipairs(apps) do
        if out[#out] ~= a.dungeon then out[#out + 1] = a.dungeon end -- a zone's stages are one group
      end
      break
    end
    k = ns.Creatures[k] and ns.Creatures[k].evolvedFrom
    guard = guard + 1
  end
  if c.retired then out[#out + 1] = "retired" end
  return out
end

-- The rank the book sorts by: the starter squads first (in ns.Starters.order, members in squad order), then
-- dungeons in order, retired last. Within a rank, by the name of the chain's root form.
local function sourceRank(key)
  local idx = build()
  local squad = idx.starters[root(key)]
  if squad then
    for si, name in ipairs(ns.Starters.order) do
      if name == squad then
        for mi, member in ipairs(ns.Starters[name].members) do
          if member == root(key) then return SOURCE_RANK.starter + si * 10 + mi end
        end
      end
    end
  end
  local best
  for _, g in ipairs(Book.dungeonGroups(key)) do
    local r = SOURCE_RANK[g] or (ns.Dungeons[g] and 100 + dungeonRank(g)) or 350
    if not best or r < best then best = r end
  end
  return best or 150
end

-- ---------------------------------------------------------------------------------------------- states

-- The collection entry of a creature line: the creature itself, else the form it evolved into (`as` is then
-- that form's key). nil when the line is not owned.
function Book.owned(profile, key)
  if not (profile and type(profile.collection) == "table") then return nil end
  local e = ns.Profile.findByKey(profile, key)
  if e then return e, nil end
  local c = ns.Creatures[key]
  local guard = 0
  while c and c.evolvesTo and guard < 8 do
    for _, choice in ipairs(c.evolutionChoices or {}) do
      e = ns.Profile.findByKey(profile, choice)
      if e then return e, choice end
    end
    e = ns.Profile.findByKey(profile, c.evolvesTo)
    if e then return e, c.evolvesTo end
    c = ns.Creatures[c.evolvesTo]
    guard = guard + 1
  end
  return nil
end

-- The branch not taken (#52). `key` is one form of a branch pair (its base lists it in evolutionChoices) and the
-- player's creature of that line became the other form, so this one can no longer be reached: a second copy of the
-- base is a skill level, never a second creature. Since #74 a duplicate is kept as a spare copy of the base, which could
-- still become `key`; the pair stays settled anyway, so a spare never takes an owned entry off the Book's count. Returns
-- the collection entry and the key of the form it became, or nil (also nil when the player holds `key` itself).
function Book.branchTaken(profile, key)
  if not (profile and type(profile.collection) == "table") then return nil end
  local c = ns.Creatures[key]
  local base = c and c.evolvedFrom and ns.Creatures[c.evolvedFrom] or nil
  local choices = base and base.evolutionChoices
  if type(choices) ~= "table" or #choices < 2 then return nil end
  if ns.Profile.findByKey(profile, key) then return nil end
  for _, other in ipairs(choices) do
    if other ~= key then
      local e = ns.Profile.findByKey(profile, other)
      if e then return e, other end
    end
  end
  return nil
end

-- "owned" | "branch" (the other form of a branch pair is owned: this one is settled, and counts as owned) |
-- "seen" | "unknown".
function Book.state(profile, key)
  if Book.owned(profile, key) then return "owned" end
  if Book.branchTaken(profile, key) then return "branch" end
  if profile and type(profile.seen) == "table" and profile.seen[key] == true then return "seen" end
  return "unknown"
end

-- Does this creature belong in the book at all? Retired creatures only while owned.
function Book.listed(profile, key)
  local c = ns.Creatures[key]
  if not c then return false end
  if c.retired then return Book.owned(profile, key) ~= nil end
  -- #73: a holiday event's recruit is listed once seen, so "See every creature" never waits a year for an event.
  if c.limited then return Book.state(profile, key) ~= "unknown" end
  return true
end

-- ---------------------------------------------------------------------------------------------- entries and groups

local function less(a, b)
  if a.rank ~= b.rank then return a.rank < b.rank end
  if a.rootName ~= b.rootName then return a.rootName < b.rootName end
  if a.depth ~= b.depth then return a.depth < b.depth end
  return a.key < b.key
end

local function depthOf(key)
  local n, guard = 0, 0
  while ns.Creatures[key] and ns.Creatures[key].evolvedFrom and guard < 8 do
    key = ns.Creatures[key].evolvedFrom
    n, guard = n + 1, guard + 1
  end
  return n
end

-- Every listed creature, in book order. An entry: { key, state, family, groups } for an unknown creature,
-- plus name, family2, attr, sub, rarity, retired for a seen or owned one, plus `entry` (the collection entry)
-- and `ownedAs` (the evolved form's key when that is what the player holds) for an owned one, or `branchOf` (the
-- key of the form the player's creature became) for the branch not taken.
function Book.entries(profile)
  local out = {}
  for key, c in pairs(ns.Creatures or {}) do
    if Book.listed(profile, key) then
      local state = Book.state(profile, key)
      local e = { key = key, state = state, family = c.family, groups = Book.dungeonGroups(key),
        rank = sourceRank(key), rootName = ns.Creatures[root(key)].name, depth = depthOf(key) }
      if state ~= "unknown" then
        e.name, e.family2, e.attr, e.sub, e.rarity, e.retired = c.name, c.family2, c.attr, c.sub, c.rarity or 1, c.retired
      end
      if state == "owned" then e.entry, e.ownedAs = Book.owned(profile, key) end
      if state == "branch" then e.branchOf = select(2, Book.branchTaken(profile, key)) end
      out[#out + 1] = e
    end
  end
  table.sort(out, less)
  for _, e in ipairs(out) do e.rank, e.rootName, e.depth = nil, nil, nil end
  return out
end

local function tallyState(group, state)
  group.total = group.total + 1
  if state ~= "unknown" then group.seen = group.seen + 1 end
  -- A branch pair counts once either form is owned (#52): the form not taken is settled too, so the book can
  -- reach its full count.
  if state == "owned" or state == "branch" then group.owned = group.owned + 1 end
end

local function tally(group, e)
  tallyState(group, e.state)
  group.entries[#group.entries + 1] = e
end

local function newGroup(id, name)
  return { id = id, name = name, total = 0, seen = 0, owned = 0, entries = {} }
end

-- Overall counts: { total, seen, owned } (seen includes owned).
function Book.counts(profile, entries)
  local g = newGroup("all", "All")
  if entries then
    for _, e in ipairs(entries) do tallyState(g, e.state) end
  else
    for key in pairs(ns.Creatures) do
      if Book.listed(profile, key) then tallyState(g, Book.state(profile, key)) end
    end
  end
  g.entries = nil
  return g
end

-- The book in groups. mode: "all" (one group), "family" (first family, in order of first appearance in the
-- book) or "dungeon" (the starter squads, then ns.DungeonOrder, then retired). Each group:
-- { id, name, total, seen, owned, entries }. Empty groups are left out.
function Book.groups(profile, mode)
  local entries = Book.entries(profile)
  local groups, order = {}, {}
  local function get(id, name)
    if not groups[id] then
      groups[id] = newGroup(id, name)
      order[#order + 1] = id
    end
    return groups[id]
  end
  if mode == "family" then
    for _, e in ipairs(entries) do tally(get(e.family, ns.Describe.family(e.family)), e) end
  elseif mode == "dungeon" then
    get("starter", "Starter squads")
    for _, dk in ipairs(ns.DungeonOrder or {}) do get(dk, ns.Dungeons[dk].name) end
    for _, dk in ipairs(ns.Zones and ns.Zones.order() or {}) do get(dk, ns.Dungeons[dk].name) end -- #70
    for _, dk in ipairs(ns.Events and ns.Events.dungeons() or {}) do get(dk, ns.Dungeons[dk].name) end -- #73
    for _, e in ipairs(entries) do
      for _, g in ipairs(e.groups) do
        tally(get(g, g == "retired" and "Retired" or (ns.Dungeons[g] and ns.Dungeons[g].name) or g), e)
      end
    end
  else
    for _, e in ipairs(entries) do tally(get("all", "Every creature"), e) end
  end
  local out = {}
  for _, id in ipairs(order) do
    if groups[id].total > 0 then out[#out + 1] = groups[id] end
  end
  return out
end

-- ---------------------------------------------------------------------------------------------- detail

-- Where a creature appears, for the player: { {dungeon, name, floors, enemies = {enemy names}, chance, base,
-- boss, firstClear, pity, self}, ... }. chance is the player's current drop chance (pity included) for a drop,
-- nil where the creature only stands as an enemy. `unlockedOnly` keeps dungeons the profile has opened.
function Book.places(profile, key, unlockedOnly)
  local out = {}
  for _, a in ipairs(Book.appearances(key)) do
    if not unlockedOnly or (profile and ns.Profile.isUnlocked(profile, a.dungeon)) then
      local d = ns.Dungeons[a.dungeon]
      -- #70: a zone's place names its stage: "Loch Modan: Ironband's Excavation Site".
      local s = a.stage and ns.Stages.get(a.dungeon, a.stage) or nil
      local name = d and d.name or a.dungeon
      if s and s.name and s.name ~= name then name = name .. ": " .. s.name end
      local p = { dungeon = a.dungeon, stage = a.stage, name = name, floors = a.floors, enemies = {}, self = a.self }
      for _, ek in ipairs(a.enemies) do
        local en = ns.Enemies[ek]
        p.enemies[#p.enemies + 1] = en and en.name or ek
      end
      if a.drop then
        for _, r in ipairs(ns.Describe.dungeonDrops(a.dungeon, profile, a.stage)) do
          if r.key == key then
            p.chance, p.base, p.boss, p.firstClear, p.pity = r.chance, r.base, r.boss, r.firstClear, r.pity
          end
        end
      end
      out[#out + 1] = p
    end
  end
  return out
end

-- Everything the book can say about one creature, by state (see the file header). The branch not taken reads like
-- an owned creature without an entry, plus branchOf / branchOfName (the form the player holds). Owned adds:
-- maxLevel, stats1, statsMax ({hp, atk, rcv}), active {key, name, text, cd}, leader {key, name, text},
-- evolveNeeds / evolveGold (text), flavor, entry (uid, level, skill) or ownedAs.
function Book.detail(profile, key)
  local c = ns.Creatures[key]
  if not c then return nil end
  local state = Book.state(profile, key)
  local d = { key = key, state = state, groups = Book.dungeonGroups(key), family = c.family }
  if state == "unknown" then return d end
  d.name, d.family2, d.attr, d.sub, d.rarity, d.retired = c.name, c.family2, c.attr, c.sub, c.rarity or 1, c.retired
  d.starter = Book.isStarter(key)
  -- Contract-only creatures (#27-#31) never drop: the book says where they come from instead.
  d.contractOnly = c.contractOnly and true or nil
  -- Evolution, named only when the other form is known to the player.
  if c.evolvedFrom and Book.state(profile, c.evolvedFrom) ~= "unknown" then
    d.evolvedFrom, d.evolvedFromName = c.evolvedFrom, ns.Creatures[c.evolvedFrom].name
  end
  if c.evolvesTo and Book.state(profile, c.evolvesTo) ~= "unknown" then
    d.evolvesTo, d.evolvesToName = c.evolvesTo, ns.Creatures[c.evolvesTo].name
  end
  if state == "seen" then
    d.places = Book.places(profile, key, true)
    return d
  end
  d.places = Book.places(profile, key, false)
  d.entry, d.ownedAs = Book.owned(profile, key)
  if state == "branch" then
    local _, other = Book.branchTaken(profile, key)
    d.branchOf, d.branchOfName = other, other and ns.Creatures[other].name or nil
  end
  local P, Describe = ns.Progression, ns.Describe
  d.maxLevel = P.maxLevel(key)
  -- The stats a fresh recruit brings (#53: Run.shownStats; #54: its awakenings start locked, so none of them count).
  local fresh = { key = key, awoken = 0 }
  local s1, sMax = ns.Run.shownStats(fresh, 1), ns.Run.shownStats(fresh, d.maxLevel)
  d.stats1 = { hp = s1.hp, atk = s1.atk, rcv = s1.rcv }
  d.statsMax = { hp = sMax.hp, atk = sMax.atk, rcv = sMax.rcv }
  local a = ns.Actives and ns.Actives[c.active]
  if a then
    d.active = { key = c.active, name = a.name or c.active, text = Describe.activeEffects(c.active), cd = P.cdMax(c.active, 0) }
  end
  local l = ns.Leaders and ns.Leaders[c.leader]
  if l then
    d.leader = { key = c.leader, name = l.name or c.leader, text = Describe.leaderEffects(c.leader) }
  end
  if c.evolvesTo then d.evolveNeeds, d.evolveGold = Describe.evolveNeeds(key) end
  d.flavor = c.flavor
  return d
end

-- "Lv 1: HP 138  ATK 53  RCV 14"
function Book.statLine(level, s)
  return "Lv " .. fmtInt(level) .. ": HP " .. fmtInt(s.hp) .. "  ATK " .. fmtInt(s.atk) .. "  RCV " .. fmtInt(s.rcv)
end
