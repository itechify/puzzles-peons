local T, ns = ...
-- Review 2, the Kobold squad's endgame (DESIGN.md "Review 2: the Tunnel Breaker"): after both limit breaks, at 48, the
-- Tunnel Warden takes a late step to the Tunnel Breaker, who trades Shore Up's shield for a Frost strike and Fire orbs.
local Board, Game, P, C = ns.Board, ns.Game, ns.Progression, ns.Creatures

T.test("review 2: the Tunnel Warden steps to the Tunnel Breaker at 48 (both limit breaks) for a Rime Pearl and 2,000 gold", function()
  local warden, breaker = C.kobold_tunneler_ascended, C.kobold_tunneler_breaker
  T.eq({ warden.rarity, warden.maxLevel, warden.evolvesTo, warden.evolveItem, warden.evolveGold, warden.evolveAtCap },
    { 3, 40, "kobold_tunneler_breaker", "frost_essence", 2000, 8 })
  T.eq({ breaker.rarity, breaker.maxLevel, breaker.evolvedFrom, breaker.evolvesTo, breaker.family, breaker.attr, breaker.sub },
    { 4, 50, "kobold_tunneler_ascended", nil, "kobold", "frost", "fire" })
  -- 48 is past Maraudon's rows (44 to 46) and every stage before the Temple's main stage.
  T.eq(P.evolveLevel("kobold_tunneler_ascended"), 48)
  T.eq(P.evolveLevel("kobold_tunneler"), 12, "the Tunneler's first step is unchanged")
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  local p = db.profile
  local uid = p.teams[1][2]
  local e = p.collection[uid]
  T.eq(e.key, "kobold_tunneler")
  e.key = "kobold_tunneler_ascended"
  p.items.frost_essence, p.gold = 1, 5000
  e.limitBreak, e.level = 5, 45
  T.eq(select(2, P.canEvolve(p, e)), "notMaxLevel", "one limit break is not enough")
  e.limitBreak, e.level = 10, 47
  T.eq(select(2, P.canEvolve(p, e)), "notMaxLevel", "a level short")
  e.level = 48
  T.eq(P.canEvolve(p, e), true)
  T.ok(Game.evolve(db, uid))
  T.eq({ e.key, e.level, p.gold, p.items.frost_essence or 0 }, { "kobold_tunneler_breaker", 48, 3000, 0 })
  T.eq(ns.Describe.evolveNeeds("kobold_tunneler_ascended"), "Needs: level 48 (limit breaks first) + Rime Pearl")
  -- Just above the Warden at the retained level and a little more at 50; never drawn or contracted.
  for _, at in ipairs({ { 48, 1.0, 1.03 }, { 50, 1.02, 1.06 } }) do
    local a = P.stats("kobold_tunneler_breaker", at[1])
    local b = P.stats("kobold_tunneler_ascended", at[1], { key = "kobold_tunneler_ascended", level = at[1], limitBreak = 10 })
    for _, stat in ipairs({ "hp", "atk" }) do
      T.ok(a[stat] > b[stat] * at[2] and a[stat] < b[stat] * at[3], "Breaker " .. stat .. " at " .. at[1])
    end
  end
  T.eq(ns.Draws.eligible("kobold_tunneler_breaker"), false)
  T.eq(P.contractable("kobold_tunneler_breaker"), false)
end)

T.test("review 2: Rockfall is a 4x Frost strike and 3 Fire orbs at Shore Up's cooldown; no shield", function()
  local shore = ns.Actives[C.kobold_tunneler_ascended.active]
  local cave = ns.Actives[C.kobold_tunneler_breaker.active]
  T.eq({ cave.name, cave.cd }, { "Rockfall", shore.cd })
  T.eq(cave.effects, { { kind = "strike", atkMult = 4, attr = "frost" }, { kind = "spawn", type = "fire", n = 3 } })
  T.eq(ns.Leaders[C.kobold_tunneler_breaker.leader].name, "Breaker's Ground")
  for _, s in ipairs({ C.kobold_tunneler_breaker.name, cave.name, C.kobold_tunneler_breaker.flavor }) do
    T.ok(not s:find("[^%z\1-\127]"), "ASCII: " .. s)
  end
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  T.openStages(db.profile)
  local run = assert(Game.startRun(db, "elwynn", 48))
  run.team[2].active, run.team[2].cd = cave.key, 0
  local hp = run.enemies[1].hp
  local fire = Board.counts(run.board).fire or 0
  T.ok(Game.useActive(db, 2))
  T.ok(run.enemies[1].hp < hp or run.enemies[1].dead, "the strike lands")
  T.ok((Board.counts(run.board).fire or 0) > fire, "Fire orbs appear")
  T.eq(run.status.shield, nil, "no shield")
end)

T.test("#104: the Tunnel Breaker has its own verified art, not the Warden's", function()
  local art, warden = ns.EvolutionArt.kobold_tunneler_breaker, ns.EvolutionArt.kobold_tunneler_ascended
  T.ok(art, "a row from tools/extract/build_evolution_art.py")
  T.eq({ art.display, art.baseDisplay, art.model, art.fallback }, { 129961, warden.display, "creature\\koboldmale\\koboldmale.m2", nil })
  T.eq(C.kobold_tunneler_breaker.asset, "kobold_tunneler_breaker")
  T.eq(C.kobold_tunneler_breaker.icon, "Interface\\Icons\\inv_hammer_19")
  T.eq(ns.AssetIds.creatures.kobold_tunneler_breaker, art)
  T.ok(C.kobold_tunneler_breaker.icon ~= C.kobold_tunneler_ascended.icon, "its own portrait")
end)
