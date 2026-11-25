"""The Scarlet Monastery's Library (#85): the Crusade's stacks by candlelight, where Houndmaster Loksey and Arcanist
Doan keep their books. Warm dark wood everywhere, moonlight only at the windows.

Layer                  Size      y    Speed  Contents
scarlet_library_far    1024x128   0   0.25   opaque: floor-to-vault bookshelves of dark oak, every shelf packed with
                                             books (crimson, green, blue, brown and black spines, some leaning, gilt
                                             bands), a brass rail along the top with two rolling ladders on it (the
                                             one at x 140 and the moonlit window at x 270 are floor 1's landmark; the
                                             other stands at x 772), three pointed windows in stone bays with the moon in the first, cool moon
                                             shafts, a dark timber ceiling. Its bottom rows hide behind mid.
scarlet_library_mid    1024x128   0   0.6    transparent: two Scarlet banners, reading lecterns with open books and
                                             candles, a long reading table with stacked tomes, an open book, scrolls
                                             and a candle, a standing candle tree, piles of tomes and rolled scrolls on
                                             the floor, a step stool, on a strip of warm flagstone (y 104+).
scarlet_library_floor   512x128  88   1.0    transparent rows 0..20, then a kerb and warm flagstones under a crimson
                                             runner with gold bands (the feet line runs along it), dropped pages,
                                             a fallen open book and an ink blot; the front darkens where the intents
                                             sit.
"""

from stage.scarlet_kit import *  # noqa: F401,F403
from stage.scarlet_kit import P, Strip  # noqa: F401
from stage.shadowfang import paint_night

SEED = 8520

OAK = [(0, (6, 3, 2)), (60, (22, 12, 6)), (128, (48, 28, 14)), (180, (80, 52, 28)), (230, (124, 88, 52)),
       (255, (170, 130, 86))]
SANDSTONE = [(0, (6, 5, 4)), (50, (26, 21, 17)), (100, (56, 46, 36)), (128, (78, 64, 50)), (165, (108, 90, 70)),
             (205, (146, 124, 98)), (240, (188, 166, 134)), (255, (222, 204, 172))]
SPINES = [(92, 18, 18), (34, 54, 30), (28, 36, 64), (70, 44, 22), (20, 16, 14), (96, 72, 30), (56, 22, 40),
          (110, 92, 66)]
MOONLIGHT = (120, 150, 200)


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- books

def fill_shelf(st, masks, rnd, x0, x1, y_top, y_bot, lean_p=0.08, gap_p=0.05):
    """Packs one shelf between x0 and x1 with books: varied widths and heights, the odd one leaning on its
    neighbour, the odd gap. Each spine goes into masks['c%d'] by colour, gilt bands into masks['gilt']."""
    x = x0 + rnd.uniform(0, 1.5)
    hmax = y_bot - y_top - 1.2
    while x < x1 - 1.5:
        if rnd.random() < gap_p:
            x += rnd.uniform(2, 6)
            continue
        w = rnd.uniform(1.4, 3.4)
        h = hmax * rnd.uniform(0.62, 1.0)
        c = rnd.randrange(len(SPINES))
        m = masks["c%d" % c]
        if rnd.random() < lean_p and x + w + h * 0.5 < x1:
            # Leaning to the right on the next book.
            lean = h * 0.45
            st.poly(m, [(x, y_bot), (x + w, y_bot), (x + w + lean, y_bot - h + 1), (x + lean, y_bot - h)])
            x += w + lean
            continue
        st.rect(m, x, y_bot - h, x + min(w, x1 - x), y_bot)
        if w > 2.0 and rnd.random() < 0.6:
            for f in (0.16, 0.8):
                st.rect(masks["gilt"], x + 0.3, y_bot - h * f - 0.35, x + w - 0.3, y_bot - h * f + 0.35)
        x += w + rnd.uniform(0.0, 0.35)


