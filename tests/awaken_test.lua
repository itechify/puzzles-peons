local T, ns = ...
-- Awakenings (#5): content rules, team totals and stacking, every effect, the balance guard and repair.
local Awaken, Combat, Run, Game, Board, RNG = ns.Awaken, ns.Combat, ns.Run, ns.Game, ns.Board, ns.RNG

ns.Leaders.t_none = { name = "None", effects = {} }
ns.Leaders.t_x2 = { name = "Double", effects = { { kind = "stat", atk = 2 } } }

local function member(attr, atk, list, extra)
  local m = { key = "murloc_tidehunter", attr = attr, atk = atk, hp = 100, rcv = 10, family = "murloc",
    leader = "t_none", cd = 0, cdMax = 3, bound = 0, awakenings = list }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function mkRun(team)
  return { team = team, enemies = {}, status = { buffs = {} }, hp = 1000, maxHp = 1000, rcv = 100 }
end

local function summary(list)
  local out = {}
  for _, c in ipairs(list) do out[#out + 1] = { type = c[1], count = c[2] } end
  return Combat.summarize(out)
end

local function raws(plan)
  local out = {}
  for _, a in ipairs(plan) do out[#out + 1] = a.raw end
  return out
end

------------------------------------------------------------------------ content

T.test("every creature has 2 to 5 known awakenings, and an evolved form has more than its base", function()
  for key, c in pairs(ns.Creatures) do
    T.ok(type(c.awakenings) == "table", key .. " has an awakenings list")
    T.ok(#c.awakenings >= 2 and #c.awakenings <= 5, key .. " has 2 to 5 awakenings (" .. #c.awakenings .. ")")
    local combos = 0
    for _, k in ipairs(c.awakenings) do
      T.ok(ns.Awakenings[k] ~= nil, key .. ": unknown awakening " .. tostring(k))
      if k == "enhanced_combos" then combos = combos + 1 end
    end
    T.ok(combos <= 1, key .. ": at most one Enhanced Combos (it multiplies per copy)")
    if c.evolvesTo then
      local to = ns.Creatures[c.evolvesTo]
      -- #95: a late step from a form that already has five (the Shire Steward's Shire Marshal) keeps the same five.
      if #c.awakenings == 5 and c.evolveAtCap then T.eq(to.awakenings, c.awakenings, c.evolvesTo .. " keeps " .. key .. "'s five")
      else T.ok(#to.awakenings > #c.awakenings, c.evolvesTo .. " has more awakenings than " .. key) end
    end
  end
end)

T.test("every awakening has a name, a short name, a known kind and scope, a verified icon and ASCII text", function()
  -- Verified: a client icon in Content/AssetIds.lua, or one other Content already uses (checked against the listfile).
  local known = {}
  for _, path in pairs(ns.AssetIds.icons or {}) do known[path:lower()] = true end
  local function add(t) for _, v in pairs(t) do if type(v) == "table" and v.icon then known[v.icon:lower()] = true end end end
  add(ns.Actives); add(ns.Leaders); add(ns.EnemyActions); add(ns.Creatures); add(ns.Enemies); add(ns.Items)
  local KINDS = { orb = true, combos = true, time = true, skillBoost = true, stat = true, fourOrb = true, row = true, lHeal = true,
    voidPierce = true, resist = true, recoverBind = true, killer = true }
  local seen = {}
  for _, k in ipairs(ns.AwakeningOrder) do
    T.ok(not seen[k], "listed once: " .. k)
    seen[k] = true
    local a = ns.Awakenings[k]
    T.ok(a, "AwakeningOrder names a defined awakening: " .. k)
    T.eq(a.key, k)
    T.ok(type(a.name) == "string" and a.name ~= "" and type(a.short) == "string", k .. " names")
    T.ok(KINDS[a.kind], k .. " kind")
    T.ok(a.scope == "team" or a.scope == "self", k .. " scope")
    T.ok(known[a.icon:lower()], k .. " icon is verified: " .. a.icon)
    local name, text = ns.Describe.awakening(k)
    T.eq(name, a.name)
    T.ok(text ~= "" and not text:find("[\128-\255]"), k .. " text is ASCII: " .. text)
    T.ok(ns.Describe.awakeningTotal(k, 2, 2) ~= "", k .. " has a total line")
  end
  for k in pairs(ns.Awakenings) do T.ok(seen[k], "in AwakeningOrder: " .. k) end
end)

------------------------------------------------------------------------ totals and stacking

T.test("team totals add every member's copies; an Awoken Bind turns them all off; binds do not", function()
  local team = {
    member("fire", 100, { "enhanced_fire", "extend_time" }),
    member("fire", 100, { "enhanced_fire", "enhanced_fire" }, { bound = 2 }),
    member("frost", 100, nil),
  }
  local run = mkRun(team)
  T.eq(Awaken.totals(run), { enhanced_fire = 3, extend_time = 1 })
  T.eq(Awaken.memberCount(run, team[2], "enhanced_fire"), 2)
  run.status.awokenBind = { turns = 2 }
  T.eq(Awaken.totals(run), {})
  T.eq(Awaken.memberCount(run, team[2], "enhanced_fire"), 0)
  run.status.awokenBind = { turns = 0 }
  T.eq(Awaken.totals(run).enhanced_fire, 3, "a spent Awoken Bind no longer counts")
  T.eq(Awaken.totals(nil), {})
end)

T.test("Describe lists a creature's awakenings once each, and a team's with team-wide ones first", function()
  T.eq(ns.Describe.awakeningList({ awakenings = { "hp_plus", "enhanced_fire", "hp_plus" } }),
    { { key = "enhanced_fire", n = 1 }, { key = "hp_plus", n = 2 } })
  local list = ns.Describe.teamAwakenings({
    { awakenings = { "hp_plus", "extend_time" } }, { awakenings = { "extend_time", "enhanced_frost" } }, {} })
  T.eq(list, { { key = "enhanced_frost", n = 1, creatures = 1, team = true },
    { key = "extend_time", n = 2, creatures = 2, team = true }, { key = "hp_plus", n = 1, creatures = 1 } })
  T.eq(ns.Describe.awakeningTotal("extend_time", 3), "+1.5 s to move")
  T.eq(ns.Describe.awakeningTotal("enhanced_fire", 2), "Fire combos +10% (20% with 5+ orbs)")
end)

------------------------------------------------------------------------ effects

T.test("Enhanced Orbs: +5% per copy on the team to each combo of that orb, +10% at 5+ orbs, for every member", function()
  local s = summary({ { "fire", 3 }, { "fire", 5 } })
  local plain = Combat.planAttacks(mkRun({ member("fire", 100), member("fire", 100) }), s)
  -- Two copies, on different members: team-wide, so both attackers get them.
  local run = mkRun({ member("fire", 100, { "enhanced_fire" }), member("fire", 100, { "enhanced_fire" }) })
  local plan = Combat.planAttacks(run, s)
  local combo = Combat.comboMult(2)
  local expect = 100 * (Combat.orbFactor(3) * 1.1 + Combat.orbFactor(5) * 1.2) * combo
  T.near(plan[1].raw, expect, 1e-9)
  T.near(plan[2].raw, expect, 1e-9)
  T.near(plain[1].raw, 100 * (Combat.orbFactor(3) + Combat.orbFactor(5)) * combo, 1e-9)
  T.near(plan[1].breakdown.awaken, plan[1].raw / plain[1].raw, 1e-9, "breakdown.awaken is the awakenings' part")
  T.eq(plain[1].breakdown.awaken, nil)
  T.eq(plan[1].breakdown.leader, 1, "awakenings stay out of the leader multiplier")
  -- Another orb's awakening does nothing for Fire.
  local frost = Combat.planAttacks(mkRun({ member("fire", 100, { "enhanced_frost", "enhanced_frost" }) }), s)
  T.near(frost[1].raw, plain[1].raw, 1e-12)
  T.eq(frost[1].breakdown.awaken, nil)
end)

T.test("every orb awakening scales its own orb's combos and no other", function()
  for _, k in ipairs(ns.AwakeningOrder) do
    local a = ns.Awakenings[k]
    if a.kind == "orb" then
      for _, other in ipairs({ "fire", "frost", "nature", "holy", "shadow", "heal" }) do
        local expect = (other == a.orb) and (1 + a.pct * 2) or 1
        T.near(Awaken.orbMult({ [k] = 2 }, other, 3), expect, 1e-12, k .. " on a 3-orb " .. other .. " combo")
        expect = (other == a.orb) and (1 + a.bigPct * 2) or 1
        T.near(Awaken.orbMult({ [k] = 2 }, other, a.big), expect, 1e-12, k .. " on a big " .. other .. " combo")
      end
      if a.orb ~= "heal" then
        local s = summary({ { a.orb, 3 } })
        local plain = Combat.planAttacks(mkRun({ member(a.orb, 100) }), s)[1].raw
        local with = Combat.planAttacks(mkRun({ member(a.orb, 100, { k }) }), s)[1].raw
        T.near(with, plain * (1 + a.pct), 1e-9, k .. " reaches the attack")
      end
    end
  end
end)

T.test("Enhanced Orbs reach a sub attribute's attack through that orb's combos", function()
  local s = summary({ { "frost", 3 }, { "nature", 4 } })
  local m = member("frost", 90, { "enhanced_nature" }, { sub = "nature" })
  local plan = Combat.planAttacks(mkRun({ m }), s)
  local combo = Combat.comboMult(2)
  T.eq(#plan, 2)
  T.near(plan[1].raw, 90 * Combat.orbFactor(3) * combo, 1e-9, "main Frost attack unchanged")
  T.near(plan[2].raw, 90 * Combat.orbFactor(4) * 1.05 / 3 * combo, 1e-9, "sub Nature attack x1.05")
  T.near(plan[2].breakdown.awaken, 1.05, 1e-9)
end)

T.test("Enhanced Heal Orbs: +10% per copy to each Heal combo, +20% at 5+ orbs; the heal event carries it", function()
  local s = summary({ { "heal", 3 }, { "heal", 5 } })
  local plainAmt = Combat.planHeal(mkRun({ member("fire", 100) }), s)
  local run = mkRun({ member("fire", 100, { "enhanced_heal" }), member("frost", 100, { "enhanced_heal" }) })
  local amount, cures, awaken = Combat.planHeal(run, s)
  T.eq(amount, math.floor(100 * (Combat.orbFactor(3) * 1.2 + Combat.orbFactor(5) * 1.4) * Combat.comboMult(2)))
  T.eq(plainAmt, math.floor(100 * (Combat.orbFactor(3) + Combat.orbFactor(5)) * Combat.comboMult(2)))
  T.eq(cures, true)
  T.ok(awaken > 1)
  run.hp = 1
  local events = {}
  Combat.applyHeal(run, s, events)
  T.eq(events[1].type, "heal")
  T.near(events[1].awaken, awaken, 1e-12)
  local plainEvents = {}
  local p = mkRun({ member("fire", 100) }); p.hp = 1
  Combat.applyHeal(p, s, plainEvents)
  T.eq(plainEvents[1].awaken, nil)
end)

T.test("Enhanced Combos: x1.5 per copy for its own creature on a turn of 7+ combos, outside the leader cap", function()
  local six, seven = {}, {}
  for i = 1, 6 do six[i] = { i % 2 == 0 and "fire" or "heal", 3 } end
  for i = 1, 7 do seven[i] = { i % 2 == 0 and "fire" or "heal", 3 } end
  local holder = member("fire", 100, { "enhanced_combos" }, { leader = "t_x2" })
  local other = member("fire", 100)
  local run = mkRun({ holder, other })
  local s6, s7 = summary(six), summary(seven)
  local p6, p7 = Combat.planAttacks(run, s6), Combat.planAttacks(run, s7)
  T.near(p6[1].raw, p6[2].raw * 1, 1e-9, "6 combos: no bonus")
  T.near(p7[1].raw, p7[2].raw * 1.5, 1e-9, "7 combos: x1.5 for the holder only")
  T.eq(p7[1].breakdown.leader, 2, "the leader multiplier is unchanged")
  T.near(p7[1].breakdown.awaken, 1.5, 1e-9)
  T.eq(p7[1].breakdown.awakenFired, { "enhanced_combos" })
  holder.awakenings = { "enhanced_combos", "enhanced_combos" }
  T.near(Combat.planAttacks(run, s7)[1].raw, p7[2].raw * 2.25, 1e-9, "two copies stack: x2.25")
  run.status.awokenBind = { turns = 1 }
  T.near(Combat.planAttacks(run, s7)[1].raw, p7[2].raw, 1e-9, "an Awoken Bind turns it off")
end)

T.test("Extend Time: +0.5 s per copy anywhere on the team; the 2 s floor still holds; Awoken Bind removes it", function()
  local run = mkRun({ member("fire", 1, { "extend_time" }), member("fire", 1, { "extend_time", "extend_time" }) })
  T.eq(Combat.moveTime(run, "standard"), 7.5)
  T.eq(Combat.moveTime(run, "brisk"), 6)
  run.status.haste = { seconds = 9, turns = 1 }
  T.eq(Combat.moveTime(run, "standard"), Combat.MIN_MOVE_TIME)
  run.status.haste = nil
  run.status.awokenBind = { turns = 1 }
  T.eq(Combat.moveTime(run, "standard"), 6)
end)

T.test("Skill Boost: every active starts a turn more charged per copy, never below 1", function()
  local team = {
    member("fire", 1, { "skill_boost" }, { cd = 5 }),
    member("fire", 1, { "skill_boost" }, { cd = 2 }),
    member("fire", 1, nil, { cd = 1 }),
    member("fire", 1, nil, { cd = 9 }),
  }
  T.eq(Run.applySkillBoost(team), 2)
  T.eq({ team[1].cd, team[2].cd, team[3].cd, team[4].cd }, { 3, 1, 1, 7 })
  local none = { member("fire", 1, nil, { cd = 5 }) }
  T.eq(Run.applySkillBoost(none), 0)
  T.eq(none[1].cd, 5)
end)

T.test("stat awakenings raise their own creature's HP, ATK and RCV in the run snapshot", function()
  local key = "kobold_tunneler"
  local saved = ns.Creatures[key].awakenings
  local entry = { uid = 1, key = key, level = 10, skill = 0 }
  local s = ns.Progression.stats(key, 10)
  ns.Creatures[key].awakenings = { "hp_plus", "hp_plus", "atk_plus", "rcv_plus" }
  local m = Run.member(entry)
  T.eq(m.hp, math.floor(s.hp * 1.2 + 0.5))
  T.eq(m.atk, math.floor(s.atk * 1.1 + 0.5))
  T.eq(m.rcv, math.floor(s.rcv * 1.2 + 0.5))
  T.eq(m.awakenings, { "hp_plus", "hp_plus", "atk_plus", "rcv_plus" })
  T.ok(m.awakenings ~= ns.Creatures[key].awakenings, "the run holds its own copy")
  ns.Creatures[key].awakenings = nil
  local plain = Run.member(entry)
  T.eq({ plain.hp, plain.atk, plain.rcv }, { s.hp, s.atk, s.rcv }, "no awakenings: exactly the level's stats")
  T.eq(plain.awakenings, nil)
  ns.Creatures[key].awakenings = saved
end)

------------------------------------------------------------------------ balance guard and repair

-- A copy of the roster with every awakening removed must play exactly as before awakenings: the same run,
-- the same RNG state, the same attacks, heal and move time as a hand computation from the old formulas.
T.test("balance guard: with no awakenings a run and its numbers are what they were before awakenings", function()
  local bare = T.loadCore()
  for _, c in pairs(bare.Creatures) do c.awakenings = nil end
  for _, starter in ipairs({ "murloc", "kobold", "peon" }) do
    local db = bare.Game.init(nil)
    bare.Game.chooseStarter(db, starter); T.openStages(db.profile)
    db.profile.tutorial.drag = true
    local withDb = Game.init(nil)
    Game.chooseStarter(withDb, starter); T.openStages(withDb.profile)
    withDb.profile.tutorial.drag = true
    bare.Game.startRun(db, "elwynn", 77)
    Game.startRun(withDb, "elwynn", 77)
    T.eq(db.run.rng, withDb.run.rng, starter .. ": awakenings draw no RNG at the start")
    for _, m in ipairs(db.run.team) do
      T.eq(m.awakenings, nil)
      T.eq(m.cd, math.max(1, m.cdMax - 2), starter .. ": start cooldowns as before")
      local s = bare.Progression.stats(m.key, m.level)
      T.eq({ m.hp, m.atk, m.rcv }, { s.hp, s.atk, s.rcv })
    end
    local run = db.run
    local sm = bare.Combat.summarize({ { type = "fire", count = 5 }, { type = "frost", count = 3 }, { type = "nature", count = 4 },
      { type = "holy", count = 3 }, { type = "shadow", count = 3 }, { type = "heal", count = 4 }, { type = "fire", count = 3 } })
    local defs = bare.Skills.leaderDefs(run)
    local combo = bare.Combat.comboMult(sm.total)
    for _, a in ipairs(bare.Combat.planAttacks(run, sm)) do
      local m = run.team[a.slot]
      local f = 0
      for _, n in ipairs(sm.byType[a.sub and m.sub or m.attr]) do f = f + bare.Combat.orbFactor(n) end
      if a.sub then f = (m.sub == m.attr) and f * 0.1 or f / 3 end
      local expect = m.atk * f * (combo * bare.Skills.leaderAtk(defs, m, sm) * bare.Skills.buffMult(run, m))
      T.eq(a.raw, expect, starter .. " slot " .. a.slot .. ": the same attack to the last bit")
      T.eq(a.breakdown.awaken, nil)
    end
    local heal = bare.Combat.planHeal(run, sm)
    T.eq(heal, math.floor(run.rcv * bare.Combat.orbFactor(4) * combo * bare.Skills.healMult(defs)))
    T.eq(bare.Game.moveTime(db), 6 + bare.Skills.leaderMoveTime(defs))
  end
end)

T.test("Run.validate repairs a malformed awakenings list and never drops the run for it", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "peon"); T.openStages(db.profile)
  db.profile.tutorial.drag = true
  Game.startRun(db, "elwynn", 5)
  local run = db.run
  run.team[1].awakenings = "extend_time"
  run.team[2].awakenings = { "extend_time", 7, { "x" }, "from_a_newer_build" }
  run.team[3].awakenings = {}
  T.eq(Run.validate(run), true)
  T.eq(run.team[1].awakenings, nil)
  T.eq(run.team[2].awakenings, { "extend_time", "from_a_newer_build" })
  T.eq(run.team[3].awakenings, nil)
  -- The unknown key is kept and ignored by every formula.
  T.eq(Awaken.moveTime(Awaken.totals(run)), 0.5 + (run.team[4].awakenings and Awaken.counts(run.team[4]).extend_time or 0) * 0.5)
  -- A run saved before awakenings (no lists at all) plays with none.
  for _, m in ipairs(run.team) do m.awakenings = nil end
  T.eq(Run.validate(run), true)
  T.eq(Awaken.totals(run), {})
end)

T.test("a real move carries the awakenings' part on its attack events", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "kobold"); T.openStages(db.profile)
  T.awakenAll(db.profile)
  db.profile.tutorial.drag = true
  Game.startRun(db, "elwynn", 31)
  local run = db.run
  for _, e in ipairs(run.enemies) do e.hp, e.maxHp = 100000, 100000 end
  run.board = Board.fromRows({ "FFLFNI", "DINLDH", "NLDINL", "DINLDI", "LDINLD" })
  local events = Game.submitMove(db, { 4, 3 })
  local fire = 0
  for _, ev in ipairs(events) do
    if ev.type == "attack" and ev.attr == "fire" then
      fire = fire + 1
      -- The Geomancer, Vermin and Laborer's sub: the squad has two Enhanced Fire Orbs.
      T.near(ev.breakdown.awaken, 1.1, 1e-9, "slot " .. ev.slot .. " Fire attack x1.1")
    end
  end
  T.ok(fire >= 2, "the Fire attackers hit (" .. fire .. ")")
end)

T.test("teamPreview's move time includes Extend Time", function()
  local db = Game.init(nil)
  Game.chooseStarter(db, "murloc"); T.openStages(db.profile)
  -- A fresh squad has its awakenings locked (#54): no Extend Time yet.
  T.eq(Game.teamPreview(db).moveTime, 6)
  T.awakenAll(db.profile)
  -- Tidehunter and Coastrunner: two Extend Time.
  T.eq(Game.teamPreview(db).moveTime, 7)
end)

------------------------------------------------------------------------ merged mechanics (#30, #31, #13-#16)

T.test("a leader's follow-up hit and flat heal get their orb's awakenings at the 3-orb rate; x1 with none", function()
  ns.Leaders.t_follow = { name = "Follow", effects = { { kind = "followUp", n = 2, amount = 150, attr = "fire" },
    { kind = "autoHeal", amount = 100 } } }
  local s = summary({ { "frost", 3 }, { "frost", 3 } })
  local function follow(run)
    for _, a in ipairs(Combat.planAttacks(run, s)) do if a.followUp then return a end end
  end
  local plain = mkRun({ member("frost", 100, nil, { leader = "t_follow" }) })
  T.eq(follow(plain).raw, 150)
  T.eq(follow(plain).breakdown.awaken, nil)
  T.eq(Combat.planHeal(plain, s), 100)
  local run = mkRun({ member("frost", 100, { "enhanced_fire", "enhanced_heal" }, { leader = "t_follow" }),
    member("frost", 100, { "enhanced_fire", "enhanced_heal" }) })
  T.near(follow(run).raw, 150 * 1.1, 1e-9, "two Enhanced Fire Orbs: x1.1")
  T.near(follow(run).breakdown.awaken, 1.1, 1e-9)
  T.eq(Combat.planHeal(run, s), math.floor(100 * 1.2), "two Enhanced Heal Orbs: x1.2")
  run.status.atkDown, run.status.rcvDown = { reduce = 0.5, turns = 2 }, { reduce = 0.5, turns = 2 }
  T.near(follow(run).raw, 150 * 1.1, 1e-9, "ATK down does not reach the follow-up")
  T.eq(Combat.planHeal(run, s), math.floor(100 * 1.2), "RCV down does not reach the flat heal")
end)

T.test("awakenings and ATK / RCV down stack as documented: awakenings first, then the debuff", function()
  local s = summary({ { "fire", 3 }, { "heal", 3 } })
  local run = mkRun({ member("fire", 100, { "enhanced_fire", "enhanced_heal" }) })
  local combo = Combat.comboMult(2)
  T.near(Combat.planAttacks(run, s)[1].raw, 100 * 1.05 * combo, 1e-9)
  run.status.atkDown, run.status.rcvDown = { reduce = 0.25, turns = 2 }, { reduce = 0.25, turns = 2 }
  local a = Combat.planAttacks(run, s)[1]
  T.near(a.raw, 100 * 1.05 * combo * 0.75, 1e-9)
  T.near(a.breakdown.awaken, 1.05, 1e-9, "the awakenings' part is reported without the debuff")
  T.eq(Combat.planHeal(run, s), math.floor(100 * 1.1 * combo * 0.75))
end)

T.test("every generated form has its base's awakenings plus its own colour's Enhanced Orbs", function()
  local n = 0
  for key, c in pairs(ns.Creatures) do
    local base = c.evolvedFrom and ns.Creatures[c.evolvedFrom]
    if base and c.leader == key .. "_lead" then
      n = n + 1
      T.ok(#c.awakenings > #base.awakenings or #base.awakenings == 5, key)
      -- A form in ns.FormAwakenings (#6, #7) ends with its shape, resist or killer awakening instead.
      local extra = ns.FormAwakenings and ns.FormAwakenings[key]
      local last = c.awakenings[#c.awakenings]
      -- A branch form's own colour is its new sub; a form in ns.FormSubs (wave 9) took a sub but its own colour is its base's.
      local own = (ns.FormSubs and ns.FormSubs[key]) and base.attr or (c.sub ~= base.sub and c.sub or base.attr)
      T.ok(#base.awakenings == 5 or last == (extra or ("enhanced_" .. own)), key .. " adds " .. tostring(last))
    end
  end
  T.ok(n >= 36, "generated forms checked: " .. n)   -- 33 forms and 3 branches at the time of writing
end)
