# Working notes

## Status (2026-11-21, after the PAD-parity wave)
Seven dungeons (Elwynn, Westfall, Deadmines, Shadowfang Keep, Blackfathom Deeps, Gnomeregan and the score-ranked Proving Grounds), their Heroic versions,
supplies, contracts, medals, camp XP, saved teams and the dual leader, plus everything the PAD-parity roadmap (GitHub #3) added:
- Team depth: awakenings (orb, combo, time, skill, stat, shape, resist, killer) and latent awakening slots, enhanced orbs, skill inheritance (assists),
  team badges, limit break and plus points, 36 generated evolved forms with materials and three branch choices.
- Enemies and boards: damage void, threshold absorb, resolve, skill delay, leader swap, ATK/RCV down, attribute change, awoken bind; locked, Poison,
  hidden, clouded, taped, spinning and unmatchable orbs, a forced start, cave-in, and a leader-granted 7x6 board. Most of these live on Heroic enemies only.
- Skills and leaders: board change, rows and columns, haste, extra combos, no-skyfall, enhance, attribute change; rows, connected orbs, shapes,
  HP thresholds, follow-up hits and auto-heal, on contract-only recruits so the tuned roster stays as it was.
- The economy: Candles, earned from ordinary WoW play (kills with experience, quests, levels, new areas, bosses, battlegrounds) and from first clears,
  medals and the first win of the day, with weekly caps shared by alts. They buy recruit draws (hard pity), continues and a shop; nothing is Candles-only.
- Social and collection: guild helpers over addon messages (validated, borrowed for one run), the Creature Book.
Save version 13 (v9: the team of six; v10: stages; v11 and v12: inserted dungeons; v13: the long-game curves. Every other new field is optional and repaired on load). **Nothing has been verified in the real client**; the emulator is not proof of client
fidelity, and `docs/CLIENT_CHECKS.md` lists what to look at first. The guild helpers need two characters in one guild; the Candles need ordinary play.

Since then (#54, 2026-11-22): awakenings start locked on a new creature and unlock one at a time with an Idol of Awakening (75% per cleared floor of any win)
or a duplicate. Creatures owned before #54 have no `awoken` count, which means fully unlocked, so no save bump.

Since then (2026-11-23/24):
- the lore pass (#57);
- the PAD-feel wave (#63): a team of six with friend, guild and adventurer helpers; the turn count; walking between floors and boss warnings; painted stage art for all seven dungeons;
- progression (#64, #65): every dungeon is a stage chain with 1 Candle per stage first clear, plus an Adventurer Rank with Rested.
Progression wave 2 (#67, #68, #69):
- weekday Elemental Invasions plus the weekend Treasure Goblin's Vault and Darkmoon Faire;
- a weekly Bounty Board and 21 Feats;
- Ragefire Chasm (level 9) and the Stockade (level 23) as new stage dungeons. Ragefire's XP is trimmed so new players reach the Deadmines at about 12 to 14.
Zones (#70): Loch Modan, Silverpine, Redridge, Duskwood and the Wetlands are optional stage chains beside the main chain, grouped on Home. The one-time Candle total is 123.
Wave 6 (#73, #74):
- the Innkeeper's Ledger, a 7-day login reward;
- Hallow's End, Winter Veil and the Lunar Festival as event dungeons with limited 3-star recruits;
- releasing creatures for Commendations, and the Commendation Quartermaster. Duplicates now also arrive as spare copies.
Wave 7: Wailing Caverns (#76) with Naralex's Awakening; Kalimdor (#77): Durotar, the Barrens and Razorfen Kraul; the whole-game review (#78, `docs/research/critiques/2026-11-24-whole-game-review.md`). The one-time Candle total is 153.
Decided 2026-11-24 (user): the main chain should take a PAD-length 15 to 20 hours. Caps go to 30, 40 and 50 with a 4-star tier (#83); the economy retune is #80.
Wave 8 (#80 to #83):
- caps of 30, 40 and 50 with a 4-star tier, and slower XP and Rank curves (save v13);
- far fewer Idols, gold sinks, and bulk Train;
- gated systems, a Next line with a priority table (`Core/Goals.lua`), a 'While you were away' page, and a borrowed helper that lasts one run.
Lead decision 2026-11-25: the early game stays gentle, and first clears alone reach each early dungeon at about its level. The slowdown starts at Shadowfang. Revised hour targets: Westfall under 0.5, the Deadmines about 0.5 (accepted below the 1 to 1.5 band), Shadowfang 3 to 4, Blackfathom and the Stockade 5 to 8, Gnomeregan and Razorfen Kraul 8 to 12, the 30-plus band 12 to 20. A 'replay for XP' goal guides a team that falls behind.
Wave 9 (#85 to #88):
- the Scarlet Monastery (Graveyard 31, Library 32, Armory 34, Cathedral 36), with Scarlet Zeal, Herod's Whirlwind and a two-phase Mograine and Whitemane fight;
- Razorfen Downs (38, the Tuten'kash gong) and Uldaman (39, Archaedas's guardians), both retuned into band;
- Tomes of Knowledge plus the Scribe and veteran Quartermaster sinks;
- six zones for levels 25 to 40, including the Gurubashi Arena and the Shimmering Flats race.
- Kobold late-game fix: two evolutions gained a second colour.
The one-time Candle total was then 233 and the weekly cap 51.
Known: Kobold reaches Uldaman at 20.3 and 21.4 h on two of four seeds (target 16 to 20; accepted). Much of waves 2 to 9 is still unchecked in the real client: see docs/CLIENT_CHECKS.md.
Wave 10 (#91 to #94):
- the endgame after Uldaman: Zul'Farrak (42; the Bly stairs, Gahz'rilla), Maraudon (45; corrupted waters, Celebras redeemed), the Sunken Temple (48; the statue circle, Hakkar's blood), Blackrock Depths (50, the finale; the Ring of Law, the Emperor and Moira);
- weekly Ranking Tournaments with guild and friend leaderboards (the `PzlPeonsT` prefix);
- six more holidays, nine in all.
Candles: 274 one-time, 61 a week, 36 a year.
#95 endgame balance: Shore Up (the Tunnel Warden) 50% to 40%; the Shire Marshal, a 4-star Peon evolution at 45 (Call to Arms plus Poison to Holy); Landslide x1.25 HP and ATK on Maraudon's main stage; No Frost and No Shadow leave the tournament rotation (No Fire kept: it passes on the share of wins, and only the all-Kobold sim squad cannot win it). DESIGN's "Endgame balance (#95)" has every trial.
Known: Kobold's Zul'Farrak, Temple and Depths main stages stay above band (90/100/96): a deeper Warden trim breaks the Scarlet bands. Kobold seed 3 reaches the Cathedral at 16.3 h and seed 1 Uldaman at 21.7 h; Murloc seed 3 clears the Depths at 43.3 h (target 32 to 36).
Playtest fixes (#97, 2026-11-25): the win and defeat sounds play once per run end (they layered over themselves); draw randomness measured even and independent.
Known: the Stockade's first clears leave a new player above Gnomeregan's recommended 24, though creatures cap at 20 or 25 by rarity.
Wave 10 (#91 to #94), the endgame for the 4-star tier:
- the chain goes on from Uldaman to Zul'Farrak (42), Maraudon (45), the Sunken Temple (48) and Blackrock Depths (50), then
  the Proving Grounds; a v13 save past Uldaman opens them one at a time (no save version);
- weekly Ranking Tournaments with guild and friend boards (One family left the rule rotation at the merge, the lead's call);
- six more holidays (nine in all), two of which can run at once (a "+1" and a switch on Home);
- the Kobold squad's Candle Guard takes a late step at its limit-broken cap (the Candle Captain), and Emperor Thaurissan
  has an Imperial Decree (DESIGN "Wave 10 integration").
The one-time Candle total is 274, the weekly cap 61 and the yearly event budget 36.
Known (wave 10): the endgame squads are still far apart. The Kobold squad wins 93 to 100% of the Temple and the Depths'
main stages and the Temple's Heroic, and 75 to 92% of Zul'Farrak and Maraudon (68 in the Depths' Heroic): the Tunnel Warden's 50% shield (a level-12 skill) and the Ore Hauler's Heal orbs carry
it, and trimming them would move wave 9's Kobold rows. Decide whether the shield changes. The Peon squad is under the band
in Maraudon's and the Depths' Heroics. The merge's bigger draw pool moved some main-chain hours (the Downs and Uldaman up
to 2 hours on some seeds), with no tuning: see DESIGN "Wave 10 integration".

Wave 11 (#99 to #106, 2026-11-27), the fixes from the second whole-game review (`docs/research/critiques/2026-11-26-whole-game-review-2.md`):
- **The Next line (#99).** It counts the wins a replay still needs ("about 18 more wins until ..."). After the chain it leads with a new form, the week's Heroics and the tournament. A Restricted medal is a goal only when a saved team qualifies; otherwise the line names the team to build.
- **Returning players (#100).** The away page tells a wave 9 save about the endgame, the tournament and the holidays. A migrated save gets 3 Rested runs, Home opens on the furthest uncleared dungeon, and the welcome-back Candles carry their time.
- **The tournament (#101).** From week 2972 (Tue 2026-12-15) the rule and the boss come from shuffled blocks, so neither repeats the week before. Scores from that week go out as message version 2, so old and new clients never share a board. The panel offers "Use Team N", "Build a team" or "Change helper" when the team breaks the rule.
- **Late rewards (#102).** Every holiday has a Greater tier (levels 30 to 40, after Gnomeregan, no Candles, presents x5, its recruit joins at 30). The Quartermaster hides the Idol while every awakening is open. The Tomes panel at the cap points to a bench creature.
- **Polish (#103).** The festival banner hides until the event opens. "No helper yet" shows only before the first borrow. "Rank" became "grade" in the Proving Grounds. Endgame defeats name their floor's mechanic. The contract picker has "New only" and "Same again".
- **Kobold (#104).** The Tunnel Breaker ships with its own model (display 129961). Its skill is Rockfall, named apart from the Deadmines' Cave-in. Kobold's endgame main stages may sit up to 15 points over the band (DESIGN, the Breaker's section).
- **Draws and Celebras (#105, #106).**
  - Draws prefer creatures you do not own: new creatures from draws went from 10 to 15 per run to 18 to 23, with no duplicates in the first three hours.
  - The progress-gated pool was measured and reverted: every run's first 3-star became Hogger and the early chain ran fast.
  - Celebras evolves like his Maraudon peers (his cap and the Scepter of Celebras, Maraudon's new second trophy). A save that cleared Maraudon before then gets the Scepter on its next normal Maraudon win.
  - The economy model and the sim bot press a heal or cleanse whenever either helps (`SKILL_GATE=all` restores the old rule).
- **The evolve confirm** names the skill a form trades away ("and Shore Up becomes Rockfall").
- **Decisions.** The lead made #104 to #107's design calls from the PAD research, one commit each. They are recorded as the last comment on each issue.

Known (wave 11):
- **The endgame's hours depend mostly on the draws.** Over 36 runs (three draw streams a seed), the Depths land between 27.9 and 41.8 h, and 15 of 36 runs are in band.
- **Duplicates are still 98 to 100% from hour 6 on:** the pool is owned by then. Prefer-unowned changed the first hours, not the late Prize-o-Matic.
- **Celebras is still drawable in the first hour.** A seed that draws him first carries him on the bench until Maraudon.
- **#107 was measured and not shipped** (DESIGN, "#107: measured, not shipped"). Three variants of a replay rotation and an XP reshuffle, 36 runs each:
  - the plain rotation shifted the hours instead of narrowing them;
  - the reshuffle sent the farm back to the Scarlet wings;
  - the corrected rotation left a Kobold run unable to clear Maraudon in 45 hours.
  The write-up points at a catch-up for a team that keeps losing a main stage.

UI pass (#108 to #112, 2026-11-27), from the UX audit (`docs/research/critiques/2026-11-27-ui-audit.md`):
- **Home (#108, #109).**
  - One red button per view: the card or stage the Next line points at, else the frontier card. Replay and the rest use the default style.
  - A card shows its Restricted line only when a saved team meets the rule, and the locked line is grey.
  - The contract is a strip on top of the team panel, and the awakening chips left Home.
  - A finished save opens on the Next line's dungeon or the endgame cards.
  - A Next line click says which button to press, and its target keeps a steady gold rim.
  - The tournament panel has Back alone and a full-size Start, or the fix button when the team breaks the rule.
- **Team (#110).**
  - At the cap Train becomes "Limit break". Evolve hides with no further form, and Set as leader hides on the leader.
  - The bulk Train buttons show only when gold covers them.
  - Release lists the releasable copies first.
  - The latent strip reads "Latents 0/6", and its panel says how to put a token in.
  - One Assists button for the selected slot, and the picker shows each skill's effect.
- **Notices (#111).**
  - Toasts wait while the away page or the Ledger is open.
  - Results no longer repeats its Candles in a toast.
  - Battle supplies show their count.
- **Words (#112).**
  - The grey `dim` colour is lighter (0.74, 0.70, 0.62).
  - "material" everywhere in place of "essence".
  - Feats lists the unearned ones first.
- **The board watchdog (#115)** is below.

Known (UI pass):
- **The first Home** keeps about 130 px of empty space above the nav bar. #109 moved it there from the middle.
- **The three old screenshot sets** (`shots_wave8`, `shots_review`, `shots_candles`) pass again (#124). `scripts/release.sh <version>` builds the release zip; `.pkgmeta` is a draft not yet run through the real packager.
- **Not done (F3, "fold the Dungeons section on a finished save"):** the late-game QA bot plays the chain cards from that list.

1.0 (#117 to #124, 2026-11-27), the release, from the 1.0 audit (`docs/research/critiques/2026-11-27-release-audit.md`):
- **Creature tooltips (#117).** One builder for every creature tooltip, in sections with a blank line between them: the name and stars, colour, family and level, the stats with coloured labels, then each skill with its cooldown or status right-aligned.
- **Move time (#118).** 6 s for everyone, and the setting is gone (Decisions).
- **How to play (#119).** A Help screen with nine topics whose numbers come from the core, the "?" in the title bar, `/pp guide`, and a replay of the tutorial floor.
- **The ending (#120).** A finale once per save after Blackrock Depths, and the release notes on top of the What's new page (`Content/Changelog.lua`, six lines).
- **Problems (#121).** `/pp report`, an error notice strip, and a save that will not load is kept: Copy the error, or Start a new game with the old data in `db.brokenSave`.
- **The wire (#122).** Helper and score records carry the version; a newer guildmate's or friend's build gets one chat line a session. `tools/qa/sv_size.lua` measures the save.
- **Esc (#123).** Esc closes the top panel first (the `PuzzlesPeonsOverlayCatcher`), a key binding opens and closes the window, and Settings has How to play, Report a problem and What's new rows.
- **Release (#124).** `scripts/release.sh <version>` builds the zip and never tags or pushes; a `.pkgmeta` draft; `CHANGELOG.md`; the README as a store page; `## Version: 1.0.0`.

Open (1.0), the user's calls:
- **The store.** CurseForge, later. The license is GPL-3.0 (`LICENSE`, toc `X-License`; `scripts/release.sh` puts it in the zip). Still to add: the toc `X-Curse-Project-ID` once the project exists, and a test package from the `.pkgmeta` draft.
- **Where reports go.** `/pp report` names no destination yet.
- **The Hidden tooltip (1.0)** lists names on one line each with no wrap: a 28-character name of wide letters (all W) runs past its 200 px. Real names fit.
- **Cheating (1.0).** Tournament scores are only range-checked, and anyone can send one with `/script`. The first-place bonus is gone and players can hide names from their board. Later, if it matters: flag scores near the maximum, or verify a score by replaying its seed, team and moves (needs a move log, chunked messages and a replay budget; it would not catch a solver or a capped edited team).
- **The credits line.** Settled: "Made by egberticus on Discord (itechify on GitHub)." in the finale and the Help credits; toc Author `egberticus (itechify)`.
- **The real-client pass.** The client has barely been played (#115 and #117 came from it). `docs/CLIENT_CHECKS.md`, "1.0 (#117 to #123)", lists what 1.0 added.

1.0 release candidate, merged untagged (2026-11-27): the .toc already reads 1.0.0. If the real-client pass leads to fixes, bump the version (1.0.1 or 1.0.0 stays only if nothing changes) so `/pp report` and the guildmate notice can tell builds apart. Known: in battle the error notice strip covers the floor and turn line for its 8 seconds.

#55 (2026-11-22): the Candle draw is Gizzik's Prize-o-Matic, a crank machine with a capsule show (art by `tools/art/make_prize.py`). Its five new
sounds have not been heard; see `docs/CLIENT_CHECKS.md`.

Measured on this tree (2026-12-03): `bash scripts/test.sh` passes 1059 Lua tests; `node --test tools/emulator/test/` passes 32; `tools/qa/scenarios.mjs` holds 141
scenarios (`grep -c "^scenario(" tools/qa/scenarios.mjs`); `tools/qa/shots_all.sh` runs 55 sets (the later waves' sets run alone). Recount these when you change them; do not trust this paragraph.
The integrated review of the wave is `docs/research/critiques/2026-11-21-pad-parity-integration.md` (its fixes are #52).

## How to verify
- `bash scripts/test.sh`: syntax, accidental globals, TOC files exist, the font lint (ASCII plus the middle dot), and the Lua 5.1 unit tests.
- `node --test tools/emulator/test/`: the emulator's own tests (setup: `cd tools/emulator && pnpm install`).
- `node tools/qa/scenarios.mjs [name ...]`: end-to-end scenarios through the real UI with hit-tested clicks and drags (all four dungeons, actives, helpers, Team, contracts,
  supplies, Heroic, Shadowfang, interrupts, scales, `/pp check`, and "no feature" runs for graceful degradation). It fails on any Lua error or on an event type that was never presented.
- `node tools/qa/playthrough.mjs kobold elwynn 2`: headless end-to-end runs that print the input lock per move and check `/reload`, Esc mid-drag, rewards once and combat hide.
  `PP_ADDON_DIR` runs it against an installed copy.
- `node tools/emulator/build.mjs`, then `bash tools/qa/shots_all.sh <name>`: screenshots into `_scratch/out/<name>/<set>/`. To check a refactor is visual-only, run it before and after
  and `python -I tools/qa/compare_shots.py _scratch/out/before _scratch/out/after` (needs Pillow). A single set: `node tools/qa/shots_<set>.mjs <outDir>`.
- `bash scripts/lua.sh tools/sim/sim.lua 100 200 [filter]`: the balance table (`medals`, `heroic`, `shadowfang`, `blackfathom`, `gnomeregan` filters); `tools/sim/tutorial.lua 200` for the tutorial floor.
  Same seeds every run. The full 40-run table takes about 8 minutes; to check that a change leaves a dungeon alone, run it per dungeon (`" westfall "`) and diff the rows.
  A filter may list alternatives with `|` (`"murloc*+helper gnomeregan|peon*+helper gnomeregan"`). Process-local knobs, none of which touch content: `HEROIC_MULT`, `HEROIC_MODPARAM`,
  `HEROIC_NOMOD`, `DUNGEON_MULT`, `ENEMY="grubbis.hp=1.1,dark_iron_agent.attr=shadow"`, `HELPER="gnomeregan.peon=twilight_acolyte"` and `DIAG=1` (adds the team HP and the defeat causes per floor).
  One row at 100 runs has a standard error of about 5 points, so 40-run rows cannot separate changes under about 10.
- `python -I tools/check_paths.py`: every art path the addon uses must be in the client listfile. It needs the cache at `_scratch/extract/net/listfile.csv`; re-create it with `tools/extract`.
- `python -I tools/qa/api_audit/audit.py`: the offline WoW API audit.
- `node tools/qa/oldsaves.mjs`: real saves from every past save version (v1 to v10) load at HEAD and finish their runs. The old builds get one in-memory guard: their
  SetTexCoord on the masked portrait icon, which the client and the emulator refuse since 464f51c.
- `node tools/qa/textfit.mjs`: text fit with the client's real fonts. `node tools/qa/selfcheck_coverage.mjs`: `/pp check` probes every referenced texture.
- `bash tools/install.sh <dir> && python -I tools/qa/check_install.py <dir>/PuzzlesPeons`: the installed copy is complete.

## UI polish pass (2026-11-21)
Researched Puzzle & Dragons' UI (`docs/research/pad_ui.md`; most sources were unreachable, so much of it is marked recall) and audited every screen
in the emulator. Done: collection sort and colour filters (settings `collectionSort`, `collectionFilter`), floor pips, two-row enemy intents, a gold
target frame, hints that wait for room instead of covering countdowns (the tutorial still falls back over the team cards), combo labels in their own
spots, merged per-enemy hit numbers, an HP bar kept clear of status chips, card ribbons and an empty helper slot, tooltips kept on screen and
shortened, card levels no longer under the skill pips, Home opening on the next goal, XP numbers on results, and no dead Bring buttons in Supplies.
Not done from the audit: a filter for the contract picker, Heroic results' "x1.5 +127" reading, the unlabeled supply "+" boxes in the Home header.

## Decisions
- **Target client:** WoW Forever 1.60.1.70959, `## Interface: 16001`, the modern 12.x client with Retail-style APIs. Source: `.build.info`, the installed addons, and the sibling BiSpector project's `docs/research/addon-api.md`.
- **No live-client access** (the user's choice). Verification is offline: Lua 5.1 unit tests, the Fengari emulator, Blizzard UI source and CASC data. Real-client items live in `docs/CLIENT_CHECKS.md`.
- **Commit layer:** `Core/Game.lua` mutates `db` synchronously and returns an event log, and the UI only presents it. Interrupting or skipping presentation cannot change the outcome.
  Rewards are guarded by `profile.claimed[run.id]`.
- **Awakening unlocks (#54):** a count per entry (`awoken`, nil = all), not a set of keys, because 5 evolved forms do not start with their base's list.
  The drop rate is tuned so a normal player arrives at each dungeon near the old fully-unlocked win rates (`AWOKEN=arrival` in the sim); Westfall L4 and
  worgen* Shadowfang L16 stay 11 to 15 points under, explained in DESIGN.md. The default sim table (`AWOKEN=full`) is unchanged.
- **Mid-drag close:** a deliberate close after at least one swap commits the move. With no swap, or on combat auto-hide, the drag is cancelled and the board restored. Cancelling every close would make Esc a free undo.
- **Cursor leaving the board** clamps the held orb at the edge rather than ending the move.
- **Orbs:** Fire, Frost, Nature, Holy, Shadow, plus Heal and Blight (a jammer). Fire beats Frost beats Nature beats Fire; Holy and Shadow beat each other.
- **RNG:** Park-Miller with **float constants on purpose**. Fengari's integers are 32-bit, so integer products would overflow; as floats every product stays below 2^53 and is exact on Lua 5.1 and 5.3.
  The state is one number saved in `run.rng`.
- **Leader cap:** stacked leader and helper ATK is clamped at x8 (`Skills.LEADER_ATK_CAP`); `tests/balance_test.lua` enumerates every pair a save can own. Zug Zug, Work Complete! and Candle Is Mine!
  are scoped to their own family so the cap rarely bites.
- **Balance pass (Revision 7.1).** Heroic Peon rows were mostly a sim helper problem: the Black Whelp's 5-orb x2 fights Work Complete!, so Heroic Blackfathom and all of Gnomeregan lend the Peon squad the
  Twilight Acolyte (`HEROIC_HELPERS` and `HELPERS.gnomeregan` in `tools/sim/sim.lua`; Shadowfang and earlier keep the Whelp, their rows are byte-identical). Fallout's Blight weight is 0.04, Blackfathom's Heroic is
  x1.05 / x1 and Gnomeregan's x1 / x1 (tests allow x1 for hard dungeons), and Thermaplugg is 18,500 HP and 850 ATK. The scripted Gnomeregan scenario in `tools/qa` loses to the bomb frenzy
  when his ATK is 900 or more, so keep it at 850 or less (or give that scenario a `bossPool`). Details and what was ruled out are in `docs/DESIGN.md`, "Pacing targets".
- **Heroic multipliers are per dungeon** from the sim, not a flat x1.6 / x1.35. Westfall's modifier is Scorched Fields because the planned Restless Harvest changed nothing against Foe Reaper
  (`restless` stays in the engine, unused). Shadowfang's Heroic is small because normal Shadowfang is already tuned for evolved leaders.
- **Medal Swift turns** are the pooled 25th percentile of the sim at each dungeon's recommended level; rerun `sim.lua ... medals` if the balance changes.
- **Blackfathom and Gnomeregan (Revision 7)** are tuned like Shadowfang, against evolved leaders with a helper. Gnomeregan's recommended level is 24, not the 26 in the
  plan: 25 is the level cap, so its Heroic is 25. The Tide Rises adds a flood turn, not a row (the count on the water shows it, and it works for random-cell floods).
  The trophies evolve the dungeons' own recruits, as Arugal's staff does (Sea Witch to Lady Sarevess, Mechano-Tank to Crowd Pummeler 9-60).
- **Second families** (`family2`) instead of changing a family: the Gnome Tinker stays a Peon (every existing sim row is byte-identical) and is also a Gnome for
  King of Gnomeregan. The x10 pair bound in `tests/balance_test.lua` caps any leader that counts Gnomes at x2.5, because Work Complete! (x4) counts the Tinker too.
- **Gelihast** asks for 5 combos (Murloc HP x1.3, ATK x2.5, x3.25 at 5+ combos). With the planned Frost-and-Nature condition he and a Tidecaller helper hit the x8
  cap on almost every move and won every sim run in about 11 turns. Leading the squad with its Water Elemental he beats the Tidecaller (83% against 65% in Blackfathom).
- **Hit numbers and callouts** have separate lanes over each enemy; when they cannot both fit, the callout wins and the hit numbers under it fade.
- **Move time:** 2026-11-27 (designer): move time is 6 s for everyone; the setting is gone (#118). Team effects still add or remove time.
  `Save`'s repair drops an old `settings.moveTime` on every load, with no version bump.
- **Tutorial replay (#119):** 2026-11-27: Play the tutorial floor again starts the tutorial run at once, because any move re-sets `tutorial.drag`. The away page id is `Onboarding.AWAY = "v1_0"`.
- **A save that will not load (#121)** is kept as it was read. Saved data that is not a table, and `/pp check` on a broken save, used to replace it with a fresh game; both now count as load errors and change nothing.
- **Version tags (#122):** helper and score records (`H:`, `S:`) carry `v<version>`. Requests (`R:`, `Q:`) cannot without breaking older builds. The release toc's Version must be digits and dots, or no tag is sent (a leading "v" is dropped).
- **Pacing:** the input lock after a move is about 2 s at full animation, 1.2 s reduced, 0.4 s minimal. Team cards use icons, not 3D portraits, to keep CPU low.
- **Offline evidence for client assumptions:** our TGAs match the format of 2,758 working TGAs in installed addons (type 2, 32 bpp, 8-bit alpha), and the installed Forever addon Curator uses the same PlayerModel calls
  (`SetDisplayInfo` in a pcall, `OnModelLoaded`, `HasAnimation`, camera setters). The middle dot renders in installed addons, so player text may use it.

## Known issues
- Unverified in the real client: drag feel, models, animations, sounds, TGA rendering, text fit and CPU. The first session follows `docs/CLIENT_CHECKS.md`, "First five minutes".
- Text fit is measured with the client's fonts in the emulator but not yet calibrated: `/pp check` now records GameFontNormal metrics (the `fonts`
  category) beside the emulator's, so the first in-client run can confirm them. `node tools/qa/textfit.mjs` reports nothing cut off;
  a handful of strings sit within 5% of their box and may need a trim once the client's numbers are known.
- Dungeon cards show the per-encounter drop chance but not "expected clears".
- Balance was re-measured on the combined tree after the PAD-parity wave (awakenings, Heroic hazards, the flood clock); `docs/DESIGN.md`
  "Pacing targets" has the tables, what was tried and every row still outside 60-85%. Rerun before tuning from them.
- Out of band by decision: the evolved Worgen roster at 89% in normal Shadowfang (see Decisions). Several Heroic rows sit outside the band
  because the squads are too far apart for one multiplier (evolved Murloc and Kobold near 100% in Heroic Westfall and Deadmines, evolved
  Kobold at 50% in Heroic Shadowfang); unevolved leaders still struggle on Heroic, as the cards warn.
- The Proving Grounds rank lines (S 1,975, A 1,820, B 1,650) come from bot scores (the bot tries 160 paths a move), so S is a stretch for
  players; watch it in play. The point rules themselves are hand-set.
- The sim bot has no rules for the newer active effects (board change, rows, haste, extra combos, no-skyfall, enhance), so the contract-only
  recruits that carry them are measured only through their leader skills.
- #115: once in the client the board stopped taking input after a helper's active (no Lua error; close and reopen fixed it). The emulator never
  reproduces it. The "ATK up" chip in the report's screenshot is painted only by a sync; if the screenshot was taken while the board was dead,
  `S.busy` had been cleared and the likely candidates are the view's own drag or animation state, a pickup dropped by the `IsMouseButtonDown`
  fallback, or a press that never reached the board. If it was taken after the reopen, a stuck `S.busy` or `S.hiding` rank first.
  `UI/Screens/Battle/Watchdog.lua` recovers from each (a `noPress` only records) and writes which in `PuzzlesPeonsDB.inputWatch` (`/pp check`
  prints it). Read that record from the next client save before changing the input code.
  The first client record (2026-11-28 09:27, after a move with floorClear, floorStart and feat, `since` 13.9 s) was `hiding`: the screen's hiding
  flag on with the window up, busy and the sequencer off, input on (the board itself still took presses then). The battle frame's own OnHide sets
  that flag and only `Battle.show` cleared it, so a hide and show of the frame or a parent that skips the shell leaves it on, and in the emulator the
  next move's presentation then never syncs (a dead board until the watchdog's 2 s). That is the likely chain, inferred, not seen. In the emulator
  every shell path is clean (Esc, combat, UIParent, screen switches, Help, the report, a close mid-drag) in any OnShow/OnHide order, parent or
  children first, so the client path is unknown. Since 2026-12-03 the screen clears a stale flag itself, a frame after the frame shows again
  (`hiding:shown`, which redoes `Battle.show` and so also routes a run that ended meanwhile) or as the next move starts (`hiding:present`), and
  ignores an OnHide that comes while the frame shows (`staleOnHide`). These go to their own slot (`inputWatch.healed`, `healCount`), so they
  never replace a watchdog record, with a `trail` of the screen's last sixteen shows and hides (four bounces), newest first: time, what, the frame's and its
  parent's own shown flags (a hide of the frame itself or of something above it), window and UIParent shown, hide reason. `/pp report` prints
  both slots. Scenario `hiding115`. A heal's trail narrows the path down; it may not name the caller.
- Save size (#122, `tools/qa/sv_size.lua`, the economy model 45x1): a model player who releases spares saves 42.4 KB at 10 h, 47.5 KB at 20 h and 50.8 KB at 45 h (88 to 91 creatures). One who never releases saves 72.0, 96.1 and 135.4 KB (262, 373 and 585 creatures), and would pass 1,000 creatures at about 95 h (extrapolated).
- #121: `db.brokenSave` is never pruned, and a second broken save nests inside the first. `W.Safe` uses `pcall`, so the report has the error messages but no stack lines.
- #130 (2026-12-03): a run costs at most itself. `Run.validate` refuses a floor that is not a whole floor of its stage (1.5 used to throw at `Core/TempleDepths.lua:12` and stop the whole save loading), `Game.init` abandons a run whose repair throws, and drops it if the abandon throws too (the run is cleared, and claimed, first, so it pays at most once, and has no result). Either error goes to `Game.initErrors`, which Main.lua passes to `ns.ErrorLog`, so `/pp report` and the notice strip show it. Every profile-level corruption tried (collection, teams, dungeons, claimed, version, gold, tutorial, rank as strings or numbers) is repaired, so `tools/qa/report121.mjs` plants its unreadable save with an in-memory patch (`UNREADABLE`, a marker field that makes `Save.migrate` throw) and `shots_report.mjs` uses saved data that is not a table.
- Battle status chips share one row with the HP bar; with many statuses the bar narrows (a second row needs the board moved).
- The Blackfathom and Gnomeregan models, HD humanoids and family sounds are unchecked in the client (`docs/CLIENT_CHECKS.md`, "Visuals and models" and "Sound").

## Next priorities
1. Run `docs/CLIENT_CHECKS.md` in the real client (first five minutes, then the groups) and fix what it finds: model framing, text fit, sounds.
2. A sound pass in the client.
3. Packleader Nandos is only reachable after the first Shadowfang clear (the staff is its trophy), so it is a Heroic tool; watch whether players miss it.
   The same holds for Lady Sarevess and Crowd Pummeler 9-60.
4. Playtest Blackfathom and Gnomeregan for drag feel: whether the water and the fuses read at a glance on the real board, and whether a 3-turn Bomb Frenzy is fair.
5. The PAD-parity checks in `docs/CLIENT_CHECKS.md`: drag feel at locks and tape, the 7x6 board at UI scale 0.64 (34 px cells), overlays stacked on one orb,
   and the two things only the client can show: Candles from real play (PARTY_KILL with the experience line, bosses, quests) and guild helpers between two characters.
6. After the client pass (#123): `RegisterGameMenuEscHandler` (`Blizzard_GameMenuEsc.lua`) could replace `PuzzlesPeonsOverlayCatcher` if it causes no taint.
7. Watch new players with the economy: whether three currencies (gold, Candles, materials) read clearly, and whether draws feel worth 5 Candles.

## Where things are
- `docs/DESIGN.md` the game as built; `docs/ARCHITECTURE.md` module contracts, data shapes, event log, save versions; `docs/EMULATOR.md` the browser harness;
  `docs/research/assets.md` where asset ids come from; `docs/research/critiques/` playtest and critique reports (index in its README).
- Decision (2026-11-21): the evolved Worgen roster at 89% in normal Shadowfang is accepted. Every lever measured in the
  balance pass (enemy ATK, Packleader or Tormented Spirit trims) left it near 87-88 while costing another row 13 to 20 points
  (Kobold* Shadowfang, or the same roster in Blackfathom, which awakenings lifted from 43 to 65-70). Revisit if players find
  Shadowfang trivial with that roster.
- Decision (2026-11-20): Worgen at about 41% in normal Blackfathom is accepted as roster-bound. A Nature-led team without Fire in a Frost dungeon should struggle, and easing the dungeon would push the other squads near 87%.
