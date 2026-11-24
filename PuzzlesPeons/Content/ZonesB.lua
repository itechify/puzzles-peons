local ADDON, ns = ...
-- Zones, part B (#70): Duskwood and the Wetlands. Pure data, on the contract in Core/Zones.lua (kind = "zone", outside
-- ns.DungeonOrder). Both open after the Deadmines, the last chain dungeon below their bands (16 and 18). Loaded after
-- Content/Zones.lua. Classic NPC displays are checked by build_assets.py.
local I = "Interface\\Icons\\"

ns.Actives.nightbane_hex = { name = "Nightbane Hex", cd = 5, icon = I .. "Spell_Shadow_CurseOfTounges",
  effects = { { kind = "convert", from = "holy", to = "shadow" } } }
ns.Leaders.nightbane_hunt = { name = "Nightbane Hunt",
  effects = { { kind = "stat", family = "worgen", hp = 1.2, atk = 1.6 } } }
ns.Actives.marsh_mend = { name = "Marsh Mend", cd = 6, icon = I .. "Spell_Nature_HealingWay",
  effects = { { kind = "heal", rcvMult = 2 }, { kind = "spawn", type = "heal", n = 2 } } }
ns.Leaders.bluegill_tide = { name = "Bluegill Tide",
  effects = { { kind = "stat", attr = "nature", hp = 1.15, atk = 1.5 } } }

