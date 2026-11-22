# Research: two-player turn-based co-op (issue #40)

Status: research only, no code changed. Part of roadmap #3.
Sources: this repo (`docs/ARCHITECTURE.md`, `docs/DESIGN.md`, `PuzzlesPeons/Core/*.lua`), and the installed
addon "Curator" 1.15.2, read only (`Interface/AddOns/Curator/Comm.lua`, `Channel.lua`). Curator is all rights
reserved (its CLAUDE.md), so this note describes mechanisms and numbers and copies no code. Line numbers are
from those copies. Nothing here was run in the WoW client; every client behaviour below is marked as unverified.

## 1. Short answer

Turn-based co-op is buildable on addon messages, and the game's core is deterministic enough to replay moves on
both sides. The cost is not the wire. It is that Core models one team and one HP pool, so a shared run needs two
teams, a turn owner, a join and reconnect flow, and a desync recovery path, none of which we can test without
two live clients. Both players must run the addon, be online together, and want to play at the same time.
**Recommendation: wontfix for now** (details at the end).

## 2. What the messaging layer gives us

Evidence from Curator (the only working addon in this environment that sends addon messages):

| Topic | What Curator does (file:line) | What we can assume | Needs a client check |
|---|---|---|---|
| Prefix | One prefix, `"Curator"`; registered at login with `C_ChatInfo.RegisterAddonMessagePrefix` (Comm.lua:1569-1570); `CHAT_MSG_ADDON` subscribed (1572). | Register a prefix before sending. | Prefix registration result in the client. |
| Size cap | Its own cap `MAX_LEN = 250` (Comm.lua:58), checked before every send (375). Album data is cut into 200-byte parts with an index and total (59, 884-888; `Chunks`, 2078). | Keep every message well under 250 bytes. The client cap is commonly documented as 255 bytes including the prefix (not checked here); Curator's 250 is its own margin. | The exact client limit and what happens at the limit. |
| Throttle | `SendAddonMessage` returns a code. Codes 3 and 8 mean throttled (354-355). Throttled messages go to a FIFO queue, retried each second, at most 5 times, then dropped (361-370, 402-409). | Bursts get throttled. Retry is needed. | The rate and burst numbers. Curator's code gives no numbers, only the codes. |
| Lockdown | Before sending, `C_ChatInfo.InChatMessagingLockdown()` is checked under `pcall`; if true, the send is refused (396-401). | Some zones or encounters block addon messages. A live turn game can hit this in the middle of a run. | Which instances lock messaging, and whether that also blocks WHISPER and PARTY. |
| Channels used | GUILD (many sends, e.g. 641-822), WHISPER (845-896), a hidden addon channel for presence (Channel.lua, Comm.lua:1298), and Battle.net whispers through `ns.Trade:SendBN` (Send, around 383-386). **No PARTY, RAID or INSTANCE_CHAT send** appears anywhere in Curator; those names only occur in its list of chat events to hide (Channel.lua:320-323). | GUILD and WHISPER are evidenced. PARTY (and INSTANCE_CHAT when grouped in an instance) is the usual channel for a two-player party, but it is **not evidenced** here. | Whether PARTY addon messages arrive for the other party member, with the same prefix, in a 5-man and in a 2-man group. |
| Receive guards | Secret values are checked first (`issecretvalue`, 71-73; 1271-1275). Own messages are ignored. Unknown version is dropped (1284). Banned senders are dropped (1292). | Text and sender can be "secret" values on this client, so every incoming field needs the guard. Version tags are needed. | Secret values in a 1-on-1 whisper or party message. |
| Sender identity | Sender names go through a normaliser (`self:Full`, 1271-1280) because the game writes "First Surname" and addon users write "First-Surname". | Name comparison must be normalised before deciding who is the peer. | How the party member's name arrives in `CHAT_MSG_ADDON`. |
| Recovery style | No acknowledgements. Curator re-sends full state (`SummaryMessages`, 419) on a timer and on change; the first message of a summary starts with `*`, which tells receivers to forget what they had (421-422). | Full-state messages are safer than deltas when a message is lost. | Nothing. This is design. |

