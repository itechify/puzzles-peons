local ADDON, ns = ...
-- #92: floor-local counters. These live in the run and travel in the event log.
local Endgame = {}
ns.TempleDepths = Endgame

function Endgame.start(run, spec)
  run.endgame = nil
  if spec.statues or spec.blood or spec.moira then run.endgame = { step = 0 } end
end

function Endgame.repair(run, spec)
  if spec.statues or spec.blood or spec.moira then
    local step = type(run.endgame) == "table" and tonumber(run.endgame.step) or 0
    local cap = spec.statues and #spec.statues
      or spec.blood and (run.heroic and spec.blood.heroicCap or spec.blood.cap)
      or (run.heroic and spec.moira.heroicTurns or spec.moira.turns)
    run.endgame = { step = step and step >= 0 and step <= cap and math.floor(step) or 0 }
  else
    run.endgame = nil
  end
end

function Endgame.awaitingStatues(run, spec)
  return spec.statues and run.endgame.step < #spec.statues
end

function Endgame.priorityMatch(run)
  if not run.endgame then return nil end
  local spec = ns.Stages.floors(run)[run.floor]
  if spec.statues then return spec.statues[run.endgame.step + 1] end
  if spec.blood then
    local cap = run.heroic and spec.blood.heroicCap or spec.blood.cap
    if run.endgame.step == cap - 1 then return "heal" end
  end
end

local function hasMatch(combos, kind)
  for _, combo in ipairs(combos) do if combo.type == kind then return true end end
  return false
end

local function update(run, step, events, cue)
  run.endgame.step = step
  events[#events + 1] = { type = "endgameClock", step = step, cue = cue }
end

function Endgame.statues(run, spec, combos, events)
  if not (combos and Endgame.awaitingStatues(run, spec)) then return false end
  local nextStep = run.endgame.step + 1
  if not hasMatch(combos, spec.statues[nextStep]) then return false end
  update(run, nextStep, events, spec.statues[nextStep])
  return nextStep == #spec.statues
end

-- Resolve after damage (including active damage) so a finishing blow on the last turn still saves Moira.
function Endgame.moira(run, events, moved)
  if not run.endgame then return end
  local spec = ns.Stages.floors(run)[run.floor].moira
  if not spec then return end
  local emperor, moira = run.enemies[1], run.enemies[2]
  if not moira or not moira.waiting then return end
  if emperor.dead then
    moira.waiting, moira.dead, moira.hp = nil, true, 0
    events[#events + 1] = { type = "moiraLeaves", enemy = 2 }
    return
  end
  if not moved then return end
  local step = run.endgame.step + 1
  update(run, step, events)
  local deadline = run.heroic and spec.heroicTurns or spec.turns
  if step < deadline then return end
  moira.waiting, moira.arrived = nil, run.turn
  local before = emperor.hp
  emperor.hp = math.min(emperor.maxHp, before + math.floor(emperor.maxHp * 0.22))
  events[#events + 1] = { type = "enemyEnters", enemy = 2, intent = ns.Util.deepCopy(moira.intent), cd = moira.cd,
    emperorHp = emperor.hp, restored = emperor.hp - before }
end

-- Heal matches empty the counter even at full HP. A full counter lands one extra attack and leaves Hakkar's intent intact.
function Endgame.blood(run, combos, rng, events)
  if not run.endgame then return end
  local spec = ns.Stages.floors(run)[run.floor].blood
  local boss = run.enemies[1]
  if not spec or boss.dead then return end
  local cap = run.heroic and spec.heroicCap or spec.cap
  local step = hasMatch(combos, "heal") and 0 or run.endgame.step + 1
  local burst = step >= cap
  update(run, burst and 0 or step, events)
  if not burst then return end
  local intent, override, fresh = boss.intent, boss.override, boss.fresh
  boss.override = "temple_blood_burst"
  boss.intent = ns.Combat.makeIntent(run, boss, rng)
  ns.Combat.enemyAct(run, 1, rng, events)
  boss.intent, boss.override, boss.fresh = intent, override, fresh
end
