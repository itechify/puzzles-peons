"""Loch Modan (#70): the dwarven highland late in the afternoon, the Stonewrought Dam across the loch.

Layer             Size      y    Speed  Contents
loch_modan_far    1024x128   0   0.25   opaque: a cool sky going to dusk (deep slate blue above, a warm band low on
                                        the left where the sun is going down), soft clouds lit from below, a range
                                        of snow-capped peaks with alpenglow on their sunward faces, and the
                                        Stonewrought Dam (x 88..316, inside floor 1's window): a long grey wall
                                        between two crags, a parapet with drain ports, end bastions and a sluice
                                        house under stepped dwarven caps, battered counterforts, deep blind arches
                                        over a sill and a wet plinth in the blue-grey loch, which reflects the dam
                                        and the peaks. Further on, rolling
                                        green-brown hills with dark pines and a dwarven watchtower. Its bottom rows
                                        hide behind mid.
loch_modan_mid    1024x128   0   0.6    transparent: on a strip of highland grass (y 104+), the Silver Stream Mine
                                        (a rock outcrop over the seam, a timbered mouth with a lantern, rails and a
                                        cart heaped with silver ore, kobold candles), low boulders, reeds, a fence
                                        and a dry-stone dyke under the dam, a stand of dark pines, a Thelsamar house
                                        (stone walls, a steep timbered gable, lit windows, a chimney), an open forge,
                                        barrels, a trogg cave in a rocky bank with a cairn and bones, and an ogre
                                        hut of hides on poles with tusks and a skull totem.
loch_modan_floor   512x128  88   1.0    transparent rows 0..20 (grass tips), then a grassy verge, a highland dirt
                                        road (ruts, gravel and flat fieldstones under the feet line), a front verge
                                        and a dark turf band with heather and rocks that darkens toward the front.

The sun sits low on the left (west) everywhere: bevels and rim lights come from the left.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

SEED = 7000
LIGHT = (-0.8, -0.6)            # the low sun, from the left
SUN = (255, 176, 120)           # late warm light
ALPEN = (240, 150, 140)         # alpenglow on the snow

SNOW = [(0, (22, 26, 44)), (80, (58, 64, 92)), (128, (88, 94, 122)), (180, (124, 124, 148)), (225, (160, 152, 164)),
        (255, (190, 176, 178))]
PEAK = [(0, (12, 14, 24)), (70, (28, 32, 48)), (128, (46, 50, 68)), (180, (66, 68, 86)), (230, (92, 90, 104)),
        (255, (120, 114, 124))]
CRAG = [(0, (6, 7, 10)), (60, (20, 22, 28)), (128, (40, 42, 48)), (180, (62, 62, 66)), (230, (92, 88, 88)),
        (255, (124, 116, 110))]
DAMSTONE = [(0, (8, 8, 11)), (60, (30, 31, 38)), (128, (62, 63, 70)), (175, (90, 89, 94)), (220, (122, 118, 118)),
            (255, (160, 152, 146))]
HILL = [(0, (6, 8, 6)), (60, (20, 26, 18)), (128, (42, 50, 32)), (180, (66, 70, 42)), (230, (98, 96, 60)),
        (255, (132, 124, 86))]
PINE = [(0, (2, 5, 6)), (60, (7, 14, 13)), (128, (16, 30, 25)), (180, (30, 46, 35)), (230, (54, 68, 50)),
        (255, (92, 100, 78))]
GRASS = [(0, (5, 7, 4)), (60, (18, 24, 12)), (128, (42, 50, 24)), (180, (68, 74, 36)), (230, (104, 104, 58)),
         (255, (144, 138, 92))]
ROAD = [(0, (8, 6, 5)), (60, (28, 22, 17)), (128, (60, 48, 36)), (180, (92, 76, 56)), (230, (130, 112, 86)),
        (255, (170, 152, 122))]
GRANITE = [(0, (6, 6, 8)), (60, (26, 26, 30)), (128, (58, 57, 60)), (180, (90, 87, 86)), (225, (128, 122, 116)),
           (255, (172, 164, 152))]
SHINGLE = [(0, (6, 4, 3)), (60, (22, 15, 11)), (128, (46, 33, 24)), (180, (72, 54, 38)), (230, (106, 82, 58)),
           (255, (142, 114, 84))]
HIDE = [(0, (12, 8, 6)), (60, (40, 28, 19)), (128, (80, 58, 38)), (180, (114, 88, 58)), (230, (152, 124, 86)),
        (255, (190, 164, 122))]
BONE = [(0, (10, 9, 8)), (60, (40, 38, 34)), (128, (92, 86, 74)), (180, (134, 126, 108)), (230, (174, 166, 144)),
        (255, (210, 202, 180))]
SILVER = [(0, (10, 12, 16)), (60, (38, 44, 54)), (128, (84, 92, 106)), (180, (132, 142, 156)), (230, (186, 194, 206)),
          (255, (230, 234, 242))]
HEATHER = [(0, (8, 5, 8)), (60, (26, 16, 24)), (128, (52, 34, 48)), (190, (82, 58, 74)), (255, (122, 98, 112))]
RAG = [(0, (14, 3, 3)), (60, (48, 10, 8)), (128, (92, 22, 16)), (190, (130, 44, 30)), (255, (180, 90, 66))]


def sx(k):
    return SEED + k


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


def curve(W, fn, step=2, x0=-8, x1=None):
    """Points (x, fn(x)) across the tile and a little past both edges; fn must repeat every W."""
    x1 = W + 8 if x1 is None else x1
    pts, x = [], x0
    while x <= x1:
        pts.append((x, fn(x)))
        x += step
    return pts


def wrapd(W, x, c):
    """Signed distance from c to x on the tile's circle."""
    d = (x - c) % W
    return d - W if d > W / 2 else d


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


def vstrip_rgb(st, stops):
    """A full-canvas RGB vertical gradient through [(row, (r, g, b)), ...] (rows in tile texels)."""
    H = st.size[1]
    col = Image.new("RGB", (1, H))
    cp = col.load()
    for y in range(H):
        t = y / S
        if t <= stops[0][0]:
            c = stops[0][1]
        elif t >= stops[-1][0]:
            c = stops[-1][1]
        else:
            for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
                if y0 <= t <= y1:
                    c = mix(c0, c1, smoothstep(0, 1, (t - y0) / (y1 - y0)))
                    break
        cp[0, y] = tuple(int(v) for v in c)
    return col.resize(st.size)


def rim(st, a, dx, dy, color, k, soft=0.3, gate=None):
    """Additive rim light along the edges of mask a that face (-dx, -dy)."""
    e = sub(a, offset(a, P(dx), P(dy)))
    if gate is not None:
        e = mul(e, gate)
    st.img = add_light(st.img, blur(e, P(soft)), color, k)


