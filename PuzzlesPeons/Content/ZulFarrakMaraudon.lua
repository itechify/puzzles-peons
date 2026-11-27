local ADDON, ns = ...
-- #91: Zul'Farrak and Maraudon, the endgame's first two chain dungeons after Uldaman (the 4-star tier, cap 50).
-- Loaded after DownsUldaman for the four-star cap. The rules they use: Core/Run.lua (the stairs' waves, the Mallet's
-- summon, Zum'rah's and Noxxion's guardians) and Core/Allies.lua (Sergeant Bly's crew, Celebras the Redeemed and the
-- corrupted waters). DESIGN.md "Zul'Farrak and Maraudon" has the reasons.
local A = ns.AssetIds.icons
local I = "Interface\\Icons\\"
local function icon(path)
  return I .. path:match("[^\\]+$")
end

local actions = {
  -- Zul'Farrak
  zf_throw_axe = { action = "attack", name = "Throw Axe", mult = 1.2, icon = I .. "INV_ThrowingAxe_03" },
  zf_hex = { action = "bind", name = "Hex", turns = 1, icon = I .. "Spell_Shadow_Charm" },
  zf_healing_ward = { action = "heal", name = "Healing Ward", pct = 0.12, icon = I .. "Spell_Holy_LayOnHands" },
  zf_crystal_gaze = { action = "bind", name = "Crystal Gaze", turns = 1, icon = I .. "Spell_Nature_Sleep" },
  zf_earth_shock = { action = "attack", name = "Earth Shock", mult = 1.3, icon = I .. "Spell_Nature_EarthShock" },
  zf_fevered_plague = { action = "poison", name = "Fevered Plague", mult = 0.4, turns = 3, icon = I .. "Spell_Shadow_CreepingPlague" },
  zf_scarab_shell = { action = "shield", name = "Scarab Shell", reduce = 0.5, turns = 2, icon = I .. "INV_Scarab_Gold" },
  zf_shadow_volley = { action = "attack", name = "Shadow Bolt Volley", mult = 0.55, hits = 3, icon = I .. "Spell_Shadow_ShadowBolt" },
  zf_healing_wave = { action = "heal", name = "Healing Wave", pct = 0.12, icon = I .. "Spell_Nature_HealingWaveLesser" },
  zf_freeze_solid = { action = "lock", name = "Freeze Solid", n = 4, icon = I .. "Spell_Frost_Glacier" },
  zf_gahz_slam = { action = "attack", name = "Gahz'rilla Slam", mult = 1.5, icon = I .. "Ability_Hunter_Pet_Turtle" }, -- wave 10: TurtleCrush is not in the client
  zf_icicle = { action = "attack", name = "Icicle", mult = 0.6, hits = 3, icon = I .. "Spell_Frost_IceStorm" },
  zf_mind_blast = { action = "attack", name = "Mind Blast", mult = 1.4, icon = I .. "Spell_Shadow_UnholyFrenzy" },
  zf_shield_bash = { action = "bind", name = "Shield Bash", turns = 1, icon = I .. "Ability_Warrior_ShieldBash" },
  zf_execute = { action = "attack", name = "Execute", mult = 1.8, cd = 2, icon = I .. "INV_Sword_48" },
  zf_war_stomp = { action = "atkDown", name = "War Stomp", reduce = 0.25, turns = 2, icon = I .. "Ability_WarStomp" },
  zf_ukorz_cleave = { action = "attack", name = "Ukorz's Cleave", mult = 1.6, icon = I .. "Ability_Warrior_Cleave" },
  -- Maraudon
  mara_toxic_volley = { action = "attack", name = "Toxic Volley", mult = 0.6, hits = 3, icon = I .. "Spell_Nature_Acid_01" },
  mara_uppercut = { action = "attack", name = "Uppercut", mult = 1.4, icon = I .. "INV_Gauntlets_04" },
  mara_toxic_bolt = { action = "poison", name = "Toxic Bolt", mult = 0.3, turns = 3, icon = I .. "Spell_Nature_NullifyPoison_02" },
  mara_lash = { action = "attack", name = "Lash", mult = 1.1, icon = I .. "Spell_Nature_Thorns" },
  mara_thorn_volley = { action = "attack", name = "Thorn Volley", mult = 0.7, hits = 2, icon = I .. "Spell_Nature_StrangleVines" },
  mara_putrid_breath = { action = "poison", name = "Putrid Breath", mult = 0.3, turns = 3, icon = I .. "Spell_Shadow_PlagueCloud" },
  mara_drain_life = { action = "attack", name = "Drain Life", mult = 1.3, icon = I .. "Spell_Shadow_LifeDrain02" },
  mara_wrath = { action = "attack", name = "Wrath", mult = 1.3, icon = I .. "Spell_Nature_AbolishMagic" },
  mara_entangle = { action = "bind", name = "Entangling Roots", turns = 1, icon = I .. "Spell_Nature_StrangleVines" },
  mara_twisted_tranquility = { action = "heal", name = "Twisted Tranquility", pct = 0.1, icon = I .. "Spell_Nature_Tranquility" },
  mara_knock_away = { action = "attack", name = "Knock Away", mult = 1.2, icon = I .. "INV_Gauntlets_05" },
  mara_landslide = { action = "attack", name = "Landslide", mult = 2.2, cd = 2, icon = I .. "Spell_Nature_Earthquake" },
  mara_dragon_gun = { action = "attack", name = "Goblin Dragon Gun", mult = 0.6, hits = 3, icon = I .. "INV_Musket_04" },
  mara_puncture = { action = "attack", name = "Puncture", mult = 1.35, icon = I .. "Ability_Hunter_Pet_Crocolisk" },
  mara_boulder = { action = "attack", name = "Boulder", mult = 1.6, icon = I .. "INV_Stone_10" },
  mara_dust_field = { action = "atkDown", name = "Dust Field", reduce = 0.25, turns = 2, icon = I .. "Spell_Nature_Cyclone" },
  mara_repulsive_gaze = { action = "bind", name = "Repulsive Gaze", turns = 1, icon = I .. "Spell_Shadow_Possession" },
  mara_thrash = { action = "attack", name = "Thrash", mult = 0.6, hits = 3, icon = I .. "Ability_Warrior_Rampage" },
}
for key, def in pairs(actions) do ns.EnemyActions[key] = def end

