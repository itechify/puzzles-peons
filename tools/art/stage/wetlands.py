"""Wetlands: rain haze over Dun Modr, reeds in black water, and a Dragonmaw camp on the raised bank."""

import math
import random

from PIL import Image, ImageChops

from stage.elwynn import grass_blades, rim, treeline, vstrip_rgb
from stage.kit import (CLOTH, DIRT, LAMP, P, WOOD_DARK, Strip, blur, ground_mask, mul, pebbles,
                       profile_v, put, radial, shade, streaks, tinted)

SEED = 7018
MOSS = [(0, (8, 12, 10)), (75, (17, 27, 22)), (128, (31, 49, 37)), (200, (64, 86, 58)), (255, (110, 129, 88))]
STONE = [(0, (9, 14, 17)), (80, (23, 33, 36)), (128, (45, 59, 59)), (200, (82, 98, 90)), (255, (127, 140, 127))]
WATER = [(0, (7, 13, 13)), (80, (15, 28, 29)), (128, (22, 45, 47)), (200, (47, 76, 75)), (255, (79, 105, 102))]


def keep(st, rnd, x, y, width):
    """Broken curtain wall, two squat towers, and a dark central arch."""
    wall, joints, gate = st.m(), st.m(), st.m()
    for left, right, top in [(x, x + 28, y - 57), (x + 23, x + width - 25, y - 37),
                             (x + width - 31, x + width, y - 66)]:
        profile = [(i, top - rnd.choice([0, 0, 3, 5])) for i in range(left, right, 7)] + [(right, top + 3)]
        st.poly(wall, [(left, y)] + profile + [(right, y)])
        for row in range(top + 2, y, 6):
            st.line(joints, [(left, row), (right, row + 0.5)], 0.8)
            for col in range(left + rnd.randint(2, 9), right, 10):
                st.line(joints, [(col, row), (col - 0.5, row + 6)], 0.7)
    center = x + width / 2
    st.ellipse(gate, center, y - 17, 11, 10)
    st.rect(gate, center - 11, y - 17, center + 11, y)
    put(st, wall, STONE, shade(st, wall, base=120, bev=2.2, terms=[st.noise(48, 18, x), st.grain(x + 2)]))
    st.img.alpha_composite(tinted(mul(wall, joints), (9, 19, 23), 0.55))
    st.img.alpha_composite(tinted(gate, (13, 23, 25), 0.9))
    st.img.alpha_composite(tinted(rim(wall, 0.7), (111, 129, 117), 0.22))


