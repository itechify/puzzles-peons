local ADDON, ns = ...
-- Home screen: create, show and hide (ns.Screens.home).
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local LINE = HU.LINE
local INNER = HU.INNER
local LIST_H = HU.LIST_H
local BANNER_H = HU.BANNER_H
local TEAM_H = HU.TEAM_H
local TEAM_CARD_GAP = HU.TEAM_CARD_GAP
local TEAM_CARD = HU.TEAM_CARD
local TEAM_HELPER_GAP = HU.TEAM_HELPER_GAP
local CALLOUT_H = HU.CALLOUT_H
local SECTION_GAP = HU.SECTION_GAP
local TIGHT_GAP = HU.TIGHT_GAP
local NEXT_H = HU.NEXT_H
local NEXT_TIGHT_H = HU.NEXT_TIGHT_H
local MESSAGE_H = HU.MESSAGE_H
local WELL = HU.WELL
local fmtInt = ns.Util.fmtInt
local fmt = HU.fmt
local createList = HU.createList
local focusList = HU.focusList
local createContract = HU.createContract
local updateContract = HU.updateContract
local loadoutSlots = HU.loadoutSlots
local createWell = HU.createWell
local updateWell = HU.updateWell
local goalShort = HU.goalShort
local goalIcon = HU.goalIcon
local createNext = HU.createNext
local addContractMethods = HU.addContractMethods
local addSupplyMethods = HU.addSupplyMethods
local addNextMethods = HU.addNextMethods
local addHelperMethods = HU.addHelperMethods

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()
  HU.frame = f   -- #81: the away page's buttons reach Home through it

  f.header = W.Header(f, "Dungeons", INNER)
  f.header:SetPoint("TOPLEFT", G, -G)

  -- The gold tooltip also lists the five materials once the player holds one (#52): they had no inventory.
  local function materialsBody(text)
    local body = { text }
    local materials = UI.Data.materialsLine and UI.Data.materialsLine() or nil
    if materials then body[#body + 1] = { materials, "gold" } end
    return body
  end
  f.gold = W.Gold(f, "highlight")
  f.gold:SetPoint("TOPRIGHT", -G, -G + 2)
  W.Tooltip.Attach(f.gold, function()
    if UI.Data.suppliesOn() then
      return "Gold", materialsBody("Earned in dungeons and from medals. Pays for Supplies here, and for Training and evolutions on the Team screen.")
    end
    return "Gold", materialsBody("Earned in dungeons and from medals. Pays for Training and evolutions on the Team screen.")
  end)

  -- Supplies for the next run, left of the gold.
  f.wells = {}
  for i = 1, 3 do f.wells[i] = createWell(f, i) end
  f.supplyButton = W.Button(f, {
    text = "Supplies", width = HU.SUPPLY_BUTTON_W, height = WELL, font = "small", icon = Theme.Icon("supplies"),
    tooltip = "Supplies", tooltipBody = {
      "Buy potions and oils with gold and pack them for your next run.",
      { UI.Data.SUPPLY_HOW, "goldBright" }, { UI.Data.SUPPLY_BACK, "dim" } },
    onClick = function() f:OpenSupplies() end,
  })
  f.supplyButton:SetPoint("RIGHT", f.wells[1], "LEFT", -4, 0)

  f.next = createNext(f)

  -- Continue banner: only while a run is in progress.
  f.continue = W.Button(f, {
    text = "Continue run", width = INNER, height = BANNER_H, style = "primary",
    tooltip = "Continue run", tooltipBody = "Back to the battle where you left it.",
    onClick = function() UI.Show("battle") end,
  })

  f.list = createList(f)

  f.contract = createContract(f)

  f.message = W.Message(f, INNER)
  -- Where the window is at its fullest the message line borrows the "Next:" line's place for a moment.
  f.message.onChange = function() f:ShowNext() end

  -- Fills the free space under the contract panel when there is some (no run in progress).
  f.hint = W.TextBlock(f, "small", INNER - G * 4, nil, "dim")
  f.hint:SetJustifyH("CENTER")
  f.hint:SetText("Pick a dungeon to start a run. You can close the window at any time: the run is saved after every move and waits for you.")

  -- The three medal icons, named once (shown when there is a spare line).
  f.legend = W.Text(f, "small", nil, "dim")
  f.legend:SetJustifyH("CENTER")
  f.legend:SetWidth(INNER)
  if f.legend.SetWordWrap then f.legend:SetWordWrap(false) end
  f.legend:Hide()

  -- Team summary.
  local team = W.Panel(f, "leather")
  team:SetSize(INNER, TEAM_H)
  team:SetPoint("TOPLEFT", G, -(UI.CONTENT_H - UI.NAV_H - 6 - TEAM_H))   -- Refresh moves it under the stack (#109)
  f.team = team

  team.title = W.Text(team, "normal", "Your team", "gold")
  team.title:SetPoint("TOPLEFT", G + 4, -G - 4)

  -- Saved teams: once there is a second one, its tabs take the title's place (one click switches).
  team.tabs = W.TeamTabs(team, {
    tabW = 20, tabH = 18, gap = 2,
    onPick = function(picked) f:PickTeam(picked) end,
  })
  team.tabs:SetPoint("TOPLEFT", G + 4, -G - 2)
  team.tabs:Hide()

  team.totals = W.Text(team, "highlight", nil, "text")
  team.totals:SetPoint("LEFT", team.title, "RIGHT", 14, 0)

  team.edit = W.Button(team, {
    text = "Edit team", width = 84, height = 24, font = "small",
    tooltip = "Edit team", tooltipBody = {
      "Change the leader, the helper and the members; train and evolve creatures.",
      { "Save teams there and switch between them.", "dim" } },
    onClick = function() UI.Show("team") end,
  })
  team.edit:SetPoint("TOPRIGHT", -G - 2, -G)

  -- A team of six (#62): the five own cards, then the borrowed helper's card set apart by a wider gap, centred.
  -- #109: the team's awakening chips are gone from Home; the Team screen lists them.
  team.cards = {}
  local size, gap = TEAM_CARD, TEAM_CARD_GAP
  local helperSlot = UI.Data.helperSlot()
  local cardsW = size * helperSlot + gap * (helperSlot - 2) + TEAM_HELPER_GAP
  local x0 = math.floor((INNER - cardsW) / 2)
  for slot = 1, helperSlot do
    -- The helper's card opens the helper picker (#39, #61); every other card opens Team.
    local onClick = function() UI.Show("team") end
    if slot == helperSlot then onClick = function() f:HelperCardClick() end end
    local card = W.CreatureCard(team, size, { label = true, onClick = onClick })
    local x = x0 + (slot - 1) * (size + gap)
    if slot == helperSlot then x = x + TEAM_HELPER_GAP - gap end
    card:SetPoint("TOPLEFT", x, -36)
    team.cards[slot] = card
  end

  -- Leader and helper skills: as tall as their text (one to three lines each), stacked.
  local textW = INNER - (G + 4) * 2
  team.leader = W.TextBlock(team, "small", textW, nil, "text")
  team.leader:SetPoint("TOPLEFT", G + 4, -36 - TEAM_CARD - 14 - 4)
  team.helper = W.TextBlock(team, "small", textW, nil, "text")
  team.helper:SetPoint("TOPLEFT", team.leader, "BOTTOMLEFT", 0, -2)

  -- The one-time helper hint, just above the team it talks about.
  f.helperHint = W.Callout(f, {
    width = INNER, height = CALLOUT_H, text = UI.Data.HELPER_HINT,
    tooltip = "Got it", tooltipBody = "Hides this hint for good.",
    onDismiss = function()
      UI.Data.helperHintDone()
      f:Refresh()
    end,
  })
  f.helperHint:Hide()   -- Refresh places it above the contract strip and the team (#109)

  -- Shown instead of everything else when the saved game could not be loaded.
  f.problem = W.TextBlock(f, "highlight", INNER - G * 2, 120, "bad")
  f.problem:SetPoint("TOP", 0, -120)
  f.problem:SetJustifyH("CENTER")
  f.problem:Hide()
  -- #121: the way on from a save that will not load. The report has the whole error; a new game keeps the old save.
  f.problemReport = W.Button(f, {
    text = "Copy the error", width = 150, height = 28,
    tooltip = "Copy the error", tooltipBody = "Opens the problem report, with the whole error, ready to copy.",
    onClick = function() if ns.ReportUI then ns.ReportUI.Show() end end,
  })
  f.problemReport:SetPoint("TOPRIGHT", f.problem, "BOTTOM", -G / 2, -G)
  f.problemReport:Hide()
  f.problemStart = W.Button(f, {
    text = "Start a new game", width = 150, height = 28, style = "danger",
    tooltip = "Start a new game", tooltipBody = "Starts again from the beginning. The old save is kept inside the new one.",
    onClick = function() f:ConfirmStartOver() end,
  })
  f.problemStart:SetPoint("TOPLEFT", f.problem, "BOTTOM", G / 2, -G)
  f.problemStart:Hide()

  function f:ConfirmStartOver()
    W.Confirm({
      title = "Start a new game?",
      text = "Your old save is kept inside the new one, so it can be recovered later.",
      acceptText = "Start over", danger = true,
      onAccept = function()
        local ok, why = false, "this build cannot start over"
        if ns.StartOver then ok, why = ns.StartOver() end
        if ok then
          UI.Show(UI.Route())
        else
          why = tostring(why or "")
          if #why > 150 then why = why:sub(1, 147) .. "..." end
          self.problem:SetText("A new game could not be started.\n\n" .. why ..
            "\n\nYour saved progress was not changed.")
          self.problemStart:Hide()
          W.Sound("error")
        end
      end,
    })
  end

  -- Which cards show their Heroic face: [dungeon key] = true. Kept while the window lives.
  f.heroicOn = {}

  function f:SetHeroic(key, on)
    self.heroicOn[key] = on and true or nil
    self.list:Refresh()
  end

  -- stage (optional, #64): a stage key from the stage list; the card's own Start plays the dungeon's current stage.
  function f:StartRun(key, heroic, stage)
    local D = UI.Data
    -- #82: the helper question first, when it is due (Home/Helpers.lua).
    self:WithHelper(function()
      local run, reason = D.startRun(key, heroic, stage)
      if run then
        UI.Show("battle")
      else
        self.message:Say(D.reason(reason))
        W.Sound("error")
        self:Refresh()
      end
    end)
  end

  addContractMethods(f)

  addSupplyMethods(f)

  addNextMethods(f)

  if addHelperMethods then addHelperMethods(f) end
  -- #64: a card's stage list (Home/Stages.lua).
  if HU.addStageMethods then HU.addStageMethods(f) end
  -- #70: the list's sections (Home/Sections.lua).
  if HU.addSectionMethods then HU.addSectionMethods(f) end
  -- #67: today's daily dungeon, a banner in the Continue banner's place and its panel (Home/Daily.lua).
  if HU.addDailyMethods then HU.addDailyMethods(f) end
  -- #73: a holiday event's banner beside the daily's and its panel (Home/Events.lua).
  if HU.addEventMethods then HU.addEventMethods(f) end
  -- #93: the Ranking Tournament's card at the right of that row, its panel and its board (Home/Tournament.lua).
  if HU.addTournamentMethods then HU.addTournamentMethods(f) end
  -- Guild helpers (#39): a new or changed helper from a guildmate updates the slot-5 card and the open panel.
  if ns.HelperNet and ns.HelperNet.OnChange then
    ns.HelperNet.OnChange(function()
      if f:IsShown() and ns.db and ns.db.profile then
        -- With a helper picked its owner may have changed creature: the cards' medal verdicts follow too.
        local D = UI.Data
        if D.pickedHelper and D.pickedHelper() then f:Refresh() else f:RefreshTeam() end
        if f.RefreshHelpers then f:RefreshHelpers() end
      end
    end)
  end

  -------------------------------------------------------------------------------------------- team

  -- A click on a team tab: that team is the one dungeons get from now on.
  function f:PickTeam(picked)
    local D = UI.Data
    if picked.active then return end
    local ok, why = D.switchTeam(picked.index)
    if ok then
      W.Sound("tab")
    else
      self.message:Say(why)
      W.Sound("error")
    end
    -- Everything that reads the team follows: the cards' level check, the leader note, the "Next:" line.
    self:Refresh()
  end

  function f:RefreshTeam()
    local D = UI.Data
    local team = self.team
    -- The share follows the team (a new leader, another team, a level gained): sent only when it changed.
    if ns.HelperNet and ns.HelperNet.Sync then ns.HelperNet.Sync() end
    local tabs = team.tabs
    tabs:Refresh()
    local several = tabs.saved > 1
    tabs:SetShown(several)
    team.title:SetShown(not several)
    team.totals:ClearAllPoints()
    if several then
      team.totals:SetPoint("LEFT", tabs, "RIGHT", 10, 0)
    else
      team.totals:SetPoint("LEFT", team.title, "RIGHT", 14, 0)
    end
    local teamUids = D.team()
    local helperSlot = D.helperSlot()
    for slot = 1, helperSlot do
      local card = team.cards[slot]
      -- Slot 6 is never one of the player's own creatures (#62): it shows the helper borrowed for the next run.
      local entry = slot ~= helperSlot and D.entry(teamUids[slot]) or nil
      card:SetCreature(entry)
      if slot == 1 then
        card:SetCaption("Leader", "gold")
        card.emptyTip, card.emptyTipBody = "Leader slot", "Empty. Pick a leader on the Team screen."
        card.extraTip = "Leader: its leader skill shapes the team. Click to open the Team screen."
      elseif slot == helperSlot then
        card:SetCaption("Helper", "dim")   -- #82: "Helper" until one is borrowed, then "Borrowed", as on Team
        card.emptyTip = "Helper slot"
        card.emptyTipBody = { D.HELPER_TIP, { D.HELPER_HOW, "dim" } }
        card.extraTip = D.HELPER_TIP
        -- A borrowed helper (#39) shows in the slot; while helpers are on offer the caption says so.
        local note = D.helperCardNote and D.helperCardNote(entry) or nil
        if note then
          local picked = D.pickedHelper()
          if picked then
            -- leaderNote (#117): the tooltip marks the borrowed helper's leader skill as in effect.
            card:SetCreature({ key = picked.key, level = picked.level, skill = picked.skill, awoken = picked.awoken, leaderNote = "In effect" })
          end
          card:SetCaption(note.caption, note.color)
          card.emptyTip, card.emptyTipBody = note.tip, note.body
          card.extraTip = note.extra
        end
      else
        card:SetCaption(nil)
        card.emptyTip, card.emptyTipBody = "Empty slot", "Add a creature on the Team screen."
        card.extraTip = "Click to open the Team screen."
      end
    end
    local preview = D.teamPreview()
    if not preview then
      team.totals:SetText("")
      D.skillLines(team.leader, team.helper, nil)
      return
    end
    local move = (preview.moveTime and ns.Describe and ns.Describe.seconds) and
      ("Move " .. ns.Describe.seconds(preview.moveTime)) or nil
    -- The totals share their row with the title or the tabs and the Edit button: the first wording that
    -- fits (closer together, then without the move time, which the Team screen also shows).
    local left = several and (tabs:GetWidth() + 10) or ((team.title:GetStringWidth() or 0) + 14)
    local room = INNER - (G + 4) - left - 84 - (G + 2) - 6
    local hp, rcv = "HP " .. fmt(preview.hp), "RCV " .. fmt(preview.rcv)
    local tries = { hp .. "    " .. rcv .. (move and ("    " .. move) or ""),
      hp .. "  " .. rcv .. (move and ("  " .. move) or ""), hp .. "  " .. rcv }
    for i = 1, #tries do
      team.totals:SetText(tries[i])
      if (team.totals:GetStringWidth() or 0) <= room then break end
    end
    -- Each skill line ends with the members its multipliers reach ("Affects: Tidehunter, Forager."), and a
    -- skill that reaches one member or none with what it is for ("Works best with: Gnolls, Beasts.").
    -- Five lines between them: the leader's skill takes up to three, the helper's what is left.
    D.skillLines(team.leader, team.helper, preview, 5, 3)
    -- #82: the one-time helper hint above the team already says what slot 6 is for; the line under it would repeat it.
    if not preview.helper and D.helperHintDue() then team.helper:SetText("") end
  end

  function f:Refresh()
    local D = UI.Data
    local hasCore = ns.db ~= nil and ns.db.profile ~= nil and ns.Game ~= nil
    -- The wandering adventurers (#62) change once a day: the core has no clock, so the day is stamped here (UTC days).
    if hasCore and type(time) == "function" then
      local now = time()
      if type(now) == "number" then D.game("adventurerDay", math.floor(now / 86400), now) end
    end
    self.problem:SetShown(not hasCore)
    -- #121: the problem panel's buttons, only for a save that failed to load (not for a build without its core).
    local broken = not hasCore and ns.loadError ~= nil
    self.problemReport:SetShown(broken and ns.ReportUI ~= nil)
    self.problemStart:SetShown(broken and ns.CanStartOver ~= nil and ns.CanStartOver())
    self.list:SetShown(hasCore)
    self.team:SetShown(hasCore)
    self.gold:SetShown(hasCore)
    local suppliesOn = hasCore and D.suppliesOn()
    self.supplyButton:SetShown(suppliesOn)
    local capacity = suppliesOn and D.loadoutMax() or 0
    for i, well in ipairs(self.wells) do
      well:ClearAllPoints()
      well:SetPoint("TOPRIGHT", -G - 74 - (capacity - i) * (WELL + 3), -G + 4)
      well:SetShown(i <= capacity)
    end
    if not suppliesOn then self:CloseSupplies() end
    if self.CloseHelpers and not (hasCore and D.helpersOn and D.helpersOn()) then self:CloseHelpers() end
    if not hasCore then
      self.continue:Hide()
      self.hint:Hide()
      self.legend:Hide()
      self.contract:Hide()
      self.helperHint:Hide()
      self.goal = nil
      self.next:Hide()
      self:ClosePicker()
      if self.RefreshDaily then self:RefreshDaily(nil) end
      if self.RefreshEvent then self:RefreshEvent(nil) end
      if self.RefreshTournament then self:RefreshTournament(nil) end -- #93
      -- #121: a long Lua error is cut short here; the problem report has all of it.
      local err = tostring(ns.loadError or "")
      if #err > 150 then err = err:sub(1, 147) .. "..." end
      self.problem:SetText("Puzzles & Peons could not load its game data.\n\n" .. err ..
        "\n\nYour saved progress was not changed.")
      return
    end

    self.gold:SetAmount(D.gold())
    if suppliesOn then
      local slots = loadoutSlots()
      for i = 1, #self.wells do updateWell(self.wells[i], slots[i] or false) end
    end
    self:RefreshSupplies()
    if UI.RefreshNav then UI.RefreshNav() end   -- gold spent here can use up a ready evolution

    local run = D.run()
    local goal = D.nextGoal()
    self.goal = goal
    local contractH = updateContract(self)
    if self:PickerShown() and D.contractsUnlocked() ~= true then self:ClosePicker() end
    local hintDue = D.helperHintDue()
    self.helperHint:SetShown(hintDue)

    -- #67, #73, #93: with no run in progress the banner row holds today's daily, a holiday and the tournament.
    local daily = (not run) and self.DailyInfo and self:DailyInfo() or nil
    local event = (not run) and self.EventInfo and self:EventInfo() or nil
    local tourney = (not run) and self.TournamentInfo and self:TournamentInfo() or nil

    -- #109: one stack, top down: the banner row, the dungeon list, the "Next:" line, the one-time helper hint, the
    -- contract strip and the team panel under it (the strip is the panel's header). Whatever height is left over
    -- stays under the team, above the nav strip, instead of a hole between the list and the team. A message borrows
    -- the "Next:" line's place for its few seconds (with no goal it gets a line of its own there).
    local floorY = -(UI.CONTENT_H - UI.NAV_H - 6)   -- the lowest the team panel's bottom edge may go
    local function stack(gap, nextH)
      local at = {}
      local y = -G - 26
      at.banner = y
      if run or daily or event or tourney then y = y - BANNER_H - 4 end
      at.list = y
      y = y - LIST_H - gap
      at.next = y
      y = y - (goal and nextH or MESSAGE_H) - gap
      at.hint = y
      if hintDue then y = y - CALLOUT_H - 4 end
      at.contract = y
      y = y - contractH
      at.team = y
      return at, (y - TEAM_H) - floorY   -- the positions and the height left over (negative: too tall)
    end
    local gap = SECTION_GAP
    local at, spare = stack(gap, NEXT_H)
    -- At the fullest (a run, the helper hint, a contract and every banner) the gaps tighten and the goal line slims.
    local tight = goal ~= nil and spare < 0
    if tight then
      gap = TIGHT_GAP
      at, spare = stack(gap, NEXT_TIGHT_H)
    end

    if run then
      self.continue:SetLabel("Continue run: " .. run.title .. " (floor " ..
        fmtInt(run.floor) .. " of " .. fmtInt(run.floors) .. ")")
      self.continue:ClearAllPoints()
      self.continue:SetPoint("TOPLEFT", G, at.banner)
      self.continue:Show()
      -- With no battle screen in this build the button would lead nowhere.
      local battle = ns.Screens.battle
      self.continue:SetOn(battle ~= nil and battle.create ~= nil, "The battle screen is not available in this build.")
    else
      self.continue:Hide()
    end
    local bannerY = at.banner
    -- #93: the tournament's card takes the right end: half the row beside one banner, a narrow end beside two.
    local rowW = INNER
    local tourneyW = 0
    if tourney then
      local others = (daily and 1 or 0) + (event and 1 or 0)
      tourneyW = others == 0 and INNER or others == 1 and math.floor((INNER - 4) * 0.5) or HU.TOURNAMENT_NARROW
      rowW = others == 0 and 0 or (INNER - tourneyW - 4)
    end
    local dailyW = (daily and event) and math.floor((rowW - 4) * 0.5) or rowW
    if self.RefreshDaily then self:RefreshDaily(daily and bannerY or nil, daily, dailyW) end
    if self.RefreshEvent then
      local x = daily and (G + dailyW + 4) or G
      self:RefreshEvent(event and bannerY or nil, event, x, daily and (rowW - dailyW - 4) or rowW)
    end
    if self.RefreshTournament then
      self:RefreshTournament(tourney and bannerY or nil, tourney, G + INNER - tourneyW, tourneyW)
    end
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", G, at.list)
    -- #70/#77: the chain and continent groups once a zone is open (UI/Data/Zones.lua).
    self.list:SetItems(D.homeList and D.homeList() or D.dungeons())
    if self.RefreshStages then self:RefreshStages() end

    -- The "Next:" line under the list.
    local nextBar = self.next
    local extra = 0
    self.message:ClearAllPoints()
    if goal then
      nextBar.goal = goal
      nextBar.icon:SetTexture(goalIcon(goal))
      nextBar.text:SetText(Theme.Paint("gold", "Next: ") .. Theme.Paint("goldBright", goal.text))
      local textH = W.TextHeight(nextBar.text, 2)
      -- A second line of text when the goal needs it and the stack has the room; otherwise the goal in fewer
      -- words (the tooltip always has the core's full sentence).
      if textH > LINE and (tight or spare < LINE) then
        local short = goalShort(goal)
        if short then nextBar.text:SetText(Theme.Paint("gold", "Next: ") .. Theme.Paint("goldBright", short)) end
        textH = LINE
      end
      nextBar.text:SetHeight(textH)
      extra = textH - LINE
      local h = (tight and NEXT_TIGHT_H or NEXT_H) + extra
      local pad = math.floor((h - textH) / 2)
      nextBar:SetHeight(h)
      nextBar.text:ClearAllPoints()
      nextBar.text:SetPoint("TOPLEFT", 29, -pad)
      nextBar.icon:ClearAllPoints()
      nextBar.icon:SetPoint("TOPLEFT", 9, -math.floor((h - 14) / 2))
      nextBar:ClearAllPoints()
      nextBar:SetPoint("TOPLEFT", self, "TOPLEFT", G, at.next)
      nextBar:Paint()
      self.message:SetPoint("CENTER", nextBar, "CENTER", 0, 0)
    else
      self.message:SetPoint("TOP", self, "TOPLEFT", G + INNER / 2, at.next)
    end
    -- The message always borrows the goal line's place, and gives it back when it is done.
    self.nextShared = goal ~= nil
    self.message.autoClear = self.nextShared
    self:ShowNext()

    -- Under the line (moved down by its second line of text): the helper hint, the contract strip, the team.
    if hintDue then
      self.helperHint:ClearAllPoints()
      self.helperHint:SetPoint("TOPLEFT", G, at.hint - extra)
    end
    if contractH > 0 then
      self.contract:ClearAllPoints()
      self.contract:SetPoint("TOPLEFT", G, at.contract - extra)
    end
    self.team:ClearAllPoints()
    self.team:SetPoint("TOPLEFT", G, at.team - extra)

    -- #81 (review finding 11): the medals legend and the "Pick a dungeon" paragraph are gone from Home. Every medal's
    -- tooltip names it, a new player cannot earn one for ten minutes, and the paragraph said what the cards say.
    self.legend:Hide()
    self.hint:Hide()

    self:RefreshTeam()
  end

  return f
end

-- Drops the "Next:" line's pointer (the bright card) and any flash still fading.
local function clearHighlight(f)
  f.highlight = nil
  for _, row in ipairs(f.list.cells) do
    W.StopAnimations(row)
    row.glow:SetAlpha(0)
  end
  W.StopAnimations(f.contract)
  local c = Theme.colors.border
  f.contract:SetBackdropBorderColor(c[1], c[2], c[3], 1)
end

-- what (optional): "helpers" opens the helper list as well (the Team screen's slot-6 card, #62).
local function show(f, what)
  f.message:Clear()
  f:ClosePicker()
  f:CloseSupplies()
  if f.CloseHelpers then f:CloseHelpers() end
  if f.CloseDaily then f:CloseDaily(true) end
  if f.CloseEvent then f:CloseEvent(true) end
  if f.CloseTournament then f:CloseTournament(true) end -- #93
  clearHighlight(f)
  -- A Heroic run in progress (after a /reload, say): its card shows the side being played.
  local run = UI.Data.run()
  if run and run.heroic and run.key then f.heroicOn[run.key] = true end
  f:Refresh()
  focusList(f)
  -- The panel itself (it has an empty state): HelperCardClick would send an empty roster back to the Team screen.
  if what == "helpers" and f.OpenHelpers then f:OpenHelpers() end
  -- #81: the first open after an update shows "While you were away" (UI/Away.lua) once; the Ledger waits for it to close.
  local away = false
  if ns.AwayUI then W.Safe(function() away = ns.AwayUI.Check() end) end
  -- #73: Home's first show of the WoW day stamps the Innkeeper's Ledger and opens its page (UI/Ledger.lua); Home repaints
  -- under the page, so the gold and supplies it paid show at once.
  if ns.LedgerUI and not away then W.Safe(function() if ns.LedgerUI.Check() then f:Refresh() end end) end
end

local function hide(f)
  if ns.LedgerUI then ns.LedgerUI.Close() end -- #73
  if ns.AwayUI and ns.AwayUI.IsShown() then ns.AwayUI.frame:Hide() end -- #81
  f.message:Clear()
  f:ClosePicker()
  f:CloseSupplies()
  if f.CloseHelpers then f:CloseHelpers() end
  clearHighlight(f)
end

ns.Screens.home = { create = create, show = show, hide = hide }
