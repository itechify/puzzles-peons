local ADDON, ns = ...
-- Zones, part A (#70): Loch Modan, Silverpine Forest and Redridge Mountains. Pure data. A zone is an ns.Dungeons entry
-- with kind = "zone" (the contract is in Core/Zones.lua); this file adds the three zones, their enemies and actions, and
-- one 2-star recruit each. Loaded after Content/RagefireStockade.lua (it reuses that file's enemy actions).
--
-- Places: every enemy and boss is placed by its spawns in the Classic dump (_scratch/extract/classic.sql.gz, the
-- `creature` table, read against the game_tele names), except Grizlak, Moonrage Elder and Nightlash, which have no spawn
-- row (DESIGN.md "Lore liberties").
-- Displays: every enemy has its own row in tools/extract/dungeon_assets.json, the NPC's Classic ModelId1, verified by
-- tools/extract/build_assets.py. Seven reuse a display we already shipped (163, 729, 915, 1079, 1305, 5243, and 160 for
-- two troggs); none is a new mesh. The Dalaran mages and the Blackrock orcs are HD humanoids (a client check).
-- Colours: an enemy's colour follows its Classic spells where it has one (spell_template's school); fighters with only
-- physical spells take their kind's colour (troggs, gnolls, ogres and boars Nature, murlocs Frost, worgen Shadow), and
-- where that would leave a stage in one colour they are spread over the colours left.
-- Recruits (2 stars, the colour of the enemy they drop from, 15%): the Stonesplinter Seer (Loch Modan), the Dalaran
-- Apprentice (Silverpine) and the Blackrock Shadowcaster (Redridge). Bosses and elites recruit nothing. Their leader
-- skills are plain x1.5 attribute leads, so every lead and helper pair stays under the cap (tests/balance_test.lua).

local I = "Interface\\Icons\\"

------------------------------------------------------------------------ enemy actions

local actions = {
  -- Loch Modan
  rat_thrash = { action = "attack", name = "Thrash", mult = 0.6, hits = 2, icon = I .. "Ability_Warrior_Rampage" },
  bottle_of_poison = { action = "poison", name = "Bottle of Poison", mult = 0.35, turns = 3, icon = I .. "INV_Potion_19" },
  fire_blast = { action = "attack", name = "Fire Blast", mult = 1.3, icon = I .. "Spell_Fire_Fireball" },
  grizlak_renew = { action = "heal", name = "Renew", pct = 0.15, icon = I .. "Spell_Holy_Renew" },
  flamestrike = { action = "attack", name = "Flamestrike", mult = 1.4, icon = I .. "Spell_Fire_SelfDestruct" },
  magosh_shock = { action = "attack", name = "Shock", mult = 1.2, icon = I .. "Spell_Nature_EarthShock" },
  ogre_knockdown = { action = "bind", name = "Knockdown", turns = 1, icon = I .. "Ability_GolemThunderClap" },
  thunder_clap = { action = "attack", name = "Thunder Clap", mult = 1.2, icon = I .. "Spell_Nature_ThunderClap" },
  -- Chok'sul's telegraphed hit: a long countdown, then the whole team takes it.
  chok_crush = { action = "attack", name = "Crushing Blow", mult = 2.2, cd = 2, icon = I .. "INV_Mace_15" },

  -- Silverpine Forest
  curse_of_thule = { action = "poison", name = "Curse of Thule", mult = 0.35, turns = 3, icon = I .. "Spell_Shadow_AbominationExplosion" },
  foul_odor = { action = "poison", name = "Foul Odor", mult = 0.4, turns = 3, icon = I .. "Spell_Shadow_PlagueCloud" },
  frost_armor = { action = "shield", name = "Frost Armor", reduce = 0.4, turns = 2, icon = I .. "Spell_Frost_FrostArmor02" },
  blood_leech = { action = "attack", name = "Blood Leech", mult = 1.3, icon = I .. "Spell_Shadow_LifeDrain" },
  blood_howl = { action = "haste", name = "Blood Howl", seconds = 1, turns = 2, icon = I .. "Ability_Druid_ChallangingRoar" },
  shadow_word_pain = { action = "poison", name = "Shadow Word: Pain", mult = 0.4, turns = 3, icon = I .. "Spell_Shadow_ShadowWordPain" },
  spirit_steal = { action = "attack", name = "Spirit Steal", mult = 1.4, icon = I .. "Spell_Shadow_SoulLeech_3" },
  wail_of_nightlash = { action = "haste", name = "Wail of Nightlash", seconds = 1, turns = 2, icon = I .. "Spell_Shadow_DeathScream" },
  demon_skin = { action = "shield", name = "Demon Skin", reduce = 0.4, turns = 2, icon = I .. "Spell_Shadow_RagingScream" },
  arcane_explosion = { action = "attack", name = "Arcane Explosion", mult = 0.7, hits = 2, icon = I .. "Spell_Nature_Wispsplode" },
  chains_of_ice = { action = "bind", name = "Chains of Ice", turns = 1, icon = I .. "Spell_Frost_ChainsOfIce" },
  -- Below half HP Archmage Ataeric turns two of the team into sheep for a turn.
  polymorph = { action = "bind", name = "Polymorph", n = 2, turns = 1, icon = I .. "Spell_Nature_Polymorph" },

  -- Redridge Mountains
  rushing_charge = { action = "attack", name = "Rushing Charge", mult = 1.8, cd = 2, icon = I .. "Ability_Warrior_Charge" },
  trample = { action = "attack", name = "Trample", mult = 0.6, hits = 3, icon = I .. "Ability_Hunter_Pet_Boar" },
  consume_flesh = { action = "attack", name = "Consume Flesh", mult = 1.3, icon = I .. "Ability_Racial_Cannibalize" },
  devotion_aura = { action = "shield", name = "Devotion Aura", reduce = 0.3, turns = 2, icon = I .. "Spell_Holy_DevotionAura" },
  kazon_backhand = { action = "attack", name = "Backhand", mult = 2, cd = 2, icon = I .. "INV_Gauntlets_04" },
  battle_fury = { action = "attack", name = "Battle Fury", mult = 0.6, hits = 3, icon = I .. "Ability_Warrior_Rampage" },
  disarm = { action = "atkDown", name = "Disarm", reduce = 0.2, turns = 2, icon = I .. "Ability_Warrior_Disarm" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies

local enemies = {
  ---------------------------------------------------------------- Loch Modan
  -- Silver Stream Mine: the Tunnel Rat kobolds, and Grizlak.
  tunnel_rat_kobold = { name = "Tunnel Rat Kobold", short = "Tunnel Rat", family = "kobold", attr = "frost",
    hp = 760, atk = 172, def = 10, cd = 2,
    pattern = { "pickaxe", "rat_thrash" },
    asset = "tunnel_rat_kobold", icon = I .. "INV_Pick_05",
    flavor = "Wades the Silver Stream to get to the good ore. The cold keeps him awake." },
  tunnel_rat_forager = { name = "Tunnel Rat Forager", short = "Forager", family = "kobold", attr = "nature",
    hp = 700, atk = 160, def = 5, cd = 2,
    pattern = { "bottle_of_poison", "stab" },
    asset = "tunnel_rat_forager", icon = I .. "INV_Potion_12",
    flavor = "Brews something green from mine moss and throws the bottle at you." },
  tunnel_rat_geomancer = { name = "Tunnel Rat Geomancer", short = "Geomancer", family = "kobold", attr = "fire",
    hp = 680, atk = 168, def = 5, cd = 2,
    pattern = { "fire_blast", "fire_shield", "pickaxe" },
    asset = "tunnel_rat_geomancer", icon = I .. "Spell_Fire_FireBolt",
    flavor = "Lights the tunnels with fire, and the visitors too." },
  grizlak = { name = "Grizlak", family = "kobold", attr = "holy", hp = 2600, atk = 140, def = 15, cd = 2, boss = true,
    pattern = { "pickaxe", "grizlak_renew", "rat_thrash", "pickaxe" },
    asset = "grizlak", icon = I .. "Spell_Holy_HolyBolt",
    flavor = "The biggest kobold in the mine. He mends his own cuts, and he has many." },
  -- Ironband's Excavation Site: the Stonesplinter troggs dug up, Magosh and Boss Galgosh.
  stonesplinter_digger = { name = "Stonesplinter Digger", short = "Digger", family = "trogg", attr = "nature",
    hp = 1100, atk = 260, def = 15, cd = 2,
    pattern = { "slash", "hide_up", "trogg_strike" },
    asset = "stonesplinter_digger", icon = I .. "Ability_Warrior_Sunder",
    flavor = "Digs with his claws, and fights with them too." },
  stonesplinter_geomancer = { name = "Stonesplinter Geomancer", short = "Geomancer", family = "trogg", attr = "fire",
    hp = 990, atk = 270, def = 5, cd = 2,
    pattern = { "flamestrike", "slash" },
    asset = "stonesplinter_geomancer", icon = I .. "Spell_Fire_FireBolt02",
    flavor = "Calls fire up out of the dig. It comes up angry." },
  stonesplinter_seer = { name = "Stonesplinter Seer", short = "Seer", family = "trogg", attr = "nature",
    hp = 970, atk = 265, def = 5, cd = 2,
    pattern = { "trogg_lightning", "slash" }, recruit = "stonesplinter_seer", dropRate = 0.15,
    asset = "stonesplinter_seer", icon = I .. "Spell_Nature_StormReach",
    flavor = "Reads the storm in the stones and throws it at whoever is closest." },
  magosh = { name = "Magosh", family = "trogg", attr = "nature", hp = 2640, atk = 280, def = 15, cd = 2, elite = true,
    pattern = { "trogg_lightning", "magosh_shock", "mystic_mend" },
    asset = "magosh", icon = I .. "Spell_Nature_MagicImmunity",
    flavor = "The Stonesplinter tribal shaman. His lightning finds the dwarves' tools first." },
  boss_galgosh = { name = "Boss Galgosh", short = "Galgosh", family = "trogg", attr = "frost",
    hp = 3520, atk = 240, def = 20, cd = 1, boss = true,
    pattern = { "double_slash", "slash", "double_slash", "trogg_roar" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "boss_galgosh", icon = I .. "Ability_DualWield",
    flavor = "Chieftain of the Stonesplinters. Fights with two blades and no patience." },
  -- Mo'grosh Stronghold: the ogres, Emogg the Crusher and Chok'sul.
  mogrosh_ogre = { name = "Mo'grosh Ogre", family = "ogre", attr = "frost", hp = 1560, atk = 365, def = 20, cd = 2,
    pattern = { "smash", "ogre_knockdown", "slash" },
    asset = "mogrosh_ogre", icon = I .. "INV_Mace_02",
    flavor = "Knocks you down first and never asks your name." },
  mogrosh_enforcer = { name = "Mo'grosh Enforcer", short = "Enforcer", family = "ogre", attr = "nature",
    hp = 1625, atk = 350, def = 25, cd = 2,
    pattern = { "thunder_clap", "slash", "demoralizing_shout" },
    asset = "mogrosh_enforcer", icon = I .. "Spell_Nature_ThunderClap",
    flavor = "Keeps order in the stronghold by stamping on it." },
  mogrosh_shaman = { name = "Mo'grosh Shaman", short = "Shaman", family = "ogre", attr = "nature",
    hp = 1375, atk = 340, def = 10, cd = 2,
    pattern = { "trogg_lightning", "mystic_mend", "trogg_lightning" },
    asset = "mogrosh_shaman", icon = I .. "Spell_Nature_Purge",
    flavor = "Throws lightning for the stronghold and works the others into a fury." },
  emogg_the_crusher = { name = "Emogg the Crusher", short = "Emogg", family = "ogre", attr = "fire",
    hp = 4000, atk = 390, def = 25, cd = 2, elite = true,
    pattern = { "smash", "slash", "hide_up" },
    asset = "emogg_the_crusher", icon = I .. "INV_Mace_15",
    flavor = "Named for what he does to wagons, fences and anyone in between." },
  chok_sul = { name = "Chok'sul", family = "ogre", attr = "shadow", hp = 5500, atk = 320, def = 30, cd = 1, boss = true,
    pattern = { "uppercut", "slash", "chok_crush", "slash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "chok_sul", icon = I .. "Ability_Warrior_Decisivestrike",
    flavor = "The biggest ogre at Mo'grosh. His uppercut sends dwarves into the loch." },

  ---------------------------------------------------------------- Silverpine Forest
  -- The Dead Field: the Rot Hide gnolls, the worgs, and Ivar the Foul.
  rot_hide_brute = { name = "Rot Hide Brute", short = "Brute", family = "gnoll", attr = "shadow",
    hp = 760, atk = 175, def = 10, cd = 2,
    pattern = { "slash", "curse_of_thule" },
    asset = "rot_hide_brute", icon = I .. "Ability_Creature_Disease_03",
    flavor = "Carries the Curse of Thule and shares it with a swing." },
  rot_hide_mystic = { name = "Rot Hide Mystic", short = "Mystic", family = "gnoll", attr = "nature",
    hp = 680, atk = 160, def = 5, cd = 2,
    pattern = { "curse_of_thule", "mystic_mend" },
    asset = "rot_hide_mystic", icon = I .. "Spell_Nature_AbolishMagic",
    flavor = "Heals the pack with one paw and spreads the rot with the other." },
  mottled_worg = { name = "Mottled Worg", family = "beast", attr = "nature", hp = 720, atk = 180, def = 5, cd = 2,
    pattern = { "bite", "bite", "maul" },
    asset = "mottled_worg", icon = I .. "INV_Misc_MonsterFang_02",
    flavor = "Follows the gnolls for the scraps. Takes a bite of you while it waits." },
  ivar_the_foul = { name = "Ivar the Foul", short = "Ivar", family = "undead", attr = "nature",
    hp = 2600, atk = 140, def = 15, cd = 2, boss = true,
    pattern = { "claw", "foul_odor", "claw", "bite" },
    asset = "ivar_the_foul", icon = I .. "Spell_Shadow_PlagueCloud",
    flavor = "Climbed out of the ground smelling worse than when he went in." },
  -- Pyrewood Village: the Moonrage worgen at moonrise, the turned elder, and Nightlash.
  moonrage_whitescalp = { name = "Moonrage Whitescalp", short = "Whitescalp", family = "worgen", attr = "frost",
    hp = 1050, atk = 260, def = 10, cd = 2,
    pattern = { "claw", "frost_armor", "bite" },
    asset = "moonrage_whitescalp", icon = I .. "Spell_Frost_FrostArmor",
    flavor = "Pulls a coat of frost over its pale fur before a fight." },
  moonrage_glutton = { name = "Moonrage Glutton", short = "Glutton", family = "worgen", attr = "shadow",
    hp = 1100, atk = 265, def = 10, cd = 2,
    pattern = { "blood_leech", "claw" },
    asset = "moonrage_glutton", icon = I .. "Spell_Shadow_LifeDrain",
    flavor = "Drinks from every cut it makes and is never full." },
  moonrage_bloodhowler = { name = "Moonrage Bloodhowler", short = "Bloodhowler", family = "worgen", attr = "nature",
    hp = 1035, atk = 275, def = 10, cd = 2,
    pattern = { "bite", "blood_howl", "maul" },
    asset = "moonrage_bloodhowler", icon = I .. "Ability_Druid_ChallangingRoar",
    flavor = "Howls the pack into a frenzy, then leads it in." },
  moonrage_elder = { name = "Moonrage Elder", short = "Elder", family = "worgen", attr = "shadow",
    hp = 2640, atk = 280, def = 15, cd = 2, elite = true,
    pattern = { "shadow_word_pain", "claw", "maul" },
    asset = "moonrage_elder", icon = I .. "Spell_Shadow_SoulLeech",
    flavor = "Pyrewood's elder by day. By moonlight he forgets he ever was one." },
  nightlash = { name = "Nightlash", family = "undead", attr = "shadow", hp = 3520, atk = 240, def = 15, cd = 1, boss = true,
    pattern = { "spirit_steal", "wail_of_nightlash", "spirit_steal", "chill_touch" },
    asset = "nightlash", icon = I .. "Spell_Shadow_SoulLeech_3",
    flavor = "Haunts Beren's Peril. Its wail carries all the way to Pyrewood." },
  -- Ambermill: the Kirin Tor's mages and Archmage Ataeric.
  dalaran_apprentice = { name = "Dalaran Apprentice", short = "Apprentice", family = "humanoid", attr = "frost",
    hp = 1375, atk = 350, def = 10, cd = 2,
    pattern = { "frost_bolt", "frost_armor" }, recruit = "dalaran_apprentice", dropRate = 0.15,
    asset = "dalaran_apprentice", icon = I .. "Spell_Frost_FrostBolt",
    flavor = "Still learning, mostly how to throw Frostbolts at intruders." },
  dalaran_mage = { name = "Dalaran Mage", short = "Mage", family = "humanoid", attr = "fire",
    hp = 1350, atk = 370, def = 10, cd = 2,
    pattern = { "fireball", "fire_shield" },
    asset = "dalaran_mage", icon = I .. "Spell_Fire_Fireball02",
    flavor = "Guards Ambermill's secrets behind a wall of fire." },
  dalaran_conjuror = { name = "Dalaran Conjuror", short = "Conjuror", family = "humanoid", attr = "shadow",
    hp = 1440, atk = 360, def = 15, cd = 2,
    pattern = { "shadow_bolt", "demon_skin" },
    asset = "dalaran_conjuror", icon = I .. "Spell_Shadow_DemonicTactics",
    flavor = "Dabbles in shadow, which the Kirin Tor would rather not hear about." },
  archmage_ataeric = { name = "Archmage Ataeric", short = "Ataeric", family = "humanoid", attr = "frost",
    hp = 6250, atk = 380, def = 25, cd = 1, boss = true,
    pattern = { "frost_bolt", "arcane_explosion", "chains_of_ice", "frost_bolt" },
    thresholds = { { below = 0.5, action = "polymorph" } },
    asset = "archmage_ataeric", icon = I .. "Spell_Arcane_Blast",
    flavor = "Runs Ambermill for the Kirin Tor. Turns trespassers into sheep." },

  ---------------------------------------------------------------- Redridge Mountains
  -- Lakeshire: the Redridge gnolls in the fields, and Bellygrub.
  redridge_thrasher = { name = "Redridge Thrasher", short = "Thrasher", family = "gnoll", attr = "fire",
    hp = 1840, atk = 480, def = 15, cd = 2,
    pattern = { "rat_thrash", "slash" },
    asset = "redridge_thrasher", icon = I .. "INV_Axe_09",
    flavor = "Thrashes the crops, the fences and the farmers, in that order." },
  redridge_brute = { name = "Redridge Brute", short = "Brute", family = "gnoll", attr = "nature",
    hp = 2010, atk = 495, def = 20, cd = 2,
    pattern = { "slash", "smash" },
    asset = "redridge_brute", icon = I .. "INV_Weapon_Halberd_02",
    flavor = "Big enough that the other gnolls let him go first." },
  redridge_mystic = { name = "Redridge Mystic", short = "Mystic", family = "gnoll", attr = "nature",
    hp = 1725, atk = 455, def = 5, cd = 2,
    pattern = { "trogg_lightning", "mystic_mend" },
    asset = "redridge_mystic", icon = I .. "Spell_Nature_HealingTouch",
    flavor = "Throws lightning at Lakeshire's guards and heals the gnolls who run back." },
  bellygrub = { name = "Bellygrub", family = "beast", attr = "nature", hp = 5520, atk = 520, def = 25, cd = 2, boss = true,
    pattern = { "gore", "rushing_charge", "gore", "trample" },
    asset = "bellygrub", icon = I .. "INV_Misc_Food_48",
    flavor = "Lakeshire's most famous pig. Charges anyone who looks hungry." },
  -- Lake Everstill: the murlocs of the lake, and Squiddic.
  murloc_shorestriker = { name = "Murloc Shorestriker", short = "Shorestriker", family = "murloc", attr = "frost",
    hp = 1840, atk = 495, def = 10, cd = 2,
    pattern = { "bite", "murloc_spear" },
    asset = "murloc_shorestriker", icon = I .. "INV_Spear_01",
    flavor = "Charges up the beach at anyone fishing in its lake." },
  murloc_minor_tidecaller = { name = "Murloc Minor Tidecaller", short = "Tidecaller", family = "murloc", attr = "frost",
    hp = 1725, atk = 470, def = 5, cd = 2,
    pattern = { "frost_bolt", "tidal_mend" },
    asset = "murloc_minor_tidecaller", icon = I .. "Spell_Frost_IceShock",
    flavor = "Calls the tide for the others and throws the cold water at you." },
  murloc_flesheater = { name = "Murloc Flesheater", short = "Flesheater", family = "murloc", attr = "nature",
    hp = 1955, atk = 520, def = 10, cd = 2,
    pattern = { "bite", "consume_flesh" },
    asset = "murloc_flesheater", icon = I .. "Ability_Racial_Cannibalize",
    flavor = "Eats what the others leave on the shore, and then the others." },
  squiddic = { name = "Squiddic", family = "murloc", attr = "frost", hp = 5750, atk = 560, def = 20, cd = 1, boss = true,
    pattern = { "murloc_spear", "bite", "poison_bite", "murloc_spear" },
    asset = "squiddic", icon = I .. "INV_Misc_Fish_17",
    flavor = "The oldest murloc in Lake Everstill. He has outlived every fisherman who came for him." },
  -- Render's Rock: the Blackrock camp north of the lake, and Kazon.
  blackrock_summoner = { name = "Blackrock Summoner", short = "Summoner", family = "humanoid", attr = "fire",
    hp = 2070, atk = 545, def = 15, cd = 2,
    pattern = { "fireball", "fire_shield" },
    asset = "blackrock_summoner", icon = I .. "Spell_Fire_FlameShock",
    flavor = "Calls up imps and fire for the warlord's raids." },
  blackrock_champion = { name = "Blackrock Champion", short = "Champion", family = "humanoid", attr = "holy",
    hp = 2300, atk = 535, def = 25, cd = 2,
    pattern = { "slash", "devotion_aura", "slash" },
    asset = "blackrock_champion", icon = I .. "Spell_Holy_DevotionAura",
    flavor = "Wears an aura he took from a paladin, along with the paladin's armor." },
  blackrock_tracker = { name = "Blackrock Tracker", short = "Tracker", family = "humanoid", attr = "shadow",
    hp = 2130, atk = 560, def = 15, cd = 2,
    pattern = { "slash", "double_slash" },
    asset = "blackrock_tracker", icon = I .. "Ability_Hunter_SniperShot",
    flavor = "Finds Lakeshire's patrols before they find him." },
  kazon = { name = "Kazon", family = "humanoid", attr = "frost", hp = 6440, atk = 600, def = 30, cd = 1, boss = true,
    pattern = { "slash", "kazon_backhand", "slash", "demoralizing_shout" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "kazon", icon = I .. "Ability_Warrior_BattleShout",
    flavor = "Commands Render's Rock. His backhand ends most arguments." },
  -- Stonewatch Keep: the Blackrock garrison, Tharil'zun and Gath'Ilzogg.
  blackrock_shadowcaster = { name = "Blackrock Shadowcaster", short = "Shadowcaster", family = "humanoid", attr = "shadow",
    hp = 2280, atk = 570, def = 10, cd = 2,
    pattern = { "shadow_bolt", "shadow_word_pain" }, recruit = "blackrock_shadowcaster", dropRate = 0.15,
    asset = "blackrock_shadowcaster", icon = I .. "Spell_Shadow_Shadowform",
    flavor = "Learned his shadow magic in Blackrock Spire and practices it on Redridge." },
  blackrock_gladiator = { name = "Blackrock Gladiator", short = "Gladiator", family = "humanoid", attr = "fire",
    hp = 2520, atk = 585, def = 25, cd = 2,
    pattern = { "slash", "disarm", "slash" },
    asset = "blackrock_gladiator", icon = I .. "Ability_Warrior_Disarm",
    flavor = "Fought in the Spire's pits. Takes your weapon first, then the rest." },
  blackrock_sentry = { name = "Blackrock Sentry", short = "Sentry", family = "humanoid", attr = "nature",
    hp = 2400, atk = 570, def = 20, cd = 2,
    pattern = { "slash", "smash" },
    asset = "blackrock_sentry", icon = I .. "INV_Sword_04",
    flavor = "Watches the keep's gate and flies into a rage at anyone who walks through it." },
  tharil_zun = { name = "Tharil'zun", family = "humanoid", attr = "nature", hp = 6000, atk = 585, def = 25, cd = 2, elite = true,
    pattern = { "net", "battle_fury", "slash" },
    asset = "tharil_zun", icon = I .. "Ability_Ensnare",
    flavor = "Gath'Ilzogg's second. Nets the ones who run and cuts down the rest." },
  gath_ilzogg = { name = "Gath'Ilzogg", family = "humanoid", attr = "nature", hp = 9000, atk = 675, def = 35, cd = 1, boss = true,
    pattern = { "slash", "infected_wound", "kazon_backhand", "defensive_stance" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "gath_ilzogg", icon = I .. "Achievement_Character_Orc_Male",
    flavor = "Warlord of the Blackrock clan in Redridge. Lakeshire has a price on his head." },
}
for key, e in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  e.key = key
  ns.Enemies[key] = e
end

------------------------------------------------------------------------ actives and leader skills

local actives = {
  -- The Seer's Classic Lightning Bolt, and Nature to throw the next one with.
  seer_lightning = { name = "Stone Storm", cd = 5, icon = I .. "Spell_Nature_StormReach",
    effects = { { kind = "strike", attr = "nature", atkMult = 5 }, { kind = "spawn", type = "nature", n = 3 } } },
  -- The Apprentice's Frost Nova: every enemy waits a turn, and Frost for the team.
  apprentice_nova = { name = "Frost Nova", cd = 6, icon = I .. "Spell_Frost_FrostNova",
    effects = { { kind = "delay", turns = 1 }, { kind = "spawn", type = "frost", n = 3 } } },
  -- The Shadowcaster's Shadow Bolt and the shadow it leaves behind.
  shadowcaster_bolt = { name = "Shadow Volley", cd = 6, icon = I .. "Spell_Shadow_ShadowBolt",
    effects = { { kind = "strike", attr = "shadow", atkMult = 5 }, { kind = "convert", from = "heal", to = "shadow" } } },
}
local leaders = {
  -- Troggs: HP x1.3. Nature: ATK x1.5.
  stonesplinter_lore = { name = "Stonesplinter Lore",
    effects = { { kind = "stat", family = "trogg", hp = 1.3 }, { kind = "stat", attr = "nature", atk = 1.5 } } },
  -- Frost: ATK x1.5, RCV x1.2.
  kirin_tor_studies = { name = "Kirin Tor Studies",
    effects = { { kind = "stat", attr = "frost", atk = 1.5, rcv = 1.2 } } },
  -- Shadow: HP x1.2, ATK x1.5.
  blackrock_ritual = { name = "Blackrock Ritual",
    effects = { { kind = "stat", attr = "shadow", hp = 1.2, atk = 1.5 } } },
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
  -- Loch Modan's recruit: drops from the Stonesplinter Seer (15%) at Ironband's Excavation Site.
  stonesplinter_seer = { name = "Stonesplinter Seer", short = "Seer", family = "trogg", attr = "nature", rarity = 2,
    hp = { 160, 480 }, atk = { 58, 174 }, rcv = { 14, 42 },
    active = "seer_lightning", leader = "stonesplinter_lore",
    awakenings = { "enhanced_nature", "skill_boost", "hp_plus" },
    asset = "stonesplinter_seer", icon = I .. "Spell_Nature_StormReach",
    flavor = "Left the tribe to follow a storm. Has opinions about every cloud." },
  -- Silverpine's recruit: drops from the Dalaran Apprentice (15%) in Ambermill.
  dalaran_apprentice = { name = "Dalaran Apprentice", short = "Apprentice", family = "humanoid", attr = "frost", rarity = 2,
    hp = { 140, 420 }, atk = { 62, 186 }, rcv = { 16, 48 },
    active = "apprentice_nova", leader = "kirin_tor_studies",
    awakenings = { "enhanced_frost", "extend_time", "rcv_plus" },
    asset = "dalaran_apprentice", icon = I .. "Spell_Frost_FrostBolt",
    flavor = "Walked out of Ambermill with a spellbook under each arm. Nobody has asked for them back yet." },
  -- Redridge's recruit: drops from the Blackrock Shadowcaster (15%) at Stonewatch Keep.
  blackrock_shadowcaster = { name = "Blackrock Shadowcaster", short = "Shadowcaster", family = "humanoid", attr = "shadow",
    rarity = 2, hp = { 150, 450 }, atk = { 64, 192 }, rcv = { 10, 30 },
    active = "shadowcaster_bolt", leader = "blackrock_ritual",
    awakenings = { "enhanced_shadow", "atk_plus", "skill_boost" },
    asset = "blackrock_shadowcaster", icon = I .. "Spell_Shadow_Shadowform",
    flavor = "Left the Blackrock clan over a matter of pay. Kept the spells." },
}
for key, c in pairs(creatures) do
  assert(not ns.Creatures[key], "duplicate creature " .. key)
  c.key = key
  c.maxLevel = ns.RarityCap[c.rarity] or 20
  ns.Creatures[key] = c
end

------------------------------------------------------------------------ the zones

-- Loch Modan (Classic 10 to 20; ours 6 to 10), opened by an Elwynn Forest clear: the kobold mine in the north-west,
-- the troggs at Ironband's Excavation Site in the south-east, the ogres of Mo'grosh Stronghold in the north-east.
local loch_modan = {
  name = "Loch Modan", zone = "Loch Modan", kind = "zone", continent = "eastern", opensAfter = "elwynn",
  recommended = 10,
  blurb = "Kobolds, troggs and ogres in the dwarven hills around the loch.",
  advice = "Chok'sul's Crushing Blow lands two turns after he winds it up, so heal before then. He is Shadow: Holy hits him hardest.",
  floors = {
    { pool = { "mogrosh_ogre", "mogrosh_enforcer", "mogrosh_shaman" }, count = { 2, 2 }, scale = 0.85 },
    { elite = "emogg_the_crusher", pool = { "mogrosh_ogre", "mogrosh_shaman" }, count = { 1, 1 }, scale = 0.9 },
    { boss = "chok_sul", adds = { "mogrosh_enforcer" }, scale = 0.9 },
  },
  stages = {
    { key = "silver_stream_mine", name = "Silver Stream Mine", recommended = 6,
      blurb = "Tunnel Rat kobolds in the mine, and Grizlak at the bottom of it.",
      floors = {
        { pool = { "tunnel_rat_kobold", "tunnel_rat_forager" }, count = { 1, 2 }, scale = 0.6 },
        { pool = { "tunnel_rat_kobold", "tunnel_rat_forager", "tunnel_rat_geomancer" }, count = { 2, 2 }, scale = 0.65 },
        { boss = "grizlak", adds = { "tunnel_rat_geomancer" }, scale = 0.65 },
      },
      rewards = { floorXp = 4, bossXp = 6, firstClearXp = 8, floorGold = 14, bossGold = 32, firstClearGold = 100 } },
    { key = "ironband_excavation", name = "Ironband's Excavation Site", recommended = 8,
      blurb = "The dwarves dug too deep. The Stonesplinter troggs dug back.",
      floors = {
        { pool = { "stonesplinter_digger", "stonesplinter_seer" }, count = { 2, 2 }, scale = 0.75 },
        { elite = "magosh", pool = { "stonesplinter_digger", "stonesplinter_geomancer" }, count = { 1, 1 }, scale = 0.8 },
        { boss = "boss_galgosh", adds = { "stonesplinter_seer" }, scale = 0.8 },
      },
      rewards = { floorXp = 5, bossXp = 8, firstClearXp = 10, floorGold = 16, bossGold = 36, firstClearGold = 110 } },
    { main = true, name = "Mo'grosh Stronghold" },
  },
  rewards = { floorXp = 6, bossXp = 10, firstClearXp = 12, floorGold = 18, bossGold = 40, firstClearGold = 120 },
  art = { background = "loch_modan", icon = I .. "Achievement_Zone_LochModan" },
}

-- Silverpine Forest (Classic 10 to 20; ours 6 to 10), opened by an Elwynn Forest clear: the Rot Hide gnolls in the
-- north, the Moonrage worgen around Pyrewood Village, the Kirin Tor at Ambermill.
local silverpine = {
  name = "Silverpine Forest", zone = "Silverpine Forest", kind = "zone", continent = "eastern", opensAfter = "elwynn",
  recommended = 10,
  blurb = "Gnolls in the graves, worgen at moonrise and the mages of Ambermill.",
  advice = "Below half HP Archmage Ataeric turns two of your team into sheep for a turn. Heal up before you push him past it.",
  floors = {
    { pool = { "dalaran_apprentice", "dalaran_mage" }, count = { 2, 2 }, scale = 0.85 },
    { pool = { "dalaran_apprentice", "dalaran_mage", "dalaran_conjuror" }, count = { 2, 3 }, scale = 0.85 },
    { boss = "archmage_ataeric", adds = { "dalaran_apprentice" }, scale = 0.85 },
  },
  stages = {
    { key = "dead_field", name = "The Dead Field", recommended = 6,
      blurb = "Rot Hide gnolls dig up the dead, and Ivar the Foul climbs out.",
      floors = {
        { pool = { "rot_hide_brute", "mottled_worg" }, count = { 1, 2 }, scale = 0.6 },
        { pool = { "rot_hide_brute", "rot_hide_mystic", "mottled_worg" }, count = { 2, 2 }, scale = 0.65 },
        { boss = "ivar_the_foul", adds = { "rot_hide_mystic" }, scale = 0.65 },
      },
      rewards = { floorXp = 4, bossXp = 6, firstClearXp = 8, floorGold = 14, bossGold = 32, firstClearGold = 100 } },
    { key = "pyrewood_village", name = "Pyrewood Village", recommended = 8,
      blurb = "The villagers turn at moonrise, and Nightlash wails from Beren's Peril.",
      floors = {
        { pool = { "moonrage_whitescalp", "moonrage_glutton" }, count = { 2, 2 }, scale = 0.75 },
        { elite = "moonrage_elder", pool = { "moonrage_bloodhowler", "moonrage_glutton" }, count = { 1, 1 }, scale = 0.8 },
        { boss = "nightlash", adds = { "moonrage_whitescalp" }, scale = 0.8 },
      },
      rewards = { floorXp = 5, bossXp = 8, firstClearXp = 10, floorGold = 16, bossGold = 36, firstClearGold = 110 } },
    { main = true, name = "Ambermill" },
  },
  rewards = { floorXp = 6, bossXp = 10, firstClearXp = 12, floorGold = 18, bossGold = 40, firstClearGold = 120 },
  art = { background = "silverpine", icon = I .. "Achievement_Zone_Silverpine_01" },
}

-- Redridge Mountains (Classic 15 to 27; ours 12 to 16), opened by a Ragefire Chasm clear: the gnolls in Lakeshire's
-- fields, the murlocs of Lake Everstill, the Blackrock camp at Render's Rock and the garrison of Stonewatch Keep.
local redridge = {
  name = "Redridge Mountains", zone = "Redridge Mountains", kind = "zone", continent = "eastern", opensAfter = "ragefire",
  recommended = 16,
  blurb = "Gnolls, murlocs and the Blackrock clan around Lakeshire and Lake Everstill.",
  advice = "Tharil'zun nets one of your team for two turns. Gath'Ilzogg's Backhand lands two turns after he winds it up.",
  floors = {
    { pool = { "blackrock_shadowcaster", "blackrock_gladiator", "blackrock_sentry" }, count = { 2, 2 }, scale = 0.85 },
    { elite = "tharil_zun", pool = { "blackrock_shadowcaster", "blackrock_sentry" }, count = { 1, 1 }, scale = 0.85 },
    { boss = "gath_ilzogg", adds = { "blackrock_gladiator" }, scale = 0.85 },
  },
  stages = {
    { key = "lakeshire", name = "Lakeshire", recommended = 12,
      blurb = "Redridge gnolls in the town's fields, and Bellygrub in its pen.",
      floors = {
        { pool = { "redridge_thrasher", "redridge_brute" }, count = { 1, 2 }, scale = 0.75 },
        { pool = { "redridge_thrasher", "redridge_brute", "redridge_mystic" }, count = { 2, 2 }, scale = 0.8 },
        { boss = "bellygrub", adds = { "redridge_mystic" }, scale = 0.8 },
      },
      rewards = { floorXp = 9, bossXp = 14, firstClearXp = 16, floorGold = 26, bossGold = 60, firstClearGold = 170 } },
    { key = "lake_everstill", name = "Lake Everstill", recommended = 13,
      blurb = "Murlocs on every shore of the lake, and old Squiddic in the deep.",
      floors = {
        { pool = { "murloc_shorestriker", "murloc_flesheater" }, count = { 2, 2 }, scale = 0.8 },
        { pool = { "murloc_shorestriker", "murloc_minor_tidecaller", "murloc_flesheater" }, count = { 2, 2 }, scale = 0.8 },
        { boss = "squiddic", adds = { "murloc_minor_tidecaller" }, scale = 0.8 },
      },
      rewards = { floorXp = 10, bossXp = 15, firstClearXp = 18, floorGold = 28, bossGold = 64, firstClearGold = 180 } },
    { key = "renders_rock", name = "Render's Rock", recommended = 14,
      blurb = "The Blackrock camp above the lake, and Kazon in command.",
      floors = {
        { pool = { "blackrock_summoner", "blackrock_tracker" }, count = { 2, 2 }, scale = 0.8 },
        { pool = { "blackrock_summoner", "blackrock_champion", "blackrock_tracker" }, count = { 2, 2 }, scale = 0.85 },
        { boss = "kazon", adds = { "blackrock_champion" }, scale = 0.85 },
      },
      rewards = { floorXp = 10, bossXp = 16, firstClearXp = 20, floorGold = 30, bossGold = 68, firstClearGold = 190 } },
    { main = true, name = "Stonewatch Keep" },
  },
  rewards = { floorXp = 12, bossXp = 18, firstClearXp = 24, floorGold = 32, bossGold = 75, firstClearGold = 220 },
  art = { background = "redridge", icon = I .. "Achievement_Zone_RedridgeMountains" },
}

for key, z in pairs({ loch_modan = loch_modan, silverpine = silverpine, redridge = redridge }) do
  assert(not ns.Dungeons[key], "duplicate dungeon " .. key)
  z.key = key
  ns.Dungeons[key] = z
end
