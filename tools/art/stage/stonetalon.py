"""Stonetalon Mountains (#88): grey-brown crags at dusk, Stonetalon Peak far off, the Venture Co. felling the forest.

Layer             Size      y    Speed  Contents
stonetalon_far    1024x128   0   0.25   opaque: a dusk sky (slate blue above, a dusty amber band low on the left where
                                        the sun has gone), long clouds lit from below, a hazy blue range, and
                                        Stonetalon Peak (x 186..342, inside floor 1's window): a tall craggy spire
                                        with the great tree on its tip. In front, grey-brown crags with pines on
                                        their shoulders and pine hills in the valleys; further on (x ~470..760) the
                                        Charred Vale: burnt snags on ashen slopes, an ember glow along the valley
                                        floor and smoke columns. Its bottom rows hide behind mid.
stonetalon_mid    1024x128   0   0.6    transparent: on a strip of trampled earth (y 104+), the Venture Co. lumber
                                        mill (x 30..266): a plank shed under a rusty corrugated roof, two iron smoke
                                        stacks with spark caps and smoke, a log conveyor up to the loft, a lit bay
                                        and windows, the company's gear sign, and a saw deck with a great circular
                                        blade in a yellow guard cutting a log. Log stacks, a clear-cut of stumps and
                                        sawdust, a parked shredder (x ~440), then the Charred Vale (x ~580..800):
                                        burnt ancients with ember cracks, ash and a fallen trunk, and the Bloodfury
                                        cliff (x ~850..950): a rock spire with harpy nests on its ledges.
stonetalon_floor   512x128  88   1.0    transparent rows 0..20 (dry grass tips), then a verge, a logging road of
                                        packed earth (ruts, sawdust, bark chips and flat stones under the feet line),
                                        and a dark front band of needles, roots, chips and stones.

The sun is down behind the left: bevels and rim lights come from the left. Warm light only from the mill and
the Charred Vale's embers.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.loch_modan import curve, grass_blades, pine, rim, rocks, tufts, vstrip_rgb, wave, wavy, wrapd
from stage.redridge import butte, strata
from stage.silverpine import root

SEED = 8400
LIGHT = (-0.8, -0.6)            # the sun just down on the left (loch_modan's helpers use the same)
SUN = (255, 176, 120)
EMBER = (255, 112, 36)
WINDOW = (255, 178, 90)

CLIFF = [(0, (7, 6, 6)), (60, (26, 22, 20)), (128, (56, 48, 42)), (180, (84, 74, 64)), (230, (120, 106, 90)),
         (255, (156, 140, 120))]
FARROCK = [(0, (14, 14, 22)), (70, (30, 30, 42)), (128, (48, 46, 58)), (180, (68, 64, 72)), (230, (94, 86, 90)),
           (255, (122, 112, 112))]
HILL = [(0, (6, 7, 6)), (60, (18, 21, 16)), (128, (38, 40, 28)), (180, (60, 58, 38)), (230, (88, 82, 56)),
        (255, (120, 110, 80))]
ASH = [(0, (5, 4, 4)), (60, (16, 14, 13)), (128, (34, 30, 28)), (180, (54, 48, 44)), (230, (80, 72, 64)),
       (255, (110, 100, 90))]
PINE = [(0, (2, 5, 6)), (60, (7, 14, 13)), (128, (16, 30, 25)), (180, (30, 46, 35)), (230, (54, 68, 50)),
        (255, (92, 100, 78))]
CHAR = [(0, (2, 2, 2)), (60, (9, 8, 8)), (128, (22, 19, 18)), (190, (42, 36, 32)), (255, (78, 68, 60))]
EARTH = [(0, (7, 6, 5)), (60, (26, 21, 16)), (128, (54, 44, 33)), (180, (84, 70, 52)), (230, (120, 102, 78)),
         (255, (160, 140, 110))]
GRASS = [(0, (6, 6, 4)), (60, (22, 22, 12)), (128, (50, 48, 26)), (180, (78, 72, 40)), (230, (110, 100, 62)),
         (255, (146, 134, 96))]
PLANK = [(0, (10, 7, 4)), (60, (34, 24, 15)), (128, (70, 52, 33)), (175, (102, 78, 50)), (220, (138, 108, 72)),
         (255, (180, 146, 104))]
SAWDUST = [(0, (16, 12, 8)), (60, (52, 40, 26)), (128, (104, 84, 56)), (190, (146, 122, 86)), (255, (196, 172, 130))]
RUST = [(0, (10, 5, 3)), (60, (38, 18, 10)), (128, (78, 40, 22)), (180, (112, 62, 34)), (230, (146, 92, 58)),
        (255, (182, 130, 92))]
STEEL = [(0, (8, 9, 11)), (60, (30, 33, 38)), (128, (70, 74, 80)), (180, (110, 114, 120)), (230, (160, 164, 168)),
         (255, (214, 216, 218))]
OCHRE = [(0, (16, 10, 2)), (60, (60, 40, 8)), (128, (126, 88, 20)), (180, (170, 124, 36)), (230, (206, 162, 66)),
         (255, (236, 204, 120))]
GRANITE = [(0, (6, 6, 8)), (60, (26, 26, 30)), (128, (58, 57, 60)), (180, (90, 87, 86)), (225, (128, 122, 116)),
           (255, (172, 164, 152))]
STICK = [(0, (8, 6, 4)), (60, (28, 21, 14)), (128, (62, 48, 32)), (190, (98, 78, 54)), (255, (140, 118, 86))]
FEATHER = [(0, (14, 4, 4)), (60, (50, 14, 12)), (128, (104, 34, 26)), (190, (150, 66, 46)), (255, (200, 120, 90))]
BONE = [(0, (10, 9, 8)), (60, (40, 38, 34)), (128, (92, 86, 74)), (180, (134, 126, 108)), (230, (174, 166, 144)),
        (255, (210, 202, 180))]


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- shared helpers (ashenvale and thousand_needles
# import some of these)

def band_x(st, c, r0, r1):
    """A tiled L mask: 255 within r0 of column c on the tile's circle, fading to 0 at r1."""
    row = Image.new("L", (st.W * S, 1), 0)
    rp = row.load()
    for xx in range(st.W * S):
        d = abs(wrapd(st.W, xx / S, c))
        rp[xx, 0] = int(255 * (1 - smoothstep(r0, r1, d)))
    return st.tile(row.resize((st.W * S, st.H * S)))


def near(W, x, c, r0, r1):
    """The same falloff as band_x, as a number for column x."""
    return 1 - smoothstep(r0, r1, abs(wrapd(W, x, c)))


def range_maps(W, H, peaks, seed, jag=1.0):
    """A distant range seen face on (1 texel per px): cones, each texel belonging to the lowest-topped cone that
    covers it (the nearest spur). Returns the silhouette and the face tone (bright on the sunward left flanks)."""
    rnd = random.Random(seed)
    n = W // 3
    jit = [rnd.uniform(-1.0, 1.0) for _ in range(n)]

    def jt(x):
        u = (x / 3.0) % n
        i = int(u)
        f = u - i
        return jit[i] + (jit[(i + 1) % n] - jit[i]) * f

    face = Image.new("L", (W, H), 128)
    fp = face.load()
    sil = []
    for x in range(W):
        xc = x + 0.5
        cones = []
        for k, (px, top, kl, kr) in enumerate(peaks):
            d = wrapd(W, xc, px)
            y0 = top + (-d * kl if d < 0 else d * kr) + jag * jt(xc + 29 * k) * (0.8 + abs(d) * 0.05)
            cones.append((y0, top, d))
        cones.sort()
        sil.append((xc, cones[0][0]))
        i, best = 0, None
        for y in range(H):
            yc = y + 0.5
            while i < len(cones) and cones[i][0] <= yc:
                if best is None or cones[i][1] > best[1]:
                    best = cones[i]
                i += 1
            if best is not None:
                fp[x, y] = int(clamp(128 - 52 * math.tanh(best[2] / 2.0), 0, 255))
    sil = [(sil[-1][0] - W, sil[-1][1])] + sil + [(sil[0][0] + W, sil[0][1])]
    return sil, face


def plume(st, rnd, x, y, rise, drift, r0, r1, n=14):
    """A smoke column (L): overlapping soft puffs from (x, y) rising `rise` texels and drifting `drift` right,
    widening as it goes."""
    m = st.m()
    for i in range(n):
        u = i / (n - 1)
        px = x + drift * u ** 1.6 + rnd.uniform(-1.2, 1.2) * (1 + 3 * u)
        py = y - rise * u
        r = r0 + (r1 - r0) * u
        st.ellipse(m, px, py, r * rnd.uniform(1.0, 1.5), r * rnd.uniform(0.7, 1.0), fill=int(255 * (1 - 0.55 * u)))
    return blur(m, P(1.6))


