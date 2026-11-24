"""Redridge Mountains (#70): red sandstone cliffs over Lake Everstill, Lakeshire's bridge, Stonewatch Keep.

Layer            Size      y    Speed  Contents
redridge_far     1024x128   0   0.25   opaque: a warm late-afternoon sky (dusty teal above, peach-gold low behind
                                       the buttes) with long flat clouds, a hazy range of distant buttes,
                                       Stonewatch Keep's grey tower on a pine hill (x ~144), Lake Everstill across
                                       the whole tile with the cliffs mirrored in it, Lakeshire's long arched stone
                                       bridge (x 26..238) running to the town's red roofs on its bank (x 232..346),
                                       tall banded red cliffs framing the lake, a waterfall (x ~606) and a pine
                                       islet. Its bottom rows hide behind mid.
redridge_mid     1024x128   0   0.6    transparent: the near shore (y ~104+) with a reedy inlet, a wooden dock and
                                       a moored rowboat (kept low in x 40..330 so the bridge stays clear), two of
                                       Lakeshire's timber-framed houses with red tile roofs (x 334..474), the
                                       wanted board, dark pines and red rock outcrops, and a Blackrock palisade
                                       (x 820..1000): sharpened stakes, a spiked barricade, a skull and a dark red
                                       banner with the clan's black mountain.
redridge_floor    512x128  88   1.0    transparent rows 0..20 (grass tips), then an olive verge, the red dirt road
                                       (ruts, flat stones under the feet line), a front verge and a rocky band of
                                       red slabs, scrub and pebbles that darkens toward the bottom.

The sun is low on the left everywhere: bevels and rim lights come from the left. The red here is rock, lit gold
from the side; the only glows are a few windows and the bridge's three lamps.
"""

from PIL import ImageFilter

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

LIGHT = (-0.85, -0.5)          # low sun from the left
SUN = (255, 200, 140)          # late sun: gold-peach rims, never fire-orange
WINDOW = (255, 186, 96)
SEED = 7000

RROCK = [(0, (9, 4, 3)), (50, (32, 13, 9)), (100, (66, 27, 17)), (128, (88, 37, 23)), (165, (118, 54, 33)),
         (205, (152, 80, 50)), (240, (188, 116, 76)), (255, (214, 150, 106))]
RHAZE = [(0, (26, 20, 30)), (90, (52, 38, 48)), (128, (70, 50, 58)), (190, (100, 70, 70)), (255, (140, 100, 86))]
STONE_G = [(0, (10, 10, 12)), (60, (36, 35, 38)), (128, (74, 70, 70)), (180, (108, 102, 96)), (230, (148, 140, 128)),
           (255, (184, 174, 158))]
WATER = [(0, (3, 8, 14)), (70, (10, 24, 38)), (128, (20, 42, 62)), (190, (40, 70, 94)), (255, (88, 116, 134))]
TILE = [(0, (14, 3, 2)), (60, (52, 12, 8)), (128, (112, 28, 18)), (180, (150, 46, 28)), (230, (190, 82, 54)),
        (255, (222, 126, 92))]
PLASTER = [(0, (14, 12, 10)), (70, (50, 44, 38)), (128, (96, 86, 72)), (190, (136, 124, 104)),
           (255, (184, 170, 146))]
PINE = [(0, (2, 6, 6)), (70, (7, 16, 14)), (128, (16, 30, 24)), (200, (36, 50, 34)), (255, (70, 82, 52))]
HILL = [(0, (6, 8, 8)), (90, (20, 24, 22)), (128, (32, 36, 30)), (200, (56, 56, 40)), (255, (90, 84, 60))]
GRASS = [(0, (5, 6, 3)), (60, (18, 22, 10)), (128, (42, 48, 22)), (180, (66, 70, 32)), (230, (102, 100, 52)),
         (255, (140, 134, 80))]
REDDIRT = [(0, (8, 4, 3)), (60, (32, 15, 10)), (128, (72, 37, 24)), (180, (104, 58, 38)), (230, (142, 92, 62)),
           (255, (178, 130, 94))]
SLAB = [(0, (8, 5, 5)), (60, (30, 16, 13)), (128, (66, 36, 27)), (180, (98, 58, 42)), (230, (136, 92, 68)),
        (255, (170, 128, 98))]
BANNER = [(0, (8, 2, 2)), (70, (36, 6, 6)), (128, (72, 13, 11)), (190, (108, 28, 20)), (255, (150, 60, 44))]
BONE = [(0, (14, 12, 10)), (80, (60, 54, 46)), (128, (104, 96, 82)), (200, (150, 140, 120)), (255, (196, 186, 164))]
LOG = [(0, (8, 6, 5)), (60, (28, 20, 14)), (128, (58, 42, 28)), (180, (88, 66, 44)), (230, (126, 98, 68)),
       (255, (160, 132, 98))]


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


def stones(st, seed, n, y0, y1, r0, r1, clear=4, flat_k=(1.0, 1.6)):
    """Pebbles, none within `clear` texels of the tile seam."""
    rnd = random.Random(seed)
    m = st.m()
    for _ in range(n):
        x = rnd.uniform(clear, st.W - clear)
        y = rnd.uniform(y0, y1)
        r = rnd.uniform(r0, r1)
        st.ellipse(m, x, y, r * rnd.uniform(*flat_k), r)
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


def sky_column(st, stops):
    H = st.size[1]
    col = Image.new("RGB", (1, H))
    cp = col.load()
    for y in range(H):
        t = y / S
        c = stops[-1][1]
        for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
            if y0 <= t <= y1:
                u = smoothstep(0, 1, (t - y0) / (y1 - y0))
                c = tuple(int(c0[i] + (c1[i] - c0[i]) * u) for i in range(3))
                break
        cp[0, y] = c
    return col.resize(st.size).convert("RGBA")


def strata(W, H, seed, gap=(2.5, 6.0), amp=30, ledge_k=0.45):
    """One tile (1 texel/px, L) of horizontal sandstone beds: each bed its own tone, some with a lit lip on top and
    a dark seam under the overhang of the bed above. The beds sway in whole waves per tile, so the tile repeats."""
    rnd = random.Random(seed)
    sway = [(1.4, 1, rnd.uniform(0, 6.28)), (0.9, 3, rnd.uniform(0, 6.28)), (0.35, 8, rnd.uniform(0, 6.28))]
    beds = []
    y = -10.0
    while y < H + 10:
        th = rnd.uniform(*gap)
        beds.append((y, th, rnd.uniform(-1, 1), [(rnd.uniform(0.05, 0.3), rnd.randint(2, 14), rnd.uniform(0, 6.28))],
                     rnd.random() < ledge_k))
        y += th
    img = Image.new("L", (W, H))
    px = img.load()
    for x in range(W):
        s = wave(W, x, sway)
        tops = [b[0] + s + wave(W, x, b[3]) for b in beds]
        j = 0
        for yy in range(H):
            yc = yy + 0.5
            while j + 1 < len(tops) and tops[j + 1] <= yc:
                j += 1
            _, th, t, _, ledge = beds[j]
            d = (yc - tops[j]) / th
            v = 128 + amp * t
            if ledge:
                v += 24 * (1 - smoothstep(0.0, 0.3, d))
                v -= 48 * smoothstep(0.68, 1.0, d)
            else:
                v -= 16 * smoothstep(0.75, 1.0, d)
            px[x, yy] = int(clamp(v, 0, 255))
    return img


def butte(rnd, x0, x1, top, base, steps=3, talus=0.22, jag=0.8, bench=(1.5, 5.0)):
    """A butte's outline, left foot to right foot: a concave talus slope, cliff bands set back at benches and a
    near-flat cap."""
    h = base - top
    w = x1 - x0

    def side(sign, xs):
        pts = [(xs, base)]
        x = xs + sign * w * rnd.uniform(0.05, 0.08)
        y = base - h * rnd.uniform(talus * 0.8, talus * 1.2)
        pts.append((xs + sign * w * 0.025, base - h * 0.06))
        pts.append((x, y))
        for i in range(steps):
            last = i == steps - 1
            y2 = top if last else y - (y - top) / (steps - i) * rnd.uniform(0.8, 1.05)
            xf = x + sign * rnd.uniform(-0.6, 1.0)
            pts.append((xf, y2 + 0.7))
            x = xf + sign * (rnd.uniform(0.3, 1.0) if last else rnd.uniform(*bench))
            pts.append((x, y2))
            y = y2
        return pts

    left = side(1, x0)
    right = side(-1, x1)
    cap = jagged(rnd, [left[-1], right[-1]], rounds=4, amp=jag, decay=0.6)
    return left + cap[1:-1] + right[::-1]


def pine(st, m, rnd, x, base, h, w):
    """A small fir silhouette: stacked drooping tiers with ragged tips, a short trunk."""
    n = max(4, int(h / 5))
    right, left = [], []
    top = base - h
    for i in range(1, n + 1):
        u = i / n
        y = top + h * 0.9 * u
        wi = w * (0.18 + 0.82 * u ** 0.85) * rnd.uniform(0.85, 1.12)
        right += [(x + wi, y + rnd.uniform(0, 1.2)), (x + wi * 0.45, y - h * 0.9 / n * 0.35)]
        left += [(x - wi * rnd.uniform(0.9, 1.1), y + rnd.uniform(0, 1.2)), (x - wi * 0.45, y - h * 0.9 / n * 0.35)]
    st.poly(m, [(x, top)] + right + [(x + 1.2, base), (x - 1.2, base)] + left[::-1])


