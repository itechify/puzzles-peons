local T, ns = ...
local P, S, C, G, B = ns.Progression, ns.Skills, ns.Combat, ns.Game, ns.Board
local branches = { timber_wolf_ascended = true, winter_wolf = true, kobold_miner_ascended = true,
  ember_miner = true, water_elemental_ascended = true, rime_elemental = true }
local function member(key)
  return ns.Run.member({ uid = 1, key = key, level = 12, skill = 0 })
end
local function atk(key, combos)
  local m = member(key)
  return S.leaderAtk({ ns.Leaders[m.leader] }, m, C.summarize(combos))
end
T.test("generic family HP folding preserves every recipient's multipliers", function()
  for key, c in pairs(ns.Creatures) do
    if c.evolvedFrom and ns.Items[ns.Creatures[c.evolvedFrom].evolveItem].kind == "material" and not branches[key] then
      local base = ns.Creatures[c.evolvedFrom]
      for mk, mc in pairs(ns.Creatures) do
        local m = member(mk)
        local a,h,r = S.staticMults(ns.Leaders[base.leader], m)
        local aa,hh,rr = S.staticMults(ns.Leaders[c.leader], m)
        local affected = mc.family == c.family or mc.family2 == c.family
        T.near(aa,a); T.near(rr,r); T.near(hh,h*(affected and 1.1 or 1),1e-9,key .. " on " .. mk)
      end
    end
  end
  local _, gnoll = S.staticMults(ns.Leaders.hogger_ascended_lead, member("riverpaw_brute"))
  local _, beast = S.staticMults(ns.Leaders.hogger_ascended_lead, member("young_forest_bear"))
  T.near(gnoll,1.65); T.near(beast,1.5)
  local text = ns.Describe.leaderEffects("kobold_laborer_ascended_lead")
  T.ok(type(text)=="string")
end)
T.test("each material leader has at most one HP stat for its own family", function()
  for key in pairs(ns.EvolutionArt) do
    local c = ns.Creatures[key]; local count = 0
    for _, e in ipairs(ns.Leaders[c.leader].effects) do
      local matching = e.family == c.family
      for _, f in ipairs(e.families or {}) do if f == c.family then matching = true end end
      if e.kind == "stat" and e.hp and matching then count = count+1 end
    end
    T.ok(count <= 1,key .. " duplicates its family HP")
  end
end)
T.test("branch leaders reward different play patterns", function()
  local four = {{type="nature",count=3},{type="frost",count=3},{type="holy",count=3},{type="shadow",count=3}}
  T.near(atk("timber_wolf_ascended",four),2.25); T.near(atk("winter_wolf",four),1.5)
  T.near(atk("timber_wolf_ascended",{{type="nature",count=3}}),1.5)
  local five = {{type="fire",count=5}}
  local row = {{type="fire",count=6,fullRow=true,fullRows=1}}
  T.near(atk("kobold_miner_ascended",five),2); T.near(atk("ember_miner",five),1.2)
  T.near(atk("ember_miner",row),2.4)
  T.near(atk("water_elemental_ascended",four),2); T.near(atk("rime_elemental",four),1)
  T.near(atk("rime_elemental",{{type="frost",count=5}}),2.25)
  T.near(atk("water_elemental_ascended",{{type="frost",count=5}}),1)
end)
T.test("authored branch peaks respect stacked leader tuning, including ready rows", function()
  local combos={}
  for _, attr in ipairs({"fire","frost","nature","holy","shadow","heal"}) do
    combos[#combos+1]={type=attr,count=6,fullRow=true,fullRows=1}
    combos[#combos+1]={type=attr,count=6}
  end
  for key in pairs(branches) do
    for helper, hc in pairs(ns.Creatures) do
      if helper~=key then
        local defs={ns.Leaders[ns.Creatures[key].leader],ns.Leaders[hc.leader]}
        for mk in pairs(ns.Creatures) do
          local m=member(mk)
          for _, hp in ipairs({0.25,0.75}) do
            local sum=C.summarize(combos); sum.hpFraction=hp
            local raw=S.staticMults(defs,m)*S.condAtkMult(defs,m,sum)
            T.ok(raw<=10+1e-9,key.." + "..helper.." on "..mk.." exceeds tuning")
            T.ok(S.leaderAtk(defs,m,sum)<=8+1e-9)
          end
        end
      end
    end
  end
end)
local function fixture(key)
  local db = G.init(nil); G.chooseStarter(db,"murloc"); T.openStages(db.profile)
  local p = db.profile
  local uid = ns.Profile.addCreature(p,key,0)
  local ally = ns.Profile.addCreature(p,"gnome_tinker",0)
  p.collection[uid].level=12; p.teams[1]={uid,ally}; p.tutorial.drag=true
  T.ok(G.startRun(db,"elwynn",51))
  local r = db.run
  r.board = B.fromRows({"INLDIN","LDINLD","NLDINL","DINLDI","LDINLD"})
  r.enemies={ns.Run.makeEnemy("hogger",1)}
  r.enemies[1].hp=1000000; r.enemies[1].maxHp=1000000; r.enemies[1].cd=99
  r.enemies[1].intent=C.makeIntent(r,r.enemies[1],ns.RNG.new(51))
  r.team[1].cd=0; r.team[2].cd=3; r.hp=math.floor(r.maxHp/2)
  return db,r
end
T.test("authored branch actives commit their different jobs and log the effects", function()
  for _, key in ipairs({"timber_wolf_ascended","winter_wolf","kobold_miner_ascended","ember_miner","water_elemental_ascended","rime_elemental"}) do
    local db,r=fixture(key); local hp=r.hp
    local ok,events=G.useActive(db,1); T.ok(ok); T.eq(events[1].type,"active")
    local counts=B.counts(r.board)
    if key=="timber_wolf_ascended" then T.near(r.status.buffs[1].atkMult,1.75)
    elseif key=="winter_wolf" then T.near(r.status.shield.reduce,0.4); T.eq(counts.fire or 0,0)
    elseif key=="kobold_miner_ascended" then T.ok(r.hp>hp)
    elseif key=="ember_miner" then for i=25,30 do T.eq(r.board.cells[i],"fire") end
    elseif key=="water_elemental_ascended" then T.eq(counts.fire or 0,0); T.ok(counts.frost>=9)
    elseif key=="rime_elemental" then T.eq(r.enemies[1].cd,100); for i=1,25,6 do T.eq(r.board.cells[i],"frost") end end
    T.ok(r.team[1].cd>0)
  end
end)
T.test("the five boss signatures add damage, command buffs or cooldown support", function()
  for _, key in ipairs({"hogger_ascended","edwin_vancleef_ascended","rhahkzor_ascended","gelihast_ascended","mekgineer_thermaplugg_ascended"}) do
    local db,r=fixture(key)
    local ok,events=G.useActive(db,1); T.ok(ok); T.eq(events[1].type,"active")
    if key=="hogger_ascended" then T.ok(r.enemies[1].hp<1000000); T.near(r.status.buffs[1].atkMult,1.5)
    elseif key=="edwin_vancleef_ascended" then T.ok(r.enemies[1].hp<1000000); T.ok(B.counts(r.board).shadow>=5)
    elseif key=="rhahkzor_ascended" then T.eq(r.enemies[1].cd,100); T.ok(r.enemies[1].hp<1000000)
    elseif key=="gelihast_ascended" then T.near(r.status.buffs[1].atkMult,1.75); T.ok(B.counts(r.board).frost>=3)
    else T.eq(r.team[2].cd,2) end
  end
end)
