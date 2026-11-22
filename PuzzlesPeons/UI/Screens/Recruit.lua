local ADDON, ns = ...
-- The Recruit screen: spend Candles on a recruit draw (Core/Draws.lua).
-- Top: what a draw is, the pity line and the Draw button with its price. Below: the whole pool with each
-- creature's rate, so the odds are on screen before a Candle is spent. A draw is committed by the core
-- first; the reveal over the screen only shows what already happened, and a click skips it.
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local G = Theme.GRID
local LINE = Theme.LINE
local INNER = 400 - G * 2

local OFFER_Y, OFFER_H = -30, 112
local POOL_HEAD_Y = OFFER_Y - OFFER_H - 10
local LIST_Y = POOL_HEAD_Y - 22
local ROW_H, ROW_GAP = 34, 2
local LIST_ROWS = 12
local LIST_H = LIST_ROWS * ROW_H + (LIST_ROWS - 1) * ROW_GAP
local fmtInt = ns.Util.fmtInt

---------------------------------------------------------------------------------------------------
-- A pool row: card, name and stars, what the player owns, the rate
---------------------------------------------------------------------------------------------------

local function createRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(INNER - 10, ROW_H)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.bg:SetColorTexture(0, 0, 0, 0.28)
  row.card = W.CreatureCard(row, ROW_H - 4, { compact = true })
  row.card:SetPoint("LEFT", 2, 0)
  row.card:EnableMouse(false)
  row.name = W.Text(row, "highlight", nil, "text")
  row.name:SetPoint("LEFT", row.card, "RIGHT", 8, 0)
  row.name:SetJustifyH("LEFT")
  row.rate = W.Text(row, "highlight", nil, "goldBright")
  row.rate:SetPoint("RIGHT", -8, 0)
  row.rate:SetJustifyH("RIGHT")
  row.owned = W.Text(row, "small", nil, "dim")
  row.owned:SetPoint("RIGHT", -62, 0)
  row.owned:SetJustifyH("RIGHT")
  W.Tooltip.Attach(row, function(self)
    local item = self.item
    if not item then return nil end
    local body = { { fmtInt(item.rarity) .. "-star. " .. item.rate .. " of draws.", "goldBright" }, item.tip }
    if item.inBook then body[#body + 1] = { "The Book has its skills and where it drops.", "dim" } end
    return item.name, body
  end)

  function row:SetItem(item)
    self.item = item
    self.card:SetCreature({ key = item.key })
    self.name:SetText(item.name)
    Theme.SetColor(self.name, item.rarity >= 3 and "goldBright" or "text")
    self.rate:SetText(item.rate)
    self.owned:SetText(item.owned or "")
  end
  return row
end

---------------------------------------------------------------------------------------------------
-- The reveal: the creature that was drawn
---------------------------------------------------------------------------------------------------

local function createReveal(screen)
  local r = CreateFrame("Button", nil, screen)
  r:SetAllPoints(screen)
  r:SetFrameLevel(screen:GetFrameLevel() + 30)
  r:Hide()
  local shade = r:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints()
  local sc = Theme.colors.shade
  shade:SetColorTexture(sc[1], sc[2], sc[3], 0.86)

  local box = W.Panel(r, "leather")
  box:SetSize(300, 264)
  box:SetPoint("TOP", 0, -130)
  r.box = box

  r.head = W.Text(box, "normal", nil, "gold")
  r.head:SetPoint("TOP", 0, -14)
  -- A fixed holder keeps the card centred while it scales in.
  local holder = CreateFrame("Frame", nil, box)
  holder:SetSize(84, 84)
  holder:SetPoint("TOP", 0, -40)
  r.card = W.CreatureCard(holder, 76)
  r.card:SetPoint("CENTER", 0, 0)
  r.card:EnableMouse(false)
  r.name = W.Text(box, "header", nil, "goldBright")
  r.name:SetPoint("TOP", 0, -132)
  r.result = W.TextBlock(box, "highlight", 268, LINE * 2 + 4, "text")
  r.result:SetPoint("TOP", 0, -158)
  r.result:SetJustifyH("CENTER")

  r.again = W.Button(box, {
    text = "Draw again", width = 164, height = 34, style = "primary",
    tooltip = "Draw again", tooltipBody = "One more creature from the same pool.",
    onClick = function() screen:Draw() end,
  })
  r.again:SetPoint("BOTTOMLEFT", 12, 12)
  r.done = W.Button(box, {
    text = "Done", width = 300 - 36 - 164, height = 34, style = "quiet",
    tooltip = "Done", tooltipBody = "Back to the pool.",
    onClick = function() screen:CloseReveal() end,
  })
  r.done:SetPoint("BOTTOMRIGHT", -12, 12)

  r.timeline = W.Timeline(r)
  -- A click anywhere skips to the end of the reveal (the buttons are there from then on).
  r:SetScript("OnClick", function(self)
    self.muted = true
    self.timeline:Finish()
    self.muted = false
  end)

  function r:Play(res)
    self.timeline:Stop()
    local head = res.duplicate and "A familiar face" or "A new recruit"
    if res.rarity >= 3 then head = res.pity and "A certain 3-star!" or "A 3-star!" end
    self.head:SetText(head)
    Theme.SetColor(self.head, res.rarity >= 3 and "goldBright" or "gold")
    self.card:SetCreature({ key = res.key })
    self.card:SetSelected(res.rarity >= 3)
    self.name:SetText(res.name)
    local text = res.text or ""
    if res.duplicate then text = "You own it already.\n" .. text end
    self.result:SetText(text)
    Theme.SetColor(self.result, res.duplicate and "text" or "good")
    self.name:SetAlpha(0)
    self.result:SetAlpha(0)
    -- The buttons come last and are not there before: a click meant to skip must never land on "Draw again".
    self.again:Hide()
    self.done:Hide()
    self.card:SetAlpha(0)
    self:Show()
    local quiet = W.AnimSpeed() <= 0
    local sound = res.rarity >= 3 and "levelup" or "reward"
    if quiet then W.Sound(sound) end
    local tl = self.timeline
    local played = false
    tl:Add(0.15, 0.4, function(p)
      if not played then
        played = true
        if not quiet and not self.muted then W.Sound(sound) end
      end
      self.card:SetAlpha(p)
      self.card:SetScale(0.5 + 0.5 * W.EaseBack(p))
    end)
    tl:Add(0.5, 0.25, function(p)
      self.name:SetAlpha(p)
      self.result:SetAlpha(p)
    end)
    tl:Add(0.75, 0.2, function(p)
      self.again:Show()
      self.done:Show()
      self.again:SetAlpha(p)
      self.done:SetAlpha(p)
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

  f.header = W.Header(f, "Recruit", INNER)
  f.header:SetPoint("TOPLEFT", G, -G + 2)

  -- The offer.
  local offer = W.Panel(f, "leather")
  offer:SetSize(INNER, OFFER_H)
  offer:SetPoint("TOPLEFT", G, OFFER_Y)
  f.offer = offer
  offer.well = W.Panel(offer, "inset")
  offer.well:SetSize(46, 46)
  offer.well:SetPoint("TOPLEFT", G, -G)
  offer.icon = offer.well:CreateTexture(nil, "ARTWORK")
  offer.icon:SetPoint("TOPLEFT", 3, -3)
  offer.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  offer.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  offer.title = W.Text(offer, "normal", "Recruit draw", "gold")
  offer.title:SetPoint("TOPLEFT", 64, -9)
  offer.text = W.TextBlock(offer, "small", INNER - 64 - G, LINE * 3, "text")
  offer.text:SetPoint("TOPLEFT", 64, -26)
  offer.text:SetText("One creature from the pool below joins you. If you own it already, its skill level goes up, " ..
    "or it pays gold once the skill is full.")
  offer.pity = W.TextBlock(offer, "small", INNER - G * 2 - 172, LINE * 2, "goldBright")
  offer.pity:SetPoint("BOTTOMLEFT", G + 2, 12)
  f.draw = W.Button(offer, {
    text = "Draw", width = 164, height = 34, style = "primary",
    tooltip = "Recruit draw",
    tooltipBody = { "Spends the Candles and adds the creature at once. The pool and every rate are listed below.",
      { "Candles come from playing: the balance at the top of the window says how.", "dim" } },
    onClick = function() f:Draw() end,
  })
  f.draw:SetPoint("BOTTOMRIGHT", -G, G)

  -- The pool.
  f.poolTitle = W.Text(f, "normal", "The pool", "gold")
  f.poolTitle:SetPoint("TOPLEFT", G + 2, POOL_HEAD_Y)
  f.poolLine = W.Text(f, "small", nil, "dim")
  f.poolLine:SetPoint("TOPRIGHT", -G - 2, POOL_HEAD_Y - 2)
  f.poolLine:SetJustifyH("RIGHT")
  f.list = W.ScrollList(f, {
    width = INNER, height = LIST_H, rowHeight = ROW_H, gap = ROW_GAP, columns = 1, colWidth = INNER - 10,
    create = function(listParent) return createRow(listParent) end,
    update = function(row, item) row:SetItem(item) end,
  })
  f.list:SetPoint("TOPLEFT", G, LIST_Y)

  f.reveal = createReveal(f)

  function f:Refresh()
    local info = UI.Data.drawInfo and UI.Data.drawInfo() or nil
    if not info then
      self.offer:Hide()
      self.list:Hide()
      self.poolLine:SetText("")
      return
    end
    self.offer:Show()
    self.list:Show()
    self.offer.icon:SetTexture(UI.Data.currency().icon)
    self.offer.pity:SetText(info.pity)
    self.draw:SetLabel(info.button)
    self.draw:SetOn(info.affordable, info.reason)
    self.poolLine:SetText(info.poolLine)
    self.list:SetItems(info.rows)
    if self.reveal:IsShown() then
      self.reveal.again:SetLabel(info.button)
      self.reveal.again:SetOn(info.affordable, info.reason)
    end
  end

  -- One draw: the core commits it, then the reveal plays over the refreshed screen.
  function f:Draw()
    local res, why = UI.Data.draw()
    if not res then
      W.Sound("error")
      self:Refresh()
      return
    end
    self.reveal:Show()
    self:Refresh()
    self.reveal:Play(res)
  end

  function f:CloseReveal()
    self.reveal.timeline:Stop()
    self.reveal:Hide()
    self:Refresh()
  end

  return f
end

local function show(f)
  f.reveal.timeline:Stop()
  f.reveal:Hide()
  f:Refresh()
end

local function hide(f)
  -- The draw is already saved; the reveal is decoration and simply stops.
  f.reveal.timeline:Stop()
  f.reveal:Hide()
end

ns.Screens.recruit = { create = create, show = show, hide = hide }
