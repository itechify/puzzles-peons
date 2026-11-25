"""Arathi Highlands (#88): wide windswept grassland at the end of a stormy sunset, the old stones of Arathor.

Layer           Size      y    Speed  Contents
arathi_far     1024x128   0   0.25   opaque: a stormy dusk sky (violet above, long wind-torn cloud banks lit amber
                                     from below, the sun's last glow low behind the hills at x 200), low blue
                                     ranges on the horizon, three depths of rolling grass hills with wind streaks,
                                     Thoradin's Wall (x 0..420, inside floor 1's window) running along a ridge in
                                     broken crenellated runs to a roofless gate tower (x 268), lone wind-bent
                                     trees, and further on the broken towers of Stromgarde on their hill (x 610..780,
                                     a few Syndicate lights in them). Its bottom rows hide behind mid.
arathi_mid     1024x128   0   0.6    transparent: on a strip of long wind-combed grass (y 104+), the Circle of
                                     Binding (x 70..250): a ring of tall grey standing stones and trilithons on a low
                                     mound round a flat altar stone, the far side smaller and hazed, a faint old
                                     glow in the altar's runes; a Witherbark troll camp (x 290..400): carved totem
                                     poles with tusked masks and feathers, skulls on stakes, a hide tent on crossed
                                     poles and a campfire; the Drywhisker kobolds' mine in a rock bank with candles and a cart;
                                     a Boulderfist ogre camp: a big hide tent hung with tusks and bones, a spiked
                                     palisade, a cauldron on a fire; a broken stone farmhouse and a bent tree.
arathi_floor    512x128  88   1.0    transparent rows 0..20 (grass tips), then a long-grass verge, the old Arathor
                                     road of big cracked flagstones half sunk in earth and grass (the feet line
                                     runs along them), a front verge and a dark band of long grass, thistles and
                                     stones that darkens toward the front.

The sun has just set behind the hills on the left (its glow sits at far x 200): bevels and rims come from the upper
left, warm and low. The wind blows from the left, so grass, cloud and trees all lean to the right. Warm light
otherwise only from the two campfires, the kobolds' candles and Stromgarde's few lights.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.loch_modan import chunks, curve, facets, hprof, rocks, vstrip_rgb, wave, wavy, wrapd
from stage.silverpine import rot, wisps

SEED = 9300
LIGHT = (-0.8, -0.6)            # the afterglow, low on the left
SUN = (255, 160, 96)            # the last of the sun
FIRE = (255, 150, 60)
CANDLE = (255, 196, 110)

# ---------------------------------------------------------------- materials (128 = base tone)

HILL = [(0, (6, 6, 4)), (60, (20, 22, 13)), (128, (46, 48, 26)), (180, (74, 72, 38)), (230, (110, 102, 58)),
        (255, (150, 136, 86))]
GRASS = [(0, (6, 6, 3)), (60, (22, 23, 12)), (128, (50, 50, 24)), (180, (80, 76, 38)), (230, (118, 108, 60)),
         (255, (162, 148, 96))]
TREE = [(0, (3, 4, 4)), (60, (10, 14, 12)), (128, (22, 30, 22)), (180, (38, 46, 32)), (230, (62, 68, 46)),
        (255, (96, 98, 70))]
WALLSTONE = [(0, (8, 7, 9)), (60, (28, 26, 30)), (128, (58, 54, 58)), (180, (88, 82, 82)), (230, (124, 114, 108)),
             (255, (166, 152, 138))]
MEGALITH = [(0, (7, 7, 9)), (60, (26, 26, 30)), (128, (58, 58, 62)), (180, (88, 86, 88)), (230, (124, 120, 116)),
            (255, (170, 162, 150))]
LICHEN = (62, 70, 44)
TOTEM = [(0, (8, 5, 3)), (60, (28, 18, 11)), (128, (60, 40, 24)), (180, (92, 64, 40)), (230, (128, 96, 64)),
         (255, (170, 136, 98))]
PAINT_RED = [(0, (16, 3, 2)), (128, (110, 26, 16)), (200, (160, 52, 30)), (255, (200, 100, 70))]
PAINT_TEAL = [(0, (2, 10, 10)), (128, (22, 74, 70)), (200, (44, 112, 102)), (255, (96, 160, 146))]
BONE = [(0, (10, 9, 8)), (60, (40, 38, 34)), (128, (92, 86, 74)), (180, (134, 126, 108)), (230, (174, 166, 144)),
        (255, (210, 202, 180))]
HIDE = [(0, (12, 8, 6)), (60, (40, 28, 19)), (128, (80, 58, 38)), (180, (114, 88, 58)), (230, (152, 124, 86)),
        (255, (190, 164, 122))]
FEATHER = [(0, (4, 4, 6)), (128, (30, 34, 44)), (255, (96, 100, 110))]
ROCK = [(0, (6, 6, 7)), (60, (22, 21, 24)), (128, (48, 46, 48)), (180, (76, 72, 70)), (230, (108, 102, 94)),
        (255, (146, 138, 124))]
TIMBER = [(0, (7, 5, 3)), (60, (24, 17, 11)), (128, (52, 38, 25)), (180, (80, 61, 41)), (230, (114, 92, 66)),
          (255, (156, 130, 98))]
EARTH = [(0, (7, 6, 5)), (60, (25, 21, 17)), (128, (54, 45, 35)), (180, (82, 70, 54)), (230, (116, 102, 80)),
         (255, (156, 140, 112))]
FLAG = [(0, (7, 7, 8)), (60, (27, 26, 28)), (128, (60, 57, 56)), (180, (92, 87, 82)), (225, (128, 120, 110)),
        (255, (170, 160, 144))]
THISTLE = [(0, (6, 4, 8)), (128, (60, 34, 66)), (200, (96, 58, 100)), (255, (140, 100, 140))]
IRONC = [(0, (4, 4, 5)), (60, (16, 16, 18)), (128, (36, 36, 40)), (190, (64, 64, 70)), (255, (110, 108, 112))]


def sx(k):
    return SEED + k


def rim(st, a, dx, dy, color, k, soft=0.3, gate=None):
    """Additive rim light along the edges of mask a that face (-dx, -dy)."""
    e = sub(a, offset(a, P(dx), P(dy)))
    if gate is not None:
        e = mul(e, gate)
    st.img = add_light(st.img, blur(e, P(soft)), color, k)


def sun_rim(st, a, k, soft=0.3, gate=None):
    """The afterglow's rim on the upper left edges of a."""
    rim(st, a, 0.8, 0.5, SUN, k, soft=soft, gate=gate)


def wind_blades(st, m, rnd, n, x0, x1, y0, y1, l0, l1, w=0.5, clear=2, lean=0.55):
    """Long grass combed by the wind from the left: each blade arcs over to the right."""
    for _ in range(n):
        bx = rnd.uniform(x0, x1)
        if clear and (bx % st.W < clear or bx % st.W > st.W - clear):
            continue
        by = rnd.uniform(y0, y1)
        ln = rnd.uniform(l0, l1) * (0.7 + 0.6 * (by - y0) / max(1, y1 - y0))
        a = lean + rnd.uniform(-0.35, 0.45)
        st.line(m, [(bx, by), (bx + ln * math.sin(a) * 0.3, by - ln * 0.55),
                    (bx + ln * math.sin(a) * 0.75, by - ln * 0.85), (bx + ln * math.sin(a) * 1.1, by - ln * 0.9)], w)
    return m


def bent_tree(st, trunk, crown, ch, rnd, x, base, h, r):
    """A lone highland tree bent by the wind: a leaning trunk, branches swept right, a crown streaming right."""
    lean = h * 0.35
    pts = []
    for k in range(9):
        u = k / 8
        pts.append((x + lean * u ** 1.6, base - h * 0.7 * u))
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        st.line(trunk, [a, b], max(0.8, r * 0.24 * (1 - 0.55 * i / 8)))
    st.poly(trunk, [(x - r * 0.3, base + 0.5), (x + r * 0.35, base + 0.5), (x + r * 0.1, base - h * 0.12),
                    (x - r * 0.05, base - h * 0.12)])
    tx, ty = pts[-1]
    for (dx, dy, wd) in ((r * 1.1, -r * 0.35, 0.8), (r * 0.6, -r * 0.8, 0.7), (-r * 0.4, -r * 0.5, 0.6)):
        st.line(trunk, [(tx, ty), (tx + dx * 0.5, ty + dy * 0.6), (tx + dx, ty + dy)], wd)
    for _ in range(int(22 + 2 * r)):
        u = rnd.random()
        cx = tx + (-0.6 + 2.2 * u) * r
        cy = ty - r * 0.45 + rnd.uniform(-0.6, 0.3) * r * (1 - 0.5 * u) + u * r * 0.2
        rr = r * rnd.uniform(0.28, 0.5) * (1.1 - 0.4 * u)
        st.ellipse(crown, cx, cy, rr * 1.3, rr * 0.8)
        if ch is not None:
            st.ellipse(ch, cx, cy, rr * 1.3, rr * 0.8, fill=rnd.randint(70, 255))


