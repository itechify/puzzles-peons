"""Zul'Farrak (#91): the Sandfury trolls' city in the Tanaris desert at sunset.
Layer               Size      y    Speed  Contents
zul_farrak_far     1024x128   0   0.25   opaque: a hot sunset (deep violet above, amber and rose at the horizon, a low sun
                                         behind the great pyramid), two rows of dunes, the city's crenellated sandstone wall
                                         with tusked mask plaques, palms, a small ziggurat in floor 1's window (x 90..270),
                                         and the great stepped pyramid (x 480..720, the stairs floor's window): six tiers,
                                         a stair up its face, a shrine on top with two braziers lit.
zul_farrak_mid     1024x128   0   0.6    transparent: on a strip of drifted sand (y 104+), carved tiki poles with tusked
                                         masks, Gurubashi braziers, the graveyard's burial mounds and leaning headstones
                                         (floor 3, x 480..880), the sacred pool's gong on its frame beside the water (floor 4,
                                         x 720..1024), and the foot of the pyramid stairs with Sergeant Bly's open cages
                                         (floor 5, x 960..1024 and 0..336).
zul_farrak_floor    512x128  88   1.0    transparent rows 0..20 (blown sand), then the processional way: worn sandstone flags
                                         half under drifts, sand ripples, scattered bones, and a darker front band of deep
                                         sand where the intents sit.
The light is low and warm from the right (the sun is setting behind the pyramid), shadows violet. Braziers give the
orange pools.
"""
import math
import random

from stage.kit import (BRASS, Strip, add_light, add_signed, blur, ground_mask, jagged, light_mult, pebbles, profile_v,
                       put, radial, shade, smoothstep, tinted, to_strip)
from stage.redridge import sky_column, strata
from stage.stranglethorn import brazier, palm

SEED = 9100
LIGHT = (0.7, -0.7)            # the sun, low on the right

SAND = [(0, (12, 8, 8)), (60, (54, 36, 28)), (128, (128, 92, 60)), (180, (176, 132, 86)), (230, (214, 172, 116)),
        (255, (240, 206, 152))]
SANDSTONE = [(0, (14, 9, 9)), (60, (52, 34, 28)), (128, (112, 78, 54)), (190, (164, 120, 80)), (230, (204, 160, 108)),
             (255, (232, 198, 142))]
DUNE_FAR = [(0, (40, 26, 40)), (128, (120, 76, 70)), (200, (176, 116, 84)), (255, (220, 158, 106))]
DUNE_NEAR = [(0, (30, 18, 26)), (128, (98, 62, 52)), (200, (150, 100, 70)), (255, (196, 140, 92))]
PYRAMID = [(0, (20, 12, 16)), (70, (64, 40, 38)), (128, (118, 80, 58)), (190, (168, 120, 80)), (230, (206, 156, 104)),
           (255, (236, 194, 136))]
WOOD = [(0, (10, 6, 4)), (60, (36, 22, 12)), (128, (74, 48, 26)), (190, (112, 76, 44)), (255, (162, 120, 78))]
PALM = [(0, (8, 6, 4)), (60, (30, 22, 14)), (128, (64, 48, 30)), (180, (94, 72, 46)), (255, (150, 120, 84))]
FROND = [(0, (4, 8, 4)), (60, (14, 26, 12)), (128, (34, 56, 24)), (190, (60, 88, 38)), (255, (104, 128, 64))]
BONE = [(0, (24, 20, 18)), (128, (126, 112, 92)), (220, (204, 190, 160)), (255, (232, 220, 190))]
WATER = [(0, (4, 14, 22)), (128, (22, 70, 86)), (200, (52, 120, 128)), (255, (120, 190, 184))]
MASK = [(0, (20, 8, 6)), (90, (70, 30, 20)), (128, (118, 50, 30)), (200, (176, 88, 50)), (255, (220, 140, 90))]
TUSK = [(0, (40, 36, 30)), (128, (176, 166, 140)), (255, (240, 232, 210))]

SUN = (255, 170, 90)
FIRE = (255, 150, 56)

PYR_X = 600            # the great pyramid (the stairs floor sees far x 400..800)
ZIG_X = 180            # the small ziggurat (floor 1 sees far x 0..400)


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- far