local actives = {
  healing_ward = { name = "Healing Ward", cd = 6, icon = A.sandfuryWitchDoctor,
    effects = { { kind = "healPct", pct = 0.2 }, { kind = "spawn", type = "heal", n = 3 } } },
  freeze_solid = { name = "Freeze Solid", cd = 7, icon = A.gahzrilla,
    effects = { { kind = "delay", turns = 1 }, { kind = "spawn", type = "frost", n = 4 } } },
  hydra_storm = { name = "Hydra Storm", cd = 6, icon = A.malletOfZulFarrak,
    effects = { { kind = "delay", turns = 1 }, { kind = "spawn", type = "frost", n = 5 }, { kind = "spawn", type = "nature", n = 2 } } },
  moonfire = { name = "Moonfire", cd = 5, icon = A.celebrianDryad,
    effects = { { kind = "strike", atkMult = 3, attr = "holy" }, { kind = "spawn", type = "holy", n = 3 } } },
  cleansing_waters = { name = "Cleansing Waters", cd = 6, icon = A.celebras,
    effects = { { kind = "cleanse" }, { kind = "healPct", pct = 0.25 } } },
  -- Review 2: Celebras's form (below), Cleansing Waters a turn faster with a bigger heal.
  clear_waters = { name = "Clear Waters", cd = 5, icon = I .. "Spell_Nature_Tranquility",
    effects = { { kind = "cleanse" }, { kind = "healPct", pct = 0.3 } } },
  boulder = { name = "Boulder", cd = 6, icon = A.princessTheradras,
    effects = { { kind = "strike", atkMult = 5, attr = "nature" }, { kind = "spawn", type = "nature", n = 4 } } },
  earthen_wrath = { name = "Earthen Wrath", cd = 6, icon = A.gemshardHeart,
    effects = { { kind = "strike", atkMult = 7, attr = "nature" }, { kind = "spawn", type = "nature", n = 5 },
                { kind = "shield", reduce = 0.35, turns = 2 } } },
}
for key, def in pairs(actives) do
  def.key, def.icon = key, icon(def.icon)
  ns.Actives[key] = def
end

-- Family-scoped like the Downs' and Uldaman's, so every lead and helper pair stays under the x8 cap's check
-- (tests/balance_test.lua).
local leaders = {
  voodoo_rites = { name = "Voodoo Rites", effects = { { kind = "stat", attr = "nature", hp = 1.2, rcv = 1.25, atk = 1.35 } } },
  pool_terror = { name = "Pool Terror", effects = { { kind = "stat", family = "beast", hp = 1.25, atk = 1.6 } } },
  sacred_hydra = { name = "Sacred Hydra", effects = { { kind = "stat", family = "beast", hp = 1.3 },
    { kind = "combos", n = 5, family = "beast", base = 2, atk = 2.6 } } },
  grove_ward = { name = "Grove Ward", effects = { { kind = "stat", attr = "holy", hp = 1.2, atk = 1.5 } } },
  redeemed_grove = { name = "Redeemed Grove", effects = { { kind = "stat", attr = "nature", hp = 1.35, rcv = 1.4 } } },
  -- #105: Celebras's form is a trophy form now, so it leads like one (tests/balance_test.lua): Theradras's combo ATK for
  -- elementals (x2 at once, x2.6 at five combos) with his base's HP and RCV, all for elementals (family-scoped, as
  -- above). One scope keeps the line short enough for Home's two helper lines (textfit, wave 11).
  grove_reborn = { name = "Clean Falls", effects = { { kind = "stat", family = "elemental", hp = 1.35, rcv = 1.4 },
    { kind = "combos", n = 5, family = "elemental", base = 2, atk = 2.6 } } },
  earthen_kin = { name = "Earthen Kin", effects = { { kind = "stat", family = "elemental", hp = 1.25, atk = 1.6 } } },
  stone_queen = { name = "Stone Queen", effects = { { kind = "stat", family = "elemental", hp = 1.35 },
    { kind = "combos", n = 5, family = "elemental", base = 2, atk = 2.6 } } },
}
for key, def in pairs(leaders) do def.key = key; ns.Leaders[key] = def end

