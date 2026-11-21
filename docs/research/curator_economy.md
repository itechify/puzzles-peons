# Curator economy: how it rewards play outside the addon

Source: the installed addon "Curator" 1.15.2 (interface 16001), read only. All paths below are relative to
`Interface/AddOns/Curator/` under the WoW Forever install. Line numbers are from that copy. This document describes
mechanisms and numbers; it copies no code. Curator is all-rights-reserved (CLAUDE.md in its folder), so we borrow ideas
only.

Status tags used throughout: LIVE (active in 1.15.2), DORMANT (code kept, switched off), REMOVED (cut, only comments remain).
Many comments in Curator's source narrate history ("ten times before", "5 a day before"); this document quotes current
constants, not the history.

## 0. Architecture in one paragraph

Curator is a card collector. Play outside the addon fills a "booster bar" (100 points = one booster) and pays a second
currency (rubies). Everything routes through one internal event bus (`ns.Fire` / `ns.On`, Core.lua:690-697): WoW events are
converted to a few activity events (`ACTIVITY kill|quest|objective|explore|level|dungeonDone|raidDone...`, Rewards.lua), and
quests, achievements, talents and the toast layer subscribe. State lives in one account-wide table that is sealed with a
hash at logout.

## 1. Currencies and reward resources

| Resource | Status | Earned by | Buys |
|---|---|---|---|
| Booster bar points (100 = 1 booster) | LIVE | kills, quest steps, quests, exploring, levels (section 2) | One booster of the album of the place you are in (Rewards.lua:27-39, 415-495) |
| Boosters (per album, `db.packs`) | LIVE | the bar; first clear of a dungeon or raid; quest claims; inns | Opened for 8 cards (zone) or 5 cards (dungeon/raid); Collection.lua:13-30 |
| "Rewards to choose" (3 drawn, take 1) | LIVE | each collector level; quests of week/month; bar at max level (4 options) | See table below (Level.lua:341-344, 563, 630-672) |
| Rubies (`db.rubies`) | LIVE | quest claims, game-quest turn-ins, collector levels, achievements, album completion, selling spare cards (section 2) | Talent respec, quest rerolls, tavern rumors, reseller cards, displays (16 boosters), case keys, card appraisal (Rubies.lua:1-23) |
| Collector XP / level 1-100 | LIVE | opening boosters (per card rarity), quest claims, inn stamps (Level.lua:1-60, 165-195) | Each level gives a reward to choose, rubies on claim, talent points |
| Talent points | LIVE | level 5 onward, about one per level to 60, then one per two (Talents.lua:13-24) | Passive bonuses to bar fill, find chance, ruby gain, caps |
| Diamonds | DORMANT | dungeons, raids, battlegrounds (Diamonds.lua) | Displays and cases. Switched off by `ns.DIAMONDS = false` (Core.lua:19); displays are sold for rubies instead (Displays.lua:39-43) |
| Golden boosters / golden quest | PAUSED | a weekly account quest; album completion (Golden.lua:25-48) | `GQ.PAUSED = true` (Golden.lua:48) |
| Cases and keys | LIVE | 1 percent of kills, 4 percent of quest turn-ins; keys bought for rubies (Cases.lua:50-99) | A card from a rarity-ranked case |
| Rested "creatures of rest" | LIVE | time logged out or idle in an inn or capital (Lodging.lua:28-31) | Double find-card chance while they last |
| Timed buffs (xp / ruby / pack / case / luck percent) | LIVE | only gift codes from the author (Gifts.lua:58-61, 1273) | Multiply gains for minutes of play time |

Key numbers (all LIVE unless marked):

- Rubies: 200 per achievement point, 2,500 per collector level plus 20,000 on every 5th level, 40,000 per golden quest
  (paused), completed album 50,000 zone / 100,000 dungeon / 200,000 raid (Rubies.lua:43-51).
- Rubies from a WoW quest turn-in: one ruby per copper of the quest money, minimum 10 (Rubies.lua:59, 407-412), once per
  quest per character (Rewards.lua:1520-1547).
