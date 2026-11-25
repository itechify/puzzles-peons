"""The Scarlet Monastery's Cathedral (#85): the nave where High Inquisitor Whitemane and Commander Mograine hold court,
pale limestone under rib vaults, the great stained-glass window of the Crusade's sunburst.

Layer                    Size      y    Speed  Contents
scarlet_cathedral_far    1024x128   0   0.25   opaque: pale limestone ashlar between clustered piers with capitals, rib
                                               vaults springing into the dark, a triforium of small blind arches,
                                               pointed arcade arches onto the dark aisles (each with a dim aisle
                                               window), the great stained-glass window (x 268, floor 1's landmark: a
                                               rose with the gold sunburst over three lights of crimson, gold and blue
                                               glass) throwing coloured light down the wall, and through a deep bay
                                               the far altar (x 610): a crimson frontal, gold candlesticks, a small
                                               round window over it. Its bottom rows hide behind mid.
scarlet_cathedral_mid    1024x128   0   0.6    transparent: two great columns close to us in shade, hanging Scarlet
                                               banners, gold standing candelabras, rows of dark oak pews with carved
                                               ends, a brass lectern with an open book, on a strip of nave stone
                                               (y 104+).
scarlet_cathedral_floor   512x128  88   1.0    transparent rows 0..20, then a stone step and a checkered marble nave
                                               (cream and dark green-black, in perspective) under a long crimson
                                               runner with gold borders and sunbursts (the feet line runs along it);
                                               the front darkens where the intents sit.
"""

from stage.scarlet_kit import *  # noqa: F401,F403
from stage.scarlet_kit import P, Strip  # noqa: F401
from stage.shadowfang import candelabra

SEED = 8540

GLASS = {"red": (150, 22, 26), "gold": (176, 120, 30), "blue": (30, 44, 120), "purple": (76, 26, 90),
         "green": (26, 84, 56)}
COLD = (110, 124, 150)
MARBLE_D = [(0, (2, 4, 4)), (60, (8, 13, 12)), (128, (20, 27, 25)), (180, (40, 48, 44)), (230, (76, 84, 78)),
            (255, (120, 126, 118))]
MARBLE_L = [(0, (12, 11, 10)), (60, (46, 43, 39)), (128, (96, 90, 82)), (180, (134, 127, 116)), (230, (172, 165, 150)),
            (255, (208, 202, 186))]
OAK = [(0, (8, 4, 3)), (60, (26, 14, 8)), (128, (54, 32, 18)), (180, (86, 56, 32)), (230, (130, 92, 58)),
       (255, (176, 136, 96))]


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- far

PIERS = [52, 196, 340, 520, 700, 880]
GREAT_X = 268                       # the great window (floor 1's landmark)
ALTAR_X = 610                       # the bay onto the far altar
ARCADES = [124, 430, 790, 978]      # arcade arches onto the aisles
ARC_YS, ARC_YA = 64, 38             # arcade springing and apex
WIN_X0, WIN_X1, WIN_YS, WIN_YA, WIN_YB = GREAT_X - 34, GREAT_X + 34, 46, 12, 96
ROSE = (GREAT_X, 34, 17)


def bay_half(cx):
    """Half the clear width between the piers either side of bay centre cx."""
    xs = PIERS + [PIERS[0] + 1024]
    for a, b in zip(xs, xs[1:]):
        if a < cx < b:
            return (b - a) / 2 - 14
    return 50


