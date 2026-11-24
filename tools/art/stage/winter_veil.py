"""Feast of Winter Veil (#73): snowy Alterac peaks under a starry dusk, a Winter Veil tree lit with coloured lights and
a star, presents piled at its foot, snow-laden pines, and the dark mouth of the Greench's cave in the hillside."""

import math
import random

from stage.elwynn import pine, rim, vstrip_rgb
from stage.kit import (LAMP, P, WOOD_DARK, Strip, ground_mask, mul, pebbles, profile_v, put, radial, shade,
                       tinted)

SEED = 7320
SNOW = [(0, (12, 16, 28)), (80, (32, 42, 62)), (128, (54, 66, 90)), (190, (94, 108, 134)), (255, (150, 164, 190))]
# The snow the enemies stand on: darker, in the blue of a winter night, so hit numbers and intents read on it.
SNOW_FLOOR = [(0, (8, 10, 20)), (80, (22, 28, 44)), (128, (36, 44, 64)), (190, (62, 72, 96)), (255, (104, 116, 142))]
ROCK = [(0, (8, 10, 16)), (90, (24, 28, 38)), (128, (40, 44, 56)), (200, (74, 78, 92)), (255, (112, 116, 128))]
NEEDLES = [(0, (2, 10, 8)), (90, (8, 30, 22)), (128, (14, 46, 32)), (200, (30, 76, 52)), (255, (64, 112, 82))]
LIGHTS = [(255, 70, 60), (255, 210, 80), (90, 200, 255), (120, 255, 140)]
WRAP = [((176, 24, 30), (255, 214, 96)), ((24, 120, 60), (240, 230, 220)), ((40, 80, 170), (255, 200, 90)),
        ((150, 40, 150), (250, 240, 240))]


