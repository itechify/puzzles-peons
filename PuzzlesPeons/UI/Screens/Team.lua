local ADDON, ns = ...
-- Team: the five team slots (slot 1 is the leader), a detail panel for the selected creature with its
-- actions (set as leader, add, remove, train, evolve), and the scrollable collection grid.
-- Every change goes through ns.Game; this screen only re-reads state afterwards.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local INNER = 400 - G * 2            -- 384
local SLOT, SLOT_GAP = 56, 16
local DETAIL_H = 232
local CELL, CELL_GAP_X, CELL_GAP_Y, CELL_LABEL = 50, 12, 4, 14
local GRID_COLS, GRID_ROWS = 6, 3
local GRID_H = (CELL + CELL_LABEL) * GRID_ROWS + CELL_GAP_Y * (GRID_ROWS - 1)

local fmtInt = Util.fmtInt
local function fmt(n) return Util.fmtThousands(n or 0) end

---------------------------------------------------------------------------------------------------
-- Detail panel
---------------------------------------------------------------------------------------------------

local function createDetail(f)
  local d = W.Panel(f, "leather")
  d:SetSize(INNER, DETAIL_H)

  d.portrait = W.Portrait(d, 80, 96)
  d.portrait:SetPoint("TOPLEFT", G + 2, -G - 2)

  local X = 100
  local TW = INNER - X - G - 2

  d.name = W.Text(d, "header", nil, "text")
  d.name:SetPoint("TOPLEFT", X, -G - 2)
  d.name:SetJustifyH("LEFT")

  d.stars = {}
  for i = 1, 3 do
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

  d.level = W.Text(d, "normalSmall", nil, "gold")
  d.level:SetPoint("TOPLEFT", X, -48)
  d.level:SetJustifyH("LEFT")

  d.xp = W.ProgressBar(d, 172, 14, "xp")
  d.xp:SetPoint("TOPRIGHT", -G - 2, -46)
  W.Tooltip.Attach(d.xp, "Experience", "Every team member earns XP at the end of a run. Training buys a level with gold.")

  d.stats = W.Text(d, "highlight", nil, "text")
  d.stats:SetPoint("TOPLEFT", X, -67)
  d.stats:SetJustifyH("LEFT")

  d.flavor = W.TextBlock(d, "small", TW, 24, "dim")
  d.flavor:SetPoint("TOPLEFT", X, -86)

  d.activeName = W.Text(d, "normalSmall", nil, "gold")
  d.activeName:SetPoint("TOPLEFT", G + 2, -116)
  d.activeName:SetJustifyH("LEFT")
  d.activeText = W.TextBlock(d, "small", INNER - G * 2 - 4, 24, "text")
  d.activeText:SetPoint("TOPLEFT", G + 2, -129)

  d.leaderName = W.Text(d, "normalSmall", nil, "gold")
  d.leaderName:SetPoint("TOPLEFT", G + 2, -156)
  d.leaderName:SetJustifyH("LEFT")
  d.leaderText = W.TextBlock(d, "small", INNER - G * 2 - 4, 24, "text")
  d.leaderText:SetPoint("TOPLEFT", G + 2, -169)

  d.empty = W.TextBlock(d, "highlight", INNER - G * 6, 60, "dim")
  d.empty:SetPoint("CENTER", 0, 10)
  d.empty:SetJustifyH("CENTER")
  d.empty:SetText("Pick a creature from your team or your collection to see what it can do.")

  -- Action row.
  local bw, gap = 88, 5
  local function action(index, opts)
    opts.width, opts.height, opts.font = bw, 26, "small"
    -- A click on a disabled action says why in the message line, not only in the tooltip.
    opts.onBlocked = function(_, reason)
      if reason then f.message:Say(reason) end
    end
    local b = W.Button(d, opts)
    b:SetPoint("BOTTOMLEFT", G + 1 + (index - 1) * (bw + gap), G)
    return b
  end
  d.setLeader = action(1, { text = "Set as leader", onClick = function() f:SetLeader() end })
  d.addRemove = action(2, { text = "Add to team", onClick = function() f:AddOrRemove() end })
  d.train = action(3, { text = "Train", icon = Theme.Icon("gold"), onClick = function() f:Train() end })
  d.evolve = action(4, { text = "Evolve", style = "primary", onClick = function() f:Evolve() end })

  d.parts = { d.portrait, d.name, d.kind, d.level, d.xp, d.stats, d.flavor, d.activeName, d.activeText,
              d.leaderName, d.leaderText, d.setLeader, d.addRemove, d.train, d.evolve }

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