def fir(st, m, hgt, rnd, x, base, h, w):
    """A near fir: tiers drawn bottom up (each skirt over the one below), each tier its own height for the bevel,
    and a trunk showing under the lowest tier."""
    st.poly(m["trunk"], [(x - 1.6, base + 0.5), (x + 1.6, base + 0.5), (x + 0.8, base - h * 0.5),
                         (x - 0.8, base - h * 0.5)])
    n = max(5, int(h / 7))
    top = base - h
    for i in range(n, 0, -1):
        u = i / n
        y = top + h * 0.84 * u
        wi = w * (0.12 + 0.88 * u ** 0.9) * rnd.uniform(0.88, 1.1)
        th = h * 0.84 / n * 2.0
        pts = [(x + rnd.uniform(-0.4, 0.4), y - th)]
        k = 5
        for j in range(1, k + 1):
            v = j / k
            pts.append((x + wi * v, y - th * (1 - v) * 0.5 + v * 2.0 + rnd.uniform(-0.4, 0.8)))
            if j < k:
                pts.append((x + wi * (v + 0.06), y - th * (1 - v) * 0.5 + v * 2.0 - 1.6))
        pts.append((x + wi * 0.5, y + 1.0))
        pts.append((x - wi * 0.5, y + 1.0))
        for j in range(k, 0, -1):
            v = j / k
            if j < k:
                pts.append((x - wi * (v + 0.06), y - th * (1 - v) * 0.5 + v * 2.0 - 1.6))
            pts.append((x - wi * v, y - th * (1 - v) * 0.5 + v * 2.0 + rnd.uniform(-0.4, 0.8)))
        st.poly(m["fir"], pts)
        st.poly(hgt, pts, fill=int(110 + 140 * (1 - u) * rnd.uniform(0.7, 1.0)))


def mirror(st, src, axis, depth, water, k=0.6, tint=(18, 38, 58), tint_a=0.45, smear=1.0, seed=0):
    """src (RGBA) mirrored about row `axis` into the `depth` rows below it, inside the water mask: smeared along
    the rows, broken by ripples, tinted toward the lake and fading with depth."""
    A, D = P(axis), P(depth)
    y0 = max(0, A - D)
    part = src.crop((0, y0, st.size[0], A)).transpose(Image.FLIP_TOP_BOTTOM)
    ref = Image.new("RGBA", st.size, (0, 0, 0, 0))
    ref.paste(part, (0, A))
    ref = ref.filter(ImageFilter.BoxBlur((P(smear), 0)))
    rgb = Image.blend(ref.convert("RGB"), Image.new("RGB", st.size, tint), tint_a)
    fade = profile_v(st.size, A, A + D, lambda u: 255 * (1 - u) ** 1.1)
    rip = st.noise(max(2, int(st.W / 48)), int(st.H * 0.9), seed, octaves=2, amp=1.0)
    rip = rip.point(lambda v: int(clamp(255 - max(0, 120 - v) * 6, 0, 255)))
    a = mul(mul(mul(ref.getchannel("A"), fade), water), scale_l(rip, k))
    out = rgb.convert("RGBA")
    out.putalpha(a)
    st.img.alpha_composite(out)


def union(*ms):
    out = ms[0]
    for m in ms[1:]:
        out = ImageChops.lighter(out, m)
    return out


# ---------------------------------------------------------------- Redridge: far

LAKE_Y = 80                     # the far shore: Lake Everstill fills the tile below this row
KEEP_X = 144                    # Stonewatch Keep on its hill
BR_X0, BR_X1 = 26, 238          # Lakeshire's bridge
BR_WATER = 88                   # the bridge's piers stand in the water here
TOWN_X0, TOWN_X1 = 232, 346     # Lakeshire on the bank at the bridge's end
FALL_X = 606                    # the waterfall

# Cliff groups: (seed, base, [(x0, x1, top), ...]) painted back to front, so each group is a tall main mass with
# lower shoulders standing in front of it.
NEAR = [(7101, 100, [(-66, -4, 42), (-54, 26, 26), (2, 38, 54)]),
        (7102, 100, [(346, 394, 46), (360, 438, 22), (420, 454, 52)]),
        (7103, 100, [(556, 642, 30), (626, 666, 50)]),
        (7104, 100, [(776, 828, 50), (790, 860, 34), (852, 880, 46)])]
MIDS = [(7111, 82, [(194, 300, 44), (262, 336, 52)]),
        (7112, 82, [(412, 500, 40), (470, 548, 50)]),
        (7113, 82, [(640, 720, 52), (684, 776, 44)]),
        (7114, 82, [(858, 940, 42), (920, 980, 54)]),
        (7115, 82, [(-6, 50, 54), (30, 94, 48)])]


def paint_butte(st, pts, x0, x1, top, base, field, ero, seed, mat=RROCK, tone=118, face=(0.26, 0.66), rim_k=0.4,
                haze=None, outline=0.0, gully=None):
    """A butte from its outline: strata, erosion flutes and buttresses, a lit left face, a shaded right face, gold
    rims."""
    m = st.poly(st.m(), pts)
    faces = hprof(st, [(x0, x1, lambda u: 128 + 34 * (1 - smoothstep(0.0, face[0], u))
                        - 46 * smoothstep(face[1], min(1.0, face[1] + 0.12), u))])
    terms = [(field, 0.55), (ero, 0.85), faces, st.grain(seed, 8)]
    if gully is not None:
        terms.append((gully, 0.9))
    sh = shade(st, m, base=tone, bev=2.2, bev_k=0.8, light=LIGHT, top=14, bottom=-34, y0=top, y1=base, terms=terms)
    put(st, m, mat, sh, outline=outline, outline_col=(10, 4, 4), outline_a=0.6)
    # Fissures down the faces, off the seam.
    rnd = random.Random(seed + 1)
    fis = st.m()
    for _ in range(int((x1 - x0) / 12)):
        fx = rnd.uniform(x0 + 6, x1 - 6)
        if fx % st.W < 7 or fx % st.W > st.W - 7:
            continue
        fy = top + rnd.uniform(1, (base - top) * 0.3)
        pts_f = [(fx, fy)]
        for _ in range(rnd.randint(3, 6)):
            fx += rnd.uniform(-1.2, 1.2)
            fy += rnd.uniform(3, 8)
            pts_f.append((fx, min(fy, base)))
        st.line(fis, pts_f, rnd.uniform(0.45, 0.8))
    st.img.alpha_composite(tinted(mul(blur(fis, P(0.25)), m), (10, 4, 4), 0.6))
    if rim_k:
        rim(st, m, 1.0, 0, SUN, rim_k)
        rim(st, m, 0, 1.0, SUN, rim_k * 0.55)
    if haze:
        st.img.alpha_composite(tinted(m, haze[0], haze[1]))
    return m


def paint_keep(st):
    """Stonewatch Keep, far off on a pine hill: a curtain wall, the tall square keep tower with corbels and
    merlons, a round turret with a slate cone, a lower tower and a pennant."""
    rnd = random.Random(SEED + 30)
    pts = []
    for i in range(41):
        x = 78 + 136 * i / 40
        u = (x - KEEP_X) / 68
        pts.append((x, 84 - 30 * max(0.0, 1 - u * u) ** 0.7))
    pts = jagged(rnd, pts, rounds=2, amp=0.7)
    hill = st.poly(st.m(), pts + [(214, 92), (78, 92)])
    trees = st.m()
    for _ in range(46):
        x = rnd.uniform(84, 208)
        u = (x - KEEP_X) / 68
        ytop = 84 - 30 * max(0.0, 1 - u * u) ** 0.7
        if abs(x - KEEP_X) < 26 and rnd.random() < 0.8:
            continue
        pine(st, trees, rnd, x, ytop + rnd.uniform(2, 12), rnd.uniform(5, 9), rnd.uniform(1.6, 2.4))
    hn = st.noise(60, 8, SEED + 31, octaves=3, amp=0.8)
    put(st, hill, HILL, shade(st, hill, base=120, bev=2.0, bev_k=0.6, light=LIGHT, top=10, bottom=-26, y0=54, y1=84,
                              terms=[(hn, 0.6), st.grain(SEED + 32, 8)]))
    put(st, trees, PINE, shade(st, trees, base=118, bev=0.8, bev_k=1.0, light=LIGHT, terms=[st.grain(SEED + 33, 12)]))
    rim(st, union(hill, trees), 0.8, 0, SUN, 0.22)
    x = KEEP_X
    wall, roof, dark, lit, pole, flag = (st.m() for _ in range(6))
    st.rect(wall, x - 22, 49, x + 22, 58)
    for k in range(15):
        st.rect(wall, x - 22 + k * 3, 47.4, x - 20.4 + k * 3, 49.2)
    st.rect(wall, x - 7, 28, x + 7, 58)
    st.rect(wall, x - 8.3, 26.5, x + 8.3, 29)
    for k in range(6):
        st.rect(wall, x - 8.3 + k * 3.1, 24.2, x - 6.6 + k * 3.1, 26.8)
    st.rect(wall, x - 19, 38, x - 12.5, 58)
    st.poly(roof, [(x - 20.5, 38.6), (x - 15.75, 29.5), (x - 11, 38.6)])
    st.rect(wall, x + 13, 41, x + 21, 58)
    for k in range(3):
        st.rect(wall, x + 13 + k * 2.9, 39.2, x + 14.6 + k * 2.9, 41.2)
    st.rect(dark, x - 3.6, 33, x - 2.6, 37.5)
    st.rect(dark, x + 2.6, 40, x + 3.6, 44.5)
    st.rect(dark, x - 16.2, 43, x - 15.3, 46.5)
    st.poly(dark, [(x + 7.5, 58), (x + 7.5, 53.5), (x + 9.5, 51.8), (x + 11.5, 53.5), (x + 11.5, 58)])
    st.rect(lit, x - 0.6, 46.5, x + 0.6, 49.5)
    st.rect(lit, x + 16.6, 46, x + 17.6, 48.5)
    st.rect(pole, x - 0.3, 17.5, x + 0.3, 24.5)
    st.poly(flag, [(x + 0.3, 18), (x + 6.5, 19.2), (x + 0.3, 21.2)])
    blocks = st.noise(300, 30, SEED + 34, octaves=1, amp=0.6)
    put(st, wall, STONE_G, shade(st, wall, base=124, bev=1.0, bev_k=1.2, light=LIGHT, terms=[(blocks, 0.5)]),
        outline=0.4, outline_col=(10, 10, 16), outline_a=0.6)
    put(st, roof, [(0, (6, 8, 16)), (80, (22, 30, 46)), (128, (36, 46, 68)), (255, (100, 116, 146))],
        shade(st, roof, base=124, bev=0.8, bev_k=1.3, light=LIGHT))
    st.img.alpha_composite(tinted(dark, (8, 8, 14), 0.9))
    st.img.alpha_composite(tinted(pole, (20, 18, 20)))
    st.img.alpha_composite(tinted(flag, (40, 56, 110)))
    allm = union(wall, roof, flag)
    st.img.alpha_composite(tinted(allm, (60, 66, 88), 0.3))
    rim(st, allm, 0.7, 0, SUN, 0.45)
    rim(st, allm, 0, 0.7, SUN, 0.2)
    st.img = add_light(st.img, lit, WINDOW, 0.8)
    st.img = add_light(st.img, blur(lit, P(1.5)), (255, 140, 60), 0.5)