def facets(st, seed, cells, rows, levels=5):
    """Broken rock: smooth noise cut into terraces, so a bevel of it lights each facet's edge."""
    n = st.noise(cells, rows, seed, octaves=2, amp=1.0)
    step = 256 // levels
    return n.point(lambda v: int(clamp((v // step) * step + step // 2, 0, 255)))


def pine(st, m, hgt, rnd, x, base, h, w):
    """A fir: drooping tiers drawn bottom to top (each skirt hangs over the one below), a short trunk. hgt gets each
    tier as a plateau, darkest at its foot, so a bevel shows the skirts."""
    n = max(4, int(h / 6.5))
    top = base - h
    st.rect(m, x - max(0.8, w * 0.08), base - h * 0.2, x + max(0.8, w * 0.08), base)
    tiers = []
    for i in range(1, n + 1):
        u = i / n
        y = top + h * 0.86 * u
        wi = w * (0.14 + 0.86 * u ** 0.9) * rnd.uniform(0.86, 1.1)
        tiers.append((y, wi, top + h * 0.86 * (i - 1.6) / n))
    for i in range(n - 1, -1, -1):
        y, wi, ya = tiers[i]
        ya = max(top, ya)
        pts = [(x, ya)]
        k = 5
        for j in range(1, k + 1):
            f = j / k
            pts.append((x + wi * f, ya + (y - ya) * f ** 0.8 + rnd.uniform(-0.4, 0.9)))
        pts.append((x + wi * 0.5, y + 0.6))
        pts.append((x - wi * 0.5, y + 0.6))
        for j in range(k, 0, -1):
            f = j / k
            pts.append((x - wi * f * rnd.uniform(0.92, 1.05), ya + (y - ya) * f ** 0.8 + rnd.uniform(-0.4, 0.9)))
        st.poly(m, pts)
        if hgt is not None:
            st.poly(hgt, pts, fill=int(110 + 120 * ((n - i) % 2)))


def tufts(st, m, rnd, n, x0, x1, y0, y1, hmin, hmax, blades=(3, 6), width=0.5, lean=0.45, clear=0):
    """Grass tufts: fans of blades from a base point. clear > 0 keeps them that far off the tile seam."""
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


def rocks(st, m, rnd, n, x0, x1, y0, y1, r0, r1, clear=0, flat_k=(0.5, 0.8)):
    """Irregular flat-ish stones (polygons) scattered over a span; clear keeps them off the tile seam."""
    for _ in range(n):
        r = rnd.uniform(r0, r1)
        x = rnd.uniform(x0, x1)
        if clear and (x % st.W < clear + r * 1.6 or x % st.W > st.W - clear - r * 1.6):
            continue
        y = rnd.uniform(y0, y1)
        ry = r * rnd.uniform(*flat_k)
        k = rnd.randint(6, 9)
        a0 = rnd.uniform(0, 6.28)
        pts = []
        for i in range(k):
            a = a0 + i * 2 * math.pi / k
            q = rnd.uniform(0.75, 1.08)
            pts.append((x + math.cos(a) * r * 1.4 * q, y + math.sin(a) * ry * q))
        st.poly(m, pts)
    return m


def inside(pts, x, y):
    """Whether (x, y) lies inside polygon pts (even-odd rule)."""
    c = False
    for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
        if (ay > y) != (by > y) and x < ax + (bx - ax) * (y - ay) / (by - ay):
            c = not c
    return c


def chunks(st, pts, rnd, n, r0, r1, hgt, tone, squash=0.7):
    """Rock chunks inside polygon pts: angular slabs, each a plateau of its own height in hgt (so a bevel lights
    its upper-left edge and shades its foot) and its own tone. Lower chunks are drawn last, over the ones above.
    A slab with a corner on the tile seam, or a steep side crossing it, is nudged sideways: only shallow top and
    bottom edges cross the seam column, so no crack runs down it and the rock there stays as broken as elsewhere."""

    def bad(poly):
        for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
            da, db = wrapd(st.W, ax, 0), wrapd(st.W, bx, 0)
            if abs(da) < 0.75:
                return True
            if (da < 0) != (db < 0) and abs(da - db) < st.W / 2 and abs(by - ay) > 0.8 * abs(bx - ax):
                return True
        return False

    def nudge(poly):
        for dx in (0, 1.3, -1.3, 2.6, -2.6):
            moved = [(px + dx, py) for px, py in poly]
            if not bad(moved):
                return moved
        return None

    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    found = []
    for _ in range(n):
        cx, cy = rnd.uniform(min(xs), max(xs)), rnd.uniform(min(ys), max(ys))
        r = r0 + (r1 - r0) * rnd.random() ** 1.6
        k = rnd.randint(4, 6)
        a0 = rnd.uniform(-0.4, 0.4)
        poly = []
        for i in range(k):
            a = a0 + (i + rnd.uniform(-0.2, 0.2)) * 2 * math.pi / k
            q = rnd.uniform(0.7, 1.1)
            poly.append((cx + math.cos(a) * r * 1.5 * q, cy + math.sin(a) * r * squash * q))
        h, t = rnd.randint(40, 255), rnd.randint(70, 190)
        poly = nudge(poly) if inside(pts, cx, cy) else None
        if poly:
            found.append((cy, poly, h, t))
    found.sort(key=lambda f: f[0])
    for _, poly, h, t in found:
        st.poly(hgt, poly, fill=h)
        st.poly(tone, poly, fill=t)


def rockface(st, pts, seed, n, r0, r1, base=112, top=12, bottom=-28, y0=40, y1=128, squash=0.7):
    """A craggy rock mass with outline pts: its mask and its shade (chunky facets, strata, grain)."""
    m = st.poly(st.m(), pts)
    hgt, tone = st.m(), st.m(128)
    chunks(st, pts, random.Random(seed), n, r0, r1, hgt, tone, squash)
    strata = st.noise(16, 26, seed + 1, octaves=3, amp=0.8)
    sh = shade(st, m, base=base, bev=2.4, bev_k=0.9, light=LIGHT, top=top, bottom=bottom, y0=y0, y1=y1,
               terms=[(bevel(blur(hgt, P(0.35)), P(0.9), 1.5, light=LIGHT), 1.0), (tone, 0.55), (strata, 0.4),
                      st.grain(seed + 2, 10)])
    return m, sh


# ---------------------------------------------------------------- Loch Modan: far

SUN_X = 30                      # the sun is going down behind the left shoulder
DAM_X0, DAM_X1 = 88, 316        # the dam between its bastions
CREST = 56                      # the dam's walkway (the parapet stands on it)
WATER_Y = 88                    # the loch's surface
SNOW_Y = 41                     # the snowline on the peaks
LOCH_C, LOCH_R = 150, 300       # the loch's span (centre, half width) on the far layer

SKY = [(0, (14, 19, 38)), (16, (21, 27, 50)), (34, (33, 40, 66)), (50, (56, 62, 90)), (62, (96, 90, 108)),
       (72, (138, 114, 108)), (82, (150, 118, 102)), (96, (116, 96, 94)), (128, (84, 78, 88))]

# Peaks (x, top, left slope, right slope); the lower ones are spurs standing in front of the range.
PEAKS = [(36, 40, 0.55, 0.62), (118, 31, 0.62, 0.74), (196, 23, 0.7, 0.62), (262, 33, 0.66, 0.72),
         (344, 27, 0.6, 0.68), (430, 39, 0.5, 0.56), (520, 30, 0.62, 0.66), (594, 37, 0.56, 0.6),
         (668, 26, 0.64, 0.7), (752, 35, 0.6, 0.58), (836, 29, 0.62, 0.66), (918, 41, 0.52, 0.6),
         (980, 34, 0.62, 0.7),
         (78, 52, 0.95, 0.8), (158, 49, 0.8, 0.95), (232, 55, 0.9, 0.8), (300, 48, 0.85, 0.8), (392, 56, 0.8, 0.9),
         (472, 51, 0.9, 0.85), (560, 54, 0.85, 0.9), (630, 47, 0.9, 0.85), (712, 56, 0.8, 0.9),
         (792, 50, 0.9, 0.8), (872, 54, 0.85, 0.9), (952, 58, 0.9, 0.85), (1008, 52, 0.85, 0.9)]


def inloch(W, x):
    return 1 - smoothstep(LOCH_R - 70, LOCH_R, abs(wrapd(W, x, LOCH_C)))


def range_maps(W, H, peaks, seed):
    """A mountain range seen face on, per tile at 1 texel per px. Each peak is a cone; a texel belongs to the
    lowest-topped cone covering it (the nearest spur), so spurs in front show their own faces. Returns the
    silhouette points, the face tone (bright on the sunward left flanks) and the snow cover."""
    rnd = random.Random(seed)
    n = W // 4
    jit = [rnd.uniform(-1.0, 1.0) for _ in range(n)]
    n2 = W // 2
    jit2 = [rnd.uniform(-1.0, 1.0) for _ in range(n2)]

    def jt(x, arr, step):
        k = len(arr)
        u = (x / step) % k
        i = int(u)
        f = u - i
        return arr[i] + (arr[(i + 1) % k] - arr[i]) * f

    n3 = int(W / 1.5)
    jit3 = [rnd.uniform(-1.0, 1.0) for _ in range(n3)]
    face = Image.new("L", (W, H), 128)
    snow = Image.new("L", (W, H), 0)
    near = Image.new("L", (W, H), 128)
    fp, sp, np_ = face.load(), snow.load(), near.load()
    sil = []
    for x in range(W):
        xc = x + 0.5
        cones = []
        for k, (px, top, kl, kr) in enumerate(peaks):
            d = wrapd(W, xc, px)
            y0 = top + (-d * kl if d < 0 else d * kr) + jt(xc + 37 * k, jit, 4.0) * (0.8 + abs(d) * 0.05) \
                + 0.7 * jt(xc + 11 * k, jit3, W / n3)
            cones.append((y0, top, d))
        cones.sort()
        sil.append((xc, cones[0][0]))
        line = SNOW_Y + 4.5 * jt(xc, jit2, 2.0) + 2.5 * math.sin(2 * math.pi * 147 * xc / W)
        i, best = 0, None
        for y in range(H):
            yc = y + 0.5
            while i < len(cones) and cones[i][0] <= yc:
                if best is None or cones[i][1] > best[1]:
                    best = cones[i]
                i += 1
            if best is None:
                continue
            d = best[2]
            fp[x, y] = int(clamp(128 - 54 * math.tanh(d / 2.0), 0, 255))
            np_[x, y] = int(clamp(128 - (best[1] - 38) * 2.6, 0, 255))
            if best[1] < SNOW_Y - 1 and yc < line + (2.0 if d < 0 else -1.0):
                sp[x, y] = 255
    sil = [(sil[-1][0] - W, sil[-1][1])] + sil + [(sil[0][0] + W, sil[0][1])]
    return sil, face, snow, near


def paint_dam(st):
    """The Stonewrought Dam: a long wall of grey ashlar from cliff to cliff. A parapet with drain ports runs along
    its crest; an end bastion at each cliff and a sluice house in the middle carry stepped dwarven caps. Six
    battered counterforts with stepped tops divide the face into bays, each with a deep blind arch over a sill;
    below, a projecting footing course and a dark wet plinth run down into the loch, with a sluice port in every
    other bay. Lit from the low sun on the left: every counterfort throws a shadow to its right."""
    x0, x1 = DAM_X0, DAM_X1
    foot = WATER_Y + 6
    sill = WATER_Y - 9
    m = {k: st.m() for k in ("wall", "cap", "butt", "bast", "arch", "ring", "win", "lines", "shadow", "ports",
                             "course", "sluice")}
    st.rect(m["wall"], x0, CREST - 3.4, x1, foot)
    st.rect(m["cap"], x0, CREST - 4.2, x1, CREST - 3.0)
    x = x0 + 4
    while x < x1 - 4:
        st.rect(m["ports"], x - 0.6, CREST - 2.4, x + 0.6, CREST - 1.0)
        x += 5.2
    st.rect(m["course"], x0, sill, x1, sill + 1.8)

    def stepped(bx0, bx1, top, rise):
        w = bx1 - bx0
        st.poly(m["bast"], [(bx0, top), (bx0 + w * 0.12, top - rise * 0.4), (bx0 + w * 0.28, top - rise * 0.4),
                            (bx0 + w * 0.36, top - rise), (bx1 - w * 0.36, top - rise),
                            (bx1 - w * 0.28, top - rise * 0.4), (bx1 - w * 0.12, top - rise * 0.4), (bx1, top)])

    for bx0, bx1 in ((x0 - 2, x0 + 15), (x1 - 15, x1 + 2)):
        st.rect(m["bast"], bx0, CREST - 11, bx1, foot)
        st.rect(m["cap"], bx0 - 0.8, CREST - 11.8, bx1 + 0.8, CREST - 10.6)
        stepped(bx0 + 1, bx1 - 1, CREST - 11.6, 5.0)
        cx = (bx0 + bx1) / 2
        st.rect(m["win"], cx - 0.7, CREST - 7.4, cx + 0.7, CREST - 3.6)
        st.ellipse(m["win"], cx, CREST - 7.4, 0.7, 0.7)
    hc = (x0 + x1) / 2
    st.rect(m["bast"], hc - 12, CREST - 10, hc + 12, CREST + 1)
    st.rect(m["cap"], hc - 12.8, CREST - 10.8, hc + 12.8, CREST - 9.6)
    stepped(hc - 11, hc + 11, CREST - 10.6, 5.5)
    for wx in (hc - 6, hc, hc + 6):
        st.rect(m["win"], wx - 0.8, CREST - 7.0, wx + 0.8, CREST - 3.0)
        st.ellipse(m["win"], wx, CREST - 7.0, 0.8, 0.8)
    # Counterforts and the bays between them.
    inner0, inner1 = x0 + 15, x1 - 15
    bays = 7
    bw = (inner1 - inner0) / bays
    bxs = [inner0 + bw * k for k in range(1, bays)]
    spans = []
    for bx in bxs:
        st.poly(m["butt"], [(bx - 3.4, CREST + 2), (bx - 3.4, CREST - 5), (bx - 2.2, CREST - 6.2),
                            (bx - 1.2, CREST - 8.6), (bx + 1.2, CREST - 8.6), (bx + 2.2, CREST - 6.2),
                            (bx + 3.4, CREST - 5), (bx + 3.4, CREST + 2)])
        st.poly(m["butt"], [(bx - 3.4, CREST), (bx + 3.4, CREST), (bx + 5.6, foot), (bx - 5.6, foot)])
        st.poly(m["shadow"], [(bx + 3.4, CREST - 2), (bx + 10, CREST + 2), (bx + 12, foot), (bx + 5.6, foot)])
        spans.append((bx - 5.6, bx + 5.6, lambda u: 128 + 40 * (1 - smoothstep(0.22, 0.5, u))
                      - 36 * smoothstep(0.52, 0.8, u)))
    edges = [inner0] + bxs + [inner1]
    for i, (a, b) in enumerate(zip(edges, edges[1:])):
        l, r = a + 6.2, b - 6.2
        c, rad = (l + r) / 2, (r - l) / 2
        spring = CREST + 4 + rad
        pts = [(l, sill)] + [(c - rad * math.cos(t * math.pi / 12), spring - rad * math.sin(t * math.pi / 12))
                             for t in range(13)] + [(r, sill)]
        st.poly(m["arch"], pts)
        q = rad + 1.5
        st.poly(m["ring"], [(l - 1.5, sill)] + [(c - q * math.cos(t * math.pi / 12),
                                                 spring - q * math.sin(t * math.pi / 12)) for t in range(13)]
                + [(r + 1.5, sill)])
        if i % 2 == 0:
            st.rect(m["sluice"], c - 2.6, WATER_Y - 4.5, c + 2.6, foot)
            st.ellipse(m["sluice"], c, WATER_Y - 4.5, 2.6, 2.2)
    # Ashlar courses and joints, faint at this distance.
    rnd = random.Random(sx(20))
    y = CREST + 2.8
    row = 0
    while y < foot:
        st.line(m["lines"], [(x0, y), (x1, y)], 0.3)
        xx = x0 + rnd.uniform(0, 5) + (2.5 if row % 2 else 0)
        while xx < x1:
            st.line(m["lines"], [(xx, y - 2.5), (xx, y)], 0.28)
            xx += rnd.uniform(5, 8)
        y += 2.5
        row += 1

    body = ImageChops.lighter(m["wall"], m["bast"])
    allm = ImageChops.lighter(body, m["butt"])
    tex = st.noise(220, 24, sx(21), octaves=2, amp=0.7)
    stains = st.noise(int(st.W / 2), 3, sx(24), octaves=2, amp=1.0)
    wet = profile_v(st.size, P(sill), P(WATER_Y), lambda u: 128 - 44 * u ** 0.7)
    bast_prof = hprof(st, [(x0 - 2, x0 + 15, lambda u: 128 + 30 * (1 - smoothstep(0.1, 0.5, u))
                            - 26 * smoothstep(0.6, 1.0, u)),
                           (x1 - 15, x1 + 2, lambda u: 128 + 30 * (1 - smoothstep(0.1, 0.5, u))
                            - 26 * smoothstep(0.6, 1.0, u)),
                           (hc - 12, hc + 12, lambda u: 128 + 22 * (1 - smoothstep(0.1, 0.5, u))
                            - 20 * smoothstep(0.6, 1.0, u))])
    put(st, body, DAMSTONE, shade(st, body, base=100, bev=1.0, bev_k=1.0, light=LIGHT, top=16, bottom=-6,
                                  y0=CREST - 16, y1=sill, terms=[(tex, 0.6), wet, (bast_prof, 1.0), (stains, 0.25),
                                                                 st.grain(sx(22), 8)]))
    st.img.alpha_composite(tinted(mul(blur(m["shadow"], P(0.6)), body), (6, 6, 12), 0.55))
    ring = sub(m["ring"], m["arch"])
    put(st, ring, DAMSTONE, shade(st, ring, base=124, bev=0.5, bev_k=1.0, light=LIGHT, terms=[(tex, 0.4)]))
    deep = profile_v(st.size, P(CREST + 2), P(sill), lambda u: 255 * (0.62 + 0.3 * u))
    st.img.alpha_composite(tinted(mul(m["arch"], deep), (10, 11, 18), 0.9))
    # Inside each arch the right jamb and the soffit catch the light.
    jamb = mul(m["arch"], sub(m["arch"], offset(m["arch"], P(-1.4), P(1.0))))
    st.img = add_light(st.img, blur(jamb, P(0.4)), (70, 70, 84), 0.45)
    put(st, m["course"], DAMSTONE, shade(st, m["course"], base=130, bev=0.6, bev_k=1.2, light=LIGHT,
                                         terms=[(tex, 0.4)]), shadow=(0, 1.0, 0.8, 0.6))
    put(st, m["butt"], DAMSTONE, shade(st, m["butt"], base=106, bev=0.8, bev_k=1.2, light=LIGHT, top=14, bottom=-4,
                                       y0=CREST - 9, y1=sill,
                                       terms=[(hprof(st, spans), 1.0), (tex, 0.5), wet, st.grain(sx(23), 8)]))
    put(st, m["cap"], DAMSTONE, shade(st, m["cap"], base=140, bev=0.4, bev_k=1.0, light=LIGHT))
    st.img.alpha_composite(tinted(mul(m["ports"], body), (8, 8, 12), 0.85))
    st.img.alpha_composite(tinted(mul(m["sluice"], body), (6, 7, 12), 0.92))
    st.img.alpha_composite(tinted(mul(m["lines"], sub(body, ImageChops.lighter(m["arch"], m["course"]))),
                                  (14, 14, 20), 0.4))
    # Haze it back toward the far side of the loch.
    hz = ImageChops.lighter(allm, m["cap"])
    st.img.alpha_composite(tinted(hz, (52, 56, 82), 0.26))
    rim(st, hz, 0.9, 0, SUN, 0.26)
    rim(st, hz, 0, 0.8, SUN, 0.12)
    # Windows in the bastions and the sluice house.
    st.img = add_light(st.img, m["win"], LAMP, 0.7)
    st.img = add_light(st.img, blur(m["win"], P(1.8)), (255, 140, 60), 0.4)
    return hz, m["sluice"]


def paint_shoulders(st):
    """The two crags the dam is built between: the left one in shade toward the dam, the right one's cliff lit
    by the low sun; broken rock in ledges, a grassy cap and dark pines on their upper slopes."""
    W = st.W
    rnd = random.Random(sx(30))
    left = jagged(rnd, [(-150, 80), (-110, 68), (-70, 58), (-36, 51), (0, 47), (28, 45), (54, 48), (72, 53),
                        (82, 58)], rounds=3, amp=1.6)
    left += [(85, 64), (86.5, 74), (88, 84), (88.5, 96), (88.5, 112), (-150, 112)]
    right = [(315.5, 112), (315.5, 96), (316.5, 82), (318, 70), (320, 62), (323, 56)]
    right += jagged(rnd, [(326, 52), (344, 46), (370, 49), (402, 56), (440, 66), (484, 76), (530, 86)],
                    rounds=3, amp=1.6)
    right += [(530, 112)]
    cliff = hprof(st, [(74, 89, lambda u: 128 - 46 * smoothstep(0.2, 0.9, u)),
                       (315, 332, lambda u: 128 + 40 * (1 - smoothstep(0.2, 1.0, u)))])
    mask = st.m()
    for k, pts in enumerate((left, right)):
        m, sh = rockface(st, pts, sx(31 + 3 * k), 1600, 1.6, 5.0, base=110, top=14, bottom=-30, y0=44, y1=100,
                         squash=0.5)
        put(st, m, CRAG, add_signed(sh, cliff))
        mask = ImageChops.lighter(mask, m)
    # Grass and heath on the upper slopes, thinning down the rock.
    cap = sub(mask, offset(mask, 0, P(7)))
    cap = mul(blur(cap, P(1.5)), st.noise(90, 10, sx(37), 2, 1.0).point(lambda v: int(clamp((v - 96) * 3, 0, 255))))
    st.img.alpha_composite(tinted(mul(cap, mask), (34, 42, 26), 0.7))
    st.img.alpha_composite(tinted(mask, (54, 58, 84), 0.2))
    rim(st, mask, 0.9, 0.5, SUN, 0.3)
    # Pines on the slopes, kept off the cliffs.
    pm = st.m()
    rr = random.Random(sx(34))
    for x0, x1 in ((-140, 66), (332, 520)):
        x = x0
        while x < x1:
            xs = x % W
            if 3 < xs < W - 3:
                gy = slope_y(left if x < 100 else right, x)
                if gy is not None:
                    h = rr.uniform(5, 9)
                    pine(st, pm, None, rr, x, gy + rr.uniform(1.5, 4.5), h, h * 0.3)
            x += rr.uniform(2.5, 7)
    put(st, pm, PINE, shade(st, pm, base=104, bev=0.8, bev_k=1.0, light=LIGHT, terms=[st.grain(sx(35), 12)]))
    st.img.alpha_composite(tinted(pm, (40, 46, 70), 0.22))
    rim(st, pm, 0.6, 0, SUN, 0.18)
    return mask


def slope_y(pts, x):
    """The y of polyline pts (top edge, x increasing) at x, or None outside it."""
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        if ax <= x <= bx and bx > ax:
            return ay + (by - ay) * (x - ax) / (bx - ax)
    return None


def watchtower(st, x, base):
    """A small dwarven watchtower on the hills: a square stone shaft, a corbelled top and a steep cap."""
    m, roof, win = st.m(), st.m(), st.m()
    st.poly(m, [(x - 3.6, base), (x + 3.6, base), (x + 3.0, base - 20), (x - 3.0, base - 20)])
    st.rect(m, x - 4.2, base - 23, x + 4.2, base - 20)
    st.poly(roof, [(x - 4.8, base - 23), (x, base - 31), (x + 4.8, base - 23)])
    st.rect(win, x - 0.6, base - 17, x + 0.6, base - 14)
    put(st, m, DAMSTONE, shade(st, m, base=110, bev=0.8, bev_k=1.2, light=LIGHT,
                               terms=[(hprof(st, [(x - 4.2, x + 4.2, lambda u: 128 + 34 * (1 - 2 * u))]), 1.0)]))
    put(st, roof, SHINGLE, shade(st, roof, base=120, bev=0.6, bev_k=1.2, light=LIGHT))
    st.img.alpha_composite(tinted(ImageChops.lighter(m, roof), (54, 58, 84), 0.3))
    rim(st, ImageChops.lighter(m, roof), 0.6, 0, SUN, 0.3)
    st.img = add_light(st.img, win, LAMP, 0.7)
    st.img = add_light(st.img, blur(win, P(1.5)), (255, 140, 60), 0.35)


def make_loch_modan_far():
    st = Strip(1024, 128)
    W = st.W
    st.img = vstrip_rgb(st, SKY).convert("RGBA")
    glow = radial(st, SUN_X, 74, 230, 40, 46)
    st.img = add_light(st.img, glow, (110, 64, 36), 0.6)
    # Soft clouds, cool grey, lit warm from below near the sun.
    cn = st.noise(14, 6, sx(1), octaves=4, amp=1.0)
    band = profile_v(st.size, P(16), P(62), lambda u: 255 * math.sin(math.pi * u) ** 1.2)
    cm = blur(mul(cn.point(lambda v: int(clamp((v - 140) * 4, 0, 255))), band), P(1.2))
    st.img.alpha_composite(tinted(cm, (52, 56, 82), 0.55))
    under = sub(cm, offset(cm, 0, P(-2.0)))
    st.img = add_light(st.img, mul(blur(under, P(0.8)), ImageChops.lighter(glow, flat(st.size, 70))),
                       (150, 96, 86), 0.5)

    # The far range: snow-capped peaks, alpenglow on the sunward faces, blue in the shade.
    sil, face, snow, near = range_maps(W, st.H, PEAKS, sx(2))
    rng = st.poly(st.m(), sil + [(W + 2, 130), (-2, 130)])
    face_t = st.tile(face.resize((W * S, st.H * S), Image.BICUBIC))
    near_t = st.tile(near.resize((W * S, st.H * S), Image.BILINEAR))
    snow_t = mul(st.tile(snow.resize((W * S, st.H * S), Image.BILINEAR)), rng)
    gul = st.noise(int(W / 4), 2, sx(3), octaves=2, amp=1.0)
    crag = facets(st, sx(8), 200, 26, levels=5)
    sh = shade(st, rng, base=104, bev=0, top=10, bottom=-24, y0=24, y1=86,
               terms=[(face_t, 1.0), (near_t, 0.7), (bevel(gul, P(1.0), 0.8, light=(-1, 0)), 0.6),
                      (bevel(crag, P(0.7), 1.0, light=LIGHT), 0.35), st.grain(sx(4), 6)])
    put(st, rng, PEAK, sh)
    ssh = shade(st, snow_t, base=124, bev=0, top=14, bottom=-12, y0=22, y1=SNOW_Y + 6,
                terms=[(face_t, 1.3), (bevel(gul, P(1.0), 0.8, light=(-1, 0)), 0.6), st.grain(sx(5), 8)])
    st.img.alpha_composite(material(blur(snow_t, P(0.4)), SNOW, ssh))
    lit = mul(snow_t, face_t.point(lambda v: int(clamp((v - 128) * 4, 0, 255))))
    st.img = add_light(st.img, blur(lit, P(0.5)), ALPEN, 0.22)
    rim(st, rng, 0.8, 0.6, ALPEN, 0.3)
    st.img.alpha_composite(tinted(mul(rng, profile_v(st.size, P(50), P(92), lambda u: 255 * u)), (70, 72, 98), 0.4))

    # The dam, then the crags it is built between.
    paint_dam(st)
    paint_shoulders(st)

    # The loch: the scene above reflected, broken by ripples, over cold blue-grey water.
    src = st.img.copy()
    refl = Image.new("RGBA", st.size, (0, 0, 0, 0))
    refl.paste(src.transpose(Image.FLIP_TOP_BOTTOM), (0, P(2 * WATER_Y) - st.size[1]))
    rows = []
    rnd = random.Random(sx(6))
    y = P(WATER_Y)
    while y < st.size[1]:
        h = max(1, int(P(rnd.uniform(0.5, 1.2))))
        dx = int(round(P(rnd.uniform(-1.4, 1.4) * (0.4 + (y / S - WATER_Y) / 14))))
        rows.append((y, h, dx))
        y += h
    for y, h, dx in rows:
        band_img = refl.crop((0, y, st.size[0], y + h))
        refl.paste(ImageChops.offset(band_img, dx, 0), (0, y))
    water = st.rect(st.m(), -2, WATER_Y, W + 2, 130)
    base_w = vstrip_rgb(st, [(WATER_Y, (60, 70, 90)), (WATER_Y + 10, (44, 54, 72)), (128, (26, 34, 48))])
    wl = base_w.convert("RGBA")
    wl.putalpha(water)
    st.img.alpha_composite(wl)
    fade = profile_v(st.size, P(WATER_Y), P(WATER_Y + 18), lambda u: 255 * (0.74 - 0.44 * u))
    ra = mul(refl.getchannel("A"), mul(fade, water))
    refl.putalpha(ra)
    st.img.alpha_composite(refl)
    st.img.alpha_composite(tinted(water, (30, 40, 58), 0.3))
    # Ripple lines: pale sky glints, warmer toward the sun, thinning toward us.
    rip = st.m()
    rr = random.Random(sx(7))
    for _ in range(260):
        yy = WATER_Y + 1 + (rr.random() ** 1.4) * 18
        xx = rr.uniform(0, W)
        ln = rr.uniform(3, 12) * (1 + (yy - WATER_Y) / 10)
        st.line(rip, [(xx, yy), (xx + ln, yy)], 0.35, fill=rr.randint(90, 255))
    st.img = add_light(st.img, mul(blur(rip, P(0.3)), water), (120, 126, 146), 0.3)
    st.img = add_light(st.img, mul(mul(blur(rip, P(0.3)), water), radial(st, SUN_X + 20, 94, 160, 12, 30)),
                       SUN, 0.35)
    # A pale line where the water meets the dam and the crags.
    lap = st.rect(st.m(), -2, WATER_Y - 0.3, W + 2, WATER_Y + 0.6)
    st.img = add_light(st.img, blur(lap, P(0.4)), (90, 96, 112), 0.4)

    # Rolling hills beyond the loch, a watchtower on them, and the near shore.
    HA = [(3.0, 2, 0.4), (2.0, 5, 1.3), (1.0, 11, 2.0)]
    HB = [(2.4, 3, 2.2), (1.4, 7, 0.6), (0.6, 15, 1.1)]

    def ya(x):
        return 74 + wave(W, x, HA) + 36 * inloch(W, x)

    def yb(x):
        return 88 + wave(W, x, HB) + 20 * inloch(W, x)

    for k, (fn, base, col_a, seed) in enumerate(((ya, 116, 0.3, 40), (yb, 104, 0.14, 50))):
        hm = st.poly(st.m(), curve(W, fn) + [(W + 8, 130), (-8, 130)])
        knolls = blur(st.noise(26, 3, sx(seed), octaves=3, amp=1.0), P(1.5))
        patches = facets(st, sx(seed + 1), 50, 6, levels=4)
        sh = shade(st, hm, base=base, bev=2.0, bev_k=0.3, light=LIGHT, top=10, bottom=-34, y0=70 + 12 * k,
                   y1=104, terms=[(bevel(knolls, P(3.0), 1.6, light=LIGHT), 0.8), (patches, 0.3),
                                  (st.noise(90, 10, sx(seed + 2), 2, 0.8), 0.4), st.grain(sx(seed + 3), 8)])
        put(st, hm, HILL, sh, shadow=(0, -1, 2, 0.4))
        broken = st.noise(60, 2, sx(seed + 4), 2, 1.0).point(lambda v: int(clamp((v - 110) * 4, 0, 255)))
        rim(st, hm, 0.4, 1.0, SUN, 0.16 - 0.04 * k, soft=0.5, gate=broken)
        # Grey rock breaking through the turf.
        rk_h, rk_t = st.m(), st.m(128)
        rr = random.Random(sx(seed + 5))
        for _ in range(9):
            cx = rr.uniform(0, W)
            if inloch(W, cx) > 0.1 or not 12 < cx < W - 12:
                continue
            cy = fn(cx) + rr.uniform(2, 5 + 4 * k)
            outline = [(cx - 7, cy + 3), (cx - 4, cy - 1.5), (cx + 1, cy - 2.5), (cx + 6, cy), (cx + 7, cy + 3)]
            chunks(st, outline, rr, 30, 0.8, 1.8, rk_h, rk_t, 0.6)
        rkm = rk_h.point(lambda v: 255 if v else 0)
        put(st, rkm, CRAG, shade(st, rkm, base=118, bev=0, light=LIGHT,
                                 terms=[(bevel(rk_h, P(0.6), 1.4, light=LIGHT), 1.0), (rk_t, 0.4)]))
        # Pines in clumps, a few strays between them.
        pm = st.m()
        x = rr.uniform(0, 20)
        while x < W:
            if inloch(W, x) < 0.15:
                n = rr.choice((1, 1, 3, 4, 6, 8))
                for _ in range(n):
                    px = x + rr.uniform(-2.5, 2.5) * math.sqrt(n)
                    if 3 < px < W - 3:
                        h = rr.uniform(4, 8) * (1 + 0.45 * k)
                        pine(st, pm, None, rr, px, fn(px) + rr.uniform(2, 5 + 5 * k), h, h * 0.3)
            x += rr.uniform(10, 26)
        put(st, pm, PINE, shade(st, pm, base=104, bev=0.6, bev_k=1.0, light=LIGHT,
                                terms=[st.grain(sx(seed + 6), 12)]), outline=0.3, outline_col=(2, 4, 4),
            outline_a=0.5)
        rim(st, pm, 0.6, 0, SUN, 0.16)
        st.img.alpha_composite(tinted(ImageChops.lighter(hm, pm), (56, 60, 86), col_a))
        if k == 0:
            watchtower(st, 640, ya(640) + 4)
    shore = st.poly(st.m(), wavy(W, 101, [(0.8, 3, 0.4), (0.4, 9, 1.0)]) + [(W + 8, 130), (-8, 130)])
    put(st, shore, HILL, shade(st, shore, base=76, bev=1.0, bev_k=0.5, light=LIGHT,
                               terms=[(st.noise(120, 4, sx(58), 2, 1.0), 0.6), st.grain(sx(59), 10)]))
    reeds = tufts(st, st.m(), random.Random(sx(57)), 160, 0, W, 101, 104, 2, 4, blades=(2, 4), width=0.4, clear=4)
    put(st, reeds, HILL, shade(st, reeds, base=110, bev=0, terms=[st.grain(sx(56), 14)]))
    # A soft dusk shade over the top of the sky.
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(28), lambda u: 255 * (1 - u) ** 1.5), (6, 8, 18), 0.35))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Loch Modan: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
MINE_X = 32                     # the mine mouth's centre (the outcrop runs over the seam)
TRACK_Y = BASE - 7              # the rails on their embankment, above the floor layer's verge grass
HOUSE_X = 476                   # the Thelsamar house's gable
FORGE_X = 592
CAVE_X = 780
HUT_X = 890


def outcrop_pts(rnd):
    pts = jagged(rnd, [(-76, BASE + 2), (-64, 88), (-48, 68), (-28, 56), (-8, 49), (12, 47), (30, 50), (48, 56),
                       (62, 64), (72, 76), (79, 92), (84, BASE + 2)], rounds=3, amp=3.0)
    return pts


def mine(st, m, x, b):
    """The Silver Stream Mine's mouth: plank cladding on the rock, two heavy posts under a lintel with knee braces,
    the dark gallery with a second frame deeper in and its rails running in, a lantern hung from the lintel's end
    and a pick leaning on the right post."""
    st.rect(m["clad"], x - 19, b - 47, x + 19, b - 39)
    for xx in range(int(x - 17), int(x + 18), 4):
        st.line(m["clad_ln"], [(xx, b - 47), (xx, b - 39)], 0.45)
    st.poly(m["dark"], [(x - 15, b), (x - 14, b - 33), (x + 14, b - 33), (x + 15, b)])
    # The inner frame, smaller and darker, deeper in the gallery.
    st.rect(m["inner"], x - 9.5, b - 22, x - 7.5, b - 3)
    st.rect(m["inner"], x + 7.5, b - 22, x + 9.5, b - 3)
    st.rect(m["inner"], x - 11, b - 24.5, x + 11, b - 22)
    for k, yy in enumerate((b - 1.5, b - 4.5, b - 7, b - 9.2, b - 11.2)):
        f = 1 - k * 0.15
        st.rect(m["sleeper"], x - 7.5 * f, yy - 0.55 * f, x + 7.5 * f, yy + 0.45 * f)
    st.line(m["rail"], [(x - 6.2, b), (x - 3.2, b - 12)], 0.8)
    st.line(m["rail"], [(x + 6.2, b), (x + 3.2, b - 12)], 0.8)
    st.poly(m["post"], [(x - 21, b), (x - 15, b), (x - 15.4, b - 35), (x - 20.6, b - 35)])
    st.poly(m["post"], [(x + 15, b), (x + 21, b), (x + 20.6, b - 35), (x + 15.4, b - 35)])
    st.poly(m["beam"], [(x - 26, b - 34.5), (x + 26, b - 35.3), (x + 25, b - 40.6), (x - 25.5, b - 40)])
    st.line(m["brace"], [(x - 15, b - 26), (x - 7, b - 34.5)], 2.0)
    st.line(m["brace"], [(x + 15, b - 26), (x + 7, b - 34.5)], 2.0)
    # The lantern on its chain, hung from the lintel's left end.
    lx, ly = x - 23, b - 30
    st.line(m["iron"], [(lx, b - 35), (lx, ly - 2.2)], 0.5)
    st.poly(m["iron"], [(lx - 2.4, ly - 2), (lx, ly - 3.6), (lx + 2.4, ly - 2)])
    st.rect(m["iron"], lx - 2.2, ly + 3.6, lx + 2.2, ly + 4.4)
    st.rect(m["glass"], lx - 1.8, ly - 2, lx + 1.8, ly + 3.6)
    # A pick leaning on the right post.
    st.line(m["haft"], [(x + 23, b), (x + 27.5, b - 16)], 1.0)
    st.poly(m["pickhead"], [(x + 22, b - 14.5), (x + 26, b - 17.2), (x + 29.5, b - 17.6), (x + 33, b - 14.8),
                            (x + 29.4, b - 16.0), (x + 26.4, b - 15.8)])
    return lx, ly


def cart(st, m, rnd, x, b):
    """An ore cart on the rails: a riveted iron tub on two small wheels, heaped with rock and silver ore."""
    st.poly(m["tub"], [(x, b - 14), (x + 28, b - 14), (x + 25.5, b - 4), (x + 2.5, b - 4)])
    st.rect(m["band"], x - 0.6, b - 14.8, x + 28.6, b - 12.6)
    for k in (0.3, 0.7):
        st.line(m["band"], [(x + 28 * k, b - 12.6), (x + 1.5 + 25 * k, b - 4)], 0.8)
    for wx in (x + 6, x + 22):
        st.ellipse(m["wheel"], wx, b - 3.2, 3.0, 3.0)
        st.ellipse(m["hub"], wx, b - 3.2, 0.9, 0.9)
    for _ in range(26):
        u = rnd.random()
        ox = x + 1.5 + 25 * u
        oy = b - 14.5 - rnd.uniform(0, 1) * 6 * math.sin(math.pi * u) ** 0.6
        r = rnd.uniform(1.3, 2.6)
        st.ellipse(m["ore"], ox, oy, r * 1.2, r)
        if rnd.random() < 0.4:
            st.ellipse(m["silver"], ox + rnd.uniform(-0.6, 0.6), oy - rnd.uniform(0, 0.8), r * 0.6, r * 0.45)


def house(st, m, x, b):
    """A Thelsamar house, gable end on: coursed stone walls with quoins, a timber gable under thick crossed barge
    boards, a shingled roof slope receding to the right with its side wall below, a round-headed door, two lit
    windows, a round gable window and a stone chimney."""
    wl, wr = x - 50, x + 50
    eave = b - 28
    apex = b - 70
    st.rect(m["chimney"], wr - 6, apex + 2, wr + 4, eave - 4)
    st.rect(m["chimney"], wr - 7, apex, wr + 5, apex + 3)
    st.poly(m["side"], [(wr, eave + 1), (wr + 14, eave - 2), (wr + 14, b - 1), (wr, b)])
    st.poly(m["roofside"], [(x + 1, apex - 1), (x + 15, apex - 5), (wr + 26, eave + 1), (wr + 12, eave + 5)])
    st.rect(m["wall"], wl, eave, wr, b)
    st.poly(m["gable"], [(wl + 3, eave + 0.5), (x, apex + 4), (wr - 3, eave + 0.5)])
    for xx in range(int(wl + 6), int(wr - 3), 5):
        st.line(m["boards"], [(xx, apex), (xx, eave)], 0.45)
    st.line(m["timber"], [(wl - 3, eave + 1), (wr + 3, eave + 1)], 3.0)
    st.line(m["timber"], [(x, apex + 4), (x, eave)], 2.4)
    st.line(m["timber"], [(x - 1, eave - 2), (x - 22, eave - 1)], 1.8)
    st.line(m["timber"], [(x + 1, eave - 2), (x + 22, eave - 1)], 1.8)
    st.line(m["timber"], [(x - 1, apex + 18), (x - 16, eave - 2)], 1.6)
    st.line(m["timber"], [(x + 1, apex + 18), (x + 16, eave - 2)], 1.6)
    st.line(m["barge"], [(x + 6, apex - 7), (wl - 12, eave + 5)], 4.4)
    st.line(m["barge"], [(x - 6, apex - 7), (wr + 12, eave + 5)], 4.4)
    st.ellipse(m["gwin"], x, apex + 22, 3.4, 3.4)
    st.ellipse(m["gwin_lit"], x, apex + 22, 2.4, 2.4)
    # Door and windows.
    st.rect(m["door"], x - 7.5, b - 16, x + 7.5, b)
    st.ellipse(m["door"], x, b - 16, 7.5, 6)
    st.rect(m["surround"], x - 10, b - 17, x + 10, b)
    st.ellipse(m["surround"], x, b - 17, 10, 8.4)
    for k in (-1, 1):
        cx = x + k * 30
        st.rect(m["wframe"], cx - 6.5, b - 21, cx + 6.5, b - 9)
        st.rect(m["wlit"], cx - 5, b - 19.5, cx + 5, b - 10.5)
        st.rect(m["mull"], cx - 0.6, b - 19.5, cx + 0.6, b - 10.5)
        st.rect(m["mull"], cx - 5, b - 15.6, cx + 5, b - 14.4)
    for k in range(4):
        y0 = b - 7 * (k + 1)
        for cx, w in ((wl, 9 if k % 2 else 6), (wr, -9 if k % 2 else -6)):
            st.rect(m["quoin"], min(cx, cx + w), y0 + 0.4, max(cx, cx + w), y0 + 6.6)


def courses(st, edges, wmin, wmax, seed, x0, x1, gap=0.6, tone_amp=22):
    """Rows of blocks between successive y edges, from x0 to x1. Returns (mask, per-block tone L)."""
    rnd = random.Random(seed)
    m, tone = st.m(), st.m()
    for y0, y1 in zip(edges, edges[1:]):
        h = y1 - y0
        x = x0 - rnd.uniform(0, wmax * h)
        while x < x1:
            w = rnd.uniform(wmin, wmax) * h
            g = gap * (0.6 + 0.1 * h)
            t = int(clamp(128 + rnd.uniform(-tone_amp, tone_amp), 1, 255))
            st.rect(m, max(x0, x + g / 2), y0 + g / 2, min(x1, x + w - g / 2), y1 - g / 2)
            st.rect(tone, max(x0, x + g / 2), y0 + g / 2, min(x1, x + w - g / 2), y1 - g / 2, fill=t)
            x += w
    return m, tone


def forge(st, m, x, b):
    """An open forge under a lean-to: two posts, a shingled roof, a stone hearth with a glowing mouth, an anvil on
    a stump."""
    st.poly(m["roof"], [(x - 34, b - 36), (x + 32, b - 27), (x + 32, b - 23.5), (x - 34, b - 32.5)])
    for k in range(-33, 32, 3):
        f = (k + 34) / 66
        st.line(m["shingle"], [(x + k, b - 36 + 9 * f), (x + k + 0.6, b - 32.5 + 9 * f)], 0.35)
    st.rect(m["post"], x - 30, b - 33, x - 27, b)
    st.rect(m["post"], x + 26, b - 26, x + 29, b)
    st.poly(m["hearth"], [(x - 24, b), (x - 24, b - 13), (x - 22, b - 15), (x - 2, b - 15), (x, b - 13), (x, b)])
    st.poly(m["hood"], [(x - 22, b - 15), (x - 2, b - 15), (x - 7, b - 25), (x - 17, b - 25)])
    st.rect(m["hood"], x - 15, b - 34, x - 9, b - 24)
    st.rect(m["coal"], x - 19, b - 11, x - 5, b - 6)
    st.rect(m["stump"], x + 9, b - 7, x + 17, b)
    st.poly(m["anvil"], [(x + 6, b - 11), (x + 20, b - 11), (x + 23, b - 12.5), (x + 18, b - 9), (x + 16, b - 9),
                         (x + 16, b - 7), (x + 10, b - 7), (x + 10, b - 9), (x + 8, b - 9)])


def trogg_cave(st, m, rnd, x, b):
    """A rocky bank with a ragged cave mouth, a cairn of flat stones topped with a skull, two crude stakes and
    scattered bones. Returns the bank's outline (painted as rock by the caller)."""
    pts = jagged(rnd, [(x - 58, b + 2), (x - 46, b - 18), (x - 30, b - 32), (x - 8, b - 38), (x + 14, b - 36),
                       (x + 32, b - 26), (x + 46, b - 12), (x + 56, b + 2)], rounds=3, amp=2.2)
    mouth = [(x - 18, b)]
    for t in range(1, 12):
        a = math.pi * t / 12
        mouth.append((x - 2 - 16 * math.cos(a) + rnd.uniform(-1.2, 1.2), b - 22 * math.sin(a) ** 0.8
                      + rnd.uniform(-1.2, 1.2)))
    mouth.append((x + 14, b))
    st.poly(m["mouth"], mouth)
    cy = b
    for k, (w, h) in enumerate(((15, 4.6), (12.5, 4.2), (10, 3.8), (7.5, 3.4), (5.2, 3.0))):
        cxk = x - 36 + rnd.uniform(-0.8, 0.8)
        st.ellipse(m["cairn2" if k % 2 else "cairn"], cxk, cy - h / 2, w / 2 + 1, h / 2 + 0.3)
        cy -= h * 0.82
    st.ellipse(m["skull"], x - 36, cy - 2.0, 2.8, 2.5)
    st.rect(m["skull"], x - 37.6, cy - 1.0, x - 34.4, cy + 0.4)
    st.ellipse(m["sockets"], x - 37.1, cy - 2.2, 0.65, 0.7)
    st.ellipse(m["sockets"], x - 34.9, cy - 2.2, 0.65, 0.7)
    for (sx0, lean, h) in ((x + 20, 3.5, 22), (x + 26, -2.5, 18)):
        st.poly(m["stake"], [(sx0 - 1.0, b), (sx0 + 1.0, b), (sx0 + lean + 0.4, b - h + 3), (sx0 + lean, b - h),
                             (sx0 + lean - 0.5, b - h + 3)])
    for _ in range(7):
        bx = x + rnd.uniform(18, 44)
        by = b - rnd.uniform(-0.5, 1.5)
        a = rnd.uniform(-0.5, 0.5)
        ln = rnd.uniform(3, 6)
        st.line(m["bone"], [(bx, by), (bx + ln * math.cos(a), by - ln * math.sin(a))], 0.9)
        st.ellipse(m["bone"], bx, by, 0.9, 0.8)
        st.ellipse(m["bone"], bx + ln * math.cos(a), by - ln * math.sin(a), 0.9, 0.8)
    return pts


def ogre_hut(st, m, rnd, x, b):
    """A Mo'grosh hut: a cone of stitched hides over long poles that cross above the top, a dark door flap, a pair
    of great tusks at the door and a skull on a pole with a red rag."""
    for (ax, ay, bx2, by2) in ((x - 8, b - 40, x - 15, b - 62), (x + 8, b - 40, x + 16, b - 63),
                               (x - 1, b - 44, x + 2, b - 66)):
        st.line(m["pole"], [(ax, ay), (bx2, by2)], 2.0)
    cone = [(x - 32, b + 1), (x - 29, b - 10), (x - 22, b - 24), (x - 12, b - 38), (x - 4, b - 46), (x + 4, b - 46),
            (x + 13, b - 37), (x + 23, b - 23), (x + 30, b - 10), (x + 33, b + 1)]
    st.poly(m["hide"], cone)
    for k in range(-3, 4):
        st.line(m["seam"], [(x + k * 2.2, b - 45), (x + k * 9.2 + rnd.uniform(-1, 1), b)], 0.5)
    for yy in (b - 30, b - 16):
        st.line(m["seam"], [(x - 30, yy + 6), (x, yy - 1), (x + 30, yy + 6)], 0.45)
    st.poly(m["door"], [(x - 8, b), (x - 6, b - 14), (x - 1, b - 22), (x + 3, b - 22), (x + 7, b - 13), (x + 9, b)])
    st.poly(m["flap"], [(x + 2, b - 21), (x + 8, b - 13), (x + 11, b - 2), (x + 6, b - 6)])
    for k in (-1, 1):
        pts = []
        for t in range(9):
            f = t / 8
            pts.append((x + k * (12 + 10 * math.sin(f * 2.4)), b - 26 * f))
        st.line(m["tusk"], pts[:3], 4.4)
        st.line(m["tusk"], pts[2:6], 3.4)
        st.line(m["tusk"], pts[5:], 2.2)
    px = x + 46
    st.rect(m["pole"], px - 1.2, b - 50, px + 1.2, b)
    st.rect(m["pole"], px - 7, b - 46, px + 7, b - 44.4)
    st.poly(m["rag"], [(px - 6, b - 44.6), (px + 6.5, b - 44.6), (px + 5.5, b - 30), (px + 2.5, b - 33), (px, b - 28),
                       (px - 3, b - 33.5), (px - 5.5, b - 31)])
    st.ellipse(m["skull"], px, b - 52, 3.4, 3.0)
    st.rect(m["skull"], px - 2.0, b - 50.5, px + 2.0, b - 48.4)
    st.ellipse(m["sockets"], px - 1.3, b - 52, 0.8, 0.9)
    st.ellipse(m["sockets"], px + 1.3, b - 52, 0.8, 0.9)


def make_loch_modan_mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(100))

    # Ground: highland grass over earth, a ragged top.
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.6)
    gn = st.noise(70, 4, sx(102), octaves=3, amp=0.9)
    sh = shade(st, g, base=110, bev=1.4, bev_k=0.9, light=LIGHT, top=22, bottom=-34, y0=GROUND_Y - 3, y1=128,
               terms=[(gn, 0.8), st.grain(sx(103), 9), (streaks(st, sx(104), True, 2.0), 0.15)])
    put(st, g, GRASS, sh, shadow=(0, -1.5, 3, 0.5))

    # Reeds and bulrushes along the shore under the dam.
    reeds, heads = st.m(), st.m()
    rr = random.Random(sx(142))
    for x0, x1 in ((128, 204), (230, 284), (322, 338)):
        for _ in range(int((x1 - x0) * 0.8)):
            x, h, lean = rr.uniform(x0, x1), rr.uniform(5, 13), rr.uniform(-1.6, 1.6)
            st.line(reeds, [(x, GROUND_Y + 2), (x + lean * 0.4, GROUND_Y + 2 - h * 0.5), (x + lean, GROUND_Y + 2 - h)],
                    0.45)
            if rr.random() < 0.2:
                st.ellipse(heads, x + lean * 0.9, GROUND_Y + 2 - h * 0.88, 0.6, 1.6)
    put(st, reeds, GRASS, shade(st, reeds, base=116, bev=0, top=12, bottom=-16, y0=GROUND_Y - 12, y1=GROUND_Y + 2,
                                terms=[st.grain(sx(143), 16)]))
    put(st, heads, WOOD_DARK, shade(st, heads, base=112, bev=0.4, bev_k=1.2, light=LIGHT))

    # The pines behind everything else on the strip.
    pm, ph = st.m(), st.m()
    rp = random.Random(sx(105))
    for px, h in ((-40, 34), (-16, 24), (342, 62), (368, 74), (392, 54), (668, 58), (690, 70), (714, 50), (958, 46)):
        pine(st, pm, ph, rp, px, BASE + rp.uniform(-1, 1) - (38 if px < 0 else 0), h, h * 0.27)

    # The outcrop over the seam, with the mine in it, and the trogg bank.
    bank = {k: st.m() for k in ("mouth", "cairn", "cairn2", "skull", "sockets", "bone", "stake")}
    bpts = trogg_cave(st, bank, random.Random(sx(107)), CAVE_X, BASE + 1)
    oc, osh = rockface(st, outcrop_pts(random.Random(sx(106))), sx(108), 1500, 2.0, 7.0, base=112, top=16,
                       bottom=-30, y0=46, y1=BASE, squash=0.5)
    bk, bsh = rockface(st, bpts, sx(141), 1000, 2.0, 6.5, base=108, top=14, bottom=-30, y0=70, y1=BASE,
                       squash=0.5)
    put(st, oc, GRANITE, osh, outline=0.6, outline_col=(4, 4, 6), outline_a=0.8)
    put(st, bk, GRANITE, bsh, outline=0.6, outline_col=(4, 4, 6), outline_a=0.8)
    rockm = ImageChops.lighter(oc, bk)
    fac = facets(st, sx(109), 160, 20)
    # Grass and moss on the rock's upper edges.
    topg = mul(rockm, sub(rockm, offset(rockm, 0, P(4.5))))
    topg = mul(topg, st.noise(120, 8, sx(113), 2, 1.0).point(lambda v: int(clamp((v - 96) * 4, 0, 255))))
    st.img.alpha_composite(tinted(blur(topg, P(0.4)), (38, 48, 22), 0.85))
    put(st, pm, PINE, shade(st, pm, base=112, bev=1.6, bev_k=0.9, light=LIGHT,
                            terms=[(bevel(blur(ph, P(0.4)), P(1.0), 1.3, light=(-0.4, -0.9)), 0.9),
                                   (st.noise(300, 30, sx(110), 2, 1.0), 0.4), st.grain(sx(111), 12)]),
        outline=0.5, outline_col=(2, 4, 4), outline_a=0.7)

    # The Silver Stream Mine.
    mm = {k: st.m() for k in ("clad", "clad_ln", "dark", "inner", "post", "beam", "brace", "sleeper", "rail", "iron",
                              "glass", "haft", "pickhead")}
    lx, ly = mine(st, mm, MINE_X, BASE)
    wood_v = streaks(st, sx(114), vertical=True, density=1.8)
    wood_h = streaks(st, sx(115), vertical=False, density=1.8)
    put(st, mm["clad"], WOOD_DARK, shade(st, mm["clad"], base=104, bev=0.8, bev_k=1.2, light=LIGHT,
                                         terms=[(wood_v, 0.9)]), outline=0.5, outline_col=(5, 3, 2))
    st.img.alpha_composite(tinted(mul(mm["clad_ln"], mm["clad"]), (8, 5, 3), 0.8))
    inside = profile_v(st.size, P(BASE - 33), P(BASE), lambda u: 255 * (0.94 - 0.2 * u))
    st.img.alpha_composite(tinted(mul(mm["dark"], inside), (5, 4, 5)))
    put(st, mul(mm["inner"], mm["dark"]), WOOD_DARK, shade(st, mm["inner"], base=56, bev=0.5, light=LIGHT))
    st.img.alpha_composite(tinted(mul(mm["sleeper"], mm["dark"]), (34, 24, 15), 0.75))
    st.img.alpha_composite(tinted(mul(mm["rail"], mm["dark"]), (90, 84, 80), 0.6))
    put(st, mm["post"], WOOD_DARK, shade(st, mm["post"], base=122, bev=1.0, bev_k=1.3, light=LIGHT,
                                         terms=[(wood_v, 0.8)]), outline=0.6, outline_col=(5, 3, 2))
    put(st, mm["brace"], WOOD_DARK, shade(st, mm["brace"], base=112, bev=0.6, light=LIGHT), outline=0.5,
        outline_col=(5, 3, 2))
    put(st, mm["beam"], WOOD_DARK, shade(st, mm["beam"], base=126, bev=1.2, bev_k=1.3, light=LIGHT,
                                         terms=[(wood_h, 0.8)]), outline=0.6, outline_col=(5, 3, 2),
        shadow=(0, 1.5, 1.2, 0.7))
    put(st, mm["haft"], WOOD, shade(st, mm["haft"], base=118, bev=0))
    put(st, mm["pickhead"], IRON, shade(st, mm["pickhead"], base=130, bev=0.6, bev_k=1.4, light=LIGHT),
        outline=0.3, outline_col=(5, 5, 6))
    put(st, mm["iron"], IRON, shade(st, mm["iron"], base=100, bev=0))

    # The track climbs out of the mine onto a low embankment of spoil, clear of the grass, and runs along it to a
    # buffer stop; the cart stands on it.
    track = [(MINE_X - 4, BASE - 0.8), (MINE_X + 22, BASE - 1.0), (MINE_X + 36, TRACK_Y), (170, TRACK_Y)]
    bank_m = st.poly(st.m(), [(MINE_X + 14, BASE + 1), (MINE_X + 22, BASE - 0.2), (MINE_X + 36, TRACK_Y + 0.8),
                              (166, TRACK_Y + 0.8), (172, TRACK_Y + 2.5), (178, BASE + 1)])
    gravel = pebbles(st, sx(144), 140, TRACK_Y, BASE + 1, 0.4, 1.0)
    put(st, bank_m, GRANITE, shade(st, bank_m, base=96, bev=1.4, bev_k=1.0, light=LIGHT, top=12, bottom=-20,
                                   y0=TRACK_Y, y1=BASE, terms=[(bevel(gravel, P(0.5), 1.4, light=LIGHT), 0.7),
                                                               st.grain(sx(145), 14)]), outline=0.4,
        outline_col=(4, 4, 5))
    rails, sleepers = st.m(), st.m()
    x = MINE_X + 18
    while x < 168:
        ty = slope_y(track, x)
        st.rect(sleepers, x - 1.3, ty + 0.2, x + 1.3, ty + 1.9)
        x += 4.2
    st.line(rails, track, 1.0)
    st.rect(rails, 168, TRACK_Y - 4, 171, TRACK_Y + 0.5)
    st.rect(rails, 166.5, TRACK_Y - 4.5, 172.5, TRACK_Y - 3)
    put(st, sleepers, WOOD_DARK, shade(st, sleepers, base=104, bev=0.4), outline=0.3, outline_col=(4, 3, 2))
    put(st, rails, IRON, shade(st, rails, base=132, bev=0.4, bev_k=1.2, light=LIGHT), outline=0.3)
    rail_top = sub(rails, offset(rails, 0, P(0.5)))
    cm = {k: st.m() for k in ("tub", "band", "wheel", "hub", "ore", "silver")}
    cart(st, cm, random.Random(sx(116)), 98, TRACK_Y + 0.4)
    spoil, bould = st.m(), st.m()
    rocks(st, spoil, random.Random(sx(117)), 30, 56, 86, BASE - 3, BASE + 1, 1.0, 2.2)
    rocks(st, bould, random.Random(sx(118)), 4, 176, 206, BASE - 3, BASE - 1, 3.5, 5.5, flat_k=(0.6, 0.8))
    rocks(st, bould, random.Random(sx(119)), 3, 252, 276, BASE - 3, BASE - 1, 3.0, 5.0, flat_k=(0.6, 0.8))
    rocks(st, bould, random.Random(sx(120)), 3, 960, 1000, BASE - 2, BASE, 3.5, 6.0, flat_k=(0.6, 0.8))
    # A split-rail fence and a dry-stone dyke, both low, under the dam.
    fm = {k: st.m() for k in ("posts", "rails")}
    xs = [210 + 13 * k for k in range(4)]
    for px in xs:
        st.poly(fm["posts"], [(px - 1.2, BASE), (px + 1.2, BASE), (px + 1.1, BASE - 13), (px - 1.1, BASE - 13.5)])
    for xa, xb in zip(xs, xs[1:]):
        for yy in (BASE - 10.5, BASE - 5.5):
            st.line(fm["rails"], [(xa - 1.5, yy + rnd.uniform(-0.6, 0.6)), (xb + 1.5, yy + rnd.uniform(-0.6, 0.6))],
                    1.3)
    dyke = st.m()
    dr = random.Random(sx(121))
    for row, (y0, h) in enumerate(((BASE - 3.2, 3.2), (BASE - 6.0, 2.8), (BASE - 8.4, 2.4))):
        xx = 284 + row * 1.5 + dr.uniform(0, 2)
        while xx < 326 - row * 1.5:
            w = dr.uniform(3.0, 5.5)
            st.ellipse(dyke, xx + w / 2, y0 + h / 2, w / 2, h / 2 + 0.2)
            xx += w * 0.92
    # Kobold candles on a rock by the mouth.
    candles, flames = st.m(), st.m()
    for cxk, ch in ((MINE_X + 26, 3.2), (MINE_X + 28.4, 2.4), (MINE_X + 30.6, 3.6)):
        st.rect(candles, cxk - 0.55, BASE - 3 - ch, cxk + 0.55, BASE - 3)
        st.ellipse(flames, cxk, BASE - 4 - ch, 0.6, 1.0)
    rocks(st, spoil, random.Random(sx(122)), 1, MINE_X + 28, MINE_X + 29, BASE - 1.6, BASE - 1.5, 4.0, 4.2,
          flat_k=(0.5, 0.55))

    # The Thelsamar house, the forge and barrels.
    hm = {k: st.m() for k in ("chimney", "side", "roofside", "wall", "gable", "boards", "timber", "barge", "gwin",
                              "gwin_lit", "door", "surround", "wframe", "wlit", "mull", "quoin")}
    house(st, hm, HOUSE_X, BASE)
    fg = {k: st.m() for k in ("roof", "shingle", "post", "hearth", "hood", "coal", "stump", "anvil")}
    forge(st, fg, FORGE_X, BASE)
    pr = {k: st.m() for k in ("body", "frame", "gaps", "nails", "barrel", "hoops", "lid")}
    barrel(st, pr, 628, BASE + 1, 12, 16)
    barrel(st, pr, 640, BASE + 1.5, 11, 14)
    crate(st, pr, 548, BASE + 1, 14, 12)

    # The trogg cave and the ogre hut.
    om = {k: st.m() for k in ("pole", "hide", "seam", "door", "flap", "tusk", "rag", "skull", "sockets")}
    ogre_hut(st, om, random.Random(sx(123)), HUT_X, BASE + 1)

    # Contact shadows of everything standing on the strip.
    solid = st.m()
    for mk in (pm, rockm, bank_m, cm["tub"], cm["wheel"], bould, fm["posts"], dyke, hm["wall"], hm["side"], fg["hearth"],
               fg["post"], fg["stump"], pr["barrel"], pr["body"], om["hide"], om["pole"]):
        solid = ImageChops.lighter(solid, mk)
    foot = mul(solid, profile_v(st.size, P(BASE - 10), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.85), (0, 0, 0)))

    # Paint the props.
    ctex = st.grain(sx(124), 14)
    put(st, spoil, GRANITE, shade(st, spoil, base=112, bev=0.7, bev_k=1.4, light=LIGHT, terms=[ctex]),
        outline=0.3, outline_col=(4, 4, 5))
    put(st, bould, GRANITE, shade(st, bould, base=118, bev=1.8, bev_k=1.2, light=LIGHT,
                                  terms=[(bevel(fac, P(0.8), 1.0, light=LIGHT), 0.6), ctex]),
        outline=0.4, outline_col=(4, 4, 5))
    put(st, dyke, GRANITE, shade(st, dyke, base=112, bev=0.8, bev_k=1.4, light=LIGHT, terms=[ctex]),
        outline=0.3, outline_col=(4, 4, 5))
    put(st, fm["rails"], WOOD_DARK, shade(st, fm["rails"], base=122, bev=0.6, bev_k=1.2, light=LIGHT,
                                          terms=[(wood_h, 0.7)]), outline=0.4, outline_col=(5, 3, 2))
    put(st, fm["posts"], WOOD_DARK, shade(st, fm["posts"], base=118, bev=0.8, bev_k=1.3, light=LIGHT,
                                          terms=[(wood_v, 0.7)]), outline=0.4, outline_col=(5, 3, 2))
    put(st, candles, BONE, shade(st, candles, base=150, bev=0))
    rust = st.noise(70, 8, sx(125), octaves=3, amp=1.0)
    put(st, cm["tub"], IRON, shade(st, cm["tub"], base=116, bev=1.4, bev_k=1.2, light=LIGHT, terms=[(rust, 0.4)]),
        outline=0.5, outline_col=(4, 4, 5))
    put(st, cm["band"], IRON, shade(st, cm["band"], base=136, bev=0.5, bev_k=1.2, light=LIGHT))
    put(st, cm["wheel"], IRON, shade(st, cm["wheel"], base=96, bev=0.8, bev_k=1.2, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(cm["hub"], (110, 104, 96), 0.6))
    put(st, cm["ore"], GRANITE, shade(st, cm["ore"], base=110, bev=1.0, bev_k=1.4, light=LIGHT, terms=[ctex]),
        outline=0.3, outline_col=(4, 4, 5))
    put(st, cm["silver"], SILVER, shade(st, cm["silver"], base=150, bev=0.6, bev_k=1.6, light=LIGHT,
                                        terms=[st.grain(sx(126), 24)]))
    # The house.
    stone_tex = st.noise(200, 24, sx(127), octaves=2, amp=0.8)
    put(st, hm["chimney"], GRANITE, shade(st, hm["chimney"], base=112, bev=1.0, bev_k=1.2, light=LIGHT,
                                          terms=[(stone_tex, 0.7)]), outline=0.5, outline_col=(4, 4, 5))
    put(st, hm["side"], GRANITE, shade(st, hm["side"], base=84, bev=0.6, light=LIGHT, terms=[(stone_tex, 0.6)]),
        outline=0.4, outline_col=(4, 4, 5))
    put(st, hm["roofside"], SHINGLE, shade(st, hm["roofside"], base=116, bev=0.8, bev_k=1.0, light=LIGHT,
                                           terms=[(streaks(st, sx(128), False, 4.0), 0.9), st.grain(sx(129), 12)]),
        outline=0.5, outline_col=(4, 3, 2))
    rows_m = st.m()
    for k in range(12):
        f = k / 12
        st.line(rows_m, [(HOUSE_X + 3 + 64 * f, BASE - 72 - 2 + 46 * f),
                         (HOUSE_X + 17 + 64 * f, BASE - 76 - 2 + 46 * f)], 0.5)
    st.img.alpha_composite(tinted(mul(rows_m, hm["roofside"]), (8, 5, 3), 0.7))
    ws, wt = courses(st, [BASE - 28 + 4 * k for k in range(8)], 1.2, 2.6, sx(130), HOUSE_X - 50, HOUSE_X + 50)
    wall_sh = shade(st, hm["wall"], base=110, bev=1.2, bev_k=1.0, light=LIGHT, top=8, bottom=-14, y0=BASE - 28,
                    y1=BASE, terms=[(wt, 0.8), (stone_tex, 0.5), st.grain(sx(131), 8)])
    put(st, hm["wall"], GRANITE, shade(st, hm["wall"], base=60, bev=0))
    put(st, mul(ws, hm["wall"]), GRANITE, wall_sh)
    put(st, hm["quoin"], GRANITE, shade(st, hm["quoin"], base=124, bev=0.8, bev_k=1.2, light=LIGHT,
                                        terms=[(stone_tex, 0.5)]))
    put(st, hm["gable"], WOOD, shade(st, hm["gable"], base=104, bev=0.8, light=LIGHT, top=10, bottom=-8,
                                     y0=BASE - 66, y1=BASE - 28, terms=[(wood_v, 0.8)]))
    st.img.alpha_composite(tinted(mul(hm["boards"], hm["gable"]), (10, 6, 3), 0.7))
    put(st, hm["gwin"], WOOD_DARK, shade(st, hm["gwin"], base=110, bev=0.5))
    put(st, hm["timber"], WOOD_DARK, shade(st, hm["timber"], base=118, bev=0.8, bev_k=1.3, light=LIGHT,
                                           terms=[(wood_h, 0.6)]), outline=0.5, outline_col=(5, 3, 2),
        shadow=(0.8, 1.2, 1.0, 0.6))
    put(st, hm["barge"], WOOD_DARK, shade(st, hm["barge"], base=124, bev=1.2, bev_k=1.4, light=LIGHT,
                                          terms=[(wood_h, 0.7)]), outline=0.6, outline_col=(4, 3, 2),
        shadow=(1.0, 2.0, 1.6, 0.7))
    put(st, hm["surround"], GRANITE, shade(st, hm["surround"], base=128, bev=1.0, bev_k=1.2, light=LIGHT,
                                           terms=[(stone_tex, 0.5)]), outline=0.4, outline_col=(4, 4, 5))
    put(st, hm["door"], WOOD_DARK, shade(st, hm["door"], base=100, bev=1.0, bev_k=1.2, light=LIGHT,
                                         terms=[(wood_v, 0.9)]), outline=0.4, outline_col=(4, 3, 2))
    dband = st.m()
    for yy in (BASE - 16, BASE - 6):
        st.rect(dband, HOUSE_X - 7.5, yy - 0.7, HOUSE_X + 7.5, yy + 0.7)
    st.img.alpha_composite(tinted(mul(dband, hm["door"]), (60, 56, 54), 0.7))
    put(st, hm["wframe"], WOOD_DARK, shade(st, hm["wframe"], base=112, bev=0.6, light=LIGHT), outline=0.4,
        outline_col=(4, 3, 2))
    # The forge.
    put(st, fg["post"], WOOD_DARK, shade(st, fg["post"], base=116, bev=0.8, bev_k=1.3, light=LIGHT,
                                         terms=[(wood_v, 0.7)]), outline=0.4, outline_col=(5, 3, 2))
    put(st, fg["hood"], GRANITE, shade(st, fg["hood"], base=104, bev=0.9, bev_k=1.2, light=LIGHT,
                                       terms=[(stone_tex, 0.6)]), outline=0.4, outline_col=(4, 4, 5))
    put(st, fg["hearth"], GRANITE, shade(st, fg["hearth"], base=116, bev=1.2, bev_k=1.2, light=LIGHT,
                                         terms=[(stone_tex, 0.7)]), outline=0.4, outline_col=(4, 4, 5))
    st.img.alpha_composite(tinted(fg["coal"], (40, 12, 4)))
    put(st, fg["roof"], SHINGLE, shade(st, fg["roof"], base=120, bev=0.6, bev_k=1.2, light=LIGHT,
                                       terms=[st.grain(sx(132), 12)]), outline=0.5, outline_col=(4, 3, 2),
        shadow=(0, 2, 2, 0.6))
    st.img.alpha_composite(tinted(mul(fg["shingle"], fg["roof"]), (8, 5, 3), 0.7))
    put(st, fg["stump"], WOOD, shade(st, fg["stump"], base=104, bev=0.8, light=LIGHT, terms=[(wood_v, 0.6)]))
    put(st, fg["anvil"], IRON, shade(st, fg["anvil"], base=110, bev=0.8, bev_k=1.5, light=LIGHT), outline=0.4)
    # Barrels and the crate.
    put(st, pr["barrel"], WOOD, shade(st, pr["barrel"], base=108, bev=2.4, bev_k=1.2, light=LIGHT,
                                      terms=[(wood_v, 0.7)]), outline=0.6, outline_col=(8, 5, 2))
    put(st, pr["lid"], WOOD_DARK, shade(st, pr["lid"], base=140, bev=0.6))
    put(st, pr["hoops"], IRON, shade(st, pr["hoops"], base=116, bev=0.6, bev_k=1.6, light=LIGHT))
    put(st, pr["body"], WOOD, shade(st, pr["body"], base=108, bev=1.0, light=LIGHT, terms=[(wood_h, 0.8)]),
        outline=0.6)
    st.img.alpha_composite(tinted(pr["gaps"], (14, 8, 4), 0.85))
    put(st, pr["frame"], WOOD_DARK, shade(st, pr["frame"], base=124, bev=0.8, light=LIGHT, terms=[(wood_v, 0.6)]))
    st.img.alpha_composite(tinted(pr["nails"], (110, 104, 96), 0.6))
    # The cave: its dark mouth, the cairn, bones.
    st.img.alpha_composite(tinted(blur(bank["mouth"], P(0.5)), (4, 3, 4), 0.95))
    st.img.alpha_composite(tinted(mul(bank["mouth"], radial(st, CAVE_X - 2, BASE - 6, 10, 9, 5)), (18, 14, 12),
                                  0.6))
    for ck, cb in (("cairn", 100), ("cairn2", 108)):
        put(st, bank[ck], GRANITE, shade(st, bank[ck], base=cb, bev=1.0, bev_k=1.4, light=LIGHT, terms=[ctex]),
            outline=0.5, outline_col=(4, 4, 5))
    put(st, bank["stake"], WOOD_DARK, shade(st, bank["stake"], base=116, bev=0.6, bev_k=1.2, light=LIGHT,
                                            terms=[(wood_v, 0.6)]), outline=0.4, outline_col=(5, 3, 2))
    put(st, bank["bone"], BONE, shade(st, bank["bone"], base=118, bev=0.4, light=LIGHT))
    put(st, bank["skull"], BONE, shade(st, bank["skull"], base=132, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(bank["sockets"], (6, 5, 4)))
    # The ogre hut.
    hide_n = st.noise(60, 10, sx(133), octaves=3, amp=1.0)
    patches = facets(st, sx(134), 120, 12, levels=4)
    put(st, om["pole"], WOOD_DARK, shade(st, om["pole"], base=118, bev=0.8, bev_k=1.3, light=LIGHT,
                                         terms=[(wood_v, 0.6)]), outline=0.5, outline_col=(4, 3, 2))
    put(st, om["hide"], HIDE, shade(st, om["hide"], base=104, bev=2.4, bev_k=1.1, light=LIGHT, top=10, bottom=-22,
                                    y0=BASE - 46, y1=BASE, terms=[(patches, 0.5), (hide_n, 0.5),
                                                                  st.grain(sx(135), 10)]),
        outline=0.6, outline_col=(6, 4, 3))
    st.img.alpha_composite(tinted(mul(om["seam"], om["hide"]), (14, 9, 6), 0.75))
    st.img.alpha_composite(tinted(om["door"], (6, 4, 3), 0.95))
    put(st, om["flap"], HIDE, shade(st, om["flap"], base=90, bev=0.6, light=LIGHT, terms=[(hide_n, 0.5)]),
        outline=0.3, outline_col=(4, 3, 2))
    put(st, om["tusk"], BONE, shade(st, om["tusk"], base=128, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.4,
        outline_col=(8, 7, 6))
    put(st, om["rag"], RAG, shade(st, om["rag"], base=112, bev=0.6, light=LIGHT,
                                  terms=[(st.noise(int(W / 3), 2, sx(136), 2, 1.0), 0.6)]), outline=0.3)
    put(st, om["skull"], BONE, shade(st, om["skull"], base=128, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(om["sockets"], (6, 5, 4)))

    # Grass along the strip's top, in front of the props' feet.
    gm = st.m()
    tufts(st, gm, random.Random(sx(137)), 280, 0, W, GROUND_Y - 1, GROUND_Y + 5, 2.5, 7, clear=4)
    put(st, gm, GRASS, shade(st, gm, base=124, bev=0, top=20, bottom=-16, y0=GROUND_Y - 8, y1=GROUND_Y + 5,
                             terms=[st.grain(sx(138), 18)]))

    # Light: a cool late ambient, the warm low sun from the left, the lantern, windows and forge pools.
    lamp_pool = radial(st, lx, ly + 6, 26, 22, 12)
    win_pool = ImageChops.lighter(radial(st, HOUSE_X - 30, BASE - 10, 20, 14, 10),
                                  radial(st, HOUSE_X + 30, BASE - 10, 20, 14, 10))
    forge_pool = radial(st, FORGE_X - 12, BASE - 8, 30, 18, 12)
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    lt = light_rgb(st, (100, 104, 130), [(key, (70, 52, 40), 0.55), (lamp_pool, LAMP, 0.55),
                                         (win_pool, LAMP, 0.35), (forge_pool, (255, 120, 50), 0.55)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    solidA = A.point(lambda v: 255 if v > 200 else 0)
    rim(st, solidA, 1.1, 0, SUN, 0.3)
    rim(st, mul(solidA, profile_v(st.size, P(GROUND_Y - 4), P(GROUND_Y - 2), lambda u: 255 * (1 - u))),
        0, 1.0, SUN, 0.12)
    # The gallery stays the darkest thing on the layer, a faint warm glow low on its floor from a candle deep in.
    gal = profile_v(st.size, P(BASE - 33), P(BASE), lambda u: 255 * (0.86 - 0.5 * u))
    st.img.alpha_composite(tinted(mul(mm["dark"], gal), (3, 2, 3)))
    st.img = add_light(st.img, mul(radial(st, MINE_X, BASE - 3, 6, 3.5, 3), mm["dark"]), (150, 84, 34), 0.45)
    st.img = add_light(st.img, mul(blur(rail_top, P(0.3)), rails), (170, 170, 180), 0.5)
    # Glowing bits after the light pass, so they stay bright.
    gl = shade(st, mm["glass"], base=200, bev=0.6, bev_k=0.8, top=30, bottom=-10, y0=ly - 2, y1=ly + 3)
    st.img.alpha_composite(material(mm["glass"], [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 210, 120)),
                                                  (255, (255, 236, 196))], gl))
    st.img = add_light(st.img, mul(radial(st, lx, ly, 9, 8, 5), A), LAMP, 0.3)
    st.img.alpha_composite(tinted(radial(st, lx, ly, 7, 7, 5), LAMP, 0.14))
    for wm, k in ((hm["wlit"], 0.75), (hm["gwin_lit"], 0.65)):
        st.img.alpha_composite(tinted(wm, (70, 36, 14)))
        st.img = add_light(st.img, wm, (255, 170, 80), k)
    st.img.alpha_composite(tinted(mul(hm["mull"], hm["wlit"]), (20, 12, 6), 0.9))
    st.img = add_light(st.img, mul(blur(hm["wlit"], P(3)), A), (255, 140, 60), 0.3)
    st.img = add_light(st.img, fg["coal"], (255, 120, 40), 0.8)
    st.img = add_light(st.img, mul(blur(fg["coal"], P(3)), A), (255, 110, 40), 0.5)
    st.img = add_light(st.img, flames, (255, 200, 120), 0.9)
    glint = mul(cm["silver"], sub(cm["silver"], offset(cm["silver"], P(0.7), P(0.7))))
    st.img = add_light(st.img, glint, (190, 200, 224), 0.55)
    st.img = add_light(st.img, mul(blur(flames, P(1.6)), A), LAMP, 0.4)
    st.img.alpha_composite(tinted(blur(flames, P(2.0)), LAMP, 0.25))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Loch Modan: floor

ROAD_TOP = 25.0         # the road's back edge (stage 113)
ROAD_BOT = 54.0         # its front edge (stage 142)


def grass_blades(st, m, rnd, n, y0, y1, l0, l1, w=0.55, clear=2):
    for _ in range(n):
        bx = rnd.uniform(clear, st.W - clear)
        by = rnd.uniform(y0, y1)
        ln = rnd.uniform(l0, l1) * (0.7 + 0.6 * (by - y0) / max(1, y1 - y0))
        a = rnd.uniform(-0.55, 0.55)
        st.line(m, [(bx, by), (bx + ln * math.sin(a) * 0.6, by - ln * 0.45 * (1 + math.cos(a))),
                    (bx + ln * math.sin(a), by - ln * math.cos(a))], w)


def make_loch_modan_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    # The opaque ground: highland turf from row 22 down.
    g = st.rect(st.m(), -2, FLOOR_LIP - 2.2, W + 2, 132)
    gn = st.noise(40, 8, sx(201), octaves=3, amp=0.9)
    gv = streaks(st, sx(202), vertical=True, density=3.0)
    put(st, g, GRASS, shade(st, g, base=106, bev=0, top=10, bottom=-20, y0=FLOOR_LIP, y1=128,
                            terms=[(gn, 0.8), (gv, 0.6), st.grain(sx(203), 12)]), shadow=(0, -2, 3, 0.6))

    # The road: packed earth with ragged verges, two ruts, gravel and flat fieldstones under the feet line.
    back = wavy(W, ROAD_TOP, [(0.9, 3, 0.3), (0.5, 8, 1.7), (0.3, 19, 0.6)], step=3)
    front = wavy(W, ROAD_BOT, [(1.2, 2, 1.1), (0.6, 7, 2.4), (0.3, 17, 0.2)], step=3)
    road = blur(st.poly(st.m(), back + front[::-1]), P(0.7))
    dn = st.noise(60, 10, sx(204), octaves=3, amp=0.9)
    pits = pebbles(st, sx(205), 240, ROAD_TOP, ROAD_BOT, 0.4, 0.9)
    put(st, road, ROAD, shade(st, road, base=116, bev=1.2, bev_k=0.8, light=LIGHT, top=12, bottom=-8, y0=ROAD_TOP,
                              y1=ROAD_BOT, terms=[(dn, 0.8), st.grain(sx(206), 10),
                                                  (bevel(pits, P(0.6), 1.2, light=LIGHT), 0.6),
                                                  (streaks(st, sx(207), False, 3.0), 0.4)]))
    for y, t, seed in ((29.0, 1.8, 3), (50.0, 2.6, 5)):
        terms = [(0.6, 2, seed), (0.4, 5, seed * 0.7)]
        rut = blur(st.line(st.m(), wavy(W, y, terms), t), P(0.5))
        st.img.alpha_composite(tinted(rut, (8, 6, 5), 0.75))
        lip = sub(offset(rut, 0, P(t * 0.7)), rut)
        st.img.alpha_composite(tinted(blur(lip, P(0.4)), (130, 112, 86), 0.3))
    # Fieldstones set in the road, densest along the feet line, and loose gravel.
    flags = st.m()
    rocks(st, flags, random.Random(sx(208)), 70, 0, W, 31, 44, 2.0, 4.0, clear=2, flat_k=(0.45, 0.65))
    rocks(st, flags, random.Random(sx(209)), 26, 0, W, 27, 52, 1.2, 2.4, clear=2, flat_k=(0.45, 0.7))
    st.img.alpha_composite(tinted(scale_l(blur(offset(flags, P(0.4), P(0.7)), P(0.6)), 0.8), (4, 3, 2)))
    fsh = shade(st, flags, base=112, bev=1.1, bev_k=1.1, light=LIGHT,
                terms=[st.grain(sx(210), 14), (st.noise(160, 12, sx(211), octaves=1, amp=1.0), 0.6)])
    put(st, flags, GRANITE, fsh)
    silt = mul(flags, st.noise(90, 6, sx(212), octaves=2, amp=1.0).point(lambda v: int(clamp((v - 134) * 4, 0, 190))))
    st.img.alpha_composite(tinted(silt, (56, 46, 34), 0.55))
    loose = mul(pebbles(st, sx(213), 70, ROAD_TOP + 1, ROAD_BOT - 1, 0.4, 0.9), invert_l(grow(flags, P(0.5))))
    put(st, loose, GRANITE, shade(st, loose, base=126, bev=0.5, bev_k=1.4, light=LIGHT))

    # Grass: the back verge (tips over the transparent rows), the front verge, the turf in front.
    blades = st.m()
    grass_blades(st, blades, rnd, 1200, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6.5)
    grass_blades(st, blades, rnd, 800, ROAD_BOT - 1, ROAD_BOT + 5, 3, 7, 0.65)
    grass_blades(st, blades, rnd, 1300, ROAD_BOT + 6, 128, 4, 9, 0.8)
    put(st, blades, GRASS, shade(st, blades, base=122, bev=0.4, bev_k=1.0, top=20, bottom=-20, y0=FLOOR_LIP - 6,
                                 y1=128, terms=[(gn, 0.7), st.grain(sx(214), 16)]))
    # The front band: heather clumps and half-buried rocks, all dim.
    heather, hh, mound = st.m(), st.m(), st.m()
    hr = random.Random(sx(215))
    for _ in range(40):
        cx, cy = hr.uniform(8, W - 8), hr.uniform(ROAD_BOT + 5, 122)
        s = 1 + (cy - 60) / 70
        w = hr.uniform(3, 6) * s
        st.ellipse(mound, cx, cy, w, w * 0.42)
        for _ in range(int(16 * s)):
            a = hr.uniform(math.pi, 2 * math.pi)
            d = math.sqrt(hr.random())
            px, py = cx + math.cos(a) * d * w, cy + math.sin(a) * d * w * 0.75 - 0.4 * s
            r = hr.uniform(0.35, 0.7) * s
            st.ellipse(heather, px, py, r, r * 1.3)
            st.ellipse(hh, px, py, r, r * 1.3, fill=hr.randint(90, 255))
    st.img.alpha_composite(tinted(blur(offset(mound, P(0.8), P(0.8)), P(0.8)), (3, 4, 3), 0.6))
    put(st, mound, GRASS, shade(st, mound, base=92, bev=0.8, bev_k=1.0, light=LIGHT, terms=[st.grain(sx(220), 14)]))
    put(st, heather, HEATHER, shade(st, heather, base=112, bev=0.4, bev_k=1.2, light=LIGHT,
                                    terms=[(hh, 0.5), st.grain(sx(216), 18)]))
    brocks = st.m()
    rocks(st, brocks, random.Random(sx(217)), 22, 0, W, WALK_Y + 2, 124, 2.0, 4.2, clear=2, flat_k=(0.5, 0.75))
    put(st, brocks, GRANITE, shade(st, brocks, base=108, bev=1.2, bev_k=1.3, light=LIGHT,
                                   terms=[st.grain(sx(218), 12)]), shadow=(0.8, 1.0, 1.2, 0.7))
    over = st.m()
    grass_blades(st, over, rnd, 260, WALK_Y, 126, 3, 7, 0.7)
    put(st, over, GRASS, shade(st, over, base=112, bev=0, terms=[st.grain(sx(219), 16)]))

    # Light: a cool late ambient with a warm key on the road, the front falling into shadow for the intents.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (86, 90, 112), [(key, (132, 106, 84), 0.9)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    rim(st, blades, 0.8, 0, SUN, 0.16, gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, A), (3, 4, 6), 0.55))
    return st.finish(transparent=True)


JOBS = [
    ("loch_modan_far", make_loch_modan_far),
    ("loch_modan_mid", make_loch_modan_mid),
    ("loch_modan_floor", make_loch_modan_floor),
]
