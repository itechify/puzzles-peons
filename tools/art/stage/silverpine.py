"""Silverpine Forest (#70): the misty pine forest on Lordaeron's coast, Shadowfang Keep on its crag above the trees.

Layer            Size      y    Speed  Contents
silverpine_far   1024x128   0   0.25   opaque: an overcast grey-green dusk with heavy cloud, a pale moon half behind
                                       it, Shadowfang Keep's dark towers on a crag (x 50..236, lit windows, rimmed
                                       by the moon) inside floor 1's window, a grey sea and a headland through a gap
                                       in the trees, and four depths of tall silver pines with sea fog between them.
                                       Its bottom rows hide behind mid.
silverpine_mid   1024x128   0   0.6    transparent: big dark pines (bark trunks, drooping needle tiers), two of
                                       Pyrewood's Gilnean half-timbered houses (plaster and dark beams, slate roofs,
                                       stone chimneys, a lit window), two crooked lamp posts, broken fences, the
                                       Dead Field's leaning gravestones and a dug-up grave with a shovel, ferns,
                                       on a strip of mossy ground (y 104+), with low fog drifting over it.
silverpine_floor  512x128  88   1.0    transparent rows 0..20 (fern and grass tips), then a mossy verge, a damp
                                       forest road of dark mud with puddles, roots, needles and stones (the feet
                                       line, row 34, runs along it) and a dark front band of moss, needles, pine
                                       cones and roots that darkens toward the bottom, where the intents sit.

The light is cold and flat: an overcast sky with the moon up to the left, so every bevel and rim comes from the
upper left. Warm light only from Pyrewood's lamps and windows and the keep's windows.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

SEED = 2300

LIGHT = (-0.7, -0.7)

# ---------------------------------------------------------------- materials (128 = base tone)

NEEDLES = [(0, (3, 6, 6)), (60, (10, 17, 16)), (128, (24, 34, 31)), (180, (42, 54, 48)), (225, (70, 82, 72)),
           (255, (108, 120, 106))]
MOSS = [(0, (4, 6, 4)), (60, (14, 19, 13)), (128, (32, 40, 26)), (180, (52, 62, 38)), (230, (82, 92, 60)),
        (255, (118, 126, 90))]
BARK = [(0, (5, 5, 5)), (60, (19, 18, 17)), (128, (42, 39, 36)), (180, (68, 64, 58)), (230, (104, 100, 92)),
        (255, (146, 142, 132))]
MUD = [(0, (5, 5, 5)), (60, (19, 17, 15)), (128, (40, 35, 30)), (180, (64, 57, 48)), (230, (96, 88, 74)),
       (255, (132, 124, 106))]
STONE = [(0, (6, 7, 8)), (60, (24, 26, 28)), (128, (52, 56, 58)), (180, (82, 87, 88)), (225, (118, 122, 120)),
         (255, (164, 168, 162))]
KEEPSTONE = [(0, (6, 7, 9)), (70, (20, 23, 27)), (128, (38, 42, 47)), (180, (60, 65, 70)), (230, (92, 98, 102)),
             (255, (136, 142, 144))]
SLATE = [(0, (4, 5, 8)), (70, (14, 17, 23)), (128, (28, 32, 40)), (190, (48, 54, 64)), (255, (86, 94, 104))]
PLASTER = [(0, (14, 14, 12)), (60, (40, 39, 34)), (128, (78, 75, 66)), (180, (108, 104, 92)), (230, (142, 138, 122)),
           (255, (176, 172, 154))]
TIMBER = [(0, (5, 4, 3)), (60, (17, 13, 10)), (128, (36, 28, 21)), (180, (58, 46, 34)), (230, (86, 70, 52)),
          (255, (120, 102, 80))]
GRAVE = [(0, (8, 9, 9)), (60, (30, 32, 32)), (128, (64, 67, 64)), (180, (94, 97, 92)), (230, (128, 130, 122)),
         (255, (166, 168, 158))]
FERN = [(0, (3, 6, 4)), (70, (11, 20, 13)), (128, (24, 38, 24)), (190, (46, 62, 38)), (255, (84, 100, 64))]
WEATHERED = [(0, (6, 6, 5)), (60, (22, 20, 17)), (128, (46, 42, 36)), (180, (72, 66, 56)), (230, (104, 98, 86)),
             (255, (140, 134, 120))]
CONE = [(0, (8, 6, 5)), (70, (26, 20, 15)), (128, (50, 39, 28)), (190, (82, 66, 48)), (255, (122, 104, 80))]
NEEDLE_LITTER = [(0, (10, 7, 5)), (70, (34, 24, 15)), (128, (62, 45, 28)), (190, (92, 70, 44)),
                 (255, (128, 102, 70))]

FOG = (84, 96, 92)          # the sea fog
MOONLIGHT = (150, 168, 164)
WINDOW = (255, 178, 92)     # Pyrewood's lamps and windows
KEEP_WIN = (230, 170, 100)

KEEP_X = 142                # Shadowfang Keep's great tower (far texels; floor 1 window, between slots 67 and 200)
MOON = (104, 33, 6.5)       # the moon behind the cloud, up to the left of the keep (x, y, r)
SEA_X0, SEA_X1 = 540, 700   # the gap in the trees onto the sea


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- helpers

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


def wave(W, x, terms):
    """Sum of sines with whole cycles per tile, so the curve tiles."""
    return sum(a * math.sin(2 * math.pi * k * x / W + p) for a, k, p in terms)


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


def wisps(st, seed, y0, y1, cells=6, k=3.0, cut=118):
    """Long horizontal fog wisps (L) between rows y0..y1, thickest in the middle of the band."""
    n = st.noise(cells, max(2, int(st.H / 14)), seed, octaves=3, amp=1.0)
    n = n.point(lambda v: int(clamp((v - cut) * k, 0, 255)))
    band = profile_v(st.size, P(y0), P(y1), lambda u: 255 * math.sin(math.pi * u) ** 0.9)
    return mul(blur(n, P(1.5)), band)


def spire_pine(st, m, rnd, x, base, h, w, lean=0.0, trunk=0.1):
    """A Silverpine fir: a tall narrow spire of drooping, uneven tiers with ragged tips and a bare foot of trunk."""
    n = max(5, int(h / 4.2))
    top = base - h
    crown = h * (1 - trunk)
    tw = max(0.7, w * 0.08)

    def cx(y):
        return x + lean * (base - y) / h

    # The trunk, then one drooping bough per tier and side, so the outline breaks up between tiers.
    st.poly(m, [(cx(top) - tw * 0.4, top + 2), (cx(top) + tw * 0.4, top + 2), (x + tw, base), (x - tw, base)])
    st.poly(m, [(cx(top), top - 1), (cx(top) + w * 0.12, top + crown * 0.14), (cx(top) - w * 0.12,
                                                                                top + crown * 0.14)])
    for i in range(1, n + 1):
        u = i / n
        y = top + crown * u
        step = crown / n
        for side in (-1, 1):
            if i > 2 and rnd.random() < 0.08:
                continue        # a missing bough: the trunk shows through
            wi = w * (0.12 + 0.88 * u ** 0.8) * rnd.uniform(0.7, 1.2)
            droop = step * rnd.uniform(0.3, 0.8)
            root = y - step * rnd.uniform(1.1, 1.6)
            c = cx(y)
            st.poly(m, [(c, root), (c + side * wi * 0.45, y - step * 0.5), (c + side * wi, y + droop),
                        (c + side * wi * 0.7, y + droop * 0.6), (c + side * wi * 0.4, y + step * 0.25),
                        (c, y + step * 0.1)])


def pine_row(st, seed, base, h0, h1, gaps=(), step=(5, 10), w_k=(0.17, 0.24), snag=0.0, fill_to=130):
    """A row of spire pines across the tile, their tops h0..h1 above base, plus the ground under them. Inside a gap
    (x0, x1, top) the pines stay below row `top` (None: no pines there). snag is the share of dead tops."""
    rnd = random.Random(seed)
    m = st.m()
    x = rnd.uniform(0, 6)
    while x < st.W:
        h = rnd.uniform(h0, h1)
        wk = rnd.uniform(*w_k)
        for a, b, cap in gaps:
            if a <= x <= b:
                h = 0 if cap is None else min(h, (base - cap) * rnd.uniform(0.75, 1.0))
                wk = rnd.uniform(0.3, 0.4)
        if h >= 5:
            b = base + rnd.uniform(-1.5, 1.5)
            spire_pine(st, m, rnd, x, b, h, h * wk, lean=rnd.uniform(-1.5, 1.5))
            if rnd.random() < snag:
                # A dead top: a bare spike above the crown.
                st.line(m, [(x, b - h + 2), (x + rnd.uniform(-1, 1), b - h - h * 0.18)], max(0.5, h * 0.02))
        x += rnd.uniform(*step)
    st.rect(m, -2, base, st.W + 2, fill_to)
    return m


# ---------------------------------------------------------------- Shadowfang Keep, far off on its crag

def paint_keep(st):
    """The keep: a crag of dark rock, the curtain wall with crenellations, the tall square great tower with a
    steep spire, two round towers with conical roofs, a turret, and a few warm lit windows. Rimmed from the
    moon side (left), hazed into the fog."""
    x = KEEP_X
    rnd = random.Random(sx(20))
    crag = st.m()
    ctrl = [(x - 92, 108), (x - 72, 103), (x - 58, 98), (x - 50, 94), (x - 45, 88), (x - 42, 82), (x - 39, 78),
            (x - 30, 76.5), (x + 34, 76.5), (x + 41, 79), (x + 44, 85), (x + 47, 91), (x + 55, 96), (x + 72, 102),
            (x + 94, 108)]
    pts = jagged(rnd, ctrl, rounds=4, amp=2.0)
    st.poly(crag, pts + [(x + 94, 112), (x - 92, 112)])
    # Spurs of rock jutting from the slopes.
    for (a, b, c) in (((x - 60, 99), (x - 53, 89), (x - 47, 96)), ((x + 46, 92), (x + 53, 86), (x + 60, 97)),
                      ((x - 30, 92), (x - 24, 84), (x - 18, 93))):
        st.poly(crag, [a, b, c])
    walls = st.m()
    roofs = st.m()
    # Curtain wall along the crag top, crenellated.
    st.rect(walls, x - 34, 62, x + 36, 80)
    for k in range(18):
        cx = x - 33 + k * 4
        st.rect(walls, cx, 59.5, cx + 2.2, 62.5)
    # The great tower: a tall square keep, a corbelled top, a steep slate spire.
    st.rect(walls, x - 8, 26, x + 8, 76)
    st.rect(walls, x - 9.5, 24, x + 9.5, 28)
    for k in range(5):
        st.rect(walls, x - 9.5 + k * 4.2, 21.5, x - 7.3 + k * 4.2, 24.5)
    st.poly(roofs, [(x - 7, 23), (x, 6), (x + 7, 23)])
    # A slim spired stair tower behind the great tower's left shoulder.
    st.rect(walls, x - 13, 30, x - 8, 60)
    st.poly(roofs, [(x - 13.8, 31), (x - 10.5, 17), (x - 7.2, 31)])
    # Left round tower, tall, conical roof.
    st.rect(walls, x - 30, 42, x - 19, 76)
    st.rect(walls, x - 31.5, 40, x - 17.5, 43)
    st.poly(roofs, [(x - 32.5, 41), (x - 24.5, 25), (x - 16.5, 41)])
    # Right round tower, shorter.
    st.rect(walls, x + 22, 47, x + 32, 76)
    st.rect(walls, x + 20.5, 45, x + 33.5, 48)
    st.poly(roofs, [(x + 19.5, 46), (x + 27, 32), (x + 34.5, 46)])
    # A small turret clinging to the great tower's right shoulder.
    st.rect(walls, x + 8, 36, x + 13, 52)
    st.poly(roofs, [(x + 7.5, 37), (x + 10.5, 29), (x + 13.5, 37)])
    # A low gatehouse on the left of the wall.
    st.rect(walls, x - 17, 55, x - 10, 70)
    st.poly(roofs, [(x - 18, 56), (x - 13.5, 49), (x - 9, 56)])

    rock_n = st.noise(60, 12, sx(21), octaves=3, amp=1.0)
    cliffs = st.noise(int(st.W * 0.16), 5, sx(22), octaves=3, amp=1.0)
    sh = shade(st, crag, base=98, bev=3.0, bev_k=1.4, light=LIGHT, top=12, bottom=-26, y0=76, y1=104,
               terms=[(rock_n, 0.6), (bevel(rock_n, P(0.8), 1.2, light=LIGHT), 0.7), (cliffs, 0.35),
                      (bevel(cliffs, P(0.6), 1.4, light=(-1, 0)), 0.35)])
    put(st, crag, KEEPSTONE, sh)
    blocks = st.noise(300, 40, sx(23), octaves=1, amp=0.5)
    sh = shade(st, walls, base=112, bev=1.0, bev_k=1.3, light=(-0.9, -0.4), terms=[(blocks, 0.5)])
    put(st, walls, KEEPSTONE, sh, outline=0.4, outline_col=(6, 7, 9), outline_a=0.6)
    sh = shade(st, roofs, base=120, bev=1.2, bev_k=1.4, top=14, bottom=-14, y0=8, y1=56, light=(-0.9, -0.4))
    put(st, roofs, SLATE, sh, outline=0.4, outline_col=(4, 5, 8), outline_a=0.6)
    # Round towers read as round: a lit left edge falling off to the right.
    cyl = hprof(st, [(x - 30, x - 19, lambda u: 128 + 30 * (1 - u) - 34 * smoothstep(0.5, 1, u)),
                     (x + 22, x + 32, lambda u: 128 + 24 * (1 - u) - 34 * smoothstep(0.5, 1, u))])
    towers = st.m()
    st.rect(towers, x - 30, 40, x - 19, 76)
    st.rect(towers, x + 22, 45, x + 32, 76)
    st.img.alpha_composite(tinted(mul(towers, cyl.point(lambda v: int(clamp((128 - v) * 3, 0, 255)))),
                                  (4, 5, 8), 0.5))
    # Dark arrow slits and the gate.
    dark = st.m()
    st.rect(dark, x - 15, 63, x - 12, 70)
    for (wx, wy) in ((x - 25, 50), (x + 26.5, 56), (x - 3, 34), (x + 3, 34)):
        st.rect(dark, wx - 0.6, wy, wx + 0.6, wy + 3.5)
    st.img.alpha_composite(tinted(dark, (4, 4, 6), 0.85))
    allm = ImageChops.lighter(walls, roofs)
    # Moonlit rims on the left edges of walls, roofs and the crag's upper faces.
    rim(st, allm, 0.7, 0.3, MOONLIGHT, 0.45, soft=0.25)
    rim(st, crag, 0.8, 0.9, MOONLIGHT, 0.26, soft=0.4)
    # Fog: the whole keep hazed back, more toward its foot, a fog bank round the crag.
    st.img.alpha_composite(tinted(ImageChops.lighter(allm, crag), FOG, 0.12))
    foot = profile_v(st.size, P(92), P(110), lambda u: 255 * smoothstep(0, 1, u))
    st.img.alpha_composite(tinted(mul(crag, foot), FOG, 0.25))
    # Lit windows: a few warm points in the great tower and the round towers.
    win = st.m()
    for (wx, wy, ww, wh) in ((x - 2.5, 30, 1.2, 2.6), (x + 2.5, 41, 1.2, 2.6), (x - 2.5, 52, 1.2, 2.6),
                             (x - 26.5, 58, 1.1, 2.2), (x + 26, 62, 1.1, 2.2), (x + 10.5, 42, 0.9, 2.0)):
        st.rect(win, wx - ww / 2, wy, wx + ww / 2, wy + wh)
    st.img = add_light(st.img, win, KEEP_WIN, 0.75)
    st.img = add_light(st.img, blur(win, P(2.2)), (200, 120, 60), 0.6)
    return ImageChops.lighter(allm, crag)


# ---------------------------------------------------------------- Silverpine: far

def make_silverpine_far():
    st = Strip(1024, 128)
    W = st.W
    # Overcast dusk: a low slate-green ceiling, paler toward the sea fog on the horizon.
    sky = vstrip_rgb(st, [(0, (15, 19, 21)), (16, (21, 26, 27)), (36, (34, 41, 41)), (58, (54, 63, 60)),
                          (76, (76, 87, 82)), (90, (82, 94, 89)), (110, (62, 72, 69))])
    st.img = sky.convert("RGBA")
    # Heavy cloud: broad rolls, darker bellies, paler tops near the moon.
    big = st.noise(7, 4, sx(1), octaves=4, amp=1.2)
    band = profile_v(st.size, 0, P(74), lambda u: 255 * (1 - u) ** 0.6)
    rolls = mul(big.point(lambda v: int(clamp((v - 112) * 3, 0, 255))), band)
    st.img.alpha_composite(tinted(blur(rolls, P(2)), (12, 15, 17), 0.5))
    # (Gated off the top rows: the shifted copy is empty there, so the whole roll would read as a lit edge.)
    lit = mul(sub(rolls, offset(rolls, 0, P(2.5))), profile_v(st.size, P(3), P(8), lambda u: 255 * u))
    # The paler tops of the rolls, and their soft ragged undersides.
    tops = mul(blur(sub(offset(rolls, 0, P(3)), rolls), P(2.5)), profile_v(st.size, P(10), P(74), lambda u: 255 * u))
    st.img = add_light(st.img, tops, (44, 52, 50), 0.55)
    mx, my, mr = MOON
    near_moon = radial(st, mx, my, 70, 30, 40)
    st.img = add_light(st.img, mul(blur(lit, P(1.6)), scale_l(near_moon, 1.6)), (70, 80, 76), 0.5)
    st.img = add_light(st.img, mul(blur(lit, P(1.6)), invert_l(near_moon)), (30, 36, 34), 0.25)

    # The moon behind the cloud: a soft halo, a pale disc, cloud streaks drawn over it.
    st.img = add_light(st.img, radial(st, mx, my + 4, 34, 20, 18), MOONLIGHT, 0.2)
    st.img = add_light(st.img, radial(st, mx, my, 12, 11, 7), MOONLIGHT, 0.28)
    disc = st.m()
    st.ellipse(disc, mx, my, mr, mr)
    maria = st.noise(80, 16, sx(2), octaves=2, amp=1.0)
    msh = shade(st, disc, base=196, bev=mr * 0.4, bev_k=0.5, light=LIGHT, terms=[(maria, 0.5)])
    st.img.alpha_composite(material(disc, [(0, (70, 78, 78)), (128, (150, 160, 156)), (200, (186, 196, 190)),
                                           (255, (214, 222, 214))], msh))
    veil = st.m()
    rnd = random.Random(sx(3))
    for (vy, vh, vx0, vx1) in ((my - 1.5, 1.8, mx - 26, mx + 30), (my + 3.5, 1.2, mx - 14, mx + 22),
                               (my - 6.0, 1.0, mx - 20, mx + 6)):
        for j in range(8):
            cx = vx0 + (vx1 - vx0) * j / 7 + rnd.uniform(-2, 2)
            st.ellipse(veil, cx, vy + rnd.uniform(-0.6, 0.6), rnd.uniform(4, 7), vh * rnd.uniform(0.7, 1.2))
    veil = blur(veil, P(1.0))
    st.img.alpha_composite(tinted(veil, (40, 47, 47), 0.62))
    st.img = add_light(st.img, mul(sub(veil, offset(veil, 0, P(1.2))), radial(st, mx, my, 30, 12, 6)),
                       MOONLIGHT, 0.25)

    # The sea, grey under the fog, seen through the gap in the trees; a dark headland beyond it.
    sea = st.m()
    st.rect(sea, -2, 80, W + 2, 104)
    swell = st.noise(4, 30, sx(4), octaves=2, amp=0.8)
    sh = shade(st, sea, base=112, bev=0, top=4, bottom=-22, y0=80, y1=100, terms=[(swell, 0.4)])
    put(st, sea, [(0, (30, 36, 36)), (128, (66, 76, 74)), (255, (106, 118, 112))], sh)
    sheen = st.m()
    rnd = random.Random(sx(5))
    for _ in range(40):
        yy = rnd.uniform(82, 96)
        xx = rnd.uniform(SEA_X0, SEA_X1)
        st.line(sheen, [(xx, yy), (xx + rnd.uniform(4, 14), yy)], 0.4)
    st.img = add_light(st.img, blur(sheen, P(0.3)), (60, 70, 66), 0.35)
    horizon = st.m()
    st.rect(horizon, -2, 79.6, W + 2, 80.6)
    st.img = add_light(st.img, blur(horizon, P(0.5)), (50, 58, 54), 0.5)
    head = st.m()
    hp = [(SEA_X0 + 60, 82), (SEA_X0 + 84, 76.5), (SEA_X0 + 104, 75), (SEA_X0 + 126, 78.5), (SEA_X0 + 150, 81),
          (SEA_X0 + 170, 82)]
    st.poly(head, jagged(random.Random(sx(6)), hp, rounds=3, amp=1.2) + [(SEA_X0 + 170, 84), (SEA_X0 + 60, 84)])
    st.img.alpha_composite(tinted(blur(head, P(0.5)), (58, 68, 66)))

    # The farthest hills and pines, almost lost in the fog; they dip to the sea in the gap.
    rnd = random.Random(sx(7))
    hl = []
    for xx in range(0, W + 1, 16):
        y = 83 + wave(W, xx, [(2.0, 3, 0.4), (1.2, 7, 1.9)])
        if SEA_X0 - 10 < xx < SEA_X1 + 10:
            y += 14 * math.sin(math.pi * (xx - SEA_X0 + 10) / (SEA_X1 - SEA_X0 + 20)) ** 0.5
        hl.append((xx, y))
    hl[-1] = (W, hl[0][1])
    hills = st.m()
    st.poly(hills, jagged(rnd, hl, rounds=3, amp=1.4) + [(W, 130), (0, 130)])
    d0 = pine_row(st, sx(8), 86, 6, 16, gaps=[(SEA_X0 - 4, SEA_X1 + 4, None)], step=(3, 7), fill_to=86)
    d0 = ImageChops.lighter(d0, hills)
    st.img.alpha_composite(tinted(blur(d0, P(0.5)), (64, 75, 72)))
    st.img.alpha_composite(tinted(wisps(st, sx(9), 74, 92, cells=5), FOG, 0.45))

    # Three nearer depths of pines, each darker and taller, sea fog drifting between them; the keep's crag rises
    # in front of the first. Pines in front of the crag stay low, a skirt of young firs round its foot.
    rows = (
        (sx(11), 95, 16, 32, (46, 55, 54), [(SEA_X0 + 4, SEA_X1 - 4, None)], (4, 9), 0.12, 0.35),
        (sx(12), 103, 28, 52, (31, 38, 38), [(KEEP_X - 60, KEEP_X + 62, 94), (SEA_X0 + 18, SEA_X1 - 18, None)],
         (6, 11), 0.1, 0.3),
        (sx(13), 112, 46, 90, (17, 21, 22), [(KEEP_X - 74, KEEP_X + 72, 99), (SEA_X0 + 30, SEA_X1 - 34, None)],
         (10, 19), 0.08, 0.22),
    )
    for k, (seed, base, h0, h1, col, gp, step, snag, fog_a) in enumerate(rows):
        if k == 1:
            # Shadowfang Keep on its crag.
            paint_keep(st)
            st.img.alpha_composite(tinted(wisps(st, sx(10), 94, 108, cells=7), FOG, 0.25))
        m = pine_row(st, seed, base, h0, h1, gaps=gp, step=step, snag=snag)
        tex = st.noise(260, 40, seed + 50, octaves=2, amp=1.0)
        sh = shade(st, m, base=122, bev=1.6 + k, bev_k=1.1, light=LIGHT,
                   terms=[(tex, 0.3), (bevel(tex, P(0.6), 1.0, light=LIGHT), 0.4)])
        lay = material(m, [(0, tuple(int(c * 0.5) for c in col)), (128, col),
                           (255, tuple(int(min(255, c * 1.9)) for c in col))], sh)
        st.img.alpha_composite(lay)
        # Silvered bough tops, catching the moon.
        rim(st, m, 0.8, 0.8, MOONLIGHT, 0.2 - 0.02 * k, soft=0.4)
        # Fog at the foot of the row, lifting into wisps.
        foot = profile_v(st.size, P(base - 26), P(base + 4), lambda u: 255 * u ** 1.4)
        st.img.alpha_composite(tinted(mul(m, foot), FOG, fog_a))
        st.img.alpha_composite(tinted(wisps(st, seed + 60, base - 22, base + 2, cells=6 + 2 * k), FOG,
                                      0.4 - 0.08 * k))
    # A last low bank of fog over everything, where mid's ground will stand.
    low = profile_v(st.size, P(88), P(116), lambda u: 255 * math.sin(math.pi * u) ** 1.2)
    st.img.alpha_composite(tinted(low, FOG, 0.2))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Silverpine: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
LAMPS = ((372, 4.0), (906, -4.0))       # (x, lean in texels at the top); the first lantern hangs at x 387
TREES = ((34, 14, 26, 70), (452, 18, 34, 66), (734, 16, 30, 72), (972, 13, 24, 76))  # x, trunk w, crown w, crown foot


def rot(pts, cx, cy, a):
    """Rotate points about (cx, cy) by a radians (positive leans the top right)."""
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


def big_pine(st, leaf, hgt, bark, rnd, x, tw, cw, foot):
    """A near pine: a tall straight trunk with a flared, rooty foot and the lowest tiers of its crown (the rest is
    above the frame), each drooping bough its own height in hgt so the bevel lights them one by one."""
    st.poly(bark, [(x - tw * 0.38, -4), (x + tw * 0.38, -4), (x + tw * 0.5, BASE - 12), (x + tw * 0.8, BASE - 3),
                   (x + tw * 1.3, BASE + 1), (x - tw * 1.3, BASE + 1), (x - tw * 0.8, BASE - 3),
                   (x - tw * 0.5, BASE - 12)])
    # Two dead branch stubs low on the trunk.
    st.poly(bark, [(x + tw * 0.4, foot + 10), (x + tw * 0.4, foot + 13), (x + tw * 1.4, foot + 8),
                   (x + tw * 1.4, foot + 7)])
    st.poly(bark, [(x - tw * 0.4, foot + 20), (x - tw * 0.4, foot + 23), (x - tw * 1.2, foot + 17.5),
                   (x - tw * 1.2, foot + 16.5)])
    tiers = 7
    for i in range(tiers):
        u = (i + 1) / tiers
        y = -14 + (foot + 14) * u
        step = (foot + 14) / tiers
        for side in (-1, 1):
            for j in range(2):
                wi = cw * (0.45 + 0.55 * u) * rnd.uniform(0.75, 1.1) * (1.0 if j == 0 else 0.7)
                droop = step * rnd.uniform(0.35, 0.7)
                root = y - step * rnd.uniform(1.0, 1.5)
                c = x + rnd.uniform(-1, 1)
                pts = [(c, root), (c + side * wi * 0.45, y - step * 0.55), (c + side * wi, y + droop),
                       (c + side * wi * 0.78, y + droop * 0.4), (c + side * wi * 0.62, y + droop * 0.9),
                       (c + side * wi * 0.4, y + step * 0.2), (c, y + step * 0.05)]
                st.poly(leaf, pts)
                st.poly(hgt, pts, fill=int(rnd.uniform(100, 255)))


def gravestone(st, m, kind, x, base, w, h, lean):
    """A headstone (rounded slab, a cross or a broken slab) leaning by `lean` radians about its foot."""
    if kind == "round":
        pts = [(x - w / 2, base + 1), (x - w / 2, base - h + w / 2)]
        for k in range(1, 12):
            a = math.pi - k * math.pi / 12
            pts.append((x + math.cos(a) * w / 2, base - h + w / 2 - math.sin(a) * w / 2))
        pts += [(x + w / 2, base - h + w / 2), (x + w / 2, base + 1)]
        st.poly(m, rot(pts, x, base, lean))
    elif kind == "cross":
        t = w * 0.3
        st.poly(m, rot([(x - t / 2, base + 1), (x - t / 2, base - h), (x + t / 2, base - h), (x + t / 2, base + 1)],
                       x, base, lean))
        arm_y = base - h * 0.72
        st.poly(m, rot([(x - w / 2, arm_y - t / 2), (x + w / 2, arm_y - t / 2), (x + w / 2, arm_y + t / 2),
                        (x - w / 2, arm_y + t / 2)], x, base, lean))
    else:
        st.poly(m, rot([(x - w / 2, base + 1), (x - w / 2, base - h * 0.8), (x - w * 0.1, base - h),
                        (x + w * 0.15, base - h * 0.7), (x + w / 2, base - h * 0.85), (x + w / 2, base + 1)],
                       x, base, lean))


def broken_fence(st, posts, rails, rnd, x0, x1, base, missing=()):
    """A split-rail fence gone to ruin: leaning posts, some rails gone, one hanging from a single post."""
    n = max(1, int(round((x1 - x0) / 20)))
    xs = [x0 + (x1 - x0) * k / n for k in range(n + 1)]
    tops = []
    for x in xs:
        h = rnd.uniform(15, 20)
        lean = rnd.uniform(-0.18, 0.18)
        pts = rot([(x - 1.5, base - h), (x + 1.3, base - h - 0.8), (x + 1.7, base + 1), (x - 1.7, base + 1)],
                  x, base, lean)
        st.poly(posts, pts)
        tops.append((x + math.sin(lean) * h, h))
    for i, ((xa, ha), (xb, hb)) in enumerate(zip(tops, tops[1:])):
        if i in missing:
            # The span's rails have fallen: one hangs from the left post to the ground.
            st.poly(rails, [(xa, base - ha * 0.7 - 1.2), (xa + 1, base - ha * 0.7 + 1.2),
                            (xa + (xb - xa) * 0.8, base + 0.5), (xa + (xb - xa) * 0.8 - 1, base - 1.8)])
            continue
        for f in (0.75, 0.38):
            ya = base - ha * f + rnd.uniform(-1, 1)
            yb = base - hb * f + rnd.uniform(-1, 1)
            st.poly(rails, [(xa - 2, ya - 1.2), (xb + 2, yb - 1.2), (xb + 2, yb + 1.2), (xa - 2, ya + 1.2)])


def lamp_post(st, lm, x, base, lean):
    """A crooked Gilnean street lamp: a stone foot, a bent iron post, a scrolled arm and a hanging lantern.
    Returns the lantern's centre."""
    st.poly(lm["foot"], [(x - 4.5, base + 1), (x + 4.5, base + 1), (x + 3.5, base - 5), (x - 3.5, base - 5)])
    top = 40.0
    pts = []
    for k in range(9):
        u = k / 8
        pts.append((x + lean * u ** 1.6, base - 5 - (base - 5 - top) * u))
    st.line(lm["iron"], pts, 2.4)
    st.line(lm["iron"], [(x - 2.6, base - 12), (x + 2.6 + lean * 0.05, base - 12)], 2.0)
    tx = x + lean
    side = 1 if lean >= 0 else -1
    ax = tx + side * 11
    st.line(lm["iron"], [(tx, top + 1), (tx + side * 5, top - 1.5), (ax, top - 1)], 1.2)
    st.line(lm["iron"], [(tx, top + 6), (tx + side * 4, top + 2), (tx + side * 7, top - 1)], 0.8)
    st.ellipse(lm["iron"], tx, top - 1.5, 1.8, 1.8)
    gx, gy = ax, top + 3.5
    st.line(lm["iron"], [(ax, top - 1), (gx, gy - 3)], 0.8)
    st.poly(lm["glass"], [(gx - 3, gy), (gx + 3, gy), (gx + 3.6, gy + 7), (gx - 3.6, gy + 7)])
    st.poly(lm["frame"], [(gx - 4.8, gy + 0.5), (gx, gy - 3.5), (gx + 4.8, gy + 0.5)])
    st.rect(lm["frame"], gx - 4.4, gy + 7, gx + 4.4, gy + 8.6)
    st.poly(lm["frame"], [(gx - 2, gy + 8.6), (gx + 2, gy + 8.6), (gx, gy + 11)])
    st.line(lm["frame"], [(gx - 3.4, gy), (gx - 3.9, gy + 7)], 0.7)
    st.line(lm["frame"], [(gx + 3.4, gy), (gx + 3.9, gy + 7)], 0.7)
    return gx, gy + 3.5