- Prices: booster to choose 2,000 zone / 7,500 dungeon / 20,000 raid, 2 per week (Rubies.lua:62-63, 465-469; sold only at the
  reseller); display of 16 boosters 70,000 zone / 120,000 event / 200,000 dungeon / 600,000 raid (Displays.lua:31, 43);
  reseller card 2,000 to 1,000,000 by rarity, 5 cards per day (Reseller.lua:23, 28); a spare copy sells back for 10 to 600
  (Reseller.lua:37); case key 999 base (Cases.lua:80); talent respec 16,000 base, doubling (Talents.lua:29).
- Dormant diamond schedule if it returns: dungeon 1 (14 per week cap), raid 5 or 10 (once per raid per week), battleground
  2 won / 1 lost (20 per week cap), 5 to start (Diamonds.lua:28-38).
- Reward-to-choose weights: booster 20, rubies 20 (2,000-20,000 in steps of 100), card 20, dungeon booster 10, raid booster
  8, golden 2, three options shown (Level.lua:341-344, 411).

## 2. WoW activities that earn, and how each is detected

All detection is in `Rewards.lua` unless noted. Events registered at PLAYER_LOGIN: PARTY_KILL, CHAT_MSG_COMBAT_XP_GAIN,
QUEST_TURNED_IN, PLAYER_LEVEL_UP, ENCOUNTER_END, BOSS_KILL, UI_INFO_MESSAGE, QUEST_LOG_UPDATE, SKILL_LINES_CHANGED,
ZONE_CHANGED_NEW_AREA, ZONE_CHANGED, ZONE_CHANGED_INDOORS, PLAYER_ENTERING_WORLD, PLAYER_XP_UPDATE (Rewards.lua:1690-1695).
Every registration is wrapped in `pcall`.

Corrections to the usual guesses:

- Kills are NOT read from the combat log. They come from PARTY_KILL (the player or party killed a unit) paired with the XP
  chat line ("X dies, you gain N experience"). Each waits up to 1.5 seconds for its other half, in either order
  (Rewards.lua:48, 1240-1300, 1710-1715). A kill without an XP line is treated as a grey kill and pays nothing. At max level
  (no XP lines), a creature "would give XP" if its level is above the grey threshold (Rewards.lua:978-1020).
- Exploration is the UI_INFO_MESSAGE "zone explored" message (Rewards.lua:1650-1665). The ZONE_CHANGED events only update
  "which album am I standing in" (Rewards.lua:237-262).
- Professions never fill the bar. They only count toward collector quests (Rewards.lua:1609-1645, header lines 4-8).
- Achievements from WoW itself pay nothing: there is no ACHIEVEMENT_EARNED listener anywhere in the addon. Its own
  achievements (album complete, boosters opened, and so on) pay rubies and XP when claimed.
- Rested state: IsResting() polled on a 5 second clock plus PLAYER_UPDATE_RESTING, not the rested-XP API (Lodging.lua:70-76,
  400-425).

