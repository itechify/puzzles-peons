# Second integrated review, b37c2c0 (after #52 and the balance pass)

Reviewer pass over the systems that landed since `docs/research/critiques/2026-11-21-pad-parity-integration.md`, played
together in the emulator: awakenings with shapes, resists, killers and latent tokens; Awoken Bind; assists and badges;
limit break and plus points; the 7x6 board; the #52 fixes. Nothing under `PuzzlesPeons/`, `docs/` or `tools/` was edited
(`git status --short` is empty; `_scratch/` is ignored). Scripts, logs and screenshots are under `_scratch/review2/` in this
worktree; screenshot paths below are relative to
`C:\Users\itech\.t3\worktrees\puzzles-peons\t3-2f7a2487-3137d5d3fa33d0fe\_scratch\review2\out\`.

## How it was tested

- **Gates on b37c2c0:** `scripts/test.sh` 638 passed (`_scratch/gates/test.log`); `tools/qa/textfit.mjs` "nothing cut off"
  (`_scratch/gates/textfit.log`). The CASC art step was skipped (this worktree has no `listfile.csv`); the evolved portraits
  were already in the copied `client-art`, and Hogger the Dread's renders in `team/t01-team-leader-everything.png`.
- **Drives, all real clicks, hovers, wheel and drags through `_scratch/review2/kit.mjs`** (a copy of the shots harness made
  7x6-aware; the planner respects locks, tape and a forced start). Lua only sets up profiles and the states marked *forced*.
  - `team.mjs`: scenario 1, the Team screen with a full team, awakenings, latents, +90, limit break, two assists and a badge,
    at 1.0 and 0.64 (`team/`, `team-064/`).
  - `late2.mjs results`: scenario 2, a Shadowfang first clear played through the battle screen with every enemy *forced* to
    1 HP, a contract one win short, drops and items *forced* onto the run before the last floor (`results/`, `results-064/`).
  - `late2.mjs shadowfang`: scenario 3, Heroic Shadowfang from the Home card's Heroic switch, won in 23 turns (1.0) and 31 turns
    (0.64) with no continue; Undead killers and bind resists as latents on four members, Riverpaw Brute for Two-Pronged, the
    Vanguard badge and an assist on slot 2. Arugal's Awoken Bind landed naturally as his opener on entering floor 6 (my
    override of the first enemy ran after it and hit an add; ignore `s30`/`s31`). Each loop in this drive made two moves (my
    own and the kit's), so move counts in its log are doubled; turn counts come from Results (`shadowfang/`, `shadowfang-064/`).
  - `late2.mjs wide`: scenario 4, the Gnome Surveyor's 7x6 board in Westfall with Howl inherited on the leader and the
    Defender's badge, a `/reload` mid-run and a *forced* lethal hit, then the continue (`wide/`, `wide-064/`).
  - `resist.mjs`: a net *forced* at Ghamoo-ra (Resist Bind awakening plus two Latent Bind Resist tokens), eight casts with
    awakenings on and eight under a *forced* Awoken Bind (`resist/`, `resist.log`).
  - `fresh.mjs`: scenario 5, a fresh save with no Lua setup at all: starter, every nav screen and every Team panel before the
    first run, the tutorial run shot move by move, Elwynn again, Westfall; 89 shots (`fresh/`, at 1.0 only). All three runs won first try.
  - `carry.mjs`: the state-carry matrix, headless on the real core through `tools/qa/lib.mjs` (`carry.log`).
- **Not tested:** the real client, sound, guild helpers between two clients, Blackfathom and Gnomeregan, the Proving Grounds,
  L-Shape Heal (it is on two evolved forms only, `Content/Evolutions.lua:114`, and no drive evolved one), Train clicked with
  gold during a run (finding 10 rests on the core call only), the fresh save at 0.64, and the "4 Orbs!" callout at 1.0 (it
  fired once, in the 0.64 Heroic run, detected by text; the frame shot at first sight is mid fade-in).

No Lua error from the addon in any run, at either scale. (The two "LUA ERROR" lines in `shadowfang.log` and `wide.log` are my
own probe reading `run` after it ended.)

## Findings, most important first

### 1. One creature, three HP numbers on the same screen (design)
- **Where:** Team detail (`UI/Data.lua:216`, awakening stats, no latents), the Upgrades panel over it
  (`UI/Data/Upgrades.lua:60`, `entryStats`: plus points only), and the battle card (`Run.member`: awakenings and latents).
- **Repro:** Hogger the Dread, level 40, +90, Enhanced HP and Latent HP: the detail reads HP 1,634, the Upgrades panel opened
  from it reads HP 1,485, the battle card tooltip reads HP 1683 (the Results card tooltip agrees with the detail, 1634). The
  Upgrades panel is the one place a player compares numbers before paying, and its "Bonus +300" cannot be checked against
  the figure two inches below it.
- **Shots:** `team/t01-team-leader-everything.png`, `team/t07-upgrades-panel.png`, `shadowfang/s34-bound-card1-tip.png`.
- **Suggestion:** one formula (the run's) on every screen, or label the panel line "Base HP" and add "In battle: 1,683".

### 2. A new player meets every late system on the Team screen in minute one (design)
- **Where:** Team, fresh save. With four level 1 creatures and nothing earned the screen shows five "Assist +" buttons,
  "Badge: None", "Upgrades", the latent strip, five team tabs with "+ New", "Skill Lv 0 of 2", "Evolve needs: level 12 +
  Hogger's Trophy Paw + 500 gold" and the awakening summary. Every panel opens to nothing: the assist picker lists the four
  team members, all greyed; the badge picker four greyed "Choose" buttons under one line "Dungeon clears unlock them" and no
  word on which clear; Upgrades offers "Limit break: cap 20 + 0, Cinder Shard x5 + 1,000 gold" to a level 1 with 0 gold; the
  latent panel shows thirteen greyed icons with no names and no empty-state line. The shop opens before the first run with
  23 rows that all read "You have 0" at 0 Candles.
- **Hints:** in the first ten minutes (three runs, every screen) exactly one hint box appeared ("Slot 5 is your Helper",
  after the first run when Hogger arrived). Assists, badges, upgrades, latents and Candles have no first-time hint; the
  Candle balance tooltip is the only place the economy is explained. The battle side introduces itself well (the drag
  tutorial, "Next:" on Home, the token line on the second run's Results).
- **Shots:** `fresh/b01-team-fresh.png`, `fresh/b07-badge-picker-fresh.png`, `fresh/b08-assist-picker-fresh.png`,
  `fresh/b09-upgrades-fresh.png`, `fresh/b10-latents-fresh.png`, `fresh/c02-shop-fresh.png`, `fresh/f01-tutorial-open.png`.
- **Suggestion:** gate each system behind its first unlock and introduce it then with the existing one-time hint: assists
  after the first recruit outside the team, badges after the first Cleared medal (and name the dungeon on each locked
  row), Upgrades once a material is held, the latent strip once a token drops (one dropped on the second run,
  `fresh/elw2-results.png`).

### 3. The assist picker is the whole collection, team members included (design)
- **Where:** `UI/Data/TeamConfig.lua` `D.assistOptions`: every entry of `D.collection("rarity","all")`, so 57 rows on a late
  save, four visible at a time, sorted by rarity, the five team members greyed among them. The host's own row comes first
  ("Hogger the Dread, Dread Maul, Choose" greyed), which reads as a broken option. No filter, no search, and the current
  assist (Timber Wolf) is not on the first page, so a player cannot see what is equipped without closing the picker.
- **Shots:** `team/t09-assist-picker.png`, `fresh/b08-assist-picker-fresh.png`.
- **Suggestion:** hide ineligible rows (or group them last), pin the current assist to the top marked "In use", reuse the
  colour filter from the collection grid, and on a fresh save say "Recruit a creature outside the team first."

### 4. The latent panel is thirteen unlabeled icons (design)
- **Where:** Team, latent panel (`UI/Screens/TeamLatents.lua`). "Your tokens" is a 7x2 grid of icons with a count in the
  corner and names only on hover; the slots row above is the same. Latents have a `short` field ("HP", "Beast") that the
  panel does not use.
- **Shots:** `team/t08-latent-panel.png`, `team-064/t08-latent-panel.png`, `fresh/b10-latents-fresh.png`.
- **Suggestion:** the short label under each token, the three kinds in three labelled rows (Stat, Resist, Killer), and an
  empty state "No tokens yet. They drop on return trips to a cleared dungeon."

### 5. The Candles breakdown reads "1 medal 1" (polish)
- **Where:** `UI/Data/Economy.lua` `candleSources`, level 2: `"1 medal " .. sum`. The very first Results reads "+6 Candles:
  first clear 3, 1 medal 1, first win today 2"; Westfall "+5 Candles: first clear 3, 2 medals 2"; Heroic "+5 Candles:
  1 medal 1, Heroic win 2, first win today 2".
- **Shots:** `fresh/tut-results.png`, `fresh/west-results.png`, `shadowfang/sfk-results.png`.
- **Suggestion:** "medal +1", "2 medals +2", with the same "+" on the other parts.

### 6. Results has room for four news lines and drops the rest silently (polish)
- **Where:** `UI/Screens/Results/Screen.lua`: `f.news` has 4 lines; materials come after the trophy and unlock lines, the
  token and Heroic lines only `if #news < #self.news` (the comments say they are meant to go first), and
  `newsCount = math.min(#news, #self.news)` with no "and N more".
