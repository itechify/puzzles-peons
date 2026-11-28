# Puzzles & Peons: agent guide

A Puzzle & Dragons–style orb-matching RPG that runs as a native addon inside the **WoW Forever** client
(build 1.60.1.70959, `## Interface: 16001`, the modern 12.x client UI with Retail-style APIs).

## Layout

- `PuzzlesPeons/`: the addon folder that gets copied into `_forever_/Interface/AddOns/`.
  - `PuzzlesPeons.toc`: the load order. Every file starts with `local ADDON, ns = ...` and exports onto `ns`.
  - `Core/`: **pure** game logic: RNG, board, combat, progression, save schema. It may use only
    standard Lua (`math`, `string`, `table`, `pairs`, and so on). No WoW API, no frames, no `GetTime`. It must load under the
    test harness and the browser emulator unchanged.
  - `Content/`: pure data tables: orbs, creatures, skills, dungeons, asset IDs.
  - `UI/`: presentation, which uses the WoW API. It reads core state and plays core event logs and never
    changes game state directly. It calls core functions that return new state plus events.
    Big screens are split by responsibility into folders (`UI/Screens/Battle/*`, `Home/*`, `Results/*`, `UI/Data/*`).
    The pieces share helpers through one table each (`ns.BattleUI`, `ns.HomeUI`, `ns.ResultsUI`, `ns.WidgetKit`), never globals.
    `UI/Data.lua` (`ns.UI.Data`) is the only UI code that reads core data shapes. Keep files under ~600 lines where practical.
  - `Main.lua`: wiring: events, slash commands, SavedVariables, combat auto-hide.
- `tests/`: Lua unit tests (`scripts/test.sh`). `tests/run.lua` is the runner and `tests/loader.lua` loads the pure modules.
- `tools/emulator/`: the browser harness that runs the real addon Lua (Fengari) against an emulated
  subset of the WoW UI API, for visual and drag checks without the client. It does not prove client fidelity.
- `docs/`: `DESIGN.md` (game rules and content), `ARCHITECTURE.md` (module contracts), `research/`.
- `NOTES.md`: decisions, known issues and next priorities. `docs/CLIENT_CHECKS.md`: checks that need the real client.

## Rules

- **Lua dialect**: the WoW runtime is Lua 5.1. The emulator is Fengari (5.3). Write code that runs on both:
  `local unpack = unpack or table.unpack`; no `setfenv`/`getfenv`, `goto`, `//`, or bitwise operators;
  don't rely on `tostring` of numbers for display (5.3 prints `3.0`). Format with
  `string.format("%d", math.floor(x))` or the `ns.Util.fmt*` helpers.
- **No accidental globals.** The only globals allowed are `PuzzlesPeonsDB`, `SLASH_PUZZLESPEONS1..n`, the
  `PuzzlesPeons_*` AddonCompartment functions, the key binding's `BINDING_HEADER_PUZZLESPEONS` and
  `BINDING_NAME_PUZZLESPEONS_TOGGLE` (`PuzzlesPeons/Bindings.xml`) and named frames that need a global name (for
  `UISpecialFrames`: the window and `PuzzlesPeonsOverlayCatcher`).
- **Determinism**: all randomness comes from `ns.RNG` objects whose state is saved. Never use `math.random` in Core.
- **State integrity**: a turn is resolved by a core function in one go. It returns the new state and an
  event log. The state is committed (saved) before any presentation plays. Presentation can be skipped
  or interrupted at any point without changing the outcome. Rewards are granted inside the commit and guarded by run id.
- **Ownership**: when working as a delegated agent, only edit the files your task assigns to you. If you
  need a change elsewhere, describe it in your final report instead of making it.
- **Do not touch the user's running WoW client** and do not copy into `_forever_/Interface/AddOns` unless
  the user asks. Never modify other projects (for example `../bispector`); you may read them.
- Scratch files go in `_scratch/` (gitignored), never the home directory.
- Tests: `scripts/test.sh` must pass before you report completion.
- **Player-facing text** (game strings, tooltips, hints, flavor, README) goes through the installed `humanizer` skill
  (load it with the Skill tool). Use no em or en dashes and no curly quotes or ellipsis characters, since the client font may lack them.
  Keep strings no longer than the box they sit in. Keep QA-matched labels stable, or update `tools/qa` in the same change.

## Agent skills

### Issue tracker

Issues live in this repo's GitHub Issues (`gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels: needs-triage, needs-info, ready-for-agent, ready-for-human, wontfix. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root, created when first needed. See `docs/agents/domain.md`.