| Activity | Detection | Pays |
|---|---|---|
| World kill that gives XP | PARTY_KILL + XP chat line; GUID parsed for NPC id (Rewards.lua:1161-1235, 1240-1300) | 2 bar points; chance to find that creature's card, 1.2 percent common down to 0.05 percent mythic (Rewards.lua:27-30, 50) |
| Dungeon or raid trash | same, inside an instance matched by `GetInstanceInfo` instance id (Rewards.lua:130-150) | 0.2 point; elite 0.5; on its own bar |
| Boss | ENCOUNTER_END (success == 1) or BOSS_KILL, name or id matched to a boss card; encounter journal (`C_EncounterJournal`) used to find the last boss (Rewards.lua:1069-1100, 1342-1440) | 10 points; last boss 30; boss card find chance 3 to 0.3 percent |
| First clear of a place, per character | last boss + `c.cleared[key]` (Rewards.lua:1443-1470) | 1 bonus booster, ignores the weekly cap |
| Quest turned in (WoW) | QUEST_TURNED_IN with questID, money (Rewards.lua:1520-1547) | 20 bar points, rubies by money (min 10), once per quest per character; 4 percent case chance |
| Quest objective progress | QUEST_LOG_UPDATE, then a 0.3 s delayed scan with `C_QuestLog.GetQuestObjectives`; only steps beyond the highest ever seen count (Rewards.lua:1568-1605, 1720-1722) | 4 points per step |
| Place discovered | UI_INFO_MESSAGE explored (Rewards.lua:1650-1665) | 10 points |
| Level up | PLAYER_LEVEL_UP (Rewards.lua:1740-1748) | 40 points |
| Profession skill point | `C_SkillInfo.GetSkillLineInfo` diff on SKILL_LINES_CHANGED (Rewards.lua:1609-1645) | quest progress only |
| Gathering | UNIT_SPELLCAST_SUCCEEDED for "player" only, matched by gathering spell name; fish via LOOT_READY plus `IsFishingLoot` (Quests.lua:1941-2000, 2371-2380) | quest progress only |
| Battleground finished | PVP_MATCH_COMPLETE, or UPDATE_BATTLEFIELD_STATUS with `GetBattlefieldWinner`, or `C_PvP.IsMatchComplete` + `GetActiveMatchWinner`; participation checked through `C_PvP.GetScoreInfoByPlayerGuid` (honorable kill, killing blow or objective) (Quests.lua:2090-2180, 2395-2420) | quest progress, (dormant) diamonds |
| Honorable kill | CHAT_MSG_COMBAT_HONOR_GAIN, target and nameplate scraping for race and class (Pvp.lua:219, 379-390) | quest progress only; the rest of PvP is REMOVED (Pvp.lua:5-13) |
| Inn: talk to innkeeper | NPC_TALK from a gossip hook (Inns.lua:610, UI/Gossip.lua) | 1 stamp per server day; the 7th stamp gives a booster; collector XP 40 per stamp, 200 per full card (Inns.lua:25-37) |
| Rest in inn or capital | IsResting() on a 5 s tick, accrues offline too (Lodging.lua:134-200, 400-425) | 1 rest creature per 288 s, max 300 |
| Time of day / first hour | Talent "Morning Dew" counts the first hour of play per day (Talents.lua:131, 1057, 2691-2702) | +25 percent bar fill |
| Spell casts (discovery quests) | UNIT_SPELLCAST_SUCCEEDED, player only (Quests.lua:1967, 2377) | quest progress |

Collector quests (Quests.lua:60-100 kinds; 234-258 boards) are a daily/weekly/monthly layer over the same activity events.
Boards: 10 daily (200 XP, 25 bar points, 800 rubies), 5 weekly (1,200 XP, 1 booster to choose, 6,000 rubies), 3 monthly
(6,000 XP, 3 boosters, 25,000 rubies), plus dungeon, raid and PvP boards (Quests.lua:234-245). Typical goals: kill 60 creatures
a day, turn in 5 quests, discover 3 places (Quests.lua:60-96). Quests are account-wide: any character's play counts, filtered
by what the account can do (no dungeon boards before level 15, no raid before max level, no PvP before level 10;
Quests.lua:1-15). A quest gives its reward only when claimed. Unclaimed quests are auto-claimed when their period ends
(Quests.lua:1220-1280, event QUESTS_AUTOCLAIMED).

## 3. Pacing, limits and anti-abuse

### 3.1 What is rate limited

- Dungeon bar: at most 45 boosters per server week from dungeons and 5 from raids, counted separately (Rewards.lua:41,
  334-365, 527-575). Past the cap, points on that bar stop filling it and a one-time "Weekly limit reached" toast fires
  (Rewards.lua:365-375, UI/Toast.lua:813). The first clear of each place is exempt. Talents can raise the cap (Talents
  `WeekMax`).
- A dungeon or raid "too low" for the player (its top creature level is grey) gives nothing. The check is skipped if
  creatures in the place gave XP during the visit, because the newer client scales dungeons to player level
  (Rewards.lua:1030-1060, XP_KEEP 7200 s).
- Reward-to-choose boosters from the reseller: 2 per week (Rubies.lua:63).
- Quest rerolls: one per board per cooldown (day / week 7 days / month 30 days), priced at 3x the quest's rubies
  (Quests.lua:1294-1296, 1370-1480).
- Inn stamp: one per server day for the whole account (Inns.lua:327-400). The inn dish: one per day, lasts played minutes.
- Boosters from displays and reseller stock: reseller stock is 5 cards per server day, seeded per collection (Reseller.lua:23).
- Ruby weekly guard: written and tested but emptied (`RB.GUARDED = {}`, Rubies.lua:71-87), so it is DORMANT. When active it
  paid in full up to 4,000 per week, then 25 percent (Rubies.lua:71-83, 209-270).
