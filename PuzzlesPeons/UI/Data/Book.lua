local ADDON, ns = ...
-- ns.UI.Data, the Creature Book (#36): the shell's view of ns.Book. Every function tolerates a missing
-- core by returning something empty and displayable. Strings for the book live here, not in the screen.
local Theme = ns.Theme
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt

-- The grouping modes, in the order the screen's switch shows them. The choice is a setting (bookMode).
D.BOOK_MODES = {
  { key = "all", label = "All", tooltip = "Every creature in one list, starters first and then dungeon by dungeon." },
  { key = "family", label = "By family", tooltip = "Grouped by family, with each family's count." },
  { key = "dungeon", label = "By dungeon", tooltip = "Grouped by the dungeon where a creature drops or fights. The starter squads have their own group." },
}

D.BOOK_UNKNOWN = "???"
D.BOOK_UNKNOWN_TIP = "Not met yet."
D.BOOK_UNKNOWN_HOW = "Meet it in a dungeon, see it as a drop or recruit it, and it fills in here."
D.BOOK_SEEN_HOW = "Recruit it to see its stats, skills and story."
D.BOOK_BRANCH = "Branch not taken"
D.BOOK_EMPTY = "Pick a creature to see what you know about it."
D.BOOK_COUNT_TIP = "Owned: in your collection, or the base form of one you evolved. Where a creature has two forms to choose from, the one you did not take counts once you own the other. Seen: met as an enemy, shown as a drop, recruited, or the next form of a creature you know."

local function book() return ns.Book end

-- What a seen creature still needs before its page fills in. A form is reached by evolving, never by recruiting.
function D.bookSeenHow(d)
  if d and d.evolvedFromName then return "Evolve " .. d.evolvedFromName .. " to see its stats, skills and story." end
  local def = d and D.def(d.key)
  if def and def.evolvedFrom then return "Evolve its earlier form to see its stats, skills and story." end
  return D.BOOK_SEEN_HOW
end

-- "Branch not taken. Yours became Winter Wolf." for the form of a branch pair the player passed over; nil otherwise.
function D.bookBranchLine(d)
  if not (d and d.state == "branch") then return nil end
  local other = d.branchOfName or (d.branchOf and D.name(d.branchOf)) or nil
  return D.BOOK_BRANCH .. "." .. (other and (" Yours became " .. other .. ".") or "")
end

function D.bookMode()
  local mode = D.setting("bookMode")
  for _, m in ipairs(D.BOOK_MODES) do if m.key == mode then return mode end end
  return "all"
end

-- The book in groups for a mode: { { id, name, total, seen, owned, entries }, ... } (see Core/Book.lua).
function D.bookGroups(mode)
  local B, p = book(), D.profile()
  if not (B and B.groups and p) then return {} end
  local ok, groups = pcall(B.groups, p, mode or D.bookMode())
  return ok and type(groups) == "table" and groups or {}
end

-- Overall counts: { total, seen, owned }.
function D.bookCounts()
  local B, p = book(), D.profile()
  if not (B and B.counts and p) then return { total = 0, seen = 0, owned = 0 } end
  local ok, c = pcall(B.counts, p)
  return ok and type(c) == "table" and c or { total = 0, seen = 0, owned = 0 }
end

-- "4 / 45 owned, 5 seen" for a group or the whole book.
function D.bookCountText(g)
  if not g then return "" end
  return fmtInt(g.owned or 0) .. " / " .. fmtInt(g.total or 0) .. " owned, " .. fmtInt(g.seen or 0) .. " seen"
end

-- What the book knows about one creature (Core/Book.lua, Book.detail), or nil.
function D.bookDetail(key)
  local B, p = book(), D.profile()
  if not (B and B.detail and p and key) then return nil end
  local ok, d = pcall(B.detail, p, key)
  return ok and type(d) == "table" and d or nil
end

-- The creature's name painted in its rarity colour (a known creature), or the unknown mark.
function D.bookName(d)
  if not d or d.state == "unknown" then return D.BOOK_UNKNOWN end
  local c = Theme.rarity[d.rarity or 1] or Theme.colors.text
  return Theme.Paint(c, d.name or d.key)
end

-- "Fire / Nature  Elemental  **" for a known creature.
function D.bookKindLine(d)
  if not d or d.state == "unknown" then return "" end
  local def = D.def(d.key)
  return D.attrText(def) .. "  " .. D.familyText(def) .. "  " .. Theme.Paint("gold", string.rep("*", d.rarity or 1))
end

-- "Lv 1: HP 138  ATK 53  RCV 14" and the same at the level cap. nil, nil before the creature is owned.
function D.bookStatLines(d)
  local B = book()
  if not (d and d.stats1 and d.statsMax and B and B.statLine) then return nil, nil end
  return B.statLine(1, d.stats1), B.statLine(d.maxLevel or 1, d.statsMax)
end

-- "In your collection: Lv 12, skill 1" or "In your collection as Kobold Candlekeeper (Lv 14)". nil unless owned.
-- The book detail's awakening chips (#54): a creature the player holds in this very form shows its own unlock count;
-- any other form (a branch not taken, the base of an evolved one) shows a new recruit's, every awakening locked.
function D.bookAwakenings(d)
  if not (d and d.key and D.creatureAwakenings) or d.state == "unknown" or d.state == "seen" then return {} end
  local src = (d.state == "owned" and d.entry and not d.ownedAs) and d.entry or { key = d.key, awoken = 0 }
  return D.creatureAwakenings(src)
end

function D.bookOwnedLine(d)
  if d and d.state == "branch" then return D.bookBranchLine(d) end
  if not (d and d.state == "owned" and d.entry) then return nil end
  local e = d.entry
  if d.ownedAs then
    return "In your collection as " .. D.name(d.ownedAs) .. " (Lv " .. fmtInt(e.level or 1) .. ")"
  end
  local s = "In your collection: Lv " .. fmtInt(e.level or 1)
  if (e.skill or 0) > 0 then s = s .. ", skill " .. fmtInt(e.skill) end
  return s
end

local function floorsText(floors)
  if not floors or #floors == 0 then return "" end
  local parts = {}
  for i, f in ipairs(floors) do parts[i] = fmtInt(f) end
  return (#floors == 1 and " (floor " or " (floors ") .. table.concat(parts, ", ") .. ")"
end

-- One line per dungeon a creature appears in: "Drops in Westfall: Harvest Golem, 12%" (the player's current
-- chance, pity included), "Drops in Elwynn Forest: Hogger, boss, 100% on the first clear", or
-- "Fights in Blackfathom Deeps as an elite" when it only stands as an enemy. `max` caps the list.
function D.bookPlaceLines(d, max)
  local out = {}
  for _, p in ipairs(d and d.places or {}) do
    if max and #out >= max then break end
    local line
    if p.chance then
      line = "Drops in " .. p.name .. ": " .. table.concat(p.enemies, ", ")
      if p.boss then
        line = line .. ", boss, " .. (p.firstClear and "100% on the first clear" or D.percent(p.chance))
      else
        line = line .. ", " .. D.percent(p.chance)
      end
    else
      line = "Fights in " .. p.name .. (p.self and " as an elite" or "")
    end
    out[#out + 1] = line .. floorsText(p.floors)
  end
  return out
end

-- The short form for the detail panel: "Drops in Westfall (15%) and The Deadmines (12%)", "Drops in Elwynn Forest
-- (boss, 100% first clear)", "Fights in Blackfathom Deeps (elite)". nil when the creature appears nowhere.
function D.bookPlaceSummary(d)
  local places = d and d.places or {}
  if #places == 0 then
    if d and d.contractOnly then return "Joins only through a recruitment contract." end
    return nil
  end
  local parts, drops = {}, false
  for _, p in ipairs(places) do
    local label
    if p.chance then
      drops = true
      label = p.boss and ("boss, " .. (p.firstClear and "100% first clear" or D.percent(p.chance))) or D.percent(p.chance)
    else
      label = p.self and "elite" or "enemy"
    end
    parts[#parts + 1] = p.name .. " (" .. label .. ")"
  end
  local list = #parts <= 2 and table.concat(parts, " and ") or (table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts])
  return (drops and "Drops in " or "Fights in ") .. list .. "."
end

-- The one short "where" line for a seen creature's card tooltip: "Seen in Westfall", or where the name came
-- from ("Evolves from Kobold Geomancer"); nil when neither is known.
function D.bookWhereLine(d)
  if not d or d.state == "unknown" then return nil end
  local places = d.places or {}
  if #places > 0 then
    local names = {}
    for i, p in ipairs(places) do names[i] = p.name end
    return "Seen in " .. table.concat(names, " and ")
  end
  if d.evolvedFromName then return "Evolves from " .. d.evolvedFromName end
  if d.starter then return "A starter squad creature" end
  if d.contractOnly then return "Joins through a contract" end
  return nil
end

-- "Evolves into Kobold Candlekeeper. Needs: level 12 + Hogger's Trophy Paw + 500 gold." or
-- "Evolved from Kobold Geomancer." nil when the creature has no known evolution either way.
function D.bookEvolveLine(d)
  if not d or d.state == "unknown" then return nil end
  if d.evolvesToName then
    local s = "Evolves into " .. d.evolvesToName .. "."
    if d.evolveNeeds then s = s .. " " .. d.evolveNeeds .. (d.evolveGold and (" + " .. d.evolveGold) or "") .. "." end
    return s
  end
  if d.evolvedFromName then return "Evolved from " .. d.evolvedFromName .. "." end
  return nil
end

-- The one-line form for the detail panel: "Evolves into Kobold Candlekeeper." or "Evolved from Kobold Geomancer."
-- (the requirement is the line's tooltip, D.bookEvolveLine). nil when there is nothing to say.
function D.bookEvolveShort(d)
  if not d or d.state == "unknown" then return nil end
  if d.evolvesToName then return "Evolves into " .. d.evolvesToName .. "." end
  if d.evolvedFromName then return "Evolved from " .. d.evolvedFromName .. "." end
  return nil
end

-- Tooltip for a book card: title, body lines (the W.Tooltip body format).
function D.bookCardTooltip(entry)
  if not entry or entry.state == "unknown" then
    return D.BOOK_UNKNOWN, { D.BOOK_UNKNOWN_TIP, { D.BOOK_UNKNOWN_HOW, "dim" } }
  end
  if entry.state == "owned" and entry.entry then
    local title, body = D.creatureTooltip({ key = entry.key, level = entry.entry.level, skill = entry.entry.skill,
      plus = entry.entry.plus, limitBreak = entry.entry.limitBreak, latents = entry.entry.latents, awoken = entry.entry.awoken })
    if entry.ownedAs then
      body[#body + 1] = " "
      body[#body + 1] = { "In your collection as " .. D.name(entry.ownedAs) .. ".", "good" }
    end
    return title, body
  end
  local d = D.bookDetail(entry.key)
  local body = { D.bookKindLine(d) }
  local where = D.bookWhereLine(d)
  if where then body[#body + 1] = { where .. ".", "dim" } end
  body[#body + 1] = " "
  body[#body + 1] = { D.bookBranchLine(d) or D.bookSeenHow(d), "dim" }
  return D.bookName(d), body
end

-- Tooltip for a group header: title, body.
function D.bookGroupTooltip(g, mode)
  if not g then return "", nil end
  local body = { "Owned " .. fmtInt(g.owned or 0) .. " of " .. fmtInt(g.total or 0) .. ". Seen " .. fmtInt(g.seen or 0) .. "." }
  if mode == "dungeon" then
    if g.id == "starter" then
      body[#body + 1] = { "The three starter squads and their evolved forms.", "dim" }
    elseif g.id == "retired" then
      body[#body + 1] = { "No longer drops anywhere. Yours still plays.", "dim" }
    else
      body[#body + 1] = { "Creatures that drop here or stand on its floors. A creature can be in more than one dungeon.", "dim" }
    end
  end
  return g.name, body
end