def paint_books(st, masks, seed, gain=1.0):
    gr = st.grain(seed, 10)
    for i, col in enumerate(SPINES):
        m = masks["c%d" % i]
        stops = [(0, (4, 3, 3)), (128, tuple(int(c * gain) for c in col)),
                 (255, tuple(min(255, int(c * gain * 1.7 + 20)) for c in col))]
        st.img.alpha_composite(material(m, stops, shade(st, m, base=120, bev=0.7, bev_k=1.3, light=(-1.0, -0.2),
                                                        terms=[gr])))
    st.img.alpha_composite(tinted(masks["gilt"], (120, 92, 40), 0.55))


def book_masks(st):
    d = {"c%d" % i: st.m() for i in range(len(SPINES))}
    d["gilt"] = st.m()
    return d


# ---------------------------------------------------------------- far

WINDOWS = [270, 640, 900]
WIN_HW = 13
BAY_HW = 28                 # stone bay round each window
WIN_YS, WIN_YA, WIN_YB = 46, 24, 92
SHELF_TOP = 18
SHELF_ROWS = [18, 31.5, 45, 58.5, 72, 85.5, 99, 112.5, 126]
LADDERS = [(140, 154), (772, 760)]     # each ladder's foot x and its top x on the rail (the first is floor 1's)


def bays():
    """Shelf runs between the window bays: (x0, x1) in tile texels, wrapping past the tile end."""
    out = []
    xs = sorted(WINDOWS)
    for a, b in zip(xs, xs[1:] + [xs[0] + 1024]):
        out.append((a + BAY_HW, b - BAY_HW))
    return out


