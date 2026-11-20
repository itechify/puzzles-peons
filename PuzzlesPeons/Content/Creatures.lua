local ADDON, ns = ...
-- The creature roster. Pure data. Stats grow linearly from level 1 to maxLevel (Core/Progression.lua).
-- `asset` is a key into ns.AssetIds.creatures (display IDs, reconciled by the integrator);
-- `icon` is a fallback portrait. Icons marked `-- verify` are not confirmed to exist in the client.

local I = "Interface\\Icons\\"

-- Rarity sets the level cap.
ns.RarityCap = { [1] = 15, [2] = 20, [3] = 25 }

ns.Creatures = {
  ---------------------------------------------------------------- Murloc Tide
  murloc_tidehunter = { name = "Murloc Tidehunter", family = "murloc", attr = "frost", rarity = 2,
    hp = { 138, 414 }, atk = { 53, 160 }, rcv = { 14, 42 },
    active = "tide_call", leader = "mrglglgl",
    evolvesTo = "murloc_tidecaller", evolveItem = "foe_reaper_core", evolveGold = 600,
    asset = "murloc_tidehunter", icon = I .. "INV_Misc_Head_Murloc_01",
    flavor = "Hunts the tide line at dawn. Mostly hunts crabs. Sometimes hunts you." },
  murloc_forager = { name = "Murloc Forager", family = "murloc", attr = "nature", rarity = 2,
    hp = { 129, 386 }, atk = { 42, 127 }, rcv = { 24, 72 },
    active = "forage", leader = "shore_gatherer",
    asset = "murloc_forager", icon = I .. "INV_Misc_Head_Murloc_01",
    flavor = "Knows which kelp is tasty and which kelp is poisonous. Eats both anyway." },
  murloc_oracle = { name = "Murloc Oracle", family = "murloc", attr = "frost", sub = "nature", rarity = 2,
    hp = { 110, 331 }, atk = { 48, 144 }, rcv = { 18, 54 },
    active = "frost_shock", leader = "oracle_sight",
    asset = "murloc_oracle", icon = I .. "INV_Misc_Head_Murloc_01",
    flavor = "Reads the future in fish bones. The future is always more fish." },
  murloc_coastrunner = { name = "Murloc Coastrunner", family = "murloc", attr = "nature", rarity = 2,
    hp = { 124, 373 }, atk = { 50, 149 }, rcv = { 12, 36 },
    active = "riptide", leader = "coastrunner",
    asset = "murloc_coastrunner", icon = I .. "INV_Misc_Head_Murloc_01",
    flavor = "Fastest fins on the Westfall coast, and the loudest." },
  murloc_tidecaller = { name = "Murloc Tidecaller", family = "murloc", attr = "frost", sub = "nature", rarity = 3,
    hp = { 210, 640 }, atk = { 80, 245 }, rcv = { 20, 60 },
    active = "tidal_wave", leader = "mrglglgl_tide",
    asset = "murloc_tidecaller", icon = I .. "INV_Misc_Head_Murloc_01",
    flavor = "When the Tidecaller sings, the sea answers. So do the neighbours, angrily." },

  ---------------------------------------------------------------- Kobold Candle Crew
  kobold_geomancer = { name = "Kobold Geomancer", family = "kobold", attr = "fire", rarity = 2,
    hp = { 156, 468 }, atk = { 72, 215 }, rcv = { 14, 42 },
    active = "fire_ward", leader = "you_no_take_candle",
    evolvesTo = "kobold_candlekeeper", evolveItem = "hogger_paw", evolveGold = 500,
    asset = "kobold_geomancer", icon = I .. "INV_Misc_Head_Kobold_01", -- verify
    flavor = "Speaks to the earth. The earth mostly says 'dig here'." },
  kobold_tunneler = { name = "Kobold Tunneler", family = "kobold", attr = "nature", rarity = 2,
    hp = { 210, 630 }, atk = { 49, 148 }, rcv = { 14, 42 },
    active = "dig_in", leader = "hold_the_tunnel",
    asset = "kobold_tunneler", icon = I .. "INV_Misc_Head_Kobold_01", -- verify
    flavor = "Has dug through Elwynn twice. Still has not found the surface on purpose." },
  kobold_vermin = { name = "Kobold Vermin", family = "kobold", attr = "fire", rarity = 1,
    hp = { 138, 360 }, atk = { 69, 190 }, rcv = { 10, 26 },
    active = "candle_flare", leader = "candle_light",
    asset = "kobold_vermin", icon = I .. "INV_Misc_Head_Kobold_01", -- verify
    flavor = "Small, smelly and absolutely certain the candle is his." },
  kobold_laborer = { name = "Kobold Laborer", family = "kobold", attr = "holy", sub = "fire", rarity = 2,
    hp = { 180, 540 }, atk = { 49, 148 }, rcv = { 24, 72 },
    active = "haul", leader = "heavy_lifting",
    asset = "kobold_laborer", icon = I .. "INV_Misc_Head_Kobold_01", -- verify
    flavor = "Carries twice his weight in ore and three times his weight in grudges." },
  kobold_candlekeeper = { name = "Kobold Candlekeeper", family = "kobold", attr = "fire", sub = "holy", rarity = 3,
    hp = { 185, 560 }, atk = { 90, 270 }, rcv = { 18, 54 },
    active = "candle_hoard", leader = "candle_is_mine",
    asset = "kobold_candlekeeper", icon = I .. "INV_Misc_Head_Kobold_01", -- verify
    flavor = "Keeper of the Great Candle, wearer of the Great Wax Beard." },

  ---------------------------------------------------------------- Peon Work Crew
  orc_peon = { name = "Orc Peon", family = "peon", attr = "nature", rarity = 2,
    hp = { 170, 512 }, atk = { 58, 174 }, rcv = { 16, 48 },
    active = "work_work", leader = "zug_zug",
    evolvesTo = "peon_foreman", evolveItem = "vancleef_bandana", evolveGold = 800,
    asset = "orc_peon", icon = I .. "INV_Misc_Head_Orc_01",
    flavor = "Ready to work. Not happy about it. Ready, though." },
  human_peasant = { name = "Human Peasant", family = "peon", attr = "holy", rarity = 2,
    hp = { 154, 462 }, atk = { 48, 144 }, rcv = { 24, 72 },
    active = "more_work", leader = "for_the_alliance",
    asset = "human_peasant", icon = I .. "INV_Misc_Head_Human_01",
    flavor = "More work? Yes, milord. Right away, milord. Sigh." },
  gnome_tinker = { name = "Gnome Tinker", family = "peon", attr = "fire", sub = "frost", rarity = 2,
    hp = { 132, 396 }, atk = { 56, 168 }, rcv = { 14, 42 },
    active = "overclock", leader = "tinker_time",
    asset = "gnome_tinker", icon = I .. "INV_Misc_Head_Gnome_01",
    flavor = "Everything is better with a few more gears. Especially explosions." },
  forsaken_gravedigger = { name = "Forsaken Gravedigger", family = "peon", attr = "shadow", rarity = 2,
    hp = { 160, 479 }, atk = { 56, 168 }, rcv = { 12, 36 },
    active = "exhume", leader = "dig_deep",
    asset = "forsaken_gravedigger", icon = I .. "INV_Misc_Head_Undead_01",
    flavor = "Digs graves for a living. Well, for an unliving." },
  peon_foreman = { name = "Peon Foreman", family = "peon", attr = "nature", sub = "holy", rarity = 3,
    hp = { 220, 660 }, atk = { 80, 240 }, rcv = { 22, 66 },
    active = "ready_to_work", leader = "work_complete",
    asset = "peon_foreman", icon = I .. "INV_Misc_Head_Orc_01",
    flavor = "Promoted for outstanding zug. Now yells 'Work work!' at other people." },

  ---------------------------------------------------------------- Recruitable
  kobold_miner = { name = "Kobold Miner", family = "kobold", attr = "fire", rarity = 1,
    hp = { 130, 340 }, atk = { 56, 150 }, rcv = { 12, 32 },
    active = "rich_vein", leader = "candle_light",
    asset = "kobold_miner", icon = I .. "INV_Pick_02",
    flavor = "Found a vein of copper in the Fargodeep Mine. Will not share." },
  timber_wolf = { name = "Timber Wolf", family = "beast", attr = "nature", rarity = 1,
    hp = { 120, 320 }, atk = { 66, 176 }, rcv = { 8, 22 },
    active = "howl", leader = "pack_hunter",
    asset = "timber_wolf", icon = I .. "Ability_Hunter_Pet_Wolf",
    flavor = "The Elwynn woods are lovely, dark and full of these." },
  young_forest_bear = { name = "Young Forest Bear", family = "beast", attr = "nature", rarity = 1,
    hp = { 190, 500 }, atk = { 48, 128 }, rcv = { 10, 26 },
    active = "thick_hide", leader = "thick_fur",
    asset = "young_forest_bear", icon = I .. "Ability_Hunter_Pet_Bear",
    flavor = "Not fully grown. Still fully capable of eating your lunch." },
  riverpaw_mystic = { name = "Riverpaw Mystic", family = "gnoll", attr = "nature", sub = "holy", rarity = 2,
    hp = { 140, 420 }, atk = { 46, 138 }, rcv = { 26, 78 },
    active = "healing_wave", leader = "riverpaw_totem",
    asset = "riverpaw_mystic", icon = I .. "INV_Misc_Head_Gnoll_01",
    flavor = "Mutters to the river spirits. They mutter back about Hogger." },
  riverpaw_brute = { name = "Riverpaw Brute", family = "gnoll", attr = "nature", rarity = 1,
    hp = { 175, 460 }, atk = { 66, 176 }, rcv = { 8, 22 },
    active = "gnoll_smash", leader = "riverpaw_rage",
    asset = "riverpaw_brute", icon = I .. "INV_Misc_Head_Gnoll_01",
    flavor = "Thinks with his club. The club is not very bright either." },
  hogger = { name = "Hogger", family = "gnoll", attr = "nature", rarity = 3,
    hp = { 230, 700 }, atk = { 82, 250 }, rcv = { 12, 36 },
    active = "savage_rend", leader = "big_bad_hogger",
    asset = "hogger", icon = I .. "INV_Misc_Head_Gnoll_01",
    flavor = "The terror of Elwynn. Bounty: ten silver. Ego: priceless." },
  harvest_golem = { name = "Harvest Golem", family = "elemental", attr = "fire", sub = "nature", rarity = 2,
    hp = { 190, 570 }, atk = { 50, 150 }, rcv = { 12, 36 },
    active = "thresh", leader = "harvest_time",
    asset = "harvest_golem", icon = I .. "INV_Misc_Gear_01",
    flavor = "Built to harvest wheat. Reprogrammed by the Defias to harvest farmers." },
  defias_bandit = { name = "Defias Bandit", family = "defias", attr = "shadow", rarity = 2,
    hp = { 130, 390 }, atk = { 60, 180 }, rcv = { 12, 36 },
    active = "sap", leader = "brotherhood",
    asset = "defias_bandit", icon = I .. "INV_Misc_Bandana_01", -- verify
    flavor = "The red bandana means business. The business is your coin purse." },
  defias_pillager = { name = "Defias Pillager", family = "defias", attr = "fire", sub = "shadow", rarity = 2,
    hp = { 125, 375 }, atk = { 62, 186 }, rcv = { 14, 42 },
    active = "fireball", leader = "torch_the_fields",
    asset = "defias_pillager", icon = I .. "Spell_Fire_FlameBolt",
    flavor = "Burned down three farms this week. Proud of the third one." },
  fire_elemental = { name = "Fire Elemental", family = "elemental", attr = "fire", rarity = 2,
    hp = { 135, 405 }, atk = { 64, 192 }, rcv = { 10, 30 },
    active = "living_flame", leader = "elemental_fury",
    asset = "fire_elemental", icon = I .. "Spell_Fire_SealOfFire",
    flavor = "Bound by a Defias evoker. Unbound by your kind words. And a bucket." },
  water_elemental = { name = "Water Elemental", family = "elemental", attr = "frost", rarity = 2,
    hp = { 155, 465 }, atk = { 56, 168 }, rcv = { 16, 48 },
    active = "tidal_surge", leader = "elemental_fury",
    asset = "water_elemental", icon = I .. "Spell_Frost_SummonWaterElemental", -- verify
    flavor = "Washed up on the Westfall coast. Keeps asking for directions to the sea." },
  earth_elemental = { name = "Earth Elemental", family = "elemental", attr = "nature", rarity = 2,
    hp = { 200, 600 }, atk = { 50, 150 }, rcv = { 10, 30 },
    active = "stoneskin", leader = "elemental_fury",
    asset = "earth_elemental", icon = I .. "Spell_Nature_EarthElemental_Totem", -- verify
    flavor = "Once a dust devil. Settled down. Literally." },
  black_whelp = { name = "Black Whelp", family = "dragonkin", attr = "fire", sub = "shadow", rarity = 2,
    hp = { 125, 375 }, atk = { 62, 186 }, rcv = { 12, 36 },
    active = "flame_breath", leader = "dragons_hunger",
    asset = "black_whelp", icon = I .. "INV_Misc_Head_Dragon_Black",
    flavor = "Smuggled out of a crate marked 'NOT WHELPS'. Sneezes fire." },
  skeleton = { name = "Mine Skeleton", family = "undead", attr = "shadow", rarity = 1,
    hp = { 120, 320 }, atk = { 60, 160 }, rcv = { 8, 22 },
    active = "grave_chill", leader = "restless_dead",
    asset = "skeleton", icon = I .. "INV_Misc_Bone_HumanSkull_01",
    flavor = "A miner who never clocked out. The Defias still owe him wages." },
  rhahkzor = { name = "Rhahk'Zor", family = "defias", attr = "nature", rarity = 3,
    hp = { 280, 840 }, atk = { 70, 210 }, rcv = { 10, 30 },
    active = "rhahkzor_slam", leader = "slow_and_steady",
    asset = "rhahkzor", icon = I .. "INV_Misc_Head_Ogre_01", -- verify
    flavor = "VanCleef pay big for you heads! Rhahk'Zor pay nothing. Rhahk'Zor smash." },
  edwin_vancleef = { name = "Edwin VanCleef", family = "defias", attr = "shadow", rarity = 3,
    hp = { 200, 600 }, atk = { 90, 270 }, rcv = { 14, 42 },
    active = "cutthroat", leader = "brotherhood_rises",
    asset = "edwin_vancleef", icon = I .. "INV_Misc_Bandana_03", -- verify
    flavor = "Stonemason, guild master, rebel. Still sends Stormwind the bill." },
}

