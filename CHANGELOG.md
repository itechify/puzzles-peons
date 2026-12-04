# Changelog

## Unreleased

### Fixes

- A report from the game ([#115](https://github.com/itechify/puzzles-peons/issues/115)) showed the battle screen still
  marked as closing while the window was open. Left that way, the next move could leave the board stuck for a couple of
  seconds. The screen now clears that mark when it shows again or when your next move starts, and records how it got
  there: the battle screen's last few shows and hides. If the board ever stops, `/pp report` includes that list.
- A damaged run in progress no longer stops your whole save from loading
  ([#130](https://github.com/itechify/puzzles-peons/issues/130)). Only that run is lost, as with any other run the
  addon cannot read.

## 1.0.0 (2026-11-27)

The first full release. Your save from any 0.x build carries over.

### Dungeons and zones

- Twenty dungeons in one chain, from Elwynn Forest and Hogger to Blackrock Depths, where Emperor Thaurissan and Princess
  Moira wait at the end. Each has a Heroic version that opens with its Cleared medal.
- Thirteen optional zones beside the dungeons, in the Eastern Kingdoms and Kalimdor, each a short chain of stages with a
  named rare or quest boss at the end.
- The Proving Grounds, a scored dungeon with grades from C to S.
- New: clear Blackrock Depths and the game shows you an ending. Help's Credits topic shows it again.

### Systems

- Three starter squads (Murloc, Kobold and Peon), evolutions, awakenings, limit breaks, latents and assists.
- A team of five plus a borrowed helper from your guild or friends.
- Candles, earned by playing WoW, for recruit draws, continues and the Candle shop. Nothing is sold.
- Daily dungeons, the Bounty Board, Feats, the Innkeeper's Ledger and nine holiday events.
- Weekly Ranking Tournaments with guild and friend boards. Prizes come from your grade. A place on the board pays
  nothing, since anyone can send a made-up score, and a right-click on a name hides that player from your board.
- New: if a guildmate runs a newer version, you get one chat line a session telling you to update.

### Quality of life

- How to play: a Help screen with every rule, the numbers included. Open it with the "?" in the title bar, `/pp guide`
  or Settings. It can also replay the tutorial floor.
- `/pp report` builds a problem report you can select and copy. Settings has a Report a problem button too.
- When the addon catches an error, a notice strip at the top of the window says so.
- A save that will not load is no longer replaced. You can copy the error, or start a new game and keep the old data
  inside it.
- Esc closes the top panel first, then the window. A new key binding opens and closes the window.
- Move time is 6 seconds for everyone, and the Move time setting is gone. Team effects still add or take away time.
- Creature tooltips are laid out in sections with a blank line between them: the name and level, the stats with
  coloured labels, then each skill with its cooldown or status on the right.
- What's new lists these changes the first time you open the window after updating.

## Before 1.0

The 0.x builds grew in waves through November 2026. After the Puzzle & Dragons parity pass there were seven dungeons
with Heroic versions, awakenings, enhanced orbs, limit breaks, Candles and guild helpers. Later waves added
stage chains, Adventurer Rank, the team of six, the zones, daily dungeons, holidays, Kalimdor, the Scarlet Monastery and
the long-game curves. The endgame from Zul'Farrak to Blackrock Depths came last, along with Ranking Tournaments. Two
whole-game reviews and a UI pass then reworked the Next line, the away page, Home and the Team screen.
