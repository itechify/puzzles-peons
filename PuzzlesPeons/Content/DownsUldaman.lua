local ADDON, ns = ...
-- #86: Razorfen Downs and Uldaman. Loaded after Evolutions for the four-star cap.
local A = ns.AssetIds.icons
local I = "Interface\\Icons\\"
local function icon(path)
  return I .. path:match("[^\\]+$")
end

local actions = {
  web_spray = { action = "convert", name = "Web Spray", from = "heal", to = "shadow", icon = A.cryptFiend },
  fire_eye = { action = "attack", name = "Fire Eye", mult = 1.3, attr = "fire", icon = A.mordreshFireEye },
  glutton_frenzy = { action = "attack", name = "Frenzy", hits = 3, mult = 0.48, icon = A.glutton },
  ice_tomb = { action = "lock", name = "Ice Tomb", n = 4, icon = A.frostNova },
  vault_tremor = { action = "attack", name = "Vault Tremor", hits = 2, mult = 0.65, icon = A.ancientStoneKeeper },
  stone_shell = { action = "shield", name = "Stone Shell", reduce = 0.35, turns = 2, icon = A.stoneGuardian },
}
for key, def in pairs(actions) do
  def.icon = icon(def.icon)
  ns.EnemyActions[key] = def
end

local actives = {
  bone_wall = { name = "Bone Wall", cd = 5, icon = A.witheredQuilguard,
    effects = { { kind = "shield", reduce = 0.35, turns = 2 } } },
  coldbringers_grasp = { name = "Coldbringer's Grasp", cd = 6, icon = A.amnennar,
    effects = { { kind = "unlock" }, { kind = "spawn", type = "frost", n = 4 } } },
  crypt_winter = { name = "Crypt Winter", cd = 5, icon = A.amnennarPhylactery,
    effects = { { kind = "unlock" }, { kind = "spawn", type = "frost", n = 5 }, { kind = "delay", turns = 1 } } },
  stonevault_club = { name = "Stonevault Club", cd = 5, icon = A.stonevaultBrawler,
    effects = { { kind = "spawn", type = "nature", n = 4 } } },
  vault_seal = { name = "Vault Seal", cd = 6, icon = A.archaedas,
    effects = { { kind = "shield", reduce = 0.4, turns = 2 }, { kind = "spawn", type = "holy", n = 3 } } },
  titans_aegis = { name = "Titan's Aegis", cd = 5, icon = A.platesOfUldaman,
    effects = { { kind = "shield", reduce = 0.45, turns = 2 }, { kind = "spawn", type = "holy", n = 5 } } },
}
for key, def in pairs(actives) do
  def.key, def.icon = key, icon(def.icon)
  ns.Actives[key] = def
end

local leaders = {
  withered_watch = { name = "Withered Watch", effects = { { kind = "stat", family = "undead", hp = 1.25, atk = 1.6 } } },
  scourge_of_the_downs = { name = "Scourge of the Downs", effects = {
    { kind = "combos", n = 5, family = "undead", base = 1.75, atk = 2.4 } } },
  winter_host = { name = "Winter Host", effects = { { kind = "stat", family = "undead", hp = 1.3 },
    { kind = "combos", n = 5, family = "undead", base = 2, atk = 2.6 } } },
  stonevault_kin = { name = "Stonevault Kin", effects = { { kind = "stat", family = "trogg", hp = 1.25, atk = 1.6 } } },
  makers_watch = { name = "Maker's Watch", effects = { { kind = "stat", family = "mechanical", hp = 1.2 },
    { kind = "combos", n = 5, family = "mechanical", base = 1.75, atk = 2.35 } } },
  vault_eternal = { name = "Vault Eternal", effects = { { kind = "stat", family = "mechanical", hp = 1.3 },
    { kind = "combos", n = 5, family = "mechanical", base = 2, atk = 2.55 } } },
}
for key, def in pairs(leaders) do def.key = key; ns.Leaders[key] = def end

