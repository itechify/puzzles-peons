local ADDON, ns = ...
-- Battle screen: presenting actives, supplies and floor changes, and Battle._present, which plays a log.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local CW = BU.CW
local STAGE_Y = BU.STAGE_Y
local HP_Y = BU.HP_Y
local SUP = BU.SUP
local fmtInt = BU.fmtInt
local deepCopy = BU.deepCopy
local animK = BU.animK
local S
BU.onState(function(s) S = s end)
local play = BU.play
local orbGlow = BU.orbGlow
local enemyDef = BU.enemyDef
local creatureDef = BU.creatureDef
local creatureSound = BU.creatureSound
local floatText = BU.floatText
local enemyCallout = BU.enemyCallout
local burst = BU.burst
local projectile = BU.projectile
local banner = BU.banner
local enemyCenter = BU.enemyCenter
local cardCenter = BU.cardCenter
local hpCenter = BU.hpCenter
local refreshHeader = BU.refreshHeader
local paintComboCount = BU.paintComboCount
local refreshEnemy = BU.refreshEnemy
local refreshIntents = BU.refreshIntents
local layoutEnemies = BU.layoutEnemies
local refreshCard = BU.refreshCard
local refreshTeamHp = BU.refreshTeamHp
local refreshSupplies = BU.refreshSupplies
local hideHint = BU.hideHint
local setBusy = BU.setBusy
local Present = BU.Present
local flightTime = BU.flightTime
local afterAttacks = BU.afterAttacks
local buildPlan = BU.buildPlan
local clearPreviews = BU.clearPreviews
local landHit = BU.landHit
local Pace = BU.Pace
local max = math.max
local Walk = BU.Walk
local shake = BU.shake

