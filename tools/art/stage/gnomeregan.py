"""Gnomeregan (#60): the irradiated gnome city under Dun Morogh, a hall of riveted steel and machinery.

Layer             Size      y    Speed  Contents
gnomeregan_far    1024x128   0   0.25   opaque: riveted steel wall panels with rust and grime, a top I-beam, lattice
                                        girder columns, a pipe bundle with flanges and drops, pressure gauges, two
                                        big meshing cogwheels (the landmark, x 170..315) and a third gear, louvred
                                        vents leaking a faint green glow, warning-stripe plates and four pendant
                                        sodium lamps with warm pools. Its bottom 24 rows hide behind mid.
gnomeregan_mid    1024x128   0   0.6    transparent: a strip of riveted metal decking (y 104+), pipe runs with
                                        valve wheels and elbows, a broken gnome robot, toxic-waste drums with small
                                        green ooze glows, metal crates, a control panel with tiny lights, a copper
                                        boiler with a smokestack, and hanging cables.
gnomeregan_floor   512x128  88   1.0    transparent rows 0..20, then a steel lip and yellow-black hazard edging, a
                                        bar-grate walkway between riveted frame plates (under the feet line) with a
                                        puddle of green ooze on one solid plate, a front hazard edge and dark
                                        riveted deck plates that darken toward the front, where the intents sit.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

# ---------------------------------------------------------------- materials and lights

STEEL = [(0, (4, 5, 8)), (50, (17, 20, 26)), (100, (38, 43, 52)), (128, (54, 60, 70)), (165, (80, 88, 98)),
         (205, (120, 128, 136)), (240, (172, 178, 182)), (255, (218, 222, 224))]
STEEL_DARK = [(0, (3, 4, 6)), (60, (14, 16, 21)), (128, (36, 40, 48)), (180, (64, 70, 78)), (230, (110, 116, 122)),
              (255, (168, 172, 176))]
GEAR_BRASS = [(0, (10, 7, 3)), (60, (40, 29, 12)), (128, (92, 70, 30)), (180, (142, 112, 54)),
              (225, (196, 166, 102)), (255, (236, 218, 166))]
HAZARD = [(0, (12, 9, 2)), (60, (54, 40, 8)), (128, (118, 90, 18)), (180, (160, 126, 36)), (230, (204, 176, 84)),
          (255, (236, 220, 150))]
BLACK_PAINT = [(0, (3, 3, 4)), (128, (16, 16, 18)), (200, (40, 40, 42)), (255, (80, 80, 82))]
DRUM = [(0, (8, 8, 3)), (60, (30, 30, 12)), (128, (70, 68, 28)), (180, (108, 104, 48)), (230, (156, 150, 90)),
        (255, (200, 196, 140))]
OOZE = [(0, (3, 12, 3)), (70, (14, 44, 10)), (128, (34, 92, 18)), (180, (70, 150, 34)), (225, (104, 168, 62)),
        (255, (160, 210, 128))]
DIAL = [(0, (30, 28, 22)), (128, (110, 104, 86)), (200, (150, 144, 120)), (255, (190, 184, 160))]
VALVE_RED = [(0, (14, 3, 2)), (60, (46, 10, 6)), (128, (96, 24, 14)), (180, (140, 46, 26)), (230, (190, 96, 66)),
             (255, (230, 170, 140))]

SODIUM = (255, 192, 110)     # the hall's lamps
GLOW = (96, 230, 70)         # radiation

# ---------------------------------------------------------------- helpers


def cyl(q):
    """Cylinder light across a pipe (q 0..1, lit from above or the left): a soft body, a narrow sheen, a dark far edge."""
    return (128 + 44 * math.sin(math.pi * clamp(q * 1.2)) - 62 * smoothstep(0.55, 1.0, q)
            + 52 * math.exp(-((q - 0.27) / 0.08) ** 2))


def rows_profile(st, spans, fn=cyl):
    """L image: rows inside each (y0, y1) span (tile texels) follow fn(q), 128 elsewhere."""
    col = Image.new("L", (1, st.H * S), 128)
    p = col.load()
    for y in range(st.H * S):
        t = (y + 0.5) / S
        for y0, y1 in spans:
            if y0 <= t < y1:
                p[0, y] = int(clamp(fn((t - y0) / (y1 - y0)), 0, 255))
    return col.resize(st.size)


def cols_profile(st, spans, fn=cyl):
    """L image: columns inside each (x0, x1) span (tile texels, wrapping) follow fn(q), 128 elsewhere."""
    row = Image.new("L", (st.W * S, 1), 128)
    p = row.load()
    for xx in range(st.W * S):
        u = (xx + 0.5) / S
        for x0, x1 in spans:
            d = (u - x0) % st.W
            if d < x1 - x0:
                p[xx, 0] = int(clamp(fn(d / (x1 - x0)), 0, 255))
    return st.tile(row.resize((st.W * S, st.H * S)))


def rivet_row(st, m, x0, x1, y, step, r=0.8):
    n = max(1, int(round((x1 - x0) / step)))
    for k in range(n + 1):
        st.ellipse(m, x0 + (x1 - x0) * k / n, y, r, r)


def gear(st, body, hub, cx, cy, r, teeth, depth, rot=0.0, spokes=5):
    """A cogwheel into `body` (teeth, rim and spokes, with the holes between the spokes cut out) and `hub`."""
    pts = []
    pitch = 2 * math.pi / teeth
    ri = r - depth
    for i in range(teeth):
        a = rot + i * pitch
        for rr, da in ((ri, -0.30), (r, -0.17), (r, 0.17), (ri, 0.30)):
            pts.append((cx + rr * math.cos(a + da * pitch), cy + rr * math.sin(a + da * pitch)))
    st.poly(body, pts)
    rim_in = ri - max(3.0, r * 0.14)
    st.ellipse(body, cx, cy, rim_in, rim_in, fill=0)
    hr = max(4.0, r * 0.26)
    st.ellipse(body, cx, cy, hr + 2.5, hr + 2.5)
    for k in range(spokes):
        a = rot * 0.5 + k * 2 * math.pi / spokes
        st.line(body, [(cx, cy), (cx + (rim_in + 1) * math.cos(a), cy + (rim_in + 1) * math.sin(a))],
                max(2.4, r * 0.13))
    st.ellipse(hub, cx, cy, hr, hr)


def valve_wheel(st, m, cx, cy, r):
    st.ellipse(m, cx, cy, r, r)
    st.ellipse(m, cx, cy, r - 1.5, r - 1.5, fill=0)
    for k in range(3):
        a = k * math.pi / 3 + 0.3
        st.line(m, [(cx - r * math.cos(a), cy - r * math.sin(a)), (cx + r * math.cos(a), cy + r * math.sin(a))], 1.0)
    st.ellipse(m, cx, cy, 1.8, 1.8)


def gauge(st, masks, cx, cy, r, ang):
    st.ellipse(masks["bezel"], cx, cy, r, r)
    st.ellipse(masks["face"], cx, cy, r - 1.2, r - 1.2)
    st.line(masks["needle"], [(cx, cy), (cx + (r - 2) * math.cos(ang), cy + (r - 2) * math.sin(ang))], 0.6)
    for k in range(5):
        a = math.pi * (0.8 + 0.35 * k)
        st.line(masks["needle"], [(cx + (r - 1.6) * math.cos(a), cy + (r - 1.6) * math.sin(a)),
                                  (cx + (r - 2.6) * math.cos(a), cy + (r - 2.6) * math.sin(a))], 0.35)


def put_gauges(st, masks):
    put(st, masks["bezel"], GEAR_BRASS, shade(st, masks["bezel"], base=130, bev=1.0, bev_k=1.6), outline=0.5)
    put(st, masks["face"], DIAL, shade(st, masks["face"], base=150, bev=1.0, bev_k=-0.8))
    st.img.alpha_composite(tinted(masks["needle"], (40, 10, 8), 0.95))


def hazard_mask(st, x0, y0, x1, y1, period=6.0, slant=1.0):
    """Diagonal stripes clipped to a rectangle (the yellow half; the plate itself is the black)."""
    m = st.m()
    h = y1 - y0
    x = x0 - h * slant - period
    while x < x1 + period:
        st.poly(m, [(x, y1), (x + period / 2, y1), (x + period / 2 + h * slant, y0), (x + h * slant, y0)])
        x += period
    box = st.rect(st.m(), x0, y0, x1, y1)
    return mul(m, box)


def cable(st, m, p0, p1, sag, w):
    pts = []
    for i in range(21):
        u = i / 20
        pts.append((p0[0] + (p1[0] - p0[0]) * u, p0[1] + (p1[1] - p0[1]) * u + sag * 4 * u * (1 - u)))
    st.line(m, pts, w)


def lit_alpha(st, m):
    """m limited to what is painted already (glows on transparent layers only land on the art)."""
    return mul(m, st.img.getchannel("A"))


# ---------------------------------------------------------------- Gnomeregan: far

GN_LAMPS = [(118, 36), (352, 34), (640, 36), (902, 34)]
GN_COLUMNS = [34, 472, 768]
GN_VENTS = [(548, 50, 596, 82), (926, 58, 954, 78)]


def make_gnomeregan_far():
    st = Strip(1024, 128)
    W = st.W

    # Riveted steel panels in staggered rows, each with its own tone, grime toward its foot, drips and rust.
    panels = st.m()
    tones = st.m()
    rivets = st.m()
    rnd = random.Random(1901)
    bands = [(11, 44), (44, 78), (78, 128)]
    for ri, (y0, y1) in enumerate(bands):
        pw = 64 if ri != 1 else W / 13
        off = 18 + (ri % 2) * 24
        for k in range(-1, int(round(W / pw)) + 1):
            x0 = k * pw + off
            st.rect(panels, x0 + 0.8, y0 + 0.8, x0 + pw - 0.8, y1 - 0.8)
            st.rect(tones, x0, y0, x0 + pw, y1, fill=int(128 + rnd.uniform(-22, 22)))
            rivet_row(st, rivets, x0 + 3, x0 + pw - 3, y0 + 2.6, 7.5, 0.75)
            rivet_row(st, rivets, x0 + 3, x0 + pw - 3, y1 - 2.6, 7.5, 0.75)
    grime = rows_profile(st, bands, lambda q: 140 - 40 * q ** 1.5)
    drips = streaks(st, 1902, vertical=True, density=1.3)
    big = st.noise(10, 2, 1903, octaves=2, amp=0.9)
    sh = flat(st.size, 118)
    sh = add_signed(sh, bevel(panels, P(1.4), 1.3), 1.0)
    sh = add_signed(sh, tones, 0.8)
    sh = add_signed(sh, grime, 0.8)
    sh = add_signed(sh, drips, 0.5)
    sh = add_signed(sh, big, 0.6)
    sh = add_signed(sh, st.grain(1904, 6))
    st.img = material(st.m(255), STEEL_DARK, flat(st.size, 70))
    st.img.alpha_composite(material(panels, STEEL, sh))
    rust_n = st.noise(34, 5, 1905, octaves=4, amp=1.0)
    rust = mul(rust_n.point(lambda v: int(clamp((v - 146) * 5, 0, 255))), panels)
    st.img.alpha_composite(tinted(blur(rust, P(0.8)), (70, 36, 16), 0.45))
    put(st, rivets, STEEL, shade(st, rivets, base=136, bev=0.6, bev_k=1.8))

    # Vents: a recessed dark box with louvres, a faint green glow inside.
    vent_in = st.m()
    vent_frame = st.m()
    louvres = st.m()
    for x0, y0, x1, y1 in GN_VENTS:
        st.rect(vent_frame, x0 - 3, y0 - 3, x1 + 3, y1 + 3)
        st.rect(vent_in, x0, y0, x1, y1)
        y = y0 + 1.5
        while y < y1 - 1:
            st.poly(louvres, [(x0, y), (x1, y), (x1, y + 3.0), (x0, y + 2.4)])
            y += 4.2
    put(st, vent_frame, STEEL, shade(st, vent_frame, base=124, bev=1.2, bev_k=1.6), shadow=(2, 2, 2.5, 0.7))
    st.img.alpha_composite(tinted(vent_in, (4, 10, 6)))
    put(st, louvres, STEEL_DARK, shade(st, louvres, base=78, bev=0.6, bev_k=1.2, top=10, bottom=-30, y0=50, y1=82))

    # Warning-stripe plates: below the big vent, on two columns' feet, beside the gear.
    plates = st.m()
    stripes = st.m()
    for x0, y0, x1, y1 in ((544, 86, 600, 94), (352, 84, 390, 92), (840, 86, 888, 93), (6, 70, 26, 80)):
        st.rect(plates, x0, y0, x1, y1)
        stripes = ImageChops.lighter(stripes, hazard_mask(st, x0 + 1, y0 + 1, x1 - 1, y1 - 1, 6.0))
    put(st, plates, BLACK_PAINT, shade(st, plates, base=130, bev=0.8, bev_k=1.4), shadow=(1.5, 1.5, 1.5, 0.6))
    put(st, stripes, HAZARD, shade(st, stripes, base=118, bev=0, terms=[(st.noise(40, 3, 1906, 2, 0.8), 0.6)]))

    # Cogwheels: the landmark pair behind the slots at floor 1, a third far down the hall.
    body = st.m()
    hub = st.m()
    gear(st, body, hub, 268, 64, 47, 22, 6, rot=0.05, spokes=6)
    gear(st, body, hub, 199, 28, 28, 13, 5, rot=0.32, spokes=4)
    gear(st, body, hub, 700, 70, 31, 15, 5, rot=0.2, spokes=5)
    st.img.alpha_composite(tinted(scale_l(blur(offset(body, P(3), P(3)), P(3.5)), 0.8), (0, 0, 0)))
    face = st.m()
    for cx, cy, r in ((268, 64, 47 - 6 - 6.6), (199, 28, 28 - 5 - 3.9), (700, 70, 31 - 5 - 4.3)):
        st.ellipse(face, cx, cy, r, r)
    gn = st.noise(60, 8, 1907, octaves=3, amp=0.8)
    sh = shade(st, body, base=118, bev=2.0, bev_k=1.5, terms=[(gn, 0.6), st.grain(1908, 8),
                                                             (bevel(face, P(1.2), 1.0, light=(0.6, 0.8)), 0.8)])
    put(st, body, GEAR_BRASS, sh, outline=0.8, outline_col=(6, 5, 3))
    put(st, hub, STEEL, shade(st, hub, base=130, bev=1.6, bev_k=1.6), outline=0.6)
    bolts = st.m()
    for cx, cy in ((268, 64), (199, 28), (700, 70)):
        st.ellipse(bolts, cx, cy, 2.0, 2.0)
    put(st, bolts, STEEL, shade(st, bolts, base=150, bev=0.8, bev_k=2.0))

    # Lattice girder columns: two flanges with a zigzag web, riveted at the joints.
    flanges = st.m()
    web = st.m()
    joints = st.m()
    for cx in GN_COLUMNS:
        st.rect(flanges, cx - 10, 11, cx - 6, 128)
        st.rect(flanges, cx + 6, 11, cx + 10, 128)
        y = 12
        k = 0
        while y < 128:
            a, b = (cx - 7, cx + 7) if k % 2 == 0 else (cx + 7, cx - 7)
            st.line(web, [(a, y), (b, y + 14)], 2.2)
            st.ellipse(joints, a + (1.5 if a < cx else -1.5), y, 1.0, 1.0)
            y += 14
            k += 1
    cols = ImageChops.lighter(flanges, web)
    st.img.alpha_composite(tinted(scale_l(blur(offset(cols, P(3), P(2)), P(3)), 0.75), (0, 0, 0)))
    put(st, web, STEEL_DARK, shade(st, web, base=128, bev=0.8, bev_k=1.6))
    fl = cols_profile(st, [(cx - 10, cx - 6) for cx in GN_COLUMNS] + [(cx + 6, cx + 10) for cx in GN_COLUMNS])
    put(st, flanges, STEEL, shade(st, flanges, base=112, bev=0.8, bev_k=1.0, terms=[(fl, 0.9), st.grain(1909, 6)]))
    put(st, joints, STEEL, shade(st, joints, base=150, bev=0.5, bev_k=2.0))

    # The pipe bundle under the I-beam, drops down the wall, flanges and couplings.
    hp = [(13.0, 19.5, COPPER), (19.8, 24.0, STEEL), (24.2, 26.8, STEEL_DARK)]
    vp = [(400, 406, 13, 128, COPPER), (862, 867, 19, 128, STEEL), (870, 874, 24, 128, STEEL_DARK)]
    allp = st.m()
    for y0, y1, _ in hp:
        st.rect(allp, -2, y0, W + 2, y1)
    for x0, x1, y0, y1, _ in vp:
        st.rect(allp, x0, y0, x1, y1)
    st.img.alpha_composite(tinted(scale_l(blur(offset(allp, P(1.5), P(2.5)), P(2.5)), 0.8), (0, 0, 0)))
    for i, (x0, x1, y0, y1, stops) in enumerate(vp):
        m = st.rect(st.m(), x0, y0, x1, y1)
        put(st, m, stops, shade(st, m, base=124, bev=0, terms=[(cols_profile(st, [(x0, x1)]), 1.0),
                                                                (st.noise(8, 6, 1960 + i, 2, 0.5), 0.5)]))
    for i, (y0, y1, stops) in enumerate(hp):
        m = st.rect(st.m(), -2, y0, W + 2, y1)
        put(st, m, stops, shade(st, m, base=122, bev=0, terms=[(rows_profile(st, [(y0, y1)]), 1.0),
                                                                (st.noise(30, 1, 1912 + i, 2, 0.6), 0.6)]))
    flg = st.m()
    rnd = random.Random(1914)
    for y0, y1, _ in hp:
        x = rnd.uniform(0, 60)
        while x < W:
            st.rect(flg, x, y0 - 0.8, x + 2.6, y1 + 0.8)
            x += rnd.uniform(70, 130)
    for x0, x1, y0, y1, _ in vp:
        st.rect(flg, x0 - 1.2, y0 + 6, x1 + 1.2, y0 + 8.4)
        st.rect(flg, x0 - 1.2, 88, x1 + 1.2, 90.4)
    put(st, flg, STEEL, shade(st, flg, base=134, bev=0.6, bev_k=1.6), outline=0.4)

    # The top I-beam: web, flanges, rivets.
    beam = st.rect(st.m(), -2, 0, W + 2, 11)
    st.img.alpha_composite(tinted(scale_l(blur(offset(beam, 0, P(2.5)), P(2.5)), 0.85), (0, 0, 0)))
    bsh = shade(st, beam, base=110, bev=0, terms=[(rows_profile(st, [(0, 2.5), (8.5, 11)]), 1.0),
                                                  (st.noise(40, 2, 1915, 2, 0.6), 0.5), st.grain(1916, 6)])
    put(st, beam, STEEL, bsh)
    br = st.m()
    rivet_row(st, br, 0, W, 5.5, 12, 0.8)
    put(st, br, STEEL, shade(st, br, base=146, bev=0.5, bev_k=2.0))

    # Gauges on the drops and the wall.
    gm = {k: st.m() for k in ("bezel", "face", "needle")}
    gauge(st, gm, 403, 58, 6.5, -0.6)
    gauge(st, gm, 868, 52, 5.5, -2.3)
    gauge(st, gm, 96, 66, 5.0, -1.2)
    gauge(st, gm, 622, 64, 4.5, -0.2)
    put_gauges(st, gm)

    # Pendant lamps from the I-beam: a cord, a conical shade, a bulb.
    shades = st.m()
    cords = st.m()
    for lx, ly in GN_LAMPS:
        st.line(cords, [(lx, 11), (lx, ly - 5)], 0.8)
        st.poly(shades, [(lx - 2.5, ly - 6), (lx + 2.5, ly - 6), (lx + 8, ly + 1), (lx - 8, ly + 1)])
    st.img.alpha_composite(tinted(cords, (14, 14, 16)))
    put(st, shades, STEEL, shade(st, shades, base=126, bev=1.2, bev_k=1.4, top=26, bottom=-20), outline=0.5)

    # Light: a cold dim ambient, warm pools under the lamps, faint green spill round the vents.
    pools = []
    for lx, ly in GN_LAMPS:
        pools.append((radial(st, lx, ly + 22, 72, 52, 30), SODIUM, 0.9))
        pools.append((radial(st, lx, ly + 6, 22, 16, 9), SODIUM, 0.5))
    for x0, y0, x1, y1 in GN_VENTS:
        pools.append((radial(st, (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) * 0.8, (y1 - y0) * 0.8, 12), GLOW, 0.06))
    st.img = light_mult(st.img, light_rgb(st, (66, 72, 88), pools))
    ceil = profile_v(st.size, 0, P(40), lambda u: 255 * (1 - u) ** 1.6)
    st.img.alpha_composite(tinted(ceil, (3, 4, 8), 0.45))

    # Emissive: bulbs and halos, the glow seeping through the louvres.
    for lx, ly in GN_LAMPS:
        st.img = add_light(st.img, radial(st, lx, ly + 2.5, 3.6, 2.2, 1.0), (255, 226, 170), 0.95)
        st.img = add_light(st.img, radial(st, lx, ly + 4, 13, 9, 7), SODIUM, 0.32)
    gaps = mul(vent_in, invert_l(louvres))
    st.img = add_light(st.img, mul(blur(gaps, P(0.4)), profile_v(st.size, P(48), P(84), lambda u: 70 + 185 * u)), GLOW,
                       0.22)
    for x0, y0, x1, y1 in GN_VENTS:
        st.img = add_light(st.img, radial(st, (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) * 0.6, (y1 - y0) * 0.6, 8),
                           GLOW, 0.10)
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Gnomeregan: mid

GROUND_Y = 104
ROBOT_DX = -136
TOXIC = [(232, 18, 24), (251, 18, 22), (566, 18, 24), (586, 19, 26)]


def drum(st, masks, x, base, w, h, toxic=True):
    """A steel drum: body, ribs, lid; a toxic one has green ooze on the lid and down one side."""
    y0 = base - h
    st.rect(masks["drum"], x, y0, x + w, base)
    for yy in (y0 + h * 0.33, y0 + h * 0.66):
        st.rect(masks["ribs"], x - 0.4, yy - 0.8, x + w + 0.4, yy + 0.8)
    st.rect(masks["ribs"], x - 0.4, y0, x + w + 0.4, y0 + 1.4)
    st.rect(masks["ribs"], x - 0.4, base - 1.4, x + w + 0.4, base)
    if toxic:
        st.ellipse(masks["ooze"], x + w / 2, y0 + 0.6, w / 2 - 1.2, 1.8)
        dx = x + w * 0.3
        st.poly(masks["ooze"], [(dx - 1.6, y0), (dx + 1.6, y0), (dx + 1.0, y0 + h * 0.4), (dx, y0 + h * 0.48),
                                (dx - 1.0, y0 + h * 0.4)])
        # The trefoil hint: a dark circle with three blades on the front.
        cx, cy = x + w / 2, y0 + h * 0.5
        for k in range(3):
            a = -math.pi / 2 + k * 2 * math.pi / 3
            st.poly(masks["sign"], [(cx, cy), (cx + 4 * math.cos(a - 0.5), cy + 4 * math.sin(a - 0.5)),
                                    (cx + 4 * math.cos(a + 0.5), cy + 4 * math.sin(a + 0.5))])


def make_gnomeregan_mid():
    st = Strip(1024, 128)
    W = st.W

    # Hanging cables at the back, from the ceiling.
    back_cables = st.m()
    cable(st, back_cables, (420, -2), (540, -2), 34, 1.4)
    cable(st, back_cables, (436, -2), (520, -2), 22, 1.0)
    cable(st, back_cables, (960, -2), (1090, -2), 28, 1.3)
    cable(st, back_cables, (210, -2), (300, -2), 14, 1.1)
    st.img.alpha_composite(tinted(blur(back_cables, P(0.3)), (10, 10, 12), 0.95))

    # The deck strip: plates with a lit lip and a rivet row.
    deck = st.rect(st.m(), -2, GROUND_Y, W + 2, 132)
    seams = st.m()
    rnd = random.Random(1921)
    x = 0.0
    while x < W:
        st.line(seams, [(x, GROUND_Y + 3), (x, 128)], 0.6)
        x += rnd.uniform(40, 64)
    lip = st.rect(st.m(), -2, GROUND_Y, W + 2, GROUND_Y + 2.4)
    dsh = shade(st, deck, base=112, bev=0, top=10, bottom=-40, y0=GROUND_Y, y1=128,
                terms=[(st.noise(50, 3, 1922, 3, 0.8), 0.6), st.grain(1923, 7)])
    put(st, deck, STEEL, dsh, shadow=(0, -1.5, 3, 0.6))
    put(st, lip, STEEL, shade(st, lip, base=150, bev=0, terms=[(rows_profile(st, [(GROUND_Y, GROUND_Y + 2.4)]), 1.0)]))
    st.img.alpha_composite(tinted(seams, (4, 5, 7), 0.9))
    dr = st.m()
    rivet_row(st, dr, 0, W, GROUND_Y + 4.2, 9, 0.7)
    put(st, dr, STEEL, shade(st, dr, base=140, bev=0.5, bev_k=1.8))

    base = GROUND_Y + 3
    # Pipe runs: two pipes up the wall at the left edge with a valve and an elbow into the deck;
    # a fat single pipe with a big valve further down the hall; the boiler's smokestack.
    vpipes = [(8, 16, -2, base), (24, 30, -2, 84), (830, 840, -2, base), (725, 731, -2, 50)]
    hpipes = [(24, 56, 84, 90)]
    pm = st.m()
    for x0, x1, y0, y1 in vpipes:
        st.rect(pm, x0, y0, x1, y1)
    for x0, x1, y0, y1 in hpipes:
        st.rect(pm, x0, y0, x1, y1)
    st.rect(pm, 50, 84, 56, base)
    st.img.alpha_composite(tinted(scale_l(blur(offset(pm, P(2.5), P(1.5)), P(2.5)), 0.7), (0, 0, 0)))
    vsh = shade(st, pm, base=120, bev=0, terms=[(cols_profile(st, [(a, b) for a, b, _, _ in vpipes] + [(50, 56)]),
                                                 1.0), (st.noise(10, 8, 1924, 2, 0.5), 0.5), st.grain(1925, 6)])
    hmask = st.rect(st.m(), 24, 84, 50, 90)
    hsh = shade(st, hmask, base=120, bev=0, terms=[(rows_profile(st, [(84, 90)]), 1.0)])
    put(st, sub(pm, hmask), COPPER, vsh, outline=0.6, outline_col=(6, 4, 3))
    put(st, hmask, COPPER, hsh)
    elbows = st.m()
    for (cx, cy) in ((27, 87), (53, 87)):
        st.ellipse(elbows, cx, cy, 4.2, 4.2)
    for x0, x1, y0, y1 in vpipes:
        for yy in (28, 58, base - 4):
            if y0 < yy < y1:
                st.rect(elbows, x0 - 1.2, yy, x1 + 1.2, yy + 2.6)
    put(st, elbows, STEEL, shade(st, elbows, base=128, bev=0.9, bev_k=1.6), outline=0.4)
    valves = st.m()
    valve_wheel(st, valves, 12, 70, 7.5)
    valve_wheel(st, valves, 835, 64, 10)
    valve_wheel(st, valves, 53, 98, 4.5)
    put(st, valves, VALVE_RED, shade(st, valves, base=118, bev=0.7, bev_k=1.6), outline=0.6,
        shadow=(2, 2, 1.5, 0.6))

    # The broken robot between the first and second slots: treads, a slumped torso, a lolling head, one arm
    # hanging to the deck, the other torn off with cables trailing.
    rm = {k: st.m() for k in ("tread", "wheels", "torso", "plate", "head", "eye", "arm", "claw", "bolts")}
    st.rect(rm["tread"], 244, base - 14, 294, base)
    st.ellipse(rm["tread"], 244, base - 7, 7, 7)
    st.ellipse(rm["tread"], 294, base - 7, 7, 7)
    for wx in (244, 257, 270, 283, 294):
        st.ellipse(rm["wheels"], wx, base - 7, 4.2, 4.2)
    st.poly(rm["torso"], [(248, base - 13), (292, base - 13), (290, 62), (252, 67)])
    st.poly(rm["plate"], [(258, base - 30), (284, base - 30), (283, 70), (259, 72)])
    for yy in (78, 84, 90):
        st.line(rm["plate"], [(260, yy), (282, yy - 0.8)], 0.01)
    st.ellipse(rm["head"], 251, 58, 12, 10)
    st.rect(rm["head"], 239, 58, 263, 64)
    st.ellipse(rm["eye"], 246, 59, 3.6, 3.4)
    st.poly(rm["arm"], [(247, 66), (253, 70), (245, 86), (239, 83)])
    st.poly(rm["arm"], [(239, 84), (245, 86), (240, base - 5), (234, base - 6)])
    st.rect(rm["arm"], 249, 64, 257, 70)
    st.poly(rm["claw"], [(232, base - 8), (240, base - 8), (242, base), (238, base - 3), (234, base)])
    st.ellipse(rm["arm"], 291, 68, 4.2, 4.2)
    for px, py in ((250, 68), (242, 84.5), (291, 68), (284, base - 18), (256, base - 18)):
        st.ellipse(rm["bolts"], px, py, 2.0 if py in (68, 84.5) else 1.3, 2.0 if py in (68, 84.5) else 1.3)
    st.line(rm["arm"], [(262, 49), (264, 42), (270, 41)], 1.0)
    for k in rm:   # drawn round x 232..306, then moved (with wrap, so the tile stays periodic) into its gap
        rm[k] = ImageChops.offset(rm[k], P(ROBOT_DX), 0)
    solid = ImageChops.lighter(ImageChops.lighter(rm["tread"], rm["torso"]), rm["head"])
    st.img.alpha_composite(tinted(scale_l(blur(offset(solid, P(3), P(1)), P(3)), 0.8), (0, 0, 0)))
    put(st, rm["tread"], STEEL_DARK, shade(st, rm["tread"], base=120, bev=1.4, bev_k=1.4), outline=0.7)
    put(st, rm["wheels"], STEEL, shade(st, rm["wheels"], base=112, bev=1.4, bev_k=1.6))
    rust = st.noise(70, 8, 1926, octaves=3, amp=0.9)
    put(st, rm["torso"], STEEL, shade(st, rm["torso"], base=126, bev=2.2, bev_k=1.4, terms=[(rust, 0.6),
                                                                                           st.grain(1927, 8)]),
        outline=0.8)
    put(st, rm["plate"], COPPER, shade(st, rm["plate"], base=104, bev=1.2, bev_k=1.4, terms=[(rust, 0.7)]))
    put(st, rm["arm"], STEEL, shade(st, rm["arm"], base=146, bev=1.2, bev_k=1.6), outline=0.7)
    put(st, rm["claw"], STEEL_DARK, shade(st, rm["claw"], base=128, bev=0.8, bev_k=1.4), outline=0.5)
    put(st, rm["head"], STEEL, shade(st, rm["head"], base=124, bev=3.0, bev_k=1.4, terms=[(rust, 0.5)]),
        outline=0.8)
    put(st, rm["eye"], [(0, (6, 4, 2)), (128, (40, 24, 8)), (255, (120, 80, 30))],
        shade(st, rm["eye"], base=110, bev=1.0, bev_k=-1.4))
    put(st, rm["bolts"], GEAR_BRASS, shade(st, rm["bolts"], base=128, bev=0.6, bev_k=1.8))

    # The control panel: a console with a slanted top, a dark screen and rows of tiny lights.
    cm = {k: st.m() for k in ("box", "top", "screen", "knobs")}
    st.rect(cm["box"], 444, 80, 498, base)
    st.poly(cm["top"], [(444, 80), (498, 80), (494, 68), (448, 68)])
    st.rect(cm["screen"], 452, 84, 480, 95)
    for kx in (486, 492):
        st.ellipse(cm["knobs"], kx, 87, 2.0, 2.0)
        st.ellipse(cm["knobs"], kx, 94, 2.0, 2.0)
    box_all = ImageChops.lighter(cm["box"], cm["top"])
    st.img.alpha_composite(tinted(scale_l(blur(offset(box_all, P(3), P(1)), P(3)), 0.8), (0, 0, 0)))
    put(st, cm["box"], STEEL, shade(st, cm["box"], base=118, bev=1.6, bev_k=1.4, terms=[st.grain(1928, 7)]),
        outline=0.8)
    put(st, cm["top"], STEEL, shade(st, cm["top"], base=150, bev=1.0, bev_k=1.4), outline=0.6)
    st.img.alpha_composite(tinted(cm["screen"], (4, 12, 10)))
    put(st, cm["knobs"], STEEL_DARK, shade(st, cm["knobs"], base=150, bev=0.7, bev_k=1.8))

    # The boiler: a copper tank with a domed top, steel bands, a hatch and a gauge.
    bm = {k: st.m() for k in ("tank", "bands", "hatch", "rivets")}
    st.rect(bm["tank"], 690, 50, 742, base)
    st.ellipse(bm["tank"], 716, 50, 26, 9)
    for yy in (60, 80, base - 4):
        st.rect(bm["bands"], 689, yy, 743, yy + 3)
    st.ellipse(bm["hatch"], 710, 92, 7, 7)
    for k in range(8):
        a = k * math.pi / 4
        st.ellipse(bm["rivets"], 710 + 5.6 * math.cos(a), 92 + 5.6 * math.sin(a), 0.7, 0.7)
    st.img.alpha_composite(tinted(scale_l(blur(offset(bm["tank"], P(3), P(1)), P(3.5)), 0.8), (0, 0, 0)))
    tcyl = cols_profile(st, [(690, 742)], lambda q: 128 + 40 * math.sin(math.pi * clamp(q * 1.3)) - 56 * smoothstep(
        0.5, 1.0, q) + 34 * math.exp(-((q - 0.25) / 0.09) ** 2))
    put(st, bm["tank"], COPPER, shade(st, bm["tank"], base=104, bev=1.5, bev_k=1.0,
                                      terms=[(tcyl, 1.0), (st.noise(40, 6, 1929, 3, 0.8), 0.6)]),
        outline=0.8, outline_col=(6, 4, 3))
    put(st, bm["bands"], STEEL, shade(st, bm["bands"], base=120, bev=0.6, bev_k=1.6, terms=[(tcyl, 0.8)]))
    put(st, bm["hatch"], STEEL, shade(st, bm["hatch"], base=118, bev=1.5, bev_k=1.6), outline=0.5)
    put(st, bm["rivets"], STEEL, shade(st, bm["rivets"], base=160, bev=0.4, bev_k=2.0))
    gm = {k: st.m() for k in ("bezel", "face", "needle")}
    gauge(st, gm, 730, 70, 5, -0.9)
    gauge(st, gm, 20, 46, 4, -2.0)
    put_gauges(st, gm)

    # Drums (toxic and plain) and metal crates.
    dm = {k: st.m() for k in ("drum", "ribs", "ooze", "sign")}
    plain = {k: st.m() for k in ("drum", "ribs", "ooze", "sign")}
    for x, w, h in TOXIC:
        drum(st, dm, x, base, w, h)
    drum(st, plain, 960, base, 19, 25, toxic=False)
    drum(st, plain, 378, base - 26, 14, 18, toxic=False)
    xm = {k: st.m() for k in ("body", "frame", "gaps", "nails")}
    crate(st, xm, 364, base, 34, 26)
    crate(st, xm, 604, base, 30, 22)
    crate(st, xm, 896, base, 36, 30)
    crate(st, xm, 902, base - 30, 26, 20)
    crate(st, xm, 516, base, 26, 20)
    solid = ImageChops.lighter(ImageChops.lighter(dm["drum"], plain["drum"]), xm["body"])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.9), (0, 0, 0)))
    dcyl = st.noise(int(W / 4), 1, 1930, octaves=2, amp=0.5)
    for masks, stops in ((dm, DRUM), (plain, STEEL)):
        put(st, masks["drum"], stops, shade(st, masks["drum"], base=118, bev=3.0, bev_k=1.2,
                                            terms=[(dcyl, 0.5), (rust, 0.5), st.grain(1931, 8)]),
            outline=0.8, outline_col=(5, 5, 3))
        put(st, masks["ribs"], STEEL, shade(st, masks["ribs"], base=128, bev=0.6, bev_k=1.6))
    st.img.alpha_composite(tinted(dm["sign"], (12, 12, 6), 0.85))
    put(st, dm["ooze"], OOZE, shade(st, dm["ooze"], base=140, bev=0.8, bev_k=1.6))
    put(st, xm["body"], STEEL, shade(st, xm["body"], base=112, bev=1.2, bev_k=1.0,
                                     terms=[(rust, 0.6), st.grain(1932, 8)]), outline=0.8)
    st.img.alpha_composite(tinted(xm["gaps"], (6, 7, 9), 0.85))
    put(st, xm["frame"], STEEL_DARK, shade(st, xm["frame"], base=138, bev=1.0, bev_k=1.4))
    put(st, xm["nails"], STEEL, shade(st, xm["nails"], base=160, bev=0.4, bev_k=2.0))
    spill = st.m()
    st.ellipse(spill, 598, base + 1.5, 9, 1.6)
    st.ellipse(spill, 246, base + 1.2, 6, 1.2)
    put(st, spill, OOZE, shade(st, spill, base=120, bev=0.6, bev_k=1.4))

    # Front cables: torn from the robot's shoulder, from the console to the boiler along the deck.
    fc = st.m()
    cable(st, fc, (292 + ROBOT_DX, 68), (310 + ROBOT_DX, base), 6, 1.2)
    cable(st, fc, (290 + ROBOT_DX, 70), (300 + ROBOT_DX, 96), 4, 0.9)
    cable(st, fc, (498, 92), (690, 96), 14, 1.4)
    cable(st, fc, (742, 66), (830, 40), 18, 1.2)
    put(st, fc, STEEL_DARK, shade(st, fc, base=110, bev=0.5, bev_k=1.6))

    # Light: a cool dim ambient brighter toward the deck, a warm work lamp's pool, faint green round the drums.
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.25 + 0.75 * u))
    pools = [(key, (56, 54, 50), 0.6), (radial(st, 470, 86, 60, 36, 24), SODIUM, 0.45),
             (radial(st, 270 + ROBOT_DX, 84, 64, 40, 26), SODIUM, 0.35)]
    for x, w, h in TOXIC:
        pools.append((radial(st, x + w / 2, base - h, 16, 10, 8), GLOW, 0.22))
    st.img = light_mult(st.img, light_rgb(st, (90, 96, 112), pools))

    # Emissive: ooze, console lights, a dim screen.
    st.img = add_light(st.img, blur(dm["ooze"], P(0.5)), GLOW, 0.10)
    st.img = add_light(st.img, lit_alpha(st, blur(spill, P(2))), GLOW, 0.12)
    rnd = random.Random(1933)
    cols = [(255, 70, 40), (255, 180, 60), (90, 220, 80), (90, 150, 255)]
    lights = {c: st.m() for c in range(4)}
    for row, yy in enumerate((71.5, 75.5)):
        for k in range(7):
            c = rnd.randrange(4)
            st.ellipse(lights[c], 452 + k * 6.4 + row * 1.4, yy, 0.9, 0.8)
    for c, m in lights.items():
        st.img = add_light(st.img, m, cols[c], 0.55)
        st.img = add_light(st.img, lit_alpha(st, blur(m, P(1.5))), cols[c], 0.4)
    scan = st.m()
    for yy in range(85, 95, 2):
        st.line(scan, [(453, yy), (479, yy)], 0.4)
    st.img = add_light(st.img, mul(scan, cm["screen"]), (60, 140, 110), 0.30)
    st.img = add_light(st.img, lit_alpha(st, radial(st, 246 + ROBOT_DX, 59, 1.4, 1.2, 0.6)), (255, 140, 50), 0.45)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Gnomeregan: floor

BACK_EDGE = (21.4, 27.5)     # steel lip and hazard edging behind the walkway
GRATE = (27.5, 52.5)         # the walkway the enemies stand on (feet at 34)
FRONT_EDGE = (52.5, 58.0)    # hazard edging in front of it
PLATE_PANELS = (3,)          # walkway panels (64 wide) laid as solid plates; the ooze sits on one
PUDDLE = (258, 42)


def make_gnomeregan_floor():
    st = Strip(512, 128)
    W = st.W

    # Under everything: a dark sub-floor.
    ground = st.rect(st.m(), -2, FLOOR_LIP - 0.6, W + 2, 132)
    put(st, ground, STEEL_DARK, flat(st.size, 40), shadow=(0, -2, 3, 0.7))

    # The back lip: a steel angle with a lit top edge, then black-and-yellow stripes.
    b0, b1 = BACK_EDGE
    lip = st.rect(st.m(), -2, b0, W + 2, b0 + 2)
    put(st, lip, STEEL, shade(st, lip, base=140, bev=0, terms=[(rows_profile(st, [(b0, b0 + 2)]), 1.0),
                                                              (st.noise(30, 1, 1941, 2, 0.7), 0.6)]))
    band = st.rect(st.m(), -2, b0 + 2, W + 2, b1)
    put(st, band, BLACK_PAINT, shade(st, band, base=128, bev=0, top=20, bottom=-20, y0=b0 + 2, y1=b1))
    wear = st.noise(48, 4, 1942, octaves=3, amp=1.0)
    stripes = hazard_mask(st, -14, b0 + 2.3, W + 18, b1 - 0.3, 8.0, 0.9)
    put(st, stripes, HAZARD, shade(st, stripes, base=112, bev=0, terms=[(wear, 0.9), st.grain(1943, 10)]))

    # The walkway: bar grating in 64-wide panels between riveted frame strips; one panel is a solid plate.
    g0, g1 = GRATE
    walk = st.rect(st.m(), -2, g0, W + 2, g1)
    holes = st.m()
    frames = st.m()
    rivets = st.m()
    plate = st.m()
    for k in range(W // 64):
        x0 = 32 + k * 64
        st.rect(frames, x0 - 2, g0, x0 + 2, g1)
        for yy in (g0 + 2.5, g0 + 9, g0 + 17, g1 - 2.5):
            st.ellipse(rivets, x0, yy, 0.8, 0.7)
        if k in PLATE_PANELS:
            st.rect(plate, x0 + 2, g0, x0 + 62, g1)
            for yy in (g0 + 2.2, g1 - 2.2):
                rivet_row(st, rivets, x0 + 5, x0 + 59, yy, 7, 0.65)
            continue
        y = g0 + 1.0
        r = 0
        while y < g1 - 1.5:
            h = 1.9 * 1.08 ** r
            xx = x0 + 5.35
            while xx < x0 + 61:
                st.rect(holes, xx, y, xx + 2.1, y + h)
                xx += 3.2
            y += h + 0.8 + 0.05 * r
            r += 1
    put(st, walk, STEEL, shade(st, walk, base=112, bev=0, top=14, bottom=-6, y0=g0, y1=g1,
                               terms=[(st.noise(40, 4, 1944, 3, 0.8), 0.6), st.grain(1945, 8)]))
    # The holes look down into darkness; the bars catch the light on their back edge.
    st.img.alpha_composite(tinted(holes, (2, 3, 5), 0.92))
    bar_lit = sub(offset(holes, 0, P(-0.6)), holes)
    st.img.alpha_composite(tinted(mul(bar_lit, walk), (150, 150, 140), 0.12))
    tread = st.m()
    for k in PLATE_PANELS:
        x0 = 32 + k * 64
        for j, yy in enumerate([g0 + 5 + i * 3.2 for i in range(6)]):
            xx = x0 + 6 + (j % 2) * 2.5
            while xx < x0 + 58:
                st.line(tread, [(xx, yy + 0.6), (xx + 2.0, yy - 0.6)], 0.5)
                xx += 5
    put(st, plate, STEEL, shade(st, plate, base=124, bev=0.8, bev_k=1.2, terms=[(bevel(tread, P(0.4), 1.4), 0.9),
                                                                             (wear, 0.5), st.grain(1946, 8)]))
    put(st, frames, STEEL, shade(st, frames, base=116, bev=0.6, bev_k=1.0, terms=[(wear, 0.4)]))
    put(st, rivets, STEEL, shade(st, rivets, base=156, bev=0.4, bev_k=2.0))
    rust = mul(st.noise(28, 6, 1947, octaves=4, amp=1.0).point(lambda v: int(clamp((v - 150) * 4, 0, 255))), walk)
    st.img.alpha_composite(tinted(blur(rust, P(0.6)), (60, 32, 14), 0.4))

    # The ooze puddle on the plate: a lobed pool with a glossy rim and a drip trail.
    px, py = PUDDLE
    pud = st.m()
    for dx, dy, rx, ry in ((0, 0, 13, 3.4), (-9, 1.2, 7, 2.2), (9, -0.8, 8, 2.4), (3, 2.4, 6, 1.8), (-14, -1, 3, 1.2)):
        st.ellipse(pud, px + dx, py + dy, rx, ry)
    st.ellipse(pud, px + 24, py + 1.5, 2.4, 0.9)
    st.ellipse(pud, px + 30, py + 2.4, 1.4, 0.6)
    pud = blur(pud, P(0.4))
    st.img.alpha_composite(tinted(scale_l(blur(grow(pud, P(1.5)), P(1.2)), 0.7), (4, 8, 3)))
    psh = shade(st, pud, base=118, bev=1.0, bev_k=-1.2, terms=[(st.noise(30, 4, 1948, 2, 0.8), 0.5)])
    put(st, pud, OOZE, psh)
    shine = st.m()
    st.ellipse(shine, px - 4, py - 1.6, 4.5, 0.6)
    st.ellipse(shine, px + 8, py - 1.6, 2.4, 0.5)

    # The front edge: hazard stripes and the steel nosing of the walkway.
    f0, f1 = FRONT_EDGE
    band = st.rect(st.m(), -2, f0, W + 2, f1)
    put(st, band, BLACK_PAINT, shade(st, band, base=128, bev=0, top=16, bottom=-24, y0=f0, y1=f1))
    stripes = hazard_mask(st, -16, f0 + 0.6, W + 16, f1 - 1.6, 512 / 56, 1.0)
    put(st, stripes, HAZARD, shade(st, stripes, base=100, bev=0, terms=[(wear, 0.9), st.grain(1949, 10)]))
    nose = st.rect(st.m(), -2, f1 - 1.4, W + 2, f1)
    put(st, nose, STEEL, shade(st, nose, base=150, bev=0, terms=[(st.noise(30, 1, 1950, 2, 0.7), 0.6)]))

    # The front deck: riveted plates in rows that widen toward the viewer, staggered seams, a drain grate and
    # bolts, worn by a noise of scuffs.
    deck = st.rect(st.m(), -2, WALK_Y, W + 2, 132)
    gaps = st.m()
    lips = st.m()
    dr = st.m()
    tones = st.m()
    rnd = random.Random(1951)
    y = float(WALK_Y)
    r = 0
    while y < 128:
        h = 7.0 * 1.22 ** r
        y1 = y + h
        st.line(gaps, [(-2, y1), (W + 2, y1)], 0.35 + 0.08 * h)
        st.rect(lips, -2, y1 + 0.2 + 0.05 * h, W + 2, y1 + 0.5 + 0.1 * h)
        rivet_row(st, dr, 0.95 * h, W + 0.95 * h, y + 0.2 * h, 1.9 * h, 0.08 * h)
        nj = 3 + (r % 2)
        start = rnd.uniform(0, W / nj)
        for j in range(nj):
            jx = start + j * W / nj + rnd.uniform(-24, 24)
            st.line(gaps, [(jx, y), (jx - 0.06 * h, y1)], 0.3 + 0.07 * h)
            nxt = start + (j + 1) * W / nj + rnd.uniform(-24, 24)
            st.rect(tones, jx, y, nxt, y1, fill=int(clamp(128 + rnd.uniform(-18, 18), 1, 255)))
        y = y1
        r += 1
    drain = st.m()
    for k in range(6):
        st.rect(drain, 150 + k * 4.2, 66, 152.4 + k * 4.2, 72)
    for k in range(7):
        st.rect(drain, 414 + k * 5, 90, 417 + k * 5, 98)
    scuff = st.noise(30, 8, 1952, octaves=3, amp=0.9)
    sh = shade(st, deck, base=118, bev=0, terms=[(scuff, 0.6), st.grain(1953, 7),
                                                  (bevel(dr, P(0.5), 1.6), 1.0)])
    sh = add_signed(sh, tones.point(lambda v: v if v else 128), 0.8)
    put(st, deck, STEEL, sh)
    st.img.alpha_composite(tinted(blur(lips, P(0.3)), (150, 156, 160), 0.12))
    st.img.alpha_composite(tinted(blur(gaps, P(0.25)), (3, 4, 6), 0.92))
    st.img.alpha_composite(tinted(drain, (2, 3, 4), 0.9))
    st.img.alpha_composite(tinted(mul(sub(offset(drain, 0, P(-0.8)), drain), deck), (140, 140, 130), 0.2))
    st.img.alpha_composite(tinted(mul(blur(rust, P(0.4)), deck), (60, 32, 14), 0.2))

    # Light: dim ambient, a soft overhead key on the walkway, the front falling into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    pool = radial(st, px, py, 24, 6, 6)
    st.img = light_mult(st.img, light_rgb(st, (80, 84, 96), [(key, (130, 118, 100), 0.95), (pool, GLOW, 0.22)]))
    front = profile_v(st.size, P(WALK_Y), P(128), lambda u: 255 * u ** 1.0)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (3, 3, 5), 0.66))
    st.img = add_light(st.img, blur(mul(pud, grow(pud, -P(1.2))), P(0.4)), GLOW, 0.16)
    st.img = add_light(st.img, blur(shine, P(0.3)), (170, 240, 140), 0.28)
    return st.finish(transparent=True)


JOBS = [
    ("gnomeregan_far", make_gnomeregan_far),
    ("gnomeregan_mid", make_gnomeregan_mid),
    ("gnomeregan_floor", make_gnomeregan_floor),
]
