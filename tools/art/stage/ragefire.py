"""Ragefire Chasm (#69): the lava caves under Orgrimmar, where the Searing Blade cult keeps its altar.

Layer            Size      y    Speed  Contents
ragefire_far     1024x128   0   0.25   opaque: faceted basalt lit from below by the lava, a dark ceiling with
                                       stalactites whose tips catch the glow, thin lava veins in the rock, a lava
                                       fall pouring from a cleft into the depths at x 236 (floor 1's landmark), and a
                                       wide opening onto the lava lake (crusted plates on a glowing surface, far rock
                                       pillars, rising embers). Its bottom 24 rows hide behind mid.
ragefire_mid     1024x128   0   0.6    transparent: clusters of basalt columns, the Searing Blade's stone altar
                                       with a burning brazier (x 150), two cult banners on standards (dark crimson,
                                       a flaming blade), cooled lava boulders with glowing seams, obsidian shards
                                       and trogg bones, on a strip of ashen rock (y 102+).
ragefire_floor    512x128  88   1.0    transparent rows 0..20, then a ragged lip and cracked basalt plates with a
                                       few lava seams glowing between them toward the back, ash drifts and
                                       obsidian chips; the front darkens where the intents sit.

The light stays where text does not: the lava is bright in thin seams and narrow falls, and the wide glow is a dim
red that leaves the name, hit-number and intent zones dark.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

SEED = 6900

# Warm black basalt with a red cast.
BASALT = [(0, (5, 3, 3)), (50, (19, 13, 12)), (100, (38, 27, 24)), (128, (52, 37, 32)), (165, (76, 54, 44)),
          (205, (110, 78, 60)), (240, (152, 112, 84)), (255, (196, 152, 114))]
ASH = [(0, (8, 7, 7)), (60, (30, 27, 26)), (128, (62, 56, 52)), (180, (94, 86, 80)), (230, (132, 122, 112)),
       (255, (168, 158, 146))]
LAVA = [(0, (52, 5, 0)), (70, (130, 22, 2)), (120, (196, 58, 8)), (165, (238, 104, 20)), (205, (255, 160, 50)),
        (235, (255, 214, 120)), (255, (255, 246, 210))]
CRUST = [(0, (4, 2, 2)), (80, (18, 10, 8)), (128, (34, 20, 16)), (190, (64, 38, 28)), (255, (110, 70, 48))]
OBSIDIAN = [(0, (2, 2, 4)), (80, (10, 9, 14)), (128, (22, 20, 28)), (190, (52, 48, 62)), (235, (110, 104, 126)),
            (255, (180, 172, 196))]
CULT = [(0, (8, 2, 2)), (60, (34, 6, 6)), (128, (72, 12, 10)), (175, (104, 22, 16)), (215, (140, 44, 28)),
        (255, (190, 92, 60))]
BONE = [(0, (10, 9, 8)), (60, (36, 33, 30)), (128, (82, 76, 66)), (180, (124, 116, 100)), (230, (166, 158, 138)),
        (255, (204, 196, 176))]

LAVA_GLOW = (255, 92, 20)       # the lava's spill on the rock
EMBER = (255, 170, 70)
HOT = (255, 236, 180)


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- shared helpers

def fire(st, m_out, m_core, cx, base, h, w, rnd):
    """A fire: a few tongues (outer mask) and a hot core (the same shape as the Proving Grounds' braziers)."""
    for k in range(7):
        dx = w * (k / 6.0 - 0.5) * 0.9 + rnd.uniform(-w * 0.06, w * 0.06)
        hh = h * rnd.uniform(0.45, 1.0) * (1.0 - abs(dx) / (w * 0.75)) ** 0.8
        lean = rnd.uniform(-w * 0.25, w * 0.25)
        tw = w * rnd.uniform(0.16, 0.26)
        st.poly(m_out, [(cx + dx - tw, base), (cx + dx - tw * 0.8 + lean * 0.3, base - hh * 0.45),
                        (cx + dx + lean, base - hh), (cx + dx + tw * 0.7 + lean * 0.4, base - hh * 0.5),
                        (cx + dx + tw, base)])
    st.ellipse(m_out, cx, base - h * 0.08, w * 0.5, h * 0.14)
    st.poly(m_core, [(cx - w * 0.3, base), (cx - w * 0.14, base - h * 0.3),
                     (cx + rnd.uniform(-1, 1) * w * 0.08, base - h * 0.5), (cx + w * 0.14, base - h * 0.28),
                     (cx + w * 0.3, base)])


def paint_fire(st, outer, core):
    o = blur(outer, P(0.5))
    st.img.alpha_composite(tinted(o, (176, 46, 12), 0.85))
    st.img.alpha_composite(tinted(blur(grow(outer, -P(0.6)), P(0.6)), (236, 108, 30), 0.85))
    st.img.alpha_composite(tinted(blur(core, P(0.7)), (255, 200, 110), 0.95))
    st.img = add_light(st.img, blur(core, P(0.8)), (255, 210, 140), 0.4)


def seams(st, rnd, n, x0, x1, y0, y1, step=2.6, length=(8, 26), flat_k=0.35):
    """Random-walk lava veins (wandering, mostly level): returns the vein mask."""
    m = st.m()
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        ang = rnd.uniform(-0.5, 0.5) + (math.pi if rnd.random() < 0.5 else 0)
        pts = [(x, y)]
        for _ in range(int(rnd.uniform(*length) / step)):
            ang += rnd.uniform(-0.6, 0.6)
            x += math.cos(ang) * step
            y = clamp(y + math.sin(ang) * step * flat_k, y0, y1)
            pts.append((x, y))
            if rnd.random() < 0.12:
                b = ang + rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.2)
                st.line(m, [(x, y), (x + math.cos(b) * step * 1.6, y + math.sin(b) * step * 0.7)], 0.45)
        st.line(m, pts, 0.6)
    return m