What this means for a turn game: one move fits in one message (see section 3), a full snapshot of a run is
several 200-byte parts, and nothing is acknowledged by the game. Every turn has to carry a sequence number and a
checksum, and the protocol has to cope with lost or throttled messages.

## 3. Who owns the run, and how moves replay

What the core already gives us:

- A run is plain data (`docs/ARCHITECTURE.md` "Run"). It keeps its own team snapshot (`run.team`, members copied
  from the collection), `run.rng` (the RNG state, saved), the board, enemies and status (Core/Run.lua:1-3).
- The turn is one core call: `Game.submitMove(db, path)` returns the event log and the new state; rejections
  return a reason and draw no RNG (`ARCHITECTURE.md`, Core/Game API). Other inputs are `useActive(slot)`,
  `useSupply(index)` and `setTarget(enemyIndex)`. All are small and integer-valued.
- Randomness comes only from `ns.RNG` with saved state (AGENTS.md "Determinism"). So two clients that start from the
  same run state and receive the same input sequence reach the same board, damage and events. This is the property
  co-op needs, and the sim (`tools/sim/sim.lua`) already relies on it.

Message size for an input: a path of up to 14 steps (the sim's `maxLen`, 14 steps at the standard 5 s window) is
about 45 bytes of cell numbers, so a move is one message well under 250 bytes. Estimates, not measured.

Ownership options:

- **A. Host-authoritative.** The host runs the core and sends each turn's events to the guest, which only
  presents them. Simple, and the guest needs no replay. But the guest trusts the host's events completely (see
  section 6), and presentation would need the event log to be complete and in order.
- **B. Symmetric replay (recommended if co-op is ever built).** Each side runs `Game.submitMove` with the
  other side's path, so both have the full state. The host sends the run start (seed, both team snapshots, dungeon
  key, version) once, in parts, then only moves. Each side checks the other with a checksum (section 4). This
  is what the determinism rule is for.

Core changes that co-op would need, whichever option is chosen:

- **Two teams and one HP pool per side.** `run.team` is one list (Core/Run.lua validates `#run.team`, around line
  320). Combat, heal and team HP read it. Co-op needs `run.teams[side]`, turn ownership, and per-side rewards.
  Every Combat and Battle presentation path that reads "the team" changes. This is the largest cost.
- **A turn owner and a timer.** The move timer is UI-side (`Game.moveTime`), so a timeout is not in the core. It
  would need to be an explicit input message, or both sides would diverge.
- **Session identity.** A run id that both sides agree on, the peer's name, and the run's status as "shared",
  so a solo run is never resumed as co-op or the reverse.
- **Save schema.** New fields would be optional (nil means a solo run), so no `Save.CURRENT` bump, per the
  coordination rule. Old clients would ignore them, and the repair path would have to drop unknown shared
  state safely.

## 4. Desync detection

- After every committed turn, each side computes a checksum over `Board.serialize(board)`, the HP of both
  teams, the RNG state and the turn number, and sends it as one short message (a few dozen bytes).
- The receiver compares it with its own. A mismatch pauses both sides before the next input and names the turn
  that differs. Recovery means both sides resend their run snapshot (full state, as Curator does) and the
  disagreement is reported; if it repeats, the shared run is abandoned with no rewards.
- The checksum must be Lua 5.1 safe: no bit operations, so a modular sum or a small polynomial hash with
  integers below 2^31, not FNV with 32-bit multiplies (which loses precision in double floats).
- Rewards are granted inside the commit and guarded by run id (AGENTS.md). A checksum check must happen before
  the rewards commit, or a desynced run could pay out twice.
- Desync can also come from content or version differences. A version and content hash in the start message
  refuses the join before any turn plays.

## 5. Disconnects and reconnects

