local ADDON, ns = ...
local W, Theme, D = ns.Widgets, ns.Theme, ns.UI.Data
local fmt = ns.Util.fmtInt

-- A list row: a creature in an inset box, or (#110) the "Kept (N)" line between the copies that can go and the rest.
local function createRow(panel, parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(326, 40)
  local box = W.Panel(row, "inset")
  box:SetAllPoints()
  row.box = box
  row.icon = box:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(28, 28)
  row.icon:SetPoint("LEFT", 6, 0)
  row.name = W.Text(box, "normal", nil, "text")
  row.name:SetPoint("TOPLEFT", 42, -4)
  row.detail = W.Text(box, "small", nil, "dim")
  row.detail:SetPoint("BOTTOMLEFT", 42, 4)
  row.action = W.Button(box, { width = 65, height = 24, font = "small", style = "quiet",
    onClick = function() panel:Pick(row.item) end })
  row.action:SetPoint("RIGHT", -6, 0)
  row.head = W.Text(row, "highlight", nil, "gold")
  row.head:SetPoint("BOTTOMLEFT", 2, 6)
  return row
end

function ns.Screens.teamRelease(parent)
  local panel = CreateFrame("Button", nil, parent)
  panel:SetAllPoints(parent)
  panel:SetFrameLevel(parent:GetFrameLevel() + 20)
  local shade = panel:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints()
  Theme.SetColor(shade, "shade")
  local box = W.Panel(panel, "leather")
  box:SetSize(368, 474)
  box:SetPoint("CENTER", 0, 18)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")

  local title = W.Text(box, "header", "Release creatures", "gold")
  title:SetPoint("TOPLEFT", 16, -14)
  panel.balance = W.Text(box, "small", nil, "goldBright")
  panel.balance:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)

  panel.bulkButton = W.Button(box, { text = "Bulk release", width = 101, height = 24, font = "small",
    onClick = function()
      panel.bulk = not panel.bulk
      panel.uids = {}
      panel:Refresh()
    end })
  panel.bulkButton:SetPoint("TOPRIGHT", -16, -17)

  panel.help = W.Text(box, "small", nil, "dim")
  panel.help:SetPoint("TOPLEFT", 16, -63)
  panel.list = W.ScrollList(box, { width = 336, height = 292, rowHeight = 40, gap = 2, colWidth = 326,
    create = function(list) return createRow(panel, list) end,
    update = function(row, item)
      row.item = item
      row.box:SetShown(not item.head)
      row.head:SetShown(item.head ~= nil)
      if item.head then row.head:SetText(item.head) return end
      row.icon:SetTexture(item.icon)
      row.name:SetText(item.name)
      row.detail:SetText(item.detail)
      Theme.SetColor(row.detail, item.reason and "dim" or "gold")
      row.action:SetLabel(item.reason and "Kept" or
        (panel.bulk and (item.selected and "Undo" or "Select") or "Release"))
      row.action:SetOn(not item.reason, item.reason)
    end })
  panel.list:SetPoint("TOPLEFT", 16, -83)
  -- Nothing to release: one line instead of a list of rows that all read "Kept" (#110).
  panel.empty = W.TextBlock(box, "normal", 336, 44, "text")
  panel.empty:SetPoint("TOPLEFT", 16, -86)
  panel.empty:SetText("No spare copies yet. Duplicates from draws and drops show here.")
  panel.empty:Hide()

  panel.message = W.Message(box, 336)
  panel.message:SetPoint("TOPLEFT", 16, -405)
  panel.total = W.Text(box, "small", nil, "goldBright")
  panel.total:SetPoint("TOPLEFT", 16, -383)
  local done = W.Button(box, { text = "Done", width = 96, height = 28,
    onClick = function() panel:Hide() end })
  done:SetPoint("BOTTOMLEFT", 16, 14)
  panel.release = W.Button(box, { text = "Review release", width = 145, height = 28, style = "primary",
    onClick = function() panel:Confirm(panel.uids) end })
  panel.release:SetPoint("BOTTOMRIGHT", -16, 14)

  function panel:Refresh()
    local rows, offer, balance, kept = D.releaseOptions(self.uids)
    if #self.uids > 0 and not offer then self.uids = {} end
    kept = kept or 0
    local spare = #rows - kept
    -- The copies that can go, then a "Kept (N)" line over the rest.
    if spare > 0 and kept > 0 then table.insert(rows, spare + 1, { head = "Kept (" .. fmt(kept) .. ")" }) end
    if spare <= 0 then self.bulk, self.uids = false, {} end
    self.empty:SetShown(spare <= 0)
    self.list:SetShown(spare > 0)
    self.help:SetShown(spare > 0)
    self.bulkButton:SetShown(spare > 0)
    self.balance:SetText(D.commendationAmount(balance))
    self.bulkButton:SetLabel(self.bulk and "Single release" or "Bulk release")
    self.help:SetText(self.bulk and "Select the copies you want to release." or "Release a spare copy for gold and Commendations.")
    self.total:SetText(offer and (fmt(offer.count) .. " selected  |  " .. D.releaseRewards(offer)) or "")
    self.release:SetShown(self.bulk)
    self.release:SetOn(offer ~= nil, D.commendationReason("releaseSelection"))
    self.list:SetItems(rows)
  end

  function panel:Open(uid)
    self.bulk, self.uids = false, {}
    self.message:Clear()
    self:Refresh()
    self.list:ScrollTo(0)
    -- The opened creature's row comes into view only when it can be released: a kept one is below the line anyway.
    for i, item in ipairs(self.list.items) do
      if item.uid == uid and not item.reason then self.list:ScrollTo(i - 1) break end
    end
    self:Show()
  end

  function panel:Pick(item)
    if not item or item.head or item.reason then return end
    if not self.bulk then self:Confirm({ item.uid }, item.name) return end
    if item.selected then
      for i, uid in ipairs(self.uids) do
        if uid == item.uid then table.remove(self.uids, i) break end
      end
    else
      self.uids[#self.uids + 1] = item.uid
    end
    self.message:Clear()
    self:Refresh()
  end

  function panel:Confirm(uids, name)
    local _, offer = D.releaseOptions(uids)
    if not offer then self:Refresh() return end
    W.Confirm({
      title = "Release " .. (name and "this creature?" or (fmt(offer.count) .. " creatures?")),
      text = (name and (name .. "\n") or "") .. D.releaseRewards(offer) .. ".\nReleased creatures are gone for good.",
      acceptText = "Release", danger = true,
      onAccept = function()
        local result, why = D.releaseCreatures(uids)
        if result then
          self.uids = {}
          self.message:Say("Received " .. D.releaseRewards(result) .. ".", "good")
          parent:Refresh()
          W.Sound("coin")
        else
          self.message:Say(why)
          W.Sound("error")
        end
        self:Refresh()
      end,
    })
  end

  panel:SetScript("OnClick", function() panel:Hide() end)
  ns.UI.PushOverlay(function() panel:Hide() end, panel) -- Esc closes it first (MainFrame's overlay stack)
  panel:Hide()
  return panel
end