def far():
    st = Strip(1024, 128)
    st.img = vstrip_rgb(st, [(0, (24, 36, 43)), (53, (45, 61, 62)), (101, (83, 101, 89)),
                            (128, (33, 62, 55))]).convert("RGBA")
    haze = mul(st.noise(12, 22, SEED, amp=1.25), profile_v(st.size, P(0), P(123), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(haze, (93, 108, 101), 0.42))
    hills = ground_mask(st, SEED + 1, 77, 20)
    st.img.alpha_composite(tinted(hills, (45, 67, 63)))
    trees = treeline(st, SEED + 2, 105, 9, 34, step=(12, 25), pine_k=0.12, w_k=1.35)
    st.img.alpha_composite(tinted(trees, (35, 56, 52)))
    rnd = random.Random(SEED + 3)
    keep(st, rnd, 65, 110, 115)
    keep(st, rnd, 600, 112, 144)
    st.img.alpha_composite(tinted(blur(ground_mask(st, SEED + 4, 98, 8), P(6)), (77, 97, 87), 0.42))
    # Put the wrap in the open marsh, clear of the tree silhouettes and masonry.
    st.img = ImageChops.offset(st.img, int(P(12)), 0)
    st.img = ImageChops.multiply(st.img.convert("RGB"), Image.new("RGB", st.size, (206, 209, 213))).convert("RGBA")
    return st.finish(transparent=False)


def reeds(st, mask, seed, count, y0, y1, h0, h1):
    rnd = random.Random(seed)
    for _ in range(count):
        x, y, h = rnd.uniform(0, st.W), rnd.uniform(y0, y1), rnd.uniform(h0, h1)
        bend = rnd.uniform(-7, 7)
        st.line(mask, [(x, y), (x + bend * 0.3, y - h * 0.55), (x + bend, y - h)], 0.7)
        if h > 11:
            st.ellipse(mask, x + bend, y - h, 0.8, 2.3)


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, SEED + 10, 107, 8)
    reeds(st, bank, SEED + 11, 210, 101, 119, 4, 17)
    put(st, bank, MOSS, shade(st, bank, base=120, bev=1.1, terms=[st.noise(70, 9, SEED + 12)]))

    poles, hide, panels, signs, flags = st.m(), st.m(), st.m(), st.m(), st.m()
    for x, base, size in [(305, 107, 46), (384, 115, 32), (548, 109, 52), (810, 113, 60), (915, 111, 38)]:
        peak = base - size
        wing = size * 0.77
        st.poly(hide, [(x - wing, base), (x + 4, peak), (x + wing, base), (x + 4, base - 5)])
        st.poly(panels, [(x + 4, peak + 5), (x + 16, base - 3), (x - 4, base - 4)])
        st.line(poles, [(x - wing - 4, base + 2), (x + 4, peak - 4), (x + wing + 5, base + 2)], 1.8)
        st.line(poles, [(x + 4, peak - 4), (x - 2, base)], 1.3)
    for x in (241, 469, 741, 974):
        st.line(poles, [(x, 42), (x - 2, 109)], 3)
        st.line(poles, [(x - 10, 46), (x + 10, 46)], 1.8)
        st.poly(flags, [(x - 8, 47), (x + 8, 47), (x + 7, 75), (x, 82), (x - 7, 75)])
        st.line(signs, [(x - 6, 67), (x - 4, 60), (x, 65), (x + 4, 60), (x + 6, 67)], 1.6)
    put(st, hide, DIRT, shade(st, hide, base=155, bev=3, top=9, bottom=-22, terms=[streaks(st, SEED + 13)]),
        shadow=(2, 3, 3, 0.7))
    st.img.alpha_composite(tinted(panels, (20, 18, 17), 0.7))
    put(st, flags, CLOTH, shade(st, flags, base=107, bev=1.1))
    st.img.alpha_composite(tinted(mul(signs, flags), (156, 132, 91), 0.72))
    put(st, poles, WOOD_DARK, shade(st, poles, base=148, bev=1.7))
    for x in (264, 508, 869):
        st.img.alpha_composite(tinted(radial(st, x, 103, 18, 7, 8), LAMP, 0.46))
        coals = st.ellipse(st.m(), x, 104, 4.5, 1.7)
        st.img.alpha_composite(tinted(coals, (203, 101, 47), 0.73))
    return st.finish()


def floor():
    st = Strip(512, 128)
    earth = ground_mask(st, SEED + 20, 21, 2)
    put(st, earth, DIRT, shade(st, earth, base=108, top=18, bottom=-50, terms=[st.noise(45, 18, SEED + 21)]))
    water = ground_mask(st, SEED + 22, 55, 12)
    put(st, water, WATER, shade(st, water, base=117, bev=1.6, top=9, bottom=-46,
                                terms=[st.noise(19, 65, SEED + 23, amp=1.3)]))
    rng = random.Random(SEED + 24)
    ripples = st.m()
    for _ in range(198):
        x, y = rng.uniform(0, st.W), rng.uniform(50, 125)
        st.line(ripples, [(x, y), (x + rng.uniform(2, 18), y)], rng.uniform(0.3, 0.9), fill=rng.randint(25, 170))
    st.img.alpha_composite(tinted(mul(water, ripples), (93, 122, 106), 0.38))
    stones = pebbles(st, SEED + 25, 88, 23, 66, 0.7, 3.4)
    put(st, stones, STONE, shade(st, stones, base=93, bev=1.2, bottom=-25))
    rushes = st.m()
    reeds(st, rushes, SEED + 26, 173, 56, 120, 5, 21)
    grass_blades(st, rushes, rng, 230, 19, 24, 1.5, 5.5)
    put(st, rushes, MOSS, shade(st, rushes, base=113, top=12, bottom=-52, terms=[st.grain(SEED + 27)]))
    front = profile_v(st.size, P(47), P(105), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (5, 9, 11), 0.3))
    return st.finish()


JOBS = [("wetlands_far", far), ("wetlands_mid", mid), ("wetlands_floor", floor)]