local creatures = {
  withered_quilguard = { name = "Withered Quilguard", family = "undead", attr = "shadow", rarity = 2,
    hp = { 180, 540 }, atk = { 58, 174 }, rcv = { 13, 39 },
    active = "bone_wall", leader = "withered_watch", awakenings = { "hp_plus", "enhanced_shadow" },
    icon = A.witheredQuilguard, flavor = "Still stands watch at the gong." },
  amnennar = { name = "Amnennar the Coldbringer", short = "Amnennar", family = "undead", attr = "frost", sub = "shadow",
    rarity = 3, hp = { 220, 660 }, atk = { 84, 252 }, rcv = { 20, 60 },
    active = "coldbringers_grasp", leader = "scourge_of_the_downs",
    awakenings = { "skill_boost", "enhanced_frost", "enhanced_shadow" },
    evolvesTo = "amnennar_ascended", evolveItem = "amnennar_phylactery", evolveLevel = 38, evolveGold = 2600,
    icon = A.amnennar, flavor = "Frost settles on the thorns wherever he passes." },
  amnennar_ascended = { name = "Amnennar, Crypt Lich", short = "Crypt Lich", family = "undead",
    attr = "frost", sub = "shadow", rarity = 4, hp = { 350, 1050 }, atk = { 132, 396 }, rcv = { 32, 96 },
    active = "crypt_winter", leader = "winter_host",
    awakenings = { "skill_boost", "enhanced_frost", "enhanced_shadow", "enhanced_combos" },
    evolvedFrom = "amnennar", asset = "amnennar", icon = A.amnennarPhylactery,
    flavor = "His phylactery is cold enough to burn through a glove." },
  stonevault_brawler = { name = "Stonevault Brawler", short = "Brawler", family = "trogg", attr = "nature", rarity = 2,
    hp = { 171, 513 }, atk = { 64, 192 }, rcv = { 14, 42 },
    active = "stonevault_club", leader = "stonevault_kin", awakenings = { "hp_plus", "enhanced_nature" },
    icon = A.stonevaultBrawler, flavor = "Keeps the best club in the whole dig." },
  archaedas = { name = "Archaedas", family = "mechanical", attr = "holy", sub = "nature", rarity = 3,
    hp = { 246, 738 }, atk = { 77, 231 }, rcv = { 18, 54 },
    active = "vault_seal", leader = "makers_watch", awakenings = { "hp_plus", "skill_boost", "enhanced_holy" },
    evolvesTo = "archaedas_ascended", evolveItem = "plates_of_uldaman", evolveLevel = 40, evolveGold = 3000,
    icon = A.archaedas, flavor = "Knows each sentinel in the vault by name." },
  archaedas_ascended = { name = "Archaedas, Vault Keeper", short = "Vault Keeper", family = "mechanical",
    attr = "holy", sub = "nature", rarity = 4, hp = { 392, 1176 }, atk = { 120, 360 }, rcv = { 28, 84 },
    active = "titans_aegis", leader = "vault_eternal",
    awakenings = { "hp_plus", "skill_boost", "enhanced_holy", "enhanced_nature" },
    evolvedFrom = "archaedas", asset = "archaedas", icon = A.platesOfUldaman,
    flavor = "The record of the vault is carved into his shoulders." },
}
for key, def in pairs(creatures) do
  def.key, def.maxLevel = key, ns.RarityCap[def.rarity]
  def.asset = def.asset or key
  def.icon = icon(def.icon)
  ns.Creatures[key] = def
end

ns.Items.amnennar_phylactery = { key = "amnennar_phylactery", name = "Amnennar's Phylactery", kind = "trophy",
  dungeon = "razorfen_downs", icon = icon(A.amnennarPhylactery), flavor = "A vessel for Amnennar's soul." }
ns.Items.plates_of_uldaman = { key = "plates_of_uldaman", name = "Plates of Uldaman", kind = "trophy",
  dungeon = "uldaman", icon = icon(A.platesOfUldaman), flavor = "Archaedas can still read the makers' script." }

