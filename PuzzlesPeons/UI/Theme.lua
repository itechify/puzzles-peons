local ADDON, ns = ...
-- Shared look: colours, fonts, backdrops. Owned by the shell UI; other UI files only read it.

local Theme = {}
ns.Theme = Theme

Theme.MEDIA = "Interface\\AddOns\\PuzzlesPeons\\Media\\"

Theme.colors = {
  gold = { 1.00, 0.82, 0.00 },
  text = { 0.95, 0.92, 0.85 },
  dim = { 0.62, 0.58, 0.50 },
  good = { 0.35, 0.95, 0.40 },
  bad = { 1.00, 0.30, 0.25 },
  hp = { 0.20, 0.80, 0.25 },
  hpLow = { 0.90, 0.25, 0.15 },
  panel = { 0.06, 0.05, 0.04, 0.94 },
  panelLight = { 0.14, 0.12, 0.09, 0.92 },
  border = { 0.55, 0.45, 0.28, 1 },
}

-- Font objects that exist in every modern client.
Theme.fonts = {
  title = "GameFontNormalHuge",
  header = "GameFontNormalLarge",
  normal = "GameFontNormal",
  highlight = "GameFontHighlight",
  small = "GameFontHighlightSmall",
  number = "NumberFontNormal",
  disabled = "GameFontDisable",
}

Theme.backdrops = {
  window = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
  },
  panel = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  },
}

-- Applies a named backdrop to a frame created with "BackdropTemplate".
function Theme.ApplyBackdrop(frame, style, bg, border)
  local def = Theme.backdrops[style or "panel"]
  if not frame.SetBackdrop then return end
  frame:SetBackdrop(def)
  local c = bg or (style == "window" and { 1, 1, 1, 1 } or Theme.colors.panel)
  frame:SetBackdropColor(c[1], c[2], c[3], c[4] or 1)
  local b = border or (style == "window" and { 1, 1, 1, 1 } or Theme.colors.border)
  frame:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 1)
end

function Theme.SetColor(region, key)
  local c = Theme.colors[key] or key
  if region.SetTextColor then region:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  elseif region.SetVertexColor then region:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
end
