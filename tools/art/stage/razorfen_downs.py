"""Razorfen Downs: a crypt carved into a frozen root cavern, with a bronze gong and bone cairns."""

import random

from stage.kit import BRASS, Strip, add_light, ground_mask, jagged, light_mult, pebbles, put, radial, shade, to_strip
from stage.razorfen_kraul import thorn
from stage.redridge import sky_column, strata
from stage.stockade import chain

STONE = [(0, (10, 9, 18)), (80, (28, 26, 46)), (128, (49, 50, 71)), (200, (88, 99, 125)),
         (255, (154, 174, 190))]
ROOT = [(0, (9, 5, 12)), (80, (35, 19, 30)), (128, (66, 35, 47)), (210, (114, 61, 70)),
        (255, (163, 92, 89))]
BONE = [(0, (20, 18, 22)), (90, (53, 49, 63)), (128, (93, 87, 96)), (220, (174, 168, 165)),
        (255, (213, 202, 185))]
ICE = (112, 176, 219)


def far():
    st = Strip(1024, 128)
    st.img = sky_column(st, [(0, (19, 13, 28)), (46, (35, 27, 50)), (92, (52, 58, 90)), (127, (24, 29, 48))])
    rock, fissures, niches = st.m(), st.m(), st.m()
    for x, w in [(8, 72), (239, 65), (475, 100), (714, 80), (956, 60)]:
        points = [(x - w, -6), (x - 24, 28), (x - 32, 69), (x - w - 9, 130),
                  (x + w, 130), (x + 16, 75), (x + 42, 41), (x + w + 13, -6)]
        st.poly(rock, jagged(random.Random(x), points, rounds=3, amp=5))
        st.line(fissures, [(x + 19, 13), (x - 9, 41), (x + 7, 68), (x - 17, 98)], 1.3)
    terrain = (st.noise(30, 9, 860, amp=0.8), to_strip(st, strata(st.W, st.H, 861, amp=21)), st.grain(862, 9))
    put(st, rock, STONE, shade(st, rock, base=103, bev=6, top=-28, bottom=13, terms=terrain), outline=1)
    put(st, fissures, STONE, shade(st, fissures, base=51, bev=0), outline=0.4)
    for x in (125, 188, 337, 538, 809, 874):
        st.poly(niches, [(x - 14, 98), (x - 14, 62), (x, 48), (x + 14, 62), (x + 14, 98)])
    put(st, niches, STONE, shade(st, niches, base=51, bev=2.4, top=-18, bottom=11, y0=47), outline=0.6)
    for x in (144, 412, 675, 872):
        st.img = add_light(st.img, radial(st, x, 102, 86, 35, 0.8), ICE, 0.32)
    return st.finish(False)


