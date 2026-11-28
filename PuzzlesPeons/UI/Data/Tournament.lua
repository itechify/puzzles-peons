local ADDON, ns = ...
-- UI data for the Ranking Tournament (#93): the Home card and its panel (UI/Screens/Home/Tournament.lua), the board, the
-- Results lines and the start. Reads Core/Tournament and the saved profile.tournament; the only writes are the core's
-- (Game.settleTournament closes a finished week, Game.startRun starts a run).
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt
local fmtK = ns.Util.fmtThousands
local floor = math.floor

-- The tournament borrows the Proving Grounds' painted yard (Content/StageArt.lua) for every week.
if ns.StageArt and not ns.StageArt.tournament then ns.StageArt.tournament = ns.StageArt.proving_grounds end

local REASONS = {
  noClock = "The game clock is not ready yet. Try again in a moment.",
  tournamentLocked = "Clear Shadowfang Keep to enter the tournament.",
  tournamentRule = "Your team breaks this week's rule.",
}

function D.tournamentReason(code)
  return REASONS[code] or D.reason(code)
end

function D.isTournament(key)
  return ns.Tournament ~= nil and ns.Tournament.isTournament(key)
end

-- "1st", "2nd", "3rd", "4th", "11th", "22nd".
function D.ordinal(n)
  n = floor(tonumber(n) or 0)
  local tens, ones = n % 100, n % 10
  local suffix = "th"
  if tens < 11 or tens > 13 then
    if ones == 1 then suffix = "st" elseif ones == 2 then suffix = "nd" elseif ones == 3 then suffix = "rd" end
  end
  return fmtInt(n) .. suffix
end

-- "4d 3h", or the daily countdown's "7h 12m" under a day.
function D.tournamentLeft(seconds)
  local s = floor(tonumber(seconds) or 0)
  if s >= 86400 then return fmtInt(floor(s / 86400)) .. "d " .. fmtInt(floor((s % 86400) / 3600)) .. "h" end
  return D.dailyLeft and D.dailyLeft(s) or (fmtInt(floor(s / 60)) .. "m")
end

-- "S at 2,015 points, A at 1,820, B at 1,650, C for any other win".
function D.tournamentThresholds()
  local parts = {}
  local list = ns.TournamentGrades or {}
  for i, g in ipairs(list) do
    if i == 1 then parts[#parts + 1] = g.id .. " at " .. fmtK(g.min) .. " points"
    elseif i < #list then parts[#parts + 1] = g.id .. " at " .. fmtK(g.min)
    else parts[#parts + 1] = g.id .. " for any other win" end
  end
  return table.concat(parts, ", ")
end

-- One grade's prize in words: "4 Commendations", "12 Commendations and 1 Candle", "16 Commendations, 1 Candle and the
-- Champion title".
function D.tournamentPrize(g)
  local parts = {}
  if (g.commendations or 0) > 0 then parts[#parts + 1] = fmtInt(g.commendations) .. " Commendations" end
  if (g.candles or 0) > 0 then parts[#parts + 1] = ns.Describe.candles(g.candles) end
  if g.title then parts[#parts + 1] = "the Champion title" end
  if #parts <= 2 then return table.concat(parts, " and ") end
  return table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts]
end

local function cleared(p, key)
  local prog = p and type(p.dungeons) == "table" and p.dungeons[key] or nil
  return type(prog) == "table" and (tonumber(prog.clears) or 0) >= 1
end

-- The player's name on their own board row.
local function meName()
  local net = ns.HelperNet
  local name = net and net.Me and net.Me() or nil
  return name or "You"
end

-- The card and the panel: nil without a clock or a starter, or before the tournament opens.
-- { week, left, leftText, title, themes = { names }, boss, elite, rule = { id, name, text }, allowed, offenders (names), fix,
--   best, grade, parts, wins, place, of, rows (the board, best first), champion, titled, last, grades = { { id, min,
--   prize, paid } }, open, shown }
function D.tournamentInfo(clock)
  local Tour, p = ns.Tournament, D.profile()
  if not (Tour and p and p.starter) then return nil end
  clock = clock or D.clock()
  if not clock then return nil end
  if not Tour.isOpen(p) then return nil end
  local w = D.game("settleTournament", clock)
  if not w then return nil end
  if ns.TournamentNet and ns.TournamentNet.Sync then pcall(ns.TournamentNet.Sync) end
  local built = Tour.build(w.id)
  Tour.install(w.id)
  local t = type(p.tournament) == "table" and p.tournament or {}
  local out = {
    week = w.id, left = w.left, leftText = D.tournamentLeft(w.left), title = "Ranking Tournament",
    themes = { built.themes[1].name, built.themes[2].name }, boss = D.enemyName and D.enemyName(built.boss)
      or (ns.Enemies[built.boss] and ns.Enemies[built.boss].name) or built.boss,
    elite = ns.Enemies[built.elite] and ns.Enemies[built.elite].name or built.elite,
    rule = { id = built.rule.id, name = built.rule.name, text = built.rule.text },
    best = t.best, grade = t.grade, parts = t.parts, wins = t.wins or 0, champion = t.champion, titled = t.titled,
    last = t.last, open = true, shown = true, icon = ns.Dungeons.tournament.art.icon,
  }
  local helper = D.pickedHelperRecord and D.pickedHelperRecord() or nil
  local members = ns.Run.teamMembers(p, nil, helper)
  local ok, offenders = Tour.teamAllowed(built.rule.id, members)
  out.allowed = ok and true or false
  out.offenders = {}
  for _, m in ipairs(offenders or {}) do out.offenders[#out.offenders + 1] = D.name and D.name(m.key) or m.key end
  if not ok then out.fix = D.tournamentFix(p, built.rule, offenders, helper) end -- #101
  out.rows, out.place, out.of = Tour.standings(p, meName())
  if Tour.hiddenNames then out.hidden, out.hiddenCount = Tour.hiddenNames(p) end
  out.grades = {}
  for _, g in ipairs(ns.TournamentGrades) do
    out.grades[#out.grades + 1] = { id = g.id, min = g.min, prize = D.tournamentPrize(g),
      paid = type(t.claimed) == "table" and t.claimed[g.id] == true or false }
  end
  return out
end

-- #101: the way forward when the active team breaks the week's rule: { need (the rule in one line), action, team, name }.
-- action: "team" (a saved team meets the rule with the same helper: use it), "helper" (only the borrowed helper breaks
-- it: pick another), "build" (no saved team meets it: open Team). nil during a run, when no team can change.
function D.tournamentFix(p, rule, offenders, helper)
  if D.run() then return nil end
  local fix = { need = rule.need or rule.text }
  local own = 0
  for _, m in ipairs(offenders or {}) do
    if not m.helper then own = own + 1 end
  end
  if own == 0 and #(offenders or {}) > 0 then
    fix.action = "helper"
    return fix
  end
  for _, t in ipairs(D.teams and D.teams() or {}) do
    if not t.empty and not t.active and ns.Tournament.teamAllowed(rule.id, ns.Run.teamMembers(p, t.index, helper)) then
      fix.action, fix.team, fix.name = "team", t.index, t.name
      return fix
    end
  end
  fix.action = "build"
  return fix
end

-- The card's second line: "Best A 1,888, 2nd of 6" | "No score yet" and the rule.
function D.tournamentStanding(info)
  if not info then return "" end
  if not info.best then return "No score yet" end
  local line = "Best " .. (info.grade or "") .. " " .. fmtK(info.best)
  if info.place and (info.of or 0) > 1 then line = line .. ", " .. D.ordinal(info.place) .. " of " .. fmtInt(info.of) end
  return line
end

-- What last week ended with, or nil: "Last week: 1st of 6." A week paid before 1.0 adds its first-place line.
function D.tournamentLastLine(info)
  local l = info and info.last
  if type(l) ~= "table" or not l.place then return nil end
  local text = "Last week: " .. D.ordinal(l.place) .. " of " .. fmtInt(l.of or 1)
  if l.bonus then
    text = text .. ". First place paid " .. fmtInt(l.gold or 0) .. " gold and " .. fmtInt(l.commendations or 0) .. " Commendations."
  else
    text = text .. "."
  end
  return text
end

-- Hide a player from the board, or show every hidden one again (1.0).
function D.tournamentHide(norm, name)
  return D.game("hideTournamentPlayer", norm, name)
end

function D.tournamentShowHidden()
  return D.game("showTournamentPlayers")
end

function D.startTournament()
  local seed = time and time() or nil
  local opts = { now = D.clock() }
  local run, events = D.withRunHelper(function(helper)
    opts.helper = helper
    return D.game("startRun", "tournament", seed, opts)
  end)
  if not run then return nil, D.tournamentReason(events) end
  return run, events
end

------------------------------------------------------------------------ Results

-- The Results score box for a tournament win: the ranked box's shape (UI/Data/Results.lua), with `tournament` set.
function D.tournamentResult(r)
  local tr = type(r) == "table" and type(r.tournament) == "table" and r.tournament or nil
  if not tr or not tr.score then return nil end
  local parts = type(tr.parts) == "table" and tr.parts or {}
  local p = D.profile()
  local _, place, of = nil, nil, 0
  if p and ns.Tournament then _, place, of = ns.Tournament.standings(p, meName()) end
  local prizes = {}
  for _, pr in ipairs(type(tr.prizes) == "table" and tr.prizes or {}) do prizes[#prizes + 1] = pr end
  return {
    rank = tr.grade or "C", score = tonumber(tr.score) or 0,
    parts = { speed = tonumber(parts.speed) or 0, combos = tonumber(parts.combos) or 0,
      damage = tonumber(parts.damage) or 0, hp = tonumber(parts.hp) or 0 },
    best = tr.best == true, bestScore = tonumber(tr.bestScore) or 0, gold = 0, firstRank = true,
    tournament = { place = place, of = of, prizes = prizes, commendations = tonumber(tr.commendations) or 0,
      candles = tonumber(tr.candles) or 0, champion = tr.champion == true, bestGrade = tr.bestGrade },
  }
end

-- A tournament run that was not scored: the line that says why, or nil.
function D.tournamentUnscored(r)
  local tr = type(r) == "table" and type(r.tournament) == "table" and r.tournament or nil
  if not tr or tr.score then return nil end
  if tr.continued then return "Tournament: a run that used a continue is not scored." end
  if tr.late then return "Tournament: that week ended before this run did, so it is not scored." end
  if tr.redrawn then return "Tournament: not scored. The addon updated during this run." end -- #101
  return nil
end

-- The score box's title: "Grade A, 1,888 points  New best".
function D.tournamentResultTitle(rk, paint)
  local text = "Grade " .. rk.rank .. ", " .. fmtK(rk.score) .. " points"
  if rk.best then text = text .. paint("good", "  New best") end
  return text
end

-- The news lines under the box: the board place, the prizes this win paid (one line), and the Champion title when won.
function D.tournamentNews(rk)
  local out = {}
  local t = rk and rk.tournament
  if not t then return out end
  if t.place and (t.of or 0) > 1 then
    out[#out + 1] = { text = "Your board: " .. D.ordinal(t.place) .. " of " .. fmtInt(t.of) .. " this week", color = "goldBright" }
  elseif (t.of or 0) <= 1 then
    out[#out + 1] = { text = "Your board: no other scores heard this week yet", color = "dim" }
  end
  -- Every prize this win paid, on one line: "Grade B prize: 8 Commendations" or "Grades C to S: 40 Commendations, ...".
  local sum = { commendations = 0, candles = 0 }
  for _, pr in ipairs(t.prizes) do
    sum.commendations = sum.commendations + (pr.commendations or 0)
    sum.candles = sum.candles + (pr.candles or 0)
  end
  local what = D.tournamentPrize(sum)
  if #t.prizes == 1 and what ~= "" then
    out[#out + 1] = { text = "Grade " .. t.prizes[1].grade .. " prize: " .. what, color = "gold" }
  elseif #t.prizes > 1 and what ~= "" then
    out[#out + 1] = { text = "Grades " .. t.prizes[1].grade .. " to " .. t.prizes[#t.prizes].grade .. ": " .. what, color = "gold" }
  end
  if #t.prizes == 0 then out[#out + 1] = { text = "Grade " .. rk.rank .. " prize: already won this week", color = "dim" } end
  if t.champion then out[#out + 1] = { text = "Tournament Champion this week!", color = "goldBright" } end
  return out
end

-- The tournament's icon (its dungeon entry's).
function D.tournamentIcon()
  local d = ns.Dungeons and ns.Dungeons.tournament
  return d and d.art and d.art.icon or nil
end
