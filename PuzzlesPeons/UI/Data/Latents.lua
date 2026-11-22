local ADDON, ns = ...
-- ns.UI.Data, latent awakenings (#34): one creature's latent slots and the tokens the player holds, ready for the
-- Team detail's slot strip and the latent panel (UI/Screens/TeamLatents.lua). Tolerates a core without latents.
local D = ns.UI.Data
local fmtInt = ns.Util.fmtInt

local REASONS = {
  noToken = "You have no token of that kind.",
  noRoom = "Not enough free latent slots.",
  unknownLatent = "That token does not exist.",
  noLatent = "That slot is empty.",
}
function D.latentReason(why)
  return REASONS[why] or D.reason(why)
end

local function ready()
  return ns.Latent ~= nil and ns.Latents ~= nil and ns.LatentOrder ~= nil
end

-- The panel's fixed shape: the most slots a creature can have and how many kinds of token exist.
function D.latentLimits()
  if not ready() then return 0, 0 end
  return ns.Latent.MAX_SLOTS, #ns.LatentOrder
end

-- One latent's display: { key, name, icon, text, size }.
local function latentInfo(key)
  local d = ns.Latents and ns.Latents[key]
  local name, text = ns.Describe.awakening(key)
  return { key = key, name = name or key, icon = d and d.icon or ns.Theme.Icon("chest"), text = text or "",
    size = ns.Latent.size(key), kind = d and d.kind or "stat", short = d and d.short or (name or key) }
end

-- The creature's slots: { uid, name, slots, used, filled = { {key, name, icon, text, size, index} },
-- tokens = { {key, name, icon, text, size, have, can, reason} }, inRun } or nil.
function D.latents(uid)
  if not ready() then return nil end
  local e = D.entry(uid)
  if not e then return nil end
  local Latent = ns.Latent
  local out = { uid = uid, name = D.name(e.key), slots = Latent.slots(e), used = Latent.used(e), filled = {},
    tokens = {}, inRun = D.run() ~= nil }
  for i, key in ipairs(Latent.list(e)) do
    local it = latentInfo(key)
    it.index = i
    out.filled[#out.filled + 1] = it
  end
  local p = D.profile()
  out.tokenCount = 0
  for _, key in ipairs(ns.LatentOrder) do
    local it = latentInfo(key)
    it.have = Latent.tokens(p, key)
    out.tokenCount = out.tokenCount + it.have
    local can, why = Latent.canAdd(ns.db, uid, key)
    it.can, it.reason = can, (not can) and D.latentReason(why) or nil
    out.tokens[#out.tokens + 1] = it
  end
  return out
end

-- Tooltip for the detail panel's slot strip: title, body.
function D.latentTip(uid)
  local v = D.latents(uid)
  if not v then return nil end
  local body = { "Latent slots: " .. fmtInt(v.used) .. " of " .. fmtInt(v.slots) .. " filled." }
  for _, it in ipairs(v.filled) do
    body[#body + 1] = "|T" .. it.icon .. ":14:14|t " .. ns.Theme.Paint("gold", it.name) .. ": " .. it.text
  end
  if #v.filled == 0 then body[#body + 1] = { "Empty. Latent tokens drop on return trips to a dungeon you have cleared.", "dim" } end
  body[#body + 1] = { "Click to fill or empty the slots.", "dim" }
  return "Latent awakenings", body
end