local creatures = {
  sandfury_witch_doctor = { name = "Sandfury Witch Doctor", short = "Witch Doctor", family = "humanoid", attr = "nature",
    sub = "shadow", rarity = 2, hp = { 170, 510 }, atk = { 56, 168 }, rcv = { 22, 66 },
    active = "healing_ward", leader = "voodoo_rites", awakenings = { "rcv_plus", "enhanced_nature" },
    icon = A.sandfuryWitchDoctor, flavor = "Plants a ward in the sand and dares you to step past it." },
  gahz_rilla = { name = "Gahz'rilla", family = "beast", attr = "frost", sub = "nature", rarity = 3,
    hp = { 236, 708 }, atk = { 86, 258 }, rcv = { 16, 48 },
    active = "freeze_solid", leader = "pool_terror", awakenings = { "hp_plus", "enhanced_frost", "killer_beast" },
    evolvesTo = "gahz_rilla_ascended", evolveItem = "mallet_of_zul_farrak", evolveLevel = 42, evolveGold = 3400,
    icon = A.gahzrilla, flavor = "Comes up from the pool when the mallet strikes the gong." },
  gahz_rilla_ascended = { name = "Gahz'rilla, Sacred Hydra", short = "Sacred Hydra", family = "beast",
    attr = "frost", sub = "nature", rarity = 4, hp = { 372, 1116 }, atk = { 136, 408 }, rcv = { 26, 78 },
    active = "hydra_storm", leader = "sacred_hydra",
    awakenings = { "hp_plus", "skill_boost", "enhanced_frost", "enhanced_nature" },
    evolvedFrom = "gahz_rilla", asset = "gahz_rilla", icon = A.malletOfZulFarrak,
    flavor = "Every head answers the mallet now, and every head is hungry." },
  celebrian_dryad = { name = "Celebrian Dryad", short = "Dryad", family = "beast", attr = "holy", sub = "nature",
    rarity = 2, hp = { 176, 528 }, atk = { 54, 162 }, rcv = { 20, 60 },
    active = "moonfire", leader = "grove_ward", awakenings = { "resist_poison", "enhanced_holy" },
    icon = A.celebrianDryad, flavor = "Throws her spear from the far bank of the poisoned stream." },
  celebras = { name = "Celebras the Redeemed", short = "Celebras", family = "elemental", attr = "nature", sub = "holy",
    rarity = 3, hp = { 230, 690 }, atk = { 70, 210 }, rcv = { 28, 84 },
    active = "cleansing_waters", leader = "redeemed_grove",
    awakenings = { "resist_poison", "skill_boost", "enhanced_heal" },
    -- #105: his 4-star form comes the way his Maraudon peers' do (Theradras, and Gahz'rilla in Zul'Farrak): level 45 and
    -- a trophy, the Scepter of Celebras from Maraudon's first clear (DESIGN.md "#105 and #106: the draw and the
    -- endgame's hours"). He is still drawable from the first draw: the progress-gated pool was reverted.
    evolvesTo = "celebras_ascended", evolveItem = "scepter_of_celebras", evolveLevel = 45, evolveGold = 4000,
    icon = A.celebras, flavor = "Free of the curse, he means to make the falls run clean again." },
  celebras_ascended = { name = "Celebras, Keeper of the Grove", short = "Grove Keeper", family = "elemental",
    attr = "nature", sub = "holy", rarity = 4, hp = { 368, 1104 }, atk = { 112, 336 }, rcv = { 44, 134 },
    active = "clear_waters", leader = "grove_reborn",
    awakenings = { "resist_poison", "skill_boost", "enhanced_heal", "enhanced_nature" },
    evolvedFrom = "celebras", asset = "celebras", icon = I .. "Spell_Nature_Tranquility",
    flavor = "The falls run clean now, and he walks them every morning to keep it that way." },
  princess_theradras = { name = "Princess Theradras", short = "Theradras", family = "elemental", attr = "nature",
    sub = "holy", rarity = 3, hp = { 266, 798 }, atk = { 78, 234 }, rcv = { 20, 60 },
    active = "boulder", leader = "earthen_kin", awakenings = { "hp_plus", "skill_boost", "enhanced_nature" },
    evolvesTo = "princess_theradras_ascended", evolveItem = "gemshard_heart", evolveLevel = 45, evolveGold = 4000,
    icon = A.princessTheradras, flavor = "The whole cavern shifts when she turns around." },
  princess_theradras_ascended = { name = "Theradras, Stone Queen", short = "Stone Queen", family = "elemental",
    attr = "nature", sub = "holy", rarity = 4, hp = { 420, 1260 }, atk = { 124, 372 }, rcv = { 32, 96 },
    active = "earthen_wrath", leader = "stone_queen",
    awakenings = { "hp_plus", "skill_boost", "enhanced_nature", "enhanced_holy" },
    evolvedFrom = "princess_theradras", asset = "princess_theradras", icon = A.gemshardHeart,
    flavor = "Her heart is one gem, and it still grows." },
}
for key, def in pairs(creatures) do
  def.key, def.maxLevel = key, ns.RarityCap[def.rarity]
  def.asset = def.asset or key
  def.icon = icon(def.icon)
  ns.Creatures[key] = def
end

