local ADDON, ns = ...
-- #77: Kalimdor's optional zones and the main chain's Razorfen Kraul.
local A = ns.AssetIds.icons
local I = "Interface\\Icons\\"
local function icon(path)
  return "Interface\\Icons\\" .. path:match("[^\\]+$")
end

-- Thorn walls are the existing tape hazard: they block drag cells while leaving the orbs in play.
ns.EnemyActions.thorn_wall = {
  action = "tape", name = "Thorn Wall", axis = "col", n = 1, turns = 2, icon = icon(A.thornWall),
}
ns.EnemyActions.thorn_crossing = {
  action = "tape", name = "Thorn Crossing", axis = "row", n = 1, turns = 2, icon = icon(A.thornWall),
}

ns.Actives.scout_signal = { name = "Scout's Signal", cd = 5, icon = icon(A.razormaneScout),
  effects = { { kind = "unlock" }, { kind = "spawn", type = "nature", n = 3 } } }
ns.Leaders.razormane_patrol = { name = "Razormane Patrol",
  effects = { { kind = "stat", family = "quilboar", hp = 1.2, atk = 1.5 } } }
ns.Actives.oasis_gust = { name = "Oasis Gust", cd = 6, icon = icon(A.kolkarStormer),
  effects = { { kind = "delay", turns = 1 }, { kind = "spawn", type = "nature", n = 3 } } }
ns.Leaders.storm_herd = { name = "Storm Herd",
  effects = { { kind = "stat", attr = "nature", atk = 1.5, rcv = 1.2 } } }
ns.Actives.stone_totem = { name = "Stone Totem", cd = 6, icon = icon(A.razorfenTotemic),
  effects = { { kind = "shield", reduce = 0.3, turns = 2 }, { kind = "spawn", type = "nature", n = 3 } } }
ns.Leaders.kraul_guard = { name = "Kraul Guard",
  effects = { { kind = "stat", family = "quilboar", hp = 1.25, atk = 1.6 } } }
ns.Actives.earthcall = { name = "Earthcall", cd = 6, icon = icon(A.razorfenIdol),
  effects = { { kind = "shield", reduce = 0.4, turns = 2 }, { kind = "spawn", type = "nature", n = 5 } } }
ns.Leaders.rooted_defense = { name = "Rooted Defense",
  effects = { { kind = "stat", family = "quilboar", hp = 1.3 },
    { kind = "combos", n = 5, family = "quilboar", base = 2, atk = 2.6 } } }

local creatures = {
  razormane_scout = { name = "Razormane Scout", family = "quilboar", attr = "nature", rarity = 2,
    hp = { 145, 435 }, atk = { 60, 180 }, rcv = { 16, 48 },
    active = "scout_signal", leader = "razormane_patrol", awakenings = { "enhanced_nature", "skill_boost" },
    asset = "razormane_scout", icon = icon(A.razormaneScout),
    flavor = "Counts the watchfires on the road to Razor Hill." },
  kolkar_stormer = { name = "Kolkar Stormer", family = "centaur", attr = "nature", rarity = 2,
    hp = { 148, 444 }, atk = { 59, 177 }, rcv = { 19, 57 },
    active = "oasis_gust", leader = "storm_herd", awakenings = { "enhanced_nature", "rcv_plus" },
    asset = "kolkar_stormer", icon = icon(A.kolkarStormer),
    flavor = "Looks for rain over the Stagnant Oasis." },
  razorfen_totemic = { name = "Razorfen Totemic", family = "quilboar", attr = "nature", rarity = 2,
    hp = { 170, 510 }, atk = { 55, 165 }, rcv = { 18, 54 },
    active = "stone_totem", leader = "kraul_guard", awakenings = { "hp_plus", "skill_boost" },
    asset = "razorfen_totemic", icon = icon(A.razorfenTotemic),
    evolvesTo = "razorfen_earthcaller", evolveItem = "razorflank_idol", evolveLevel = 18, evolveGold = 1400,
    flavor = "Buries a stone totem at each fork in the tunnels." },
  razorfen_earthcaller = { name = "Razorfen Earthcaller", short = "Earthcaller", family = "quilboar",
    attr = "nature", rarity = 3, hp = { 210, 630 }, atk = { 73, 219 }, rcv = { 21, 63 },
    active = "earthcall", leader = "rooted_defense", awakenings = { "hp_plus", "skill_boost", "enhanced_nature" },
    evolvedFrom = "razorfen_totemic", asset = "earthcaller_halmgar", icon = icon(A.razorfenIdol),
    flavor = "Knows which roots hold the roof of the Kraul in place." },
}
for key, creature in pairs(creatures) do
  creature.key, creature.maxLevel = key, ns.RarityCap[creature.rarity]
  ns.Creatures[key] = creature
