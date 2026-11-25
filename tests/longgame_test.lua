local T, ns = ...
-- #83, the long game: level caps 30 / 40 / 50 and the 4-star tier (DESIGN.md "Team", "Roster").
local P = ns.Progression

-- The stat rule before #83: linear from range[1] at level 1 to range[2] at the cap, then a quarter of that slope a level.
local function oldStat(range, level, cap)
  if type(range) == "number" then return range end
  if level <= cap then
    local t = (level - 1) / (cap - 1)
    if t > 1 then t = 1 end
    return math.floor(range[1] + (range[2] - range[1]) * t + 0.5)
  end
  return math.floor(range[2] + (range[2] - range[1]) / (cap - 1) * 0.25 * (level - cap) + 0.5)
end

T.test("caps by rarity: 1 star 15, 2 stars 30, 3 stars 40, 4 stars 50", function()
  T.eq(ns.RarityCap, { [1] = 15, [2] = 30, [3] = 40, [4] = 50 })
  T.eq(P.maxLevel("kobold_vermin"), 15)
  T.eq(P.maxLevel("orc_peon"), 30)
  T.eq(P.maxLevel("hogger"), 40)
  T.eq(P.maxLevel("hogger_ascended"), 50)
  -- The limit break stays on top: +10 in two steps of five.
  T.eq(P.levelCap({ key = "orc_peon", level = 30, limitBreak = 10 }), 40)
end)

T.test("no creature is weaker at any level than before #83, and none differs where it could level before", function()
  for key, c in pairs(ns.Creatures) do
    local span = P.statLevel(key)
    for level = 1, c.maxLevel + 10 do
      local entry = { key = key, level = level, limitBreak = 10 }
      local now = P.stats(key, level, entry)
      for _, stat in ipairs({ "hp", "atk", "rcv" }) do
        local before = oldStat(c[stat], level, span)
        if level <= span then T.eq(now[stat], before, key .. " " .. stat .. " L" .. level) end
        T.ok(now[stat] >= before, key .. " " .. stat .. " L" .. level .. " lower than before")
      end
    end
  end
end)

