local ADDON, ns = ...
-- Painted parallax scenery behind the battle's enemies (#60), one entry per dungeon key. Optional: a dungeon
-- without an entry keeps the plain tinted stage. The art comes from tools/art/make_stage.py, which documents
-- every layer (Media\Stage\<dungeon>_<layer>.tga, with a .png twin for the emulator).
--
-- ns.StageArt[dungeonKey] = { layers = { { tex, width, height, y, speed }, ... } }
--   layers  back to front; draw each one over the last.
--   tex     the texture path (no extension). The texture tiles horizontally: copies placed side by side
--           join without a seam.
--   width, height   one tile's on-screen size in stage px (1 texel per px; power-of-two textures).
--   y       the tile's top edge, in px down from the stage's top (the stage is 400 x 216; its frame is 218 tall,
--           so a layer that must reach the frame's bottom edge can be stretched 2 px or backed by black).
--   speed   the share of the camera's travel the layer scrolls: when the camera moves d px to the right,
--           the layer moves d * speed px to the left. The floor, where the enemies stand, has speed 1.
-- Enemies stand on y = 122 (the feet line). The floor layer covers the stage from y = 110 down; the far and
-- middle layers fill everything above it.

local DIR = "Interface\\AddOns\\PuzzlesPeons\\Media\\Stage\\"

ns.StageArt = {
  deadmines = {
    layers = {
      { tex = DIR .. "deadmines_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "deadmines_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "deadmines_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
}
