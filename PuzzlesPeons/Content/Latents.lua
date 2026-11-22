local ADDON, ns = ...
-- Latent awakenings (#34): extra slots on each creature, filled with latent tokens. Pure data; the rules are in
-- Core/Latent.lua and DESIGN.md "Latent awakenings".
--
-- A latent uses an awakening kind (Content/Awakenings.lua: stat, resist, killer) with smaller numbers, so
-- Core/Awaken.lua's hooks read both. `slots` is how many of the creature's latent slots it takes (killers take 2).
-- Each latent is also an item, its token (`profile.items[key]`), dropped by dungeons and sold in the Candle shop.
-- Keys start "latent_", so they never clash with an awakening key. Icons are ones Content already uses.

local I = "Interface\\Icons\\"

ns.Latents = {
  latent_hp = { name = "Latent HP", short = "HP", kind = "stat", scope = "self", stat = "hp", pct = 0.03, slots = 1,
    icon = I .. "Ability_Warrior_DefensiveStance" },
  latent_atk = { name = "Latent Attack", short = "ATK", kind = "stat", scope = "self", stat = "atk", pct = 0.02, slots = 1,
    icon = I .. "Ability_Warrior_BattleShout" },
  latent_rcv = { name = "Latent Recovery", short = "RCV", kind = "stat", scope = "self", stat = "rcv", pct = 0.06, slots = 1,
    icon = I .. "Spell_Holy_FlashHeal" },
  latent_resist_bind = { name = "Latent Bind Resist", short = "Bind", kind = "resist", scope = "self", status = "bind",
    pct = 0.1, slots = 1, icon = I .. "Spell_Frost_ChainsOfIce" },
  latent_resist_blight = { name = "Latent Blight Resist", short = "Blight", kind = "resist", scope = "team", status = "blight",
    pct = 0.05, slots = 1, icon = I .. "Spell_Nature_NullifyDisease" },
  latent_resist_poison = { name = "Latent Poison Resist", short = "Poison", kind = "resist", scope = "team", status = "poison",
    pct = 0.05, slots = 1, icon = I .. "Ability_Creature_Disease_02" },
  latent_resist_haste = { name = "Latent Rush Resist", short = "Rush", kind = "resist", scope = "team", status = "haste",
    pct = 0.05, slots = 1, icon = I .. "Ability_Rogue_Sprint" },
  latent_killer_beast = { name = "Latent Beast Killer", short = "Beast", kind = "killer", scope = "self", family = "beast",
    mult = 1.5, slots = 2, icon = I .. "Ability_Hunter_BeastCall" },
  latent_killer_undead = { name = "Latent Undead Killer", short = "Undead", kind = "killer", scope = "self", family = "undead",
    mult = 1.5, slots = 2, icon = I .. "INV_Misc_Bone_HumanSkull_01" },
  latent_killer_mechanical = { name = "Latent Machine Killer", short = "Machine", kind = "killer", scope = "self",
    family = "mechanical", mult = 1.5, slots = 2, icon = I .. "INV_Misc_Wrench_01" },
  latent_killer_elemental = { name = "Latent Elemental Killer", short = "Elemental", kind = "killer", scope = "self",
    family = "elemental", mult = 1.5, slots = 2, icon = I .. "INV_Elemental_Primal_Earth" },
  latent_killer_naga = { name = "Latent Naga Killer", short = "Naga", kind = "killer", scope = "self", family = "naga",
    mult = 1.5, slots = 2, icon = I .. "INV_Staff_2H_Naga_C_01" },
  latent_killer_defias = { name = "Latent Defias Killer", short = "Defias", kind = "killer", scope = "self", family = "defias",
    mult = 1.5, slots = 2, icon = I .. "INV_Misc_Bandana_01" },
}

-- Display order, and the order a drop picks from (each equally likely).
ns.LatentOrder = {
  "latent_hp", "latent_atk", "latent_rcv",
  "latent_resist_bind", "latent_resist_blight", "latent_resist_poison", "latent_resist_haste",
  "latent_killer_beast", "latent_killer_undead", "latent_killer_mechanical", "latent_killer_elemental",
  "latent_killer_naga", "latent_killer_defias",
}

for key, l in pairs(ns.Latents) do
  l.key, l.latent = key, true
  -- The token is an item of its own kind; a won run grants it like a trophy (profile.items[key] + 1).
  ns.Items[key] = { key = key, name = l.name, kind = "latent", icon = l.icon,
    flavor = "A latent token. Put it in a free latent slot on the Team screen." }
end

-- The Candle shop (#45): the one-slot tokens, 2 Candles each. Killers only drop.
local HOW = "Also found in play: when you win a dungeon you have cleared before, each floor has a 10% chance of a latent token."
for _, key in ipairs(ns.LatentOrder) do
  if ns.Latents[key].slots == 1 then
    ns.Shop.addRow({ key = "token_" .. key, kind = "latent", item = key, count = 1, price = 2, section = "upgrades", how = HOW })
  end
end
