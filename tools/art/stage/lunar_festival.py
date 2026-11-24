"""Lunar Festival (#73): Moonglade by night, fireworks bursting over Lake Elune'ara, the moon on the water, Nighthaven's
curved roofs, strings of red paper lanterns between posts, and the grassy shore where the elders gather."""

import math
import random

from stage.elwynn import grass_blades, rim, treeline, vstrip_rgb
from stage.kit import (DIRT, P, WOOD_DARK, Strip, blur, ground_mask, mul, pebbles, profile_v, put, radial, shade,
                       tinted)

SEED = 7330
# The floor lip's seed: picked among a few for the smoothest seam (tools/art/stage_drafts.py).
FLOOR_GROUND = SEED + 51
FLOOR_VERGE = SEED + 44
GRASS = [(0, (5, 8, 10)), (85, (12, 22, 22)), (128, (22, 40, 36)), (200, (46, 70, 56)), (255, (84, 110, 84))]
ROOF = [(0, (10, 6, 18)), (90, (30, 20, 46)), (128, (48, 32, 70)), (200, (84, 62, 110)), (255, (130, 104, 150))]
LANTERN = (236, 52, 36)
FIREWORKS = [(255, 90, 70), (255, 206, 90), (120, 230, 160), (190, 140, 255)]


def burst(st, cx, cy, r, color, seed):
    """A firework: rays out from a centre, brighter at their tips, and a soft glow."""
    rnd = random.Random(seed)
    rays = st.m()
    tips = st.m()
    n = 18
    for k in range(n):
        a = k * 2 * math.pi / n + rnd.uniform(-0.08, 0.08)
        rr = r * rnd.uniform(0.75, 1.0)
        x1, y1 = cx + math.cos(a) * rr, cy + math.sin(a) * rr
        st.line(rays, [(cx + math.cos(a) * rr * 0.35, cy + math.sin(a) * rr * 0.35), (x1, y1)], 0.5)
        st.ellipse(tips, x1, y1, 0.9, 0.9)
    st.img.alpha_composite(tinted(radial(st, cx, cy, r * 0.9, r * 0.9, r * 0.6), color, 0.18))
    st.img.alpha_composite(tinted(rays, color, 0.55))
    st.img.alpha_composite(tinted(tips, tuple(min(255, c + 60) for c in color), 0.9))


def far():
    st = Strip(1024, 128)
    st.img = vstrip_rgb(st, [(0, (8, 6, 24)), (48, (20, 16, 46)), (86, (30, 34, 66)), (128, (16, 22, 40))]).convert("RGBA")
    rnd = random.Random(SEED)
    stars = st.m()
    for _ in range(90):
        x, y = rnd.uniform(4, st.W - 4), rnd.uniform(2, 70)   # clear of the seam
        r = rnd.uniform(0.35, 0.8)
        st.ellipse(stars, x, y, r, r, fill=rnd.randint(90, 230))
    st.img.alpha_composite(tinted(stars, (230, 226, 255), 0.8))
    # The moon over the lake.
    st.img.alpha_composite(tinted(radial(st, 96, 26, 34, 30, 18), (150, 160, 230), 0.32))
    st.img.alpha_composite(tinted(st.ellipse(st.m(), 96, 26, 11, 11), (226, 230, 250), 0.92))
    for i, (cx, cy, r) in enumerate([(232, 30, 22), (330, 18, 16), (520, 26, 20), (700, 20, 18), (880, 32, 22)]):
        burst(st, cx, cy, r, FIREWORKS[i % len(FIREWORKS)], SEED + 10 + i)
    hills = ground_mask(st, SEED + 1, 82, 14)
    st.img.alpha_composite(tinted(hills, (24, 28, 52)))
    woods = treeline(st, SEED + 2, 96, 12, 34, step=(10, 22), pine_k=0.2)
    st.img.alpha_composite(tinted(woods, (14, 20, 34)))
    st.img.alpha_composite(tinted(rim(woods, 0.7), (110, 120, 190), 0.2))
    # Lake Elune'ara: a dark band with the moon's path across it.
    lake = st.m()
    st.rect(lake, -2, 104, st.W + 2, 128)
    st.img.alpha_composite(tinted(lake, (16, 24, 44)))
    path = st.m()
    for k in range(14):
        y = 106 + k * 1.5
        w = 6 + k * 1.2
        st.line(path, [(96 - w, y), (96 + w, y)], 0.5, fill=200 - k * 10)
    st.img.alpha_composite(tinted(path, (200, 206, 240), 0.6))
    ripples = mul(lake, st.noise(40, 20, SEED + 4, amp=1.2))
    st.img.alpha_composite(tinted(ripples, (60, 70, 120), 0.25))
    return st.finish(transparent=False)


def roof(st, masks, x, base, w, h):
    """A Nighthaven house: a timber body under a sweeping roof whose eaves turn up at the ends."""
    body, top, windows = masks
    st.rect(body, x - w / 2, base - h, x + w / 2, base)
    st.poly(top, [(x - w * 0.75, base - h + 2), (x - w * 0.62, base - h - 2), (x - w * 0.3, base - h - h * 0.55),
                  (x, base - h - h * 0.7), (x + w * 0.3, base - h - h * 0.55), (x + w * 0.62, base - h - 2),
                  (x + w * 0.75, base - h + 2), (x + w * 0.5, base - h), (x - w * 0.5, base - h)])
    st.rect(windows, x - w * 0.25, base - h * 0.7, x - w * 0.08, base - h * 0.35)
    st.rect(windows, x + w * 0.08, base - h * 0.7, x + w * 0.25, base - h * 0.35)