def far():
    st = Strip(1024, 128)
    st.img = vstrip_rgb(st, [(0, (8, 12, 30)), (50, (22, 34, 64)), (92, (46, 54, 82)), (128, (28, 34, 52))]).convert("RGBA")
    rnd = random.Random(SEED)
    stars = st.m()
    for _ in range(120):
        x, y = rnd.uniform(0, st.W), rnd.uniform(2, 60)
        r = rnd.uniform(0.35, 0.9)
        st.ellipse(stars, x, y, r, r, fill=rnd.randint(110, 255))
    st.img.alpha_composite(tinted(stars, (220, 230, 255), 0.85))
    # The Alterac peaks: two ranges of snowy mountains, lit from the left.
    for i, (base, amp, color, k) in enumerate([(72, 40, (44, 54, 82), 1.0), (90, 28, (30, 38, 60), 1.0)]):
        m = st.m()
        pts = []
        x = 0
        peaks = rnd.randint(7, 10)
        for j in range(peaks):
            x = j * st.W / peaks
            pts.append((x, base - amp * rnd.uniform(0.4, 1.0)))
            pts.append((x + st.W / peaks / 2, base - amp * rnd.uniform(0.0, 0.35)))
        pts.append((st.W, pts[0][1]))
        st.poly(m, [(0, 130)] + pts + [(st.W, 130)])
        st.img.alpha_composite(tinted(m, color, k))
        # Snowcaps: the upper slopes lighter, fading down into the range's own colour.
        caps = mul(m, profile_v(st.size, P(base - amp), P(base - amp * 0.2), lambda u: 255 * (1 - u) ** 1.6))
        caps = mul(caps, st.noise(30, 8, SEED + 7 + i, amp=1.4))
        st.img.alpha_composite(tinted(caps, (150, 166, 198), 0.55))
        st.img.alpha_composite(tinted(rim(m, 1.0, -0.8), (200, 214, 236), 0.3))
    trees = st.m()
    for x in range(0, st.W, 9):
        h = rnd.uniform(14, 30)
        pine(st, trees, rnd, x + rnd.uniform(-3, 3), 108 + rnd.uniform(-2, 2), h, h * 0.28)
    st.rect(trees, -2, 108, st.W + 2, 130)
    st.img.alpha_composite(tinted(trees, (16, 26, 36)))
    st.img.alpha_composite(tinted(rim(trees, 0.9), (150, 170, 200), 0.28))
    haze = mul(st.noise(10, 12, SEED + 2), profile_v(st.size, P(70), P(118), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(haze, (96, 110, 146), 0.22))
    return st.finish(transparent=False)


def snowy_pine(st, masks, rnd, x, base, h):
    """A pine with snow along the top of each tier."""
    tree, snow = masks
    m = st.m()
    pine(st, m, rnd, x, base, h, h * 0.3)
    tree.paste(255, mask=m)
    snow.paste(255, mask=rim(m, 1.8))


def veil_tree(st, x, base):
    """The Winter Veil tree: a tall fir with coloured lights, garlands and a gold star on top."""
    rnd = random.Random(SEED + 30)
    tree = st.m()
    pine(st, tree, rnd, x, base, 84, 26)
    put(st, tree, NEEDLES, shade(st, tree, base=116, bev=2.4, terms=[st.noise(40, 20, SEED + 31)]), shadow=(2, 2, 3, 0.6))
    st.img.alpha_composite(tinted(rim(tree, 1.4), (190, 210, 230), 0.5))
    garland = st.m()
    for k in range(4):
        y0 = base - 70 + k * 16
        w = 6 + k * 6
        st.line(garland, [(x - w, y0 + 2), (x, y0 + 6), (x + w, y0 + 1)], 0.9)
    st.img.alpha_composite(tinted(mul(garland, tree), (232, 196, 90), 0.8))
    for k in range(26):
        u = rnd.uniform(0.12, 0.95)
        y = base - 84 + 84 * u * 0.9
        dx = (u * 24) * rnd.uniform(-0.85, 0.85)
        col = LIGHTS[k % len(LIGHTS)]
        st.img.alpha_composite(tinted(radial(st, x + dx, y, 3.2, 3.2, 2.2), col, 0.55))
        st.img.alpha_composite(tinted(st.ellipse(st.m(), x + dx, y, 0.9, 0.9), col, 1.0))
    star = st.m()
    sy = base - 86
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 6 if i % 2 == 0 else 2.6
        pts.append((x + r * math.cos(a), sy + r * math.sin(a)))
    st.poly(star, pts)
    st.img.alpha_composite(tinted(radial(st, x, sy, 14, 14, 8), (255, 214, 110), 0.5))
    st.img.alpha_composite(tinted(star, (255, 226, 120), 1.0))


def presents(st, spots, rnd):
    """Wrapped boxes: a coloured box, a lighter lid, a ribbon cross and a bow."""
    for x, base, w, h, k in spots:
        body, lid, ribbon = st.m(), st.m(), st.m()
        st.rect(body, x - w / 2, base - h, x + w / 2, base)
        st.rect(lid, x - w / 2 - 0.8, base - h - 1.6, x + w / 2 + 0.8, base - h + 1)
        st.rect(ribbon, x - 0.9, base - h - 1.6, x + 0.9, base)
        st.rect(ribbon, x - w / 2, base - h * 0.55 - 0.8, x + w / 2, base - h * 0.55 + 0.8)
        st.ellipse(ribbon, x - 1.8, base - h - 2.6, 1.8, 1.2)
        st.ellipse(ribbon, x + 1.8, base - h - 2.6, 1.8, 1.2)
        box, tie = WRAP[k % len(WRAP)]
        stops = [(0, tuple(int(c * 0.15) for c in box)), (128, box), (255, tuple(min(255, int(c * 1.5) + 30) for c in box))]
        put(st, body, stops, shade(st, body, base=118, bev=1.2), shadow=(1.5, 1, 1.5, 0.6))
        put(st, lid, stops, shade(st, lid, base=150, bev=0.8))
        st.img.alpha_composite(tinted(ribbon, tie, 0.95))


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 10)
    bank = ground_mask(st, SEED + 11, 103, 6)
    # The hillside of the Greench's cave, on the right of the first view.
    st.poly(bank, [(560, 106), (600, 72), (660, 60), (730, 66), (790, 92), (820, 106)])
    put(st, bank, SNOW, shade(st, bank, base=108, bev=1.8, terms=[st.noise(60, 12, SEED + 12)]))
    cave = st.m()
    st.ellipse(cave, 672, 98, 26, 24)
    st.rect(cave, 646, 98, 698, 108)
    rocks = st.m()
    rnd2 = random.Random(SEED + 13)
    for k in range(16):
        a = math.pi + k * math.pi / 15
        st.ellipse(rocks, 672 + 29 * math.cos(a), 98 + 26 * math.sin(a), rnd2.uniform(3.5, 6), rnd2.uniform(3, 5))
    put(st, rocks, ROCK, shade(st, rocks, base=128, bev=1.6), shadow=(1, 1, 2, 0.5))
    st.img.alpha_composite(tinted(cave, (5, 6, 12), 0.95))
    # Two eyes glinting in the dark: the Greench is home.
    for ex in (667, 677):
        st.img.alpha_composite(tinted(st.ellipse(st.m(), ex, 92, 1.2, 0.8), (190, 255, 120), 0.9))
    masks = (st.m(), st.m())
    for x, base, h in [(40, 108, 50), (96, 106, 34), (420, 108, 56), (480, 106, 38), (880, 108, 60), (950, 106, 40),
                       (1000, 108, 30)]:
        snowy_pine(st, masks, rnd, x, base, h)
    put(st, masks[0], NEEDLES, shade(st, masks[0], base=100, bev=1.6))
    st.img.alpha_composite(tinted(masks[1], (196, 210, 232), 0.8))
    veil_tree(st, 250, 106)
    presents(st, [(232, 108, 9, 7, 0), (244, 109, 7, 5, 1), (262, 108, 10, 8, 2), (274, 109, 6, 5, 3),
                  (226, 109, 6, 4, 2), (650, 109, 7, 5, 0), (700, 109, 8, 6, 1)], rnd)
    # Lanterns on posts along the road.
    posts, glass = st.m(), st.m()
    for x in (150, 360, 520, 830):
        st.rect(posts, x - 1, 70, x + 1, 108)
        st.rect(glass, x - 3, 64, x + 3, 71)
        st.img.alpha_composite(tinted(radial(st, x, 68, 16, 12, 9), LAMP, 0.35))
    put(st, posts, WOOD_DARK, shade(st, posts, base=130, bev=1))
    st.img.alpha_composite(tinted(glass, (255, 200, 110), 0.9))
    return st.finish()


