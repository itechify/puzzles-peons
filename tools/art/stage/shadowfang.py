"""Shadowfang Keep (#60): Archmage Arugal's great hall at night, moonlight through gothic windows, worgen banners.

Layer             Size      y    Speed  Contents
shadowfang_far    1024x128   0   0.25   opaque: coursed grey-blue ashlar under a dark vault (cornice and rib
                                        springers), four engaged pillars with capitals, gothic windows onto
                                        the Silverpine night (a lancet with the full moon at x 270, inside floor 1's
                                        window; a twin lancet; a transomed one; a narrow pair), pale moon shafts, two sconces with cold flames, cobwebs in the
                                        corners. Its bottom rows hide behind mid.
shadowfang_mid    1024x128   0   0.6    transparent: two tattered worgen banners (dim purple-grey, a wolf-head
                                        mark), a suit of armour with a halberd, three iron candelabras with cold
                                        flames, an upright coffin, an iron-bound chest, two tables and knocked-over
                                        chairs, bone piles,
                                        on a strip of flagstone (y 104+).
shadowfang_floor   512x128  88   1.0    transparent rows 0..20, then a stone step, flagstones under a worn dark red
                                        carpet runner (the feet line, row 34, runs along it) and a front band of
                                        big cracked flagstones with rubble and bones that darkens toward the front.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

SEED = 1500

# Cold, slightly blue dressed stone.
STONE = [(0, (4, 5, 9)), (50, (18, 20, 28)), (100, (40, 44, 56)), (128, (56, 61, 75)), (165, (82, 88, 104)),
         (205, (118, 124, 138)), (240, (162, 168, 178)), (255, (204, 208, 214))]
MORTAR = [(0, (3, 3, 6)), (128, (14, 15, 21)), (255, (40, 42, 50))]
STEEL = [(0, (5, 6, 9)), (60, (24, 27, 34)), (128, (60, 66, 78)), (180, (110, 118, 132)), (225, (172, 180, 192)),
         (255, (228, 234, 240))]
BANNER = [(0, (7, 4, 10)), (60, (24, 15, 30)), (128, (46, 32, 54)), (175, (66, 50, 76)), (215, (92, 80, 102)),
          (255, (136, 128, 144))]
SILVER = [(0, (12, 12, 16)), (60, (40, 40, 48)), (128, (86, 86, 96)), (180, (128, 128, 138)), (230, (176, 176, 184)),
          (255, (214, 214, 220))]
BONE = [(0, (10, 9, 8)), (60, (36, 34, 32)), (128, (84, 80, 72)), (180, (128, 122, 108)), (230, (172, 166, 148)),
        (255, (206, 200, 182))]
CARPET = [(0, (8, 2, 3)), (60, (28, 6, 8)), (128, (54, 13, 15)), (180, (78, 24, 24)), (230, (110, 46, 42)),
          (255, (150, 86, 76))]
GOLD_DULL = [(0, (10, 6, 2)), (60, (36, 24, 8)), (128, (84, 60, 24)), (180, (128, 98, 46)), (255, (190, 160, 100))]
WAX = [(0, (20, 20, 22)), (128, (110, 110, 108)), (200, (160, 160, 154)), (255, (210, 210, 204))]

COLD = (150, 200, 255)          # cold candle flame
FLAME_CORE = (226, 240, 255)
MOONLIGHT = (120, 150, 200)


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- shared helpers

def lancet(x0, x1, ys, ya, yb, n=12):
    """A pointed (equilateral, scaled to apex ya) arch from x0 to x1 springing at ys, open down to yb."""
    w = x1 - x0
    k = (ys - ya) / (w * math.sin(math.pi / 3))
    pts = [(x0, yb), (x0, ys)]
    for i in range(1, n + 1):
        a = math.pi - i * (math.pi / 3) / n
        pts.append((x1 + w * math.cos(a), ys - w * math.sin(a) * k))
    for i in range(1, n + 1):
        a = math.pi / 3 - i * (math.pi / 3) / n
        pts.append((x0 + w * math.cos(a), ys - w * math.sin(a) * k))
    pts.append((x1, yb))
    return pts


def courses(st, edges, wmin, wmax, seed, gap=0.6, tone_amp=22, slant=False):
    """Rows of rectangular blocks between successive y edges; block widths scale with the row's height. The last
    block of each row closes the tile exactly, so the pattern wraps. Returns (mask, per-block tone L)."""
    rnd = random.Random(seed)
    m, tone = st.m(), st.m()
    W = st.W
    for y0, y1 in zip(edges, edges[1:]):
        h = y1 - y0
        x = rnd.uniform(4, max(5, wmax * h))
        end = x + W
        while x < end - 1:
            w = rnd.uniform(wmin, wmax) * h
            j = (x + w) % W
            if min(j, W - j) < 4:
                w += 8          # no joint right at the tile edge, so the seam check sees plain stone
            if end - (x + w) < wmin * h * 0.6:
                w = end - x
            g = gap * (0.6 + 0.1 * h)
            t = int(clamp(128 + rnd.uniform(-tone_amp, tone_amp), 1, 255))
            if slant:
                # Seen from above at a slant, the joints lean a little, each its own way.
                s0, s1 = rnd.uniform(-0.12, 0.12) * h, rnd.uniform(-0.12, 0.12) * h
                pts = [(x + g / 2 - s0, y0 + g / 2), (x + w - g / 2 - s1, y0 + g / 2), (x + w - g / 2 + s1, y1 - g / 2),
                       (x + g / 2 + s0, y1 - g / 2)]
                st.poly(m, pts)
                st.poly(tone, pts, fill=t)
            else:
                st.rect(m, x + g / 2, y0 + g / 2, x + w - g / 2, y1 - g / 2)
                st.rect(tone, x + g / 2, y0 + g / 2, x + w - g / 2, y1 - g / 2, fill=t)
            x += w
    return m, tone


def worn(st, m, seed, r=1.0, k=0.9):
    """Chipped edges: the mask blurred, roughened by fine noise and cut again."""
    n = st.noise(int(st.W / 3), int(st.H / 3), seed, octaves=2, amp=1.0)
    soft = add_signed(blur(m, P(r)), n, k)
    return soft.point(lambda v: 255 if v > 150 else (0 if v < 110 else int((v - 110) * 255 / 40)))


def cracks(st, seed, n, x0, x1, y0, y1, step=3.0, length=(6, 16)):
    """Random-walk crack polylines; returns (dark line mask, lit lower-lip mask)."""
    rnd = random.Random(seed)
    m = st.m()
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        ang = rnd.uniform(-0.6, 0.6) + (math.pi if rnd.random() < 0.5 else 0)
        pts = [(x, y)]
        for _ in range(int(rnd.uniform(*length) / step)):
            ang += rnd.uniform(-0.7, 0.7)
            x += math.cos(ang) * step
            y = clamp(y + math.sin(ang) * step * 0.45, y0, y1)
            pts.append((x, y))
            if rnd.random() < 0.15:
                b = ang + rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.2)
                st.line(m, [(x, y), (x + math.cos(b) * step * 1.5, y + math.sin(b) * step * 0.6)], 0.4)
        st.line(m, pts, 0.55)
    return m, sub(offset(m, 0, P(0.6)), m)


def cobweb(st, m, cx, cy, a0, a1, r, seed, rings=4, spokes=5):
    """A corner web: spokes from (cx, cy) between angles a0..a1, sagging rings between them."""
    rnd = random.Random(seed)
    angs = [a0 + (a1 - a0) * i / (spokes - 1) + rnd.uniform(-0.05, 0.05) for i in range(spokes)]
    ends = []
    for a in angs:
        rr = r * rnd.uniform(0.8, 1.05)
        ends.append(rr)
        st.line(m, [(cx, cy), (cx + math.cos(a) * rr, cy + math.sin(a) * rr)], 0.35)
    for k in range(1, rings + 1):
        f = k / (rings + 0.6)
        pts = []
        for i, a in enumerate(angs):
            d = ends[i] * f
            pts.append((cx + math.cos(a) * d, cy + math.sin(a) * d))
            if i < len(angs) - 1:
                am = (a + angs[i + 1]) / 2
                dm = d * (0.86 - 0.04 * k)
                pts.append((cx + math.cos(am) * dm, cy + math.sin(am) * dm + 0.6))
        st.line(m, pts, 0.3)
    # A torn strand hanging down.
    st.line(m, [(cx + math.cos(angs[-1]) * ends[-1] * 0.7, cy + math.sin(angs[-1]) * ends[-1] * 0.7),
                (cx + math.cos(angs[-1]) * ends[-1] * 0.7 + 1, cy + math.sin(angs[-1]) * ends[-1] * 0.7 + r * 0.5)],
            0.3)


def flame(st, img, fx, fy, size=1.0, halo=1.0):
    """A small cold candle flame at (fx, fy) (its base): white-blue core, pale blue tongue, soft halo."""
    tongue = st.m()
    st.poly(tongue, [(fx - 1.3 * size, fy), (fx - 0.9 * size, fy - 2.6 * size), (fx, fy - 5.2 * size),
                     (fx + 0.9 * size, fy - 2.6 * size), (fx + 1.3 * size, fy)])
    st.ellipse(tongue, fx, fy - 0.6 * size, 1.3 * size, 1.1 * size)
    img = add_light(img, blur(tongue, P(0.4)), COLD, 0.85)
    img = add_light(img, radial(st, fx, fy - 1.2 * size, 0.7 * size, 1.4 * size, 0.5), FLAME_CORE, 0.9)
    img = add_light(img, radial(st, fx, fy - 2, 7 * size, 7 * size, 5 * size), COLD, 0.22 * halo)
    return img


# ---------------------------------------------------------------- Shadowfang: far

SF_PILLARS = [142, 398, 654, 910]
SF_WINDOWS = [(270, "moon"), (526, "twin"), (782, "single"), (1002, "narrow"), (1074, "narrow")]
SF_SCONCES = [(142, 60), (654, 60)]
WIN_YS, WIN_YA, WIN_YB = 50, 18, 92      # springing, apex, sill


def window_size(kind):
    return {"twin": 21, "narrow": 10}.get(kind, 17)


def paint_night(st, x0, x1, seed, moon=None):
    """The Silverpine night behind a window: a deep blue sky, a few stars, thin clouds, pine tops, the moon."""
    H = st.size[1]
    grad = Image.new("RGB", (1, H))
    gp = grad.load()
    for y in range(H):
        u = clamp((y / S - WIN_YA) / (WIN_YB - WIN_YA))
        gp[0, y] = (int(8 + 22 * u ** 1.4), int(12 + 30 * u ** 1.4), int(24 + 42 * u ** 1.3))
    sky = grad.resize(st.size).convert("RGBA")
    rnd = random.Random(seed)
    stars = st.m()
    for _ in range(14):
        st.ellipse(stars, rnd.uniform(x0, x1), rnd.uniform(WIN_YA, WIN_YB - 26), 0.35, 0.35)
    sky = add_light(sky, stars, (170, 190, 220), 0.6)
    if moon:
        mx, my, mr = moon
        sky = add_light(sky, radial(st, mx, my, mr * 2.6, mr * 2.6, mr * 1.6), MOONLIGHT, 0.55)
        disc = st.m()
        st.ellipse(disc, mx, my, mr, mr)
        maria = st.noise(60, 18, sx(21), octaves=2, amp=1.0)
        msh = shade(st, disc, base=200, bev=mr * 0.45, bev_k=0.5, light=(-0.7, -0.6), terms=[(maria, 0.5)])
        sky.alpha_composite(material(disc, [(0, (60, 70, 90)), (128, (150, 162, 180)), (200, (196, 206, 218)),
                                            (255, (232, 238, 244))], msh))
    # Thin clouds drifting across, lit from the moon side.
    cl = st.m()
    for _ in range(3):
        cy = rnd.uniform(WIN_YA + 14, WIN_YB - 30)
        cx = rnd.uniform(x0 - 10, x1)
        for j in range(6):
            st.ellipse(cl, cx + j * 4 + rnd.uniform(-1, 1), cy + rnd.uniform(-0.8, 0.8), rnd.uniform(3, 6),
                       rnd.uniform(0.8, 1.6))
    sky.alpha_composite(tinted(blur(cl, P(1.2)), (34, 42, 60), 0.6))
    # Silverpine: a dark ridge of pine tops at the foot of the window.
    pines = st.m()
    x = x0 - 6
    while x < x1 + 6:
        h = rnd.uniform(8, 18)
        base = WIN_YB + 2
        st.poly(pines, [(x - 3.5, base), (x, base - h), (x + 3.5, base)])
        x += rnd.uniform(3, 6)
    st.rect(pines, x0 - 6, WIN_YB - 6, x1 + 6, WIN_YB + 4)
    sky.alpha_composite(tinted(blur(pines, P(0.4)), (6, 9, 14), 0.96))
    return sky


def make_shadowfang_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H

    # Ashlar: coursed blocks ~10 texels tall with worn edges over dark mortar.
    edges = [-3 + 11.6 * k for k in range(13)]
    blocks, tone = courses(st, edges, 2.0, 3.8, sx(1), gap=0.9, tone_amp=24)
    blocks = worn(st, blocks, sx(2), r=0.9, k=0.8)
    chisel = st.noise(150, 20, sx(3), octaves=3, amp=1.0)
    big = st.noise(10, 3, sx(4), octaves=2, amp=0.9)
    damp = st.noise(24, 3, sx(5), octaves=3, amp=1.0)
    mortar = shade(st, st.m(255), base=128, bev=0, terms=[(big, 0.6), st.grain(sx(6), 10)])
    st.img = material(st.m(255), MORTAR, mortar)
    sh = shade(st, blocks, base=116, bev=1.6, bev_k=1.5, terms=[(tone, 0.8), (bevel(chisel, P(0.7), 1.0), 0.4),
                                                               (big, 0.7), (damp, 0.35), st.grain(sx(7), 7)])
    st.img.alpha_composite(material(blocks, STONE, sh))

    # Window reveals: a stone surround (with a hood mould) round a deep opening.
    openings = st.m()
    frames = st.m()
    hoods = st.m()
    sills = st.m()
    for wx, kind in SF_WINDOWS:
        hw = window_size(kind)
        st.poly(openings, lancet(wx - hw, wx + hw, WIN_YS, WIN_YA, WIN_YB))
        st.poly(frames, lancet(wx - hw - 5, wx + hw + 5, WIN_YS, WIN_YA - 6, WIN_YB + 2))
        st.poly(hoods, lancet(wx - hw - 8, wx + hw + 8, WIN_YS, WIN_YA - 9, WIN_YS + 3))
        st.rect(sills, wx - hw - 8, WIN_YB, wx + hw + 8, WIN_YB + 4)
    hood = sub(hoods, grow(frames, P(1)))
    hood = sub(hood, profile_v(st.size, 0, P(WIN_YS + 1), lambda u: 0 if u < 1 else 255))
    hood = mul(hood, profile_v(st.size, 0, P(WIN_YS + 1), lambda u: 255 if u < 1 else 0))
    surround = sub(frames, openings)
    allstone = ImageChops.lighter(ImageChops.lighter(surround, hood), sills)
    st.img.alpha_composite(tinted(scale_l(blur(offset(allstone, P(2), P(2.5)), P(2.5)), 0.8), (0, 0, 0)))
    fnoise = st.noise(90, 12, sx(8), octaves=2, amp=0.8)
    for m, base in ((hood, 140), (surround, 128), (sills, 138)):
        put(st, m, STONE, shade(st, m, base=base, bev=1.4, bev_k=1.6, terms=[(fnoise, 0.5), st.grain(sx(9), 6)]))

    # Engaged pillars: round shafts with a capital and a plinth, and the cornice under the vault.
    pillars = st.m()
    caps = st.m()
    plinths = st.m()
    for px in SF_PILLARS:
        st.rect(pillars, px - 11, 12, px + 11, 128)
        st.poly(caps, [(px - 16, 20), (px + 16, 20), (px + 13, 25), (px + 11, 30), (px - 11, 30), (px - 13, 25)])
        st.rect(caps, px - 17, 17, px + 17, 21)
        st.rect(plinths, px - 15, 98, px + 15, 128)
    cornice = st.m()
    st.rect(cornice, -2, 9, W + 2, 13.5)
    cornice_lip = st.m()
    st.rect(cornice_lip, -2, 13.5, W + 2, 15)
    # Rib springers: from each capital, curved ribs fan up into the vault.
    ribs = st.m()
    for px in SF_PILLARS:
        for side in (-1, 1):
            pts = []
            for i in range(9):
                u = i / 8
                pts.append((px + side * (12 + 70 * u ** 1.6), 18 - 18 * math.sin(u * math.pi / 2) ** 0.8))
            st.line(ribs, pts, 3.2)
            pts = [(px + side * (12 + 34 * (i / 8) ** 1.3), 18 - 20 * (i / 8) ** 0.7) for i in range(9)]
            st.line(ribs, pts, 2.2)
    allarch = ImageChops.lighter(ImageChops.lighter(pillars, caps), ImageChops.lighter(plinths, cornice))
    st.img.alpha_composite(tinted(scale_l(blur(offset(ImageChops.lighter(allarch, ribs), P(3), P(2)), P(4)), 0.8),
                                  (0, 0, 0)))
    # Pillars read as round: a lit left third falling off to a dark right edge.
    cyl_row = Image.new("L", (st.W * S, 1), 128)
    cp = cyl_row.load()
    for xx in range(st.W * S):
        u = xx / S
        for px in SF_PILLARS:
            d = (u - px + st.W / 2) % st.W - st.W / 2
            if abs(d) <= 12:
                q = (d + 11) / 22
                cp[xx, 0] = int(clamp(128 + 40 * math.sin(math.pi * clamp(q * 1.3)) - 56 * smoothstep(0.55, 1.0, q),
                                      0, 255))
    cyl = st.tile(cyl_row.resize((st.W * S, st.H * S)))
    pn = st.noise(40, 30, sx(10), octaves=3, amp=0.8)
    # Coursed drums on the shafts.
    drums = st.m()
    for px in SF_PILLARS:
        for k in range(10):
            yy = 30 + k * 9.5
            st.line(drums, [(px - 11, yy), (px + 11, yy)], 0.6)
    put(st, pillars, STONE, shade(st, pillars, base=124, bev=1.0, bev_k=1.2,
                                  terms=[(cyl, 1.0), (pn, 0.5), st.grain(sx(11), 6), (damp, 0.3)]))
    st.img.alpha_composite(tinted(mul(drums, pillars), (8, 9, 14), 0.55))
    put(st, ribs, STONE, shade(st, ribs, base=118, bev=1.0, bev_k=1.6, terms=[(pn, 0.4)]))
    put(st, cornice, STONE, shade(st, cornice, base=126, bev=1.0, bev_k=1.4, top=26, bottom=-30, y0=9, y1=13.5,
                                  terms=[(fnoise, 0.5)]))
    st.img.alpha_composite(tinted(cornice_lip, (6, 6, 10), 0.8))
    put(st, caps, STONE, shade(st, caps, base=136, bev=1.2, bev_k=1.6, top=20, bottom=-30, y0=17, y1=30,
                               terms=[(cyl, 0.6), (pn, 0.4)]), outline=0.5, outline_col=(4, 4, 8), outline_a=0.6)
    put(st, plinths, STONE, shade(st, plinths, base=122, bev=1.2, bev_k=1.4, top=20, bottom=-10, y0=98, y1=108,
                                  terms=[(pn, 0.4)]))

    # Light: cold dim ambient, moonlight spilling under each window, the sconces' cold pools.
    pools = []
    for wx, kind in SF_WINDOWS:
        pools.append((radial(st, wx + 22, 98, 50, 26, 22), MOONLIGHT, 0.75))
        pools.append((radial(st, wx, 58, 36, 46, 20), MOONLIGHT, 0.45))
    for px, py in SF_SCONCES:
        pools.append((radial(st, px, py, 34, 30, 18), COLD, 0.45))
    lt = light_rgb(st, (56, 60, 80), pools)
    st.img = light_mult(st.img, lt)

    # The night through the openings, with tracery silhouetted against it.
    night = Image.new("RGBA", st.size, (0, 0, 0, 0))
    for i, (wx, kind) in enumerate(SF_WINDOWS):
        hw = window_size(kind)
        moon = (wx - 6, WIN_YA + 22, 7.5) if kind == "moon" else None
        part = paint_night(st, wx - hw, wx + hw, sx(50 + i), moon)
        win = st.m()
        st.poly(win, lancet(wx - hw, wx + hw, WIN_YS, WIN_YA, WIN_YB))
        part.putalpha(win)
        night.alpha_composite(part)
    st.img.alpha_composite(night)
    tracery = st.m()
    bars = st.m()
    for wx, kind in SF_WINDOWS:
        hw = window_size(kind)
        if kind == "twin":
            st.rect(tracery, wx - 1.6, WIN_YS - 6, wx + 1.6, WIN_YB)
            st.poly(tracery, lancet(wx - hw + 2, wx - 1, WIN_YS, WIN_YS - 14, WIN_YS + 1))
            st.poly(tracery, lancet(wx + 1, wx + hw - 2, WIN_YS, WIN_YS - 14, WIN_YS + 1))
            ring = st.m()
            st.ellipse(ring, wx, WIN_YA + 13, 6.5, 6.5)
            hole = st.m()
            st.ellipse(hole, wx, WIN_YA + 13, 4.8, 4.8)
            tracery = ImageChops.lighter(tracery, sub(ring, hole))
            # Hollow out the twin lancets again (the lancet shapes above were filled).
            inner = st.m()
            st.poly(inner, lancet(wx - hw + 3.4, wx - 2.4, WIN_YS, WIN_YS - 12, WIN_YB))
            st.poly(inner, lancet(wx + 2.4, wx + hw - 3.4, WIN_YS, WIN_YS - 12, WIN_YB))
            tracery = sub(tracery, inner)
        elif kind == "narrow":
            st.rect(tracery, wx - hw, 62, wx + hw, 64)
        elif kind == "single":
            st.rect(tracery, wx - 1.2, WIN_YA + 4, wx + 1.2, WIN_YB)
            st.rect(tracery, wx - hw, 64, wx + hw, 66.4)
        else:
            st.rect(tracery, wx - hw, 70, wx + hw, 72.2)
        # Leaded panes: a thin diamond lattice.
        for k in range(-8, 9):
            st.line(bars, [(wx + k * 6 - 40, WIN_YB), (wx + k * 6 + 40, WIN_YB - 80)], 0.3)
            st.line(bars, [(wx + k * 6 + 40, WIN_YB), (wx + k * 6 - 40, WIN_YB - 80)], 0.3)
    bars = mul(bars, openings)
    tracery = mul(tracery, openings)
    st.img.alpha_composite(tinted(bars, (6, 8, 12), 0.55))
    st.img.alpha_composite(material(tracery, STONE, shade(st, tracery, base=70, bev=0.8, bev_k=1.4,
                                                          light=(0.6, -0.8))))
    st.img = add_light(st.img, mul(sub(tracery, offset(tracery, P(-0.8), 0)), openings), MOONLIGHT, 0.35)
    # The reveal's inner shadow just inside the opening.
    lip = sub(openings, grow(openings, -P(2)))
    st.img.alpha_composite(tinted(blur(lip, P(0.6)), (4, 5, 9), 0.85))

    # Moon shafts: pale beams falling down and to the right from each window.
    shafts = st.m()
    for wx, kind in SF_WINDOWS:
        hw = window_size(kind)
        st.poly(shafts, [(wx - hw + 2, WIN_YS - 10), (wx + hw - 2, WIN_YS - 20), (wx + hw + 70, 128),
                         (wx - hw + 34, 128)])
    beams = st.m()
    for wx, kind in SF_WINDOWS:
        st.poly(beams, [(wx - 6, WIN_YS - 4), (wx - 1, WIN_YS - 6), (wx + 48, 128), (wx + 38, 128)])
        st.poly(beams, [(wx + 7, WIN_YS - 8), (wx + 10, WIN_YS - 8), (wx + 64, 128), (wx + 58, 128)])
    fade = profile_v(st.size, P(WIN_YS - 20), P(128), lambda u: 255 * (1 - u) ** 0.8 * smoothstep(0, 0.12, u))
    st.img = add_light(st.img, mul(blur(shafts, P(6)), fade), MOONLIGHT, 0.38)
    st.img = add_light(st.img, mul(blur(beams, P(2.5)), fade), MOONLIGHT, 0.28)

    # Sconces: an iron bracket on the pillar, a cup and a cold flame.
    for px, py in SF_SCONCES:
        iron = st.m()
        st.rect(iron, px - 3, py + 3, px + 3, py + 12)                    # back plate
        st.poly(iron, [(px - 1, py + 8), (px + 1, py + 8), (px + 1, py + 2), (px - 1, py + 2)])
        st.poly(iron, [(px - 5, py), (px + 5, py), (px + 3, py + 3), (px - 3, py + 3)])   # cup
        st.img.alpha_composite(tinted(blur(offset(iron, P(1.5), P(1.5)), P(1.2)), (0, 0, 0), 0.7))
        put(st, iron, IRON, shade(st, iron, base=110, bev=0.8, bev_k=1.6))
        candle = st.m()
        st.rect(candle, px - 1.4, py - 5, px + 1.4, py)
        put(st, candle, WAX, shade(st, candle, base=110, bev=0.6, bev_k=1.2))
        st.img = flame(st, st.img, px, py - 5, size=1.0, halo=1.0)

    # Cobwebs in the corners between the pillars and the cornice, and one in a window head.
    web = st.m()
    for i, px in enumerate(SF_PILLARS):
        if i % 2 == 0:
            cobweb(st, web, px + 17, 15, 0.0, math.pi / 2, 16, sx(30 + i))
        else:
            cobweb(st, web, px - 17, 15, math.pi / 2, math.pi, 13, sx(30 + i))
    cobweb(st, web, 782 - 17, 64, -math.pi / 2, 0, 9, sx(40))
    st.img.alpha_composite(tinted(blur(web, P(0.25)), (150, 160, 178), 0.32))

    # The vault: darkness from the top, a cold haze low down so the wall sits back.
    ceil = profile_v(st.size, 0, P(40), lambda u: 255 * (1 - u) ** 1.5)
    st.img.alpha_composite(tinted(ceil, (2, 2, 6), 0.75))
    low = profile_v(st.size, P(70), P(128), lambda u: 255 * u)
    st.img.alpha_composite(tinted(low, (4, 5, 10), 0.4))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Shadowfang: mid

GROUND_Y = 104


def worgen_banner(st, masks, x, top, w, h, seed):
    """A tattered worgen banner: dim purple-grey cloth on a pole, a ragged foot with tears and a hole, silver
    trim and a howling wolf's head."""
    rnd = random.Random(seed)
    st.rect(masks["pole"], x - 4, top, x + w + 4, top + 2.6)
    for ex in (x - 4, x + w + 4):
        st.poly(masks["pole_ends"], [(ex - 2, top - 1), (ex + 2, top - 1), (ex + 1, top + 4), (ex - 1, top + 4)])
    y0 = top + 2.6
    pts = [(x, y0), (x + w, y0), (x + w + 0.5, y0 + h * 0.7)]
    n = 9
    for i in range(n + 1):
        u = 1 - i / n
        depth = rnd.uniform(0, h * 0.22) if i % 2 else rnd.uniform(0, h * 0.06)
        pts.append((x + w * u + rnd.uniform(-0.8, 0.8), y0 + h - depth))
    pts.append((x - 0.5, y0 + h * 0.7))
    st.poly(masks["cloth"], pts)
    # Tears up from the foot and a moth-eaten hole.
    for _ in range(2):
        tx = x + rnd.uniform(0.2, 0.8) * w
        st.poly(masks["tears"], [(tx - 1.4, y0 + h + 1), (tx + 1.4, y0 + h + 1), (tx + 0.3, y0 + h * rnd.uniform(0.62, 0.75))])
    st.ellipse(masks["tears"], x + w * rnd.uniform(0.25, 0.75), y0 + h * 0.66, 1.6, 1.2)
    st.poly(masks["trim_in"], [(x + 2, y0 + 1.5), (x + w - 2, y0 + 1.5), (x + w - 2, y0 + h * 0.62),
                               (x + 2, y0 + h * 0.62)])
    # The mark: a wolf's head, ears up, muzzle down, with a ruff.
    cx, cy, s = x + w / 2, y0 + h * 0.34, w * 0.36
    head = [(-0.55, -0.95), (-0.18, -0.48), (0, -0.55), (0.18, -0.48), (0.55, -0.95), (0.62, -0.28), (0.82, 0.05),
            (0.56, 0.12), (0.62, 0.36), (0.34, 0.42), (0.16, 0.96), (-0.16, 0.96), (-0.34, 0.42), (-0.62, 0.36),
            (-0.56, 0.12), (-0.82, 0.05), (-0.62, -0.28)]
    st.poly(masks["mark"], [(cx + px * s, cy + py * s) for px, py in head])
    for side in (-1, 1):
        st.poly(masks["eyes"], [(cx + side * 0.14 * s, cy - 0.02 * s), (cx + side * 0.42 * s, cy - 0.16 * s),
                                (cx + side * 0.36 * s, cy + 0.06 * s)])
    st.poly(masks["eyes"], [(cx - 0.12 * s, cy + 0.62 * s), (cx + 0.12 * s, cy + 0.62 * s), (cx, cy + 0.8 * s)])


