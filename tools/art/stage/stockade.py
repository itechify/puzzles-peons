"""The Stockade (#69): Stormwind's prison in the middle of a Defias riot, a cell block lit by torches.

Layer            Size      y    Speed  Contents
stockade_far     1024x128   0   0.25   opaque: coursed grey-brown ashlar under a dark vault with a cornice, four
                                       barred cells in round-arched recesses (dark inside, straw and a cot), the
                                       first one with its door torn open and hanging (x 150, floor 1's landmark),
                                       torches in iron brackets between the cells with warm pools, chains with
                                       shackles on the wall, damp streaks. Its bottom rows hide behind mid.
stockade_mid     1024x128   0   0.6    transparent: a pillory (the stocks) at x 70, an overturned table and a bench,
                                       the riot's barricade of crates under a hanging Defias banner, straw heaps,
                                       buckets, a toppled weapon rack, barrels and a cot, on a strip of flagstone
                                       (y 104+).
stockade_floor    512x128  88   1.0    transparent rows 0..20, then a stone kerb and flagstones in perspective, an
                                       iron drain grate behind the feet line, straw blown across the stones, a
                                       puddle with a torch glint; the front darkens where the intents sit.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.shadowfang import courses, cracks, worn  # the same masonry helpers as the Keep's

SEED = 6950

# Warm grey dungeon stone, a little brown from the torches' soot.
STONE = [(0, (5, 5, 5)), (50, (21, 19, 18)), (100, (45, 41, 38)), (128, (62, 57, 52)), (165, (88, 81, 72)),
         (205, (124, 115, 102)), (240, (166, 156, 140)), (255, (206, 196, 178))]
MORTAR = [(0, (3, 3, 3)), (128, (15, 14, 13)), (255, (42, 40, 36))]
STRAW = [(0, (14, 10, 3)), (60, (54, 40, 14)), (128, (110, 84, 34)), (180, (156, 124, 56)), (230, (200, 168, 96)),
         (255, (232, 208, 140))]
CELL_DARK = (6, 5, 6)

TORCH = (255, 128, 56)
FLAME_CORE = (255, 228, 170)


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
    st.img.alpha_composite(tinted(o, (176, 56, 16), 0.85))
    st.img.alpha_composite(tinted(blur(grow(outer, -P(0.6)), P(0.6)), (238, 120, 40), 0.85))
    st.img.alpha_composite(tinted(blur(core, P(0.7)), (255, 206, 120), 0.95))
    st.img = add_light(st.img, blur(core, P(0.8)), (255, 214, 150), 0.4)


def round_arch(cx, half, spring, yb, n=16):
    """A round-headed opening: straight jambs from yb up to `spring`, a semicircle over them."""
    pts = [(cx - half, yb), (cx - half, spring)]
    for i in range(1, n):
        a = math.pi - math.pi * i / n
        pts.append((cx + math.cos(a) * half, spring - math.sin(a) * half * 0.9))
    pts += [(cx + half, spring), (cx + half, yb)]
    return pts


def chain(st, m, x, y0, y1, link=2.2):
    """A hanging chain: alternating upright and side-on links."""
    y = y0
    k = 0
    while y < y1:
        if k % 2 == 0:
            st.ellipse(m, x, y + link * 0.6, 0.9, link * 0.75)
        else:
            st.rect(m, x - 0.35, y, x + 0.35, y + link * 1.2)
        y += link
        k += 1


def shackle(st, m, x, y):
    st.ellipse(m, x, y + 2.2, 2.4, 2.2)


# ---------------------------------------------------------------- the Stockade: far

SK_CELLS = [(150, "open"), (404, "shut"), (652, "shut"), (900, "shut")]
SK_TORCHES = [280, 528, 776, 1020]
CELL_HALF = 26
CELL_SPRING = 52
CELL_YB = 108
TORCH_Y = 50


def bars_mask(st, m, cx, half, spring, yb, n=9, skew=0.0, shift=0.0):
    """The bars of a cell front: n uprights and two flat cross bars, sheared by `skew` (a door swung open) and
    moved by `shift`. Returns nothing; draws into m."""
    top = spring - half * 0.9
    for i in range(n):
        u = (i + 0.5) / n
        x = cx - half + 2 * half * u
        lean = skew * (x - (cx - half))
        y_top = top + (half * 0.9) * (1 - math.sqrt(max(0.0, 1 - ((x - cx) / half) ** 2))) if abs(x - cx) < half else spring
        st.poly(m, [(x - 0.8 + shift, y_top + lean), (x + 0.8 + shift, y_top + lean),
                    (x + 0.8 + shift, yb + lean), (x - 0.8 + shift, yb + lean)])
    for yy in (spring + 2, (spring + yb) / 2 + 8):
        st.poly(m, [(cx - half + shift, yy - 1.3), (cx + half + shift, yy - 1.3 + skew * 2 * half),
                    (cx + half + shift, yy + 1.3 + skew * 2 * half), (cx - half + shift, yy + 1.3)])


def make_stockade_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H
    # Ashlar: coursed blocks ~10 texels tall with worn edges over dark mortar.
    edges = [-2 + 10.8 * k for k in range(14)]
    blocks, tone = courses(st, edges, 1.8, 3.4, sx(1), gap=0.9, tone_amp=24)
    blocks = worn(st, blocks, sx(2), r=0.9, k=0.8)
    chisel = st.noise(150, 20, sx(3), octaves=3, amp=1.0)
    big = st.noise(10, 3, sx(4), octaves=2, amp=0.9)
    damp = st.noise(40, 2, sx(5), octaves=3, amp=1.0)
    st.img = material(st.m(255), MORTAR, shade(st, st.m(255), base=128, bev=0, terms=[(big, 0.6), st.grain(sx(6), 10)]))
    sh = shade(st, blocks, base=118, bev=1.6, bev_k=1.5, terms=[(tone, 0.8), (bevel(chisel, P(0.7), 1.0), 0.4),
                                                               (big, 0.7), (damp, 0.3), st.grain(sx(7), 7)])
    st.img.alpha_composite(material(blocks, STONE, sh))
    # Damp: dark streaks running down from the vault.
    rnd = random.Random(sx(8))
    streak = st.m()
    for _ in range(26):
        x = rnd.uniform(0, W)
        ln = rnd.uniform(14, 60)
        st.poly(streak, [(x - rnd.uniform(1, 3), 10), (x + rnd.uniform(1, 3), 10), (x + 0.6, 10 + ln), (x - 0.6, 10 + ln)])
    st.img.alpha_composite(tinted(mul(blur(streak, P(1.5)), profile_v(st.size, P(10), P(80), lambda u: 255 * (1 - u))),
                                  (10, 10, 8), 0.45))
    cr, cr_lip = cracks(st, sx(9), 18, 0, W, 20, 104)
    st.img.alpha_composite(tinted(mul(cr, blocks), (4, 4, 4), 0.7))

    # The cells: a stone surround (voussoirs over the arch), the dark interior, straw and a cot inside.
    openings, surround = st.m(), st.m()
    for cx, kind in SK_CELLS:
        st.poly(openings, round_arch(cx, CELL_HALF, CELL_SPRING, CELL_YB))
        st.poly(surround, round_arch(cx, CELL_HALF + 6, CELL_SPRING, CELL_YB + 2))
    surround = sub(surround, openings)
    st.img.alpha_composite(tinted(scale_l(blur(offset(surround, P(2), P(2.5)), P(2.5)), 0.8), (0, 0, 0)))
    vous = st.m()
    for cx, kind in SK_CELLS:
        for i in range(1, 12):
            a = math.pi - math.pi * i / 12
            r0, r1 = CELL_HALF, CELL_HALF + 6
            st.line(vous, [(cx + math.cos(a) * r0, CELL_SPRING - math.sin(a) * r0 * 0.9),
                           (cx + math.cos(a) * r1, CELL_SPRING - math.sin(a) * r1 * 0.9)], 0.6)
        for yy in (CELL_SPRING + 14, CELL_SPRING + 30, CELL_SPRING + 46):
            st.line(vous, [(cx - CELL_HALF - 6, yy), (cx - CELL_HALF, yy)], 0.6)
            st.line(vous, [(cx + CELL_HALF, yy), (cx + CELL_HALF + 6, yy)], 0.6)
    fnoise = st.noise(90, 12, sx(10), octaves=2, amp=0.8)
    put(st, surround, STONE, shade(st, surround, base=136, bev=1.4, bev_k=1.6, terms=[(fnoise, 0.5), st.grain(sx(11), 6)]))
    st.img.alpha_composite(tinted(mul(vous, surround), (8, 7, 6), 0.75))
    # Inside: near black, a back wall faintly lit, straw on the floor, a cot.
    st.img.alpha_composite(tinted(openings, CELL_DARK, 0.96))
    inner = mul(openings, profile_v(st.size, P(40), P(CELL_YB), lambda u: 255 * smoothstep(0.2, 1.0, u)))
    st.img = add_light(st.img, scale_l(inner, 0.5), (60, 40, 26), 0.35)
    straw = st.m()
    cots = st.m()
    for cx, kind in SK_CELLS:
        for _ in range(40):
            x = cx + rnd.uniform(-CELL_HALF + 2, CELL_HALF - 2)
            y = rnd.uniform(CELL_YB - 10, CELL_YB - 1)
            a = rnd.uniform(-0.5, 0.5)
            st.line(straw, [(x, y), (x + 3 * math.cos(a), y + 1.2 * math.sin(a))], 0.4)
        st.rect(cots, cx - 16, CELL_YB - 20, cx + 8, CELL_YB - 17)
        st.rect(cots, cx - 15, CELL_YB - 17, cx - 13, CELL_YB - 8)
        st.rect(cots, cx + 5, CELL_YB - 17, cx + 7, CELL_YB - 8)
    straw = mul(straw, openings)
    cots = mul(cots, openings)
    st.img.alpha_composite(material(straw, STRAW, shade(st, straw, base=80, bev=0, terms=[st.grain(sx(12), 14)])))
    st.img.alpha_composite(material(cots, WOOD_DARK, shade(st, cots, base=70, bev=0.4, bev_k=1.0)))

    # Bars: shut cells have their grille in the opening; the first cell's door is torn off its top hinge and hangs
    # open into the corridor, its padlock on the floor.
    bars = st.m()
    door = st.m()
    for cx, kind in SK_CELLS:
        if kind == "shut":
            bars_mask(st, bars, cx, CELL_HALF - 1, CELL_SPRING, CELL_YB)
        else:
            # The fixed half of the grille stays, the door hangs out to the right, sagging.
            left = st.m()
            bars_mask(st, left, cx, CELL_HALF - 1, CELL_SPRING, CELL_YB)
            bars = ImageChops.lighter(bars, mul(left, st.rect(st.m(), cx - CELL_HALF, 0, cx - 6, 128)))
            bars_mask(st, door, cx + 16, 13, CELL_SPRING + 6, CELL_YB + 2, n=5, skew=0.18, shift=18)
    lock = st.m()
    for cx, kind in SK_CELLS:
        if kind == "shut":
            st.rect(lock, cx + 4, CELL_SPRING + 26, cx + 10, CELL_SPRING + 33)
    st.ellipse(lock, SK_CELLS[0][0] + 6, CELL_YB - 1.5, 2.6, 1.6)
    allbars = ImageChops.lighter(ImageChops.lighter(bars, door), lock)
    st.img.alpha_composite(tinted(scale_l(blur(offset(allbars, P(1.6), P(1.4)), P(1.4)), 0.85), (0, 0, 0)))
    rust = st.noise(80, 10, sx(13), octaves=3, amp=0.9)
    put(st, allbars, IRON, shade(st, allbars, base=124, bev=0.8, bev_k=1.6, terms=[(rust, 0.6), st.grain(sx(14), 8)]),
        outline=0.4, outline_col=(3, 3, 3), outline_a=0.8)

    # Chains and shackles on the walls between the cells.
    ch = st.m()
    for x, y0, y1 in ((214, 30, 70), (226, 30, 62), (466, 34, 76), (842, 30, 66), (960, 36, 72)):
        st.ellipse(ch, x, y0, 1.6, 1.6)
        chain(st, ch, x, y0 + 1, y1)
        shackle(st, ch, x, y1)
    put(st, ch, IRON, shade(st, ch, base=118, bev=0.5, bev_k=1.4, terms=[(rust, 0.4)]))

    # Cornice under the vault, and the vault's shadow.
    cornice = st.rect(st.m(), -2, 8, W + 2, 13)
    put(st, cornice, STONE, shade(st, cornice, base=124, bev=1.0, bev_k=1.4, top=24, bottom=-30, y0=8, y1=13,
                                  terms=[(fnoise, 0.5)]))
    st.img.alpha_composite(tinted(st.rect(st.m(), -2, 13, W + 2, 14.5), (5, 4, 4), 0.8))
    ceil = profile_v(st.size, 0, P(26), lambda u: 255 * (1 - u) ** 1.4)
    st.img.alpha_composite(tinted(ceil, (3, 3, 3), 0.65))

    # Torches in iron brackets, and the light: a dim cool ambient with warm pools round every torch.
    br = st.m()
    for tx in SK_TORCHES:
        st.rect(br, tx - 3, TORCH_Y + 12, tx + 3, TORCH_Y + 16)
        st.line(br, [(tx, TORCH_Y + 14), (tx, TORCH_Y + 4)], 1.4)
        st.poly(br, [(tx - 3.2, TORCH_Y + 4), (tx + 3.2, TORCH_Y + 4), (tx + 2, TORCH_Y + 8), (tx - 2, TORCH_Y + 8)])
    pools = []
    for tx in SK_TORCHES:
        pools.append((radial(st, tx, TORCH_Y + 10, 74, 58, 32), TORCH, 0.78))
        pools.append((radial(st, tx, TORCH_Y, 22, 22, 12), TORCH, 0.38))
    lt = light_rgb(st, (90, 80, 82), pools)
    st.img = light_mult(st.img, lt)
    put(st, br, IRON, shade(st, br, base=110, bev=0.6, bev_k=1.4))
    flames_o, flames_c = st.m(), st.m()
    frnd = random.Random(sx(15))
    for tx in SK_TORCHES:
        fire(st, flames_o, flames_c, tx, TORCH_Y + 3, 11, 6, frnd)
    paint_fire(st, flames_o, flames_c)
    for tx in SK_TORCHES:
        st.img = add_light(st.img, radial(st, tx, TORCH_Y - 2, 12, 12, 8), TORCH, 0.4)
    return st.finish(transparent=False)


# ---------------------------------------------------------------- the Stockade: mid

GROUND_Y = 104


def stocks(st, m, x, base):
    """The pillory: two posts, a hinged board with three holes (neck and wrists), a small roof."""
    for px in (x - 14, x + 14):
        st.rect(m["post"], px - 1.8, base - 38, px + 1.8, base)
    st.rect(m["board"], x - 17, base - 30, x + 17, base - 22)
    st.line(m["seam"], [(x - 17, base - 26), (x + 17, base - 26)], 0.5)
    for hx, r in ((x - 8, 1.6), (x, 2.4), (x + 8, 1.6)):
        st.ellipse(m["hole"], hx, base - 26, r, r * 0.9)
    st.poly(m["roof"], [(x - 20, base - 38), (x, base - 45), (x + 20, base - 38), (x + 18, base - 36),
                        (x, base - 42), (x - 18, base - 36)])
    st.rect(m["post"], x - 16, base - 3, x + 16, base)


def overturned_table(st, m, x, base):
    """A table on its side: the top seen edge-on as a slab, two legs sticking out toward us."""
    st.poly(m["plank"], [(x - 4, base), (x - 4, base - 22), (x + 2, base - 24), (x + 2, base)])
    for ly in (base - 20, base - 6):
        st.poly(m["plank"], [(x + 2, ly), (x + 22, ly - 2), (x + 22, ly + 2), (x + 2, ly + 3)])
    st.poly(m["plank"], [(x - 30, base), (x - 28, base - 9), (x - 6, base - 9), (x - 6, base)])   # a bench beside it
    st.rect(m["plank"], x - 30, base - 11, x - 5, base - 9)


def bucket(st, m, x, base, tipped=False):
    if tipped:
        st.poly(m["bucket"], [(x - 6, base), (x - 4, base - 6), (x + 5, base - 7), (x + 6, base)])
        st.ellipse(m["spill"], x + 10, base - 0.5, 8, 1.2)
    else:
        st.poly(m["bucket"], [(x - 4, base - 8), (x + 4, base - 8), (x + 3.4, base), (x - 3.4, base)])
        st.rect(m["hoops"], x - 4.3, base - 6.5, x + 4.3, base - 5.5)


def straw_heap(st, m, rnd, x, base, w, h):
    for _ in range(int(w * 12)):
        u = rnd.random()
        sx_ = x - w / 2 + w * u
        top = base - h * math.sin(math.pi * u) ** 0.7 * rnd.uniform(0.6, 1.0)
        a = rnd.uniform(-0.9, 0.9)
        ln = rnd.uniform(2, 5)
        st.line(m["straw"], [(sx_, rnd.uniform(top, base)), (sx_ + ln * math.cos(a), rnd.uniform(top, base))], 0.6)


def rack(st, m, x, base, tilt):
    """A weapon rack knocked over against the wall: a leaning frame with two spears and a sword left in it."""
    def tp(px, py):
        return (x + px + tilt * (base - py), py)
    for px in (0, 26):
        st.poly(m["frame"], [tp(px - 1.4, base), tp(px + 1.4, base), tp(px + 1.4, base - 34), tp(px - 1.4, base - 34)])
    st.poly(m["frame"], [tp(-2, base - 31), tp(28, base - 31), tp(28, base - 28.5), tp(-2, base - 28.5)])
    for px, ln in ((7, 44), (13, 40)):
        st.line(m["shaft"], [tp(px, base), tp(px, base - ln)], 0.9)
        a, b = tp(px, base - ln), tp(px, base - ln - 5)
        st.poly(m["metal"], [(a[0] - 1.4, a[1]), (b[0], b[1]), (a[0] + 1.4, a[1])])
    st.line(m["metal"], [tp(20, base - 4), tp(20, base - 30)], 1.0)
    st.rect(m["frame"], tp(17, base - 8)[0], base - 8, tp(23, base - 8)[0], base - 6.5)


def make_stockade_mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(31))
    # Ground: a strip of worn flagstone.
    g = ground_mask(st, sx(32), GROUND_Y, amp=1.2)
    gn = st.noise(60, 4, sx(33), octaves=3, amp=0.9)
    put(st, g, STONE, shade(st, g, base=104, bev=1.6, bev_k=1.0, top=24, bottom=-30, y0=GROUND_Y - 2, y1=128,
                            terms=[(gn, 0.8), st.grain(sx(34), 8)]), shadow=(0, -1.5, 3, 0.6))

    # The riot's banner: a Defias banner hung from the vault over the barricade (the kit's, as in the Deadmines).
    bm = {k: st.m() for k in ("pole", "pole_ends", "cloth", "trim_in", "mark_ring", "mark_hole", "mark")}
    banner(st, bm, 506, 0, 30, 56)
    row = Image.new("L", (st.W * S, 1))
    rp = row.load()
    for xx in range(st.W * S):
        u = xx / S
        rp[xx, 0] = int(128 + 46 * math.sin(u * 2 * math.pi / 8.0) + 18 * math.sin(u * 2 * math.pi / 3.2 + 1))
    folds = st.tile(row.resize((st.W * S, st.H * S)))
    put(st, bm["cloth"], CLOTH, shade(st, bm["cloth"], base=112, bev=1.5, bev_k=1.0, top=20, bottom=-40, y0=0, y1=60,
                                      terms=[(folds, 0.9), st.grain(sx(35), 5)]),
        outline=0.8, outline_col=(20, 4, 4), shadow=(3, 3, 3, 0.55))
    trim = sub(bm["cloth"], bm["trim_in"])
    put(st, trim, BRASS, shade(st, trim, base=110, bev=0.6, bev_k=1.0, terms=[(folds, 0.6)]))
    mark = ImageChops.lighter(sub(bm["mark_ring"], bm["mark_hole"]), bm["mark"])
    put(st, mark, [(0, (14, 8, 6)), (128, (34, 22, 18)), (255, (70, 50, 40))],
        shade(st, mark, base=128, bev=0.8, bev_k=1.4, terms=[(folds, 0.5)]))
    put(st, bm["pole"], WOOD_DARK, shade(st, bm["pole"], base=128, bev=1.0, bev_k=1.5))
    put(st, bm["pole_ends"], BRASS, shade(st, bm["pole_ends"], base=140, bev=0.8, bev_k=1.5))

    pm = {k: st.m() for k in ("post", "board", "seam", "hole", "roof", "plank", "bucket", "hoops", "spill", "straw",
                               "frame", "shaft", "metal", "body", "gaps", "nails", "barrel", "lid")}
    base = GROUND_Y + 6
    stocks(st, pm, 70, base)
    overturned_table(st, pm, 300, base + 1)
    # The barricade: crates and barrels piled under the banner.
    crate(st, pm, 470, base, 34, 28)
    crate(st, pm, 504, base + 1, 30, 24)
    crate(st, pm, 486, base - 28, 28, 22)
    barrel(st, pm, 536, base + 1, 20, 26)
    rack(st, pm, 640, base, 0.32)
    barrel(st, pm, 760, base + 1, 22, 28)
    barrel(st, pm, 782, base + 2, 20, 25)
    bucket(st, pm, 160, base + 1)
    bucket(st, pm, 352, base + 2, tipped=True)
    bucket(st, pm, 900, base + 1)
    for x, w, h in ((128, 30, 7), (228, 20, 5), (420, 26, 6), (700, 34, 8), (868, 24, 6), (990, 30, 7)):
        straw_heap(st, pm, rnd, x, base + 1, w, h)

    solid = st.m()
    for k in ("post", "board", "plank", "body", "barrel", "bucket", "frame"):
        solid = ImageChops.lighter(solid, pm[k])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.9), (0, 0, 0)))

    vgrain = streaks(st, sx(36), vertical=True, density=1.6)
    hgrain = streaks(st, sx(37), vertical=False, density=1.6)
    rust = st.noise(80, 6, sx(38), octaves=3, amp=0.9)
    put(st, pm["post"], WOOD_DARK, shade(st, pm["post"], base=124, bev=1.0, bev_k=1.4, terms=[(vgrain, 0.7)]), outline=0.6)
    put(st, pm["roof"], WOOD_DARK, shade(st, pm["roof"], base=132, bev=0.8, bev_k=1.4, terms=[(hgrain, 0.6)]), outline=0.5)
    put(st, pm["board"], WOOD, shade(st, pm["board"], base=124, bev=1.0, bev_k=1.2, terms=[(hgrain, 0.8)]), outline=0.6)
    st.img.alpha_composite(tinted(pm["seam"], (12, 7, 3), 0.85))
    st.img.alpha_composite(tinted(mul(pm["hole"], pm["board"]), (6, 4, 3), 0.95))
    put(st, pm["plank"], WOOD, shade(st, pm["plank"], base=116, bev=1.0, bev_k=1.2, terms=[(hgrain, 0.8)]), outline=0.6)
    put(st, pm["body"], WOOD, shade(st, pm["body"], base=118, bev=1.2, bev_k=1.0, terms=[(hgrain, 0.8)]),
        outline=0.8, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(pm["gaps"], (14, 8, 4), 0.85))
    put(st, pm["frame"], WOOD_DARK, shade(st, pm["frame"], base=130, bev=1.0, bev_k=1.4, terms=[(vgrain, 0.7)]))
    st.img.alpha_composite(tinted(pm["nails"], (120, 112, 104), 0.8))
    put(st, pm["barrel"], WOOD, shade(st, pm["barrel"], base=112, bev=4.0, bev_k=1.2, terms=[(vgrain, 0.7)]),
        outline=0.8, outline_col=(8, 5, 2))
    put(st, pm["lid"], WOOD_DARK, shade(st, pm["lid"], base=150, bev=0.8, bev_k=1.0))
    put(st, pm["hoops"], IRON, shade(st, pm["hoops"], base=126, bev=0.8, bev_k=1.6, terms=[(rust, 0.4)]))
    put(st, pm["bucket"], WOOD, shade(st, pm["bucket"], base=110, bev=1.2, bev_k=1.2, terms=[(vgrain, 0.5)]), outline=0.5)
    st.img.alpha_composite(tinted(pm["spill"], (10, 12, 16), 0.7))
    put(st, pm["shaft"], WOOD, shade(st, pm["shaft"], base=140, bev=0.5, bev_k=1.4), outline=0.4)
    put(st, pm["metal"], IRON, shade(st, pm["metal"], base=160, bev=0.6, bev_k=1.6), outline=0.4)
    put(st, pm["straw"], STRAW, shade(st, pm["straw"], base=136, bev=0, terms=[st.grain(sx(39), 16)]))

    # Light: a cool dim ambient, warm torch pools that line up with the wall's torches at rest, a soft key from above.
    pools = [(radial(st, tx, 60, 90, 60, 36), TORCH, 0.75) for tx in (24, 330, 620, 920)]
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.25 + 0.75 * u))
    lt = light_rgb(st, (100, 92, 96), pools + [(key, (60, 52, 44), 0.6)])
    st.img = light_mult(st.img, lt)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- the Stockade: floor

GRATE = (300, 28.5, 40, 7)          # x, top row, width, height: the drain grate behind the feet line


def make_stockade_floor():
    st = Strip(512, 128)
    W = st.W
    g = st.rect(st.m(), -2, FLOOR_LIP - 1.0, st.W + 2, 140)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-2)), P(3)), (0, 0, 0), 0.7))
    put(st, g, MORTAR, shade(st, g, base=100, bev=0, terms=[st.grain(sx(52), 8)]))
    # A kerb of long stones at the back.
    kerb = mul(st.rect(st.m(), -2, FLOOR_LIP - 1.0, W + 2, FLOOR_LIP + 3), g)
    sn = st.noise(80, 4, sx(53), octaves=2, amp=0.8)
    put(st, kerb, STONE, shade(st, kerb, base=110, bev=0.6, bev_k=0.8, top=22, bottom=-30, y0=FLOOR_LIP,
                               y1=FLOOR_LIP + 3, terms=[(sn, 0.6)]))
    # Flagstones in perspective, each course taller than the one behind it.
    edges = [FLOOR_LIP + 3]
    h = 3.8
    while edges[-1] < 132:
        edges.append(edges[-1] + h)
        h *= 1.24
    slabs, tone = courses(st, edges, 4.0, 8.0, sx(54), gap=0.7, tone_amp=24, slant=True)
    slabs = worn(st, slabs, sx(55), r=0.6, k=0.6)
    fn = st.noise(48, 8, sx(56), octaves=3, amp=0.9)
    put(st, slabs, STONE, shade(st, slabs, base=116, bev=0.5, bev_k=0.5, light=(0.0, -1.0),
                                terms=[(tone, 0.9), (fn, 0.7), st.grain(sx(57), 8)]))
    cr, cr_lip = cracks(st, sx(58), 20, 0, W, FLOOR_LIP + 4, 124, step=3.5, length=(8, 24))
    st.img.alpha_composite(tinted(mul(cr, slabs), (3, 3, 3), 0.85))

    # The drain grate: a dark sump under an iron grid set into the stones.
    gx, gy, gw, gh = GRATE
    sump = st.rect(st.m(), gx - gw / 2, gy, gx + gw / 2, gy + gh)
    st.img.alpha_composite(tinted(sump, (2, 2, 2), 0.95))
    grid = st.m()
    for k in range(11):
        x = gx - gw / 2 + gw * k / 10
        st.line(grid, [(x, gy), (x - 0.6, gy + gh)], 0.8)
    for yy in (gy + 0.4, gy + gh / 2, gy + gh - 0.4):
        st.line(grid, [(gx - gw / 2, yy), (gx + gw / 2, yy)], 0.8)
    frame = sub(st.rect(st.m(), gx - gw / 2 - 1.2, gy - 1, gx + gw / 2 + 1.2, gy + gh + 1.2), sump)
    rust = st.noise(40, 6, sx(59), octaves=3, amp=0.9)
    put(st, ImageChops.lighter(grid, frame), IRON, shade(st, ImageChops.lighter(grid, frame), base=128, bev=0.4,
                                                         bev_k=1.4, terms=[(rust, 0.6)]))

    # Straw blown across the stones, and a puddle.
    rnd = random.Random(sx(60))
    straw = st.m()
    for cx, cy, sxp, syp, n in ((80, 40, 40, 6, 60), (200, 70, 30, 8, 40), (420, 50, 50, 10, 60), (W / 2, 80, W / 2, 40, 80)):
        for _ in range(n):
            x = cx + rnd.uniform(-sxp, sxp)
            y = cy + rnd.uniform(-syp, syp)
            a = rnd.uniform(-0.8, 0.8)
            ln = rnd.uniform(2, 5) * (0.7 + (y - FLOOR_LIP) / 80)
            st.line(straw, [(x, y), (x + ln * math.cos(a), y + ln * 0.4 * math.sin(a))], 0.45)
    st.img.alpha_composite(tinted(scale_l(blur(offset(straw, P(0.3), P(0.5)), P(0.5)), 0.6), (0, 0, 0)))
    put(st, straw, STRAW, shade(st, straw, base=142, bev=0, terms=[st.grain(sx(61), 16)]))
    pud = st.m()
    for cx, cy, rx, ry in ((120, 78, 22, 3.2), (104, 79.5, 9, 2.2), (140, 77, 10, 2.4)):
        st.ellipse(pud, cx, cy, rx, ry)
    pud = blur(pud, P(0.7))
    st.img.alpha_composite(tinted(pud, (6, 7, 9), 0.8))

    # Light: the torches' warm key on the back of the floor, the front falling into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * smoothstep(0.0, 0.1, u) * (1 - u) ** 1.3)
    lt = light_rgb(st, (94, 88, 92), [(key, (156, 112, 80), 1.1)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y - 6), P(128), lambda u: 255 * u ** 0.9)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (3, 3, 4), 0.66))
    glint = st.m()
    st.ellipse(glint, 116, 78, 6, 0.6)
    st.ellipse(glint, 128, 77.6, 2.5, 0.4)
    st.img = add_light(st.img, mul(blur(glint, P(0.5)), pud), TORCH, 0.3)
    return st.finish(transparent=True)


JOBS = [
    ("stockade_far", make_stockade_far),
    ("stockade_mid", make_stockade_mid),
    ("stockade_floor", make_stockade_floor),
]