-- Wave 9 balance: #86 sized these against leader-only teams, so with every member evolved both dungeons were 100% wins.
-- Retuned from #86's numbers (HP rounded to 50, ATK to 5): the Downs x1.95 HP, x1.6 ATK; Uldaman x1.95 HP, x1.55 ATK,
-- with Galgann and Grimlok at x0.85 of that ATK (the Peon squad wore down on their floors), Archaedas x1.15 HP and
-- x1.24 ATK on top, and the Stone Guardian and Steward x2.2 HP, x1.8 ATK. DESIGN.md "Wave 9 balance" has the rows.
local enemies = {
  withered_quilguard = { name = "Withered Quilguard", short = "Quilguard", family = "undead", attr = "shadow",
    hp = 18550, atk = 1710, def = 25, cd = 2, pattern = { "slash", "double_slash" },
    recruit = "withered_quilguard", dropRate = 0.15, icon = A.witheredQuilguard },
  withered_spearhide = { name = "Withered Spearhide", short = "Spearhide", family = "undead", attr = "shadow",
    hp = 17550, atk = 1790, def = 20, cd = 2, pattern = { "stab", "poison_bite" }, icon = A.witheredSpearhide,
    flavor = "The spear tip is slick with rot." },
  withered_battle_boar = { name = "Withered Battle Boar", short = "Battle Boar", family = "undead", attr = "shadow",
    hp = 19100, atk = 1775, def = 30, cd = 2, pattern = { "gore" }, icon = A.boar,
    flavor = "Its tusks leave grooves in the crypt floor." },
  tuten_kash = { name = "Tuten'kash", family = "undead", attr = "shadow", hp = 43700, atk = 1950,
    def = 35, cd = 1, boss = true, pattern = { "web_spray", "poison_bite", "claw" }, icon = A.cryptFiend,
    flavor = "Feels the gong through all eight feet." },
  mordresh_fire_eye = { name = "Mordresh Fire Eye", short = "Mordresh", family = "undead", attr = "fire",
    hp = 46600, atk = 1950, def = 30, cd = 1, boss = true, pattern = { "fireball", "fire_eye" }, icon = A.mordreshFireEye,
    flavor = "Keeps his fire going with bones from the pile." },
  glutton = { name = "Glutton", family = "undead", attr = "nature", hp = 54800, atk = 2305,
    def = 40, cd = 2, boss = true, pattern = { "smash", "glutton_frenzy" },
    thresholds = { { below = 0.5, action = "glutton_frenzy" } }, icon = A.glutton,
    flavor = "Three seams split every time it swings." },
  amnennar = { name = creatures.amnennar.name, short = "Amnennar", family = "undead", attr = "frost",
    hp = 83050, atk = 2320, def = 40, cd = 1, boss = true, pattern = { "frost_bolt", "ice_tomb", "chill_touch" },
    thresholds = { { below = 0.5, pattern = { "ice_tomb", "frost_bolt", "frost_arrows" } } },
    recruit = "amnennar", icon = A.amnennar },
  stonevault_brawler = { name = "Stonevault Brawler", short = "Brawler", family = "trogg", attr = "nature",
    hp = 18450, atk = 1630, def = 20, cd = 2, pattern = { "claw", "smash" },
    recruit = "stonevault_brawler", dropRate = 0.15, icon = A.stonevaultBrawler },
  shadowforge_digger = { name = "Shadowforge Digger", short = "Digger", family = "humanoid", attr = "fire",
    hp = 19900, atk = 1690, def = 25, cd = 2, pattern = { "pickaxe", "fireball" }, icon = A.shadowforgeDigger,
    flavor = "The old dig marks show where he hit solid stone." },
  stone_guardian = { name = "Stone Guardian", short = "Guardian", family = "mechanical", attr = "frost",
    hp = 19350, atk = 1655, def = 45, cd = 2, pattern = { "chill_touch", "stone_shell" }, icon = A.stoneGuardian,
    flavor = "Has stood in the same alcove since the vault was sealed." },
  stone_steward = { name = "Stone Steward", short = "Steward", family = "mechanical", attr = "holy",
    hp = 22650, atk = 1640, def = 45, cd = 2, pattern = { "vault_tremor", "smash" }, icon = A.stoneSteward,
    flavor = "Still answers to the keeper's voice." },
  revelosh = { name = "Revelosh", family = "trogg", attr = "nature", hp = 39600, atk = 1920,
    def = 30, cd = 2, boss = true, pattern = { "trogg_lightning", "chain_bolt" }, icon = A.revelosh,
    flavor = "Lightning runs from his hand into the copper inlays." },
  ironaya = { name = "Ironaya", family = "mechanical", attr = "holy", hp = 49350, atk = 2045,
    def = 40, cd = 2, boss = true, pattern = { "smash", "vault_tremor" }, icon = A.ironaya,
    flavor = "Takes one step and shakes dust from the map room ceiling." },
  obsidian_sentinel = { name = "Obsidian Sentinel", short = "Sentinel", family = "mechanical", attr = "shadow",
    hp = 38800, atk = 1845, def = 50, cd = 2, boss = true, pattern = { "smash", "stone_shell" }, icon = A.obsidianSentinel,
    flavor = "Its shoulders are chipped where picks broke against them." },
  ancient_stone_keeper = { name = "Ancient Stone Keeper", short = "Stone Keeper", family = "mechanical", attr = "nature",
    hp = 45050, atk = 1905, def = 45, cd = 2, boss = true, pattern = { "vault_tremor", "smash" }, icon = A.ancientStoneKeeper,
    flavor = "Very little of the original paint has survived." },
  galgann_firehammer = { name = "Galgann Firehammer", short = "Galgann", family = "humanoid", attr = "fire",
    hp = 39400, atk = 1370, def = 30, cd = 1, boss = true, pattern = { "fireball", "fire_eye", "double_slash" },
    icon = A.galgannFirehammer, flavor = "The miners leave the hot end of the tunnel to him." },
  grimlok = { name = "Grimlok", family = "trogg", attr = "nature", hp = 43100, atk = 1765,
    def = 35, cd = 2, boss = true, pattern = { "trogg_lightning", "murloc_spear" }, icon = A.grimlok,
    flavor = "Every trogg here knows the sound of his spear on the wall." },
  archaedas = { name = "Archaedas", family = "mechanical", attr = "holy", hp = 99550, atk = 2275,
    def = 55, cd = 2, boss = true, pattern = { "vault_tremor", "smash", "smash" }, recruit = "archaedas", icon = A.archaedas },
}
for key, def in pairs(enemies) do
  def.asset, def.icon = key, icon(def.icon)
  if def.recruit then def.flavor = creatures[def.recruit].flavor end
  ns.Enemies[key] = def
