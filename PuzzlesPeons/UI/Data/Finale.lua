local ADDON, ns = ...
-- The finale's data (#120): when it is due, and what it shows. The finale (UI/Finale.lua) is the shell's own page after
-- the last chain clear. It changes nothing in the game: its "seen" flag is profile.tutorial.finale, a shell flag like the
-- away page's, so it needs no core change and no save version.
local D = ns.UI.Data
local fmtInt = ns.Util.fmtInt
local fmtThousands = ns.Util.fmtThousands

local function chainDone(p)
  local Goals = ns.Goals
  if not (Goals and Goals.chainDone and p and p.starter) then return false end
  local ok, done = pcall(Goals.chainDone, p)
  return ok and done == true
end

-- Has this save cleared the main chain (every chain dungeon's main stage; the Proving Grounds are not part of it)?
function D.finaleEarned()
  return chainDone(D.profile())
end

-- Is the finale due: the chain is done and the finale has not been shown to this save?
function D.finaleDue()
  local p = D.profile()
  if not chainDone(p) then return false end
  return not (type(p.tutorial) == "table" and p.tutorial.finale == true)
end

-- Marks the finale as seen. Only a save that has earned it is marked (the Credits button can show it any time).
function D.finaleSeen()
  local p = D.profile()
  if not chainDone(p) then return end
  if type(p.tutorial) ~= "table" then p.tutorial = {} end
  p.tutorial.finale = true
end

-- Blackrock Depths' painted scenery (Content/StageArt.lua): { tex (the far layer), mid (the middle layer, the same size,
-- or nil), width, height }, or nil without the art.
function D.finaleBackdrop()
  local art = ns.StageArt and ns.StageArt.blackrock_depths
  local layers = art and type(art.layers) == "table" and art.layers or {}
  local far, mid = layers[1], layers[2]
  if not (far and far.tex) then return nil end
  local width, height = tonumber(far.width) or 1024, tonumber(far.height) or 128
  local sameSize = mid and mid.tex and tonumber(mid.width) == width and tonumber(mid.height) == height
    and (tonumber(mid.y) or 0) == (tonumber(far.y) or 0)
  return { tex = far.tex, mid = sameSize and mid.tex or nil, width = width, height = height }
end

