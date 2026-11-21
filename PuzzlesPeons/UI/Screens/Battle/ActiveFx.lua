local ADDON, ns = ...
-- Battle screen: the status side of the newer active effects (issues #27 and #28).
--   haste: the other cards' cooldown badges drop, with a "-2" over each card that was charged.
--   addCombos: a "+2 combos" chip on the team HP bar until the move that spends it (the banner then says
--     "+2 from skill"); noSkyfall: a "No skyfall" chip with its turns left.
-- Board changes and rows/columns reuse the conversion animation (PresentFlow.lua). Everything here paints from the
-- view-model, so a skipped presentation and a /reload show the same chips (the final sync rebuilds them).
local BU = ns.BattleUI
local Battle = ns.Screens.battle
local ACTION_ICON = BU.ACTION_ICON
local fmtInt = BU.fmtInt
local S
BU.onState(function(s) S = s end)
local floatText = BU.floatText
local hpCenter = BU.hpCenter
local cardCenter = BU.cardCenter
local animK = BU.animK

-- Chips for the team HP bar (good side).
function BU.activeFxChips(st, good)
  local icons = ns.AssetIds and ns.AssetIds.icons or {}
  local n = tonumber(st.bonusCombos)
  if n and n >= 1 then
    good[#good + 1] = { icons.fireball or ACTION_ICON.enraged, "+" .. fmtInt(n) .. " combos", "+" .. fmtInt(n) }
  end
  local sky = st.noSkyfall
  if type(sky) == "table" and tonumber(sky.turns) then
    good[#good + 1] = { icons.frostNova or ACTION_ICON.wait, "Calm sky " .. fmtInt(sky.turns), fmtInt(sky.turns) }
  end
end

-- The effect records of haste, addCombos and noSkyfall. slotIdx = the user's slot (nil for a supply).
function Battle._presentFxStatus(eff, seq, slotIdx)
  local k = animK()
  seq:Add(function(instant)
    if instant then return end
    local vm = S.vm
    if not vm then return end
    vm.status = vm.status or {}
    if eff.kind == "haste" then
      for slot, cd in pairs(eff.cds or {}) do
        local m = vm.team[slot]
        if m and slot ~= slotIdx then
          local was = m.cd or 0
          m.cd = cd
          BU.refreshCard(slot)
          if cd < was then
            local x, y = cardCenter(slot)
            floatText("-" .. fmtInt(was - cd), x, y - 24, { size = 18, r = 0.6, g = 0.9, b = 1, rise = 18 })
            local c = S.cards[slot]
            if c and c.glow then
              c.glow:SetVertexColor(0.6, 0.9, 1)
              S.tw:Add(0.5 * k, function(p) c.glow:SetAlpha(0.9 * (1 - p)) end, nil, nil, true)
            end
          end
        end
      end
    elseif eff.kind == "addCombos" then
      vm.status.bonusCombos = eff.total
      BU.refreshTeamHp(false)
      local x, y = hpCenter()
      floatText("+" .. fmtInt(eff.n or 0) .. " combos", x, y - 10, { size = 16, r = 1, g = 0.85, b = 0.3 })
    elseif eff.kind == "noSkyfall" then
      vm.status.noSkyfall = { turns = eff.turns }
      BU.refreshTeamHp(false)
      local x, y = hpCenter()
      floatText("Calm sky", x, y - 10, { size = 16, r = 0.7, g = 0.9, b = 1 })
    end
  end, 0.3 * k)
end
