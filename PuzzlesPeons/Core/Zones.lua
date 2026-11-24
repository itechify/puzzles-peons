local ADDON, ns = ...
-- Zones (#70): Classic zones as optional stage chains beside the dungeon chain. Pure.
--
-- THE CONTRACT. A zone is an ordinary entry in ns.Dungeons with:
--   kind = "zone"                    what makes it a zone (Home groups by it; nothing else registers a zone)
--   continent = "eastern" | "kalimdor"
--   opensAfter = <chain dungeon key> the main-stage clear that opens it: the last chain dungeon whose recommended
--                                    level is below the zone's first stage (tests/zones_test.lua checks it)
--   stages = { lead-up stages..., { main = true, name = <the last sub-zone> } }   as #64's (Core/Stages.lua)
--   floors, rewards (no trophy), recommended (the last stage's level), blurb, art = { background, icon }
-- and never `unlock`, `openedBy`, `medals`, `heroic`, `hard` or `ranked`. A zone is not in ns.DungeonOrder, so the
-- chain, its Feats, bounties, the "Next:" line, the adventurers' frontier and the chain's sim rows never see it; the
-- places that do list zones (Home, the Book, the contract picker's drop list, the draw pool) ask Zones.order().
-- The zone files (Content/Zones.lua and any later one) only add entries; this module finds them by `kind`.
--
-- Opening: a zone is open once `opensAfter` has a main-stage clear (Zones.isOpen, which Profile.isUnlocked asks). Nothing
-- is written or granted; that first clear's result names the zones it opened (Game.finishRun). A zone opens nothing.
-- Candles: each stage's first clear pays Stages.FIRST_CLEAR_CANDLES like a lead-up stage, and the zone's last stage
-- pays Zones.CLEAR_CANDLES more for the zone (instead of a dungeon's first-clear 3). No medals, no Heroic.

local Zones = {}
ns.Zones = Zones

Zones.KIND = "zone"
Zones.CONTINENTS = { eastern = "Eastern Kingdoms", kalimdor = "Kalimdor" }
-- What the zone's own first clear adds to its last stage's stage Candle.
Zones.CLEAR_CANDLES = 1

local function def(key)
  local d = type(key) == "string" and ns.Dungeons and ns.Dungeons[key] or nil
  return type(d) == "table" and d or nil
end

-- Is this dungeon key a zone?
function Zones.isZone(key)
  local d = def(key)
  return d ~= nil and d.kind == Zones.KIND
end

-- Every zone key, in level order: by recommended level, then the content's `order`, then key. Each zone's `key` is set
-- here (the zone files load after Content/Dungeons.lua's own key pass).
function Zones.order()
  local out = {}
  for key, d in pairs(ns.Dungeons or {}) do
    if type(d) == "table" and d.kind == Zones.KIND then
      d.key = d.key or key
      out[#out + 1] = key
    end
  end
  table.sort(out, function(a, b)
    local da, db = ns.Dungeons[a], ns.Dungeons[b]
    local ra, rb = tonumber(da.recommended) or 0, tonumber(db.recommended) or 0
    if ra ~= rb then return ra < rb end
    local oa, ob = tonumber(da.order) or 0, tonumber(db.order) or 0
    if oa ~= ob then return oa < ob end
    return a < b
  end)
  return out
end

-- The chain dungeons, then the zones: every dungeon a player can find on Home (the dailies stay apart).
function Zones.listed()
  local out = {}
  for _, k in ipairs(ns.DungeonOrder or {}) do out[#out + 1] = k end
  for _, k in ipairs(Zones.order()) do out[#out + 1] = k end
  return out
end

-- A sort rank for lists that mix dungeons and zones (the Book): a chain dungeon's `order`, then the zones after every
-- chain dungeon in Zones.order().
function Zones.rank(key)
  local d = def(key)
  if not d then return 999 end
  if d.kind ~= Zones.KIND then return tonumber(d.order) or 99 end
  for i, k in ipairs(Zones.order()) do
    if k == key then return 100 + i end
  end
  return 199
end

-- The chain dungeon whose main-stage clear opens this zone, or nil.
function Zones.opener(key)
  local d = def(key)
  if not (d and d.kind == Zones.KIND) or type(d.opensAfter) ~= "string" then return nil end
  return def(d.opensAfter) and d.opensAfter or nil
end

-- The zones a main-stage clear of `dungeonKey` opens, in Zones.order().
function Zones.openedBy(dungeonKey)
  local out = {}
  for _, k in ipairs(Zones.order()) do
    if Zones.opener(k) == dungeonKey then out[#out + 1] = k end
  end
  return out
end

-- Is this zone open for the profile? Open once its opener has a main-stage clear. It is read, never written: a save
-- from before the zones, or a profile set up by hand, finds its zones open without a migration, and nothing is
-- granted. (A stored `unlocked` flag also opens it, for set-ups such as the sim's.)
function Zones.isOpen(p, key)
  if not Zones.isZone(key) or type(p) ~= "table" or type(p.dungeons) ~= "table" then return false end
  local own = p.dungeons[key]
  if type(own) == "table" and own.unlocked == true then return true end
  local by = p.dungeons[Zones.opener(key) or ""]
  return type(by) == "table" and (tonumber(by.clears) or 0) >= 1
end

-- What the zone's last stage pays on its first clear: its stage Candle and the zone's.
function Zones.finalCandles()
  return (ns.Stages and ns.Stages.FIRST_CLEAR_CANDLES or 1) + Zones.CLEAR_CANDLES
end

-- The one-time Candles a zone holds: one per stage, plus the zone's own.
function Zones.candles(key)
  if not Zones.isZone(key) then return 0 end
  local n = #ns.Stages.list(key)
  return (n - 1) * ns.Stages.FIRST_CLEAR_CANDLES + Zones.finalCandles()
end

-- Every zone's one-time Candles together (DESIGN.md's total, tests/stages_test.lua).
function Zones.oneTimeCandles()
  local n = 0
  for _, k in ipairs(Zones.order()) do n = n + Zones.candles(k) end
  return n
end

-- The levels a zone spans: its first stage's recommended level and its last's.
function Zones.band(key)
  local list = ns.Stages.list(key)
  if #list == 0 then return nil end
  return tonumber(list[1].recommended) or 1, tonumber(list[#list].recommended) or 1
end

-- The name of a zone's last stage (the sub-zone its main stage is), or nil for a dungeon or a stage named like the zone.
function Zones.finalName(key)
  if not Zones.isZone(key) then return nil end
  local s = ns.Stages.main(key)
  if s and s.name and s.name ~= ns.Dungeons[key].name then return s.name end
  return nil
end
