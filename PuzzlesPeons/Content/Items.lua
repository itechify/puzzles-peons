local ADDON, ns = ...
-- Items: boss trophies (evolution materials) and currencies. Pure data.

local I = "Interface\\Icons\\"

ns.Items = {
  gold = { name = "Gold", kind = "currency", icon = I .. "INV_Misc_Coin_01",
    flavor = "Pays for training and evolutions. Peons accept it grudgingly." },
  hogger_paw = { name = "Hogger's Trophy Paw", kind = "trophy", dungeon = "elwynn", icon = I .. "INV_Misc_MonsterClaw_04",
    flavor = "Proof you beat Hogger. The bounty board will want to see it." },
  foe_reaper_core = { name = "Foe Reaper Core", kind = "trophy", dungeon = "westfall", icon = I .. "INV_Misc_Gear_08", -- verify
    flavor = "Still warm. Still ticking. Probably safe." },
  vancleef_bandana = { name = "VanCleef's Bandana", kind = "trophy", dungeon = "deadmines", icon = I .. "INV_Misc_Bandana_03", -- verify
    flavor = "The red bandana of the Defias Brotherhood, slightly singed." },
}

for key, it in pairs(ns.Items) do it.key = key end