- **Reach:** the run in `results/` was *forced* (items staged on a first clear: staff, two unlocks, two materials, two tokens;
  only the first four shown, `results.log` "items 5"). A first clear never drops items (`Game.lua:627`, `materialEligible`), so
  that exact screen cannot happen as played. Materials and tokens roll once per cleared floor at 20% each
  (`Game.rollMaterial`, `rollLatent`), so a six-floor return trip can roll three distinct materials and a token, and in the
  Proving Grounds the rank line makes five. A few percent of such runs; when it happens the only sign of the lost lines is the
  Team panel's token count.
- **Shots:** `results/r12-results-end.png`, `results-064/r12-results-end.png`; the normal case `fresh/elw2-results.png`.
- **Suggestion:** fold items into one line ("Materials: Grave Dust, Cinder Shard. Tokens: Latent HP, Latent Undead Killer")
  and add "and N more" with a tooltip when it still does not fit.

### 7. Two materials on the Upgrades panel with no word about why (polish)
- **Where:** Upgrades panel. The header reads "Wildheart Seed: 40" (the creature's colour, for limit break) and every plus
  row "1 Cinder Shard + 350 gold" (plus points take any colour and name the one held most, `Progression.plusCost`). Nothing
  on the panel says plus points take any colour, so the Nature creature appears to be charged a Fire material by mistake.
- **Shot:** `team/t07-upgrades-panel.png`.
- **Suggestion:** "1 material, any colour (Cinder Shard first) + 350 gold", or the note under the "Plus points" heading.

### 8. One badge, four names (polish)
- **Where:** the Team header button "Badge: Charge", the picker "Vanguard's Badge", its text "+1 Skill Boost", the team tab
  letter "S". The same pattern the last review found for materials.
- **Shots:** `team/t01-team-leader-everything.png`, (button and the "1S" tab), `team/t10-badge-picker.png`.
- **Suggestion:** the button carries the badge's name ("Vanguard's Badge" or "Vanguard"), the tab letter its first letter.

### 9. The Team header's awakening summary is two chips and "+9" (polish)
- **Where:** Team header, `f.awaken` beside the totals. With a full team the row "HP 4,562 RCV 425 Move 6.5 s" leaves room
  for two or three 16 px chips and "+9", which says nothing at a glance; by the code (`AwakeningChips.lua`, "More
  awakenings") the rest is in the "+9" chip's tooltip only.
- **Shots:** `team/t01-team-leader-everything.png`, `team-064/t01-team-leader-everything.png`.
- **Suggestion:** move the summary under the leader line (there is a free row above the detail) or let the totals text
  carry the team-awakenings tooltip.

### 10. Train is the one upgrade the core allows during a run (design)
- **Where:** `carry.log`, section C: with a run saved, `Latent.add`, `Latent.remove`, `Game.evolve`, `setAssist`,
  `setTeamBadge`, `limitBreak`, `addPlus`, `copyTeam` and `setTeamSlot` all refuse ("inRun" / "runInProgress");
  `Game.train` succeeds and the collection level moves while the run keeps its snapshot. Verified on the core only; the
  Team-screen click in `resist/` landed on a creature already at its cap, so what the screen says afterwards is unchecked.
- **Suggestion:** refuse Train in a run with the same reason text, or say on the button that the saved run keeps its levels.

### 11. Small things
- Results lists latent tokens that were lost to the cap: `Game.finishRun` drops a token past `Latent.TOKEN_MAX` (999) but
  still lists it; `carry.log` F: "Latent tokens: Latent HP, Latent HP" while the count stays 999. Unreachable at 999; noted so
  a lower cap does not inherit it (bug-low).
- The Team detail's three icon rows (awakening chips top right, latent strip under the portrait, assist marker on the slot
  card) have no labels and sit in three corners at 16 to 18 px (`team/t01-team-leader-everything.png`).
- At 0.64 a killer hit with a follow-up reads "KILLER 4196 (+74)" with the "(+74)" drawn over the number and the tag
  (`shadowfang-064/sfk-m02-callout-KILLER.png`); at 1.0 the same hit reads clean (`shadowfang/sfk-m00-callout-KILLER.png`).
- The forced Results shows "MVP Hogger the Dread dealt 4 damage (31% of the team's)"; the MVP line could hide itself under a
  floor (`results-064/r12-results-end.png`).

## What held up (state carry, from `carry.log`, `resist.log` and the drives)
- Bind resists fire in play: with Resist Bind plus two Latent Bind Resist, 4 of 8 nets were resisted (the "Resisted" text seen
  and the card left unbound); under an Awoken Bind the awakening is off (`resist_bind=nil`) but the latents still count and
  1 of 8 was resisted. The label is small and grey over the helper card (`resist/normal-resisted.png`, caught mid fade-in).
- `/reload`: latents, plus points (a saved 99 is clamped to 30 on load and the panel shows 30), limit break, both assists and
  the badge all come back; a run reloaded mid-floor keeps its 7x6 board, HP, badge, the leader's latents and plus and the
  inherited skill (`wide-064/w10-after-reload.png`).
- Evolution keeps latents, plus and an assist on the host; a donor that evolves keeps its socket and the host inherits the
  evolved skill (named for the new form, cooldown recalculated); a branch choice keeps latents and the host's socket.
- Continue after a defeat keeps the 7x6 board, the badge HP and the assist (`wide-064/w12-after-continue.png`).
- A Scramble that swaps the 7x6 leader out leaves the board 7x6 for the rest of the run (the right call mid-floor) and
  recalculates max HP for the new leader with the badge still applied.
- Awoken Bind turns off awakenings but not latents (killers kept counting), the inherited skill stays usable, and the chip
  and HP tooltip say what is off and for how long (`shadowfang/s32-awoken-bound.png`, `s33-bound-hp-tip.png`).
- The KILLER tag is legible at both scales; "4 Orbs!" was seen by text once (0.64). The 7x6 board at 0.64 is draggable and
  legible (`wide-064/w05-mid-drag.png`).
- Heroic start from the card's Normal/Heroic switch, Results after a Heroic win with two unlocks and two recruits
  (`shadowfang/sfk-results.png`), the long name "Shadowfang Moonwalker" everywhere it appears at both scales.
- #52 fixes seen in place: Candles on Results with their sources, "Material:" labels, the Restricted verdict naming the
  offenders, plus points capped at 30, the evolved form's "no further form" Evolve tooltip.
