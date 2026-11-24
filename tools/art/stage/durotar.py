"""Durotar: red sandstone over a dry wash, with a watch post and thorn scrub on the near bank."""

import random

from stage.kit import (Strip, WOOD_DARK, add_light, ground_mask, jagged, light_mult, light_rgb, pebbles, put,
                       radial, shade, to_strip)
from stage.redridge import sky_column, strata, tufts

SANDSTONE = [(0, (19, 10, 10)), (70, (54, 22, 17)), (128, (112, 47, 29)),
             (183, (165, 78, 49)), (255, (222, 139, 91))]
SAND = [(0, (13, 7, 6)), (75, (48, 24, 19)), (128, (89, 47, 34)),
        (185, (132, 74, 47)), (255, (180, 116, 73))]
SURFACE = [(0, (11, 6, 5)), (75, (37, 20, 16)), (128, (73, 38, 29)),
           (185, (111, 62, 42)), (255, (154, 91, 58))]
SCRUB = [(0, (10, 8, 5)), (120, (44, 41, 22)), (255, (107, 94, 48))]
HIDE = [(0, (17, 8, 7)), (128, (101, 35, 24)), (255, (170, 72, 44))]


def far():
    st = Strip(1024, 128)
    st.img = sky_column(st, [(0, (35, 54, 67)), (48, (89, 92, 92)), (99, (189, 128, 88)), (127, (133, 80, 53))])
    st.img = add_light(st.img, radial(st, 192, 85, 178, 37, 0.8), (237, 167, 111), 0.28)
    ridge = ground_mask(st, 441, 91, 5)
    put(st, ridge, SANDSTONE, shade(st, ridge, base=139, bev=0, top=10, bottom=-24, y0=80))
    rock = st.m()
    for outline in [
        [(-50, 108), (-9, 52), (22, 37), (69, 36), (85, 47), (95, 71), (128, 98), (151, 122)],
        [(142, 115), (175, 81), (200, 77), (208, 60), (242, 57), (255, 76), (285, 97), (298, 118)],
        [(310, 121), (333, 81), (341, 62), (375, 60), (386, 36), (430, 32), (457, 51), (471, 88), (511, 115)],
        [(520, 122), (559, 69), (592, 61), (615, 38), (703, 34), (739, 67), (790, 111)],
        [(824, 128), (851, 88), (876, 81), (920, 83), (937, 99), (965, 107), (1000, 107)],
    ]:
        edge = jagged(random.Random(700 + len(outline)), outline, rounds=2, amp=2)
        st.poly(rock, edge + [(outline[-1][0], 128), (outline[0][0], 128)])
    beds = to_strip(st, strata(st.W, st.H, 707, amp=42))
    put(st, rock, SANDSTONE, shade(st, rock, base=111, bev=7, bev_k=0.75, top=23, bottom=-11,
        y0=32, terms=(beds, st.noise(46, 9, 132, amp=0.42), st.grain(120, 6))))
    st.img = light_mult(st.img, light_rgb(st, (138, 138, 145), []))
    return st.finish(False)


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, 705, 105, 4)
    put(st, bank, SAND, shade(st, bank, base=99, top=14, bottom=-23, y0=103, terms=(st.grain(708, 12),)))
    slabs = st.m()
    for x, y, w, h in [(26, 111, 57, 24), (285, 110, 82, 17), (401, 114, 70, 27), (616, 111, 92, 34), (778, 112, 34, 14)]:
        st.poly(slabs, [(x, y), (x + w * .22, y - h * .65), (x + w * .58, y - h),
                        (x + w * .83, y - h * .77), (x + w, y), (x + 4, y + 3)])
    put(st, slabs, SANDSTONE, shade(st, slabs, base=87, bev=5, terms=(to_strip(st, strata(st.W, st.H, 720)),)),
        outline=0.5)
    scrub = tufts(st, st.m(), random.Random(701), 125, 0, st.W, 103, 117, 3, 11, clear=3)
    put(st, scrub, SCRUB, shade(st, scrub, base=134, bev=0, terms=(st.noise(45, 5, 700),)))

    # A small watch post keeps the canyon recognizable at the first camera position.
    for x in (153, 560, 893):
        timber, cloth, stitch = st.m(), st.m(), st.m()
        st.line(timber, [(x, 111), (x + 3, 48)], 4)
        st.line(timber, [(x - 10, 58), (x + 34, 57)], 4)
        st.poly(cloth, [(x + 7, 60), (x + 32, 59), (x + 29, 82), (x + 34, 92), (x + 16, 85), (x + 7, 91)])
        st.line(stitch, [(x + 13, 63), (x + 15, 81), (x + 24, 77), (x + 29, 63)], 1)
        for dx, lean in [(-19, -5), (-10, 2), (42, 4), (51, -4)]:
            st.poly(timber, [(x + dx - 2, 110), (x + dx - 2 + lean, 87), (x + dx + lean, 81),
                             (x + dx + 3 + lean, 86), (x + dx + 3, 110)])
        put(st, timber, WOOD_DARK, shade(st, timber, base=129, bev=1.4), outline=0.6)
        put(st, cloth, HIDE, shade(st, cloth, base=132, top=12, bottom=-18, y0=58, y1=91), outline=0.6)
        put(st, stitch, SAND, shade(st, stitch, base=160, bev=0))
    st.img = light_mult(st.img, light_rgb(st, (175, 174, 182), []))
    return st.finish()


def dry_floor(seed, palette, growth, stems, light):
    """A rough, walkable shelf with a darker front bank. Shared by the two outdoor stages."""
    st = Strip(512, 128)
    ground = ground_mask(st, seed, 20, 2)
    terms = (st.noise(24, 8, seed + 1, amp=0.50), st.grain(seed + 2, 12))
    put(st, ground, palette, shade(st, ground, base=126, bev=3, top=15, bottom=-50, y0=23, terms=terms))
    shelf = ground_mask(st, seed + 3, 58, 4)
    put(st, shelf, palette, shade(st, shelf, base=87, top=8, bottom=-31, y0=58, terms=terms), outline=0.5)
    stones = pebbles(st, seed + 4, 100, 27, 116, 0.4, 2.4)
    put(st, stones, palette, shade(st, stones, base=121, bev=1.3, bottom=-35, y0=24, terms=terms))
    grass = tufts(st, st.m(), random.Random(seed + 5), stems, 0, 512, 57, 100, 3, 13, clear=3)
    put(st, grass, growth, shade(st, grass, base=115, bev=0, terms=terms))
    st.img = light_mult(st.img, sky_column(st, light).convert("RGB"))
    return st.finish()


def floor():
    return dry_floor(709, SURFACE, SCRUB, 83, [(0, (225, 225, 230)), (48, (225, 225, 230)),
        (64, (179, 179, 185)), (127, (159, 159, 173))])


JOBS = [("durotar_far", far), ("durotar_mid", mid), ("durotar_floor", floor)]
