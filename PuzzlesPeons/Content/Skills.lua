local ADDON, ns = ...
-- Skill data: player actives, leader skills and enemy actions. Pure data; Core/Skills.lua and
-- Core/Combat.lua interpret the effect specs and Core/Describe.lua turns them into text.
--
-- Active effect kinds (applied in order):
--   convert{from=type|{types}, to}        every orb of `from` becomes `to`
--   spawn{type, n}                        n random orbs that are not `type` become `type`
--   delay{turns}                          every living enemy's countdown +turns
--   shield{reduce, turns}                 the team takes (1 - reduce) damage
--   heal{rcvMult} / healPct{pct}          heal teamRCV x rcvMult, or pct of max HP
--   cure{}                                cures poison
--   buff{attr|family, atkMult, turns}     ATK multiplier for matching members
--   moveTime{seconds, turns}              longer move window (the current move counts as turn 1)
--   cleanse{}                             Blight and Poison orbs -> Heal, and cures poison
--   gravity{pct}                          pct of each living enemy's current HP as damage
--   strike{atkMult, attr?}                the user's ATK x atkMult at the target (attribute applies)
--   reroll{}                              a fresh board with no matches
--   drain{}                               every flooded cell is dry again (Rising Water)
--   unlock{}                              every locked orb is unlocked (Locked orbs)
--   defuse{to?}                           every bomb becomes `to` (default fire) and its fuse goes (Volatile Bombs)
--   boardChange{types, matches?}          the whole board becomes orbs of `types` (equal odds), with no ready match
--                                         unless matches = true (PAD board change); Content/ActiveFx.lua
--   makeRow{row, type} / makeCol{col, type}  a whole row (1 = top, -1 = bottom) or column (1 = left, -1 = right)
--                                         becomes `type`: a ready match that clears on the next move
--   haste{turns}                          every OTHER member's cooldown -turns (not below 0; members whose own active
--                                         is a haste are not charged, so two cannot loop). Refused while nothing needs it
--   addCombos{n}                          banks n extra combos: the next move that makes a combo counts n more (the
--                                         combo multiplier, leader combo conditions and combo shields); shown as a badge
--   noSkyfall{turns}                      for the next `turns` moves, orbs falling from the sky never make a match
--   enhance{of=type|{types}} / enhance{n}  every orb of `of` becomes enhanced (no RNG), or n random orbs that are not
--                                         yet (Board.enhance*). Each enhanced orb in a combo adds Combat.PLUS_PCT to it
--   attributeChange{attr, turns, target?} the team (target = "self": only the user) attacks as `attr` for `turns`
--                                         moves: the member state of the enemy action (member.attributeChange)
--
-- Leader effect kinds. The slot-1 leader's skill applies, and so does the slot-5 helper's: their
-- multipliers multiply. Balance keeps the best obtainable lead/helper pair at about x6-8 ATK
-- (tests/balance_test.lua enumerates every pair).
--   stat{family|families|attr|nil, atk, hp, rcv}   static multipliers for matching members (nil = everyone)
--   combos{n, atk, step?, max?, base?}    ATK x when the turn reaches n combos (+step per extra combo, up to max)
--   bigMatch{n, atk, attr?, base?}        ATK x when any combo (of attr, if given) has n+ orbs
--   rainbow{n, atk, step?, max?, base?}   ATK x when n+ attributes are matched (+step per extra attribute,
--                                         up to max). Heal and Blight never count as attributes.
--   attrsAll{attrs={...}, atk, base?}     ATK x when every listed orb type is matched this turn
--   multiCombo{attr, n, atk, base?}       ATK x when the turn has n+ separate combos of `attr` (Revision 5)
--   rows{attr,n,atk,base?}                n+ full horizontal rows, including touching rows
--   connected{attr,n,atk,base?}           one combo with n+ orbs of attr
--   shape{attr,shape,atk,base?}           combo.shape equals cross or L
--   hpAbove/hpBelow{pct,atk?,reduce?,base?} strict HP fraction condition at attack start
--   followUp{n,amount,attr?}             fixed single-target hit after n+ combos
--   autoHeal{amount}                     flat healing after any matched turn
--   moveTime{seconds}                     longer move window
--   damageReduction{pct}                  enemy hits deal (1 - pct)
--   healMult{mult}                        heal combos heal x mult
-- Conditional effects (combos, bigMatch, rainbow, attrsAll, multiCombo) may carry a family/families/forAttr filter
-- (forAttr, because bigMatch's own `attr` means "a combo of this attribute") and a `base`: the
-- multiplier when the condition is NOT met (default x1), so "x1.5, rising to x2.5" is one effect.

local I = "Interface\\Icons\\"

ns.Actives = {
  tidal_ranks_call = { name = "Tidal Ranks", cd = 6, icon = I .. "spell_frost_frostbolt02", effects = { { kind = "spawn", type = "frost", n = 6 } } },
  ember_chain_call = { name = "Ember Chain", cd = 6, icon = I .. "spell_fire_flamebolt", effects = { { kind = "spawn", type = "fire", n = 6 } } },
  storm_cross_call = { name = "Storm Cross", cd = 6, icon = I .. "spell_nature_invisibilitytotem", effects = { { kind = "spawn", type = "nature", n = 5 } } },
  flame_corner_call = { name = "Flame Corner", cd = 6, icon = I .. "spell_shadow_summonimp", effects = { { kind = "convert", from = "holy", to = "fire" } } },
  hold_the_line_call = { name = "Hold the Line", cd = 6, icon = I .. "ability_warrior_shieldwall", effects = { { kind = "shield", reduce = 0.35, turns = 3 } } },
  cornered_fang_call = { name = "Cornered Fang", cd = 6, icon = I .. "spell_shadow_curseofmannoroth", effects = { { kind = "strike", attr = "shadow", atkMult = 4 } } },
  pursuit_call = { name = "Pursuit", cd = 6, icon = I .. "ability_hunter_pet_spider", effects = { { kind = "strike", attr = "nature", atkMult = 4 } } },
  mending_tide_call = { name = "Mending Tide", cd = 6, icon = I .. "spell_nature_healingwavegreater", effects = { { kind = "heal", rcvMult = 3 } } },

  -- Murloc Tide
  tide_call = { name = "Tide Call", cd = 5, icon = I .. "Spell_Frost_FrostNova",
    effects = { { kind = "spawn", type = "frost", n = 4 } } },
  forage = { name = "Forage", cd = 4, icon = I .. "INV_Misc_Fish_02",
    effects = { { kind = "heal", rcvMult = 2 }, { kind = "cure" } } },
  frost_shock = { name = "Frost Shock", cd = 6, icon = I .. "Spell_Frost_FrostShock",
    effects = { { kind = "delay", turns = 1 } } },
  riptide = { name = "Riptide", cd = 5, icon = I .. "Spell_Frost_SummonWaterElemental",
    effects = { { kind = "convert", from = "heal", to = "nature" } } },
  tidal_wave = { name = "Tidal Wave", cd = 6, icon = I .. "Spell_Frost_FrostNova",
    effects = { { kind = "spawn", type = "frost", n = 5 }, { kind = "spawn", type = "nature", n = 3 } } },

  -- Kobold Candle Crew
  fire_ward = { name = "Fire Ward", cd = 5, icon = I .. "Spell_Fire_FireArmor",
    effects = { { kind = "convert", from = "nature", to = "fire" } } },
  dig_in = { name = "Dig In", cd = 7, icon = I .. "Ability_Warrior_DefensiveStance",
    effects = { { kind = "shield", reduce = 0.5, turns = 2 } } },
  candle_flare = { name = "Candle Flare", cd = 4, icon = I .. "Spell_Fire_Flare",
    effects = { { kind = "strike", atkMult = 3, attr = "fire" } } },
  haul = { name = "Haul", cd = 5, icon = I .. "INV_Crate_01",
    effects = { { kind = "convert", from = "blight", to = "heal" }, { kind = "spawn", type = "heal", n = 3 } } },
  candle_hoard = { name = "Candle Hoard", cd = 6, icon = I .. "Spell_Fire_SealOfFire",
    effects = { { kind = "convert", from = { "nature", "frost" }, to = "fire" } } },

  -- Peon Work Crew
  work_work = { name = "Work Work", cd = 5, icon = I .. "INV_Pick_02",
    effects = { { kind = "moveTime", seconds = 2, turns = 1 }, { kind = "spawn", type = "fire", n = 2 },
                { kind = "spawn", type = "holy", n = 2 } } },
  rally = { name = "Rally", cd = 6, icon = I .. "Ability_Warrior_BattleShout",
    effects = { { kind = "buff", atkMult = 1.5, turns = 2 } } },
  overclock = { name = "Overclock", cd = 5, icon = I .. "Trade_Engineering",
    effects = { { kind = "convert", from = "shadow", to = "fire" } } },
  exhume = { name = "Exhume", cd = 5, icon = I .. "Spell_Shadow_RaiseDead",
    effects = { { kind = "convert", from = "heal", to = "shadow" } } },
  ready_to_work = { name = "Ready to Work!", cd = 6, icon = I .. "INV_Pick_02",
    effects = { { kind = "moveTime", seconds = 3, turns = 1 }, { kind = "spawn", type = "fire", n = 3 },
                { kind = "spawn", type = "holy", n = 3 }, { kind = "spawn", type = "shadow", n = 3 } } },

  -- Recruitables
  mine_gems = { name = "Mine Gems", cd = 5, icon = I .. "INV_Misc_Gem_Ruby_01",
    effects = { { kind = "convert", from = "blight", to = "fire" }, { kind = "spawn", type = "fire", n = 3 } } },
  howl = { name = "Howl", cd = 6, icon = I .. "Ability_Hunter_Pet_Wolf",
    effects = { { kind = "buff", family = "beast", atkMult = 1.5, turns = 2 } } },
  thick_hide = { name = "Thick Hide", cd = 7, icon = I .. "Ability_Hunter_Pet_Bear",
    effects = { { kind = "shield", reduce = 0.4, turns = 3 } } },
  healing_wave = { name = "Healing Wave", cd = 5, icon = I .. "Spell_Nature_HealingWaveGreater",
    effects = { { kind = "heal", rcvMult = 5 } } },
  rampage = { name = "Rampage", cd = 6, icon = I .. "Ability_Warrior_Rampage",
    effects = { { kind = "buff", family = "gnoll", atkMult = 1.5, turns = 2 } } },
  savage_rend = { name = "Savage Rend", cd = 6, icon = I .. "Ability_Druid_Maul",
    effects = { { kind = "strike", atkMult = 6 } } },
  thresh = { name = "Thresh", cd = 5, icon = I .. "INV_Misc_Gear_01",
    effects = { { kind = "reroll" } } },
  sap = { name = "Sap", cd = 8, icon = I .. "Ability_Sap",
    effects = { { kind = "delay", turns = 2 } } },
  fireball = { name = "Fireball", cd = 6, icon = I .. "Spell_Fire_FlameBolt",
    effects = { { kind = "strike", atkMult = 5, attr = "fire" } } },
  living_flame = { name = "Living Flame", cd = 6, icon = I .. "Spell_Fire_Fire",
    effects = { { kind = "buff", attr = "fire", atkMult = 1.5, turns = 2 } } },
  tidal_surge = { name = "Tidal Surge", cd = 5, icon = I .. "Spell_Frost_SummonWaterElemental",
    effects = { { kind = "convert", from = "fire", to = "frost" } } },
  stoneskin = { name = "Stoneskin", cd = 5, icon = I .. "Spell_Nature_StoneSkinTotem",
    effects = { { kind = "shield", reduce = 0.5, turns = 1 }, { kind = "spawn", type = "nature", n = 2 } } },
  flame_breath = { name = "Flame Breath", cd = 6, icon = I .. "Spell_Fire_Fire",
    effects = { { kind = "gravity", pct = 0.15 } } },
  grave_chill = { name = "Grave Chill", cd = 4, icon = I .. "Spell_Shadow_RaiseDead",
    effects = { { kind = "spawn", type = "shadow", n = 3 } } },
  rhahkzor_slam = { name = "Ogre Slam", cd = 7, icon = I .. "Ability_Warrior_Cleave",
    effects = { { kind = "strike", atkMult = 4 }, { kind = "delay", turns = 1 } } },
  cutthroat = { name = "Cut-throat", cd = 6, icon = I .. "Ability_BackStab",
    effects = { { kind = "spawn", type = "shadow", n = 5 }, { kind = "moveTime", seconds = 1, turns = 1 } } },

  -- Shadowfang Keep (Revision 5)
  moonlit_prowl = { name = "Moonlit Prowl", cd = 5, icon = I .. "ArtifactAbility_BalanceDruid_FullMoon",
    effects = { { kind = "spawn", type = "shadow", n = 4 } } },
  dark_mending = { name = "Dark Mending", cd = 5, icon = I .. "Spell_Shadow_DarkRitual",
    effects = { { kind = "convert", from = "shadow", to = "heal" } } },
  spectral_wail = { name = "Spectral Wail", cd = 7, icon = I .. "Spell_Shadow_Haunting",
    effects = { { kind = "delay", turns = 1 }, { kind = "cleanse" }, { kind = "unlock" } } },
  call_of_the_pack = { name = "Call of the Pack", cd = 7, icon = I .. "Ability_Warlock_HowlOfTerror",
    effects = { { kind = "buff", family = "worgen", atkMult = 1.5, turns = 2 }, { kind = "spawn", type = "shadow", n = 3 } } },
  lupine_howl = { name = "Lupine Howl", cd = 7, icon = I .. "Spell_Nature_SpiritWolf",
    effects = { { kind = "delay", turns = 1 }, { kind = "spawn", type = "shadow", n = 5 } } },

  -- Blackfathom Deeps (Rising Water: the Sea Witch line drains it)
  warlord_rally = { name = "Warlord's Rally", cd = 7, icon = I .. "INV_Misc_Head_Murloc_01",
    effects = { { kind = "buff", family = "murloc", atkMult = 1.5, turns = 2 }, { kind = "spawn", type = "nature", n = 3 } } },
  shell_ward = { name = "Shell Ward", cd = 7, icon = I .. "INV_Misc_Fish_Turtle_01",
    effects = { { kind = "shield", reduce = 0.6, turns = 2 } } },
  ebb_tide = { name = "Ebb Tide", cd = 5, icon = I .. "Spell_Frost_SummonWaterElemental",
    effects = { { kind = "drain" }, { kind = "spawn", type = "frost", n = 3 } } },
  twilight_rite = { name = "Twilight Rite", cd = 5, icon = I .. "Spell_Shadow_Twilight",
    effects = { { kind = "convert", from = "frost", to = "shadow" } } },
  frost_volley = { name = "Frost Volley", cd = 6, icon = I .. "Spell_Frost_FrostBolt02",
    effects = { { kind = "drain" }, { kind = "strike", atkMult = 5, attr = "frost" } } },

  -- Gnomeregan (Volatile Bombs: the Mechano-Tank line defuses them)
  overdrive = { name = "Overdrive", cd = 6, icon = I .. "INV_Gizmo_05",
    effects = { { kind = "moveTime", seconds = 2, turns = 1 }, { kind = "spawn", type = "fire", n = 3 },
                { kind = "spawn", type = "nature", n = 3 } } },
  defusal_kit = { name = "Defusal Kit", cd = 5, icon = I .. "INV_Misc_Bomb_05",
    effects = { { kind = "defuse", to = "fire" }, { kind = "convert", from = "blight", to = "fire" } } },
  megavolt = { name = "Megavolt", cd = 7, icon = I .. "Spell_Nature_LightningOverload",
    effects = { { kind = "gravity", pct = 0.2 } } },
  scrub_down = { name = "Scrub Down", cd = 5, icon = I .. "Spell_Nature_NullifyDisease",
    effects = { { kind = "cleanse" }, { kind = "spawn", type = "nature", n = 3 } } },
  coin_operated = { name = "Pummel", cd = 6, icon = I .. "Ability_Warrior_PunishingBlow",
    effects = { { kind = "defuse", to = "fire" }, { kind = "strike", atkMult = 5, attr = "fire" } } },
}

ns.Leaders = {
  -- Contract leaders: optional new play styles, existing leaders keep their balance.
  tidal_ranks = { name = "Tidal Ranks", effects = { { kind = "rows", attr = "frost", n = 1, base = 2, atk = 2.5 } } },
  ember_chain = { name = "Ember Chain", effects = { { kind = "connected", attr = "fire", n = 6, base = 1.5, atk = 2.5 } } },
  storm_cross = { name = "Storm Cross", effects = { { kind = "shape", attr = "nature", shape = "cross", base = 2, atk = 2.5 } } },
  flame_corner = { name = "Flame Corner", effects = { { kind = "shape", attr = "fire", shape = "L", base = 1.5, atk = 2.5 } } },
  hold_the_line = { name = "Hold the Line", effects = { { kind = "hpAbove", pct = 0.5, base = 1.5, atk = 2.5 }, { kind = "hpAbove", pct = 0.5, reduce = 0.2 } } },
  cornered_fang = { name = "Cornered Fang", effects = { { kind = "hpBelow", pct = 0.5, base = 2, atk = 2.5 }, { kind = "hpBelow", pct = 0.5, reduce = 0.25 } } },
  pursuit = { name = "Pursuit", effects = { { kind = "stat", atk = 2 }, { kind = "followUp", n = 3, amount = 150 } } },
  mending_tide = { name = "Mending Tide", effects = { { kind = "stat", atk = 2 }, { kind = "autoHeal", amount = 100 } } },

  -- Starter leaders and their evolved forms. Each evolved form beats the Hogger-class leaders
  -- (flat x2 ATK for a family) once its board condition is met, and matches them when it is not.
  mrglglgl = { name = "Mrglglgl!",
    effects = { { kind = "stat", family = "murloc", hp = 1.3 },
                { kind = "attrsAll", attrs = { "frost", "nature" }, family = "murloc", base = 1.5, atk = 2.5 } } },
  mrglglgl_tide = { name = "Mrglglgl Tide!",
    effects = { { kind = "stat", family = "murloc", hp = 1.5 },
                { kind = "attrsAll", attrs = { "frost", "nature" }, family = "murloc", base = 2, atk = 3 } } },
  you_no_take_candle = { name = "You No Take Candle!",
    effects = { { kind = "moveTime", seconds = 1.5 },
                { kind = "bigMatch", n = 4, attr = "fire", forAttr = "fire", atk = 2.5 } } },
  candle_is_mine = { name = "Candle Is Mine!",
    effects = { { kind = "moveTime", seconds = 2 }, { kind = "stat", family = "kobold", hp = 1.3 },
                { kind = "bigMatch", n = 4, attr = "fire", family = "kobold", forAttr = "fire", base = 2, atk = 3 } } },
  zug_zug = { name = "Zug Zug",
    effects = { { kind = "rainbow", n = 3, family = "peon", atk = 1.5, step = 1, max = 3.5 },
                { kind = "stat", rcv = 1.5 } } },
  work_complete = { name = "Work Complete!",
    effects = { { kind = "rainbow", n = 3, family = "peon", base = 2, atk = 2.5, step = 1, max = 4 },
                { kind = "stat", rcv = 1.5, hp = 1.3 } } },

  -- Starter companions
  shore_gatherer = { name = "Shore Gatherer",
    effects = { { kind = "stat", family = "murloc", rcv = 2, hp = 1.2 } } },
  oracle_sight = { name = "Oracle's Sight",
    effects = { { kind = "moveTime", seconds = 1 }, { kind = "stat", attr = "frost", atk = 1.5 } } },
  coastrunner = { name = "Run the Coast",
    effects = { { kind = "stat", attr = "nature", atk = 1.5, hp = 1.2 } } },
  hold_the_tunnel = { name = "Hold the Tunnel",
    effects = { { kind = "damageReduction", pct = 0.2 } } },
  candle_light = { name = "Candle Light",
    effects = { { kind = "stat", family = "kobold", atk = 1.5 }, { kind = "moveTime", seconds = 0.5 } } },
  heavy_lifting = { name = "Heavy Lifting",
    effects = { { kind = "stat", hp = 1.3 }, { kind = "healMult", mult = 1.5 } } },
  for_the_alliance = { name = "Light of the Shire",
    effects = { { kind = "stat", attr = "holy", atk = 1.5, rcv = 1.3 } } },
  tinker_time = { name = "Tinker Time",
    effects = { { kind = "combos", n = 4, atk = 2 } } },
  dig_deep = { name = "Dig Deep",
    effects = { { kind = "stat", attr = "shadow", atk = 1.75 } } },

  -- Recruitables
  mother_lode = { name = "Mother Lode",
    effects = { { kind = "stat", family = "kobold", hp = 1.2 }, { kind = "bigMatch", n = 5, attr = "fire", atk = 2 } } },
  pack_hunter = { name = "Pack Hunter",
    effects = { { kind = "stat", families = { "beast", "gnoll" }, atk = 1.5 } } },
  thick_fur = { name = "Thick Fur",
    effects = { { kind = "stat", family = "beast", hp = 1.75 }, { kind = "damageReduction", pct = 0.1 } } },
  riverpaw_totem = { name = "Riverpaw Totem",
    effects = { { kind = "stat", family = "gnoll", hp = 1.3, rcv = 2 } } },
  riverpaw_rage = { name = "Riverpaw Rage",
    effects = { { kind = "stat", family = "gnoll", atk = 2 } } },
  big_bad_hogger = { name = "Big Bad Hogger",
    effects = { { kind = "stat", families = { "gnoll", "beast" }, hp = 1.5, atk = 2 } } },
  harvest_time = { name = "Harvest Time",
    effects = { { kind = "stat", family = "mechanical", hp = 1.5 }, { kind = "healMult", mult = 1.5 } } },
  brotherhood = { name = "Brotherhood",
    effects = { { kind = "stat", family = "defias", atk = 2 }, { kind = "moveTime", seconds = 1 } } },
  torch_the_fields = { name = "Torch the Fields",
    effects = { { kind = "stat", attr = "fire", atk = 1.5 }, { kind = "stat", attr = "shadow", atk = 1.5 } } },
  elemental_fury = { name = "Elemental Fury",
    effects = { { kind = "attrsAll", attrs = { "fire", "frost", "nature" }, family = "elemental", base = 1.5, atk = 3.5 } } },
  rising_tide = { name = "Rising Tide",
    effects = { { kind = "combos", n = 4, forAttr = "frost", atk = 2 }, { kind = "stat", rcv = 1.2 } } },
  bedrock = { name = "Bedrock",
    effects = { { kind = "stat", family = "elemental", hp = 1.5 }, { kind = "damageReduction", pct = 0.15 } } },
  dragons_hunger = { name = "Dragon's Hunger",
    effects = { { kind = "bigMatch", n = 5, atk = 2 } } },
  restless_dead = { name = "Restless Dead",
    effects = { { kind = "stat", family = "undead", atk = 1.5, hp = 1.5 } } },
  slow_and_steady = { name = "Me Smash Slow",
    effects = { { kind = "damageReduction", pct = 0.25 }, { kind = "stat", attr = "nature", atk = 1.5 } } },
  brotherhood_rises = { name = "The Brotherhood Rises",
    effects = { { kind = "combos", n = 5, family = "defias", base = 1.5, atk = 3 } } },

  -- Shadowfang Keep (Revision 5)
  moonlit_hunt = { name = "Moonlit Hunt",
    effects = { { kind = "multiCombo", attr = "shadow", n = 2, forAttr = "shadow", atk = 2 } } },
  twilight_pact = { name = "Twilight Pact",
    effects = { { kind = "stat", family = "worgen", hp = 1.3, rcv = 1.5 }, { kind = "healMult", mult = 1.25 } } },
  chill_of_the_grave = { name = "Chill of the Grave",
    effects = { { kind = "moveTime", seconds = 1 }, { kind = "damageReduction", pct = 0.15 } } },
  master_of_the_pack = { name = "Master of the Pack",
    effects = { { kind = "stat", family = "worgen", hp = 1.3 },
                { kind = "multiCombo", attr = "shadow", n = 2, family = "worgen", base = 2.5, atk = 3.5 } } },
  -- Packleader Nandos (evolved with Arugal's staff). x4 at its condition: with a x2 helper (Moonlit Hunt,
  -- Dragon's Hunger) a Shadow worgen reaches the x8 cap exactly (tests/balance_test.lua).
  lord_of_the_pack = { name = "Lord of the Pack",
    effects = { { kind = "stat", family = "worgen", hp = 1.5 },
                { kind = "multiCombo", attr = "shadow", n = 2, family = "worgen", base = 3, atk = 4 } } },

  -- Blackfathom Deeps
  murloc_warlord = { name = "Murloc Warlord",
    effects = { { kind = "stat", family = "murloc", hp = 1.3 }, { kind = "combos", n = 5, family = "murloc", base = 2.5, atk = 3.25 } } },
  ancient_shell = { name = "Ancient Shell",
    effects = { { kind = "stat", hp = 1.3 }, { kind = "damageReduction", pct = 0.3 } } },
  siren_song = { name = "Siren Song",
    effects = { { kind = "stat", attr = "frost", atk = 1.5 }, { kind = "healMult", mult = 1.25 } } },
  dark_devotion = { name = "Dark Devotion",
    effects = { { kind = "stat", attr = "shadow", atk = 1.5 }, { kind = "stat", attr = "holy", atk = 1.5 } } },
  -- Lady Sarevess (the Sea Witch evolved with the Fathom Core).
  call_of_the_deep = { name = "Call of the Deep",
    effects = { { kind = "stat", families = { "naga", "murloc" }, hp = 1.3 },
                { kind = "attrsAll", attrs = { "frost", "nature" }, families = { "naga", "murloc" }, base = 2, atk = 3 } } },

  -- Gnomeregan
  king_of_gnomeregan = { name = "King of Gnomeregan",
    effects = { { kind = "combos", n = 5, families = { "gnome", "mechanical" }, base = 2, atk = 2.5 },
                { kind = "damageReduction", pct = 0.15 } } },
  armor_plating = { name = "Armor Plating",
    effects = { { kind = "stat", family = "mechanical", hp = 1.5 }, { kind = "damageReduction", pct = 0.1 } } },
  high_voltage = { name = "High Voltage",
    effects = { { kind = "combos", n = 4, forAttr = "nature", base = 1.5, atk = 2.5 } } },
  survivors = { name = "Survivors",
    effects = { { kind = "stat", family = "gnome", hp = 1.5, rcv = 1.5 } } },
  -- Crowd Pummeler 9-60 (the Mechano-Tank evolved with Thermaplugg's Gyro-Core).
  pummel_protocol = { name = "Pummel Protocol",
    effects = { { kind = "stat", family = "mechanical", hp = 1.3 },
                { kind = "combos", n = 4, family = "mechanical", base = 2, atk = 3 } } },
}

-- Enemy actions. `action` is the rule; the rest are its numbers. `cd` = turns between the intent
-- appearing and the action landing (defaults to the enemy's cd).
--   attack{mult, hits}  blight{n}  poison{mult, turns}  bind{turns}  shield{reduce, turns}
--   absorb{attr, turns}  comboShield{combos, turns}  haste{seconds, turns}  heal{pct}  wait{}
-- Revision 5 (curses):
--   convert{from, to}   every `from` orb on the board becomes `to` (Curse of the Worgen: Heal -> Shadow)
--   phase{turns}        the enemy cannot be hit or selected for `turns` of the team's moves (Shadow Port)
--   veil{mult, turns}   the team's Heal-orb healing is multiplied by `mult` for `turns` moves
-- Board mechanics (docs/DESIGN.md, "Board mechanics"):
--   flood{rows | cells, turns}   Rising Water: the bottom `rows` rows, or `cells` random dry cells, are
--                                flooded for `turns` of the team's moves (orbs there never match)
--   bombs{n, fuse, mult | dmg}   Volatile Bombs: n random orbs become bombs; each one still on the board
--                                after `fuse` moves explodes for ATK x mult (or a flat `dmg`) and turns Blight
--   lock{n | of}                 Locked orbs: n random orbs, or every orb of type `of`, are locked (they cannot be
--                                picked up or moved through; matching them frees them). At most Board.lockMax(b) at once (12 on 6x5, 17 on 7x6).
--   clouds{w, h, turns}          Clouds: a w x h patch of the board (placed at random) is drawn as a cloud for `turns` moves. The orbs under
--                                it still move and match; the player just cannot read them.
--   hide{n, turns}               Hidden orbs: n random orbs show a cover for `turns` moves (until matched). Only the board view hides the colour;
--                                the core and the rules know it.
--   dim{n, turns}                Dimmed orbs: n random orbs cannot be part of a match for `turns` moves (they break a line, like
--                                an orb under water). They still move, swap and fall.
--   tape{axis, n, turns}         Tape: n random columns ("col") or rows ("row"), at most 2, are taped for `turns` moves: nothing in
--                                them can be picked up or entered by the held orb, but their orbs still match and fall.
--   spinners{n, turns}           Spinners: n random cells turn the orb on them one type per swap of the move (Fire, Frost, Nature, Holy,
--                                Shadow, Heal, Fire...; Board.SPIN_ORDER) for `turns` moves. The final type depends only on the path.
--   forceStart{}                 Forced start: the team's next move must begin on one marked orb (a random free orb picked when it lands).
--   poisonOrbs{n}                Poison orbs: n random orbs become Poison (matching one hurts the team). At most Board.POISON_MAX.
-- bind{turns, n}: `n` (default 1) members at once (Blackfathom, Kelris's Sleep).
ns.EnemyActions = {
  skill_drain = { action = "skillDelay", name = "Skill Drain", amount = 2, icon = I .. "Spell_Nature_Sleep" },
  scramble_leader = { action = "leaderSwap", name = "Scramble", turns = 2, icon = I .. "Spell_Nature_Sleep" },
  weaken_team = { action = "atkDown", name = "Weaken", reduce = 0.25, turns = 2, icon = I .. "Spell_Shadow_ShadowBolt" },
  wither_team = { action = "rcvDown", name = "Wither", reduce = 0.25, turns = 2, icon = I .. "Spell_Shadow_ShadowMend" },
  shadow_team = { action = "attributeChange", name = "Shadow Shift", attr = "shadow", turns = 1, icon = I .. "Spell_Shadow_ShadowBolt" },
  -- Awoken Bind (#17): the team's awakenings are off for `turns` moves (a 5+ Heal combo takes one off).
  awoken_bind = { action = "awokenBind", name = "Awoken Bind", turns = 3, icon = I .. "Spell_Shadow_NetherCloak" },
  -- Heroic Arugal's opener: 2 moves (3 took the Kobold squad to 43% in Heroic Shadowfang L20).
  arugal_awoken_bind = { action = "awokenBind", name = "Awoken Bind", turns = 2, icon = I .. "Spell_Shadow_NetherCloak" },

  damage_void = { action = "damageVoid", name = "Damage Void", threshold = 3000, turns = 2, icon = I .. "Ability_Warrior_ShieldWall" },
  damage_absorb = { action = "damageAbsorb", name = "Damage Absorb", threshold = 3000, turns = 2, icon = I .. "Spell_Holy_PowerWordShield" },
  last_stand = { action = "resolve", name = "Last Stand", threshold = 0.5, turns = 3, icon = I .. "Ability_Warrior_ShieldWall" },
  -- Generic attacks
  bite = { action = "attack", name = "Bite", mult = 1, icon = I .. "Ability_Hunter_Pet_Wolf" },
  claw = { action = "attack", name = "Claw", mult = 1, icon = I .. "Ability_Druid_Rake" },
  gore = { action = "attack", name = "Gore", mult = 1.4, icon = I .. "Ability_Hunter_Pet_Boar" },
  maul = { action = "attack", name = "Maul", mult = 1.5, icon = I .. "Ability_Druid_Maul" },
  stab = { action = "attack", name = "Stab", mult = 1, icon = I .. "Ability_BackStab" },
  pickaxe = { action = "attack", name = "Pickaxe Swing", mult = 1, icon = I .. "INV_Pick_02" },
  candle_burn = { action = "attack", name = "Candle Burn", mult = 1.2, icon = I .. "Spell_Fire_Fire" },
  slash = { action = "attack", name = "Slash", mult = 1, icon = I .. "Ability_Warrior_Cleave" },
  double_slash = { action = "attack", name = "Twin Slash", mult = 0.7, hits = 2, icon = I .. "Ability_DualWield" },
  scythe = { action = "attack", name = "Scythe Sweep", mult = 1.3, icon = I .. "INV_Misc_Gear_01" },
  fireball = { action = "attack", name = "Fireball", mult = 1.5, icon = I .. "Spell_Fire_FlameBolt" },
  shadow_bolt = { action = "attack", name = "Shadow Bolt", mult = 1.4, icon = I .. "Spell_Shadow_ShadowBolt" },
  bone_rattle = { action = "attack", name = "Bone Rattle", mult = 0.6, hits = 2, icon = I .. "Spell_Shadow_RaiseDead" },
  dust_slam = { action = "attack", name = "Dust Slam", mult = 1.2, icon = I .. "Spell_Nature_Cyclone" },
  wave_crash = { action = "attack", name = "Wave Crash", mult = 1.2, icon = I .. "Spell_Frost_FrostBolt02" },
  wrench = { action = "attack", name = "Wrench Whack", mult = 1, icon = I .. "INV_Misc_Wrench_01" },
  smash = { action = "attack", name = "Smash", mult = 1.6, icon = I .. "Ability_Warrior_Cleave" },
  sniff = { action = "wait", name = "Sniffs around", icon = I .. "Ability_Hunter_Pet_Wolf" },

  -- Utility
  poison_bite = { action = "poison", name = "Venom", mult = 0.35, turns = 3, icon = I .. "Spell_Nature_CorrosiveBreath" },
  net = { action = "bind", name = "Net", turns = 2, icon = I .. "Spell_Nature_StrangleVines" },
  hamstring = { action = "bind", name = "Hamstring", turns = 1, icon = I .. "Ability_ShockWave" },
  mystic_mend = { action = "heal", name = "Healing Wave", pct = 0.25, icon = I .. "Spell_Nature_HealingWaveGreater" },
  hide_up = { action = "shield", name = "Hunker Down", reduce = 0.5, turns = 2, icon = I .. "Ability_Warrior_DefensiveStance" },
  rally = { action = "haste", name = "Rush", seconds = 1, turns = 2, icon = I .. "Ability_Rogue_Sprint" },
  blight_dust = { action = "blight", name = "Dirty Trick", n = 3, icon = I .. "Spell_Shadow_CallofBone" },

  -- Hogger
  hogger_swipe = { action = "attack", name = "Gnoll Swipe", mult = 1, icon = I .. "Ability_Druid_Rake" },
  savage_maul = { action = "attack", name = "Savage Maul", mult = 3, cd = 3, icon = I .. "Ability_Druid_Maul" },
  hogger_howl = { action = "haste", name = "Terrifying Howl", seconds = 1, turns = 2, icon = I .. "Ability_Hunter_Pet_Wolf" },

  -- Foe Reaper 4000
  reaper_harvest = { action = "attack", name = "Harvest", mult = 1, hits = 2, icon = I .. "INV_Misc_Gear_01" },
  overheat = { action = "absorb", name = "Overheat", attr = "fire", turns = 2, icon = I .. "Spell_Fire_Incinerate" },
  reaper_thresh = { action = "attack", name = "Thresh", mult = 2.5, cd = 2, icon = I .. "INV_Misc_Gear_01" },
  oil_slick = { action = "blight", name = "Oil Spill", n = 4, icon = I .. "Spell_Shadow_CallofBone" },

  -- Westfall elite (Revision 3: the combo shield is taught before VanCleef)
  smoke_bomb = { action = "comboShield", name = "Smoke Bomb", combos = 3, turns = 2, cd = 1, icon = I .. "Ability_Rogue_Smoke" },

  -- Deadmines
  ogre_wall = { action = "comboShield", name = "Ogre Wall", combos = 3, turns = 2, icon = I .. "Ability_Warrior_ShieldWall" },
  rhahkzor_smash = { action = "attack", name = "Rhahk'Zor Smash", mult = 2.2, cd = 2, icon = I .. "Ability_Warrior_Cleave" },
  ogre_guard = { action = "shield", name = "Big Guard", reduce = 0.5, turns = 2, icon = I .. "Ability_Warrior_DefensiveStance" },
  molten_slag = { action = "blight", name = "Molten Slag", n = 5, icon = I .. "Spell_Fire_Incinerate" },
  slag_burn = { action = "poison", name = "Slag Burn", mult = 0.5, turns = 3, icon = I .. "Spell_Fire_Immolation" },
  gilnid_hammer = { action = "attack", name = "Smelting Hammer", mult = 1.6, icon = I .. "INV_Hammer_20" },
  vancleef_vanish = { action = "comboShield", name = "Cloak of Shadows", combos = 4, turns = 3, icon = I .. "Spell_Shadow_NetherCloak" },
  blade_flurry = { action = "attack", name = "Blade Flurry", mult = 0.6, hits = 4, cd = 2, icon = I .. "Ability_Warrior_PunishingBlow" },
  vancleef_stab = { action = "attack", name = "Cutthroat", mult = 1.4, icon = I .. "Ability_BackStab" },
  vancleef_bind = { action = "bind", name = "Kidney Shot", turns = 2, icon = I .. "Ability_Rogue_KidneyShot" },
  vancleef_rally = { action = "haste", name = "Rally the Brotherhood", seconds = 1.5, turns = 2, icon = I .. "Ability_Warrior_BattleShout" },

  -- Shadowfang Keep (Revision 5)
  curse_of_the_worgen = { action = "convert", name = "Curse of the Worgen", from = "heal", to = "shadow",
    icon = I .. "Ability_Creature_Cursed_02" },
  shadow_port = { action = "phase", name = "Shadow Port", turns = 1, icon = I .. "Spell_Shadow_Teleport" },
  veil_of_shadow = { action = "veil", name = "Veil of Shadow", mult = 0.5, turns = 2, icon = I .. "Spell_Shadow_GatherShadows" },
  soul_drain = { action = "attack", name = "Soul Drain", mult = 1.6, icon = I .. "Spell_Shadow_LifeDrain02" },
  chill_touch = { action = "attack", name = "Chilling Touch", mult = 1.1, icon = I .. "Spell_Shadow_ChillTouch" },
  spirit_wail = { action = "haste", name = "Mournful Wail", seconds = 1, turns = 2, icon = I .. "Spell_Shadow_PsychicScream" },
  haunting = { action = "poison", name = "Haunting", mult = 0.35, turns = 3, icon = I .. "Ability_Warlock_Haunt" },
  spectral_blade = { action = "attack", name = "Spectral Blade", mult = 1.6, icon = I .. "Spell_Frost_ChainsOfIce" },
  hammer_of_justice = { action = "bind", name = "Hammer of Justice", turns = 1, icon = I .. "Ability_Paladin_HammeroftheRighteous" },
  holy_light = { action = "heal", name = "Holy Light", pct = 0.2, icon = I .. "Spell_Holy_FlashHeal" },
  crusader_strike = { action = "attack", name = "Crusader Strike", mult = 1.4, icon = I .. "Spell_Holy_HolySmite" },
  pack_frenzy = { action = "attack", name = "Pack Frenzy", mult = 0.6, hits = 3, icon = I .. "Ability_Druid_Mangle" },
  call_the_pack = { action = "haste", name = "Call the Pack", seconds = 1, turns = 2, icon = I .. "Ability_Hunter_BeastCall" },
  feral_maul = { action = "attack", name = "Feral Maul", mult = 2, cd = 2, icon = I .. "Ability_Druid_FerociousBite" },
  void_bolt = { action = "attack", name = "Void Bolt", mult = 1.6, icon = I .. "Spell_Shadow_ShadowBolt" },
  thundershock = { action = "attack", name = "Thundershock", mult = 2.6, icon = I .. "Spell_Shadow_ShadowFury" },
  void_slam = { action = "attack", name = "Void Slam", mult = 1, icon = I .. "Spell_Shadow_SummonVoidwalker" },

  -- Board mechanics: Blackfathom Deeps floods (Tide Priestess, Twilight Aquamancer, Aku'mai), Gnomeregan
  -- throws bombs (Dark Iron Agent here, Thermaplugg's own below).
  rising_water = { action = "flood", name = "Rising Water", rows = 1, turns = 2, icon = I .. "Spell_Shaman_TidalWaves" },
  rising_tide = { action = "flood", name = "Rising Tide", rows = 2, turns = 2, icon = I .. "Spell_Shaman_TidalWaves" },
  flash_flood = { action = "flood", name = "Flash Flood", cells = 6, turns = 2, icon = I .. "Spell_Frost_SummonWaterElemental" },
  -- Deadmines Heroic (the Overseer's heroicPattern): the top row and left column are buried (Board.caveInCells).
  cave_in = { action = "flood", name = "Cave-in", area = "cavein", turns = 2, icon = I .. "Spell_Nature_EarthElemental_Totem" },
  bomb_toss = { action = "bombs", name = "Bomb Toss", n = 3, fuse = 3, mult = 1, icon = I .. "INV_Misc_Bomb_01" },
  -- Hazards that only Heroic enemies cast (Dungeons heroic.hazards): locked orbs and Poison orbs.
  chains_of_justice = { action = "lock", name = "Chains of Justice", n = 4, icon = I .. "Spell_Frost_ChainsOfIce" },
  poison_flask = { action = "poisonOrbs", name = "Poison Flask", n = 3, icon = I .. "Spell_Nature_CorrosiveBreath" },
  dust_cloud = { action = "clouds", name = "Dust Cloud", w = 3, h = 2, turns = 2, icon = I .. "Spell_Shadow_PlagueCloud" },
  smokescreen = { action = "hide", name = "Smokescreen", n = 5, turns = 2, icon = I .. "Ability_Rogue_Smoke" },
  whirlpool = { action = "spinners", name = "Whirlpool", n = 4, turns = 3, icon = I .. "Spell_Nature_Cyclone" },
  charge_mark = { action = "forceStart", name = "Charge", icon = I .. "Ability_Hunter_Pet_Boar" },
  duct_tape = { action = "tape", name = "Duct Tape", axis = "col", n = 1, turns = 2, icon = I .. "INV_Misc_Net_01" },
  numbing_chill = { action = "dim", name = "Numbing Chill", n = 4, turns = 2, icon = I .. "Spell_Frost_FrostNova" },
  -- A template no enemy uses: locks every orb of one type (`of`) instead of random ones.
  lock_down = { action = "lock", name = "Lock Down", of = "fire", icon = I .. "Spell_Frost_ChainsOfIce" },
  bomb_volley = { action = "bombs", name = "Bomb Volley", n = 5, fuse = 2, mult = 0.7, icon = I .. "INV_Misc_Bomb_02" },

  -- Blackfathom Deeps
  trident_thrust = { action = "attack", name = "Trident Thrust", mult = 1.3, icon = I .. "INV_Spear_04" },
  crushing_pinch = { action = "attack", name = "Crushing Pinch", mult = 0.7, hits = 2, icon = I .. "Ability_Hunter_Pet_Crab" },
  snapping_bite = { action = "attack", name = "Snapping Bite", mult = 1.2, icon = I .. "Ability_Hunter_Pet_Turtle" },
  shell_guard = { action = "shield", name = "Shell Guard", reduce = 0.6, turns = 2, icon = I .. "INV_Misc_Fish_Turtle_01" },
  ghamoo_crush = { action = "attack", name = "Shell Crush", mult = 2, cd = 2, icon = I .. "Ability_Warrior_Cleave" },
  frost_bolt = { action = "attack", name = "Frost Bolt", mult = 1.3, icon = I .. "Spell_Frost_FrostBolt02" },
  tidal_mend = { action = "heal", name = "Tidal Mend", pct = 0.2, icon = I .. "Spell_Nature_HealingWaveGreater" },
  frost_arrows = { action = "attack", name = "Frost Arrows", mult = 0.6, hits = 3, icon = I .. "INV_Ammo_Arrow_02" },
  dark_mend = { action = "heal", name = "Dark Mending", pct = 0.2, icon = I .. "Spell_Shadow_ShadowMend" },
  murloc_spear = { action = "attack", name = "Murloc Spear", mult = 1.3, icon = I .. "INV_Spear_02" },
  kelris_sleep = { action = "bind", name = "Sleep", n = 2, turns = 2, icon = I .. "Spell_Nature_Sleep" },
  mind_blast = { action = "attack", name = "Mind Blast", mult = 1.5, icon = I .. "Spell_Shadow_UnholyFrenzy" },
  akumai_bite = { action = "attack", name = "Hydra Bite", mult = 1.2, icon = I .. "Ability_Hunter_Pet_Crocolisk" },
  akumai_crush = { action = "attack", name = "Crushing Coils", mult = 2.2, cd = 2, icon = I .. "Ability_Warrior_Cleave" },

  -- Gnomeregan
  irradiate = { action = "poison", name = "Irradiate", mult = 0.4, turns = 3, icon = I .. "Spell_Shadow_CreepingPlague" },
  toxic_spill = { action = "blight", name = "Toxic Spill", n = 4, icon = I .. "Ability_Creature_Disease_02" },
  radiation_burst = { action = "blight", name = "Radiation Burst", n = 5, icon = I .. "Spell_Shadow_PlagueCloud" },
  ooze_slam = { action = "attack", name = "Ooze Slam", mult = 1.3, icon = I .. "INV_Misc_Slime_01" },
  cannon_blast = { action = "attack", name = "Cannon Blast", mult = 1.4, icon = I .. "INV_Gizmo_GnomishFlameTurret" },
  chomp = { action = "attack", name = "Chomp", mult = 1.5, icon = I .. "Hunter_PVP_DireBeastBasilisk" },
  trogg_roar = { action = "haste", name = "Trogg Roar", seconds = 1, turns = 2, icon = I .. "Ability_Warrior_BattleShout" },
  megavolt_bolt = { action = "attack", name = "Megavolt", mult = 1.6, icon = I .. "Spell_Nature_LightningBolt" },
  chain_bolt = { action = "attack", name = "Chain Bolt", mult = 0.7, hits = 2, icon = I .. "Spell_Nature_ChainLightning" },
  static_field = { action = "haste", name = "Static Field", seconds = 1, turns = 2, icon = I .. "Spell_Nature_LightningOverload" },
  pummel = { action = "attack", name = "Pummel", mult = 0.55, hits = 4, cd = 2, icon = I .. "Ability_Warrior_PunishingBlow" },
  arcing_smash = { action = "attack", name = "Arcing Smash", mult = 1.5, icon = I .. "Ability_Warrior_Cleave" },
  thermaplugg_bombs = { action = "bombs", name = "Activate Bombs", n = 3, fuse = 4, mult = 0.8, icon = I .. "INV_Misc_Bomb_01" },
  thermaplugg_volley = { action = "bombs", name = "Bomb Frenzy", n = 5, fuse = 3, mult = 0.6, icon = I .. "INV_Misc_Bomb_02" },
  knockout_punch = { action = "attack", name = "Knock Away", mult = 1.6, icon = I .. "INV_Gauntlets_04" },
  steam_blast = { action = "attack", name = "Steam Blast", mult = 1.1, icon = I .. "Spell_Fire_Fire" },
}

for key, a in pairs(ns.Actives) do a.key = key end
for key, l in pairs(ns.Leaders) do l.key = key end
