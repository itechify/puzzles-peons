local ADDON, ns = ...
-- Awakenings (#5): passive skills a creature always carries, listed per creature in Content/Creatures.lua
-- (`awakenings = { key, ... }`; a key may repeat). Pure data: Core/Awaken.lua interprets it and
-- Core/Describe.lua words it. DESIGN.md "Awakenings" has the rules.
--
-- `scope` says whose copies count:
--   "team"  every copy on the team adds up, and the effect reaches the whole team (like PAD's team-wide awakenings);
--   "self"  only the copies on that creature count, and only that creature gets the effect.
-- Kinds and their parameters:
--   orb{orb, pct, bigPct, big}   (team) each combo of `orb` hits (or, for Heal, heals) x(1 + pct x copies),
--                                x(1 + bigPct x copies) when the combo has `big`+ orbs
--   combos{n, mult}              (self) the creature's attacks x mult per copy when the turn reaches n combos
--   time{seconds}                (team) + seconds of move time per copy
--   skillBoost{turns}            (team) every active starts the run `turns` more charged per copy (never ready
--                                before the first move: the start cooldown stays at least 1)
--   stat{stat, pct}              (self) the creature's hp / atk / rcv x(1 + pct x copies), fixed at the run's start
-- Shape awakenings (#6) read the board's shapes (Board.findCombos: combo.count, fullRow, L, box). A shape pays nothing
-- by itself; these are what make it pay:
--   fourOrb{mult}                (self) each combo of exactly 4 of the creature's main colour hits x mult per copy, as its
--                                own single-target attack (Two-Pronged Attack)
--   row{orb, pct}                (team) every attack of `orb` x(1 + pct x copies x full rows of `orb` this turn)
--   lHeal{pct, unbind}           (team) an L of Heal orbs heals x(1 + pct x copies) and shortens binds by `unbind` per copy
--   voidPierce{}                 (self) a 3x3 box of the creature's main colour: its main attack ignores damage void
-- Resists and killers (#7):
--   resist{status, pct}          the chance to shrug off an enemy's "bind" (self: that creature's own bind), "blight",
--                                "poison" or "haste" (team: the copies add up), pct per copy, capped at 100%
--   recoverBind{orbs, turns}     (team) a Heal combo of `orbs`+ shortens every bind by `turns` per copy
--   killer{family, mult}         (self) the creature's hits on an enemy of `family` x mult per copy
-- Latent awakenings (#34, Content/Latents.lua) use the same kinds (stat, resist, killer).
-- `short` is the name where the full one does not fit (the totals row). Icons are verified client icons
-- (Content/AssetIds.lua icons, or ones Content already uses).

local I = "Interface\\Icons\\"

ns.Awakenings = {
  enhanced_fire = { name = "Enhanced Fire Orbs", short = "Fire Orbs", kind = "orb", scope = "team",
    orb = "fire", pct = 0.05, bigPct = 0.1, big = 5, icon = I .. "Spell_Fire_FlameBolt" },
  enhanced_frost = { name = "Enhanced Frost Orbs", short = "Frost Orbs", kind = "orb", scope = "team",
    orb = "frost", pct = 0.05, bigPct = 0.1, big = 5, icon = I .. "Spell_Frost_FrostBolt02" },
  enhanced_nature = { name = "Enhanced Nature Orbs", short = "Nature Orbs", kind = "orb", scope = "team",
    orb = "nature", pct = 0.05, bigPct = 0.1, big = 5, icon = I .. "Spell_Nature_Lightning" },
  enhanced_holy = { name = "Enhanced Holy Orbs", short = "Holy Orbs", kind = "orb", scope = "team",
    orb = "holy", pct = 0.05, bigPct = 0.1, big = 5, icon = I .. "Spell_Holy_HolyBolt" },
  enhanced_shadow = { name = "Enhanced Shadow Orbs", short = "Shadow Orbs", kind = "orb", scope = "team",
    orb = "shadow", pct = 0.05, bigPct = 0.1, big = 5, icon = I .. "Spell_Shadow_ShadowBolt" },
  enhanced_heal = { name = "Enhanced Heal Orbs", short = "Heal Orbs", kind = "orb", scope = "team",
    orb = "heal", pct = 0.1, bigPct = 0.2, big = 5, icon = I .. "Spell_Nature_HealingTouch" },
  enhanced_combos = { name = "Enhanced Combos", short = "Combos", kind = "combos", scope = "self",
    n = 7, mult = 1.5, icon = I .. "Spell_Nature_ChainLightning" },
  extend_time = { name = "Extend Time", short = "Time", kind = "time", scope = "team",
    seconds = 0.5, icon = I .. "INV_Misc_Gear_03" },
  skill_boost = { name = "Skill Boost", short = "Skill", kind = "skillBoost", scope = "team",
    turns = 1, icon = I .. "Spell_Nature_LightningOverload" },
  hp_plus = { name = "Enhanced HP", short = "HP", kind = "stat", scope = "self",
    stat = "hp", pct = 0.1, icon = I .. "Ability_Warrior_DefensiveStance" },
  atk_plus = { name = "Enhanced Attack", short = "ATK", kind = "stat", scope = "self",
    stat = "atk", pct = 0.1, icon = I .. "Ability_Warrior_BattleShout" },
  rcv_plus = { name = "Enhanced Recovery", short = "RCV", kind = "stat", scope = "self",
    stat = "rcv", pct = 0.2, icon = I .. "Spell_Holy_FlashHeal" },

  -- Shapes (#6).
  two_pronged = { name = "Two-Pronged Attack", short = "4 Orbs", kind = "fourOrb", scope = "self",
    mult = 1.5, icon = I .. "Ability_DualWield" },
  row_fire = { name = "Fire Row", short = "Fire Row", kind = "row", scope = "team",
    orb = "fire", pct = 0.1, icon = I .. "Spell_Fire_FireArmor" },
  row_frost = { name = "Frost Row", short = "Frost Row", kind = "row", scope = "team",
    orb = "frost", pct = 0.1, icon = I .. "Spell_Frost_FrostShock" },
  row_nature = { name = "Nature Row", short = "Nature Row", kind = "row", scope = "team",
    orb = "nature", pct = 0.1, icon = I .. "Spell_Nature_LightningBolt" },
  row_holy = { name = "Holy Row", short = "Holy Row", kind = "row", scope = "team",
    orb = "holy", pct = 0.1, icon = I .. "Spell_Holy_HolySmite" },
  row_shadow = { name = "Shadow Row", short = "Shadow Row", kind = "row", scope = "team",
    orb = "shadow", pct = 0.1, icon = I .. "Spell_Shadow_ShadowFury" },
  l_heal = { name = "L-Shape Heal", short = "L Heal", kind = "lHeal", scope = "team",
    pct = 0.25, unbind = 1, icon = I .. "Spell_Nature_HealingWaveLesser" },
  void_piercer = { name = "Void Piercer", short = "Piercer", kind = "voidPierce", scope = "self",
    icon = I .. "Ability_Warrior_PunishingBlow" },

  -- Resists and killers (#7).
  resist_bind = { name = "Resist Bind", short = "Bind", kind = "resist", scope = "self",
    status = "bind", pct = 0.5, icon = I .. "Spell_Frost_ChainsOfIce" },
  resist_blight = { name = "Resist Blight", short = "Blight", kind = "resist", scope = "team",
    status = "blight", pct = 0.2, icon = I .. "Spell_Nature_NullifyDisease" },
  resist_poison = { name = "Resist Poison", short = "Poison", kind = "resist", scope = "team",
    status = "poison", pct = 0.2, icon = I .. "Ability_Creature_Disease_02" },
  resist_haste = { name = "Resist Rush", short = "Rush", kind = "resist", scope = "team",
    status = "haste", pct = 0.2, icon = I .. "Ability_Rogue_Sprint" },
  recover_bind = { name = "Recover Bind", short = "Unbind", kind = "recoverBind", scope = "team",
    orbs = 5, turns = 2, icon = I .. "spell_nature_healingwavegreater" },
  killer_beast = { name = "Beast Killer", short = "Beast", kind = "killer", scope = "self",
    family = "beast", mult = 3, icon = I .. "Ability_Hunter_BeastCall" },
  killer_undead = { name = "Undead Killer", short = "Undead", kind = "killer", scope = "self",
    family = "undead", mult = 3, icon = I .. "INV_Misc_Bone_HumanSkull_01" },
  killer_mechanical = { name = "Machine Killer", short = "Machine", kind = "killer", scope = "self",
    family = "mechanical", mult = 3, icon = I .. "INV_Misc_Wrench_01" },
  killer_elemental = { name = "Elemental Killer", short = "Elemental", kind = "killer", scope = "self",
    family = "elemental", mult = 3, icon = I .. "INV_Elemental_Primal_Earth" },
  killer_naga = { name = "Naga Killer", short = "Naga", kind = "killer", scope = "self",
    family = "naga", mult = 3, icon = I .. "INV_Staff_2H_Naga_C_01" },
  killer_defias = { name = "Defias Killer", short = "Defias", kind = "killer", scope = "self",
    family = "defias", mult = 3, icon = I .. "INV_Misc_Bandana_01" },
}

-- The families a killer can name (Killer awakenings and latent killers), in display order.
ns.KillerFamilies = { "beast", "undead", "mechanical", "elemental", "naga", "defias" }

-- Display and evaluation order (also the order of the team totals). Deterministic, unlike pairs().
ns.AwakeningOrder = {
  "enhanced_fire", "enhanced_frost", "enhanced_nature", "enhanced_holy", "enhanced_shadow", "enhanced_heal",
  "enhanced_combos", "extend_time", "skill_boost", "hp_plus", "atk_plus", "rcv_plus",
  "two_pronged", "row_fire", "row_frost", "row_nature", "row_holy", "row_shadow", "l_heal", "void_piercer",
  "resist_bind", "resist_blight", "resist_poison", "resist_haste", "recover_bind",
  "killer_beast", "killer_undead", "killer_mechanical", "killer_elemental", "killer_naga", "killer_defias",
}

for key, a in pairs(ns.Awakenings) do a.key = key end
