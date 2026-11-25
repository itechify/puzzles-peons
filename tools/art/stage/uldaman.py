"""Uldaman: red sandstone galleries, a brass map of the vault, and sentinels in their niches."""

import math
import random

from stage.kit import BRASS, Strip, add_light, ground_mask, light_mult, pebbles, put, radial, shade
from stage.redridge import sky_column
from stage.shadowfang import courses, worn

SANDSTONE = [(0, (13, 9, 9)), (70, (43, 29, 27)), (128, (78, 53, 45)),
             (205, (140, 101, 77)), (255, (186, 145, 110))]
PORPHYRY = [(0, (9, 7, 9)), (90, (35, 28, 34)), (128, (62, 42, 50)),
            (205, (112, 70, 64)), (255, (165, 108, 91))]
INLAY = [(0, (11, 24, 27)), (128, (43, 102, 105)), (255, (144, 208, 182))]
LAMP = (100, 181, 157)


def far():
    st = Strip(1024, 128)
    st.img = sky_column(st, [(0, (18, 13, 16)), (53, (32, 24, 24)), (100, (44, 30, 24)), (127, (24, 18, 19))])
    blocks, tone = courses(st, [-8 + 16 * n for n in range(10)], 1.5, 2.2, 8620, gap=1, tone_amp=17)
    blocks = worn(st, blocks, 8621, r=0.9, k=0.8)
    texture = (tone, st.noise(61, 22, 8622, amp=0.58), st.grain(8623, 8))
    put(st, blocks, SANDSTONE, shade(st, blocks, base=99, bev=2.3, top=-26, bottom=7, terms=texture))
    arch, opening, inner, seams = [st.m() for _ in range(4)]
    for x in (74, 302, 593, 854):
        st.poly(arch, [(x - 62, 119), (x - 62, 39), (x - 44, 20), (x + 44, 20),
                       (x + 62, 39), (x + 62, 119)])
        st.poly(opening, [(x - 47, 124), (x - 47, 47), (x - 31, 32), (x + 31, 32),
                          (x + 47, 47), (x + 47, 124)])
        st.poly(inner, [(x - 37, 125), (x - 37, 53), (x - 25, 44), (x + 25, 44),
                        (x + 37, 53), (x + 37, 125)])
        for dx in (-55, 55):
            for y in (48, 68, 90):
                st.line(seams, [(x + dx - 7, y), (x + dx + 7, y)], 1)
        st.rect(seams, x - 38, 26, x + 38, 28)
    put(st, arch, SANDSTONE, shade(st, arch, base=134, bev=4, top=-20, terms=texture), outline=1)
    put(st, opening, PORPHYRY, shade(st, opening, base=115, bev=3, top=-25, terms=texture))
    put(st, inner, SANDSTONE, shade(st, inner, base=70, bev=2.4, top=-24, terms=texture))
    put(st, seams, PORPHYRY, shade(st, seams, base=80, bev=0))
    return st.finish(False)


