"""Generates the painted parallax stage scenery behind the battle's enemies (issue #60).

Run from the repo root:  python -I tools/art/make_stage.py [name ...]
(names limit the run to those layers, e.g. "deadmines_far", or to a dungeon, e.g. "westfall";
no names = all of them)
Then python -I tools/art/stage_drafts.py <dungeon> makes the tiling checks, and node tools/qa/shots_stage.mjs the shots of
every dungeon in the real battle window (emulator).

Writes PuzzlesPeons/Media/Stage/<dungeon>_<layer>.tga (32-bit uncompressed BGRA, bottom-left origin, power-of-two
sizes: the format make_prize.py writes and the client reads) and a .png twin of each for the browser emulator.
Pillow is the only dependency (helpers in prize_kit.py). The output is deterministic: noise comes from seeded
random.Random objects, and two runs give byte-identical files. No font is needed.

THE STAGE. The battle's enemy stage is 400 x 216 UI px (Battle.lua: CW, STAGE_H), y down from the stage's top.
Enemy models fill y 18..132 of their slot and stand on the FEET LINE at y = 122 (the target ring's centre and the
portrait fallback's bottom). Text sits on the scenery in four zones, so the art keeps them dark and low in
contrast: names (y 3..18), hit numbers (y 20..140), HP bars (y 134..148), intents and chips (y 148..216).

THE LAYERS (back to front). Every layer is 1 texel per UI px and tiles horizontally: its left and right edges
join without a seam. Content/StageArt.lua lists them per dungeon as { tex, width, height, y, speed }:
width x height is one tile's on-screen size (= its texture size), y its top edge in stage px, and speed the
fraction of the camera's travel it scrolls (the floor, where the enemies stand, moves with the camera).

Every dungeon has the same three layers, so the feet line and the text zones need no per-dungeon tuning:
  <key>_far    1024x128   y 0   speed 0.25  opaque: the far wall or sky; its bottom rows hide behind mid.
  <key>_mid    1024x128   y 0   speed 0.6   transparent: props and set pieces on a strip of ground (y ~102+).
  <key>_floor   512x128   y 88  speed 1.0   transparent rows 0..20, then opaque from row 22 (stage 110): the ground
                                          the enemies stand on (feet line at row 34, stage 122) and, from row 58
                                          (stage 146), a darker front band where the intents and chips sit.
Floor 1 shows x 0..400 of each layer at rest, so each dungeon puts its landmark there.

THE DUNGEONS. One module per dungeon in tools/art/stage/ (the shared canvas and helpers are stage/kit.py); each
module's docstring describes its layers:
  deadmines.py        a timbered mine gallery, the Defias ship in a cove through a cave mouth
  elwynn.py           forest at dusk, the Goldshire road, Northshire Abbey in the distance
  westfall.py         golden farmland, windmills, harvest golem fields, a burned farmhouse
  shadowfang.py       castle halls, moonlit windows, worgen banners
  blackfathom.py      a flooded cave, night elf ruins, glowing water
  gnomeregan.py       machinery, pipes, green radiation glow
  proving_grounds.py  an arena with banners and crowds
  ragefire.py         lava caves under Orgrimmar, a lava fall, the Searing Blade's altar (#69)
  stockade.py         Stormwind's prison: barred cells, torches, the stocks and the riot's barricade (#69)
  loch_modan.py       Loch Modan (#70): the loch under the Stonewrought Dam, dwarven hills, trogg and kobold country
  silverpine.py       Silverpine Forest (#70): Shadowfang Keep over foggy pines, Pyrewood's houses and the Dead Field's graves
  redridge.py         Redridge Mountains (#70): red cliffs over Lake Everstill, Lakeshire's bridge, Stonewatch Keep
  hallows_end.py      Hallow's End (#73): Tirisfal under a harvest moon, Brill's roofs, the burning Wickerman, jack-o'-lanterns
  winter_veil.py      Feast of Winter Veil (#73): snowy Alterac peaks, a lit Winter Veil tree, presents, the Greench's cave
  lunar_festival.py   Lunar Festival (#73): Moonglade by night, fireworks over Lake Elune'ara, red lanterns, the elders' shrine
  wailing_caverns.py  Wailing Caverns (#76): a green cave, the steaming fissure, hanging vines, giant mushrooms, the lake
  scarlet_graveyard.py  Scarlet Monastery, Graveyard (#85): Tirisfal fog at night, the monastery's spires, a crypt, graves
  scarlet_library.py    Scarlet Monastery, Library (#85): the stacks, ladders, moonlit windows, lecterns and candles
  scarlet_armory.py     Scarlet Monastery, Armory (#85): weapon racks, sunburst shields, the forge, dummies and armour stands
  scarlet_cathedral.py  Scarlet Monastery, Cathedral (#85): the nave's columns and vaults, the great stained-glass window
  scarlet_kit.py        the four wings' shared palette, sunburst, banners, candles and floors
  hillsbrad.py ... thousand_needles.py   the zones for levels 25 to 40 (#88); each module's docstring describes it
  love_is_in_the_air.py, noblegarden.py, childrens_week.py, midsummer.py, brewfest.py, pilgrims_bounty.py
                      the six holidays of #94 (Content/Events2.lua); each module's docstring describes it

How it tiles: each layer is painted at 2x on a canvas three tiles wide, every element drawn once per tile, and
noise comes from grids repeated per tile, so every blur, bevel and resample sees the wrapped neighbourhood. The
middle tile is cut out last. tools/art/stage_drafts.py measures the seam.
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from stage.kit import save  # noqa: E402

ENDGAME_SCENES = ["sunken_temple", "temple_statues", "temple_blood", "blackrock_depths", "depths_ring",
                  "depths_tavern", "depths_lyceum", "depths_throne"]

DUNGEONS = ["deadmines", "elwynn", "westfall", "shadowfang", "blackfathom", "gnomeregan", "proving_grounds", "ragefire",
            "stockade",
            # #70: the zones (Content/Zones.lua, Content/ZonesB.lua)
            "loch_modan", "silverpine", "redridge", "duskwood", "wetlands",
            # #73: the holiday events (Content/Events.lua)
            "hallows_end", "winter_veil", "lunar_festival",
            # #76: Wailing Caverns (Content/WailingCaverns.lua)
            "wailing_caverns",
            # #77: Kalimdor's zones and Razorfen Kraul
            "durotar", "barrens", "razorfen_kraul",
            # #85: the Scarlet Monastery's four wings
            "scarlet_graveyard", "scarlet_library", "scarlet_armory", "scarlet_cathedral",
            # #86: the Downs' frozen crypt and the Titan vault
            "razorfen_downs", "uldaman",
            # #91: the endgame, Zul'Farrak's desert city and Maraudon's crystal caves
            "zul_farrak", "maraudon",
            # #88: the zones for levels 25 to 40 (Content/ZonesC.lua, Content/ZonesD.lua)
            "hillsbrad", "arathi", "stranglethorn", "ashenvale", "stonetalon", "thousand_needles",
            # #94: six more holiday events (Content/Events2.lua)
            "love_is_in_the_air", "noblegarden", "childrens_week", "midsummer", "brewfest", "pilgrims_bounty"] + ENDGAME_SCENES


def wanted(key, only):
    """A dungeon's module is imported only when the run asks for it (or for everything), so one painter's module can be
    run on its own while another is still being written."""
    return not only or any(n == key or n.startswith(key + "_") for n in only)


def jobs(only=()):
    out = []
    for key in DUNGEONS:
        if wanted(key, only):
            if key in ENDGAME_SCENES:
                painters = importlib.import_module("stage.temple_depths").jobs(key)
            else:
                painters = importlib.import_module("stage." + key).JOBS
            out.extend((key, name, fn) for name, fn in painters)
    return out


def main():
    only = set(sys.argv[1:])
    js = jobs(only)
    known = {name for _, name, _ in js} | set(DUNGEONS)
    unknown = only - known
    if unknown:
        print("unknown layer(s):", " ".join(sorted(unknown)))
        return 1
    for key, name, fn in js:
        if not only or name in only or key in only:
            save(fn(), name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