def make_scarlet_cathedral_far():
    st = Strip(1024, 128)
    W = st.W

    # Ashlar: long, low courses of pale limestone.
    edges = [-1 + 8.6 * k for k in range(17)]
    blocks, tone = courses(st, edges, 2.4, 4.6, sx(1), gap=0.8, tone_amp=18)
    blocks = worn(st, blocks, sx(2), r=0.8, k=0.7)
    chisel = st.noise(150, 20, sx(3), octaves=3, amp=1.0)
    big = st.noise(10, 3, sx(4), octaves=2, amp=0.9)
    st.img = material(st.m(255), MORTAR, shade(st, st.m(255), base=128, bev=0, terms=[(big, 0.6), st.grain(sx(5), 10)]))
    st.img.alpha_composite(material(blocks, LIMESTONE, shade(st, blocks, base=114, bev=1.4, bev_k=1.3,
                                                             terms=[(tone, 0.7), (bevel(chisel, P(0.7), 1.0), 0.35),
                                                                    (big, 0.6), st.grain(sx(6), 6)])))

    # Arcade arches onto the dark aisles, each with a moulded surround and a dim aisle window inside.
    arch, arch_frame = st.m(), st.m()
    for cx in ARCADES:
        hw = bay_half(cx) - 6
        st.poly(arch, lancet(cx - hw, cx + hw, ARC_YS, ARC_YA, 130))
        st.poly(arch_frame, lancet(cx - hw - 5, cx + hw + 5, ARC_YS, ARC_YA - 6, 130))
    # The altar bay: wider and deeper, its arch higher.
    ahw = bay_half(ALTAR_X) - 4
    st.poly(arch, lancet(ALTAR_X - ahw, ALTAR_X + ahw, ARC_YS - 8, ARC_YA - 14, 130))
    st.poly(arch_frame, lancet(ALTAR_X - ahw - 6, ALTAR_X + ahw + 6, ARC_YS - 8, ARC_YA - 21, 130))
    frame = sub(arch_frame, arch)
    drop(st, frame, 2, 2.5, 2.5, 0.8)
    fnoise = st.noise(90, 12, sx(7), octaves=2, amp=0.8)
    put(st, frame, LIMESTONE, shade(st, frame, base=134, bev=1.6, bev_k=1.6, terms=[(fnoise, 0.5), st.grain(sx(8), 6)]))
    # Inside the aisles: near black, a faint far wall, a small blue aisle window low in each.
    st.img.alpha_composite(tinted(arch, (12, 11, 13), 0.95))
    aisle_win = st.m()
    for cx in ARCADES:
        st.poly(aisle_win, lancet(cx - 7, cx + 7, 74, 60, 94))
    st.img.alpha_composite(tinted(aisle_win, (28, 34, 54), 0.9))
    st.img.alpha_composite(tinted(blur(aisle_win, P(4)), (24, 30, 48), 0.5))
    mull = st.m()
    for cx in ARCADES:
        st.rect(mull, cx - 0.6, 62, cx + 0.6, 94)
        st.rect(mull, cx - 7, 80, cx + 7, 81)
    st.img.alpha_composite(tinted(mul(mull, aisle_win), (6, 6, 8), 0.9))
    # Aisle columns: dark shafts glimpsed inside.
    acol = st.m()
    for cx in ARCADES:
        hw = bay_half(cx) - 6
        for dx in (-hw * 0.45, hw * 0.45):
            st.rect(acol, cx + dx - 3, 50, cx + dx + 3, 130)
    acol = mul(acol, arch)
    st.img.alpha_composite(material(acol, LIMESTONE, shade(st, acol, base=58, bev=1.0, bev_k=1.0)))

    # The far altar, seen through its bay: a dim apse, a round window, the altar with a crimson frontal and candles.
    apse = st.m()
    st.poly(apse, lancet(ALTAR_X - 30, ALTAR_X + 30, ARC_YS - 4, ARC_YA - 4, 130))
    st.img.alpha_composite(tinted(apse, (26, 20, 18), 0.9))
    apse_bk = st.noise(30, 8, sx(9), octaves=2, amp=0.8)
    st.img.alpha_composite(material(apse, LIMESTONE, shade(st, apse, base=72, bev=0, top=-30, bottom=10, y0=30, y1=100,
                                                            terms=[(apse_bk, 0.4)])))
    rose2 = st.m()
    st.ellipse(rose2, ALTAR_X, 50, 8, 8)
    st.img.alpha_composite(tinted(rose2, (120, 30, 26), 0.9))
    sun2 = st.m()
    sunburst(st, sun2, ALTAR_X, 50, 6.5, rays=8)
    st.img.alpha_composite(tinted(sun2, (176, 120, 40), 0.85))
    st.img = add_light(st.img, radial(st, ALTAR_X, 50, 14, 14, 8), (150, 60, 30), 0.25)
    altar, frontal, gilt, wax = st.m(), st.m(), st.m(), st.m()
    st.rect(altar, ALTAR_X - 22, 84, ALTAR_X + 22, 100)
    st.rect(altar, ALTAR_X - 24, 82, ALTAR_X + 24, 85)
    st.rect(frontal, ALTAR_X - 18, 85, ALTAR_X + 18, 100)
    st.rect(gilt, ALTAR_X - 18, 85, ALTAR_X + 18, 86.5)
    sunburst(st, gilt, ALTAR_X, 92, 4.2, rays=8)
    st.rect(altar, ALTAR_X - 34, 98, ALTAR_X + 34, 104)     # the step
    flames = []
    for dx, hh in ((-16, 10), (-8, 7), (8, 7), (16, 10)):
        x = ALTAR_X + dx
        st.rect(gilt, x - 0.8, 82 - hh * 0.6, x + 0.8, 82)
        st.ellipse(gilt, x, 82, 2.2, 0.8)
        flames.append(candle(st, wax, x, 82 - hh * 0.6, 3.5, w=0.8, drip=False))
    st.rect(gilt, ALTAR_X - 0.8, 66, ALTAR_X + 0.8, 82)       # the altar cross-staff with a sun on top
    sunburst(st, gilt, ALTAR_X, 64, 3.6, rays=8)
    put(st, altar, LIMESTONE, shade(st, altar, base=110, bev=0.8, bev_k=1.2, top=10, bottom=-20, y0=82, y1=104))
    put(st, frontal, CRIMSON, shade(st, frontal, base=108, bev=0.5, bev_k=1.0, terms=[(folds_l(st, 4.0), 0.5)]))
    put(st, gilt, GOLD, shade(st, gilt, base=126, bev=0.5, bev_k=1.4))
    put(st, wax, WAX, shade(st, wax, base=120, bev=0.3, bev_k=1.0))
    alt_glow = radial(st, ALTAR_X, 78, 36, 24, 16)
    st.img = add_light(st.img, mul(alt_glow, apse), CANDLE, 0.22)
    for fx, fy in flames:
        st.img = warm_flame(st, st.img, fx, fy, size=0.7, halo=1.2)
    st.img.alpha_composite(tinted(sub(arch, apse), (5, 5, 7), 0.25))

    # The triforium: a band of small blind arches under the vault, and a string course under it.
    trif, trif_hole = st.m(), st.m()
    st.rect(trif, -2, 22, W + 2, 33)
    k = 0
    x = 2.0
    while x < W - 4:
        st.poly(trif_hole, lancet(x, x + 7, 28, 23.5, 33))
        x += 10.0
        k += 1
    trif = sub(trif, trif_hole)
    put(st, trif, LIMESTONE, shade(st, trif, base=110, bev=0.8, bev_k=1.4, terms=[(fnoise, 0.5)]))
    st.img.alpha_composite(tinted(mul(trif_hole, st.rect(st.m(), -2, 22, W + 2, 33)), (6, 5, 6), 0.85))
    string = st.rect(st.m(), -2, 33, W + 2, 36)
    put(st, string, LIMESTONE, shade(st, string, base=130, bev=0.8, bev_k=1.4, top=26, bottom=-30, y0=33, y1=36))
    st.img.alpha_composite(tinted(st.rect(st.m(), -2, 36, W + 2, 37.2), (6, 5, 5), 0.7))

    # The great window's bay: clear the triforium there, a deep moulded surround, the glass, tracery, the rose.
    gwin = st.m()
    st.poly(gwin, lancet(WIN_X0, WIN_X1, WIN_YS, WIN_YA, WIN_YB))
    gframe = st.m()
    st.poly(gframe, lancet(WIN_X0 - 8, WIN_X1 + 8, WIN_YS, WIN_YA - 8, WIN_YB + 4))
    gsill = st.rect(st.m(), WIN_X0 - 10, WIN_YB, WIN_X1 + 10, WIN_YB + 4)
    gsur = mask_union(sub(gframe, gwin), gsill)
    drop(st, gsur, 2, 2.5, 3, 0.85)
    put(st, gsur, LIMESTONE, shade(st, gsur, base=140, bev=1.8, bev_k=1.6, terms=[(fnoise, 0.5), st.grain(sx(10), 6)]))
    ring = sub(st.poly(st.m(), lancet(WIN_X0 - 4, WIN_X1 + 4, WIN_YS, WIN_YA - 4, WIN_YB)), gwin)
    st.img.alpha_composite(tinted(blur(ring, P(0.4)), (10, 8, 8), 0.55))

    # Glass: panes of crimson, gold, blue and purple, brighter toward the middle, behind lead and stone tracery.
    rnd = random.Random(sx(11))
    panes = {k: st.m() for k in GLASS}
    weights = [("red", 0.42), ("blue", 0.22), ("gold", 0.16), ("purple", 0.14), ("green", 0.06)]
    pw, ph = 4.0, 5.0
    y = WIN_YA
    while y < WIN_YB:
        x = WIN_X0
        while x < WIN_X1:
            r = rnd.random()
            acc = 0.0
            for name, wgt in weights:
                acc += wgt
                if r <= acc:
                    break
            st.rect(panes[name], x, y, x + pw, y + ph)
            x += pw
        y += ph
    glass = Image.new("RGBA", st.size, (0, 0, 0, 0))
    for name, m in panes.items():
        glass.alpha_composite(tinted(m, GLASS[name]))
    gl = st.noise(40, 20, sx(12), octaves=2, amp=0.8)
    lum = add_signed(profile_v(st.size, P(WIN_YA), P(WIN_YB), lambda u: 255 * (0.95 - 0.5 * u)), gl, 0.4)
    glass = light_mult(glass, Image.merge("RGB", [lum] * 3))
    glass.putalpha(gwin)
    st.img.alpha_composite(glass)
    # The rose: a ring of stone, a crimson field, the gold sunburst in glass.
    rx, ry, rr = ROSE
    rose_field = st.ellipse(st.m(), rx, ry, rr - 2.5, rr - 2.5)
    st.img.alpha_composite(tinted(rose_field, (120, 16, 20), 0.95))
    sb, sb_hole = st.m(), st.m()
    sunburst(st, sb, rx, ry, rr - 3.5, rays=16, hole=sb_hole)
    st.img.alpha_composite(tinted(sb, (196, 136, 36), 0.95))
    st.img.alpha_composite(tinted(sb_hole, (226, 186, 96), 0.95))
    lead = st.m()
    for k in range(int((WIN_X1 - WIN_X0) / pw) + 1):
        xx = WIN_X0 + k * pw
        st.line(lead, [(xx, WIN_YA), (xx, WIN_YB)], 0.35)
    yy = WIN_YA
    while yy < WIN_YB:
        st.line(lead, [(WIN_X0, yy), (WIN_X1, yy)], 0.35)
        yy += ph
    lead = sub(mul(lead, gwin), grow(st.ellipse(st.m(), rx, ry, rr, rr), 0))
    st.img.alpha_composite(tinted(lead, (8, 6, 8), 0.75))
    for i in range(16):
        a = 2 * math.pi * i / 16
        p = (rx + math.cos(a) * (rr - 3), ry + math.sin(a) * (rr - 3))
        st.line(lead, [p, (rx + math.cos(a) * (rr * 0.44), ry + math.sin(a) * (rr * 0.44))], 0.3)
    st.img.alpha_composite(tinted(mul(lead, rose_field), (8, 6, 8), 0.5))
    trac = st.m()
    st.ellipse(trac, rx, ry, rr + 1.6, rr + 1.6)
    trac = sub(trac, st.ellipse(st.m(), rx, ry, rr - 1.6, rr - 1.6))
    lights_x = [WIN_X0, GREAT_X - 11.3, GREAT_X + 11.3, WIN_X1]
    for xx in lights_x[1:-1]:
        st.rect(trac, xx - 1.5, ry + rr - 1, xx + 1.5, WIN_YB)
    for a, b in zip(lights_x, lights_x[1:]):
        st.poly(trac, lancet(a + 1.5, b - 1.5, 62, 55, 63))
        inner = st.poly(st.m(), lancet(a + 3.2, b - 3.2, 62, 57.5, 66))
        trac = sub(trac, inner)
    st.rect(trac, WIN_X0, 75, WIN_X1, 77)          # the transom
    trac = mul(trac, gwin)
    st.img.alpha_composite(material(trac, LIMESTONE, shade(st, trac, base=88, bev=0.8, bev_k=1.4)))
    lip = sub(gwin, grow(gwin, -P(1.5)))
    st.img.alpha_composite(tinted(blur(lip, P(0.5)), (6, 5, 6), 0.8))

    # Clustered piers: a fat central shaft with two slender shafts each side, capitals, bases.
    shafts, caps, bases = st.m(), st.m(), st.m()
    cyl_row = Image.new("L", (st.W * S, 1), 128)
    cp = cyl_row.load()
    parts = [(-12, 3.2), (-6.5, 4.6), (0, 7.0), (6.5, 4.6), (12, 3.2)]
    for px in PIERS:
        for dx, r in parts:
            st.rect(shafts, px + dx - r, 0, px + dx + r, 128)
        st.poly(caps, [(px - 18, 34), (px + 18, 34), (px + 15, 38), (px + 14, 41), (px - 14, 41), (px - 15, 38)])
        st.rect(caps, px - 19, 32, px + 19, 35)
        st.rect(bases, px - 18, 96, px + 18, 128)
        st.rect(bases, px - 20, 93, px + 20, 97)
    for xx in range(st.W * S):
        u = xx / S
        for px in PIERS:
            d = (u - px + st.W / 2) % st.W - st.W / 2
            for dx, r in parts:
                if abs(d - dx) <= r:
                    q = (d - dx + r) / (2 * r)
                    cp[xx, 0] = int(clamp(128 + 46 * math.sin(math.pi * clamp(q * 1.3)) - 62 * smoothstep(0.5, 1.0, q),
                                          0, 255))
    cyl = st.tile(cyl_row.resize((st.W * S, st.H * S)))
    # Rib vaults: pointed ribs from each capital to the next, and a diagonal one each way, into the dark.
    ribs = st.m()
    xs = PIERS + [PIERS[0] + 1024]
    for a, b in zip(xs, xs[1:]):
        m_ = (a + b) / 2
        st.line(ribs, [(a + 14 + (m_ - a - 14) * (i / 10) ** 1.1, 34 - 34 * math.sin(math.pi / 2 * i / 10) ** 0.9)
                       for i in range(11)], 2.6)
        st.line(ribs, [(b - 14 - (b - 14 - m_) * (i / 10) ** 1.1, 34 - 34 * math.sin(math.pi / 2 * i / 10) ** 0.9)
                       for i in range(11)], 2.6)
        for side, p in ((1, a), (-1, b)):
            st.line(ribs, [(p + side * (8 + 30 * (i / 8) ** 1.3), 33 - 30 * (i / 8) ** 0.7) for i in range(9)], 1.8)
    allp = mask_union(shafts, caps, bases)
    drop(st, mask_union(allp, ribs), 3, 2, 4, 0.8)
    pn = st.noise(40, 30, sx(13), octaves=3, amp=0.8)
    put(st, shafts, LIMESTONE, shade(st, shafts, base=122, bev=0.6, bev_k=1.0,
                                     terms=[(cyl, 1.0), (pn, 0.5), st.grain(sx(14), 6)]))
    rings = st.m()
    for px in PIERS:
        for yy in (60, 78):
            st.rect(rings, px - 13, yy, px + 13, yy + 1.6)
    put(st, rings, LIMESTONE, shade(st, rings, base=140, bev=0.5, bev_k=1.4))
    put(st, ribs, LIMESTONE, shade(st, ribs, base=120, bev=1.0, bev_k=1.6, terms=[(pn, 0.4)]))
    put(st, caps, LIMESTONE, shade(st, caps, base=138, bev=1.2, bev_k=1.6, top=20, bottom=-30, y0=32, y1=41,
                                   terms=[(cyl, 0.5), (pn, 0.4)]), outline=0.5, outline_col=(5, 4, 4), outline_a=0.6)
    leaf = st.m()
    for px in PIERS:
        for dx in (-12, -6, 0, 6, 12):
            st.poly(leaf, [(px + dx - 2.4, 41), (px + dx, 36), (px + dx + 2.4, 41)])
    st.img.alpha_composite(tinted(mul(leaf, caps), (40, 34, 26), 0.6))
    put(st, bases, LIMESTONE, shade(st, bases, base=124, bev=1.2, bev_k=1.4, top=20, bottom=-10, y0=93, y1=104,
                                    terms=[(pn, 0.4)]))

    # Light: a cool, dim ambient; the great window's colour falling down the wall to the right; the altar's glow.
    pools = [(radial(st, GREAT_X, 60, 60, 54, 26), (90, 40, 34), 0.6),
             (radial(st, GREAT_X + 30, 104, 64, 26, 22), (110, 50, 30), 0.55),
             (radial(st, ALTAR_X, 80, 70, 40, 28), CANDLE, 0.3)]
    for cx in ARCADES:
        pools.append((radial(st, cx, 80, 40, 30, 20), COLD, 0.18))
    lt = light_rgb(st, (138, 134, 142), pools)
    glass_keep = mask_union(gwin, apse)
    before = st.img.copy()
    st.img = light_mult(st.img, lt)
    keep = before.copy()
    keep.putalpha(mul(glass_keep, st.rect(st.m(), -2, 0, W + 2, 128)))
    st.img.alpha_composite(keep)
    # Coloured shafts from the great window, slanting down to the right.
    shaft_cols = [((176, 30, 30), -20, 0.22), ((190, 130, 40), -4, 0.18), ((60, 70, 170), 12, 0.16)]
    fade = profile_v(st.size, P(WIN_YS - 20), P(128), lambda u: 255 * (1 - u) ** 0.8 * smoothstep(0, 0.15, u))
    for col, dx, k in shaft_cols:
        beam = st.m()
        st.poly(beam, [(GREAT_X + dx - 5, WIN_YS - 16), (GREAT_X + dx + 5, WIN_YS - 16), (GREAT_X + dx + 64, 128),
                       (GREAT_X + dx + 46, 128)])
        st.img = add_light(st.img, mul(sub(blur(beam, P(4)), gwin), fade), col, k)
    st.img = add_light(st.img, radial(st, GREAT_X, 40, 44, 40, 20), (120, 40, 30), 0.12)

    # The vault: darkness from the top, so the names stay on black.
    ceil = profile_v(st.size, 0, P(30), lambda u: 255 * (1 - u) ** 1.4)
    st.img.alpha_composite(tinted(ceil, (2, 2, 4), 0.86))
    low = profile_v(st.size, P(80), P(128), lambda u: 255 * u)
    st.img.alpha_composite(tinted(low, (4, 4, 6), 0.45))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- mid