def glow_lines(st, img, m, core=0.9, halo=0.35, halo_r=2.5, col=LAVA_GLOW):
    """Light a vein mask: a hot thin core and a soft red halo round it."""
    img = add_light(img, blur(m, P(0.3)), (255, 150, 50), core)
    img = add_light(img, blur(m, P(halo_r)), col, halo)
    return img


def from_below(st, y0, y1, k=1.0):
    """A ramp that rises toward the bottom rows: the lava lights the cave from below."""
    return profile_v(st.size, P(y0), P(y1), lambda u: 255 * k * smoothstep(0.0, 1.0, u) ** 1.6)


# ---------------------------------------------------------------- Ragefire: far

RF_FALL = 236               # the lava fall: floor 1 opens on it
RF_LAKE = (612, 860)        # the opening onto the lava lake
LAKE_Y = 82                 # the lake's surface inside the opening


def lake_mask(st):
    """The opening onto the lake: a ragged, low-slung arch with a pillar of rock left standing in it."""
    x0, x1 = RF_LAKE
    rnd = random.Random(sx(11))
    ctrl = [(x0, 110), (x0 + 10, 66), (x0 + 34, 38), (x0 + 74, 26), (x0 + 120, 30), (x0 + 152, 22),
            (x0 + 196, 30), (x1 - 18, 56), (x1, 110)]
    pts = jagged(rnd, ctrl, rounds=4, amp=6.0)
    pts += [(x1 + 4, 128), (x0 - 4, 128)]
    m = st.m()
    st.poly(m, pts)
    # A rock pillar left standing inside the opening.
    pil = st.m()
    st.poly(pil, jagged(rnd, [(x0 + 138, 128), (x0 + 140, 70), (x0 + 146, 44), (x0 + 152, 24)], 3, 2.0)
            + jagged(rnd, [(x0 + 160, 24), (x0 + 162, 50), (x0 + 168, 80), (x0 + 172, 128)], 3, 2.0))
    m = sub(m, pil)
    return blur(m, P(0.5))


def paint_lake(st):
    """What the opening shows: a far cavern in red smoke, rock pillars, and the lava lake with crust plates."""
    W, H = st.size
    grad = Image.new("RGB", (1, H))
    gp = grad.load()
    for y in range(H):
        t = y / S
        if t < LAKE_Y:
            u = t / LAKE_Y
            c = (10 + 120 * u ** 2.2, 4 + 30 * u ** 2.4, 4 + 10 * u ** 2.0)
        else:
            u = (t - LAKE_Y) / (128 - LAKE_Y)
            c = (200 - 40 * u, 60 - 20 * u, 12 - 6 * u)
        gp[0, y] = tuple(int(v) for v in c)
    sc = grad.resize(st.size).convert("RGBA")
    x0, x1 = RF_LAKE
    rnd = random.Random(sx(12))
    # Smoke: soft drifting bands lit from below.
    smoke = st.noise(16, 4, sx(13), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 110) * 3, 0, 255)))
    smoke = mul(smoke, profile_v(st.size, P(10), P(LAKE_Y), lambda u: 255 * u ** 1.2))
    sc = add_light(sc, scale_l(smoke, 0.5), (150, 40, 12), 0.6)
    # Far cavern walls and pillars, two depths of silhouette, lit red along their feet.
    for depth, (yb, col, a) in enumerate(((44, (40, 14, 10), 0.85), (60, (20, 8, 6), 0.95))):
        wall = st.m()
        ctrl = [(x0 - 10, yb + 8), (x0 + 60, yb - 10), (x0 + 130, yb + 6), (x0 + 200, yb - 12), (x1 + 10, yb + 4)]
        st.poly(wall, jagged(rnd, ctrl, 4, 9.0) + [(x1 + 10, LAKE_Y + 1), (x0 - 10, LAKE_Y + 1)])
        sc.alpha_composite(tinted(blur(wall, P(0.8 + depth * 0.5)), col, a))
    pillars = st.m()
    for px, w, top in ((x0 + 40, 7, 30), (x0 + 96, 5, 40), (x0 + 206, 8, 34)):
        st.poly(pillars, jagged(rnd, [(px - w, LAKE_Y + 1), (px - w * 0.6, top + 10), (px, top)], 3, 1.5)
                + jagged(rnd, [(px + w * 0.4, top + 6), (px + w, LAKE_Y + 1)], 3, 1.5))
    sc.alpha_composite(tinted(blur(pillars, P(0.5)), (14, 6, 5), 0.95))
    feet = mul(pillars, profile_v(st.size, P(LAKE_Y - 16), P(LAKE_Y), lambda u: 255 * u ** 2))
    sc = add_light(sc, feet, LAVA_GLOW, 0.5)
    # The lake: crust plates (dark, cracked) drifting on the glowing melt, denser toward the far shore.
    plates = st.m()
    for _ in range(46):
        cx = rnd.uniform(x0, x1)
        cy = rnd.uniform(LAKE_Y + 2, 120)
        d = (cy - LAKE_Y) / (128 - LAKE_Y)
        rx = rnd.uniform(4, 12) * (0.5 + d)
        ry = rx * rnd.uniform(0.16, 0.26)
        st.ellipse(plates, cx, cy, rx, ry)
    plates = sub(plates, blur(seams(st, rnd, 30, x0, x1, LAKE_Y + 2, 124, 1.6, (6, 16), 0.15), P(0.2)))
    sc.alpha_composite(material(plates, CRUST, shade(st, plates, base=110, bev=0.6, bev_k=1.2,
                                                    terms=[st.grain(sx(14), 10)])))
    # Bright seams where the melt shows, and a hot band along the far shore.
    shore = profile_v(st.size, P(LAKE_Y - 1), P(LAKE_Y + 6), lambda u: 255 * math.sin(math.pi * u) ** 2)
    sc = add_light(sc, shore, (255, 140, 40), 0.55)
    # Embers rising off the lake.
    emb = st.m()
    for _ in range(40):
        ex = rnd.uniform(x0, x1)
        ey = rnd.uniform(26, LAKE_Y - 2)
        st.ellipse(emb, ex, ey, 0.5, 0.5)
    sc = add_light(sc, emb, EMBER, 0.8)
    return sc


