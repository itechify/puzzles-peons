local ADDON, ns = ...
-- Upgrade commit APIs. Materials are the existing five essences, already on a separate floor RNG stream.
local G, P = ns.Game, ns.Progression
local function entry(db, uid)
  if db.run then return nil, "inRun" end
  local e = db.profile.collection[uid]
  if not e or not ns.Creatures[e.key] then return nil, "unknown" end
  return e
end
local function canPay(p, cost)
  if (p.items[cost.item] or 0) < cost.count then return false, "missingMaterial" end
  if p.gold < cost.gold then return false, "gold" end
  return true
end
local function pay(p, cost)
  p.items[cost.item] = p.items[cost.item] - cost.count
  p.gold = p.gold - cost.gold; p.lastSpend = p.nextRunId
end
function G.canLimitBreak(db, uid)
  local e, why = entry(db,uid); if not e then return false, why end
  if P.limitBonus(e) >= P.LIMIT_MAX then return false, "limitMax" end
  if e.level < P.levelCap(e) then return false, "limitLevel" end
  return canPay(db.profile,P.limitCost(e))
end
function G.limitBreak(db, uid)
  local ok,why = G.canLimitBreak(db,uid); if not ok then return false,why end
  local e,p = db.profile.collection[uid],db.profile
  local cost = P.limitCost(e); local old = P.levelCap(e)
  pay(p,cost); e.limitBreak = cost.cap - P.maxLevel(e.key)
  return true, {{type="limitBreak",uid=uid,key=e.key,from=old,cap=cost.cap,cost=cost.gold,item=cost.item,count=cost.count}}
end
function G.canAddPlus(db, uid, stat)
  local e, why = entry(db,uid); if not e then return false,why end
  local cost = P.plusCost(e,stat,db.profile); if not cost then return false,"badStat" end
  if P.plusCount(e,stat) >= P.PLUS_MAX then return false,"plusMax" end
  if not cost.item then return false,"missingAnyMaterial" end
  return canPay(db.profile,cost)
end
function G.addPlus(db, uid, stat)
  local ok,why = G.canAddPlus(db,uid,stat); if not ok then return false,why end
  local e,p = db.profile.collection[uid],db.profile
  local cost = P.plusCost(e,stat,p); pay(p,cost)
  e.plus = e.plus or {}; e.plus[stat] = P.plusCount(e,stat)+1
  return true, {{type="plus",uid=uid,key=e.key,stat=stat,points=e.plus[stat],total=P.plusCount(e),gain=P.PLUS_VALUE[stat],cost=cost.gold,item=cost.item,count=cost.count}}
end
-- #45's Shop.addRow contract. Stable keys intentionally reuse its existing material rows.
-- Register/merge these through the shop's material kind, which grants via Game.grantMaterial.
function G.progressionShopRows()
  local rows = {}
  for _, item in ipairs(ns.MaterialOrder or {}) do
    rows[#rows+1] = {key="material_"..item,kind="material",item=item,count=1,price=2,section="materials",
      how="Also found on return trips after a normal first clear. Used for evolution, limit break and plus points."}
  end
  return rows
end

------------------------------------------------------------------------ bulk Training and the sinks at the cap (#80)
-- Bulk Training: what `levels` single Trains (Game.train) would buy, priced level by level exactly as they would be (the
-- catch-up price follows the collection's highest level as it moves), stopping at the cap or at the last level the gold
-- covers. levels = nil asks for as many as the cap and the gold allow ("Train to max").
-- Game.trainQuote(db, uid, levels) -> { from, to, levels, cost, catchUp, max } or nil, reason
--   max = levels left to the cap; catchUp = true when any level of it was at the catch-up price.
-- Game.trainLevels(db, uid, levels) -> true, { { type = "levelUp", uid, key, from, level, cost, levels, catchUp } }
--   or false, "inRun" | "unknown" | "maxLevel" | "gold" (not even one level). One commit, one event: the UI can show
--   "Train x5" and "Train to max" and play one level-up.
local function quote(db, uid, levels)
  local e, why = entry(db, uid); if not e then return nil, why end
  local p, cap = db.profile, P.levelCap(e)
  if e.level >= cap then return nil, "maxLevel" end
  local want = math.min(cap - e.level, tonumber(levels) and math.max(1, math.floor(levels)) or cap)
  local from, gold, cost, n, cheap = e.level, p.gold or 0, 0, 0, false
  -- Priced on the entry itself, one level at a time, and put back: the price of each level depends on its level and on
  -- the collection's highest, which this entry may be.
  local ok, err = pcall(function()
    while n < want do
      local c, catchUp = P.trainCostFor(p, e)
      if cost + c > gold then break end
      cost, n, cheap = cost + c, n + 1, cheap or catchUp or false
      e.level = e.level + 1
    end
  end)
  e.level = from
  if not ok then error(err, 0) end
  return { from = from, to = from + n, levels = n, cost = cost, catchUp = cheap or nil, max = cap - from }
end
function G.trainQuote(db, uid, levels) return quote(db, uid, levels) end
function G.trainLevels(db, uid, levels)
  local q, why = quote(db, uid, levels)
  if not q then return false, why end
  if q.levels < 1 then return false, "gold" end
  local e, p = db.profile.collection[uid], db.profile
  p.gold = p.gold - q.cost; p.lastSpend = p.nextRunId
  e.level = q.to
  -- e.xp stays (it is below the next level's need: the curve never decreases); at the cap it clears, as Game.train does.
  if e.level >= P.levelCap(e) then e.xp = 0 end
  return true, { { type = "levelUp", uid = uid, key = e.key, from = q.from, level = q.to, cost = q.cost, levels = q.levels,
    catchUp = q.catchUp } }
end

-- What gold buys a creature once Train has closed at its cap: nil while it can still train, else a list in the order to
-- show it: { kind = "limitBreak", item, count, have, gold, cap, can } while a limit break is left; { kind = "plus", gold,
-- item, can } while a plus point has room; { kind = "evolve", to, gold } when it evolves. For the Train line on Team and
-- the Next line on Home (#81 owns its wording and order).
function G.capSinks(db, uid)
  local e = db.profile.collection[uid]
  if not e or not ns.Creatures[e.key] or e.level < P.levelCap(e) then return nil end
  local p, out = db.profile, {}
  if P.limitBonus(e) < P.LIMIT_MAX then
    local cost = P.limitCost(e)
    out[#out + 1] = { kind = "limitBreak", item = cost.item, count = cost.count, have = (p.items or {})[cost.item] or 0,
      gold = cost.gold, cap = cost.cap, can = G.canLimitBreak(db, uid) and true or false }
  end
  for _, stat in ipairs({ "atk", "hp", "rcv" }) do
    if P.plusCount(e, stat) < P.PLUS_MAX then
      local cost = P.plusCost(e, stat, p)
      out[#out + 1] = { kind = "plus", stat = stat, gold = cost.gold, item = cost.item,
        can = G.canAddPlus(db, uid, stat) and true or false }
      break
    end
  end
  local c = ns.Creatures[e.key]
  if c.evolvesTo then out[#out + 1] = { kind = "evolve", to = c.evolvesTo, gold = c.evolveGold or 0 } end
  return out
end
