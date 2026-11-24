"""The Proving Grounds (#60): a Stormwind training arena at evening, under torchlight.

Layer                  Size      y    Speed  Contents
proving_grounds_far    1024x128   0   0.25   opaque: a dusk sky over a crenellated parapet, and a curved, tiered stone
                                             grandstand packed with a dim, warm-lit crowd, split by stair aisles with
                                             torches. Stormwind banners (blue, gold lion) hang from the parapet; the
                                             royal box with its big lion banner (the landmark) sits at x ~134.
proving_grounds_mid    1024x128   0   0.6    transparent: the low stone arena wall with hung shields and a gated
                                             tunnel, and on a strip of packed sand: braziers, training dummies,
                                             weapon racks, target butts stuck with arrows, hay bales, an arrow barrel.
proving_grounds_floor   512x128  88   1.0    transparent rows 0..20, then raked arena sand: rake grooves, footprints,
                                             straw bits and a chalk start line with distance ticks under the feet,
                                             falling into a dark band of shadowed sand at the front.
"""

from prize_kit import BRASS_DARK  # noqa: F401

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

SEED = 2100


def R(k):
    return random.Random(SEED + k)


def N(k):
    return SEED + k


# ---------------------------------------------------------------- materials

STONE = [(0, (5, 5, 8)), (60, (24, 23, 28)), (100, (46, 44, 48)), (128, (64, 61, 63)), (170, (96, 90, 88)),
         (215, (134, 126, 116)), (255, (186, 176, 158))]
SAND = [(0, (8, 6, 4)), (60, (36, 28, 20)), (100, (64, 51, 37)), (128, (84, 68, 50)), (175, (118, 98, 72)),
        (220, (158, 134, 100)), (255, (206, 180, 138))]
STRAW = [(0, (14, 10, 4)), (60, (50, 38, 15)), (128, (106, 82, 36)), (180, (148, 118, 58)), (230, (190, 160, 90)),
         (255, (226, 204, 136))]
BLUE = [(0, (3, 5, 12)), (60, (10, 17, 38)), (128, (22, 36, 76)), (180, (38, 56, 108)), (230, (70, 90, 146)),
        (255, (120, 136, 186))]
GOLD = [(0, (18, 10, 3)), (60, (56, 34, 10)), (128, (118, 82, 30)), (180, (164, 124, 52)), (225, (204, 170, 92)),
        (255, (236, 214, 150))]
PAINT_RED = [(0, (14, 3, 3)), (60, (46, 10, 8)), (128, (96, 24, 18)), (190, (136, 46, 34)), (255, (186, 96, 72))]
CHALK = (190, 184, 164)

TORCH = (255, 164, 74)
FLAME_CORE = (255, 226, 160)
DUSK = (58, 56, 82)

FAR_W = 1024
BOX_X = 134                 # the royal box (landmark): between slots 1 and 2 at rest
AISLES = [34, 246, 420, 590, 760, 912]
FAR_BANNERS = [318, 503, 674, 836, 980]
PARAPET = 16                # parapet face top (merlons above it)
TIER0 = 28


def bow(x):
    """The grandstand's curve: tier lines sag (lower) at the royal box, the far point of the oval, and rise to
    each side. Period = the tile."""
    return 3.0 * math.cos(2 * math.pi * (x - BOX_X) / FAR_W)


def tiers():
    out, y = [], float(TIER0)
    for h in (8.0, 8.5, 9.0, 9.5, 10.5, 11.5, 12.5, 13.5):
        out.append((y, h))
        y += h
    return out


def warp_y(img, fn, step=4):
    """Shift every column of img down by fn(x texels) texels (a MESH transform in narrow strips)."""
    W2, H2 = img.size
    mesh = []
    for x in range(0, W2, step):
        x1 = min(W2, x + step)
        d0, d1 = fn(x / S) * S, fn(x1 / S) * S
        mesh.append(((x, 0, x1, H2), (x, -d0, x, H2 - d0, x1, H2 - d1, x1, -d1)))
    return img.transform(img.size, Image.MESH, mesh, Image.BICUBIC)


def periodic_row(st, fn):
    """An L image whose columns follow fn(x texels) (fn periodic in the tile)."""
    row = Image.new("L", (st.W * S, 1))
    p = row.load()
    for xx in range(st.W * S):
        p[xx, 0] = int(clamp(fn(xx / S), 0, 255))
    return st.tile(row.resize((st.W * S, st.H * S)))


def fold_shade(st, period=7.0):
    return periodic_row(st, lambda u: 128 + 44 * math.sin(u * 2 * math.pi / 8.0) +
                        16 * math.sin(u * 2 * math.pi / 3.2 + 1.0))


def rgb_mult(img, f):
    """img.rgb * f (L, 255 = unchanged), alpha kept."""
    a = img.getchannel("A")
    out = ImageChops.multiply(img.convert("RGB"), Image.merge("RGB", [f] * 3)).convert("RGBA")
    out.putalpha(a)
    return out


def courses(rnd, W, y0, y1, n, wmin, wmax):
    """Ashlar courses that close on the tile: [(top, bottom, [joint x ...])], blocks between joints."""
    out = []
    ch = (y1 - y0) / n
    for c in range(n):
        start = rnd.uniform(0, wmax)
        xs = []
        x = start
        while x < start + W - wmin * 1.4:
            xs.append(x)
            x += rnd.uniform(wmin, wmax)
        xs.append(start + W)
        out.append((y0 + c * ch, y0 + (c + 1) * ch, xs))
    return out


def blocks(st, blk, tones, rnd, rows, gap=0.45):
    for top, bot, xs in rows:
        for a, b in zip(xs, xs[1:]):
            st.rect(blk, a + gap, top + gap, b - gap, bot - gap)
            st.rect(tones, a, top, b, bot, fill=int(clamp(128 + rnd.uniform(-24, 24), 1, 255)))


# ---------------------------------------------------------------- Stormwind banner and lion

def lion(st, masks, cx, cy, R_, key="mark", hole="mark_hole"):
    """A simple lion's head: a spiky mane round a face, with eyes and a muzzle cut out of the face."""
    pts = []
    for i in range(28):
        a = math.pi * 2 * i / 28 - math.pi / 2
        r = R_ if i % 2 == 0 else R_ * 0.74
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a) * 1.05))
    st.poly(masks[key], pts)
    st.ellipse(masks[hole], cx, cy + R_ * 0.06, R_ * 0.52, R_ * 0.58)
    # Features (in the mark colour, over the face).
    e = R_ * 0.12
    st.ellipse(masks["feat"], cx - R_ * 0.2, cy - R_ * 0.08, e, e * 0.8)
    st.ellipse(masks["feat"], cx + R_ * 0.2, cy - R_ * 0.08, e, e * 0.8)
    st.poly(masks["feat"], [(cx - R_ * 0.16, cy + R_ * 0.14), (cx + R_ * 0.16, cy + R_ * 0.14), (cx, cy + R_ * 0.34)])
    st.line(masks["feat"], [(cx - R_ * 0.18, cy + R_ * 0.44), (cx, cy + R_ * 0.36), (cx + R_ * 0.18, cy + R_ * 0.44)],
            max(0.35, R_ * 0.07))


def sw_banner(st, masks, x, top, w, h):
    """A Stormwind banner: navy cloth on a rod, a pointed tail, gold trim and the lion."""
    st.rect(masks["rod"], x - 2.5, top, x + w + 2.5, top + 2.2)
    st.ellipse(masks["rod_ends"], x - 2.5, top + 1.1, 1.6, 1.6)
    st.ellipse(masks["rod_ends"], x + w + 2.5, top + 1.1, 1.6, 1.6)
    y0 = top + 2
    cut = h * 0.17
    st.poly(masks["cloth"], [(x, y0), (x + w, y0), (x + w + 0.6, y0 + h - cut), (x + w / 2, y0 + h),
                             (x - 0.6, y0 + h - cut)])
    t = max(1.2, w * 0.09)
    st.poly(masks["trim_in"], [(x + t, y0 + t * 0.6), (x + w - t, y0 + t * 0.6), (x + w - t, y0 + h - cut - t * 0.3),
                               (x + w / 2, y0 + h - t * 1.6), (x + t, y0 + h - cut - t * 0.3)])
    lion(st, masks, x + w / 2, y0 + h * 0.40, w * 0.30)