def fall_mask(st):
    """The lava fall: a cleft at the top, a narrow wavering stream, a flared splash at its foot (behind mid)."""
    rnd = random.Random(sx(21))
    left, right = [], []
    for i in range(27):
        y = 22 + i * 3.4
        w = 3.2 + 1.6 * smoothstep(0, 1, (y - 22) / 86) + 0.6 * math.sin(i * 1.3)
        cx = RF_FALL + 1.8 * math.sin(i * 0.45) + rnd.uniform(-0.4, 0.4)
        left.append((cx - w, y))
        right.append((cx + w, y))
    m = st.m()
    st.poly(m, left + right[::-1])
    st.ellipse(m, RF_FALL, 112, 18, 6)            # the splash, mostly behind the mid layer
    return blur(m, P(0.4))


def make_ragefire_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H
    # Basalt: sharp facets in rough horizontal flows, ridged relief, broad tone.
    hgt, tone = voronoi_rock(W, H, 30, sx(1), squash=0.55)
    hgt = to_strip(st, hgt)
    tone = to_strip(st, tone)
    big = st.noise(8, 2, sx(2), octaves=2, amp=0.9)
    ridged = st.noise(34, 6, sx(3), octaves=4, amp=1.0).point(lambda v: int(clamp(255 - abs(v - 128) * 4.0, 0, 255)))
    relief = Image.blend(hgt, ridged, 0.6)
    # Old lava flows: long horizontal bands of lighter and darker rock across the facets.
    flows = st.noise(6, 9, sx(9), octaves=3, amp=1.0)
    # The light comes from below: facets that face down catch it.
    sh = flat(st.size, 132)
    sh = add_signed(sh, bevel(relief, P(2.0), 1.4, light=(-0.3, 0.95)), 0.8)
    sh = add_signed(sh, bevel(relief, P(1.0), 1.0, light=(-0.6, -0.8)), 0.35)
    sh = add_signed(sh, bevel(st.noise(110, 14, sx(4), octaves=3, amp=1.0), P(0.8), 1.0), 0.4)
    sh = add_signed(sh, tone, 0.6)
    sh = add_signed(sh, big, 1.1)
    sh = add_signed(sh, flows, 0.7)
    sh = add_signed(sh, hgt.point(lambda v: int(128 - (255 - v) * 0.24)))
    sh = add_signed(sh, st.grain(sx(5), 6))
    rock = material(st.m(255), BASALT, sh)

    x0, x1 = RF_LAKE
    pools = [(radial(st, RF_FALL, 100, 80, 60, 34), LAVA_GLOW, 1.0),
             (radial(st, RF_FALL, 56, 24, 52, 14), LAVA_GLOW, 0.5),
             (radial(st, (x0 + x1) / 2, 92, (x1 - x0) / 2 + 30, 44, 28), LAVA_GLOW, 0.7),
             (radial(st, 440, 110, 70, 26, 24), LAVA_GLOW, 0.4),
             (radial(st, 990, 110, 60, 24, 22), LAVA_GLOW, 0.4),
             (from_below(st, 50, 128, 1.0), (170, 52, 18), 0.8)]
    lt = light_rgb(st, (206, 146, 132), pools)   # wave 4: lifted from (158, 112, 102); the darkest stage behind hit numbers
    st.img = light_mult(rock, lt)

    # Lava veins: thin glowing cracks in the rock, more of them low down near the heat.
    rnd = random.Random(sx(6))
    veins = seams(st, rnd, 16, 0, W, 50, 104)
    veins = ImageChops.lighter(veins, seams(st, rnd, 6, 0, W, 24, 60, length=(6, 14)))
    st.img = glow_lines(st, st.img, veins, core=0.75, halo=0.28)

    # The opening onto the lake, with the rock's thickness round it lit red from inside.
    lm = lake_mask(st)
    lake = paint_lake(st)
    st.img.alpha_composite(tinted(blur(grow(lm, P(2)), P(2.5)), (0, 0, 0), 0.7))
    lake.putalpha(lm)
    st.img.alpha_composite(lake)
    lip = sub(lm, grow(lm, -P(3)))
    st.img.alpha_composite(tinted(blur(lip, P(0.6)), (8, 4, 4), 0.9))
    edge_lit = sub(grow(lm, -P(2)), grow(lm, -P(3.2)))
    edge_lit = mul(edge_lit, bevel(lm, P(2.5), 1.0, light=(0.2, -0.95)).point(lambda v: int(clamp((v - 128) * 3, 0, 255))))
    st.img = add_light(st.img, blur(edge_lit, P(0.4)), LAVA_GLOW, 0.6)

    # The lava fall: a dark cleft, then the stream with flowing streaks, a crusted rim and a hot core.
    cleft = st.m()
    st.poly(cleft, jagged(random.Random(sx(22)), [(RF_FALL - 14, 8), (RF_FALL - 5, 14), (RF_FALL, 20),
                                                  (RF_FALL + 6, 14), (RF_FALL + 16, 6)], 3, 2.0)
            + [(RF_FALL + 16, 2), (RF_FALL - 14, 2)])
    st.img.alpha_composite(tinted(blur(cleft, P(0.6)), (4, 2, 2), 0.9))
    # The lip it pours over: a lumpy outcrop of cooled rock, wider on the left.
    spout = st.m()
    sr = random.Random(sx(24))
    top_edge = jagged(sr, [(RF_FALL - 30, 30), (RF_FALL - 18, 21), (RF_FALL - 6, 18), (RF_FALL + 6, 19),
                           (RF_FALL + 14, 24)], 4, 2.0)
    bottom = jagged(sr, [(RF_FALL + 14, 24), (RF_FALL + 6, 30), (RF_FALL - 4, 33), (RF_FALL - 18, 36),
                         (RF_FALL - 30, 30)], 3, 1.6)
    st.poly(spout, top_edge + bottom)
    st.img.alpha_composite(tinted(blur(offset(spout, P(1), P(2)), P(1.5)), (0, 0, 0), 0.6))
    st.img.alpha_composite(light_mult(material(spout, BASALT, shade(st, spout, base=100, bev=1.4, bev_k=1.5,
                                                                    light=(-0.3, 0.95), terms=[st.grain(sx(27), 10)])),
                                      light_rgb(st, (90, 64, 60), [(radial(st, RF_FALL, 30, 16, 8, 6), LAVA_GLOW, 0.8)])))
    fm = fall_mask(st)
    flow = st.noise(int(W / 3), 2, sx(23), octaves=3, amp=1.0)          # streaks along the fall
    across = profile_h(st.size, P(RF_FALL - 6), P(RF_FALL + 6), lambda u: 128 + 70 * math.sin(math.pi * u))
    fsh = shade(st, fm, base=150, bev=0, top=-30, bottom=30, y0=16, y1=112, terms=[(flow, 0.9), (across, 0.9)])
    st.img.alpha_composite(material(fm, LAVA, fsh))
    rim = sub(fm, grow(fm, -P(1.2)))
    st.img.alpha_composite(tinted(blur(rim, P(0.3)), (60, 10, 2), 0.55))
    core = mul(fm, profile_h(st.size, P(RF_FALL - 2.2), P(RF_FALL + 2.2), lambda u: 255 * math.sin(math.pi * u) ** 2))
    st.img = add_light(st.img, blur(core, P(0.5)), HOT, 0.35)
    st.img = add_light(st.img, blur(fm, P(6)), LAVA_GLOW, 0.32)
    # A second, thinner trickle from a crack to the right, and the spout's lip of cooled rock.
    trickle = st.m()
    tr = random.Random(sx(26))
    pts = [(RF_FALL + 34 + 1.4 * math.sin(i * 0.9) + tr.uniform(-0.4, 0.4), 40 + i * 4) for i in range(16)]
    for a, b in zip(pts, pts[1:]):
        if tr.random() < 0.85:
            st.line(trickle, [a, b], 1.3 + 0.5 * tr.random())
    st.img.alpha_composite(material(trickle, LAVA, shade(st, trickle, base=138, bev=0, terms=[(flow, 0.8)])))
    st.img = add_light(st.img, blur(trickle, P(4)), LAVA_GLOW, 0.22)
    # Steam and smoke rising where the fall meets the depths.
    steam = st.noise(40, 6, sx(25), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 120) * 3, 0, 255)))
    steam = mul(steam, radial(st, RF_FALL, 88, 34, 22, 14))
    st.img = add_light(st.img, scale_l(steam, 0.6), (120, 60, 40), 0.5)

    # Ceiling: a dark vault, stalactites as dark teeth whose tips catch the glow.
    ceil = profile_v(st.size, 0, P(42), lambda u: 255 * (1 - u) ** 1.5)
    st.img.alpha_composite(tinted(ceil, (4, 2, 2), 0.72))
    rnd = random.Random(sx(7))
    teeth = st.m()
    tips = st.m()
    x = rnd.uniform(0, 30)
    while x < W - 20:
        w = rnd.uniform(5, 16)
        L = rnd.uniform(8, 30) * (0.6 if abs(((x - RF_FALL + W / 2) % W) - W / 2) < 24 else 1.0)
        lean = rnd.uniform(-2, 2)
        st.poly(teeth, [(x - w / 2, 0), (x + w / 2, 0), (x + w * 0.2 + lean, L * 0.6), (x + lean, L),
                        (x - w * 0.25 + lean, L * 0.55)])
        st.ellipse(tips, x + lean, L - 1.5, 1.2, 2.4)
        x += rnd.uniform(18, 52)
    st.img.alpha_composite(tinted(blur(offset(teeth, P(1), P(2)), P(2)), (0, 0, 0), 0.6))
    tsh = shade(st, teeth, base=88, bev=1.2, bev_k=1.4, light=(-0.4, 0.9), top=-30, bottom=10, y0=0, y1=30,
                terms=[st.grain(sx(8), 8)])
    st.img.alpha_composite(light_mult(material(teeth, BASALT, tsh), light_rgb(st, (90, 64, 60), pools[:3])))
    st.img = add_light(st.img, mul(blur(tips, P(0.8)), from_below(st, 0, 40, 1.0)), LAVA_GLOW, 0.25)

    # Embers drifting up from the fall and the lake, a few each, small.
    emb = st.m()
    for cx, spread, n in ((RF_FALL, 40, 14), ((x0 + x1) / 2, 120, 10), (440, 60, 4)):
        for _ in range(n):
            st.ellipse(emb, cx + rnd.uniform(-spread, spread), rnd.uniform(30, 96), 0.45, 0.45)
    st.img = add_light(st.img, emb, EMBER, 0.75)
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Ragefire: mid

