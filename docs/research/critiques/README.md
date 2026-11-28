# Critiques and playtests

Written reports behind the design revisions in `../../DESIGN.md` (History) and the checks in `../../CLIENT_CHECKS.md`.
They are copied as they were written, so file names, line numbers and screenshot names inside them refer to the tree at that time.
The screenshots and logs they cite were not kept (they lived in `_scratch/`, which is gitignored); regenerate views of the current UI with `tools/qa/shots_all.sh`.

| File | What it is | Led to |
|---|---|---|
| `progression.md` | Method notes for the progression critique (sim configurations, team benchmarks, levelling journeys). Its scripts and raw tables were not kept | Revision 2: contracts, camp XP, catch-up training, medals |
| `playtest-1.md` | First-hour playtest in the emulator with the Peon squad (diary, findings, what worked) | Revision 3: supplies, three-move tutorial, shield plates, defeat tips, Next line |
| `playtest-2.md`, `playtest-2-diary.md` | Second playtest after Revision 3 (report and a run-by-run diary) | Revision 3.1: tutorial enemy by leader attribute, Ogre Wall opener, hints off the board, named recruits |
| `ui.md` | UI critique findings (status overflow, preview numbers, intent text size, attribute advantage, results) | Revision 3 shell and polish passes |
| `wow-fit.md` | Review of how the addon sits alongside normal WoW play: combat auto-hide, sounds, taint, camera, memory | The WoW-fit section of `../../CLIENT_CHECKS.md` |
| `2026-11-24-whole-game-review.md` | Whole-game review (#78): a new player's first hour and a veteran's first open through the real UI, and a 10-hour economy model. Its scripts are `tools/qa/review78_*` | Tickets from its top 10 |
| `2026-11-26-whole-game-review-2.md` | Whole-game review 2: the first hour, late-game sessions from the economy model's saves through the real UI, a wave 9 veteran, the finished player, 45 hours of economy, and the Kobold endgame and late-pacing investigations | The review 2 fix wave |
| `2026-11-27-ui-audit.md` | A UX audit of every screen at scale 1.0 and 0.64, for a new, a mid and a late save, ranked by harm | The UI pass tickets |
| `2026-11-27-release-audit.md` | The 1.0 readiness audit: what a finished addon game and its maintainer need, present, partial or missing | The 1.0 tickets |

The feel experiments (`critique-feel`) produced only data and no written report, and Revision 1's design critique has no surviving report; the decisions they led to are in DESIGN's History.
