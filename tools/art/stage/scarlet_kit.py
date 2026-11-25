"""Shared pieces for the Scarlet Monastery's four wings (#85): the Crusade's palette (crimson, gold, off-white over pale
limestone), its sunburst emblem, banners and tabards, warm candle flames, and the flagstone floor with a runner that
the indoor wings vary. The four painters are scarlet_graveyard.py, scarlet_library.py, scarlet_armory.py and
scarlet_cathedral.py; tools/art/make_stage.py documents the stage contract.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.shadowfang import courses, cracks, lancet, worn  # noqa: F401  (re-exported for the wings)

# Pale, slightly warm limestone: the monastery's dressed stone.
LIMESTONE = [(0, (6, 5, 5)), (50, (24, 21, 20)), (100, (52, 47, 44)), (128, (72, 66, 60)), (165, (102, 94, 86)),
             (205, (140, 131, 120)), (240, (184, 174, 160)), (255, (220, 212, 198))]
MORTAR = [(0, (3, 3, 3)), (128, (15, 13, 12)), (255, (42, 38, 34))]
CRIMSON = [(0, (16, 2, 3)), (60, (64, 7, 10)), (128, (128, 18, 20)), (175, (170, 32, 28)), (215, (206, 62, 48)),
           (255, (236, 128, 100))]
GOLD = [(0, (14, 9, 2)), (60, (58, 38, 10)), (128, (124, 90, 30)), (180, (176, 138, 58)), (225, (214, 186, 104)),
        (255, (244, 228, 170))]
IVORY = [(0, (14, 12, 10)), (60, (54, 50, 45)), (128, (118, 112, 100)), (180, (160, 154, 140)), (230, (198, 192, 176)),
         (255, (228, 224, 210))]
STEEL = [(0, (5, 6, 8)), (60, (26, 28, 32)), (128, (64, 68, 74)), (180, (112, 116, 122)), (225, (170, 174, 178)),
         (255, (226, 228, 230))]
WAX = [(0, (24, 20, 16)), (128, (120, 112, 96)), (200, (168, 160, 140)), (255, (214, 208, 190))]
BONE = [(0, (10, 9, 8)), (60, (36, 34, 30)), (128, (84, 80, 70)), (180, (128, 122, 106)), (230, (170, 164, 146)),
        (255, (204, 198, 180))]

CANDLE = (255, 170, 80)
CANDLE_CORE = (255, 236, 190)


def mask_union(*ms):
    out = ms[0]
    for m in ms[1:]:
        out = ImageChops.lighter(out, m)
    return out


def drop(st, m, dx, dy, r, a):
    """A soft dark drop shadow of mask m."""
    st.img.alpha_composite(tinted(scale_l(blur(offset(m, P(dx), P(dy)), P(r)), a), (0, 0, 0)))


def folds_l(st, period=7.0, k2=2.9):
    """Vertical cloth folds: a tiled L image of sines across x."""
    row = Image.new("L", (st.W * S, 1))
    rp = row.load()
    for xx in range(st.W * S):
        u = xx / S
        rp[xx, 0] = int(128 + 44 * math.sin(u * 2 * math.pi / period) + 16 * math.sin(u * 2 * math.pi / k2 + 1))
    return st.tile(row.resize((st.W * S, st.H * S)))


# ---------------------------------------------------------------- the Crusade's sunburst

def sunburst(st, m, cx, cy, r, rays=12, hole=None):
    """The Scarlet sunburst: a disc ringed by flame-like rays, long and short in turn, each with a slight curl.
    Draws the whole emblem into m; if `hole` is given, the disc's centre (a smaller disc) goes into it."""
    st.ellipse(m, cx, cy, r * 0.42, r * 0.42)
    for i in range(rays):
        a = 2 * math.pi * i / rays - math.pi / 2
        ln = r if i % 2 == 0 else r * 0.72
        wa = math.pi / rays * 0.62
        curl = 0.22
        p0 = (cx + math.cos(a - wa) * r * 0.36, cy + math.sin(a - wa) * r * 0.36)
        p1 = (cx + math.cos(a + wa) * r * 0.36, cy + math.sin(a + wa) * r * 0.36)
        mid = (cx + math.cos(a + curl * 0.5) * ln * 0.7, cy + math.sin(a + curl * 0.5) * ln * 0.7)
        tip = (cx + math.cos(a + curl) * ln, cy + math.sin(a + curl) * ln)
        st.poly(m, [p0, mid, tip, p1])
    if hole is not None:
        st.ellipse(hole, cx, cy, r * 0.24, r * 0.24)


