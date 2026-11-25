local ADDON, ns = ...
-- The Scarlet Monastery (#85): four chain dungeons after Gnomeregan, one per wing: the Graveyard, the Library, the Armory
-- and the Cathedral. Pure data. This file holds the four wings whole (their ns.Dungeons entries, stages, rewards, medals
-- and Heroics), their enemy actions and enemies, the recruits, their trophy forms and the 4-star pair. Content/Dungeons.lua
-- only lists the wings in ns.DungeonOrder and points Gnomeregan's `unlock` at the Graveyard. Loaded after
-- Content/Kalimdor.lua.
--
-- Place: Classic's mobs are 29 to 42 (docs/research/pad_progression.md 4.4). The wings open the level-30-plus band and
-- climb: the Graveyard 31, the Library 32, the Armory 34, the Cathedral 36 (DESIGN.md "The Scarlet
-- Monastery"). Each is tuned against evolved teams with a helper, like Gnomeregan (`hard`).
--
-- Rules (Core/Combat.lua, DESIGN.md):
-- - Scarlet Zeal (`zeal = { per }`, every wing): each Scarlet enemy hits `per` harder for every other Scarlet enemy
--   standing with it. The intent shows the number, and it drops the moment an ally falls, so focus fire pays.
-- - Herod's Whirlwind: a telegraphed attack (a 3-turn countdown) that hits three times and sets four orbs spinning.
-- - Waiting enemies (`waiting` on a boss floor, `Combat.checkWaiting`): they stand at the back, out of reach and not
--   counting down, until the boss falls; then they step in. Herod's trainees rush in when he falls; Whitemane enters
--   when Mograine falls and casts Scarlet Resurrection (a 2-turn countdown, enemy action `revive`): Mograine rises at
--   half HP unless she falls first. Mograine rises once.
--
-- Displays: every enemy and form has its own row in tools/extract/dungeon_assets.json (its NPC's Classic ModelId1,
-- verified by tools/extract/build_assets.py). The Scarlet humans are HD humanoids (humanmale_hd, and humanfemale_hd for
-- Whitemane, the Beastmaster, the Protector, the Wizard, the Champion and the Chaplain: a new mesh). The ghost, shade and
-- hyena meshes are new too. The Headless Horseman has no row in the Classic dump, so he is left out.
--
-- Colours follow the Classic spells where there are some (Shadow Word: Pain makes Vishas Shadow, Flame Spike makes
-- Thalnos Fire, Holy Smite and Heal make the Adept Holy, Crusader Strike and Lay on Hands make Mograine Holy); fighters
-- with only physical attacks are spread over the colours left so no wing is one colour (DESIGN.md "Lore liberties").
--
-- Recruits (2 stars, 15%, the colour of the enemy they drop from): the Scarlet Sentry (Graveyard, Fire), the Scarlet Adept
-- (Library, Holy) and the Scarlet Myrmidon (Armory, Frost). Each wing's trophy evolves its own recruit (the #76 and #77
-- precedent): Thalnos's Bloodstone makes the Sentry a Scarlet Cavalier, Doan's Spellbook the Adept a Scarlet High
-- Clerist, Herod's Shoulder the Myrmidon a Scarlet Praetorian. The Cathedral's bosses recruit (3 stars, like Hogger and
-- Nandos): Scarlet Commander Mograine and High Inquisitor Whitemane, the 4-star pair through evolution. Mograine's Might,
-- the Cathedral's trophy, makes Grand Commander Mograine; Whitemane's Chapeau, its second, makes Grand Inquisitor
-- Whitemane.
-- Their leaders are made for each other: his is ATK, hers is HP and RCV, both for the Scarlet family.

local I = "Interface\\Icons\\"

------------------------------------------------------------------------ enemy actions

local actions = {
  -- The Graveyard
  ghostly_chill = { action = "attack", name = "Ghostly Chill", mult = 1.2, icon = I .. "Spell_Frost_ChillingBlast" },
  spirit_shriek = { action = "haste", name = "Shriek", seconds = 1, turns = 2, icon = I .. "Spell_Shadow_PsychicScream" },
  phantasm_drain = { action = "attack", name = "Drain Life", mult = 1.3, icon = I .. "Spell_Shadow_LifeDrain02" },
  phantasm_fear = { action = "bind", name = "Haunt", turns = 1, icon = I .. "Spell_Shadow_DeathScream" },
  grave_rot = { action = "poison", name = "Grave Rot", mult = 0.35, turns = 3, icon = I .. "Ability_Creature_Disease_02" },
  dead_claw = { action = "attack", name = "Rotting Claw", mult = 1.1, icon = I .. "INV_Misc_MonsterClaw_02" },
  torturer_lash = { action = "attack", name = "Lash", mult = 0.6, hits = 2, icon = I .. "Ability_Warrior_PunishingBlow" },
  torturer_brand = { action = "poison", name = "Branding Iron", mult = 0.4, turns = 2, icon = I .. "Spell_Fire_Immolation" },
  sentry_strike = { action = "attack", name = "Shield Bash", mult = 1.2, icon = I .. "Ability_Warrior_ShieldBash" },
  -- Interrogator Vishas: Shadow Word: Pain, and his questions put the team's skills back.
  vishas_pain = { action = "poison", name = "Shadow Word: Pain", mult = 0.45, turns = 3, icon = I .. "Spell_Shadow_ShadowWordPain" },
  interrogate = { action = "skillDelay", name = "Interrogate", amount = 2, icon = I .. "Ability_Warrior_PunishingBlow" },
  vishas_strike = { action = "attack", name = "Vicious Strike", mult = 1.3, icon = I .. "Ability_Rogue_KidneyShot" },
  -- Bloodmage Thalnos: Flame Spike, Shadow Bolt and a telegraphed Fire Nova.
  flame_spike = { action = "attack", name = "Flame Spike", mult = 1.4, icon = I .. "Spell_Fire_FlameShock" },
  thalnos_nova = { action = "attack", name = "Fire Nova", mult = 2.4, cd = 3, icon = I .. "Spell_Fire_SealOfFire" },
  -- The rare elites
  azshir_terrify = { action = "leaderSwap", name = "Terrify", turns = 2, icon = I .. "Spell_Shadow_PsychicScream" },
  call_of_the_grave = { action = "poison", name = "Call of the Grave", mult = 0.5, turns = 3, icon = I .. "Spell_Shadow_SoulLeech_3" },
  ironspine_cloud = { action = "poisonOrbs", name = "Poison Cloud", n = 3, icon = I .. "Ability_Creature_Poison_02" },
  ironspine_bash = { action = "attack", name = "Bone Bash", mult = 1.4, icon = I .. "INV_Misc_Bone_Skull_02" },
  champion_cleave = { action = "attack", name = "Unholy Cleave", mult = 1.5, icon = I .. "Spell_Shadow_DeathCoil" },

  -- The Library
  hound_bite = { action = "attack", name = "Tracking Bite", mult = 1.1, icon = I .. "Ability_Hunter_Pet_Hyena" },
  hound_howl = { action = "haste", name = "Bay", seconds = 1, turns = 2, icon = I .. "Ability_Hunter_BeastCall" },
  adept_smite = { action = "attack", name = "Holy Smite", mult = 1.3, icon = I .. "Spell_Holy_HolySmite" },
  adept_heal = { action = "heal", name = "Heal", pct = 0.2, icon = I .. "Spell_Holy_Heal" },
  monk_kicks = { action = "attack", name = "Flurry of Kicks", mult = 0.55, hits = 3, icon = I .. "Ability_Kick" },
  gallant_strike = { action = "attack", name = "Crusader Strike", mult = 1.4, icon = I .. "Spell_Holy_CrusaderStrike" },
  beastmaster_shot = { action = "attack", name = "Shoot", mult = 1.2, icon = I .. "Ability_Marksmanship" },
  chaplain_shield = { action = "shield", name = "Power Word: Shield", reduce = 0.5, turns = 2, icon = I .. "Spell_Holy_PowerWordShield" },
  chaplain_smite = { action = "attack", name = "Smite", mult = 1.3, icon = I .. "Spell_Holy_HolyBolt" },
  loksey_bloodlust = { action = "haste", name = "Bloodlust", seconds = 1.5, turns = 2, icon = I .. "Spell_Nature_BloodLust" },
  loksey_strike = { action = "attack", name = "Hunter's Strike", mult = 1.5, icon = I .. "Ability_Hunter_Pet_Wolf" },
  -- Arcanist Doan: the Arcane Bubble asks for five combos, then the Detonation lands three turns later.
  arcane_bubble = { action = "comboShield", name = "Arcane Bubble", combos = 5, turns = 2, cd = 1, icon = I .. "Spell_Arcane_ArcaneResilience" },
  detonation = { action = "attack", name = "Detonation", mult = 2.6, cd = 3, icon = I .. "Spell_Arcane_Blast" },
  doan_polymorph = { action = "bind", name = "Polymorph", n = 2, turns = 1, icon = I .. "Spell_Nature_Polymorph" },
  doan_silence = { action = "awokenBind", name = "Silence", turns = 2, icon = I .. "Spell_Holy_Silence" },
  arcane_missiles = { action = "attack", name = "Arcane Missiles", mult = 0.6, hits = 3, icon = I .. "Spell_Nature_StarFall" },

  -- The Armory
  trainee_strike = { action = "attack", name = "Practice Swing", mult = 1, icon = I .. "INV_Sword_27" },
  soldier_sunder = { action = "atkDown", name = "Sunder", reduce = 0.25, turns = 2, icon = I .. "Ability_Warrior_Sunder" },
  soldier_strike = { action = "attack", name = "Heroic Strike", mult = 1.3, icon = I .. "Ability_Rogue_Ambush" },
  myrmidon_frenzy = { action = "attack", name = "Frenzied Blows", mult = 0.6, hits = 2, icon = I .. "Ability_Warrior_InnerRage" },
  defender_stance = { action = "shield", name = "Defensive Stance", reduce = 0.4, turns = 2, icon = I .. "Ability_Warrior_DefensiveStance" },
  defender_bash = { action = "attack", name = "Shield Slam", mult = 1.2, icon = I .. "INV_Shield_05" },
  protector_devotion = { action = "heal", name = "Devotion", pct = 0.15, icon = I .. "Spell_Holy_DevotionAura" },
  protector_hammer = { action = "bind", name = "Hammer of Justice", turns = 2, icon = I .. "Spell_Holy_SealOfMight" },
  herod_cleave = { action = "attack", name = "Cleave", mult = 1.4, icon = I .. "Ability_Warrior_Cleave" },
  herod_shout = { action = "atkDown", name = "Demoralizing Shout", reduce = 0.25, turns = 2, icon = I .. "Ability_Warrior_WarCry" },
  -- Herod's Whirlwind: a 3-turn telegraph, three hits, and four orbs left spinning for two moves (`spin`).
  herod_whirlwind = { action = "attack", name = "Whirlwind", mult = 0.9, hits = 3, cd = 3, spin = 4, spinTurns = 2,
    icon = I .. "Ability_Whirlwind" },

  -- The Cathedral
  wizard_fireball = { action = "attack", name = "Fireball", mult = 1.4, icon = I .. "Spell_Fire_FireBall02" },
  wizard_ward = { action = "absorb", name = "Fire Ward", attr = "fire", turns = 2, icon = I .. "Spell_Fire_FireArmor" },
  centurion_shout = { action = "atkDown", name = "Battle Shout", reduce = 0.2, turns = 2, icon = I .. "Ability_Warrior_BattleShout" },
  centurion_strike = { action = "attack", name = "Mortal Strike", mult = 1.4, icon = I .. "Ability_Warrior_SavageBlow" },
  champion_strike = { action = "attack", name = "Holy Strike", mult = 1.5, icon = I .. "Spell_Holy_HolySmite" },
  champion_charge = { action = "bind", name = "Charge", turns = 1, icon = I .. "Ability_Warrior_Charge" },
  abbot_renew = { action = "heal", name = "Renew", pct = 0.15, icon = I .. "Spell_Holy_Renew" },
  abbot_smite = { action = "attack", name = "Smite", mult = 1.2, icon = I .. "Spell_Holy_HolyBolt" },
  -- High Inquisitor Fairbanks: a Scarlet Inquisitor who is not what he seems.
  curse_of_blood = { action = "rcvDown", name = "Curse of Blood", reduce = 0.3, turns = 2, icon = I .. "Spell_Shadow_RitualOfSacrifice" },
  fairbanks_scream = { action = "bind", name = "Psychic Scream", n = 2, turns = 1, icon = I .. "Spell_Shadow_PsychicScream" },
  fairbanks_bolt = { action = "attack", name = "Shadow Bolt", mult = 1.5, icon = I .. "Spell_Shadow_ShadowBolt" },
  -- Scarlet Commander Mograine
  mograine_strike = { action = "attack", name = "Crusader Strike", mult = 1.4, icon = I .. "Spell_Holy_CrusaderStrike" },
  mograine_hammer = { action = "bind", name = "Hammer of Justice", turns = 1, icon = I .. "Spell_Holy_SealOfMight" },
  mograine_judgement = { action = "attack", name = "Judgement", mult = 2, cd = 2, icon = I .. "Spell_Holy_RighteousFury" },
  divine_shield = { action = "comboShield", name = "Divine Shield", combos = 5, turns = 2, cd = 1, icon = I .. "Spell_Holy_DivineIntervention" },
  -- High Inquisitor Whitemane. She steps in when Mograine falls and raises him: Scarlet Resurrection (`revive`) has a
  -- 2-turn countdown; after it lands she casts Deep Sleep on three members and fights on (`after`).
  scarlet_resurrection = { action = "revive", name = "Scarlet Resurrection", target = "scarlet_commander_mograine", pct = 0.5,
    cd = 2, after = { "deep_sleep", "whitemane_smite", "whitemane_heal", "whitemane_smite" },
    icon = I .. "Spell_Holy_Resurrection" },
  deep_sleep = { action = "bind", name = "Deep Sleep", n = 3, turns = 1, icon = I .. "Spell_Nature_Sleep" },
  whitemane_smite = { action = "attack", name = "Holy Smite", mult = 1.4, icon = I .. "Spell_Holy_Excorcism" },
  whitemane_heal = { action = "heal", name = "Heal", pct = 0.2, icon = I .. "Spell_Holy_FlashHeal" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies

local enemies = {
  ---------------------------------------------------------------- the Graveyard
  unfettered_spirit = { name = "Unfettered Spirit", short = "Spirit", family = "undead", attr = "frost",
    hp = 10300, atk = 1199, def = 25, cd = 2, pattern = { "ghostly_chill", "spirit_shriek" },
    asset = "unfettered_spirit", icon = I .. "Spell_Shadow_Requiem",
    flavor = "Walks the rows of graves looking for a name it cannot read." },
  haunting_phantasm = { name = "Haunting Phantasm", short = "Phantasm", family = "undead", attr = "shadow",
    hp = 10980, atk = 1242, def = 25, cd = 2, pattern = { "phantasm_drain", "phantasm_fear" },
    asset = "haunting_phantasm", icon = I .. "Spell_Shadow_ShadeTrueSight",
    flavor = "A shade the Crusade's prayers could not send away." },
  anguished_dead = { name = "Anguished Dead", short = "Anguished", family = "undead", attr = "nature",
    hp = 11650, atk = 1166, def = 30, cd = 2, pattern = { "dead_claw", "grave_rot" },
    asset = "anguished_dead", icon = I .. "Ability_Creature_Disease_01",
    flavor = "Buried by the Crusade, and back up the same night." },
  scarlet_torturer = { name = "Scarlet Torturer", short = "Torturer", family = "scarlet", attr = "fire",
    hp = 10750, atk = 1274, def = 30, cd = 2, pattern = { "torturer_lash", "torturer_brand" },
    asset = "scarlet_torturer", icon = I .. "Spell_Fire_Volcano",
    flavor = "Heats the irons before every question." },
  scarlet_sentry = { name = "Scarlet Sentry", short = "Sentry", family = "scarlet", attr = "fire",
    hp = 11090, atk = 1231, def = 35, cd = 2, pattern = { "sentry_strike", "slash" },
    recruit = "scarlet_sentry", dropRate = 0.15,
    asset = "scarlet_sentry", icon = I .. "INV_Shield_06",
    flavor = "Keeps the watchfires lit along the graveyard wall." },
  interrogator_vishas = { name = "Interrogator Vishas", short = "Vishas", family = "scarlet", attr = "shadow",
    hp = 33600, atk = 1361, def = 40, cd = 1, boss = true,
    pattern = { "vishas_strike", "vishas_pain", "interrogate", "vishas_strike" },
    thresholds = { { below = 0.5, enrage = true } },
    -- Wave 9: Spell_Shadow_MindRot (a shadow priest's), since #88's Kurzen Headshrinker recruit wears Spell_Shadow_Charm.
    asset = "interrogator_vishas", icon = I .. "Spell_Shadow_MindRot",
    flavor = "He asks once. After that he asks the irons." },
  bloodmage_thalnos = { name = "Bloodmage Thalnos", short = "Thalnos", family = "undead", attr = "fire",
    hp = 49280, atk = 1555, def = 45, cd = 1, boss = true,
    pattern = { "flame_spike", "shadow_bolt", "thalnos_nova", "flame_spike" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "bloodmage_thalnos", icon = I .. "Spell_Fire_SoulBurn",
    flavor = "The Crusade burned him for his magic. It did not take." },
  azshir_the_sleepless = { name = "Azshir the Sleepless", short = "Azshir", family = "undead", attr = "shadow",
    hp = 20160, atk = 1393, def = 35, cd = 2, elite = true,
    pattern = { "azshir_terrify", "call_of_the_grave", "slash" },
    asset = "azshir_the_sleepless", icon = I .. "Spell_Shadow_ScourgeBuild",
    flavor = "Has not closed his eyes since the day he was buried." },
  ironspine = { name = "Ironspine", family = "undead", attr = "nature",
    hp = 26880, atk = 1296, def = 40, cd = 1, boss = true,
    pattern = { "ironspine_bash", "ironspine_cloud", "ironspine_bash" },
    asset = "ironspine", icon = I .. "INV_Misc_Bone_Skull_02",
    flavor = "A skeleton of iron-hard bone that breathes poison." },
  fallen_champion = { name = "Fallen Champion", short = "Champion", family = "undead", attr = "shadow",
    hp = 19040, atk = 1361, def = 35, cd = 2, elite = true,
    pattern = { "champion_cleave", "slash" },
    asset = "fallen_champion", icon = I .. "Ability_Rogue_FeignDeath",
    flavor = "Once the Crusade's champion, he now guards the graves he dug." },

  ---------------------------------------------------------------- the Library
  scarlet_tracking_hound = { name = "Scarlet Tracking Hound", short = "Hound", family = "beast", attr = "nature",
    hp = 11470, atk = 1288, def = 25, cd = 2, pattern = { "hound_bite", "hound_howl", "hound_bite" },
    asset = "scarlet_tracking_hound", icon = I .. "Ability_Hunter_MarkedForDeath",
    flavor = "Follows the smell of anyone who does not belong in the stacks." },
  scarlet_beastmaster = { name = "Scarlet Beastmaster", short = "Beastmaster", family = "scarlet", attr = "frost",
    hp = 12440, atk = 1366, def = 30, cd = 2, pattern = { "beastmaster_shot", "slash" },
    asset = "scarlet_beastmaster", icon = I .. "Ability_Marksmanship",
    flavor = "Trains the hounds, and shoots what they find." },
  scarlet_adept = { name = "Scarlet Adept", short = "Adept", family = "scarlet", attr = "holy",
    hp = 12200, atk = 1322, def = 30, cd = 2, pattern = { "adept_smite", "adept_heal" },
    recruit = "scarlet_adept", dropRate = 0.15,
    asset = "scarlet_adept", icon = I .. "Spell_Holy_Restoration",
    flavor = "Studies the Light between the shelves, and tests it on intruders." },
  scarlet_monk = { name = "Scarlet Monk", short = "Monk", family = "scarlet", attr = "nature",
    hp = 12930, atk = 1411, def = 30, cd = 2, pattern = { "monk_kicks", "slash" },
    asset = "scarlet_monk", icon = I .. "Spell_Holy_InnerFire",
    flavor = "Took a vow of silence. His feet did not." },
  scarlet_gallant = { name = "Scarlet Gallant", short = "Gallant", family = "scarlet", attr = "fire",
    hp = 13420, atk = 1389, def = 35, cd = 2, pattern = { "gallant_strike", "slash" },
    asset = "scarlet_gallant", icon = I .. "Spell_Holy_SealOfWrath",
    flavor = "Swore to defend the books. Has not read one." },
  scarlet_chaplain = { name = "Scarlet Chaplain", short = "Chaplain", family = "scarlet", attr = "holy",
    hp = 21350, atk = 1411, def = 40, cd = 2, elite = true,
    pattern = { "chaplain_shield", "chaplain_smite", "chaplain_smite" },
    asset = "scarlet_chaplain", icon = I .. "Spell_Holy_PowerWordShield",
    flavor = "Shields her brothers first and asks the Light about it later." },
  houndmaster_loksey = { name = "Houndmaster Loksey", short = "Loksey", family = "scarlet", attr = "nature",
    hp = 41480, atk = 1501, def = 40, cd = 1, boss = true,
    pattern = { "loksey_strike", "loksey_bloodlust", "loksey_strike", "slash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "houndmaster_loksey", icon = I .. "Ability_Hunter_BeastCall",
    flavor = "Every hound in the Library answers to his whistle." },
  arcanist_doan = { name = "Arcanist Doan", short = "Doan", family = "scarlet", attr = "frost",
    hp = 58560, atk = 1658, def = 50, cd = 1, boss = true,
    pattern = { "arcane_missiles", "doan_polymorph", "arcane_missiles", "doan_silence" },
    thresholds = { { below = 0.5, action = "arcane_bubble", pattern = { "detonation", "arcane_missiles", "doan_polymorph" } } },
    asset = "arcanist_doan", icon = I .. "Spell_Arcane_Arcane01",
    flavor = "Keeps the Crusade's forbidden books, and has read every one." },

  ---------------------------------------------------------------- the Armory
  scarlet_trainee = { name = "Scarlet Trainee", short = "Trainee", family = "scarlet", attr = "fire",
    hp = 14040, atk = 1575, def = 30, cd = 2, pattern = { "trainee_strike", "trainee_strike", "slash" },
    asset = "scarlet_trainee", icon = I .. "INV_Sword_27",
    flavor = "Has been practicing for this. Mostly on dummies." },
  scarlet_soldier = { name = "Scarlet Soldier", short = "Soldier", family = "scarlet", attr = "nature",
    hp = 15390, atk = 1650, def = 40, cd = 2, pattern = { "soldier_strike", "soldier_sunder" },
    asset = "scarlet_soldier", icon = I .. "Ability_Warrior_Riposte",
    flavor = "Marches the Armory halls in boots that never need polish." },
  scarlet_myrmidon = { name = "Scarlet Myrmidon", short = "Myrmidon", family = "scarlet", attr = "frost",
    hp = 15930, atk = 1700, def = 35, cd = 2, pattern = { "myrmidon_frenzy", "slash" },
    thresholds = { { below = 0.5, enrage = true } },
    recruit = "scarlet_myrmidon", dropRate = 0.15,
    asset = "scarlet_myrmidon", icon = I .. "Ability_Warrior_InnerRage",
    flavor = "Fights harder the more it hurts." },
  scarlet_defender = { name = "Scarlet Defender", short = "Defender", family = "scarlet", attr = "holy",
    hp = 16740, atk = 1550, def = 50, cd = 2, pattern = { "defender_stance", "defender_bash", "defender_bash" },
    asset = "scarlet_defender", icon = I .. "Ability_Warrior_DefensiveStance",
    flavor = "Stands in the doorway and lets the shield do the talking." },
  scarlet_protector = { name = "Scarlet Protector", short = "Protector", family = "scarlet", attr = "holy",
    hp = 26320, atk = 1725, def = 45, cd = 2, elite = true,
    pattern = { "protector_hammer", "defender_bash", "protector_devotion" },
    asset = "scarlet_protector", icon = I .. "Spell_Holy_SealOfProtection",
    flavor = "Guards the weapon racks as if the Light itself were stored there." },
  herod = { name = "Herod", family = "scarlet", attr = "fire",
    hp = 70200, atk = 2050, def = 55, cd = 1, boss = true,
    pattern = { "herod_cleave", "herod_shout", "herod_whirlwind", "herod_cleave" },
    thresholds = { { below = 0.4, enrage = true } },
    asset = "herod", icon = I .. "Ability_Whirlwind",
    flavor = "The Scarlet Champion. Blades of Light, he shouts, and then everything spins." },

  ---------------------------------------------------------------- the Cathedral
  scarlet_wizard = { name = "Scarlet Wizard", short = "Wizard", family = "scarlet", attr = "fire",
    hp = 18000, atk = 1988, def = 35, cd = 2, pattern = { "wizard_fireball", "wizard_ward", "wizard_fireball" },
    asset = "scarlet_wizard", icon = I .. "Spell_Fire_FlameBlades",
    flavor = "Burns heresy. Also the curtains, sometimes." },
  scarlet_centurion = { name = "Scarlet Centurion", short = "Centurion", family = "scarlet", attr = "frost",
    hp = 19500, atk = 2044, def = 45, cd = 2, pattern = { "centurion_strike", "centurion_shout" },
    asset = "scarlet_centurion", icon = I .. "Ability_Warrior_SavageBlow",
    flavor = "Commands a hundred zealots and knows every one by name." },
  scarlet_abbot = { name = "Scarlet Abbot", short = "Abbot", family = "scarlet", attr = "nature",
    hp = 18600, atk = 1876, def = 40, cd = 2, pattern = { "abbot_smite", "abbot_renew" },
    asset = "scarlet_abbot", icon = I .. "Spell_Holy_HolyNova",
    flavor = "Blesses the nave each morning, and anyone in it who will hold still." },
  scarlet_chaplain_cathedral = { name = "Scarlet Chaplain", short = "Chaplain", family = "scarlet", attr = "holy",
    hp = 18900, atk = 1932, def = 40, cd = 2, pattern = { "chaplain_shield", "chaplain_smite" },
    asset = "scarlet_chaplain", icon = I .. "Spell_Holy_SealOfSacrifice",
    flavor = "Keeps the Cathedral's candles lit and its shields raised." },
  scarlet_champion = { name = "Scarlet Champion", short = "Champion", family = "scarlet", attr = "holy",
    hp = 31500, atk = 2156, def = 50, cd = 2, elite = true,
    pattern = { "champion_charge", "champion_strike", "champion_strike" },
    asset = "scarlet_champion", icon = I .. "Spell_Holy_SealOfRighteousness",
    flavor = "Chosen by Mograine to guard the nave. She takes it personally." },
  high_inquisitor_fairbanks = { name = "High Inquisitor Fairbanks", short = "Fairbanks", family = "undead", attr = "shadow",
    hp = 60000, atk = 2100, def = 45, cd = 1, boss = true,
    pattern = { "fairbanks_bolt", "curse_of_blood", "fairbanks_bolt", "fairbanks_scream" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "high_inquisitor_fairbanks", icon = I .. "Spell_Shadow_RitualOfSacrifice",
    flavor = "The Crusade's old Inquisitor, locked away. Something kept him going." },
  scarlet_commander_mograine = { name = "Scarlet Commander Mograine", short = "Mograine", family = "scarlet", attr = "holy",
    hp = 72000, atk = 2408, def = 55, cd = 1, boss = true,
    pattern = { "mograine_strike", "mograine_hammer", "mograine_judgement", "mograine_strike" },
    thresholds = { { below = 0.3, action = "divine_shield" } },
    recruit = "scarlet_commander_mograine", dropRate = 1,
    asset = "scarlet_commander_mograine", icon = I .. "Spell_Holy_SealOfVengeance",
    flavor = "Commands the Cathedral's guard. He fights for the Crusade, and for Whitemane." },
  high_inquisitor_whitemane = { name = "High Inquisitor Whitemane", short = "Whitemane", family = "scarlet", attr = "holy",
    hp = 44000, atk = 2128, def = 45, cd = 1, boss = true,
    pattern = { "scarlet_resurrection" },
    recruit = "high_inquisitor_whitemane", dropRate = 1,
    asset = "high_inquisitor_whitemane", icon = I .. "Spell_Holy_Resurrection",
    flavor = "Waits at the altar while Mograine fights. When he falls, she does not let him stay down." },
}
for key, enemy in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  enemy.key = key
  ns.Enemies[key] = enemy
end

------------------------------------------------------------------------ recruits, trophies and the 4-star pair

ns.Items.thalnos_bloodstone = { key = "thalnos_bloodstone", name = "Thalnos's Bloodstone", kind = "trophy",
  dungeon = "scarlet_graveyard", icon = I .. "INV_Misc_Gem_Bloodstone_01",
  flavor = "Still warm. A Scarlet Sentry who carries it rides out as a Cavalier." }
ns.Items.doans_spellbook = { key = "doans_spellbook", name = "Doan's Spellbook", kind = "trophy",
  dungeon = "scarlet_library", icon = I .. "INV_Misc_Book_07",
  flavor = "Its margins are full of Doan's notes. A Scarlet Adept who reads them becomes a High Clerist." }
ns.Items.herods_shoulder = { key = "herods_shoulder", name = "Herod's Shoulder", kind = "trophy",
  dungeon = "scarlet_armory", icon = I .. "INV_Shoulder_25",
  flavor = "Herod's own pauldron. A Scarlet Myrmidon who wears it stands as a Praetorian." }
ns.Items.mograines_might = { key = "mograines_might", name = "Mograine's Might", kind = "trophy",
  dungeon = "scarlet_cathedral", icon = I .. "INV_Mace_15",
  flavor = "The Commander's mace. In his own hands again, it makes him Grand Commander." }
-- The Cathedral is the one dungeon with two first-clear trophies (`rewards.trophy2`): one for each of the pair.
ns.Items.whitemanes_chapeau = { key = "whitemanes_chapeau", name = "Whitemane's Chapeau", kind = "trophy",
  dungeon = "scarlet_cathedral", icon = I .. "INV_Helmet_51",
  flavor = "The High Inquisitor's hat. Back on her head, it makes her Grand Inquisitor." }

local actives = {
  -- The Sentry: an alarm that holds every enemy back a turn, and Fire to answer it.
  sound_the_alarm = { name = "Sound the Alarm", cd = 6, icon = I .. "Ability_Warrior_BattleShout",
    effects = { { kind = "delay", turns = 1 }, { kind = "spawn", type = "fire", n = 3 } } },
  -- The Cavalier: a charge at the target and Fire orbs.
  cavalier_charge = { name = "Mounted Charge", cd = 6, icon = I .. "Ability_Mount_Charger",
    effects = { { kind = "strike", atkMult = 5, attr = "fire" }, { kind = "spawn", type = "fire", n = 3 } } },
  -- The Adept: a heal that clears Poison orbs and Blight.
  adept_prayer = { name = "Flash Heal", cd = 5, icon = I .. "Spell_Holy_FlashHeal",
    effects = { { kind = "healPct", pct = 0.2 }, { kind = "cleanse" } } },
  -- The High Clerist: a big heal and Heal orbs.
  prayer_of_healing = { name = "Prayer of Healing", cd = 6, icon = I .. "Spell_Holy_PrayerOfHealing02",
    effects = { { kind = "healPct", pct = 0.35 }, { kind = "cure" }, { kind = "spawn", type = "heal", n = 3 } } },
  -- The Myrmidon: Scarlet members hit harder for two turns.
  scarlet_frenzy = { name = "Frenzy", cd = 6, icon = I .. "Ability_Racial_BloodRage",
    effects = { { kind = "buff", family = "scarlet", atkMult = 1.5, turns = 2 } } },
  -- The Praetorian: a shield wall and Frost orbs.
  praetorian_wall = { name = "Shield Wall", cd = 7, icon = I .. "Ability_Warrior_ShieldWall",
    effects = { { kind = "shield", reduce = 0.5, turns = 2 }, { kind = "spawn", type = "frost", n = 3 } } },
  -- Mograine: Divine Shield for the team.
  commander_shield = { name = "Divine Shield", cd = 8, icon = I .. "Spell_Holy_DivineIntervention",
    effects = { { kind = "shield", reduce = 0.6, turns = 2 }, { kind = "spawn", type = "holy", n = 3 } } },
  -- Grand Commander Mograine: the Scarlet family's strike.
  crusaders_wrath = { name = "Crusader's Wrath", cd = 7, icon = I .. "Spell_Holy_RighteousnessAura",
    effects = { { kind = "buff", family = "scarlet", atkMult = 1.5, turns = 2 }, { kind = "spawn", type = "holy", n = 4 } } },
  -- Whitemane: she raises the team the way she raises Mograine.
  inquisitor_resurrection = { name = "Resurrection", cd = 8, icon = I .. "Spell_Holy_Resurrection",
    effects = { { kind = "healPct", pct = 0.4 }, { kind = "cure" } } },
  -- Grand Inquisitor Whitemane: a full rise, cure and Heal orbs.
  scarlet_rebirth = { name = "Scarlet Rebirth", cd = 8, icon = I .. "Spell_Holy_Excorcism",
    effects = { { kind = "healPct", pct = 0.6 }, { kind = "cure" }, { kind = "spawn", type = "heal", n = 4 } } },
}
-- Every Scarlet leader is scoped to the Scarlet family, so no other family's leader stacks with one past x10 before
-- the x8 cap (tests/balance_test.lua). Mograine's are ATK, Whitemane's HP and RCV: the pair leads together.
local leaders = {
  graveyard_watch = { name = "Graveyard Watch",
    effects = { { kind = "stat", family = "scarlet", hp = 1.2, atk = 1.5 } } },
  cavalry_of_the_crusade = { name = "Cavalry of the Crusade",
    effects = { { kind = "stat", family = "scarlet", hp = 1.3 },
                { kind = "combos", n = 4, family = "scarlet", base = 2, atk = 2.75 } } },
  adepts_devotion = { name = "Adept's Devotion",
    effects = { { kind = "stat", attr = "holy", rcv = 1.5, atk = 1.5 } } },
  clerists_blessing = { name = "Clerist's Blessing",
    effects = { { kind = "stat", family = "scarlet", hp = 1.3, rcv = 1.5 },
                { kind = "combos", n = 5, family = "scarlet", base = 2, atk = 2.75 } } },
  myrmidons_fervor = { name = "Myrmidon's Fervor",
    effects = { { kind = "stat", family = "scarlet", hp = 1.2 }, { kind = "stat", attr = "frost", atk = 1.5 } } },
  praetorian_guard = { name = "Praetorian Guard",
    effects = { { kind = "stat", family = "scarlet", hp = 1.5 },
                { kind = "combos", n = 4, family = "scarlet", base = 2, atk = 2.75 }, { kind = "damageReduction", pct = 0.1 } } },
  scarlet_commander = { name = "Scarlet Commander",
    effects = { { kind = "stat", family = "scarlet", hp = 1.3 },
                { kind = "combos", n = 5, family = "scarlet", base = 2.5, atk = 3 } } },
  grand_commander = { name = "Grand Commander",
    effects = { { kind = "stat", family = "scarlet", hp = 1.4 },
                { kind = "combos", n = 5, family = "scarlet", base = 3, atk = 3.5 } } },
  high_inquisitor = { name = "High Inquisitor",
    effects = { { kind = "stat", family = "scarlet", hp = 1.5, rcv = 1.5, atk = 2 } } },
  grand_inquisitor = { name = "Grand Inquisitor",
    effects = { { kind = "stat", family = "scarlet", hp = 1.6, rcv = 1.6 },
                { kind = "combos", n = 5, family = "scarlet", base = 2, atk = 2.75 } } },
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

local creatures = {
  scarlet_sentry = { name = "Scarlet Sentry", short = "Sentry", family = "scarlet", attr = "fire", rarity = 2,
    hp = { 155, 465 }, atk = { 62, 186 }, rcv = { 15, 45 },
    active = "sound_the_alarm", leader = "graveyard_watch", awakenings = { "enhanced_fire", "skill_boost", "hp_plus" },
    evolvesTo = "scarlet_cavalier", evolveItem = "thalnos_bloodstone", evolveGold = 1600,
    asset = "scarlet_sentry", icon = I .. "Ability_Warrior_ShieldReflection",
    flavor = "Walked the graveyard wall for years. Now it walks with you." },
  scarlet_cavalier = { name = "Scarlet Cavalier", short = "Cavalier", family = "scarlet", attr = "fire", rarity = 3,
    hp = { 205, 615 }, atk = { 80, 240 }, rcv = { 17, 51 },
    active = "cavalier_charge", leader = "cavalry_of_the_crusade",
    awakenings = { "enhanced_fire", "skill_boost", "hp_plus", "atk_plus" }, evolvedFrom = "scarlet_sentry",
    asset = "scarlet_cavalier", icon = I .. "Ability_Mount_Charger",
    flavor = "Rides ahead of the Crusade with a bloodstone at his saddle." },
  scarlet_adept = { name = "Scarlet Adept", short = "Adept", family = "scarlet", attr = "holy", rarity = 2,
    hp = { 140, 420 }, atk = { 54, 162 }, rcv = { 24, 72 },
    active = "adept_prayer", leader = "adepts_devotion", awakenings = { "enhanced_holy", "rcv_plus", "resist_poison" },
    evolvesTo = "scarlet_high_clerist", evolveItem = "doans_spellbook", evolveGold = 1600,
    asset = "scarlet_adept", icon = I .. "Spell_Holy_Heal",
    flavor = "Left the Library with a book under each arm and a prayer for every wound." },
  scarlet_high_clerist = { name = "Scarlet High Clerist", short = "High Clerist", family = "scarlet", attr = "holy", rarity = 3,
    hp = { 185, 555 }, atk = { 70, 210 }, rcv = { 30, 90 },
    active = "prayer_of_healing", leader = "clerists_blessing",
    awakenings = { "enhanced_holy", "rcv_plus", "resist_poison", "hp_plus" }, evolvedFrom = "scarlet_adept",
    asset = "scarlet_high_clerist", icon = I .. "Spell_Holy_PrayerOfHealing02",
    flavor = "Read Doan's notes and kept only the good parts." },
  scarlet_myrmidon = { name = "Scarlet Myrmidon", short = "Myrmidon", family = "scarlet", attr = "frost", rarity = 2,
    hp = { 165, 495 }, atk = { 66, 198 }, rcv = { 11, 33 },
    active = "scarlet_frenzy", leader = "myrmidons_fervor", awakenings = { "enhanced_frost", "atk_plus", "skill_boost" },
    evolvesTo = "scarlet_praetorian", evolveItem = "herods_shoulder", evolveGold = 1600,
    asset = "scarlet_myrmidon", icon = I .. "Ability_Warrior_DecisiveStrike",
    flavor = "Trained in the Armory until the dummies ran out." },
  scarlet_praetorian = { name = "Scarlet Praetorian", short = "Praetorian", family = "scarlet", attr = "frost", rarity = 3,
    hp = { 225, 675 }, atk = { 84, 252 }, rcv = { 13, 39 },
    active = "praetorian_wall", leader = "praetorian_guard",
    awakenings = { "enhanced_frost", "atk_plus", "skill_boost", "hp_plus" }, evolvedFrom = "scarlet_myrmidon",
    asset = "scarlet_praetorian", icon = I .. "Ability_Warrior_ShieldWall",
    flavor = "Wears Herod's shoulder and holds the line he could not." },
  -- The Cathedral's bosses recruit, like Hogger and Nandos: certain on the first clear, BOSS_REPEAT_DROP after.
  scarlet_commander_mograine = { name = "Scarlet Commander Mograine", short = "Mograine", family = "scarlet", attr = "holy",
    sub = "fire", rarity = 3, hp = { 250, 750 }, atk = { 90, 270 }, rcv = { 14, 42 },
    active = "commander_shield", leader = "scarlet_commander",
    awakenings = { "enhanced_holy", "enhanced_fire", "atk_plus", "hp_plus" },
    evolvesTo = "grand_commander_mograine", evolveItem = "mograines_might", evolveGold = 2000,
    asset = "scarlet_commander_mograine", icon = I .. "Spell_Holy_SealOfVengeance",
    flavor = "Lost to you once. He would rather fight beside you than lose twice." },
  high_inquisitor_whitemane = { name = "High Inquisitor Whitemane", short = "Whitemane", family = "scarlet", attr = "holy",
    sub = "shadow", rarity = 3, hp = { 220, 660 }, atk = { 78, 234 }, rcv = { 26, 78 },
    active = "inquisitor_resurrection", leader = "high_inquisitor",
    awakenings = { "enhanced_holy", "rcv_plus", "resist_bind", "hp_plus" },
    evolvesTo = "grand_inquisitor_whitemane", evolveItem = "whitemanes_chapeau", evolveGold = 2000,
    asset = "high_inquisitor_whitemane", icon = I .. "Spell_Holy_Resurrection",
    flavor = "Raised Mograine more than once. Now she will raise your team instead." },
  -- The 4-star pair (#83's tier: cap 50, six latent slots). Grand Commander Mograine wears Grand Crusader Dathrohan's
  -- display (the Crusade's highest rank); Grand Inquisitor Whitemane wears her own.
  grand_commander_mograine = { name = "Grand Commander Mograine", short = "Grand Mograine", family = "scarlet", attr = "holy",
    sub = "fire", rarity = 4, hp = { 270, 810 }, atk = { 98, 294 }, rcv = { 15, 45 },
    active = "crusaders_wrath", leader = "grand_commander",
    awakenings = { "enhanced_holy", "enhanced_fire", "atk_plus", "hp_plus", "killer_undead" },
    evolvedFrom = "scarlet_commander_mograine",
    asset = "grand_commander_mograine", icon = I .. "Spell_Holy_RighteousnessAura",
    flavor = "Leads the Crusade's charge while Whitemane leads its prayers." },
  grand_inquisitor_whitemane = { name = "Grand Inquisitor Whitemane", short = "Grand Whitemane", family = "scarlet",
    attr = "holy", sub = "shadow", rarity = 4, hp = { 240, 720 }, atk = { 84, 252 }, rcv = { 30, 90 },
    active = "scarlet_rebirth", leader = "grand_inquisitor",
    awakenings = { "enhanced_holy", "rcv_plus", "resist_bind", "hp_plus", "recover_bind" },
    evolvedFrom = "high_inquisitor_whitemane",
    asset = "grand_inquisitor_whitemane", icon = I .. "Spell_Holy_Excorcism",
    flavor = "No one on her side stays down for long." },
}
for key, c in pairs(creatures) do
  assert(not ns.Creatures[key], "duplicate creature " .. key)
  c.key = key
  -- ns.RarityCap[4] (50) is set by Content/Evolutions.lua, which loads after this file.
  c.maxLevel = ns.RarityCap[c.rarity] or (c.rarity == 4 and 50) or 20
  ns.Creatures[key] = c
end

------------------------------------------------------------------------ the four wings

-- Every wing: Scarlet Zeal (`zeal`), `hard` (tuned against evolved teams with a helper), two lead-up stages but the
-- Armory's one, a five-floor main stage, its trophy, three medals and a Heroic.
local ZEAL = { per = 0.15 }

ns.Dungeons.scarlet_graveyard = {
  key = "scarlet_graveyard", name = "Scarlet Graveyard", zone = "Tirisfal Glades", order = 11,
  recommended = 31, hard = true, zeal = ZEAL,
  blurb = "The Crusade buries its dead behind the Monastery. They do not stay buried.",
  advice = "Scarlet enemies hit harder for every other Scarlet enemy standing. Bring the first one down fast.",
  stages = {
    { key = "chapel_graves", name = "The Chapel Graves", recommended = 30,
      blurb = "Spirits among the headstones, and Ironspine in the old crypt.",
      floors = {
        { pool = { "unfettered_spirit", "anguished_dead" }, count = { 2, 2 }, scale = 0.7 },
        { pool = { "haunting_phantasm", "scarlet_sentry" }, count = { 2, 2 }, scale = 0.72 },
        { boss = "ironspine", adds = { "anguished_dead" }, scale = 0.72, bossScale = 0.8 },
      },
      rewards = { floorXp = 125, bossXp = 190, firstClearXp = 200, floorGold = 50, bossGold = 145, firstClearGold = 360 } },
    { key = "torture_chamber", name = "The Torture Chamber", recommended = 31,
      blurb = "Azshir haunts the cells. Interrogator Vishas has questions.",
      floors = {
        { pool = { "scarlet_torturer", "scarlet_sentry" }, count = { 2, 2 }, scale = 0.72 },
        { elite = "azshir_the_sleepless", pool = { "haunting_phantasm" }, count = { 1, 1 }, scale = 0.75 },
        { boss = "interrogator_vishas", adds = { "scarlet_torturer" }, scale = 0.75, bossScale = 0.8 },
      },
      rewards = { floorXp = 130, bossXp = 200, firstClearXp = 210, floorGold = 52, bossGold = 150, firstClearGold = 370 } },
    { main = true },
  },
  floors = {
    { pool = { "unfettered_spirit", "haunting_phantasm", "anguished_dead" }, count = { 2, 2 }, scale = 0.85 },
    { elite = "fallen_champion", pool = { "scarlet_sentry", "anguished_dead" }, count = { 1, 1 }, scale = 0.85 },
    { boss = "interrogator_vishas", adds = { "scarlet_torturer" }, scale = 0.85 },
    { pool = { "haunting_phantasm", "scarlet_torturer", "scarlet_sentry" }, count = { 2, 2 }, scale = 0.9 },
    { boss = "bloodmage_thalnos", adds = { "unfettered_spirit" }, scale = 0.85 },
  },
  -- #85 chain: Gnomeregan opens the Graveyard, the Graveyard the Library.
  unlock = "scarlet_library",
  rewards = { floorXp = 335, bossXp = 625, firstClearXp = 1100, floorGold = 80, bossGold = 300, firstClearGold = 1050,
    trophy = "thalnos_bloodstone" },
  medals = {
    cleared = { gold = 325 },
    swift = { turns = 10, gold = 475 }, -- the three squads' mean p25 at L31, plus one
    restricted = { rule = "noShadow", text = "No Shadow creatures (helper included)", gold = 475 },
  },
  art = { background = "scarlet_graveyard", icon = I .. "Achievement_ChallengeMode_ScarletMonastery_Bronze" },
  heroic = {
    -- Ragefire's restless rule as the unquiet dead: every countdown is 1 shorter.
    modifier = { key = "restless", hint = "graveyard", name = "The Restless Dead", cd = 1,
      text = "The dead do not rest: every enemy's countdown is 1 turn shorter." },
    recommended = 32, hpMult = 1.0, atkMult = 1.0, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1050 },
  },
}

ns.Dungeons.scarlet_library = {
  key = "scarlet_library", name = "Scarlet Library", zone = "Tirisfal Glades", order = 12,
  recommended = 32, hard = true, zeal = ZEAL,
  blurb = "Hounds in the halls, zealots in the stacks, and Arcanist Doan with his forbidden books.",
  advice = "Below half HP Doan hides in an Arcane Bubble that needs 5 combos, then detonates. Save a big move for it.",
  stages = {
    { key = "hound_gallery", name = "The Hound Gallery", recommended = 31,
      blurb = "Houndmaster Loksey lets his hounds loose in the gallery.",
      floors = {
        { pool = { "scarlet_tracking_hound", "scarlet_beastmaster" }, count = { 2, 2 }, scale = 0.72 },
        { pool = { "scarlet_monk", "scarlet_tracking_hound" }, count = { 2, 2 }, scale = 0.75 },
        { boss = "houndmaster_loksey", adds = { "scarlet_tracking_hound", "scarlet_tracking_hound" }, scale = 0.72, bossScale = 0.8 },
      },
      rewards = { floorXp = 140, bossXp = 205, firstClearXp = 220, floorGold = 54, bossGold = 155, firstClearGold = 380 } },
    { key = "the_stacks", name = "The Stacks", recommended = 32,
      blurb = "Adepts at their reading, and a Chaplain who shields them all.",
      floors = {
        { pool = { "scarlet_adept", "scarlet_monk" }, count = { 2, 2 }, scale = 0.75 },
        { pool = { "scarlet_gallant", "scarlet_adept" }, count = { 2, 2 }, scale = 0.75 },
        { elite = "scarlet_chaplain", pool = { "scarlet_adept", "scarlet_gallant" }, count = { 2, 2 }, scale = 0.78 },
      },
      rewards = { floorXp = 145, bossXp = 210, firstClearXp = 230, floorGold = 56, bossGold = 160, firstClearGold = 390 } },
    { main = true },
  },
  floors = {
    { pool = { "scarlet_adept", "scarlet_monk", "scarlet_gallant" }, count = { 2, 2 }, scale = 0.85 },
    { boss = "houndmaster_loksey", adds = { "scarlet_tracking_hound", "scarlet_tracking_hound" }, scale = 0.85 },
    { elite = "scarlet_chaplain", pool = { "scarlet_adept", "scarlet_beastmaster" }, count = { 1, 1 }, scale = 0.88 },
    { pool = { "scarlet_monk", "scarlet_gallant", "scarlet_beastmaster" }, count = { 2, 2 }, scale = 0.9 },
    { boss = "arcanist_doan" },
  },
  unlock = "scarlet_armory",
  rewards = { floorXp = 360, bossXp = 670, firstClearXp = 1200, floorGold = 85, bossGold = 320, firstClearGold = 1100,
    trophy = "doans_spellbook" },
  medals = {
    cleared = { gold = 350 },
    swift = { turns = 12, gold = 500 }, -- the same at L32
    restricted = { rule = "noHealers", text = "No healers: no creature whose active heals (helper included)", gold = 500 },
  },
  art = { background = "scarlet_library", icon = I .. "Achievement_ChallengeMode_ScarletMonastery_Silver" },
  heroic = {
    -- The Deadmines' fog rule as forbidden knowledge: a second less a move, and Doan's bubble needs one more combo.
    modifier = { key = "fog", hint = "library", name = "Forbidden Knowledge", seconds = 1, combos = 1,
      text = "1 second less a move, and Doan's bubble needs 1 more combo." },
    recommended = 33, hpMult = 1.1, atkMult = 1.05, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1100 },
  },
}

ns.Dungeons.scarlet_armory = {
  key = "scarlet_armory", name = "Scarlet Armory", zone = "Tirisfal Glades", order = 13,
  recommended = 34, hard = true, zeal = ZEAL,
  blurb = "The Crusade's training halls. Herod, the Scarlet Champion, waits at the end.",
  advice = "Herod's Whirlwind counts down for three turns, hits three times and sets orbs spinning. His trainees rush in when he falls.",
  stages = {
    { key = "training_grounds", name = "The Training Grounds", recommended = 33,
      blurb = "Trainees at practice, and a Protector who keeps them in line.",
      floors = {
        { pool = { "scarlet_trainee", "scarlet_soldier" }, count = { 2, 2 }, scale = 0.75 },
        { pool = { "scarlet_trainee", "scarlet_myrmidon" }, count = { 2, 2 }, scale = 0.78 },
        { elite = "scarlet_protector", pool = { "scarlet_trainee", "scarlet_defender" }, count = { 2, 2 }, scale = 0.8 },
      },
      rewards = { floorXp = 150, bossXp = 220, firstClearXp = 240, floorGold = 58, bossGold = 165, firstClearGold = 400 } },
    { main = true },
  },
  floors = {
    { pool = { "scarlet_trainee", "scarlet_soldier", "scarlet_myrmidon" }, count = { 2, 2 }, scale = 0.85 },
    { elite = "scarlet_protector", pool = { "scarlet_defender", "scarlet_trainee" }, count = { 1, 1 }, scale = 0.88 },
    { pool = { "scarlet_myrmidon", "scarlet_defender", "scarlet_soldier" }, count = { 2, 2 }, scale = 0.9 },
    { pool = { "scarlet_soldier", "scarlet_myrmidon", "scarlet_trainee" }, count = { 2, 3 }, scale = 0.9 },
    -- Herod's trainees wait at the back (out of reach, not counting down) and rush in when he falls.
    { boss = "herod", waiting = { "scarlet_trainee", "scarlet_trainee" }, scale = 0.7 },
  },
  unlock = "scarlet_cathedral",
  rewards = { floorXp = 385, bossXp = 720, firstClearXp = 1300, floorGold = 90, bossGold = 340, firstClearGold = 1150,
    trophy = "herods_shoulder" },
  medals = {
    cleared = { gold = 375 },
    swift = { turns = 14, gold = 525 }, -- the same at L34
    restricted = { rule = "smallTeam", text = "Bring at most 4 creatures (helper included)", gold = 525 },
  },
  art = { background = "scarlet_armory", icon = I .. "Achievement_ChallengeMode_ScarletMonastery_Gold" },
  heroic = {
    -- Blood Moon's rule as battle fervour.
    modifier = { key = "bloodmoon", hint = "armory", name = "Battle Fervor", below = 0.75,
      text = "Each enemy enrages the first time it drops below 3/4 of its HP." },
    recommended = 35, hpMult = 1.1, atkMult = 1.05, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1150 },
  },
}

ns.Dungeons.scarlet_cathedral = {
  key = "scarlet_cathedral", name = "Scarlet Cathedral", zone = "Tirisfal Glades", order = 14,
  recommended = 36, hard = true, zeal = ZEAL,
  blurb = "The heart of the Crusade. Mograine guards the nave, and Whitemane watches from the altar.",
  advice = "When Mograine falls, Whitemane steps in to raise him. Bring her down before her countdown ends.",
  stages = {
    { key = "chapel_gardens", name = "The Chapel Gardens", recommended = 35,
      blurb = "Wizards and centurions in the gardens, and the Champion at the doors.",
      floors = {
        { pool = { "scarlet_centurion", "scarlet_wizard" }, count = { 2, 2 }, scale = 0.75 },
        { pool = { "scarlet_abbot", "scarlet_chaplain_cathedral" }, count = { 2, 2 }, scale = 0.78 },
        { elite = "scarlet_champion", pool = { "scarlet_centurion", "scarlet_wizard" }, count = { 2, 2 }, scale = 0.8 },
      },
      rewards = { floorXp = 155, bossXp = 235, firstClearXp = 250, floorGold = 60, bossGold = 170, firstClearGold = 410 } },
    { key = "inquisitors_cell", name = "The Inquisitor's Cell", recommended = 35,
      blurb = "Fairbanks was locked away here. He is not what he seems.",
      floors = {
        { pool = { "scarlet_wizard", "scarlet_chaplain_cathedral" }, count = { 2, 2 }, scale = 0.78 },
        { pool = { "scarlet_abbot", "scarlet_centurion" }, count = { 2, 2 }, scale = 0.8 },
        { boss = "high_inquisitor_fairbanks", adds = { "scarlet_abbot" }, scale = 0.8, bossScale = 0.85 },
      },
      rewards = { floorXp = 160, bossXp = 240, firstClearXp = 260, floorGold = 62, bossGold = 175, firstClearGold = 420 } },
    { main = true },
  },
  floors = {
    { pool = { "scarlet_centurion", "scarlet_wizard", "scarlet_chaplain_cathedral" }, count = { 2, 2 }, scale = 0.85 },
    { elite = "scarlet_champion", pool = { "scarlet_abbot", "scarlet_centurion" }, count = { 1, 1 }, scale = 0.88 },
    { pool = { "scarlet_wizard", "scarlet_abbot", "scarlet_chaplain_cathedral" }, count = { 2, 2 }, scale = 0.9 },
    { pool = { "scarlet_centurion", "scarlet_wizard", "scarlet_abbot" }, count = { 2, 3 }, scale = 0.9 },
    -- The two-phase fight: Whitemane waits at the altar until Mograine falls, then raises him (scarlet_resurrection).
    { boss = "scarlet_commander_mograine", waiting = { "high_inquisitor_whitemane" } },
  },
  unlock = "razorfen_downs", -- #85 ended the chain here; wave 9 links #86's Razorfen Downs after the Cathedral
  rewards = { floorXp = 410, bossXp = 770, firstClearXp = 1500, floorGold = 95, bossGold = 360, firstClearGold = 1200,
    trophy = "mograines_might", trophy2 = "whitemanes_chapeau" },
  medals = {
    cleared = { gold = 400 },
    swift = { turns = 16, gold = 550 }, -- the same at L36
    restricted = { rule = "oneFamily", text = "One family only (helper included)", gold = 550 },
  },
  art = { background = "scarlet_cathedral", icon = I .. "Achievement_ChallengeMode_ScarletMonastery_Platinum" },
  heroic = {
    -- Scarlet Zeal doubled (`zealous`, Combat.zealMult).
    modifier = { key = "zealous", name = "Fervent Zeal", per = 0.3,
      text = "Zeal burns hotter: Scarlet enemies hit 30% harder for each other one standing." },
    recommended = 37, hpMult = 1.05, atkMult = 1.0, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1200 },
  },
}
