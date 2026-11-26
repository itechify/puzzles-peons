local ADDON, ns = ...
-- #92: the endgame's last two dungeons.
local A = ns.AssetIds.icons
local function icon(key)
  return "Interface\\Icons\\" .. A[key]:match("[^\\]+$")
end

local actions = {
  temple_stone_fist = { action = "attack", name = "Stone Fist", mult = 1.45, icon = icon("atalalarion") },
  temple_healing_ward = { action = "heal", name = "Healing Ward", pct = 0.12, icon = icon("jammalan") },
  temple_dream_breath = { action = "clouds", name = "Dream Breath", w = 2, h = 2, turns = 2, icon = icon("dreamscythe") },
  temple_siphon_flame = { action = "convert", name = "Siphon Flame", from = "fire", to = "shadow", icon = icon("avatar_hakkar") },
  temple_bloodfire = { action = "absorb", name = "Bloodfire Ward", attr = "fire", turns = 2, icon = icon("avatar_hakkar") },
  temple_blood_burst = { action = "attack", name = "Blood of Hakkar", mult = 2.65, attr = "shadow",
    icon = icon("avatar_hakkar") },
  depths_whirlwind = { action = "attack", name = "Whirlwind", hits = 3, mult = 0.5, spin = 4, spinTurns = 2,
    icon = icon("gorosh") },
  depths_lava_burst = { action = "attack", name = "Lava Burst", mult = 1.6, attr = "fire", icon = icon("lord_incendius") },
  depths_stoke = { action = "absorb", name = "Stoke the Forge", attr = "fire", turns = 2, icon = icon("lord_incendius") },
  -- Wave 10 balance: a fourth action in the Emperor's opening pattern (above half health; the Ironfoe pattern below half
  -- is unchanged). It delays every skill 2 turns, so the squads that live on shield and heal actives (Kobold) feel it, and
  -- he hits on two actions of four instead of two of three there (Peon wore down here).
  depths_decree = { action = "skillDelay", name = "Imperial Decree", amount = 2, icon = icon("emperor_thaurissan") },
  depths_avatar = { action = "shield", name = "Avatar of Flame", reduce = 0.35, turns = 2, icon = icon("emperor_thaurissan") },
  depths_holy_fire = { action = "attack", name = "Holy Fire", mult = 1.3, attr = "holy", icon = icon("princess_moira") },
  depths_ironfoe = { action = "attack", name = "Ironfoe", hits = 3, mult = 0.62, icon = icon("emperor_thaurissan") },
}
for key, def in pairs(actions) do ns.EnemyActions[key] = def end

local flavors = {
  atalai_priest = "The candles on his altar burn below the waterline.",
  atalai_deathwalker = "Keeps swamp weeds off the feet of the statues.",
  atalalarion = "The last statue's light wakes him from his vigil.",
  jammalan = "He reads the bones while Ogom guards the door.",
  ogom = "Has stood at the Prophet's elbow for longer than anyone remembers.",
  temple_weaver = "Often circles back through his own cloud.",
  dreamscythe = "The stone goes quiet when she stops beating her wings.",
  hazzas = "His breath freezes water on the stairs.",
  morphaz = "The stone is pitted where he sleeps.",
  shade_eranikus = "Even asleep, he sees who enters the temple.",
  avatar_hakkar = "The blood in the altar pulses in time with his wings.",
  anvilrage_warden = "Can tell who is out of their cell by the sound of their steps.",
  shadowforge_flame_keeper = "Carries a flame from the Lyceum to light the next brazier.",
  brd_bloodhound = "Knows every scent in the Detention Block.",
  gerstahn = "Keeps the keys on a short chain at her belt.",
  gorosh = "The crowd steps back when he starts to turn.",
  grizzle = "Hardly notices the gate opening behind him.",
  eviscerator = "Scratches at the grating until it opens.",
  okthor = "There is frost on the gate before he steps through.",
  plugger = "Wants the next round paid for in advance.",
  hurley = "He keeps a tally of every missing keg.",
  lord_incendius = "His coals stay lit underwater.",
  emperor_thaurissan = "He won't leave without Moira.",
  princess_moira = "Her eyes are on Dagran from the moment the gate opens.",
}