def armour(st, masks, cx, b):
    """A suit of plate on a plinth, holding a halberd."""
    st.rect(masks["plinth"], cx - 12, b - 4, cx + 12, b)
    st.rect(masks["plinth"], cx - 13.5, b - 5.5, cx + 13.5, b - 3.5)
    for side in (-1, 1):
        lx = cx + side * 4.4
        st.poly(masks["plate"], [(lx - 2.8, b - 25), (lx + 2.8, b - 25), (lx + 2.3, b - 8), (lx - 2.3, b - 8)])
        st.ellipse(masks["plate"], lx + side * 0.3, b - 7, 3.4, 2.0)                       # sabaton
        st.ellipse(masks["joint"], lx, b - 16, 3.0, 2.4)                                   # knee
        st.ellipse(masks["plate"], cx + side * 10.5, b - 46, 5.4, 4.2)                      # pauldron
        st.poly(masks["plate"], [(cx + side * 13.5, b - 45), (cx + side * 9.5, b - 45),
                                 (cx + side * 10.2, b - 29), (cx + side * 13.6, b - 29)])  # arm
        st.ellipse(masks["joint"], cx + side * 11.8, b - 37, 2.4, 2.0)                     # elbow
        st.ellipse(masks["joint"], cx + side * 12.0, b - 28, 2.4, 2.6)                     # gauntlet
    st.poly(masks["plate"], [(cx - 10, b - 33), (cx + 10, b - 33), (cx + 11, b - 23), (cx - 11, b - 23)])   # tassets
    st.poly(masks["plate"], [(cx - 9, b - 49), (cx + 9, b - 49), (cx + 9, b - 40), (cx + 6, b - 33),
                             (cx - 6, b - 33), (cx - 9, b - 40)])                                         # cuirass
    st.rect(masks["joint"], cx - 4.5, b - 52, cx + 4.5, b - 48.5)                                         # gorget
    st.ellipse(masks["plate"], cx, b - 57, 5.4, 6.4)                                                      # helm
    st.poly(masks["plate"], [(cx - 0.8, b - 64.5), (cx + 0.8, b - 64.5), (cx + 1.6, b - 61), (cx - 1.6, b - 61)])
    st.line(masks["slits"], [(cx - 3.8, b - 57.5), (cx + 3.8, b - 57.5)], 0.9)
    st.line(masks["slits"], [(cx, b - 56), (cx, b - 52.5)], 0.6)
    st.line(masks["slits"], [(cx - 7, b - 41), (cx, b - 36), (cx + 7, b - 41)], 0.4)
    for yy in (b - 30, b - 26.5):
        st.line(masks["slits"], [(cx - 10.4, yy), (cx + 10.4, yy)], 0.4)
    # The halberd in the right hand.
    hx = cx + 12.3
    st.line(masks["shaft"], [(hx, b - 4), (hx, b - 78)], 1.3)
    st.poly(masks["blade"], [(hx + 0.6, b - 72), (hx + 7, b - 75), (hx + 8.4, b - 68), (hx + 7, b - 62),
                             (hx + 0.6, b - 65)])
    st.poly(masks["blade"], [(hx - 0.6, b - 71), (hx - 4.5, b - 69), (hx - 0.6, b - 66.5)])
    st.poly(masks["blade"], [(hx - 0.9, b - 78), (hx, b - 84), (hx + 0.9, b - 78)])


