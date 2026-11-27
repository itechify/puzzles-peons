local ADDON, ns = ...
-- Dungeons: a fixed sequence of floors. A floor is either
--   { pool = {enemy keys}, count = {min, max}, scale = x }   enemies picked from the pool by the run RNG
--     optional elite = enemy key: always spawned first, next to the `count` pool picks (Revision 3)
--   { boss = key, adds = {enemy keys}, scale = x }            fixed boss (adds are scaled, the boss is not)
--     optional bossScale = x (#67): scales the boss too (the daily dungeons' tiers share one boss definition)
-- `scale` multiplies HP and ATK of pool enemies and adds.
-- rewards: floorXp/floorGold per cleared floor, bossXp/bossGold for the final boss (victory only),
-- firstClearXp/firstClearGold on the first victory, trophy = item key granted on the first victory only.
-- medals (Revision 2): each pays `gold` once and 1 contract progress, judged when a run is won:
--   cleared    = win the dungeon
--   swift      = win in `turns` moves or fewer (about the 25th percentile of the balance sim's bot
--                turns at the dungeon's recommended level: tools/sim/sim.lua ... medals)
--   restricted = win under `rule` (a Progression.RESTRICTIONS id), described by `text`. The rule is
--                checked against the run's team snapshot: every member counts, the helper included.
-- heroic (Revision 4): the Heroic version of the dungeon, unlocked by the Cleared medal. Same floors and
--   enemies with every enemy's HP x hpMult and ATK x atkMult (applied at spawn), one modifier, run XP and
--   gold x rewardMult, contractGain contract progress per victory (medals still add theirs), bossDrop =
--   the boss recruit chance (Heroic never counts as a first clear), medal = the Heroic medal (gold once).
--   recommended = the Heroic's recommended team level (the low end of its sim band).
--   hazards = { [enemyKey] = { actionKey, ... } } (optional): extra enemy actions put at the front of that enemy's pattern in the
--   Heroic version only (locked orbs, Poison orbs); the normal dungeon never sees them (Run.applyHazards).
--   hpMult/atkMult are tuned per dungeon for a team at the Heroic level band (Elwynn 8-10, Westfall 12-14,
--   Deadmines 16-18, ...): five own creatures and a wandering adventurer helper (#62) win about 50-70% at the
--   recommended level, at most about 85% at the top of the band (docs/research/pad_difficulty.md):
--   bash tools/sim/par.sh 30 160 heroic.
--   modifier = { key, name, text, hint, ...params }: `hint` (optional) names the one-time hint's own flag
--   (profile.tutorial["heroic_" .. hint], UI.Data.heroicHint) when the modifier reuses another's rule (key).
--     blightSkyfall { weight }      skyfall includes Blight at `weight` x a normal orb's weight
--     restless      { cd }          enemy countdowns are `cd` lower (minimum 1), at spawn and on every reset
--     fog           { seconds, combos }  move time `seconds` shorter; boss combo shields need `combos` more
--     bloodmoon     { below }       every enemy enrages (x1.5 ATK) the first time it drops below `below` of its
--                                   max HP (Revision 5, Shadowfang, 0.75; Combat.applyBloodmoon at spawn)
--     tide          { turns }       every flood lasts `turns` longer (Blackfathom; Combat.makeIntent)
--     fallout       { weight, fuse } Blight falls in at `weight`, and every bomb fuse is `fuse` shorter, never
--                                   below 1 (Gnomeregan; Combat.skyfallWeights and Combat.makeIntent)
-- cells = true (#69, the Stockade): every orb still locked when a floor is cleared is unlocked before the next floor
--   spawns (Game.advanceIfCleared, a "cellsOpen" event). The locks themselves come from the enemies (a preemptive lock).
-- hard = true: a dungeon tuned against evolved leaders with a helper (Game.hardTarget, the cards'
--   "Best with an evolved leader" note).
-- openedBy (Revision 9): a second way in. Clearing the named dungeon opens this one too (Game.finishRun, and
--   Profile.repair for a save that already has that clear). It is not a chain step: `unlock` stays the chain's.
-- ranked (Revision 9, #38): a victory is scored (Core/Ranked.lua) and sets a rank. `ranks` lists every rank
--   highest first: { id, min (score needed), gold (paid once, the first run to earn that rank), premium (a hook:
--   recorded in the result, not granted yet) }. The lowest rank has min 0, so every victory has a rank.
-- stages (#64, PAD's Stage Dungeons; Core/Stages.lua): the dungeon as a list of stages played one after another, each
--   opened by clearing the one before it. A lead-up stage is { key, name, recommended, blurb, floors, rewards }: a short
--   run of 2 to 4 floors (the same floor shapes as above) with its own rewards (floorXp, floorGold, bossXp, bossGold,
--   firstClearXp, firstClearGold; no trophy). Its first clear also pays Stages.FIRST_CLEAR_CANDLES. The last entry is
--   { main = true }: the dungeon itself, with the floors, rewards, recommended level, medals, Heroic and trophy above,
--   untouched (its balance rows in tools/sim are the tuned ones). Stage keys are unique and never a dungeon key.
--   recommended levels climb from the dungeon before up to this dungeon's own, and each lead-up stage is easier than
--   the main stage (docs/research/pad_difficulty.md; the sim's stage rows: bash tools/sim/par.sh 30 160 stage).
-- #70, zones (the contract and its rules are in Core/Zones.lua; the entries are in Content/Zones.lua and later zone files):
--   kind = "zone"          a zone, beside the chain: never in ns.DungeonOrder, never an `unlock`, `openedBy`, medals,
--                          Heroic, `hard` or trophy; Home groups it under "Zones"
--   continent = "eastern" | "kalimdor"
--   opensAfter = key       the chain dungeon whose main-stage clear opens the zone (the last one below the zone's band)
--   stages                 as above, 3 or 4 of them; the last is { main = true, name = <its sub-zone> }, and every stage's
--                          first clear pays a Candle, the last one a second for the zone

local I = "Interface\\Icons\\"

-- #69: Ragefire Chasm (after Westfall) and the Stockade (after Blackfathom Deeps) are inserted into the chain. Save v11
-- opens each for a profile that is already past it.
-- #76: Wailing Caverns (Content/WailingCaverns.lua) after Shadowfang Keep, before Blackfathom Deeps. Save v12 opens it for a
-- profile that is already past it.
-- #77: Razorfen Kraul (Content/Kalimdor.lua) follows the Stockade. Profile.repair opens it for players already past it.
-- #85: the Scarlet Monastery's four wings (Content/ScarletMonastery.lua) follow Gnomeregan, in Classic's order. Profile.repair
-- opens the Graveyard for a save that already cleared Gnomeregan.
-- #86: Razorfen Downs and Uldaman (Content/DownsUldaman.lua) follow the Scarlet Cathedral. Profile.repair opens each for a
-- save whose predecessor in the chain has a clear.
ns.DungeonOrder = { "elwynn", "westfall", "ragefire", "deadmines", "shadowfang", "wailing_caverns", "blackfathom", "stockade",
  "razorfen_kraul", "gnomeregan",
  "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral", -- #85
  "razorfen_downs", "uldaman", -- #86: after the Scarlet Cathedral (wave 9 integration)
  "zul_farrak", "maraudon", -- #91: the endgame after Uldaman (Content/ZulFarrakMaraudon.lua)
  "sunken_temple", "blackrock_depths", -- #92: after Maraudon (wave 10 merge; Content/TempleDepths.lua)
  "proving_grounds" }

-- Medal ids in display order, and their names.
ns.MedalOrder = { "cleared", "swift", "restricted" }
-- The Heroic medal (Revision 4) is listed after these three by Game.dungeonMedals; it is not in MedalOrder.
ns.MedalNames = { cleared = "Cleared", swift = "Swift", restricted = "Restricted", heroic = "Heroic" }

ns.Dungeons = {
  elwynn = {
    name = "Elwynn Forest", zone = "Elwynn Forest", order = 1, recommended = 1,
    blurb = "Kobolds, wolves and a very famous gnoll.",
    floors = {
      { pool = { "kobold_vermin", "timber_wolf" }, count = { 1, 2 }, scale = 1.3 },
      { pool = { "kobold_vermin", "kobold_worker", "timber_wolf", "murloc_streamrunner" }, count = { 2, 2 }, scale = 1.6 },
      { pool = { "timber_wolf", "stonetusk_boar", "young_forest_bear", "kobold_worker" }, count = { 2, 3 }, scale = 1.8 },
      { boss = "hogger", adds = { "riverpaw_runt" }, scale = 1.6 },
    },
    stages = {
      { key = "northshire", name = "Northshire Valley", recommended = 1,
        blurb = "Kobolds in the vineyard and wolves at the abbey gate.",
        floors = {
          { pool = { "kobold_vermin", "timber_wolf" }, count = { 1, 2 }, scale = 1.0 },
          { pool = { "kobold_vermin", "kobold_worker", "timber_wolf" }, count = { 2, 2 }, scale = 1.1 },
          { elite = "defias_thug", pool = { "kobold_vermin", "timber_wolf" }, count = { 1, 1 }, scale = 1.2 },
        },
        rewards = { floorXp = 5, bossXp = 10, firstClearXp = 10, floorGold = 5, bossGold = 10, firstClearGold = 30 } },
      { key = "fargodeep", name = "Fargodeep Mine", recommended = 1,
        blurb = "A kobold mine full of candles and short tempers.",
        floors = {
          { pool = { "kobold_vermin", "kobold_worker" }, count = { 2, 2 }, scale = 1.1 },
          { pool = { "kobold_worker", "kobold_tunneler", "kobold_vermin" }, count = { 2, 3 }, scale = 1.2 },
          { boss = "goldtooth", adds = { "kobold_vermin" }, scale = 1.2 },
        },
        rewards = { floorXp = 5, bossXp = 10, firstClearXp = 15, floorGold = 6, bossGold = 12, firstClearGold = 40 } },
      { key = "crystal_lake", name = "Crystal Lake", recommended = 1,
        blurb = "Murlocs on the shore, and something big in the reeds.",
        floors = {
          { pool = { "murloc_streamrunner", "timber_wolf" }, count = { 2, 2 }, scale = 1.2 },
          { pool = { "murloc_streamrunner", "young_forest_bear", "stonetusk_boar" }, count = { 2, 2 }, scale = 1.3 },
          { elite = "murloc_lurker", pool = { "murloc_streamrunner", "young_forest_bear" }, count = { 1, 1 }, scale = 1.3 },
        },
        rewards = { floorXp = 10, bossXp = 10, firstClearXp = 20, floorGold = 7, bossGold = 14, firstClearGold = 50 } },
      { main = true },
    },
    unlock = "westfall",
    rewards = { floorXp = 40, bossXp = 60, firstClearXp = 120, floorGold = 15, bossGold = 40, firstClearGold = 150,
                trophy = "hogger_paw" },
    medals = {
      cleared = { gold = 50 },
      swift = { turns = 7, gold = 75 },
      restricted = { rule = "noFire", text = "No Fire creatures (main or sub attribute, helper included)", gold = 75 },
    },
    art = { background = "elwynn", icon = I .. "INV_Misc_Head_Gnoll_01" },
    heroic = {
      modifier = { key = "blightSkyfall", name = "Kobold Candlesmoke", weight = 0.6,
        text = "Blight orbs fall in with the rest. Match them away before they clog the board." },
      recommended = 8,
      hpMult = 6.2, atkMult = 4.6, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      -- The Stonetusk Boar opens with a charge: the next move has to start from one marked orb.
      hazards = { stonetusk_boar = { "charge_mark" } },
      medal = { gold = 150 },
    },
    tutorial = {
      -- An obvious first move: drag the Heal orb at row 3, column 1 straight up to the top row.
      -- The column shifts down and lines up Fire, Frost and Holy: three combos at once.
      board = {
        "FDLDII",
        "IFFDIF",
        "HIIFFI",
        "INLFLL",
        "FFLHNI",
      },
      path = { 13, 7, 1 },
      -- Floor 1 of the first run only (hints[step] shows before move `step`). Revision 3: it lasts 2-3
      -- moves. Two sturdy but weak enemies; their HP is sized from a dry run of the scripted move
      -- (Run.calibrateTutorial: the left one keeps leftHp x what that move does to it, the right one
      -- rightHp x what a whole move would do to it), so the scripted move never clears the floor
      -- whatever the squad. firstCd: the right enemy's countdown starts at 2, so its small hit lands
      -- on move 2 and hint 3 (countdown, Heal) has something to heal; the left one waits until move 4.
      -- endure: the right enemy keeps 1 HP through move 2 (Combat.endureCap), so that hit always lands
      -- and hint 3 always shows; most players then finish the floor on move 3.
      enemies = { "kobold_vermin", "timber_wolf" },
      -- Playtest 2: move 1 hits the left enemy, so nothing the squad matches there may RESIST (a Frost
      -- team read RESIST on the Fire kobold). enemiesBy[leader attribute] swaps the pair. The scripted
      -- move matches Fire, Frost and Holy: Frost leaders get the Nature wolf on the left; Fire leaders
      -- and the Peon crew (whose Nature leader is not matched) get the Frost murloc, which Fire beats.
      enemiesBy = {
        frost = { "timber_wolf", "kobold_vermin" },
        fire = { "murloc_streamrunner", "timber_wolf" },
        nature = { "murloc_streamrunner", "kobold_vermin" },
      },
      scale = 1, hpScale = 0.5, atkScale = 1.5,
      leftHp = 1.1, rightHp = 0.3,
      firstCd = { 4, 2 },
      endure = { nil, 2 },
      hints = {
        "Drag the glowing orb along the arrow and let go. Lines of 3 or more orbs of one colour are a combo.",
        "Each creature attacks when its colour is matched. More combos in one move multiply all damage.",
        "Watch the number beside an enemy: it attacks when the countdown reaches zero. Match Heal orbs to recover.",
      },
    },
  },
  westfall = {
    name = "Westfall", zone = "Westfall", order = 2, recommended = 7,
    blurb = "Golems in the fields, gnolls on the hills and the Brotherhood in the shadows.",
    floors = {
      { pool = { "harvest_golem", "riverpaw_brute", "murloc_coastrunner" }, count = { 2, 2 }, scale = 0.9 },
      { pool = { "riverpaw_brute", "riverpaw_mystic", "dust_devil" }, count = { 2, 2 }, scale = 1.0 },
      { pool = { "defias_trapper", "coastal_elemental", "defias_evoker" }, count = { 2, 3 }, scale = 1.0 },
      { elite = "defias_watchman", pool = { "harvest_golem", "defias_trapper", "riverpaw_mystic", "dust_devil" },
        count = { 1, 1 }, scale = 1.1 },
      { boss = "foe_reaper_4000" },
    },
    stages = {
      { key = "molsen_farm", name = "The Molsen Farm", recommended = 4,
        blurb = "Harvest golems tend the fields. Nobody told them to stop.",
        floors = {
          { pool = { "harvest_golem", "dust_devil" }, count = { 1, 2 }, scale = 0.6 },
          { pool = { "harvest_golem", "riverpaw_brute", "dust_devil" }, count = { 2, 2 }, scale = 0.65 },
          { elite = "harvest_watcher", pool = { "harvest_golem", "riverpaw_brute" }, count = { 1, 1 }, scale = 0.7 },
        },
        rewards = { floorXp = 20, bossXp = 25, firstClearXp = 35, floorGold = 12, bossGold = 25, firstClearGold = 80 } },
      { key = "jangolode", name = "Jangolode Mine", recommended = 5,
        blurb = "The Brotherhood digs here, and does not like visitors.",
        floors = {
          { pool = { "defias_trapper", "riverpaw_brute" }, count = { 2, 2 }, scale = 0.65 },
          { pool = { "defias_evoker", "defias_trapper", "riverpaw_mystic" }, count = { 2, 2 }, scale = 0.7 },
          { elite = "defias_watchman", pool = { "defias_trapper", "riverpaw_mystic" }, count = { 1, 1 }, scale = 0.75 },
        },
        rewards = { floorXp = 20, bossXp = 25, firstClearXp = 40, floorGold = 14, bossGold = 28, firstClearGold = 90 } },
      { key = "longshore", name = "The Longshore", recommended = 6,
        blurb = "Murlocs and brine elementals all along the Westfall coast.",
        floors = {
          { pool = { "murloc_coastrunner", "coastal_elemental" }, count = { 2, 2 }, scale = 0.7 },
          { pool = { "murloc_coastrunner", "coastal_elemental", "dust_devil" }, count = { 2, 2 }, scale = 0.75 },
          { boss = "old_murk_eye", adds = { "murloc_coastrunner" }, scale = 0.75 },
        },
        rewards = { floorXp = 25, bossXp = 30, firstClearXp = 50, floorGold = 16, bossGold = 32, firstClearGold = 100 } },
      { main = true },
    },
    unlock = "ragefire", -- #69 (was the Deadmines; Ragefire Chasm opens the Deadmines now)
    rewards = { floorXp = 70, bossXp = 120, firstClearXp = 250, floorGold = 25, bossGold = 80, firstClearGold = 300,
                trophy = "foe_reaper_core" },
    medals = {
      cleared = { gold = 100 },
      swift = { turns = 7, gold = 150 },
      restricted = { rule = "oneFamily", text = "One family only (helper included)", gold = 150 },
    },
    art = { background = "westfall", icon = I .. "INV_Misc_Gear_01" },
    heroic = {
      modifier = { key = "scorched", name = "Scorched Fields", heal = 0.5,
        text = "Heal orbs fall half as often. Don't waste any." },
      recommended = 12,
      hpMult = 5.5, atkMult = 2.2, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      -- The Watchman opens with a flask: three Poison orbs; the Dust Devil opens by kicking up a cloud over a 3x2 patch.
      hazards = { defias_watchman = { "poison_flask" }, dust_devil = { "dust_cloud" } },
      medal = { gold = 300 },
    },
  },
  ---------------------------------------------------------------- #69: Ragefire Chasm (its enemies, recruit and trophy are in
  -- Content/RagefireStockade.lua). Troggs at the way in, the Searing Blade cult in the lava caves and Taragaman the
  -- Hungerer at the bottom. Between Westfall (7) and the Deadmines (12): Classic's mobs are 13 to 16
  -- (docs/research/pad_progression.md 4.4). Bazzalan is the floor-3 boss; the Searing Blade Warlock (floor 4) brings
  -- his voidwalker. The lead-up stages end on Oggleflint and Jergosh the Invoker.
  ragefire = {
    name = "Ragefire Chasm", zone = "Orgrimmar", order = 3, recommended = 9,
    blurb = "Troggs, the Searing Blade cult and a hungry demon in the caves under Orgrimmar.",
    advice = "Cultists curse you with poison. Taragaman's Fire Nova is his biggest hit, so heal before its countdown ends.",
    floors = {
      { pool = { "ragefire_trogg", "ragefire_shaman", "earthborer" }, count = { 2, 2 }, scale = 0.9 },
      { pool = { "searing_blade_cultist", "searing_blade_enforcer", "molten_elemental" }, count = { 2, 2 }, scale = 0.9 },
      { boss = "bazzalan", adds = { "ragefire_trogg" }, scale = 0.85 },
      { elite = "searing_blade_warlock", pool = { "voidwalker_minion" }, count = { 1, 1 }, scale = 0.9 },
      { boss = "taragaman_the_hungerer" },
    },
    stages = {
      { key = "trogg_tunnels", name = "The Trogg Tunnels", recommended = 8,
        blurb = "Troggs and burrowing worms where the tunnels open.",
        floors = {
          { pool = { "ragefire_trogg", "earthborer" }, count = { 1, 2 }, scale = 0.7 },
          { pool = { "ragefire_trogg", "ragefire_shaman", "earthborer" }, count = { 2, 2 }, scale = 0.75 },
          { boss = "oggleflint", adds = { "ragefire_trogg" }, scale = 0.75 },
        },
        rewards = { floorXp = 30, bossXp = 45, firstClearXp = 60, floorGold = 18, bossGold = 45, firstClearGold = 130 } },
      { key = "searing_den", name = "The Searing Blade's Den", recommended = 8,
        blurb = "Cultists in the lava caves, and Jergosh at their altar.",
        floors = {
          { pool = { "searing_blade_cultist", "searing_blade_enforcer" }, count = { 2, 2 }, scale = 0.75 },
          { pool = { "searing_blade_cultist", "molten_elemental", "searing_blade_enforcer" }, count = { 2, 2 }, scale = 0.8 },
          { boss = "jergosh_the_invoker", adds = { "searing_blade_cultist" }, scale = 0.8 },
        },
        rewards = { floorXp = 32, bossXp = 48, firstClearXp = 65, floorGold = 20, bossGold = 50, firstClearGold = 140 } },
      { main = true },
    },
    unlock = "deadmines",
    -- #83: XP between Westfall's and the Deadmines' (the trim that kept the flat curve from over-levelling is no longer needed).
    rewards = { floorXp = 75, bossXp = 150, firstClearXp = 300, floorGold = 32, bossGold = 115, firstClearGold = 400,
                trophy = "searing_grimoire" },
    medals = {
      cleared = { gold = 125 },
      swift = { turns = 10, gold = 200 }, -- #69: the pooled p25 (sim.lua 30 160 medals)
      restricted = { rule = "noFire", text = "No Fire creatures (main or sub attribute, helper included)", gold = 200 },
    },
    art = { background = "ragefire", icon = I .. "Spell_Fire_Volcano" },
    heroic = {
      -- The spare "restless" modifier (Combat.countdown): every countdown 1 lower, never below 1.
      modifier = { key = "restless", name = "Searing Frenzy", cd = 1,
        text = "Every enemy's countdown is 1 shorter, so each one acts a turn sooner." },
      -- x2.4 / x1.8 puts the evolved leaders at about 60% at L14 (bash tools/sim/par.sh 30 160 "ragefire heroic");
      -- x2.7 / x2.0 took them to 30 to 43.
      recommended = 14,
      hpMult = 2.4, atkMult = 1.8, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      -- The Earthborer opens by spitting acid: three Poison orbs.
      hazards = { earthborer = { "earthborer_acid" } },
      medal = { gold = 400 },
    },
  },
  deadmines = {
    name = "The Deadmines", zone = "Westfall", order = 4, recommended = 12,
    blurb = "Down the mine, past the foundry, onto the Brotherhood's secret ship.",
    floors = {
      { pool = { "defias_pillager", "goblin_engineer", "mine_skeleton" }, count = { 1, 2 }, scale = 0.85 },
      { pool = { "defias_overseer", "mine_skeleton", "black_whelp" }, count = { 2, 2 }, scale = 0.85 },
      { boss = "rhahkzor", adds = { "mine_skeleton" }, scale = 0.8 },
      { pool = { "goblin_engineer", "defias_pillager", "black_whelp", "defias_overseer" }, count = { 1, 2 }, scale = 0.9 },
      { boss = "gilnid", adds = { "goblin_engineer" }, scale = 0.8 },
      { boss = "edwin_vancleef" },
    },
    stages = {
      { key = "the_mine", name = "The Mine", recommended = 9,
        blurb = "Skeletons in the tunnels, and an ogre at the end of them.",
        floors = {
          { pool = { "defias_pillager", "mine_skeleton" }, count = { 1, 2 }, scale = 0.7 },
          { pool = { "mine_spider", "mine_skeleton", "defias_overseer" }, count = { 2, 2 }, scale = 0.7 },
          { boss = "rhahkzor", adds = { "mine_spider" }, scale = 0.7 },
        },
        rewards = { floorXp = 35, bossXp = 50, firstClearXp = 65, floorGold = 22, bossGold = 55, firstClearGold = 150 } },
      { key = "foundry", name = "The Goblin Foundry", recommended = 10,
        blurb = "Goblin engineers, molten slag and a very loud machine.",
        floors = {
          { pool = { "goblin_engineer", "defias_pillager" }, count = { 2, 2 }, scale = 0.75 },
          { boss = "sneeds_shredder", adds = { "goblin_engineer" }, scale = 0.7 },
          { boss = "gilnid", adds = { "goblin_engineer" }, scale = 0.7 },
        },
        rewards = { floorXp = 35, bossXp = 55, firstClearXp = 70, floorGold = 24, bossGold = 60, firstClearGold = 165 } },
      { key = "ironclad_cove", name = "Ironclad Cove", recommended = 11,
        blurb = "The Brotherhood's ship, its crew and its cook.",
        floors = {
          { pool = { "defias_pillager", "defias_overseer", "black_whelp" }, count = { 2, 2 }, scale = 0.8 },
          { boss = "mr_smite", adds = { "defias_overseer" }, scale = 0.75 },
          { boss = "captain_greenskin", adds = { "cookie" }, scale = 0.8 },
        },
        rewards = { floorXp = 40, bossXp = 60, firstClearXp = 80, floorGold = 26, bossGold = 65, firstClearGold = 180 } },
      { main = true },
    },
    unlock = "shadowfang", -- Revision 5 (Save v6 opens it for a profile that already cleared the Deadmines)
    rewards = { floorXp = 110, bossXp = 200, firstClearXp = 400, floorGold = 40, bossGold = 150, firstClearGold = 500,
                trophy = "vancleef_bandana" },
    medals = {
      cleared = { gold = 150 },
      swift = { turns = 12, gold = 250 },
      restricted = { rule = "noHealers", text = "No healers: no creature whose active heals (helper included)", gold = 250 },
    },
    art = { background = "deadmines", icon = I .. "INV_Misc_Bandana_03" },
    heroic = {
      modifier = { key = "fog", name = "Fog of the Foundry", seconds = 1, combos = 1,
        text = "You get 1 s less to move, and boss shields need 1 more combo." },
      recommended = 16,
      -- atkMult: the awakenings pass's 1.8 plus the hazards pass's 0.15 (the Engineer's tape and VanCleef's smokescreen each
      -- take the place of an attack). Re-measured by the balance pass after both merged.
      hpMult = 2.35, atkMult = 1.95, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      -- The Goblin Engineer opens by taping a column shut; VanCleef opens in a smokescreen that covers five orbs.
      hazards = { goblin_engineer = { "duct_tape" }, edwin_vancleef = { "smokescreen" } },
      medal = { gold = 500 },
    },
  },
  -- Revision 5. Floors 2 and 4 open with an elite, floors 3, 5 and 6 are boss fights. Rethilgore (floor 2)
  -- teaches the curse before Arugal uses it; Silverlaine (3) brings the Veil; Arugal (6) adds Shadow Port.
  shadowfang = {
    name = "Shadowfang Keep", zone = "Silverpine Forest", order = 5, recommended = 18, hard = true,
    blurb = "Arugal's worgen, the Keep's restless dead, and a curse that turns your healing to shadow.",
    floors = {
      { pool = { "shadowfang_moonwalker", "bleak_worg", "tormented_spirit" }, count = { 2, 2 }, scale = 0.75 },
      { elite = "rethilgore", pool = { "shadowfang_moonwalker", "shadowfang_darksoul", "haunted_servitor" },
        count = { 1, 1 }, scale = 0.85 },
      { boss = "baron_silverlaine", adds = { "haunted_servitor" }, scale = 0.8 },
      { elite = "commander_springvale", pool = { "shadowfang_darksoul", "tormented_spirit", "bleak_worg" },
        count = { 1, 1 }, scale = 0.9 },
      { boss = "wolf_master_nandos", adds = { "bleak_worg" }, scale = 0.8 },
      { boss = "archmage_arugal", adds = { "arugal_voidwalker", "arugal_voidwalker" }, scale = 0.8 },
    },
    stages = {
      { key = "courtyard", name = "The Courtyard", recommended = 14,
        blurb = "Worgs at the gate and the ghosts of the old guard.",
        floors = {
          { pool = { "bleak_worg", "wailing_guardsman", "tormented_spirit" }, count = { 2, 2 }, scale = 0.6 },
          { elite = "deathsworn_captain", pool = { "tormented_officer", "haunted_servitor" }, count = { 1, 1 }, scale = 0.6 },
          { boss = "razorclaw_the_butcher", adds = { "bleak_worg" }, scale = 0.6 },
        },
        rewards = { floorXp = 50, bossXp = 80, firstClearXp = 100, floorGold = 32, bossGold = 85, firstClearGold = 220 } },
      { key = "halls", name = "The Halls", recommended = 15,
        blurb = "Restless servants and a worgen who hunts by smell.",
        floors = {
          { pool = { "haunted_servitor", "tormented_officer", "wailing_guardsman" }, count = { 2, 2 }, scale = 0.65 },
          { pool = { "shadowfang_wolfguard", "shadowfang_darksoul" }, count = { 2, 2 }, scale = 0.65 },
          { boss = "odo_the_blindwatcher", adds = { "shadowfang_wolfguard" }, scale = 0.65 },
        },
        rewards = { floorXp = 55, bossXp = 85, firstClearXp = 110, floorGold = 34, bossGold = 90, firstClearGold = 240 } },
      { key = "tower", name = "The Tower", recommended = 16,
        blurb = "Wolves on the stairs and a hungry beast at the top.",
        floors = {
          { pool = { "slavering_worg", "lupine_horror" }, count = { 2, 2 }, scale = 0.75 },
          { pool = { "bleak_worg", "slavering_worg", "shadowfang_moonwalker" }, count = { 2, 2 }, scale = 0.75 },
          { boss = "fenrus_the_devourer", adds = { "slavering_worg" }, scale = 0.75 },
        },
        rewards = { floorXp = 55, bossXp = 90, firstClearXp = 115, floorGold = 36, bossGold = 95, firstClearGold = 260 } },
      { main = true },
    },
    unlock = "wailing_caverns", -- #76 (was Blackfathom Deeps, which Save v8 opened; Wailing Caverns opens it now)
    rewards = { floorXp = 150, bossXp = 280, firstClearXp = 550, floorGold = 55, bossGold = 200, firstClearGold = 700,
                trophy = "arugal_staff" },
    medals = {
      cleared = { gold = 200 },
      swift = { turns = 12, gold = 350 },
      restricted = { rule = "noShadow", text = "No Shadow creatures (main or sub attribute, helper included)", gold = 350 },
    },
    art = { background = "shadowfang", icon = I .. "Achievement_Boss_ArchmageArugal" },
    heroic = {
      -- below 0.75 (not 0.5): at half HP most enemies died before the enrage mattered (sim A/B: no change).
      modifier = { key = "bloodmoon", name = "Blood Moon", below = 0.75,
        text = "Every enemy enrages the first time it drops below three quarters of its HP. Finish what you start." },
      -- Normal Shadowfang is already tuned against evolved leaders at 18, so its Heroic needs far less on
      -- top: x1.25 / x1.15 put evolved leaders with a helper at about 60-70% at levels 20-22 (sim, Revision 5); x1.1 / x1.1
      -- since awakenings (#5), whose normal-mode HP rise this Heroic also carries (DESIGN.md "Pacing targets").
      recommended = 20,
      hpMult = 1.1, atkMult = 1.1, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      -- Springvale opens by chaining four orbs; the Tormented Spirit opens with a chill that dims four. Spectral Wail and the Purification Draught unlock them.
      hazards = { commander_springvale = { "chains_of_justice" }, tormented_spirit = { "numbing_chill" } },
      medal = { gold = 700 },
    },
  },
  -- Rising Water. Floor 2 and 4 are bosses (Ghamoo-ra, Gelihast), floors 3 and 5 open with an elite (Lady
  -- Sarevess, Twilight Lord Kelris), and Aku'mai floods the board on floor 6. The Tide Priestess on floor 3
  -- floods the bottom row first, so the water is met before the boss leans on it.
  blackfathom = {
    name = "Blackfathom Deeps", zone = "Ashenvale", order = 7, -- #76: 6 before Wailing Caverns
    recommended = 22, hard = true,
    blurb = "Naga, the Twilight's Hammer and the murlocs of a drowned temple, and water that rises around your orbs.",
    floors = {
      { pool = { "blackfathom_myrmidon", "murkshallow_snapclaw", "akumai_fisher" }, count = { 2, 2 }, scale = 0.75 },
      { boss = "ghamoo_ra", adds = { "murkshallow_snapclaw" }, scale = 0.8 },
      { elite = "lady_sarevess", pool = { "blackfathom_tide_priestess", "blackfathom_sea_witch", "blackfathom_myrmidon" },
        count = { 1, 1 }, scale = 0.85 },
      { boss = "gelihast", adds = { "akumai_fisher" }, scale = 0.8 },
      { elite = "twilight_lord_kelris", pool = { "twilight_acolyte", "twilight_aquamancer" }, count = { 1, 1 }, scale = 0.9 },
      { boss = "akumai" },
    },
    stages = {
      { key = "forgotten_pool", name = "The Forgotten Pool", recommended = 20,
        blurb = "Turtles, crabs and an old shark in the drowned halls.",
        floors = {
          { pool = { "akumai_fisher", "murkshallow_snapclaw" }, count = { 2, 2 }, scale = 0.6 },
          { elite = "akumai_snapjaw", pool = { "blackfathom_myrmidon", "akumai_fisher" }, count = { 1, 1 }, scale = 0.65 },
          { boss = "old_serrakis", adds = { "murkshallow_snapclaw" }, scale = 0.6 },
        },
        rewards = { floorXp = 70, bossXp = 110, firstClearXp = 140, floorGold = 42, bossGold = 120, firstClearGold = 300 } },
      { main = true },
    },
    unlock = "stockade", -- #69 (was Gnomeregan; the Stockade opens Gnomeregan now)
    rewards = { floorXp = 180, bossXp = 330, firstClearXp = 650, floorGold = 65, bossGold = 240, firstClearGold = 850,
                trophy = "fathom_core" },
    medals = {
      cleared = { gold = 250 },
      swift = { turns = 15, gold = 400 }, -- #83: the pooled p25 after the rescale (14 before)
      restricted = { rule = "noFrost", text = "No Frost creatures (main or sub attribute, helper included)", gold = 400 },
    },
    art = { background = "blackfathom", icon = I .. "Achievement_Boss_Bazil_Akumai" },
    heroic = {
      -- One turn longer, not one row deeper: the count on every flooded cell says it, and it works the same for
      -- the Aquamancer's random cells.
      modifier = { key = "tide", name = "The Tide Rises", turns = 1,
        text = "Every flood lasts one turn longer." },
      -- Revision 7.1: x1.05 / x1.0 (was x1.1 / x1.05). The sim lost 10 to 20 points to the old bump on top of the tide,
      -- which left the Murloc squad at 57% and the Peon squad (with the Whelp) at 41%. x1 / x1 since awakenings (#5): the
      -- normal enemies rose by x1.2 HP and x1.05 ATK, and this Heroic carries that. #83: x1.1 / x1.1, since 2-stars grow past 20
      -- and a team at L24 and L25 is that much stronger (x1 won 83 / 90 / 77 at L24, x1.1 80 / 73 / 53; 30 runs).
      recommended = 24,
      hpMult = 1.1, atkMult = 1.1, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      -- The Twilight Aquamancer opens with a whirlpool: four cells that spin their orb with every swap.
      hazards = { twilight_aquamancer = { "whirlpool" } },
      medal = { gold = 850 },
    },
  },
  ---------------------------------------------------------------- #69: The Stockade (its enemies, recruit and trophy are in
  -- Content/RagefireStockade.lua). Stormwind's prison in a Defias riot. Between Blackfathom Deeps (22) and Gnomeregan (24):
  -- Classic's mobs are 23 to 29 (docs/research/pad_progression.md 4.4). Cell doors: every prisoner opens by locking orbs
  -- (its preemptive), and `cells` opens every lock still on the board when a floor is cleared (Game.advanceIfCleared).
  -- Dextren Ward (floor 3) fears the leader out of place; Bazil Thredd ends it behind a Smoke Bomb. The lead-up stages
  -- end on Targorr the Dread, Kam Deepfury and Hamhock.
  stockade = {
    name = "The Stockade", zone = "Stormwind", order = 8, -- #76
    recommended = 24, hard = true, -- #83: 23 before (the top of the chain spread over the new caps)
    blurb = "Stormwind's prison has rioted. The Defias hold the keys, and the cells lock your orbs.",
    advice = "Cell doors lock orbs on every floor. Match a locked orb to free it; the rest open when the floor is cleared.",
    prep = "Locked orbs block your paths: pack a Purification Draught, or bring a Defias Insurgent to open the cells.",
    cells = true,
    floors = {
      { pool = { "defias_prisoner", "defias_convict", "defias_inmate" }, count = { 2, 2 }, scale = 0.8 },
      { elite = "bruegal_ironknuckle", pool = { "defias_captive", "defias_convict" }, count = { 1, 1 }, scale = 0.85 },
      { boss = "dextren_ward", adds = { "defias_inmate" }, scale = 0.8 },
      { pool = { "defias_insurgent", "defias_captive", "defias_prisoner" }, count = { 2, 2 }, scale = 0.85 },
      { boss = "bazil_thredd" },
    },
    stages = {
      { key = "long_hall", name = "The Long Hall", recommended = 23,
        blurb = "Prisoners loose in the hall, and Targorr the Dread.",
        floors = {
          { pool = { "defias_prisoner", "defias_convict" }, count = { 2, 2 }, scale = 0.65 },
          { pool = { "defias_prisoner", "defias_inmate", "defias_convict" }, count = { 2, 2 }, scale = 0.7 },
          -- #83: bossScale 0.9 keeps the stage boss under the main stage after the Stockade's x1.1 (the stage's own boss).
          { boss = "targorr_the_dread", adds = { "defias_prisoner" }, scale = 0.7, bossScale = 0.9 },
        },
        rewards = { floorXp = 72, bossXp = 112, firstClearXp = 145, floorGold = 44, bossGold = 125, firstClearGold = 310 } },
      { key = "east_cells", name = "The East Cells", recommended = 23,
        blurb = "Open cells, angry inmates and a Dark Iron dwarf.",
        floors = {
          { pool = { "defias_captive", "defias_inmate" }, count = { 2, 2 }, scale = 0.7 },
          { pool = { "defias_convict", "defias_captive", "defias_insurgent" }, count = { 2, 2 }, scale = 0.7 },
          { boss = "kam_deepfury", adds = { "defias_convict" }, scale = 0.7 },
        },
        rewards = { floorXp = 74, bossXp = 116, firstClearXp = 148, floorGold = 45, bossGold = 128, firstClearGold = 320 } },
      { key = "west_cells", name = "The West Cells", recommended = 24,
        blurb = "The riot's ringleaders, and an ogre who throws lightning.",
        floors = {
          { pool = { "defias_insurgent", "defias_inmate" }, count = { 2, 2 }, scale = 0.75 },
          { pool = { "defias_prisoner", "defias_captive", "defias_insurgent" }, count = { 2, 2 }, scale = 0.75 },
          { boss = "hamhock", adds = { "defias_insurgent" }, scale = 0.75, bossScale = 0.9 }, -- #83: as Targorr's
        },
        rewards = { floorXp = 76, bossXp = 118, firstClearXp = 150, floorGold = 46, bossGold = 132, firstClearGold = 330 } },
      { main = true },
    },
    unlock = "razorfen_kraul", -- #77: the Kraul opens Gnomeregan now
    rewards = { floorXp = 215, bossXp = 400, firstClearXp = 750, floorGold = 70, bossGold = 260, firstClearGold = 925,
                trophy = "wardens_keys" },
    medals = {
      cleared = { gold = 275 },
      swift = { turns = 12, gold = 425 }, -- #83: the pooled p25 at L24 (10 at L23)
      restricted = { rule = "oneFamily", text = "One family only (helper included)", gold = 425 },
    },
    art = { background = "stockade", icon = I .. "Achievement_Boss_Bazil_Thredd" },
    heroic = {
      -- Blood Moon's rule (Combat.applyBloodmoon) as a prison riot.
      modifier = { key = "bloodmoon", hint = "riot", name = "The Riot", below = 0.75,
        text = "Prisoners riot: each enemy enrages the first time it drops below 3/4 of its HP." },
      recommended = 26, -- #83: moved with the dungeon (25)
      hpMult = 1.0, atkMult = 1.0, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      -- Bazil Thredd opens in a cloud of smoke that covers five orbs.
      hazards = { bazil_thredd = { "smokescreen" } },
      medal = { gold = 925 },
    },
  },
  -- Volatile Bombs. Floor 2 and 4 are bosses (Grubbis with Chomper, Electrocutioner 6000), floors 3 and 5 open
  -- with an elite (Viscous Fallout, Crowd Pummeler 9-60), and Thermaplugg ends it. Dark Iron Agents throw the
  -- first bombs on floor 3.
  gnomeregan = {
    name = "Gnomeregan", zone = "Dun Morogh", order = 10, -- #76, #77
    recommended = 30, hard = true, -- #83: 24 before, when 25 was the 3-star cap; the 2-star cap is 30 now
    blurb = "Leper gnomes, irradiated troggs, Thermaplugg's machines, and bombs that tick down on your board.",
    floors = {
      { pool = { "leper_gnome", "irradiated_pillager", "caverndeep_burrower" }, count = { 2, 2 }, scale = 0.75 },
      { boss = "grubbis", adds = { "chomper" }, scale = 0.8 },
      { elite = "viscous_fallout", pool = { "leper_gnome", "dark_iron_agent", "irradiated_pillager" }, count = { 1, 1 }, scale = 0.85 },
      { boss = "electrocutioner_6000", adds = { "leper_gnome" }, scale = 0.8 },
      { elite = "crowd_pummeler_9_60", pool = { "dark_iron_agent", "mechano_tank", "caverndeep_burrower" }, count = { 1, 1 }, scale = 0.9 },
      { boss = "mekgineer_thermaplugg" },
    },
    stages = {
      { key = "hall_of_gears", name = "Hall of Gears", recommended = 29,
        blurb = "Leper gnomes, troggs and the city's old sentries.",
        floors = {
          { pool = { "leper_gnome", "caverndeep_burrower" }, count = { 2, 2 }, scale = 0.8 },
          { pool = { "irradiated_pillager", "dark_iron_agent", "leper_gnome" }, count = { 2, 2 }, scale = 0.85 },
          { boss = "mechanized_sentry", adds = { "leper_gnome" }, scale = 0.85 },
        },
        rewards = { floorXp = 100, bossXp = 150, firstClearXp = 190, floorGold = 48, bossGold = 140, firstClearGold = 340 } },
      { main = true },
    },
    unlock = "scarlet_graveyard", -- #85: the Scarlet Monastery's first wing (nil before); #86's Downs follow the Cathedral
    rewards = { floorXp = 260, bossXp = 480, firstClearXp = 1000, floorGold = 75, bossGold = 280, firstClearGold = 1000,
                trophy = "thermaplugg_gyro_core" },
    medals = {
      cleared = { gold = 300 },
      swift = { turns = 13, gold = 450 }, -- #83: the pooled p25 at L30 (9 at L24)
      restricted = { rule = "smallTeam", text = "Bring at most 4 creatures (helper included)", gold = 450 },
    },
    art = { background = "gnomeregan", icon = I .. "INV_Misc_Bomb_04" },
    heroic = {
      modifier = { key = "fallout", name = "Fallout", weight = 0.02, fuse = 1,
        text = "Blight orbs fall in with the rest, and every bomb's fuse is 1 turn shorter." },
      -- Balance pass after awakenings: Blight at 0.02, since this Heroic cannot go below x1 and carried the normal HP rise
      -- (the evolved leaders were at 60 / 70 / 60). Revision 7.1: Blight at 0.04 (was 0.15) and x1 HP / x1 ATK (was x1.1 / x1.05): the modifier carries this Heroic.
      -- The old numbers put the Peon squad at 29% (the Blight alone cost it 25 points) and the Kobold squad near 55%; the
      -- sim lost 10 to 20 points to the bump alone.
      recommended = 31, -- #83: moved with the dungeon (25)
      hpMult = 1.0, atkMult = 1.0, rewardMult = 1.5, contractGain = 2, bossDrop = 0.5,
      medal = { gold = 1000 },
    },
  },
  -- Revision 9 (#38): the score-ranked dungeon. Opened by a Shadowfang victory (openedBy), not a chain step, so
  -- Blackfathom still follows Shadowfang as before. Five floors of Shadowfang enemies: no new models or
  -- abilities. Every victory is scored (Core/Ranked.lua) and ranked; the scores are not tuned to the sim yet.
  proving_grounds = {
    name = "The Proving Grounds", zone = "Stormwind", order = 21, -- #76, #77; #85, #86: after the Scarlet wings, the Downs and Uldaman; #91, #92: after Blackrock Depths (20)
    recommended = 19,
    blurb = "A training yard where every recruit is timed and scored. Win to earn a grade from C up to S.",
    advice = "Your grade comes from your score: fewer turns, bigger combos, more damage dealt and HP left at the end.",
    floors = {
      { pool = { "shadowfang_moonwalker", "bleak_worg", "tormented_spirit" }, count = { 2, 2 }, scale = 0.7 },
      { pool = { "haunted_servitor", "shadowfang_darksoul", "bleak_worg" }, count = { 2, 2 }, scale = 0.75 },
      { elite = "commander_springvale", pool = { "tormented_spirit", "shadowfang_darksoul" }, count = { 1, 2 }, scale = 0.8 },
      { pool = { "haunted_servitor", "shadowfang_moonwalker", "bleak_worg" }, count = { 2, 3 }, scale = 0.8 },
      { elite = "rethilgore", pool = { "shadowfang_darksoul", "tormented_spirit" }, count = { 1, 1 }, scale = 0.85 },
    },
    openedBy = "shadowfang",
    rewards = { floorXp = 150, bossXp = 260, firstClearXp = 500, floorGold = 50, bossGold = 180, firstClearGold = 600 },
    medals = {
      cleared = { gold = 250 },
    },
    ranked = {
      ranks = {
        { id = "S", min = 2015, gold = 600, premium = 0 },
        { id = "A", min = 1820, gold = 300, premium = 0 },
        { id = "B", min = 1650, gold = 150, premium = 0 },
        { id = "C", min = 0, gold = 75, premium = 0 },
      },
    },
    art = { background = "elwynn", icon = I .. "INV_Mace_01" },
  },
}

for key, d in pairs(ns.Dungeons) do d.key = key end

------------------------------------------------------------------------ Daily dungeons (#67)
-- One daily is live each day, from one daily reset to the next (Core/Daily.lua has the rules): an Elemental Invasion on
-- each weekday, the Treasure Goblin's Vault on Saturday (a gold run) and the Darkmoon Faire on Sunday (an XP run).
-- Each has two tiers, and each tier is an ordinary one-stage dungeon in ns.Dungeons with `daily` (the daily's key) and
-- `tier`. They are not in ns.DungeonOrder: never a chain step, never on the dungeon list, no medals, Heroic or trophy.
-- Lesser opens with a Westfall clear and sits at the level the Deadmines' first stage asks; Greater opens with a
-- Shadowfang Keep clear and sits at the level the Forgotten Pool asks (ns.DailyGates). A daily's first win of either
-- tier pays Daily.FIRST_CLEAR_CANDLES once, ever. `scenery` names the dungeon whose painted stage (Content/StageArt.lua)
-- the daily borrows: one line to change when a dungeon of its own colour is painted.

ns.DailyOrder = { "invasion_fire", "invasion_frost", "invasion_nature", "invasion_holy", "invasion_shadow",
  "treasure_vault", "darkmoon_faire" }
ns.DailyGates = { lesser = "westfall", greater = "shadowfang" }

ns.DailyDungeons = {
  invasion_fire = { weekday = 1, kind = "invasion", title = "Fire Invasion", element = "fire", essence = "fire_essence",
    scenery = "ragefire", icon = I .. "INV_Elemental_Primal_Fire",
    blurb = "Fire elementals and imps pour out of a rift in the rock.",
    pool = { "living_ember", "blazing_imp", "searing_whelp" }, boss = "flamewaker_herald" },
  invasion_frost = { weekday = 2, kind = "invasion", title = "Frost Invasion", element = "frost", essence = "frost_essence",
    scenery = "blackfathom", icon = I .. "INV_Elemental_Primal_Water",
    blurb = "A cold tide comes inland with water elementals riding it.",
    pool = { "tidal_surger", "icefin_raider", "brinecaller_siren" }, boss = "frostwave_lord" },
  invasion_nature = { weekday = 3, kind = "invasion", title = "Nature Invasion", element = "nature", essence = "nature_essence",
    scenery = "elwynn", icon = I .. "INV_Elemental_Primal_Earth",
    blurb = "The hills get up and walk, and the wind comes with them.",
    pool = { "rumbling_earth", "emerald_whelp", "gale_spirit" }, boss = "earthshaker" },
  invasion_holy = { weekday = 4, kind = "invasion", title = "Holy Invasion", element = "holy", essence = "holy_essence",
    scenery = "westfall", icon = I .. "Spell_Holy_HolyBolt",
    blurb = "A bright storm rolls over the fields, and zealots follow it.",
    pool = { "crackling_gale", "scarlet_zealot" }, boss = "skyfury_tempest" },
  invasion_shadow = { weekday = 5, kind = "invasion", title = "Shadow Invasion", element = "shadow", essence = "shadow_essence",
    scenery = "shadowfang", icon = I .. "Spell_Shadow_SummonVoidwalker",
    blurb = "A rift opens in the old keep, and the void comes through.",
    pool = { "void_invader", "fel_stalker", "shadow_temptress" }, boss = "void_reaver" },
  treasure_vault = { weekday = 6, kind = "gold", title = "Treasure Goblin's Vault", short = "Treasure Vault",
    scenery = "gnomeregan", icon = I .. "INV_Misc_Coin_01",
    blurb = "A goblin vault full of gold. The goblins never fight back, but they are hard to knock over.",
    pool = { "goblin_coinbearer", "vault_shredder" }, boss = "treasure_goblin" },
  darkmoon_faire = { weekday = 7, kind = "xp", title = "Darkmoon Faire", element = "shadow",
    scenery = "proving_grounds", icon = I .. "XP_Icon", xpMult = 2, faireXpMult = 3,
    blurb = "Games, prizes and a fortune teller. Your creatures earn double XP here, triple in the Faire's own week.",
    pool = { "darkmoon_carnie", "whack_a_gnoll", "tonk_pilot" }, boss = "sayge" },
}

-- An invasion's essence chance per cleared floor, by tier (every run, first clears included).
local ESSENCE_CHANCE = { lesser = 0.5, greater = 0.75 }

-- The tiers' floors and rewards, by kind. `scale` scales the Lesser-tier stats in Content/Enemies.lua's daily block.
local TIER = {
  lesser = { recommended = 9, scale = 1.3, bossScale = 1.2,
    rewards = { floorXp = 40, bossXp = 60, firstClearXp = 80, floorGold = 25, bossGold = 60, firstClearGold = 150 } },
  greater = { recommended = 20, scale = 3.6, bossScale = 2.6,
    rewards = { floorXp = 75, bossXp = 120, firstClearXp = 160, floorGold = 45, bossGold = 130, firstClearGold = 320 } },
}
-- The Vault is two floors of sturdy goblins that never strike, and it pays in gold.
local VAULT = {
  lesser = { scale = 1.0, bossScale = 1.0,
    rewards = { floorXp = 10, bossXp = 15, firstClearXp = 20, floorGold = 160, bossGold = 480, firstClearGold = 200 } },
  greater = { scale = 3.0, bossScale = 2.0,
    rewards = { floorXp = 20, bossXp = 40, firstClearXp = 40, floorGold = 420, bossGold = 1300, firstClearGold = 400 } },
}

local TIER_NAME = { lesser = "Lesser", greater = "Greater" }

for _, key in ipairs(ns.DailyOrder) do
  local spec = ns.DailyDungeons[key]
  spec.key = key
  spec.tiers = {}
  if spec.essence then spec.essenceChance = ESSENCE_CHANCE end
  for _, tier in ipairs({ "lesser", "greater" }) do
    local t = TIER[tier]
    local v = spec.kind == "gold" and VAULT[tier] or t
    local first, last = spec.pool[1], spec.pool[#spec.pool]
    local floors
    if spec.kind == "gold" then
      floors = {
        { pool = spec.pool, count = { 2, 2 }, scale = v.scale },
        { boss = spec.boss, adds = { first }, scale = v.scale, bossScale = v.bossScale },
      }
    elseif tier == "lesser" then
      floors = {
        { pool = spec.pool, count = { 2, 2 }, scale = v.scale },
        { boss = spec.boss, adds = { first }, scale = v.scale, bossScale = v.bossScale },
      }
    else
      floors = {
        { pool = spec.pool, count = { 2, 2 }, scale = v.scale },
        { pool = spec.pool, count = { 2, 3 }, scale = v.scale },
        { boss = spec.boss, adds = { last }, scale = v.scale, bossScale = v.bossScale },
      }
    end
    local dkey = key .. "_" .. tier
    spec.tiers[tier] = dkey
    ns.Dungeons[dkey] = {
      key = dkey, name = spec.title .. ", " .. TIER_NAME[tier], zone = spec.title, daily = key, tier = tier,
      recommended = t.recommended, blurb = spec.blurb, floors = floors, rewards = v.rewards,
      art = { background = spec.scenery, icon = spec.icon },
    }
  end
end
