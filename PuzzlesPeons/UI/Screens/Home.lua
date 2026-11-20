local ADDON, ns = ...
-- Home: the hub. Top to bottom: the header row (Supplies button, the two supply slots, gold), a "Continue
-- run" banner while a run is in progress, the dungeon list (state or the next medal's goal, likely drops,
-- the medals and a Start button each; a card whose Heroic version is open also has a Normal/Heroic switch,
-- and its Heroic face shows the modifier instead of the drops), the recruitment contract panel (locked / choose / target with
-- progress), the "Next:" goal line, the one-time helper hint, and a summary of the current team with its
-- leader and helper skills. The contract picker and the Supplies shop are modal panels over the content area.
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
local MEDAL_SMALL, MEDAL_SMALL_GAP = 16, 2   -- when the name, the switch and four medals crowd the row
local MAX_MEDALS = 4                 -- Cleared, Swift, Restricted and (Revision 4) Heroic
local MODE_W, MODE_H = 86, 18        -- the Normal/Heroic switch in a card's name row
local CONTRACT_H, CONTRACT_LOCKED_H = 58, 28
local CALLOUT_H = 32
local SECTION_GAP, TIGHT_GAP = 6, 4
local NEXT_H, NEXT_TIGHT_H = 22, 18  -- the "Next:" line: one line of text (two add a line's height)
local MESSAGE_H = 16
local WELL = 20                      -- a supply slot in the header row

-- Contract picker (a modal over the content area).
local PICK_W, PICK_H = 368, 592
local PICK_ROW_H, PICK_ROW_GAP, PICK_ROWS = 56, 4, 8
local PICK_LIST_H = PICK_ROW_H * PICK_ROWS + PICK_ROW_GAP * (PICK_ROWS - 1)   -- 476
local PICK_COL_W = PICK_W - 16 - 12                                           -- 340: beside the scroll track
local PICK_LEVEL = 25                -- above the nav strip (+20), below the confirm dialog (+40)

-- Supplies shop (a modal like the picker).
local SUP_W = 368
local SUP_ROW_H, SUP_ROW_GAP, SUP_ROWS = 54, 4, 5
local SUP_LIST_H = SUP_ROW_H * SUP_ROWS + SUP_ROW_GAP * (SUP_ROWS - 1)        -- 286
local SUP_COL_W = SUP_W - 16 - 12                                             -- 340
local SUP_SLOT_H = 40
local SUP_LIST_Y = -134
local SUP_H = -SUP_LIST_Y + SUP_LIST_H + 8 + 28 + 10                          -- 466
local SUP_BUTTON_W = 82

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

-- face: the Heroic info (UI.Data.heroic) when the card shows its Heroic side, else nil.
local function rewardLines(def, key, face)
  local D = UI.Data
  local lines = {}
  local floors = type(def.floors) == "table" and #def.floors or 0
  -- The card has no room for the blurb: it opens the tooltip.
  if def.blurb and def.blurb ~= "" then lines[#lines + 1] = { def.blurb, "dim" } end
  lines[#lines + 1] = fmtInt(floors) .. " floors, ending in a boss."
  -- What beats a team in this dungeon comes first; the level comparison is the second, smaller guide.
  -- On the Heroic face that is the modifier (the normal advice counts combos the modifier may change).
  local advice = D.dungeonAdvice(key)
  if face then
    lines[#lines + 1] = { "Heroic: " .. face.modifier.name, "heroic" }
    if face.modifier.text ~= "" then lines[#lines + 1] = { face.modifier.text, "goldBright" } end
  elseif advice then
    lines[#lines + 1] = { advice, "goldBright" }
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
  local rw = def.rewards
  if type(rw) == "table" then
    if rw.floorXp or rw.floorGold then
      lines[#lines + 1] = "Each floor: " .. fmt(rw.floorXp) .. " XP, " .. fmt(rw.floorGold) .. " gold."
    end
    if rw.bossXp or rw.bossGold then
      lines[#lines + 1] = "Boss: " .. fmt(rw.bossXp) .. " XP, " .. fmt(rw.bossGold) .. " gold."
    end
    if face then
      local summary = face.summary
      if summary == "" then
        summary = "Enemy HP " .. D.mult(face.hpMult) .. ", attack " .. D.mult(face.atkMult) .. ". XP and gold " ..
          D.mult(face.rewardMult) .. "."
      end
      lines[#lines + 1] = { "On Heroic: " .. summary:sub(1, 1):lower() .. summary:sub(2), "heroic" }
      if face.contractGain > 1 then
        lines[#lines + 1] = { "Each Heroic win adds " .. fmtInt(face.contractGain) .. " contract progress.", "gold" }
      end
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
  local drops, dropsLine = D.drops(key, face)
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
  local state = D.dungeonState(key)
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
  local medals = D.medals(key)
  if #medals > 0 then
    local earned = 0
    for i = 1, #medals do
      if medals[i].earned then earned = earned + 1 end
    end
    lines[#lines + 1] = " "
    lines[#lines + 1] = { "Medals: " .. fmtInt(earned) .. " of " .. fmtInt(#medals) ..
      " earned. Each pays gold once and adds 1 contract progress.", earned == #medals and "good" or "gold" }
    -- Every medal with its goal, so the icons need no second hover to be understood.
    for i = 1, #medals do
      local m = medals[i]
      local pay = m.gold > 0 and (", +" .. fmt(m.gold) .. " gold") or ""
      lines[#lines + 1] = { (m.earned and "Earned: " or "To earn: ") .. m.name .. ". " .. D.medalGoal(m.desc) ..
        (m.earned and "" or pay) .. ".", m.earned and "good" or "text" }
    end
  end
  return lines
end

-- The first medal still to earn, or nil.
local function nextMedal(medals)
  for i = 1, #medals do
    if not medals[i].earned then return medals[i] end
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
  local medals = UI.Data.medals(key)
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
      m.icon:SetAlpha(medal.earned and 1 or (locked and 0.3 or 0.5))
      local c = medal.earned and Theme.colors.borderBright or Theme.colors.borderDim
      m.edge:SetColorTexture(c[1], c[2], c[3], medal.earned and 1 or 0.7)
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
    onClick = function() screen:StartRun(row.key, row.face ~= nil) end,
    onBlocked = function(_, reason)
      if reason then screen.message:Say(reason) end
    end,
  })
  row.start:SetPoint("BOTTOMRIGHT", -G - 2, G)

  -- The whole card explains the dungeon on hover: blurb, level check, rewards and every drop with its chance.
  W.Tooltip.Attach(row, function(self)
    if not self.def then return nil end
    return self.def.name .. (self.face and ", Heroic" or ""), rewardLines(self.def, self.key, self.face)
  end)

  return row
end

-- hidden: the card shows its Heroic face, which has the modifier's text here (the drops are in the tooltip).
local function updateDrops(row, key, locked, hidden)
  local D = UI.Data
  local drops = hidden and {} or D.drops(key)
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
  local screen = row.screen

  row.icon:SetTexture(D.dungeonIcon(def))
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
  local teamLevel, members = D.teamLevel()
  if face then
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
    local info = fmtInt(floors) .. " floors    Recommended Lv " .. fmtInt(recommended)
    if members > 0 then
      local mine = "Your team: Lv " .. fmtInt(teamLevel)
      info = info .. "    " .. (locked and mine or Theme.Paint(levelColor(teamLevel, recommended), mine))
    end
    row.info:SetText(info)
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

  updateDrops(row, key, locked, face ~= nil)
  local medalsW = updateMedals(row, key, locked)

  -- The name row, right to left: medals, the switch, and the name in what is left. A name too long for
  -- that (a wider font, a longer dungeon name) gets the room back from smaller medals.
  local function nameRoom(w) return TEXT_W - w - 6 - (open and (MODE_W + 6) or 0) end
  local nameNeeds = row.name.GetStringWidth and row.name:GetStringWidth() or 0
  if open and nameNeeds > nameRoom(medalsW) then medalsW = updateMedals(row, key, locked, true) end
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

  local medal = (not locked and state.clears > 0) and nextMedal(D.medals(key)) or nil
  -- The Heroic medal is not a goal for the normal face's state line.
  if medal and medal.id == "heroic" then medal = nil end
  if locked then
    row.state:SetText("Locked: clear " .. (state.unlockedBy or "the previous dungeon") .. " first")
    Theme.SetColor(row.state, "bad")
  elseif medal then
    -- Cleared, with a medal still to earn: its goal in words (the clears and the best time are in the tooltip).
    row.state:SetText(medalGoalLine(medal, state))
    Theme.SetColor(row.state, "text")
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

  local startTip = { (face and "Begins a Heroic run" or "Begins a run") ..
    " with your current team. You can leave at any time and come back to the same turn." }
  local advice = D.dungeonAdvice(key)
  if face then
    startTip[#startTip + 1] = { face.modifier.name .. ": " .. face.modifier.text, "heroic" }
  elseif advice then
    startTip[#startTip + 1] = { advice, "goldBright" }
  end
  local bringing, bringColor = D.loadoutLine()
  if bringing then startTip[#startTip + 1] = { bringing, bringColor } end
  row.start:SetTip("Start " .. (def.name or key) .. (face and ", Heroic" or ""), startTip)
  if locked then
    row.start:SetLabel("Locked")
    row.start:SetOn(false, "Clear " .. (state.unlockedBy or "the previous dungeon") .. " first.")
  elseif run then
    row.start:SetLabel("Start")
    row.start:SetOn(false, "Finish or abandon your current run first (" .. run.title .. ").")
  else
    local played = state.clears > 0
    if face then played = face.clears > 0 end
    row.start:SetLabel(played and "Replay" or "Start")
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
    lines[#lines + 1] = { "You have no contract, so your victories add no progress.", "goldBright" }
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
  -- Where it also drops: a creature that drops nowhere is the one a contract is really for.
  if o.drops then
    if #o.drops == 0 then
      body[#body + 1] = { "It drops in no dungeon: a contract is the only way to get it.", "good" }
    else
      body[#body + 1] = { "Also drops in (chance for each one you defeat):", "dim" }
      for _, d in ipairs(o.drops) do
        body[#body + 1] = { "  " .. d.name .. "  " .. D.percent(d.chance), "text" }
      end
    end
  end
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
  row.name:SetPoint("TOPLEFT", 50, -6)
  row.name:SetJustifyH("LEFT")

  row.kind = W.Text(row, "small", nil, "text")
  row.kind:SetPoint("TOPLEFT", 50, -23)
  row.kind:SetJustifyH("LEFT")

  row.status = W.Text(row, "small", nil, "good")
  row.status:SetPoint("TOPRIGHT", -8, -7)
  row.status:SetJustifyH("RIGHT")

  row.need = W.Text(row, "small", nil, "dim")
  row.need:SetPoint("TOPRIGHT", -8, -23)
  row.need:SetJustifyH("RIGHT")

  -- Third line: where the creature also drops ("Also drops in Westfall (15%)" / "Only from a contract").
  row.drops = W.Text(row, "small", nil, "dim")
  row.drops:SetPoint("TOPLEFT", 50, -38)
  row.drops:SetJustifyH("LEFT")
  row.drops:SetWidth(PICK_COL_W - 50 - 8)
  if row.drops.SetWordWrap then row.drops:SetWordWrap(false) end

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
  local dropText, dropColor = D.dropPlacesLine(o.drops)
  row.drops:SetText(dropText or "")
  if dropText then Theme.SetColor(row.drops, dropColor) end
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
-- Supplies: the slots in the header row and the shop
---------------------------------------------------------------------------------------------------

-- What a supply slot says about itself: tooltip title and body. `s` is a D.loadoutSlots entry or false.
local function slotTooltip(s, inShop)
  local D = UI.Data
  if not s then
    return "Empty supply slot", {
      "Bring up to " .. fmtInt(D.loadoutMax()) .. " supplies into a dungeon: potions and oils for the hard moments.",
      { D.SUPPLY_HOW, "goldBright" },
      { inShop and "Press Bring on a supply below." or "Click to open Supplies.", "good" } }
  end
  local extra
  if s.stocked then
    extra = { inShop and "Packed for your next run. Click to leave it behind." or "Packed for your next run. Click to change it.", "good" }
  elseif s.onRun then
    extra = { "With you on the run in progress. If you don't use it, it comes back to your bag.", "dim" }
  else
    extra = { "Out of stock: you have none left, so it stays behind. Buy one and it comes along again" ..
      (inShop and ", or click to free the slot." or "."), "bad" }
  end
  return D.supplyTooltip(s, extra)
end

-- Marks the slots whose supply is out of stock only because the run in progress is carrying it.
local function loadoutSlots()
  local D = UI.Data
  local slots = D.loadoutSlots()
  local db = ns.db
  local run = db and db.run
  local carried = {}
  for _, s in ipairs(run and type(run.supplies) == "table" and run.supplies or {}) do
    if type(s) == "table" and s.key and not s.used then carried[s.key] = (carried[s.key] or 0) + 1 end
  end
  for i = 1, #slots do
    local s = slots[i]
    if s and not s.stocked and (carried[s.key] or 0) > 0 then
      carried[s.key] = carried[s.key] - 1
      s.onRun = true
    end
  end
  return slots
end

-- A small square showing one loadout slot (header row).
local function createWell(f, index)
  local w = CreateFrame("Button", nil, f)
  w:SetSize(WELL, WELL)
  w.edge = w:CreateTexture(nil, "BACKGROUND")
  w.edge:SetAllPoints()
  w.bg = w:CreateTexture(nil, "BORDER")
  w.bg:SetPoint("TOPLEFT", 1, -1)
  w.bg:SetPoint("BOTTOMRIGHT", -1, 1)
  w.bg:SetColorTexture(0.04, 0.03, 0.02, 1)
  w.icon = w:CreateTexture(nil, "ARTWORK")
  w.icon:SetPoint("TOPLEFT", 1, -1)
  w.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  w.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  w.plus = W.Text(w, "small", "+", "dim")
  w.plus:SetPoint("CENTER", 0, 0)
  w.hover = w:CreateTexture(nil, "OVERLAY")
  w.hover:SetAllPoints()
  w.hover:SetColorTexture(1, 1, 1, 0.18)
  w.hover:Hide()
  w:SetScript("OnEnter", function(self)
    self.hover:Show()
    W.Tooltip.Show(self, slotTooltip(self.slot, false))
  end)
  w:SetScript("OnLeave", function(self)
    self.hover:Hide()
    W.Tooltip.Hide()
  end)
  w:SetScript("OnHide", function(self) self.hover:Hide() end)
  w:SetScript("OnClick", function()
    W.Sound("click")
    W.Safe(f.OpenSupplies, f)
  end)
  w.index = index
  return w
end

local function updateWell(w, s)
  w.slot = s
  w.icon:SetShown(s and true or false)
  w.plus:SetShown(not s)
  local c = Theme.colors.borderDim
  if s then
    w.icon:SetTexture(s.icon)
    local dimmed = not s.stocked
    if w.icon.SetDesaturated then w.icon:SetDesaturated(dimmed) end
    w.icon:SetAlpha(dimmed and 0.45 or 1)
    c = s.stocked and Theme.colors.borderBright or (s.onRun and Theme.colors.border or Theme.colors.bad)
  end
  w.edge:SetColorTexture(c[1], c[2], c[3], 1)
end

-- One of the shop's two "bringing" slots: the icon, the name and what a click does.
local function createShopSlot(parent, f, index, width)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(width, SUP_SLOT_H)
  Theme.ApplyBackdrop(b, "thin", nil, Theme.colors.borderDim)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetPoint("TOPLEFT", 2, -2)
  b.bg:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(28, 28)
  b.icon:SetPoint("LEFT", 6, 0)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.name = W.Text(b, "small", nil, "text")
  b.name:SetPoint("TOPLEFT", 40, -6)
  b.name:SetJustifyH("LEFT")
  b.name:SetWidth(width - 46)
  if b.name.SetWordWrap then b.name:SetWordWrap(false) end
  b.sub = W.Text(b, "small", nil, "dim")
  b.sub:SetPoint("TOPLEFT", 40, -21)
  b.sub:SetJustifyH("LEFT")
  b.sub:SetWidth(width - 46)
  if b.sub.SetWordWrap then b.sub:SetWordWrap(false) end
  local function paint(self)
    local s = self.slot
    local c = Theme.colors.borderDim
    if s and s.stocked then c = Theme.colors.borderBright elseif s and not s.onRun then c = Theme.colors.bad end
    if self.ppHover and s then c = Theme.colors.white end
    self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
    if s then self.bg:SetColorTexture(0.20, 0.15, 0.08, 0.95) else self.bg:SetColorTexture(0.06, 0.05, 0.04, 0.9) end
  end
  b.Paint = paint
  b:SetScript("OnEnter", function(self)
    self.ppHover = true
    paint(self)
    W.Tooltip.Show(self, slotTooltip(self.slot, true))
  end)
  b:SetScript("OnLeave", function(self)
    self.ppHover = false
    paint(self)
    W.Tooltip.Hide()
  end)
  b:SetScript("OnHide", function(self) self.ppHover = false end)
  b:SetScript("OnClick", function(self)
    if not self.slot then return end
    W.Sound("click")
    W.Safe(f.Unpack, f, index)
  end)
  return b
end

local function updateShopSlot(b, s)
  b.slot = s
  b.icon:SetShown(s and true or false)
  if s then
    b.icon:SetTexture(s.icon)
    if b.icon.SetDesaturated then b.icon:SetDesaturated(not s.stocked) end
    b.icon:SetAlpha(s.stocked and 1 or 0.45)
    b.name:SetText(s.name)
    Theme.SetColor(b.name, s.stocked and "text" or "dim")
    if s.stocked then
      b.sub:SetText("Click to leave it behind")
      Theme.SetColor(b.sub, "dim")
    elseif s.onRun then
      b.sub:SetText("On the run in progress")
      Theme.SetColor(b.sub, "dim")
    else
      b.sub:SetText("Out: click to clear")
      Theme.SetColor(b.sub, "bad")
    end
  else
    b.name:SetText("Empty slot")
    Theme.SetColor(b.name, "dim")
    b.sub:SetText("Press Bring on a supply")
    Theme.SetColor(b.sub, "dim")
  end
  b.name:ClearAllPoints()
  b.name:SetPoint("TOPLEFT", s and 40 or 10, -6)
  b.sub:ClearAllPoints()
  b.sub:SetPoint("TOPLEFT", s and 40 or 10, -21)
  b:Paint()
end

-- One supply in the shop: icon, name, what it does, how many are in the bag, Buy and Bring.
local function createSupplyRow(parent, f)
  local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  row:SetSize(SUP_COL_W, SUP_ROW_H)
  Theme.ApplyBackdrop(row, "thin", nil, Theme.colors.borderDim)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetPoint("TOPLEFT", 2, -2)
  row.bg:SetPoint("BOTTOMRIGHT", -2, 2)
  row.bg:SetColorTexture(0.09, 0.07, 0.05, 0.92)

  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(38, 38)
  row.icon:SetPoint("LEFT", 7, 0)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  -- How many the bag holds, on the icon's corner.
  row.countBg = row:CreateTexture(nil, "OVERLAY")
  row.countBg:SetSize(20, 13)
  row.countBg:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 0, 0)
  row.countBg:SetColorTexture(0, 0, 0, 0.8)
  row.count = W.Text(row, "small", nil, "white")
  row.count:SetPoint("CENTER", row.countBg, "CENTER", 0, 0)

  local textW = SUP_COL_W - 52 - SUP_BUTTON_W - 14
  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("TOPLEFT", 52, -6)
  row.name:SetJustifyH("LEFT")
  row.name:SetWidth(textW)
  if row.name.SetWordWrap then row.name:SetWordWrap(false) end
  row.text = W.TextBlock(row, "small", textW, LINE * 2, "text")
  row.text:SetPoint("TOPLEFT", 52, -22)

  local function blocked(_, reason)
    if reason then f:SupplyNote(reason, "bad") end
  end
  row.buy = W.Button(row, {
    text = "Buy", width = SUP_BUTTON_W, height = 22, font = "small", icon = Theme.Icon("gold"),
    onClick = function() f:Buy(row.supply) end, onBlocked = blocked,
  })
  row.buy:SetPoint("TOPRIGHT", -5, -4)
  row.bring = W.Button(row, {
    text = "Bring", width = SUP_BUTTON_W, height = 22, font = "small",
    onClick = function() f:Pack(row.supply) end, onBlocked = blocked,
  })
  row.bring:SetPoint("BOTTOMRIGHT", -5, 4)

  -- The row itself explains the supply on hover.
  W.Tooltip.Attach(row, function(self)
    if not self.supply then return nil end
    return UI.Data.supplyTooltip(self.supply)
  end)
  return row
end

-- The loadout slot a new supply replaces when both are taken: the first whose supply ran out (one that is
-- only with the run in progress goes last, since it comes back to the bag). nil when every slot is stocked.
local function replaceableSlot()
  local slots = loadoutSlots()
  local fallback
  for i = 1, #slots do
    local slot = slots[i]
    if slot and not slot.stocked then
      if not slot.onRun then return i, slot end
      fallback = fallback or i
    end
  end
  if fallback then return fallback, slots[fallback] end
  return nil
end

local function updateSupplyRow(row, s)
  local D = UI.Data
  row.supply = s
  row.icon:SetTexture(s.icon)
  row.count:SetText("x" .. fmtInt(s.count))
  Theme.SetColor(row.count, s.count > 0 and "white" or "dim")
  row.name:SetText(s.name)
  row.text:SetText(s.text)

  row.buy:SetLabel("Buy " .. fmt(s.cost))
  row.buy:SetTip("Buy " .. s.name, {
    fmt(s.cost) .. " gold for one. It goes into your bag and stays there until you use it in a dungeon.",
    { "You have " .. fmt(D.gold()) .. " gold and " .. fmtInt(s.count) .. " of these.", "dim" } })
  row.buy:SetOn(s.afford, "Not enough gold: it costs " .. fmt(s.cost) .. " and you have " .. fmt(D.gold()) .. ".")

  -- A slot whose supply has run out still holds its place (it fills again when one is bought). Bring takes
  -- an empty slot, or else replaces a slot that ran out. The label says why it is off, no hovering needed.
  local packedCount, cap = #D.loadout(), D.loadoutMax()
  row.bring:SetTip("Bring " .. s.name, {
    "Packs one for your next run. You can bring up to " .. fmtInt(cap) .. " supplies, and the same one twice.",
    { "It takes an empty slot, or replaces one whose supply ran out.", "dim" },
    { D.SUPPLY_HOW, "goldBright" }, { D.SUPPLY_BACK, "dim" } })
  local label = "Bring"
  if s.free <= 0 then
    local why = "You have none in your bag. Buy one first."
    label = "Buy first"
    if s.count > 0 then
      why = "Every one you have is already packed. Buy another to bring two."
      label = "Packed"
    elseif s.packed > 0 then
      why = "It has a slot but you have none left. Buy one and it comes along."
    end
    row.bring:SetOn(false, why)
  elseif packedCount >= cap and not replaceableSlot() then
    label = "Slots full"
    row.bring:SetOn(false, "Your supply slots are taken. Click one above to leave it behind.")
  else
    row.bring:SetOn(true)
  end
  row.bring:SetLabel(label)
  -- Bought but not packed: Bring is the next click.
  row.bring:SetStyle((row.bring:IsOn() and s.packed == 0) and "primary" or "default")
end

local function createSupplies(f)
  local host = (UI.frame and UI.frame.content) or f
  local shade = CreateFrame("Button", nil, host)
  shade:SetAllPoints(host)
  shade:SetFrameLevel(host:GetFrameLevel() + PICK_LEVEL)
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  local sc = Theme.colors.shade
  dim:SetColorTexture(sc[1], sc[2], sc[3], sc[4])

  local box = W.Panel(shade, "leather")
  box:SetSize(SUP_W, SUP_H)
  box:SetPoint("CENTER", 0, 10)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")
  shade.box = box

  shade.title = W.Text(box, "header", "Supplies", "gold")
  shade.title:SetPoint("TOPLEFT", G + 4, -12)
  shade.gold = W.Gold(box, "highlight")
  shade.gold:SetPoint("TOPRIGHT", -G - 4, -13)
  W.Tooltip.Attach(shade.gold, "Gold", "Earned in dungeons and from medals.")

  shade.intro = W.TextBlock(box, "small", SUP_W - 28, LINE * 2, "text")
  shade.intro:SetPoint("TOPLEFT", G + 4, -36)

  shade.bringing = W.Text(box, "normalSmall", "Bringing on your next run", "gold")
  shade.bringing:SetPoint("TOPLEFT", G + 4, -70)
  shade.slots = {}
  local slotGap = 6
  local slotW = math.floor((SUP_COL_W - slotGap) / 2)
  for i = 1, 2 do
    local slot = createShopSlot(box, f, i, slotW)
    slot:SetPoint("TOPLEFT", G + (i - 1) * (slotW + slotGap), -86)
    shade.slots[i] = slot
  end

  shade.list = W.ScrollList(box, {
    width = SUP_COL_W + 12, height = SUP_LIST_H, rowHeight = SUP_ROW_H, gap = SUP_ROW_GAP, colWidth = SUP_COL_W,
    create = function(listParent) return createSupplyRow(listParent, f) end,
    update = updateSupplyRow,
  })
  shade.list:SetPoint("TOPLEFT", G, SUP_LIST_Y)

  -- What the last click did, or why it did nothing.
  -- Two lines, never cut: the reason a Bring is refused has to be readable without hovering.
  shade.note = W.TextBlock(box, "small", SUP_W - 96 - G * 3, LINE * 2, "dim")
  shade.note:SetPoint("BOTTOMLEFT", G + 4, G + 4)
  shade.note:SetJustifyV("MIDDLE")

  shade.done = W.Button(box, {
    text = "Done", width = 96, height = 28,
    tooltip = "Done", tooltipBody = "Back to the dungeon list. What you packed goes with your next run.",
    onClick = function() f:CloseSupplies() end,
  })
  shade.done:SetPoint("BOTTOMRIGHT", -G, G + 2)

  shade:SetScript("OnClick", function() f:CloseSupplies() end)
  shade:Hide()
  return shade
end

---------------------------------------------------------------------------------------------------
-- The "Next:" goal line
---------------------------------------------------------------------------------------------------

-- What a click on the line does, for its tooltip.
local GOAL_HINT = {
  evolve = "Click to open the Team screen with it selected.",
  gold = "Click to open Supplies. Training on the Team screen is the other way to spend gold.",
  dungeon = "Click to see which dungeon that is.",
  medal = "Click to see the medal and what it asks for.",
  contract = "Click to see your contract.",
  none = "Click to look at your collection on the Team screen.",
}

-- A goal in fewer words, for when the line has room for one line only and the core's sentence needs two.
-- nil when there is no shorter way to say it (the line is then cut, and its tooltip has it in full).
local function goalShort(goal)
  local D = UI.Data
  if goal.kind == "gold" and goal.gold then
    return fmt(goal.gold) .. " gold to spend: buy Supplies or train your team."
  end
  if goal.kind == "medal" and goal.target and goal.medal then
    for _, m in ipairs(D.medals(goal.target)) do
      if m.id == goal.medal then
        return D.dungeonName(goal.target) .. " medal " .. m.name .. ": " .. D.medalGoal(m.desc, true) .. "."
      end
    end
  end
  if goal.kind == "evolve" and goal.key then return D.name(goal.key) .. " can evolve! Open Team." end
  if goal.kind == "contract" and not goal.contract then return "Pick a recruitment contract." end
  if goal.kind == "dungeon" and goal.target then return "Clear " .. D.dungeonName(goal.target) .. "." end
  return nil
end

local function goalIcon(goal)
  local D = UI.Data
  if goal.kind == "evolve" and goal.key then return D.icon(goal.key) end
  if goal.kind == "gold" then return Theme.Icon("gold") end
  if goal.kind == "dungeon" and goal.target then return D.dungeonIcon(D.dungeon(goal.target)) end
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
  W.Tooltip.Attach(f.gold, function()
    if UI.Data.suppliesOn() then
      return "Gold", "Earned in dungeons and from medals. Pays for Supplies here, and for Training and evolutions on the Team screen."
    end
    return "Gold", "Earned in dungeons and from medals. Pays for Training and evolutions on the Team screen."
  end)

  -- Supplies: the two slots for the next run and the button that opens the shop, left of the gold.
  f.wells = {}
  for i = 2, 1, -1 do
    local well = createWell(f, i)
    well:SetPoint("TOPRIGHT", -G - 74 - (2 - i) * (WELL + 3), -G + 4)
    f.wells[i] = well
  end
  f.supplyButton = W.Button(f, {
    text = "Supplies", width = 84, height = WELL, font = "small", icon = Theme.Icon("supplies"),
    tooltip = "Supplies", tooltipBody = {
      "Potions and oils for the hard moments. Buy them with gold and bring up to two into a dungeon.",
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

  f.list = W.ScrollList(f, {
    width = INNER + G, height = LIST_H, rowHeight = ROW_H, gap = ROW_GAP, colWidth = INNER,
    create = function(listParent) return createRow(listParent, f) end,
    update = updateRow,
  })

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

  -- Which cards show their Heroic face: [dungeon key] = true. Kept while the window lives.
  f.heroicOn = {}

  function f:SetHeroic(key, on)
    self.heroicOn[key] = on and true or nil
    self.list:Refresh()
  end

  function f:StartRun(key, heroic)
    local D = UI.Data
    local run, reason = D.startRun(key, heroic)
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
    self:CloseSupplies()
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

  -------------------------------------------------------------------------------------------- supplies

  function f:SuppliesShown()
    return self.shop ~= nil and self.shop:IsShown()
  end

  function f:SupplyNote(text, colorKey)
    if not self.shop then return end
    self.shop.note:SetText(text or "")
    Theme.SetColor(self.shop.note, colorKey or "dim")
  end

  -- Re-reads the shop from the saved game (after a buy, a pack, or anything else that moved gold).
  function f:RefreshSupplies()
    if not self:SuppliesShown() then return end
    local D = UI.Data
    local shop = self.shop
    shop.gold:SetAmount(D.gold())
    local slots = loadoutSlots()
    for i = 1, #shop.slots do updateShopSlot(shop.slots[i], slots[i] or false) end
    shop.list:SetItems(D.supplies())
  end

  function f:OpenSupplies()
    local D = UI.Data
    if not D.suppliesOn() then return end
    self:ClosePicker()
    if not self.shop then self.shop = createSupplies(self) end
    local shop = self.shop
    shop.intro:SetText("Bring up to " .. fmtInt(D.loadoutMax()) .. " into a dungeon. Using one costs no turn: press it on the " ..
      "battle screen when you need it. What you don't use comes back.")
    W.Tooltip.Hide()
    shop:Show()
    if D.run() then
      self:SupplyNote("Run in progress: what you pack is for the next run.", "dim")
    else
      self:SupplyNote("Point at a supply to see what it does.", "dim")
    end
    self:RefreshSupplies()
  end

  function f:CloseSupplies()
    if self:SuppliesShown() then
      W.Tooltip.Hide()
      self.shop:Hide()
    end
  end

  -- Buy one. The gold, the goal line and the Team badge can all change with it.
  function f:Buy(s)
    local D = UI.Data
    if not s then return end
    local ok, reason = D.buySupply(s.key)
    if ok then
      W.Sound("coin")
      self:Refresh()
      local free = #D.loadout() < D.loadoutMax()
      local packed = false
      for _, key in ipairs(D.loadout()) do
        if key == s.key then packed = true end
      end
      if packed then
        self:SupplyNote("Bought " .. s.name .. ". It is packed for your next run.", "good")
      elseif free then
        self:SupplyNote("Bought " .. s.name .. ". Press Bring to take it along.", "good")
      else
        self:SupplyNote("Bought " .. s.name .. ". It waits in your bag.", "good")
      end
    else
      W.Sound("error")
      self:SupplyNote(reason, "bad")
      self:Refresh()
    end
  end

  -- Bring one more of a supply on the next run. With a slot free it goes there; with both taken it replaces
  -- the first slot whose supply ran out. A stocked slot is never replaced: that is a click on the slot.
  function f:Pack(s)
    local D = UI.Data
    if not s then return end
    local slots = loadoutSlots()
    local keys, replaced = {}, nil
    for i = 1, #slots do
      if slots[i] then keys[#keys + 1] = slots[i].key end
    end
    if #keys >= D.loadoutMax() then
      local index, gone = replaceableSlot()
      if not index then
        self:SupplyNote("Your supply slots are taken. Click one above to leave it behind.", "bad")
        W.Sound("error")
        return
      end
      -- `keys` is dense, so find the entry by walking the slots in order.
      local at = 0
      for i = 1, index do
        if slots[i] then at = at + 1 end
      end
      keys[at] = s.key
      replaced = gone
    else
      keys[#keys + 1] = s.key
    end
    local ok, reason = D.setLoadout(keys)
    if ok then
      self:Refresh()
      if replaced then
        self:SupplyNote(s.name .. " replaces " .. replaced.name .. ", which ran out.", "good")
      else
        self:SupplyNote(s.name .. " is packed for your next run.", "good")
      end
    else
      W.Sound("error")
      self:SupplyNote(reason, "bad")
      self:Refresh()
    end
  end

  -- Leave the supply in loadout slot `index` behind (it stays in the bag).
  function f:Unpack(index)
    local D = UI.Data
    local slots = D.loadoutSlots()
    local gone = slots[index]
    if not gone then return end
    local keys = {}
    for i, slot in ipairs(slots) do
      if i ~= index and slot then keys[#keys + 1] = slot.key end
    end
    local ok, reason = D.setLoadout(keys)
    if ok then
      self:Refresh()
      self:SupplyNote(gone.name .. " stays behind. It is still in your bag.", "dim")
    else
      W.Sound("error")
      self:SupplyNote(reason, "bad")
      self:Refresh()
    end
  end

  -------------------------------------------------------------------------------------------- next goal

  -- The line is shown when there is a goal, unless the message line is using its place (nextShared).
  function f:ShowNext()
    local on = self.goal ~= nil and not (self.nextShared and self.message:IsSaying())
    self.next:SetShown(on)
  end

  -- Lights up a dungeon's card: a flash that fades, and a bright border that stays until the screen is left.
  function f:Highlight(key)
    self.highlight = key
    local items = self.list.items
    for i = 1, #items do
      if UI.Data.dungeonKey(items[i]) == key then self.list:ScrollTo(i - 2) end
    end
    self.list:Refresh()
    for _, row in ipairs(self.list.cells) do
      if row:IsShown() and row.key == key then
        W.StopAnimations(row)
        row.glow:SetAlpha(0.3)
        W.Animate(row, 1.2, function(p) row.glow:SetAlpha(0.3 * (1 - p)) end)
        return row
      end
    end
    return nil
  end

  -- A click on the "Next:" line.
  function f:FollowGoal()
    local D = UI.Data
    local goal = self.goal
    if not goal then return end
    if goal.kind == "evolve" then
      UI.Show("team", goal.target)
    elseif goal.kind == "gold" then
      if D.suppliesOn() then self:OpenSupplies() else UI.Show("team") end
    elseif goal.kind == "dungeon" then
      local row = self:Highlight(goal.target)
      if row then self.message:Say(goal.text, "gold") end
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
      D.skillLines(team.leader, team.helper, nil)
      return
    end
    local text = "HP " .. fmt(preview.hp) .. "    RCV " .. fmt(preview.rcv)
    if preview.moveTime and ns.Describe and ns.Describe.seconds then
      text = text .. "    Move " .. ns.Describe.seconds(preview.moveTime)
    end
    team.totals:SetText(text)
    -- Each skill line ends with the members its multipliers reach ("Affects: Tidehunter, Forager."), and a
    -- skill that reaches one member or none with what it is for ("Works best with: Gnolls, Beasts.").
    -- Five lines between them: the leader's skill takes up to three, the helper's what is left.
    D.skillLines(team.leader, team.helper, preview, 5, 3)
  end

  function f:Refresh()
    local D = UI.Data
    local hasCore = ns.db ~= nil and ns.db.profile ~= nil and ns.Game ~= nil
    self.problem:SetShown(not hasCore)
    self.list:SetShown(hasCore)
    self.team:SetShown(hasCore)
    self.gold:SetShown(hasCore)
    local suppliesOn = hasCore and D.suppliesOn()
    self.supplyButton:SetShown(suppliesOn)
    for i = 1, #self.wells do self.wells[i]:SetShown(suppliesOn) end
    if not suppliesOn then self:CloseSupplies() end
    if not hasCore then
      self.continue:Hide()
      self.hint:Hide()
      self.legend:Hide()
      self.contract:Hide()
      self.helperHint:Hide()
      self.goal = nil
      self.next:Hide()
      self:ClosePicker()
      self.problem:SetText("Puzzles & Peons could not load its game data.\n\n" .. tostring(ns.loadError or "") ..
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

    -- Bottom up: the team summary (fixed) and the helper hint on top of it.
    local hintDue = D.helperHintDue()
    self.helperHint:SetShown(hintDue)
    local floorY = -(UI.CONTENT_H - UI.NAV_H - 6 - TEAM_H)     -- y of the team panel's top edge
    if hintDue then floorY = floorY + CALLOUT_H + 4 end

    -- Top down: banner, dungeon list, contract panel. Returns where each starts and where the stack ends.
    local function stack(gap)
      local y = -G - 26
      local bannerY = y
      if run then y = y - BANNER_H - 4 end
      local listY = y
      y = y - LIST_H - gap
      local contractY = y
      if contractH > 0 then y = y - contractH - gap end
      return bannerY, listY, contractY, y
    end
    -- With a run in progress, an active contract and the helper hint all up, the strip between the two
    -- stacks is one line high: the gaps tighten, the goal line takes it, and the message line borrows it.
    local gap = SECTION_GAP
    local bannerY, listY, contractY, y = stack(gap)
    local tight = goal ~= nil and (y - floorY) < NEXT_H + gap + MESSAGE_H
    if tight then
      gap = TIGHT_GAP
      bannerY, listY, contractY, y = stack(gap)
    end

    if run then
      self.continue:SetLabel("Continue run: " .. run.title .. " (floor " ..
        fmtInt(run.floor) .. " of " .. fmtInt(run.floors) .. ")")
      self.continue:ClearAllPoints()
      self.continue:SetPoint("TOPLEFT", G, bannerY)
      self.continue:Show()
      -- With no battle screen in this build the button would lead nowhere.
      local battle = ns.Screens.battle
      self.continue:SetOn(battle ~= nil and battle.create ~= nil, "The battle screen is not available in this build.")
    else
      self.continue:Hide()
    end
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", G, listY)
    self.list:SetItems(D.dungeons())
    if contractH > 0 then
      self.contract:ClearAllPoints()
      self.contract:SetPoint("TOPLEFT", G, contractY)
    end

    -- The "Next:" line, right under the contract panel.
    local nextBar = self.next
    self.nextShared = false
    self.message:ClearAllPoints()
    if goal then
      nextBar.goal = goal
      nextBar.icon:SetTexture(goalIcon(goal))
      nextBar.text:SetText(Theme.Paint("gold", "Next: ") .. Theme.Paint("goldBright", goal.text))
      local free = y - floorY
      local textH = W.TextHeight(nextBar.text, 2)
      -- A second line of text when the goal needs it and the strip has the room; otherwise the goal in
      -- fewer words (the tooltip always has the core's full sentence).
      if textH > LINE and (tight or free < NEXT_H + LINE + gap + MESSAGE_H) then
        local short = goalShort(goal)
        if short then nextBar.text:SetText(Theme.Paint("gold", "Next: ") .. Theme.Paint("goldBright", short)) end
        textH = LINE
      end
      nextBar.text:SetHeight(textH)
      local h = (tight and NEXT_TIGHT_H or NEXT_H) + (textH - LINE)
      local pad = math.floor((h - textH) / 2)
      nextBar:SetHeight(h)
      nextBar.text:ClearAllPoints()
      nextBar.text:SetPoint("TOPLEFT", 29, -pad)
      nextBar.icon:ClearAllPoints()
      nextBar.icon:SetPoint("TOPLEFT", 9, -math.floor((h - 14) / 2))
      nextBar:ClearAllPoints()
      nextBar:SetPoint("TOPLEFT", self, "TOPLEFT", G, y)
      nextBar:Paint()
      if tight then
        self.nextShared = true
        self.message:SetPoint("CENTER", nextBar, "CENTER", 0, 0)
      else
        y = y - h - gap
      end
    end
    if not self.nextShared then self.message:SetPoint("BOTTOM", self, "TOP", 0, floorY) end
    self.message.autoClear = self.nextShared   -- a message in the goal line's place must give it back
    self:ShowNext()

    -- What is left above the message line holds the medal legend, then the "pick a dungeon" paragraph.
    local room = (y - floorY) - MESSAGE_H
    local extras, extrasH = {}, 0
    local function offer(fs, h)
      local on = h > 0 and room - extrasH >= h + 6
      fs:SetShown(on)
      if on then
        extras[#extras + 1] = { fs, h }
        extrasH = extrasH + h + (#extras > 1 and 4 or 0)
      end
    end
    local medals = D.medals(D.dungeonKey(D.dungeons()[1] or {}) or "")
    local legend = {}
    for i = 1, #medals do
      legend[#legend + 1] = "|T" .. medals[i].icon .. ":12:12|t " .. Theme.Paint("text", medals[i].name)
    end
    self.legend:SetText(#legend > 0 and ("Medals:   " .. table.concat(legend, "   ") .. "   (each pays gold once)") or "")
    -- Four names and the note can be too long for one line: the note goes first (every tooltip has it).
    if #legend > 0 and (self.legend.GetStringWidth and self.legend:GetStringWidth() or 0) > INNER then
      self.legend:SetText("Medals:   " .. table.concat(legend, "   "))
    end
    offer(self.legend, (#legend > 0 and not tight) and LINE or 0)
    local hintH = W.TextHeight(self.hint, 3)
    offer(self.hint, run == nil and hintH or 0)
    local at = y - math.floor((room - extrasH) / 2)
    for i = 1, #extras do
      local fs, h = extras[i][1], extras[i][2]
      fs:SetHeight(h)
      fs:ClearAllPoints()
      fs:SetPoint("TOP", self, "TOP", 0, at)
      at = at - h - 4
    end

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

local function show(f)
  f.message:Clear()
  f:ClosePicker()
  f:CloseSupplies()
  clearHighlight(f)
  -- A Heroic run in progress (after a /reload, say): its card shows the side being played.
  local run = UI.Data.run()
  if run and run.heroic and run.key then f.heroicOn[run.key] = true end
  f:Refresh()
end

local function hide(f)
  f.message:Clear()
  f:ClosePicker()
  f:CloseSupplies()
  clearHighlight(f)
end

ns.Screens.home = { create = create, show = show, hide = hide }