BANNER_KEYS = ("rod", "rod_ends", "cloth", "trim_in", "mark", "mark_hole", "feat")


def paint_banners(st, bm, top, bottom):
    folds = fold_shade(st)
    put(st, bm["cloth"], BLUE, shade(st, bm["cloth"], base=124, bev=1.2, bev_k=1.0, top=18, bottom=-34, y0=top,
                                     y1=bottom, terms=[(folds, 0.8), st.grain(N(1), 5)]),
        outline=0.7, outline_col=(4, 4, 10), shadow=(2.5, 2.5, 2.5, 0.55))
    trim = sub(bm["cloth"], bm["trim_in"])
    put(st, trim, GOLD, shade(st, trim, base=118, bev=0.5, bev_k=1.0, top=16, bottom=-30, y0=top, y1=bottom,
                              terms=[(folds, 0.5)]))
    mark = ImageChops.lighter(sub(bm["mark"], bm["mark_hole"]), bm["feat"])
    put(st, mark, GOLD, shade(st, mark, base=122, bev=0.6, bev_k=1.3, top=12, bottom=-24, y0=top, y1=bottom,
                              terms=[(folds, 0.5)]))
    put(st, bm["rod"], WOOD_DARK, shade(st, bm["rod"], base=128, bev=0.8, bev_k=1.5))
    put(st, bm["rod_ends"], GOLD, shade(st, bm["rod_ends"], base=150, bev=0.7, bev_k=1.5))


def flame(st, m_out, m_core, cx, base, h, w, rnd):
    """A fire: a few tongues (outer mask) and a hot core."""
    for k in range(7):
        dx = w * (k / 6.0 - 0.5) * 0.9 + rnd.uniform(-w * 0.06, w * 0.06)
        hh = h * rnd.uniform(0.45, 1.0) * (1.0 - abs(dx) / (w * 0.75)) ** 0.8
        lean = rnd.uniform(-w * 0.25, w * 0.25)
        tw = w * rnd.uniform(0.16, 0.26)
        st.poly(m_out, [(cx + dx - tw, base), (cx + dx - tw * 0.8 + lean * 0.3, base - hh * 0.45),
                        (cx + dx + lean, base - hh), (cx + dx + tw * 0.7 + lean * 0.4, base - hh * 0.5),
                        (cx + dx + tw, base)])
    st.ellipse(m_out, cx, base - h * 0.08, w * 0.5, h * 0.14)
    st.poly(m_core, [(cx - w * 0.3, base), (cx - w * 0.14, base - h * 0.3), (cx + rnd.uniform(-1, 1) * w * 0.08,
                                                                                base - h * 0.5),
                     (cx + w * 0.14, base - h * 0.28), (cx + w * 0.3, base)])


def paint_flames(st, outer, core):
    o = blur(outer, P(0.5))
    st.img.alpha_composite(tinted(o, (170, 52, 18), 0.85))
    st.img.alpha_composite(tinted(blur(grow(outer, -P(0.6)), P(0.6)), (232, 112, 36), 0.85))
    st.img.alpha_composite(tinted(blur(core, P(0.7)), (255, 196, 104), 0.95))
    st.img = add_light(st.img, blur(core, P(0.8)), (255, 210, 140), 0.4)


# ---------------------------------------------------------------- far: the grandstand

CLOTHES = [(112, 46, 38), (44, 56, 96), (92, 64, 42), (78, 82, 46), (86, 86, 92), (128, 98, 48), (82, 50, 74),
           (42, 76, 76), (138, 126, 102), (60, 44, 36), (100, 30, 28), (52, 66, 112)]
SKIN = [(150, 110, 84), (122, 86, 62), (168, 130, 100), (96, 68, 50), (140, 104, 80)]
HATS = [(60, 58, 64), (90, 90, 96), (70, 40, 30), (40, 48, 80), (110, 84, 40)]


def crowd_people():
    """Every seated or standing spectator, generated once (copies of the tile share the list)."""
    rnd = R(10)
    people = []
    box0, box1 = BOX_X - 36, BOX_X + 36
    for t, (y, h) in enumerate(tiers()):
        r = 0.2 * h
        sp = r * 4.3
        x = rnd.uniform(0, sp)
        x_end = x + FAR_W - sp * 0.8
        while x < x_end:
            xx = x % FAR_W
            x += sp * rnd.uniform(0.82, 1.18)
            if any(min(abs(xx - a), FAR_W - abs(xx - a)) < 7.5 for a in AISLES):
                continue
            if box0 < xx < box1 and t < 4:
                continue
            if rnd.random() < 0.08:
                continue                                  # an empty seat
            stand = rnd.random() < 0.12
            people.append(dict(x=xx + rnd.uniform(-0.6, 0.6), yr=y + 0.72 * h, r=r * rnd.uniform(0.9, 1.1),
                               lift=(1.5 * r if stand else 0) + rnd.uniform(-0.3, 0.3),
                               cloth=rnd.choice(CLOTHES), skin=rnd.choice(SKIN),
                               hat=rnd.choice(HATS) if rnd.random() < 0.22 else None,
                               arm=rnd.random() < 0.06, side=rnd.choice((-1, 1)), tier=t))
    return people


def draw_crowd(st, people):
    img = Image.new("RGBA", st.size, (0, 0, 0, 0))
    for d, f in st.each(img):
        for p in people:
            x, r, yr = p["x"], p["r"], p["yr"] - p["lift"]
            k = 1.0 - 0.05 * (7 - p["tier"])       # higher tiers sit back in the haze
            cl = tuple(int(c * k) for c in p["cloth"]) + (255,)
            sk = tuple(int(c * k) for c in p["skin"]) + (255,)
            sy = yr - 1.9 * r
            bot = p["yr"] + 0.2
            a, b = f(x - 1.8 * r, sy), f(x + 1.8 * r, sy + 2.4 * r)
            d.ellipse([a[0], a[1], b[0], b[1]], fill=cl)
            a, b = f(x - 1.8 * r, sy + 1.2 * r), f(x + 1.8 * r, bot)
            d.rectangle([a[0], a[1], b[0], b[1]], fill=cl)
            if p["arm"]:
                sx = x + p["side"] * 1.4 * r
                a, b = f(sx, sy + 0.6 * r), f(sx + p["side"] * 0.8 * r, sy - 2.6 * r)
                d.line([a, b], fill=cl, width=max(1, int(P(0.9 * r))))
            hy = sy - 0.75 * r
            a, b = f(x - r, hy - 1.05 * r), f(x + r, hy + 1.05 * r)
            d.ellipse([a[0], a[1], b[0], b[1]], fill=sk)
            if p["hat"]:
                hc = tuple(int(c * k) for c in p["hat"]) + (255,)
                a, b = f(x - 1.1 * r, hy - 1.25 * r), f(x + 1.1 * r, hy + 0.1 * r)
                d.chord([a[0], a[1], b[0], b[1]], 180, 360, fill=hc)
    return img


