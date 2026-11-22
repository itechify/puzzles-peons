local ADDON, ns = ...
local D, P = ns.UI.Data, ns.Progression
local fmt = ns.Util.fmtInt
function D.entryCap(entry) return P.levelCap(entry) end
function D.plusLabel(entry)
  local n = P.plusCount(entry)
  return n > 0 and ("+" .. fmt(n)) or ""
end
local reasons = {
  limitMax = "All 10 extra levels are unlocked.",
  limitLevel = "Reach the current level cap first.",
  plusMax = "This stat already has 99 points.",
  badStat = "Choose HP, ATK or RCV.",
}
function D.upgradeReason(why, item)
  if why == "missingMaterial" then return "You need more " .. D.itemName(item) .. "." end
  return reasons[why] or D.reason(why)
end
function D.upgrades(uid)
  local e, p = D.entry(uid), D.profile()
  if not e then return nil end
  local out = {uid=uid, name=D.name(e.key), key=e.key, level=e.level, cap=P.levelCap(e),
    baseCap=P.maxLevel(e.key), plus=D.plusLabel(e), gold=D.gold(), stats=P.entryStats(e), rows={}}
  local cost = P.limitCost(e)
  local can,why = ns.Game.canLimitBreak(ns.db,uid)
  out.limit = {can=can,reason=not can and D.upgradeReason(why,cost.item) or nil,
    maxed=P.limitBonus(e)>=P.LIMIT_MAX, cost=cost, to=cost.cap}
  out.itemName, out.have = D.itemName(cost.item), (p.items or {})[cost.item] or 0
  for _, stat in ipairs({"hp","atk","rcv"}) do
    cost = P.plusCost(e,stat); can,why = ns.Game.canAddPlus(ns.db,uid,stat)
    out.rows[#out.rows+1] = {stat=stat,label=string.upper(stat),points=P.plusCount(e,stat),
      gain=P.PLUS_VALUE[stat],bonus=P.plusCount(e,stat)*P.PLUS_VALUE[stat],cost=cost,
      can=can,reason=not can and D.upgradeReason(why,cost.item) or nil}
  end
  return out
end