# ---------------------------------------------------------------- Arathi: far

SUN_X = 200                     # where the sun went down (far texels)
GATE_X = 268                    # Thoradin's Wall's gate tower (clear of the circle and the tall totem)
STROM_X = 690                   # Stromgarde's keep, far off

SKY = [(0, (14, 10, 26)), (14, (22, 16, 38)), (30, (40, 28, 56)), (46, (64, 42, 70)), (58, (92, 58, 74)),
       (68, (116, 74, 74)), (78, (124, 84, 74)), (90, (98, 70, 70)), (128, (56, 44, 52))]


def paint_sky(st):
    W = st.W
    st.img = vstrip_rgb(st, SKY).convert("RGBA")
    glow = radial(st, SUN_X, 80, 210, 34, 50)
    st.img = add_light(st.img, glow, (120, 62, 24), 0.75)
    st.img = add_light(st.img, radial(st, SUN_X, 84, 60, 12, 16), (150, 90, 40), 0.5)
    # Long wind-torn banks of cloud: stretched noise, dark violet bodies, amber undersides near the sun.
    cn = st.noise(5, 16, sx(1), octaves=4, amp=1.2)
    band = profile_v(st.size, P(4), P(66), lambda u: 255 * math.sin(math.pi * u) ** 0.8)
    body = blur(mul(cn.point(lambda v: int(clamp((v - 126) * 3.2, 0, 255))), band), P(0.8))
    st.img.alpha_composite(tinted(body, (26, 18, 36), 0.7))
    under = mul(blur(sub(body, offset(body, 0, P(-1.6))), P(0.6)), profile_v(st.size, P(8), P(30), lambda u: 255 * u))
    st.img = add_light(st.img, mul(under, ImageChops.lighter(scale_l(glow, 1.5), flat(st.size, 46))),
                       (210, 120, 70), 0.6)
    tops = mul(blur(sub(body, offset(body, 0, P(1.6))), P(0.8)), profile_v(st.size, P(6), P(30), lambda u: 255 * u))
    st.img = add_light(st.img, tops, (60, 46, 76), 0.4)
    # Wisps torn off the banks, streaming right.
    torn = st.noise(14, 40, sx(2), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 150) * 4, 0, 255)))
    torn = mul(torn, profile_v(st.size, P(20), P(70), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(blur(torn, P(0.5)), (40, 28, 50), 0.5))
    st.img = add_light(st.img, mul(blur(sub(torn, offset(torn, 0, P(-1))), P(0.4)), glow), (220, 130, 70), 0.5)


def paint_ranges(st):
    """Low blue ranges on the far horizon, the sun's glow behind them."""
    W = st.W
    for k, (y, amp, col, seed) in enumerate(((60, 6, (54, 42, 70), 3), (66, 4, (40, 32, 54), 4))):
        rnd = random.Random(sx(seed))
        pts = [(x, y + wave(W, x, [(amp, 3, seed), (amp * 0.5, 7, seed * 1.7), (amp * 0.25, 19, seed)]))
               for x in range(0, W + 1, 8)]
        pts = jagged(rnd, pts, rounds=3, amp=1.2)
        pts[-1] = (W, pts[0][1])
        m = st.poly(st.m(), pts + [(W, 130), (0, 130)])
        cr = facets(st, sx(seed + 10), 120, 10, levels=4)
        sh = shade(st, m, base=120, bev=1.5, bev_k=0.5, light=LIGHT, top=10, bottom=-20, y0=y - 8, y1=y + 20,
                   terms=[(bevel(cr, P(0.8), 1.0, light=LIGHT), 0.4)])
        st.img.alpha_composite(material(m, [(0, tuple(int(c * 0.5) for c in col)), (128, col),
                                             (255, tuple(min(255, int(c * 1.6)) for c in col))], sh))
        sun_rim(st, mul(m, radial(st, SUN_X, y, 200, 30, 60)), 0.35 - 0.1 * k, soft=0.5)


def hill_layer(st, fn, base, seed, haze, grass_k=1.0):
    """A row of rolling grass hills: wind streaks through the grass, its crest lit by the afterglow."""
    W = st.W
    hm = st.poly(st.m(), curve(W, fn) + [(W + 8, 130), (-8, 130)])
    knolls = blur(st.noise(24, 3, sx(seed), octaves=3, amp=1.0), P(1.5))
    wind = st.noise(6, 30, sx(seed + 1), octaves=3, amp=1.0)
    patches = facets(st, sx(seed + 2), 30, 5, levels=5)
    sh = shade(st, hm, base=base, bev=2.0, bev_k=0.4, light=LIGHT, top=12, bottom=-30, y0=66, y1=110,
               terms=[(bevel(knolls, P(3.0), 1.6, light=LIGHT), 0.8), (wind, 0.5 * grass_k), (patches, 0.25),
                      st.grain(sx(seed + 3), 8)])
    put(st, hm, HILL, sh, shadow=(0, -1, 2, 0.4))
    # Pale wind streaks where the grass lies over.
    streak = mul(wind.point(lambda v: int(clamp((v - 150) * 4, 0, 255))), hm)
    st.img = add_light(st.img, blur(streak, P(0.6)), (60, 50, 36), 0.25 * grass_k)
    st.img.alpha_composite(tinted(hm, (64, 46, 74), haze))
    lit = st.noise(60, 2, sx(seed + 4), 2, 1.0).point(lambda v: int(clamp((v - 100) * 4, 0, 255)))
    sun_rim(st, hm, 0.28, soft=0.6, gate=lit)
    return hm


def rock_out(st, rnd, fn, n, x0, x1, seed, k=1.0):
    """Grey rock breaking through the turf along a hill row."""
    W = st.W
    rk_h, rk_t = st.m(), st.m(128)
    for _ in range(n):
        cx = rnd.uniform(x0, x1)
        if not 14 < cx % W < W - 14:
            continue
        cy = fn(cx) + rnd.uniform(2, 6) * k
        w = rnd.uniform(4, 9) * k
        outline = [(cx - w, cy + 2 * k), (cx - w * 0.5, cy - 1.5 * k), (cx + w * 0.2, cy - 2.4 * k),
                   (cx + w * 0.8, cy - 0.5 * k), (cx + w, cy + 2 * k)]
        chunks(st, outline, rnd, int(26 * k), 0.8 * k, 2.0 * k, rk_h, rk_t, 0.6)
    rkm = rk_h.point(lambda v: 255 if v else 0)
    put(st, rkm, ROCK, shade(st, rkm, base=96, bev=0, light=LIGHT,
                             terms=[(bevel(rk_h, P(0.6), 1.0, light=LIGHT), 0.8), (rk_t, 0.4)]),
        shadow=(0.8, 0.6, 0.8, 0.5))
    st.img.alpha_composite(tinted(rkm, (54, 40, 64), 0.2 / k))
    sun_rim(st, rkm, 0.12)
    return rkm


def paint_stromgarde(st, fn):
    """Stromgarde far off: a ruined city of tall slender towers and broken curtain walls on its hill, dark against
    the dusk, its upper edges caught by the afterglow, a few Syndicate lights."""
    x = STROM_X
    rnd = random.Random(sx(30))
    gy = fn(x) + 1
    walls, roofs, win = st.m(), st.m(), st.m()
    # The curtain: low walls in broken runs over the hill's shoulders.
    for (a, b, h) in ((x - 70, x - 44, 6), (x - 40, x - 12, 8), (x + 14, x + 46, 7), (x + 52, x + 78, 5)):
        pts = [(a, fn(a) + 2)]
        xx = a
        while xx < b:
            top = fn(xx) - h + rnd.uniform(-1.0, 0.4)
            pts += [(xx, top), (xx + 1.6, top)]
            xx += 3.2
        pts += [(b, fn(b) - h * 0.4), (b, fn(b) + 2)]
        st.poly(walls, pts)
    # Towers: the keep's tall shaft with its top broken off, slender round towers, a spire still standing.
    for (tx, w, h, broken, spire) in ((x, 10, 46, True, False), (x - 26, 6, 32, False, True),
                                      (x + 24, 7, 36, True, False), (x - 50, 5, 22, False, True),
                                      (x + 52, 5, 24, True, False), (x + 10, 4, 28, False, True)):
        b = fn(tx) + 2
        top = b - h
        if broken:
            st.poly(walls, [(tx - w / 2, b), (tx - w / 2, top + 2), (tx - w / 4, top - 1), (tx, top + 3),
                            (tx + w / 4, top + 1), (tx + w / 2, top + 5), (tx + w / 2, b)])
        else:
            st.rect(walls, tx - w / 2, top, tx + w / 2, b)
            st.rect(walls, tx - w / 2 - 0.8, top - 1.5, tx + w / 2 + 0.8, top + 0.5)
        if spire:
            st.poly(roofs, [(tx - w / 2 - 1, top - 1.2), (tx, top - h * 0.45), (tx + w / 2 + 1, top - 1.2)])
        for k in range(3):
            if rnd.random() < 0.45:
                wy = top + 4 + k * 7
                st.rect(win, tx - 0.5, wy, tx + 0.5, wy + 1.8)
    allm = ImageChops.lighter(walls, roofs)
    sh = shade(st, allm, base=104, bev=0.8, bev_k=1.0, light=LIGHT, top=10, bottom=-18, y0=gy - 60, y1=gy,
               terms=[(st.noise(200, 40, sx(31), 1, 0.6), 0.4)])
    put(st, allm, WALLSTONE, sh)
    st.img.alpha_composite(tinted(allm, (60, 44, 72), 0.42))
    sun_rim(st, allm, 0.3, soft=0.25)
    st.img = add_light(st.img, win, CANDLE, 0.6)
    st.img = add_light(st.img, blur(win, P(1.4)), FIRE, 0.35)


def paint_wall(st, fn):
    """Thoradin's Wall along the ridge: a thick crenellated wall in broken runs following the crest, buttressed,
    and its roofless gate tower with a dark arch; grass on the broken tops; lit from the left by the afterglow."""
    W = st.W
    rnd = random.Random(sx(40))
    wall, merl, dark, tower, course, cracks = (st.m() for _ in range(6))
    runs = ((-70, 62), (70, 150), (158, 226), (236, GATE_X - 9), (GATE_X + 9, 372), (380, 430))
    for (a, b) in runs:
        top_pts, xx = [], a
        while xx <= b:
            top_pts.append((xx, fn(xx) - 9))
            xx += 2
        # Ends crumble down in steps.
        top_pts[0] = (a, fn(a) - 3)
        top_pts[-1] = (b, fn(b) - 2.5)
        st.poly(wall, top_pts + [(b, fn(b) + 3), (a, fn(a) + 3)])
        xx = a + 3
        while xx < b - 3:
            if rnd.random() > 0.18:
                y = fn(xx) - 9
                st.rect(merl, xx - 1.3, y - 2.8 + rnd.uniform(0, 0.8), xx + 1.3, y + 0.4)
            xx += 4.4
        st.line(course, [(a + 1, fn(a) - 6.6), (b - 1, fn(b) - 6.6)], 0.5)
        for _ in range(int((b - a) / 14)):
            cx = rnd.uniform(a + 4, b - 4)
            st.line(cracks, [(cx, fn(cx) - 8), (cx + rnd.uniform(-1.5, 1.5), fn(cx) - 4),
                             (cx + rnd.uniform(-2, 2), fn(cx) + 1)], 0.35)
        # Buttresses every so often.
        xx = a + rnd.uniform(8, 16)
        while xx < b - 6:
            st.poly(wall, [(xx - 1.6, fn(xx) - 7), (xx + 1.6, fn(xx) - 7), (xx + 3.0, fn(xx) + 3),
                           (xx - 3.0, fn(xx) + 3)])
            st.poly(cracks, [(xx + 1.6, fn(xx) - 6), (xx + 6, fn(xx) - 3), (xx + 6, fn(xx) + 3), (xx + 3, fn(xx) + 3)])
            xx += rnd.uniform(18, 28)
    # The gate tower: square, its top broken, an arch through it, slits.
    g = fn(GATE_X)
    st.poly(tower, [(GATE_X - 10, g + 3), (GATE_X - 10, g - 27), (GATE_X - 7.5, g - 27), (GATE_X - 7.5, g - 29.5),
                    (GATE_X - 5, g - 29.5), (GATE_X - 5, g - 26), (GATE_X - 1, g - 23), (GATE_X + 2, g - 25),
                    (GATE_X + 5, g - 20), (GATE_X + 8, g - 21.5), (GATE_X + 10, g - 18), (GATE_X + 10, g + 3)])
    st.rect(dark, GATE_X - 3.2, g - 9, GATE_X + 3.2, g + 3)
    st.ellipse(dark, GATE_X, g - 9, 3.2, 3.2)
    for (lx, ly) in ((GATE_X - 5.5, g - 21), (GATE_X + 5, g - 15), (GATE_X - 5.5, g - 14)):
        st.rect(dark, lx - 0.4, ly, lx + 0.4, ly + 2.8)
    allm = ImageChops.lighter(ImageChops.lighter(wall, merl), tower)
    blocks = st.noise(300, 40, sx(41), octaves=1, amp=0.5)
    face = hprof(st, [(GATE_X - 10, GATE_X + 10, lambda u: 128 + 20 - 40 * u)])
    sh = shade(st, allm, base=106, bev=0.9, bev_k=1.2, light=LIGHT, top=12, bottom=-16, y0=g - 30, y1=g + 4,
               terms=[(blocks, 0.5), (face, 0.8), (st.noise(60, 6, sx(42), 2, 1.0), 0.3), st.grain(sx(43), 8)])
    put(st, allm, WALLSTONE, sh, outline=0.35, outline_col=(5, 4, 7), outline_a=0.6)
    lines = st.m()
    for k in range(40):
        st.line(lines, [(-8, 50 + k * 1.8), (W + 8, 50 + k * 1.8)], 0.25)
    st.img.alpha_composite(tinted(mul(lines, allm), (10, 8, 12), 0.3))
    st.img.alpha_composite(tinted(dark, (6, 5, 8), 0.9))
    st.img.alpha_composite(tinted(mul(blur(cracks, P(0.3)), allm), (8, 6, 10), 0.5))
    st.img.alpha_composite(tinted(mul(course, allm), (8, 6, 10), 0.6))
    st.img = add_light(st.img, mul(blur(offset(course, 0, P(-0.6)), P(0.2)), allm), (90, 70, 60), 0.25)
    grass = mul(blur(sub(allm, offset(allm, 0, P(1.6))), P(0.5)),
                st.noise(160, 20, sx(44), 2, 1.0).point(lambda v: int(clamp((v - 120) * 4, 0, 255))))
    st.img.alpha_composite(tinted(grass, (52, 54, 28), 0.7))
    st.img.alpha_composite(tinted(allm, (64, 46, 74), 0.16))
    sun_rim(st, allm, 0.42, soft=0.25)
    return allm


def far():
    st = Strip(1024, 128)
    W = st.W
    paint_sky(st)
    paint_ranges(st)

    HA = [(3.0, 2, 1.1), (2.2, 5, 0.2), (0.8, 13, 2.4)]
    HB = [(2.6, 3, 2.0), (1.6, 6, 0.9), (0.6, 15, 1.4)]
    HC = [(2.0, 2, 0.4), (1.4, 7, 2.8), (0.5, 17, 0.9)]

    def ya(x):
        d = wrapd(W, x, STROM_X)
        return 74 + wave(W, x, HA) - 11 * math.exp(-(d / 70.0) ** 2)

    def yb(x):
        d = wrapd(W, x, GATE_X)
        return 84 + wave(W, x, HB) - 5 * math.exp(-(d / 60.0) ** 2) - 4 * math.exp(-((x % W - 120) / 90.0) ** 2)

    def yc(x):
        return 97 + wave(W, x, HC)

    hill_layer(st, ya, 96, 50, 0.42, grass_k=0.6)
    paint_stromgarde(st, ya)
    st.img.alpha_composite(tinted(wisps(st, sx(51), 70, 86, cells=6, k=2.2, cut=122), (90, 66, 90), 0.22))
    hb = hill_layer(st, yb, 104, 60, 0.2)
    rock_out(st, random.Random(sx(61)), yb, 14, 420, 1000, 62, 0.8)
    paint_wall(st, yb)
    # Lone wind-bent trees on the near hills.
    tm, tt = st.m(), st.m()
    rnd = random.Random(sx(70))
    for (x, fn, h, r) in ((470, yb, 17, 6), (856, yb, 15, 5.5), (930, yb, 11, 4), (60, yc, 26, 8.5),
                          (590, yc, 28, 9), (990, yc, 22, 7.5)):
        bent_tree(st, tt, tm, None, rnd, x, fn(x) + 2, h, r)
    put(st, tt, TIMBER, shade(st, tt, base=100, bev=0.4, bev_k=1.0, light=LIGHT))
    put(st, tm, TREE, shade(st, tm, base=110, bev=1.0, bev_k=1.0, light=LIGHT,
                            terms=[(st.noise(200, 30, sx(71), 2, 1.0), 0.6), st.grain(sx(72), 12)]),
        outline=0.3, outline_col=(2, 3, 3), outline_a=0.5)
    sun_rim(st, tm, 0.22)
    hill_layer(st, yc, 100, 80, 0.06)
    rock_out(st, random.Random(sx(81)), yc, 10, 0, W, 82, 1.1)
    # A dusk shade over the top of the sky.
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(22), lambda u: 255 * (1 - u) ** 1.5), (8, 6, 16), 0.4))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Arathi: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
CIRCLE_X, CIRCLE_Y = 160, 102   # the Circle of Binding's centre (between slots 67 and 200, plus a little)
CIRCLE_RX, CIRCLE_RY = 74, 4.5
TROLL_FIRE = (352, BASE - 2)
OGRE_FIRE = (752, BASE - 2)
MINE_X = 512
RUNE = (120, 190, 200)          # the circle's old runes


