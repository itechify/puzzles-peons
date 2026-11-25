local ADDON, ns = ...
-- Tomes of Knowledge (#87): XP fodder, PAD's Metal Dragons with a WoW twist. Pure data; the rules are in Core/Tomes.lua.
-- A tome is an item (profile.items[key] = how many are held) worth a fixed amount of creature XP, fed to any creature on
-- Team (bench creatures included). Loads after Content/Items.lua, which creates ns.Items.

local I = "Interface\\Icons\\"

-- Smallest first. XP is what feeding one gives (Core/Tomes.lua: feeding stops at the creature's cap, and XP past it is lost).
-- Icons: the book and scroll art the emulator already ships (INV_Scroll_03, INV_Misc_Book_06, INV_Misc_Book_09).
ns.TomeOrder = { "tome_minor", "tome_greater", "tome_grand" }

local defs = {
  tome_minor = { name = "Minor Tome of Knowledge", xp = 2000, icon = I .. "INV_Scroll_03",
    flavor = "A thin pamphlet of field notes. A creature that reads it learns a little." },
  tome_greater = { name = "Greater Tome of Knowledge", xp = 10000, icon = I .. "INV_Misc_Book_06",
    flavor = "A bound volume of dungeon lore, with margin notes by someone who survived it." },
  tome_grand = { name = "Grand Tome of Knowledge", xp = 50000, icon = I .. "INV_Misc_Book_09",
    flavor = "The whole library of an old adventurer. Hand it to a creature and stand back." },
}
for _, key in ipairs(ns.TomeOrder) do
  local d = defs[key]
  ns.Items[key] = { key = key, name = d.name, kind = "tome", xp = d.xp, icon = d.icon, flavor = d.flavor }
end
