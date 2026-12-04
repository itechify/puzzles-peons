local ADDON, ns = ...
-- 1.0 (#121): the problem report (/pp report) and the error log.
--   ns.ErrorLog(err)   Widgets.Safe calls it with every error it catches. It keeps the last MAX_ERRORS (repeats of the
--                      same message count up instead of crowding out the rest) and, once a session, says so in a strip
--                      along the top of the window (shown for a few seconds of the window being open; it never takes
--                      a click).
--   ns.ReportUI.Show() opens the window with the report panel on top: a read-only, selectable text box the player
--                      copies with Ctrl+C. ReportUI.Hide(), ReportUI.IsShown(), ReportUI.Text() (the report itself).
-- Where the errors live: PuzzlesPeonsDB.errors = { { at, msg, count }, ... } for a loaded game. While the save could
-- not be loaded (ns.loadError) nothing is written into it: the errors stay in memory for this session only.
local UI = ns.UI
local W = ns.Widgets
local Theme = ns.Theme
local R = ns.ReportUI or {}
ns.ReportUI = R

local MAX_ERRORS = 5
local MAX_MSG = 400
R.MAX_ERRORS = MAX_ERRORS
R.NOTICE = "Something went wrong. /pp report has the details."
R.HEADING = "Copy this and send it with a short note on what you were doing."

local session = {}      -- the errors while there is no loaded game to keep them in
local noticed = false   -- once a session
local notice            -- the strip (built on the first error)
local NOTICE_SECONDS = 8

local function now()
  if type(time) ~= "function" then return nil end
  local ok, t = pcall(time)
  return ok and t or nil
end

local function try(fn, ...)
  if type(fn) ~= "function" then return false end
  return pcall(fn, ...)
end

-- The list the errors go into: the loaded game's own, or this session's.
local function errorList()
  local db = ns.db
  if ns.loadError or type(db) ~= "table" or db ~= PuzzlesPeonsDB then return session end
  if type(db.errors) ~= "table" then db.errors = {} end
  return db.errors
end

local function oneLine(s)
  s = tostring(s or "")
  s = s:gsub("\r", ""):gsub("\n+", " / "):gsub("%s+$", "")
  if #s > MAX_MSG then s = s:sub(1, MAX_MSG - 3) .. "..." end
  return s
end

-- A thin strip along the top of the content area. Its countdown runs in OnUpdate, which runs only while the strip is
-- visible: an error while the window is closed is still announced the next time it opens.
local function buildNotice()
  local host = UI.frame and UI.frame.content
  if not host then return nil end
  local n = CreateFrame("Frame", nil, host)
  n:SetPoint("TOPLEFT", 0, 0)
  n:SetPoint("TOPRIGHT", 0, 0)
  n:SetHeight(22)
  n:SetFrameLevel(host:GetFrameLevel() + 85)   -- over the battle's effects (+60, +70) and every page
  n:EnableMouse(false)
  local bg = n:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.10, 0.02, 0.02, 0.92)
  local edge = n:CreateTexture(nil, "BORDER")
  edge:SetHeight(1)
  edge:SetPoint("BOTTOMLEFT")
  edge:SetPoint("BOTTOMRIGHT")
  Theme.SetColor(edge, "bad")
  n.text = W.Text(n, "small", R.NOTICE, "bad")
  n.text:SetPoint("CENTER", 0, 0)
  n:SetScript("OnUpdate", function(self, elapsed)
    self.left = (self.left or NOTICE_SECONDS) - (elapsed or 0)
    if self.left <= 0 then
      self:Hide()
    elseif self.left < 0.6 then
      self:SetAlpha(self.left / 0.6)
    end
  end)
  n:Hide()
  return n
end

local function hideNotice()
  if notice then notice:Hide() end
end