def make_proving_grounds_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H

    # ---- the sky: muted dusk, a few low clouds catching the last warm light.
    grad = Image.new("RGB", (1, H * S))
    gp = grad.load()
    for y in range(H * S):
        u = clamp(y / S / 30.0)
        gp[0, y] = (int(12 + 40 * u ** 1.6), int(14 + 24 * u ** 1.6), int(30 + 22 * u ** 1.3))
    sky = grad.resize(st.size).convert("RGBA")
    cl = st.noise(7, 2, N(20), octaves=4, amp=1.2).point(lambda v: int(clamp((v - 128) * 5, 0, 255)))
    band = profile_v(st.size, 0, P(18), lambda u: 255 * math.sin(math.pi * u) ** 0.8)
    clouds = mul(cl, band)
    sky.alpha_composite(tinted(blur(clouds, P(1.0)), (44, 36, 54), 0.75))
    under = mul(clouds, offset(invert_l(blur(clouds, P(2))), 0, P(-1.2)))
    sky = add_light(sky, blur(under, P(0.8)), (90, 50, 36), 0.35)

    # ---- the stands (flat; warped into the curve afterwards).
    st.img = Image.new("RGBA", st.size, (0, 0, 0, 0))
    stand = st.m()
    st.rect(stand, -4, PARAPET, W + 4, H + 2)
    for k in range(80):
        x = k * W / 80
        st.rect(stand, x, PARAPET - 6, x + 7.2, PARAPET + 1)
    tread = st.m()
    riser = st.m()
    joints = st.m()
    rnd = R(30)
    for y, h in tiers():
        yr = y + 0.72 * h
        st.rect(riser, -4, yr, W + 4, y + h - 0.3)
        st.rect(tread, -4, y, W + 4, yr)
        start = rnd.uniform(0, 20)
        x = start
        while x < start + W - 6:
            st.line(joints, [(x, yr + 0.4), (x, y + h - 0.4)], 0.35)
            x += rnd.uniform(11, 19)
    big = st.noise(10, 2, N(31), octaves=3, amp=0.8)
    chis = st.noise(110, 14, N(32), octaves=2, amp=0.8)
    g6 = st.grain(N(33), 6)
    sh = shade(st, stand, base=96, bev=1.0, bev_k=1.0, terms=[(big, 0.8), (chis, 0.5), g6])
    put(st, stand, STONE, sh)
    st.img.alpha_composite(tinted(tread, (6, 5, 8), 0.45))
    rsh = shade(st, riser, base=124, bev=0.7, bev_k=1.2, light=(-0.2, -0.95), terms=[(big, 0.8), (chis, 0.6), g6])
    put(st, riser, STONE, rsh)
    st.img.alpha_composite(tinted(joints, (8, 7, 9), 0.6))
    # The parapet face: a course line, and the merlons' bevel.
    par = st.m()
    st.rect(par, -4, PARAPET, W + 4, TIER0 - 0.5)
    psh = shade(st, par, base=112, bev=1.2, bev_k=1.0, top=14, bottom=-20, y0=PARAPET, y1=TIER0,
                terms=[(big, 0.8), (chis, 0.6), g6])
    put(st, par, STONE, psh)
    mer = st.m()
    for k in range(80):
        x = k * W / 80
        st.rect(mer, x + 0.3, PARAPET - 6, x + 6.9, PARAPET + 0.4)
    put(st, mer, STONE, shade(st, mer, base=118, bev=0.9, bev_k=1.4, terms=[(chis, 0.5), g6]))
    st.img.alpha_composite(tinted(profile_v(st.size, P(PARAPET), P(TIER0), lambda u: 255 * u ** 3), (4, 4, 8), 0.5))

    # The crowd.
    people = crowd_people()
    crowd = draw_crowd(st, people)
    cm = crowd.getchannel("A")
    st.img.alpha_composite(tinted(blur(offset(cm, P(0.6), P(0.8)), P(0.9)), (0, 0, 0), 0.55))
    csh = add_signed(flat(st.size, 118), bevel(cm, P(0.9), 1.4, light=(-0.35, -0.94)))
    csh = add_signed(csh, st.grain(N(34), 8))
    st.img.alpha_composite(rgb_mult(crowd, csh.point(lambda v: int(clamp(v * 1.45, 0, 255)))))

    # Stair aisles cut through the crowd: steps, dark side walls.
    aisle = st.m()
    steps = st.m()
    for ax in AISLES:
        st.rect(aisle, ax - 5, TIER0 - 0.5, ax + 5, H + 2)
        for y, h in tiers():
            for k in (0, 1):
                yy = y + h * (0.5 * k)
                st.rect(steps, ax - 5, yy, ax + 5, yy + h * 0.16)
    st.img.alpha_composite(tinted(grow(aisle, P(1.2)), (4, 4, 6), 0.85))
    put(st, aisle, STONE, shade(st, aisle, base=96, bev=1.0, bev_k=1.2, terms=[(chis, 0.6), g6]))
    stp = mul(steps, aisle)
    put(st, stp, STONE, shade(st, stp, base=150, bev=0, terms=[(chis, 0.5)]))
    walls = sub(grow(aisle, P(1.2)), aisle)
    st.img.alpha_composite(tinted(walls, (10, 9, 12), 0.8))

    # Haze: the upper tiers sit back into the dusk.
    haze = profile_v(st.size, P(PARAPET - 6), P(78), lambda u: 255 * (1 - u) ** 1.4)
    st.img.alpha_composite(tinted(mul(haze, st.img.getchannel("A")), (36, 32, 48), 0.32))
    st.img.alpha_composite(tinted(mul(cm, profile_v(st.size, 0, P(128), lambda u: 255 * (1 - 0.5 * u))),
                                  (40, 34, 44), 0.18))

    stands = warp_y(st.img, bow)

    # Light for everything on the stands: dim dusk ambient, torch pools by the aisles and the royal box, and the
    # arena's brazier light rising from below.
    torches = []
    for i, ax in enumerate(AISLES):
        torches.append((ax + 6.5, (46 if i % 2 == 0 else 64) + bow(ax)))
    box_y = bow(BOX_X)
    torches += [(BOX_X - 33, 30 + box_y), (BOX_X + 33, 30 + box_y)]
    pools = []
    for tx, ty in torches:
        pools.append((radial(st, tx, ty + 6, 58, 34, 22), TORCH, 0.62))
        pools.append((radial(st, tx, ty + 2, 16, 12, 8), TORCH, 0.35))
    rise = profile_v(st.size, P(40), P(110), lambda u: 255 * u ** 1.5)
    pools.append((rise, (120, 76, 40), 0.5))
    lt = light_rgb(st, DUSK, pools)
    st.img = sky
    st.img.alpha_composite(light_mult(stands, lt))

    # ---- set pieces over the stands: banners, the royal box, torches. Drawn on their own layer, then lit.
    base_img = st.img
    st.img = Image.new("RGBA", st.size, (0, 0, 0, 0))

    # The royal box: a pediment roof on two pillars, a blue valance, figures inside, a balustrade.
    bx, by = BOX_X, box_y
    recess = st.m()
    st.rect(recess, bx - 28, 15 + by, bx + 28, 47 + by)
    st.img.alpha_composite(tinted(blur(grow(recess, P(2)), P(2)), (0, 0, 0), 0.6))
    inner = profile_v(st.size, P(16 + by), P(47 + by), lambda u: 255 * (0.25 + 0.75 * u))
    st.img.alpha_composite(tinted(mul(recess, inner), (30, 20, 16)))
    st.img.alpha_composite(tinted(mul(recess, invert_l(inner)), (12, 9, 10)))
    figs = {k: st.m() for k in ("robe", "head", "crown", "throne")}
    st.poly(figs["throne"], [(bx - 7, 44 + by), (bx - 7, 24 + by), (bx - 4, 21 + by), (bx + 4, 21 + by),
                             (bx + 7, 24 + by), (bx + 7, 44 + by)])
    for fx, s, rob in ((bx, 1.15, 0), (bx - 18, 1.0, 1), (bx + 18, 1.0, 1)):
        st.ellipse(figs["robe"], fx, 38 + by, 5.5 * s, 6.5 * s)
        st.rect(figs["robe"], fx - 5.5 * s, 38 + by, fx + 5.5 * s, 47 + by)
        st.ellipse(figs["head"], fx, 30.5 + by - (s - 1) * 6, 2.2, 2.5)
    cy = 27.6 + by - 0.9
    st.poly(figs["crown"], [(bx - 2.6, cy + 1.2), (bx - 2.8, cy - 1.8), (bx - 1.4, cy - 0.4), (bx, cy - 2.4),
                            (bx + 1.4, cy - 0.4), (bx + 2.8, cy - 1.8), (bx + 2.6, cy + 1.2)])
    put(st, figs["throne"], BLUE, shade(st, figs["throne"], base=96, bev=1.0, bev_k=1.2))
    put(st, figs["robe"], BLUE, shade(st, figs["robe"], base=118, bev=1.4, bev_k=1.3, light=(-0.2, -0.95),
                                      terms=[st.grain(N(40), 6)]), outline=0.5, outline_col=(4, 3, 6))
    put(st, figs["head"], [(0, (20, 12, 8)), (128, (96, 66, 48)), (255, (190, 140, 100))],
        shade(st, figs["head"], base=112, bev=0.8, bev_k=1.4, light=(0.3, -0.9)))
    put(st, figs["crown"], GOLD, shade(st, figs["crown"], base=150, bev=0.5, bev_k=1.4))
    # Pillars, roof and balustrade.
    stone = st.m()
    for px in (bx - 32, bx + 32):
        st.rect(stone, px - 4, 14 + by, px + 4, 50 + by)
        st.rect(stone, px - 5.5, 12 + by, px + 5.5, 15.5 + by)
        st.rect(stone, px - 5.5, 46 + by, px + 5.5, 50 + by)
    roof = st.m()
    st.poly(roof, [(bx - 39, 12 + by), (bx, 1.5 + by), (bx + 39, 12 + by)])
    st.rect(roof, bx - 40, 10.5 + by, bx + 40, 13.5 + by)
    rail = st.m()
    st.rect(rail, bx - 30, 41 + by, bx + 30, 44.5 + by)
    bal = st.m()
    for k in range(13):
        xx = bx - 27 + k * 4.5
        st.ellipse(bal, xx, 46 + by, 1.3, 2.2)
    st.rect(rail, bx - 30, 47.5 + by, bx + 30, 51 + by)
    corbel = st.m()
    st.poly(corbel, [(bx - 34, 51 + by), (bx + 34, 51 + by), (bx + 26, 60 + by), (bx - 26, 60 + by)])
    allst = ImageChops.lighter(ImageChops.lighter(stone, roof), ImageChops.lighter(rail, corbel))
    st.img.alpha_composite(tinted(scale_l(blur(offset(allst, P(2), P(2.5)), P(2.5)), 0.7), (0, 0, 0)))
    chis = st.noise(110, 14, N(41), octaves=2, amp=0.7)
    for m, base_v, k in ((corbel, 96, 1.2), (stone, 124, 1.3), (bal, 120, 1.4), (rail, 136, 1.2), (roof, 120, 1.2)):
        put(st, m, STONE, shade(st, m, base=base_v, bev=1.0, bev_k=k, terms=[(chis, 0.5), st.grain(N(42), 6)]),
            outline=0.5, outline_col=(6, 5, 8), outline_a=0.7)
    # Gold trim on the roof edges, a finial, the valance.
    trim = st.m()
    st.line(trim, [(bx - 39, 11.5 + by), (bx, 1.0 + by), (bx + 39, 11.5 + by)], 0.8)
    st.ellipse(trim, bx, 0.8 + by, 1.6, 1.6)
    put(st, trim, GOLD, shade(st, trim, base=128, bev=0.4, bev_k=1.2))
    val = st.m()
    st.rect(val, bx - 27.5, 13.5 + by, bx + 27.5, 16.5 + by)
    for k in range(8):
        st.ellipse(val, bx - 24 + k * 6.85, 16.5 + by, 3.4, 2.6)
    vtrim = sub(val, offset(val, 0, P(-0.9)))
    put(st, val, BLUE, shade(st, val, base=126, bev=0.8, bev_k=1.2), shadow=(0.5, 1.5, 1.2, 0.6))
    put(st, vtrim, GOLD, shade(st, vtrim, base=120, bev=0))

    # Banners: small ones from the parapet, the big one under the royal box.
    bm = {k: st.m() for k in BANNER_KEYS}
    for x in FAR_BANNERS:
        sw_banner(st, bm, x - 8, PARAPET + 1 + bow(x), 16, 30)
    sw_banner(st, bm, bx - 15, 50 + by, 30, 44)
    paint_banners(st, bm, PARAPET, 96)

    # Torches: an iron cup on a bracket.
    cups = st.m()
    for tx, ty in torches:
        st.poly(cups, [(tx - 2.2, ty), (tx + 2.2, ty), (tx + 1.2, ty + 2.6), (tx - 1.2, ty + 2.6)])
        st.line(cups, [(tx, ty + 2.6), (tx, ty + 8)], 0.9)
        st.line(cups, [(tx, ty + 6), (tx - 3.5, ty + 8)], 0.6)
    put(st, cups, IRON, shade(st, cups, base=110, bev=0.5, bev_k=1.2))

    blt = light_rgb(st, (DUSK[0] + 18, DUSK[1] + 16, DUSK[2] + 10), pools)
    lay = light_mult(st.img, blt)
    st.img = base_img
    st.img.alpha_composite(lay)

    # Flames and their glow.
    outer, core = st.m(), st.m()
    rnd = R(43)
    for tx, ty in torches:
        flame(st, outer, core, tx, ty + 0.5, 6.5, 3.6, rnd)
    paint_flames(st, outer, core)
    halo = st.m()
    for tx, ty in torches:
        st.ellipse(halo, tx, ty - 2, 7, 7)
    st.img = add_light(st.img, blur(halo, P(5)), TORCH, 0.4)
    return st.finish(transparent=False)