def paint_town(st):
    """Lakeshire on its bank at the bridge's end: a stone quay, timber-framed houses with steep red tile roofs
    (gables and long sides), the town hall with its little tower, dark pines between and a few lit windows."""
    rnd = random.Random(SEED + 40)
    bank = st.poly(st.m(), [(TOWN_X0 - 12, BR_WATER + 1), (TOWN_X0 - 6, 83), (TOWN_X0 + 10, 81.5),
                            (TOWN_X1 - 30, 80.5), (TOWN_X1 + 6, 80), (TOWN_X1 + 10, 96), (TOWN_X0 - 12, 96)])
    quay = st.rect(st.m(), TOWN_X0 - 9, 84.5, TOWN_X1 + 8, BR_WATER + 1)
    trees = st.m()
    for tx in (246, 268, 300, 318, 338):
        pine(st, trees, rnd, tx + rnd.uniform(-3, 3), 80, rnd.uniform(10, 16), rnd.uniform(2.6, 3.6))
    put(st, trees, PINE, shade(st, trees, base=112, bev=0.8, bev_k=1.0, light=LIGHT, terms=[st.grain(SEED + 41, 12)]))
    put(st, bank, HILL, shade(st, bank, base=110, bev=1.0, bev_k=0.6, light=LIGHT, terms=[st.grain(SEED + 42, 10)]))
    courses = profile_v(st.size, P(84.5), P(BR_WATER + 1), lambda u: 128 + 24 * math.sin(u * math.pi * 2 * 2.5))
    put(st, quay, STONE_G, shade(st, quay, base=104, bev=0.8, bev_k=1.0, light=LIGHT, top=10, bottom=-20, y0=84.5,
                                 y1=BR_WATER + 1, terms=[(courses, 0.6), st.grain(SEED + 43, 14)]))
    # (x, w, wall_h, roof_h, base, gable facing us)
    houses = [(246, 15, 8, 8, 81.5, False), (262, 11, 7, 8, 81, True), (291, 13, 7, 7, 81, True),
              (306, 17, 7, 7, 81.5, False), (326, 12, 7, 7, 81, True),
              (236, 12, 6, 7, 84.5, True), (250, 17, 7, 6, 84.5, False), (274, 20, 9, 7, 84.5, False),
              (297, 12, 6, 7, 84.5, True), (311, 16, 7, 6, 84.5, False), (330, 13, 6, 7, 84.5, True)]
    hall_x = 280
    for i, (x, w, wh, rh, b, gable) in enumerate(houses):
        wall, roof, beam, win, lit = (st.m() for _ in range(5))
        st.rect(wall, x, b - wh, x + w, b)
        if gable:
            st.poly(wall, [(x, b - wh + 0.2), (x + w / 2, b - wh - rh + 1.6), (x + w, b - wh + 0.2)])
            st.line(roof, [(x - 1.6, b - wh + 1.2), (x + w / 2, b - wh - rh), (x + w + 1.6, b - wh + 1.2)], 1.5)
            st.line(beam, [(x + w / 2, b - wh - rh + 2), (x + w / 2, b)], 0.5)
        else:
            st.poly(roof, [(x - 1.8, b - wh + 0.6), (x + w + 1.8, b - wh + 0.6), (x + w - 1.2, b - wh - rh),
                           (x + 1.2, b - wh - rh)])
            st.line(beam, [(x + w * 0.33, b - wh), (x + w * 0.33, b)], 0.45)
            st.line(beam, [(x + w * 0.66, b - wh), (x + w * 0.66, b)], 0.45)
        st.line(beam, [(x + 0.3, b - wh), (x + 0.3, b)], 0.5)
        st.line(beam, [(x + w - 0.3, b - wh), (x + w - 0.3, b)], 0.5)
        st.line(beam, [(x, b - wh * 0.5), (x + w, b - wh * 0.5)], 0.45)
        st.line(beam, [(x, b - wh + 0.3), (x + w, b - wh + 0.3)], 0.5)
        wx = x + w * rnd.uniform(0.2, 0.6)
        tgt = lit if rnd.random() < 0.4 else win
        st.rect(tgt, wx, b - wh * 0.42, wx + 1.4, b - wh * 0.42 + 1.6)
        if i == 7:
            # The town hall: a small square bell tower with a pointed roof.
            st.rect(wall, hall_x + 6, b - wh - 14, hall_x + 11, b - wh)
            st.poly(roof, [(hall_x + 5, b - wh - 13.6), (hall_x + 8.5, b - wh - 20), (hall_x + 12, b - wh - 13.6)])
            st.rect(win, hall_x + 7.8, b - wh - 11, hall_x + 9.2, b - wh - 8.5)
        put(st, wall, PLASTER, shade(st, wall, base=112, bev=0.7, bev_k=1.0, light=LIGHT,
                                     terms=[st.grain(SEED + 44 + i, 10)]), outline=0.3, outline_col=(14, 8, 6),
            outline_a=0.6)
        st.img.alpha_composite(tinted(mul(beam, wall), (24, 14, 10), 0.85))
        put(st, roof, TILE, shade(st, roof, base=128, bev=0.8, bev_k=1.2, light=LIGHT,
                                  terms=[st.grain(SEED + 60 + i, 12)]), outline=0.35, outline_col=(16, 4, 3),
            outline_a=0.7, shadow=(0.6, 0.8, 0.6, 0.5))
        st.img.alpha_composite(tinted(win, (14, 10, 12), 0.9))
        st.img = add_light(st.img, lit, WINDOW, 0.75)
        st.img = add_light(st.img, blur(lit, P(1.6)), (255, 140, 60), 0.35)
        rim(st, union(wall, roof), 0.6, 0, SUN, 0.35)
    allm = union(bank, quay, trees)
    rim(st, allm, 0, 0.7, SUN, 0.2)


def paint_bridge(st):
    """Lakeshire's bridge: a long deck on round arches over the lake, stone piers with cutwaters, a coped parapet,
    voussoir rings round the arches and three lamp posts."""
    n = 12
    pitch = (BR_X1 - BR_X0 - 6) / n
    piers = [BR_X0 + 3 + i * pitch for i in range(n + 1)]
    spring, rise, deck = 81.5, 4.6, 72.5
    body, holes, ring, ring_in, cut, cope, lamp, glass = (st.m() for _ in range(8))
    st.rect(body, BR_X0, deck, BR_X1, BR_WATER)
    for a, b in zip(piers, piers[1:]):
        cx, half = (a + b) / 2, (b - a) / 2 - 2.1
        st.rect(holes, cx - half, spring, cx + half, BR_WATER + 2)
        st.ellipse(holes, cx, spring, half, rise)
        st.ellipse(ring, cx, spring, half + 1.4, rise + 1.4)
        st.ellipse(ring_in, cx, spring, half, rise)
    for px in piers:
        st.poly(cut, [(px - 2.6, BR_WATER), (px + 2.6, BR_WATER), (px + 2.2, BR_WATER - 3), (px, BR_WATER - 4.5),
                      (px - 2.2, BR_WATER - 3)])
    st.rect(cope, BR_X0 - 1, deck - 2.2, BR_X1 + 1, deck)
    for lx in (BR_X0 + 44, BR_X0 + 106, BR_X0 + 168):
        st.rect(lamp, lx - 0.4, deck - 8, lx + 0.4, deck - 2)
        st.rect(lamp, lx - 1.1, deck - 9.6, lx + 1.1, deck - 9)
        st.rect(glass, lx - 0.8, deck - 9, lx + 0.8, deck - 7.2)
    stone = union(sub(body, holes), cut)
    courses = profile_v(st.size, P(deck), P(spring), lambda u: 128 + 22 * math.sin(u * math.pi * 2 * 3.5))
    blocks = st.noise(260, 24, SEED + 51, octaves=1, amp=0.7)
    put(st, stone, STONE_G, shade(st, stone, base=108, bev=1.0, bev_k=1.0, light=LIGHT, top=8, bottom=-26, y0=deck,
                                  y1=BR_WATER, terms=[(courses, 0.6), (blocks, 0.4), st.grain(SEED + 52, 10)]),
        outline=0.3, outline_col=(10, 10, 12), outline_a=0.5)
    vous = mul(sub(ring, ring_in), stone)
    st.img.alpha_composite(tinted(vous, (150, 140, 124), 0.22))
    st.img.alpha_composite(tinted(blur(sub(ring_in, offset(ring_in, 0, P(1.2))), P(0.3)), (8, 8, 10), 0.4))
    put(st, cope, STONE_G, shade(st, cope, base=136, bev=0.6, bev_k=1.0, light=LIGHT))
    st.img.alpha_composite(tinted(lamp, (14, 12, 12)))
    # Under the deck, in the arch soffits, it is dark.
    st.img.alpha_composite(tinted(mul(stone, profile_v(st.size, P(spring - 2), P(BR_WATER), lambda u: 255 * u)),
                                  (8, 10, 16), 0.35))
    allm = union(stone, cope)
    st.img.alpha_composite(tinted(allm, (58, 60, 80), 0.24))
    rim(st, allm, 0, 0.8, SUN, 0.4)
    rim(st, allm, 0.8, 0, SUN, 0.3)
    st.img = add_light(st.img, glass, WINDOW, 0.7)
    st.img = add_light(st.img, blur(glass, P(1.5)), (255, 150, 70), 0.4)