- Diamond weekly caps (DORMANT, Diamonds.lua:28-38).
- Chance caps: rest, dish and tavern lead find multipliers together are capped at 6 (Lodging.lua:31).

### 3.2 Level scaling and diminishing returns

There is no per-kill diminishing return and no level-difference scaling beyond "grey kills give nothing" (Rewards.lua:991-1020).
The only scaling is talent-based: `BarPoints` multiplies points by a sum of talent bonuses; one rewards kills at or above player
level, one rewards the first hour of play per day, one rewards under-visited zones (Talents.lua:1021-1071). The weekly caps and
the 100-point bar are the real brakes. At max level the bar of the world gives a reward to choose among four instead of a
plain booster (Rewards.lua:503-527, 572-574).

### 3.3 Pity and luck

There is no bad-luck protection. Collection.lua:10-11 says so explicitly: the way to fix bad luck is contracts that turn
duplicates into better cards. A "pity" achievement exists but is earned-only (Achievements.lua:236), and `db.pity` is wiped
at Core.lua:904. `Luck.lua` is statistics only: it records epic, legendary and mythic pulls against expected values (Luck.lua:23-60)
and labels the player "Blessed by the gods / Lucky / Right on the odds / Unlucky / Cursed" using a Poisson comparison
(Luck.lua:119-140). It changes no odds. It is shown on the statistics page. `Rates.lua` builds that statistics page by calling
the same functions the draws use, so displayed odds cannot drift from real odds (Rates.lua:1-12).

### 3.4 Anti-abuse and integrity

- Save seal (Core.lua:356-560): a salted hash of every non-settings field is written at logout (`ns.SealNow`, 529) and
  checked at load (`ns.Tampered`, 541). A mismatch sets `db.edited`, which suspends the addon (Beta.lua:32, 58). The comment
  admits it "stops the edits, not a determined cheater". Numbers are truncated to 12 digits so the game's float round trip
  does not trip the seal (Core.lua:455-530). A companion launcher recomputes the seal and uploads the save to the author's
  website (Export.lua:1-30, 516-532). NOT portable to us.
- Guard.lua (575 lines): snapshots every card and album definition as loaded, before any other addon can run, and re-verifies
  them before each grant and continuously in small steps. If another addon changed them, Curator stops granting anything
  (cards, boosters, XP, rubies) until /reload and says so (Guard.lua:1-35, 396-430). This is tamper resistance against other
  addons, not farming protection.
- Bans.lua: hashed fingerprints of Battle.net tag, collection id and character name; also signed ban lines from a website feed.
  A banned player's addon locks, and other players' addons ignore their messages (Bans.lua:1-60, Comm.lua:1290-1300). The
  installed list is empty (Bans.lua:21). NOT portable.
- Mandatory.lua: each build can lock all older builds by revealing their secrets over whisper; the old build then refuses to
  earn (Mandatory.lua:1-30, 195). Beta.lua `B:Over()` (58) is the master switch: every grant function checks it first. It also
  locks the addon on any client that is not WoW Forever (`ForeverClient`, Beta.lua:45-56).
- Gift codes and market are signed with an RSA key from the author's website and the addon only believes signed content
  (Front.lua:1-12, Gifts.lua:1-30). NOT portable.
- Idempotency of grants (important for us):
  - saved: WoW quest ids per character `c.quests[questID]` (Rewards.lua:1520-1530); first clears per character
    (`c.cleared`, 1443-1470); battleground end flag `c.bgDone`, cleared on a fresh PLAYER_ENTERING_WORLD that is not a reload
    (Quests.lua:2096-2103, 2418-2423); weekly counters `db.dweek` (Rewards.lua:342-362); objective high-water marks `c.obj`
    (1568-1605); skill high-water marks `c.skills` (1609-1645); ruby purchase week counters (Rubies.lua:480-540); quest claim
    flags (`q.claimed`, Quests.lua:1220-1232).
  - session only: boss de-dupe window 120 s (Rewards.lua:798-801, 1346-1349), dungeon-done window 600 s (1341), kill/XP pairing
    1.5 s (48).