def sentinel(st, basalt, armor, eyes, x):
    # Knees locked, arms flush with the body: a statue until the vault gives the order.
    st.poly(basalt, [(x - 22, 109), (x - 18, 98), (x - 15, 76), (x - 17, 52),
                     (x - 8, 43), (x - 9, 29), (x, 24), (x + 9, 29),
                     (x + 8, 43), (x + 17, 52), (x + 15, 76), (x + 18, 98), (x + 22, 109)])
    st.poly(armor, [(x - 14, 56), (x, 47), (x + 14, 56), (x + 10, 71), (x, 77), (x - 10, 71)])
    for dx in (-1, 1):
        st.line(armor, [(x + 9 * dx, 76), (x + 11 * dx, 93), (x + 13 * dx, 100)], 3)
        st.rect(eyes, x + dx * 3 - 1, 34, x + dx * 3 + 1, 35)
    st.rect(armor, x - 26, 107, x + 26, 114)


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, 8624, 109, 2)
    texture = (st.noise(73, 19, 8625, amp=0.63), st.grain(8626, 13))
    put(st, bank, SANDSTONE, shade(st, bank, base=118, bev=2.8, terms=texture))
    alcoves, statues, armor, eyes, pedestals, disks, rim, lines, sparks = [st.m() for _ in range(9)]
    # Archaedas's floor uses x 416..816 after the sixth walk.
    for x in (74, 306, 470, 758, 876):
        st.poly(alcoves, [(x - 30, 115), (x - 30, 31), (x - 21, 17), (x + 21, 17),
                         (x + 30, 31), (x + 30, 115)])
        sentinel(st, statues, armor, eyes, x)
    for x in (194, 614, 947):
        st.poly(pedestals, [(x - 52, 116), (x - 52, 106), (x - 33, 106), (x - 29, 75),
                           (x + 29, 75), (x + 33, 106), (x + 52, 106), (x + 52, 116)])
        st.ellipse(rim, x, 60, 57, 40)
        st.ellipse(disks, x, 60, 49, 34)
        st.ellipse(lines, x, 60, 43, 28)
        st.ellipse(lines, x, 60, 41, 26, 0)
        for k in range(8):
            angle = k * math.tau / 8
            dx, dy = math.cos(angle), math.sin(angle)
            st.line(lines, [(x + 14 * dx, 60 + 9 * dy), (x + 36 * dx, 60 + 23 * dy)], 1.1)
            st.ellipse(sparks, x + 36 * dx, 60 + 23 * dy, 1.6, 1.6)
        st.poly(sparks, [(x, 51), (x + 9, 60), (x, 69), (x - 9, 60)])
    put(st, alcoves, PORPHYRY, shade(st, alcoves, base=84, bev=3.4, top=-12, terms=texture), outline=0.8)
    put(st, statues, SANDSTONE, shade(st, statues, base=122, bev=3.4, top=-9, terms=texture), outline=0.8)
    put(st, armor, PORPHYRY, shade(st, armor, base=140, bev=2.6, terms=texture), outline=0.5)
    put(st, eyes, INLAY, shade(st, eyes, base=114, bev=0))
    put(st, pedestals, SANDSTONE, shade(st, pedestals, base=119, bev=4, terms=texture), outline=0.8)
    put(st, rim, BRASS, shade(st, rim, base=124, bev=3, top=10, bottom=-28, y0=19, y1=103, terms=texture), outline=1)
    put(st, disks, PORPHYRY, shade(st, disks, base=106, bev=2.5, terms=texture))
    put(st, lines, INLAY, shade(st, lines, base=133, bev=0, terms=texture))
    put(st, sparks, INLAY, shade(st, sparks, base=164, bev=1.4))
    for x in (194, 614, 947):
        st.img = add_light(st.img, radial(st, x, 61, 50, 36, 0.84), LAMP, 0.35)
    st.img = light_mult(st.img, sky_column(st, [(0, (191, 190, 192))]).convert("RGB"))
    return st.finish()


def floor():
    st = Strip(512, 128)
    ground = ground_mask(st, 8627, 22, 1.8)
    joints = st.m()
    rng = random.Random(8628)
    for x in range(-32, 512, 64):
        tilt = rng.randint(-9, 9)
        st.line(joints, [(x, 21), (x + tilt, 56), (x + tilt * 3, 83), (x + tilt * 4, 126)], 1.4)
    for y in (30, 53, 85):
        st.line(joints, [(0, y), (512, y)], 1.1)
    texture = (st.noise(31, 10, 8629, amp=0.54), st.grain(8630, 10))
    put(st, ground, SANDSTONE, shade(st, ground, base=124, bev=2.7, top=10, bottom=-49, y0=22, terms=texture))
    front = ground_mask(st, 8631, 58, 2)
    put(st, front, PORPHYRY, shade(st, front, base=83, bev=1.8, bottom=-20, y0=58, terms=texture))
    put(st, joints, PORPHYRY, shade(st, joints, base=84, bev=0, bottom=-24, y0=22, terms=texture))
    grit = pebbles(st, 8632, 61, 24, 125, 0.5, 2)
    put(st, grit, SANDSTONE, shade(st, grit, base=98, bev=1.2, bottom=-20, y0=24, terms=texture))
    st.img = light_mult(st.img, sky_column(st, [(0, (182, 179, 181)), (62, (177, 174, 174)),
        (127, (164, 163, 167))]).convert("RGB"))
    return st.finish()


JOBS = [("uldaman_far", far), ("uldaman_mid", mid), ("uldaman_floor", floor)]
