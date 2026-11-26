local ADDON, ns = ...
-- Battle screen (#85, the Scarlet Monastery): Scarlet Zeal, waiting enemies and Scarlet Resurrection.
--   Zeal rides on each Scarlet enemy's intent (intent.zeal, Core: Combat.zealMult): a red chip "Zeal +30%" beside its
--   HP bar, and the intent's numbers already include it. When a Scarlet enemy falls, `intent` events bring the others'
--   numbers down.
--   A waiting enemy (e.waiting, Combat.checkWaiting) stands ghosted at the back with a "Waiting / for <name>" plate in
--   place of "Out of reach" (Battle/Shadow.lua paints both) and no countdown badge. "enemyEnters" brings it in: the
--   ghost lifts, a callout and a burst. A "revive" enemy action (Scarlet Resurrection) raises the fallen enemy in its
--   slot at the HP the event gives, with a banner.
--   Herod's Whirlwind is an attack that also leaves spinners (Present.enemyAction plays ev.spun).
-- Presentation only: every number comes from the event log or db.run.
local BU = ns.BattleUI
local fmtInt = BU.fmtInt
local animK = BU.animK
local floor = math.floor
local S
BU.onState(function(s) S = s end)
local Present = BU.Present

local I = "Interface\\Icons\\"
local ZEAL_ICON = I .. "Spell_Holy_SealOfWrath"
local GOLD = { 1, 0.82, 0.4 }

-- The enemy's chip for Scarlet Zeal (Stage.lua's statusEntries), or nil.
function BU.zealEntry(e)
  local z = type(e) == "table" and not e.dead and type(e.intent) == "table" and tonumber(e.intent.zeal) or nil
  if not z or z <= 1 then return nil end
  local p = fmtInt(floor((z - 1) * 100 + 0.5))
  return { ZEAL_ICON, "Zeal +" .. p .. "%", "+" .. p, color = { 1, 0.45, 0.32 } }
end

-- The short name of the enemy a waiting one waits for ("Mograine", "Herod").
function BU.waitingFor(e)
  local d = type(e) == "table" and e.waiting and ns.Enemies and ns.Enemies[e.waiting]
  return d and (d.short or d.name) or nil
end

-- A waiting enemy stepped in (or rose): lift the ghost and redraw its slot from the view model.
local function stepIn(i, e)
  e.waiting = nil
  local slot = S.slots and S.slots[i]
  if slot then
    slot.ghostShown = nil
    if slot.model.Flash then slot.model:Flash(1, 0.85, 0.45) end
  end
  BU.refreshEnemy(i)
end

-- "enemyEnters" (Combat.checkWaiting): a waiting enemy steps into the fight with the intent it waited with.
function Present.enemyEnters(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    local vm = S.vm
    local e = vm and vm.enemies[ev.enemy]
    if not e then return end
    if ev.intent then e.intent = ev.intent end
    if ev.cd then e.cd = ev.cd end
    stepIn(ev.enemy, e)
    if ev.emperorHp then -- #92: Moira heals the Emperor on entering.
      vm.enemies[1].hp = ev.emperorHp
      BU.refreshEnemy(1)
      BU.refreshHeader()
    end
    if instant then return end
    local x, y = BU.enemyCenter(ev.enemy)
    BU.burst(x, y, GOLD[1], GOLD[2], GOLD[3], 170, 0.45)
    if ev.restored and ev.restored > 0 then
      BU.enemyCallout(1, "+" .. ns.Util.fmtInt(ev.restored), { size = 14, r = 0.45, g = 1, b = 0.55, hold = 0.7 })
    end
    BU.enemyCallout(ev.enemy, ev.emperorHp and "For Dagran!" or "Steps in!",
      { size = 14, r = 1, g = 0.82, b = 0.4, hold = 0.7 })
    BU.play("convert")
  end, 0.35 * k)
end

-- Scarlet Resurrection landed (called from Present.enemyAction): the fallen enemy rises in its slot.
function BU.reviveCue(ev)
  local vm = S.vm
  local t = ev.target and vm and vm.enemies[ev.target]
  if not t then
    if ev.fizzled then BU.enemyCallout(ev.enemy, "No one to raise", { size = 12, r = 0.8, g = 0.8, b = 0.8, hold = 0.6 }) end
    return
  end
  t.dead, t.hp, t.status, t.risen = false, ev.enemyHp or t.hp, {}, true
  t.intent, t.cd = ev.intent or t.intent, ev.cd or t.cd
  local slot = S.slots and S.slots[ev.target]
  if slot then slot:SetAlpha(1) end
  stepIn(ev.target, t)
  local name = BU.enemyDef(t.key)
  name = name and (name.short or name.name) or t.name or ""
  BU.banner(name .. " rises!", "Scarlet Resurrection", GOLD[1], GOLD[2], GOLD[3], 0.5 + 0.8 * animK())
  local x, y = BU.enemyCenter(ev.target)
  BU.burst(x, y, 1, 0.9, 0.55, 240, 0.55)
  BU.play("heal")
end
