"""Thousand Needles (#88): sandstone needles in a dusk canyon, Freewind Post on their tops, the Mirage Raceway beyond.

Layer                   Size      y    Speed  Contents
thousand_needles_far    1024x128   0   0.25   opaque: a dusk sky (indigo above, a rose and amber band low on the
                                              left), long clouds, a forest of hazy distant needles, and Freewind Post
                                              (x 90..312, inside floor 1's window): three tall banded needles with
                                              plank decks on their tops, tauren tents, lanterns and sagging rope
                                              bridges between them. Further on (x ~480..820) the needles give way to
                                              the Shimmering Flats: a pale salt pan under a low far ridge, crusted
                                              and shimmering, the Mirage Raceway's oval scraped into it with a
                                              distant stand and flags, all dimmed by the dusk. Its bottom rows hide
                                              behind mid.
thousand_needles_mid    1024x128   0   0.6    transparent: on a strip of canyon dirt (y 104+), the feet of two great
                                              needles framing floor 1 (x ~0 and ~410) with a rope bridge slung high
                                              between them, Freewind's timber lift on the left needle (a scaffold, a
                                              pulley wheel, ropes and a basket), a Grimtotem totem pole, a tauren tent
                                              and a kodo skull, boulders and dry sage; then the Mirage Raceway on the
                                              salt (x ~560..1000): a red and white curb along the track, tyre stacks,
                                              chequered flags, a timber grandstand with a striped awning, goblin and
                                              gnome pennants and a crowd, the finish gantry, and the pit tent with
                                              barrels and a toolbox.
thousand_needles_floor   512x128  88   1.0    transparent rows 0..20 (dry grass tips), then a verge, a canyon track of
                                              red dirt (ruts, cracks and flat stones under the feet line) and a dark
                                              front band of cracked earth, sage and rocks.

The sun is down on the left: bevels and rims come from the left, warm. Warm light from Freewind's lanterns and
the pit tent.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.loch_modan import curve, grass_blades, rim, rocks, tufts, vstrip_rgb, wave, wavy
from stage.redridge import butte, strata
from stage.stonetalon import band_x, near, paint_cliff

SEED = 9300
LIGHT = (-0.8, -0.6)
SUN = (255, 176, 120)
LANTERN = (255, 178, 90)

SAND = [(0, (10, 5, 4)), (50, (36, 16, 12)), (100, (70, 34, 24)), (128, (92, 46, 32)), (165, (120, 64, 42)),
        (205, (150, 92, 62)), (240, (184, 128, 92)), (255, (210, 162, 124))]
FARSAND = [(0, (22, 14, 24)), (90, (50, 32, 44)), (128, (70, 44, 52)), (190, (100, 66, 66)), (255, (138, 96, 88))]
DIRT = [(0, (8, 5, 4)), (60, (30, 17, 12)), (128, (66, 38, 26)), (180, (96, 60, 40)), (230, (132, 92, 64)),
        (255, (170, 128, 96))]
SALT = [(0, (20, 16, 20)), (80, (60, 50, 56)), (128, (92, 78, 80)), (190, (124, 106, 104)), (255, (160, 140, 132))]
GRASS = [(0, (6, 5, 3)), (60, (24, 20, 10)), (128, (56, 46, 24)), (180, (86, 70, 38)), (230, (118, 98, 60)),
         (255, (152, 130, 92))]
SAGE = [(0, (5, 7, 6)), (60, (18, 24, 20)), (128, (40, 50, 40)), (190, (66, 76, 60)), (255, (104, 112, 92))]
PLANK = [(0, (10, 7, 4)), (60, (34, 24, 15)), (128, (70, 50, 32)), (175, (102, 76, 48)), (220, (138, 106, 70)),
         (255, (180, 146, 104))]
HIDE = [(0, (14, 9, 6)), (60, (44, 30, 20)), (128, (88, 62, 40)), (180, (122, 92, 60)), (230, (160, 128, 88)),
        (255, (196, 166, 124))]
BONE = [(0, (10, 9, 8)), (60, (40, 38, 34)), (128, (92, 86, 74)), (180, (134, 126, 108)), (230, (174, 166, 144)),
        (255, (210, 202, 180))]
RUBBER = [(0, (3, 3, 4)), (90, (12, 12, 14)), (128, (20, 20, 22)), (200, (40, 40, 44)), (255, (74, 74, 78))]
RED = [(0, (14, 3, 3)), (60, (52, 10, 8)), (128, (104, 22, 16)), (190, (142, 40, 28)), (255, (190, 84, 62))]
WHITE = [(0, (16, 15, 16)), (60, (56, 54, 56)), (128, (112, 108, 106)), (190, (150, 146, 140)), (255, (196, 190, 180))]
GOBLIN = [(0, (4, 10, 4)), (60, (14, 36, 12)), (128, (32, 76, 24)), (190, (60, 112, 40)), (255, (110, 160, 80))]
GNOME = [(0, (4, 6, 14)), (60, (12, 22, 52)), (128, (26, 48, 104)), (190, (50, 80, 146)), (255, (100, 132, 190))]
TOTEM_C = [(0, (6, 10, 10)), (60, (16, 34, 34)), (128, (30, 68, 66)), (190, (54, 102, 96)), (255, (96, 146, 136))]
STONE = [(0, (8, 6, 6)), (60, (30, 22, 20)), (128, (62, 48, 42)), (180, (94, 76, 64)), (225, (130, 108, 90)),
         (255, (170, 146, 122))]


def sx(k):
    return SEED + k


def catenary(x0, y0, x1, y1, sag, n=24):
    return [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n + sag * 4 * (i / n) * (1 - i / n)) for i in range(n + 1)]


def rope_bridge(st, m, x0, y0, x1, y1, sag, w=0.45, planks=True, rail=3.0):
    """A rope bridge: a deck rope with plank ends, a hand rope above it and hangers between them."""
    deck = catenary(x0, y0, x1, y1, sag)
    hand = catenary(x0, y0 - rail, x1, y1 - rail, sag * 0.8)
    st.line(m["rope"], deck, w)
    st.line(m["rope"], hand, w * 0.8)
    for (ax, ay), (bx, by) in zip(deck[1:-1:2], hand[1:-1:2]):
        st.line(m["rope"], [(ax, ay), (bx, by)], w * 0.6)
    if planks:
        n = int(abs(x1 - x0) / 2.2)
        for i in range(1, n):
            u = i / n
            px = x0 + (x1 - x0) * u
            py = y0 + (y1 - y0) * u + sag * 4 * u * (1 - u)
            st.rect(m["plank"], px - 0.6, py - 0.3, px + 0.6, py + 1.2)


def tauren_tent(st, m, x, b, w, h):
    """A tauren tent: a cone of hides over long poles crossing above the top, a painted band, a dark door."""
    for side in (-1, 1):
        st.line(m["pole"], [(x + side * w * 0.12, b - h * 0.9), (x - side * w * 0.22, b - h * 1.25)],
                max(0.5, w * 0.04))
    st.poly(m["hide"], [(x - w / 2, b), (x - w * 0.08, b - h), (x + w * 0.08, b - h), (x + w / 2, b)])
    st.poly(m["band"], [(x - w * 0.36, b - h * 0.28), (x + w * 0.36, b - h * 0.28), (x + w * 0.31, b - h * 0.4),
                        (x - w * 0.31, b - h * 0.4)])
    st.poly(m["door"], [(x - w * 0.12, b), (x - w * 0.05, b - h * 0.42), (x + w * 0.05, b - h * 0.42),
                        (x + w * 0.12, b)])


# ---------------------------------------------------------------- Thousand Needles: far

SUN_X = 60
FLATS_X = 650                   # the Shimmering Flats on the far layer
HORIZON = 80
FREEWIND = [(96, 128, 34), (184, 216, 28), (276, 308, 38)]     # x0, x1, top of Freewind's three needles
OTHERS = [(-14, 14, 44), (360, 386, 46), (412, 440, 56), (850, 874, 50), (900, 930, 40), (962, 992, 52)]

SKY = [(0, (14, 12, 30)), (16, (24, 20, 44)), (32, (44, 30, 60)), (48, (80, 46, 68)), (60, (128, 72, 70)),
       (70, (156, 94, 72)), (80, (142, 88, 72)), (100, (104, 70, 68)), (128, (76, 56, 58))]


def far():
    st = Strip(1024, 128)
    W = st.W
    flats = band_x(st, FLATS_X, 130, 200)
    st.img = vstrip_rgb(st, SKY).convert("RGBA")
    glow = radial(st, SUN_X, 72, 240, 36, 46)
    st.img = add_light(st.img, glow, (110, 56, 30), 0.5)
    cn = st.noise(14, 10, sx(1), octaves=4, amp=1.0)
    stretch = cn.resize((st.size[0], st.size[1] // 3)).resize(st.size, Image.BICUBIC)
    band = profile_v(st.size, P(8), P(56), lambda u: 255 * math.sin(math.pi * u) ** 0.9)
    cm = blur(mul(stretch.point(lambda v: int(clamp((v - 140) * 5, 0, 255))), band), P(0.8))
    st.img.alpha_composite(tinted(cm, (56, 44, 66), 0.55))
    under = sub(cm, offset(cm, 0, P(-1.8)))
    st.img = add_light(st.img, blur(under, P(0.7)), (150, 96, 70), 0.45)

    # A low ridge on the horizon behind the Flats and the distant needles.
    ridge = st.poly(st.m(), wavy(W, HORIZON - 5, [(2.0, 3, 0.4), (1.2, 7, 2.0), (0.6, 15, 1.0)]) + [(W + 8, 120),
                                                                                                    (-8, 120)])
    put(st, ridge, FARSAND, shade(st, ridge, base=104, bev=1.0, bev_k=0.5, light=LIGHT, top=10, bottom=-16,
                                  y0=HORIZON - 9, y1=HORIZON, terms=[(st.noise(60, 6, sx(2), 3, 0.7), 0.4)]))
    st.img.alpha_composite(tinted(ridge, (90, 70, 90), 0.35))
    rnd = random.Random(sx(3))
    dist = st.m()
    x = 4.0
    while x < W - 24:
        w = rnd.uniform(8, 22)
        f = max(near(W, x, FLATS_X, 120, 200), near(W, x + w, FLATS_X, 120, 200))
        top = rnd.uniform(26, 56) + 30 * f
        pts = butte(rnd, x, x + w, top, 90, steps=2, talus=0.15, jag=0.6, bench=(0.5, 2.0))
        if f < 0.35:
            st.poly(dist, pts)
        x += w * rnd.uniform(0.7, 1.8)
    field_far = to_strip(st, strata(W, 128, sx(4), gap=(1.4, 3.2), amp=18))
    put(st, dist, FARSAND, shade(st, dist, base=118, bev=1.4, bev_k=0.6, light=LIGHT, top=12, bottom=-20, y0=30,
                                 y1=90, terms=[(field_far, 0.4), st.grain(sx(5), 6)]))
    rim(st, dist, 0.8, 0, SUN, 0.2)
    st.img.alpha_composite(tinted(mul(dist, profile_v(st.size, P(40), P(90), lambda u: 255 * u)), (100, 70, 84), 0.35))

    # The ground: the canyon floor, the salt pan in the Flats.
    gm = st.poly(st.m(), curve(W, lambda x: 86 + wave(W, x, [(1.0, 4, 0.3), (0.6, 11, 1.3)])
                               - 5 * near(W, x, FLATS_X, 110, 190)) + [(W + 8, 130), (-8, 130)])
    put(st, gm, DIRT, shade(st, gm, base=98, bev=1.0, bev_k=0.5, light=LIGHT, top=6, bottom=-24, y0=80, y1=110,
                            terms=[(st.noise(80, 6, sx(6), 3, 0.8), 0.5), st.grain(sx(7), 8)]))
    salt = mul(gm, flats)
    sh = shade(st, salt, base=136, bev=0, top=-10, bottom=-40, y0=HORIZON, y1=110,
               terms=[(st.noise(30, 8, sx(8), 3, 0.6), 0.3), st.grain(sx(9), 6)])
    st.img.alpha_composite(material(salt, SALT, sh))
    shim = st.m()
    rr = random.Random(sx(10))
    for _ in range(140):
        yy = HORIZON + 1 + rr.random() ** 1.5 * 22
        xx = FLATS_X + rr.uniform(-180, 180)
        st.line(shim, [(xx, yy), (xx + rr.uniform(4, 16) * (1 + (yy - HORIZON) / 10), yy)], 0.35,
                fill=rr.randint(80, 255))
    st.img = add_light(st.img, mul(mul(blur(shim, P(0.3)), salt), radial(st, FLATS_X - 80, 84, 200, 14, 30)),
                       (150, 110, 100), 0.35)
    # Salt crust cracks, the Mirage Raceway's oval scraped into the pan, a far grandstand and flags.
    crust = st.m()
    rc = random.Random(sx(14))
    for _ in range(160):
        yy = HORIZON + 2 + rc.random() ** 1.3 * 24
        xx = FLATS_X + rc.uniform(-190, 190)
        k = 1 + (yy - HORIZON) / 8
        a = rc.uniform(-0.3, 0.3)
        st.line(crust, [(xx, yy), (xx + 5 * k * math.cos(a), yy + 0.8 * k * math.sin(a) + 0.3)], 0.3)
    st.img.alpha_composite(tinted(mul(crust, salt), (30, 22, 26), 0.35))
    track = st.m()
    for d, f in st.each(track):
        a, b = f(FLATS_X - 150, HORIZON + 6), f(FLATS_X + 150, HORIZON + 22)
        d.ellipse([a[0], a[1], b[0], b[1]], outline=255, width=P(2))
    st.img.alpha_composite(tinted(mul(blur(track, P(0.4)), salt), (58, 38, 32), 0.7))
    stand = st.m()
    gx = FLATS_X - 60
    st.poly(stand, [(gx - 14, HORIZON + 6), (gx + 14, HORIZON + 6), (gx + 14, HORIZON - 1), (gx - 14, HORIZON + 3)])
    st.rect(stand, gx - 16, HORIZON - 3, gx + 16, HORIZON - 1.6)
    for fx in (FLATS_X - 30, FLATS_X + 40, FLATS_X + 96):
        st.rect(stand, fx - 0.3, HORIZON - 3, fx + 0.3, HORIZON + 7)
        st.rect(stand, fx + 0.3, HORIZON - 3, fx + 3, HORIZON - 1)
    st.img.alpha_composite(tinted(stand, (34, 24, 30), 0.85))
    lamps = st.m()
    for lx in (gx - 10, gx + 2, gx + 12):
        st.ellipse(lamps, lx, HORIZON - 0.5, 0.5, 0.5)
    st.img = add_light(st.img, lamps, LANTERN, 0.7)
    # Heat haze where the salt meets the ridge.
    haze = mul(profile_v(st.size, P(HORIZON - 6), P(HORIZON + 4), lambda u: 255 * math.sin(math.pi * u)), flats)
    st.img.alpha_composite(tinted(blur(haze, P(1.5)), (140, 100, 104), 0.25))

    # The nearer needles, Freewind's three among them.
    field = to_strip(st, strata(W, 128, sx(11), gap=(1.8, 4.2), amp=24, ledge_k=0.4))
    gully = st.noise(int(W * 0.14), 2, sx(12), octaves=2, amp=1.0)
    for k, (x0, x1, top) in enumerate(OTHERS + FREEWIND):
        r = random.Random(sx(20 + k))
        pts = butte(r, x0, x1, top, 96, steps=3, talus=0.12, jag=0.6, bench=(0.6, 2.4))
        free = k >= len(OTHERS)
        paint_cliff(st, pts, x0, x1, (x0 + x1) / 2 - (x1 - x0) * 0.15, top, 96, sx(40 + k), field, gully, mat=SAND,
                    tone=104 if free else 96, haze=((60, 44, 70), 0.2 if free else 0.34), rim_k=0.34, fis=True)

    # Freewind Post: decks, struts, tents, a totem, lanterns, rope bridges.
    m = {k: st.m() for k in ("deck", "strut", "hide", "pole", "band", "door", "rope", "plank", "lamp")}
    for x0, x1, top in FREEWIND:
        st.rect(m["deck"], x0 - 6, top - 1.6, x1 + 6, top + 0.4)
        for sx0, sx1 in ((x0 - 5, x0 + 1), (x1 + 5, x1 - 1)):
            st.line(m["strut"], [(sx0, top + 0.2), (sx1, top + 6)], 0.6)
        cx = (x0 + x1) / 2
        tauren_tent(st, m, cx - 5, top - 1.4, 11, 10)
        tauren_tent(st, m, cx + 7, top - 1.4, 8, 7)
        for lx in (x0 - 5, x1 + 5):
            st.line(m["pole"], [(lx, top - 1.4), (lx, top - 6)], 0.4)
            st.ellipse(m["lamp"], lx, top - 6.4, 0.7, 0.8)
    (a0, a1, at), (b0, b1, bt), (c0, c1, ct) = FREEWIND
    rope_bridge(st, m, a1 + 6, at - 1.2, b0 - 6, bt - 1.2, 6, w=0.4)
    rope_bridge(st, m, b1 + 6, bt - 1.2, c0 - 6, ct - 1.2, 7, w=0.4)
    rope_bridge(st, m, c1 + 6, ct - 1.2, 360, 46, 6, w=0.35)
    rope_bridge(st, m, 14, 44, a0 - 6, at - 1.2, 6, w=0.35)
    put(st, m["strut"], PLANK, shade(st, m["strut"], base=100, bev=0))
    put(st, m["deck"], PLANK, shade(st, m["deck"], base=112, bev=0.4, light=LIGHT), outline=0.25, outline_col=(4, 3, 2))
    put(st, m["pole"], WOOD_DARK, shade(st, m["pole"], base=110, bev=0))
    put(st, m["hide"], HIDE, shade(st, m["hide"], base=112, bev=0.6, bev_k=1.0, light=LIGHT,
                                   terms=[st.grain(sx(13), 10)]), outline=0.25, outline_col=(4, 3, 2))
    put(st, m["band"], RED, shade(st, m["band"], base=110, bev=0))
    st.img.alpha_composite(tinted(m["door"], (8, 5, 4), 0.9))
    put(st, m["rope"], PLANK, shade(st, m["rope"], base=96, bev=0))
    put(st, m["plank"], PLANK, shade(st, m["plank"], base=110, bev=0))
    st.img.alpha_composite(tinted(ImageChops.lighter(m["hide"], m["deck"]), (60, 44, 70), 0.15))
    rim(st, m["hide"], 0.6, 0, SUN, 0.25)
    st.img = add_light(st.img, m["lamp"], LANTERN, 0.9)
    st.img = add_light(st.img, blur(m["lamp"], P(2.0)), (255, 140, 60), 0.5)
    tents_glow = st.m()
    for x0, x1, top in FREEWIND:
        st.ellipse(tents_glow, (x0 + x1) / 2 - 5, top - 2.5, 1.0, 1.4)
    st.img = add_light(st.img, tents_glow, LANTERN, 0.6)
    # Dusk settles over the open Flats, where no needles shade the sky.
    st.img.alpha_composite(tinted(mul(flats, profile_v(st.size, P(20), P(110), lambda u: 255 * math.sin(math.pi * u))),
                                  (14, 10, 26), 0.3))
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(24), lambda u: 255 * (1 - u) ** 1.5), (6, 6, 18), 0.38))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Thousand Needles: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
NEEDLE_A = (-34, 44)            # the near needles' feet (x0, x1); both rise past the frame's top
NEEDLE_B = (384, 446)
LIFT_X = 54
TOTEM_X = 140
TENT_X = 262
RACE_X = 780                    # the Mirage Raceway's centre
STAND_X0, STAND_X1 = 640, 790
PIT_X = 892
GANTRY = (812, 848)


def chequer(st, m_dark, m_light, x0, y0, x1, y1, n, rows=2):
    cw = (x1 - x0) / n
    ch = (y1 - y0) / rows
    for j in range(rows):
        for i in range(n):
            st.rect(m_dark if (i + j) % 2 else m_light, x0 + i * cw, y0 + j * ch, x0 + (i + 1) * cw, y0 + (j + 1) * ch)


def flag(st, m, x, b, h, w, wave_k=1.0):
    st.rect(m["pole"], x - 0.6, b - h, x + 0.6, b)
    st.ellipse(m["pole"], x, b - h - 0.6, 1.0, 1.0)
    n, rows = 5, 3
    cw, ch = w / n, 7.0 / rows
    for j in range(rows):
        for i in range(n):
            xa, xb = x + 0.6 + i * cw, x + 0.6 + (i + 1) * cw
            ya = b - h + 1 + j * ch + wave_k * math.sin(i * 1.3) * 0.8
            yb = ya + ch
            st.poly(m["chk_d" if (i + j) % 2 else "chk_l"], [(xa, ya), (xb, ya + wave_k * 0.7), (xb, yb + wave_k * 0.7),
                                                             (xa, yb)])


def tyres(st, m, x, b, n):
    for k in range(n):
        y = b - 2.6 - k * 3.4
        st.ellipse(m["tyre"], x, y, 5.2, 1.9)
        st.rect(m["tyre"], x - 5.2, y, x + 5.2, y + 1.6)
        st.ellipse(m["hole"], x, y, 2.4, 0.7)


def grandstand(st, m, rnd, x0, x1, b):
    """A timber grandstand: tiers stepping up to the back, a back wall, posts carrying a striped awning, a crowd."""
    tiers = 5
    th = 6.0
    for k in range(tiers):
        y = b - 6 - k * th
        st.rect(m["tier"], x0 + 4, y, x1 - 4, y + 2.0)
        st.rect(m["riser"], x0 + 4, y + 2.0, x1 - 4, y + th)
    st.rect(m["frame"], x0, b - 6 - tiers * th - 4, x1, b - 6 - tiers * th + 2)
    for px in (x0, x0 + (x1 - x0) / 3, x0 + 2 * (x1 - x0) / 3, x1 - 2):
        st.rect(m["frame"], px, b - 6 - tiers * th - 22, px + 2, b)
    for xa in (x0, x0 + (x1 - x0) / 2):
        st.line(m["frame"], [(xa + 2, b - 2), (xa + (x1 - x0) / 2, b - 6 - tiers * th + 2)], 0.8)
    # The awning: a striped canopy with a scalloped edge.
    ay = b - 6 - tiers * th - 22
    n = 14
    sw = (x1 + 6 - (x0 - 6)) / n
    for i in range(n):
        xa = x0 - 6 + i * sw
        st.poly(m["aw_r" if i % 2 == 0 else "aw_w"], [(xa + 2, ay - 6), (xa + sw + 2, ay - 6), (xa + sw, ay + 1),
                                                       (xa, ay + 1)])
        st.ellipse(m["aw_r" if i % 2 == 0 else "aw_w"], xa + sw / 2, ay + 1, sw / 2, 1.6)
    # Pennants along the awning, goblin green and gnome blue.
    for i in range(8):
        xp = x0 + 4 + i * (x1 - x0 - 8) / 7
        st.line(m["frame"], [(xp, ay - 6), (xp, ay - 14)], 0.5)
        st.poly(m["pen_g" if i % 2 == 0 else "pen_b"],
                [(xp + 0.3, ay - 14), (xp + 6, ay - 12.2), (xp + 0.3, ay - 10.4)])
    # The crowd: heads and shoulders on the tiers, some in goblin ears or gnome caps.
    for k in range(tiers):
        y = b - 6 - k * th
        x = x0 + 8 + rnd.uniform(0, 4)
        while x < x1 - 8:
            if rnd.random() < 0.72:
                hgt = rnd.uniform(2.4, 4.0)
                st.ellipse(m["crowd"], x, y - hgt * 0.4, 1.8, hgt * 0.5)
                st.ellipse(m["crowd"], x, y - hgt - 0.6, 1.1, 1.1)
                kind = rnd.random()
                if kind < 0.3:
                    st.poly(m["crowd"], [(x - 1.0, y - hgt - 0.8), (x - 3.0, y - hgt - 1.4), (x - 1.0, y - hgt - 0.2)])
                    st.poly(m["crowd"], [(x + 1.0, y - hgt - 0.8), (x + 3.0, y - hgt - 1.4), (x + 1.0, y - hgt - 0.2)])
                elif kind < 0.5:
                    st.poly(m["crowd"], [(x - 1.0, y - hgt - 1.2), (x + 1.0, y - hgt - 1.2), (x + 0.4, y - hgt - 3.4)])
            x += rnd.uniform(3.6, 5.6)


def pit_tent(st, m, x, b):
    """The pit tent: a striped canvas ridge tent, front on, its flaps tied back on a lit workbench."""
    w, h = 44, 32
    n = 8
    for i in range(n):
        u0, u1 = i / n, (i + 1) / n
        xa, xb = x - w / 2 + w * u0, x - w / 2 + w * u1

        def top(u):
            return b - h + 10 * abs(2 * u - 1) ** 1.2

        st.poly(m["aw_r" if i % 2 == 0 else "aw_w"], [(xa, top(u0)), (xb, top(u1)), (xb, b), (xa, b)])
    st.poly(m["open"], [(x - 12, b), (x - 10, b - 20), (x + 10, b - 20), (x + 12, b)])
    st.poly(m["flap"], [(x - 12, b), (x - 10, b - 20), (x - 16, b - 12), (x - 17, b)])
    st.poly(m["flap"], [(x + 12, b), (x + 10, b - 20), (x + 16, b - 12), (x + 17, b)])
    st.rect(m["bench"], x - 9, b - 8, x + 9, b - 6.6)
    for lx in (x - 8, x + 7):
        st.rect(m["bench"], lx, b - 6.6, lx + 1.2, b)
    st.rect(m["tool"], x - 6, b - 10.4, x - 1, b - 8)
    st.line(m["tool"], [(x + 2, b - 8.4), (x + 6, b - 10.2)], 0.8)
    st.line(m["frame"], [(x, b - h - 2), (x, b - h + 9)], 0.6)
    st.poly(m["pen_g"], [(x + 0.3, b - h - 2), (x + 6, b - h - 0.4), (x + 0.3, b - h + 1.2)])
    st.line(m["frame"], [(x - 8, b - 20), (x - 8, b - 16)], 0.4)
    st.ellipse(m["lamp"], x - 8, b - 15, 1.1, 1.4)


def mid():
    st = Strip(1024, 128)
    W = st.W
    race = band_x(st, RACE_X, 200, 250)

    # Ground: canyon dirt, the salt pan at the raceway.
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.4)
    gn = st.noise(70, 4, sx(102), octaves=3, amp=0.9)
    put(st, g, DIRT, shade(st, g, base=100, bev=1.4, bev_k=0.9, light=LIGHT, top=18, bottom=-36, y0=GROUND_Y - 3,
                           y1=128, terms=[(gn, 0.8), st.grain(sx(103), 9)]), shadow=(0, -1.5, 3, 0.5))
    sg = mul(g, race)
    st.img.alpha_composite(material(sg, SALT, shade(st, sg, base=124, bev=0, top=14, bottom=-40, y0=GROUND_Y - 2,
                                                    y1=128, terms=[(gn, 0.5), st.grain(sx(104), 8)])))

    # The two great needles and the bridge slung between them.
    field = to_strip(st, strata(W, 128, sx(105), gap=(2.5, 6.5), amp=24, ledge_k=0.4))
    gully = st.noise(int(W * 0.16), 2, sx(106), octaves=2, amp=1.0)
    nm = st.m()
    for k, (x0, x1) in enumerate((NEEDLE_A, NEEDLE_B)):
        r = random.Random(sx(107 + k))
        pts = butte(r, x0, x1, -12, BASE + 1, steps=3, talus=0.1, jag=1.0, bench=(1.5, 4.0))
        st.img.alpha_composite(tinted(grow(st.poly(st.m(), pts), P(0.6)), (5, 3, 3), 0.8))
        nm = ImageChops.lighter(nm, paint_cliff(st, pts, x0, x1, (x0 + x1) / 2 - 6, -12, BASE, sx(110 + k), field,
                                                gully, mat=SAND, tone=116, rim_k=0.34))
    br = {k: st.m() for k in ("rope", "plank")}
    rope_bridge(st, br, NEEDLE_A[1] - 6, 5, NEEDLE_B[0] + 6, 7, 9, w=0.7, rail=4.0)
    # The lift on the left needle: a timber scaffold, the pulley, ropes, the basket.
    lf = {k: st.m() for k in ("post", "brace", "wheel", "hub", "rope", "basket")}
    for px in (LIFT_X - 8, LIFT_X + 8):
        st.rect(lf["post"], px - 1.0, 10, px + 1.0, BASE)
    y = BASE - 4
    while y > 14:
        st.rect(lf["brace"], LIFT_X - 8, y - 0.7, LIFT_X + 8, y + 0.7)
        st.line(lf["brace"], [(LIFT_X - 8, y), (LIFT_X + 8, y - 12)], 0.6)
        y -= 12
    st.rect(lf["post"], LIFT_X - 12, 8, LIFT_X + 12, 11)
    st.line(lf["post"], [(LIFT_X - 12, 9.5), (NEEDLE_A[1] - 10, 14)], 1.4)
    st.ellipse(lf["wheel"], LIFT_X, 6.5, 4.6, 4.6)
    st.ellipse(lf["hub"], LIFT_X, 6.5, 1.3, 1.3)
    for rx in (LIFT_X - 4.4, LIFT_X + 4.4):
        st.line(lf["rope"], [(rx, 7), (rx, 64)], 0.45)
    st.rect(lf["basket"], LIFT_X - 6, 64, LIFT_X + 6, 72)
    st.line(lf["rope"], [(LIFT_X - 4.4, 64), (LIFT_X, 60), (LIFT_X + 4.4, 64)], 0.45)

    # The totem, the tent and a kodo skull; boulders and sage.
    tm = {k: st.m() for k in ("pole", "carve", "wing", "paint", "hide", "band", "door", "skull", "horn", "socket")}
    st.poly(tm["pole"], [(TOTEM_X - 3.6, BASE + 1), (TOTEM_X + 3.6, BASE + 1), (TOTEM_X + 3.0, BASE - 50),
                         (TOTEM_X - 3.0, BASE - 50)])
    for k, y in enumerate((BASE - 46, BASE - 34, BASE - 22)):
        st.rect(tm["carve"], TOTEM_X - 4.4, y, TOTEM_X + 4.4, y + 1.6)
        st.ellipse(tm["paint"], TOTEM_X - 1.4, y + 5, 0.9, 0.9)
        st.ellipse(tm["paint"], TOTEM_X + 1.4, y + 5, 0.9, 0.9)
        st.rect(tm["paint"], TOTEM_X - 1.6, y + 8, TOTEM_X + 1.6, y + 9)
    for side in (-1, 1):
        st.poly(tm["wing"], [(TOTEM_X + side * 3, BASE - 42), (TOTEM_X + side * 16, BASE - 48),
                             (TOTEM_X + side * 13, BASE - 43), (TOTEM_X + side * 15, BASE - 40),
                             (TOTEM_X + side * 3, BASE - 37)])
    st.poly(tm["carve"], [(TOTEM_X - 5, BASE - 50), (TOTEM_X + 5, BASE - 50), (TOTEM_X, BASE - 56)])
    tauren_tent(st, tm, TENT_X, BASE + 1, 54, 44)
    sk = TENT_X + 44
    st.ellipse(tm["skull"], sk, BASE - 3, 5.0, 3.2)
    st.rect(tm["skull"], sk + 2, BASE - 4, sk + 8, BASE)
    for side in (-1, 1):
        st.line(tm["horn"], [(sk + side * 4, BASE - 5), (sk + side * 8, BASE - 9), (sk + side * 8.5, BASE - 13)], 1.2)
    st.ellipse(tm["socket"], sk - 1.6, BASE - 3.4, 0.9, 0.8)
    bould = st.m()
    rocks(st, bould, random.Random(sx(120)), 5, 170, 220, BASE - 3, BASE - 1, 3.0, 5.5, flat_k=(0.6, 0.8))
    rocks(st, bould, random.Random(sx(121)), 4, 470, 540, BASE - 3, BASE - 1, 3.5, 6.0, flat_k=(0.6, 0.8))
    rocks(st, bould, random.Random(sx(122)), 3, 330, 370, BASE - 3, BASE - 1, 2.5, 4.5, flat_k=(0.6, 0.8))
    sage, sh_h = st.m(), st.m()
    rs = random.Random(sx(123))
    for cx in (96, 196, 232, 352, 470, 506, 556, 980):
        for _ in range(26):
            a = rs.uniform(math.pi, 2 * math.pi)
            d = math.sqrt(rs.random())
            px, py = cx + math.cos(a) * d * 7, BASE + math.sin(a) * d * 5
            r = rs.uniform(0.6, 1.2)
            st.ellipse(sage, px, py, r * 1.2, r)
            st.ellipse(sh_h, px, py, r * 1.2, r, fill=rs.randint(80, 255))

    # The raceway: curb, tyres, flags, grandstand, gantry, pit tent.
    rc = {k: st.m() for k in ("curb_r", "curb_w", "tyre", "hole", "pole", "chk_d", "chk_l", "tier", "riser", "frame",
                              "aw_r", "aw_w", "pen_g", "pen_b", "crowd", "open", "flap", "bench", "tool", "lamp",
                              "barrel", "hoops", "gaps", "lid")}
    x, i = 570.0, 0
    while x < 1000:
        st.rect(rc["curb_r" if i % 2 == 0 else "curb_w"], x, BASE - 1.8, x + 6, BASE + 0.4)
        x += 6
        i += 1
    grandstand(st, rc, random.Random(sx(124)), STAND_X0, STAND_X1, BASE)
    for tx, n in ((590, 3), (602, 2), (950, 3), (962, 4)):
        tyres(st, rc, tx, BASE + 0.6, n)
    flag(st, rc, 618, BASE, 40, 13)
    flag(st, rc, 932, BASE, 46, 14)
    g0, g1 = GANTRY
    for gx in (g0, g1):
        st.rect(rc["frame"], gx - 1.2, BASE - 52, gx + 1.2, BASE)
    chequer(st, rc["chk_d"], rc["chk_l"], g0 - 2, BASE - 54, g1 + 2, BASE - 46, 12, rows=2)
    pit_tent(st, rc, PIT_X, BASE + 0.5)
    for bx in (PIT_X + 26, PIT_X + 35):
        barrel(st, rc, bx, BASE + 1, 8, 11)

    # Contact shadows.
    solid = st.m()
    for mk in (nm, lf["post"], tm["pole"], tm["hide"], bould, rc["tier"], rc["riser"], rc["frame"], rc["aw_r"],
               rc["tyre"], rc["barrel"]):
        solid = ImageChops.lighter(solid, mk)
    foot = mul(solid, profile_v(st.size, P(BASE - 10), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.85), (0, 0, 0)))

    # Paint.
    wood_v = streaks(st, sx(130), vertical=True, density=1.8)
    wood_h = streaks(st, sx(131), vertical=False, density=1.8)
    put(st, br["rope"], PLANK, shade(st, br["rope"], base=96, bev=0), outline=0.3, outline_col=(4, 3, 2))
    put(st, br["plank"], PLANK, shade(st, br["plank"], base=118, bev=0.4, light=LIGHT), outline=0.3,
        outline_col=(4, 3, 2))
    put(st, lf["post"], PLANK, shade(st, lf["post"], base=110, bev=0.8, bev_k=1.2, light=LIGHT, terms=[(wood_v, 0.6)]),
        outline=0.4, outline_col=(4, 3, 2))
    put(st, lf["brace"], PLANK, shade(st, lf["brace"], base=100, bev=0.4, light=LIGHT, terms=[(wood_h, 0.5)]),
        outline=0.3, outline_col=(4, 3, 2))
    put(st, lf["wheel"], WOOD_DARK, shade(st, lf["wheel"], base=118, bev=1.0, bev_k=1.2, light=LIGHT), outline=0.4)
    put(st, lf["hub"], IRON, shade(st, lf["hub"], base=100, bev=0.4))
    put(st, lf["rope"], PLANK, shade(st, lf["rope"], base=104, bev=0))
    put(st, lf["basket"], PLANK, shade(st, lf["basket"], base=104, bev=0.8, light=LIGHT, terms=[(wood_v, 0.6)]),
        outline=0.4, outline_col=(4, 3, 2))
    put(st, tm["wing"], TOTEM_C, shade(st, tm["wing"], base=110, bev=0.8, bev_k=1.2, light=LIGHT), outline=0.4,
        outline_col=(3, 4, 4))
    put(st, tm["pole"], WOOD, shade(st, tm["pole"], base=104, bev=1.0, bev_k=1.3, light=LIGHT, terms=[(wood_v, 0.6)]),
        outline=0.4, outline_col=(4, 3, 2))
    put(st, tm["carve"], WOOD_DARK, shade(st, tm["carve"], base=110, bev=0.6, light=LIGHT), outline=0.3)
    put(st, tm["paint"], RED, shade(st, tm["paint"], base=130, bev=0))
    put(st, tm["hide"], HIDE, shade(st, tm["hide"], base=104, bev=2.4, bev_k=1.1, light=LIGHT, top=10, bottom=-20,
                                    y0=BASE - 44, y1=BASE, terms=[(st.noise(60, 10, sx(132), 3, 1.0), 0.5),
                                                                  st.grain(sx(133), 10)]),
        outline=0.6, outline_col=(5, 3, 2))
    put(st, tm["band"], RED, shade(st, tm["band"], base=112, bev=0.4, light=LIGHT))
    zig = st.m()
    for k in range(9):
        xa = TENT_X - 19 + 4.2 * k
        st.line(zig, [(xa, BASE - 15.5), (xa + 2.1, BASE - 13), (xa + 4.2, BASE - 15.5)], 0.6)
    st.img.alpha_composite(tinted(mul(zig, tm["band"]), (200, 180, 140), 0.5))
    st.img.alpha_composite(tinted(tm["door"], (6, 4, 3), 0.95))
    put(st, tm["skull"], BONE, shade(st, tm["skull"], base=124, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.3)
    put(st, tm["horn"], BONE, shade(st, tm["horn"], base=110, bev=0.4), outline=0.3)
    st.img.alpha_composite(tinted(tm["socket"], (6, 5, 4)))
    put(st, bould, STONE, shade(st, bould, base=112, bev=1.6, bev_k=1.2, light=LIGHT, terms=[st.grain(sx(134), 12)]),
        outline=0.4, outline_col=(4, 3, 3))
    put(st, sage, SAGE, shade(st, sage, base=112, bev=0.4, bev_k=1.2, light=LIGHT, terms=[(sh_h, 0.5)]),
        outline=0.3, outline_col=(3, 4, 3))
    # Raceway.
    put(st, rc["curb_r"], RED, shade(st, rc["curb_r"], base=104, bev=0.4, light=LIGHT))
    put(st, rc["curb_w"], WHITE, shade(st, rc["curb_w"], base=110, bev=0.4, light=LIGHT))
    put(st, rc["riser"], PLANK, shade(st, rc["riser"], base=82, bev=0, terms=[(wood_h, 0.6)]))
    put(st, rc["tier"], PLANK, shade(st, rc["tier"], base=122, bev=0.4, light=LIGHT, terms=[(wood_h, 0.6)]))
    put(st, rc["crowd"], [(0, (4, 4, 6)), (128, (24, 22, 26)), (255, (70, 62, 62))],
        shade(st, rc["crowd"], base=120, bev=0.5, bev_k=1.2, light=LIGHT, terms=[st.grain(sx(135), 30)]))
    put(st, rc["frame"], WOOD_DARK, shade(st, rc["frame"], base=116, bev=0.6, bev_k=1.2, light=LIGHT,
                                          terms=[(wood_v, 0.5)]), outline=0.4, outline_col=(4, 3, 2))
    for key, mat in (("aw_r", RED), ("aw_w", WHITE)):
        put(st, rc[key], mat, shade(st, rc[key], base=110, bev=0.6, bev_k=1.0, light=LIGHT, top=8, bottom=-12,
                                    y0=BASE - 80, y1=BASE, terms=[st.grain(sx(136), 8)]))
    st.img.alpha_composite(tinted(rc["open"], (12, 8, 6), 0.95))
    put(st, rc["flap"], WHITE, shade(st, rc["flap"], base=96, bev=0.6, light=LIGHT), outline=0.3)
    put(st, rc["bench"], WOOD, shade(st, rc["bench"], base=110, bev=0.4))
    put(st, rc["tool"], IRON, shade(st, rc["tool"], base=110, bev=0.4))
    put(st, rc["pen_g"], GOBLIN, shade(st, rc["pen_g"], base=120, bev=0))
    put(st, rc["pen_b"], GNOME, shade(st, rc["pen_b"], base=120, bev=0))
    put(st, rc["pole"], IRON, shade(st, rc["pole"], base=118, bev=0.3))
    put(st, rc["chk_d"], RUBBER, shade(st, rc["chk_d"], base=110, bev=0))
    put(st, rc["chk_l"], WHITE, shade(st, rc["chk_l"], base=130, bev=0))
    put(st, rc["tyre"], RUBBER, shade(st, rc["tyre"], base=116, bev=1.0, bev_k=1.2, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(rc["hole"], (2, 2, 3), 0.9))
    put(st, rc["barrel"], RED, shade(st, rc["barrel"], base=96, bev=2.0, bev_k=1.2, light=LIGHT), outline=0.5)
    put(st, rc["lid"], WOOD_DARK, shade(st, rc["lid"], base=120, bev=0.4))
    put(st, rc["hoops"], IRON, shade(st, rc["hoops"], base=116, bev=0.6, bev_k=1.4, light=LIGHT))

    # Grass along the strip's top (none on the salt).
    gm = st.m()
    tufts(st, gm, random.Random(sx(137)), 220, 0, W, GROUND_Y - 1, GROUND_Y + 5, 2, 6, clear=4)
    gm = mul(gm, invert_l(scale_l(race, 0.95)))
    put(st, gm, GRASS, shade(st, gm, base=118, bev=0, top=16, bottom=-16, y0=GROUND_Y - 8, y1=GROUND_Y + 5,
                             terms=[st.grain(sx(138), 18)]))

    # Light: dusk ambient, a warm key, the tent's lamp.
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    pit_pool = radial(st, PIT_X - 4, BASE - 10, 26, 16, 10)
    lt = light_rgb(st, (100, 96, 126), [(key, (80, 52, 36), 0.5), (pit_pool, LANTERN, 0.45)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    solidA = A.point(lambda v: 255 if v > 200 else 0)
    rim(st, solidA, 1.1, 0, SUN, 0.26)
    st.img = add_light(st.img, rc["lamp"], LANTERN, 0.9)
    st.img = add_light(st.img, mul(blur(rc["lamp"], P(3)), A), (255, 140, 60), 0.4)
    st.img.alpha_composite(tinted(blur(rc["lamp"], P(3)), LANTERN, 0.2))
    bench_glow = mul(rc["open"], radial(st, PIT_X - 6, BASE - 10, 10, 8, 5))
    st.img = add_light(st.img, bench_glow, (255, 150, 70), 0.35)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Thousand Needles: floor

ROAD_TOP = 25.0
ROAD_BOT = 54.0


def floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    g = st.rect(st.m(), -2, FLOOR_LIP - 2.2, W + 2, 132)
    gn = st.noise(40, 8, sx(201), octaves=3, amp=0.9)
    put(st, g, DIRT, shade(st, g, base=96, bev=0, top=10, bottom=-26, y0=FLOOR_LIP, y1=128,
                           terms=[(gn, 0.8), st.grain(sx(202), 12)]), shadow=(0, -2, 3, 0.6))
    back = wavy(W, ROAD_TOP, [(0.9, 3, 0.3), (0.5, 8, 1.7), (0.3, 19, 0.6)], step=3)
    front = wavy(W, ROAD_BOT, [(1.2, 2, 1.1), (0.6, 7, 2.4), (0.3, 17, 0.2)], step=3)
    road = blur(st.poly(st.m(), back + front[::-1]), P(0.7))
    dn = st.noise(60, 10, sx(203), octaves=3, amp=0.9)
    pits = pebbles(st, sx(204), 220, ROAD_TOP, ROAD_BOT, 0.4, 0.9)
    put(st, road, DIRT, shade(st, road, base=122, bev=1.2, bev_k=0.8, light=LIGHT, top=12, bottom=-8, y0=ROAD_TOP,
                              y1=ROAD_BOT, terms=[(dn, 0.8), st.grain(sx(205), 10),
                                                  (bevel(pits, P(0.6), 1.2, light=LIGHT), 0.6),
                                                  (streaks(st, sx(206), False, 3.0), 0.4)]))
    for y, t, seed in ((30.0, 1.8, 3), (49.5, 2.4, 5)):
        rut = blur(st.line(st.m(), wavy(W, y, [(0.6, 2, seed), (0.4, 5, seed * 0.7)]), t), P(0.5))
        st.img.alpha_composite(tinted(rut, (8, 5, 4), 0.72))
        lip = sub(offset(rut, 0, P(t * 0.7)), rut)
        st.img.alpha_composite(tinted(blur(lip, P(0.4)), (150, 100, 70), 0.3))
    # Cracked hardpan: a net of cracks, wider toward the front.
    cracks = st.m()
    rc = random.Random(sx(207))
    for _ in range(70):
        x, y = rc.uniform(4, W - 4), rc.uniform(ROAD_TOP + 2, 126)
        a = rc.uniform(0, math.pi)
        pts = [(x, y)]
        for _ in range(rc.randint(2, 5)):
            a += rc.uniform(-0.8, 0.8)
            x += math.cos(a) * rc.uniform(2, 5)
            y += math.sin(a) * rc.uniform(1, 2.4)
            pts.append((x, y))
        st.line(cracks, pts, 0.4 + 0.5 * (y - 30) / 96)
    st.img.alpha_composite(tinted(blur(cracks, P(0.2)), (8, 4, 3), 0.7))
    lipc = sub(offset(cracks, 0, P(0.5)), cracks)
    st.img.alpha_composite(tinted(lipc, (150, 100, 70), 0.25))
    flags = st.m()
    rocks(st, flags, random.Random(sx(208)), 50, 0, W, 31, 44, 2.0, 3.8, clear=2, flat_k=(0.45, 0.65))
    rocks(st, flags, random.Random(sx(209)), 20, 0, W, 27, 52, 1.2, 2.4, clear=2, flat_k=(0.45, 0.7))
    st.img.alpha_composite(tinted(scale_l(blur(offset(flags, P(0.4), P(0.7)), P(0.6)), 0.8), (4, 3, 2)))
    put(st, flags, STONE, shade(st, flags, base=112, bev=1.1, bev_k=1.1, light=LIGHT,
                                terms=[st.grain(sx(210), 14), (st.noise(160, 12, sx(211), octaves=1, amp=1.0), 0.6)]))
    blades = st.m()
    grass_blades(st, blades, rnd, 900, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6.0)
    grass_blades(st, blades, rnd, 500, ROAD_BOT - 1, ROAD_BOT + 5, 3, 6.5, 0.6)
    grass_blades(st, blades, rnd, 300, ROAD_BOT + 6, 128, 3, 7, 0.7)
    put(st, blades, GRASS, shade(st, blades, base=118, bev=0.4, top=18, bottom=-24, y0=FLOOR_LIP - 6, y1=128,
                                 terms=[(gn, 0.6), st.grain(sx(212), 16)]))
    sage, sh_h = st.m(), st.m()
    rs = random.Random(sx(213))
    for _ in range(16):
        cx, cy = rs.uniform(10, W - 10), rs.uniform(WALK_Y + 6, 122)
        s = 1 + (cy - 60) / 70
        for _ in range(int(30 * s)):
            a = rs.uniform(math.pi, 2 * math.pi)
            d = math.sqrt(rs.random())
            px, py = cx + math.cos(a) * d * 7 * s, cy + math.sin(a) * d * 4 * s
            r = rs.uniform(0.5, 1.0) * s
            st.ellipse(sage, px, py, r * 1.2, r)
            st.ellipse(sh_h, px, py, r * 1.2, r, fill=rs.randint(80, 255))
    put(st, sage, SAGE, shade(st, sage, base=104, bev=0.4, bev_k=1.2, light=LIGHT, terms=[(sh_h, 0.5)]),
        shadow=(0.6, 0.8, 0.8, 0.6))
    brocks = st.m()
    rocks(st, brocks, random.Random(sx(214)), 20, 0, W, WALK_Y + 2, 124, 2.0, 4.4, clear=2, flat_k=(0.5, 0.75))
    put(st, brocks, STONE, shade(st, brocks, base=104, bev=1.2, bev_k=1.3, light=LIGHT, terms=[st.grain(sx(215), 12)]),
        shadow=(0.8, 1.0, 1.2, 0.7))

    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    st.img = light_mult(st.img, light_rgb(st, (88, 86, 112), [(key, (136, 100, 76), 0.9)]))
    rim(st, blades, 0.8, 0, SUN, 0.14, gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    A = st.img.getchannel("A")
    front_m = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front_m, A), (3, 3, 6), 0.55))
    return st.finish(transparent=True)


JOBS = [
    ("thousand_needles_far", far),
    ("thousand_needles_mid", mid),
    ("thousand_needles_floor", floor),
]
