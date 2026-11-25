local T, ns = ...
-- Revision 6 (late-game playtest): Arugal's staff evolves Wolf Master Nandos into Packleader Nandos, the
-- evolve-prep "Next:" goal before hard content (Game.leaderEvolution, Game.hardTarget), trophy text, and the
-- short intent wording for narrow intent lines.
local Game, Describe, Progression, Skills, Combat = ns.Game, ns.Describe, ns.Progression, ns.Skills, ns.Combat

local function newDb(starter)
  local db = Game.init(nil)
  Game.chooseStarter(db, starter or "peon")
  db.profile.tutorial.drag = true
  return db
end

local function leaderEntry(db)
  local p = db.profile
  return p.collection[p.teams[p.activeTeam][1]]
end

local function openAll(db, clears)
  for _, k in ipairs(ns.DungeonOrder) do
    db.profile.dungeons[k] = { unlocked = true, clears = clears or 0 }
  end
end

T.test("Packleader Nandos: Arugal's staff, level 12 and 1,000 gold evolve Wolf Master Nandos", function()
  local nandos, pack = ns.Creatures.wolf_master_nandos, ns.Creatures.packleader_nandos
  T.eq(nandos.evolvesTo, "packleader_nandos")
  T.eq(nandos.evolveItem, "arugal_staff")
  T.eq(pack.evolvedFrom, "wolf_master_nandos")
  T.eq(pack.family, "worgen")
  T.eq(pack.asset, nandos.asset, "the same worgen model")
  T.eq(Progression.evolveLevel("wolf_master_nandos"), 12)
  T.eq(Progression.contractable("packleader_nandos"), false, "an evolved form is not a contract target")
  local db = newDb("peon")
  local p = db.profile
  local uid = ns.Profile.addCreature(p, "wolf_master_nandos", 0)
  p.collection[uid].level = 11
  T.eq(select(2, Game.evolve(db, uid)), "notMaxLevel")
  p.collection[uid].level = 12
  T.eq(select(2, Game.evolve(db, uid)), "missingItem")
  p.items.arugal_staff = 1
  p.gold = 999
  T.eq(select(2, Game.evolve(db, uid)), "gold")
  p.gold = 1500
  local ok, ev = Game.evolve(db, uid)
  T.eq(ok, true)
  T.eq(ev[1], { type = "evolve", uid = uid, from = "wolf_master_nandos", key = "packleader_nandos" })
  T.eq(p.collection[uid].level, 12)
  T.eq(p.gold, 500)
  T.eq(p.items.arugal_staff, 0)
end)

