local ADDON, ns = ...
-- Enemies. Pure data. `pattern` is a cyclic list of ns.EnemyActions keys; `cd` is the default
-- countdown (an action's own `cd` overrides it); `firstCd` (optional) is the countdown on spawn.
-- `thresholds` = { {below = 0.5, enrage = true} | {below = 0.5, action = key} }: each fires once
-- when HP drops below the fraction. `preemptive` = an action key performed on spawn.
-- `recruit` = creature key this enemy can drop; `dropRate` = chance (bosses: 100% on the first
-- clear of the dungeon, BOSS_REPEAT_DROP afterwards).

local I = "Interface\\Icons\\"

ns.BOSS_REPEAT_DROP = 0.25

ns.Enemies = {
  ---------------------------------------------------------------- Elwynn Forest
  kobold_vermin = { name = "Kobold Vermin", attr = "fire", hp = 170, atk = 34, def = 0, cd = 2,
    pattern = { "candle_burn", "pickaxe" }, recruit = "kobold_vermin", dropRate = 0.15,
    asset = "kobold_vermin", icon = I .. "INV_Misc_Head_Kobold_01", -- verify
    flavor = "You no take candle! ...Fine, you take candle." },
  kobold_worker = { name = "Kobold Worker", attr = "fire", hp = 210, atk = 38, def = 5, cd = 2,
    pattern = { "pickaxe", "pickaxe", "hide_up" }, recruit = "kobold_miner", dropRate = 0.15,
    asset = "kobold_miner", icon = I .. "INV_Pick_02",
    flavor = "Mining the Fargodeep vein one swing at a time." },
  timber_wolf = { name = "Timber Wolf", attr = "nature", hp = 190, atk = 42, def = 0, cd = 2,
    pattern = { "bite", "bite", "sniff" }, recruit = "timber_wolf", dropRate = 0.15,
    asset = "timber_wolf", icon = I .. "Ability_Hunter_Pet_Wolf",
    flavor = "Hungry, grey and suspiciously interested in your boots." },
  stonetusk_boar = { name = "Stonetusk Boar", attr = "nature", hp = 260, atk = 40, def = 10, cd = 3,
    pattern = { "gore" },
    asset = "stonetusk_boar", icon = I .. "Ability_Hunter_Pet_Boar",
    flavor = "The finest bacon in Elwynn, if you survive the tusks." },
  young_forest_bear = { name = "Young Forest Bear", attr = "nature", hp = 300, atk = 44, def = 5, cd = 3,
    pattern = { "maul", "claw" }, recruit = "young_forest_bear", dropRate = 0.12,
    asset = "young_forest_bear", icon = I .. "Ability_Hunter_Pet_Bear",
    flavor = "Followed the smell of honey into the wrong dungeon." },
  murloc_streamrunner = { name = "Murloc Streamrunner", attr = "frost", hp = 180, atk = 36, def = 0, cd = 2,
    pattern = { "bite", "poison_bite" }, recruit = "murloc_forager", dropRate = 0.15,
    asset = "murloc_forager", icon = I .. "INV_Misc_Head_Murloc_01",
    flavor = "Mrrgl! (It wants your fish. It thinks everything is fish.)" },
  riverpaw_runt = { name = "Riverpaw Runt", attr = "nature", hp = 220, atk = 36, def = 0, cd = 2,
    pattern = { "slash" }, recruit = "riverpaw_brute", dropRate = 0.12,
    asset = "riverpaw_runt", icon = I .. "INV_Misc_Head_Gnoll_01",
    flavor = "Hogger's errand boy. Errand: bite you." },
  hogger = { name = "Hogger", attr = "shadow", hp = 3800, atk = 82, def = 10, cd = 2, boss = true,
    pattern = { "hogger_swipe", "savage_maul", "hogger_swipe", "hogger_howl" },
    thresholds = { { below = 0.5, enrage = true } },
    recruit = "hogger",
    asset = "hogger", icon = I .. "INV_Misc_Head_Gnoll_01",
    flavor = "Hogger is coming! Hogger is HERE. Hogger is hungry." },

  ---------------------------------------------------------------- Westfall
  harvest_golem = { name = "Harvest Golem", attr = "fire", hp = 560, atk = 154, def = 20, cd = 2,
    pattern = { "scythe", "scythe", "hide_up" }, recruit = "harvest_golem", dropRate = 0.12,
    asset = "harvest_golem", icon = I .. "INV_Misc_Gear_01",
    flavor = "Its programming says 'harvest'. It does not say what." },
  riverpaw_brute = { name = "Riverpaw Brute", attr = "nature", hp = 520, atk = 167, def = 10, cd = 2,
    pattern = { "slash", "smash" }, recruit = "riverpaw_brute", dropRate = 0.15,
    asset = "riverpaw_brute", icon = I .. "INV_Misc_Head_Gnoll_01",
    flavor = "Big club, small thoughts." },
  riverpaw_mystic = { name = "Riverpaw Mystic", attr = "holy", hp = 420, atk = 123, def = 0, cd = 2,
    pattern = { "slash", "mystic_mend" }, recruit = "riverpaw_mystic", dropRate = 0.12,
    asset = "riverpaw_mystic", icon = I .. "INV_Misc_Head_Gnoll_01",
    flavor = "Heals his friends. Has few friends. Heals himself a lot." },
  defias_trapper = { name = "Defias Trapper", attr = "shadow", hp = 460, atk = 141, def = 5, cd = 2,
    pattern = { "net", "stab", "stab" }, recruit = "defias_bandit", dropRate = 0.15,
    asset = "defias_trapper", icon = I .. "INV_Misc_Bandana_01", -- verify
    flavor = "Sets snares in the fields. Forgets where. Steps in them." },
  murloc_coastrunner = { name = "Murloc Coastrunner", attr = "nature", hp = 400, atk = 110, def = 0, cd = 1,
    pattern = { "bite" }, recruit = "murloc_coastrunner", dropRate = 0.15,
    asset = "murloc_coastrunner", icon = I .. "INV_Misc_Head_Murloc_01",
    flavor = "Mrglglgl! Fast and furious, mostly furious." },
  dust_devil = { name = "Dust Devil", attr = "nature", hp = 480, atk = 136, def = 15, cd = 2,
    pattern = { "dust_slam", "rally" }, recruit = "earth_elemental", dropRate = 0.12,
    asset = "dust_devil", icon = I .. "Spell_Nature_Cyclone",
    flavor = "A small tornado with a big attitude." },
  coastal_elemental = { name = "Brine Elemental", attr = "frost", hp = 500, atk = 132, def = 10, cd = 2,
    pattern = { "wave_crash", "wave_crash", "hide_up" }, recruit = "water_elemental", dropRate = 0.12,
    asset = "water_elemental", icon = I .. "Spell_Frost_SummonWaterElemental", -- verify
    flavor = "Salty in every sense." },
  foe_reaper_4000 = { name = "Foe Reaper 4000", attr = "fire", hp = 5600, atk = 290, def = 30, cd = 1, boss = true,
    pattern = { "reaper_harvest", "overheat", "reaper_thresh", "reaper_harvest", "oil_slick" },
    asset = "foe_reaper_4000", icon = I .. "INV_Misc_Gear_01",
    flavor = "Model 4000. Now with 40% more reaping and 100% fewer safety features." },

  ---------------------------------------------------------------- The Deadmines
  defias_pillager = { name = "Defias Pillager", attr = "fire", hp = 900, atk = 220, def = 20, cd = 2,
    pattern = { "fireball", "slash" }, recruit = "defias_pillager", dropRate = 0.12,
    asset = "defias_pillager", icon = I .. "Spell_Fire_FlameBolt",
    flavor = "Brought his own torch. Brought a spare torch. Brought a torch for the torch." },
  defias_evoker = { name = "Defias Evoker", attr = "fire", hp = 820, atk = 211, def = 15, cd = 2,
    pattern = { "fireball", "hide_up" }, recruit = "fire_elemental", dropRate = 0.12,
    asset = "defias_evoker", icon = I .. "Spell_Fire_SealOfFire",
    flavor = "His bound fire spirit is looking for a better employer." },
  goblin_engineer = { name = "Goblin Engineer", attr = "fire", hp = 880, atk = 202, def = 25, cd = 2,
    pattern = { "wrench", "blight_dust" },
    asset = "goblin_engineer", icon = I .. "INV_Misc_Wrench_01",
    flavor = "Time is money, friend! Your time, his money." },
  defias_overseer = { name = "Defias Overseer", attr = "shadow", hp = 980, atk = 220, def = 20, cd = 2,
    pattern = { "slash", "rally" }, recruit = "defias_bandit", dropRate = 0.12,
    asset = "defias_overseer", icon = I .. "INV_Misc_Bandana_01", -- verify
    flavor = "Back to work, you lot! The ship won't build itself." },
  mine_skeleton = { name = "Mine Skeleton", attr = "shadow", hp = 760, atk = 198, def = 10, cd = 2,
    pattern = { "bone_rattle" }, recruit = "skeleton", dropRate = 0.15,
    asset = "skeleton", icon = I .. "INV_Misc_Bone_HumanSkull_01",
    flavor = "Still swinging a pick. Old habits die harder than miners." },
  black_whelp = { name = "Black Whelp", attr = "fire", hp = 700, atk = 207, def = 10, cd = 2,
    pattern = { "fireball", "bite" }, recruit = "black_whelp", dropRate = 0.12,
    asset = "black_whelp", icon = I .. "INV_Misc_Head_Dragon_Black",
    flavor = "Escaped from a smuggler's crate. Very small. Very on fire." },
  rhahkzor = { name = "Rhahk'Zor", attr = "nature", hp = 2800, atk = 280, def = 40, cd = 1, boss = true,
    pattern = { "slash", "rhahkzor_smash", "ogre_guard" },
    thresholds = { { below = 0.5, enrage = true } },
    recruit = "rhahkzor",
    asset = "rhahkzor", icon = I .. "INV_Misc_Head_Ogre_01", -- verify
    flavor = "VanCleef pay big for you heads!" },
  gilnid = { name = "Gilnid", attr = "fire", hp = 3000, atk = 260, def = 30, cd = 1, boss = true,
    pattern = { "molten_slag", "gilnid_hammer", "slag_burn", "gilnid_hammer" },
    preemptive = "molten_slag",
    asset = "gilnid", icon = I .. "INV_Hammer_20",
    flavor = "The Smelter. Melts metal, ore and the occasional adventurer." },
  edwin_vancleef = { name = "Edwin VanCleef", attr = "shadow", hp = 6000, atk = 400, def = 40, cd = 1, boss = true,
    pattern = { "vancleef_stab", "blade_flurry", "vancleef_bind", "vancleef_vanish" },
    preemptive = "vancleef_vanish",
    thresholds = { { below = 0.5, action = "vancleef_rally" } },
    recruit = "edwin_vancleef",
    asset = "edwin_vancleef", icon = I .. "INV_Misc_Bandana_03", -- verify
    flavor = "None may challenge the Brotherhood!" },
}

for key, e in pairs(ns.Enemies) do e.key = key end
