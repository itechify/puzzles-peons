-- Whole-game review (#78): what one profile earns and spends over its first 10 hours of play, through the real
-- Game.* commits (the pure core, tests/loader.lua) with the balance sim's bot (tools/sim/sim.lua's path search and
-- active-skill rules, copied here so the sim stays untouched).
-- Usage: bash scripts/lua.sh tools/qa/review78_economy.lua [starter=kobold] [plan=10x1] [seed=1] [wowCandlesPerDay=0]
--   plan  "<days>x<hours>": "10x1" ten daily sessions of 1 hour, "5x2" five of 2 hours, "2x5" a weekend of two 5-hour
--         sessions (it starts on a Saturday), "20x1" twenty daily sessions of 1 hour (#83's long game).
-- Env: TURN_S (seconds a turn takes a person, default 13: about 8 s to think and drag plus the 5 s the emulator
--   walkthrough measured for the presentation), RUN_S (seconds between runs: Results and Home, default 30),
--   HOURS (default: the plan's days x hours), SAMPLES (paths the bot tries per move, default 160).
-- #83: the report ends with the hour table, each chain dungeon's first clear against the long game's targets
-- (DESIGN.md "Pacing targets"). Every run line carries the run's creature XP.
-- The player's rules (one fixed, stated policy; no continues, no supplies):
--   - every session: the Innkeeper's Ledger stamps, the Bounty Board is looked at;
--   - a new creature fills an empty team slot (a 3-star takes slot 5 from a lower rarity);
--   - the first contract offered for a creature not owned, cheapest first;
--   - a draw whenever 5 Candles are held; Idols go to team members at once;
--   - gold: evolve when ready, then train the lowest team member up to the next stage's recommended level;
--     above 1,500 gold with a material in hand, a plus point on the leader;
--   - what to play: today's daily once (when its tier is open), else the chain's next stage when the team is within one
--     level of it and has not just lost there, else an open zone stage at or under the team's level, else a dungeon's
--     Heroic at its level (once a week each), else the best cleared stage for XP;
--   - the Proving Grounds once it opens, until it is cleared;
--   - at the end of a session: spare copies are released, and Commendations buy the two stock recruits not owned.
--   SINKS=1 adds limit breaks, training past the cap, Quartermaster materials and plus points everywhere (see below).
--   Wave 8: Training comes first (up to the frontier dungeon's recommended level), then the choice; the chain is left for
--   XP by the Next line's own rule (Goals.farBehind: more than a level under the frontier stage) and the stage farmed is
--   the one its replay goal names (Goals.replayStage). GUIDED=1 plays only what the Next line says (no dailies, zones,
--   Heroics or farming of its own). PROG="NAME=value;..." tries Progression numbers for this process only.
local root = (arg and arg[0] or ""):gsub("[/\\]?tools[/\\]qa[/\\]review78_economy%.lua$", "")
if root == "" then root = "." end
local ns = assert(loadfile(root .. "/tests/loader.lua"))(root)()
local Board, RNG, Combat, Game = ns.Board, ns.RNG, ns.Combat, ns.Game
-- Tuning knob (#83): REC="stockade=25,gnomeregan=30" moves those dungeons' recommended levels (the main stage's and, by the
-- same amount, its lead-up stages' and its Heroic's) for this process only, to try a level plan before content has it.
for key, level in (os.getenv("REC") or ""):gmatch("([%a_]+)=(%d+)") do
  local d = ns.Dungeons[key]
  if d then
    local shift = tonumber(level) - (d.recommended or 1)
    d.recommended = tonumber(level)
    for _, s in ipairs(d.stages or {}) do if s.recommended then s.recommended = s.recommended + shift end end
    if d.heroic and d.heroic.recommended then d.heroic.recommended = d.heroic.recommended + shift end
  end
end

-- Tuning knob (#95): REPLAY_XP="zul_farrak=1.25,maraudon=1.25" multiplies those dungeons' floor and boss XP (main stage and
-- lead-up stages; first-clear XP is left alone) for this process only, to try an endgame XP tune.
for key, mult in (os.getenv("REPLAY_XP") or ""):gmatch("([%a_]+)=([%d%.]+)") do
  local d = ns.Dungeons[key]
  local function scale(r)
    if r then r.floorXp, r.bossXp = math.floor(r.floorXp * tonumber(mult) + 0.5), math.floor(r.bossXp * tonumber(mult) + 0.5) end
  end
  if d then
    scale(d.rewards)
    for _, st in ipairs(d.stages or {}) do scale(st.rewards) end
  end
end

-- Tuning knob (#107): RESHUFFLE="zul_farrak=625,maraudon=325" adds that much replay XP (bossXp) to each of those dungeons'
-- lead-up stages and takes the sum off the main stage's replay XP (its floorXp scaled, the rest from bossXp; first-clear XP
-- is left alone), for this process only.
for key, delta in (os.getenv("RESHUFFLE") or ""):gmatch("([%a_]+)=(%d+)") do
  local d = ns.Dungeons[key]
  if d then
    local n = 0
    for _, st in ipairs(d.stages or {}) do
      if not st.main then st.rewards.bossXp = st.rewards.bossXp + tonumber(delta); n = n + 1 end
    end
    local r, floors = d.rewards, #d.floors
    local total = floors * r.floorXp + r.bossXp
    local want = total - n * tonumber(delta)
    r.floorXp = math.floor(r.floorXp * want / total + 0.5)
    r.bossXp = want - floors * r.floorXp
  end
end

-- Tuning knob (wave 8): PROG="XP_FLAT_TO=18;XP_EARLY=30,60,100;TRAIN_GOLD_EARLY=0.5" sets those ns.Progression fields
-- (a list of numbers or one number) for this process only, to try a curve before Progression.lua has it.
for name, value in (os.getenv("PROG") or ""):gmatch("([%a_]+)=([^;]+)") do
  if value:find(",") then
    local list = {}
    for n in value:gmatch("[^,]+") do list[#list + 1] = tonumber(n) end
    ns.Progression[name] = list
  else
    ns.Progression[name] = tonumber(value)
  end
end

-- Tuning knobs (#107), for this process only: FIRST_WIN=<share> the first-win-of-the-day bonus (Goals.FIRST_WIN_SHARE),
-- BAND=<x> the rotation's band (Goals.ROTATION_BAND), EXTRAS=0 no Heroic or daily in it (Goals.ROTATION_EXTRAS),
-- ROTATION_AFTER=<dungeon> the main stage whose clear opens it (Goals.ROTATION_AFTER; "never" keeps it shut: the old line).
if os.getenv("FIRST_WIN") then ns.Goals.FIRST_WIN_SHARE = tonumber(os.getenv("FIRST_WIN")) end
if os.getenv("BAND") then ns.Goals.ROTATION_BAND = tonumber(os.getenv("BAND")) end
if os.getenv("EXTRAS") == "0" then ns.Goals.ROTATION_EXTRAS = false end
if os.getenv("ROTATION_AFTER") then ns.Goals.ROTATION_AFTER = os.getenv("ROTATION_AFTER") end

local STARTER = arg and arg[1] or "kobold"
local PLAN = arg and arg[2] or "10x1"
local SEED = tonumber(arg and arg[3]) or 1
local WOW = tonumber(arg and arg[4]) or 0
local TURN_S = tonumber(os.getenv("TURN_S")) or 13
local RUN_S = tonumber(os.getenv("RUN_S")) or 30
local SAMPLES = tonumber(os.getenv("SAMPLES")) or 160
local QUIET = os.getenv("QUIET") == "1"
-- SINKS=1: the player who spends on everything the game sells. Limit breaks as soon as a team member is at its cap,
-- training past the cap, Commendations turned into materials at the Quartermaster (one a purchase), and plus points
-- on every stat of every team member while more than 1,500 gold is held.
local SINKS = os.getenv("SINKS") == "1"
-- GUIDED=1 (wave 8): the player who only follows the Next line (chooseGuided below).
local GUIDED = os.getenv("GUIDED") == "1"
-- TOMES (wave 9, #87): 1 (the default) is the player who feeds every Tome of Knowledge they hold to the team member furthest
-- behind (the most the tomes can shorten the chain: they never go to the bench), spends Commendations on the Quartermaster's
-- tome stock each session after the two stock recruits, and has the Scribe make what the week allows. TOMES=0 plays the player
-- of wave 8, who ignores them (the tables of before #87 are reproduced byte for byte). TOMES=bench feeds the bench instead:
-- the most-behind creature outside the team, to see what the tomes buy a new recruit.
local TOMES_MODE = os.getenv("TOMES") or "1"
local TOMES = TOMES_MODE ~= "0"
-- ONLY="faire,bounty" keeps just those tome sources on (faire, bounty, qm, scribe, drop; "all" is the default), to see which one
-- moves a row of the hour table.
local ONLY = os.getenv("ONLY")
-- Review 2: TRACE=1 adds a line at each hour mark with every team member's key, level and cap, and the gold held.
local TRACE = os.getenv("TRACE") == "1"
-- Review 2: DRAW_SEED=<n> gives the Candle draws another seed's dice (default: the run's own seed), so a run's draws and its
-- boards can be told apart.
local DRAW_SEED = tonumber(os.getenv("DRAW_SEED"))
-- Review 2, the player's policy:
--   SKILL_GATE      #105: on by default. A skill's heal and cleanse effects each give a reason to press it, so a
--                   cleanse-and-heal skill (Celebras's Cleansing Waters) is pressed when the team is low, not only when it
--                   is low and poisoned (the sim bot has the same rule). SKILL_GATE=all is the old rule.
--   (the rest are off unless set)
--   LB_ORDER=lowest the limit breaks go to the lowest capped team member first (the Next line's order), not slot order.
--   RETRY_RUNS=n    after a loss at the chain's next stage, try it again after n other runs even when the team has not
--                   gained the half level the model waits for (at level 38 half a level is about an hour of farming).
local SKILL_GATE_ANY = os.getenv("SKILL_GATE") ~= "all" -- #105: the default
local LB_LOWEST = os.getenv("LB_ORDER") == "lowest"
local RETRY_RUNS = tonumber(os.getenv("RETRY_RUNS"))
-- Review 2, content trials for this process only (the sim's knobs of the same names, tools/sim/sim.lua):
--   CREATURE="celebras.atk=1.2"     multiplies both ends of a creature's stat range.
--   ACTIVE_FX="cleansing_waters:healPct pct=0.25;cd=5" replaces an active's effects (entries separated by "|").
--   AWAKEN="celebras=enhanced_nature,skill_boost,enhanced_heal" replaces a creature's awakening list.
--   FORM="celebras" gives a creature with no evolution a 4-star form the way Content/Evolutions.lua makes one (stats x1.6,
--     its own orb's awakening added, the active a turn faster, evolved with its colour's essence at the usual level);
--     FORM="celebras@45:gemshard_heart" evolves at level 45 with that item instead.
for k, stat, v in (os.getenv("CREATURE") or ""):gmatch("([%w_]+)%.(%a+)=([%d%.]+)") do
  local c = ns.Creatures[k]
  if c and type(c[stat]) == "table" then
    c[stat] = { math.floor(c[stat][1] * tonumber(v) + 0.5), math.floor(c[stat][2] * tonumber(v) + 0.5) }
  end
end
for entry in (os.getenv("ACTIVE_FX") or ""):gmatch("[^|]+") do
  local key, rest = entry:match("^([%w_]+):(.*)$")
  local a = key and ns.Actives[key]
  if a then
    local effects = {}
    for item in rest:gmatch("[^;]+") do
      local cd = item:match("^%s*cd=(%d+)%s*$")
      if cd then a.cd = tonumber(cd)
      else
        local e = { kind = item:match("^%s*([%a]+)") }
        for f, v in item:gmatch("([%a]+)=([%w%.]+)") do e[f] = tonumber(v) or v end
        effects[#effects + 1] = e
      end
    end
    a.effects = effects
  end
end
for k, list in (os.getenv("AWAKEN") or ""):gmatch("([%w_]+)=([%w_,]+)") do
  local c = ns.Creatures[k]
  if c then
    c.awakenings = {}
    for a in list:gmatch("[%w_]+") do c.awakenings[#c.awakenings + 1] = a end
  end
end
for base, at, item in (os.getenv("FORM") or ""):gmatch("([%a_]+)@?(%d*):?([%a_]*)") do
  local c = ns.Creatures[base]
  if c and not c.evolvesTo and not c.evolutionChoices then
    local key = base .. "_review2"
    local form = ns.Util.deepCopy(c)
    form.key, form.name, form.short = key, c.name .. " (form)", c.short
    form.rarity = math.min(4, c.rarity + 1)
    form.maxLevel = ns.RarityCap[form.rarity]
    form.evolvedFrom = base
    form.awakenings = ns.Util.copy(c.awakenings or {})
    if #form.awakenings < 5 then form.awakenings[#form.awakenings + 1] = "enhanced_" .. c.attr end
    for _, stat in ipairs({ "hp", "atk", "rcv" }) do form[stat] = { math.floor(c[stat][1] * 1.6), math.floor(c[stat][2] * 1.6) } end
    local active = ns.Util.deepCopy(ns.Actives[c.active])
    active.key = key .. "_call"
    active.cd = math.max(2, active.cd - 1)
    ns.Actives[active.key] = active
    form.active = active.key
    ns.Creatures[key] = form
    c.evolvesTo = key
    c.evolveItem = item ~= "" and item or (c.attr .. "_essence")
    c.evolveGold = 400 + c.rarity * 200
    if at ~= "" then c.evolveLevel = tonumber(at) end
  end
end
if ONLY and ONLY ~= "all" and ns.Tomes then
  local on = {}
  for k in ONLY:gmatch("[%a]+") do on[k] = true end
  if not on.faire then ns.Tomes.FAIRE_PRIZE, ns.Tomes.FAIRE_WEEK_PRIZE = {}, {} end
  if not on.drop then ns.Tomes.DROP_CHANCE = 0 end
  if not on.scribe then ns.Tomes.SCRIBE_WEEKLY = 0 end
  if not on.bounty then ns.Tomes.bountyPrizes = function() return {} end end
  if not on.qm then
    local keep = {}
    for _, r in ipairs(ns.Quartermaster.permanent) do if r.kind ~= "tome" then keep[#keep + 1] = r end end
    ns.Quartermaster.permanent = keep
  end
end

------------------------------------------------------------------------ the sim's bot (tools/sim/sim.lua)
local DIRS = { { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 } }
local function randomPath(b, rng, maxLen, forced)
  local n = Board.size(b)
  local start = forced or rng:int(1, n)
  while Board.isWall(b, start) do start = rng:int(1, n) end
  local len = rng:int(4, maxLen or 14)
  local path, prev, cur = { start }, nil, start
  for _ = 1, len do
    local c, r = Board.cr(b, cur)
    local opts = {}
    for _, d in ipairs(DIRS) do
      local nc, nr = c + d[1], r + d[2]
      if Board.inBounds(b, nc, nr) then
        local j = Board.idx(b, nc, nr)
        if j ~= prev and not Board.isWall(b, j) then opts[#opts + 1] = j end
      end
    end
    if #opts == 0 then break end
    local nxt = opts[rng:int(1, #opts)]
    path[#path + 1] = nxt
    prev, cur = cur, nxt
  end
  return path
end
local function scoreCombos(run, combos, goal)
  local summary = Combat.summarize(combos)
  local plan = Combat.planAttacks(run, summary)
  local remaining, totalHp = {}, 0
  for i, e in ipairs(run.enemies) do
    remaining[i] = Combat.targetable(e) and e.hp or 0
    totalHp = totalHp + remaining[i]
  end
  local target = Combat.currentTarget(run)
  local dealt, kills = 0, 0
  local function hit(i, a)
    local e = run.enemies[i]
    if remaining[i] <= 0 then return end
    local st = e.status or {}
    if not a.followUp and st.comboShield and summary.total < st.comboShield.combos then return end
    local am = ns.Orbs.mult(a.attr, e.attr)
    if st.absorb and st.absorb.attr == a.attr then dealt = dealt - a.raw * am; return end
    local d = a.raw * (a.followUp and 1 or am)
    if not a.followUp and st.shield then d = d * (1 - st.shield.reduce) end
    d = math.max(1, d - (a.followUp and 0 or (e.def or 0)))
    if st.damageVoid or st.damageAbsorb or st.resolve then
      local proxy = { hp = remaining[i], maxHp = e.maxHp, status = st }
      local t = Combat.finishHit({ enemies = { proxy }, turn = run.turn }, 1, math.floor(d), nil, a)
      if t.absorbed then dealt = dealt - t.amount else dealt = dealt + t.amount end
      remaining[i] = proxy.hp
      if t.killed then kills = kills + 1 end
      return
    end
    if d >= remaining[i] then dealt = dealt + remaining[i]; remaining[i] = 0; kills = kills + 1
    else dealt = dealt + d; remaining[i] = remaining[i] - d end
  end
  for _, a in ipairs(plan) do
    if a.mass then
      for i = 1, #run.enemies do hit(i, a) end
    else
      if not target or remaining[target] <= 0 then
        target = nil
        for i = 1, #run.enemies do if remaining[i] > 0 then target = i break end end
      end
      if target then hit(target, a) end
    end
  end
  local heal = Combat.planHeal(run, summary)
  local used = math.min(heal, run.maxHp - run.hp)
  local frac = run.hp / run.maxHp
  local w = frac < 0.4 and 2.5 or (frac < 0.7 and 1 or 0.15)
  local poisoned = 0
  if summary.orbs.poison then
    poisoned = summary.orbs.poison * math.max(1, math.floor(run.maxHp * Combat.POISON_ORB_PCT)) / run.maxHp * 100 * 1.5
  end
  local mechanic = goal and summary.byType[goal] and (goal == "heal" and 40 or 130) or 0
  return (dealt / math.max(1, totalHp)) * 100 + kills * 15 + (used / run.maxHp) * 100 * w + summary.total * 1.5 - poisoned + mechanic
end
local function choosePath(db, rng)
  local run = db.run
  local goal = run.endgame and ns.TempleDepths.priorityMatch(run) -- #92
  local maxLen = math.floor(14 * Game.moveTime(db) / 5 + 0.5)
  local best, bestScore
  for _ = 1, SAMPLES do
    local path = randomPath(run.board, rng, maxLen, run.startCell)
    local b = Board.copy(run.board)
    Board.applyPath(b, path)
    local res = Board.resolve(b, rng, { noSkyfall = true })
    local s = scoreCombos(run, res.combos, goal)
    if not bestScore or s > bestScore then best, bestScore = path, s end
  end
  return best
end
local function incomingThisTurn(run)
  local dmg = 0
  for _, e in ipairs(run.enemies) do
    if not e.dead and e.cd <= 1 and e.intent and e.intent.action == "attack" then dmg = dmg + e.intent.amount * (e.intent.hits or 1) end
  end
  return dmg
end
local function useActives(db, clock)
  local run = db.run
  for slot = 1, #run.team do
    run = db.run
    if not run then return end
    local m = run.team[slot]
    if ns.Skills.canUse(run, slot) then
      local def = ns.Actives[m.active]
      local frac = run.hp / run.maxHp
      local incoming = incomingThisTurn(run)
      local use = true
      -- SKILL_GATE=any: a skill's heal and cleanse effects each give a reason to press it (either is enough). Only a
      -- cleanse-and-heal skill reads differently (Celebras's Cleansing Waters, the Scarlet Adept's Flash Heal).
      local rescue
      local function gate(ok)
        if SKILL_GATE_ANY then rescue = rescue or ok else use = use and ok end
      end
      for _, e in ipairs(def.effects) do
        if e.kind == "heal" or e.kind == "healPct" then gate(frac < 0.55)
        elseif e.kind == "shield" then use = use and incoming >= run.hp * 0.3
        elseif e.kind == "delay" then use = use and incoming > 0
        elseif e.kind == "cure" then use = use and (run.status.poison ~= nil or frac < 0.55)
        elseif e.kind == "cleanse" then gate((Board.counts(run.board).blight or 0) >= 3 or run.status.poison ~= nil)
        elseif e.kind == "convert" and e.from == "poison" then -- #95: rides along with the skill's other effects, no gate
        elseif e.kind == "convert" then
          local counts = Board.counts(run.board)
          local from = type(e.from) == "table" and e.from or { e.from }
          local n = 0
          for _, t in ipairs(from) do n = n + (counts[t] or 0) end
          if e.from == "heal" or e.to ~= "heal" then use = use and n >= 3 end
          if e.from == "heal" then use = use and frac > 0.6 end
          if e.to == "heal" and e.from ~= "blight" then use = use and n >= 4 and frac < 0.6 end
        end
      end
      if rescue == false then use = false end
      if use then Game.useActive(db, slot, clock) end
    end
  end
end

------------------------------------------------------------------------ the wallet and its flows
local ESS = { "fire_essence", "frost_essence", "nature_essence", "holy_essence", "shadow_essence" }
local CUR = { "gold", "candles", "comm", "idols", "essences" }
local function wallet(db)
  local p = db.profile
  local ess = 0
  for _, k in ipairs(ESS) do ess = ess + (p.items[k] or 0) end
  return { gold = p.gold or 0, candles = ns.Economy.balance(db), comm = p.commendations or 0,
    idols = p.items.idol_of_awakening or 0, essences = ess }
end
local flows = {}   -- [currency][category] = { inn, out }
for _, c in ipairs(CUR) do flows[c] = {} end
local hourly = {}  -- [hour][currency] = { inn, out }
local playS = 0
local function track(db, category, fn)
  local a = wallet(db)
  local r1, r2 = fn()
  local b = wallet(db)
  local hour = math.floor(playS / 3600) + 1
  hourly[hour] = hourly[hour] or {}
  for _, c in ipairs(CUR) do
    local d = b[c] - a[c]
    if d ~= 0 then
      local f = flows[c][category] or { inn = 0, out = 0 }
      flows[c][category] = f
      local hc = hourly[hour][c] or { inn = 0, out = 0 }
      hourly[hour][c] = hc
      if d > 0 then f.inn = f.inn + d; hc.inn = hc.inn + d else f.out = f.out - d; hc.out = hc.out - d end
    end
  end
  return r1, r2
end

------------------------------------------------------------------------ the player
local db = Game.init(nil)
Game.chooseStarter(db, STARTER)
db.profile.tutorial.drag = true   -- the tutorial's guided first floor is skipped (as the sim does)
local bot = RNG.new(SEED * 7919 + 3)
local runSeed = SEED * 100003
local log = {}
local function say(s) if not QUIET then print(s) end log[#log + 1] = s end
local stats = { runs = 0, wins = 0, losses = 0, turns = 0, draws = 0, drawNew = 0, drawDup = 0, three = 0, trains = 0, trainClicks = 0,
  evolves = 0, awakens = 0, plus = 0, released = 0, bought = 0, bounties = 0, limit = 0, qmItems = 0, byKind = {} }
-- #105: when Celebras first joins the collection, and how ("draw", "run": a drop or a contract, "session": the
-- Quartermaster), for the report's last line.
local celebrasAt
local function noteCelebras(how)
  if not celebrasAt and ns.Profile.lineEntry(db.profile, "celebras") then celebrasAt = { h = playS / 3600, how = how } end
end
local blocked = {}   -- [stage id] = team level at the last loss there
local lostRuns = {}  -- [stage id] = the run count at the last loss there (RETRY_RUNS)
local milestones = {}
local clearedAt = {}  -- [dungeon] = play hours at its main stage's first clear
-- #80: when the team was first fully awakened, when a team member first reached its cap, and when a capped one could
-- first afford its limit break (materials and gold), in play hours.
local awakenedAt, cappedAt, breakableAt
local arrivals = {}

-- Review 2: DUMP=<dir> writes the whole save as SavedVariables text ("PuzzlesPeonsDB = {...}") right after the first clear of
-- each chain main stage in DUMP_AT (default: shadowfang, scarlet_cathedral, uldaman, zul_farrak, sunken_temple,
-- blackrock_depths) and once more at the end, as <dir>/<squad>_s<seed>_<key>.lua plus a .time file (the clock at the dump).
-- The browser walkthrough (review78_newplayer.mjs, R78_SAVE) boots from one to play a late-game session through the real UI.
local DUMP = os.getenv("DUMP")
local DUMP_AT = {}
for k in (os.getenv("DUMP_AT") or "shadowfang,scarlet_cathedral,uldaman,zul_farrak,sunken_temple,blackrock_depths"):gmatch("[%a_]+") do
  DUMP_AT[k] = true
end
if not DUMP then DUMP_AT = {} end
local function serialize(v, indent, out)
  local t = type(v)
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2 ^ 53 then out[#out + 1] = string.format("%d", v) else out[#out + 1] = string.format("%.17g", v) end
  elseif t == "string" then out[#out + 1] = string.format("%q", v)
  elseif t == "boolean" then out[#out + 1] = tostring(v)
  elseif t == "table" then
    out[#out + 1] = "{\n"
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
      if type(a) == type(b) then return a < b end
      return type(a) == "number"
    end)
    for _, k in ipairs(keys) do
      out[#out + 1] = indent .. "\t["
      serialize(k, "", out)
      out[#out + 1] = "] = "
      serialize(v[k], indent .. "\t", out)
      out[#out + 1] = ",\n"
    end
    out[#out + 1] = indent .. "}"
  else out[#out + 1] = "nil" end
end
local function dumpSave(label, now)
  local out = { "PuzzlesPeonsDB = " }
  serialize(db, "", out)
  out[#out + 1] = "\n"
  local base = string.format("%s/%s_s%d_%s", DUMP, STARTER, SEED, label)
  local f = assert(io.open(base .. ".lua", "w"))
  f:write(table.concat(out))
  f:close()
  local tf = assert(io.open(base .. ".time", "w"))
  tf:write(string.format("%d %.3f\n", now or 0, playS / 3600))
  tf:close()
end

-- Tomes (#87): what came in by source and what was fed, counted by wrapping the core calls (the core is untouched).
local tomeIn = { drop = { n = 0, xp = 0 }, faire = { n = 0, xp = 0 }, bounty = { n = 0, xp = 0 }, quartermaster = { n = 0, xp = 0 },
  scribe = { n = 0, xp = 0 } }
local tomeFed = { n = 0, xp = 0, levels = 0, wasted = 0, benchLevels = 0 }
local function countTomes(src, keys)
  for _, k in ipairs(keys or {}) do
    local t = tomeIn[src]
    t.n, t.xp = t.n + 1, t.xp + ns.Tomes.xp(k)
  end
  return keys
end
if ns.Tomes then
  local roll, faire, bounty = ns.Tomes.roll, ns.Tomes.faireItems, ns.Tomes.bountyPrizes
  ns.Tomes.roll = function(run) local k = roll(run); if k then countTomes("drop", { k }) end return k end
  ns.Tomes.faireItems = function(d, run) return countTomes("faire", faire(d, run)) end
  ns.Tomes.bountyPrizes = function(d, b) return countTomes("bounty", bounty(d, b)) end
end

local function teamLevel()
  local p = db.profile
  local sum, n = 0, 0
  for _, uid in ipairs(ns.Profile.teamUids(p, p.activeTeam)) do sum = sum + p.collection[uid].level; n = n + 1 end
  return n > 0 and sum / n or 0
end
local function onTeam()
  local p, t = db.profile, {}
  for s = 1, 5 do local uid = p.teams[p.activeTeam][s]; if uid then t[uid] = s end end
  return t
end
local function rarity(key) return ns.Creatures[key].rarity or 1 end

local function helperFor(dungeonKey, heroic)
  local best, bestFit
  local ok, list = pcall(ns.Helpers.adventurers, db.profile, dungeonKey, heroic and { heroic = true } or nil)
  if not ok then return nil end
  for _, rec in ipairs(list or {}) do
    local def = ns.Leaders[ns.Creatures[rec.key].leader]
    local members = ns.Run.teamMembers(db.profile, nil, ns.Helpers.sanitize(rec))
    local total = 0
    for _, m in ipairs(members) do
      local v = 1
      for _, e in ipairs(def and def.effects or {}) do
        if e.kind == "stat" and ns.Skills.matches(e, m) then v = v * (e.atk or 1) * (e.hp or 1)
        elseif ns.Skills.CONDITIONAL[e.kind] and e.atk and ns.Skills.matches({ family = e.family, families = e.families, attr = e.forAttr }, m) then v = v * e.atk end
      end
      total = total + v
    end
    if not bestFit or total > bestFit + 1e-9 then best, bestFit = rec, total end
  end
  return best
end

-- Tomes of Knowledge (#87, TOMES): feed every tome held to the creature furthest behind, the team member (TOMES=1) or the
-- most-behind creature outside the team that is not at its cap (TOMES=bench). The largest tome that does not overshoot the
-- cap first, else the smallest held.
local function feedTomes()
  if not TOMES or not ns.Tomes then return end
  local p = db.profile
  for _ = 1, 200 do
    local team = onTeam()
    local low, lowUid
    for uid, e in pairs(p.collection) do
      local inTeam = team[uid] ~= nil
      if ns.Creatures[e.key] and e.level < ns.Progression.levelCap(e) and (TOMES_MODE == "bench") ~= inTeam
        and (not low or e.level < low or (e.level == low and uid < lowUid)) then low, lowUid = e.level, uid end
    end
    if not lowUid then return end
    local e = p.collection[lowUid]
    local toCap = ns.Tomes.xpToCap(e)
    local pick
    for i = #ns.TomeOrder, 1, -1 do
      local key = ns.TomeOrder[i]
      if ns.Tomes.held(p, key) > 0 and ns.Tomes.xp(key) <= toCap then pick = key; break end
    end
    if not pick then
      for _, key in ipairs(ns.TomeOrder) do if ns.Tomes.held(p, key) > 0 then pick = key; break end end
    end
    if not pick then return end
    local each = ns.Tomes.xp(pick)
    local want = math.max(1, math.min(ns.Tomes.held(p, pick), math.floor(toCap / each)))
    local ok, evs = Game.feedTomes(db, lowUid, pick, want)
    if not ok then return end
    local ev = evs[1]
    tomeFed.n, tomeFed.xp, tomeFed.levels, tomeFed.wasted = tomeFed.n + ev.count, tomeFed.xp + ev.xp, tomeFed.levels + ev.levels, tomeFed.wasted + ev.wasted
    if TOMES_MODE == "bench" then tomeFed.benchLevels = tomeFed.benchLevels + ev.levels end
  end
end

-- Between runs: everything the policy does on Home, Team and Recruit.
local function manage(clock, nextLevel)
  local p = db.profile
  feedTomes()
  -- Contract.
  if Game.contractsUnlocked(db) and not p.contract then
    for _, o in ipairs(Game.contractOptions(db)) do
      if not o.owned and o.rarity >= 2 then Game.setContract(db, o.key); say("    contract: " .. o.key .. " (" .. o.need .. " wins)"); break end
    end
  end
  -- Draws.
  while ns.Economy.canAfford(db, ns.Draws.price()) do
    local ok, events = track(db, "draw", function() return ns.Draws.draw(db, clock, (DRAW_SEED or SEED) * 31 + 7) end)
    if not ok then break end
    stats.draws = stats.draws + 1
    for _, ev in ipairs(events) do
      if ev.type == "draw" and ev.rarity >= 3 then stats.three = stats.three + 1 end
      if ev.type == "recruit" then
        if ev.duplicate then stats.drawDup = stats.drawDup + 1 else stats.drawNew = stats.drawNew + 1 end
        noteCelebras("draw")
        say("    draw " .. stats.draws .. ": " .. ev.key .. (ev.duplicate and " (duplicate)" or " (new)"))
      end
    end
  end
  -- Team: fill empty slots; a 3-star takes slot 5 from a lower rarity.
  local team = onTeam()
  local spare = {}
  for uid, e in pairs(p.collection) do if not team[uid] and ns.Creatures[e.key] then spare[#spare + 1] = uid end end
  table.sort(spare, function(a, b)
    local ea, eb = p.collection[a], p.collection[b]
    if rarity(ea.key) ~= rarity(eb.key) then return rarity(ea.key) > rarity(eb.key) end
    if ea.level ~= eb.level then return ea.level > eb.level end
    return a < b
  end)
  local lines = {}
  for uid in pairs(team) do lines[ns.Profile.lineRoot(p.collection[uid].key)] = true end
  for s = 2, 5 do
    if not p.teams[p.activeTeam][s] then
      for i, uid in ipairs(spare) do
        local line = ns.Profile.lineRoot(p.collection[uid].key)
        if not lines[line] then Game.setTeamSlot(db, p.activeTeam, s, uid); lines[line] = true; table.remove(spare, i); break end
      end
    end
  end
  local s5 = p.teams[p.activeTeam][5]
  if s5 and spare[1] and rarity(p.collection[spare[1]].key) > rarity(p.collection[s5].key)
    and not lines[ns.Profile.lineRoot(p.collection[spare[1]].key)] then
    Game.setTeamSlot(db, p.activeTeam, 5, spare[1])
  end
  -- Idols: team members, the leader first.
  for s = 1, 5 do
    local uid = p.teams[p.activeTeam][s]
    while uid and Game.canAwaken(db, uid) do
      track(db, "awaken", function() return Game.awaken(db, uid) end)
      stats.awakens = stats.awakens + 1
    end
  end
  -- Gold: evolve, then train.
  for s = 1, 5 do
    local uid = p.teams[p.activeTeam][s]
    local e = uid and p.collection[uid]
    if e and ns.Progression.canEvolve(p, e) and #ns.Progression.evolutionChoices(e.key) <= 1 then
      local from = e.key
      local ok = track(db, "evolve", function() return Game.evolve(db, uid) end)
      if ok then stats.evolves = stats.evolves + 1; say("    evolve: " .. from .. " -> " .. e.key) end
    end
  end
  -- #85, the level-30-plus band: once the frontier asks for more than level 30, a team member at its cap gets its limit
  -- break when it can be paid (gold and its colour's material), before Training. A 2-star capped at 30 otherwise holds the
  -- team's average under the Scarlet wings for hours. Below that band the model never limit breaks without SINKS, so every
  -- earlier milestone plays as before.
  if not SINKS and (nextLevel or 0) > 30 then
    local order = { 1, 2, 3, 4, 5 }
    if LB_LOWEST then
      local function lv(s) local u = p.teams[p.activeTeam][s]; return u and p.collection[u].level or 999 end
      table.sort(order, function(a, b) if lv(a) ~= lv(b) then return lv(a) < lv(b) end return a < b end)
    end
    for _, s in ipairs(order) do
      local uid = p.teams[p.activeTeam][s]
      local e = uid and p.collection[uid]
      if e and e.level >= ns.Progression.levelCap(e) and Game.canLimitBreak(db, uid) then
        track(db, "limit break", function() return Game.limitBreak(db, uid) end)
        stats.limit = stats.limit + 1
        if TRACE then say(string.format("    limit break: %s, cap %d", e.key, ns.Progression.levelCap(e))) end
      end
    end
  end
  local guard = 0
  while guard < 200 do
    guard = guard + 1
    local low, lowUid
    for s = 1, 5 do
      local uid = p.teams[p.activeTeam][s]
      local e = uid and p.collection[uid]
      if e and e.level < nextLevel and e.level < ns.Progression.levelCap(e) and (not low or e.level < low) then low, lowUid = e.level, uid end
    end
    if not lowUid then break end
    local cost = Game.trainCost(db, lowUid)
    if not cost or p.gold < cost then break end
    track(db, "train", function() return Game.train(db, lowUid) end)
    stats.trains = stats.trains + 1
    stats.trainClicks = stats.trainClicks + 1
  end
  if SINKS then
    -- Limit breaks, then levels past the cap.
    for s = 1, 5 do
      local uid = p.teams[p.activeTeam][s]
      while uid and Game.canLimitBreak(db, uid) do
        track(db, "limit break", function() return Game.limitBreak(db, uid) end)
        stats.limit = stats.limit + 1
      end
    end
    local g3 = 0
    while g3 < 300 do
      g3 = g3 + 1
      local low, lowUid
      for s = 1, 5 do
        local uid = p.teams[p.activeTeam][s]
        local e = uid and p.collection[uid]
        if e and e.level < ns.Progression.levelCap(e) and (not low or e.level < low) then low, lowUid = e.level, uid end
      end
      local cost = lowUid and Game.trainCost(db, lowUid)
      if not cost or p.gold < cost + 500 then break end
      track(db, "train", function() return Game.train(db, lowUid) end)
      stats.trains = stats.trains + 1
    end
    -- Commendations into materials: the colour a team member's next limit break wants first, else the leader's.
    local rows, week = ns.Commendations.shop(db, clock.now)
    local g4 = 0
    while g4 < 60 do
      g4 = g4 + 1
      local want
      for s = 1, 5 do
        local uid = p.teams[p.activeTeam][s]
        local e = uid and p.collection[uid]
        if e and ns.Progression.limitBonus(e) < 10 then
          local cost = ns.Progression.limitCost(e)
          if cost and (p.items[cost.item] or 0) < cost.count then want = cost.item; break end
        end
      end
      want = want or ns.Progression.upgradeMaterial(p.collection[p.teams[p.activeTeam][1]].key)
      if (p.items[want] or 0) >= 40 then break end
      local ok = track(db, "quartermaster", function() return Game.buyQuartermaster(db, want, clock.now, week) end)
      if not ok then break end
      stats.qmItems = stats.qmItems + 1
    end
    local g5 = 0
    local spent = true
    while spent and g5 < 400 do
      spent = false
      for s = 1, 5 do
        local uid = p.teams[p.activeTeam][s]
        for _, stat in ipairs({ "atk", "hp", "rcv" }) do
          if uid and p.gold > 1500 and Game.canAddPlus(db, uid, stat) then
            g5 = g5 + 1
            track(db, "plus point", function() return Game.addPlus(db, uid, stat) end)
            stats.plus = stats.plus + 1
            spent = true
          end
        end
      end
    end
  end
  -- A plus point on the leader with spare gold (not GUIDED: the line suggests plus points only at the cap).
  local lead = p.teams[p.activeTeam][1]
  local g2 = 0
  while not GUIDED and p.gold > 1500 and g2 < 30 and Game.canAddPlus(db, lead, "atk") do
    g2 = g2 + 1
    track(db, "plus point", function() return Game.addPlus(db, lead, "atk") end)
    stats.plus = stats.plus + 1
  end
end

local function endSession(clock)
  local p = db.profile
  -- Spare copies: every copy beyond the best of its line that the game lets go.
  local opts = ns.Commendations.releaseOptions(db, {})
  local best = {}
  for _, o in ipairs(opts) do
    local line = ns.Profile.lineRoot(o.key)
    local e = p.collection[o.uid]
    local cur = best[line] and p.collection[best[line]]
    if not cur or rarity(e.key) > rarity(cur.key) or (rarity(e.key) == rarity(cur.key) and e.level > cur.level) then best[line] = o.uid end
  end
  local go = {}
  for _, o in ipairs(opts) do
    if not o.reason and best[ns.Profile.lineRoot(o.key)] ~= o.uid then go[#go + 1] = o.uid end
  end
  if #go > 0 then
    local ok = track(db, "release", function() return Game.releaseCreatures(db, go) end)
    if ok then stats.released = stats.released + #go; say("    released " .. #go .. " spare copies") end
  end
  local rows, week = ns.Commendations.shop(db, clock.now)
  for _, row in ipairs(rows) do
    if row.kind == "creature" and row.enabled and not ns.Profile.lineEntry(p, row.key) then
      local ok = track(db, "quartermaster", function() return Game.buyQuartermaster(db, row.key, clock.now, week) end)
      if ok then stats.bought = stats.bought + 1; say("    quartermaster: bought " .. row.key .. " for " .. row.price) end
    end
  end
  -- Wave 9 (#87): the veteran stock's tomes, and the Scribe.
  if TOMES and ns.Tomes then
    for _ = 1, 60 do
      local bought
      rows, week = ns.Commendations.shop(db, clock.now)
      for i = #rows, 1, -1 do
        local row = rows[i]
        if row.kind == "tome" and row.enabled then
          local ok = track(db, "quartermaster", function() return Game.buyQuartermaster(db, row.key, clock.now, week) end)
          if ok then countTomes("quartermaster", { row.key }); say("    quartermaster: bought " .. row.key .. " for " .. row.price); bought = true; break end
        end
      end
      if not bought then break end
    end
    local q = Game.scribeQuote(db, clock.now)
    if q.open and q.max > 0 then
      local ok, evs = Game.scribeTome(db, clock.now, q.max)
      if ok then
        for _ = 1, evs[1].count do countTomes("scribe", { "tome_minor" }) end
        say("    scribe: " .. evs[1].count .. " minor tome(s) for " .. evs[1].essences .. " essences")
      end
    end
  end
end

-- Why the last choose() left the chain: "behind" (the line's rule), "lost" (it waits half a level after a loss), "done".
local leaveWhy
-- What to play next: { dungeon, stage (run key or nil), heroic, kind, level, id }.
local function choose(clock)
  local p = db.profile
  local tl = teamLevel()
  -- Today's daily, once, at the highest open tier within reach.
  local spec = ns.Daily.today(clock)
  if spec and not blocked["daily:" .. spec.key .. ":" .. math.floor(clock.now / 86400)] then
    local done = p._r78daily == spec.key .. math.floor((clock.now - 15 * 3600) / 86400)
    if not done then
      for _, tier in ipairs({ "greater", "lesser" }) do
        local key = spec.tiers and spec.tiers[tier]
        if key and ns.Daily.canStart(p, key, clock) and (ns.Dungeons[key].recommended or 1) <= tl + 1 then
          return { dungeon = key, kind = "daily", level = ns.Dungeons[key].recommended, id = "daily:" .. key, daily = spec.key }
        end
      end
    end
  end
  -- The chain's next stage, unless the team is more than a level under it (wave 8: the Next line's "behind" rule,
  -- Goals.farBehind, the same one that puts its replay goal on Home) or it just lost there.
  local frontier
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    if ns.Profile.isUnlocked(p, key) and not d.ranked and not (p.dungeons[key] and (p.dungeons[key].clears or 0) > 0) then frontier = key; break end
  end
  local chain
  local ctx = ns.Goals.context(db, clock) -- #107: the clock, for the replay rotation
  leaveWhy = frontier and nil or "done"
  if frontier then
    local s = ns.Stages.frontier(p, frontier)
    chain = { dungeon = frontier, stage = ns.Stages.runKey(s), kind = s.main and "chain main" or "chain stage",
      level = s.recommended or 1, id = frontier .. ":" .. tostring(s.key) }
    local lost = blocked[chain.id]
    -- Use the Next line's level gate, including the last main stage (#86). Keep the fallback for model-only frontiers.
    local far = ctx.frontier and ns.Goals.farBehind(ctx) or (ctx.level < chain.level - 1)
    local waiting = lost and tl < lost + 0.5
    if waiting and RETRY_RUNS and lostRuns[chain.id] and stats.runs - lostRuns[chain.id] >= RETRY_RUNS then waiting = false end
    if not far and not waiting then return chain end
    leaveWhy = far and "behind" or "lost"
  end
  -- An open zone's next stage, at or under the team's level.
  for _, key in ipairs(ns.Zones.order()) do
    if ns.Zones.isOpen(p, key) and not (p.dungeons[key] and (p.dungeons[key].clears or 0) > 0) then
      local s = ns.Stages.frontier(p, key)
      local id = key .. ":" .. tostring(s.key)
      local lost = blocked[id]
      if (s.recommended or 1) <= tl and not (lost and tl < lost + 0.5) then
        return { dungeon = key, stage = ns.Stages.runKey(s), kind = "zone", level = s.recommended, id = id }
      end
    end
  end
  -- The Proving Grounds (scored), until its first clear.
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    if d.ranked and ns.Profile.isUnlocked(p, key) and not (p.dungeons[key] and (p.dungeons[key].clears or 0) > 0)
      and (d.recommended or 1) <= tl and not (blocked["ranked:" .. key] and tl < blocked["ranked:" .. key] + 0.5) then
      return { dungeon = key, kind = "ranked", level = d.recommended, id = "ranked:" .. key }
    end
  end
  -- A Heroic at its level, once a week each.
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    if d.heroic and Game.heroicUnlocked(db, key) and (d.heroic.recommended or 99) <= tl then
      local wk = "heroic:" .. key .. ":" .. math.floor((clock.now - (5 * 86400 + 15 * 3600)) / 604800)
      if not p["_r78" .. wk] and not blocked[wk] then
        return { dungeon = key, heroic = true, kind = "heroic", level = d.heroic.recommended, id = wk }
      end
    end
  end
  -- XP (wave 8): the stage the Next line's replay goal names, the cleared chain stage with the best XP a minute at or
  -- under the team's level (Goals.replayStage); if none, the chain anyway.
  -- #107: the rotation's pick (it can be a Heroic or today's daily).
  local farm = ns.Goals.replayStage(p, ctx.level, clock)
  if farm then
    return { dungeon = farm.dungeon, stage = farm.runKey, heroic = farm.heroic, kind = "farm", level = farm.recommended,
      id = "farm:" .. farm.dungeon .. ":" .. (farm.heroic and "heroic" or farm.stage) }
  end
  return chain
end

-- GUIDED=1 (wave 8): a player who does only what the Next line says. Between runs it follows train, evolve, awaken,
-- limit break and plus point goals through Game.*; then it plays the stage the line names (a replay goal's stage, else
-- the chain's next stage). No dailies, zones, Heroics or farming of its own: first clears and the line's advice.
local function followLine(clock)
  local p = db.profile
  for _ = 1, 400 do
    local g = Game.nextGoal(db, clock)
    local ok
    if g.kind == "train" then ok = track(db, "train", function() return Game.train(db, g.target) end)
      if ok then stats.trains = stats.trains + 1; stats.trainClicks = stats.trainClicks + 1 end
    elseif g.kind == "evolve" and g.ready then ok = track(db, "evolve", function() return Game.evolve(db, g.target) end)
      if ok then stats.evolves = stats.evolves + 1 end
    elseif g.kind == "awaken" then ok = track(db, "awaken", function() return Game.awaken(db, g.target) end)
      if ok then stats.awakens = stats.awakens + 1 end
    elseif g.kind == "limitBreak" then ok = track(db, "limit break", function() return Game.limitBreak(db, g.target) end)
      if ok then stats.limit = stats.limit + 1 end
    elseif g.kind == "plus" then ok = track(db, "plus point", function() return Game.addPlus(db, g.target, g.stat or "atk") end)
      if ok then stats.plus = stats.plus + 1 end
    end
    if not ok then return g end
  end
  return Game.nextGoal(db, clock)
end
local function chooseGuided(clock)
  local g = followLine(clock)
  if g.kind == "replay" then
    local s = ns.Stages.get(g.target, g.stage)
    stats.replayGoals = (stats.replayGoals or 0) + 1
    if g.heroic then -- #107: the rotation's Heroic
      return { dungeon = g.target, heroic = true, kind = "replay", level = ns.Dungeons[g.target].heroic.recommended,
        id = "replay:" .. g.target .. ":heroic" }
    end
    return { dungeon = g.target, stage = ns.Stages.runKey(s), kind = "replay", level = s and s.recommended or 1,
      id = "replay:" .. g.target .. ":" .. tostring(g.stage) }
  end
  local p = db.profile
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.Dungeons[key]
    if ns.Profile.isUnlocked(p, key) and not d.ranked and not (p.dungeons[key] and (p.dungeons[key].clears or 0) > 0) then
      local s = ns.Stages.frontier(p, key)
      return { dungeon = key, stage = ns.Stages.runKey(s), kind = s.main and "chain main" or "chain stage",
        level = s.recommended or 1, id = key .. ":" .. tostring(s.key) }
    end
  end
  return nil
end

local function play(pick, clock)
  local p = db.profile
  runSeed = runSeed + 7919
  local opts = { now = clock, heroic = pick.heroic or nil, stage = pick.stage, helper = helperFor(pick.dungeon, pick.heroic) }
  local run, why = Game.startRun(db, pick.dungeon, runSeed, opts)
  if not run and opts.helper then opts.helper = nil; run, why = Game.startRun(db, pick.dungeon, runSeed, opts) end
  if not run then return nil, why end
  local turns, guard = 0, 0
  while db.run and guard < 300 do
    guard = guard + 1
    useActives(db, clock)
    if not db.run then break end
    Game.submitMove(db, choosePath(db, bot), clock)
    turns = turns + 1
  end
  if db.run then Game.abandonRun(db) end
  local res = db.lastResult
  Game.ackResult(db)
  return res, turns
end

------------------------------------------------------------------------ the sessions
local days, perDay = PLAN:match("^(%d+)x([%d%.]+)$")
days, perDay = tonumber(days) or 10, tonumber(perDay) or 1
local HOURS = tonumber(os.getenv("HOURS")) or days * perDay
if HOURS < days * perDay then perDay = HOURS / days end
-- 2026-11-24 is a Tuesday; a weekend plan starts on Saturday the 28th. Sessions start at 19:00 UTC, after the 15:00 reset.
local function epoch(y, m, d, h)
  -- days from civil (Howard Hinnant), UTC
  y = m <= 2 and y - 1 or y
  local era = math.floor(y / 400)
  local yoe = y - era * 400
  local doy = math.floor((153 * (m + (m > 2 and -3 or 9)) + 2) / 5) + d - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  return (era * 146097 + doe - 719468) * 86400 + h * 3600
end
local day0 = (days <= 2 and perDay >= 5) and epoch(2026, 11, 28, 19) or epoch(2026, 11, 24, 19)
local marks = {}
local function mark(label)
  local w = wallet(db)
  local p = db.profile
  local owned, lines = 0, {}
  for _, e in pairs(p.collection) do owned = owned + 1; lines[ns.Profile.lineRoot(e.key)] = true end
  local nl = 0
  for _ in pairs(lines) do nl = nl + 1 end
  local cleared = 0
  for _, key in ipairs(ns.DungeonOrder) do if p.dungeons[key] and (p.dungeons[key].clears or 0) > 0 then cleared = cleared + 1 end end
  local rk = ns.Rank.summary(p)
  marks[#marks + 1] = string.format("%-8s gold %6d  candles %3d  comm %3d  idols %3d  essences %3d  | rank %2d  team L%4.1f  owned %2d (%2d lines)  chain %d/%d  runs %3d (%d lost)",
    label, w.gold, w.candles, w.comm, w.idols, w.essences, rk.rank, teamLevel(), owned, nl, cleared, #ns.DungeonOrder, stats.runs, stats.losses)
end

local nextMark = 1
for day = 1, days do
  local t0 = day0 + (day - 1) * 86400
  local sessionS = 0
  local function clock() return { now = math.floor(t0 + sessionS) } end
  if day > 1 then ns.Rank.login(db, t0) end
  say(string.format("== day %d (%s UTC day %d)", day, PLAN, day))
  local ev = track(db, "ledger", function() return Game.stampLedger(db, clock()) end)
  if ev then say("    ledger: day " .. tostring(ev.day) .. " stamped") end
  ns.Bounties.board(db, clock())
  if WOW > 0 then
    -- Candles from ordinary WoW play that day, through the meter (2 points a kill).
    track(db, "WoW play (meter)", function() return ns.Economy.feed(db, "kill", nil, clock(), { count = WOW * 50 }) end)
  end
  Game.adventurerDay(db, math.floor(t0 / 86400), SEED)
  while sessionS < perDay * 3600 and playS < HOURS * 3600 do
    local c = clock()
    -- Wave 8: train first (up to the frontier dungeon's recommended level, the one the Next line's Train goal reads), then
    -- choose, since the "behind" rule asks whether a Train level is still affordable. GUIDED trains only as the line says.
    local ctx0 = ns.Goals.context(db)
    manage(c, (not GUIDED and ctx0.frontier and ctx0.frontier.recommended) or 1)
    local pick
    if GUIDED then pick = chooseGuided(c) else pick = choose(c) end
    if not pick then break end
    -- The model and the line: why each farm run left the chain, and what the line said then. Behind the frontier stage the
    -- line says replay (the same stage, counted when not); after a loss it says the stage (the model waits half a level).
    if pick.kind == "farm" then
      local why = leaveWhy or "other"
      stats.farmWhy = stats.farmWhy or {}
      stats.farmWhy[why] = (stats.farmWhy[why] or 0) + 1
      local g = ns.Goals.replayGoal(db, c) -- #107: with the clock, as Home asks
      if g then
        stats.replayGoals = (stats.replayGoals or 0) + 1
        if not (g.target == pick.dungeon and (g.heroic or nil) == (pick.heroic or nil)
          and (g.heroic or ns.Stages.runKey(ns.Stages.get(g.target, g.stage)) == pick.stage)) then
          stats.replayDisagree = (stats.replayDisagree or 0) + 1
        end
      elseif why == "behind" then
        stats.behindNoGoal = (stats.behindNoGoal or 0) + 1
      end
    end
    local before = wallet(db)
    local lvBefore = teamLevel()
    local arrivalNote
    do
      local p = db.profile
      local parts, plus = {}, 0
      for s = 1, 5 do
        local e = p.teams[p.activeTeam][s] and p.collection[p.teams[p.activeTeam][s]]
        if e then
          parts[#parts + 1] = string.format("%d*L%d%s", rarity(e.key), e.level, ns.Creatures[e.key].evolvedFrom and "e" or "")
          plus = plus + ns.Progression.plusCount(e)
        end
      end
      arrivalNote = table.concat(parts, " ") .. ", " .. plus .. " plus points"
    end
    local res, turns = track(db, "run: " .. pick.kind, function() return play(pick, c) end)
    noteCelebras("run")
    if not res then say("    could not start " .. pick.id .. ": " .. tostring(turns)); blocked[pick.id] = 99; else
      local secs = turns * TURN_S + RUN_S
      sessionS, playS = sessionS + secs, playS + secs
      stats.runs = stats.runs + 1
      stats.turns = stats.turns + turns
      local k = stats.byKind[pick.kind] or { n = 0, wins = 0 }
      stats.byKind[pick.kind] = k
      k.n = k.n + 1
      local won = res.result == "victory"
      if won and res.firstClear and pick.kind == "chain main" then
        milestones[#milestones + 1] = string.format("%s %.2fh", pick.dungeon, playS / 3600)
        clearedAt[pick.dungeon] = playS / 3600
        if DUMP_AT[pick.dungeon] then dumpSave(pick.dungeon, c.now) end
      end
      if won then stats.wins = stats.wins + 1; k.wins = k.wins + 1 else stats.losses = stats.losses + 1; blocked[pick.id] = lvBefore; lostRuns[pick.id] = stats.runs end
      if pick.kind == "daily" and won then db.profile._r78daily = pick.daily .. math.floor((c.now - 15 * 3600) / 86400) end
      if pick.kind == "daily" and not won then blocked["daily:" .. pick.daily .. ":" .. math.floor(c.now / 86400)] = true end
      if pick.kind == "heroic" and won then db.profile["_r78" .. pick.id] = true end
      local after = wallet(db)
      say(string.format("  %5.2fh %-11s %-34s %-7s %2d turns  xp %5d  gold %+5d  candles %+d  idols %+d  ess %+d  -> team L%.1f",
        playS / 3600, pick.kind, pick.id, res.result, turns, tonumber(res.xp) or 0, after.gold - before.gold, after.candles - before.candles,
        after.idols - before.idols, after.essences - before.essences, teamLevel()))
      -- What the team brought to each chain main stage, against the level the stage is tuned at.
      if pick.kind == "chain main" then
        arrivals[#arrivals + 1] = string.format("%-12s rec L%-2d  team L%4.1f (%s)  %s in %d turns", pick.dungeon, pick.level or 1,
          lvBefore, arrivalNote or "", res.result, turns)
      end
    end
    do
      local p, full, n = db.profile, true, 0
      for s = 1, 5 do
        local uid = p.teams[p.activeTeam][s]
        local e = uid and p.collection[uid]
        if e then
          n = n + 1
          if not ns.Awoken.full(e) then full = false end
          if e.level >= ns.Progression.levelCap(e) and ns.Progression.limitBonus(e) < ns.Progression.LIMIT_MAX then
            cappedAt = cappedAt or playS / 3600
            if not breakableAt and Game.canLimitBreak(db, uid) then breakableAt = playS / 3600 end
          end
        end
      end
      if full and n >= 5 and not awakenedAt then awakenedAt = playS / 3600 end
    end
    while playS >= nextMark * 3600 do
      mark("hour " .. nextMark)
      if TRACE then
        local p, parts = db.profile, {}
        for s = 1, 5 do
          local uid = p.teams[p.activeTeam][s]
          local e = uid and p.collection[uid]
          if e then parts[#parts + 1] = string.format("%s L%d/%d", e.key, e.level, ns.Progression.levelCap(e)) end
        end
        local ess = {}
        for _, k in ipairs(ESS) do ess[#ess + 1] = string.format("%s %d", k:sub(1, 2), p.items[k] or 0) end
        say(string.format("    team at hour %d: %s; gold %d; comm %d; essences %s", nextMark, table.concat(parts, ", "), p.gold or 0,
          p.commendations or 0, table.concat(ess, " ")))
      end
      nextMark = nextMark + 1
    end
  end
  local c = clock()
  manage(c, 1)
  endSession(c)
  noteCelebras("session")
  ns.Rank.logout(db, c.now)
end
if #marks < HOURS then mark("end") end
if DUMP then dumpSave("end", day0 + days * 86400) end

------------------------------------------------------------------------ the report
print("")
print(string.format("== %s squad, plan %s, seed %d, %d s a turn + %d s a run, WoW play %d Candles a day%s", STARTER, PLAN, SEED, TURN_S, RUN_S, WOW,
  SINKS and ", spending on everything (SINKS=1)" or ""))
print(string.format("runs %d (%d won, %d lost), %d turns, %.1f turns a run, %.1f runs an hour", stats.runs, stats.wins, stats.losses, stats.turns,
  stats.turns / math.max(1, stats.runs), stats.runs / (playS / 3600)))
print("chain first clears at: " .. table.concat(milestones, ", "))
-- #83: the hour table. Each row is the hour its last dungeon's main stage was first cleared ("-" = not within HOURS).
-- Wave 9 integration: the wave 8 targets (DESIGN.md "A gentle early curve"), which replaced #83's 0-1, 2-3, 4-6, 6-9 and 9-13.
-- The Deadmines is "about 0.5", accepted at wave 8 for the gentle early game, so it has no range here.
local HOUR_TARGETS = {
  { "Elwynn and Westfall", { "elwynn", "westfall" }, 0, 0.5 },
  { "Ragefire Chasm", { "ragefire" } },
  { "The Deadmines (about 0.5)", { "deadmines" } },
  { "Shadowfang Keep", { "shadowfang" }, 3, 4 },
  { "Wailing Caverns", { "wailing_caverns" } },
  { "Blackfathom Deeps and the Stockade", { "blackfathom", "stockade" }, 5, 8 },
  { "Gnomeregan and Razorfen Kraul", { "gnomeregan", "razorfen_kraul" }, 8, 12 },
  -- #85: the Scarlet Monastery's wings, the first of the level-30-plus band (wave 9: hours 12 to 16).
  { "Scarlet Graveyard", { "scarlet_graveyard" } },
  { "Scarlet Library", { "scarlet_library" } },
  { "Scarlet Armory", { "scarlet_armory" } },
  { "Scarlet Cathedral (the four wings)", { "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral" }, 12, 16 },
  -- #86: the target assumes the four Scarlet Monastery wings are in the chain.
  { "Razorfen Downs", { "razorfen_downs" }, 16, 19 },
  { "Uldaman", { "uldaman" }, 17, 20 },
  -- #91: the endgame (wave 10's brief), for the 4-star tier after the 15 to 20 hour chain. Run a 45x1 plan to reach them all
  -- (30x1 stops at hour 30, before the Depths' 32 to 36; DESIGN "Wave 10 integration").
  { "Zul'Farrak", { "zul_farrak" }, 20, 24 },
  { "Maraudon", { "maraudon" }, 24, 28 },
  { "The Sunken Temple", { "sunken_temple" }, 28, 32 }, -- #92
  { "Blackrock Depths", { "blackrock_depths" }, 32, 36 },
}
print("hour table (first clear of each main stage, play hours; target from DESIGN.md \"Pacing targets\"):")
for _, row in ipairs(HOUR_TARGETS) do
  local parts, last = {}, 0
  for _, key in ipairs(row[2]) do
    local h = clearedAt[key]
    parts[#parts + 1] = h and string.format("%.2f", h) or "-"
    last = (h and last) and math.max(last, h) or nil
  end
  local target = row[3] and string.format("%g to %g", row[3], row[4]) or ""
  local verdict = ""
  if row[3] and last then verdict = (last >= row[3] and last <= row[4]) and "in" or (last < row[3] and "early" or "late") end
  print(string.format("    %-36s %-14s target %-8s %s", row[1], table.concat(parts, " / "), target, verdict))
end
local function hrs(h) return h and string.format("%.2f h", h) or "never" end
print(string.format("team of five fully awakened: %s; first member at its cap: %s; first limit break affordable: %s",
  hrs(awakenedAt), hrs(cappedAt), hrs(breakableAt)))
print("chain main stages, as the team arrived (stars*level, e = evolved):")
for _, a in ipairs(arrivals) do print("    " .. a) end
local kinds = {}
for k, v in pairs(stats.byKind) do kinds[#kinds + 1] = string.format("%s %d/%d", k, v.wins, v.n) end
table.sort(kinds)
print("wins by kind: " .. table.concat(kinds, ", "))
local fw = stats.farmWhy or {}
print(string.format("farm runs: %d behind the frontier stage, %d after a loss there, %d with the chain done; the line said replay before %d of them"
  .. " (another stage %d times; behind with no replay goal %d times)%s", fw.behind or 0, fw.lost or 0, fw.done or 0, stats.replayGoals or 0,
  stats.replayDisagree or 0, stats.behindNoGoal or 0, GUIDED and "; GUIDED: every replay run is the line's" or ""))
print(string.format("draws %d (%d new, %d duplicates, %d three-star); trains %d; evolves %d; awakenings %d; plus points %d; limit breaks %d; released %d; quartermaster recruits %d, materials %d",
  stats.draws, stats.drawNew, stats.drawDup, stats.three, stats.trains, stats.evolves, stats.awakens, stats.plus, stats.limit, stats.released, stats.bought, stats.qmItems))
if TOMES and ns.Tomes then
  local parts, n, xp = {}, 0, 0
  for _, src in ipairs({ "drop", "faire", "bounty", "quartermaster", "scribe" }) do
    local t = tomeIn[src]
    parts[#parts + 1] = string.format("%s %d (%s XP)", src, t.n, ns.Util.fmtThousands(t.xp))
    n, xp = n + t.n, xp + t.xp
  end
  local heldN, heldXp = ns.Tomes.total(db.profile)
  print(string.format("tomes (%s): earned %d worth %s XP: %s; fed %d for %s XP (%d levels%s, %s XP past the cap); held %d",
    TOMES_MODE == "bench" and "fed to the bench" or "fed to the team's last", n, ns.Util.fmtThousands(xp), table.concat(parts, ", "),
    tomeFed.n, ns.Util.fmtThousands(tomeFed.xp), tomeFed.levels, TOMES_MODE == "bench" and ", all on the bench" or "",
    ns.Util.fmtThousands(tomeFed.wasted), heldN))
end
print("")
for _, m in ipairs(marks) do print(m) end
print("")
for _, c in ipairs(CUR) do
  local rows, tin, tout = {}, 0, 0
  for cat, f in pairs(flows[c]) do rows[#rows + 1] = { cat, f.inn, f.out }; tin, tout = tin + f.inn, tout + f.out end
  table.sort(rows, function(a, b) if a[2] + a[3] ~= b[2] + b[3] then return a[2] + a[3] > b[2] + b[3] end return a[1] < b[1] end)
  print(string.format("%-9s in %6d  out %6d  held %6d", c, tin, tout, wallet(db)[c]))
  for _, r in ipairs(rows) do print(string.format("    %-22s %+7d %7s", r[1], r[2], r[3] > 0 and ("-" .. r[3]) or "")) end
end
print("")
print("per hour (in / out):")
for h = 1, #hourly do
  local parts = {}
  for _, c in ipairs(CUR) do
    local f = hourly[h] and hourly[h][c] or { inn = 0, out = 0 }
    parts[#parts + 1] = string.format("%s +%d/-%d", c, f.inn, f.out)
  end
  print(string.format("  hour %2d: %s", h, table.concat(parts, "   ")))
end
-- Where the Idols could go: locked awakenings left in the whole collection and on the team.
local p = db.profile
local leftAll, leftTeam = 0, 0
local team = onTeam()
for uid, e in pairs(p.collection) do
  local max, have = ns.Awoken.max(e.key) or 0, ns.Awoken.count(e) or 0
  leftAll = leftAll + math.max(0, max - have)
  if team[uid] then leftTeam = leftTeam + math.max(0, max - have) end
end
print("")
print(string.format("awakenings still locked: %d on the team, %d in the whole collection; Idols held %d", leftTeam, leftAll, wallet(db).idols))
local e = p.economy or {}
print(string.format("Candles earned %d, spent %d, held %d", e.earned or 0, e.spent or 0, e.balance or 0))
-- #105: when Celebras arrived (by draw, or by contract once the model's contracts reach the 3-stars).
print(celebrasAt and string.format("celebras: first owned at %.2f h (%s)", celebrasAt.h, celebrasAt.how) or "celebras: never")
