"""Noblegarden (#94): a spring meadow outside Goldshire in the soft gold of early evening. Rolling green hills and a
windmill under a peach-and-blue sky; in front a blossoming tree hung with eggs, hedgerows in flower, a cream picket
fence, a wicker basket heaped with painted eggs beside a lit lantern post, a wheelbarrow, a birdhouse and a little
barn. Small eggs (pale blue, pink, yellow, mint and lilac, striped and dotted) hide in the grass and the flowers;
white petals drift down.

Layer                     Contents
noblegarden_far           opaque: a peach and blue evening sky with soft clouds, three rolling hills in haze, a
                          windmill (x 290), cottages, a barn and blossoming trees on the ridge.
noblegarden_mid           transparent: the egg tree (x 70), hedgerows, the fence, the basket of eggs and the
                          lantern post (x 230..400 are the landmark), a birdhouse, wheelbarrow, hay and barn,
                          pastel flowers and hidden eggs along a grassy strip, drifting petals.
noblegarden_floor         transparent lip, then meadow grass with a faint trodden track, daisies and a few eggs
                          kept off the feet line, a darker front band.
"""

import math
import random

from PIL import Image, ImageChops

from stage.elwynn import foliage, grass_blades, rim, trunk, vstrip_rgb
from stage.kit import (LAMP, P, Strip, light_mult, blur, ground_mask, mul, pebbles, profile_v, put, radial, shade, tinted)

SEED = 7420
FLOOR_GROUND = SEED + 51
FLOOR_RND = SEED + 56     # tufts, daisies and eggs
FAR_SEED = SEED + 100     # the ridges' and the trees' seed, picked among a few for the smoothest seam
FLOOR_TRACK = SEED + 44

GRASS = [(0, (8, 16, 10)), (60, (24, 44, 26)), (128, (56, 94, 46)), (190, (94, 134, 64)), (255, (146, 178, 98))]
GRASS_DK = [(0, (6, 12, 8)), (70, (18, 34, 22)), (128, (40, 70, 38)), (200, (72, 106, 54)), (255, (116, 148, 82))]
HEDGE = [(0, (6, 14, 10)), (70, (20, 42, 26)), (128, (44, 82, 44)), (200, (80, 118, 60)), (255, (126, 158, 90))]
BLOSSOM = [(0, (80, 54, 66)), (110, (196, 160, 172)), (170, (240, 214, 220)), (255, (255, 250, 246))]
PINKBL = [(0, (90, 40, 62)), (110, (214, 130, 160)), (180, (246, 184, 204)), (255, (255, 236, 240))]
BARK = [(0, (8, 6, 6)), (60, (28, 22, 20)), (128, (62, 50, 42)), (190, (98, 82, 66)), (255, (150, 130, 106))]
PICKET = [(0, (22, 16, 14)), (60, (70, 56, 46)), (128, (156, 134, 108)), (190, (200, 180, 148)), (255, (240, 226, 196))]
WICKER = [(0, (22, 12, 4)), (60, (66, 40, 16)), (128, (148, 100, 46)), (190, (196, 150, 80)), (255, (240, 206, 140))]
PLASTER = [(0, (30, 26, 36)), (80, (96, 90, 104)), (128, (150, 140, 144)), (190, (196, 180, 170)), (255, (236, 220, 200))]
THATCH = [(0, (20, 12, 6)), (60, (64, 44, 22)), (128, (126, 94, 48)), (190, (170, 136, 74)), (255, (212, 184, 118))]
BARNRED = [(0, (22, 6, 6)), (60, (70, 20, 18)), (128, (128, 42, 34)), (190, (170, 74, 56)), (255, (214, 126, 100))]
HAY = [(0, (14, 10, 4)), (60, (50, 38, 16)), (128, (120, 98, 44)), (190, (170, 146, 76)), (255, (222, 204, 130))]
IRONL = [(0, (6, 6, 8)), (60, (24, 24, 28)), (128, (58, 58, 62)), (200, (110, 108, 110)), (255, (190, 186, 180))]
EGGS = [  # pale blue, pink, yellow, mint, lilac: dusk-softened pastels
    [(0, (50, 70, 110)), (128, (150, 186, 226)), (210, (200, 224, 246)), (255, (240, 250, 255))],
    [(0, (110, 52, 76)), (128, (236, 150, 176)), (210, (250, 196, 212)), (255, (255, 240, 244))],
    [(0, (110, 90, 30)), (128, (240, 212, 112)), (210, (252, 236, 156)), (255, (255, 252, 226))],
    [(0, (40, 96, 78)), (128, (150, 224, 186)), (210, (200, 244, 218)), (255, (240, 255, 246))],
    [(0, (84, 62, 118)), (128, (190, 164, 230)), (210, (216, 198, 246)), (255, (248, 242, 255))],
]
DOTC = [(250, 240, 250), (255, 255, 255), (250, 150, 180), (140, 190, 240), (250, 214, 110)]
FLOWERS = [(248, 244, 236), (246, 168, 196), (250, 220, 110), (170, 190, 246), (196, 160, 236), (252, 190, 130)]


