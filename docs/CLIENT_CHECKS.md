# Checks that need the real WoW Forever client

Nothing here has been verified in the client except the items marked `[x]` (those were checked offline, with their evidence). The user has not granted
access to the running client; everything else was verified only offline (Lua tests, the Fengari emulator, Blizzard UI source, CASC data, the
installed addons). Tick an item when it is seen working, and note anything that does not.

## First five minutes
1. Install: `tools/install.sh "<WoW>/_forever_/Interface/AddOns"` (`--dry-run` previews). A brand-new addon folder may not load on `/reload`, so restart the client fully, then log in.
2. Type `/pp`, pick a squad and play Elwynn Forest's first floor (the tutorial floor).
3. Type `/pp check`. It runs for a few seconds; wait for the chat line saying it is safe to `/reload`. `/pp check sound` also asks each sound whether it would play
   (short clips are audible, so use it with sound on).
4. Type `/reload`. This writes the report to disk.
5. Send `<WoW>\_forever_\WTF\Account\<account>\SavedVariables\PuzzlesPeons.lua`, plus any BugSack errors. `PuzzlesPeonsDB.selfCheck` in that file holds the full report.

`/pp check` (`UI/SelfCheck.lua`) covers, with raw values stored: the build, the APIs the addon needs, UI and window scale and the board cell size in physical pixels,
every texture file the addon references (with a deliberately missing file as a control), every display in `AssetIds.creatures` in a tiny PlayerModel (OnModelLoaded, model file id, which
animations exist), sounds (only with `sound`), font metrics, and memory. Items below say "covered by `/pp check`" where the report answers them.

## Load and persistence
- [ ] The addon appears in the AddOn list (interface 16001) and loads without Lua errors (BugSack/BugGrabber are installed). Version metadata: `C_AddOns.GetAddOnMetadata("PuzzlesPeons", "Version")` returns the version (a nil legacy `GetAddOnMetadata` is fine).
- [ ] Does a brand-new addon folder load after `/reload`, or does it need a full restart?
- [ ] `/pp` and `/peons` toggle the window and the AddOnCompartment entry opens it. `/pp` is not already registered by another installed addon (`/peons` works regardless).
- [ ] Choose a starter, start Elwynn, make 2 moves, `/reload`: the run resumes on the same board, HP and countdowns.
- [ ] Win a run, `/reload` on the results screen: rewards are not granted twice.
- [ ] Log out and back in: the collection, team, gold and settings persist.
- [ ] After moving the window and `/reload`, the position comes from `db.window` only; deleting `db.window` recentres it. (`/pp reset window` does the same from the game.)
- [ ] Settings > AddOns > Puzzles & Peons renders, and its "Open" button raises the window above `SettingsPanel` (both HIGH strata and toplevel).
- [ ] With EllesmereUI (installed) enabled: the window renders unskinned, tooltips and Esc still work, no errors.

## Input
- [ ] Dragging an orb tracks the cursor exactly at UI scale 0.64 and 1.0, and with the window scaled 0.7 and 1.4. (`/pp check` reports the scale and cell size.)
- [ ] Fast flicks across the board do not skip cells or produce invalid paths.
- [ ] Releasing the mouse outside the window ends the move (OnMouseUp, or the `IsMouseButtonDown` fallback).
- [ ] Esc while dragging after a swap: the window hides and, after `/pp`, the turn counter is +1 (the move resolved). Esc before any swap: turn and board unchanged. Also with the left button still held.
- [ ] Entering combat mid-drag: the window hides, the board is restored, and keyboard and mouse input return to the game.
- [ ] Combat hide while a tooltip from the window is showing: no `ADDON_ACTION_BLOCKED`, and no "Interface action failed because of an AddOn" when opening Blizzard panels later in the session.
- [ ] The mouse wheel over the window, the board included, does not zoom the camera, and the scroll lists (collection, contract picker, dungeon list and its "N more" tabs) still scroll.
- [ ] Battle and shell tooltips dock beside the window (ANCHOR_NONE plus SetPoint), flip near the right screen edge, and clamp at the bottom.
- [ ] Minimum window scale: a board cell is at least 36 physical px at the real UI scale, and a saved smaller scale is raised on open.
- [ ] #115: with a borrowed helper in slot 6, make a move, click the helper's READY card, then drag at once and again after it settles: both moves count.
  If the board ever ignores a press, press it two or three more times and wait a few seconds before closing anything (the input watchdog usually gives
  input back within a press or 2 s; a frame over the board that takes the mouse is only recorded). Then `/pp check` and `/reload`.
  `PuzzlesPeonsDB.inputWatch` names the stuck state (`what`), the view flags (`state`), the last action and event types, and for `noPress` the frame under the cursor.
- [ ] #115, the stale hiding flag (2026-12-03): play a few runs as usual (combat, Esc, Alt+Z, zoning, the map). Then look at `PuzzlesPeonsDB.inputWatch.healed`.
  If it is there, the screen cleared a stale flag itself (`hiding:shown`, `hiding:present` or `staleOnHide`), and its `trail` lists the screen's last shows and
  hides, newest first (`<GetTime> <what> f<frame shown> c<parent shown> w<window shown> p<UIParent shown> <hide reason>`). Send that record: it narrows down
  the client path the emulator cannot reproduce. A `staleOnHide` on every ordinary close would mean the client reports `IsVisible()` true inside OnHide; then
  the guard in `Battle._onFrameHide` must go.
- [ ] `GLOBAL_MOUSE_DOWN` fires in this client, and before or after the pressed frame's OnMouseDown (the emulator fires it first; the watchdog's `noPress` check needs it).
- [ ] The contract picker draws over the nav and under its confirm dialog, and the wheel scrolls it over its rows. The dungeon list's "N more" tab chevrons rotate correctly and sit above the contract panel and modals.

