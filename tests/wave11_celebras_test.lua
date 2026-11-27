local T, ns = ...
-- Wave 11 (#105): Celebras's 4-star form comes like his Maraudon peers': level 45 and a trophy from Maraudon's first
-- clear (the Scepter of Celebras). And the invariant the review asked for: every drawable 3-star has a 4-star form.
local Game, Profile, Stages, Progression = ns.Game, ns.Profile, ns.Stages, ns.Progression

T.test("#105: every drawable 3-star has a 4-star form", function()
  local threes = ns.Draws.pool().byRarity[3]
  T.ok(#threes >= 10, "the pool has 3-stars")
  for _, key in ipairs(threes) do
    local choices = Progression.evolutionChoices(key)
    T.ok(#choices >= 1, key .. " has a form")
    local four = false
    for _, target in ipairs(choices) do
      local c = ns.Creatures[target]
      T.ok(c and c.evolvedFrom == key, target .. " is " .. key .. "'s form")
      if c and c.rarity == 4 then four = true end
    end
    T.ok(four, key .. " evolves into a 4-star")
  end
end)

T.test("#105: Celebras evolves at level 45 with the Scepter of Celebras from Maraudon's first clear", function()
  local c = ns.Creatures.celebras
  T.eq(c.evolvesTo, "celebras_ascended")
  T.eq(c.evolveItem, "scepter_of_celebras")
  -- Level 45 as written, like Theradras's: Progression.evolveLevel holds it at the 3-star cap (40), so all three Maraudon
  -- and Zul'Farrak boss forms are ready at the cap with their trophy.
  T.eq(c.evolveLevel, ns.Creatures.princess_theradras.evolveLevel)
  T.eq(Progression.evolveLevel("celebras"), Progression.evolveLevel("princess_theradras"))
  T.eq(Progression.evolveLevel("celebras"), ns.Creatures.celebras.maxLevel)
  local item = ns.Items.scepter_of_celebras
  T.eq(item.kind, "trophy"); T.eq(item.dungeon, "maraudon")
  T.eq(ns.Dungeons.maraudon.rewards.trophy, "gemshard_heart")
  T.eq(ns.Dungeons.maraudon.rewards.trophy2, "scepter_of_celebras")
  T.eq(ns.Describe.itemUse("scepter_of_celebras"), "Evolves Celebras the Redeemed")
  T.eq(ns.Describe.itemUse("gemshard_heart"), "Evolves Princess Theradras")

  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc")
  db.profile.tutorial.drag = true
  local p = db.profile
  local uid = Profile.addCreature(p, "celebras", 0)
  p.collection[uid].level = Progression.evolveLevel("celebras")
  p.gold = 20000
  T.eq({ Progression.canEvolve(p, p.collection[uid]) }, { false, "missingItem" })
  -- Maraudon's first clear pays both trophies; a later clear pays neither again.
  p.dungeons.maraudon = { unlocked = true, clears = 0 }
  Stages.markCleared(p.dungeons.maraudon, "maraudon")
  assert(Game.startRun(db, "maraudon", 105))
  Game._finishRun(db, "victory", {})
  T.eq(p.items.scepter_of_celebras, 1); T.eq(p.items.gemshard_heart, 1)
  assert(Game.startRun(db, "maraudon", 106))
  Game._finishRun(db, "victory", {})
  T.eq(p.items.scepter_of_celebras, 1)
  -- Below his cap he waits; at it, with the Scepter and the gold, he evolves, and the Gemshard Heart stays for Theradras.
  local at = Progression.evolveLevel("celebras")
  p.collection[uid].level = at - 1
  T.eq({ Progression.canEvolve(p, p.collection[uid]) }, { false, "notMaxLevel" })
  p.collection[uid].level = at
  local gold = p.gold
  T.eq(Game.evolve(db, uid), true)
  T.eq(p.collection[uid].key, "celebras_ascended")
  T.eq(ns.Creatures.celebras_ascended.rarity, 4)
  T.eq(p.items.scepter_of_celebras, 0); T.eq(p.items.gemshard_heart, 1)
  T.eq(p.gold, gold - 4000)
end)

T.test("#105: a save that cleared Maraudon before the Scepter existed gets it on its next normal win, once", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold")
  db.profile.tutorial.drag = true
  local p = db.profile
  -- A wave 10 save: Maraudon cleared (both its first clear and its Gemshard Heart behind it), no Scepter.
  p.dungeons.maraudon = { unlocked = true, clears = 0 }
  Stages.markCleared(p.dungeons.maraudon, "maraudon")
  assert(Game.startRun(db, "maraudon", 201))
  Game._finishRun(db, "victory", {})
  p.items.scepter_of_celebras, p.items.gemshard_heart = nil, 0
  -- Loading does not pay it (repair never grants rewards).
  Profile.repair(p)
  T.eq(p.items.scepter_of_celebras, nil)
  -- The next normal win does.
  assert(Game.startRun(db, "maraudon", 202))
  Game._finishRun(db, "victory", {})
  T.eq(p.items.scepter_of_celebras, 1)
  T.eq(p.items.gemshard_heart, 0)
  -- Spent on the evolution it is 0, and later wins do not pay it again.
  p.items.scepter_of_celebras = 0
  assert(Game.startRun(db, "maraudon", 203))
  Game._finishRun(db, "victory", {})
  T.eq(p.items.scepter_of_celebras, 0)
end)