# ---------------------------------------------------------------- eggs

class Eggs:
    """Painted eggs: five pastel colours, each with a stripe and a dotted variant drawn over it."""

    def __init__(self, st):
        self.st = st
        self.body = [st.m() for _ in EGGS]
        self.all = st.m()
        self.stripe = st.m()
        self.band = st.m()
        self.dots = st.m()

    def add(self, x, base, s, ci, pat, rnd, tilt=0.0):
        """An egg of height ~5.4 s standing on `base` (centre x)."""
        st = self.st
        cy = base - 2.7 * s
        pts = []
        for k in range(18):
            t = k * 2 * math.pi / 18
            # an egg: wider toward the bottom
            w = 2.0 * s * (1.0 - 0.14 * math.sin(t) * -1)
            px = math.cos(t) * 2.0 * s * (1.0 + 0.16 * math.sin(t))
            py = math.sin(t) * 2.7 * s
            pts.append((x + px + py * tilt, cy + py))
        st.poly(self.body[ci], pts)
        st.poly(self.all, pts)
        if pat == 1:
            st.rect(self.stripe, x - 3 * s, cy - 0.5 * s, x + 3 * s, cy + 0.5 * s)
            st.rect(self.band, x - 3 * s, cy + 1.2 * s, x + 3 * s, cy + 1.7 * s)
        elif pat == 2:
            for k in range(4):
                st.ellipse(self.dots, x + rnd.uniform(-1.2, 1.2) * s, cy + rnd.uniform(-1.8, 1.8) * s, 0.45 * s, 0.45 * s)

    def paint(self, rnd, shadow=True):
        st = self.st
        if shadow:
            st.img.alpha_composite(tinted(blur(self.all, P(1.2)), (10, 14, 8), 0.35))
        for ci, m in enumerate(self.body):
            put(st, m, EGGS[ci], shade(st, m, base=122, bev=1.1, bev_k=1.0), outline=0.25, outline_col=(30, 30, 24),
                outline_a=0.5)
        st.img.alpha_composite(tinted(mul(self.stripe, self.all), (250, 244, 240), 0.78))
        st.img.alpha_composite(tinted(mul(self.band, self.all), (240, 120, 150), 0.7))
        st.img.alpha_composite(tinted(mul(self.dots, self.all), (252, 248, 240), 0.8))


# ---------------------------------------------------------------- far

def ridge_y(st, rnd_phase, y0, amp, x):
    """A ridge line that repeats exactly every tile: a few sines whose periods divide the tile width."""
    return y0 + amp * sum(a * math.sin(2 * math.pi * k * x / st.W + ph) for (k, a), ph in zip(
        ((3, 0.55), (7, 0.3), (13, 0.15)), rnd_phase))


def ridge(st, seed, y0, amp):
    rnd = random.Random(seed)
    ph = [rnd.uniform(0, 2 * math.pi) for _ in range(3)]
    pts = [(x, ridge_y(st, ph, y0, amp, x)) for x in range(0, st.W + 1, 4)]
    pts += [(st.W, 140), (0, 140)]
    return st.poly(st.m(), pts), ph


