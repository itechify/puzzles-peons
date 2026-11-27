local ADDON, ns = ...
local D = ns.UI.Data
local fmt = ns.Util.fmtInt

local copy = {
  murloc = { "Murloc captain", "Win 3 runs with a Murloc leader.", "addon" },
  holy = { "Holy company", "Win a run with a Holy-only team.", "medalRestricted" },
  damage = { "Heavy hitter", "Deal 10,000 damage in one move.", "medalHeroic" },
  clear = { "Report for duty", "Win any run.", "medalCleared" },
  patrol = { "On patrol", "Win 3 runs.", "contract" },
  combo = { "Four of a kind", "Match 4 combos in one move.", "medalSwift" },
  rank = { "Prove your mettle", "Earn S rank in the Proving Grounds.", "medalHeroic" },
}

function D.bounties()
  local now = D.clock()
  if not (ns.db and now) then return {}, "Waiting for the server clock." end
  local board = ns.Bounties.board(ns.db, now)
  if not board then return {}, "Pick a starter squad to see this week's bounties." end
  local rows = {}
  for i, row in ipairs(board.rows) do
    local spec = ns.Bounties.definition(row.id)
    local data = copy[row.id] or copy[spec.kind]
    local title, text, icon
    if data then
      title, text, icon = data[1], data[2], data[3]
    else
      local dungeon = ns.Dungeons[spec.dungeon]
      local medal = dungeon.medals[spec.kind]
      title, icon = dungeon.name, ns.Theme.MEDAL_ICON[spec.kind]
      text = spec.kind == "swift" and ("Swift: Win in " .. fmt(medal.turns) .. " turns or fewer.")
        or ("Restricted: " .. medal.text)
    end
    rows[i] = { title = title, text = text, icon = ns.Theme.Icon(icon), done = row.progress >= spec.need,
      progress = fmt(row.progress) .. " / " .. fmt(spec.need),
      tomes = ns.Tomes and ns.Tomes.isOpen(ns.db.profile) or nil }
  end
  local left = math.max(0, board.ends - now.now)
  local duration = left >= 86400 and (fmt(math.floor(left / 86400)) .. "d " .. fmt(math.floor(left / 3600) % 24) .. "h")
    or left >= 3600 and (fmt(math.floor(left / 3600)) .. "h " .. fmt(math.floor(left / 60) % 60) .. "m")
    or (fmt(math.floor(left / 60)) .. "m")
  return rows, "Weekly reset in " .. duration
end

-- #112: what is left comes first, the closest to done at the top; the earned Feats follow in list order.
local function featBefore(a, b)
  if a.done ~= b.done then return not a.done end
  if a.share ~= b.share then return a.share > b.share end
  return a.order < b.order
end

function D.feats()
  if not ns.db then return {}, "" end
  local rows, earned = {}, 0
  for i, row in ipairs(ns.Feats.list(ns.db)) do
    if row.earned then earned = earned + 1 end
    local need = tonumber(row.need) or 0
    local have = math.min(tonumber(row.progress) or 0, need)
    rows[i] = { title = row.title, text = row.text, done = row.earned and true or false,
      -- #80: the Feats that paid an Idol pay materials of the leader's colour.
      reward = row.candles and "1 Candle" or (fmt(ns.Feats.MATERIALS or 0) .. " materials"),
      progress = fmt(have) .. " / " .. fmt(need),
      share = (row.earned or need <= 0) and 1 or have / need, order = i }
  end
  table.sort(rows, featBefore)
  return rows, fmt(earned) .. " / " .. fmt(#rows) .. " earned"
end

-- Core commits the rewards before this adapter queues any presentation.
function D.presentProgress(events, defer)
  if type(events) ~= "table" then return end
  local poke
  for _, ev in ipairs(events) do
    if ev.type == "feat" then
      local parts = {}
      if ev.candles > 0 then parts[#parts + 1] = ns.Describe.candles(ev.candles) end
      if (ev.idols or 0) > 0 then parts[#parts + 1] = fmt(ev.idols) .. (ev.idols == 1 and " Idol" or " Idols") end
      -- #80: materials of the leader's colour, by name ("Cinder Shard x3").
      local item = ev.item and ns.Items and ns.Items[ev.item]
      if item and (ev.materials or 0) > 0 then parts[#parts + 1] = item.name .. " x" .. fmt(ev.materials) end
      ns.Toasts.AddFeat(ev.title or (fmt(ev.count) .. " Feats earned"), table.concat(parts, "  +  "), not ev.title)
      poke = true
    elseif ev.type == "bounty" then
      poke = true
    end
  end
  if poke and not defer then ns.Toasts.Poke() end
  return poke
end