local enemies = {
  duskwood_flesh_eater = { name = "Flesh Eater", family = "undead", attr = "shadow", hp = 4800, atk = 590, def = 15, cd = 2,
    pattern = { "claw", "bite" }, asset = "duskwood_flesh_eater", icon = I .. "Spell_Shadow_UnholyFrenzy",
    flavor = "Waits under the churchyard stones until nightfall." },
  duskwood_eliza = { name = "Eliza", family = "undead", attr = "fire", hp = 20200, atk = 870, def = 25, cd = 2,
    boss = true, pattern = { "fireball", "claw" },
    asset = "duskwood_eliza", icon = I .. "Spell_Shadow_DeathCoil",
    flavor = "The shack door is the only thing keeping her in." },
  duskwood_lupos = { name = "Lupos", family = "beast", attr = "shadow", hp = 22300, atk = 870, def = 15, cd = 2,
    boss = true, pattern = { "bite", "maul" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "duskwood_lupos", icon = I .. "Ability_Hunter_AnimalHandler",
    flavor = "Follows the scent of blood through the orchard." },
  nightbane_dark_runner = { name = "Nightbane Dark Runner", short = "Dark Runner", family = "worgen", attr = "shadow",
    hp = 5200, atk = 630, def = 15, cd = 2, pattern = { "claw", "maul" },
    asset = "nightbane_dark_runner", icon = I .. "Ability_Druid_Cower",
    flavor = "Hunts along the ditch where the lantern light runs out." },
  nightbane_shadow_weaver = { name = "Nightbane Shadow Weaver", short = "Shadow Weaver", family = "worgen",
    attr = "shadow", hp = 4400, atk = 580, def = 10, cd = 2,
    pattern = { "shadow_bolt", "curse_of_weakness" }, recruit = "nightbane_shadow_weaver", dropRate = 0.15,
    asset = "nightbane_shadow_weaver", icon = I .. "Spell_Shadow_CurseOfTounges",
    flavor = "Works a hex from the mouth of the mine." },
  duskwood_fenros = { name = "Fenros", family = "worgen", attr = "frost", hp = 20700, atk = 1050, def = 30, cd = 2,
    boss = true, pattern = { "frost_bolt", "fire_nova", "claw" },
    asset = "duskwood_fenros", icon = I .. "Ability_Creature_Cursed_02",
    flavor = "Keeps the pack between the mine and the road." },

  bluegill_warrior = { name = "Bluegill Warrior", family = "murloc", attr = "frost", hp = 5300, atk = 665, def = 20, cd = 2,
    pattern = { "murloc_spear", "bite" }, asset = "bluegill_warrior", icon = I .. "INV_Spear_03",
    flavor = "Guards the shallows with a spear made from a broken oar." },
  bluegill_oracle = { name = "Bluegill Oracle", family = "murloc", attr = "nature", hp = 4700, atk = 610, def = 10, cd = 2,
    pattern = { "bite", "mystic_mend" }, recruit = "bluegill_oracle", dropRate = 0.15,
    asset = "bluegill_oracle", icon = I .. "Spell_Nature_HealingWay",
    flavor = "Knows when the tide will hide the Bluegills' tracks." },
  wetlands_gobbler = { name = "Gobbler", family = "murloc", attr = "frost", hp = 21800, atk = 850, def = 20, cd = 2,
    boss = true, pattern = { "murloc_spear", "maul" }, thresholds = { { below = 0.5, enrage = true } },
    asset = "wetlands_gobbler", icon = I .. "INV_Spear_04",
    flavor = "Hides in the marsh until the harbor boats come in." },
  dun_modr_saboteur = { name = "Dark Iron Saboteur", short = "Saboteur", family = "dwarf", attr = "fire",
    hp = 5600, atk = 700, def = 20, cd = 2, pattern = { "stab", "fireball" },
    asset = "dun_modr_saboteur", icon = I .. "Ability_Rogue_Feint",
    flavor = "Knows where the bridge stones are weakest." },
  dun_modr_demolitionist = { name = "Dark Iron Demolitionist", short = "Demolitionist", family = "dwarf", attr = "fire",
    hp = 5900, atk = 695, def = 25, cd = 2, pattern = { "fireball", "fire_nova" },
    asset = "dun_modr_demolitionist", icon = I .. "INV_Weapon_ShortBlade_02",
    flavor = "Carries spare fuses in the lining of his coat." },
  dun_modr_balgaras = { name = "Balgaras the Foul", short = "Balgaras", family = "dwarf", attr = "shadow",
    hp = 24500, atk = 930, def = 20, cd = 2, boss = true, pattern = { "shadow_bolt", "curse_of_agony", "shadow_bolt" },
    asset = "dun_modr_balgaras", icon = I .. "Spell_Shadow_ShadowPact",
    flavor = "Lets his soldiers hold the bridge while he practices his curses." },
  dragonmaw_raider = { name = "Dragonmaw Raider", family = "humanoid", attr = "fire", hp = 6050, atk = 745, def = 25, cd = 2,
    pattern = { "slash", "cleave" }, asset = "dragonmaw_raider", icon = I .. "Ability_Warrior_Charge",
    flavor = "Rides down anyone who gets past the camp stakes." },
  dragonmaw_shadowwarder = { name = "Dragonmaw Shadowwarder", short = "Shadowwarder", family = "humanoid", attr = "shadow",
    hp = 5500, atk = 700, def = 10, cd = 2, pattern = { "shadow_bolt", "curse_of_weakness" },
    asset = "dragonmaw_shadowwarder", icon = I .. "Spell_Shadow_BurningSpirit",
    flavor = "Keeps watch on the mountain road after sundown." },
  dragonmaw_nekrosh = { name = "Chieftain Nek'rosh", short = "Nek'rosh", family = "humanoid", attr = "fire",
    hp = 22600, atk = 1150, def = 35, cd = 2, boss = true, pattern = { "cleave", "demoralizing_shout", "shield_slam" },
    thresholds = { { below = 0.5, enrage = true } },
    asset = "dragonmaw_nekrosh", icon = I .. "Ability_Warrior_Revenge",
    flavor = "Calls the clan to arms from the foothills." },
}
for key, enemy in pairs(enemies) do ns.Enemies[key] = enemy end

local creatures = {
  nightbane_shadow_weaver = { name = "Nightbane Shadow Weaver", short = "Shadow Weaver", family = "worgen",
    attr = "shadow", rarity = 2, hp = { 155, 465 }, atk = { 64, 192 }, rcv = { 14, 42 },
    active = "nightbane_hex", leader = "nightbane_hunt", awakenings = { "enhanced_shadow", "skill_boost" },
    asset = "nightbane_shadow_weaver", icon = I .. "Spell_Shadow_CurseOfTounges",
    flavor = "Stalks the old mine road after the Darkshire lamps are lit." },
  bluegill_oracle = { name = "Bluegill Oracle", family = "murloc", attr = "nature", rarity = 2,
    hp = { 135, 405 }, atk = { 56, 168 }, rcv = { 23, 69 },
    active = "marsh_mend", leader = "bluegill_tide", awakenings = { "enhanced_nature", "rcv_plus" },
    asset = "bluegill_oracle", icon = I .. "Spell_Nature_HealingWay",
    flavor = "Reads the tide in a bowl of marsh water. Never learned to read a tide chart." },
}
for key, creature in pairs(creatures) do
  creature.key, creature.maxLevel = key, ns.RarityCap[creature.rarity]
  ns.Creatures[key] = creature
end

ns.Dungeons.duskwood = {
  name = "Duskwood", zone = "Duskwood", kind = "zone", continent = "eastern", opensAfter = "deadmines",
  order = 10, recommended = 20, blurb = "The Nightbane have taken the mine at Roland's Doom.",
  art = { background = "duskwood", icon = I .. "Achievement_Zone_Duskwood" },
  stages = {
    { key = "raven_hill", name = "Raven Hill", recommended = 16,
      blurb = "Fresh graves and a locked shack at the edge of the cemetery.",
      floors = {
        { pool = { "duskwood_flesh_eater" }, count = { 2, 2 } },
        { boss = "duskwood_eliza", adds = { "duskwood_flesh_eater" } },
      },
      -- XP on Loch Modan/Redridge's scale (lead's trim: B's first numbers over-levelled the chain by about 5).
      rewards = { floorXp = 12, bossXp = 18, firstClearXp = 24, floorGold = 36, bossGold = 90, firstClearGold = 200 },
    },
    { key = "rotting_orchard", name = "The Rotting Orchard", recommended = 18,
      blurb = "Lupos hunts along the edge of the orchard.",
      floors = {
        { pool = { "nightbane_dark_runner" }, count = { 2, 2 } },
        { boss = "duskwood_lupos", adds = { "nightbane_dark_runner" } },
      },
      rewards = { floorXp = 13, bossXp = 20, firstClearXp = 26, floorGold = 38, bossGold = 100, firstClearGold = 220 },
    },
    { main = true, name = "Roland's Doom" },
  },
  floors = {
    { pool = { "nightbane_dark_runner", "nightbane_shadow_weaver" }, count = { 2, 2 } },
    { pool = { "nightbane_dark_runner", "nightbane_shadow_weaver" }, count = { 2, 2 } },
    { boss = "duskwood_fenros", adds = { "nightbane_shadow_weaver" } },
  },
  rewards = { floorXp = 14, bossXp = 22, firstClearXp = 28, floorGold = 40, bossGold = 110, firstClearGold = 250 },
}

ns.Dungeons.wetlands = {
  name = "The Wetlands", zone = "Wetlands", kind = "zone", continent = "eastern", opensAfter = "deadmines",
  order = 11, recommended = 22, blurb = "The Dragonmaw guard the road into Grim Batol.",
  art = { background = "wetlands", icon = I .. "Achievement_Zone_Wetlands_01" },
  stages = {
    { key = "menethil_harbor", name = "Menethil Harbor", recommended = 18,
      blurb = "Gobbler and his Bluegills raid the harbor from the marsh.",
      floors = {
        { pool = { "bluegill_oracle" }, count = { 2, 2 } },
        { boss = "wetlands_gobbler", adds = { "bluegill_warrior" } },
      },
      rewards = { floorXp = 13, bossXp = 20, firstClearXp = 26, floorGold = 38, bossGold = 100, firstClearGold = 220 },
    },
    { key = "dun_modr", name = "Dun Modr", recommended = 20,
      blurb = "The Dark Irons hold the ruined keep and the road to the bridge.",
      floors = {
        { pool = { "dun_modr_saboteur", "dun_modr_demolitionist" }, count = { 2, 2 } },
        { boss = "dun_modr_balgaras", adds = { "dun_modr_saboteur" } },
      },
      rewards = { floorXp = 14, bossXp = 22, firstClearXp = 28, floorGold = 40, bossGold = 110, firstClearGold = 250 },
    },
    { main = true, name = "Grim Batol Foothills" },
  },
  floors = {
    { pool = { "dragonmaw_raider", "dragonmaw_shadowwarder" }, count = { 2, 2 } },
    { pool = { "dragonmaw_raider", "dragonmaw_shadowwarder" }, count = { 2, 2 } },
    { boss = "dragonmaw_nekrosh", adds = { "dragonmaw_shadowwarder" } },
  },
  rewards = { floorXp = 15, bossXp = 24, firstClearXp = 30, floorGold = 44, bossGold = 125, firstClearGold = 280 },
}
