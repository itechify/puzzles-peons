local ADDON, ns = ...
-- Battle screen: rebuilding every widget from db.run, and the input lock.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local deepCopy = BU.deepCopy
local S
BU.onState(function(s) S = s end)
local runModifier = BU.runModifier
local refreshHeader = BU.refreshHeader
local layoutEnemies = BU.layoutEnemies
local refreshCard = BU.refreshCard
local refreshTeamHp = BU.refreshTeamHp
local refreshSupplies = BU.refreshSupplies
local refreshTutorial = BU.refreshTutorial
local showContextHint = BU.showContextHint

local function refreshAll(animateEnemies)
  refreshHeader()
  layoutEnemies(animateEnemies)
  for k = 1, #S.cards do refreshCard(k) end
  refreshSupplies()
  refreshTeamHp(false)
end

-- Builds the view-model from db.run (plain copies; presentation advances it from events).
local function vmFromRun(run)
  return {
    dungeon = run.dungeon, stage = run.stage, floor = run.floor, floors = run.floors, turn = run.turn,
    hp = run.hp, maxHp = run.maxHp, rcv = run.rcv,
    team = deepCopy(run.team or {}), enemies = deepCopy(run.enemies or {}),
    status = deepCopy(run.status or {}), target = run.target,
    ally = run.ally, -- #91: an ally for the rest of the run (Core/Allies.lua)
    endgame = run.endgame and deepCopy(run.endgame) or nil, -- #92
    -- Revision 4: the modifier of a Heroic run ({ key, name, text }), nil for a normal run.
    heroic = run.heroic == true and runModifier() or nil,
    -- Supplies only when this core can use them (Revision 3), else no buttons at all.
    supplies = (ns.Supplies and ns.Game and ns.Game.useSupply and type(run.supplies) == "table")
      and deepCopy(run.supplies) or nil,
  }
end

------------------------------------------------------------------------ sync and input state

local function setBusy(busy)
  S.busy = busy
  if busy and ns.Toasts then ns.Toasts.Hold() end   -- a Candle toast never sits beside a resolving move
  -- No input while the team is down and the continue offer waits for its answer (Battle/Continue.lua).
  local run = ns.db and ns.db.run
  S.view:SetInputEnabled(not busy and run ~= nil and not run.downed)
  S.skip:SetShown(busy)
  if BU.watchWake then BU.watchWake() end   -- the input watchdog watches every presentation's start and end (#115)
end

-- Rebuilds every widget from db.run (after /reload, after a skipped presentation, on show).
function Battle._sync(animateEnemies)
  local s = S
  local db = ns.db
  local run = db and db.run
  if not run then
    s.vm = nil
    s.emptyText:Show()
    s.header:Hide()
    for i = 1, 3 do s.slots[i]:Hide() end
    for k = 1, #s.cards do s.cards[k]:Hide() end
    for _, e in ipairs(s.emptySlots or {}) do e:Hide() end
    s.hp:Hide()
    for _, button in ipairs(s.supplyBtns) do button:Hide() end
    for _, v in pairs(s.views or {}) do v.frame:Hide() end
    if s.singer then s.singer:Hide(); s.singer.shown = nil end -- #76: the Disciple of Naralex (Battle/Naralex.lua)
    s.view.frame:Hide()
    if ns.UI and ns.UI.SetBoardCell then ns.UI.SetBoardCell(nil) end
    s.hint:Hide()
    return
  end
  s.emptyText:Hide()
  s.header:Show()
  s.hp:Show()
  -- The run's own board size (a leader may grant 7 x 6): the screen drives the view of that size.
  if run.board and BU.useBoard then BU.useBoard(run.board.cols, run.board.rows) end
  s.view.frame:Show()
  s.vm = vmFromRun(run)
  s.comboLive = nil
  refreshAll(animateEnemies)
  -- The scenery stands where the run's walks have brought it (#60): floor 1 shows the start of every layer, where each
  -- dungeon paints its landmark, and a new run or a /reload puts it back in step with the floor.
  if BU.Walk and BU.Walk.at then BU.Walk.at((run.floor or 1) - 1) end
  if not s.view:IsDragging() then s.view:SetBoard(run.board) end
  s.view:SetStartCell(run.startCell)
  local mt = ns.Game and ns.Game.moveTime and ns.Game.moveTime(db) or 5
  s.view:SetMoveTime(mt)
  if run.downed then
    s.hint:Hide()
  elseif not refreshTutorial() and not s.pressSkip then
    showContextHint()
  end
  setBusy(false)
  if BU.refreshContinue then BU.refreshContinue() end
end


BU.setBusy = setBusy
