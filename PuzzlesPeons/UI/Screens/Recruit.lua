local ADDON, ns = ...
-- Recruit draws, the Candle shop, and the Commendation Quartermaster.
-- Draw (#55): Gizzik's Prize-o-Matic (Recruit/Machine.lua) fills the tab: crank it (drag the handle down, or click
-- it or "Turn") and a draw is committed by the core at once (Core/Draws.lua via UI.Data.draw); the show over the
-- machine (Recruit/Show.lua) only plays what already happened, and a click skips it. Under the machine: the rates,
-- the Turn button with its price and "Pool and rates" (Recruit/Pool.lua: every creature and its rate). A show cut
-- short by a close, Esc, combat or /reload is waiting on its last frame the next time the screen opens.
-- Shop (Core/Shop.lua): the Candle shop's rows by section, each with a price button. The rows are painted
-- from what the core lists, so a row kind added later needs no change here.
local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI
local R = ns.RecruitUI
local G = Theme.GRID
local INNER = 400 - G * 2

local PANEL_Y, PANEL_H = -32, 518       -- the machine's framed stage (the approved drafts' panel)
local MACHINE_X, MACHINE_Y = 15, 35     -- the machine in the panel: nudged left so the pulled knob stays inside
local RATES_Y = PANEL_Y - PANEL_H - 13
local BUTTONS_Y, BUTTON_H = PANEL_Y - PANEL_H - 24, 31
local TURN_W, POOL_W = 216, 156
local HINT_H = 32
local SHOP_Y = -30                      -- the shop's note sits where the machine panel does
local SHOP_NOTE_H = 16
local SHOP_ROW_H, SHOP_ROW_GAP = 44, 2
local SHOP_ROWS = 12
local SHOP_LIST_H = SHOP_ROWS * SHOP_ROW_H + (SHOP_ROWS - 1) * SHOP_ROW_GAP
local SHOP_BUTTON_W = 92
local fmtInt = ns.Util.fmtInt

---------------------------------------------------------------------------------------------------
-- A shop row: a section heading, or an offer (icon, name, what it is, how many you hold, the price)
---------------------------------------------------------------------------------------------------