-- The active team's own creatures in slot order (keys; holes skipped). The helper is borrowed for one run and is not kept.
function D.finaleTeam()
  local team = D.team()
  local out = {}
  for slot = 1, D.teamSize() do
    local entry = D.entry(team[slot])
    if entry and entry.key and D.def(entry.key) then out[#out + 1] = entry.key end
  end
  return out
end

local function medalCounts(db)
  local Game = ns.Game
  local earned, total = 0, 0
  if not (Game and Game.dungeonMedals) then return earned, total end
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local ok, list = pcall(Game.dungeonMedals, db, key)
    if ok and type(list) == "table" then
      for _, m in ipairs(list) do
        total = total + 1
        if m.earned then earned = earned + 1 end
      end
    end
  end
  return earned, total
end

-- The stats block: { { label, value } } in display order. {} without a save.
function D.finaleStats()
  local db, p = ns.db, D.profile()
  if not (db and p) then return {} end
  local cleared, chain = 0, 0
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local d = ns.Dungeons and ns.Dungeons[key]
    if d and not d.ranked then
      chain = chain + 1
      if ns.Stages.cleared(p, key) then cleared = cleared + 1 end
    end
  end
  local out = { { label = "Dungeons cleared", value = fmtInt(cleared) .. " / " .. fmtInt(chain) } }
  local earned, total = medalCounts(db)
  if total > 0 then out[#out + 1] = { label = "Medals earned", value = fmtInt(earned) .. " / " .. fmtInt(total) } end
  local book = D.bookCounts()
  if (book.total or 0) > 0 then
    out[#out + 1] = { label = "Creatures owned", value = fmtInt(book.owned or 0) .. " / " .. fmtInt(book.total) }
  end
  local rank = D.adventurerRank()
  if rank and rank.rank then out[#out + 1] = { label = "Adventurer Rank", value = fmtInt(rank.rank) } end
  return out
end

------------------------------------------------------------------------ still out there

-- Each source gives one short line, { icon, text }, or nil. They read the same data as the post-chain Next sources (#99,
-- Core/Goals.lua) but say what is left in general, not only what can be done this minute.

local function heroicLine(db)
  local Game = ns.Game
  if not (Game and Game.dungeonMedals) then return nil end
  local left = 0
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local ok, list = pcall(Game.dungeonMedals, db, key)
    if ok and type(list) == "table" then
      for _, m in ipairs(list) do
        if m.id == "heroic" and not m.earned then left = left + 1 end
      end
    end
  end
  if left == 0 then return nil end
  return { icon = D.medalIcon("heroic"),
    text = left == 1 and "1 Heroic dungeon still to win." or (fmtInt(left) .. " Heroic dungeons still to win.") }
end

local function provingLine(db)
  local Game = ns.Game
  if not Game.rankedInfo then return nil end
  for _, key in ipairs(ns.DungeonOrder or {}) do
    local d = ns.Dungeons[key]
    if d and d.ranked and ns.Profile.isUnlocked(db.profile, key) then
      local info = Game.rankedInfo(db, key)
      local icon = D.dungeonIcon and D.dungeonIcon(d) or nil
      if info and info.nextRank then
        return { icon = icon, text = d.name .. ": grade " .. tostring(info.nextRank.id) .. " at " ..
          fmtThousands(info.nextRank.min) .. " points." }
      elseif info and not info.bestRank then
        return { icon = icon, text = d.name .. ": win it for a grade." }
      end
    end
  end
  return nil
end

local function tournamentLine(db)
  local Tour = ns.Tournament
  if not (Tour and Tour.isOpen) then return nil end
  local ok, open = pcall(Tour.isOpen, db.profile)
  if not (ok and open) then return nil end
  return { icon = D.tournamentIcon and D.tournamentIcon() or nil,
    text = "The Ranking Tournament: a new rule every week." }
end

local function formsLine(db)
  local P = ns.Progression
  if not (P and P.evolutionChoices and P.canEvolve) or db.run then return nil end
  local p = db.profile
  local owned, ready, n, first = {}, {}, 0, nil
  for _, e in pairs(p.collection or {}) do owned[e.key] = true end
  for _, uid in ipairs(ns.Profile.uids(p)) do
    local e = p.collection[uid]
    local c = e and ns.Creatures[e.key]
    if c and c.evolvesTo then
      for _, into in ipairs(P.evolutionChoices(e.key)) do
        if ns.Creatures[into] and not owned[into] and not ready[into] and P.canEvolve(p, e, into) then
          ready[into] = true
          n = n + 1
          first = first or into
        end
      end
    end
  end
  if n == 0 then return nil end
  -- A count, never a name: the longest creature name would not fit the line.
  local text = n == 1 and "1 new form you can evolve now." or (fmtInt(n) .. " new forms you can evolve now.")
  return { icon = D.icon(first), text = text }
end

local SOURCES = { heroicLine, provingLine, tournamentLine, formsLine }
D.FINALE_GOALS_MAX = 4

-- Up to four lines of what is left after the chain. A source that errors is skipped.
function D.finaleGoals()
  local db = ns.db
  local out = {}
  if not (db and db.profile) then return out end
  for _, fn in ipairs(SOURCES) do
    local ok, line = pcall(fn, db)
    if ok and type(line) == "table" and line.text then out[#out + 1] = line end
    if #out >= D.FINALE_GOALS_MAX then break end
  end
  return out
end

------------------------------------------------------------------------ release notes

D.RELEASE_NOTES_MAX = 6

-- The newest release notes (Content/Changelog.lua) for the What's new page: { version, lines (at most D.RELEASE_NOTES_MAX) }, or nil.
function D.releaseNotes()
  local log = ns.Changelog
  local top = type(log) == "table" and log[1] or nil
  if type(top) ~= "table" or type(top.version) ~= "string" or type(top.lines) ~= "table" then return nil end
  local lines = {}
  for _, s in ipairs(top.lines) do
    if type(s) == "string" and s ~= "" then lines[#lines + 1] = s end
    if #lines >= D.RELEASE_NOTES_MAX then break end
  end
  if #lines == 0 then return nil end
  return { version = top.version, lines = lines }
end