end

ns.Items.razorflank_idol = { key = "razorflank_idol", name = "Razorflank's Idol", kind = "trophy",
  dungeon = "razorfen_kraul", icon = icon(A.razorfenIdol),
  flavor = "A Razorfen Totemic can use it to call to the roots under the Kraul." }

-- Each row uses its verified display and a thematic portrait. Recruit portraits match their creature cards.
local enemies = {
  razormane_scout = { name = "Razormane Scout", family = "quilboar", attr = "nature", hp = 285, atk = 38, cd = 2,
    pattern = { "stab" }, recruit = "razormane_scout", dropRate = 0.15, asset = "razormane_scout",
    flavor = "Watches the road through gaps in the thorn fence." },
  scorpid_worker = { name = "Scorpid Worker", family = "beast", attr = "nature", hp = 220, atk = 33, cd = 2,
    pattern = { "claw" }, asset = "scorpid_worker", flavor = "Digs a burrow under the warmest rocks in the valley." },
  sarkoth = { name = "Sarkoth", family = "beast", attr = "nature", hp = 880, atk = 54, cd = 2, boss = true,
    pattern = { "claw", "poison_bite" }, asset = "sarkoth", flavor = "The biggest scorpid in the valley has the best burrow." },
  burning_blade_neophyte = { name = "Burning Blade Neophyte", short = "Blade Neophyte",
    family = "humanoid", attr = "shadow", hp = 270, atk = 38, cd = 2,
    pattern = { "shadow_bolt" }, asset = "burning_blade_neophyte", flavor = "Practices curses by the cave mouth." },
  felweaver_scornn = { name = "Felweaver Scornn", family = "humanoid", attr = "shadow", hp = 790, atk = 49, cd = 2,
    elite = true, pattern = { "shadow_bolt", "curse_of_agony" }, asset = "felweaver_scornn",
    flavor = "Keeps the Burning Blade's watch in the valley." },
  kul_tiras_sailor = { name = "Kul Tiras Sailor", family = "humanoid", attr = "frost", hp = 485, atk = 65, cd = 2,
    pattern = { "slash" }, asset = "kul_tiras_sailor", flavor = "The watch at Tiragarde Keep still wears navy colors." },
  lieutenant_benedict = { name = "Lieutenant Benedict", short = "Lt. Benedict",
    family = "humanoid", attr = "holy", hp = 1570, atk = 105, cd = 2, boss = true,
    pattern = { "slash", "hide_up" }, asset = "lieutenant_benedict", flavor = "Holds the stairs to the keep's upper room." },
  bloodtalon_taillasher = { name = "Bloodtalon Taillasher", short = "Taillasher",
    family = "beast", attr = "fire", hp = 540, atk = 79, cd = 2,
    pattern = { "bite" }, asset = "bloodtalon_taillasher", flavor = "Chases anything small enough to run into a crevice." },
  durotar_thunder_lizard = { name = "Thunder Lizard", family = "beast", attr = "nature", hp = 690, atk = 86, cd = 2,
    pattern = { "trogg_lightning", "gore" }, asset = "durotar_thunder_lizard",
    flavor = "The air crackles when it scrapes against the canyon walls." },
  death_flayer = { name = "Death Flayer", family = "beast", attr = "nature", hp = 2200, atk = 120, cd = 2, boss = true,
    pattern = { "double_slash", "poison_bite" }, asset = "death_flayer",
    flavor = "Its shed claws litter the canyon floor." },
  dustwind_harpy = { name = "Dustwind Harpy", family = "harpy", attr = "nature", hp = 680, atk = 95, cd = 2,
    pattern = { "claw", "dust_slam" }, asset = "dustwind_harpy", flavor = "Drops from a ledge before the dust settles." },
  zalazane = { name = "Zalazane", family = "humanoid", attr = "shadow", hp = 3220, atk = 150, cd = 2, boss = true,
    pattern = { "shadow_bolt", "curse_of_weakness" }, asset = "zalazane",
    flavor = "The witch doctor has followed the trail inland from the Echo Isles." },

  zhevra_runner = { name = "Zhevra Runner", family = "beast", attr = "frost", hp = 1550, atk = 175, cd = 2,
    pattern = { "gore" }, asset = "zhevra_runner", flavor = "The herd splits around the Crossroads watchtower." },
  barrens_kodo = { name = "Barrens Kodo", family = "beast", attr = "nature", hp = 1950, atk = 180, cd = 2,
    pattern = { "smash" }, asset = "barrens_kodo", flavor = "Wears a path through the grass between watering holes." },
  takk_the_leaper = { name = "Takk the Leaper", family = "beast", attr = "shadow", hp = 6280, atk = 255, cd = 2,
    boss = true, pattern = { "bite", "pack_frenzy" }, asset = "takk_the_leaper",
    flavor = "Too quick to follow once it reaches the grass." },
  kolkar_wrangler = { name = "Kolkar Wrangler", family = "centaur", attr = "fire", hp = 1910, atk = 230, cd = 2,
    pattern = { "slash", "hamstring" }, asset = "kolkar_wrangler", flavor = "Drives the herd away from the banks." },
  kolkar_stormer = { name = "Kolkar Stormer", family = "centaur", attr = "nature", hp = 1780, atk = 222, cd = 2,
    pattern = { "trogg_lightning" }, recruit = "kolkar_stormer", dropRate = 0.15, asset = "kolkar_stormer",
    flavor = "Draws lightning down over the shallow end of the oasis." },
  hezrul_bloodmark = { name = "Hezrul Bloodmark", family = "centaur", attr = "fire", hp = 8450, atk = 360, cd = 2,
    boss = true, pattern = { "cleave", "demoralizing_shout" }, asset = "hezrul_bloodmark",
    flavor = "His patrol never lets the Crossroads caravans drink in peace." },
  witchwing_harpy = { name = "Witchwing Harpy", family = "harpy", attr = "nature", hp = 2120, atk = 260, cd = 2,
    pattern = { "claw", "dust_slam" }, asset = "witchwing_harpy", flavor = "Scavenges from the cliffs above the road." },
  southsea_cannoneer = { name = "Southsea Cannoneer", family = "humanoid", attr = "fire", hp = 2340, atk = 258, cd = 2,
    pattern = { "cannon_blast" }, asset = "southsea_cannoneer", flavor = "Keeps a dry fuse tucked inside his coat." },
  baron_longshore = { name = "Baron Longshore", family = "humanoid", attr = "shadow", hp = 10300, atk = 430, cd = 2,
    boss = true, pattern = { "double_slash", "hamstring" }, asset = "baron_longshore",
    flavor = "His Southsea crew raids the road out of Ratchet." },
  venture_co_mercenary = { name = "Venture Co. Mercenary", short = "Venture Merc",
    family = "goblin", attr = "shadow", hp = 2930, atk = 340, cd = 2,
    pattern = { "stab", "net" }, asset = "venture_co_mercenary", flavor = "The company pays extra to guard the southern roads." },
  baeldun_rifleman = { name = "Bael'dun Rifleman", family = "dwarf", attr = "fire", hp = 3200, atk = 365, cd = 2,
    pattern = { "cannon_blast" }, asset = "baeldun_rifleman", flavor = "Keeps watch from the rim of the dig." },
  thunderhead = { name = "Thunderhead", family = "beast", attr = "nature", hp = 3400, atk = 355, cd = 2,
    pattern = { "trogg_lightning", "gore" }, asset = "thunderhead", flavor = "The herds south of the Crossroads make the dry grass crackle." },
  hagg_taurenbane = { name = "Hagg Taurenbane", family = "quilboar", attr = "nature", hp = 6900, atk = 445, cd = 2,
    elite = true, pattern = { "gore", "rally" }, asset = "hagg_taurenbane", flavor = "A Bristleback raider waits on the southern trail." },
  prospector_khazgorm = { name = "Prospector Khazgorm", short = "Khazgorm",
    family = "dwarf", attr = "holy", hp = 13500, atk = 545, cd = 2, boss = true,
    pattern = { "pickaxe", "shield_slam" }, asset = "prospector_khazgorm", flavor = "He has put a guard on every crate from the dig." },

  razorfen_servitor = { name = "Razorfen Servitor", family = "quilboar", attr = "nature", hp = 6660, atk = 960, def = 25, cd = 2,
    pattern = { "gore" }, asset = "razorfen_servitor", flavor = "Trims the paths through the youngest roots." },
  razorfen_quilguard = { name = "Razorfen Quilguard", family = "quilboar", attr = "frost", hp = 9600, atk = 1032, def = 45, cd = 2,
    pattern = { "shield_slam", "slash" }, asset = "razorfen_quilguard", flavor = "Holds the tunnel where the roots grow close." },
  razorfen_totemic = { name = "Razorfen Totemic", family = "quilboar", attr = "nature", hp = 7260, atk = 894, def = 20, cd = 2,
    pattern = { "trogg_lightning", "mystic_mend" }, recruit = "razorfen_totemic", dropRate = 0.15, asset = "razorfen_totemic",
    flavor = "Carves stone totems in a dry pocket between the roots." },
  deaths_head_acolyte = { name = "Death's Head Acolyte", short = "Acolyte",
    family = "quilboar", attr = "shadow", hp = 8400, atk = 912, def = 20, cd = 2,
    pattern = { "shadow_bolt", "curse_of_weakness" }, asset = "deaths_head_acolyte",
    flavor = "Offers a warning to those who take the path to Jargba." },
  roogug = { name = "Roogug", family = "quilboar", attr = "nature", hp = 22920, atk = 1074, def = 35, cd = 2,
    boss = true, preemptive = "thorn_wall", pattern = { "trogg_lightning", "dust_slam" }, asset = "roogug",
    flavor = "Stands where the tangled roots give way to stone." },
  aggem_thorncurse = { name = "Aggem Thorncurse", family = "quilboar", attr = "nature", hp = 19440, atk = 1344, def = 35, cd = 2,
    boss = true, preemptive = "thorn_wall", pattern = { "gore", "thorn_wall", "trogg_lightning" }, asset = "aggem_thorncurse",
    flavor = "Knows which thorns to cut when he wants a passage sealed." },
  death_speaker_jargba = { name = "Death Speaker Jargba", short = "Jargba", family = "quilboar", attr = "shadow",
    hp = 21840, atk = 936, def = 35, cd = 1, boss = true, pattern = { "mind_blast", "shadow_bolt", "dark_mend" },
    asset = "death_speaker_jargba", flavor = "The chanting in the hall falls quiet as he turns." },
  overlord_ramtusk = { name = "Overlord Ramtusk", family = "quilboar", attr = "frost", hp = 28200, atk = 1470, def = 50, cd = 2,
    boss = true, preemptive = "thorn_wall", pattern = { "demoralizing_shout", "cleave", "smash" },
    asset = "overlord_ramtusk", flavor = "Garrisons the narrow path to the queen's den." },
  agathelos = { name = "Agathelos the Raging", short = "Agathelos",
    family = "beast", attr = "fire", hp = 29400, atk = 1620, def = 35, cd = 2, boss = true,
    pattern = { "gore", "maul" }, thresholds = { { below = 0.5, enrage = true } }, asset = "agathelos",
    flavor = "The giant boar charges as soon as it sees a clear path." },
  charlga_razorflank = { name = "Charlga Razorflank", family = "quilboar", attr = "holy",
    hp = 39000, atk = 1608, def = 40, cd = 2, boss = true, preemptive = "thorn_wall", heroicTeamAction = "thorn_crossing",
    pattern = { "trogg_lightning", "mystic_mend", "thorn_wall", "trogg_lightning" }, asset = "charlga_razorflank",
    flavor = "The Kraul's roots curl around her seat of power." },
}
for key, enemy in pairs(enemies) do
  local asset = enemy.asset:gsub("_(%w)", string.upper)
  enemy.icon = icon(assert(ns.AssetIds.creatures[asset]).icon)
  ns.Enemies[key] = enemy
