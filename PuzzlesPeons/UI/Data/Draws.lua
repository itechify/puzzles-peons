local ADDON, ns = ...
-- ns.UI.Data: what Candles buy. Recruit draws (Core/Draws.lua) for the Recruit screen, and the continue
-- after a defeat (Game.continueRun) for the battle screen.
local UI = ns.UI
local D = UI.Data
local fmtInt = ns.Util.fmtInt

local function draws()
  local Draws = ns.Draws
  if Draws and ns.Economy and ns.db and type(ns.db.profile) == "table" then return Draws end
  return nil
end

function D.drawsOn()
  return draws() ~= nil
end

-- What a pool row says about the player's own copy, and its tooltip line.
local function ownedState(key)
  local p = D.profile()
  local entry = p and ns.Profile.lineEntry(p, key) or nil
  if not entry then return nil, "Not in your collection yet." end
  -- #54: a copy also unlocks the next awakening while one is locked.
  local also = (ns.Awoken and not ns.Awoken.full(entry)) and " It also unlocks an awakening." or ""
  local skill, cap = entry.skill or 0, ns.Progression.skillCap(entry.key)
  if skill < cap then
    return "Owned", "You own it. Another copy raises its skill level (" .. fmtInt(skill) .. " of " .. fmtInt(cap) .. " now)." .. also
  end
  local item = ns.Progression.upgradeMaterial and ns.Progression.upgradeMaterial(entry.key) or nil
  if item and ns.Items and ns.Items[item] then
    return "Owned", "You own it at full skill. Another copy from a draw pays 1 " .. D.itemName(item) .. "." .. also
  end
  return "Owned", "You own it at full skill. Another copy pays " ..
    ns.Util.fmtThousands(ns.Progression.duplicateGold(entry.key)) .. " gold." .. also
end

-- Everything the Recruit screen shows: { price, balance, affordable, button, reason, pity, poolLine,
-- rows = { { key, name, rarity, rate, owned, tip } } }. nil when this core has no draws.
function D.drawInfo()
  local Draws = draws()
  if not Draws then return nil end
  local info = Draws.info(ns.db)
  local Describe = ns.Describe
  local out = { price = info.price, balance = info.balance, affordable = info.affordable,
    button = "Turn: " .. Describe.candles(info.price), pity = Describe.drawPity(info),
    poolLine = Describe.drawPool(info.pool), rows = {}, rates = {},
    lockedLine = Describe.drawLocked and Describe.drawLocked(info.pool.locked) or nil, -- #106: not in the pool yet
    -- #55: the luck dial (tick 0..pityAt-1; the last tick means the next capsule is gold) and the quip's moment.
    count = info.count, tick = info.pity, ticks = info.pityAt }
  for _, r in ipairs(info.pool.rarities or {}) do
    out.rates[#out.rates + 1] = { rarity = r, text = fmtInt(r) .. "-star " .. Describe.drawRate(info.pool.rates[r]) }
  end
  if not info.affordable then
    out.reason = "You need " .. Describe.candles(info.price) .. " and have " .. fmtInt(info.balance) .. "."
  end
  for _, entry in ipairs(info.pool.list) do
    local owned, tip = ownedState(entry.key)
    -- The Book only shows a creature once it was met or owned; the pool names every one, or its odds could
    -- not be shown. The tooltip points at the Book only when the Book has something to show.
    local known = ns.Book and ns.Book.state(D.profile(), entry.key) ~= "unknown"
    out.rows[#out.rows + 1] = { key = entry.key, name = D.name(entry.key), rarity = entry.rarity,
      rate = Describe.drawRate(entry.rate), owned = owned, tip = tip, inBook = known and true or false }
  end
  return out
end

-- The show's view of a draw (#55), from the saved record (Draws.repairReveal's shape): { key, name, rarity, pity,
-- count, tease, duplicate, gold, skill, text, awakenText, uid }. Every text is derived here, so a record saved before
-- a /reload reads the same as the draw did.
local function resultFrom(r)
  local ev = r.recruit or {}
  local out = { key = r.key, name = D.name(r.key), rarity = r.rarity, pity = r.pity == true, count = r.count,
    tease = ns.Draws.teases(r.count, r.rarity), duplicate = ev.duplicate == true, gold = ev.gold, skill = ev.skill,
    uid = ev.uid, material = ev.material, icon = D.icon(r.key) }
  local def = D.def(r.key)
  out.asset = def and def.asset or r.key
  out.text = ns.Describe.recruit(ev)
  -- #54: a duplicate also unlocks an awakening: one short line under the skill's.
  local e = ev.uid and D.entry(ev.uid) or nil
  out.awakenText = ns.Describe.recruitAwaken and
    ns.Describe.recruitAwaken(ev, e and ns.Awoken and ns.Awoken.max(e.key) or nil) or nil
  return out
