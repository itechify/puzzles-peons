"""Westfall (#60): golden farmland at dusk, overrun by the Defias Brotherhood.

Layer           Size      y    Speed  Contents
westfall_far    1024x128   0   0.25   opaque: a dim dusk sky with a low copper glow where the sun has set, streaky
                                      clouds lit from below, rolling hills striped with fields and hedgerows, tree
                                      clumps, the landmark windmill (x ~284, four lattice sails, a lit window) and
                                      a smaller hazy windmill and a distant farmstead further on. Its bottom
                                      rows hide behind mid.
westfall_mid    1024x128   0   0.6    transparent: wheat fields with sheaves, a scarecrow with a crow, split-rail
                                      fences, a pumpkin patch, round hay bales, a slumped harvest golem with its
                                      scythe arm in the dirt, and a farmhouse burned by the Defias (charred frame,
                                      stone chimney, smoking rubble with an ember glow), on a strip of ground.
westfall_floor   512x128  88   1.0    transparent rows 0..20, then a dry grass verge, a dusty farm track with two
                                      wheel ruts and stones (under the feet line), a front verge, and a ploughed
                                      field of furrows and stubble that darkens toward the front.

The sun sits low on the left everywhere: every bevel and rim light comes from the left.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

LIGHT = (-0.85, -0.5)          # low sun from the left
SUN = (255, 138, 72)           # the last of the sunset
EMBER = (255, 112, 40)

WHEAT = [(0, (9, 6, 3)), (60, (36, 25, 11)), (128, (78, 56, 26)), (180, (112, 84, 42)), (230, (150, 118, 68)),
         (255, (188, 158, 104))]
DRYGRASS = [(0, (7, 6, 3)), (60, (30, 24, 12)), (128, (62, 50, 26)), (180, (92, 76, 40)), (230, (130, 108, 62)),
            (255, (168, 144, 96))]
FIELD = [(0, (8, 6, 7)), (70, (26, 20, 20)), (128, (48, 36, 30)), (170, (72, 54, 36)), (220, (104, 80, 48)),
         (255, (140, 110, 66))]
HAZE = [(0, (20, 14, 22)), (90, (40, 28, 36)), (128, (54, 36, 42)), (190, (84, 52, 50)), (255, (124, 76, 60))]
DUST = [(0, (8, 7, 6)), (60, (30, 25, 20)), (128, (62, 52, 40)), (180, (94, 80, 60)), (230, (134, 116, 88)),
        (255, (172, 154, 120))]
EARTH = [(0, (5, 4, 4)), (60, (20, 15, 13)), (128, (40, 31, 25)), (180, (64, 50, 38)), (230, (96, 78, 58)),
         (255, (130, 110, 84))]
ROOF = [(0, (10, 4, 3)), (60, (36, 14, 10)), (128, (72, 30, 20)), (180, (108, 50, 32)), (230, (150, 80, 52)),
        (255, (190, 120, 84))]
CANVAS = [(0, (12, 10, 10)), (80, (40, 34, 32)), (128, (66, 56, 50)), (190, (104, 90, 76)), (255, (150, 132, 110))]
RUST = [(0, (10, 5, 3)), (60, (40, 18, 8)), (128, (82, 40, 20)), (180, (120, 66, 34)), (230, (162, 104, 62)),
        (255, (200, 150, 104))]
CHAR = [(0, (4, 3, 3)), (70, (14, 11, 10)), (128, (28, 22, 18)), (190, (52, 40, 30)), (255, (92, 72, 52))]
STONE = [(0, (8, 7, 8)), (60, (28, 25, 26)), (128, (56, 50, 48)), (180, (86, 78, 72)), (230, (124, 114, 102)),
         (255, (164, 152, 136))]
PUMPKIN = [(0, (16, 6, 2)), (60, (58, 22, 6)), (128, (112, 48, 12)), (180, (154, 76, 22)), (230, (196, 112, 44)),
           (255, (230, 160, 90))]
LEAF = [(0, (4, 8, 4)), (80, (14, 24, 12)), (128, (26, 40, 20)), (200, (52, 70, 34)), (255, (90, 110, 60))]


# ---------------------------------------------------------------- helpers

def wave(W, x, terms):
    """Sum of sines with whole cycles per tile, so the curve tiles."""
    return sum(a * math.sin(2 * math.pi * k * x / W + p) for a, k, p in terms)


def wavy(W, y, terms, step=4, x0=-8, x1=None):
    x1 = W + 8 if x1 is None else x1
    pts, x = [], x0
    while x <= x1:
        pts.append((x, y + wave(W, x, terms)))
        x += step
    return pts


def hprof(st, spans):
    """A tiled L image: inside each span (x0, x1, fn) the columns follow fn(u), u 0..1 across; 128 elsewhere."""
    row = Image.new("L", (st.W * S, 1), 128)
    rp = row.load()
    for xx in range(st.W * S):
        u = xx / S
        for x0, x1, fn in spans:
            d = (u - x0) % st.W
            if d <= x1 - x0:
                rp[xx, 0] = int(clamp(fn(d / (x1 - x0)), 0, 255))
    return st.tile(row.resize((st.W * S, st.H * S)))


def rim(st, a, dx, dy, color, k, soft=0.3, gate=None):
    """Additive rim light along the edges of mask a that face (-dx, -dy)."""
    e = sub(a, offset(a, P(dx), P(dy)))
    if gate is not None:
        e = mul(e, gate)
    st.img = add_light(st.img, blur(e, P(soft)), color, k)


def tufts(st, m, rnd, n, x0, x1, y0, y1, hmin, hmax, blades=(3, 6), width=0.5, lean=0.45, clear=0):
    """Dry grass tufts: fans of blades from a base point. clear > 0 keeps them that far off the tile seam."""
    for _ in range(n):
        x = rnd.uniform(x0, x1)
        if clear and (x % st.W < clear or x % st.W > st.W - clear):
            x += 2 * clear
        y = rnd.uniform(y0, y1)
        h = rnd.uniform(hmin, hmax)
        for _ in range(rnd.randint(*blades)):
            bx = x + rnd.uniform(-1.0, 1.0)
            tx = bx + rnd.uniform(-lean, lean) * h
            st.line(m, [(bx, y), ((bx + tx) / 2, y - h * 0.55), (tx, y - h * rnd.uniform(0.6, 1.0))], width)
    return m


def stones(st, seed, n, y0, y1, r0, r1, clear=4):
    """Like kit.pebbles, but none within `clear` texels of the tile seam."""
    rnd = random.Random(seed)
    m = st.m()
    for _ in range(n):
        x = rnd.uniform(clear, st.W - clear)
        y = rnd.uniform(y0, y1)
        r = rnd.uniform(r0, r1)
        st.ellipse(m, x, y, r * rnd.uniform(1.0, 1.6), r)
    return m


class layer:
    """Paint into a fresh transparent layer: with layer(st) as L: ...; then L.img is the result."""

    def __init__(self, st):
        self.st = st

    def __enter__(self):
        self.saved = self.st.img
        self.st.img = Image.new("RGBA", self.st.size, (0, 0, 0, 0))
        return self

    def __exit__(self, *exc):
        self.img = self.st.img
        self.st.img = self.saved
        return False


# ---------------------------------------------------------------- Westfall: far

SUN_X = 176                     # the sun has just gone down behind the hills here
MILL_X, MILL_BASE = 284, 100    # the landmark windmill
MILL2_X = 652                   # the far windmill on the back hills

BACK_T = [(4.0, 2, 0.7), (2.5, 5, 2.1), (1.2, 11, 0.3)]
MIDH_T = [(4.5, 3, 1.9), (2.5, 7, 0.4), (1.0, 13, 2.7)]
NEAR_T = [(2.0, 4, 0.3), (1.2, 9, 1.1)]


def sky_column(st, stops):
    H = st.size[1]
    col = Image.new("RGB", (1, H))
    cp = col.load()
    for y in range(H):
        t = y / S
        for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
            if y0 <= t <= y1:
                u = (t - y0) / (y1 - y0)
                cp[0, y] = tuple(int(c0[i] + (c1[i] - c0[i]) * u) for i in range(3))
                break
    return col.resize(st.size).convert("RGBA")


def windmill(st, x, base, s, ang, haze_col, haze_a, lit_window, seed):
    """A Westfall windmill: a tapered plank tower, a pointed shingle cap, four lattice sails (two still rigged
    with torn canvas), a door and a small window. Painted on its own layer, hazed, then composited."""
    top = base - 52 * s
    hx, hy = x, top - 2.5 * s
    L = 36 * s
    m = {k: st.m() for k in ("tower", "cap", "door", "planks", "spar", "lattice", "cloth", "hub", "win")}
    st.poly(m["tower"], [(x - 13 * s, base), (x + 13 * s, base), (x + 8 * s, top), (x - 8 * s, top)])
    st.poly(m["cap"], [(x - 11.5 * s, top + 1.5 * s), (x + 11.5 * s, top + 1.5 * s), (x + 8.5 * s, top - 5 * s),
                       (x + 1 * s, top - 13 * s), (x - 1 * s, top - 13 * s), (x - 8.5 * s, top - 5 * s)])
    st.rect(m["door"], x - 3.2 * s, base - 13 * s, x + 3.2 * s, base)
    st.ellipse(m["door"], x, base - 13 * s, 3.2 * s, 2.4 * s)
    yy = top + 4 * s
    while yy < base:
        u = (yy - top) / (base - top)
        hw = 8 * s + 5 * s * u
        st.line(m["planks"], [(x - hw, yy), (x + hw, yy)], 0.45 * s)
        yy += 3.6 * s
    st.rect(m["win"], x - 2.2 * s, top + 15 * s, x + 2.2 * s, top + 20 * s)
    rnd = random.Random(seed)
    for k in range(4):
        a = ang + k * math.pi / 2
        dx, dy = math.cos(a), math.sin(a)
        nx, ny = -dy, dx

        def q(r, w):
            return (hx + dx * r + nx * w, hy + dy * r + ny * w)
        st.line(m["spar"], [q(0, 0), q(L, 0)], 1.5 * s)
        r0, w1 = 7 * s, 7.5 * s
        st.line(m["lattice"], [q(r0, w1), q(L, w1)], 0.8 * s)
        st.line(m["lattice"], [q(r0, w1 * 0.5), q(L, w1 * 0.5)], 0.5 * s)
        r = r0
        while r <= L + 0.1:
            st.line(m["lattice"], [q(r, 0), q(r, w1)], 0.6 * s)
            r += 3.3 * s
        if k in (0, 2):
            rc = L * (0.8 if k == 0 else 0.55)
            tear = [q(rc + rnd.uniform(-3, 3) * s, w1 * j / 4) for j in range(5)]
            st.poly(m["cloth"], [q(r0, 0.6 * s), q(r0, w1 - 0.4 * s)] + tear[::-1])
    st.ellipse(m["hub"], hx, hy, 2.4 * s, 2.4 * s)

    with layer(st) as Ly:
        cyl = hprof(st, [(x - 13 * s, x + 13 * s, lambda u: 128 + 40 * math.sin(math.pi * clamp(u * 1.4))
                          - 70 * smoothstep(0.55, 1.0, u))])
        hgrain = streaks(st, seed + 1, vertical=False, density=1.4)
        put(st, m["tower"], WOOD_DARK, shade(st, m["tower"], base=118, bev=1.4 * s, bev_k=1.2, light=LIGHT,
                                             top=10, bottom=-30, y0=top, y1=base,
                                             terms=[(cyl, 1.0), (hgrain, 0.6), st.grain(seed + 2, 8)]),
            outline=0.6, outline_col=(6, 4, 4))
        st.img.alpha_composite(tinted(blur(m["planks"], P(0.2)), (6, 4, 3), 0.7))
        st.img.alpha_composite(tinted(m["door"], (5, 4, 4), 0.95))
        put(st, m["cap"], ROOF, shade(st, m["cap"], base=118, bev=1.6 * s, bev_k=1.4, light=LIGHT,
                                      terms=[(cyl, 0.6), st.grain(seed + 3, 10)]), outline=0.6,
            outline_col=(6, 3, 3), shadow=(0, 2 * s, 2 * s, 0.6))
        if lit_window:
            st.img.alpha_composite(tinted(m["win"], (90, 50, 20)))
            st.img = add_light(st.img, m["win"], (255, 170, 80), 0.7)
            st.img = add_light(st.img, mul(blur(m["win"], P(3 * s)), m["tower"]), (255, 140, 60), 0.5)
        else:
            st.img.alpha_composite(tinted(m["win"], (4, 3, 3), 0.9))
        put(st, m["cloth"], CANVAS, shade(st, m["cloth"], base=112, bev=0.8, bev_k=1.0, light=LIGHT,
                                          terms=[st.grain(seed + 4, 14)]))
        st.img.alpha_composite(tinted(mul(m["cloth"], m["lattice"]), (14, 10, 8), 0.5))
        lat = sub(m["lattice"], m["cloth"])
        put(st, lat, WOOD_DARK, shade(st, lat, base=104, bev=0, terms=[st.grain(seed + 5, 10)]))
        put(st, m["spar"], WOOD_DARK, shade(st, m["spar"], base=112, bev=0.6, bev_k=1.2, light=LIGHT),
            outline=0.4, outline_col=(6, 4, 3))
        put(st, m["hub"], IRON, shade(st, m["hub"], base=140, bev=0.8, bev_k=1.6, light=LIGHT))
        A = st.img.getchannel("A")
        rim(st, A, 1.0, 0, SUN, 0.42)
        rim(st, A, 0, 0.8, SUN, 0.18)
    img = Ly.img
    if haze_a:
        img.alpha_composite(tinted(mul(img.getchannel("A"), flat(st.size, 255)), haze_col, haze_a))
    st.img.alpha_composite(img)


def make_westfall_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H
    # Sky: near night at the top, a thin copper-rose band at the horizon.
    st.img = sky_column(st, [(0, (13, 13, 28)), (22, (19, 18, 35)), (42, (30, 25, 42)), (56, (48, 33, 46)),
                             (66, (76, 46, 48)), (74, (98, 58, 48)), (84, (90, 54, 46)), (128, (70, 42, 40))])
    glow = radial(st, SUN_X, 80, 170, 42, 40)
    st.img = add_light(st.img, glow, (110, 50, 30), 0.65)
    core = radial(st, SUN_X, 84, 54, 13, 14)
    st.img = add_light(st.img, core, (170, 80, 36), 0.55)
    # Faint stars high up.
    rnd = random.Random(1301)
    stars = st.m()
    for _ in range(46):
        st.ellipse(stars, rnd.uniform(0, W), rnd.uniform(1, 34), 0.45, 0.45, fill=rnd.randint(90, 255))
    st.img = add_light(st.img, mul(stars, profile_v(st.size, 0, P(40), lambda u: 255 * (1 - u))), (110, 110, 140),
                       0.6)
    # Streaky clouds, dark, lit rose from below near the sunset.
    cn = st.noise(16, 9, 1302, octaves=4, amp=1.0)
    band = profile_v(st.size, P(12), P(62), lambda u: 255 * math.sin(math.pi * u) ** 0.9)
    cm = blur(mul(cn.point(lambda v: int(clamp((v - 142) * 5, 0, 255))), band), P(0.7))
    st.img.alpha_composite(tinted(cm, (28, 23, 38), 0.8))
    under = sub(cm, offset(cm, 0, P(-2.2)))
    wide = radial(st, SUN_X, 70, 260, 60, 60)
    st.img = add_light(st.img, mul(blur(under, P(0.8)), ImageChops.lighter(wide, flat(st.size, 60))),
                       (150, 70, 56), 0.55)

    # Back hills, hazed into the horizon.
    back = st.poly(st.m(), wavy(W, 71, BACK_T) + [(W + 8, 130), (-8, 130)])
    bn = st.noise(30, 4, 1303, octaves=3, amp=0.7)
    put(st, back, HAZE, shade(st, back, base=126, bev=2.0, bev_k=0.25, light=LIGHT, top=14, bottom=-26, y0=64,
                              y1=100, terms=[(bn, 0.5)]))
    rim(st, back, 0, 1.0, SUN, 0.4, gate=scale_l(wide, 1.3))
    # The far windmill stands on the back hills.
    b2 = 71 + wave(W, MILL2_X, BACK_T) + 2
    windmill(st, MILL2_X, b2, 0.55, 0.9, (70, 44, 46), 0.45, False, 1304)

    # Middle hills: fields in stripes following the slope, hedgerows between them, tree clumps.
    def ym(x):
        return 81 + wave(W, x, MIDH_T)
    midh = st.poly(st.m(), wavy(W, 81, MIDH_T) + [(W + 8, 130), (-8, 130)])
    tones = st.m(128)
    hedge = st.m()
    rnd = random.Random(1305)
    # Boundaries start 30 texels in (and the last field runs on to W + 30), so no hedgerow sits on the seam.
    xs = [30.0]
    while xs[-1] < W - 30:
        xs.append(xs[-1] + rnd.uniform(46, 96))
    xs[-1] = W + 30
    offs = [0, 2.5, 5.5, 9.5, 14.5, 21, 30, 48]
    for xa, xb in zip(xs, xs[1:]):
        flip = rnd.random() < 0.5
        for j, (d0, d1) in enumerate(zip(offs, offs[1:])):
            pts_t, pts_b = [], []
            x = xa
            while True:
                pts_t.append((x, ym(x) + d0))
                pts_b.append((x, ym(x) + d1))
                if x >= xb:
                    break
                x = min(xb, x + 4)
            t = 168 if (j % 2 == 0) != flip else 92
            st.poly(tones, pts_t + pts_b[::-1], fill=int(t + rnd.uniform(-14, 14)))
            if rnd.random() < 0.25:
                st.line(hedge, pts_b, 0.9)
        st.line(hedge, [(xa, ym(xa) + 0.5), (xa + rnd.uniform(-6, 6), 128)], 1.1)
    fn = st.noise(40, 6, 1306, octaves=3, amp=0.8)
    sh = shade(st, midh, base=118, bev=2.0, bev_k=0.25, light=LIGHT, top=0, bottom=-40, y0=74, y1=104,
               terms=[(tones, 0.7), (fn, 0.5), st.grain(1307, 8)])
    put(st, midh, FIELD, sh)
    st.img.alpha_composite(tinted(blur(mul(hedge, midh), P(0.3)), (10, 8, 10), 0.85))
    rim(st, midh, 0, 1.0, SUN, 0.35, gate=scale_l(wide, 1.3))
    # Haze over the middle hills toward the horizon colour.
    st.img.alpha_composite(tinted(mul(midh, profile_v(st.size, P(74), P(100), lambda u: 255 * (1 - u))),
                                  (74, 44, 46), 0.35))
    trees = st.m()
    rnd = random.Random(1308)
    for tx in (64, 120, 182, 420, 452, 548, 784, 812, 904, 968):
        for _ in range(rnd.randint(2, 4)):
            r = rnd.uniform(2.0, 3.8)
            cx = tx + rnd.uniform(-6, 6)
            cy = ym(cx) - r * 0.7 + 1.5
            st.ellipse(trees, cx, cy, r * 1.1, r)
            for _ in range(5):
                a = rnd.uniform(0, 2 * math.pi)
                st.ellipse(trees, cx + math.cos(a) * r * 0.9, cy + math.sin(a) * r * 0.8, r * 0.45, r * 0.4)
    trees = blur(trees, P(0.3))
    put(st, trees, [(0, (4, 5, 6)), (128, (20, 22, 22)), (200, (40, 40, 34)), (255, (70, 64, 50))],
        shade(st, trees, base=118, bev=1.2, bev_k=1.0, light=LIGHT, terms=[st.grain(1309, 14)]))
    st.img.alpha_composite(tinted(trees, (60, 38, 44), 0.25))
    rim(st, trees, 0.8, 0, SUN, 0.3, gate=ImageChops.lighter(wide, flat(st.size, 40)))

    # A distant farmstead on the hills: a gambrel-roofed barn and a cottage with one lit window.
    bx = 872
    by = ym(bx + 10) + 4
    barn, win = st.m(), st.m()
    st.poly(barn, [(bx, by), (bx, by - 9), (bx + 3, by - 14), (bx + 9, by - 17), (bx + 15, by - 14),
                   (bx + 18, by - 9), (bx + 18, by)])
    st.poly(barn, [(bx + 20, by), (bx + 20, by - 6), (bx + 25, by - 10), (bx + 30, by - 6), (bx + 30, by)])
    st.rect(barn, bx + 26.5, by - 12, bx + 28, by - 7)
    st.rect(win, bx + 23, by - 4.5, bx + 24.6, by - 2.8)
    put(st, barn, ROOF, shade(st, barn, base=84, bev=0.8, bev_k=1.0, light=LIGHT, terms=[st.grain(1313, 10)]))
    st.img.alpha_composite(tinted(barn, (50, 32, 40), 0.35))
    rim(st, barn, 0.6, 0, SUN, 0.2)
    st.img = add_light(st.img, win, (255, 170, 80), 0.6)
    st.img = add_light(st.img, blur(win, P(2)), (255, 140, 60), 0.3)

    # The landmark windmill, then a dark near band of fields in front of its foot.
    windmill(st, MILL_X, MILL_BASE, 1.12, 0.32, (0, 0, 0), 0, True, 1310)
    near = st.poly(st.m(), wavy(W, 93, NEAR_T) + [(W + 8, 130), (-8, 130)])
    rows = profile_v(st.size, P(92), P(128), lambda u: 128 + 30 * math.sin(u * 2 * math.pi * 6))
    put(st, near, FIELD, shade(st, near, base=96, bev=1.6, bev_k=0.25, light=LIGHT, top=10, bottom=-40, y0=92,
                               y1=110, terms=[(rows, 0.5), (st.noise(50, 4, 1311, 3, 0.8), 0.5),
                                              st.grain(1312, 8)]), shadow=(0, -1, 2, 0.5))
    rim(st, near, 0, 1.0, SUN, 0.25, gate=ImageChops.lighter(scale_l(wide, 1.3), flat(st.size, 30)))
    # A soft dusk shade over the top of the sky.
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(30), lambda u: 255 * (1 - u) ** 1.5), (6, 5, 14), 0.4))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Westfall: mid

GROUND_Y = 104
BASE = GROUND_Y + 4


def wheat_patch(st, m, rnd, x0, x1, top, base):
    """A wheat field: a dense body of stalks under a ragged crown of ears leaning every way; the ends taper."""
    def crown(x):
        e = min(x - x0, x1 - x) / 12.0
        return top + 1.8 * math.sin(x * 0.17) + 1.0 * math.sin(x * 0.53 + 1) + (1 - smoothstep(0, 1, e)) * 10

    pts = []
    x = x0
    while x < x1:
        pts.append((x, crown(x) + 3))
        x += 1.5
    pts.append((x1, crown(x1) + 3))
    st.poly(m["wheat"], pts + [(x1 + 1, base), (x0 - 1, base)])
    x = x0 + 4
    while x <= x1 - 4:
        y = crown(x) - rnd.uniform(0.5, 3.0)
        lean = rnd.uniform(-1.2, 1.2)
        st.line(m["ears_back"], [(x, y + 5), (x + lean * 0.4, y + 2.4), (x + lean, y - 1.2)], 0.8)
        x += rnd.uniform(0.9, 1.8)
    x = x0 + rnd.uniform(0, 1)
    while x <= x1:
        y = crown(x) + rnd.uniform(-1.8, 2.5)
        lean = rnd.uniform(-1.0, 1.0)
        st.line(m["ears"], [(x, y + 2.6), (x + lean, y - 1.4)], 0.95)
        st.line(m["wtone"], [(x + lean * 0.2, y + 2.5), (x - lean * 0.6 + rnd.uniform(-0.8, 0.8), base)], 0.5,
                fill=rnd.randint(70, 196))
        if rnd.random() < 0.18:
            st.line(m["awns"], [(x + lean, y - 1.4), (x + lean * 2.2 + rnd.uniform(-0.8, 0.8), y - 3.8)], 0.3)
        x += rnd.uniform(0.75, 1.35)


def stook(st, m, x, base, h=18, w=10):
    st.poly(m["stook"], [(x - w / 2, base), (x + w / 2, base), (x + w * 0.18, base - h * 0.62), (x + w * 0.45, base - h),
                         (x + w * 0.1, base - h * 0.8), (x - w * 0.12, base - h * 1.02), (x - w * 0.45, base - h * 0.9),
                         (x - w * 0.2, base - h * 0.62)])
    st.rect(m["tie"], x - w * 0.24, base - h * 0.66, x + w * 0.24, base - h * 0.57)


def bale(st, m, x, base, r, w):
    """A round hay bale lying on its side: its round face (spiral lines) on the left, toward the sun."""
    st.rect(m["bale"], x, base - 2 * r, x + w, base)
    st.ellipse(m["bale"], x + w, base - r, r * 0.42, r)
    st.ellipse(m["face"], x, base - r, r * 0.42, r)
    for k in (0.75, 0.5, 0.26):
        st.ellipse(m["spiral"], x, base - r, r * 0.42 * k, r * k)
        st.ellipse(m["spiral_in"], x, base - r, r * 0.42 * k - 0.35, r * k - 0.35)
    for k in (0.33, 0.66):
        st.line(m["twine"], [(x + w * k, base - 2 * r), (x + w * k, base)], 0.5)


def fence(st, m, rnd, x0, x1, base, broken=()):
    xs = []
    x = x0
    while x <= x1:
        xs.append(x)
        x += rnd.uniform(13, 17)
    tops = []
    for i, px in enumerate(xs):
        lean = rnd.uniform(-1.6, 1.6)
        h = rnd.uniform(15, 18)
        st.poly(m["post"], [(px - 1.3, base), (px + 1.3, base), (px + 1.2 + lean, base - h), (px - 1.2 + lean, base - h)])
        tops.append((px + lean * 0.6, base - h))
    for i in range(len(xs) - 1):
        if i in broken:
            (ax, ay), (bx, by) = tops[i], tops[i + 1]
            st.line(m["rail"], [(ax, ay + 3), (bx - 4, base - 1)], 1.6)
            continue
        for fr in (3.5, 9.5):
            (ax, ay), (bx, by) = tops[i], tops[i + 1]
            st.line(m["rail"], [(ax, ay + fr), (bx, by + fr + rnd.uniform(-0.8, 0.8))], 1.6)


def pumpkins(st, m, rnd, x0, x1, base, n):
    for _ in range(n):
        x = rnd.uniform(x0, x1)
        y = base - rnd.uniform(-1, 3)
        rx, ry = rnd.uniform(3.2, 5.5), rnd.uniform(2.6, 4.0)
        st.ellipse(m["pump"], x, y - ry, rx, ry)
        for k in (0.35, 0.7):
            st.ellipse(m["ribs"], x, y - ry, rx * k, ry - 0.2)
            st.ellipse(m["ribs_in"], x, y - ry, rx * k - 0.4, ry - 0.5)
        st.line(m["stem"], [(x, y - 2 * ry + 0.5), (x + rnd.uniform(-1, 1.5), y - 2 * ry - 1.6)], 0.9)
        for _ in range(3):
            lx = x + rnd.uniform(-rx - 4, rx + 4)
            st.ellipse(m["leaf"], lx, base - rnd.uniform(0, 2.5), rnd.uniform(1.6, 2.8), rnd.uniform(1.0, 1.8))
    for _ in range(int(n * 0.8)):
        a = rnd.uniform(x0 - 4, x1 + 4)
        st.line(m["vine"], [(a, base - 0.5), (a + rnd.uniform(4, 9), base - rnd.uniform(0.5, 2.5)),
                            (a + rnd.uniform(9, 14), base)], 0.5)


def scarecrow(st, m, x, base):
    st.poly(m["pole"], [(x - 1.3, base), (x + 1.3, base), (x + 1.1, base - 46), (x - 1.1, base - 46)])
    st.rect(m["pole"], x - 15, base - 37.5, x + 15, base - 35.5)
    st.poly(m["shirt"], [(x - 7, base - 38), (x + 7, base - 38), (x + 8.5, base - 18), (x + 5, base - 20),
                         (x + 2.5, base - 16.5), (x - 1, base - 19.5), (x - 4.5, base - 17), (x - 8.5, base - 19.5)])
    st.poly(m["shirt"], [(x - 6, base - 38.5), (x - 15, base - 38), (x - 15.5, base - 33.5), (x - 6, base - 33)])
    st.poly(m["shirt"], [(x + 6, base - 38.5), (x + 14, base - 38), (x + 14.5, base - 33.5), (x + 6, base - 33)])
    st.rect(m["rope"], x - 7.5, base - 27, x + 7.5, base - 25.8)
    rnd = random.Random(1314)
    for (sx, sy, dx) in ((x - 15.5, base - 35.5, -1), (x + 14.5, base - 35.5, 1)):
        for _ in range(5):
            st.line(m["straw"], [(sx, sy + rnd.uniform(-1.5, 1.5)), (sx + dx * rnd.uniform(2, 4), sy +
                                                                     rnd.uniform(-1, 3.5))], 0.45)
    for _ in range(9):
        hx = x + rnd.uniform(-7, 7)
        st.line(m["straw"], [(hx, base - 18.5), (hx + rnd.uniform(-1.2, 1.2), base - rnd.uniform(13, 15.5))], 0.45)
    st.ellipse(m["head"], x, base - 42, 5.0, 5.4)
    st.ellipse(m["brim"], x, base - 46.5, 9.5, 1.8)
    st.poly(m["brim"], [(x - 5, base - 47), (x + 5, base - 47), (x + 2.5, base - 53), (x + 6, base - 55.5),
                        (x + 0.5, base - 54.5), (x - 3.5, base - 52)])
    st.ellipse(m["eyes"], x - 1.8, base - 42.5, 0.8, 0.8)
    st.ellipse(m["eyes"], x + 1.9, base - 42.5, 0.8, 0.8)
    st.line(m["eyes"], [(x - 2, base - 39.5), (x - 0.5, base - 39), (x + 1, base - 39.6), (x + 2.4, base - 39)], 0.45)
    # A crow on the right arm.
    cx, cy = x + 11, base - 38
    st.ellipse(m["crow"], cx, cy - 2.4, 2.6, 1.8)
    st.ellipse(m["crow"], cx + 2.2, cy - 4.2, 1.3, 1.2)
    st.poly(m["crow"], [(cx + 3.2, cy - 4.5), (cx + 5.2, cy - 4.0), (cx + 3.2, cy - 3.7)])
    st.poly(m["crow"], [(cx - 2, cy - 3), (cx - 5.5, cy - 1.2), (cx - 5, cy - 0.4), (cx - 1.8, cy - 1.6)])


def golem(st, m, gx, b):
    """A harvest golem, broken down and sitting slumped in a field: a riveted boiler torso leaning forward, a
    smokestack, the round head sunk on its chest with a cracked lens eye, legs stuck out in front, the far arm
    hanging to the dirt and the near arm ending in a great scythe whose tip has bitten into the ground."""
    # Far side (drawn darker, behind): leg, arm, claw, shoulder.
    st.line(m["far"], [(gx - 10, b - 6), (gx + 6, b - 9), (gx + 12, b - 1)], 6.0)
    st.rect(m["far"], gx + 7, b - 3, gx + 19, b + 0.5)
    st.line(m["far"], [(gx - 10, b - 36), (gx - 20, b - 19), (gx - 22, b - 3)], 4.4)
    st.ellipse(m["far"], gx - 10, b - 37, 5.5, 4.4)
    for fx in (-28, -24, -20):
        st.line(m["claw"], [(gx - 22, b - 3), (gx + fx, b + 0.5)], 1.2)
    # Torso, a little rounded at the hips, with plate seams, a furnace hatch and rivets.
    st.poly(m["torso"], [(gx - 14, b - 5), (gx + 9, b - 5), (gx + 14, b - 35), (gx + 8, b - 40), (gx - 6, b - 42),
                         (gx - 11, b - 38)])
    st.ellipse(m["torso"], gx - 2.5, b - 5.5, 11.5, 4.5)
    for k, yy in enumerate((b - 15, b - 27)):
        st.line(m["seam"], [(gx - 13 + k * 1.2, yy), (gx + 10.5 + k * 1.8, yy - 1)], 0.5)
        for j in range(5):
            st.ellipse(m["rivet"], gx - 10 + k * 1.2 + j * 4.6, yy + 1.4, 0.6, 0.6)
    st.poly(m["hatch"], [(gx - 4, b - 25), (gx + 7, b - 26), (gx + 8.5, b - 16), (gx - 3, b - 15)])
    for k in range(4):
        st.line(m["grate"], [(gx - 2.5, b - 22.5 + k * 2.2), (gx + 7, b - 23.2 + k * 2.2)], 0.5)
    st.line(m["pipe"], [(gx - 7, b - 39), (gx - 10, b - 53)], 3.4)
    st.line(m["pipe"], [(gx + 1, b - 41), (gx, b - 48)], 2.4)
    st.rect(m["cap"], gx - 13.5, b - 55, gx - 6.5, b - 52.5)
    st.rect(m["cap"], gx - 2.2, b - 49.5, gx + 2.2, b - 47.5)
    # Near leg, stuck out in front.
    st.line(m["limb"], [(gx - 4, b - 7), (gx + 14, b - 6), (gx + 21, b - 1)], 6.5)
    st.rect(m["foot"], gx + 16, b - 3.5, gx + 30, b + 0.5)
    st.ellipse(m["joint"], gx + 14, b - 6, 3.6, 3.6)
    # The head, sunk forward onto the chest.
    st.ellipse(m["head"], gx + 15, b - 33, 8.5, 7.5)
    st.poly(m["head"], [(gx + 7, b - 30), (gx + 23, b - 29), (gx + 22, b - 25), (gx + 8, b - 26)])
    st.ellipse(m["ring"], gx + 19.5, b - 32, 3.8, 3.8)
    st.ellipse(m["eye"], gx + 19.5, b - 32, 2.7, 2.7)
    st.line(m["crack"], [(gx + 18, b - 34), (gx + 20, b - 32), (gx + 19.5, b - 30.5)], 0.35)
    # Near arm and the scythe.
    st.ellipse(m["pauld"], gx + 10, b - 36, 6.5, 5.0)
    st.line(m["limb"], [(gx + 12, b - 33), (gx + 24, b - 22)], 5.0)
    st.line(m["limb"], [(gx + 24, b - 22), (gx + 32, b - 12)], 4.4)
    st.ellipse(m["joint"], gx + 24, b - 22, 3.2, 3.2)
    st.rect(m["haft"], gx + 29, b - 16, gx + 35, b - 9)
    st.poly(m["blade"], [(gx + 32, b - 15), (gx + 40, b - 25), (gx + 50, b - 29.5), (gx + 60, b - 28),
                         (gx + 67, b - 22), (gx + 71, b - 13), (gx + 73, b - 4), (gx + 72.5, b + 0.8),
                         (gx + 70.5, b - 8), (gx + 66.5, b - 17.5), (gx + 59.5, b - 23.8), (gx + 50, b - 25.6),
                         (gx + 42, b - 22), (gx + 36, b - 12)])


def farmhouse(st, m, rnd, x0, b):
    """The burned farmhouse: a stone chimney still standing, a charred frame, a sagging ridge, broken rafters,
    a scrap of roof, burnt wall boards and a rubble heap."""
    st.poly(m["chimney"], [(x0, b), (x0 + 13, b), (x0 + 11.5, b - 60), (x0 + 1.5, b - 60)])
    st.rect(m["chimney"], x0, b - 63, x0 + 13, b - 59)
    wall = [(x0 + 12, b)]
    x = x0 + 12
    while x < x0 + 100:
        wall.append((x, b - rnd.uniform(12, 24)))
        x += rnd.uniform(2.5, 6)
    wall += [(x0 + 100, b - 10), (x0 + 101, b)]
    st.poly(m["wall"], wall)
    x = x0 + 14
    while x < x0 + 100:
        st.line(m["wall_ln"], [(x, b - 26), (x, b)], 0.5)
        x += 4.2
    for px, h, cut in ((x0 + 30, 50, 2), (x0 + 62, 44, -3), (x0 + 96, 34, 4)):
        st.poly(m["frame"], [(px - 2, b), (px + 2, b), (px + 2, b - h + cut), (px - 2, b - h - cut)])
    st.line(m["frame"], [(x0 + 12, b - 50), (x0 + 30, b - 49), (x0 + 62, b - 43), (x0 + 74, b - 38)], 2.6)
    st.line(m["frame"], [(x0 + 74, b - 38), (x0 + 84, b - 20)], 2.4)
    st.line(m["frame"], [(x0 + 12, b - 28), (x0 + 100, b - 28)], 2.0)
    for (ax, ay, bx, by) in ((x0 + 22, b - 49, x0 + 4, b - 30), (x0 + 40, b - 47, x0 + 50, b - 34),
                             (x0 + 52, b - 45, x0 + 70, b - 30), (x0 + 30, b - 49, x0 + 38, b - 58),
                             (x0 + 88, b - 32, x0 + 104, b - 24)):
        st.line(m["frame"], [(ax, ay), (bx, by)], 1.5)
    st.poly(m["roof"], [(x0 + 12, b - 51), (x0 + 28, b - 50), (x0 + 25, b - 41), (x0 + 19, b - 43),
                        (x0 + 13, b - 36)])
    for k in range(4):
        st.line(m["roof_ln"], [(x0 + 12, b - 49 + k * 3.4), (x0 + 28, b - 48.5 + k * 3.2)], 0.5)
    for _ in range(46):
        u = rnd.random()
        rx = x0 + 16 + 82 * u
        hh = 13 * math.sin(math.pi * u) ** 0.7
        ry = b - rnd.uniform(0, 1) * hh
        st.ellipse(m["rubble"], rx, ry, rnd.uniform(1.8, 4.2), rnd.uniform(1.2, 2.6))
        if rnd.random() < 0.4:
            a = rnd.uniform(-0.6, 0.6)
            ln = rnd.uniform(6, 14)
            st.line(m["frame"], [(rx, ry), (rx + ln * math.cos(a), ry - ln * abs(math.sin(a)) - 1)], 1.3)
        if rnd.random() < 0.16 and ry > b - 8:
            st.ellipse(m["ember"], rx + rnd.uniform(-2, 2), ry + rnd.uniform(-1, 1), 0.55, 0.45,
                       fill=rnd.randint(110, 255))
    for k in range(4):
        for j in range(3):
            st.rect(m["mortar"], x0 + (j % 2) * 2.2 + j * 4.4 - 1, b - 60 + k * 15 + j * 5,
                    x0 + 14, b - 59.6 + k * 15 + j * 5)


def make_westfall_mid():
    st = Strip(1024, 128)
    W = st.W
    # Ground: dry dirt with a grassy top edge.
    g = ground_mask(st, 1320, GROUND_Y, amp=2.0)
    stones = pebbles(st, 1321, 120, GROUND_Y, 126, 0.8, 2.0)
    sh = shade(st, g, base=110, bev=2.0, bev_k=1.0, light=LIGHT, top=20, bottom=-34, y0=GROUND_Y - 3, y1=128,
               terms=[(st.noise(60, 4, 1322, 3, 0.9), 0.8), st.grain(1323, 8), (bevel(stones, P(1.0), 1.2, light=LIGHT), 0.35)])
    put(st, g, EARTH, sh, shadow=(0, -1.5, 3, 0.5))

    m = {k: st.m() for k in ("wheat", "ears", "ears_back", "awns", "stook", "tie", "bale", "face", "spiral", "spiral_in", "twine",
                             "post", "rail", "pump", "ribs", "ribs_in", "stem", "leaf", "vine", "grass")}
    m["wtone"] = st.m(128)
    rnd = random.Random(1326)
    wheat_patch(st, m, rnd, 5, 114, 86, BASE)
    wheat_patch(st, m, rnd, 786, 918, 88, BASE)
    wheat_patch(st, m, rnd, 520, 552, 92, BASE)
    rf = random.Random(1327)
    fence(st, m, rf, 216, 296, BASE + 1, broken=(3,))
    fence(st, m, rf, 690, 772, BASE, broken=(1,))
    fence(st, m, rf, 930, 976, BASE + 1)
    for sx, sb, h in ((158, BASE + 1, 18), (176, BASE, 16), (196, BASE + 1, 17), (838, BASE + 1, 17), (862, BASE, 15),
                      (884, BASE + 1, 18), (432, BASE + 1, 15)):
        stook(st, m, sx, sb, h=h, w=h * 0.58)
    for bx, bb, r, w in ((10, BASE + 1, 7.5, 18), (704, BASE + 1, 8, 20), (730, BASE, 7, 17), (716, BASE - 13.5, 6.5, 16),
                         (978, BASE + 1, 7.5, 19)):
        bale(st, m, bx, bb, r, w)
    pumpkins(st, m, random.Random(1328), 300, 372, BASE + 1, 13)

    rnd = random.Random(1329)
    tufts(st, m["grass"], rnd, 260, 0, W, GROUND_Y - 1, GROUND_Y + 5, 3, 8)

    # Contact shadows.
    solid = st.m()
    for k in ("wheat", "stook", "bale", "post", "pump"):
        solid = ImageChops.lighter(solid, m[k])
    foot = mul(solid, profile_v(st.size, P(BASE - 10), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.85), (0, 0, 0)))

    vgrain = streaks(st, 1330, vertical=True, density=2.2)
    put(st, m["ears_back"], WHEAT, shade(st, m["ears_back"], base=104, bev=0, terms=[st.grain(1357, 22)]))
    put(st, m["wheat"], WHEAT, shade(st, m["wheat"], base=118, bev=1.0, bev_k=0.6, light=LIGHT, top=10, bottom=-56,
                                     y0=84, y1=BASE, terms=[(m["wtone"], 0.9), (st.noise(60, 4, 1356, 2, 0.8), 0.6),
                                                            st.grain(1331, 10)]))
    st.img.alpha_composite(tinted(m["awns"], (120, 96, 56), 0.45))
    put(st, m["ears"], WHEAT, shade(st, m["ears"], base=150, bev=0.5, bev_k=1.2, light=LIGHT,
                                    terms=[st.grain(1332, 22)]))
    put(st, m["stook"], WHEAT, shade(st, m["stook"], base=128, bev=1.6, bev_k=1.3, light=LIGHT,
                                     terms=[(vgrain, 1.0), st.grain(1333, 12)]), outline=0.5, outline_col=(10, 6, 3))
    put(st, m["tie"], LEATHER, shade(st, m["tie"], base=120, bev=0.5))
    put(st, m["bale"], WHEAT, shade(st, m["bale"], base=110, bev=2.6, bev_k=1.2, light=LIGHT,
                                    terms=[(streaks(st, 1334, vertical=False, density=3.0), 0.9), st.grain(1335, 14)]),
        outline=0.6, outline_col=(10, 6, 3))
    put(st, m["face"], WHEAT, shade(st, m["face"], base=142, bev=1.0, bev_k=1.0, light=LIGHT,
                                    terms=[st.grain(1336, 18)]))
    st.img.alpha_composite(tinted(sub(m["spiral"], m["spiral_in"]), (30, 20, 8), 0.6))
    st.img.alpha_composite(tinted(m["twine"], (24, 16, 8), 0.7))
    hgrain = streaks(st, 1337, vertical=False, density=2.0)
    put(st, m["rail"], WOOD_DARK, shade(st, m["rail"], base=128, bev=0.7, bev_k=1.2, light=LIGHT,
                                        terms=[(hgrain, 0.7)]), outline=0.4, outline_col=(6, 4, 2),
        shadow=(1.5, 2, 1.5, 0.5))
    put(st, m["post"], WOOD_DARK, shade(st, m["post"], base=124, bev=0.9, bev_k=1.4, light=LIGHT,
                                        terms=[(vgrain, 0.6)]), outline=0.4, outline_col=(6, 4, 2))
    put(st, m["vine"], LEAF, shade(st, m["vine"], base=110, bev=0))
    put(st, m["leaf"], LEAF, shade(st, m["leaf"], base=118, bev=0.7, bev_k=1.4, light=LIGHT,
                                   terms=[st.grain(1338, 14)]))
    put(st, m["pump"], PUMPKIN, shade(st, m["pump"], base=112, bev=2.2, bev_k=1.3, light=LIGHT,
                                      terms=[st.grain(1339, 8)]), outline=0.4, outline_col=(12, 5, 2))
    st.img.alpha_composite(tinted(mul(sub(m["ribs"], m["ribs_in"]), m["pump"]), (40, 14, 3), 0.55))
    put(st, m["stem"], LEAF, shade(st, m["stem"], base=120, bev=0))

    # The scarecrow.
    sc = {k: st.m() for k in ("pole", "shirt", "rope", "straw", "head", "brim", "eyes", "crow")}
    scarecrow(st, sc, 132, BASE + 1)
    put(st, sc["pole"], WOOD_DARK, shade(st, sc["pole"], base=124, bev=0.8, bev_k=1.4, light=LIGHT,
                                         terms=[(vgrain, 0.6)]), outline=0.4, outline_col=(6, 4, 2),
        shadow=(2, 1, 1.5, 0.5))
    folds = st.noise(int(W / 3), 2, 1340, octaves=2, amp=1.0)
    put(st, sc["shirt"], [(0, (8, 8, 12)), (70, (22, 26, 36)), (128, (40, 46, 60)), (190, (70, 76, 86)),
                          (255, (120, 120, 120))],
        shade(st, sc["shirt"], base=118, bev=1.0, bev_k=1.2, light=LIGHT, terms=[(folds, 0.7), st.grain(1341, 12)]),
        outline=0.5, outline_col=(4, 4, 6))
    put(st, sc["rope"], LEATHER, shade(st, sc["rope"], base=130, bev=0.4))
    put(st, sc["straw"], WHEAT, shade(st, sc["straw"], base=150, bev=0, terms=[st.grain(1342, 20)]))
    put(st, sc["head"], CANVAS, shade(st, sc["head"], base=120, bev=1.6, bev_k=1.3, light=LIGHT,
                                      terms=[st.grain(1343, 14)]), outline=0.4, outline_col=(6, 4, 3))
    st.img.alpha_composite(tinted(sc["eyes"], (6, 4, 3), 0.9))
    put(st, sc["brim"], WHEAT, shade(st, sc["brim"], base=104, bev=1.0, bev_k=1.3, light=LIGHT,
                                     terms=[st.grain(1344, 12)]), outline=0.4, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(blur(sc["crow"], P(0.2)), (6, 6, 9)))

    # The harvest golem.
    gm = {k: st.m() for k in ("far", "claw", "torso", "seam", "rivet", "hatch", "grate", "pipe", "cap", "limb",
                              "foot", "joint", "head", "ring", "eye", "crack", "pauld", "haft", "blade")}
    GX = 474
    golem(st, gm, GX, BASE + 1)
    gsolid = st.m()
    for k in ("far", "torso", "limb", "foot", "blade"):
        gsolid = ImageChops.lighter(gsolid, gm[k])
    st.img.alpha_composite(tinted(scale_l(blur(offset(mul(gsolid, profile_v(st.size, P(BASE - 14), P(BASE + 2),
                                                                                 lambda u: 255 * u)), P(4), P(1)),
                                               P(3.5)), 0.9), (0, 0, 0)))
    rust = st.noise(70, 8, 1345, octaves=3, amp=1.0)
    rust_m = rust.point(lambda v: int(clamp((v - 118) * 5, 0, 255)))

    def metal(k, base, bev, top=0, bottom=0, y0=0, y1=None, outline=0.6, rusty=1.0):
        sh = shade(st, gm[k], base=base, bev=bev, bev_k=1.4, light=LIGHT, top=top, bottom=bottom, y0=y0, y1=y1,
                   terms=[(rust, 0.4), st.grain(1346, 8)])
        put(st, gm[k], IRON, sh, outline=outline, outline_col=(5, 4, 4))
        if rusty:
            st.img.alpha_composite(material(scale_l(mul(gm[k], rust_m), rusty), RUST, sh))

    metal("far", 96, 1.2)
    st.img.alpha_composite(tinted(gm["claw"], (18, 14, 12)))
    metal("pipe", 116, 1.0)
    st.img.alpha_composite(material(gm["cap"], IRON, shade(st, gm["cap"], base=120, bev=0.6, light=LIGHT)))
    metal("torso", 124, 3.0, top=16, bottom=-30, y0=BASE - 42, y1=BASE)
    st.img.alpha_composite(tinted(mul(gm["seam"], gm["torso"]), (8, 6, 6), 0.8))
    st.img.alpha_composite(tinted(mul(gm["rivet"], gm["torso"]), (170, 150, 128), 0.55))
    metal("hatch", 104, 0.8, outline=0.4, rusty=0.6)
    st.img.alpha_composite(tinted(mul(gm["grate"], gm["hatch"]), (4, 3, 3), 0.9))
    metal("limb", 120, 1.4)
    metal("foot", 112, 0.8)
    metal("joint", 140, 1.0, outline=0.3, rusty=0.5)
    metal("pauld", 140, 1.8)
    metal("head", 128, 2.6)
    put(st, gm["ring"], BRASS, shade(st, gm["ring"], base=110, bev=0.8, bev_k=1.6, light=LIGHT))
    put(st, gm["eye"], [(0, (4, 4, 6)), (128, (22, 20, 24)), (255, (90, 80, 70))],
        shade(st, gm["eye"], base=120, bev=1.4, bev_k=1.4, light=(0.6, 0.8)))
    st.img.alpha_composite(tinted(gm["crack"], (110, 100, 90), 0.7))
    put(st, gm["haft"], WOOD_DARK, shade(st, gm["haft"], base=110, bev=0.6))
    put(st, gm["blade"], IRON, shade(st, gm["blade"], base=146, bev=1.6, bev_k=1.6, light=LIGHT,
                                     terms=[(rust, 0.35)]), outline=0.5, outline_col=(5, 4, 4))
    st.img.alpha_composite(material(scale_l(mul(gm["blade"], rust_m), 0.5), RUST,
                                    shade(st, gm["blade"], base=120, bev=0)))
    edge = sub(gm["blade"], offset(gm["blade"], 0, P(-0.9)))
    st.img = add_light(st.img, blur(edge, P(0.25)), (210, 200, 190), 0.55)
    back_e = sub(gm["blade"], offset(gm["blade"], P(0.8), P(0.8)))
    st.img = add_light(st.img, blur(back_e, P(0.3)), SUN, 0.3)
    gt = st.m()
    tufts(st, gt, random.Random(1347), 26, GX - 30, GX + 76, BASE - 0.5, BASE + 1.5, 2.5, 5.5)
    put(st, gt, DRYGRASS, shade(st, gt, base=112, bev=0, terms=[st.grain(1355, 20)]))

    # The burned farmhouse.
    FX = 560
    fm = {k: st.m() for k in ("chimney", "mortar", "wall", "wall_ln", "frame", "roof", "roof_ln", "rubble", "ember")}
    farmhouse(st, fm, random.Random(1348), FX, BASE + 1)
    fsolid = ImageChops.lighter(ImageChops.lighter(fm["chimney"], fm["wall"]), fm["rubble"])
    st.img.alpha_composite(tinted(scale_l(blur(offset(mul(fsolid, profile_v(st.size, P(BASE - 10), P(BASE + 2),
                                                                                 lambda u: 255 * u)), P(4), P(1)),
                                               P(3)), 0.85), (0, 0, 0)))
    put(st, fm["chimney"], STONE, shade(st, fm["chimney"], base=112, bev=1.6, bev_k=1.2, light=LIGHT,
                                        terms=[(st.noise(90, 20, 1349, 2, 1.0), 0.7), st.grain(1350, 12)]),
        outline=0.5, outline_col=(5, 4, 4))
    st.img.alpha_composite(tinted(mul(fm["mortar"], fm["chimney"]), (10, 8, 8), 0.7))
    soot = profile_v(st.size, P(BASE - 64), P(BASE - 40), lambda u: 255 * (1 - u))
    st.img.alpha_composite(tinted(mul(fm["chimney"], soot), (6, 5, 5), 0.7))
    char_n = st.noise(80, 10, 1351, octaves=3, amp=1.0)
    put(st, fm["wall"], CHAR, shade(st, fm["wall"], base=128, bev=0.8, bev_k=1.2, light=LIGHT, top=-20, bottom=20,
                                    y0=BASE - 26, y1=BASE, terms=[(char_n, 0.8), (vgrain, 0.5)]),
        outline=0.4, outline_col=(3, 2, 2))
    st.img.alpha_composite(tinted(mul(fm["wall_ln"], fm["wall"]), (2, 2, 2), 0.8))
    put(st, fm["roof"], ROOF, shade(st, fm["roof"], base=100, bev=1.0, bev_k=1.2, light=LIGHT,
                                    terms=[(char_n, 0.8)]), outline=0.4, outline_col=(4, 2, 2))
    st.img.alpha_composite(tinted(mul(fm["roof_ln"], fm["roof"]), (6, 3, 2), 0.7))
    put(st, fm["frame"], CHAR, shade(st, fm["frame"], base=120, bev=0.8, bev_k=1.4, light=LIGHT,
                                     terms=[(char_n, 0.6), st.grain(1352, 12)]), outline=0.4, outline_col=(2, 2, 2),
        shadow=(1.5, 1.5, 1.5, 0.5))
    put(st, fm["rubble"], CHAR, shade(st, fm["rubble"], base=118, bev=1.0, bev_k=1.6, light=LIGHT,
                                      terms=[st.grain(1353, 16)]), outline=0.3, outline_col=(2, 2, 2))

    # Grass along the ground's top, in front of the props' feet.
    put(st, m["grass"], DRYGRASS, shade(st, m["grass"], base=118, bev=0, top=20, bottom=-20, y0=GROUND_Y - 8,
                                        y1=GROUND_Y + 5, terms=[st.grain(1354, 18)]))

    # Light: a dusky violet ambient, a warm low key from the left, the embers' pool round the farmhouse.
    pool = radial(st, FX + 56, BASE - 6, 46, 20, 14)
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.35 + 0.65 * u))
    lt = light_rgb(st, (98, 86, 104), [(key, (70, 46, 34), 0.6), (pool, EMBER, 0.55)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    solidA = A.point(lambda v: 255 if v > 200 else 0)
    rim(st, solidA, 1.2, 0, SUN, 0.38)
    rim(st, mul(solidA, profile_v(st.size, P(GROUND_Y - 4), P(GROUND_Y - 2), lambda u: 255 * (1 - u))),
        0, 1.0, SUN, 0.14)
    # Smoke from the farmhouse, behind everything on this layer, lit by the embers at its foot.
    smoke = st.m()
    rnd = random.Random(1324)
    for k in range(40):
        u = k / 39
        sx = FX + 52 + 40 * u ** 1.4 + rnd.uniform(-3, 3)
        sy = BASE - 18 - 96 * u
        r = 4 + 16 * u
        st.ellipse(smoke, sx, sy, r * 1.3, r * 0.8, fill=int(200 * (1 - u) ** 0.8 + 30))
    sn = st.noise(60, 10, 1325, octaves=3, amp=1.0)
    smoke = mul(blur(smoke, P(4)), sn.point(lambda v: int(clamp((v - 70) * 2.2, 0, 255))))
    sm = tinted(smoke, (78, 68, 72), 0.85)
    sm = add_light(sm, mul(smoke, radial(st, FX + 54, BASE - 14, 26, 22, 12)), EMBER, 0.35)
    sm.alpha_composite(st.img)
    st.img = sm

    # Embers in the rubble and their glow.
    st.img = add_light(st.img, fm["ember"], (255, 140, 60), 0.85)
    st.img = add_light(st.img, mul(blur(fm["ember"], P(2.5)), A), EMBER, 1.2)
    st.img = add_light(st.img, mul(radial(st, FX + 56, BASE - 4, 34, 7, 6), A), EMBER, 0.35)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Westfall: floor

TRACK0, TRACK1 = 26.5, 51.0     # the dusty track (stage 114.5..139)
RUT_B, RUT_F = 31.0, 45.0       # wheel ruts
WALK_Y = 58                     # the front band (stage 146)


def make_westfall_floor():
    st = Strip(512, 128)
    W = st.W
    # The opaque ground under everything: dry verge earth.
    g = st.poly(st.m(), wavy(W, FLOOR_LIP, [(0.8, 3, 0.4), (0.5, 8, 2.0), (0.3, 19, 1.0)], step=3) +
                [(W + 8, 132), (-8, 132)])
    sh = shade(st, g, base=104, bev=2.0, bev_k=1.0, light=LIGHT, top=10, bottom=-10, y0=FLOOR_LIP, y1=WALK_Y,
               terms=[(st.noise(48, 6, 1361, 3, 0.9), 0.8), st.grain(1362, 9)])
    put(st, g, EARTH, sh, shadow=(0, -2, 3, 0.6))
    # The track: packed dust with soft wavy edges.
    track = st.poly(st.m(), wavy(W, TRACK0, [(0.8, 3, 0.2), (0.5, 7, 1.4)]) +
                    wavy(W, TRACK1, [(0.9, 2, 2.2), (0.5, 9, 0.6)])[::-1])
    track = blur(track, P(1.2))
    pebs = stones(st, 1363, 60, TRACK0 + 1.5, TRACK1 - 1.5, 0.5, 1.2)
    dn = st.noise(40, 8, 1364, octaves=4, amp=0.9)
    sh = shade(st, track, base=132, bev=0, top=10, bottom=-14, y0=TRACK0, y1=TRACK1,
               terms=[(dn, 0.6), st.grain(1365, 10), (bevel(pebs, P(0.8), 1.4, light=LIGHT), 0.5)])
    put(st, track, DUST, sh)
    # Wheel ruts: dark grooves, a lit lip of thrown-up dust on their front edge.
    for y, t, seed in ((RUT_B, 1.6, 1366), (RUT_F, 2.4, 1367)):
        terms = [(0.7, 2, seed % 7), (0.4, 5, seed % 5)]
        groove = st.line(st.m(), wavy(W, y, terms), t)
        lip = st.line(st.m(), wavy(W, y + t * 0.75, terms), t * 0.45)
        st.img.alpha_composite(tinted(blur(groove, P(0.6)), (6, 5, 4), 0.75))
        st.img.alpha_composite(tinted(blur(lip, P(0.5)), (120, 100, 74), 0.25))
    # Stones on the track.
    put(st, pebs, STONE, shade(st, pebs, base=118, bev=0.7, bev_k=1.4, light=LIGHT,
                               terms=[st.grain(1368, 14)]), shadow=(0.6, 0.6, 0.6, 0.35))
    # Grass: a thick back verge (its blades reach above the lip), a sparse hump between the ruts, a front verge.
    grass = st.m()
    rnd = random.Random(1369)
    tufts(st, grass, rnd, 170, 0, W, FLOOR_LIP + 1, TRACK0 + 1, 3, 7, clear=5)
    tufts(st, grass, rnd, 22, 0, W, RUT_B + 4, RUT_F - 3, 1.5, 3, blades=(2, 4), clear=5)
    tufts(st, grass, rnd, 150, 0, W, TRACK1 - 1, WALK_Y, 3, 6, clear=5)
    put(st, grass, DRYGRASS, shade(st, grass, base=116, bev=0, terms=[st.grain(1370, 22)]))

    # The ploughed field in front: furrows widening toward the viewer, stubble and clods.
    field = st.rect(st.m(), -2, WALK_Y - 1, W + 2, 132)
    put(st, field, EARTH, shade(st, field, base=150, bev=0, terms=[(st.noise(30, 10, 1371, 3, 0.9), 0.7),
                                                                   st.grain(1372, 8)]))
    troughs, crests, stubble = st.m(), st.m(), st.m()
    rnd = random.Random(1373)
    y = WALK_Y
    r = 0
    while y < 130:
        h = 4.2 * 1.17 ** r
        terms = [(0.25 * h, 1, rnd.uniform(0, 6.28)), (0.12 * h, 3, rnd.uniform(0, 6.28))]
        st.line(troughs, wavy(W, y + h, terms), 0.25 * h + 0.4)
        st.line(crests, wavy(W, y + h * 0.42, terms), 0.22 * h)
        for _ in range(int(70 / (1 + r * 0.35))):
            sx = rnd.uniform(3, W - 3)
            sy = y + h * 0.42 + wave(W, sx, terms) + rnd.uniform(-0.6, 0.6)
            ln = rnd.uniform(0.8, 1.8) * (h / 4.2)
            st.line(stubble, [(sx, sy), (sx + rnd.uniform(-0.4, 0.4) * ln, sy - ln)], 0.35 + 0.05 * h)
        y += h
        r += 1
    st.img.alpha_composite(tinted(blur(crests, P(0.8)), (130, 104, 72), 0.45))
    st.img.alpha_composite(tinted(blur(troughs, P(0.5)), (4, 3, 3), 0.8))
    clods = stones(st, 1374, 90, WALK_Y + 2, 126, 0.6, 1.8)
    put(st, clods, EARTH, shade(st, clods, base=124, bev=0.7, bev_k=1.5, light=LIGHT, terms=[st.grain(1375, 10)]))
    put(st, stubble, DRYGRASS, shade(st, stubble, base=140, bev=0, terms=[st.grain(1376, 20)]))
    # The verge edge in front of the field: a dark shadow under the grass.
    edge = st.rect(st.m(), -2, WALK_Y - 1.5, W + 2, WALK_Y + 1.5)
    st.img.alpha_composite(tinted(blur(edge, P(1.5)), (4, 3, 3), 0.5))

    # Light: a dim dusk ambient, a warm low key on the track, the front falling into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (96, 86, 102), [(key, (150, 110, 78), 0.95)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    rim(st, grass, 0.8, 0, SUN, 0.25, gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, A), (4, 3, 6), 0.26))
    return st.finish(transparent=True)


JOBS = [
    ("westfall_far", make_westfall_far),
    ("westfall_mid", make_westfall_mid),
    ("westfall_floor", make_westfall_floor),
]
