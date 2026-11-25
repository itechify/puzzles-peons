"""Maraudon (#91): the caves under Desolace, lit by their crystals, the water fouled by Princess Theradras.
Layer             Size      y    Speed  Contents
maraudon_far     1024x128   0   0.25   opaque: a cavern of dark violet rock in strata, hanging stalactites, the orange
                                       crystal veins of Foulspore Cavern on the left (floor 1's window), the purple crystals
                                       of the Wicked Grotto in the middle, and Earth Song Falls (x 760..860, Theradras's
                                       floor sees far x 600..1000): a waterfall from a high lip into a green, poisoned pool
                                       under a glowing mist.
maraudon_mid     1024x128   0   0.6    transparent: on a strip of wet cave floor (y 104+), clusters of orange and purple
                                       crystals, glowing fungus, thick roots, a twisted ancient tree hung with moss for
                                       Celebras's floor (x 760..1000, floor 4 sees mid x 720..1120), and the great crystals
                                       round Theradras's floor (x 440..780, floor 7 sees mid x 416..816).
maraudon_floor    512x128  88   1.0    transparent rows 0..20 (moss tips), then wet cave stone with pools of green poison
                                       that glow faintly, crystal shards, and a darker front band where the intents sit.
The light comes from the crystals and the poison (cool violet ambient, orange, purple and green pools); bevels from the
upper left.
"""
import math
import random

from PIL import ImageChops

from stage.kit import (Strip, add_light, blur, ground_mask, jagged, light_mult, pebbles, profile_v, put, radial, shade,
                       tinted, to_strip)
from stage.redridge import sky_column, strata

SEED = 9200
LIGHT = (-0.6, -0.8)

ROCK = [(0, (6, 4, 10)), (60, (20, 14, 30)), (128, (44, 32, 58)), (190, (74, 58, 90)), (230, (108, 90, 120)),
        (255, (146, 128, 156))]
ROCK_NEAR = [(0, (4, 3, 7)), (60, (16, 12, 22)), (128, (36, 28, 44)), (190, (62, 50, 70)), (255, (118, 104, 124))]
ORANGE = [(0, (30, 10, 2)), (90, (120, 46, 10)), (128, (180, 80, 20)), (190, (236, 140, 50)), (255, (255, 214, 140))]
PURPLE = [(0, (20, 6, 30)), (90, (80, 26, 120)), (128, (126, 52, 178)), (190, (176, 110, 226)), (255, (236, 200, 255))]
WATER = [(0, (4, 12, 10)), (90, (16, 44, 26)), (128, (30, 76, 40)), (200, (74, 140, 70)), (255, (170, 226, 140))]
BARK = [(0, (6, 4, 4)), (60, (22, 16, 14)), (128, (50, 38, 30)), (190, (80, 64, 48)), (255, (130, 112, 88))]
MOSS = [(0, (4, 8, 4)), (90, (18, 38, 16)), (128, (32, 62, 26)), (200, (66, 110, 48)), (255, (130, 170, 90))]
FUNGUS = [(0, (10, 20, 24)), (128, (40, 120, 120)), (255, (170, 250, 230))]
STONE = [(0, (6, 5, 8)), (60, (22, 18, 26)), (128, (46, 40, 52)), (190, (74, 66, 80)), (255, (128, 118, 132))]

GLOW_ORANGE = (255, 140, 50)
GLOW_PURPLE = (170, 80, 255)
GLOW_POISON = (110, 230, 70)

FALLS_X = 810          # Earth Song Falls in the far layer (floor 7 sees far x 600..1000)


def sx(k):
    return SEED + k


def crystal(st, m, x, base, h, w, lean, rnd, n=4, facet=None):
    """A cluster of n hexagonal crystal spears from one base, the tallest in the middle. `facet` (a mask) takes the lit
    left face of each spear and its edge line, so the spears read as cut stone."""
    tips = []
    for k in range(n):
        off = (k - (n - 1) / 2) * w * 0.55
        hh = h * (1.0 - abs(k - (n - 1) / 2) / n) * rnd.uniform(0.7, 1.05)
        ang = lean + off * 0.025 + rnd.uniform(-0.15, 0.15)
        tx, ty = x + off + math.sin(ang) * hh, base - math.cos(ang) * hh
        ww = w * rnd.uniform(0.32, 0.45)
        nx, ny = math.cos(ang) * ww, math.sin(ang) * ww
        st.poly(m, [(x + off - nx, base + 1), (x + off + nx, base + 1), (tx + nx * 0.8 - math.sin(ang) * ww, ty + ww),
                    (tx, ty), (tx - nx * 0.8 - math.sin(ang) * ww, ty + ww)])
        if facet is not None:
            st.poly(facet, [(x + off - nx, base + 1), (x + off - nx * 0.1, base + 1), (tx, ty),
                            (tx - nx * 0.8 - math.sin(ang) * ww, ty + ww)])
        tips.append((tx, ty))
    return tips


