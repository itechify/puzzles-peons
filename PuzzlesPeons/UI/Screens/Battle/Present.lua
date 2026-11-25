local ADDON, ns = ...
-- Battle screen: presenting a turn's event log (board, combos, attacks, heals, enemy actions).
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local sin = math.sin
local pi = math.pi
local max = math.max
local min = math.min
local STAGE_Y = BU.STAGE_Y
local fmtInt = BU.fmtInt
local fmtMult = BU.fmtMult
local animK = BU.animK
local showNumbers = BU.showNumbers
local S
BU.onState(function(s) S = s end)
local play = BU.play
local orbGlow = BU.orbGlow
local enemyDef = BU.enemyDef
local creatureDef = BU.creatureDef
local creatureSound = BU.creatureSound
local floatText = BU.floatText
local hpText = BU.hpText
local enemyCallout = BU.enemyCallout
local burst = BU.burst
local projectile = BU.projectile
local banner = BU.banner
local shake = BU.shake
local enemyCenter = BU.enemyCenter
local cardCenter = BU.cardCenter
local hpCenter = BU.hpCenter
local paintComboCount = BU.paintComboCount
local refreshEnemy = BU.refreshEnemy
local refreshIntents = BU.refreshIntents
local refreshCard = BU.refreshCard
local refreshTeamHp = BU.refreshTeamHp
local Pace = BU.Pace
local TC = BU.TurnCount

------------------------------------------------------------------------ presentation

local Present = {}
local CW = BU.CW
local HP_Y = BU.HP_Y
local HEAL_SIZE = 18   -- the heal number over the HP bar (the combo preview and the heal share one label)

local ATTACK_STAGGER = 0.06                         -- between team attacks (projectiles overlap)
local function flightTime(k) return 0.2 * k end     -- projectile flight
local function afterAttacks(k) return 0.2 * k + 0.08 * k end  -- last flight + a beat to read the numbers