def house(st, hm, x0, x1, base, roof_top, hipped=True, windows=(), chimney=None):
    """A Gilnean half-timbered house: a stone plinth, a plaster ground floor, a jettied upper floor, dark oak beams
    (posts, rails, braces), a steep slate roof (hipped, seen end on, or side-on with the ridge along), and leaded
    windows (x, y, w, h, lit): lit ones go in hm["lit"], dark ones in hm["dark"]."""
    w = x1 - x0
    eave = base - 44
    jetty = base - 24
    st.rect(hm["plinth"], x0 - 1, base - 5, x1 + 1, base + 1)
    st.rect(hm["plaster"], x0, jetty, x1, base - 5)
    st.rect(hm["plaster"], x0 - 2.5, eave, x1 + 2.5, jetty)
    T = hm["timber"]
    # The jetty's beam, the sole plate and the wall plate.
    st.rect(T, x0 - 3.5, jetty - 1, x1 + 3.5, jetty + 2.2)
    st.rect(T, x0, base - 7, x1, base - 5)
    st.rect(T, x0 - 2.5, eave, x1 + 2.5, eave + 2)
    # Posts, rails and braces.
    n = max(3, int(round(w / 11)))
    for k in range(n + 1):
        px = x0 + w * k / n
        st.rect(T, px - 1, jetty + 2, px + 1, base - 5)
        qx = x0 - 2.5 + (w + 5) * k / n
        st.rect(T, qx - 1, eave + 2, qx + 1, jetty - 1)
    for k in range(n):
        ax = x0 + w * k / n
        bx = x0 + w * (k + 1) / n
        if k % 2 == 0:
            st.line(T, [(ax + 1, base - 7), (bx - 1, jetty + 3)], 1.4)
        else:
            st.line(T, [(ax + 1, jetty + 3), (bx - 1, base - 7)], 1.4)
        qa = x0 - 2.5 + (w + 5) * k / n
        qb = x0 - 2.5 + (w + 5) * (k + 1) / n
        st.line(T, [(qa + 1, eave + 11), (qb - 1, eave + 11)], 1.2)
        if k % 2 == 1:
            st.line(T, [(qa + 1, jetty - 1), ((qa + qb) / 2, eave + 11)], 1.2)
            st.line(T, [(qb - 1, jetty - 1), ((qa + qb) / 2, eave + 11)], 1.2)
    # Roof.
    cx = (x0 + x1) / 2
    if hipped:
        # A steep hipped roof seen end on: a tall slate pyramid with a finial.
        st.poly(hm["roof"], [(x0 - 7, eave + 1), (cx - 1, roof_top), (cx + 1, roof_top), (x1 + 7, eave + 1),
                             (x1 + 4, eave + 3), (x0 - 4, eave + 3)])
        st.line(hm["verge"], [(cx, roof_top + 1), (cx, roof_top - 4)], 1.0)
        st.ellipse(hm["verge"], cx, roof_top - 4.5, 1.1, 1.1)
    else:
        st.poly(hm["roof"], [(x0 - 6, eave + 2), (x0 + 10, roof_top), (x1 - 10, roof_top), (x1 + 6, eave + 2)])
        st.line(hm["verge"], [(x0 + 10, roof_top), (x1 - 10, roof_top)], 1.8)
    if chimney:
        chx, cht = chimney
        st.rect(hm["chimney"], chx - 3.5, cht, chx + 3.5, eave - 4)
        st.rect(hm["chimney"], chx - 4.5, cht - 1.5, chx + 4.5, cht + 1.5)
    for (wx, wy, ww, wh, on) in windows:
        st.rect(hm["lit"] if on else hm["dark"], wx - ww / 2, wy, wx + ww / 2, wy + wh)
        st.rect(hm["sill"], wx - ww / 2 - 1.5, wy + wh, wx + ww / 2 + 1.5, wy + wh + 1.4)
        st.rect(hm["mullion"], wx - 0.45, wy, wx + 0.45, wy + wh)
        st.rect(hm["mullion"], wx - ww / 2, wy + wh * 0.45 - 0.4, wx + ww / 2, wy + wh * 0.45 + 0.4)
        st.rect(T, wx - ww / 2 - 1, wy - 1.4, wx + ww / 2 + 1, wy)


