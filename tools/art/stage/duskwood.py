"""Duskwood: moonlit pines and tangled bare oaks behind the lantern road and Raven Hill graves."""

import math
import random

from stage.elwynn import grass_blades, lamp_post, rim, treeline, vstrip_rgb
from stage.kit import (DIRT, LAMP, P, Strip, blur, ground_mask, mul, pebbles, profile_v, put, radial, shade,
                       streaks, tinted)

SEED = 7016
BARK = [(0, (6, 9, 15)), (90, (16, 22, 31)), (128, (27, 34, 45)), (200, (59, 66, 76)), (255, (99, 104, 110))]
STONE = [(0, (12, 16, 21)), (85, (30, 35, 44)), (128, (56, 64, 74)), (200, (94, 104, 109)), (255, (134, 140, 146))]
MOSS = [(0, (4, 8, 10)), (85, (12, 22, 22)), (128, (21, 39, 37)), (200, (47, 66, 57)), (255, (86, 100, 86))]


def far():
    st = Strip(1024, 128)
    st.img = vstrip_rgb(st, [(0, (11, 15, 33)), (70, (29, 40, 64)), (111, (62, 77, 95)), (128, (39, 48, 67))]).convert("RGBA")
    st.img.alpha_composite(tinted(radial(st, 270, 42, 58, 43, 22), (93, 115, 161), 0.36))
    moon = st.ellipse(st.m(), 270, 42, 14, 14)
    st.img.alpha_composite(tinted(moon, (133, 158, 177), 0.7))
    clouds = mul(st.noise(9, 30, SEED, amp=1.4), profile_v(st.size, P(0), P(105), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(clouds, (48, 57, 86), 0.42))
    for i, (color, base, high) in enumerate([((43, 55, 73), 105, 45), ((30, 43, 61), 112, 68), ((21, 32, 49), 123, 79)]):
        woods = treeline(st, SEED + 1 + i, base, high / 2, high, step=(12, 30), pine_k=0.8)
        st.img.alpha_composite(tinted(woods, color))
        st.img.alpha_composite(tinted(rim(woods, 0.65), (85, 105, 126), 0.2))
    fog = mul(st.noise(11, 16, SEED + 5), profile_v(st.size, P(72), P(120), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(fog, (91, 110, 123), 0.35))
    return st.finish(transparent=False)


def dead_oak(st, mask, rnd, x, base, height, width):
    """Build a trunk and fork each branch twice, with a taper toward the tips."""
    st.poly(mask, [(x - width, base), (x - width * 0.5, base - 11), (x + 3, base - height),
                   (x + 6, base - height + 11), (x + width * 0.5, base - 13), (x + width, base)])
    for side in (-1, 1):
        for limb in range(3):
            y = base - height * (0.48 + limb * 0.18)
            reach = side * rnd.uniform(20, 40) * (1 - limb * 0.16)
            elbow = (x + reach * 0.65, y - rnd.uniform(8, 19))
            tip = (x + reach, elbow[1] - rnd.uniform(12, 24))
            st.poly(mask, [(x, y + 4), (elbow[0], elbow[1] + 2), tip, (elbow[0], elbow[1] - 2), (x, y - 3)])
            st.line(mask, [elbow, (elbow[0] + side * 5, elbow[1] - 12), (elbow[0] + side * 1, elbow[1] - 24)], 1.2)


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 10)
    earth = ground_mask(st, SEED + 11, 106, 5)
    put(st, earth, MOSS, shade(st, earth, bev=1.2, terms=[st.noise(50, 12, SEED)]))
    trunks = st.m()
    for x, y, h, w in [(18, 113, 102, 14), (129, 106, 83, 10), (315, 111, 99, 15), (447, 112, 78, 12),
                        (575, 108, 107, 14), (723, 112, 76, 11), (864, 106, 108, 17), (985, 113, 95, 13)]:
        dead_oak(st, trunks, rnd, x, y, h, w)
    put(st, trunks, BARK, shade(st, trunks, bev=4, bev_k=1.3, terms=[streaks(st, SEED + 12)]))

    stones, cuts, fence = st.m(), st.m(), st.m()
    for i, x in enumerate([41, 70, 111, 180, 213, 246, 284, 347, 388, 478, 507, 652, 690, 786, 923, 956]):
        y, w, h = rnd.uniform(94, 111), rnd.uniform(5, 9), rnd.uniform(10, 22)
        lean = rnd.uniform(-4, 4)
        st.ellipse(stones, x + lean, y - h + 5, w * 0.8, 5)
        st.poly(stones, [(x - w, y), (x + lean - w * 0.8, y - h + 5),
                        (x + lean + w * 0.8, y - h + 5), (x + w, y)])
        if i % 3 == 0:
            st.line(cuts, [(x + lean, y - h + 4), (x + lean * 0.5, y - 5)], 1)
            st.line(cuts, [(x + lean - 3, y - h + 8), (x + lean + 4, y - h + 8)], 1)
    for x0, x1 in [(33, 121), (162, 263), (335, 403), (545, 668), (762, 822), (913, 973)]:
        st.line(fence, [(x0, 98), (x1, 96)], 1.2)
        for x in range(x0, x1, 9):
            st.line(fence, [(x, 88), (x + 0.8, 108)], 1.25)
            st.poly(fence, [(x - 1.6, 90), (x, 85), (x + 1.6, 90)])
    put(st, fence, BARK, shade(st, fence, base=93, bev=1.3))
    put(st, stones, STONE, shade(st, stones, base=122, bev=2, terms=[st.grain(SEED + 13, 14)]),
        shadow=(2, 1.5, 2, 0.8))
    st.img.alpha_composite(tinted(mul(cuts, stones), (13, 19, 24), 0.72))
    lamps = {part: st.m() for part in ("foot", "iron", "glass", "frame")}
    for x, base in [(92, 108), (302, 112), (535, 109), (810, 109)]:
        lamp_post(st, lamps, x, base)
        st.img.alpha_composite(tinted(radial(st, x, 30, 19, 14, 10), (167, 82, 31), 0.32))
    for part in ("foot", "iron", "frame"):
        mask = lamps[part]
        put(st, mask, BARK, shade(st, mask, base=146, bev=1.3))
    glass = lamps["glass"]
    st.img.alpha_composite(tinted(blur(glass, P(3)), LAMP, 0.82))
    st.img.alpha_composite(tinted(glass, (241, 169, 82), 0.86))
    return st.finish()


def floor():
    st = Strip(512, 128)
    rnd = random.Random(SEED + 20)
    ground = ground_mask(st, SEED + 21, 21, 2)
    put(st, ground, DIRT, shade(st, ground, base=112, bev=1.2, top=10, bottom=-55,
                               terms=[st.noise(32, 16, SEED + 22), st.grain(SEED + 23)]))
    verge = ground_mask(st, SEED + 24, 52, 8)
    grass_blades(st, verge, rnd, 700, 51, 59, 2, 7)
    grass_blades(st, verge, rnd, 120, 20, 24, 2, 5)
    put(st, verge, MOSS, shade(st, verge, base=109, top=18, bottom=-49, terms=[st.noise(33, 10, SEED + 25)]))
    stones = pebbles(st, SEED + 26, 102, 26, 115, 0.7, 3.7)
    put(st, stones, STONE, shade(st, stones, base=93, bev=1.1, bottom=-35, terms=[st.grain(SEED + 27)]))
    return st.finish()


JOBS = [("duskwood_far", far), ("duskwood_mid", mid), ("duskwood_floor", floor)]