def candelabra(st, masks, cx, b, hgt, seed):
    """A standing iron candelabra: tripod feet, a knopped stem, curved arms with three cups and candles."""
    rnd = random.Random(seed)
    top = b - hgt
    for dx in (-6, 0, 6):
        st.line(masks["iron"], [(cx, b - 7), (cx + dx * 1.2, b)], 2.0)
    st.ellipse(masks["iron"], cx, b - 7, 3.4, 2.2)
    st.rect(masks["iron"], cx - 1.4, top + 8, cx + 1.4, b - 6)
    for yy in (b - hgt * 0.35, b - hgt * 0.65):
        st.ellipse(masks["iron"], cx, yy, 2.8, 1.9)
    arm = [(cx - 12 + 24 * i / 12, top + 4 + 7 * math.sin(math.pi * i / 12)) for i in range(13)]
    st.line(masks["iron"], arm, 2.0)
    flames = []
    for dx, lift in ((-12, 0), (0, -4), (12, 0)):
        x, y = cx + dx, top + 4 + lift
        if dx == 0:
            st.rect(masks["iron"], cx - 1.4, y, cx + 1.4, top + 11)
        st.poly(masks["iron"], [(x - 3.4, y), (x + 3.4, y), (x + 1.8, y + 2.6), (x - 1.8, y + 2.6)])
        ch = rnd.uniform(4, 8.5)
        st.rect(masks["wax"], x - 1.6, y - ch, x + 1.6, y)
        st.ellipse(masks["wax"], x + 1.6, y - ch * 0.4, 0.8, 1.4)          # a drip
        flames.append((x, y - ch))
    return flames