SKY = [(0, (10, 7, 22)), (18, (22, 13, 36)), (36, (44, 22, 44)), (54, (84, 38, 46)), (68, (132, 66, 52)),
       (80, (156, 88, 60)), (96, (120, 70, 54)), (127, (60, 36, 36))]


def dunes(st, seed, y0, amp, waves):
    """A dune line: a few long smooth swells per tile (whole waves, so the tile repeats), filled to the bottom."""
    rnd = random.Random(seed)
    parts = [(rnd.uniform(0.4, 1.0) * amp, k, rnd.uniform(0, math.tau)) for k in waves]
    pts = []
    for i in range(0, st.W + 1, 4):
        u = i / st.W
        y = y0 - sum(a * (0.5 + 0.5 * math.sin(math.tau * k * u + ph)) ** 1.6 for a, k, ph in parts)
        pts.append((i, y))
    pts += [(st.W, 140), (0, 140)]
    return st.poly(st.m(), pts)


def step_pyramid(st, body, lit, stair, dark, x, base, tiers, w0, w1, th):
    """A stepped pyramid: `tiers` courses from width w0 at the base to w1 at the top, each `th` tall, the sunlit
    right side of each course in `lit`, a stair up the middle and shadowed recesses under each ledge."""
    for k in range(tiers):
        w = w0 + (w1 - w0) * k / max(1, tiers - 1)
        y1 = base - k * th
        st.rect(body, x - w / 2, y1 - th, x + w / 2, y1 + 1)
        st.poly(lit, [(x + w * 0.18, y1 - th), (x + w / 2, y1 - th), (x + w / 2, y1 + 1), (x + w * 0.18, y1 + 1)])
        st.rect(dark, x - w / 2, y1 - 1.4, x + w / 2, y1 + 0.2)
    top = base - tiers * th
    sw0, sw1 = w0 * 0.16, w1 * 0.3
    st.poly(stair, [(x - sw0 / 2, base + 1), (x + sw0 / 2, base + 1), (x + sw1 / 2, top), (x - sw1 / 2, top)])
    return top


