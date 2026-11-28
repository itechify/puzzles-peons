local ADDON, ns = ...
-- Ranking Tournaments (#93): a weekly scored dungeon, with a board of the scores heard from guildmates and friends. Pure:
-- no WoW API and no clock of its own. The UI passes the clock (UI.Data.clock: { now, weekEnds, dayEnds }), the one the
-- Candles take. Content is in Content/Tournament.lua.
--
-- The week. Its number is the Tuesday 15:00 UTC grid week nearest the end of the current week (Economy.weekEnd: the
-- client's own weekly reset when it gives a believable one). Players on one realm share a reset, so they share the number;
-- a client without a reset hint lands on the same number as long as its region's reset is within three and a half days of
-- Tuesday 15:00 UTC (every region's is). The number goes on the wire and into every seed and key with fmtInt.
--
-- The dungeon. Tournament.build(week) draws the week's dungeon from the week number alone: two trash themes, an elite, a
-- boss and a team rule. Five floors every week. From week DRAW_FROM on (#101) the rule and the boss come from shuffled
-- blocks, so neither repeats the week before's; the wire's version keeps clients with the older draw apart. Every enemy is reshaped as it spawns
-- (Tournament.shape, called by Run.scaledEnemy) to its floor's strength in ns.TournamentShape, keeping its share of its
-- pool's average, so every week scores on the same scale; and it never recruits. The single dungeon entry
-- ns.Dungeons.tournament has its floors rebuilt in place for the week being played (Tournament.install): Game.startRun
-- installs the current week and stamps it on the run (run.tournament = { week, rule }), and Stages.ofRun re-installs
-- the run's own week, so a run that crosses the reset, or is resumed after a /reload in the next week, keeps playing the
-- dungeon it began.
--
-- The rule. Checked once, at the start, against the team with its borrowed helper (Progression.RESTRICTIONS, the
-- Restricted medals' rules). "open" has none.
--
-- The score. Ranked.parts, the Proving Grounds' four parts, unchanged: speed, combos, damage and HP left. A run that used
-- a continue is not scored (it still pays its XP and gold). The best score of the week counts.
--
-- The prizes go by grade (ns.TournamentGrades, fixed thresholds), never by place: reaching a grade pays its prize and the
-- prizes of the grades under it that this week has not paid yet. Commendations always; Candles (A and S) from the
-- "tournament" weekly family, through a key per week and grade, and a grade's Candle counts as claimed only once it was
-- paid (or its key shows it was), so a win against a full cap or without a clock leaves it to the next win. S also
-- gives the week's champion title (profile.tournament.champion counts the weeks).
--
-- The board. Scores heard over the addon channels (UI/TournamentNet.lua) are filed with Tournament.hear: the week must be
-- the receiver's, the score a whole number from 0 to MAX_SCORE, the sender not one the player hid, and the board keeps at
-- most BOARD_MAX names (a lower score than the lowest kept is not filed once it is full). The grade is never read from the
-- wire. The board is saved, so it survives a /reload and a relog, and it is cleared when the week rolls over.
--
-- Hidden players. Any score on the wire can be forged (a one-line /script sends one), so the board is bragging rights
-- only: nothing is paid for a place on it. The player can hide a sender (Tournament.hide): their entry goes and their
-- scores are dropped from then on, every week, until shown again (Tournament.unhideAll). The list outlives the week and
-- the draw, and holds at most HIDDEN_MAX names.
--
-- The week's end (Tournament.settle). The first call in a new week closes the old one: the player's place on the old
-- board (one plus the number of scores above theirs), shown on the panel. Nothing is paid for it (1.0: the first-place
-- bonus went, since another player's forged score could take it). A save from before keeps its paid week's line (last.bonus,
-- gold, commendations). Once per week: the settled week is profile.tournament.last.
--
-- profile.tournament = { week, draw, best, parts, turns, grade, wins, claimed = { [grade] = true }, candled = { [grade] = true },
--   titled, champion, board = { [norm] = { name, score, champ, at, via } }, hidden = { [norm] = name },
--   last = { week, score, grade, place, of, bonus, gold, commendations } }

local Tournament = {}
ns.Tournament = Tournament

local floor = math.floor
local fmtInt = ns.Util.fmtInt

Tournament.KEY = "tournament"
Tournament.KIND = "tournament"
Tournament.WEEK = 604800
Tournament.WEEK_OFFSET = 5 * 86400 + 15 * 3600 -- Tuesday 15:00 UTC, Economy's fallback weekly reset
Tournament.FLOORS = 5
Tournament.BOARD_MAX = 50
Tournament.NAME_MAX = 28
Tournament.CHAMP_MAX = 999
Tournament.HIDDEN_MAX = 50 -- players hidden from the board
Tournament.CANDLE_LIFE = 8 * 86400 -- a grade's Candle key outlives its week

-- The highest score the Proving Grounds' formula can give.
function Tournament.maxScore()
  local R = ns.Ranked
  return R.SPEED_TURNS * R.SPEED_PER_TURN + R.COMBO_CAP * R.COMBO_PER_COMBO + R.DAMAGE_CAP + R.HP_POINTS
end
Tournament.MAX_SCORE = Tournament.maxScore()

local function whole(v)
  local n = tonumber(v)
  if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
  return floor(n)
end

------------------------------------------------------------------------ the week

-- The week number of a week that ends at `ends` (epoch seconds).
function Tournament.weekNumber(ends)
  ends = tonumber(ends)
  if not ends or ends ~= ends or ends <= 0 then return nil end
  return floor((ends - Tournament.WEEK_OFFSET) / Tournament.WEEK + 0.5)
end

-- The current week: { id, ends, left (seconds) }, or nil without a clock. db (optional) lends Economy's saved reset.
function Tournament.week(db, clock)
  local Economy = ns.Economy
  local ends, t = Economy.weekEnd(type(db) == "table" and db or {}, clock)
  if not ends then return nil end
  return { id = Tournament.weekNumber(ends), ends = ends, left = math.max(0, ends - t) }
end

------------------------------------------------------------------------ the dungeon

function Tournament.isTournament(dungeonKey)
  local d = type(dungeonKey) == "string" and ns.Dungeons and ns.Dungeons[dungeonKey] or nil
  return type(d) == "table" and d.kind == Tournament.KIND
end

local function rule(id)
  for _, r in ipairs(ns.TournamentRules or {}) do
    if r.id == id then return r end
  end
  return nil
end
Tournament.rule = rule

local built = {}

-- #101: from week DRAW_FROM on, the rule and the boss come from shuffled blocks (Tournament.drawn below) instead of the
-- week's own draw, which repeated the week before's rule 74% of the time. Every week before DRAW_FROM keeps the first
-- draw exactly, so old and new clients agree on those weeks; from DRAW_FROM on they disagree, and the wire keeps them
-- apart (Tournament.wireVersion). DRAW_FROM is the week that starts Tuesday 2026-12-15 15:00 UTC.
Tournament.DRAW_FROM = 2972
Tournament.DRAW = 2 -- the draw this build makes; stamped on profile.tournament and on a tournament run

-- Which draw a week uses: 1 (the week's own draw) or 2 (the blocks).
function Tournament.drawOf(week)
  week = whole(week) or 0
  return week >= Tournament.DRAW_FROM and 2 or 1
end

-- The first draw (#93): everything from the week's own seed. Not cached.
local function firstDraw(week)
  local rng = ns.RNG.new(ns.RNG.seedFrom("tournament", fmtInt(week)))
  -- Neighbouring weeks' seeds sit close together, and so do their first draws: a few draws spread them apart.
  for _ = 1, 4 do rng:nextRaw() end
  local pools = ns.TournamentPools
  local ia = rng:int(1, #pools)
  local ib = rng:int(1, #pools - 1)
  if ib >= ia then ib = ib + 1 end
  local a, b = pools[ia], pools[ib]
  local elite = ns.TournamentElites[rng:int(1, #ns.TournamentElites)]
  local boss = ns.TournamentBosses[rng:int(1, #ns.TournamentBosses)]
  local r = ns.TournamentRules[rng:int(1, #ns.TournamentRules)]
  local add = (rng:int(1, 2) == 1 and a or b).pool
  add = add[rng:int(1, #add)]
  return { a = a, b = b, elite = elite, boss = boss, rule = r, add = add }
end

local function indexOf(list, v)
  for i, x in ipairs(list) do
    if x == v then return i end
  end
  return 1
end

local raw, orders = {}, {}

-- Block k's shuffle of a list's indexes, from the block's own seed.
local function rawOrder(tag, list, k)
  local id = tag .. ":" .. fmtInt(k)
  if raw[id] then return raw[id] end
  local rng = ns.RNG.new(ns.RNG.seedFrom("tournament-" .. tag, fmtInt(k)))
  for _ = 1, 4 do rng:nextRaw() end
  local order = {}
  for i = 1, #list do order[i] = i end
  rng:shuffle(order)
  raw[id] = order
  return order
end

-- Block k of a list (0 = the block that starts at DRAW_FROM): its shuffle, with the first two swapped when the first is
-- the one the block before ends on. With three entries or more the swap never moves the last one, so a block depends
-- only on its own seed and the block before's, never on a walk from DRAW_FROM.
local function blockOrder(tag, list, k)
  local id = tag .. ":" .. fmtInt(k)
  if orders[id] then return orders[id] end
  local order = {}
  for i, v in ipairs(rawOrder(tag, list, k)) do order[i] = v end
  local before
  if k == 0 then
    -- The week before DRAW_FROM: its first draw.
    local first = firstDraw(Tournament.DRAW_FROM - 1)
    before = indexOf(list, tag == "rules" and first.rule or first.boss)
  elseif #list >= 3 then
    before = rawOrder(tag, list, k - 1)[#list]
  else
    before = blockOrder(tag, list, k - 1)[#list]
  end
  if order[1] == before and #order > 1 then order[1], order[2] = order[2], order[1] end
  orders[id] = order
  return order
end

-- A week's rule and boss under the blocks (DRAW_FROM on): each rule once in every three weeks, each boss once in every
-- fifteen, and never the week before's. rule entry, boss key.
function Tournament.drawn(week)
  local n = (whole(week) or 0) - Tournament.DRAW_FROM
  if n < 0 then return nil end
  local rules, bosses = ns.TournamentRules, ns.TournamentBosses
  local rk, bk = floor(n / #rules), floor(n / #bosses)
  local r = rules[blockOrder("rules", rules, rk)[n - rk * #rules + 1]]
  local boss = bosses[blockOrder("bosses", bosses, bk)[n - bk * #bosses + 1]]
  return r, boss
end

-- The week's dungeon, the same for every player with this build: { week, draw, themes = { a, b } (pool entries), elite,
-- boss, rule (its entry), floors (five floor specs) }. Cached.
function Tournament.build(week)
  week = whole(week) or 0
  if built[week] then return built[week] end
  local d = firstDraw(week)
  local draw = Tournament.drawOf(week)
  if draw == 2 then d.rule, d.boss = Tournament.drawn(week) end
  local a, b = d.a, d.b
  local shape = ns.TournamentShape
  local floors = {
    { pool = a.pool, count = shape[1].count },
    { pool = b.pool, count = shape[2].count },
    { elite = d.elite, pool = a.pool, count = shape[3].count },
    { pool = b.pool, count = shape[4].count },
    { boss = d.boss, adds = { d.add } },
  }
  local w = { week = week, draw = draw, themes = { a, b }, elite = d.elite, boss = d.boss, rule = d.rule, floors = floors }
  built[week] = w
  return w
end

local installed

-- Puts a week's floors into ns.Dungeons.tournament (in place, so the entry's table is the same one everywhere).
function Tournament.install(week)
  week = whole(week)
  local d = ns.Dungeons and ns.Dungeons[Tournament.KEY]
  if not (week and type(d) == "table") then return nil end
  if installed == week then return d end
  local w = Tournament.build(week)
  for i = 1, Tournament.FLOORS do d.floors[i] = w.floors[i] end
  for i = #d.floors, Tournament.FLOORS + 1, -1 do d.floors[i] = nil end
  d.week, d.rule, d.boss = week, w.rule.id, w.boss
  installed = week
  return d
end

-- The week a run plays: run.tournament.week, installed. nil for another run.
function Tournament.ofRun(run)
  local t = type(run) == "table" and type(run.tournament) == "table" and run.tournament or nil
  local week = t and whole(t.week)
  if not week then return nil end
  Tournament.install(week)
  return week
end

-- The pool an enemy of this floor was drawn from (nil for an elite, the boss or a boss floor's add).
local function poolOf(spec, key)
  for _, k in ipairs(spec.pool or {}) do
    if k == key then return spec.pool end
  end
  return nil
end

local function average(list, field)
  local sum, n = 0, 0
  for _, k in ipairs(list) do
    local e = ns.Enemies[k]
    if e then sum, n = sum + (tonumber(e[field]) or 0), n + 1 end
  end
  return n > 0 and sum / n or 1
end

-- Reshapes a freshly made enemy of a tournament run (Run.scaledEnemy calls this before Heroic or Bloodmoon rules, which a
-- tournament run never has): HP and ATK to its floor's strength, and no recruit. An add on the boss floor counts as a
-- pool enemy of the pool it came from.
function Tournament.shape(run, e)
  local week = Tournament.ofRun(run)
  if not week or type(e) ~= "table" then return end
  e.recruit, e.dropRate, e.chance = nil, nil, nil
  local spec = ns.Stages.floors(run)[run.floor]
  local s = ns.TournamentShape[run.floor]
  if type(spec) ~= "table" or type(s) ~= "table" then return end
  local def = ns.Enemies[e.key] or {}
  local hp, atk
  if spec.boss == e.key then
    hp, atk = s.bossHp, s.bossAtk
  elseif spec.elite == e.key then
    hp, atk = s.eliteHp, s.eliteAtk
  else
    local list = poolOf(spec, e.key)
    if spec.adds then
      list = nil
      for _, th in ipairs(Tournament.build(week).themes) do
        for _, k in ipairs(th.pool) do
          if k == e.key then list = th.pool end
        end
      end
    end
    list = list or { e.key }
    hp = s.hp * (tonumber(def.hp) or 1) / average(list, "hp")
    atk = s.atk * (tonumber(def.atk) or 1) / average(list, "atk")
  end
  if hp then
    e.hp = floor(hp + 0.5)
    e.maxHp = e.hp
  end
  if atk then e.atk = floor(atk + 0.5) end
end

------------------------------------------------------------------------ opening and starting

function Tournament.gate()
  return ns.TournamentGate
end

local function cleared(p, key)
  local d = type(p) == "table" and type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(d) == "table" and (tonumber(d.clears) or 0) >= 1
end

-- Is the tournament open for this profile (its gate cleared)?
function Tournament.isOpen(p)
  local gate = Tournament.gate()
  return gate == nil or cleared(p, gate)
end

-- Can a tournament run start? true, week  or  false, reason ("noClock", "tournamentLocked").
function Tournament.canStart(db, clock)
  local w = Tournament.week(db, clock)
  if not w then return false, "noClock" end
  if not Tournament.isOpen(db.profile) then return false, "tournamentLocked" end
  return true, w
end

-- Does a team (Run.teamMembers' shape, the borrowed helper included) meet the week's rule? true, or false and the
-- members that break it.
function Tournament.teamAllowed(ruleId, members)
  if ruleId == nil or ruleId == "open" then return true end
  local P = ns.Progression
  local check = P.RESTRICTIONS[ruleId]
  if not check then return true end
  if #members > 0 and check(members) then return true end
  local offenders = P.OFFENDERS and P.OFFENDERS[ruleId] and P.OFFENDERS[ruleId](members) or {}
  return false, offenders
end

-- What a run carries from its start. draw (#101): the draw that built its dungeon (Tournament.DRAW).
function Tournament.stamp(week)
  local w = Tournament.build(week)
  return { week = week, rule = w.rule.id, draw = Tournament.DRAW }
end

-- #101: was this record (profile.tournament or run.tournament) made for the dungeon this build gives its week? A record
-- from a client without the blocks, for a week from DRAW_FROM on, was made for another dungeon.
function Tournament.sameDraw(rec, week)
  if Tournament.drawOf(week) == 1 then return true end
  return type(rec) == "table" and rec.draw == Tournament.DRAW
end

------------------------------------------------------------------------ grades

function Tournament.gradeFor(score)
  score = whole(score)
  if not score then return nil end
  for _, g in ipairs(ns.TournamentGrades) do
    if score >= (g.min or 0) then return g end
  end
  return nil
end

function Tournament.gradeIndex(id)
  for i, g in ipairs(ns.TournamentGrades) do
    if g.id == id then return i end
  end
  return nil
end

------------------------------------------------------------------------ the profile record

local function fresh(week, keep)
  return { week = week, draw = Tournament.DRAW, claimed = {}, candled = {}, board = {}, wins = 0,
    champion = keep and keep.champion or nil, last = keep and keep.last or nil, hidden = keep and keep.hidden or nil }
end

-- profile.tournament, made for this week when absent.
local function rec(p, week)
  local t = p.tournament
  if type(t) ~= "table" then
    t = fresh(week)
    p.tournament = t
  end
  return t
end

-- The player's place on a board: place, entries (theirs included). nil, count without a score of theirs.
function Tournament.place(board, score)
  local n, above = 0, 0
  for _, e in pairs(type(board) == "table" and board or {}) do
    n = n + 1
    if score and e.score > score then above = above + 1 end
  end
  if not score then return nil, n end
  return above + 1, n + 1
end

-- Closes the saved week when the clock is in a later one, and opens the current one. Returns the events
-- ({ type = "tournamentSettled", week, place, of }) or {}. A clock in an earlier week than the saved one changes nothing
-- (the saved week stays until the clock passes it). The hidden list carries over.
function Tournament.settleTo(p, week)
  local events = {}
  if type(p) ~= "table" or not whole(week) then return events end
  local t = p.tournament
  if type(t) ~= "table" then
    p.tournament = fresh(week)
    return events
  end
  local saved = whole(t.week)
  if saved and saved >= week then return events end
  local last = nil
  if saved and (t.best or next(t.board or {})) then
    local place, of = Tournament.place(t.board, t.best)
    last = { week = saved, score = t.best, grade = t.grade, place = place, of = of }
    events[1] = { type = "tournamentSettled", week = saved, place = place, of = of }
  end
  p.tournament = fresh(week, { champion = t.champion, last = last or t.last, hidden = t.hidden })
  return events
end

-- The same from a clock. Returns events, the current week ({ id, ends, left }) or nil without a clock.
-- A tournament run of the saved week still in progress holds the week open: it scores for that week when it ends, and the
-- next call after it closes the week.
function Tournament.settle(db, clock)
  local w = Tournament.week(db, clock)
  if not w then return {}, nil end
  local run, t = db.run, db.profile and db.profile.tournament
  if type(run) == "table" and type(run.tournament) == "table" and type(t) == "table"
    and whole(run.tournament.week) == whole(t.week) then
    return {}, w
  end
  return Tournament.settleTo(db.profile, w.id), w
end

-- Scores a tournament victory and pays its grade prizes. Called by Game.finishRun inside the claimed guard.
-- stats = { turns, bestCombo, totalDamage, hp, maxHp, continues }. Returns result, currency events:
-- result = { week, score, parts, grade, best (a new best this week), bestScore, bestGrade, prizes = { { grade,
--   commendations, candles } }, commendations, candles, champion (the title won now), continued, late, redrawn }.
function Tournament.record(db, run, stats, clock)
  local p = db.profile
  local week = Tournament.ofRun(run)
  if not week then return nil, {} end
  local events = {}
  local res = { week = week }
  if (tonumber(stats and stats.continues) or 0) > 0 then
    res.continued = true
    return res, events
  end
  if not Tournament.sameDraw(run.tournament, week) then
    res.redrawn = true -- #101: begun before the addon updated, in another dungeon than this build's for its week
    return res, events
  end
  local t = p.tournament
  if type(t) ~= "table" or (whole(t.week) or -math.huge) < week then
    Tournament.settleTo(p, week)
    t = p.tournament
  end
  if whole(t.week) ~= week then
    res.late = true -- the week this run began in is already closed
    return res, events
  end
  local parts, score = ns.Ranked.parts(stats)
  local grade = Tournament.gradeFor(score)
  res.score, res.parts, res.grade = score, parts, grade.id
  t.wins = (whole(t.wins) or 0) + 1
  if t.best == nil or score > t.best then
    t.best, t.parts, t.turns = score, parts, whole(stats.turns)
    res.best = true
  end
  local gi, bi = Tournament.gradeIndex(grade.id), Tournament.gradeIndex(t.grade)
  if not bi or gi < bi then t.grade = grade.id end
  res.bestScore, res.bestGrade = t.best, t.grade
  -- Every grade from the lowest up to this one: its prize, once this week.
  res.prizes, res.commendations, res.candles = {}, 0, 0
  local list = ns.TournamentGrades
  for i = #list, gi, -1 do
    local g = list[i]
    local prize = nil
    if not t.claimed[g.id] then
      t.claimed[g.id] = true
      local c = floor(tonumber(g.commendations) or 0)
      if c > 0 then
        p.commendations = (tonumber(p.commendations) or 0) + c
        res.commendations = res.commendations + c
      end
      prize = { grade = g.id, commendations = c, candles = 0 }
      if g.title and not t.titled then
        t.titled = true
        t.champion = math.min(Tournament.CHAMP_MAX, (whole(t.champion) or 0) + 1)
        res.champion = true
        prize.title = true
      end
    end
    local candles = floor(tonumber(g.candles) or 0)
    if candles > 0 and not t.candled[g.id] and ns.Economy then
      local evs, why = ns.Economy.grant(db, "tournament", string.format("tournament:%s:%s", fmtInt(week), g.id), candles,
        clock, { detail = "tournament:" .. g.id, life = Tournament.CANDLE_LIFE })
      local paid = 0
      for _, ev in ipairs(evs) do
        events[#events + 1] = ev
        if ev.type == "currency" then paid = paid + ev.amount end
      end
      if paid > 0 or why == "duplicate" then t.candled[g.id] = true end
      if paid > 0 then
        prize = prize or { grade = g.id, commendations = 0, candles = 0 }
        prize.candles = paid
        res.candles = res.candles + paid
      end
    end
    if prize then res.prizes[#res.prizes + 1] = prize end
  end
  return res, events
end

------------------------------------------------------------------------ the board

local function cleanName(name)
  if ns.Helpers and ns.Helpers.displayName then return ns.Helpers.displayName(name) end
  return type(name) == "string" and name:sub(1, Tournament.NAME_MAX) or nil
end

local function normName(name)
  if ns.Helpers and ns.Helpers.normName then return ns.Helpers.normName(name) end
  return type(name) == "string" and name:lower() or nil
end

-- Files a heard score on the saved board. norm: the sender's key (Helpers.normName); name: display text; week: the
-- receiver's current week (the caller checked the message's week against it). Returns true, or false and a reason
-- ("badSender", "hidden", "badScore", "notThisWeek", "full", "notBetter").
-- via: "guild" | "friend". champ: the sender's champion weeks (display only, capped).
function Tournament.hear(p, week, norm, name, score, champ, via, now)
  if type(p) ~= "table" then return false, "noProfile" end
  norm = normName(norm)
  if not norm or norm == "" then return false, "badSender" end
  local tp = p.tournament
  if type(tp) == "table" and type(tp.hidden) == "table" and tp.hidden[norm] ~= nil then return false, "hidden" end
  score = whole(score)
  if not score or score < 0 or score > Tournament.MAX_SCORE then return false, "badScore" end
  local t = rec(p, week)
  if whole(t.week) ~= whole(week) then return false, "notThisWeek" end
  local board = t.board
  local entry = board[norm]
  if not entry then
    local n, lowest, lowKey = 0, nil, nil
    for k, e in pairs(board) do
      n = n + 1
      if not lowest or e.score < lowest or (e.score == lowest and k > lowKey) then lowest, lowKey = e.score, k end
    end
    if n >= Tournament.BOARD_MAX then
      if score <= lowest then return false, "full" end
      board[lowKey] = nil
    end
    entry = {}
    board[norm] = entry
  elseif score < entry.score then
    -- A lower score than the one filed is an older message: the best of the week stays.
    entry.at = whole(now) or entry.at
    return false, "notBetter"
  end
  entry.name = cleanName(name) or norm
  entry.score = score
  entry.champ = champ and math.min(Tournament.CHAMP_MAX, math.max(0, whole(champ) or 0)) or nil
  if entry.champ == 0 then entry.champ = nil end
  entry.at = whole(now)
  entry.via = via == "friend" and "friend" or "guild"
  return true
end

-- Hides a player from the board: their entry goes now and their scores are dropped from now on (Tournament.hear).
-- norm: the board's key. Returns true, or false and a reason ("badSender": empty or not a name; "full": HIDDEN_MAX).
-- The player's own row has the key "" and cannot be hidden.
function Tournament.hide(p, norm, name)
  if type(p) ~= "table" or type(p.tournament) ~= "table" then return false, "noProfile" end
  norm = normName(norm)
  if not norm or norm == "" then return false, "badSender" end
  local t = p.tournament
  if type(t.hidden) ~= "table" then t.hidden = {} end
  if t.hidden[norm] == nil then
    local n = 0
    for _ in pairs(t.hidden) do n = n + 1 end
    if n >= Tournament.HIDDEN_MAX then return false, "full" end
    local e = type(t.board) == "table" and t.board[norm] or nil
    t.hidden[norm] = cleanName(name) or (e and e.name) or norm
  end
  if type(t.board) == "table" then t.board[norm] = nil end
  return true
end

-- Shows every hidden player again. Their scores come back the next time they send one. Returns how many were hidden.
function Tournament.unhideAll(p)
  local t = type(p) == "table" and p.tournament or nil
  if type(t) ~= "table" or type(t.hidden) ~= "table" then return 0 end
  local n = 0
  for _ in pairs(t.hidden) do n = n + 1 end
  t.hidden = nil
  return n
end

-- The hidden players' display names, sorted; and the count.
function Tournament.hiddenNames(p)
  local t = type(p) == "table" and p.tournament or nil
  local out = {}
  if type(t) ~= "table" or type(t.hidden) ~= "table" then return out, 0 end
  for norm, name in pairs(t.hidden) do out[#out + 1] = type(name) == "string" and name or norm end
  table.sort(out, function(a, b) return a:lower() < b:lower() end)
  return out, #out
end

-- The board for display, best first: { { norm, name, score, grade, champ, via, me } }, with the player's own row
-- when they have a score this week; and the player's place and the count.
function Tournament.standings(p, meName)
  local t = type(p) == "table" and p.tournament or nil
  local rows = {}
  if type(t) ~= "table" then return rows, nil, 0 end
  for norm, e in pairs(t.board or {}) do
    local g = Tournament.gradeFor(e.score)
    rows[#rows + 1] = { norm = norm, name = e.name, score = e.score, grade = g and g.id, champ = e.champ, via = e.via }
  end
  if t.best then
    rows[#rows + 1] = { norm = "", name = meName or "You", score = t.best, grade = t.grade, champ = t.champion, me = true }
  end
  table.sort(rows, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if (a.me == true) ~= (b.me == true) then return a.me == true end
    return a.norm < b.norm
  end)
  local place
  if t.best then place = Tournament.place(t.board, t.best) end
  return rows, place, #rows
end

------------------------------------------------------------------------ the wire

-- #101: a message's version is its week's draw (Tournament.wireVersion): 1 before DRAW_FROM, 2 from it on. A client
-- without the blocks reads version 1 only, so it drops every message about a week it would build differently, and this
-- build drops a version 1 message about such a week. So a board only ever holds scores from one dungeon.
Tournament.VERSION = 2 -- the highest version this build reads
Tournament.MAX_LEN = 240
Tournament.EXTRA_MAX = 40

function Tournament.wireVersion(week)
  return Tournament.drawOf(week)
end

-- "S:<version>:<week>:<score>:<extra>": a best score. extra: comma-separated parts, "c<n>" = champion weeks (display only),
-- and (#122, when `addon` is given) "v<addon version>", which every build's decoder ignores (Helpers.withTag).
function Tournament.encodeScore(week, score, champ, addon)
  week, score = whole(week), whole(score)
  if not week or not score or score < 0 or score > Tournament.MAX_SCORE then return nil end
  champ = whole(champ)
  local extra = (champ and champ > 0) and string.format("c%d", math.min(Tournament.CHAMP_MAX, champ)) or ""
  if ns.Helpers and ns.Helpers.withTag then extra = ns.Helpers.withTag(extra, addon) end
  return string.format("S:%d:%s:%s:%s", Tournament.wireVersion(week), fmtInt(week), fmtInt(score), extra)
end

-- "Q:<version>:<week>": please send your score for this week. It never carries the version tag (#122): every build's
-- decoder drops a request with anything after its week.
function Tournament.encodeRequest(week)
  week = whole(week)
  if not week then return nil end
  return string.format("Q:%d:%s", Tournament.wireVersion(week), fmtInt(week))
end

-- Reads one message. Returns "score", { week, score, champ }  |  "request", { week }  |  nil, reason.
-- Reasons: notString, tooLong, malformed, version (a version this build does not read, or not its week's), badScore.
function Tournament.decode(text)
  if type(text) ~= "string" then return nil, "notString" end
  if #text > Tournament.MAX_LEN then return nil, "tooLong" end
  local kind, ver, rest = text:match("^([SQ]):(%d%d?%d?):(.*)$")
  if not kind then return nil, "malformed" end
  ver = tonumber(ver)
  if ver < 1 or ver > Tournament.VERSION then return nil, "version" end
  if kind == "Q" then
    local week = rest:match("^(%d%d?%d?%d?%d?%d?)$")
    if not week then return nil, "malformed" end
    if ver ~= Tournament.wireVersion(tonumber(week)) then return nil, "version" end
    return "request", { week = tonumber(week) }
  end
  local week, score, extra = rest:match("^(%d%d?%d?%d?%d?%d?):(%d%d?%d?%d?):?([%w_,%.%-]*)$")
  if not week or #extra > Tournament.EXTRA_MAX then return nil, "malformed" end
  if ver ~= Tournament.wireVersion(tonumber(week)) then return nil, "version" end
  score = tonumber(score)
  if score > Tournament.MAX_SCORE then return nil, "badScore" end
  local champ
  for part in extra:gmatch("[^,]+") do
    local n = part:match("^c(%d%d?%d?)$")
    if n then champ = tonumber(n) end
  end
  return "score", { week = tonumber(week), score = score, champ = champ }
end

-- #122: after Tournament.decode(text): true, and the sender's version tag when it sends one, when the message shows its
-- sender runs a newer build: a wire version past Tournament.VERSION, or a tag past `mine` (nil: tags are not compared).
-- A version drop of a lower wire version (an "S:1" about a week from DRAW_FROM on) is an older build, so it says nothing.
function Tournament.newerSender(text, mine)
  local H = ns.Helpers
  if not (H and H.peerVersion) then return false end
  local wire, tag = H.peerVersion(text)
  if not wire then return false end
  if wire > Tournament.VERSION then return true, tag end
  if tag and mine and H.compareVersions(tag, mine) == 1 then return true, tag end
  return false
end

-- The message this player sends, or nil with no score this week. addon: this build's version (#122), optional.
function Tournament.encodeOwn(p, week, addon)
  local t = type(p) == "table" and p.tournament or nil
  if type(t) ~= "table" or whole(t.week) ~= whole(week) or t.best == nil then return nil end
  if not Tournament.sameDraw(t, week) then return nil end -- #101: repair strips such a score; never send one
  return Tournament.encodeScore(week, t.best, t.champion, addon)
end

------------------------------------------------------------------------ repair

local function cleanGrades(set)
  local out = {}
  for k, v in pairs(type(set) == "table" and set or {}) do
    if type(k) == "string" and v == true then out[k] = true end
  end
  return out
end

-- Cleans profile.tournament: whole numbers in range, grade ids, and a board of valid entries (at most BOARD_MAX, the
-- best kept). nil for anything that is not a table.
-- #101: a record saved by a client without the blocks, for a week from DRAW_FROM on, was scored in another dungeon: its
-- best and its board go (the grades it paid stay paid, so nothing pays twice), and the record is this draw's from now on.
function Tournament.repair(t)
  if type(t) ~= "table" then return nil end
  local week = whole(t.week)
  if not week then return nil end
  local out = fresh(week)
  local same = Tournament.sameDraw(t, week)
  local best = same and whole(t.best) or nil
  if best and best >= 0 and best <= Tournament.MAX_SCORE then
    out.best = best
    local g = Tournament.gradeFor(best)
    out.grade = (type(t.grade) == "string" and Tournament.gradeIndex(t.grade)) and t.grade or (g and g.id)
    if type(t.parts) == "table" then
      local parts = {}
      for _, k in ipairs({ "speed", "combos", "damage", "hp" }) do parts[k] = math.max(0, whole(t.parts[k]) or 0) end
      out.parts = parts
    end
    out.turns = whole(t.turns)
  end
  out.wins = math.max(0, whole(t.wins) or 0)
  out.claimed, out.candled = cleanGrades(t.claimed), cleanGrades(t.candled)
  out.titled = t.titled == true or nil
  local champ = whole(t.champion)
  out.champion = (champ and champ > 0) and math.min(Tournament.CHAMP_MAX, champ) or nil
  if type(t.hidden) == "table" then
    local keys = {}
    for norm in pairs(t.hidden) do
      local key = type(norm) == "string" and normName(norm) or nil
      if key and key ~= "" and key == norm then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for i = 1, math.min(#keys, Tournament.HIDDEN_MAX) do
      local k = keys[i]
      out.hidden = out.hidden or {}
      out.hidden[k] = cleanName(t.hidden[k]) or k
    end
  end
  local entries = {}
  for norm, e in pairs((same and type(t.board) == "table") and t.board or {}) do
    local key = type(norm) == "string" and normName(norm) or nil
    local score = type(e) == "table" and whole(e.score) or nil
    if key and key == norm and score and score >= 0 and score <= Tournament.MAX_SCORE
      and not (out.hidden and out.hidden[key]) then
      local c = whole(e.champ)
      entries[#entries + 1] = { norm = key, name = cleanName(e.name) or key, score = score,
        champ = (c and c > 0) and math.min(Tournament.CHAMP_MAX, c) or nil, at = whole(e.at),
        via = e.via == "friend" and "friend" or "guild" }
    end
  end
  table.sort(entries, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.norm < b.norm
  end)
  for i = 1, math.min(#entries, Tournament.BOARD_MAX) do
    local e = entries[i]
    out.board[e.norm] = { name = e.name, score = e.score, champ = e.champ, at = e.at, via = e.via }
  end
  if type(t.last) == "table" and whole(t.last.week) then
    local l = t.last
    local score = whole(l.score)
    out.last = { week = whole(l.week), score = (score and score >= 0 and score <= Tournament.MAX_SCORE) and score or nil,
      grade = (type(l.grade) == "string" and Tournament.gradeIndex(l.grade)) and l.grade or nil,
      place = whole(l.place), of = whole(l.of), bonus = l.bonus == true or nil,
      gold = whole(l.gold), commendations = whole(l.commendations) }
  end
  return out
end

------------------------------------------------------------------------ the Game entry point

-- Closes a finished week and opens the current one (Tournament.settle). Returns the current week ({ id, ends, left })
-- or nil without a clock; the events are not presented (the Home card reads profile.tournament.last).
function ns.Game.settleTournament(db, clock)
  local _, w = Tournament.settle(db, clock)
  return w
end

-- Hides a player from the board (Tournament.hide). Returns true, or false and a reason.
function ns.Game.hideTournamentPlayer(db, norm, name)
  return Tournament.hide(type(db) == "table" and db.profile or nil, norm, name)
end

-- Shows every hidden player again (Tournament.unhideAll). Returns how many were hidden.
function ns.Game.showTournamentPlayers(db)
  return Tournament.unhideAll(type(db) == "table" and db.profile or nil)
end
