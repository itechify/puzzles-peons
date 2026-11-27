local ADDON, ns = ...
-- ns.UI.Data, creature tooltips (#117): one layout for every creature tooltip, in sections with a blank line
-- between them: the header (name and stars; colour, family and level), the stats, the active skill (name with
-- the cooldown right-aligned, then the effect), the leader skill, then the context lines a caller adds.
-- D.creatureTooltip serves the collection, the Book and the pickers; D.memberTooltip serves the battle cards.
-- Both return title, body in the W.Tooltip.Show body format; a { left, colorKey, right = , rightColor = } item
-- is a double line (GameTooltip:AddDoubleLine).
local Theme = ns.Theme
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt

local GAP = " "

local function stars(def)
  return Theme.Paint("gold", string.rep("*", def and def.rarity or 1))
end

-- "Murloc Forager  **": the name in its rarity colour, the stars beside it.
local function title(def, key)
  if not def then return D.name(key) end
  local c = Theme.rarity[def.rarity or 1] or Theme.colors.text
  return Theme.Paint(c, def.name or key) .. "  " .. stars(def)
end

-- "HP 197   ATK 64   RCV 37" with each label in its stat colour.
local function statsLine(s)
  return Theme.Paint("hp", "HP ") .. fmtInt(s.hp or 0) .. "   " .. Theme.Paint("atk", "ATK ") .. fmtInt(s.atk or 0) ..
    "   " .. Theme.Paint("rcv", "RCV ") .. fmtInt(s.rcv or 0)
end

-- Lays the sections out. t = {
--   def, levelText, stats = { hp, atk, rcv },
--   active = { name, cd, text, lines = { item, ... } },     lines: skill level, assist, battle status
--   leader = { name, text, note, noteColor },              note: "In effect" and the like, right-aligned
--   context = { { item, ... }, ... },                       each group after a blank line
-- }
function D.creatureTipBody(t)
  local body = {}
  local function add(item) body[#body + 1] = item end
  local def = t.def
  add({ D.attrText(def) .. "  " .. Theme.Paint("dim", D.familyText(def)), "text", right = t.levelText, rightColor = "dim" })
  if t.stats then add(statsLine(t.stats)) end
  local a = t.active
  if a then
    add(GAP)
    add({ "Active: " .. a.name, "gold", right = a.cd and ("Cooldown " .. fmtInt(a.cd)) or nil, rightColor = "dim" })
    if a.text and a.text ~= "" then add(a.text) end
    for _, line in ipairs(a.lines or {}) do add(line) end
  end
  local l = t.leader
  if l then
    add(GAP)
    add({ "Leader skill: " .. l.name, "gold", right = l.note, rightColor = l.noteColor or "dim" })
    if l.text and l.text ~= "" then add(l.text) end
  end
  for _, group in ipairs(t.context or {}) do
    if #group > 0 then
      add(GAP)
      for _, line in ipairs(group) do add(line) end
    end
  end
  return body
end

-- Tooltip for a creature: title, body lines. info = { key=, level=, skill=, awoken=, uid=, leaderNote= } (a
-- collection entry works as is; leaderNote marks the leader skill of the borrowed helper, "In effect"). awoken (#54): the unlock count, nil = all unlocked; a preview of a creature the player does not own
-- passes 0. Callers append their own lines after a GAP (" ") line: the body ends on a section.
function D.creatureTooltip(info)
  local def = D.def(info.key)
  if not def then return D.name(info.key), {} end
  local level = info.level or 1
  local t = {
    def = def,
    levelText = "Level " .. fmtInt(level) .. " / " .. fmtInt(D.entryCap(info)),
    stats = D.stats(info.key, level, info),
    context = {},
  }
  -- An assist (#91) on the active team swaps in the assisting creature's active and cooldown.
  local equipped = info.uid and D.teamActive and D.teamActive(info)
  local active = equipped and equipped.active or D.active(def.active, info.skill)
  if active then
    local lines = {}
    if equipped then lines[#lines + 1] = equipped.line end
    local skill = equipped and equipped.skill or D.skill(info)
    if skill then
      lines[#lines + 1] = { skill.text .. (skill.maxed and " (max)" or (" (max Lv " .. fmtInt(skill.cap) .. ")")), "skill" }
    end
    t.active = { name = active.name, cd = active.cd or 0, text = active.text, lines = lines }
  end
  local leader = D.leader(def.leader)
  if leader then
    t.leader = { name = leader.name, text = leader.text }
    -- Your own creatures lead from slot 1 only (the Team detail panel says the same, at more length).
    if info.leaderNote then
      t.leader.note, t.leader.noteColor = info.leaderNote, "good"
    elseif info.uid and D.teamSlotOf then
      if D.teamSlotOf(info.uid) == 1 then
        t.leader.note, t.leader.noteColor = "In effect", "good"
      else
        t.leader.note = "Not leading"
      end
    end
  end
  -- Awakenings (#5): one line each, icon first (UI/Data/Awakenings.lua); locked ones (#54) dimmed, the count in the heading.
  local awakenings = D.awakeningLines and D.awakeningLines(info) or {}
  if #awakenings > 0 then
    local group = { { D.awakeningHeading and D.awakeningHeading(info) or "Awakenings", "gold" } }
    for _, line in ipairs(awakenings) do group[#group + 1] = line end
    t.context[#t.context + 1] = group
  end
  local evoText, evoGold = D.evolveNeeds(info.key)
  if evoText then
    t.context[#t.context + 1] = { { "Evolves into " .. D.name(def.evolvesTo) .. ". " .. evoText ..
      (evoGold and (" + " .. evoGold) or "") .. ".", "goldBright" } }
  end
  if def.flavor then
    t.context[#t.context + 1] = { { "\"" .. def.flavor .. "\"", "dim" } }
  end
  return title(def, info.key), D.creatureTipBody(t)
end

-- Tooltip for a battle card: title, body. m = a run member (the battle view model's team entry). opts:
--   leaderNote: "In effect" when its leader skill applies in this run (the leader, the helper), else nil and no
--               leader section;
--   status: { item, ... }, the skill's state now (ready, cooling down, delayed, bound), under its effect;
--   context: { { item, ... }, ... } groups after the leader skill (lender, assist, what an enemy did).
function D.memberTooltip(m, opts)
  opts = opts or {}
  local def = D.def(m.key)
  if not def then return D.name(m.key), {} end
  local t = {
    def = def,
    levelText = "Level " .. fmtInt(m.level or 1),
    stats = { hp = m.hp, atk = m.atk, rcv = m.rcv },
    context = opts.context or {},
  }
  local a = m.active and ns.Actives and ns.Actives[m.active]
  if a then
    local Describe, P = ns.Describe, ns.Progression
    -- The member's own attack makes the damage a number ("Strike the target for 772 damage").
    local text = Describe and Describe.activeEffects and Describe.activeEffects(m.active, m) or ""
    local cd = tonumber(m.cdMax) or (P and P.cdMax and P.cdMax(m.active, m.skill or 0)) or a.cd
    t.active = { name = a.name or m.active, cd = cd, text = text, lines = opts.status }
  end
  local leader = opts.leaderNote and m.leader and D.leader(m.leader)
  if leader then
    t.leader = { name = leader.name, text = leader.text, note = opts.leaderNote, noteColor = "good" }
  end
  return title(def, m.key), D.creatureTipBody(t)
end
