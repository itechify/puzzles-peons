local ADDON, ns = ...
-- ns.UI.Data: supplies and goals (Revision 3).
local Theme = ns.Theme
local max = math.max
local min = math.min
local floor = math.floor
local D = ns.UI.Data
local fmtInt = ns.Util.fmtInt


------------------------------------------------------------------------ supplies and goals (Revision 3)
-- As with Revision 2: a core without these functions gives nil / empty answers and the screens hide the feature.

local SUPPLY_REASONS = {
  unknown = "That supply does not exist.",
  badCount = "That is not an amount you can buy.",
  gold = "Not enough gold.",
  full = "Your bag can't hold any more of that supply.",
  badLoadout = "That is not a list of supplies.",
  tooMany = "You can bring only so many supplies on a run.",
  notOwned = "You have none of that supply left in your bag. Buy one first.",
}

local SHORT_NAMES = {
  minor_healing_potion = "Heal Potion",
  elixir_of_the_mongoose = "Mongoose",
  swiftness_potion = "Swiftness",
  purification_draught = "Purification",
}

-- How to use a supply, for every tooltip that names one.
D.SUPPLY_HOW = "Costs no turn. Use it from the battle screen, once."
D.SUPPLY_BACK = "A supply you don't use comes back to your bag after the run."

-- true when this core sells supplies at all.
function D.suppliesOn()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.buySupply and Game.setLoadout and db and db.profile) then return false end
  return type(ns.Supplies) == "table" and next(ns.Supplies) ~= nil
end

-- How many supplies a run can bring.
function D.loadoutMax()
  return ns.Profile.loadoutMax(D.profile())
end

