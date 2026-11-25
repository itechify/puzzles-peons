local ADDON, ns = ...
-- The Candle shop's shelves: what is for sale and for how many Candles. Pure data.
-- A row is { key, kind, item, count, price, section, how }. `kind` names a handler registered with
-- ns.Shop.register (Core/Shop.lua): "material" and "supply" ship. `how` is the way to the same thing
-- without Candles; every row must have one, because Candles never gate anything.
-- A later system adds its own rows with ns.Shop.addRow (and its own kind with ns.Shop.register).

ns.ShopRows = ns.ShopRows or {}

-- Sections, in the order the shop lists them. A row without a known section goes under the last one.
ns.ShopSections = {
  { key = "materials", name = "Materials" },
  { key = "supplies", name = "Supplies" },
  { key = "upgrades", name = "Upgrades" },
}

local MATERIAL_HOW = "Also found in play: when you win a dungeon you have cleared before, each floor has a 20% chance of one."
local SUPPLY_HOW = "Also sold one at a time for gold under Supplies on the Dungeons screen."

-- One evolution material of the colour you pick: 2 Candles. (A drop is a random colour.)
for _, item in ipairs(ns.MaterialOrder or { "fire_essence", "frost_essence", "nature_essence", "holy_essence", "shadow_essence" }) do
  ns.Shop.addRow({ key = "material_" .. item, kind = "material", item = item, count = 1, price = 2,
    section = "materials", how = MATERIAL_HOW })
end

-- Three of one supply: 1 Candle. The same three cost 150 to 270 gold on Home.
for _, key in ipairs(ns.SupplyOrder or {}) do
  ns.Shop.addRow({ key = "supply_" .. key, kind = "supply", item = key, count = 3, price = 1,
    section = "supplies", how = SUPPLY_HOW })
end

-- An Idol of Awakening (#54): 2 Candles. First in Upgrades, ahead of the latent tokens (Content/Latents.lua adds those).
ns.Shop.addRow({ key = "idol_of_awakening", kind = "awakening", item = "idol_of_awakening", count = 1, price = 2,
  -- #80: one roll a won run (Core/Awoken.lua), not one a floor.
  section = "upgrades", how = "Also found in play: a won run has a " ..
    string.format("%d", math.floor((ns.Awoken and ns.Awoken.CHANCE or 0) * 100 + 0.5)) .. "% chance of one, " ..
    string.format("%d", math.floor((ns.Awoken and ns.Awoken.CHANCE_STAGE or 0) * 100 + 0.5)) ..
    "% on a lead-up stage or a daily, first clears included." })