-- The three starter squads, leader first.
ns.Starters = {
  order = { "murloc", "kobold", "peon" },
  murloc = { name = "Murloc Tide", leader = "murloc_tidehunter",
    members = { "murloc_tidehunter", "murloc_forager", "murloc_oracle", "murloc_coastrunner" },
    blurb = "Family stacking. Murlocs hit twice as hard together." },
  kobold = { name = "Kobold Candle Crew", leader = "kobold_geomancer",
    members = { "kobold_geomancer", "kobold_tunneler", "kobold_vermin", "kobold_laborer" },
    blurb = "Long paths, big Fire matches and extra time to make them." },
  peon = { name = "Peon Work Crew", leader = "orc_peon",
    members = { "orc_peon", "human_peasant", "gnome_tinker", "forsaken_gravedigger" },
    blurb = "Rainbow matches. Match three colours to put the crew to work." },
}

-- Derived fields: key, maxLevel (from rarity unless set) and evolvedFrom.
for key, c in pairs(ns.Creatures) do
  c.key = key
  c.maxLevel = c.maxLevel or ns.RarityCap[c.rarity] or 20
end
for key, c in pairs(ns.Creatures) do
  if c.evolvesTo and ns.Creatures[c.evolvesTo] then ns.Creatures[c.evolvesTo].evolvedFrom = key end
end