- Addon messages are best effort: there is no delivery guarantee, and throttled messages are dropped after
  retries (Curator's own limit: 5 tries). So each message carries the turn number. A receiver that sees a gap
  asks for the missing turn; a receiver that sees a mismatch falls back to a full snapshot.
- A player who logs out or crashes keeps their own `db.run` in SavedVariables (it is saved on commit). The run is
  suspended, not lost. Resuming needs both players online, the same run id, and the same version.
- Waiting: if one side is offline, the other waits on the turn. A limit is needed (for example, the run is
  suspended after N minutes), or a player can hold a run open for hours with no way to end it.
- Leaving the zone can trigger lockdown (section 2). Co-op would have to pause while messaging is locked, and
  the UI must say why.

## 6. Trust

- Each side's rewards come from its own replay on its own client. A peer cannot add items to another profile
  directly, and a checksum mismatch stops rewards on both sides.
- A peer can choose any legal path. It can pick the best move it sees, which a solo player can do anyway.
- A peer can send a false start: wrong team stats, a favourable seed, or a team it does not own. Under option B,
  a seed agreed by both sides (each contributes a random nonce, hash of both) removes control of the spawns
  from one side. Team snapshots cannot be verified by the other side, because each profile is local. This is
  the same trust model as a solo run, where SavedVariables are editable by the player (no new cheat is added;
  a player could already edit their own run).
- The real new risk is griefing: sending garbage, stalling, or claiming a win the replay disagrees with. These
  are caught by the checksum and by a rejection from the core, and they cost the griefer nothing except the run.
- A peer's identity comes from the game's sender field, which is normalised (section 2). Anyone can send to the
  prefix, so the start message must be accepted only from the player the local player invited.

## 7. Is it fun, and for whom

- Both players must have the addon of the same version, be online, and choose to play together at the same
  time. In a small addon population this is the main risk, and nothing in this repo measures that population.
- Turn-based means a wait on each turn for the other player's drag. With a 5 s move window, each turn pair takes
  about two windows of wall-clock time instead of one, so a floor runs roughly twice as long for the same enemy pace.
- The game's fun is one player's drag, plan and combo. Co-op adds a second plan and a shared HP bar, which can
  be fun as a tag team, but the design work (who drags when, who targets, what a helper slot means for a second
  squad) is larger than the networking.
- Two presentations must replay each other's moves. The event logs already drive the presentation
  (AGENTS.md, Layout: the UI plays core event logs), so a partner's move can play as a normal turn. That part is cheap.

## 8. Cost summary

| Area | Files (by name) | Risk |
|---|---|---|
| Core: two teams, turn owner, shared-run fields | `Core/Run.lua`, `Core/Game.lua`, `Core/Combat.lua`, `Core/Skills.lua` | High: every team read changes |
| Core: checksum, desync and rewards guard | `Core/Game.lua` commit path | Medium |
| Protocol: start, move, checksum, resend, version | new `Core/Coop*.lua` (pure) and `Main.lua` for the transport | High: no two-client test |
| UI: invite, waiting, desync and lockdown states, partner's moves | `UI/Screens/Battle/*`, `UI/Screens/Home*` | Medium to high |
| Tests and QA | `tests/*`, `tools/qa/*`, `tools/emulator` (no two-client harness exists) | High: the emulator runs one client; two-client checks need the real game |
| Client checks | `docs/CLIENT_CHECKS.md`: PARTY and WHISPER delivery, lockdown, throttle rate | Blocking: cannot be done here |

## Recommendation

**Wontfix for now.** Reasons, in order of weight:

1. We cannot test it. The project has no live client access here (`docs/CLIENT_CHECKS.md`), and the emulator runs
   one client. Two-client delivery, throttle, lockdown and reconnect are the parts that would fail, and they are
   exactly the parts we could not check before shipping.
2. The core change is large. Two teams, a turn owner and a shared HP pool touch every Combat and Battle read of
   "the team". That is a re-architecture of the run, for a mode nobody has asked the players for.
3. The population is unknown. Both players need the addon, the same version, and to be online at the same time.
4. Trust is manageable (section 6), so it is not a reason to stop. It is the least of the problems.

If the roadmap still wants social play, the cheaper step that fits the current design is not co-op: share a
finished run's team and result to the guild with a Curator-style summary (full state, under 250 bytes per
part), or a "ghost" team another player can challenge with their own run. Neither needs a shared run.

Reopen this only if: (a) a two-client test in the real client shows PARTY addon messages arrive reliably with
the throttle and lockdown numbers recorded in `docs/CLIENT_CHECKS.md`, and (b) the team has evidence that players
want to play together (for example, a guild survey or the Curator-style summary getting real use first).
