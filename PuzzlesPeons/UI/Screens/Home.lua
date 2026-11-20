local ADDON, ns = ...
-- Home: the hub. Dungeon list with state, likely drops and a Start button each, a "Continue run" banner
-- when a run is in progress, and a summary of the current team with its leader and helper skills.
-- The dungeons screen is this screen (see Dungeons.lua).

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local LINE = Theme.LINE
local WIDTH = 400
local INNER = WIDTH - G * 2          -- 384
local ROW_H, ROW_GAP = 106, 6
local LIST_H = ROW_H * 3 + ROW_GAP * 2
local BANNER_H = 36
local TEAM_H = 186
local TEXT_X = 76                    -- dungeon row: text column, right of the icon well
local TEXT_W = INNER - TEXT_X - 12   -- 296
local START_W = 88
local SIDE_W = TEXT_W - START_W - 8  -- 200: the two lines that share their height with the Start button
local MAX_DROPS = 4

local fmtInt = Util.fmtInt
local function fmt(n) return Util.fmtThousands(n or 0) end

---------------------------------------------------------------------------------------------------
-- Dungeon row
---------------------------------------------------------------------------------------------------

-- Colour for the team's level against a dungeon's recommended level.
local function levelColor(teamLevel, recommended)
  if teamLevel >= recommended then return "good" end
  if teamLevel >= recommended - 2 then return "warn" end
  return "bad"
end

