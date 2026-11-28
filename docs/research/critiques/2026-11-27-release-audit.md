# Puzzles & Peons: 1.0 readiness audit

Base: c50fd77 (main after PR #116). Date: 2026-11-27. This audit is read-only: it changed no addon code.

On this tree `bash scripts/test.sh` gives "1037 passed, 0 failed". `tools/install.sh` into `_scratch/release_audit/pkg` copies
176 .lua, 204 .tga and the .toc, 74 MB on disk and a 24.2 MB zip. The source folder is 94 MB because the 20 MB of .png twins
are excluded from the install.

The screenshots cited are in `C:\Users\itech\Coding\_artifacts\puzzles-peons\ui-pass\after\` (the sets `new-1`, `mid-1`,
`late-1` and the matching `-0.64` sets). Proposed player strings are ASCII with no dashes, but they are drafts: the ticket that
ships a string still runs it through the humanizer and checks that it fits its box (`tools/qa/textfit.mjs`).

## Summary

The game is ready to be a 1.0. The gaps are in the frame around it. Twenty dungeons, thirteen zones, Heroics, the tournament,
nine holidays, the economy and the Next line are complete. Three whole-game and UI reviews were closed by waves 11 and the
UI pass. No TODOs, placeholders or debug prints are reachable.

The release gaps:

1. **Never checked in the real client.** `docs/CLIENT_CHECKS.md` has 1 of 308 items ticked, and #115 (the board stops taking
   input in the client) is open. This is the biggest risk and only the user can close it.
2. **No ending.** Clearing Blackrock Depths gives the same "First clear bonus collected!" news line as any dungeon.
3. **Not packaged for release.** The version is 0.1.0. There is no CHANGELOG, LICENSE, `.pkgmeta`, release script or tag, the
   repo is private, and the README's Status still says the addon has never run in the client.
4. **No in-game help.** Nothing in game explains attributes and the advantage chart, leaders, helpers, Heroic, medals or
   Candles, and the tutorial cannot be replayed.
5. **No bug report path.** `/pp check` writes its report into SavedVariables, which a player has to find under `WTF\`. Lua
   errors are invisible unless the player runs BugSack, and a save that fails to load leaves no way out inside the game.

## Area table

Need: must = ship-blocking for 1.0; should = expected in 1.0 and cheap enough to do now; later = can follow in 1.x.

### Player-facing

| Area | Status | Evidence | Need |
|---|---|---|---|
| How to play / help page | Missing | No help screen in `UI/Screens/` (the toc's Presentation list); nav has six items (`UI/MainFrame.lua:524-531`) and none is help. Rules exist only in README "How to play" and in context hints | must |
| Attribute advantage chart in game | Partial | Only per-enemy "Weak to X, resists Y" (`UI/Screens/Battle/Stage.lua:677-688`); the cycle (Fire > Frost > Nature > Fire, Holy <> Shadow, NOTES Decisions) is shown nowhere | must (part of help) |
| Tutorial replay | Missing | The tutorial floor runs only while `not p.tutorial.drag` (`Core/Game.lua:831`); no setting or command resets it or the one-time hints | should |
| Slash help | Present | `/pp help` and any unknown word print the list (`Main.lua:59-67`, `:95-97`) | done |
| Keybinding to toggle | Missing | No `Bindings.xml` anywhere in the repo | should |
| Minimap / AddonCompartment | Present (compartment only) | toc `AddonCompartmentFunc*`; `Main.lua:110-129`. No LibDBIcon button, which the 12.x client does not need | done (unverified in client) |
| Settings completeness | Partial | `UI/Screens/Settings.lua`: move time, animations, sound on/off, damage numbers, toasts, combat hide and reopen, window reset, abandon, start over, What's new (`late-1/62-settings.png`). #118 removes Move time | should (#118) |
| Sound volume | Partial | One on/off checkbox; it "follows the game's sound-effects volume" (`Settings.lua:107-112`) | later |
| Reset options | Partial | Reset window, Abandon run and Start over (two confirms, `Settings.lua:242-266`) exist. No "reset settings" and no "show tips again" | should (tips; with help) |
| Start over | Present | Two confirms; keeps the Candle record so earned Candles are not paid twice (`Settings.lua:240-266`) | done |
| Alts and characters | Present, undocumented | `## SavedVariables` (account-wide). One game per account, weekly Candle caps shared by alts (DESIGN.md:949-950). README and the game never tell the player | should (docs) |
| Broken save recovery | Partial | `Main.lua:31-42` leaves the data untouched and prints the error; Home shows "could not load its game data" (`UI/Screens/Home/Screen.lua:359`). Start over then fails: `D.game` returns `noCore` when `ns.db` is nil (`UI/Data.lua:61-63`), so the only way out is editing the WTF file by hand, which no message says | should |
| Save from a newer build | Present | `Core/Save.lua:304-310` keeps a newer version's data and repairs only what this build needs | done |
| Export or backup | Missing | None. Start over is irreversible | later |
| Ending / finale | Missing | No finale, credits or "thanks for playing" anywhere (grep for finale, credits, thanks). A Blackrock Depths clear adds the generic news line (`UI/Screens/Results/Screen.lua:860-867`) and fills the same per-dungeon "Clear every stage" Feat every dungeon has (`Core/Feats.lua:49`); after it the Next line moves to post-chain goals (#99, `Core/Goals.lua:86-92`) | must |
| Version in game | Present | Settings footer "Puzzles & Peons 0.1.0" (`Settings.lua:300-302`, `late-1/62-settings.png`); `/pp check` records it | done (bump to 1.0.0) |
| Changelog / What's new | Partial | "What's new" opens the While you were away page (`Settings.lua:199-209`, `UI/Away.lua`), which lists unlocked content you have not tried. It has no release notes and no version. No CHANGELOG.md | should |
| Colourblind support | Present | Every orb has its own symbol: flame, snowflake, leaf, sun, eye, heart (`new-1/32-battle-idle.png`; `Media/Orbs/*.tga`) | done |
| Reduced motion | Present | Animations Full / Reduced / Minimal; Minimal drops 3D models and sparkles (`Settings.lua:93-105`) | done |
| Text size | Present (via scale) | Corner grip scales the window 70% to 140%, the floor computed so a board cell stays readable (`UI/MainFrame.lua:110-117`) | done |
| Keyboard use | Partial | Esc only. The game is mouse-driven, as expected | later (beyond Esc and the binding) |
| Esc closes every panel | Partial | Esc closes the whole window through `UISpecialFrames` (`MainFrame.lua:91-92`). No `OnKeyDown` exists in the addon, so an open panel (away page, Ledger, tournament panel, contract or helper picker, Release, a Confirm) never closes first. The Confirm is hidden with the window (`MainFrame.lua:779`) | should |
| Player-facing errors | Partial | Game rule failures read as sentences (`UI/Data.lua:69+` REASONS). Lua errors go to `geterrorhandler` (`UI/Widgets.lua:44-53`), which the default client hides unless the scriptErrors CVar is on, so a failed click silently does nothing | should |
| Performance: idle | Partial (by design, unmeasured) | OnUpdate runs only while animating or dragging (24 sites, each cleared, e.g. `UI/BoardView.lua:479-556`, `MainFrame.lua:490`). Always-on events are low-frequency (`UI/Earn.lua:262-270`) plus two `CHAT_MSG_ADDON` handlers that drop other prefixes at once (`HelperNet.lua:329`, `TournamentNet.lua:216`). CLIENT_CHECKS "Session fit and performance" is unticked | must (client pass) |
| Performance: memory / long sessions | Partial | `/pp check` records addon memory; the watchdog recovers stuck input (#115). No long-session measurement | must (client pass) |
| Completeness | Present | No TODO, FIXME, "coming soon" or placeholder in the addon (grep). The "PlayerModel: display N" boxes in emulator shots are the emulator's stand-in, not addon text | done |

### Release and maintenance

| Area | Status | Evidence | Need |
|---|---|---|---|
| .toc metadata | Partial | Title, Notes, Author "Puzzles & Peons contributors", Version 0.1.0, Category, IconTexture. No `X-Website`, `X-License`, `X-Curse-Project-ID`, `X-Wago-ID` or packager version token | must (version, X- fields once the store is chosen) |
| Packaging | Partial | `tools/install.sh` copies the runtime files (excludes .png, .md, tests) and checks every toc file is present. No `.pkgmeta`, no zip or release script, no git tags | must |
| Package size | Partial | 24.2 MB zip, 74 MB installed; 71 MB is uncompressed 32-bit TGA, mostly `Media/Stage` (80 MB in source with the PNG twins). Large for an addon | later (measure RLE or 24-bit in the client first) |
| LICENSE | Missing | No license file; `gh repo view` reports PRIVATE, license none. Art is generated by `tools/art/*` (no third-party art files); names and models are Blizzard's, as in any addon | should (user decision) |
| README as store page | Partial | Strong feature list (README:9-65). The Status section says it "has never been run in the real WoW Forever client", which the 2026-11-27 client playtest (#115, #117) contradicts; Install leads with a shell script; Development fills the bottom half; alts and help are not mentioned | must |
| CHANGELOG | Missing | None | must |
| Version checks between guildmates | Partial | Wire versions exist and mismatches are dropped: helpers `Helpers.VERSION = 1` (`Core/Helpers.lua:17,112`), tournament `VERSION = 2` per week's draw (`Core/Tournament.lua:598-615`). A record naming a creature this build lacks is dropped as `unknownCreature` (`Helpers.lua:120`). Nothing tells the player that a guildmate runs a newer build | should |
| SavedVariables growth | Partial | Pruned: `claimed` keeps the last 50 runs (`Core/Game.lua:249`), the Candle log 30 (`Core/Economy.lua:33,145,260`), Candle keys expire (`Economy.lua:192-199`), helper roster 40 (`Helpers.lua:21`), friend cache `CACHE_MAX`, tournament board `BOARD_MAX`. Not pruned: the collection, because #74 keeps every duplicate as a spare copy (`Core/Profile.lua:376-421`), and review 2 counts about 95 duplicate draws in 45 hours before drops. Never measured | should (measure) |
| In-game bug report | Partial | `/pp check` saves `PuzzlesPeonsDB.selfCheck` and prints a summary (`UI/SelfCheck.lua:716-730`); `PuzzlesPeonsDB.inputWatch` holds the #115 record. Nothing to copy in game; the private repo gives players nowhere to send it | should |
| Debug output | Present (clean) | Only chat lines are Main's commands and `/pp check`; `Widgets.lua:49` prints an error only when no error handler exists | done |
| Globals | Present | `scripts/test.sh` lints accidental globals and passes | done |
| QA health | Partial | NOTES "Known (UI pass)": three old screenshot sets (`shots_wave8`, `shots_review`, `shots_candles`) fail on main | should |

### Gaps from NOTES, the critiques and open issues

| Item | Source | Need |
|---|---|---|
| Run CLIENT_CHECKS (first five minutes, then the groups), fix what it finds | NOTES Next 1; CLIENT_CHECKS (1/308 ticked) | must (user) |
| A sound pass in the client | NOTES Next 2; Prize-o-Matic's five sounds unheard (NOTES #55) | must (user) |
| #115 board input after a helper active | open, needs-info; watchdog shipped, waits for a client `inputWatch` record | must (client data) |
| #118 move time 6 s for everyone | open, ready-for-agent; it decides tournament fairness between players | must |
| #117 creature tooltips in sections | open, ready-for-agent; from the client playtest | should |
| #113 endgame hours depend on the draws; late draws are 98-100% duplicates | open, needs-triage; review 2 findings 2 and 4 | later (design; measured three times without a fix) |
| Post-chain goals | review 2 finding 3, fixed by #99 | done |
| F3 fold the Dungeons list on a finished save; the first Home's 130 px gap | NOTES Known (UI pass) | later |
| Results lists a Restricted medal no team can meet; Quartermaster offers level 1 stock to rank 140 | UI audit minor | later |
| Battle status chips share the HP bar row | NOTES Known issues | later |
| Proving Grounds S line set from bot scores | NOTES Known issues | later (watch in play) |
| Kobold endgame above band; Celebras drawable in hour 1 | NOTES Known (wave 10, 11) | later (accepted by the lead) |
| Dungeon cards show drop chance, not expected clears | NOTES Known issues | later |

## Ranked findings (must and should)

### 1. Real-client pass (must, user; L)

What is missing: every client-only item. 307 of 308 boxes in `docs/CLIENT_CHECKS.md` are open, including drag feel, models,
sounds, text fit, CPU and memory, Candles from real play and helpers between two characters. #115 shows the client can break
input in a way the emulator never reproduces.

Why: a 1.0 that has not passed its own smoke test in the target client is a beta. Players will meet these first.

Design: the user runs CLIENT_CHECKS "First five minutes", then the groups in its order, with `/pp check sound`, a 30-minute
session with the window open and closed (memory from `/pp check` at the start and the end), and two characters in one guild.
The returned `PuzzlesPeons.lua` feeds #115 and fix tickets. Agents can't do this (`no-live-client-access`).

Files: none for agents until results come back. Size L (user time).

### 2. An ending for Blackrock Depths (must; M)

What is missing: the main chain ends with no ending. Clearing the Emperor's last stage gives "First clear bonus collected!" and
the Next line moves on.

Why: the designer asked for it. Twenty dungeons and 30 to 40 hours deserve a moment that says the story is done and points at
what is left.

Design:
- Trigger: one shell-owned flag, `profile.tutorial.finale` (like `helperHint`), so no core change and no save version.
  `D.finaleDue()` in a new `UI/Data/Finale.lua` is true when `Goals.chainDone(p)` holds and the flag is unset. The UI never
  reads core shapes itself (AGENTS: `UI/Data*` only), so the stats block also comes from `UI/Data/Finale.lua`.
  - On a Results screen where `D.finaleDue()` turns true (the win that cleared the chain, whichever Blackrock Depths stage it
    was), pressing Continue opens a full-window Finale panel instead of Home.
  - Saves that already cleared the chain see it once on their next open, through the away page's auto-show path
    (`UI/Away.lua`), before the away page.
  - Like the away page it has an `AUTO` switch that `tools/qa/lib.mjs` turns off for scenarios that don't ask for it,
    otherwise it covers Home in every finished-save scenario and screenshot set. Toasts wait while it is open, as they do
    for the away page (`UI/Toasts.lua`).
  - Help gets a "Credits" button that reopens it.
- Panel content, top to bottom:
  - Blackrock Depths' painted far layer as the backdrop, the team's six portraits in a row;
  - title "The Emperor has fallen";
  - "Moira is free, the Dark Iron throne is empty, and your team has fought from Elwynn Forest to Blackrock Depths.";
  - a stats block read from existing data: dungeons cleared 20 of 20, medals earned N of M, creatures in the Book N of M,
    Adventurer Rank N;
  - "Still out there:" with up to four lines from the post-chain Next sources (#99): Heroic dungeons not yet won, the Proving
    Grounds best grade and the S line, this week's Ranking Tournament, forms you can evolve now;
  - "Thanks for playing Puzzles & Peons." and a credits line, "Made by the Puzzles & Peons contributors." (the user may want
    names here);
  - one button, "Keep playing", which goes to Home.
- No new Feat: the Depths already has its "Clear every stage" Feat.

Files: `UI/Finale.lua` (new), `UI/Data/Finale.lua` (new), `UI/Screens/Results/Screen.lua` (the hook), `UI/Away.lua` (the
once-on-open path), `UI/Toasts.lua` (wait while it is open), `tools/qa/lib.mjs` (the `AUTO` switch),
`tools/qa/shots_finale.mjs` (new).

### 3. Release packaging, version and store page (must; M)

What is missing: 0.1.0, no CHANGELOG, no `.pkgmeta` or release script, no tag, no X- fields, a stale README.

Why: a maintainer needs a repeatable zip and a record of what changed. A player installing from a store reads the README and
the changelog, and the README now gives wrong facts (the Status section).

Design:
- `scripts/release.sh <version>`: checks `scripts/test.sh` passes, stages exactly `tools/install.sh`'s file list into
  `_scratch/release/PuzzlesPeons`, writes the version into the staged toc, zips to
  `C:\Users\itech\Coding\_artifacts\puzzles-peons\releases\PuzzlesPeons-<version>.zip`, prints size and file count. It
  never tags or pushes; the lead does.
- If the user picks CurseForge or Wago: `.pkgmeta` (the packager expects the toc at the repo root, so it uses
  `move-folders` from `PuzzlesPeons`) with `package-as: PuzzlesPeons`, the same ignores as `install.sh` (`*.png`, `*.md`, `tests`, `tools`, `docs`,
  `scripts`, `assets`), so the CurseForge or Wago packager makes the same zip.
- toc: `## Version: 1.0.0` (or `@project-version@` if the packager is used), `## X-Website`, `## X-License`, and the store
  ids once the user picks a store.
- `CHANGELOG.md`: a 1.0.0 entry in player words, grouped as dungeons and zones, systems, quality of life, then 0.x history in
  one paragraph compiled from NOTES' waves.
- README: Status becomes a short "Known issues" list linking CLIENT_CHECKS; Install leads with "unzip into
  `_forever_\Interface\AddOns`", then the script; add "One game per account: every character on the account plays the same
  save, and Candles from alts share one weekly cap."; mention `/pp guide`, `/pp report` and the keybinding; move Development
  under a "For contributors" heading.
- LICENSE: the user picks (All rights reserved, MIT, or another). This blocks only the LICENSE file and `X-License`.

Files: `scripts/release.sh` (new), `.pkgmeta` (new), `CHANGELOG.md` (new), `LICENSE` (new, after the decision),
`README.md`, `PuzzlesPeons/PuzzlesPeons.toc` (header lines only), `NOTES.md` (status and the release decision).

### 4. How to play (must; M to L)

What is missing: an in-game reference. README has six lines of rules; the game teaches the drag on one floor, then relies on
one-time hints that cannot be seen again.

Why: a 1.0 player who skips a hint, or comes back after a month, has nowhere to look up what Heroic, Restricted, assists,
latents or Candles mean, or which attribute beats which.

Design:
- A Help screen (`ns.Screens.help`), opened from a "?" button in the title bar (left of the X; at 0.64 it fits beside the
  currency), from Settings ("How to play", next to "What's new") and from `/pp guide`. It has the nav strip, so it lives in
  `NAV_SCREENS` without a seventh nav button.
- Left column of topic buttons, right column a scrolling text block, one topic open at a time:
  - Moving orbs: drag, swaps, timer starts on the first swap, release to resolve;
  - Matches and combos: 3 in a line, touching matches are one combo, 5+ hits every enemy, Heal and Blight;
  - Attributes: a drawn chart of the five orb icons with arrows, Fire beats Frost beats Nature beats Fire, Holy and Shadow
    beat each other, "2x damage to a weak enemy, half to a resistant one" (numbers from `ns.Orbs.mult`, never typed by hand);
  - Your team: leader (slot 1), helper (slot 6), both leader skills apply; actives cost no move;
  - Growing creatures: XP, Train, limit break, evolve, awakenings and Idols, latents, assists, Tomes;
  - Dungeons: stages, Heroic, medals (Cleared, Swift, Restricted, Heroic), the daily, zones, holidays, the tournament, the
    Proving Grounds;
  - Candles: how WoW play earns them, the weekly cap, draws and pity, the shop, continues;
  - Commands: the `/pp` list and the keybinding;
  - Credits (opens the Finale once it has been seen).
- Topics for systems the save has not opened yet show "Opens when ..." from `Onboarding` gates (#81), so Help does not spoil
  or list locked things as available.
- Two buttons at the bottom:
  - "Play the tutorial floor again": the next Elwynn run is the tutorial run. The core starts one only while
    `p.tutorial.drag` is false (`Core/Game.lua:831`), so clearing it is a core commit: `Onboarding.lua` (which loads after
    `Game.lua`) attaches `ns.Game.replayTutorial(db)`, which sets `drag`, `active` and `target` back to false, so
    `D.game("replayTutorial")` reaches it (`UI/Data.lua:63` calls only `Game[name]`). It refuses during a run. Unit test.
  - "Show tips again": clears the shell's one-time hint flags (`helperHint`, the team, recruit and system hints that
    `UI/Data/Features.lua` and `Onboarding` mark seen). It keeps the away page's `away_*` ids and `finale`, so neither
    reopens, and it never touches `drag`.
- Starter screen: a "How to play" link under the squad choice.

Files: `UI/Screens/Help.lua` (new), `Content/Help.lua` (new, the topic text as data), `UI/Data/Help.lua` (new, the gates
and the reset calls), `UI/Data/Features.lua`, `Core/Onboarding.lua` (`Game.replayTutorial`) and its test,
`UI/Screens/Starter.lua` (the link), `tools/qa/shots_help.mjs` (new). It stays out of `Core/Game.lua`, which #118 edits.

### 5. #118: one move time for everyone (must; M)

Already written as #118. It belongs to 1.0 because tournament and Proving Grounds scores compare across players. Its
Settings change frees a row, which the Help and report buttons can use.

Files: as the issue lists: `Core/Combat.lua`, `Core/Game.lua`, `Core/Save.lua`, `UI/Screens/Settings.lua`, the nav tip at
`UI/MainFrame.lua:530`, tests, `tools/qa/scenarios.mjs`, DESIGN and NOTES.

### 6. Problem report, error notice and broken-save recovery (should; M)

What is missing: a way for a player to hand a maintainer what went wrong, a visible sign that something did, and a way
forward from a save that will not load.

Why: once 1.0 is out the maintainer can't see players' clients. The data already exists (`selfCheck`, `inputWatch`, the
load error); it just can't leave the game.

Design:
- `/pp report` and a "Report a problem" button in Settings open a panel with a read-only, selectable multi-line EditBox
  (Ctrl+A, Ctrl+C) holding: addon version, `GetBuildInfo`, interface, locale, UI scale and window scale, the load error if
  any, the last five caught Lua errors with their first stack line, the `inputWatch` record, the `selfCheck` summary
  (pass/fail per category) and memory. Heading: "Copy this and send it with a short note on what you were doing." The
  destination (an issue tracker URL, a Discord or a mail) is the user's choice; until then the panel names none.
- Error notice: the lead's stub adds one line to `W.Safe` calling `ns.ErrorLog(err)` when it exists. ErrorLog keeps the last
  five in `PuzzlesPeonsDB.errors` (capped) and, at most once a session, shows on the window's message line: "Something went
  wrong. /pp report has the details."
- Broken save: when `ns.loadError` is set, the Home problem panel gets two buttons: "Copy the error" (opens the report) and
  "Start a new game" behind a confirm: "Your old save is kept inside the new one, so it can be recovered later." It builds a
  fresh db with `Game.init(nil)` and stores the unreadable table under `db.brokenSave` (with the error and the time). No new
  SavedVariable; the README notes how to recover it.
- `/pp check`'s last chat line points to `/pp report`.

Files: `UI/Report.lua` (new), `Main.lua` (`/pp report`, `/pp guide`, help text, the recovery path in `loadSaved`),
`UI/Screens/Home/Screen.lua` (the problem panel), `UI/SelfCheck.lua` (last line), `tools/qa/shots_report.mjs` (new).

### 7. Esc closes the top panel first, and a keybinding (should; M)

What is missing: Esc closes the whole window even when a panel sits on top, and there is no key to toggle the window.

Why: WoW players expect Esc to back out one layer, as every Blizzard frame does, and a key in the Key Bindings menu is
standard for a game window opened many times a session.

Design:
- MainFrame keeps a stack of open overlays (each panel registers its close function when shown). On Esc with an overlay open,
  the top overlay closes and the window stays; with none, the window closes as now.
- No keyboard capture: with "Stay open" the window stays up in combat, and a keyboard-enabled frame there could swallow keys.
  Instead, while the stack is not empty, MainFrame swaps `PuzzlesPeonsFrame` out of `UISpecialFrames` and a small named,
  invisible catcher frame (`PuzzlesPeonsOverlayCatcher`, a frame that needs a global name, which AGENTS allows) in. Esc hides
  the catcher; its OnHide closes the top overlay, then re-shows the catcher if more remain, or swaps the window's entry back.
  Edits to `UISpecialFrames` are plain table writes. Add "Esc with a panel open, in and out of combat" to CLIENT_CHECKS.
- `Bindings.xml` with a header "Puzzles & Peons" and one binding, "Open or close the window", calling
  `PuzzlesPeons_OnCompartmentClick()`. It needs the `BINDING_HEADER_PUZZLESPEONS` and `BINDING_NAME_PUZZLESPEONS_TOGGLE`
  globals, so the same ticket adds them to the allowed list in AGENTS.md and in the globals lint. The client loads
  `Bindings.xml` from the addon folder by name; this client's behaviour is a CLIENT_CHECKS line.

Files: `UI/MainFrame.lua`, `PuzzlesPeons/Bindings.xml` (new; not listed in the toc, the client loads it by name),
`scripts/test.sh` or its lint script, `AGENTS.md` (the globals line). The panels that register: Away, Ledger, the Home
panels, Release and the pickers call a `UI.PushOverlay(close)` that the stub adds as a no-op first, so each owner can wire it
later without touching MainFrame.

### 8. Version notice between guildmates (should; S to M)

What is missing: when a guildmate's build is newer or older, records drop silently, so a helper or a score just never shows.

Why: after 1.0, players will run mixed versions. "Your guildmate's helper is missing" is a support question the game can
answer by itself.

Design: both requests (`R:` and `Q:`) gain an extra part `a<addon version>`, which old builds already ignore
(`Helpers.lua:91`). On hearing a higher addon version, or a record dropped as `version` or `unknownCreature`, print once per
session: "A guildmate runs a newer Puzzles & Peons (1.1.0). Update to see their helpers and scores." Nothing else changes.
The wire versions stay, so no board mixes old and new scores.

Files: `Core/Helpers.lua`, `Core/Tournament.lua`, `UI/HelperNet.lua`, `UI/TournamentNet.lua`, their tests.

### 9. Measure the save after months of play (should; S)

What is missing: no number for SavedVariables size. Everything is capped except the collection, which keeps every duplicate.

Why: a 1.0 player plays for months. A slow `/reload` or a multi-megabyte file is hard to fix after the fact.

Design: `tools/qa/sv_size.lua` runs the economy model (`tools/qa/review78_economy.lua` plan `20x1` and a 45-hour plan) and
reports the collection count, spare copies and serialized size of `db` in WoW's SavedVariables format at hours 10, 20 and
45. Write the numbers to NOTES. If the collection passes about 1,000 entries, open a design ticket (an auto-release offer,
a spares cap, or a stack count per creature line); don't decide it here.

Files: `tools/qa/sv_size.lua` (new), `NOTES.md` line (lead).

### 10. Smaller should items

- **#117 creature tooltips.** Already a ready ticket and from the client playtest. It owns `UI/Cards.lua`, `D.creatureTooltip`
  and `Battle._cardTooltip`. M.
- **Release notes in "What's new".** The away page should open with the release's lines, "New in 1.0.0:" then up to four
  short items, from `CHANGELOG`'s top entry kept as data (`Content/Changelog.lua`). Every save should see it once, which
  means bumping `Onboarding.AWAY` (`Core/Onboarding.lua:28`; line 142 keys the caps notice off it, so the bump keeps that
  check). T3 owns the page and the data; T2 owns `Onboarding.lua` and makes the bump. S.
- **Fix the three broken screenshot sets** (`shots_wave8`, `shots_review`, `shots_candles`). Maintainers rely on
  `shots_all.sh`. S.

## Tickets

### Before the wave: T0, a lead stub commit (S)

New files need toc lines, and several tickets need a hook in a shared file. One small commit avoids every overlap:
- toc lines and empty modules for `Content/Help.lua`, `Content/Changelog.lua`, `UI/Data/Help.lua`, `UI/Data/Finale.lua`,
  `UI/Screens/Help.lua`, `UI/Finale.lua`, `UI/Report.lua` (each with `local ADDON, ns = ...` and its table:
  `ns.Screens.help`, `ns.FinaleUI`, `ns.ReportUI`). `tests/loader.lua` reads Core and Content from the toc, so it needs no
  change;
- `W.Safe` calls `ns.ErrorLog(a)` when it is set (`UI/Widgets.lua:47-49`);
- `UI.PushOverlay(close)` and `UI.PopOverlay()` as no-ops in `UI/MainFrame.lua`;
- `help` in `NAV_SCREENS`.

Shared docs: tickets put their DESIGN, NOTES and CLIENT_CHECKS lines in their final report, and the lead merges them after
the wave. No ticket edits those three files.

### The wave: six tickets that run in parallel, plus #117

Each runs `bash scripts/test.sh`, `node tools/qa/textfit.mjs`, `node tools/qa/scenarios.mjs` and its own screenshots at
1.0 and 0.64. `tools/qa/scenarios.mjs` belongs to T1 only. The other tickets add their checks in new `tools/qa/*.mjs` files
and report any scenario that breaks to the lead without editing it. Keep every QA-matched label.

| Ticket | Findings | Owns (no file in two rows) | Size |
|---|---|---|---|
| T1 Settings, keys and Esc | 5 (#118), 7; the Help "?" title-bar button and Settings' "How to play" and "Report a problem" buttons (they call `UI.Show("help")` and `ns.ReportUI.Show()`) | `UI/Screens/Settings.lua`, `UI/MainFrame.lua`, `PuzzlesPeons/Bindings.xml`, `Core/Combat.lua`, `Core/Game.lua`, `Core/Save.lua`, the move-time tests, `tools/qa/scenarios.mjs`, `scripts/test.sh` and its lint, `AGENTS.md` | L |
| T2 How to play | 4; the `Onboarding.AWAY` bump for 10 | `Content/Help.lua`, `UI/Data/Help.lua`, `UI/Screens/Help.lua`, `UI/Data/Features.lua`, `UI/Screens/Starter.lua`, `Core/Onboarding.lua` (`Game.replayTutorial`, the AWAY bump) and its tests, `tools/qa/shots_help.mjs` | L |
| T3 Finale and release notes | 2, 10 (What's new page and data) | `UI/Finale.lua`, `UI/Data/Finale.lua`, `UI/Screens/Results/Screen.lua`, `UI/Away.lua`, `UI/Toasts.lua`, `Content/Changelog.lua`, `tools/qa/lib.mjs`, `tools/qa/shots_finale.mjs` | M |
| T4 Problem report and recovery | 6 | `UI/Report.lua`, `Main.lua`, `UI/Screens/Home/Screen.lua`, `UI/SelfCheck.lua`, `tools/qa/shots_report.mjs` | M |
| T5 Net versions and save size | 8, 9 | `Core/Helpers.lua`, `Core/Tournament.lua`, `UI/HelperNet.lua`, `UI/TournamentNet.lua`, their tests, `tools/qa/sv_size.lua` | M |
| T6 Release packaging | 3, 10 (screenshot sets) | `scripts/release.sh`, `.pkgmeta`, `CHANGELOG.md`, `LICENSE`, `README.md`, toc header lines, `tools/qa/shots_wave8.mjs`, `shots_review.mjs`, `shots_candles.mjs` | M |
| #117 tooltips | 10 | as the issue says: `UI/Cards.lua`, the creature tooltip builder in `UI/Data*`, `Battle._cardTooltip`'s file | M |

Order and dependencies:
- **First:** T0.
- **Run together:** T1 to T5 and #117. No file appears in two rows. T2's Help topics and T4's report read existing data only.
- **Must wait:**
  - T6 drafts `release.sh`, `.pkgmeta` and the README structure in parallel, but its CHANGELOG, README feature lines and the
    1.0.0 version bump land last, after T1 to T5 merge. It also waits on the user's license choice and store choice for
    `LICENSE` and the X- fields.
  - T3's Credits button inside Help is a one-line follow-up after T2 and T3 both merge (or T2 calls `ns.FinaleUI.Show` if it
    exists).
  - The finding 1 client pass runs on the merged wave and decides whether 1.0 ships or a fix wave follows. #115 stays open
    until a client record arrives.
- **NOTES.md:** the lead writes it after the merge, so it is in no ticket.

### Decisions for the user

1. License, and whether the repo or a store page goes public (CurseForge, Wago, or a GitHub release). This blocks LICENSE, the
   X- fields and where `/pp report` tells players to send reports.
2. The credits line on the Finale: "the Puzzles & Peons contributors" or names.
3. When the real-client pass happens. It is the one must item an agent can't do.