def make_scarlet_library_far():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(1))
    # Behind everything: the dark back of the shelves.
    st.img = Image.new("RGBA", st.size, (8, 5, 3, 255))

    # Stone bays round the windows: sandstone ashlar.
    bay = st.m()
    for wx in WINDOWS:
        st.rect(bay, wx - BAY_HW, 10, wx + BAY_HW, 130)
    edges = [4 + 9.2 * k for k in range(14)]
    blocks, tone = courses(st, edges, 1.6, 3.0, sx(2), gap=0.8, tone_amp=20)
    blocks = mul(worn(st, blocks, sx(3), r=0.8, k=0.7), bay)
    st.img.alpha_composite(material(bay, MORTAR, flat(st.size, 110)))
    chisel = st.noise(150, 20, sx(4), octaves=3, amp=1.0)
    st.img.alpha_composite(material(blocks, SANDSTONE, shade(st, blocks, base=112, bev=1.3, bev_k=1.3,
                                                             terms=[(tone, 0.7), (bevel(chisel, P(0.7), 1.0), 0.35),
                                                                    st.grain(sx(5), 6)])))
    # The windows: the night outside (the moon in the first), a stone surround, tracery and leading.
    openings, frames = st.m(), st.m()
    for wx in WINDOWS:
        st.poly(openings, lancet(wx - WIN_HW, wx + WIN_HW, WIN_YS, WIN_YA, WIN_YB))
        st.poly(frames, lancet(wx - WIN_HW - 4.5, wx + WIN_HW + 4.5, WIN_YS, WIN_YA - 5, WIN_YB + 3))
    sur = sub(frames, openings)
    drop(st, sur, 1.5, 2, 2, 0.8)
    fnoise = st.noise(90, 12, sx(6), octaves=2, amp=0.8)
    put(st, sur, SANDSTONE, shade(st, sur, base=136, bev=1.3, bev_k=1.6, terms=[(fnoise, 0.5)]))
    night = Image.new("RGBA", st.size, (0, 0, 0, 0))
    for i, wx in enumerate(WINDOWS):
        moon = (wx + 4, WIN_YA + 18, 5.5) if i == 0 else None
        part = paint_night(st, wx - WIN_HW, wx + WIN_HW, sx(10 + i), moon)
        part.putalpha(st.poly(st.m(), lancet(wx - WIN_HW, wx + WIN_HW, WIN_YS, WIN_YA, WIN_YB)))
        night.alpha_composite(part)
    st.img.alpha_composite(night)
    trac, lead = st.m(), st.m()
    for wx in WINDOWS:
        st.rect(trac, wx - 1.0, WIN_YS - 4, wx + 1.0, WIN_YB)
        st.rect(trac, wx - WIN_HW, 68, wx + WIN_HW, 69.6)
        for k in range(-6, 7):
            st.line(lead, [(wx + k * 4.5 - 30, WIN_YB), (wx + k * 4.5 + 30, WIN_YB - 60)], 0.25)
            st.line(lead, [(wx + k * 4.5 + 30, WIN_YB), (wx + k * 4.5 - 30, WIN_YB - 60)], 0.25)
    st.img.alpha_composite(tinted(mul(lead, openings), (6, 8, 12), 0.5))
    trac = mul(trac, openings)
    st.img.alpha_composite(material(trac, SANDSTONE, shade(st, trac, base=72, bev=0.6, bev_k=1.4, light=(0.6, -0.8))))
    st.img.alpha_composite(tinted(blur(sub(openings, grow(openings, -P(1.5))), P(0.5)), (5, 4, 6), 0.8))

    # The shelves: a carcass of oak (uprights, boards, a cornice), packed with books.
    carcass = st.m()
    shelves = st.m()
    for x0, x1 in bays():
        st.rect(carcass, x0, SHELF_TOP - 4, x1, 130)
        n = max(1, int(round((x1 - x0) / 62)))
        for k in range(n + 1):
            ux = x0 + (x1 - x0) * k / n
            st.rect(shelves, ux - 2.2, SHELF_TOP - 2, ux + 2.2, 130)
        for yb in SHELF_ROWS:
            st.rect(shelves, x0, yb - 1.4, x1, yb + 0.6)
        st.rect(shelves, x0 - 2, SHELF_TOP - 6, x1 + 2, SHELF_TOP - 2)
    # Inside each cubby: deep shadow at the back, a little lighter toward the front edge.
    back = st.noise(80, 8, sx(20), octaves=2, amp=0.6)
    st.img.alpha_composite(material(carcass, OAK, shade(st, carcass, base=58, bev=0, terms=[(back, 0.5)])))
    bk = book_masks(st)
    for x0, x1 in bays():
        n = max(1, int(round((x1 - x0) / 62)))
        for k in range(n):
            a = x0 + (x1 - x0) * k / n + 2.4
            b = x0 + (x1 - x0) * (k + 1) / n - 2.4
            for yt, yb in zip(SHELF_ROWS, SHELF_ROWS[1:]):
                fill_shelf(st, bk, rnd, a, b, yt + 0.6, yb - 1.4)
    paint_books(st, bk, sx(21), gain=1.2)
    # The shadow each board casts on the books below it.
    sh_m = st.m()
    for yb in SHELF_ROWS:
        st.rect(sh_m, -2, yb + 0.6, W + 2, yb + 3.2)
    st.img.alpha_composite(tinted(mul(blur(sh_m, P(1.2)), carcass), (2, 1, 1), 0.7))
    vgrain = streaks(st, sx(22), vertical=True, density=1.4)
    hgrain = streaks(st, sx(23), vertical=False, density=1.4)
    drop(st, shelves, 1.0, 1.0, 1.2, 0.6)
    put(st, shelves, OAK, shade(st, shelves, base=124, bev=0.8, bev_k=1.4, terms=[(hgrain, 0.5), (vgrain, 0.4)]),
        outline=0.3, outline_col=(4, 2, 1))
    # A carved crest over each run: a pointed gable with a small sunburst.
    crest, crest_sun = st.m(), st.m()
    for x0, x1 in bays():
        cx = (x0 + x1) / 2
        st.poly(crest, [(cx - 16, SHELF_TOP - 6), (cx, SHELF_TOP - 12), (cx + 16, SHELF_TOP - 6)])
        sunburst(st, crest_sun, cx, SHELF_TOP - 8, 2.6, rays=8)
    put(st, crest, OAK, shade(st, crest, base=118, bev=0.8, bev_k=1.4))
    put(st, mul(crest_sun, crest), GOLD, shade(st, crest_sun, base=96, bev=0.4, bev_k=1.0))

    # The brass rail and the rolling ladder on it.
    rail, lad = st.m(), st.m()
    for x0, x1 in bays():
        st.rect(rail, x0, SHELF_TOP + 1.0, x1, SHELF_TOP + 2.2)
    hooks = st.m()
    for fx, tx in LADDERS:
        for dx in (0, 11):
            st.line(lad, [(tx + dx, SHELF_TOP + 1.6), (fx + dx, 112)], 1.6)
        for k in range(1, 14):
            u = k / 14.0
            y = SHELF_TOP + 1.6 + (112 - SHELF_TOP - 1.6) * u
            x = tx + (fx - tx) * u
            st.line(lad, [(x, y), (x + 11, y)], 1.0)
        for dx in (0, 11):
            st.ellipse(hooks, tx + dx, SHELF_TOP + 1.6, 1.6, 1.6)
            st.ellipse(hooks, fx + dx, 112, 1.8, 1.8)
    drop(st, lad, 2.5, 1.2, 1.6, 0.8)
    put(st, rail, GOLD, shade(st, rail, base=104, bev=0.5, bev_k=1.4))
    put(st, lad, OAK, shade(st, lad, base=150, bev=0.6, bev_k=1.4, terms=[(vgrain, 0.4)]), outline=0.4,
        outline_col=(4, 2, 1))
    put(st, hooks, GOLD, shade(st, hooks, base=110, bev=0.6, bev_k=1.4))

    # The ceiling: dark timber beams over the stacks.
    ceil = st.rect(st.m(), -2, -2, W + 2, 8)
    put(st, ceil, OAK, shade(st, ceil, base=70, bev=0, terms=[(hgrain, 0.5)]))
    beams = st.m()
    for k in range(16):
        x = k * 64 + 20
        st.poly(beams, [(x - 3, -2), (x + 3, -2), (x + 2, 9), (x - 2, 9)])
    st.rect(beams, -2, 7, W + 2, 10)
    put(st, beams, OAK, shade(st, beams, base=96, bev=0.8, bev_k=1.4, terms=[(vgrain, 0.4)]))

    # Light: a warm candlelit ambient with pools where the lecterns stand, cold light round the windows.
    pools = []
    for x, y, rx in ((60, 96, 70), (430, 92, 80), (760, 96, 80), (1000, 94, 60)):
        pools.append((radial(st, x, y, rx, 46, 30), CANDLE, 0.62))
    for wx in WINDOWS:
        pools.append((radial(st, wx + 10, 90, 44, 30, 20), MOONLIGHT, 0.45))
    lt = light_rgb(st, (150, 128, 110), pools)
    keep = st.img.copy()
    st.img = light_mult(st.img, lt)
    keep.putalpha(openings)
    st.img.alpha_composite(keep)
    shafts = st.m()
    for wx in WINDOWS:
        st.poly(shafts, [(wx - 10, WIN_YS - 8), (wx + 10, WIN_YS - 14), (wx + 58, 128), (wx + 26, 128)])
    fade = profile_v(st.size, P(WIN_YS - 20), P(128), lambda u: 255 * (1 - u) ** 0.8 * smoothstep(0, 0.12, u))
    st.img = add_light(st.img, mul(sub(blur(shafts, P(5)), openings), fade), MOONLIGHT, 0.3)
    top = profile_v(st.size, 0, P(26), lambda u: 255 * (1 - u) ** 1.4)
    st.img.alpha_composite(tinted(top, (2, 1, 1), 0.7))
    low = profile_v(st.size, P(78), P(128), lambda u: 255 * u)
    st.img.alpha_composite(tinted(low, (3, 2, 2), 0.4))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- mid

