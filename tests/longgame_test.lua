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

-- Review 2: Celebras was the one 3-star in the draw pool with no form, and the economy model's seed 3 (which draws him
-- first in every squad) ran hours behind the other seeds (DESIGN.md "Review 2: Celebras's form").
T.test("every 3-star in the draw pool has a 4-star form; Celebras's comes with Nature essence at 12", function()
  for _, key in ipairs(ns.Draws.pool().byRarity[3]) do
    local forms = P.evolutionChoices(key)
    T.ok(#forms >= 1, key .. " has a form")
    for _, f in ipairs(forms) do T.eq(ns.Creatures[f].rarity, 4, key .. " -> " .. f) end
  end
  local c = ns.Creatures.celebras
  T.eq(c.evolvesTo, "celebras_ascended")
  T.eq(c.evolveItem, "nature_essence")
  T.eq(P.evolveLevel("celebras"), 12)
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, "murloc")
  local r = ns.Profile.recruit(db.profile, "celebras", "draw")
  local e = db.profile.collection[r.uid]
  e.level = 12
  db.profile.gold, db.profile.items.nature_essence = 1000, 1
  T.ok(ns.Game.evolve(db, r.uid))
  T.eq(e.key, "celebras_ascended")
  T.eq(db.profile.gold, 0)
  T.eq(P.maxLevel(e.key), 50)
end)

