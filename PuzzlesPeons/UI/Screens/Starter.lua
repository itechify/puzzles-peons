local ADDON, ns = ...
-- Starter: shown once, before anything else. Three squad cards; choosing one recruits its four creatures
-- (ns.Game.chooseStarter), plays a short reveal and moves on to home.

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local Util = ns.Util

ns.Screens = ns.Screens or {}

local G = Theme.GRID
local LINE = Theme.LINE
local INNER = 400 - G * 2
local CARD_H, CARD_GAP = 196, 6
local CARDS_Y = -46
local TEXT_X = 104
local TEXT_W = INNER - TEXT_X - G

---------------------------------------------------------------------------------------------------
-- Squad card
---------------------------------------------------------------------------------------------------

local function createCard(parent, screen)
  local card = W.Panel(parent, "leather")
  card:SetSize(INNER, CARD_H)

  card.portrait = W.Portrait(card, 88, 112)
  card.portrait:SetPoint("TOPLEFT", G, -G)

  card.name = W.Text(card, "header", nil, "gold")
  card.name:SetPoint("TOPLEFT", TEXT_X, -G - 1)
  card.name:SetJustifyH("LEFT")

  card.blurb = W.TextBlock(card, "small", TEXT_W, LINE * 2, "text")
  card.blurb:SetPoint("TOPLEFT", TEXT_X, -28)

  -- Leader and active: a gold title line and up to two lines of the core's own description each.
  card.leaderName = W.Text(card, "normalSmall", nil, "gold")
  card.leaderName:SetPoint("TOPLEFT", TEXT_X, -58)
  card.leaderName:SetJustifyH("LEFT")
  card.leaderText = W.TextBlock(card, "small", TEXT_W, LINE * 2, "text")
  card.leaderText:SetPoint("TOPLEFT", TEXT_X, -71)

  card.activeName = W.Text(card, "normalSmall", nil, "gold")
  card.activeName:SetPoint("TOPLEFT", TEXT_X, -100)
  card.activeName:SetJustifyH("LEFT")
  card.activeText = W.TextBlock(card, "small", TEXT_W, LINE * 2, "text")
  card.activeText:SetPoint("TOPLEFT", TEXT_X, -113)

  card.members = {}
  for i = 1, 4 do
    local m = W.CreatureCard(card, 40, { compact = true })
    m:SetPoint("BOTTOMLEFT", G + (i - 1) * 46, G + 4)
    card.members[i] = m
  end

  card.choose = W.Button(card, {
    text = "Choose", width = 124, height = 34, style = "primary",
    onClick = function() screen:Ask(card.squad) end,
  })
  card.choose:SetPoint("BOTTOMRIGHT", -G - 2, G + 6)

  function card:SetSquad(squad)
    local D = UI.Data
    self.squad = squad
    self.name:SetText(squad.name)
    self.blurb:SetText(squad.blurb)
    self.portrait:SetCreature(squad.leader)
    local def = D.def(squad.leader)
    local leader = def and D.leader(def.leader)
    local active = def and D.active(def.active, 0)
    self.leaderName:SetText(leader and ("Leader skill: " .. leader.name) or "")
    self.leaderText:SetText(leader and leader.text or "")
    self.activeName:SetText(active and ("Active: " .. active.name .. " (cooldown " .. Util.fmtInt(active.cd or 0) .. ")") or "")
    self.activeText:SetText(active and active.text or "")
    for i = 1, 4 do
      local key = squad.members[i]
      self.members[i]:SetShown(key ~= nil)
      -- A preview (#54): the squad's awakenings start locked.
      if key then self.members[i]:SetCreature({ key = key, level = 1, skill = 0, awoken = 0 }) end
    end
    self.choose:SetTip("Choose the " .. squad.name,
      { squad.blurb, { "You keep this squad for good, and recruit many more creatures in the dungeons.", "dim" } })
  end

  return card
end

---------------------------------------------------------------------------------------------------
-- Recruit reveal
---------------------------------------------------------------------------------------------------

local function createReveal(screen)
  local r = CreateFrame("Button", nil, screen)
  r:SetAllPoints(screen)
  r:SetFrameLevel(screen:GetFrameLevel() + 12)
  r:Hide()

  r.title = W.Text(r, "title", nil, "gold")
  r.title:SetPoint("TOP", 0, -120)
  r.sub = W.Text(r, "highlight", "Your first recruits:", "text")
  r.sub:SetPoint("TOP", r.title, "BOTTOM", 0, -G)

  r.slots = {}
  local size, gap = 72, 16
  local total = size * 4 + gap * 3
  for i = 1, 4 do
    -- A fixed holder keeps the card centred while it scales in.
    local holder = CreateFrame("Frame", nil, r)
    holder:SetSize(size, size + 40)
    holder:SetPoint("TOPLEFT", r, "TOP", -total / 2 + (i - 1) * (size + gap), -200)
    local card = W.CreatureCard(holder, size)
    card:SetPoint("CENTER", holder, "TOP", 0, -size / 2)
    local name = W.TextBlock(holder, "small", size + 12, 26, "text")
    name:SetPoint("TOP", holder, "TOP", 0, -size - 6)
    name:SetJustifyH("CENTER")
    r.slots[i] = { holder = holder, card = card, name = name }
  end

  -- The leader's skill in the core's words, then what the two special slots are.
  r.leader = W.TextBlock(r, "highlight", 340, 46, "text")
  r.leader:SetPoint("TOP", 0, -322)
  r.leader:SetJustifyH("CENTER")
  r.hint = W.TextBlock(r, "small", 340, LINE * 3, "dim")
  r.hint:SetPoint("TOP", 0, -374)
  r.hint:SetJustifyH("CENTER")

  r.go = W.Button(r, {
    text = "To the dungeons!", width = 200, height = 38, style = "primary", font = "header",
    tooltip = "To the dungeons!", tooltipBody = "Elwynn Forest is open. Its first floor teaches the basics.",
    onClick = function() UI.Show("home") end,
  })
  r.go:SetPoint("TOP", 0, -430)

  r.timeline = W.Timeline(r)
  -- A click anywhere skips to the end of the reveal.
  r:SetScript("OnClick", function(self)
    self.muted = true
    self.timeline:Finish()
    self.muted = false
  end)

  function r:Play(squad, recruits)
    self.timeline:Stop()
    self.title:SetText(squad.name .. "!")
    local D = UI.Data
    local leaderDef = D.def(squad.leader)
    local leader = leaderDef and D.leader(leaderDef.leader)
    self.leader:SetText(leader and (Theme.Paint("gold", "Leader · " .. UI.Data.nameLead(leader.name)) .. leader.text) or "")
    self.hint:SetText("The first one leads the team: its leader skill rewards the matches it asks for. " ..
      "A fifth recruit joins them, and slot 6 takes a helper you borrow. Its leader skill also applies.")
    self.leader:SetAlpha(0)
    self.hint:SetAlpha(0)
    self.go:SetAlpha(0)
    self.go:SetOn(false)
    for i = 1, 4 do
      local slot, rec = self.slots[i], recruits[i]
      slot.holder:SetShown(rec ~= nil)
      slot.holder:SetAlpha(0)
      if rec then
        slot.card:SetCreature({ key = rec.key, level = 1, skill = 0, awoken = 0 })
        slot.name:SetText(UI.Data.name(rec.key))
      end
    end
    screen:SetChoosing(false)
    self:Show()
    -- With animations off everything appears at once: one chime, not four on the same frame.
    local quiet = W.AnimSpeed() <= 0
    if quiet then W.Sound("reward") end

    local tl = self.timeline
    local t = 0.25
    for i = 1, 4 do
      local slot = self.slots[i]
      if recruits[i] then
        local played = false
        tl:Add(t, 0.3, function(p)
          if not played then
            played = true
            if not quiet and not self.muted then W.Sound("reward") end
          end
          slot.holder:SetAlpha(p)
          slot.card:SetScale(0.6 + 0.4 * W.EaseBack(p))
        end)
        t = t + 0.35
      end
    end
    tl:Add(t + 0.1, 0.3, function(p)
      self.leader:SetAlpha(p)
      self.hint:SetAlpha(p)
      self.go:SetAlpha(p)
      if p >= 1 then self.go:SetOn(true) end
    end)
    tl:Play()
  end

  return r
end

---------------------------------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------------------------------

local function create(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  f:Hide()

  f.title = W.Text(f, "header", "Choose your squad", "gold")
  f.title:SetPoint("TOP", 0, -G)
  f.sub = W.Text(f, "small", "Each crew plays differently. You keep the one you pick.", "dim")
  f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -3)

  -- 1.0 (#119): How to play, before the choice. "starterHelp" is the Help screen without the nav strip, with a way back.
  -- At the header's right: the three cards fill the height below it.
  f.guide = W.Button(f, {
    text = "How to play", width = 84, height = 18, font = "small", style = "quiet",
    tooltip = "How to play", tooltipBody = "How moving orbs, combos, attributes and teams work.",
    onClick = function() UI.Show("starterHelp") end,
  })
  f.guide:SetPoint("TOPRIGHT", f, "TOPRIGHT", -G, -6)

  f.cards = {}
  for i = 1, 3 do
    local card = createCard(f, f)
    card:SetPoint("TOPLEFT", G, CARDS_Y - (i - 1) * (CARD_H + CARD_GAP))
    f.cards[i] = card
  end

  f.message = W.Message(f, INNER)
  f.message:SetPoint("BOTTOM", 0, 2)

  f.empty = W.TextBlock(f, "highlight", INNER - G * 2, 80, "bad")
  f.empty:SetPoint("TOP", 0, -140)
  f.empty:SetJustifyH("CENTER")
  f.empty:SetText("No starter squads are defined in this build.")
  f.empty:Hide()

  f.reveal = createReveal(f)

  -- The squad cards and the reveal never show together.
  function f:SetChoosing(choosing)
    self.title:SetShown(choosing)
    self.sub:SetShown(choosing)
    self.guide:SetShown(choosing and ns.Screens.starterHelp ~= nil)
    for i = 1, 3 do
      self.cards[i]:SetShown(choosing and self.cards[i].squad ~= nil)
    end
  end

  function f:Ask(squad)
    if not squad then return end
    W.Confirm({
      title = squad.name,
      text = "Recruit this squad? You can't swap squads later, but every dungeon adds new creatures to your collection.",
      acceptText = "Recruit them", cancelText = "Keep looking",
      onAccept = function() self:Choose(squad) end,
    })
  end

  function f:Choose(squad)
    local D = UI.Data
    local events, reason = D.game("chooseStarter", squad.key)
    if reason or type(events) ~= "table" then
      self.message:Say(D.reason(reason))
      W.Sound("error")
      return
    end
    local recruits = {}
    for _, ev in ipairs(events) do
      if type(ev) == "table" and ev.type == "recruit" and ev.key then recruits[#recruits + 1] = ev end
    end
    if #recruits == 0 then
      for _, key in ipairs(squad.members) do recruits[#recruits + 1] = { key = key } end
    end
    self.reveal:Play(squad, recruits)
  end

  return f
end

local function show(f)
  local D = UI.Data
  f.message:Clear()
  f.reveal.timeline:Stop()
  f.reveal:Hide()
  local profile = D.profile()
  if profile and profile.starter then
    -- Already chosen (this screen was asked for by mistake): nothing to do here.
    UI.Show("home")
    return
  end
  local squads = D.starters()
  f.empty:SetShown(#squads == 0)
  for i = 1, 3 do
    local squad = squads[i]
    f.cards[i].squad = nil
    if squad then f.cards[i]:SetSquad(squad) end
  end
  f:SetChoosing(true)
end

local function hide(f)
  -- The choice is already saved; the reveal is decoration and simply stops.
  f.reveal.timeline:Stop()
  f.reveal:Hide()
  f.message:Clear()
end

ns.Screens.starter = { create = create, show = show, hide = hide }
