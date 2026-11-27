local ADDON, ns = ...
-- Home screen: the dungeon cards (state, drops, medals, the Normal/Heroic switch, Start).
local HU = ns.HomeUI
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = HU.G
local LINE = HU.LINE
local INNER = HU.INNER
local ROW_H = HU.ROW_H
local TEXT_X = HU.TEXT_X
local TEXT_W = HU.TEXT_W
local START_W = HU.START_W
local SIDE_W = HU.SIDE_W
local MAX_DROPS = HU.MAX_DROPS
local MEDAL = HU.MEDAL
local MEDAL_GAP = HU.MEDAL_GAP
local MEDAL_SMALL_GAP = HU.MEDAL_SMALL_GAP
local MEDAL_SMALL = HU.MEDAL_SMALL
local MAX_MEDALS = HU.MAX_MEDALS
local MODE_W = HU.MODE_W
local MODE_H = HU.MODE_H
local fmtInt = ns.Util.fmtInt
local fmt = HU.fmt

---------------------------------------------------------------------------------------------------
-- Dungeon row
---------------------------------------------------------------------------------------------------

-- Colour for the team's level against a dungeon's recommended level.
local function levelColor(teamLevel, recommended)
  if teamLevel >= recommended then return "good" end
  if teamLevel >= recommended - 2 then return "warn" end
  return "bad"
end

