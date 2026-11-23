local ADDON, ns = ...
-- Items: boss trophies (evolution materials) and currencies. Pure data.

local I = "Interface\\Icons\\"

ns.Items = {
  gold = { name = "Gold", kind = "currency", icon = I .. "INV_Misc_Coin_01",
    flavor = "Pays for training and evolutions. Peons accept it grudgingly." },
  hogger_paw = { name = "Hogger's Trophy Paw", kind = "trophy", dungeon = "elwynn", icon = I .. "INV_Misc_MonsterClaw_04",
    flavor = "Proof you beat Hogger. A Kobold Geomancer says it smells like a promotion." },
  foe_reaper_core = { name = "Foe Reaper Core", kind = "trophy", dungeon = "westfall", icon = I .. "INV_Misc_Gear_08",
    flavor = "Still warm and still ticking. A Murloc Tidehunter thinks it is the shiniest shell in Westfall." },
  vancleef_bandana = { name = "VanCleef's Bandana", kind = "trophy", dungeon = "deadmines", icon = I .. "INV_Misc_Bandana_03",
    flavor = "The red bandana of the Defias Brotherhood, slightly singed. An Orc Peon who wears it gets to shout at the others." },
  arugal_staff = { name = "Arugal's Gnarled Staff", kind = "trophy", dungeon = "shadowfang", icon = I .. "INV_Staff_13",
    flavor = "It still hums when the moon is up. Wolf Master Nandos wants it, and so does his pack." },
  fathom_core = { name = "Fathom Core", kind = "trophy", dungeon = "blackfathom", icon = I .. "INV_Misc_Gem_Pearl_04",
    flavor = "A relic from the Moonshrine Ruins. A Blackfathom Sea Witch would know how to use it." },
  thermaplugg_gyro_core = { name = "Thermaplugg's Gyro-Core", kind = "trophy", dungeon = "gnomeregan", icon = I .. "INV_Gizmo_KhoriumPowerCore",
    flavor = "Still spinning. Bolt it into a Mechano-Tank and stand well back." },
  -- Awakening unlocks (#54, Core/Awoken.lua): one unlocks a creature's next awakening (Team > Upgrades). Any victory
  -- may drop one; the Candle shop sells them. Icon: the verified hydra figurine (Content/AssetIds.lua icons).
  idol_of_awakening = { name = "Idol of Awakening", kind = "awakening",
    icon = "Interface\\Icons\\trade_archaeology_whitehydrafigurine",
    flavor = "A small carved idol. Give it to a creature in Team > Upgrades to unlock its next awakening." },
}

for key, it in pairs(ns.Items) do it.key = key end

-- Supplies (Revision 3): bought with gold, kept in profile.bag, up to Profile.LOADOUT_MAX brought on a run
-- (profile.loadout). Using one costs no turn, like an active, and consumes it; unused ones go back to the
-- bag when the run ends. `effects` use the active-skill vocabulary (Content/Skills.lua header) and are
-- applied by the same code (Skills.applyEffects).
ns.SupplyOrder = { "minor_healing_potion", "elixir_of_the_mongoose", "swiftness_potion", "purification_draught", "frost_oil" }

ns.Supplies = {
  minor_healing_potion = { name = "Minor Healing Potion", icon = I .. "INV_Potion_50", cost = 60,
    effects = { { kind = "healPct", pct = 0.3 } },
    desc = "Heal 30% of max HP." },
  elixir_of_the_mongoose = { name = "Elixir of the Mongoose", icon = I .. "INV_Potion_32", cost = 90,
    effects = { { kind = "buff", atkMult = 1.5, turns = 2 } },
    desc = "Team ATK x1.5 for 2 turns." },
  swiftness_potion = { name = "Swiftness Potion", icon = I .. "INV_Potion_95", cost = 50,
    effects = { { kind = "moveTime", seconds = 2, turns = 2 } },
    desc = "+2 s move time for 2 turns." },
  purification_draught = { name = "Purification Draught", icon = I .. "INV_Potion_26", cost = 70,
    effects = { { kind = "cleanse" }, { kind = "unlock" } },
    desc = "Turn Blight and Poison into Heal. Cures poison and unlocks orbs." },
  frost_oil = { name = "Frost Oil", icon = I .. "INV_Potion_20", cost = 80,
    effects = { { kind = "delay", turns = 1 } },
    desc = "Delay all enemies by 1 turn." },
}

for key, s in pairs(ns.Supplies) do s.key = key end