def snag(st, m, rnd, x, base, h, w):
    """A burnt pine: a bare tapering spike with a few broken branch stubs."""
    st.poly(m, [(x - w / 2, base), (x + w / 2, base), (x + w * 0.12, base - h), (x - w * 0.12, base - h + 1)])
    for _ in range(rnd.randint(2, 4)):
        y = base - h * rnd.uniform(0.35, 0.85)
        side = rnd.choice((-1, 1))
        ln = rnd.uniform(0.2, 0.4) * h
        st.line(m, [(x, y), (x + side * ln, y - ln * rnd.uniform(0.2, 0.6))], max(0.4, w * 0.22))


def burnt_tree(st, m, crack, rnd, x, b, h, w):
    """A burnt ancient: a thick, twisting trunk flared at the roots with a splintered top, a few broken limbs, and
    glowing cracks low in the bark (into crack)."""
    n = 12
    left, right = [], []
    ph = rnd.uniform(0, 6.28)
    for i in range(n + 1):
        u = i / n
        y = b - h * u
        ww = w * (1 - 0.55 * u) * (1 + 0.9 * (1 - u) ** 5)
        sway = 2.6 * math.sin(u * 3.2 + ph) * u
        left.append((x - ww / 2 + sway + rnd.uniform(-0.5, 0.5), y))
        right.append((x + ww / 2 + sway + rnd.uniform(-0.5, 0.5), y))
    tl, tr = left[-1], right[-1]
    tw = tr[0] - tl[0]
    top = [(tl[0] + tw * 0.15, tl[1] - 6), (tl[0] + tw * 0.35, tl[1] - 1.5), (tl[0] + tw * 0.55, tl[1] - 9),
           (tl[0] + tw * 0.75, tl[1] - 2), (tl[0] + tw * 0.9, tl[1] - 4.5)]
    st.poly(m, left + top + right[::-1])
    # Broken limbs, each a crooked two-part branch.
    for k in range(rnd.randint(3, 4)):
        u = 0.4 + 0.5 * k / 4 + rnd.uniform(-0.05, 0.05)
        y = b - h * u
        side = 1 if k % 2 else -1
        ln = rnd.uniform(0.35, 0.55) * h * (1.15 - u)
        a = rnd.uniform(0.45, 1.0)
        kx, ky = x + side * ln * 0.5 * math.cos(a - 0.3), y - ln * 0.5 * math.sin(a - 0.3)
        ex, ey = kx + side * ln * 0.5 * math.cos(a + 0.2), ky - ln * 0.5 * math.sin(a + 0.2)
        wb = w * 0.3 * (1.2 - u)
        st.line(m, [(x, y + wb), (kx, ky)], max(1.0, wb * 1.5))
        st.line(m, [(kx, ky), (ex, ey)], max(0.6, wb * 0.8))
        st.line(m, [(kx, ky), (kx + side * ln * 0.2, ky - ln * 0.32)], max(0.5, wb * 0.5))
    # Roots.
    for side in (-1, 1):
        st.poly(m, [(x + side * w * 0.3, b - 6), (x + side * w * 1.3, b + 0.5), (x + side * w * 0.5, b + 0.5)])
    # Ember cracks low on the trunk.
    for _ in range(4):
        cx = x + rnd.uniform(-w * 0.28, w * 0.28)
        cy = b - rnd.uniform(2, h * 0.3)
        pts = [(cx, cy)]
        for _ in range(rnd.randint(3, 5)):
            cx += rnd.uniform(-1.0, 1.0)
            cy -= rnd.uniform(1.5, 3.5)
            pts.append((cx, cy))
        st.line(crack, pts, rnd.uniform(0.35, 0.6))


def paint_cliff(st, pts, x0, x1, px, top, base, seed, field, gully, mat=CLIFF, tone=112, haze=None, rim_k=0.3,
                fis=True):
    """A banded cliff from its outline: strata, vertical gullies, a lit left flank and a shaded right flank split at
    the summit px, dark fissures, warm rims and an optional haze (colour, alpha)."""
    m = st.poly(st.m(), pts)
    faces = hprof_left(st, x0, x1, px)
    ero = st.noise(int(st.W * 0.3), 3, seed + 3, octaves=2, amp=0.9)
    sh = shade(st, m, base=tone, bev=1.8, bev_k=0.8, light=LIGHT, top=14, bottom=-32, y0=top, y1=base,
               terms=[(field, 0.6), (bevel(gully, P(1.0), 1.0, light=(-1, 0)), 0.8), (ero, 0.5), faces,
                      st.grain(seed + 4, 8)])
    put(st, m, mat, sh)
    if fis:
        rnd = random.Random(seed + 1)
        fm = st.m()
        for _ in range(int((x1 - x0) / 10)):
            fx = rnd.uniform(x0 + 5, x1 - 5)
            if fx % st.W < 6 or fx % st.W > st.W - 6:
                continue
            fy = top + rnd.uniform(1, (base - top) * 0.4)
            fp = [(fx, fy)]
            for _ in range(rnd.randint(3, 6)):
                fx += rnd.uniform(-1.0, 1.0)
                fy += rnd.uniform(3, 7)
                fp.append((fx, min(fy, base)))
            st.line(fm, fp, rnd.uniform(0.4, 0.75))
        st.img.alpha_composite(tinted(mul(blur(fm, P(0.25)), m), (6, 5, 5), 0.6))
    if rim_k:
        rim(st, m, 1.0, 0, SUN, rim_k)
        rim(st, m, 0, 1.0, SUN, rim_k * 0.5)
    if haze:
        st.img.alpha_composite(tinted(m, haze[0], haze[1]))
    return m


def bench_y(pts, x):
    """The y of the outline's top at x, on its near-flat stretches only (benches and caps), else None."""
    ty = None
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        if min(ax, bx) <= x <= max(ax, bx) and abs(bx - ax) > 0.5 and abs(by - ay) < abs(bx - ax) * 0.6:
            y = ay + (by - ay) * (x - ax) / (bx - ax)
            ty = y if ty is None else min(ty, y)
    return ty


# ---------------------------------------------------------------- Stonetalon: far

SUN_X = 40
PEAK_X = 262                    # Stonetalon Peak (far texels; between enemy slots at rest)
CHAR_X = 610                    # the Charred Vale on the far layer

SKY = [(0, (12, 14, 30)), (16, (20, 22, 42)), (34, (34, 34, 56)), (50, (60, 52, 70)), (62, (104, 78, 78)),
       (72, (138, 98, 76)), (84, (128, 92, 74)), (100, (90, 72, 68)), (128, (60, 52, 54))]

RANGE = [(40, 40, 0.7, 0.8), (120, 46, 0.8, 0.7), (190, 42, 0.7, 0.9), (352, 44, 0.8, 0.7), (420, 38, 0.7, 0.8),
         (500, 44, 0.8, 0.8), (570, 36, 0.7, 0.75), (650, 46, 0.8, 0.7), (720, 40, 0.75, 0.8), (800, 46, 0.8, 0.8),
         (870, 38, 0.7, 0.8), (950, 44, 0.8, 0.75), (1000, 48, 0.8, 0.9),
         (80, 56, 1.0, 0.9), (160, 58, 0.9, 1.0), (390, 56, 1.0, 0.9), (460, 60, 0.9, 1.0), (610, 56, 1.0, 1.0),
         (760, 58, 0.9, 1.0), (840, 55, 1.0, 0.9), (920, 58, 0.9, 1.0)]

# Cliff masses: (seed, x0, x1, top, base); each a stepped butte of grey-brown strata, painted back to front.
CLIFFS = [(10, -70, 40, 44, 104), (11, -20, 84, 56, 104), (12, 348, 430, 52, 104), (13, 400, 490, 60, 104),
          (14, 590, 690, 56, 104), (15, 660, 740, 62, 104), (16, 800, 880, 46, 104), (17, 850, 950, 58, 104)]


def range_peaks(seed):
    """The distant range's cones: an irregular row of tall peaks and lower spurs in front of them."""
    rnd = random.Random(seed)
    out = []
    x = 0.0
    while x < 1024 - 20:
        out.append((x, rnd.uniform(30, 48), rnd.uniform(0.55, 1.0), rnd.uniform(0.55, 1.0)))
        x += rnd.uniform(36, 90)
    x = rnd.uniform(0, 30)
    while x < 1024 - 20:
        out.append((x, rnd.uniform(50, 60), rnd.uniform(0.8, 1.3), rnd.uniform(0.8, 1.3)))
        x += rnd.uniform(40, 110)
    return out


def peak_pts(rnd):
    """Stonetalon Peak's outline: broad shoulders, then a stepped spire with near-sheer walls and a narrow tip."""
    left = [(178, 72), (196, 64), (210, 58), (222, 52), (228, 44), (232, 43), (236, 34), (241, 32), (244, 22),
            (249, 20), (252, 13), (PEAK_X - 3, 11)]
    right = [(PEAK_X + 4, 12), (PEAK_X + 7, 17), (PEAK_X + 11, 19), (PEAK_X + 13, 28), (PEAK_X + 18, 30),
             (PEAK_X + 21, 40), (PEAK_X + 27, 42), (PEAK_X + 32, 50), (PEAK_X + 46, 56), (PEAK_X + 62, 62),
             (PEAK_X + 80, 70)]
    pts = jagged(rnd, left + right, rounds=2, amp=0.9, decay=0.55)
    return pts + [(PEAK_X + 80, 112), (178, 112)]