def coffin(st, masks, cx, b, h, lean):
    """An upright coffin leaning on the wall: six-sided lid with a cross."""
    w = h * 0.42

    def q(px, py):
        return (cx + px + lean * (b - py), py)
    pts = [q(-w * 0.32, b - h), q(w * 0.32, b - h), q(w * 0.5, b - h * 0.74), q(w * 0.36, b), q(-w * 0.36, b),
           q(-w * 0.5, b - h * 0.74)]
    st.poly(masks["box"], pts)
    inner = [q(-w * 0.24, b - h + 2.5), q(w * 0.24, b - h + 2.5), q(w * 0.38, b - h * 0.74), q(w * 0.27, b - 2.5),
             q(-w * 0.27, b - 2.5), q(-w * 0.38, b - h * 0.74)]
    st.poly(masks["lid"], inner)
    st.poly(masks["cross"], [q(-0.9, b - h * 0.86), q(0.9, b - h * 0.86), q(0.9, b - h * 0.4), q(-0.9, b - h * 0.4)])
    st.poly(masks["cross"], [q(-w * 0.18, b - h * 0.74), q(w * 0.18, b - h * 0.74), q(w * 0.18, b - h * 0.7),
                             q(-w * 0.18, b - h * 0.7)])


def chest(st, masks, x, b, w=30, h=13):
    """An iron-bound chest with a rounded lid, the lid's front strap and a lock plate."""
    st.rect(masks["box"], x, b - h, x + w, b)
    st.ellipse(masks["box"], x + w / 2, b - h, w / 2, 5)
    st.rect(masks["holes"], x, b - h - 0.3, x + w, b - h + 0.5)
    for bx in (x + 4, x + w - 7):
        st.rect(masks["cross"], bx, b - h - 4.2, bx + 3, b)
    st.rect(masks["cross"], x + w / 2 - 2.5, b - h - 1.5, x + w / 2 + 2.5, b - h + 4)
    st.rect(masks["cross"], x - 0.5, b - 2.5, x + w + 0.5, b)