T.test("the 4-star tier: the boss recruits' forms and the top evolutions, cap 50 and six latent slots", function()
  local four = {}
  for key, c in pairs(ns.Creatures) do if c.rarity == 4 then four[#four + 1] = key end end
  table.sort(four)
  T.eq(four, { "amnennar_ascended", "archaedas_ascended",
    "celebras_ascended", -- review 2: Maraudon's redeemed keeper
    "edwin_vancleef_ascended", "electrocutioner_6000_ascended",
    "emperor_thaurissan_ascended", -- #92
    "gahz_rilla_ascended", -- #91: Zul'Farrak's
    "gelihast_ascended", "ghamoo_ra_ascended", -- #86: the Downs' and Uldaman's
    "grand_commander_mograine", "grand_inquisitor_whitemane", -- #85: the Scarlet Cathedral's pair
    "hogger_ascended", "human_peasant_marshal", -- #95: the Shire Steward's late step
    "kobold_candlekeeper", "kobold_tunneler_breaker", -- review 2: the Tunnel Warden's late step
    "lord_incendius_ascended", -- #92
    "mekgineer_thermaplugg_ascended", "murloc_tidecaller", "packleader_nandos",
    "peon_foreman", "princess_theradras_ascended", -- #91: Maraudon's
    "rhahkzor_ascended", "shade_eranikus_ascended" }) -- #92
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

T.test("the XP curve: the early table to level 11, then the long-game curve, flat from 13 to 17 (wave 8)", function()
  T.eq({ P.xpToNext(1), P.xpToNext(2), P.xpToNext(3), P.xpToNext(4), P.xpToNext(7), P.xpToNext(10), P.xpToNext(11),
    P.xpToNext(12), P.xpToNext(13), P.xpToNext(16), P.xpToNext(17), P.xpToNext(18), P.xpToNext(20), P.xpToNext(30) },
    { 30, 60, 100, 160, 420, 540, 560, 7560, 12620, 12620, 12620, 13770, 16200, 31050 })
  for level = 1, 80 do T.ok(P.xpToNext(level + 1) >= P.xpToNext(level), "level " .. level) end
  -- From level 17 on it is #83's curve, unchanged.
  for level = 17, 60 do T.eq(P.xpToNext(level), math.floor(22.5 * level * (level + 16) / 10 + 0.5) * 10, "level " .. level) end
  T.eq(P.xpTotal(1), 0)
  T.eq(P.xpTotal(4), 190)
  T.eq(P.xpTotal(12), 3440)
  T.eq(P.xpTotal(31), 358980)
  -- Training is priced from it: half a gold per XP on the early table's levels, three quarters from level 12 (rounded to
  -- fives), a gold per XP above the base cap.
  T.eq({ P.trainCost(7) }, { 210, false })
  T.eq({ P.trainCost(11) }, { 280, false })
  T.eq({ P.trainCost(12) }, { 5670, false })
  T.eq({ P.trainCost(12, 20) }, { 1420, true })
  T.eq({ P.trainCost(13) }, { 9465, false })
  T.eq(P.trainCostFor({ collection = {} }, { key = "orc_peon", level = 30, limitBreak = 5 }), 31050)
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

------------------------------------------------------------------------ the economy (#80)

local function team(starter)
  local db = ns.Game.init(nil)
  ns.Game.chooseStarter(db, starter or "kobold")
  db.profile.tutorial.drag = true
  return db, db.profile
end

T.test("bulk Training buys exactly what single Trains would, in one commit and one event", function()
  local a, pa = team()
  local b, pb = team()
  for _, p in ipairs({ pa, pb }) do
    p.gold = 60000
    p.collection[1].level, p.collection[1].xp = 14, 123
    p.collection[2].level = 5   -- far below the highest: the catch-up price until it gets close
  end
  -- Singles on a, one bulk commit on b.
  local singles, spent = 0, 0
  while singles < 9 do
    local ok, ev = ns.Game.train(a, 2)
    if not ok then break end
    singles, spent = singles + 1, spent + ev[1].cost
  end
  local q = ns.Game.trainQuote(b, 2, 9)
  T.eq({ q.from, q.to, q.levels, q.cost }, { 5, 5 + singles, singles, spent })
  T.eq(pb.collection[2].level, 5, "a quote changes nothing")
  local ok, ev = ns.Game.trainLevels(b, 2, 9)
  T.ok(ok)
  T.eq(#ev, 1)
  T.eq({ ev[1].type, ev[1].from, ev[1].level, ev[1].levels, ev[1].cost }, { "levelUp", 5, 5 + singles, singles, spent })
  T.eq(pb.gold, pa.gold)
  T.eq(pb.collection[2].level, pa.collection[2].level)
  -- nil = as many as the gold and the cap allow; XP toward the next level is kept.
  pb.gold = 10 ^ 9
  T.ok(ns.Game.trainLevels(b, 1))
  T.eq(pb.collection[1].level, P.levelCap(pb.collection[1]))
  T.eq(pb.collection[1].xp, 0, "at the cap XP clears, as with Train")
  T.eq(select(2, ns.Game.trainLevels(b, 1)), "maxLevel")
  pb.gold = 0
  T.eq(select(2, ns.Game.trainLevels(b, 3)), "gold")
  b.run = {}
  T.eq(select(2, ns.Game.trainLevels(b, 3)), "inRun")
end)

T.test("at the cap, the sinks still open: the limit break with what it needs, then plus points", function()
  local db, p = team()
  local e = p.collection[1]
  T.eq(ns.Game.capSinks(db, 1), nil, "it can still train")
  e.level = P.levelCap(e)
  local sinks = ns.Game.capSinks(db, 1)
  T.eq(sinks[1].kind, "limitBreak")
  T.eq({ sinks[1].item, sinks[1].count, sinks[1].have, sinks[1].can }, { "fire_essence", 5, 0, false })
  T.eq(sinks[1].gold, P.limitCost(e).gold)
  T.eq(sinks[2].kind, "plus")
  e.limitBreak, e.level = 10, P.maxLevel(e.key) + 10
  T.eq(ns.Game.capSinks(db, 1)[1].kind, "plus")
  -- The limit break's price follows the curve at the rarity cap; the second is twice the first.
  T.eq(P.limitCost({ key = "orc_peon", level = 30 }).gold, 15500)
  T.eq(P.limitCost({ key = "orc_peon", level = 35, limitBreak = 5 }).gold, 31000)
end)

T.test("one idol roll a run, on its last floor: a main stage at CHANCE, a lead-up stage or daily at CHANCE_STAGE", function()
  local A = ns.Awoken
  T.eq(A.chance({ dungeon = "westfall" }), A.CHANCE)
  T.eq(A.chance({ dungeon = "westfall", stage = "molsen_farm" }), A.CHANCE_STAGE)
  T.ok(A.CHANCE < 0.75 and A.CHANCE_STAGE < A.CHANCE)
  local run = { seed = 9, floor = 1, floors = 3, dungeon = "westfall" }
  local saved = A.CHANCE
  A.CHANCE = 1
  T.eq(A.roll(run), nil, "not on floor 1")
  local s1 = run.awakenRng
  run.floor = 3
  T.eq(A.roll(run), A.ITEM)
  T.ok(run.awakenRng ~= s1, "the stream still moves every floor")
  A.CHANCE = saved
end)

T.test("Feats and bounties pay materials of the leader's colour; the Quartermaster's Idol costs 25", function()
  local db, p = team("murloc")
  T.eq(P.leaderMaterial(p), "frost_essence")
  local events = {}
  p.adventurerRank.xp = ns.Rank.threshold(10)
  ns.Feats.commit(db, events)
  local feat
  for _, ev in ipairs(events) do if ev.type == "feat" and ev.title then feat = ev end end
  T.ok(feat, "the Rank 10 Feat")
  T.eq({ feat.item, feat.materials, feat.idols }, { "frost_essence", ns.Feats.MATERIALS, 0 })
  T.eq(p.items.frost_essence, ns.Feats.MATERIALS)
  T.eq(p.items[ns.Awoken.ITEM], nil)
  local idol
  for _, row in ipairs(ns.Quartermaster.permanent) do if row.item == ns.Awoken.ITEM then idol = row end end
  T.eq(idol.price, 25)
end)
