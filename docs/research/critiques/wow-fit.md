# Critique: does Puzzles & Peons sit well alongside normal WoW play?

Evidence: code, Blizzard UI source, and emulator runs in `_scratch/critique-wow/*.mjs` (labels like A7, 3b are their output),
rerun on the current tree after Core and Content changed on disk mid-review. UI and Main.lua did not change. Tests pass.

## Problems, prioritized

1. **Combat auto-hide is chatty and noisy (medium).** Each combat start with the window open prints a chat line
   (Main.lua:139) and plays the close sound (MainFrame.lua:548); with `reopenAfterCombat` the open sound follows
   (MainFrame.lua:527). A7: 5 combat cycles gave 5 chat lines, 5 IG_MAINMENU_CLOSE and 5 IG_MAINMENU_OPEN. Fix: print the
   hint once per session; skip `W.Sound` in OnHide/OnShow when `UI.hideReason == "combat"` or the show comes from
   PLAYER_REGEN_ENABLED.

2. **Enemy attacks play the RAID_WARNING kit (medium).** Sound.lua:29 and :45 map `enemyAttack` to RAID_WARNING; A2 resolves
   it to kit 8959 and A4 shows it in two of six sampled moves. In a group that is a false raid-warning cue. `victory` still lists
   READY_CHECK as a fallback. Fix: use neutral impact or UI kits; keep alert sounds out of the minigame.

3. **"Nothing was changed" is not true after a failed load (low).** `Save.migrate` works in place, so when a later stage
   throws, the migrated table is still `PuzzlesPeonsDB` and is written at logout. persist.mjs: a v1 save with
   `Run.validate` or `Profile.repair` throwing is stored as version 2 after `/reload`, while Main.lua:36 told the player
   nothing changed. No data was lost. A migration that throws midway leaves `version` unbumped, so it reruns next load on
   partly migrated data. Fix: migrate a deep copy in `Game.init` and assign it only on success.

4. **Per-frame scripts are not error-guarded (medium, static inference; no error observed).** `W.Safe` wraps only screen
   create/show/hide (MainFrame.lua:415, 429, 451). An error inside `View:_tick` (BoardView.lua:352-391), `Seq:_tick` or the
   Battle tweener repeats every frame, and BoardView stays `awake`. Fix: pcall the tick body; on failure
   `_killAnimations()`, fire pending dones, `_sleepIfIdle()`; Sequencer `Clear()` and run onDone once.

5. **Tutorial guide keeps OnUpdate alive while idle (low).** `_sleepIfIdle` excludes `guideActive` (BoardView.lua:346). A1:
   during the Elwynn tutorial the board ticks every frame with no input; A3: afterwards 0 OnUpdate frames. Fix: an
   AnimationGroup for the pointer, or stop the tick after a few loops.

6. **Window scale restore clamps instead of resetting (low).** `UI.ApplyWindow` clamps `db.window.scale` to 0.7-1.4
   (MainFrame.lua:142) while `Save.repairSettings` resets `settings.scale` to 1.0. Experiment 4 "garbage fields"
   (`window.scale = 3`): window at 1.4, settings.scale 1.0. Fix: out of range means `defaultScale()`, then mirror.

7. **Mouse wheel over the window probably zooms the camera (low, predicted).** Only the scroll list enables the wheel
   (Widgets.lua:1104). Fix if confirmed: `EnableMouseWheel(true)` with a no-op handler on PuzzlesPeonsFrame.

8. **`profile.claimed` grows one key per run (low).** Game.lua:31 adds, nothing prunes; Game.lua:196 also uses it to avoid
   id reuse. Slow but unbounded. Fix: keep a bounded ring plus `nextRunId`.

## Can only be confirmed in the real client (for docs/CLIENT_CHECKS.md)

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

## Already good

- **Input and taint:** no `EnableKeyboard`; Esc only via `UISpecialFrames`; no StaticPopup, hooksecurefunc, secure templates
  or `Settings.OpenToCategory`; Settings registration pcall'd; only the 7 intended globals (1.); compartment callback
  signature matches Blizzard's.
- **Idle cost:** 0 OnUpdate frames on home, on battle after the tutorial, and when hidden; 0 live timers after hide
  (2a, 2e-2g). Orbs, fx and text are pooled.
- **Combat:** mid-drag cancels and restores (3b); mid-presentation hides with state untouched (3f); reopen is consistent
  (3g); manual reopen in combat is not undone (3i); `combat = "stay"` works with no chat (A6).
- **Interrupts:** X or Esc mid-drag commits after a swap (3l); reload mid-drag is safe (3k); rewards granted once.
- **SavedVariables:** non-table, garbage, future version, off-screen window, broken run and v1 saves with junk `run.team`
  all load with 0 errors (4.); after a throwing `Game.init` the window opens and Home, Team and Settings work (C1-C5).
  Writes happen only on drag-stop and nav. Move and grip-scale survive reload with the corner fixed (B1-B4).
- **Other UI addons:** one named frame, no Blizzard hooks, shared `GameTooltip`, Blizzard font objects via Theme; only
  BoardView.lua:42 and Battle.lua:21 hardcode FRIZQT, so a font-replacing skin leaves those two spots unchanged.
- **Sound and chat:** 0 plays with sound off (2i); swap ticks throttled; chat limited to help, load error and combat.