local function dropDetail(drop)
  local D = UI.Data
  local text = drop.name .. "  " .. D.percent(drop.chance)
  local notes = {}
  if drop.boss and drop.firstClear then
    notes[#notes + 1] = "guaranteed on the first clear"
  elseif drop.boss then
    notes[#notes + 1] = "boss"
  end
  local bonus = math.floor(((drop.chance or 0) - (drop.base or 0)) * 100 + 0.5)
  if bonus > 0 and not (drop.boss and drop.firstClear) then
    notes[#notes + 1] = "+" .. fmtInt(bonus) .. "% from earlier misses"
  end
  if not drop.owned then
    notes[#notes + 1] = "new"
  elseif drop.maxed then
    notes[#notes + 1] = "owned, max skill: becomes gold"
  else
    notes[#notes + 1] = "owned: raises its skill level"
  end
  return text .. "  (" .. table.concat(notes, ", ") .. ")", drop.owned and "text" or "good"
end

local function rewardLines(def, key)
  local D = UI.Data
  local lines = {}
  local floors = type(def.floors) == "table" and #def.floors or 0
  lines[#lines + 1] = fmtInt(floors) .. " floors, ending in a boss."
  local teamLevel, members = D.teamLevel()
  local recommended = def.recommended or 1
  if members > 0 then
    local color = levelColor(teamLevel, recommended)
    local verdict = "Your team is ready."
    if color == "warn" then verdict = "A little low: expect a hard boss."
    elseif color == "bad" then verdict = "Too low: train your team or replay an earlier dungeon first." end
    lines[#lines + 1] = { "Recommended level " .. fmtInt(recommended) .. ". Your team averages level " ..
      fmtInt(teamLevel) .. ". " .. verdict, color }
  end
  local rw = def.rewards
  if type(rw) == "table" then
    if rw.floorXp or rw.floorGold then
      lines[#lines + 1] = "Each floor: " .. fmt(rw.floorXp) .. " XP, " .. fmt(rw.floorGold) .. " gold."
    end
    if rw.bossXp or rw.bossGold then
      lines[#lines + 1] = "Boss: " .. fmt(rw.bossXp) .. " XP, " .. fmt(rw.bossGold) .. " gold."
    end
    local state = D.dungeonState(key)
    if state.clears == 0 then
      if rw.firstClearXp or rw.firstClearGold then
        lines[#lines + 1] = { "First clear bonus: " .. fmt(rw.firstClearXp) .. " XP, " .. fmt(rw.firstClearGold) .. " gold.", "good" }
      end
      if rw.trophy then
        lines[#lines + 1] = { "First clear trophy: " .. D.itemName(rw.trophy) .. " (evolves a starter leader).", "gold" }
      end
    end
  end
  local drops, dropsLine = D.drops(key)
  if #drops > 0 then
    lines[#lines + 1] = " "
    -- The core's own summary first, then every recruit with what its drop would mean for this save.
    if dropsLine ~= "" then lines[#lines + 1] = { dropsLine, "gold" } end
    lines[#lines + 1] = { "Chance for each defeated enemy that can join:", "dim" }
    for i = 1, #drops do
      local text, color = dropDetail(drops[i])
      lines[#lines + 1] = { text, color }
    end
    lines[#lines + 1] = { "Each miss adds " .. D.pityStep() .. " to that creature's chance until it joins you.", "dim" }
  end
  lines[#lines + 1] = { "Recruits join you when you clear the dungeon. Losing keeps half the floor rewards.", "dim" }
  return lines
end

local function createRow(parent, screen)
  local row = W.Panel(parent, "leather")
  row:SetSize(INNER, ROW_H)

  local well = W.Panel(row, "inset")
  well:SetSize(56, 56)
  well:SetPoint("TOPLEFT", G + 2, -G - 2)
  row.icon = well:CreateTexture(nil, "ARTWORK")
  row.icon:SetPoint("TOPLEFT", 3, -3)
  row.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  row.well = well

  row.name = W.Text(row, "header", nil, "gold")
  row.name:SetPoint("TOPLEFT", TEXT_X, -G)
  row.name:SetJustifyH("LEFT")

  row.info = W.Text(row, "small", nil, "dim")
  row.info:SetPoint("TOPLEFT", TEXT_X, -27)
  row.info:SetJustifyH("LEFT")
  row.info:SetWidth(TEXT_W)
  if row.info.SetWordWrap then row.info:SetWordWrap(false) end

  row.blurb = W.TextBlock(row, "small", TEXT_W, LINE * 2, "text")
  row.blurb:SetPoint("TOPLEFT", TEXT_X, -42)

  -- Likely drops: a label, then up to four recruit icons with their chance.
  row.dropLabel = W.Text(row, "small", "Drops", "dim")
  row.dropLabel:SetPoint("TOPLEFT", TEXT_X, -72)
  row.drops = {}
  for i = 1, MAX_DROPS do
    local d = {}
    d.icon = row:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(16, 16)
    d.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    d.text = W.Text(row, "small", nil, "text")
    d.text:SetJustifyH("LEFT")
    row.drops[i] = d
  end
  row.dropMore = W.Text(row, "small", nil, "dim")

  row.state = W.Text(row, "small", nil, "good")
  row.state:SetPoint("TOPLEFT", TEXT_X, -89)
  row.state:SetJustifyH("LEFT")
  row.state:SetWidth(SIDE_W)
  if row.state.SetWordWrap then row.state:SetWordWrap(false) end

  row.start = W.Button(row, {
    text = "Start", width = START_W, height = 30, style = "primary",
    onClick = function() screen:StartRun(row.key) end,
    onBlocked = function(_, reason)
      if reason then screen.message:Say(reason) end
    end,
  })
  row.start:SetPoint("BOTTOMRIGHT", -G - 2, G + 1)

  -- The whole card explains the dungeon on hover: level check, rewards and every drop with its chance.
  W.Tooltip.Attach(row, function(self)
    if not self.def then return nil end
    return self.def.name, rewardLines(self.def, self.key)
  end)

  return row
end

local function updateDrops(row, key, locked)
  local D = UI.Data
  local drops = D.drops(key)
  local shown = #drops
  local more = 0
  if shown > MAX_DROPS then
    -- The last place goes to the "+N" note.
    shown = MAX_DROPS - 1
    more = #drops - shown
  end
  row.dropLabel:SetShown(#drops > 0)
  local x = TEXT_X + 38
  for i = 1, MAX_DROPS do
    local d, drop = row.drops[i], drops[i]
    local on = drop ~= nil and i <= shown
    d.icon:SetShown(on)
    d.text:SetShown(on)
    if on then
      d.icon:SetTexture(D.icon(drop.key))
      d.icon:ClearAllPoints()
      d.icon:SetPoint("TOPLEFT", row, "TOPLEFT", x, -70)
      if d.icon.SetDesaturated then d.icon:SetDesaturated(locked) end
      d.icon:SetAlpha(locked and 0.6 or 1)
      d.text:SetText(D.percent(drop.chance))
      -- A guaranteed drop is green; a chance raised by pity is gold; the rest are plain.
      local color = "text"
      if locked then color = "dim"
      elseif (drop.chance or 0) >= 0.995 then color = "good"
      elseif (drop.chance or 0) > (drop.base or 0) + 0.004 then color = "goldBright" end
      Theme.SetColor(d.text, color)
      d.text:ClearAllPoints()
      d.text:SetPoint("LEFT", d.icon, "RIGHT", 2, 0)
      x = x + 18 + 34
    end
  end
  row.dropMore:SetShown(more > 0)
  if more > 0 then
    row.dropMore:SetText("+" .. fmtInt(more))
    row.dropMore:ClearAllPoints()
    row.dropMore:SetPoint("TOPLEFT", row, "TOPLEFT", x, -72)
  end
end

local function updateRow(row, def)
  local D = UI.Data
  local key = D.dungeonKey(def)
  local state = D.dungeonState(key)
  local run = D.run()
  row.key, row.def = key, def

  row.icon:SetTexture(D.dungeonIcon(def))
  row.name:SetText(def.name or key)
  row.blurb:SetText(def.blurb or def.zone or "")

  local locked = not state.unlocked
  local floors = type(def.floors) == "table" and #def.floors or 0
  local recommended = def.recommended or 1
  local info = fmtInt(floors) .. " floors    Recommended Lv " .. fmtInt(recommended)
  local teamLevel, members = D.teamLevel()
  if members > 0 then
    local mine = "Your team: Lv " .. fmtInt(teamLevel)
    info = info .. "    " .. (locked and mine or Theme.Paint(levelColor(teamLevel, recommended), mine))
  end
  row.info:SetText(info)

  if row.icon.SetDesaturated then row.icon:SetDesaturated(locked) end
  row.icon:SetAlpha(locked and 0.5 or 1)
  W.TintPanel(row, locked and "leatherDark" or "leather")
  Theme.SetColor(row.name, locked and "dim" or "gold")
  Theme.SetColor(row.blurb, locked and "dim" or "text")

  updateDrops(row, key, locked)

  if locked then
    row.state:SetText("Locked: clear " .. (state.unlockedBy or "the previous dungeon") .. " first")
    Theme.SetColor(row.state, "bad")
  elseif state.clears > 0 then
    local text = "Cleared " .. fmtInt(state.clears) .. (state.clears == 1 and " time" or " times")
    if state.best then text = text .. "    Best: " .. fmtInt(state.best) .. " turns" end
    row.state:SetText(text)
    Theme.SetColor(row.state, "good")
  else
    -- The trophy's icon stands for it here; the tooltip names it.
    local trophy = type(def.rewards) == "table" and def.rewards.trophy or nil
    if trophy then
      row.state:SetText("|T" .. D.itemIcon(trophy) .. ":13:13|t First clear: trophy + bonus")
    else
      row.state:SetText("First clear pays a bonus")
    end
    Theme.SetColor(row.state, "goldBright")
  end

  row.start:SetTip("Start " .. (def.name or key), "Begins a run with your current team. You can leave at any time and come back to the same turn.")
  if locked then
    row.start:SetLabel("Locked")
    row.start:SetOn(false, "Clear " .. (state.unlockedBy or "the previous dungeon") .. " first.")
  elseif run then
    row.start:SetLabel("Start")
    row.start:SetOn(false, "Finish or abandon your current run first (" .. run.dungeonName .. ").")
  else
    row.start:SetLabel(state.clears > 0 and "Replay" or "Start")
    row.start:SetOn(true)
  end
end

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()

  f.header = W.Header(f, "Dungeons", INNER)
  f.header:SetPoint("TOPLEFT", G, -G)

  f.gold = W.Gold(f, "highlight")
  f.gold:SetPoint("TOPRIGHT", -G, -G + 2)
  W.Tooltip.Attach(f.gold, "Gold", "Earned in dungeons. Pays for Training and evolutions on the Team screen.")

  -- Continue banner: only while a run is in progress.
  f.continue = W.Button(f, {
    text = "Continue run", width = INNER, height = BANNER_H, style = "primary",
    tooltip = "Continue run", tooltipBody = "Back to the battle, exactly where you left it.",
    onClick = function() UI.Show("battle") end,
  })

  f.list = W.ScrollList(f, {
    width = INNER + G, height = LIST_H, rowHeight = ROW_H, gap = ROW_GAP, colWidth = INNER,
    create = function(listParent) return createRow(listParent, f) end,
    update = updateRow,
  })

  f.message = W.Message(f, INNER)

  -- Fills the space the Continue banner takes while a run is in progress.
  f.hint = W.TextBlock(f, "small", INNER - G * 4, nil, "dim")
  f.hint:SetJustifyH("CENTER")
  f.hint:SetText("Pick a dungeon to start a run. You can close the window at any time: the run is saved after every move and waits for you.")

  -- Team summary.
  local team = W.Panel(f, "leather")
  team:SetSize(INNER, TEAM_H)
  team:SetPoint("BOTTOMLEFT", G, UI.NAV_H + 6)
  f.team = team

  team.title = W.Text(team, "normal", "Your team", "gold")
  team.title:SetPoint("TOPLEFT", G + 4, -G - 4)

  team.totals = W.Text(team, "highlight", nil, "text")
  team.totals:SetPoint("LEFT", team.title, "RIGHT", 14, 0)

  team.edit = W.Button(team, {
    text = "Edit team", width = 84, height = 24, font = "small",
    tooltip = "Edit team", tooltipBody = "Change the leader, the helper and the members; train and evolve creatures.",
    onClick = function() UI.Show("team") end,
  })
  team.edit:SetPoint("TOPRIGHT", -G - 2, -G)

  team.cards = {}
  local size, gap = 52, 12
  local total = size * 5 + gap * 4
  local x0 = math.floor((INNER - total) / 2)
  for slot = 1, 5 do
    local card = W.CreatureCard(team, size, { label = true, onClick = function() UI.Show("team") end })
    card:SetPoint("TOPLEFT", x0 + (slot - 1) * (size + gap), -38)
    team.cards[slot] = card
  end

  -- Leader and helper skills: as tall as their text (one to three lines each), stacked.
  local textW = INNER - (G + 4) * 2
  team.leader = W.TextBlock(team, "small", textW, nil, "text")
  team.leader:SetPoint("TOPLEFT", G + 4, -110)
  team.helper = W.TextBlock(team, "small", textW, nil, "text")
  team.helper:SetPoint("TOPLEFT", team.leader, "BOTTOMLEFT", 0, -3)

  -- Shown instead of everything else when the saved game could not be loaded.
  f.problem = W.TextBlock(f, "highlight", INNER - G * 2, 120, "bad")
  f.problem:SetPoint("TOP", 0, -120)
  f.problem:SetJustifyH("CENTER")
  f.problem:Hide()

  function f:StartRun(key)
    local D = UI.Data
    local seed = time and time() or nil
    local run, reason = D.game("startRun", key, seed)
    if run then
      UI.Show("battle")
    else
      self.message:Say(D.reason(reason))
      W.Sound("error")
      self:Refresh()
    end
  end

  function f:RefreshTeam()
    local D = UI.Data
    local team = self.team
    local teamUids = D.team()
    local helperSlot = D.helperSlot()
    for slot = 1, 5 do
      local card = team.cards[slot]
      local entry = D.entry(teamUids[slot])
      card:SetCreature(entry)
      if slot == 1 then
        card:SetCaption("Leader", "gold")
        card.emptyTip, card.emptyTipBody = "Leader slot", "Empty. Pick a leader on the Team screen."
        card.extraTip = "Leader: its leader skill shapes the team. Click to open the Team screen."
      elseif slot == helperSlot then
        card:SetCaption(entry and "Helper" or "+ Helper", entry and "gold" or "dim")
        card.emptyTip = "Helper slot"
        card.emptyTipBody = { D.HELPER_TIP .. ", on top of the leader's.",
          { "Empty. Add a creature on the Team screen.", "dim" } }
        card.extraTip = "Helper: " .. D.HELPER_TIP:sub(1, 1):lower() .. D.HELPER_TIP:sub(2) .. ". Click to open the Team screen."
      else
        card:SetCaption(nil)
        card.emptyTip, card.emptyTipBody = "Empty slot", "Add a creature on the Team screen."
        card.extraTip = "Click to open the Team screen."
      end
    end
    local preview = D.teamPreview()
    if not preview then
      team.totals:SetText("")
      team.leader:SetText("")
      team.helper:SetText("")
      return
    end
    local text = "HP " .. fmt(preview.hp) .. "    RCV " .. fmt(preview.rcv)
    if preview.moveTime and ns.Describe and ns.Describe.seconds then
      text = text .. "    Move " .. ns.Describe.seconds(preview.moveTime)
    end
    team.totals:SetText(text)
    if preview.leaderText and preview.leaderText ~= "" then
      team.leader:SetText(Theme.Paint("gold", "Leader skill - ") .. preview.leaderText)
    else
      team.leader:SetText(Theme.Paint("dim", "No leader skill. Put a creature in the leader slot."))
    end
    if preview.helperText and preview.helperText ~= "" then
      team.helper:SetText(Theme.Paint("gold", "Helper skill - ") .. preview.helperText)
    else
      team.helper:SetText(Theme.Paint("dim", "Helper skill - none yet. Slot 5 is the helper: its leader skill also applies."))
    end
    -- Five lines between them: the leader's skill takes up to three, the helper's what is left.
    local leaderH = W.TextHeight(team.leader, 3)
    team.leader:SetHeight(leaderH)
    team.helper:SetHeight(W.TextHeight(team.helper, 5 - math.floor(leaderH / LINE + 0.5)))
  end

  function f:Refresh()
    local D = UI.Data
    local hasCore = ns.db ~= nil and ns.db.profile ~= nil and ns.Game ~= nil
    self.problem:SetShown(not hasCore)
    self.list:SetShown(hasCore)
    self.team:SetShown(hasCore)
    self.gold:SetShown(hasCore)
    if not hasCore then
      self.continue:Hide()
      self.hint:Hide()
      self.problem:SetText("Puzzles & Peons could not load its game data.\n\n" .. tostring(ns.loadError or "") ..
        "\n\nYour saved progress was not changed.")
      return
    end

    self.gold:SetAmount(D.gold())

    local run = D.run()
    local y = -G - 26
    if run then
      self.continue:SetLabel("Continue run: " .. run.dungeonName .. " (floor " ..
        fmtInt(run.floor) .. " of " .. fmtInt(run.floors) .. ")")
      self.continue:ClearAllPoints()
      self.continue:SetPoint("TOPLEFT", G, y)
      self.continue:Show()
      -- With no battle screen in this build the button would lead nowhere.
      local battle = ns.Screens.battle
      self.continue:SetOn(battle ~= nil and battle.create ~= nil, "The battle screen is not available in this build.")
      y = y - BANNER_H - 6
    else
      self.continue:Hide()
    end
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", G, y)
    self.list:SetItems(D.dungeons())
    self.hint:SetShown(run == nil)
    self.hint:SetHeight(W.TextHeight(self.hint, 3))
    self.hint:ClearAllPoints()
    self.hint:SetPoint("TOP", self, "TOP", 0, y - LIST_H - G)
    self.message:ClearAllPoints()
    self.message:SetPoint("BOTTOM", self.team, "TOP", 0, 0)

    self:RefreshTeam()
  end

  return f
end

local function show(f)
  f.message:Clear()
  f:Refresh()
end

local function hide(f)
  f.message:Clear()
end

ns.Screens.home = { create = create, show = show, hide = hide }