local function enemy(key, name, short, family, attr, hp, atk, cd, pattern, boss, extra)
  local def = extra or {}
  def.key, def.name, def.short, def.family, def.attr = key, name, short, family, attr
  def.hp, def.atk, def.cd, def.pattern, def.boss = hp, atk, cd, pattern, boss
  def.def, def.asset, def.icon = boss and 42 or 26, key, icon(key)
  def.flavor = flavors[key]
  ns.Enemies[key] = def
end

enemy("atalai_priest", "Atal'ai Priest", "Priest", "humanoid", "shadow", 23500, 1550, 2, { "shadow_bolt" })
enemy("atalai_deathwalker", "Atal'ai Deathwalker", "Deathwalker", "humanoid", "holy", 26000, 1575, 2, { "slash", "double_slash" })
enemy("atalalarion", "Atal'alarion", nil, "humanoid", "holy", 57000, 2375, 2, { "temple_stone_fist", "smash" }, true)
enemy("jammalan", "Jammal'an the Prophet", "Jammal'an", "humanoid", "holy", 61500, 1625, 1, { "smash", "temple_healing_ward" }, true)
enemy("ogom", "Ogom the Wretched", "Ogom", "undead", "shadow", 30500, 1175, 2, { "shadow_bolt", "chill_touch" }, true)
enemy("temple_weaver", "Weaver", nil, "dragon", "shadow", 39000, 1975, 2, { "temple_dream_breath", "claw" }, true)
enemy("dreamscythe", "Dreamscythe", nil, "dragon", "holy", 38500, 1975, 2, { "claw", "temple_dream_breath" }, true)
enemy("hazzas", "Hazzas", nil, "dragon", "frost", 39000, 1975, 2, { "frost_bolt", "claw" }, true)
enemy("morphaz", "Morphaz", nil, "dragon", "nature", 38500, 2125, 2, { "poison_bite", "claw" }, true)
enemy("shade_eranikus", "Shade of Eranikus", "Eranikus", "dragon", "shadow", 70500, 2050, 2,
  { "shadow_bolt", "temple_dream_breath", "double_slash" }, true)
enemy("avatar_hakkar", "Avatar of Hakkar", "Hakkar", "undead", "shadow", 125000, 1800, 1,
  { "shadow_bolt", "temple_siphon_flame", "poison_bite" }, true,
  { heroicPreemptive = "temple_bloodfire", thresholds = { { below = 0.55, action = "temple_bloodfire" } } })

enemy("anvilrage_warden", "Anvilrage Warden", "Warden", "humanoid", "holy", 30500, 1825, 2,
  { "slash", "double_slash" })
enemy("shadowforge_flame_keeper", "Shadowforge Flame Keeper", "Flame Keeper", "humanoid", "fire", 29500, 1500, 2, { "fireball" })
enemy("brd_bloodhound", "Bloodhound", nil, "beast", "shadow", 26500, 1425, 2, { "bite" })
enemy("gerstahn", "High Interrogator Gerstahn", "Gerstahn", "humanoid", "shadow", 66500, 1925, 2,
  { "shadow_bolt", "weaken_team" }, true)
enemy("gorosh", "Gorosh the Dervish", "Gorosh", "humanoid", "fire", 82000, 1725, 2, { "depths_whirlwind", "slash" }, true)
enemy("grizzle", "Grizzle", nil, "humanoid", "holy", 86500, 1775, 2, { "smash", "temple_stone_fist" }, true)
enemy("eviscerator", "Eviscerator", nil, "beast", "shadow", 77000, 1775, 2, { "double_slash", "poison_bite" }, true)
enemy("okthor", "Ok'thor the Breaker", "Ok'thor", "humanoid", "frost", 74500, 1875, 2, { "frost_bolt", "frost_arrows" }, true)
enemy("plugger", "Plugger Spazzring", "Plugger", "humanoid", "shadow", 64000, 1700, 2, { "shadow_bolt", "fireball" }, true)
enemy("hurley", "Hurley Blackbreath", "Hurley", "humanoid", "fire", 45000, 1725, 2, { "fireball", "double_slash" }, true)
enemy("lord_incendius", "Lord Incendius", "Incendius", "elemental", "fire", 91000, 2275, 2,
  { "fireball", "depths_lava_burst", "hide_up" }, true, { heroicPreemptive = "depths_stoke" })