- Two "weeks": the dungeon cap follows the server's weekly reset (`C_DateAndTime.GetSecondsUntilWeeklyReset`, Rewards.lua:300-330),
  while quests and rubies follow a custom Wednesday 5:00 Paris clock (Quests.lua:296-460).
- Safe API use: every WoW call is `pcall`-wrapped and every value is tested with `issecretvalue`, because the client can return
  "secret" values in restricted contexts (Rewards.lua:34-52, many).

### 3.5 Safe granting, saves and offline time

- The WoW client writes SavedVariables only on logout or /reload. Curator knows this: it copies the save into a private table
  at load, hides the global, and puts a sealed copy back at PLAYER_LOGOUT (Core.lua:824-870, 949-980). It also has a "save
  now" scroll that triggers /reload, plus a reminder after long play with unsaved gains or after a great pull, never in combat,
  never in a battleground (UI/Save.lua:9-15).
- Trades are the hard case (two saves, one may be lost). Each trade is numbered and kept on both sides, compared when the
  players meet again, and what came in is locked 3 days (unconfirmed) or 7 days (quarantine) (Trade.lua:1-30, 72-73).
- Offline accrual exists only for inn rest. At logout it stores the time and whether the player was resting (with a 12 second
  grace because the client may stop reporting "resting" at logout). At login it grants rest for the time away, capped at 300
  (Lodging.lua:79-98, 171-200). Nothing else accrues offline.
- Catch-up: the first login after rubies were introduced paid a one-time ruby backpay for already-claimed achievements, levels
  and quests (Rubies.lua:608-640), stored as `db.ruby.back` so it can never repeat.
- Reward granting is all-or-nothing: gain functions check "is the addon closed", the guard, and cap state, then change state,
  then fire an event. The presentation layer listens and plays (section 4). A reload during a toast loses only the toast.
- Delayed objective/skill scans use a `Soon(key, delay, fn)` helper that coalesces repeated events into one call (Rewards.lua:1672-1688).

## 4. Presentation

- Toast queue (UI/Toast.lua): a custom loot-style toast with the same frame art and timing as the game's alerts (hold 4.05 s, fade
  1.5 s), one at a time, a long queue goes faster (Toast.lua:12-16, 543-545). `T:Push` always enqueues, it waits only for
  full-screen scenes (cinematic, album-complete, level-up), not for combat (Toast.lua:322-334). Each toast carries a title, name,
  colour, line, optional sound and an `onClick` that opens the relevant screen. Handlers exist for card found (667), booster earned
  (718), sealed booster (792), weekly limit (813), achievement (825), quest done (888), quests auto-claimed (954), level up (981),
  trades (1045-1160).
- The booster bar: a HUD bar placed over the game's XP bar, shows percent to next booster and where it will go, floats a "+points"
  rise on each gain, flashes when full, moves with Shift-drag, hidable, has size and light options. Dungeons swap to a steel-blue
  bar with their own weekly cap line (UI/BoosterBar.lua:9-22). At max level the label changes from "Next booster" to "Next reward"
  (Rewards.lua:503-520).
- Minimap button: left click opens the album, right click opens boosters, with a badge counting unclaimed quests, achievements and
  rewards to choose (UI/Minimap.lua:5-30). The HUD has a gold "claim" button that breathes when something waits (UI/Hud.lua:7-14).
- Opening boosters: full-screen scene with a pack that shakes, a light in the colour of the best card, cards fly out face down and
  turn in a wave, best last; legendary or mythic cards trigger a cinematic; "Open all" does ten at a time (UI/OpenAll.lua:1-20,
  UI/Booster.lua). Displays use a custom 3D-projected box that opens (UI/Box3D.lua). A level-up and an album-complete have their
  own full-screen scenes (UI/LevelUp.lua, UI/Complete.lua). Scratch card and wheel minigames are talent perks (UI/Scratch.lua,
  UI/Wheel.lua).
- Reward choice screen: three face-down options dealt, pick one, the others fall away (UI/Offers.lua:9-15).
- Chat lines: gains over a cap print a line with the coin sound; guard messages print (Diamonds.lua:213-225, Rubies.lua:247-270).
- Guild live feed: when a guild member opens a booster with a rare or better card, a small panel shows it. It does not show in
  combat, nor while the player is in a booster scene or cinematic (UI/Live.lua:1-30, 220-235). One panel at a time, optional, with
  a move handle.
