local ADDON, ns = ...
-- Latent awakenings (#34): the slots, the tokens and the commits that fill and empty the slots. Pure.
-- Content in Content/Latents.lua (ns.Latents, ns.LatentOrder); rules in DESIGN.md "Latent awakenings".
--
-- A collection entry may carry `latents = { key, ... }` (optional; nil = none, which is how every creature from
-- before this feature loads). Each key is a latent awakening; it takes `slots` of the creature's latent slots
-- (Latent.slots: 2 to 6 by rarity). Its token is an item: `profile.items[key]` is how many the player holds.
-- Run.member copies the list into the run snapshot (`member.latents`) and Core/Awaken.lua reads it there.

local Latent = {}
ns.Latent = Latent

local floor = math.floor

Latent.MIN_SLOTS = 2
Latent.MAX_SLOTS = 6
Latent.SLOTS_BY_RARITY = { 2, 3, 4, 6 }   -- 1 to 4 stars; an evolved 4-star form gets the full six
Latent.TOKEN_MAX = 999   -- tokens of one kind a profile can hold (a drop or a removal past it is lost; a purchase is refused)

function Latent.def(key)
  return ns.Latents and ns.Latents[key] or nil
end

-- How many slots a latent takes (an unknown key from a newer build: 1).
function Latent.size(key)
  local d = Latent.def(key)
  local n = d and floor(tonumber(d.slots) or 1) or 1
  return n >= 1 and n or 1
end

-- A creature's latent slots by rarity (Latent.SLOTS_BY_RARITY): 2, 3, 4 and 6 for 1 to 4 stars.
function Latent.slots(entry)
  local c = type(entry) == "table" and ns.Creatures[entry.key] or nil
  local r = c and floor(tonumber(c.rarity) or 1) or 1
  local n = Latent.SLOTS_BY_RARITY[math.max(1, math.min(#Latent.SLOTS_BY_RARITY, r))]
  return math.max(Latent.MIN_SLOTS, math.min(Latent.MAX_SLOTS, n))
end

-- The entry's latents in slot order (a copy; strings only).
function Latent.list(entry)
  local out = {}
  for _, k in ipairs(type(entry) == "table" and type(entry.latents) == "table" and entry.latents or {}) do
    if type(k) == "string" then out[#out + 1] = k end
  end
  return out
end

-- Slots the entry's latents fill.
function Latent.used(entry)
  local n = 0
  for _, k in ipairs(Latent.list(entry)) do n = n + Latent.size(k) end
  return n
end

-- Tokens of `key` the profile holds.
function Latent.tokens(profile, key)
  local items = type(profile) == "table" and type(profile.items) == "table" and profile.items or {}
  return math.max(0, floor(tonumber(items[key]) or 0))
end

-- Repairs an entry's optional list: strings only, nil when empty, and never more than its slots (the last ones go).
-- An unknown key (a newer build's) is kept and takes one slot; the formulas skip it.
function Latent.repair(entry)
  if entry.latents == nil then return end
  local list = Latent.list(entry)
  local cap, used, keep = Latent.slots(entry), 0, {}
  for _, k in ipairs(list) do
    local n = Latent.size(k)
    if used + n <= cap then keep[#keep + 1] = k; used = used + n end
  end
  entry.latents = #keep > 0 and keep or nil
end

local function entryOf(db, uid)
  if type(db) ~= "table" or type(db.profile) ~= "table" then return nil, "noProfile" end
  if db.run then return nil, "inRun" end
  local e = db.profile.collection[uid]
  if not e or not ns.Creatures[e.key] then return nil, "unknown" end
  return e
end

-- Whether a token of `key` can go into the creature's free slots: true, or false and
-- "noProfile" | "inRun" | "unknown" | "unknownLatent" | "noToken" | "noRoom".
function Latent.canAdd(db, uid, key)
  local e, why = entryOf(db, uid)
  if not e then return false, why end
  if not Latent.def(key) then return false, "unknownLatent" end
  if Latent.tokens(db.profile, key) < 1 then return false, "noToken" end
  if Latent.used(e) + Latent.size(key) > Latent.slots(e) then return false, "noRoom" end
  return true
end

-- Puts one token of `key` into the creature's next free slots. Returns true, events
-- ({ type = "latent", op = "add", uid, key, used, slots, tokens }) or false, reason (Latent.canAdd). Nothing changes on a refusal.
function Latent.add(db, uid, key)
  local ok, why = Latent.canAdd(db, uid, key)
  if not ok then return false, why end
  local p, e = db.profile, db.profile.collection[uid]
  p.items[key] = Latent.tokens(p, key) - 1
  if p.items[key] <= 0 then p.items[key] = nil end
  local list = Latent.list(e)
  list[#list + 1] = key
  e.latents = list
  return true, { { type = "latent", op = "add", uid = uid, key = key, used = Latent.used(e), slots = Latent.slots(e),
    tokens = Latent.tokens(p, key) } }
end

-- Takes the latent at `index` out; its token goes back to the bag (none for an unknown key). Returns true, events
-- ({ type = "latent", op = "remove", uid, key, index, used, slots, tokens }) or false, "noProfile" | "inRun" |
-- "unknown" | "noLatent".
function Latent.remove(db, uid, index)
  local e, why = entryOf(db, uid)
  if not e then return false, why end
  local list = Latent.list(e)
  local key = type(index) == "number" and list[index] or nil
  if not key then return false, "noLatent" end
  table.remove(list, index)
  e.latents = #list > 0 and list or nil
  local p = db.profile
  if Latent.def(key) then p.items[key] = math.min(Latent.TOKEN_MAX, Latent.tokens(p, key) + 1) end
  return true, { { type = "latent", op = "remove", uid = uid, key = key, index = index, used = Latent.used(e),
    slots = Latent.slots(e), tokens = Latent.tokens(p, key) } }
end

ns.Game.addLatent = Latent.add
ns.Game.removeLatent = Latent.remove

-- The Candle shop's "latent" kind: a row sells `count` tokens of `row.item`.
ns.Shop.register("latent", {
  describe = function(row)
    local d = Latent.def(row.item)
    return { name = d and d.name or tostring(row.item), icon = d and d.icon or nil, detail = ns.Describe.latentBrief(row.item) }
  end,
  have = function(db, row) return Latent.tokens(db.profile, row.item) end,
  check = function(db, row)
    if not Latent.def(row.item) then return false, "unknown" end
    local n = floor(tonumber(row.count) or 1)
    if Latent.tokens(db.profile, row.item) + n > Latent.TOKEN_MAX then return false, "full" end
    return true
  end,
  grant = function(db, row)
    local p = db.profile
    if type(p.items) ~= "table" then p.items = {} end
    p.items[row.item] = Latent.tokens(p, row.item) + math.max(1, floor(tonumber(row.count) or 1))
  end,
})
