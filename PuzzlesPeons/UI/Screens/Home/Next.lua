local ADDON, ns = ...
-- Home screen: the "Next:" goal line.
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local INNER = HU.INNER
local NEXT_H = HU.NEXT_H
local fmt = HU.fmt

---------------------------------------------------------------------------------------------------
-- The "Next:" goal line
---------------------------------------------------------------------------------------------------

-- What a click on the line does, for its tooltip.
local GOAL_HINT = {
  evolve = "Click to open the Team screen with it selected.",
  gold = "Click to open Supplies. Training on the Team screen is the other way to spend gold.",
  dungeon = "Click to see which dungeon that is.",
  rank = "Click to see that dungeon.", -- #99: no "rank" (the goal says "grade", as the tournament does)
  medal = "Click to see the medal and what it asks for.",
  contract = "Click to see your contract.",
  none = "Click to look at your collection on the Team screen.",
  -- #81
  train = "Click to open the Team screen with it selected.",
  awaken = "Click to open the Team screen with it selected. Upgrades unlocks the awakening.",
  draw = "Click to open Recruit.",
  daily = "Click to open today's daily.",
  -- wave 8: #83's sinks at the cap
  limitBreak = "Click to open the Team screen with it selected. The limit break is in Upgrades.",
  plus = "Click to open the Team screen with it selected. Plus points are in Upgrades.",
  -- wave 8: the "behind" goal
  replay = "Click to start that stage.",
  -- #99: after the chain
  heroic = "Click to start the Heroic run.",
  tournament = "Click to open the Ranking Tournament.",
}

-- A goal in fewer words, for when the line has room for one line only and the core's sentence needs two.
-- nil when there is no shorter way to say it (the line is then cut, and its tooltip has it in full).
local function goalShort(goal)
  local D = UI.Data
  if goal.kind == "gold" and goal.gold then
    return fmt(goal.gold) .. " gold to spend: buy Supplies or train your team."
  end
  if goal.kind == "medal" and goal.build and goal.target then -- #99: the team to build
    return "Build a team for the Restricted medal in " .. D.dungeonName(goal.target) .. "."
  end
  if goal.kind == "medal" and goal.teamNamed and goal.team and goal.target then -- #99: the team that qualifies
    return D.dungeonName(goal.target) .. " medal Restricted: Team " .. ns.Util.fmtInt(goal.team) .. " qualifies."
  end
  if goal.kind == "medal" and goal.target and goal.medal then
    for _, m in ipairs(D.medals(goal.target)) do
      if m.id == goal.medal then
        return D.dungeonName(goal.target) .. " medal " .. m.name .. ": " .. D.medalGoal(m.desc, true) .. "."
      end
    end
  end
  if goal.kind == "evolve" and goal.key and goal.ready == false then
    return "Evolve " .. D.name(goal.key) .. " before " .. (goal.heroic and "Heroic runs" or D.dungeonName(goal.dungeon)) .. "."
  end
  if goal.kind == "evolve" and goal.key and goal.into then -- #99: a new form
    return "Evolve " .. D.name(goal.key) .. ": a new form."
  end
  if goal.kind == "evolve" and goal.key then return D.name(goal.key) .. " can evolve! Open Team." end
  if goal.kind == "contract" and not goal.contract then return "Pick a recruitment contract." end
  -- #81
  if goal.kind == "train" and goal.key then return "Train " .. D.name(goal.key) .. " on the Team screen." end
  if goal.kind == "awaken" and goal.key then return "Unlock an awakening on " .. D.name(goal.key) .. "." end
  if goal.kind == "draw" then return "Enough Candles for a recruit draw." end
  if goal.kind == "daily" then return "Today's daily pays a Candle for its first win." end
  -- wave 8
  if goal.kind == "limitBreak" and goal.key then
    return "Limit break " .. D.name(goal.key) .. (goal.cap and (" to level " .. fmt(goal.cap)) or "") .. " in Upgrades."
  end
  if goal.kind == "plus" and goal.key then return "Plus points for " .. D.name(goal.key) .. " in Upgrades." end
  if goal.kind == "replay" and goal.target then
    local _, stageName = D.stageOf(goal.target, goal.stage)
    local name = stageName or D.dungeonName(goal.target)
    -- #99: the count stays on the line in its short form ("for XP" makes way for it: the longest fits one line).
    if goal.wins then
      return "Replay " .. name .. ": about " .. ns.Util.fmtInt(goal.wins) .. (goal.wins == 1 and " more win." or " more wins.")
    end
    return "Replay " .. name .. " for XP."
  end
  if goal.kind == "dungeon" and goal.target then
    -- #64: the next stage of an open dungeon, by its own name.
    local _, stageName = D.stageOf and D.stageOf(goal.target, goal.stage)
        return "Clear " .. (stageName or D.dungeonName(goal.target)) .. "."
  end
  -- #99
  if goal.kind == "heroic" and goal.target then return "Win Heroic " .. D.dungeonName(goal.target) .. " this week." end
  if goal.kind == "tournament" then return "Play this week's Ranking Tournament." end
  if goal.kind == "rank" and goal.target and goal.rank then
    return "Reach grade " .. goal.rank .. " in " .. D.dungeonName(goal.target) .. "."
  end
  return nil