ns.Items.mallet_of_zul_farrak = { key = "mallet_of_zul_farrak", name = "Mallet of Zul'Farrak", kind = "trophy",
  dungeon = "zul_farrak", icon = icon(A.malletOfZulFarrak), flavor = "Gahz'rilla still answers when it strikes." }
ns.Items.gemshard_heart = { key = "gemshard_heart", name = "Gemshard Heart", kind = "trophy",
  dungeon = "maraudon", icon = icon(A.gemshardHeart), flavor = "Theradras grew it in the dark under the falls." }
-- #105: Maraudon's second first-clear trophy (rewards.trophy2), Celebras's evolution item.
ns.Items.scepter_of_celebras = { key = "scepter_of_celebras", name = "Scepter of Celebras", kind = "trophy",
  dungeon = "maraudon", icon = I .. "INV_Staff_13", flavor = "Celebras made it to open the way to Theradras." }

-- The allies (Core/Allies.lua). Bly's crew takes turns, one name a move, in this order.
ns.AllyDefs = ns.AllyDefs or {}
ns.AllyDefs.bly_crew = { name = "Sergeant Bly's crew", short = "Bly's crew", icon = icon(A.sergeantBly), strike = 0.08,
  crew = {
    { name = "Sergeant Bly", short = "Bly", move = "Shield Bash" },
    { name = "Raven", short = "Raven", move = "Backstab" },
    { name = "Oro Eyegouge", short = "Oro", move = "Shadow Bolt" },
    { name = "Murta Grimgut", short = "Murta", move = "Smite" },
    { name = "Weegli Blastfuse", short = "Weegli", move = "Bomb" },
  } }
ns.AllyDefs.celebras = { name = "Celebras the Redeemed", short = "Celebras", icon = icon(A.celebras), heal = 0.05,
  cleanse = true }

