local ADDON, ns = ...
-- Recruit > Draw (#55): "Pool and rates", a panel over the machine with today's pool, a row per creature with its
-- rate and what the player owns, and the luck dial's rule in words. The list is the core's pool (Draws.pool), so the
-- odds shown are the odds rolled.
--
--   local p = R.CreatePool(screen, w, h)   -- p.list (W.ScrollList), p.pity, p.poolLine, p.locked, p.close; p:SetInfo(info)
local W = ns.Widgets
local Theme = ns.Theme
local R = ns.RecruitUI
local G = Theme.GRID
local LINE = Theme.LINE
local fmtInt = ns.Util.fmtInt

local ROW_H, ROW_GAP = 34, 2
local LIST_ROWS = 11

-- A pool row: card, name and stars, what the player owns, the rate.
local function createRow(parent, w)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(w, ROW_H)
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
    -- A draw offer is a preview (#54): a new recruit's awakenings start locked.
    self.card:SetCreature({ key = item.key, awoken = 0 })
    self.name:SetText(item.name)
    Theme.SetColor(self.name, item.rarity >= 3 and "goldBright" or "text")
    self.rate:SetText(item.rate)
    self.owned:SetText(item.owned or "")
  end
  return row
end

function R.CreatePool(screen, w, h)
  local p = W.Panel(screen, "leather")
  p:SetSize(w, h)
  p:EnableMouse(true)   -- nothing under the panel takes a click
  p:Hide()
  local inner = w - G * 2

  p.title = W.Text(p, "normal", "Pool and rates", "gold")
  p.title:SetPoint("TOPLEFT", G + 2, -G - 2)
  p.close = W.Button(p, {
    text = "Close", width = 70, height = 22, font = "small",
    tooltip = "Close", tooltipBody = "Back to the machine.",
    onClick = function() p:Hide() end,
  })
  p.close:SetPoint("TOPRIGHT", -G + 2, -G + 2)
  p.pity = W.TextBlock(p, "small", inner - 4, LINE, "goldBright")
  p.pity:SetPoint("TOPLEFT", G + 2, -G - 22)
  p.poolLine = W.Text(p, "small", nil, "dim")
  p.poolLine:SetPoint("TOPLEFT", G + 2, -G - 22 - LINE - 2)
  p.poolLine:SetJustifyH("LEFT")
  -- What a pull gives, and what a copy of an owned creature does instead.
  p.note = W.TextBlock(p, "small", inner - 4, LINE * 2, "text")
  p.note:SetPoint("TOPLEFT", G + 2, -G - 22 - (LINE + 2) * 2)
  -- #106: the roll prefers creatures the player does not own; the rows show those odds (an owned one is 0%).
  p.note:SetText("A pull picks a creature you do not own while its rarity has one. A copy raises skill, or pays a material at full skill.")

  -- #106: what is not in the pool yet, one line under the note (hidden once every creature is in).
  p.locked = W.Text(p, "small", nil, "dim")
  p.locked:SetPoint("TOPLEFT", G + 2, -G - 22 - (LINE + 2) * 2 - LINE * 2 - 2)
  p.locked:SetJustifyH("LEFT")

  local listH = LIST_ROWS * ROW_H + (LIST_ROWS - 1) * ROW_GAP
  p.list = W.ScrollList(p, {
    width = inner, height = listH, rowHeight = ROW_H, gap = ROW_GAP, columns = 1, colWidth = inner - 10,
    create = function(listParent) return createRow(listParent, inner - 10) end,
    update = function(row, item) row:SetItem(item) end,
  })
  p.list:SetPoint("BOTTOMLEFT", G, G)

  function p:SetInfo(info)
    self.pity:SetText(info.pity)
    self.poolLine:SetText(info.poolLine)
    self.locked:SetText(info.lockedLine or "")
    self.locked:SetShown(info.lockedLine ~= nil)
    self.list:SetItems(info.rows)
  end

  return p
end
