local ADDON, ns = ...
-- The Team screen's collection toolbar: five colour filters (one at a time; a second click on the lit one
-- shows everything again) and a sort button that steps through UI.Data.COLLECTION_SORTS. Both choices are
-- settings (collectionFilter, collectionSort), so the collection opens the way it was left.
--
--   local bar = W.CollectionBar(parent, onChange)   -- onChange() after either choice changes
--   bar:Refresh()                                   -- repaint from the settings

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI

local CHIP, CHIP_GAP = 18, 3
local SORT_W = 96

local function sortIndex(key)
  for i, s in ipairs(UI.Data.COLLECTION_SORTS) do
    if s.key == key then return i end
  end
  return 1
end

local function attrName(attr)
  local info = ns.Orbs and ns.Orbs.info and ns.Orbs.info[attr]
  return info and info.name or attr
end

function W.CollectionBar(parent, onChange)
  local D = UI.Data
  local bar = CreateFrame("Frame", nil, parent)
  local n = #D.COLLECTION_FILTERS
  bar:SetSize(n * (CHIP + CHIP_GAP) + 4 + SORT_W, CHIP + 2)

  local function changed()
    bar:Refresh()
    if onChange then W.Safe(onChange) end
  end

  bar.chips = {}
  for i, attr in ipairs(D.COLLECTION_FILTERS) do
    local chip = CreateFrame("Button", nil, bar)
    chip:SetSize(CHIP, CHIP)
    chip:SetPoint("LEFT", (i - 1) * (CHIP + CHIP_GAP), 0)
    chip.glow = chip:CreateTexture(nil, "BACKGROUND")
    chip.glow:SetPoint("CENTER")
    chip.glow:SetSize(CHIP + 12, CHIP + 12)
    chip.glow:SetTexture(ns.OrbArt.Media("glow"))
    chip.glow:SetBlendMode("ADD")
    chip.glow:SetVertexColor(ns.OrbArt.Glow(attr))
    chip.orb = chip:CreateTexture(nil, "ARTWORK")
    chip.orb:SetAllPoints()
    ns.OrbArt.Apply(chip.orb, attr)
    chip.attr = attr
    chip:SetScript("OnClick", function(self)
      W.Sound("click")
      local cur = D.setting("collectionFilter")
      D.setSetting("collectionFilter", cur == self.attr and "all" or self.attr)
      changed()
      self:GetScript("OnEnter")(self)
    end)
    chip:SetScript("OnEnter", function(self)
      local name = attrName(self.attr)
      if D.setting("collectionFilter") == self.attr then
        W.Tooltip.Show(self, name .. " only", "Click to show every creature again.")
      else
        W.Tooltip.Show(self, "Show " .. name .. " only",
          "Creatures with " .. name .. " as their first or second colour.")
      end
    end)
    chip:SetScript("OnLeave", function() W.Tooltip.Hide() end)
    bar.chips[i] = chip
  end

  bar.sort = W.Button(bar, {
    text = "Sort: Rarity", width = SORT_W, height = CHIP + 2, font = "small", style = "quiet",
    onClick = function(self)
      local i = sortIndex(D.setting("collectionSort")) % #D.COLLECTION_SORTS + 1
      D.setSetting("collectionSort", D.COLLECTION_SORTS[i].key)
      changed()
      if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
    end,
  })
  bar.sort:SetPoint("RIGHT", 0, 0)

  function bar:Refresh()
    local filter = D.setting("collectionFilter")
    local any = filter ~= "all"
    for _, chip in ipairs(self.chips) do
      local on = chip.attr == filter
      chip.glow:SetAlpha(on and 0.9 or 0)
      chip.orb:SetAlpha((on or not any) and 1 or 0.4)
      chip:SetSize(on and CHIP + 2 or CHIP, on and CHIP + 2 or CHIP)
    end
    local s = D.COLLECTION_SORTS[sortIndex(D.setting("collectionSort"))]
    self.sort:SetLabel("Sort: " .. s.label)
    local nextS = D.COLLECTION_SORTS[sortIndex(s.key) % #D.COLLECTION_SORTS + 1]
    self.sort:SetTip("Sort: " .. s.label, s.tip .. " Click to sort by " .. nextS.label .. ".")
  end

  bar:Refresh()
  return bar
end