# ---------------------------------------------------------------- far

def far():
    st = Strip(1024, 128)
    st.img = sky_column(st, [(0, (6, 4, 12)), (40, (12, 8, 22)), (90, (18, 14, 30)), (127, (10, 8, 16))])
    texture = (to_strip(st, strata(st.W, st.H, sx(1), amp=18)), st.noise(50, 14, sx(2), amp=0.6), st.grain(sx(3), 8))
    # The back wall, with an opening for the falls.
    wall = st.m()
    rnd = random.Random(sx(4))
    pts = [(0, -4)]
    x = 0
    while x < st.W:
        x += rnd.uniform(18, 40)
        pts.append((min(x, st.W), rnd.uniform(-4, 16)))
    pts[-1] = (st.W, pts[0][1])
    pts += [(st.W, 140), (0, 140)]
    st.poly(wall, pts)
    put(st, wall, ROCK, shade(st, wall, base=86, bev=5, top=-10, bottom=-30, terms=texture, light=LIGHT))
    # A lighter cave behind the falls.
    st.img = add_light(st.img, radial(st, FALLS_X, 70, 70, 50, 30), (40, 70, 50), 0.6)
    # Stalactites.
    stal = st.m()
    for k in range(34):
        x = rnd.uniform(0, st.W)
        ln = rnd.uniform(8, 30)
        w = rnd.uniform(3, 7)
        st.poly(stal, [(x - w, -2), (x + w, -2), (x + rnd.uniform(-1, 1), ln)])
    put(st, stal, ROCK, shade(st, stal, base=104, bev=2.4, top=10, bottom=-30, y0=0, y1=34, terms=texture, light=LIGHT),
        outline=0.6)
    # Depth: shafts of pale light from cracks in the roof, falling across the wall behind the columns.
    shafts = st.m()
    for x, w, lean in ((300, 16, 18), (560, 12, -14), (700, 20, 22)):
        st.poly(shafts, [(x - w / 2, -2), (x + w / 2, -2), (x + w * 1.6 + lean, 104), (x - w * 1.6 + lean, 104)])
    st.img = add_light(st.img, ImageChops.multiply(blur(shafts, 10), profile_v(st.size, 0, 2 * 104, lambda u: 255 * (1 - u))),
                       (120, 110, 170), 0.22)
    # Big crystal veins grown into the wall: orange in Foulspore's half, purple in the Grotto's.
    rnd = random.Random(sx(12))
    vein_o, vein_p, lit_vo, lit_vp = st.m(), st.m(), st.m(), st.m()
    for x, y, h, col in ((110, 70, 40, "o"), (420, 64, 46, "p"), (600, 72, 34, "p"), (970, 66, 38, "p")):
        crystal(st, vein_o if col == "o" else vein_p, x, y, h, 10, rnd.uniform(-0.6, 0.6), rnd, n=5,
                facet=lit_vo if col == "o" else lit_vp)
    put(st, vein_o, ORANGE, shade(st, vein_o, base=80, bev=2, light=LIGHT), outline=0.5)
    put(st, lit_vo, ORANGE, shade(st, lit_vo, base=118, bev=1, light=LIGHT))
    put(st, vein_p, PURPLE, shade(st, vein_p, base=78, bev=2, light=LIGHT), outline=0.5)
    put(st, lit_vp, PURPLE, shade(st, lit_vp, base=114, bev=1, light=LIGHT))
    for x, y, col in ((110, 52, GLOW_ORANGE), (420, 44, GLOW_PURPLE), (600, 58, GLOW_PURPLE), (970, 50, GLOW_PURPLE)):
        st.img = add_light(st.img, radial(st, x, y, 40, 34, 20), col, 0.16)
    # Great rock columns where stalactite met stalagmite: a nearer plane, darker, with lit rims.
    cols = st.m()
    for x, w in ((230, 18), (500, 24), (890, 20)):
        pts = jagged(random.Random(sx(13) + x), [(x - w, -4), (x - w * 0.55, 30), (x - w * 0.45, 60), (x - w * 0.8, 102),
                                                  (x + w * 0.8, 102), (x + w * 0.5, 60), (x + w * 0.6, 30), (x + w, -4)],
                     rounds=3, amp=2.5)
        st.poly(cols, pts)
    put(st, cols, ROCK_NEAR, shade(st, cols, base=86, bev=4, top=-6, bottom=-20, terms=texture, light=LIGHT), outline=0.8)
    # The falls: a lip of rock high up, a ribbon of water, the pool and its mist.
    lip, falls, pool = st.m(), st.m(), st.m()
    st.poly(lip, jagged(random.Random(sx(5)), [(FALLS_X - 70, 34), (FALLS_X - 50, 22), (FALLS_X - 20, 16), (FALLS_X + 24, 18),
                                               (FALLS_X + 56, 24), (FALLS_X + 74, 36), (FALLS_X + 60, 42), (FALLS_X + 20, 38),
                                               (FALLS_X - 20, 38), (FALLS_X - 56, 44)], rounds=4, amp=4))
    # Two ribbons of water, wider as they fall, streaked along their length, with gaps of dark rock showing through.
    for cx, w0, w1 in ((FALLS_X - 10, 9, 14), (FALLS_X + 13, 6, 10)):
        st.poly(falls, [(cx - w0, 36), (cx + w0, 36), (cx + w1, 104), (cx - w1, 104)])
    st.ellipse(pool, FALLS_X, 104, 80, 9)
    streak = st.noise(260, 3, sx(6), octaves=3, amp=1.6)
    gaps = streak.point(lambda v: 255 if v > 100 else int(v * 2.5))
    falls = ImageChops.multiply(falls, gaps)
    put(st, falls, WATER, shade(st, falls, base=118, bev=1.0, top=24, bottom=-20, y0=36, y1=104,
                                terms=((streak, 0.8), st.grain(sx(7), 14)), light=LIGHT))
    foam = radial(st, FALLS_X, 102, 34, 5, 3)
    put(st, pool, WATER, shade(st, pool, base=100, bev=2, terms=(st.noise(40, 4, sx(8), amp=0.8),), light=LIGHT))
    st.img = add_light(st.img, foam, (150, 220, 140), 0.5)
    put(st, lip, ROCK, shade(st, lip, base=110, bev=3, terms=texture, light=LIGHT), outline=0.8)
    # Crystal veins: orange on the left (Foulspore), purple in the middle (the Wicked Grotto).
    rnd = random.Random(sx(9))
    orange, purple, lit_o, lit_p = st.m(), st.m(), st.m(), st.m()
    for x, h in ((60, 30), (150, 22), (240, 34), (340, 18)):
        crystal(st, orange, x, 100, h, 8, rnd.uniform(-0.3, 0.3), rnd, n=3, facet=lit_o)
    for x, h in ((440, 26), (530, 36), (640, 24), (920, 30), (990, 20)):
        crystal(st, purple, x, 100, h, 8, rnd.uniform(-0.3, 0.3), rnd, n=3, facet=lit_p)
    put(st, orange, ORANGE, shade(st, orange, base=92, bev=2.2, light=LIGHT), outline=0.5)
    put(st, lit_o, ORANGE, shade(st, lit_o, base=134, bev=1, light=LIGHT))
    put(st, purple, PURPLE, shade(st, purple, base=90, bev=2.2, light=LIGHT), outline=0.5)
    put(st, lit_p, PURPLE, shade(st, lit_p, base=130, bev=1, light=LIGHT))
    # The ground of the cavern in front.
    ground = st.m()
    st.poly(ground, jagged(random.Random(sx(10)), [(0, 100), (256, 97), (512, 102), (768, 98), (1024, 100), (1024, 140), (0, 140)],
                           rounds=3, amp=2))
    put(st, ground, ROCK_NEAR, shade(st, ground, base=92, bev=2, bottom=-30, y0=96, terms=texture, light=LIGHT))
    # The lights: crystal glows, the poisoned pool and mist.
    for x in (60, 150, 240, 340):
        st.img = add_light(st.img, radial(st, x, 88, 44, 26, 18), GLOW_ORANGE, 0.22)
    for x in (440, 530, 640, 920, 990):
        st.img = add_light(st.img, radial(st, x, 86, 44, 26, 18), GLOW_PURPLE, 0.2)
    mist = ImageChops.multiply(radial(st, FALLS_X, 96, 110, 24, 16), st.noise(30, 6, sx(11), amp=1.0))
    st.img = add_light(st.img, mist, GLOW_POISON, 0.45)
    st.img = light_mult(st.img, sky_column(st, [(0, (170, 160, 190)), (127, (150, 140, 160))]).convert("RGB"))
    return st.finish(False)