-- "Heal 30% of max HP." for a supply key ("" when unknown).
function D.supplyText(key)
  local def = type(ns.Supplies) == "table" and ns.Supplies[key] or nil
  if type(def) ~= "table" then return "" end
  if type(def.desc) == "string" and def.desc ~= "" then return def.desc end
  local Describe = ns.Describe
  if Describe and Describe.supply then
    local ok, text = pcall(Describe.supply, key)
    if ok and type(text) == "string" then
      -- The core's line starts with the name ("Frost Oil: Delay all enemies by 1 turn.").
      local name = tostring(def.name or "")
      if name ~= "" and text:sub(1, #name + 2) == name .. ": " then text = text:sub(#name + 3) end
      return text
    end
  end
  return ""
end

-- { key, name, icon, cost, text } for a supply key, or nil when this build does not know it.
function D.supply(key)
  local def = type(key) == "string" and type(ns.Supplies) == "table" and ns.Supplies[key] or nil
  if type(def) ~= "table" then return nil end
  return { key = key, name = def.name or key, shortName = SHORT_NAMES[key], icon = def.icon or Theme.Icon("supplies"),
    cost = max(0, floor(tonumber(def.cost) or 0)), text = D.supplyText(key) }
end

-- How many of a supply the bag holds.
function D.bagCount(key)
  local p = D.profile()
  local bag = p and p.bag
  local n = type(bag) == "table" and tonumber(bag[key]) or 0
  if not n or n < 0 then return 0 end
  return floor(n)
end

-- The supplies picked for the next run: a dense list of known keys, at most D.loadoutMax() long.
-- The loadout is a preference: a key can be listed while the bag holds none of it (see D.loadoutSlots).
function D.loadout()
  local p = D.profile()
  local list = p and p.loadout
  local out = {}
  if type(list) ~= "table" then return out end
  local cap = D.loadoutMax()
  for i = 1, cap + 4 do
    local key = list[i]
    if type(key) == "string" and D.supply(key) and #out < cap then out[#out + 1] = key end
  end
  return out
end

-- The loadout slot by slot: { { key, name, icon, text, stocked } | false }, D.loadoutMax() entries.
-- stocked = the bag holds one for this slot (two slots with the same key need two in the bag): the run
-- brings only what is stocked.
function D.loadoutSlots()
  local list = D.loadout()
  local used, out = {}, {}
  for i = 1, D.loadoutMax() do
    local key = list[i]
    local s = key and D.supply(key) or nil
    if s then
      used[key] = (used[key] or 0) + 1
      s.stocked = D.bagCount(key) >= used[key]
      out[i] = s
    else
      out[i] = false
    end
  end
  return out
end

-- The shop's rows in the content's order: { { key, name, icon, cost, text, count, packed, free, afford } }.
-- count = in the bag, packed = times it is in the loadout, free = in the bag and not yet packed.
function D.supplies()
  local out = {}
  if type(ns.Supplies) ~= "table" then return out end
  local order = {}
  if type(ns.SupplyOrder) == "table" then
    for _, key in ipairs(ns.SupplyOrder) do
      if type(key) == "string" and ns.Supplies[key] then order[#order + 1] = key end
    end
  end
  if #order == 0 then
    for key, def in pairs(ns.Supplies) do
      if type(key) == "string" and type(def) == "table" then order[#order + 1] = key end
    end
    table.sort(order, function(a, b)
      local ca, cb = tonumber(ns.Supplies[a].cost) or 0, tonumber(ns.Supplies[b].cost) or 0
      if ca ~= cb then return ca < cb end
      return a < b
    end)
  end
  local packed = {}
  for _, key in ipairs(D.loadout()) do packed[key] = (packed[key] or 0) + 1 end
  local gold = D.gold()
  for _, key in ipairs(order) do
    local s = D.supply(key)
    if s then
      s.count = D.bagCount(key)
      s.packed = packed[key] or 0
      s.free = max(0, s.count - s.packed)
      s.afford = gold >= s.cost
      out[#out + 1] = s
    end
  end
  return out
end

-- Buys one of a supply. Returns true, or false and a sentence.
function D.buySupply(key)
  local ok, reason = D.game("buySupply", key, 1)
  if ok then return true end
  return false, SUPPLY_REASONS[reason] or D.reason(reason)
end

-- Sets the loadout to `list` (keys; holes are closed up). Returns true, or false and a sentence.
function D.setLoadout(list)
  local dense = {}
  for i = 1, D.loadoutMax() + 4 do
    if type(list[i]) == "string" then dense[#dense + 1] = list[i] end
  end
  local ok, reason = D.game("setLoadout", dense)
  if ok then return true end
  return false, SUPPLY_REASONS[reason] or D.reason(reason)
end

-- Tooltip for a supply: title, body. `s` is a D.supply / D.supplies / D.loadoutSlots entry.
function D.supplyTooltip(s, extra)
  local body = {}
  if s.text and s.text ~= "" then body[#body + 1] = s.text end
  body[#body + 1] = { D.SUPPLY_HOW, "goldBright" }
  body[#body + 1] = { D.SUPPLY_BACK, "dim" }
  if s.cost and s.cost > 0 then
    body[#body + 1] = { "Costs " .. ns.Util.fmtThousands(s.cost) .. " gold. In your bag: " .. fmtInt(D.bagCount(s.key)) .. ".", "gold" }
  end
  if extra then
    body[#body + 1] = " "
    body[#body + 1] = extra
  end
  return s.name, body
end

-- "Bringing: Frost Oil, Swiftness Potion." for the Start button's tooltip (only what the bag really holds),
-- and a colour key. nil when this core has no supplies.
function D.loadoutLine()
  if not D.suppliesOn() then return nil end
  local names, missing = {}, 0
  for _, s in ipairs(D.loadoutSlots()) do
    if s and s.stocked then names[#names + 1] = s.name elseif s then missing = missing + 1 end
  end
  if #names == 0 then
    if missing > 0 then return "Bringing no supplies: the ones you picked have run out.", "warn" end
    return "Bringing no supplies. The Supplies button sells potions for the fight.", "dim"
  end
  return "Bringing: " .. table.concat(names, ", ") .. ".", "good"
end

-- The one thing to do next, from the core: { kind, text, target, key, medal, unlocks, contract, gold }, or
-- nil (no such core, nothing to say, or a kind this build does not know). kind "none" still carries a
-- line (the collection count) once every other goal is met.
-- #81: every kind Core/Goals.lua can give (train, awaken, draw, daily, rank are new); a kind not listed here is dropped,
-- so a source added to Goals.ORDER with a new kind needs a line here and in Home/Next.lua.
D.GOAL_KINDS = { evolve = true, gold = true, dungeon = true, medal = true, contract = true, none = true, rank = true,
  train = true, awaken = true, draw = true, daily = true,
  limitBreak = true, plus = true, -- wave 8: #83's sinks at the cap (Goals "atCap", Game.capSinks)
  replay = true, -- wave 8: the "behind" goal (Goals "replay": a cleared stage to replay for XP; a click starts it)
  heroic = true, tournament = true } -- #99: after the chain (Goals "heroic", "tournament")
function D.nextGoal()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.nextGoal and db and db.profile) then return nil end
  local ok, g = pcall(Game.nextGoal, db, D.clock and D.clock() or nil)
  if not ok or type(g) ~= "table" or not D.GOAL_KINDS[g.kind] then return nil end
  if type(g.text) ~= "string" or g.text == "" then return nil end
  return { kind = g.kind, text = g.text, target = g.target, key = g.key, medal = g.medal, unlocks = g.unlocks,
    contract = g.contract, gold = tonumber(g.gold), ready = g.ready, dungeon = g.dungeon, heroic = g.heroic,
    stage = g.stage, rank = g.rank, source = g.source, cap = tonumber(g.cap),
    into = g.into, build = g.build, wins = tonumber(g.wins), team = tonumber(g.team), teamNamed = g.teamNamed, -- #99
    daily = g.daily } -- #107: a replay goal on today's daily
end

-- The advice for hard content (Shadowfang, Heroic faces) when the team's leader is not an evolved form, or
-- nil (no core support, no leader, or an evolved leader): { leaderName, evolvesTo, toName, needs, needsGold,
-- readyUid, readyName }. readyUid/readyName = a creature that can evolve right now (D.evolveReady).
function D.leaderNote()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.leaderEvolution and db and db.profile) then return nil end
  local ok, lead = pcall(Game.leaderEvolution, db)
  if not ok or type(lead) ~= "table" or lead.evolved then return nil end
  local note = { leaderName = D.name(lead.key), evolvesTo = lead.evolvesTo }
  if lead.evolvesTo then
    note.toName = D.name(lead.evolvesTo)
    note.needs, note.needsGold = D.evolveNeeds(lead.key)
  end
  note.readyUid, note.readyName = D.evolveReady()
  return note
end

-- Tooltip lines for D.leaderNote: why, and what to do about it.
function D.leaderNoteLines(note)
  local lines = { "Shadowfang Keep and the Heroic dungeons are tuned for an evolved leader with a helper." }
  if note.readyName then
    lines[#lines + 1] = { note.readyName .. " can evolve now. Click to open Team.", "good" }
  elseif note.evolvesTo then
    lines[#lines + 1] = { note.leaderName .. " evolves into " .. note.toName .. ". " .. (note.needs or "") ..
      (note.needsGold and (" + " .. note.needsGold) or "") .. ".", "goldBright" }
  else
    lines[#lines + 1] = { note.leaderName .. " has no further form. Lead with a creature that has evolved, or evolve one on the Team screen.", "dim" }
  end
  return lines
end

-- The first creature that can evolve right now (team first, then the collection in its display order):
-- uid, name. nil when there is none.
function D.evolveReady()
  local p = D.profile()
  if not p or type(p.collection) ~= "table" or not (ns.Progression and ns.Progression.canEvolve) then return nil end
  local seen = {}
  local function ready(entry)
    if not entry or seen[entry.uid] then return false end
    seen[entry.uid] = true
    local def = D.def(entry.key)
    if not (def and def.evolvesTo) then return false end
    local ok, can = pcall(ns.Progression.canEvolve, p, entry)
    return ok and can and true or false
  end
  local team = D.team()
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    if ready(entry) then return entry.uid, D.name(entry.key) end
  end
  for _, entry in ipairs(D.collection()) do
    if ready(entry) then return entry.uid, D.name(entry.key) end
  end
  return nil
end

-- A medal's goal without its small print: "Win in 10 turns or fewer", "No Fire creatures".
-- brief = also cut at the first colon ("No healers").
function D.medalGoal(desc, brief)
  local text = tostring(desc or ""):gsub("%s*%b()", "")
  if brief then text = text:gsub("%s*:.*$", "") end
  return text
end

-- One line for a medal this run did not earn: "Swift: 10 turns or fewer (you took 13)",
-- "Restricted: No Fire creatures (you brought Geomancer)". `m` is a D.result().medalsMissed entry.
-- won = false (the run was lost): the goal as something still to do, "Swift: win in 10 turns or fewer",
-- "Restricted: No Fire creatures (your team qualifies)"; a lost run's turn count is not a time to beat.
function D.medalMissedText(m, won)
  local text = m.name .. ": "
  if m.id == "swift" and type(m.need) == "number" then
    if won == false then return text .. "win in " .. fmtInt(m.need) .. " turns or fewer" end
    text = text .. fmtInt(m.need) .. " turns or fewer"
    -- A continued run never earns Swift, however fast it was.
    if m.continued then return text .. " and no continue" end
    if type(m.got) == "number" then text = text .. " (you took " .. fmtInt(m.got) .. ")" end
    return text
  end
  if m.id == "heroic" then
    local goal = D.medalGoal(m.desc)
    if goal == "" then goal = "Win the Heroic version" end
    return text .. goal:sub(1, 1):lower() .. goal:sub(2)
  end
  -- With a note after it the rule is given in brief ("No healers"); its tooltip has it in full.
  local noted = type(m.got) == "table" and (#m.got > 0 or (won == false and m.id == "restricted"))
  text = text .. D.medalGoal(m.desc, noted)
  if won == false and m.id == "restricted" and type(m.got) == "table" and #m.got == 0 then
    return text .. " (your team qualifies)"
  end
  if type(m.got) == "table" and #m.got > 0 then
    local names, counts = {}, {}
    for _, name in ipairs(m.got) do
      if type(name) == "string" then
        if not counts[name] then names[#names + 1] = name end
        counts[name] = (counts[name] or 0) + 1
      end
    end
    local shown = {}
    for i = 1, min(2, #names) do shown[i] = names[i] end
    local list = table.concat(shown, ", ")
    if #names > 2 then list = list .. " and " .. fmtInt(#names - 2) .. " more" end
    if list ~= "" then text = text .. " (you brought " .. list .. ")" end
  end
  return text
end