def bones(st, masks, x0, x1, b, n, skulls, seed):
    """A heap of bones (shafts with knobbed ends) and skulls on the ground."""
    rnd = random.Random(seed)
    for _ in range(n):
        u = rnd.random()
        cx = x0 + (x1 - x0) * u
        cy = b - rnd.uniform(0.5, 1.0) * 5 * math.sin(math.pi * u) - 1
        ln = rnd.uniform(7, 13)
        a = rnd.uniform(-0.5, 0.5) + (math.pi if rnd.random() < 0.5 else 0)
        p0 = (cx - math.cos(a) * ln / 2, cy - math.sin(a) * ln / 2)
        p1 = (cx + math.cos(a) * ln / 2, cy + math.sin(a) * ln / 2)
        st.line(masks["bone"], [p0, p1], 1.8)
        for p in (p0, p1):
            st.ellipse(masks["bone"], p[0], p[1] - 0.6, 1.6, 1.3)
            st.ellipse(masks["bone"], p[0], p[1] + 0.7, 1.5, 1.2)
    for k in range(skulls):
        cx = x0 + (x1 - x0) * rnd.uniform(0.3, 0.7) + k * 9
        cy = b - 5.5 - rnd.uniform(0, 2)
        st.ellipse(masks["bone"], cx, cy, 4.6, 4.0)
        st.rect(masks["bone"], cx - 2.6, cy + 1.5, cx + 2.6, cy + 5.4)
        for side in (-1, 1):
            st.ellipse(masks["holes"], cx + side * 1.8, cy + 0.6, 1.3, 1.4)
        st.poly(masks["holes"], [(cx - 0.5, cy + 3.2), (cx + 0.5, cy + 3.2), (cx, cy + 2.0)])
        st.line(masks["holes"], [(cx - 1.8, cy + 4.6), (cx + 1.8, cy + 4.6)], 0.4)