GROUND_Y = 104


def column_cluster(st, masks, x, base, specs):
    """Basalt columns: hexagonal prisms seen side on, each a front face, a lit left face and a flat top.
    specs = [(dx, w, h)]."""
    for dx, w, h in specs:
        cx = x + dx
        top = base - h
        st.poly(masks["col_left"], [(cx - w / 2, top + 1.6), (cx - w / 4, top), (cx - w / 4, base), (cx - w / 2, base)])
        st.poly(masks["col_front"], [(cx - w / 4, top), (cx + w / 4, top), (cx + w / 4, base), (cx - w / 4, base)])
        st.poly(masks["col_right"], [(cx + w / 4, top), (cx + w / 2, top + 1.6), (cx + w / 2, base), (cx + w / 4, base)])
        st.poly(masks["col_top"], [(cx - w / 2, top + 1.6), (cx - w / 4, top - 0.8), (cx + w / 4, top - 0.8),
                                   (cx + w / 2, top + 1.6), (cx + w / 4, top + 2.4), (cx - w / 4, top + 2.4)])


def altar(st, masks, x, base, flames, rnd):
    """The Searing Blade's altar: a rough slab on two blocks, a brazier bowl on it, a ritual knife and candles."""
    st.rect(masks["slab_leg"], x - 20, base - 15, x - 12, base)
    st.rect(masks["slab_leg"], x + 12, base - 15, x + 20, base)
    st.poly(masks["slab"], [(x - 26, base - 19), (x + 26, base - 20), (x + 27, base - 14), (x - 27, base - 14)])
    by = base - 21
    st.poly(masks["bowl"], [(x - 9, by - 6), (x + 9, by - 6), (x + 7, by - 1), (x + 3, by), (x - 3, by), (x - 7, by - 1)])
    st.rect(masks["rim"], x - 10, by - 7.5, x + 10, by - 5.5)
    st.ellipse(masks["coals"], x, by - 7, 8, 1.6)
    fire(st, masks["fire_out"], masks["fire_core"], x, by - 7, 19, 15, rnd)
    flames.append((x, by - 12))
    for cx in (x - 22, x + 21):
        st.rect(masks["wax"], cx - 1.1, base - 25, cx + 1.1, base - 20)
        fire(st, masks["fire_out"], masks["fire_core"], cx, base - 25, 4, 2.2, rnd)
    st.line(masks["blade"], [(x + 8, base - 20.5), (x + 18, base - 21.5)], 0.9)
    st.rect(masks["hilt"], x + 5, base - 21.6, x + 8, base - 19.8)