end

ns.Dungeons.durotar = {
  kind = "zone", continent = "kalimdor", opensAfter = "elwynn",
  name = "Durotar", zone = "Durotar", order = 12, recommended = 6,
  blurb = "From the Valley of Trials to the ravine above Razor Hill.",
  art = { background = "durotar", icon = I .. "Achievement_Zone_Durotar" },
  stages = {
    { key = "valley_of_trials", name = "Valley of Trials", recommended = 2,
      blurb = "Sarkoth lurks among the rocks below the Burning Blade cave.",
      floors = {
        { pool = { "scorpid_worker", "burning_blade_neophyte" }, count = { 2, 2 } },
        { elite = "felweaver_scornn", pool = { "burning_blade_neophyte" }, count = { 1, 1 } },
        { boss = "sarkoth" },
      },
      rewards = { floorXp = 4, bossXp = 7, firstClearXp = 9, floorGold = 12, bossGold = 25, firstClearGold = 65 },
    },
    { key = "razor_hill", name = "Razor Hill", recommended = 4,
      blurb = "The Kul Tiras garrison holds Tiragarde Keep just off the road.",
      floors = {
        { pool = { "razormane_scout", "kul_tiras_sailor" }, count = { 2, 2 } },
        { boss = "lieutenant_benedict", adds = { "kul_tiras_sailor" } },
      },
      rewards = { floorXp = 5, bossXp = 9, firstClearXp = 11, floorGold = 14, bossGold = 30, firstClearGold = 75 },
    },
    { key = "thunder_ridge", name = "Thunder Ridge", recommended = 5,
      blurb = "Thunder lizards and scorpids stalk the floor of the canyon.",
      floors = {
        { pool = { "durotar_thunder_lizard", "bloodtalon_taillasher" }, count = { 2, 2 } },
        { boss = "death_flayer" },
      },
      rewards = { floorXp = 6, bossXp = 10, firstClearXp = 12, floorGold = 16, bossGold = 34, firstClearGold = 84 },
    },
    { main = true, name = "Drygulch Ravine" },
  },
  floors = {
    { pool = { "dustwind_harpy", "razormane_scout" }, count = { 2, 2 } },
    { boss = "zalazane", adds = { "dustwind_harpy" } },
  },
  rewards = { floorXp = 7, bossXp = 11, firstClearXp = 13, floorGold = 18, bossGold = 40, firstClearGold = 95 },
}

