local ADDON, ns = ...
-- Zones, part C (#88): Hillsbrad Foothills, the Arathi Highlands and Stranglethorn Vale, the Eastern Kingdoms' zones for
-- levels 25 to 40. Pure data on the contract in Core/Zones.lua (kind = "zone", outside ns.DungeonOrder). Loaded after
-- Content/ZonesB.lua and Content/Kalimdor.lua.
--
-- Openers (the last chain dungeon below each zone's first stage): Hillsbrad (25 to 28) opens after the Stockade (24);
-- Arathi (31 to 36) and Stranglethorn (31 to 40) open after Gnomeregan (30). Every first stage is 31 or lower, so a
-- chain dungeon added at 31 or above (the Scarlet Monastery, #85) does not change an opener.
-- Places: every enemy and boss is placed by its spawns in the Classic dump (`creature` rows read against game_tele),
-- except where DESIGN.md "Lore liberties" says otherwise (Lady Zephris on the Eastern Strand, Jimmy the Bleeder in
-- Durnholde, Geomancer Flintdagger in Drywhisker Gorge, and the Bloodsail captains in the Gurubashi Arena).
-- Displays: every enemy has its own row in tools/extract/dungeon_assets.json, the NPC's Classic ModelId1, verified by
-- tools/extract/build_assets.py. New meshes: the Bloodsail Swashbuckler's pirate model and Colonel Kurzen's heavy armor.
-- The Syndicate, Kurzen, Dun Garok,
-- Witherbark, Bloodscalp and Bloodsail humanoids are HD character models (a client check).
-- Colours: an enemy's colour follows its Classic spells (spell_template's school) where it has one; physical fighters take
-- their kind's colour (murlocs and naga Frost, ogres Nature, rogues Shadow, raptors Fire) and are spread over the colours
-- left where a stage would otherwise be one colour.
-- The Gurubashi Arena is Stranglethorn's special last stage: four fights in a row, each a boss, with Bloodsail pirates
-- at the end. It uses only existing rules (Captain Keelhaul's powder kegs are bombs).
-- Recruits (2 stars, the colour of the enemy they drop from, 15%): the Dun Garok Priest (Hillsbrad), the Boulderfist
-- Magus (Arathi), the Kurzen Headshrinker and the Bloodsail Mage (Stranglethorn).
local I = "Interface\\Icons\\"

------------------------------------------------------------------------ enemy actions

local actions = {
  -- Hillsbrad Foothills
  tidehunter_nova = { action = "bind", name = "Frost Nova", turns = 1, icon = I .. "Spell_Frost_FrostNova" },
  deafening_screech = { action = "atkDown", name = "Deafening Screech", reduce = 0.2, turns = 2, icon = I .. "Spell_Shadow_DeathScream" },
  holy_strike = { action = "attack", name = "Holy Strike", mult = 1.3, icon = I .. "Spell_Holy_SealOfMight" },
  piercing_shot = { action = "attack", name = "Piercing Shot", mult = 1.4, icon = I .. "INV_Weapon_Rifle_01" },
  holy_smite = { action = "attack", name = "Holy Smite", mult = 1.3, icon = I .. "Spell_Holy_HolySmite" },
  stoneform = { action = "shield", name = "Stoneform", reduce = 0.5, turns = 2, icon = I .. "Spell_Shadow_UnholyStrength" },
  backstab = { action = "attack", name = "Backstab", mult = 1.5, icon = I .. "Ability_BackStab" },
  -- Arathi Highlands
  wither_touch = { action = "rcvDown", name = "Wither Touch", reduce = 0.25, turns = 2, icon = I .. "Spell_Shadow_LifeDrain" },
  shadow_bolt_volley = { action = "attack", name = "Shadow Bolt Volley", mult = 0.75, hits = 2, icon = I .. "Spell_Shadow_ShadowBolt" },
  -- Stranglethorn Vale
  shrink = { action = "atkDown", name = "Shrink", reduce = 0.25, turns = 2, icon = I .. "Spell_Shadow_AbominationExplosion" },
  garrote = { action = "poison", name = "Garrote", mult = 0.45, turns = 3, icon = I .. "Ability_Rogue_Garrote" },
  -- Roloch's telegraphed hit: a two-turn countdown, then the whole team takes it.
  roloch_crush = { action = "attack", name = "Crushing Blow", mult = 1.8, cd = 2, icon = I .. "Ability_Warrior_DecisiveStrike" },
  -- Captain Keelhaul rolls powder kegs onto the arena sand: three bombs on the board.
  powder_kegs = { action = "bombs", name = "Powder Kegs", n = 3, fuse = 3, mult = 0.5, icon = I .. "INV_Misc_Bomb_05" },
  exploding_shot = { action = "attack", name = "Exploding Shot", mult = 1.5, icon = I .. "Spell_Fire_SelfDestruct" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies

local enemies = {
  ---------------------------------------------------------------- Hillsbrad Foothills
  torn_fin_muckdweller = { name = "Torn Fin Muckdweller", short = "Muckdweller", family = "murloc", attr = "nature", hp = 5750, atk = 700, def = 15, cd = 2,
    pattern = { "murloc_spear", "infected_wound" }, asset = "torn_fin_muckdweller", icon = I .. "INV_Misc_Fish_16",
    flavor = "Lives in the silt under the Southshore piers." },
  torn_fin_tidehunter = { name = "Torn Fin Tidehunter", short = "Tidehunter", family = "murloc", attr = "frost", hp = 5200, atk = 735, def = 10, cd = 2,
    pattern = { "frost_bolt", "tidehunter_nova" }, asset = "torn_fin_tidehunter", icon = I .. "Spell_Frost_ChillingBlast",
    flavor = "Freezes the shallows so the others can catch up." },
  daggerspine_shorehunter = { name = "Daggerspine Shorehunter", short = "Shorehunter", family = "naga", attr = "frost", hp = 6450, atk = 700, def = 20, cd = 2,
    pattern = { "trident_thrust", "slash" }, asset = "daggerspine_shorehunter", icon = I .. "INV_Spear_06",
    flavor = "Throws spears at anything that walks the strand." },
  lady_zephris = { name = "Lady Zephris", family = "naga", attr = "shadow", hp = 20500, atk = 1000, def = 35, cd = 2, boss = true,
    pattern = { "shadow_word_pain", "deafening_screech", "shadow_bolt" }, asset = "lady_zephris", icon = I .. "Spell_Shadow_ShadowEmbrace",
    flavor = "The Daggerspine siren who calls the tide up the beach." },
  dun_garok_mountaineer = { name = "Dun Garok Mountaineer", short = "Mountaineer", family = "dwarf", attr = "holy", hp = 6950, atk = 755, def = 20, cd = 2,
    pattern = { "holy_strike", "devotion_aura" }, asset = "dun_garok_mountaineer", icon = I .. "Spell_Holy_HolyProtection",
    flavor = "Guards the gate of Dun Garok with a hammer and a prayer." },
  dun_garok_rifleman = { name = "Dun Garok Rifleman", short = "Rifleman", family = "dwarf", attr = "fire", hp = 6200, atk = 755, def = 15, cd = 2,
    pattern = { "piercing_shot", "slash" }, asset = "dun_garok_rifleman", icon = I .. "INV_Ammo_Bullet_02",
    flavor = "Keeps powder dry on the walls above the pass." },
  dun_garok_priest = { name = "Dun Garok Priest", short = "Garok Priest", family = "dwarf", attr = "holy", hp = 5600, atk = 795, def = 10, cd = 2,
    pattern = { "holy_smite", "holy_light" }, recruit = "dun_garok_priest", dropRate = 0.15, asset = "dun_garok_priest", icon = I .. "Spell_Holy_Heal02",
    flavor = "Mends the fortress guard faster than you can knock them down." },
  captain_ironhill = { name = "Captain Ironhill", family = "dwarf", attr = "frost", hp = 22150, atk = 1080, def = 35, cd = 2, boss = true,
    pattern = { "shield_slam", "stoneform", "pummel" }, asset = "captain_ironhill", icon = I .. "INV_Shield_08",
    flavor = "Has held Dun Garok through three sieges and a bad winter." },
  syndicate_watchman = { name = "Syndicate Watchman", short = "Watchman", family = "humanoid", attr = "frost", hp = 7750, atk = 720, def = 30, cd = 2,
    pattern = { "slash", "shield_slam" }, asset = "syndicate_watchman", icon = I .. "INV_Shield_09",
    flavor = "Paid to stand on the keep's walls, and does nothing else." },
  syndicate_rogue = { name = "Syndicate Rogue", short = "Rogue", family = "humanoid", attr = "shadow", hp = 6450, atk = 785, def = 15, cd = 2,
    pattern = { "backstab", "stab" }, asset = "syndicate_rogue", icon = I .. "Ability_Rogue_Disguise",
    flavor = "Waits in the shadow of the gatehouse." },
  syndicate_shadow_mage = { name = "Syndicate Shadow Mage", short = "Shadow Mage", family = "humanoid", attr = "shadow", hp = 5800, atk = 825, def = 10, cd = 2,
    pattern = { "shadow_bolt", "curse_of_weakness" }, asset = "syndicate_shadow_mage", icon = I .. "Spell_Shadow_ShadowBolt",
    flavor = "Studies the dark arts in the keep's old chapel." },
  jimmy_the_bleeder = { name = "Jimmy the Bleeder", family = "humanoid", attr = "nature", hp = 22950, atk = 1120, def = 35, cd = 2, boss = true,
    pattern = { "backstab", "rend", "sinister_strike" }, thresholds = { { below = 0.5, enrage = true } }, asset = "jimmy_the_bleeder", icon = I .. "Ability_Rogue_Rupture",
    flavor = "Coats every knife he owns in poison." },
  ---------------------------------------------------------------- Arathi Highlands
  witherbark_troll = { name = "Witherbark Troll", family = "humanoid", attr = "shadow", hp = 7150, atk = 870, def = 15, cd = 2,
    pattern = { "wither_touch", "slash" }, asset = "witherbark_troll", icon = I .. "INV_Misc_Head_Troll_01",
    flavor = "Hunts the hills around the village with a bone axe." },
  highland_strider = { name = "Highland Strider", family = "beast", attr = "fire", hp = 8000, atk = 870, def = 20, cd = 2,
    pattern = { "raptor_thrash", "bite" }, asset = "highland_strider", icon = I .. "Ability_Hunter_Pet_TallStrider",
    flavor = "Runs the highland grass in packs of three." },
  witherbark_shadowcaster = { name = "Witherbark Shadowcaster", short = "Shadowcaster", family = "humanoid", attr = "shadow", hp = 6400, atk = 910, def = 10, cd = 2,
    pattern = { "shadow_bolt", "curse_of_agony" }, asset = "witherbark_shadowcaster", icon = I .. "Spell_Shadow_Curse",
    flavor = "Reads omens in the smoke over the village." },
  zalas_witherbark = { name = "Zalas Witherbark", family = "humanoid", attr = "frost", hp = 25400, atk = 1240, def = 35, cd = 2, boss = true,
    pattern = { "chains_of_ice", "shadow_bolt_volley", "frost_bolt" }, asset = "zalas_witherbark", icon = I .. "Spell_Frost_IceShard",
    flavor = "Rules the Witherbark from a hut of bones and ice." },
  drywhisker_kobold = { name = "Drywhisker Kobold", short = "Drywhisker", family = "kobold", attr = "nature", hp = 7600, atk = 925, def = 15, cd = 2,
    pattern = { "pickaxe", "rat_thrash" }, asset = "drywhisker_kobold", icon = I .. "INV_Pick_01",
    flavor = "Digs for copper in the gorge and bites when interrupted." },
  drywhisker_surveyor = { name = "Drywhisker Surveyor", short = "Surveyor", family = "kobold", attr = "frost", hp = 6850, atk = 970, def = 10, cd = 2,
    pattern = { "frost_bolt", "frost_armor" }, asset = "drywhisker_surveyor", icon = I .. "Spell_Frost_FrostWard",
    flavor = "Maps the tunnels with frost so they stay where he left them." },
  geomancer_flintdagger = { name = "Geomancer Flintdagger", short = "Flintdagger", family = "kobold", attr = "fire", hp = 27050, atk = 1320, def = 35, cd = 2, boss = true,
    pattern = { "fireball", "fire_shield", "flamestrike" }, asset = "geomancer_flintdagger", icon = I .. "Spell_Fire_SunKey",
    flavor = "The gorge's fire speaker. His candle never goes out." },
  syndicate_prowler = { name = "Syndicate Prowler", short = "Prowler", family = "humanoid", attr = "shadow", hp = 8300, atk = 1010, def = 15, cd = 2,
    pattern = { "sinister_strike", "disarm" }, asset = "syndicate_prowler", icon = I .. "Ability_Rogue_DirtyDeeds",
    flavor = "Knows every broken stair in Stromgarde." },
  syndicate_conjuror = { name = "Syndicate Conjuror", short = "Conjuror", family = "humanoid", attr = "shadow", hp = 7450, atk = 1060, def = 10, cd = 2,
    pattern = { "shadow_bolt", "skill_drain" }, asset = "syndicate_conjuror", icon = I .. "Spell_Shadow_DemonicCircleSummon",
    flavor = "Calls voidwalkers to carry the Syndicate's loot." },
  boulderfist_mauler = { name = "Boulderfist Mauler", short = "Mauler", family = "ogre", attr = "nature", hp = 9250, atk = 1010, def = 20, cd = 2,
    pattern = { "smash", "thrash" }, asset = "boulderfist_mauler", icon = I .. "INV_Mace_05",
    flavor = "Pounds the old walls flat, one stone at a time." },
  boulderfist_magus = { name = "Boulderfist Magus", short = "Magus", family = "ogre", attr = "frost", hp = 7450, atk = 1060, def = 10, cd = 2,
    pattern = { "frost_bolt", "frost_armor" }, recruit = "boulderfist_magus", dropRate = 0.15, asset = "boulderfist_magus", icon = I .. "Spell_Frost_ChillingBolt",
    flavor = "The only Boulderfist who can read, and he reads spellbooks." },
  kovork = { name = "Kovork", family = "ogre", attr = "fire", hp = 19050, atk = 1130, def = 30, cd = 2, elite = true,
    pattern = { "smash", "cleave" }, thresholds = { { below = 0.5, enrage = true } }, asset = "kovork", icon = I .. "Ability_Warrior_Rampage",
    -- Wave 9: Ability_Warrior_Rampage, since #85's Scarlet Myrmidon wears Ability_Warrior_InnerRage.
    flavor = "Kicks down the keep's doors for the fun of it." },
  lord_falconcrest = { name = "Lord Falconcrest", family = "humanoid", attr = "holy", hp = 29500, atk = 1440, def = 35, cd = 2, boss = true,
    pattern = { "cleave", "disarm", "demoralizing_shout" }, asset = "lord_falconcrest", icon = I .. "INV_Helmet_66",
    flavor = "Sold Stromgarde's keys to the Syndicate and calls it a lordship." },
  ---------------------------------------------------------------- Stranglethorn Vale
  kurzen_jungle_fighter = { name = "Kurzen Jungle Fighter", short = "Jungle Fighter", family = "humanoid", attr = "frost", hp = 8550, atk = 800, def = 30, cd = 2,
    pattern = { "slash", "shield_slam" }, asset = "kurzen_jungle_fighter", icon = I .. "INV_Shield_07",
    flavor = "Hasn't seen Stormwind in years and doesn't miss it." },
  kurzen_medicine_man = { name = "Kurzen Medicine Man", short = "Medicine Man", family = "humanoid", attr = "holy", hp = 6400, atk = 910, def = 10, cd = 2,
    pattern = { "holy_smite", "grizlak_renew" }, asset = "kurzen_medicine_man", icon = I .. "Spell_Holy_LesserHeal",
    flavor = "Patches up the compound with jungle herbs." },
  kurzen_headshrinker = { name = "Kurzen Headshrinker", short = "Headshrinker", family = "humanoid", attr = "shadow", hp = 6400, atk = 910, def = 10, cd = 2,
    pattern = { "shadow_bolt", "shrink" }, recruit = "kurzen_headshrinker", dropRate = 0.15, asset = "kurzen_headshrinker", icon = I .. "Spell_Shadow_Charm",
    flavor = "Learned his trade from the trolls, who want it back." },
  colonel_kurzen = { name = "Colonel Kurzen", family = "humanoid", attr = "nature", hp = 25400, atk = 1240, def = 35, cd = 2, boss = true,
    pattern = { "garrote", "smoke_bomb", "sinister_strike" }, asset = "colonel_kurzen", icon = I .. "Ability_Rogue_Garrote",
    flavor = "Deserted the army and took a company with him." },
  bloodscalp_warrior = { name = "Bloodscalp Warrior", short = "Bloodscalp", family = "humanoid", attr = "fire", hp = 8750, atk = 950, def = 20, cd = 2,
    pattern = { "slash", "disarm" }, asset = "bloodscalp_warrior", icon = I .. "INV_Axe_04",
    flavor = "Paints his face red before every raid." },
  bloodscalp_scavenger = { name = "Bloodscalp Scavenger", short = "Scavenger", family = "humanoid", attr = "nature", hp = 7800, atk = 950, def = 15, cd = 2,
    pattern = { "deadly_poison", "stab" }, asset = "bloodscalp_scavenger", icon = I .. "Ability_Rogue_DeadlyBrew",
    flavor = "Picks over the ruins for anything with an edge." },
  bloodscalp_beastmaster = { name = "Bloodscalp Beastmaster", short = "Beastmaster", family = "humanoid", attr = "frost", hp = 7800, atk = 950, def = 15, cd = 2,
    pattern = { "frost_arrows", "bite" }, asset = "bloodscalp_beastmaster", icon = I .. "Ability_Hunter_BeastTaming",
    flavor = "Raised his raptor from an egg he stole." },
  gan_zulah = { name = "Gan'zulah", family = "humanoid", attr = "shadow", hp = 27900, atk = 1360, def = 35, cd = 2, boss = true,
    pattern = { "cleave", "uppercut", "slash" }, thresholds = { { below = 0.5, enrage = true } }, asset = "gan_zulah", icon = I .. "Ability_Warrior_BloodBath",
    flavor = "The Bloodscalp chief keeps his throne in the ruins." },
  mosh_ogg_warmonger = { name = "Mosh'Ogg Warmonger", short = "Warmonger", family = "ogre", attr = "nature", hp = 9550, atk = 1035, def = 20, cd = 2,
    pattern = { "thunder_clap", "smash" }, asset = "mosh_ogg_warmonger", icon = I .. "INV_Mace_06",
    flavor = "Stamps until the ground shakes, then keeps stamping." },
  mosh_ogg_spellcrafter = { name = "Mosh'Ogg Spellcrafter", short = "Spellcrafter", family = "ogre", attr = "fire", hp = 7650, atk = 1090, def = 10, cd = 2,
    pattern = { "fireball", "flamestrike" }, asset = "mosh_ogg_spellcrafter", icon = I .. "Spell_Fire_BurningSpeed",
    flavor = "Sets the mound's cooking fires with a single word." },
  roloch = { name = "Roloch", family = "ogre", attr = "frost", hp = 30350, atk = 1480, def = 35, cd = 2, boss = true,
    pattern = { "cleave", "roloch_crush", "smash" }, asset = "roloch", icon = I .. "Ability_Warrior_Devastate",
    flavor = "Wanders the hills alone, and the other ogres leave him to it." },
  young_jungle_stalker = { name = "Young Jungle Stalker", short = "Jungle Stalker", family = "beast", attr = "frost", hp = 9200, atk = 1120, def = 15, cd = 2,
    pattern = { "raptor_thrash", "bite" }, asset = "young_jungle_stalker", icon = I .. "Ability_Hunter_BeastCall02",
    flavor = "Follows Tethis around the arena sand." },
  tethis = { name = "Tethis", family = "beast", attr = "fire", hp = 32800, atk = 1600, def = 35, cd = 2, boss = true,
    pattern = { "raptor_thrash", "tendon_rip", "bite" }, asset = "tethis", icon = I .. "Ability_Druid_Disembowel",
    flavor = "The arena's own raptor. Nobody remembers who let it in." },
  verifonix = { name = "Verifonix", family = "goblin", attr = "shadow", hp = 32800, atk = 1600, def = 35, cd = 2, boss = true,
    pattern = { "sinister_strike", "stab", "smoke_bomb" }, asset = "verifonix", icon = I .. "INV_Misc_Coin_02",
    flavor = "A goblin the arena pays to guard its chest." },
  bloodsail_swashbuckler = { name = "Bloodsail Swashbuckler", short = "Swashbuckler", family = "humanoid", attr = "frost", hp = 9200, atk = 1120, def = 15, cd = 2,
    pattern = { "disarm", "kick" }, asset = "bloodsail_swashbuckler", icon = I .. "INV_Sword_36",
    flavor = "Climbs the arena wall with a cutlass in his teeth." },
  bloodsail_mage = { name = "Bloodsail Mage", family = "humanoid", attr = "fire", hp = 8300, atk = 1175, def = 10, cd = 2,
    pattern = { "fireball", "fire_shield" }, recruit = "bloodsail_mage", dropRate = 0.15, asset = "bloodsail_mage", icon = I .. "Spell_Fire_FlameTounge",
    flavor = "Keeps the powder dry and the cannons warm." },
  bloodsail_warlock = { name = "Bloodsail Warlock", short = "Warlock", family = "humanoid", attr = "shadow", hp = 8300, atk = 1175, def = 10, cd = 2,
    pattern = { "shadow_bolt", "curse_of_weakness" }, asset = "bloodsail_warlock", icon = I .. "Spell_Shadow_DemonicPact",
    flavor = "Binds demons to scrub the decks." },
  captain_keelhaul = { name = "Captain Keelhaul", family = "goblin", attr = "fire", hp = 32800, atk = 1600, def = 35, cd = 2, boss = true,
    pattern = { "powder_kegs", "exploding_shot", "demoralizing_shout" }, preemptive = "powder_kegs", asset = "captain_keelhaul", icon = I .. "INV_Misc_Ammo_Gunpowder_01",
    flavor = "Rolls powder kegs into the arena and lights them all." },
  fleet_master_firallon = { name = "Fleet Master Firallon", short = "Firallon", family = "humanoid", attr = "holy", hp = 32800, atk = 1600, def = 35, cd = 2, boss = true,
    pattern = { "cleave", "rally", "disarm" }, thresholds = { { below = 0.5, enrage = true } }, asset = "fleet_master_firallon", icon = I .. "INV_Helmet_31",
    flavor = "Wants the arena chest for the Bloodsail fleet." },
}
for key, e in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  e.key = key
  ns.Enemies[key] = e
end

------------------------------------------------------------------------ actives and leader skills

local actives = {
  -- The Dun Garok Priest's Heal: the team heals, and Shadow turns to Holy.
  garok_prayer = { name = "Prayer of Mending", cd = 6, icon = I .. "Spell_Holy_Heal02",
    effects = { { kind = "heal", rcvMult = 2 }, { kind = "convert", from = "shadow", to = "holy" } } },
  -- The Boulderfist Magus's Frostbolt, and Frost for the next one.
  magus_frostbolt = { name = "Ogre Frostbolt", cd = 5, icon = I .. "Spell_Frost_ChillingBolt",
    effects = { { kind = "strike", attr = "frost", atkMult = 5 }, { kind = "spawn", type = "frost", n = 3 } } },
  -- The Headshrinker's Shrink: every enemy waits a turn, and Heal turns to Shadow.
  headshrinker_shrink = { name = "Shrink", cd = 6, icon = I .. "Spell_Shadow_Charm",
    effects = { { kind = "delay", turns = 1 }, { kind = "convert", from = "heal", to = "shadow" } } },
  -- The Bloodsail Mage's Fireball, and Frost turns to Fire.
  bloodsail_broadside = { name = "Broadside", cd = 6, icon = I .. "Spell_Fire_FlameTounge",
    effects = { { kind = "strike", attr = "fire", atkMult = 5 }, { kind = "convert", from = "frost", to = "fire" } } },
}
local leaders = {
  -- Holy: HP x1.2, ATK x1.5.
  dun_garok_faith = { name = "Dun Garok Faith",
    effects = { { kind = "stat", attr = "holy", hp = 1.2, atk = 1.5 } } },
  -- Frost: HP x1.15, ATK x1.5.
  boulderfist_might = { name = "Boulderfist Might",
    effects = { { kind = "stat", attr = "frost", hp = 1.15, atk = 1.5 } } },
  -- Shadow: ATK x1.5, RCV x1.2.
  jungle_craft = { name = "Jungle Craft",
    effects = { { kind = "stat", attr = "shadow", atk = 1.5, rcv = 1.2 } } },
  -- Fire: HP x1.15, ATK x1.5.
  bloodsail_colors = { name = "Bloodsail Colors",
    effects = { { kind = "stat", attr = "fire", hp = 1.15, atk = 1.5 } } },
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
  -- Hillsbrad's recruit: drops from the Dun Garok Priest (15%) at Dun Garok.
  dun_garok_priest = { name = "Dun Garok Priest", short = "Garok Priest", family = "dwarf", attr = "holy", rarity = 2,
    hp = { 150, 450 }, atk = { 55, 165 }, rcv = { 24, 72 },
    active = "garok_prayer", leader = "dun_garok_faith",
    awakenings = { "enhanced_holy", "rcv_plus", "skill_boost" },
    asset = "dun_garok_priest", icon = I .. "Spell_Holy_Heal02",
    flavor = "Left Dun Garok with a hammer, a holy book and the last keg of stout." },
  -- Arathi's recruit: drops from the Boulderfist Magus (15%) in Stromgarde Keep.
  boulderfist_magus = { name = "Boulderfist Magus", short = "Magus", family = "ogre", attr = "frost", rarity = 2,
    hp = { 165, 495 }, atk = { 62, 186 }, rcv = { 12, 36 },
    active = "magus_frostbolt", leader = "boulderfist_might",
    awakenings = { "enhanced_frost", "hp_plus", "skill_boost" },
    asset = "boulderfist_magus", icon = I .. "Spell_Frost_ChillingBolt",
    flavor = "Learned one spell from a Stromgarde book. Casts it at everything." },
  -- Stranglethorn's first recruit: drops from the Kurzen Headshrinker (15%) at Kurzen's Compound.
  kurzen_headshrinker = { name = "Kurzen Headshrinker", short = "Headshrinker", family = "humanoid", attr = "shadow", rarity = 2,
    hp = { 145, 435 }, atk = { 63, 189 }, rcv = { 14, 42 },
    active = "headshrinker_shrink", leader = "jungle_craft",
    awakenings = { "enhanced_shadow", "extend_time", "atk_plus" },
    asset = "kurzen_headshrinker", icon = I .. "Spell_Shadow_Charm",
    flavor = "Knows a dozen troll curses and uses the small one most." },
  -- Stranglethorn's second recruit: drops from the Bloodsail Mage (15%) in the Gurubashi Arena.
  bloodsail_mage = { name = "Bloodsail Mage", family = "humanoid", attr = "fire", rarity = 2,
    hp = { 140, 420 }, atk = { 64, 192 }, rcv = { 14, 42 },
    active = "bloodsail_broadside", leader = "bloodsail_colors",
    awakenings = { "enhanced_fire", "atk_plus", "skill_boost" },
    asset = "bloodsail_mage", icon = I .. "Spell_Fire_FlameTounge",
    flavor = "Jumped ship at the arena. The fleet still owes him wages." },
}
for key, c in pairs(creatures) do
  assert(not ns.Creatures[key], "duplicate creature " .. key)
  c.key = key
  c.maxLevel = ns.RarityCap[c.rarity] or 20
  ns.Creatures[key] = c
end

------------------------------------------------------------------------ the zones

-- Hillsbrad Foothills (Classic 20 to 30): opens after the Stockade (24), the last chain dungeon below 25.
ns.Dungeons.hillsbrad = {
  name = "Hillsbrad Foothills", zone = "Hillsbrad Foothills", kind = "zone", continent = "eastern", opensAfter = "stockade",
  order = 30, recommended = 28, blurb = "The Syndicate hold Durnholde Keep above the farms.",
  art = { background = "hillsbrad", icon = I .. "Achievement_Zone_HillsbradFoothills" },
  stages = {
    { key = "eastern_strand", name = "The Eastern Strand", recommended = 25,
      blurb = "Lady Zephris calls the tide up the beach.",
      floors = {
        { pool = { "torn_fin_muckdweller", "torn_fin_tidehunter" }, count = { 2, 2 } },
        { boss = "lady_zephris", adds = { "daggerspine_shorehunter" } },
      },
      rewards = { floorXp = 18, bossXp = 26, firstClearXp = 32, floorGold = 55, bossGold = 130, firstClearGold = 280 },
    },
    { key = "dun_garok", name = "Dun Garok", recommended = 27,
      blurb = "Captain Ironhill holds the old dwarven fortress.",
      floors = {
        { pool = { "dun_garok_rifleman", "dun_garok_priest" }, count = { 2, 2 } },
        { boss = "captain_ironhill", adds = { "dun_garok_mountaineer" } },
      },
      rewards = { floorXp = 19, bossXp = 27, firstClearXp = 33, floorGold = 57, bossGold = 134, firstClearGold = 288 },
    },
    { main = true, name = "Durnholde Keep" },
  },
  floors = {
    { pool = { "syndicate_watchman", "syndicate_rogue" }, count = { 2, 2 } },
    { pool = { "syndicate_shadow_mage", "syndicate_watchman" }, count = { 2, 2 } },
    { boss = "jimmy_the_bleeder", adds = { "syndicate_rogue" } },
  },
  rewards = { floorXp = 20, bossXp = 29, firstClearXp = 35, floorGold = 60, bossGold = 146, firstClearGold = 312 },
}

-- The Arathi Highlands (Classic 30 to 40): opens after Gnomeregan (30), the last chain dungeon below 31.
ns.Dungeons.arathi = {
  name = "Arathi Highlands", zone = "Arathi Highlands", kind = "zone", continent = "eastern", opensAfter = "gnomeregan",
  order = 32, recommended = 36, blurb = "Ogres and the Syndicate fight over Stromgarde.",
  art = { background = "arathi", icon = I .. "Achievement_Zone_ArathiHighlands_01" },
  stages = {
    { key = "witherbark_village", name = "Witherbark Village", recommended = 31,
      blurb = "Zalas Witherbark rules the trolls of the hills.",
      floors = {
        { pool = { "witherbark_troll", "highland_strider" }, count = { 2, 2 } },
        { boss = "zalas_witherbark", adds = { "witherbark_shadowcaster" } },
      },
      rewards = { floorXp = 20, bossXp = 28, firstClearXp = 34, floorGold = 61, bossGold = 142, firstClearGold = 304 },
    },
    { key = "drywhisker_gorge", name = "Drywhisker Gorge", recommended = 33,
      blurb = "The kobolds dig under Geomancer Flintdagger's eye.",
      floors = {
        { pool = { "drywhisker_kobold", "drywhisker_surveyor" }, count = { 2, 2 } },
        { boss = "geomancer_flintdagger", adds = { "drywhisker_kobold" } },
      },
      rewards = { floorXp = 21, bossXp = 29, firstClearXp = 35, floorGold = 63, bossGold = 146, firstClearGold = 312 },
    },
    { main = true, name = "Stromgarde Keep" },
  },
  floors = {
    { pool = { "syndicate_prowler", "syndicate_conjuror", "boulderfist_mauler" }, count = { 2, 2 } },
    { elite = "kovork", pool = { "boulderfist_magus" }, count = { 1, 1 } },
    { boss = "lord_falconcrest", adds = { "syndicate_prowler" } },
  },
  rewards = { floorXp = 23, bossXp = 32, firstClearXp = 38, floorGold = 68, bossGold = 162, firstClearGold = 344 },
}

-- Stranglethorn Vale (Classic 30 to 45): opens after Gnomeregan (30). Its last stage, the Gurubashi Arena, is
-- four fights in a row, each against a boss (DESIGN.md "Zones for levels 25 to 40").
ns.Dungeons.stranglethorn = {
  name = "Stranglethorn Vale", zone = "Stranglethorn Vale", kind = "zone", continent = "eastern", opensAfter = "gnomeregan",
  order = 34, recommended = 40, blurb = "Bloodsail pirates have stormed the Gurubashi Arena.",
  art = { background = "stranglethorn", icon = I .. "Achievement_Zone_Stranglethorn_01" },
  stages = {
    { key = "kurzens_compound", name = "Kurzen's Compound", recommended = 31,
      blurb = "Colonel Kurzen's deserters hold the jungle camp.",
      floors = {
        { pool = { "kurzen_jungle_fighter", "kurzen_medicine_man" }, count = { 2, 2 } },
        { boss = "colonel_kurzen", adds = { "kurzen_headshrinker" } },
      },
      rewards = { floorXp = 20, bossXp = 28, firstClearXp = 34, floorGold = 61, bossGold = 142, firstClearGold = 304 },
    },
    { key = "zul_kunda", name = "Zul'Kunda", recommended = 34,
      blurb = "Gan'zulah's Bloodscalp raid from the old ruins.",
      floors = {
        { pool = { "bloodscalp_warrior", "bloodscalp_scavenger" }, count = { 2, 2 } },
        { boss = "gan_zulah", adds = { "bloodscalp_beastmaster" }, bossScale = 0.85 },
      },
      rewards = { floorXp = 21, bossXp = 29, firstClearXp = 35, floorGold = 64, bossGold = 148, firstClearGold = 316 },
    },
    { key = "mosh_ogg_mound", name = "Mosh'Ogg Ogre Mound", recommended = 37,
      blurb = "Roloch walks the hills above the ogre mound.",
      floors = {
        { pool = { "mosh_ogg_warmonger", "mosh_ogg_spellcrafter" }, count = { 2, 2 } },
        { boss = "roloch", adds = { "mosh_ogg_warmonger" }, bossScale = 0.75 },
      },
      rewards = { floorXp = 22, bossXp = 30, firstClearXp = 36, floorGold = 67, bossGold = 154, firstClearGold = 328 },
    },
    { main = true, name = "Gurubashi Arena" },
  },
  -- The special last stage: four boss fights in a row on the arena sand.
  floors = {
    { boss = "tethis", adds = { "young_jungle_stalker" }, scale = 0.7, bossScale = 0.6 },
    { boss = "verifonix", adds = { "bloodsail_swashbuckler" }, scale = 0.7, bossScale = 0.6 },
    { boss = "captain_keelhaul", adds = { "bloodsail_mage" }, scale = 0.7, bossScale = 0.55 },
    { boss = "fleet_master_firallon", adds = { "bloodsail_swashbuckler", "bloodsail_warlock" }, scale = 0.7, bossScale = 0.6 },
  },
  rewards = { floorXp = 24, bossXp = 33, firstClearXp = 39, floorGold = 72, bossGold = 170, firstClearGold = 360 },
}