GROUND_Y = 104


def lectern(st, m, x, base, flames, book=True):
    """A reading lectern: a cross foot, a turned post, a slanted desk with an open book and a candle on its corner."""
    st.poly(m["wood"], [(x - 9, base), (x + 9, base), (x + 7, base - 2.5), (x - 7, base - 2.5)])
    st.rect(m["wood"], x - 1.4, base - 30, x + 1.4, base - 2)
    st.ellipse(m["wood"], x, base - 14, 2.6, 1.6)
    st.poly(m["wood"], [(x - 12, base - 32), (x + 12, base - 38), (x + 12, base - 35), (x - 12, base - 29.5)])
    st.rect(m["wood"], x - 12, base - 31, x - 9, base - 28.5)
    if book:
        st.poly(m["page"], [(x - 10, base - 32.6), (x - 0.5, base - 36.4), (x - 0.5, base - 35.2),
                            (x - 10, base - 31.4)])
        st.poly(m["page"], [(x + 0.5, base - 36.9), (x + 10, base - 39.6), (x + 10, base - 38.2),
                            (x + 0.5, base - 35.6)])
        st.poly(m["page"], [(x - 0.6, base - 36.6), (x + 0.6, base - 37.2), (x + 0.6, base - 35.2),
                            (x - 0.6, base - 35)])
        st.poly(m["cover"], [(x - 11, base - 31.2), (x + 11, base - 37.4), (x + 11, base - 36.5), (x - 11, base - 30.3)])
        for k in range(3):
            y = base - 33.0 - k * 0.6
            st.line(m["ink"], [(x - 8.5, y), (x - 2.5, y - 2.3)], 0.2)
    st.rect(m["iron"], x + 9, base - 39.5, x + 13, base - 38)
    flames.append(candle(st, m["wax"], x + 11, base - 39.5, 4.5))