def table_and_chair(st, masks, x, b, broken=True, chair_side=1, tip=0.0):
    """A heavy table (one leg snapped and lying on the floor when broken, the top sagging on that side) and a
    high-backed chair knocked askew beside it (tip: lean in radians, about its back foot)."""
    sag = 3.0 if broken else 0.0
    st.poly(masks["wood"], [(x - 3, b - 22 + sag), (x + 40, b - 22), (x + 40, b - 18), (x - 3, b - 18 + sag)])
    st.poly(masks["holes"], [(x - 1, b - 18.6 + sag), (x + 38, b - 18.6), (x + 38, b - 18), (x - 1, b - 18 + sag)])
    st.poly(masks["wood"], [(x + 1, b - 18 + sag), (x + 36, b - 18), (x + 36, b - 15), (x + 1, b - 15 + sag)])
    st.rect(masks["wood"], x + 32, b - 18, x + 36, b)
    if broken:
        st.rect(masks["wood"], x + 1, b - 15 + sag, x + 5, b - 9 + sag)                                # stump
        st.poly(masks["holes"], [(x + 1, b - 9 + sag), (x + 3, b - 11 + sag), (x + 5, b - 9 + sag)])
        st.poly(masks["wood"], [(x + 6, b), (x + 20, b - 3.6), (x + 21, b - 0.2), (x + 7, b + 1)])    # the leg
    else:
        st.rect(masks["wood"], x + 1, b - 18, x + 5, b)
        st.rect(masks["wood"], x + 5, b - 7, x + 32, b - 5.4)
    # The chair, side on: back posts and slats, seat, legs; rotated by `tip` about its back foot.
    cx = x + (50 if chair_side > 0 else -22)
    fx = cx + (14 if chair_side > 0 else 0)
    ca, sa = math.cos(tip), math.sin(tip)

    def r(pts):
        out = []
        for px, py in pts:
            dx, dy = px - fx, py - b
            out.append((fx + dx * ca - dy * sa, b + dx * sa + dy * ca))
        return out
    d = 1 if chair_side > 0 else -1
    back = cx + (12 if chair_side > 0 else 0)
    st.poly(masks["wood"], r([(back, b - 30), (back + 2.6, b - 30), (back + 2.6, b), (back, b)]))       # back post
    st.poly(masks["wood"], r([(back - 2.2 * d, b - 31.5), (back + 4.8 * d, b - 31.5), (back + 4.8 * d, b - 29),
                              (back - 2.2 * d, b - 29)]))                                               # finial
    st.poly(masks["wood"], r([(cx - 1, b - 13), (cx + 15, b - 13), (cx + 15, b - 10.6), (cx - 1, b - 10.6)]))  # seat
    front = cx + (0 if chair_side > 0 else 12)
    st.poly(masks["wood"], r([(front, b - 11), (front + 2.4, b - 11), (front + 2.4, b), (front, b)]))  # front leg
    st.poly(masks["wood"], r([(cx + 1, b - 5), (cx + 13, b - 5), (cx + 13, b - 3.8), (cx + 1, b - 3.8)]))   # rung
    for yy in (b - 26, b - 20):
        st.poly(masks["wood"], r([(back - 0.5 * d, yy), (back + 3 * d, yy), (back + 3 * d, yy + 1.6),
                                  (back - 0.5 * d, yy + 1.6)]))