def far():
    st = Strip(1024, 128)
    st.img = sky_column(st, SKY)
    # The low sun behind the great pyramid, a wide hot haze and a few long thin clouds lit from below.
    st.img = add_light(st.img, radial(st, PYR_X + 30, 70, 230, 34, 46), SUN, 0.42)
    st.img = add_light(st.img, radial(st, PYR_X + 30, 64, 22, 22, 6), (255, 228, 170), 0.9)
    cl = st.noise(10, 5, sx(1), octaves=3, amp=1.0)
    band = profile_v(st.size, 12 * 2, 50 * 2, lambda u: 255 * math.sin(math.pi * u) ** 1.2)
    clouds = blur(tinted_l(cl, band), 2)
    st.img.alpha_composite(tinted(clouds, (120, 56, 70), 0.5))
    st.img = add_light(st.img, clouds, (255, 140, 90), 0.25)
    # Dunes, far then near.
    d1 = dunes(st, sx(2), 92, 16, (1, 2, 5))
    put(st, d1, DUNE_FAR, shade(st, d1, base=132, bev=6, top=10, bottom=-26, y0=60, terms=(st.noise(40, 6, sx(3), amp=0.4),),
                                light=LIGHT))
    d2 = dunes(st, sx(4), 102, 10, (2, 3, 7))
    put(st, d2, DUNE_NEAR, shade(st, d2, base=122, bev=5, top=6, bottom=-30, y0=80, terms=(st.noise(60, 8, sx(5), amp=0.4),),
                                 light=LIGHT))
    texture = (to_strip(st, strata(st.W, st.H, sx(6), amp=14)), st.noise(70, 14, sx(7), amp=0.5), st.grain(sx(8), 8))
    # The great pyramid and the small ziggurat.
    body, lit, stair, dark = st.m(), st.m(), st.m(), st.m()
    top = step_pyramid(st, body, lit, stair, dark, PYR_X, 104, 6, 236, 70, 11)
    shrine_y = top
    st.rect(body, PYR_X - 22, shrine_y - 14, PYR_X + 22, shrine_y + 1)
    st.poly(body, [(PYR_X - 26, shrine_y - 14), (PYR_X + 26, shrine_y - 14), (PYR_X + 20, shrine_y - 19),
                   (PYR_X - 20, shrine_y - 19)])
    st.rect(dark, PYR_X - 7, shrine_y - 11, PYR_X + 7, shrine_y + 1)
    ztop = step_pyramid(st, body, lit, stair, dark, ZIG_X, 100, 4, 150, 64, 9)
    st.rect(dark, ZIG_X - 5, ztop + 1, ZIG_X + 5, ztop + 9)
    put(st, body, PYRAMID, shade(st, body, base=112, bev=2.6, top=-8, bottom=-18, terms=texture, light=LIGHT), outline=0.8)
    put(st, lit, PYRAMID, shade(st, lit, base=150, bev=0, terms=texture))
    put(st, stair, SANDSTONE, shade(st, stair, base=138, bev=1.6, terms=texture, light=LIGHT))
    steps = st.m()
    for k in range(34):
        yy = 103 - k * 66 / 34
        half = (236 * 0.16 + (70 * 0.3 - 236 * 0.16) * k / 34) / 2
        st.line(steps, [(PYR_X - half, yy), (PYR_X + half, yy)], 0.45)
    put(st, steps, SANDSTONE, shade(st, steps, base=72, bev=0))
    put(st, dark, PYRAMID, shade(st, dark, base=58, bev=0))
    # Two braziers lit on the shrine's roof.
    for bx in (PYR_X - 20, PYR_X + 20):
        fire = st.m()
        st.poly(fire, [(bx - 2.4, shrine_y - 19), (bx, shrine_y - 26), (bx + 2.4, shrine_y - 19)])
        st.img = add_light(st.img, blur(fire, 2), FIRE, 0.9)
        st.img = add_light(st.img, radial(st, bx, shrine_y - 21, 16, 12, 8), FIRE, 0.3)
    # The city wall: crenellated sandstone with tusked mask plaques, broken where the pyramid and ziggurat stand.
    wall, cren, plaque = st.m(), st.m(), st.m()
    for x0, x1 in ((-20, ZIG_X - 84), (ZIG_X + 84, PYR_X - 128), (PYR_X + 128, 1044)):
        st.rect(wall, x0, 96, x1, 112)
        x = x0 + 2
        while x < x1 - 6:
            st.rect(cren, x, 91, x + 6, 96.5)
            x += 11
        for px in range(int(x0) + 30, int(x1) - 20, 64):
            st.ellipse(plaque, px, 102, 4.5, 4)
    put(st, wall, SANDSTONE, shade(st, wall, base=104, bev=1.8, top=-6, bottom=-22, y0=90, terms=texture, light=LIGHT),
        outline=0.6)
    put(st, cren, SANDSTONE, shade(st, cren, base=118, bev=1.4, terms=texture, light=LIGHT), outline=0.5)
    put(st, plaque, MASK, shade(st, plaque, base=116, bev=1.6, light=LIGHT))
    # Palms against the sky.
    rnd = random.Random(sx(9))
    trunk, fronds = st.m(), st.m()
    for x, h, bend in ((40, 46, 8), (300, 40, -6), (372, 34, 5), (850, 44, -9), (930, 38, 7)):
        palm(st, trunk, fronds, rnd, x, 100, h, bend, 16)
    put(st, trunk, PALM, shade(st, trunk, base=96, bev=1.0, light=LIGHT))
    put(st, fronds, FROND, shade(st, fronds, base=104, bev=0.8, terms=(st.noise(90, 20, sx(10), amp=0.5),), light=LIGHT))
    # The warm haze low over everything.
    st.img = add_light(st.img, profile_v(st.size, 70 * 2, 110 * 2, lambda u: 255 * math.sin(math.pi * u)), (90, 44, 30), 0.2)
    # Late dusk: the whole far scene dims under the text rows; the shrine's fires and the sun stay warm.
    st.img = light_mult(st.img, sky_column(st, [(0, (150, 140, 170)), (60, (150, 132, 140)), (127, (120, 104, 110))]).convert("RGB"))
    return st.finish(False)


def tinted_l(n, band):
    """Cloud mask: the noise's bright parts inside the band."""
    from PIL import ImageChops
    m = n.point(lambda v: int(max(0, min(255, (v - 140) * 4))))
    return ImageChops.multiply(m, band)


# ---------------------------------------------------------------- mid

