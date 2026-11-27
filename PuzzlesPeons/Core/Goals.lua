local ADDON, ns = ...
-- The "Next:" line (#81): the one thing Home suggests, from one ordered table. Pure.
--
-- Goals.ORDER lists the sources by priority; Goals.next walks it and returns the first goal a source gives. Each source is
-- Goals.SOURCES[name](ctx) -> goal or nil, where ctx is Goals.context(db, now) (built once per call) and a goal is
-- { kind, text, target, key, ... } as Game.nextGoal has always returned it. The UI (UI/Data/Supplies.lua D.nextGoal and
-- UI/Screens/Home/Next.lua) knows every kind below; a new kind needs a line there too.
--
-- Feeding it (the contract for #80/#83): add a source with Goals.add(name, fn, before) (before = the source it goes in
-- front of; nil appends) or put a fix into the "prepare" source's own list with Goals.addFix(name, fn, before). A
-- source must stay quiet when its advice cannot be followed right now (no gold, at the cap, in a run).
--
-- The order (DESIGN.md "The Next line"):
--   1. prepare    the frontier needs the team first: the team averages under the frontier dungeon's recommended level
--                 (its main stage's, so the lead-up stages train for the boss), or the frontier is hard content and the
--                 leader is not evolved. Says the first fix that is open now (Goals.FIXES): evolve a team member that
--                 is ready, replay a cleared stage when the team is more than a level under the frontier stage and
--                 nothing else can be done now (wave 8, the "behind" goal), the leader's evolution before hard
--                 content, train, at the cap (a limit break, then plus points, from Game.capSinks; wave 8), awaken.
--                 Quiet when nothing helps.
--   2. evolve     a creature on the team can evolve now (a bench creature never is a goal).
--   3. frontier   the next stage of an open dungeon, or the dungeon to clear to open the next.
--   4. forms      #99, after the chain only: the cheapest evolution anywhere in the collection into a form not owned yet,
--                 when it can be paid now.
--   5. spend      something unspent that can be spent now: Candles for a draw, Idols with a locked awakening on the team,
--                 a limit break the team can pay for (wave 8; never plus points here).
--   6. daily      today's daily is open and its first win (a Candle) is still to come.
-- While the chain has a frontier, 4 to 6 (and everything after) do not show: the stage is the goal. The one exception
-- is prepare's replay (wave 8): a team far behind is sent to a cleared stage for XP before the frontier stage.
--   7. heroic     #99, after the chain only: the next Heroic not won this week, within a level of the team.
--   8. tournament #99, after the chain only: the Ranking Tournament, no score this week, the active team meets its rule.
--   9. medal      a missing medal of an open dungeon (Heroic medals are not a goal).
--  10. grade      the Proving Grounds' next grade, once a scored win set a best one.
--                 #99: after the chain a Restricted medal only when a saved team meets its rule.
--  11. build      #99, after the chain only: the first Restricted medal no saved team meets, as the team to build.
--  12. contract   the recruitment contract (pick one, or its progress).
--  13. collection what is left: the collection count.
-- Never: gold as a goal by itself (gold is spent through train, which needs room under the cap), and never an
-- evolution of a creature that is not on the team while the chain has a frontier (after it, "forms" offers new forms).

local Goals = {}
ns.Goals = Goals

local fmtInt = ns.Util.fmtInt
local function thousands(n) return ns.Util.fmtThousands(n) end
local function plural(n, one, many) return fmtInt(n) .. " " .. (n == 1 and one or many) end
-- #107: the clock's seconds (ctx.now is the UI's clock table or a number), nil without one.
local function nowSeconds(now)
  local t = type(now) == "table" and tonumber(now.now) or tonumber(now)
  if t and t == t and t > 0 then return t end
  return nil
end

---------------------------------------------------------------------------------------------------------------- context

-- The team's own creatures (slots 1 to 5, holes skipped) as { uid, entry, def } in slot order.
local function teamMembers(p)
  local team = type(p.teams) == "table" and p.teams[p.activeTeam or 1] or nil
  local out = {}
  for slot = 1, ns.Profile.TEAM_SIZE do
    local uid = type(team) == "table" and team[slot] or nil
    local e = uid and p.collection[uid]
    local def = e and ns.Creatures[e.key]
    if def then out[#out + 1] = { uid = uid, entry = e, def = def, slot = slot } end
  end
  return out
end

-- The frontier: the next stage or unlock in the chain, including the last dungeon's first clear (#86).
-- { key, stage (a Stages entry or nil), unlocks, recommended } or nil once the chain is done.
local function frontier(p)
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    local open = d and ns.Profile.isUnlocked(p, key)
    local stage = open and ns.Stages.frontier(p, key) or nil
    if stage and not stage.main then
      return { key = key, stage = stage, unlocks = d.unlock, recommended = d.recommended or stage.recommended }
    end
    local nxt = d and d.unlock and ns.Dungeons[d.unlock]
    if nxt and open and not ns.Profile.isUnlocked(p, d.unlock) then
      return { key = key, stage = stage, unlocks = d.unlock, recommended = d.recommended }
    end
    if stage and not d.ranked and not d.unlock and not ns.Stages.cleared(p, key) then
      return { key = key, stage = stage, recommended = d.recommended }
    end
  end
  return nil
end

-- #99: after the chain. Every chain dungeon's main stage is cleared (the Proving Grounds, scored, is not part of the
-- chain). The post-chain sources check it themselves rather than trusting their place after "frontier" in Goals.ORDER.
function Goals.chainDone(p)
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    if d and not d.ranked and not ns.Stages.cleared(p, key) then return false end
  end
  return true
end

-- Everything the sources share, read once: { db, p, now, team = teamMembers, level (the team's average, rounded),
-- frontier, done = Goals.chainDone }.
function Goals.context(db, now)
  local p = db.profile
  local team = teamMembers(p)
  local sum = 0
  for _, m in ipairs(team) do sum = sum + (m.entry.level or 1) end
  local level = #team > 0 and math.floor(sum / #team + 0.5) or 0
  return { db = db, p = p, now = now, team = team, level = level, frontier = frontier(p), done = Goals.chainDone(p) }
end

---------------------------------------------------------------------------------------------------------------- fixes

-- A team member that can evolve right now.
local function evolveReady(ctx)
  for _, m in ipairs(ctx.team) do
    if m.def.evolvesTo and ns.Progression.canEvolve(ctx.p, m.entry) then
      return { kind = "evolve", ready = true, target = m.uid, key = m.entry.key,
        text = m.def.name .. " can evolve! Open Team to evolve it." }
    end
  end
  return nil
end

-- The leader's evolution before hard content (Shadowfang, or the Heroics once every dungeon is open), when its
-- trophy is in the bag and only the level or the gold is missing.
local function evolvePrep(ctx)
  local db, p = ctx.db, ctx.p
  local lead = ns.Game.leaderEvolution(db)
  if not (lead and lead.evolvesTo and not lead.ready) then return nil end
  local dungeon, heroic = ns.Game.hardTarget(db)
  if not dungeon then return nil end
  local c = ns.Creatures[lead.key]
  if c.evolveItem and (p.items[c.evolveItem] or 0) < 1 then return nil end
  local needs = {}
  local e = p.collection[lead.uid]
  local level = ns.Progression.evolveLevel(lead.key)
  -- Wave 10: a late step (`evolveAtCap`) waits for limit breaks; until they are bought the limit-break goal leads.
  if c.evolveAtCap and ns.Progression.levelCap(e) < level then return nil end
  if (e.level or 1) < level then needs[#needs + 1] = "level " .. fmtInt(level) end
  if (p.gold or 0) < (c.evolveGold or 0) then needs[#needs + 1] = thousands(c.evolveGold) .. " gold" end
  if #needs == 0 then return nil end
  local where = heroic and "Heroic runs" or ns.Dungeons[dungeon].name
  return { kind = "evolve", ready = false, target = lead.uid, key = lead.key, dungeon = dungeon, heroic = heroic or nil,
    text = "Evolve " .. c.name .. " before " .. where .. ": it needs " .. table.concat(needs, " and ") .. "." }
end

-- Train: the lowest team member with room under its cap, when the gold pays for a level. Never a capped creature.
local function train(ctx)
  if ctx.db.run or ctx.behind ~= "level" then return nil end
  local best
  for _, m in ipairs(ctx.team) do
    local cost = ns.Game.trainCost(ctx.db, m.uid)
    if cost and (ctx.p.gold or 0) >= cost and (not best or m.entry.level < best.entry.level) then
      best = m
      best.cost = cost
    end
  end
  if not best then return nil end
  local f = ctx.frontier
  return { kind = "train", target = best.uid, key = best.entry.key, gold = best.cost,
    text = "Train " .. best.def.name .. ": " .. thousands(best.cost) .. " gold a level. " ..
      (f and (ns.Dungeons[f.key].name .. " asks for level " .. fmtInt(f.recommended) .. ".") or "") }
end

-- Awaken: an Idol in the bag and a locked awakening on the team.
local function awaken(ctx)
  if not ns.Awoken or ctx.db.run or ctx.behind == "leader" then return nil end
  local held = ns.Awoken.held(ctx.p)
  if held < 1 then return nil end
  for _, m in ipairs(ctx.team) do
    if not ns.Awoken.full(m.entry) then
      return { kind = "awaken", target = m.uid, key = m.entry.key, idols = held,
        text = plural(held, "Idol of Awakening", "Idols of Awakening") .. ": unlock an awakening on " .. m.def.name .. "." }
    end
  end
  return nil
end

-- At the cap (#83 and #80, wave 8): what gold buys a team member once Train has closed (Game.capSinks), when it can be
-- paid right now. A limit break first, lowest member first; with `plus`, then a plus point for a member at its final cap
-- (no limit break left). Never Train: a capped member has no trainCost, so "train" above already skips it.
local function itemName(key)
  local it = key and ns.Items and ns.Items[key]
  return it and it.name or tostring(key)
end
local function capSink(ctx, plus)
  if ctx.db.run or not ns.Game.capSinks then return nil end
  local members = {}
  for _, m in ipairs(ctx.team) do members[#members + 1] = m end
  table.sort(members, function(a, b)
    if (a.entry.level or 1) ~= (b.entry.level or 1) then return (a.entry.level or 1) < (b.entry.level or 1) end
    return a.slot < b.slot
  end)
  local plusGoal
  for _, m in ipairs(members) do
    local sinks = ns.Game.capSinks(ctx.db, m.uid)
    local s = sinks and sinks[1]
    if s and s.kind == "limitBreak" and s.can then
      return { kind = "limitBreak", target = m.uid, key = m.entry.key, gold = s.gold, item = s.item, cap = s.cap,
        text = "Limit break " .. m.def.name .. ": " .. thousands(s.gold) .. " gold and " .. itemName(s.item) .. " x" ..
          fmtInt(s.count) .. " raise its cap to " .. fmtInt(s.cap) .. "." }
    end
    if plus and not plusGoal and s and s.kind == "plus" and s.can then
      plusGoal = { kind = "plus", target = m.uid, key = m.entry.key, gold = s.gold, stat = s.stat,
        text = "Plus points for " .. m.def.name .. " in Upgrades: " .. thousands(s.gold) .. " gold and one material each." }
    end
  end
  return plusGoal
end

-- The team is behind on level and the member that could Train is capped: its limit break, or its plus points.
local function atCap(ctx)
  if ctx.behind ~= "level" then return nil end
  return capSink(ctx, true)
end

-- Replay (wave 8, the "behind" goal): the cleared chain stage that pays the most creature XP a minute, among those at least
-- REPLAY_MARGIN levels under the team's level (rounded average), so a replay is a near-certain win. XP a minute is the
-- stage's repeat XP (every floor's floorXp and the boss's bossXp, no first clear) over the turns it takes, 3 a floor, plus
-- REPLAY_RUN_TURNS for Results and Home between runs. (Not the player's best win: one fast win at a low stage would keep
-- it on the line long after a newer stage pays more.) Chain dungeons only (not zones, dailies, Heroics or the Proving Grounds).
-- { dungeon, stage (the stage key; the dungeon's own for its main stage), runKey (what Game.startRun takes: nil for the
-- main stage), name, xp, turns, recommended } or nil.
--
-- #107, the rotation, once Uldaman's main stage is cleared (ROTATION_AFTER; before it the line names the one best stage, as
-- it always did, and no win pays the first-win bonus). It offers every cleared stage within ROTATION_BAND of the best XP a
-- minute and names the one played least today (Goals.dayRecord), ties to the best XP a minute, so the line moves between
-- them. The best stage's plain XP a minute sets the bar. A stage of another dungeon with no win there today counts its
-- first-win bonus toward the bar (Goals.visitRate: FIRST_WIN_SHARE more, never past the best stage's rate), so an older
-- dungeon that pays a little less gets one visit a day and the visit never pays more than the best stage would.
-- ROTATION_EXTRAS (off: in the measured runs a rotation Heroic lost a third of its runs) lets a dungeon's Heroic join (its
-- dungeon has a stage in the band, it is within the margin, its weekly Candle is still to win and it was not played today)
-- and today's daily when it pays as well (until it is won today). Neither sets the bar. Without a clock it is the best stage.
Goals.REPLAY_RUN_TURNS = 3
Goals.REPLAY_MARGIN = 1
Goals.ROTATION_BAND = 0.85
Goals.ROTATION_AFTER = "uldaman"
Goals.ROTATION_EXTRAS = false

-- A stage's repeat XP and turns: every floor's floorXp and the boss's bossXp (no first clear), 3 turns a floor.
local function repeatPay(s)
  local rw = type(s.rewards) == "table" and s.rewards or {}
  local floors = type(s.floors) == "table" and #s.floors or 0
  return floors * (tonumber(rw.floorXp) or 0) + (tonumber(rw.bossXp) or 0), floors * 3
end
local function rateOf(xp, turns) return xp / math.max(1, turns + Goals.REPLAY_RUN_TURNS) end

-- #107: is the rotation open (the first-win bonus too)? Uldaman's main stage is cleared.
function Goals.rotationOpen(p)
  return type(p) == "table" and ns.Stages.cleared(p, Goals.ROTATION_AFTER) == true
end

-- #107: the id a play is counted under today: "<dungeon>/<stage>", "<dungeon>/heroic" for its Heroic. A daily's tiers are
-- one-stage dungeons, so "<tier>/<tier>".
function Goals.playId(dungeon, stage, heroic)
  return tostring(dungeon) .. "/" .. (heroic and "heroic" or tostring(stage or dungeon))
end

-- The stages and Heroics and daily the replay goal can name, each { dungeon, stage, runKey, name, xp, turns, rate (plain XP
-- a minute), score (with the first-win bonus when its dungeon has no win today), recommended, id, heroic, daily }, best
-- score first (ties to the better plain rate, then chain order). `level` is the team's (rounded average), `now` the clock, `rec` today's record
-- ({ plays, won }; default Goals.dayRecord). Before the rotation opens, or without a clock, the one best stage.
function Goals.replayOptions(p, level, now, rec)
  local cap = level - Goals.REPLAY_MARGIN
  local stages, best = {}, nil
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    if d and not d.ranked and ns.Profile.isUnlocked(p, key) then
      for _, s in ipairs(ns.Stages.list(key)) do
        if (tonumber(s.recommended) or 1) <= cap and ns.Stages.cleared(p, key, s.key) then
          local xp, turns = repeatPay(s)
          local rate = rateOf(xp, turns)
          if xp > 0 then
            stages[#stages + 1] = { dungeon = key, stage = s.key, runKey = ns.Stages.runKey(s),
              name = s.main and d.name or s.name, xp = xp, turns = turns, rate = rate, score = rate,
              recommended = tonumber(s.recommended) or 1, id = Goals.playId(key, s.key) }
            if not best or rate > best.rate then best = stages[#stages] end
          end
        end
      end
    end
  end
  if not best then return {} end
  local t = nowSeconds(now)
  if not t or not Goals.rotationOpen(p) then return { best } end
  rec = rec or Goals.dayRecord(p, now) or { plays = {}, won = {} }
  local plays, won = rec.plays or {}, rec.won or {}
  local bar = best.rate * Goals.ROTATION_BAND
  local function score(o)
    o.score = (won[o.dungeon] or o.dungeon == best.dungeon) and o.rate or Goals.visitRate(o.rate, best.rate)
    return o.score >= bar
  end
  local out, inBand = {}, {}
  for _, o in ipairs(stages) do
    if score(o) then
      o.order = #out + 1
      out[#out + 1] = o
      inBand[o.dungeon] = true
    end
  end
  if Goals.ROTATION_EXTRAS then
    -- The Heroic of a dungeon in the band, within the margin, whose weekly Candle ("heroic:<dungeon>") is still to win, not
    -- played today (a lost Heroic does not come straight back).
    local e = p.economy
    local keys = type(e) == "table" and type(e.keys) == "table" and e.keys or {}
    for _, key in ipairs(ns.DungeonOrder) do
      local d = ns.Dungeons[key]
      local h = inBand[key] and type(d.heroic) == "table" and d.heroic or nil
      local medals = type(p.medals) == "table" and type(p.medals[key]) == "table" and p.medals[key] or nil
      local exp = tonumber(keys["heroic:" .. key])
      local id = Goals.playId(key, key, true)
      if h and medals and medals.cleared == true and (tonumber(h.recommended) or 99) <= cap and not (exp and exp > t)
        and not plays[id] then
        local xp, turns = repeatPay(ns.Stages.main(key) or d)
        xp = math.floor(xp * (tonumber(h.rewardMult) or 1))
        local o = { dungeon = key, stage = key, name = "Heroic " .. d.name, xp = xp, turns = turns, rate = rateOf(xp, turns),
          recommended = tonumber(h.recommended) or 1, id = id, heroic = true }
        if xp > 0 and score(o) then o.order = #out + 1; out[#out + 1] = o end
      end
    end
    -- Today's daily: its highest open tier within the margin, when its XP a minute (the Faire's multiplier too) is in the
    -- band, until it is won today.
    local Daily = ns.Daily
    local spec = Daily and Daily.today(now)
    if spec and spec.tiers then
      local wonToday = false
      for _, tier in ipairs(Daily.TIERS) do
        if spec.tiers[tier] and won[spec.tiers[tier]] then wonToday = true end
      end
      for i = #Daily.TIERS, 1, -1 do
        local tier = spec.tiers[Daily.TIERS[i]]
        local d = tier and ns.Dungeons[tier]
        if not wonToday and d and Daily.canStart(p, tier, now) and (tonumber(d.recommended) or 99) <= cap then
          local stamp = Daily.stamp(tier, now)
          local xp, turns = repeatPay(ns.Stages.main(tier) or d)
          xp = math.floor(xp * (stamp and tonumber(stamp.xpMult) or 1))
          local o = { dungeon = tier, stage = tier, name = spec.title, xp = xp, turns = turns, rate = rateOf(xp, turns),
            recommended = tonumber(d.recommended) or 1, id = Goals.playId(tier, tier), daily = true }
          if xp > 0 and score(o) then o.order = #out + 1; out[#out + 1] = o end
          break
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if a.rate ~= b.rate then return a.rate > b.rate end -- a capped visit never ties ahead of the stage it is capped at
    return a.order < b.order
  end)
  return out
end

-- #107: what a first-win visit pays a minute: the stage's rate with the bonus, never past the best stage's.
function Goals.visitRate(rate, bestRate)
  return math.max(rate, math.min(rate * (1 + Goals.FIRST_WIN_SHARE), bestRate))
end

-- #107: the option played least, by `plays` ({ [id] = n }), ties to the list's order (the best score).
function Goals.rotationPick(options, plays)
  local pick, fewest
  for _, o in ipairs(options) do
    local n = plays and tonumber(plays[o.id]) or 0
    if not fewest or n < fewest then pick, fewest = o, n end
  end
  return pick
end

-- #107: today's plays and wins, kept in profile.replayDay = { day, plays = { [play id] = n }, won = { [dungeon] = true } }.
-- `day` is Daily.date's (the daily reset's) day number. Optional (nil until the first run with a clock) and repaired on
-- load (Goals.repairDay); a record of another day reads as none.
-- Once the rotation is open, the first win of the day in each different chain dungeon pays more creature XP when it is a
-- visit: a replay of a cleared stage (not a first clear, a Heroic or a daily) in a dungeon other than the best stage's at
-- the team's level. It pays FIRST_WIN_SHARE of the run's XP, cut so the visit's XP a minute (by the line's estimate) is no
-- more than the best stage's: a visit never beats staying, so the bonus cannot speed the climb. No Candles.
Goals.FIRST_WIN_SHARE = 0.25
Goals.PLAYS_MAX = 999
function Goals.dayOf(now)
  local Daily = ns.Daily
  local date = Daily and nowSeconds(now) and Daily.date(now) or nil
  return date and date.day or nil
end
function Goals.dayRecord(p, now)
  local day = Goals.dayOf(now)
  local r = type(p) == "table" and p.replayDay or nil
  if day and type(r) == "table" and r.day == day then return r end
  return nil
end
function Goals.repairDay(r)
  if type(r) ~= "table" then return nil end
  local day = tonumber(r.day)
  if not day or day ~= day or day <= 0 or day == math.huge then return nil end
  local out = { day = math.floor(day), plays = {}, won = {} }
  for k, v in pairs(type(r.plays) == "table" and r.plays or {}) do
    local n = tonumber(v)
    if type(k) == "string" and n and n >= 1 and n == n then out.plays[k] = math.min(Goals.PLAYS_MAX, math.floor(n)) end
  end
  for k, v in pairs(type(r.won) == "table" and r.won or {}) do
    if type(k) == "string" and v == true then out.won[k] = true end
  end
  return out
end
-- The bonus for a visit (see above): run is the finished run, xp its creature XP. 0 when it is no visit.
local function visitBonus(p, run, xp)
  local d = ns.Dungeons[run.dungeon]
  if not d or d.ranked or run.heroic or (ns.Daily and ns.Daily.isDaily(run.dungeon)) then return 0 end
  local sum, n = 0, 0
  for _, m in ipairs(type(run.team) == "table" and run.team or {}) do
    local e = type(m) == "table" and p.collection[m.uid]
    if e then sum, n = sum + (tonumber(e.level) or 1), n + 1 end
  end
  if n == 0 then return 0 end
  local best = Goals.replayOptions(p, math.floor(sum / n + 0.5))[1]
  local stage = ns.Stages.get(run.dungeon, run.stage or run.dungeon)
  if not (best and stage) or best.dungeon == run.dungeon then return 0 end
  local est, turns = repeatPay(stage)
  local room = math.floor(best.rate * (turns + Goals.REPLAY_RUN_TURNS) - est)
  return math.max(0, math.min(math.floor((tonumber(xp) or 0) * Goals.FIRST_WIN_SHARE), room))
end
-- Inside Game.finishRun's claimed guard (once per run): counts the play under today's record and returns the first-win
-- bonus XP (0 when none). Without a clock nothing is written.
function Goals.recordPlay(p, run, victory, firstClear, xp, now)
  local day = Goals.dayOf(now)
  if not day or type(run) ~= "table" or type(run.dungeon) ~= "string" then return 0 end
  local r = Goals.dayRecord(p, now)
  if not r then
    r = { day = day, plays = {}, won = {} }
    p.replayDay = r
  end
  local id = Goals.playId(run.dungeon, run.stage, run.heroic)
  r.plays[id] = math.min(Goals.PLAYS_MAX, (tonumber(r.plays[id]) or 0) + 1)
  if not victory or r.won[run.dungeon] then return 0 end
  r.won[run.dungeon] = true
  if firstClear or not Goals.rotationOpen(p) then return 0 end
  return visitBonus(p, run, xp)
end

-- The stage the replay goal names: the rotation's pick (Goals.replayOptions, Goals.rotationPick on today's plays).
-- `now` is optional (nil: the best stage, as before #107).
function Goals.replayStage(p, level, now)
  local rec = Goals.dayRecord(p, now)
  return Goals.rotationPick(Goals.replayOptions(p, level, now, rec), rec and rec.plays)
end

-- The "behind" goal (wave 8): the team averages more than a level under the frontier stage's recommended level and
-- nothing can be done about it right now (no Train level is affordable, no limit break or plus point, no awakening):
-- replay the cleared stage with the best XP a minute (Goals.replayStage). It sits ahead of the frontier stage, the one
-- case where the line leaves the stage while the chain has a frontier (DESIGN.md "The Next line"). Quiet when every team
-- member is at its cap (XP would be lost) or no cleared stage is a level under the team's.
-- The frontier stage's recommended level when the team averages more than a level under it (ctx.level < want - 1),
-- else nil. The economy model reads it to leave the chain for a replay, the same rule as the goal below.
function Goals.farBehind(ctx)
  local f = ctx.frontier
  if not f or #ctx.team == 0 then return nil end
  local want = (f.stage and tonumber(f.stage.recommended)) or f.recommended or 1
  if ctx.level >= want - 1 then return nil end
  return want
end
-- #99: how far the climb is. The replays the line will ask for before it lets go: wins until the team's level (the rounded
-- average, Goals.context) is a level under `want` (Goals.farBehind), each win paying the stage Goals.replayStage names at
-- the level the team has then (so the count follows the line when a better stage opens on the way). A read-only copy of
-- each member's level, XP and cap takes the XP (Progression.addXp's rule, run on locals); the entries never change.
-- nil when no stage is named or the team cannot get there within Goals.WINS_MAX wins (members at their caps). Base XP:
-- Rested XP, the first-win bonus (#107) and gold that buys a Train level on the way can only make it fewer. #107: each
-- win is the rotation's next pick (Goals.rotationPick on a copy of today's plays).
Goals.WINS_MAX = 300
function Goals.winsLeft(ctx, want)
  want = tonumber(want)
  if not want or #ctx.team == 0 then return nil end
  local P = ns.Progression
  local sim = {}
  for _, m in ipairs(ctx.team) do
    local e = m.entry
    sim[#sim + 1] = { level = tonumber(e.level) or 1, xp = tonumber(e.xp) or 0, cap = P.levelCap(e) }
  end
  local function average()
    local sum = 0
    for _, m in ipairs(sim) do sum = sum + m.level end
    return math.floor(sum / #sim + 0.5)
  end
  local level = average()
  -- #107: the wins follow the rotation, on a copy of today's record: each win is a play, and its dungeon's win today.
  local rec = Goals.dayRecord(ctx.p, ctx.now)
  local sr = { plays = {}, won = {} }
  for id, n in pairs(rec and rec.plays or {}) do sr.plays[id] = n end
  for k, v in pairs(rec and rec.won or {}) do sr.won[k] = v end
  local wins = 0
  while level < want - 1 do
    local pick = Goals.rotationPick(Goals.replayOptions(ctx.p, level, ctx.now, sr), sr.plays)
    if not (pick and pick.xp > 0) or wins >= Goals.WINS_MAX then return nil end
    wins = wins + 1
    sr.plays[pick.id] = (sr.plays[pick.id] or 0) + 1
    sr.won[pick.dungeon] = true
    for _, m in ipairs(sim) do
      if m.level < m.cap then
        m.xp = m.xp + math.floor(pick.xp)
        while m.level < m.cap and m.xp >= P.xpToNext(m.level) do
          m.xp = m.xp - P.xpToNext(m.level)
          m.level = m.level + 1
        end
        if m.level >= m.cap then m.xp = 0 end
      end
    end
    level = average()
  end
  return wins
end
local function replay(ctx)
  local f = ctx.frontier
  if ctx.db.run then return nil end
  local want = Goals.farBehind(ctx)
  if not want then return nil end
  if train(ctx) or atCap(ctx) or awaken(ctx) then return nil end
  local room = false
  for _, m in ipairs(ctx.team) do
    if (m.entry.level or 1) < ns.Progression.levelCap(m.entry) then room = true end
  end
  if not room then return nil end
  local pick = Goals.replayStage(ctx.p, ctx.level, ctx.now) -- #107: the rotation
  if not pick then return nil end
  local d = ns.Dungeons[f.key]
  local wantName = (f.stage and not f.stage.main and f.stage.name) or d.name
  local wins = Goals.winsLeft(ctx, want)
  local text
  if wins then -- #99: the end of the climb
    text = "Replay " .. pick.name .. " for XP: about " .. plural(wins, "more win", "more wins") .. " until " .. wantName ..
      " (level " .. fmtInt(want) .. ")."
  else
    text = "Replay " .. pick.name .. " for XP: your team is level " .. fmtInt(ctx.level) .. " and " .. wantName ..
      " asks for level " .. fmtInt(want) .. "."
  end
  return { kind = "replay", target = pick.dungeon, stage = pick.stage, level = ctx.level, want = want, wins = wins,
    heroic = pick.heroic, daily = pick.daily, text = text } -- #107: a Heroic or the daily can be the pick
end

-- The fixes "prepare" tries, in order (atCap: wave 8's integration of #83's sinks, after train). replay (wave 8) comes
-- before evolvePrep: it only speaks when train, atCap and awaken have nothing, and then a replay is what can be done now
-- (it earns the level or the gold evolvePrep would ask for).
Goals.FIX_ORDER = { "evolveReady", "replay", "evolvePrep", "train", "atCap", "awaken" }
Goals.FIXES = { evolveReady = evolveReady, replay = replay, evolvePrep = evolvePrep, train = train, atCap = atCap,
  awaken = awaken }

---------------------------------------------------------------------------------------------------------------- sources

local S = {}
Goals.SOURCES = S

-- Is the team behind the frontier? "level" (it averages under the frontier's recommended level), "leader" (hard content
-- is next and the leader is not an evolved form) or nil.
function Goals.behind(ctx)
  local f = ctx.frontier
  if f and #ctx.team > 0 and ctx.level < (f.recommended or 1) then return "level" end
  local lead = ns.Game.leaderEvolution(ctx.db)
  if lead ~= nil and not lead.evolved and lead.evolvesTo ~= nil and ns.Game.hardTarget(ctx.db) ~= nil then return "leader" end
  return nil
end

function S.prepare(ctx)
  ctx.behind = Goals.behind(ctx)
  if not ctx.behind then return nil end
  for _, name in ipairs(Goals.FIX_ORDER) do
    local fix = Goals.FIXES[name]
    local goal = fix and fix(ctx)
    if goal then return goal end
  end
  return nil
end

-- The "behind" goal on its own (the replay fix above), whatever else the line would say: the economy model
-- (tools/qa/review78_economy.lua) asks this after its Training, so the model and a player who follows the line agree.
function Goals.replayGoal(db, now)
  if not (db and db.profile and db.profile.starter) then return nil end
  local ctx = Goals.context(db, now) -- #107: the clock, for the rotation
  ctx.behind = Goals.behind(ctx)
  if ctx.behind ~= "level" then return nil end
  return replay(ctx)
end

function S.frontier(ctx)
  local f = ctx.frontier
  if not f then return nil end
  local d = ns.Dungeons[f.key]
  local stage = f.stage
  if stage and not stage.main then
    -- No "Next stage:" lead-in: the line already starts with "Next:".
    return { kind = "dungeon", target = f.key, stage = stage.key, unlocks = f.unlocks,
      text = stage.name .. ", stage " .. fmtInt(stage.index) .. " of " .. fmtInt(stage.count) .. " in " .. d.name .. "." }
  end
  local text = "Clear " .. d.name
  if f.unlocks then text = text .. " to open " .. ns.Dungeons[f.unlocks].name end
  return { kind = "dungeon", target = f.key, unlocks = f.unlocks, text = text .. "." }
end

function S.spend(ctx)
  if ctx.db.run then return nil end
  local E = ns.Economy
  local price = ns.Draws and ns.Draws.price() or nil
  local candles = E and E.balance(ctx.db) or 0
  if price and candles >= price then
    return { kind = "draw", candles = candles,
      text = plural(candles, "Candle", "Candles") .. ": enough for a recruit draw." }
  end
  -- Wave 8: a limit break that can be paid now is something to spend on too; plus points are not (they never run out
  -- of room for long and would bury every goal below).
  return awaken(ctx) or capSink(ctx, false)
end

function S.daily(ctx)
  local Daily = ns.Daily
  if not (Daily and ctx.now) then return nil end
  local spec = Daily.today(ctx.now)
  if not (spec and spec.tiers) or Daily.cleared(ctx.p, spec.key) then return nil end
  for _, tier in ipairs(Daily.TIERS) do
    local key = spec.tiers[tier]
    if key and Daily.canStart(ctx.p, key, ctx.now) then
      return { kind = "daily", target = key,
        text = "Today's daily: " .. spec.title .. ". Its first win pays a Candle." }
    end
  end
  return nil
end

S.evolve = evolveReady

---------------------------------------------------------------------------------------------------------------- after the chain

-- #99: what a finished player can do now. These sources speak only once the chain is done (ctx.done); while it has a
-- frontier the frontier source says the stage anyway. Each one goes quiet once it is done: the evolution makes the form
-- owned, the Heroic win writes its weekly key, a tournament score this week ends that goal.

-- The clock's seconds: ctx.now is the UI's clock table ({ now, weekEnds, dayEnds }) or a number; nil without one.
local function seconds(now)
  local t = type(now) == "table" and tonumber(now.now) or tonumber(now)
  if t and t == t and t > 0 then return t end
  return nil
end

-- A new form: the cheapest evolution, anywhere in the collection (the bench too), into a form no entry has yet, that
-- can be paid right now (Progression.canEvolve: level, trophy and gold). Ties go to the collection's order (Profile.uids).
-- Spare copies (#74) of an owned form do not count, so the goal clears when the evolution is done.
function S.forms(ctx)
  if not ctx.done or ctx.db.run then return nil end
  local p, P = ctx.p, ns.Progression
  local owned = {}
  for _, e in pairs(p.collection) do owned[e.key] = true end
  local best
  for _, uid in ipairs(ns.Profile.uids(p)) do
    local e = p.collection[uid]
    local c = e and ns.Creatures[e.key]
    if c and c.evolvesTo then
      for _, into in ipairs(P.evolutionChoices(e.key)) do
        local gold = tonumber(c.evolveGold) or 0
        if ns.Creatures[into] and not owned[into] and (not best or gold < best.gold) and P.canEvolve(p, e, into) then
          best = { uid = uid, entry = e, def = c, into = into, gold = gold }
        end
      end
    end
  end
  if not best then return nil end
  -- The trophy, when one is needed, is in the bag already (canEvolve): the sentence names the gold only, to fit two lines.
  return { kind = "evolve", ready = true, target = best.uid, key = best.entry.key, into = best.into, gold = best.gold,
    text = "Evolve " .. best.def.name .. " into " .. ns.Creatures[best.into].name .. " for " .. thousands(best.gold) ..
      " gold: a new form." }
end

-- The next Heroic not won this week: chain order, one the team is within a level of (the rule Goals.farBehind uses for
-- the stage), whose weekly Candle key (Economy "heroic:<dungeon>", written by a win) has not been written this week.
-- Quiet without a clock.
function S.heroic(ctx)
  if not ctx.done or ctx.db.run then return nil end
  local t = seconds(ctx.now)
  if not t or #ctx.team == 0 then return nil end
  local e = ctx.p.economy
  local keys = type(e) == "table" and type(e.keys) == "table" and e.keys or {}
  local spec = ns.Economy and ns.Economy.SOURCES and ns.Economy.SOURCES.heroic
  local candles = spec and tonumber(spec.amount) or nil
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    local h = d and type(d.heroic) == "table" and d.heroic or nil
    if h and ns.Game.heroicUnlocked(ctx.db, key) and ctx.level >= (tonumber(h.recommended) or 1) - 1 then
      local exp = tonumber(keys["heroic:" .. key])
      if not (exp and exp > t) then
        return { kind = "heroic", target = key, heroic = true, candles = candles,
          text = "Heroic " .. d.name .. ": win it this week" ..
            (candles and (" for " .. plural(candles, "Candle", "Candles")) or "") .. "." }
      end
    end
  end
  return nil
end

-- The Ranking Tournament (#93): open, no score this week yet, and the active team (no helper) meets this week's rule.
-- Reads profile.tournament and never creates it (Tournament.settle does, from the UI).
function S.tournament(ctx)
  local Tour = ns.Tournament
  if not ctx.done or ctx.db.run or not ctx.now then return nil end
  if not (Tour and Tour.isOpen and Tour.week and Tour.build and Tour.teamAllowed) then return nil end
  if not Tour.isOpen(ctx.p) then return nil end
  local w = Tour.week(ctx.db, ctx.now)
  if not (w and w.id) then return nil end
  local rec = ctx.p.tournament
  if type(rec) == "table" and rec.week == w.id and rec.best then return nil end
  local ok, built = pcall(Tour.build, w.id)
  local rule = ok and type(built) == "table" and built.rule or nil
  if type(rule) ~= "table" then return nil end
  local members = ns.Run.members(ctx.p, ns.Profile.teamUids(ctx.p))
  if #members == 0 or not Tour.teamAllowed(rule.id, members) then return nil end
  local text = "Ranking Tournament: "
  if rule.id == nil or rule.id == "open" then
    text = text .. "any team may enter this week. Play it for a grade and Candles."
  else
    text = text .. "your team fits this week's rule (" .. tostring(rule.name) .. "). Play it for a grade and Candles."
  end
  return { kind = "tournament", target = "tournament", rule = rule.id, text = text }
end

-- #99: the saved team that meets a dungeon's Restricted rule (Game.restrictedCheck, no helper): the active team when it
-- does, else the lowest-numbered one that does; nil when none does. The answer depends on the rule only, so it is kept
-- per rule on ctx (one Goals.next call): Home asks on every refresh, for up to every dungeon.
function Goals.restrictedTeam(ctx, key)
  local Game = ns.Game
  if not Game.restrictedCheck then return nil end
  local d = ns.Dungeons[key]
  local rule = d and d.medals and d.medals.restricted and d.medals.restricted.rule
  if not rule then return nil end
  ctx.restricted = ctx.restricted or {}
  local known = ctx.restricted[rule]
  if known ~= nil then return known or nil end
  local found = Goals.restrictedTeamFor(ctx, key)
  ctx.restricted[rule] = found or false
  return found
end
function Goals.restrictedTeamFor(ctx, key)
  local Game = ns.Game
  local function met(i)
    if type(ctx.p.teams[i]) ~= "table" then return false end
    local check = Game.restrictedCheck(ctx.db, key, i)
    return type(check) == "table" and check.met == true
  end
  local active = ctx.p.activeTeam or 1
  if met(active) then return active end
  for i = 1, ns.Profile.teamCount(ctx.p) do
    if i ~= active and met(i) then return i end
  end
  return nil
end

-- A missing medal of an open dungeon. #99: after the chain a Restricted medal is a goal only when a saved team meets
-- its rule, and the line names that team when it is not the active one; otherwise "build" below says what to build.
function S.medal(ctx)
  for _, key in ipairs(ns.DungeonOrder) do
    if ns.Profile.isUnlocked(ctx.p, key) then
      for _, m in ipairs(ns.Game.dungeonMedals(ctx.db, key)) do
        if not m.earned and m.id ~= "heroic" then -- Heroic medals are not a "Next:" goal (Revision 4)
          local text = ns.Dungeons[key].name .. " medal " .. m.name .. ": " .. m.desc .. "."
          if not (ctx.done and m.id == "restricted") then
            return { kind = "medal", target = key, medal = m.id, text = text }
          end
          local team = Goals.restrictedTeam(ctx, key)
          if team then
            local named = team ~= (ctx.p.activeTeam or 1)
            if named then text = text .. " Team " .. fmtInt(team) .. " qualifies." end
            return { kind = "medal", target = key, medal = m.id, team = team, teamNamed = named or nil, text = text }
          end
        end
      end
    end
  end
  return nil
end

-- #99: what a team needs for each Restricted rule, after "Build a team ".
Goals.BUILD = {
  noFire = "with no Fire creatures", noShadow = "with no Shadow creatures", noFrost = "with no Frost creatures",
  noHealers = "with no healers", oneFamily = "of one family",
}
local function buildWhat(rule)
  if rule == "smallTeam" then return "of " .. fmtInt(ns.Progression.SMALL_TEAM) .. " or fewer, helper included," end
  return Goals.BUILD[rule]
end

-- #99, after the chain only: the first Restricted medal no saved team qualifies for, as the team to build. It ranks below
-- the goals the player can act on now.
function S.build(ctx)
  if not ctx.done then return nil end
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    local m = d and d.medals and d.medals.restricted
    local have = ctx.p.medals and ctx.p.medals[key]
    if m and ns.Profile.isUnlocked(ctx.p, key) and not (type(have) == "table" and have.restricted)
      and not Goals.restrictedTeam(ctx, key) then
      local what = buildWhat(m.rule)
      if what then
        return { kind = "medal", target = key, medal = "restricted", build = true, rule = m.rule,
          text = "Build a team " .. what .. " for the Restricted medal in " .. d.name .. "." }
      end
    end
  end
  return nil
end

-- The Proving Grounds (Revision 9): its next grade, once a scored win set a best one. #82: a "grade", since "Rank" is the
-- Adventurer Rank in the title bar; #99: the line says "grade" too, as the tournament does (the kind stays "rank").
function S.grade(ctx)
  for _, key in ipairs(ns.DungeonOrder) do
    local info = ns.Profile.isUnlocked(ctx.p, key) and ns.Game.rankedInfo(ctx.db, key) or nil
    if info and info.nextRank then
      return { kind = "rank", target = key, rank = info.nextRank.id,
        text = ns.Dungeons[key].name .. ": reach grade " .. info.nextRank.id .. " for " .. thousands(info.nextRank.min) ..
          " points. Your best is " .. thousands(info.best) .. "." }
    end
  end
  return nil
end

function S.contract(ctx)
  if not ns.Game.contractsUnlocked(ctx.db) then return nil end
  local c = ctx.p.contract
  if type(c) == "table" and c.key then
    return { kind = "contract", contract = c.key, text = "Contract: " .. ns.Describe.contractLine(c) .. "." }
  end
  return { kind = "contract", text = "Pick a recruitment contract: win runs to recruit any creature." }
end

function S.collection(ctx)
  local owned, total = 0, 0
  for key in pairs(ns.Creatures) do
    if ns.Progression.contractable(key) then
      total = total + 1
      if ns.Profile.lineEntry(ctx.p, key) then owned = owned + 1 end
    end
  end
  return { kind = "none", text = "Collection: " .. fmtInt(owned) .. " / " .. fmtInt(total) .. " creatures." }
end

-- #99: forms, heroic and tournament speak only after the chain (ctx.done). forms leads them, ahead of spend, whose
-- limit break would bury it.
-- "build" (#99) comes after the goals that can be done now and before the contract, which always has something to say.
Goals.ORDER = { "prepare", "evolve", "frontier", "forms", "spend", "daily", "heroic", "tournament", "medal", "grade",
  "build", "contract", "collection" }

---------------------------------------------------------------------------------------------------------------- feeding

local function insert(list, name, before)
  for i, n in ipairs(list) do if n == name then table.remove(list, i); break end end
  for i, n in ipairs(list) do
    if n == before then table.insert(list, i, name); return end
  end
  list[#list + 1] = name
end

-- Adds (or moves) a source: fn(ctx) -> goal or nil, placed in front of `before` (nil: last).
function Goals.add(name, fn, before)
  S[name] = fn
  insert(Goals.ORDER, name, before)
end

-- Adds (or moves) a fix the "prepare" source tries, in front of `before` (nil: last).
function Goals.addFix(name, fn, before)
  Goals.FIXES[name] = fn
  insert(Goals.FIX_ORDER, name, before)
end

---------------------------------------------------------------------------------------------------------------- the line

-- The goal for Home: { kind, text, target, ... } (Game.nextGoal's shape) and the name of the source that gave it
-- (goal.source). `now` is the UI's clock (Daily.date takes it); without one the daily source is quiet.
function Goals.next(db, now)
  local p = db.profile
  if not p.starter then return { kind = "none", text = "", source = "none" } end
  local ctx = Goals.context(db, now)
  for _, name in ipairs(Goals.ORDER) do
    local fn = S[name]
    local goal = fn and fn(ctx)
    if goal then
      goal.source = name
      return goal
    end
  end
  return { kind = "none", text = "", source = "none" }
end

