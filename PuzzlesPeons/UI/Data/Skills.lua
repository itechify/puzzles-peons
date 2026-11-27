local ADDON, ns = ...
-- ns.UI.Data: leader skills and the helper.
local Theme = ns.Theme
local W = ns.Widgets
local max = math.max
local floor = math.floor
local D = ns.UI.Data
local fmtInt = ns.Util.fmtInt

------------------------------------------------------------------------ leader skills and the helper

-- "Tidehunter" for "Murloc Tidehunter" (the family is already on the card); other names as they are.
function D.shortName(key)
  local def = D.def(key)
  local name = D.name(key)
  local family = def and D.familyName(def.family) or ""
  if family ~= "" and #name > #family + 1 and name:sub(1, #family + 1) == family .. " " then
    return name:sub(#family + 2)
  end
  return name
end

-- Which team members a leader skill's multipliers apply to: "the whole team", "no one on this team" or
-- "Tidehunter, Forager x2", and a colour key. members = Game.teamPreview().members. nil when it cannot be
-- worked out (no ns.Skills) or when the skill has no per-creature part (move time, damage reduction).
function D.affects(leaderKey, members)
  local def = leaderKey and ns.Leaders and ns.Leaders[leaderKey]
  local Skills = ns.Skills
  if not (def and type(def.effects) == "table" and Skills and Skills.matches and type(members) == "table") then
    return nil
  end
  local conditional = Skills.CONDITIONAL or {}
  local targeted = false
  local total, hit, names, counts = 0, 0, {}, {}
  for _, m in ipairs(members) do
    if type(m) == "table" then
      total = total + 1
      local on = false
      for _, e in ipairs(def.effects) do
        local filter = nil
        if e.kind == "stat" then
          filter = e
        elseif conditional[e.kind] then
          -- As Skills.condAtkMult does: a conditional effect's own `attr` is the combo colour, not a filter.
          filter = { family = e.family, families = e.families, attr = e.forAttr }
        end
        if filter then
          targeted = true
          local ok, match = pcall(Skills.matches, filter, m)
          if ok and match then on = true end
        end
      end
      if on then
        hit = hit + 1
        local short = D.shortName(m.key)
        if not counts[short] then names[#names + 1] = short end
        counts[short] = (counts[short] or 0) + 1
      end
    end
  end
  if not targeted or total == 0 then return nil end
  if hit == 0 then return "no one on this team", "warn", hit, total end
  if hit == total then return "the whole team", "good", hit, total end
  for i = 1, #names do
    if counts[names[i]] > 1 then names[i] = names[i] .. " x" .. fmtInt(counts[names[i]]) end
  end
  return table.concat(names, ", "), "text", hit, total
end

-- "Gnolls, Beasts": the kinds of creature a leader skill is written for, or nil when it has no such filter.
-- The core's wording (Describe.leaderAffinity) when it has one; otherwise read from the skill's own family
-- and attribute filters.
function D.leaderAffinity(leaderKey)
  local def = leaderKey and ns.Leaders and ns.Leaders[leaderKey]
  if not def then return nil end
  local Describe = ns.Describe
  if Describe and Describe.leaderAffinity then
    local ok, res = pcall(Describe.leaderAffinity, leaderKey)
    if ok and type(res) == "string" then
      if res ~= "" then return res end
      return nil
    elseif ok and type(res) == "table" then
      -- The core lists plural families ("Gnolls") and bare attribute names ("Fire").
      local attrs = {}
      for _, info in pairs(ns.Orbs and ns.Orbs.info or {}) do
        if type(info) == "table" and info.name then attrs[info.name] = true end
      end
      local listed = {}
      for _, v in ipairs(res) do
        if type(v) == "string" and v ~= "" then listed[#listed + 1] = attrs[v] and (v .. " creatures") or v end
      end
      if #listed > 0 then return table.concat(listed, ", ") end
      return nil
    elseif ok then
      return nil
    end
  end
  if type(def.effects) ~= "table" then return nil end
  local conditional = ns.Skills and ns.Skills.CONDITIONAL or {}
  local parts, seen = {}, {}
  local function add(text)
    if text and text ~= "" and not seen[text] then
      seen[text] = true
      parts[#parts + 1] = text
    end
  end
  local function family(f)
    if type(f) ~= "string" then return end
    local name = D.familyName(f)
    -- "Defias", "Undead" and "Dragonkin" are their own plurals.
    if name:sub(-1) == "s" or name == "Undead" or name == "Dragonkin" then add(name) else add(name .. "s") end
  end
  for _, e in ipairs(def.effects) do
    if type(e) == "table" and (e.kind == "stat" or conditional[e.kind]) then
      family(e.family)
      if type(e.families) == "table" then
        for _, f in ipairs(e.families) do family(f) end
      end
      -- A conditional effect's own `attr` is the combo colour; its creature filter is `forAttr`.
      local attr = e.forAttr
      if e.kind == "stat" then attr = e.attr end
      if type(attr) == "string" then add(D.attrName(attr) .. " creatures") end
    end
  end
  if #parts > 0 then return table.concat(parts, ", ") end
  return nil
end

-- " Affects: Tidehunter, Forager." painted for a skill line, or "" when D.affects has nothing to say.
-- A skill that reaches no one, or one member of several (a helper that only boosts itself), also says what
-- it is for: " Works best with: Gnolls, Beasts." The second result is then that sentence alone, for a line
-- with no room for both (see D.skillLines); nil otherwise.
function D.affectsSuffix(leaderKey, members)
  local text, colorKey, hit, total = D.affects(leaderKey, members)
  if not text then return "", nil end
  local out = " " .. Theme.Paint("dim", "Affects: ") .. Theme.Paint(colorKey, text) .. Theme.Paint("dim", ".")
  if hit <= 1 and total >= 2 then
    local best = D.leaderAffinity(leaderKey)
    if best then
      local works = " " .. Theme.Paint("dim", "Works best with: ") .. Theme.Paint("goldBright", best) ..
        Theme.Paint("dim", ".")
      return out .. works, works
    end
  end
  return out, nil
end

-- "Bedrock: " after a skill's name, or "Mrglglgl! " when the name already ends in punctuation (no "!:").
function D.nameLead(name)
  name = tostring(name or "")
  if name:find("[!?%.]$") then return name .. " " end
  return name .. ": "
end

-- The core's "Name: text" skill line with the same rule applied ("Mrglglgl!: Murloc HP" -> "Mrglglgl! Murloc HP").
function D.skillText(text)
  return (tostring(text or ""):gsub("^([^:]-[!?%.]):%s", "%1 ", 1))
end

-- Sets the team's two skill lines (font strings) from a Game.teamPreview and sizes them to share `lines`
-- lines: the leader's takes up to `leaderMax`, the helper's what is left. A helper line too long for its
-- share keeps "Works best with" and drops "Affects". preview = nil clears both.
function D.skillLines(leaderFs, helperFs, preview, lines, leaderMax)
  local LINE = Theme.LINE
  if not preview then
    leaderFs:SetText("")
    helperFs:SetText("")
    return
  end
  if preview.leaderText and preview.leaderText ~= "" then
    local suffix = D.affectsSuffix(preview.leader, preview.members)
    local head = Theme.Paint("gold", "Leader · ") .. D.skillText(preview.leaderText)
    leaderFs:SetText(head .. suffix)
    -- No room for "Affects: ..." in the lines the leader has: the skill itself first (the slots show who it reaches).
    if suffix ~= "" and W.TextHeight(leaderFs) > (leaderMax or 3) * LINE then leaderFs:SetText(head) end
  else
    leaderFs:SetText(Theme.Paint("dim", "No leader skill. Put a creature in the leader slot."))
  end
  local helperShort = nil
  if preview.helperText and preview.helperText ~= "" then
    local head = Theme.Paint("gold", "Helper · ") .. D.skillText(preview.helperText)
    local suffix, works = D.affectsSuffix(preview.helper, preview.members)
    helperFs:SetText(head .. suffix)
    if works then helperShort = head .. works end
  elseif D.helperNeverBorrowed() then
    helperFs:SetText(Theme.Paint("dim", "No helper yet. Borrow one for slot 6: its leader skill also applies."))
  else
    -- #103: after the first borrow the player knows slot 6. Between runs it is empty (a borrow lasts one run), and the
    -- line would say "No helper yet" after every run.
    helperFs:SetText("")
  end
  local leaderH = W.TextHeight(leaderFs, leaderMax or 3)
  leaderFs:SetHeight(max(LINE, leaderH))
  local room = max(1, lines - floor(leaderH / LINE + 0.5))
  if helperShort and W.TextHeight(helperFs) > room * LINE then helperFs:SetText(helperShort) end
  helperFs:SetHeight(W.TextHeight(helperFs, room))
end

-- #103: the player has never started a run with a borrowed helper (profile.tutorial.helperBorrowed, set by
-- D.withRunHelper and UI-owned like the hint's flag).
function D.helperNeverBorrowed()
  local p = D.profile()
  return not (p and type(p.tutorial) == "table" and p.tutorial.helperBorrowed == true)
end

D.HELPER_HINT = "Slot 6 holds a helper you borrow for each run. Its leader skill also applies."

-- The one-time helper hint is due (#62): the first run (the tutorial, which takes no helper) is done and the hint has
-- not been dismissed. The flag (profile.tutorial.helperHint) is the shell's own, like a setting; the v9 save
-- migration clears it once, since slot 5 was the helper before.
function D.helperHintDue()
  local p = D.profile()
  if not p or type(p.tutorial) ~= "table" or p.tutorial.helperHint then return false end
  return p.tutorial.drag == true
end

function D.helperHintDone()
  local p = D.profile()
  if not p then return end
  if type(p.tutorial) ~= "table" then p.tutorial = {} end
  p.tutorial.helperHint = true
end