def tome_stack(st, m, rnd, x, base, n):
    """Books lying flat, piled up, each a little off the one below."""
    y = base
    for _ in range(n):
        w = rnd.uniform(8, 13)
        h = rnd.uniform(1.8, 2.8)
        dx = rnd.uniform(-1.5, 1.5)
        c = rnd.randrange(len(SPINES))
        st.rect(m["c%d" % c], x + dx - w / 2, y - h, x + dx + w / 2, y)
        st.rect(m["pages"], x + dx + w / 2 - 0.6, y - h + 0.5, x + dx + w / 2, y - 0.4)
        y -= h


def scroll(st, m, x, y, ln, r=1.2, a=0.0):
    """A rolled scroll lying on its side, its rolled ends showing."""
    c, s = math.cos(a), math.sin(a)
    st.line(m["scroll"], [(x - c * ln / 2, y - s * ln / 2), (x + c * ln / 2, y + s * ln / 2)], r * 2)
    st.ellipse(m["scroll_end"], x + c * ln / 2, y + s * ln / 2, r * 0.6, r)


def make_scarlet_library_mid():
    st = Strip(1024, 128)
    rnd = random.Random(sx(100))
    g = ground_mask(st, sx(101), GROUND_Y, amp=0.6)
    slabs, tone = courses(st, [GROUND_Y - 2, GROUND_Y + 6, GROUND_Y + 15, GROUND_Y + 26], 2.6, 5.0, sx(102),
                          gap=0.7, tone_amp=18)
    slabs = mul(slabs, g)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-1.5)), P(3)), (0, 0, 0), 0.6))
    put(st, g, MORTAR, shade(st, g, base=110, bev=0, terms=[st.grain(sx(103), 8)]))
    gn = st.noise(60, 4, sx(104), octaves=3, amp=0.9)
    put(st, slabs, SANDSTONE, shade(st, slabs, base=104, bev=1.0, bev_k=1.0, top=10, bottom=-40, y0=GROUND_Y - 2,
                                    y1=128, terms=[(tone, 0.8), (gn, 0.7), st.grain(sx(105), 8)]))

    bm = {k: st.m() for k in BANNER_KEYS}
    scarlet_banner(st, bm, 196, 0, 24, 50, sx(110))
    scarlet_banner(st, bm, 812, 0, 26, 56, sx(111))

    pm = {k: st.m() for k in ("wood", "page", "cover", "ink", "iron", "wax", "pages", "scroll", "scroll_end")}
    bk = book_masks(st)
    for k in ("pages", "scroll", "scroll_end"):
        bk[k] = pm[k]
    base = GROUND_Y + 6
    flames = []
    lectern(st, pm, 84, base, flames)
    lectern(st, pm, 352, base + 1, flames)
    lectern(st, pm, 742, base, flames)

    # The reading table: a long top on trestles, tomes, an open book, scrolls and a candle.
    tx0, tx1 = 470, 560
    st.rect(pm["wood"], tx0, base - 22, tx1, base - 19)
    st.rect(pm["wood"], tx0 + 2, base - 19, tx1 - 2, base - 17.5)
    for lx in (tx0 + 6, tx1 - 9):
        st.rect(pm["wood"], lx, base - 18, lx + 3, base)
        st.poly(pm["wood"], [(lx - 4, base), (lx + 7, base), (lx + 5, base - 2), (lx - 2, base - 2)])
    st.rect(pm["wood"], tx0 + 8, base - 8, tx1 - 8, base - 6.6)
    tome_stack(st, bk, rnd, tx0 + 12, base - 22, 5)
    tome_stack(st, bk, rnd, tx1 - 14, base - 22, 3)
    st.poly(pm["page"], [(tx0 + 30, base - 22), (tx0 + 39, base - 24.5), (tx0 + 39, base - 22.6), (tx0 + 30, base - 21.6)])
    st.poly(pm["page"], [(tx0 + 40, base - 24.5), (tx0 + 49, base - 22), (tx0 + 49, base - 21.6), (tx0 + 40, base - 22.6)])
    scroll(st, pm, tx0 + 62, base - 23.4, 12, 1.1)
    scroll(st, pm, tx0 + 60, base - 25.6, 9, 1.0, -0.1)
    flames.append(candle(st, pm["wax"], tx1 - 26, base - 22, 6))
    st.ellipse(pm["iron"], tx1 - 26, base - 22.2, 2.6, 0.8)

    # A standing candle tree.
    cx, ctop = 620, base - 52
    st.rect(pm["iron"], cx - 0.9, ctop + 4, cx + 0.9, base - 3)
    for dx in (-6, 0, 6):
        st.line(pm["iron"], [(cx, base - 5), (cx + dx * 1.3, base)], 1.2)
    for dx, dy in ((-9, 6), (9, 6), (0, 0), (-5, 16), (5, 16)):
        st.line(pm["iron"], [(cx, ctop + dy + 6), (cx + dx, ctop + dy + 3)], 0.9)
        st.ellipse(pm["iron"], cx + dx, ctop + dy + 3, 2.2, 0.8)
        flames.append(candle(st, pm["wax"], cx + dx, ctop + dy + 3, rnd.uniform(3, 6), w=1.0))

    # Piles on the floor: tomes and scrolls, a step stool.
    for x, n in ((150, 4), (166, 2), (300, 6), (418, 3), (676, 5), (870, 4), (960, 3)):
        tome_stack(st, bk, rnd, x, base + 1, n)
    for x, a in ((182, 0.1), (316, -0.05), (690, 0.2), (884, -0.15), (980, 0.05)):
        scroll(st, pm, x, base - 0.5, rnd.uniform(9, 13), 1.2, a)
    st.rect(pm["wood"], 904, base - 9, 922, base - 7)
    for lx in (906, 918):
        st.rect(pm["wood"], lx - 1, base - 7, lx + 1, base)

    solid = mask_union(pm["wood"], *[bk["c%d" % i] for i in range(len(SPINES))])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    drop(st, foot, 3, 1, 3, 0.9)
    hgrain = streaks(st, sx(130), vertical=False, density=1.6)
    put(st, pm["wood"], OAK, shade(st, pm["wood"], base=126, bev=0.9, bev_k=1.3, terms=[(hgrain, 0.7)]),
        outline=0.6, outline_col=(4, 2, 1))
    paint_books(st, bk, sx(131), gain=1.0)
    st.img.alpha_composite(tinted(pm["pages"], (130, 120, 96), 0.7))
    put(st, pm["cover"], CRIMSON, shade(st, pm["cover"], base=96, bev=0.3, bev_k=1.0))
    put(st, pm["page"], IVORY, shade(st, pm["page"], base=108, bev=0.4, bev_k=1.0))
    st.img.alpha_composite(tinted(mul(pm["ink"], pm["page"]), (40, 30, 24), 0.5))
    put(st, pm["scroll"], IVORY, shade(st, pm["scroll"], base=100, bev=0.6, bev_k=1.4, light=(0.0, -1.0)), outline=0.3)
    put(st, pm["scroll_end"], IVORY, shade(st, pm["scroll_end"], base=70, bev=0.3, bev_k=1.0))
    put(st, pm["iron"], IRON, shade(st, pm["iron"], base=110, bev=0.8, bev_k=1.6), outline=0.4)
    put(st, pm["wax"], WAX, shade(st, pm["wax"], base=112, bev=0.6, bev_k=1.2, light=(0.0, -1.0)))
    paint_banners(st, bm, 0, 58, sx(140))

    # Light: a warm, low ambient with the candles' pools.
    pools = [(radial(st, fx, fy + 8, 30, 26, 16), CANDLE, 0.55) for fx, fy in flames]
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    st.img = light_mult(st.img, light_rgb(st, (132, 112, 96), pools + [(key, (46, 36, 28), 0.7)]))
    for fx, fy in flames:
        st.img = warm_flame(st, st.img, fx, fy, size=1.0, halo=1.0)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- floor

