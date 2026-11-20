# Checks that need the real WoW Forever client

## First five minutes
1. Install: `tools/install.sh "<WoW>/_forever_/Interface/AddOns"`.
2. Restart the client completely (a brand-new addon folder may not load on `/reload`) and log in.
3. Type `/pp`, pick a squad and play Elwynn Forest's first floor (the tutorial floor).
4. Type `/pp check`. It runs for a few seconds; wait for the chat line "It is now safe to /reload". (`/pp check sound`
   also asks each sound whether it would play. Use it only with sound on, because you will hear short clips.)
5. Type `/reload`. This writes the report to disk.
6. Send `<WoW>\_forever_\WTF\Account\<account>\SavedVariables\PuzzlesPeons.lua`, plus any BugSack errors.
   `PuzzlesPeonsDB.selfCheck` in that file holds the full report: textures, models and animations, APIs, scale, memory.

Nothing in this file has been verified in-client yet. The user has not granted access to the running client.
Everything below was verified only offline (Lua tests, the Fengari emulator, Blizzard UI source, CASC data).

How to run a session: `tools/install.sh "<WoW>/_forever_/Interface/AddOns"`. Then restart the client, because a
brand-new addon folder may not be picked up by `/reload`, and type `/pp`.

## Load and persistence
- [ ] The addon appears in the AddOn list (interface 16001) and loads without Lua errors (BugSack/BugGrabber are installed).
- [ ] Does a brand-new addon folder load after `/reload`, or does it need a full client restart?
- [ ] `/pp` and `/peons` toggle the window. The AddonCompartment entry opens it.
- [ ] Choose a starter, start Elwynn, make 2 moves, `/reload`: the run resumes on the same board, HP and countdowns.
- [ ] Win a run, `/reload` on the results screen: rewards are not granted twice.
- [ ] Log out and back in: the collection, team, gold and settings persist.

## Input
- [ ] Dragging an orb tracks the cursor exactly at UI scale 0.64, 1.0 and with the window scaled 0.7 and 1.4.
- [ ] Fast flicks across the board don't skip cells or produce invalid paths.
- [ ] Releasing the mouse outside the window ends the move (OnMouseUp, or the `IsMouseButtonDown` fallback).
- [ ] Esc while dragging after a swap: the move resolves. Esc before any swap: nothing happens.
- [ ] Entering combat mid-drag: the window hides and the board is restored. Keyboard and mouse input return to the game.

## Visuals and audio
- [ ] Custom orb TGAs render with alpha (check orientation and whether the size is accepted).
- [ ] PlayerModel `SetDisplayInfo` renders each creature in `Content/AssetIds.lua`, with sensible camera framing.
- [ ] `SetAnimation` ids (Stand, Attack, Wound, Death, SpellCast) play on murloc, kobold, gnoll, Defias, VanCleef and whelp models.
- [ ] Model load failures fall back to portraits.
- [ ] SoundKit and FileDataID sounds play, and they are silent when sound is off.
- [ ] The fonts and texture paths used by Theme/Widgets exist, with no green "missing texture" boxes.

## Session fit and performance
- [ ] With the window hidden, the addon's CPU is ~0 (`/run C_AddOnProfiler` or the AddOn performance panel).
- [ ] During a cascade, frame time stays smooth. Memory stays modest (`collectgarbage("count")` before and after 10 runs).
- [ ] Combat auto-hide prints one line and doesn't reopen unless that is enabled. No taint errors from the window in combat.

## Emulator assumptions to confirm (behaviour the emulator chose without client proof)
- [ ] On mouse release the order is OnMouseUp then OnClick, with no OnClick after a drag started. The emulator's drag threshold is about 3 px.
- [ ] After `StopMovingOrSizing`, `GetPoint()` returns a single anchor chosen by screen third, with relativeTo nil. The window position save depends on this.
- [ ] A plain Frame does not get mouse input from OnMouseDown or OnEnter scripts without `EnableMouse(true)`.
- [ ] Animation groups pause while their owner is hidden, and an Alpha animation replaces the region's alpha.
- [ ] A frame's OnShow and OnHide fire before its children's.

## From the WoW-fit critique (2026-11-19)
- [ ] `/pp` is not already registered by another installed addon; `/peons` works regardless.
- [ ] Esc with the left button still held after >=1 swap: window hides and, after `/pp`, the turn counter is +1. Before any
      swap: turn and board unchanged.
