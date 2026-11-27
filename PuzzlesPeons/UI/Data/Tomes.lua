local ADDON, ns = ...
-- ns.UI.Data, Tomes of Knowledge (#87): what the Tomes panel on Team shows and does (UI/Screens/TeamTomes.lua). Reads the core
-- (Core/Tomes.lua) and commits through D.game; the panel never changes game state itself.
local D, T = ns.UI.Data, ns.Tomes
local fmt = ns.Util.fmtThousands

local REASONS = {
  noTome = "You have none of those.",
  unknownTome = "That is not a tome.",
  maxLevel = "Already at its level cap. A limit break opens more room.",
  tomeRank = "The Scribe opens at Adventurer Rank " .. fmt(T and T.OPEN_RANK or 30) .. ".",
  scribeWeek = "The Scribe's ink is spent until the weekly reset.",
  missingMaterial = "The Scribe needs " .. fmt(T and T.SCRIBE_ESSENCES or 25) .. " essences of one colour.",
  noClock = "The Scribe needs the server clock.",
  full = "You cannot hold any more Minor Tomes.",
}
function D.tomeReason(code)
  return REASONS[code] or D.reason(code)
end

-- The short name a row uses: "Greater Tome" for "Greater Tome of Knowledge".
function D.tomeShort(key)
  return (D.itemName(key):gsub(" of Knowledge$", ""))
end

-- Held, in all: { count, xp, rows = { { key, name, icon, xp, held } ... } }, smallest first.
function D.tomesHeld()
  local p = D.profile()
  local rows, n, xp = {}, 0, 0
  if p and T then
    for _, key in ipairs(T.order()) do
      local held = T.held(p, key)
      rows[#rows + 1] = { key = key, name = D.tomeShort(key), icon = D.itemIcon(key), xp = T.xp(key), held = held }
      n, xp = n + held, xp + held * T.xp(key)
    end
  end
  return { count = n, xp = xp, rows = rows }
end

-- The panel's view of one creature: { uid, name, key, level, cap, toCap (XP it can still take), atCap, bench (#102: at its
-- cap, D.tomeBenchPick's creature or nil), rows, scribe }.
-- Each row: { key, name, icon, xp, held, one (the quote for one tome), all (the quote for as many as it can use), can, reason }.
function D.tomes(uid)
  local e = D.entry(uid)
  if not (e and T) then return nil end
  local out = { uid = uid, key = e.key, name = D.name(e.key), level = e.level, cap = ns.Progression.levelCap(e),
    toCap = T.xpToCap(e), rows = {} }
  out.atCap = out.toCap <= 0
  if out.atCap then out.bench = D.tomeBenchPick(uid) end -- #102
  for _, key in ipairs(T.order()) do
    local held = T.held(D.profile(), key)
    local one, why = T.quote(ns.db, uid, key, 1)
    local all = held > 0 and T.quote(ns.db, uid, key, nil) or nil
    out.rows[#out.rows + 1] = { key = key, name = D.tomeShort(key), icon = D.itemIcon(key), xp = T.xp(key), held = held,
      one = one, all = all, can = one ~= nil, reason = (not one) and D.tomeReason(why) or nil }
  end
  out.scribe = D.scribe()
  return out
end

-- #102: a bench creature (off the active team) that can still take tome XP, for the panel's "Feed a bench creature" when
-- the selected one is at its cap: the highest level with room, then the rarest, then the oldest. { uid, name, level, cap,
-- toCap } or nil.
function D.tomeBenchPick(exceptUid)
  local p = D.profile()
  if not (p and T and type(p.collection) == "table") then return nil end
  local team = {}
  for _, uid in ipairs(ns.Profile.teamUids(p)) do team[uid] = true end
  local best, bestE
  for _, uid in ipairs(ns.Profile.uids(p)) do
    local e = p.collection[uid]
    local c = e and ns.Creatures[e.key]
    if c and uid ~= exceptUid and not team[uid] and T.xpToCap(e) > 0 then
      local better = not bestE
        or (e.level or 1) > (bestE.level or 1)
        or ((e.level or 1) == (bestE.level or 1) and (c.rarity or 0) > (ns.Creatures[bestE.key].rarity or 0))
      if better then best, bestE = uid, e end
    end
  end
  if not best then return nil end
  return { uid = best, name = D.name(bestE.key), level = bestE.level or 1, cap = ns.Progression.levelCap(bestE),
    toCap = T.xpToCap(bestE) }
end

-- The Scribe's line: { open, rank, left, essence, essenceName, have, cost, max, can, reason }.
function D.scribe()
  if not (T and ns.Game.scribeQuote) then return nil end
  local q = ns.Game.scribeQuote(ns.db, D.now())
  local out = { open = q.open, rank = q.rank, left = q.left, essence = q.essence, essenceName = q.essence and D.itemName(q.essence) or nil,
    have = q.have, cost = q.cost, max = q.max, weekly = T.SCRIBE_WEEKLY }
  out.can = q.open and q.max > 0
  if not q.open then out.reason = D.tomeReason("tomeRank")
  elseif not q.week then out.reason = D.tomeReason("noClock")
  elseif q.left < 1 then out.reason = D.tomeReason("scribeWeek")
  elseif q.have < q.cost then out.reason = D.tomeReason("missingMaterial")
  elseif q.max < 1 then out.reason = D.tomeReason("full") end
  return out
end

-- Feeds `count` of a tome (nil = as many as the creature can use). true, event or nil, reason.
function D.feedTomes(uid, key, count)
  local ok, result = D.game("feedTomes", uid, key, count)
  if not ok then return nil, D.tomeReason(result) end
  if ns.UI.RefreshNav then ns.UI.RefreshNav() end
  return result[1]
end

function D.scribeTome(count)
  -- nil: as many as the essences and the week allow.
  if count == nil then local s = D.scribe(); count = s and math.max(1, s.max) or 1 end
  local ok, result = D.game("scribeTome", D.now(), count)
  if not ok then return nil, D.tomeReason(result) end
  return result[1]
end

-- "Fed 2 Greater Tomes: level 12 to 14." for the panel's message line.
function D.tomeFeedText(ev)
  local name = D.tomeShort(ev.tome)
  local what = ev.count == 1 and ("Fed a " .. name .. ".") or ("Fed " .. fmt(ev.count) .. " " .. name .. "s.")
  if ev.levels > 0 then
    return what .. " Level " .. fmt(ev.from) .. " to " .. fmt(ev.level) .. "."
  end
  return what .. " +" .. fmt(ev.xp) .. " XP."
end