-- The per-turn plan, built from the event log before it plays. Every number comes from the core:
--   inc[combo][slot] = the slot's share revealed when that combo pops: the attack before the combo
--                      multiplier and leader skills (BU.Pace.baseOf), split over its colour's combos by
--                      the core's orb factor (#58: the cards count up from these as the combos land)
--   stages[slot]     = BU.Pace.slotStages: the card's number before the combo multiplier and leader
--                      skills (base), after the combo multiplier (combo), and its attack total (total)
--   total[slot]      = the slot's attack total this turn (sum of its attack events' raw)
--   comboMult        = the turn's combo multiplier
--   healInc[combo]   = the heal event's amount split the same way over heal combos
--   defeat[target]   = the enemyDefeated event caused by that hit (it plays when the hit lands)
--   hitSum[enemy .. kind] = the running total of the hits shown on that enemy so far (landHit)
local function buildPlan(events)
  local plan = { inc = {}, total = {}, comboMult = 1, healInc = {}, defeat = {}, attached = {}, hitSum = {},
    stages = Pace.slotStages(events) }
  local combos = {}
  plan.combos = combos   -- every combo of the move (read by Battle/Shadow.lua passCue)
  local Combat = ns.Combat
  local function factor(c)
    local n = c.count or (c.cells and #c.cells) or 3
    -- The core's own weight, enhanced orbs included (Combat.comboFactor), so each combo's share is exact.
    if Combat and Combat.comboFactor then return Combat.comboFactor(n, c.plus) end
    if Combat and Combat.orbFactor then return Combat.orbFactor(n) end
    return 1
  end
  local function spread(attr, amount, into, key)
    local wsum = 0
    for _, c in ipairs(combos) do if c.type == attr then wsum = wsum + factor(c) end end
    if wsum <= 0 or not amount or amount <= 0 then return end
    for _, c in ipairs(combos) do
      if c.type == attr then
        if key then
          local row = into[c] or {}
          into[c] = row
          row[key] = (row[key] or 0) + amount * factor(c) / wsum
        else
          into[c] = (into[c] or 0) + amount * factor(c) / wsum
        end
      end
    end
  end
  local lastHit = {}
  local function noteTargets(targets)
    for _, t in ipairs(targets or {}) do
      if t.killed and t.enemy then lastHit[t.enemy] = t end
    end
  end
  for _, ev in ipairs(events) do
    local ty = ev.type
    if ty == "board" then
      for _, step in ipairs(ev.steps or {}) do
        for _, c in ipairs(step.combos or {}) do combos[#combos + 1] = c end
      end
    elseif ty == "comboTotal" then
      plan.comboMult = ev.mult or 1
    elseif ty == "floorClear" then
      plan.walk = true   -- the next floorStart walks on (#59, Battle/Walk.lua)
    elseif ty == "attack" and ev.slot then
      plan.total[ev.slot] = (plan.total[ev.slot] or 0) + (ev.raw or 0)
      spread(ev.attr, Pace.baseOf(ev), plan.inc, ev.slot)
      noteTargets(ev.targets)
    elseif ty == "heal" then
      spread("heal", ev.amount, plan.healInc)
    elseif ty == "active" then
      for _, eff in ipairs(ev.effects or {}) do noteTargets(eff.targets) end
    elseif ty == "enemyDefeated" then
      if ev.drop then plan.drop = true end   -- a recruit note shows (the floor clear waits for it, #59)
      local t = lastHit[ev.enemy]
      if t then
        plan.defeat[t] = ev
        plan.attached[ev] = true
        lastHit[ev.enemy] = nil
      end
    end
  end
  if plan.comboMult <= 0 then plan.comboMult = 1 end
  return plan
end

-- One combo popping (#58): a ring bursts on it, and each member's number counts up by its share (before the combo
-- multiplier and leader skills) with a small hop. x, y = the combo's centre in board pixels.
local function onCombo(combo, n, x, y)
  local vm, plan = S.vm, S.plan
  if not vm or not plan then return end
  if type(n) == "number" and S.comboLive then
    S.comboLive = max(S.comboLive, n)
    paintComboCount()
  end
  local k, mode = animK()
  local r, g, b = orbGlow(combo.type)
  if x and y and mode ~= "minimal" then
    local ox, oy = BU.boardXY()
    local _, lr, lg, lb = Pace.comboStyle(n)
    TC.ring(ox + x, oy + y, lr, lg, lb, n, k)
  end
  local row = plan.inc[combo]
  if row then
    for slotIdx, v in pairs(row) do
      S.previews[slotIdx] = (S.previews[slotIdx] or 0) + v
      local c = S.cards[slotIdx]
      if c then
        c.preview:SetTextColor(r, g, b)
        TC.countCard(c, S.previews[slotIdx], 0.22 * k, nil, 0)
        c.plusPoints:Hide(); c.plusBg:Hide()
        c.glow:SetVertexColor(r, g, b)
        if c.glowTween then c.glowTween.dead = true end
        c.glowTween = S.tw:Add(0.5 * k, function(p) c.glow:SetAlpha(1 - p * 0.55) end, nil, nil, true)
        TC.hop(c, 5, 0.12)
      end
    end
  end
  local h = plan.healInc[combo]
  if h then
    -- The heal so far, over the HP bar; the heal event later turns the same number into the real amount.
    S.healPreview = (S.healPreview or 0) + h
    hpText("+" .. fmtInt(S.healPreview / plan.comboMult), { size = HEAL_SIZE, r = 1, g = 0.6, b = 0.8, hold = 0.35,
      merge = "heal" }, CW / 2 + 90)
  end
end

local function clearPreviews()
  S.previews = {}
  S.healPreview = 0
  for _, c in ipairs(S.cards) do
    if c.countTween then c.countTween.dead = true; c.countTween = nil end
    c.shown = nil
    c.preview:Hide()
    c.preview:SetScale(1)
    c.glow:SetAlpha(0)
  end
  if TC.rest then TC.rest() end
  if BU.Walk then BU.Walk.rest() end
end

function Present.board(ev, seq)
  seq:AddAsync(function(done, instant)
    if instant then done() return end
    S.view:HideGuide()
    clearPreviews()
    S.view:PlaySteps(ev.steps, { before = ev.before, comboStyle = Pace.comboStyle }, onCombo, done)
  end, function() S.view:FinishAnimations() end)
end

-- "x1.75 combo bonus": the combo multiplier (the Leader and Helper stamps on the cards show the leader skills), plus the
-- banked combos an active added. Empty on a 1-combo turn without them.
local function comboSubline(ev)
  local parts = {}
  if (ev.mult or 1) > 1 then parts[#parts + 1] = fmtMult(ev.mult) .. " combo bonus" end
  if (ev.bonus or 0) > 0 then parts[#parts + 1] = "+" .. fmtInt(ev.bonus) .. " from skill" end
  return table.concat(parts, "  ·  ")
end

-- The board has settled (#58): "N Combos!" slams in over the board with the combo bonus, the card numbers pop and race to
-- the combo-boosted value, the Leader and Helper stamps land and the numbers race to the attack totals. A turn of 7+ combos
-- adds a white flash and a shake. Pacing (times k): race at 0.12 for 0.35, stamps from 0.5 every 0.26, the last race for
-- 0.4. The numbers are the plan's (BU.Pace.slotStages), never recomputed.
local RACE1_AT, RACE1, STAMP_AT, STAMP_GAP, STAMP_LIFE, RACE2 = 0.12, 0.35, 0.5, 0.26, 0.9, 0.4
local function totalPlan(ev, plan, vm, k)
  local stages = plan and plan.stages or {}
  local any = false
  for _, st in pairs(stages) do if st.total > 0 then any = true end end
  local stamps = {}
  if any and vm and (ev.combos or 0) > 0 then
    local combos = plan.combos or {}
    local hpFrac = (vm.maxHp or 0) > 0 and (vm.hp or 0) / vm.maxHp or nil
    stamps = Pace.stamps(vm.team, combos, ev.bonus, hpFrac, stages)
  end
  local race2At = STAMP_AT + #stamps * STAMP_GAP + 0.1
  local dur
  if not any then dur = 0.1
  elseif #stamps == 0 then dur = RACE1_AT + RACE1 + 0.15
  else dur = race2At + RACE2 + 0.1 end
  return stamps, race2At, dur * k
end

function Present.comboTotal(ev, seq)
  local k = animK()
  local stamps, race2At, dur = {}, 0, 0
  if (ev.combos or 0) > 0 then stamps, race2At, dur = totalPlan(ev, S.plan, S.vm, k) end
  seq:Add(function(instant)
    -- The turn's real total (cascades included) lands on the combo shield plates even when skipped.
    S.comboLive = ev.combos or 0
    paintComboCount()
    if (ev.bonus or 0) > 0 and S.vm and S.vm.status then
      S.vm.status.bonusCombos = nil -- the banked combos are spent (the chip goes)
      BU.refreshTeamHp(false)
    end
    if instant or (ev.combos or 0) <= 0 then return end
    BU.passCue()   -- attacks are about to fly past any enemy that is out of reach
    -- The total replaces the per-combo labels still fading on the board (they never sit under it).
    S.view:ClearLabels()
    banner(fmtInt(ev.combos) .. (ev.combos == 1 and " Combo!" or " Combos!"), comboSubline(ev), 1, 0.85, 0.3,
      dur + 0.35 * k, "board", true)
    if Pace.bigTurn(ev.combos) then TC.bigFlash(k) end
    local stages = S.plan and S.plan.stages or {}
    for slotIdx, st in pairs(stages) do
      local c = S.cards[slotIdx]
      if c and st.total > 0 then
        c.plusPoints:Hide(); c.plusBg:Hide()
        TC.countCard(c, st.combo, RACE1 * k, RACE1_AT * k, 0.5)
        if #stamps > 0 and st.total > st.combo + 0.5 then
          TC.countCard(c, st.total, RACE2 * k, race2At * k, 0.7)
        end
      end
    end
    for i, sp in ipairs(stamps) do
      TC.stamp(i, sp.slot, sp.label, sp.mult, (STAMP_AT + (i - 1) * STAMP_GAP) * k, STAMP_LIFE * k)
    end
  end, dur)
end

-- Overkill of one hit: the core's per-target overkill (t.overkill, or t.raw = the hit before the HP clamp).
local function overkill(t)
  local over = t.overkill
  if over == nil and type(t.raw) == "number" and t.killed then over = t.raw - (t.amount or 0) end
  return (type(over) == "number" and over >= 1) and over or 0
end

-- The running total on enemy t.enemy this turn, this hit included: damage and absorbed heals apart. Also returns the
-- total before this hit (amount, overkill), where the number counts up from.
local function hitSum(t)
  local plan = S.plan
  if not plan then return t.amount or 0, overkill(t), 0, 0 end
  plan.hitSum = plan.hitSum or {}
  local key = tostring(t.enemy) .. (t.absorbed and "a" or "d")
  local sum = plan.hitSum[key] or { amount = 0, over = 0 }
  plan.hitSum[key] = sum
  local a0, o0 = sum.amount, sum.over
  sum.amount = sum.amount + (t.amount or 0)
  sum.over = sum.over + overkill(t)
  return sum.amount, sum.over, a0, o0
end

-- The text of a hit number for a running total (amount, overkill): "540 (+120)", or "+540" for an absorbed heal.
local function hitString(amount, over, absorbed)
  if absorbed then return "+" .. fmtInt(amount) end
  local str = fmtInt(amount)
  if over >= 1 then str = str .. " (+" .. fmtInt(over) .. ")" end
  return str
end

-- Text and style for an enemy's hit number: the running total of the turn's hits on it ("540 (+120)" with the
-- overkill), tagged and coloured by the hit that just landed. One size for every hit, so the merged number
-- always fits its row; WEAK! and RESIST stand out by tag and colour. The orb colour is lifted toward white so a
-- dark attribute (Wood, Shadow) still reads over the stage.
local HIT_SIZE = 21
local function hitText(t, attr)
  local amount, over = hitSum(t)
  if t.absorbed then
    return "+" .. fmtInt(amount), { size = HIT_SIZE, r = 0.4, g = 1, b = 0.4, tag = "ABSORBED", tagSize = 12,
      tagColor = { 0.55, 1, 0.45 }, merge = "absorbed" }
  end
  local str = hitString(amount, over)
  -- A killer (#7) hit: its own tag, in the hit's colour (it outranks WEAK! and RESIST as the reason the number is big).
  if t.killer then
    local r, g, b = 1, 0.62, 0.25
    if t.mult == "strong" then r, g, b = 1, 0.88, 0.3 end
    return str, { size = HIT_SIZE, r = r, g = g, b = b, tag = "KILLER", tagColor = { 1, 0.45, 0.3 }, merge = "hit" }
  end
  if t.mult == "strong" then
    return str, { size = HIT_SIZE, r = 1, g = 0.88, b = 0.3, tag = "WEAK!", tagColor = { 1, 0.55, 0.2 }, merge = "hit" }
  elseif t.mult == "weak" then
    return str, { size = HIT_SIZE, r = 0.82, g = 0.82, b = 0.88, tag = "RESIST", tagColor = { 0.72, 0.72, 0.82 },
      merge = "hit" }
  end
  local r, g, b = orbGlow(attr)
  return str, { size = HIT_SIZE, r = 0.45 + 0.55 * r, g = 0.45 + 0.55 * g, b = 0.45 + 0.55 * b, merge = "hit" }
end

-- An enemy's death: model, sounds, fade and the recruit note. Cosmetic past the vm update.
function Battle._showDefeat(ev)
  local k = animK()
  local slot = S.slots[ev.enemy]
  local e = S.vm and S.vm.enemies[ev.enemy]
  if not slot or not e then return end
  e.dead, e.hp, e.intent = true, 0, nil
  local d = enemyDef(e.key)
  creatureSound(d and d.asset, "Death")
  slot.model:SetDead(true, true)
  slot.deadShown = true
  slot.badge:Hide()
  slot.bossTag:Hide()
  slot.hp.label:Hide()   -- "0 / N" says nothing once it is dead, and the recruit note goes there
  slot.intentIcon:Hide()
  slot.intentText:Hide()
  slot.chips:Set({})
  slot.shieldPlate:Hide()
  slot.absorbPlate:Hide()
  if slot.enrageMark then slot.enrageMark:Hide() end   -- Blood Moon (Battle/Shadow.lua)
  slot.targetMark:Hide()
  slot.targetRing:Hide()
  if slot.targetFrame then for _, t in ipairs(slot.targetFrame) do t:Hide() end end
  if slot.fadeTween then slot.fadeTween.dead = true end
  slot.fadeTween = S.tw:Add(0.5 * k, function(p) slot:SetAlpha(1 - 0.65 * p) end, nil, 0.2 * k, true)
  if ev.drop then
    local c = creatureDef(ev.drop)
    local x, y = enemyCenter(ev.enemy)
    -- Low on the dead enemy (over its emptied HP bar and intent), clear of every name on the stage. The
    -- creature's name is the big line, kept inside the enemy's own column (a long name shrinks to fit), with
    -- "Recruit!" above it.
    local col = BU.enemyBox(ev.enemy)
    floatText(c and c.name or ev.drop, x, STAGE_Y + 166, { size = 14, r = 1, g = 1, b = 1, hold = 1.0, rise = 8,
      tag = "Recruit!", tagSize = 13, tagColor = { 0.5, 1, 0.5 },
      box = { left = col.left, right = col.right, top = STAGE_Y + 128, bottom = STAGE_Y + 196 } })
    play("coin")
  end
end

-- A hit stopped by a rule: the plate flashes; BLOCKED shows once per enemy per turn, above the plate.
-- An absorbed hit already shows "+N ABSORBED" with damage numbers on; with them off, ABSORBED shows once.
function Battle._ruleCue(t, slot)
  local plate = t.voided and slot.rulePlates.damageVoid or (t.resolved and slot.rulePlates.resolve
    or (t.damageAbsorbed and slot.rulePlates.damageAbsorb or (t.nullified and slot.shieldPlate or slot.absorbPlate)))
  if plate:IsShown() then
    if plate.flashTween then plate.flashTween.dead = true end
    local fr, fg, fb = 1, 0.3, 0.2
    if t.absorbed then fr, fg, fb = 0.4, 1, 0.4 end
    plate.flash:SetColorTexture(fr, fg, fb, 1)
    plate.flashTween = S.tw:Add(0.45, function(p) plate.flash:SetAlpha(0.55 * (1 - p)) end, nil, nil, true)
  end
  S.ruleShown = S.ruleShown or {}
  local key = (t.voided and "v" or (t.resolved and "r" or (t.nullified and "b" or "a"))) .. tostring(t.enemy)
  if S.ruleShown[key] then return end
  if t.absorbed and showNumbers() then return end
  S.ruleShown[key] = true
  local x = enemyCenter(t.enemy)
  local y = STAGE_Y + 84
  -- Sized to stay inside a 130 px enemy column; the plate just below says what was missing.
  if t.voided or t.resolved then
    floatText(t.voided and "VOID" or "Resolve!", x, y, { size = 18, r = 1, g = 0.8, b = 0.4, rise = 10, hold = 0.8 })
  elseif t.nullified then
    floatText("BLOCKED", x, y, { size = 19, r = 1, g = 0.42, b = 0.3, rise = 10, hold = 0.8 })
  else
    floatText("ABSORBED", x, y, { size = 18, r = 0.45, g = 1, b = 0.4, rise = 10, hold = 0.8 })
  end
end

-- Lands one hit on enemy t.enemy: HP bar, flash, wound anim, number (offset by attacker slot so
-- several hits on one enemy stay readable), and the kill when this hit was the killing one.
local function landHit(t, attr, slotIdx, followUp, pierced)
  local slot = S.slots[t.enemy]
  local e = S.vm and S.vm.enemies[t.enemy]
  if not slot or not e then return end
  e.hp = t.hp or e.hp
  slot.hp:Set(e.hp, e.maxHp, true)
  local r, g, b = orbGlow(attr)
  slot.model:Flash(r, g, b)
  if not t.nullified and not t.absorbed and not t.voided then slot.model:PlayAnim("CombatWound") end
  local x, y = enemyCenter(t.enemy)
  burst(x, y, r, g, b, 90, 0.3)
  if not t.nullified and not t.voided then TC.enemyShake(t.enemy, animK()) end
  if t.nullified or t.absorbed or t.voided or t.resolved then Battle._ruleCue(t, slot) end
  if t.nullified or t.voided then
    -- One big BLOCKED per enemy per turn (a rule cue: shown even with damage numbers off).
  elseif showNumbers() then
    local key = tostring(t.enemy) .. (t.absorbed and "a" or "d")
    local before = S.plan and S.plan.hitSum and S.plan.hitSum[key]
    local a0, o0 = before and before.amount or 0, before and before.over or 0
    local str, style = hitText(t, attr)
    local sum = S.plan and S.plan.hitSum and S.plan.hitSum[key]
    if followUp and not t.absorbed then style.tag = "FOLLOW-UP" end
    -- Void Piercer (#6): a hit that went through a damage void says so.
    if pierced and not t.absorbed and not t.killer then style.tag = "PIERCE" end
    -- The first hit's row comes from its attacker slot (19 px steps), tag beside the number, in the enemy's hit
    -- lane; later hits turn that number into the running total, so hit numbers never overlap each other or an
    -- action callout (BU.enemyHitText). The rightmost card's row (the helper's, in a team of six) is just under the
    -- name row (Revision 6), slot 1's just over the HP bar; the rows between share that span, however many cards.
    local nCards = max(2, #S.cards)
    local si = max(1, min(nCards, slotIdx or 3))
    local row = STAGE_Y + 23 + math.floor((nCards - si) * 76 / (nCards - 1) + 0.5)
    style.tagSide = style.tagSide or "left"
    style.rise = 10
    style.x = x + ((si % 2 == 0) and 10 or -10)
    local f
    if t.resolved or t.damageAbsorbed then
      f = BU.enemyHitText(t.enemy, str, style, STAGE_Y + (t.resolved and 25 or 65))
    else
      f = BU.enemyHitText(t.enemy, str, style, row)
    end
    -- #58: the number counts up from the total before this hit (one counting number per enemy, not a jump per hit).
    if f and sum and sum.amount > a0 then
      local a1, o1, absorbed = sum.amount, sum.over, t.absorbed
      TC.countHit(f, 0, 1, function(p)
        return hitString(a0 + (a1 - a0) * p, o0 + (o1 - o0) * p, absorbed)
      end, 0.3 * animK())
    end
  end
  play("hit" .. (attr and (attr:sub(1, 1):upper() .. attr:sub(2)) or ""))
  local dEv = S.plan and S.plan.defeat[t]
  if dEv then Battle._showDefeat(dEv) end
end

function Present.attack(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local c = S.cards[ev.slot]
    if c then
      S.tw:Add(0.16 * k, function(p)
        c:SetPoint("TOPLEFT", S.inner, "TOPLEFT", c.baseX, c.baseY + 10 * sin(p * pi))
      end, nil, nil, true)
      c.preview:Hide()
      c.glow:SetAlpha(0)
    end
    -- One creature voice per turn: overlapping attacks would otherwise stack five sounds.
    if not S.attackVoiced then
      local m = S.vm and S.vm.team[ev.slot]
      if m and creatureSound(creatureDef(m.key) and creatureDef(m.key).asset, "Attack") then S.attackVoiced = true end
    end
    local x0, y0 = cardCenter(ev.slot)
    local r, g, b = orbGlow(ev.attr)
    for _, t in ipairs(ev.targets or {}) do
      local x1, y1 = enemyCenter(t.enemy)
      local e = S.vm and S.vm.enemies[t.enemy]
      local pierced = ev.pierce and e and e.status and e.status.damageVoid and true or nil
      projectile(x0, y0 - 20, x1, y1, r, g, b, flightTime(k), 0, function() landHit(t, ev.attr, ev.slot, ev.followUp, pierced) end)
    end
  end, ATTACK_STAGGER * k)
end

-- Kills from attacks play when the killing projectile lands (see landHit); others play here.
function Present.enemyDefeated(ev, seq)
  if S.plan and S.plan.attached[ev] then return end
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    Battle._showDefeat(ev)
  end, 0.2 * k)
end

function Present.heal(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    S.vm.hp = ev.hp or S.vm.hp
    refreshTeamHp(true)
    refreshIntents()
    S.healPreview = 0
    if (ev.amount or 0) > 0 then
      -- Over the HP bar (the combo preview's label turns into the real amount), tagged under the veil.
      local style = BU.healStyle(S.vm.status)
      style.size, style.merge = HEAL_SIZE, "heal"
      hpText("+" .. fmtInt(ev.amount), style, CW / 2 + 90)
      burst(CW / 2 + 90, HP_Y - 14, 0.4, 1, 0.5, 90, 0.4)
    end
    if ev.cured then hpText("Cured", { size = 13, r = 0.7, g = 1, b = 0.7 }, CW / 2 - 90) end
    play("heal")
  end, 0.15 * k)
end

function Present.statusTick(ev, seq)
  local k = animK()
  -- Board mechanics: the water ticks down or recedes, fuses burn down (numbers on the bombs).
  if ev.what == "flood" then
    seq:Add(function(instant)
      if instant then return end
      S.view:PlayFloodTick(ev.flooded, ev.receded)
      if ev.receded and #ev.receded > 0 then play("convert") end
    end, (ev.receded and #ev.receded > 0) and 0.3 * k or 0.05 * k)
    return
  elseif ev.what == "cloud" then
    seq:Add(function(instant)
      if instant then return end
      S.view:TickCloud(ev.clouded, ev.expired)
    end, (ev.expired and #ev.expired > 0) and 0.3 * k or 0.05 * k)
    return
  elseif ev.what == "hide" then
    seq:Add(function(instant)
      if instant then return end
      S.view:TickHide(ev.hidden, ev.revealed)
    end, (ev.revealed and #ev.revealed > 0) and 0.25 * k or 0.05 * k)
    return
  elseif ev.what == "spin" then
    seq:Add(function(instant)
      if instant then return end
      S.view:TickSpin(ev.spun, ev.expired)
    end, (ev.expired and #ev.expired > 0) and 0.25 * k or 0.05 * k)
    return
  elseif ev.what == "tape" then
    seq:Add(function(instant)
      if instant then return end
      S.view:TickTape(ev.taped, ev.expired)
    end, (ev.expired and #ev.expired > 0) and 0.25 * k or 0.05 * k)
    return
  elseif ev.what == "dim" then
    seq:Add(function(instant)
      if instant then return end
      S.view:TickDims(ev.dimmed, ev.expired)
    end, (ev.expired and #ev.expired > 0) and 0.25 * k or 0.05 * k)
    return
  elseif ev.what == "fuse" then
    seq:Add(function(instant)
      if instant then return end
      S.view:SetFuses(ev.fuses)
    end, (ev.fuses and #ev.fuses > 0) and 0.2 * k or 0)
    return
  end
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    if ev.team then
      vm.team, vm.status = BU.deepCopy(ev.team), BU.deepCopy(ev.teamStatus)
      vm.hp, vm.maxHp, vm.rcv = ev.hp, ev.maxHp, ev.rcv
      for slot = 1, #S.cards do refreshCard(slot) end
    end
    if ev.what == "poison" and ev.amount then
      vm.hp = ev.hp or vm.hp
      refreshTeamHp(true)
      hpText("-" .. fmtInt(ev.amount), { size = 16, r = 0.75, g = 0.5, b = 1, tag = "POISON", tagColor = { 0.6, 1, 0.4 },
        merge = "poison" }, CW / 2 - 90)
    end
    if ev.expired then
      local st = vm.status
      if ev.what == "poison" then st.poison = nil
      elseif ev.what == "haste" then st.haste = nil
      elseif ev.what == "moveBonus" then st.moveBonus = nil
      elseif ev.what == "shield" then st.shield = nil
      elseif ev.what == "buff" then st.buffs = {}
      elseif ev.what == "veil" then st.veil = nil
      elseif ev.what == "atkDown" or ev.what == "rcvDown" then st[ev.what] = nil
      elseif ev.what == "awokenBind" then
        st.awokenBind = nil
        hpText("Awakenings back", { size = 14, r = 0.7, g = 0.9, b = 1 })
      elseif ev.what == "attributeChange" and vm.team[ev.slot] then
        vm.team[ev.slot].attr, vm.team[ev.slot].attributeChange = ev.attr, nil
        refreshCard(ev.slot)
      elseif ev.what == "noSkyfall" then st.noSkyfall = nil
      elseif ev.what == "bind" and ev.slot and vm.team[ev.slot] then
        vm.team[ev.slot].bound = 0
        refreshCard(ev.slot)
      elseif ev.enemy and vm.enemies[ev.enemy] then
        local e = vm.enemies[ev.enemy]
        e.status = e.status or {}
        if ev.what == "enemyShield" then e.status.shield = nil
        elseif ev.what == "absorb" then e.status.absorb = nil
        elseif ev.what == "damageVoid" or ev.what == "damageAbsorb" or ev.what == "resolve" then e.status[ev.what] = nil
        elseif ev.what == "comboShield" then e.status.comboShield = nil
        elseif ev.what == "phased" then
          -- Back in reach: the plate goes, the model and any target mark return.
          e.status.phased = nil
          BU.phaseBurst(ev.enemy)
        end
        refreshEnemy(ev.enemy)
      end
      refreshTeamHp(false)
    end
  end, (ev.what == "poison" and ev.amount) and 0.3 * k or 0)
end

function Present.cooldowns(ev, seq)
  seq:Add(function(instant)
    if instant then return end
    for slotIdx, cd in pairs(ev.cds or {}) do
      local m = S.vm.team[slotIdx]
      if m then
        m.cd = cd
        refreshCard(slotIdx)
      end
    end
  end, 0)
end

function Present.countdown(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local e = S.vm.enemies[ev.enemy]
    local slot = S.slots[ev.enemy]
    if not e or not slot then return end
    e.cd = ev.cd
    slot.badge.text:SetText(fmtInt(ev.cd))
    if ev.cd <= 1 then slot.badge.text:SetTextColor(1, 0.3, 0.2) end
    local g = slot.badge.glow
    S.tw:Add(0.3 * k, function(p)
      slot.badge.text:SetScale(1 + 0.45 * sin(p * pi))
      g:SetAlpha((ev.cd <= 0 and 0.9 or 0.45) * sin(p * pi))
    end, nil, nil, true)
  end, 0.04 * k)
end

-- The team takes a hit: the leader's own wound sound when it has one.
local function teamHitSound()
  local lead = S.vm and S.vm.team[1]
  local d = lead and creatureDef(lead.key)
  if not creatureSound(d and d.asset, "Wound") then play("teamHit") end
end

function Present.enemyAction(ev, seq)
  local k = animK()
  local hits = ev.hits or {}
  local nHits = max(1, #hits)
  local first, gap = 0.1 * k, 0.15 * k
  local dur = 0.35 * k + (nHits - 1) * gap
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    local e = vm.enemies[ev.enemy]
    local slot = S.slots[ev.enemy]
    if not e or not slot then return end
    local d = enemyDef(e.key)
    local ex, ey = enemyCenter(ev.enemy)
    if ev.preemptive then enemyCallout(ev.enemy, "Ambush!", { size = 14, r = 1, g = 0.5, b = 0.3 }) end
    if ev.action == "attack" then
      slot.model:PlayAnim("Attack1H")
      if not creatureSound(d and d.asset, "Attack") then play("enemyAttack") end
      -- Lunge toward the team.
      S.tw:Add(0.22 * k, function(p)
        slot:SetPoint("TOP", S.stage, "TOPLEFT", slot.cx or ex, -14 * sin(p * pi))
      end, nil, nil, true)
      -- Each hit lowers the team HP inside this step (state); the last re-asserts the committed HP. The number
      -- over the HP bar counts this action's hits up (one label per action, never one per hit).
      local hurt = 0
      for h, dmg in ipairs(hits) do
        local last = (h == #hits)
        S.tw:Add(0.01, function() end, function()
          shake(5, 0.25)
          local x, y = hpCenter()
          hurt = hurt + dmg
          hpText("-" .. fmtInt(hurt), { size = 20, r = 1, g = 0.32, b = 0.26, merge = "hurt" .. tostring(ev.enemy) },
            CW / 2 - 90)
          burst(x, y - 30, 1, 0.25, 0.15, 160, 0.3)
          teamHitSound()
          vm.hp = max(0, S.hp.value - dmg)
          if last then vm.hp = ev.hp or vm.hp end
          refreshTeamHp(true)
          refreshIntents()
        end, first + (h - 1) * gap)
      end
      -- #85: Herod's Whirlwind leaves orbs spinning when it lands.
      if ev.spun and #ev.spun > 0 then S.view:PlaySpin(ev.spun, ev.turns) end
    else
      slot.model:PlayAnim("SpellCastOmni")
      local label = ev.text or ev.action
      -- In the enemy's callout area under its name (Revision 6): "Curse of the Worgen" never covers a name.
      enemyCallout(ev.enemy, label, { size = 13, r = 1, g = 0.85, b = 0.5, hold = 0.6 })
      if ev.action == "transform" and BU.transformCue then BU.transformCue(ev, e, slot) end -- #76: the snake forms
      if ev.action == "revive" and BU.reviveCue then BU.reviveCue(ev) end -- #85: Scarlet Resurrection
      if ev.action == "heal" and ev.enemyHp then
        e.hp = ev.enemyHp
        slot.hp:Set(e.hp, e.maxHp, true)
        enemyCallout(ev.enemy, "+" .. fmtInt(ev.amount or 0), { size = 18, r = 0.4, g = 1, b = 0.4 })
      end
      if ev.team then
        local maxBefore = vm.maxHp
        vm.team, vm.status = BU.deepCopy(ev.team), BU.deepCopy(ev.teamStatus)
        vm.hp, vm.maxHp, vm.rcv = ev.hp, ev.maxHp, ev.rcv
        for idx = 1, #S.cards do
          refreshCard(idx)
          if ev.action == "skillDelay" and vm.team[idx] then BU.delayCue(idx) end
        end
        refreshTeamHp(false)
        -- What it did to the team, in words over the HP bar (#52): the enemy's label alone names the move only.
        local said = BU.teamActionText and BU.teamActionText(ev, vm, maxBefore) or nil
        if said then hpText(said, { size = 14, r = 1, g = 0.62, b = 0.5, hold = 0.9 }) end
      end
      local st = ev.status
      if st then
        e.status = e.status or {}
        if st.shield then e.status.shield = st.shield end
        if st.absorb then e.status.absorb = st.absorb end
        for _, key in ipairs({ "damageVoid", "damageAbsorb", "resolve" }) do if st[key] then e.status[key] = st[key] end end
        if st.comboShield then e.status.comboShield = st.comboShield end
        if st.poison then vm.status.poison = st.poison end
        if st.haste then vm.status.haste = st.haste end
        if st.atkDown then vm.status.atkDown = st.atkDown end
        if st.awokenBind then
          vm.status.awokenBind = st.awokenBind
          hpText("Awakenings off", { size = 15, r = 0.75, g = 0.75, b = 0.85 })
        end
        if st.rcvDown then vm.status.rcvDown = st.rcvDown end
        if st.atkDown or st.rcvDown then
          local cut = st.atkDown or st.rcvDown
          hpText((st.atkDown and "ATK -" or "RCV -") .. fmtInt((cut.reduce or 0) * 100) .. "%", { size = 15, r = 1, g = 0.62, b = 0.5 })
        end
        if st.phased then
          e.status.phased = st.phased
          BU.phaseBurst(ev.enemy)
        end
        if st.veil then
          vm.status.veil = st.veil
          hpText("Veiled", { size = 15, r = 0.80, g = 0.66, b = 1 })
        end
        -- status.binds (a bind of several members) lists every bound slot; status.bind is the first of them.
        local binds = type(st.binds) == "table" and st.binds or (st.bind and { st.bind }) or {}
        for _, bd in ipairs(binds) do
          if vm.team[bd.slot] then
            vm.team[bd.slot].bound = bd.turns
            refreshCard(bd.slot)
            BU.boundCue(bd.slot)   -- the card's own Bound ribbon pops (no extra label on the portrait)
          end
        end
        refreshEnemy(ev.enemy)
        refreshTeamHp(false)
      end
      -- Resists (#7): a team-wide resist ("Resisted" over the HP bar) or the members that shrugged off a bind.
      if ev.resisted == true then
        hpText("Resisted", { size = 16, r = 0.6, g = 0.9, b = 1 })
      elseif type(ev.resisted) == "table" then
        for _, slotIdx in ipairs(ev.resisted) do
          local cx, cy = cardCenter(slotIdx)
          floatText("Resisted", cx, cy - 44, { size = 13, r = 0.6, g = 0.9, b = 1, rise = 8, hold = 0.6 })
        end
      end
      if ev.changed and #ev.changed > 0 then
        local fuses
        if ev.to == "bomb" then
          fuses = {}
          for _, i in ipairs(ev.changed) do fuses[i] = ev.fuse end
        end
        S.view:PlayChanged(ev.changed, ev.to or "blight", nil, fuses)
      end
      if ev.action == "flood" and ev.cells then
        S.view:PlayFlood(ev.cells, ev.turns)
      end
      -- Locked orbs: the padlocks close on the orbs the enemy chose (a lock never changes the orb's type).
      if ev.action == "clouds" and ev.clouded and #ev.clouded > 0 then
        S.view:PlayCloud(ev.clouded, ev.turns)
        play("convert")
      end
      if ev.action == "hide" and ev.hidden and #ev.hidden > 0 then
        S.view:PlayHide(ev.hidden, ev.turns)
        play("convert")
      end
      if ev.action == "spinners" and ev.spun and #ev.spun > 0 then
        S.view:PlaySpin(ev.spun, ev.turns)
        play("convert")
      end
      if ev.action == "forceStart" and ev.cell then
        S.view:SetStartCell(ev.cell, true)
        play("convert")
      end
      if ev.startCleared then S.view:SetStartCell(nil) end
      if ev.action == "tape" and ev.taped and #ev.taped > 0 then
        S.view:PlayTape(ev.taped, ev.turns)
        play("convert")
      end
      if ev.action == "dim" and ev.dimmed and #ev.dimmed > 0 then
        S.view:PlayDim(ev.dimmed, ev.turns)
        play("convert")
      end
      if ev.action == "lock" and ev.locked and #ev.locked > 0 then
        S.view:PlayLock(ev.locked)
        play("convert")
      end
    end
  end, dur, function() S.view:FinishAnimations() end)
end

-- Binds shortened by Heal combos (#6 L-Shape Heal, #7 Recover Bind) and an Awoken Bind cut short by a 5+ Heal
-- combo (#17): the cards and the chips take the committed numbers, with a word over the HP bar.
function Present.unbind(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    for _, s in ipairs(ev.slots or {}) do
      if vm.team[s.slot] then
        vm.team[s.slot].bound = s.bound
        refreshCard(s.slot)
      end
    end
    if (ev.turns or 0) > 0 and #(ev.slots or {}) > 0 then
      hpText("Unbind -" .. fmtInt(ev.turns), { size = 15, r = 0.6, g = 1, b = 0.7 }, CW / 2 - 90)
    end
    if ev.awokenBind then
      vm.status.awokenBind = ev.awokenBind > 0 and { turns = ev.awokenBind } or nil
      hpText(ev.awokenBind > 0 and "Awoken Bind -1" or "Awakenings back", { size = 14, r = 0.7, g = 0.9, b = 1 })
    end
    refreshTeamHp(false)
  end, 0.2 * k)
end

-- Matched Poison orbs (after the heal, before the statuses): the team loses a share of max HP, shown over the HP bar
-- in venom green and tagged POISON, so it never reads as an enemy hit.
function Present.poisonOrbs(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    if (ev.amount or 0) > 0 then
      hpText("-" .. fmtInt(ev.amount), { size = 20, r = 0.62, g = 0.95, b = 0.25, tag = "POISON", tagColor = { 0.75, 1, 0.4 },
        merge = "poisonorb" }, CW / 2 - 90)
      local x, y = hpCenter()
      burst(x, y - 24, 0.55, 0.9, 0.2, 130, 0.3)
    end
    vm.hp = ev.hp or vm.hp
    refreshTeamHp(true)
    refreshIntents()
    play("teamHit")
  end, 0.3 * k)
end

-- Volatile Bombs going off (after the move, before the enemies act): each bomb flashes and turns to
-- Blight, a blast flies from it to the team HP bar, and the damage lands there.
function Present.explode(ev, seq)
  local k = animK()
  local blastT = 0.22 * k
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    S.view:PlayExplode(ev.cells or {})
    play("teamHit")
    local hx, hy = hpCenter()
    local n = #(ev.cells or {})
    local boom = 0
    for idx, i in ipairs(ev.cells or {}) do
      local bx, by = S.view:CellCenter(i)
      local ox, oy = BU.boardXY()
      local x0, y0 = ox + bx, oy + by
      local last = (idx == n)
      local dmg = ev.hits and ev.hits[idx] or 0
      projectile(x0, y0, hx + (idx - (n + 1) / 2) * 30, hy, 1, 0.5, 0.15, blastT, 0.04 * (idx - 1), function()
        if dmg > 0 then
          -- One "BOOM -N" over the HP bar that counts the blasts up.
          boom = boom + dmg
          hpText("-" .. fmtInt(boom), { size = 20, r = 1, g = 0.45, b = 0.15, tag = "BOOM", tagColor = { 1, 0.75, 0.3 },
            merge = "boom" }, CW / 2 + 90)
        end
        burst(hx, hy - 20, 1, 0.5, 0.15, 150, 0.3)
        vm.hp = max(0, S.hp.value - dmg)
        if last then
          vm.hp = ev.hp or vm.hp
          shake(6, 0.3)
          teamHitSound()
        end
        refreshTeamHp(true)
        refreshIntents()
      end)
    end
  end, 0.45 * k + blastT, function() S.view:FinishAnimations() end)
end

function Present.intent(ev, seq)
  seq:Add(function(instant)
    if instant then return end
    local e = S.vm.enemies[ev.enemy]
    if not e then return end
    e.intent = ev.intent
    if ev.cd then e.cd = ev.cd end
    refreshEnemy(ev.enemy)
  end, 0)
end

function Present.enemyStatus(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local e = S.vm.enemies[ev.enemy]
    if not e then return end
    local x, y = enemyCenter(ev.enemy)
    if ev.status == "enraged" then
      e.status = e.status or {}
      e.status.enraged = true
      S.slots[ev.enemy].model:PlayAnim("BattleRoar")
      enemyCallout(ev.enemy, "ENRAGED!", { size = 18, r = 1, g = 0.3, b = 0.2, hold = 0.7 })
      refreshEnemy(ev.enemy)
    else
      enemyCallout(ev.enemy, "!", { size = 22, r = 1, g = 0.8, b = 0.2 })
    end
  end, 0.3 * k)
end


BU.Present = Present
BU.flightTime = flightTime
BU.afterAttacks = afterAttacks
BU.buildPlan = buildPlan
BU.clearPreviews = clearPreviews
BU.landHit = landHit
