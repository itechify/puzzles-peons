"""The Barrens: gold savanna, a Crossroads watchtower, thorn trees and a worn caravan track."""

import random

from stage.kit import Strip, WOOD_DARK, add_light, ground_mask, light_mult, light_rgb, put, radial, shade
from stage.durotar import dry_floor
from stage.redridge import sky_column, tufts

DUST = [(0, (19, 15, 7)), (60, (61, 47, 20)), (128, (128, 96, 48)),
        (190, (172, 133, 68)), (255, (221, 175, 94))]
GOLDGRASS = [(0, (14, 15, 7)), (60, (43, 40, 15)), (128, (87, 76, 30)),
             (190, (123, 108, 47)), (255, (181, 158, 71))]
ACACIA = [(0, (11, 12, 7)), (70, (28, 32, 15)), (128, (49, 54, 22)),
          (185, (81, 80, 30)), (255, (125, 113, 45))]


def far():
    st = Strip(1024, 128)
    st.img = sky_column(st, [(0, (55, 81, 99)), (39, (100, 128, 131)),
        (96, (205, 157, 103)), (127, (157, 113, 69))])
    st.img = add_light(st.img, radial(st, 76, 68, 160, 43, 0.72), (250, 188, 123), 0.26)
    cloud = st.m()
    for x, y, w in [(62, 49, 123), (269, 33, 110), (478, 44, 185), (773, 56, 126), (970, 31, 68)]:
        st.ellipse(cloud, x, y, w / 2, 2.5, 83)
        st.ellipse(cloud, x - 8, y - 2, w / 3, 1.5, 118)
    st.img = add_light(st.img, cloud, (195, 157, 121), 0.42)
    for seed, y, amp, tone in [(77, 89, 8, 152), (253, 99, 6, 127), (455, 110, 4, 141)]:
        ridge = ground_mask(st, seed, y, amp)
        put(st, ridge, DUST, shade(st, ridge, base=tone, bev=0, top=8, bottom=-14, y0=y,
            terms=(st.noise(17, 4, seed, amp=0.18),)))
    st.img = light_mult(st.img, light_rgb(st, (100, 104, 110), []))
    return st.finish(False)


def acacia(st, trunk, leaves, x, y, s, seed):
    rnd = random.Random(seed)
    at = lambda dx, dy: (x + dx * s, y + dy * s)
    st.line(trunk, [at(-4, 0), at(-7, -19), at(-1, -37), at(3, -61)], 4.4 * s)
    for dx, dy in [(-36, -58), (-23, -72), (13, -74), (35, -57), (47, -56)]:
        st.line(trunk, [at(-2, -31), at(dx * .55, dy + 13), at(dx, dy)], 2.2 * s)
        for j in range(9):
            px, py = at(dx + rnd.uniform(-12, 12), dy + rnd.uniform(-9, 0))
            st.ellipse(leaves, px, py, rnd.uniform(4, 14) * s, rnd.uniform(2, 5) * s)


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, 714, 106, 4)
    put(st, bank, GOLDGRASS, shade(st, bank, base=137, top=15, bottom=-24, y0=104, terms=(st.grain(713, 10),)))
    trunk, leaves = st.m(), st.m()
    for x, y, s in [(23, 106, .56), (106, 114, .9), (324, 110, .79), (530, 109, .75), (727, 114, 1.15), (944, 111, .70)]:
        acacia(st, trunk, leaves, x, y, s, x)
    put(st, trunk, WOOD_DARK, shade(st, trunk, base=102, bev=1.5), outline=0.5)
    put(st, leaves, ACACIA, shade(st, leaves, base=113, top=19, bottom=-24, y0=26, y1=75,
        terms=(st.noise(80, 16, 737, amp=0.45), st.grain(729, 9))), outline=0.5)

    # Trestle tower, leather canopy and slatted ramp.
    wood, boards, gaps, leather = st.m(), st.m(), st.m(), st.m()
    for x in (219, 600, 876):
        for dx in (-16, 16):
            st.line(wood, [(x + dx * 1.35, 109), (x + dx, 57)], 4)
        st.line(wood, [(x - 19, 100), (x + 17, 69), (x + 19, 100), (x - 17, 69)], 2)
        st.poly(boards, [(x - 26, 57), (x + 26, 57), (x + 23, 67), (x - 22, 67)])
        st.line(wood, [(x - 21, 61), (x - 21, 40)], 2.7)
        st.line(wood, [(x + 21, 61), (x + 21, 40)], 2.7)
        st.poly(leather, [(x - 29, 45), (x - 18, 35), (x + 8, 28), (x + 29, 43), (x + 20, 46), (x - 9, 43)])
        st.line(wood, [(x + 22, 63), (x + 52, 104)], 3)
        st.line(wood, [(x + 27, 62), (x + 58, 104)], 3)
        for i in range(1, 10):
            st.line(gaps, [(x + 21 + 3 * i, 62 + 4 * i), (x + 29 + 3 * i, 61 + 4 * i)], 1.2)
        st.line(gaps, [(x - 24, 61), (x + 24, 61)], 1)
    put(st, wood, WOOD_DARK, shade(st, wood, base=129, bev=1.4), outline=0.6)
    put(st, boards, WOOD_DARK, shade(st, boards, base=159, bev=2), outline=0.5)
    put(st, gaps, WOOD_DARK, shade(st, gaps, base=96, bev=0))
    put(st, leather, DUST, shade(st, leather, base=143, top=17, bottom=-21, y0=28, y1=48,
        terms=(st.noise(42, 7, 798, amp=0.46),)), outline=0.75)
    stems = tufts(st, st.m(), random.Random(724), 160, 0, 1024, 106, 119, 4, 12, clear=3)
    put(st, stems, GOLDGRASS, shade(st, stems, base=154, bev=0, terms=(st.noise(70, 6, 722),)))
    st.img = light_mult(st.img, light_rgb(st, (117, 119, 122), []))
    return st.finish()


def floor():
    return dry_floor(727, DUST, GOLDGRASS, 135, [(0, (122, 119, 122)), (48, (122, 119, 122)),
        (59, (93, 91, 97)), (127, (85, 84, 96))])


JOBS = [("barrens_far", far), ("barrens_mid", mid), ("barrens_floor", floor)]