def tiki(st, m, x, base, h):
    """A carved tiki pole: a squared post, three stacked tusked masks, a flat cap."""
    st.rect(m["post"], x - 4.2, base - h, x + 4.2, base + 1)
    st.rect(m["post"], x - 6, base - h - 3, x + 6, base - h)
    for k in range(3):
        y = base - h + 5 + k * (h - 8) / 3
        st.poly(m["mask"], [(x - 5.6, y), (x + 5.6, y), (x + 5, y + 7), (x + 2.4, y + 10), (x - 2.4, y + 10), (x - 5, y + 7)])
        st.rect(m["dark"], x - 3.8, y + 2.2, x - 1.2, y + 3.8)
        st.rect(m["dark"], x + 1.2, y + 2.2, x + 3.8, y + 3.8)
        st.rect(m["dark"], x - 2.2, y + 6.8, x + 2.2, y + 8.0)
        for sgn in (-1, 1):
            st.line(m["tusk"], [(x + sgn * 1.8, y + 7.6), (x + sgn * 4.4, y + 6.8), (x + sgn * 5.2, y + 4)], 0.6)


def cage(st, m, x, base, w, h, open_side):
    """One of Sergeant Bly's wooden cages, its door hanging open."""
    st.rect(m["frame"], x - w / 2, base - h, x + w / 2, base - h + 2)
    st.rect(m["frame"], x - w / 2, base - 2, x + w / 2, base + 1)
    for k in range(6):
        bx = x - w / 2 + 1 + k * (w - 2) / 5
        if open_side and k == 5:
            continue
        st.rect(m["bars"], bx - 0.6, base - h + 2, bx + 0.6, base - 2)
    if open_side:
        dx = x + w / 2
        st.poly(m["bars"], [(dx, base - h + 2), (dx + w * 0.5, base - h + 5), (dx + w * 0.5, base - 1), (dx, base - 2)])
        st.poly(m["hole"], [(dx + 1, base - h + 4), (dx + w * 0.5 - 1, base - h + 6.5), (dx + w * 0.5 - 1, base - 3),
                            (dx + 1, base - 3.5)])


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, sx(20), 106, 2.4)
    texture = (st.noise(70, 18, sx(21), amp=0.55), st.grain(sx(22), 10))
    put(st, bank, SAND, shade(st, bank, base=118, bev=2.6, top=6, bottom=-24, y0=104, terms=texture, light=LIGHT))
    stone_tex = (to_strip(st, strata(st.W, st.H, sx(23), amp=12)), st.noise(60, 16, sx(24), amp=0.5), st.grain(sx(25), 8))
    # The foot of the pyramid stairs (the stairs floor: x 960..1024 and 0..336): broad steps climbing to the right.
    steps, risers = st.m(), st.m()
    for k in range(7):
        x0 = -40 + k * 26
        y = 110 - k * 10
        st.rect(steps, x0, y - 10, 300 - k * 6, y + 1)
        st.rect(risers, x0, y - 1.6, 300 - k * 6, y + 0.4)
    put(st, steps, SANDSTONE, shade(st, steps, base=124, bev=2.4, top=-10, bottom=-12, y0=40, terms=stone_tex, light=LIGHT),
        outline=0.7)
    put(st, risers, SANDSTONE, shade(st, risers, base=70, bev=0))
    # Sergeant Bly's cages on the steps, their doors hanging open.
    cm = {k: st.m() for k in ("frame", "bars", "hole")}
    cage(st, cm, 150, 80, 22, 24, True)
    cage(st, cm, 214, 70, 22, 24, True)
    put(st, cm["frame"], WOOD, shade(st, cm["frame"], base=116, bev=0.8, light=LIGHT), outline=0.4)
    put(st, cm["bars"], WOOD, shade(st, cm["bars"], base=100, bev=0.5, light=LIGHT), outline=0.3)
    # Tiki poles along the road.
    tm = {k: st.m() for k in ("post", "mask", "dark", "tusk")}
    for x, h in ((380, 52), (452, 44), (690, 50), (940, 46)):
        tiki(st, tm, x, 108, h)
    put(st, tm["post"], WOOD, shade(st, tm["post"], base=104, bev=1.2, light=LIGHT), outline=0.5)
    put(st, tm["mask"], MASK, shade(st, tm["mask"], base=124, bev=1.4, light=LIGHT), outline=0.4)
    put(st, tm["dark"], MASK, shade(st, tm["dark"], base=30, bev=0))
    put(st, tm["tusk"], TUSK, shade(st, tm["tusk"], base=150, bev=0))
    # The graveyard (floor 3, x 480..880): burial mounds and leaning headstones.
    gm = {k: st.m() for k in ("mound", "stone")}
    rnd = random.Random(sx(26))
    for x in (510, 560, 616, 668, 730, 790):
        st.ellipse(gm["mound"], x, 110, rnd.uniform(14, 19), rnd.uniform(5, 7))
        lean = rnd.uniform(-0.25, 0.25)
        hh = rnd.uniform(14, 20)
        cx = x + rnd.uniform(-4, 4)
        pts = [(cx - 5, 107), (cx + 5, 107), (cx + 5 + lean * hh, 107 - hh), (cx + lean * hh, 107 - hh - 4),
               (cx - 5 + lean * hh, 107 - hh)]
        st.poly(gm["stone"], pts)
    put(st, gm["mound"], SAND, shade(st, gm["mound"], base=104, bev=3, light=LIGHT))
    put(st, gm["stone"], SANDSTONE, shade(st, gm["stone"], base=110, bev=1.6, terms=stone_tex, light=LIGHT), outline=0.6)
    # The sacred pool's gong (floor 4, x 720..1024): a frame of two posts and a beam, the bronze disc hung from it.
    gong = {k: st.m() for k in ("wood", "disc", "boss", "water")}
    gx = 880
    st.rect(gong["wood"], gx - 22, 52, gx - 18, 108)
    st.rect(gong["wood"], gx + 18, 52, gx + 22, 108)
    st.rect(gong["wood"], gx - 26, 48, gx + 26, 53)
    st.line(gong["wood"], [(gx - 8, 53), (gx - 6, 60)], 0.6)
    st.line(gong["wood"], [(gx + 8, 53), (gx + 6, 60)], 0.6)
    st.ellipse(gong["disc"], gx, 76, 15, 15)
    st.ellipse(gong["boss"], gx, 76, 5, 5)
    st.ellipse(gong["water"], 980, 112, 46, 5)
    put(st, gong["wood"], WOOD, shade(st, gong["wood"], base=110, bev=1.2, light=LIGHT), outline=0.5)
    put(st, gong["disc"], BRASS, shade(st, gong["disc"], base=132, bev=4, light=LIGHT), outline=0.7)
    put(st, gong["boss"], BRASS, shade(st, gong["boss"], base=170, bev=2, light=LIGHT))
    put(st, gong["water"], WATER, shade(st, gong["water"], base=132, bev=1, terms=(st.noise(60, 6, sx(27), amp=0.6),)))
    # Braziers flanking the stairs and the gong.
    bm = {k: st.m() for k in ("stone", "mask", "dark", "tusk")}
    flames = []
    for x in (330, 600, 840, 1000):
        flames.append(brazier(st, bm, x, 108))
    put(st, bm["stone"], SANDSTONE, shade(st, bm["stone"], base=112, bev=1.4, terms=stone_tex, light=LIGHT), outline=0.5)
    put(st, bm["mask"], MASK, shade(st, bm["mask"], base=120, bev=1.0, light=LIGHT))
    put(st, bm["dark"], MASK, shade(st, bm["dark"], base=28, bev=0))
    put(st, bm["tusk"], TUSK, shade(st, bm["tusk"], base=150, bev=0))
    # Palms in front of the wall.
    rnd = random.Random(sx(28))
    trunk, fronds = st.m(), st.m()
    for x, h, bend in ((470, 62, 10), (760, 58, -8)):
        palm(st, trunk, fronds, rnd, x, 108, h, bend, 22)
    put(st, trunk, PALM, shade(st, trunk, base=100, bev=1.2, light=LIGHT), outline=0.4)
    put(st, fronds, FROND, shade(st, fronds, base=110, bev=0.8, terms=(st.noise(110, 30, sx(29), amp=0.5),), light=LIGHT),
        outline=0.3)
    # The setting sun on everything, cooler in the shade.
    st.img = light_mult(st.img, sky_column(st, [(0, (150, 132, 140)), (80, (140, 120, 126)), (127, (120, 104, 112))]).convert("RGB"))
    # The braziers' fires, after the dusk, so they stay bright: a flame in each bowl and a warm pool round it.
    for fx, fy in flames:
        fire = st.m()
        st.poly(fire, [(fx - 5, fy + 1), (fx - 2, fy - 7), (fx, fy - 11), (fx + 2.5, fy - 6), (fx + 5, fy + 1)])
        st.img.alpha_composite(tinted(blur(fire, 1.2), (236, 110, 36), 0.95))
        st.img = add_light(st.img, blur(fire, 1.5), FIRE, 0.8)
        st.img = add_light(st.img, radial(st, fx, fy - 4, 3, 4, 1.5), (255, 230, 170), 0.9)
        st.img = add_light(st.img, radial(st, fx, fy + 10, 40, 26, 18), FIRE, 0.22)
    return st.finish()


