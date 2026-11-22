local ADDON, ns = ...
-- Creatures that carry the newer active effects (issues #27 and #28): boardChange, makeRow / makeCol, haste,
-- addCombos and noSkyfall (the effect kinds are listed in the header of Content/Skills.lua). Pure data.
-- Loaded after Content/Creatures.lua; it adds entries to ns.Actives, ns.Leaders and ns.Creatures.
--
-- Where to get them: no enemy drops these, so the drop tables and every RNG stream stay exactly as they were.
-- Like the starter-only creatures they are contract targets (Progression.contractable): pick one on the
-- Contracts panel and win three runs. Each reuses an existing creature's model (the `asset` key), as the
-- evolved forms do. Their leader skills are modest: stat skills, and Quick Fix (+1 s and x2 ATK at 4+ combos).
--
-- `contractOnly = true` marks "the contract board is the only source" for tests/content_test.lua.

local I = "Interface\\Icons\\"

ns.Actives.reaping_hour = { name = "Reaping Hour", cd = 8, icon = I .. "INV_Misc_Gear_08",
  effects = { { kind = "boardChange", types = { "fire", "nature", "heal" } } } }
ns.Actives.gem_seam = { name = "Gem Seam", cd = 6, icon = I .. "INV_Misc_Gem_Ruby_01",
  effects = { { kind = "makeRow", row = -1, type = "fire" } } }
ns.Actives.tide_pillar = { name = "Tide Pillar", cd = 6, icon = I .. "Spell_Frost_FrostNova",
  effects = { { kind = "makeCol", col = 1, type = "frost" } } }
ns.Actives.overclock_team = { name = "Overclock Team", cd = 6, icon = I .. "INV_Gizmo_KhoriumPowerCore",
  effects = { { kind = "haste", turns = 2 } } }
ns.Actives.dead_calm = { name = "Dead Calm", cd = 8, icon = I .. "Spell_Shadow_Haunting",
  effects = { { kind = "noSkyfall", turns = 2 }, { kind = "addCombos", n = 2 } } }

ns.Leaders.bumper_crop = { name = "Bumper Crop",
  effects = { { kind = "stat", rcv = 1.5 } } }
ns.Leaders.cut_and_polish = { name = "Cut and Polish",
  effects = { { kind = "stat", attr = "fire", atk = 1.5 } } }
ns.Leaders.rising_wall = { name = "Rising Wall",
  effects = { { kind = "stat", attr = "frost", atk = 1.5, hp = 1.2 } } }
ns.Leaders.quick_fix = { name = "Quick Fix",
  effects = { { kind = "moveTime", seconds = 1 }, { kind = "combos", n = 4, atk = 2 } } }
ns.Leaders.wail_of_the_dead = { name = "Wail of the Dead",
  effects = { { kind = "stat", attr = "shadow", atk = 1.5, rcv = 1.3 } } }

local added = {
  harvest_reaper = { name = "Harvest Reaper", family = "elemental", attr = "fire", sub = "nature", rarity = 2,
    hp = { 200, 600 }, atk = { 54, 162 }, rcv = { 16, 48 },
    active = "reaping_hour", leader = "bumper_crop",
    awakenings = { "enhanced_fire", "enhanced_nature", "hp_plus" },
    asset = "harvest_golem", icon = I .. "INV_Misc_Gear_08", contractOnly = true,
    flavor = "The harvest golem's older brother. It cuts every field the same way: all of it, at once." },
  kobold_gemcutter = { name = "Kobold Gemcutter", family = "kobold", attr = "fire", sub = "holy", rarity = 2,
    hp = { 150, 450 }, atk = { 64, 192 }, rcv = { 12, 36 },
    active = "gem_seam", leader = "cut_and_polish",
    awakenings = { "enhanced_fire", "atk_plus" },
    asset = "kobold_miner", icon = I .. "INV_Misc_Gem_Ruby_01", contractOnly = true,
    flavor = "Splits a whole seam in one swing. The gems are his, and so is the candle." },
  tidewall_elemental = { name = "Tidewall Elemental", family = "elemental", attr = "frost", rarity = 2,
    hp = { 170, 510 }, atk = { 58, 174 }, rcv = { 14, 42 },
    active = "tide_pillar", leader = "rising_wall",
    awakenings = { "enhanced_frost", "hp_plus", "hp_plus" },
    asset = "water_elemental", icon = I .. "Spell_Frost_FrostNova", contractOnly = true,
    flavor = "A water elemental that learned to stand up straight. Leans on the left wall." },
  master_tinker = { name = "Master Tinker", family = "gnome", attr = "frost", sub = "fire", rarity = 2,
    hp = { 150, 450 }, atk = { 58, 174 }, rcv = { 18, 54 },
    active = "overclock_team", leader = "quick_fix",
    awakenings = { "enhanced_frost", "skill_boost", "extend_time" },
    asset = "gnome_tinker", icon = I .. "INV_Gizmo_KhoriumPowerCore", contractOnly = true,
    flavor = "Overclocks the whole crew with one wrench. Nobody asked the crew." },
  wailing_banshee = { name = "Wailing Banshee", family = "undead", attr = "shadow", sub = "frost", rarity = 2,
    hp = { 140, 420 }, atk = { 54, 162 }, rcv = { 20, 60 },
    active = "dead_calm", leader = "wail_of_the_dead",
    awakenings = { "enhanced_shadow", "skill_boost" },
    asset = "tormented_spirit", icon = I .. "Spell_Shadow_Haunting", contractOnly = true,
    flavor = "Her wail stops the sky mid-fall. The orbs wait for her to finish." },
}
for key, c in pairs(added) do
  c.key = key
  c.maxLevel = ns.RarityCap[c.rarity] or 20
  ns.Creatures[key] = c
end
