local ADDON, ns = ...
-- Home: the hub. Top to bottom: a "Continue run" banner while a run is in progress, the dungeon list (state,
-- likely drops, three medals and a Start button each), the recruitment contract panel (locked / choose /
-- target with progress), the one-time helper hint, and a summary of the current team with its leader and
-- helper skills. The contract picker is a modal list over the content area.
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
local ROW_H, ROW_GAP = 80, 4
local LIST_H = ROW_H * 3 + ROW_GAP * 2   -- 248
local BANNER_H = 32
local TEAM_H = 172
local TEAM_CARD, TEAM_CARD_GAP = 48, 12
local TEXT_X = 68                    -- dungeon row: text column, right of the icon well
local TEXT_W = INNER - TEXT_X - 12   -- 304
local START_W = 88
local SIDE_W = TEXT_W - START_W - 6  -- 210: the two lines that share their height with the Start button
local MAX_DROPS = 4
local MEDAL, MEDAL_GAP = 20, 3
local CONTRACT_H, CONTRACT_LOCKED_H = 58, 28
local CALLOUT_H = 32
local SECTION_GAP = 6

-- Contract picker (a modal over the content area).
local PICK_W, PICK_H = 368, 580
local PICK_ROW_H, PICK_ROW_GAP, PICK_ROWS = 48, 4, 9
local PICK_LIST_H = PICK_ROW_H * PICK_ROWS + PICK_ROW_GAP * (PICK_ROWS - 1)   -- 464
local PICK_COL_W = PICK_W - 16 - 12                                           -- 340: beside the scroll track
local PICK_LEVEL = 25                -- above the nav strip (+20), below the confirm dialog (+40)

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
  -- The card has no room for the blurb: it opens the tooltip.
  if def.blurb and def.blurb ~= "" then lines[#lines + 1] = { def.blurb, "dim" } end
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
  local medals = D.medals(key)
  if #medals > 0 then
    local earned = 0
    for i = 1, #medals do
      if medals[i].earned then earned = earned + 1 end
    end
    lines[#lines + 1] = " "
    lines[#lines + 1] = { "Medals: " .. fmtInt(earned) .. " of " .. fmtInt(#medals) ..
      " earned. Point at a medal to see its goal.", earned == #medals and "good" or "gold" }
  end
  return lines
end

-- One medal on a dungeon card: bright when earned, grey when not. Its tooltip names the goal and the reward.
local function createMedal(parent)
  local m = CreateFrame("Frame", nil, parent)
  m:SetSize(MEDAL, MEDAL)
  m.edge = m:CreateTexture(nil, "BACKGROUND")
  m.edge:SetAllPoints()
  m.icon = m:CreateTexture(nil, "ARTWORK")
  m.icon:SetPoint("TOPLEFT", 1, -1)
  m.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  W.Tooltip.Attach(m, function(self)
    if not self.medal then return nil end
    return UI.Data.medalTooltip(self.medal)
  end)
  return m
end

local function updateMedals(row, key, locked)
  local medals = UI.Data.medals(key)
  for i = 1, #row.medals do
    local m, medal = row.medals[i], medals[i]
    m.medal = medal
    m:SetShown(medal ~= nil)
    if medal then
      m.icon:SetTexture(medal.icon)
      if m.icon.SetDesaturated then m.icon:SetDesaturated(not medal.earned) end
      m.icon:SetAlpha(medal.earned and 1 or (locked and 0.3 or 0.5))
      local c = medal.earned and Theme.colors.borderBright or Theme.colors.borderDim
      m.edge:SetColorTexture(c[1], c[2], c[3], medal.earned and 1 or 0.7)
      -- Right-aligned: the last medal sits in the card's corner whatever their number.
      m:ClearAllPoints()
      m:SetPoint("TOPRIGHT", row, "TOPRIGHT", -G - 2 - (#medals - i) * (MEDAL + MEDAL_GAP), -7)
    end
  end
end

local function createRow(parent, screen)
  local row = W.Panel(parent, "leather")
  row:SetSize(INNER, ROW_H)

  local well = W.Panel(row, "inset")
  well:SetSize(52, 52)
  well:SetPoint("TOPLEFT", G, -G)
  row.icon = well:CreateTexture(nil, "ARTWORK")
  row.icon:SetPoint("TOPLEFT", 3, -3)
  row.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  row.well = well

  row.name = W.Text(row, "header", nil, "gold")
  row.name:SetPoint("TOPLEFT", TEXT_X, -7)
  row.name:SetJustifyH("LEFT")

  -- Medals (Cleared, Swift, Restricted) in the card's top right corner.
  row.medals = {}
  for i = 1, 3 do row.medals[i] = createMedal(row) end

  row.info = W.Text(row, "small", nil, "dim")
  row.info:SetPoint("TOPLEFT", TEXT_X, -28)
  row.info:SetJustifyH("LEFT")
  row.info:SetWidth(TEXT_W)
  if row.info.SetWordWrap then row.info:SetWordWrap(false) end

  -- Likely drops: a label, then up to four recruit icons with their chance.
  row.dropLabel = W.Text(row, "small", "Drops", "dim")
  row.dropLabel:SetPoint("TOPLEFT", TEXT_X, -46)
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
  row.state:SetPoint("TOPLEFT", TEXT_X, -62)
  row.state:SetJustifyH("LEFT")
  row.state:SetWidth(SIDE_W)
  if row.state.SetWordWrap then row.state:SetWordWrap(false) end

  row.start = W.Button(row, {
    text = "Start", width = START_W, height = 28, style = "primary",
    onClick = function() screen:StartRun(row.key) end,
    onBlocked = function(_, reason)
      if reason then screen.message:Say(reason) end
    end,
  })
  row.start:SetPoint("BOTTOMRIGHT", -G - 2, G)

  -- The whole card explains the dungeon on hover: blurb, level check, rewards and every drop with its chance.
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
      d.icon:SetPoint("TOPLEFT", row, "TOPLEFT", x, -44)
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
    row.dropMore:SetPoint("TOPLEFT", row, "TOPLEFT", x, -46)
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

  updateDrops(row, key, locked)
  updateMedals(row, key, locked)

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
-- Recruitment contract: the panel
---------------------------------------------------------------------------------------------------

-- What contracts are, for the panel's tooltip. state: "locked" | "none" | "active".
local function contractTip(state)
  local D = UI.Data
  local need, needBoss = D.contractNeeds()
  local lines = {
    "Pick one creature as your contract target. Every dungeon you clear adds 1 progress, and so does every new medal.",
    "At " .. fmtInt(need) .. " (" .. fmtInt(needBoss) .. " for a 3-star creature) it joins you. If you already own it, " ..
      "its skill level goes up instead.",
    { "Random drops still happen as a bonus.", "dim" },
  }
  if state == "locked" then
    lines[#lines + 1] = { "Unlocks when you clear " .. D.contractUnlockName() .. " for the first time.", "bad" }
  elseif state == "active" then
    lines[#lines + 1] = { "Changing the target loses the progress made on this one.", "dim" }
  else
    lines[#lines + 1] = { "You have no contract: every victory without one is progress lost.", "goldBright" }
  end
  return lines
end

local function createContract(f)
  local c = W.Panel(f, "leather")
  c:SetSize(INNER, CONTRACT_H)
  W.Tooltip.Attach(c, function(self)
    return "Recruitment contracts", contractTip(self.state)
  end)

  -- Locked: one dim line.
  c.lockIcon = c:CreateTexture(nil, "ARTWORK")
  c.lockIcon:SetSize(16, 16)
  c.lockIcon:SetPoint("LEFT", G + 2, 0)
  c.lockIcon:SetTexture(Theme.Icon("contract"))
  c.lockIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  if c.lockIcon.SetDesaturated then c.lockIcon:SetDesaturated(true) end
  c.lockIcon:SetAlpha(0.7)
  c.lockText = W.Text(c, "small", nil, "dim")
  c.lockText:SetPoint("LEFT", c.lockIcon, "RIGHT", 6, 0)

  -- No contract: the scroll, two lines of text and the button.
  c.well = W.Panel(c, "inset")
  c.well:SetSize(42, 42)
  c.well:SetPoint("TOPLEFT", G, -G)
  c.wellIcon = c.well:CreateTexture(nil, "ARTWORK")
  c.wellIcon:SetPoint("TOPLEFT", 3, -3)
  c.wellIcon:SetPoint("BOTTOMRIGHT", -3, 3)
  c.wellIcon:SetTexture(Theme.Icon("contract"))
  c.wellIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  c.title = W.Text(c, "normal", nil, "gold")
  c.title:SetPoint("TOPLEFT", 58, -9)
  c.title:SetJustifyH("LEFT")

  c.sub = W.TextBlock(c, "small", INNER - 58 - 148 - 18, LINE * 2, "text")
  c.sub:SetPoint("TOPLEFT", 58, -25)

  c.choose = W.Button(c, {
    text = "Choose a contract", width = 148, height = 34, style = "primary",
    tooltip = "Choose a contract",
    tooltipBody = "Pick the creature you want. It joins you after a few victories in any dungeon.",
    onClick = function() f:OpenPicker() end,
  })
  c.choose:SetPoint("RIGHT", -G - 2, 0)

  -- A contract in progress: the target, a progress bar and Change.
  c.card = W.CreatureCard(c, 42, { compact = true, onClick = function() f:OpenPicker() end })
  c.card:SetPoint("TOPLEFT", G, -G)

  c.bar = W.ProgressBar(c, INNER - 58 - 76 - 20, 16, "contract")
  c.bar:SetPoint("TOPLEFT", 58, -30)

  c.change = W.Button(c, {
    text = "Change", width = 76, height = 26, font = "small",
    tooltip = "Change contract",
    tooltipBody = { "Pick another creature.", { "The progress made on this one is lost.", "bad" } },
    onClick = function() f:OpenPicker() end,
  })
  c.change:SetPoint("RIGHT", -G - 2, 0)

  return c
end

-- Shows one of the panel's three states and returns its height (0 when this core has no contracts).
local function updateContract(f)
  local D = UI.Data
  local c = f.contract
  local unlocked = D.contractsUnlocked()
  if unlocked == nil then
    c:Hide()
    return 0
  end
  local cur = unlocked and D.contract() or nil
  local state = (not unlocked) and "locked" or (cur and "active" or "none")
  c.state = state
  c:Show()

  c.lockIcon:SetShown(state == "locked")
  c.lockText:SetShown(state == "locked")
  c.well:SetShown(state == "none")
  c.sub:SetShown(state == "none")
  c.choose:SetShown(state == "none")
  c.card:SetShown(state == "active")
  c.bar:SetShown(state == "active")
  c.change:SetShown(state == "active")
  c.title:SetShown(state ~= "locked")
  W.TintPanel(c, state == "locked" and "leatherDark" or "leather")

  if state == "locked" then
    c.lockText:SetText("Recruitment contracts: clear " .. D.contractUnlockName() .. " to unlock")
    c:SetHeight(CONTRACT_LOCKED_H)
    return CONTRACT_LOCKED_H
  end

  c:SetHeight(CONTRACT_H)
  if state == "none" then
    local need = D.contractNeeds()
    c.title:SetText("Recruitment contract")
    c.sub:SetText("Pick any creature. It joins you after " .. fmtInt(need) .. " victories.")
    return CONTRACT_H
  end

  local def = D.def(cur.key)
  local owned = ns.Profile and ns.Profile.lineEntry and ns.db and ns.Profile.lineEntry(ns.db.profile, cur.key) or nil
  c.card:SetCreature({ key = cur.key, level = owned and owned.level or 1, skill = owned and owned.skill or 0 })
  c.card.extraTip = "Your contract target: " .. fmtInt(cur.left) .. (cur.left == 1 and " more victory" or " more victories") ..
    " and it joins you. Click to change it."
  c.title:SetText(Theme.Paint("gold", "Contract: ") ..
    Theme.Paint(Theme.rarity[def and def.rarity or 1] or Theme.colors.text, cur.name))
  c.bar:SetValue(cur.frac, false)
  c.bar:SetText(cur.text)
  return CONTRACT_H
end

---------------------------------------------------------------------------------------------------
-- Recruitment contract: the picker
---------------------------------------------------------------------------------------------------

-- "New!", "Owned · Skill 1/2", "Owned · max skill" or "Owned", and a colour key.
local function ownedText(o)
  if not o.owned then return "New!", "good" end
  if o.skillCap <= 0 then return "Owned", "text" end
  local dot = " \194\183 "   -- a middle dot (UTF-8), kept as escapes so the file stays ASCII
  if o.maxed then return "Owned" .. dot .. "max skill", "gold" end
  return "Owned" .. dot .. "Skill " .. fmtInt(o.skill) .. "/" .. fmtInt(o.skillCap), "skill"
end

local function optionTooltip(o)
  local D = UI.Data
  local title, body = D.creatureTooltip({ key = o.key, level = o.level or 1, skill = o.skill })
  body[#body + 1] = " "
  body[#body + 1] = { "Contract: " .. fmtInt(o.need) .. " victories.", "gold" }
  local text, color = D.contractOutcome(o)
  body[#body + 1] = { text, color }
  if o.current then
    body[#body + 1] = { "This is your current contract.", "goldBright" }
  else
    body[#body + 1] = { "Click to make it your contract.", "good" }
  end
  return title, body
end

local function paintOption(row)
  local o = row.option
  local current = o and o.current
  local c = current and Theme.colors.borderBright or (row.ppHover and Theme.colors.border or Theme.colors.borderDim)
  row:SetBackdropBorderColor(c[1], c[2], c[3], 1)
  if current then
    row.bg:SetColorTexture(0.30, 0.21, 0.06, 0.95)
  elseif row.ppHover then
    row.bg:SetColorTexture(0.22, 0.17, 0.11, 0.95)
  else
    row.bg:SetColorTexture(0.09, 0.07, 0.05, 0.92)
  end
end

local function createOption(parent, f)
  local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
  row:SetSize(PICK_COL_W, PICK_ROW_H)
  Theme.ApplyBackdrop(row, "thin", nil, Theme.colors.borderDim)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetPoint("TOPLEFT", 2, -2)
  row.bg:SetPoint("BOTTOMRIGHT", -2, 2)

  -- The tile shows the icon, the attribute colours (border) and the rarity stars; the row takes the mouse.
  row.card = W.CreatureCard(row, 38, { compact = true })
  row.card:SetPoint("LEFT", 5, 0)
  row.card:EnableMouse(false)

  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("TOPLEFT", 50, -8)
  row.name:SetJustifyH("LEFT")

  row.kind = W.Text(row, "small", nil, "text")
  row.kind:SetPoint("TOPLEFT", 50, -27)
  row.kind:SetJustifyH("LEFT")

  row.status = W.Text(row, "small", nil, "good")
  row.status:SetPoint("TOPRIGHT", -8, -9)
  row.status:SetJustifyH("RIGHT")

  row.need = W.Text(row, "small", nil, "dim")
  row.need:SetPoint("TOPRIGHT", -8, -27)
  row.need:SetJustifyH("RIGHT")

  row:SetScript("OnEnter", function(self)
    self.ppHover = true
    paintOption(self)
    if self.option then
      local title, body = optionTooltip(self.option)
      W.Tooltip.Show(self, title, body)
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.ppHover = false
    paintOption(self)
    W.Tooltip.Hide()
  end)
  row:SetScript("OnHide", function(self) self.ppHover = false end)
  row:SetScript("OnClick", function(self)
    if not self.option then return end
    W.Sound("click")
    W.Safe(f.PickContract, f, self.option)
  end)
  return row
end

local function updateOption(row, o)
  local D = UI.Data
  local def = D.def(o.key)
  row.option = o
  row.card:SetCreature({ key = o.key, level = o.level or 1, skill = o.skill })
  row.name:SetText(o.name)
  Theme.SetColor(row.name, Theme.rarity[o.rarity] or "text")
  row.kind:SetText(D.attrText(def) .. "   " .. Theme.Paint("dim", D.familyName(def and def.family)))
  local text, color = ownedText(o)
  row.status:SetText(text)
  Theme.SetColor(row.status, color)
  if o.current then
    local cur = D.contract()
    row.need:SetText("Current: " .. (cur and cur.text or ""))
    Theme.SetColor(row.need, "goldBright")
  else
    row.need:SetText(fmtInt(o.need) .. " victories")
    Theme.SetColor(row.need, "dim")
  end
  paintOption(row)
end

local function createPicker(f)
  local host = (UI.frame and UI.frame.content) or f
  local shade = CreateFrame("Button", nil, host)
  shade:SetAllPoints(host)
  shade:SetFrameLevel(host:GetFrameLevel() + PICK_LEVEL)
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  local sc = Theme.colors.shade
  dim:SetColorTexture(sc[1], sc[2], sc[3], sc[4])

  local box = W.Panel(shade, "leather")
  box:SetSize(PICK_W, PICK_H)
  box:SetPoint("CENTER", 0, 0)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")
  shade.box = box

  shade.title = W.Text(box, "header", "Choose a contract", "gold")
  shade.title:SetPoint("TOP", 0, -12)

  shade.intro = W.TextBlock(box, "small", PICK_W - 40, LINE * 2, "text")
  shade.intro:SetPoint("TOP", 0, -34)
  shade.intro:SetJustifyH("CENTER")

  shade.list = W.ScrollList(box, {
    width = PICK_COL_W + 12, height = PICK_LIST_H, rowHeight = PICK_ROW_H, gap = PICK_ROW_GAP, colWidth = PICK_COL_W,
    create = function(listParent) return createOption(listParent, f) end,
    update = updateOption,
  })
  shade.list:SetPoint("TOPLEFT", G, -66)

  -- Count and scroll hint, or why a pick did not work.
  shade.note = W.Text(box, "small", nil, "dim")
  shade.note:SetPoint("BOTTOMLEFT", G + 4, G + 9)
  shade.note:SetJustifyH("LEFT")
  shade.note:SetWidth(PICK_W - 110 - G * 3)
  if shade.note.SetWordWrap then shade.note:SetWordWrap(false) end

  shade.cancel = W.Button(box, {
    text = "Cancel", width = 110, height = 28,
    tooltip = "Cancel", tooltipBody = "Close the list without changing your contract.",
    onClick = function() f:ClosePicker() end,
  })
  shade.cancel:SetPoint("BOTTOMRIGHT", -G, G + 2)

  -- A click on the dimmed area closes the list.
  shade:SetScript("OnClick", function() f:ClosePicker() end)
  shade:Hide()
  return shade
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
  W.Tooltip.Attach(f.gold, "Gold", "Earned in dungeons and from medals. Pays for Training and evolutions on the Team screen.")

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

  f.contract = createContract(f)

  f.message = W.Message(f, INNER)

  -- Fills the free space under the contract panel when there is some (no run in progress).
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
  local size, gap = TEAM_CARD, TEAM_CARD_GAP
  local total = size * 5 + gap * 4
  local x0 = math.floor((INNER - total) / 2)
  for slot = 1, 5 do
    local card = W.CreatureCard(team, size, { label = true, onClick = function() UI.Show("team") end })
    card:SetPoint("TOPLEFT", x0 + (slot - 1) * (size + gap), -36)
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
    tooltip = "Got it", tooltipBody = "Hides this hint for good. The Team screen is where you fill slot 5.",
    onDismiss = function()
      UI.Data.helperHintDone()
      f:Refresh()
    end,
  })
  f.helperHint:SetPoint("BOTTOMLEFT", team, "TOPLEFT", 0, 4)
  f.helperHint:Hide()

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

  -------------------------------------------------------------------------------------------- contracts

  function f:OpenPicker()
    local D = UI.Data
    if D.contractsUnlocked() ~= true then return end
    if not self.picker then self.picker = createPicker(self) end
    local picker = self.picker
    local options = D.contractOptions()
    local need, needBoss = D.contractNeeds()
    picker.intro:SetText("Every victory adds 1 progress, and every new medal 1 more. The creature joins you at " ..
      fmtInt(need) .. " (" .. fmtInt(needBoss) .. " for a 3-star creature).")
    picker.note:SetText(fmtInt(#options) .. " creatures. Scroll with the mouse wheel.")
    Theme.SetColor(picker.note, "dim")
    W.Tooltip.Hide()
    picker:Show()
    picker.list:SetItems(options)
    -- Open on the current target, a couple of rows down so its neighbours show.
    local at = 0
    for i = 1, #options do
      if options[i].current then at = i - 3 end
    end
    picker.list:ScrollTo(at)
  end

  function f:ClosePicker()
    if self.picker and self.picker:IsShown() then
      W.Tooltip.Hide()
      self.picker:Hide()
    end
  end

  function f:PickerShown()
    return self.picker ~= nil and self.picker:IsShown()
  end

  -- A click on a creature in the picker. Switching away from a contract that has progress asks first.
  function f:PickContract(option)
    local D = UI.Data
    local cur = D.contract()
    if cur and cur.key == option.key then
      self:ClosePicker()
      self.message:Say(option.name .. " is already your contract.", "gold")
      return
    end
    local function apply()
      local ok, reason = D.setContract(option.key)
      if ok then
        self:ClosePicker()
        W.Sound("reward")
        self:Refresh()
        self.message:Say("Contract set: " .. option.name .. " joins after " .. fmtInt(option.need) .. " victories.", "good")
      else
        W.Sound("error")
        if self:PickerShown() then
          self.picker.note:SetText(reason or D.reason(nil))
          Theme.SetColor(self.picker.note, "bad")
        else
          self.message:Say(reason or D.reason(nil))
        end
        self:Refresh()
      end
    end
    if cur and cur.progress > 0 then
      W.Confirm({
        title = "Change contract?",
        text = "Your progress on " .. cur.name .. " (" .. cur.text .. ") will be lost. " ..
          option.name .. " starts at 0.",
        acceptText = "Change", cancelText = "Keep it", danger = true,
        onAccept = apply,
      })
    else
      apply()
    end
  end

  -------------------------------------------------------------------------------------------- team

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
    -- Each skill line ends with the members its multipliers reach ("Affects: Tidehunter, Forager.").
    if preview.leaderText and preview.leaderText ~= "" then
      team.leader:SetText(Theme.Paint("gold", "Leader skill - ") .. preview.leaderText ..
        D.affectsSuffix(preview.leader, preview.members))
    else
      team.leader:SetText(Theme.Paint("dim", "No leader skill. Put a creature in the leader slot."))
    end
    if preview.helperText and preview.helperText ~= "" then
      team.helper:SetText(Theme.Paint("gold", "Helper skill - ") .. preview.helperText ..
        D.affectsSuffix(preview.helper, preview.members))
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
      self.contract:Hide()
      self.helperHint:Hide()
      self:ClosePicker()
      self.problem:SetText("Puzzles & Peons could not load its game data.\n\n" .. tostring(ns.loadError or "") ..
        "\n\nYour saved progress was not changed.")
      return
    end

    self.gold:SetAmount(D.gold())

    -- Top down: banner, dungeon list, contract panel.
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
      y = y - BANNER_H - 4
    else
      self.continue:Hide()
    end
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", G, y)
    self.list:SetItems(D.dungeons())
    y = y - LIST_H - SECTION_GAP

    local contractH = updateContract(self)
    if contractH > 0 then
      self.contract:ClearAllPoints()
      self.contract:SetPoint("TOPLEFT", G, y)
      y = y - contractH - SECTION_GAP
    end
    if self:PickerShown() and D.contractsUnlocked() ~= true then self:ClosePicker() end

    -- Bottom up: the team summary (fixed), the helper hint on top of it, the message line above that.
    local hintDue = D.helperHintDue()
    self.helperHint:SetShown(hintDue)
    local floorY = -(UI.CONTENT_H - UI.NAV_H - 6 - TEAM_H)     -- y of the team panel's top edge
    if hintDue then floorY = floorY + CALLOUT_H + 4 end
    self.message:ClearAllPoints()
    self.message:SetPoint("BOTTOM", self, "TOP", 0, floorY)

    -- What is left between the two holds the "pick a dungeon" paragraph when it fits.
    local room = (y - floorY) - 16
    local hintH = W.TextHeight(self.hint, 3)
    local showHint = run == nil and room >= hintH + 6
    self.hint:SetShown(showHint)
    if showHint then
      self.hint:SetHeight(hintH)
      self.hint:ClearAllPoints()
      self.hint:SetPoint("TOP", self, "TOP", 0, y - math.floor((room - hintH) / 2))
    end

    self:RefreshTeam()
  end

  return f
end

local function show(f)
  f.message:Clear()
  f:ClosePicker()
  f:Refresh()
end

local function hide(f)
  f.message:Clear()
  f:ClosePicker()
end

ns.Screens.home = { create = create, show = show, hide = hide }
