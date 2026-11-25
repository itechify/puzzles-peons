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