# ---------------------------------------------------------------- mid: the arena wall and the training gear

GROUND_Y = 104
WALL_TOP = 76
GATE_X = 600
BASE = 109


def brazier(st, m, x, base, rnd, flames):
    bw = 9
    by = base - 22
    for lx in (x - 8, x, x + 8):
        st.line(m["iron_leg"], [(x + (lx - x) * 0.4, by + 3), (lx, base)], 1.3)
    st.line(m["iron_leg"], [(x - 6, base - 8), (x + 6, base - 8)], 0.9)
    st.poly(m["bowl"], [(x - bw, by - 1), (x + bw, by - 1), (x + bw - 2, by + 3.5), (x + 3, by + 5.5),
                        (x - 3, by + 5.5), (x - bw + 2, by + 3.5)])
    st.rect(m["rim"], x - bw - 1, by - 2, x + bw + 1, by)
    st.ellipse(m["coals"], x, by - 2.2, bw - 1.5, 1.6)
    flames.append((x, by - 2, 15, 13))


def dummy(st, m, x, base, lean=0.0, helmet=False):
    top = base - 62
    st.poly(m["post"], [(x - 1.6, base), (x + 1.6, base), (x + 1.6 + lean, top), (x - 1.6 + lean, top)])
    st.poly(m["post"], [(x - 9, base), (x + 9, base), (x + 6, base - 2.5), (x - 6, base - 2.5)])
    ax = x + lean * 0.72
    st.rect(m["arm"], ax - 15, base - 46, ax + 15, base - 43.2)
    st.ellipse(m["straw"], ax, base - 37, 8.5, 13)
    st.ellipse(m["straw"], ax, base - 56, 5.2, 5.8)
    for sx in (ax - 15.5, ax + 15.5):
        st.ellipse(m["straw"], sx, base - 44.6, 2.2, 3.0)
    for yy in (base - 45, base - 32, base - 51):
        st.rect(m["rope"], ax - 8, yy - 0.6, ax + 8, yy + 0.6)
    if helmet:
        st.poly(m["helm"], [(ax - 5.8, base - 56), (ax - 5.2, base - 60), (ax, base - 63), (ax + 5.2, base - 60),
                            (ax + 5.8, base - 56)])
        st.rect(m["helm"], ax - 6.5, base - 56.6, ax + 6.5, base - 55.2)