def paint_fall(st):
    """The waterfall off the third cliff: a ribbon of streaked water down the face into a mist at the lake."""
    x = FALL_X
    rib = st.poly(st.m(), [(x - 2.2, 36), (x + 2.6, 36), (x + 3.2, 60), (x + 4.4, 98), (x - 3.6, 98), (x - 2.8, 60)])
    streak = st.noise(int(st.W * 0.9), 2, SEED + 71, octaves=2, amp=1.0)
    sh = shade(st, rib, base=150, bev=0.8, bev_k=1.0, light=LIGHT, top=10, bottom=-30, y0=36, y1=98,
               terms=[(streak, 1.0)])
    put(st, rib, [(0, (16, 26, 34)), (90, (52, 72, 86)), (150, (100, 120, 130)), (210, (150, 164, 168)),
                  (255, (190, 196, 192))], sh)
    st.img.alpha_composite(tinted(blur(rib, P(1.2)), (110, 126, 134), 0.18))
    mist = radial(st, x, 97, 14, 4, 4)
    st.img.alpha_composite(tinted(mist, (116, 126, 132), 0.45))


def make_redridge_far():
    st = Strip(1024, 128)
    W = st.W
    # The sky: dusty teal above, a peach-gold band low behind the buttes.
    st.img = sky_column(st, [(0, (13, 19, 30)), (16, (19, 27, 40)), (32, (32, 40, 52)), (46, (60, 58, 64)),
                             (56, (108, 86, 74)), (66, (134, 102, 78)), (78, (124, 96, 76)), (128, (100, 80, 70))])
    warm = radial(st, 40, 70, 260, 50, 50)
    st.img = add_light(st.img, warm, (40, 26, 14), 0.5)
    # Long flat clouds, violet-grey, their undersides lit gold.
    cn = st.noise(14, 10, SEED + 1, octaves=4, amp=1.0)
    band = profile_v(st.size, P(8), P(54), lambda u: 255 * math.sin(math.pi * u) ** 0.9)
    stretch = cn.resize((st.size[0], st.size[1] // 3)).resize(st.size, Image.BICUBIC)
    cm = blur(mul(stretch.point(lambda v: int(clamp((v - 140) * 5, 0, 255))), band), P(0.8))
    st.img.alpha_composite(tinted(cm, (60, 58, 72), 0.55))
    under = sub(cm, offset(cm, 0, P(-1.8)))
    st.img = add_light(st.img, blur(under, P(0.7)), (150, 104, 70), 0.5)

    # The distant range: buttes and a low ridge under them, hazed into the sky.
    rnd = random.Random(SEED + 2)
    far = st.poly(st.m(), wavy(W, 72, [(2.0, 3, 0.4), (1.2, 7, 2.0), (0.6, 15, 1.0)]) + [(W + 8, 120), (-8, 120)])
    x = 10.0
    while x < W - 20:
        w = rnd.uniform(40, 110)
        st.poly(far, butte(rnd, x, x + w, rnd.uniform(52, 63), 84, steps=2, talus=0.3, jag=0.6))
        x += w * rnd.uniform(0.55, 0.95)
    field_far = to_strip(st, strata(W, 128, SEED + 3, gap=(1.5, 3.5), amp=20))
    put(st, far, RHAZE, shade(st, far, base=124, bev=2.0, bev_k=0.5, light=LIGHT, top=16, bottom=-22, y0=50, y1=84,
                              terms=[(field_far, 0.4), (st.noise(40, 6, SEED + 4, 3, 0.7), 0.4)]))
    rim(st, far, 0.8, 0, SUN, 0.22)
    st.img.alpha_composite(tinted(mul(far, profile_v(st.size, P(60), P(84), lambda u: 255 * u)), (120, 92, 80), 0.22))

    # Stonewatch Keep on its hill.
    paint_keep(st)

    # The middle buttes, rising from the far shore.
    field = to_strip(st, strata(W, 128, SEED + 5, gap=(2.0, 5.5), amp=20, ledge_k=0.3))
    ero = st.noise(int(W * 0.35), 3, SEED + 6, octaves=2, amp=0.9)
    gully = st.noise(int(W * 0.07), 2, SEED + 16, octaves=2, amp=1.0)
    for seed, base, masses in MIDS:
        r = random.Random(seed)
        for k, (x0, x1, top) in enumerate(masses):
            paint_butte(st, butte(r, x0, x1, top, base, steps=r.choice((2, 3)), jag=1.0, bench=(1.5, 7.0)),
                        x0, x1, top, base, field, ero, seed + 10 * k, tone=112 - 4 * k, rim_k=0.3,
                        haze=((84, 60, 66), 0.36 - 0.04 * k), gully=gully)

    # Lake Everstill: the sky and the far shore mirrored in it.
    lake = st.rect(st.m(), -8, LAKE_Y, W + 8, 132)
    above = st.img.copy()
    put(st, lake, WATER, shade(st, lake, base=150, bev=0, top=0, bottom=-60, y0=LAKE_Y, y1=118,
                               terms=[(st.noise(30, 12, SEED + 7, 3, 0.6), 0.3)]))
    mirror(st, above, LAKE_Y, 40, lake, k=0.75, tint_a=0.4, smear=1.0, seed=SEED + 8)
    shore = st.rect(st.m(), -8, LAKE_Y - 0.6, W + 8, LAKE_Y + 0.6)
    st.img.alpha_composite(tinted(blur(shore, P(0.4)), (150, 124, 100), 0.3))

    # Lakeshire, then its bridge.
    with layer(st) as town:
        paint_town(st)
    mirror(st, town.img, 87, 12, lake, k=0.7, tint_a=0.45, smear=0.6, seed=SEED + 9)
    st.img.alpha_composite(town.img)
    with layer(st) as bridge:
        paint_bridge(st)
    mirror(st, bridge.img, BR_WATER, 16, lake, k=0.8, tint_a=0.4, smear=0.5, seed=SEED + 10)
    st.img.alpha_composite(bridge.img)
    foam = st.m()
    st.rect(foam, BR_X0 + 2, BR_WATER - 0.4, BR_X1 - 2, BR_WATER + 0.5)
    st.img.alpha_composite(tinted(blur(foam, P(0.4)), (120, 130, 136), 0.3))

    # A pine islet in the lake.
    with layer(st) as islet:
        r = random.Random(SEED + 11)
        rock = st.poly(st.m(), jagged(r, [(474, 95), (482, 89), (494, 87), (508, 88), (520, 95)], rounds=3, amp=1.0))
        trees = st.m()
        for tx, th in ((484, 14), (493, 19), (501, 15), (510, 11)):
            pine(st, trees, r, tx, 89.5, th, th * 0.24)
        put(st, trees, PINE, shade(st, trees, base=112, bev=0.8, bev_k=1.0, light=LIGHT,
                                   terms=[st.grain(SEED + 12, 12)]))
        put(st, rock, RROCK, shade(st, rock, base=110, bev=1.2, bev_k=1.0, light=LIGHT, terms=[(field, 0.6)]))
        rim(st, union(rock, trees), 0.8, 0, SUN, 0.3)
    mirror(st, islet.img, 94, 12, lake, k=0.7, tint_a=0.45, smear=0.6, seed=SEED + 13)
    st.img.alpha_composite(islet.img)

    # The near cliffs, standing in the lake, and the waterfall off the third.
    with layer(st) as near:
        for seed, base, masses in NEAR:
            r = random.Random(seed)
            for k, (x0, x1, top) in enumerate(masses):
                narrow = x1 - x0 < 50
                pts = butte(r, x0, x1, top, base, steps=2 if narrow else r.choice((3, 4)), jag=1.2,
                            bench=(1.0, 3.0) if narrow else (1.5, 6.5))
                if seed == 7103 and k == 0:
                    # A notch in the cap where the fall pours over.
                    pts = [(px, py + (5.0 * max(0.0, 1 - abs(px - FALL_X) / 7.0) if py < top + 3 else 0))
                           for px, py in pts]
                paint_butte(st, pts, x0, x1, top, base, field, ero, seed + 10 * k, tone=114 - 3 * k, rim_k=0.42,
                            outline=0.4, face=(0.22 + 0.06 * k, 0.62), gully=gully)
                if seed == 7103 and k == 0:
                    paint_fall(st)
                # Pines along the cap.
                tm = st.m()
                for _ in range(0 if narrow else int((x1 - x0) / 10)):
                    tx = r.uniform(x0 + 9, x1 - 9)
                    if tx % W < 6 or tx % W > W - 6:
                        continue
                    pine(st, tm, r, tx, top + r.uniform(1.5, 3.0), r.uniform(4, 8), r.uniform(1.4, 2.2))
                put(st, tm, PINE, shade(st, tm, base=114, bev=0.8, bev_k=1.0, light=LIGHT,
                                        terms=[st.grain(seed + 3, 12)]))
                rim(st, tm, 0.8, 0, SUN, 0.25)
            # Clumps of pines at the group's foot.
            tm = st.m()
            gx0, gx1 = min(a for a, _, _ in masses), max(b for _, b, _ in masses)
            for _ in range(int((gx1 - gx0) / 30)):
                cx = r.uniform(gx0 + 8, gx1 - 8)
                for _ in range(r.randint(2, 4)):
                    tx = cx + r.uniform(-6, 6)
                    if tx % W < 6 or tx % W > W - 6:
                        continue
                    th = r.uniform(8, 17)
                    pine(st, tm, r, tx, base - r.uniform(0, 3), th, th * r.uniform(0.2, 0.26))
            put(st, tm, PINE, shade(st, tm, base=112, bev=0.8, bev_k=1.0, light=LIGHT, terms=[st.grain(seed + 4, 12)]))
            rim(st, tm, 0.8, 0, SUN, 0.25)
    mirror(st, near.img, 99, 12, lake, k=0.75, tint_a=0.45, smear=0.6, seed=SEED + 14)
    st.img.alpha_composite(near.img)

    # Glints on the water on the sun's side, and a soft shade over the top of the sky.
    gl = st.noise(int(W / 6), int(128 * 0.9), SEED + 15, octaves=2, amp=1.0)
    gl = gl.point(lambda v: int(clamp((v - 168) * 8, 0, 255)))
    gate = mul(mul(radial(st, 60, 92, 220, 14, 30), profile_v(st.size, P(LAKE_Y + 1), P(104), lambda u: 255 * (1 - u))),
               lake)
    st.img = add_light(st.img, mul(blur(gl, P(0.3)), gate), (180, 150, 110), 0.35)
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(30), lambda u: 255 * (1 - u) ** 1.5), (8, 10, 18), 0.5))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Redridge: mid