def mid():
    st = Strip(1024, 128)
    bank = ground_mask(st, 863, 107, 3)
    put(st, bank, STONE, shade(st, bank, base=112, bev=2.7, terms=(st.grain(864, 13),)))

    # The ramp loops past the gong on the main run and through its chamber in the lead-up.
    frame, ropes, rim, plate, grooves, rivets = [st.m() for _ in range(6)]
    for x in (123, 335, 560, 789):
        st.poly(frame, [(x - 52, 116), (x - 46, 43), (x - 60, 32), (x - 60, 25),
                        (x + 57, 25), (x + 60, 32), (x + 44, 44), (x + 51, 116),
                        (x + 39, 116), (x + 33, 37), (x - 36, 37), (x - 41, 116)])
        for dx in (-22, 22):
            chain(st, ropes, x + dx, 31, 57)
            st.ellipse(rivets, x + dx, 52, 2, 2)
        st.ellipse(rim, x, 73, 36, 32)
        st.ellipse(plate, x, 73, 30, 27)
        st.ellipse(grooves, x, 73, 24, 21)
        st.ellipse(grooves, x, 73, 22, 19, 0)
        st.ellipse(grooves, x, 73, 10, 8)
        st.ellipse(grooves, x, 73, 8, 6, 0)
        st.line(grooves, [(x - 9, 72), (x, 63), (x + 9, 72), (x, 83), (x - 9, 72)], 1)
        st.ellipse(rivets, x, 73, 3, 3)
    patina = (st.noise(84, 18, 865, amp=0.72), st.grain(866, 11))
    put(st, frame, ROOT, shade(st, frame, base=112, bev=4, terms=patina), outline=1)
    put(st, ropes, STONE, shade(st, ropes, base=138, bev=1.6), outline=0.7)
    put(st, rim, BRASS, shade(st, rim, base=102, bev=3.4, top=15, bottom=-30, y0=42, terms=patina), outline=1)
    put(st, plate, BRASS, shade(st, plate, base=92, bev=2, top=28, bottom=-28, y0=43, y1=105, terms=patina))
    put(st, grooves, ROOT, shade(st, grooves, base=126, bev=0))
    put(st, rivets, BRASS, shade(st, rivets, base=135, bev=2))

    roots, spikes, bones, frost = [st.m() for _ in range(4)]
    for x in (63, 221, 450, 689, 914):
        thorn(st, roots, spikes, [(x - 46, -8), (x + 9, 18), (x + 31, 52),
                                 (x + 24, 78), (x + 43, 117)], 10, x)
        rng = random.Random(x)
        for k in range(12):
            px, py = x + rng.randint(-26, 43), 113 - rng.randint(0, 7)
            size, rise = rng.randint(3, 7), rng.randint(-3, 3)
            st.line(bones, [(px - size, py), (px + size, py + rise)], 1.7)
            st.ellipse(bones, px - size, py, 1.6, 1.6)
            st.ellipse(bones, px + size, py + rise, 1.6, 1.6)
        for dx in (-26, -15, 31):
            st.poly(frost, [(x + dx - 5, 112), (x + dx + 2, 91), (x + dx + 5, 112)])
        st.img = add_light(st.img, radial(st, x, 106, 49, 28, 0.8), ICE, 0.45)
    put(st, spikes, ROOT, shade(st, spikes, base=92, bev=2))
    put(st, roots, ROOT, shade(st, roots, base=108, bev=4.2, terms=patina), outline=0.9)
    put(st, bones, BONE, shade(st, bones, base=115, bev=1.3, terms=patina), outline=0.5)
    put(st, frost, STONE, shade(st, frost, base=165, bev=2.1, top=12), outline=0.5)
    st.img = light_mult(st.img, sky_column(st, [(0, (191, 191, 199))]).convert("RGB"))
    return st.finish()


def floor():
    st = Strip(512, 128)
    frost = (st.noise(32, 12, 868, amp=0.69), st.grain(869, 14))
    ground = ground_mask(st, 870, 22, 1.8)
    put(st, ground, STONE, shade(st, ground, base=128, bev=3, top=9, bottom=-40, y0=21, terms=frost))
    front = ground_mask(st, 871, 58, 4.5)
    put(st, front, STONE, shade(st, front, base=77, bev=2, top=5, bottom=-26, y0=56, terms=frost))
    rubble = pebbles(st, 872, 105, 24, 124, 0.6, 2.4)
    put(st, rubble, BONE, shade(st, rubble, base=87, bev=1.3, bottom=-28, y0=24, terms=frost))
    cracks = st.m()
    for x, y in [(15, 40), (141, 22), (271, 43), (390, 32)]:
        st.line(cracks, [(x, y), (x + 19, y + 4), (x + 38, y + 3), (x + 58, y + 14)], 1.2)
        st.line(cracks, [(x + 19, y + 4), (x + 25, y + 12), (x + 32, y + 13)], 0.7)
    put(st, cracks, STONE, shade(st, cracks, base=74, bev=0, terms=frost))
    st.img = light_mult(st.img, sky_column(st, [(0, (179, 179, 189)), (63, (180, 180, 191)),
        (127, (170, 170, 182))]).convert("RGB"))
    return st.finish()


JOBS = [("razorfen_downs_far", far), ("razorfen_downs_mid", mid), ("razorfen_downs_floor", floor)]