def rack(st, m, x, base, w, items, rnd):
    """A weapon rack: two posts, two rails, spears and swords standing in it."""
    for px in (x, x + w):
        st.rect(m["frame"], px - 1.6, base - 34, px + 1.6, base)
    st.rect(m["frame"], x - 2.5, base - 32, x + w + 2.5, base - 29.5)
    st.rect(m["frame"], x - 1.5, base - 9, x + w + 1.5, base - 7)
    n = len(items)
    for i, kind in enumerate(items):
        ix = x + 4 + (w - 8) * i / max(1, n - 1)
        tilt = rnd.uniform(-3.0, 3.0)
        if kind == "spear":
            tip = base - 46 - rnd.uniform(0, 4)
            st.line(m["shaft"], [(ix, base - 1), (ix + tilt, tip + 4)], 1.1)
            st.poly(m["steel"], [(ix + tilt - 1.4, tip + 5), (ix + tilt, tip), (ix + tilt + 1.4, tip + 5)])
        else:
            st.line(m["steel"], [(ix, base - 3), (ix + tilt * 0.6, base - 33)], 1.5)
            st.rect(m["guard"], ix + tilt * 0.6 - 3, base - 34, ix + tilt * 0.6 + 3, base - 32.8)
            st.line(m["grip"], [(ix + tilt * 0.6, base - 34), (ix + tilt * 0.65, base - 39)], 1.2)
            st.ellipse(m["guard"], ix + tilt * 0.66, base - 39.6, 1.1, 1.1)


def target(st, m, x, base, rnd, arrows):
    st.line(m["leg"], [(x - 11, base), (x - 3, base - 38)], 1.6)
    st.line(m["leg"], [(x + 11, base), (x + 3, base - 38)], 1.6)
    st.line(m["leg_back"], [(x + 1, base - 2), (x + 1, base - 34)], 1.3)
    cy = base - 26
    st.ellipse(m["boss"], x, cy, 12, 12.5)
    st.ellipse(m["ring_a"], x, cy, 10.3, 10.8)
    st.ellipse(m["ring_ah"], x, cy, 8.0, 8.4)
    st.ellipse(m["ring_b"], x, cy, 5.8, 6.1)
    st.ellipse(m["ring_bh"], x, cy, 3.6, 3.8)
    st.ellipse(m["bull"], x, cy, 2.0, 2.1)
    for _ in range(rnd.randint(3, 5)):
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(0, 8)
        px, py = x + d * math.cos(a), cy + d * math.sin(a)
        dx, dy = rnd.uniform(-8, -4) * rnd.choice((-1, 1)), rnd.uniform(-1, 3)
        arrows.append((px, py, px + dx, py + dy))