def crag_pts(rnd, px, top, x0, x1, base=112):
    """A crag's outline: a broken summit, two stepped flanks."""
    pts = [(x0, base - 22), (x0 + (px - x0) * 0.25, base - 22 - (base - 22 - top) * 0.35),
           (x0 + (px - x0) * 0.55, top + (base - top) * 0.3), (x0 + (px - x0) * 0.8, top + 6), (px, top),
           (px + (x1 - px) * 0.18, top + 3), (px + (x1 - px) * 0.4, top + (base - top) * 0.22),
           (px + (x1 - px) * 0.7, top + (base - top) * 0.45), (x1, base - 20)]
    return jagged(rnd, pts, rounds=4, amp=2.6, decay=0.55) + [(x1, base), (x0, base)]


def far():
    st = Strip(1024, 128)
    W = st.W
    st.img = vstrip_rgb(st, SKY).convert("RGBA")
    glow = radial(st, SUN_X, 74, 240, 36, 46)
    st.img = add_light(st.img, glow, (110, 60, 30), 0.55)
    # Long clouds lit from below on the sun side.
    cn = st.noise(10, 7, sx(1), octaves=4, amp=1.0)
    band = profile_v(st.size, P(10), P(60), lambda u: 255 * math.sin(math.pi * u) ** 1.3)
    cm = blur(mul(cn.point(lambda v: int(clamp((v - 142) * 4, 0, 255))), band), P(1.0))
    st.img.alpha_composite(tinted(cm, (46, 44, 66), 0.6))
    under = sub(cm, offset(cm, 0, P(-2.0)))
    st.img = add_light(st.img, mul(blur(under, P(0.8)), ImageChops.lighter(glow, flat(st.size, 60))),
                       (150, 92, 70), 0.45)

    # The hazy range behind everything.
    sil, face = range_maps(W, st.H, range_peaks(sx(12)), sx(2), jag=1.6)
    rng = st.poly(st.m(), sil + [(W + 2, 130), (-2, 130)])
    face_t = st.tile(face.resize((W * S, st.H * S), Image.BICUBIC))
    gul = st.noise(int(W / 4), 2, sx(3), octaves=2, amp=1.0)
    put(st, rng, FARROCK, shade(st, rng, base=100, bev=0, top=6, bottom=-20, y0=36, y1=80,
                                terms=[(face_t, 0.8), (bevel(gul, P(1.0), 0.8, light=(-1, 0)), 0.5),
                                       st.grain(sx(4), 6)]))
    rim(st, rng, 0.8, 0.6, SUN, 0.16)
    st.img.alpha_composite(tinted(mul(rng, profile_v(st.size, P(44), P(80), lambda u: 255 * u)), (64, 62, 86), 0.4))

    # Stonetalon Peak and the great tree on its tip.
    rnd = random.Random(sx(5))
    pk = peak_pts(rnd)
    field_far = to_strip(st, strata(W, 128, sx(14), gap=(1.6, 3.6), amp=18, ledge_k=0.35))
    gully_far = st.noise(int(W * 0.12), 2, sx(15), octaves=2, amp=1.0)
    pm = paint_cliff(st, pk, 178, PEAK_X + 80, PEAK_X, 10, 100, sx(6), field_far, gully_far, mat=FARROCK, tone=116,
                     rim_k=0.34)
    st.img.alpha_composite(tinted(mul(pm, profile_v(st.size, P(30), P(84), lambda u: 255 * u)), (60, 58, 84), 0.45))
    tree, trunk = st.m(), st.m()
    st.line(trunk, [(PEAK_X - 0.5, 12), (PEAK_X - 1.2, 6.5)], 0.9)
    tr = random.Random(sx(9))
    for _ in range(14):
        a = tr.uniform(math.pi * 1.05, math.pi * 1.95)
        d = tr.uniform(0, 1) ** 0.7
        st.ellipse(tree, PEAK_X - 1 + math.cos(a) * 8 * d, 6 + math.sin(a) * 3.5 * d, tr.uniform(1.6, 2.8),
                   tr.uniform(1.0, 1.6))
    put(st, trunk, CHAR, shade(st, trunk, base=110, bev=0))
    put(st, tree, PINE, shade(st, tree, base=96, bev=0.6, bev_k=1.0, light=LIGHT, terms=[st.grain(sx(11), 14)]))
    st.img.alpha_composite(tinted(tree, (40, 40, 64), 0.3))
    rim(st, tree, 0.6, 0.3, SUN, 0.22)

    # Banded cliffs, with pines on their benches (burnt snags in the Vale).
    charx = band_x(st, CHAR_X, 120, 190)
    field = to_strip(st, strata(W, 128, sx(16), gap=(2.0, 5.0), amp=22, ledge_k=0.35))
    gully = st.noise(int(W * 0.1), 2, sx(17), octaves=2, amp=1.0)
    for seed, x0, x1, top, base in CLIFFS:
        r = random.Random(sx(seed))
        pts = butte(r, x0, x1, top, base, steps=3, talus=0.25, jag=1.8, bench=(2.0, 6.0))
        m = paint_cliff(st, pts, x0, x1, (x0 + x1) / 2 - (x1 - x0) * 0.1, top, base, sx(seed + 20), field, gully,
                        tone=110, haze=((44, 44, 66), 0.26), rim_k=0.26)
        st.img.alpha_composite(tinted(mul(m, charx), (6, 5, 5), 0.5))
        trees, sn = st.m(), st.m()
        x = x0 + 4
        while x < x1 - 4:
            ty = bench_y(pts, x)
            if ty is not None and r.random() < 0.7:
                h = r.uniform(3.5, 6.5)
                if near(W, x, CHAR_X, 110, 150) > 0.5:
                    snag(st, sn, r, x, ty + 1.2, h, 0.7)
                else:
                    pine(st, trees, None, r, x, ty + 1.5, h, h * 0.32)
            x += r.uniform(1.8, 4.5)
        put(st, trees, PINE, shade(st, trees, base=100, bev=0.5, bev_k=1.0, light=LIGHT,
                                   terms=[st.grain(sx(seed + 30), 12)]))
        put(st, sn, CHAR, shade(st, sn, base=108, bev=0))
        st.img.alpha_composite(tinted(trees, (40, 44, 70), 0.2))

    # Pine hills in the valleys; in the Charred Vale the pines are burnt snags on ash.
    HA = [(3.0, 3, 0.4), (2.0, 7, 1.3), (1.0, 13, 2.0)]
    HB = [(2.4, 4, 2.2), (1.4, 9, 0.6), (0.7, 17, 1.1)]

    def ya(x):
        return 80 + wave(W, x, HA) + 4 * near(W, x, CHAR_X, 60, 160)

    def yb(x):
        return 92 + wave(W, x, HB)

    for k, (fn, base, col_a, seed) in enumerate(((ya, 112, 0.3, 40), (yb, 100, 0.12, 50))):
        hm = st.poly(st.m(), curve(W, fn) + [(W + 8, 130), (-8, 130)])
        knolls = blur(st.noise(26, 3, sx(seed), octaves=3, amp=1.0), P(1.5))
        sh = shade(st, hm, base=base, bev=2.0, bev_k=0.3, light=LIGHT, top=10, bottom=-30, y0=76 + 10 * k, y1=104,
                   terms=[(bevel(knolls, P(3.0), 1.6, light=LIGHT), 0.8), (st.noise(90, 10, sx(seed + 2), 2, 0.8), 0.4),
                          st.grain(sx(seed + 3), 8)])
        put(st, hm, HILL, sh, shadow=(0, -1, 2, 0.4))
        st.img.alpha_composite(tinted(mul(hm, charx), (14, 12, 12), 0.75))
        pm2, sn = st.m(), st.m()
        rr = random.Random(sx(seed + 4))
        x = rr.uniform(0, 8)
        while x < W:
            n = rr.choice((1, 2, 3, 5, 7))
            for _ in range(n):
                px = x + rr.uniform(-2.5, 2.5) * math.sqrt(n)
                if not 3 < px < W - 3:
                    continue
                h = rr.uniform(4, 8) * (1 + 0.5 * k)
                gy = fn(px) + rr.uniform(2, 4 + 4 * k)
                if near(W, px, CHAR_X, 110, 150) > 0.5:
                    snag(st, sn, rr, px, gy, h * 1.1, max(0.6, h * 0.08))
                else:
                    pine(st, pm2, None, rr, px, gy, h, h * 0.3)
            x += rr.uniform(6, 18)
        put(st, pm2, PINE, shade(st, pm2, base=104, bev=0.6, bev_k=1.0, light=LIGHT,
                                 terms=[st.grain(sx(seed + 6), 12)]),
            outline=0.3, outline_col=(2, 4, 4), outline_a=0.5)
        put(st, sn, CHAR, shade(st, sn, base=110, bev=0.3, light=LIGHT))
        rim(st, pm2, 0.6, 0, SUN, 0.14)
        st.img.alpha_composite(tinted(ImageChops.lighter(hm, pm2), (54, 56, 82), col_a))

    # The Charred Vale: an ember glow along the valley floor and smoke columns going up.
    rr = random.Random(sx(60))
    smoke = st.m()
    for px, rise in ((548, 52), (606, 70), (672, 58), (720, 40)):
        smoke = ImageChops.lighter(smoke, plume(st, rr, px, 92, rise, rise * 0.5, 2.0, 9.0))
    ember = mul(radial(st, CHAR_X, 98, 150, 8, 10), profile_v(st.size, P(80), P(100), lambda u: 255 * u))
    st.img = add_light(st.img, ember, EMBER, 0.42)
    st.img.alpha_composite(tinted(smoke, (40, 34, 36), 0.55))
    st.img = add_light(st.img, mul(smoke, profile_v(st.size, P(60), P(96), lambda u: 255 * u ** 1.5)),
                       (150, 70, 30), 0.3)
    sparks = st.m()
    for _ in range(40):
        x = CHAR_X + rr.uniform(-130, 130)
        st.ellipse(sparks, x, rr.uniform(80, 99), 0.35, 0.35)
    st.img = add_light(st.img, sparks, (255, 150, 70), 0.7)
    # A dusk shade over the top of the sky.
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(26), lambda u: 255 * (1 - u) ** 1.5), (6, 8, 18), 0.38))
    return st.finish(transparent=False)