T.test("Lord of the Pack beats Master of the Pack, and reaches the x8 cap only with a x2 helper", function()
  local m = { key = "shadowfang_moonwalker", attr = "shadow", sub = "nature", family = "worgen" }
  local function atk(defs, combos)
    local list = {}
    for _, c in ipairs(combos) do list[#list + 1] = { type = c[1], count = c[2] } end
    local sum = Combat.summarize(list)
    return Skills.staticMults(defs, m) * Skills.condAtkMult(defs, m, sum)
  end
  local lord, master = ns.Leaders.lord_of_the_pack, ns.Leaders.master_of_the_pack
  local one, two = { { "shadow", 3 } }, { { "shadow", 3 }, { "shadow", 3 } }
  T.eq(atk(lord, one), 3)
  T.eq(atk(lord, two), 4)
  T.ok(atk(lord, one) > atk(master, one) and atk(lord, two) > atk(master, two), "beats the unevolved leader with and without its condition")
  -- With Moonlit Hunt (Shadow x2 at 2+ Shadow combos) as the helper: exactly the cap, never past it.
  local defs = { lord, ns.Leaders.moonlit_hunt }
  local sum = Combat.summarize({ { type = "shadow", count = 3 }, { type = "shadow", count = 3 } })
  T.eq(atk(defs, two), 8)
  T.eq((Skills.leaderAtk(defs, m, sum)), 8)
  -- Not for other families.
  T.eq((Skills.staticMults(lord, { attr = "shadow", family = "undead" })), 1)
end)

T.test("trophy text names the creature it evolves", function()
  T.eq(Progression.evolvesWith("arugal_staff"), { "wolf_master_nandos" })
  T.eq(Progression.evolvesWith("vancleef_bandana"), { "orc_peon" })
  T.eq(Progression.evolvesWith("gold"), {})
  T.eq(Describe.itemUse("arugal_staff"), "Evolves Wolf Master Nandos")
  T.eq(Describe.itemUse("hogger_paw"), "Evolves Kobold Geomancer")
  T.eq(Describe.itemUse("gold"), nil)
  T.eq({ Describe.evolveNeeds("wolf_master_nandos") }, { "Needs: level 12 + Arugal's Gnarled Staff", "1,000 gold" })
end)

T.test("leaderEvolution: the active team's slot 1", function()
  local db = newDb("peon")
  local lead = Game.leaderEvolution(db)
  T.eq(lead.key, "orc_peon")
  T.eq(lead.evolved, false)
  T.eq(lead.evolvesTo, "peon_foreman")
  T.eq(lead.ready, false)
  T.eq(lead.reason, "notMaxLevel")
  leaderEntry(db).key = "peon_foreman"
  lead = Game.leaderEvolution(db)
  T.eq(lead.evolved, true)
  T.eq(lead.evolvesTo, nil)
  local p = db.profile
  p.teams[p.activeTeam][1] = nil
  T.eq(Game.leaderEvolution(db), nil, "an empty leader slot")
end)

T.test("hardTarget: Shadowfang while open and uncleared, then the first unwon open Heroic once every dungeon is open", function()
  local db = newDb("peon")
  T.eq(Game.hardTarget(db), nil, "a new save")
  db.profile.dungeons.westfall = { unlocked = true, clears = 0 }
  db.profile.medals.elwynn = { cleared = true }
  T.eq(Game.hardTarget(db), nil, "Heroic Elwynn open, but a dungeon is still locked")
  openAll(db, 1)
  db.profile.dungeons.shadowfang.clears = 0
  T.eq({ Game.hardTarget(db) }, { "shadowfang", false })
  db.profile.dungeons.shadowfang.clears = 1
  T.eq({ Game.hardTarget(db) }, { "elwynn", true }, "the first open Heroic")
  db.profile.dungeons.elwynn.heroicClears = 1
  T.eq(Game.hardTarget(db), nil, "no other Heroic open")
  db.profile.medals.deadmines = { cleared = true }
  T.eq({ Game.hardTarget(db) }, { "deadmines", true })
end)

T.test("nextGoal: before hard content the leader's evolution comes after a ready evolve and before gold", function()
  local db = newDb("peon")
  local p = db.profile
  openAll(db, 2)
  p.dungeons.shadowfang.clears = 0
  local lead = leaderEntry(db)
  lead.level = 11
  p.gold = 900
  -- Without the trophy there is nothing to work toward yet. #81: the team is under Shadowfang's level, so Train.
  T.eq(Game.nextGoal(db).kind, "train")
  p.items.vancleef_bandana = 1
  local g = Game.nextGoal(db)
  T.eq(g.kind, "evolve")
  T.eq(g.ready, false)
  T.eq(g.target, lead.uid)
  T.eq(g.dungeon, "shadowfang")
  T.eq(g.text, "Evolve Orc Peon before Shadowfang Keep: it needs level 12.")
  p.gold = 100
  T.eq(Game.nextGoal(db).text, "Evolve Orc Peon before Shadowfang Keep: it needs level 12 and 800 gold.")
  lead.level = 12
  T.eq(Game.nextGoal(db).text, "Evolve Orc Peon before Shadowfang Keep: it needs 800 gold.")
  p.gold = 900
  g = Game.nextGoal(db)
  T.eq(g.ready, true)
  T.eq(g.text, "Orc Peon can evolve! Open Team to evolve it.")
  -- The Heroics, once Shadowfang is cleared.
  p.gold = 100
  p.dungeons.shadowfang.clears = 1
  p.medals.westfall = { cleared = true }
  g = Game.nextGoal(db)
  T.eq(g.heroic, true)
  T.eq(g.text, "Evolve Orc Peon before Heroic runs: it needs 800 gold.")
  -- An evolved leader: no prep goal.
  lead.key = "peon_foreman"
  T.ok(Game.nextGoal(db).kind ~= "evolve")
end)

T.test("intentShort: every enemy action in fewer words", function()
  local run = { team = {}, status = {} }
  local seen = {}
  for key, a in pairs(ns.EnemyActions) do
    if not key:find("^t_") then
      local it = { action = a.action, text = a.name, amount = 100, hits = a.hits, n = a.n, turns = a.turns or 2, reduce = a.reduce or 0.5,
        attr = a.attr or "fire", combos = a.combos or 3, seconds = a.seconds or 1, from = a.from or "heal", to = a.to or "shadow",
        mult = a.mult, threshold = a.threshold, slot = 1 }
      local full, short, body = Describe.intent(it, run), Describe.intentShort(it, run), Describe.intentShort(it, run, true)
      T.ok(#short <= #full, key .. ": " .. short .. " vs " .. full)
      T.ok(type(body) == "string" and body ~= "" and not body:find("nil"), key .. " body " .. tostring(body))
      seen[a.action] = true
    end
  end
  T.ok(seen.shield and seen.convert and seen.phase and seen.veil, "the actions with long wordings are covered")
  local shield = { action = "shield", text = "Hunker Down", reduce = 0.5, turns = 2 }
  T.eq(Describe.intentShort(shield), "Hunker Down: -50% damage, 2 turns")
  T.eq(Describe.intentShort({ action = "convert", text = "Curse of the Worgen", from = "heal", to = "shadow" }), "Curse of the Worgen: Heal to Shadow")
end)