T.test("the 4-star tier: the boss recruits' forms and the top evolutions, cap 50 and six latent slots", function()
  local four = {}
  for key, c in pairs(ns.Creatures) do if c.rarity == 4 then four[#four + 1] = key end end
  table.sort(four)
  T.eq(four, { "edwin_vancleef_ascended", "electrocutioner_6000_ascended", "gelihast_ascended", "ghamoo_ra_ascended",
    "hogger_ascended", "kobold_candlekeeper", "mekgineer_thermaplugg_ascended", "murloc_tidecaller", "packleader_nandos",
    "peon_foreman", "rhahkzor_ascended" })
  for _, key in ipairs(four) do
    T.eq(P.maxLevel(key), 50, key)
    T.eq(ns.Latent.slots({ key = key }), 6, key)
    T.ok(#ns.Creatures[key].awakenings >= 4, key .. " awakenings")
  end
  -- Every form of a 3-star boss recruit is 4-star.
  for key, c in pairs(ns.Creatures) do
    local base = c.evolvedFrom and ns.Creatures[c.evolvedFrom]
    if base and base.rarity == 3 then T.eq(c.rarity, 4, key) end
  end
  -- The authored ones keep their stat lines: level 25 is still their old cap's numbers.
  T.eq(P.statLevel("murloc_tidecaller"), 25)
  T.eq(P.stats("murloc_tidecaller", 25).hp, ns.Creatures.murloc_tidecaller.hp[2])
  T.eq(P.statLevel("hogger_ascended"), 30)
end)

T.test("a creature at its old cap has room to grow and keeps its level", function()
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "kobold")
  local e = db.profile.collection[1]
  e.level, e.xp = 20, 0
  local levels = P.addXp(e, P.xpToNext(20))
  T.eq(levels, { 21 })
  T.eq(e.level, 21)
end)

------------------------------------------------------------------------ the curves (#83)

T.test("the XP curve: 30 x level to level 3, a fast climb to level 10, then a factor growing three quarters a level", function()
  T.eq({ P.xpToNext(1), P.xpToNext(2), P.xpToNext(3), P.xpToNext(4), P.xpToNext(7), P.xpToNext(10), P.xpToNext(12), P.xpToNext(20), P.xpToNext(30) },
    { 30, 60, 90, 180, 1890, 6080, 7830, 16650, 31730 })
  for level = 1, 80 do T.ok(P.xpToNext(level + 1) >= P.xpToNext(level), "level " .. level) end
  T.eq(P.xpTotal(1), 0)
  T.eq(P.xpTotal(4), 180)
  T.eq(P.xpTotal(31), 379090)
  -- Training is priced from it: three quarters of a gold per XP (rounded to fives), a gold per XP above the base cap.
  T.eq({ P.trainCost(12) }, { 5875, false })
  T.eq({ P.trainCost(12, 20) }, { 1470, true })
  T.eq(P.trainCostFor({ collection = {} }, { key = "orc_peon", level = 30, limitBreak = 5 }), 31730)
end)

T.test("the Rank curve and its inverse, and the v12 conversion keeps every rank", function()
  local R = ns.Rank
  for r = 1, 2000 do
    T.eq(R.levelAt(R.threshold(r)), r)
    if r > 1 then T.eq(R.levelAt(R.threshold(r) - 1), r - 1) end
  end
  local function oldThreshold(r) local n = r - 1 return n * (50 + 6 * (n - 1)) end
  for oldRank = 1, 400 do
    for _, share in ipairs({ 0, 0.25, 0.5, 0.999 }) do
      local lo, hi = oldThreshold(oldRank), oldThreshold(oldRank + 1)
      local xp = math.floor(lo + share * (hi - lo))
      local newXp, rank = R.fromV12(xp)
      T.eq(rank, oldRank)
      T.eq(R.levelAt(newXp), oldRank, "rank " .. oldRank .. " never goes down")
      local nlo, nhi = R.threshold(oldRank), R.threshold(oldRank + 1)
      T.ok(math.abs((newXp - nlo) / (nhi - nlo) - (xp - lo) / (hi - lo)) < 0.01, "share of the way kept")
    end
  end
  -- Milestones moved down: a v12 rank 72 had 9 of them (5 to 30, 40, 50 and 65); the new table has 10 at or under 72.
  T.eq(select(3, R.fromV12(oldThreshold(72))), 1)
  T.eq(select(3, R.fromV12(oldThreshold(45))), 0)
  T.eq(select(3, R.fromV12(oldThreshold(85))), 1)
  T.eq(select(3, R.fromV12(oldThreshold(100))), 0)
  T.eq(select(3, R.fromV12(oldThreshold(60))), 1)
  local total = 0
  for _, m in ipairs(R.MILESTONES) do total = total + m.candles end
  T.eq(total, 11)
end)

T.test("save v13: creatures keep their levels and their share of the way; the rank stays and owed Candles pay once", function()
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "kobold")
  local p = db.profile
  local lead = p.collection[1]
  lead.level, lead.xp = 10, 150          -- half of the old 300 to level 11
  local capped = p.collection[2]
  capped.level, capped.xp = 20, 0        -- at the old 2-star cap
  local oldTh = function(r) local n = r - 1 return n * (50 + 6 * (n - 1)) end
  p.adventurerRank = { xp = oldTh(62) + 100, rest = 0 }
  db.version = 12
  local m = ns.Game.init(ns.Util.deepCopy(db))
  T.eq(m.version, ns.Save.CURRENT)
  local mp = m.profile
  T.eq(mp.collection[1].level, 10)
  T.eq(mp.collection[1].xp, math.floor(150 / 300 * P.xpToNext(10)))
  T.eq({ mp.collection[2].level, mp.collection[2].xp }, { 20, 0 })
  T.eq(ns.Rank.summary(mp).rank, 62)
  T.eq(mp.adventurerRank.owed, nil)
  local function rankGrants(d)
    local n = 0
    for _, l in ipairs(ns.Economy.summary(d).log) do if l.source == "rankWelcome" then n = n + l.amount end end
    return n
  end
  T.eq(rankGrants(m), 1, "the milestone that moved from 65 to 60, under rank 62")
  T.eq(#ns.Game.teams(m), 7, "rank 62 keeps both rank team slots (10 and 30)")
  T.eq(ns.Profile.loadoutMax(mp), 3, "and the rank 20 supply slot")
  -- A reload pays nothing more.
  local again = ns.Game.init(m)
  T.eq(rankGrants(again), 1)
  T.eq(ns.Economy.balance(again), ns.Economy.balance(m))
  -- The same save without a version bump (already v13) converts nothing.
  local fresh = ns.Game.init(ns.Util.deepCopy(m))
  T.eq(fresh.profile.collection[1].xp, mp.collection[1].xp)
end)