- Feed.lua is not a game feed. It is a file the companion desktop app writes into the addon folder: signed news, bans, market
  answers and the pass (Feed.lua:1-8, Market.lua:1-12). NOT portable, and the AGENTS.md rules forbid us touching AddOns anyway.

## 5. Social and cross-character

- Addon-message prefixes: `Curator` for the social layer (Comm.lua:54, 1569-1570) and `CuratorW` for reliable delivery (Wire.lua:26,
  718-720). Messages are `<letter>:<version>:<body>`, at most 250 bytes (Comm.lua:58); a message with a different version is dropped
  (Comm.lua:1285-1288).
- Channels: GUILD for profile, per-album summaries, best pulls, achievement announcements and live booster opens; WHISPER for album
  and inventory requests and trades; Battle.net game data between friends (other realm and faction) (Comm.lua:1-50, Wire.lua:306-335).
  A public chat channel used to exist and was removed because the client now blocks addons from speaking on channels
  (Channel.lua:1-25). A hidden presence channel lets the author count players, opt-out (Presence.lua:1-20).
- Wire.lua: a reliable message layer. Each message is numbered, stored in the save until the receiver acknowledges, resent now and
  then and on login, split in parts (up to 64), handles the client's throttle, lockdown and offline results (Wire.lua:1-40, 401).
- Trades (Trade.lua): propose, counter, accept; items are cards with finish or boosters; at most 8 kinds per side, 99 per line (Trade.lua:64-69);
  each side is "the only judge of itself", so the numbered record plus later reconciliation is the safeguard. A card from a
  trade cannot count toward achievements until the partner confirms their save (Trade.lua:14-30).
- What is validated on receipt: the sender name is normalised (realm and spaces), self messages are dropped, ban lists are checked,
  channel type decides which kinds are accepted, a version mismatch is dropped (Comm.lua:1271-1330). Other players' data is stored
  apart from the player's own sealed data (`guild`, `met`, which are in the UNSEALED list, Core.lua:422) and is display only: it
  never grants the receiver anything except through an explicit trade. The "met" table is pruned to a maximum (Comm.lua:917-931).
- Nothing in the social layer pays currency. Social is for show-off (profiles, live pulls) and for trading cards.

## 6. SavedVariables and alts

- `## SavedVariables: CuratorDB, CuratorExport` (Curator.toc). Both are account-wide (a single file per account). There is no
  per-character SavedVariable. `CuratorExport` is only a code string for the website (Export.lua:516-532).
- The collection is the account's: cards, boosters, rubies, XP, talents, quests, inns, achievements. Per-character data lives
  in `db.chars[name]` : quests turned in, objective and skill high-water marks, first clears, level, faction, battleground flag
  (Rewards.lua:932-960).
- Alts ("rerolls", Reroll.lua:1-60): the first character Curator meets is the "main" (`db.main`, name and GUID), changeable once
  per 7 days. Any other character under level 10 is a "reroll": what it earns waits in its own chest and is released at level 10 or
  when it becomes the main. A reroll cannot do collector quests, choose rewards, open boosters, sign contracts or earn
  achievements (Reroll.lua:185-195). It earns in full, with no penalty, since the author reversed a 75 percent malus (Reroll.lua:44-47).
  The point is to stop a player farming rewards by running many level-1 alts through the same cheap content.
- Account-wide quest counters mean any character at or above the reroll level can progress the quests, and a reroll (under level 10) cannot claim them (Reroll.lua:185-187).

## What to borrow for Puzzles & Peons

Constraints from AGENTS.md: WoW event detection belongs in `UI/` or `Main.lua`, never in `Core/`. Core exposes a pure grant function
that takes a typed activity record and the save state and returns new state plus events. Randomness uses `ns.RNG`, not `math.random`
(Curator uses `math.random`, so do not copy that). State is committed before any toast plays. We have one account-wide
SavedVariables (`PuzzlesPeonsDB`) with a per-character subtable, which matches Curator's layout.

### (a) Premium currency and what it buys