GROUND_Y = 104
COLUMNS = [500, 986]


def pew(st, m, x, base, w, h=16):
    """An oak pew seen from the front: a panelled back with a top rail, carved ends with round finials, the seat."""
    st.rect(m["oak"], x, base - h, x + w, base - h + 2.2)                    # top rail
    st.rect(m["oak"], x + 1, base - h + 2.2, x + w - 1, base - 5)            # back
    st.rect(m["oak"], x - 1, base - 6, x + w + 1, base - 4)                  # seat edge
    for ex in (x - 1.5, x + w + 1.5):
        st.rect(m["oak"], ex - 1.6, base - h - 3, ex + 1.6, base)
        st.ellipse(m["finial"], ex, base - h - 4.2, 2.0, 2.0)
    n = max(2, int(w / 9))
    for k in range(n):
        px0 = x + 2 + (w - 4) * k / n
        px1 = x + 2 + (w - 4) * (k + 1) / n - 1.4
        st.rect(m["panel"], px0 + 0.6, base - h + 3.6, px1 - 0.6, base - 6.6)


def lectern(st, m, x, base):
    """A brass eagle lectern: a stepped foot, a turned stem, the eagle's spread wings holding an open book."""
    st.poly(m["brass"], [(x - 8, base), (x + 8, base), (x + 5, base - 3), (x - 5, base - 3)])
    st.rect(m["brass"], x - 1.2, base - 30, x + 1.2, base - 3)
    for yy in (base - 10, base - 20):
        st.ellipse(m["brass"], x, yy, 2.4, 1.4)
    st.ellipse(m["brass"], x, base - 32, 3.2, 2.6)
    st.poly(m["brass"], [(x - 12, base - 37), (x - 2, base - 33), (x + 2, base - 33), (x + 12, base - 37),
                         (x + 8, base - 32), (x - 8, base - 32)])
    st.poly(m["book"], [(x - 10, base - 38.5), (x, base - 36), (x + 10, base - 38.5), (x + 10, base - 37),
                        (x, base - 34.5), (x - 10, base - 37)])
    st.line(m["ink"], [(x - 8, base - 37.6), (x - 2, base - 36)], 0.25)
    st.line(m["ink"], [(x + 2, base - 36), (x + 8, base - 37.6)], 0.25)


