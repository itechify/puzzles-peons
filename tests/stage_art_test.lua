local T, ns = ...
-- #60: the stage scenery contract (Content/StageArt.lua). The battle presenter draws each dungeon's layers back to
-- front, tiled across the 400 x 216 stage, scrolled at their speeds; these checks keep the data it reads sound.

local STAGE_W, STAGE_H, FEET = 400, 216, 122

local function pow2(n)
  if type(n) ~= "number" or n < 1 or n ~= math.floor(n) then return false end
  while n > 1 do
    if n % 2 ~= 0 then return false end
    n = n / 2
  end
  return true
end

T.test("stage art: every entry has a dungeon, stage or floor that uses well-formed layers", function()
  T.ok(type(ns.StageArt) == "table", "ns.StageArt exists")
  local used = {}
  for key in pairs(ns.Dungeons) do
    used[key] = true
    for _, stage in ipairs(ns.Stages.list(key)) do
      if stage.art and stage.art.background then used[stage.art.background] = true end
      for _, spec in ipairs(stage.floors or {}) do
        if spec.scenery then used[spec.scenery] = true end
      end
    end
  end
  for key, art in pairs(ns.StageArt) do
    T.ok(used[key], key .. " is in use")
    T.ok(type(art.layers) == "table" and #art.layers >= 1, key .. " has layers")
    for i, L in ipairs(art.layers) do
      local where = key .. " layer " .. i
      T.ok(type(L.tex) == "string" and L.tex:find("^Interface\\AddOns\\PuzzlesPeons\\Media\\Stage\\") ~= nil,
        where .. " texture is in Media\\Stage")
      T.ok(not L.tex:find("%.%a+$"), where .. " texture path has no extension")
      T.ok(pow2(L.width) and pow2(L.height), where .. " is a power-of-two size")
      T.ok(L.width >= STAGE_W, where .. " is at least as wide as the stage")
      T.ok(type(L.y) == "number" and L.y < STAGE_H and L.y + L.height > 0, where .. " overlaps the stage")
      T.ok(type(L.speed) == "number" and L.speed > 0 and L.speed <= 1, where .. " speed in (0, 1]")
    end
  end
end)

T.test("stage art: layers run back to front, the floor moves with the camera under the feet line", function()
  for key, art in pairs(ns.StageArt) do
    local L = art.layers
    for i = 2, #L do T.ok(L[i].speed >= L[i - 1].speed, key .. " layer " .. i .. " is no slower than the one behind") end
    local floor = L[#L]
    T.eq(floor.speed, 1, key .. " floor speed")
    T.ok(floor.y < FEET and floor.y + floor.height >= STAGE_H, key .. " floor spans the feet line to the stage bottom")
    -- Something opaque covers the top of the stage: the first layer starts at the top.
    T.ok(L[1].y <= 0, key .. " back layer starts at the stage top")
  end
end)

T.test("stage art: every dungeon has its far, mid and floor layers", function()
  T.ok(#ns.DungeonOrder >= 7, "seven dungeons")
  for _, key in ipairs(ns.DungeonOrder) do
    local d = ns.StageArt[key]
    T.ok(d ~= nil, key .. " has an entry")
    if d then
      T.eq(#d.layers, 3, key .. ": far, mid and floor")
      for i, part in ipairs({ "far", "mid", "floor" }) do
        local L = d.layers[i]
        T.ok(L ~= nil and L.tex:sub(-#(key .. "_" .. part)) == key .. "_" .. part, key .. " layer " .. i .. " is " .. part)
      end
    end
  end
end)

T.test("stage art: every dungeon puts its floor at the same place, so the feet line needs no tuning", function()
  for _, key in ipairs(ns.DungeonOrder) do
    local L = ns.StageArt[key] and ns.StageArt[key].layers
    if L then
      T.eq(L[1].width .. "x" .. L[1].height .. "@" .. L[1].y, "1024x128@0", key .. " far geometry")
      T.eq(L[2].width .. "x" .. L[2].height .. "@" .. L[2].y, "1024x128@0", key .. " mid geometry")
      T.eq(L[3].width .. "x" .. L[3].height .. "@" .. L[3].y, "512x128@88", key .. " floor geometry")
      T.ok(L[1].speed < L[2].speed and L[2].speed < L[3].speed, key .. " far is slowest, floor fastest")
    end
  end
end)
