local ADDON, ns = ...
-- Orb attributes: names, colours and the advantage cycle. Pure data.
-- Icons are fallbacks; the board draws custom orb art (UI/OrbArt.lua) when available.

local Orbs = {}
ns.Orbs = Orbs

Orbs.list = { "fire", "frost", "nature", "holy", "shadow", "heal", "blight", "bomb", "poison" }
Orbs.attackers = { "fire", "frost", "nature", "holy", "shadow" }

Orbs.info = {
  fire   = { name = "Fire",   short = "Fire",   color = { 1.00, 0.42, 0.16 }, glow = { 1.00, 0.62, 0.20 }, hex = "ff6b29",
             icon = "Interface\\Icons\\Spell_Fire_FlameBolt" },
  frost  = { name = "Frost",  short = "Frost",  color = { 0.30, 0.70, 1.00 }, glow = { 0.55, 0.85, 1.00 }, hex = "4db3ff",
             icon = "Interface\\Icons\\Spell_Frost_FrostBolt02" },
  nature = { name = "Nature", short = "Nature", color = { 0.35, 0.85, 0.30 }, glow = { 0.60, 1.00, 0.45 }, hex = "59d94d",
             icon = "Interface\\Icons\\Spell_Nature_ProtectionformNature" },
  holy   = { name = "Holy",   short = "Holy",   color = { 1.00, 0.85, 0.30 }, glow = { 1.00, 0.95, 0.60 }, hex = "ffd94d",
             icon = "Interface\\Icons\\Spell_Holy_HolyBolt" },
  shadow = { name = "Shadow", short = "Shadow", color = { 0.62, 0.36, 0.95 }, glow = { 0.78, 0.55, 1.00 }, hex = "9e5cf2",
             icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt" },
  heal   = { name = "Heal",   short = "Heal",   color = { 1.00, 0.50, 0.72 }, glow = { 1.00, 0.75, 0.85 }, hex = "ff80b8",
             icon = "Interface\\Icons\\Spell_Holy_Heal" },
  blight = { name = "Blight", short = "Blight", color = { 0.55, 0.60, 0.45 }, glow = { 0.70, 0.80, 0.50 }, hex = "8c9973",
             icon = "Interface\\Icons\\Spell_Shadow_CallofBone" },
  -- Volatile Bombs: an enemy-made orb with a fuse (Core/Board.lua b.meta). Never falls from the sky.
  bomb   = { name = "Bomb",   short = "Bomb",   color = { 0.42, 0.40, 0.44 }, glow = { 1.00, 0.55, 0.20 }, hex = "b0a8b8",
             icon = "Interface\\Icons\\INV_Misc_Bomb_02" },
  -- Hidden orbs: not a real orb type. The cover the board view draws over an orb whose colour is hidden (UI/OrbArt.lua).
  hidden = { name = "Hidden", short = "Hidden", color = { 0.55, 0.53, 0.70 }, glow = { 0.70, 0.68, 0.85 }, hex = "8c88b3",
             icon = "Interface\\Icons\\INV_Misc_QuestionMark" },
  -- Poison orbs: an enemy-made orb type. Matching one hurts the team (Combat.applyPoisonOrbs). Never falls from the sky.
  poison = { name = "Poison", short = "Poison", color = { 0.56, 0.78, 0.16 }, glow = { 0.70, 0.95, 0.25 }, hex = "8fc729",
             icon = "Interface\\Icons\\Spell_Nature_CorrosiveBreath" },
}

-- Fire > Frost > Nature > Fire; Holy and Shadow are strong against each other.
local STRONG = { fire = "frost", frost = "nature", nature = "fire", holy = "shadow", shadow = "holy" }
local WEAK = { fire = "nature", frost = "fire", nature = "frost" }
Orbs.STRONG, Orbs.WEAK = STRONG, WEAK

-- Damage multiplier for an attack of attribute `atk` against a defender of attribute `def`.
function Orbs.mult(atk, def)
  if STRONG[atk] == def then return 2 end
  if WEAK[atk] == def then return 0.5 end
  return 1
end

function Orbs.colorCode(t, text)
  local info = Orbs.info[t]
  return "|cff" .. (info and info.hex or "ffffff") .. text .. "|r"
end
