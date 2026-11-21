# Puzzle & Dragons (PAD) UI research, for a UI polish pass

Purpose: interaction patterns to borrow for an original orb-matching RPG addon (6x5 board, drag-swap
with a move timer, combos, 5 creatures + helper, floors with enemy turn countdowns). We borrow patterns
only. No GungHo art, monster names or text are reused.

## Source quality note (read first)

Web access during this pass was limited. Most primary PAD sources were unreachable or returned errors:
puzzledragonx.com (DNS failure), pad.fandom.com (HTTP 402), padwiki.com (domain parked), reddit.com
(blocked for the fetch tool), the Instructables beginner guide (empty body). Claims below are therefore
tagged as one of:

- **[V]**: confirmed by a fetched page, with the URL.
- **(recall, unverified)**: from general knowledge of the game or common sense, not confirmed in this pass.
  Treat as hypotheses to check with a screenshot or video before copying exactly.

Sibling products matter: "Puzzle & Dragons Gold" (a Switch PvP game) and "Super Mario Bros. Edition"
(3DS) are different games. Where a source describes those, it is labelled as such and is only weak
evidence for the mobile game's UI.

Second pass (retry): web.archive.org is blocked for the fetch tool in this environment ("unable to fetch"),
fandom still returns HTTP 402, and many guide sites return 403/404/500. Only a few extra pages were readable
(listed below). Items that stay "(recall, unverified)" could not be sourced and need a screenshot or video.
One source conflicts with the rest: Kotaku (https://kotaku.com/puzzle-dragons-how-to-five-tips-for-attaining-puzzle-1443091083)
says there is "no time limit" on a move, which contradicts the 5 second window in the Wikipedia mirror. It is
a 2013 article about the early game; treat the mirror as correct and the Kotaku line as outdated or loose.

Fetched sources used:

- Wikipedia article (mirror): https://handwiki.org/wiki/Software:Puzzle_&_Dragons
- Wikipedia article: https://en.wikipedia.org/wiki/PazuDora (search snippet only; direct fetch 403)
- Gamezebo walkthrough: https://www.gamezebo.com/walkthroughs/puzzle-dragons-walkthrough/
- Mario Wiki, PAD Super Mario Bros. Edition: https://www.mariowiki.com/Puzzle_%26_Dragons:_Super_Mario_Bros._Edition
- Pocket Gamer tips (SMB Edition): https://www.pocketgamer.com/articles/065731/top-tips-for-puzzle-dragons-z-super-mario-bros-edition/
- Big Boss Battle review of PAD Gold: https://bigbossbattle.com/puzzle-dragons-gold-review/
- iMore review of PAD Gold: https://www.imore.com/puzzle-and-dragons-gold-nintendo-switch-review
- Mantastic PAD FAQ: https://mantasticpad.com/2018/03/29/puzzle-and-dragons-frequently-asked-questions/
- Official US notice page (skill text display bug): https://www.puzzleanddragons.us/info/notice-regarding-a-display-issue-with-certain-skill-and-leader-skill-descriptions/250605
- Official US Ver.19.8 update post (Options > System toggles, Monster Box buttons, Rematch toggle):
  https://www.puzzleanddragons.us/single-post/ver-19-8-update
- Community collaborative guide ("Puzzle & Dragons - A Collaborative Community Guide", Google Doc):
  https://docs.google.com/document/d/e/2PACX-1vTe0RFt3wNHjFTdehvaGqHyQZUdOizKDxpdRGhd4GN8eXWvYMBno6ZsNoyZoz26h7lNyBU_IvXW0gvP/pub
- Kotaku tips: https://kotaku.com/puzzle-dragons-how-to-five-tips-for-attaining-puzzle-1443091083
- GameZone 6.4.2 patch note (search snippet only, page unreachable): https://gamezone.dev.playwire.com/news/puzzle-dragons-update-6-4-2-is-live-patch-notes-here/amp
- Gachazone guide: https://gachazone.com/puzzle-and-dragons-player-skill-quests-strategy-guide/ (only "Menu > Options > Skills")

---

## 1. Battle screen layout

Layout
- Screen is split vertically: enemies on top, the player's team and HP in the middle, the 6x5 orb grid
  at the bottom. [V] https://handwiki.org/wiki/Software:Puzzle_&_Dragons
- Team monsters sit directly above the orb field. [V] https://www.gamezebo.com/walkthroughs/puzzle-dragons-walkthrough/
- The 3DS Mario edition uses the same idea across two screens: enemies on the top screen, 6x5 grid on the
  bottom. [V] https://www.mariowiki.com/Puzzle_%26_Dragons:_Super_Mario_Bros._Edition
- Enemy HP bar sits under each enemy; one shared team HP bar (a single bar for the whole squad, number
  "current/max") sits between the portraits and the board, so the eye travels enemy -> team -> board.
  (recall, unverified)

Enemy turn countdown
- Each enemy has a counter that drops by one after each player turn; at zero it attacks and resets.
  [V] https://www.mariowiki.com/Puzzle_%26_Dragons:_Super_Mario_Bros._Edition
- Gamezebo describes it as an "in X" indicator (X = moves until attack). [V] Gamezebo URL above.
- The countdown only advances once you move an orb, so the player can plan freely first. [V]
  https://www.pocketgamer.com/articles/065731/top-tips-for-puzzle-dragons-z-super-mario-bros-edition/
  (SMB Edition; the mobile game's timer starts on first touch, per Wikipedia mirror above.)
- A turn that does not end in a match advances enemy counters one extra step. [V] Mario Wiki URL above.
- Counter is shown as a small number badge near the enemy, usually coloured/escalating as it nears 1
  (red at 1). (recall, unverified)

Move timer while dragging
- Move window is 5 seconds from first touch, adjustable by team and enemy skills. [V]
  https://handwiki.org/wiki/Software:Puzzle_&_Dragons
- A "Timer Reduce" status shortens it. [V] Mario Wiki URL above.
- Buff/debuff types include "Move time increase/decrease", and Time Extend awakenings give more time. [V]
  community guide URL above. (How the timer is drawn is still unsourced.)
- Display is a horizontal bar over/above the board that drains while dragging, with a different colour
  when extended; it appears only while an orb is held. (recall, unverified)
- The timer is hidden/idle before first touch, so the idle player is not pressured. (recall, unverified, but
  consistent with the "doesn't tick until you move" evidence above)

Combo display
- A "Combo N" label appears on screen after each match. [V, weak: a comment in]
  https://mantasticpad.com/2018/03/29/puzzle-and-dragons-frequently-asked-questions/
- The counter increments with each matched group during skyfall cascades, near the board, and ends with a
  bigger tally. (recall, unverified)
- Attack numbers "bounce around" as damage is calculated (PAD Gold). [V] https://www.imore.com/puzzle-and-dragons-gold-nintendo-switch-review

Damage and attribute
- Each team member's attack number pops above its portrait, in that member's attribute colour, after the
  board resolves; a subset of orbs of a colour feeds that member. (recall, unverified)
- Attribute is shown by colour: card frame colour, an orb-type icon in a corner, and a secondary-attribute
  icon in the opposite corner. [V] Mario Wiki URL above (SMB Edition).
- Attribute advantage is a rock-paper-scissors wheel (fire>wood, water>fire, etc., light/dark mutual),
  and the Mario edition page does not describe a dedicated on-screen advantage indicator. [V] Mario Wiki.
  The mobile game shows only the damage number scale, not an arrow. (recall, unverified)

Enemy status icons
- Enemy skills show text in the battle log/banner when used; persistent states (shield/absorb/poison-like)
  appear as small icons near the enemy or a message. (recall, unverified; PADX only lists the effects as text,
  see search result https://puzzledragonx.com/en/mission.asp?m=4273)

Skill ready and skill turns
- A portrait flashing and raised up means its active skill is ready; tap to fire. (recall, unverified for
  the mobile build. A second-pass search found no source for the PAD ready cue, and whether firing a skill
  asks for confirmation is also unsourced. The community guide only says active skills can be used in
  dungeons and that same-type buffs do not stack, the last one used replacing the earlier. [V] community
  guide URL above.)
- PAD Gold (different game): portraits highlight when charged and a tap shows turns left to charge or
  fires the skill. [V] https://bigbossbattle.com/puzzle-dragons-gold-review/
- The active skill timer is a turn counter; using a skill resets it to its max; haste moves it forward,
  delay moves it back. [V] https://mantasticpad.com/2018/03/29/puzzle-and-dragons-frequently-asked-questions/
- Skills only charge on turns that end in a match; player cooldowns stay flat on a no-match turn.
  [V] Mario Wiki URL above (SMB Edition; mobile behaviour unverified).

Tap and hold for info
- Tapping an enemy sets it as the attack target. [V] https://handwiki.org/wiki/Software:Puzzle_&_Dragons
  and Gamezebo URL above.
- Tap/hold on enemy or portrait for a detail popup (skills, resistances, leader skill). (recall, unverified)

---

## 2. Pacing and juice

Order after the player lifts the orb (general shape; exact timings unverified)
1. Orbs matched are cleared with a flash; remaining orbs fall; new orbs skyfall. [V: matched orbs
   removed, others fall and "skyfall combos" occur, https://en.wikipedia.org/wiki/PazuDora fetched via
   summary]
2. Combo label increments per group as each clears (recall, unverified).
3. When cascades end, each team member attacks in portrait order; attack numbers fly to the enemy
   (recall, unverified; PAD Gold shows bouncing numbers, see iMore URL above).
4. Enemy HP bar drains, then death/fade; remaining targets are hit in order (recall, unverified).
5. Enemy counters tick down; an enemy at zero plays its attack, flashes the screen, and the team HP bar
   drops with a damage number (recall, unverified).
6. Returns to the idle board; the timer bar waits for the next touch (recall, unverified).

Rules that affect feel
- Matching five or more orbs hits all enemies; heart orbs heal. [V] https://handwiki.org/wiki/Software:Puzzle_&_Dragons
- More combos in one turn multiplies damage. [V] same URL.

Skip and fast-forward
- A combo skip option exists and can be turned on in Others > Options, or from the in-dungeon Menu button
  during a solo dungeon. [V] community guide URL above. Verified menu paths: Others > Options > Dungeon (color
  blind mode), Others > Options > System (Manage Boxes, Continue Confirmation, Game Over Confirmation),
  "Menu > Options > Skills" (Gachazone). A general animation-speed setting is (recall, unverified).

Call-outs, shake, banners
- Combo-count call-outs scale with size of chain (bigger text, colour change, shake at high counts),
  floor start banners ("Battle 2/5"), a boss "WARNING" banner, floor-clear and dungeon-clear screens
  with a rewards tally (coins, exp, drops) are all standard in the game. (recall, unverified; verify with video)
- Pocket Gamer notes the 3DS edition shows a debriefing previewing enemies and orb types before a
  dungeon. [V] https://www.pocketgamer.com/articles/065731/top-tips-for-puzzle-dragons-z-super-mario-bros-edition/

---

## 3. Out-of-battle screens

Dungeon select
- Dungeons come in tiers: Normal, Technical (enemy skills and board changes), Special (limited time),
  Coin, Challenge, Ranking, Multiplayer. [V] https://handwiki.org/wiki/Software:Puzzle_&_Dragons
- Enter Dungeon screen has a Rematch toggle that skips the Floor and Helper selection screens after the
  reward screen; it resets to off when the app restarts. [V] https://www.puzzleanddragons.us/single-post/ver-19-8-update
- Dungeons cost stamina, scaled to difficulty and rank; stamina regenerates over time (1 per 3 minutes
  per the FAQ). [V] https://handwiki.org/wiki/Software:Puzzle_&_Dragons and Mantastic FAQ URL above.
- Dungeon > floor list with stamina cost, a "NEW"/event badge and cleared marks is the standard
  list pattern. (recall, unverified)
- The 3DS Mario edition uses a world map with branching paths marked by orb colours, and a debriefing
  that previews enemies and orb types. [V] Mario Wiki and Pocket Gamer URLs above.

Team select and confirmation
- A team is a leader plus four team members (leader in the leftmost slot); players save multiple teams
  (starting with six). [V] Mario Wiki and Wikipedia mirror above.
- Kotaku confirms you "have the option to bring along a Helper Monster" on entering a dungeon. [V] Kotaku URL
  above. Teams are a leader, four subs and a friend leader. [V] community guide URL above.
- Before entering a dungeon you pick a helper (a friend's or other player's monster) who fills an
  attribute gap and, by selection, earns friend points. [V] Gamezebo URL above.
- Team cost limit caps what can be fielded; the limit rises with player rank. [V] Mantastic FAQ.
- The confirmation view shows leader skill text, summed HP/RCV and attribute composition, and a
  "start" button with the stamina cost. (recall, unverified)
- Team editor: drag cards into slots; cards on another team show a marker; sort has many options and
  attribute filters. [V] Mario Wiki URL above (SMB Edition).

Monster box
- Sorting with nine sort options and attribute filters (SMB Edition). [V] Mario Wiki.
- "Plus" bonuses are marked with a star in sorting (SMB Edition). [V] Mario Wiki.
- Box folders require turning on "Manage Boxes" under Options > System. [V] Mantastic FAQ, and community guide
  (Others > Options > System > Manage Boxes). With it on, a tab bar appears: All, Not Set, two renamable custom
  boxes, and automatic Evo Material, Awakening Material and Enhancement Material tabs. [V] community guide.
- Current Monster Box has a [Change Order] menu (sort) with a [Useful] section (renamed from [Special]) and a
  [Group] button (replaced [Awoken]); multiple favorites can be set at once from Box or Edit Team via
  [Change Order] > [Useful] > [Set Favorites]. [V] https://www.puzzleanddragons.us/single-post/ver-19-8-update
  The full list of sort keys and filters is (recall, unverified).
- Cards show an attribute frame, level and plus values on the card. (recall, unverified)

Monster detail and evolution
- Detail page lists stats, leader skill, active skill with turn counts, awakenings and evolution routes.
  (recall, unverified)
- Power-up fusion consumes duplicate monsters to level a target; evolution is a separate action.
  [V, partial] Gamezebo URL above.
- 3DS edition: L/R switches evolution options in the evolution machine. [V] Pocket Gamer URL above.

---

## 4. Usability

- A Color Blind Mode toggle exists at Others > Options > Dungeon; it modifies the hues of colour orbs to aid
  recognition (added in 6.4.2). [V] community guide URL above; GameZone 6.4.2 snippet. No source says it adds
  symbols, so the verified feature is a hue change only.
- Options also hold a combo skip toggle (see section 2), Continue Confirmation (off by default) and Game Over
  Confirmation (on by default; off skips the re-confirm dialog) under Options > System. [V]
  https://www.puzzleanddragons.us/single-post/ver-19-8-update
- Move trail / path line: some players want a path hint and some versions show where the orb has
  travelled. (recall, unverified)
- Confirmation dialogs guard continuing after defeat and game over (see above). Others, such as stamina
  spending, fusion/evolution and monster release, are (recall, unverified).
- Tutorial: first dungeons use highlighted hints and forced-first-moves. (recall, unverified)
- Replay/redo: an "auto-continue/retry" after defeat with a stone cost is a monetised pattern. Do not copy;
  we should offer a free retry. (recall, unverified)
- Official data bug example: wrong skill text displayed for two monsters, fixed within a day. [V]
  https://www.puzzleanddragons.us/info/notice-regarding-a-display-issue-with-certain-skill-and-leader-skill-descriptions/250605
  Lesson: derive skill text from data, not hand-typed strings.

---

## 5. Criticisms and praise

Criticisms
- Timer too short, hectic and stressful, board too small (PAD Gold, but same design core). [V]
  https://www.imore.com/puzzle-and-dragons-gold-nintendo-switch-review
- Health shown in depleting segments can waste a strong hit if a sliver remains (PAD Gold). [V]
  https://bigbossbattle.com/puzzle-dragons-gold-review/
- Menu-heavy outside battle with little content variety (PAD Gold). [V] same URL.
- Monetisation pressure ("coercive monetization") is the most cited design criticism of the franchise. [V]
  https://handwiki.org/wiki/Software:Puzzle_&_Dragons (reception section)
- Leader/skill text readability and skill stacking is a recurring community complaint (recall, unverified;
  Reddit was not reachable).

Praise
- Custom combo and skill animations add variety (PAD Gold). [V] bigbossbattle URL above.
- Clear colourful layout and per-portrait skill highlight (PAD Gold). [V] same URL.
- Free-think time before first touch (timer idle) lets the player plan. [V] Pocket Gamer, Wikipedia mirror.
- Won a CEDEC Game Design award in 2012. [V] https://handwiki.org/wiki/Software:Puzzle_&_Dragons

---

## Ranked recommendations for a small addon window (~800x600, mouse input)

1. Fixed vertical stack: enemies top, team portraits + one shared HP bar middle, board bottom. Why: matches
   the proven scan order and fits a short window.
2. Timer bar over the board that exists only while an orb is held, and does not run before first press.
   Why: removes pressure while planning; reads instantly.
3. Colour the timer bar by remaining time (and flag extended time). Why: peripheral-vision feedback while the
   mouse is busy dragging.
4. Enemy countdown as a big numeric badge on each enemy, tinted urgent at 1, plus a "no-match turn advances
   it" tooltip. Why: it is the core pressure readout; players check it every turn.
5. Per-group "N Combo" pops placed beside the board, scaling in size with count. Why: makes cascades
   legible and rewarding.
6. Resolve in fixed order: clear, cascade, per-member attack numbers above portraits, enemy hit, enemy
   attack. Why: predictable cause and effect; core already returns an ordered event log.
7. Attack numbers tinted by attribute and flying to the target enemy. Why: shows which member did what
   without a log.
8. Portrait "skill ready" glow plus an always-visible small turns-remaining number; click to cast. Why:
   removes hover dependency and fixes the most common clarity complaint.
9. Click-to-target enemy with a clear selection ring, and hover/hold tooltip with enemy skills and status.
   Why: mouse hover is cheap and replaces mobile long-press.
10. Status icons with turn numbers under the enemy (shield, absorb, poison style), one tooltip each. Why:
    hidden effects feel unfair.
11. Skip/fast-forward button and a "speed" setting, with the state already committed before playback.
    Why: matches the committed-state rule and respects repeat players.
12. Floor banner ("Floor 2/5"), distinct boss "WARNING" banner, then floor-clear tally and a rewards
    reveal row by row. Why: gives rhythm and milestones cheaply.
13. Dungeon list: dungeon > floors with cost, cleared check, "NEW" badge, and enemy/orb preview before start.
    Why: lets the player pick a team intelligently.
14. Pre-dungeon confirmation: leader skill text, total HP/RCV, attribute coverage, helper pick, one Start
    button. Why: fewer failed runs from misconfigured teams.
15. Accessibility: PAD itself ships only a hue-shift Color Blind Mode [V], so this is our own call: orb symbols on top of colour, a trail line showing the drag path, and sound/animation
    toggles in a small options panel. Why: colour-only orbs exclude colour-blind players and the trail
    helps verify the path under a timer.

Evidence changes to the ranking (second pass): item 11 gains support (PAD has a combo skip toggle, also
reachable from the in-dungeon menu). Item 15 is softened: the verified PAD feature is a hue-shift colour-blind
toggle, so symbols and a trail line are our additions. Items 8 and 14 stay but rest on recall: the skill-ready
cue, whether firing a skill asks for confirmation, and the team-confirmation layout are still unsourced.
PAD verifies toggleable Continue/Game Over confirmations, so offer a similar option for spending a retry.