def standard(st, masks, x, base, h, w):
    """A cult banner on a standard: a pole with a crossbar, dark crimson cloth with a flaming blade on it."""
    top = base - h
    st.rect(masks["pole"], x - 1.1, top - 4, x + 1.1, base)
    st.poly(masks["pole_tip"], [(x - 2.4, top - 4), (x, top - 10), (x + 2.4, top - 4)])
    st.rect(masks["pole"], x - w / 2 - 2, top, x + w / 2 + 2, top + 2)
    y0 = top + 2
    ch = h * 0.52
    st.poly(masks["cloth"], [(x - w / 2, y0), (x + w / 2, y0), (x + w / 2 + 0.6, y0 + ch), (x + w / 4, y0 + ch - 4),
                             (x, y0 + ch + 1), (x - w / 4, y0 + ch - 4), (x - w / 2 - 0.6, y0 + ch)])
    # The mark: an upright blade wreathed in flame.
    cx, cy = x, y0 + ch * 0.46
    st.poly(masks["mark"], [(cx - 1.3, cy + 9), (cx - 1.1, cy - 6), (cx, cy - 9), (cx + 1.1, cy - 6), (cx + 1.3, cy + 9)])
    st.rect(masks["mark"], cx - 4, cy + 4.5, cx + 4, cy + 5.8)
    for side in (-1, 1):
        st.poly(masks["mark_fire"], [(cx + side * 1.6, cy + 6), (cx + side * 4.5, cy - 1), (cx + side * 3.2, cy - 4),
                                     (cx + side * 5.6, cy - 8), (cx + side * 2.2, cy - 2), (cx + side * 1.4, cy - 4)])


def cooled_boulder(st, masks, x, base, w, h, rnd):
    pts = []
    for i in range(14):
        a = math.pi + math.pi * i / 13
        r = 1 + rnd.uniform(-0.08, 0.08)
        pts.append((x + math.cos(a) * w / 2 * r, base + math.sin(a) * h * r))
    st.poly(masks["boulder"], pts + [(x + w / 2, base), (x - w / 2, base)])
    seam = seams(st, rnd, 4, x - w * 0.4, x + w * 0.4, base - h * 0.8, base - 2, step=1.4, length=(4, 10), flat_k=0.6)
    masks["seam"] = ImageChops.lighter(masks["seam"], seam)


