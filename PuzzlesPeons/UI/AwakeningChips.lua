local ADDON, ns = ...
-- Awakening chips (#5): small icons in a grid, each with its copy count in the corner and its own tooltip.
-- The Team detail panel shows a creature's awakenings with them; the Team header and Home's team panel
-- show the team's totals. When the list is longer than the grid, the last chip reads "+N" and its tooltip
-- names the rest.
--
--   local chips = W.AwakeningChips(parent, { size = 16, gap = 2, cols = 5, rows = 1, align = "RIGHT" })
--   chips:SetList(list)      -- list = { {key, n, name, icon, text, tipTitle?, tipBody?, locked?}, ... } (UI.Data);
--                            -- a locked awakening (#54) is greyed, dimmed and carries a small padlock
--   chips:UsedWidth()        -- width of the chips shown (0 with none)

local Theme = ns.Theme
local W = ns.Widgets
local UI = ns.UI

local function makeChip(parent, size)
  local c = CreateFrame("Frame", nil, parent)
  c:SetSize(size, size)
  c.bg = c:CreateTexture(nil, "BACKGROUND")
  c.bg:SetAllPoints()
  c.bg:SetColorTexture(0, 0, 0, 0.6)
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetPoint("TOPLEFT", 1, -1)
  c.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.count = c:CreateFontString(nil, "OVERLAY", Theme.fonts.number)
  c.count:SetPoint("BOTTOMRIGHT", 2, -2)
  c.count:SetJustifyH("RIGHT")
  c.more = W.Text(c, "small", nil, "text", "OVERLAY")
  c.more:SetPoint("CENTER", 0, 0)
  -- Locked (#54): the padlock the board's locked orbs wear (Media\Orbs\lock), on the chip's upper right.
  c.lock = c:CreateTexture(nil, "OVERLAY")
  local lockSize = math.max(8, math.floor(size * 0.6))
  c.lock:SetSize(lockSize, lockSize)
  c.lock:SetPoint("TOPRIGHT", 3, 3)
  if ns.OrbArt and ns.OrbArt.Media then c.lock:SetTexture(ns.OrbArt.Media("lock")) end
  c.lock:Hide()
  c:Hide()
  return c
end

local function tipFor(item)
  return function()
    return item.tipTitle or item.name, item.tipBody or item.text
  end
end

function W.AwakeningChips(parent, opts)
  opts = opts or {}
  local size, gap = opts.size or 16, opts.gap or 2
  local cols, rows = opts.cols or 5, opts.rows or 1
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(cols * size + (cols - 1) * gap, rows * size + (rows - 1) * gap)
  f.chips = {}
  f.shown = 0

  local function place(c, i)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    c:ClearAllPoints()
    if opts.align == "RIGHT" then
      c:SetPoint("TOPRIGHT", -(col * (size + gap)), -(row * (size + gap)))
    else
      c:SetPoint("TOPLEFT", col * (size + gap), -(row * (size + gap)))
    end
  end

  -- Shows the list. The grid's columns can be narrowed for this call (maxCols), for a row that has less room.
  function f:SetList(list, maxCols)
    list = list or {}
    local useCols = math.max(1, math.min(cols, maxCols or cols))
    local cap = useCols * rows
    local n = #list
    local showN = math.min(n, cap)
    for i = 1, cap do
      local c = self.chips[i]
      if not c then
        c = makeChip(self, size)
        self.chips[i] = c
      end
    end
    local saveCols = cols
    cols = useCols
    for i, c in ipairs(self.chips) do
      if i <= showN then
        place(c, i)
        local item = list[i]
        local overflow = (i == cap and n > cap)
        if overflow then
          c.icon:Hide()
          c.lock:Hide()
          c.count:SetText("")
          c.more:SetText("+" .. ns.Util.fmtInt(n - cap + 1))
          local rest = {}
          for k = cap, n do
            local it = list[k]
            rest[#rest + 1] = "|T" .. (it.icon or "") .. ":14:14|t " .. (it.name or it.key) ..
              ((it.n or 1) > 1 and (" x" .. ns.Util.fmtInt(it.n)) or "") .. (it.locked and " (locked)" or "") ..
              ((it.line and it.line ~= "") and (": " .. it.line) or "")
          end
          W.Tooltip.Attach(c, "More awakenings", rest)
        else
          c.icon:Show()
          c.icon:SetTexture(item.icon)
          c.icon:SetDesaturated(item.locked and true or false)
          c.icon:SetAlpha(item.locked and 0.45 or 1)
          c.lock:SetShown(item.locked and true or false)
          c.more:SetText("")
          c.count:SetText((item.n or 1) > 1 and ns.Util.fmtInt(item.n) or "")
          W.Tooltip.Attach(c, tipFor(item))
        end
        c:Show()
      else
        c:Hide()
      end
    end
    cols = saveCols
    self.shown = showN
    self.usedCols = math.min(showN, useCols)
    -- The frame is as wide as the chips it shows, so what it covers is what it draws.
    self:SetWidth(math.max(1, self:UsedWidth()))
    self:SetShown(showN > 0)
  end

  function f:UsedWidth()
    local k = self.usedCols or 0
    if k <= 0 then return 0 end
    return k * size + (k - 1) * gap
  end

  return f
end
