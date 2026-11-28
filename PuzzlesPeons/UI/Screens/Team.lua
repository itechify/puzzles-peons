local ADDON, ns = ...
-- Team: the saved-team tabs (five places: a click switches teams, "+ New" saves a copy of the current one in
-- a free place, "Clear N" frees the current one), the five team slots (slot 1 is the leader) and, set apart on the
-- right, slot 6: the helper borrowed for the next run (#62; it is picked on the Dungeons screen, never placed here),
-- the team's leader and helper skills,
-- a detail panel for the selected creature with its actions (set as leader, add, remove, train, evolve),
-- and the scrollable collection grid.
--
-- Placing: click a team slot (it is then "armed"), then click a creature in the collection. It goes into
-- that slot; a creature that was already on the team swaps places with the slot's occupant.
-- Every change goes through ns.Game; this screen only re-reads state afterwards.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local LINE = Theme.LINE
local INNER = 400 - G * 2            -- 384
local TABS_Y, TAB_W, TAB_H, TAB_GAP = -24, 34, 18, 3   -- the saved-team tabs, between the header and the slots
local SLOT, SLOT_GAP, HELPER_GAP = 48, 14, 24   -- five own slots, then the borrowed helper's (#62)
local SLOTS_Y = TABS_Y - TAB_H - 5   -- a selected slot's outline reaches 3 px above it
local SKILLS_Y = SLOTS_Y - SLOT - 35 -- leader and helper skill lines: five lines between them
local SKILL_LINES = 5
local DETAIL_Y, DETAIL_H = SKILLS_Y - 67, 262
local CALLOUT_H = 32
local MESSAGE_Y = DETAIL_Y - DETAIL_H - 2
local TITLE_Y = MESSAGE_Y - 16
local GRID_Y = TITLE_Y - 18
local CELL, CELL_GAP_X, CELL_GAP_Y = 44, 9, 3   -- two rows leave room for assist sockets and the saved-team hint
local GRID_COLS, GRID_ROWS = 7, 2
local GRID_H = CELL * GRID_ROWS + CELL_GAP_Y * (GRID_ROWS - 1)
-- Wave 8: "Train x5" and "Train to max" on the Train line's row; the line's text keeps the rest of the width.
local BULK_H, BULK_FIVE_W, BULK_MAX_W, BULK_GAP = 16, 56, 76, 4
local BULK_W = BULK_FIVE_W + BULK_GAP + BULK_MAX_W + 6

local fmtInt = Util.fmtInt
local function fmt(n) return Util.fmtThousands(n or 0) end

-- "the Leader slot", "the Helper slot", "slot 3".
local function slotName(slot)
  if slot == 1 then return "the Leader slot" end
  if slot == UI.Data.helperSlot() then return "the Helper slot" end
  return "slot " .. fmtInt(slot)
end

---------------------------------------------------------------------------------------------------
-- Detail panel
---------------------------------------------------------------------------------------------------

local function createDetail(f)
  local d = W.Panel(f, "leather")
  d:SetSize(INNER, DETAIL_H)

  local PADX = G + 2
  local FULL = INNER - PADX * 2      -- 364

  d.portrait = W.Portrait(d, 80, 60)
  d.portrait:SetPoint("TOPLEFT", PADX, -G - 2)

  -- Latent awakenings (#34): the creature's latent slots under the portrait, one small square each (a killer is
  -- two wide), under a "Latents 0/6" label (#110: the squares alone said nothing). A click opens the latent panel
  -- (Screens/TeamLatents.lua).
  local LCELL, LGAP, LLABEL = 11, 1, 11
  d.latent = CreateFrame("Button", nil, d)
  d.latent:SetSize(80, LLABEL + LCELL)
  d.latent:SetPoint("TOPLEFT", PADX, -G - 2 - 60 - 1)
  d.latent.label = W.Text(d.latent, "small", nil, "text")
  d.latent.label:SetPoint("TOPLEFT", 0, 0)
  d.latent.label:SetJustifyH("LEFT")
  d.latent.cells = {}
  for i = 1, 6 do
    local c = d.latent:CreateTexture(nil, "BORDER")
    c:SetSize(LCELL, LCELL)
    c:SetColorTexture(0, 0, 0, 0.6)
    local icon = d.latent:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.1, 0.9, 0.3, 0.7)
    d.latent.cells[i] = { bg = c, icon = icon }
  end
  local hl = d.latent:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.12)
  -- Paints the strip from UI.Data.latents(uid): empty squares for free slots, the token's icon for a filled one.
  function d.latent:SetSlots(v)
    local cell, k = 1, 1
    for _, c in ipairs(self.cells) do c.bg:Hide(); c.icon:Hide() end
    self.label:SetText("")
    if not v then return end
    self.label:SetText(Theme.Paint("gold", "Latents ") .. fmtInt(v.used) .. "/" .. fmtInt(v.slots))
    local function place(c, size, at)
      local w = LCELL * size + LGAP * (size - 1)
      c.bg:ClearAllPoints(); c.bg:SetPoint("TOPLEFT", (at - 1) * (LCELL + LGAP), -LLABEL); c.bg:SetSize(w, LCELL); c.bg:Show()
      return w
    end
    for _, it in ipairs(v.filled) do
      local c = self.cells[k]
      if not c or cell + it.size - 1 > v.slots then break end
      local w = place(c, it.size, cell)
      c.icon:ClearAllPoints(); c.icon:SetPoint("TOPLEFT", c.bg, "TOPLEFT", 1, -1); c.icon:SetSize(w - 2, LCELL - 2)
      c.icon:SetTexture(it.icon); c.icon:Show()
      cell, k = cell + it.size, k + 1
    end
    for at = cell, v.slots do
      local c = self.cells[k]
      if not c then break end
      place(c, 1, at)
      c.bg:SetColorTexture(0.18, 0.14, 0.1, 0.9)
      k = k + 1
    end
    for i = 1, k - 1 do
      local c = self.cells[i]
      if c.icon:IsShown() then c.bg:SetColorTexture(0, 0, 0, 0.6) end
    end
  end

  local X = 100
  local TW = INNER - X - PADX

  d.name = W.Text(d, "header", nil, "text")
  d.name:SetPoint("TOPLEFT", X, -G - 2)
  d.name:SetJustifyH("LEFT")

  d.stars = {}
  for i = 1, 4 do
    local star = d:CreateTexture(nil, "OVERLAY")
    star:SetTexture(Theme.Tex("star"))
    star:SetBlendMode("ADD")
    star:SetSize(16, 16)
    star:SetPoint("LEFT", d.name, "RIGHT", 2 + (i - 1) * 12, 0)
    Theme.SetColor(star, "goldBright")
    d.stars[i] = star
  end

  d.kind = W.Text(d, "small", nil, "text")
  d.kind:SetPoint("TOPLEFT", X, -30)
  d.kind:SetJustifyH("LEFT")

  -- Awakenings (#5): the creature's passive skills at the right end of the attribute row, one icon each
  -- (copies in the corner), each with its own tooltip.
  d.awaken = W.AwakeningChips(d, { size = 16, gap = 2, cols = 5, rows = 1, align = "RIGHT" })
  d.awaken:SetPoint("TOPRIGHT", -PADX, -27)

  d.level = W.Text(d, "normalSmall", nil, "gold")
  d.level:SetPoint("TOPLEFT", X, -48)
  d.level:SetJustifyH("LEFT")

  d.xp = W.ProgressBar(d, 172, 14, "xp")
  d.xp:SetPoint("TOPRIGHT", -PADX, -46)
  W.Tooltip.Attach(d.xp, "Experience", "Every team member earns XP at the end of a run. Training buys a level with gold.")

  d.stats = W.Text(d, "highlight", nil, "text")
  d.stats:SetPoint("TOPLEFT", X, -65)
  d.stats:SetJustifyH("LEFT")
  -- The stat line's breakdown (#53): level and plus points, awakenings, latents, the total every screen shows.
  d.statsHit = CreateFrame("Frame", nil, d)
  d.statsHit:SetPoint("TOPLEFT", d.stats, "TOPLEFT", 0, 2)
  d.statsHit:SetPoint("BOTTOMRIGHT", d.stats, "BOTTOMRIGHT", 0, -2)

  d.flavor = W.TextBlock(d, "small", TW, LINE * 2, "dim")
  d.flavor:SetPoint("TOPLEFT", X, -82)

  -- Active skill, with the skill level on the right of its title line.
  d.activeName = W.Text(d, "normalSmall", nil, "gold")
  d.activeName:SetPoint("TOPLEFT", PADX, -112)
  d.activeName:SetJustifyH("LEFT")
  d.skillHit = CreateFrame("Frame", nil, d)
  d.skillHit:SetSize(176, LINE)
  d.skillHit:SetPoint("TOPRIGHT", -PADX, -112)
  d.skill = W.Text(d.skillHit, "small", nil, "skill")
  d.skill:SetPoint("RIGHT", 0, 0)
  d.skill:SetJustifyH("RIGHT")
  d.activeText = W.TextBlock(d, "small", FULL, LINE * 2, "text")
  d.activeText:SetPoint("TOPLEFT", PADX, -126)

  -- Leader skill, with whether it is in effect on the right of its title line.
  d.leaderName = W.Text(d, "normalSmall", nil, "gold")
  d.leaderName:SetPoint("TOPLEFT", PADX, -156)
  d.leaderName:SetJustifyH("LEFT")
  d.leaderNote = W.Text(d, "small", nil, "dim")
  d.leaderNote:SetPoint("TOPRIGHT", -PADX, -156)
  d.leaderNote:SetJustifyH("RIGHT")
  d.leaderText = W.TextBlock(d, "small", FULL, LINE * 2, "text")
  d.leaderText:SetPoint("TOPLEFT", PADX, -170)

  -- What Train and Evolve cost and give, in words (the buttons below repeat the cost).
  d.trainLine = W.Text(d, "small", nil, "text")
  d.trainLine:SetPoint("TOPLEFT", PADX, -200)
  d.trainLine:SetJustifyH("LEFT")
  d.trainLine:SetWidth(FULL)
  d.trainLine.fullWidth = FULL
  if d.trainLine.SetWordWrap then d.trainLine:SetWordWrap(false) end
  -- Wave 8 (#80's Game.trainLevels): bulk Training on the Train line's row, right-aligned. One commit each; the quote
  -- (Game.trainQuote) is in the tooltip. They show only while the creature can still train.
  local function bulk(text, width, n)
    local b = W.Button(d, { text = text, width = width, height = BULK_H, font = "small",
      onClick = function() f:TrainBulk(n) end,
      onBlocked = function(_, reason) if reason then f.message:Say(reason) end end })
    b.count = n
    return b
  end
  d.trainMax = bulk("Train to max", BULK_MAX_W, nil)
  d.trainMax:SetPoint("LEFT", d.trainLine, "LEFT", FULL - BULK_MAX_W, 0)
  d.trainFive = bulk("Train x5", BULK_FIVE_W, 5)
  d.trainFive:SetPoint("RIGHT", d.trainMax, "LEFT", -BULK_GAP, 0)
  d.evolveLine = W.Text(d, "small", nil, "text")
  d.evolveLine:SetPoint("TOPLEFT", PADX, -214)
  d.evolveLine:SetJustifyH("LEFT")
  d.evolveLine:SetWidth(FULL)
  if d.evolveLine.SetWordWrap then d.evolveLine:SetWordWrap(false) end

  d.empty = W.TextBlock(d, "highlight", INNER - G * 6, 60, "dim")
  d.empty:SetPoint("CENTER", 0, 10)
  d.empty:SetJustifyH("CENTER")
  d.empty:SetText("Pick a creature from your team or your collection to see what it can do.")

  -- Action row. Only the actions that apply show (#110): no "Set as leader" on the leader, no Evolve without a further
  -- form. The shown ones close up from the left (LayoutActions).
  local bw, gap = 88, 5
  local function action(opts)
    opts.width, opts.height, opts.font = bw, 26, "small"
    -- A click on a disabled action says why in the message line, not only in the tooltip.
    opts.onBlocked = function(_, reason)
      if reason then f.message:Say(reason) end
    end
    return W.Button(d, opts)
  end
  d.setLeader = action({ text = "Set as leader", onClick = function() f:SetLeader() end })
  d.addRemove = action({ text = "Add to team", onClick = function() f:AddOrRemove() end })
  -- At the level cap with a limit break left, Train becomes "Limit break" and opens Upgrades (#110).
  d.train = action({ text = "Train", icon = Theme.Icon("gold"), onClick = function()
    if d.train.opensUpgrades then f:OpenUpgrades() else f:Train() end
  end })
  d.evolve = action({ text = "Evolve", style = "primary", onClick = function() f:Evolve() end })
  d.actions = { d.setLeader, d.addRemove, d.train, d.evolve }
  function d:LayoutActions()
    local x = PADX - 1
    for _, b in ipairs(self.actions) do
      if b:IsShown() then
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", x, G)
        x = x + bw + gap
      end
    end
  end

  d.parts = { d.portrait, d.latent, d.name, d.kind, d.awaken, d.level, d.xp, d.stats, d.flavor, d.activeName, d.skillHit, d.activeText,
              d.leaderName, d.leaderNote, d.leaderText, d.trainLine, d.evolveLine,
              d.setLeader, d.addRemove, d.train, d.evolve, d.trainFive, d.trainMax }

  return d
end

local function evolveTooltip(evo)
  local lines = { "Becomes " .. evo.toName .. ", with a stronger leader skill. Level and skill level carry over.", " ",
                  { "Needs:", "gold" } }
  for _, line in ipairs(evo.lines) do
    lines[#lines + 1] = { (line[2] and "  Ready: " or "  Missing: ") .. line[1], line[2] and "good" or "bad" }
  end
  return lines
end

-- The skill blocks flow: a one-line active or leader skill gives its second line to the space above the
-- action buttons instead of leaving a gap mid-panel. Two lines each still end 4 px above the buttons.
local FLOW_TOP, FLOW_GAP = -110, 3
local function flowDetail(d)
  local PADX = G + 2
  local y = FLOW_TOP
  local function place(fs, h)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", PADX, y)
    if h then fs:SetHeight(h) end
    y = y - (h or LINE)
  end
  d.activeName:ClearAllPoints()
  d.activeName:SetPoint("TOPLEFT", PADX, y)
  d.skillHit:ClearAllPoints()
  d.skillHit:SetPoint("TOPRIGHT", -PADX, y)
  y = y - 14
  place(d.activeText, math.max(LINE, W.TextHeight(d.activeText, 2)))
  y = y - FLOW_GAP
  d.leaderName:ClearAllPoints()
  d.leaderName:SetPoint("TOPLEFT", PADX, y)
  d.leaderNote:ClearAllPoints()
  d.leaderNote:SetPoint("TOPRIGHT", -PADX, y)
  y = y - 14
  place(d.leaderText, math.max(LINE, W.TextHeight(d.leaderText, 2)))
  y = y - FLOW_GAP
  place(d.trainLine)
  y = y - 1
  place(d.evolveLine)
end

-- Wave 8: a bulk Train button from its quote (UI.Data.trainBulk): the levels and gold in its tooltip, off with the
-- reason when not even one level is paid for. "Train x5" asks for 5, "Train to max" for every level to the cap.
local function setBulk(b, q, entry, cap)
  if not q then return end
  local title = b.count and ("Train x" .. fmtInt(b.count)) or "Train to max"
  local tip = {}
  if (q.levels or 0) >= 1 then
    local span = "Lv " .. fmtInt(q.from) .. " -> " .. fmtInt(q.to) .. " for " .. fmt(q.cost) .. " gold."
    local want = b.count and math.min(b.count, q.max or b.count) or q.max
    if q.levels < (want or q.levels) then
      tip[1] = "Your gold covers " .. fmtInt(q.levels) .. " of " .. fmtInt(want) .. (want == 1 and " level" or " levels") ..
        (b.count and "" or (" to the cap of " .. fmtInt(cap))) .. ": " .. span
    elseif b.count and (q.max or b.count) < b.count then
      tip[1] = "Only " .. fmtInt(q.levels) .. (q.levels == 1 and " level is" or " levels are") .. " left to the cap of " ..
        fmtInt(cap) .. ": " .. span
    else
      tip[1] = "Gain " .. fmtInt(q.levels) .. (q.levels == 1 and " level" or " levels") .. " right away: " .. span
    end
    if q.catchUp then tip[#tip + 1] = { "Some levels are at the catch-up price.", "good" } end
    tip[#tip + 1] = { "Each level costs the same as a single Train.", "dim" }
  else
    tip[1] = b.count and "Gain up to 5 levels at once for gold." or ("Train to the cap of " .. fmtInt(cap) .. " at once.")
  end
  tip[#tip + 1] = { "You have " .. fmt(UI.Data.gold()) .. " gold.", "dim" }
  b:SetTip(title, tip)
  b:SetOn(q.can, q.reason)
end

local function updateDetail(f, animateXp)
  local D = UI.Data
  local d = f.detail
  local entry = D.entry(f.selected)
  local def = entry and D.def(entry.key)
  local has = def ~= nil
  for _, part in ipairs(d.parts) do part:SetShown(has) end
  d.empty:SetShown(not has)
  if not has then
    for i = 1, 4 do d.stars[i]:Hide() end
    return
  end

  local level = entry.level or 1
  local maxLevel = D.entryCap(entry)
  local s = D.stats(entry.key, level, entry)

  d.portrait:SetCreature(entry.key)
  d.latent:SetShown(D.latents ~= nil and (D.featureOpen == nil or D.featureOpen("latents")))   -- #53: once a token exists
  d.latent:SetSlots(D.latents and D.latents(entry.uid) or nil)
  W.Tooltip.Attach(d.latent, function() return D.latentTip(f.selected) end)
  d.name:SetText(def.name or entry.key)
  Theme.SetColor(d.name, Theme.rarity[def.rarity or 1] or "text")
  for i = 1, 4 do d.stars[i]:SetShown(i <= (def.rarity or 1)) end
  d.kind:SetText(D.attrText(def) .. "   " .. D.familyText(def))
  -- #54: the entry's own unlock count; locked ones are greyed with a padlock.
  d.awaken:SetList(D.creatureAwakenings and D.creatureAwakenings(entry) or {})
  d.level:SetText("Level " .. fmtInt(level) .. " / " .. fmtInt(maxLevel))

  local xp, need = D.xp(entry)
  if need and need > 0 then
    d.xp:SetValue(xp / need, animateXp)
    d.xp:SetText(fmt(xp) .. " / " .. fmt(need) .. " XP")
  else
    d.xp:SetValue(1, animateXp)
    d.xp:SetText("Max level")
  end

  d.stats:SetText(Theme.Paint("hp", "HP ") .. fmt(s.hp) .. "    " .. Theme.Paint("atk", "ATK ") .. fmt(s.atk) ..
    "    " .. Theme.Paint("rcv", "RCV ") .. fmt(s.rcv))
  if D.statsTip then W.Tooltip.Attach(d.statsHit, function() return D.statsTip(entry.key, level, entry) end) end
  local equipped = D.teamActive(entry)
  d.flavor:SetText(equipped and equipped.line or (def.flavor or ""))

  -- Active skill and skill level.
  local active = equipped and equipped.active or D.active(def.active, entry.skill)
  local skill = D.skill(entry)
  if equipped then skill = equipped.skill end
  if active then
    d.activeName:SetText("Active: " .. active.name .. "    Cooldown " .. fmtInt(active.cd or 0))
    d.activeText:SetText(active.text)
  else
    d.activeName:SetText("No active skill")
    d.activeText:SetText("")
  end
  if active and skill then
    local text
    if skill.level <= 0 then
      text = "Skill Lv 0 of " .. fmtInt(skill.cap)
    else
      text = skill.text .. (skill.maxed and " (max)" or (" (of " .. fmtInt(skill.cap) .. ")"))
    end
    d.skill:SetText((equipped and "Assist: " or "") .. text)
    Theme.SetColor(d.skill, skill.level > 0 and "skill" or "dim")
    local tip = { equipped and "A duplicate of the assisting creature raises this active skill level." or "A duplicate of this creature raises its skill level: the active recharges one turn sooner." }
    -- #54: while an awakening is locked, a duplicate unlocks the next one as well.
    if not equipped and ns.Awoken and not ns.Awoken.full(entry) then
      tip[#tip + 1] = { "It also unlocks the next locked awakening.", "good" }
    end
    if skill.maxed then
      tip[#tip + 1] = { "This one is at its highest skill level (Lv " .. fmtInt(skill.cap) ..
        "). Further duplicates become gold.", "good" }
    else
      tip[#tip + 1] = { "Highest skill level for this creature: Lv " .. fmtInt(skill.cap) ..
        ". After that, duplicates become gold.", "dim" }
    end
    W.Tooltip.Attach(d.skillHit, "Skill level", tip)
  else
    d.skill:SetText("")
    W.Tooltip.Attach(d.skillHit, nil, nil)
  end

  -- Leader skill and whether it is in effect.
  local slot = D.teamSlotOf(entry.uid)
  local leader = D.leader(def.leader)
  d.leaderName:SetText(leader and ("Leader skill: " .. leader.name) or "No leader skill")
  d.leaderText:SetText(leader and leader.text or "")
  if not leader then
    d.leaderNote:SetText("")
  elseif slot == 1 then
    d.leaderNote:SetText("In effect (Leader)")
    Theme.SetColor(d.leaderNote, "good")
  else
    -- Your own creatures lead from slot 1 only; the helper's skill comes from a borrowed creature (#62).
    d.leaderNote:SetText("Leader slot only")
    Theme.SetColor(d.leaderNote, "dim")
  end

  -- Team actions.
  local inRun = D.run() ~= nil
  local runReason = D.reason("inRun")

  -- The leader has no use for "Set as leader" (#110).
  d.setLeader:SetShown(slot ~= 1)
  d.setLeader:SetTip("Set as leader", {
    "The leader's skill sets how the team plays, and the leader attacks first.",
    { "The current leader swaps places with this creature, or leaves the team if there is no free slot.", "dim" } })
  if inRun then
    d.setLeader:SetOn(false, runReason)
  elseif slot == 1 then
    d.setLeader:SetOn(false, "Already your leader.")
  else
    d.setLeader:SetOn(true)
  end

  if slot then
    d.addRemove:SetLabel("Remove")
    d.addRemove:SetTip("Remove from team", "Takes this creature off the team. It stays in your collection.")
    if inRun then
      d.addRemove:SetOn(false, runReason)
    elseif slot == 1 then
      d.addRemove:SetOn(false, D.reason("leaderRequired"))
    else
      d.addRemove:SetOn(true)
    end
  else
    d.addRemove:SetLabel("Add to team")
    d.addRemove:SetTip("Add to team", {
      "Puts this creature in the first empty team slot.",
      { "To choose the slot yourself, click the slot first and then the creature.", "dim" } })
    if inRun then
      d.addRemove:SetOn(false, runReason)
    elseif not f:FirstEmptySlot() then
      -- The label says why it is off, like Train and Evolve do on their lines.
      d.addRemove:SetLabel("Team full")
      d.addRemove:SetOn(false, "The team is full. Click a team slot, then this creature, to swap it in.")
    else
      d.addRemove:SetOn(true)
    end
  end

  -- Training: the cost and what it buys.
  local train = D.train(entry.uid)
  d.train.opensUpgrades = nil
  d.train:SetStyle("default")
  if train and train.cost then
    local gain = train.gain or { hp = 0, atk = 0, rcv = 0 }
    local gains = "HP +" .. fmt(gain.hp) .. "  ATK +" .. fmt(gain.atk) .. "  RCV +" .. fmt(gain.rcv)
    local result = "Lv " .. fmtInt(train.level) .. " -> " .. fmtInt(train.toLevel) .. ":  " .. gains
    d.train:SetLabel("Train " .. fmt(train.cost))
    local tip = { "Gain one level right away for " .. fmt(train.cost) .. " gold.", result }
    if train.catchUp then
      -- The core's catch-up discount: a creature well below the collection's highest level trains cheaply.
      tip[#tip + 1] = { "Catch-up price: this creature is well below your highest level (normally " ..
        fmt(train.full) .. " gold).", "good" }
    end
    tip[#tip + 1] = { "XP already earned toward the next level is kept.", "dim" }
    tip[#tip + 1] = { "You have " .. fmt(D.gold()) .. " gold.", "dim" }
    d.train:SetTip("Train", tip)
    d.train:SetOn(train.can, train.reason)
    -- Wave 8: the bulk buttons, then the line in the width they leave. #110: they show only once gold covers 5 levels
    -- (or every level left to the cap, when fewer remain): until then they are one decision split three ways.
    local five, max = D.trainBulk and D.trainBulk(entry.uid, 5), D.trainBulk and D.trainBulk(entry.uid, nil)
    local bulkOn = five ~= nil and max ~= nil and five.can and (five.levels or 0) >= math.min(5, five.max or 5)
    setBulk(d.trainFive, five, entry, maxLevel)
    setBulk(d.trainMax, max, entry, maxLevel)
    d.trainFive:SetShown(bulkOn)
    d.trainMax:SetShown(bulkOn)
    local width = bulkOn and (d.trainLine.fullWidth - BULK_W) or d.trainLine.fullWidth
    d.trainLine:SetWidth(width)
    -- One line, no wrap: the longest form that fits. The catch-up note always stays; the levels are in the tooltip.
    local head = Theme.Paint("gold", "Train: ") .. Theme.Paint(train.can and "text" or "bad", fmt(train.cost) .. " gold")
    local forms = train.catchUp and { head .. Theme.Paint("good", " (catch-up price)") .. "  for  " .. gains,
        head .. Theme.Paint("good", " (catch-up price)") }
      or { head .. "  for  " .. result, head .. "  for  " .. gains, head .. " a level" }
    -- The text's own width, not the box's: a narrowed FontString may report its clipped width (GetStringWidth).
    -- #110: with no gold at all, the price in red only says "no"; the line says where gold comes from instead.
    if D.gold() <= 0 and not D.run() then forms = { Theme.Paint("text", "Win a run to earn gold for training.") } end
    local fs = d.trainLine
    for i, text in ipairs(forms) do
      fs:SetText(text)
      local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0
      if i == #forms or w <= width then break end
    end
  else
    d.trainFive:Hide()
    d.trainMax:Hide()
    d.trainLine:SetWidth(d.trainLine.fullWidth)
    d.train:SetLabel("Train")
    -- #80 (shared file, #83's block): at the cap, the Train line names what gold buys next (Game.capSinks: the limit
    -- break and what it needs, then plus points), so the sink is in view when Train closes.
    local cap = D.trainCap and D.trainCap(entry.uid)
    -- #110: with a limit break left, the button is the limit break: it opens Upgrades, or says why it can't yet.
    local up = D.upgrades and D.upgrades(entry.uid)
    local limit = up and up.limit
    if limit and not limit.maxed and train and train.cost == nil then
      d.train.opensUpgrades = true
      d.train:SetLabel("Limit break")
      d.train:SetTip("Limit break", cap and cap.tip or "Raises the cap in Upgrades.")
      d.train:SetOn(limit.can, limit.reason)
      d.train:SetStyle(limit.can and "primary" or "default")
    else
      d.train:SetTip("Train", cap and cap.tip or "Gain one level right away for gold.")
      d.train:SetOn(false, cap and cap.reason or (train and train.reason) or D.reason("noCore"))
    end
    d.trainLine:SetText(Theme.Paint("gold", "Train: ") .. Theme.Paint("dim", cap and cap.line or "already at maximum level."))
  end

  -- Evolution: the core's requirement line.
  local evo = D.evolve(entry.uid)
  if evo then
    d.evolve:SetTip("Evolve into " .. evo.toName, evolveTooltip(evo))
    d.evolve:SetOn(evo.can, evo.reason)
    d.evolve:SetStyle(evo.can and "primary" or "default")
    local needs = (evo.needs or "") .. (evo.needsGold and (" + " .. evo.needsGold) or "")
    -- The core's line starts "Needs: "; the label takes that word over so the line has one colon.
    local rest, cut = needs:gsub("^Needs: ", "")
    -- Wave 10: once a late step is ready its limit breaks are done; the line drops that note to keep room for "(ready)".
    if evo.can then rest = rest:gsub(" %(limit breaks first%)", "") end
    d.evolveLine:SetText(Theme.Paint("gold", cut > 0 and "Evolve needs: " or "Evolve: ") ..
      Theme.Paint(evo.can and "good" or "text", rest) ..
      (evo.can and Theme.Paint("good", "  (ready)") or ""))
  else
    -- #110: no further form, no Evolve button (it only ever said so when pressed).
    d.evolve:Hide()
    d.evolveLine:SetText("")
  end
  d:LayoutActions()
  flowDetail(d)
end

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()

  f.header = W.Header(f, "Team", INNER)
  f.header:SetPoint("TOPLEFT", G, -G + 2)

  f.gold = W.Gold(f, "highlight")
  f.gold:SetPoint("TOPRIGHT", -G, -G + 4)
  W.Tooltip.Attach(f.gold, function()
    local body = { "Pays for Training, evolutions and upgrades." }
    local materials = UI.Data.materialsLine and UI.Data.materialsLine() or nil
    if materials then body[#body + 1] = { materials, "gold" } end
    return "Gold", body
  end)

  f.totals = W.Text(f, "highlight", nil, "text")
  f.totals:SetPoint("TOP", 0, -G + 1)

  -- The team's awakenings (#5), right of the totals: a count in words ("9 awakenings") whose tooltip lists every
  -- total (#53: tiny chips and "+N" said nothing at a glance).
  f.awaken = CreateFrame("Frame", nil, f)
  f.awaken:SetSize(10, 16)
  f.awaken:SetPoint("LEFT", f.totals, "RIGHT", 8, 0)
  f.awaken.text = W.Text(f.awaken, "highlight", nil, "gold")
  f.awaken.text:SetPoint("LEFT", 0, 0)
  f.awaken.text:SetJustifyH("LEFT")
  W.Tooltip.Attach(f.awaken, function()
    if not UI.Data.teamAwakeningsTip then return nil end
    return UI.Data.teamAwakeningsTip(f.awaken.list)
  end)

  -- Totals and the awakening count share the header row with the title and the gold: centred together, never
  -- over either. parts = { "HP n", "RCV n", "Move n s" } or nil. When the row is tight the parts close up first,
  -- then the count shortens ("9 awak." never: it becomes "9" with the same tooltip).
  function f:LayoutTotals(parts)
    local D = UI.Data
    local list = (parts and D.teamAwakenings) and D.teamAwakenings() or {}
    local n = 0
    for _, a in ipairs(list) do n = n + (a.n or 1) end
    self.awaken.list = list
    local left = G + (self.header:GetStringWidth() or 0) + 12
    local right = 400 - G - (self.gold.text:GetStringWidth() or 0) - 20 - 10
    local labels = n > 0 and { fmtInt(n) .. (n == 1 and " awakening" or " awakenings"), fmtInt(n) .. " awak.", fmtInt(n) } or { "" }
    local tw, aw = 0, 0
    for _, sep in ipairs({ "    ", "  " }) do
      self.totals:SetText(parts and table.concat(parts, sep) or "")
      tw = self.totals:GetStringWidth() or 0
      for _, label in ipairs(labels) do
        self.awaken.text:SetText(label)
        aw = label ~= "" and (self.awaken.text:GetStringWidth() or 0) or 0
        if tw + (aw > 0 and (8 + aw) or 0) <= right - left then break end
      end
      if tw + (aw > 0 and (8 + aw) or 0) <= right - left then break end
    end
    self.awaken:SetWidth(math.max(1, aw))
    self.awaken:SetShown(aw > 0)
    local w = tw + (aw > 0 and (8 + aw) or 0)
    local x = math.max(left, math.min(math.floor((400 - w) / 2), math.floor(right - w)))
    self.totals:ClearAllPoints()
    self.totals:SetPoint("TOPLEFT", self, "TOPLEFT", x, -G + 1)
  end

  -- Saved-team tabs above the slots. The hint goes once there is a second team, and
  -- Clear comes then (with one team there is nothing to clear).
  f.tabs = W.TeamTabs(f, {
    tabW = TAB_W, compactTabW = 25, tabH = TAB_H, gap = TAB_GAP, icons = true, empties = true,
    onPick = function(team) f:PickTeam(team) end,
  })
  f.tabs:SetPoint("TOPLEFT", G, TABS_Y)
  f.tabsHint = W.Text(f, "small", "+ New saves a copy of this team", "dim")
  f.tabsHint:SetPoint("TOP", 0, GRID_Y - GRID_H - 6)
  f.clearTeam = W.Button(f, {
    text = "Clear", width = 52, height = TAB_H + 2, font = "small", style = "quiet",
    onClick = function() f:ClearTeam() end,
    onBlocked = function(_, reason)
      if reason then f.message:Say(reason) end
    end,
  })
  f.clearTeam:SetPoint("TOPRIGHT", -G - 116, TABS_Y + 1)

  -- Team slots: the five own ones, then slot 6, the helper borrowed for the next run (#62), after a wider gap. A click
  -- on the helper's card opens the helper list on the Dungeons screen.
  f.slots = {}
  local helperSlot = UI.Data.helperSlot()
  local total = SLOT * helperSlot + SLOT_GAP * (helperSlot - 2) + HELPER_GAP
  local x0 = math.floor((400 - total) / 2)
  for slot = 1, helperSlot do
    local card = W.CreatureCard(f, SLOT, {
      label = true,
      onClick = function()
        if slot == helperSlot then UI.Show("home", "helpers") else f:ClickSlot(slot) end
      end,
    })
    local x = x0 + (slot - 1) * (SLOT + SLOT_GAP)
    if slot == helperSlot then x = x + HELPER_GAP - SLOT_GAP end
    card:SetPoint("TOPLEFT", x, SLOTS_Y)
    -- The caption may use most of the gap to the next slot ("Pick below", a long family name).
    card.caption:SetWidth(SLOT + SLOT_GAP - 4)
    f.slots[slot] = card
  end

  f.tactics = ns.TeamTactics.attach(f)

  -- Leader and helper skills of the team as it stands.
  f.leaderLine = W.TextBlock(f, "small", INNER, nil, "text")
  f.leaderLine:SetPoint("TOPLEFT", G, SKILLS_Y)
  f.helperLine = W.TextBlock(f, "small", INNER, nil, "text")
  f.helperLine:SetPoint("TOPLEFT", f.leaderLine, "BOTTOMLEFT", 0, -1)

  -- One hint at a time takes the helper line's place until it is dismissed: the helper hint (or slot 5 filled
  -- here), then each system's first-time hint as it opens (UI/Data/Features.lua, #53).
  f.helperHint = W.Callout(f, {
    width = INNER, height = CALLOUT_H, text = UI.Data.HELPER_HINT,
    tooltip = "Got it", tooltipBody = "Hides this hint for good. You fill slot 6 from the helper list on the Dungeons screen.",
    onDismiss = function()
      local due = f.hintDue
      if due and due.name ~= "helper" and UI.Data.featureHintDone then UI.Data.featureHintDone(due.name)
      else UI.Data.helperHintDone() end
      f:Refresh()
    end,
  })
  f.helperHint:SetPoint("TOPLEFT", f.leaderLine, "BOTTOMLEFT", 0, -3)
  f.helperHint:Hide()

  f.detail = createDetail(f)
  f.detail:SetPoint("TOPLEFT", G, DETAIL_Y)

  function f:OpenUpgrades()
    if not self.upgradePanel then self.upgradePanel = ns.UpgradesUI.create(self) end
    self.armed = nil
    self.upgradePanel:Open(self.selected)
  end
  -- Under the latent strip and its label (16 px high, like the bulk Train buttons, to leave the label room).
  f.upgrades = W.Button(f.detail, {text="Upgrades", width=76, height=16, font="small",
    onClick=function() f:OpenUpgrades() end})
  f.upgrades:SetPoint("TOPLEFT", 12, -94)
  f.detail.latent:SetScript("OnClick", function()
    if not ns.LatentsUI then return end
    if not f.latentPanel then f.latentPanel = ns.LatentsUI.create(f) end
    f.latentPanel:Open(f.selected)
  end)

  f.message = W.Message(f, INNER)
  f.message:SetPoint("TOPLEFT", G, MESSAGE_Y)

  -- The collection's how-to line shares the message line: a message covers it while it shows.
  f.collectionHint = W.Text(f, "small", nil, "dim")
  f.collectionHint:SetPoint("CENTER", f.message, "CENTER", 0, 0)
  f.collectionHint:SetWidth(INNER)
  f.message.onChange = function(saying) f.collectionHint:SetShown(not saying) end

  f.collectionTitle = W.Text(f, "normal", "Collection", "gold")
  f.collectionTitle:SetPoint("TOPLEFT", G, TITLE_Y)
  -- Colour filters and the sort order (like a monster box's): settings, so the grid opens as it was left.
  f.collectionBar = W.CollectionBar(f, function()
    f:Refresh()
    f.grid:ScrollTo(0)
  end)
  f.collectionBar:SetPoint("TOPRIGHT", -G, TITLE_Y + 2)

  -- #74: release uses a separate list so picking a creature cannot change a team slot.
  f.releasePanel = ns.Screens.teamRelease(f)
  f.releaseButton = W.Button(f, { text = "Release", width = 65, height = 20, font = "small", style = "quiet",
    tooltip = "Release creatures", tooltipBody = "Trade spare copies for gold and Commendations.",
    onClick = function() f.releasePanel:Open(f.selected) end })

  local gridW = CELL * GRID_COLS + CELL_GAP_X * (GRID_COLS - 1)
  local gridX = math.floor((400 - gridW) / 2)
  f.grid = W.ScrollList(f, {
    width = 400 - gridX, height = GRID_H, rowHeight = CELL, gap = CELL_GAP_Y,
    columns = GRID_COLS, colWidth = CELL, colGap = CELL_GAP_X,
    create = function(gridParent)
      return W.CreatureCard(gridParent, CELL, {
        onClick = function(self)
          if self.info then f:ClickCreature(self.info.uid) end
        end,
      })
    end,
    update = function(card, entry)
      local D = UI.Data
      card:SetCreature(entry)
      card:SetSelected(entry.uid == f.selected)
      local slot = D.teamSlotOf(entry.uid)
      card:SetBadge(slot and (slot == 1 and "L" or fmtInt(slot)) or (D.assistSlotOf(entry.uid) and "A" or nil))
      if D.assistSlotOf(entry.uid) then
        card.extraTip = "Assisting slot " .. fmtInt(D.assistSlotOf(entry.uid)) .. " on this team. Remove the assist before adding it to the team."
      elseif f.armed then
        card.extraTip = "Click to put it in " .. slotName(f.armed) .. "."
      elseif slot == 1 then
        card.extraTip = "Your leader."
      elseif slot then
        card.extraTip = "On your team, slot " .. fmtInt(slot) .. "."
      else
        card.extraTip = nil
      end
      if not f.armed then
        local evo = D.evolve(entry.uid)
        if evo and evo.can then
          card.extraTip = (card.extraTip and (card.extraTip .. " ") or "") .. "Ready to evolve into " .. evo.toName .. "."
        end
      end
    end,
  })
  f.grid:SetPoint("TOPLEFT", gridX, GRID_Y)
  -- #74: keep the action below the grid so the filtered collection count has room.
  f.releaseButton:SetPoint("TOPRIGHT", f.grid, "BOTTOMRIGHT", -G, -6)

  function f:FirstEmptySlot()
    local team = UI.Data.team()
    for slot = 1, UI.Data.teamSize() do
      if team[slot] == nil then return slot end
    end
    return nil
  end

  function f:Select(uid)
    self.selected = uid
    self:Refresh()
  end

  -- After the active team changed (a switch, a new team, a cleared one): nothing stays armed and the panel
  -- shows the new team's leader.
  function f:TeamChanged()
    local team, index = UI.Data.team()
    self.armed = nil
    self.selected, self.teamIndex = team[1], index
    self:Refresh()
  end

  -- A click on a team tab: a saved team becomes the team; a free place gets a copy of the current team.
  function f:PickTeam(team)
    local D = UI.Data
    if team.active then return end
    local ok, extra
    if team.empty then
      ok, extra = D.newTeam(team.index)
      if ok then self.message:Say(team.name .. " starts as a copy of " .. extra .. ". Change it as you like.", "good") end
    else
      ok, extra = D.switchTeam(team.index)
      if ok then self.message:Say(team.name .. " is your team now.", "good") end
    end
    if not ok then
      -- Refused (a run in progress): the team and what the panel shows stay as they are.
      self.message:Say(extra)
      W.Sound("error")
      self:Refresh()
      return
    end
    W.Sound("tab")
    self:TeamChanged()
  end

  function f:ClearTeam()
    local D = UI.Data
    local _, index = D.team()
    local name = D.teamName(index)
    W.Confirm({
      title = "Clear " .. name .. "?",
      text = "Its place becomes free for a new team. The creatures stay in your collection.",
      acceptText = "Clear", cancelText = "Keep it", danger = true,
      onAccept = function()
        local ok, why = D.clearTeam(index)
        if ok then
          self.message:Say(name .. " cleared. " .. D.teamName(select(2, D.team())) .. " is your team now.", "good")
        else
          self.message:Say(why)
          W.Sound("error")
        end
        self:TeamChanged()
      end,
    })
  end

  -- Runs a Game call that returns ok, reason and reports the outcome inline.
  function f:Act(okText, name, ...)
    local D = UI.Data
    local ok, extra = D.game(name, ...)
    if ok then
      if okText then self.message:Say(okText, "good") end
    else
      self.message:Say(D.reason(extra))
      W.Sound("error")
    end
    return ok
  end

  -- A click on a team slot arms it (the next collection click fills it) and shows its creature.
  -- A second click on the armed slot disarms it.
  function f:ClickSlot(slot)
    local D = UI.Data
    local team = D.team()
    local entry = D.entry(team[slot])
    if entry then self.selected = entry.uid end
    if D.run() then
      self.armed = nil
      self.message:Say(D.reason("inRun"))
    elseif self.armed == slot then
      self.armed = nil
      self.message:Clear()
    else
      self.armed = slot
      self.message:Clear()
    end
    self:Refresh()
  end

  -- A click on a collection creature: into the armed slot when there is one, otherwise just a look.
  function f:ClickCreature(uid)
    local D = UI.Data
    local slot = self.armed
    self.selected = uid
    if not slot or D.run() then
      self.armed = nil
      self:Refresh()
      return
    end
    self.armed = nil
    local entry = D.entry(uid)
    local team, teamIdx = D.team()
    local occupant = D.entry(team[slot])
    local from = D.teamSlotOf(uid)
    if not entry or from == slot then
      self:Refresh()
      return
    end
    local name = D.name(entry.key)
    local text
    if from and occupant then
      text = name .. " and " .. D.name(occupant.key) .. " swapped places."
    elseif from then
      text = name .. " moved to " .. slotName(slot) .. "."
    elseif occupant then
      text = name .. " replaced " .. D.name(occupant.key) .. " in " .. slotName(slot) .. "."
    else
      text = name .. " joined in " .. slotName(slot) .. "."
    end
    self:Act(text, "setTeamSlot", teamIdx, slot, uid)
    self:Refresh()
  end

  function f:SetLeader()
    local D = UI.Data
    local entry = D.entry(self.selected)
    if not entry then return end
    self.armed = nil
    if D.run() then
      self.message:Say(D.reason("inRun"))
      return
    end
    local team, teamIdx = D.team()
    local name = D.name(entry.key)
    local oldLeader = D.entry(team[1])
    if not D.teamSlotOf(entry.uid) then
      -- Not on the team yet. With a free slot it joins first, so the swap below keeps the old leader on
      -- the team; with a full team it takes the leader's place.
      local empty = self:FirstEmptySlot()
      if empty and empty ~= 1 then
        if not self:Act(nil, "setTeamSlot", teamIdx, empty, entry.uid) then
          self:Refresh()
          return
        end
      end
    end
    local text = name .. " now leads the team."
    if self:Act(nil, "setTeamSlot", teamIdx, 1, entry.uid) then
      if oldLeader and not D.teamSlotOf(oldLeader.uid) then
        text = text .. " " .. D.name(oldLeader.key) .. " left the team."
      end
      self.message:Say(text, "good")
    end
    self:Refresh()
  end

  function f:AddOrRemove()
    local D = UI.Data
    local entry = D.entry(self.selected)
    if not entry then return end
    self.armed = nil
    if D.run() then
      self.message:Say(D.reason("inRun"))
      return
    end
    local _, teamIdx = D.team()
    local slot = D.teamSlotOf(entry.uid)
    if slot then
      self:Act(D.name(entry.key) .. " left the team.", "setTeamSlot", teamIdx, slot, nil)
    else
      local empty = self:FirstEmptySlot()
      if not empty then
        self.message:Say("The team is full. Click a team slot, then this creature, to swap it in.")
      else
        self:Act(D.name(entry.key) .. " joined in " .. slotName(empty) .. ".", "setTeamSlot", teamIdx, empty, entry.uid)
      end
    end
    self:Refresh()
  end

  function f:Train()
    local D = UI.Data
    local entry = D.entry(self.selected)
    if not entry then return end
    -- A slot click both selects and arms; acting on the creature is not placing one, so the slot disarms
    -- (otherwise "Pick below" stays under a filled slot).
    self.armed = nil
    local name = D.name(entry.key)
    if self:Act(nil, "train", entry.uid) then
      W.Sound("levelup")
      self.message:Say(name .. " reached level " .. fmtInt(entry.level or 1) .. ".", "good")
    end
    self:Refresh(true)
  end

  -- Wave 8: "Train x5" (n = 5) and "Train to max" (n = nil): one core commit (Game.trainLevels) for what n single
  -- Trains would buy.
  function f:TrainBulk(n)
    local D = UI.Data
    local entry = D.entry(self.selected)
    if not entry then return end
    self.armed = nil
    local name, from = D.name(entry.key), entry.level or 1
    if self:Act(nil, "trainLevels", entry.uid, n) then
      W.Sound("levelup")
      local gained = (entry.level or 1) - from
      self.message:Say(name .. " reached level " .. fmtInt(entry.level or 1) .. " (" .. fmtInt(gained) ..
        (gained == 1 and " level" or " levels") .. ").", "good")
    end
    self:Refresh(true)
  end

  function f:Evolve(target)
    if self.branchPicker then self.branchPicker:Hide() end
    local D = UI.Data
    local entry = D.entry(self.selected)
    local evo = entry and D.evolve(entry.uid, target)
    if not evo then return end
    self.armed = nil
    if not evo.can then
      self.message:Say(evo.reason or D.reason("noEvolution"))
      self:Refresh()
      return
    end
    if not target and #evo.choices > 1 then
      local picker = self.branchPicker or W.Panel(self, "leather")
      if not self.branchPicker then UI.PushOverlay(function() picker:Hide() end, picker) end -- Esc closes it first
      self.branchPicker = picker
      picker.uid = entry.uid
      picker.rows = picker.rows or {}
      picker:SetSize(INNER, 370)
      picker:SetPoint("CENTER")
      picker:SetFrameLevel(self:GetFrameLevel() + 30)
      picker:EnableMouse(true)
      if not picker.title then
        picker.title = W.Text(picker, "header", "Choose a form", "gold")
        picker.title:SetPoint("TOP", 0, -12)
      end
      for i, result in ipairs(evo.results) do
        local row = picker.rows[i] or {}
        picker.rows[i] = row
        row.key = result.key
        local y = -42 - (i - 1) * 140
        if not row.name then
          row.icon = picker:CreateTexture(nil, "ARTWORK")
          row.icon:SetSize(24, 24)
          row.icon:SetPoint("TOPLEFT", 12, y)
          row.name = W.Text(picker, "normal", nil, "text")
          row.name:SetPoint("TOPLEFT", 44, y)
          row.name:SetWidth(INNER - 144)
          row.name:SetJustifyH("LEFT")
          row.stats = W.Text(picker, "small", nil, "dim")
          row.stats:SetPoint("TOPLEFT", 12, y - 28)
          row.active = W.TextBlock(picker, "small", INNER - 24, LINE * 2, "text")
          row.active:SetPoint("TOPLEFT", 12, y - 48)
          row.leader = W.TextBlock(picker, "small", INNER - 24, LINE * 3, "text")
          row.leader:SetPoint("TOPLEFT", 12, y - 82)
          row.button = W.Button(picker, { text = "Choose", width = 76, height = 26,
            onClick = function() picker:Hide(); self.selected = picker.uid; self:Evolve(row.key) end })
          row.button:SetPoint("TOPRIGHT", -12, y)
        end
        row.name:SetText(result.name)
        row.icon:SetTexture(result.icon)
        row.stats:SetText(result.summary)
        row.active:SetText(result.activeText)
        row.leader:SetText(result.leaderText)
        row.button:SetTip(result.name, { result.detail })
      end
      if not picker.close then
        picker.close = W.Button(picker, { text = "Not yet", width = 90, height = 26,
          onClick = function() picker:Hide() end })
        picker.close:SetPoint("BOTTOM", 0, 12)
      end
      picker:Show()
      return
    end
    local cost = {}
    if evo.gold > 0 then cost[#cost + 1] = fmt(evo.gold) .. " gold" end
    if evo.itemName then cost[#cost + 1] = "1 " .. evo.itemName end
    local uid, fromName = entry.uid, D.name(entry.key)
    self:Refresh()
    W.Confirm({
      title = "Evolve " .. fromName .. "?",
      -- Wave 11: name the skill it gives up (the Tunnel Breaker trades Shore Up's shield away for good).
      text = "It becomes " .. evo.toName .. (evo.fromSkill and (", and " .. evo.fromSkill .. " becomes " .. evo.toSkill) or "")
        .. ". This uses " .. table.concat(cost, " and ") .. " and can't be undone.",
      acceptText = "Evolve", cancelText = "Not yet",
      onAccept = function()
        if self:Act(fromName .. " evolved into " .. evo.toName .. "!", "evolve", uid, evo.to) then W.Sound("levelup") end
        self:Refresh()
      end,
    })
  end

  function f:RefreshSlots()
    local D = UI.Data
    local team = D.team()
    local helperSlot = D.helperSlot()
    local how = "Click this slot, then a creature in your collection, to put it here."
    -- Slot 6: the helper borrowed for the next run, or an empty place for one (#62).
    local hcard = self.slots[helperSlot]
    local picked = D.pickedHelper and D.pickedHelper() or nil
    hcard:SetSelected(false)
    if picked then
      hcard:SetCreature({ key = picked.key, level = picked.level, skill = picked.skill, awoken = picked.awoken, leaderNote = "In effect" })
      hcard:SetCaption("Borrowed", "gold") -- #82: the same two captions as Home's slot 6: "Helper" and "Borrowed"
      hcard.extraTip = "Helper from " .. picked.from .. " for your next run. " .. D.HELPER_TIP
    else
      hcard:SetCreature(nil)
      hcard:SetCaption("Helper", "dim")
      hcard.emptyTip, hcard.emptyTipBody = "Helper slot", { D.HELPER_TIP, { D.HELPER_HOW, "dim" },
        { "Click to choose one on the Dungeons screen.", "goldBright" } }
    end
    for slot = 1, helperSlot - 1 do
      local card = self.slots[slot]
      local entry = D.entry(team[slot])
      local armed = self.armed == slot
      card:SetCreature(entry)
      -- The armed slot is outlined; with nothing armed the outline marks the creature being inspected.
      if self.armed then
        card:SetSelected(armed)
      else
        card:SetSelected(entry ~= nil and entry.uid == self.selected)
      end
      if armed then
        card:SetCaption("Pick below", "goldBright")
      elseif slot == 1 then
        card:SetCaption("Leader", "gold")
      else
        card:SetCaption(nil)
      end
      if slot == 1 then
        card.emptyTip, card.emptyTipBody = "Leader slot", { "The leader's skill sets how the team plays.", { how, "dim" } }
        card.extraTip = "Leader. " .. how
      else
        card.emptyTip, card.emptyTipBody = "Team slot " .. fmtInt(slot), { "Empty.", { how, "dim" } }
        card.extraTip = how
      end
    end
  end

  function f:Refresh(animateXp)
    -- The guild share follows the team (a new leader, a tab switch, training): sent only when it changed (#39).
    if ns.HelperNet and ns.HelperNet.Sync then ns.HelperNet.Sync() end
    local D = UI.Data
    if self.selected and not D.entry(self.selected) then self.selected = nil end
    local inRun = D.run() ~= nil
    if inRun then self.armed = nil end

    self.gold:SetAmount(D.gold())
    if UI.RefreshNav then UI.RefreshNav() end   -- training and evolving change what the Team badge says
    local shown = self.tabs:Refresh()
    local several = self.tabs.saved > 1
    self.tabs:SetShown(shown > 0)
    self.tabsHint:SetShown(shown > 0 and not several and not inRun)
    self.clearTeam:SetShown(several)
    if several then
      local name = D.teamName(select(2, D.team()))
      -- The label names the team it clears (with five tabs beside it, "Clear" alone was ambiguous).
      self.clearTeam:SetLabel("Clear " .. fmtInt(select(2, D.team())))
      self.clearTeam:SetTip("Clear " .. name, {
        "Frees this team's place for a new one. The creatures stay in your collection.",
        { "Another saved team becomes your team.", "dim" } })
      self.clearTeam:SetOn(not inRun, D.reason("inRun"))
    end
    self:RefreshSlots()

    -- The helper hint, then the systems' hints, one at a time.
    local due = D.helperHintDue() and { name = "helper", text = D.HELPER_HINT, icon = Theme.Icon("helper") }
      or (D.featureHintDue and D.featureHintDue()) or nil
    self.hintDue = due
    if due then
      self.helperHint:SetText(due.text)
      self.helperHint.icon:SetTexture(due.icon)
      self.helperHint.dismiss:SetTip("Got it", due.name == "helper" and
        "Hides this hint for good. You fill slot 6 from the helper list on the Dungeons screen." or "Hides this hint for good.")
    end
    local hintDue = due ~= nil
    self.helperHint:SetShown(hintDue)
    self.helperLine:SetShown(not hintDue)

    local preview = D.teamPreview()
    if preview then
      local parts = { "HP " .. fmt(preview.hp), "RCV " .. fmt(preview.rcv) }
      if preview.moveTime and ns.Describe and ns.Describe.seconds then
        parts[3] = "Move " .. ns.Describe.seconds(preview.moveTime)
      end
      self:LayoutTotals(parts)
    else
      self.totals:SetText("")
      self:LayoutTotals(nil)
    end
    -- Each skill line ends with the members its multipliers reach ("Affects: Tidehunter, Forager."), and a
    -- skill that reaches one member or none with what it is for ("Works best with: Gnolls, Beasts.").
    -- Five lines between them: the leader's skill takes up to three, the helper's what is left. While the
    -- helper hint shows in the helper line's place, the leader's skill has two.
    D.skillLines(self.leaderLine, self.helperLine, preview, SKILL_LINES, hintDue and 2 or 3)
    if not preview then self.leaderLine:SetHeight(LINE) end

    local filter = D.setting("collectionFilter")
    local collection = D.collection(D.setting("collectionSort"), filter)
    local owned = D.collectionCount()
    if filter ~= "all" and #collection ~= owned then
      self.collectionTitle:SetText("Collection (" .. fmtInt(#collection) .. " of " .. fmtInt(owned) .. ")")
    else
      self.collectionTitle:SetText("Collection (" .. fmtInt(owned) .. ")")
    end
    self.collectionBar:Refresh()
    if inRun then
      self.collectionHint:SetText("Run in progress: the team is locked")
      Theme.SetColor(self.collectionHint, "bad")
    elseif self.armed then
      self.collectionHint:SetText("Pick a creature for " .. slotName(self.armed))
      Theme.SetColor(self.collectionHint, "goldBright")
    else
      self.collectionHint:SetText("Click a slot, then a creature, to place it")
      Theme.SetColor(self.collectionHint, "dim")
    end
    if #collection == 0 and owned > 0 then
      local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[filter]
      self.collectionHint:SetText("No " .. (info and info.name or "such") .. " creatures yet. Click the lit orb to show all creatures.")
      Theme.SetColor(self.collectionHint, "dim")
    end
    -- #74: the collection can grow past the soft limit. This is only a reminder.
    self.releaseButton:SetOn(not inRun, D.reason("inRun"))
    if owned > D.RELEASE_SOFT_LIMIT and not inRun and not self.armed and #collection > 0 then
      self.collectionHint:SetText("Collection over " .. fmtInt(D.RELEASE_SOFT_LIMIT) .. ". Release spare copies for Commendations.")
    end
    self.collectionHint:SetShown(not self.message:IsSaying())
    self.grid:SetItems(collection)

    -- Progressive disclosure (#53): Upgrades shows once a material is held or an upgrade exists, or (#54) once
    -- awakenings can be unlocked (an Idol of Awakening, or a first unlock).
    local awakenOpen = D.featureOpen ~= nil and D.featureOpen("awaken")
    self.upgrades:SetShown(D.featureOpen == nil or D.featureOpen("upgrades") or awakenOpen or D.featureOpen("tomes"))
    self.upgrades:SetOn(self.selected ~= nil, "Pick a creature first.")
    self.upgrades:SetTip("Creature upgrades", {(awakenOpen and "Unlock awakenings, raise" or "Raise") ..
      " the selected creature's cap or add HP, ATK and RCV points.", "Uses idols, materials and gold. Points and unlocked awakenings carry through evolution."})
    updateDetail(self, animateXp)
    -- Under the latent strip when it shows, else straight under the portrait.
    self.upgrades:ClearAllPoints()
    self.upgrades:SetPoint("TOPLEFT", 12, self.detail.latent:IsShown() and -94 or -84)
    self.tactics:Refresh()
  end

  return f
end

-- uid (optional): the creature to open on (Home's "Next:" line sends the one that can evolve).
local function show(f, uid)
  local D = UI.Data
  f.message:Clear()
  f.armed = nil
  -- Another team than on the last visit (switched on Home): the panel starts on its leader again.
  local team, index = D.team()
  if f.teamIndex ~= index then f.selected = nil end
  f.teamIndex = index
  if uid and D.entry(uid) then
    f.selected = uid
    -- Opened on a creature (Home's "Next:" line): a colour filter that hides it is lifted.
    local filter = D.setting("collectionFilter")
    local def = D.def(D.entry(uid).key)
    if filter ~= "all" and not (def and (def.attr == filter or def.sub == filter)) then
      D.setSetting("collectionFilter", "all")
    end
  end
  -- Start on the leader, so the panel is never empty for a player who has a team.
  if not (f.selected and D.entry(f.selected)) then f.selected = team[1] end
  f:Refresh()
  -- Bring the chosen creature's card into view in the collection, and say why it was chosen.
  if uid and f.selected == uid then
    for i, entry in ipairs(f.grid.items) do
      if entry.uid == uid then f.grid:ScrollTo(math.floor((i - 1) / GRID_COLS) - 1) end
    end
    local evo = D.evolve(uid)
    if evo and evo.can then
      f.message:Say(D.name(D.entry(uid).key) .. " is ready: press Evolve to make it " .. evo.toName .. ".", "goldBright")
    end
  end
end

local function hide(f)
  -- #74: clear the release panel on navigation.
  f.releasePanel:Hide()
  if f.tactics then f.tactics:Hide() end
  if f.branchPicker then f.branchPicker:Hide() end
  if f.upgradePanel then f.upgradePanel:Hide() end
  if f.tomesPanel then f.tomesPanel:Hide() end
  if f.latentPanel then f.latentPanel:Hide() end
  f.armed = nil
  f.message:Clear()
  W.StopAnimations(f.detail.xp)
end

ns.Screens.team = { create = create, show = show, hide = hide }