def shards(st, masks, x, base, n, rnd):
    for _ in range(n):
        cx = x + rnd.uniform(-8, 8)
        h = rnd.uniform(6, 16)
        w = rnd.uniform(2, 4)
        lean = rnd.uniform(-3, 3)
        st.poly(masks["obsidian"], [(cx - w, base), (cx + lean, base - h), (cx + w, base)])
        st.line(masks["glint"], [(cx + lean * 0.9, base - h * 0.9), (cx + lean * 0.4 - w * 0.2, base - h * 0.45)], 0.35)


def bones(st, masks, x0, x1, base, n, skulls, rnd):
    for _ in range(n):
        bx = rnd.uniform(x0, x1)
        by = base - rnd.uniform(0, 3)
        ln = rnd.uniform(5, 10)
        a = rnd.uniform(-0.5, 0.5)
        st.line(masks["bone"], [(bx, by), (bx + math.cos(a) * ln, by + math.sin(a) * ln * 0.3)], 1.1)
        for ex in (bx, bx + math.cos(a) * ln):
            st.ellipse(masks["bone"], ex, by + (ex - bx) * math.sin(a) * 0.3, 1.2, 1.0)
    for sx_ in skulls:
        st.ellipse(masks["bone"], sx_, base - 3.5, 3.6, 3.2)
        st.rect(masks["bone"], sx_ - 2.2, base - 1.5, sx_ + 2.2, base)
        st.ellipse(masks["sockets"], sx_ - 1.3, base - 3.8, 0.9, 1.0)
        st.ellipse(masks["sockets"], sx_ + 1.3, base - 3.8, 0.9, 1.0)