def megalith(st, m, rnd, x, base, w, h, lean=0.0, broken=False):
    """A standing stone: a rough slab tapering a little, its top rounded or chipped off, leaning a touch."""
    top = base - h
    pts = [(x - w / 2, base + 1), (x - w * 0.46, top + h * 0.5), (x - w * 0.42, top + w * 0.3)]
    if broken:
        pts += [(x - w * 0.2, top + rnd.uniform(0, 2)), (x + w * 0.05, top + h * 0.12),
                (x + w * 0.3, top + h * 0.2 + rnd.uniform(-1, 1))]
    else:
        pts += [(x - w * 0.28, top + 0.6), (x - w * 0.05, top - 0.4), (x + w * 0.22, top + 0.3),
                (x + w * 0.4, top + w * 0.25)]
    pts += [(x + w * 0.45, top + h * 0.45), (x + w / 2, base + 1)]
    pts = [(px + rnd.uniform(-0.3, 0.3), py) for px, py in pts]
    st.poly(m, rot(pts, x, base, lean))


def paint_circle(st):
    """The Circle of Binding: a low mound, a ring of standing stones and trilithons round a flat altar; the far
    side smaller and hazed into the dusk, a front stone fallen, faint runes glowing on the altar."""
    rnd = random.Random(sx(110))
    cx, cy = CIRCLE_X, CIRCLE_Y
    mound = st.m()
    pts = [(cx - 104, BASE + 1)]
    for k in range(1, 24):
        u = k / 24
        pts.append((cx - 104 + 208 * u, BASE - 5.5 * math.sin(math.pi * u) ** 0.6))
    st.poly(mound, pts + [(cx + 104, BASE + 1)])
    mt = st.noise(60, 6, sx(111), 2, 1.0)
    put(st, mound, GRASS, shade(st, mound, base=104, bev=2.0, bev_k=0.5, light=LIGHT, top=10, bottom=-10,
                                y0=BASE - 6, y1=BASE, terms=[(mt, 0.6), st.grain(sx(112), 10)]))
    back, front, lint_b, lint_f, fallen = (st.m() for _ in range(5))
    # (angle in degrees, w, h, lean, broken, lintel to the next stone)
    ring = [(192, 8, 26, 0.04, False, False), (222, 9, 31, -0.02, False, True), (246, 9, 31, 0.03, False, False),
            (275, 10, 35, 0.0, False, True), (300, 10, 35, 0.0, False, False), (325, 9, 28, -0.05, True, False),
            (350, 8, 25, 0.06, False, False),
            (18, 10, 30, -0.04, False, False), (155, 11, 32, 0.05, False, False), (122, 12, 22, -0.03, True, False)]
    tops = {}
    for i, (ang, w, h, lean, broken, lint) in enumerate(ring):
        a = math.radians(ang)
        x = cx + CIRCLE_RX * math.cos(a)
        y = cy + CIRCLE_RY * math.sin(a)
        far_side = math.sin(a) < 0
        k = 1.12 if far_side else 1.3
        megalith(st, back if far_side else front, rnd, x, y, w * k, h * k, lean, broken)
        tops[i] = (x, y - h * k, w * k)
    # Lintels over the two trilithons at the back.
    for i in (1, 3):
        (xa, ya, wa), (xb, yb, wb) = tops[i], tops[i + 1]
        st.poly(lint_b, [(xa - wa * 0.55, ya - 0.2), (xb + wb * 0.55, yb - 0.6), (xb + wb * 0.5, yb - 5.2),
                         (xa - wa * 0.5, ya - 4.8)])
    # A fallen stone lying in front, half sunk in the turf.
    st.poly(fallen, rot([(cx + 12, BASE + 1), (cx + 14, BASE - 6), (cx + 38, BASE - 6.6), (cx + 41, BASE - 2),
                         (cx + 39, BASE + 1)], cx + 26, BASE, -0.03))
    # The altar.
    altar = st.m()
    st.poly(altar, [(cx - 13, cy + 1), (cx - 12, cy - 5), (cx + 12, cy - 5.6), (cx + 13.5, cy + 1)])
    st.poly(altar, [(cx - 14.5, cy - 4.4), (cx + 14.5, cy - 5.2), (cx + 13.5, cy - 7.2), (cx - 13.5, cy - 6.6)])
    tex = st.noise(160, 30, sx(113), octaves=2, amp=1.0)
    crk = st.noise(int(st.W * 0.4), 3, sx(114), octaves=2, amp=1.0)
    for m, base_tone, haze in ((ImageChops.lighter(back, lint_b), 108, 0.3), (altar, 116, 0.08),
                               (ImageChops.lighter(front, fallen), 112, 0.0)):
        sh = shade(st, m, base=base_tone, bev=1.4, bev_k=1.1, light=LIGHT, top=14, bottom=-20, y0=60, y1=BASE,
                   terms=[(tex, 0.5), (bevel(tex, P(0.6), 1.2, light=LIGHT), 0.5),
                          (bevel(crk, P(0.5), 1.4, light=(-1, 0)), 0.4), st.grain(sx(115), 10)])
        put(st, m, MEGALITH, sh, outline=0.4, outline_col=(5, 5, 7), outline_a=0.7, shadow=(1.6, 1.0, 1.6, 0.55))
        lich = mul(m, st.noise(140, 30, sx(116), 2, 1.0).point(lambda v: int(clamp((v - 138) * 5, 0, 255))))
        st.img.alpha_composite(tinted(lich, LICHEN, 0.5))
        if haze:
            st.img.alpha_composite(tinted(m, (70, 54, 84), haze))
        sun_rim(st, m, 0.36, soft=0.3)
    # Runes on the altar's face and on the tallest stones, faintly lit.
    runes = st.m()
    rr = random.Random(sx(117))
    for (rx, ry, n) in ((cx - 9, cy - 3.2, 7), (tops[3][0] - 1.5, tops[3][1] + 8, 3),
                        (tops[4][0] - 1.5, tops[4][1] + 8, 3)):
        for j in range(n):
            if n == 3:
                gx, gy = rx + rr.uniform(-0.5, 0.5), ry + j * 4.4
            else:
                gx, gy = rx + j * 3, ry
            st.line(runes, [(gx, gy - 1.2), (gx + rr.uniform(-0.8, 0.8), gy + 1.2)], 0.4)
            st.line(runes, [(gx - 0.8, gy + rr.uniform(-0.6, 0.6)), (gx + 0.8, gy + rr.uniform(-0.6, 0.6))], 0.35)
    st.img = add_light(st.img, runes, RUNE, 0.5)
    st.img = add_light(st.img, blur(runes, P(1.4)), RUNE, 0.35)
    return ImageChops.lighter(ImageChops.lighter(front, back), altar), runes