GROUND_Y = 104
BASE = GROUND_Y + 3
INLET0, INLET1 = 66, 252        # the reedy inlet where the dock and the boat sit


def ground_y(W, x):
    xx = x % W
    dip = smoothstep(INLET0, INLET0 + 16, xx) * (1 - smoothstep(INLET1 - 16, INLET1, xx))
    return GROUND_Y + wave(W, x, [(0.8, 5, 0.3), (0.5, 13, 1.7)]) + 6.5 * dip


def boulders(st, m, rnd, x0, x1, base, h):
    """A heap of angular sandstone blocks: the tallest, tilted slabs at the back, lower ones in front, each with
    its flat top catching the light (the front blocks erase the tops they cover)."""
    n = max(2, int((x1 - x0) / 11) + 1)
    specs = []
    for i in range(n):
        u = (i + 0.5) / n
        bh = h * rnd.uniform(0.55, 1.0) * (0.55 + 0.45 * math.sin(math.pi * u))
        specs.append((bh, x0 + (x1 - x0) * u + rnd.uniform(-3, 3), rnd.uniform(0.7, 1.0) * (x1 - x0) / n + bh * 0.3))
    specs.sort(key=lambda s: -s[0])
    for j, (bh, cx, bw) in enumerate(specs):
        tilt = rnd.uniform(-0.16, 0.16) * bw
        yb = base + 1
        lt = (cx - bw * 0.36 + rnd.uniform(0, 1.2), yb - bh + tilt)
        rt = (cx + bw * 0.36 - rnd.uniform(0, 1.2), yb - bh - tilt)
        md = ((lt[0] + rt[0]) / 2 + rnd.uniform(-1, 1), (lt[1] + rt[1]) / 2 - rnd.uniform(0, 1.2))
        pts = [(cx - bw / 2 - 1, yb), (cx - bw * 0.46, yb - bh * rnd.uniform(0.45, 0.7)),
               (lt[0] - 1.2, lt[1] + 1.6), lt, md, rt, (rt[0] + 1.2, rt[1] + 1.8),
               (cx + bw * 0.47, yb - bh * rnd.uniform(0.3, 0.6)), (cx + bw / 2 + 1, yb)]
        st.poly(m["rock"], pts)
        st.poly(m["hgt"], pts, fill=int(100 + 150 * j / max(1, len(specs) - 1)))
        st.poly(m["rtop"], pts, fill=0)
        st.poly(m["rtop"], [lt, md, rt, (rt[0] - 1.0, rt[1] + 1.4), (lt[0] + 1.0, lt[1] + 1.4)])
        if bh > 8 and rnd.random() < 0.7:
            fx = cx + rnd.uniform(-bw * 0.25, bw * 0.25)
            st.line(m["crack"], [(fx, md[1] + 1.5), (fx + rnd.uniform(-1.5, 1.5), md[1] + bh * 0.5),
                                 (fx + rnd.uniform(-2, 2), yb - 1)], 0.45)


def house_long(st, m, x0, x1, b, wh, rh, chim):
    """A Lakeshire house, long side on: stone footing, plastered walls in a dark timber frame with braces, two
    windows (one lit), a plank door, and a red tile roof with a ridge cap and a stone chimney."""
    w = x1 - x0
    st.rect(m["found"], x0 - 0.5, b - 4, x1 + 0.5, b + 0.5)
    st.rect(m["wall"], x0, b - wh, x1, b - 4)
    top = b - wh
    posts = [x0 + w * k / 4 for k in range(5)]
    for px in posts:
        st.rect(m["beam"], px - 1.1, top, px + 1.1, b - 4)
    for yy in (top + 0.6, top + wh * 0.48, b - 4.6):
        st.rect(m["beam"], x0, yy - 0.9, x1, yy + 0.9)
    for k in (0, 3):
        a, c = posts[k], posts[k + 1]
        st.line(m["beam"], [(a + 1, b - 5), (c - 1, top + wh * 0.48 + 1)], 1.3)
    st.rect(m["win"], posts[1] + 3, top + 4, posts[2] - 3, top + wh * 0.48 - 2.5)
    st.rect(m["lit"], posts[2] + 3, top + 4, posts[3] - 3, top + wh * 0.48 - 2.5)
    st.rect(m["door"], posts[2] - 4, top + wh * 0.48 + 2.5, posts[2] + 4, b - 4.6)
    st.poly(m["roof"], [(x0 - 5, top + 1.5), (x1 + 5, top + 1.5), (x1 + 1.5, top - rh), (x0 - 1.5, top - rh)])
    y = top - rh + 2.2
    j = 0
    while y < top + 1.2:
        st.line(m["tiles"], [(x0 - 6, y), (x1 + 6, y)], 0.55)
        xx = x0 - 4 + (j % 2) * 1.7
        while xx < x1 + 4:
            st.line(m["tiles"], [(xx, y - 2.4), (xx, y)], 0.35)
            xx += 3.4
        y += 2.6
        j += 1
    st.rect(m["ridge"], x0 - 2, top - rh - 1.2, x1 + 2, top - rh + 0.6)
    st.rect(m["chim"], chim - 3, top - rh - 9, chim + 3, top - rh + 3)
    st.rect(m["chim"], chim - 3.8, top - rh - 10.5, chim + 3.8, top - rh - 8.5)


def house_gable(st, m, x0, x1, b, wh, rh):
    """A Lakeshire house, gable end on: the timbered gable with an X brace, an upper window, a door, and the red
    tile roof's two edges overhanging the walls."""
    w = x1 - x0
    cx = (x0 + x1) / 2
    top = b - wh
    st.rect(m["found"], x0 - 0.5, b - 4, x1 + 0.5, b + 0.5)
    st.rect(m["wall"], x0, top, x1, b - 4)
    st.poly(m["wall"], [(x0, top + 0.5), (cx, top - rh + 3), (x1, top + 0.5)])
    for px in (x0 + 1, x0 + w * 0.5, x1 - 1):
        st.rect(m["beam"], px - 1.1, top, px + 1.1, b - 4)
    for yy in (top + 0.5, top + wh * 0.5, b - 4.6):
        st.rect(m["beam"], x0, yy - 0.9, x1, yy + 0.9)
    st.line(m["beam"], [(x0 + 2, top - 1), (cx, top - rh + 6)], 1.2)
    st.line(m["beam"], [(x1 - 2, top - 1), (cx, top - rh + 6)], 1.2)
    st.line(m["beam"], [(cx - w * 0.22, top - 1), (cx + w * 0.22, top - rh * 0.45)], 1.0)
    st.line(m["beam"], [(cx + w * 0.22, top - 1), (cx - w * 0.22, top - rh * 0.45)], 1.0)
    st.rect(m["lit"], cx - 3.2, top - rh * 0.4 - 3, cx + 3.2 - 1.6, top - 2.5)
    st.rect(m["win"], x0 + 4, top + 4, cx - 4, top + wh * 0.5 - 3)
    st.rect(m["door"], cx + 3, top + wh * 0.5 + 2, x1 - 4, b - 4.6)
    for sgn in (-1, 1):
        ex = cx + sgn * (w / 2 + 5)
        st.poly(m["roof"], [(cx, top - rh - 1.5), (ex, top + 3.5), (ex - sgn * 4.5, top + 4.6), (cx, top - rh + 4)])
    for k in range(1, 6):
        u = k / 6
        for sgn in (-1, 1):
            ax, ay = cx + sgn * (w / 2 + 5) * u, top - rh - 1.5 + (rh + 5) * u
            st.line(m["tiles"], [(ax, ay), (ax - sgn * 4.2, ay + 1.6)], 0.4)


def wanted_board(st, m, x, b):
    """Lakeshire's wanted board: two posts, a little plank roof and pinned notices (no lettering)."""
    for px in (x, x + 18):
        st.rect(m["post"], px - 1.1, b - 30, px + 1.1, b + 0.5)
    st.rect(m["board"], x - 2.5, b - 26, x + 20.5, b - 12)
    st.poly(m["post"], [(x - 4.5, b - 29), (x + 22.5, b - 29), (x + 20.5, b - 32), (x - 2.5, b - 32)])
    st.rect(m["paper"], x + 0.5, b - 24.5, x + 7.5, b - 15)
    st.rect(m["paper"], x + 9.5, b - 24, x + 17.5, b - 14)
    st.ellipse(m["ink"], x + 4, b - 21.5, 1.6, 1.9)
    st.rect(m["ink"], x + 1.8, b - 18.2, x + 6.2, b - 17.6)
    st.rect(m["ink"], x + 1.8, b - 16.6, x + 6.2, b - 16.1)
    for k in range(4):
        st.rect(m["ink"], x + 10.8, b - 22.5 + k * 2, x + 16.2, b - 22 + k * 2)


