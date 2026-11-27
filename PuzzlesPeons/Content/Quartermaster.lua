local ADDON, ns = ...
-- #74: one item or level-1 creature per purchase, priced in Commendations.
ns.Quartermaster = {
  permanent = {
    { item = "harvest_golem", kind = "creature", price = 15 },
    { item = "defias_pillager", kind = "creature", price = 15 },
    { item = "fire_essence", kind = "material", price = 4 },
    { item = "frost_essence", kind = "material", price = 4 },
    { item = "nature_essence", kind = "material", price = 4 },
    { item = "holy_essence", kind = "material", price = 4 },
    { item = "shadow_essence", kind = "material", price = 4 },
    -- #80: Idols are scarce now (6 before). #102: `whileLocked`: the row shows only while some owned creature still has a
    -- locked awakening (UI/Data/Commendations.lua); with every awakening open, an Idol buys nothing.
    { item = "idol_of_awakening", kind = "awakening", price = 25, whileLocked = true },
    -- #87: the veteran stock. Tomes of Knowledge (XP fodder), a tier for each rank, a few a week each (`weekly`: the stock
    -- resets with the rotation, Tuesday 15:00 UTC), so Commendations buy a steady trickle of XP for the bench and the
    -- chain keeps its pace. `rank`: the Adventurer Rank that opens the row. About 100 XP a Commendation.
    { item = "tome_minor", kind = "tome", price = 20, rank = 50, weekly = 3 },
    { item = "tome_greater", kind = "tome", price = 100, rank = 60, weekly = 1 },
    { item = "tome_grand", kind = "tome", price = 500, rank = 70, weekly = 2 },
  },
  rotation = {
    { item = "hogger", kind = "creature", price = 90, rotating = true },
    { item = "edwin_vancleef", kind = "creature", price = 120, rotating = true },
    { item = "gelihast", kind = "creature", price = 120, rotating = true },
  },
}
