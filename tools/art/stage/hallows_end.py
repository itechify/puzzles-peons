"""Hallow's End (#73): Tirisfal at night under a harvest moon, Brill's roofs against the sky, the Wickerman burning
on the hill with its guardian's ground before it, jack-o'-lanterns along the road and dead oaks in the fog."""

import math
import random

from stage.duskwood import dead_oak
from stage.elwynn import grass_blades, rim, treeline, vstrip_rgb
from stage.kit import (DIRT, LAMP, P, WOOD_DARK, Strip, blur, ground_mask, mul, pebbles, profile_v, put, radial,
                       shade, streaks, tinted)

SEED = 7310
BARK = [(0, (7, 5, 10)), (90, (19, 15, 24)), (128, (31, 25, 36)), (200, (62, 52, 62)), (255, (104, 92, 96))]
GRASS = [(0, (6, 8, 6)), (85, (17, 22, 15)), (128, (30, 37, 24)), (200, (60, 64, 39)), (255, (104, 100, 62))]
PUMPKIN = [(0, (40, 10, 2)), (80, (122, 42, 6)), (128, (186, 78, 12)), (190, (232, 128, 30)), (255, (255, 196, 92))]
WICKER = [(0, (14, 8, 4)), (80, (46, 28, 12)), (128, (84, 54, 24)), (200, (136, 96, 48)), (255, (190, 150, 90))]
EMBER = (255, 132, 40)
MOON = (255, 196, 120)