def make_ragefire_mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(31))
    # Ground: ashen basalt with a ragged top and a few glowing cracks.
    g = ground_mask(st, sx(32), GROUND_Y, amp=2.5)
    dirt_n = st.noise(60, 4, sx(33), octaves=3, amp=0.9)
    stones = pebbles(st, sx(34), 140, GROUND_Y - 1, 126, 1.0, 2.6)
    sh = shade(st, g, base=106, bev=2.0, bev_k=1.0, top=24, bottom=-30, y0=GROUND_Y - 3, y1=128,
               terms=[(dirt_n, 0.8), st.grain(sx(35), 8), (bevel(stones, P(1.0), 1.2), 0.8)])
    put(st, g, ASH, sh, shadow=(0, -1.5, 3, 0.6))
    gseam = mul(seams(st, rnd, 10, 0, W, GROUND_Y + 3, 122, step=2.2, length=(6, 16), flat_k=0.25), g)

    mk = {k: st.m() for k in ("col_left", "col_front", "col_right", "col_top", "slab", "slab_leg", "bowl", "rim",
                               "coals", "fire_out", "fire_core", "wax", "blade", "hilt", "pole", "pole_tip", "cloth",
                               "mark", "mark_fire", "boulder", "seam", "obsidian", "glint", "bone", "sockets")}
    base = GROUND_Y + 6
    flames = []
    # Basalt columns: a tall cluster at the left edge of floor 1, a low one, and two more later.
    column_cluster(st, mk, 34, base, [(-14, 12, 46), (-2, 14, 62), (12, 12, 38), (24, 10, 24)])
    column_cluster(st, mk, 386, base + 1, [(0, 12, 30), (12, 10, 20)])
    column_cluster(st, mk, 668, base, [(-10, 12, 52), (4, 14, 70), (18, 10, 44)])
    column_cluster(st, mk, 960, base + 1, [(0, 12, 34), (-12, 10, 22)])
    # The altar with its brazier: the landmark of floor 1, flanked by the cult's standards.
    altar(st, mk, 150, base, flames, random.Random(sx(36)))
    standard(st, mk, 106, base, 64, 22)
    standard(st, mk, 196, base, 60, 22)
    standard(st, mk, 812, base, 62, 22)
    cooled_boulder(st, mk, 268, base + 1, 30, 14, rnd)
    cooled_boulder(st, mk, 520, base + 2, 40, 18, rnd)
    cooled_boulder(st, mk, 890, base + 1, 26, 12, rnd)
    shards(st, mk, 300, base + 1, 4, rnd)
    shards(st, mk, 610, base + 2, 5, rnd)
    shards(st, mk, 1004, base + 1, 3, rnd)
    bones(st, mk, 430, 470, base + 1, 7, [448], rnd)
    bones(st, mk, 736, 770, base + 2, 5, [758], rnd)

    # Contact shadows.
    solid = st.m()
    for k in ("col_left", "col_front", "col_right", "slab_leg", "boulder", "obsidian"):
        solid = ImageChops.lighter(solid, mk[k])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.9), (0, 0, 0)))

    # Columns: the lit left face, the front, the darker right face, a pale top.
    vn = st.noise(int(W / 4), 3, sx(37), octaves=3, amp=0.8)
    for key, base_tone in (("col_left", 138), ("col_front", 112), ("col_right", 84), ("col_top", 150)):
        put(st, mk[key], BASALT, shade(st, mk[key], base=base_tone, bev=0.7, bev_k=1.2, terms=[(vn, 0.6),
                                                                                                st.grain(sx(38), 8)]),
            outline=0.5, outline_col=(4, 2, 2), outline_a=0.7)
    # Altar.
    put(st, mk["slab_leg"], ASH, shade(st, mk["slab_leg"], base=104, bev=1.0, bev_k=1.2, terms=[st.grain(sx(39), 10)]),
        outline=0.5)
    put(st, mk["slab"], ASH, shade(st, mk["slab"], base=126, bev=1.0, bev_k=1.4, top=20, bottom=-20, y0=base - 20,
                                   y1=base - 14, terms=[st.grain(sx(40), 10)]), outline=0.5)
    put(st, mk["bowl"], IRON, shade(st, mk["bowl"], base=110, bev=1.2, bev_k=1.4), outline=0.5)
    put(st, mk["rim"], IRON, shade(st, mk["rim"], base=150, bev=0.6, bev_k=1.5))
    st.img.alpha_composite(tinted(mk["coals"], (120, 24, 6), 0.95))
    put(st, mk["wax"], [(0, (40, 30, 24)), (128, (140, 110, 90)), (255, (220, 196, 170))],
        shade(st, mk["wax"], base=140, bev=0.4))
    put(st, mk["hilt"], CULT, shade(st, mk["hilt"], base=120, bev=0.4))
    st.img.alpha_composite(tinted(mk["blade"], (160, 150, 150), 0.9))
    # Standards.
    folds = st.tile(Image.new("L", (1, 1), 128).resize((st.W * S, st.H * S)))
    row = Image.new("L", (st.W * S, 1))
    rp = row.load()
    for xx in range(st.W * S):
        u = xx / S
        rp[xx, 0] = int(128 + 40 * math.sin(u * 2 * math.pi / 7.0) + 16 * math.sin(u * 2 * math.pi / 3.0 + 1))
    folds = st.tile(row.resize((st.W * S, st.H * S)))
    put(st, mk["pole"], WOOD_DARK, shade(st, mk["pole"], base=110, bev=0.6, bev_k=1.4), outline=0.4)
    put(st, mk["pole_tip"], IRON, shade(st, mk["pole_tip"], base=150, bev=0.6, bev_k=1.4))
    put(st, mk["cloth"], CULT, shade(st, mk["cloth"], base=118, bev=1.2, bev_k=1.0, top=16, bottom=-36,
                                     y0=base - 64, y1=base - 26, terms=[(folds, 0.9), st.grain(sx(41), 5)]),
        outline=0.7, outline_col=(10, 2, 2), shadow=(2, 2, 2.5, 0.5))
    put(st, mk["mark"], [(0, (20, 14, 10)), (128, (110, 90, 70)), (255, (200, 180, 150))],
        shade(st, mk["mark"], base=128, bev=0.5, bev_k=1.2, terms=[(folds, 0.4)]))
    st.img.alpha_composite(tinted(mk["mark_fire"], (214, 96, 24), 0.9))
    # Boulders of cooled lava: dark crust, the glow in their seams added after the light pass.
    put(st, mk["boulder"], CRUST, shade(st, mk["boulder"], base=120, bev=2.0, bev_k=1.3, light=(-0.4, 0.9),
                                        terms=[st.grain(sx(42), 12), (vn, 0.5)]), outline=0.6)
    put(st, mk["obsidian"], OBSIDIAN, shade(st, mk["obsidian"], base=118, bev=1.0, bev_k=1.8), outline=0.4)
    put(st, mk["bone"], BONE, shade(st, mk["bone"], base=120, bev=0.7, bev_k=1.4, terms=[st.grain(sx(43), 10)]),
        outline=0.4)
    st.img.alpha_composite(tinted(mk["sockets"], (6, 4, 4), 0.95))

    # Light the layer: dim red ambient, the brazier's pool, the lava's glow from below.
    pools = [(radial(st, fx, fy + 16, 64, 40, 24), (255, 140, 60), 0.85) for fx, fy in flames]
    pools.append((from_below(st, 70, 128, 1.0), (160, 50, 18), 0.7))
    pools.append((radial(st, 520, 110, 70, 26, 24), LAVA_GLOW, 0.35))
    lt = light_rgb(st, (118, 88, 82), pools)
    st.img = light_mult(st.img, lt)
    # Glows go on top of the light pass: the fires, the seams in the boulders and the ground, a glint on the shards.
    paint_fire(st, mk["fire_out"], mk["fire_core"])
    for fx, fy in flames:
        st.img = add_light(st.img, mul(radial(st, fx, fy + 2, 14, 12, 8), st.img.getchannel("A")), (255, 150, 60), 0.3)
    st.img = glow_lines(st, st.img, mul(mk["seam"], mk["boulder"]), core=0.85, halo=0.3, halo_r=1.6)
    st.img = glow_lines(st, st.img, gseam, core=0.6, halo=0.22, halo_r=1.8)
    st.img = add_light(st.img, mk["glint"], (255, 170, 110), 0.5)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Ragefire: floor

CH_TOP = 22.5           # the lava channel: behind the feet line (stage 110.5 to 117)
CH_BOT = 29

