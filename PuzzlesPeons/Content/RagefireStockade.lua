local ADDON, ns = ...
-- Ragefire Chasm and the Stockade (#69): the two dungeons inserted into the chain. Pure data. Their dungeon entries
-- (floors, stages, rewards, medals, Heroic) are in Content/Dungeons.lua; this file holds what they add elsewhere:
-- their trophies, enemy actions, enemies, recruits and the two trophy evolutions. Loaded after Content/Items.lua
-- (the trophies join ns.Items) and before Content/Evolutions.lua.
--
-- Enemies: every display is verified by tools/extract/build_assets.py (tools/extract/dungeon_assets.json). Attributes
-- follow each NPC's Classic spells (the cmangos dump in _scratch/extract): Ragefire Shaman Lightning Bolt and Healing
-- Wave (Nature), the Searing Blade's Curse of Agony and Shadow Bolt (Shadow), the Molten Elemental's Fire Shield and
-- Taragaman's Fire Nova (Fire), Hamhock's Chain Lightning (Nature), the Defias Captive's Infected Wound (Nature).
-- Physical fighters take their colour from their kind (troggs Nature like Gnomeregan's, Dark Iron dwarves Fire like
-- the Dark Iron Agent, rogues Shadow like the Defias), and the Stockade's warriors are spread over the rest so no one
-- colour runs the prison (DESIGN.md "Lore liberties").
-- The Stockade's cell doors: every prisoner opens with `cell_door` (2 locked orbs, a preemptive), and the dungeon's
-- `cells` rule opens every lock left when the floor is cleared.
--
-- Recruits (2 stars, the colour of the enemy they drop from): the Molten Elemental (Ragefire) and the Defias
-- Insurgent (the Stockade). Bosses recruit nothing. Trophies evolve two contract creatures: the Searing Blade
-- Grimoire turns the Twilight Flamecaller (a fire and shadow cultist, like the Searing Blade) into a Twilight Invoker,
-- the Warden's Key Ring turns the Defias Conjurer into the Defias Ringleader. Their leader skills are scoped by family
-- (Twilight, Defias): no other leader gives those families more than x3, so every lead and helper pair stays under
-- x10 before the x8 cap (tests/balance_test.lua). The Footman, the Stockade's obvious warden, is a Peon, and any Peon
-- leader above x2.5 would pair with the Peon Foreman's x4 past it.

local I = "Interface\\Icons\\"

------------------------------------------------------------------------ trophies

ns.Items.searing_grimoire = { key = "searing_grimoire", name = "Searing Blade Grimoire", kind = "trophy", dungeon = "ragefire",
  icon = I .. "INV_Misc_Book_06",
  flavor = "Jergosh's spellbook, scorched at every corner. A Twilight Flamecaller would know how to read it." }
ns.Items.wardens_keys = { key = "wardens_keys", name = "Warden's Key Ring", kind = "trophy", dungeon = "stockade",
  icon = I .. "INV_Misc_Key_13",
  flavor = "Every key to every cell, taken from Bazil Thredd. A Defias Conjurer who holds it can let the Brotherhood out." }

------------------------------------------------------------------------ enemy actions

local actions = {
  -- Ragefire Chasm
  trogg_strike = { action = "attack", name = "Strike", mult = 1.3, icon = I .. "INV_Axe_02" },
  trogg_lightning = { action = "attack", name = "Lightning Bolt", mult = 1.4, icon = I .. "Spell_Nature_Lightning" },
  acid_spray = { action = "poison", name = "Acid Spray", mult = 0.35, turns = 3, icon = I .. "Ability_Hunter_Pet_Worm" },
  fire_shield = { action = "shield", name = "Fire Shield", reduce = 0.5, turns = 2, icon = I .. "Spell_Fire_FireArmor" },
  magma_slam = { action = "attack", name = "Magma Slam", mult = 1.2, icon = I .. "Spell_Fire_LavaSpawn" },
  curse_of_agony = { action = "poison", name = "Curse of Agony", mult = 0.4, turns = 3, icon = I .. "Spell_Shadow_CurseOfSargeras" },
  shield_slam = { action = "attack", name = "Shield Slam", mult = 1.3, icon = I .. "Ability_Warrior_ShieldBash" },
  curse_of_weakness = { action = "atkDown", name = "Curse of Weakness", reduce = 0.25, turns = 2,
    icon = I .. "Spell_Shadow_CurseOfMannoroth" },
  immolate = { action = "poison", name = "Immolate", mult = 0.45, turns = 3, icon = I .. "Spell_Fire_Immolation" },
  cleave = { action = "attack", name = "Cleave", mult = 1.5, icon = I .. "INV_Axe_03" },
  sinister_strike = { action = "attack", name = "Sinister Strike", mult = 1.4, icon = I .. "Ability_Warrior_DecisiveStrike" },
  deadly_poison = { action = "poison", name = "Deadly Poison", mult = 0.4, turns = 3, icon = I .. "Ability_Creature_Poison_03" },
  uppercut = { action = "attack", name = "Uppercut", mult = 1.4, icon = I .. "INV_Gauntlets_04" },
  -- Taragaman's telegraphed hit, like Hogger's Savage Maul: a long countdown, then the whole team burns.
  fire_nova = { action = "attack", name = "Fire Nova", mult = 2.6, cd = 3, icon = I .. "Spell_Fire_SealOfFire" },
  -- Heroic only (heroic.hazards): the Earthborer spits acid that turns orbs to Poison.
  earthborer_acid = { action = "poisonOrbs", name = "Earthborer Acid", n = 3, icon = I .. "Ability_Creature_Poison_03" },

  -- The Stockade
  cell_door = { action = "lock", name = "Cell Door", n = 2, icon = I .. "INV_Misc_Key_03" },
  kick = { action = "attack", name = "Kick", mult = 1, icon = I .. "Ability_Kick" },
  rend = { action = "poison", name = "Rend", mult = 0.4, turns = 3, icon = I .. "Ability_Gouge" },
  backhand = { action = "attack", name = "Backhand", mult = 1.3, icon = I .. "INV_Gauntlets_05" },
  demoralizing_shout = { action = "atkDown", name = "Demoralizing Shout", reduce = 0.2, turns = 2, icon = I .. "Ability_Warrior_WarCry" },
  infected_wound = { action = "poison", name = "Infected Wound", mult = 0.4, turns = 3, icon = I .. "Ability_Creature_Poison_03" },
  ironknuckle = { action = "attack", name = "Iron Knuckles", mult = 1.5, icon = I .. "INV_Gauntlets_05" },
  thrash = { action = "attack", name = "Thrash", mult = 0.6, hits = 3, icon = I .. "Ability_Racial_BloodRage" },
  defensive_stance = { action = "shield", name = "Defensive Stance", reduce = 0.5, turns = 2, icon = I .. "INV_Shield_04" },
  chain_lightning = { action = "attack", name = "Chain Lightning", mult = 0.75, hits = 2, icon = I .. "Spell_Nature_ChainLightning" },
  strike = { action = "attack", name = "Strike", mult = 1.3, icon = I .. "Ability_Warrior_DecisiveStrike" },
  intimidating_shout = { action = "leaderSwap", name = "Intimidating Shout", turns = 2, icon = I .. "Ability_GolemThunderClap" },
  thredd_smoke_bomb = { action = "comboShield", name = "Smoke Bomb", combos = 4, turns = 2, icon = I .. "Ability_Rogue_Smoke" },
  thredd_flurry = { action = "attack", name = "Dual Wield Flurry", mult = 0.6, hits = 3, cd = 2, icon = I .. "Ability_Rogue_DualWeild" },
  -- Below half HP Bazil Thredd locks the cells around you again.
  lockdown = { action = "lock", name = "Lockdown", n = 6, icon = I .. "INV_Misc_Key_13" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies

local enemies = {
  ---------------------------------------------------------------- Ragefire Chasm (#69)
  ragefire_trogg = { name = "Ragefire Trogg", family = "trogg", attr = "nature", hp = 1208, atk = 281, def = 10, cd = 2,
    pattern = { "slash", "trogg_strike" },
    asset = "ragefire_trogg", icon = I .. "INV_Axe_02",
    flavor = "Dug up from the rock under Orgrimmar, and still angry about it." },
  ragefire_shaman = { name = "Ragefire Shaman", family = "trogg", attr = "nature", hp = 1012, atk = 248, def = 5, cd = 2,
    pattern = { "trogg_lightning", "mystic_mend" },
    asset = "ragefire_shaman", icon = I .. "Spell_Nature_StrengthOfEarthTotem02",
    flavor = "Talks to the stone. The stone talks back, mostly in lightning." },
  earthborer = { name = "Earthborer", family = "beast", attr = "nature", hp = 1323, atk = 264, def = 15, cd = 2,
    pattern = { "bite", "acid_spray", "bite" },
    asset = "earthborer", icon = I .. "Ability_Hunter_Pet_Worm",
    flavor = "A worm the size of a canoe, and every bit of it is mouth." },
  molten_elemental = { name = "Molten Elemental", family = "elemental", attr = "fire", hp = 1380, atk = 275, def = 20, cd = 2,
    pattern = { "magma_slam", "fire_shield", "magma_slam" }, recruit = "molten_elemental", dropRate = 0.15,
    asset = "molten_elemental", icon = I .. "Spell_Fire_LavaSpawn",
    flavor = "Lava with a temper, poured into the shape of a fist." },
  searing_blade_cultist = { name = "Searing Blade Cultist", short = "Cultist", family = "humanoid", attr = "shadow",
    hp = 1093, atk = 270, def = 5, cd = 2,
    pattern = { "curse_of_agony", "stab" },
    asset = "searing_blade_cultist", icon = I .. "Spell_Shadow_CurseOfSargeras",
    flavor = "Swore an oath to the Searing Blade. The fine print mentions demons." },
  searing_blade_enforcer = { name = "Searing Blade Enforcer", short = "Enforcer", family = "humanoid", attr = "fire",
    hp = 1438, atk = 297, def = 20, cd = 2,
    pattern = { "shield_slam", "slash", "hide_up" },
    asset = "searing_blade_enforcer", icon = I .. "Ability_Warrior_ShieldBash",
    flavor = "Keeps the cult in line, and the line in front of the cult." },
  searing_blade_warlock = { name = "Searing Blade Warlock", short = "Warlock", family = "humanoid", attr = "shadow",
    hp = 2415, atk = 308, def = 15, cd = 2, elite = true,
    pattern = { "shadow_bolt", "curse_of_weakness", "shadow_bolt" },
    asset = "searing_blade_warlock", icon = I .. "Spell_Shadow_ShadowWordPain",
    flavor = "Never goes anywhere without his voidwalker. The voidwalker would rather stay home." },
  voidwalker_minion = { name = "Voidwalker Minion", short = "Voidwalker", family = "demon", attr = "shadow",
    hp = 1495, atk = 242, def = 30, cd = 2,
    pattern = { "void_slam", "hide_up" },
    asset = "voidwalker", icon = I .. "Spell_Shadow_SummonVoidWalker",
    flavor = "Bound to the warlock. It stands in front of him, which is the whole job." },
  oggleflint = { name = "Oggleflint", family = "trogg", attr = "nature", hp = 2600, atk = 230, def = 15, cd = 1, boss = true,
    pattern = { "slash", "cleave", "slash", "trogg_roar" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "oggleflint", icon = I .. "INV_Axe_03",
    flavor = "Chief of the Ragefire troggs, by virtue of the biggest axe." },
  jergosh_the_invoker = { name = "Jergosh the Invoker", short = "Jergosh", family = "humanoid", attr = "shadow",
    hp = 3200, atk = 260, def = 20, cd = 1, boss = true,
    pattern = { "immolate", "shadow_bolt", "curse_of_weakness", "shadow_bolt" },
    asset = "jergosh_the_invoker", icon = I .. "Spell_Fire_Immolation",
    flavor = "The cult's invoker. He curses first and asks questions never." },
  bazzalan = { name = "Bazzalan", family = "demon", attr = "shadow", hp = 5520, atk = 363, def = 30, cd = 1, boss = true,
    pattern = { "sinister_strike", "deadly_poison", "sinister_strike", "double_slash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "bazzalan", icon = I .. "Ability_Rogue_DualWeild",
    flavor = "A satyr who whispers to the Searing Blade, with a poisoned knife in each hand." },
  taragaman_the_hungerer = { name = "Taragaman the Hungerer", short = "Taragaman", family = "demon", attr = "fire",
    hp = 8510, atk = 440, def = 35, cd = 1, boss = true,
    pattern = { "uppercut", "fire_nova", "uppercut", "slash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "taragaman_the_hungerer", icon = I .. "Spell_Shadow_SummonFelGuard",
    flavor = "The demon the Searing Blade serves. He is always hungry, and you are on the menu." },

  ---------------------------------------------------------------- The Stockade (#69)
  defias_prisoner = { name = "Defias Prisoner", family = "defias", attr = "shadow", hp = 7000, atk = 1056, def = 15, cd = 2,
    preemptive = "cell_door",
    pattern = { "kick", "rend" },
    asset = "defias_prisoner", icon = I .. "Ability_Kick",
    flavor = "Picked the lock with a spoon. Kept the spoon." },
  defias_convict = { name = "Defias Convict", family = "defias", attr = "frost", hp = 7500, atk = 1080, def = 20, cd = 2,
    preemptive = "cell_door",
    pattern = { "shield_slam", "demoralizing_shout", "slash" },
    asset = "defias_convict", icon = I .. "Ability_Warrior_WarCry",
    flavor = "Serving ten years for something he says he only half did." },
  defias_inmate = { name = "Defias Inmate", family = "defias", attr = "fire", hp = 7250, atk = 1104, def = 15, cd = 2,
    preemptive = "cell_door",
    pattern = { "backhand", "rend" },
    asset = "defias_inmate", icon = I .. "Ability_Gouge",
    flavor = "Started the riot by setting his mattress on fire. Regrets the mattress." },
  defias_captive = { name = "Defias Captive", family = "defias", attr = "nature", hp = 6750, atk = 1032, def = 10, cd = 2,
    preemptive = "cell_door",
    pattern = { "stab", "infected_wound" },
    asset = "defias_captive", icon = I .. "Ability_Creature_Poison_03",
    flavor = "The cells are damp, and so is everything he stabs." },
  defias_insurgent = { name = "Defias Insurgent", short = "Insurgent", family = "defias", attr = "holy",
    hp = 7125, atk = 1044, def = 15, cd = 2,
    preemptive = "cell_door",
    pattern = { "slash", "demoralizing_shout", "backhand" }, recruit = "defias_insurgent", dropRate = 0.15,
    asset = "defias_insurgent", icon = I .. "INV_Banner_03",
    flavor = "Shouts the loudest, so the others think he has a plan." },
  bruegal_ironknuckle = { name = "Bruegal Ironknuckle", short = "Bruegal", family = "humanoid", attr = "fire",
    hp = 13125, atk = 1080, def = 30, cd = 2, elite = true,
    pattern = { "ironknuckle", "slash", "hide_up" },
    asset = "bruegal_ironknuckle", icon = I .. "INV_Gauntlets_05",
    flavor = "A Dark Iron dwarf with iron fists, and a cell nobody dared to lock." },
  targorr_the_dread = { name = "Targorr the Dread", short = "Targorr", family = "humanoid", attr = "fire",
    hp = 13000, atk = 900, def = 25, cd = 1, boss = true,
    pattern = { "thrash", "slash", "thrash", "slash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "targorr_the_dread", icon = I .. "Ability_Racial_BloodRage",
    flavor = "An orc locked up for what he did in Stormwind. He would do it again." },
  kam_deepfury = { name = "Kam Deepfury", family = "humanoid", attr = "fire", hp = 14500, atk = 880, def = 40, cd = 1, boss = true,
    pattern = { "shield_slam", "defensive_stance", "shield_slam", "slash" },
    asset = "kam_deepfury", icon = I .. "INV_Shield_04",
    flavor = "A Dark Iron spy who knows what happened at Thandol Span, and will not tell." },
  hamhock = { name = "Hamhock", family = "ogre", attr = "nature", hp = 15000, atk = 900, def = 30, cd = 1, boss = true,
    pattern = { "chain_lightning", "smash", "chain_lightning", "slash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "hamhock", icon = I .. "Spell_Nature_BloodLust",
    flavor = "An ogre mage who throws lightning. Bloodlust makes him throw it faster." },
  dextren_ward = { name = "Dextren Ward", family = "humanoid", attr = "shadow", hp = 19375, atk = 1104, def = 30, cd = 1, boss = true,
    pattern = { "strike", "intimidating_shout", "strike", "slash" },
    asset = "dextren_ward", icon = I .. "Ability_GolemThunderClap",
    flavor = "Locked up for murder. His shout still sends grown guards running." },
  bazil_thredd = { name = "Bazil Thredd", family = "defias", attr = "shadow", hp = 35000, atk = 1320, def = 40, cd = 1, boss = true,
    preemptive = "thredd_smoke_bomb",
    pattern = { "strike", "thredd_flurry", "thredd_smoke_bomb", "strike" },
    thresholds = { { below = 0.5, action = "lockdown" } },
    asset = "bazil_thredd", icon = I .. "Achievement_Boss_Bazil_Thredd",
    flavor = "VanCleef's man inside. He runs the riot and keeps the keys." },
}
for key, e in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  e.key = key
  ns.Enemies[key] = e
end

------------------------------------------------------------------------ actives and leader skills

local actives = {
  -- The Molten Elemental's Classic Fire Shield, and some Fire to hit with.
  molten_shield = { name = "Fire Shield", cd = 6, icon = I .. "Spell_Fire_FireArmor",
    effects = { { kind = "shield", reduce = 0.3, turns = 2 }, { kind = "spawn", type = "fire", n = 3 } } },
  -- The Insurgent opens the cells: every locked orb, and Holy orbs for the riot.
  jailbreak = { name = "Jailbreak", cd = 5, icon = I .. "INV_Misc_Key_04",
    effects = { { kind = "unlock" }, { kind = "spawn", type = "holy", n = 4 } } },
  -- The Flamecaller's Kindle the Ranks, sooner, with Fire to attack with.
  searing_ritual = { name = "Searing Ritual", cd = 7, icon = I .. "Spell_Fire_FlameShock",
    effects = { { kind = "attributeChange", attr = "fire", turns = 2 }, { kind = "spawn", type = "fire", n = 4 } } },
  -- The Conjurer's Flame Corner, plus Shadow for the Ringleader's Fire and Shadow.
  firebrand = { name = "Firebrand", cd = 5, icon = I .. "Spell_Fire_SelfDestruct",
    effects = { { kind = "convert", from = "holy", to = "fire" }, { kind = "spawn", type = "shadow", n = 3 } } },
}
local leaders = {
  -- Elementals: HP x1.3, ATK x1.5, x2.5 with Fire and Nature both matched. With Elemental Fury as helper an
  -- elemental reaches x8.75 before the x8 cap.
  living_magma = { name = "Living Magma",
    effects = { { kind = "stat", family = "elemental", hp = 1.3 },
                { kind = "attrsAll", attrs = { "fire", "nature" }, family = "elemental", base = 1.5, atk = 2.5 } } },
  -- Defias: HP x1.2, ATK x1.5, x2.5 with Holy and Shadow both matched (the Insurgent and the Brotherhood).
  riot = { name = "Riot",
    effects = { { kind = "stat", family = "defias", hp = 1.2 },
                { kind = "attrsAll", attrs = { "holy", "shadow" }, family = "defias", base = 1.5, atk = 2.5 } } },
  -- Twilight: HP x1.3, ATK x2, x3 with Fire and Shadow both matched.
  searing_pact = { name = "Searing Pact",
    effects = { { kind = "stat", family = "twilight", hp = 1.3 },
                { kind = "attrsAll", attrs = { "fire", "shadow" }, family = "twilight", base = 2, atk = 3 } } },
  -- Defias: HP x1.3, ATK x2, x3 with Fire and Shadow both matched. With the Brotherhood Rises as helper a Defias
  -- reaches x9 before the x8 cap.
  ringleader = { name = "Ringleader",
    effects = { { kind = "stat", family = "defias", hp = 1.3 },
                { kind = "attrsAll", attrs = { "fire", "shadow" }, family = "defias", base = 2, atk = 3 } } },
}
for key, a in pairs(actives) do
  assert(not ns.Actives[key], "duplicate active " .. key)
  a.key = key
  ns.Actives[key] = a
end
for key, l in pairs(leaders) do
  assert(not ns.Leaders[key], "duplicate leader " .. key)
  l.key = key
  ns.Leaders[key] = l
end

------------------------------------------------------------------------ creatures

local creatures = {
  -- Ragefire's recruit: drops from the Molten Elemental (15%).
  molten_elemental = { name = "Molten Elemental", family = "elemental", attr = "fire", sub = "nature", rarity = 2,
    hp = { 170, 510 }, atk = { 58, 174 }, rcv = { 10, 30 },
    active = "molten_shield", leader = "living_magma",
    awakenings = { "enhanced_fire", "hp_plus", "resist_blight" },
    asset = "molten_elemental", icon = I .. "Spell_Fire_LavaSpawn",
    flavor = "Crawled up out of the chasm and kept walking. Leaves scorch marks on the carpet." },
  -- The Stockade's recruit: drops from the Defias Insurgent (15%).
  defias_insurgent = { name = "Defias Insurgent", short = "Insurgent", family = "defias", attr = "holy", rarity = 2,
    hp = { 150, 450 }, atk = { 58, 174 }, rcv = { 18, 54 },
    active = "jailbreak", leader = "riot",
    awakenings = { "enhanced_holy", "skill_boost", "extend_time" },
    asset = "defias_insurgent", icon = I .. "INV_Banner_03",
    flavor = "Led the riot from the front, then out the back door. Knows every key on the ring." },
  -- The Twilight Flamecaller with the Searing Blade Grimoire (the Ragefire trophy), in a Twilight Elementalist's robes.
  twilight_invoker = { name = "Twilight Invoker", short = "Invoker", family = "twilight", attr = "fire", sub = "shadow", rarity = 3,
    hp = { 220, 660 }, atk = { 90, 272 }, rcv = { 18, 54 },
    active = "searing_ritual", leader = "searing_pact",
    awakenings = { "enhanced_fire", "enhanced_shadow", "atk_plus", "extend_time" },
    asset = "twilight_elementalist", icon = I .. "Spell_Shadow_RainOfFire",
    flavor = "Read Jergosh's grimoire cover to cover. The fire answers when he calls now." },
  -- The Defias Conjurer with the Warden's Key Ring (the Stockade trophy), on the Conjurer's own model.
  defias_ringleader = { name = "Defias Ringleader", short = "Ringleader", family = "defias", attr = "fire", sub = "shadow", rarity = 3,
    hp = { 220, 660 }, atk = { 90, 272 }, rcv = { 12, 36 },
    active = "firebrand", leader = "ringleader",
    awakenings = { "enhanced_fire", "enhanced_shadow", "extend_time", "atk_plus" },
    asset = "defias_conjurer", icon = I .. "INV_Misc_Key_14",
    flavor = "Holds the warden's keys now. Every Defias in the Stockade answers to him." },
}
for key, c in pairs(creatures) do
  assert(not ns.Creatures[key], "duplicate creature " .. key)
  c.key = key
  c.maxLevel = ns.RarityCap[c.rarity] or 20
  ns.Creatures[key] = c
end

-- The two trophy evolutions (the base creatures are contract targets in Content/Creatures.lua).
local function evolves(base, form, item, gold)
  local b = ns.Creatures[base]
  b.evolvesTo, b.evolveItem, b.evolveGold = form, item, gold
  ns.Creatures[form].evolvedFrom = base
end
evolves("twilight_flamecaller", "twilight_invoker", "searing_grimoire", 700)
evolves("defias_conjurer", "defias_ringleader", "wardens_keys", 1300)