def make_shadowfang_mid():
    st = Strip(1024, 128)
    W = st.W
    # The flagstone strip: a straight-ish stone edge, big slabs with joints.
    g = ground_mask(st, sx(101), GROUND_Y, amp=0.7)
    slabs, tone = courses(st, [GROUND_Y - 2, GROUND_Y + 6, GROUND_Y + 15, GROUND_Y + 26],
                          2.4, 5.0, sx(102), gap=0.8, tone_amp=20)
    slabs = mul(slabs, g)
    gn = st.noise(60, 4, sx(103), octaves=3, amp=0.9)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-1.5)), P(3)), (0, 0, 0), 0.6))
    put(st, g, MORTAR, shade(st, g, base=110, bev=0, terms=[st.grain(sx(104), 8)]))
    cr, cr_lip = cracks(st, sx(105), 22, 0, W, GROUND_Y + 1, GROUND_Y + 22)
    sh = shade(st, slabs, base=104, bev=1.0, bev_k=1.0, top=10, bottom=-40, y0=GROUND_Y - 2, y1=128,
               terms=[(tone, 0.8), (gn, 0.7), st.grain(sx(106), 8)])
    put(st, slabs, STONE, sh)
    st.img.alpha_composite(tinted(mul(cr, slabs), (4, 4, 8), 0.8))
    st.img.alpha_composite(tinted(mul(cr_lip, slabs), (120, 130, 150), 0.25))

    # Worgen banners hang from the dark above: the farthest props.
    bm = {k: st.m() for k in ("pole", "pole_ends", "cloth", "tears", "trim_in", "mark", "eyes")}
    worgen_banner(st, bm, 176, 0, 36, 64, sx(110))
    worgen_banner(st, bm, 680, 0, 36, 74, sx(111))
    cloth = sub(bm["cloth"], bm["tears"])
    row = Image.new("L", (st.W * S, 1))
    rp = row.load()
    for xx in range(st.W * S):
        u = xx / S
        rp[xx, 0] = int(128 + 42 * math.sin(u * 2 * math.pi / 7.0) + 16 * math.sin(u * 2 * math.pi / 2.9 + 1))
    folds = st.tile(row.resize((st.W * S, st.H * S)))
    fn = st.noise(int(W / 6), 2, sx(112), octaves=2, amp=1.0)
    grime = st.noise(90, 16, sx(113), octaves=3, amp=1.0)
    csh = shade(st, cloth, base=112, bev=1.2, bev_k=1.0, top=18, bottom=-44, y0=0, y1=66,
                terms=[(folds, 0.9), (fn, 0.5), (grime, 0.5), st.grain(sx(114), 6)])
    put(st, cloth, BANNER, csh, outline=0.7, outline_col=(6, 3, 8), shadow=(3, 3, 3, 0.6))
    trim = mul(sub(cloth, bm["trim_in"]), profile_v(st.size, 0, P(50), lambda u: 255 if u < 1 else 0))
    put(st, trim, SILVER, shade(st, trim, base=110, bev=0.6, bev_k=1.0, top=10, bottom=-30, y0=0, y1=50,
                                terms=[(folds, 0.5)]))
    mark = sub(mul(bm["mark"], cloth), bm["eyes"])
    put(st, mark, SILVER, shade(st, mark, base=120, bev=0.8, bev_k=1.3, terms=[(folds, 0.5), (grime, 0.5)]))
    put(st, bm["pole"], IRON, shade(st, bm["pole"], base=118, bev=0.9, bev_k=1.5, top=36, bottom=-36, y0=0, y1=2.6))
    put(st, bm["pole_ends"], IRON, shade(st, bm["pole_ends"], base=150, bev=0.8, bev_k=1.5))

    # Props on the flagstones.
    pm = {k: st.m() for k in ("plinth", "plate", "joint", "slits", "shaft", "blade", "iron", "wax", "box", "lid",
                               "cross", "bone", "holes", "wood")}
    base = GROUND_Y + 6
    armour(st, pm, 106, base)
    flames = []
    flames += candelabra(st, pm, 230, base, 54, sx(120))
    flames += candelabra(st, pm, 586, base + 1, 42, sx(121))
    flames += candelabra(st, pm, 866, base, 50, sx(122))
    bones(st, pm, 252, 286, base + 1, 10, 1, sx(123))
    table_and_chair(st, pm, 316, base + 1, broken=True, chair_side=1, tip=0.18)
    coffin(st, pm, 470, base, 46, 0.12)
    bones(st, pm, 494, 530, base + 1, 14, 2, sx(124))
    table_and_chair(st, pm, 760, base + 1, broken=False, chair_side=-1, tip=-0.05)
    chest(st, pm, 622, base + 1)
    bones(st, pm, 940, 966, base + 1, 8, 1, sx(125))

    solid = st.m()
    for k in ("plinth", "plate", "box", "wood", "bone"):
        solid = ImageChops.lighter(solid, pm[k])
    foot = mul(solid, profile_v(st.size, P(base - 14), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.9), (0, 0, 0)))
    tall = ImageChops.lighter(ImageChops.lighter(pm["plate"], pm["box"]), pm["shaft"])
    st.img.alpha_composite(tinted(scale_l(blur(offset(tall, P(4), P(1.5)), P(3)), 0.45), (0, 0, 0)))

    vgrain = streaks(st, sx(130), vertical=True, density=1.6)
    hgrain = streaks(st, sx(131), vertical=False, density=1.6)
    rust = st.noise(80, 6, sx(132), octaves=3, amp=0.9)
    put(st, pm["plinth"], STONE, shade(st, pm["plinth"], base=124, bev=1.0, bev_k=1.4, top=20, bottom=-20,
                                       y0=base - 6, y1=base), outline=0.6, outline_col=(4, 4, 8))
    put(st, pm["shaft"], WOOD_DARK, shade(st, pm["shaft"], base=120, bev=0.5, bev_k=1.2, terms=[(vgrain, 0.4)]),
        outline=0.5)
    put(st, pm["plate"], STEEL, shade(st, pm["plate"], base=118, bev=1.8, bev_k=1.8, light=(-0.7, -0.7),
                                      terms=[(rust, 0.4), st.grain(sx(133), 6)]), outline=0.7, outline_col=(3, 4, 7))
    put(st, pm["joint"], STEEL, shade(st, pm["joint"], base=104, bev=0.9, bev_k=1.6), outline=0.4,
        outline_col=(3, 4, 7))
    st.img.alpha_composite(tinted(pm["slits"], (2, 2, 4), 0.9))
    put(st, pm["blade"], STEEL, shade(st, pm["blade"], base=140, bev=0.8, bev_k=1.8), outline=0.5)
    put(st, pm["box"], WOOD_DARK, shade(st, pm["box"], base=106, bev=1.6, bev_k=1.2, terms=[(vgrain, 0.8)]),
        outline=0.8, outline_col=(4, 3, 2))
    put(st, pm["lid"], WOOD_DARK, shade(st, pm["lid"], base=120, bev=1.0, bev_k=1.4, terms=[(vgrain, 0.7)]))
    put(st, pm["cross"], IRON, shade(st, pm["cross"], base=130, bev=0.5, bev_k=1.5))
    put(st, pm["wood"], WOOD_DARK, shade(st, pm["wood"], base=118, bev=0.8, bev_k=1.2, terms=[(hgrain, 0.7)]),
        outline=0.6, outline_col=(4, 3, 2))
    put(st, pm["bone"], BONE, shade(st, pm["bone"], base=118, bev=0.8, bev_k=1.6, terms=[st.grain(sx(134), 10)]),
        outline=0.4, outline_col=(6, 5, 4))
    st.img.alpha_composite(tinted(mul(pm["holes"], ImageChops.lighter(ImageChops.lighter(pm["bone"], pm["wood"]), pm["box"])), (6, 5, 4), 0.95))
    put(st, pm["iron"], IRON, shade(st, pm["iron"], base=112, bev=0.9, bev_k=1.6), outline=0.7,
        outline_col=(3, 3, 6))
    put(st, pm["wax"], WAX, shade(st, pm["wax"], base=104, bev=0.6, bev_k=1.2, light=(0.0, -1.0)))

    # Light: cold dim ambient, a moonlit key from the upper left, the candles' cold pools.
    pools = [(radial(st, fx, fy + 10, 26, 24, 14), COLD, 0.5) for fx, fy in flames[::3]]
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    lt = light_rgb(st, (84, 90, 116), pools + [(key, (40, 46, 62), 0.7)])
    st.img = light_mult(st.img, lt)
    # A cold rim on the armour's lit edges.
    rim = mul(sub(pm["plate"], offset(pm["plate"], P(0.8), P(0.8))), st.img.getchannel("A"))
    st.img = add_light(st.img, blur(rim, P(0.3)), MOONLIGHT, 0.4)
    halo, tongue, core = st.m(), st.m(), st.m()
    for fx, fy in flames:
        halo = ImageChops.lighter(halo, radial(st, fx, fy - 2.5, 6, 6, 4))
        z = 1.15
        st.poly(tongue, [(fx - 1.3 * z, fy), (fx - 0.9 * z, fy - 2.6 * z), (fx, fy - 5.2 * z),
                         (fx + 0.9 * z, fy - 2.6 * z), (fx + 1.3 * z, fy)])
        st.ellipse(tongue, fx, fy - 0.6 * z, 1.3 * z, 1.1 * z)
        st.ellipse(core, fx, fy - 1.3 * z, 0.6 * z, 1.3 * z)
    st.img.alpha_composite(tinted(halo, COLD, 0.16))
    st.img.alpha_composite(tinted(blur(tongue, P(0.4)), (130, 176, 240), 0.9))
    st.img.alpha_composite(tinted(blur(core, P(0.3)), FLAME_CORE, 0.95))
    # Cobwebs on the armour's halberd and a candelabra.
    web = st.m()
    cobweb(st, web, 118.3, base - 66, math.pi * 0.55, math.pi * 0.95, 9, sx(140), rings=3, spokes=4)
    cobweb(st, web, 877, base - 45, 0.0, math.pi * 0.45, 8, sx(141), rings=3, spokes=4)
    web_l = tinted(blur(web, P(0.25)), (150, 160, 178), 0.3)
    st.img.alpha_composite(web_l)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Shadowfang: floor

RUN_BACK = 27.5         # carpet runner's back edge (stage 115.5)
RUN_FRONT = 42.5        # its front edge (stage 130.5)