ns.Dungeons.barrens = {
  kind = "zone", continent = "kalimdor", opensAfter = "westfall",
  name = "The Barrens", zone = "The Barrens", order = 13, recommended = 15,
  blurb = "Follow the caravan road from the Crossroads to Bael Modan.",
  art = { background = "barrens", icon = I .. "Achievement_Zone_Barrens_01" },
  stages = {
    { key = "crossroads", name = "The Crossroads", recommended = 8,
      blurb = "Zhevra herds scatter when Takk comes out of the grass.",
      floors = {
        { pool = { "zhevra_runner", "barrens_kodo" }, count = { 2, 2 } },
        { boss = "takk_the_leaper" },
      },
      rewards = { floorXp = 8, bossXp = 12, firstClearXp = 14, floorGold = 22, bossGold = 48, firstClearGold = 110 },
    },
    { key = "stagnant_oasis", name = "The Stagnant Oasis", recommended = 10,
      blurb = "Hezrul and his Kolkar patrol keep the caravans away from the water.",
      floors = {
        { pool = { "kolkar_wrangler", "kolkar_stormer" }, count = { 2, 2 } },
        { boss = "hezrul_bloodmark", adds = { "kolkar_stormer" } },
      },
      rewards = { floorXp = 9, bossXp = 14, firstClearXp = 16, floorGold = 25, bossGold = 55, firstClearGold = 125 },
    },
    { key = "merchant_coast", name = "The Merchant Coast", recommended = 12,
      blurb = "The Southsea pirates have set up guns down the coast from Ratchet.",
      floors = {
        { pool = { "southsea_cannoneer", "witchwing_harpy" }, count = { 2, 2 } },
        { boss = "baron_longshore", adds = { "southsea_cannoneer" } },
      },
      rewards = { floorXp = 10, bossXp = 15, firstClearXp = 18, floorGold = 28, bossGold = 65, firstClearGold = 150 },
    },
    { main = true, name = "Bael Modan" },
  },
  floors = {
    { elite = "hagg_taurenbane", pool = { "thunderhead", "venture_co_mercenary" }, count = { 1, 1 } },
    { pool = { "baeldun_rifleman", "venture_co_mercenary" }, count = { 2, 2 } },
    { boss = "prospector_khazgorm", adds = { "baeldun_rifleman" } },
  },
  rewards = { floorXp = 11, bossXp = 17, firstClearXp = 20, floorGold = 32, bossGold = 80, firstClearGold = 185 },
}

