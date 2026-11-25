local ADDON, ns = ...
-- Awakening unlocks (#54): a creature's awakenings start locked and open one at a time. Pure.
-- Rules in DESIGN.md "Awakenings" ("Unlocking awakenings").
--
-- A collection entry may carry `awoken`: how many of its current form's awakenings are unlocked, counted from
-- the start of the creature's list (Content/Creatures.lua order). It is a count, not a set of keys, because
-- some evolved forms do not start with their base form's list. `nil` means every one is unlocked: that is
-- how every creature owned before this feature loads, so no save version was needed. Profile.addCreature
-- writes 0. Evolving keeps the count, capped at the new form's list.
--
-- Two things unlock the next one: feeding an Idol of Awakening (Awoken.awaken, the Upgrades panel) and a
-- duplicate recruit (Profile.recruit). Idols drop on won runs, first clears included (Awoken.roll, one roll a run since
-- #80, on its own RNG stream, run.awakenRng), and the Candle shop and the Quartermaster sell them.
--
-- Run.shownStats and Run.member read only the unlocked part (Awoken.list), so the run snapshot, the team
-- totals and every hook in Core/Awaken.lua see what is unlocked. A run in progress keeps its snapshot.

local Awoken = {}
ns.Awoken = Awoken

local floor = math.floor

Awoken.ITEM = "idol_of_awakening"   -- the material (Content/Items.lua, kind "awakening")
Awoken.HOLD_MAX = 999                -- idols one profile can hold (a drop past it is lost; a purchase is refused)
-- #80: one roll a run, on its last floor, paid by the victory (it was 0.75 a cleared floor, and a team was fully awakened
-- in the first quarter hour). CHANCE for a main stage (a dungeon's, a zone's or an event's), CHANCE_STAGE for a lead-up
-- stage or a daily dungeon. Tuned with tools/qa/review78_economy.lua so a team is fully awakened over the main chain.
Awoken.CHANCE = 0.15
Awoken.CHANCE_STAGE = 0.06

-- The creature's full list, or an empty table.
local function fullList(key)
  local c = type(key) == "string" and ns.Creatures and ns.Creatures[key] or nil
  return c and type(c.awakenings) == "table" and c.awakenings or {}
end

-- How many awakenings the creature's form has (0 for an unknown creature).
function Awoken.max(key)
  return #fullList(key)
end

-- A clean count: an integer from 0 up, or nil (fully unlocked). Anything else reads as nil.
local function clean(n)
  n = tonumber(n)
  if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
  return math.max(0, floor(n))
end

-- How many of the entry's awakenings are unlocked: its count capped at its form's list, or the whole list.
function Awoken.count(entry)
  if type(entry) ~= "table" then return 0 end
  local max = Awoken.max(entry.key)
  local n = clean(entry.awoken)
  if n == nil then return max end
  return math.min(n, max)
end

-- Whether every awakening of the entry is unlocked.
function Awoken.full(entry)
  return Awoken.count(entry) >= Awoken.max(type(entry) == "table" and entry.key or nil)
end

-- The unlocked awakenings in list order (a fresh table, strings only), or nil when none are: the same
-- shape Awaken.copyList gives, so a creature with nothing unlocked plays like one with no awakenings.
function Awoken.list(entry)
  if type(entry) ~= "table" then return nil end
  local list, n = fullList(entry.key), Awoken.count(entry)
  local out = {}
  for i = 1, n do
    local k = list[i]
    if type(k) == "string" then out[#out + 1] = k end
  end
  return #out > 0 and out or nil
end

-- The next awakening to unlock (its key), or nil when all are.
function Awoken.nextKey(entry)
  if type(entry) ~= "table" or Awoken.full(entry) then return nil end
  return fullList(entry.key)[Awoken.count(entry) + 1]
end

-- Repairs an entry's optional count in place: nil stays nil; anything else becomes an integer in 0..#list
-- (an unknown creature keeps any count from 0 up: a newer build may know its list).
function Awoken.repair(entry)
  if type(entry) ~= "table" or entry.awoken == nil then return end
  local n = clean(entry.awoken)
  if n == nil then entry.awoken = nil return end
  if ns.Creatures and ns.Creatures[entry.key] then n = math.min(n, Awoken.max(entry.key)) end
  entry.awoken = n
end

-- Unlocks the entry's next awakening. Returns from, to, key, or nil when everything is unlocked.
-- A count of nil (full) never changes.
function Awoken.unlockOne(entry)
  local key = Awoken.nextKey(entry)
  if not key then return nil end
  local from = Awoken.count(entry)
  entry.awoken = from + 1
  return from, from + 1, key
end

-- Idols the profile holds.
function Awoken.held(profile)
  local items = type(profile) == "table" and type(profile.items) == "table" and profile.items or {}
  return math.max(0, floor(tonumber(items[Awoken.ITEM]) or 0))
end

-- Adds idols up to HOLD_MAX. Returns how many were added.
function Awoken.grant(profile, n)
  if type(profile) ~= "table" then return 0 end
  if type(profile.items) ~= "table" then profile.items = {} end
  local have = Awoken.held(profile)
  local add = math.max(0, math.min(floor(tonumber(n) or 0), Awoken.HOLD_MAX - have))
  if add > 0 then profile.items[Awoken.ITEM] = have + add end
  return add
end

-- Whether the creature can be fed an idol now: true, or false and
-- "noProfile" | "inRun" | "unknown" | "awokenMax" | "noItem".
function Awoken.canAwaken(db, uid)
  if type(db) ~= "table" or type(db.profile) ~= "table" then return false, "noProfile" end
  if db.run then return false, "inRun" end
  local e = db.profile.collection[uid]
  if not e or not ns.Creatures[e.key] then return false, "unknown" end
  if Awoken.full(e) then return false, "awokenMax" end
  if Awoken.held(db.profile) < 1 then return false, "noItem" end
  return true
end

-- Feeds one idol: the creature's next awakening unlocks. No gold. Returns true, events
-- ({ type = "awaken", uid, key, from, to, awakening, held }) or false, reason (Awoken.canAwaken).
function Awoken.awaken(db, uid)
  local ok, why = Awoken.canAwaken(db, uid)
  if not ok then return false, why end
  local p = db.profile
  local e = p.collection[uid]
  local have = Awoken.held(p) - 1
  p.items[Awoken.ITEM] = have > 0 and have or nil
  local from, to, key = Awoken.unlockOne(e)
  return true, { { type = "awaken", uid = uid, key = e.key, from = from, to = to, awakening = key, held = have } }
end

ns.Game.awaken = Awoken.awaken
ns.Game.canAwaken = Awoken.canAwaken

-- The chance a won run of this kind drops an idol.
function Awoken.chance(run)
  if type(run) == "table" and (run.stage ~= nil or (ns.Daily and ns.Daily.isDaily(run.dungeon))) then
    return Awoken.CHANCE_STAGE
  end
  return Awoken.CHANCE
end

-- Called once for each cleared floor of any run (first clears and Heroic too), on a stream of its own
-- (run.awakenRng), so it never moves combat, recruiting, material or latent numbers. The stream draws on every floor as
-- it always has; only the last floor's draw can pay (#80: one idol a run at most). Returns the item key or nil.
function Awoken.roll(run)
  if not (ns.Items and ns.Items[Awoken.ITEM]) then return nil end
  local rng = ns.RNG.new(run.awakenRng or ns.RNG.seedFrom("awakenings", ns.Util.fmtInt(run.seed or 1)))
  local x = rng:float()
  run.awakenRng = rng.state
  if (tonumber(run.floor) or 0) < (tonumber(run.floors) or 1) then return nil end
  return x < Awoken.chance(run) and Awoken.ITEM or nil
end
ns.Game.rollAwakening = Awoken.roll

-- The Candle shop's "awakening" kind: a row sells `count` idols.
ns.Shop.register("awakening", {
  describe = function(row)
    local it = ns.Items and ns.Items[row.item]
    return { name = it and it.name or tostring(row.item), icon = it and it.icon or nil,
      detail = "Unlocks one awakening." }
  end,
  have = function(db) return Awoken.held(db.profile) end,
  check = function(db, row)
    local it = ns.Items and ns.Items[row.item]
    if not it or it.kind ~= "awakening" then return false, "unknown" end
    local n = math.max(1, floor(tonumber(row.count) or 1))
    if Awoken.held(db.profile) + n > Awoken.HOLD_MAX then return false, "full" end
    return true
  end,
  grant = function(db, row)
    Awoken.grant(db.profile, math.max(1, floor(tonumber(row.count) or 1)))
  end,
})