def hprof_left(st, x0, x1, px):
    """Shade across a crag: its left flank lit, its right flank in shadow, split at the summit px."""
    row = Image.new("L", (st.W * S, 1), 128)
    rp = row.load()
    for xx in range(st.W * S):
        x = xx / S
        for k in (-1, 0, 1):
            xk = x + k * st.W
            if x0 <= xk <= x1:
                d = xk - px
                rp[xx, 0] = int(clamp(128 + 30 * math.tanh(-d / 14.0), 0, 255))
    return st.tile(row.resize((st.W * S, st.H * S)))


# ---------------------------------------------------------------- Stonetalon: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
MILL_X0, MILL_X1 = 84, 204      # the shed's walls
RIDGE, EAVE = 52, 68            # the roof's ridge and eaves
STACKS = ((114, 24, 2.8), (172, 32, 2.4))   # x, top, half width
DECK_Y = 93                     # the saw deck's top
SAW_X, SAW_R = 232, 12
SHRED_X = 440
CHAR_M = 690                    # the Charred Vale's centre on the mid layer
SPIRE_X = 900                   # the Bloodfury cliff


def saw_blade(st, m, x, y, r, teeth=28):
    pts = []
    for i in range(teeth):
        a0 = 2 * math.pi * i / teeth
        a1 = 2 * math.pi * (i + 0.65) / teeth
        pts.append((x + math.cos(a0) * r * 0.9, y + math.sin(a0) * r * 0.9))
        pts.append((x + math.cos(a1) * r, y + math.sin(a1) * r))
    st.poly(m, pts)


def log_end(st, bark, face, rings, x, y, r):
    st.ellipse(bark, x, y, r, r)
    st.ellipse(face, x, y, r * 0.8, r * 0.8)
    for k in (0.55, 0.32):
        for d, f in st.each(rings):
            a, b = f(x - r * k, y - r * k), f(x + r * k, y + r * k)
            d.ellipse([a[0], a[1], b[0], b[1]], outline=255, width=max(1, int(P(0.35))))


def mill(st, m, rnd, b):
    x0, x1 = MILL_X0, MILL_X1
    # The stacks first: the roof covers their feet.
    for x, top, hw in STACKS:
        st.rect(m["stack"], x - hw, top, x + hw, RIDGE + 8)
        y = top + 6
        while y < RIDGE + 2:
            st.rect(m["ring"], x - hw - 0.5, y, x + hw + 0.5, y + 1.0)
            y += 7
        st.poly(m["cap"], [(x - hw - 2.2, top - 4.5), (x + hw + 2.2, top - 4.5), (x + hw + 0.4, top + 0.5),
                           (x - hw - 0.4, top + 0.5)])
        st.rect(m["cap"], x - hw - 1.4, top - 6, x + hw + 1.4, top - 4.5)
    # Roof, ribs.
    st.poly(m["roof"], [(x0 - 9, EAVE + 1), (x0 + 12, RIDGE), (x1 - 12, RIDGE), (x1 + 9, EAVE + 1)])
    x = x0 - 6
    while x < x1 + 8:
        u = (x - (x0 - 9)) / (x1 - x0 + 18)
        st.line(m["ribs"], [(x + (u - 0.5) * 6, RIDGE + 0.5), (x, EAVE + 0.5)], 0.45)
        x += 3.2
    st.rect(m["ridgecap"], x0 + 11, RIDGE - 1.2, x1 - 11, RIDGE + 0.8)
    # Patched sheets.
    for px0, py0 in ((x0 + 22, RIDGE + 5), (x0 + 78, RIDGE + 8), (x1 - 34, RIDGE + 3)):
        st.rect(m["patch"], px0, py0, px0 + 10, py0 + 6)
    # Walls, planks, frame.
    st.rect(m["wall"], x0, EAVE, x1, b)
    xx = x0 + 1.6
    while xx < x1:
        st.line(m["planks"], [(xx, EAVE + 1), (xx, b)], 0.4)
        xx += 3.0 + rnd.uniform(-0.3, 0.3)
    for px in (x0, x0 + 40, x0 + 80, x1 - 3):
        st.rect(m["frame"], px, EAVE, px + 3, b)
    st.rect(m["frame"], x0 - 1, EAVE, x1 + 1, EAVE + 3)
    st.rect(m["frame"], x0, b - 3, x1, b)
    # The open bay with a log inside, the loft door, windows.
    st.rect(m["bay"], x0 + 46, b - 27, x0 + 76, b - 3)
    st.rect(m["frame"], x0 + 44, b - 30, x0 + 78, b - 27)
    st.rect(m["loft"], x0 + 6, EAVE + 5, x0 + 20, EAVE + 16)
    st.rect(m["frame"], x0 + 4, EAVE + 16, x0 + 22, EAVE + 18)
    for cx in (x0 + 22, x1 - 22):
        st.rect(m["wframe"], cx - 6.5, b - 30, cx + 6.5, b - 19)
        st.rect(m["win"], cx - 5, b - 28.5, cx + 5, b - 20.5)
        st.rect(m["mull"], cx - 0.5, b - 28.5, cx + 0.5, b - 20.5)
        st.rect(m["mull"], cx - 5, b - 25, cx + 5, b - 24)
    # The gear sign on the roof.
    gx, gy = x0 + 60, RIDGE - 7
    st.rect(m["post"], gx - 9, gy + 2, gx - 7.5, RIDGE + 4)
    st.rect(m["post"], gx + 7.5, gy + 2, gx + 9, RIDGE + 4)
    st.rect(m["sign"], gx - 12, gy - 4.5, gx + 12, gy + 3.5)
    teeth = []
    for i in range(16):
        a = 2 * math.pi * i / 16
        r = 3.6 if i % 2 == 0 else 2.7
        teeth.append((gx + math.cos(a) * r, gy - 0.5 + math.sin(a) * r))
    st.poly(m["gear"], teeth)
    st.ellipse(m["gearhole"], gx, gy - 0.5, 1.1, 1.1)
    # The conveyor up to the loft, a log riding it, two trestles.
    c0, c1 = (x0 - 58, b - 3), (x0 + 6, EAVE + 15)
    for dy in (0, 2.6):
        st.line(m["conv"], [(c0[0], c0[1] + dy), (c1[0], c1[1] + dy)], 1.0)
    for k in range(1, 16):
        u = k / 16
        rx, ry = c0[0] + (c1[0] - c0[0]) * u, c0[1] + (c1[1] - c0[1]) * u
        st.line(m["roller"], [(rx, ry), (rx, ry + 2.6)], 0.8)
    for u in (0.3, 0.7):
        rx, ry = c0[0] + (c1[0] - c0[0]) * u, c0[1] + (c1[1] - c0[1]) * u
        st.line(m["leg"], [(rx - 4, b), (rx, ry + 2.6), (rx + 4, b)], 1.3)
    u0, u1 = 0.46, 0.66
    ax, ay = c0[0] + (c1[0] - c0[0]) * u0, c0[1] + (c1[1] - c0[1]) * u0
    bx, by = c0[0] + (c1[0] - c0[0]) * u1, c0[1] + (c1[1] - c0[1]) * u1
    st.line(m["log"], [(ax, ay - 3.0), (bx, by - 3.0)], 5.2)
    st.ellipse(m["logend"], bx, by - 3.0, 2.0, 2.6)
    # The saw deck, the blade in its guard, the log being cut.
    st.rect(m["deck"], x1, DECK_Y, x1 + 64, DECK_Y + 3)
    for lx in (x1 + 4, x1 + 32, x1 + 60):
        st.rect(m["leg"], lx - 1.2, DECK_Y + 3, lx + 1.2, b)
    st.line(m["leg"], [(x1 + 5, b - 2), (x1 + 31, DECK_Y + 4)], 1.0)
    saw_blade(st, m["blade"], SAW_X, DECK_Y + 1, SAW_R)
    st.ellipse(m["hub"], SAW_X, DECK_Y + 1, 2.4, 2.4)
    guard = []
    for i in range(13):
        a = math.pi + math.pi * i / 12
        guard.append((SAW_X + math.cos(a) * (SAW_R + 3.2), DECK_Y + 1 + math.sin(a) * (SAW_R + 3.2)))
    for i in range(12, -1, -1):
        a = math.pi + math.pi * i / 12
        if 0.15 < i / 12 < 0.45:
            continue
        guard.append((SAW_X + math.cos(a) * (SAW_R + 1.0), DECK_Y + 1 + math.sin(a) * (SAW_R + 1.0)))
    st.poly(m["guard"], guard)
    st.rect(m["log"], SAW_X + 3, DECK_Y - 7.5, x1 + 64, DECK_Y)
    log_end(st, m["log"], m["logface"], m["logring"], x1 + 64, DECK_Y - 3.75, 3.75)
    # Planks stacked under the deck's left end, sawdust heaped under the blade.
    for k in range(4):
        st.rect(m["boards"], x1 + 8, b - 2 - 2.2 * k, x1 + 28 - k, b - 0.4 - 2.2 * k)
    st.ellipse(m["dust"], SAW_X + 2, b, 12, 4)
    st.ellipse(m["dust"], SAW_X + 10, b, 7, 2.6)
    return c0


