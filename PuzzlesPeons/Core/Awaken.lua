local ADDON, ns = ...
-- Awakenings (#5): counting a team's awakenings and the hooks the formulas read. Pure.
-- Data in Content/Awakenings.lua (ns.Awakenings, ns.AwakeningOrder); rules in DESIGN.md "Awakenings".
--
-- A run member carries its own list (`member.awakenings = { key, ... }`, copied from the creature at the
-- run's start; nil = none, which is how a run from before awakenings plays). Every hook below gives
-- exactly 1 (or 0) for a team with no awakenings, so such a team deals and takes today's numbers.
--
-- Awaken.totals(run) is the one place that decides which awakenings are active this turn: every member's,
-- unless `run.status.awokenBind` (an enemy's Awoken Bind, #17) has turns left, when there are none.
-- Stat awakenings are part of the run snapshot (Run.member) and Skill Boost acts once at the start, so
-- an Awoken Bind turns off the per-turn effects only (orbs, combos, time).
-- To add a kind (#6 shapes, #7 resists and killers): data in Content/Awakenings.lua, and a hook here
-- that reads Awaken.totals / Awaken.memberCount, called from the formula it changes.

local Awaken = {}
ns.Awaken = Awaken

local EMPTY = {}

function Awaken.def(key)
  return ns.Awakenings and ns.Awakenings[key] or nil
end

-- The keys in evaluation order: ns.AwakeningOrder, then any other known key sorted (deterministic).
-- Cached per content table (the formulas call this for every combo the sim's bot tries).
local cache = { defs = nil, order = nil, list = nil }
function Awaken.order()
  if cache.list and cache.defs == ns.Awakenings and cache.order == ns.AwakeningOrder then return cache.list end
  local out, seen = {}, {}
  for _, k in ipairs(ns.AwakeningOrder or EMPTY) do
    if Awaken.def(k) and not seen[k] then out[#out + 1] = k; seen[k] = true end
  end
  local rest = {}
  for k in pairs(ns.Awakenings or EMPTY) do if not seen[k] then rest[#rest + 1] = k end end
  table.sort(rest)
  for _, k in ipairs(rest) do out[#out + 1] = k end
  cache.defs, cache.order, cache.list = ns.Awakenings, ns.AwakeningOrder, out
  return out
end

-- Drops the cached order (tests that add or remove awakening defs at run time).
function Awaken.resetCache() cache.list = nil end

-- A member's (or a creature def's) own list, or nil.
local function listOf(m)
  if type(m) == "table" and type(m.awakenings) == "table" then return m.awakenings end
  return nil
end

-- { [key] = copies } of one member or creature def. Unknown keys are counted too (a newer build's key in
-- an old client's run): every hook reads only the keys it knows.
function Awaken.counts(m)
  local out = {}
  for _, k in ipairs(listOf(m) or EMPTY) do
    if type(k) == "string" then out[k] = (out[k] or 0) + 1 end
  end
  return out
end

-- Whether the run's awakenings are switched off this turn (Awoken Bind, #17).
function Awaken.suppressed(run)
  local st = type(run) == "table" and run.status or nil
  local b = type(st) == "table" and st.awokenBind or nil
  return type(b) == "table" and (tonumber(b.turns) or 0) > 0
end

-- { [key] = copies } over a list of members (bound members count: binds stop attacks, not awakenings).
function Awaken.teamCounts(team)
  local out = {}
  if type(team) ~= "table" then return out end
  for _, m in ipairs(team) do
    for k, n in pairs(Awaken.counts(m)) do out[k] = (out[k] or 0) + n end
  end
  return out
end

-- The run's active awakenings: { [key] = copies } over the whole team, or {} under an Awoken Bind.
-- Accepts a run or a run-like table ({ team = members, status = {...} }).
function Awaken.totals(run)
  if type(run) ~= "table" or Awaken.suppressed(run) then return {} end
  return Awaken.teamCounts(run.team)
end

-- Copies of `key` a member carries, respecting an Awoken Bind on the run.
function Awaken.memberCount(run, member, key)
  if Awaken.suppressed(run) then return 0 end
  return Awaken.counts(member)[key] or 0
end

------------------------------------------------------------------------ hooks

-- Multiplier on one combo of `orb` with `count` orbs (orb awakenings, team-wide). 1 with none.
function Awaken.orbMult(totals, orb, count)
  local m = 1
  if type(totals) ~= "table" then return m end
  for _, k in ipairs(Awaken.order()) do
    local n = totals[k]
    if n and n > 0 then
      local a = Awaken.def(k)
      if a.kind == "orb" and a.orb == orb then
        local pct = (a.big and count >= a.big) and (a.bigPct or a.pct or 0) or (a.pct or 0)
        m = m * (1 + pct * n)
      end
    end
  end
  return m
end

-- Multiplier on all of one member's attacks this turn (self awakenings that read the turn: Enhanced Combos).
-- Returns mult, fired (list of keys that applied).
function Awaken.memberMult(run, member, summary)
  local m, fired = 1, nil
  if Awaken.suppressed(run) then return m, fired end
  local own = Awaken.counts(member)
  for _, k in ipairs(Awaken.order()) do
    local n = own[k]
    if n and n > 0 then
      local a = Awaken.def(k)
      if a.kind == "combos" and type(summary) == "table" and (summary.total or 0) >= (a.n or 7) then
        m = m * ((a.mult or 1) ^ n)
        fired = fired or {}
        fired[#fired + 1] = k
      end
    end
  end
  return m, fired
end

-- Seconds of move time the awakenings add (team-wide). 0 with none.
function Awaken.moveTime(totals)
  local t = 0
  if type(totals) ~= "table" then return t end
  for _, k in ipairs(Awaken.order()) do
    local n = totals[k]
    local a = n and Awaken.def(k)
    if a and a.kind == "time" then t = t + (a.seconds or 0) * n end
  end
  return t
end

-- Turns every active starts more charged (team-wide Skill Boost). 0 with none.
function Awaken.skillBoost(totals)
  local turns = 0
  if type(totals) ~= "table" then return turns end
  for _, k in ipairs(Awaken.order()) do
    local n = totals[k]
    local a = n and Awaken.def(k)
    if a and a.kind == "skillBoost" then turns = turns + (a.turns or 0) * n end
  end
  return turns
end

-- A creature's own stat multipliers: hp, atk, rcv (each 1 with none). `src` = a creature def or member.
function Awaken.statMults(src)
  local mult = { hp = 1, atk = 1, rcv = 1 }
  local own = Awaken.counts(src)
  for _, k in ipairs(Awaken.order()) do
    local n = own[k]
    local a = n and Awaken.def(k)
    if a and a.kind == "stat" and mult[a.stat] then mult[a.stat] = mult[a.stat] * (1 + (a.pct or 0) * n) end
  end
  return mult.hp, mult.atk, mult.rcv
end

-- Stats with the creature's stat awakenings: { hp, atk, rcv } integers. A stat no awakening touches is
-- returned exactly as given.
function Awaken.applyStats(src, s)
  local hm, am, rm = Awaken.statMults(src)
  local function f(v, m)
    if m == 1 or type(v) ~= "number" then return v end
    return math.floor(v * m + 0.5)
  end
  return { hp = f(s.hp, hm), atk = f(s.atk, am), rcv = f(s.rcv, rm) }
end

-- A list of awakening keys copied for a run snapshot: strings only, nil when empty.
function Awaken.copyList(list)
  if type(list) ~= "table" then return nil end
  local out = {}
  for _, k in ipairs(list) do
    if type(k) == "string" then out[#out + 1] = k end
  end
  return #out > 0 and out or nil
end