def totem(st, tm, rnd, x, base, h):
    """A Witherbark totem: a carved pole of stacked tusked masks with painted bands, a crossbar of feathers and a
    skull on top. Fills tm's wood, mask, paint, tusk and feather layers."""
    w = 5.2
    st.poly(tm["wood"], [(x - w / 2, base + 1), (x + w / 2, base + 1), (x + w * 0.42, base - h),
                         (x - w * 0.42, base - h)])
    y = base - h + 4
    k = 0
    while y < base - 8:
        mh = 9
        # A mask: a wider carved head with a brow, a long nose, a gaping mouth and tusks curling up.
        st.poly(tm["mask"], [(x - w * 0.8, y), (x + w * 0.8, y), (x + w * 0.9, y + mh * 0.6), (x + w * 0.5, y + mh),
                             (x - w * 0.5, y + mh), (x - w * 0.9, y + mh * 0.6)])
        st.rect(tm["dark"], x - w * 0.55, y + 2.2, x - w * 0.15, y + 3.4)
        st.rect(tm["dark"], x + w * 0.15, y + 2.2, x + w * 0.55, y + 3.4)
        st.rect(tm["dark"], x - w * 0.35, y + mh * 0.66, x + w * 0.35, y + mh * 0.82)
        for sgn in (-1, 1):
            st.line(tm["tusk"], [(x + sgn * w * 0.4, y + mh * 0.78), (x + sgn * w * 0.95, y + mh * 0.72),
                                 (x + sgn * w * 1.15, y + mh * 0.4)], 0.8)
        st.rect(tm["red" if k % 2 == 0 else "teal"], x - w * 0.8, y - 1.4, x + w * 0.8, y)
        y += mh + 2.6
        k += 1
    top = base - h
    st.rect(tm["wood"], x - 9, top + 1, x + 9, top + 2.8)
    for fx in (x - 8, x - 5, x + 5, x + 8):
        st.poly(tm["feather"], [(fx - 0.8, top + 2.8), (fx + 0.8, top + 2.8), (fx + 0.4, top + 9 + rnd.uniform(0, 3)),
                                (fx - 0.2, top + 10 + rnd.uniform(0, 3))])
    st.ellipse(tm["bone"], x, top - 2.4, 2.6, 2.8)
    st.rect(tm["bone"], x - 1.6, top - 0.6, x + 1.6, top + 1.2)
    st.ellipse(tm["dark"], x - 1.0, top - 2.6, 0.6, 0.7)
    st.ellipse(tm["dark"], x + 1.0, top - 2.6, 0.6, 0.7)