function ns.ErrorLog(err)
  local msg = oneLine(err)
  local list = errorList()
  local last = list[#list]
  if type(last) == "table" and last.msg == msg then
    last.count = (tonumber(last.count) or 1) + 1
    last.at = now()
  else
    list[#list + 1] = { at = now(), msg = msg, count = 1 }
    while #list > MAX_ERRORS do table.remove(list, 1) end
  end
  if not noticed then
    noticed = true
    notice = notice or buildNotice()
    if notice then
      notice.left = NOTICE_SECONDS
      notice:SetAlpha(1)
      notice:Show()
    end
  end
end

-- For QA: the notice strip is on screen.
function R.NoticeShown()
  return notice ~= nil and notice:IsVisible()
end

-- What the panel and the tests read: the errors kept now, oldest first.
function R.Errors()
  local out = {}
  for _, e in ipairs(errorList()) do
    if type(e) == "table" then out[#out + 1] = e end
  end
  return out
end

---------------------------------------------------------------------------------------------------
-- The report text
---------------------------------------------------------------------------------------------------

-- "2026-11-27 16:00 UTC" from a Unix time, by arithmetic (no date(): the same text in every client and the emulator).
local function stamp(at)
  if type(at) ~= "number" then return "?" end
  local days = math.floor(at / 86400)
  local secs = at - days * 86400
  -- Civil date from days since 1970-01-01 (Howard Hinnant's algorithm).
  local z = days + 719468
  local era = math.floor(z / 146097)
  local doe = z - era * 146097
  local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
  local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
  local mp = math.floor((5 * doy + 2) / 153)
  local d = doy - math.floor((153 * mp + 2) / 5) + 1
  local m = mp < 10 and mp + 3 or mp - 9
  local y = yoe + era * 400 + (m <= 2 and 1 or 0)
  return string.format("%04d-%02d-%02d %02d:%02d UTC", y, m, d, math.floor(secs / 3600), math.floor(secs % 3600 / 60))
end

local function num(v, fmt)
  if type(v) ~= "number" then return "?" end
  return string.format(fmt or "%d", v)
end

local function addonVersion()
  local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = try(getter, ADDON, "Version")
  return ok and v or "?"
end

local function clientLine()
  local ok, version, build, when, toc = try(GetBuildInfo)
  if not ok then return "Client: unknown" end
  return string.format("Client: %s (%s, %s), interface %s", tostring(version), tostring(build), tostring(when), tostring(toc))
end

local function scaleLine()
  local ok, locale = try(GetLocale)
  local ui = UIParent and UIParent.GetEffectiveScale and select(2, pcall(UIParent.GetEffectiveScale, UIParent))
  local win = UI.frame and UI.frame.GetScale and select(2, pcall(UI.frame.GetScale, UI.frame))
  return string.format("Locale: %s   UI scale: %s   Window scale: %s", ok and tostring(locale) or "?",
    num(type(ui) == "number" and ui or nil, "%.2f"), num(type(win) == "number" and win or nil, "%.2f"))
end

local function rawDb()
  return type(PuzzlesPeonsDB) == "table" and PuzzlesPeonsDB or nil
end

local function watchLines(out)
  local data = UI.Data
  local w = data and data.inputWatch and data.inputWatch()
  if not w then
    local raw = rawDb()
    local r = raw and type(raw.inputWatch) == "table" and raw.inputWatch or nil
    w = r and (type(r.last) == "table" or type(r.healed) == "table") and r or nil
  end
  if not w then
    out[#out + 1] = "Board input: never stuck"
    return
  end
  local function detail(rec)
    out[#out + 1] = "  " .. oneLine(string.format("%s after %s; action %s; focus %s", tostring(rec.what),
      (rec.events ~= nil and rec.events ~= "") and tostring(rec.events) or "no events", tostring(rec.action), tostring(rec.focus)))
    if rec.state ~= nil then out[#out + 1] = "  " .. oneLine(rec.state) end
    if rec.trail ~= nil and rec.trail ~= "" then out[#out + 1] = "  " .. oneLine("shows and hides: " .. tostring(rec.trail)) end
  end
  local last = type(w.last) == "table" and w.last or nil
  if last then
    out[#out + 1] = string.format("Board input: put back %s time(s), first %s, last %s", num(tonumber(w.count)),
      stamp(w.first), stamp(last.at))
    detail(last)
  else
    out[#out + 1] = "Board input: never stuck"
  end
  local healed = type(w.healed) == "table" and w.healed or nil
  if healed then
    out[#out + 1] = string.format("Battle screen: a stale hiding flag cleared %s time(s), last %s", num(tonumber(w.healCount)),
      stamp(healed.at))
    detail(healed)
  end
end

local function checkLines(out)
  local raw = rawDb()
  local rep = raw and type(raw.selfCheck) == "table" and raw.selfCheck or nil
  if not rep then
    out[#out + 1] = "Self-check: not run (/pp check runs it)"
    return
  end
  local state = rep.done and "finished" or (rep.error and ("stopped: " .. oneLine(rep.error)) or "not finished")
  out[#out + 1] = string.format("Self-check: %s, %s, build %s", stamp(rep.time), state, tostring(rep.build))
  local check = ns.SelfCheck
  local lines = check and check.SummaryLines and check.SummaryLines(rep) or {}
  for _, line in ipairs(lines) do out[#out + 1] = line end
end

local function memoryLine()
  if UpdateAddOnMemoryUsage then pcall(UpdateAddOnMemoryUsage) end
  local okA, kb = try(GetAddOnMemoryUsage, ADDON)
  local okH, heap = try(collectgarbage, "count")
  return string.format("Memory: addon %s KB, Lua heap %s KB", okA and num(kb, "%.0f") or "?", okH and num(heap, "%.0f") or "?")
end

-- The whole report as plain text, one fact per line, ASCII only.
function R.Text()
  local out = {}
  local raw = rawDb()
  out[#out + 1] = "Puzzles & Peons problem report"
  out[#out + 1] = string.format("Addon: %s   Save: v%s   Time: %s", tostring(addonVersion()),
    raw and tostring(raw.version) or "?", stamp(now()))
  out[#out + 1] = clientLine()
  out[#out + 1] = scaleLine()
  out[#out + 1] = "Screen: " .. tostring(UI.current or "none")
  out[#out + 1] = ""
  out[#out + 1] = "Load error: " .. (ns.loadError and oneLine(ns.loadError) or "none")
  if type(PuzzlesPeonsDB) == "table" and type(PuzzlesPeonsDB.brokenSave) == "table" then
    out[#out + 1] = "Kept broken save: from " .. stamp(PuzzlesPeonsDB.brokenSave.time) .. ", " .. oneLine(PuzzlesPeonsDB.brokenSave.error)
  end
  local errors = R.Errors()
  out[#out + 1] = string.format("Errors (last %d): %s", MAX_ERRORS, #errors == 0 and "none" or "")
  for i = #errors, 1, -1 do
    local e = errors[i]
    local times = (tonumber(e.count) or 1) > 1 and string.format(" (x%d)", tonumber(e.count)) or ""
    out[#out + 1] = string.format("  %s%s: %s", stamp(e.at), times, oneLine(e.msg))
  end
  out[#out + 1] = ""
  watchLines(out)
  checkLines(out)
  out[#out + 1] = memoryLine()
  return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------------------------------

local G = Theme.GRID
local PANEL_W, PANEL_H = 384, 600
local BOX_W, BOX_H = PANEL_W - G * 3, 446
local TEXT_W = BOX_W - G * 2 - 6   -- the scroll thumb's strip on the right

local panel

local function build()
  local host = UI.frame and UI.frame.content
  if not host then return nil end
  -- Over the content and the nav strip (like W.Confirm), so nothing behind it takes a click; above the Ledger (+30),
  -- the away page (+31) and the battle's effects (+60, +70), so /pp report always opens on top.
  local cover = CreateFrame("Button", nil, host)
  cover:SetAllPoints(host)
  cover:SetFrameLevel(host:GetFrameLevel() + 90)
  cover:SetScript("OnClick", function() end)
  local shade = cover:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints()
  shade:SetColorTexture(0, 0, 0, 0.55)

  local box = W.Panel(cover, "leather")
  box:SetSize(PANEL_W, PANEL_H)
  box:SetPoint("CENTER", 0, 0)
  box:EnableMouse(true)
  W.TintPanel(box, "leatherDark")
  cover.box = box

  cover.title = W.Text(box, "header", "Problem report", "gold")
  cover.title:SetPoint("TOPLEFT", G * 1.5, -G * 1.5)
  cover.heading = W.TextBlock(box, "small", PANEL_W - G * 3, nil, "text")
  cover.heading:SetPoint("TOPLEFT", cover.title, "BOTTOMLEFT", 0, -G)
  cover.heading:SetText(R.HEADING)

  -- The text box: a plain ScrollFrame (no template) holding a multi-line EditBox.
  local well = CreateFrame("Frame", nil, box)
  well:SetSize(BOX_W, BOX_H)
  well:SetPoint("TOP", 0, -76)
  local bg = well:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  local inset = Theme.colors.inset
  bg:SetColorTexture(inset[1], inset[2], inset[3], 0.9)
  cover.well = well

  local scroll = CreateFrame("ScrollFrame", nil, well)
  scroll:SetPoint("TOPLEFT", G, -G)
  scroll:SetPoint("BOTTOMRIGHT", -G - 6, G)
  cover.scroll = scroll

  -- Measures the text at the box's width, so the EditBox can be given its height (the client grows a multi-line
  -- EditBox by itself; the emulator does not, and a measured height works in both).
  local measure = W.Text(well, "small")
  measure:SetWidth(TEXT_W)
  measure:SetJustifyH("LEFT")
  if measure.SetWordWrap then measure:SetWordWrap(true) end
  measure:Hide()
  cover.measure = measure

  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetFontObject(Theme.fonts.small)   -- before any SetText: the client wants a font first
  local path, size, flags = measure:GetFont()
  if path and edit.SetFont then pcall(edit.SetFont, edit, path, size, flags) end
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetMaxLetters(0)
  edit:SetWidth(TEXT_W)
  edit:SetHeight(BOX_H - G * 2)
  edit:SetTextColor(0.92, 0.88, 0.80, 1)
  scroll:SetScrollChild(edit)
  cover.edit = edit

  local thumb = well:CreateTexture(nil, "ARTWORK")
  thumb:SetWidth(4)
  local gold = Theme.colors.goldDim or Theme.colors.border
  thumb:SetColorTexture(gold[1], gold[2], gold[3], 0.9)
  cover.thumb = thumb

  local function maxScroll()
    return math.max(0, (edit:GetHeight() or 0) - (scroll:GetHeight() or 0))
  end
  local function placeThumb()
    local range, viewH = maxScroll(), scroll:GetHeight() or 0
    if range <= 0 or viewH <= 0 then thumb:Hide() return end
    local total = viewH + range
    local h = math.max(16, viewH * viewH / total)
    local y = (viewH - h) * (scroll:GetVerticalScroll() / range)
    thumb:SetHeight(h)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", well, "TOPRIGHT", -G / 2, -G - y)
    thumb:Show()
  end
  local function scrollTo(y)
    scroll:SetVerticalScroll(math.max(0, math.min(maxScroll(), y)))
    placeThumb()
  end
  cover.ScrollTo = function(_, y) scrollTo(y) end
  cover.MaxScroll = function() return maxScroll() end

  local function wheel(_, delta)
    scrollTo(scroll:GetVerticalScroll() - delta * 36)
  end
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", wheel)
  edit:EnableMouseWheel(true)
  edit:SetScript("OnMouseWheel", wheel)

  -- Read-only: whatever is typed or pasted is put back. A click selects the whole report, ready for Ctrl+C.
  edit:SetScript("OnTextChanged", function(self, userInput)
    if userInput then
      self:SetText(cover.text or "")
      self:HighlightText()
    end
  end)
  edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  edit:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  -- Keeps the cursor in view when the keys move it (y is the cursor's offset down from the top, negative).
  edit:SetScript("OnCursorChanged", function(_, _, y, _, h)
    if type(y) ~= "number" then return end
    local top, viewH, cur = -y, scroll:GetHeight() or 0, scroll:GetVerticalScroll()
    local bottom = top + (tonumber(h) or 0)
    if top < cur then scrollTo(top) elseif bottom > cur + viewH then scrollTo(bottom - viewH) end
  end)

  cover.hint = W.TextBlock(box, "small", PANEL_W - G * 3, nil, "dim")
  cover.hint:SetPoint("TOP", well, "BOTTOM", 0, -G)
  cover.hint:SetJustifyH("CENTER")
  cover.hint:SetText("Click the text to select all of it, then press Ctrl+C to copy.")

  cover.select = W.Button(box, {
    text = "Select all", width = 132, height = 28, style = "primary",
    tooltip = "Select all", tooltipBody = "Selects the whole report. Then press Ctrl+C to copy it.",
    onClick = function()
      edit:SetFocus()
      edit:HighlightText()
    end,
  })
  cover.select:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -G / 2, G * 1.5)
  cover.close = W.Button(box, {
    text = "Close", width = 132, height = 28,
    onClick = function() R.Hide() end,
  })
  cover.close:SetPoint("BOTTOMLEFT", box, "BOTTOM", G / 2, G * 1.5)

  function cover:Refresh()
    self.text = R.Text()
    measure:SetText(self.text)
    local h = (measure:GetStringHeight() or 0) + G * 2
    edit:SetHeight(math.max(BOX_H - G * 2, h))
    edit:SetText(self.text)
    edit:SetCursorPosition(0)
    edit:HighlightText(0, 0)
    scrollTo(0)
  end

  -- The window closing hides the panel for good: it does not come back the next time the window opens.
  cover:SetScript("OnHide", function(self)
    edit:ClearFocus()
    if self:IsShown() then self:Hide() end
    if self.pushed then
      self.pushed = false
      UI.PopOverlay(R.Hide)
    end
  end)
  cover:Hide()
  return cover
end

function R.Show()
  if not (UI.frame and UI.frame.content) then return false end
  if UI.Open and not (UI.IsShown and UI.IsShown()) then UI.Open() end
  panel = panel or build()
  if not panel then return false end
  W.HideConfirm()
  W.Tooltip.Hide()
  panel:Refresh()
  panel:Show()
  panel:Raise()
  if not panel.pushed then
    panel.pushed = true
    UI.PushOverlay(R.Hide, panel) -- #123: the entry follows the panel's visibility
  end
  hideNotice()
  return true
end

function R.Hide()
  if panel and panel:IsShown() then panel:Hide() end
end

function R.IsShown()
  return panel ~= nil and panel:IsShown()
end

-- For QA and the screenshots: the panel's parts (nil until it is first shown).
function R.Panel()
  return panel
end