end

local function goalIcon(goal)
  local D = UI.Data
  if goal.kind == "evolve" and goal.key then return D.icon(goal.key) end
  if goal.kind == "gold" or goal.kind == "train" then return Theme.Icon("gold") end
  if (goal.kind == "awaken" or goal.kind == "limitBreak" or goal.kind == "plus") and goal.key then return D.icon(goal.key) end
  if goal.kind == "draw" then return D.currency().icon end
  if goal.kind == "daily" then
    local info = D.daily and D.daily() or nil
    if info and info.icon then return info.icon end
    return Theme.Icon("chest")
  end
  if goal.kind == "tournament" and D.tournamentIcon then return D.tournamentIcon() end -- #99
  if (goal.kind == "dungeon" or goal.kind == "rank" or goal.kind == "replay" or goal.kind == "heroic") and goal.target then
    return D.dungeonIcon(D.dungeon(goal.target))
  end
  if goal.kind == "medal" and goal.medal then return D.medalIcon(goal.medal) end
  if goal.kind == "contract" then
    if goal.contract then return D.icon(goal.contract) end
    return Theme.Icon("contract")
  end
  return Theme.Icon("camp")
end

local function createNext(f)
  local b = CreateFrame("Button", nil, f)
  b:SetSize(INNER, NEXT_H)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bar = b:CreateTexture(nil, "BORDER")
  b.bar:SetPoint("TOPLEFT", 0, 0)
  b.bar:SetPoint("BOTTOMLEFT", 0, 0)
  b.bar:SetWidth(3)
  local gc = Theme.colors.goldBright
  b.bar:SetColorTexture(gc[1], gc[2], gc[3], 1)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(14, 14)
  b.icon:SetPoint("TOPLEFT", 9, -4)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.text = W.TextBlock(b, "small", INNER - 30 - 22, nil, "text")
  b.text:SetPoint("TOPLEFT", 29, -4)
  b.arrow = W.Text(b, "normalSmall", ">", "gold")
  b.arrow:SetPoint("RIGHT", -8, 0)
  local function paint(self)
    if self.ppHover then self.bg:SetColorTexture(0.42, 0.30, 0.08, 0.95) else self.bg:SetColorTexture(0.24, 0.17, 0.05, 0.9) end
  end
  b.Paint = paint
  b:SetScript("OnEnter", function(self)
    self.ppHover = true
    paint(self)
    local goal = self.goal
    if goal then
      W.Tooltip.Show(self, "Next", { goal.text, { GOAL_HINT[goal.kind] or "", "good" } })
    end
  end)
  b:SetScript("OnLeave", function(self)
    self.ppHover = false
    paint(self)
    W.Tooltip.Hide()
  end)
  b:SetScript("OnHide", function(self) self.ppHover = false end)
  b:SetScript("OnClick", function()
    W.Sound("click")
    W.Safe(f.FollowGoal, f)
  end)
  paint(b)
  b:Hide()
  return b
end

