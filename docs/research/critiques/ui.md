# UI critique: Puzzles & Peons (emulator renders, Fengari/Chrome headless)

Shots: _scratch/critique-ui/shots (stock), shots2 (tooltips, statuses, boss, results, settings), shots3 (turn timeline g-tNNNN, ms after release), shots4 (menu, abandon results).
Scripts: shots2.mjs (+mk.mjs/body.txt generate it), pacing.mjs.

## A. Combat clarity (confusing for players)
1. Status overflow hides info. Enemy slots show max 2 statuses, team bar max 4 (Battle.lua:463 `for k = 1, 2`, :589 `for k = 1, 4`). d1-statuses-reaper.png: Foe Reaper is Guarded + Absorbs Fire + Enraged, only the first two draw; team has poison, haste, shield, moveBonus, buff, the "Empowered" buff is missing.
2. Team status chips are bare icons + "2t" (d1/d3). Haste (a debuff that shrinks the move window) uses a lightning-bolt and the word "Hasted" reads as a buff. Bound/Blight have no legend at all.
3. Card preview numbers (Battle.lua:1160-1175) re-implement the damage formula in UI: base ATK x orb bonus x combo mult. They ignore the x2/x0.5 attribute and leader conditionals, so g-t2300 shows 186/168 on cards, then g-t2800 shows "WEAK! 540" (clamped to remaining HP) and "RESIST 180". Why the turn was strong is never itemized; leader skill never reports "active".
4. Hit numbers for several attackers land at one point (x jitter depends only on enemy index, Battle.lua:1253), so they overlap; overkill is clamped so the number looks like HP.
5. Intent text 9 px, two lines max (104 px wide, 24 px high, Battle.lua:452): "Kidney Shot: binds <creature name>, 2 turns" truncates. No lethal warning: d4-vancleef shows "Cutthroat: 560 dmg" vs 403 HP with the same colour as "Bite 21 dmg". Intent is pre-mitigation (shield, leader DR) so the number can lie low/high.
6. Attribute advantage appears only while dragging, only for the held colour (x2 / x0.5 at 11 px). Enemy tooltip says nothing about "weak to Frost". A new player cannot learn the cycle before the first drag.
7. Timer bar replaces the team HP bar during the drag (shot 06), the exact moment the player decides between heal and attack.
8. Actives: ready state is a pulsing ring and "READY" text that collides with the card border / HP bar (c1). Use needs two clicks with no on-screen prompt after the tooltip.
9. Results (e2, s2-abandon): banner, gold, XP bars, recruits. No "why": no last-hit summary, damage taken, best combo, remaining HP, killer name, no cause of defeat. XP rows draw identical purple bars; abandoned run shows empty black bars.
10. Onboarding: 3 hints on floor 1 only (Dungeons.lua:41), nothing for actives, leader skills, advantage, blight, bind, poison, boss telegraphs. Statuses appear first as a floating word in combat.

## B. Polish
1. BOSS tag clipped under the header (c1, d1, d4): tag sits above the name at slot top -4 with the stage clip at the header edge.
2. Battle uses raw SetFont(FRIZQT, 9-11) everywhere while shell screens use GameFont objects; 9 px intent/status/HP text becomes ~6 px at the 0.7 window minimum.
3. Tooltip anchors cover the target they describe (c2, c3, d2: over the enemy name/header).
4. "N Combo!" board text renders beneath falling orbs and is faint (g-t0700, z-t2200).
5. Dead space under 4-member team on Results (e2) and Home helper "+" slot unexplained (slot 5, "Empty slot / Add a creature").
6. Settings text "Reduced = twice the speed" but code is x0.65-0.7 (Battle.lua:81, BoardView.lua:75).
7. Leader skill text everywhere is "Murloc ATK x2, HP x1.3" (always-on); DESIGN Revision 1 says leaders ask something of the board; the UI has no place to show a conditional.

## C. Pacing (playthrough.mjs lock 4.1-5.2 s median; pacing.mjs breakdown)
Serial costs per move: board resolve ~1.6-2.5 s (async step 1202), combo banner 0.55, each attack 0.32 serial (Battle.lua:1279), each kill 0.45, countdown 0.12 per enemy, each enemy action 0.55 (+0.18/extra hit), floor clear 1.0 + floor start 0.7. First damage appears ~2.5-2.8 s after release (g-t2800).
Fixes: parallelise attacks (stagger 0.06), banner non-blocking, kills non-blocking, floor transition 0.5 total and banner only for bosses, board timings (pop .16->.10, comboStagger .16->.08, afterCombos .10->.04, fallBase .10->.07, fallPerCell .05->.035, cascade speed ramp 1.0,.85,.7,.6), enemy action .55->.35, and let mouse-down on the board skip the rest and start the drag (the skip catcher swallows the first click). Target median <= 2.2 s, <= 3 s with a floor change.

## Corrections after verification
- Real defeat capture: shots5/y-defeat-t6000.png (DEFEAT screen, no cause shown). shots2/f1 and shots3/z-defeat-results are NOT defeats; ignore. Team-status tooltip: shots5/d3b (good: lists all four with turns). shots2/d3 is the reaper tooltip.
- 3 simultaneous enemy statuses are not reachable with current content (max shield+enrage); overflow is latent. Team bar cap of 4 is reachable (poison, shield, haste, moveBonus, buff).
- Bind intent fits two lines (shots5/d6). Intent is pre-mitigation, so it can only overstate.
- Damage amount is clamped to remaining HP in Core/Combat.lua:144 (confirmed).
- profile.tutorial.active / .target exist but no UI reads them (only .drag), so no active/target hints exist.
- Peon squad has distinct portraits (shots-peon/08); the all-identical portraits are the Murloc squad's shared icon.
- PuzzlesPeons/Content/Skills.lua shows as modified in git; not by this review.
