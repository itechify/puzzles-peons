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
    { item = "idol_of_awakening", kind = "awakening", price = 25 }, -- #80: Idols are scarce now (6 before)
  },
  rotation = {
    { item = "hogger", kind = "creature", price = 90, rotating = true },
    { item = "edwin_vancleef", kind = "creature", price = 120, rotating = true },
    { item = "gelihast", kind = "creature", price = 120, rotating = true },
  },
}
