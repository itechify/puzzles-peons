"""Elwynn Forest (#60): an evening forest along the Goldshire road, Northshire Abbey far off in the valley.

Layer          Size      y    Speed  Contents
elwynn_far     1024x128   0   0.25   opaque: a dusk sky (deep blue-violet to a faint warm horizon) over hazy hills,
                                     two depths of oak and pine silhouettes with a horizon rim, and Northshire
                                     Abbey (pale stone, blue-slate roofs, a few lit windows) small and far in a
                                     clearing at x 100..170. Its bottom rows hide behind mid.
elwynn_mid     1024x128   0   0.6    transparent: big oaks (bark trunks, leafy canopy clumps), a split-rail fence,
                                     two iron lamp posts with warm light, a signpost, barrels, a hay cart and
                                     bushes on a grassy strip (y 104+).
elwynn_floor    512x128  88   1.0    transparent rows 0..20 (grass tips), then a grass verge, the Goldshire road
                                     (packed dirt, two wheel ruts, a worn band of cobbles under the feet line)
                                     and a dark grassy front band with stones, flowers and fallen leaves that
                                     darkens toward the bottom, where the intents sit.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

# ---------------------------------------------------------------- materials (128 = base tone)

GRASS = [(0, (4, 7, 5)), (60, (13, 21, 13)), (128, (32, 44, 27)), (180, (56, 68, 38)), (230, (92, 100, 60)),
         (255, (136, 140, 96))]
LEAF = [(0, (3, 6, 7)), (60, (10, 18, 15)), (128, (24, 38, 26)), (180, (46, 60, 36)), (225, (84, 94, 56)),
        (255, (134, 136, 92))]
BARK = [(0, (6, 5, 5)), (60, (22, 18, 16)), (128, (48, 40, 34)), (180, (78, 66, 54)), (230, (120, 104, 84)),
        (255, (164, 148, 124))]
ROAD = [(0, (8, 6, 5)), (60, (28, 22, 17)), (128, (58, 47, 36)), (180, (90, 75, 57)), (230, (130, 112, 88)),
        (255, (172, 152, 124))]
COBBLE = [(0, (6, 6, 8)), (60, (24, 23, 26)), (128, (54, 52, 54)), (180, (88, 84, 82)), (225, (128, 122, 114)),
          (255, (176, 168, 156))]
HAY = [(0, (14, 10, 4)), (60, (44, 34, 14)), (128, (88, 70, 32)), (180, (124, 102, 52)), (230, (164, 140, 80)),
       (255, (200, 180, 120))]
ABBEY = [(0, (24, 24, 34)), (90, (70, 70, 84)), (128, (104, 102, 112)), (180, (138, 134, 138)),
         (230, (172, 164, 160)), (255, (204, 194, 184))]
SLATE = [(0, (6, 8, 16)), (80, (22, 30, 48)), (128, (38, 50, 76)), (190, (64, 82, 114)), (255, (110, 130, 164))]
WINDOW = (255, 186, 96)
DUSK = (150, 120, 130)      # the horizon glow's colour, for rims

SEED = 1100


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
                    u = smoothstep(0, 1, (t - y0) / (y1 - y0))
                    c = mix(c0, c1, u)
                    break
        cp[0, y] = tuple(int(v) for v in c)
    return col.resize(st.size)


def rim(m, dy=1.2, dx=0.0):
    """The edge of mask m that faces up (or along (dx, dy) reversed): m minus m shifted."""
    return sub(m, offset(m, P(dx), P(dy)))


# ---------------------------------------------------------------- silhouettes

def pine(st, m, rnd, x, base, h, w):
    """A fir: stacked drooping tiers with ragged tips, a short trunk."""
    n = max(4, int(h / 7))
    right, left = [], []
    top = base - h
    for i in range(1, n + 1):
        u = i / n
        y = top + h * 0.9 * u
        wi = w * (0.18 + 0.82 * u ** 0.85) * rnd.uniform(0.85, 1.12)
        right += [(x + wi, y + rnd.uniform(0, 1.5)), (x + wi * 0.45, y - h * 0.9 / n * 0.35)]
        left += [(x - wi * rnd.uniform(0.9, 1.1), y + rnd.uniform(0, 1.5)), (x - wi * 0.45, y - h * 0.9 / n * 0.35)]
    pts = [(x, top)] + right + [(x + 1.6, base), (x - 1.6, base)] + left[::-1]
    st.poly(m, pts)


def oak(st, m, rnd, x, base, h, w):
    """A broad crown of overlapping puffs on a short trunk."""
    st.rect(m, x - w * 0.07, base - h * 0.45, x + w * 0.07, base)
    for _ in range(int(14 + w * 1.4)):
        a = rnd.uniform(0, 2 * math.pi)
        d = math.sqrt(rnd.random())
        cx = x + math.cos(a) * d * w * 0.44
        cy = base - h * 0.6 + math.sin(a) * d * h * 0.34
        r = rnd.uniform(0.06, 0.14) * w
        st.ellipse(m, cx, cy, r * 1.1, r)
    # Small leaf clusters round the rim break the outline up, more of them on top.
    for _ in range(int(10 + w * 0.6)):
        a = rnd.uniform(math.pi * 0.95, math.pi * 2.05)
        cx = x + math.cos(a) * w * rnd.uniform(0.5, 0.56)
        cy = base - h * 0.6 + math.sin(a) * h * rnd.uniform(0.38, 0.44)
        r = rnd.uniform(0.03, 0.06) * w
        st.ellipse(m, cx, cy, r * 1.2, r)


def treeline(st, seed, base, h0, h1, gaps=(), step=(10, 18), pine_k=0.5, w_k=1.0):
    """A row of oaks and pines across the tile (none inside the gap spans); their tops are h0..h1 above base."""
    rnd = random.Random(seed)
    m = st.m()
    x = rnd.uniform(0, 8)
    while x < st.W:
        if not any(a <= x <= b for a, b in gaps):
            h = rnd.uniform(h0, h1)
            if rnd.random() < pine_k:
                pine(st, m, rnd, x, base + rnd.uniform(-2, 2), h, h * rnd.uniform(0.22, 0.3) * w_k)
            else:
                oak(st, m, rnd, x, base + rnd.uniform(-2, 2), h * 0.85, h * rnd.uniform(0.7, 0.95) * w_k)
        x += rnd.uniform(*step)
    st.rect(m, -2, base, st.W + 2, 130)
    return m


# ---------------------------------------------------------------- the abbey

AB_X = 133          # Northshire Abbey's centre (texels; floor 1 window)


def paint_abbey(st):
    """Northshire Abbey, far and small: a long nave with a slate roof, a bell tower with a spire on the left, a
    lower transept on the right, buttresses and a few lit windows."""
    x = AB_X
    base = 92
    wall = st.m()
    roof = st.m()
    # Nave.
    st.rect(wall, x - 12, base - 17, x + 22, base)
    st.poly(roof, [(x - 14, base - 17), (x - 9, base - 25), (x + 19, base - 25), (x + 24, base - 17)])
    # Transept, right, a gable end facing us.
    st.rect(wall, x + 22, base - 12, x + 34, base)
    st.poly(roof, [(x + 21, base - 12), (x + 28, base - 20), (x + 35, base - 12)])
    # Tower, left: square shaft, belfry, a steep spire.
    st.rect(wall, x - 22, base - 44, x - 10, base)
    st.rect(wall, x - 23.5, base - 46, x - 8.5, base - 43)
    st.poly(roof, [(x - 24, base - 46), (x - 16, base - 66), (x - 8, base - 46)])
    # A small turret at the nave's far end.
    st.rect(wall, x + 18, base - 29, x + 22, base - 17)
    st.poly(roof, [(x + 17, base - 29), (x + 20, base - 35), (x + 23, base - 29)])
    # Buttresses down the nave.
    butt = st.m()
    for bx in (x - 4, x + 5, x + 14):
        st.poly(butt, [(bx - 1.2, base - 15), (bx + 1.2, base - 15), (bx + 2.0, base), (bx - 2.0, base)])
    # Stone: lit from the warm west (left), the shade side cool.
    blocks = st.noise(400, 30, SEED + 21, octaves=1, amp=0.6)
    sh = shade(st, wall, base=120, bev=1.0, bev_k=1.2, light=(-0.9, -0.4), terms=[(blocks, 0.5)])
    put(st, wall, ABBEY, sh, outline=0.4, outline_col=(10, 10, 18), outline_a=0.6)
    put(st, butt, ABBEY, shade(st, butt, base=104, bev=0.6, bev_k=1.4, light=(-0.9, -0.4)))
    sh = shade(st, roof, base=124, bev=1.2, bev_k=1.3, top=18, bottom=-18, y0=base - 66, y1=base - 12,
               light=(-0.8, -0.6))
    put(st, roof, SLATE, sh, outline=0.4, outline_col=(6, 8, 14), outline_a=0.7)
    # Belfry opening and a dark door.
    dark = st.m()
    st.rect(dark, x - 19, base - 41, x - 13, base - 36)
    st.poly(dark, [(x - 18, base), (x - 18, base - 6), (x - 16, base - 8), (x - 14, base - 6), (x - 14, base)])
    st.img.alpha_composite(tinted(dark, (8, 8, 14), 0.9))
    # Haze it back into the distance.
    allm = ImageChops.lighter(ImageChops.lighter(wall, roof), butt)
    st.img.alpha_composite(tinted(allm, (52, 50, 78), 0.38))
    # Lit windows: tall slits on the nave, one in the tower, a round one in the transept gable.
    win = st.m()
    for wx in (x - 8, x + 1, x + 10):
        st.rect(win, wx - 0.9, base - 13, wx + 0.9, base - 7)
        st.ellipse(win, wx, base - 13, 0.9, 0.9)
    st.rect(win, x - 16.8, base - 30, x - 15.2, base - 25)
    st.ellipse(win, x + 28, base - 7, 1.6, 1.6)
    st.img = add_light(st.img, win, WINDOW, 0.85)
    st.img = add_light(st.img, blur(win, P(3)), (255, 140, 60), 1.1)
    # The warm west rims on the roof ridges and the spire.
    st.img = add_light(st.img, mul(blur(rim(roof, 0.8, -0.6), P(0.3)), roof), DUSK, 0.5)
    return allm


# ---------------------------------------------------------------- Elwynn: far

def make_elwynn_far():
    st = Strip(1024, 128)
    W = st.W
    # Dusk sky: deep blue-violet above, a faint warm band low down, with soft cloud bands.
    sky = vstrip_rgb(st, [(0, (14, 14, 32)), (24, (24, 22, 48)), (50, (46, 38, 66)), (70, (84, 62, 72)),
                          (84, (110, 78, 70)), (104, (64, 48, 54))])
    st.img = sky.convert("RGBA")
    clouds = st.noise(10, 3, SEED + 1, octaves=4, amp=1.1)
    band = profile_v(st.size, P(6), P(66), lambda u: 255 * math.sin(math.pi * u) ** 1.4)
    cl = mul(clouds.point(lambda v: int(clamp((v - 132) * 4, 0, 255))), band)
    st.img.alpha_composite(tinted(blur(cl, P(2)), (58, 46, 72), 0.55))
    under = mul(cl, profile_v(st.size, P(30), P(70), lambda u: 255 * u))
    st.img = add_light(st.img, blur(sub(under, offset(under, 0, P(-2))), P(1.5)), (90, 56, 50), 0.5)
    # A few faint stars high up.
    rnd = random.Random(SEED + 2)
    stars = st.m()
    for _ in range(40):
        sx, sy = rnd.uniform(0, W), rnd.uniform(2, 34) ** 1.0
        st.ellipse(stars, sx, sy, 0.35, 0.35, fill=int(rnd.uniform(80, 200)))
    st.img = add_light(st.img, mul(stars, invert_l(blur(cl, P(1)))), (150, 160, 200), 0.6)

    # Hazy hills on the horizon, the farthest treeline on them.
    rnd = random.Random(SEED + 3)
    hills = st.m()
    ctrl = [(x, 80 + 6 * math.sin(x * 2 * math.pi / W * 3 + 0.7) + 3 * math.sin(x * 2 * math.pi / W * 7))
            for x in range(0, W + 1, 32)]
    st.poly(hills, jagged(rnd, ctrl, rounds=3, amp=2.0) + [(W, 130), (0, 130)])
    st.img.alpha_composite(tinted(blur(hills, P(0.6)), (52, 46, 70)))
    farthest = treeline(st, SEED + 4, 86, 8, 16, step=(4, 9), pine_k=0.6)
    st.img.alpha_composite(tinted(blur(farthest, P(0.5)), (44, 40, 64)))
    st.img = add_light(st.img, blur(rim(farthest, 1.0), P(0.6)), DUSK, 0.25)

    # Northshire Abbey in its clearing, then a low hedge of trees round its foot.
    paint_abbey(st)
    near_foot = treeline(st, SEED + 5, 96, 6, 12, step=(5, 10), pine_k=0.3)
    st.img.alpha_composite(tinted(blur(near_foot, P(0.4)), (32, 30, 48)))
    mist = profile_v(st.size, P(78), P(104), lambda u: 255 * math.sin(math.pi * u) ** 1.2)
    st.img.alpha_composite(tinted(mist, (70, 58, 78), 0.22))

    # Two depths of forest: hazy blue-violet, then darker and nearer, with the clearing open round the abbey.
    for k, (seed, base, h0, h1, col, rim_k, gp, pk) in enumerate((
            (SEED + 6, 100, 26, 46, (30, 30, 48), 0.3, [(AB_X - 30, AB_X + 40)], 0.6),
            (SEED + 7, 108, 44, 84, (16, 18, 28), 0.22, [(AB_X - 60, AB_X + 66), (436, 474), (868, 900)], 0.72))):
        m = treeline(st, seed, base, h0, h1, gaps=gp, step=(9, 18) if k else (6, 12), pine_k=pk)
        # Inner volume: puffs catch a little dusk light on their upper edges.
        leafy = st.noise(240, 30, seed + 50, octaves=2, amp=1.0)
        sh = shade(st, m, base=124, bev=3.0, bev_k=1.2, light=(-0.4, -0.9),
                   terms=[(leafy, 0.3), (bevel(leafy, P(0.7), 1.0), 0.5)])
        lay = material(m, [(0, tuple(int(c * 0.5) for c in col)), (128, col),
                           (255, tuple(int(c * 1.8) for c in col))], sh)
        st.img.alpha_composite(lay)
        st.img = add_light(st.img, blur(rim(m, 1.0), P(0.5)), DUSK, rim_k)
        st.img.alpha_composite(tinted(mul(m, profile_v(st.size, P(base - 30), P(base), lambda u: 255 * u)),
                                      (60, 52, 72), 0.18 - 0.08 * k))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Elwynn: mid

GROUND_Y = 104
LAMPS = (272, 938)


def foliage(st, m, hgt, rnd, cx, cy, rx, ry, n, r0, r1):
    """A clump of leaf puffs in the ellipse (cx, cy, rx, ry): its mask and a height map of plateaus (each puff a
    different height, so the bevel lights each one on its own)."""
    for _ in range(n):
        a = rnd.uniform(0, 2 * math.pi)
        d = math.sqrt(rnd.random())
        x = cx + math.cos(a) * d * rx
        y = cy + math.sin(a) * d * ry
        r = rnd.uniform(r0, r1)
        st.ellipse(m, x, y, r * 1.15, r)
        st.ellipse(hgt, x, y, r * 1.15, r, fill=int(rnd.uniform(110, 255)))


def trunk(st, m, x, w, top, base, lean=0.0):
    """A tapering oak trunk with a flared foot and two limbs into the canopy."""
    pts = [(x - w * 0.36 + lean, top), (x + w * 0.36 + lean, top), (x + w * 0.44, base - 14),
           (x + w * 0.62, base - 3), (x + w * 0.9, base + 1), (x - w * 0.9, base + 1), (x - w * 0.6, base - 3),
           (x - w * 0.46, base - 14)]
    st.poly(m, pts)
    st.poly(m, [(x - w * 0.3 + lean, top + 18), (x - w * 0.05 + lean, top + 10), (x - w * 1.6 + lean, top - 8),
                (x - w * 1.8 + lean, top - 4)])
    st.poly(m, [(x + w * 0.1 + lean, top + 8), (x + w * 0.34 + lean, top + 14), (x + w * 1.7 + lean, top - 10),
                (x + w * 1.5 + lean, top - 13)])


def fence(st, fm, rnd, x0, x1, base):
    posts, rails = fm["posts"], fm["rails"]
    n = max(1, int(round((x1 - x0) / 24)))
    xs = [x0 + (x1 - x0) * k / n + (rnd.uniform(-1.5, 1.5) if 0 < k < n else 0) for k in range(n + 1)]
    for x in xs:
        h = rnd.uniform(19, 23)
        st.poly(posts, [(x - 1.6, base - h), (x + 1.4, base - h - 0.8), (x + 1.8, base), (x - 1.8, base)])
    for xa, xb in zip(xs, xs[1:]):
        for yy in (base - 16, base - 8):
            ya, yb = yy + rnd.uniform(-1, 1), yy + rnd.uniform(-1, 1)
            st.poly(rails, [(xa - 2, ya - 1.3), (xb + 2, yb - 1.3), (xb + 2, yb + 1.3), (xa - 2, ya + 1.3)])


def lamp_post(st, lm, x, base):
    """An Elwynn road lamp: a stone foot, an iron post with a collar, an arm scroll and a caged lantern."""
    st.poly(lm["foot"], [(x - 5, base + 1), (x + 5, base + 1), (x + 4, base - 6), (x - 4, base - 6)])
    st.rect(lm["iron"], x - 1.4, 34, x + 1.4, base - 6)
    st.rect(lm["iron"], x - 2.6, base - 14, x + 2.6, base - 11)
    st.rect(lm["iron"], x - 2.4, 52, x + 2.4, 54.5)
    st.line(lm["iron"], [(x - 1, 44), (x - 6, 40), (x - 7, 36), (x - 5, 34)], 0.9)
    st.line(lm["iron"], [(x + 1, 44), (x + 6, 40), (x + 7, 36), (x + 5, 34)], 0.9)
    gy = 25.5
    st.poly(lm["glass"], [(x - 3.6, gy - 1), (x + 3.6, gy - 1), (x + 4.2, gy + 8), (x - 4.2, gy + 8)])
    st.poly(lm["frame"], [(x - 6, gy - 1), (x, gy - 4.5), (x + 6, gy - 1)])
    st.rect(lm["frame"], x - 5.2, gy + 8, x + 5.2, gy + 10)
    st.line(lm["frame"], [(x - 4.4, gy - 1), (x - 5.0, gy + 8)], 0.9)
    st.line(lm["frame"], [(x + 4.4, gy - 1), (x + 5.0, gy + 8)], 0.9)
    st.line(lm["frame"], [(x, gy - 1), (x, gy + 8)], 0.6)
    st.rect(lm["frame"], x - 1.6, gy + 10, x + 1.6, 34.5)


def signpost(st, sm, x, base):
    """A road sign: a post with two arrow boards (one each way) and a cap; carved strokes, no lettering."""
    st.poly(sm["post"], [(x - 1.8, 56), (x + 1.8, 56), (x + 2.1, base), (x - 2.1, base)])
    st.poly(sm["post"], [(x - 2.6, 56), (x, 53), (x + 2.6, 56)])
    st.poly(sm["board"], [(x - 4, 60), (x + 22, 60), (x + 27, 64.5), (x + 22, 69), (x - 4, 69)])
    st.poly(sm["board"], [(x + 4, 72), (x - 18, 71), (x - 23, 75.5), (x - 18, 80), (x + 4, 80)])
    for k in range(4):
        st.line(sm["carve"], [(x + 2 + k * 4.5, 63), (x + 4.5 + k * 4.5, 66)], 0.6)
    for k in range(3):
        st.line(sm["carve"], [(x - 1 - k * 5, 74), (x - 3.5 - k * 5, 77)], 0.6)
    for (nx, ny) in ((x, 64.5), (x, 76)):
        st.ellipse(sm["nails"], nx, ny, 0.8, 0.8)


def hay_cart(st, hm, rnd, x, base):
    """A two-wheeled farm cart heaped with hay, its shafts resting on the ground to the left."""
    w = 56
    bed_y = base - 15
    st.rect(hm["bed"], x, bed_y - 8, x + w, bed_y)
    for k in range(1, 3):
        st.line(hm["gaps"], [(x + 1, bed_y - 8 + k * 2.7), (x + w - 1, bed_y - 8 + k * 2.7)], 0.5)
    for sx in (x + 2, x + w * 0.5, x + w - 2):
        st.rect(hm["frame"], sx - 1.3, bed_y - 12, sx + 1.3, bed_y + 1)
    st.poly(hm["frame"], [(x + 2, bed_y - 2), (x + 5, bed_y + 1), (x - 26, base + 0.5), (x - 28, base - 1.5)])
    for k in range(int(w * 1.1)):
        u = rnd.random()
        hx = x + 1 + (w - 2) * u
        hh = 13 * math.sin(math.pi * u) ** 0.7
        hy = bed_y - 8 - rnd.uniform(0.1, 1.0) * hh
        r = rnd.uniform(1.8, 3.4)
        st.ellipse(hm["hay"], hx, hy, r * 1.4, r)
    for _ in range(26):
        u = rnd.random()
        hx = x + 2 + (w - 4) * u
        hy = bed_y - 9 - 11 * math.sin(math.pi * u) ** 0.7 * rnd.random()
        a = rnd.uniform(-0.9, 0.9)
        st.line(hm["straw"], [(hx, hy), (hx + 4 * math.cos(a), hy - 2.5 * abs(math.sin(a)) - 0.5)], 0.4)
    cx, cy, r = x + w * 0.42, base - 11, 11
    st.ellipse(hm["wheel"], cx, cy, r, r)
    st.ellipse(hm["hole"], cx, cy, r - 2.2, r - 2.2)
    for k in range(8):
        a = k * math.pi / 4 + 0.2
        st.line(hm["spokes"], [(cx, cy), (cx + math.cos(a) * (r - 1.5), cy + math.sin(a) * (r - 1.5))], 1.1)
    st.ellipse(hm["hub"], cx, cy, 2.4, 2.4)


def make_elwynn_mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(SEED + 30)
    # Big oaks first (they stand farthest back on the strip): trunks, then canopy clumps over and round them.
    # (x, trunk width, lean, crown: [(dx, dy, rx, ry, puffs)]). The first tree's crown leans right so the tile's
    # seam column (x 0) stays clear of foliage.
    trees = [(54, 24, 0.0, [(14, 6, 44, 17, 56), (-26, 14, 15, 10, 16), (46, 12, 16, 8, 14)]),
             (470, 30, 2.0, [(-4, 8, 72, 18, 70), (-57, 18, 27, 10, 22), (57, 14, 30, 10, 22)]),
             (806, 22, -2.0, [(-4, 8, 53, 18, 60), (-42, 18, 20, 10, 18), (42, 14, 22, 10, 18)])]
    tm = st.m()
    for x, w, lean, _ in trees:
        trunk(st, tm, x, w, 22, GROUND_Y + 2, lean)
    leaf = st.m()
    lh = st.m()
    for x, w, lean, crown in trees:
        for dx, dy, rx, ry, n in crown:
            foliage(st, leaf, lh, rnd, x + lean + dx, dy, rx, ry, n, 4 if n < 30 else 5, 8 if n < 30 else 10)
    # A thin hanging fringe of leaves along the top between the trees (kept above the abbey's spire).
    for x0, x1 in ((170, 340), (540, 720), (880, 990)):
        k = int((x1 - x0) / 10)
        for i in range(k):
            fx = x0 + (x1 - x0) * (i + rnd.random()) / k
            foliage(st, leaf, lh, rnd, fx, -2, 9, 6, 5, 3, 6)
    # Ground strip with a ragged grassy top.
    g = ground_mask(st, SEED + 31, GROUND_Y, amp=1.6)
    blades = st.m()
    for _ in range(900):
        # Blades keep a few texels off the tile's seam column: a lone blade's edge there reads as a seam step.
        bx = rnd.uniform(2, W - 2)
        by = GROUND_Y + rnd.uniform(-1, 4)
        ln = rnd.uniform(2.5, 6)
        a = rnd.uniform(-0.5, 0.5)
        st.line(blades, [(bx, by), (bx + ln * math.sin(a), by - ln * math.cos(a))], 0.55)
    gall = ImageChops.lighter(g, blades)
    gn = st.noise(70, 4, SEED + 32, octaves=3, amp=0.9)
    sh = shade(st, gall, base=112, bev=1.4, bev_k=0.9, top=24, bottom=-34, y0=GROUND_Y - 4, y1=128,
               terms=[(gn, 0.8), st.grain(SEED + 33, 9), (streaks(st, SEED + 34, True, 2.0), 0.5)])
    put(st, gall, GRASS, sh, shadow=(0, -1.5, 3, 0.5))

    # Bark.
    bark_v = streaks(st, SEED + 35, vertical=True, density=2.2)
    ridges = bark_v.point(lambda v: int(clamp(128 + (v - 128) * 2.2, 0, 255)))
    knots = st.noise(50, 8, SEED + 36, octaves=2, amp=0.8)
    sh = shade(st, tm, base=112, bev=5.0, bev_k=1.3, light=(-0.9, -0.3),
               terms=[(ridges, 0.9), (bevel(ridges, P(0.8), 1.0, light=(-1, 0)), 0.5), (knots, 0.5),
                      st.grain(SEED + 37, 8), profile_v(st.size, P(20), P(GROUND_Y), lambda u: 128 + 10 - 30 * u)])
    put(st, tm, BARK, sh, outline=0.7, outline_col=(4, 4, 6), outline_a=0.8)
    # Moss at the trunks' feet.
    moss = mul(tm, profile_v(st.size, P(GROUND_Y - 14), P(GROUND_Y), lambda u: 255 * u ** 1.5))
    moss = mul(moss, st.noise(120, 10, SEED + 38, 2, 1.0).point(lambda v: int(clamp((v - 120) * 5, 0, 255))))
    st.img.alpha_composite(tinted(moss, (30, 44, 24), 0.7))

    # Props on the strip.
    rnd = random.Random(SEED + 40)
    base = GROUND_Y + 5
    fm = {k: st.m() for k in ("posts", "rails")}
    fence(st, fm, rnd, 296, 416, base)
    fence(st, fm, rnd, 852, 924, base + 1)
    fence(st, fm, rnd, 590, 652, base)
    lm = {k: st.m() for k in ("foot", "iron", "glass", "frame")}
    for lx in LAMPS:
        lamp_post(st, lm, lx, base)
    sm = {k: st.m() for k in ("post", "board", "carve", "nails")}
    signpost(st, sm, 562, base)
    pm = {k: st.m() for k in ("body", "frame", "gaps", "nails", "barrel", "hoops", "lid")}
    barrel(st, pm, 508, base + 1, 18, 24)
    barrel(st, pm, 524, base + 2, 17, 21)
    crate(st, pm, 974, base + 1, 24, 20)
    hm = {k: st.m() for k in ("bed", "gaps", "frame", "hay", "straw", "wheel", "hole", "spokes", "hub")}
    hay_cart(st, hm, random.Random(SEED + 41), 700, base + 1)
    # Bushes: low leafy mounds along the strip, clear of the abbey's span.
    bush = st.m()
    bh = st.m()
    for bx, bw, bht in ((86, 16, 8), (196, 20, 7), (372, 26, 10), (430, 18, 9), (620, 18, 8), (778, 26, 11),
                        (900, 18, 8), (960, 22, 10)):
        foliage(st, bush, bh, rnd, bx, base - bht * 0.6, bw, bht * 0.7, int(bw * 1.2), 2.5, 5)

    # Contact shadows of everything standing on the strip.
    solid = st.m()
    for mm in (fm["posts"], lm["foot"], sm["post"], pm["barrel"], pm["body"], hm["wheel"], hm["frame"], bush, tm):
        solid = ImageChops.lighter(solid, mm)
    foot = mul(solid, profile_v(st.size, P(base - 10), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.9), (0, 0, 0)))

    wood_v = streaks(st, SEED + 42, vertical=True, density=1.6)
    wood_h = streaks(st, SEED + 43, vertical=False, density=1.6)
    put(st, fm["rails"], WOOD_DARK, shade(st, fm["rails"], base=126, bev=0.9, bev_k=1.3,
                                          terms=[(wood_h, 0.8), st.grain(SEED + 44, 8)]), outline=0.6)
    put(st, fm["posts"], WOOD_DARK, shade(st, fm["posts"], base=118, bev=1.0, bev_k=1.4,
                                          terms=[(wood_v, 0.8), st.grain(SEED + 45, 8)]), outline=0.6)
    put(st, sm["post"], WOOD_DARK, shade(st, sm["post"], base=120, bev=1.0, bev_k=1.4, terms=[(wood_v, 0.8)]),
        outline=0.6)
    put(st, sm["board"], WOOD, shade(st, sm["board"], base=112, bev=1.0, bev_k=1.3, terms=[(wood_h, 0.9)]),
        outline=0.6, shadow=(1.5, 1.5, 1.2, 0.6))
    st.img.alpha_composite(tinted(sm["carve"], (14, 9, 5), 0.85))
    st.img.alpha_composite(tinted(sm["nails"], (110, 102, 92), 0.7))
    put(st, pm["barrel"], WOOD, shade(st, pm["barrel"], base=110, bev=3.5, bev_k=1.2, terms=[(wood_v, 0.7)]),
        outline=0.7, outline_col=(8, 5, 2))
    put(st, pm["lid"], WOOD_DARK, shade(st, pm["lid"], base=150, bev=0.8, bev_k=1.0))
    put(st, pm["hoops"], IRON, shade(st, pm["hoops"], base=120, bev=0.8, bev_k=1.6))
    put(st, pm["body"], WOOD, shade(st, pm["body"], base=112, bev=1.2, bev_k=1.0, terms=[(wood_h, 0.8)]),
        outline=0.7)
    st.img.alpha_composite(tinted(pm["gaps"], (14, 8, 4), 0.85))
    put(st, pm["frame"], WOOD_DARK, shade(st, pm["frame"], base=128, bev=1.0, bev_k=1.4, terms=[(wood_v, 0.7)]))
    st.img.alpha_composite(tinted(pm["nails"], (120, 112, 104), 0.7))
    # The hay cart.
    put(st, hm["bed"], WOOD, shade(st, hm["bed"], base=108, bev=1.0, bev_k=1.2, terms=[(wood_h, 0.8)]),
        outline=0.7)
    st.img.alpha_composite(tinted(hm["gaps"], (12, 8, 4), 0.85))
    put(st, hm["frame"], WOOD_DARK, shade(st, hm["frame"], base=124, bev=0.9, bev_k=1.3, terms=[(wood_v, 0.6)]),
        outline=0.6)
    hay_n = st.noise(200, 20, SEED + 46, octaves=2, amp=1.0)
    put(st, hm["hay"], HAY, shade(st, hm["hay"], base=112, bev=2.0, bev_k=1.2, terms=[(hay_n, 0.6),
                                                                                       st.grain(SEED + 47, 14)]),
        outline=0.6, outline_col=(12, 9, 4))
    st.img.alpha_composite(tinted(hm["straw"], (150, 128, 74), 0.45))
    wheel = sub(ImageChops.lighter(sub(hm["wheel"], hm["hole"]), hm["spokes"]), hm["hub"])
    put(st, wheel, WOOD_DARK, shade(st, wheel, base=118, bev=0.9, bev_k=1.4), outline=0.7)
    put(st, hm["hub"], IRON, shade(st, hm["hub"], base=140, bev=0.8, bev_k=1.6))
    # Lamp posts (the glass is painted after the light pass so it stays bright).
    put(st, lm["foot"], COBBLE, shade(st, lm["foot"], base=116, bev=1.0, bev_k=1.4, terms=[st.grain(SEED + 48, 12)]),
        outline=0.5)
    put(st, lm["iron"], IRON, shade(st, lm["iron"], base=104, bev=0.8, bev_k=1.5), outline=0.5)

    # Leaves: the canopy and bushes, each puff lit on its upper-left edge, a fine leafy texture, darker below.
    leaf_tex = st.noise(260, 40, SEED + 49, octaves=2, amp=1.0)
    for m, hg, y0, y1 in ((leaf, lh, -10, 40), (bush, bh, GROUND_Y - 14, GROUND_Y + 6)):
        hgt = blur(hg, P(0.6))
        sh = shade(st, m, base=118, bev=4.0, bev_k=0.9, top=10, bottom=-26, y0=y0, y1=y1,
                   terms=[(bevel(hgt, P(1.2), 1.4), 0.9), (bevel(leaf_tex, P(0.6), 1.2), 0.6),
                          (leaf_tex, 0.4), st.grain(SEED + 50, 10)])
        put(st, m, LEAF, sh, outline=0.5, outline_col=(2, 5, 4), outline_a=0.7, shadow=(2, 3, 3, 0.5))

    # Light the layer: a cool dusk ambient, warm pools round each lamp, a faint warm dusk from the left above.
    pools = []
    for lx in LAMPS:
        pools.append((radial(st, lx, 54, 64, 58, 26), LAMP, 0.9))
        pools.append((radial(st, lx, 30, 20, 18, 9), LAMP, 0.5))
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.2 + 0.8 * u))
    lt = light_rgb(st, (102, 102, 132), pools + [(key, (58, 48, 40), 0.6)])
    st.img = light_mult(st.img, lt)
    # The lamps' glass, cores and halos.
    gl = shade(st, lm["glass"], base=200, bev=1.0, bev_k=0.8, top=40, bottom=-10, y0=24, y1=34)
    st.img.alpha_composite(material(lm["glass"], [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 210, 120)),
                                                  (255, (255, 240, 200))], gl))
    st.img.alpha_composite(material(lm["frame"], IRON, shade(st, lm["frame"], base=96, bev=0.7, bev_k=1.2)))
    a = st.img.getchannel("A")
    for lx in LAMPS:
        st.img = add_light(st.img, radial(st, lx, 29.5, 2.2, 3.2, 1), (255, 230, 170), 0.85)
        st.img = add_light(st.img, mul(radial(st, lx, 30, 16, 14, 8), a), LAMP, 0.3)
        # A faint warm haze round the lantern, over whatever lies behind.
        st.img.alpha_composite(tinted(radial(st, lx, 30, 12, 11, 9), LAMP, 0.16))
    # A few fireflies drifting in the dark.
    rnd = random.Random(SEED + 51)
    ff = st.m()
    for _ in range(14):
        fx, fy = rnd.uniform(0, W), rnd.uniform(56, 100)
        if abs(fx - AB_X) < 50:
            continue
        st.ellipse(ff, fx, fy, 0.6, 0.6)
    ffl = ImageChops.lighter(ff, scale_l(blur(ff, P(2.5)), 2.0))
    st.img.alpha_composite(tinted(ffl, (200, 210, 120), 0.55))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Elwynn: floor

ROAD_TOP = 24.5         # the road's back edge (stage 112.5)
ROAD_BOT = 56           # its front edge (stage 144)


def grass_blades(st, m, rnd, n, y0, y1, l0, l1, w=0.55):
    for _ in range(n):
        bx = rnd.uniform(0, st.W)
        by = rnd.uniform(y0, y1)
        ln = rnd.uniform(l0, l1) * (0.7 + 0.6 * (by - y0) / max(1, y1 - y0))
        a = rnd.uniform(-0.55, 0.55)
        st.line(m, [(bx, by), (bx + ln * math.sin(a) * 0.6, by - ln * 0.5 * (1 + math.cos(a)) / 1.0 * 0.9),
                    (bx + ln * math.sin(a), by - ln * math.cos(a))], w)


def make_elwynn_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(SEED + 60)
    # The opaque ground: dark grass from row 22 down.
    g = st.m()
    st.rect(g, -2, FLOOR_LIP - 1.5, W + 2, 132)
    gn = st.noise(40, 8, SEED + 61, octaves=3, amp=0.9)
    gv = streaks(st, SEED + 62, vertical=True, density=3.0)
    sh = shade(st, g, base=110, bev=0, top=10, bottom=-20, y0=FLOOR_LIP, y1=128,
               terms=[(gn, 0.8), (gv, 0.6), st.grain(SEED + 63, 12)])
    put(st, g, GRASS, sh, shadow=(0, -2, 3, 0.6))

    # The road: packed dirt with ragged verges, two ruts, and a worn band of cobbles under the feet line.
    ctrl_b = [(x, ROAD_TOP + 1.2 * math.sin(x * 2 * math.pi / W * 3)) for x in range(0, W + 1, 32)]
    ctrl_f = [(x, ROAD_BOT + 1.6 * math.sin(x * 2 * math.pi / W * 2 + 1)) for x in range(0, W + 1, 32)]
    back = jagged(random.Random(SEED + 64), ctrl_b, rounds=4, amp=1.2)
    front = jagged(random.Random(SEED + 65), ctrl_f, rounds=4, amp=1.6)
    back[-1] = (W, back[0][1])
    front[-1] = (W, front[0][1])
    road = st.m()
    st.poly(road, back + front[::-1])
    road = blur(road, P(0.6))
    dn = st.noise(60, 10, SEED + 66, octaves=3, amp=0.9)
    pits = pebbles(st, SEED + 67, 260, ROAD_TOP, ROAD_BOT, 0.4, 1.0)
    sh = shade(st, road, base=118, bev=1.2, bev_k=0.8, top=12, bottom=-6, y0=ROAD_TOP, y1=ROAD_BOT,
               terms=[(dn, 0.8), st.grain(SEED + 68, 10), (bevel(pits, P(0.6), 1.2), 0.7),
                      (streaks(st, SEED + 69, False, 3.0), 0.4)])
    put(st, road, ROAD, sh)
    # Ruts: two worn grooves along the road, dark with a lit front lip.
    for y, t in ((28.0, 2.0), (51.5, 3.0)):
        rut = st.m()
        pts = [(x, y + 0.5 * math.sin(x * 2 * math.pi / W * 4 + y)) for x in range(-4, W + 5, 16)]
        st.line(rut, pts, t)
        rut = blur(rut, P(0.5))
        st.img.alpha_composite(tinted(rut, (8, 6, 5), 0.8))
        # The groove's back wall is in shadow, its front lip catches the light.
        st.img.alpha_composite(tinted(blur(sub(rut, offset(rut, 0, P(t * 0.5))), P(0.3)), (2, 2, 2), 0.6))
        lip = sub(offset(rut, 0, P(t * 0.7)), rut)
        st.img.alpha_composite(tinted(blur(lip, P(0.4)), (130, 110, 84), 0.35))
    # Cobbles: rows of rounded stones growing toward the front, many missing where the road has worn through.
    cob = st.m()
    worn = st.noise(14, 2, SEED + 70, octaves=2, amp=1.0)
    wp = worn.load()
    y = 30.0
    r = 0
    while y < 46:
        h = 4.2 * 1.1 ** r
        x = rnd.uniform(0, 4)
        wq = h * 1.5
        while x < W - 1:
            cw = min(wq * rnd.uniform(0.7, 1.3), W - x)
            keep = wp[int((x + cw / 2) * S) + W * S, int((y + h / 2) * S)]
            if keep + rnd.uniform(-34, 34) > 122:
                # A rounded, slightly irregular stone.
                cx, cy, rx, ry = x + cw / 2, y + h / 2, cw / 2 - 0.45, h / 2 - 0.35
                pts = []
                for k in range(10):
                    a = k * math.pi / 5
                    q = rnd.uniform(0.86, 1.04)
                    pts.append((cx + math.cos(a) * rx * q, cy + math.sin(a) * ry * q))
                st.poly(cob, pts)
            x += cw
        y += h
        r += 1
    st.img.alpha_composite(tinted(scale_l(blur(offset(cob, P(0.3), P(0.6)), P(0.6)), 0.8), (4, 3, 2)))
    csh = shade(st, cob, base=112, bev=1.3, bev_k=1.1, light=(-0.5, -0.8),
                terms=[st.grain(SEED + 71, 14), (st.noise(200, 12, SEED + 72, octaves=1, amp=1.0), 0.6)])
    put(st, cob, COBBLE, csh)
    # A little dirt silted into the stones.
    silt = mul(cob, st.noise(90, 6, SEED + 73, octaves=2, amp=1.0).point(lambda v: int(clamp((v - 134) * 4, 0, 200))))
    st.img.alpha_composite(tinted(silt, (54, 44, 32), 0.6))
    # Loose stones on the dirt.
    loose = mul(pebbles(st, SEED + 74, 60, ROAD_TOP + 1, ROAD_BOT - 1, 0.5, 1.0), invert_l(grow(cob, P(0.5))))
    put(st, loose, COBBLE, shade(st, loose, base=130, bev=0.5, bev_k=1.4))

    # Grass: the back verge (its tips poke up over the transparent rows), the front verge over the road edge.
    blades = st.m()
    grass_blades(st, blades, rnd, 1300, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6.5)
    grass_blades(st, blades, rnd, 900, ROAD_BOT - 1, ROAD_BOT + 5, 3, 7, 0.65)
    grass_blades(st, blades, rnd, 1400, ROAD_BOT + 6, 128, 4, 9, 0.8)
    bsh = shade(st, blades, base=124, bev=0.4, bev_k=1.0, top=20, bottom=-20, y0=FLOOR_LIP - 6, y1=128,
                terms=[(gn, 0.7), st.grain(SEED + 75, 16)])
    put(st, blades, GRASS, bsh)
    # Front band details: stones, fallen leaves and a few small flowers, all kept dim.
    stones = pebbles(st, SEED + 76, 40, WALK_Y, 124, 1.2, 3.2)
    put(st, stones, COBBLE, shade(st, stones, base=108, bev=1.0, bev_k=1.4, terms=[st.grain(SEED + 77, 12)]),
        shadow=(0.8, 1.0, 1.2, 0.7))
    leaves = st.m()
    for _ in range(70):
        lx, ly = rnd.uniform(0, W), rnd.uniform(ROAD_TOP, 124)
        a = rnd.uniform(0, math.pi)
        s = rnd.uniform(1.3, 2.3) * (1 + (ly - 30) / 120)
        st.poly(leaves, [(lx + math.cos(a) * s * 1.6, ly + math.sin(a) * s * 0.5),
                         (lx - math.sin(a) * s * 0.6, ly + math.cos(a) * s * 0.3),
                         (lx - math.cos(a) * s * 1.6, ly - math.sin(a) * s * 0.5),
                         (lx + math.sin(a) * s * 0.6, ly - math.cos(a) * s * 0.3)])
    lt_n = st.noise(30, 6, SEED + 78, octaves=1, amp=1.0)
    put(st, leaves, [(0, (30, 12, 6)), (90, (90, 38, 14)), (128, (132, 66, 22)), (180, (164, 104, 36)),
                     (255, (200, 156, 80))], shade(st, leaves, base=118, bev=0.5, bev_k=1.2, terms=[(lt_n, 1.2)]),
        outline=0.3, outline_col=(10, 6, 3), outline_a=0.5)
    flowers = st.m()
    fcol = st.m()
    # Small clusters of wildflowers: pale violet, cream and dusky pink, a few blooms each.
    for _ in range(16):
        cx, cy = rnd.uniform(0, W), rnd.uniform(ROAD_BOT + 3, 110)
        c = int(rnd.choice((40, 140, 230)))
        for _ in range(rnd.randint(3, 6)):
            fx, fy = cx + rnd.uniform(-3.5, 3.5), cy + rnd.uniform(-1.5, 1.5)
            r = rnd.uniform(0.8, 1.2) * (1 + (fy - 60) / 100)
            st.ellipse(flowers, fx, fy, r, r * 0.8)
            st.ellipse(fcol, fx, fy, r, r * 0.8, fill=c)
    fl = material(flowers, [(0, (170, 150, 210)), (128, (220, 206, 160)), (255, (220, 150, 170))], fcol)
    st.img.alpha_composite(tinted(grow(flowers, P(0.5)), (4, 6, 3), 0.6))
    st.img.alpha_composite(fl)
    st.img = add_light(st.img, mul(flowers, offset(invert_l(flowers), 0, P(0.6))), (60, 56, 50), 0.6)

    # Lighting: a cool dusk ambient with a soft key on the road, the front falling into shadow for the intents.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (84, 86, 110), [(key, (120, 104, 96), 0.9)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (3, 4, 6), 0.58))
    return st.finish(transparent=True)


JOBS = [
    ("elwynn_far", make_elwynn_far),
    ("elwynn_mid", make_elwynn_mid),
    ("elwynn_floor", make_elwynn_floor),
]
