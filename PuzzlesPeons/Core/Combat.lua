local ADDON, ns = ...
-- Combat rules: damage and healing formulas, statuses, enemy intents and enemy actions. Pure.
-- Functions take a run (or a hand-built run-like table in tests) and mutate it; events are appended
-- to the `events` list passed in. Content is read at call time.
--
-- Turn summary (Combat.summarize): { total, distinct, maxCount, maxByType = {type=n},
--   byType = {type = {counts...}}, orbs = {type = orbs matched},
--   rows = {type = full horizontal rows}, shapes = {type = {shape = true}},
--   plus = {type = {[k] = enhanced orbs in byType[type][k]}} (only when a combo had enhanced orbs),
--   plusOrbs = {type = enhanced orbs matched} (likewise),
--   comboShape = {type = {[k] = shape of byType[type][k]}} (only when a combo had a shape, Board.shapeOf) }
-- `distinct` counts attributes (Fire, Frost, Nature, Holy, Shadow): Heal, Blight, Bomb and Poison never count.
-- A bomb or Poison match is a combo like any other (it raises the combo count and multiplier) but never
-- counts toward `maxCount` (big-match leader skills), like Blight.

local Combat = {}
ns.Combat = Combat

local floor = math.floor

Combat.ENRAGE_MULT = 1.5
Combat.MIN_MOVE_TIME = 2
-- Every player starts each move with the same 6 s (#118: the pace is not a setting, so scores compare fairly).
Combat.BASE_MOVE_TIME = 6
Combat.ATTRS = { fire = true, frost = true, nature = true, holy = true, shadow = true }

------------------------------------------------------------------------ heroic modifiers (Revision 4)

-- The run's heroic modifier ({ key, name, text, ...params }, copied from the dungeon at run start) or nil.
-- Tolerates nil and hand-built runs.
function Combat.modifier(run)
  if type(run) == "table" and run.heroic == true and type(run.modifier) == "table" then return run.modifier end
  return nil
end

-- Whether the run has the modifier `key`; also returns the modifier.
function Combat.hasModifier(run, key)
  local m = Combat.modifier(run)
  if m and m.key == key then return true, m end
  return false, nil
end

-- Skyfall weights for Board.resolve: nil (the Board defaults, so the RNG stream of a normal run is
-- unchanged) unless the run has "blightSkyfall" or "fallout" (Gnomeregan), which add Blight at `weight`
-- x a normal orb. "scorched" makes Heal orbs fall at `heal` x their normal rate.
function Combat.skyfallWeights(run)
  local m = Combat.modifier(run)
  if not m or (m.key ~= "blightSkyfall" and m.key ~= "scorched" and m.key ~= "fallout") then return nil end
  local w = {}
  for k, v in pairs(ns.Board.DEFAULT_WEIGHTS) do w[k] = v end
  if m.key == "blightSkyfall" or m.key == "fallout" then w.blight = tonumber(m.weight) or 0.6 end
  if m.key == "scorched" then w.heal = (w.heal or 1) * (tonumber(m.heal) or 0.5) end
  return w
end

-- Enhanced skyfall (the hook for "Enhanced <Attribute> Orbs" awakenings, issue #5): { [type] = chance } that an orb
-- of that type falls in enhanced, or nil. Game.submitMove hands it to Board.resolve (opts.plusChance), which draws one
-- extra rng:chance per refilled orb only when its type's chance is above 0 (see Board.refill). Nothing provides a
-- chance yet, so this returns nil and every RNG stream is unchanged. Fill it from the team here.
function Combat.plusSkyfall(run)
  return nil
end

-- An enemy countdown as set at spawn or on reset: "restless" makes it `cd` lower, minimum 1.
function Combat.countdown(run, cd)
  local on, m = Combat.hasModifier(run, "restless")
  if on and type(cd) == "number" then return math.max(1, cd - (tonumber(m.cd) or 1)) end
  return cd
end

-- "bloodmoon" (Revision 5, Shadowfang Heroic): every enemy enrages (Combat.ENRAGE_MULT) the first time
-- it drops below `below` (default 0.5) of its max HP. Run.floorEnemies calls this at spawn; an enemy
-- that already enrages from a threshold keeps its own. No RNG.
function Combat.applyBloodmoon(run, e)
  local on, m = Combat.hasModifier(run, "bloodmoon")
  if not on or type(e) ~= "table" then return end
  e.thresholds = e.thresholds or {}
  for _, th in ipairs(e.thresholds) do
    if th.enrage then return end
  end
  e.thresholds[#e.thresholds + 1] = { below = tonumber(m.below) or 0.5, enrage = true }
end

------------------------------------------------------------------------ formulas

function Combat.summarize(combos)
  local s = { total = 0, distinct = 0, maxCount = 0, maxByType = {}, byType = {}, orbs = {}, rows = {}, shapes = {} }
  for _, c in ipairs(combos) do
    s.total = s.total + 1
    local t = c.type
    s.rows[t] = (s.rows[t] or 0) + (c.fullRows or (c.fullRow and 1 or 0))
    s.shapes[t] = s.shapes[t] or {}
    if c.shape then s.shapes[t][c.shape] = true end
    if not s.byType[t] then
      s.byType[t] = {}
      if Combat.ATTRS[t] then s.distinct = s.distinct + 1 end
    end
    table.insert(s.byType[t], c.count)
    -- Enhanced orbs (combo.plus, Board.findCombos): kept beside byType, by the same index. Absent on a turn
    -- without them, so the summary has exactly its old shape.
    if (c.plus or 0) > 0 then
      s.plus = s.plus or {}
      s.plus[t] = s.plus[t] or {}
      s.plus[t][#s.byType[t]] = c.plus
      s.plusOrbs = s.plusOrbs or {}
      s.plusOrbs[t] = (s.plusOrbs[t] or 0) + c.plus
    end
    -- The shape of each combo by the same index (#6: L-Shape Heal reads which Heal combo is the L).
    if c.shape then
      s.comboShape = s.comboShape or {}
      s.comboShape[t] = s.comboShape[t] or {}
      s.comboShape[t][#s.byType[t]] = c.shape
    end
    s.orbs[t] = (s.orbs[t] or 0) + c.count
    if c.count > (s.maxByType[t] or 0) then s.maxByType[t] = c.count end
    if t ~= "blight" and t ~= "bomb" and t ~= "poison" and c.count > s.maxCount then s.maxCount = c.count end
  end
  return s
end

-- 1 + 0.25 x (combos - 1)
function Combat.comboMult(total)
  if total <= 1 then return 1 end
  return 1 + 0.25 * (total - 1)
end

-- ATK x (1 + 0.25 x (orbs - 3))
function Combat.orbFactor(count)
  return 1 + 0.25 * (count - 3)
end

-- Enhanced orbs: each enhanced orb in a combo adds PLUS_PCT to that combo's orb factor (P&D's plus orbs).
Combat.PLUS_PCT = 0.06
function Combat.plusMult(n)
  n = tonumber(n) or 0
  if n <= 0 then return 1 end
  return 1 + Combat.PLUS_PCT * n
end

-- The weight of one combo in its type's total: its orb factor, times the enhanced-orb bonus when it has any
-- (a combo without enhanced orbs is never multiplied, so its number is exactly what it always was).
function Combat.comboFactor(count, plus)
  local f = Combat.orbFactor(count)
  if plus and plus > 0 then f = f * Combat.plusMult(plus) end
  return f
end

-- Sum of combo factors and the mass flag for one type's combos. Each combo is its orb factor with its enhanced
-- orbs (#8), times its orb awakenings (#5, `aw` = ns.Awaken.totals; x1 exactly with none). Also returns the sum
-- without awakenings, so the caller can report what they added.
-- opts (#6, optional): four = "only" | "skip" sums only the combos of exactly 4 orbs, or every other one (Two-Pronged
-- Attack splits them into an attack of their own); lMult multiplies each combo whose shape is "L" (L-Shape Heal).
-- Without opts every combo counts exactly as before.
local function attrFactor(summary, attr, aw, opts)
  local list = summary.byType[attr]
  if not list then return 0, false, 0 end
  local plus = summary.plus and summary.plus[attr]
  local shapes = opts and opts.lMult and summary.comboShape and summary.comboShape[attr]
  local four = opts and opts.four
  local f, mass, plain = 0, false, 0
  local Awaken = ns.Awaken
  for k, n in ipairs(list) do
    if not four or ((four == "only") == (n == 4)) then
      local of = Combat.comboFactor(n, plus and plus[k])
      plain = plain + of
      local cf = of * (aw and Awaken.orbMult(aw, attr, n) or 1)
      if shapes and shapes[k] == "L" then cf = cf * opts.lMult end
      f = f + cf
      if n >= 5 then mass = true end
    end
  end
  return f, mass, plain
end

-- The awakening part of one attack, for the UI: the orb awakenings' share of the factor times the member's
-- own multiplier. nil when it is x1.
local function awakenPart(f, plain, own)
  local x = (plain > 0 and f / plain or 1) * own
  if math.abs(x - 1) < 1e-9 then return nil end
  return x
end

-- The attacks of the turn, before targets: { {slot, attr, raw, mass, sub}, ... } in slot order,
-- main attack then sub attack. Bound members do not attack. Pure (does not mutate the run).
-- Awakenings (#5): orb awakenings scale each combo, Enhanced Combos the member; neither counts toward the
-- leader cap. breakdown.awaken is their part of the attack (nil when none applied).
function Combat.planAttacks(run, summary)
  summary = ns.Util.copy(summary)
  summary.hpFraction = run.maxHp and run.maxHp > 0 and run.hp / run.maxHp or nil
  local plan = {}
  local Skills, Awaken = ns.Skills, ns.Awaken
  local def = Skills.leaderDefs(run)
  local comboMult = Combat.comboMult(summary.total)
  local aw = Awaken.totals(run)
  for slot = 1, #run.team do
    local m = run.team[slot]
    if m and (m.bound or 0) <= 0 then
      local leaderAtk, condAtk, fired = Skills.leaderAtk(def, m, summary)
      local buff = Skills.buffMult(run, m)
      local own, awFired = Awaken.memberMult(run, m, summary)
      -- Order (#5 with #13-#16): combo x leader (capped) x active buffs x awakenings x (1 - ATK down). All are
      -- multipliers, so the order fixes only the documentation and the float rounding.
      local mult = comboMult * leaderAtk * buff * own * (1 - ((run.status or {}).atkDown and run.status.atkDown.reduce or 0))
      -- What multiplied this attack, for the UI ("x1.75 combo, Leader x2"). leader = all leader/helper
      -- multipliers together (after Skills.LEADER_ATK_CAP).
      local function breakdown(awaken)
        return { combo = comboMult, leader = leaderAtk, cond = condAtk, buff = buff, fired = fired,
          awaken = awaken, awakenFired = awaken and awFired or nil }
      end
      -- Shapes and killers (#6, #7): nil / x1 for a member and team without them, so its numbers are unchanged.
      -- Two-Pronged Attack: the main colour's 4-orb combos leave the main attack and hit apart, single-target, x four.
      -- Row awakenings: every attack of a colour x its rows. Void Piercer: a box of the main colour pierces the void.
      local four = Awaken.fourMult(run, m)
      local killers = Awaken.killers(run, m)
      local rowMain = Awaken.rowMult(aw, m.attr, summary.rows and summary.rows[m.attr])
      local f, mass, plain = attrFactor(summary, m.attr, aw, four and { four = "skip" } or nil)
      local ff, fplain = 0, 0
      if four then
        local _
        ff, _, fplain = attrFactor(summary, m.attr, aw, { four = "only" })
      end
      local pierce = (f > 0 and summary.shapes and summary.shapes[m.attr] and summary.shapes[m.attr].box
        and Awaken.pierces(run, m)) or nil
      if f > 0 then
        local rf = f * rowMain
        plan[#plan + 1] = { slot = slot, attr = m.attr, raw = m.atk * rf * mult, mass = mass, sub = false,
          breakdown = breakdown(awakenPart(rf, plain, own)), killers = killers, pierce = pierce,
          shape = pierce and "box" or nil }
      end
      if ff > 0 then
        local rf = ff * four * rowMain
        plan[#plan + 1] = { slot = slot, attr = m.attr, raw = m.atk * rf * mult, mass = false, sub = false,
          breakdown = breakdown(awakenPart(rf, fplain, own)), killers = killers, shape = "four" }
      end
      if m.sub then
        local sf, smass, splain
        if m.sub == m.attr then
          sf, smass, splain = (f + ff) * rowMain * 0.1, mass, (plain + fplain) * 0.1
        else
          sf, smass, splain = attrFactor(summary, m.sub, aw)
          sf, splain = sf * Awaken.rowMult(aw, m.sub, summary.rows and summary.rows[m.sub]) / 3, splain / 3
        end
        if sf > 0 then
          plan[#plan + 1] = { slot = slot, attr = m.sub, raw = m.atk * sf * mult, mass = smass, sub = true,
            breakdown = breakdown(awakenPart(sf, splain, own)), killers = killers }
        end
      end
    end
  end
  local function followUps(member, slot)
    local leader = member and (ns.Leaders or {})[member.leader]
    for _, e in ipairs(leader and leader.effects or {}) do
      if e.kind == "followUp" and summary.total >= e.n then
        -- A flat hit (#30, #31). Its orb's Enhanced Orbs awakenings (#5) scale it at the 3-orb rate (x1 with none).
        local am = e.attr and Awaken.orbMult(aw, e.attr, 3) or 1
        plan[#plan + 1] = { slot = slot, attr = e.attr, raw = e.amount * am, followUp = true,
          breakdown = { leader = 1, fired = true, awaken = awakenPart(am, 1, 1) } }
      end
    end
  end
  followUps(run.team[1], 1)
  local helper, helperSlot = Skills.helperOf(run.team)
  followUps(helper, helperSlot)
  return plan
end

-- Heal of the turn (before the max-HP cap), whether it cures poison, and the Enhanced Heal Orbs part of it
-- (nil when x1).
function Combat.planHeal(run, summary)
  local list = summary.byType.heal
  local aw = ns.Awaken.totals(run)
  -- A leader's flat heal after any matched turn (#30, #31). Enhanced Heal Orbs (#5) scale it at a 3-orb combo's rate
  -- (x1 with none); RCV down does not touch it.
  local auto = 0
  if summary.total > 0 then
    for e in ns.Skills.eachEffect(ns.Skills.leaderDefs(run)) do
      if e.kind == "autoHeal" then auto = auto + e.amount end
    end
    if auto > 0 then auto = floor(auto * ns.Awaken.orbMult(aw, "heal", 3)) end
  end
  if not list then return auto, false end
  -- Order: Heal combos (with enhanced Heal orbs and Enhanced Heal Orbs) x combo multiplier x leader heal x veil
  -- x (1 - RCV down).
  -- L-Shape Heal (#6): an L of Heal orbs heals x its multiplier (no option at x1, so a team without it is unchanged).
  local lMult = ns.Awaken.lHeal(aw)
  local f, _, plain = attrFactor(summary, "heal", aw, lMult > 1 and { lMult = lMult } or nil)
  local amount = floor(run.rcv * f * Combat.comboMult(summary.total) * ns.Skills.healMult(ns.Skills.leaderDefs(run))
    * Combat.healOrbMult(run) * (1 - ((run.status or {}).rcvDown and run.status.rcvDown.reduce or 0)))
  return amount + auto, (summary.orbs.heal or 0) >= 4, awakenPart(f, plain, 1)
end

-- Veil of Shadow (Revision 5): Heal-orb healing is multiplied by run.status.veil.mult while it lasts.
-- Only Heal-orb matches: actives, supplies and leader text keep their own numbers, so every heal the
-- UI previews ("Heal 440 HP") stays true under the veil.
function Combat.healOrbMult(run)
  local v = type(run) == "table" and type(run.status) == "table" and run.status.veil or nil
  if type(v) == "table" and tonumber(v.mult) then return v.mult end
  return 1
end

-- Poison orbs (an enemy-made orb type, Board.ALL_TYPES, never from the sky): matching them hurts the team.
-- Each orb matched costs POISON_ORB_PCT of max HP (at least 1). It is not an enemy hit, so the team shield and
-- leader damage reduction do not touch it, and, like the poison status, it never takes the team below 1 HP:
-- a player who matches Poison on purpose is trading HP, not dying to it. The match still counts as a combo.
-- Appends poisonOrbs { orbs, amount, hp, hpBefore } when any matched. The event is its own type, so the poison
-- status counters (statusTick "poison", the poison defeat cause) never include it.
Combat.POISON_ORB_PCT = 0.04
function Combat.applyPoisonOrbs(run, summary, events)
  local n = summary.orbs.poison
  if not n or n <= 0 then return end
  local per = math.max(1, floor(run.maxHp * Combat.POISON_ORB_PCT))
  local before = run.hp
  run.hp = math.max(1, run.hp - per * n)
  events[#events + 1] = { type = "poisonOrbs", orbs = n, amount = before - run.hp, hp = run.hp, hpBefore = before }
end

-- Marks the combos whose shape pays this turn (#6): combo.paid = "four" | "row" | "L" | "box", read by the board's
-- callout. A shape pays only through an awakening: Two-Pronged Attack on a member that attacks with that colour (4 orbs),
-- a Row awakening for that colour (a full row), L-Shape Heal (an L of Heal orbs), Void Piercer on a member that attacks
-- with that colour (a 3x3 box). Called by the commit (Game.submitMove) with the move's combos; changes nothing else.
-- Returns how many combos it marked.
function Combat.markShapes(run, combos, summary)
  local Awaken = ns.Awaken
  local aw = Awaken.totals(run)
  local four, box = {}, {}
  for _, m in ipairs(run.team or {}) do
    if m and (m.bound or 0) <= 0 then
      if Awaken.fourMult(run, m) then four[m.attr] = true end
      if Awaken.pierces(run, m) then box[m.attr] = true end
    end
  end
  local lMult = Awaken.lHeal(aw)
  local n = 0
  for _, c in ipairs(combos or {}) do
    local t, paid = c.type, nil
    if c.box and box[t] then paid = "box"
    elseif c.L and t == "heal" and lMult > 1 then paid = "L"
    elseif c.fullRow and Combat.ATTRS[t] and Awaken.rowPays(aw, t) then paid = "row"
    elseif c.count == 4 and four[t] then paid = "four" end
    if paid then c.paid = paid; n = n + 1 end
  end
  return n
end

------------------------------------------------------------------------ targets

function Combat.alive(run)
  local n = 0
  for _, e in ipairs(run.enemies) do if not e.dead then n = n + 1 end end
  return n
end

-- Can the team hit this enemy? Living, not phased out (Revision 5, Shadow Port: status.phased) and not waiting at the
-- back of the floor (#85, e.waiting).
function Combat.targetable(e)
  if type(e) ~= "table" or e.dead or e.waiting then return false end
  return not (type(e.status) == "table" and e.status.phased)
end

-- The selected target if it can be hit, else the leftmost enemy that can. nil when every living
-- enemy is phased (or none is alive): that turn's attacks and strikes hit nothing.
function Combat.currentTarget(run)
  local t = run.target
  if t and Combat.targetable(run.enemies[t]) then return t end
  for i, e in ipairs(run.enemies) do
    if Combat.targetable(e) then return i end
  end
  return nil
end

-- One hit of `raw` damage of `attr` on enemy i. Mutates the enemy's HP (not its dead flag).
-- summary = the turn summary (nil for actives: a combo shield nullifies them).
-- Returns { enemy, amount, hp, mult, absorbed, nullified, need (combos, when nullified), endured, killed }.
function Combat.hitEnemy(run, i, raw, attr, summary, hit)
  local e = run.enemies[i]
  local am = ns.Orbs.mult(attr, e.attr)
  local res = { enemy = i, mult = am > 1 and "strong" or (am < 1 and "weak" or nil) }
  local st = e.status or {}
  if st.comboShield and (summary and summary.total or 0) < st.comboShield.combos then
    res.amount, res.hp, res.nullified = 0, e.hp, true
    res.need = st.comboShield.combos -- combos the shield asked for (defeat-cause detail)
    return res
  end
  if st.absorb and st.absorb.attr == attr then
    local heal = floor(raw * am)
    local before = e.hp
    e.hp = math.min(e.maxHp, e.hp + heal)
    res.amount, res.hp, res.absorbed = e.hp - before, e.hp, true
    return res
  end
  local dmg = raw * am
  -- Killers (#7): x the attacker's killer for the enemy's family (an attack plan entry carries `killers`).
  local km = Combat.killerMult(hit, e)
  if km > 1 then dmg = dmg * km; res.killer = true end
  if st.shield then dmg = dmg * (1 - st.shield.reduce) end
  dmg = floor(dmg - (e.def or 0))
  if dmg < 1 then dmg = 1 end
  return Combat.finishHit(run, i, dmg, res, hit)
end

-- An enemy's family (Content/Enemies.lua), read from the content at hit time so a resumed run needs no repair.
function Combat.enemyFamily(e)
  local d = type(e) == "table" and ns.Enemies and ns.Enemies[e.key]
  return d and d.family or nil
end

-- The killer multiplier of an attack (`hit.killers = { [family] = mult }`, Awaken.killers) on enemy e. 1 with none.
function Combat.killerMult(hit, e)
  local k = type(hit) == "table" and hit.killers
  if type(k) ~= "table" then return 1 end
  local fam = Combat.enemyFamily(e)
  return fam and tonumber(k[fam]) or 1
end

-- Shared by attribute hits and gravity (fixed damage, without DEF or attribute mitigation).
-- Combo shields and attribute absorb keep their existing strike/match scope.
function Combat.finishHit(run, i, dmg, res, hit)
  local e = run.enemies[i]
  local st = e.status or {}
  res = res or { enemy = i }
  if st.damageVoid and dmg >= st.damageVoid.threshold and not (hit and hit.pierce) then
    res.amount, res.hp, res.voided = 0, e.hp, true
    return res
  end
  if st.damageAbsorb and dmg >= st.damageAbsorb.threshold then
    local before = e.hp
    e.hp = math.min(e.maxHp, e.hp + dmg)
    res.amount, res.hp, res.absorbed, res.damageAbsorbed = e.hp - before, e.hp, true, true
    return res
  end
  if st.resolve and e.hp > e.maxHp * st.resolve.threshold and dmg >= e.hp then
    dmg, res.resolved = math.max(0, e.hp - 1), true
  end
  local capped = Combat.endureCap(run, e, dmg)
  if capped < dmg then dmg, res.endured = capped, true end
  if dmg > e.hp then
    res.overkill = dmg - e.hp -- shown as "540 (+120)"; the excess is lost
    dmg = e.hp
  end
  e.hp = e.hp - dmg
  res.amount, res.hp = dmg, e.hp
  if e.hp <= 0 then res.killed = true end
  return res
end

-- Endure (Revision 3, the tutorial): an enemy with `endure = n` cannot drop below 1 HP while
-- run.turn <= n (moves 1..n, and actives used before move n+1). Returns the damage it may take.
function Combat.endureCap(run, e, dmg)
  if e.endure and (tonumber(run.turn) or 0) <= e.endure and dmg >= e.hp then
    return math.max(0, e.hp - 1)
  end
  return dmg
end

-- Recruit pity: each miss adds PITY_STEP to that creature's drop chance until it drops.
-- run.pity[creatureKey] = misses since the last drop (a copy of profile.pity taken at run start);
-- run.misses[creatureKey] = misses during this run (a defeat commits only these, see Game).
Combat.PITY_STEP = 0.05

-- The drop chance of an enemy instance right now, pity included (0 when it recruits nothing).
function Combat.dropChance(run, e)
  if not e.recruit or (e.dropRate or 0) <= 0 then return 0 end
  local misses = run and type(run.pity) == "table" and tonumber(run.pity[e.recruit]) or 0
  local p = e.dropRate + Combat.PITY_STEP * misses
  if p > 1 then p = 1 end
  return p
end

-- Refreshes the displayed chance (e.chance) of every living enemy.
function Combat.refreshChances(run)
  for _, e in ipairs(run.enemies or {}) do
    if not e.dead and e.recruit then e.chance = Combat.dropChance(run, e) end
  end
end

-- Marks enemy i defeated, rolls its drop and appends an enemyDefeated event.
function Combat.defeatEnemy(run, i, rng, events)
  local e = run.enemies[i]
  if e.dead then return end
  e.dead, e.hp, e.intent = true, 0, nil
  local drop, chance
  if e.recruit and (e.dropRate or 0) > 0 then
    chance = Combat.dropChance(run, e)
    if type(run.pity) ~= "table" then run.pity = {} end
    if type(run.misses) ~= "table" then run.misses = {} end
    if rng:chance(chance) then
      drop = e.recruit
      run.earned = run.earned or { xp = 0, gold = 0, drops = {}, items = {} }
      table.insert(run.earned.drops, drop)
      run.pity[e.recruit] = 0
    else
      run.pity[e.recruit] = (tonumber(run.pity[e.recruit]) or 0) + 1
      run.misses[e.recruit] = (tonumber(run.misses[e.recruit]) or 0) + 1
    end
    Combat.refreshChances(run)
  end
  if run.target == i then run.target = nil end
  events[#events + 1] = { type = "enemyDefeated", enemy = i, drop = drop, chance = chance }
end

-- Runs the turn's attacks: attack events (slot order), enemyDefeated events after the killing hit.
function Combat.applyAttacks(run, summary, rng, events)
  local plan = Combat.planAttacks(run, summary)
  for _, a in ipairs(plan) do
    if Combat.alive(run) == 0 then break end
    local targets, killed = {}, {}
    if a.mass then
      for i, e in ipairs(run.enemies) do
        if Combat.targetable(e) then
          local t = Combat.hitEnemy(run, i, a.raw, a.attr, summary, a)
          targets[#targets + 1] = t
          if t.killed then killed[#killed + 1] = i end
        end
      end
    else
      local i = Combat.currentTarget(run)
      if i then
        local t
        if a.followUp then
          local e = run.enemies[i]
          if a.attr and e.status and e.status.absorb and e.status.absorb.attr == a.attr then
            local before = e.hp
            e.hp = math.min(e.maxHp, e.hp + a.raw)
            t = { enemy = i, hp = e.hp, amount = e.hp - before, absorbed = true }
          else
            t = Combat.finishHit(run, i, a.raw)
          end
        else t = Combat.hitEnemy(run, i, a.raw, a.attr, summary, a) end
        targets[1] = t
        if t.killed then killed[1] = i end
      end
    end
    -- Nothing to hit (every living enemy is phased): no attack event for this attack.
    if #targets > 0 then
      events[#events + 1] = { type = "attack", slot = a.slot, attr = a.attr, raw = floor(a.raw),
        targets = targets, mass = a.mass, sub = a.sub, followUp = a.followUp, breakdown = a.breakdown,
        leaderFired = a.breakdown and a.breakdown.fired or nil, shape = a.shape, pierce = a.pierce }
    end
    for _, i in ipairs(killed) do Combat.defeatEnemy(run, i, rng, events) end
  end
end

-- Heals the team from heal combos. Appends a heal event when there was a heal combo.
function Combat.applyHeal(run, summary, events)
  local amount, cures, awaken = Combat.planHeal(run, summary)
  if not summary.byType.heal and amount == 0 then return end
  local before = run.hp
  run.hp = math.min(run.maxHp, run.hp + amount)
  local cured = false
  if cures and run.status.poison then run.status.poison = nil; cured = true end
  -- awaken (#5): the Enhanced Heal Orbs multiplier when one applied, else nil.
  events[#events + 1] = { type = "heal", amount = run.hp - before, hp = run.hp, cured = cured, awaken = awaken }
end

-- Binds and the Awoken Bind shortened by the turn's Heal combos (#6, #7, #17), after the heal:
--   Recover Bind: a Heal combo of 5+ takes its turns off every bind; L-Shape Heal: an L of Heal orbs takes its turns off;
--   any Heal combo of 5+ takes one turn off an Awoken Bind (no awakening needed).
-- Appends unbind { turns, slots = { {slot, bound} }, awokenBind = turns left | 0 } only when something changed,
-- so a turn without any of it keeps its exact log.
function Combat.applyUnbind(run, summary, events)
  local Awaken = ns.Awaken
  local healMax = summary.maxByType and summary.maxByType.heal or 0
  if healMax < 3 then return end
  local aw = Awaken.totals(run)
  local turns = Awaken.recoverBind(aw, healMax)
  if summary.shapes and summary.shapes.heal and summary.shapes.heal.L then
    local _, lu = Awaken.lHeal(aw)
    turns = turns + lu
  end
  local ev
  if turns > 0 then
    for slot, m in ipairs(run.team) do
      if (m.bound or 0) > 0 then
        m.bound = math.max(0, m.bound - turns)
        ev = ev or { type = "unbind", turns = turns, slots = {} }
        ev.slots[#ev.slots + 1] = { slot = slot, bound = m.bound }
      end
    end
  end
  local ab = run.status and run.status.awokenBind
  if healMax >= 5 and type(ab) == "table" and (ab.turns or 0) > 0 then
    ab.turns = ab.turns - 1
    if ab.turns <= 0 then run.status.awokenBind = nil end
    ev = ev or { type = "unbind", turns = 0, slots = {} }
    ev.awokenBind = math.max(0, ab.turns)
  end
  if ev then events[#events + 1] = ev end
end

------------------------------------------------------------------------ statuses

-- Resists (#7): rolls the chance to shrug off an enemy's `status` with the run's generator. No number is drawn at a
-- chance of 0 (a team without resists: the stream is unchanged) or of 1 and above (resisted for certain).
function Combat.resists(run, rng, status, member)
  local p = ns.Awaken.resistChance(run, status, member)
  if p <= 0 then return false end
  if p >= 1 then return true end
  return rng:chance(p)
end

-- Team-side enemy mechanics share one application point per rule (future resistance hooks).
function Combat.skillDelay(run, slots, amount)
  for _, slot in ipairs(slots) do
    local m = run.team[slot]
    if m and m.active then m.cd = (m.cd or 0) + amount end
  end
end

function Combat.swapLeader(run, slot)
  run.team[1], run.team[slot] = run.team[slot], run.team[1]
  run.maxHp, run.rcv = ns.Run.teamTotals(run.team, run.badge)
  run.hp = math.min(run.hp, run.maxHp)
end

function Combat.teamDebuff(run, key, reduce, turns)
  run.status[key] = { reduce = reduce, turns = turns }
end

function Combat.attributeChange(run, slots, attr, turns, source)
  for _, slot in ipairs(slots) do
    local m = run.team[slot]
    m.attributeChange = { original = m.attributeChange and m.attributeChange.original or m.attr, turns = turns,
      source = source == "active" and "active" or "enemy" }
    m.attr = attr
  end
end

local function teamSnapshot(run, ev)
  ev.team, ev.teamStatus = ns.Util.deepCopy(run.team), ns.Util.deepCopy(run.status)
  ev.maxHp, ev.rcv, ev.hp = run.maxHp, run.rcv, run.hp
end

local function tickTurns(holder, field, what, events, extra)
  local s = holder[field]
  if s then
    s.turns = s.turns - 1
    if s.turns <= 0 then
      holder[field] = nil
      local ev = { type = "statusTick", what = what, expired = true }
      if extra then for k, v in pairs(extra) do ev[k] = v end end
      events[#events + 1] = ev
    end
  end
end

-- Step 4 of the turn: poison, player buffs and timers, binds, active cooldowns, enemy statuses.
-- (The player's damage shield ticks at the end of the turn instead: see Combat.tickEndOfTurn.)
function Combat.tickStatuses(run, events)
  local st = run.status
  if st.poison then
    local dmg = st.poison.dmg
    local before = run.hp
    run.hp = math.max(1, run.hp - dmg) -- poison never kills
    st.poison.turns = st.poison.turns - 1
    local ev = { type = "statusTick", what = "poison", amount = before - run.hp, hp = run.hp }
    if st.poison.turns <= 0 then st.poison = nil; ev.expired = true end
    events[#events + 1] = ev
  end
  tickTurns(st, "haste", "haste", events)
  tickTurns(st, "moveBonus", "moveBonus", events)
  tickTurns(st, "veil", "veil", events)
  tickTurns(st, "atkDown", "atkDown", events)
  tickTurns(st, "rcvDown", "rcvDown", events)
  tickTurns(st, "noSkyfall", "noSkyfall", events)
  tickTurns(st, "awokenBind", "awokenBind", events)
  if st.buffs then
    local keep = {}
    for _, b in ipairs(st.buffs) do
      b.turns = b.turns - 1
      if b.turns > 0 then keep[#keep + 1] = b
      else events[#events + 1] = { type = "statusTick", what = "buff", expired = true, attr = b.attr, family = b.family } end
    end
    st.buffs = keep
  end
  if st.leaderSwap then
    st.leaderSwap.turns = st.leaderSwap.turns - 1
    if st.leaderSwap.turns <= 0 then
      local slot = st.leaderSwap.slot
      Combat.swapLeader(run, slot)
      st.leaderSwap = nil
      local ev = { type = "statusTick", what = "leaderSwap", expired = true, swapSlot = slot }
      teamSnapshot(run, ev)
      events[#events + 1] = ev
    end
  end
  local cds = {}
  for slot, m in ipairs(run.team) do
    if (m.bound or 0) > 0 then
      m.bound = m.bound - 1
      if m.bound <= 0 then
        m.bound = 0
        events[#events + 1] = { type = "statusTick", what = "bind", slot = slot, expired = true }
      end
    end
    if m.attributeChange then
      m.attributeChange.turns = m.attributeChange.turns - 1
      if m.attributeChange.turns <= 0 then
        m.attr, m.attributeChange = m.attributeChange.original, nil
        events[#events + 1] = { type = "statusTick", what = "attributeChange", slot = slot, attr = m.attr, expired = true }
      end
    end
    if (m.cd or 0) > 0 then m.cd = m.cd - 1 end
    cds[slot] = m.cd or 0
  end
  events[#events + 1] = { type = "cooldowns", cds = cds }
  for i, e in ipairs(run.enemies) do
    if not e.dead and e.status then
      tickTurns(e.status, "shield", "enemyShield", events, { enemy = i })
      tickTurns(e.status, "absorb", "absorb", events, { enemy = i })
      tickTurns(e.status, "comboShield", "comboShield", events, { enemy = i })
      tickTurns(e.status, "damageVoid", "damageVoid", events, { enemy = i })
      tickTurns(e.status, "damageAbsorb", "damageAbsorb", events, { enemy = i })
      tickTurns(e.status, "resolve", "resolve", events, { enemy = i })
      tickTurns(e.status, "phased", "phased", events, { enemy = i })
    end
  end
end

-- After the enemy phase: the player's damage shield loses a turn.
function Combat.tickEndOfTurn(run, events)
  tickTurns(run.status, "shield", "shield", events)
end

------------------------------------------------------------------------ the Scarlet Monastery (#85)

-- Scarlet Zeal: in a dungeon with `zeal = { per }` (or a Heroic with the "zealous" modifier, whose `per` replaces it),
-- a Scarlet enemy's ATK is x(1 + per x the other Scarlet enemies standing with it: alive and not waiting). 1 everywhere
-- else, so every other dungeon computes exactly what it did. Draws no RNG.
function Combat.zealPer(run)
  local zealous, m = Combat.hasModifier(run, "zealous")
  if zealous then return tonumber(m.per) or 0.3 end
  local d = type(run) == "table" and ns.Dungeons and ns.Dungeons[run.dungeon] or nil
  return d and type(d.zeal) == "table" and tonumber(d.zeal.per) or nil
end
function Combat.zealMult(run, e)
  local per = Combat.zealPer(run)
  -- A waiting enemy neither gives nor takes zeal until it steps in.
  if not per or e.waiting or Combat.enemyFamily(e) ~= "scarlet" or type(run.enemies) ~= "table" then return 1 end
  local n = 0
  for _, o in ipairs(run.enemies) do
    if o ~= e and not o.dead and not o.waiting and Combat.enemyFamily(o) == "scarlet" then n = n + 1 end
  end
  return 1 + per * n
end

-- The ATK an enemy's intent is computed from right now: its ATK, enraged, with its zeal.
local function intentAtk(run, e)
  return e.atk * ((e.status and e.status.enraged) and Combat.ENRAGE_MULT or 1) * Combat.zealMult(run, e)
end

-- The numbers of an intent that come from ATK (attack, poison, bombs), recomputed in place for `atk`. No RNG.
local function setIntentAmount(it, spec, atk)
  local a = spec.action
  if a == "attack" then it.amount = floor(atk * (spec.mult or 1) + 0.5)
  elseif a == "poison" then it.amount = math.max(1, floor(atk * (spec.mult or 0.3) + 0.5))
  elseif a == "bombs" then it.amount = spec.dmg or floor(atk * (spec.mult or 1) + 0.5) end
end

-- When the Scarlet enemies standing change (one falls, steps in or rises), every living Scarlet enemy's intent gets its
-- new numbers and an `intent` event (same countdown). A no-op in a dungeon without zeal: no event, no RNG.
function Combat.refreshZeal(run, events)
  if not Combat.zealPer(run) then return end
  for i, e in ipairs(run.enemies) do
    local it = e.intent
    if not e.dead and type(it) == "table" and Combat.enemyFamily(e) == "scarlet" then
      local z = Combat.zealMult(run, e)
      local want = z > 1 and z or nil
      if it.zeal ~= want then
        it.zeal = want
        local spec = ns.EnemyActions[it.key]
        if spec then setIntentAmount(it, spec, intentAtk(run, e)) end
        events[#events + 1] = { type = "intent", enemy = i, intent = ns.Util.deepCopy(it), cd = e.cd }
      end
    end
  end
end

-- Waiting enemies (#85, a boss floor's `waiting`): e.waiting names the enemy they wait for. They stand out of reach and
-- do not count down until no living enemy of that key is left on the floor; then they step in with the intent and
-- countdown they spawned with (an `enemyEnters` event), and skip the countdown of the move they arrived on
-- (e.arrived = run.turn). Called after the player's damage (moves, actives, supplies). No RNG.
function Combat.checkWaiting(run, events)
  local entered = false
  for i, e in ipairs(run.enemies) do
    if not e.dead and e.waiting then
      local standing = false
      for _, o in ipairs(run.enemies) do
        if o ~= e and not o.dead and o.key == e.waiting and not o.waiting then standing = true end
      end
      if not standing then
        e.waiting, e.arrived = nil, run.turn
        entered = true
        events[#events + 1] = { type = "enemyEnters", enemy = i, intent = e.intent and ns.Util.deepCopy(e.intent) or nil,
          cd = e.cd }
      end
    end
  end
  if entered then Combat.refreshZeal(run, events) end
  return entered
end

------------------------------------------------------------------------ enemies

-- Builds the intent of an enemy's next action with all numbers fixed now (honest preview).
-- Returns intent, spec.
function Combat.makeIntent(run, e, rng)
  local key = e.override or e.pattern[e.step] or e.pattern[1]
  local spec = ns.EnemyActions[key]
  local intent = { key = key, action = spec.action, text = spec.name, icon = spec.icon,
    override = e.override and true or nil }
  local atk = intentAtk(run, e)
  local a = spec.action
  -- #85: Scarlet Zeal, shown on the intent while it raises the numbers.
  local zeal = Combat.zealMult(run, e)
  if zeal > 1 then intent.zeal = zeal end
  if a == "skillDelay" or a == "attributeChange" or a == "leaderSwap" then
    local slots = {}
    for slot, m in ipairs(run.team) do
      if a ~= "leaderSwap" or (slot > 1 and not m.helper) then slots[#slots + 1] = slot end
    end
    intent.slots = {}
    local n = a == "leaderSwap" and 1 or (spec.n or #slots)
    for _ = 1, math.min(n, #slots) do
      local k = spec.n or a == "leaderSwap"
      k = k and rng:int(1, #slots) or 1
      intent.slots[#intent.slots + 1] = table.remove(slots, k)
    end
    intent.amount, intent.attr, intent.turns = spec.amount, spec.attr, spec.turns
  elseif a == "atkDown" or a == "rcvDown" then
    intent.reduce, intent.turns = spec.reduce, spec.turns
  elseif a == "awokenBind" then
    -- Awoken Bind (#17): the team's awakenings are off for `turns` moves (latent awakenings stay on).
    intent.turns = spec.turns
  elseif a == "attack" then
    intent.amount = floor(atk * (spec.mult or 1) + 0.5)
    intent.hits = spec.hits or 1
    -- #85, Herod's Whirlwind: the attack also sets `spin` orbs spinning for `spinTurns` moves when it lands.
    if spec.spin then intent.spin, intent.spinTurns = spec.spin, spec.spinTurns or 2 end
  elseif a == "revive" then
    -- #85, Scarlet Resurrection: the dead enemy `target` (a key on this floor) rises with `pct` of its max HP.
    intent.target, intent.pct = spec.target, spec.pct
  elseif a == "poison" then
    intent.amount = math.max(1, floor(atk * (spec.mult or 0.3) + 0.5))
    intent.turns = spec.turns
  elseif a == "bind" then
    local slots = {}
    for slot, m in ipairs(run.team) do
      if m then slots[#slots + 1] = slot end
    end
    intent.slot = slots[rng:int(1, #slots)]
    intent.turns = spec.turns
    -- Blackfathom (Kelris's Sleep): `n` members at once. The first pick is the same single draw as a
    -- one-member bind; each further member is drawn from the rest, and never more than the team has.
    -- `slots` (every bound slot, the first one included) is set only when more than one is bound.
    local n = math.min(tonumber(spec.n) or 1, #slots)
    if n > 1 then
      local rest = {}
      for _, s in ipairs(slots) do if s ~= intent.slot then rest[#rest + 1] = s end end
      intent.slots = { intent.slot }
      for _ = 2, n do
        local k = rng:int(1, #rest)
        intent.slots[#intent.slots + 1] = table.remove(rest, k)
      end
      table.sort(intent.slots)
    end
  elseif a == "blight" then
    intent.n = spec.n
  elseif a == "shield" then
    intent.reduce, intent.turns = spec.reduce, spec.turns
  elseif a == "absorb" then
    intent.attr, intent.turns = spec.attr, spec.turns
  elseif a == "damageVoid" or a == "damageAbsorb" or a == "resolve" then
    intent.threshold, intent.turns = spec.threshold, spec.turns
  elseif a == "comboShield" then
    intent.combos, intent.turns = spec.combos, spec.turns
    -- Heroic "fog" (Revision 4): a boss's combo shield asks for more combos. The status copies the intent.
    local fog, m = Combat.hasModifier(run, "fog")
    if fog and e.boss then intent.combos = intent.combos + (tonumber(m.combos) or 1) end
  elseif a == "haste" then
    intent.seconds, intent.turns = spec.seconds, spec.turns
  elseif a == "heal" then
    intent.pct = spec.pct
    intent.amount = floor(e.maxHp * spec.pct)
  elseif a == "convert" then
    -- Revision 5 (curses): every orb of `from` becomes `to` when it lands. No count in the preview: the
    -- board changes before then, so the UI says "all".
    intent.from, intent.to = spec.from, spec.to
  elseif a == "phase" then
    intent.turns = spec.turns
  elseif a == "veil" then
    intent.mult, intent.turns = spec.mult, spec.turns
  elseif a == "flood" then
    -- Rising Water: the bottom `rows` rows, or `cells` random dry cells picked when it lands (the
    -- preview promises the count, never which cells).
    intent.rows = spec.rows
    if not spec.rows then intent.n = spec.cells end
    -- Cave-in (Deadmines Heroic): a fixed area instead of rows or random cells (Board.caveInCells, no RNG).
    if spec.area then intent.area = spec.area end
    intent.turns = spec.turns
    -- Heroic "tide" (Blackfathom, The Tide Rises): every flood lasts `turns` longer.
    local tide, m = Combat.hasModifier(run, "tide")
    if tide then intent.turns = (intent.turns or 1) + (tonumber(m.turns) or 1) end
  elseif a == "lock" then
    -- Locked orbs: `n` random orbs, or every orb of type `of`, get locked when it lands (no count for `of`:
    -- the board changes before then, so the UI says "all"). Board.LOCK_MAX caps the total.
    intent.n, intent.of = spec.n, spec.of
  elseif a == "poisonOrbs" then
    -- Poison orbs: `n` random orbs become Poison when it lands.
    intent.n = spec.n
  elseif a == "clouds" then
    -- Clouds: a `w` x `h` patch of the board is covered for `turns` moves once it lands (where is picked then).
    intent.w, intent.h, intent.turns = spec.w or 3, spec.h or 2, spec.turns
  elseif a == "hide" then
    -- Hidden orbs: `n` random orbs are covered for `turns` moves once it lands (the colour is known to the core only).
    intent.n, intent.turns = spec.n, spec.turns
  elseif a == "dim" then
    -- Dimmed orbs: `n` random orbs cannot match for `turns` moves once it lands.
    intent.n, intent.turns = spec.n, spec.turns
  elseif a == "spinners" then
    -- Spinners: `n` random cells spin their orb one type per swap of the move, for `turns` moves once it lands.
    intent.n, intent.turns = spec.n, spec.turns
  elseif a == "forceStart" then
    -- Forced start: when it lands the next move must begin on one marked orb (no count: the cell is picked then).
    intent.forced = true
  elseif a == "tape" then
    -- Tape: `n` random columns (axis "col") or rows (axis "row") are taped for `turns` moves once it lands.
    intent.n, intent.axis, intent.turns = spec.n or 1, spec.axis or "col", spec.turns
  elseif a == "bombs" then
    -- Volatile Bombs: `n` random orbs become bombs with `fuse`; each one that goes off deals `amount`
    -- (pre-mitigation, like an attack's per-hit amount): spec.dmg when given, else ATK x spec.mult.
    intent.n, intent.fuse = spec.n, spec.fuse
    intent.amount = spec.dmg or floor(atk * (spec.mult or 1) + 0.5)
    -- Heroic "fallout" (Gnomeregan): every fuse is `fuse` shorter, never below 1.
    local fallout, m = Combat.hasModifier(run, "fallout")
    if fallout then intent.fuse = math.max(1, (intent.fuse or 1) - (tonumber(m.fuse) or 1)) end
  elseif a == "transform" then
    -- #76 (Wailing Caverns, the snake forms): when it lands the enemy takes `form` and its ATK x atkMult.
    intent.form, intent.mult = spec.form, spec.atkMult
  end
  return intent, spec
end

-- Sets the next intent and resets the countdown to that action's countdown.
function Combat.setNextIntent(run, e, rng)
  local intent, spec = Combat.makeIntent(run, e, rng)
  e.intent = intent
  e.cd = Combat.countdown(run, spec.cd or e.cdMax)
  return intent
end

-- Performs enemy i's current intent. Appends an enemyAction event. Mutates run.
-- Fraction of an enemy attack the team takes right now (team shield and leader damage reduction).
local function damageKeep(run)
  local keep = 1
  if run.status and run.status.shield then keep = keep * (1 - run.status.shield.reduce) end
  return keep * (1 - ns.Skills.damageReduction(ns.Skills.leaderDefs(run), { hpFraction = run.hp / run.maxHp }))
end

-- Total damage an attack intent would deal to the team if it landed now (all hits, mitigated). The UI
-- uses it for the lethal warning, so casting a shield clears the warning at once.
function Combat.intentDamage(run, it)
  if not it or it.action ~= "attack" then return 0 end
  return math.max(1, floor((it.amount or 0) * damageKeep(run))) * (it.hits or 1)
end

-- Board hazards (Rising Water, Volatile Bombs, dimmed orbs), step 4b of a move: after the player's matches resolved
-- and the statuses ticked, before the enemies act. Clearing moves tick floods only; fuses and the
-- other board clocks stay frozen. Draws no RNG. Emits nothing on a board
-- with neither map, so normal runs keep their exact event log.
--   statusTick { what = "flood", flooded = { {cell, turns} }, receded = { cells }, expired = true|nil }
--   statusTick { what = "fuse", fuses = { {cell, fuse} } }                  (bombs still ticking)
--   statusTick { what = "dim", dimmed = { {cell, turns} }, expired = { cells } }   (only while an orb is dimmed)
--   statusTick { what = "hide", hidden = { {cell, turns} }, revealed = { cells } }  (only while an orb is covered)
--   statusTick { what = "tape", taped = { {cell, turns} }, expired = { cells } }   (only while a cell is taped)
--   statusTick { what = "cloud", clouded = { {cell, turns} }, expired = { cells } }  (only while a cloud is on the board)
--   statusTick { what = "spin", spun = { {cell, turns} }, expired = { cells } }    (only while a spinner is on the board)
--   explode { cells, hits = {dmg per bomb}, amount, hp, hpBefore, to = "blight", key, text, from }
-- A bomb deals its stored damage through the team shield and leader damage reduction, like an attack
-- hit (minimum 1, never below 0 HP). The explosion can defeat the team.
function Combat.tickBoard(run, events, opts)
  local b = run.board
  if type(b) ~= "table" then return end
  if b.fx then
    local flooded, receded = ns.Board.tickFlood(b)
    events[#events + 1] = { type = "statusTick", what = "flood", flooded = flooded, receded = receded,
      expired = (#flooded == 0) or nil }
  end
  if opts and opts.floodOnly then return end
  if b.meta then
    local fuses, exploded = ns.Board.tickFuses(b)
    events[#events + 1] = { type = "statusTick", what = "fuse", fuses = fuses }
    if #exploded > 0 then
      local keep = damageKeep(run)
      local ev = { type = "explode", cells = {}, hits = {}, to = "blight", hpBefore = run.hp }
      local total = 0
      for _, x in ipairs(exploded) do
        local dmg = (x.dmg or 0) > 0 and math.max(1, floor(x.dmg * keep)) or 0
        run.hp = math.max(0, run.hp - dmg)
        total = total + dmg
        ev.cells[#ev.cells + 1] = x.cell
        ev.hits[#ev.hits + 1] = dmg
        ev.key = ev.key or x.src
        ev.from = ev.from or x.from
      end
      local spec = ev.key and ns.EnemyActions and ns.EnemyActions[ev.key]
      ev.text = spec and spec.name or nil
      ev.amount, ev.hp = total, run.hp
      events[#events + 1] = ev
    end
  end
  if b.mods then
    local left, gone = ns.Board.tickMods(b, ns.Board.DIM)
    if left then events[#events + 1] = { type = "statusTick", what = "dim", dimmed = left, expired = gone } end
    local hid, shown = ns.Board.tickMods(b, ns.Board.HIDE)
    if hid then events[#events + 1] = { type = "statusTick", what = "hide", hidden = hid, revealed = shown } end
  end
  if b.tape then
    local left, gone = ns.Board.tickCells(b, "tape")
    if left then events[#events + 1] = { type = "statusTick", what = "tape", taped = left, expired = gone } end
  end
  if b.cloud then
    local left, gone = ns.Board.tickCells(b, "cloud")
    if left then events[#events + 1] = { type = "statusTick", what = "cloud", clouded = left, expired = gone } end
  end
  if b.spin then
    local left, gone = ns.Board.tickCells(b, "spin")
    if left then events[#events + 1] = { type = "statusTick", what = "spin", spun = left, expired = gone } end
  end
end

function Combat.enemyAct(run, i, rng, events, preemptive)
  local e = run.enemies[i]
  local it = e.intent
  local ev = { type = "enemyAction", enemy = i, action = it.action, key = it.key, text = it.text,
    preemptive = preemptive or nil, hpBefore = run.hp }
  local a = it.action
  if a == "skillDelay" then
    Combat.skillDelay(run, it.slots or {}, it.amount)
    teamSnapshot(run, ev)
  elseif a == "leaderSwap" then
    local slot = it.slots and it.slots[1]
    -- Recasts refresh the current swap; never nest swaps or move the helper.
    if run.status.leaderSwap then
      run.status.leaderSwap.turns = math.max(run.status.leaderSwap.turns, it.turns)
    elseif slot and slot > 1 and run.team[slot] and not run.team[slot].helper then
      Combat.swapLeader(run, slot)
      run.status.leaderSwap = { slot = slot, turns = it.turns }
      ev.swapSlot = slot
    end
    teamSnapshot(run, ev)
  elseif a == "atkDown" or a == "rcvDown" then
    Combat.teamDebuff(run, a, it.reduce, it.turns)
    ev.status = { [a] = ns.Util.deepCopy(run.status[a]) }
  elseif a == "awokenBind" then
    -- A recast keeps the longer of the two.
    local old = run.status.awokenBind
    run.status.awokenBind = { turns = math.max(old and old.turns or 0, it.turns or 1) }
    ev.status = { awokenBind = { turns = run.status.awokenBind.turns } }
  elseif a == "attributeChange" then
    Combat.attributeChange(run, it.slots or {}, it.attr, it.turns)
    teamSnapshot(run, ev)
  elseif a == "attack" then
    local keep = damageKeep(run)
    ev.hits = {}
    for _ = 1, it.hits or 1 do
      if run.hp <= 0 then break end
      local dmg = math.max(1, floor(it.amount * keep))
      run.hp = math.max(0, run.hp - dmg)
      table.insert(ev.hits, dmg)
    end
    -- #85: Herod's Whirlwind leaves orbs spinning (drawn only by an attack that has `spin`).
    if it.spin and run.hp > 0 then
      ev.spun = ns.Board.spinRandom(run.board, rng, it.spin, it.spinTurns or 2)
      ev.turns = it.spinTurns or 2
    end
  elseif a == "revive" then
    -- #85: Scarlet Resurrection. The first dead enemy of key `target` that has not risen before rises with `pct` of its
    -- max HP: its statuses are cleared, its pattern starts over with a fresh intent, and it recruits nothing more (its
    -- drop was rolled when it fell). Then the caster turns to its `after` pattern either way, so it raises once.
    local spec = ns.EnemyActions[it.key] or {}
    for j, t in ipairs(run.enemies) do
      if t.dead and t.key == it.target and not t.risen and not ev.target then
        t.dead, t.risen, t.waiting = false, true, nil
        t.hp = math.max(1, floor(t.maxHp * (it.pct or 0.5) + 0.5))
        t.status, t.override, t.fresh, t.step, t.dirty = {}, nil, nil, 1, nil
        t.recruit, t.chance, t.dropRate = nil, nil, nil
        Combat.setNextIntent(run, t, rng)
        ev.target, ev.enemyHp = j, t.hp
        ev.intent, ev.cd = ns.Util.deepCopy(t.intent), t.cd
      end
    end
    if not ev.target then ev.fizzled = true end
    if type(spec.after) == "table" and #spec.after > 0 then
      e.pattern = ns.Util.deepCopy(spec.after)
      e.step, e.fresh = 1, true
    end
  elseif a == "blight" then
    -- Resist Blight (#7): one roll for the whole action; resisted, no orb changes (and no number is drawn for them).
    if Combat.resists(run, rng, "blight") then
      ev.changed, ev.resisted = {}, true
    else
      ev.changed = ns.Board.convertRandom(run.board, rng, it.n, "blight")
    end
    ev.to = "blight"
  elseif a == "poison" then
    if Combat.resists(run, rng, "poison") then
      ev.resisted = true
    else
      run.status.poison = { dmg = it.amount, turns = it.turns }
      ev.status = { poison = { dmg = it.amount, turns = it.turns } }
    end
  elseif a == "bind" then
    -- Resist Bind (#7): one roll per member, in slot order, with that member's own chance. A resisting member is
    -- listed in `resisted` and stays free; `slot` / `status.bind` name the first member actually bound.
    local targets = (type(it.slots) == "table" and #it.slots > 1) and it.slots or { it.slot }
    local bound = {}
    for _, s in ipairs(targets) do
      local mm = run.team[s]
      if mm then
        if Combat.resists(run, rng, "bind", mm) then
          ev.resisted = ev.resisted or {}
          ev.resisted[#ev.resisted + 1] = s
        else
          bound[#bound + 1] = s
        end
      end
    end
    local first = bound[1]
    if first then
      local m = run.team[first]
      m.bound = math.max(m.bound or 0, it.turns)
      ev.slot = first
      ev.status = { bind = { slot = first, turns = m.bound } }
    end
    -- A bind of several members (intent.slots): every one is bound; `slots` and `status.binds` list them
    -- all, while `slot` and `status.bind` keep the first one for an older presenter.
    if #targets > 1 and first then
      ev.slots, ev.status = {}, ev.status or {}
      ev.status.binds = {}
      for _, s in ipairs(bound) do
        local mm = run.team[s]
        mm.bound = math.max(mm.bound or 0, it.turns)
        ev.slots[#ev.slots + 1] = s
        ev.status.binds[#ev.status.binds + 1] = { slot = s, turns = mm.bound }
      end
    end
  elseif a == "shield" then
    e.status.shield = { reduce = it.reduce, turns = it.turns }
    ev.status = { shield = { reduce = it.reduce, turns = it.turns } }
  elseif a == "absorb" then
    e.status.absorb = { attr = it.attr, turns = it.turns }
    ev.status = { absorb = { attr = it.attr, turns = it.turns } }
  elseif a == "damageVoid" or a == "damageAbsorb" or a == "resolve" then
    e.status[a] = { threshold = it.threshold, turns = it.turns }
    ev.status = { [a] = ns.Util.deepCopy(e.status[a]) }
  elseif a == "comboShield" then
    e.status.comboShield = { combos = it.combos, turns = it.turns }
    ev.status = { comboShield = { combos = it.combos, turns = it.turns } }
  elseif a == "haste" then
    if Combat.resists(run, rng, "haste") then
      ev.resisted = true
    else
      run.status.haste = { seconds = it.seconds, turns = it.turns }
      ev.status = { haste = { seconds = it.seconds, turns = it.turns } }
    end
  elseif a == "heal" then
    local before = e.hp
    e.hp = math.min(e.maxHp, e.hp + it.amount)
    ev.amount = e.hp - before
    ev.enemyHp = e.hp
  elseif a == "convert" then
    -- Revision 5: no RNG; every `from` orb on the board becomes `to`.
    ev.changed = ns.Board.convert(run.board, it.from, it.to)
    ev.from, ev.to = it.from, it.to
  elseif a == "phase" then
    -- Revision 5 (Shadow Port): the team cannot hit this enemy until the status ticks out (step 4 of
    -- a later turn), so turns = 1 covers exactly the next move. It still counts down and acts.
    e.status.phased = { turns = it.turns }
    ev.status = { phased = { turns = it.turns } }
  elseif a == "veil" then
    run.status.veil = { mult = it.mult, turns = it.turns }
    ev.status = { veil = { mult = it.mult, turns = it.turns } }
  elseif a == "flood" then
    -- Rows and the cave-in area: no RNG. Random cells: drawn now, from the dry cells.
    local cells
    if it.area == "cavein" then cells = ns.Board.caveInCells(run.board)
    elseif it.rows then cells = ns.Board.bottomRows(run.board, it.rows)
    else cells = ns.Board.randomDryCells(run.board, rng, it.n or 0) end
    ev.cells = ns.Board.flood(run.board, cells, it.turns)
    ev.turns = it.turns
  elseif a == "lock" then
    -- A lock keeps the orb's type: the list is in `locked`, not `changed` (which means a type change).
    if it.of then ev.locked = ns.Board.lockType(run.board, it.of)
    else ev.locked = ns.Board.lockRandom(run.board, rng, it.n or 0) end
    ev.of = it.of
  elseif a == "poisonOrbs" then
    ev.changed = ns.Board.placePoison(run.board, rng, it.n or 0)
    ev.to = "poison"
  elseif a == "clouds" then
    ev.clouded, ev.rect = ns.Board.cloudRect(run.board, rng, it.w, it.h, it.turns)
    ev.turns = it.turns
  elseif a == "hide" then
    ev.hidden = ns.Board.hideRandom(run.board, rng, it.n or 0, it.turns)
    ev.turns = it.turns
  elseif a == "dim" then
    ev.dimmed = ns.Board.dimRandom(run.board, rng, it.n or 0, it.turns)
    ev.turns = it.turns
  elseif a == "tape" then
    ev.taped, ev.lines = ns.Board.tapeLines(run.board, rng, it.axis, it.n or 1, it.turns)
    ev.axis, ev.turns = it.axis, it.turns
  elseif a == "spinners" then
    ev.spun = ns.Board.spinRandom(run.board, rng, it.n or 0, it.turns)
    ev.turns = it.turns
  elseif a == "forceStart" then
    -- One random orb a move can start from (not a wall, with a free neighbour). One draw, none when no cell qualifies.
    local free = {}
    for c = 1, ns.Board.size(run.board) do
      if ns.Board.canStartFrom(run.board, c) then free[#free + 1] = c end
    end
    if #free > 0 then
      run.startCell = free[rng:int(1, #free)]
      ev.cell = run.startCell
    end
  elseif a == "bombs" then
    ev.changed = ns.Board.placeBombs(run.board, rng, it.n or 0, it.fuse, it.amount, it.key, e.key)
    ev.to, ev.fuse, ev.dmg = "bomb", it.fuse, it.amount
  elseif a == "transform" then
    -- #76: the enemy turns into its form (its definition's forms[form]): e.form names it for the view (its display),
    -- its ATK rises, and it cycles the form's pattern from the first action on. Once only; no RNG.
    local def = ns.Enemies[e.key]
    local f = def and type(def.forms) == "table" and def.forms[it.form] or nil
    if f and e.form ~= it.form then
      e.form = it.form
      e.atk = floor(e.atk * (tonumber(it.mult) or 1) + 0.5)
      if type(f.pattern) == "table" and #f.pattern > 0 then
        e.pattern = ns.Util.deepCopy(f.pattern)
        e.step, e.fresh = 1, true
      end
      ev.form, ev.atk = it.form, e.atk
    end
  end
  -- A lock or tape that landed on the forced start cell, or took all its neighbours, frees the move instead (the player could not
  -- start at all).
  if run.startCell and not ns.Board.canStartFrom(run.board, run.startCell) then
    run.startCell = nil
    ev.startCleared = true
  end
  ev.hp = run.hp
  events[#events + 1] = ev
  -- Advance the pattern (an override replaces one action without advancing).
  -- After a threshold swapped the pattern (e.fresh), the step stays on the new pattern's first action.
  if it.override then e.override, e.fresh = nil, nil
  elseif e.fresh then e.fresh = nil
  else e.step = (e.step % #e.pattern) + 1 end
end

-- HP thresholds: called after the player's damage. A fired threshold changes what the enemy does
-- NEXT, never what lands this turn: an override waits for the current intent to finish, and enrage
-- only raises numbers computed afterwards. Marks the enemy dirty so its intent is refreshed.
function Combat.checkThresholds(run, events)
  for i, e in ipairs(run.enemies) do
    if not e.dead and e.thresholds then
      for k, th in ipairs(e.thresholds) do
        e.fired = e.fired or {}
        if not e.fired[k] and e.hp < e.maxHp * th.below then
          e.fired[k] = true
          if th.enrage then
            e.status.enraged = true
            events[#events + 1] = { type = "enemyStatus", enemy = i, status = "enraged", mult = Combat.ENRAGE_MULT }
          end
          -- A new pattern (Blackfathom and Gnomeregan bosses: a second phase): the enemy cycles through it
          -- from its first action once the current one (or the threshold's own action) has gone.
          if type(th.pattern) == "table" and #th.pattern > 0 then
            e.pattern = ns.Util.deepCopy(th.pattern)
            e.step, e.fresh = 1, true
          end
          if th.action then
            e.override = th.action
            events[#events + 1] = { type = "enemyStatus", enemy = i, status = "threshold", action = th.action,
              phase = (type(th.pattern) == "table") or nil }
          elseif type(th.pattern) == "table" and #th.pattern > 0 then
            events[#events + 1] = { type = "enemyStatus", enemy = i, status = "threshold", action = th.pattern[1], phase = true }
          end
          e.dirty = true
        end
      end
    end
  end
end

-- Step 5: countdowns, then actions in left-to-right order. Stops if the team falls.
function Combat.enemyPhase(run, rng, events)
  local acted = {}
  for i, e in ipairs(run.enemies) do
    -- #85: a waiting enemy does not count down, nor one that stepped in on this move (e.arrived).
    if not e.dead and not e.waiting and not (e.arrived and e.arrived == run.turn) then
      e.cd = e.cd - 1
      events[#events + 1] = { type = "countdown", enemy = i, cd = math.max(0, e.cd) }
    end
  end
  for i, e in ipairs(run.enemies) do
    if run.hp <= 0 then break end
    if not e.dead and not e.waiting and e.cd <= 0 then
      Combat.enemyAct(run, i, rng, events)
      acted[i] = true
      local intent = Combat.setNextIntent(run, e, rng)
      e.dirty = nil
      events[#events + 1] = { type = "intent", enemy = i, intent = ns.Util.deepCopy(intent), cd = e.cd }
    end
  end
  Combat.refreshDirty(run, rng, events)
  Combat.refreshZeal(run, events) -- #85: a risen enemy changes the others' zeal (a no-op without zeal)
end

-- Enemies whose state changed without acting get a fresh intent (same countdown).
function Combat.refreshDirty(run, rng, events)
  for i, e in ipairs(run.enemies) do
    if e.dirty then
      e.dirty = nil
      if not e.dead then
        e.intent = Combat.makeIntent(run, e, rng)
        events[#events + 1] = { type = "intent", enemy = i, intent = ns.Util.deepCopy(e.intent), cd = e.cd }
      end
    end
  end
end

------------------------------------------------------------------------ move time

-- Seconds for this turn's move: base + leader + Extend Time awakenings (#5) + badge + bonuses - haste - fog.
-- Only the run decides it; an old save's settings.moveTime is ignored (Save drops it).
function Combat.moveTime(run)
  local t = Combat.BASE_MOVE_TIME
  if run then
    t = t + ns.Skills.leaderMoveTime(ns.Skills.leaderDefs(run))
    t = t + ns.Awaken.moveTime(ns.Awaken.totals(run))
    local badge = ns.TeamBadges and ns.TeamBadges[run.badge]
    if badge then t = t + (badge.moveTime or 0) end
    local st = run.status or {}
    if st.moveBonus then t = t + st.moveBonus.seconds end
    if st.haste then t = t - st.haste.seconds end
    local fog, m = Combat.hasModifier(run, "fog")
    if fog then t = t - (tonumber(m.seconds) or 1) end
  end
  if t < Combat.MIN_MOVE_TIME then t = Combat.MIN_MOVE_TIME end
  return t
end
