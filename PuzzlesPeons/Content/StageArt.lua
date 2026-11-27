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

-- Every dungeon has the same three layers at the same places (tools/art/make_stage.py), so the feet line and the
-- text zones need no per-dungeon tuning.
ns.StageArt = {
  elwynn = {
    layers = {
      { tex = DIR .. "elwynn_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "elwynn_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "elwynn_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  westfall = {
    layers = {
      { tex = DIR .. "westfall_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "westfall_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "westfall_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  deadmines = {
    layers = {
      { tex = DIR .. "deadmines_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "deadmines_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "deadmines_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  shadowfang = {
    layers = {
      { tex = DIR .. "shadowfang_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "shadowfang_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "shadowfang_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  blackfathom = {
    layers = {
      { tex = DIR .. "blackfathom_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "blackfathom_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "blackfathom_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  gnomeregan = {
    layers = {
      { tex = DIR .. "gnomeregan_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "gnomeregan_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "gnomeregan_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  -- #69: Ragefire Chasm's lava caves and the Stockade's cell block (tools/art/stage/ragefire.py, stockade.py).
  ragefire = {
    layers = {
      { tex = DIR .. "ragefire_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "ragefire_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "ragefire_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  stockade = {
    layers = {
      { tex = DIR .. "stockade_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "stockade_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "stockade_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  -- #76: Wailing Caverns' green cave, its steaming fissure, vines and giant mushrooms (tools/art/stage/wailing_caverns.py).
  wailing_caverns = {
    layers = {
      { tex = DIR .. "wailing_caverns_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "wailing_caverns_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "wailing_caverns_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  -- #70, part B: Raven Hill and the marsh road from Menethil.
  duskwood = {
    layers = {
      { tex = DIR .. "duskwood_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "duskwood_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "duskwood_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  wetlands = {
    layers = {
      { tex = DIR .. "wetlands_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "wetlands_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "wetlands_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
  proving_grounds = {
    layers = {
      { tex = DIR .. "proving_grounds_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. "proving_grounds_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. "proving_grounds_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  },
}

-- #70, part A: the zones' painted stages (tools/art/stage/loch_modan.py, silverpine.py, redridge.py), the same three layers.
ns.StageArt.loch_modan = {
  layers = {
    { tex = DIR .. "loch_modan_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "loch_modan_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "loch_modan_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.silverpine = {
  layers = {
    { tex = DIR .. "silverpine_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "silverpine_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "silverpine_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.redridge = {
  layers = {
    { tex = DIR .. "redridge_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "redridge_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "redridge_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}

-- Daily dungeons (#67): each daily borrows the painted stage its `scenery` names (Content/Dungeons.lua's daily block),
-- for both tiers, so one line there repoints a daily when a dungeon of its own colour is painted.
for _, key in ipairs(ns.DailyOrder or {}) do
  local spec = ns.DailyDungeons and ns.DailyDungeons[key]
  local art = spec and ns.StageArt[spec.scenery]
  if art then
    for _, dk in pairs(spec.tiers or {}) do ns.StageArt[dk] = art end
  end
end

-- #73: the holiday events' painted stages (tools/art/stage/hallows_end.py, winter_veil.py, lunar_festival.py), the same
-- three layers, on each event's dungeon key.
ns.StageArt.event_hallows_end = {
  layers = {
    { tex = DIR .. "hallows_end_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "hallows_end_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "hallows_end_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.event_winter_veil = {
  layers = {
    { tex = DIR .. "winter_veil_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "winter_veil_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "winter_veil_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.event_lunar_festival = {
  layers = {
    { tex = DIR .. "lunar_festival_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "lunar_festival_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "lunar_festival_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}

-- #94: the six more holidays' painted stages (tools/art/stage/love_is_in_the_air.py ... pilgrims_bounty.py), the same three layers.
for _, key in ipairs({ "love_is_in_the_air", "noblegarden", "childrens_week", "midsummer", "brewfest", "pilgrims_bounty" }) do
  ns.StageArt["event_" .. key] = {
    layers = {
      { tex = DIR .. key .. "_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. key .. "_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. key .. "_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  }
end
-- #102: each holiday's Greater tier plays on its Lesser tier's painted stage.
for _, key in ipairs(ns.EventOrder or {}) do
  local spec = ns.EventDefs and ns.EventDefs[key]
  local art = spec and ns.StageArt[spec.dungeon]
  if art and spec.tiers and spec.tiers.greater then ns.StageArt[spec.tiers.greater] = art end
end

-- #77: Durotar, the Barrens and Razorfen Kraul.
ns.StageArt.durotar = {
  layers = {
    { tex = DIR .. "durotar_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "durotar_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "durotar_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.barrens = {
  layers = {
    { tex = DIR .. "barrens_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "barrens_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "barrens_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.razorfen_kraul = {
  layers = {
    { tex = DIR .. "razorfen_kraul_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "razorfen_kraul_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "razorfen_kraul_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
-- #85: the Scarlet Monastery's four wings (tools/art/stage/scarlet_*.py, shared pieces in scarlet_kit.py).
ns.StageArt.scarlet_graveyard = {
  layers = {
    { tex = DIR .. "scarlet_graveyard_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "scarlet_graveyard_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "scarlet_graveyard_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.scarlet_library = {
  layers = {
    { tex = DIR .. "scarlet_library_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "scarlet_library_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "scarlet_library_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.scarlet_armory = {
  layers = {
    { tex = DIR .. "scarlet_armory_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "scarlet_armory_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "scarlet_armory_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.scarlet_cathedral = {
  layers = {
    { tex = DIR .. "scarlet_cathedral_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "scarlet_cathedral_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "scarlet_cathedral_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
-- #86: the Downs' frozen crypt and the Titan vault.
ns.StageArt.razorfen_downs = {
  layers = {
    { tex = DIR .. "razorfen_downs_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "razorfen_downs_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "razorfen_downs_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.uldaman = {
  layers = {
    { tex = DIR .. "uldaman_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "uldaman_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "uldaman_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}

-- #88: the zones for levels 25 to 40 (Content/ZonesC.lua, Content/ZonesD.lua)
ns.StageArt.hillsbrad = {
  layers = {
    { tex = DIR .. "hillsbrad_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "hillsbrad_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "hillsbrad_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.arathi = {
  layers = {
    { tex = DIR .. "arathi_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "arathi_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "arathi_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.stranglethorn = {
  layers = {
    { tex = DIR .. "stranglethorn_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "stranglethorn_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "stranglethorn_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.ashenvale = {
  layers = {
    { tex = DIR .. "ashenvale_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "ashenvale_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "ashenvale_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.stonetalon = {
  layers = {
    { tex = DIR .. "stonetalon_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "stonetalon_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "stonetalon_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
ns.StageArt.thousand_needles = {
  layers = {
    { tex = DIR .. "thousand_needles_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. "thousand_needles_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. "thousand_needles_floor", width = 512, height = 128, y = 88, speed = 1 },
  },
}
-- #91: Zul'Farrak's desert city at sunset and Maraudon's crystal caves (tools/art/stage/zul_farrak.py, maraudon.py).
for _, key in ipairs({ "zul_farrak", "maraudon" }) do
  ns.StageArt[key] = {
    layers = {
      { tex = DIR .. key .. "_far", width = 1024, height = 128, y = 0, speed = 0.25 },
      { tex = DIR .. key .. "_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
      { tex = DIR .. key .. "_floor", width = 512, height = 128, y = 88, speed = 1 },
    },
  }
end

-- #92: the Temple chambers and the districts of Shadowforge City.
for _, key in ipairs({ "sunken_temple", "temple_statues", "temple_blood", "blackrock_depths",
  "depths_ring", "depths_tavern", "depths_lyceum", "depths_throne" }) do
  ns.StageArt[key] = { layers = {
    { tex = DIR .. key .. "_far", width = 1024, height = 128, y = 0, speed = 0.25 },
    { tex = DIR .. key .. "_mid", width = 1024, height = 128, y = 0, speed = 0.6 },
    { tex = DIR .. key .. "_floor", width = 512, height = 128, y = 88, speed = 1 },
  } }
end
