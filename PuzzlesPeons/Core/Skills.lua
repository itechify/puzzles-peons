local ADDON, ns = ...
-- Leader skill evaluation and active skill effects. Pure.
-- Reads ns.Leaders / ns.Actives at call time. Mutates only the run passed in.

local Skills = {}
ns.Skills = Skills

local floor = math.floor

------------------------------------------------------------------------ leader skills
-- Two leader skills apply: the slot-1 leader's and the slot-5 helper's (the member flagged
-- `helper = true` by Run.members). Their multipliers multiply. Every function below takes `defs`:
-- a list of leader defs (Skills.leaderDefs), a single def, or nil.

-- The helper member of a team list, or nil. Never the leader itself.
function Skills.helperOf(team)
  if type(team) ~= "table" then return nil end
  for i = 2, #team do
    local m = team[i]
    if type(m) == "table" and m.helper then return m, i end
  end
  return nil
end

-- Leader defs of a team list (leader first, then the helper).
function Skills.teamLeaderDefs(team)
  local defs = {}
  local Leaders = ns.Leaders or {}
  local leader = type(team) == "table" and team[1] or nil
  if type(leader) == "table" and Leaders[leader.leader] then defs[#defs + 1] = Leaders[leader.leader] end
  local helper = Skills.helperOf(team)
  if helper and Leaders[helper.leader] then defs[#defs + 1] = Leaders[helper.leader] end
  return defs
end

function Skills.leaderDefs(run)
  return Skills.teamLeaderDefs(run and run.team)
end

-- The slot-1 leader's def only (kept for callers that describe one skill).
function Skills.leaderDef(run)
  local leader = run.team and run.team[1]
  return leader and ns.Leaders and ns.Leaders[leader.leader] or nil
end

-- The board size the slot-1 LEADER grants the run (effect `boardSize = "7x6"`, #48): cols, rows, or nil for the default 6x5.
-- Only the leader counts, not the slot-5 helper: the helper's leader skill still multiplies like any other, but a helper
-- could otherwise switch a strong leader onto the bigger board, which the leaders that grant it are priced against (they
-- carry weaker multipliers). An effect that names a size a run may not have (Run.isBoardSize) grants nothing.
function Skills.boardSizeOf(team)
  local leader = type(team) == "table" and team[1] or nil
  local def = type(leader) == "table" and ns.Leaders and ns.Leaders[leader.leader] or nil
  for _, e in ipairs(def and def.effects or {}) do
    if e.kind == "boardSize" then
      local c, r = tostring(e.size or ""):match("^(%d+)x(%d+)$")
      c, r = tonumber(c), tonumber(r)
      if c and r and ns.Run and ns.Run.isBoardSize(c, r) then return c, r end
    end
  end
  return nil
end

-- Normalizes defs (nil | def | {def, ...}) into a list.
local function asList(defs)
  if defs == nil then return {} end
  if defs.effects then return { defs } end
  return defs
end

-- Every leader effect of every def, in order.
local function eachEffect(defs)
  local list = asList(defs)
  local d, k = 1, 0
  return function()
    while list[d] do
      k = k + 1
      local e = list[d].effects and list[d].effects[k]
      if e then return e end
      d, k = d + 1, 0
    end
    return nil
  end
end
Skills.eachEffect = eachEffect

-- Does a leader/buff effect apply to this member? (family / families / attr filters; none = everyone)
-- A member may have a second family (`family2`, Gnomeregan: the Gnome Tinker is a Peon and a Gnome);
-- a family filter matches either one.
local function inFamily(member, f)
  return member.family == f or (member.family2 ~= nil and member.family2 == f)
end
Skills.inFamily = inFamily

function Skills.matches(effect, member)
  if effect.family and not inFamily(member, effect.family) then return false end
  if effect.families then
    local ok = false
    for _, f in ipairs(effect.families) do if inFamily(member, f) then ok = true end end
    if not ok then return false end
  end
  if effect.attr and member.attr ~= effect.attr and member.sub ~= effect.attr then return false end
  return true
end

-- Static multipliers: atk, hp, rcv for a member under the leader defs.
function Skills.staticMults(defs, member)
  local atk, hp, rcv = 1, 1, 1
  for e in eachEffect(defs) do
    if e.kind == "stat" and Skills.matches(e, member) then
      atk = atk * (e.atk or 1)
      hp = hp * (e.hp or 1)
      rcv = rcv * (e.rcv or 1)
    end
  end
  return atk, hp, rcv
end

local CONDITIONAL = { combos = true, bigMatch = true, rainbow = true, attrsAll = true, multiCombo = true, rows = true, connected = true, shape = true, hpAbove = true, hpBelow = true }
Skills.CONDITIONAL = CONDITIONAL

-- The multiplier of one conditional effect for a turn summary (base when the condition fails).
-- `scaled` = the value before `max`, for effects that step up (combos, rainbow).
function Skills.condValue(e, summary)
  local k = e.kind
  if k == "combos" then
    if summary.total >= e.n then
      local m = e.atk + (e.step or 0) * (summary.total - e.n)
      if e.max and m > e.max then m = e.max end
      return m, true
    end
  elseif k == "bigMatch" then
    local biggest = e.attr and (summary.maxByType[e.attr] or 0) or summary.maxCount
    if biggest >= e.n then return e.atk, true end
  elseif k == "rainbow" then
    if summary.distinct >= e.n then
      local m = e.atk + (e.step or 0) * (summary.distinct - e.n)
      if e.max and m > e.max then m = e.max end
      return m, true
    end
  elseif k == "attrsAll" then
    local all = true
    for _, t in ipairs(e.attrs or {}) do
      if not summary.byType[t] then all = false end
    end
    if all then return e.atk, true end
  elseif k == "rows" then
    if ((summary.rows or {})[e.attr] or 0) >= e.n then return e.atk or 1, true end
  elseif k == "connected" then
    if (summary.maxByType[e.attr] or 0) >= e.n then return e.atk or 1, true end
  elseif k == "shape" then
    if ((summary.shapes or {})[e.attr] or {})[e.shape] then return e.atk or 1, true end
  elseif k == "hpAbove" or k == "hpBelow" then
    local hp = summary.hpFraction
    if hp and ((k == "hpAbove" and hp > e.pct) or (k == "hpBelow" and hp < e.pct)) then
      return e.atk or 1, true
    end
  elseif k == "multiCombo" then
    -- Revision 5: n+ separate combos of one attribute this turn (cascades count).
    local list = summary.byType[e.attr]
    if list and #list >= e.n then return e.atk, true end
  end
  return e.base or 1, false
end

-- Conditional ATK multiplier for a member given the turn summary (see Combat.summarize).
-- Returns the conditional ATK multiplier for this member, and whether any condition was actually met
-- (a leader's always-on `base` tier does not count as met).
function Skills.condAtkMult(defs, member, summary)
  local mult, fired = 1, false
  for e in eachEffect(defs) do
    if CONDITIONAL[e.kind] then
      local filtered = { family = e.family, families = e.families, attr = e.forAttr }
      if Skills.matches(filtered, member) then
        local m, met = Skills.condValue(e, summary)
        mult = mult * (e.atk and m or 1)
        if met then fired = true end
      end
    end
  end
  return mult, fired
end

-- The stacked leader and helper ATK multiplier never exceeds this. Contracts (Revision 2) let one save
-- own every creature line, so some lead/helper pairs would stack past it (Work Complete x4 with
-- You No Take Candle x2.5 on a Fire Peon reaches x10); the cap keeps the x6-8 design target.
Skills.LEADER_ATK_CAP = 8

-- A member's leader ATK multiplier for a turn: static x conditional, capped at LEADER_ATK_CAP.
-- Returns mult, condMult (uncapped conditional part), fired (a condition was met).
function Skills.leaderAtk(defs, member, summary)
  local staticAtk = Skills.staticMults(defs, member)
  local condAtk, fired = Skills.condAtkMult(defs, member, summary)
  local m = staticAtk * condAtk
  if m > Skills.LEADER_ATK_CAP then m = Skills.LEADER_ATK_CAP end
  return m, condAtk, fired
end

-- Which leader conditions does this summary meet? List of { def, effect, met } for the UI
-- ("Frost + Nature: x2.5"). Pure.
function Skills.conditions(defs, summary)
  local out = {}
  for _, def in ipairs(asList(defs)) do
    for _, e in ipairs(def.effects) do
      if CONDITIONAL[e.kind] then
        local m, met = Skills.condValue(e, summary)
        out[#out + 1] = { leader = def.key, effect = e, met = met, mult = m }
      end
    end
  end
  return out
end

local function sumKind(defs, kind, field)
  local total = 0
  for e in eachEffect(defs) do
    if e.kind == kind then total = total + (e[field] or 0) end
  end
  return total
end

function Skills.leaderMoveTime(defs) return sumKind(defs, "moveTime", "seconds") end

function Skills.damageReduction(defs, summary)
  local keep = 1
  for e in eachEffect(defs) do
    if e.kind == "damageReduction" then keep = keep * (1 - e.pct) end
    if (e.kind == "hpAbove" or e.kind == "hpBelow") and e.reduce then
      local _, met = Skills.condValue(e, summary or {})
      keep = keep * (1 - (met and e.reduce or (e.base or 0)))
    end
  end
  return 1 - keep
end

function Skills.healMult(defs)
  local m = 1
  for e in eachEffect(defs) do
    if e.kind == "healMult" then m = m * e.mult end
  end
  return m
end

-- Active buffs (run.status.buffs) that apply to this member.
function Skills.buffMult(run, member)
  local m = 1
  local buffs = run.status and run.status.buffs
  if buffs then
    for _, b in ipairs(buffs) do
      if Skills.matches(b, member) then m = m * (b.atkMult or 1) end
    end
  end
  return m
end

------------------------------------------------------------------------ actives

-- Does this active have a haste effect?
function Skills.hasHaste(activeKey)
  local a = ns.Actives and ns.Actives[activeKey]
  for _, e in ipairs(a and a.effects or {}) do
    if e.kind == "haste" then return true end
  end
  return false
end

-- Can `slot` use its active right now? Returns ok, reason.
function Skills.canUse(run, slot)
  local m = run.team and run.team[slot]
  if not m then return false, "noMember" end
  if not m.active or not (ns.Actives and ns.Actives[m.active]) then return false, "noActive" end
  if (m.bound or 0) > 0 then return false, "bound" end
  if (m.cd or 0) > 0 then return false, "cooldown" end
  -- Revision 5: an active that only hits (strike, gravity) is refused while no enemy can be hit (every
  -- living enemy is phased), so it is not spent for nothing.
  local onlyHits = true
  for _, e in ipairs(ns.Actives[m.active].effects or {}) do
    if e.kind ~= "strike" and e.kind ~= "gravity" then onlyHits = false end
  end
  if onlyHits and ns.Combat.currentTarget(run) == nil then return false, "noTarget" end
  -- A haste-only active is refused while no other member has anything to charge, so it is not spent for nothing.
  local onlyHaste = #(ns.Actives[m.active].effects or {}) > 0
  for _, e in ipairs(ns.Actives[m.active].effects or {}) do
    if e.kind ~= "haste" then onlyHaste = false end
  end
  if onlyHaste then
    local any = false
    for _, o in ipairs(run.team) do
      if o ~= m and (o.cd or 0) > 0 and not Skills.hasHaste(o.active) then any = true end
    end
    if not any then return false, "nothingToCharge" end
  end
  for _, e in ipairs(ns.Actives[m.active].effects or {}) do
    if e.kind == "makeRow" or e.kind == "makeCol" then
      local axis = e.kind == "makeRow" and "row" or "col"
      local cells = ns.Board.lineCells(run.board, axis, e[axis])
      local covered = #cells > 0
      for _, cell in ipairs(cells) do if not ns.Board.flooded(run.board, cell) then covered = false; break end end
      if covered then return false, "lineCovered" end
    end
  end
  return true
end

local function asSet(from)
  if type(from) == "table" then
    local s = {}
    for _, t in ipairs(from) do s[t] = true end
    return s
  end
  return nil
end

-- Applies one effect. Returns the effect record for the event log; may append enemyDefeated
-- events to `after`.
local function applyEffect(run, member, e, rng, after)
  local Board, Combat = ns.Board, ns.Combat
  local k = e.kind
  if k == "convert" then
    local changed
    local set = asSet(e.from)
    if set then
      changed = {}
      for i = 1, Board.size(run.board) do
        local t = run.board.cells[i]
        if t and set[t] and t ~= e.to then
          Board.setType(run.board, i, e.to) -- a converted bomb loses its fuse
          changed[#changed + 1] = i
        end
      end
    else
      changed = Board.convert(run.board, e.from, e.to)
    end
    return { kind = "convert", from = e.from, to = e.to, changed = changed }
  elseif k == "spawn" then
    local changed = Board.convertRandom(run.board, rng, e.n, e.type)
    return { kind = "spawn", to = e.type, changed = changed }
  elseif k == "delay" then
    local list = {}
    for i, en in ipairs(run.enemies) do
      if not en.dead and not en.waiting then -- #85: a waiting enemy is not counting down yet
        en.cd = en.cd + e.turns
        list[#list + 1] = { enemy = i, cd = en.cd }
      end
    end
    return { kind = "delay", turns = e.turns, enemies = list }
  elseif k == "shield" then
    local cur = run.status.shield
    if not cur or cur.reduce <= e.reduce then
      run.status.shield = { reduce = e.reduce, turns = math.max(e.turns, cur and cur.turns or 0) }
    end
    return { kind = "shield", reduce = run.status.shield.reduce, turns = run.status.shield.turns }
  elseif k == "heal" or k == "healPct" then
    local amount
    if k == "heal" then amount = floor(run.rcv * e.rcvMult) else amount = floor(run.maxHp * e.pct) end
    local before = run.hp
    run.hp = math.min(run.maxHp, run.hp + amount)
    return { kind = "heal", amount = run.hp - before, hp = run.hp }
  elseif k == "cure" then
    local cured = run.status.poison ~= nil
    run.status.poison = nil
    return { kind = "cure", cured = cured }
  elseif k == "cleanse" then
    local changed = Board.convert(run.board, "blight", "heal")
    -- Poison orbs turn to Heal too. With none on the board `changed` is exactly the Blight list as before.
    local poison = Board.convert(run.board, "poison", "heal")
    if #poison > 0 then
      for _, i in ipairs(poison) do changed[#changed + 1] = i end
      table.sort(changed)
    end
    local cured = run.status.poison ~= nil
    run.status.poison = nil
    return { kind = "cleanse", to = "heal", changed = changed, cured = cured }
  elseif k == "buff" then
    run.status.buffs = run.status.buffs or {}
    local b = { attr = e.attr, family = e.family, atkMult = e.atkMult, turns = e.turns }
    table.insert(run.status.buffs, b)
    return { kind = "buff", attr = e.attr, family = e.family, atkMult = e.atkMult, turns = e.turns }
  elseif k == "moveTime" then
    local cur = run.status.moveBonus
    if not cur or cur.seconds <= e.seconds then
      run.status.moveBonus = { seconds = e.seconds, turns = math.max(e.turns, cur and cur.turns or 0) }
    end
    return { kind = "moveTime", seconds = e.seconds, turns = e.turns }
  elseif k == "gravity" then
    local targets = {}
    for i, en in ipairs(run.enemies) do
      if Combat.targetable(en) then -- a phased enemy (Revision 5) cannot be hit
        local t = Combat.finishHit(run, i, math.max(1, floor(en.hp * e.pct)))
        targets[#targets + 1] = t
        if en.hp <= 0 then t.killed = true; Combat.defeatEnemy(run, i, rng, after) end
      end
    end
    return { kind = "gravity", pct = e.pct, targets = targets }
  elseif k == "strike" then
    local attr = e.attr or member.attr
    local i = Combat.currentTarget(run)
    local targets = {}
    if i then
      local t = Combat.hitEnemy(run, i, member.atk * e.atkMult, attr, nil)
      targets[1] = t
      if t.killed then Combat.defeatEnemy(run, i, rng, after) end
    end
    return { kind = "strike", attr = attr, targets = targets }
  elseif k == "reroll" then
    Board.reroll(run.board, rng)
    return { kind = "reroll", board = Board.serialize(run.board) }
  elseif k == "drain" then
    -- Rising Water: every flooded cell is dry again. No RNG.
    return { kind = "drain", cells = Board.drain(run.board) }
  elseif k == "unlock" then
    -- Locked orbs: every lock comes off (the orbs stay). No RNG.
    return { kind = "unlock", cells = Board.unlockAll(run.board) }
  elseif k == "defuse" then
    -- Volatile Bombs: every bomb becomes `to` (default Fire) and its fuse goes. No RNG.
    local to = e.to or "fire"
    return { kind = "defuse", to = to, changed = Board.convert(run.board, "bomb", to) }
  elseif k == "boardChange" then
    -- Every orb becomes one of e.types; no ready match unless e.matches. Draws from rng.
    local changed = Board.changeAll(run.board, rng, e.types, { matches = e.matches })
    return { kind = "boardChange", types = e.types, changed = changed, board = Board.serialize(run.board) }
  elseif k == "makeRow" or k == "makeCol" then
    local line = k == "makeRow" and "row" or "col"
    local changed, cells = Board.makeLine(run.board, line, e[line], e.type)
    return { kind = k, to = e.type, changed = changed, cells = cells }
  elseif k == "haste" then
    -- Charges every OTHER member's active by e.turns (never below 0). The user's own cooldown is untouched, and
    -- so is the cooldown of any member whose own active is a haste, so two of them can never loop in one turn.
    local cds, changed = {}, {}
    for slot, m in ipairs(run.team) do
      if m ~= member and (m.cd or 0) > 0 and not Skills.hasHaste(m.active) then
        local cd = math.max(0, m.cd - e.turns)
        if cd ~= m.cd then changed[#changed + 1] = slot end
        m.cd = cd
      end
      cds[slot] = m.cd or 0
    end
    return { kind = "haste", turns = e.turns, cds = cds, changed = changed }
  elseif k == "addCombos" then
    -- Banked on the status: the next move that makes a combo adds it to the combo count (Game.submitMove).
    local total = floor((tonumber(run.status.bonusCombos) or 0) + e.n)
    run.status.bonusCombos = total
    return { kind = "addCombos", n = e.n, total = total }
  elseif k == "enhance" then
    -- Enhanced orbs: every orb of `of` (a type or a list; no RNG), else n random orbs (one shuffle).
    local cells
    if e.of ~= nil then cells = Board.enhanceType(run.board, e.of)
    else cells = Board.enhanceRandom(run.board, rng, e.n or 0) end
    return { kind = "enhance", of = e.of, n = e.n, cells = cells }
  elseif k == "attributeChange" then
    -- The team (or only the user, target = "self") attacks as `attr` for `turns` moves. The same member state as the
    -- enemy action (member.attributeChange = {original, turns}, Combat.attributeChange), so it ticks, expires and
    -- repairs the same way, and the true original survives a change on top of a change. A member that already
    -- is `attr` with no change running is left alone.
    local slots = {}
    for slot, m in ipairs(run.team) do
      if (e.target ~= "self" or m == member) and (m.attr ~= e.attr or m.attributeChange) then slots[#slots + 1] = slot end
    end
    Combat.attributeChange(run, slots, e.attr, e.turns, "active")
    return { kind = "attributeChange", attr = e.attr, turns = e.turns, slots = slots, target = e.target, source = "active" }
  elseif k == "noSkyfall" then
    -- For e.turns moves, orbs that fall from the sky never make a match (Board.resolve avoidMatches).
    local cur = run.status.noSkyfall
    run.status.noSkyfall = { turns = math.max(e.turns, cur and tonumber(cur.turns) or 0) }
    return { kind = "noSkyfall", turns = run.status.noSkyfall.turns }
  end
  return { kind = k }
end

-- Applies a list of effect specs (an active's or a supply's) in order. member (optional) is the
-- user, for `strike` (no member: strike uses ATK 0). Returns effects (list of records) and `after`
-- (enemyDefeated events).
function Skills.applyEffects(run, specs, rng, member)
  local effects, after = {}, {}
  member = member or { atk = 0 }
  for _, e in ipairs(specs or {}) do
    effects[#effects + 1] = applyEffect(run, member, e, rng, after)
  end
  return effects, after
end

-- Uses the active of `slot`: applies its effects, resets the cooldown.
-- Returns effects (list of records) and `after` (enemyDefeated events). Call Skills.canUse first.
function Skills.useActive(run, slot, rng)
  local member = run.team[slot]
  local def = ns.Actives[member.active]
  local effects, after = Skills.applyEffects(run, def.effects, rng, member)
  member.cd = member.cdMax
  return effects, after
end
