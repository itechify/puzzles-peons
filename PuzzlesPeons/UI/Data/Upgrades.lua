local ADDON, ns = ...
local D, P = ns.UI.Data, ns.Progression
local fmt = ns.Util.fmtInt
function D.entryCap(entry) return P.levelCap(entry) end
function D.plusLabel(entry)
  local n = P.plusCount(entry)
  return n > 0 and ("+" .. fmt(n)) or ""
end
-- The Evolve button of a creature with nothing to evolve into (an evolved form, a contract-only recruit).
D.NO_EVOLUTION_TIP = "This creature has no further form. Most others evolve at level " .. fmt(P.EVOLVE_LEVEL or 12) ..
  " with a material of their colour or a boss trophy, plus gold."

-- The five materials in content order (#52): { { key, name, icon, count }, ... }, and whether the player holds any.
function D.materialCounts()
  local p = D.profile()
  local items = p and type(p.items) == "table" and p.items or {}
  local out, any = {}, false
  for _, key in ipairs(ns.MaterialOrder or {}) do
    local n = math.floor(tonumber(items[key]) or 0)
    if n > 0 then any = true end
    out[#out + 1] = { key = key, name = D.itemName(key), icon = D.itemIcon(key), count = n }
  end
  return out, any
end

-- "Materials: Cinder Shard 3, Rime Pearl 0, ..." for a tooltip. nil while the player has never held one (a new
-- player's tooltips stay short).
function D.materialsLine()
  local list, any = D.materialCounts()
  if not any then return nil end
  local parts = {}
  for i, m in ipairs(list) do parts[i] = m.name .. " " .. fmt(m.count) end
  return "Materials: " .. table.concat(parts, ", ")
end

-- The same as icons and numbers on one line, for the Upgrades panel: the material `bright` (an item key) stands out.
function D.materialsIcons(bright)
  local parts = {}
  for i, m in ipairs(D.materialCounts()) do
    local text = "|T" .. m.icon .. ":12:12|t " .. fmt(m.count)
    parts[i] = ns.Theme.Paint(m.key == bright and "goldBright" or "dim", text)
  end
  return table.concat(parts, "   ")
end

local reasons = {
  limitMax = "All 10 extra levels are unlocked.",
  limitLevel = "Reach the current level cap first.",
  plusMax = "This stat already has " .. fmt(P.PLUS_MAX or 99) .. " points.",
  badStat = "Choose HP, ATK or RCV.",
  awokenMax = "Every awakening is unlocked.",
  noItem = "You need an Idol of Awakening. Any won run may drop one.",
}
function D.upgradeReason(why, item)
  if why == "missingMaterial" then return "You need more " .. D.itemName(item) .. "." end
  return reasons[why] or D.reason(why)
end
function D.upgrades(uid)
  local e, p = D.entry(uid), D.profile()
  if not e then return nil end
  local out = {uid=uid, name=D.name(e.key), key=e.key, level=e.level, cap=P.levelCap(e),
    baseCap=P.maxLevel(e.key), plus=D.plusLabel(e), gold=D.gold(), stats=D.stats(e.key, e.level, e), rows={}}
  -- The next point's material (#53): any colour counts, the one held most first; named once for the panel.
  local nextItem = P.plusMaterial and P.plusMaterial(p) or nil
  out.plusItem, out.plusItemName = nextItem, nextItem and D.itemName(nextItem) or nil
  local cost = P.limitCost(e)
  local can,why = ns.Game.canLimitBreak(ns.db,uid)
  out.limit = {can=can,reason=not can and D.upgradeReason(why,cost.item) or nil,
    maxed=P.limitBonus(e)>=P.LIMIT_MAX, cost=cost, to=cost.cap}
  out.item, out.itemName, out.have = cost.item, D.itemName(cost.item), (p.items or {})[cost.item] or 0
  for _, stat in ipairs({"hp","atk","rcv"}) do
    cost = P.plusCost(e,stat,p); can,why = ns.Game.canAddPlus(ns.db,uid,stat)
    -- What the stat reads now and with one more point, on the same scale every screen shows (#53).
    local preview = ns.Util.deepCopy(e)
    preview.plus = type(preview.plus) == "table" and preview.plus or {}
    preview.plus[stat] = (tonumber(preview.plus[stat]) or 0) + 1
    out.rows[#out.rows+1] = {stat=stat,label=string.upper(stat),points=P.plusCount(e,stat),
      now=out.stats[stat], next=D.stats(e.key, e.level, preview)[stat],
      gain=P.PLUS_VALUE[stat],bonus=P.plusCount(e,stat)*P.PLUS_VALUE[stat],cost=cost,max=P.PLUS_MAX or 99,
      -- The material the next point takes: any colour counts, and the one held most goes first.
      costItem=cost.item and D.itemName(cost.item) or nil,
      can=can,reason=not can and D.upgradeReason(why,cost.item) or nil}
  end
  out.awaken = D.awakenRow(e)
  return out
end

-- The Awaken row of the Upgrades panel (#54): { count, total, maxed, nextKey, nextName, nextIcon, nextText, item,
-- itemName, itemIcon, held, can, reason }, or nil with a core that has no unlocks.
function D.awakenRow(e)
  local A = ns.Awoken
  if not (A and ns.Game.canAwaken and e) then return nil end
  local count, total = A.count(e), A.max(e.key)
  local nextKey = A.nextKey(e)
  local a = nextKey and D.awakening and D.awakening(nextKey) or nil
  local can, why = ns.Game.canAwaken(ns.db, e.uid)
  return { count = count, total = total, maxed = count >= total, nextKey = nextKey,
    nextName = a and a.name or nil, nextIcon = a and a.icon or nil, nextText = a and a.text or nil,
    item = A.ITEM, itemName = D.itemName(A.ITEM), itemIcon = D.itemIcon(A.ITEM), held = A.held(D.profile()),
    can = can, reason = (not can) and D.upgradeReason(why) or nil }
end