Name it something in-world (for example "Peon Coin" or "Gems"). One earned-only premium currency, call it GEMS here. Do not add a
second one (Curator designed rubies and diamonds, then pulled the diamonds back before release: Core.lua:19).

Spend sinks, in the order a PAD player expects:

1. Recruit draw (egg machine): 5 GEMS for one draw of the standard pool, 45 for 10 (a small discount). Mirror Curator's idea of a
   reseller with a limited daily stock for a rotating "featured" egg, not a permanent shop.
2. Continue after a defeat in a dungeon: 1 GEM for a revive at full team health, once or twice per run. This is the single most
   PAD-recognisable sink. Make it cheap enough that people use it and scarce enough that people care.
3. Stamina refill: 1 GEM refills stamina or "energy" fully. If we have no stamina system yet, skip this and keep the other sinks.
4. Box space and extra saved teams: +5 slots per 5 GEMS up to a ceiling. A permanent purchase, bought once (Curator never sells
   permanents, so there is no precedent to borrow; keep the ceiling low).
5. Awakening or skill-inherit materials: a small shop of 2 to 3 items per day at 2 to 10 GEMS, restocked on the daily reset.
6. Rerolls of daily quests: Curator charges 3x the quest's reward to swap a quest, with a cooldown (Quests.lua:1294-1296). A flat 1
   GEM per swap, once per day, is a cheap and useful sink.

Also steal the "reward to choose, three drawn" pattern (Level.lua:341-344, UI/Offers.lua:9-15): when the player levels, clears a
floor or completes a weekly, show three face-down options (a recruit draw token, a handful of GEMS, a material) and let them pick one.
It makes every earn event feel like a small choice and it caps the total value of each event.

### (b) Which WoW activities pay it, and roughly how much

Anchor on Curator's bar of 100 points and its numbers, translated to GEMS. Rough target: an engaged but casual player earns 10 to 20
GEMS per day (two or three recruit draws a week from play alone, plus continues), a heavy player at most about 2x that from capped
sources. Roughly 50 world kills = one booster in Curator; do not pay GEMS per kill directly, pay through a meter.

Use a "bar" for the common stream (kills, quest steps, exploration) and direct payouts for the rare events:

| Source | Detection (as in Curator) | Suggested payout |
|---|---|---|
| Meter: kill that gives XP | PARTY_KILL paired with the XP chat line (not the combat log) | 2 points of a 100-point meter; a full meter = 3 GEMS |
| Meter: quest turn-in | QUEST_TURNED_IN, once per questID per character | 20 meter points; no direct GEMS |
| Meter: quest objective step | QUEST_LOG_UPDATE with a high-water mark per objective | 4 meter points per step |
| Meter: new zone discovered | UI_INFO_MESSAGE zone-explored message | 10 meter points |
| Meter: WoW level-up | PLAYER_LEVEL_UP | 40 meter points |
| Dungeon boss | ENCOUNTER_END success, de-duped by encounter id | 1 GEM, up to 10 per week |
| Dungeon complete (last boss) | last encounter via `C_EncounterJournal` | 3 GEMS, up to 12 per week, ignore "too low" dungeons |
| First clear of a dungeon or raid, per character | saved key per instance | 5 GEMS once, not counted toward the weekly cap |
| Raid boss and raid clear | same, raid instance type | 2 and 10 GEMS, 1 clear per raid per week |
| Battleground finished with real participation | PVP_MATCH_COMPLETE plus `C_PvP` score check | 2 GEMS won, 1 lost, up to 10 per week |
| Inn stamp | gossip hook at an innkeeper | 1 GEM once per server day |
| Daily and weekly in-addon missions | account-wide counters on the same activity events | 2 GEMS daily set, 10 weekly, 25 monthly, claimed on a button (see below) |
| Collection milestones in the addon | internal | one-time GEMS on a first win, a floor clear, a monster maxed |
| In-addon battles | internal | Win stars or first clears pay GEMS once, with a daily cap |

Detection details worth copying: pair the kill event with the XP line and use a short timeout, ignore grey kills so low-level farming
pays nothing, and mark a quest id as seen the moment it is processed, before any reward. Use `C_Timer` to coalesce quest-log scans into one
call after about 0.3 seconds. Track the "first clear" per character GUID, not per name.

### (c) Caps and anti-abuse