ns.Dungeons.razorfen_kraul = {
  key = "razorfen_kraul", name = "Razorfen Kraul", zone = "The Barrens", order = 9, -- 8 before #76 merged
  recommended = 27, hard = true, -- #83: 24 before
  blurb = "The Razorfen have made a fortress under the brambles. Charlga rules from its deepest den.",
  advice = "Thorn walls block drag paths for two moves. Orbs behind them can still fall and match.",
  stages = {
    { key = "thorn_gate", name = "The Thorn Gate", recommended = 26,
      blurb = "Roogug guards the way under the thorns.",
      floors = {
        { pool = { "razorfen_servitor", "razorfen_totemic" }, count = { 2, 2 }, scale = 0.65 },
        { pool = { "razorfen_quilguard", "razorfen_servitor" }, count = { 2, 2 }, scale = 0.68 },
        { boss = "roogug", adds = { "razorfen_servitor" }, scale = 0.72, bossScale = 0.82 },
      },
      rewards = { floorXp = 85, bossXp = 125, firstClearXp = 160, floorGold = 46, bossGold = 130, firstClearGold = 320 },
    },
    { key = "bramblewalk", name = "The Bramblewalk", recommended = 26,
      blurb = "Aggem can close off a passage with a single cut.",
      floors = {
        { pool = { "razorfen_servitor", "razorfen_quilguard" }, count = { 2, 2 }, scale = 0.68 },
        { pool = { "razorfen_totemic", "razorfen_quilguard" }, count = { 2, 2 }, scale = 0.72 },
        { boss = "aggem_thorncurse", adds = { "razorfen_totemic" }, scale = 0.75, bossScale = 0.79 },
      },
      rewards = { floorXp = 88, bossXp = 130, firstClearXp = 165, floorGold = 48, bossGold = 135, firstClearGold = 330 },
    },
    { key = "deaths_head_hall", name = "Death's Head Hall", recommended = 27,
      blurb = "Jargba and his acolytes chant in the dark.",
      floors = {
        { pool = { "deaths_head_acolyte", "razorfen_quilguard" }, count = { 2, 2 }, scale = 0.72 },
        { pool = { "deaths_head_acolyte", "razorfen_totemic" }, count = { 2, 2 }, scale = 0.75 },
        { boss = "death_speaker_jargba", adds = { "deaths_head_acolyte" }, scale = 0.78, bossScale = 0.75 },
      },
      rewards = { floorXp = 90, bossXp = 135, firstClearXp = 170, floorGold = 50, bossGold = 140, firstClearGold = 350 },
    },
    { main = true },
  },
  floors = {
    { pool = { "razorfen_servitor", "razorfen_quilguard", "razorfen_totemic" }, count = { 2, 2 }, scale = 0.9 },
    { boss = "aggem_thorncurse", adds = { "razorfen_totemic" } },
    { boss = "death_speaker_jargba", adds = { "deaths_head_acolyte" } },
    { boss = "overlord_ramtusk", adds = { "razorfen_quilguard" } },
    { boss = "agathelos" },
    { boss = "charlga_razorflank" },
  },
  -- #77 chain insertion: the Stockade opens the Kraul, which opens Gnomeregan.
  unlock = "gnomeregan",
  -- #83: XP between the Stockade's and Gnomeregan's (the flat curve's trim lifted).
  rewards = { floorXp = 230, bossXp = 420, firstClearXp = 800, floorGold = 75, bossGold = 280, firstClearGold = 1000,
    trophy = "razorflank_idol" },
  medals = {
    cleared = { gold = 300 },
    swift = { turns = 15, gold = 450 }, -- #83: the pooled p25 at L27 (14 at L24)
    restricted = { rule = "smallTeam", text = "Bring at most 4 creatures (helper included)", gold = 450 },
  },
  art = { background = "razorfen_kraul", icon = icon(A.razorfenKraul) },
  heroic = {
    modifier = { key = "bloodmoon", hint = "kraul", name = "Bristle Fury", below = 0.55,
      text = "Enemies enrage below 55% HP. Charlga opens with a second thorn wall." },
    recommended = 28, hpMult = 1.02, atkMult = 1.02, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1000 },
  },
}