end

-- The gong floor saves its sentry and Tuten'kash in the normal enemy slots. See Core/Run.lua.
local function gong(scale, bossScale)
  return { boss = "tuten_kash", adds = { "withered_quilguard" }, scale = scale, bossScale = bossScale,
    gong = { orbs = 5, gold = 200 } }
end

ns.Dungeons.razorfen_downs = {
  key = "razorfen_downs", name = "Razorfen Downs", zone = "The Barrens", order = 15, -- after the Scarlet Cathedral (14)
  recommended = 38, hard = true,
  blurb = "The Scourge has raised the Razorfen dead. Amnennar waits under the frozen thorns.",
  advice = "Match 5 or more Holy orbs in one set to ring the gong and draw out Tuten'kash early for bonus gold.",
  stages = {
    { key = "the_gong", name = "The Gong", recommended = 35,
      blurb = "A lone quilguard watches over the gong.",
      floors = {
        { pool = { "withered_spearhide", "withered_quilguard" }, count = { 2, 2 }, scale = 0.72 },
        { pool = { "withered_battle_boar", "withered_spearhide" }, count = { 2, 2 }, scale = 0.78 },
        gong(0.9, 0.8),
      },
      rewards = { floorXp = 130, bossXp = 190, firstClearXp = 320, floorGold = 58, bossGold = 160, firstClearGold = 400 },
    },
    { key = "bone_pile", name = "The Bone Pile", recommended = 36,
      blurb = "Mordresh tends the fire among the bones.",
      floors = {
        { pool = { "withered_quilguard", "withered_spearhide" }, count = { 2, 2 }, scale = 0.78 },
        { pool = { "withered_spearhide", "withered_battle_boar" }, count = { 2, 2 }, scale = 0.83 },
        { boss = "mordresh_fire_eye", adds = { "withered_spearhide" }, scale = 0.75, bossScale = 0.85 },
      },
      rewards = { floorXp = 140, bossXp = 210, firstClearXp = 340, floorGold = 60, bossGold = 170, firstClearGold = 430 },
    },
    { key = "gluttons_run", name = "Glutton's Run", recommended = 37,
      blurb = "Glutton patrols the ramp up to Amnennar's hold.",
      floors = {
        { pool = { "withered_battle_boar", "withered_quilguard" }, count = { 2, 2 }, scale = 0.83 },
        { pool = { "withered_spearhide", "withered_battle_boar" }, count = { 2, 2 }, scale = 0.88 },
        { boss = "glutton", bossScale = 0.9 },
      },
      rewards = { floorXp = 150, bossXp = 220, firstClearXp = 360, floorGold = 62, bossGold = 185, firstClearGold = 460 },
    },
    { main = true },
  },
  floors = {
    { pool = { "withered_battle_boar", "withered_quilguard", "withered_spearhide" }, count = { 2, 2 } },
    gong(1, 1),
    { boss = "mordresh_fire_eye", adds = { "withered_spearhide" }, scale = 0.85 },
    { boss = "glutton" },
    { boss = "amnennar" },
  },
  unlock = "uldaman", -- #86: the Downs open the dig.
  rewards = { floorXp = 360, bossXp = 680, firstClearXp = 1350, floorGold = 92, bossGold = 360, firstClearGold = 1250,
    trophy = "amnennar_phylactery" },
  medals = {
    cleared = { gold = 350 }, swift = { turns = 14, gold = 500 }, -- wave 9 balance: mean p25 at L38, plus 1 (12 before)
    restricted = { rule = "smallTeam", text = "Bring at most 4 creatures (helper included)", gold = 500 },
  },
  art = { background = "razorfen_downs", icon = icon(A.razorfenDowns) },
  heroic = {
    modifier = { key = "fallout", hint = "downs_grave_rot", name = "Grave Rot", weight = 0.025,
      text = "Blight orbs fall in with the rest. Amnennar opens with Ice Tomb." },
    hazards = { amnennar = { "ice_tomb" } },
    recommended = 39, hpMult = 1.12, atkMult = 1.12, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1100 },
  },
}