# ---------------------------------------------------------------- banners

BANNER_KEYS = ("pole", "pole_ends", "cloth", "tears", "trim_in", "mark", "mark_hole", "cord")


def scarlet_banner(st, bm, x, top, w, h, seed, tatter=0.0, point=True):
    """A Scarlet banner on a crossbar: crimson cloth ending in a point (or a ragged foot when tattered), a gold
    border and the sunburst. tatter 0..1 tears the foot and burns holes in the cloth."""
    rnd = random.Random(seed)
    st.rect(bm["pole"], x - 4, top, x + w + 4, top + 2.6)
    for ex in (x - 4, x + w + 4):
        st.ellipse(bm["pole_ends"], ex, top + 1.3, 2.2, 2.2)
    y0 = top + 2.6
    if tatter <= 0:
        if point:
            pts = [(x, y0), (x + w, y0), (x + w, y0 + h * 0.8), (x + w / 2, y0 + h), (x, y0 + h * 0.8)]
        else:
            pts = [(x, y0), (x + w, y0), (x + w + 0.5, y0 + h), (x + w / 2, y0 + h * 0.86), (x - 0.5, y0 + h)]
        st.poly(bm["cloth"], pts)
    else:
        pts = [(x, y0), (x + w, y0), (x + w + 0.5, y0 + h * 0.62)]
        n = 9
        for i in range(n + 1):
            u = 1 - i / n
            depth = rnd.uniform(0, h * 0.3 * tatter) if i % 2 else rnd.uniform(0, h * 0.08)
            pts.append((x + w * u + rnd.uniform(-0.8, 0.8), y0 + h - depth))
        pts.append((x - 0.5, y0 + h * 0.62))
        st.poly(bm["cloth"], pts)
        for _ in range(int(1 + 2 * tatter)):
            tx = x + rnd.uniform(0.2, 0.8) * w
            st.poly(bm["tears"], [(tx - 1.3, y0 + h + 1), (tx + 1.3, y0 + h + 1),
                                  (tx + 0.3, y0 + h * rnd.uniform(0.6, 0.76))])
        st.ellipse(bm["tears"], x + w * rnd.uniform(0.2, 0.8), y0 + h * rnd.uniform(0.58, 0.7), 1.5, 1.1)
    inset = 2.2
    if tatter <= 0 and point:
        st.poly(bm["trim_in"], [(x + inset, y0 + 1.6), (x + w - inset, y0 + 1.6), (x + w - inset, y0 + h * 0.8 - 1),
                                (x + w / 2, y0 + h - inset * 1.6), (x + inset, y0 + h * 0.8 - 1)])
    else:
        st.rect(bm["trim_in"], x + inset, y0 + 1.6, x + w - inset, y0 + h + 4)
    sunburst(st, bm["mark"], x + w / 2, y0 + h * 0.4, w * 0.34, hole=bm["mark_hole"])
    # Two gold cords with tassels hanging from the crossbar's ends.
    for ex in (x - 3, x + w + 3):
        st.line(bm["cord"], [(ex, top + 2), (ex + rnd.uniform(-0.5, 0.5), top + h * 0.34)], 0.5)
        st.poly(bm["cord"], [(ex - 1, top + h * 0.34), (ex + 1, top + h * 0.34), (ex + 1.4, top + h * 0.34 + 4),
                             (ex - 1.4, top + h * 0.34 + 4)])