def make_shadowfang_floor():
    st = Strip(512, 128)
    W = st.W
    # The opaque ground: dark mortar under everything, a stone step at the back.
    g = st.rect(st.m(), -2, FLOOR_LIP - 1.0, st.W + 2, 140)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-2)), P(3)), (0, 0, 0), 0.7))
    put(st, g, MORTAR, shade(st, g, base=100, bev=0, terms=[st.grain(sx(202), 8)]))
    step = st.m()
    st.rect(step, -2, FLOOR_LIP - 1.0, W + 2, FLOOR_LIP + 3)
    step = mul(step, g)
    sn = st.noise(80, 4, sx(203), octaves=2, amp=0.8)
    put(st, step, STONE, shade(st, step, base=104, bev=0.6, bev_k=0.8, top=22, bottom=-30, y0=FLOOR_LIP,
                               y1=FLOOR_LIP + 3, terms=[(sn, 0.6)]))
    # Flagstones in perspective: each course taller than the one behind it.
    edges = [FLOOR_LIP + 3]
    h = 3.6
    while edges[-1] < 132:
        edges.append(edges[-1] + h)
        h *= 1.24
    slabs, tone = courses(st, edges, 5.0, 10.0, sx(204), gap=0.7, tone_amp=22, slant=True)
    slabs = worn(st, slabs, sx(205), r=0.6, k=0.6)
    fn = st.noise(48, 8, sx(206), octaves=3, amp=0.9)
    sh = shade(st, slabs, base=112, bev=0.5, bev_k=0.5, light=(0.0, -1.0),
               terms=[(tone, 0.9), (fn, 0.7), st.grain(sx(207), 8)])
    put(st, slabs, STONE, sh)
    lips = st.m()
    for e in edges[1:]:
        hh = e - FLOOR_LIP
        st.line(lips, [(-2, e + 0.35 + 0.02 * hh), (st.W + 2, e + 0.35 + 0.02 * hh)], 0.3 + 0.015 * hh)
    st.img.alpha_composite(tinted(mul(blur(lips, P(0.3)), slabs), (130, 140, 165), 0.14))
    cr, cr_lip = cracks(st, sx(208), 26, 0, W, FLOOR_LIP + 4, 124, step=3.5, length=(8, 26))
    st.img.alpha_composite(tinted(mul(cr, slabs), (3, 3, 6), 0.85))
    st.img.alpha_composite(tinted(mul(cr_lip, slabs), (130, 140, 160), 0.2))

    # The carpet runner along the feet line: worn dark red with dull gold borders, frayed edges, a few bald holes.
    rnd = random.Random(sx(210))
    back = [(x, RUN_BACK + rnd.uniform(-0.35, 0.35)) for x in range(0, W + 1, 4)]
    front = [(x, RUN_FRONT + rnd.uniform(-0.5, 0.5)) for x in range(0, W + 1, 4)]
    back[-1] = (W, back[0][1])
    front[-1] = (W, front[0][1])
    run = st.m()
    st.poly(run, back + front[::-1])
    holes = st.m()
    for _ in range(5):
        st.ellipse(holes, rnd.uniform(0, W), rnd.uniform(RUN_BACK + 3, RUN_FRONT - 3), rnd.uniform(2, 6),
                   rnd.uniform(0.8, 1.8))
    holes = worn(st, holes, sx(211), r=0.6, k=1.0)
    run = sub(run, holes)
    st.img.alpha_composite(tinted(scale_l(blur(offset(run, 0, P(1.0)), P(1.2)), 0.85), (0, 0, 0)))
    wear = st.noise(40, 6, sx(212), octaves=3, amp=1.0)
    weave = st.noise(int(W * 0.7), 1, sx(213), octaves=1, amp=0.6)
    rsh = shade(st, run, base=118, bev=0.6, bev_k=0.8, top=10, bottom=-14, y0=RUN_BACK, y1=RUN_FRONT,
                terms=[(wear, 0.8), (weave, 0.5), st.grain(sx(214), 10)])
    put(st, run, CARPET, rsh)
    border = st.m()
    for y0, y1 in ((RUN_BACK + 1.2, RUN_BACK + 2.4), (RUN_FRONT - 3.0, RUN_FRONT - 1.4)):
        st.rect(border, -2, y0, W + 2, y1)
    # A faded lozenge pattern down the middle.
    for k in range(32):
        x = k * W / 32
        cy = (RUN_BACK + RUN_FRONT) / 2 - 0.3
        st.poly(border, [(x - 4, cy), (x, cy - 3.2), (x + 4, cy), (x, cy + 3.6)])
    inner = st.m()
    for k in range(32):
        x = k * W / 32
        cy = (RUN_BACK + RUN_FRONT) / 2 - 0.3
        st.poly(inner, [(x - 2.6, cy), (x, cy - 2.0), (x + 2.6, cy), (x, cy + 2.3)])
    border = mul(sub(border, inner), run)
    put(st, border, GOLD_DULL, shade(st, border, base=70, bev=0, terms=[(wear, 1.0), st.grain(sx(215), 14)]))
    fringe = st.m()
    for k in range(int(W / 1.6)):
        x = k * 1.6 + rnd.uniform(-0.3, 0.3)
        st.line(fringe, [(x, RUN_FRONT), (x + rnd.uniform(-0.4, 0.4), RUN_FRONT + rnd.uniform(0.8, 1.8))], 0.35)
    st.img.alpha_composite(tinted(fringe, (44, 14, 14), 0.7))

    # Debris on the front stones: rubble, bone fragments, a fallen bit of masonry.
    rub = pebbles(st, sx(220), 60, WALK_Y + 2, 120, 0.7, 1.9)
    rub = ImageChops.lighter(rub, pebbles(st, sx(221), 30, RUN_FRONT + 3, WALK_Y, 0.5, 1.1))
    chunks = st.m()
    for cx, cy, r in ((96, 72, 4.0), (101, 74, 2.6), (300, 90, 5.2), (308, 93, 3.0), (430, 66, 3.2)):
        st.poly(chunks, [(cx - r, cy + r * 0.4), (cx - r * 0.6, cy - r * 0.6), (cx + r * 0.5, cy - r * 0.7),
                         (cx + r, cy + 0.1 * r), (cx + r * 0.6, cy + r * 0.6), (cx - r * 0.5, cy + r * 0.6)])
    rubble = ImageChops.lighter(rub, chunks)
    st.img.alpha_composite(tinted(scale_l(blur(offset(rubble, P(1.2), P(1.0)), P(1.2)), 0.85), (0, 0, 0)))
    put(st, rubble, STONE, shade(st, rubble, base=120, bev=0.9, bev_k=1.7, terms=[st.grain(sx(222), 12)]))
    bm = {"bone": st.m(), "holes": st.m()}
    for x0, y, n, sk, sd in ((200, 70, 5, 0, sx(223)), (360, 100, 4, 1, sx(224)), (24, 112, 4, 0, sx(225))):
        bones(st, bm, x0, x0 + 22, y, n, sk, sd)
    st.img.alpha_composite(tinted(scale_l(blur(offset(bm["bone"], P(1), P(1)), P(1)), 0.8), (0, 0, 0)))
    put(st, bm["bone"], BONE, shade(st, bm["bone"], base=112, bev=0.7, bev_k=1.6, terms=[st.grain(sx(226), 10)]))
    st.img.alpha_composite(tinted(mul(bm["holes"], bm["bone"]), (6, 5, 4), 0.95))

    # Light: dim cold ambient, a soft overhead moon key on the runner, the front falling into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * smoothstep(0.0, 0.1, u) * (1 - u) ** 1.3)
    lt = light_rgb(st, (84, 88, 110), [(key, (100, 110, 136), 1.15)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y - 6), P(128), lambda u: 255 * u ** 0.9)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (3, 3, 6), 0.66))
    return st.finish(transparent=True)


JOBS = [
    ("shadowfang_far", make_shadowfang_far),
    ("shadowfang_mid", make_shadowfang_mid),
    ("shadowfang_floor", make_shadowfang_floor),
]