ns.Dungeons.uldaman = {
  -- Wave 9 balance: 39, 40 before (its lead-up stages and Heroic moved down with it): the slowest squad, Kobold,
  -- reached it after hour 20 on three seeds of four. See DESIGN.md "Wave 9 balance".
  key = "uldaman", name = "Uldaman", zone = "Badlands", order = 16, recommended = 39, hard = true,
  blurb = "Troggs and Dark Iron miners have broken into a Titan vault. Archaedas is still at his post.",
  advice = "Archaedas wakes two stone guardians as his health falls. Leave time to take them down.",
  stages = {
    { key = "the_dig", name = "The Dig", recommended = 37,
      blurb = "Revelosh has driven the miners back from the map chamber.",
      floors = {
        { pool = { "stonevault_brawler", "shadowforge_digger" }, count = { 2, 2 }, scale = 0.8 },
        { pool = { "stonevault_brawler", "shadowforge_digger" }, count = { 2, 2 }, scale = 0.87 },
        { boss = "revelosh", adds = { "stonevault_brawler" }, scale = 0.75, bossScale = 0.86 },
      },
      rewards = { floorXp = 155, bossXp = 235, firstClearXp = 390, floorGold = 65, bossGold = 193, firstClearGold = 480 },
    },
    { key = "map_chamber", name = "The Map Chamber", recommended = 38,
      blurb = "Ironaya guards the passage from the map room to the city below.",
      floors = {
        { pool = { "stonevault_brawler", "shadowforge_digger" }, count = { 2, 2 }, scale = 0.88 },
        { boss = "obsidian_sentinel", bossScale = 0.8 },
        { boss = "ironaya", bossScale = 0.88 },
      },
      rewards = { floorXp = 160, bossXp = 245, firstClearXp = 420, floorGold = 68, bossGold = 200, firstClearGold = 510 },
    },
    { key = "hall_of_crafters", name = "Hall of Crafters", recommended = 38,
      blurb = "Galgann's crew is prying stones loose in the old workshops.",
      floors = {
        { pool = { "shadowforge_digger", "stonevault_brawler" }, count = { 2, 2 }, scale = 0.92 },
        { boss = "ancient_stone_keeper", bossScale = 0.85 },
        { boss = "galgann_firehammer", adds = { "shadowforge_digger" }, scale = 0.75, bossScale = 0.88 },
      },
      rewards = { floorXp = 165, bossXp = 255, firstClearXp = 440, floorGold = 70, bossGold = 210, firstClearGold = 530 },
    },
    { main = true },
  },
  floors = {
    { boss = "revelosh", adds = { "stonevault_brawler" }, scale = 0.85 },
    { boss = "ironaya" },
    { boss = "obsidian_sentinel" },
    { boss = "ancient_stone_keeper" },
    { boss = "galgann_firehammer", adds = { "shadowforge_digger" }, scale = 0.85 },
    { boss = "grimlok", adds = { "stonevault_brawler" }, scale = 0.85 },
    { boss = "archaedas", guardians = {
      { key = "stone_guardian", below = 0.7, heroicBelow = 0.85 },
      { key = "stone_steward", below = 0.35, heroicBelow = 0.6 },
    } },
  },
  rewards = { floorXp = 350, bossXp = 730, firstClearXp = 1550, floorGold = 94, bossGold = 400, firstClearGold = 1450,
    trophy = "plates_of_uldaman" },
  unlock = "sunken_temple", -- #92: the wave 10 merge redirects this link to Zul'Farrak.
  medals = {
    cleared = { gold = 400 }, swift = { turns = 19, gold = 550 }, -- wave 9 balance: the same at L39 (14 before)
    restricted = { rule = "smallTeam", text = "Bring at most 4 creatures (helper included)", gold = 550 },
  },
  art = { background = "uldaman", icon = icon(A.uldaman) },
  heroic = {
    modifier = { key = "earlyGuardians", name = "Vault Alarm",
      text = "Archaedas calls his guardians earlier, at 85% and 60% health." },
    -- Wave 9 balance: x1 (1.07 / 1.05 before); the retune lifted the normal dungeon, so Vault Alarm carries the Heroic.
    recommended = 40, hpMult = 1, atkMult = 1, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    medal = { gold = 1200 },
  },
}