- [ ] Combat hide while a tooltip from the window is showing: no `ADDON_ACTION_BLOCKED`, and no "Interface action failed
      because of an AddOn" when opening Blizzard panels later in the session.
- [ ] Settings > AddOns > Puzzles & Peons renders, and its "Open" button raises the window above `SettingsPanel` (both HIGH
      strata and toplevel).
- [ ] Battle screen open, tutorial finished, no input: C_AddOnProfiler shows ~0 CPU (emulator: 0 OnUpdate frames).
- [ ] Mouse wheel over the board zooms the camera (finding 7).
- [ ] `collectgarbage("count")` before and after 10 runs and 20 Menu/Continue switches (PlayerModel uses
      `SetKeepModelOnHide(true)`); the emulator cannot measure it.
- [ ] After moving the window and `/reload`, the position comes from `db.window` only; deleting `db.window` recentres it.
- [ ] With EllesmereUI (installed) enabled: window renders unskinned, tooltips and Esc still work, no errors.

## From the polish passes (2026-11-19)
- [ ] The combo chime rises across combos (client SoundKit list); enemy attacks use creature voices, never raid-warning or ready-check.
- [ ] Battle and shell tooltips dock beside the window (ANCHOR_NONE + SetPoint), flip near the right screen edge, and clamp at the bottom.
- [ ] A thrown error inside a tween or animation tick reports once (BugSack) and doesn't repeat every frame.
- [ ] A parked tutorial pointer uses ~0 CPU. It loops three times and wakes when the cursor enters the board.
- [ ] `FontString:SetFont` after inheriting a font object keeps its colour and shadow (Theme.FloorFont). Battle text is ≥ 11 px.
- [ ] Mouse wheel over the window does not zoom the camera, and the lists still scroll.
- [ ] Minimum window scale: a board cell is ≥ 36 physical px at the real UI scale, and a saved smaller scale is raised on open.
- [ ] Five pulls with the window open give one chat line in total and no open or close sounds.
- [ ] Inline `|T...:13:13|t` icons render in dungeon rows.

## Revision 2 screens
- [x] The middle dot renders: BiSpector and Blackthornes_Farmer, installed on this client, ship it in tooltip text (checked offline 2026-11-20).
- [ ] The contract picker draws over the nav and under its confirm dialog. The mouse wheel scrolls it over its rows.
- [ ] Text fits in the real font: Team's leader/helper lines with "Affects: …", the Train line, the Home contract panel, the Results camp line.

## From the offline API audit (`python -I tools/qa/api_audit/audit.py`)
- [ ] `/pp check sound`: `PlaySoundFile` exists and plays (it is confirmed only by installed addons, not by the API docs). SoundKit sounds still play without it.
- [ ] `C_AddOns.GetAddOnMetadata("PuzzlesPeons", "Version")` returns the version. A nil legacy `GetAddOnMetadata` is fine.

## Revision 3
- [ ] The supply icons (INV_Potion_50/32/95/26/20) and the Defias Watchman elite's model (`defias_watchman`) render. `/pp check` probes them.
- [ ] Text fits in the real font: the dungeon card state line beside Start, the one-row Next line, the defeat tip at 3+ lines,
      the Home header (Supplies button, two slots, six-digit gold), and inline `|T…|t` icons in the state, legend and supplies lines.
- [ ] Combo-shield and absorb plates stay legible over real 3D models. The countdown badge highlight on tutorial hint 3 is visible.

## Revision 4 (Heroic)
- [ ] The Heroic medal icon (`Achievement_Dungeon_GloryoftheHero`) renders. "Normal" and "Heroic" fit their 41 px halves of the card switch.
- [ ] "The Deadmines" fits beside the switch (it has about 5% headroom in the emulator). The Heroic colour is readable on the red card.

## Revision 5 (Shadowfang Keep)
- [ ] The worgen models (displays 729, 657, 11179) look right. The Keep's ghosts are HD humans whose ghostly look comes from a server aura,
      so check whether they render as plain humans and, if so, prefer the banshee display (9534) for them.
- [ ] A phased (Shadow Port) enemy's model ghosts through `SetModelAlpha`. The dungeon list's "N more" tab chevrons rotate correctly,
      sit above the contract panel and modals, and the mouse wheel over a tab scrolls the list.