# ---------------------------------------------------------------- floor

def floor():
    st = Strip(512, 128)
    ground = ground_mask(st, sx(40), 22, 1.8)
    texture = (st.noise(48, 12, sx(41), amp=0.55), st.grain(sx(42), 11))
    put(st, ground, SAND, shade(st, ground, base=122, bev=2.2, top=12, bottom=-46, y0=22, terms=texture, light=LIGHT))
    # The processional way: worn flags half under the sand.
    flags, joints = st.m(), st.m()
    rnd = random.Random(sx(43))
    for row, (y0, y1) in enumerate(((26, 40), (40, 56))):
        # The widths are scaled to close the tile exactly, so the row wraps without a seam.
        ws = [rnd.uniform(26, 42) for _ in range(15)]
        k = 512 / sum(ws)
        x = rnd.uniform(0, 20)
        for w in ws:
            w *= k
            st.poly(flags, [(x + 1, y0 + 0.6), (x + w - 1, y0 + 0.6), (x + w - 1.5, y1 - 0.6), (x + 1.5, y1 - 0.6)])
            st.line(joints, [(x, y0), (x - 0.6, y1)], 0.7)
            x += w
    drift = blur(st.noise(14, 4, sx(44), octaves=2, amp=1.2).point(lambda v: 255 if v > 150 else 0), 3)
    from PIL import ImageChops
    flags = ImageChops.subtract(flags, drift)
    put(st, flags, SANDSTONE, shade(st, flags, base=126, bev=1.6, terms=texture, light=LIGHT))
    put(st, joints, SANDSTONE, shade(st, joints, base=70, bev=0))
    # Ripples in the drifts.
    ripples = st.m()
    for k in range(40):
        x = rnd.uniform(0, 512)
        y = rnd.uniform(58, 120)
        ln = rnd.uniform(14, 34)
        st.line(ripples, [(x, y), (x + ln * 0.5, y - 0.8), (x + ln, y)], 0.5)
    st.img = add_light(st.img, blur(ripples, 0.6), (120, 80, 50), 0.25)
    front = ground_mask(st, sx(45), 58, 2)
    put(st, front, SAND, shade(st, front, base=70, bev=1.6, bottom=-40, y0=58, terms=texture, light=LIGHT))
    # Scattered bones and pebbles.
    bones = st.m()
    for k in range(10):
        x = rnd.uniform(0, 512)
        y = rnd.uniform(30, 110)
        a = rnd.uniform(0, math.pi)
        ln = rnd.uniform(4, 8)
        st.line(bones, [(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln * 0.4)], 0.9)
        st.ellipse(bones, x, y, 1.1, 0.9)
    put(st, bones, BONE, shade(st, bones, base=130, bev=0.6, light=LIGHT))
    grit = pebbles(st, sx(46), 70, 24, 125, 0.4, 1.6)
    put(st, grit, SANDSTONE, shade(st, grit, base=100, bev=1.0, bottom=-20, y0=24, terms=texture, light=LIGHT))
    st.img = light_mult(st.img, sky_column(st, [(0, (150, 132, 136)), (34, (130, 114, 118)), (58, (84, 72, 80)),
                                                (127, (56, 48, 56))]).convert("RGB"))
    return st.finish()


JOBS = [("zul_farrak_far", far), ("zul_farrak_mid", mid), ("zul_farrak_floor", floor)]
