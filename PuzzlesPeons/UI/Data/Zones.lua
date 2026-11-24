local ADDON, ns = ...
-- ns.UI.Data: zones (#70) and the Home list's sections. The core's rules are in Core/Zones.lua; this file reads them for
-- the screens. Home groups its list by kind ("Dungeons" for the chain, "Zones" for the zones) once a zone is open; until
-- then the list is the chain alone, as before.
local D = ns.UI.Data
local fmtInt = ns.Util.fmtInt

local function Z() return ns.Zones end

-- Is this dungeon key a zone?
function D.isZone(key)
  local zones = Z()
  return zones ~= nil and key ~= nil and zones.isZone(key) or false
end

-- The name of a zone's last stage ("Mo'grosh Stronghold"), or nil (a dungeon, or a core without zones).
function D.zoneFinalName(key)
  local zones = Z()
  return zones and zones.finalName and zones.finalName(key) or nil
end

-- "+1 Candle" (a lead-up stage) or "+2 Candles" (a zone's last stage) for a stage's first clear; nil for a dungeon's
-- main stage (its first clear pays its own amount, not shown on the card) or a core without Candles.
function D.stageFirstCandles(key, stage)
  local Describe = ns.Describe
  if not (Describe and Describe.candles and ns.Economy and ns.Stages) then return nil end
  if type(stage) ~= "table" or not stage.main then return D.stageCandles() end
  if not D.isZone(key) then return nil end
  return Describe.candles(Z().finalCandles())
end

------------------------------------------------------------------------ Home sections

-- The settings key that remembers a section folded (a presentation preference, like the other settings).
local FOLD = { dungeon = "foldDungeons", zone = "foldZones" }
local TITLE = { dungeon = "Dungeons", zone = "Zones" }
local ICON = { dungeon = "Interface\\Icons\\Achievement_Dungeon_ClassicDungeonMaster", zone = "Interface\\Icons\\INV_Misc_Map_01" }

function D.sectionFolded(id)
  return FOLD[id] ~= nil and D.setting(FOLD[id]) == true
end

function D.setSectionFolded(id, folded)
  if FOLD[id] then D.setSetting(FOLD[id], folded and true or nil) end
end

-- The dungeon keys of a section, in list order.
local function sectionKeys(id)
  local out = {}
  if id == "zone" then
    for _, k in ipairs(Z() and Z().order() or {}) do out[#out + 1] = k end
  else
    for _, def in ipairs(D.dungeons()) do out[#out + 1] = D.dungeonKey(def) end
  end
  return out
end

-- Does Home group its list? Once any zone is open (a new player's list is the chain alone).
function D.homeGrouped()
  if not Z() then return false end
  for _, k in ipairs(Z().order()) do
    if D.dungeonState(k).unlocked then return true end
  end
  return false
end

-- One section for its header: { section = id, title, icon, folded, entries = { { key, name, icon, state } }, total,
-- cleared, open (open and not cleared yet), locked, summary }. state: "cleared" | "open" | "locked".
function D.homeSection(id)
  local s = { section = id, title = TITLE[id] or id, icon = ICON[id], folded = D.sectionFolded(id), entries = {},
    total = 0, cleared = 0, open = 0, locked = 0 }
  for _, key in ipairs(sectionKeys(id)) do
    local def = D.dungeon(key)
    local st = D.dungeonState(key)
    local state = (not st.unlocked) and "locked" or (st.clears > 0 and "cleared" or "open")
    s.entries[#s.entries + 1] = { key = key, name = def and def.name or key, icon = D.dungeonIcon(def), state = state,
      unlockedBy = st.unlockedBy }
    s.total = s.total + 1
    s[state] = s[state] + 1
  end
  local parts = {}
  if s.cleared > 0 then parts[#parts + 1] = fmtInt(s.cleared) .. " cleared" end
  if s.open > 0 then parts[#parts + 1] = fmtInt(s.open) .. " to play" end
  if s.locked > 0 then parts[#parts + 1] = fmtInt(s.locked) .. " locked" end
  local lead = id == "zone" and "Side trips beside the chain" or "The main chain"
  s.summary = lead .. (#parts > 0 and (": " .. table.concat(parts, ", ") .. ".") or ".")
  return s
end

-- The Home list's items, top to bottom: the chain's dungeon defs alone until a zone is open; then a "Dungeons" header,
-- its cards unless folded, a "Zones" header and its cards unless folded. A header item is the D.homeSection table.
function D.homeList()
  local chain = D.dungeons()
  if not D.homeGrouped() then return chain end
  local out = {}
  for _, id in ipairs({ "dungeon", "zone" }) do
    local s = D.homeSection(id)
    out[#out + 1] = s
    if not s.folded then
      for _, key in ipairs(sectionKeys(id)) do
        local def = D.dungeon(key)
        if def then out[#out + 1] = def end
      end
    end
  end
  return out
end

-- The section a dungeon key's card is listed under: "zone" or "dungeon".
function D.sectionOf(key)
  return D.isZone(key) and "zone" or "dungeon"
end