local enemies = {
  -- Zul'Farrak
  sandfury_axe_thrower = { name = "Sandfury Axe Thrower", short = "Axe Thrower", family = "humanoid", attr = "fire",
    hp = 19350, atk = 2195, def = 25, cd = 2, pattern = { "zf_throw_axe", "slash" }, icon = A.sandfuryAxeThrower,
    flavor = "Keeps a stack of axes by the stair rail." },
  sandfury_blood_drinker = { name = "Sandfury Blood Drinker", short = "Blood Drinker", family = "humanoid", attr = "shadow",
    hp = 18900, atk = 2230, def = 20, cd = 2, pattern = { "blood_leech", "claw" }, icon = A.sandfuryBloodDrinker,
    flavor = "Its teeth are filed to points." },
  sandfury_shadowhunter = { name = "Sandfury Shadowhunter", short = "Shadowhunter", family = "humanoid", attr = "nature",
    hp = 18450, atk = 2260, def = 20, cd = 2, pattern = { "zf_hex", "double_slash" }, icon = A.sandfuryShadowhunter,
    flavor = "Hexes the first one through the gate." },
  sandfury_soul_eater = { name = "Sandfury Soul Eater", short = "Soul Eater", family = "humanoid", attr = "shadow",
    hp = 19800, atk = 2210, def = 25, cd = 2, pattern = { "consume_flesh", "chill_touch" }, icon = A.sandfurySoulEater,
    flavor = "Hums a song nobody else in the city will sing." },
  sandfury_witch_doctor = { name = "Sandfury Witch Doctor", short = "Witch Doctor", family = "humanoid", attr = "nature",
    hp = 17550, atk = 2115, def = 20, cd = 2, pattern = { "zf_healing_ward", "grave_bolt" },
    recruit = "sandfury_witch_doctor", dropRate = 0.15, icon = A.sandfuryWitchDoctor },
  sandfury_executioner = { name = "Sandfury Executioner", short = "Executioner", family = "humanoid", attr = "fire",
    hp = 21150, atk = 2315, def = 30, cd = 2, pattern = { "cleave", "zf_execute" }, icon = A.sandfuryExecutioner,
    flavor = "Waits at the top of the stairs with a very large axe." },
  sul_lithuz_sandcrawler = { name = "Sul'lithuz Sandcrawler", short = "Sandcrawler", family = "beast", attr = "holy",
    hp = 20250, atk = 2160, def = 30, cd = 2, pattern = { "zf_crystal_gaze", "chomp" }, icon = A.sulLithuzSandcrawler,
    flavor = "Its stare leaves a crust of glass on the sand." },
  zul_farrak_zombie = { name = "Zul'Farrak Zombie", short = "Zombie", family = "undead", attr = "shadow",
    hp = 19350, atk = 2135, def = 20, cd = 2, pattern = { "dead_claw" }, icon = A.zulFarrakZombie,
    flavor = "Climbs out of the grave still wearing its burial beads." },
  zul_farrak_dead_hero = { name = "Zul'Farrak Dead Hero", short = "Dead Hero", family = "undead", attr = "holy",
    hp = 22500, atk = 2315, def = 30, cd = 2, pattern = { "slash", "double_slash" }, icon = A.zulFarrakDeadHero,
    flavor = "Was buried with his sword, and has it back." },
  antu_sul = { name = "Antu'sul", family = "humanoid", attr = "nature", hp = 42300, atk = 2435,
    def = 35, cd = 2, boss = true, pattern = { "zf_earth_shock", "zf_healing_ward", "chain_bolt" }, icon = A.antuSul,
    flavor = "Raised the basilisks from eggs and talks to them still." },
  theka_the_martyr = { name = "Theka the Martyr", short = "Theka", family = "humanoid", attr = "holy",
    hp = 45000, atk = 2490, def = 35, cd = 2, boss = true, pattern = { "zf_fevered_plague", "smash" },
    thresholds = { { below = 0.35, action = "zf_scarab_shell" } }, icon = A.thekaTheMartyr,
    flavor = "Turns into a scarab when the fight goes against him." },
  witch_doctor_zum_rah = { name = "Witch Doctor Zum'rah", short = "Zum'rah", family = "humanoid", attr = "shadow",
    hp = 46800, atk = 2375, def = 35, cd = 2, boss = true, pattern = { "grave_bolt", "zf_shadow_volley" },
    icon = A.witchDoctorZumRah, flavor = "The graveyard is his, and so is everyone in it." },
  hydromancer_velratha = { name = "Hydromancer Velratha", short = "Velratha", family = "humanoid", attr = "nature",
    hp = 27000, atk = 2260, def = 30, cd = 2, boss = true, pattern = { "frost_bolt", "zf_healing_wave" },
    icon = A.hydromancerVelratha, flavor = "Tends the sacred pool and the thing that lives in it." },
  gahz_rilla = { name = "Gahz'rilla", family = "beast", attr = "frost", hp = 55800, atk = 2730,
    def = 40, cd = 2, boss = true, pattern = { "zf_freeze_solid", "zf_gahz_slam", "zf_icicle" },
    recruit = "gahz_rilla", icon = A.gahzrilla },
  nekrum_gutchewer = { name = "Nekrum Gutchewer", short = "Nekrum", family = "undead", attr = "nature",
    hp = 34200, atk = 2315, def = 30, cd = 2, boss = true, pattern = { "zf_fevered_plague", "slash" },
    icon = A.nekrumGutchewer, flavor = "Leads the last rush down the stairs himself." },
  shadowpriest_sezz_ziz = { name = "Shadowpriest Sezz'ziz", short = "Sezz'ziz", family = "humanoid", attr = "shadow",
    hp = 32400, atk = 2375, def = 30, cd = 2, boss = true, pattern = { "zf_mind_blast", "shadow_word_pain" },
    icon = A.shadowpriestSezzZiz, flavor = "Chants from the top step and never comes lower." },
  sergeant_bly = { name = "Sergeant Bly", short = "Bly", family = "humanoid", attr = "fire",
    hp = 43200, atk = 2555, def = 35, cd = 2, boss = true, pattern = { "zf_shield_bash", "cleave" },
    icon = A.sergeantBly, flavor = "Thanks you for the help, then asks for the treasure." },
  raven = { name = "Raven", family = "humanoid", attr = "shadow", hp = 23400, atk = 2375, def = 25, cd = 2,
    elite = true, pattern = { "backstab", "garrote" }, icon = A.raven,
    flavor = "Was never really on your side." },
  murta_grimgut = { name = "Murta Grimgut", short = "Murta", family = "dwarf", attr = "holy", hp = 21600, atk = 1960,
    def = 25, cd = 2, elite = true, pattern = { "holy_smite", "holy_light" }, icon = A.murtaGrimgut,
    flavor = "Heals whoever is paying her." },
  ruuzlu = { name = "Ruuzlu", family = "humanoid", attr = "shadow", hp = 37800, atk = 1820, def = 35, cd = 2,
    boss = true, pattern = { "cleave", "zf_execute" }, icon = A.ruuzlu,
    flavor = "The chief's executioner, and his favourite." },
  chief_ukorz_sandscalp = { name = "Chief Ukorz Sandscalp", short = "Ukorz", family = "humanoid", attr = "fire",
    hp = 105000, atk = 1950, def = 50, cd = 2, boss = true, pattern = { "zf_ukorz_cleave", "zf_war_stomp", "zf_ukorz_cleave" },
    icon = A.chiefUkorzSandscalp,
    flavor = "Rules Zul'Farrak from the top of its highest stair." },
  -- Maraudon
  poison_sprite = { name = "Poison Sprite", short = "Sprite", family = "elemental", attr = "shadow",
    hp = 19000, atk = 1770, def = 25, cd = 2, pattern = { "mara_toxic_bolt", "claw" }, icon = A.poisonSprite,
    flavor = "Floats over the foul water and spits it at you." },
  barbed_lasher = { name = "Barbed Lasher", short = "Lasher", family = "elemental", attr = "nature",
    hp = 20200, atk = 1810, def = 30, cd = 2, pattern = { "mara_lash", "grasping_vines" }, icon = A.barbedLasher,
    flavor = "Its barbs have the same green sheen as the water." },
  putridus_satyr = { name = "Putridus Satyr", short = "Satyr", family = "demon", attr = "shadow",
    hp = 19400, atk = 1850, def = 25, cd = 2, pattern = { "slash", "curse_of_weakness" }, icon = A.putridusSatyr,
    flavor = "Its hooves are stained purple from the grotto." },
  celebrian_dryad = { name = "Celebrian Dryad", short = "Dryad", family = "beast", attr = "holy",
    hp = 18200, atk = 1770, def = 25, cd = 2, pattern = { "faerie_blast", "stab" },
    recruit = "celebrian_dryad", dropRate = 0.15, icon = A.celebrianDryad },
  theradrim_shardling = { name = "Theradrim Shardling", short = "Shardling", family = "elemental", attr = "holy",
    hp = 20600, atk = 1810, def = 40, cd = 2, pattern = { "smash", "dust_slam" }, icon = A.theradrimShardling,
    flavor = "Broke off one of the princess's guardians and kept walking." },
  noxxion = { name = "Noxxion", family = "elemental", attr = "nature", hp = 45950, atk = 1985,
    def = 40, cd = 2, boss = true, pattern = { "mara_toxic_volley", "mara_uppercut" }, icon = A.noxxion,
    flavor = "The worst of the poison collected in one place and stood up." },
  noxxious_scion = { name = "Noxxious Scion", short = "Scion", family = "elemental", attr = "shadow",
    hp = 17450, atk = 1725, def = 25, cd = 2, pattern = { "mara_toxic_bolt", "claw" }, icon = A.noxxiousScion,
    flavor = "Splits off Noxxion when he is hurt." },
  razorlash = { name = "Razorlash", family = "elemental", attr = "fire", hp = 44350, atk = 2040,
    def = 40, cd = 2, boss = true, pattern = { "mara_thorn_volley", "mara_lash", "grasping_vines" }, icon = A.razorlash,
    flavor = "Grew around the bones of the last party that came through." },
  lord_vyletongue = { name = "Lord Vyletongue", short = "Vyletongue", family = "demon", attr = "shadow",
    hp = 47500, atk = 1925, def = 40, cd = 2, boss = true, pattern = { "backstab", "mara_putrid_breath", "mara_drain_life" },
    icon = A.lordVyletongue, flavor = "The satyrs' lord, who poisoned the grotto for fun." },
  celebras_the_cursed = { name = "Celebras the Cursed", short = "Celebras", family = "elemental", attr = "nature",
    hp = 57000, atk = 1975, def = 40, cd = 2, boss = true, redeems = "celebras",
    pattern = { "mara_wrath", "mara_entangle", "mara_wrath", "mara_twisted_tranquility" },
    recruit = "celebras", icon = A.celebras, flavor = "Theradras's corruption has a hold on Zaetar's son." },
  landslide = { name = "Landslide", family = "elemental", attr = "holy", hp = 55450, atk = 2165,
    def = 50, cd = 2, boss = true, pattern = { "mara_knock_away", "mara_landslide" }, icon = A.landslide,
    flavor = "Brings the ceiling down with every step." },
  tinkerer_gizlock = { name = "Tinkerer Gizlock", short = "Gizlock", family = "goblin", attr = "fire",
    hp = 41200, atk = 1870, def = 35, cd = 2, boss = true, pattern = { "bomb_toss", "mara_dragon_gun" },
    icon = A.tinkererGizlock, flavor = "Came to mine the crystals and stayed to blow them up." },
  rotgrip = { name = "Rotgrip", family = "beast", attr = "frost", hp = 47500, atk = 2080, def = 40, cd = 2,
    boss = true, pattern = { "mara_puncture", "chomp" }, icon = A.rotgrip,
    flavor = "Lurks in the falls, too fat now to leave them." },
  princess_theradras = { name = "Princess Theradras", short = "Theradras", family = "elemental", attr = "nature",
    hp = 92650, atk = 1755, def = 55, cd = 2, boss = true,
    pattern = { "mara_boulder", "mara_dust_field", "mara_thrash", "mara_repulsive_gaze" },
    recruit = "princess_theradras", icon = A.princessTheradras },
}
for key, def in pairs(enemies) do
  def.asset, def.icon = key, icon(def.icon)
  if def.recruit then def.flavor = def.flavor or creatures[def.recruit].flavor end
  ns.Enemies[key] = def