def shredder(st, m, x, b):
    """A Venture Co. shredder, parked: two jointed legs on splayed feet, a caged cockpit under riveted yellow
    plates, a saw arm on the right, a claw on the left and an exhaust stack."""
    for side in (-1, 1):
        hx = x + side * 6
        st.poly(m["leg"], [(hx - 2.4, b - 32), (hx + 2.4, b - 32), (hx + side * 3 + 2, b - 17), (hx + 1.6, b - 3),
                           (hx - 1.6, b - 3), (hx + side * 3 - 2.6, b - 17)])
        st.ellipse(m["joint"], hx + side * 3, b - 17, 2.4, 2.4)
        st.poly(m["foot"], [(hx - 6, b), (hx + 6, b), (hx + 4.5, b - 3.5), (hx - 4.5, b - 3.5)])
    st.poly(m["body"], [(x - 14, b - 34), (x - 13, b - 50), (x - 8, b - 56), (x + 8, b - 56), (x + 14, b - 50),
                        (x + 15, b - 34), (x + 10, b - 30), (x - 10, b - 30)])
    st.poly(m["plate"], [(x - 14, b - 40), (x + 15, b - 40), (x + 15, b - 34), (x + 10, b - 30), (x - 10, b - 30),
                         (x - 14, b - 34)])
    st.poly(m["plate"], [(x - 8, b - 56), (x + 8, b - 56), (x + 10, b - 53), (x - 10, b - 53)])
    st.rect(m["cage"], x - 9, b - 52, x + 10, b - 41)
    for k in range(5):
        cx = x - 7 + 4 * k
        st.line(m["bars"], [(cx, b - 52), (cx, b - 41)], 0.6)
    for rx in (x - 11, x - 5, x + 1, x + 7, x + 13):
        st.ellipse(m["rivet"], rx, b - 36, 0.6, 0.6)
    st.rect(m["pipe"], x - 11, b - 66, x - 8, b - 54)
    st.rect(m["pipe"], x - 12, b - 67, x - 7, b - 65)
    # Saw arm, claw arm.
    st.line(m["arm"], [(x + 13, b - 44), (x + 22, b - 40), (x + 26, b - 32)], 2.2)
    saw_blade(st, m["blade"], x + 28, b - 28, 7.5, teeth=20)
    st.ellipse(m["hub"], x + 28, b - 28, 1.6, 1.6)
    st.line(m["arm"], [(x - 13, b - 44), (x - 21, b - 38), (x - 22, b - 30)], 2.0)
    st.poly(m["claw"], [(x - 24, b - 31), (x - 27, b - 24), (x - 24.5, b - 26), (x - 22, b - 23), (x - 20.5, b - 30)])


def nest(st, m, rnd, x, y, w):
    """A harpy nest: a shallow bowl of sticks with ends sticking out, red feathers and a bone."""
    st.ellipse(m["nest"], x, y - w * 0.08, w / 2, w * 0.2)
    for _ in range(int(w * 3)):
        cx = x + rnd.uniform(-w / 2, w / 2)
        cy = y - w * 0.1 + rnd.uniform(-w * 0.12, w * 0.14)
        a = rnd.uniform(-0.6, 0.6)
        ln = rnd.uniform(w * 0.18, w * 0.42)
        st.line(m["nest"], [(cx - ln / 2 * math.cos(a), cy - ln / 2 * math.sin(a)),
                            (cx + ln / 2 * math.cos(a), cy + ln / 2 * math.sin(a))], 0.5)
    for _ in range(3):
        fx = x + rnd.uniform(-w * 0.35, w * 0.35)
        a = rnd.uniform(-1.2, 1.2)
        ln = rnd.uniform(2.6, 4.2)
        st.line(m["feather"], [(fx, y - w * 0.2), (fx + ln * math.sin(a), y - w * 0.2 - ln * math.cos(a))], 1.0)
    bx = x + rnd.uniform(-w * 0.2, w * 0.2)
    st.line(m["bone"], [(bx - 2.2, y - w * 0.28), (bx + 2.2, y - w * 0.32)], 0.7)
    st.ellipse(m["bone"], bx - 2.2, y - w * 0.28, 0.7, 0.7)
    st.ellipse(m["bone"], bx + 2.2, y - w * 0.32, 0.7, 0.7)


def stump(st, m, rnd, x, b, w, h):
    st.poly(m["bark"], [(x - w / 2 - 1.2, b), (x - w / 2, b - h), (x + w / 2, b - h), (x + w / 2 + 1.2, b)])
    st.ellipse(m["top"], x, b - h, w / 2, w * 0.2)
    st.ellipse(m["ring"], x, b - h, w * 0.24, w * 0.09)
    st.line(m["split"], [(x + w * 0.1, b - h), (x + w * 0.2, b - h * 0.55)], 0.4)
    for side in (-1, 1):
        st.poly(m["bark"], [(x + side * w * 0.35, b - h * 0.5), (x + side * (w / 2 + 3), b + 0.4),
                            (x + side * w * 0.3, b + 0.4)])


def mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(100))
    charm = band_x(st, CHAR_M, 100, 150)

    # Ground: trampled earth, ash in the Charred Vale.
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.4)
    gn = st.noise(70, 4, sx(102), octaves=3, amp=0.9)
    sh = shade(st, g, base=106, bev=1.4, bev_k=0.9, light=LIGHT, top=20, bottom=-34, y0=GROUND_Y - 3, y1=128,
               terms=[(gn, 0.8), st.grain(sx(103), 9)])
    put(st, g, EARTH, sh, shadow=(0, -1.5, 3, 0.5))
    st.img.alpha_composite(tinted(mul(g, charm), (16, 14, 14), 0.7))

    # Pines behind everything (none in the Vale), burnt ancients in it.
    pm, ph = st.m(), st.m()
    rp = random.Random(sx(105))
    for px, h in ((-44, 60), (-22, 76), (16, 54), (286, 64), (306, 50), (520, 66), (546, 52), (814, 58), (968, 70),
                  (992, 56)):
        pine(st, pm, ph, rp, px, BASE + rp.uniform(-1, 1), h, h * 0.27)
    trees, cracks = st.m(), st.m()
    rt = random.Random(sx(106))
    for tx, h, w in ((612, 80, 11), (690, 96, 14), (764, 70, 10)):
        burnt_tree(st, trees, cracks, rt, tx, BASE + 1, h, w)
    snags = st.m()
    for tx, h in ((588, 40), (650, 34), (728, 46), (790, 30)):
        snag(st, snags, rt, tx, BASE, h, 3.0)

    # The Bloodfury cliff: a rock spire with ledges.
    spr = random.Random(sx(107))
    sp_pts = jagged(spr, [(SPIRE_X - 50, BASE + 1), (SPIRE_X - 40, BASE - 14), (SPIRE_X - 36, BASE - 34),
                          (SPIRE_X - 30, BASE - 36), (SPIRE_X - 26, BASE - 58), (SPIRE_X - 18, BASE - 60),
                          (SPIRE_X - 14, BASE - 80), (SPIRE_X - 4, BASE - 86), (SPIRE_X + 6, BASE - 84),
                          (SPIRE_X + 12, BASE - 66), (SPIRE_X + 20, BASE - 64), (SPIRE_X + 24, BASE - 44),
                          (SPIRE_X + 34, BASE - 42), (SPIRE_X + 40, BASE - 20), (SPIRE_X + 52, BASE + 1)],
                    rounds=3, amp=1.6)
    spm = st.poly(st.m(), sp_pts)
    ledges = st.m()
    for lx0, lx1, ly in ((SPIRE_X - 44, SPIRE_X - 22, BASE - 36), (SPIRE_X + 16, SPIRE_X + 42, BASE - 43),
                         (SPIRE_X - 30, SPIRE_X - 10, BASE - 60)):
        st.poly(ledges, [(lx0, ly), (lx1, ly - 1), (lx1 - 2, ly + 3.4), (lx0 + 3, ly + 4)])

    # The mill.
    keys = ("stack", "ring", "cap", "roof", "ribs", "ridgecap", "patch", "wall", "planks", "frame", "bay", "loft",
            "wframe", "win", "mull", "post", "sign", "gear", "gearhole", "conv", "roller", "leg", "log", "logend",
            "deck", "blade", "hub", "guard", "logface", "logring", "boards", "dust")
    mm = {k: st.m() for k in keys}
    mill(st, mm, random.Random(sx(110)), BASE)

    # Log stacks, a long log, the clear-cut.
    lg = {k: st.m() for k in ("bark", "face", "rings")}
    r = 4.2
    for row, n in enumerate((5, 4, 3, 2)):
        for i in range(n):
            log_end(st, lg["bark"], lg["face"], lg["rings"], 278 + r * row + 2 * r * i, BASE - r - row * r * 1.72, r)
    for i, n in enumerate((3, 2)):
        for j in range(n):
            log_end(st, lg["bark"], lg["face"], lg["rings"], 8 + 2 * 3.4 * j + 3.4 * i, BASE - 3.4 - i * 5.9, 3.4)
    sm = {k: st.m() for k in ("bark", "top", "ring", "split")}
    rs = random.Random(sx(111))
    for x, w, h in ((334, 7, 8), (354, 5.5, 6), (374, 8, 9.5), (400, 6, 6.5), (476, 7.5, 8), (500, 5.5, 5.5),
                    (530, 7, 7.5), (564, 6, 6)):
        stump(st, sm, rs, x, BASE + rs.uniform(0, 1.5), w, h)
    dust = st.m()
    for x in (340, 384, 470, 512):
        st.ellipse(dust, x, BASE + 1, rs.uniform(8, 14), 2.2)

    # The shredder.
    sk = ("leg", "joint", "foot", "body", "plate", "cage", "bars", "rivet", "pipe", "arm", "blade", "hub", "claw")
    shm = {k: st.m() for k in sk}
    shredder(st, shm, SHRED_X, BASE + 1)

    # Nests on the ledges, a fallen burnt trunk.
    nm = {k: st.m() for k in ("nest", "feather", "bone")}
    rn = random.Random(sx(112))
    nest(st, nm, rn, SPIRE_X - 33, BASE - 36, 15)
    nest(st, nm, rn, SPIRE_X + 30, BASE - 43, 16)
    nest(st, nm, rn, SPIRE_X - 20, BASE - 60, 12)
    fallen = st.m()
    st.poly(fallen, [(708, BASE + 1), (712, BASE - 6), (760, BASE - 4), (762, BASE + 1)])
    st.ellipse(fallen, 760, BASE - 1.5, 2.6, 3.0)

    # Contact shadows.
    solid = st.m()
    for mk in (pm, trees, snags, spm, mm["wall"], mm["leg"], lg["bark"], sm["bark"], shm["foot"], shm["leg"], fallen):
        solid = ImageChops.lighter(solid, mk)
    foot = mul(solid, profile_v(st.size, P(BASE - 10), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.85), (0, 0, 0)))

    # Paint: pines, the spire, burnt trees.
    put(st, pm, PINE, shade(st, pm, base=112, bev=1.6, bev_k=0.9, light=LIGHT,
                            terms=[(bevel(blur(ph, P(0.4)), P(1.0), 1.3, light=(-0.4, -0.9)), 0.9),
                                   (st.noise(300, 30, sx(113), 2, 1.0), 0.4), st.grain(sx(114), 12)]),
        outline=0.5, outline_col=(2, 4, 4), outline_a=0.7)
    field_m = to_strip(st, strata(W, 128, sx(119), gap=(2.5, 6.0), amp=24, ledge_k=0.4))
    gully_m = st.noise(int(W * 0.14), 2, sx(134), octaves=2, amp=1.0)
    st.img.alpha_composite(tinted(grow(spm, P(0.6)), (4, 4, 5), 0.8))
    paint_cliff(st, sp_pts, SPIRE_X - 50, SPIRE_X + 52, SPIRE_X - 2, BASE - 86, BASE, sx(108), field_m, gully_m,
                tone=124, rim_k=0.22)
    put(st, ledges, CLIFF, shade(st, ledges, base=134, bev=0.8, bev_k=1.2, light=LIGHT, terms=[st.grain(sx(115), 12)]),
        outline=0.4, outline_col=(4, 4, 5), shadow=(0.6, 1.6, 1.2, 0.7))
    bark_v = streaks(st, sx(116), vertical=True, density=2.4)
    put(st, trees, CHAR, shade(st, trees, base=112, bev=1.6, bev_k=1.0, light=LIGHT,
                               terms=[(bark_v, 0.9), st.grain(sx(117), 14)]), outline=0.5, outline_col=(1, 1, 1))
    put(st, snags, CHAR, shade(st, snags, base=104, bev=0.6, light=LIGHT, terms=[(bark_v, 0.6)]), outline=0.3,
        outline_col=(1, 1, 1))
    put(st, fallen, CHAR, shade(st, fallen, base=110, bev=1.0, light=LIGHT,
                                terms=[(streaks(st, sx(118), vertical=False, density=2.0), 0.8)]), outline=0.4,
        outline_col=(1, 1, 1))

    # The mill.
    wood_v = streaks(st, sx(120), vertical=True, density=1.8)
    wood_h = streaks(st, sx(121), vertical=False, density=1.8)
    rust = st.noise(80, 10, sx(122), octaves=3, amp=1.0)
    put(st, mm["stack"], RUST, shade(st, mm["stack"], base=104, bev=1.2, bev_k=1.2, light=LIGHT,
                                     terms=[(hprof_cyl(st, STACKS), 1.0), (rust, 0.5)]), outline=0.4,
        outline_col=(4, 3, 2))
    put(st, mm["ring"], STEEL, shade(st, mm["ring"], base=100, bev=0.4, light=LIGHT))
    put(st, mm["cap"], STEEL, shade(st, mm["cap"], base=96, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.4,
        outline_col=(4, 4, 5))
    put(st, mm["roof"], RUST, shade(st, mm["roof"], base=112, bev=0.8, bev_k=1.0, light=LIGHT, top=10, bottom=-14,
                                    y0=RIDGE, y1=EAVE, terms=[(rust, 0.8), st.grain(sx(123), 10)]),
        outline=0.5, outline_col=(4, 3, 2), shadow=(0, 2, 2, 0.6))
    ribs_sh = sub(mm["ribs"], offset(mm["ribs"], P(-0.5), 0))
    st.img.alpha_composite(tinted(mul(mm["ribs"], mm["roof"]), (14, 8, 5), 0.6))
    st.img = add_light(st.img, mul(ribs_sh, mm["roof"]), (90, 60, 40), 0.25)
    put(st, mm["patch"], RUST, shade(st, mm["patch"], base=88, bev=0.5, bev_k=1.0, light=LIGHT, terms=[(rust, 0.6)]),
        outline=0.3, outline_col=(4, 4, 5))
    put(st, mm["ridgecap"], STEEL, shade(st, mm["ridgecap"], base=110, bev=0.4))
    put(st, mm["wall"], PLANK, shade(st, mm["wall"], base=100, bev=0, top=8, bottom=-18, y0=EAVE, y1=BASE,
                                     terms=[(wood_v, 0.9), st.grain(sx(124), 10)]))
    st.img.alpha_composite(tinted(mul(mm["planks"], mm["wall"]), (8, 5, 3), 0.7))
    st.img.alpha_composite(tinted(mul(blur(offset(mm["roof"], 0, P(2)), P(1.5)), mm["wall"]), (0, 0, 0), 0.6))
    bay_in = profile_v(st.size, P(BASE - 27), P(BASE - 3), lambda u: 255 * (0.95 - 0.25 * u))
    st.img.alpha_composite(tinted(mul(mm["bay"], bay_in), (8, 5, 3)))
    st.img.alpha_composite(tinted(mul(mm["loft"], mm["wall"]), (6, 4, 3), 0.95))
    put(st, mm["frame"], WOOD_DARK, shade(st, mm["frame"], base=118, bev=0.8, bev_k=1.3, light=LIGHT,
                                          terms=[(wood_v, 0.6)]), outline=0.4, outline_col=(5, 3, 2))
    put(st, mm["wframe"], WOOD_DARK, shade(st, mm["wframe"], base=112, bev=0.6, light=LIGHT), outline=0.4,
        outline_col=(4, 3, 2))
    put(st, mm["post"], WOOD_DARK, shade(st, mm["post"], base=110, bev=0.4))
    put(st, mm["sign"], PLANK, shade(st, mm["sign"], base=96, bev=0.8, bev_k=1.2, light=LIGHT, terms=[(wood_h, 0.8)]),
        outline=0.5, outline_col=(4, 3, 2))
    put(st, mm["gear"], OCHRE, shade(st, mm["gear"], base=118, bev=0.6, bev_k=1.3, light=LIGHT), outline=0.3,
        outline_col=(10, 6, 2))
    st.img.alpha_composite(tinted(mm["gearhole"], (12, 8, 4)))
    put(st, mm["leg"], WOOD_DARK, shade(st, mm["leg"], base=112, bev=0.6, bev_k=1.2, light=LIGHT,
                                        terms=[(wood_v, 0.5)]), outline=0.4, outline_col=(4, 3, 2))
    put(st, mm["conv"], IRON, shade(st, mm["conv"], base=110, bev=0.4, light=LIGHT), outline=0.3)
    put(st, mm["roller"], IRON, shade(st, mm["roller"], base=90, bev=0))
    put(st, mm["deck"], PLANK, shade(st, mm["deck"], base=116, bev=0.6, bev_k=1.2, light=LIGHT, terms=[(wood_h, 0.7)]),
        outline=0.4, outline_col=(4, 3, 2))
    put(st, mm["boards"], PLANK, shade(st, mm["boards"], base=124, bev=0.5, bev_k=1.4, light=LIGHT,
                                       terms=[(wood_h, 0.6)]), outline=0.3, outline_col=(4, 3, 2))
    put(st, mm["dust"], SAWDUST, shade(st, mm["dust"], base=104, bev=1.0, bev_k=0.8, light=LIGHT,
                                       terms=[st.grain(sx(125), 16)]))
    put(st, mm["blade"], STEEL, shade(st, mm["blade"], base=118, bev=1.4, bev_k=1.0, light=LIGHT,
                                      terms=[(radial(st, SAW_X - 3, DECK_Y - 3, 5, 5, 3), 0.4)]), outline=0.4,
        outline_col=(4, 4, 6))
    put(st, mm["hub"], STEEL, shade(st, mm["hub"], base=80, bev=0.6, bev_k=1.4, light=LIGHT))
    put(st, mm["guard"], OCHRE, shade(st, mm["guard"], base=108, bev=0.8, bev_k=1.2, light=LIGHT, terms=[(rust, 0.5)]),
        outline=0.4, outline_col=(8, 5, 2))
    put(st, mm["log"], WOOD_DARK, shade(st, mm["log"], base=116, bev=1.6, bev_k=1.0, light=LIGHT,
                                        terms=[(wood_h, 0.9)]), outline=0.5, outline_col=(4, 3, 2))
    put(st, mm["logend"], SAWDUST, shade(st, mm["logend"], base=110, bev=0.4))
    put(st, mm["logface"], SAWDUST, shade(st, mm["logface"], base=116, bev=0.5, bev_k=1.0, light=LIGHT))
    st.img.alpha_composite(tinted(mul(mm["logring"], mm["logface"]), (40, 28, 16), 0.6))
    # Log stacks and stumps.
    put(st, lg["bark"], WOOD_DARK, shade(st, lg["bark"], base=104, bev=0.8, bev_k=1.0, light=LIGHT,
                                         terms=[st.grain(sx(126), 14)]), outline=0.4, outline_col=(3, 2, 1))
    put(st, lg["face"], SAWDUST, shade(st, lg["face"], base=112, bev=0.8, bev_k=1.0, light=LIGHT,
                                       terms=[st.grain(sx(127), 12)]))
    st.img.alpha_composite(tinted(mul(lg["rings"], lg["face"]), (40, 28, 16), 0.55))
    put(st, sm["bark"], WOOD_DARK, shade(st, sm["bark"], base=104, bev=1.4, bev_k=1.3, light=LIGHT,
                                         terms=[(bark_v, 0.8)]), outline=0.4, outline_col=(3, 2, 1))
    st.img.alpha_composite(tinted(mul(sm["split"], sm["bark"]), (6, 4, 2), 0.8))
    put(st, sm["top"], SAWDUST, shade(st, sm["top"], base=120, bev=0.4))
    st.img.alpha_composite(tinted(mul(sm["ring"], sm["top"]), (50, 36, 20), 0.5))
    put(st, dust, SAWDUST, shade(st, dust, base=92, bev=0.8, light=LIGHT, terms=[st.grain(sx(128), 16)]))
    # The shredder.
    put(st, shm["leg"], IRON, shade(st, shm["leg"], base=104, bev=1.0, bev_k=1.2, light=LIGHT, terms=[(rust, 0.5)]),
        outline=0.5, outline_col=(3, 3, 4))
    put(st, shm["foot"], IRON, shade(st, shm["foot"], base=96, bev=0.6, light=LIGHT), outline=0.4)
    put(st, shm["joint"], STEEL, shade(st, shm["joint"], base=104, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.3)
    put(st, shm["pipe"], RUST, shade(st, shm["pipe"], base=100, bev=0.6, light=LIGHT), outline=0.4)
    put(st, shm["arm"], IRON, shade(st, shm["arm"], base=108, bev=0.6, light=LIGHT), outline=0.4)
    put(st, shm["claw"], STEEL, shade(st, shm["claw"], base=100, bev=0.6, light=LIGHT), outline=0.3)
    put(st, shm["blade"], STEEL, shade(st, shm["blade"], base=112, bev=1.0, light=LIGHT), outline=0.3)
    put(st, shm["hub"], STEEL, shade(st, shm["hub"], base=80, bev=0.4))
    put(st, shm["body"], IRON, shade(st, shm["body"], base=96, bev=1.4, bev_k=1.0, light=LIGHT, terms=[(rust, 0.6)]),
        outline=0.5, outline_col=(3, 3, 4))
    st.img.alpha_composite(tinted(shm["cage"], (8, 8, 10), 0.9))
    st.img.alpha_composite(tinted(mul(shm["bars"], shm["cage"]), (90, 90, 96), 0.7))
    put(st, shm["plate"], OCHRE, shade(st, shm["plate"], base=106, bev=1.0, bev_k=1.2, light=LIGHT,
                                       terms=[(rust, 0.7)]), outline=0.4, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(shm["rivet"], (40, 30, 14), 0.8))
    # Nests.
    put(st, nm["nest"], STICK, shade(st, nm["nest"], base=110, bev=0.6, bev_k=1.2, light=LIGHT,
                                     terms=[st.grain(sx(129), 20)]), outline=0.4, outline_col=(4, 3, 2))
    put(st, nm["feather"], FEATHER, shade(st, nm["feather"], base=118, bev=0.4))
    put(st, nm["bone"], BONE, shade(st, nm["bone"], base=124, bev=0.4))

    # Grass along the strip's top, scorched short in the Vale.
    gm = st.m()
    tufts(st, gm, random.Random(sx(130)), 260, 0, W, GROUND_Y - 1, GROUND_Y + 5, 2.5, 6.5, clear=4)
    gm = mul(gm, invert_l(scale_l(charm, 0.85)))
    put(st, gm, GRASS, shade(st, gm, base=118, bev=0, top=18, bottom=-16, y0=GROUND_Y - 8, y1=GROUND_Y + 5,
                             terms=[st.grain(sx(131), 18)]))

    # Smoke from the stacks and from the Vale.
    rr = random.Random(sx(132))
    smoke = st.m()
    for x, top, hw in STACKS:
        smoke = ImageChops.lighter(smoke, plume(st, rr, x, top - 6, top - 2, 30, hw * 0.8, 7.0, n=16))
    vale = st.m()
    for x, rise in ((640, 40), (700, 60), (744, 34)):
        vale = ImageChops.lighter(vale, plume(st, rr, x, BASE - 30, rise, 16, 2.0, 6.0, n=12))

    # Light: a cool dusk ambient, a warm key low, the mill's windows and bay, the Vale's embers.
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    win_pool = ImageChops.lighter(radial(st, MILL_X0 + 22, BASE - 22, 18, 12, 9),
                                  radial(st, MILL_X1 - 22, BASE - 22, 18, 12, 9))
    bay_pool = radial(st, MILL_X0 + 61, BASE - 6, 30, 14, 12)
    ember_pool = mul(radial(st, CHAR_M, BASE - 6, 120, 22, 18), charm)
    lt = light_rgb(st, (96, 100, 126), [(key, (70, 52, 40), 0.5), (win_pool, WINDOW, 0.3), (bay_pool, WINDOW, 0.35),
                                         (ember_pool, EMBER, 0.45)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    solidA = A.point(lambda v: 255 if v > 200 else 0)
    rim(st, solidA, 1.1, 0, SUN, 0.26)
    st.img.alpha_composite(tinted(smoke, (58, 56, 64), 0.55))
    st.img.alpha_composite(tinted(vale, (34, 28, 28), 0.55))
    st.img = add_light(st.img, mul(vale, profile_v(st.size, P(BASE - 60), P(BASE - 20), lambda u: 255 * u)),
                       (140, 60, 24), 0.35)
    # Glowing bits after the light pass.
    st.img.alpha_composite(tinted(mm["win"], (70, 36, 14)))
    st.img = add_light(st.img, mm["win"], WINDOW, 0.72)
    st.img.alpha_composite(tinted(mul(mm["mull"], mm["win"]), (20, 12, 6), 0.9))
    st.img = add_light(st.img, mul(blur(mm["win"], P(3)), A), (255, 140, 60), 0.3)
    inner = mul(mm["bay"], radial(st, MILL_X0 + 61, BASE - 8, 12, 8, 6))
    st.img = add_light(st.img, inner, (255, 150, 70), 0.5)
    st.img = add_light(st.img, mul(cracks, trees), EMBER, 0.9)
    st.img = add_light(st.img, mul(blur(cracks, P(1.5)), A), EMBER, 0.45)
    coals = st.m()
    rc = random.Random(sx(133))
    for _ in range(60):
        x = CHAR_M + rc.uniform(-110, 110)
        st.ellipse(coals, x, rc.uniform(GROUND_Y + 1, BASE + 3), rc.uniform(0.3, 0.7), 0.3)
    coals = mul(coals, charm)
    st.img = add_light(st.img, coals, (255, 130, 50), 0.8)
    st.img.alpha_composite(tinted(blur(cracks, P(2.5)), EMBER, 0.12))
    glint = sub(mm["blade"], offset(mm["blade"], P(0.8), P(0.8)))
    st.img = add_light(st.img, mul(glint, mm["blade"]), (170, 170, 180), 0.4)
    return st.finish(transparent=True)


def hprof_cyl(st, stacks):
    """Round shading across each smoke stack: lit on the left, dark on the right."""
    row = Image.new("L", (st.W * S, 1), 128)
    rp = row.load()
    for xx in range(st.W * S):
        x = xx / S
        for cx, _, hw in stacks:
            d = (x - cx) / (hw + 0.5)
            if abs(d) <= 1:
                rp[xx, 0] = int(clamp(128 - 50 * d, 0, 255))
    return st.tile(row.resize((st.W * S, st.H * S)))


# ---------------------------------------------------------------- Stonetalon: floor

ROAD_TOP = 25.0
ROAD_BOT = 54.0


def floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    g = st.rect(st.m(), -2, FLOOR_LIP - 2.2, W + 2, 132)
    gn = st.noise(40, 8, sx(201), octaves=3, amp=0.9)
    put(st, g, EARTH, shade(st, g, base=96, bev=0, top=10, bottom=-24, y0=FLOOR_LIP, y1=128,
                            terms=[(gn, 0.8), st.grain(sx(203), 12)]), shadow=(0, -2, 3, 0.6))
    # The logging road: packed earth, ruts, sawdust drifts, bark chips, flat stones under the feet line.
    back = wavy(W, ROAD_TOP, [(0.9, 3, 0.3), (0.5, 8, 1.7), (0.3, 19, 0.6)], step=3)
    front = wavy(W, ROAD_BOT, [(1.2, 2, 1.1), (0.6, 7, 2.4), (0.3, 17, 0.2)], step=3)
    road = blur(st.poly(st.m(), back + front[::-1]), P(0.7))
    dn = st.noise(60, 10, sx(204), octaves=3, amp=0.9)
    pits = pebbles(st, sx(205), 240, ROAD_TOP, ROAD_BOT, 0.4, 0.9)
    put(st, road, EARTH, shade(st, road, base=118, bev=1.2, bev_k=0.8, light=LIGHT, top=12, bottom=-8, y0=ROAD_TOP,
                               y1=ROAD_BOT, terms=[(dn, 0.8), st.grain(sx(206), 10),
                                                   (bevel(pits, P(0.6), 1.2, light=LIGHT), 0.6),
                                                   (streaks(st, sx(207), False, 3.0), 0.4)]))
    sd = mul(road, st.noise(30, 4, sx(208), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 140) * 3, 0, 160))))
    st.img.alpha_composite(tinted(blur(sd, P(0.6)), (104, 84, 56), 0.35))
    for y, t, seed in ((30.0, 2.0, 3), (49.0, 2.6, 5)):
        rut = blur(st.line(st.m(), wavy(W, y, [(0.6, 2, seed), (0.4, 5, seed * 0.7)]), t), P(0.5))
        st.img.alpha_composite(tinted(rut, (8, 6, 4), 0.72))
        lip = sub(offset(rut, 0, P(t * 0.7)), rut)
        st.img.alpha_composite(tinted(blur(lip, P(0.4)), (130, 108, 80), 0.3))
    flags = st.m()
    rocks(st, flags, random.Random(sx(209)), 54, 0, W, 31, 44, 2.0, 3.8, clear=2, flat_k=(0.45, 0.65))
    rocks(st, flags, random.Random(sx(210)), 20, 0, W, 27, 52, 1.2, 2.4, clear=2, flat_k=(0.45, 0.7))
    st.img.alpha_composite(tinted(scale_l(blur(offset(flags, P(0.4), P(0.7)), P(0.6)), 0.8), (4, 3, 2)))
    put(st, flags, GRANITE, shade(st, flags, base=110, bev=1.1, bev_k=1.1, light=LIGHT,
                                  terms=[st.grain(sx(211), 14), (st.noise(160, 12, sx(212), octaves=1, amp=1.0), 0.6)]))
    # Bark chips and wood splinters.
    chips = st.m()
    rc = random.Random(sx(213))
    for _ in range(140):
        x, y = rc.uniform(3, W - 3), rc.uniform(ROAD_TOP + 1, 120)
        a = rc.uniform(-0.6, 0.6)
        ln = rc.uniform(1.2, 3.2) * (1 + (y - 30) / 90)
        st.line(chips, [(x, y), (x + ln * math.cos(a), y + ln * math.sin(a) * 0.4)], rc.uniform(0.5, 0.9))
    chips = mul(chips, invert_l(grow(flags, P(0.5))))
    put(st, chips, SAWDUST, shade(st, chips, base=110, bev=0.4, bev_k=1.2, light=LIGHT, terms=[st.grain(sx(214), 20)]),
        shadow=(0.4, 0.6, 0.5, 0.7))
    # Dry grass: the back verge, the front verge, scattered in the front band.
    blades = st.m()
    grass_blades(st, blades, rnd, 1000, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6.0)
    grass_blades(st, blades, rnd, 600, ROAD_BOT - 1, ROAD_BOT + 5, 3, 6.5, 0.6)
    grass_blades(st, blades, rnd, 500, ROAD_BOT + 6, 128, 3, 7, 0.7)
    put(st, blades, GRASS, shade(st, blades, base=118, bev=0.4, bev_k=1.0, top=18, bottom=-24, y0=FLOOR_LIP - 6,
                                 y1=128, terms=[(gn, 0.6), st.grain(sx(215), 16)]))
    # The front band: pine needle litter, roots, stones.
    needles = st.m()
    rn = random.Random(sx(216))
    for _ in range(900):
        x, y = rn.uniform(2, W - 2), rn.uniform(ROAD_BOT + 3, 127)
        a = rn.uniform(0, math.pi)
        st.line(needles, [(x, y), (x + 1.6 * math.cos(a), y + 0.7 * math.sin(a))], 0.35)
    st.img.alpha_composite(tinted(needles, (58, 40, 24), 0.5))
    rm = st.m()
    rr = random.Random(sx(217))
    for x, y, ln, w, a in ((40, 68, 40, 2.2, 0.1), (190, 90, 52, 2.6, -0.15), (330, 74, 36, 1.8, 0.2),
                           (430, 104, 48, 2.4, 0.05)):
        root(st, rm, rr, x, y, ln, w, a)
    put(st, rm, WOOD_DARK, shade(st, rm, base=104, bev=0.8, bev_k=1.2, light=LIGHT, terms=[st.grain(sx(218), 12)]),
        shadow=(0.6, 1.0, 1.0, 0.7))
    brocks = st.m()
    rocks(st, brocks, random.Random(sx(219)), 22, 0, W, WALK_Y + 2, 124, 2.0, 4.4, clear=2, flat_k=(0.5, 0.75))
    put(st, brocks, GRANITE, shade(st, brocks, base=104, bev=1.2, bev_k=1.3, light=LIGHT,
                                   terms=[st.grain(sx(220), 12)]), shadow=(0.8, 1.0, 1.2, 0.7))

    # Light: a cool ambient, a warm key on the road, the front falling into shadow for the intents.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    st.img = light_mult(st.img, light_rgb(st, (86, 90, 112), [(key, (132, 104, 80), 0.9)]))
    A = st.img.getchannel("A")
    rim(st, blades, 0.8, 0, SUN, 0.14, gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    front_m = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front_m, A), (3, 4, 6), 0.55))
    return st.finish(transparent=True)


JOBS = [
    ("stonetalon_far", far),
    ("stonetalon_mid", mid),
    ("stonetalon_floor", floor),
]
