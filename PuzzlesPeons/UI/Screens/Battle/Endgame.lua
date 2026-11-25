local ADDON, ns = ...
-- Battle screen (#91, Zul'Farrak and Maraudon): allies, the corrupted waters, the stairs and the Mallet.
--   An ally (Core/Allies.lua) has a chip on the team HP bar while it fights: Sergeant Bly's crew on the stairs floor,
--   Celebras the Redeemed from his redemption to the end of the run. "allyStrike" shows the crew member's move over the
--   troll it hits, "allyHeal" a green number over the HP bar.
--   "redeemed": Celebras the Cursed rises again where he fell, now in his redeemed display, with a holy flash, a banner,
--   and every Poison orb on the board turning to Heal.
--   "watersSeep": the orbs the corrupted water turned to Poison after the move.
--   The stairs' waves and the Mallet's summon come through "reinforcements" (Battle/PresentFlow.lua), which asks
--   BU.reinforcementBanner here for their words.
-- Presentation only: every number comes from the event log or db.run.
local BU = ns.BattleUI
local fmtInt = BU.fmtInt
local animK = BU.animK
local S
BU.onState(function(s) S = s end)
local Present = BU.Present

local HOLY = { 1, 0.9, 0.55 }

-- The ally fighting in the view model: the run's own (vm.ally) first, else the current floor's.
function BU.allyKey(vm)
  if not vm then return nil end
  if vm.ally and ns.Allies.def(vm.ally) then return vm.ally end
  local spec = ns.Stages and ns.Stages.floors({ dungeon = vm.dungeon, stage = vm.stage })[vm.floor or 0]
  return type(spec) == "table" and ns.Allies.def(spec.ally) and spec.ally or nil
end

-- The team HP bar's chip while an ally fights (Team.lua's buff side).
function BU.allyChips(vm, good)
  local key = BU.allyKey(vm)
  local a = key and ns.Allies.def(key)
  if not a then return end
  good[#good + 1] = { a.icon, a.name, "", color = { 0.6, 1, 0.65 } }
end

-- The words of a mid-floor arrival (Present.reinforcements): title, subtitle, colour and sound, or nil for the others.
function BU.reinforcementBanner(ev)
  local name = ev.joined and ev.joined[1] and ev.joined[1].enemy.name or ""
  if ev.summon == "mallet" then
    return "The Mallet rings!", name .. " rises from the pool", { 0.55, 0.85, 1 }, "razorfenGong"
  end
  if ev.wave then
    local last = ev.waves and ev.wave >= ev.waves
    return last and "The last wave!" or ("Wave " .. fmtInt(ev.wave) .. " of " .. fmtInt(ev.waves or ev.wave)),
      last and "Nekrum and Sezz'ziz come down the stairs" or "More trolls pour down the stairs",
      { 1, 0.62, 0.3 }, last and "bossWarn" or "timerWarn"
  end
  return nil
end

------------------------------------------------------------------------ presentation

-- Celebras the Cursed falls and is redeemed: his model rises in the redeemed display where he fell.
function Present.redeemed(ev, seq)
  local k = animK()
  local a = ns.Allies.def(ev.ally)
  seq:Add(function(instant)
    local vm = S.vm
    if not vm then return end
    vm.ally = ev.ally
    BU.refreshTeamHp(false)
    if ev.changed and #ev.changed > 0 then S.view:PlayChanged(ev.changed, "heal") end
    if instant then return end
    local slot = S.slots and S.slots[ev.enemy]
    if slot and a then
      slot.modelKey = "ally:" .. ev.ally
      slot.model:SetCreature(ev.ally, a.icon)
      slot:SetAlpha(1)
      if slot.model.Flash then slot.model:Flash(HOLY[1], HOLY[2], HOLY[3]) end
      slot.model:PlayAnim("SpellCastOmni")
    end
    local x, y = BU.enemyCenter(ev.enemy)
    BU.burst(x, y, HOLY[1], HOLY[2], HOLY[3], 240, 0.6)
    -- On the board, like the arrivals' banners: the stage carries the recruit note for his drop.
    -- Heroic Foul Waters keeps the water foul after the redemption (Allies.watersOrbs), so the words say so.
    local d = ns.Dungeons[vm.dungeon]
    local m = vm.heroic and d and type(d.heroic) == "table" and d.heroic.modifier or nil
    local foul = m and m.key == "foulWaters" and m.lasting and true or false
    BU.banner((a and a.short or "Celebras") .. " is redeemed!",
      foul and "But the water here stays foul" or "The poison runs out of the water", 0.55, 1, 0.65, 0.8 + 1.1 * k, "board")
    BU.play("victory")
  end, 0.5 + 1.0 * k)
end

-- The corrupted water: the orbs it turned to Poison after the move.
function Present.watersSeep(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if ev.changed and #ev.changed > 0 then S.view:PlayChanged(ev.changed, "poison") end
    if instant then return end
    BU.play("convert")
  end, 0.25 * k)
end

-- An ally strikes: the crew member's move over the enemy, and the HP it took.
function Present.allyStrike(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    local vm = S.vm
    local e = vm and vm.enemies[ev.enemy]
    if not e then return end
    e.hp = ev.hp
    BU.refreshEnemy(ev.enemy)
    if instant then return end
    local label = ev.move and ((ev.short or ev.who) .. ": " .. ev.move) or ev.who
    BU.enemyCallout(ev.enemy, label, { size = 13, r = 0.6, g = 1, b = 0.65, hold = 0.6 })
    BU.enemyHitText(ev.enemy, fmtInt(ev.amount or 0), { size = 18, r = 0.7, g = 1, b = 0.7 })
    local x, y = BU.enemyCenter(ev.enemy)
    BU.burst(x, y, 0.6, 1, 0.65, 120, 0.3)
    BU.play("hit")
  end, 0.35 * k)
end

-- An ally heals the team.
function Present.allyHeal(ev, seq)
  local k = animK()
  local a = ns.Allies.def(ev.ally)
  seq:Add(function(instant)
    local vm = S.vm
    if not vm then return end
    vm.hp = ev.hp or vm.hp
    BU.refreshTeamHp(true)
    if instant then return end
    BU.hpText("+" .. fmtInt(ev.amount or 0) .. " " .. (a and a.short or ""), { size = 16, r = 0.55, g = 1, b = 0.6 },
      BU.CW / 2 + 90)
    BU.play("heal")
  end, 0.25 * k)
end
