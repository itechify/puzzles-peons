local ADDON, ns = ...
-- ns.UI.Data, awakenings (#5): a creature's awakenings and the active team's totals, ready for
-- W.AwakeningChips and tooltips. Every function tolerates a core without awakenings (empty lists).
local Theme = ns.Theme
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt

local function ready()
  return ns.Awakenings ~= nil and ns.Awaken ~= nil and ns.Describe ~= nil and ns.Describe.awakening ~= nil
end

-- { key, name, short, icon, text } for one awakening, or nil.
function D.awakening(key)
  if not ready() then return nil end
  local a = ns.Awakenings[key]
  if not a then return nil end
  local name, text = ns.Describe.awakening(key)
  return { key = key, name = name, short = a.short or name, icon = a.icon, text = text, team = a.scope == "team" }
end

-- Unlocking (#54): what a locked awakening's tooltip says, and how many of a creature's awakenings are unlocked.
D.AWAKEN_LOCKED_TIP = "Locked. An Idol of Awakening (Team > Upgrades) or a duplicate unlocks the next one."

-- unlocked, total for a creature shown on a screen. src = a key, a creature def, a collection entry, a run member or
-- a helper record: its `awoken` count (nil = all unlocked). A preview of a creature the player does not own passes
-- { key = key, awoken = 0 }: a new recruit's awakenings start locked.
function D.awakenCount(src)
  if type(src) == "string" then src = { key = src } end
  if type(src) ~= "table" then return 0, 0 end
  local def = D.def(src.key)
  local total = def and type(def.awakenings) == "table" and #def.awakenings or 0
  if src.awoken == nil or not ns.Awoken then return total, total end
  return ns.Awoken.count({ key = src.key, awoken = src.awoken }), total
end

-- A creature's awakenings (src as for D.awakenCount), each key once with its copies:
-- { {key, n, name, icon, text, tipTitle, tipBody, locked}, ... }: the unlocked ones in display order, then the
-- locked ones (`locked = true`), also in display order. A key with only some copies unlocked shows in both groups.
function D.creatureAwakenings(src)
  if not ready() then return {} end
  if type(src) == "string" then src = { key = src } end
  if type(src) ~= "table" then return {} end
  local def = D.def(src.key)
  local full = def and type(def.awakenings) == "table" and def.awakenings or {}
  local n = D.awakenCount(src)
  local open, shut = {}, {}
  for i, k in ipairs(full) do
    if i <= n then open[#open + 1] = k else shut[#shut + 1] = k end
  end
  local out = {}
  local function add(list, locked)
    for _, it in ipairs(ns.Describe.awakeningList({ awakenings = list })) do
      local a = D.awakening(it.key)
      if a then
        a.n, a.locked = it.n, locked or nil
        a.tipTitle = a.name .. (it.n > 1 and (" x" .. fmtInt(it.n)) or "") .. (locked and " (locked)" or "")
        a.tipBody = { a.text }
        if it.n > 1 then a.tipBody[#a.tipBody + 1] = { "This creature has " .. fmtInt(it.n) .. " copies; they add up.", "dim" } end
        if locked then a.tipBody[#a.tipBody + 1] = { D.AWAKEN_LOCKED_TIP, "dim" } end
        out[#out + 1] = a
      end
    end
  end
  add(open, false)
  add(shut, true)
  return out
end

-- The `awoken` a preview of `key` shows (#54): the owned entry's count when the player has this very form, else 0
-- (a new recruit's awakenings start locked).
function D.previewAwoken(key)
  local p = D.profile and D.profile()
  local e = p and ns.Profile and ns.Profile.findByKey and ns.Profile.findByKey(p, key) or nil
  if e then return e.awoken end
  return 0
end

-- The heading over a creature's awakening lines: "Awakenings (2/3)".
function D.awakeningHeading(src)
  local n, total = D.awakenCount(src)
  return "Awakenings (" .. fmtInt(n) .. "/" .. fmtInt(total) .. ")"
end

-- Tooltip lines for a creature's awakenings (src as for D.awakenCount): one line each, icon first; a locked one is
-- dimmed and marked. Empty with none.
function D.awakeningLines(src)
  local lines = {}
  for _, a in ipairs(D.creatureAwakenings(src)) do
    local name = a.name .. (a.n > 1 and (" x" .. fmtInt(a.n)) or "")
    if a.locked then
      lines[#lines + 1] = "|T" .. a.icon .. ":14:14|t " .. Theme.Paint("dim", name .. " (locked): " .. a.text)
    else
      lines[#lines + 1] = "|T" .. a.icon .. ":14:14|t " .. Theme.Paint("gold", name) .. ": " .. a.text
    end
  end
  return lines
end

-- The active team's awakenings, team-wide ones first: { {key, n, creatures, name, icon, line, tipTitle, tipBody}, ... }.
-- `line` is what the copies add up to ("+1.5 s to move").
function D.teamAwakenings()
  if not ready() or not ns.Describe.teamAwakenings then return {} end
  local preview = D.teamPreview()
  if not preview or type(preview.members) ~= "table" then return {} end
  local out = {}
  for _, it in ipairs(ns.Describe.teamAwakenings(preview.members)) do
    local a = D.awakening(it.key)
    if a then
      a.n, a.creatures = it.n, it.creatures
      a.line = ns.Describe.awakeningTotal(it.key, it.n, it.creatures)
      a.tipTitle = a.name .. " x" .. fmtInt(it.n)
      a.tipBody = { a.line, { "One copy: " .. a.text, "dim" } }
      out[#out + 1] = a
    end
  end
  return out
end

-- Tooltip for the team totals as a whole: title, body.
function D.teamAwakeningsTip(list)
  list = list or D.teamAwakenings()
  local body = {}
  for _, a in ipairs(list) do
    body[#body + 1] = "|T" .. a.icon .. ":14:14|t " .. Theme.Paint("gold", a.name .. " x" .. fmtInt(a.n)) .. ": " .. a.line
  end
  if #body == 0 then body[1] = { "This team has no awakenings.", "dim" } end
  return "Team awakenings", body
end
