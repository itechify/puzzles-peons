local ADDON, ns = ...
-- Latent awakenings (#34): the panel the Team detail's slot strip opens. The creature's slots on top (a filled
-- slot gives its token back on a click), the player's tokens below (a click puts one in). Built like
-- TeamUpgrades.lua: a shade over the Team screen and a box; every change goes through ns.Game and the panel
-- repaints from UI.Data.
local W, D, Theme = ns.Widgets, ns.UI.Data, ns.Theme
local fmt = ns.Util.fmtInt
ns.LatentsUI = {}

local SLOT, SLOT_GAP = 34, 4        -- one latent slot (a killer takes two side by side)
local TOKEN, TOKEN_GAP = 34, 6     -- a token's icon; its cell is TOKEN_W wide so the label under it fits ("Elemental")
local TOKEN_W, TOKEN_H = 50, 48
local KINDS = { { "stat", "Stat tokens: one slot each" }, { "resist", "Resist tokens: one slot each" },
                { "killer", "Killer tokens: two slots each" } }
local GROUP_Y, GROUP_H = -158, 70   -- a kind's title line, then its row of tokens and their labels

local function iconButton(parent, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(0, 0, 0, 0.55)
  b.edge = b:CreateTexture(nil, "BORDER")
  b.edge:SetPoint("TOPLEFT", -1, 1)
  b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  Theme.SetColor(b.edge, "border")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.count = b:CreateFontString(nil, "OVERLAY", Theme.fonts.number)
  b.count:SetPoint("BOTTOMRIGHT", 0, 1)
  b.count:SetJustifyH("RIGHT")
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.12)
  return b
end