def make_proving_grounds_mid():
    st = Strip(1024, 128)
    W = st.W
    # ---- the arena wall: ashlar courses under a capstone.
    rnd = R(50)
    wall = st.m()
    st.rect(wall, -4, WALL_TOP + 4, W + 4, GROUND_Y + 2)
    blk, tones = st.m(), st.m()
    blocks(st, blk, tones, rnd, courses(rnd, W, WALL_TOP + 4, GROUND_Y + 2, 3, 16, 30))
    big = st.noise(12, 2, N(51), octaves=3, amp=0.8)
    chis = st.noise(130, 14, N(52), octaves=2, amp=0.8)
    g8 = st.grain(N(53), 8)
    st.img.alpha_composite(tinted(wall, (8, 7, 9)))
    sh = shade(st, blk, base=112, bev=1.3, bev_k=1.2, top=8, bottom=-26, y0=WALL_TOP, y1=GROUND_Y,
               terms=[(big, 0.8), (chis, 0.6), g8, (tones.point(lambda v: v if v else 128), 0.8)])
    put(st, blk, STONE, sh)
    cap = st.m()
    st.rect(cap, -4, WALL_TOP, W + 4, WALL_TOP + 4.4)
    capj = st.m()
    for k in range(32):
        st.line(capj, [(k * 32 + 9, WALL_TOP + 0.3), (k * 32 + 9, WALL_TOP + 4.2)], 0.4)
    put(st, cap, STONE, shade(st, cap, base=140, bev=0.9, bev_k=1.3, top=26, bottom=-30, y0=WALL_TOP,
                              y1=WALL_TOP + 4.4, terms=[(chis, 0.6), g8]), shadow=(0, 2.2, 1.5, 0.7))
    st.img.alpha_composite(tinted(capj, (10, 9, 12), 0.7))

    # ---- the gate: a tunnel arch through a raised gatehouse, the portcullis up, a Stormwind crest.
    gx = GATE_X
    gh = st.m()
    st.rect(gh, gx - 34, 40, gx + 34, GROUND_Y + 2)
    for k in range(6):
        xx = gx - 34 + k * 12.4
        st.rect(gh, xx, 34, xx + 7, 41)
    opening = st.m()
    st.rect(opening, gx - 17, 66, gx + 17, GROUND_Y + 2)
    st.ellipse(opening, gx, 66, 17, 13)
    st.img.alpha_composite(tinted(scale_l(blur(offset(gh, P(3), P(2)), P(3)), 0.7), (0, 0, 0)))
    ghb, ght = st.m(), st.m()
    blocks(st, ghb, ght, rnd, courses(random.Random(N(54)), W, 40, GROUND_Y + 2, 7, 9, 16))
    ghb = mul(ghb, gh)
    st.img.alpha_composite(tinted(gh, (8, 7, 9)))
    put(st, ghb, STONE, shade(st, ghb, base=118, bev=1.1, bev_k=1.2, top=12, bottom=-24, y0=34, y1=GROUND_Y,
                              terms=[(big, 0.8), (chis, 0.6), g8, (ght.point(lambda v: v if v else 128), 0.8)]))
    mer = st.m()
    for k in range(6):
        xx = gx - 34 + k * 12.4
        st.rect(mer, xx + 0.3, 34.3, xx + 6.7, 40.5)
    put(st, mer, STONE, shade(st, mer, base=124, bev=0.9, bev_k=1.4, terms=[(chis, 0.5), g8]))
    # The tunnel: black at the back, the portcullis teeth hanging just inside the arch.
    st.img.alpha_composite(tinted(grow(opening, P(1.4)), (6, 5, 8)))
    tun = profile_v(st.size, P(54), P(GROUND_Y), lambda u: 255 * (0.35 + 0.65 * u))
    st.img.alpha_composite(tinted(mul(opening, tun), (2, 2, 4)))
    st.img.alpha_composite(tinted(mul(opening, invert_l(tun)), (20, 16, 18)))
    port = st.m()
    for k in range(7):
        xx = gx - 15 + k * 5
        st.rect(port, xx - 0.7, 56, xx + 0.7, 74)
        st.poly(port, [(xx - 1.2, 74), (xx + 1.2, 74), (xx, 77.5)])
    for yy in (60, 66, 72):
        st.rect(port, gx - 17, yy - 0.6, gx + 17, yy + 0.6)
    port = mul(port, opening)
    put(st, port, IRON, shade(st, port, base=108, bev=0.5, bev_k=1.3))
    # Voussoirs round the arch.
    vou = st.m()
    for k in range(11):
        a0 = math.pi + math.pi * k / 11
        a1 = math.pi + math.pi * (k + 1) / 11
        st.poly(vou, [(gx + 17.5 * math.cos(a0 + 0.02), 66 + 13.5 * math.sin(a0 + 0.02)),
                      (gx + 23 * math.cos(a0 + 0.02), 66 + 18 * math.sin(a0 + 0.02)),
                      (gx + 23 * math.cos(a1 - 0.02), 66 + 18 * math.sin(a1 - 0.02)),
                      (gx + 17.5 * math.cos(a1 - 0.02), 66 + 13.5 * math.sin(a1 - 0.02))])
    put(st, vou, STONE, shade(st, vou, base=132, bev=0.8, bev_k=1.3, terms=[(chis, 0.6), g8]), outline=0.4)

    # ---- shields hung on the wall, and the crest over the gate.
    sm = {k: st.m() for k in ("round_blue", "round_red", "round_wood", "heater_blue", "heater_red", "boss", "rim",
                              "device")}
    for x, kind in ((100, "round_wood"), (170, "heater_blue"), (300, "round_red"), (446, "heater_red"),
                    (522, "round_blue"), (706, "heater_blue"), (868, "round_wood"), (1004, "heater_red")):
        y = 88
        if kind.startswith("round"):
            st.ellipse(sm["rim"], x, y, 6.6, 6.8)
            st.ellipse(sm[kind], x, y, 5.6, 5.8)
            st.ellipse(sm["boss"], x, y, 1.7, 1.7)
        else:
            pts = [(x - 6, y - 7), (x + 6, y - 7), (x + 6, y - 1), (x + 3, y + 5), (x, y + 7.5), (x - 3, y + 5),
                   (x - 6, y - 1)]
            st.poly(sm["rim"], pts)
            st.poly(sm[kind], [(px * 0.86 + x * 0.14, py * 0.86 + y * 0.14) for px, py in pts])
            st.rect(sm["device"], x - 0.8, y - 5.5, x + 0.8, y + 5.5)
            st.rect(sm["device"], x - 4.5, y - 2.4, x + 4.5, y - 0.8)
        st.line(sm["device"], [(x, y - 7.6), (x, y - 10.5)], 0.5)    # the peg cord
    crest = {k: st.m() for k in BANNER_KEYS}
    cpts = [(gx - 10, 44), (gx + 10, 44), (gx + 10, 52), (gx + 5, 60), (gx, 63), (gx - 5, 60), (gx - 10, 52)]
    st.poly(sm["rim"], cpts)
    st.poly(crest["cloth"], [(px * 0.88 + gx * 0.12, py * 0.88 + 52 * 0.12) for px, py in cpts])
    lion(st, crest, gx, 51.5, 5.5)
    solid = st.m()
    for k in ("rim",):
        solid = ImageChops.lighter(solid, sm[k])
    st.img.alpha_composite(tinted(scale_l(blur(offset(solid, P(1.6), P(1.8)), P(1.5)), 0.75), (0, 0, 0)))
    put(st, sm["rim"], IRON, shade(st, sm["rim"], base=112, bev=0.8, bev_k=1.4))
    gr = st.grain(N(55), 9)
    put(st, sm["round_wood"], WOOD, shade(st, sm["round_wood"], base=116, bev=1.6, bev_k=1.0,
                                          terms=[(streaks(st, N(56), True, 2.0), 0.6), gr]))
    for k, stops in (("round_blue", BLUE), ("heater_blue", BLUE), ("round_red", PAINT_RED), ("heater_red", PAINT_RED)):
        put(st, sm[k], stops, shade(st, sm[k], base=124, bev=1.8, bev_k=1.1, terms=[gr]))
    put(st, sm["device"], GOLD, shade(st, sm["device"], base=110, bev=0.4, bev_k=1.0))
    put(st, sm["boss"], IRON, shade(st, sm["boss"], base=170, bev=0.7, bev_k=1.6))
    put(st, crest["cloth"], BLUE, shade(st, crest["cloth"], base=124, bev=1.4, bev_k=1.0, terms=[gr]))
    put(st, sub(crest["mark"], crest["mark_hole"]), GOLD, shade(st, crest["mark"], base=128, bev=0.5, bev_k=1.2))
    put(st, crest["feat"], GOLD, shade(st, crest["feat"], base=110, bev=0))

    # ---- the sand strip the props stand on.
    g = ground_mask(st, N(57), GROUND_Y, amp=1.0)
    sn = st.noise(60, 4, N(58), octaves=3, amp=0.8)
    sh = shade(st, g, base=118, bev=1.4, bev_k=0.8, top=18, bottom=-24, y0=GROUND_Y - 2, y1=128,
               terms=[(sn, 0.8), st.grain(N(59), 9)])
    put(st, g, SAND, sh, shadow=(0, -1.0, 2.5, 0.5))

    # ---- props.
    rnd = R(60)
    pm = {k: st.m() for k in ("iron_leg", "bowl", "rim", "coals", "post", "arm", "straw", "rope", "helm", "frame",
                               "shaft", "steel", "guard", "grip", "leg", "leg_back", "boss", "ring_a", "ring_ah",
                               "ring_b", "ring_bh", "bull", "bale", "bale_band", "barrel", "hoops", "gaps", "lid")}
    flames = []
    arrows = []
    dummy(st, pm, 16, BASE, lean=-1.5)
    brazier(st, pm, 134, BASE, rnd, flames)
    rack(st, pm, 222, BASE, 30, ["sword", "spear", "sword", "sword"], rnd)
    target(st, pm, 284, BASE, rnd, arrows)
    brazier(st, pm, 400, BASE + 1, rnd, flames)
    st.rect(pm["bale"], 462, BASE - 13, 492, BASE)
    st.rect(pm["bale"], 470, BASE - 24, 496, BASE - 12.5)
    for x0, x1, y0, y1 in ((462, 492, BASE - 13, BASE), (470, 496, BASE - 24, BASE - 12.5)):
        for bx in (x0 + (x1 - x0) * 0.3, x0 + (x1 - x0) * 0.7):
            st.rect(pm["bale_band"], bx - 0.5, y0, bx + 0.5, y1)
    dummy(st, pm, 518, BASE, lean=2.5, helmet=True)
    brazier(st, pm, 690, BASE, rnd, flames)
    rack(st, pm, 738, BASE + 1, 40, ["sword", "spear", "spear", "sword", "spear", "sword"], rnd)
    target(st, pm, 846, BASE, rnd, arrows)
    st.rect(pm["bale"], 900, BASE - 12, 930, BASE + 1)
    st.rect(pm["bale"], 926, BASE - 10, 950, BASE + 1)
    for x0, x1, y0, y1 in ((900, 930, BASE - 12, BASE + 1), (926, 950, BASE - 10, BASE + 1)):
        for bx in (x0 + (x1 - x0) * 0.3, x0 + (x1 - x0) * 0.7):
            st.rect(pm["bale_band"], bx - 0.5, y0, bx + 0.5, y1)
    barrel(st, pm, 964, BASE + 1, 18, 24)
    for k in range(7):
        ax = 967 + k * 2.0 + rnd.uniform(-0.4, 0.4)
        arrows.append((ax, BASE - 23, ax + rnd.uniform(-3.0, 3.0), BASE - 36 - rnd.uniform(0, 4)))
    # Arrows: shafts and pale fletching at the outer end.
    arr, fl = st.m(), st.m()
    for x0, y0, x1, y1 in arrows:
        st.line(arr, [(x0, y0), (x1, y1)], 0.6)
        dx, dy = x1 - x0, y1 - y0
        ln = math.hypot(dx, dy) or 1
        ux, uy = dx / ln, dy / ln
        st.poly(fl, [(x1 - ux * 2.6 - uy * 1.0, y1 - uy * 2.6 + ux * 1.0), (x1 - uy * 0.2, y1 + ux * 0.2),
                     (x1 - ux * 2.6 + uy * 1.0, y1 - uy * 2.6 - ux * 1.0)])

    solid = st.m()
    for k in ("bowl", "post", "straw", "frame", "leg", "boss", "bale", "barrel"):
        solid = ImageChops.lighter(solid, pm[k])
    foot = mul(solid, profile_v(st.size, P(BASE - 10), P(BASE + 1), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.0)), 0.85), (0, 0, 0)))

    vg = streaks(st, N(61), True, 1.8)
    hg = streaks(st, N(62), False, 1.8)
    strawn = st.noise(160, 30, N(63), octaves=2, amp=1.0)
    put(st, pm["leg_back"], WOOD_DARK, shade(st, pm["leg_back"], base=100, bev=0.5))
    put(st, pm["iron_leg"], IRON, shade(st, pm["iron_leg"], base=110, bev=0.5, bev_k=1.3), outline=0.4)
    put(st, pm["post"], WOOD, shade(st, pm["post"], base=112, bev=0.9, bev_k=1.3, terms=[(vg, 0.7), gr]),
        outline=0.6, outline_col=(8, 5, 2))
    put(st, pm["arm"], WOOD, shade(st, pm["arm"], base=118, bev=0.8, bev_k=1.3, terms=[(hg, 0.7)]), outline=0.6,
        outline_col=(8, 5, 2))
    put(st, pm["straw"], STRAW, shade(st, pm["straw"], base=118, bev=2.4, bev_k=1.2, terms=[(strawn, 0.9), gr]),
        outline=0.6, outline_col=(12, 8, 3))
    put(st, pm["rope"], LEATHER, shade(st, pm["rope"], base=110, bev=0.4))
    put(st, pm["helm"], IRON, shade(st, pm["helm"], base=150, bev=1.0, bev_k=1.6), outline=0.5)
    put(st, pm["frame"], WOOD, shade(st, pm["frame"], base=126, bev=0.8, bev_k=1.3, terms=[(vg, 0.6), gr]),
        outline=0.6, outline_col=(8, 5, 2))
    put(st, pm["shaft"], WOOD, shade(st, pm["shaft"], base=130, bev=0.4, terms=[(vg, 0.4)]), outline=0.4)
    put(st, pm["grip"], LEATHER, shade(st, pm["grip"], base=128, bev=0.3))
    put(st, pm["steel"], IRON, shade(st, pm["steel"], base=185, bev=0.6, bev_k=1.6), outline=0.4)
    put(st, pm["guard"], BRASS_DARK, shade(st, pm["guard"], base=110, bev=0.4))
    put(st, pm["leg"], WOOD, shade(st, pm["leg"], base=118, bev=0.6, bev_k=1.3, terms=[(vg, 0.6)]), outline=0.6)
    put(st, pm["boss"], STRAW, shade(st, pm["boss"], base=112, bev=2.6, bev_k=1.2, terms=[(strawn, 0.9), gr]),
        outline=0.7, outline_col=(12, 8, 3))
    ra = sub(pm["ring_a"], pm["ring_ah"])
    rb = sub(pm["ring_b"], pm["ring_bh"])
    rings_sh = shade(st, pm["boss"], base=118, bev=2.6, bev_k=1.2, terms=[(strawn, 0.5)])
    put(st, ra, [(0, (10, 10, 12)), (128, (110, 104, 92)), (255, (190, 182, 160))], rings_sh)
    put(st, rb, PAINT_RED, rings_sh)
    put(st, pm["bull"], GOLD, rings_sh)
    bale = blur(pm["bale"], P(1.2)).point(lambda v: 255 if v > 120 else 0)
    pm["bale"] = bale
    hstraw = streaks(st, N(65), False, 3.0)
    put(st, pm["bale"], STRAW, shade(st, pm["bale"], base=112, bev=2.6, bev_k=1.3, top=14, bottom=-16, y0=BASE - 24,
                                     y1=BASE, terms=[(strawn, 0.7), (hstraw, 0.9), gr]),
        outline=0.6, outline_col=(12, 8, 3))
    st.img.alpha_composite(tinted(pm["bale_band"], (30, 20, 10), 0.85))
    put(st, pm["barrel"], WOOD, shade(st, pm["barrel"], base=112, bev=3.0, bev_k=1.2, terms=[(vg, 0.7)]),
        outline=0.7, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(pm["gaps"], (14, 8, 4), 0.7))
    put(st, pm["hoops"], IRON, shade(st, pm["hoops"], base=120, bev=0.6, bev_k=1.5))
    put(st, pm["lid"], WOOD_DARK, shade(st, pm["lid"], base=90, bev=0.5))
    put(st, arr, WOOD, shade(st, arr, base=150, bev=0), outline=0.3)
    put(st, fl, [(0, (40, 36, 30)), (128, (150, 140, 120)), (255, (220, 210, 190))], shade(st, fl, base=140, bev=0))
    put(st, pm["bowl"], IRON, shade(st, pm["bowl"], base=116, bev=1.2, bev_k=1.4, top=10, bottom=-20,
                                    y0=BASE - 24, y1=BASE - 16), outline=0.5)
    put(st, pm["rim"], IRON, shade(st, pm["rim"], base=150, bev=0.5, bev_k=1.4))

    # ---- light: dusk ambient, warm pools round the braziers and the gate torches, the arena glow low down.
    torches = [(GATE_X - 26, 70), (GATE_X + 26, 70)]
    cups = st.m()
    for tx, ty in torches:
        st.poly(cups, [(tx - 2.4, ty), (tx + 2.4, ty), (tx + 1.3, ty + 3), (tx - 1.3, ty + 3)])
        st.line(cups, [(tx, ty + 3), (tx, ty + 9)], 1.0)
    put(st, cups, IRON, shade(st, cups, base=110, bev=0.5, bev_k=1.2))
    pools = []
    for fx, fy, _, _ in flames:
        pools.append((radial(st, fx, fy + 6, 58, 34, 22), TORCH, 0.95))
        pools.append((radial(st, fx, fy, 18, 14, 8), TORCH, 0.45))
    for tx, ty in torches:
        pools.append((radial(st, tx, ty + 6, 30, 26, 14), TORCH, 0.7))
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    lt = light_rgb(st, (DUSK[0] + 26, DUSK[1] + 24, DUSK[2] + 18), pools + [(key, (54, 44, 36), 0.6)])
    st.img = light_mult(st.img, lt)

    # Fire: flames on the braziers and torches, glow on what they light and a faint halo in the air.
    outer, core = st.m(), st.m()
    rnd = R(64)
    for fx, fy, h, w in flames:
        flame(st, outer, core, fx, fy, h, w, rnd)
    st.img.alpha_composite(tinted(pm["coals"], (150, 40, 14)))
    for tx, ty in torches:
        flame(st, outer, core, tx, ty + 0.5, 7, 4, rnd)
    halo = st.m()
    for fx, fy, h, _ in flames:
        st.ellipse(halo, fx, fy - h * 0.4, 13, 12)
    for tx, ty in torches:
        st.ellipse(halo, tx, ty - 3, 7, 7)
    st.img.alpha_composite(tinted(blur(halo, P(7)), (255, 140, 60), 0.16))
    paint_flames(st, outer, core)
    a = st.img.getchannel("A")
    st.img = add_light(st.img, mul(blur(halo, P(6)), a), TORCH, 0.3)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- floor: raked sand

