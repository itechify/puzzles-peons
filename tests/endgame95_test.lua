local T, ns = ...
-- #95, endgame balance (DESIGN.md "Endgame balance (#95)"): the Tunnel Warden's trimmed shield, the Shire Steward's late
-- step to the Shire Marshal (the Peon squad's answer to Maraudon's waters) and the tournament rotation (tournament_test.lua).
local Board, Game, P, C = ns.Board, ns.Game, ns.Progression, ns.Creatures

T.test("#95: the Tunnel Warden's Shore Up shields 40% for 2 turns every 6; the Tunneler's Dig In keeps 50% every 7", function()
  local shore, dig = ns.Actives[C.kobold_tunneler_ascended.active], ns.Actives[C.kobold_tunneler.active]
  T.eq({ shore.name, shore.cd, shore.effects }, { "Shore Up", 6, { { kind = "shield", reduce = 0.4, turns = 2 } } })
  T.eq({ dig.name, dig.cd, dig.effects }, { "Dig In", 7, { { kind = "shield", reduce = 0.5, turns = 2 } } })
  -- About 7% less a turn than Dig In (0.133 against 0.143), on a quicker cooldown.
  T.ok(math.abs(0.4 * 2 / 6 - 0.5 * 2 / 7) < 0.011)
end)

T.test("#95: the Shire Steward steps to the Shire Marshal after one limit break (45) for a Holy essence and 2,000 gold", function()
  local steward, marshal = C.human_peasant_ascended, C.human_peasant_marshal
  T.eq({ steward.rarity, steward.maxLevel, steward.evolvesTo, steward.evolveItem, steward.evolveGold, steward.evolveAtCap },
    { 3, 40, "human_peasant_marshal", "holy_essence", 2000, 5 })
  T.eq({ marshal.rarity, marshal.maxLevel, marshal.evolvedFrom, marshal.evolvesTo, marshal.family, marshal.attr, marshal.sub },
    { 4, 50, "human_peasant_ascended", nil, "peon", "holy", nil })
  T.eq(P.evolveLevel("human_peasant_ascended"), 45, "the Steward's cap plus one limit break")
  T.eq(P.evolveLevel("kobold_vermin_ascended"), 40, "the Candle Guard's step still waits for both")
  T.eq(P.evolveLevel("human_peasant"), 12, "the Peasant's first step is unchanged")
  local db = Game.init(nil)
  Game.chooseStarter(db, "peon")
  local p = db.profile
  local uid = p.teams[1][2]
  local e = p.collection[uid]
  T.eq(e.key, "human_peasant")
  e.key = "human_peasant_ascended"
  p.items.holy_essence, p.gold = 1, 5000
  e.level = 40
  T.eq(select(2, P.canEvolve(p, e)), "notMaxLevel", "at its first cap, no step")
  e.limitBreak, e.level = 5, 44
  T.eq(select(2, P.canEvolve(p, e)), "notMaxLevel", "one limit break, a level short")
  e.level = 45
  T.eq(P.canEvolve(p, e), true)
  T.ok(Game.evolve(db, uid))
  T.eq({ e.key, e.level, p.gold, p.items.holy_essence or 0 }, { "human_peasant_marshal", 45, 3000, 0 })
  T.eq(P.levelCap(e), 55, "a 4-star's cap of 50 and the limit break it brought")
  T.eq(ns.Describe.evolveNeeds("human_peasant_ascended"), "Needs: level 45 (limit breaks first) + Dawn Crystal")
  -- About a tenth above the Steward at the retained level and a sixth at 50; an evolved form: never drawn, contracted or stocked.
  for _, at in ipairs({ { 45, 1.08, 1.12 }, { 50, 1.14, 1.19 } }) do
    local a = P.stats("human_peasant_marshal", at[1])
    local b = P.stats("human_peasant_ascended", at[1], { key = "human_peasant_ascended", level = at[1], limitBreak = 10 })
    for _, stat in ipairs({ "hp", "atk", "rcv" }) do
      T.ok(a[stat] > b[stat] * at[2] and a[stat] < b[stat] * at[3], "Marshal " .. stat .. " at " .. at[1])
    end
  end
  T.eq(ns.Draws.eligible("human_peasant_marshal"), false)
  T.eq(P.contractable("human_peasant_marshal"), false)
  T.eq(marshal.awakenings, steward.awakenings, "the Steward's five, the most a form has")
  T.ok(ns.AssetIds.creatures.human_peasant_marshal and ns.AssetIds.creatures.human_peasant_marshal.display == 1859,
    "its verified display (tools/extract/evolution-assets.json)")
end)