-- The effect records of an active or a supply (Skills effect vocabulary): board conversions, heal, damage,
-- delays and the status notes. (x0, y0) = where projectiles start; ownAttr = the user's attribute;
-- slotIdx = the user's team slot (nil for a supply).
function Battle._presentEffects(effects, seq, x0, y0, ownAttr, slotIdx)
  local k = animK()
  for _, eff in ipairs(effects or {}) do
    local kind = eff.kind
    if (kind == "convert" or kind == "spawn" or kind == "cleanse" or kind == "defuse" or kind == "makeRow"
        or kind == "makeCol") and eff.changed then
      seq:AddAsync(function(done, instant)
        if instant then done() return end
        S.view:PlayChanged(eff.changed, eff.to, done)
      end, function() S.view:FinishAnimations() end)
      if eff.cured then
        seq:Add(function(instant)
          if instant then return end
          local x, y = hpCenter()
          floatText("Cured", x, y - 10, { size = 15, r = 0.7, g = 1, b = 0.7 })
        end, 0)
      end
    elseif kind == "unlock" then
      -- Locked orbs: every padlock comes off.
      seq:Add(function(instant)
        if instant then return end
        S.view:PlayUnlock(eff.cells or {})
        if eff.cells and #eff.cells > 0 then play("convert") end
      end, (eff.cells and #eff.cells > 0) and 0.3 * k or 0.05 * k)
    elseif kind == "drain" then
      -- Rising Water: every flooded cell drains.
      seq:Add(function(instant)
        if instant then return end
        S.view:PlayDrain(eff.cells or {})
        play("convert")
      end, (eff.cells and #eff.cells > 0) and 0.35 * k or 0.1 * k)
    elseif (kind == "reroll" or kind == "boardChange") and eff.board then
      seq:AddAsync(function(done, instant)
        if instant then done() return end
        local b = ns.Board.deserialize(eff.board)
        S.view:SetModsFrom(b)   -- a reroll drops every lock, sparkle, dimming and cover; a board change keeps them on their cells
        local cur = S.view:GetCells()
        local changed = {}
        for i = 1, #b.cells do
          if cur[i] ~= b.cells[i] then changed[#changed + 1] = i end
        end
        S.view:PlayChanged(changed, b.cells, done)
      end, function() S.view:FinishAnimations() end)
    elseif kind == "heal" then
      seq:Add(function(instant)
        if instant then return end
        S.vm.hp = eff.hp or S.vm.hp
        refreshTeamHp(true)
        refreshIntents()
        local x, y = hpCenter()
        floatText("+" .. fmtInt(eff.amount or 0), x, y - 4, { size = 20, r = 0.45, g = 1, b = 0.5 })
      end, 0.3 * k)
    elseif kind == "gravity" or kind == "strike" then
      seq:Add(function(instant)
        if instant then return end
        local attr = eff.attr or ownAttr
        local r, g, b = orbGlow(attr)
        for _, t in ipairs(eff.targets or {}) do
          local x1, y1 = enemyCenter(t.enemy)
          projectile(x0, y0, x1, y1, r, g, b, flightTime(k), 0, function() landHit(t, attr, slotIdx) end)
        end
      end, afterAttacks(k))
    elseif kind == "enhance" or kind == "attributeChange" then
      Battle._presentFxEnhance(eff, seq, slotIdx) -- UI/Screens/Battle/ActiveFx.lua
    elseif kind == "haste" or kind == "addCombos" or kind == "noSkyfall" then
      Battle._presentFxStatus(eff, seq, slotIdx) -- UI/Screens/Battle/ActiveFx.lua
    elseif kind == "delay" then
      seq:Add(function(instant)
        if instant then return end
        for _, en in ipairs(eff.enemies or {}) do
          local e = S.vm.enemies[en.enemy]
          if e then
            e.cd = en.cd
            refreshEnemy(en.enemy)
            -- In the callout area, toward the countdown badge it changed (never over the name row).
            local slot = S.slots[en.enemy]
            local bx = (slot and slot.cx and slot:GetWidth()) and (slot.cx + slot:GetWidth() / 2 - 22) or (enemyCenter(en.enemy) + 40)
            enemyCallout(en.enemy, "+" .. fmtInt(eff.turns or 1), { size = 16, r = 0.6, g = 0.85, b = 1,
              tag = "DELAY", tagSide = "left", rise = 8 }, bx)
          end
        end
      end, 0.3 * k)
    else
      -- shield / buff / moveTime / cure: status chips come from the final sync.
      seq:Add(function(instant)
        if instant then return end
        local x, y = hpCenter()
        local label = (kind == "shield" and "Shielded") or (kind == "buff" and "Empowered")
          or (kind == "moveTime" and "+Time") or (kind == "cure" and "Cured")
          or (kind == "cleanse" and (eff.cured and "Cured" or "Purified")) or kind
        floatText(label, x, y - 10, { size = 15, r = 0.7, g = 0.9, b = 1 })
      end, 0.25 * k)
    end
  end
end

function Present.active(ev, seq)
  local k = animK()
  local m = S.vm and S.vm.team[ev.slot]
  local def = ns.Actives and ns.Actives[ev.skill]
  seq:Add(function(instant)
    if instant then return end
    if m then m.cd = ev.cd or m.cdMax end
    refreshCard(ev.slot)
    local c = S.cards[ev.slot]
    local r, g, b = orbGlow(m and m.attr)
    c.glow:SetVertexColor(r, g, b)
    S.tw:Add(0.6 * k, function(p) c.glow:SetAlpha(1 - p) end, nil, nil, true)
    banner(def and def.name or ev.skill, m and creatureDef(m.key) and creatureDef(m.key).name or "", r, g, b, 0.4 + 0.5 * k)
    play("active")
  end, 0.3 * k)
  local x0, y0 = cardCenter(ev.slot)
  Battle._presentEffects(ev.effects, seq, x0, y0 - 20, m and m.attr, ev.slot)
end

-- A supply used from its button (Revision 3): the button greys, a banner names it, then its effects play
-- like an active's.
function Present.supply(ev, seq)
  local k = animK()
  local def = ns.Supplies and ns.Supplies[ev.key]
  local x0, y0 = hpCenter()
  if ev.index == 1 or ev.index == 2 then
    x0 = (ev.index == 1) and (6 + SUP / 2) or (CW - 6 - SUP / 2)
    y0 = HP_Y - 2 + SUP / 2
  end
  seq:Add(function(instant)
    local list = S.vm and S.vm.supplies
    if list and list[ev.index] then list[ev.index].used = true end
    refreshSupplies()
    if instant then return end
    -- Over the board (idle while the supply plays), not over the intent lines in the stage.
    banner(def and def.name or tostring(ev.key), "Supply", 0.7, 0.9, 1, 0.4 + 0.5 * k, "board")
    burst(x0, y0, 0.7, 0.9, 1, 70, 0.35)
    play("active")
  end, 0.3 * k)
  Battle._presentEffects(ev.effects, seq, x0, y0, nil, nil)
end

-- Floor transitions (#59): a note on the stage; then, after a clear, the walk to the next floor (Battle/Walk.lua);
-- before a boss floor (its spec names a boss) the WARNING; then the next enemies step in, a boss with a short shake,
-- the BOSS banner and its Aggro voice.
function Present.floorClear(ev, seq)
  local k = animK()
  -- A recruit dropped this turn: its note gets time to be read before the walk clears the stage.
  local drop = S.plan and S.plan.drop
  seq:Add(function(instant)
    if instant then return end
    floatText("Floor " .. fmtInt(ev.floor) .. " cleared", CW / 2, STAGE_Y + 96,
      { size = 18, r = 1, g = 0.85, b = 0.3, rise = 14, hold = 0.35, keepWalk = true })
    play("floorClear")
  end, (drop and 0.85 or 0.25) * k)
end

-- #69: the Stockade's cells open when a floor is cleared (Game's "cellsOpen"): every padlock comes off before the walk.
function Present.cellsOpen(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    S.view:PlayUnlock(ev.cells or {})
    floatText("The cells open", CW / 2, STAGE_Y + 120,
      { size = 14, r = 0.8, g = 0.9, b = 1, rise = 10, hold = 0.3, keepWalk = true })
    play("convert")
  end, 0.35 * k)
end

function Present.floorStart(ev, seq)
  local k = animK()
  local vm0 = S.vm
  -- #64: the run's stage's floors (a lead-up stage has its own bosses).
  local def = vm0 and ns.Stages and ns.Stages.get(vm0.dungeon, vm0.stage) or (ns.Dungeons and vm0 and ns.Dungeons[vm0.dungeon])
  local bossFloor = Pace.bossFloors(def)[ev.floor] and true or false
  local bossName
  for _, e in ipairs(ev.enemies or {}) do
    if e.boss then
      local d = enemyDef(e.key)
      bossName = e.name or (d and d.name) or nil
    end
  end
  if S.plan and S.plan.walk then Walk.addWalk(seq, ev) end
  if bossFloor then Walk.addAlert(seq, bossName) end
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    vm.floor = ev.floor
    vm.floors = ev.floors or vm.floors
    vm.enemies = deepCopy(ev.enemies or {})
    vm.target = nil
    vm.endgame = ev.endgame and deepCopy(ev.endgame) or nil -- #92
    -- #76: Naralex's song starts with its floor (and any other floor has none).
    if vm.status then vm.status.song = ev.song and deepCopy(ev.song) or nil end
    refreshHeader()
    layoutEnemies(true)
    refreshTeamHp(false)
    local boss
    for _, e in ipairs(vm.enemies) do if e.boss then boss = e end end
    -- #91: a floor with its own banner (Zul'Farrak's stairs and Bly's double-cross) shows it in place of "BOSS".
    local spec = def and def.floors and def.floors[ev.floor]
    if type(spec) == "table" and spec.banner then
      banner(spec.banner.title, spec.banner.text or "", 1, 0.62, 0.3, 0.7 + 0.9 * k)
      play("bossWarn")
      boss = nil
    end
    if boss then
      if bossFloor then
        -- The boss steps in with a short shake as it lands.
        S.tw:Add(0.01, function() end, function() shake(4, 0.26 * max(k, 0.4)) end, 0.25 * k)
      end
      banner(ev.ring and "RING OF LAW" or "BOSS", boss.name or "", 1, 0.3, 0.2, 0.5 + 0.7 * k) -- #92
      local d = enemyDef(boss.key)
      creatureSound(d and d.asset, "Aggro")
    end
  end, 0.35 * k)
end

-- #86: mid-floor arrivals keep the existing enemies and their slot identities.
function Present.reinforcements(ev, seq)
  local k = animK()
  local hold = 0.45 + 0.65 * k
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    for _, entry in ipairs(ev.joined) do
      vm.enemies[entry.slot] = deepCopy(entry.enemy)
      -- #91: a stairs wave takes a fallen troll's slot; the slot reloads its model even for the same key.
      if S.slots[entry.slot] then S.slots[entry.slot].modelKey = nil end
    end
    layoutEnemies(false)
    local name = ev.joined[1].enemy.name
    local title, sub, col, cue -- #91: the stairs and the Mallet (Battle/Endgame.lua)
    if BU.reinforcementBanner then title, sub, col, cue = BU.reinforcementBanner(ev) end
    if title then
      banner(title, sub, col[1], col[2], col[3], hold, "board")
      play(cue)
    elseif ev.gold then
      banner("The gong rings!", name .. "  +" .. fmtInt(ev.gold) .. " gold", 1, 0.78, 0.32, hold, "board")
      play("razorfenGong")
    elseif ev.statues then -- #92
      banner("The circle opens!", name, 0.65, 1, 0.8, hold, "board")
      play("bossWarn")
    elseif ev.gong then
      banner("BOSS", name, 1, 0.38, 0.25, hold, "board")
      play("bossWarn")
    else
      local words = #ev.joined > 1 and "Two guardians awaken!" or (name .. " awakens!")
      banner(words, "", 0.65, 0.9, 1, hold, "board")
      play("hitNature")
    end
    for _, entry in ipairs(ev.joined) do
      burst(enemyCenter(entry.slot), STAGE_Y + 121, 0.8, 0.72, 0.48, 10, 0.65)
    end
    shake(4, 0.24 * max(k, 0.4))
  end, hold)
end

-- #92: these cues follow the committed encounter state and can be skipped with the rest of the log.
function Present.endgameClock(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    S.vm.endgame = { step = ev.step }
    refreshHeader()
    if ev.cue then
      local orb = ns.Orbs.info[ev.cue]
      banner(orb.name .. " statue lit", "", orb.color[1], orb.color[2], orb.color[3], 0.6, "board")
      play("convert")
    end
  end, ev.cue and 0.48 * k or 0)
end

function Present.moiraLeaves(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local e = S.vm.enemies[ev.enemy]
    e.dead, e.waiting = true, nil
    layoutEnemies(false)
    refreshHeader()
    banner("Moira stands down", "", 1, 0.83, 0.5, 0.6 + 0.3 * k, "board")
  end, 0.6 * k)
end

function Present.victory(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    local subtitle = vm and vm.dungeon == "blackrock_depths" and not vm.stage and "The Imperial Seat has fallen" or "" -- #92
    banner("Victory!", subtitle, 1, 0.85, 0.3, 0.3 + 1.1 * k)
    play("victory")
  end, 0.2 + 0.8 * k)
end

function Present.defeat(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    banner("Defeat", "Your team has fallen", 0.9, 0.3, 0.25, 0.3 + 1.1 * k)
    play("defeat")
  end, 0.2 + 0.8 * k)
end

-- Plays an event log. onDone runs after the sequence (or after it is skipped).
function Battle._present(events)
  local s = S
  events = events or {}
  -- #115: a move or skill in view with the hiding flag still on (a stale flag the shell never cleared). Left on, this
  -- presentation's end would skip its sync and the board would stay busy. Only a player's action presents (a close
  -- mid-drag commits its move without one), so the screen is not going away here.
  if s.hiding and s.frame:IsVisible() then
    if BU.markTrail then BU.markTrail("heal at move") end
    if BU.watchNote then BU.watchNote("hiding:present") end
    s.hiding = false
  end
  -- The input watchdog's record names the last log played (#115): its event types, in order, at most 16.
  local types = {}
  for k = 1, math.min(#events, 16) do types[k] = tostring(events[k].type) end
  if #events > 16 then types[#types + 1] = "+" .. (#events - 16) end
  s.lastEvents = table.concat(types, ",")
  s.lastPresentAt = GetTime and GetTime() or nil
  s.seq:Clear()
  setBusy(true)
  local progress = ns.UI.Data.presentProgress(events, true)
  clearPreviews()
  hideHint()
  s.plan = buildPlan(events)
  s.attackVoiced = false
  s.ruleShown = {}
  -- A move counts its combos up from 0 on the shield plates as they pop (an active leaves them idle).
  local hasBoard = false
  for _, ev in ipairs(events) do if ev.type == "board" then hasBoard = true end end
  s.comboLive = hasBoard and 0 or nil
  paintComboCount()
  local k = animK()
  -- Consecutive attacks overlap; one wait after the group lets the last projectiles land.
  local inAttacks = false
  for _, ev in ipairs(events) do
    local grouped = ev.type == "attack" or (ev.type == "enemyDefeated" and s.plan.attached[ev])
    if inAttacks and not grouped then
      s.seq:Wait(afterAttacks(k))
      inAttacks = false
    end
    local fn = Present[ev.type]
    if fn then fn(ev, s.seq) end
    if ev.type == "attack" then inAttacks = true end
  end
  if inAttacks then s.seq:Wait(afterAttacks(k)) end
  s.seq:Run(function()
    Battle._presentDone()
    if progress and not s.hiding then ns.Toasts.Poke() end
  end)
end

function Battle._presentDone()
  local s = S
  -- Hits and HP changes finish now; numbers, banners and fades may play out on their own.
  s.tw:FlushState()
  s.view:FinishAnimations()
  clearPreviews()
  s.plan = nil
  local db = ns.db
  if not s.hiding and s.frame:IsVisible() and db and not db.run and db.lastResult and ns.UI and ns.UI.Show then
    ns.UI.Show("results")
    return
  end
  if not s.hiding then Battle._sync(false) end
end

function Battle._skip()
  if S.busy then
    S.tw:FinishAll()
    S.seq:FinishAll()
    S.inner:SetPoint("TOPLEFT", S.frame, "TOPLEFT", 0, 0)
  end
end