-- One drop for the card's tooltip: "Hogger  50%  (boss, new)". Short notes: the tooltip must fit the screen.
local function dropDetail(drop)
  local D = UI.Data
  local text = drop.name .. "  " .. D.percent(drop.chance)
  local notes = {}
  if drop.boss and drop.firstClear then
    notes[#notes + 1] = "sure on the first clear"
  elseif drop.boss then
    notes[#notes + 1] = "boss"
  end
  local bonus = math.floor(((drop.chance or 0) - (drop.base or 0)) * 100 + 0.5)
  if bonus > 0 and not (drop.boss and drop.firstClear) then
    notes[#notes + 1] = "+" .. fmtInt(bonus) .. "% from misses"
  end
  if not drop.owned then
    notes[#notes + 1] = "new"
  elseif drop.maxed then
    notes[#notes + 1] = "owned, max skill: gold"
  else
    notes[#notes + 1] = "owned: skill up"
  end
  return text .. "  (" .. table.concat(notes, ", ") .. ")", drop.owned and "text" or "good"
end

-- The card's tooltip, short enough to fit the screen: what the dungeon is, what beats a team there, whether
-- the team is ready, what it pays and who can join, then progress. Rules that are the same on every card
-- (what a medal pays) are in the medal icons' own tooltips.
-- face: the Heroic info (UI.Data.heroic) when the card shows its Heroic side, else nil.
local function rewardLines(def, key, face)
  local D = UI.Data
  local lines = {}
  local floors = type(def.floors) == "table" and #def.floors or 0
  local rw = type(def.rewards) == "table" and def.rewards or nil
  -- The card has no room for the blurb: it opens the tooltip.
  if def.blurb and def.blurb ~= "" then lines[#lines + 1] = { def.blurb, "dim" } end
  -- #64: the stages, when the card shows its normal face (the rest of this tooltip is the main stage, the dungeon).
  local stages = (not face) and D.stages(key) or nil
  if stages and #stages > 1 then
    local cur, done = D.currentStage(stages), 0
    for _, s in ipairs(stages) do if s.cleared then done = done + 1 end end
    local text = "Stages: " .. fmtInt(done) .. " of " .. fmtInt(#stages) .. " cleared."
    if cur and not cur.cleared then text = text .. " Next: " .. cur.name .. "." end
    lines[#lines + 1] = { text, "gold" }
    -- #70: a zone's last stage is a sub-zone of its own, not "the whole dungeon".
    local final = D.zoneFinalName(key)
    lines[#lines + 1] = { final and ("The lines below are for the last stage, " .. final .. ".")
      or "The lines below are for the last stage, the whole dungeon.", "dim" }
  end
  -- A dungeon ends on a boss, except the score-ranked one (Revision 9), which ends on an elite: its victory bonus.
  local last = floors > 0 and def.floors[floors] or nil
  local elite = last ~= nil and not last.boss and last.elite ~= nil
  local length = fmtInt(floors) .. (elite and " floors, ending in an elite." or " floors, ending in a boss.")
  if rw and (rw.floorXp or rw.floorGold) then
    length = length .. " Each floor: " .. fmt(rw.floorXp) .. " XP, " .. fmt(rw.floorGold) .. " gold."
  end
  if rw and (rw.bossXp or rw.bossGold) then
    length = length .. (elite and " Victory bonus: " or " Boss: ") .. fmt(rw.bossXp) .. " XP, " .. fmt(rw.bossGold) .. " gold."
  end
  lines[#lines + 1] = length
  -- What beats a team in this dungeon comes first; the level comparison is the second, smaller guide.
  -- On the Heroic face that is the modifier (the normal advice counts combos the modifier may change).
  local advice = D.dungeonAdvice(key)
  if face then
    lines[#lines + 1] = { "Heroic: " .. face.modifier.name, "heroic" }
    if face.modifier.text ~= "" then lines[#lines + 1] = { face.modifier.text, "goldBright" } end
    local summary = face.summary
    if summary == "" then
      summary = "Enemy HP " .. D.mult(face.hpMult) .. ", attack " .. D.mult(face.atkMult) .. ". XP and gold " ..
        D.mult(face.rewardMult) .. "."
    end
    local gain = face.contractGain > 1 and (" Each win adds " .. fmtInt(face.contractGain) .. " contract progress.") or ""
    lines[#lines + 1] = { "On Heroic: " .. summary:sub(1, 1):lower() .. summary:sub(2) .. gain, "heroic" }
  elseif advice then
    lines[#lines + 1] = { advice, "goldBright" }
  end
  -- A ranked dungeon: every threshold, and what a new best pays (#52).
  local thresholds = D.rankThresholds(key)
  if thresholds ~= "" and not face then
    lines[#lines + 1] = { "Grades: " .. thresholds .. ".", "text" }
    local candle = D.rankCandleLine()
    if candle then lines[#lines + 1] = { candle, "gold" } end
  end
  local prep = D.dungeonPrep(key)
  if prep then lines[#lines + 1] = { prep, "goldBright" } end
  local state = D.dungeonState(key)
  -- A locked card leaves the evolved-leader advice to the day it opens.
  local note = (state.unlocked and (face or D.dungeonHard(key))) and D.leaderNote() or nil
  if note then
    local why = D.leaderNoteLines(note)
    lines[#lines + 1] = { "Best with an evolved leader. " .. why[2][1], "warn" }
  end
  local teamLevel, members = D.teamLevel()
  -- When the content names no level for Heroic there is no level line: the card says what changes.
  local recommended = def.recommended or 1
  if face then recommended = face.recommended end
  if members > 0 and recommended then
    local color = levelColor(teamLevel, recommended)
    local verdict = ""
    if color == "warn" then verdict = " A little under level, so you take more damage."
    elseif color == "bad" then verdict = " Under level: you take more damage and deal less." end
    lines[#lines + 1] = { "Recommended level " .. fmtInt(recommended) .. ". Your team averages level " ..
      fmtInt(teamLevel) .. "." .. verdict, color == "good" and "dim" or color }
  end
  if rw and state.clears == 0 then
    if rw.firstClearXp or rw.firstClearGold then
      lines[#lines + 1] = { "First clear bonus: " .. fmt(rw.firstClearXp) .. " XP, " .. fmt(rw.firstClearGold) .. " gold.", "good" }
    end
    for _, trophy in ipairs({ rw.trophy, rw.trophy2 }) do -- #85: trophy2, the Scarlet Cathedral's second
      local use = D.itemUse(trophy)
      use = use and (" (" .. use:sub(1, 1):lower() .. use:sub(2) .. ")." ) or "."
      lines[#lines + 1] = { "First clear trophy: " .. D.itemName(trophy) .. use, "gold" }
    end
  end
  local drops = D.drops(key, face)
  if #drops > 0 then
    lines[#lines + 1] = { "Can join you when you win (chance for each one you defeat, +" .. D.pityStep() ..
      " after each miss):", "dim" }
    for i = 1, #drops do
      local text, color = dropDetail(drops[i])
      lines[#lines + 1] = { text, color }
    end
  end
  if state.clears > 0 then
    local text = "Cleared " .. fmtInt(state.clears) .. (state.clears == 1 and " time." or " times.")
    if state.best then text = text .. " Best: " .. fmtInt(state.best) .. " turns." end
    lines[#lines + 1] = { text, "good" }
  end
  -- Heroic: its own clears, or (on the normal face) whether it is open yet.
  local heroic = face or D.heroic(key)
  if heroic and heroic.clears > 0 then
    local text = "Heroic: cleared " .. fmtInt(heroic.clears) .. (heroic.clears == 1 and " time." or " times.")
    if heroic.best then text = text .. " Best: " .. fmtInt(heroic.best) .. " turns." end
    lines[#lines + 1] = { text, "heroic" }
  elseif heroic and not heroic.unlocked then
    lines[#lines + 1] = { D.HEROIC_LOCKED, "dim" }
  elseif heroic and not face then
    lines[#lines + 1] = { "Heroic is open: " .. heroic.modifier.name .. ". Switch with Normal / Heroic on this card.", "heroic" }
  end
  -- Medals: the count, then the ones still to earn in a few words each (each icon's tooltip has the rest).
  local medals = D.medals(key)
  if #medals > 0 then
    local earned, todo = 0, {}
    for i = 1, #medals do
      local m = medals[i]
      if m.earned then
        earned = earned + 1
      else
        -- Cleared and Heroic say their goal in their name.
        local goal = (m.id ~= "cleared" and m.id ~= "heroic") and D.medalGoal(m.desc, true) or ""
        todo[#todo + 1] = goal ~= "" and (m.name .. " (" .. goal .. ")") or m.name
      end
    end
    local text = "Medals: " .. fmtInt(earned) .. " of " .. fmtInt(#medals) .. " earned."
    if #todo > 0 then text = text .. " To earn: " .. table.concat(todo, ", ") .. "." end
    lines[#lines + 1] = { text, earned == #medals and "good" or "gold" }
  end
  return lines
end

-- The first medal still to earn, or nil. canRestrict(): may the Restricted medal be that one (#108); asked only when
-- it comes up. When it may not, the next medal after it counts instead.
local function nextMedal(medals, canRestrict)
  for i = 1, #medals do
    local m = medals[i]
    if not m.earned and (m.id ~= "restricted" or not canRestrict or canRestrict()) then return m end
  end
  return nil
end

-- "Swift: 10 turns or fewer (best 14)" for the card's state line: the goal in as few words as fit beside
-- the Start button.
local function medalGoalLine(medal, state)
  local goal = UI.Data.medalGoal(medal.desc, true)
  if medal.id == "swift" then
    goal = goal:gsub("^Win in ", "")
    if state.best then goal = goal .. " (best " .. fmtInt(state.best) .. ")" end
  end
  return "|T" .. medal.icon .. ":12:12|t " .. Theme.Paint("gold", medal.name .. ": ") .. goal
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
  -- Lights up under the mouse, so it reads as something to point at.
  m.hover = m:CreateTexture(nil, "OVERLAY")
  m.hover:SetAllPoints()
  m.hover:SetColorTexture(1, 1, 1, 0.22)
  m.hover:Hide()
  m:EnableMouse(true)
  m:SetScript("OnEnter", function(self)
    self.hover:Show()
    if self.medal then W.Tooltip.Show(self, UI.Data.medalTooltip(self.medal)) end
  end)
  m:SetScript("OnLeave", function(self)
    self.hover:Hide()
    W.Tooltip.Hide()
  end)
  m:SetScript("OnHide", function(self) self.hover:Hide() end)
  return m
end

-- Returns the width the medals take in the name row. small: the tighter size (see updateRow).
local function updateMedals(row, key, locked, small)
  -- #81: none on a locked card: they wait for the day it opens.
  local medals = locked and {} or UI.Data.medals(key)
  local shown = math.min(#medals, #row.medals)
  local size, gap = MEDAL, MEDAL_GAP
  if small then size, gap = MEDAL_SMALL, MEDAL_SMALL_GAP end
  for i = 1, #row.medals do
    local m, medal = row.medals[i], medals[i]
    m.medal = medal
    m:SetShown(medal ~= nil)
    if medal then
      m.icon:SetTexture(medal.icon)
      if m.icon.SetDesaturated then m.icon:SetDesaturated(not medal.earned) end
      -- Unearned medals sit well back (grey and faint) so the earned ones stand out at a glance.
      m.icon:SetAlpha(medal.earned and 1 or (locked and 0.22 or 0.32))
      local c = medal.earned and Theme.colors.borderBright or Theme.colors.borderDim
      m.edge:SetColorTexture(c[1], c[2], c[3], medal.earned and 1 or 0.45)
      -- Right-aligned: the last medal sits in the card's corner whatever their number.
      m:ClearAllPoints()
      m:SetSize(size, size)
      m:SetPoint("TOPRIGHT", row, "TOPRIGHT", -G - 2 - (shown - i) * (size + gap), -7 - (MEDAL - size) / 2)
    end
  end
  return shown > 0 and (shown * size + (shown - 1) * gap) or 0
end

-- The Normal/Heroic switch of a dungeon card: two halves, the lit one is the face the card shows. The
-- choice belongs to the screen (screen.heroicOn[dungeon key]), because list rows are reused.
local MODES = { { key = "normal", label = "Normal" }, { key = "heroic", label = "Heroic" } }

local function paintMode(t)
  for i = 1, #t.halves do
    local b = t.halves[i]
    local lit = (b.mode == "heroic") == (t.heroicOn == true)
    local c = { 0.10, 0.08, 0.06 }
    if lit then c = b.mode == "heroic" and Theme.colors.heroicFill or { 0.50, 0.34, 0.10 }
    elseif b.over then c = { 0.21, 0.16, 0.10 } end
    b.bg:SetColorTexture(c[1], c[2], c[3], 1)
    Theme.SetColor(b.label, lit and "white" or (b.over and "text" or "dim"))
  end
  local edge = t.heroicOn and Theme.colors.heroic or Theme.colors.border
  t.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
end

local function createMode(row, screen)
  local t = CreateFrame("Frame", nil, row)
  t:SetSize(MODE_W, MODE_H)
  t.edge = t:CreateTexture(nil, "BACKGROUND")
  t.edge:SetAllPoints()
  t.halves = {}
  local half = (MODE_W - 3) / 2
  for i = 1, #MODES do
    local b = CreateFrame("Button", nil, t)
    b.mode = MODES[i].key
    b:SetSize(half, MODE_H - 2)
    b:SetPoint("LEFT", 1 + (i - 1) * (half + 1), 0)
    b.bg = b:CreateTexture(nil, "BORDER")
    b.bg:SetAllPoints()
    b.label = W.Text(b, "small", MODES[i].label, "dim")
    b.label:SetPoint("CENTER", 0, 0)
    b:SetScript("OnEnter", function(self)
      self.over = true
      paintMode(t)
      local heroic = row.key and UI.Data.heroic(row.key) or nil
      if self.mode == "normal" or not heroic then
        W.Tooltip.Show(self, "Normal", "The dungeon as you first cleared it.")
        return
      end
      local body = {}
      if heroic.modifier.text ~= "" then body[#body + 1] = { heroic.modifier.text, "goldBright" } end
      if heroic.summary ~= "" then body[#body + 1] = heroic.summary end
      if heroic.contractGain > 1 then
        body[#body + 1] = { "Each Heroic win adds " .. fmtInt(heroic.contractGain) .. " contract progress.", "gold" }
      end
      W.Tooltip.Show(self, "Heroic: " .. heroic.modifier.name, body)
    end)
    b:SetScript("OnLeave", function(self)
      self.over = false
      paintMode(t)
      W.Tooltip.Hide()
    end)
    b:SetScript("OnHide", function(self) self.over = false end)
    b:SetScript("OnClick", function(self)
      if not row.key then return end
      W.Sound("tab")
      W.Tooltip.Hide()
      screen:SetHeroic(row.key, self.mode == "heroic")
    end)
    t.halves[i] = b
  end
  t:Hide()
  return t
end

local function createRow(parent, screen)
  local row = W.Panel(parent, "leather")
  row:SetSize(INNER, ROW_H)
  row.screen = screen

  -- The "Next:" line points at a card by lighting it up (screen:Highlight).
  row.glow = row:CreateTexture(nil, "BACKGROUND", nil, 1)
  row.glow:SetPoint("TOPLEFT", 3, -3)
  row.glow:SetPoint("BOTTOMRIGHT", -3, 3)
  row.glow:SetColorTexture(1, 0.85, 0.35, 1)
  row.glow:SetBlendMode("ADD")
  row.glow:SetAlpha(0)

  local well = W.Panel(row, "inset")
  well:SetSize(52, 52)
  well:SetPoint("TOPLEFT", G, -G)
  row.icon = well:CreateTexture(nil, "ARTWORK")
  row.icon:SetPoint("TOPLEFT", 3, -3)
  row.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  row.well = well

  row.name = W.Text(row, "header", nil, "gold")
  row.nameFont = { row.name:GetFont() }
  row.name:SetPoint("TOPLEFT", TEXT_X, -7)
  row.name:SetJustifyH("LEFT")

  -- Medals (Cleared, Swift, Restricted, and Heroic when the dungeon has one) in the card's top right corner.
  row.medals = {}
  for i = 1, MAX_MEDALS do row.medals[i] = createMedal(row) end
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end

  -- The Normal/Heroic switch, left of the medals (shown once Heroic is open).
  row.mode = createMode(row, screen)

  -- The Heroic face: the modifier's text takes the place of the drops and the state line.
  row.modText = W.TextBlock(row, "small", SIDE_W, LINE * 2, "text")
  row.modText:SetPoint("TOPLEFT", TEXT_X, -45)
  row.modText:Hide()

  row.info = W.Text(row, "small", nil, "dim")
  row.info:SetPoint("TOPLEFT", TEXT_X, -28)
  row.info:SetJustifyH("LEFT")
  row.info:SetWidth(TEXT_W)
  if row.info.SetWordWrap then row.info:SetWordWrap(false) end

  -- #64: "Stage 2/4" at the start of the info line; it expands the card into its stage list (Home/Stages.lua).
  row.stagesChip = HU.createStageChip(row, screen)
  row.stagesChip:SetPoint("TOPLEFT", TEXT_X, -26)

  row.evo = HU.createLeaderNote(row)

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
    text = "Start", width = START_W, height = 28, -- the style follows the "Next:" line (updateRow)
    onClick = function() screen:StartRun(row.key, row.face ~= nil) end,
    onBlocked = function(_, reason)
      if reason then screen.message:Say(reason) end
    end,
  })
  row.start:SetPoint("BOTTOMRIGHT", -G - 2, G)

  -- #70: the row also draws the list's section headers (Home/Sections.lua) on a face of its own.
  if HU.createSectionHead then row.head = HU.createSectionHead(row, screen) end

  -- The whole card explains the dungeon on hover: blurb, level check, rewards and every drop with its chance.
  W.Tooltip.Attach(row, function(self)
    if not self.def then return nil end
    return self.def.name .. (self.face and ", Heroic" or ""), rewardLines(self.def, self.key, self.face)
  end)

  return row
end

-- hidden: the card shows its Heroic face, which has the modifier's text here (the drops are in the tooltip).
-- stage (#64): the key of the lead-up stage the card plays (nil: the main stage).
local function updateDrops(row, key, locked, hidden, stage)
  local D = UI.Data
  local drops = hidden and {} or D.drops(key, nil, stage)
  local shown = #drops
  local more = 0
  if shown >= MAX_DROPS then
    -- Three fit beside the Start button; the fourth place goes to the "+N" note.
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

local NOTE = HU.LEADER_NOTE
local placeNote = HU.placeLeaderNote

-- #108 (audit F1): one main button on Home. The goal kinds whose target is a dungeon card.
local TARGET_KINDS = { dungeon = true, rank = true, medal = true, replay = true, heroic = true }

-- The "Next:" goal when it points at a dungeon, else nil. Home/Screen.lua sets screen.goal (UI.Data.nextGoal) before it
-- fills the list, and List.lua and Next.lua read it the same way. A medal goal that asks for a team to be built first
-- (goal.build: no saved team passes) points at the Team screen, not at the card.
local function goalTarget(screen)
  local goal = screen and screen.goal
  if goal and TARGET_KINDS[goal.kind] and goal.target and not goal.build then return goal end
  return nil
end
HU.goalTarget = goalTarget

-- The frontier card when the goal points at no dungeon: the same rule as the list's focus (Home/List.lua focusTarget).
-- The last open chain dungeon not yet cleared, else the first open card not cleared, else nil (nothing new to play).
local function frontierKey(screen)
  local D = UI.Data
  local items = screen and screen.list and screen.list.items
  if not items then return nil end
  local chain = {}
  for _, def in ipairs(D.dungeons()) do
    if not def.ranked then chain[D.dungeonKey(def) or ""] = true end
  end
  local frontier, first
  for i = 1, #items do
    local key = not items[i].section and D.dungeonKey(items[i]) or nil
    if key and (chain[key] or not first) then
      local state = D.dungeonState(key)
      if state.unlocked and state.clears == 0 then
        if chain[key] then frontier = key end
        first = first or key
      end
    end
  end
  return frontier or first
end

-- Does this card's Start wear the primary style? Only when it does what the "Next:" line says: the Heroic face for a
-- Heroic goal, the normal face playing the goal's stage for a stage goal. With no dungeon goal, the frontier card.
local function startIsPrimary(screen, key, face, cur)
  local goal = goalTarget(screen)
  if goal then
    if goal.target ~= key then return false end
    if goal.kind == "heroic" then return face ~= nil end
    if face then return false end
    if goal.stage and cur then return goal.stage == cur.key end
    return true
  end
  return face == nil and frontierKey(screen) == key
end

-- #108 (audit F3): the card's Restricted goal is worth a line only when a saved team can earn it. The active team is
-- judged with its helper, as the run would be; nil from the core (it cannot say) counts as no.
local function restrictedReachable(key)
  local D = UI.Data
  local check = D.restricted(key)
  if check and check.met then return true end
  for _, t in ipairs(D.teams and D.teams() or {}) do
    if not t.empty and not t.active then
      local other = D.restricted(key, t.index)
      if other and other.met then return true end
    end
  end
  return false
end

local function updateRow(row, def)
  local D = UI.Data
  -- #70: a row draws either a dungeon card or a section header (Home/Sections.lua).
  if def.section then
    HU.updateSectionHead(row, def)
    return
  end
  if row.head then HU.setCardShown(row, true) end
  local key = D.dungeonKey(def)
  local state = D.dungeonState(key)
  local run = D.run()
  row.key, row.def = key, def
  local screen = row.screen

  row.icon:SetTexture(D.dungeonIcon(def))
  if row.nameFont[1] then row.name:SetFont(row.nameFont[1], row.nameFont[2], row.nameFont[3]) end
  row.name:SetText(def.name or key)

  local locked = not state.unlocked
  -- Heroic (Revision 4): the switch shows once the Heroic version is open, and `face` is its info while
  -- the card shows that side.
  local heroic = D.heroic(key)
  local open = heroic ~= nil and heroic.unlocked and not locked
  local face = (open and screen ~= nil and screen.heroicOn[key] == true) and heroic or nil
  row.face = face

  local floors = type(def.floors) == "table" and #def.floors or 0
  local recommended = def.recommended or 1
  -- #64: the normal face plays the dungeon's current stage (the first not cleared, else the main stage), and the chip
  -- on the info line says which ("Stage 2/4"). The Heroic face is the main stage only.
  local stages = (face == nil) and D.stages(key) or nil
  if stages and #stages < 2 then stages = nil end
  local cur = stages and D.currentStage(stages) or nil
  row.stage = cur
  local lead = fmtInt(floors) .. " floors"
  if cur then
    floors, recommended = cur.floors, cur.recommended
    -- #70: a zone's last stage is a named sub-zone too.
    lead = (cur.main and not D.isZone(key)) and (fmtInt(floors) .. " floors") or cur.name
  end
  local x0 = HU.updateStageChip(row, stages, cur, locked)
  row.infoX = x0
  row.info:ClearAllPoints()
  row.info:SetPoint("TOPLEFT", TEXT_X + x0, -28)
  row.info:SetWidth(TEXT_W - x0)
  local teamLevel, members = D.teamLevel()
  local note = (not locked and (face or D.dungeonHard(key))) and D.leaderNote() or nil
  row.evo:Hide()
  row.evo.uid, row.evo.note = nil, nil
  if note then
    -- The note takes the place of the level comparison (the tooltip keeps it).
    if face then
      -- The Heroic face always leads with its modifier and keeps its level (the note gives up words first).
      -- A team under the Heroic level keeps that warning too: the note then takes its short form, or
      -- leaves the card (its tooltip and the Start tooltip still have it).
      local lead = Theme.Paint("heroic", face.modifier.name)
      local prefixes = { lead }
      local color = face.recommended and members > 0 and levelColor(teamLevel, face.recommended) or "good"
      if color ~= "good" then
        local rec = fmtInt(face.recommended)
        prefixes = {
          lead .. "    Recommended Lv " .. rec .. "    " .. Theme.Paint(color, "Your team: Lv " .. fmtInt(teamLevel)),
          lead .. "   Lv " .. rec .. "   " .. Theme.Paint(color, "Yours: Lv " .. fmtInt(teamLevel)),
        }
      elseif face.recommended then
        prefixes = { lead .. "    Recommended Lv " .. fmtInt(face.recommended), lead .. "   Lv " .. fmtInt(face.recommended) }
      end
      placeNote(row, note, prefixes)
      if color ~= "good" and not row.evo:IsShown() then
        for i = 1, #prefixes do
          row.info:SetText(prefixes[i])
          if (row.info.GetStringWidth and row.info:GetStringWidth() or 0) <= TEXT_W then break end
        end
      end
    else
      placeNote(row, note, { lead .. "    Recommended Lv " .. fmtInt(recommended),
        lead .. "    Lv " .. fmtInt(recommended), "Recommended Lv " .. fmtInt(recommended), "Lv " .. fmtInt(recommended), "" })
    end
  elseif face then
    -- The modifier's name leads; then the Heroic level when the content names one, else what changes.
    local lead = Theme.Paint("heroic", face.modifier.name)
    if face.recommended then
      local need = "Recommended Lv " .. fmtInt(face.recommended)
      local color = levelColor(teamLevel, face.recommended)
      -- The first wording that fits the row. The tooltip always has the whole comparison.
      local tries = { lead .. "    " .. need }
      if members > 0 then
        tries = {
          lead .. "    " .. need .. "    " .. Theme.Paint(color, "Your team: Lv " .. fmtInt(teamLevel)),
          lead .. "   " .. need .. "   " .. Theme.Paint(color, "Yours: Lv " .. fmtInt(teamLevel)),
          tries[1],
        }
      end
      for i = 1, #tries do
        row.info:SetText(tries[i])
        if (row.info.GetStringWidth and row.info:GetStringWidth() or 0) <= TEXT_W then break end
      end
    else
      row.info:SetText(lead .. "    Enemy HP " .. D.mult(face.hpMult) .. ", ATK " .. D.mult(face.atkMult))
    end
  else
    local mine = ""
    if members > 0 and not locked then
      mine = "Your team: Lv " .. fmtInt(teamLevel)
      mine = "    " .. (locked and mine or Theme.Paint(levelColor(teamLevel, recommended), mine))
    end
    -- The first wording that fits beside the chip (the tooltip has the whole comparison).
    local tries = { lead .. "    Recommended Lv " .. fmtInt(recommended) .. mine, lead .. "    Lv " .. fmtInt(recommended) .. mine,
      lead .. "    Lv " .. fmtInt(recommended), lead }
    for i = 1, #tries do
      row.info:SetText(tries[i])
      if (row.info.GetStringWidth and row.info:GetStringWidth() or 0) <= TEXT_W - x0 then break end
    end
  end

  if row.icon.SetDesaturated then row.icon:SetDesaturated(locked) end
  row.icon:SetAlpha(locked and 0.5 or 1)
  W.TintPanel(row, locked and "leatherDark" or (face and "leatherHeroic" or "leather"))
  Theme.SetColor(row.name, locked and "dim" or "gold")
  local wc = face and Theme.colors.heroic or Theme.colors.borderDim
  row.well:SetBackdropBorderColor(wc[1], wc[2], wc[3], 1)
  -- The card the "Next:" line pointed at keeps a bright border until the screen is left.
  local marked = screen ~= nil and screen.highlight == key
  local bc = marked and Theme.colors.borderBright or Theme.colors.border
  row:SetBackdropBorderColor(bc[1], bc[2], bc[3], 1)
  if not marked then
    W.StopAnimations(row)
    row.glow:SetAlpha(0)
  end

  -- #81 (review finding 11): a locked card is its name, its stage chip, its level and what opens it. Its drops and the
  -- team's level comparison wait for the day it opens.
  updateDrops(row, key, locked, face ~= nil or locked, cur and cur.runKey or nil)
  local medalsW = updateMedals(row, key, locked)

  -- The name row, right to left: medals, the switch, and the name in what is left. A name too long for
  -- that (a wider font, a longer dungeon name) gets the room back from smaller medals.
  local function nameRoom(w) return TEXT_W - w - 6 - (open and (MODE_W + 6) or 0) end
  local nameNeeds = row.name.GetStringWidth and row.name:GetStringWidth() or 0
  if nameNeeds > nameRoom(medalsW) * 0.95 then medalsW = updateMedals(row, key, locked, true) end   -- 5% spare
  -- Still too long beside the small medals and the switch: a point or two smaller.
  local size = row.nameFont[2]
  while size and size > 14 and (row.name:GetStringWidth() or 0) > nameRoom(medalsW) * 0.95 do
    size = size - 1
    row.name:SetFont(row.nameFont[1], size, row.nameFont[3])
  end
  row.mode:SetShown(open)
  if open then
    row.mode.heroicOn = face ~= nil
    paintMode(row.mode)
    row.mode:ClearAllPoints()
    row.mode:SetPoint("TOPRIGHT", row, "TOPRIGHT", -G - 2 - medalsW - 6, -8)
  end
  row.name:SetWidth(nameRoom(medalsW))

  row.modText:SetShown(face ~= nil)
  row.state:SetShown(face == nil)
  if face then
    -- Two lines beside the Start button. A text that needs more gives its first sentence; the tooltip
    -- has all of it.
    local text = face.modifier.text
    row.modText:SetText(text)
    if W.TextHeight(row.modText) > LINE * 2 then
      local first = text:match("^(.-[%.!?])%s")
      if first then row.modText:SetText(first) end
    end
    row.modText:SetHeight(LINE * 2)
  end

  -- #108 (audit F3): the Restricted medal is a goal for this line only while a saved team passes its rule; the
  -- card's tooltip and the medal's own still name it.
  local medal = (not locked and state.clears > 0) and nextMedal(D.medals(key), function() return restrictedReachable(key) end) or nil
  -- The Heroic medal is not a goal for the normal face's state line.
  if medal and medal.id == "heroic" then medal = nil end
  if locked then
    row.state:SetText("Locked: clear " .. (state.unlockedBy or "the previous dungeon") .. " first")
    -- #108 (audit F5): the locked line sits back in the dim colour; the disabled "Locked" button already says no.
    Theme.SetColor(row.state, "dim")
  elseif cur and (not cur.main or (D.isZone(key) and state.clears == 0)) then
    -- #64: a lead-up stage is next. Its first clear pays a Candle (the icon is the Candle's) and a bonus. #70: so does a
    -- zone's last stage, with the zone's Candle too.
    local candles = D.stageFirstCandles(key, cur)
    row.state:SetText(candles and ("|T" .. Theme.Icon(ns.Economy.ICON) .. ":13:13|t First clear: " .. candles .. " and a bonus")
      or "First clear pays a bonus")
    Theme.SetColor(row.state, "goldBright")
  elseif medal then
    -- Cleared, with a medal still to earn: its goal in words (the clears and the best time are in the tooltip).
    row.state:SetText(medalGoalLine(medal, state))
    Theme.SetColor(row.state, "text")
  elseif state.clears > 0 then
    local text = "Cleared " .. fmtInt(state.clears) .. (state.clears == 1 and " time" or " times")
    -- A score-ranked dungeon (Revision 9) shows its best rank and score instead of the best turn count.
    local ranked = D.ranked(key)
    if ranked and ranked.bestRank and ranked.best then
      -- The grade to beat stands beside the best one (#52): "Best grade A: 1,693 points    S from 1,700". #103: "grade",
      -- the tournament's word, was "rank".
      local nextRank = D.rankNext(key)
      local best = "Best grade " .. ranked.bestRank .. ": " .. fmt(ranked.best)
      local tries = { best .. " points" }
      if nextRank then
        -- #103: "grade" is a letter longer than "rank": the first wording that fits the card (closer, then no "points").
        local aim = nextRank.id .. " from " .. fmt(nextRank.min)
        tries = { best .. " points" .. Theme.Paint("goldBright", "    " .. aim),
          best .. " points" .. Theme.Paint("goldBright", "  " .. aim), best .. Theme.Paint("goldBright", "    " .. aim) }
      end
      for i = 1, #tries do
        row.state:SetText(tries[i])
        if (row.state:GetStringWidth() or 0) <= (row.state:GetWidth() or 0) then break end
      end
    else
      if state.best then text = text .. "    Best: " .. fmtInt(state.best) .. " turns" end
      row.state:SetText(text)
    end
    Theme.SetColor(row.state, "good")
  else
    -- The trophy's icon stands for it here; the tooltip names it.
    local trophy = type(def.rewards) == "table" and def.rewards.trophy or nil
    local topRank = D.rankNext(key)
    if trophy then
      row.state:SetText("|T" .. D.itemIcon(trophy) .. ":13:13|t First clear: trophy + bonus")
    elseif topRank then
      -- A ranked dungeon says what the top rank takes before the first scored win.
      row.state:SetText("Scored: grade " .. topRank.id .. " from " .. fmt(topRank.min) .. " points")
    else
      row.state:SetText("First clear pays a bonus")
    end
    Theme.SetColor(row.state, "goldBright")
  end

  local startTip = { (face and "Begins a Heroic run" or "Begins a run") ..
    " with your current team. You can leave at any time and come back to the same turn." }
  if cur and (not cur.main or D.isZone(key)) then
    startTip[1] = "Stage " .. fmtInt(cur.index) .. " of " .. fmtInt(cur.count) .. ". " .. startTip[1]
  end
  local advice = D.dungeonAdvice(key)
  if face then
    startTip[#startTip + 1] = { face.modifier.name .. ": " .. face.modifier.text, "heroic" }
  elseif advice then
    startTip[#startTip + 1] = { advice, "goldBright" }
  end
  local prep = D.dungeonPrep(key)
  if prep then startTip[#startTip + 1] = { prep, "goldBright" } end
  if note then startTip[#startTip + 1] = { NOTE .. ". " .. D.leaderNoteLines(note)[2][1], "warn" } end
  local bringing, bringColor = D.loadoutLine()
  if bringing then startTip[#startTip + 1] = { bringing, bringColor } end
  row.start:SetTip("Start " .. (def.name or key) .. (face and ", Heroic" or "") ..
    ((cur and (not cur.main or D.isZone(key))) and (": " .. cur.name) or ""), startTip)
  if locked then
    row.start:SetLabel("Locked")
    row.start:SetOn(false, "Clear " .. (state.unlockedBy or "the previous dungeon") .. " first.")
  elseif run then
    -- One run at a time: the button says so without a click (the Continue run bar above is the way back).
    local own = run.key == key and (run.heroic and true or false) == (face ~= nil)
      and (face ~= nil or cur == nil or (run.stage or key) == cur.key)
    row.start:SetLabel(own and "In progress" or "In a run")
    row.start:SetOn(false, own and ("Your run is waiting on floor " .. fmtInt(run.floor) ..
      ". Continue run, above the list, takes you back.") or
      ("Finish or abandon your current run first (" .. run.title .. ")."))
  else
    local played = state.clears > 0
    if face then played = face.clears > 0 elseif cur then played = cur.cleared end
    row.start:SetLabel(played and "Replay" or "Start")
    row.start:SetOn(true)
  end
  -- #108: rows are reused, so the style is set on every pass.
  row.start:SetStyle(startIsPrimary(screen, key, face, cur) and "primary" or "default")
end


HU.createRow = createRow
HU.updateRow = updateRow
