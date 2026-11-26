local ADDON, ns = ...
-- Ranking Tournaments (#93): the weekly scored dungeon's building blocks. Core/Tournament.lua has the rules: it draws one
-- week's dungeon from these lists with a seed made from the week number, so every player sees the same dungeon that week.
--
--   ns.TournamentPools    trash themes: { key, name, pool = { enemy keys } }. A week takes two of them.
--   ns.TournamentElites   the floor 3 elite, one a week.
--   ns.TournamentBosses   the last floor's boss, one a week.
--   ns.TournamentRules    the team rules, one a week: "open" (no rule) or a Progression.RESTRICTIONS id. "open" is listed
--                         twice, so a free week comes one week in three. One family is left out (wave 10, the lead's
--                         call): its weeks won S grades 5% of the time against 13% in open weeks (DESIGN.md).
--   ns.TournamentShape    each floor's enemy strength. Every enemy is reshaped to these numbers when it spawns (Core/Tournament
--                         .shape): a pool enemy keeps its share of its pool's average HP and ATK, an elite or boss gets the floor's
--                         own numbers. So an Elwynn wolf and a Shadowfang worg hit about as hard in this dungeon, and a week's
--                         score means the same as any other week's. The numbers are the Proving Grounds' floors (pool average x
--                         the floor's scale), and its last floor's elite for the boss, a little stronger.
--   ns.TournamentGrades   the grades, highest first, with each one's weekly prize.
--
-- Everything here was met before the tournament opens (it opens with Shadowfang Keep, like the Proving Grounds): the
-- enemies come from Elwynn Forest to Shadowfang Keep and the daily dungeons. A tournament enemy never recruits (Run.scaledEnemy).

local I = "Interface\\Icons\\"

ns.TournamentPools = {
  { key = "elwynn", name = "Elwynn wildlife", pool = { "kobold_vermin", "timber_wolf", "young_forest_bear" } },
  { key = "riverpaw", name = "Riverpaw gnolls", pool = { "riverpaw_brute", "riverpaw_mystic", "harvest_golem" } },
  { key = "defias", name = "Defias raiders", pool = { "defias_trapper", "defias_evoker", "coastal_elemental" } },
  { key = "troggs", name = "Ragefire troggs", pool = { "ragefire_trogg", "ragefire_shaman", "earthborer" } },
  { key = "blade", name = "Searing Blade", pool = { "searing_blade_cultist", "searing_blade_enforcer", "molten_elemental" } },
  { key = "mine", name = "Deadmines crew", pool = { "defias_pillager", "goblin_engineer", "mine_skeleton" } },
  { key = "worgen", name = "Shadowfang worgen", pool = { "shadowfang_moonwalker", "bleak_worg", "tormented_spirit" } },
  { key = "haunts", name = "Shadowfang haunts", pool = { "haunted_servitor", "shadowfang_darksoul", "tormented_spirit" } },
  { key = "fire", name = "Fire elementals", pool = { "living_ember", "blazing_imp", "searing_whelp" } },
  { key = "frost", name = "Frost elementals", pool = { "tidal_surger", "icefin_raider", "brinecaller_siren" } },
  { key = "nature", name = "Nature elementals", pool = { "rumbling_earth", "emerald_whelp", "gale_spirit" } },
  { key = "shadow", name = "Void invaders", pool = { "void_invader", "fel_stalker", "shadow_temptress" } },
  { key = "faire", name = "Darkmoon carnies", pool = { "darkmoon_carnie", "whack_a_gnoll", "tonk_pilot" } },
}

ns.TournamentElites = { "defias_watchman", "searing_blade_warlock", "commander_springvale", "rethilgore" }

ns.TournamentBosses = { "hogger", "foe_reaper_4000", "bazzalan", "taragaman_the_hungerer", "rhahkzor", "gilnid",
  "edwin_vancleef", "baron_silverlaine", "wolf_master_nandos", "flamewaker_herald", "frostwave_lord", "earthshaker",
  "skyfury_tempest", "void_reaver", "sayge" }

-- name: the short label on the card and the board. text: the full rule, as the Restricted medals word it.
ns.TournamentRules = {
  { id = "open", name = "Any team", text = "Any team may enter." },
  { id = "open", name = "Any team", text = "Any team may enter." },
  { id = "noFire", name = "No Fire", text = "No Fire creatures (main or sub attribute, helper included)." },
  { id = "noFrost", name = "No Frost", text = "No Frost creatures (main or sub attribute, helper included)." },
  { id = "noShadow", name = "No Shadow", text = "No Shadow creatures (main or sub attribute, helper included)." },
  { id = "noHealers", name = "No healers", text = "No healers: no creature whose active heals (helper included)." },
}

-- Per floor: hp and atk for a pool enemy of average strength; eliteHp/eliteAtk (floor 3) and bossHp/bossAtk (floor 5).
ns.TournamentShape = {
  { hp = 3610, atk = 460, count = { 2, 2 } },
  { hp = 3980, atk = 480, count = { 2, 2 } },
  { hp = 3860, atk = 490, count = { 1, 2 }, eliteHp = 6810, eliteAtk = 520 },
  { hp = 4420, atk = 525, count = { 2, 3 } },
  { hp = 4100, atk = 520, bossHp = 9000, bossAtk = 560 },
}

-- Grades, highest first: min = the score it needs. Each grade's prize is paid once a week, the first win that reaches it
-- (a later win at a higher grade pays that grade's prize too). commendations: Commendations (Core/Commendations.lua);
-- candles: Candles from the "tournament" weekly family (Economy.CAPS.tournament); title: the champion's title for the week.
ns.TournamentGrades = {
  { id = "S", min = 2015, commendations = 16, candles = 1, title = true },
  { id = "A", min = 1820, commendations = 12, candles = 1 },
  { id = "B", min = 1650, commendations = 8 },
  { id = "C", min = 0, commendations = 4 },
}

-- Placing first on the board at the week's end: paid when the week is settled, if the board had at least `minEntries`
-- scores (the player's own included). Gold and Commendations, never Candles: the other scores came over the wire.
ns.TournamentTop = { minEntries = 5, gold = 300, commendations = 10 }

-- The tournament's dungeon. Not in ns.DungeonOrder: never a chain step, never on the dungeon list, no medals, Heroic,
-- trophy or unlock. Its floors are rebuilt for each week (Core/Tournament.install); these are week 0's shape, so the entry
-- is a valid five-floor dungeon before anything installs a week. No first-clear bonus: the tournament pays by grade.
ns.Dungeons.tournament = {
  key = "tournament", kind = "tournament", name = "Ranking Tournament", zone = "Stormwind",
  recommended = 19,
  blurb = "A new scored dungeon every week. Your best score counts, and your guild and friends see it.",
  advice = "Your score comes from fewer turns, bigger combos, more damage dealt and HP left at the end.",
  floors = {
    { pool = { "shadowfang_moonwalker", "bleak_worg", "tormented_spirit" }, count = { 2, 2 } },
    { pool = { "haunted_servitor", "shadowfang_darksoul", "bleak_worg" }, count = { 2, 2 } },
    { elite = "commander_springvale", pool = { "shadowfang_moonwalker", "bleak_worg", "tormented_spirit" }, count = { 1, 2 } },
    { pool = { "haunted_servitor", "shadowfang_darksoul", "bleak_worg" }, count = { 2, 3 } },
    { boss = "wolf_master_nandos", adds = { "bleak_worg" } },
  },
  rewards = { floorXp = 120, bossXp = 220, floorGold = 40, bossGold = 150 },
  art = { background = "elwynn", icon = I .. "Achievement_Dungeon_GloryoftheHero" },
}

-- The dungeon whose clear opens the tournament (the same as the Proving Grounds' openedBy).
ns.TournamentGate = "shadowfang"
