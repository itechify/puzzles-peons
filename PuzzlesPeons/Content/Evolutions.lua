local ADDON, ns = ...
-- Forms use verified art from Content/EvolutionArt.lua.
-- Registration lives here so additions to the base roster remain independent.
-- #83: the 4-star tier, cap 50. Every form generated below from a 3-star boss recruit is 4-star by the rarity rule (base + 1).
-- The authored top evolutions join it: Packleader Nandos (the boss recruit Wolf Master Nandos's form) and the three
-- starter leaders' forms. They keep their stat lines (statLevel 25: the same stats as before at every level up to 25)
-- and gain the 4-star cap and latent slots (Core/Latent.lua: 6). Their awakenings stay as tuned (4 or 5, the most a form has).
ns.RarityCap[4] = 50
ns.FourStarAuthored = { "packleader_nandos", "murloc_tidecaller", "kobold_candlekeeper", "peon_foreman" }
for _, key in ipairs(ns.FourStarAuthored) do
  local c = ns.Creatures[key]
  c.statLevel = c.statLevel or ns.RarityStatLevel[c.rarity]
  c.rarity, c.maxLevel = 4, ns.RarityCap[4]
end
local forms = {
  { "murloc_forager", "murloc_forager_ascended", "Reef Forager" },
  { "murloc_oracle", "murloc_oracle_ascended", "Deep Oracle" },
  { "murloc_coastrunner", "murloc_coastrunner_ascended", "Reef Runner" },
  { "kobold_tunneler", "kobold_tunneler_ascended", "Tunnel Warden" },
  { "kobold_vermin", "kobold_vermin_ascended", "Candle Guard" },
  { "kobold_laborer", "kobold_laborer_ascended", "Ore Hauler" },
  { "human_peasant", "human_peasant_ascended", "Shire Steward" },
  { "gnome_tinker", "gnome_tinker_ascended", "Gearmaster" },
  { "forsaken_gravedigger", "forsaken_gravedigger_ascended", "Grave Warden" },
  { "kobold_miner", "kobold_miner_ascended", "Deep Miner" },
  { "timber_wolf", "timber_wolf_ascended", "Elder Wolf" },
  { "young_forest_bear", "young_forest_bear_ascended", "Forest Guardian" },
  { "riverpaw_mystic", "riverpaw_mystic_ascended", "Riverpaw Elder" },
  { "riverpaw_brute", "riverpaw_brute_ascended", "Riverpaw Crusher" },
  { "hogger", "hogger_ascended", "Hogger the Dread" },
  { "harvest_golem", "harvest_golem_ascended", "Harvest Reaper" },
  { "defias_bandit", "defias_bandit_ascended", "Defias Enforcer" },
  { "defias_pillager", "defias_pillager_ascended", "Defias Arsonist" },
  { "fire_elemental", "fire_elemental_ascended", "Blazing Elemental" },
  { "water_elemental", "water_elemental_ascended", "Surging Elemental" },
  { "earth_elemental", "earth_elemental_ascended", "Granite Elemental" },
  { "black_whelp", "black_whelp_ascended", "Black Drake" },
  { "rhahkzor", "rhahkzor_ascended", "Rhahk'Zor the Huge" },
  { "edwin_vancleef", "edwin_vancleef_ascended", "Master VanCleef" },
  { "shadowfang_moonwalker", "shadowfang_moonwalker_ascended", "Moonfang Stalker" },
  { "shadowfang_darksoul", "shadowfang_darksoul_ascended", "Moonfang Mender" },
  { "tormented_spirit", "tormented_spirit_ascended", "Restless Wraith" },
  { "gelihast", "gelihast_ascended", "Warlord Gelihast" },
  { "ghamoo_ra", "ghamoo_ra_ascended", "Ancient Ghamoo-ra" },
  { "twilight_acolyte", "twilight_acolyte_ascended", "Twilight Adept" },
  { "mekgineer_thermaplugg", "mekgineer_thermaplugg_ascended", "Overlord Thermaplugg" },
  { "electrocutioner_6000", "electrocutioner_6000_ascended", "Electro 9000" },
  { "leper_gnome", "leper_gnome_ascended", "Irradiated Veteran" },
}
local branches = {
  { "timber_wolf", "winter_wolf", "Winter Wolf", "frost" },
  { "kobold_miner", "ember_miner", "Ember Miner", "fire" },
  { "water_elemental", "rime_elemental", "Rime Elemental", "frost" },
}
-- Skill names of the forms (#52): a form's active and leader skill are copies of its base's with better numbers,
-- so each gets a name of its own instead of the creature's. A form whose active is authored in
-- Content/EvolutionSkills.lua lists only its leader skill here. Keyed by form key; the keys never change.
local skillNames = {
  murloc_forager_ascended = { active = "Reef Pickings", leader = "Reef Gatherer" },
  murloc_oracle_ascended = { active = "Deep Chill", leader = "Sight of the Deep" },
  murloc_coastrunner_ascended = { active = "Undertow", leader = "Run the Reef" },
  kobold_tunneler_ascended = { active = "Shore Up", leader = "None Shall Pass" },
  kobold_vermin_ascended = { active = "Candle Blaze", leader = "Guard the Candle" },
  kobold_laborer_ascended = { active = "Big Haul", leader = "Heavier Lifting" },
  human_peasant_ascended = { active = "Call to Arms", leader = "Pride of the Shire" },
  gnome_tinker_ascended = { active = "Redline", leader = "Clockwork Precision" },
  forsaken_gravedigger_ascended = { active = "Open Grave", leader = "Six Feet Deep" },
  kobold_miner_ascended = { leader = "Deep Lode" },
  timber_wolf_ascended = { leader = "Elder of the Pack" },
  young_forest_bear_ascended = { active = "Iron Hide", leader = "Heart of the Forest" },
  riverpaw_mystic_ascended = { active = "Elder's Mending", leader = "Totem of the Elders" },
  riverpaw_brute_ascended = { active = "Crushing Rampage", leader = "Riverpaw Fury" },
  hogger_ascended = { leader = "Dread of Elwynn" },
  harvest_golem_ascended = { active = "Reap and Sow", leader = "Bountiful Harvest" },
  defias_bandit_ascended = { active = "Blackjack", leader = "Brotherhood Muscle" },
  defias_pillager_ascended = { active = "Firebomb", leader = "Burn It All" },
  fire_elemental_ascended = { active = "Blazing Heart", leader = "Elemental Wrath" },
  water_elemental_ascended = { leader = "Flood Tide" },
  earth_elemental_ascended = { active = "Granite Skin", leader = "Deep Bedrock" },
  black_whelp_ascended = { active = "Drake's Breath", leader = "Dragon's Feast" },
  rhahkzor_ascended = { leader = "Me Smash Big" },
  edwin_vancleef_ascended = { leader = "The Brotherhood Reigns" },
  shadowfang_moonwalker_ascended = { active = "Midnight Prowl", leader = "Midnight Hunt" },
  shadowfang_darksoul_ascended = { active = "Moonlit Mending", leader = "Moonfang Pact" },
  tormented_spirit_ascended = { active = "Wraith's Wail", leader = "Cold of the Crypt" },
  gelihast_ascended = { leader = "Warlord of the Deep" },
  ghamoo_ra_ascended = { active = "Shell Fortress", leader = "Shell of Ages" },
  twilight_acolyte_ascended = { active = "Eclipse Rite", leader = "Deeper Devotion" },
  mekgineer_thermaplugg_ascended = { leader = "Tyrant of Gnomeregan" },
  electrocutioner_6000_ascended = { active = "Gigavolt", leader = "Overvoltage" },
  leper_gnome_ascended = { active = "Decontaminate", leader = "Last Ones Standing" },
  winter_wolf = { leader = "Winter's Watch" },
  ember_miner = { leader = "Ember Vein" },
  rime_elemental = { leader = "Frozen Tide" },
}
-- Flavor of the forms whose base's line would contradict them (a grown bear called half grown). Every other form keeps
-- its base's flavor; the branch pairs get theirs from Content/EvolutionSkills.lua.
local formFlavor = {
  young_forest_bear_ascended = "Fully grown now, and still eating your lunch.",
  black_whelp_ascended = "Outgrew the crate marked 'NOT WHELPS'. Then outgrew the ship.",
  -- Wave 9: the Kobold forms' new colours (FORM_SUB below).
  kobold_tunneler_ascended = "Keeps the tunnel with frost in his veins and a candle on his helmet. "
    .. "The eyebrows never grew back.",
  kobold_vermin_ascended = "Stands guard where the tunnels freeze. Not so small now, and still certain the candle is his.",
}
-- Fold the family HP bonus into a compatible stat effect. Split a multi-family scope so
-- other families keep their old multipliers; attribute/global scopes remain separate.
local function boostFamilyHp(effects, family, mult)
  for _, e in ipairs(effects) do
    if e.kind == "stat" and not e.attr then
      local matches = e.family == family
      for _, f in ipairs(e.families or {}) do if f == family then matches = true end end
      if matches then
        if e.families then
          local rest = ns.Util.deepCopy(e)
          rest.families = {}
          for _, f in ipairs(e.families) do if f ~= family then rest.families[#rest.families + 1] = f end end
          if #rest.families > 0 then effects[#effects + 1] = rest end
          e.families, e.family = nil, family
        end
        e.hp = ((e.hp or 1) * mult)
        return
      end
    end
  end
  table.insert(effects, 1, { kind = "stat", family = family, hp = mult })
end
-- Shape, resist and killer awakenings (#6, #7) that a form gains on top of its base's list: after its own Enhanced Orbs
-- when there is room (at most 5), else in that orb's place (a form still has one more than its base).
-- Only generated forms carry them, so the default balance sim (starter squads, helpers, rosters) is untouched.
local FORM_AWAKENING = {
  murloc_coastrunner_ascended = "two_pronged", kobold_miner_ascended = "two_pronged",
  timber_wolf_ascended = "two_pronged", defias_bandit_ascended = "two_pronged",
  riverpaw_mystic_ascended = "l_heal", murloc_oracle_ascended = "l_heal",
  water_elemental_ascended = "row_frost", ember_miner = "row_fire", electrocutioner_6000_ascended = "row_nature",
  twilight_acolyte_ascended = "row_shadow", human_peasant_ascended = "row_holy",
  fire_elemental_ascended = "void_piercer", black_whelp_ascended = "void_piercer",
  shadowfang_darksoul_ascended = "recover_bind",
  gnome_tinker_ascended = "killer_mechanical", forsaken_gravedigger_ascended = "killer_undead",
  gelihast_ascended = "killer_naga",
  leper_gnome_ascended = "resist_poison", earth_elemental_ascended = "resist_blight",
  young_forest_bear_ascended = "resist_bind", tormented_spirit_ascended = "resist_haste",
}
ns.FormAwakenings = FORM_AWAKENING
-- Wave 9 (the Kobold squad's late game, DESIGN.md "Wave 9 integration"): a form may gain a second colour its base lacks.
-- The Candle Crew's leader, Candle Is Mine!, raises only Fire Kobolds, and Fire is weak against the Nature enemies of the
-- Scarlet Library and Uldaman. The Tunnel Warden (Frost) takes Fire, so the leader reaches the squad's one Frost hitter, and
-- the Candle Guard (Fire) takes Frost. Only these forms change: the base creatures, every leader and the starter squads'
-- own sim rows (leaders evolved, the rest at base) are untouched.
local FORM_SUB = { kobold_tunneler_ascended = "fire", kobold_vermin_ascended = "frost" }
ns.FormSubs = FORM_SUB
local function register(row, branch)
  local base, key, name = row[1], row[2], row[3]
  local c = ns.Creatures[base]
  local form = ns.Util.deepCopy(c)
  form.key, form.name, form.short = key, name, name
  form.rarity = math.min(4, c.rarity + 1)
  form.maxLevel = ns.RarityCap[form.rarity]
  form.evolvedFrom, form.evolvesTo = base, nil
  form.evolveItem, form.evolveGold, form.evolutionChoices = nil, nil, nil
  form.flavor = formFlavor[key] or form.flavor
  -- Awakenings (#5): the base's list plus the form's own orb (a branch form's new colour), so a form has one more (at most 5).
  form.awakenings = ns.Util.copy(c.awakenings or {})
  if #form.awakenings < 5 then form.awakenings[#form.awakenings + 1] = "enhanced_" .. (branch and row[4] or c.attr) end
  local extra = FORM_AWAKENING[key]
  if extra then
    if #form.awakenings < 5 then form.awakenings[#form.awakenings + 1] = extra
    else form.awakenings[#form.awakenings] = extra end
  end
  local art = ns.EvolutionArt[key]
  form.asset, form.icon = key, art.icon
  form.sub = branch and row[4] or FORM_SUB[key] or form.sub
  for _, stat in ipairs({ "hp", "atk", "rcv" }) do
    -- At the retained level, every new form is already stronger, even with its longer growth curve.
    local mult = branch and (stat == "rcv" and 1.9 or 1.45) or 1.6
    form[stat] = { math.floor(c[stat][1] * mult), math.floor(c[stat][2] * mult) }
  end
  form.active = key .. "_call"
  local active = ns.Util.deepCopy(ns.Actives[c.active])
  active.key = form.active
  local named = skillNames[key] or {}
  active.name, active.cd = named.active or name, math.max(2, active.cd - 1)
  ns.Actives[form.active] = active
  form.leader = key .. "_lead"
  local leader = ns.Util.deepCopy(ns.Leaders[c.leader])
  leader.key = form.leader
  leader.name = named.leader or name
  boostFamilyHp(leader.effects, c.family, branch and 1.15 or 1.1)
  ns.Leaders[form.leader] = leader
  ns.Creatures[key] = form
  if branch then
    c.evolutionChoices = { c.evolvesTo, key }
  else
    c.evolvesTo, c.evolveItem, c.evolveGold = key, c.attr .. "_essence", 400 + c.rarity * 200
  end
end
for _, row in ipairs(forms) do register(row) end
for _, row in ipairs(branches) do register(row, true) end
-- #95 (the lead's call to trim it, DESIGN.md "Endgame balance (#95)"): the Tunnel Warden's Shore Up shields 40% of each
-- hit for 2 turns, not Dig In's 50%. The shield kept the Kobold squad alive through the endgame, but it carries the Scarlet
-- wings even more: 40% is the most the trim can take before their Heroics leave the 50 to 70 band. Every 6 turns instead
-- of 7, it holds about 7% less a turn than Dig In (0.133 of each hit against 0.143), a little under its base.
ns.Actives.kobold_tunneler_ascended_call.effects[1].reduce = 0.4

-- Wave 10 (the Kobold squad's endgame, DESIGN.md "Wave 10 integration"): the Candle Guard is the one 2-star in a starter
-- squad, so even limit-broken it stops at level 40 while the endgame asks for 42 to 50, and the rest of the team has to
-- out-level the endgame to carry it. At that cap it takes a late step to 3 stars, the Candle Captain, who limit-breaks to
-- 50. `evolveAtCap` holds the step until the Guard's limit-broken cap (Progression.evolveLevel), so nothing earlier moves:
-- the sim's rows evolve one step, and the economy model's Guard reaches 40 only after Uldaman.
do
  local guard = ns.Creatures.kobold_vermin_ascended
  local captain = ns.Util.deepCopy(guard)
  captain.key, captain.name, captain.short = "kobold_vermin_captain", "Candle Captain", "Candle Captain"
  captain.rarity = 3
  captain.maxLevel = ns.RarityCap[captain.rarity]
  captain.evolvedFrom, captain.evolvesTo, captain.evolveItem, captain.evolveGold, captain.evolveAtCap =
    "kobold_vermin_ascended", nil, nil, nil, nil
  -- Just above the Guard at the retained level (x1.03: 822 HP and 438 ATK at 40 against the Guard's 810 and 432, and 5% more
  -- by 48), since 3-star growth from level 25 leaves the same range a little weaker at 40. The step is for the cap: at x1.1
  -- the Kobold endgame rows rose 5 to 15 points with the same helper.
  for _, stat in ipairs({ "hp", "atk", "rcv" }) do
    captain[stat] = { math.floor(guard[stat][1] * 1.03), math.floor(guard[stat][2] * 1.03) }
  end
  captain.awakenings = ns.Util.copy(guard.awakenings or {})
  captain.awakenings[#captain.awakenings + 1] = "enhanced_fire" -- a form adds its own colour's orb (#5)
  -- Its own skills, as every form has: the Guard's strike at the Guard's cooldown (the step is for the cap, not for power:
  -- a quicker strike lifted every Kobold endgame row 7 to 17 points), and the leader with the family HP fold.
  local active = ns.Util.deepCopy(ns.Actives[guard.active])
  active.key, active.name = "kobold_vermin_captain_call", "Lantern Flare"
  ns.Actives[active.key] = active
  local leader = ns.Util.deepCopy(ns.Leaders[guard.leader])
  leader.key, leader.name = "kobold_vermin_captain_lead", "Lantern Watch"
  boostFamilyHp(leader.effects, guard.family, 1.1)
  ns.Leaders[leader.key] = leader
  captain.active, captain.leader = active.key, leader.key
  local art = ns.EvolutionArt.kobold_vermin_captain or ns.EvolutionArt.kobold_vermin_ascended
  captain.asset, captain.icon = "kobold_vermin_captain", art.icon
  captain.flavor = "Held the candle through every tunnel. Now he carries a lantern, and the others follow it."
  ns.Creatures.kobold_vermin_captain = captain
  guard.evolvesTo, guard.evolveItem, guard.evolveGold, guard.evolveAtCap = "kobold_vermin_captain", "fire_essence", 2000, true
end

-- #95 (the Peon squad's endgame, DESIGN.md "Endgame balance (#95)"): the Peon squad wore down in Maraudon, where the
-- corrupted waters keep putting Poison orbs on its board. After one limit break, at 45, the Shire Steward takes a late step
-- to a 4-star, the Shire Marshal, whose skill is the Steward's Call to Arms plus one effect: Poison orbs turn to Holy. The
-- endgame's only Poison orbs are Maraudon's. Nothing earlier moves: `evolveAtCap = 5` holds the step until 45 (at 40, its
-- first cap, an economy model seed took it before Uldaman fell), the sim's rows evolve one step and its endgame rows at
-- 45 and up take this step as they take the Candle Guard's.
do
  local steward = ns.Creatures.human_peasant_ascended
  local marshal = ns.Util.deepCopy(steward)
  marshal.key, marshal.name, marshal.short = "human_peasant_marshal", "Shire Marshal", "Shire Marshal"
  marshal.rarity = 4
  marshal.maxLevel = ns.RarityCap[marshal.rarity]
  marshal.evolvedFrom, marshal.evolvesTo, marshal.evolveItem, marshal.evolveGold, marshal.evolveAtCap =
    "human_peasant_ascended", nil, nil, nil, nil
  -- The range is x1.19: a tenth above the Steward at the retained level (45, limit-broken) and a sixth at 50, since a 4-star
  -- grows at the full rate to 50 where the Steward's limit levels grow at a quarter. That growth is what carries the Peon
  -- squad's Blackrock Depths Heroic (36 to 47 against x1.11, which only matched the Steward at 45).
  for _, stat in ipairs({ "hp", "atk", "rcv" }) do
    marshal[stat] = { math.floor(steward[stat][1] * 1.19), math.floor(steward[stat][2] * 1.19) }
  end
  marshal.awakenings = ns.Util.copy(steward.awakenings or {}) -- already five, the most a form has
  -- The Steward's Call to Arms at its cooldown, plus the water's answer. The leader is the Steward's with the family HP fold.
  local active = ns.Util.deepCopy(ns.Actives[steward.active])
  active.key, active.name = "human_peasant_marshal_call", "Muster the Shire"
  active.effects[#active.effects + 1] = { kind = "convert", from = "poison", to = "holy" }
  ns.Actives[active.key] = active
  local leader = ns.Util.deepCopy(ns.Leaders[steward.leader])
  leader.key, leader.name = "human_peasant_marshal_lead", "Marshal's Watch"
  boostFamilyHp(leader.effects, steward.family, 1.1)
  ns.Leaders[leader.key] = leader
  marshal.active, marshal.leader = active.key, leader.key
  local art = ns.EvolutionArt.human_peasant_marshal or ns.EvolutionArt.human_peasant_ascended
  marshal.asset, marshal.icon = "human_peasant_marshal", art.icon
  marshal.flavor = "Started with a pitchfork and a list of chores. Now the whole shire comes when he rings the bell."
  ns.Creatures.human_peasant_marshal = marshal
  steward.evolvesTo, steward.evolveItem, steward.evolveGold, steward.evolveAtCap =
    "human_peasant_marshal", "holy_essence", 2000, 5
end

-- Review 2 (the Kobold squad's endgame, DESIGN.md "Review 2: the Tunnel Breaker"): the Kobold squad won the Sunken Temple
-- and Blackrock Depths nearly every time, on Shore Up's shield and Big Haul's Heal orbs. After both limit breaks, at 48,
-- the Tunnel Warden takes a late step to a 4-star, the Tunnel Breaker, who trades the shield for a Frost strike and Fire
-- orbs. 48 is past Maraudon (44 to 46), whose Heroic falls out of its band without the shield, and past every row before it,
-- so only the Temple's main stage and Heroic and the Depths move. The economy model's Warden reaches 48 after Maraudon.
do
  local warden = ns.Creatures.kobold_tunneler_ascended
  local breaker = ns.Util.deepCopy(warden)
  breaker.key, breaker.name, breaker.short = "kobold_tunneler_breaker", "Tunnel Breaker", "Tunnel Breaker"
  breaker.rarity = 4
  breaker.maxLevel = ns.RarityCap[breaker.rarity]
  breaker.evolvedFrom, breaker.evolvesTo, breaker.evolveItem, breaker.evolveGold, breaker.evolveAtCap =
    "kobold_tunneler_ascended", nil, nil, nil, nil
  -- x1.06: just above the Warden at the retained level (48, both limit breaks: 1,510 HP and 354 ATK against 1,484 and 348)
  -- and 4% above at 50. The step is for the skill, not for power, as the Candle Captain's is.
  for _, stat in ipairs({ "hp", "atk", "rcv" }) do
    breaker[stat] = { math.floor(warden[stat][1] * 1.06), math.floor(warden[stat][2] * 1.06) }
  end
  breaker.awakenings = ns.Util.copy(warden.awakenings or {})
  breaker.awakenings[#breaker.awakenings + 1] = "enhanced_frost" -- a form adds its own colour's orb (#5)
  local active = { key = "kobold_tunneler_breaker_call", name = "Rockfall", cd = ns.Actives[warden.active].cd,
    icon = "Interface\\Icons\\Spell_Nature_Earthquake",
    effects = { { kind = "strike", atkMult = 4, attr = "frost" }, { kind = "spawn", type = "fire", n = 3 } } }
  ns.Actives[active.key] = active
  local leader = ns.Util.deepCopy(ns.Leaders[warden.leader])
  leader.key, leader.name = "kobold_tunneler_breaker_lead", "Breaker's Ground"
  boostFamilyHp(leader.effects, warden.family, 1.1)
  ns.Leaders[leader.key] = leader
  breaker.active, breaker.leader = active.key, leader.key
  -- #104: its own verified art (tools/extract/build_evolution_art.py): the client's later kobold model with the pale skin,
  -- display 129961, and the hammer portrait.
  local art = ns.EvolutionArt.kobold_tunneler_breaker or ns.EvolutionArt.kobold_tunneler_ascended
  breaker.asset, breaker.icon = "kobold_tunneler_breaker", art.icon
  breaker.flavor = "Held the tunnel for years. These days he brings the roof down on whoever comes through."
  ns.Creatures.kobold_tunneler_breaker = breaker
  warden.evolvesTo, warden.evolveItem, warden.evolveGold, warden.evolveAtCap =
    "kobold_tunneler_breaker", "frost_essence", 2000, 8
end

ns.MaterialOrder = { "fire_essence", "frost_essence", "nature_essence", "holy_essence", "shadow_essence" }
local names = { fire = "Cinder Shard", frost = "Rime Pearl", nature = "Wildheart Seed", holy = "Dawn Crystal", shadow = "Grave Dust" }
local icons = { fire = "fire", frost = "frost", nature = "nature", holy = "holy", shadow = "shadow" }
for attr, name in pairs(names) do
  local key = attr .. "_essence"
  ns.Items[key] = { key = key, name = name, kind = "material", icon = ns.AssetIds.icons[icons[attr]],
    flavor = "A material from dungeon return trips. It evolves creatures of its colour and pays for their upgrades." }
end