end
-- Celebras wears his cursed display while he fights; the recruit and the redeemed ally wear the redeemed one.
ns.Enemies.celebras_the_cursed.asset = "celebras_the_cursed"

-- The stairs (Core/Run.lua `waves`): Sandfury trolls come down two at a time while Bly's crew holds the top. A wave
-- arrives every `every` turns, or at once when the floor is empty, and takes a fallen troll's place on the stage.
local function stairs(scale, bossScale)
  local spec = { ally = "bly_crew", every = 2, scale = scale, bossScale = bossScale,
    banner = { title = "Hold the stairs!", text = "Sergeant Bly's crew fights beside you" }, waves = {
    { "sandfury_axe_thrower", "sandfury_blood_drinker" },
    { "sandfury_witch_doctor", "sandfury_shadowhunter" },
    { "nekrum_gutchewer", "shadowpriest_sezz_ziz" },
  } }
  -- Everything that lists a floor's enemies (the Book, the drops a card shows, the balance sim) reads boss and adds, so
  -- the stairs name Nekrum as their boss and every other wave enemy as an add. Run.floorEnemies spawns from `waves`.
  spec.boss, spec.adds = "nekrum_gutchewer", {}
  for _, wave in ipairs(spec.waves) do
    for _, key in ipairs(wave) do
      if key ~= spec.boss then spec.adds[#spec.adds + 1] = key end
    end
  end
  return spec
end

-- The Mallet (Core/Run.lua `summon`): Gahz'rilla rises from the pool when Velratha has fallen.
local function pool(scale, bossScale)
  return { boss = "gahz_rilla", adds = { "hydromancer_velratha" }, summon = "mallet", scale = scale, bossScale = bossScale }
end

ns.Dungeons.zul_farrak = {
  key = "zul_farrak", name = "Zul'Farrak", zone = "Tanaris", order = 17, -- #91: after Uldaman (16)
  recommended = 42, hard = true,
  blurb = "The Sandfury trolls hold their desert city. Chief Ukorz waits at the top of the stairs.",
  advice = "On the stairs the trolls come in waves. Bly's crew wears them down, but you have to finish them.",
  stages = {
    { key = "basilisk_pit", name = "The Basilisk Pit", recommended = 40,
      blurb = "Antu'sul keeps his basilisks in a pit by the city gate.",
      floors = {
        { pool = { "sandfury_axe_thrower", "sul_lithuz_sandcrawler" }, count = { 2, 2 }, scale = 0.72 },
        { pool = { "sandfury_blood_drinker", "sul_lithuz_sandcrawler" }, count = { 2, 2 }, scale = 0.78 },
        { boss = "antu_sul", adds = { "sul_lithuz_sandcrawler" }, scale = 0.7, bossScale = 0.8 },
      },
      rewards = { floorXp = 170, bossXp = 880, firstClearXp = 10, -- #107 (b): bossXp 255, first clear 430
        floorGold = 72, bossGold = 210, firstClearGold = 520 },
    },
    { key = "troll_graveyard", name = "The Troll Graveyard", recommended = 41,
      blurb = "Theka guards the graves, and Zum'rah wakes the ones inside.",
      floors = {
        { pool = { "sandfury_shadowhunter", "sandfury_blood_drinker" }, count = { 2, 2 }, scale = 0.8 },
        { boss = "theka_the_martyr", bossScale = 0.78 },
        { boss = "witch_doctor_zum_rah", bossScale = 0.82,
          guardians = { { key = "zul_farrak_zombie", below = 0.6 } } },
      },
      rewards = { floorXp = 175, bossXp = 890, firstClearXp = 10, -- #107 (b): bossXp 265, first clear 450
        floorGold = 74, bossGold = 220, firstClearGold = 540 },
    },
    { key = "sacred_pool", name = "The Sacred Pool", recommended = 41,
      blurb = "Velratha keeps the gong by the pool. Strike it and something answers.",
      floors = {
        { pool = { "sandfury_witch_doctor", "sandfury_axe_thrower" }, count = { 2, 2 }, scale = 0.82 },
        { pool = { "sandfury_soul_eater", "sandfury_shadowhunter" }, count = { 2, 2 }, scale = 0.86 },
        pool(0.8, 0.82),
      },
      rewards = { floorXp = 180, bossXp = 900, firstClearXp = 10, -- #107 (b): bossXp 275, first clear 470
        floorGold = 76, bossGold = 230, firstClearGold = 560 },
    },
    { main = true },
  },
  floors = {
    { boss = "antu_sul", adds = { "sul_lithuz_sandcrawler" }, scale = 0.8 },
    { boss = "theka_the_martyr" },
    { boss = "witch_doctor_zum_rah", guardians = {
      { key = "zul_farrak_zombie", below = 0.7, heroicBelow = 0.85 },
      { key = "zul_farrak_dead_hero", below = 0.35, heroicBelow = 0.6 },
    } },
    pool(1, 1),
    stairs(0.55, 0.75),
    { boss = "sergeant_bly", adds = { "raven", "murta_grimgut" }, scale = 0.85,
      -- The double-cross: Weegli has gone to blow the door, and the rest of the crew want the treasure.
      banner = { title = "Bly turns on you!", text = "His crew wants the chief's treasure" } },
    { boss = "chief_ukorz_sandscalp", adds = { "ruuzlu" }, scale = 0.8 },
  },
  unlock = "maraudon", -- #91: Zul'Farrak opens Maraudon.
  rewards = { floorXp = 300, bossXp = 1145, firstClearXp = 3060, -- #107 (b): 560, 1200, 1700
    floorGold = 100, bossGold = 430, firstClearGold = 1600,
    trophy = "mallet_of_zul_farrak" },
  medals = {
    cleared = { gold = 450 }, swift = { turns = 24, gold = 600 }, -- the squads' mean p25 at L42 (16, 29, 25), plus one
    restricted = { rule = "noHealers", text = "No healers: no creature whose active heals (helper included)", gold = 600 },
  },
  art = { background = "zul_farrak", icon = icon(A.zulFarrak) },
  heroic = {
    modifier = { key = "scorched", hint = "zf_scorching_sands", name = "Scorching Sands", heal = 0.75,
      text = "A quarter fewer Heal orbs fall. Gahz'rilla opens with Freeze Solid." },
    hazards = { gahz_rilla = { "zf_freeze_solid" } },
    recommended = 43, hpMult = 1.06, atkMult = 1.06, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1300 },
  },
}