local function createShopRow(screen, parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(INNER - 10, SHOP_ROW_H)

  -- A heading: the section's name over a rule.
  row.head = CreateFrame("Frame", nil, row)
  row.head:SetAllPoints()
  row.head.title = W.Text(row.head, "normal", nil, "gold")
  row.head.title:SetPoint("BOTTOMLEFT", 2, 10)
  row.head.rule = W.Line(row.head, "goldDim", 0.7)
  row.head.rule:SetPoint("BOTTOMLEFT", 2, 6)
  row.head.rule:SetPoint("BOTTOMRIGHT", -2, 6)

  -- An offer.
  local body = CreateFrame("Frame", nil, row)
  body:SetAllPoints()
  row.body = body
  body.bg = body:CreateTexture(nil, "BACKGROUND")
  body.bg:SetAllPoints()
  body.bg:SetColorTexture(0, 0, 0, 0.28)
  body.well = W.Panel(body, "inset")
  body.well:SetSize(36, 36)
  body.well:SetPoint("LEFT", 4, 0)
  body.icon = body.well:CreateTexture(nil, "ARTWORK")
  body.icon:SetPoint("TOPLEFT", 2, -2)
  body.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  body.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  body.name = W.Text(body, "highlight", nil, "text")
  body.name:SetPoint("TOPLEFT", 48, -7)
  body.name:SetJustifyH("LEFT")
  body.detail = W.Text(body, "small", nil, "dim")
  body.detail:SetPoint("TOPLEFT", 48, -24)
  body.detail:SetJustifyH("LEFT")
  body.detail:SetWidth(INNER - 10 - 48 - SHOP_BUTTON_W - 14)
  if body.detail.SetWordWrap then body.detail:SetWordWrap(false) end
  body.buy = W.Button(body, {
    text = "", width = SHOP_BUTTON_W, height = 28, font = "small", sound = false,
    onClick = function() screen:Buy(row.item) end,
  })
  body.buy:SetPoint("RIGHT", -6, 0)
  W.Tooltip.Attach(body, function()
    local item = row.item
    if not item or item.head then return nil end
    return item.name .. (item.count > 1 and (" x" .. fmtInt(item.count)) or ""), item.tip
  end)

  function row:SetItem(item)
    self.item = item
    local isHead = item.head ~= nil
    self.head:SetShown(isHead)
    self.body:SetShown(not isHead)
    if isHead then
      self.head.title:SetText(item.head)
      return
    end
    local b = self.body
    -- #82: a Quartermaster price names its currency ("120 Commendations"), so its button is wider than a Candle price's.
    local buyW = item.buttonW or SHOP_BUTTON_W
    b.buy:SetWidth(buyW)
    b.detail:SetWidth(INNER - 10 - 48 - buyW - 14)
    b.icon:SetTexture(item.icon)
    b.name:SetText(item.name .. (item.count > 1 and ("  x" .. fmtInt(item.count)) or ""))
    local have = item.have and ("You have " .. fmtInt(item.have) .. ".") or ""
    b.detail:SetText(have .. ((have ~= "" and item.detail ~= "") and " " or "") .. item.detail)
    b.buy:SetLabel(item.button)
    b.buy:SetOn(item.enabled, item.reason)
    -- #74, #82: the button names its price and currency, like the Candle shop's ("15 Commendations").
    b.buy:SetTip(item.enabled and "Buy" or nil, item.enabled and (item.buyTip or ("Spends " .. item.button .. " and adds it at once.")) or nil)
  end
  return row
end


---------------------------------------------------------------------------------------------------
-- The machine panel and the rates line
---------------------------------------------------------------------------------------------------

-- The framed stage the machine stands in: dark, with a warm light behind the machine.
local function createPanel(f)
  local p = W.Panel(f, "inset")
  p:SetSize(INNER, PANEL_H)
  p:SetPoint("TOPLEFT", G, PANEL_Y)
  p:SetBackdropBorderColor(0.47, 0.36, 0.18, 1)
  p.fill:SetColorTexture(0.086, 0.05, 0.024, 1)
  p.light = p:CreateTexture(nil, "BACKGROUND", nil, 2)
  p.light:SetTexture(R.Tex("glow"))
  p.light:SetVertexColor(0.5, 0.31, 0.12)
  p.light:SetAlpha(1)
  p.light:SetSize(INNER * 2.1, PANEL_H * 1.7)
  p.light:SetPoint("CENTER", p, "TOPLEFT", INNER * 0.47, -PANEL_H * 0.42)
  return p
end

-- "3-star 10%  .  2-star 90%", centred under the panel.
local function createRates(f)
  local r = CreateFrame("Frame", nil, f)
  r:SetSize(INNER, 16)
  r:SetPoint("CENTER", f, "TOPLEFT", G + INNER / 2, RATES_Y)
  r.parts, r.dots = {}, {}
  for i = 1, 3 do
    r.parts[i] = W.Text(r, "small", nil, i == 1 and "gold" or "text")
    if i > 1 then
      local d = r:CreateTexture(nil, "ARTWORK")
      d:SetTexture(R.Tex("glow"))
      d:SetVertexColor(0.63, 0.51, 0.27)
      d:SetSize(7, 7)
      r.dots[i] = d
    end
  end
  function r:SetRates(list)
    local gap, x = 22, 0
    for i = 1, 3 do
      local fs, it = self.parts[i], list[i]
      fs:SetShown(it ~= nil)
      if self.dots[i] then self.dots[i]:SetShown(it ~= nil) end
      if it then
        fs:SetText(it.text)
        Theme.SetColor(fs, it.rarity >= 3 and "gold" or "text")
        x = x + (i > 1 and gap or 0) + fs:GetStringWidth()
      end
    end
    local left = (INNER - x) / 2
    for i = 1, 3 do
      local fs, it = self.parts[i], list[i]
      if it then
        if i > 1 then
          self.dots[i]:ClearAllPoints()
          self.dots[i]:SetPoint("CENTER", self, "LEFT", left + gap / 2, 0)
          left = left + gap
        end
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", self, "LEFT", left, 0)
        left = left + fs:GetStringWidth()
      end
    end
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

  -- #74: the Quartermaster sits alongside the two Candle tabs.
  f.mode = "draw"
  f.tabs = W.Choice(f, {
    width = 264, height = 22,
    options = {
      { key = "draw", label = "Draw", tooltip = "Gizzik's prize machine: a random creature from the pool for Candles. The pool and every rate are one click away." },
      { key = "shop", label = "Shop", tooltip = "Materials and supplies for Candles. All of it can also be earned by playing." },
      { key = "quartermaster", label = "Quartermaster", tooltip = "Spend Commendations earned by releasing spare creatures on the Team screen." },
    },
    get = function() return f.mode end,
    set = function(key)
      f.mode = key
      f.quartermasterMessage:Clear()
      f.shop:ScrollTo(0)
      f:Refresh()
    end,
  })
  f.tabs:SetPoint("TOPRIGHT", -G, -G + 6)

  -- The machine.
  f.panel = createPanel(f)
  f.machine = R.CreateMachine(f.panel)
  f.machine:SetPoint("TOPLEFT", f.panel, "TOPLEFT", MACHINE_X, -MACHINE_Y)
  f.machine:SetFrameLevel(f.panel:GetFrameLevel() + 2)
  local m = f.machine
  m.canPull = function()
    local info = f.info
    if not info then return false, nil end
    if not info.affordable then return false, info.reason end
    return true
  end
  m.onPull = function(how) f:Pull(how) end
  m.onRefuse = function(why) f:Refuse(why) end
  m.dialTip = function()
    local info = f.info
    if not info then return nil end
    return "Luck dial", {
      { "Tick " .. fmtInt(info.tick + 1) .. " of " .. fmtInt(info.ticks) .. ".", "goldBright" },
      "Each capsule that is not a 3-star moves the needle one tick. On the last tick the next capsule is gold: a certain 3-star.",
      { info.pity, "dim" },
    }
  end

  f.rates = createRates(f)

  f.draw = W.Button(f, {
    text = "Turn", width = TURN_W, height = BUTTON_H, style = "primary",
    tooltip = "Turn the crank",
    tooltipBody = { "Spends the Candles and adds the creature at once. You can also pull the crank down yourself.",
      { "Candles come from playing: the balance at the top of the window says how.", "dim" } },
    onClick = function() f:Pull("click") end,
    onBlocked = function(_, why) f:Refuse(why, true) end,
  })
  f.draw:SetPoint("TOPLEFT", G + 2, BUTTONS_Y)
  f.poolButton = W.Button(f, {
    text = "Pool and rates", width = POOL_W, height = BUTTON_H, style = "quiet",
    tooltip = "Pool and rates", tooltipBody = "Every creature the machine can give, with its chance, and the luck dial's rule.",
    onClick = function()
      f.pool:SetShown(not f.pool:IsShown())
      f:Refresh()
    end,
  })
  f.poolButton:SetPoint("TOPRIGHT", -G - 2, BUTTONS_Y)

  -- The first visit's hint: pull the crank (the knob glows while it shows).
  f.hint = W.Callout(f.panel, {
    width = INNER - 8, height = HINT_H, text = "Pull the crank down to draw. A click on it works too.",
    tooltip = "Got it", tooltipBody = "Hides this hint for good.",
    onDismiss = function()
      UI.Data.crankHintDone()
      f:Refresh()
    end,
  })
  f.hint:SetPoint("BOTTOM", f.panel, "BOTTOM", 0, 4)
  f.hint:SetFrameLevel(f.machine:GetFrameLevel() + 10)
  f.hint:Hide()

  f.pool = R.CreatePool(f, INNER, PANEL_H)
  f.pool:SetPoint("TOPLEFT", f.panel, "TOPLEFT")
  f.pool:SetFrameLevel(f.panel:GetFrameLevel() + 20)
  -- The names the QA has always used.
  f.list, f.poolLine, f.pityText = f.pool.list, f.pool.poolLine, f.pool.pity

  -- The shop.
  f.shopNote = W.TextBlock(f, "small", INNER - 4, SHOP_NOTE_H, "dim")
  f.shopNote:SetPoint("TOPLEFT", G + 2, SHOP_Y)
  f.shopNote:SetText(UI.Data.SHOP_NOTE or "")
  f.shop = W.ScrollList(f, {
    width = INNER, height = SHOP_LIST_H, rowHeight = SHOP_ROW_H, gap = SHOP_ROW_GAP, columns = 1, colWidth = INNER - 10,
    create = function(listParent) return createShopRow(f, listParent) end,
    update = function(row, item) row:SetItem(item) end,
  })
  f.shop:SetPoint("TOPLEFT", G, SHOP_Y - SHOP_NOTE_H)

  -- #74: the Quartermaster reuses the shop rows and shows its own balance and feedback.
  f.quartermasterTitle = W.Text(f, "normal", "Commendation Quartermaster", "gold")
  f.quartermasterTitle:SetPoint("TOPLEFT", G + 2, SHOP_Y)
  f.quartermasterMessage = W.Message(f, INNER)
  f.quartermasterMessage:SetPoint("TOPLEFT", G, -580)
  local function pollRotation(self, elapsed)
    self.rotationPoll = (self.rotationPoll or 0) + elapsed
    if self.rotationPoll < 1 then return end
    self.rotationPoll = 0
    if self.rotationWeek ~= UI.Data.quartermasterWeek() then
      self.quartermasterMessage:Clear()
      self:Refresh()
    end
  end

  f.show = R.CreateShow(f, f.panel, f.machine)
  f.show:PlaceButtons(f.draw, f.poolButton)
  f.show.onBack = function() f:CloseShow() end
  f.show.onDone = function()
    f:CloseShow()
    UI.Show("home")
  end
  f.reveal = f.show   -- the old name, for the QA

  function f:Refresh()
    -- Which tab: the shop only exists when this core has one.
    local items = UI.Data.shopItems and UI.Data.shopItems() or nil
    self.tabs:SetShown(items ~= nil)
    if not items then self.mode = "draw" end
    -- #81: the Quartermaster opens with the first release (or Ragefire Chasm): locked until then, its gate in the tooltip.
    local qmOpen = UI.Data.systemOpen == nil or UI.Data.systemOpen("quartermaster")
    if self.tabs.buttons[3] then self.tabs.buttons[3]:SetOn(qmOpen, UI.Data.systemGate and UI.Data.systemGate("quartermaster")) end
    if self.mode == "quartermaster" and not qmOpen then self.mode = "draw" end
    if self.mode == "quartermaster" and UI.Data.systemVisited then UI.Data.systemVisited("quartermaster"); UI.RefreshNav() end
    self.tabs:Refresh()
    -- #74: only one catalog is visible, and each uses its own currency.
    local quartermaster = self.mode == "quartermaster"
    local shopping = self.mode == "shop" or quartermaster
    self:SetScript("OnUpdate", quartermaster and pollRotation or nil)
    local note = UI.Data.SHOP_NOTE
    local shopY = SHOP_Y
    if quartermaster then
      items, note, self.rotationWeek = UI.Data.quartermasterItems()
      shopY = SHOP_Y - 18
    end
    self.quartermasterTitle:SetShown(quartermaster)
    self.quartermasterMessage:SetShown(quartermaster and self.quartermasterMessage:IsSaying())
    self.shopNote:SetPoint("TOPLEFT", G + 2, shopY)
    self.shopNote:SetText(note or "")
    self.shop:SetPoint("TOPLEFT", G, shopY - SHOP_NOTE_H)
    self.shopNote:SetShown(shopping)
    self.shop:SetShown(shopping)
    if shopping then self.shop:SetItems(items) end

    local info = UI.Data.drawInfo and UI.Data.drawInfo() or nil
    self.info = info
    local drawing = info ~= nil and not shopping
    local showing = self.show:IsShown()
    self.panel:SetShown(drawing)
    self.rates:SetShown(drawing)
    self.draw:SetShown(drawing and not showing)
    self.poolButton:SetShown(drawing and not showing)
    if not drawing then
      self.pool:Hide()
      self.hint:Hide()
      if showing then self.show:Stop() end
      return
    end
    self.rates:SetRates(info.rates)
    self.draw:SetLabel(info.button)
    self.draw:SetOn(info.affordable, info.reason)
    self.pool:SetInfo(info)
    if not showing then
      local mm = self.machine
      if mm.tick ~= info.tick then mm:SetDial(info.tick) end
      -- After a pull Gizzik reacts to it (a 3-star, a duplicate), unless the dial is close to gold: that wins.
      local moment = (info.affordable and self.afterMoment) or nil
      if moment == "dupe" and info.ticks - info.tick <= 3 then moment = nil end
      mm:SetQuip((UI.Data.drawQuip(moment)))
    end
    local hint = (not showing) and UI.Data.crankHintDue() or false
    self.hint:SetShown(hint and not self.pool:IsShown())
    self.machine:SetHintGlow(hint)
  end

  -- Not enough Candles: the crank will not budge, Gizzik says so, and the Turn button's tooltip says why.
  function f:Refuse(why, fromButton)
    if not fromButton then W.Sound("error") end
    self.machine:SetQuip((UI.Data.drawQuip("broke")))
  end

  -- One pull: the core commits the draw, then the show plays over the machine. One show at a time.
  function f:Pull(how)
    if self.show:IsShown() or self.mode ~= "draw" then return end
    local res = UI.Data.draw()
    if not res then
      self.machine:SetCrank(0)
      self:Refuse(nil)
      self:Refresh()
      return
    end
    UI.Data.crankHintDone()
    self.afterMoment = nil
    self.pool:Hide()
    self.machine.locked = true
    self.machine:CancelDrag()
    self.machine:SetQuip((UI.Data.drawQuip("pull")))
    self.show:Play(res, how)
    self:Refresh()
  end

  -- "Back to the machine" (or Done): the show is seen; the dial moves to its new tick.
  function f:CloseShow()
    local res = self.show.res
    UI.Data.drawSeen()
    self.show:Stop()
    self.machine.locked = false
    self.afterMoment = res and ((res.rarity >= 3 and "star") or (res.duplicate and "dupe")) or nil
    self:Refresh()
  end

  -- One purchase: the core commits it, then the rows repaint (the header and the Team badge already have).
  function f:Buy(item)
    if not item or item.head then return end
    -- #74: recheck the current week at the purchase, even if the rows have not repainted yet.
    if self.mode == "quartermaster" then
      local ok, why = UI.Data.buyQuartermaster(item.key, item.week)
      self.quartermasterMessage:Say(ok and ("Bought " .. item.name .. ".") or why, ok and "good" or "bad")
      W.Sound(ok and "coin" or "error")
      self:Refresh()
      return
    end
    local ok = UI.Data.shopBuy(item.key)
    W.Sound(ok and "coin" or "error")
    self:Refresh()
  end

  return f
end

-- mode (optional): "draw", "shop" or "quartermaster". Without one the screen opens on the Candle tab it was left on (#82:
-- never on the Quartermaster, see hide). A draw whose show was cut short opens the Draw tab on its last frame.
local function show(f, mode)
  f.show:Stop()
  f.machine.locked = false
  f.pool:Hide()
  -- #74: allow the Quartermaster to be opened directly.
  if mode == "draw" or mode == "shop" or mode == "quartermaster" then f.mode = mode end
  f.quartermasterMessage:Clear()
  local pending = UI.Data.drawPending and UI.Data.drawPending() or nil
  if pending then
    f.mode = "draw"
    f.machine.locked = true
    f.show:Final(pending)
  end
  f:Refresh()
end

local function hide(f)
  -- #82: a player who once looked at the Quartermaster came back to draw and landed there. Leaving it goes back to Draw.
  if f.mode == "quartermaster" then f.mode = "draw" end
  -- #74: stop polling the stock while the screen is hidden.
  f:SetScript("OnUpdate", nil)
  -- The draw is already saved (and so is its result, until the player dismisses it): the show simply stops.
  f.show:Stop()
  f.machine.locked = false
  f.pool:Hide()
end

ns.Screens.recruit = { create = create, show = show, hide = hide }
