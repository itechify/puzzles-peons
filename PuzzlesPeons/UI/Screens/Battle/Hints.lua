local ADDON, ns = ...
-- Battle screen: the floor-1 tutorial and the one-time contextual hints.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local max = math.max
local min = math.min
local floor = math.floor
local CW = BU.CW
local STAGE_Y = BU.STAGE_Y
local STAGE_H = BU.STAGE_H
local S
BU.onState(function(s) S = s end)
local CHIP_H = BU.CHIP_H

------------------------------------------------------------------------ tutorial and hints

-- The floor-1 tutorial (guide path + scripted hints). Returns true when a tutorial hint is showing.
-- While a hint about the countdown shows, the enemies' countdown badges glow (static: no idle OnUpdate).
function Battle._hintFocus(str)
  local on = type(str) == "string" and str:lower():find("countdown", 1, true) ~= nil
  for i = 1, 3 do
    local slot = S.slots[i]
    local e = S.vm and S.vm.enemies[i]
    if slot then slot.badge.glow:SetAlpha((on and e and not e.dead) and 0.75 or 0) end
  end
end

-- Where the hint panel goes, as an inner y (top edge) for a panel h tall. Never over the board while
-- input is allowed, and never over enemy names, HP bars, intents, status chips or plates, or the
-- countdown badges. First choice: the free strip at the foot of the stage, under the lowest intent or
-- chip row. Else the band over the models, above the highest plate and below the badges. The plate and
-- chip heights mirror buildEnemySlot (HP bar at slot y 134, intent text at 150, chips at 180).
-- When neither fits: nil for a one-time hint (it waits for a later idle turn with room, see showContextHint:
-- a crowded stage is a busy moment to read, and the same text is in the enemy tooltips), but the first-run
-- tutorial must show, so it takes the team's cards (it takes no mouse, and goes when an orb is picked up).
-- Enemy labels still playing over the models ("Ambush!", an action's name, "ENRAGED!"): the band over the models
-- is theirs until they have gone (#52: a hint covered "Damage Void" on the floor that introduced it). Hit numbers
-- do not hold a hint back: they say nothing the player has to read before the next move.
local function labelsShowing()
  for _, list in pairs(S.calloutLanes or {}) do
    if #list > 0 then return true end
  end
  return false
end

local function hintTop(h, mustShow)
  local used, plateTop = 0, 132
  for i = 1, 3 do
    local slot = S.slots[i]
    if slot and slot:IsShown() then
      if slot.intentText:IsShown() then
        -- Two rows always (the line may be one row now, but a longer intent next turn needs both).
        used = max(used, 150 + 27)
      end
      local rows = slot.chips and slot.chips.rows or 0
      if rows > 0 then used = max(used, 180 + rows * CHIP_H + (rows - 1) * 2) end
      local top = 132
      if slot.phasePlate:IsShown() then top = top - 33 end
      if slot.shieldPlate:IsShown() then top = top - 33 end
      if slot.absorbPlate:IsShown() then top = top - 21 end
      for _, p in pairs(slot.rulePlates) do if p:IsShown() then top = top - 21 end end
      plateTop = min(plateTop, top)
    end
  end
  local footBottom = STAGE_Y + STAGE_H - 3
  if footBottom - (STAGE_Y + used + 3) >= h then return footBottom - h end
  local bandTop = STAGE_Y + 58
  if (STAGE_Y + plateTop - 2) - bandTop >= h then
    if mustShow or not labelsShowing() then return bandTop end
    -- The band is free once the labels are gone: BU.onFloatDone offers the hint again then.
    S.hintWaiting = true
    return nil
  end
  if not mustShow then return nil end
  return BU.TEAM_Y + max(0, floor((BU.CARD_H - h) / 2))
end

-- Shows the hint panel in the stage (see hintTop), sized to its text. The tutorial's guide path is on the
-- board, so the panel and the path never overlap. Returns false when a one-time hint (mustShow nil) has no
-- room right now.
local function showHint(str, mustShow)
  local s = S
  local hint = s.hint
  hint.text:SetText(str)
  local h = hint.text.GetStringHeight and hint.text:GetStringHeight() or 0
  if not h or h <= 0 then h = 28 end
  local ph = max(30, min(64, floor(h + 12)))
  local top = hintTop(ph, mustShow)
  if not top then return false end
  hint:SetHeight(ph)
  hint:ClearAllPoints()
  hint:SetPoint("TOP", s.inner, "TOPLEFT", CW / 2, -top)
  hint:Show()
  Battle._hintFocus(str)
  return true
end

-- The first-run tutorial (guide path on move 1, then one hint before each scripted move:
-- run.tutorial.step indexes Dungeons[d].tutorial.hints). The core ends it after the last hint, and
-- it shows on whatever floor the run is on, so hints 2 and 3 are never skipped by a quick floor clear.
local function refreshTutorial()
  local s = S
  local run = ns.db and ns.db.run
  local tut = run and run.tutorial
  local d = run and ns.Dungeons and ns.Dungeons[run.dungeon]
  local def = d and d.tutorial
  s.hintKey = nil
  if type(tut) ~= "table" or type(def) ~= "table" then
    s.view:HideGuide()
    s.hint:Hide()
    Battle._hintFocus(nil)
    return false
  end
  local step = tut.step or 1
  local hintText = def.hints and def.hints[step]
  local path = (step == 1 and run.floor == 1) and (tut.path or def.path) or nil
  if path then s.view:ShowGuide(path) else s.view:HideGuide() end
  if hintText then
    showHint(hintText, true)
    return true
  end
  s.hint:Hide()
  Battle._hintFocus(nil)
  return false
end

-- One-time contextual hints, the first time each element shows up in a battle. Flags live in
-- db.profile.tutorial (cosmetic: the UI writes them directly). Order = priority.
-- The orb types the player can see on the board: a covered orb (modifier "hidden", or under a cloud) is left out, so a hint never says "there is a
-- bomb" because of one the player cannot see.
local function seenTypes(board)
  local out = {}
  for i, t in pairs(board and board.cells or {}) do
    local m = board.mods and board.mods[i]
    local cloudy = type(board.cloud) == "table" and board.cloud[i] ~= nil
    if not (type(m) == "table" and m.hidden) and not cloudy then out[#out + 1] = t end
  end
  return out
end

local HINTS = {
  -- Revision 6: the first floor of Shadowfang says what helps against its healing tricks (run = db.run).
  { key = "shadowfang", text = "The curse and the veil cut your healing here. Healing potions heal in full, and Shadowfang Darksoul turns Shadow back into Heal.",
    when = function(_, _, run) return run ~= nil and run.dungeon == "shadowfang" and run.floor == 1 end },
  -- The same for the two board-mechanic dungeons: what the water and the bombs do, and what answers them.
  { key = "blackfathom", text = "The water rises here. Orbs under water can't match until it drains, and a Blackfathom Sea Witch drains it at once.",
    when = function(_, _, run) return run ~= nil and run.dungeon == "blackfathom" and run.floor == 1 end },
  { key = "gnomeregan", text = "Bombs tick down on the board here. Match three in a line to defuse them, or let a Mechano-Tank defuse them all.",
    when = function(_, _, run) return run ~= nil and run.dungeon == "gnomeregan" and run.floor == 1 end },
  -- #69: the Stockade's cell doors lock orbs on every floor, and the cells open when the floor is cleared.
  { key = "stockade", text = "Cell doors lock orbs here. Match a locked orb to free it. Every cell opens when the floor is cleared.",
    when = function(_, _, run) return run ~= nil and run.dungeon == "stockade" and run.floor == 1 end },
  -- #76: Wailing Caverns' druids turn into serpents, and Naralex's song on the last floor.
  { key = "wailing_caverns", text = "Druids of the Fang turn into serpents below half HP. Finish them before Serpent Form lands, or they hit harder.",
    when = function(_, _, run) return run ~= nil and run.dungeon == "wailing_caverns" and run.floor == 1 end },
  { key = "naralex", text = "The Disciple sings to wake Naralex. End each move at half HP or more and the count goes down. At 0 Mutanus is banished.",
    when = function(vm) return vm.status ~= nil and vm.status.song ~= nil end },
  -- #77: explain the Kraul's walls before the first one appears.
  { key = "razorfen_kraul", text = "Thorn walls block your drag path for two moves. Orbs behind them can still fall and match.",
    when = function(_, _, run) return run ~= nil and run.dungeon == "razorfen_kraul" and run.floor == 1 end },
  -- #85: the Scarlet Monastery. Zeal on the first floor that shows it, Whitemane at the altar, any other waiting enemy,
  -- and Herod's Whirlwind before it lands.
  { key = "scarlet_zeal", text = "Scarlet enemies hit harder for each other Scarlet enemy still standing. Bring one down and the rest hit softer at once.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.intent and e.intent.zeal then return true end end
    end },
  { key = "scarlet_whitemane", text = "Whitemane waits at the altar. When Mograine falls she steps in to raise him. Bring her down before her countdown ends.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.key == "high_inquisitor_whitemane" then return true end end
    end },
  { key = "scarlet_waiting", text = "An enemy at the back waits for its boss to fall. Until then it can't be hit and does not count down.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.waiting and e.key ~= "princess_moira" then return true end end
    end },
  -- #92: the header keeps the next color or the countdown in view after the hint goes.
  { key = "temple_statues", text = "Match Nature, then Frost, then Holy. Each statue needs its own turn.",
    when = function(vm) return select(2, ns.UI.Data.endgameClock(vm)) == "statues" end },
  { key = "temple_blood", text = "Match Heal to empty Hakkar's blood counter. When it fills, he strikes again.",
    when = function(vm) return select(2, ns.UI.Data.endgameClock(vm)) == "blood" end },
  { key = "depths_moira", text = "Moira heals Dagran when she joins. Defeat him before then and she'll stand down.",
    when = function(vm) return select(2, ns.UI.Data.endgameClock(vm)) == "moira" end },
  { key = "scarlet_whirlwind", text = "Whirlwind hits three times when its countdown ends, then sets four orbs spinning. Shield or heal before it lands.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.intent and e.intent.spin then return true end end
    end },
  -- #86: the gong can be rung while the sentry is still on the floor.
  { key = "razorfen_gong", text = "Match 5 or more Holy orbs in one set. The gong calls Tuten'kash early and adds bonus gold.",
    when = ns.UI.Data.gongWaiting },
  { key = "archaedas_guardians", text = "Archaedas wakes his guardians as his health falls. Clear the whole room to win.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if e.key == "archaedas" then return true end end
    end },
  -- #91: Zul'Farrak's stairs, the Mallet and the graves; Maraudon's waters and Celebras.
  { key = "zf_stairs", text = "Trolls come down the stairs in waves. Bly's crew wears them down, but you land the kills.",
    when = function(vm) return ns.UI.Data.floorSpec(vm, "waves") end },
  { key = "zf_mallet", text = "Defeat Velratha and the Mallet rings the gong. Gahz'rilla comes up from the pool.",
    when = function(vm) return ns.UI.Data.floorSpec(vm, "summon") end },
  { key = "maraudon_waters", text = "The water is poisoned. Orbs turn to Poison after every move. Defeat Celebras to free him.",
    when = function(vm) return ns.Allies.watersOrbs({ dungeon = vm.dungeon, ally = vm.ally }) > 0 end },
  { key = "celebras_redeemed", text = "Celebras is free. He clears the Poison off the board and heals you a little each turn.",
    when = function(vm) return vm.ally == "celebras" end },
  -- Revision 5 (Shadowfang Keep). These come first: what they explain lasts a move or two.
  { key = "phased", text = "An enemy that is out of reach can't be hit or targeted. It still counts down, so heal, shield or attack another enemy.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if BU.phased(e) and not e.waiting then return true end end -- #85: not a waiting one
    end },
  { key = "veil", text = "You are Veiled: Heal orbs heal less until the veil lifts. Skills and supplies still heal in full.",
    when = function(vm) return vm.status ~= nil and vm.status.veil ~= nil end },
  { key = "curse", text = "Curse of the Worgen turns every Heal orb on the board to Shadow when its countdown reaches 0. Match your Heal orbs first.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do
        -- #92: Siphon Flame converts Fire and has its own intent text.
        if not e.dead and e.intent and e.intent.action == "convert" and e.intent.key ~= "temple_siphon_flame" then return true end
      end
    end },
  -- Board mechanics (Rising Water, Volatile Bombs): what they do, the first time either shows up.
  { key = "flood", text = "Orbs under water can't match until it drains. You can still drag them through it. The number shows the turns left.",
    when = function(vm, board)
      if board and type(board.fx) == "table" and next(board.fx) then return true end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "flood" then return true end
      end
    end },
  { key = "bombs", text = "Bombs explode when their number runs out: they hit your team and turn to Blight. Match three in a line to defuse them.",
    when = function(vm, board)
      for _, t in ipairs(seenTypes(board)) do if t == "bomb" then return true end end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "bombs" then return true end
      end
    end },
  { key = "locks", text = "Locked orbs can't be picked up, and your orb can't pass through them. Match them in a line to break the lock, or use a skill that unlocks.",
    when = function(vm, board)
      if board and type(board.mods) == "table" then
        for i, m in pairs(board.mods) do if type(m) == "table" and m.lock and board.cells[i] then return true end end
      end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "lock" then return true end
      end
    end },
  { key = "dim", text = "Dimmed orbs can't be matched until the number on them runs out, and they break any line they sit in. You can still move them.",
    when = function(vm, board)
      if board and type(board.mods) == "table" then
        for i, m in pairs(board.mods) do if type(m) == "table" and m.unmatchable and board.cells[i] then return true end end
      end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "dim" then return true end
      end
    end },
  { key = "tape", text = "Taped cells can't be picked up and your orb can't cross them, but orbs there still match and fall. The tape peels off when its number runs out.",
    when = function(vm, board, run)
      if run and run.dungeon == "razorfen_kraul" then return false end
      if board and type(board.tape) == "table" and next(board.tape) then return true end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "tape" then return true end
      end
    end },
  { key = "clouds", text = "Clouds hide the orbs under them, but those orbs still move and match. The number shows the moves left.",
    when = function(vm, board)
      if board and type(board.cloud) == "table" and next(board.cloud) then return true end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "clouds" then return true end
      end
    end },
  { key = "hide", text = "Covered orbs hide their colour until they are matched or the cover comes off. They move and match like any other orb.",
    when = function(vm, board)
      if board and type(board.mods) == "table" then
        for i, m in pairs(board.mods) do if type(m) == "table" and m.hidden and board.cells[i] then return true end end
      end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "hide" then return true end
      end
    end },
  { key = "spinners", text = "Spinning cells turn the orb on them to the next colour with every swap you make. Plan where it ends up.",
    when = function(vm, board)
      if board and type(board.spin) == "table" and next(board.spin) then return true end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "spinners" then return true end
      end
    end },
  { key = "forceStart", text = "An orb is marked: your next move has to start from the glowing orb. Any other orb is refused.",
    when = function(vm, board, run)
      if run and run.startCell then return true end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "forceStart" then return true end
      end
    end },
  { key = "poisonOrbs", text = "Poison orbs hurt your team when you match them, a share of max HP for each orb. Leave them be, or cleanse them into Heal.",
    when = function(vm, board)
      for _, t in ipairs(seenTypes(board)) do if t == "poison" then return true end end
      for _, e in ipairs(vm.enemies) do
        if not e.dead and e.intent and e.intent.action == "poisonOrbs" then return true end
      end
    end },
  -- Enhanced orbs (#8): the sparkle, the first time one is on the board.
  { key = "enhanced", text = "Sparkling orbs are enhanced. Each one you match adds 6% to that combo's damage or healing.",
    when = function(_, board)
      if board and type(board.mods) == "table" then
        for i, m in pairs(board.mods) do if type(m) == "table" and m.plus and board.cells[i] then return true end end
      end
    end },
  { key = "active", text = "A creature's skill is READY (glowing card). Click the card to use it; it doesn't use up your move.",
    when = function(vm)
      for _, m in ipairs(vm.team) do
        if m.active and ns.Actives and ns.Actives[m.active] and (m.cd or 0) <= 0 and (m.bound or 0) <= 0 then return true end
      end
    end },
  { key = "bind", text = "A Bound creature can't attack or use its skill until the count on its card runs out.",
    when = function(vm)
      for _, m in ipairs(vm.team) do if (m.bound or 0) > 0 then return true end end
    end },
  { key = "comboShield", text = "A combo shield blocks every hit unless you make at least that many combos this turn.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.status and e.status.comboShield then return true end end
    end },
  { key = "absorb", text = "This enemy absorbs one colour: hits of that colour heal it. Attack with the others.",
    when = function(vm)
      for _, e in ipairs(vm.enemies) do if not e.dead and e.status and e.status.absorb then return true end end
    end },
  { key = "blight", text = "Blight orbs (grey skulls) do nothing when matched. Clear them out of the way, or let a skill turn them into something useful.",
    when = function(_, board)
      for _, t in ipairs(seenTypes(board)) do if t == "blight" then return true end end
    end },
  { key = "target", text = "Several enemies: click one to focus every attack on it. Click it again to clear the focus.",
    when = function(vm)
      local n = 0
      for _, e in ipairs(vm.enemies) do if not e.dead then n = n + 1 end end
      return n >= 2
    end },
}

local function showContextHint()
  local s = S
  local db = ns.db
  local p = db and db.profile
  local run = db and db.run
  if not (p and run and s.vm) or type(p.tutorial) ~= "table" then return end
  s.hintWaiting = nil
  -- A hint that found no room (see hintTop) waits here and is tried again on the next idle turn.
  local wait = s.pendingHint
  if wait and run.heroic ~= true then s.pendingHint = nil; wait = nil end
  if wait then
    if showHint(wait.text) then s.hintKey = wait.key; s.pendingHint = nil end
    return
  end
  -- A Heroic modifier met for the first time comes before everything else (Revision 4). The flag is
  -- profile.tutorial["heroic_" .. (modifier hint or key)]; UI.Data.heroicHint sets it and gives the text once.
  local D = ns.UI and ns.UI.Data
  local heroicHint = run.heroic == true and D and D.heroicHint and D.heroicHint() or nil
  if heroicHint then
    if showHint(heroicHint) then s.hintKey = "heroic" else s.pendingHint = { key = "heroic", text = heroicHint } end
    return
  end
  for _, h in ipairs(HINTS) do
    if not p.tutorial[h.key] and h.when(s.vm, run.board, run) then
      -- Flagged only once it shows: on a crowded stage it comes on a later idle turn that has room.
      if showHint(h.text) then
        p.tutorial[h.key] = true
        s.hintKey = h.key
      end
      return
    end
  end
end

local function hideHint()
  S.hint:Hide()
  S.hintKey = nil
  Battle._hintFocus(nil)
end


-- A floating text finished (Effects.lua calls this from the text's own tween, so no timer and no OnUpdate is
-- added). When a one-time hint is waiting for the labels over the models and the battle is idle, it is offered again.
function BU.onFloatDone()
  local s = S
  -- s.hiding: the screen is on its way out and is finishing every tween, this one included. A hint offered now
  -- would spend its flag unseen; the next show offers it again.
  if not (s and s.hintWaiting) or s.hiding or s.busy or s.hintKey or s.pressSkip or labelsShowing() then return end
  if not (s.view and s.view.frame:IsVisible()) or s.view:IsDragging() then return end
  local run = ns.db and ns.db.run
  if not run or run.downed or run.tutorial then return end
  showContextHint()
end

BU.refreshTutorial = refreshTutorial
BU.showContextHint = showContextHint
BU.hideHint = hideHint