def floor():
    st = Strip(512, 128)
    rnd = random.Random(SEED + 20)
    ground = ground_mask(st, SEED + 21, 21, 2)
    put(st, ground, SNOW_FLOOR, shade(st, ground, base=104, bev=1.4, top=10, bottom=-70,
                               terms=[st.noise(28, 14, SEED + 22), st.grain(SEED + 23, 6)]))
    # Footprints and sled tracks pressed into the snow.
    tracks = st.m()
    for y in (36, 41):
        st.line(tracks, [(0, y), (st.W, y + 0.5)], 0.8, fill=150)
    for _ in range(60):
        x, y = rnd.uniform(0, st.W), rnd.uniform(46, 110)
        st.ellipse(tracks, x, y, 1.6, 0.9, fill=rnd.randint(80, 160))
    st.img.alpha_composite(tinted(mul(tracks, ground), (20, 28, 48), 0.45))
    sparkle = st.m()
    for _ in range(180):
        x, y = rnd.uniform(0, st.W), rnd.uniform(24, 120)
        st.ellipse(sparkle, x, y, 0.4, 0.4, fill=rnd.randint(90, 255))
    st.img.alpha_composite(tinted(mul(sparkle, ground), (230, 240, 255), 0.6))
    stones = pebbles(st, SEED + 26, 40, 28, 115, 0.8, 3)
    put(st, stones, ROCK, shade(st, stones, base=110, bev=1.1, bottom=-30))
    front = profile_v(st.size, P(48), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (4, 6, 14), 0.55))
    return st.finish()


JOBS = [("winter_veil_far", far), ("winter_veil_mid", mid), ("winter_veil_floor", floor)]