# ---------------------------------------------------------------- mid

def tree(st, m, rnd, x, base):
    """A twisted ancient tree, its trunk split and bent, its roots spread and moss hanging from the boughs."""
    for k in range(3):
        sw = (k - 1) * 9
        pts = []
        for j in range(12):
            u = j / 11
            pts.append((x + sw * u + math.sin(u * 5 + k) * 6, base - 86 * u))
        for j, (a, b) in enumerate(zip(pts, pts[1:])):
            st.line(m["bark"], [a, b], 10 - j * 0.6)
    for ang in (-2.6, -2.1, -1.0, -0.5):
        ln = rnd.uniform(30, 48)
        ex, ey = x + math.cos(ang) * ln, base - 70 + math.sin(ang) * ln * 0.6
        st.line(m["bark"], [(x, base - 66), ((x + ex) / 2, (base - 66 + ey) / 2 - 6), (ex, ey)], 3.6)
        for k in range(4):
            mx = x + (ex - x) * (0.4 + 0.15 * k)
            my = base - 66 + (ey - base + 66) * (0.4 + 0.15 * k)
            st.line(m["moss"], [(mx, my), (mx + rnd.uniform(-1, 1), my + rnd.uniform(8, 18))], 1.0)
    for sgn in (-1, 1):
        for k in range(3):
            st.line(m["bark"], [(x, base - 4), (x + sgn * (10 + 8 * k), base - 1), (x + sgn * (20 + 12 * k), base + 1)], 2.2)


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, sx(20), 106, 2.6)
    texture = (st.noise(60, 18, sx(21), amp=0.6), st.grain(sx(22), 10))
    put(st, bank, STONE, shade(st, bank, base=104, bev=2.6, top=6, bottom=-30, y0=104, terms=texture, light=LIGHT))
    rnd = random.Random(sx(23))
    orange, purple, roots, fungus = st.m(), st.m(), st.m(), st.m()
    lit_o, lit_p = st.m(), st.m()
    glows = []
    # Orange crystals for Foulspore (floors 1 and 2) and purple further in.
    for x, h, w in ((40, 46, 12), (180, 34, 10), (300, 52, 13)):
        crystal(st, orange, x, 108, h, w, rnd.uniform(-0.35, 0.35), rnd, facet=lit_o)
        glows.append((x, 108 - h * 0.5, GLOW_ORANGE))
    for x, h, w in ((380, 38, 10), (640, 30, 9), (1000, 40, 11)):
        crystal(st, purple, x, 108, h, w, rnd.uniform(-0.35, 0.35), rnd, facet=lit_p)
        glows.append((x, 108 - h * 0.5, GLOW_PURPLE))
    # Theradras's great crystals (floor 7, mid x 416..816): two tall clusters framing the stage.
    for x, h, w, col in ((450, 86, 18, "orange"), (770, 80, 17, "purple")):
        crystal(st, orange if col == "orange" else purple, x, 108, h, w, -0.15 if x < 600 else 0.15, rnd, n=5,
                facet=lit_o if col == "orange" else lit_p)
        glows.append((x, 70, GLOW_ORANGE if col == "orange" else GLOW_PURPLE))
    # Roots crossing the bank, and glowing fungus.
    for k in range(18):
        x = rnd.uniform(0, st.W)
        st.line(roots, [(x, 104), (x + rnd.uniform(6, 14), 107), (x + rnd.uniform(16, 30), 110)], rnd.uniform(1.2, 2.2))
    for k in range(26):
        x = rnd.uniform(0, st.W)
        h = rnd.uniform(3, 8)
        st.rect(fungus, x - 0.5, 108 - h, x + 0.5, 108)
        st.ellipse(fungus, x, 108 - h, rnd.uniform(2, 4), 1.4)
    tm = {"bark": st.m(), "moss": st.m()}
    tree(st, tm, rnd, 880, 108)
    put(st, roots, BARK, shade(st, roots, base=96, bev=1.0, light=LIGHT), outline=0.4)
    put(st, tm["bark"], BARK, shade(st, tm["bark"], base=104, bev=2.0, terms=(st.noise(90, 30, sx(24), amp=0.6),),
                                    light=LIGHT), outline=0.6)
    put(st, tm["moss"], MOSS, shade(st, tm["moss"], base=110, bev=0.5))
    grad = profile_v(st.size, 2 * 20, 2 * 108, lambda u: 150 - 60 * u)
    put(st, orange, ORANGE, shade(st, orange, base=96, bev=2.6, terms=((grad, 0.5),), light=LIGHT), outline=0.6)
    put(st, lit_o, ORANGE, shade(st, lit_o, base=150, bev=1.2, terms=((grad, 0.5),), light=LIGHT))
    put(st, purple, PURPLE, shade(st, purple, base=92, bev=2.6, terms=((grad, 0.5),), light=LIGHT), outline=0.6)
    put(st, lit_p, PURPLE, shade(st, lit_p, base=146, bev=1.2, terms=((grad, 0.5),), light=LIGHT))
    put(st, fungus, FUNGUS, shade(st, fungus, base=140, bev=0.6))
    st.img = light_mult(st.img, sky_column(st, [(0, (150, 140, 170)), (127, (130, 120, 146))]).convert("RGB"))
    # The lights after the dim: the crystals glow, the fungus and the cursed tree's sickly green.
    for x, y, col in glows:
        st.img = add_light(st.img, radial(st, x, y, 30, 34, 16), col, 0.2)
    st.img = add_light(st.img, blur(fungus, 3), (80, 220, 200), 0.35)
    st.img = add_light(st.img, radial(st, 880, 70, 50, 40, 24), GLOW_POISON, 0.16)
    return st.finish()


