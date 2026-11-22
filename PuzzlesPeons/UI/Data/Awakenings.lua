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

-- A creature's awakenings (by key; a creature def or run member also works), each key once with its copies:
-- { {key, n, name, icon, text, tipTitle, tipBody}, ... } in display order.
function D.creatureAwakenings(src)
  if not ready() then return {} end
  if type(src) == "string" then src = D.def(src) end
  if type(src) ~= "table" then return {} end
  local out = {}
  for _, it in ipairs(ns.Describe.awakeningList(src)) do
    local a = D.awakening(it.key)
    if a then
      a.n = it.n
      a.tipTitle = a.name .. (it.n > 1 and (" x" .. fmtInt(it.n)) or "")
      a.tipBody = { a.text }
      if it.n > 1 then a.tipBody[2] = { "This creature has " .. fmtInt(it.n) .. " copies; they add up.", "dim" } end
      out[#out + 1] = a
    end
  end
  return out
end

-- Tooltip lines for a creature's awakenings: one line each, icon first. Empty with none.
function D.awakeningLines(key)
  local lines = {}
  for _, a in ipairs(D.creatureAwakenings(key)) do
    lines[#lines + 1] = "|T" .. a.icon .. ":14:14|t " .. Theme.Paint("gold", a.name .. (a.n > 1 and (" x" .. fmtInt(a.n)) or "")) ..
      ": " .. a.text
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