def make_scarlet_cathedral_mid():
    st = Strip(1024, 128)
    W = st.W
    g = ground_mask(st, sx(101), GROUND_Y, amp=0.6)
    slabs, tone = courses(st, [GROUND_Y - 2, GROUND_Y + 6, GROUND_Y + 15, GROUND_Y + 26], 2.6, 5.0, sx(102),
                          gap=0.7, tone_amp=18)
    slabs = mul(slabs, g)
    gn = st.noise(60, 4, sx(103), octaves=3, amp=0.9)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-1.5)), P(3)), (0, 0, 0), 0.6))
    put(st, g, MORTAR, shade(st, g, base=110, bev=0, terms=[st.grain(sx(104), 8)]))
    put(st, slabs, LIMESTONE, shade(st, slabs, base=104, bev=1.0, bev_k=1.0, top=10, bottom=-40, y0=GROUND_Y - 2, y1=128,
                                    terms=[(tone, 0.8), (gn, 0.7), st.grain(sx(105), 8)]))

    # Two great columns close to us: round, in shade, with a moulded base.
    col, colbase = st.m(), st.m()
    for cx in COLUMNS:
        st.rect(col, cx - 15, -2, cx + 15, GROUND_Y + 2)
        st.rect(colbase, cx - 19, GROUND_Y - 8, cx + 19, GROUND_Y + 4)
        st.rect(colbase, cx - 17, GROUND_Y - 12, cx + 17, GROUND_Y - 7)
    cyl_row = Image.new("L", (st.W * S, 1), 128)
    cp = cyl_row.load()
    for xx in range(st.W * S):
        u = xx / S
        for cx in COLUMNS:
            d = (u - cx + st.W / 2) % st.W - st.W / 2
            if abs(d) <= 20:
                q = (d + 15) / 30
                cp[xx, 0] = int(clamp(128 + 44 * math.sin(math.pi * clamp(q * 1.4)) - 70 * smoothstep(0.45, 1.0, q),
                                      0, 255))
    cyl = st.tile(cyl_row.resize((st.W * S, st.H * S)))
    pn = st.noise(40, 30, sx(106), octaves=3, amp=0.8)
    drop(st, mask_union(col, colbase), 5, 1, 5, 0.6)
    put(st, col, LIMESTONE, shade(st, col, base=98, bev=0.8, bev_k=1.0, terms=[(cyl, 1.0), (pn, 0.5),
                                                                             st.grain(sx(107), 6)]))
    drums = st.m()
    for cx in COLUMNS:
        for k in range(12):
            st.line(drums, [(cx - 15, 6 + k * 9.2), (cx + 15, 6 + k * 9.2)], 0.5)
    st.img.alpha_composite(tinted(mul(drums, col), (8, 7, 7), 0.5))
    put(st, colbase, LIMESTONE, shade(st, colbase, base=104, bev=1.0, bev_k=1.4, terms=[(cyl, 0.6)]))

    # Scarlet banners hanging from the dark above.
    bm = {k: st.m() for k in BANNER_KEYS}
    scarlet_banner(st, bm, 22, 0, 26, 54, sx(110))
    scarlet_banner(st, bm, 640, 0, 28, 60, sx(111))
    scarlet_banner(st, bm, 838, 0, 24, 48, sx(112))

    # Pews, candelabras and the lectern.
    pm = {k: st.m() for k in ("oak", "finial", "panel", "iron", "wax", "brass", "book", "ink")}
    base = GROUND_Y + 6
    for x0, n, w in ((56, 2, 58), (352, 2, 66), (720, 2, 60)):
        for r in range(n):
            pew(st, pm, x0 + r * 6, base - 6 + r * 6, w, h=17 - r)
    flames = []
    for cx, hh, sd in ((160, 60, 120), (400, 50, 121), (604, 62, 122), (930, 54, 123)):
        flames += candelabra(st, pm, cx, base, hh, sx(sd))
    lectern(st, pm, 556, base)

    solid = mask_union(pm["oak"], pm["brass"])
    foot = mul(solid, profile_v(st.size, P(base - 14), P(base + 2), lambda u: 255 * u))
    drop(st, foot, 3, 1, 3.5, 0.9)
    hgrain = streaks(st, sx(130), vertical=False, density=1.6)
    put(st, pm["oak"], OAK, shade(st, pm["oak"], base=112, bev=0.9, bev_k=1.3, terms=[(hgrain, 0.7)]),
        outline=0.6, outline_col=(4, 2, 2))
    st.img.alpha_composite(tinted(mul(pm["panel"], pm["oak"]), (8, 4, 2), 0.45))
    put(st, pm["finial"], OAK, shade(st, pm["finial"], base=128, bev=0.8, bev_k=1.5), outline=0.4)
    put(st, pm["iron"], GOLD, shade(st, pm["iron"], base=104, bev=0.9, bev_k=1.6), outline=0.6, outline_col=(6, 4, 2))
    put(st, pm["brass"], GOLD, shade(st, pm["brass"], base=100, bev=1.0, bev_k=1.6), outline=0.6, outline_col=(6, 4, 2))
    put(st, pm["book"], IVORY, shade(st, pm["book"], base=104, bev=0.4, bev_k=1.0))
    st.img.alpha_composite(tinted(mul(pm["ink"], pm["book"]), (30, 24, 20), 0.6))
    put(st, pm["wax"], WAX, shade(st, pm["wax"], base=110, bev=0.6, bev_k=1.2, light=(0.0, -1.0)))
    paint_banners(st, bm, 0, 62, sx(140))

    # Light: dim cool ambient, the window's red cast toward floor 1's left, warm candle pools.
    pools = [(radial(st, fx, fy + 10, 26, 24, 14), CANDLE, 0.45) for fx, fy in flames[1::3]]
    pools.append((radial(st, 240, 90, 120, 40, 40), (110, 40, 30), 0.35))
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    st.img = light_mult(st.img, light_rgb(st, (124, 118, 126), pools + [(key, (50, 46, 50), 0.7)]))
    for fx, fy in flames:
        st.img = warm_flame(st, st.img, fx, fy, size=1.1, halo=0.9)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- floor

