"""Wailing Caverns (#76): the green caves under the Barrens, where the Druids of the Fang keep Naralex dreaming.

Layer                   Size      y    Speed  Contents
wailing_caverns_far     1024x128   0   0.25   opaque: mossy grey-green rock lit by the caves' glow, a dark ceiling with
                                              dripping stalactites and long hanging vines, glowing fungus in the
                                              cracks, the great steaming fissure at x 214 (floor 1's landmark) whose
                                              vents give the caverns their wail, and a wide opening onto the green
                                              underground lake (still water, far rock, drifting mist). Its bottom 24
                                              rows hide behind mid.
wailing_caverns_mid     1024x128   0   0.6    transparent: a steam vent mound breathing a plume (x 150), giant cave
                                              mushrooms, mossy boulders, curtains of roots, serpentbloom plants and
                                              ferns on a strip of mossy rock (y 102+).
wailing_caverns_floor    512x128  88   1.0    transparent rows 0..20, then a ragged lip and wet, mossy rock with a
                                              shallow green stream behind the feet line, puddles and moss patches;
                                              the front darkens where the intents sit.

The light is a cool green ambient with soft pools from the lake, the vents and the fungus. The bright parts are small
(fungus caps, the steam's core, the water's glints), so the name, hit-number and intent zones stay dark and calm.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

SEED = 7600

# Grey limestone with a green cast, and its moss.
STONE = [(0, (4, 6, 5)), (50, (16, 21, 18)), (100, (34, 42, 36)), (128, (48, 57, 49)), (165, (70, 80, 68)),
         (205, (102, 112, 96)), (240, (142, 152, 132)), (255, (186, 196, 172))]
MOSS = [(0, (3, 8, 3)), (60, (14, 34, 12)), (110, (30, 62, 22)), (150, (50, 92, 32)), (195, (82, 128, 46)),
        (235, (130, 170, 74)), (255, (176, 204, 112))]
VINE = [(0, (3, 7, 3)), (70, (12, 28, 11)), (128, (26, 52, 20)), (180, (46, 82, 30)), (230, (80, 120, 46)),
        (255, (120, 156, 70))]
WATER = [(0, (2, 10, 10)), (70, (6, 30, 26)), (120, (14, 58, 46)), (170, (30, 100, 74)), (215, (70, 156, 112)),
         (240, (140, 210, 160)), (255, (210, 246, 214))]
MUSH = [(0, (10, 6, 10)), (60, (40, 26, 42)), (128, (88, 60, 92)), (180, (136, 98, 134)), (225, (186, 150, 176)),
        (255, (226, 204, 214))]
STALK = [(0, (10, 10, 8)), (60, (40, 40, 32)), (128, (96, 94, 76)), (190, (150, 146, 118)), (255, (206, 200, 168))]
ROOT = [(0, (6, 4, 3)), (60, (24, 16, 10)), (128, (54, 38, 24)), (180, (84, 62, 40)), (255, (140, 112, 80))]
BLOOM = [(0, (20, 6, 18)), (90, (90, 26, 80)), (150, (160, 60, 140)), (210, (214, 120, 196)), (255, (250, 200, 236))]

GLOW = (90, 220, 120)          # the fungus and the lake's light
STEAM = (170, 220, 190)        # the vents' breath
SPORE = (190, 255, 170)


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- shared helpers

def vine(st, m, x, top, length, rnd, sway=3.0, width=0.9):
    """A hanging vine: a wavering line down from `top`, with small leaves along it. Returns the leaf points."""
    pts = []
    leaves = []
    n = max(3, int(length / 3))
    ph = rnd.uniform(0, 6.28)
    for i in range(n + 1):
        y = top + length * i / n
        u = i / n
        pts.append((x + sway * math.sin(ph + u * 3.2) * u, y))
        if i > 1 and rnd.random() < 0.55:
            leaves.append(pts[-1])
    st.line(m, pts, width)
    return leaves


def leaf(st, m, x, y, s, rnd):
    side = rnd.choice((-1, 1))
    st.poly(m, [(x, y), (x + side * s * 1.6, y - s * 0.4), (x + side * s * 2.2, y + s * 0.4), (x + side * s * 0.8, y + s * 0.6)])


def steam_plume(st, cx, base, h, w, seed, soft=1.0):
    """Steam: soft noise in a widening column above (cx, base), fading as it rises. Returns an L mask."""
    n = st.noise(int(st.W / 8), 5, seed, octaves=4, amp=1.0).point(lambda v: int(clamp((v - 84) * 2.4, 0, 255)))
    col = st.m()
    left, right = [], []
    for i in range(13):
        u = i / 12
        y = base - h * u
        hw = w * (0.25 + 0.75 * u ** 0.8)
        dx = 3 * math.sin(u * 4.0)
        left.append((cx + dx - hw, y))
        right.append((cx + dx + hw, y))
    st.poly(col, left + right[::-1])
    col = blur(col, P(4 * soft))
    fade = profile_v(st.size, P(base - h), P(base), lambda u: 255 * u ** 0.9)
    return mul(mul(n, col), fade)


def fungus(st, m_cap, x, y, n, rnd, r=(0.6, 1.6)):
    """A cluster of small glowing fungus caps on the rock."""
    for _ in range(n):
        cx, cy = x + rnd.uniform(-5, 5), y + rnd.uniform(-3, 3)
        rr = rnd.uniform(*r)
        st.ellipse(m_cap, cx, cy, rr * 1.4, rr * 0.8)


# ---------------------------------------------------------------- the far wall

WC_VENT = 214             # the great fissure: floor 1 opens on it
WC_LAKE = (590, 850)      # the opening onto the underground lake
LAKE_Y = 86               # the water's surface inside the opening


def lake_mask(st):
    """The opening onto the lake: a broad, low arch, with a curtain of rock hanging into it."""
    x0, x1 = WC_LAKE
    rnd = random.Random(sx(11))
    ctrl = [(x0, 112), (x0 + 12, 70), (x0 + 40, 44), (x0 + 84, 32), (x0 + 130, 36), (x0 + 176, 28),
            (x0 + 222, 40), (x1 - 14, 66), (x1, 112)]
    pts = jagged(rnd, ctrl, rounds=4, amp=6.0)
    pts += [(x1 + 4, 128), (x0 - 4, 128)]
    m = st.m()
    st.poly(m, pts)
    hang = st.m()
    st.poly(hang, jagged(rnd, [(x0 + 104, 30), (x0 + 108, 46), (x0 + 114, 58)], 3, 2.0)
            + jagged(rnd, [(x0 + 120, 60), (x0 + 126, 44), (x0 + 132, 30)], 3, 2.0))
    m = sub(m, hang)
    return blur(m, P(0.5))


def paint_lake(st):
    """What the opening shows: a far green cavern in mist, rock pillars and the still lake with its glints."""
    W, H = st.size
    grad = Image.new("RGB", (1, H))
    gp = grad.load()
    for y in range(H):
        t = y / S
        if t < LAKE_Y:
            u = t / LAKE_Y
            c = (6 + 26 * u ** 2.0, 12 + 70 * u ** 2.0, 10 + 46 * u ** 2.0)
        else:
            u = (t - LAKE_Y) / (128 - LAKE_Y)
            c = (24 - 14 * u, 84 - 40 * u, 62 - 30 * u)
        gp[0, y] = tuple(int(v) for v in c)
    sc = grad.resize(st.size).convert("RGBA")
    x0, x1 = WC_LAKE
    rnd = random.Random(sx(12))
    mist = st.noise(18, 4, sx(13), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 112) * 3, 0, 255)))
    mist = mul(mist, profile_v(st.size, P(16), P(LAKE_Y), lambda u: 255 * u ** 1.1))
    sc = add_light(sc, scale_l(mist, 0.55), (60, 130, 96), 0.6)
    # Far walls: two depths of silhouette, the nearer one darker.
    for depth, (yb, col, a) in enumerate(((48, (22, 48, 38), 0.8), (64, (10, 24, 20), 0.95))):
        wall = st.m()
        ctrl = [(x0 - 10, yb + 8), (x0 + 70, yb - 12), (x0 + 140, yb + 4), (x0 + 210, yb - 10), (x1 + 10, yb + 4)]
        st.poly(wall, jagged(rnd, ctrl, 4, 8.0) + [(x1 + 10, LAKE_Y + 1), (x0 - 10, LAKE_Y + 1)])
        sc.alpha_composite(tinted(blur(wall, P(0.8 + depth * 0.5)), col, a))
    pillars = st.m()
    for px, w, top in ((x0 + 36, 6, 36), (x0 + 168, 8, 30), (x0 + 228, 5, 44)):
        st.poly(pillars, jagged(rnd, [(px - w, LAKE_Y + 1), (px - w * 0.6, top + 10), (px, top)], 3, 1.5)
                + jagged(rnd, [(px + w * 0.4, top + 6), (px + w, LAKE_Y + 1)], 3, 1.5))
    sc.alpha_composite(tinted(blur(pillars, P(0.5)), (8, 18, 15), 0.95))
    # The water: dark, still, with long horizontal glints and the far shore's glow.
    glints = st.m()
    for _ in range(60):
        gx = rnd.uniform(x0, x1)
        gy = rnd.uniform(LAKE_Y + 2, 124)
        d = (gy - LAKE_Y) / (128 - LAKE_Y)
        st.rect(glints, gx, gy, gx + rnd.uniform(3, 12) * (0.5 + d), gy + 0.35 + 0.3 * d)
    sc = add_light(sc, blur(glints, P(0.3)), (120, 220, 170), 0.35)
    shore = profile_v(st.size, P(LAKE_Y - 1), P(LAKE_Y + 5), lambda u: 255 * math.sin(math.pi * u) ** 2)
    sc = add_light(sc, shore, GLOW, 0.4)
    # Fireflies of spores over the water.
    sp = st.m()
    for _ in range(28):
        st.ellipse(sp, rnd.uniform(x0, x1), rnd.uniform(30, LAKE_Y - 4), 0.45, 0.45)
    sc = add_light(sc, sp, SPORE, 0.7)
    return sc


def fissure_mask(st):
    """The great fissure: a tall crack in the wall, narrow at the top and wider at its foot (behind mid)."""
    rnd = random.Random(sx(21))
    left = jagged(rnd, [(WC_VENT - 1, 6), (WC_VENT - 5, 30), (WC_VENT - 3, 50), (WC_VENT - 12, 78), (WC_VENT - 22, 112)], 4, 2.6)
    right = jagged(rnd, [(WC_VENT + 24, 112), (WC_VENT + 13, 80), (WC_VENT + 6, 54), (WC_VENT + 8, 30), (WC_VENT + 1, 6)], 4, 2.6)
    m = st.m()
    st.poly(m, left + right)
    return blur(m, P(0.4))


def make_wailing_caverns_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H
    hgt, tone = voronoi_rock(W, H, 46, sx(1), squash=0.42)
    hgt = to_strip(st, hgt)
    tone = to_strip(st, tone)
    big = st.noise(8, 2, sx(2), octaves=2, amp=0.9)
    ridged = st.noise(30, 7, sx(3), octaves=4, amp=1.0).point(lambda v: int(clamp(255 - abs(v - 128) * 3.6, 0, 255)))
    relief = Image.blend(hgt, ridged, 0.55)
    # Water-worn rock: rounded, with drip streaks running down it.
    drips = st.noise(int(W / 5), 8, sx(9), octaves=3, amp=1.0)
    sh = flat(st.size, 128)
    sh = add_signed(sh, bevel(relief, P(2.6), 1.0, light=(-0.5, -0.85)), 0.45)
    sh = add_signed(sh, bevel(st.noise(90, 16, sx(4), octaves=4, amp=1.0), P(1.2), 1.2), 0.6)
    sh = add_signed(sh, tone, 0.3)
    sh = add_signed(sh, big, 1.3)
    sh = add_signed(sh, drips, 0.22)
    sh = add_signed(sh, hgt.point(lambda v: int(128 - (255 - v) * 0.12)))
    sh = add_signed(sh, st.grain(sx(5), 6))
    rock = material(st.m(255), STONE, sh)
    st.img = rock
    # Moss: on the upper faces of the rock and thick near the floor, never in the cracks.
    moss = st.noise(26, 6, sx(6), octaves=4, amp=1.0).point(lambda v: int(clamp((v - 120) * 3.2, 0, 255)))
    moss = mul(moss, hgt.point(lambda v: int(clamp((v - 60) * 2.0, 0, 255))))
    moss = mul(moss, profile_v(st.size, P(20), P(128), lambda u: 255 * (0.35 + 0.65 * u)))
    st.img.alpha_composite(material(moss, MOSS, shade(st, moss, base=118, bev=1.0, bev_k=1.0,
                                                      terms=[st.grain(sx(7), 12), (big, 0.6)])))

    x0, x1 = WC_LAKE
    pools = [(radial(st, WC_VENT, 98, 70, 54, 32), (110, 200, 150), 0.65),
             (radial(st, (x0 + x1) / 2, 96, (x1 - x0) / 2 + 30, 46, 30), GLOW, 0.6),
             (radial(st, 420, 100, 60, 30, 24), GLOW, 0.35),
             (radial(st, 980, 96, 60, 30, 24), GLOW, 0.35),
             (profile_v(st.size, P(48), P(128), lambda u: 255 * u ** 1.4), (60, 120, 80), 0.6)]
    lt = light_rgb(st, (106, 124, 114), pools)
    st.img = light_mult(st.img, lt)

    # Glowing fungus in the cracks: small bright caps, a halo round each cluster.
    rnd = random.Random(sx(8))
    caps = st.m()
    for _ in range(26):
        fx, fy = rnd.uniform(0, W), rnd.uniform(46, 100)
        # Clear of the fissure and the lake, and of the tile's edge (a bright cap there reads as a seam).
        if abs(((fx - WC_VENT + W / 2) % W) - W / 2) < 24 or x0 - 6 < fx < x1 + 6 or fx < 10 or fx > W - 10:
            continue
        fungus(st, caps, fx, fy, rnd.randint(2, 5), rnd)
    st.img = add_light(st.img, blur(caps, P(0.3)), SPORE, 0.55)
    st.img = add_light(st.img, blur(caps, P(5)), GLOW, 0.5)

    # The opening onto the lake, its rim dark and its inner edge lit green.
    lm = lake_mask(st)
    lake = paint_lake(st)
    st.img.alpha_composite(tinted(blur(grow(lm, P(2)), P(2.5)), (0, 0, 0), 0.65))
    lake.putalpha(lm)
    st.img.alpha_composite(lake)
    lip = sub(lm, grow(lm, -P(3)))
    st.img.alpha_composite(tinted(blur(lip, P(0.6)), (3, 6, 5), 0.9))
    edge = sub(grow(lm, -P(2)), grow(lm, -P(3.2)))
    edge = mul(edge, bevel(lm, P(2.5), 1.0, light=(0.2, -0.95)).point(lambda v: int(clamp((v - 128) * 3, 0, 255))))
    st.img = add_light(st.img, blur(edge, P(0.4)), GLOW, 0.45)

    # The great fissure: a black crack, its edges lit, and the steam pouring out of it in two plumes.
    fm = fissure_mask(st)
    st.img.alpha_composite(tinted(blur(grow(fm, P(1.5)), P(2)), (0, 0, 0), 0.6))
    st.img.alpha_composite(tinted(fm, (2, 5, 4), 0.95))
    # The glow deep in the crack: dark at the top, a green light rising from the vents at its foot.
    deep = mul(fm, profile_v(st.size, P(40), P(112), lambda u: 255 * u ** 1.6))
    st.img = add_light(st.img, blur(deep, P(1.5)), (60, 170, 110), 0.75)
    core = st.m()
    st.line(core, [(WC_VENT - 1, 60), (WC_VENT - 2, 84), (WC_VENT, 110)], 2.0)
    core = mul(blur(core, P(1.0)), fm)
    st.img = add_light(st.img, core, (160, 240, 190), 0.55)
    st.img = add_light(st.img, blur(deep, P(8)), GLOW, 0.3)
    # The rock lip round the crack: its left edge catches the light from inside.
    rim = sub(grow(fm, P(1.2)), fm)
    rim = mul(rim, profile_v(st.size, P(30), P(112), lambda u: 255 * u))
    st.img = add_light(st.img, blur(rim, P(0.4)), (130, 210, 160), 0.45)
    # Steam pours out of it as a soft pale veil: two plumes, the higher one thinner.
    for k, (cx, base, h, w, a) in enumerate(((WC_VENT - 1, 76, 66, 20, 0.42), (WC_VENT + 1, 112, 74, 30, 0.5))):
        plume = steam_plume(st, cx, base, h, w, sx(22 + k))
        st.img.alpha_composite(tinted(scale_l(plume, a), (176, 214, 192)))
        st.img = add_light(st.img, scale_l(blur(plume, P(3)), 0.5), GLOW, 0.25)
    # A few thin side vents letting off wisps along the wall.
    for k, vx in enumerate((452, 958)):
        plume = steam_plume(st, vx, 100, 40, 12, sx(30 + k), soft=0.7)
        st.img.alpha_composite(tinted(scale_l(plume, 0.3), (160, 200, 180)))

    # Ceiling: a dark vault with stalactites whose tips drip.
    ceil = profile_v(st.size, 0, P(40), lambda u: 255 * (1 - u) ** 1.5)
    st.img.alpha_composite(tinted(ceil, (2, 5, 4), 0.74))
    rnd = random.Random(sx(14))
    teeth, tips = st.m(), st.m()
    x = rnd.uniform(0, 30)
    while x < W - 20:
        w = rnd.uniform(5, 14)
        L = rnd.uniform(8, 26)
        lean = rnd.uniform(-1.5, 1.5)
        st.poly(teeth, [(x - w / 2, 0), (x + w / 2, 0), (x + w * 0.2 + lean, L * 0.6), (x + lean, L),
                        (x - w * 0.25 + lean, L * 0.55)])
        st.ellipse(tips, x + lean, L + 1.0, 0.6, 1.1)
        x += rnd.uniform(20, 56)
    st.img.alpha_composite(tinted(blur(offset(teeth, P(1), P(2)), P(2)), (0, 0, 0), 0.55))
    tsh = shade(st, teeth, base=92, bev=1.2, bev_k=1.4, light=(-0.4, 0.9), top=-30, bottom=10, y0=0, y1=30,
                terms=[st.grain(sx(15), 8)])
    st.img.alpha_composite(light_mult(material(teeth, STONE, tsh), light_rgb(st, (120, 140, 128), pools[:2])))
    st.img = add_light(st.img, blur(tips, P(0.4)), (150, 230, 190), 0.4)

    # Hanging vines: long dark strands from the ceiling with leaves, thick over the fissure and the lake's arch.
    vm, lm2 = st.m(), st.m()
    rnd = random.Random(sx(16))
    x = rnd.uniform(0, 14)
    while x < W:
        near = abs(((x - WC_VENT + W / 2) % W) - W / 2) < 40 or (x0 + 10 < x < x1 - 10)
        n = 3 if near else 1
        for _ in range(n):
            vx = clamp(x + rnd.uniform(-6, 6), 8, W - 8)   # clear of the tile's edge
            length = rnd.uniform(26, 64) if near else rnd.uniform(16, 40)
            for lx, ly in vine(st, vm, vx, 0, length, rnd, sway=rnd.uniform(1.5, 4), width=1.1):
                leaf(st, lm2, lx, ly, rnd.uniform(1.2, 2.2), rnd)
        x += rnd.uniform(14, 38) if near else rnd.uniform(30, 70)
    allv = ImageChops.lighter(vm, lm2)
    st.img.alpha_composite(tinted(blur(offset(allv, P(1), P(1.5)), P(1.2)), (0, 0, 0), 0.45))
    vsh = shade(st, allv, base=118, bev=0.5, bev_k=1.2, top=-24, bottom=16, y0=0, y1=60, terms=[st.grain(sx(17), 12)])
    st.img.alpha_composite(light_mult(material(allv, VINE, vsh), light_rgb(st, (150, 170, 150), pools[:2])))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- the mid layer

GROUND_Y = 104


def mushroom(st, masks, x, base, h, cap_w, rnd):
    """A giant cave mushroom: a pale curved stalk, a wide domed cap with gills under it and glowing spots."""
    lean = rnd.uniform(-4, 4)
    sw = cap_w * 0.12
    st.poly(masks["stalk"], [(x - sw * 1.3, base), (x - sw + lean * 0.5, base - h * 0.5), (x - sw * 0.8 + lean, base - h),
                             (x + sw * 0.8 + lean, base - h), (x + sw + lean * 0.5, base - h * 0.5), (x + sw * 1.3, base)])
    cy = base - h
    pts = []
    for i in range(17):
        a = math.pi + math.pi * i / 16
        pts.append((x + lean + math.cos(a) * cap_w / 2, cy + math.sin(a) * cap_w * 0.32))
    st.poly(masks["cap"], pts + [(x + lean + cap_w / 2, cy + 1.2), (x + lean - cap_w / 2, cy + 1.2)])
    st.poly(masks["gills"], [(x + lean - cap_w * 0.46, cy + 0.6), (x + lean + cap_w * 0.46, cy + 0.6),
                             (x + lean + cap_w * 0.3, cy + 2.6), (x + lean - cap_w * 0.3, cy + 2.6)])
    for _ in range(int(cap_w / 5)):
        a = rnd.uniform(math.pi * 1.1, math.pi * 1.9)
        r = rnd.uniform(0.3, 0.85)
        st.ellipse(masks["spots"], x + lean + math.cos(a) * cap_w / 2 * r, cy + math.sin(a) * cap_w * 0.32 * r,
                   rnd.uniform(0.6, 1.3), rnd.uniform(0.4, 0.9))
    return (x + lean, cy - cap_w * 0.15)


def vent_mound(st, masks, x, base, w, h, rnd):
    """A steam vent: a low crusted mound of rock with a dark mouth at its top."""
    pts = []
    for i in range(15):
        a = math.pi + math.pi * i / 14
        r = 1 + rnd.uniform(-0.07, 0.07)
        k = 0.35 + 0.65 * abs(math.cos(a))
        pts.append((x + math.cos(a) * w / 2 * r, base + math.sin(a) * h * r * (1.15 - 0.3 * k)))
    st.poly(masks["mound"], pts + [(x + w / 2, base), (x - w / 2, base)])
    st.ellipse(masks["mouth"], x, base - h * 0.98, w * 0.13, 1.6)


def boulder(st, masks, x, base, w, h, rnd):
    pts = []
    for i in range(14):
        a = math.pi + math.pi * i / 13
        r = 1 + rnd.uniform(-0.09, 0.09)
        pts.append((x + math.cos(a) * w / 2 * r, base + math.sin(a) * h * r))
    st.poly(masks["boulder"], pts + [(x + w / 2, base), (x - w / 2, base)])
    # Moss over its top half.
    top = []
    for i in range(14):
        a = math.pi + math.pi * i / 13
        r = 1.02 + rnd.uniform(-0.05, 0.05)
        top.append((x + math.cos(a) * w / 2 * r * 0.92, base + math.sin(a) * h * r))
    st.poly(masks["moss"], top + [(x + w * 0.42, base - h * 0.42), (x, base - h * 0.55 + rnd.uniform(-1, 1)),
                                  (x - w * 0.42, base - h * 0.4)])


def roots(st, masks, x, top, base, n, rnd):
    """A curtain of roots hanging down a rock face onto the ground."""
    for _ in range(n):
        rx = x + rnd.uniform(-10, 10)
        pts = []
        y = top
        while y < base:
            pts.append((rx + 1.6 * math.sin(y * 0.3 + rx), y))
            y += 3
        st.line(masks["root"], pts, rnd.uniform(0.6, 1.2))


def bloom(st, masks, x, base, rnd):
    """Serpentbloom: a few curling stems with violet heads."""
    for _ in range(rnd.randint(3, 5)):
        h = rnd.uniform(5, 10)
        lean = rnd.uniform(-3, 3)
        st.line(masks["stem"], [(x, base), (x + lean * 0.5, base - h * 0.6), (x + lean, base - h)], 0.5)
        st.ellipse(masks["bloom"], x + lean, base - h - 0.6, 1.3, 1.0)


def fern(st, masks, x, base, s, rnd):
    for k in range(5):
        a = math.pi * (0.15 + 0.7 * k / 4) + rnd.uniform(-0.1, 0.1)
        L = s * rnd.uniform(0.7, 1.0)
        tip = (x - math.cos(a) * L, base - math.sin(a) * L * 0.9)
        st.line(masks["fern"], [(x, base), ((x + tip[0]) / 2, (base + tip[1]) / 2 - 1.2), tip], 0.7)


def stalagmite(st, masks, x, base, h, w, rnd):
    """A stalagmite: a tapered, slightly leaning spike of wet rock, moss round its foot."""
    lean = rnd.uniform(-3, 3)
    pts = jagged(rnd, [(x - w / 2, base), (x - w * 0.3 + lean * 0.4, base - h * 0.5), (x + lean, base - h)], 2, 1.2)
    pts += jagged(rnd, [(x + lean + 0.8, base - h + 1.5), (x + w * 0.3 + lean * 0.4, base - h * 0.5), (x + w / 2, base)], 2, 1.2)
    st.poly(masks["mite"], pts)
    st.poly(masks["moss"], [(x - w * 0.62, base), (x - w * 0.4, base - h * 0.18), (x, base - h * 0.24 + rnd.uniform(-1, 1)),
                            (x + w * 0.42, base - h * 0.16), (x + w * 0.62, base)])


def make_wailing_caverns_mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(31))
    g = ground_mask(st, sx(32), GROUND_Y, amp=2.5)
    dirt_n = st.noise(60, 4, sx(33), octaves=3, amp=0.9)
    stones = pebbles(st, sx(34), 130, GROUND_Y - 1, 126, 1.0, 2.6)
    sh = shade(st, g, base=104, bev=2.0, bev_k=1.0, top=24, bottom=-30, y0=GROUND_Y - 3, y1=128,
               terms=[(dirt_n, 0.8), st.grain(sx(35), 8), (bevel(stones, P(1.0), 1.2), 0.8)])
    put(st, g, STONE, sh, shadow=(0, -1.5, 3, 0.6))
    gm = st.noise(40, 4, sx(36), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 118) * 3, 0, 255)))
    gm = mul(gm, g)
    st.img.alpha_composite(material(gm, MOSS, shade(st, gm, base=116, bev=0.6, terms=[st.grain(sx(37), 12)])))

    mk = {k: st.m() for k in ("stalk", "cap", "gills", "spots", "mound", "mouth", "boulder", "moss", "root", "stem",
                               "bloom", "fern", "mite")}
    base = GROUND_Y + 6
    caps = []
    # The vent mound breathing steam: the landmark of floor 1, with mushrooms on either side.
    vent_mound(st, mk, 150, base, 46, 15, rnd)
    caps.append(mushroom(st, mk, 96, base, 40, 30, rnd))
    caps.append(mushroom(st, mk, 112, base, 22, 16, rnd))
    caps.append(mushroom(st, mk, 204, base, 30, 24, rnd))
    vent_mound(st, mk, 688, base + 1, 34, 11, rnd)
    caps.append(mushroom(st, mk, 404, base, 46, 34, rnd))
    caps.append(mushroom(st, mk, 426, base + 1, 20, 14, rnd))
    caps.append(mushroom(st, mk, 760, base, 36, 26, rnd))
    caps.append(mushroom(st, mk, 936, base, 28, 22, rnd))
    for bx, bw, bh in ((270, 30, 14), (530, 40, 18), (612, 22, 10), (860, 32, 14), (1000, 24, 11)):
        boulder(st, mk, bx, base + 1, bw, bh, rnd)
    # Stalagmites: dark spikes that give the strip its depth, a tall pair framing floor 1's left edge.
    for mx, mh, mw in ((30, 62, 16), (50, 40, 11), (318, 34, 10), (586, 56, 15), (604, 30, 9), (842, 46, 13), (990, 36, 11)):
        stalagmite(st, mk, mx, base + 1, mh, mw, rnd)
    roots(st, mk, 532, base - 30, base - 4, 6, rnd)
    roots(st, mk, 862, base - 22, base - 2, 4, rnd)
    for bx in (240, 330, 470, 580, 726, 818, 900, 984):
        bloom(st, mk, bx + rnd.uniform(-4, 4), base + 1, rnd)
    for fx in (60, 176, 300, 366, 506, 650, 792, 1012):
        fern(st, mk, fx + rnd.uniform(-4, 4), base + 1, rnd.uniform(6, 10), rnd)

    solid = st.m()
    for k in ("stalk", "mound", "boulder", "mite"):
        solid = ImageChops.lighter(solid, mk[k])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.9), (0, 0, 0)))

    vn = st.noise(int(W / 4), 3, sx(38), octaves=3, amp=0.8)
    put(st, mk["mite"], STONE, shade(st, mk["mite"], base=96, bev=1.6, bev_k=1.4, light=(-0.7, -0.6),
                                     terms=[st.grain(sx(48), 12), (vn, 0.6)]), outline=0.6, outline_col=(2, 4, 3), outline_a=0.8)
    put(st, mk["mound"], STONE, shade(st, mk["mound"], base=112, bev=2.2, bev_k=1.3, terms=[st.grain(sx(39), 12), (vn, 0.5)]),
        outline=0.5, outline_col=(2, 4, 3), outline_a=0.7)
    st.img.alpha_composite(tinted(blur(mk["mouth"], P(0.3)), (2, 4, 3), 0.95))
    put(st, mk["boulder"], STONE, shade(st, mk["boulder"], base=110, bev=2.0, bev_k=1.3, terms=[st.grain(sx(40), 12)]),
        outline=0.5, outline_col=(2, 4, 3), outline_a=0.7)
    put(st, mk["moss"], MOSS, shade(st, mk["moss"], base=126, bev=1.0, bev_k=1.0, terms=[st.grain(sx(41), 14), (vn, 0.5)]))
    put(st, mk["root"], ROOT, shade(st, mk["root"], base=118, bev=0.4, terms=[st.grain(sx(42), 10)]), outline=0.3)
    put(st, mk["stalk"], STALK, shade(st, mk["stalk"], base=128, bev=1.0, bev_k=1.4, terms=[(vn, 0.4)]), outline=0.5,
        outline_col=(4, 4, 3), outline_a=0.75)
    put(st, mk["gills"], STALK, shade(st, mk["gills"], base=90, bev=0.4))
    put(st, mk["cap"], MUSH, shade(st, mk["cap"], base=120, bev=2.0, bev_k=1.4, terms=[st.grain(sx(43), 10), (vn, 0.5)]),
        outline=0.5, outline_col=(6, 3, 6), outline_a=0.8, shadow=(1, 2, 2.0, 0.45))
    put(st, mk["stem"], VINE, shade(st, mk["stem"], base=140, bev=0))
    put(st, mk["fern"], MOSS, shade(st, mk["fern"], base=136, bev=0.3, terms=[st.grain(sx(44), 10)]))
    put(st, mk["bloom"], BLOOM, shade(st, mk["bloom"], base=150, bev=0.4, bev_k=1.2))

    pools = [(radial(st, 150, base - 30, 70, 44, 26), (120, 200, 160), 0.6)]
    pools += [(radial(st, cx, cy + 10, 40, 26, 18), GLOW, 0.35) for cx, cy in caps]
    pools.append((profile_v(st.size, P(70), P(128), lambda u: 255 * u), (60, 110, 80), 0.5))
    lt = light_rgb(st, (124, 140, 130), pools)
    st.img = light_mult(st.img, lt)

    # Glows after the light pass: the spots on the caps, the vents' breath, a few spores.
    st.img = add_light(st.img, blur(mk["spots"], P(0.3)), SPORE, 0.65)
    st.img = add_light(st.img, mul(blur(mk["spots"], P(3)), st.img.getchannel("A")), GLOW, 0.35)
    st.img = add_light(st.img, blur(mk["bloom"], P(1.5)), (200, 90, 180), 0.15)
    # The steam is painted as a soft, half-transparent veil over everything behind it.
    for k, (vx, vbase, vh, vw, a) in enumerate(((150, base - 14, 74, 20, 0.62), (688, base - 10, 52, 14, 0.5))):
        plume = steam_plume(st, vx, vbase, vh, vw, sx(45 + k))
        st.img.alpha_composite(tinted(scale_l(plume, a), (150, 196, 170)))
    sp = st.m()
    for _ in range(30):
        st.ellipse(sp, rnd.uniform(0, W), rnd.uniform(40, 100), 0.45, 0.45)
    veil = Image.new("RGBA", st.size, (0, 0, 0, 0))
    veil.alpha_composite(tinted(sp, SPORE, 0.9))
    st.img.alpha_composite(veil)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- the floor

CH_TOP = 23.0           # the stream: behind the feet line (stage 111 to 117.5)
CH_BOT = 29.5


def make_wailing_caverns_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(51))
    g = ground_mask(st, sx(52), FLOOR_LIP, amp=2.0)
    hgt, tone = voronoi_rock(W, 128, 64, sx(53), squash=0.26)
    hgt = to_strip(st, hgt)
    tone = to_strip(st, tone)
    crack = mul(hgt.point(lambda v: 255 if v < 36 else (0 if v > 86 else int((86 - v) * 255 / 50))), g)
    dirt_n = st.noise(48, 6, sx(54), octaves=3, amp=0.9)
    stones = pebbles(st, sx(55), 240, FLOOR_LIP, 126, 0.7, 1.8)
    sh = shade(st, g, base=110, bev=1.8, bev_k=1.0, top=18, bottom=-6, y0=FLOOR_LIP, y1=WALK_Y,
               terms=[(dirt_n, 1.0), st.grain(sx(56), 9), (bevel(stones, P(0.8), 1.5), 0.7), (tone, 0.3),
                      (bevel(hgt, P(1.6), 1.0, light=(-0.3, -0.95)), 0.35)])
    put(st, g, STONE, sh, shadow=(0, -2, 3, 0.7))
    st.img.alpha_composite(tinted(blur(crack, P(0.5)), (2, 5, 3), 0.55))
    # Moss in soft patches, thicker in the cracks' shelter and toward the back.
    moss = st.noise(22, 5, sx(57), octaves=4, amp=1.0).point(lambda v: int(clamp((v - 122) * 3.4, 0, 255)))
    moss = mul(mul(moss, g), profile_v(st.size, P(FLOOR_LIP), P(120), lambda u: 255 * (1 - 0.45 * u)))
    st.img.alpha_composite(material(moss, MOSS, shade(st, moss, base=118, bev=0.8, terms=[st.grain(sx(58), 12)])))
    # Puddles: dark still water with a pale rim of reflected light.
    pud, rimm = st.m(), st.m()
    for _ in range(7):
        px, py = rnd.uniform(10, W - 10), rnd.uniform(40, 112)
        rx = rnd.uniform(7, 16) * (0.7 + (py - FLOOR_LIP) / 120)
        ry = rx * rnd.uniform(0.16, 0.24)
        pts = []
        for i in range(14):
            a = 2 * math.pi * i / 14
            r = 1 + rnd.uniform(-0.28, 0.22)
            pts.append((px + math.cos(a) * rx * r, py + math.sin(a) * ry * r))
        st.poly(pud, pts)
        st.ellipse(rimm, px - rx * 0.25, py - ry * 0.3, rx * 0.45, ry * 0.22)
    pud = mul(blur(pud, P(0.4)), g)
    pud = mul(pud, profile_v(st.size, 0, P(1), lambda u: 0))   # #76 review: no puddles (they read as flat bars)
    rimm = mul(rimm, pud)

    # The stream along the back, behind the feet line: dark green water with flowing glints and mossy banks.
    # Ragged banks: the stream widens and narrows, and a few stones break its surface.
    brnd = random.Random(sx(62))
    top_edge = jagged(brnd, [(x, CH_TOP + brnd.uniform(-0.8, 0.8)) for x in range(0, W + 1, 32)], 3, 0.9)
    bot_edge = jagged(brnd, [(x, CH_BOT + brnd.uniform(-0.8, 0.8)) for x in range(W, -1, -32)], 3, 0.9)
    top_edge[-1] = (W, top_edge[0][1])
    bot_edge[0] = (W, bot_edge[-1][1])
    chan = mul(st.poly(st.m(), [(-2, top_edge[0][1])] + top_edge + [(W + 2, top_edge[0][1]), (W + 2, bot_edge[-1][1])]
                       + bot_edge + [(-2, bot_edge[-1][1])]), g)
    stones_m = st.m()
    for _ in range(9):
        cx = brnd.uniform(12, W - 12)
        st.ellipse(stones_m, cx, (CH_TOP + CH_BOT) / 2 + brnd.uniform(-0.8, 0.8), brnd.uniform(2.0, 4.0), brnd.uniform(1.2, 1.8))
    flow = st.noise(int(W / 5), 2, sx(60), octaves=3, amp=1.0)
    chan_lit = material(chan, WATER, shade(st, chan, base=118, bev=0, top=14, bottom=-26, y0=CH_TOP, y1=CH_BOT,
                                           terms=[(flow, 0.6)]))
    gl = st.m()
    x = rnd.uniform(0, 4)
    while x < W - 2:
        y = rnd.uniform(CH_TOP + 1.2, CH_BOT - 1.2)
        st.rect(gl, x, y, x + rnd.uniform(1.5, 4), y + 0.3)
        x += rnd.uniform(9, 26)
    gl = mul(gl, chan)
    banks = mul(sub(grow(chan, P(1.4)), chan), g)

    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.4)
    lt = light_rgb(st, (104, 120, 110), [(key, (70, 140, 100), 1.0),
                                        (profile_v(st.size, P(CH_BOT), P(CH_BOT + 16), lambda u: 255 * (1 - u) ** 2),
                                         (80, 170, 120), 0.45)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y), P(128), lambda u: 255 * u ** 1.1)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (2, 4, 3), 0.66))
    st.img.alpha_composite(chan_lit)
    st.img.alpha_composite(material(banks, MOSS, shade(st, banks, base=86, bev=0.5, bev_k=1.2)))
    st.img.alpha_composite(material(stones_m, STONE, shade(st, stones_m, base=104, bev=0.8, bev_k=1.4, terms=[st.grain(sx(63), 10)])))
    st.img = add_light(st.img, blur(sub(grow(stones_m, P(0.8)), stones_m), P(0.4)), (150, 230, 190), 0.3)
    st.img = add_light(st.img, blur(gl, P(0.6)), (150, 230, 190), 0.4)
    st.img = add_light(st.img, blur(chan, P(1.4)), GLOW, 0.12)
    st.img = add_light(st.img, mul(blur(rimm, P(0.4)), profile_v(st.size, P(FLOOR_LIP), P(WALK_Y + 10),
                                                                     lambda u: 255 * (1 - u))), (140, 210, 180), 0.35)
    return st.finish(transparent=True)


JOBS = [
    ("wailing_caverns_far", make_wailing_caverns_far),
    ("wailing_caverns_mid", make_wailing_caverns_mid),
    ("wailing_caverns_floor", make_wailing_caverns_floor),
]
