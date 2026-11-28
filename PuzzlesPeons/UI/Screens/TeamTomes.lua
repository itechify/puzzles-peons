local ADDON, ns = ...
-- Tomes of Knowledge (#87): the panel Team's Upgrades opens to feed XP fodder to the selected creature, bench creatures
-- included, and to scribe Minor Tomes from spare essences. It reads UI.Data.tomes(uid) and commits through
-- UI.Data.feedTomes / scribeTome; nothing here changes game state.
local W, D, Theme = ns.Widgets, ns.UI.Data, ns.Theme
local fmt = ns.Util.fmtThousands
ns.TomesUI = {}

local function quoteTip(row, quote, label)
  if not quote then return row.reason end
  local line = "+" .. fmt(quote.xp) .. " XP"
  if quote.levels > 0 then line = line .. ", level " .. fmt(quote.from) .. " to " .. fmt(quote.to) end
  local lines = { label .. " " .. row.name .. ": " .. line .. "." }
  if quote.wasted > 0 then lines[#lines + 1] = { fmt(quote.wasted) .. " XP would pass its cap and be lost.", "dim" } end
  return lines
end

function ns.TomesUI.create(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetAllPoints(parent)
  f:SetFrameLevel(parent:GetFrameLevel() + 30)
  local shade = f:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints(); Theme.SetColor(shade, "shade")
  local box = W.Panel(f, "leather")
  box:SetSize(372, 392); box:SetPoint("CENTER", 0, 18); box:EnableMouse(true)
  local function text(font, y, height, color, width)
    local t = W.TextBlock(box, font, width or 340, height, color or "text")
    t:SetPoint("TOPLEFT", 16, y); return t
  end
  f.title = W.Text(box, "header", "Tomes of Knowledge", "gold")
  f.title:SetPoint("TOPLEFT", 16, -16)
  f.summary = text("small", -42, 28)
  local function blocked(_, why) if why then f.message:Say(why) end end
  -- #102: at the cap, a button that turns the panel to a bench creature that can still use the tomes.
  f.bench = W.Button(box, { text = "Feed a bench creature", width = 150, height = 22, font = "small",
    onClick = function() f:Bench() end })
  f.bench:SetPoint("TOPRIGHT", -14, -14)
  f.bench:Hide()

  f.rows = {}
  for i = 1, 3 do
    local row = W.Panel(box, "inset")
    row:SetSize(340, 42)
    row:SetPoint("TOPLEFT", 16, -76 - (i - 1) * 46)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28); row.icon:SetPoint("LEFT", 6, 0)
    row.name = W.Text(row, "normal", nil, "text")
    row.name:SetPoint("TOPLEFT", 42, -5)
    row.detail = W.Text(row, "small", nil, "dim")
    row.detail:SetPoint("BOTTOMLEFT", 42, 5)
    row.feedAll = W.Button(row, { text = "Feed max", width = 68, height = 24, font = "small", onBlocked = blocked,
      onClick = function() f:Feed(row.key, nil) end })
    row.feedAll:SetPoint("RIGHT", -6, 0)
    row.feedOne = W.Button(row, { text = "Feed 1", width = 58, height = 24, font = "small", onBlocked = blocked,
      onClick = function() f:Feed(row.key, 1) end })
    row.feedOne:SetPoint("RIGHT", row.feedAll, "LEFT", -4, 0)
    f.rows[i] = row
  end

  -- The Scribe: spare materials into Minor Tomes, a few a week.
  f.scribeTitle = W.Text(box, "highlight", "The Scribe", "gold")
  f.scribeTitle:SetPoint("TOPLEFT", 16, -226)
  f.scribeText = text("small", -244, 28, "dim")
  f.scribeOne = W.Button(box, { text = "Scribe 1", width = 78, height = 24, font = "small", onBlocked = blocked,
    onClick = function() f:Scribe(1) end })
  f.scribeOne:SetPoint("TOPLEFT", 16, -280)
  f.scribeAll = W.Button(box, { text = "Scribe max", width = 88, height = 24, font = "small", onBlocked = blocked,
    onClick = function() f:Scribe(nil) end })
  f.scribeAll:SetPoint("LEFT", f.scribeOne, "RIGHT", 6, 0)

  f.message = W.Message(box, 340)
  f.message:SetPoint("TOPLEFT", 16, -314)
  f.done = W.Button(box, { text = "Done", width = 100, height = 26, font = "small", onClick = function() f:Close() end })
  f.done:SetPoint("BOTTOM", 0, 12)

  function f:Feed(key, count)
    local ev, why = D.feedTomes(self.uid, key, count)
    if ev then
      self.message:Say(D.tomeFeedText(ev), "good")
      W.Sound("coin")
    else
      self.message:Say(why)
      W.Sound("error")
    end
    parent:Refresh(); self:Refresh()
  end

  function f:Bench()
    local pick = self.benchPick
    if not (pick and D.entry(pick.uid)) then return end
    W.Sound("tab")
    self:Open(pick.uid)
    self.message:Say("Now feeding " .. pick.name .. ", level " .. fmt(pick.level) .. ".", "good")
  end

  function f:Scribe(count)
    local ev, why = D.scribeTome(count)
    if ev then
      self.message:Say("Scribed " .. fmt(ev.count) .. (ev.count == 1 and " Minor Tome." or " Minor Tomes."), "good")
      W.Sound("coin")
    else
      self.message:Say(why)
      W.Sound("error")
    end
    parent:Refresh(); self:Refresh()
  end

  function f:Refresh()
    local v = D.tomes(self.uid)
    if not v then self:Hide(); return end
    self.summary:SetText(v.name .. "   Level " .. fmt(v.level) .. " / " .. fmt(v.cap) .. "\n" ..
      (v.atCap and "At its level cap. A limit break opens more room." or ("Room for " .. fmt(v.toCap) .. " XP before its cap.")))
    self.benchPick = v.bench
    self.bench:SetShown(v.bench ~= nil)
    if v.bench then
      self.bench:SetTip("Feed a bench creature", { v.bench.name .. " is level " .. fmt(v.bench.level) .. " of " .. fmt(v.bench.cap) ..
        " and has room for " .. fmt(v.bench.toCap) .. " XP.", { "Opens this panel on it, so you can feed it the tomes.", "dim" } })
    end
    for i, r in ipairs(self.rows) do
      local row = v.rows[i]
      r.key = row.key
      r.icon:SetTexture(row.icon)
      r.name:SetText(row.name)
      r.detail:SetText(fmt(row.xp) .. " XP   |   " .. fmt(row.held) .. " held")
      r.feedOne:SetOn(row.can, row.reason)
      r.feedOne:SetTip("Feed 1", quoteTip(row, row.one, "Feed 1"))
      r.feedAll:SetOn(row.can, row.reason)
      local n = row.all and row.all.count or 0
      r.feedAll:SetTip("Feed max", quoteTip(row, row.all, "Feed " .. fmt(n)))
    end
    local s = v.scribe
    if s then
      self.scribeText:SetText(fmt(s.cost) .. " of the material you hold most make a Minor Tome.\n" ..
        (s.open and (fmt(s.left) .. " of " .. fmt(s.weekly) .. " left this week.  " ..
          (s.essenceName and (s.essenceName .. ": " .. fmt(s.have) .. ".") or "No materials yet.")) or ("Opens at Adventurer Rank " .. fmt(ns.Tomes.OPEN_RANK) .. ".")))
      self.scribeOne:SetOn(s.can, s.reason)
      self.scribeOne:SetTip("Scribe 1", s.reason or ("Spends " .. fmt(s.cost) .. " " .. (s.essenceName or "materials") .. " for one Minor Tome."))
      self.scribeAll:SetOn(s.can, s.reason)
      self.scribeAll:SetTip("Scribe max", s.reason or ("Makes up to " .. fmt(s.max) .. " this week."))
    end
  end

  -- Back to the Upgrades panel this one was opened from.
  function f:Close()
    self:Hide()
    if parent.upgradePanel and self.uid and not parent.upgradePanel:IsShown() then parent.upgradePanel:Open(self.uid) end
  end

  function f:Open(uid)
    self.uid = uid
    self.message:Clear()
    self:Refresh()
    if D.entry(uid) then self:Show() end
  end

  f:SetScript("OnClick", function() f:Close() end)
  ns.UI.PushOverlay(function() f:Close() end, f) -- Esc closes it first (MainFrame's overlay stack)
  f:Hide()
  return f
end