def dock(st, m, x0, x1, deck):
    """A plank dock along the inlet: deck boards on posts, cross braces, a taller mooring post at the end."""
    st.rect(m["deck"], x0, deck, x1, deck + 2.4)
    x = x0 + 1.5
    while x < x1:
        st.line(m["gaps"], [(x, deck + 0.2), (x, deck + 2.2)], 0.35)
        x += 2.8
    posts = [x0 + 2 + k * (x1 - x0 - 4) / 5 for k in range(6)]
    for px in posts:
        st.rect(m["post"], px - 1.0, deck - 1.2, px + 1.0, deck + 11)
    for a, c in zip(posts, posts[1:]):
        st.line(m["post"], [(a, deck + 3), (c, deck + 8)], 0.8)
    st.rect(m["post"], x1 - 3.2, deck - 6, x1 - 1.0, deck + 11)
    st.ellipse(m["rope"], x1 - 2.1, deck - 3.6, 1.8, 0.8)


def rowboat(st, m, x, wl, k=1.2):
    """A small rowboat moored at the dock: plank hull with a raised bow, a gunwale and a pale painted stripe, an
    oar shipped across it."""
    def q(dx, dy):
        return (x + dx * k, wl + dy * k)
    st.poly(m["hull"], [q(0, -5.5), q(26, -6.2), q(33, -8.5), q(31.5, -4), q(26, 0.6), q(6, 0.8), q(1, -2)])
    st.line(m["gunwale"], [q(0, -5.5), q(26, -6.2), q(33, -8.5)], 0.9 * k)
    st.line(m["stripe"], [q(0.6, -3.9), q(26, -4.5), q(31.8, -6.4)], 0.9 * k)
    st.line(m["gaps"], [q(1.8, -1.6), q(26, -2.1), q(30.5, -3.0)], 0.35)
    st.line(m["oar"], [q(5, -9.5), q(25, -5.2)], 0.8)
    st.ellipse(m["oar"], *q(3.4, -9.9), 2.4, 0.9)