enemy("emperor_thaurissan", "Emperor Dagran Thaurissan", "Thaurissan", "dwarf", "fire", 140000, 2025, 2,
  { "depths_avatar", "depths_decree", "depths_ironfoe", "fireball" }, true,
  { firstCd = 1, thresholds = { { below = 0.5, pattern = { "depths_ironfoe", "fireball" } } } })
enemy("princess_moira", "Princess Moira Bronzebeard", "Moira", "humanoid", "holy", 33000, 1375, 2,
  { "depths_holy_fire", "holy_light" })

-- Recruits keep the encounter model through their trophy evolution.
local function recruit(key, sub, active, effects, trophy, title, evolvedEffects, evolvedFlavor)
  local en = ns.Enemies[key]
  local family = en.family
  local crown = key .. "_ascended"
  local upgraded = active .. "_ascended"
  local function form(id, name, rarity, hp, atk, rcv, skill, art, words)
    ns.Creatures[id] = { key = id, name = name, short = en.short, asset = key, family = family, attr = en.attr, sub = sub,
      rarity = rarity, maxLevel = ns.RarityCap[rarity], hp = hp, atk = atk, rcv = rcv, active = skill, leader = id,
      icon = art, flavor = words, awakenings = { "skill_boost", "enhanced_" .. en.attr, "enhanced_" .. sub } }
    local leadEffects = {
      { kind = "stat", attr = en.attr, hp = rarity == 4 and 1.35 or 1.2 },
      { kind = "combos", attr = en.attr, n = 5, base = rarity == 4 and 2 or 1.65, atk = rarity == 4 and 2.4 or 2.05 },
    }
    if rarity == 4 then
      leadEffects[3] = { kind = "combos", family = family, attr = en.attr, n = 5, atk = 1.075 }
    end
    ns.Leaders[id] = { key = id, name = rarity == 4 and evolvedEffects.leader or effects.leader, effects = leadEffects }
    return ns.Creatures[id]
  end
  ns.Actives[active] = { key = active, name = effects.name, cd = 6, icon = en.icon, effects = effects }
  ns.Actives[upgraded] = { key = upgraded, name = evolvedEffects.name, cd = 5, icon = icon(trophy), effects = evolvedEffects }
  local base = form(key, en.name, 3, { 250, 750 }, { 95, 285 }, { 20, 60 }, active, en.icon, en.flavor)
  base.evolvesTo, base.evolveItem, base.evolveLevel, base.evolveGold = crown, trophy, 40, 4200
  base.limited = true -- These recruits come from their encounters.
  local evolved = form(crown, title, 4, { 390, 1170 }, { 146, 438 }, { 32, 96 }, upgraded, icon(trophy), evolvedFlavor)
  evolved.evolvedFrom = key
  evolved.awakenings[4] = "enhanced_combos"
  en.recruit = key
end

recruit("shade_eranikus", "nature", "dream_breath", { name = "Dream Breath", leader = "Sleeping Watch", { kind = "delay", turns = 1 },
    { kind = "spawn", type = "shadow", n = 3 } }, "temple_seal", "Eranikus, Emerald Shade",
  { name = "Emerald Dream", leader = "Keeper of the Dream", { kind = "delay", turns = 1 }, { kind = "unlock" },
    { kind = "spawn", type = "shadow", n = 6 } },
  "Somewhere beneath the shade, a green dragon is still dreaming.")
recruit("lord_incendius", "shadow", "living_coal", { name = "Living Coal", leader = "Stoke the Embers",
    { kind = "spawn", type = "fire", n = 5 } }, "ember_of_incendius", "Incendius, Forge Lord",
  { name = "Open the Forge", leader = "Firelord's Vassal", { kind = "unlock" }, { kind = "spawn", type = "fire", n = 6 },
    { kind = "buff", attr = "fire", atkMult = 1.5, turns = 2 } }, "He still answers to the Firelord.")