def lantern_string(st, masks, x0, x1, y, sag, n):
    """A rope between two posts with red paper lanterns hanging from it."""
    rope, lanterns, posts = masks
    pts = []
    for k in range(17):
        u = k / 16
        pts.append((x0 + (x1 - x0) * u, y + sag * 4 * u * (1 - u)))
    st.line(rope, pts, 0.6)
    for px in (x0, x1):
        st.rect(posts, px - 1.3, y - 2, px + 1.3, 110)
    for k in range(1, n + 1):
        u = k / (n + 1)
        lx, ly = x0 + (x1 - x0) * u, y + sag * 4 * u * (1 - u) + 4
        st.line(rope, [(lx, ly - 4), (lx, ly - 2)], 0.4)
        st.ellipse(lanterns, lx, ly, 3.2, 3.9)


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 20)
    shore = ground_mask(st, SEED + 21, 105, 5)
    put(st, shore, GRASS, shade(st, shore, base=114, bev=1.2, terms=[st.noise(60, 10, SEED + 22)]))
    houses = (st.m(), st.m(), st.m())
    for x, base, w, h in [(560, 106, 34, 20), (610, 104, 26, 16), (840, 106, 38, 22)]:
        roof(st, houses, x, base, w, h)
    put(st, houses[0], WOOD_DARK, shade(st, houses[0], base=118, bev=1.4))
    put(st, houses[1], ROOF, shade(st, houses[1], base=124, bev=1.8), shadow=(1, 1.5, 2, 0.6))
    st.img.alpha_composite(tinted(blur(houses[2], P(2)), (255, 170, 90), 0.5))
    st.img.alpha_composite(tinted(houses[2], (255, 210, 130), 0.85))
    # The elders' shrine on the shore: a moonstone on a stepped plinth, lit from within.
    shrine = st.m()
    sx = 286
    st.rect(shrine, sx - 16, 102, sx + 16, 107)
    st.rect(shrine, sx - 11, 97, sx + 11, 102)
    st.poly(shrine, [(sx - 6, 97), (sx - 4, 72), (sx, 66), (sx + 4, 72), (sx + 6, 97)])
    put(st, shrine, ROOF, shade(st, shrine, base=140, bev=1.6), shadow=(1.5, 1.5, 2, 0.6))
    st.img.alpha_composite(tinted(radial(st, sx, 76, 14, 18, 10), (170, 190, 255), 0.35))
    st.img.alpha_composite(tinted(st.ellipse(st.m(), sx, 78, 2.2, 4), (220, 230, 255), 0.85))
    strings = (st.m(), st.m(), st.m())
    for x0, x1, y, n in [(40, 150, 52, 4), (170, 250, 56, 3), (330, 470, 50, 5), (660, 780, 54, 4), (900, 1010, 50, 4)]:
        lantern_string(st, strings, x0, x1, y, 10, n)
    put(st, strings[2], WOOD_DARK, shade(st, strings[2], base=130, bev=1))
    st.img.alpha_composite(tinted(strings[0], (126, 96, 64), 0.85))
    lanterns = strings[1]
    st.img.alpha_composite(tinted(blur(lanterns, P(4)), (255, 80, 50), 0.55))
    put(st, lanterns, [(0, (60, 8, 6)), (128, LANTERN), (255, (255, 190, 110))],
        shade(st, lanterns, base=136, bev=0.9, light=(0.2, -0.6)))
    return st.finish()


def floor():
    st = Strip(512, 128)
    rnd = random.Random(SEED + 30)
    ground = ground_mask(st, FLOOR_GROUND, 21, 2)
    put(st, ground, DIRT, shade(st, ground, base=100, bev=1.2, top=10, bottom=-58,
                               terms=[st.noise(32, 16, SEED + 32), st.grain(SEED + 33)]))
    verge = ground_mask(st, FLOOR_VERGE, 50, 8)
    grass_blades(st, verge, rnd, 640, 49, 57, 2, 6)
    grass_blades(st, verge, rnd, 120, 20, 24, 2, 5)
    put(st, verge, GRASS, shade(st, verge, base=106, top=16, bottom=-52, terms=[st.noise(33, 10, SEED + 35)]))
    # Spent firework paper, red and gold, scattered over the grass.
    paper = st.m()
    gold = st.m()
    for k in range(110):
        x, y = rnd.uniform(3, st.W - 3), rnd.uniform(22, 118)
        st.rect(paper if k % 3 else gold, x - 0.8, y - 0.5, x + 0.8, y + 0.5)
    st.img.alpha_composite(tinted(mul(paper, ground), (170, 34, 28), 0.6))
    st.img.alpha_composite(tinted(mul(gold, ground), (210, 170, 70), 0.55))
    stones = pebbles(st, SEED + 36, 60, 26, 115, 0.7, 3.0)
    put(st, stones, DIRT, shade(st, stones, base=110, bev=1.1, bottom=-35))
    front = profile_v(st.size, P(50), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (4, 4, 12), 0.34))
    return st.finish()


JOBS = [("lunar_festival_far", far), ("lunar_festival_mid", mid), ("lunar_festival_floor", floor)]