def palisade(st, m, rnd, x0, x1, b):
    """The Blackrock palisade: sharpened logs lashed in two bands, a skull on one stake, a banner pole and a
    spiked barricade of crossed stakes in front."""
    x = x0
    tops = []
    while x <= x1:
        h = rnd.uniform(27, 36)
        lean = rnd.uniform(-1.2, 1.2)
        if x < x0 + 4:
            lean, h = -4.0, 24
        hw = rnd.uniform(2.0, 2.6)
        st.poly(m["stake"], [(x - hw, b + 1), (x + hw, b + 1), (x + hw * 0.92 + lean, b - h + 4),
                             (x + lean, b - h), (x - hw * 0.92 + lean, b - h + 4)])
        st.ellipse(m["stake_hgt"], x + lean * 0.5, b - h * 0.5, hw * 0.6, h * 0.5, fill=int(rnd.uniform(140, 255)))
        tops.append((x + lean, b - h))
        x += hw * 2 + rnd.uniform(0.4, 1.2)
    for yy in (b - 10, b - 22):
        st.line(m["lash"], wavy(st.W, yy, [(0.6, 9, 0.4)], step=3, x0=x0 - 2, x1=x1 + 2), 1.1)
    sx, sy = tops[len(tops) // 4]
    st.ellipse(m["skull"], sx, sy - 2.0, 2.8, 2.5)
    st.rect(m["skull"], sx - 1.6, sy - 0.2, sx + 1.6, sy + 1.6)
    st.ellipse(m["sockets"], sx - 1.1, sy - 1.6, 0.75, 0.8)
    st.ellipse(m["sockets"], sx + 1.1, sy - 1.6, 0.75, 0.8)
    for cx in (x0 + 22, x0 + 64, x1 - 30):
        for sgn in (-1, 1):
            st.poly(m["spike"], [(cx - 0.9, b + 1), (cx + 0.9, b + 1), (cx + sgn * 13 + 0.6, b - 14),
                                 (cx + sgn * 14.5, b - 16.5), (cx + sgn * 13 - 0.9, b - 14.6)])
        st.rect(m["spike"], cx - 15, b - 6.2, cx + 15, b - 4.4)


def blackrock_banner(st, m, x, top, w, h):
    """A dark red banner on a crossbar: ragged hem, a black ring and the clan's black mountain inside it."""
    st.rect(m["pole"], x - 1.2, top - 2, x + 1.2, BASE + 1)
    st.poly(m["pole"], [(x - 2, top - 2), (x, top - 6), (x + 2, top - 2)])
    st.rect(m["pole"], x - w / 2 - 3, top + 1, x + w / 2 + 3, top + 3)
    y0 = top + 3
    cloth = [(x - w / 2, y0), (x + w / 2, y0), (x + w / 2 + 0.5, y0 + h - 2), (x + w / 2 - 3, y0 + h + 1),
             (x + w / 4, y0 + h - 3), (x, y0 + h + 2), (x - w / 4, y0 + h - 2.5), (x - w / 2 + 2.5, y0 + h + 0.5),
             (x - w / 2 - 0.5, y0 + h - 3)]
    st.poly(m["cloth"], cloth)
    cy = y0 + h * 0.42
    st.ellipse(m["ring"], x, cy, w * 0.36, w * 0.36)
    st.ellipse(m["ring_in"], x, cy, w * 0.29, w * 0.29)
    r = w * 0.26
    st.poly(m["mark"], [(x - r, cy + r * 0.5), (x - r * 0.45, cy - r * 0.35), (x - r * 0.15, cy + r * 0.05),
                        (x + r * 0.2, cy - r * 0.85), (x + r * 0.55, cy - r * 0.1), (x + r * 0.7, cy - r * 0.3),
                        (x + r, cy + r * 0.5)])


def make_redridge_mid():
    st = Strip(1024, 128)
    W = st.W
    field = to_strip(st, strata(W, 128, SEED + 200, gap=(2.0, 4.5), amp=26))
    ero = st.noise(int(W * 0.4), 3, SEED + 201, octaves=2, amp=0.9)

    # Water in the inlet (the lake behind shows above it), with ripples.
    water = st.rect(st.m(), INLET0 - 4, GROUND_Y - 6, INLET1 + 4, 116)
    water = mul(water, profile_v(st.size, P(GROUND_Y - 6), P(GROUND_Y - 1), lambda u: 255 * smoothstep(0, 1, u)))
    water = mul(water, hprof(st, [(INLET0 - 4, INLET1 + 4, lambda u: 128 + 127 * min(1.0, smoothstep(0, 0.1, u),
                                                                                     smoothstep(0, 0.1, 1 - u)))]))
    water = water.point(lambda v: int(clamp((v - 2) * 1.0, 0, 255)))
    rip = st.noise(int(W / 40), 60, SEED + 202, octaves=2, amp=1.0)
    put(st, water, WATER, shade(st, water, base=118, bev=0, top=6, bottom=-30, y0=GROUND_Y - 6, y1=114,
                                terms=[(rip, 0.4)]))
    lines = rip.point(lambda v: int(clamp((v - 160) * 6, 0, 255)))
    st.img = add_light(st.img, mul(blur(lines, P(0.3)), water), (90, 104, 112), 0.35)

    # The ground: red earth with an olive grass top.
    g = st.poly(st.m(), [(x, ground_y(W, x)) for x in range(-8, W + 9, 3)] + [(W + 8, 140), (-8, 140)])
    pebs = stones(st, SEED + 203, 120, GROUND_Y + 1, 126, 0.7, 1.8)
    sh = shade(st, g, base=106, bev=2.0, bev_k=1.0, light=LIGHT, top=18, bottom=-34, y0=GROUND_Y - 3, y1=128,
               terms=[(st.noise(60, 4, SEED + 204, 3, 0.9), 0.8), st.grain(SEED + 205, 8),
                      (bevel(pebs, P(1.0), 1.2, light=LIGHT), 0.35)])
    put(st, g, REDDIRT, sh, shadow=(0, -1.5, 3, 0.5))
    wet = mul(g, sub(offset(water, 0, P(1.5)), offset(water, 0, P(5))))
    st.img.alpha_composite(tinted(blur(wet, P(1)), (10, 8, 10), 0.4))

    rnd = random.Random(SEED + 206)
    # Dock and boat (low: the bridge behind must stay clear).
    dm = {k: st.m() for k in ("deck", "gaps", "post", "rope", "hull", "gunwale", "stripe", "oar")}
    dock(st, dm, 122, 198, GROUND_Y - 2.5)
    rowboat(st, dm, 200, GROUND_Y + 4.5)
    st.line(dm["rope"], [(196, GROUND_Y - 4.5), (210, GROUND_Y - 1.5), (232, GROUND_Y - 2.6)], 0.5)
    refl = union(dm["post"], dm["hull"])
    rf = mul(offset(refl, 0, P(2)), water)
    st.img.alpha_composite(tinted(blur(mul(rf, profile_v(st.size, P(GROUND_Y + 3), P(GROUND_Y + 12),
                                                         lambda u: 255 * (1 - u))), P(0.6)), (6, 10, 14), 0.45))
    vgrain = streaks(st, SEED + 207, vertical=True, density=2.2)
    hgrain = streaks(st, SEED + 208, vertical=False, density=2.0)
    put(st, dm["post"], LOG, shade(st, dm["post"], base=110, bev=0.8, bev_k=1.2, light=LIGHT, terms=[(vgrain, 0.6)]),
        outline=0.4, outline_col=(6, 4, 3))
    put(st, dm["deck"], WOOD, shade(st, dm["deck"], base=134, bev=0.6, bev_k=1.0, light=LIGHT,
                                    terms=[(hgrain, 0.7)]), outline=0.4, outline_col=(6, 4, 3),
        shadow=(0.5, 2, 1.5, 0.6))
    st.img.alpha_composite(tinted(mul(dm["gaps"], dm["deck"]), (8, 5, 3), 0.8))
    st.img.alpha_composite(tinted(dm["rope"], (80, 66, 46), 0.8))
    put(st, dm["hull"], WOOD_DARK, shade(st, dm["hull"], base=120, bev=1.4, bev_k=1.2, light=LIGHT, top=14,
                                         bottom=-30, y0=GROUND_Y - 4, y1=GROUND_Y + 5, terms=[(hgrain, 0.6)]),
        outline=0.5, outline_col=(5, 3, 2))
    st.img.alpha_composite(tinted(mul(dm["gaps"], dm["hull"]), (6, 4, 3), 0.7))
    put(st, mul(dm["stripe"], dm["hull"]), PLASTER, shade(st, dm["stripe"], base=120, bev=0,
                                                           terms=[st.grain(SEED + 228, 16)]))
    put(st, dm["gunwale"], WOOD, shade(st, dm["gunwale"], base=150, bev=0))
    put(st, dm["oar"], WOOD, shade(st, dm["oar"], base=136, bev=0.4, light=LIGHT), outline=0.3, outline_col=(6, 4, 3))

    # Reeds and cattails at the inlet's ends.
    reeds, heads = st.m(), st.m()
    for x0, x1, n in ((INLET0 + 2, INLET0 + 34, 22), (INLET1 - 30, INLET1 - 2, 18), (110, 122, 6)):
        for _ in range(n):
            x = rnd.uniform(x0, x1)
            yb = ground_y(W, x) + rnd.uniform(0, 2)
            h = rnd.uniform(6, 12)
            tx = x + rnd.uniform(-1.5, 1.5)
            st.line(reeds, [(x, yb), (tx, yb - h)], 0.45)
            if rnd.random() < 0.35:
                st.ellipse(heads, tx, yb - h + 1.4, 0.7, 1.6)

    # Rocks: low ones by the water, bigger outcrops further on.
    rk = {k: st.m() for k in ("rock", "hgt", "rtop", "crack")}
    for x0, x1, h in ((38, 62, 9), (256, 290, 11), (294, 314, 7), (518, 568, 22), (648, 718, 27), (726, 748, 10),
                      (996, 1016, 8)):
        boulders(st, rk, rnd, x0, x1, BASE + rnd.uniform(-0.5, 1), h)
    rocks = rk["rock"]

    # Lakeshire's houses.
    hm = {k: st.m() for k in ("found", "wall", "beam", "win", "lit", "door", "roof", "tiles", "ridge", "chim")}
    house_long(st, hm, 340, 398, BASE, 30, 22, 386)
    house_gable(st, hm, 414, 466, BASE, 28, 24)

    # Pines.
    fm = {k: st.m() for k in ("fir", "trunk")}
    fhgt = st.m()
    for x, h, w in ((30, 78, 17), (488, 52, 12), (582, 74, 16), (606, 56, 13), (762, 66, 15), (1004, 44, 10)):
        fir(st, fm, fhgt, rnd, x, BASE + 1, h, w)

    # The wanted board.
    wm = {k: st.m() for k in ("post", "board", "paper", "ink")}
    wanted_board(st, wm, 500, BASE + 1)

    # The Blackrock palisade and banner.
    pm = {k: st.m() for k in ("stake", "stake_hgt", "lash", "skull", "sockets", "spike", "pole", "cloth", "ring",
                              "ring_in", "mark")}
    palisade(st, pm, random.Random(SEED + 209), 828, 994, BASE)
    blackrock_banner(st, pm, 934, 44, 24, 36)

    # Contact shadows of everything standing on the ground.
    solid = union(rocks, hm["found"], fm["trunk"], wm["post"], pm["stake"], pm["spike"], pm["pole"])
    foot = mul(solid, profile_v(st.size, P(BASE - 10), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.85), (0, 0, 0)))

    put(st, rocks, RROCK, shade(st, rocks, base=112, bev=1.0, bev_k=0.8, light=LIGHT, top=6, bottom=-26,
                                y0=BASE - 26, y1=BASE, terms=[(bevel(rk["hgt"], P(0.8), 1.6, light=LIGHT), 0.9),
                                                              (field, 0.6), (ero, 0.6), st.grain(SEED + 210, 10)]),
        outline=0.5, outline_col=(8, 3, 3))
    put(st, mul(rk["rtop"], rocks), RROCK, shade(st, rk["rtop"], base=158, bev=0, terms=[st.grain(SEED + 227, 12)]))
    st.img.alpha_composite(tinted(mul(blur(rk["crack"], P(0.2)), rocks), (8, 3, 3), 0.75))

    # Houses.
    put(st, hm["chim"], STONE_G, shade(st, hm["chim"], base=112, bev=1.0, bev_k=1.2, light=LIGHT,
                                       terms=[(st.noise(200, 20, SEED + 211, 2, 1.0), 0.6)]),
        outline=0.4, outline_col=(6, 5, 5))
    plaster_n = st.noise(120, 16, SEED + 212, octaves=3, amp=0.7)
    put(st, hm["wall"], PLASTER, shade(st, hm["wall"], base=112, bev=0.8, bev_k=1.0, light=LIGHT, top=8, bottom=-14,
                                       y0=BASE - 52, y1=BASE, terms=[(plaster_n, 0.5), st.grain(SEED + 213, 8)]),
        outline=0.5, outline_col=(10, 7, 5))
    put(st, hm["found"], STONE_G, shade(st, hm["found"], base=100, bev=0.8, bev_k=1.2, light=LIGHT,
                                        terms=[(st.noise(260, 6, SEED + 214, 1, 1.0), 0.7)]),
        outline=0.4, outline_col=(6, 5, 5))
    put(st, hm["beam"], WOOD_DARK, shade(st, hm["beam"], base=108, bev=0.6, bev_k=1.2, light=LIGHT,
                                         terms=[(vgrain, 0.5)]), outline=0.3, outline_col=(6, 4, 3))
    st.img.alpha_composite(tinted(hm["win"], (16, 14, 18), 0.95))
    st.img.alpha_composite(tinted(hm["lit"], (110, 64, 28)))
    st.img.alpha_composite(tinted(blur(sub(hm["lit"], grow(hm["lit"], -2)), P(0.2)), (30, 20, 14), 0.6))
    put(st, hm["door"], WOOD, shade(st, hm["door"], base=104, bev=0.6, bev_k=1.0, light=LIGHT,
                                    terms=[(vgrain, 0.8)]), outline=0.4, outline_col=(6, 4, 3))
    roof_n = st.noise(80, 10, SEED + 215, octaves=3, amp=0.8)
    put(st, hm["roof"], TILE, shade(st, hm["roof"], base=124, bev=1.2, bev_k=1.2, light=LIGHT, top=14, bottom=-18,
                                    y0=BASE - 56, y1=BASE - 26, terms=[(roof_n, 0.5), st.grain(SEED + 216, 12)]),
        outline=0.5, outline_col=(14, 4, 3), shadow=(1.0, 2.0, 1.5, 0.6))
    st.img.alpha_composite(tinted(mul(hm["tiles"], hm["roof"]), (30, 6, 4), 0.6))
    put(st, hm["ridge"], TILE, shade(st, hm["ridge"], base=110, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.4,
        outline_col=(14, 4, 3))

    # Firs.
    put(st, fm["trunk"], LOG, shade(st, fm["trunk"], base=96, bev=0.6, light=LIGHT, terms=[(vgrain, 0.6)]))
    needles = st.noise(int(W * 0.5), 40, SEED + 217, octaves=2, amp=1.0)
    put(st, fm["fir"], PINE, shade(st, fm["fir"], base=116, bev=1.6, bev_k=1.0, light=LIGHT,
                                   terms=[(bevel(fhgt, P(0.9), 1.4, light=LIGHT), 0.8), (needles, 0.4),
                                          st.grain(SEED + 218, 14)]),
        outline=0.4, outline_col=(2, 5, 5))

    # The wanted board.
    put(st, wm["post"], LOG, shade(st, wm["post"], base=110, bev=0.7, bev_k=1.2, light=LIGHT, terms=[(vgrain, 0.6)]),
        outline=0.4, outline_col=(6, 4, 3))
    put(st, wm["board"], WOOD, shade(st, wm["board"], base=108, bev=0.8, bev_k=1.0, light=LIGHT,
                                     terms=[(hgrain, 0.7)]), outline=0.4, outline_col=(6, 4, 3))
    put(st, wm["paper"], BONE, shade(st, wm["paper"], base=124, bev=0.5, bev_k=1.0, light=LIGHT,
                                     terms=[st.grain(SEED + 219, 10)]), shadow=(0.6, 0.6, 0.6, 0.5))
    st.img.alpha_composite(tinted(mul(wm["ink"], wm["paper"]), (36, 24, 18), 0.75))

    # The palisade.
    put(st, pm["stake"], LOG, shade(st, pm["stake"], base=112, bev=1.0, bev_k=1.2, light=LIGHT, top=10, bottom=-26,
                                    y0=BASE - 36, y1=BASE, terms=[(bevel(pm["stake_hgt"], P(1.0), 1.0, light=LIGHT),
                                                                   0.5), (vgrain, 0.7), st.grain(SEED + 220, 10)]),
        outline=0.5, outline_col=(5, 3, 2))
    st.img.alpha_composite(tinted(mul(pm["stake"], profile_v(st.size, P(BASE - 37), P(BASE - 30),
                                                             lambda u: 255 * (1 - u))), (150, 124, 90), 0.25))
    put(st, mul(pm["lash"], pm["stake"]), LEATHER, shade(st, pm["lash"], base=124, bev=0.4, light=LIGHT))
    put(st, pm["skull"], BONE, shade(st, pm["skull"], base=124, bev=0.9, bev_k=1.4, light=LIGHT), outline=0.4,
        outline_col=(6, 5, 4))
    st.img.alpha_composite(tinted(pm["sockets"], (6, 4, 4)))
    put(st, pm["pole"], LOG, shade(st, pm["pole"], base=104, bev=0.6, bev_k=1.2, light=LIGHT, terms=[(vgrain, 0.5)]),
        outline=0.4, outline_col=(5, 3, 2))
    folds = st.noise(int(W / 3), 2, SEED + 221, octaves=2, amp=1.0)
    put(st, pm["cloth"], BANNER, shade(st, pm["cloth"], base=120, bev=1.0, bev_k=1.0, light=LIGHT, top=8, bottom=-20,
                                       y0=44, y1=84, terms=[(folds, 0.8), st.grain(SEED + 222, 10)]),
        outline=0.5, outline_col=(6, 2, 2), shadow=(1.5, 1.5, 1.5, 0.5))
    st.img.alpha_composite(tinted(mul(sub(pm["ring"], pm["ring_in"]), pm["cloth"]), (12, 8, 8), 0.9))
    st.img.alpha_composite(tinted(mul(pm["mark"], pm["cloth"]), (12, 8, 8), 0.92))
    put(st, pm["spike"], LOG, shade(st, pm["spike"], base=104, bev=0.7, bev_k=1.2, light=LIGHT,
                                    terms=[st.grain(SEED + 223, 12)]), outline=0.4, outline_col=(5, 3, 2),
        shadow=(1.5, 1.5, 1.2, 0.5))

    # Grass and reeds along the ground's top, in front of the props' feet.
    gm = st.m()
    tufts(st, gm, random.Random(SEED + 224), 280, 0, W, GROUND_Y - 1, GROUND_Y + 5, 3, 7)
    gm = sub(gm, mul(water, profile_v(st.size, P(GROUND_Y), P(GROUND_Y + 4), lambda u: 255)))
    put(st, gm, GRASS, shade(st, gm, base=116, bev=0, top=20, bottom=-20, y0=GROUND_Y - 8, y1=GROUND_Y + 5,
                             terms=[st.grain(SEED + 225, 18)]))
    put(st, reeds, GRASS, shade(st, reeds, base=104, bev=0, terms=[st.grain(SEED + 226, 16)]))
    put(st, heads, LEATHER, shade(st, heads, base=110, bev=0.3, light=LIGHT))

    # Light: a dusky violet ambient, a warm low key from the left; window light round the lit panes.
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.4 + 0.6 * u))
    lt = light_rgb(st, (100, 92, 106), [(key, (76, 58, 40), 0.6)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    solidA = A.point(lambda v: 255 if v > 200 else 0)
    rim(st, solidA, 1.2, 0, SUN, 0.34)
    rim(st, mul(solidA, profile_v(st.size, P(GROUND_Y - 4), P(GROUND_Y - 2), lambda u: 255 * (1 - u))),
        0, 1.0, SUN, 0.12)
    st.img = add_light(st.img, hm["lit"], WINDOW, 0.55)
    st.img = add_light(st.img, mul(blur(hm["lit"], P(3)), A), (255, 140, 60), 0.35)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Redridge: floor

ROAD0, ROAD1 = 26.0, 51.0       # the red dirt road (stage 114..139)
RUT_B, RUT_F = 30.0, 46.0       # wheel ruts


def make_redridge_floor():
    st = Strip(512, 128)
    W = st.W
    # The opaque ground under everything: red earth.
    g = st.poly(st.m(), wavy(W, FLOOR_LIP, [(0.8, 3, 0.4), (0.5, 8, 2.0), (0.3, 19, 1.0)], step=3) +
                [(W + 8, 132), (-8, 132)])
    sh = shade(st, g, base=100, bev=2.0, bev_k=1.0, light=LIGHT, top=10, bottom=-10, y0=FLOOR_LIP, y1=WALK_Y,
               terms=[(st.noise(48, 6, SEED + 301, 3, 0.9), 0.8), st.grain(SEED + 302, 9)])
    put(st, g, REDDIRT, sh, shadow=(0, -2, 3, 0.6))
    # The road: packed red dirt with soft wavy edges.
    road = st.poly(st.m(), wavy(W, ROAD0, [(0.8, 3, 0.2), (0.5, 7, 1.4)]) +
                   wavy(W, ROAD1, [(0.9, 2, 2.2), (0.5, 9, 0.6)])[::-1])
    road = blur(road, P(1.2))
    dn = st.noise(40, 8, SEED + 303, octaves=4, amp=0.9)
    sh = shade(st, road, base=128, bev=0, top=10, bottom=-14, y0=ROAD0, y1=ROAD1,
               terms=[(dn, 0.6), st.grain(SEED + 304, 10)])
    put(st, road, REDDIRT, sh)
    for y, t, seed in ((RUT_B, 1.5, 5), (RUT_F, 2.2, 3)):
        terms = [(0.7, 2, seed), (0.4, 5, seed * 0.7)]
        groove = st.line(st.m(), wavy(W, y, terms), t)
        lip = st.line(st.m(), wavy(W, y + t * 0.75, terms), t * 0.45)
        st.img.alpha_composite(tinted(blur(groove, P(0.6)), (8, 4, 3), 0.7))
        st.img.alpha_composite(tinted(blur(lip, P(0.5)), (130, 90, 62), 0.22))
    # Flat stones worn into the road, thickest round the feet line.
    rnd = random.Random(SEED + 305)
    flat_st = st.m()
    for _ in range(44):
        x = rnd.uniform(6, W - 6)
        y = FEET_ROW + 1 + rnd.gauss(0, 3.6)
        r = rnd.uniform(1.4, 3.2)
        st.ellipse(flat_st, x, y, r * rnd.uniform(1.4, 2.2), r * rnd.uniform(0.42, 0.58))
    flat_st = mul(flat_st, road)
    pebs = stones(st, SEED + 306, 40, ROAD0 + 1.5, ROAD1 - 1.5, 0.4, 0.9)
    put(st, flat_st, SLAB, shade(st, flat_st, base=118, bev=0.8, bev_k=1.0, light=LIGHT,
                                 terms=[st.grain(SEED + 307, 12)]), shadow=(0.4, 0.8, 0.6, 0.45))
    put(st, pebs, SLAB, shade(st, pebs, base=118, bev=0.6, bev_k=1.4, light=LIGHT, terms=[st.grain(SEED + 308, 14)]),
        shadow=(0.5, 0.5, 0.5, 0.35))
    # Grass: a back verge (its blades reach above the lip), a little between the ruts, a front verge.
    grass = st.m()
    rnd = random.Random(SEED + 309)
    tufts(st, grass, rnd, 170, 0, W, FLOOR_LIP + 1, ROAD0 + 1, 3, 7, clear=5)
    tufts(st, grass, rnd, 14, 0, W, RUT_B + 6, RUT_F - 4, 1.5, 3, blades=(2, 4), clear=5)
    tufts(st, grass, rnd, 130, 0, W, ROAD1 - 1, WALK_Y + 1, 3, 6, clear=5)
    put(st, grass, GRASS, shade(st, grass, base=114, bev=0, terms=[st.grain(SEED + 310, 22)]))

    # The rocky front band: bedded red slabs half sunk in the earth, scrub and pebbles.
    front = st.rect(st.m(), -2, WALK_Y - 1, W + 2, 132)
    put(st, front, REDDIRT, shade(st, front, base=112, bev=0, terms=[(st.noise(30, 10, SEED + 311, 3, 0.9), 0.7),
                                                                     st.grain(SEED + 312, 8)]))
    slabs, slab_h, cracks = st.m(), st.m(), st.m()
    rnd = random.Random(SEED + 313)
    items = []
    for _ in range(44):
        y = rnd.uniform(WALK_Y + 3, 127)
        rx = rnd.uniform(5, 12) * (0.7 + 0.9 * (y - WALK_Y) / (128 - WALK_Y))
        items.append((y, rnd.uniform(rx + 6, W - rx - 6), rx))
    items.sort()
    for y, x, rx in items:
        ry = rx * rnd.uniform(0.26, 0.4)
        n = rnd.randint(6, 8)
        pts = []
        for k in range(n):
            a = 2 * math.pi * k / n + rnd.uniform(-0.3, 0.3)
            rr = rnd.uniform(0.72, 1.06)
            pts.append((x + math.cos(a) * rx * rr, y + math.sin(a) * ry * rr))
        st.poly(slabs, pts)
        st.poly(slab_h, pts, fill=int(rnd.uniform(110, 250)))
        if rnd.random() < 0.55:
            cx = x + rx * rnd.uniform(-0.4, 0.4)
            st.line(cracks, [(cx, y - ry * 0.8), (cx + rnd.uniform(-2, 2), y), (cx + rnd.uniform(-2, 2), y + ry * 0.7)],
                    0.4)
    put(st, slabs, SLAB, shade(st, slabs, base=122, bev=1.0, bev_k=1.2, light=LIGHT,
                               terms=[(bevel(slab_h, P(0.6), 1.2, light=LIGHT), 0.7),
                                      (st.noise(120, 30, SEED + 314, 2, 0.8), 0.5), st.grain(SEED + 315, 10)]),
        shadow=(0.6, 1.0, 1.0, 0.55))
    st.img.alpha_composite(tinted(mul(cracks, slabs), (8, 4, 3), 0.7))
    scrub = st.m()
    tufts(st, scrub, random.Random(SEED + 316), 170, 0, W, WALK_Y + 2, 126, 2.5, 7, clear=5)
    put(st, scrub, GRASS, shade(st, scrub, base=124, bev=0, terms=[st.grain(SEED + 317, 20)]))
    peb2 = stones(st, SEED + 318, 90, WALK_Y + 2, 126, 0.5, 1.4)
    put(st, peb2, SLAB, shade(st, peb2, base=120, bev=0.6, bev_k=1.4, light=LIGHT), shadow=(0.4, 0.5, 0.5, 0.4))
    edge = st.rect(st.m(), -2, WALK_Y - 1.5, W + 2, WALK_Y + 1.5)
    st.img.alpha_composite(tinted(blur(edge, P(1.5)), (4, 3, 3), 0.5))

    # Light: a dusky ambient, a warm low key on the road, the front falling into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (94, 86, 100), [(key, (150, 112, 80), 0.95)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    rim(st, grass, 0.8, 0, SUN, 0.22, gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, A), (4, 3, 6), 0.3))
    return st.finish(transparent=True)


JOBS = [
    ("redridge_far", make_redridge_far),
    ("redridge_mid", make_redridge_mid),
    ("redridge_floor", make_redridge_floor),
]