recruit("emperor_thaurissan", "holy", "hand_of_iron", { name = "Hand of Iron", leader = "Throne of Cinders",
    { kind = "shield", reduce = 0.4, turns = 2 }, { kind = "spawn", type = "fire", n = 3 } },
  "imperial_seal", "Thaurissan, Dark Iron Emperor",
  { name = "Imperial Guard", leader = "Dark Iron Dynasty", { kind = "shield", reduce = 0.5, turns = 2 },
    { kind = "spawn", type = "fire", n = 6 } },
  "The furnace in his throne room has never gone cold.")

local function trophy(key, name, dungeon, flavor)
  ns.Items[key] = { key = key, name = name, kind = "trophy", dungeon = dungeon, icon = icon(key), flavor = flavor }
end
trophy("temple_seal", "Seal of the Sunken Temple", "sunken_temple", "The seal is warm on the side that faces the dream.")
trophy("ember_of_incendius", "Ember of Incendius", "blackrock_depths", "It leaves a scorch mark on stone.")
trophy("imperial_seal", "Dark Iron Imperial Seal", "blackrock_depths", "The Emperor's mark is still sharp.")

local function pack(a, b, scale, scenery)
  return { pool = { a, b }, count = { 2, 2 }, scale = scale, scenery = scenery }
end

local function statues(scale)
  return { boss = "atalalarion", adds = { "atalai_deathwalker" }, scale = scale, bossScale = scale,
    statues = { "nature", "frost", "holy" }, scenery = "temple_statues" }
end

local function stage(key, name, level, blurb, floors, background)
  return { key = key, name = name, recommended = level, blurb = blurb, floors = floors,
    art = background and { background = background, icon = icon("blackrock_depths") } or nil,
    rewards = { floorXp = 235, bossXp = 460, firstClearXp = 780, floorGold = 115, bossGold = 300, firstClearGold = 750 } }
end

local temple = "sunken_temple"
local depths = "blackrock_depths"
ns.Dungeons[temple] = {
  key = temple, name = "The Sunken Temple", zone = "Swamp of Sorrows", order = 19, recommended = 48, hard = true, -- wave 10 merge: after Maraudon (18)
  blurb = "The Atal'ai still tend the altars under the swamp. The green dragons guard what sleeps below.",
  advice = "Match Nature, Frost, then Holy on separate turns to open the statue circle. Heal matches drain Hakkar's blood.",
  art = { background = temple, icon = icon(temple) },
  stages = {
    stage("statue_circle", "The Statue Circle", 46, "The statues light in order. The last one calls Atal'alarion.",
      { pack("atalai_priest", "atalai_deathwalker", 0.79), statues(0.78) }),
    stage("atalai_sanctum", "The Atal'ai Sanctum", 46, "Ogom keeps watch while the Prophet reads the bones.",
      { pack("atalai_priest", "atalai_deathwalker", 0.88), { boss = "jammalan", adds = { "ogom" }, scale = 0.83, bossScale = 0.83 } }),
    stage("dreaming_vault", "The Dreaming Vault", 47, "Four drakes keep the way to Eranikus.",
      { { boss = "temple_weaver", adds = { "dreamscythe" }, scale = 0.76, bossScale = 0.76 },
        { boss = "hazzas", adds = { "morphaz" }, scale = 0.78, bossScale = 0.78 },
        { boss = "shade_eranikus", bossScale = 0.84 } }),
    { main = true },
  },
  floors = {
    statues(1),
    { boss = "jammalan", adds = { "ogom" } },
    { boss = "temple_weaver", adds = { "dreamscythe" } },
    { boss = "hazzas", adds = { "morphaz" } },
    { boss = "shade_eranikus" },
    { boss = "avatar_hakkar", blood = { cap = 3, heroicCap = 2 }, scenery = "temple_blood" },
  },
  unlock = depths, -- #92: the Temple opens the finale.
  rewards = { floorXp = 595, bossXp = 920, firstClearXp = 2100, floorGold = 130, bossGold = 560, firstClearGold = 2000,
    trophy = "temple_seal" },
  medals = {
    cleared = { gold = 525 }, swift = { turns = 23, gold = 700 }, -- wave 10: the squads' mean p25 at L48 (18, 25, 22), plus one
    restricted = { rule = "smallTeam", text = "Bring at most 4 creatures (helper included)", gold = 700 },
  },
  heroic = { recommended = 49, hpMult = 1.05, atkMult = 1.05, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    modifier = { key = "templeBlood", name = "Blood Rising", text = "Hakkar opens with Fire absorb. Match Heal every two turns." },
    medal = { gold = 1550 } },
}

