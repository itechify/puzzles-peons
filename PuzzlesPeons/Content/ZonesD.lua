local ADDON, ns = ...
-- Zones, part D (#88): the Stonetalon Mountains, Ashenvale and Thousand Needles, Kalimdor's zones for levels 25 to 33.
-- Pure data on the contract in Core/Zones.lua. Loaded after Content/ZonesC.lua.
--
-- Openers: Stonetalon (25 to 28) opens after the Stockade (24); Ashenvale (28 to 30) and Thousand Needles (29 to 33)
-- after Razorfen Kraul (27).
-- Places, displays and colours as in Content/ZonesC.lua. New meshes: the Thistlefur furbolgs, Sharptalon (a hippogryph),
-- Akkrilus (a doomguard) and the two rocket cars of the Mirage Raceway. The Venture Co. goblins, Gerenzo Wrenchwhistle, the
-- Cenarion druids, the Severed druids and Harb Foulmountain are HD or goblin character models (a client check).
-- The Shimmering Flats is Thousand Needles' twist stage, a race on the Mirage Raceway. It uses only existing rules: the pit
-- crews and the Goblin Racer mark the starting line (a forced start, on spawn), and the racers spin the board's cells
-- (spinners) and hit the nitro (a shorter move timer).
-- Recruits (2 stars, the colour of the enemy they drop from, 15%): the Bloodfury Storm Witch (Stonetalon), the Xavian
-- Hellcaller (Ashenvale) and the Gravelsnout Surveyor (Thousand Needles).
local I = "Interface\\Icons\\"

------------------------------------------------------------------------ enemy actions

local actions = {
  -- Stonetalon Mountains
  throw_dynamite = { action = "bombs", name = "Throw Dynamite", n = 2, fuse = 3, mult = 0.7, icon = I .. "INV_Misc_Bomb_04" },
  rifle_shot = { action = "attack", name = "Shoot", mult = 1.2, icon = I .. "INV_Weapon_Rifle_02" },
  flame_lash = { action = "attack", name = "Flame Lash", mult = 1.4, icon = I .. "Spell_Fire_Fire" },
  -- Sister Riven's telegraphed spike: a two-turn countdown. Wave 9: keyed riven_flame_spike, since #85's Thalnos has his
  -- own flame_spike (a plain hit); the name shown is the same.
  riven_flame_spike = { action = "attack", name = "Flame Spike", mult = 2, cd = 2, icon = I .. "Spell_Fire_SoulBurn" },
  lightning_cloud = { action = "clouds", name = "Lightning Cloud", w = 3, h = 2, turns = 2, icon = I .. "Spell_Nature_CallStorm" },
  crystalline_slumber = { action = "bind", name = "Crystalline Slumber", turns = 1, icon = I .. "Spell_Nature_Sleep" },
  wrath = { action = "attack", name = "Wrath", mult = 1.3, icon = I .. "Spell_Nature_AbolishMagic" },
  mana_burn = { action = "skillDelay", name = "Mana Burn", amount = 1, icon = I .. "Spell_Shadow_ManaBurn" },
  chain_burn = { action = "skillDelay", name = "Chain Burn", amount = 2, icon = I .. "Spell_Shadow_UnsummonBuilding" },
  -- Ashenvale
  healing_wave = { action = "heal", name = "Healing Wave", pct = 0.2, icon = I .. "Spell_Nature_MagicImmunity" },
  rejuvenation = { action = "heal", name = "Rejuvenation", pct = 0.15, icon = I .. "Spell_Nature_Rejuvenation" },
  dream_sleep = { action = "bind", name = "Sleep", turns = 1, icon = I .. "Spell_Nature_Sleep" },
  pierce_armor = { action = "attack", name = "Pierce Armor", mult = 1.4, icon = I .. "Spell_Shadow_VampiricAura" },
  corruption = { action = "poison", name = "Corruption", mult = 0.4, turns = 3, icon = I .. "Spell_Shadow_AbominationExplosion" },
  -- Thousand Needles
  gust_of_wind = { action = "attack", name = "Gust of Wind", mult = 1.3, icon = I .. "Spell_Nature_Cyclone" },
  enveloping_winds = { action = "bind", name = "Enveloping Winds", turns = 1, icon = I .. "Spell_Nature_EarthBind" },
  war_stomp = { action = "bind", name = "War Stomp", turns = 1, icon = I .. "Ability_WarStomp" },
  scald = { action = "attack", name = "Scald", mult = 1.3, icon = I .. "Spell_Fire_Immolation" },
  blizzard = { action = "attack", name = "Blizzard", mult = 0.5, hits = 3, icon = I .. "Spell_Frost_IceStorm" },
  -- Rok'Alim's telegraphed hit: a two-turn countdown, then the whole team takes it.
  rok_alim_pound = { action = "attack", name = "Pound", mult = 1.8, cd = 2, icon = I .. "Spell_Nature_Earthquake" },
  lightning_hide = { action = "shield", name = "Lightning Hide", reduce = 0.4, turns = 2, icon = I .. "Spell_Nature_LightningShield" },
  venom_sting = { action = "poison", name = "Venom Sting", mult = 0.45, turns = 3, icon = I .. "Ability_Creature_Poison_05" },
  -- The Shimmering Flats: the pit crews and the Goblin Racer mark the starting line as they enter (a preemptive).
  starting_line = { action = "forceStart", name = "Starting Line", icon = I .. "Ability_Mount_RocketMount" },
  spinning_wheels = { action = "spinners", name = "Spinning Wheels", n = 3, turns = 2, icon = I .. "INV_Misc_Gear_08" },
  nitro_boost = { action = "haste", name = "Nitro Boost", seconds = 1, turns = 2, icon = I .. "INV_Gizmo_RocketBoot_01" },
  rocket_ram = { action = "attack", name = "Rocket Ram", mult = 2, cd = 2, icon = I .. "INV_Gizmo_02" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies

local enemies = {
  ---------------------------------------------------------------- Stonetalon Mountains
  venture_co_engineer = { name = "Venture Co. Engineer", short = "Engineer", family = "goblin", attr = "fire", hp = 5200, atk = 735, def = 10, cd = 2,
    pattern = { "throw_dynamite", "wrench" }, asset = "venture_co_engineer", icon = I .. "INV_Misc_Bomb_02",
    flavor = "Clears the forest the fast way, with dynamite." },
  venture_co_builder = { name = "Venture Co. Builder", short = "Builder", family = "goblin", attr = "frost", hp = 5750, atk = 700, def = 15, cd = 2,
    pattern = { "rifle_shot", "slash" }, asset = "venture_co_builder", icon = I .. "INV_Hammer_04",
    flavor = "Builds a new sawmill wherever the old one burned down." },
  venture_co_machine_smith = { name = "Venture Co. Machine Smith", short = "Machine Smith", family = "goblin", attr = "shadow", hp = 6450, atk = 700, def = 20, cd = 2,
    pattern = { "wrench", "stab" }, asset = "venture_co_machine_smith", icon = I .. "INV_Misc_Gear_05",
    flavor = "Keeps the shredders running with spit and a wrench." },
  gerenzo_wrenchwhistle = { name = "Gerenzo Wrenchwhistle", short = "Gerenzo", family = "gnome", attr = "nature", hp = 20500, atk = 1000, def = 35, cd = 2, boss = true,
    pattern = { "wrench", "net", "throw_dynamite" }, asset = "gerenzo_wrenchwhistle", icon = I .. "INV_Misc_Gear_07",
    flavor = "Runs Windshear Crag for the Venture Co. and takes a cut." },
  burning_ravager = { name = "Burning Ravager", short = "Ravager", family = "elemental", attr = "fire", hp = 6700, atk = 730, def = 20, cd = 2,
    pattern = { "fire_shield", "fire_blast" }, asset = "burning_ravager", icon = I .. "Spell_Fire_MeteorStorm", -- wave 9: the Scarlet Torturer wears Volcano
    flavor = "Still burning from the fire that made the vale." },
  rogue_flame_spirit = { name = "Rogue Flame Spirit", short = "Flame Spirit", family = "elemental", attr = "shadow", hp = 5400, atk = 765, def = 10, cd = 2,
    pattern = { "curse_of_weakness", "immolate" }, asset = "rogue_flame_spirit", icon = I .. "Spell_Fire_BurnOut",
    flavor = "Drifts between the black trunks looking for something to light." },
  blackened_basilisk = { name = "Blackened Basilisk", short = "Basilisk", family = "beast", attr = "frost", hp = 7200, atk = 670, def = 30, cd = 2,
    pattern = { "crystalline_slumber", "bite" }, asset = "blackened_basilisk", icon = I .. "INV_Misc_Gem_Crystal_01",
    flavor = "Its stare turns anything it catches to crystal for a moment." },
  bloodfury_storm_witch = { name = "Bloodfury Storm Witch", short = "Storm Witch", family = "harpy", attr = "nature", hp = 5400, atk = 765, def = 10, cd = 2,
    pattern = { "trogg_lightning", "lightning_cloud" }, recruit = "bloodfury_storm_witch", dropRate = 0.15, asset = "bloodfury_storm_witch", icon = I .. "Spell_Nature_WrathOfAir_Totem",
    flavor = "Calls a storm cloud over the vale and hides in it." },
  sister_riven = { name = "Sister Riven", family = "harpy", attr = "fire", hp = 21300, atk = 1040, def = 35, cd = 2, boss = true,
    pattern = { "flame_lash", "riven_flame_spike", "fire_shield" }, asset = "sister_riven", icon = I .. "Spell_Fire_Fireball", -- wave 9: the Scarlet Wizard wears FlameBlades
    flavor = "The Bloodfury's fire caller. Her nest is still warm." },
  cenarion_druid = { name = "Cenarion Druid", short = "Druid", family = "humanoid", attr = "nature", hp = 5800, atk = 825, def = 10, cd = 2,
    pattern = { "wrath", "maul" }, asset = "cenarion_druid", icon = I .. "Spell_Nature_MoonGlow",
    flavor = "Tends the old trees on the Peak and trusts no one." },
  cenarion_caretaker = { name = "Cenarion Caretaker", short = "Caretaker", family = "humanoid", attr = "frost", hp = 7750, atk = 720, def = 30, cd = 2,
    pattern = { "maul", "thorns_aura" }, asset = "cenarion_caretaker", icon = I .. "Ability_Druid_Bash",
    flavor = "Keeps watch over the grove in the shape of a bear." },
  wily_fey_dragon = { name = "Wily Fey Dragon", short = "Fey Dragon", family = "dragonkin", attr = "shadow", hp = 5800, atk = 825, def = 10, cd = 2,
    pattern = { "mana_burn", "faerie_blast" }, asset = "wily_fey_dragon", icon = I .. "Spell_Shadow_ManaBurn",
    flavor = "Eats the magic out of your spells and giggles about it." },
  nal_taszar = { name = "Nal'taszar", family = "dragonkin", attr = "holy", hp = 22950, atk = 1120, def = 35, cd = 2, boss = true,
    pattern = { "chain_lightning", "chain_burn", "faerie_blast" }, asset = "nal_taszar", icon = I .. "Spell_Nature_WrathV2",
    flavor = "Guards the Peak's oldest grove with lightning." },
  ---------------------------------------------------------------- Ashenvale
  thistlefur_avenger = { name = "Thistlefur Avenger", short = "Avenger", family = "humanoid", attr = "frost", hp = 7200, atk = 785, def = 20, cd = 2,
    pattern = { "thrash", "maul" }, asset = "thistlefur_avenger", icon = I .. "Ability_Druid_Maul",
    flavor = "Fights for the village with claws and an old grudge." },
  thistlefur_shaman = { name = "Thistlefur Shaman", short = "Shaman", family = "humanoid", attr = "nature", hp = 5800, atk = 825, def = 10, cd = 2,
    pattern = { "healing_wave", "trogg_lightning" }, asset = "thistlefur_shaman", icon = I .. "Spell_Nature_Regeneration",
    flavor = "Heals the tribe and curses the loggers." },
  ghostpaw_alpha = { name = "Ghostpaw Alpha", family = "beast", attr = "shadow", hp = 6450, atk = 785, def = 15, cd = 2,
    pattern = { "bite", "blood_howl" }, asset = "ghostpaw_alpha", icon = I .. "INV_Misc_Pelt_01",
    flavor = "Leads the pale wolves through the village at night." },
  oakpaw = { name = "Oakpaw", family = "humanoid", attr = "nature", hp = 22950, atk = 1120, def = 35, cd = 2, boss = true,
    pattern = { "maul", "rejuvenation", "thrash" }, thresholds = { { below = 0.5, enrage = true } }, asset = "oakpaw", icon = I .. "Ability_Druid_EmpoweredRejuvination",
    flavor = "The oldest of the Thistlefur. His wounds close by themselves." },
  severed_druid = { name = "Severed Druid", family = "humanoid", attr = "nature", hp = 6000, atk = 855, def = 10, cd = 2,
    pattern = { "wrath", "moonfire" }, asset = "severed_druid", icon = I .. "Spell_Nature_Tranquility",
    flavor = "Broke with the Cenarion Circle and kept its spells." },
  severed_sleeper = { name = "Severed Sleeper", family = "humanoid", attr = "shadow", hp = 6000, atk = 855, def = 10, cd = 2,
    pattern = { "dream_sleep", "shadow_bolt" }, asset = "severed_sleeper", icon = I .. "Spell_Nature_Sleep",
    flavor = "Walks the Retreat with its eyes shut." },
  severed_keeper = { name = "Severed Keeper", family = "humanoid", attr = "holy", hp = 8000, atk = 745, def = 30, cd = 2,
    pattern = { "mana_burn", "slash" }, asset = "severed_keeper", icon = I .. "Spell_Holy_SealOfWisdom", -- wave 9: the Scarlet Chaplain wears SealOfSacrifice
    flavor = "Guards the Retreat's moonwell from anyone who still believes." },
  sharptalon = { name = "Sharptalon", family = "beast", attr = "fire", hp = 23800, atk = 1160, def = 35, cd = 2, boss = true,
    pattern = { "pierce_armor", "claw", "gore" }, asset = "sharptalon", icon = I .. "Ability_Hunter_Pet_Owl",
    flavor = "A hippogryph gone wild. It hunts from the Retreat's roof." },
  xavian_rogue = { name = "Xavian Rogue", family = "demon", attr = "nature", hp = 6900, atk = 840, def = 15, cd = 2,
    pattern = { "sinister_strike", "stab" }, asset = "xavian_rogue", icon = I .. "Ability_Rogue_CreepingVenom",
    flavor = "Poisons its daggers in the glade's foul water." },
  xavian_felsworn = { name = "Xavian Felsworn", short = "Felsworn", family = "demon", attr = "shadow", hp = 6200, atk = 880, def = 10, cd = 2,
    pattern = { "corruption", "shadow_bolt" }, asset = "xavian_felsworn", icon = I .. "Spell_Shadow_Ritualofsacrifice",
    flavor = "Swore to the fel and has the horns to show for it." },
  xavian_hellcaller = { name = "Xavian Hellcaller", short = "Hellcaller", family = "demon", attr = "fire", hp = 6200, atk = 880, def = 10, cd = 2,
    pattern = { "fireball", "immolate" }, recruit = "xavian_hellcaller", dropRate = 0.15, asset = "xavian_hellcaller", icon = I .. "Spell_Fire_FelFire",
    flavor = "Calls fire down on the trees it used to dance in." },
  akkrilus = { name = "Akkrilus", family = "demon", attr = "fire", hp = 24600, atk = 1200, def = 35, cd = 2, boss = true,
    pattern = { "fire_shield", "immolate", "cleave" }, asset = "akkrilus", icon = I .. "Spell_Shadow_SummonInfernal",
    flavor = "A doomguard the satyrs called up and cannot send back." },
  ---------------------------------------------------------------- Thousand Needles
  screeching_harpy = { name = "Screeching Harpy", short = "Harpy", family = "harpy", attr = "shadow", hp = 6650, atk = 810, def = 15, cd = 2,
    pattern = { "deafening_screech", "claw" }, asset = "screeching_harpy", icon = I .. "Spell_Shadow_ImpPhaseShift",
    flavor = "Nests on the needles and screams at the sky." },
  screeching_windcaller = { name = "Screeching Windcaller", short = "Windcaller", family = "harpy", attr = "nature", hp = 6000, atk = 855, def = 10, cd = 2,
    pattern = { "gust_of_wind", "enveloping_winds" }, asset = "screeching_windcaller", icon = I .. "Ability_Druid_Cyclone",
    flavor = "Throws the canyon wind at anything on the bridges." },
  harb_foulmountain = { name = "Harb Foulmountain", short = "Harb", family = "humanoid", attr = "fire", hp = 23800, atk = 1160, def = 35, cd = 2, boss = true,
    pattern = { "war_stomp", "thrash", "gore" }, asset = "harb_foulmountain", icon = I .. "Ability_WarStomp",
    flavor = "A Grimtotem exile who stomps the canyon floor flat." },
  scalding_elemental = { name = "Scalding Elemental", short = "Scalding Spirit", family = "elemental", attr = "fire", hp = 8000, atk = 870, def = 20, cd = 2,
    pattern = { "scald", "fire_blast" }, asset = "scalding_elemental", icon = I .. "Spell_Fire_ElementalDevastation",
    flavor = "Boils up out of the hot springs." },
  gravelsnout_kobold = { name = "Gravelsnout Kobold", short = "Gravelsnout", family = "kobold", attr = "nature", hp = 7150, atk = 870, def = 15, cd = 2,
    pattern = { "pickaxe", "stab" }, asset = "gravelsnout_kobold", icon = I .. "INV_Misc_1H_Kobold_Shovel_A_01",
    flavor = "Digs for candles that aren't there." },
  gravelsnout_surveyor = { name = "Gravelsnout Surveyor", short = "Surveyor", family = "kobold", attr = "frost", hp = 6400, atk = 910, def = 10, cd = 2,
    pattern = { "frost_bolt", "blizzard" }, recruit = "gravelsnout_surveyor", dropRate = 0.15, asset = "gravelsnout_surveyor", icon = I .. "Spell_Frost_IceFloes",
    flavor = "Freezes the springs to see what is under them." },
  rok_alim = { name = "Rok'Alim the Pounder", short = "Rok'Alim", family = "elemental", attr = "nature", hp = 25400, atk = 1240, def = 35, cd = 2, boss = true,
    pattern = { "smash", "rok_alim_pound", "hide_up" }, asset = "rok_alim", icon = I .. "Spell_Nature_EarthBindTotem",
    flavor = "The Nook's rocks walk when he does." },
  goblin_pit_crewman = { name = "Goblin Pit Crewman", short = "Pit Crewman", family = "goblin", attr = "fire", hp = 7600, atk = 925, def = 15, cd = 2,
    pattern = { "wrench", "nitro_boost" }, preemptive = "starting_line", asset = "goblin_pit_crewman", icon = I .. "INV_Misc_Wrench_02",
    flavor = "Has a wrench in each hand and a bet on the race." },
  sparkleshell_borer = { name = "Sparkleshell Borer", short = "Borer", family = "beast", attr = "frost", hp = 9100, atk = 850, def = 30, cd = 2,
    pattern = { "lightning_hide", "crushing_pinch" }, asset = "sparkleshell_borer", icon = I .. "INV_Misc_Shell_02",
    flavor = "Digs through the salt and sparks when it hits rock." },
  vile_sting = { name = "Vile Sting", family = "beast", attr = "nature", hp = 17450, atk = 1035, def = 30, cd = 2, elite = true,
    pattern = { "venom_sting", "claw" }, asset = "vile_sting", icon = I .. "Ability_PoisonSting",
    flavor = "Sits in the shade under the grandstand and waits." },
  gnome_racer = { name = "Gnome Racer", family = "mechanical", attr = "frost", hp = 8500, atk = 925, def = 20, cd = 2,
    pattern = { "spinning_wheels", "rocket_ram" }, asset = "gnome_racer", icon = I .. "INV_Gizmo_RocketBoot_Destroyed_02",
    flavor = "A gnome rocket car. Its driver is still tuning it mid race." },
  goblin_racer = { name = "Goblin Racer", family = "mechanical", attr = "fire", hp = 27050, atk = 1320, def = 35, cd = 2, boss = true,
    pattern = { "nitro_boost", "spinning_wheels", "rocket_ram" }, preemptive = "starting_line", asset = "goblin_racer", icon = I .. "Ability_Mount_RocketMount",
    flavor = "The goblin rocket car. It wins or it explodes." },
}
for key, e in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  e.key = key
  ns.Enemies[key] = e
end

------------------------------------------------------------------------ actives and leader skills

local actives = {
  -- The Storm Witch's Lightning Bolt, and Nature from the cloud.
  storm_witch_cloud = { name = "Storm Cloud", cd = 5, icon = I .. "Spell_Nature_StormReach",
    effects = { { kind = "strike", attr = "nature", atkMult = 5 }, { kind = "spawn", type = "nature", n = 3 } } },
  -- The Hellcaller's fel fire: Heal turns to Fire, and a Fire strike.
  hellcaller_fire = { name = "Hellfire", cd = 6, icon = I .. "Spell_Fire_FelFire",
    effects = { { kind = "strike", attr = "fire", atkMult = 4 }, { kind = "convert", from = "heal", to = "fire" } } },
  -- The Surveyor's Blizzard: every enemy waits a turn, and Nature turns to Frost.
  surveyor_blizzard = { name = "Blizzard", cd = 6, icon = I .. "Spell_Frost_IceFloes",
    effects = { { kind = "delay", turns = 1 }, { kind = "convert", from = "nature", to = "frost" } } },
}
local leaders = {
  -- Nature: ATK x1.5, RCV x1.2.
  bloodfury_rites = { name = "Bloodfury Rites",
    effects = { { kind = "stat", attr = "nature", atk = 1.5, rcv = 1.2 } } },
  -- Demons: HP x1.2. Fire: ATK x1.5.
  xavian_pact = { name = "Xavian Pact",
    effects = { { kind = "stat", family = "demon", hp = 1.2 }, { kind = "stat", attr = "fire", atk = 1.5 } } },
  -- Frost: ATK x1.5, RCV x1.2.
  gravelsnout_survey = { name = "Gravelsnout Survey",
    effects = { { kind = "stat", attr = "frost", atk = 1.5, rcv = 1.2 } } },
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
  -- Stonetalon's recruit: drops from the Bloodfury Storm Witch (15%) in the Charred Vale.
  bloodfury_storm_witch = { name = "Bloodfury Storm Witch", short = "Storm Witch", family = "harpy", attr = "nature", rarity = 2,
    hp = { 140, 420 }, atk = { 63, 189 }, rcv = { 15, 45 },
    active = "storm_witch_cloud", leader = "bloodfury_rites",
    awakenings = { "enhanced_nature", "skill_boost", "atk_plus" },
    asset = "bloodfury_storm_witch", icon = I .. "Spell_Nature_WrathOfAir_Totem",
    flavor = "Left the flock to chase a thunderstorm and never went back." },
  -- Ashenvale's recruit: drops from the Xavian Hellcaller (15%) in Satyrnaar.
  xavian_hellcaller = { name = "Xavian Hellcaller", short = "Hellcaller", family = "demon", attr = "fire", rarity = 2,
    hp = { 150, 450 }, atk = { 62, 186 }, rcv = { 11, 33 },
    active = "hellcaller_fire", leader = "xavian_pact",
    awakenings = { "enhanced_fire", "atk_plus", "skill_boost" },
    asset = "xavian_hellcaller", icon = I .. "Spell_Fire_FelFire",
    flavor = "Danced out of Satyrnaar one night and kept dancing." },
  -- Thousand Needles' recruit: drops from the Gravelsnout Surveyor (15%) at the Weathered Nook.
  gravelsnout_surveyor = { name = "Gravelsnout Surveyor", short = "Surveyor", family = "kobold", attr = "frost", rarity = 2,
    hp = { 145, 435 }, atk = { 58, 174 }, rcv = { 19, 57 },
    active = "surveyor_blizzard", leader = "gravelsnout_survey",
    awakenings = { "enhanced_frost", "rcv_plus", "skill_boost" },
    asset = "gravelsnout_surveyor", icon = I .. "Spell_Frost_IceFloes",
    flavor = "Maps every tunnel twice and loses the map once." },
}
for key, c in pairs(creatures) do
  assert(not ns.Creatures[key], "duplicate creature " .. key)
  c.key = key
  c.maxLevel = ns.RarityCap[c.rarity] or 20
  ns.Creatures[key] = c
end

------------------------------------------------------------------------ the zones

-- The Stonetalon Mountains (Classic 15 to 27): opens after the Stockade (24), the last chain dungeon below 25.
ns.Dungeons.stonetalon = {
  name = "Stonetalon Mountains", zone = "Stonetalon Mountains", kind = "zone", continent = "kalimdor", opensAfter = "stockade",
  order = 31, recommended = 28, blurb = "The Venture Co. are cutting their way up to the Peak.",
  art = { background = "stonetalon", icon = I .. "Achievement_Zone_Stonetalon_01" },
  stages = {
    { key = "windshear_crag", name = "Windshear Crag", recommended = 25,
      blurb = "Gerenzo runs the Venture Co. camp on the crag.",
      floors = {
        { pool = { "venture_co_engineer", "venture_co_builder" }, count = { 2, 2 } },
        { boss = "gerenzo_wrenchwhistle", adds = { "venture_co_machine_smith" } },
      },
      rewards = { floorXp = 18, bossXp = 26, firstClearXp = 32, floorGold = 55, bossGold = 130, firstClearGold = 280 },
    },
    { key = "charred_vale", name = "The Charred Vale", recommended = 26,
      blurb = "Sister Riven nests among the burned trees.",
      floors = {
        { pool = { "burning_ravager", "rogue_flame_spirit", "blackened_basilisk" }, count = { 2, 2 } },
        { boss = "sister_riven", adds = { "bloodfury_storm_witch" } },
      },
      rewards = { floorXp = 18, bossXp = 26, firstClearXp = 32, floorGold = 56, bossGold = 132, firstClearGold = 284 },
    },
    { main = true, name = "Stonetalon Peak" },
  },
  floors = {
    { pool = { "cenarion_druid", "cenarion_caretaker" }, count = { 2, 2 } },
    { pool = { "wily_fey_dragon", "cenarion_druid" }, count = { 2, 2 } },
    { boss = "nal_taszar", adds = { "wily_fey_dragon" } },
  },
  rewards = { floorXp = 20, bossXp = 29, firstClearXp = 35, floorGold = 60, bossGold = 146, firstClearGold = 312 },
}

-- Ashenvale (Classic 18 to 30): opens after Razorfen Kraul (27), the last chain dungeon below 28.
ns.Dungeons.ashenvale = {
  name = "Ashenvale", zone = "Ashenvale", kind = "zone", continent = "kalimdor", opensAfter = "razorfen_kraul",
  order = 33, recommended = 30, blurb = "The Xavian satyrs have called a demon to Satyrnaar.",
  art = { background = "ashenvale", icon = I .. "Achievement_Zone_Ashenvale_01" },
  stages = {
    { key = "thistlefur_village", name = "Thistlefur Village", recommended = 28,
      blurb = "Oakpaw leads the Thistlefur from the village.",
      floors = {
        { pool = { "thistlefur_avenger", "thistlefur_shaman" }, count = { 2, 2 } },
        { boss = "oakpaw", adds = { "ghostpaw_alpha" } },
      },
      rewards = { floorXp = 19, bossXp = 27, firstClearXp = 33, floorGold = 58, bossGold = 136, firstClearGold = 292 },
    },
    { key = "raynewood_retreat", name = "Raynewood Retreat", recommended = 29,
      blurb = "The Severed druids sleep under Sharptalon's roof.",
      floors = {
        { pool = { "severed_druid", "severed_sleeper" }, count = { 2, 2 } },
        { boss = "sharptalon", adds = { "severed_keeper" } },
      },
      rewards = { floorXp = 19, bossXp = 27, firstClearXp = 33, floorGold = 59, bossGold = 138, firstClearGold = 296 },
    },
    { main = true, name = "Satyrnaar" },
  },
  floors = {
    { pool = { "xavian_rogue", "xavian_felsworn" }, count = { 2, 2 } },
    { pool = { "xavian_hellcaller", "xavian_rogue" }, count = { 2, 2 } },
    { boss = "akkrilus", adds = { "xavian_felsworn" } },
  },
  rewards = { floorXp = 21, bossXp = 30, firstClearXp = 36, floorGold = 62, bossGold = 150, firstClearGold = 320 },
}

-- Thousand Needles (Classic 25 to 35): opens after Razorfen Kraul (27). Its last stage, the Shimmering Flats,
-- is a race (DESIGN.md "Zones for levels 25 to 40").
ns.Dungeons.thousand_needles = {
  name = "Thousand Needles", zone = "Thousand Needles", kind = "zone", continent = "kalimdor", opensAfter = "razorfen_kraul",
  order = 35, recommended = 33, blurb = "The race on the Shimmering Flats is about to start.",
  art = { background = "thousand_needles", icon = I .. "Achievement_Zone_ThousandNeedles_01" },
  stages = {
    { key = "screeching_canyon", name = "The Screeching Canyon", recommended = 29,
      blurb = "Harb Foulmountain stomps among the harpy nests.",
      floors = {
        { pool = { "screeching_harpy", "screeching_windcaller" }, count = { 2, 2 } },
        { boss = "harb_foulmountain", adds = { "screeching_harpy" } },
      },
      rewards = { floorXp = 19, bossXp = 27, firstClearXp = 33, floorGold = 59, bossGold = 138, firstClearGold = 296 },
    },
    { key = "weathered_nook", name = "The Weathered Nook", recommended = 31,
      blurb = "Rok'Alim pounds the rocks by the hot springs.",
      floors = {
        { pool = { "scalding_elemental", "gravelsnout_kobold" }, count = { 2, 2 } },
        { boss = "rok_alim", adds = { "gravelsnout_surveyor" }, bossScale = 0.85 },
      },
      rewards = { floorXp = 20, bossXp = 28, firstClearXp = 34, floorGold = 61, bossGold = 142, firstClearGold = 304 },
    },
    { main = true, name = "The Shimmering Flats" },
  },
  -- The twist stage: a race. The pit crew (floor 1, crewmen only) and the Goblin Racer (floor 3) mark the starting line on spawn.
  floors = {
    { pool = { "goblin_pit_crewman" }, count = { 2, 2 } },
    { elite = "vile_sting", pool = { "sparkleshell_borer" }, count = { 1, 1 } },
    { boss = "goblin_racer", adds = { "gnome_racer" } },
  },
  rewards = { floorXp = 22, bossXp = 31, firstClearXp = 37, floorGold = 65, bossGold = 156, firstClearGold = 332 },
}