def paint_banners(st, bm, y_top, y_bot, seed, gain=1.0):
    """Paints masks from scarlet_banner: shaded crimson cloth with folds, gold trim and emblem, the crossbar."""
    cloth = sub(bm["cloth"], bm["tears"])
    folds = folds_l(st)
    fn = st.noise(int(st.W / 6), 2, seed, octaves=2, amp=1.0)
    grime = st.noise(90, 16, seed + 1, octaves=3, amp=1.0)
    base = int(112 * gain)
    csh = shade(st, cloth, base=base, bev=1.2, bev_k=1.0, top=12, bottom=-48, y0=y_top, y1=y_bot,
                terms=[(folds, 0.9), (fn, 0.5), (grime, 0.4), st.grain(seed + 2, 6)])
    put(st, cloth, CRIMSON, csh, outline=0.7, outline_col=(14, 2, 3), shadow=(3, 3, 3, 0.6))
    trim = sub(cloth, bm["trim_in"])
    put(st, trim, GOLD, shade(st, trim, base=int(98 * gain), bev=0.6, bev_k=1.0, top=6, bottom=-40, y0=y_top, y1=y_bot,
                              terms=[(folds, 0.5)]))
    mark = sub(mul(bm["mark"], cloth), bm["mark_hole"])
    put(st, mark, GOLD, shade(st, mark, base=int(104 * gain), bev=0.8, bev_k=1.3, top=6, bottom=-30, y0=y_top,
                              y1=y_bot, terms=[(folds, 0.5), (grime, 0.4)]))
    put(st, bm["pole"], WOOD_DARK, shade(st, bm["pole"], base=120, bev=0.9, bev_k=1.5))
    put(st, bm["pole_ends"], GOLD, shade(st, bm["pole_ends"], base=110, bev=0.8, bev_k=1.5))
    put(st, bm["cord"], GOLD, shade(st, bm["cord"], base=96, bev=0.4, bev_k=1.0))


# ---------------------------------------------------------------- warm candle flames

def warm_flame(st, img, fx, fy, size=1.0, halo=1.0):
    """A small warm candle flame with its base at (fx, fy): a pale core, an orange tongue and a soft halo."""
    tongue = st.m()
    st.poly(tongue, [(fx - 1.2 * size, fy), (fx - 0.85 * size, fy - 2.5 * size), (fx, fy - 5.0 * size),
                     (fx + 0.85 * size, fy - 2.5 * size), (fx + 1.2 * size, fy)])
    st.ellipse(tongue, fx, fy - 0.6 * size, 1.2 * size, 1.0 * size)
    img = add_light(img, radial(st, fx, fy - 2, 8 * size, 8 * size, 5 * size), CANDLE, 0.2 * halo)
    img = add_light(img, blur(tongue, P(0.4)), (236, 120, 40), 0.8)
    img = add_light(img, radial(st, fx, fy - 1.2 * size, 0.6 * size, 1.3 * size, 0.4), CANDLE_CORE, 0.8)
    return img


def candle(st, m_wax, x, base, h, w=1.4, drip=True):
    """A candle stub; returns where its flame sits."""
    st.rect(m_wax, x - w, base - h, x + w, base)
    if drip:
        st.ellipse(m_wax, x + w, base - h * 0.5, 0.7, 1.4)
    return (x, base - h)


# ---------------------------------------------------------------- floors

def floor_base(st, seed, stops=LIMESTONE, mortar=MORTAR, tone=112, wmin=4.5, wmax=9.0, kerb=True):
    """The opaque floor under every indoor wing: dark mortar, a stone kerb at the back and flagstones in perspective,
    each course taller than the one behind it. Returns (slab mask, course edges)."""
    W = st.W
    g = st.rect(st.m(), -2, FLOOR_LIP - 1.0, W + 2, 140)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-2)), P(3)), (0, 0, 0), 0.7))
    put(st, g, mortar, shade(st, g, base=100, bev=0, terms=[st.grain(seed, 8)]))
    if kerb:
        k = mul(st.rect(st.m(), -2, FLOOR_LIP - 1.0, W + 2, FLOOR_LIP + 3), g)
        sn = st.noise(80, 4, seed + 1, octaves=2, amp=0.8)
        put(st, k, stops, shade(st, k, base=tone, bev=0.6, bev_k=0.8, top=22, bottom=-30, y0=FLOOR_LIP,
                                y1=FLOOR_LIP + 3, terms=[(sn, 0.6)]))
    edges = [FLOOR_LIP + 3]
    h = 3.7
    while edges[-1] < 132:
        edges.append(edges[-1] + h)
        h *= 1.24
    slabs, tn = courses(st, edges, wmin, wmax, seed + 2, gap=0.7, tone_amp=22, slant=True)
    slabs = worn(st, slabs, seed + 3, r=0.6, k=0.6)
    fn = st.noise(48, 8, seed + 4, octaves=3, amp=0.9)
    put(st, slabs, stops, shade(st, slabs, base=tone, bev=0.5, bev_k=0.5, light=(0.0, -1.0),
                                terms=[(tn, 0.9), (fn, 0.7), st.grain(seed + 5, 8)]))
    cr, cr_lip = cracks(st, seed + 6, 20, 0, W, FLOOR_LIP + 4, 124, step=3.5, length=(8, 22))
    st.img.alpha_composite(tinted(mul(cr, slabs), (3, 3, 3), 0.8))
    return slabs, edges