T.test("#95: Muster the Shire is the Steward's Call to Arms at its cooldown plus Poison orbs to Holy", function()
  local call = ns.Actives[C.human_peasant_ascended.active]
  local muster = ns.Actives[C.human_peasant_marshal.active]
  T.eq(muster.name, "Muster the Shire")
  T.eq(muster.cd, call.cd)
  T.eq(#muster.effects, #call.effects + 1)
  for i, eff in ipairs(call.effects) do T.eq(muster.effects[i], eff) end
  T.eq(muster.effects[#muster.effects], { kind = "convert", from = "poison", to = "holy" })
  -- No other skill converts from Poison (the balance bot uses this skill on Call to Arms' own terms).
  for key, a in pairs(ns.Actives) do
    for _, eff in ipairs(a.effects or {}) do
      if eff.kind == "convert" and eff.from == "poison" then T.eq(key, "human_peasant_marshal_call") end
    end
  end
  local leader, base = ns.Leaders[C.human_peasant_marshal.leader], ns.Leaders[C.human_peasant_ascended.leader]
  T.eq(leader.name, "Marshal's Watch")
  T.eq(#leader.effects >= #base.effects, true)
end)

local function marshalRun(poison)
  local db = Game.init(nil)
  Game.chooseStarter(db, "peon")
  db.profile.tutorial.drag = true
  T.openStages(db.profile)
  local run = assert(Game.startRun(db, "elwynn", 95))
  run.team[2].active, run.team[2].cd = "human_peasant_marshal_call", 0
  run.board = Board.fromRows({ "FINLDH", "DHLNFI", "LFHDIN", "INDHLF", "NDIFHL" })
  for _, i in ipairs(poison or {}) do run.board.cells[i] = "poison" end
  return db, run
end

T.test("#95: Muster the Shire turns every Poison orb Holy and raises ATK; with none it is Call to Arms", function()
  local db, run = marshalRun({ 3, 8, 30 })
  T.eq(Board.counts(run.board).poison, 3)
  local holy = Board.counts(run.board).holy or 0
  local ok, events = Game.useActive(db, 2)
  T.ok(ok)
  T.eq(Board.counts(run.board).poison or 0, 0)
  T.eq(Board.counts(run.board).holy, holy + 3)
  for _, i in ipairs({ 3, 8, 30 }) do T.eq(run.board.cells[i], "holy") end
  T.eq(run.status.buffs[1].atkMult, 1.5)
  -- No Poison: the board is untouched and the buff is the same.
  local db2, run2 = marshalRun()
  local before = ns.Util.deepCopy(run2.board.cells)
  T.ok(Game.useActive(db2, 2))
  T.eq(run2.board.cells, before)
  T.eq(run2.status.buffs, run.status.buffs)
  T.ok(events)
end)

T.test("#95: Landslide is x1.25 on Maraudon's main stage (Heroic included); his Earth Song Falls keeps its numbers", function()
  local main, falls
  for _, spec in ipairs(ns.Dungeons.maraudon.floors) do if spec.boss == "landslide" then main = spec end end
  for _, spec in ipairs(ns.Stages.get("maraudon", "earth_song_falls").floors) do if spec.boss == "landslide" then falls = spec end end
  T.eq({ main.bossScale, main.scale }, { 1.25, 0.8 })
  T.eq({ falls.bossScale, falls.scale }, { 0.8, 0.72 })
  T.eq({ ns.Enemies.landslide.hp, ns.Enemies.landslide.atk, ns.Enemies.landslide.attr }, { 55450, 2165, "holy" })
end)