def make_silverpine_mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(30))

    # The ground strip: dark moss with a ragged top of grass.
    g = ground_mask(st, sx(31), GROUND_Y, amp=1.4)
    blades = st.m()
    for _ in range(700):
        bx = rnd.uniform(3, W - 3)
        by = GROUND_Y + rnd.uniform(-1, 4)
        ln = rnd.uniform(2, 5)
        a = rnd.uniform(-0.6, 0.6)
        st.line(blades, [(bx, by), (bx + ln * math.sin(a), by - ln * math.cos(a))], 0.5)
    gall = ImageChops.lighter(g, blades)
    gn = st.noise(70, 4, sx(32), octaves=3, amp=0.9)
    sh = shade(st, gall, base=110, bev=1.4, bev_k=0.9, top=20, bottom=-34, y0=GROUND_Y - 4, y1=128,
               terms=[(gn, 0.8), st.grain(sx(33), 9)])
    put(st, gall, MOSS, sh, shadow=(0, -1.5, 3, 0.5))
    # The Dead Field: patches of turned earth round the graves.
    dirt = st.m()
    st.ellipse(dirt, 134, GROUND_Y + 3, 32, 3.2)
    st.ellipse(dirt, 840, GROUND_Y + 3, 24, 2.6)
    dirt = blur(dirt, P(1))
    dn = st.noise(120, 10, sx(34), octaves=2, amp=1.0)
    put(st, dirt, MUD, shade(st, dirt, base=104, bev=0, terms=[(dn, 0.8), st.grain(sx(35), 12)]))

    # Pines: bark trunks, the drooping crowns go on later, over the houses.
    bark = st.m()
    leaf = st.m()
    lh = st.m()
    for x, tw, cw, foot in TREES:
        big_pine(st, leaf, lh, bark, rnd, x, tw, cw, foot)
    bark_v = streaks(st, sx(36), vertical=True, density=2.4)
    ridges = bark_v.point(lambda v: int(clamp(128 + (v - 128) * 2.4, 0, 255)))
    plates = st.noise(60, 16, sx(37), octaves=2, amp=0.9)
    cyl = hprof(st, [(x - tw * 0.5, x + tw * 0.5, lambda u: 128 + 22 * math.sin(math.pi * clamp(u * 1.4))
                      - 40 * smoothstep(0.55, 1, u)) for x, tw, cw, foot in TREES])
    sh = shade(st, bark, base=112, bev=2.0, bev_k=1.1, light=LIGHT,
               terms=[(cyl, 0.9), (ridges, 0.8), (bevel(ridges, P(0.8), 1.0, light=(-1, 0)), 0.5), (plates, 0.5),
                      st.grain(sx(38), 8), profile_v(st.size, 0, P(GROUND_Y), lambda u: 128 - 26 * (1 - u))])
    put(st, bark, BARK, sh, outline=0.6, outline_col=(4, 4, 5), outline_a=0.8)
    moss = mul(bark, profile_v(st.size, P(GROUND_Y - 18), P(GROUND_Y), lambda u: 255 * u ** 1.4))
    moss = mul(moss, st.noise(120, 10, sx(39), 2, 1.0).point(lambda v: int(clamp((v - 118) * 5, 0, 255))))
    st.img.alpha_composite(tinted(moss, (34, 46, 28), 0.7))

    # Pyrewood: a hip-roofed house in floor 1's window and a long side-on one further on.
    hm = {k: st.m() for k in ("plinth", "plaster", "timber", "roof", "verge", "chimney", "lit", "dark",
                              "sill", "mullion")}
    house(st, hm, 240, 292, BASE, 24, hipped=True, chimney=(282, 31),
          windows=((256, 70, 8, 8, True), (278, 70, 7, 8, False), (252, 88, 8, 8, False)))
    st.rect(hm["dark"], 270, 86, 280, BASE - 5)                       # the door
    house(st, hm, 584, 676, BASE, 42, hipped=False, chimney=(600, 34),
          windows=((598, 70, 8, 8, False), (628, 70, 8, 8, False), (660, 70, 8, 8, True), (646, 88, 8, 8, True)))
    st.rect(hm["dark"], 610, 86, 620, BASE - 5)
    walls = ImageChops.lighter(hm["plaster"], hm["plinth"])
    st.img.alpha_composite(tinted(scale_l(blur(offset(ImageChops.lighter(walls, hm["roof"]), P(3), P(2)), P(3)),
                                          0.7), (0, 0, 0)))
    rn = st.noise(40, 8, sx(41), octaves=2, amp=0.8)
    sh = shade(st, hm["plaster"], base=114, bev=1.0, bev_k=1.0, light=LIGHT, top=10, bottom=-20, y0=24, y1=BASE,
               terms=[(rn, 0.6), st.grain(sx(42), 10)])
    put(st, hm["plaster"], PLASTER, sh)
    damp = mul(hm["plaster"], profile_v(st.size, P(BASE - 20), P(BASE - 5), lambda u: 255 * u))
    st.img.alpha_composite(tinted(mul(damp, st.noise(60, 8, sx(43), 2, 1.0)), (26, 30, 22), 0.45))
    put(st, hm["plinth"], STONE, shade(st, hm["plinth"], base=108, bev=0.8, bev_k=1.3,
                                       terms=[(st.noise(200, 20, sx(44), 1, 1.0), 0.7)]))
    wood_v = streaks(st, sx(45), vertical=True, density=1.6)
    put(st, hm["timber"], TIMBER, shade(st, hm["timber"], base=118, bev=0.6, bev_k=1.3, light=LIGHT,
                                        terms=[(wood_v, 0.5), st.grain(sx(46), 8)]), outline=0.3,
        outline_col=(4, 3, 2), outline_a=0.5)
    # Slate roofs: courses of slates, a little moss, the verge boards.
    courses = st.m()
    for k in range(40):
        st.line(courses, [(-4, 20 + k * 2.6), (W + 4, 20 + k * 2.6)], 0.45)
    slates = st.noise(int(W / 2.2), 40, sx(40), octaves=1, amp=1.0)
    sh = shade(st, hm["roof"], base=118, bev=1.4, bev_k=1.2, light=LIGHT, top=12, bottom=-16, y0=24, y1=64,
               terms=[(slates, 0.4), st.grain(sx(47), 8)])
    put(st, hm["roof"], SLATE, sh, outline=0.5, outline_col=(3, 4, 6), outline_a=0.8)
    st.img.alpha_composite(tinted(mul(courses, hm["roof"]), (4, 5, 8), 0.6))
    rmoss = mul(hm["roof"], st.noise(90, 14, sx(48), 2, 1.0).point(lambda v: int(clamp((v - 140) * 5, 0, 255))))
    st.img.alpha_composite(tinted(rmoss, (36, 46, 30), 0.5))
    put(st, hm["verge"], TIMBER, shade(st, hm["verge"], base=110, bev=0.5, bev_k=1.2))
    put(st, hm["chimney"], STONE, shade(st, hm["chimney"], base=112, bev=0.9, bev_k=1.4, light=LIGHT,
                                        terms=[(st.noise(300, 50, sx(49), 1, 1.0), 0.7)]), outline=0.4)
    st.img.alpha_composite(tinted(hm["dark"], (8, 8, 9), 0.92))
    put(st, hm["sill"], TIMBER, shade(st, hm["sill"], base=130, bev=0.4, bev_k=1.0))

    # The Dead Field: leaning headstones, the open grave with its spoil heap and the shovel left in it.
    gm = st.m()
    for kind, x, w, h, lean in (("cross", 92, 9, 17, -0.22), ("round", 108, 8, 13, 0.18),
                                ("broken", 166, 9, 10, -0.1), ("round", 182, 7, 11, -0.3),
                                ("cross", 812, 8, 15, 0.25), ("round", 828, 9, 12, -0.12),
                                ("round", 866, 7, 10, 0.3)):
        gravestone(st, gm, kind, x, BASE - 1, w, h, lean)
    # A toppled headstone by the pit.
    st.poly(gm, rot([(118, BASE), (118, BASE - 4), (130, BASE - 4), (130, BASE)], 118, BASE, 0.08))
    spoil = st.m()
    st.poly(spoil, [(136, BASE + 1), (139, BASE - 6), (145, BASE - 9), (152, BASE - 7), (157, BASE - 2),
                    (159, BASE + 1)])
    pit = st.m()
    st.poly(pit, [(116, BASE - 0.5), (136, BASE - 0.5), (138, BASE + 3.5), (113, BASE + 3.5)])
    tools = st.m()
    st.line(tools, [(149, BASE - 7), (154, BASE - 26)], 1.1)
    st.line(tools, [(151.8, BASE - 26.5), (156.4, BASE - 25.3)], 1.0)
    st.poly(tools, [(147, BASE - 9), (151.5, BASE - 7.8), (150.5, BASE - 4), (146.5, BASE - 5)])
    sh = shade(st, gm, base=124, bev=1.0, bev_k=1.4, light=LIGHT,
               terms=[(st.noise(160, 20, sx(50), 2, 1.0), 0.6), st.grain(sx(51), 10)])
    put(st, gm, GRAVE, sh, outline=0.5, outline_col=(4, 5, 5), outline_a=0.7, shadow=(1.5, 0.5, 1.5, 0.6))
    gmoss = mul(gm, st.noise(80, 16, sx(52), 2, 1.0).point(lambda v: int(clamp((v - 132) * 5, 0, 255))))
    st.img.alpha_composite(tinted(gmoss, (34, 46, 28), 0.6))
    put(st, spoil, MUD, shade(st, spoil, base=116, bev=1.5, bev_k=1.0, light=LIGHT,
                              terms=[(dn, 0.6), st.grain(sx(53), 16)]), outline=0.4)
    st.img.alpha_composite(tinted(blur(pit, P(0.3)), (3, 3, 3), 0.95))
    put(st, tools, IRON, shade(st, tools, base=104, bev=0.5, bev_k=1.2))

    # Broken fences along the strip.
    fm = {k: st.m() for k in ("posts", "rails")}
    broken_fence(st, fm["posts"], fm["rails"], random.Random(sx(54)), 304, 358, BASE, missing=(1,))
    broken_fence(st, fm["posts"], fm["rails"], random.Random(sx(55)), 494, 566, BASE, missing=(2,))
    broken_fence(st, fm["posts"], fm["rails"], random.Random(sx(56)), 768, 798, BASE)
    wood_h = streaks(st, sx(57), vertical=False, density=1.6)
    put(st, fm["rails"], WEATHERED, shade(st, fm["rails"], base=114, bev=0.8, bev_k=1.3,
                                          terms=[(wood_h, 0.8), st.grain(sx(58), 8)]), outline=0.5)
    put(st, fm["posts"], WEATHERED, shade(st, fm["posts"], base=108, bev=0.9, bev_k=1.4,
                                          terms=[(wood_v, 0.8), st.grain(sx(59), 8)]), outline=0.5)

    # Lamp posts.
    lm = {k: st.m() for k in ("foot", "iron", "glass", "frame")}
    lights = [lamp_post(st, lm, x, BASE, lean) for x, lean in LAMPS]
    put(st, lm["foot"], STONE, shade(st, lm["foot"], base=110, bev=0.9, bev_k=1.4), outline=0.4)
    put(st, lm["iron"], IRON, shade(st, lm["iron"], base=100, bev=0.7, bev_k=1.5), outline=0.4)

    # Ferns at the feet of things.
    fern = st.m()
    for fx in (12, 70, 196, 226, 300, 420, 478, 574, 690, 716, 756, 884, 944, 1000):
        fx += rnd.uniform(-3, 3)
        for _ in range(rnd.randint(4, 7)):
            a = rnd.uniform(-1.2, 1.2)
            ln = rnd.uniform(5, 9)
            ex, ey = fx + math.sin(a) * ln, GROUND_Y + 3 - math.cos(a) * ln * 0.7
            st.line(fern, [(fx, GROUND_Y + 4), ((fx + ex) / 2, ey - 1.5), (ex, ey + 1)], 1.3)
    # The needle crowns and ferns: each bough lit on its upper edge, fine needle texture, darker below.
    nt = st.noise(300, 50, sx(60), octaves=2, amp=1.0)
    hg = blur(lh, P(0.6))
    sh = shade(st, leaf, base=116, bev=3.0, bev_k=0.9, light=LIGHT, top=8, bottom=-22, y0=-10, y1=80,
               terms=[(bevel(hg, P(1.0), 1.5, light=LIGHT), 0.9), (bevel(nt, P(0.5), 1.2, light=LIGHT), 0.6),
                      (nt, 0.4), st.grain(sx(61), 10)])
    put(st, leaf, NEEDLES, sh, outline=0.5, outline_col=(2, 4, 4), outline_a=0.7, shadow=(2, 3, 3, 0.5))
    put(st, fern, FERN, shade(st, fern, base=120, bev=0.5, bev_k=1.2, terms=[(nt, 0.5)]))

    # Contact shadows of things standing on the strip.
    solid = st.m()
    for mm in (fm["posts"], lm["foot"], gm, spoil, hm["plinth"], bark):
        solid = ImageChops.lighter(solid, mm)
    foot = mul(solid, profile_v(st.size, P(BASE - 8), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.8), (0, 0, 0)))

    # Light: a cold grey-green ambient, the moon's sheen from above, warm pools round lamps and windows.
    pools = []
    for gx, gy in lights:
        pools.append((radial(st, gx, gy + 20, 46, 48, 22), WINDOW, 0.75))
        pools.append((radial(st, gx, gy, 16, 14, 8), WINDOW, 0.5))
    win_pool = blur(grow(hm["lit"], P(3)), P(8))
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (1 - u) ** 0.8)
    lt = light_rgb(st, (104, 114, 114), pools + [(win_pool, WINDOW, 0.9), (key, (40, 46, 44), 0.5)])
    st.img = light_mult(st.img, lt)
    # Lit windows: warm glass behind the leading, a soft glow onto the wall.
    wsh = shade(st, hm["lit"], base=170, bev=1.2, bev_k=0.6, top=30, bottom=-10, y0=60, y1=100,
                terms=[st.grain(sx(62), 16)])
    st.img.alpha_composite(material(hm["lit"], [(0, (110, 50, 14)), (128, (210, 130, 50)), (200, (250, 190, 100)),
                                                (255, (255, 226, 160))], wsh))
    st.img.alpha_composite(tinted(mul(hm["mullion"], hm["lit"]), (30, 16, 8), 0.9))
    st.img.alpha_composite(tinted(blur(hm["lit"], P(5)), WINDOW, 0.16))
    # Lanterns: glass, frame, the flame's core and a warm haze in the fog.
    gl = shade(st, lm["glass"], base=196, bev=1.0, bev_k=0.8, top=40, bottom=-10, y0=36, y1=50)
    st.img.alpha_composite(material(lm["glass"], [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 206, 120)),
                                                  (255, (255, 238, 196))], gl))
    st.img.alpha_composite(material(lm["frame"], IRON, shade(st, lm["frame"], base=96, bev=0.7, bev_k=1.2)))
    a = st.img.getchannel("A")
    for gx, gy in lights:
        st.img = add_light(st.img, radial(st, gx, gy, 1.8, 2.6, 1), (255, 230, 170), 0.8)
        st.img = add_light(st.img, mul(radial(st, gx, gy, 14, 13, 7), a), WINDOW, 0.25)
        st.img.alpha_composite(tinted(radial(st, gx, gy, 13, 12, 9), WINDOW, 0.14))
    # Low fog drifting across the strip and round the trunks.
    fog = wisps(st, sx(63), GROUND_Y - 22, GROUND_Y + 8, cells=5, k=2.4, cut=112)
    st.img.alpha_composite(tinted(fog, FOG, 0.26))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Silverpine: floor