# ---------------------------------------------------------------- floor

def floor():
    st = Strip(512, 128)
    ground = ground_mask(st, sx(40), 22, 1.8)
    texture = (st.noise(46, 12, sx(41), amp=0.6), st.grain(sx(42), 10))
    put(st, ground, STONE, shade(st, ground, base=110, bev=2.4, top=8, bottom=-50, y0=22, terms=texture, light=LIGHT))
    # Pools of fouled water, and shards of crystal.
    rnd = random.Random(sx(43))
    pools, shards = st.m(), st.m()
    for x, y, rx, ry in ((70, 44, 30, 5), (230, 38, 22, 4), (360, 50, 38, 6), (470, 41, 18, 3.5)):
        st.ellipse(pools, x, y, rx, ry)
    for k in range(16):
        x = rnd.uniform(10, 502)  # off the tile's edge, so the seam score reads the floor and not a shard
        y = rnd.uniform(28, 56)
        st.poly(shards, [(x - 1.6, y), (x + 1.6, y), (x + rnd.uniform(-1, 1), y - rnd.uniform(3, 7))])
    put(st, pools, WATER, shade(st, pools, base=110, bev=1.4, terms=(st.noise(60, 8, sx(44), amp=0.8),), light=LIGHT))
    put(st, shards, PURPLE, shade(st, shards, base=120, bev=0.8, light=LIGHT))
    front = ground_mask(st, sx(45), 58, 2)
    put(st, front, STONE, shade(st, front, base=70, bev=1.6, bottom=-40, y0=58, terms=texture, light=LIGHT))
    grit = pebbles(st, sx(46), 60, 24, 125, 0.4, 1.8)
    put(st, grit, STONE, shade(st, grit, base=96, bev=1.0, bottom=-20, y0=24, terms=texture, light=LIGHT))
    st.img = light_mult(st.img, sky_column(st, [(0, (150, 140, 160)), (34, (128, 120, 140)), (58, (80, 74, 90)),
                                                (127, (52, 48, 60))]).convert("RGB"))
    st.img = add_light(st.img, blur(pools, 4), GLOW_POISON, 0.22)
    return st.finish()


JOBS = [("maraudon_far", far), ("maraudon_mid", mid), ("maraudon_floor", floor)]