-- The home screen's "Next:" line methods (f:ShowNext, f:Highlight, f:FollowGoal), added by create (Home/Screen.lua).
local function addNextMethods(f)
  -------------------------------------------------------------------------------------------- next goal

  -- The line is shown when there is a goal, unless the message line is using its place (nextShared).
  function f:ShowNext()
    local on = self.goal ~= nil and not (self.nextShared and self.message:IsSaying())
    self.next:SetShown(on)
  end

  -- Lights up a dungeon's card: #109, a steady gold rim (no flash that fades) until the screen is left. The list paints
  -- the rim after every repaint (Home/List.lua), so it follows the card when the list scrolls.
  function f:Highlight(key)
    self.highlight = key
    -- UI pass: a stage list or a daily, event or tournament panel covers the list; close it so the card shows.
    if self.stagesOpen and self.CloseStages then self:CloseStages() end
    if self.dailyOpen and self.CloseDaily then self:CloseDaily(true) end
    if self.eventOpen and self.CloseEvent then self:CloseEvent(true) end
    if self.tournamentOpen and self.CloseTournament then self:CloseTournament(true) end
    -- #70: a card in a folded section: the section opens first.
    local D = UI.Data
    if D.homeGrouped and D.homeGrouped() and D.sectionFolded(D.sectionOf(key)) then
      D.setSectionFolded(D.sectionOf(key), false)
      self:Refresh()
    end
    local items = self.list.items
    for i = 1, #items do
      if UI.Data.dungeonKey(items[i]) == key then self.list:EnsureVisible(i) end
    end
    self.list:Refresh()
    for _, row in ipairs(self.list.cells) do
      if row:IsShown() and row.key == key then return row end
    end
    return nil
  end

  -- A click on the "Next:" line.
  function f:FollowGoal()
    local D = UI.Data
    local goal = self.goal
    if not goal then return end
    if goal.kind == "evolve" or goal.kind == "train" or goal.kind == "awaken" or goal.kind == "limitBreak" or goal.kind == "plus" then
      UI.Show("team", goal.target)
    elseif goal.kind == "draw" then
      UI.Show("recruit", "draw")
    elseif goal.kind == "daily" then
      if self.OpenDaily then self:OpenDaily() end
    elseif goal.kind == "gold" then
      if D.suppliesOn() then self:OpenSupplies() else UI.Show("team") end
    elseif goal.kind == "replay" and goal.target then
      -- Wave 8: the stage itself starts (the helper question first, when it is due), as its row's Start would.
      self:StartRun(goal.target, false, goal.stage or goal.target)
    elseif goal.kind == "heroic" and goal.target then
      -- #99: the Heroic run starts, the helper question first when it is due, as the card's Heroic Start would.
      self:StartRun(goal.target, true)
    elseif goal.kind == "tournament" then
      if self.OpenTournament then self:OpenTournament() end
    elseif goal.kind == "dungeon" or goal.kind == "rank" then
      -- #109 (F16): the line already says what to do; the click shows the card and names the button to press on it
      -- (the card's own label: Start, or Replay on a cleared dungeon). A dungeon goal is a Normal stage, so a card
      -- turned to its Heroic face turns back first.
      if goal.kind == "dungeon" and self.heroicOn[goal.target] then self.heroicOn[goal.target] = nil end
      local row = self:Highlight(goal.target)
      local start = row and row.start
      if start and start:IsShown() and start:IsOn() and start.label then
        self.message:Say("Press " .. start.label:GetText() .. " on " .. D.dungeonName(goal.target) .. ".", "gold")
      end
    elseif goal.kind == "medal" then
      local row = self:Highlight(goal.target)
      if row then
        -- The medal's own tooltip, as if it were pointed at.
        for _, m in ipairs(row.medals) do
          if m:IsShown() and m.medal and m.medal.id == goal.medal then
            W.Tooltip.Show(m, D.medalTooltip(m.medal))
          end
        end
      end
    elseif goal.kind == "contract" then
      if D.contractsUnlocked() == true and not D.contract() then
        self:OpenPicker()
      else
        local c = self.contract
        W.StopAnimations(c)
        local bright, normal = Theme.colors.borderBright, Theme.colors.border
        c:SetBackdropBorderColor(bright[1], bright[2], bright[3], 1)
        W.Animate(c, 1.2, nil, function() c:SetBackdropBorderColor(normal[1], normal[2], normal[3], 1) end)
      end
    else
      UI.Show("team")
    end
  end
end

HU.goalShort = goalShort
HU.goalIcon = goalIcon
HU.createNext = createNext
HU.addNextMethods = addNextMethods