end

-- Makes one draw. Returns the result for the show (see resultFrom) or nil plus a sentence. The draw is committed
-- when this returns: the show only plays it. In the same call (before any frame is drawn) the result is kept in
-- profile.draws.reveal until the player dismisses the show, so a close, combat or /reload mid-show opens on its
-- last frame and never draws twice.
function D.draw()
  local Draws = draws()
  if not Draws then return nil, D.reason("noCore") end
  local now = D.now()
  local seed = now or (type(time) == "function" and time()) or nil
  local ok, events = Draws.draw(ns.db, D.clock(), seed)
  if ok and D.presentProgress then D.presentProgress(events) end
  if not ok then return nil, D.reason(events) end
  local rec = { recruit = {} }
  for _, ev in ipairs(events) do
    if ev.type == "draw" then
      rec.key, rec.rarity, rec.pity, rec.count = ev.key, ev.rarity, ev.pity and true or nil, ev.count
    elseif ev.type == "recruit" then
      for k, v in pairs(ev) do
        local t = type(v)
        if k ~= "type" and (t == "string" or t == "number" or t == "boolean") then rec.recruit[k] = v end
      end
    end
  end
  local p = D.profile()
  rec = Draws.repairReveal(rec)
  if p and type(p.draws) == "table" then p.draws.reveal = rec end
  if UI.RefreshCurrency then UI.RefreshCurrency() end
  if UI.RefreshNav then UI.RefreshNav() end
  return rec and resultFrom(rec) or nil
end

-- The draw whose show is still waiting to be dismissed (after a close, combat or /reload), or nil.
function D.drawPending()
  local p = draws() and D.profile()
  local d = p and type(p.draws) == "table" and p.draws or nil
  local rec = d and ns.Draws.repairReveal(d.reveal) or nil
  return rec and resultFrom(rec) or nil
end

-- The player dismissed the show: the machine is back.
function D.drawSeen()
  local p = D.profile()
  if p and type(p.draws) == "table" then p.draws.reveal = nil end
end

-- The first visit's hint, "Pull the crank down to draw" (profile.tutorial.hint_crank: UI-owned, like the other
-- one-time hints). Due until dismissed or the first pull.
function D.crankHintDue()
  local p = D.profile()
  if not p or not draws() then return false end
  return not (type(p.tutorial) == "table" and p.tutorial.hint_crank == true)
end

function D.crankHintDone()
  local p = D.profile()
  if not p then return end
  if type(p.tutorial) ~= "table" then p.tutorial = {} end
  p.tutorial.hint_crank = true
end

-- The machine's line under its sign (#55): a moment ("first", "near", "star", "dupe", "broke", "idle", "pull";
-- Content/PrizeQuips.lua) and one of its lines, picked by the draw count so it changes with every pull.
function D.drawQuip(moment)
  local Q = ns.PrizeQuips or {}
  local info = draws() and ns.Draws.info(ns.db) or nil
  local count = info and info.count or 0
  if not moment then
    if info and not info.affordable then moment = "broke"
    elseif info and info.guaranteedIn <= 3 then moment = "near"
    elseif count == 0 then moment = "first"
    else moment = "idle" end
  end
  local list = Q[moment] or Q.idle or {}
  if #list == 0 then return "", moment end
  return list[count % #list + 1], moment
end

------------------------------------------------------------------------ continue after a defeat

-- The offer for a downed run: { price, balance, button, what, cost, swift, left }. nil when the run in
-- progress is not waiting for the answer.
function D.continueOffer()
  local Game, db = ns.Game, ns.db
  if not (Game and Game.continueInfo and db and db.run and db.run.downed) then return nil end
  local info = Game.continueInfo(db)
  local text = ns.Describe.continueOffer(info)
  return { price = info.price, balance = info.balance, affordable = info.affordable and info.left > 0,
    button = "Continue: " .. ns.Describe.candles(info.price),
    what = text.what, cost = text.cost, swift = text.swift, left = text.left,
    warning = D.continueWarning and D.continueWarning(info) or nil }
end

-- Buys the continue. Returns the core's events, or nil plus a sentence.
function D.continueRun()
  local ok, events = D.game("continueRun", D.clock())
  if not ok then return nil, D.reason(events) end
  if UI.RefreshCurrency then UI.RefreshCurrency() end
  return events
end

-- Turns the continue down: the events of the defeat.
function D.giveUp()
  local events = D.game("giveUp")
  return type(events) == "table" and events or {}
end
