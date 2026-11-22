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
