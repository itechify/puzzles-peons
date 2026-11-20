# Working notes

## Status
First playable milestone in progress on branch `feat/first-playable`.

## Decisions
- **Target client:** WoW Forever 1.60.1.70959, `## Interface: 16001`, the modern 12.x client with Retail-style APIs. Source:
  `.build.info`, the installed addons, and BiSpector's `docs/research/addon-api.md`.
- **No live-client access** (the user's choice). Verification is offline: Lua 5.1 unit tests, a Fengari browser/Node
  emulator of a WoW API subset (`tools/emulator`), Blizzard UI source and CASC data. Real-client items are tracked in `docs/CLIENT_CHECKS.md`.
- **Commit layer:** `Core/Game.lua` mutates `db` synchronously and returns an event log, and the UI only presents it.
  Interrupting or skipping presentation can't change the outcome. Rewards are guarded by `profile.claimed[run.id]`.
- **Mid-drag close:** a deliberate close after ≥1 swap commits the move. With no swap, or on combat auto-hide, the drag
  is cancelled and the board restored. Cancelling every close would have made Esc a free undo.
- **Cursor leaving the board** clamps the held orb at the edge rather than ending the move.
- **Orb attributes:** Fire, Frost, Nature, Holy, Shadow, plus Heal and Blight (a jammer).
  The cycle is Fire > Frost > Nature > Fire, and Holy and Shadow beat each other.
- **RNG:** Park–Miller, giving identical results on Lua 5.1 doubles and 5.3 integers. Its state is saved in the run.

## Known issues / next
- (filled in as work lands)