local function updateDetail(f, animateXp)
  local D = UI.Data
  local d = f.detail
  local entry = D.entry(f.selected)
  local def = entry and D.def(entry.key)
  local has = def ~= nil
  for _, part in ipairs(d.parts) do part:SetShown(has) end
  d.empty:SetShown(not has)
  if not has then
    for i = 1, 3 do d.stars[i]:Hide() end
    return
  end

  local level = entry.level or 1
  local maxLevel = D.maxLevel(entry.key)
  local s = D.stats(entry.key, level)

  d.portrait:SetCreature(entry.key)
  d.name:SetText(def.name or entry.key)
  Theme.SetColor(d.name, Theme.rarity[def.rarity or 1] or "text")
  for i = 1, 3 do d.stars[i]:SetShown(i <= (def.rarity or 1)) end
  d.kind:SetText(D.attrText(def) .. "   " .. D.familyName(def.family))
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
  d.flavor:SetText(def.flavor or "")

  local active = D.active(def.active, entry.skill)
  if active then
    local skill = entry.skill or 0
    local label = "Active: " .. active.name .. "   Cooldown " .. fmtInt(active.cd or 0)
    if skill > 0 then label = label .. "   (skill level " .. fmtInt(skill) .. ")" end
    d.activeName:SetText(label)
    d.activeText:SetText(active.text)
  else
    d.activeName:SetText("No active skill")
    d.activeText:SetText("")
  end
  local leader = D.leader(def.leader)
  d.leaderName:SetText(leader and ("Leader skill: " .. leader.name) or "No leader skill")
  d.leaderText:SetText(leader and leader.text or "")

  -- Team actions.
  local inRun = D.run() ~= nil
  local slot = D.teamSlotOf(entry.uid)
  local runReason = D.reason("inRun")

  d.setLeader:SetTip("Set as leader", "The leader's skill is always active, and the leader attacks first. The current leader swaps places with this creature, or leaves the team if there is no free slot.")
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
    d.addRemove:SetTip("Add to team", "Puts this creature in the first empty team slot.")
    if inRun then
      d.addRemove:SetOn(false, runReason)
    elseif not f:FirstEmptySlot() then
      d.addRemove:SetOn(false, "The team is full. Remove a member first.")
    else
      d.addRemove:SetOn(true)
    end
  end

  -- Training.
  local train = D.train(entry.uid)
  if train and train.cost then
    d.train:SetLabel(fmt(train.cost))
    d.train:SetTip("Train", { "Gain one level right away for " .. fmt(train.cost) .. " gold.",
      { "You have " .. fmt(D.gold()) .. " gold.", "dim" } })
    d.train:SetOn(train.can, train.reason)
  else
    d.train:SetLabel("Max")
    d.train:SetTip("Train", "Gain one level right away for gold.")
    d.train:SetOn(false, train and train.reason or D.reason("noCore"))
  end

  -- Evolution.
  local evo = D.evolve(entry.uid)
  if evo then
    d.evolve:SetTip("Evolve into " .. evo.toName, evolveTooltip(evo))
    d.evolve:SetOn(evo.can, evo.reason)
    d.evolve:SetStyle(evo.can and "primary" or "default")
  else
    d.evolve:SetTip("Evolve", "Starter leaders evolve at maximum level with a boss trophy.")
    d.evolve:SetOn(false, D.reason("noEvolution"))
    d.evolve:SetStyle("default")
  end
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
  W.Tooltip.Attach(f.gold, "Gold", "Pays for Training and evolutions.", "ANCHOR_LEFT")

  -- Team slots.
  f.slots = {}
  local total = SLOT * 5 + SLOT_GAP * 4
  local x0 = math.floor((400 - total) / 2)
  for slot = 1, 5 do
    local card = W.CreatureCard(f, SLOT, {
      label = true,
      onClick = function(self)
        if self.info then
          f:Select(self.info.uid)
        else
          f.message:Say("Pick a creature below, then press Add to team.", "dim")
        end
      end,
    })
    card:SetPoint("TOPLEFT", x0 + (slot - 1) * (SLOT + SLOT_GAP), -30)
    card.emptyTip = slot == 1 and "Leader slot" or ("Team slot " .. fmtInt(slot))
    card.emptyTipBody = "Empty. Pick a creature below, then press Add to team."
    f.slots[slot] = card
  end

  f.totals = W.Text(f, "highlight", nil, "text")
  f.totals:SetPoint("TOP", 0, -103)

  f.leaderLine = W.Text(f, "small", nil, "dim")
  f.leaderLine:SetPoint("TOP", 0, -119)
  f.leaderLine:SetWidth(INNER)
  if f.leaderLine.SetWordWrap then f.leaderLine:SetWordWrap(false) end

  f.detail = createDetail(f)
  f.detail:SetPoint("TOPLEFT", G, -134)

  f.message = W.Message(f, INNER)
  f.message:SetPoint("TOPLEFT", G, -134 - DETAIL_H - 1)

  f.collectionTitle = W.Text(f, "normal", "Collection", "gold")
  f.collectionTitle:SetPoint("TOPLEFT", G, -134 - DETAIL_H - 18)
  f.collectionHint = W.Text(f, "small", "Click a creature to inspect it", "dim")
  f.collectionHint:SetPoint("TOPRIGHT", -G, -134 - DETAIL_H - 20)

  local gridW = CELL * GRID_COLS + CELL_GAP_X * (GRID_COLS - 1)
  local gridX = math.floor((400 - gridW) / 2)
  f.grid = W.ScrollList(f, {
    width = 400 - gridX, height = GRID_H, rowHeight = CELL + CELL_LABEL, gap = CELL_GAP_Y,
    columns = GRID_COLS, colWidth = CELL, colGap = CELL_GAP_X,
    create = function(gridParent)
      return W.CreatureCard(gridParent, CELL, {
        label = true,
        onClick = function(self)
          if self.info then f:Select(self.info.uid) end
        end,
      })
    end,
    update = function(card, entry)
      card:SetCreature(entry)
      card:SetSelected(entry.uid == f.selected)
      local slot = UI.Data.teamSlotOf(entry.uid)
      card:SetBadge(slot and (slot == 1 and "L" or fmtInt(slot)) or nil)
      card.extraTip = slot and (slot == 1 and "Your leader." or ("On your team, slot " .. fmtInt(slot) .. ".")) or nil
    end,
  })
  f.grid:SetPoint("TOPLEFT", gridX, -134 - DETAIL_H - 38)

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

  function f:SetLeader()
    local D = UI.Data
    local entry = D.entry(self.selected)
    if not entry then return end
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
        self.message:Say("The team is full. Remove a member first.")
      else
        self:Act(D.name(entry.key) .. " joined the team.", "setTeamSlot", teamIdx, empty, entry.uid)
      end
    end
    self:Refresh()
  end

  function f:Train()
    local D = UI.Data
    local entry = D.entry(self.selected)
    if not entry then return end
    local name = D.name(entry.key)
    if self:Act(nil, "train", entry.uid) then
      W.Sound("levelup")
      self.message:Say(name .. " reached level " .. fmtInt(entry.level or 1) .. ".", "good")
    end
    self:Refresh(true)
  end

  function f:Evolve()
    local D = UI.Data
    local entry = D.entry(self.selected)
    local evo = entry and D.evolve(entry.uid)
    if not evo then return end
    if not evo.can then
      self.message:Say(evo.reason or D.reason("noEvolution"))
      return
    end
    local cost = {}
    if evo.gold > 0 then cost[#cost + 1] = fmt(evo.gold) .. " gold" end
    if evo.itemName then cost[#cost + 1] = "1 " .. evo.itemName end
    local uid, fromName = entry.uid, D.name(entry.key)
    W.Confirm({
      title = "Evolve " .. fromName .. "?",
      text = "It becomes " .. evo.toName .. ". This uses " .. table.concat(cost, " and ") .. " and can't be undone.",
      acceptText = "Evolve", cancelText = "Not yet",
      onAccept = function()
        if self:Act(fromName .. " evolved into " .. evo.toName .. "!", "evolve", uid) then W.Sound("levelup") end
        self:Refresh()
      end,
    })
  end

  function f:Refresh(animateXp)
    local D = UI.Data
    if self.selected and not D.entry(self.selected) then self.selected = nil end

    self.gold:SetAmount(D.gold())

    local team = D.team()
    for slot = 1, 5 do
      local card = self.slots[slot]
      local entry = D.entry(team[slot])
      card:SetCreature(entry)
      card:SetCaption(slot == 1 and "Leader" or nil, "gold")
      card:SetSelected(entry ~= nil and entry.uid == self.selected)
    end

    local preview = D.teamPreview()
    if preview then
      local text = "Team HP " .. fmt(preview.hp) .. "     RCV " .. fmt(preview.rcv)
      if preview.moveTime and ns.Describe and ns.Describe.seconds then
        text = text .. "     Move " .. ns.Describe.seconds(preview.moveTime)
      end
      self.totals:SetText(text)
      self.leaderLine:SetText(preview.leaderText and preview.leaderText ~= "" and ("Leader skill - " .. preview.leaderText) or "")
    else
      self.totals:SetText("")
      self.leaderLine:SetText("")
    end
    if D.run() then
      self.leaderLine:SetText("A run is in progress: the team is locked until it ends.")
      Theme.SetColor(self.leaderLine, "bad")
    else
      Theme.SetColor(self.leaderLine, "dim")
    end

    local collection = D.collection()
    self.collectionTitle:SetText("Collection (" .. fmtInt(#collection) .. ")")
    self.grid:SetItems(collection)

    updateDetail(self, animateXp)
  end

  return f
end

local function show(f)
  local D = UI.Data
  f.message:Clear()
  -- Start on the leader, so the panel is never empty for a player who has a team.
  if not (f.selected and D.entry(f.selected)) then
    local team = D.team()
    f.selected = team[1]
  end
  f:Refresh()
end

local function hide(f)
  f.message:Clear()
  W.StopAnimations(f.detail.xp)
end

ns.Screens.team = { create = create, show = show, hide = hide }