local challengers = { "gorosh", "grizzle", "eviscerator", "okthor" }
local function ring(scale)
  return { bossPool = challengers, bossScale = scale, scenery = "depths_ring" }
end

-- A short replay with a different opponent gives teams an alternative to farming before the throne.
local ringStage = stage("ring_of_law", "The Ring of Law", 48, "The gate stays shut until the challenger falls.",
  { pack("anvilrage_warden", "brd_bloodhound", 0.77), ring(0.78) }, "depths_ring")
ringStage.rewards.floorXp, ringStage.rewards.bossXp = 550, 950

ns.Dungeons[depths] = {
  key = depths, name = "Blackrock Depths", zone = "Blackrock Mountain", order = 20, recommended = 50, hard = true, -- wave 10 merge: after the Temple
  blurb = "The road through Shadowforge City leads from the prison gates to the Emperor's throne.",
  advice = "The Ring draws a challenger each run. Defeat Thaurissan before Moira steps in to spare her.",
  art = { background = depths, icon = icon(depths) },
  stages = {
    stage("detention_block", "The Detention Block", 48, "Gerstahn has the cell keys.",
      { pack("anvilrage_warden", "brd_bloodhound", 0.8), { boss = "gerstahn", bossScale = 0.86 } }),
    ringStage,
    stage("grim_guzzler", "The Grim Guzzler", 49, "Hurley won't take kindly to anyone touching his kegs.",
      { pack("anvilrage_warden", "shadowforge_flame_keeper", 0.82), { boss = "plugger", adds = { "hurley" }, scale = 0.76,
        bossScale = 0.79, scenery = "depths_tavern" } }, "depths_tavern"),
    stage("the_lyceum", "The Lyceum", 49, "Follow the torchbearers to the locked gates.",
      { pack("anvilrage_warden", "shadowforge_flame_keeper", 0.86), { boss = "lord_incendius", bossScale = 0.88 } }, "depths_lyceum"),
    { main = true, name = "The Imperial Seat" },
  },
  floors = {
    { boss = "gerstahn", adds = { "brd_bloodhound" }, scale = 0.8, bossScale = 0.9 },
    ring(0.82),
    { boss = "plugger", adds = { "hurley" }, scale = 0.8, bossScale = 0.82, scenery = "depths_tavern" },
    { boss = "lord_incendius", adds = { "shadowforge_flame_keeper" }, scale = 0.74, bossScale = 0.83, scenery = "depths_lyceum" },
    { boss = "emperor_thaurissan", waiting = { "princess_moira" }, moira = { turns = 5, heroicTurns = 3 },
      scenery = "depths_throne" },
  },
  rewards = { floorXp = 730, bossXp = 1160, firstClearXp = 2650, floorGold = 150, bossGold = 700, firstClearGold = 2800,
    trophy = "imperial_seal", trophy2 = "ember_of_incendius" },
  medals = {
    cleared = { gold = 650 }, swift = { turns = 17, gold = 850 }, -- wave 10 balance: 15 before the Imperial Decree
    restricted = { rule = "smallTeam", text = "Bring at most 4 creatures (helper included)", gold = 850 },
  },
  heroic = { recommended = 50, hpMult = 1.1, atkMult = 1.2, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
    modifier = { key = "depthsImperial", name = "Imperial Guard", text = "Incendius opens with Fire absorb. Moira joins after three turns." },
    medal = { gold = 1850 } },
}