def paint_troll_camp(st):
    """The Witherbark camp: two totems, skulls on stakes, a hide tent on crossed poles and the campfire's logs."""
    rnd = random.Random(sx(120))
    tm = {k: st.m() for k in ("wood", "mask", "dark", "tusk", "red", "teal", "feather", "bone", "hide", "logs",
                              "flap")}
    totem(st, tm, rnd, 300, BASE, 44)
    totem(st, tm, rnd, 392, BASE, 31)
    for (x, h) in ((320, 20), (374, 17)):
        st.line(tm["wood"], [(x, BASE + 1), (x + 0.5, BASE - h)], 0.9)
        st.ellipse(tm["bone"], x + 0.5, BASE - h - 2, 2.4, 2.6)
        st.rect(tm["bone"], x - 1, BASE - h - 0.6, x + 2, BASE - h + 0.8)
        st.ellipse(tm["dark"], x - 0.4, BASE - h - 2.2, 0.55, 0.65)
        st.ellipse(tm["dark"], x + 1.4, BASE - h - 2.2, 0.55, 0.65)
    # A hide tent on crossed poles behind the fire, its flap open.
    st.line(tm["wood"], [(336, BASE + 1), (356, BASE - 30)], 1.0)
    st.line(tm["wood"], [(370, BASE + 1), (348, BASE - 30)], 1.0)
    st.poly(tm["hide"], [(332, BASE + 1), (340, BASE - 10), (352, BASE - 25), (364, BASE - 10), (373, BASE + 1)])
    st.poly(tm["hide"], [(347, BASE + 1), (352, BASE - 14), (357, BASE + 1)], fill=0)
    st.poly(tm["flap"], [(352, BASE - 14), (357, BASE + 1), (362, BASE + 1)])
    fx, fy = TROLL_FIRE
    for (a, b) in (((fx - 7, fy + 2), (fx + 6, fy - 1)), ((fx - 6, fy - 1), (fx + 7, fy + 2.4)),
                   ((fx - 2, fy + 2.8), (fx + 3, fy - 2.6))):
        st.line(tm["logs"], [a, b], 1.4)
    stones = st.m()
    for k in range(9):
        st.ellipse(stones, fx - 9 + k * 2.2, fy + 2.4 + 0.6 * math.sin(k), 1.3, 0.9)
    wood_v = streaks(st, sx(121), vertical=True, density=2.0)
    put(st, tm["hide"], HIDE, shade(st, tm["hide"], base=104, bev=1.2, bev_k=1.0, light=LIGHT, top=10, bottom=-20,
                                    y0=BASE - 22, y1=BASE, terms=[(st.noise(80, 10, sx(122), 2, 1.0), 0.6),
                                                                  st.grain(sx(123), 12)]), outline=0.4)
    st.img.alpha_composite(tinted(mul(tm["hide"], profile_v(st.size, P(BASE - 20), P(BASE), lambda u: 255 * u)),
                                  (6, 4, 3), 0.4))
    seams = st.m()
    for k in range(4):
        st.line(seams, [(352, BASE - 24), (334 + k * 3.4, BASE + 1)], 0.4)
        st.line(seams, [(352, BASE - 24), (371 - k * 3.4, BASE + 1)], 0.4)
    st.img.alpha_composite(tinted(mul(seams, tm["hide"]), (12, 8, 5), 0.5))
    door = st.poly(st.m(), [(347, BASE + 1), (352, BASE - 14), (357, BASE + 1)])
    st.img.alpha_composite(tinted(door, (5, 3, 2), 0.92))
    put(st, tm["flap"], HIDE, shade(st, tm["flap"], base=120, bev=0.6, bev_k=1.0, light=LIGHT), outline=0.3)
    put(st, tm["wood"], TOTEM, shade(st, tm["wood"], base=108, bev=0.8, bev_k=1.2, light=LIGHT,
                                     terms=[(wood_v, 0.6), st.grain(sx(124), 10)]), outline=0.4)
    put(st, tm["mask"], TOTEM, shade(st, tm["mask"], base=126, bev=1.2, bev_k=1.4, light=LIGHT,
                                     terms=[(wood_v, 0.4)]), outline=0.4, outline_col=(4, 3, 2), outline_a=0.8)
    put(st, tm["red"], PAINT_RED, shade(st, tm["red"], base=118, bev=0.4, bev_k=1.0))
    put(st, tm["teal"], PAINT_TEAL, shade(st, tm["teal"], base=118, bev=0.4, bev_k=1.0))
    put(st, tm["feather"], FEATHER, shade(st, tm["feather"], base=120, bev=0.3, bev_k=1.0), outline=0.2)
    put(st, ImageChops.lighter(tm["tusk"], tm["bone"]), BONE,
        shade(st, ImageChops.lighter(tm["tusk"], tm["bone"]), base=130, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(tm["dark"], (4, 2, 2), 0.92))
    put(st, stones, ROCK, shade(st, stones, base=110, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.3)
    put(st, tm["logs"], TIMBER, shade(st, tm["logs"], base=100, bev=0.6, bev_k=1.2), outline=0.3)
    return ImageChops.lighter(ImageChops.lighter(tm["wood"], tm["mask"]), tm["hide"])


def paint_mine(st):
    """The Drywhisker kobolds' mine: a rock bank with a low timbered mouth, candles stuck on the rocks, a cart."""
    rnd = random.Random(sx(130))
    x = MINE_X
    bank = jagged(rnd, [(x - 54, BASE + 1), (x - 44, BASE - 10), (x - 30, BASE - 22), (x - 12, BASE - 28),
                        (x + 8, BASE - 27), (x + 26, BASE - 20), (x + 42, BASE - 9), (x + 52, BASE + 1)],
                  rounds=3, amp=1.5)
    bm = st.poly(st.m(), bank)
    hgt, tone = st.m(), st.m(128)
    chunks(st, bank, rnd, 260, 1.4, 4.0, hgt, tone, 0.6)
    sh = shade(st, bm, base=104, bev=2.0, bev_k=0.9, light=LIGHT, top=10, bottom=-26, y0=BASE - 28, y1=BASE,
               terms=[(bevel(blur(hgt, P(0.35)), P(0.9), 1.5, light=LIGHT), 1.0), (tone, 0.5), st.grain(sx(131), 10)])
    put(st, bm, ROCK, sh, shadow=(1.5, -1, 2, 0.5))
    cap = mul(blur(sub(bm, offset(bm, 0, P(4))), P(1.0)),
              st.noise(90, 10, sx(132), 2, 1.0).point(lambda v: int(clamp((v - 100) * 3, 0, 255))))
    st.img.alpha_composite(tinted(mul(cap, bm), (48, 50, 26), 0.7))
    sun_rim(st, bm, 0.3)
    mm = {k: st.m() for k in ("frame", "dark", "cart", "ore", "candle")}
    st.rect(mm["dark"], x - 9, BASE - 17, x + 9, BASE + 1)
    st.rect(mm["frame"], x - 11, BASE - 18, x - 8, BASE + 1)
    st.rect(mm["frame"], x + 8, BASE - 18, x + 11, BASE + 1)
    st.rect(mm["frame"], x - 13, BASE - 20.5, x + 13, BASE - 17.5)
    # The cart on its rails out of the mouth.
    st.poly(mm["cart"], [(x + 18, BASE - 10), (x + 32, BASE - 10), (x + 31, BASE - 3), (x + 19, BASE - 3)])
    st.ellipse(mm["cart"], x + 21.5, BASE - 2, 1.8, 1.8)
    st.ellipse(mm["cart"], x + 28.5, BASE - 2, 1.8, 1.8)
    st.line(mm["cart"], [(x - 8, BASE), (x + 46, BASE)], 0.5)
    for k in range(6):
        st.ellipse(mm["ore"], x + 20 + k * 2.1, BASE - 10.5 - (k % 2) * 0.8, 1.5, 1.4)
    cands = ((x - 26, BASE - 16), (x - 18, BASE - 22), (x + 16, BASE - 22), (x + 25, BASE - 15), (x - 13, BASE - 19.5))
    for (cx_, cy_) in cands:
        st.rect(mm["candle"], cx_ - 0.6, cy_, cx_ + 0.6, cy_ + 2.4)
    st.img.alpha_composite(tinted(mm["dark"], (4, 3, 3), 0.95))
    put(st, mm["frame"], TIMBER, shade(st, mm["frame"], base=112, bev=0.6, bev_k=1.2, light=LIGHT,
                                       terms=[(streaks(st, sx(133), True, 2.0), 0.6)]), outline=0.4)
    put(st, mm["cart"], IRONC, shade(st, mm["cart"], base=112, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.3)
    put(st, mm["ore"], ROCK, shade(st, mm["ore"], base=120, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.2)
    put(st, mm["candle"], BONE, shade(st, mm["candle"], base=150, bev=0.3))
    return bm, [(cx_, cy_ - 0.8) for cx_, cy_ in cands]


def paint_ogre_camp(st):
    """The Boulderfist camp: a big hide tent on poles hung with tusks, a sharpened-log palisade, a cauldron on a fire,
    bones on the ground."""
    rnd = random.Random(sx(140))
    om = {k: st.m() for k in ("tent", "poles", "door", "pal", "tusk", "pot", "logs", "bones", "seams")}
    tx, tw, th = 676, 30, 40
    st.poly(om["tent"], [(tx - tw, BASE + 1), (tx - tw * 0.8, BASE - th * 0.3), (tx - tw * 0.35, BASE - th * 0.82),
                         (tx, BASE - th), (tx + tw * 0.35, BASE - th * 0.82), (tx + tw * 0.8, BASE - th * 0.3),
                         (tx + tw, BASE + 1)])
    for (dx, ln) in ((-5, 11), (-1, 13), (4, 10)):
        st.line(om["poles"], [(tx + dx * 0.6, BASE - th + 3), (tx + dx, BASE - th - ln)], 1.2)
    for k in range(-3, 4):
        st.line(om["seams"], [(tx + k * 3, BASE - th + 2), (tx + k * tw / 3.2, BASE + 1)], 0.5)
    st.line(om["seams"], [(tx - tw * 0.78, BASE - th * 0.3), (tx + tw * 0.78, BASE - th * 0.3)], 0.6)
    st.poly(om["door"], [(tx - 8, BASE + 1), (tx - 4, BASE - 16), (tx + 4, BASE - 16), (tx + 8, BASE + 1)])
    for k, a in enumerate((-0.9, -0.45, 0.45, 0.9)):
        bx, by = tx + math.sin(a) * tw * 0.6, BASE - th * 0.55 + abs(a) * 6
        d = 1 if a > 0 else -1
        st.line(om["tusk"], [(bx, by), (bx + 1.6 * d, by + 3), (bx + 0.6 * d, by + 7)], 1.0)
    # The palisade: sharpened logs, some leaning.
    x = 716
    while x < 772:
        h = rnd.uniform(20, 27)
        lean = rnd.uniform(-0.08, 0.08)
        w = rnd.uniform(4.2, 5.4)
        st.poly(om["pal"], rot([(x - w / 2, BASE + 1), (x - w / 2, BASE - h + 4), (x, BASE - h),
                                (x + w / 2, BASE - h + 4), (x + w / 2, BASE + 1)], x, BASE, lean))
        x += w + rnd.uniform(-0.4, 0.4)
    st.rect(om["logs"], 716, BASE - 14, 772, BASE - 12.4)
    fx, fy = OGRE_FIRE
    st.poly(om["pot"], [(fx - 8, fy - 12), (fx + 8, fy - 12), (fx + 7, fy - 5), (fx + 4, fy - 2.5), (fx - 4, fy - 2.5),
                        (fx - 7, fy - 5)])
    st.rect(om["pot"], fx - 9, fy - 13, fx + 9, fy - 11.4)
    for (a, b) in (((fx - 7, fy + 2), (fx + 6, fy - 1)), ((fx - 6, fy - 1), (fx + 7, fy + 2.4))):
        st.line(om["logs"], [a, b], 1.4)
    for k in range(5):
        bx = 712 + k * 7 + rnd.uniform(-2, 2)
        st.line(om["bones"], [(bx, BASE + 0.5), (bx + 4, BASE - 0.5)], 0.7)
        st.ellipse(om["bones"], bx, BASE + 0.5, 0.8, 0.8)
        st.ellipse(om["bones"], bx + 4, BASE - 0.5, 0.8, 0.8)
    wood_v = streaks(st, sx(141), vertical=True, density=2.0)
    put(st, om["poles"], TIMBER, shade(st, om["poles"], base=104, bev=0.4, bev_k=1.2), outline=0.3)
    put(st, om["tent"], HIDE, shade(st, om["tent"], base=100, bev=2.4, bev_k=1.0, light=LIGHT, top=10, bottom=-20,
                                    y0=BASE - th, y1=BASE, terms=[(st.noise(60, 12, sx(142), 2, 1.0), 0.6),
                                                                  st.grain(sx(143), 12)]),
        outline=0.5, outline_col=(4, 3, 2), outline_a=0.7, shadow=(2, 1, 2.5, 0.6))
    st.img.alpha_composite(tinted(mul(om["seams"], om["tent"]), (14, 9, 6), 0.6))
    st.img.alpha_composite(tinted(om["door"], (5, 3, 2), 0.92))
    put(st, om["pal"], TIMBER, shade(st, om["pal"], base=110, bev=0.8, bev_k=1.2, light=LIGHT,
                                     terms=[(wood_v, 0.7), st.grain(sx(144), 10)]), outline=0.4,
        outline_col=(3, 2, 2), outline_a=0.8)
    put(st, om["logs"], TIMBER, shade(st, om["logs"], base=96, bev=0.5, bev_k=1.2), outline=0.3)
    put(st, om["pot"], IRONC, shade(st, om["pot"], base=110, bev=1.4, bev_k=1.0, light=LIGHT), outline=0.4)
    put(st, ImageChops.lighter(om["tusk"], om["bones"]), BONE,
        shade(st, ImageChops.lighter(om["tusk"], om["bones"]), base=128, bev=0.5, bev_k=1.2, light=LIGHT), outline=0.3)
    return ImageChops.lighter(om["tent"], om["pal"])


def paint_ruin(st):
    """A broken stone farmhouse: its gable end standing with an empty window, the side walls fallen to stumps."""
    rnd = random.Random(sx(150))
    m, dark = st.m(), st.m()
    x0, x1 = 846, 904
    st.poly(m, [(x0, BASE + 1), (x0, BASE - 26), (x0 + 6, BASE - 30), (x0 + 14, BASE - 38), (x0 + 16, BASE - 36),
                (x0 + 20, BASE - 32), (x0 + 22, BASE - 24), (x0 + 24, BASE - 25), (x0 + 26, BASE - 14),
                (x0 + 34, BASE - 12), (x0 + 40, BASE - 15), (x0 + 46, BASE - 8), (x1, BASE - 10), (x1, BASE + 1)])
    st.rect(dark, x0 + 9, BASE - 24, x0 + 14, BASE - 16)
    st.rect(dark, x0 + 31, BASE - 9, x0 + 37, BASE + 1)
    rub = st.m()
    for _ in range(30):
        bx, by = rnd.uniform(x0 - 6, x1 + 8), BASE - rnd.uniform(-0.5, 2.5)
        r = rnd.uniform(0.8, 2.0)
        st.poly(rub, rot([(bx - r * 1.3, by + r * 0.6), (bx - r, by - r * 0.6), (bx + r, by - r * 0.7),
                          (bx + r * 1.3, by + r * 0.6)], bx, by, rnd.uniform(-0.5, 0.5)))
    stone = ImageChops.lighter(m, rub)
    blocks = st.noise(260, 40, sx(151), octaves=1, amp=0.6)
    put(st, stone, WALLSTONE, shade(st, stone, base=110, bev=1.0, bev_k=1.2, light=LIGHT, top=10, bottom=-16,
                                    y0=BASE - 38, y1=BASE, terms=[(blocks, 0.6), st.grain(sx(152), 10)]),
        outline=0.4, outline_col=(5, 4, 6), outline_a=0.7)
    lines = st.m()
    for k in range(20):
        st.line(lines, [(x0 - 8, BASE - 38 + k * 2.2), (x1 + 8, BASE - 38 + k * 2.2)], 0.3)
    st.img.alpha_composite(tinted(mul(lines, m), (10, 8, 10), 0.4))
    st.img.alpha_composite(tinted(dark, (5, 4, 6), 0.92))
    ivy = mul(m, st.noise(120, 20, sx(153), 2, 1.0).point(lambda v: int(clamp((v - 132) * 5, 0, 255))))
    st.img.alpha_composite(tinted(ivy, (30, 38, 20), 0.6))
    sun_rim(st, stone, 0.3)
    return stone


def mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(100))

    # The ground: long wind-combed grass with a ragged top.
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.2)
    gb = wind_blades(st, st.m(), rnd, 700, 0, W, GROUND_Y - 1, GROUND_Y + 4, 3, 6, w=0.5, clear=3)
    gall = ImageChops.lighter(g, gb)
    gn = st.noise(70, 4, sx(102), octaves=3, amp=0.9)
    put(st, gall, GRASS, shade(st, gall, base=108, bev=1.4, bev_k=0.9, light=LIGHT, top=18, bottom=-34,
                               y0=GROUND_Y - 4, y1=128, terms=[(gn, 0.8), st.grain(sx(103), 9)]),
        shadow=(0, -1.5, 3, 0.5))

    # A big wind-bent thorn tree behind the ruin, and a smaller one by the mine.
    trunk, crown, ch = st.m(), st.m(), st.m()
    bent_tree(st, trunk, crown, ch, rnd, 946, BASE, 52, 15)
    bent_tree(st, trunk, crown, ch, rnd, 566, BASE, 34, 10)
    put(st, trunk, TIMBER, shade(st, trunk, base=110, bev=0.8, bev_k=1.2, light=LIGHT,
                                 terms=[(streaks(st, sx(104), True, 2.0), 0.6)]), outline=0.4, outline_col=(3, 2, 2))
    nt = st.noise(300, 50, sx(105), octaves=2, amp=1.0)
    put(st, crown, TREE, shade(st, crown, base=112, bev=2.0, bev_k=0.9, light=LIGHT, top=10, bottom=-16, y0=40, y1=100,
                               terms=[(bevel(blur(ch, P(0.6)), P(1.0), 1.5, light=LIGHT), 0.9),
                                      (bevel(nt, P(0.5), 1.2, light=LIGHT), 0.6), (nt, 0.4), st.grain(sx(106), 10)]),
        outline=0.5, outline_col=(2, 3, 3), outline_a=0.7, shadow=(2, 2.5, 3, 0.5))

    circle, runes = paint_circle(st)
    camp = paint_troll_camp(st)
    bank, candles = paint_mine(st)
    ogres = paint_ogre_camp(st)
    ruin = paint_ruin(st)

    # Grass in front of everything's feet, thistles here and there.
    fr = wind_blades(st, st.m(), rnd, 520, 0, W, GROUND_Y + 1, GROUND_Y + 5, 3, 8, w=0.55, clear=3)
    put(st, fr, GRASS, shade(st, fr, base=116, bev=0, terms=[(gn, 0.6), st.grain(sx(107), 16)]))
    th = st.m()
    for x in (40, 262, 428, 600, 806, 1000):
        for k in range(3):
            px = x + k * 3 + rnd.uniform(-1, 1)
            h = rnd.uniform(7, 11)
            st.line(th, [(px, BASE + 1), (px + 1.2, BASE - h)], 0.5)
            st.ellipse(th, px + 1.2, BASE - h - 1, 1.2, 1.4)
    put(st, th, THISTLE, shade(st, th, base=112, bev=0.4, bev_k=1.2, light=LIGHT), outline=0.2)

    # Contact shadows.
    solid = ImageChops.lighter(ImageChops.lighter(circle, camp), ImageChops.lighter(ogres, ruin))
    solid = ImageChops.lighter(solid, ImageChops.lighter(trunk, bank))
    foot = mul(solid, profile_v(st.size, P(BASE - 8), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.8), (0, 0, 0)))

    # Light: a violet dusk ambient, the afterglow's warm key from above, the fires' and candles' pools.
    pools = []
    for (fx, fy), k in ((TROLL_FIRE, 1.0), (OGRE_FIRE, 0.9)):
        pools.append((radial(st, fx, fy - 6, 34, 26, 16), FIRE, 0.8 * k))
        pools.append((radial(st, fx, fy - 3, 12, 8, 6), FIRE, 0.6 * k))
    for (cx_, cy_) in candles:
        pools.append((radial(st, cx_, cy_, 6, 5, 4), CANDLE, 0.4))
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (1 - u) ** 0.8)
    lt = light_rgb(st, (96, 82, 112), pools + [(key, (66, 46, 40), 0.6)])
    st.img = light_mult(st.img, lt)
    # The fires: flames, sparks and a warm haze; the candles' flames; the runes again over the light pass.
    fl = st.m()
    for (fx, fy), s in ((TROLL_FIRE, 1.0), (OGRE_FIRE, 0.8)):
        fr_ = random.Random(sx(108) + int(fx))
        for _ in range(7):
            x = fx + fr_.uniform(-4, 4) * s
            h = fr_.uniform(4, 9) * s * (1 - abs(x - fx) / 8)
            st.poly(fl, [(x - 1.6 * s, fy + 0.5), (x + 1.6 * s, fy + 0.5), (x + fr_.uniform(-1, 1), fy - h)])
    core = mul(fl, profile_v(st.size, P(BASE - 10), P(BASE), lambda u: 255 * u))
    st.img.alpha_composite(tinted(blur(fl, P(0.3)), (240, 100, 30), 0.9))
    st.img.alpha_composite(tinted(blur(core, P(0.5)), (255, 210, 130), 0.8))
    a = st.img.getchannel("A")
    for (fx, fy) in (TROLL_FIRE, OGRE_FIRE):
        st.img.alpha_composite(tinted(radial(st, fx, fy - 6, 10, 9, 7), FIRE, 0.16))
        st.img = add_light(st.img, mul(radial(st, fx, fy - 6, 22, 16, 10), a), FIRE, 0.18)
    sparks = st.m()
    sr = random.Random(sx(109))
    for (fx, fy) in (TROLL_FIRE, OGRE_FIRE):
        for _ in range(8):
            st.ellipse(sparks, fx + sr.uniform(-3, 9), fy - sr.uniform(10, 26), 0.35, 0.35)
    st.img = add_light(st.img, sparks, (255, 170, 80), 0.6)
    st.img.alpha_composite(tinted(sparks, (255, 170, 80), 0.6))
    for (cx_, cy_) in candles:
        st.img = add_light(st.img, radial(st, cx_, cy_ - 0.6, 0.6, 1.1, 0.4), (255, 230, 170), 1.0)
        st.img.alpha_composite(tinted(radial(st, cx_, cy_ - 0.6, 0.7, 1.2, 0.5), (255, 220, 150), 0.9))
    st.img = add_light(st.img, blur(runes, P(0.4)), RUNE, 0.3)
    # Dusk haze low over the grass.
    st.img.alpha_composite(tinted(wisps(st, sx(160), GROUND_Y - 14, GROUND_Y + 4, cells=5, k=2.0, cut=120),
                                  (90, 66, 90), 0.14))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Arathi: floor