- Weekly caps on the lumpy sources (dungeons, raids, battlegrounds), per source, so that a runner cannot exceed a known ceiling.
  Reuse `C_DateAndTime.GetSecondsUntilWeeklyReset` and `GetSecondsUntilDailyReset`, with a fallback to the clock when the client
  returns nothing sensible at first login (Curator checks `left > 0 and left <= period`, Quests.lua:301-320). Store the period key
  with the counter and reset when the key changes.
- A meter, not a faucet, for the high-frequency sources. It is naturally slow and has no per-minute cap to tune.
- Ignore sub-level content (Curator's grey check, "too low" instances). It stops boosting and farming gray mobs.
- Idempotency keys saved with the account: questID per character, first-clear key per character, match-end flag cleared on a real
  PLAYER_ENTERING_WORLD (not a reload), per-objective high-water marks. Keep short session-only windows for boss and kill de-dupe
  (120 s for boss, 600 s for dungeon complete, 1.5 s for kill pairing).
- Commit before you show. Grant in a pure Core function, save the new balance and a small ledger (last 30 entries, `{time, amount,
  reason}`, like Curator's `LOG_MAX = 30`) and only then fire the toast. A /reload mid-toast loses only the toast.
- Alts: Curator's reroll rule is the model. One account balance, one main, other characters under a level earn into a chest that
  releases at a level threshold. For us this is probably overkill; the cheap version is per-character caps plus the account weekly
  cap, so a stable of alts cannot multiply the weekly income.
- Do not seal the save with a hash. It is a cost and does not stop cheaters (Curator admits this, Core.lua:356-360). Validate the balance
  and ledger on load (non-negative integers, sane maximum) and clamp. The `Guard.lua` idea of snapshotting data before other addons
  run is worth a light version for the Content tables only if tampering becomes a real problem. Bans, mandatory updates, signed feeds
  and market all need a server and a companion app and do not fit our offline design.
- Tell the player about the limit when they hit it once, with one toast, and then stay quiet (Curator's `Capped`, Rewards.lua:365-375).
- No pity system. Curator has none, and its luck statistics only comment on randomness. We are a gacha, so we do want some
  protection: a hard pity (for example a guaranteed 4-star or better in the 10-draw, a guaranteed 5-star by draw 100) saved in the account
  counters, because players will compare us to PAD's guaranteed slot.

### (d) Presentation

- Always-visible meter: a thin HUD bar like Curator's booster bar, anchored near the player or above the game's XP bar, showing
  percent to the next GEMS payout, a "+N" float on each gain, a flash when full, with size and hide options, Shift-drag to move.
  Gains must not steal focus.
- Toast queue: one at a time, a long queue goes faster, the same hold and fade as the game's own alerts, clickable to open the
  relevant screen. Do not wait for combat to end for the toast itself (WoW's own toasts do not), but do not open full-screen scenes
  (recruit reveal, level-up) in combat: Curator suppresses its guild panel and save reminder in combat (UI/Live.lua:226, UI/Save.lua:83), and our
  addon already auto-hides in combat per AGENTS.md. Queue the reward and show a single "Rewards waiting" badge when combat ends.
- Minimap button with a badge count of unclaimed rewards, plus an AddonCompartment entry, both already part of our wiring.
- Claim step for missions and milestones: Curator makes the player click to claim and auto-claims at the end of the period. This
  makes the reward feel earned and gives a reason to open the addon. Copy both parts.
- Reveal scene: pack/egg that shakes, light in the colour of the best result, results turn over in a wave with the best last, a
  skip button. Add "open ten at once" with one skip.
- Weekly limit message: one toast per source per week.
- Chat line for each gain with the coin sound for people who hide toasts, and an option to mute everything that is not a rare
  result. A single mute switch, plus a separate switch for social alerts, is what Curator's players asked for.
- Social: skip addon-message channels. The only borrowed idea that costs nothing is a profile snapshot someone can inspect.
  If we ever want it: GUILD addon message, 250 byte chunks, one version tag, drop unknown versions, treat all incoming data as display
  only and never grant anything from it.
- Statistics page that reads the same functions the game uses, so the displayed odds can never drift (Curator's Rates.lua). For a
  gacha this is both honest and cheap, since we already have the pools in `Content/`.
