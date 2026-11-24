local ADDON, ns = ...
-- Battle screen (#76, Wailing Caverns): Naralex's Awakening and the snake forms.
--   The song: run.status.song (Core: Run.startSong, Game.tickSong). While it lasts the Disciple of Naralex stands at the
--   stage's left edge singing, a chip on the team HP bar counts the turns left, and each move's "song" event says
--   whether it held or faltered. "naralexWakes" is the end: a banner, and the enemies it banishes fall (their
--   enemyDefeated events follow).
--   The snake forms: an enemy with e.form wears its definition's forms[form].asset (BU.enemyAsset, used by Stage.lua),
--   and a "transform" enemy action swaps the model where it stands (BU.transformCue, from Present.enemyAction).
-- Presentation only: every number comes from the event log or db.run.
local BU = ns.BattleUI
local fmtInt = BU.fmtInt
local animK = BU.animK
local S
BU.onState(function(s) S = s end)
local Present = BU.Present

local I = "Interface\\Icons\\"
local SONG_ICON = I .. "Ability_Druid_Dreamstate"

-- The display an enemy wears: its form's when it has taken one, else its own.
function BU.enemyAsset(e)
  local d = e and ns.Enemies and ns.Enemies[e.key]
  if not d then return e and e.key end
  local f = e.form and type(d.forms) == "table" and d.forms[e.form]
  return (f and f.asset) or d.asset or e.key
end

-- The model key a stage slot remembers, so a form change reloads the model.
function BU.enemyModelKey(e)
  return e.key .. (e.form and (":" .. e.form) or "")
end

-- The team HP bar's chip while the song lasts (Team.lua's buff side).
function BU.songChips(st, good)
  local s = type(st) == "table" and st.song
  if type(s) ~= "table" or not tonumber(s.left) then return end
  good[#good + 1] = { SONG_ICON, "Wakes in " .. fmtInt(s.left), fmtInt(s.left) }
end

------------------------------------------------------------------------ the singer

local function singer()
  if S.singer or not S.stage then return S.singer end
  local f = CreateFrame("Frame", nil, S.stage)
  f:SetSize(70, 132)
  f:SetPoint("TOPLEFT", S.stage, "TOPLEFT", 0, -8)
  f:SetFrameLevel(S.stage:GetFrameLevel() + 2)
  -- Facing the enemies across the stage (a client check: PlayerModel facing).
  f.model = ns.Models.Create(f, 70, 108, { portraitSize = 46, camScale = 1.3, facing = 0.55 })
  f.model.frame:SetPoint("TOP", f, "TOP", 0, 0)
  local label = BU.text(f, 11, "OUTLINE")
  label:SetPoint("TOP", f, "TOP", 0, -110)
  label:SetWidth(70)
  label:SetWordWrap(false)
  label:SetTextColor(0.65, 1, 0.75)
  f.label = label
  f:EnableMouse(true)
  f:SetScript("OnEnter", function(self)
    local s = S.vm and S.vm.status and S.vm.status.song
    if not s then return end
    BU.tooltipShow(self, "The Disciple of Naralex", {
      "He sings to wake Naralex. Each move that ends with your HP at half or more brings him a turn closer.",
      { "Naralex wakes in " .. fmtInt(s.left) .. " turn(s), and Mutanus and everything with him are banished.", "good" },
    })
  end)
  f:SetScript("OnLeave", function() BU.tooltipHide() end)
  f:Hide()
  S.singer = f
  return f
end

-- Shows the Disciple while the view model has a song (called with the team HP bar's refresh).
function BU.refreshSinger()
  local s = S and S.vm and S.vm.status and S.vm.status.song
  local f = (s or S.singer) and singer() or nil
  if not f then return end
  if not s then
    f:Hide()
    f.shown = nil
    return
  end
  if not f.shown then
    f.model:SetCreature("disciple_of_naralex")
    f.shown = true
  end
  f.label:SetText("Wakes in " .. fmtInt(s.left))
  f:Show()
end

------------------------------------------------------------------------ presentation

-- One move's song: the count on the chip and the singer, and a word over the HP bar.
function Present.song(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    local vm = S.vm
    if not vm then return end
    vm.status = vm.status or {}
    vm.status.song = { left = ev.left, turns = ev.turns, below = ev.below }
    BU.refreshTeamHp(false)
    if instant then return end
    if ev.faltered then
      BU.hpText("The song falters", { size = 14, r = 1, g = 0.6, b = 0.5, hold = 0.7 })
    elseif (ev.left or 0) > 0 then
      BU.hpText("Naralex wakes in " .. fmtInt(ev.left), { size = 14, r = 0.6, g = 1, b = 0.7, hold = 0.6 })
      if S.singer and S.singer.model then S.singer.model:PlayAnim("SpellCastOmni") end
    end
  end, (ev.faltered and 0.45 or 0.35) * k)
end

-- Naralex wakes: the song ends, a banner, and the enemies fall (the enemyDefeated events that follow).
function Present.naralexWakes(ev, seq)
  local k = animK()
  seq:Add(function(instant)
    local vm = S.vm
    if vm and vm.status then vm.status.song = nil end
    BU.refreshTeamHp(false)
    if instant then return end
    BU.banner("Naralex wakes!", "The Nightmare lets go", 0.55, 1, 0.65, 0.5 + 0.9 * k)
    BU.play("victory")
    for _, i in ipairs(ev.enemies or {}) do
      local x, y = BU.enemyCenter(i)
      BU.burst(x, y, 0.55, 1, 0.65, 220, 0.5)
    end
  end, 0.3 + 0.7 * k)
end

-- A snake form lands: the model turns into the serpent where it stands, with a green flash.
function BU.transformCue(ev, e, slot)
  if not (ev.form and e and slot) then return end
  e.form = ev.form
  if ev.atk then e.atk = ev.atk end
  local d = BU.enemyDef(e.key)
  slot.modelKey = BU.enemyModelKey(e)
  slot.model:SetCreature(BU.enemyAsset(e), d and d.icon)
  if slot.model.Flash then slot.model:Flash(0.4, 1, 0.5) end
  local x, y = BU.enemyCenter(ev.enemy)
  BU.burst(x, y, 0.45, 1, 0.5, 180, 0.4)
  BU.play("convert")
end
