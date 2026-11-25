local ADDON, ns = ...
-- Wailing Caverns (#76): a stage dungeon inserted into the chain between Shadowfang Keep and Blackfathom Deeps. Pure
-- data. This file holds the whole dungeon: its entry in ns.Dungeons (floors, stages, rewards, medals, Heroic), its enemy
-- actions and enemies, the recruit and its trophy evolution. Content/Dungeons.lua only puts it in ns.DungeonOrder and
-- points Shadowfang's `unlock` at it. Loaded after Content/ZonesB.lua and before Content/Events.lua.
--
-- Place: Classic's mobs are 15 to 22 (docs/research/pad_progression.md 4.4, which suggested about 14 to 15). Issue #76
-- puts it after Shadowfang Keep (18) and before Blackfathom Deeps (22), so it is recommended at 20 and tuned against
-- evolved leaders with a helper, like its neighbours (`hard`).
--
-- Displays: every enemy has its own row in tools/extract/dungeon_assets.json, its NPC's Classic ModelId1, verified by
-- tools/extract/build_assets.py. New meshes: raptor, threshadon (known from Old Serra'kis), crocodile, serpent, bogbeast,
-- wind serpent, faerie dragon, thunder lizard, sea turtle (known from Ghamoo-ra) and the night elf HD humanoids. The
-- Druids of the Fang and the four Fanglords are HD humanoids (a client check).
-- Colours: an enemy's colour follows its Classic spells (the EventAI casts in the dump, read against spell_template's
-- school): Lightning Bolt, Thunderclap, Chained Bolt, Localized Toxin, Toxic Spit and Wild Regeneration are Nature, Sleep,
-- Druid Slumber, Terrify and Naralex's Nightmare are Shadow. Beasts with only physical attacks take their kind's colour:
-- the raptors Fire, the crocolisk and the turtle Frost (water beasts, like the murlocs). The faerie dragon is Holy (its
-- school is Arcane, which we do not have). Where a druid casts both schools it takes the one that spreads the stage.
--
-- The snake forms (#76's "transform" telegraph): below half HP a Druid of the Fang (Lord Cobrahn at 30%) turns its next
-- intent into Serpent Form, with a countdown like any telegraph. When it lands the druid becomes a serpent: its model
-- changes, its ATK rises and it bites with poison (enemy action `transform`, Combat.enemyAct; `forms` below).
--
-- Naralex's Awakening: the last floor (Mutanus the Devourer) carries `song`. The Disciple of Naralex sings while you
-- fight; every move the team ends at or above half HP brings Naralex one turn closer to waking (a move below half: the
-- song falters and the count holds). When the count reaches 0 Naralex wakes and banishes every enemy left on the floor,
-- which wins the run. Killing Mutanus first wins it too (Game.submitMove, Run.spawnFloor; docs/DESIGN.md).
--
-- Recruit (2 stars, Nature like the enemy it drops from, 15%): the Druid of the Fang. Bosses recruit nothing. The trophy,
-- the Glowing Shard from Mutanus, evolves it into the Fanglord. Its leader skill is scoped to Nature humanoids and beasts,
-- so every lead and helper pair stays at x10 or under before the x8 cap (tests/balance_test.lua).

local I = "Interface\\Icons\\"

------------------------------------------------------------------------ the trophy

ns.Items.glowing_shard = { key = "glowing_shard", name = "Glowing Shard", kind = "trophy", dungeon = "wailing_caverns",
  icon = I .. "INV_Enchant_ShardGlowingLarge",
  flavor = "A shard of the Nightmare that Mutanus kept. A Druid of the Fang who holds it remembers what the Fang was for." }

------------------------------------------------------------------------ enemy actions

local actions = {
  -- The Druids of the Fang and the Fanglords
  fang_lightning = { action = "attack", name = "Lightning Bolt", mult = 1.3, icon = I .. "Spell_Nature_Lightning" },
  druid_slumber = { action = "bind", name = "Druid Slumber", turns = 2, icon = I .. "Spell_Nature_Sleep" },
  fang_healing_touch = { action = "heal", name = "Healing Touch", pct = 0.15, icon = I .. "Spell_Nature_HealingTouch" },
  -- The telegraph: a 2-turn countdown, then the druid is a serpent (`forms.serpent`).
  serpent_form = { action = "transform", name = "Serpent Form", form = "serpent", atkMult = 1.3, cd = 2,
    icon = I .. "Ability_Hunter_SnakeTrap" },
  serpent_bite = { action = "attack", name = "Serpent Bite", mult = 1.4, icon = I .. "Ability_Hunter_Pet_WindSerpent" },
  serpent_venom = { action = "poison", name = "Venom", mult = 0.4, turns = 3, icon = I .. "Ability_Creature_Poison_05" },
  fang_sleep = { action = "bind", name = "Sleep", n = 2, turns = 1, icon = I .. "Spell_Nature_Sleep" },
  thorns_aura = { action = "shield", name = "Thorns Aura", reduce = 0.4, turns = 2, icon = I .. "Spell_Nature_Thorns" },
  fang_thunderclap = { action = "atkDown", name = "Thunderclap", reduce = 0.25, turns = 2, icon = I .. "Spell_Nature_ThunderClap" },
  -- The deviate beasts
  fatal_bite = { action = "attack", name = "Fatal Bite", mult = 1.5, icon = I .. "Ability_Druid_FerociousBite" },
  raptor_thrash = { action = "attack", name = "Thrash", mult = 0.55, hits = 3, icon = I .. "Ability_Hunter_RaptorStrike" },
  tendon_rip = { action = "haste", name = "Tendon Rip", seconds = 1, turns = 2, icon = I .. "Ability_CriticalStrike" },
  localized_toxin = { action = "poison", name = "Localized Toxin", mult = 0.35, turns = 3, icon = I .. "Spell_Nature_CorrosiveBreath" },
  toxic_spit = { action = "poison", name = "Toxic Spit", mult = 0.4, turns = 2, icon = I .. "Ability_Creature_Poison_02" },
  wild_regeneration = { action = "heal", name = "Wild Regeneration", pct = 0.2, icon = I .. "Spell_Nature_Rejuvenation" },
  shambler_slam = { action = "attack", name = "Slam", mult = 1.3, icon = I .. "Ability_Warrior_PunishingBlow" },
  dreadfang_terrify = { action = "bind", name = "Terrify", turns = 1, icon = I .. "Spell_Shadow_PsychicScream" },
  faerie_blast = { action = "attack", name = "Arcane Blast", mult = 1.3, icon = I .. "Spell_Nature_WispSplode" },
  faerie_fire_fang = { action = "rcvDown", name = "Faerie Fire", reduce = 0.25, turns = 2, icon = I .. "Spell_Nature_FaerieFire" },
  -- The bosses
  kresh_snap = { action = "attack", name = "Snap", mult = 1.3, icon = I .. "Ability_Hunter_Pet_Turtle" },
  chained_bolt = { action = "attack", name = "Chained Bolt", mult = 0.7, hits = 2, icon = I .. "Spell_Nature_ChainLightning" },
  -- Verdan's vines grab the board: three orbs locked until matched.
  grasping_vines = { action = "lock", name = "Grasping Vines", n = 3, icon = I .. "Spell_Nature_StrangleVines" },
  verdan_crush = { action = "attack", name = "Crush", mult = 1.4, icon = I .. "Spell_Nature_Earthquake" },
  thundercrack = { action = "attack", name = "Thundercrack", mult = 1.3, icon = I .. "Spell_Nature_ThunderClap" },
  naralex_nightmare = { action = "bind", name = "Naralex's Nightmare", n = 2, turns = 1, icon = I .. "Spell_Shadow_DeathCoil" },
  mutanus_terrify = { action = "leaderSwap", name = "Terrify", turns = 2, icon = I .. "Spell_Shadow_PsychicScream" },
  -- Mutanus's telegraphed hit, like Taragaman's Fire Nova: a long countdown, then the whole team.
  devour = { action = "attack", name = "Devour", mult = 2.2, cd = 3, icon = I .. "Ability_Druid_FerociousBite" },
  -- Heroic only (heroic.hazards)
  venom_spit = { action = "poisonOrbs", name = "Venom Spit", n = 3, icon = I .. "Ability_Creature_Poison_02" },
  nightmare_mist = { action = "clouds", name = "Nightmare Mist", w = 3, h = 2, turns = 2, icon = I .. "Spell_Shadow_DeathCoil" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies

-- A druid's serpent form (`transform`): the pattern it cycles once it has turned, and the display it wears.
local function serpent(asset, pattern)
  return { serpent = { asset = asset, pattern = pattern } }
end

local enemies = {
  ---------------------------------------------------------------- the deviate beasts
  deviate_stalker = { name = "Deviate Stalker", short = "Stalker", family = "beast", attr = "fire", hp = 7280, atk = 1026, def = 15, cd = 2,
    pattern = { "fatal_bite", "bite" },
    asset = "deviate_stalker", icon = I .. "Ability_Hunter_Pet_Raptor",
    flavor = "A raptor the caverns' water has changed. It hunts by sound now." },
  deviate_ravager = { name = "Deviate Ravager", short = "Ravager", family = "beast", attr = "fire", hp = 7840, atk = 972, def = 20, cd = 2,
    pattern = { "raptor_thrash", "bite" },
    asset = "deviate_ravager", icon = I .. "Ability_Hunter_RaptorStrike",
    flavor = "Bigger than the raptors outside, and angrier about everything." },
  deviate_lurker = { name = "Deviate Lurker", short = "Lurker", family = "beast", attr = "frost", hp = 6000, atk = 700, def = 20, cd = 2,
    pattern = { "bite", "maul" },
    asset = "deviate_lurker", icon = I .. "INV_Misc_MonsterScales_15",
    flavor = "Waits under the green water until something wades in." },
  deviate_crocolisk = { name = "Deviate Crocolisk", short = "Crocolisk", family = "beast", attr = "frost", hp = 8120, atk = 999, def = 25, cd = 2,
    pattern = { "tendon_rip", "bite", "bite" },
    asset = "deviate_crocolisk", icon = I .. "INV_CrocoliskMount_Blue",
    flavor = "Goes for the legs, so you cannot get away from the rest of it." },
  deviate_viper = { name = "Deviate Viper", short = "Viper", family = "beast", attr = "nature", hp = 6720, atk = 945, def = 10, cd = 2,
    pattern = { "localized_toxin", "bite" },
    asset = "deviate_viper", icon = I .. "Ability_Creature_Poison_05",
    flavor = "Its bite numbs the leg first, then the rest of the day." },
  deviate_shambler = { name = "Deviate Shambler", short = "Shambler", family = "elemental", attr = "nature", hp = 8960, atk = 918, def = 20, cd = 2,
    pattern = { "shambler_slam", "bite" },
    thresholds = { { below = 0.5, action = "wild_regeneration" } },
    asset = "deviate_shambler", icon = I .. "Spell_Nature_ResistNature",
    flavor = "A heap of moss that walks. Cut it and it grows back." },
  deviate_dreadfang = { name = "Deviate Dreadfang", short = "Dreadfang", family = "beast", attr = "shadow", hp = 7560, atk = 1026, def = 15, cd = 2,
    pattern = { "dreadfang_terrify", "bite", "bite" },
    asset = "deviate_dreadfang", icon = I .. "Ability_Hunter_Pet_WindSerpent",
    flavor = "A wind serpent that screams. Grown trolls have run from it." },
  deviate_venomwing = { name = "Deviate Venomwing", short = "Venomwing", family = "beast", attr = "nature", hp = 7000, atk = 972, def = 10, cd = 2,
    pattern = { "toxic_spit", "bite" },
    asset = "deviate_venomwing", icon = I .. "Ability_Creature_Poison_02",
    flavor = "Spits from the ceiling. Look up, then step aside." },
  deviate_faerie_dragon = { name = "Deviate Faerie Dragon", short = "Faerie Dragon", family = "dragonkin", attr = "holy",
    hp = 9200, atk = 760, def = 20, cd = 2, elite = true,
    pattern = { "faerie_blast", "faerie_fire_fang", "faerie_blast" },
    asset = "deviate_faerie_dragon", icon = I .. "INV_BabyFaerieDragon",
    flavor = "Small, bright and rare. It blinks out of sight between spells." },

  ---------------------------------------------------------------- the Druids of the Fang
  druid_of_the_fang = { name = "Druid of the Fang", short = "Fang Druid", family = "humanoid", attr = "nature",
    hp = 7420, atk = 945, def = 15, cd = 2,
    pattern = { "fang_lightning", "druid_slumber", "fang_lightning", "fang_healing_touch" },
    thresholds = { { below = 0.5, action = "serpent_form" } },
    forms = serpent("fang_serpent", { "serpent_bite", "serpent_venom" }),
    recruit = "druid_of_the_fang", dropRate = 0.15,
    asset = "druid_of_the_fang", icon = I .. "Spell_Nature_Rejuvenation",
    flavor = "Came to heal the land with Naralex. The dream went bad, and so did he." },
  lady_anacondra = { name = "Lady Anacondra", short = "Anacondra", family = "humanoid", attr = "shadow",
    hp = 13500, atk = 760, def = 25, cd = 1, boss = true,
    pattern = { "thorns_aura", "fang_lightning", "fang_sleep", "fang_lightning" },
    thresholds = { { below = 0.5, action = "fang_healing_touch" } },
    asset = "lady_anacondra", icon = I .. "Spell_Nature_Thorns",
    flavor = "The first of the Fanglords. Her thorns cut whoever strikes her." },
  lord_cobrahn = { name = "Lord Cobrahn", short = "Cobrahn", family = "humanoid", attr = "nature",
    hp = 16000, atk = 780, def = 25, cd = 1, boss = true,
    pattern = { "fang_lightning", "fang_healing_touch", "fang_lightning", "slash" },
    thresholds = { { below = 0.3, action = "serpent_form" } },
    forms = serpent("cobrahn_snake_form", { "serpent_bite", "serpent_venom", "serpent_bite" }),
    asset = "lord_cobrahn", icon = I .. "Ability_Druid_Lacerate",
    flavor = "Prefers his serpent form. He says it is the honest one." },
  lord_pythas = { name = "Lord Pythas", short = "Pythas", family = "humanoid", attr = "nature",
    hp = 15000, atk = 760, def = 25, cd = 1, boss = true,
    pattern = { "fang_thunderclap", "fang_lightning", "fang_sleep", "fang_lightning" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "lord_pythas", icon = I .. "Spell_Nature_CallStorm",
    flavor = "Calls thunder down on the caverns. The walls still shake from it." },
  lord_serpentis = { name = "Lord Serpentis", short = "Serpentis", family = "humanoid", attr = "shadow",
    hp = 24500, atk = 1080, def = 30, cd = 1, boss = true,
    pattern = { "fang_sleep", "fang_lightning", "fang_healing_touch", "fang_lightning" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "lord_serpentis", icon = I .. "Spell_Nature_InsectSwarm",
    flavor = "Dreams of serpents all day. Nobody has told him the dream went wrong." },

  ---------------------------------------------------------------- the other bosses
  kresh = { name = "Kresh", family = "beast", attr = "frost", hp = 9500, atk = 720, def = 40, cd = 2, elite = true,
    pattern = { "kresh_snap", "hide_up", "kresh_snap" },
    asset = "kresh", icon = I .. "INV_Misc_MonsterScales_11",
    flavor = "A turtle as old as the caverns. It does not hurry, and it does not let go." },
  skum = { name = "Skum", family = "beast", attr = "nature", hp = 10500, atk = 760, def = 30, cd = 2, elite = true,
    pattern = { "chained_bolt", "bite", "chained_bolt" },
    asset = "skum", icon = I .. "INV_ThunderLizardPrimal_Green",
    flavor = "A thunder lizard that swims. The lightning comes with it." },
  verdan_the_everliving = { name = "Verdan the Everliving", short = "Verdan", family = "elemental", attr = "nature",
    hp = 14280, atk = 996, def = 30, cd = 1, boss = true,
    pattern = { "grasping_vines", "verdan_crush", "verdan_crush" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "verdan_the_everliving", icon = I .. "INV_Misc_Root_01",
    flavor = "The caverns' moss grown into a giant. Its vines hold whatever they touch." },
  mutanus_the_devourer = { name = "Mutanus the Devourer", short = "Mutanus", family = "murloc", attr = "shadow",
    hp = 48720, atk = 1117, def = 40, cd = 1, boss = true,
    pattern = { "thundercrack", "naralex_nightmare", "devour", "thundercrack" },
    thresholds = { { below = 0.5, action = "mutanus_terrify" } },
    asset = "mutanus_the_devourer", icon = I .. "Achievement_Boss_Mutanus_the_Devourer",
    flavor = "The Nightmare's own creature. It feeds on Naralex's bad dreams." },
}
for key, e in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  e.key = key
  ns.Enemies[key] = e
end

------------------------------------------------------------------------ actives and leader skills

local actives = {
  -- The Druid of the Fang's Healing Touch: a heal and a cure, the answer to the caverns' poison.
  fang_mending = { name = "Healing Touch", cd = 6, icon = I .. "Spell_Nature_HealingTouch",
    effects = { { kind = "healPct", pct = 0.25 }, { kind = "cure" } } },
  -- The Fanglord's own serpent form: Nature hits harder for two turns, with Shadow to match.
  serpent_aspect = { name = "Serpent Aspect", cd = 7, icon = I .. "Ability_Hunter_SnakeTrap",
    effects = { { kind = "buff", attr = "nature", atkMult = 1.5, turns = 2 }, { kind = "spawn", type = "shadow", n = 3 } } },
}
local leaders = {
  -- Nature members: HP x1.2, ATK x1.5.
  fang_rites = { name = "Fang Rites",
    effects = { { kind = "stat", attr = "nature", hp = 1.2, atk = 1.5 } } },
  -- Nature members: HP x1.3. Nature humanoids and beasts (the Fang and its deviate beasts): ATK x2, x3 at 2 or more
  -- separate Nature combos. The family scope keeps every lead and helper pair at x10 or under before the x8 cap (with
  -- Lord of the Pack, a Nature worgen leader, it would have reached x12).
  lords_of_the_fang = { name = "Lords of the Fang",
    effects = { { kind = "stat", attr = "nature", hp = 1.3 },
                { kind = "multiCombo", attr = "nature", n = 2, forAttr = "nature", families = { "humanoid", "beast" },
                  base = 2, atk = 3 } } },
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
  -- The recruit: drops from the Druid of the Fang (15%), in the stages and on the main stage.
  druid_of_the_fang = { name = "Druid of the Fang", short = "Fang Druid", family = "humanoid", attr = "nature", sub = "shadow",
    rarity = 2, hp = { 160, 480 }, atk = { 56, 168 }, rcv = { 20, 60 },
    active = "fang_mending", leader = "fang_rites",
    awakenings = { "enhanced_nature", "resist_poison", "extend_time" },
    asset = "druid_of_the_fang", icon = I .. "Spell_Nature_Rejuvenation",
    flavor = "Woke from a bad dream in the caverns. Still talks to snakes, but nicely now." },
  -- The Druid of the Fang with the Glowing Shard (the Wailing Caverns trophy), on the display of Boahn, a Druid of the
  -- Fang of the Barrens.
  fanglord = { name = "Fanglord", family = "humanoid", attr = "nature", sub = "shadow", rarity = 3,
    hp = { 220, 660 }, atk = { 90, 272 }, rcv = { 20, 60 },
    active = "serpent_aspect", leader = "lords_of_the_fang",
    awakenings = { "enhanced_nature", "enhanced_shadow", "resist_poison", "extend_time" },
    asset = "boahn", icon = I .. "Ability_Druid_Dreamstate",
    flavor = "Held the Nightmare's shard and did not flinch. The Fang follows him now." },
}
for key, c in pairs(creatures) do
  assert(not ns.Creatures[key], "duplicate creature " .. key)
  c.key = key
  c.maxLevel = ns.RarityCap[c.rarity] or 20
  ns.Creatures[key] = c
end
ns.Creatures.druid_of_the_fang.evolvesTo, ns.Creatures.druid_of_the_fang.evolveItem = "fanglord", "glowing_shard"
ns.Creatures.druid_of_the_fang.evolveGold = 1200
ns.Creatures.fanglord.evolvedFrom = "druid_of_the_fang"

------------------------------------------------------------------------ the dungeon

-- The Wailing Caverns: the Druids of the Fang and their deviate beasts in the caves under the Barrens. Four Fanglords:
-- Lady Anacondra, Lord Pythas and Lord Cobrahn end the three lead-up stages, Lord Serpentis waits on the main stage
-- with Verdan the Everliving, and Mutanus the Devourer ends it while the Disciple of Naralex sings. Kresh and Skum are
-- the stages' elites, the rare Deviate Faerie Dragon the third's.
-- XP: #83 lifted the trim it started with (DESIGN.md "Wailing Caverns"): with the long game's curve a repeat pays between
-- Shadowfang Keep's and Blackfathom Deeps'.
local dungeon = {
  name = "Wailing Caverns", zone = "The Barrens", order = 6, recommended = 20, hard = true,
  blurb = "The Druids of the Fang, their deviate beasts, and Naralex asleep in a bad dream.",
  advice = "Druids turn into serpents below half HP. On the last floor, keep your HP at half or more and the song wakes Naralex.",
  prep = "Poison is everywhere here: bring a cure, or a Druid of the Fang.",
  floors = {
    { pool = { "deviate_stalker", "deviate_viper", "druid_of_the_fang" }, count = { 2, 2 }, scale = 0.8 },
    { boss = "verdan_the_everliving", adds = { "deviate_shambler" }, scale = 0.8 },
    { pool = { "deviate_dreadfang", "deviate_venomwing", "druid_of_the_fang", "deviate_ravager" }, count = { 2, 2 }, scale = 0.85 },
    { boss = "lord_serpentis", adds = { "deviate_crocolisk" }, scale = 0.85 },
    -- Naralex's Awakening: `song` (Run.spawnFloor, Game.submitMove).
    { boss = "mutanus_the_devourer", song = { turns = 6, below = 0.5 } },
  },
  stages = {
    { key = "cavern_mouth", name = "The Cavern Mouth", recommended = 18,
      blurb = "Raptors at the entrance, Kresh in the stream and Lady Anacondra.",
      floors = {
        { pool = { "deviate_stalker", "druid_of_the_fang" }, count = { 2, 2 }, scale = 0.65 },
        { elite = "kresh", pool = { "deviate_stalker", "deviate_lurker" }, count = { 1, 1 }, scale = 0.65 },
        { boss = "lady_anacondra", adds = { "druid_of_the_fang" }, scale = 0.65 },
      },
      rewards = { floorXp = 60, bossXp = 90, firstClearXp = 120, floorGold = 40, bossGold = 110, firstClearGold = 280 } },
    { key = "serpent_pools", name = "The Serpent Pools", recommended = 19,
      blurb = "Crocolisks in the green water, Skum below and Lord Pythas.",
      floors = {
        { pool = { "deviate_crocolisk", "deviate_viper" }, count = { 2, 2 }, scale = 0.7 },
        { elite = "skum", pool = { "deviate_lurker", "deviate_viper" }, count = { 1, 1 }, scale = 0.7 },
        { boss = "lord_pythas", adds = { "deviate_viper" }, scale = 0.7 },
      },
      rewards = { floorXp = 62, bossXp = 95, firstClearXp = 125, floorGold = 42, bossGold = 115, firstClearGold = 290 } },
    { key = "fanglords_den", name = "The Fanglords' Den", recommended = 19,
      blurb = "Druids at their rites, a faerie dragon and Lord Cobrahn.",
      floors = {
        { pool = { "druid_of_the_fang", "deviate_ravager" }, count = { 2, 2 }, scale = 0.7 },
        { elite = "deviate_faerie_dragon", pool = { "druid_of_the_fang", "deviate_shambler" }, count = { 1, 1 }, scale = 0.7 },
        { boss = "lord_cobrahn", adds = { "deviate_dreadfang" }, scale = 0.7 },
      },
      rewards = { floorXp = 65, bossXp = 100, firstClearXp = 130, floorGold = 44, bossGold = 120, firstClearGold = 300 } },
    { main = true },
  },
  unlock = "blackfathom",
  rewards = { floorXp = 190, bossXp = 330, firstClearXp = 600, floorGold = 60, bossGold = 220, firstClearGold = 775,
              trophy = "glowing_shard" },
  medals = {
    cleared = { gold = 225 },
    swift = { turns = 14, gold = 375 }, -- the pooled p25 (sim.lua 30 160 medals)
    restricted = { rule = "noHealers", text = "No healers: no creature whose active heals (helper included)", gold = 375 },
  },
  art = { background = "wailing_caverns", icon = I .. "Achievement_Boss_Mutanus_the_Devourer" },
  heroic = {
    -- The Deadmines' fog rule (Combat.moveTime) as the Nightmare's mist: one second less for every move.
    modifier = { key = "fog", hint = "nightmare", name = "Waking Nightmare", seconds = 1, combos = 1,
      text = "The Nightmare's mist clouds your mind: every move has 1 second less." },
    -- x1.2 / x1.15 put the evolved leaders at 77 / 60 / 47 at L22 (bash tools/sim/par.sh 30 160 "wailing_caverns heroic");
    -- at x1 / x1 they won 87 / 80 / 77, at x1.3 / x1.2 67 / 43 / 40. #83: 2-stars grow past 20 now, which took x1.2 / x1.15
    -- to 83 / 77 / 63; x1.3 / x1.25 gave 67 / 43 / 37, so x1.25 / x1.2.
    recommended = 22,
    hpMult = 1.25, atkMult = 1.2, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    -- The Venomwing spits Poison orbs; Lord Serpentis opens in a cloud of the Nightmare's mist.
    hazards = { deviate_venomwing = { "venom_spit" }, lord_serpentis = { "nightmare_mist" } },
    medal = { gold = 775 },
  },
}

assert(not ns.Dungeons.wailing_caverns, "duplicate dungeon wailing_caverns")
dungeon.key = "wailing_caverns"
ns.Dungeons.wailing_caverns = dungeon