def windmill(st, x, base, h):
    """A small plaster windmill: a tapering tower, a dark cap and four lattice sails."""
    tower, cap, sails, door, win = st.m(), st.m(), st.m(), st.m(), st.m()
    st.poly(tower, [(x - h * 0.2, base), (x + h * 0.2, base), (x + h * 0.13, base - h), (x - h * 0.13, base - h)])
    st.poly(cap, [(x - h * 0.17, base - h), (x, base - h - h * 0.16), (x + h * 0.17, base - h)])
    hub = (x + 0.5, base - h + 2)
    for k in range(4):
        a = 0.45 + k * math.pi / 2
        c, s_ = math.cos(a), math.sin(a)
        L = h * 0.9
        st.line(sails, [hub, (hub[0] + c * L, hub[1] + s_ * L)], 0.8)
        # the lattice blade beside each arm
        p0 = (hub[0] + c * L * 0.25, hub[1] + s_ * L * 0.25)
        p1 = (hub[0] + c * L, hub[1] + s_ * L)
        nx, ny = -s_ * 3.2, c * 3.2
        st.poly(sails, [p0, p1, (p1[0] + nx, p1[1] + ny), (p0[0] + nx * 0.7, p0[1] + ny * 0.7)])
    st.rect(door, x - 2, base - 7, x + 2, base)
    st.ellipse(win, x, base - h * 0.55, 1.6, 2.2)
    return tower, cap, sails, door, win