def runner(st, seed, back, front, cloth=CRIMSON, trim=GOLD, base=118, motif="lozenge", n=32):
    """A carpet runner between rows back and front: cloth with gold borders, a repeating motif down the middle,
    a fringe on the front edge. motif: 'lozenge', 'sun' or 'bands'. n motifs per tile (so it tiles)."""
    W = st.W
    rnd = random.Random(seed)
    bk = [(x, back + rnd.uniform(-0.3, 0.3)) for x in range(0, W + 1, 4)]
    fr = [(x, front + rnd.uniform(-0.4, 0.4)) for x in range(0, W + 1, 4)]
    bk[-1] = (W, bk[0][1])
    fr[-1] = (W, fr[0][1])
    run = st.m()
    st.poly(run, bk + fr[::-1])
    st.img.alpha_composite(tinted(scale_l(blur(offset(run, 0, P(1.0)), P(1.2)), 0.85), (0, 0, 0)))
    wear = st.noise(40, 6, seed + 1, octaves=3, amp=1.0)
    weave = st.noise(int(W * 0.7), 1, seed + 2, octaves=1, amp=0.6)
    put(st, run, cloth, shade(st, run, base=base, bev=0.6, bev_k=0.8, top=10, bottom=-14, y0=back, y1=front,
                              terms=[(wear, 0.7), (weave, 0.5), st.grain(seed + 3, 10)]))
    border = st.m()
    hgt = front - back
    for y0, y1 in ((back + 1.0, back + 1.0 + hgt * 0.08), (front - 1.0 - hgt * 0.1, front - 1.0)):
        st.rect(border, -2, y0, W + 2, y1)
    cy = (back + front) / 2
    inner = st.m()
    for k in range(n):
        x = (k + 0.5) * W / n
        if motif == "sun":
            sunburst(st, border, x, cy, hgt * 0.26, rays=8, hole=inner)
        elif motif == "bands":
            st.rect(border, x - 0.9, back + 1.0, x + 0.9, front - 1.0)
            xm = x + W / n / 2
            r = hgt * 0.18
            st.poly(border, [(xm - r, cy), (xm, cy - r), (xm + r, cy), (xm, cy + r)])
        else:
            r = hgt * 0.26
            st.poly(border, [(x - r * 1.3, cy), (x, cy - r), (x + r * 1.3, cy), (x, cy + r * 1.1)])
            st.poly(inner, [(x - r * 0.8, cy), (x, cy - r * 0.6), (x + r * 0.8, cy), (x, cy + r * 0.7)])
    border = mul(sub(border, inner), run)
    put(st, border, trim, shade(st, border, base=82, bev=0, terms=[(wear, 1.0), st.grain(seed + 4, 14)]))
    fringe = st.m()
    for k in range(int(W / 1.6)):
        x = k * 1.6 + rnd.uniform(-0.3, 0.3)
        st.line(fringe, [(x, front), (x + rnd.uniform(-0.4, 0.4), front + rnd.uniform(0.8, 1.8))], 0.35)
    st.img.alpha_composite(tinted(fringe, (110, 86, 40), 0.5))
    return run


def floor_light(st, ambient, key_col, key_gain=1.1, front_a=0.66):
    """The floors' light: a warm or cool key at the back, the front band falling into shadow."""
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * smoothstep(0.0, 0.1, u) * (1 - u) ** 1.3)
    st.img = light_mult(st.img, light_rgb(st, ambient, [(key, key_col, key_gain)]))
    front = profile_v(st.size, P(WALK_Y - 6), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (3, 3, 4), front_a))


def pages(st, seed, spots, m=None):
    """Loose sheets of paper lying flat (thin skewed quads) round (x, y, spread, n) spots."""
    rnd = random.Random(seed)
    m = m if m is not None else st.m()
    for cx, cy, spread, n in spots:
        for _ in range(n):
            x = cx + rnd.uniform(-spread, spread)
            y = cy + rnd.uniform(-spread * 0.2, spread * 0.2)
            s = 0.75 + (y - FLOOR_LIP) / 70.0
            w, h = 4.2 * s, 1.5 * s
            sk = rnd.uniform(-1.5, 1.5) * s
            st.poly(m, [(x - w / 2 + sk, y - h / 2), (x + w / 2 + sk, y - h / 2), (x + w / 2 - sk, y + h / 2),
                        (x - w / 2 - sk, y + h / 2)])
    return m