def far():
    st = Strip(1024, 128)
    # A violet night going green at the horizon, like Tirisfal's plague fog.
    st.img = vstrip_rgb(st, [(0, (13, 8, 26)), (52, (34, 20, 48)), (96, (40, 52, 48)), (128, (24, 30, 28))]).convert("RGBA")
    # The harvest moon, low and orange, with its glow.
    st.img.alpha_composite(tinted(radial(st, 212, 34, 52, 44, 24), (186, 104, 46), 0.42))
    moon = st.ellipse(st.m(), 212, 34, 15, 15)
    st.img.alpha_composite(tinted(moon, MOON, 0.92))
    craters = st.m()
    for cx, cy, r in ((207, 30, 3), (217, 38, 2.4), (214, 28, 1.6), (205, 40, 1.8)):
        st.ellipse(craters, cx, cy, r, r)
    st.img.alpha_composite(tinted(mul(craters, moon), (210, 132, 70), 0.55))
    # Bats over the moon: little V shapes.
    bats = st.m()
    rnd = random.Random(SEED)
    for cx, cy in ((190, 22), (236, 30), (226, 16), (612, 24), (640, 34), (884, 18)):
        s = rnd.uniform(2.2, 3.4)
        st.poly(bats, [(cx - s * 2, cy - s * 0.6), (cx - s, cy), (cx, cy - s * 0.4), (cx + s, cy), (cx + s * 2, cy - s * 0.6),
                       (cx + s, cy + s * 0.5), (cx, cy + s * 0.2), (cx - s, cy + s * 0.5)])
    st.img.alpha_composite(tinted(bats, (10, 6, 12), 0.9))
    clouds = mul(st.noise(9, 28, SEED + 1, amp=1.3), profile_v(st.size, P(0), P(90), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(clouds, (58, 38, 72), 0.36))
    # Brill on its rise: steep roofs, a chapel spire and a few lit windows.
    town = st.m()
    windows = st.m()
    for x0, w, h, spire in ((560, 26, 30, False), (590, 20, 24, False), (614, 16, 46, True), (634, 28, 26, False),
                            (668, 22, 32, False), (900, 24, 22, False)):
        base = 96
        st.rect(town, x0, base - h * 0.55, x0 + w, base + 6)
        st.poly(town, [(x0 - 3, base - h * 0.55), (x0 + w / 2, base - h), (x0 + w + 3, base - h * 0.55)])
        if spire:
            st.poly(town, [(x0 + w / 2 - 2, base - h), (x0 + w / 2, base - h - 16), (x0 + w / 2 + 2, base - h)])
        for k in range(int(w / 9)):
            st.rect(windows, x0 + 4 + k * 9, base - h * 0.42, x0 + 7 + k * 9, base - h * 0.32)
    st.img.alpha_composite(tinted(town, (20, 16, 28)))
    st.img.alpha_composite(tinted(blur(windows, P(2)), LAMP, 0.6))
    st.img.alpha_composite(tinted(windows, (255, 196, 110), 0.85))
    for i, (color, base, high) in enumerate([((32, 30, 42), 104, 40), ((22, 22, 30), 113, 58)]):
        woods = treeline(st, SEED + 2 + i, base, high / 2, high, step=(14, 32), pine_k=0.25, gaps=((548, 700),))
        st.img.alpha_composite(tinted(woods, color))
        st.img.alpha_composite(tinted(rim(woods, 0.65), (92, 74, 110), 0.18))
    fog = mul(st.noise(11, 14, SEED + 5), profile_v(st.size, P(80), P(124), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(fog, (78, 104, 82), 0.38))
    return st.finish(transparent=False)


def wickerman(st, x, base):
    """The Wickerman: a towering figure of woven branches, arms raised, on a pyre of logs, burning at its feet."""
    body, weave, logs = st.m(), st.m(), st.m()
    h = 92
    top = base - h
    # Legs, torso, raised arms and the round head, as thick strokes of wicker.
    st.line(body, [(x - 9, base - 8), (x - 6, base - 38), (x, base - 52)], 5)
    st.line(body, [(x + 9, base - 8), (x + 6, base - 38), (x, base - 52)], 5)
    st.poly(body, [(x - 10, base - 50), (x + 10, base - 50), (x + 8, top + 18), (x - 8, top + 18)])
    st.line(body, [(x - 8, top + 22), (x - 22, top + 12), (x - 26, top - 2)], 4)
    st.line(body, [(x + 8, top + 22), (x + 22, top + 12), (x + 26, top - 2)], 4)
    st.ellipse(body, x, top + 10, 8, 9)
    for k in range(7):
        y = base - 50 + k * -6
        st.line(weave, [(x - 9, y), (x + 9, y - 2)], 0.8)
    for k in range(-2, 3):
        st.line(weave, [(x + k * 3.5, top + 18), (x + k * 3, base - 50)], 0.6)
    for k in range(6):
        y = base - 2 - k * 2.2
        st.line(logs, [(x - 22 + k * 3, y), (x + 22 - k * 3, y - 1)], 2.4)
    put(st, body, WICKER, shade(st, body, base=118, bev=2.2, terms=[streaks(st, SEED + 30)]), shadow=(2, 2, 3, 0.6))
    st.img.alpha_composite(tinted(mul(weave, body), (18, 10, 4), 0.6))
    put(st, logs, WOOD_DARK, shade(st, logs, base=120, bev=1.5))
    # Fire at its feet and climbing the legs: a hot core and a wide orange glow over the hill.
    st.img.alpha_composite(tinted(radial(st, x, base - 18, 46, 40, 22), EMBER, 0.3))
    flames = st.m()
    rnd = random.Random(SEED + 31)
    for _ in range(26):
        fx = x + rnd.uniform(-20, 20)
        fy = base - rnd.uniform(0, 6)
        fh = rnd.uniform(8, 26) * (1.2 - abs(fx - x) / 30)
        st.poly(flames, [(fx - 2.6, fy), (fx + rnd.uniform(-2, 2), fy - fh), (fx + 2.6, fy)])
    st.img.alpha_composite(tinted(blur(flames, P(1.5)), (236, 96, 20), 0.7))
    st.img.alpha_composite(tinted(blur(flames, P(0.4)), (255, 196, 100), 0.4))


def jack(st, masks, x, base, r):
    """A jack-o'-lantern: a ribbed pumpkin, a stalk, and a carved face lit from inside."""
    body, ribs, face, stalk = masks
    st.ellipse(body, x, base - r * 0.8, r * 1.15, r * 0.82)
    for k in (-0.55, 0, 0.55):
        st.line(ribs, [(x + k * r, base - r * 1.55), (x + k * r * 1.2, base - r * 0.8), (x + k * r, base - 0.4)], 0.6)
    st.rect(stalk, x - 0.9, base - r * 1.85, x + 1.1, base - r * 1.5)
    ey = base - r * 0.95
    st.poly(face, [(x - r * 0.55, ey), (x - r * 0.3, ey - r * 0.32), (x - r * 0.12, ey)])
    st.poly(face, [(x + r * 0.12, ey), (x + r * 0.3, ey - r * 0.32), (x + r * 0.55, ey)])
    my = base - r * 0.48
    st.poly(face, [(x - r * 0.6, my - r * 0.1), (x - r * 0.3, my + r * 0.12), (x, my - r * 0.05), (x + r * 0.3, my + r * 0.12),
                   (x + r * 0.6, my - r * 0.1), (x, my + r * 0.26)])


def paint_jacks(st, spots):
    masks = [st.m(), st.m(), st.m(), st.m()]
    for x, base, r in spots:
        jack(st, masks, x, base, r)
        st.img.alpha_composite(tinted(radial(st, x, base - r, r * 2.6, r * 2, r * 1.4), EMBER, 0.32))
    body, ribs, face, stalk = masks
    put(st, body, PUMPKIN, shade(st, body, base=118, bev=1.4, bottom=-30, y0=60, terms=[st.grain(SEED + 40, 8)]))
    st.img.alpha_composite(tinted(mul(ribs, body), (90, 30, 4), 0.55))
    put(st, stalk, WOOD_DARK, shade(st, stalk, base=140, bev=0.8))
    st.img.alpha_composite(tinted(blur(mul(face, body), P(1)), (255, 170, 40), 0.7))
    st.img.alpha_composite(tinted(mul(face, body), (255, 226, 120), 0.95))


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 10)
    hill = ground_mask(st, SEED + 11, 104, 6)
    st.poly(hill, [(178, 106), (232, 96), (300, 96), (352, 106)])
    put(st, hill, GRASS, shade(st, hill, base=112, bev=1.2, terms=[st.noise(60, 10, SEED + 12)]))
    trunks = st.m()
    for x, y, h, w in [(38, 110, 92, 13), (128, 107, 74, 9), (430, 110, 96, 14), (560, 108, 70, 10), (720, 111, 100, 15),
                       (860, 108, 78, 11), (975, 112, 88, 12)]:
        dead_oak(st, trunks, rnd, x, y, h, w)
    put(st, trunks, BARK, shade(st, trunks, base=110, bev=3.5, bev_k=1.2, terms=[streaks(st, SEED + 13)]))
    wickerman(st, 266, 98)
    fence = st.m()
    for x0, x1 in [(60, 170), (370, 470), (600, 700), (790, 900)]:
        st.line(fence, [(x0, 101), (x1, 99)], 1.1)
        for x in range(x0, x1, 11):
            st.line(fence, [(x, 92), (x + 1, 109)], 1.3)
    put(st, fence, BARK, shade(st, fence, base=100, bev=1.2))
    paint_jacks(st, [(104, 110, 4.5), (198, 108, 4), (342, 110, 5), (508, 111, 4.2), (650, 110, 4.8), (812, 111, 4),
                     (936, 110, 4.6)])
    return st.finish()


def floor():
    st = Strip(512, 128)
    rnd = random.Random(SEED + 20)
    ground = ground_mask(st, SEED + 21, 21, 2)
    put(st, ground, DIRT, shade(st, ground, base=104, bev=1.2, top=10, bottom=-58,
                               terms=[st.noise(32, 16, SEED + 22), st.grain(SEED + 23)]))
    verge = ground_mask(st, SEED + 24, 50, 8)
    grass_blades(st, verge, rnd, 640, 49, 57, 2, 6)
    grass_blades(st, verge, rnd, 110, 20, 24, 2, 5)
    put(st, verge, GRASS, shade(st, verge, base=104, top=16, bottom=-52, terms=[st.noise(33, 10, SEED + 25)]))
    # Fallen leaves, orange and brown, thickest at the road's edges.
    leaves = st.m()
    for _ in range(150):
        x, y = rnd.uniform(0, st.W), rnd.uniform(22, 120)
        a = rnd.uniform(0, math.pi)
        r = rnd.uniform(0.8, 1.8)
        st.poly(leaves, [(x - math.cos(a) * r * 1.8, y - math.sin(a) * r), (x, y - r * 0.6),
                         (x + math.cos(a) * r * 1.8, y + math.sin(a) * r), (x, y + r * 0.6)])
    st.img.alpha_composite(tinted(mul(leaves, ground), (150, 70, 20), 0.55))
    stones = pebbles(st, SEED + 26, 70, 26, 115, 0.7, 3.2)
    put(st, stones, DIRT, shade(st, stones, base=110, bev=1.1, bottom=-35, terms=[st.grain(SEED + 27)]))
    paint_jacks(st, [(70, 40, 3.4), (300, 44, 3.0), (452, 38, 3.2)])
    front = profile_v(st.size, P(50), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (6, 4, 10), 0.32))
    return st.finish()


JOBS = [("hallows_end_far", far), ("hallows_end_mid", mid), ("hallows_end_floor", floor)]
