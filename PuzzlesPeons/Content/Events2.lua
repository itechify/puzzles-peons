local ADDON, ns = ...
-- Six more holidays (#94) on #73's event framework (Core/Events.lua, Content/Events.lua): Love is in the Air, Noblegarden,
-- Children's Week, the Midsummer Fire Festival, Brewfest and Pilgrim's Bounty. Pure data. Every event is the same shape
-- as the first three: a three-stage dungeon (two lead-up stages and a last stage with the boss), a limited 3-star recruit
-- that drops only there, a gift on every win and a Home banner. The stage numbers are Content/Events.lua's (ns.EventKit).
--
-- The windows follow WoW's own rules, which a table of years would get wrong sooner or later, so each is a rule:
--   Love is in the Air  the first Monday on or after Feb 3, then 14 days
--   Noblegarden         Easter Monday to the Monday after (Easter + 1 to + 8), Western Easter
--   Children's Week     the first Monday on or after Apr 27, then 7 days
--   Midsummer           Jun 21 to Jul 5
--   Brewfest            Sep 20 to Oct 6
--   Pilgrim's Bounty    the Sunday before US Thanksgiving, through the Sunday after (Thanksgiving - 4 to + 3)
-- The sources and the dates each rule reproduces are in docs/DESIGN.md ("Six more holidays").
--
-- The twists use the enemy actions the game already has (a new orb type would be a Core change): a perfume that turns
-- orbs into hearts and a cologne that blights them, hidden egg orbs, a flame-keeper that turns frost orbs to fire, a
-- brew that sets the board spinning, a feast table that feeds the team. Every boss opens or cycles through them.
--
-- Displays (tools/extract/dungeon_assets.json, "#94" notes): each is a verified Classic NPC display. Substitutions, because
-- this client has no display row for them: Apothecary Hummel, Baxter and Frye wear Forsaken apothecary displays; Ahune
-- wears the Ice Giant's; Coren Direbrew and the Dark Iron brewers wear Dark Iron displays; the wild turkeys are farm chickens; Peddlefeet
-- wears the Cupid model's goblin skin (model verified, no NPC name).
local I = "Interface\\Icons\\"

local E = ns.EventKit

ns.EventOrder[#ns.EventOrder + 1] = "love_is_in_the_air"
ns.EventOrder[#ns.EventOrder + 1] = "noblegarden"
ns.EventOrder[#ns.EventOrder + 1] = "childrens_week"
ns.EventOrder[#ns.EventOrder + 1] = "midsummer"
ns.EventOrder[#ns.EventOrder + 1] = "brewfest"
ns.EventOrder[#ns.EventOrder + 1] = "pilgrims_bounty"

local defs = {
  love_is_in_the_air = {
    title = "Love is in the Air", short = "Love in the Air", dungeon = "event_love_is_in_the_air",
    window = { weekday = 1, on = { 2, 3 }, days = 14 },
    icon = I .. "INV_Holiday_HearthstoneLoveIsInTheAir", emblem = I .. "Achievement_WorldEvent_Valentine",
    colors = { main = { 0.84, 0.2, 0.44 }, accent = { 0.5, 0.2, 0.6 }, glow = { 1.0, 0.62, 0.78 } },
    blurb = "Apothecary Hummel's crew has bottled love, and the bottles are not behaving.",
    prize = "Chocolates",
    recruit = "peddlefeet",
    gift = { name = "Box of Chocolates", icon = I .. "INV_ValentinesBoxOfChocolates01",
      line = "Every win: chocolates with gold, an essence or an Idol.",
      rolls = { { w = 5, gold = 140 }, { w = 2, item = "essence" }, { w = 1, item = "idol_of_awakening" } } },
  },
  noblegarden = {
    title = "Noblegarden", dungeon = "event_noblegarden", window = { easter = true, from = 1, to = 8 },
    icon = I .. "INV_Holiday_HearthstoneNoblegarden", emblem = I .. "Achievement_Noblegarden_Chocolate_Egg",
    colors = { main = { 0.34, 0.66, 0.3 }, accent = { 0.92, 0.56, 0.74 }, glow = { 1.0, 0.92, 0.56 } },
    blurb = "Somebody hid the eggs all over Elwynn, and the Evil Rabbit wants them back.",
    prize = "Painted eggs",
    recruit = "noblegarden_bunny",
    gift = { name = "Brightly Colored Egg", icon = I .. "INV_Egg_02", perFloor = 55,
      line = "The egg hunt pays 55 gold in eggs for every floor you clear." },
  },
  childrens_week = {
    title = "Children's Week", dungeon = "event_childrens_week", window = { weekday = 1, on = { 4, 27 }, days = 7 },
    icon = I .. "Achievement_WorldEvent_ChildrensWeek", emblem = I .. "Achievement_WorldEvent_ChildrensWeek",
    colors = { main = { 0.28, 0.5, 0.82 }, accent = { 0.98, 0.78, 0.3 }, glow = { 1.0, 0.9, 0.6 } },
    blurb = "The orphans' wind-up toys have run off on a field trip. Bring them back before bedtime.",
    prize = "Orphan treats",
    recruit = "mechanical_squirrel",
    gift = { name = "Orphan's Treat", icon = I .. "INV_Misc_Gift_01",
      line = "Every win: a treat with gold, an essence or an Idol.",
      rolls = { { w = 5, gold = 100 }, { w = 2, item = "essence" }, { w = 1, item = "idol_of_awakening" } } },
  },
  midsummer = {
    title = "Midsummer Fire Festival", short = "Midsummer", dungeon = "event_midsummer",
    window = { from = { 6, 21 }, to = { 7, 5 } },
    icon = I .. "INV_Holiday_HearthstoneMidsummerFireFestival", emblem = I .. "INV_Holiday_HearthstoneMidsummerFireFestival",
    colors = { main = { 0.9, 0.4, 0.1 }, accent = { 0.42, 0.74, 0.92 }, glow = { 1.0, 0.72, 0.32 } },
    blurb = "Ahune the Frost Lord wants the bonfires out. The flame-keepers say no.",
    prize = "Burning blossoms",
    recruit = "festival_flamekeeper",
    gift = { name = "Burning Blossom", icon = I .. "INV_Misc_Flower_02",
      line = "Every win: a blossom with gold, an essence or an Idol.",
      rolls = { { w = 4, gold = 160 }, { w = 3, item = "essence" }, { w = 1, item = "idol_of_awakening" } } },
  },
  brewfest = {
    title = "Brewfest", dungeon = "event_brewfest", window = { from = { 9, 20 }, to = { 10, 6 } },
    icon = I .. "INV_Holiday_HearthstoneBrewfest", emblem = I .. "Achievement_WorldEvent_Brewmaster",
    colors = { main = { 0.82, 0.5, 0.12 }, accent = { 0.26, 0.48, 0.8 }, glow = { 1.0, 0.82, 0.4 } },
    blurb = "Coren Direbrew's Dark Iron brewers have stolen the festival's kegs, and they are already drunk on them.",
    prize = "Brewfest tokens",
    recruit = "brewfest_ram",
    gift = { name = "Brewfest Prize", icon = I .. "INV_Misc_Beer_03",
      line = "Every win: a prize of gold, an essence or an Idol.",
      rolls = { { w = 5, gold = 170 }, { w = 2, item = "essence" }, { w = 1, item = "idol_of_awakening" } } },
  },
  pilgrims_bounty = {
    title = "Pilgrim's Bounty", short = "Pilgrim's", dungeon = "event_pilgrims_bounty",
    window = { thanksgiving = true, from = -4, to = 3 },
    icon = I .. "INV_Thanksgiving_Turkey", emblem = I .. "INV_Thanksgiving_PumpkinPie",
    colors = { main = { 0.74, 0.34, 0.12 }, accent = { 0.9, 0.7, 0.22 }, glow = { 1.0, 0.78, 0.42 } },
    blurb = "The wild turkeys have raided the feast table, and the whole flock is in the pumpkin patch.",
    prize = "Feast baskets",
    recruit = "plump_turkey",
    gift = { name = "Bountiful Basket", icon = I .. "INV_Thanksgiving_CranberrySauce",
      line = "Every win: a basket of gold, an essence or an Idol.",
      rolls = { { w = 4, gold = 150 }, { w = 3, item = "essence" }, { w = 1, item = "idol_of_awakening" } } },
  },
}
for key, e in pairs(defs) do
  e.key = key
  assert(not ns.EventDefs[key], "duplicate event " .. key)
  ns.EventDefs[key] = e
end

------------------------------------------------------------------------ enemy actions

local actions = {
  -- Love is in the Air. The perfume is the buff (Frost orbs become Hearts), the cologne the debuff (Blight orbs).
  love_potion = { action = "attack", name = "Love Potion", mult = 1.2, icon = I .. "INV_ValentinesCandy" },
  rose_thorn = { action = "attack", name = "Thorny Rose", mult = 1.1, icon = I .. "INV_RoseBouquet01" },
  heartbreaker = { action = "attack", name = "Heartbreaker", mult = 1.6, cd = 3, icon = I .. "INV_ValentinesCardTornLeft" },
  perfume_spray = { action = "convert", name = "Perfume Spray", from = "frost", to = "heal", icon = I .. "INV_ValentinePerfumeBottle" },
  cologne_cloud = { action = "blight", name = "Cologne Cloud", n = 3, icon = I .. "INV_ValentineColognebottle" },
  chem_fizz = { action = "poison", name = "Bubbling Brew", mult = 0.4, turns = 3, icon = I .. "INV_Potion_06" },
  -- Noblegarden. The eggs are hidden among the orbs for two moves.
  egg_toss = { action = "attack", name = "Egg Toss", mult = 1.1, icon = I .. "INV_Egg_02" },
  bunny_kick = { action = "attack", name = "Bunny Kick", mult = 1.3, icon = I .. "Ability_Rogue_Sprint" },
  egg_hunt = { action = "hide", name = "Egg Hunt", n = 5, turns = 2, icon = I .. "INV_Misc_EasterBasket" },
  evil_hop = { action = "attack", name = "Vicious Hop", mult = 2.5, cd = 3, icon = I .. "Ability_Druid_Ravage" },
  -- Children's Week. Gentle: small hits, a squeak, a confetti cannon that only dims a few orbs.
  toy_bump = { action = "attack", name = "Toy Bump", mult = 0.9, icon = I .. "INV_Gnometoy" },
  loud_squeak = { action = "atkDown", name = "Loud Squeak", reduce = 0.15, turns = 2, icon = I .. "Ability_Warrior_BattleShout" },
  confetti = { action = "dim", name = "Confetti Cannon", n = 3, turns = 2, icon = I .. "INV_Misc_Ribbon_01" },
  clockwork_bite = { action = "attack", name = "Clockwork Bite", mult = 1.2, icon = I .. "INV_Pet_MechanicalChicken" },
  little_flame = { action = "attack", name = "Little Flame", mult = 2.0, cd = 3, icon = I .. "Spell_Fire_Fireball02" },
  -- Midsummer. Ahune freezes orbs; the flame-keepers turn Frost orbs to Fire to melt them down.
  ahune_bolt = { action = "attack", name = "Frost Bolt", mult = 1.4, icon = I .. "Spell_Frost_FrostBolt02" },
  ice_block = { action = "lock", name = "Ice Block", n = 3, icon = I .. "Spell_Frost_FrostNova" },
  keepers_flame = { action = "convert", name = "Keeper's Flame", from = "frost", to = "fire", icon = I .. "Spell_Fire_Fire" },
  ember_burst = { action = "attack", name = "Ember Burst", mult = 1.2, icon = I .. "Spell_Fire_Incinerate" },
  hailstone_bash = { action = "attack", name = "Hailstone Bash", mult = 1.3, icon = I .. "Spell_Frost_FrostShock" },
  ahune_blizzard = { action = "attack", name = "Blizzard of Ahune", mult = 2.5, cd = 3, icon = I .. "Spell_Frost_IceStorm" },
  -- Brewfest. The brew sets the board spinning; the kegs go off.
  mug_throw = { action = "attack", name = "Mug Throw", mult = 1.2, icon = I .. "INV_Misc_Beer_01" },
  hops_haze = { action = "spinners", name = "Hops Haze", n = 4, turns = 3, icon = I .. "INV_Misc_Beer_05" },
  -- The kegs are the trash mobs' and the Brewmaiden's: two light ones with a long fuse. Coren's are heavier.
  keg_toss = { action = "bombs", name = "Keg Toss", n = 2, fuse = 4, mult = 0.5, icon = I .. "INV_Cape_Special_Keg_D_01" },
  direbrew_kegs = { action = "bombs", name = "Direbrew Kegs", n = 3, fuse = 3, mult = 0.7, icon = I .. "INV_Cape_Special_Keg_D_01" },
  stein_smash = { action = "attack", name = "Stein Smash", mult = 1.5, icon = I .. "INV_Misc_Beer_08" },
  ram_charge = { action = "attack", name = "Ram Charge", mult = 1.4, icon = I .. "Ability_Mount_MountainRam" },
  direbrew_blast = { action = "attack", name = "Direbrew Blast", mult = 2.5, cd = 3, icon = I .. "INV_Misc_Beer_10" },
  -- Pilgrim's Bounty. The feast table feeds the team (Nature orbs become Hearts); the cranberries dim the board.
  gobble = { action = "attack", name = "Gobble", mult = 1.0, icon = I .. "INV_Thanksgiving_Turkey_Act" },
  feather_flurry = { action = "attack", name = "Feather Flurry", mult = 0.6, hits = 3, icon = I .. "INV_Feather_01" },
  cranberry_splat = { action = "dim", name = "Cranberry Splat", n = 4, turns = 2, icon = I .. "INV_Thanksgiving_CranberrySauce" },
  feast_table = { action = "convert", name = "Bountiful Table", from = "nature", to = "heal", icon = I .. "INV_Cooking_80_MajorFeast" },
  pie_throw = { action = "attack", name = "Pie Throw", mult = 1.3, icon = I .. "INV_Thanksgiving_PumpkinPie" },
  scarecrow_swing = { action = "attack", name = "Scarecrow Swing", mult = 1.2, icon = I .. "INV_Misc_Fork&Knife" },
  turkey_stampede = { action = "attack", name = "Stampede", mult = 2.4, cd = 3, icon = I .. "Ability_Hunter_Pet_Boar" },
}
for key, a in pairs(actions) do
  assert(not ns.EnemyActions[key], "duplicate enemy action " .. key)
  ns.EnemyActions[key] = a
end

------------------------------------------------------------------------ enemies
-- Base numbers at the daily tiers' scale; each stage's floors scale them (Content/Events.lua).

local enemies = {
  -- Love is in the Air: the Apothecarium, Hummel's cellar, the laboratory.
  crazed_apothecary = { name = "Crazed Apothecary", short = "Apothecary", family = "undead", attr = "shadow",
    hp = 1450, atk = 285, def = 10, cd = 2, pattern = { "love_potion", "chem_fizz", "love_potion" },
    asset = "apothecary_helbrim", icon = I .. "INV_ValentinesCandySack",
    flavor = "Drank the sample to be sure. It was not sure." },
  bubbling_chemist = { name = "Bubbling Chemist", short = "Chemist", family = "undead", attr = "fire",
    hp = 1300, atk = 300, def = 5, cd = 2, pattern = { "chem_fizz", "cologne_cloud" },
    asset = "chemist_cuely", icon = I .. "INV_Alchemy_Potion_01",
    flavor = "Mixes the perfume. Tests it on his own coat." },
  apothecary_baxter = { name = "Apothecary Baxter", short = "Baxter", family = "undead", attr = "nature", hp = 3800,
    atk = 350, def = 25, cd = 2, boss = true, pattern = { "love_potion", "chem_fizz", "rose_thorn" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "apothecary_renferrel", icon = I .. "INV_ValentinesCandy02",
    flavor = "Hummel's second. Mostly holds the funnel." },
  lovesick_rabbit = { name = "Lovesick Rabbit", short = "Rabbit", family = "beast", attr = "nature",
    hp = 1250, atk = 295, def = 5, cd = 2, pattern = { "rose_thorn", "love_potion" },
    asset = "spotted_rabbit", icon = I .. "INV_Misc_Rabbit_2",
    flavor = "Followed the perfume across Undercity and has not stopped hopping." },
  perfumed_boar = { name = "Perfumed Boar", short = "Boar", family = "beast", attr = "holy", hp = 1700, atk = 280,
    def = 15, cd = 2, pattern = { "rose_thorn", "cologne_cloud" },
    asset = "princess", icon = I .. "INV_ValentinesChocolate02",
    flavor = "Smells wonderful. Hits like it smells." },
  apothecary_frye = { name = "Apothecary Frye", short = "Frye", family = "undead", attr = "fire", hp = 4000, atk = 360,
    def = 25, cd = 2, boss = true, pattern = { "cologne_cloud", "love_potion", "perfume_spray" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "apothecary_lydon", icon = I .. "INV_ValentineColognebottle",
    flavor = "The cologne is his. The smell, he says, is also his." },
  love_struck_guard = { name = "Love-Struck Guard", short = "Guard", family = "undead", attr = "holy",
    hp = 1500, atk = 295, def = 10, cd = 2, pattern = { "rose_thorn", "heartbreaker" },
    asset = "apothecary_johaan", icon = I .. "INV_ValentinesCard01",
    flavor = "Writes a poem to anyone who comes down the stairs." },  apothecary_hummel = { name = "Apothecary Hummel", short = "Hummel", family = "undead", attr = "holy", hp = 4200,
    atk = 380, def = 30, cd = 2, boss = true, recruit = "peddlefeet", preemptive = "perfume_spray",
    pattern = { "love_potion", "cologne_cloud", "heartbreaker" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "apothecary_faranell", icon = I .. "INV_Holiday_HearthstoneLoveIsInTheAir",
    flavor = "Sworn to cure the plague. Now he bottles romance. Somebody bring a mop." },

  -- Noblegarden: Goldshire's meadow, Stonefield Farm, the egg grove.
  egg_snatcher = { name = "Egg Snatcher", short = "Snatcher", family = "gnoll", attr = "nature",
    hp = 1400, atk = 285, def = 10, cd = 2, pattern = { "egg_toss", "egg_hunt" },
    asset = "riverpaw_gnoll", icon = I .. "INV_Egg_05",
    flavor = "Every egg it finds goes in the bag, and the bag is already full." },
  cottontail = { name = "Cottontail Rabbit", short = "Cottontail", family = "beast", attr = "holy",
    hp = 1200, atk = 295, def = 5, cd = 2, pattern = { "bunny_kick", "egg_toss" },
    asset = "cottontail_rabbit", icon = I .. "INV_Misc_Rabbit",
    flavor = "Small, fast and carrying somebody else's egg." },
  meadow_thief = { name = "Meadow Thief", short = "Thief", family = "gnoll", attr = "nature", hp = 3700, atk = 340,
    def = 25, cd = 2, boss = true, pattern = { "egg_toss", "egg_hunt", "bunny_kick" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "riverpaw_gnoll", icon = I .. "INV_Egg_04",
    flavor = "Hid forty eggs in the meadow, then forgot where." },
  farm_hen = { name = "Stonefield Hen", short = "Hen", family = "beast", attr = "fire",
    hp = 1650, atk = 280, def = 15, cd = 2, pattern = { "egg_toss", "bunny_kick" },
    asset = "farm_chicken", icon = I .. "INV_Chicken2_Brown",
    flavor = "Lays one egg a day and notices when it is gone." },
  egg_fox = { name = "Egg-Sucking Fox", short = "Fox", family = "beast", attr = "shadow",
    hp = 1450, atk = 305, def = 10, cd = 2, pattern = { "bunny_kick", "egg_hunt" },
    asset = "timber_wolf", icon = I .. "INV_Misc_Pelt_03",
    flavor = "Cracks the shell and drinks it. Very hard to apologise to." },
  mega_rabbit = { name = "Mega Rabbit", short = "Mega Rabbit", family = "beast", attr = "holy", hp = 3900, atk = 355,
    def = 25, cd = 2, boss = true, pattern = { "bunny_kick", "egg_hunt", "bunny_kick" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "mega_rabbit", icon = I .. "INV_Misc_Rabbit_Ears",
    flavor = "It ate the whole carrot patch and then grew." },
  grove_hare = { name = "Grove Hare", short = "Hare", family = "beast", attr = "nature",
    hp = 1500, atk = 300, def = 10, cd = 2, pattern = { "bunny_kick", "egg_toss", "bunny_kick" },
    asset = "spotted_rabbit", icon = I .. "INV_Rabbit2_BlueWhite",
    flavor = "Runs the egg grove like a landlord." },  evil_rabbit = { name = "The Evil Rabbit", short = "Evil Rabbit", family = "beast", attr = "nature", hp = 4300,
    atk = 375, def = 30, cd = 2, boss = true, recruit = "noblegarden_bunny", preemptive = "egg_hunt",
    pattern = { "bunny_kick", "egg_hunt", "evil_hop" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "the_evil_rabbit", icon = I .. "INV_Holiday_HearthstoneNoblegarden",
    flavor = "Looks like every other rabbit. Hates the festival with real feeling." },

  -- Children's Week: the orphanage yard, the toy shop, the great play field.
  toy_chicken = { name = "Wind-Up Chicken", short = "Chicken", family = "mechanical", attr = "fire",
    hp = 1150, atk = 235, def = 5, cd = 2, pattern = { "toy_bump", "clockwork_bite" },
    asset = "mechanical_chicken", icon = I .. "INV_Chicken2_Mechanical",
    flavor = "Wound up too tight. It will stop, eventually." },
  toy_squirrel = { name = "Wind-Up Squirrel", short = "Squirrel", family = "mechanical", attr = "nature",
    hp = 1100, atk = 245, def = 5, cd = 2, pattern = { "toy_bump", "loud_squeak" },
    asset = "mechanical_squirrel", icon = I .. "INV_Pet_MechanicalSquirrel",
    flavor = "Collects acorns, buttons and the occasional finger." },
  rusty_toy_golem = { name = "Rusty Toy Golem", short = "Golem", family = "mechanical", attr = "frost", hp = 3300,
    atk = 290, def = 20, cd = 2, boss = true, pattern = { "toy_bump", "confetti", "toy_bump" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "rusty_harvest_golem", icon = I .. "INV_Gizmo_03",
    flavor = "Built to guard a farm. The orphans taught it to play tag." },
  toy_wolf = { name = "Plush Wolf", short = "Plush Wolf", family = "beast", attr = "shadow",
    hp = 1300, atk = 240, def = 5, cd = 2, pattern = { "toy_bump", "clockwork_bite" },
    asset = "timber_wolf", icon = I .. "INV_Misc_Toy_07",
    flavor = "Stuffed with straw. Very proud of its teeth." },
  toy_kitten = { name = "Runaway Kitten", short = "Kitten", family = "beast", attr = "holy",
    hp = 1050, atk = 250, def = 0, cd = 2, pattern = { "toy_bump", "loud_squeak" },
    asset = "common_kitten", icon = I .. "INV_Pet_Cats_WhiteKitten",
    flavor = "Not a toy. Followed the toys anyway." },
  battle_chicken = { name = "Battle Chicken", short = "Battle Chicken", family = "mechanical", attr = "fire", hp = 3400,
    atk = 305, def = 20, cd = 2, boss = true, pattern = { "clockwork_bite", "loud_squeak", "toy_bump" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "battle_chicken", icon = I .. "INV_Chicken2_Robot",
    flavor = "Twice the size of the orphans and twice as proud." },  clockwork_dragonling = { name = "Clockwork Dragonling", short = "Dragonling", family = "mechanical", attr = "frost",
    hp = 3700, atk = 335, def = 25, cd = 2, boss = true, recruit = "mechanical_squirrel", pattern = { "clockwork_bite", "confetti", "little_flame" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "mechanical_dragonling", icon = I .. "INV_Misc_Toy_10",
    flavor = "A toy dragon with a real flame. The orphans love it. The matron has views." },

  -- Midsummer: the bonfire hills, the Slave Pens' melt pool, Ahune's ice throne.
  frozen_core = { name = "Ahunite Hailstone", short = "Hailstone", family = "elemental", attr = "frost",
    hp = 1400, atk = 285, def = 10, cd = 2, pattern = { "hailstone_bash", "ahune_bolt" },
    asset = "water_elemental", icon = I .. "Spell_Frost_FreezingBreath",
    flavor = "A piece of Ahune that broke off and kept going." },
  ember_sprite = { name = "Ember Sprite", short = "Ember", family = "elemental", attr = "fire",
    hp = 1250, atk = 300, def = 5, cd = 2, pattern = { "ember_burst", "keepers_flame" },
    asset = "fire_elemental", icon = I .. "Spell_Fire_TotemOfWrath",
    flavor = "Escaped from a bonfire. Looking for a bigger one." },
  ahunite_coldwave = { name = "Ahunite Coldwave", short = "Coldwave", family = "elemental", attr = "frost",
    hp = 3700, atk = 345, def = 25, cd = 2, boss = true, pattern = { "hailstone_bash", "ice_block", "ahune_bolt" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "water_elemental", icon = I .. "Spell_Frost_WizardMark",
    flavor = "Walks ahead of the cold front and brings it along." },
  melt_elemental = { name = "Slave Pens Elemental", short = "Elemental", family = "elemental", attr = "fire",
    hp = 1650, atk = 285, def = 15, cd = 2, pattern = { "ember_burst", "hailstone_bash" },
    asset = "scalding_elemental", icon = I .. "Spell_Fire_MoltenBlood",
    flavor = "Half steam, half slush, and sore about it." },
  frostwind_wisp = { name = "Ahunite Frostwind", short = "Frostwind", family = "elemental", attr = "frost",
    hp = 1450, atk = 305, def = 10, cd = 2, pattern = { "ahune_bolt", "ice_block" },
    asset = "water_elemental", icon = I .. "Spell_Frost_FrostArmor02",
    flavor = "A cold draft with ideas." },
  frostwind_lord = { name = "Ahunite Frostwind Lord", short = "Frostwind", family = "elemental", attr = "frost",
    hp = 3900, atk = 355, def = 25, cd = 2, boss = true, pattern = { "ahune_bolt", "ice_block", "hailstone_bash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "water_elemental", icon = I .. "Ability_Mage_IceWall",
    flavor = "Hates the bonfire and everyone standing near it." },  ahune = { name = "Ahune, the Frost Lord", short = "Ahune", family = "elemental", attr = "frost", hp = 4400, atk = 380,
    def = 30, cd = 2, boss = true, recruit = "festival_flamekeeper", preemptive = "ice_block",
    pattern = { "ahune_bolt", "keepers_flame", "ahune_blizzard" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "ice_giant", icon = I .. "Spell_Frost_FrozenCore",
    flavor = "Comes up from the Slave Pens every midsummer to put out the fires. The keepers go down to meet him." },

  -- Brewfest: Thunderbrew's distillery, the festival grounds, Direbrew Hollow.
  dark_iron_guzzler = { name = "Dark Iron Guzzler", short = "Guzzler", family = "dwarf", attr = "shadow",
    hp = 1450, atk = 290, def = 10, cd = 2, pattern = { "mug_throw", "hops_haze" },
    asset = "dun_modr_saboteur", icon = I .. "INV_Misc_Beer_02",
    flavor = "Has been to the tent three times. Remembers none of them." },
  keg_runner = { name = "Keg Runner", short = "Runner", family = "dwarf", attr = "fire",
    hp = 1300, atk = 300, def = 5, cd = 2, pattern = { "mug_throw", "keg_toss" },
    asset = "dun_modr_demolitionist", icon = I .. "Archaeology_5_0_EmptyKegofBrewfatherXinWoYin",
    flavor = "Delivers kegs. Has opinions about where they go." },
  brewmaster_drohn = { name = "Dark Iron Brewmaster", short = "Brewmaster", family = "dwarf", attr = "shadow",
    hp = 3800, atk = 350, def = 25, cd = 2, boss = true, pattern = { "stein_smash", "hops_haze", "mug_throw" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "dark_iron_dwarf", icon = I .. "INV_Holiday_Beerfest_DarkIron",
    flavor = "Brewed it in secret and drank it in public." },
  rowdy_ram = { name = "Rowdy Ram", short = "Ram", family = "beast", attr = "nature",
    hp = 1700, atk = 285, def = 15, cd = 2, pattern = { "ram_charge", "ram_charge", "hops_haze" },
    asset = "festival_ram", icon = I .. "Ability_Mount_Kotobrewfest",
    flavor = "Won the ram race last year. Will tell you about it." },
  tipsy_footpad = { name = "Tipsy Footpad", short = "Footpad", family = "humanoid", attr = "shadow",
    hp = 1400, atk = 305, def = 10, cd = 2, pattern = { "mug_throw", "stein_smash" },
    asset = "drunken_footpad", icon = I .. "INV_Misc_Beer_06",
    flavor = "Stole your purse. Cannot find his own pocket." },
  dark_iron_brewmaiden = { name = "Dark Iron Brewmaiden", short = "Brewmaiden", family = "dwarf", attr = "fire",
    hp = 4000, atk = 360, def = 25, cd = 2, boss = true, pattern = { "mug_throw", "keg_toss", "stein_smash" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "dark_iron_raider", icon = I .. "INV_Misc_Beer_09",
    flavor = "Ursula's apprentice. She throws harder than she pours." },  coren_direbrew = { name = "Coren Direbrew", short = "Coren", family = "dwarf", attr = "shadow", hp = 4400, atk = 380,
    def = 30, cd = 2, boss = true, recruit = "brewfest_ram", preemptive = "hops_haze",
    pattern = { "stein_smash", "direbrew_kegs", "direbrew_blast" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "dark_iron_ambusher", icon = I .. "INV_Holiday_Beerfest_BeerfestTrophy",
    flavor = "The Direbrews have made this beer for three hundred years. The recipe has not improved." },

  -- Pilgrim's Bounty: the cranberry bog, the pumpkin patch, the feast table.
  wild_turkey = { name = "Wild Turkey", short = "Turkey", family = "beast", attr = "fire",
    hp = 1400, atk = 285, def = 10, cd = 2, pattern = { "gobble", "feather_flurry" },
    asset = "wild_turkey", icon = I .. "INV_Thanksgiving_Turkey",
    flavor = "Fast, loud and very sure the pie is for him." },
  bog_boar = { name = "Cranberry Boar", short = "Boar", family = "beast", attr = "nature",
    hp = 1600, atk = 290, def = 15, cd = 2, pattern = { "gobble", "cranberry_splat" },
    asset = "princess", icon = I .. "INV_Thanksgiving_Stuffing",
    flavor = "Wallows in the bog. Wears the proof." },
  gobbler_gus = { name = "Gobbler Gus", short = "Gus", family = "beast", attr = "fire", hp = 3800, atk = 345, def = 25,
    cd = 2, boss = true, pattern = { "gobble", "feather_flurry", "cranberry_splat" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "gobbler_gus", icon = I .. "INV_Thanksgiving_Turkey_Act",
    flavor = "The oldest bird in the bog. Has outrun eleven Thanksgivings." },
  patch_scarecrow = { name = "Patch Scarecrow", short = "Scarecrow", family = "mechanical", attr = "nature",
    hp = 1550, atk = 290, def = 15, cd = 2, pattern = { "scarecrow_swing", "pie_throw" },
    asset = "harvest_golem", icon = I .. "INV_Farm_PumpkinSeed",
    flavor = "Was told to scare birds. Takes it personally now." },
  pumpkin_turkey = { name = "Pumpkin Patch Turkey", short = "Turkey", family = "beast", attr = "fire",
    hp = 1450, atk = 305, def = 10, cd = 2, pattern = { "gobble", "pie_throw" },
    asset = "wild_turkey", icon = I .. "INV_Thanksgiving_PumpkinPie_Act",
    flavor = "Sits in the pumpkins. Pecks anyone who looks at them." },
  patch_watcher = { name = "Patch Watcher", short = "Watcher", family = "mechanical", attr = "nature", hp = 4000, atk = 355,
    def = 25, cd = 2, boss = true, pattern = { "scarecrow_swing", "feast_table", "pie_throw" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "harvest_watcher", icon = I .. "INV_Misc_Food_Vendor_MoguPumpkin",
    flavor = "Watches the patch day and night. Eats well." },  old_tom = { name = "Old Tom, King of the Flock", short = "Old Tom", family = "beast", attr = "fire", hp = 4300, atk = 375,
    def = 30, cd = 2, boss = true, recruit = "plump_turkey", preemptive = "feast_table",
    pattern = { "gobble", "feather_flurry", "turkey_stampede" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "gobbler_gus", icon = I .. "INV_Cape_Special_PilgrimsBounty_D_01",
    flavor = "Has watched the table every November for years. This year he came for it." },
}
for key, enemy in pairs(enemies) do
  assert(not ns.Enemies[key], "duplicate enemy " .. key)
  ns.Enemies[key] = enemy
end

------------------------------------------------------------------------ the limited recruits

ns.Actives.hearts_and_flowers = { name = "Hearts and Flowers", cd = 6, icon = I .. "INV_ValentinePinkRocket",
  effects = { { kind = "convert", from = "frost", to = "heal" }, { kind = "spawn", type = "holy", n = 3 } } }
ns.Leaders.sweet_nothings = { name = "Sweet Nothings",
  effects = { { kind = "stat", attr = "holy", hp = 1.25, atk = 1.9 } } }
ns.Actives.egg_hunt_call = { name = "Egg Hunt", cd = 6, icon = I .. "INV_Misc_EasterBasket",
  effects = { { kind = "spawn", type = "nature", n = 4 }, { kind = "moveTime", seconds = 1, turns = 2 } } }
ns.Leaders.spring_fever = { name = "Spring Fever",
  effects = { { kind = "stat", attr = "nature", hp = 1.3, atk = 1.8 } } }
ns.Actives.wind_up_dash = { name = "Wind-Up Dash", cd = 6, icon = I .. "INV_Gizmo_RocketBoot_01",
  effects = { { kind = "spawn", type = "frost", n = 4 }, { kind = "delay", turns = 1 } } }
ns.Leaders.playtime = { name = "Playtime",
  effects = { { kind = "stat", attr = "frost", hp = 1.3, atk = 1.8 } } }
ns.Actives.bonfire_blessing = { name = "Bonfire Blessing", cd = 7, icon = I .. "Spell_Fire_Fire",
  effects = { { kind = "convert", from = "frost", to = "fire" }, { kind = "heal", rcvMult = 2 } } }
ns.Leaders.keeper_of_flame = { name = "Keeper of the Flame",
  effects = { { kind = "stat", attr = "fire", hp = 1.25, atk = 1.9 } } }
ns.Actives.ram_race = { name = "Ram Race", cd = 6, icon = I .. "Ability_Mount_Kotobrewfest",
  effects = { { kind = "spawn", type = "shadow", n = 4 }, { kind = "moveTime", seconds = 1, turns = 2 } } }
ns.Leaders.festival_spirit = { name = "Festival Spirit",
  effects = { { kind = "stat", attr = "shadow", hp = 1.3, atk = 1.8 } } }
ns.Actives.feast_day = { name = "Feast Day", cd = 7, icon = I .. "INV_Cooking_80_MajorFeast",
  effects = { { kind = "heal", rcvMult = 3 }, { kind = "spawn", type = "fire", n = 3 } } }
ns.Leaders.bountiful_table = { name = "Bountiful Table",
  effects = { { kind = "stat", attr = "fire", hp = 1.3, atk = 1.8 } } }

local creatures = {
  -- `limited`: the event that brings it. Not in the draw pool or the contract list, and the Book lists it once seen.
  peddlefeet = { name = "Peddlefeet", family = "elemental", attr = "holy", sub = "shadow", rarity = 3,
    limited = "love_is_in_the_air", hp = { 200, 600 }, atk = { 80, 240 }, rcv = { 22, 66 },
    active = "hearts_and_flowers", leader = "sweet_nothings",
    awakenings = { "enhanced_holy", "rcv_plus", "skill_boost", "hp_plus" },
    asset = "peddlefeet", icon = I .. "INV_ValentinesCard02",
    flavor = "Comes back every February with a bow, a quiver and a very full bag of apologies." },
  noblegarden_bunny = { name = "Noblegarden Bunny", short = "Bunny", family = "beast", attr = "nature", sub = "holy",
    rarity = 3, limited = "noblegarden", hp = { 210, 630 }, atk = { 76, 228 }, rcv = { 24, 72 },
    active = "egg_hunt_call", leader = "spring_fever",
    awakenings = { "enhanced_nature", "extend_time", "rcv_plus", "skill_boost" },
    asset = "the_good_rabbit", icon = I .. "INV_Rabbit2_Spring",
    flavor = "Hops back every spring with a basket and a plan. The plan is eggs." },
  mechanical_squirrel = { name = "Mechanical Squirrel", short = "Squirrel", family = "mechanical", attr = "frost",
    sub = "nature", rarity = 3, limited = "childrens_week", hp = { 220, 660 }, atk = { 74, 222 }, rcv = { 22, 66 },
    active = "wind_up_dash", leader = "playtime",
    awakenings = { "enhanced_frost", "hp_plus", "extend_time", "rcv_plus" },
    asset = "mechanical_squirrel", icon = I .. "INV_Pet_MechanicalSquirrel",
    flavor = "An orphan's toy that learned to run. It comes back each spring and hides in someone's pocket." },
  festival_flamekeeper = { name = "Festival Flamekeeper", short = "Flamekeeper", family = "dwarf", attr = "fire",
    sub = "frost", rarity = 3, limited = "midsummer", hp = { 200, 600 }, atk = { 82, 246 }, rcv = { 20, 60 },
    active = "bonfire_blessing", leader = "keeper_of_flame",
    awakenings = { "enhanced_fire", "skill_boost", "hp_plus", "atk_plus" },
    asset = "festival_flamekeeper", icon = I .. "INV_Cape_Special_Midsummer_D_01",
    flavor = "Keeps the bonfire lit through the longest day. The Frost Lord has stopped arguing." },
  brewfest_ram = { name = "Brewfest Ram", short = "Ram", family = "beast", attr = "shadow", sub = "fire", rarity = 3,
    limited = "brewfest", hp = { 230, 690 }, atk = { 78, 234 }, rcv = { 16, 48 },
    active = "ram_race", leader = "festival_spirit",
    awakenings = { "enhanced_shadow", "extend_time", "hp_plus", "atk_plus" },
    asset = "festival_ram", icon = I .. "INV_Holiday_Beerfest_Dreanei",
    flavor = "Races the Ironforge course every autumn and has never once finished on the road." },
  plump_turkey = { name = "Plump Turkey", short = "Turkey", family = "beast", attr = "fire", sub = "nature", rarity = 3,
    limited = "pilgrims_bounty", hp = { 240, 720 }, atk = { 70, 210 }, rcv = { 24, 72 },
    active = "feast_day", leader = "bountiful_table",
    awakenings = { "enhanced_fire", "hp_plus", "rcv_plus", "skill_boost" },
    asset = "wild_turkey", icon = I .. "INV_Thanksgiving_Turkey",
    flavor = "Walked out of the pumpkin patch and onto your team. Do not mention the table." },
}
for key, creature in pairs(creatures) do
  creature.key, creature.maxLevel = key, ns.RarityCap[creature.rarity]
  assert(not ns.Creatures[key], "duplicate creature " .. key)
  ns.Creatures[key] = creature
end

------------------------------------------------------------------------ the dungeons

E.build({
  love_is_in_the_air = {
    scenery = "love_is_in_the_air",
    stages = {
      { key = "apothecarium", name = "The Apothecarium", blurb = "Rows of bubbling flasks, and a crew that has been sampling them.",
        pool = { "crazed_apothecary", "bubbling_chemist" }, boss = "apothecary_baxter", adds = { "crazed_apothecary" } },
      { key = "valentine_cellar", name = "Perfume Cellar", blurb = "The cologne is stored down here, and so is a very confused boar.",
        pool = { "lovesick_rabbit", "perfumed_boar" }, boss = "apothecary_frye", adds = { "lovesick_rabbit" } },
      { name = "The Laboratory", blurb = "Hummel is at his bench. Peddlefeet is in the corner, trying to look like a coat rack.",
        pool = { "love_struck_guard", "crazed_apothecary", "bubbling_chemist" }, elite = "apothecary_frye",
        boss = "apothecary_hummel", adds = { "crazed_apothecary" } },
    },
  },
  noblegarden = {
    scenery = "noblegarden",
    stages = {
      { key = "goldshire_meadow", name = "Elwynn Meadow", blurb = "Eggs in the grass, eggs in the flowers, and a gnoll with a bag.",
        pool = { "egg_snatcher", "cottontail" }, boss = "meadow_thief", adds = { "cottontail" } },
      { key = "stonefield_farm", name = "Stonefield Farm", blurb = "The hens want their eggs back from the fox, and the fox is not alone.",
        pool = { "farm_hen", "egg_fox" }, boss = "mega_rabbit", adds = { "farm_hen" } },
      { name = "The Egg Grove", blurb = "The rarest eggs are under the old oaks. The Evil Rabbit is sitting on them.",
        pool = { "grove_hare", "egg_snatcher", "farm_hen" }, elite = "mega_rabbit",
        boss = "evil_rabbit", adds = { "grove_hare" } },
    },
  },
  childrens_week = {
    scenery = "childrens_week",
    stages = {
      { key = "orphanage_yard", name = "Orphanage Yard", blurb = "The toys got out through the gate. The matron has counted them twice.",
        pool = { "toy_chicken", "toy_squirrel" }, boss = "rusty_toy_golem", adds = { "toy_squirrel" } },
      { key = "toy_shop", name = "The Toy Shop", blurb = "Every shelf is empty and the back door is open.",
        pool = { "toy_wolf", "toy_kitten" }, boss = "battle_chicken", adds = { "toy_wolf" } },
      { name = "The Play Field", blurb = "The orphans are waiting at the edge of the field. The dragonling has a ball.",
        pool = { "toy_chicken", "toy_squirrel", "toy_kitten" }, elite = "rusty_toy_golem",
        boss = "clockwork_dragonling", adds = { "toy_squirrel" } },
    },
  },
  midsummer = {
    scenery = "midsummer",
    stages = {
      { key = "bonfire_hills", name = "The Bonfire Hills", blurb = "The bonfires are lit, and the frost is already creeping up the slope.",
        pool = { "frozen_core", "ember_sprite" }, boss = "ahunite_coldwave", adds = { "ember_sprite" } },
      { key = "melt_pool", name = "The Melt Pool", blurb = "Slave Pens runoff, half frozen, with the festival's fires on one bank.",
        pool = { "melt_elemental", "frostwind_wisp" }, boss = "frostwind_lord", adds = { "melt_elemental" } },
      { name = "Ahune's Throne", blurb = "Ahune sits on a throne of old ice. The flame-keepers are lighting a fire at its foot.",
        pool = { "frozen_core", "frostwind_wisp", "ember_sprite" }, elite = "frostwind_lord",
        boss = "ahune", adds = { "frozen_core" } },
    },
  },
  brewfest = {
    scenery = "brewfest",
    stages = {
      { key = "thunderbrew_distillery", name = "The Distillery", blurb = "The Dark Iron crew got here first. The kegs did not stay full.",
        pool = { "dark_iron_guzzler", "keg_runner" }, boss = "brewmaster_drohn", adds = { "dark_iron_guzzler" } },
      { key = "festival_grounds", name = "Festival Tent", blurb = "Tables, tents and a ram race nobody asked for.",
        pool = { "rowdy_ram", "tipsy_footpad" }, boss = "dark_iron_brewmaiden", adds = { "tipsy_footpad" } },
      { name = "Direbrew Hollow", blurb = "Coren Direbrew is in the hollow with the last of the kegs. He has been tasting the last of the kegs.",
        pool = { "dark_iron_guzzler", "keg_runner", "rowdy_ram" }, elite = "dark_iron_brewmaiden",
        boss = "coren_direbrew", adds = { "dark_iron_guzzler" } },
    },
  },
  pilgrims_bounty = {
    scenery = "pilgrims_bounty",
    stages = {
      { key = "cranberry_bog", name = "The Cranberry Bog", blurb = "The turkeys came through here first and trampled every berry.",
        pool = { "wild_turkey", "bog_boar" }, boss = "gobbler_gus", adds = { "wild_turkey" } },
      { key = "pumpkin_patch", name = "The Pumpkin Patch", blurb = "The scarecrows have been told to guard the pumpkins and will not be told otherwise.",
        pool = { "patch_scarecrow", "pumpkin_turkey" }, boss = "patch_watcher", adds = { "patch_scarecrow" } },
      { name = "The Feast Table", blurb = "The table is laid, the candles are lit and the whole flock is sitting at it.",
        pool = { "wild_turkey", "pumpkin_turkey", "patch_scarecrow" }, elite = "patch_watcher",
        boss = "old_tom", adds = { "wild_turkey" } },
    },
  },
})
