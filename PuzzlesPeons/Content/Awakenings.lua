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
-- Later kinds (#6 shapes, #7 resists and killers) add a kind here and a hook in Core/Awaken.lua.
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
}

-- Display and evaluation order (also the order of the team totals). Deterministic, unlike pairs().
ns.AwakeningOrder = {
  "enhanced_fire", "enhanced_frost", "enhanced_nature", "enhanced_holy", "enhanced_shadow", "enhanced_heal",
  "enhanced_combos", "extend_time", "skill_boost", "hp_plus", "atk_plus", "rcv_plus",
}

for key, a in pairs(ns.Awakenings) do a.key = key end
