local ADDON, ns = ...
-- Hand-authored jobs for the branch pairs and signatures for the five named boss upgrades.
-- Keep content keys stable so existing collections and in-progress runs still resolve them.
local function author(key, role, activeName, effects, leaders, flavor)
  local c = ns.Creatures[key]
  local a = ns.Actives[c.active]
  c.role = role
  a.name, a.effects = activeName, effects
  if leaders then ns.Leaders[c.leader].effects = leaders end
  if flavor then c.flavor = flavor end
end

author("timber_wolf_ascended", "Pack attacker", "Rally the Pack", {
  { kind = "buff", family = "beast", atkMult = 1.75, turns = 2 },
  { kind = "spawn", type = "nature", n = 3 },
}, {
  { kind = "stat", families = { "beast", "gnoll" }, hp = 1.2 },
  { kind = "stat", family = "gnoll", atk = 1.5 },
  { kind = "combos", family = "beast", n = 4, base = 1.5, atk = 2.25 },
}, "The pack follows his howl into the thick of the fight.")

author("winter_wolf", "Pack defender", "Winter's Guard", {
  { kind = "shield", reduce = 0.4, turns = 2 },
  { kind = "convert", from = "fire", to = "frost" },
}, {
  { kind = "stat", family = "beast", atk = 1.5, hp = 1.5, rcv = 1.25 },
  { kind = "damageReduction", pct = 0.15 },
}, "He shields the pack while the frost closes in.")

author("kobold_miner_ascended", "Tunnel support", "Deep Seam", {
  { kind = "convert", from = "blight", to = "fire" },
  { kind = "spawn", type = "fire", n = 3 },
  { kind = "healPct", pct = 0.15 },
}, {
  { kind = "stat", family = "kobold", hp = 1.32, rcv = 1.25 },
  { kind = "bigMatch", n = 5, attr = "fire", atk = 2 },
}, "Digs out the fire gems and keeps the tunnel crew on its feet.")

author("ember_miner", "Fire row attacker", "Candle Line", {
  { kind = "makeRow", row = -1, type = "fire" },
}, {
  { kind = "stat", family = "kobold", hp = 1.2 },
  { kind = "rows", attr = "fire", family = "kobold", n = 1, base = 1.2, atk = 2.4 },
}, "Lays a line of candles. When one catches, the whole row goes up.")

author("water_elemental_ascended", "Frost combo attacker", "Surging Tide", {
  { kind = "convert", from = "fire", to = "frost" },
  { kind = "spawn", type = "frost", n = 3 },
}, {
  { kind = "combos", n = 4, forAttr = "frost", atk = 2 },
  { kind = "stat", rcv = 1.2 },
  { kind = "stat", family = "elemental", hp = 1.2 },
}, "Keeps the frost flowing for the next flurry of matches.")

author("rime_elemental", "Ice control", "Icebound Wall", {
  { kind = "delay", turns = 1 },
  { kind = "makeCol", col = 1, type = "frost" },
}, {
  { kind = "stat", family = "elemental", hp = 1.3 },
  { kind = "connected", attr = "frost", forAttr = "frost", n = 5, atk = 2.25 },
}, "Pins enemies behind a wall of ice.")

author("hogger_ascended", "Gnoll berserker", "Dread Maul", {
  { kind = "strike", atkMult = 8 },
  { kind = "buff", family = "gnoll", atkMult = 1.5, turns = 2 },
})
author("edwin_vancleef_ascended", "Shadow ambusher", "Brotherhood Ambush", {
  { kind = "spawn", type = "shadow", n = 5 },
  { kind = "moveTime", seconds = 1, turns = 1 },
  { kind = "strike", atkMult = 5, attr = "shadow" },
})
author("rhahkzor_ascended", "Ogre breaker", "Quarry Breaker", {
  { kind = "strike", atkMult = 8 },
  { kind = "delay", turns = 1 },
})
author("gelihast_ascended", "Tide commander", "Warlord's Command", {
  { kind = "buff", family = "murloc", atkMult = 1.75, turns = 2 },
  { kind = "spawn", type = "nature", n = 3 },
  { kind = "spawn", type = "frost", n = 3 },
})
author("mekgineer_thermaplugg_ascended", "Machine commander", "Overlord's Orders", {
  { kind = "moveTime", seconds = 2, turns = 1 },
  { kind = "spawn", type = "fire", n = 3 },
  { kind = "spawn", type = "nature", n = 3 },
  { kind = "haste", turns = 1 },
})