START_LINE = 50          # the chalk line in front of the feet (stage 138)


def make_proving_grounds_floor():
    st = Strip(512, 128)
    W = st.W
    g = ground_mask(st, N(80), FLOOR_LIP - 1.5, amp=1.0)
    sn = st.noise(24, 10, N(81), octaves=3, amp=0.9)
    pits = pebbles(st, N(82), 40, FLOOR_LIP + 2, 128, 0.35, 0.7)
    # Rake grooves: across the arena, wider apart toward the front, with a gentle wave.
    grooves, lips = st.m(), st.m()
    rnd = R(83)
    # The sand was raked in passes along the arena: each pass a comb of five tines that wanders gently.
    y = FLOOR_LIP + 2.0
    while y < 132:
        d = 1.0 + (y - FLOOR_LIP) / 70.0         # perspective: grooves spread toward the front
        sp = 1.25 * d
        ph = rnd.uniform(0, 2 * math.pi)
        ph2 = rnd.uniform(0, 2 * math.pi)
        nw = rnd.choice((4, 5, 6, 8))
        amp = rnd.uniform(0.5, 1.0) * d
        for t in range(5):
            yt = y + t * sp
            pts = []
            for i in range(0, 257):
                x = -2 + (W + 4) * i / 256
                pts.append((x, yt + amp * math.sin(2 * math.pi * nw * x / W + ph) +
                            0.35 * d * math.sin(2 * math.pi * 13 * x / W + ph2)))
            st.line(grooves, pts, 0.16 + 0.16 * d)
            st.line(lips, [(px, py + 0.3 + 0.3 * d) for px, py in pts], 0.14 + 0.1 * d)
        y += 5 * sp + rnd.uniform(0.6, 1.6) * d
    # Scuffs where feet and blades broke up the raking, and footprints.
    scuff = st.noise(14, 3, N(84), octaves=3, amp=1.1).point(lambda v: int(clamp((v - 132) * 4, 0, 255)))
    prints, print_lit = st.m(), st.m()
    rnd = R(85)
    for trail in range(6):
        x = rnd.uniform(0, W)
        yy = rnd.uniform(FLOOR_LIP + 6, 100)
        dirx = rnd.choice((-1, 1))
        for step in range(rnd.randint(8, 16)):
            sc = 0.8 + (yy - FLOOR_LIP) / 60
            fy = yy + (1.0 if step % 2 else -1.0) * sc * 1.0
            st.ellipse(prints, x + dirx * 0.7 * sc, fy, 1.7 * sc, 0.85 * sc)
            st.ellipse(prints, x - dirx * 1.5 * sc, fy + 0.05 * sc, 0.9 * sc, 0.7 * sc)
            st.ellipse(print_lit, x + 0.2 * sc * dirx, fy + 0.8 * sc, 2.4 * sc, 0.4 * sc)
            x += dirx * rnd.uniform(5.5, 7.5) * sc
            yy += rnd.uniform(-1.2, 1.2)
    scuff = ImageChops.lighter(scuff, blur(grow(prints, P(1.5)), P(1.5)))
    sh = shade(st, g, base=118, bev=1.2, bev_k=0.8, top=10, bottom=-6, y0=FLOOR_LIP, y1=60,
               terms=[(sn, 0.8), st.grain(N(86), 8), (bevel(pits, P(0.5), 1.4), 0.7)])
    put(st, g, SAND, sh, shadow=(0, -1.6, 2.5, 0.6))
    keep = invert_l(scuff)
    st.img.alpha_composite(tinted(mul(blur(grooves, P(0.2)), keep), (14, 10, 6), 0.8))
    st.img.alpha_composite(tinted(mul(blur(lips, P(0.2)), keep), (200, 172, 128), 0.42))
    st.img.alpha_composite(tinted(blur(prints, P(0.3)), (14, 10, 6), 0.55))
    st.img.alpha_composite(tinted(sub(print_lit, prints), (176, 150, 112), 0.25))
    # The chalk start line with distance ticks: a timed course.
    chalk = st.m()
    st.rect(chalk, -2, START_LINE, W + 2, START_LINE + 0.9)
    for k in range(16):
        x = k * W / 16
        ln = 4.0 if k % 4 == 0 else 2.0
        st.poly(chalk, [(x - 0.5, START_LINE - ln * 0.8), (x + 0.5, START_LINE - ln * 0.8), (x + 0.7, START_LINE + ln),
                        (x - 0.7, START_LINE + ln)])
    wear = st.noise(90, 3, N(87), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 96) * 3.0, 0, 255)))
    st.img.alpha_composite(tinted(mul(mul(blur(chalk, P(0.3)), wear), keep), CHALK, 0.4))
    # Straw bits blown about: thin pale strokes, most near the back.
    straw = st.m()
    rnd = R(88)
    for _ in range(150):
        yy = FLOOR_LIP + 3 + (128 - FLOOR_LIP - 3) * rnd.random() ** 1.8
        x = rnd.uniform(0, W)
        a = rnd.uniform(-0.5, 0.5) + rnd.choice((0, math.pi * 0.5 * rnd.random()))
        ln = rnd.uniform(1.6, 4.0) * (0.7 + (yy - FLOOR_LIP) / 120)
        st.line(straw, [(x, yy), (x + ln * math.cos(a), yy + ln * math.sin(a) * 0.45)], 0.45)
    st.img.alpha_composite(tinted(scale_l(blur(offset(straw, P(0.3), P(0.4)), P(0.3)), 0.5), (0, 0, 0)))
    put(st, straw, STRAW, shade(st, straw, base=170, bev=0, terms=[st.grain(N(89), 20)]))

    # A few things dropped on the sand: spent arrows and small stones.
    shafts, fl, stones = st.m(), st.m(), st.m()
    for x, y0, ln, a in ((92, 42, 22, -0.06), (318, 70, 28, 0.05), (440, 96, 32, -0.04)):
        x1, y1 = x + ln * math.cos(a), y0 + ln * math.sin(a)
        st.line(shafts, [(x, y0), (x1, y1)], 0.55 + y0 / 160)
        st.poly(fl, [(x1 - 3.5, y1 - 1.2), (x1 + 0.5, y1), (x1 - 3.5, y1 + 1.2)])
        st.poly(shafts, [(x - 2.5, y0), (x + 0.5, y0 - 1.0), (x + 0.5, y0 + 1.0)])
    rnd = R(91)
    for _ in range(14):
        x, yy = rnd.uniform(0, W), rnd.uniform(WALK_Y, 120)
        r = rnd.uniform(0.6, 1.3) * (0.8 + yy / 100)
        st.ellipse(stones, x, yy, r * 1.4, r * 0.8)
    st.img.alpha_composite(tinted(scale_l(blur(offset(ImageChops.lighter(shafts, stones), P(0.6), P(0.8)), P(0.6)),
                                          0.6), (0, 0, 0)))
    put(st, shafts, WOOD, shade(st, shafts, base=205, bev=0.4, bev_k=1.0))
    put(st, fl, [(0, (40, 36, 30)), (128, (130, 120, 104)), (255, (200, 190, 170))], shade(st, fl, base=130, bev=0))
    put(st, stones, STONE, shade(st, stones, base=130, bev=0.8, bev_k=1.5, light=(-0.4, -0.9)))

    # Lighting: a dim ambient, the arena's warm light from behind, the front sliding into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    patchy = st.noise(5, 3, N(90), octaves=2, amp=0.4)
    lt = light_rgb(st, (76, 70, 86), [(mul(key, patchy.point(lambda v: int(clamp(v * 1.7, 0, 255)))),
                                       (160, 122, 82), 0.9)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y - 6), P(128), lambda u: 255 * u ** 0.9)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (4, 3, 5), 0.66))
    return st.finish(transparent=True)


JOBS = [
    ("proving_grounds_far", make_proving_grounds_far),
    ("proving_grounds_mid", make_proving_grounds_mid),
    ("proving_grounds_floor", make_proving_grounds_floor),
]
