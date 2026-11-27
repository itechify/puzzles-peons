local ADDON, ns = ...
-- Seasonal holiday events (#73): Hallow's End, the Feast of Winter Veil and the Lunar Festival. Pure data, on the
-- contract in Core/Events.lua (kind = "event", outside ns.DungeonOrder and outside the zones). Each event is a three-stage
-- dungeon (#64): two lead-up stages and a last stage with the event's boss, who brings the event's limited recruit (100%
-- on the first win, then the usual repeat chance). Every display is the Classic NPC's own, verified by
-- tools/extract/build_assets.py. The Headless Horseman has no creature display in this client (his model file is there,
-- but no model-data row points at it, like the Treasure Goblin's), so the Wickerman Guardian holds Hallow's End.
--
-- One set of enemy numbers serves the three stages: each floor's `scale` and `bossScale` set a stage's level, as the daily
-- tiers do (Content/Dungeons.lua): level 9 (the Deadmines' first stage), 14 (Shadowfang's Courtyard) and 20 (the
-- Forgotten Pool). The windows are WoW's own dates (DESIGN "Seasonal events").
local I = "Interface\\Icons\\"

ns.EventOrder = { "hallows_end", "winter_veil", "lunar_festival" }

ns.EventDefs = {
  hallows_end = {
    title = "Hallow's End", dungeon = "event_hallows_end", window = { from = { 10, 18 }, to = { 11, 1 } },
    icon = I .. "INV_Holiday_HearthstoneHallowsEnd", emblem = I .. "Achievement_Halloween_Cat_01",
    colors = { main = { 0.96, 0.52, 0.12 }, accent = { 0.55, 0.32, 0.78 }, glow = { 1.0, 0.62, 0.2 } },
    blurb = "Brill lights the Wickerman, and the dead of Tirisfal come to watch it burn.",
    prize = "Treat bags",
    recruit = "shrieking_banshee",
    gift = { name = "Treat Bag", icon = I .. "INV_Misc_Bag_28_Halloween",
      line = "Every win: a Treat Bag of gold, an essence or an Idol.",
      rolls = { { w = 5, gold = 120 }, { w = 2, item = "essence" }, { w = 1, item = "idol_of_awakening" } } },
  },
  winter_veil = {
    title = "Feast of Winter Veil", short = "Winter Veil", dungeon = "event_winter_veil",
    window = { from = { 12, 16 }, to = { 1, 2 } },
    icon = I .. "INV_Holiday_HearthstoneWinterveil", emblem = I .. "Achievement_WorldEvent_Merrymaker",
    colors = { main = { 0.86, 0.16, 0.14 }, accent = { 0.18, 0.62, 0.28 }, glow = { 1.0, 0.9, 0.55 } },
    blurb = "The Abominable Greench has stolen Metzen and the presents. Get them back before the feast.",
    prize = "Presents",
    recruit = "metzen_the_reindeer",
    gift = { name = "Gaily Wrapped Present", icon = I .. "INV_Holiday_Christmas_Present_01",
      line = "Every win: a present of gold, an essence or an Idol.",
      -- #80: an Idol on 1 present in 8, like Hallow's End's bags (2 in 8 before, better than any dungeon's 15% a run).
      rolls = { { w = 3, gold = 200 }, { w = 4, item = "essence" }, { w = 1, item = "idol_of_awakening" } } },
  },
  lunar_festival = {
    title = "Lunar Festival", dungeon = "event_lunar_festival", window = { lunar = true, before = 1, after = 13 },
    icon = I .. "INV_Holiday_HearthstoneLunarFestival", emblem = I .. "Achievement_WorldEvent_Lunar",
    colors = { main = { 0.86, 0.14, 0.12 }, accent = { 0.98, 0.78, 0.26 }, glow = { 1.0, 0.82, 0.36 } },
    blurb = "The elders gather in Moonglade, and Omen rises from Lake Elune'ara.",
    prize = "Elder coins",
    recruit = "elder_stormbrow",
    gift = { name = "Elder coins", icon = I .. "INV_Misc_ElvenCoins", perFloor = 40,
      line = "The elders pay 40 gold in coins for every floor you clear." },
  },
}
for key, e in pairs(ns.EventDefs) do e.key = key end

------------------------------------------------------------------------ enemy actions

local actions = {
  -- Hallow's End
  bone_slash = { action = "attack", name = "Rusty Blade", mult = 1.1, icon = I .. "INV_Sword_04" },
  grave_bolt = { action = "attack", name = "Shadow Bolt", mult = 1.4, icon = I .. "Spell_Shadow_ShadowBolt" },
  rotting_claw = { action = "poison", name = "Festering Bite", mult = 0.4, turns = 3, icon = I .. "Spell_Shadow_AnimateDead" },
  banshee_shriek = { action = "atkDown", name = "Banshee Shriek", reduce = 0.25, turns = 2, icon = I .. "Spell_Shadow_DeathScream" },
  wicker_blaze = { action = "attack", name = "Burning Wicker", mult = 1.6, icon = I .. "Spell_Fire_Fireball02" },
  -- The Wickerman's telegraphed hit: the whole effigy goes up.
  wickerman_inferno = { action = "attack", name = "Wickerman Inferno", mult = 2.6, cd = 3, icon = I .. "Spell_Fire_SealOfFire" },
  -- Feast of Winter Veil
  snowball = { action = "attack", name = "Snowball", mult = 1.1, icon = I .. "INV_Ammo_Snowball" },
  frostbite = { action = "bind", name = "Frostbite", turns = 1, icon = I .. "Spell_Frost_FrostNova" },
  yeti_roar = { action = "atkDown", name = "Yeti Roar", reduce = 0.25, turns = 2, icon = I .. "Ability_Druid_DemoralizingRoar" },
  greench_stomp = { action = "attack", name = "Greench Stomp", mult = 1.5, icon = I .. "Ability_Warrior_Cleave" },
  -- The Greench wraps orbs up as stolen presents: they are locked until a match frees them.
  gift_wrap = { action = "lock", name = "Gift Wrap", n = 3, icon = I .. "INV_Holiday_Christmas_Wrapping_01" },
  frost_breath = { action = "attack", name = "Frost Breath", mult = 2.4, cd = 3, icon = I .. "Spell_Frost_FrostBolt02" },
  -- Lunar Festival
  moonfire = { action = "attack", name = "Moonfire", mult = 1.3, icon = I .. "Spell_Nature_StarFall" },
  wisp_light = { action = "heal", name = "Wisp Light", pct = 0.2, icon = I .. "Spell_Holy_ElunesGrace" },
  starfall = { action = "attack", name = "Starfall", mult = 0.6, hits = 3, icon = I .. "Spell_Arcane_Starfire" },
  -- Omen's telegraphed hit, then the cleave the elders warn about.
  omen_cleave = { action = "attack", name = "Cleave", mult = 1.5, icon = I .. "INV_Axe_03" },
  omen_starfall = { action = "attack", name = "Omen's Starfall", mult = 2.5, cd = 3, icon = I .. "Spell_Arcane_Starfire" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies
-- Base numbers at the daily tiers' scale; each stage's floors scale them.

local enemies = {
  -- Hallow's End: Agamand Mills, the Brill graveyard, the Wickerman.
  hallows_rattlecage = { name = "Rattlecage Skeleton", short = "Rattlecage", family = "undead", attr = "shadow",
    hp = 1500, atk = 285, def = 10, cd = 2, pattern = { "bone_slash", "bone_slash", "grave_bolt" },
    asset = "hallows_rattlecage", icon = I .. "INV_Misc_Bone_ElfSkull_01",
    flavor = "Still dressed for the harvest that never came in." },
  hallows_bonecaster = { name = "Darkeye Bonecaster", short = "Bonecaster", family = "undead", attr = "fire",
    hp = 1300, atk = 300, def = 5, cd = 2, pattern = { "grave_bolt", "wicker_blaze" },
    asset = "hallows_bonecaster", icon = I .. "Spell_Shadow_RaiseDead",
    flavor = "Lights the lanterns along the mill road with bone fire." },
  hallows_devlin = { name = "Devlin Agamand", short = "Devlin", family = "undead", attr = "shadow", hp = 3800, atk = 350,
    def = 25, cd = 2, boss = true, pattern = { "grave_bolt", "bone_slash", "banshee_shriek" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "hallows_devlin", icon = I .. "INV_Misc_Bone_DwarfSkull_01",
    flavor = "The Agamands never left the family mill. Devlin never left the cellar." },
  hallows_zombie = { name = "Blighted Zombie", short = "Zombie", family = "undead", attr = "nature",
    hp = 1650, atk = 280, def = 15, cd = 2, pattern = { "rotting_claw", "bone_slash" },
    asset = "hallows_zombie", icon = I .. "INV_Misc_Head_Undead_02",
    flavor = "Came for the bonfire. Stayed for the candy." },
  hallows_wraith = { name = "Illusory Wraith", short = "Wraith", family = "undead", attr = "frost",
    hp = 1250, atk = 310, def = 5, cd = 2, pattern = { "bite", "banshee_shriek" },
    asset = "hallows_wraith", icon = I .. "INV_Misc_Pelt_Wolf_Ruin_01",
    flavor = "A ghost wolf that howls only on Hallow's End." },
  hallows_bayne = { name = "Bayne", family = "beast", attr = "shadow", hp = 3900, atk = 360, def = 20, cd = 2, boss = true,
    pattern = { "bite", "rotting_claw", "maul" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "hallows_bayne", icon = I .. "INV_Misc_Pelt_Wolf_Ruin_02",
    flavor = "Guards the Brill graveyard and digs up whatever he likes." },
  hallows_pirate = { name = "Undead Reveler", short = "Reveler", family = "undead", attr = "fire",
    hp = 1450, atk = 295, def = 10, cd = 2, pattern = { "bone_slash", "wicker_blaze" },
    asset = "hallows_pirate", icon = I .. "Achievement_Halloween_Smiley_01",
    flavor = "Wears a pirate costume to the Wickerman every year. Nobody has told him." },
  shrieking_banshee = { name = "Shrieking Banshee", short = "Banshee", family = "undead", attr = "shadow",
    hp = 1350, atk = 300, def = 5, cd = 2, pattern = { "banshee_shriek", "grave_bolt" },
    asset = "shrieking_banshee", icon = I .. "Achievement_Halloween_Witch_01",
    flavor = "Her shriek carries all the way to the Undercity gates." },
  wickerman_guardian = { name = "Wickerman Guardian", short = "Wickerman", family = "undead", attr = "shadow",
    hp = 4200, atk = 380, def = 30, cd = 2, boss = true, recruit = "shrieking_banshee",
    pattern = { "wicker_blaze", "banshee_shriek", "wickerman_inferno" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "wickerman_guardian", icon = I .. "INV_Holiday_HearthstoneHallowsEnd",
    flavor = "Stitched together to guard the Wickerman. The banshee rides on his shoulder." },

  -- Feast of Winter Veil: the snowy road, the Alterac foothills, the Greench's lair.
  tiny_snowman = { name = "Tiny Snowman", short = "Snowman", family = "elemental", attr = "frost",
    hp = 1300, atk = 280, def = 10, cd = 2, pattern = { "snowball", "snowball", "frostbite" },
    asset = "tiny_snowman", icon = I .. "INV_Pet_Snowman",
    flavor = "Built by the Greench. It throws snowballs at anyone in a festive hat." },
  alterac_wolf = { name = "Alterac Wolf", short = "Wolf", family = "beast", attr = "frost", hp = 1550, atk = 300, def = 5,
    cd = 2, pattern = { "bite", "claw" }, asset = "alterac_wolf", icon = I .. "INV_Misc_Pelt_Wolf_02",
    flavor = "Follows the sleigh tracks for the scraps." },
  strange_snowman = { name = "Strange Snowman", family = "elemental", attr = "frost", hp = 3800, atk = 340, def = 25,
    cd = 2, boss = true, pattern = { "snowball", "frostbite", "snowball", "yeti_roar" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "strange_snowman", icon = I .. "INV_Ammo_Snowball",
    flavor = "Nobody built it. It was just there one morning, grinning." },
  mountain_yeti = { name = "Mountain Yeti", short = "Yeti", family = "beast", attr = "frost", hp = 1750, atk = 285,
    def = 15, cd = 2, pattern = { "maul", "claw" }, asset = "mountain_yeti", icon = I .. "INV_Misc_Pelt_Bear_03",
    flavor = "The Greench's cousin, and not on speaking terms." },
  feral_mountain_lion = { name = "Feral Mountain Lion", short = "Mountain Lion", family = "beast", attr = "nature",
    hp = 1400, atk = 310, def = 5, cd = 2, pattern = { "claw", "hamstring", "bite" },
    asset = "feral_mountain_lion", icon = I .. "Ability_Hunter_Pet_Cat",
    flavor = "Hunts the Alterac passes all winter." },
  alterac_yeti = { name = "Alterac Yeti", family = "beast", attr = "frost", hp = 4000, atk = 355, def = 25, cd = 2,
    boss = true, pattern = { "maul", "yeti_roar", "claw" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "alterac_yeti", icon = I .. "INV_YetiGreench2Pet",
    flavor = "Sits on the Greench's stolen sacks and growls at the carolers." },
  abominable_greench = { name = "The Abominable Greench", short = "Greench", family = "beast", attr = "frost",
    hp = 4300, atk = 375, def = 30, cd = 2, boss = true, recruit = "metzen_the_reindeer", preemptive = "gift_wrap",
    pattern = { "greench_stomp", "gift_wrap", "frost_breath" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "abominable_greench", icon = I .. "INV_Holiday_HearthstoneWinterveil",
    flavor = "Hates the feast, the songs and the presents. Mostly the songs." },

  -- Lunar Festival: Nighthaven, the barrow dens, Lake Elune'ara.
  young_moonkin = { name = "Young Moonkin", short = "Moonkin", family = "beast", attr = "nature",
    hp = 1450, atk = 285, def = 10, cd = 2, pattern = { "claw", "moonfire" },
    asset = "young_moonkin", icon = I .. "Ability_Druid_ForceOfNature",
    flavor = "Hoots at the fireworks. Then hoots at you." },
  lunar_wisp = { name = "Lunar Wisp", short = "Wisp", family = "elemental", attr = "holy",
    hp = 1150, atk = 260, def = 5, cd = 2, pattern = { "wisp_light", "moonfire" },
    asset = "lunar_wisp", icon = I .. "Spell_Holy_ElunesGrace",
    flavor = "A spark of moonlight that drifted away from the lake." },
  moonkin_oracle = { name = "Moonkin Oracle", short = "Oracle", family = "beast", attr = "holy", hp = 3700, atk = 340,
    def = 25, cd = 2, boss = true, pattern = { "moonfire", "wisp_light", "starfall" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "moonkin_oracle", icon = I .. "Spell_Nature_StarFall",
    flavor = "Reads the stars over Nighthaven. They say Omen is coming." },
  raging_moonkin = { name = "Raging Moonkin", short = "Moonkin", family = "beast", attr = "nature",
    hp = 1700, atk = 295, def = 15, cd = 2, pattern = { "maul", "moonfire" },
    asset = "raging_moonkin", icon = I .. "Ability_Druid_Starfall",
    flavor = "The fireworks woke it up. It is not happy about it." },
  minion_of_omen = { name = "Minion of Omen", short = "Minion", family = "beast", attr = "fire",
    hp = 1500, atk = 305, def = 10, cd = 2, pattern = { "bite", "claw", "bite" },
    asset = "minion_of_omen", icon = I .. "INV_Misc_Pelt_Wolf_01",
    flavor = "Runs ahead of Omen and snaps at the lanterns." },
  moonkin_elder = { name = "Moonkin Matriarch", short = "Matriarch", family = "beast", attr = "nature", hp = 3900,
    atk = 355, def = 25, cd = 2, boss = true, pattern = { "maul", "starfall", "moonfire" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "moonkin_elder", icon = I .. "Spell_Nature_ForceOfNature",
    flavor = "The oldest moonkin in the barrow dens, and the loudest." },
  omen = { name = "Omen", family = "beast", attr = "holy", hp = 4400, atk = 380, def = 30, cd = 2, boss = true,
    recruit = "elder_stormbrow", pattern = { "omen_cleave", "starfall", "omen_starfall" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "omen", icon = I .. "Achievement_WorldEvent_Lunar",
    flavor = "Woken every year by the fireworks. Every year the elders send him back to sleep." },
}
for key, enemy in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  ns.Enemies[key] = enemy
end

------------------------------------------------------------------------ the limited recruits

ns.Actives.wailing_lantern = { name = "Wailing Lantern", cd = 7, icon = I .. "Spell_Shadow_DeathScream",
  effects = { { kind = "spawn", type = "shadow", n = 5 }, { kind = "delay", turns = 1 } } }
ns.Leaders.hallows_dread = { name = "Hallow's Dread",
  effects = { { kind = "stat", family = "undead", hp = 1.3 }, { kind = "stat", attr = "shadow", atk = 2 } } }
ns.Actives.sleigh_bells = { name = "Sleigh Bells", cd = 6, icon = I .. "Achievement_WorldEvent_Reindeer",
  effects = { { kind = "spawn", type = "frost", n = 4 }, { kind = "moveTime", seconds = 1, turns = 2 } } }
ns.Leaders.winter_cheer = { name = "Winter Cheer",
  effects = { { kind = "stat", attr = "frost", hp = 1.3, atk = 1.8 } } }
ns.Actives.elders_blessing = { name = "Elder's Blessing", cd = 7, icon = I .. "INV_Misc_ElvenCoins",
  effects = { { kind = "heal", rcvMult = 3 }, { kind = "spawn", type = "holy", n = 3 } } }
ns.Leaders.lunar_reverence = { name = "Lunar Reverence",
  effects = { { kind = "stat", attr = "holy", hp = 1.25, atk = 1.9 } } }

local creatures = {
  -- `limited`: the event that brings it. Not in the draw pool or the contract list, and the Book lists it once seen.
  shrieking_banshee = { name = "Shrieking Banshee", short = "Banshee", family = "undead", attr = "shadow", sub = "frost",
    rarity = 3, limited = "hallows_end", hp = { 190, 570 }, atk = { 86, 258 }, rcv = { 16, 48 },
    active = "wailing_lantern", leader = "hallows_dread",
    awakenings = { "enhanced_shadow", "skill_boost", "extend_time", "atk_plus" },
    asset = "shrieking_banshee", icon = I .. "Achievement_Halloween_Witch_01",
    flavor = "Comes back every Hallow's End to shriek at the Wickerman. This year she shrieks for you." },
  metzen_the_reindeer = { name = "Metzen the Reindeer", short = "Metzen", family = "beast", attr = "frost", sub = "holy",
    rarity = 3, limited = "winter_veil", hp = { 230, 690 }, atk = { 72, 216 }, rcv = { 22, 66 },
    active = "sleigh_bells", leader = "winter_cheer",
    awakenings = { "enhanced_frost", "hp_plus", "extend_time", "rcv_plus" },
    asset = "metzen_reindeer", icon = I .. "Achievement_WorldEvent_Reindeer",
    flavor = "Rescued from the Greench, Greatfather Winter's reindeer is in no hurry to work." },
  elder_stormbrow = { name = "Elder Stormbrow", short = "Stormbrow", family = "dwarf", attr = "holy", sub = "nature",
    rarity = 3, limited = "lunar_festival", hp = { 210, 630 }, atk = { 78, 234 }, rcv = { 24, 72 },
    active = "elders_blessing", leader = "lunar_reverence",
    awakenings = { "enhanced_holy", "rcv_plus", "skill_boost", "hp_plus" },
    asset = "elder_stormbrow", icon = I .. "INV_Misc_ElvenCoins",
    flavor = "An elder of Goldshire, home again for the Lunar Festival. Pays in coins older than the kingdom." },
}
for key, creature in pairs(creatures) do
  creature.key, creature.maxLevel = key, ns.RarityCap[creature.rarity]
  ns.Creatures[key] = creature
end

------------------------------------------------------------------------ the dungeons

-- The three stages' scales (stats and boss stats), recommended levels and rewards. Event XP sits a little under the
-- daily tiers at the same levels; the yearly Candles, the gift and the recruit are what an event is for.
local STAGE = {
  { recommended = 9, scale = 1.3, bossScale = 1.2,
    rewards = { floorXp = 35, bossXp = 55, firstClearXp = 70, floorGold = 30, bossGold = 70, firstClearGold = 150 } },
  { recommended = 14, scale = 2.3, bossScale = 1.8,
    rewards = { floorXp = 55, bossXp = 85, firstClearXp = 110, floorGold = 38, bossGold = 95, firstClearGold = 220 } },
  { recommended = 20, scale = 3.3, bossScale = 2.5,
    rewards = { floorXp = 70, bossXp = 110, firstClearXp = 150, floorGold = 45, bossGold = 130, firstClearGold = 320 } },
}

-- #102: the Greater tier, the way the daily dungeons have Lesser and Greater (Core/Daily.lua). The same three stages, the
-- same enemies and the same layout as the Lesser tier above, scaled to the level-30-to-40 band (Gnomeregan to Zul'Farrak):
-- levels 30, 35 and 40. It opens with a Gnomeregan clear (ns.EventGates). Its XP and gold sit a little under the chain's
-- lead-up stages at the same levels. It pays no yearly Candles (the Lesser tier holds the year's 36), its gift is
-- GREATER_GIFT times the Lesser's gold, and the limited recruit won here joins at GREATER_RECRUIT_LEVEL.
local GREATER = {
  { recommended = 30, scale = 5.0, bossScale = 4.0,
    rewards = { floorXp = 115, bossXp = 175, firstClearXp = 190, floorGold = 48, bossGold = 135, firstClearGold = 340 } },
  { recommended = 35, scale = 7.0, bossScale = 5.6,
    rewards = { floorXp = 140, bossXp = 215, firstClearXp = 240, floorGold = 56, bossGold = 160, firstClearGold = 400 } },
  { recommended = 40, scale = 8.0, bossScale = 6.2,
    rewards = { floorXp = 165, bossXp = 250, firstClearXp = 420, floorGold = 68, bossGold = 205, firstClearGold = 500 } },
}
local GREATER_GIFT = 5
local GREATER_RECRUIT_LEVEL = 30
-- The clear that opens each tier (Core/Events.lua reads it): Westfall for the Lesser, as a Lesser daily; Gnomeregan
-- (recommended level 30) for the Greater.
ns.EventGates = { lesser = "westfall", greater = "gnomeregan" }

-- `numbers` (#102): the tier's stage table, STAGE (the Lesser) when nil.
local function stageFloors(i, pool, elite, boss, adds, numbers)
  local s = (numbers or STAGE)[i]
  local floors = {
    { pool = pool, count = { 2, 2 }, scale = s.scale },
    { pool = pool, count = { 2, 3 }, scale = s.scale },
  }
  -- An elite that is a stage boss elsewhere (boss numbers) takes the boss scale, so it hits like a mid boss, not a last one.
  if elite then
    local bossy = ns.Enemies[elite] and ns.Enemies[elite].boss
    floors[#floors + 1] = { elite = elite, pool = pool, count = { 1, 1 }, scale = bossy and s.bossScale or s.scale }
  end
  floors[#floors + 1] = { boss = boss, adds = adds, scale = s.scale, bossScale = s.bossScale }
  return floors
end

local LAYOUT = {
  hallows_end = {
    scenery = "hallows_end",
    stages = {
      { key = "agamand_mills", name = "Agamand Mills", blurb = "Skeletons work the old mill, and Devlin keeps the cellar.",
        pool = { "hallows_rattlecage", "hallows_bonecaster" }, boss = "hallows_devlin", adds = { "hallows_rattlecage" } },
      { key = "brill_graveyard", name = "Brill Graveyard", blurb = "The graves are open early this year.",
        pool = { "hallows_zombie", "hallows_wraith" }, boss = "hallows_bayne", adds = { "hallows_wraith" } },
      { name = "The Wickerman", blurb = "The effigy burns, and its guardian will not let it go out.",
        pool = { "hallows_pirate", "shrieking_banshee", "hallows_zombie" }, elite = "shrieking_banshee",
        boss = "wickerman_guardian", adds = { "shrieking_banshee" } },
    },
  },
  winter_veil = {
    scenery = "winter_veil",
    stages = {
      { key = "snowy_road", name = "The Snowy Road", blurb = "Snowmen nobody built line the road out of Ironforge.",
        pool = { "tiny_snowman", "alterac_wolf" }, boss = "strange_snowman", adds = { "tiny_snowman" } },
      { key = "alterac_foothills", name = "Alterac Foothills", blurb = "Yeti tracks, mountain lions and a trail of torn paper.",
        pool = { "mountain_yeti", "feral_mountain_lion" }, boss = "alterac_yeti", adds = { "mountain_yeti" } },
      { name = "The Greench's Lair", blurb = "A cave full of stolen presents, and Metzen tied up at the back.",
        pool = { "mountain_yeti", "tiny_snowman", "alterac_wolf" }, elite = "alterac_yeti",
        boss = "abominable_greench", adds = { "tiny_snowman" } },
    },
  },
  lunar_festival = {
    scenery = "lunar_festival",
    stages = {
      { key = "nighthaven", name = "Nighthaven", blurb = "Lanterns, fireworks and moonkin who want neither.",
        pool = { "young_moonkin", "lunar_wisp" }, boss = "moonkin_oracle", adds = { "lunar_wisp" } },
      { key = "barrow_dens", name = "The Barrow Dens", blurb = "The fireworks woke the moonkin in the hills.",
        pool = { "raging_moonkin", "minion_of_omen" }, boss = "moonkin_elder", adds = { "raging_moonkin" } },
      { name = "Lake Elune'ara", blurb = "Omen rises from the lake. The elders are counting on you.",
        pool = { "minion_of_omen", "raging_moonkin", "lunar_wisp" }, elite = "moonkin_elder",
        boss = "omen", adds = { "minion_of_omen" } },
    },
  },
}

-- #94: the builder is shared with Content/Events2.lua (six more holidays on the same three-stage layout and the same
-- enemy numbers). `layouts` = { [event key] = { scenery, stages = { { key, name, blurb, pool, elite, boss, adds }, ... } } };
-- an event whose dungeon is already built (or that has no layout here) is skipped, so each file builds only its own.
-- #102: each event gets two dungeons, its Lesser tier (spec.dungeon, as before) and its Greater tier (spec.dungeon ..
-- "_greater", `tier = "greater"`, lead-up stage keys ending "_greater"); spec.tiers = { lesser = key, greater = key }.
ns.EventKit = { STAGE = STAGE, GREATER = GREATER, stageFloors = stageFloors }

local function tierDungeon(spec, key, order, layout, numbers, dkey, tier)
  local stages = {}
  local suffix = tier == "greater" and "_greater" or ""
  for i, st in ipairs(layout.stages) do
    local s = numbers[i]
    if i < #layout.stages then
      stages[#stages + 1] = { key = st.key .. suffix, name = st.name, recommended = s.recommended, blurb = st.blurb,
        floors = stageFloors(i, st.pool, st.elite, st.boss, st.adds, numbers), rewards = s.rewards }
    else
      stages[#stages + 1] = { main = true, name = st.name }
    end
  end
  local last = layout.stages[#layout.stages]
  local d = {
    key = dkey, name = spec.title, zone = spec.title, kind = "event", event = key, order = order,
    recommended = numbers[#numbers].recommended, blurb = last.blurb, stages = stages,
    floors = stageFloors(#numbers, last.pool, last.elite, last.boss, last.adds, numbers), rewards = numbers[#numbers].rewards,
    art = { background = layout.scenery, icon = spec.icon },
  }
  if tier == "greater" then
    d.name, d.tier, d.giftMult, d.recruitLevel = spec.title .. ", Greater", "greater", GREATER_GIFT, GREATER_RECRUIT_LEVEL
  end
  return d
end

function ns.EventKit.build(layouts)
  for order, key in ipairs(ns.EventOrder) do
    local spec, layout = ns.EventDefs[key], layouts[key]
    if layout and not ns.Dungeons[spec.dungeon] then
      local greater = spec.dungeon .. "_greater"
      ns.Dungeons[spec.dungeon] = tierDungeon(spec, key, order, layout, STAGE, spec.dungeon, "lesser")
      ns.Dungeons[greater] = tierDungeon(spec, key, order, layout, GREATER, greater, "greater")
      spec.tiers = { lesser = spec.dungeon, greater = greater }
    end
  end
end
ns.EventKit.build(LAYOUT)