ROAD_TOP = 25.5         # the road's back edge (stage 113.5)
ROAD_BOT = 55           # its front edge (stage 143)


def blades(st, m, rnd, n, y0, y1, l0, l1, w=0.55, clear=3):
    """Grass blades rooted between rows y0..y1, longer toward the front; none rooted within `clear` of the seam."""
    for _ in range(n):
        bx = rnd.uniform(clear, st.W - clear)
        by = rnd.uniform(y0, y1)
        ln = rnd.uniform(l0, l1) * (0.7 + 0.6 * (by - y0) / max(1, y1 - y0))
        a = rnd.uniform(-0.55, 0.55)
        st.line(m, [(bx, by), (bx + ln * math.sin(a) * 0.5, by - ln * 0.55),
                    (bx + ln * math.sin(a), by - ln * math.cos(a))], w)


def fern(st, m, rnd, x, y, size, n=6):
    """A fern clump: arched fronds from one root, each with a row of leaflets down both sides."""
    for _ in range(n):
        a = rnd.uniform(-1.25, 1.25)
        ln = size * rnd.uniform(0.7, 1.05)
        pts = []
        for k in range(7):
            u = k / 6
            pts.append((x + math.sin(a) * ln * u, y - math.cos(a) * ln * u * 0.75 + ln * 0.45 * u * u * abs(a)))
        st.line(m, pts, 0.8)
        for k in range(1, 6):
            (px, py), (qx, qy) = pts[k], pts[k + 1]
            l2 = ln * 0.22 * (1 - k / 7)
            dx, dy = qx - px, qy - py
            d = math.hypot(dx, dy) or 1
            nx, ny = -dy / d, dx / d
            for sgn in (-1, 1):
                st.line(m, [(px, py), (px + (nx * sgn + dx / d * 0.6) * l2, py + (ny * sgn + dy / d * 0.6) * l2)],
                        0.65)


