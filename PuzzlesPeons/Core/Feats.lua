local ADDON, ns = ...
-- #68: Feats use saved milestones and the existing best-combo counter (real matches).
local Feats = {}
ns.Feats = Feats
-- #80: a Feat that pays no Candle pays MATERIALS of the current leader's colour (Progression.leaderMaterial), the material
-- its first limit break needs. It paid 1 Idol of Awakening before #80; Idols are scarce now (Core/Awoken.lua).
Feats.MATERIALS = 3

local tiers = {
  { "seen25", "Field notes", "See 25 creatures", "seen", 25 },
  { "seen50", "Naturalist", "See 50 creatures", "seen", 50 },
  { "seenAll", "Complete field guide", "See every creature", "seenAll", 1, 1 },
  { "owned10", "Creature keeper", "Own 10 Book entries", "owned", 10 },
  { "owned25", "Creature collector", "Own 25 Book entries", "owned", 25 },
  { "owned50", "Creature curator", "Own 50 Book entries", "owned", 50, 1 },
  { "heroics", "Heroic tour", "Win every Heroic", "heroics", 1, 1 },
  { "combo10", "Ten in a row", "Match 10 combos in one move", "combo", 10 },
  { "rank10", "Adventurer", "Reach Adventurer Rank 10", "rank", 10 },
  { "rank30", "Veteran", "Reach Adventurer Rank 30", "rank", 30 },
  { "rank50", "Seasoned adventurer", "Reach Adventurer Rank 50", "rank", 50, 1 },
  { "evolve1", "A new form", "Evolve a creature", "evolved", 1 },
  { "evolve5", "Changing forms", "Evolve 5 different creatures", "evolved", 5 },
  { "evolve10", "Master of forms", "Evolve 10 different creatures", "evolved", 10, 1 },
}

function Feats.candleTotal()
  local total = 0
  for _, f in ipairs(tiers) do total = total + (f[6] or 0) end
  return total
end

local function dungeonCounts(p)
  local cleared, heroics, total = {}, 0, 0
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    local prog = p.dungeons[key]
    if d.heroic then
      total = total + 1
      local medals = p.medals[key]
      if (prog and (tonumber(prog.heroicClears) or 0) > 0) or (medals and medals.heroic) then
        heroics = heroics + 1
      end
    end
    local stages = ns.Stages.list(key)
    local wins = 0
    for _, s in ipairs(stages) do
      if ns.Stages.cleared(p, key, s.key) then wins = wins + 1 end
    end
    cleared[#cleared + 1] = { id = "stages:" .. key, title = d.name,
      text = "Clear every stage", progress = wins, need = #stages }
  end
  return cleared, heroics, total
end

function Feats.list(db, bestCombo)
  local p = db.profile
  local book = ns.Book.counts(p)
  -- Different creatures: #74 keeps duplicates as spare copies, so two copies evolved into the same form count once.
  local evolved, forms = 0, {}
  for _, entry in pairs(p.collection) do
    local c = ns.Creatures[entry.key]
    if c and c.evolvedFrom and not forms[entry.key] then forms[entry.key], evolved = true, evolved + 1 end
  end
  local rows, heroicWins, heroicTotal = dungeonCounts(p)
  local values = { seen = book.seen, owned = book.owned, seenAll = book.seen, heroics = heroicWins,
    combo = math.max(tonumber(p.featBestCombo) or 0, bestCombo or 0),
    rank = ns.Rank.summary(p).rank, evolved = evolved }
  for _, f in ipairs(tiers) do
    local need = f[4] == "seenAll" and book.total or f[4] == "heroics" and heroicTotal or f[5]
    rows[#rows + 1] = { id = f[1], title = f[2], text = f[3], progress = values[f[4]], need = need, candles = f[6] }
  end
  local feats = type(p.feats) == "table" and p.feats or {}
  for _, row in ipairs(rows) do
    row.earned = feats[row.id] == true
    if row.earned then row.progress = row.need end
  end
  return rows
end

-- The same real-combo count the run recap records. Best survives defeat and interrupted runs.
function Feats.observe(p, best)
  local old = tonumber(p.featBestCombo) or 0
  if best and best > old then
    p.featBestCombo = math.min(10, best)
    return old < 10 and best >= 10
  end
end

function Feats.commit(db, events, welcome, now)
  local p = db.profile
  if not p.starter then return end
  local feats = p.feats
  if type(feats) ~= "table" then feats = {}; p.feats = feats end
  local found, candles, paying = {}, 0, 0
  for _, row in ipairs(Feats.list(db)) do
    if not row.earned and row.need > 0 and row.progress >= row.need then
      feats[row.id] = true
      found[#found + 1] = row
      candles = candles + (row.candles or 0)
      if not row.candles then paying = paying + 1 end
    end
  end
  if #found == 0 then return end
  -- Materials, up to the holding limit (Game.grantMaterial caps at 9,999); `idols` stays on the events as 0 so an older
  -- presenter reads it safely.
  local item = ns.Progression.leaderMaterial(p)
  local before = item and (p.items[item] or 0) or 0
  if item and paying > 0 then ns.Game.grantMaterial(db, item, paying * Feats.MATERIALS) end
  local paid = item and ((p.items[item] or 0) - before) or 0
  local ev = ns.Economy.grantMilestone(p, welcome and "featWelcome" or "feat", candles, nil, now)
  if ev then events[#events + 1] = ev end
  if welcome then
    events[#events + 1] = { type = "feat", count = #found, candles = ev and ev.amount or 0, idols = 0,
      item = paid > 0 and item or nil, materials = paid }
    return
  end
  local remaining = ev and ev.amount or 0
  for _, row in ipairs(found) do
    local candle = row.candles and remaining > 0 and 1 or 0
    local mats = not row.candles and math.min(paid, Feats.MATERIALS) or 0
    events[#events + 1] = { type = "feat", title = row.title, candles = candle, idols = 0,
      item = mats > 0 and item or nil, materials = mats }
    remaining, paid = remaining - candle, paid - mats
  end
end