ROAD_TOP = 25.5         # the old road's back edge (stage 113.5)
ROAD_BOT = 54.0         # its front edge (stage 142)


def flagstones(st, rnd, y0, y1, w0, w1, seam_clear=2.5):
    """The old road's flags: big flat angular slabs laid in a loose jittered packing, a few missing, some cracked,
    flatter and wider toward the back. Returns (slab mask, per-slab tone, per-slab height, crack lines). Slabs keep
    off the tile seam's column with a corner, so no joint runs down it."""
    W = st.W
    slab, tone, hgt, cracks = st.m(), st.m(128), st.m(), st.m()
    y = y0 + 2.2
    row = 0
    while y < y1 - 1.5:
        depth = (y - y0) / max(1, y1 - y0)
        ry = 2.4 + 1.6 * depth
        x = rnd.uniform(0, w0) + (w0 * 0.5 if row % 2 else 0)
        while x < W + w0:
            rx = rnd.uniform(w0, w1) * 0.5
            cx = x + rx
            if rnd.random() > 0.1 and seam_clear + 1 < (cx - rx) % W < W - seam_clear - 1 \
                    or rnd.random() > 0.1 and (cx - rx) < W < (cx + rx):
                k = rnd.randint(5, 7)
                a0 = rnd.uniform(0, 1)
                yy = y + rnd.uniform(-1.0, 1.0)
                pts = []
                for i in range(k):
                    a = a0 + (i + rnd.uniform(-0.2, 0.2)) * 2 * math.pi / k
                    q = rnd.uniform(0.86, 1.0)
                    pts.append((cx + math.cos(a) * rx * q, yy + math.sin(a) * ry * q + rnd.uniform(-0.3, 0.3)))
                st.poly(slab, pts)
                st.poly(tone, pts, fill=rnd.randint(85, 175))
                st.poly(hgt, pts, fill=rnd.randint(110, 255))
                if rnd.random() < 0.3:
                    c0 = cx + rnd.uniform(-rx * 0.5, rx * 0.5)
                    st.line(cracks, [(c0, y - ry * 0.8), (c0 + rnd.uniform(-2, 2), y),
                                     (c0 + rnd.uniform(-3, 3), y + ry * 0.8)], 0.35)
            x += 2 * rx + rnd.uniform(0.6, 1.6)
        y += 2 * ry + rnd.uniform(0.4, 1.2)
        row += 1
    return slab, tone, hgt, cracks


def floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    # The opaque ground: highland turf from row 22 down.
    g = st.rect(st.m(), -2, FLOOR_LIP - 2.2, W + 2, 132)
    gn = st.noise(40, 8, sx(201), octaves=3, amp=0.9)
    gv = streaks(st, sx(202), vertical=True, density=3.0)
    put(st, g, GRASS, shade(st, g, base=104, bev=0, top=10, bottom=-20, y0=FLOOR_LIP, y1=128,
                            terms=[(gn, 0.8), (gv, 0.6), st.grain(sx(203), 12)]), shadow=(0, -2, 3, 0.6))

    # The road bed: dark earth under the slabs, showing in the joints and the gaps.
    back = wavy(W, ROAD_TOP, [(0.8, 3, 1.2), (0.4, 8, 0.4), (0.3, 19, 2.2)], step=3)
    front = wavy(W, ROAD_BOT, [(1.1, 2, 2.0), (0.5, 7, 0.8), (0.3, 17, 1.5)], step=3)
    road = blur(st.poly(st.m(), back + front[::-1]), P(0.6))
    put(st, road, EARTH, shade(st, road, base=100, bev=0.8, bev_k=0.8, light=LIGHT,
                               terms=[(st.noise(60, 10, sx(204), 3, 0.9), 0.7), st.grain(sx(205), 12)]))
    slab, tone, hgt, cracks = flagstones(st, random.Random(sx(206)), ROAD_TOP + 0.5, ROAD_BOT - 0.5, 11, 20)
    slab = mul(slab, road)
    st.img.alpha_composite(tinted(scale_l(blur(offset(slab, P(0.3), P(0.5)), P(0.4)), 0.45), (3, 3, 2)))
    wear = st.noise(80, 10, sx(207), octaves=2, amp=1.0)
    sh = shade(st, slab, base=106, bev=0.7, bev_k=0.5, light=LIGHT, top=12, bottom=-10, y0=ROAD_TOP, y1=ROAD_BOT,
               terms=[(tone, 0.6), (bevel(blur(hgt, P(0.3)), P(0.5), 0.5, light=LIGHT), 0.5), (wear, 0.8),
                      (bevel(pebbles(st, sx(208), 300, ROAD_TOP, ROAD_BOT, 0.3, 0.7), P(0.4), 1.0, light=LIGHT), 0.4),
                      st.grain(sx(209), 12)])
    put(st, slab, FLAG, sh)
    st.img.alpha_composite(tinted(mul(blur(cracks, P(0.2)), slab), (6, 5, 5), 0.8))
    st.img.alpha_composite(tinted(mul(blur(offset(cracks, P(0.4), P(0.3)), P(0.2)), slab), (120, 110, 96), 0.18))
    lich = mul(slab, st.noise(90, 12, sx(210), 2, 1.0).point(lambda v: int(clamp((v - 140) * 5, 0, 255))))
    st.img.alpha_composite(tinted(lich, LICHEN, 0.45))
    # Grass and moss growing up through the joints and the gaps.
    joints = mul(road, invert_l(grow(slab, 1)))
    jg = st.m()
    jr = random.Random(sx(211))
    for _ in range(2600):
        x, y = jr.uniform(2, W - 2), jr.uniform(ROAD_TOP, ROAD_BOT)
        ln = jr.uniform(1.0, 2.6)
        st.line(jg, [(x, y), (x + ln * 0.5, y - ln)], 0.4)
    jg = mul(jg, blur(grow(joints, P(1.0)), P(0.3)))
    put(st, jg, GRASS, shade(st, jg, base=112, bev=0, terms=[st.grain(sx(212), 16)]))

    # Grass: the back verge (tips over the transparent rows), the front verge, long grass in front.
    blades = st.m()
    wind_blades(st, blades, rnd, 1200, 2, W - 2, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 3, 7, w=0.5)
    wind_blades(st, blades, rnd, 800, 2, W - 2, ROAD_BOT - 1, ROAD_BOT + 5, 3, 8, w=0.6)
    wind_blades(st, blades, rnd, 1200, 2, W - 2, ROAD_BOT + 6, 128, 5, 11, w=0.75)
    put(st, blades, GRASS, shade(st, blades, base=120, bev=0.4, bev_k=1.0, top=20, bottom=-20, y0=FLOOR_LIP - 6,
                                 y1=128, terms=[(gn, 0.7), st.grain(sx(213), 16)]))
    # The front band: thistles, half-buried stones, a toppled marker stone, all dim.
    brocks = st.m()
    rocks(st, brocks, random.Random(sx(214)), 16, 0, W, WALK_Y + 2, 124, 2.0, 4.4, clear=3, flat_k=(0.5, 0.75))
    st.poly(brocks, [(300, 92), (303, 85), (330, 83), (334, 88), (331, 93)])
    put(st, brocks, ROCK, shade(st, brocks, base=104, bev=1.2, bev_k=1.3, light=LIGHT,
                                terms=[st.grain(sx(215), 12)]), shadow=(0.8, 1.0, 1.2, 0.7))
    th, heads = st.m(), st.m()
    tr = random.Random(sx(216))
    for _ in range(16):
        x, y = tr.uniform(6, W - 6), tr.uniform(ROAD_BOT + 6, 120)
        s = 1 + (y - 60) / 60
        for k in range(tr.randint(2, 4)):
            px = x + tr.uniform(-2, 2) * s
            h = tr.uniform(6, 10) * s
            st.line(th, [(px, y), (px + tr.uniform(-1, 2), y - h)], 0.5 * s)
            st.ellipse(heads, px + 0.5, y - h - 0.8 * s, 1.1 * s, 1.3 * s)
            for j in range(3):
                a = -0.6 + j * 0.6
                st.line(th, [(px, y - h * 0.4), (px + math.cos(a) * 3 * s, y - h * 0.4 - math.sin(a + 1) * 2 * s)],
                        0.4 * s)
    put(st, th, GRASS, shade(st, th, base=100, bev=0.3, bev_k=1.0))
    put(st, heads, THISTLE, shade(st, heads, base=110, bev=0.5, bev_k=1.2, light=LIGHT), outline=0.2)
    over = wind_blades(st, st.m(), rnd, 300, 2, W - 2, WALK_Y, 126, 4, 9, w=0.7)
    put(st, over, GRASS, shade(st, over, base=110, bev=0, terms=[st.grain(sx(217), 16)]))

    # Light: violet dusk with a warm key on the road from the afterglow, the front falling into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (92, 80, 106), [(key, (120, 86, 66), 0.9)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    sun_rim(st, blades, 0.08, gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, A), (4, 3, 6), 0.55))
    return st.finish(transparent=True)


JOBS = [
    ("arathi_far", far),
    ("arathi_mid", mid),
    ("arathi_floor", floor),
]