function ns.LatentsUI.create(parent)
  local f = CreateFrame("Button", nil, parent)
  f:SetAllPoints(parent)
  f:SetFrameLevel(parent:GetFrameLevel() + 20)
  local shade = f:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints(); Theme.SetColor(shade, "shade")
  local box = W.Panel(f, "leather")
  box:SetSize(372, 444); box:SetPoint("CENTER", 0, 18); box:EnableMouse(true)
  f.box = box
  local function text(font, y, height, color)
    local t = W.TextBlock(box, font, 340, height, color or "text")
    t:SetPoint("TOPLEFT", 16, y); return t
  end
  f.title = text("header", -16, 22, "gold")
  f.summary = text("small", -42, 28)
  f.slotsTitle = text("highlight", -72, 18)
  local maxSlots, kinds = D.latentLimits()
  f.slots = {}
  for i = 1, maxSlots do
    local s = iconButton(box, SLOT)
    s:SetPoint("TOPLEFT", 16 + (i - 1) * (SLOT + SLOT_GAP), -94)
    s:SetScript("OnClick", function(self) if self.index then f:Remove(self.index) end end)
    f.slots[i] = s
  end
  f.tokensTitle = text("highlight", -140, 18)
  f.tokensTitle:SetText("Your tokens")
  -- Each kind on its own row with a title; a token shows its short label under the icon (#53).
  f.groups = {}
  for g, kind in ipairs(KINDS) do
    local title = text("small", GROUP_Y - (g - 1) * GROUP_H, 14, "dim")
    title:SetText(kind[2])
    f.groups[g] = { kind = kind[1], title = title }
  end
  f.tokens = {}
  for i = 1, kinds do
    local t = iconButton(box, TOKEN)
    t.label = W.Text(t, "small", nil, "text")
    t.label:SetPoint("TOP", t, "BOTTOM", 0, -1)
    t.label:SetWidth(TOKEN_W + 4)
    t.label:SetJustifyH("CENTER")
    if t.label.SetWordWrap then t.label:SetWordWrap(false) end
    t:SetScript("OnClick", function(self) f:Add(self.key, self.reason) end)
    f.tokens[i] = t
  end
  -- No tokens at all: where they come from, instead of thirteen grey squares.
  f.emptyTokens = text("small", GROUP_Y, 56)
  f.emptyTokens:SetText("No tokens yet. Win a dungeon you have cleared before: each floor has a 10% chance to drop one. The shop sells the one-slot kinds for Candles.")
  f.message = W.Message(box, 340); f.message:SetPoint("TOPLEFT", 16, -374)
  f.done = W.Button(box, { text = "Done", width = 100, height = 26, font = "small", onClick = function() f:Hide() end })
  f.done:SetPoint("BOTTOM", 0, 12)

  function f:Add(key, reason)
    if reason then self.message:Say(reason) return end
    local ok, why = D.game("addLatent", self.uid, key)
    if ok then self.message:Say("Token added.", "good") else self.message:Say(D.latentReason(why)) end
    parent:Refresh(); self:Refresh()
  end
  function f:Remove(index)
    local ok, why = D.game("removeLatent", self.uid, index)
    if ok then self.message:Say("Token back in your bag.", "good") else self.message:Say(D.latentReason(why)) end
    parent:Refresh(); self:Refresh()
  end

  function f:Refresh()
    local v = D.latents(self.uid)
    if not v then self:Hide() return end
    self.title:SetText("Latent slots: " .. v.name)
    -- #110: lead with how a token goes in; taking one back comes second, once a slot is filled.
    local how
    if v.inRun then how = "Not during a run."
    elseif v.used >= v.slots then how = "Every slot is full. Click a filled slot to take its token back."
    elseif v.used > 0 then how = "Click a token to put it in a slot. Click a filled slot to take its token back."
    else how = "Click a token to put it in a slot." end
    self.summary:SetText(how)
    self.slotsTitle:SetText("Slots: " .. fmt(v.used) .. " of " .. fmt(v.slots) .. " filled")
    -- Filled slots first (a killer is two wide), then the empty ones, then nothing past the creature's slots.
    local cell, si = 1, 1
    local filled = v.filled
    for _, s in ipairs(self.slots) do s:Hide(); s.index = nil end
    for _, it in ipairs(filled) do
      local s = self.slots[si]
      if not s or cell > v.slots then break end
      s:ClearAllPoints()
      s:SetPoint("TOPLEFT", 16 + (cell - 1) * (SLOT + SLOT_GAP), -94)
      s:SetSize(SLOT * it.size + SLOT_GAP * (it.size - 1), SLOT)
      s.icon:SetTexture(it.icon); s.icon:Show(); s.icon:SetDesaturated(false); s.icon:SetAlpha(1)
      s.count:SetText("")
      s.index = it.index
      W.Tooltip.Attach(s, it.name, { it.text, { v.inRun and "Not during a run." or "Click to take the token back.", "dim" } })
      s:Show()
      cell, si = cell + it.size, si + 1
    end
    for c = cell, v.slots do
      local s = self.slots[si]
      if not s then break end
      s:ClearAllPoints()
      s:SetPoint("TOPLEFT", 16 + (c - 1) * (SLOT + SLOT_GAP), -94)
      s:SetSize(SLOT, SLOT)
      s.icon:Hide(); s.count:SetText("")
      W.Tooltip.Attach(s, "Empty slot", "Click a token below to put it here.")
      s:Show()
      si = si + 1
    end
    -- The tokens by kind, each row under its title; with no token at all the rows give way to the empty state.
    local none = (v.tokenCount or 0) <= 0
    self.emptyTokens:SetShown(none)
    for _, g in ipairs(self.groups) do g.title:SetShown(not none) end
    local at = {}
    for i, t in ipairs(self.tokens) do
      local it = v.tokens[i]
      local g = nil
      for gi, group in ipairs(self.groups) do if it and group.kind == it.kind then g = gi end end
      if it and g and not none then
        at[g] = (at[g] or 0) + 1
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", 16 + (at[g] - 1) * (TOKEN_W + TOKEN_GAP) + math.floor((TOKEN_W - TOKEN) / 2), GROUP_Y - (g - 1) * GROUP_H - 15)
        t.key = it.key
        t.icon:SetTexture(it.icon)
        -- #110: a token that can't go in now (none held, no room, a run) is greyed; its tooltip and a click say why.
        local fits = it.can and it.have > 0
        t.icon:SetDesaturated(not fits)
        t.icon:SetAlpha(fits and 1 or 0.45)
        t.count:SetText(it.have > 0 and fmt(it.have) or "")
        t.label:SetText(it.short)
        Theme.SetColor(t.label, fits and "text" or "dim")
        t.reason = it.reason
        local body = { it.text, "You have " .. fmt(it.have) .. "." }
        if it.size > 1 then body[#body + 1] = { "Takes " .. fmt(it.size) .. " slots.", "dim" } end
        body[#body + 1] = it.reason and { it.reason, "bad" } or { "Click to put one in.", "good" }
        W.Tooltip.Attach(t, it.name, body)
        t:Show()
      else
        t:Hide()
      end
    end
  end

  function f:Open(uid) self.uid = uid; self.message:Clear(); self:Refresh(); if D.entry(uid) then self:Show() end end
  f:SetScript("OnClick", function() f:Hide() end)
  ns.UI.PushOverlay(function() f:Hide() end, f) -- Esc closes it first (MainFrame's overlay stack)
  f:Hide(); return f
end