def far():
    st = Strip(1024, 128)
    st.img = vstrip_rgb(st, [(0, (14, 20, 54)), (36, (30, 40, 86)), (66, (60, 50, 80)), (86, (116, 80, 60)),
                             (104, (66, 62, 46)), (128, (34, 46, 36))]).convert("RGBA")
    rnd = random.Random(FAR_SEED)
    # Peach clouds streaked across the sky, lit from the low sun at x 760.
    cl = mul(st.noise(9, 18, SEED + 1, amp=1.5), profile_v(st.size, P(14), P(84), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(cl, (200, 130, 120), 0.26))
    cl2 = mul(st.noise(14, 34, SEED + 2, amp=1.4), profile_v(st.size, P(40), P(92), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(cl2, (230, 170, 130), 0.14))
    st.img.alpha_composite(tinted(radial(st, 760, 94, 120, 44, 30), (255, 204, 120), 0.18))
    # Hills: three rolling ridges in haze, bluest at the back.
    for i, (y0, amp, col) in enumerate([(92, 6, (60, 84, 80)), (100, 5, (40, 64, 48)), (108, 4, (26, 48, 34))]):
        hills, ph = ridge(st, FAR_SEED + 3 + i, y0, amp)
        st.img.alpha_composite(tinted(hills, col))
        st.img.alpha_composite(tinted(rim(hills, 0.9), (236, 190, 120), 0.2 - i * 0.05))
        if i == 0:
            far_trees(st, rnd, st, ph, y0, amp)
        if i == 1:
            hamlet(st, rnd)
    fog = mul(st.noise(12, 8, SEED + 9), profile_v(st.size, P(86), P(118), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(fog, (210, 190, 150), 0.2))
    st.img.alpha_composite(tinted(st.rect(st.m(), 0, 0, st.W, 128), (8, 10, 26), 0.47))
    return st.finish(transparent=False)


def far_trees(st, rnd, _st, ph, y0, amp):
    """Little blossoming trees along the far ridge."""
    crowns, bl = st.m(), st.m()
    x = rnd.uniform(0, 12)
    while x < st.W:
        r = rnd.uniform(3.6, 6.4)
        yy = ridge_y(st, ph, y0, amp, x) + 1
        st.ellipse(crowns, x, yy - r * 0.6, r * 1.2, r)
        if rnd.random() < 0.6:
            st.ellipse(bl, x + rnd.uniform(-1, 1), yy - r * 0.9, r * 0.9, r * 0.7)
        x += rnd.uniform(14, 34)
    st.img.alpha_composite(tinted(crowns, (40, 66, 54), 0.9))
    st.img.alpha_composite(tinted(bl, (170, 124, 140), 0.7))


def hamlet(st, rnd):
    """The windmill, two cottages and a barn on the middle ridge."""
    tower, cap, sails, door, win = windmill(st, 176, 101, 38)
    st.img.alpha_composite(tinted(tower, (176, 150, 140)))
    st.img.alpha_composite(tinted(cap, (56, 44, 56)))
    st.img.alpha_composite(tinted(sails, (200, 176, 150), 0.95))
    st.img.alpha_composite(tinted(door, (60, 44, 40)))
    st.img.alpha_composite(tinted(blur(win, P(1.6)), LAMP, 0.55))
    st.img.alpha_composite(tinted(win, (255, 214, 130), 0.95))
    walls, roofs, wins, chim = st.m(), st.m(), st.m(), st.m()
    for cx, w, h in [(520, 26, 12), (566, 20, 10), (806, 24, 11), (930, 30, 12)]:
        base = 101
        st.rect(walls, cx - w / 2, base - h, cx + w / 2, base)
        st.poly(roofs, [(cx - w / 2 - 2, base - h + 1), (cx - w * 0.2, base - h - 9), (cx + w * 0.2, base - h - 9),
                        (cx + w / 2 + 2, base - h + 1)])
        st.rect(chim, cx + w * 0.22, base - h - 12, cx + w * 0.22 + 2.4, base - h - 4)
        st.rect(wins, cx - w * 0.25, base - h * 0.7, cx - w * 0.25 + 2.6, base - h * 0.7 + 3.4)
        st.rect(wins, cx + w * 0.05, base - h * 0.7, cx + w * 0.05 + 2.6, base - h * 0.7 + 3.4)
    st.img.alpha_composite(tinted(walls, (190, 164, 140)))
    st.img.alpha_composite(tinted(roofs, (112, 70, 56)))
    st.img.alpha_composite(tinted(chim, (92, 70, 64)))
    st.img.alpha_composite(tinted(rim(roofs, 0.8), (240, 190, 130), 0.35))
    st.img.alpha_composite(tinted(blur(wins, P(1.8)), LAMP, 0.5))
    st.img.alpha_composite(tinted(wins, (255, 210, 120), 0.9))
    # A barn: gambrel roof, red walls.
    bx, base = 700, 101
    barn, broof = st.m(), st.m()
    st.rect(barn, bx - 14, base - 14, bx + 14, base)
    st.poly(broof, [(bx - 16, base - 13), (bx - 11, base - 22), (bx, base - 26), (bx + 11, base - 22), (bx + 16, base - 13)])
    st.img.alpha_composite(tinted(barn, (138, 72, 60)))
    st.img.alpha_composite(tinted(broof, (78, 60, 70)))
    st.img.alpha_composite(tinted(rim(broof, 0.8), (240, 190, 130), 0.3))


# ---------------------------------------------------------------- mid

def hedge(st, H, rnd, x0, x1, base, h):
    """A flowering hedge: overlapping green puffs and a scatter of blossom."""
    green, white, pink = H
    x = x0
    while x < x1:
        r = rnd.uniform(0.5, 0.9) * h * 0.5
        st.ellipse(green, x, base - r * 0.8 + rnd.uniform(-1.5, 1.5), r * 1.3, r)
        x += r * 0.9
    st.rect(green, x0, base - h * 0.35, x1, base)
    for _ in range(int((x1 - x0) * h * 0.1)):
        bx = rnd.uniform(x0, x1)
        by = base - rnd.uniform(0.15, 0.95) * h
        st.ellipse(white if rnd.random() < 0.6 else pink, bx, by, rnd.uniform(0.8, 1.5), rnd.uniform(0.8, 1.3))


def picket_fence(st, m, x0, x1, base):
    """A cream fence: posts with caps, two rails and short pickets."""
    st.rect(m, x0, base - 14.4, x1, base - 12.6)
    st.rect(m, x0, base - 6.4, x1, base - 4.6)
    x = x0
    while x <= x1:
        st.poly(m, [(x - 1.6, base), (x - 1.6, base - 19), (x, base - 21.6), (x + 1.6, base - 19), (x + 1.6, base)])
        x += 11


def basket(st, B, x, base):
    wick, rim_m, handle, bow = B
    st.poly(wick, [(x - 17, base - 17), (x + 17, base - 17), (x + 13, base), (x - 13, base)])
    st.rect(rim_m, x - 18, base - 19, x + 18, base - 16)
    st.line(handle, [(x - 16, base - 18), (x - 14, base - 34), (x, base - 40), (x + 14, base - 34), (x + 16, base - 18)], 1.6)
    st.ellipse(bow, x + 15, base - 21, 1.8, 1.8)
    st.poly(bow, [(x + 15, base - 21), (x + 21, base - 25), (x + 21.4, base - 17)])
    st.poly(bow, [(x + 15, base - 21), (x + 9, base - 25), (x + 8.6, base - 17)])
    st.poly(bow, [(x + 14, base - 21), (x + 12, base - 11), (x + 14.6, base - 12.6), (x + 16, base - 10), (x + 16, base - 21)])


def flowers(st, rnd, n, x_lo, x_hi, base, masks):
    """Clumps of pastel blossoms on thin stems. masks: one mask per flower colour plus the stems."""
    stems, cols = masks[0], masks[1:]
    for _ in range(n):
        cx = rnd.uniform(x_lo, x_hi)
        ci = rnd.randrange(len(cols))
        for _ in range(rnd.randint(2, 5)):
            x = cx + rnd.uniform(-5, 5)
            h = rnd.uniform(4, 11)
            by = base + rnd.uniform(-1, 1.5)
            st.line(stems, [(x, by), (x + rnd.uniform(-1, 1), by - h)], 0.4)
            r = rnd.uniform(0.9, 1.5)
            st.ellipse(cols[ci], x, by - h, r, r)


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 20)
    B = 106
    # The meadow strip.
    strip = ground_mask(st, SEED + 21, 105, 2.5)
    blades = st.m()
    grass_blades(st, blades, rnd, 900, 101, 108, 2, 5, w=0.5)
    put(st, strip, GRASS, shade(st, strip, base=96, bev=1.0, terms=[st.noise(60, 8, SEED + 22), st.grain(SEED + 23, 8)]))
    # Warm evening light: a pool round the basket and the lantern.
    st.img.alpha_composite(tinted(radial(st, 300, 86, 90, 36, 22), (255, 190, 100), 0.14))
    # The egg tree: a blossoming crown on a short trunk, eggs hanging from the branches on strings.
    tm, canopy, hgt = st.m(), st.m(), st.m()
    trunk(st, tm, 70, 16, 62, B + 1, 0.0)
    put(st, tm, BARK, shade(st, tm, base=112, bev=2.4, terms=[st.noise(40, 6, SEED + 24)]), shadow=(2, 2, 3, 0.5))
    pink, white = st.m(), st.m()
    for cx, cy, rx, ry, n, r0, r1 in [(70, 46, 40, 17, 62, 4, 8), (28, 56, 16, 9, 18, 3, 6), (112, 54, 17, 9, 18, 3, 6)]:
        foliage(st, canopy, hgt, rnd, cx, cy, rx, ry, n, r0, r1)
    for _ in range(70):
        a = rnd.uniform(0, 2 * math.pi)
        d = math.sqrt(rnd.random())
        x, y = 70 + math.cos(a) * d * 44, 48 + math.sin(a) * d * 18
        st.ellipse(pink if rnd.random() < 0.4 else white, x, y, rnd.uniform(1.2, 2.2), rnd.uniform(1.0, 1.8))
    put(st, canopy, HEDGE, shade(st, canopy, base=98, bev=1.2, terms=[(hgt, 0.5), st.noise(50, 8, SEED + 25)]),
        shadow=(2, 2, 3, 0.5))
    put(st, white, BLOSSOM, shade(st, white, base=116, bev=0.8, terms=[st.noise(80, 6, SEED + 26)]))
    put(st, pink, PINKBL, shade(st, pink, base=116, bev=0.8, terms=[st.noise(80, 6, SEED + 27)]))
    eggs = Eggs(st)
    strings = st.m()
    for k, (ex, ey) in enumerate([(46, 62), (60, 66), (86, 64), (100, 60), (74, 70)]):
        st.line(strings, [(ex, ey - 7), (ex, ey - 2.4)], 0.35)
        eggs.add(ex, ey + 2, 0.82, k % 5, 1 + k % 2, rnd)

    # Hedgerows in flower, in two bands so the fence and the farm show over and between them.
    H = (st.m(), st.m(), st.m())
    for x0, x1, h in [(122, 224, 20), (440, 640, 24), (770, 880, 22), (950, 1010, 20)]:
        hedge(st, H, rnd, x0, x1, B + 1, h)
    put(st, H[0], HEDGE, shade(st, H[0], base=108, bev=2.0, terms=[st.noise(80, 10, SEED + 28), st.grain(SEED + 29, 8)]),
        shadow=(1.5, 1.5, 2.5, 0.5))
    put(st, H[1], BLOSSOM, shade(st, H[1], base=116, bev=0.8, terms=[st.noise(80, 6, SEED + 30)]))
    put(st, H[2], PINKBL, shade(st, H[2], base=116, bev=0.8, terms=[st.noise(80, 6, SEED + 31)]))

    # The picket fence, its post caps carrying three eggs, and the lantern post.
    fence = st.m()
    picket_fence(st, fence, 234, 410, B)
    put(st, fence, PICKET, shade(st, fence, base=82, bev=1.2, terms=[st.noise(30, 6, SEED + 32, amp=0.6)]),
        shadow=(1.5, 1.2, 2, 0.5))
    for ex, ci, pat in [(256, 0, 1), (322, 1, 2), (388, 3, 1)]:
        eggs.add(ex + 0.5, B - 21.4, 0.9, ci, pat, rnd)
    # the wicker basket of eggs
    Bk = (st.m(), st.m(), st.m(), st.m())
    basket(st, Bk, 288, B + 2)
    wick, rim_m, handle, bow = Bk
    put(st, handle, WICKER, shade(st, handle, base=116, bev=1.0))
    heap = [(270, 1.4, 0, 2), (278, 1.5, 1, 1), (286, 1.35, 2, 2), (294, 1.5, 3, 1), (302, 1.4, 4, 2), (308, 1.3, 1, 2),
            (274, 1.5, 3, 2), (282, 1.4, 4, 1), (290, 1.5, 0, 1), (298, 1.4, 2, 1), (278, 1.5, 2, 0)]
    beggs = Eggs(st)
    for k, (ex, s_, ci, pat) in enumerate(heap):
        beggs.add(ex + rnd.uniform(-1, 1), B - 12 - (0 if k < 6 else 5.2), s_, ci, pat, rnd, tilt=rnd.uniform(-0.2, 0.2))
    beggs.paint(rnd, shadow=False)
    put(st, wick, WICKER, shade(st, wick, base=108, bev=1.4, terms=[st.noise(60, 8, SEED + 33)]),
        shadow=(1.5, 1.5, 2, 0.6))
    wv = st.m()
    for k in range(5):
        st.line(wv, [(272 + k * 6.5, B - 15), (270 + k * 6.5, B)], 0.4)
    for k in range(3):
        st.line(wv, [(274, B - 4 - k * 4.4), (302, B - 4 - k * 4.4)], 0.4)
    st.img.alpha_composite(tinted(mul(wv, wick), (66, 40, 14), 0.6))
    put(st, rim_m, WICKER, shade(st, rim_m, base=130, bev=0.9))
    put(st, bow, PINKBL, shade(st, bow, base=126, bev=0.8))
    # lantern post
    lp, glass, frame = st.m(), st.m(), st.m()
    st.rect(lp, 345, 50, 347.6, B)
    st.line(lp, [(346, 56), (352, 53), (356, 53)], 0.9)
    st.poly(frame, [(352, 55), (356.6, 50.6), (361.2, 55)])
    st.rect(frame, 352, 64, 361.2, 66)
    st.poly(glass, [(353, 55), (360.2, 55), (360.6, 64), (352.6, 64)])
    st.img.alpha_composite(tinted(radial(st, 356.6, 60, 22, 22, 12), (255, 176, 80), 0.3))
    put(st, lp, IRONL, shade(st, lp, base=120, bev=0.8))
    put(st, frame, IRONL, shade(st, frame, base=124, bev=0.8))
    st.img.alpha_composite(tinted(glass, (255, 190, 100), 0.95))
    st.img.alpha_composite(tinted(blur(glass, P(0.8)), (255, 244, 200), 0.5))

    # A birdhouse on a pole, a wheelbarrow of eggs, hay bales and a little barn with a lit window.
    pole, bh, roof = st.m(), st.m(), st.m()
    st.rect(pole, 660, 74, 662, B)
    st.rect(bh, 652, 60, 670, 74)
    st.poly(roof, [(649, 61), (661, 51), (673, 61)])
    st.rect(pole, 646, 74, 676, 75.4)
    put(st, pole, PICKET, shade(st, pole, base=96, bev=0.8))
    put(st, bh, [(0, (30, 60, 100)), (128, (96, 150, 210)), (255, (200, 226, 250))], shade(st, bh, base=104, bev=1.2))
    put(st, roof, BARNRED, shade(st, roof, base=120, bev=1.0))
    st.img.alpha_composite(tinted(st.ellipse(st.m(), 661, 67, 2.2, 2.2), (14, 12, 20), 0.9))
    # wheelbarrow
    wb, wbw, wbh = st.m(), st.m(), st.m()
    st.poly(wb, [(690, 90), (722, 90), (716, 101), (696, 101)])
    st.line(wbh, [(722, 91), (738, 97)], 1.0)
    st.line(wbh, [(696, 101), (694, B)], 0.9)
    st.line(wbh, [(716, 101), (718, B)], 0.9)
    st.ellipse(wbw, 704, B - 3.6, 3.6, 3.6)
    put(st, wb, BARNRED, shade(st, wb, base=112, bev=1.4), shadow=(1.5, 1.5, 2, 0.5))
    put(st, wbh, PICKET, shade(st, wbh, base=100, bev=0.6))
    put(st, wbw, IRONL, shade(st, wbw, base=120, bev=0.8))
    for k, ex in enumerate([694, 701, 708, 715, 698, 711]):
        eggs.add(ex, 90.6 - (k // 4) * 4.4, 1.15, (k * 2) % 5, 1 + k % 2, rnd)
    # hay
    hay = st.m()
    for hx in (752, 770):
        st.rect(hay, hx - 8, B - 11, hx + 8, B)
        st.ellipse(hay, hx, B - 11, 8, 1.8)
    st.rect(hay, 758, B - 21, 774, B - 10)
    put(st, hay, HAY, shade(st, hay, base=112, bev=1.4, terms=[st.noise(30, 6, SEED + 34)]), shadow=(1.5, 1.5, 2, 0.5))
    hs = st.m()
    for hx in (752, 770):
        for k in range(4):
            st.line(hs, [(hx - 8, B - 9 + k * 2.6), (hx + 8, B - 9 + k * 2.6)], 0.35)
    st.img.alpha_composite(tinted(mul(hs, hay), (80, 60, 20), 0.55))
    # the little barn
    bx = 900
    bw, brf, bwin, btrim = st.m(), st.m(), st.m(), st.m()
    st.rect(bw, bx - 22, 78, bx + 22, B)
    st.poly(brf, [(bx - 26, 79), (bx - 17, 62), (bx, 54), (bx + 17, 62), (bx + 26, 79)])
    st.rect(bwin, bx - 8, 66, bx - 2, 73)
    st.rect(btrim, bx - 8, 87, bx + 8, B)
    st.line(btrim, [(bx - 8, 87), (bx + 8, B)], 0.9)
    st.line(btrim, [(bx + 8, 87), (bx - 8, B)], 0.9)
    st.rect(btrim, bx - 22, B - 1.4, bx + 22, B)
    put(st, bw, BARNRED, shade(st, bw, base=100, bev=1.6, terms=[st.noise(24, 6, SEED + 35)]), shadow=(2, 2, 3, 0.5))
    put(st, brf, [(0, (14, 10, 18)), (128, (70, 58, 74)), (255, (170, 150, 156))], shade(st, brf, base=112, bev=1.8),
        shadow=(2, 2, 3, 0.5))
    put(st, btrim, PICKET, shade(st, btrim, base=100, bev=0.8))
    st.img.alpha_composite(tinted(blur(bwin, P(2)), LAMP, 0.4))
    st.img.alpha_composite(tinted(bwin, (255, 210, 120), 0.95))

    # Dusk dims the set; the flowers, eggs and petals added after this keep their colour.
    st.img = light_mult(st.img, Image.new("RGB", st.size, (158, 164, 176)))
    # Flowers and hidden eggs in the grass.
    fm = [st.m()] + [st.m() for _ in FLOWERS]
    flowers(st, rnd, 56, 4, 1020, B, fm)
    st.img.alpha_composite(tinted(fm[0], (60, 100, 52), 0.8))
    for m, c in zip(fm[1:], FLOWERS):
        st.img.alpha_composite(tinted(m, c, 0.92))
    hid = Eggs(st)
    for _ in range(30):
        hid.add(rnd.uniform(6, 1018), B + rnd.uniform(0.2, 1.6), rnd.uniform(0.65, 0.95), rnd.randrange(5),
                rnd.randrange(3), rnd, tilt=rnd.uniform(-0.3, 0.3))
    hid.paint(rnd, shadow=False)
    eggs.paint(rnd)
    st.img.alpha_composite(tinted(strings, (230, 220, 200), 0.8))
    # Grass blades over the eggs at the strip's top edge, so they sit in the grass.
    put(st, blades, GRASS_DK, shade(st, blades, base=140, bev=0.0))
    # Petals.
    petals = st.m()
    for _ in range(46):
        x, y = rnd.uniform(0, st.W), rnd.uniform(10, 100)
        a = rnd.uniform(0, math.pi)
        r = rnd.uniform(0.9, 1.5)
        st.poly(petals, [(x - math.cos(a) * r * 1.5, y - math.sin(a) * r), (x, y - r * 0.8),
                         (x + math.cos(a) * r * 1.5, y + math.sin(a) * r), (x, y + r * 0.8)])
    st.img.alpha_composite(tinted(petals, (252, 246, 244), 0.78))
    return st.finish()


# ---------------------------------------------------------------- floor

def floor():
    st = Strip(512, 128)
    rnd = random.Random(FLOOR_RND)
    ground = ridge(st, FLOOR_GROUND, 21.5, 2.2)[0]
    put(st, ground, GRASS, shade(st, ground, base=74, bev=1.0, top=8, bottom=-52,
                                terms=[st.noise(20, 12, SEED + 42, amp=0.7), (st.noise(150, 36, SEED + 43, amp=0.5), 0.8),
                                       st.grain(SEED + 45, 13)]))
    # Mown stripes and a faint trodden track under the feet.
    stripes = st.m()
    for k in range(0, 8):
        st.rect(stripes, k * 64, 20, k * 64 + 32, 132)
    st.img.alpha_composite(tinted(mul(stripes, ground), (150, 190, 100), 0.06))
    track = ImageChops.subtract(ridge(st, FLOOR_TRACK, 56, 6)[0], ridge(st, FLOOR_TRACK + 1, 28, 5)[0])
    st.img.alpha_composite(tinted(mul(mul(track, ground), blur(st.noise(36, 12, SEED + 46), P(1))), (150, 126, 80), 0.28))
    # Grass tips along the lip and tufts across the meadow.
    tufts = st.m()
    grass_blades(st, tufts, rnd, 520, 21, 124, 2, 4, w=0.45)
    put(st, tufts, GRASS_DK, shade(st, tufts, base=120, bev=0.0, top=10, bottom=-40))
    # Daisies, buttercups and clover, thinning toward the front.
    keep = profile_v(st.size, P(40), P(112), lambda u: 255 * (1 - u))
    dm = [st.m() for _ in range(3)]
    for k in range(160):
        x, y = rnd.uniform(0, st.W), rnd.uniform(24, 118)
        st.ellipse(dm[k % 3], x, y, 0.9, 0.7)
    for m, c, a in zip(dm, [(250, 246, 236), (250, 218, 100), (246, 170, 196)], (0.7, 0.65, 0.6)):
        st.img.alpha_composite(tinted(mul(mul(m, ground), keep), c, a))
    # A few eggs tucked in the grass, away from the slot centres (x 67, 200, 333 of each 400).
    eg = Eggs(st)
    for x, y, s_, ci, pat in [(30, 50, 0.9, 0, 1), (140, 46, 0.8, 1, 2), (262, 52, 0.85, 3, 1), (368, 48, 0.9, 2, 2),
                              (448, 56, 0.8, 4, 1), (110, 30, 0.7, 2, 1), (410, 31, 0.7, 0, 2)]:
        eg.add(x, y, s_, ci, pat, rnd, tilt=rnd.uniform(-0.3, 0.3))
    eg.paint(rnd)
    stones = pebbles(st, SEED + 47, 24, 40, 115, 0.6, 1.8)
    put(st, stones, [(0, (20, 20, 20)), (128, (84, 84, 76)), (255, (170, 170, 156))],
        shade(st, stones, base=108, bev=1.0, bottom=-30))
    front = profile_v(st.size, P(48), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (6, 12, 12), 0.62))
    return st.finish()


JOBS = [("noblegarden_far", far), ("noblegarden_mid", mid), ("noblegarden_floor", floor)]