RUN_BACK = 28.0
RUN_FRONT = 41.5


def make_scarlet_library_floor():
    st = Strip(512, 128)
    W = st.W
    floor_base(st, sx(200), stops=SANDSTONE, tone=110, wmin=4.0, wmax=7.5)
    runner(st, sx(210), RUN_BACK, RUN_FRONT, motif="bands", n=24, base=110)
    # Dropped pages, a fallen open book, an ink blot.
    pg = pages(st, sx(220), [(60, 52, 22, 6), (210, 24.5, 18, 3), (330, 60, 30, 7), (450, 48, 16, 4),
                             (130, 84, 26, 5), (400, 96, 22, 4)])
    drop(st, pg, 0.4, 0.6, 0.5, 0.6)
    put(st, pg, IVORY, shade(st, pg, base=96, bev=0.3, bev_k=1.0, terms=[st.grain(sx(221), 10)]))
    lines = st.m()
    rnd = random.Random(sx(222))
    for _ in range(60):
        x, y = rnd.uniform(0, W), rnd.uniform(44, 100)
        st.line(lines, [(x - 1.2, y), (x + 1.2, y)], 0.2)
    st.img.alpha_composite(tinted(mul(lines, pg), (40, 32, 26), 0.4))
    book = st.m()
    cover = st.m()
    bx, by = 272, 66
    st.poly(cover, [(bx - 13, by + 2), (bx, by - 3), (bx + 13, by + 2), (bx, by + 4.6)])
    st.poly(book, [(bx - 11.5, by + 1.2), (bx, by - 2.2), (bx + 11.5, by + 1.2), (bx, by + 3.2)])
    st.line(book, [(bx, by - 2.6), (bx, by + 3.4)], 0.4)
    drop(st, cover, 0.8, 1, 1, 0.8)
    put(st, cover, CRIMSON, shade(st, cover, base=92, bev=0.4, bev_k=1.0))
    put(st, book, IVORY, shade(st, book, base=100, bev=0.5, bev_k=1.0))
    st.img.alpha_composite(tinted(st.line(st.m(), [(bx, by - 2.2), (bx, by + 3.0)], 0.5), (30, 22, 18), 0.6))
    blot = st.m()
    st.ellipse(blot, 360, 34.5, 4.5, 1.4)
    st.ellipse(blot, 365, 35.5, 2.0, 0.8)
    st.img.alpha_composite(tinted(blot, (8, 6, 10), 0.55))
    floor_light(st, (118, 102, 90), (160, 116, 76), key_gain=1.1, front_a=0.68)
    return st.finish(transparent=True)


JOBS = [
    ("scarlet_library_far", make_scarlet_library_far),
    ("scarlet_library_mid", make_scarlet_library_mid),
    ("scarlet_library_floor", make_scarlet_library_floor),
]