def root(st, m, rnd, x, y, length, w, ang, flat=0.45):
    """A pine root snaking out across the ground: a tapering polyline (flat squashes it into the ground plane)."""
    pts = [(x, y)]
    for k in range(int(length / 3)):
        ang += rnd.uniform(-0.3, 0.3)
        x += math.cos(ang) * 3
        y += math.sin(ang) * 3 * flat
        pts.append((x, y))
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        st.line(m, [a, b], max(0.6, w * (1 - 0.8 * i / len(pts))))


def make_silverpine_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(70))
    # The opaque ground: dark moss from row 22 down.
    g = st.m()
    st.rect(g, -2, FLOOR_LIP - 1.5, W + 2, 132)
    gn = st.noise(40, 8, sx(71), octaves=3, amp=0.9)
    gv = streaks(st, sx(72), vertical=True, density=3.0)
    sh = shade(st, g, base=112, bev=0, top=10, bottom=-22, y0=FLOOR_LIP, y1=128,
               terms=[(gn, 0.8), (gv, 0.2), st.grain(sx(73), 12)])
    put(st, g, MOSS, sh, shadow=(0, -2, 3, 0.6))

    # The road: dark mud with ragged mossy edges, wheel ruts holding water, needles, stones and roots.
    ctrl_b = [(x, ROAD_TOP + wave(W, x, [(1.2, 3, 0.5)])) for x in range(0, W + 1, 32)]
    ctrl_f = [(x, ROAD_BOT + wave(W, x, [(1.6, 2, 1.0)])) for x in range(0, W + 1, 32)]
    back = jagged(random.Random(sx(74)), ctrl_b, rounds=4, amp=1.3)
    front = jagged(random.Random(sx(75)), ctrl_f, rounds=4, amp=1.6)
    back[-1] = (W, back[0][1])
    front[-1] = (W, front[0][1])
    road = st.m()
    st.poly(road, back + front[::-1])
    road = blur(road, P(0.6))
    dn = st.noise(60, 10, sx(76), octaves=3, amp=0.9)
    pits = pebbles(st, sx(77), 240, ROAD_TOP, ROAD_BOT, 0.4, 1.0)
    sh = shade(st, road, base=122, bev=1.2, bev_k=0.8, top=10, bottom=-8, y0=ROAD_TOP, y1=ROAD_BOT,
               terms=[(dn, 0.8), st.grain(sx(78), 10), (bevel(pits, P(0.6), 1.2), 0.6),
                      (streaks(st, sx(79), False, 3.0), 0.4)])
    put(st, road, MUD, sh)
    # Damp: darker wet patches through the mud.
    wet = mul(road, st.noise(16, 4, sx(80), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 124) * 4, 0, 200))))
    st.img.alpha_composite(tinted(blur(wet, P(1)), (10, 10, 9), 0.5))
    # Ruts with standing water: dark grooves; the water takes a dim grey-green sheen of the sky.
    for y, t in ((30.0, 2.2), (50.0, 3.0)):
        rut = st.m()
        pts = [(x, y + wave(W, x, [(0.5, 4, y)])) for x in range(-4, W + 5, 16)]
        st.line(rut, pts, t)
        rut = blur(rut, P(0.5))
        st.img.alpha_composite(tinted(rut, (6, 6, 6), 0.8))
        water = mul(rut, st.noise(10, 2, sx(81) + int(y), octaves=2, amp=1.0).point(
            lambda v: int(clamp((v - 128) * 5, 0, 255))))
        st.img.alpha_composite(tinted(water, (40, 48, 47), 0.75))
        st.img = add_light(st.img, mul(blur(sub(water, offset(water, 0, P(0.8))), P(0.3)), water), (40, 48, 46), 0.4)
        lip = sub(offset(rut, 0, P(t * 0.7)), rut)
        st.img.alpha_composite(tinted(blur(lip, P(0.4)), (84, 76, 64), 0.3))
    # Puddles between the ruts, a pale sky sheen on the far edge of each.
    pud = st.m()
    for (px, py, rx, ry) in ((92, 41, 16, 2.6), (236, 45, 11, 2.0), (388, 39, 18, 2.8), (470, 46, 8, 1.6)):
        st.ellipse(pud, px, py, rx, ry)
    pud = blur(pud, P(0.5))
    st.img.alpha_composite(tinted(pud, (18, 22, 22), 0.85))
    st.img = add_light(st.img, mul(pud, profile_v(st.size, P(36), P(50), lambda u: 255 * (1 - u))), (40, 48, 46),
                       0.7)
    st.img = add_light(st.img, mul(blur(sub(pud, offset(pud, 0, P(0.8))), P(0.3)), pud), (60, 70, 66), 0.6)
    st.img.alpha_composite(tinted(blur(sub(offset(pud, 0, P(0.9)), pud), P(0.4)), (70, 64, 54), 0.3))

    # Stones half sunk in the mud, the biggest under the feet line.
    stn = st.m()
    for _ in range(36):
        x = rnd.uniform(6, W - 6)
        y = rnd.uniform(ROAD_TOP + 3, ROAD_BOT - 2)
        r = rnd.uniform(0.8, 2.4) * (1.6 if 32 < y < 40 else 1.0)
        pts = []
        for k in range(9):
            a = k * 2 * math.pi / 9
            q = rnd.uniform(0.8, 1.05)
            pts.append((x + math.cos(a) * r * 1.4 * q, y + math.sin(a) * r * 0.8 * q))
        st.poly(stn, pts)
    st.img.alpha_composite(tinted(scale_l(blur(offset(stn, P(0.3), P(0.6)), P(0.6)), 0.8), (3, 3, 3)))
    put(st, stn, STONE, shade(st, stn, base=112, bev=1.0, bev_k=1.2, light=LIGHT,
                              terms=[st.grain(sx(82), 14), (st.noise(200, 12, sx(83), octaves=1, amp=1.0), 0.5)]))
    smoss = mul(stn, profile_v(st.size, 0, P(128), lambda u: 255))
    smoss = mul(smoss, st.noise(120, 14, sx(84), 2, 1.0).point(lambda v: int(clamp((v - 136) * 5, 0, 255))))
    st.img.alpha_composite(tinted(smoss, (34, 44, 26), 0.6))

    # Roots: pine roots snaking out of the verges across the road, worn pale on top.
    rm = st.m()
    rr = random.Random(sx(85))
    for (x, y, ln, w, ang) in ((36, ROAD_TOP - 1, 30, 2.4, 1.0), (150, ROAD_TOP, 18, 1.8, 0.8),
                               (206, ROAD_BOT + 1, 26, 2.2, -0.9), (300, ROAD_TOP - 1, 40, 2.6, 0.75),
                               (420, ROAD_BOT, 22, 1.8, -2.3), (470, ROAD_TOP - 1, 18, 1.6, 2.4)):
        root(st, rm, rr, x, y, ln, w * 1.4, ang, flat=0.75)
        root(st, rm, rr, x + 3, y + 1, ln * 0.5, w * 0.8, ang - 0.7, flat=0.6)
    st.img.alpha_composite(tinted(scale_l(blur(offset(rm, P(0.5), P(1.0)), P(0.9)), 0.9), (2, 2, 2)))
    put(st, rm, WEATHERED, shade(st, rm, base=172, bev=0.7, bev_k=1.0, light=LIGHT,
                            terms=[(streaks(st, sx(86), False, 3.0), 0.6), st.grain(sx(87), 10)]),
        outline=0.4, outline_col=(4, 4, 4), outline_a=0.7)

    # Moss cushions over the front band: soft lumps catching the light on their upper edges.
    cush = st.noise(56, 26, sx(95), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 124) * 4, 0, 255)))
    cush = mul(cush, profile_v(st.size, P(ROAD_BOT + 2), P(ROAD_BOT + 8), lambda u: 255 * u))
    put(st, cush, MOSS, shade(st, cush, base=128, bev=1.4, bev_k=1.4, light=LIGHT,
                              terms=[st.grain(sx(96), 18), (gn, 0.5)]))

    # Needles: drifts of fallen pine needles over the road's edges and the front band.
    nd = st.m()
    for _ in range(2600):
        x = rnd.uniform(2, W - 2)
        y = rnd.uniform(ROAD_TOP - 2, 126)
        if ROAD_TOP + 5 < y < ROAD_BOT - 4 and rnd.random() < 0.6:
            continue
        a = rnd.uniform(0, math.pi)
        ln = rnd.uniform(1.4, 2.6) * (1 + (y - 30) / 160)
        st.line(nd, [(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln * 0.45)], 0.42)
    put(st, nd, NEEDLE_LITTER, shade(st, nd, base=168, bev=0, terms=[(gn, 0.6), st.grain(sx(88), 28)]))

    # Grass, the back verge (its tips poke up over the transparent rows) and the front one, then ferns.
    bl = st.m()
    blades(st, bl, rnd, 1000, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6)
    blades(st, bl, rnd, 600, ROAD_BOT - 1, ROAD_BOT + 5, 3, 6.5, 0.6)
    blades(st, bl, rnd, 260, ROAD_BOT + 6, 128, 4, 8, 0.7)
    fm = st.m()
    for (x, y, sz) in ((60, FLOOR_LIP + 2, 9), (178, FLOOR_LIP + 1.5, 7), (330, FLOOR_LIP + 2, 10),
                       (486, FLOOR_LIP + 1.5, 7), (110, ROAD_BOT + 9, 14), (262, ROAD_BOT + 13, 16),
                       (404, ROAD_BOT + 10, 14), (30, 98, 20), (196, 108, 22), (352, 102, 20), (470, 114, 22)):
        fern(st, fm, rnd, x, y, sz, n=rnd.randint(5, 8))
    bsh = shade(st, bl, base=122, bev=0.4, bev_k=1.0, top=18, bottom=-20, y0=FLOOR_LIP - 6, y1=128,
                terms=[(gn, 0.7), st.grain(sx(89), 16)])
    put(st, bl, MOSS, bsh)
    put(st, fm, FERN, shade(st, fm, base=146, bev=0.4, bev_k=1.0, top=14, bottom=-14, y0=FLOOR_LIP - 10, y1=128,
                            terms=[st.grain(sx(90), 14)]), outline=0.3, outline_col=(2, 4, 3), outline_a=0.5)

    # The front band: big roots, stones and pine cones in the moss, all kept dim.
    fr = st.m()
    for (x, y, ln, w, ang) in ((20, 70, 46, 5.6, 0.15), (240, 84, 54, 6.2, -0.1), (380, 74, 40, 5.2, 0.3)):
        root(st, fr, rr, x, y, ln, w, ang)
        root(st, fr, rr, x + ln * 0.3, y + 1, ln * 0.4, w * 0.5, ang + 0.9)
    put(st, fr, WEATHERED, shade(st, fr, base=178, bev=0.8, bev_k=1.0, light=LIGHT,
                            terms=[(streaks(st, sx(91), False, 3.0), 0.6)]),
        outline=0.4, outline_col=(3, 3, 3), outline_a=0.7, shadow=(0.8, 1.2, 1.4, 0.7))
    stones = pebbles(st, sx(92), 26, WALK_Y + 2, 124, 1.4, 3.4)
    put(st, stones, STONE, shade(st, stones, base=104, bev=1.0, bev_k=1.4, light=LIGHT,
                                 terms=[st.grain(sx(93), 12)]), shadow=(0.8, 1.0, 1.2, 0.7))
    cones = st.m()
    scales = st.m()
    for _ in range(14):
        cx, cy = rnd.uniform(6, W - 6), rnd.uniform(ROAD_BOT + 4, 122)
        s = 1.2 + (cy - 60) / 70
        a = rnd.uniform(-0.6, 0.6)
        pts = rot([(cx - 3.6 * s, cy), (cx - 2.6 * s, cy - 1.7 * s), (cx + 0.4 * s, cy - 2.2 * s),
                   (cx + 3.0 * s, cy - 1.2 * s), (cx + 3.8 * s, cy), (cx + 3.0 * s, cy + 1.2 * s),
                   (cx + 0.4 * s, cy + 2.2 * s), (cx - 2.6 * s, cy + 1.7 * s)], cx, cy, a)
        st.poly(cones, pts)
        for k in range(4):
            xx = cx - 2.4 * s + k * 1.6 * s
            st.line(scales, rot([(xx, cy - 1.9 * s), (xx + 0.9 * s, cy), (xx, cy + 1.9 * s)], cx, cy, a), 0.4)
    put(st, cones, CONE, shade(st, cones, base=120, bev=1.0, bev_k=1.5, light=LIGHT),
        outline=0.3, outline_col=(6, 4, 3), outline_a=0.7, shadow=(0.6, 0.8, 1.0, 0.7))
    st.img.alpha_composite(tinted(mul(scales, cones), (12, 8, 5), 0.7))

    # Light: a cold, flat ambient with a soft key on the road; the front falls into shadow for the intents.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (90, 100, 102), [(key, (96, 100, 96), 0.9)])
    st.img = light_mult(st.img, lt)
    # Mist lying in the hollows along the road's back edge.
    a = st.img.getchannel("A")
    mist = mul(wisps(st, sx(94), FLOOR_LIP - 2, ROAD_TOP + 10, cells=4, k=2.0, cut=114), a)
    st.img.alpha_composite(tinted(mist, FOG, 0.22))
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, a), (3, 4, 5), 0.52))
    return st.finish(transparent=True)


JOBS = [
    ("silverpine_far", make_silverpine_far),
    ("silverpine_mid", make_silverpine_mid),
    ("silverpine_floor", make_silverpine_floor),
]