ns.Dungeons.maraudon = {
  key = "maraudon", name = "Maraudon", zone = "Desolace", order = 18, hard = true,
  -- 45, "about 46" in the issue: the teams reach Zul'Farrak at about level 41, and at 46 the slower squads met Maraudon
  -- after hour 28 (DESIGN.md "Zul'Farrak and Maraudon", balance and pacing).
  recommended = 45,
  blurb = "Theradras has poisoned the falls under Desolace. Zaetar's son Celebras is under her curse.",
  advice = "Poison seeps into the board after every move. Defeat Celebras to free him: he clears the water.",
  -- The corrupted waters (Core/Allies.lua): orbs that turn to Poison after every move until Celebras is redeemed.
  waters = { orbs = 1 },
  stages = {
    { key = "foulspore_cavern", name = "Foulspore Cavern", recommended = 43,
      blurb = "The orange crystals light Razorlash's thicket and Noxxion's pool.",
      floors = {
        { pool = { "poison_sprite", "barbed_lasher" }, count = { 2, 2 }, scale = 0.72 },
        { boss = "razorlash", adds = { "barbed_lasher" }, scale = 0.7, bossScale = 0.78 },
        { boss = "noxxion", bossScale = 0.82, guardians = { { key = "noxxious_scion", below = 0.5 } } },
      },
      rewards = { floorXp = 190, bossXp = 610, firstClearXp = 175, -- #107 (b): bossXp 285, first clear 500
        floorGold = 80, bossGold = 240, firstClearGold = 600 },
    },
    { key = "wicked_grotto", name = "The Wicked Grotto", recommended = 44,
      blurb = "Satyrs hold the purple caves. Celebras waits at the end, cursed.",
      floors = {
        { pool = { "putridus_satyr", "celebrian_dryad" }, count = { 2, 2 }, scale = 0.78 },
        { boss = "lord_vyletongue", adds = { "putridus_satyr" }, scale = 0.72, bossScale = 0.8 },
        { boss = "celebras_the_cursed", bossScale = 0.82 },
      },
      rewards = { floorXp = 195, bossXp = 620, firstClearXp = 195, -- #107 (b): bossXp 295, first clear 520
        floorGold = 82, bossGold = 250, firstClearGold = 620 },
    },
    { key = "earth_song_falls", name = "Earth Song Falls", recommended = 44,
      blurb = "Landslide guards the inner falls, and Gizlock digs for crystals.",
      floors = {
        { pool = { "theradrim_shardling", "celebrian_dryad" }, count = { 2, 2 }, scale = 0.8 },
        { boss = "landslide", adds = { "theradrim_shardling" }, scale = 0.72, bossScale = 0.8 },
        { boss = "tinkerer_gizlock", bossScale = 0.84 },
      },
      rewards = { floorXp = 200, bossXp = 630, firstClearXp = 215, -- #107 (b): bossXp 305, first clear 540
        floorGold = 84, bossGold = 260, firstClearGold = 640 },
    },
    { main = true },
  },
  floors = {
    { boss = "noxxion", guardians = { { key = "noxxious_scion", below = 0.5, heroicBelow = 0.75 } } },
    { boss = "razorlash", adds = { "celebrian_dryad" }, scale = 0.8 }, -- the Dryad recruit drops on the main stage too
    { boss = "lord_vyletongue", adds = { "putridus_satyr" }, scale = 0.75 },
    { boss = "celebras_the_cursed" },
    -- #95 (Murloc's Maraudon, 88): Landslide at x1.25 HP and ATK on the main stage; his Earth Song Falls keeps its numbers.
    -- The Murloc squad, with the least HP, dies to his big hits here; taking away every colour edge it has in Maraudon was
    -- worth 7 points at most (DESIGN.md "Endgame balance (#95)").
    { boss = "landslide", adds = { "theradrim_shardling" }, scale = 0.8, bossScale = 1.25 },
    { boss = "tinkerer_gizlock", adds = { "rotgrip" }, scale = 0.65 },
    { boss = "princess_theradras" },
  },
  unlock = "sunken_temple", -- wave 10 merge: Maraudon opens the Sunken Temple (#92, Content/TempleDepths.lua).
  rewards = { floorXp = 260, bossXp = 955, firstClearXp = 2875, -- #107 (b): 410, 880, 1900
    floorGold = 106, bossGold = 460, firstClearGold = 1750,
    trophy = "gemshard_heart", trophy2 = "scepter_of_celebras" }, -- #105: Celebras's evolution item
  medals = {
    cleared = { gold = 500 }, swift = { turns = 23, gold = 650 }, -- the same at L45 (13, 30, 23; #95: 13, 31, 22)
    restricted = { rule = "noShadow", text = "No Shadow creatures (main or sub attribute, helper included)", gold = 650 },
  },
  art = { background = "maraudon", icon = icon(A.maraudon) },
  heroic = {
    modifier = { key = "foulWaters", name = "Foul Waters",
      text = "The water stays poisoned even after Celebras is free. Theradras opens with Repulsive Gaze." },
    hazards = { princess_theradras = { "mara_repulsive_gaze" } },
    recommended = 46, hpMult = 1.05, atkMult = 1.05, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1400 },
  },
}
ns.Dungeons.maraudon.heroic.modifier.orbs, ns.Dungeons.maraudon.heroic.modifier.lasting = 1, true
