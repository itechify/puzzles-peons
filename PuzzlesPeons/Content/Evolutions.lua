local ADDON, ns = ...
-- Forms use verified art from Content/EvolutionArt.lua.
-- Registration lives here so additions to the base roster remain independent.
ns.RarityCap[4] = 30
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
  { "gelihast", "gelihast_ascended", "Deep Warlord" },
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
local function register(row, branch)
  local base, key, name = row[1], row[2], row[3]
  local c = ns.Creatures[base]
  local form = ns.Util.deepCopy(c)
  form.key, form.name, form.short = key, name, name
  form.rarity = math.min(4, c.rarity + 1)
  form.maxLevel = ns.RarityCap[form.rarity]
  form.evolvedFrom, form.evolvesTo = base, nil
  form.evolveItem, form.evolveGold, form.evolutionChoices = nil, nil, nil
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
  form.sub = branch and row[4] or form.sub
  for _, stat in ipairs({ "hp", "atk", "rcv" }) do
    -- At the retained level, every new form is already stronger, even with its longer growth curve.
    local mult = branch and (stat == "rcv" and 1.9 or 1.45) or 1.6
    form[stat] = { math.floor(c[stat][1] * mult), math.floor(c[stat][2] * mult) }
  end
  form.active = key .. "_call"
  local active = ns.Util.deepCopy(ns.Actives[c.active])
  active.key = form.active
  active.name, active.cd = name, math.max(2, active.cd - 1)
  ns.Actives[form.active] = active
  form.leader = key .. "_lead"
  local leader = ns.Util.deepCopy(ns.Leaders[c.leader])
  leader.key = form.leader
  leader.name = name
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

ns.MaterialOrder = { "fire_essence", "frost_essence", "nature_essence", "holy_essence", "shadow_essence" }
local names = { fire = "Cinder Shard", frost = "Rime Pearl", nature = "Wildheart Seed", holy = "Dawn Crystal", shadow = "Grave Dust" }
local icons = { fire = "fire", frost = "frost", nature = "nature", holy = "holy", shadow = "shadow" }
for attr, name in pairs(names) do
  local key = attr .. "_essence"
  ns.Items[key] = { key = key, name = name, kind = "material", icon = ns.AssetIds.icons[icons[attr]],
    flavor = "Gathered on dungeon return trips. Used to evolve creatures." }
end
