"""Razorfen Kraul: bramble arches over a slate tunnel, with amber lamps and tangled roots underfoot."""

import random
from math import hypot

from stage.kit import (Strip, add_light, blur, ground_mask, jagged, light_mult, pebbles, put, radial, shade,
                       to_strip)

from stage.redridge import sky_column, strata

SLATE = [(0, (11, 10, 13)), (70, (30, 27, 36)), (128, (60, 50, 62)),
         (185, (104, 83, 93)), (255, (153, 130, 136))]
ROOT = [(0, (9, 7, 10)), (70, (30, 19, 26)), (128, (72, 41, 48)),
        (185, (112, 62, 66)), (255, (162, 102, 91))]
DUST = [(0, (11, 8, 10)), (70, (32, 24, 28)), (128, (65, 49, 53)),
        (185, (100, 76, 78)), (255, (148, 117, 112))]
LAMP = (249, 155, 72)


def thorn(st, roots, spikes, path, width, seed, side=1):
    rnd = random.Random(seed)
    st.line(roots, path, width)
    for (x, y), (nx, ny) in zip(path, path[1:]):
        length = hypot(nx - x, ny - y)
        if length < 6:
            continue
        tangent = ((nx - x) / length, (ny - y) / length)
        normal = (-tangent[1] * side, tangent[0] * side)
        for dist in range(4, int(length), rnd.randint(10, 15)):
            w = rnd.uniform(width * .7, width * 1.25)
            x0, y0 = x + tangent[0] * dist, y + tangent[1] * dist
            h = rnd.uniform(width * 1.35, width * 2.4)
            st.poly(spikes, [(x0 - tangent[0] * w, y0 - tangent[1] * w),
                (x0 + normal[0] * h + tangent[0] * w, y0 + normal[1] * h + tangent[1] * w),
                (x0 + tangent[0] * w, y0 + tangent[1] * w)])


def far():
    st = Strip(1024, 128)
    st.img = sky_column(st, [(0, (20, 15, 23)), (50, (36, 29, 40)), (90, (67, 47, 58)), (127, (40, 26, 35))])
    for x in (196, 525, 850):
        st.img = add_light(st.img, radial(st, x, 86, 86, 44, .8), (198, 123, 78), .31)
    walls = st.m()
    for x, w in [(35, 63), (344, 66), (671, 86), (973, 91)]:
        st.poly(walls, jagged(random.Random(x), [(x - w, 0), (x - 24, 47), (x - 7, 93), (x - 27, 126),
            (x + w, 126), (x + 19, 85), (x + 17, 46), (x + w, 0)], rounds=2, amp=3))
    put(st, walls, SLATE, shade(st, walls, base=110, bev=8, top=-24, bottom=13, y0=0,
        terms=(st.noise(29, 12, 456, amp=.48), to_strip(st, strata(st.W, st.H, 463, amp=21)), st.grain(467, 8))))
    root, spikes = st.m(), st.m()
    for x in (-76, 254, 593):
        thorn(st, root, spikes, [(x, 99), (x + 34, 53), (x + 70, 35), (x + 136, 27),
              (x + 185, 34), (x + 221, 57), (x + 247, 106)], 10, x)
    put(st, spikes, ROOT, shade(st, spikes, base=78, bev=1.6))
    put(st, root, ROOT, shade(st, root, base=95, bev=4, terms=(st.noise(106, 13, 177, amp=.32),)), outline=.8)
    return st.finish(False)


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, 211, 107, 3)
    put(st, bank, DUST, shade(st, bank, base=104, top=12, bottom=-21, y0=104, terms=(st.grain(349, 10),)))
    roots, spikes, tendrils = st.m(), st.m(), st.m()
    for x, h in [(8, 6), (268, 0), (489, 10), (751, 4)]:
        thorn(st, roots, spikes, [(x - 52, -9), (x + 2, 12 + h), (x + 45, 32 + h), (x + 73, 63 + h),
              (x + 80, 92), (x + 101, 114)], 12, x)
        thorn(st, roots, spikes, [(x + 14, 112), (x + 46, 99), (x + 72, 78), (x + 103, 66),
              (x + 125, 62)], 5, x + 7, side=-1)
        thorn(st, tendrils, spikes, [(x + 67, 76), (x + 35, 65), (x + 21, 45), (x + 15, 22)], 3, x + 42, side=-1)
    vein = st.noise(90, 26, 177, amp=.56)
    put(st, spikes, ROOT, shade(st, spikes, base=124, bev=2, terms=(vein,)), outline=.8)
    put(st, roots, ROOT, shade(st, roots, base=137, bev=4.5, terms=(vein, st.grain(183, 10))), outline=1)
    put(st, tendrils, ROOT, shade(st, tendrils, base=109, bev=1.6, terms=(vein,)))

    for x in (133, 407, 621, 890):
        sconce, flame = st.m(), st.m()
        st.line(sconce, [(x - 3, 108), (x, 84), (x + 6, 70)], 3)
        st.poly(sconce, [(x - 3, 73), (x + 13, 73), (x + 8, 78), (x + 2, 78)])
        st.poly(flame, [(x - 1, 72), (x + 1, 67), (x + 4, 65), (x + 4, 61),
                        (x + 8, 66), (x + 10, 63), (x + 12, 72)])
        put(st, sconce, DUST, shade(st, sconce, base=123, bev=1.7), outline=.7)
        st.img = add_light(st.img, blur(flame, 3), LAMP, .8)
        put(st, flame, [(0, (112, 48, 16)), (128, (209, 109, 42)), (255, (255, 216, 135))],
            shade(st, flame, base=178, bev=1, top=-20, bottom=40, y0=62, y1=75))
    return st.finish()


def floor():
    st = Strip(512, 128)
    ground = ground_mask(st, 918, 21, 2.3)
    noise = (st.noise(39, 12, 933, amp=.41), st.grain(934, 11))
    put(st, ground, DUST, shade(st, ground, base=122, bev=3, top=17, bottom=-43, y0=22, terms=noise))
    front = ground_mask(st, 919, 56, 5)
    put(st, front, SLATE, shade(st, front, base=83, top=11, bottom=-29, y0=55, terms=noise), outline=.75)
    stones = pebbles(st, 921, 114, 24, 126, .5, 2.6)
    put(st, stones, DUST, shade(st, stones, base=129, bev=1.2, bottom=-27, y0=30, terms=noise))
    roots, spikes = st.m(), st.m()
    for x, y in [(-18, 96), (87, 57), (203, 92), (343, 51), (449, 78)]:
        thorn(st, roots, spikes, [(x, y + 34), (x + 40, y + 12), (x + 69, y + 10),
              (x + 90, y + 1), (x + 124, y - 3)], 5, x, side=-1)
    put(st, spikes, ROOT, shade(st, spikes, base=83, bev=1))
    put(st, roots, ROOT, shade(st, roots, base=86, bev=2.9, terms=noise), outline=.75)
    st.img = light_mult(st.img, sky_column(st, [(0, (196, 195, 209)), (47, (196, 195, 209)),
        (61, (160, 158, 171)), (127, (155, 153, 170))]).convert("RGB"))
    return st.finish()


JOBS = [("razorfen_kraul_far", far), ("razorfen_kraul_mid", mid), ("razorfen_kraul_floor", floor)]