RUN_BACK = 26.5
RUN_FRONT = 44.5
CELL = 16.0          # 32 checker columns across the 512 tile


def make_scarlet_cathedral_floor():
    st = Strip(512, 128)
    W = st.W
    g = st.rect(st.m(), -2, FLOOR_LIP - 1.0, W + 2, 140)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-2)), P(3)), (0, 0, 0), 0.7))
    put(st, g, MORTAR, shade(st, g, base=96, bev=0, terms=[st.grain(sx(200), 8)]))
    step = mul(st.rect(st.m(), -2, FLOOR_LIP - 1.0, W + 2, FLOOR_LIP + 3), g)
    put(st, step, LIMESTONE, shade(st, step, base=112, bev=0.6, bev_k=0.8, top=22, bottom=-30, y0=FLOOR_LIP,
                                   y1=FLOOR_LIP + 3))
    # The checkered nave: rows growing toward us, columns parallel, cream and dark marble in turn.
    edges = [FLOOR_LIP + 3]
    h = 4.2
    while edges[-1] < 132:
        edges.append(edges[-1] + h)
        h *= 1.22
    light_m, dark_m = st.m(), st.m()
    for j, (y0, y1) in enumerate(zip(edges, edges[1:])):
        gap = 0.25 + 0.03 * (y1 - y0)
        for i in range(int(W / CELL)):
            x0 = i * CELL + CELL / 2
            m = light_m if (i + j) % 2 == 0 else dark_m
            st.rect(m, x0 + gap, y0 + gap, x0 + CELL - gap, y1 - gap)
    veins = st.noise(30, 20, sx(201), octaves=4, amp=1.2)
    veins = veins.point(lambda v: int(clamp(255 - abs(v - 128) * 9, 0, 255)))
    cloud = st.noise(48, 10, sx(202), octaves=3, amp=0.9)
    put(st, light_m, MARBLE_L, shade(st, light_m, base=108, bev=0.4, bev_k=0.5, light=(0.0, -1.0),
                                     terms=[(cloud, 0.6), (veins, 0.2), st.grain(sx(203), 6)]))
    put(st, dark_m, MARBLE_D, shade(st, dark_m, base=118, bev=0.4, bev_k=0.5, light=(0.0, -1.0),
                                    terms=[(cloud, 0.6), (veins, 0.25), st.grain(sx(204), 6)]))
    # A polished sheen: the window's red and the candles reflected in a soft band behind the runner.
    sheen = profile_v(st.size, P(FLOOR_LIP + 3), P(RUN_BACK), lambda u: 255 * math.sin(math.pi * u))
    st.img = add_light(st.img, mul(sheen, mask_union(light_m, dark_m)), (60, 26, 20), 0.35)

    runner(st, sx(210), RUN_BACK, RUN_FRONT, motif="sun", n=16, base=122)

    # Wax drips and a few petals of red on the marble near the front.
    rnd = random.Random(sx(220))
    drips = st.m()
    for _ in range(18):
        st.ellipse(drips, rnd.uniform(0, W), rnd.uniform(RUN_FRONT + 4, 110), rnd.uniform(0.6, 1.4),
                   rnd.uniform(0.3, 0.6))
    st.img.alpha_composite(tinted(drips, (120, 112, 96), 0.35))
    floor_light(st, (108, 104, 112), (140, 108, 92), key_gain=1.15, front_a=0.68)
    return st.finish(transparent=True)


JOBS = [
    ("scarlet_cathedral_far", make_scarlet_cathedral_far),
    ("scarlet_cathedral_mid", make_scarlet_cathedral_mid),
    ("scarlet_cathedral_floor", make_scarlet_cathedral_floor),
]
