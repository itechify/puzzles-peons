local ADDON, ns = ...
-- #91: allies and the corrupted waters (Zul'Farrak and Maraudon). Pure.
--
-- An ally fights beside the team without being on it. Its definition is in ns.AllyDefs (Content/ZulFarrakMaraudon.lua):
--   { name, short, icon, strike = share of an enemy's max HP, crew = { { name, move }, ... }, heal = share of the
--     team's max HP, cleanse = true }
-- Two ways to have one:
--   a floor's `ally = key`        the ally fights on that floor only (Sergeant Bly's crew on the Zul'Farrak stairs)
--   run.ally = key                 the ally stays for the rest of the run. An enemy whose definition says
--                                  `redeems = key` sets it when it falls (Celebras the Cursed in Maraudon).
-- What an ally does, after every move the team survives with enemies still standing (Allies.tick, beside the song):
--   strike  the living enemy with the most HP loses `strike` of its max HP, never below 1 HP: the crew wears the trolls
--           down and leaves every kill (and every drop roll) to the team. The crew member who strikes takes turns.
--   heal    the team gains `heal` of its max HP.
-- `cleanse` (Celebras) acts once, when the ally arrives: every Poison orb on the board turns to Heal, and the corrupted
-- waters stop for the rest of the run.
--
-- The corrupted waters: a dungeon with `waters = { orbs }` (Maraudon) turns `orbs` random orbs into Poison after every
-- move, through Board.placePoison (so the board never holds more than its Poison cap), until a cleansing ally arrives.
-- A Heroic modifier "foulWaters" { orbs, lasting } sets the count, and `lasting` keeps the water foul to the end. Every other dungeon draws nothing here, so their RNG
-- streams are unchanged.

local Allies = {}
ns.Allies = Allies

local floor = math.floor

local function def(key)
  return type(key) == "string" and ns.AllyDefs and ns.AllyDefs[key] or nil
end
Allies.def = def

-- The ally key fighting now, or nil: the run's own ally first, else the current floor's.
function Allies.current(run)
  if type(run) ~= "table" then return nil end
  if def(run.ally) then return run.ally end
  local spec = ns.Stages and ns.Stages.floors(run)[run.floor]
  if type(spec) == "table" and def(spec.ally) then return spec.ally end
  return nil
end

-- How many orbs the waters turn to Poison after a move, 0 when they are clean (or the dungeon has none).
function Allies.watersOrbs(run)
  if type(run) ~= "table" then return 0 end
  local d = ns.Dungeons[run.dungeon]
  local w = d and type(d.waters) == "table" and d.waters or nil
  if not w then return 0 end
  -- Heroic "foulWaters" { orbs, lasting }: `orbs` a move in place of the dungeon's, and with `lasting` the water stays
  -- foul after a cleansing ally arrives (he still clears the board once).
  local on, m = ns.Combat.hasModifier(run, "foulWaters")
  local a = def(run.ally)
  if a and a.cleanse and not (on and m.lasting) then return 0 end
  local n = on and tonumber(m.orbs) or tonumber(w.orbs)
  return math.max(0, floor(n or 0))
end

-- After kills (moves and actives): an enemy that `redeems` an ally sets it once it has fallen. Appends
-- { type = "redeemed", enemy, ally, changed } (changed = the Poison orbs that turned to Heal). Returns true when it did.
function Allies.checkRedeem(run, events)
  if type(run) ~= "table" or type(run.enemies) ~= "table" then return false end
  for i, e in ipairs(run.enemies) do
    local d = ns.Enemies[e.key]
    local key = e.dead and d and d.redeems or nil
    if key and def(key) and run.ally ~= key then
      run.ally = key
      local changed = {}
      if def(key).cleanse and type(run.board) == "table" then changed = ns.Board.convert(run.board, "poison", "heal") end
      events[#events + 1] = { type = "redeemed", enemy = i, ally = key, changed = changed }
      return true
    end
  end
  return false
end

-- After a move the team survived with enemies still standing (Game.submitMove, beside the song): the waters, then the
-- ally. Draws from rng only for the waters.
function Allies.tick(run, rng, events)
  if type(run) ~= "table" or run.hp <= 0 or ns.Combat.alive(run) == 0 then return end
  local n = Allies.watersOrbs(run)
  if n > 0 and type(run.board) == "table" then
    local changed = ns.Board.placePoison(run.board, rng, n)
    if #changed > 0 then events[#events + 1] = { type = "watersSeep", changed = changed } end
  end
  local key = Allies.current(run)
  local a = def(key)
  if not a then return end
  if a.strike then
    local best, bestI
    for i, e in ipairs(run.enemies) do
      if not e.dead and not e.waiting and (not best or e.hp > best.hp) then best, bestI = e, i end
    end
    if best and best.hp > 1 then
      local before = best.hp
      best.hp = math.max(1, best.hp - math.max(1, floor(best.maxHp * a.strike)))
      local crew = a.crew and a.crew[(run.turn % #a.crew) + 1] or nil
      events[#events + 1] = { type = "allyStrike", ally = key, enemy = bestI, amount = before - best.hp, hp = best.hp,
        who = crew and crew.name or a.name, short = crew and crew.short or nil, move = crew and crew.move or nil }
    end
  end
  if a.heal and run.hp < run.maxHp then
    local before = run.hp
    run.hp = math.min(run.maxHp, run.hp + math.max(1, floor(run.maxHp * a.heal)))
    events[#events + 1] = { type = "allyHeal", ally = key, amount = run.hp - before, hp = run.hp }
  end
end

-- A saved run's ally: a key this build does not know is dropped (the run plays on without it).
function Allies.repair(run)
  if type(run) == "table" and run.ally ~= nil and not def(run.ally) then run.ally = nil end
end