## Visuals and models
- [ ] Custom orb TGAs render with alpha, with the right orientation and size (covered by `/pp check` textures; our TGAs match the format of 2,758 working TGAs in installed addons: type 2, 32 bpp, 8-bit alpha).
- [ ] PlayerModel `SetDisplayInfo` renders each creature in `Content/AssetIds.lua` with sensible camera framing (covered by `/pp check` models). Offline evidence: the installed Forever addon Curator uses the same PlayerModel calls.
- [ ] `SetAnimation` ids (Stand, Attack, Wound, Death, SpellCast) play on murloc, kobold, gnoll, Defias, VanCleef and whelp models (`/pp check` lists `HasAnimation`).
- [ ] Model load failures fall back to portraits.
- [ ] The Defias Watchman elite's model (`defias_watchman`) and the supply icons (INV_Potion_50/32/95/26/20) render (`/pp check` probes them).
- [ ] The worgen models (displays 729, 657, 11179) look right. The Keep's ghosts are HD humans whose ghostly look comes from a server aura: check whether they render as plain humans and, if so, prefer the banshee display (9534).
- [ ] A phased (Shadow Port) enemy's model ghosts through `SetModelAlpha`.
- [ ] Blackfathom Deeps and Gnomeregan models (`docs/research/assets.md`, "Blackfathom Deeps and Gnomeregan additions"). Look hardest at:
  - Viscous Fallout: the reference display is a green water-elemental mesh, not a slime. Check that it reads as radiation ooze.
  - Murkshallow Snapclaw: the reference display is a lobstrok (a lobster-like crab), not `creature/crab`.
  - The HD humanoids, which take their look from customization data: Twilight Acolyte (dwarf), Twilight Aquamancer (orc female),
    Twilight Lord Kelris (orc male), Leper Gnome and Dark Iron Agent. Check they are dressed, not bare default characters.
  - The shared meshes: the sea turtle (Aku'mai Fisher, Ghamoo-ra), the siren (Sea Witch, Tide Priestess, Lady Sarevess) and the
    spider tank (Mechano-Tank, Electrocutioner 6000). Check that the display scale tells them apart.
  - Aku'mai (hydra), Thermaplugg (gnome pounder) and Crowd Pummeler 9-60 (gnome bot) in the 130 px enemy column: framing and scale.
- [ ] The water overlay and its turn count on flooded cells, and the fuse number on bomb orbs, are readable over the real orb art.
- [ ] The fonts and texture paths used by Theme and Widgets exist, with no green "missing texture" boxes. The Heroic medal icon (`Achievement_Dungeon_GloryoftheHero`) renders. Inline `|T...:13:13|t` icons render in dungeon rows, state, legend and supplies lines.
- [ ] Combo-shield and absorb plates stay legible over real 3D models, and the countdown badge highlight on tutorial hint 3 is visible. The Heroic colour is readable on the red Deadmines card.
- [ ] `FontString:SetFont` after inheriting a font object keeps its colour and shadow (`Theme.FloorFont`). Battle text is at least 11 px.

## UI polish pass (2026-11-21)
- [ ] Battle header: the floor pips after "Floor 2/4" are visible (cleared gold, current bright and larger, the boss floor red).
- [ ] Enemy intents read as two rows ("Void Slam" over "522 dmg"): the newline in `SetText` splits the rows, and the lethal intent's lighter red with THICKOUTLINE is readable on every stage tint.
- [ ] The targeted enemy's gold frame is visible around its whole column, and it goes when that enemy dies.
- [ ] Team cards: the READY ribbon, the "Bound 2" ribbon, the footer ("Lead Lv22") and the dim empty helper slot read well, and nothing overlaps the countdown badge.
- [ ] The player HP bar keeps its fill and "738 / 1642" visible with status chips on both sides (narrowed bar), and the dark plates above it (heal, damage, Veiled) are readable.
- [ ] Combo labels stay in their own spots during a cascade, the "N Combos" total leaves when the turn ends, and several hits on one enemy show as one counting number.
- [ ] Tooltips that are taller than the space below them move up and end inside the screen (this relies on `GameTooltip:GetHeight()` being right just after `Show()`).
- [ ] Home: the "N more" tabs in the header row clear the Supplies button with the client's font widths, and the list opens on the Next goal's dungeon.
- [ ] Team screen: the five colour filter orbs and "Sort: Rarity" sit right of "Collection (N)", and card levels ("Lv 23") are not covered by the skill pips.
- [ ] Results: each team row shows "+N XP" while its bar fills, then "x / y XP" or "Level up!".

## Awakenings (#5)
- [ ] The awakening icons (16 px on Team, 18 px on Home) are readable at the smallest window scale, the copy count in the corner (NumberFontNormal) is legible over the icon,
  and the orb awakening icons (the Fire, Frost, Nature, Holy, Shadow and Heal spell icons) are told apart from one another. No new API: `SetColorTexture` and `NumberFontNormal` were already in use.
- [ ] Team header: "HP n  RCV n  Move n s" plus the icons fit between "Team" and the gold with five-figure gold (the emulator leaves 2 icons and a "+N" there).
- [ ] A creature tooltip with four or five awakenings still fits on screen at 1366x768 (W.Tooltip moves a tall one up).

## Locked orbs and Poison orbs (#18, #19)
- [ ] Dragging an orb toward a locked orb stops it at the lock's edge and the swaps stop with it; going round the lock works; the held orb never rides over a padlock. Feel at the 6 s move time.
- [ ] A press on a locked orb shakes it, picks up nothing and starts no timer.
- [ ] A drag that heads diagonally into a lock slides along the free side (a sideways swap that starts the timer) instead of freezing; check it feels like sliding along the board edge and not like a surprise swap.
- [ ] `lock.tga` (steel ring plus padlock on the orb's lower right) and `poison.tga` (dark gem, neon drop) read at 64 px next to Nature green and Blight olive. Both are drawn textures (`tools/art/make_orbs.py`), not client art.
- [ ] The padlock drops in and the steel flash plays when an enemy locks orbs; a matched locked orb loses it as it pops. "-N POISON" over the HP bar is readable and not mistaken for an enemy hit.
- [ ] The lock and Poison hints and the intent lines ("Chains of Justice: locks 4 orbs", "Poison Flask: 3 Poison orbs") fit with the client font.

## Board hazard layers (#20 to #25)
- [ ] Overlays stack as intended: water below clouds below tape below spinners below the start ring, with sparkles and the held orb on top. The board frame's children use distinct frame levels (8, 9, 10, 11, 13, effects 12), so the draw order should not depend on creation order; check a taped cell inside a cloud and a start ring inside a cloud.

## 7x6 board (#47, #48)
- [ ] A 7x6 run (lead with the Gnome Surveyor or Kobold Trailblazer, both contract targets) fits the window: the board is 371 x 318 with 53 px orbs, flush with the bottom edge, no part of it under the window border. At UI scale 1.0 the window can shrink to 70% and the cells stay clickable; at UI scale 0.64 the window cannot go under 100% and a cell is about 34 screen px.
- [ ] Dragging across the whole width and down the whole height of the 7x6 board is as easy as on 6x5 (the hysteresis is 6 px at this size); every overlay (tape, clouds, covers, dimming, spinners, water, bombs, sparkles, padlocks, the start ring) sits on its cell and reads at 53 px, including the numbers.
- [ ] Switching between a 7x6 run and a 6x5 run (Home, new run) shows the right board each time with no leftover frame, and the window floor goes back up and down with it.

## Dimmed orbs (#24)
- [ ] A dimmed orb (darkened, the number at its foot) reads as "out of play" next to normal orbs and the number stays legible on every orb colour. The Tormented Spirit's "Numbing Chill: dims 4 orbs, 2 turns" fits its intent line.

## Tape (#22)
- [ ] The crossed strips leave the orb under them readable at 64 px, and the count in the corner is legible on every orb colour. A drag toward taped cells stops at them like at a lock; a press on a taped orb shakes it and picks nothing up.

## Clouds (#21)
- [ ] The cloud tiles join into one cloud without visible seams at the client's scale, hide the orb colours under them fully, and the one number stays readable. An orb dragged across a cloud is drawn normally above it.

## Hidden orbs (#20)
- [ ] The cover (a dark gem with a question mark) is clearly "an orb I cannot read" next to the real ones at 64 px; a covered orb in the hand shows no colour, ghost or enemy arrows. The cover pop-reveal when matched reads well.

## Spinners (#23)
- [ ] Holding an orb across a spinner flips the orb on the spinner (and the held orb, if it enters one) one colour per swap with no visible lag at the fastest drag speed; the ring and the count stay legible. What is on screen when you let go is what the move resolves from.

## Fixed start (#25)
- [ ] The gold ring on the marked orb is easy to find on every orb colour and its pulse is not distracting; a press on another orb gives a clear, short refusal ("Start from the glow") without starting the timer.

## Sound
- [ ] SoundKit and FileDataID sounds play, and are silent when sound is off (`/pp check sound`).
- [ ] `PlaySoundFile` exists and plays. It is confirmed only by installed addons, not by the API docs; SoundKit sounds still play without it (`/pp check sound`).
- [ ] The combo chime rises across combos, and enemy attacks use creature voices, never raid-warning or ready-check sounds.
- [ ] The Blackfathom and Gnomeregan enemies use family sounds (naga, sea turtle, hydra, trogg, gnome, gnome pounder for the machines, slime for
  Viscous Fallout; `SOUND_PREFIX` in `UI/Screens/Battle.lua`). None was auditioned: check that each one suits its enemy and is not too loud.
- [ ] Five combat pulls with the window open give one chat line in total and no open or close sounds.

## Text fit (needs the real font)
- [ ] Read `/pp check`'s **fonts** line. The emulator assumes width 184.6, line 12, wrapped 36 px / 3 lines. Different client numbers
      mean the emulator's text metrics (em size, kerning, line height) need recalibrating; see docs/EMULATOR.md, "Text metrics".
- [x] The middle dot renders: BiSpector and Blackthornes_Farmer, installed on this client, ship it in tooltip text (checked offline 2026-11-20). The lint allows only ASCII plus that dot in player text.
- [ ] Team's leader and helper lines with "Affects: ...", the Train line, the Home contract panel and the Results camp line fit.
- [ ] The dungeon card state line beside Start, the one-row Next line, a defeat tip of 3+ lines, and the Home header (Supplies button, two slots, six-digit gold) fit.
- [ ] Team tabs (Team screen and Home title row) are readable and clickable, their leader icons render, and the Restricted medal tooltip's "Team N qualifies" line fits.
- [ ] "Normal" and "Heroic" fit their 41 px halves of the card switch, and "The Deadmines" fits beside it (about 5% headroom in the emulator).
- [ ] Creature Book (#36): the four nav labels fit their 90 px buttons; in the detail panel the two stat lines, the "In your collection as ..." line,
      the places line ("Drops in Westfall (20%) and The Deadmines (12%).") and the two-line evolution line fit; an unknown card's "???" sits centred
      and its dark question-mark tile does not read as a creature; a seen card's dimmed icon (alpha 0.55) still reads as the creature.

## Session fit and performance
- [ ] With the window hidden, the addon's CPU is about 0 (`C_AddOnProfiler` or the AddOn performance panel). With the Battle screen open, the tutorial finished and no input, it is also about 0 (the emulator shows 0 OnUpdate frames). A parked tutorial pointer uses about 0 CPU, loops three times and wakes when the cursor enters the board.
- [ ] During a cascade, frame time stays smooth.
- [ ] Memory: `collectgarbage("count")` before and after 10 runs and 20 Menu/Continue switches (PlayerModel uses `SetKeepModelOnHide(true)`). `/pp check` reports memory once; the emulator cannot measure growth.
- [ ] Combat auto-hide prints one line and does not reopen unless that setting is on. A thrown error inside a tween or animation tick reports once (BugSack) and does not repeat every frame.

## Emulator assumptions to confirm (behaviour the emulator chose without client proof)
- [ ] `/run print(1/0, 0/0, string.format('%.1f', 1/0))` prints what the emulator assumes (`inf`, `nan`); stock 5.1 on Windows would print `1.#INF`.
- [ ] On mouse release the order is OnMouseUp then OnClick, with no OnClick after a drag started. The emulator's drag threshold is about 3 px.
- [ ] After `StopMovingOrSizing`, `GetPoint()` returns a single anchor chosen by screen third, with relativeTo nil. The window position save depends on this.
- [ ] A plain Frame gets no mouse input from OnMouseDown or OnEnter scripts without `EnableMouse(true)`.
- [ ] Animation groups pause while their owner is hidden, and an Alpha animation replaces the region's alpha.
- [ ] A frame's OnShow and OnHide fire before its children's.
- [ ] Inside a frame's OnHide, `IsVisible()` returns false, also when a parent (the window, UIParent) is what hid (`Battle._onFrameHide` relies on it, #115).

## Candles (earned from ordinary play, #42)
None of the detection can be proven offline: every event and API is in this client's generated docs (`python -I tools/qa/api_audit/audit.py`), the
three client strings are in its GlobalStrings, and the emulator fires the documented payloads. `/pp check` has a **candles** category that stores the
server time, the reset times, the GUID, the three strings and this session's counters (`Earn.stats`): play a few minutes first, then run it.
- [ ] Kill a few creatures that give experience: the meter in the balance tooltip rises 2 points a kill (`/pp candles` prints it), and `/pp check`
      shows `kills`, `xpLines` and `paired` rising together. A grey kill adds a kill but no pair.
- [ ] `PARTY_KILL` fires for the player's own kills while solo, and the experience line arrives within 1.5 s of it (if `paired` stays behind `kills`
      on green and yellow creatures, the window is too short or the event does not fire solo).
- [ ] With rested experience and in a group the line still matches (the suffix after "experience." differs). On a non-English client the patterns
      come from `COMBATLOG_XPGAIN_FIRSTPERSON`, `ERR_ZONE_EXPLORED` and `ERR_ZONE_EXPLORED_XP` (stored by `/pp check`).
- [ ] At the level cap there is no experience line, so kills pay nothing there (a known gap, DESIGN.md "Candles"). Confirm that is what happens.
- [ ] Turn in a quest: +25 points once. Level up: +40. Walk into an undiscovered area: +10. `/reload` and none of them pays again.
- [ ] Kill a dungeon boss: one toast and +1 Candle although both `ENCOUNTER_END` and `BOSS_KILL` fire. `UnitLevel("boss1")` at `ENCOUNTER_START`
      gives the boss's level (a boss ten or more levels under the player must pay nothing; an unknown level pays).
- [ ] `secret` in `Earn.stats` stays 0 in the open world. If it rises in instances or in combat, note which payload was secret: a secret
      experience line is counted as a kill line, any other secret value drops that event.
- [ ] `C_DateAndTime.GetSecondsUntilWeeklyReset` and `GetSecondsUntilDailyReset` return sensible numbers at login (0 or nonsense is ignored and the
      fixed UTC resets are used). Dungeon bosses stop paying at 20 in a week and pay again after the reset.
- [ ] A battleground that ends pays 1 Candle once (`PVP_MATCH_COMPLETE`, `IsInInstance()` type `"pvp"`), also after a `/reload` on the scoreboard.
- [ ] The toast: readable at the top of the screen with the window closed (60 units from the top, between the top-centre widgets and the red error
      text), beside the window when it is open, never during combat, never while a move resolves, and it takes no clicks. The coin sound is not too
      loud for something that can play while questing; "Candle toasts" in Settings turns both off.
- [ ] The title bar: the balance and its meter line are readable on the red bar, the tooltip lists the recent earnings, and on the battle screen
      the number clears the Menu button.
- [ ] A second character on the account: its quests pay, and the weekly caps in the tooltip are the same ones the first character used up.

## The Candle shop (#45)
No new WoW API (frames, font strings, textures and the existing button and list widgets), so the API audit has nothing new to confirm.
- [ ] Recruit: the Draw and Shop tabs sit right of the "Recruit" heading and do not touch it; the tab in use is lit.
- [ ] Shop: both headings and all ten rows fit without scrolling; each row's second line ("You have 3. 240 gold under Supplies.") ends before the price button
      with the client's font; the material icons (the orb spell icons) and the potion icons render.
- [ ] A price button that is off shows its reason in the tooltip (not enough Candles, a full bag). Buying plays the coin sound once and the "You have" count rises.
- [ ] Buy the material a creature at its evolve level needs: the "!" badge appears on the Team nav button at once, and Team offers the evolution.
- [ ] `/reload` after a purchase: the item or the supplies are there and the Candles were spent once.
- Emulator evidence: scenario `shop` in `tools/qa/scenarios.mjs`, screenshots from `tools/qa/shots_shop.mjs`.

## Recruit draws and continues (#43, #44)
No new WoW API: both features use frames, font strings, textures and `C_Timer` the addon already used, so the API audit has nothing new to confirm.
- [ ] The nav strip's five buttons (Dungeons, Team, Recruit, Book, Settings) fit their 70 px with the client's font, and the Team badge still sits on its corner.
- [ ] Recruit: the pool list scrolls with the wheel over its rows, every rate is readable, "Owned" does not touch the rate, and the Draw button's reason shows
      in its tooltip when the Candles are short. A click on the Candle balance in the title bar opens the screen (and does nothing during a battle).
- [ ] A draw: the reveal's card pops in without a flash of the full-size card, a click anywhere skips it, and "Draw again" cannot be hit by the skip click.
      `/reload` right after a draw: the creature is in the collection and the Candles were spent once.
- [ ] The continue offer sits over the board without covering the team cards or the HP bar, its two lines of small print fit, and the orbs under its
      shade take no clicks. Esc, combat hide and `/reload` bring the offer back. Continue fills the HP bar and removes the Bound ribbons and debuff chips.
- [ ] Results after a continued run: "Continued once" fits on the recap line with the other figures, and a missed Swift reads "N turns or fewer and no continue".
- Emulator evidence: scenarios `recruit` and `continue` in `tools/qa/scenarios.mjs`, screenshots from `tools/qa/shots_spend.mjs`.

## API audit
`python -I tools/qa/api_audit/audit.py` checks the addon's API use offline against the Forever docs and loaded UI source; its open items are folded into the groups above
(`PlaySoundFile`, `C_AddOns.GetAddOnMetadata`). Add any new API the addon starts using to that audit and to the relevant group here.

## Enemy hit rules (#10, #11, #12)

- In Heroic Elwynn, confirm Hogger's Resolve chip and plate show above 50%, and a lethal hit from above
  half leaves 1 HP with Resolve!; a second hit kills. Confirm gravity and strikes follow the same rule.
- In Heroic Westfall, confirm Watchman's "Void >= 3000" and Foe Reaper's "Heals from hits of 3,000+" plates and intent
  text fit at minimum scale. Check VOID and green ABSORBED cues, including damage numbers disabled.
- Confirm the plates disappear when their timers expire, and closing/reopening or reloading during
  presentation restores committed HP and statuses. Check defeat advice names the correct rule.
- Emulator evidence: `shots_enemy_rules.mjs` captures each forced intent, plate and hit cue through real
  clicks and drags. These checks use existing frame/font/model APIs; no new API needs an audit entry.

## Team enemy effects (#13-16)

- Heroic Rhahk'Zor: Skill Drain raises cooldown badges, including READY and bound cards. Check the badge pop.
- Heroic Gilnid: Scramble moves portraits and leader skill for two moves; helper stays. Bind the replacement,
  reload during playback, clear a floor, then confirm exactly one restoration and correct HP/RCV totals.
- Heroic VanCleef and Rethilgore: check ATK/RCV penalty chips, percentage and countdown beside HP.
- Heroic Silverlaine: Shadow Shift changes main borders and held-Shadow highlights, preserves sub markers,
  then restores colours after one move, including across reload/floor changes.
- Skip each action's presentation and compare the final cards, chips and cooldowns with uninterrupted play.
  Defeat after a swap should name the correct damage MVP. No new WoW APIs were introduced.

## Cave-in (Deadmines Heroic)

- The rubble on the top row and left column reuses the water overlay and its turn count. Check that the ten buried cells read as covered over the real orb art, and that the count (2, then 1) is legible on each of them.
- The intent line "Cave-in: buries the top row and left column, 2 turns" (long) and "Cave-in: top and left, 2 turns" (short) fit the enemy column at minimum scale, next to a Rising Tide and a Flash Flood line.
- Emulator evidence: the `cavein` scenario in `scenarios.mjs` and `shots_cavein.mjs` (forced intent, real drags, buried row with no match, dry line, recede). No new API is used, so no audit entry.
## Active effects: board change, rows and columns, haste, extra combos, no skyfall (#27, #28)

- Give a team the five new creatures (Harvest Reaper, Kobold Gemcutter, Tidewall Elemental, Master Tinker, Wailing Banshee) and use each active from its card. Confirm the
  board change and the row and column creation play the conversion animation, the board on screen equals the committed board, and Master Tinker's haste drops the
  other cards' cooldown badges and flashes them.
- Confirm Dead Calm shows a "+2" chip and a "Calm sky" chip on the team HP bar at minimum UI scale without cutting off, the banner says "+2 from skill" on the next move,
  and /reload mid-effect restores both chips. These use existing frame, texture and font APIs; no new API needs an audit entry.
- Emulator evidence: scenario `activefx` in `tools/qa/scenarios.mjs` and `tools/qa/shots_active_fx.mjs`.
The audit looks for the client's UI extract beside the repo (`../bispector/_scratch/extract/interface`); from a git worktree set `PP_UI_EXTRACT` to that folder.
## Contract leaders (#30-31)

- Inspect all eight new contract recruits on Team: generated leader text, distinct icons and model identity.
- Make a row, connected match, cross and L; check the Leader multiplier against the attack that lands.
- Check both HP leaders just above, exactly at and just below half HP, including a multi-hit enemy action.
- Match three combos with Prowler and observe FOLLOW-UP after member hits; skip/reload must preserve HP.
- Match without Heal with Murloc Minor Oracle; confirm flat healing before enemy actions and no poison cure.
- No new WoW API was introduced. Emulator images use model placeholders and cannot verify client meshes.


## Material evolutions (#35)

- In Team, inspect a level-12 Timber Wolf with a Wildheart Seed and 600 gold. Evolve must show
  Elder Wolf and Winter Wolf, their retained-level stats, and cap/skill tooltips on Choose.
  Cancel, reopen, choose either form, cancel the cost confirmation, then confirm. Costs must
  be spent once and the selected form must survive reload. Check all three branch pickers.
- Verify four-star forms display all stars, and long names and evolution requirements fit.
- On return trips after a normal first clear, confirm floor materials appear in victory items,
  survive reload, and are lost on defeat or abandonment. First-clear runs must not roll them.
- Forms reuse their base models and portraits. The extractor verified all 36 pairs against
  local CASC build 1.60.1.71037 using cached 1.60.1.70959 display tables. Check those displays
  in the 70959 client too. Distinct evolved skins and portraits remain an art follow-up.
- No new WoW APIs. Emulator screenshots cover the picker, confirmation and evolved detail;
  they do not prove client model or font fidelity.


## Evolution art and skill comparison (#50)

- Run `/pp check`. The models category must include all 36 form keys with `evolution=true`
  and `mapping=true`, successful model loads and the expected display ids below. Texture
  rows' `evolutions` lists must cover all 36 keys and report successful portrait loads.
  Keep the missing-model and missing-texture controls in the report for comparison.
- Check Team and Book on full and minimal animation settings. Full must use the new model;
  minimal and failed model loads must use its new portrait. Check Results team icons too.
- Check all three branch pickers at minimum scale and scale 1.0. Both options must show
  active effects, skill-adjusted cooldown and leader effects without hovering. Verify the
  family HP difference (x1.1 versus x1.15), Choose tooltips, cancel and confirmation.
- Inspect the larger displays for clipping and camera distance, especially the black drake,
  the white crystal Rime Elemental and the pounder. For HD humanoids, check the outfit as
  well as the mesh. Server-side auras are not part of the selected displays.
- Current evidence uses exact layout-matched CDI/CMD tables from local build 1.60.1.71037.
  31 unique referenced skin payloads are in the client root but not cached locally; the
  evidence labels those explicitly. In-client streaming and skin appearance still need
  this check. All selected model and icon payloads were decoded and hashed locally.
- No unchanged-display fallbacks. Ore Hauler, Ember Miner, Blazing Elemental, Surging
  Elemental and Harvest Reaper keep the base skin on a larger display; the other 31 change mesh, skin or outfit.

| Form key | Display | Icon filename |
|---|---:|---|
| `black_whelp_ascended` | 6374 | `inv_misc_head_dragon_01` |
| `defias_bandit_ascended` | 2314 | `ability_rogue_ambush` |
| `defias_pillager_ascended` | 4420 | `spell_fire_fire` |
| `earth_elemental_ascended` | 12164 | `spell_nature_earthelemental_totem` |
| `edwin_vancleef_ascended` | 2342 | `ability_rogue_slicedice` |
| `electrocutioner_6000_ascended` | 6891 | `spell_nature_chainlightning` |
| `ember_miner` | 2153 | `spell_fire_flare` |
| `fire_elemental_ascended` | 5488 | `spell_fire_elemental_totem` |
| `forsaken_gravedigger_ascended` | 7117 | `spell_shadow_raisedead` |
| `gelihast_ascended` | 5286 | `inv_spear_04` |
| `ghamoo_ra_ascended` | 7046 | `inv_shield_06` |
| `gnome_tinker_ascended` | 7006 | `inv_misc_gear_06` |
| `harvest_golem_ascended` | 379 | `inv_misc_gear_04` |
| `hogger_ascended` | 603 | `inv_misc_monsterclaw_03` |
| `human_peasant_ascended` | 2441 | `inv_helmet_03` |
| `human_peasant_marshal` | 1859 | `inv_misc_bell_01` |
| `kobold_laborer_ascended` | 511 | `inv_crate_03` |
| `kobold_miner_ascended` | 10911 | `inv_pick_03` |
| `kobold_tunneler_ascended` | 371 | `inv_misc_shovel_02` |
| `kobold_vermin_ascended` | 774 | `inv_misc_candle_02` |
| `leper_gnome_ascended` | 6920 | `spell_nature_nullifydisease` |
| `mekgineer_thermaplugg_ascended` | 117630 | `inv_gizmo_07` |
| `murloc_coastrunner_ascended` | 478 | `inv_murloc2bronze` |
| `murloc_forager_ascended` | 3617 | `spell_nature_resistnature` |
| `murloc_oracle_ascended` | 4920 | `spell_frost_frostnova` |
| `rhahkzor_ascended` | 11584 | `inv_mace_09` |
| `rime_elemental` | 13174 | `spell_frost_icestorm` |
| `riverpaw_brute_ascended` | 10793 | `inv_mace_07` |
| `riverpaw_mystic_ascended` | 494 | `spell_nature_stoneskintotem` |
| `shadowfang_darksoul_ascended` | 574 | `spell_shadow_chilltouch` |
| `shadowfang_moonwalker_ascended` | 1098 | `ability_mount_whitedirewolf` |
| `timber_wolf_ascended` | 2352 | `spell_nature_spiritwolf` |
| `tormented_spirit_ascended` | 10698 | `spell_shadow_possession` |
| `twilight_acolyte_ascended` | 2894 | `spell_shadow_twilight` |
| `water_elemental_ascended` | 5489 | `spell_frost_summonwaterelemental_2` |
| `winter_wolf` | 801 | `inv_misc_pelt_wolf_01` |
| `young_forest_bear_ascended` | 707 | `ability_racial_bearform` |
## Enhanced orbs and the actives enhance / attribute change (#8, #29)

- `/pp check` must list `Media\Orbs\plus` as loaded (new texture file; existing texture APIs only). Look at the sparkle on every orb colour,
  Holy gold in particular, and on a locked orb next to its padlock, at minimum and maximum UI scale.
- Use Gnome Jewelcrafter's Brilliant Cut: sparkles pop onto every Holy orb. Drag an enhanced orb through the board and match it: the sparkle
  rides with the orb, the combo label says "+N enhanced", and the card numbers land on the committed attack. /reload keeps the sparkles.
- Use Twilight Flamecaller's Kindle the Ranks: every card border turns Fire for 2 moves, then goes back; the team HP tooltip lists the slots.
- No new WoW API. Emulator evidence: scenario `enhanced` in `tools/qa/scenarios.mjs` and `tools/qa/shots_enhanced.mjs`.

## Guild helpers (#39): needs two characters in one guild, both with the addon

New API class: `C_ChatInfo.RegisterAddonMessagePrefix`, `C_ChatInfo.SendAddonMessage`, `C_ChatInfo.IsAddonMessagePrefixRegistered`,
`C_ChatInfo.InChatMessagingLockdown`, `UnitFullName`, `issecretvalue` and the `CHAT_MSG_ADDON` event (all in the Forever API docs;
`python -I tools/qa/api_audit/audit.py` lists them as "generated docs"; the installed Curator addon uses the same calls on GUILD).
`/pp check` reports whether the prefix `PzlPeons` is registered after login, the last `SendAddonMessage` result and its name,
how many messages went out and came in, and the drop reasons. It sends nothing itself.

- [ ] `/pp check` on both characters: the prefix is registered (`isRegistered = true`); `registerResult` is 0 on a fresh login. After a `/reload`, note whether it is 0 or 1 (DuplicatePrefix); the addon treats both as fine.
- [ ] About 6 seconds after login, with the other character online in the guild, open Home: the slot-5 card reads "Guild (1)" and the Guild helpers panel lists the other character's shared creature (their team leader by default) with their name as the game writes it. Note how the name arrives ("First Surname", "First-Surname" or with a realm): the panel should show "First Surname" either way.
- [ ] `/pp check` afterwards: `lastSendResult` is 0 and `received` >= 1 on both sides. A character not in a guild should see `lastSendResult = 10` and the panel's foot say so.
- [ ] Our own guild message echoes back: the drop reasons in `/pp check` show `self` >= 1 on each character, and nobody is listed under their own name.
- [ ] Borrow the other character's helper, start a run: slot 5 shows it with "Help", its tooltip ends with "Borrowed from <name>", the run plays, `/reload` keeps it, and the results title reads "helper from <name>". The owner's creature gained no XP on either client; your own slot-5 creature shows under Camp.
- [ ] "Share next" on one character: within about 10 seconds the other character's list shows the new creature. Then, with no chosen share (the leader is shared), change the leader on the Team screen: the other list follows too.
- [ ] Leave both characters idle for 35 minutes: each still lists the other (the share is re-sent every 10 minutes; a helper is forgotten 30 minutes after its last record).
- [ ] Enter combat (a training dummy) and click "Share next": nothing is sent until combat ends, then it goes out (`sent` in `/pp check` grows by one after the fight).
- [ ] The throttle: "Ask again" right after login, then watch `/pp check`'s `lastSendResult` over a minute. Results 3 or 8 mean the client throttled us; the addon retries once a second up to five times. Record the real rate if you can provoke it (the emulator assumes a burst of 10, then one per second).
- [ ] An instance that locks chat messaging (`InChatMessagingLockdown`): the panel's foot says chat is locked down and nothing errors.
- [ ] Oversized or garbage messages from another addon on our prefix cannot be produced in the client without a second test addon; the emulator (`tools/qa/scenarios.mjs helpers`) covers them. If BugSack shows anything from `HelperNet.lua` or `Helpers.lua`, send the trace.
- [ ] Text fit with the real font: the panel's "from <name>" line with a 28-character name, "You share: <creature> Lv N, your leader", the status line "Sharing with the guild as <First Surname>." the results title "Your team, helper from <name>" and, on a lost run, "Half XP, helper from <name>".

Emulator assumptions to confirm (added to the list above): the client echoes a player's own GUILD addon message back to them; `CHAT_MSG_ADDON` delivers the sender as a plain string that `issecretvalue` reports as not secret; the throttle numbers.


## Friend helpers (#61)

- [ ] On two characters with the addon, add each other as WoW character friends and test outside a guild after login.
      Open Helpers, use Ask again, and verify both characters exchange records. In `/pp check`, verify the readable
      WoW friends count, the `FRIENDLIST_UPDATE` event, and `lastWhisperResultName = "Success"` after the exchange.
      Verify the exact name spelling delivered by `CHAT_MSG_ADDON`, including characters with surnames.
- [ ] Repeat with Puzzles friends only. Open Friends from an empty picker, enter a name, and remove it after a successful
      exchange. A character absent from both lists should get no whisper or reply. Try entering combat between
      requesting and sending, and confirm the queue resumes after combat.
- [ ] With a known friend offline, reload and borrow their cached helper. Check its age and confirm it sorts below a live
      friend and above a guildmate. Bring the offline friend back online and verify their new record replaces the cached one.
- [ ] Try a connected-realm friend and a character on an unconnected realm. Verify the name and realm that the client
      accepts, the delivered sender string, and the reported result when the whisper is refused. Check that a same-first-name
      character with a different realm or surname never receives the request.
- [ ] On a player, party member and raid member, use the right-click Add as Puzzles friend action outside combat.
      Verify the saved character address and check for blocked or tainted stock menu actions. In combat, verify the add
      action is absent. The Friends panel name box is also available.
- [ ] Check the picker and Friends panel at UI scale 0.64 and 1.0. Try a long Name-Realm, Enter to add, the Remove button,
      Back and Escape with the name field focused. Check that the window and the WoW chat input keep their expected focus.

## Evolution identities (#51)

- Open all three Choose a form pickers at scale 1.0 and the minimum scale. Both active and
  leader descriptions must differ, and Deep Miner's Kobold HP must appear once as x1.32.
  Confirm each choice and verify its skill name in Team, Book and the battle-card tooltip.
- Check Rally the Pack's Beast buff/Nature orbs versus Winter's Guard's shield/conversion;
  Deep Seam's Blight conversion, Fire orbs and healing versus Candle Line's bottom Fire row; and Surging
  Tide's conversion/spawns versus Icebound Wall's delay and first Frost column. Skip and
  reload must end on the committed board and statuses without charging the skill again.
- Use Dread Maul, Brotherhood Ambush, Quarry Breaker, Warlord's Command and Overlord's Orders.
  Verify their strike, buff, delay, orb and cooldown cues; the haste must leave the user and
  any other haste skill uncharged. Check the compact skill text for clipping in Team and Book.
- All art and WoW APIs are unchanged; the existing #50 model/icon checks still apply.


## Limit break and plus points (#32, #33)

- On Team, open Upgrades below the selected creature's portrait. Check the shorter model framing,
  both cap unlock costs, the cancel/confirm flow, and all three point buttons at minimum and normal
  scale. Tooltips and blocked clicks must explain level gates, missing essence/gold, maximums and
  the run lock. Ensure the incoming awakening controls still fit their detail panel.
- After unlocking +5, buy a level with Train and earn run/camp XP above the rarity cap. Compare the
  displayed gain with quarter-rate growth. Unlock the second block at its cap and stop at +10.
- Add HP, ATK and RCV points. Verify +12 and +297 labels on Team, Book, battle and Results cards,
  without covering rarity stars, skill pips, cooldowns or team markers. During battle damage previews
  the plus badge hides, then returns. Stats must include each flat bonus once before leaders and
  awakening stat effects. Repeat with an evolved creature and after a branch evolution.
- Reload with partial XP, unlocked capacity and stat points; resume a run and verify its saved stats.
  Repeat-floor essence drops must still use the existing material award, without changing normal
  recruit rolls. #45's shop should merge the five canonical material rows and grant via the shared
  material function. No new client APIs or assets; run the existing /pp check as a regression check.


## Assists and badges (#9, #37)

- At minimum and normal scale, select each slot and open its Assists picker (one button since #110), and the badge picker. Check Choose buttons stay
  inside the panel, disabled rows name the member/duplicate/empty-slot conflict, and scrolling reaches
  the last owned creature. Verify the two-row collection scrolls and A markers remain distinct from
  leader/helper and plus labels. Check all five saved teams with badge letters and the Clear control.
- Assign an off-team creature and verify "Using <skill> from <creature>" in Team and the battle
  tooltip. The active uses the donor's skill level plus 2 cooldown, its stat effects use the host,
  and HP/ATK/RCV, leader and awakenings still belong to the host. Use, skip and reload the inherited
  skill. Verify full recharge, bind, haste and skill-delay behavior through the existing active path.
- Remove/change the assist, swap hosts, empty a slot, copy and clear teams. A donor can be used on a
  different saved team but cannot also join or assist a second slot on the same team. Borrow a guild
  helper: slot 5 gets no assist, and the saved own-helper assignment returns when using your helper.
  Restricted body/attribute/family rules ignore donors; No healers checks the equipped active.
- Clear Elwynn, Westfall, Deadmines and Shadowfang normally. Check each badge unlock, switching and
  removal. Compare preview and battle HP/RCV, +1 s move time, and the Skill Boost badge combined with
  awakenings and an inherited skill. Starting cooldown stays at least 1; floors/continue/reload must
  not grant starting charge again. Check HP/RCV badge totals after a leader swap and continue.
- Reload every choice and refuse edits during a run. Run the existing /pp check as a regression check;
  no new WoW APIs or asset ids were introduced. Emulator screenshots do not prove client rendering.

## Integration rule corrections (#52, core)

- Temporarily change a restricted attribute both into and out of the forbidden colour before
  victory. Medal eligibility and the offender list must still use the original attribute.
- Win Proving Grounds after continuing and healing to full. HP-left points must be zero;
  after the presentation binding, the parts line must say `(continued)`.
- Try a row/column active on a fully covered line, then one with a dry cell. The first leaves
  cooldown and board unchanged; the second works. After the presentation binding, verify the
  water/rubble refusal text. Clear a floor as flood/rubble expires: the cover must disappear
  before the next floor, while a surviving bomb keeps its fuse.
- Use an own-team colour active, continue, reload, then let its turns expire. It must survive
  continue and restore the original colour on expiry. An enemy colour change must clear.
- Convert enhanced orbs to Blight, Poison and bombs. No enhancement remains; locks remain.
- Add a plus point with only a different-colour material. Check the largest stack loses one,
  ties follow material order, and each stat stops at 30. Limit breaks still use their colour.
- Draw a full-skill duplicate. Check the reveal and inventory grant one matching material,
  with no duplicate gold. A normal dungeon duplicate still grants gold.
- After the continue-warning view binding, compare teams averaging exactly three and just
  under three levels below normal and Heroic recommendations. Check helper levels count and
  assists do not. Verify the one-line warning fits at minimum scale.
- Run `/pp check` as a regression check. These corrections add no WoW APIs or asset ids.

## Integration review, presentation (#52)

Nothing here uses a new WoW API. In the client, look at:

- Heroic Westfall floor 4 on a save that has not seen Poison orbs: "Ambush!" and "Damage Void" play over the Watchman
  first, and the Poison hint appears after they fade, not over them.
- Heroic Deadmines: after Skill Drain the delayed cooldowns are red and the card tooltip says "Delayed"; after Scramble
  the HP row says "Leader swapped" with the new max HP, and the HP bar has a "Swapped" chip.
- Heroic Shadowfang floor 3: the "As Shadow 1" chip shows the Shadow orb art at chip size (a TGA drawn 13 px high).
- The Weaken chip (sword), the Wither chip and the Veil chip are three different icons.
- Heroic Foe Reaper: the plate "Heals from hits of 3,000+" fits its frame above "Absorbs Fire".
- A flooded cell with a locked orb: the turn count is lower left and the padlock lower right, neither covering the other.
- A first clear's Results: the Candles line fits on one line under gold and XP, and three medal chips all show gold.
- The Upgrades panel: the row of five material icons (inline textures in a font string) lines up with its numbers.
- The gold tooltip and the Candle tooltip wrap the materials line inside the tooltip.
- The Book page of a form not taken: "Branch not taken. Yours became ..." fits its line for the longest name
  (Surging Elemental).

## Shapes, resists, killers, Awoken Bind and latents (#6, #7, #17, #34)

- [ ] A drag that makes exactly 4 orbs of a Two-Pronged creature's colour: "4 Orbs!" under the combo label, a separate single-target hit.
      A full row with a Row awakening ("Row!"), an L of Heal orbs with L-Shape Heal ("L Heal!", "Unbind -1" over the HP bar), a 3x3 box with
      Void Piercer against Heroic Defias Watchman's Damage Void ("Void Piercer!", the hit tagged PIERCE and landing).
- [ ] A Killer creature against its family: the hit number tagged KILLER, readable over the enemy model.
- [ ] Resist Bind against a bind: "Resisted" above the card, the card not bound; a team resist: "Resisted" over the HP bar.
- [ ] Heroic Shadowfang, Arugal's floor: "Awoken Bind" as he appears, the red chip "Awakenings off 2" with a greyed (desaturated) icon, the move
      timer without Extend Time; a 5+ Heal combo makes it "Awoken Bind -1"; /reload mid-floor keeps the chip.
- [ ] Team screen: the latent strip under the portrait (squares do not overlap the portrait or Upgrades), its tooltip, the latent panel (slots, tokens
      greyed at 0, a killer filling two squares), add and remove, the refusal during a run; Recruit > Shop lists the seven latent rows under Upgrades.
- No new WoW API: textures, SetDesaturated and SetTexCoord are already used elsewhere.

## Awakening unlocks (#54)

- [ ] A new starter on the Team screen: the three awakening chips are dimmed with a small padlock on their upper right, readable at UI scale 0.64;
      the creature tooltip heading reads "Awakenings (0/3)". With an Idol of Awakening, Upgrades opens on the Awaken row (the hydra figurine
      icon shows in Recruit > Shop under Upgrades), Awaken lights one chip at a time, and the row reads "(max)" at the end. A won run lists the
      idols on Results, and a duplicate's "Awakened: <name> 2/3" line fits its news line. No new WoW API (textures, SetDesaturated, SetAlpha).

## Start over
- [ ] Settings, "Your game": Start over asks twice ("Start over from scratch?", then "Delete everything?"); either "Keep my game" changes nothing.
- [ ] After "Delete and start over" the starter screen opens, the settings and the window position are unchanged, and after a /reload
  the game is still new. A quest or boss already paid before starting over pays no Candles again.

## Gizzik's Prize-o-Matic (#55, Recruit > Draw)

- [ ] The machine matches the approved drafts at UI scale 1.0 and 0.64: no seam between `body` and `body_low` (also while it shakes), the
      lights and sign glow add light (ADD) rather than paint black boxes, the pile stays inside the glass while it turns, and mid-pull the knob
      stays inside the panel. The quip strip's text is readable at 0.64.
- [ ] Texture `SetRotation` turns the crank arm, the dial needle, the pile and the capsule halves about their centres (clockwise for a negative angle),
      and the arm's shadow follows the arm.
- [ ] Dragging the knob down follows the cursor at UI scale 0.64 and 1.0 and with the window scaled 0.7 and 1.4; letting go early springs back;
      releasing outside the window still ends the drag (the `IsMouseButtonDown` fallback). A click on the knob and on Turn both pull.
- [ ] Mid-show: Esc, the close button, entering combat and `/reload` each leave the last frame waiting when Recruit opens again, and the Candle
      balance dropped by 5 once.
- [ ] The creature's model steps out on the stage floor and roars (BattleRoar or EmoteRoar, else an attack); the frame is hidden before the pop. A
      creature without a model shows the portrait in its ring, centred on the rays.
- [ ] On a watched show (full animation), a creature that has a model shows the model, not the portrait: the model is set at the start of the show
      while its frame is still hidden, and `UI/Models.lua` falls back to the portrait if no model file has reported in after 1.5 s. If the client
      only loads a model once its frame shows, the fallback fires here; then set the creature at the pop instead.
- [ ] None of these was listened to yet: the lever `sounds.leverMetal` (565308, `g_levermetalcustom0.ogg`), the machine `UI_BONUS_LOOT_ROLL_START` (31579),
      the capsule landing `UI_BONUS_LOOT_ROLL_END` (31581), the pop `sounds.beholderEggBurst` (805108, `fx_beholderegg_burst01.ogg`) and the 3-star fanfare
      `UI_LEGENDARY_LOOT_TOAST` (63971). Each should be short, not a loop, and sound like its moment; `/pp check sound` plays them. If one is wrong, drop its
      id from `Content/AssetIds.lua` and the fallback (tab click, coin, gem, quest complete, epic loot toast) plays instead.
- No new WoW API: textures with blend modes and rotation, RegisterForClicks, GetCursorPosition, IsMouseButtonDown, PlayerModel and HasAnimation are
  already used elsewhere.

## Creature lore pass (models and portraits)

The displays below come from each Classic NPC and resolve in this build's tables (`tools/extract/verified-assets.json`,
`tools/extract/evolution-assets.json`). The emulator draws only a placeholder for a model, so none of them has been seen yet.
- [ ] Team and Book cards, battle stage and the Prize-o-Matic show for each: Harvest Watcher (378, grey golem), Harvest Reaper (379, the brown golem
      a size up from the Harvest Golem's 367), Murloc Tidecaller (5293, no longer Old Murk-Eye's grey 5243), Wailing Banshee (8782, a larger banshee than
      the Tormented Spirit's 9534).
- [ ] The three HD player-mesh displays render dressed, not as a bare body: Forsaken Gravedigger (Undertaker Mordo, 1582, Undead male, outfit 142),
      Grave Warden (Deathguard Elite, 7117, outfit 4811) and Twilight Adept (Twilight Loreseeker, 2894, dwarf, outfit 1199). If one shows unclothed or
      the wrong race, put back its old display (1200 zombie, 137 ghoul, 11824) in `Content/AssetIds.lua` or `tools/extract/evolution_art.json`.
- [ ] The Harvest Watcher still plays the harvest golem sounds (its asset key is now `harvest_watcher`; `UI/Screens/Battle.lua` matches "harvest").
- [ ] New portraits read at card size: Prowler `Ability_Tracking`, Murloc Warrior `Ability_Warrior_Cleave`, Shadowfang Ragetooth
      `INV_Misc_MonsterClaw_02`, Crowd Pummeler 9-60 `INV_Gizmo_01` (recruit and enemy).

## A team of six (#62)

- [ ] Battle at UI scale 1.0 and 0.64: six 62 px cards fit the strip with the helper's card after the wider gap; the cooldown badge, READY pill,
      Bound ribbon, damage preview and "Lead Lv25" / "Help Lv25" footers stay inside their cards. A team with an empty own slot keeps the
      helper in the right-hand place and dims the empty one; the card bounce, hit projectiles and skill flashes start from the card where it
      stands (they read `baseX`).
- [ ] Home and Team at both scales: six cards on one row, the helper's set apart, its caption ("+ Helper", "Guild (N)", "Helpers", "Borrowed", "Helper") whole; Home's
      awakening chips still fit right of the helper card. The Team screen's helper card opens the Dungeons screen with the helper list.
- [ ] An old save (v8) loads: slot 5 shows as a plain member with its assist, the helper hint appears once, and a run saved mid-dungeon by the
      old build finishes with its slot-5 helper's leader skill.
- [ ] The adventurers change at UTC midnight and not on `/reload` (`time()` is the only clock read; Home stamps the day on every refresh).
- No new WoW API: `time()` is already used (draws, the run seed).

## The turn count (#58)

- [ ] A 7+ combo move at UI scale 0.64 and 1.0: the combo labels grow and redden, each pops a gold ring, the cards hop and
      count up, "N Combos!" drops in from large, the white flash and shake play once, the Leader and Helper stamps land
      over the two cards (the helper's stays inside the window), the cards race twice, and each enemy shows one number
      counting up. The stamp is a frame scaled from 2.4 to 1 (`SetScale` each frame), as the floating numbers already do.
- [ ] A click during the count skips to the end with no stamp, flash or card number left, and the board takes the next drag.
- No new sound and no new WoW API: the combo chime ladder is unchanged, and the ring is `Media/Orbs/ring`.

## Walking between floors and the boss alert (#59)

- [ ] Clearing a floor at UI scale 0.64 and 1.0: the stage scrolls left (the far layer slower than the floor), the cards
      bob, "Floor N / M" slides through, the next enemies step in. Nothing scrolls past the stage's edges: the layers are the
      stage frame's own textures placed partly outside it, so this relies on `SetClipsChildren` clipping the frame's own
      regions as well as its children (earlier uses only needed child frames clipped). If the layers spill over the header
      or the cards, put them on a child frame of the stage.
- [ ] Before Deadmines floor 3 (Rhahk'zor): the stage dims, the stripe bands run in opposite directions with their words
      clipped to the band (a FontString on a child frame of a clipping frame), WARNING pulses three times, "Rhahk'zor
      approaches" shows, the boss steps in with a shake, then BOSS and the Aggro voice.
- [ ] The alarm is `ALARM_CLOCK_WARNING_3` (12889, already verified and played by the move timer at 3 s left); listen that
      three plays 0.87 s apart read as an alarm and do not overlap the boss's Aggro voice. `/pp check sound` plays it.
- [ ] `Media/Orbs/hazard.tga` (64 x 32, generated by `tools/art/make_orbs.py hazard`) tiles without a seam.
- [ ] Minimal animation: a short scroll and a brief red flash with WARNING, no stripes.
- [ ] Esc or `/reload` during the walk or the alert: the window comes back on the committed floor with nothing left over.

## Stage scenery (#60, drawn by #59's walk)

The drafts were made in the emulator, which has no 3D models: every enemy there is the portrait fallback.

- [ ] Every dungeon's layers (Elwynn, Westfall, Deadmines, Shadowfang, Blackfathom, Gnomeregan, Proving Grounds) load from
      `Media\Stage` (TGA, no extension in the path) and tile with no seam at UI scale 1.0 and 0.64, also while they scroll
      (bilinear filtering at a tile edge shows no line).
- [ ] A second run in one session opens on floor 1's landmark (the abbey, the windmill, the moonlit window, the temple arch, the
      cogs, the royal box), not mid-tile where the last run's walks left the scenery.
- [ ] Readability over the brightest spots: green nature numbers over Gnomeregan's ooze and vents, frost numbers over
      Blackfathom's glowing water and Shadowfang's moonlight, gold holy numbers over Westfall's sunset and the arena braziers.
- [ ] Real enemy models stand on the track (feet near y = 122 of the stage), not floating over it or sunk into the plank walk; a big
      boss (Rhahk'Zor) still fits under the banners.
- [ ] Names, hit numbers (gold holy and WEAK! numbers over a lantern), HP bars, intents and chips stay readable over the art.

## Stages inside dungeons (#64)

The emulator draws every enemy as its portrait, and only some client icons exist there.

- [ ] The new displays render and frame like their neighbours: Goldtooth (2299), Defias Thug (5035), Murloc Lurker (983),
      Harvest Watcher (378), Old Murk-Eye (5243), Mine Spider (368), Sneed's Shredder (1269), Captain Greenskin (7113),
      Cookie (1305), Razorclaw the Butcher (524), Shadowfang Wolfguard (203), Odo the Blindwatcher (522), Fenrus the Devourer
      (2352), Slavering Worg (11421), Lupine Horror (2446), Aku'mai Snapjaw (5026), Old Serra'kis (1816), Mechanized Sentry
      (6978). The HD humanoids are unchecked in the client: Mr. Smite (2026, tauren), Deathsworn Captain (3224), Wailing
      Guardsman (3226) and Tormented Officer (3225); if one shows a bare or broken model, fall back to its icon.
- [ ] The new enemy icons draw (every path is in the client's listfile, but none is in the emulator's art): for example
      INV_Jewelry_Necklace_04 (Goldtooth), Achievement_GoblinHead (Captain Greenskin), INV_Misc_Fish_Turtle_02 (Aku'mai Snapjaw).
- [ ] `Media/Orbs/tick.tga` (32 x 32, `tools/art/make_orbs.py tick`) draws green and crisp on a stage row's badge.
- [ ] Home at UI scale 0.64 and 1.0: the "Stage 2/4" chip sits at the start of the card's info line and the line beside it
      is not cut; clicking it covers the dungeon list with the stage list; the mouse wheel over it does not scroll the
      cards; the "N more" tabs hide while it is open; the chevron points down on a card and up on the list.
- [ ] A stage run: the battle header reads "Westfall: Jangolode Mine" (or the stage alone when that is too wide), the
      floor pips mark the stage's boss floor, and the boss alert names the stage's boss. The result title and the "Next
      stage open" line fit.

## Adventurer Rank (#65)

- [ ] At UI scales 0.64 and 1.0, verify the rank bar sits beside Candles even with a five-digit balance. Hover the bar
      to read the next milestone and Rested reserve.
- [ ] Log out for at least 8 hours and reopen Home. The bar shows blue. Finish a run with XP and check the creature
      XP and Rank EXP in the Results tooltip. An immediate `/reload` keeps the reserve and the committed award.
- [ ] Check the rank-up news on a crowded first clear. At Rank 20 pack three supplies and use the third in battle.
      At Rank 30 fill all seven saved team tabs and verify Clear, team selection and the Home team strip.
- [ ] Load a pre-Rank veteran save, check the single Welcome back grant in the Candle ledger, then reload and check
      the balance again.

## The progression wave together (#64 stages, #65 rank, #60 stage art)

`tools/qa/shots_wave3.mjs` and scenario `wave3` drew these in the emulator; the client may differ.

- [ ] Home at UI scale 0.64 and 1.0 with a stage list open: the rank bar in the title bar and the stage list do not overlap,
      and the rank tooltip (beside the window in the emulator) is whole and readable.
- [ ] A lead-up stage run (for example Westfall: The Molsen Farm) shows its parent dungeon's painted layers, each at the start of
      its tile on floor 1, and the next stage's run starts back there.
- [ ] A Rested stage first clear that ranks up: Results reads the rank line first and "Next stage open" under it, the first
      clear bonus is in the rank line's tooltip, and the Candle balance went up by the stage's Candle plus the milestone's
      (the Candles line under the totals names both: "+2 Candles: first clear 1, rank 1").
- [ ] An old v9 save with cleared dungeons: one "Welcome back" grant, the cleared dungeons' stages open with no tick and "First
      clear: 1 Candle", and no Candles or Rank EXP from the back-fill itself. Winning one of those stages the first time pays its
      Candle (the balance goes up by 1), shows no "Next stage open", and gives the tick; a second win pays nothing.

## Ragefire Chasm and the Stockade (#69)

`tools/qa/shots_dungeons69.mjs`, `tools/qa/shots_stage.mjs` and scenario `dungeons69` drew these in the emulator, where every
enemy is its portrait. Every display below was read from the local CASC by `tools/extract/build_assets.py`.

- [ ] The five new meshes render, animate and frame like their neighbours (a mesh no verified display used before): the
      Earthborer (11010, worm.m2, scale 0.5), Bazzalan (2007, satyr.m2), Taragaman the Hungerer (7970, felguard.m2, scale 1.5),
      Targorr the Dread (517, orcmalewarriorlight.m2) and Hamhock (3250, ogremage.m2). If one is missing, too small or floats,
      fall back to its icon.
- [ ] The new displays on known meshes frame like their neighbours: Ragefire Trogg (11609), Ragefire Shaman (11610), Oggleflint
      (11611) and the Molten Elemental (2075). The HD humanoids are unchecked in the client, like every HD humanoid so far: the
      Searing Blade Cultist (11434), Enforcer (11430) and Warlock (11438), Jergosh the Invoker (11429), the Twilight Invoker
      (2890, a Twilight Elementalist), Kam Deepfury (825) and Bruegal Ironknuckle (2142) on dwarfmale_hd, and the Defias
      Prisoner, Convict, Inmate, Captive and Insurgent (2148, 2145, 2146, 2144, 2147), Dextren Ward (2149) and Bazil Thredd
      (1621) on humanmale_hd. A bare or broken model falls back to its icon.
- [ ] The two painted stages draw in the battle window at UI scale 0.64 and 1.0: Ragefire's lava fall and the Stockade's open
      cell door at the start of floor 1, three layers with no shade, and hit numbers (fire over the lava, shadow over the cells)
      still readable over the brightest spots.
- [ ] The Stockade: the prisoners' Cell Door preemptive shows padlocks on floor 1; a clearing move with locks left plays
      "The cells open" and the padlocks come off before the walk; the next floor's doors lock new orbs. The first-floor hint
      fits its box.
- [ ] Home: the Ragefire card sits under Westfall and the Stockade card under Blackfathom Deeps, with their stage chips
      ("Stage 1/3", "Stage 1/4") and lists; the Stockade card says "Best with an evolved leader". The two Heroic faces (Searing
      Frenzy, The Riot) fit their text.
- [ ] An old save that cleared Westfall (and Blackfathom) loads with Ragefire Chasm (and the Stockade) open at its first stage,
      no Candles or Rank EXP from the inserted dungeons, and every dungeon it had open still open. Its first clears pay their
      Candles. (The same load may pay the Feats welcome (#68) for milestones it already reached: one alert, outside the caps.)

## Wailing Caverns (#76)

`tools/qa/shots_wailing76.mjs`, scenario `wailing76` and `tools/art/stage_drafts.py wailing_caverns` drew these in the
emulator, where every model is its portrait. Every display below was read from the local CASC by
`tools/extract/build_assets.py`; every model file was there, so nothing was substituted.

- [ ] The new meshes render, animate and frame like their neighbours (no verified display used them before): raptor
      (Deviate Stalker 1746, Deviate Ravager 1747), crocodile (Deviate Crocolisk 2996), serpent (Deviate Viper 4312, the
      druids' serpent form 4305, Cobrahn Snake Form 4435 at scale 1.5), bogbeast (Deviate Shambler 1084, Verdan the
      Everliving 4256 at scale 4.5), wind serpent (Deviate Dreadfang 3006, Deviate Venomwing 2706), faerie dragon (1267) and
      thunder lizard (Skum 4203). Verdan (scale 4.5) and Mutanus (4088, murloc, scale 4) are the largest scales we ship: they
      must fit their stage slot. A missing, tiny or floating model falls back to its icon.
- [ ] The night elf HD humanoids, unchecked like every HD humanoid: the Druid of the Fang (4211), Lord Cobrahn, Lord Pythas
      and Lord Serpentis (4213 to 4215), Boahn (4212, the Fanglord on Team and in the Book), Naralex (4216), and Lady
      Anacondra (4313), the first night elf female display. The Disciple of Naralex is taurenmale_hd (1941).
- [ ] Serpent Form: a Druid of the Fang below half HP shows "Serpent Form: becomes a serpent, ATK x1.3" with its countdown;
      when it lands the model changes to the serpent in place (no blank frame), and after a /reload it is still a serpent.
- [ ] Naralex's Awakening: on Mutanus's floor the Disciple of Naralex stands at the stage's left edge, facing the enemies
      (PlayerModel facing 0.55; adjust if he faces away), with "Wakes in 6" under him and the same count on the HP bar's
      chip; his tooltip and the one-time hint fit. A move at full HP counts down ("Naralex wakes in 5" over the HP bar), a
      move below half says "The song falters", and the last count shows "Naralex wakes!" and wins the floor.
- [ ] The painted stage at UI scale 0.64 and 1.0: the steaming fissure and the vent mound at the start of floor 1, the
      vines, mushrooms and lake later, three layers with no shade, and green hit numbers still readable on the green rock.
- [ ] Home: the Wailing Caverns card under Shadowfang Keep with "Stage 1/4", "Best with an evolved leader", the Mutanus
      icon and its stage list; the Heroic face (Waking Nightmare) fits its text.
- [ ] An old save that cleared Shadowfang (or has Blackfathom open) loads with Wailing Caverns open at its first stage,
      nothing granted and Blackfathom still open; its first clears pay their 10 Candles.

## The Scarlet Monastery (#85)

`tools/qa/shots_scarlet85.mjs`, scenarios `scarlet85` and `scarlet85Small` and `tools/art/stage_drafts.py scarlet_<wing>` drew
these in the emulator, where every model is its portrait. Every display below was read from the local CASC by
`tools/extract/build_assets.py`; every model file was there, so nothing was substituted.

- [ ] The Scarlet humans are HD humanoids, unchecked like every HD humanoid. Each wears its outfit through its
      ExtendedDisplayInfo (`ext`), so check the tabard, the helm and the weapon, not only the body:
      Scarlet Torturer 2607 (ext 1102), Scarlet Sentry 2520 (996), Interrogator Vishas 2044 (656), Azshir the Sleepless 5534
      (1720, scale 1.2), Scarlet Adept 5726 (984), Scarlet Monk 2603 (1099), Scarlet Gallant 2463 (964), Houndmaster Loksey 2040
      (651), Arcanist Doan 5266 (3481, scale 1.25), Scarlet Trainee 2467 (945), Scarlet Soldier 2522 (998), Scarlet Myrmidon
      2514 (1001), Scarlet Defender 2462 (966), Herod 2041 (652, scale 1.3), Scarlet Centurion 2499 (1002), Scarlet Abbot 2492
      (988), Scarlet Commander Mograine 2042 (654, scale 1.2); the trophy forms Scarlet Cavalier 10336 (7336), Scarlet High
      Clerist 10342 (7340), Scarlet Praetorian 10395 (7388) and Grand Commander Mograine on Grand Crusader Dathrohan's 10545
      (7529). The scourge HD males: Fallen Champion 5230 (3536) and High Inquisitor Fairbanks 2605 (1101).
- [ ] humanfemale_hd is a new mesh (every human we shipped before was male): High Inquisitor Whitemane 2043 (ext 655,
      scale 1.25; also Grand Inquisitor Whitemane), the Scarlet Beastmaster 2497 (1003), Scarlet Chaplain 2501 (987),
      Scarlet Protector 2476 (971), Scarlet Wizard 2525 (981) and Scarlet Champion 2460 (3535). They must frame like the
      male humans in a stage slot.
- [ ] The other new meshes render, animate and frame like their neighbours: ghost (Unfettered Spirit 5430, scale 0.75;
      translucent), shade (Haunting Phantasm 4629) and hyena (Scarlet Tracking Hound 2709, scale 0.85). Bloodmage Thalnos
      (skeletonmage 11396, scale 1.3), Ironspine (skeleton 5231) and the Anguished Dead (zombie 10255) are on meshes we
      ship. A missing, tiny or floating model falls back to its icon.
- [ ] Waiting enemies: on Herod's floor two Scarlet Trainees and on Mograine's floor Whitemane stand ghosted (model alpha
      0.32) with a violet "Waiting / for Herod" or "for Mograine" plate over the HP bar and no countdown badge; a click on
      one says it cannot be targeted. When the boss falls the ghost lifts in place with "Steps in!" and a burst (no blank
      frame, no model reload).
- [ ] Scarlet Resurrection: two moves after Whitemane steps in, "Mograine rises!" plays as a banner and his model comes
      back from its death pose in the same slot (`PlayerModel:SetDead(false)` after a death animation), with his HP bar at
      half. After a /reload mid-fight every enemy is where it was (waiting, stepped in or risen).
- [ ] Scarlet Zeal: the red "Zeal +15%" (or +30%) chip beside a Scarlet enemy's HP bar, its intent numbers already raised,
      and both dropping on the same move an ally falls. The chips fit beside the other status chips on a three-enemy floor.
- [ ] Herod's Whirlwind: "Whirlwind: 3x N dmg, then 4 orbs spin" fits its two intent rows; when it lands the three hits
      and the four spinner rings play.
- [ ] The four painted stages at UI scale 0.64 and 1.0, three layers with no shade: the Graveyard (the monastery's spires
      at night over the graves), the Library (the stacks and arched windows), the Armory (weapon racks and the forge) and
      the Cathedral nave (the stained-glass window, pews and the red runner); hit numbers readable over each.
- [ ] Home: the Graveyard card under Gnomeregan with "Stage 1/3", the four wings in order, each "Best with an evolved
      leader"; the Cathedral's card names both first-clear trophies; each Heroic face fits its text.
- [ ] An old save that cleared Gnomeregan loads with the Graveyard open at its first stage, nothing granted; its first
      clears pay their Candles. A save that has not cleared Gnomeregan sees no Scarlet wing.

## Daily dungeons (#67)

`tools/qa/shots_daily.mjs` and scenarios `daily` and `dailySmall` drew these in the emulator with a pinned server clock; the client
may differ.

- [ ] `C_DateAndTime.GetSecondsUntilDailyReset` and `GetServerTime` agree with the realm's real daily reset: Home's banner shows the
      day's daily (Monday Fire, Tuesday Frost, Wednesday Nature, Thursday Holy, Friday Shadow, Saturday the Vault, Sunday the
      Faire) and its "Nh Nm left" counts to the reset the client itself uses. Before the reset on a weekday morning the previous
      day's daily is still live, by design.
- [ ] Leave Home open across a daily reset: within a minute the banner changes to the next daily without a click, and a Start on
      the old daily's panel says "That daily has left." `C_Timer.After` drives this (Home runs no OnUpdate).
- [ ] A daily run started a minute before the reset can be finished after it and pays (the daily's Candle on its first win).
- [ ] The new enemies' displays at their battle slots: Blazing Imp (imp 4449), Living Ember and Flamewaker Herald (fire elemental
      1405), Searing Whelp (red whelp 9583), Tidal Surger and Frostwave Lord (water elemental 525), Icefin Raider (murloc 617),
      Brinecaller Siren (sea witch 4982), Rumbling Earth and Earthshaker (earth elemental 69), Emerald Whelp (green whelp 621),
      Gale Spirit, Crackling Gale and Skyfury Tempest (air elemental 5187), Scarlet Zealot (the Footman's HD human 4125), Void
      Invader and Void Reaver (voidwalker 1130), Fel Stalker (felhunter 850), Shadow Temptress (succubus 159), Goblin Coinbearer
      (Sneed's goblin 7125), Vault Shredder (shredder 1269), Treasure Goblin (Gilnid's goblin 7124), Darkmoon Carnie (peasant
      308), Whack-a-Gnoll (Riverpaw gnoll 175), Tonk Pilot (gnome 352) and Sayge (gnoll mystic 502). Each is framed and animated
      like the dungeon enemy that shares its mesh.
- [ ] The Treasure Goblin's Vault: its goblins never attack (Counts the Loot, Hides Behind the Loot, Revs Its Saws), and Results
      pays about 800 gold a repeat Lesser run and 2,140 a Greater one.
- [ ] The Darkmoon Faire in the first week of a month pays triple creature XP on Results, and double in any other week.

## Bounty Board and Feats (#68)

`tools/qa/shots_bounties.mjs` and scenario `bountiesFeats` drew these in the emulator with a pinned server clock.

- [ ] Home's Bounties button opens the board: three wanted posters that fit their frames, and the Feats tab scrolls through
      all 23 rows at UI scale 0.64 and 1.0.
- [ ] The board refreshes at the realm's real weekly reset (`C_DateAndTime.GetSecondsUntilWeeklyReset`), with Home or the
      board open.
- [ ] A Feat earned in a battle plays its gold-framed alert after the move, and a veteran's first load shows one alert for all
      the Feats it already had.

## Progression wave 4 together (#67, #68, #69)

`tools/qa/shots_wave4.mjs` drew Home with all three at UI scale 1.0 and 0.64; scenarios `dungeons69` (the Riot's hint) and
`daily` (the Fire Invasion's scenery) check the rest in the emulator.

- [ ] Home with every dungeon open: the rank bar, the daily banner, nine dungeon cards (Ragefire under Westfall, the Stockade
      under Blackfathom) and six nav buttons along the bottom, with nothing overlapping or cut off at UI scale 0.64 and 1.0.
- [ ] The Fire Invasion runs on Ragefire Chasm's painted lava, both tiers.
- [ ] Ragefire's far wall is a little brighter than #69 painted it; hit numbers over the lava fall and the lake stay readable.
- [ ] A player who already saw Shadowfang's Blood Moon hint still gets "Heroic: The Riot." on a first Stockade Heroic.

## Zones, part A (#70)

`tools/qa/shots_zones.mjs` drew Home grouped, a zone's stage list, the Results line and each zone's painted stage at UI scale
1.0 and 0.64; scenario `zones` checks the rest in the emulator.

- [ ] Home after the first Elwynn clear: a Dungeons header and a Zones header, each with its emblem, count, summary,
      Hide/Show button and icon strip, nothing overlapping or cut off at UI scale 0.64 and 1.0. Hide folds the section and
      survives a /reload; a strip icon brings its card back.
- [ ] The zone icons (`Achievement_Zone_LochModan`, `Achievement_Zone_Silverpine_01`, `Achievement_Zone_RedridgeMountains`)
      and the two header emblems (`Achievement_Dungeon_ClassicDungeonMaster`, `INV_Misc_Map_01`) show on the cards and the strip.
- [ ] The 44 zone enemies render and animate. New display rows on meshes we already ship: the Tunnel Rat kobolds, the
      Stonesplinter troggs (troglodyte), the Mo'grosh ogres, the Rot Hide gnolls (gnollmelee, gnollcaster), the Moonrage
      worgen, Mottled Worg (direwolf), Ivar the Foul (ghoul), Bellygrub (boar) and the Redridge gnolls and murlocs. HD
      humanoids: the Dalaran mages and Archmage Ataeric (humanmale_hd) and the nine Blackrock orcs (orcmale_hd); check that
      their outfits load rather than a bare body.
- [ ] Each zone's painted stage (the Stonewrought Dam, Shadowfang Keep over the pines, Lakeshire's bridge) keeps hit numbers
      and intents readable.
- [ ] The battle header of a zone's last stage names its sub-zone ("Stonewatch Keep") when the zone's name does not fit beside it.

## Zones, part B (#70)

`tools/qa/shots_zones.mjs` also draws the Deadmines result that opens Duskwood and the Wetlands, Home with all five zones
open (the Zones header, its five-icon strip and the last zone cards), both painted stages, the Wetlands' last stage and the
Bluegill Oracle in the Book, at UI scale 1.0 and 0.64; scenario `zonesB` plays a stage of each.

- [ ] After the first Deadmines clear, Results reads "New dungeon unlocked: Shadowfang Keep, and 2 zones" and its tooltip
      names Duskwood and the Wetlands; the Zones header then counts 5 and its strip shows five icons without crowding.
- [ ] The zone icons `Achievement_Zone_Duskwood` and `Achievement_Zone_Wetlands_01` show on the cards and the strip.
- [ ] The 15 part B enemies render and animate: the Flesh Eater and Eliza (ghoul), Lupos (direwolf), Fenros and the Nightbane
      (worgen), the Bluegills and Gobbler (murloc). HD humanoids: the Dark Iron saboteurs and Balgaras (dwarfmale_hd) and
      the Dragonmaw (orcmale_hd); check that their outfits load rather than a bare body.
- [ ] Duskwood's painted stage (Raven Hill graves and Darkshire lanterns) and the Wetlands' (the Dun Modr ruins and a
      Dragonmaw camp) keep hit numbers and intents readable.
- [ ] "The Wetlands: Grim Batol Foothills" fits the battle header at UI scale 0.64 (the stage name alone if not).

## The Innkeeper's Ledger and holiday events (#73)

Emulator coverage: scenarios `ledger`, `ledgerSmall`, `events` and `eventsSmall`; `tools/qa/shots_events.mjs` (the ledger's
stamp falling, landing and landed, a day-7 page, both top-row banners, each festival's panel, the Greench's battle and its
Results, at UI scale 1.0 and 0.64).

- [ ] The first open of the window on a new WoW day (after the daily reset) stamps the ledger once, and a `/reload` or a
      relog the same day does not stamp again. Day 7 pays a Candle and its toast reads "Innkeeper's Ledger".
- [ ] The wax seal (`Media\Ledger\seal.tga`) shows with its slight tilt (`Texture:SetRotation`), and its fall, the dust ring
      and the coin sound play; a click anywhere skips, a second click closes.
- [ ] The icons load: `trade_archaeology_theinnkeepersdaughter` (the ledger), the three holiday hearthstones,
      `Achievement_Halloween_Cat_01`, `Achievement_WorldEvent_Merrymaker`, `Achievement_WorldEvent_Lunar`, the Treat Bag,
      the present and `INV_Misc_ElvenCoins`.
- [ ] The event banner's glow and sparks twinkle (looping alpha AnimationGroups on textures) and stop when the banner hides.
- [ ] New meshes render and animate: the Wickerman Guardian (fleshgolem), the snowmen, Mountain and Alterac Yetis and the
      Greench (wendigo skins), Metzen (reindeer), the Feral Mountain Lion (tiger), the moonkin (forceofnature), the Lunar Wisp,
      Omen (nian), the Rattlecage Skeleton and Darkeye Bonecaster (skeletonnaked), Devlin Agamand (skeletonmage), Bayne
      (darkhound). HD humanoids: Elder Stormbrow (dwarfmale_hd) and the Undead Reveler (scourgemale_hd); check their outfits.
- [ ] The Greench's Gift Wrap locks orbs at the start of his floor and in his pattern, like the Stockade's cell doors.
- [ ] Each festival's painted stage keeps hit numbers and intents readable (Hallow's End's fire behind the enemies most).
- [ ] The server date matches the festival dates on a real realm (the daily reset in each region): Hallow's End from Oct 18,
      Winter Veil from Dec 16, the Lunar Festival the day before the lunar new year.
- [ ] The ledger stamps once per day on a realm whose daily reset is not 15:00 UTC. The day comes from the client's reset
      hint (`C_DateAndTime.GetSecondsUntilDailyReset`), else the reset saved with the last stamp (15:00 UTC before the first).
      Wave 6 saves the stamp's time and reset and stamps only 24 hours or more after the last stamp and in a new period on
      today's basis, so a hint that is missing at the first open and present later no longer stamps twice
      (`tests/events_ledger_test.lua`). On the client: log in right after a reset and check `/dump PuzzlesPeonsDB.profile.ledger`
      shows `offset` as the realm's reset (seconds after 00:00 UTC), and a second open that day does not stamp.


## Six more holidays (#94)

Emulator coverage: scenarios `events94` and `events94Small` (each festival's window edges, banner, panel, limited recruit, first
stage on its painted stage, a Brewfest win paying its Candle and gift, and the two overlap days with the +1 badge and the panel
switch); `tools/qa/shots_events94.mjs` (every festival's Home, panel, first stage, boss floor and Results, and both overlaps, at UI
scale 1.0 and 0.64); `tests/events2_test.lua` (the date rules against every announced window, the overlaps for 2024 to 2040, the
Candles and the twists).

- [ ] The server's date and the daily reset put each festival on the same days as the game's own calendar on a real realm:
      Love is in the Air (a Monday for 14 days, the first Monday on or after Feb 3), Noblegarden (the Monday after Easter for a week),
      Children's Week (a Monday for 7 days, the first on or after Apr 27), Midsummer (Jun 21 to Jul 5), Brewfest (Sep 20 to Oct 6) and
      Pilgrim's Bounty (the Sunday before Thanksgiving to the Sunday after). The rules were fitted to retail's announced dates; Classic
      and a hotfixed year can differ by a day or a week. Compare against the in-game calendar (`C_Calendar`) once a year.
- [ ] The icons load: `INV_Holiday_HearthstoneLoveIsInTheAir`, `INV_Holiday_HearthstoneNoblegarden`, `Achievement_WorldEvent_ChildrensWeek`,
      `INV_Holiday_HearthstoneMidsummerFireFestival`, `INV_Holiday_HearthstoneBrewfest`, `INV_Thanksgiving_Turkey`, the gift icons and every
      enemy and action icon in `Content/Events2.lua` (every path is in the client's listfile).
- [ ] New meshes and displays render and animate: the Forsaken apothecaries (scourgemale_hd; Faranell, Renferrel, Lydon, Helbrim,
      Johaan, Cuely), Peddlefeet (cupid), the rabbits (The Evil, Good and Mega Rabbit, Spotted and Cottontail), the chickens (Farm,
      Ancona and Prairie, which stand in for the wild turkeys), the Mechanical Chicken, Squirrel and Dragonling, the Rusty Harvest Golem,
      the Battle Chicken, the Ice Giant (Ahune's stand-in), the Festival Flamekeeper (taurenfemale_hd), the Dark Iron dwarves (dwarfmale_hd,
      Coren Direbrew's stand-in), the Drunken Footpad and the Ram. Check each one's outfit, size and framing in the enemy slot and on the
      card: the rabbits, chickens and squirrel are tiny meshes and may need a larger display scale than the other models.
- [ ] Hummel, Baxter and Frye, Ahune, Coren Direbrew and the turkeys are stand-ins (no display row in this client for them); decide whether
      the stand-ins are acceptable on screen.
- [ ] Each festival's painted stage keeps hit numbers and intents readable at UI scale 1.0 and 0.64 (the Midsummer bonfire and Brewfest's
      amber beams are the brightest).
- [ ] Love is in the Air's Perfume Spray turns Frost orbs into Hearts and Cologne Cloud blights orbs; Brewfest's Hops Haze spins four orbs
      and Keg Toss lands bombs; Midsummer's Ice Block locks orbs and Keeper's Flame turns Frost orbs to Fire; Noblegarden's Egg Hunt hides
      five orbs; Pilgrim's Bounty's Bountiful Table turns Nature orbs into Hearts. Check each plays its board effect and its announcement.
- [ ] With the Lunar Festival and Love is in the Air both live (about 140 days of 2024 to 2040) the banner shows the Lunar Festival with a "+1"
      over its icon, its tooltip names Love is in the Air, and the panel's "Also: ..." button swaps the panel and the banner. Check the
      button's label fits at UI scale 0.64.

## Release and the Commendation Quartermaster (#74), and wave 6

Emulator coverage: scenario `commendations` (single and bulk release with protection and confirmation, a purchase, the
weekly rotation); wave 6's shots of Home with the daily and event banners and the ledger, and Recruit's three tabs at UI
scale 1.0 and 0.64 (`_scratch/wave6-shots`).

- [ ] Release on Team: the confirmation reads the payout in gold and Commendations, a protected copy says why it must stay,
      and Bulk release refuses the whole selection when one copy is protected.
- [ ] The Quartermaster tab fits beside Draw and Shop in the client font, its rows use the shop's layout, and the rotating
      boss changes at Tuesday 15:00 UTC (server time) while the tab is open.
- [ ] A festival recruit (Shrieking Banshee, Metzen, Elder Stormbrow) with a spare copy: the spare releases for 75 gold and
      12 Commendations at level 1, the last copy cannot be released, and the event panel still says "(yours)".
- [ ] With spare copies in the collection, the Book's owned count and the Feats' progress match the number of different
      creatures, and Team's "Collection (N)" counts every copy.

## Kalimdor (#77)

- At UI scales 1.0 and 0.64, open Home after Elwynn. Check Eastern Kingdoms and Kalimdor, locked zone tooltips,
  independent folds across reload and clicks on both continent strips. The Barrens opens when Westfall's main stage clears.
- Load a save with the Stockade cleared or Gnomeregan open. Check that Gnomeregan stays open and Razorfen Kraul starts
  at The Thorn Gate with its first-clear rewards available. Resume a Gnomeregan run saved before the update.
- Check model framing, textures and stand, attack, cast and death animations on the three quilboar meshes, three centaur
  meshes, harpy, scorpid, zhevra, kodo, thunder lizard, raptor, Zalazane and Baron Longshore. Check Agathelos's larger boar
  display and the HD humanoids. Emulator shots show portraits, so check the actual PlayerModel frames in the client.
- Walk through Durotar's canyon, the Barrens' savanna and the Kraul's bramble tunnel. Check tile joins, legibility over
  the ground, and the parallax during floor transitions. In the Kraul, try dragging across a thorn wall, then match
  orbs behind it. Check that it lifts after two moves. In Heroic Charlga opens with both a row and a column blocked.
- Check the three recruit portraits and drops, the Kraul's first-clear trophy and medal rewards, and the Totemic's
  Earthcaller evolution with Razorflank's Idol.

## Zones for levels 25 to 40 (#88)

`tools/qa/shots_zones88.mjs` draws the Stockade result that opens Hillsbrad and Stonetalon, a veteran's Home with the Eastern
Kingdoms (8 zones) and Kalimdor (5) headers and strips, each new zone's stage list, a battle on each painted stage, every last
stage's header, the Shimmering Flats' marked start orb and racers, the arena's Keelhaul floor and Firallon, and two recruits
in the Book, at UI scale 1.0 and 0.64. Scenario `zones88` opens the six zones and plays the Eastern Strand and the race.

- [ ] After the first Stockade clear, Results reads "New dungeon unlocked: Razorfen Kraul, and 2 zones" and its tooltip names
      Hillsbrad Foothills and the Stonetalon Mountains. The Kraul and Gnomeregan clears name Ashenvale and Thousand Needles,
      then the Arathi Highlands and Stranglethorn Vale.
- [ ] The Eastern Kingdoms strip shows eight icons and the Kalimdor strip five, without crowding or a "+N".
- [ ] The zone icons `Achievement_Zone_HillsbradFoothills`, `_ArathiHighlands_01`, `_Stranglethorn_01`, `_Stonetalon_01`,
      `_Ashenvale_01` and `_ThousandNeedles_01` show on the cards and strips.
- [ ] New meshes render, frame and animate (stand, attack, cast, death): Colonel Kurzen (humanmalewarriorheavy.m2), the
      Thistlefur furbolgs (furbolg.m2), Sharptalon
      (hippogryph.m2), Akkrilus (doomguard.m2), the Bloodsail Swashbuckler (humanmalepirateswashbuckler.m2), and the Goblin
      and Gnome Racers (goblinrocketcar.m2 and gnomerocketcar.m2, vehicles that may have no attack animation).
- [ ] HD humanoids load their outfits rather than a bare body: the Syndicate (Durnholde, Stromgarde), the Kurzen rebels, the
      Dun Garok dwarves, the Witherbark and Bloodscalp trolls, the Bloodsail Mage and Warlock, the Cenarion and Severed
      druids, Gerenzo Wrenchwhistle (gnome), the Venture Co. and pit crew goblins, Captain Keelhaul and Verifonix (goblins),
      and Harb Foulmountain (tauren). Fleet Master Firallon wears the shipped pirate captain display.
- [ ] The six painted stages keep hit numbers, names and intents readable and join without a seam while walking floors.
- [ ] The Shimmering Flats: the start orb is marked before the first move on floors 1 and 3 (every seed), its hint shows once, and the
      racers' spinning cells and the nitro's shorter timer read clearly. The Gurubashi Arena: Keelhaul's powder kegs land on
      his entry and their fuse counts are readable.
- [ ] The longest headers fit at UI scale 0.64: "Thousand Needles: The Shimmering Flats", "Stonetalon Mountains: Stonetalon
      Peak" and "Hillsbrad Foothills: The Eastern Strand" (the stage name alone if not).
- [ ] The seven recruits' portraits, drops and Book places, for example the Bloodsail Mage under "Stranglethorn Vale:
      Gurubashi Arena".

## Wave 7 together (#76, #77)

- Load a live v11 save that has cleared Shadowfang Keep and the Stockade. Wailing Caverns starts at The Cavern Mouth and
  Razorfen Kraul at The Thorn Gate, both uncleared with no medals; Blackfathom Deeps, the Stockade and Gnomeregan stay open.
- Home's Dungeons section lists eleven cards in chain order (Wailing Caverns after Shadowfang Keep, the Kraul after the
  Stockade), and the "Next:" line points at the first uncleared one.

## The long game and the economy (#83, #80)

- Load a live save from before #83 (v12 or older). Every creature keeps its level and its XP bar's share; a creature that sat
  at 20 (2-star) or 25 (3-star) now shows room to 30 or 40 and earns XP again. Adventurer Rank keeps its number, and a rank
  between 60 and 80 gets its re-timed milestone Candle once with the "Welcome back" alert, never again on a reload.
- On Team, take a creature to its cap: Train goes grey, and the Train line names the limit break, its gold and its material
  ("Limit break: 15,500 gold, Rime Pearl x5."), inside the panel's width with the longest material name. Its tooltip says what
  is held. At the final cap the line names plus points instead.
- Win a run with the Bounty Board open and a poster near done: the poster pays 2 materials of the leader's colour, and Results
  lists them. A Feat's alert names its materials ("Rime Pearl x3").
- Play an hour at ordinary speed and note when the Deadmines first clears (the model says hour 2 to 2.3) and how often the
  rank goes up (about one run in three in the first hour).

## Wave 8: onboarding, Home and the review's bugs (#81, #82)

- Start a new character's game. The starter screen shows no Candle balance. The first Home has no Ledger page, no medal
  legend, no "Pick a dungeon" paragraph and no locked contract line; the Bounties button is greyed with "Opens with your
  first Feat." in its tooltip, and Recruit's Quartermaster tab is greyed with its gate.
- Win the tutorial run. The Ledger stamps on the Home after Results, and Bounties opens on Feats with a small gold dot.
  Clear Westfall: one "New: the Bounty Board" notice beside the window, the daily banner and the contract panel arrive.
- Borrow a helper, start a run, then start the next one: Home asks "Helper for this run" with the same helper picked
  again; Start run takes it, No helper goes without. Results' Run again keeps the helper. Slot 6 reads Helper or Borrowed.
- On a save at Rank 20 or more, scroll the dungeon list: the "N more" tabs stop before the Supplies button at UI scale
  1.0 and at your usual scale.
- Log in on an older save after installing this build: "While you were away" shows once before the Ledger, its buttons
  go to the right places, and Settings > What's new opens it again.
- Hover the Next line for each kind it shows (a stage, Train, an Idol, a draw, the daily) and click it.

## Wave 8 together (#81 and #83)

- Load a live v12 save (from before this build) that has cleared something. "While you were away" opens with "Level caps
  rose: 2-star to 30, 3-star to 40, and a new 4-star tier reaches 50." in its first row, in two lines, and Open goes to Team.
  The rank bar shows one Rested run more than the save held. /reload: no page, and no second Rested run.
- On Team, pick a creature below its cap with gold for a few levels. "Train x5" and "Train to max" sit at the right of the
  Train line at UI scale 1.0 and 0.64, clear of the line's text and of the action row, and the line still reads whole. Hover
  each: the levels and gold match what the click then buys. Pick a creature whose active and leader texts both take two lines:
  the buttons still clear the Evolve line.
- Take the team to its cap with the material and gold for a limit break and clear the chain: the Next line names the limit
  break (never Train), and its click opens Team on that creature.

## Wave 8: the gentle early curve and the behind goal

- A new save, any squad: Westfall's, Ragefire Chasm's and the Deadmines' main stages each come with the team at about their
  level on first clears (7, 9 to 10, 12) and Train offers a level for about one run's gold until the Deadmines.
- After the Deadmines, with no gold for a level: the Next line reads "Replay Ragefire Chasm for XP: your team is level 12
  and The Courtyard asks for level 14." in two lines at UI scale 1.0 and 0.64; its tooltip ends "Click to start that stage."
  Click it: the helper question opens first when it is due, then Ragefire Chasm's main stage starts.
- With a helper borrowed earlier that is no longer on offer (clear a new dungeon, then Start): the question has a wandering
  adventurer already marked Borrowed, the one whose leader skill suits the team, and the note reads "Your last helper is not
  on offer. Start run takes <name>, Lv <n>." in at most two lines. Start run takes it; No helper still starts without one.

## Razorfen Downs and Uldaman (#86)

- Load a v13 save with the Downs' predecessor cleared. Home offers The Gong at Stage 1/4 and Uldaman remains locked.
  The wallet, cleared stages, and any in-progress run survive /reload.
- On the gong floor, match 5 or more Holy orbs in one set. Listen for the gong and check that the arrival banner and gold
  callout fit at full UI scale and 0.64. Try the same floor by killing the sentry before ringing, then compare the gold.
  /reload and Skip during the summon should both land on the committed enemies and countdowns.
- Cross Archaedas's thresholds separately and together. Check the arrival banner and floor effects with both guardians in view,
  their target rings and intent hitboxes, and the full countdown as each arrives. Repeat on Heroic and with reduced motion.
- Watch the parallax walk through the Downs' gong and Uldaman's vault. Check TGA seams, the feet line, and contrast behind
  names and intents. Check the new crypt fiend, skeleton, flesh golem, lich, Titan and stone displays for framing and
  animation. Galgann and the Shadowforge Digger use HD dwarf displays and need a PlayerModel costume check.
- First clears should grant Amnennar and Archaedas with their trophies. Evolve each on Team and check the portrait,
  model, four stars, and cap 50. Confirm the Heroic face and medal, and check Ice Tomb on Heroic Amnennar.

## Zul'Farrak and Maraudon (#91)

- Load a v13 save that has cleared Uldaman. Home lists Zul'Farrak open at The Basilisk Pit (Stage 1/4), and Maraudon locked
  after it, then the Proving Grounds. The wallet is unchanged.
- The stairs (Zul'Farrak's floor 5):
  - "Hold the stairs!" shows as the floor opens, and the "Sergeant Bly's crew" chip sits on the team HP bar.
  - After each move a crew member's callout ("Oro: Shadow Bolt") and a green number land on the troll with the most HP, and
    it never dies to them.
  - A wave comes down two turns later into a fallen troll's place, with its "Wave 2 of 3" banner. The newcomer's model
    loads in the reused slot (the same key, too). /reload in the middle keeps every wave.
  - "The last wave!" brings Nekrum and Sezz'ziz. The next floor opens on "Bly turns on you!" with Bly, Raven and Murta.
- The Mallet (floor 4): when Velratha falls, the gong sound plays with "The Mallet rings!" and Gahz'rilla appears in slot 2.
  Zum'rah raises a zombie at 70% and a dead hero at 35%.
- Maraudon:
  - After each move one orb turns to Poison, and the board never holds more than its cap.
  - When Celebras the Cursed falls, his slot shows the redeemed keeper with a holy flash. "Celebras is redeemed!" shows on the
    board while the recruit note shows on the stage, and every Poison orb turns to Heal.
  - From then on the "Celebras the Redeemed" chip stays on the HP bar, a green "+N Celebras" shows after each move, and no
    more Poison seeps in.
  - On Heroic (Foul Waters) the seep goes on after the redemption.
- Models:
  - The Sandfury trolls, Zum'rah, Theka, Antu'sul, Ukorz, Ruuzlu, Nekrum and Sezz'ziz use HD troll displays, Velratha the HD
    troll female, Bly and Raven HD humans, and Murta the HD dwarf female. Check their PlayerModel costumes and framing.
  - Gahz'rilla (hydra, scale 3) and Theradras (scale 2) are large; check that they fit their slots.
  - Celebras's cursed and redeemed displays are two skins of one keeper model.
- Stage art: walk through both dungeons. Zul'Farrak's pyramid stairs and Bly's cages sit in the stairs floor's window, and the
  gong and pool in floor 4's. Maraudon's falls show on Theradras's floor and the twisted tree on Celebras's. Check the TGA
  seams and the contrast behind names and intents.
- First clears grant Gahz'rilla (from The Sacred Pool's first clear or the main stage) and Theradras, with the Mallet of
  Zul'Farrak and the Gemshard Heart. Evolve each into a 4-star (cap 50). Celebras the Redeemed joins on The Wicked
  Grotto's first clear.

## Wave 9: Tomes of Knowledge (#87)

- The three tome icons (INV_Scroll_03, INV_Misc_Book_06, INV_Misc_Book_09) draw in the Tomes panel, the Quartermaster rows and
  Results. They are the art the emulator already ships; swap them if the client's books read better as a set.
- At Adventurer Rank 50 (or with a tome in hand) Team shows the "New: Tomes of Knowledge" hint once, and Upgrades has a
  "Tomes (n)" button at its top right clear of the creature's name at UI scale 1.0 and 0.64. It opens the Tomes panel in the
  Upgrades panel's place, and Done brings Upgrades back.
- In the Tomes panel pick a bench creature: "Feed 1" and "Feed max" each show the XP and the levels in their tooltip, and the click
  matches it. A creature at its cap turns every button off and says why. The Scribe line wraps in two lines with no clipping.
- The Quartermaster's "Veteran stock" lists three tome rows under the always-in-stock items (scroll the list): a tier below your
  rank says "Opens at Rank N", one sold out says "0 of 3 left", and the counts return after Tuesday's 15:00 UTC reset.
- Sunday, Greater tier: the first win of the day shows a Greater Tome (a Grand Tome in the Faire's first week) in Results, the
  second win shows none, and the banner tooltip says "(taken today)" after the first.

## Wave 9 together (#85, #86, #87, #88)

- Load a live v13 save that has cleared Gnomeregan (and nothing later). Home's Dungeons section lists seventeen cards in chain
  order: Gnomeregan, the Scarlet Graveyard, Library, Armory and Cathedral, Razorfen Downs, Uldaman, then the Proving Grounds.
  Only the Graveyard is open, at The Chapel Graves (Stage 1/3); the other five read Locked, and the wallet is unchanged.
  Clear the Cathedral's main stage: Results says Razorfen Downs is open, and the Next line points at The Gong.
- The cards scroll and the tabs keep their words at UI scale 1.0 and 0.64 with the six new cards and the six new zones.
- Portraits changed at the merge so no two enemies share one: Interrogator Vishas (Spell_Shadow_MindRot), Kovork
  (Ability_Warrior_Rampage), the Burning Ravager (Spell_Fire_MeteorStorm), Sister Riven (Spell_Fire_Fireball) and the Severed
  Keeper (Spell_Holy_SealOfWisdom). Each draws on its plate and in the Book (every path is in the client's listfile).
- Sister Riven's Flame Spike (now keyed `riven_flame_spike`) still shows "Flame Spike" with its two-turn countdown, and
  Bloodmage Thalnos's Flame Spike still lands as a plain hit.
- A tome dropped in the Scarlet wings, the Downs or Uldaman (a repeat clear) reads "Tome: <name>" on Results.
- The Kobold squad's forms: on Team and in the Book the Tunnel Warden shows Frost with a Fire second colour and the Candle Guard
  Fire with Frost, and their new flavor lines fit the card at UI scale 1.0 and 0.64. In a battle with Candle Is Mine! leading,
  the Warden's Frost hit carries the leader's x2 (the hit breakdown tooltip), and the Candle Guard adds a small Frost hit when
  Frost orbs are matched.
## The Sunken Temple and Blackrock Depths (#92)

- [ ] On a veteran save past the previous dungeon, open the Temple's first stage. Confirm the next stage is locked and the repair adds no rewards.
- [ ] Match Nature, Frost and Holy on separate turns. Read the header after each match and after a reload. Kill the sentry before the last match and check that the circle can still summon Atal'alarion.
- [ ] Check the Blood of Hakkar counter in Normal and Heroic. Match Heal at full health. Miss enough Heal matches to see the extra strike and compare the displayed HP and regular intent to the next turn.
- [ ] Replay the Ring and check the announcer, gate scenery, each challenger's entry, and an in-Ring reload. Confirm Gorosh's spinning orbs and Grizzle's shared troll model.
- [ ] Watch Moira's countdown in both modes. Try to target her early. Defeat Dagran on the last allowed move, then in another run let Moira join and heal him. Compare a full presentation, a skipped one and a reload.
- [ ] Verify stage seams, art brightness and text at 0.64 and 1.0. Check the models and fallback portraits with two drakes side by side, Hakkar's skeletal serpent, and Dagran with Moira. Confirm the client reads the TGA layers and plays attack and defeat animations clearly.
- [ ] Win the finale and verify each trophy goes to the matching evolution. Replaying yields no second copy of those trophies. Visit all three 4-star forms in the Book and verify the portrait crops and the six latent slots.


## Wave 10 together (#91, #92, #93, #94)

- Load a live v13 save that has cleared Uldaman (and nothing later). Home's Dungeons section lists the chain in order:
  Uldaman, Zul'Farrak, Maraudon, the Sunken Temple, Blackrock Depths, then the Proving Grounds. Only Zul'Farrak is open, at The
  Basilisk Pit (Stage 1/3); the other three read Locked, and the wallet is unchanged. Clear Maraudon's main stage: Results
  says the Sunken Temple is open, and the Next line reads "Clear Maraudon to open The Sunken Temple." before it.
- Morphaz's portrait is Ability_Creature_Poison_02 (it shared Noxxion's Spell_Nature_Acid_01 before the merge); both draw on
  their plates and in the Book.
- Home with every banner live: on a day two festivals overlap (the Lunar Festival with Love is in the Air, Noblegarden with
  Children's Week), past Shadowfang Keep, the daily, the festival with its "+1" and the tournament's icon tile share the top
  row at UI scale 1.0 and 0.64. No text crosses another banner or its frame, and the festival's name sits clear of its
  ribbon line (`tools/qa/shots_home_wave10.mjs` has the emulator's shots; compare them).
- The Kobold squad's Candle Guard at its first cap (30): Team's evolve line reads "level 40 (limit breaks first)" and fits at
  UI scale 1.0 and 0.64. After two limit breaks at 40, with a Cinder Shard and 2,000 gold, Evolve makes it the Candle Captain
  (3 stars, 40 of 50, display 2152 with the lantern portrait); the model and portrait show on Team and in the Book.
- Blackrock Depths' Imperial Seat: Emperor Thaurissan's intent sometimes reads "Imperial Decree: skills delayed 2 turns" (two
  lines under his plate at UI scale 0.64). When it lands, every active's countdown badge on the team row goes up by 2 (by 1
  net after the move's own tick); `tools/qa/shots_decree.mjs` has the emulator's shots.
- The tournament's rule line on a No healers week with a team of healers keeps its words whole (it names two offenders and
  counts the rest, or only counts them). One family never comes up.
- Run the endgame at its levels with each squad and note how long a run takes against the hours in DESIGN's "Wave 10
  integration".

## Endgame balance (#95)
- The Peon squad's Shire Steward at its first cap (40): Team's evolve line reads "level 45 (limit breaks first)" and fits at
  UI scale 1.0 and 0.64. After one limit break, at 45, with a Dawn Crystal and 2,000 gold, Evolve makes it the Shire Marshal
  (4 stars, 45 of 55, display 1859, Marshal McBride, with the bell portrait); the model and portrait show on Team and in the
  Book, and its skill line ("Team ATK x1.5 for 2 turns. Turn Poison orbs into Holy.") fits at UI scale 1.0 and 0.64.
- In Maraudon with Poison orbs on the board, Muster the Shire turns each one Holy (the convert animation plays on those
  cells) and the ATK buff shows; `tools/qa/shots_marshal.mjs` has the emulator's shots.
- The Kobold squad's Tunnel Warden: Shore Up's tooltip reads "Take 40% less damage for 2 turns. Cooldown 6."
- The tournament card and panel: over several weeks the rule is Any team, No Fire or No healers, never No Frost or No
  Shadow.

## Ranking Tournaments (#93): needs two characters in one guild, and a friend, all with the addon

No new WoW API: the same `C_ChatInfo` calls as the guild helpers (#39) and friend helpers (#61), on a second prefix,
`PzlPeonsT`. `python -I tools/qa/api_audit/audit.py` lists no new names. `/pp check` has a "tournament prefix registered"
item: `isRegistered`, `registerResult`, the week number, the last GUILD and WHISPER results, sent, received, the drop reasons
and what is still queued. It sends nothing itself. Emulator evidence: scenario `tournament93` in `tools/qa/scenarios.mjs`
and `tools/qa/shots_tournament.mjs`.

- [ ] `/pp check` on both characters after login: the tournament prefix is registered beside `PzlPeons`. Note `registerResult`
      on a fresh login and after a `/reload` (0 or 1; both are fine). Two prefixes from one addon are well under the client's
      limit, but note any failure.
- [ ] Both characters report the same `week` in `/pp check`, and Home's card names the same dungeon and rule on both
      (open the panel: "This week: ..."). If one character is on another region or the client gives no weekly reset, note it.
- [ ] Clear Shadowfang Keep on a test save: the card appears at the right of the top row, half the row beside the daily and
      an icon tile (with the best grade on its corner) beside the daily and a holiday banner. Its text, and the two other
      banners' names beside the tile, fit at UI scale 1.0 and 0.64.
- [ ] Win a tournament run on character A. Within about a minute, B's board (Home, the card's panel) lists A's score as
      "Guild". `/pp check` on A: `sent` grew and the last GUILD result is 0. On B: `received` grew.
- [ ] The same with a WoW friend outside the guild: the score arrives by whisper and the row says "Friend". A character on
      neither list gets nothing.
- [ ] The throttle: does the client throttle each prefix on its own, or both together? Trigger "Ask again" on the helper panel
      and on the tournament board within a few seconds and watch both items' last results (3 or 8 = throttled). The addon
      keeps one send gap for both transports, so it should never be throttled; note it if it is.
- [ ] Enter combat right after a win: the score is not sent until combat ends (`pending` in `/pp check` stays at 1, then 0).
- [ ] Results after a tournament win: the score box says "Grade X, N points", the parts line fits, and the news lines read
      "Your board: 2nd of 3 this week" and "Grade B prize: 8 Commendations" (a first win at S: "Grades C to S: 40
      Commendations and 2 Candles" and "Tournament Champion this week!"). A run that used a continue says it is not scored.
- [ ] The weekly reset: leave a character logged out over the Tuesday (or your region's) reset with a board of at least five
      scores. On login the card's panel shows "Last week: Nth of M" (1.0: a place pays nothing).
- [ ] A run started before the reset and finished after it: it plays the old week's dungeon to the end and scores for the old
      week (or says the week ended, if the new week was already opened on Home).
- [ ] If BugSack shows anything from `TournamentNet.lua`, `Tournament.lua` or `Home/Tournament.lua`, send the trace.

## Wave 11 (#99 to #106): the review 2 fixes

Every item below passed in the emulator only. No new WoW API names. Two calls are now used in new places: `GetStringHeight` (the tournament's "Last week" line) and `GetStringWidth` (the Proving Grounds card's "Best grade" line).

The Next line after the chain (#99). Use a save that has cleared Blackrock Depths.
- [ ] The Next line on Home fits on one line at UI scale 1.0 and 0.64.
- [ ] Clicking a "new form" goal opens Team on that bench creature.
- [ ] Clicking a Heroic goal starts that Heroic.
- [ ] Clicking the tournament goal opens the tournament panel.
- [ ] On a team below a replay stage, the replay goal reads "about N more wins until ...", and N goes down by about one per win.

Returning players (#100). Use a save from before this build.
- [ ] On the first login, "While you were away" lists the endgame, the Ranking Tournament and the holidays (the live one by name).
- [ ] With more than ten lines the rows are shorter. Every two-line row still fits at 0.64, and the endgame, tournament and holiday icons render.
- [ ] Rested shows 3 of 3.
- [ ] Home opens on the furthest dungeon you have not cleared.
- [ ] The Candle tooltip's "latest" line says "just now" for the welcome-back Candles. If it still says days ago, note whether the client had a clock at load.

The tournament (#101).
- [ ] With a team that breaks the week's rule, the panel shows "Needs: ..." and one button: "Use Team N", "Build a team" or "Change helper". Each button does what it says. The button and the line do not overlap at 0.64.
- [ ] The "Last week" line under the board shows when there is room and hides when there is not.
- [ ] From the week of Tue 2026-12-15: a character on this build and one on an older build do not see each other's scores. Two characters on this build do.

Late rewards (#102).
- [ ] During a holiday, after Gnomeregan, the holiday panel's Lesser and Greater tabs fit, and the stage rows (about 7 px shorter than before) read at 0.64.
- [ ] A Greater win pays a present of 1,000 gold and no Candles. A holiday recruit won there joins at level 30.
- [ ] The Quartermaster has no Idol row while every creature's awakenings are open.
- [ ] The Tomes panel on a capped creature offers "Feed a bench creature", and the label fits.

Polish (#103).
- [ ] A new save sees no festival banner before Westfall. After Westfall, the narrow banner reads "Pilgrim's Bounty" in full.
- [ ] "No helper yet" is gone after the first borrow, including after a /reload.
- [ ] The Proving Grounds card says "Best grade" and fits.
- [ ] A defeat in Maraudon names the poisoned water and Celebras.
- [ ] The contract picker's "New only" box sits clear of the title at 0.64. "Same again" on a finished contract sets the same creature.

The Tunnel Breaker (#104).
- [ ] At level 48 after both limit breaks, the Tunnel Warden's evolve dialog reads "It becomes Tunnel Breaker, and Shore Up becomes Rockfall." and fits.
- [ ] Display 129961 (the newer kobold model) loads and animates on Team, in the Book and in battle.
- [ ] Its size against the Warden: it is shown at scale 0.85 and may look small.
- [ ] Whether the newer model's style sits well beside the classic kobolds.
- [ ] `/pp check` reports 39 evolution models.

Draws and Celebras (#105, #106).
- [ ] "Pool and rates" shows 0% for creatures you own while others of that rarity are unowned, and its note fits two lines.
- [ ] The first few draws on a new save are all new creatures.
- [ ] The Scepter of Celebras (icon `INV_Staff_13`) arrives with Maraudon's first clear. On a save that cleared Maraudon before this build, it arrives with the next normal Maraudon win.
- [ ] Celebras evolves at his cap with the Scepter and 4,000 gold.

## UI pass (#108 to #112)

Emulator only. #108 to #112 add no WoW API names. The #115 watchdog adds `GLOBAL_MOUSE_DOWN` (registered only when `C_EventUtils.IsEventValid` says so, inside a pcall) and `GetMouseFoci`, falling back to `GetMouseFocus`; both are existence-checked. The offline API audit finds `GetMouseFoci` and `C_EventUtils.IsEventValid` in this client's generated docs, and `GetMouseFocus` only in Blizzard's own code.
- [ ] The two new files (`Watchdog.lua`, `InputWatch.lua`) change the .toc: restart the client fully. After only a /reload the addon runs without the watchdog and nothing errors.

- [ ] **Grey text at 0.64.** The secondary text reads clearly at UI scale 0.64: team captions, "4 floors  Lv 1", the leader line's "Affects:" and the shop's notes. Locked Team tabs and the labels of disabled checkboxes still look off.
- [ ] **One red button on Home.** Mid and late game, Home shows one red button: on the card the Next line points at (or the frontier card), and none on Replay.
- [ ] **The Next line click.** Clicking the Next line scrolls to its card, which keeps a steady gold rim, and the message says which button to press.
- [ ] **The contract strip.** It sits on top of the team panel; check the 1 px seam between them. A click anywhere on it opens the picker.
- [ ] **The tournament panel.** The "This week" text wraps to two lines without clipping at 0.64.
- [ ] **Team at the cap.** "Limit break" replaces Train and opens Upgrades. Evolve is gone on a creature with no further form.
- [ ] **Assists.** The Assists picker's longest effect line fits in two lines.
- [ ] **Supply counts.** The number shows on each battle supply icon and drops by one when a supply is used.
- [ ] **Toasts behind pages.** A toast queued while the away page or the Ledger is open plays after it closes.
- [ ] **Candles on Results.** A first clear's Results lists its Candles, and no Candle toast repeats them.

## 1.0 (#117 to #123)

1.0 adds new files (`Bindings.xml`, the Help, Finale and Report files) and changes the .toc: restart the client fully before these checks.

Creature tooltips (#117). They use `GameTooltip:AddDoubleLine`, which the addon had not used before.
- [ ] The right column sits beside a long left text, and wrapped lines break cleanly.
- [ ] The blank lines between sections give even spacing.
- [ ] The asterisk stars show in the header font.
- [ ] Near a screen edge the tooltip docks left or right as it should (`TIP_ROOM` 320 now docks wide tooltips left).

How to play (#119).
- [ ] The attribute chart's arrows point the right way.
- [ ] The topics scroll with the mouse wheel.
- [ ] Play the tutorial floor again opens the guided floor.
- [ ] The starter screen's How to play link opens Help, and Back returns to the squads.

The ending (#120).
- [ ] Clear Blackrock Depths: Continue opens the finale, the 3D models fade in with the page, the gate-and-brazier crop and the warm tint look right, and Keep playing leads on to the away page or the Ledger.
- [ ] Close the window with the finale up (the X, or combat) and reopen it: the finale is still there.
- [ ] Esc with the finale up closes it like Keep playing (#123): the window stays, and the away page or the Ledger follows.
- [ ] The finale's "new forms you can evolve" line shows the first evolvable creature's icon (the emulator lacks that art).
- [ ] What's new leads with "New in 1.0.0:" and six lines, each on one line, at UI scale 1.0 and 0.64.

Problem reports (#121). The report is the addon's first multi-line EditBox in a ScrollFrame (no template); the offline API audit confirms both, and `OnMouseWheel` on an EditBox only from Blizzard's XML.
- [ ] `/pp report`: Ctrl+A and Ctrl+C copy the text.
- [ ] The box is as tall as its text (`GetStringHeight` on a hidden FontString), since the client does not resize a multi-line EditBox.
- [ ] The mouse wheel over the box scrolls it, and a second click on selected text drops the selection.
- [ ] Closing the report from inside its own `OnHide` (`Hide()` there) causes no error.
- [ ] The error notice strip shows after a caught error and takes no clicks.

Versions (#122). Needs two clients on different toc versions in one guild.
- [ ] The older client prints "A guildmate runs a newer Puzzles & Peons (X). Update to see their helpers and scores." once a session, and still lists the newer one's helper and score.

Esc and the key binding (#123). New API use: `HookScript` (each panel's OnShow and OnHide) and `Bindings.xml`.
- [ ] Esc with one panel up, and with two (Release, then its Confirm), in and out of combat with Stay open: each Esc closes one layer.
- [ ] No "action blocked" message after Esc in combat.
- [ ] Alt+Z with a panel up closes nothing.
- [ ] `Bindings.xml` loads: Key Bindings shows a Puzzles & Peons section with "Open or close the window".
- [ ] The key opens and closes the window, also in combat.
- [ ] Die or zone with a panel up: the top panel closes and the window stays open.
- [ ] The "?" with the finale or the report up closes it and shows Help on top.

The tournament board (1.0: no first-place bonus, hidden players). Needs two characters in one guild with the addon.
- [ ] Right-click a guildmate's row: "Hide <name>?" asks first, Esc cancels it and leaves the panel open, and Hide takes the row off. A left-click does nothing.
- [ ] Hidden (1) appears left of Ask again, its tooltip names the player, and the guildmate's next score (their /reload) does not come back.
- [ ] Hidden, then Show them, then Ask again (a minute after opening the panel): the guildmate's score returns.
- [ ] The week's end shows "Last week: 1st of N." and pays nothing.