def make_ragefire_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(51))
    g = ground_mask(st, sx(52), FLOOR_LIP, amp=2.0)
    # Basalt plates: facets from a squashed Voronoi, the cracks between them dark, a few of them glowing.
    hgt, tone = voronoi_rock(W, 128, 40, sx(53), squash=0.3)
    hgt = to_strip(st, hgt)
    tone = to_strip(st, tone)
    crack = mul(hgt.point(lambda v: 255 if v < 40 else (0 if v > 90 else int((90 - v) * 255 / 50))), g)
    dirt_n = st.noise(48, 6, sx(54), octaves=3, amp=0.9)
    stones = pebbles(st, sx(55), 260, FLOOR_LIP, 126, 0.7, 1.8)
    sh = shade(st, g, base=112, bev=1.8, bev_k=1.0, top=18, bottom=-6, y0=FLOOR_LIP, y1=WALK_Y,
               terms=[(dirt_n, 0.7), st.grain(sx(56), 9), (bevel(stones, P(0.8), 1.5), 0.8), (tone, 0.6),
                      (bevel(hgt, P(1.2), 1.2, light=(-0.3, -0.95)), 0.7)])
    put(st, g, BASALT, sh, shadow=(0, -2, 3, 0.7))
    st.img.alpha_composite(tinted(blur(crack, P(0.3)), (6, 3, 2), 0.85))
    # Ash drifts on the plates: soft pale patches, thicker toward the back where the heat lifts it.
    ash = st.noise(20, 4, sx(57), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 136) * 4, 0, 255)))
    ash = mul(mul(ash, g), profile_v(st.size, P(FLOOR_LIP), P(110), lambda u: 255 * (1 - 0.6 * u)))
    st.img.alpha_composite(material(ash, ASH, shade(st, ash, base=150, bev=0, terms=[st.grain(sx(58), 12)])))
    # Obsidian chips with glints.
    chips, glint = st.m(), st.m()
    for _ in range(40):
        x = rnd.uniform(0, W)
        y = rnd.uniform(FLOOR_LIP + 4, 120)
        r = rnd.uniform(0.6, 1.4) * (0.7 + (y - FLOOR_LIP) / 80)
        st.poly(chips, [(x - r * 1.4, y), (x - r * 0.2, y - r * 1.1), (x + r * 1.3, y - r * 0.2), (x + r * 0.4, y + r * 0.6)])
        if rnd.random() < 0.4:
            st.ellipse(glint, x - r * 0.3, y - r * 0.5, 0.4, 0.3)
    put(st, chips, OBSIDIAN, shade(st, chips, base=118, bev=0.6, bev_k=1.6))

    # A crusted lava channel along the back, behind the feet line: dark crust plates over the glowing melt.
    chan = st.rect(st.m(), -2, CH_TOP, W + 2, CH_BOT)
    chan = mul(chan, g)
    chan_lit = material(chan, LAVA, shade(st, chan, base=150, bev=0, top=10, bottom=-30, y0=CH_TOP, y1=CH_BOT,
                                          terms=[(st.noise(int(W / 6), 2, sx(60), octaves=3, amp=1.0), 0.8)]))
    crust = st.m()
    x = rnd.uniform(0, 6)
    while x < W - 4:
        w = rnd.uniform(6, 18)
        mid_y = rnd.uniform(CH_TOP + 2.2, CH_BOT - 2.2)
        st.poly(crust, [(x, CH_TOP + rnd.uniform(0.6, 1.6)), (x + w * 0.5, CH_TOP + rnd.uniform(0.2, 1.0)),
                        (x + w, CH_TOP + rnd.uniform(0.6, 1.6)), (x + w + rnd.uniform(-1, 2), mid_y),
                        (x + w + rnd.uniform(-1.5, 1), CH_BOT - rnd.uniform(0.4, 1.4)),
                        (x + w * 0.4, CH_BOT - rnd.uniform(0.2, 0.9)), (x + rnd.uniform(-1, 1), CH_BOT - rnd.uniform(0.4, 1.4)),
                        (x + rnd.uniform(-1.5, 0.5), mid_y + rnd.uniform(-1, 1))])
        x += w + rnd.uniform(0.6, 2.4)
    crust = mul(crust, chan)
    banks = sub(st.rect(st.m(), -2, CH_TOP - 1.4, W + 2, CH_BOT + 1.6), st.rect(st.m(), -2, CH_TOP, W + 2, CH_BOT))

    # Lighting: a warm ambient, the lava channel and the lava behind lighting the back, the front falling dark.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.4)
    lt = light_rgb(st, (104, 80, 76), [(key, (180, 76, 32), 1.0),
                                       (profile_v(st.size, P(CH_BOT), P(CH_BOT + 16), lambda u: 255 * (1 - u) ** 2),
                                        (220, 90, 30), 0.6)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y), P(128), lambda u: 255 * u ** 1.1)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (4, 2, 2), 0.66))
    # The channel on top of the light pass: melt, crust, and the dark banks it runs between.
    st.img.alpha_composite(chan_lit)
    st.img.alpha_composite(material(crust, CRUST, shade(st, crust, base=116, bev=0.6, bev_k=1.3,
                                                        terms=[st.grain(sx(61), 12)])))
    st.img.alpha_composite(material(banks, BASALT, shade(st, banks, base=70, bev=0.5, bev_k=1.2)))
    st.img = add_light(st.img, blur(sub(chan, crust), P(1.2)), LAVA_GLOW, 0.25)
    # Lava seams: some cracks glow, strongly at the back and fading out before the intents' band.
    back = profile_v(st.size, P(FLOOR_LIP), P(WALK_Y + 6), lambda u: 255 * (1 - u) ** 1.3)
    pick = st.noise(10, 2, sx(59), octaves=2, amp=1.0).point(lambda v: 255 if v > 150 else 0)
    hot = mul(mul(crack, back), blur(pick, P(3)))
    st.img = glow_lines(st, st.img, hot, core=0.8, halo=0.3, halo_r=2.0)
    st.img = add_light(st.img, glint, (255, 170, 110), 0.4)
    return st.finish(transparent=True)


JOBS = [
    ("ragefire_far", make_ragefire_far),
    ("ragefire_mid", make_ragefire_mid),
    ("ragefire_floor", make_ragefire_floor),
]
