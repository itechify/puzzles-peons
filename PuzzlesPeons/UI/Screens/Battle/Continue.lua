local ADDON, ns = ...
-- Battle screen: the continue offer. When a move fells the team and the player has the Candles, the core
-- leaves the run "downed" on its floor (Game.submitMove with offerContinue) and this panel asks:
-- continue for Candles, or give up. It is painted from the saved run (run.downed), so it is there again
-- after a skipped presentation, a closed window or a /reload, and the board takes no input while it is up.
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local CW = BU.CW
local BOARD_X, BOARD_Y = BU.BOARD_X, BU.BOARD_Y
local S
BU.onState(function(s) S = s end)
local Present = BU.Present
local play = BU.play
local banner = BU.banner
local animK = BU.animK

local BOARD_W, BOARD_H = 384, 320
local PANEL_W, PANEL_H = 328, 196
local PAD = 12
local TEXT_W = PANEL_W - PAD * 2

local function build(s)
  -- A shade over the board, and the panel in its middle.
  local shade = CreateFrame("Frame", nil, s.inner)
  shade:SetSize(BOARD_W, BOARD_H)
  shade:SetPoint("TOPLEFT", s.inner, "TOPLEFT", BOARD_X, -BOARD_Y)
  shade:SetFrameLevel(s.view.frame:GetFrameLevel() + 40)
  shade:EnableMouse(true)   -- the board under it takes no clicks
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  dim:SetColorTexture(0, 0, 0, 0.62)

  local p = W.Panel(shade, "leather")
  p:SetSize(PANEL_W, PANEL_H)
  p:SetPoint("CENTER", 0, 0)
  shade.panel = p

  p.title = W.Text(p, "header", "Your team has fallen", "defeat")
  p.title:SetPoint("TOP", 0, -PAD)
  p.what = W.TextBlock(p, "highlight", TEXT_W, Theme.LINE * 2 + 4, "text")
  p.what:SetPoint("TOPLEFT", PAD, -38)
  p.what:SetJustifyH("CENTER")
  p.cost = W.Text(p, "normal", nil, "goldBright")
  p.cost:SetPoint("TOP", 0, -76)
  p.note = W.TextBlock(p, "small", TEXT_W, Theme.LINE * 2, "dim")
  p.note:SetPoint("TOPLEFT", PAD, -98)
  p.note:SetJustifyH("CENTER")
  -- One line when the team is well under the dungeon's level (#52): the offer says the price, this says the odds.
  p.warn = W.Text(p, "small", nil, "warn")
  p.warn:SetPoint("TOP", 0, -128)

  p.accept = W.Button(p, {
    text = "Continue", width = 172, height = 34, style = "primary",
    tooltip = "Continue",
    tooltipBody = { "Your team stands up with full HP on this floor. Binds, poison and the other debuffs on the team are cleared.",
      { "Enemies, their countdowns and the board stay as they are.", "dim" } },
    onClick = function() Battle._onContinue() end,
  })
  p.accept:SetPoint("BOTTOMLEFT", PAD, PAD)
  p.decline = W.Button(p, {
    text = "Give up", width = PANEL_W - PAD * 3 - 172, height = 34, style = "quiet",
    tooltip = "Give up", tooltipBody = "Ends the run as a defeat. You keep half of the XP and gold from the floors you cleared.",
    onClick = function() Battle._onGiveUp() end,
  })
  p.decline:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  shade:Hide()
  return shade
end

-- Shows or hides the offer from the saved run. Called at the end of every sync.
local function refreshContinue()
  local s = S
  if not s then return end
  local offer = UI.Data.continueOffer and UI.Data.continueOffer() or nil
  if not offer then
    if s.continue then s.continue:Hide() end
    return
  end
  s.continue = s.continue or build(s)
  local p = s.continue.panel
  p.what:SetText(offer.what)
  p.cost:SetText(offer.cost)
  p.note:SetText(offer.swift .. "\n" .. offer.left)
  p.warn:SetText(offer.warning or "")
  p.accept:SetLabel(offer.button)
  -- The Candles can be gone by now (a draw from the Recruit screen while the offer waited).
  p.accept:SetOn(offer.affordable, "You do not have the Candles for a continue any more.")
  s.continue:Show()
end
BU.refreshContinue = refreshContinue

-- True while the offer is up: the board, the cards and the hints wait for the answer.
function BU.downed()
  local run = ns.db and ns.db.run
  return run ~= nil and run.downed == true
end

function Battle._onContinue()
  local s = S
  if not s or s.busy or not BU.downed() then return end
  local events = UI.Data.continueRun()
  if not events then
    play("click")
    refreshContinue()
    return
  end
  s.continue:Hide()
  Battle._present(events)
end

function Battle._onGiveUp()
  local s = S
  if not s or s.busy or not BU.downed() then return end
  local events = UI.Data.giveUp()
  s.continue:Hide()
  if #events == 0 then
    Battle._sync(false)
    return
  end
  Battle._present(events)
end

-- The lethal move ends here instead of on the defeat: the sound of it, and the final sync brings the panel.
function Present.downed(ev, seq)
  seq:Add(function(instant)
    if S.vm then S.vm.hp = 0 end
    BU.refreshTeamHp(false)
    if not instant then play("defeat") end
  end, 0.35 * animK())
end

-- The team stands up: the snapshot the core sent (leader back in slot 1, debuffs gone), HP filling.
function Present.continue(ev, seq)
  seq:Add(function(instant)
    local vm = S.vm
    if vm and ev.team then
      vm.team, vm.status = BU.deepCopy(ev.team), BU.deepCopy(ev.teamStatus or {})
      vm.hp, vm.maxHp, vm.rcv = ev.hp, ev.maxHp, ev.rcv
      for slot = 1, #S.cards do BU.refreshCard(slot) end
      BU.refreshTeamHp(not instant)
    end
    if instant then return end
    play("heal")
    banner("Continue!", "Full HP. Binds and debuffs cleared.", 0.45, 1, 0.5, 0.9 + 0.5 * animK(), "board")
  end, 0.5 * animK())
end
