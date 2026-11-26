local ADDON, ns = ...
-- Battle screen: the pure rules behind the turn count (#58) and the walk between floors (#59). Standard Lua only (it reads
-- the core's ns.Skills and ns.Combat and nothing of the WoW API), so tests/pace_test.lua loads it beside the core.
--
--   Pace.slotStages(events)        -> stages[slot] = { base, combo, total, leader }: a card's number before the combo
--                                     multiplier and leader skills, after the combo multiplier, and the attack total
--   Pace.comboStyle(n)             -> size, r, g, b of the n-th "N Combo!" label (bigger and hotter as n climbs)
--   Pace.bigTurn(n)                -> true on a turn of BIG_TURN+ combos (white flash and a shake)
--   Pace.stamps(team, combos, bonus, hpFrac, stages) -> { { slot, label, mult }, ... } the Leader and Helper stamps
--   Pace.bossFloors(dungeonDef)    -> set of floor numbers that have a boss
--   Pace.walkTimes(k, mode, boss)  -> { walk, alert, minimal }: seconds of the walk and of the boss alert
--   Pace.layerOffset(speed, p, width, walked) -> x offset of a parallax layer p of the way through a walk
--   Pace.countValue(from, to, p)   -> the number a count-up shows p of the way through
local BU = ns.BattleUI or {}
ns.BattleUI = BU
local Pace = {}
BU.Pace = Pace

local floor, min, max, abs = math.floor, math.min, math.max, math.abs

------------------------------------------------------------------------ the turn count (#58)

-- Every number comes from the attack events. breakdown.combo is the combo multiplier and breakdown.leader the leader and
-- helper multipliers together (after the cap); a flat follow-up hit carries neither, so it counts as x1 in both. A slot's
-- `leader` is the largest leader multiplier of its own attacks (follow-ups left out); nil when it has none.
function Pace.slotStages(events)
  local st = {}
  for _, ev in ipairs(events or {}) do
    if ev.type == "attack" and ev.slot then
      local raw = tonumber(ev.raw) or 0
      local bd = type(ev.breakdown) == "table" and ev.breakdown or {}
      local cm = tonumber(bd.combo) or 1
      local lm = tonumber(bd.leader) or 1
      if cm <= 0 then cm = 1 end
      if lm <= 0 then lm = 1 end
      local s = st[ev.slot]
      if not s then
        s = { base = 0, combo = 0, total = 0 }
        st[ev.slot] = s
      end
      s.base = s.base + raw / (cm * lm)
      s.combo = s.combo + raw / lm
      s.total = s.total + raw
      if not ev.followUp then s.leader = max(s.leader or 1, lm) end
    end
  end
  return st
end

-- The share of one attack revealed before the combo multiplier and leader skills (what a card counts up to as the combos
-- pop).
function Pace.baseOf(ev)
  local bd = type(ev.breakdown) == "table" and ev.breakdown or {}
  local cm, lm = tonumber(bd.combo) or 1, tonumber(bd.leader) or 1
  if cm <= 0 then cm = 1 end
  if lm <= 0 then lm = 1 end
  return (tonumber(ev.raw) or 0) / (cm * lm)
end

-- The n-th combo label: 22 pt gold for the first, up to 36 pt hot orange-red from the 10th.
Pace.COMBO_SIZE = { 22, 36 }
function Pace.comboStyle(n)
  local t = min(1, max(0, ((tonumber(n) or 1) - 1) / 9))
  local size = floor(Pace.COMBO_SIZE[1] + (Pace.COMBO_SIZE[2] - Pace.COMBO_SIZE[1]) * t + 0.5)
  return size, 1, 0.86 - 0.54 * t, 0.3 - 0.18 * t
end

Pace.BIG_TURN = 7
function Pace.bigTurn(n) return (tonumber(n) or 0) >= Pace.BIG_TURN end

-- The Leader and Helper stamps. The event log carries the two skills' multiplier together (breakdown.leader), so the split
-- is worked out here from the team before the move (team[1] leads; the helper is the member flagged `helper`), the move's
-- combos (+ banked bonus combos) and the HP fraction before the move, with the core's own Skills.leaderAtk. It is then
-- checked against every attack: when leader part x helper part is not the event's multiplier for some member (the x8 cap,
-- or anything the split cannot see), one stamp on the leader carries the combined multiplier instead. No stamp when no attack had a multiplier above x1.
-- The labels are presentation only; the card numbers always race to the event totals.
local EPS = 1e-6
function Pace.stamps(team, combos, bonus, hpFrac, stages)
  local out = {}
  stages = stages or {}
  local top = 1
  for _, s in pairs(stages) do
    if s.leader and s.leader > top then top = s.leader end
  end
  if top <= 1 + EPS then return out end
  local combined = { { slot = 1, label = "Leader", mult = top } }
  local Skills, Combat, Leaders = ns.Skills, ns.Combat, ns.Leaders or {}
  if type(team) ~= "table" or not (Skills and Combat and Skills.leaderAtk and Skills.helperOf and Combat.summarize) then
    return combined
  end
  local lead = team[1]
  local helper, helperSlot = Skills.helperOf(team)
  local ld = type(lead) == "table" and Leaders[lead.leader] or nil
  local hd = helper and Leaders[helper.leader] or nil
  local ok, summary = pcall(Combat.summarize, combos or {})
  if not ok or type(summary) ~= "table" then return combined end
  summary.total = summary.total + (tonumber(bonus) or 0)
  summary.hpFraction = hpFrac
  local cap = Skills.LEADER_ATK_CAP or 8
  local bestL, bestH = 1, 1
  for slot, m in pairs(team) do
    local s = stages[slot]
    if type(m) == "table" and s and s.leader then
      local okL, pl = true, 1
      local okH, ph = true, 1
      if ld then okL, pl = pcall(Skills.leaderAtk, { ld }, m, summary) end
      if hd then okH, ph = pcall(Skills.leaderAtk, { hd }, m, summary) end
      if not (okL and okH and type(pl) == "number" and type(ph) == "number") then return combined end
      -- Past the cap the two stamps would promise more than the numbers show: one combined stamp then.
      if pl * ph > cap + EPS then return combined end
      if abs(pl * ph - s.leader) > EPS * max(1, s.leader) then return combined end
      if pl > bestL then bestL = pl end
      if ph > bestH then bestH = ph end
    end
  end
  if ld and bestL > 1 + EPS then out[#out + 1] = { slot = 1, label = "Leader", mult = bestL } end
  if hd and helperSlot and bestH > 1 + EPS then out[#out + 1] = { slot = helperSlot, label = "Helper", mult = bestH } end
  if #out == 0 then return combined end
  return out
end

-- A count-up: fast at first, easing into the final number (cubic out).
function Pace.countValue(from, to, p)
  p = min(1, max(0, p or 1))
  local e = 1 - (1 - p) * (1 - p) * (1 - p)
  return from + (to - from) * e
end

------------------------------------------------------------------------ the walk between floors (#59)

-- Floors that open with a boss. The Downs' gong floor plays its own arrival.
function Pace.bossFloors(def)
  local set = {}
  for i, f in ipairs(type(def) == "table" and def.floors or {}) do
    if type(f) == "table" and (f.boss or f.bossPool) and not f.gong and not f.summon and not f.waves and not f.statues then
      set[i] = true -- #91: not the Mallet's or the stairs' waves; #92: a Ring challenger counts, the statue circle does not
    end
  end
  return set
end

-- Seconds at full animation: the layers scroll for WALK, the alert holds for ALERT. k is the animation factor (full 1,
-- reduced 0.6, minimal 0.15). The minimal setting keeps a short scroll and shortens the alert to a brief flash.
Pace.WALK, Pace.ALERT, Pace.FLASH = 1.5, 2.6, 0.35
function Pace.walkTimes(k, mode, boss)
  k = tonumber(k) or 1
  if mode == "minimal" then
    return { walk = 0.25, alert = boss and Pace.FLASH or 0, minimal = true }
  end
  return { walk = Pace.WALK * k, alert = boss and Pace.ALERT * k or 0, minimal = false }
end

-- One walk moves the floor layer (speed 1) one stage width; a layer of speed s moves s times that. Ease in and out.
Pace.WALK_DISTANCE = 400
local function easeInOut(p)
  p = min(1, max(0, p))
  if p < 0.5 then return 2 * p * p end
  return 1 - 2 * (1 - p) * (1 - p)
end
Pace.easeInOut = easeInOut

-- The left edge of the first of a layer's side-by-side copies: always in (-width, 0], so the copies cover the stage.
-- walked = walks already done, so the scenery carries on from where the last walk left it.
function Pace.layerOffset(speed, p, width, walked)
  local w = max(1, tonumber(width) or 1)
  local d = (tonumber(speed) or 1) * Pace.WALK_DISTANCE * ((tonumber(walked) or 0) + easeInOut(p or 0))
  local x = -(d % w)
  if x <= -w then x = x + w end
  return x
end
