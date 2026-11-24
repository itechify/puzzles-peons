"""Blackfathom Deeps (#60): a flooded cave round a drowned night elf temple of Elune.

Layer              Size      y    Speed  Contents
blackfathom_far    1024x128   0   0.25   opaque: dark teal cavern rock with a caustic web above the water, the
                                         temple's great pointed arch (crescent moon keystone, horned capitals)
                                         half sunk in the flood round a glowing pool, a broken arch, a snapped
                                         column and half an arch either side (all in floor 1's window, x 0..400),
                                         hazy drowned columns and a small gate with its own glow further on,
                                         stalactites, faint god rays, and the dark water with reflections.
blackfathom_mid    1024x128   0   0.6    transparent: fluted columns (snapped, or whole with a horned capital), a
                                         priestess of Elune holding up the moon with her head fallen at her feet,
                                         a sunken arch crown, a fallen column, kelp, coral, barnacles and small
                                         glowing mushrooms and crystals, on a strip of wet rock (y 103+).
blackfathom_floor   512x128  88   1.0    transparent rows 0..18, then a wet rubble lip, drowned temple flagstones
                                         under the feet line with three shallow glowing puddles just in front of
                                         it, a carved step edge at row 56 and below it submerged sand ripples,
                                         blocks and shells under dark water that darken toward the front, where
                                         the intents sit.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

# ---------------------------------------------------------------- palette

BF_ROCK = [(0, (3, 6, 9)), (50, (9, 19, 25)), (100, (20, 38, 46)), (128, (30, 52, 60)), (165, (46, 74, 82)),
           (205, (74, 104, 110)), (240, (116, 146, 148)), (255, (160, 186, 184))]
NE_STONE = [(0, (9, 8, 14)), (50, (32, 30, 44)), (100, (66, 62, 82)), (128, (90, 86, 108)), (165, (120, 116, 140)),
            (205, (156, 152, 176)), (240, (198, 196, 216)), (255, (228, 226, 240))]
FLAG = [(0, (4, 6, 9)), (60, (16, 21, 28)), (128, (40, 45, 57)), (180, (68, 74, 88)), (230, (110, 118, 132)),
        (255, (160, 168, 178))]
KELP = [(0, (3, 8, 6)), (60, (9, 26, 20)), (128, (20, 54, 40)), (180, (40, 86, 60)), (230, (84, 132, 92)),
        (255, (140, 182, 130))]
CORAL = [(0, (14, 6, 8)), (60, (46, 22, 26)), (128, (96, 52, 52)), (180, (140, 86, 74)), (230, (186, 136, 112)),
         (255, (224, 192, 164))]
SAND = [(0, (3, 6, 7)), (60, (14, 20, 22)), (128, (36, 42, 41)), (180, (62, 68, 63)), (230, (100, 104, 94)),
        (255, (140, 140, 126))]
GLOW_CAP = [(0, (4, 20, 26)), (70, (10, 60, 70)), (128, (30, 120, 130)), (190, (90, 200, 200)),
            (255, (200, 255, 246))]
CRYSTAL = [(0, (4, 12, 24)), (70, (14, 44, 70)), (128, (34, 96, 128)), (190, (90, 176, 200)),
           (255, (210, 250, 255))]

GLOW = (70, 210, 220)        # the cool cyan of the glowing water and fungus
RAY = (130, 180, 210)        # light falling from the cracks above
MOONSTONE = (170, 190, 240)  # the crescent inlays

# ---------------------------------------------------------------- shape helpers


def arch_curve(cx, spring, half, rf=1.25, n=18):
    """A pointed arch from the left spring point over the apex to the right one: each side is a circular arc
    centred on the opposite side (rf > 1 makes it pointed)."""
    r = half * rf
    lc = cx + half * (rf - 1)
    a_end = math.acos(-(rf - 1) / rf)
    pts = []
    for i in range(n + 1):
        a = math.pi - (math.pi - a_end) * i / n
        pts.append((lc + r * math.cos(a), spring - r * math.sin(a)))
    return pts + [(2 * cx - x, y) for x, y in reversed(pts[:-1])]


def qbez(p0, p1, p2, n=12):
    out = []
    for i in range(n + 1):
        t = i / n
        a, b, c = (1 - t) ** 2, 2 * (1 - t) * t, t * t
        out.append((a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]))
    return out


def tapered(st, m, pts, w0, w1, fill=255):
    """A polyline drawn as a band whose width runs from w0 to w1 (or follows the list w0, one per point)."""
    n = len(pts)
    widths = w0 if isinstance(w0, list) else [w0 + (w1 - w0) * i / max(1, n - 1) for i in range(n)]
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        d = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / d, dx / d
        w = widths[i] / 2
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    st.poly(m, left + right[::-1], fill)
    return m


def ring(st, m, cx, cy, rx, ry, width):
    """An elliptical outline (a ripple), width in texels."""
    for d, f in st.each(m):
        a, b = f(cx - rx, cy - ry), f(cx + rx, cy + ry)
        d.ellipse([a[0], a[1], b[0], b[1]], outline=255, width=max(1, int(round(width * S))))
    return m


def crescent(st, m, cx, cy, r, cut=0.62, dx=0.45, dy=-0.25):
    """A crescent moon: a disc minus a smaller offset disc."""
    full = st.ellipse(st.m(), cx, cy, r, r)
    hole = st.ellipse(st.m(), cx + r * dx, cy + r * dy, r * (cut + 0.2), r * (cut + 0.2))
    return ImageChops.lighter(m, sub(full, hole))


def caustic_web(W, H, cell, seed, squash=0.6, width=0.9):
    """One tile (1 texel per px) of a caustic web: the bright cell edges (F2 - F1) of a wrapped Worley pattern, the
    net of light that moving water throws. Returns L, 255 on the lines."""
    rnd = random.Random(seed)
    nx = max(1, int(W / cell))
    ny = max(1, int(H / (cell * squash))) + 2
    bw = W / nx
    buckets = {}
    for j in range(ny):
        for i in range(nx):
            px = (i + 0.5 + rnd.uniform(-0.45, 0.45)) * bw
            py = (j - 0.5 + rnd.uniform(-0.45, 0.45)) * H / (ny - 2)
            buckets.setdefault(i, []).append((px, py))
    out = Image.new("L", (W, H))
    op = out.load()
    for x in range(W):
        bi = int(x // bw)
        cand = []
        for di in (-1, 0, 1):
            cand.extend(buckets.get((bi + di) % nx, ()))
        for y in range(H):
            f1 = f2 = 1e9
            for sx, sy in cand:
                dx = (x + 0.5 - sx) % W
                if dx > W / 2:
                    dx -= W
                dy = (y + 0.5 - sy) / squash
                d = dx * dx + dy * dy
                if d < f1:
                    f1, f2 = d, f1
                elif d < f2:
                    f2 = d
            e = math.sqrt(f2) - math.sqrt(f1)
            op[x, y] = int(255 * (1 - smoothstep(0.0, width, e)))
    return out


def caustics(st, seed, cell, y0, y1, squash=0.6, width=0.9):
    """A caustic web over rows y0..y1 of the strip, wobbled by noise so the cells are not straight-edged."""
    web = caustic_web(st.W, int((y1 - y0) * 2), cell, seed, squash, width)
    full = Image.new("L", (st.W * S, st.H * S))
    full.paste(web.resize((st.W * S, (y1 - y0) * S), Image.BICUBIC), (0, y0 * S))
    full = st.tile(full)
    vary = st.noise(40, 6, seed + 1, octaves=2, amp=1.2).point(lambda v: int(clamp((v - 70) * 2.2, 0, 255)))
    return mul(blur(full, P(0.4)), vary)


def fade_rows(st, y0, y1, a, b):
    """L image that runs from a (row y0) to b (row y1), in tile texels."""
    return profile_v(st.size, P(y0), P(y1), lambda u: a + (b - a) * u)


# ---------------------------------------------------------------- Blackfathom: far

WATER_Y = 88
ARCH = (200, 70, 40, 13)         # cx, spring row, half opening, pillar width
RAYS = [(150, 26, 60), (632, 20, 50), (905, 16, 44)]   # x at the ceiling, width, drift to the right


def temple_far(st):
    """The ruins' masks: stone, the dark opening of the great arch, grooves and crescent inlays."""
    cx, spring, half, pw = ARCH
    stone, opening, groove, inlay = st.m(), st.m(), st.m(), st.m()
    outer = arch_curve(cx, spring, half + pw)
    inner = arch_curve(cx, spring, half)
    st.poly(stone, [(cx - half - pw, 128)] + outer + [(cx + half + pw, 128)])
    st.poly(opening, [(cx - half, 128)] + inner + [(cx + half, 128)])
    stone = sub(stone, opening)
    st.line(groove, arch_curve(cx, spring, half + pw * 0.45), 0.9)
    for sx in (-1, 1):
        px = cx + sx * (half + pw / 2)
        # Capital band, a flared impost and a sweeping horn rising outward: the night elf crescent spikes.
        st.rect(stone, px - pw / 2 - 3, spring - 2, px + pw / 2 + 3, spring + 3)
        st.line(groove, [(px - pw / 2 - 3, spring + 3.5), (px + pw / 2 + 3, spring + 3.5)], 0.8)
        horn = qbez((px + sx * pw * 0.3, spring + 2), (px + sx * 24, spring - 2), (px + sx * 26, spring - 30), 14)
        tapered(st, stone, horn, 7.0, 0.6)
        st.line(groove, [(px - sx * 2.5, spring + 10), (px - sx * 2.5, 128)], 0.8)
        st.line(groove, [(px + sx * 3.5, spring + 10), (px + sx * 3.5, 128)], 0.6)
        inlay = crescent(st, inlay, px, spring + 12, 3.2)
    # The keystone moon, hanging in the top of the opening.
    inlay = crescent(st, inlay, cx, 33, 6.5, dx=0.5, dy=-0.2)
    st.ellipse(inlay, cx, 23, 1.4, 1.4)

    # A smaller broken arch on the left: its right pillar and a stub of arc, the rest fallen; a stump of the other.
    rnd = random.Random(1703)
    inlay = half_arch(st, stone, inlay, rnd, 34, 76, 20, 9, side=1, stop=6)
    st.poly(stone, jagged(rnd, [(5, 84), (14, 80)], 3, 2.0) + [(14, 128), (5, 128)])
    # A lone column between the arches, its top snapped off.
    top = jagged(rnd, [(91, 34), (103, 30)], 3, 2.5)
    st.poly(stone, [(90, 128), (90.5, 40)] + top + [(103.5, 38), (104, 128)])
    st.rect(stone, 87, 40, 107, 44)
    for xx in (94, 97, 100):
        st.line(groove, [(xx, 46), (xx, 128)], 0.7)
    # On the right, half an arch springing from one pillar and broken off near the crown, and a stump.
    inlay = half_arch(st, stone, inlay, rnd, 318, 68, 30, 11, side=-1, stop=6)
    st.poly(stone, [(372, 128), (372, 74)] + jagged(rnd, [(372, 74), (386, 79)], 3, 2.0) + [(386, 128)])

    # Drowned colonnades further along, fainter: (x, top, width).
    far_cols = st.m()
    for x, top, w in ((520, 50, 9), (556, 40, 10), (690, 56, 9), (724, 62, 8), (968, 46, 10)):
        st.poly(far_cols, [(x, 128), (x, top + 4)] + jagged(rnd, [(x, top + 4), (x + w, top)], 2, 2.0)
                + [(x + w, 128)])
    # A smaller drowned gate further on, its crown just clear of the water.
    gate = st.poly(st.m(), [(784, 128)] + arch_curve(810, 74, 26) + [(836, 128)])
    far_cols = ImageChops.lighter(far_cols, sub(gate, st.poly(st.m(), [(792, 128)] + arch_curve(810, 74, 18) +
                                                            [(828, 128)])))
    for x0, x1, top in ((540, 600, 34), (942, 1000, 30)):
        mid_ = (x0 + x1) / 2
        st.line(far_cols, qbez((x0, top + 22), (mid_ - 6, top - 6), (mid_ + 8, top - 4), 10), 6)
    return stone, opening, groove, inlay, far_cols


def half_arch(st, stone, inlay, rnd, cx, spring, half, pw, side, stop):
    """One pillar of a pointed arch (side -1 left, +1 right) with its arc broken off `stop` texels short of the
    crown, a jagged break between the outer and inner curves."""
    keep = [p for p in arch_curve(cx, spring, half + pw) if side * (p[0] - cx) > stop]
    keep_in = [p for p in arch_curve(cx, spring, half) if side * (p[0] - cx) > stop]
    if side > 0:
        keep, keep_in = keep[::-1], keep_in[::-1]
    px = cx + side * (half + pw / 2)
    brk = jagged(rnd, [keep[-1], keep_in[-1]], 3, 2.5)[1:-1]
    st.poly(stone, [(cx + side * (half + pw), 128)] + keep + brk + keep_in[::-1] + [(cx + side * half, 128)])
    st.rect(stone, px - pw / 2 - 3, spring - 2, px + pw / 2 + 3, spring + 3)
    return crescent(st, inlay, px, spring + 12, 2.6)


def make_blackfathom_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H
    # Cavern rock: water-worn facets, ridged relief, broad tone.
    hgt, tone = voronoi_rock(W, H, 40, 1704, squash=0.7)
    hgt = to_strip(st, hgt)
    tone = to_strip(st, tone)
    big = st.noise(8, 2, 1705, octaves=2, amp=0.9)
    ridged = st.noise(30, 5, 1706, octaves=4, amp=1.0).point(lambda v: int(clamp(255 - abs(v - 128) * 4.0, 0, 255)))
    relief = Image.blend(hgt, ridged, 0.72)
    sh = flat(st.size, 114)
    sh = add_signed(sh, bevel(relief, P(2.2), 1.4, light=(-0.4, -0.9)), 0.9)
    sh = add_signed(sh, bevel(st.noise(110, 14, 1707, octaves=3, amp=1.0), P(0.8), 1.0), 0.4)
    sh = add_signed(sh, tone, 0.55)
    sh = add_signed(sh, big, 1.2)
    sh = add_signed(sh, hgt.point(lambda v: int(128 - (255 - v) * 0.18)))
    sh = add_signed(sh, st.grain(1708, 6))
    rock = material(st.m(255), BF_ROCK, sh)

    cx, spring, half, pw = ARCH
    pool = radial(st, cx, WATER_Y - 4, half + 26, 30, 18)
    pools = [(pool, GLOW, 0.55),
             (radial(st, 810, 80, 50, 28, 18), GLOW, 0.32),
             (radial(st, 440, 84, 40, 24, 16), GLOW, 0.2)]
    rays = st.m()
    for x, w, drift in RAYS:
        st.poly(rays, [(x, 0), (x + w, 0), (x + w + drift + 26, WATER_Y), (x + drift, WATER_Y)])
    rays = mul(blur(rays, P(6)), fade_rows(st, 0, WATER_Y, 255, 90))
    pools.append((rays, RAY, 0.5))
    lt = light_rgb(st, (76, 94, 116), pools)
    st.img = light_mult(rock, lt)

    # Caustics thrown up from the water on the rock, strongest just above the surface and under the rays.
    caus = caustics(st, 1709, 15, 28, WATER_Y, width=1.5)
    band = profile_v(st.size, P(30), P(WATER_Y), lambda u: 255 * u ** 1.4)
    st.img = add_light(st.img, mul(caus, ImageChops.lighter(band, scale_l(rays, 0.8))), (80, 190, 200), 0.42)

    # Drowned colonnades, hazy with distance.
    stone, opening, groove, inlay, far_cols = temple_far(st)
    fsh = shade(st, far_cols, base=110, bev=1.5, bev_k=1.0, top=10, bottom=-30, y0=30, y1=WATER_Y)
    far_img = light_mult(material(far_cols, NE_STONE, fsh), light_rgb(st, (60, 70, 92), pools))
    st.img.alpha_composite(tinted(blur(grow(far_cols, P(1)), P(2)), (2, 6, 10), 0.6))
    far_img.putalpha(scale_l(far_cols, 0.62))
    st.img.alpha_composite(far_img)

    # The temple's opening: the deeper chamber, darker, lit only by the pool.
    st.img.alpha_composite(tinted(blur(opening, P(1.5)), (2, 6, 10), 0.55))
    st.img = add_light(st.img, mul(opening, radial(st, cx, WATER_Y, half, 40, 14)), (20, 90, 100), 0.35)

    # The temple stone: contact shadow, then a pale violet-grey dimmed by the cave, cyan-lit from the pool below.
    st.img.alpha_composite(tinted(scale_l(blur(offset(stone, P(3), P(2)), P(3)), 0.75), (0, 0, 0)))
    st.img.alpha_composite(tinted(grow(stone, P(1)), (6, 6, 12), 0.85))
    worn = st.noise(60, 8, 1710, octaves=3, amp=0.9)
    ssh = shade(st, stone, base=124, bev=2.2, bev_k=1.3, top=18, bottom=-20, y0=10, y1=WATER_Y,
                terms=[(worn, 0.6), st.grain(1711, 7), (bevel(groove, P(0.6), 1.2), 0.7)])
    lay = material(stone, NE_STONE, ssh)
    up = mul(radial(st, cx, WATER_Y + 6, half + 30, 46, 16), fade_rows(st, 20, WATER_Y, 80, 255))
    st.img.alpha_composite(light_mult(lay, light_rgb(st, (58, 60, 80), [(up, GLOW, 0.75), (rays, RAY, 0.45)] +
                                                     pools[1:3])))
    st.img.alpha_composite(tinted(mul(groove, stone), (6, 6, 14), 0.55))
    # Algae stain: the old flood line on the stone.
    stain = mul(stone, mul(fade_rows(st, 58, WATER_Y, 0, 255), worn.point(lambda v: int(clamp((v - 100) * 3, 0, 255)))))
    st.img.alpha_composite(tinted(stain, (12, 30, 24), 0.55))
    # Moonstone inlays: carved crescents with a faint silver light.
    st.img.alpha_composite(tinted(inlay, (130, 140, 176), 0.8))
    st.img = add_light(st.img, blur(inlay, P(2.5)), MOONSTONE, 0.18)

    # Ceiling shadow, then stalactites: a few broad dark teeth, wet along their lit side.
    ceil = profile_v(st.size, 0, P(40), lambda u: 255 * (1 - u) ** 1.5)
    st.img.alpha_composite(tinted(ceil, (2, 4, 8), 0.7))
    rnd = random.Random(1712)
    stal = st.m()
    x = 4.3
    while x < W + 4.3:
        w = rnd.uniform(10, 22)
        h = rnd.uniform(10, 20) if rnd.random() < 0.45 else rnd.uniform(3, 8)
        tip = x + w * rnd.uniform(0.4, 0.6)
        st.poly(stal, [(x, -1)] + jagged(rnd, [(x, -1), (tip, h)], 2, 1.0)[1:] +
                jagged(rnd, [(tip, h), (x + w, -1)], 2, 1.0)[1:])
        x += w * rnd.uniform(0.9, 2.2)
    st.img.alpha_composite(tinted(scale_l(blur(offset(stal, P(2), P(2)), P(2)), 0.6), (0, 0, 0)))
    lay = material(stal, BF_ROCK, shade(st, stal, base=110, bev=1.6, bev_k=1.4, top=-40, bottom=10, y0=0, y1=20,
                                        terms=[st.grain(1713, 8)]))
    st.img.alpha_composite(light_mult(lay, light_rgb(st, (60, 76, 96), [(rays, RAY, 0.5)])))
    # The shafts themselves, faint in the water-heavy air, fading in below the ceiling.
    shafts = mul(rays, profile_v(st.size, P(8), P(WATER_Y), lambda u: 255 * smoothstep(0, 0.3, u) * (1 - 0.6 * u)))
    st.img = add_light(st.img, shafts, RAY, 0.3)

    # The flood: dark teal water over the ruins' feet, the glowing pool inside the arch, ripples and reflections.
    water = st.m()
    rnd = random.Random(1714)
    pts = []
    x = 0.0
    while x <= W:
        pts.append((x, WATER_Y + 0.6 * math.sin(x * 0.11) + rnd.uniform(-0.3, 0.3)))
        x += 4
    pts[-1] = (W, pts[0][1])
    st.poly(water, pts + [(W, 130), (0, 130)])
    grad = profile_v(st.size, P(WATER_Y), P(110), lambda u: 255 * (1 - u))
    base_w = material(water, [(0, (4, 12, 18)), (255, (12, 34, 44))], grad)
    base_w.putalpha(scale_l(water, 0.86))
    st.img.alpha_composite(base_w)
    # Reflections of the temple stone, broken by ripples.
    refl = mul(water, offset(stone.transpose(Image.FLIP_TOP_BOTTOM), 0, P(2 * WATER_Y - 128)))
    wob = st.noise(200, 12, 1715, octaves=2, amp=1.0).point(lambda v: 255 if v > 132 else 0)
    st.img.alpha_composite(tinted(mul(blur(refl, P(0.6)), wob), (40, 44, 60), 0.35))
    glow_pool = ImageChops.lighter(radial(st, cx, WATER_Y + 4, half - 4, 6, 4),
                                   scale_l(radial(st, 810, WATER_Y + 3, 16, 4, 3), 0.6))
    st.img = add_light(st.img, mul(glow_pool, water), GLOW, 0.42)
    lines = st.m()
    for _ in range(140):
        xx = rnd.uniform(0, W)
        if rnd.random() < 0.4:
            xx = rnd.uniform(cx - half - 10, cx + half + 10)
        yy = rnd.uniform(WATER_Y + 1.5, 104)
        ln = rnd.uniform(3, 10) * (0.6 + (yy - WATER_Y) / 20)
        st.line(lines, [(xx, yy), (xx + ln, yy)], 0.7)
    lit = ImageChops.lighter(scale_l(glow_pool, 2.5), ImageChops.lighter(scale_l(pools[1][0], 1.2), scale_l(rays, 0.8)))
    st.img = add_light(st.img, mul(blur(lines, P(0.3)), ImageChops.lighter(lit, flat(st.size, 50))), (90, 180, 200),
                       0.35)
    rim = sub(water, offset(water, 0, P(1.2)))
    st.img = add_light(st.img, blur(rim, P(0.4)), (70, 130, 150), 0.45)
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Blackfathom: mid

MID_GROUND = 103
MID_KEYS = ("stone", "groove", "inlay", "coral", "barn", "hole", "stalk", "cap", "gill", "spot", "crys", "facet")


def column(st, mk, rnd, x, base, w, h, lean=0.0, capital=False):
    """A fluted night elf column on a plinth: snapped off, or whole with a horned capital."""
    top = base - h
    if capital:
        topline = [(x + lean, top), (x + w + lean, top)]
    else:
        topline = jagged(rnd, [(x + lean, top + 2.5), (x + w + lean, top - 1.5)], 3, 2.4)
    st.poly(mk["stone"], [(x - 0.5, base - 5)] + topline + [(x + w + 0.5, base - 5)])
    st.rect(mk["stone"], x - 3, base - 6, x + w + 3, base + 1)
    st.line(mk["groove"], [(x - 3, base - 6.2), (x + w + 3, base - 6.2)], 0.7)
    for k in (1, 2, 3):
        f = k / 4
        st.line(mk["groove"], [(x + w * f, base - 7), (x + w * f + lean * 0.95, top + 3)], 0.6)
    if capital:
        st.poly(mk["stone"], [(x + lean - 3.5, top - 4), (x + w + lean + 3.5, top - 4), (x + w + lean, top + 1.5),
                              (x + lean, top + 1.5)])
        st.line(mk["groove"], [(x + lean - 2, top - 1.5), (x + w + lean + 2, top - 1.5)], 0.6)
        for sx in (-1, 1):
            px = x + lean + (w + 2 if sx > 0 else -2)
            tapered(st, mk["stone"], qbez((px, top - 2), (px + sx * 13, top - 2), (px + sx * 17, top - 13), 10),
                    4.0, 0.5)
        mk["inlay"] = crescent(st, mk["inlay"], x + lean + w / 2, top + 8, 2.4)


def statue(st, mk, rnd, x, base):
    """A robed priestess of Elune, snapped off at the chest on her plinth, her head fallen at her feet."""
    st.rect(mk["stone"], x - 17, base - 8, x + 17, base + 1)
    st.rect(mk["stone"], x - 19, base - 10.5, x + 19, base - 7)
    st.line(mk["groove"], [(x - 17, base - 6.6), (x + 17, base - 6.6)], 0.7)
    mk["inlay"] = crescent(st, mk["inlay"], x, base - 3.4, 2.2, dx=0.55, dy=0.0)
    b = base - 10.5
    # The robe, flared at the hem, up to the shoulders and a snapped neck; one arm raised to hold up the moon.
    st.poly(mk["stone"], [(x - 14, b), (x - 11, b - 10), (x - 8, b - 24), (x - 8.5, b - 34), (x - 10, b - 38),
                          (x - 6, b - 41), (x - 2.2, b - 42), (x - 2.2, b - 44)] +
            jagged(rnd, [(x - 2.2, b - 44), (x + 2.4, b - 45)], 2, 1.0)[1:-1] +
            [(x + 2.4, b - 45), (x + 2.4, b - 42), (x + 6, b - 41.5), (x + 9.5, b - 38), (x + 9, b - 26),
             (x + 11, b - 12), (x + 15, b)])
    for x0, x1 in ((-10, -5.5), (-5, -2.5), (0, 1.5), (4, 4.5), (9, 7)):
        st.line(mk["groove"], [(x + x0, b - 0.5), (x + x1, b - 22)], 0.6)
    st.line(mk["groove"], [(x - 8, b - 23), (x + 9, b - 25.5)], 0.8)
    st.line(mk["groove"], qbez((x - 7, b - 39), (x, b - 34), (x + 7, b - 39), 6), 0.6)
    tapered(st, mk["stone"], [(x + 7.5, b - 39), (x + 11, b - 47), (x + 12, b - 54)], 3.6, 2.6)
    tapered(st, mk["stone"], [(x - 8, b - 37), (x - 9, b - 31), (x - 7, b - 28)], 3.4, 2.6)   # the other arm, broken
    mk["inlay"] = crescent(st, mk["inlay"], x + 12.5, b - 59, 5.0, dx=0.1, dy=-0.55)
    # The head, face up and tilted, with a long ear sweeping back and the hair bound over it.
    hx, hy = x + 28, base - 5.5
    tapered(st, mk["stone"], [(hx + 2, hy - 2), (hx + 8, hy - 6), (hx + 15, hy - 12)], 3.6, 0.4)
    st.ellipse(mk["stone"], hx, hy, 6.2, 5.4)
    st.ellipse(mk["stone"], hx + 2.5, hy - 3.5, 5.0, 3.2)
    st.line(mk["groove"], [(hx - 4, hy - 0.5), (hx - 1.2, hy - 1.0)], 0.6)
    st.line(mk["groove"], [(hx - 3.5, hy + 2.6), (hx - 1.0, hy + 2.3)], 0.5)
    st.line(mk["groove"], qbez((hx - 2, hy - 4.5), (hx + 3, hy - 7), (hx + 7, hy - 3), 6), 0.6)


def arch_crown(st, mk, cx, base, half, pw):
    """The crown of a fallen arch, sunk to its haunches in the floor."""
    spring = base + half * 0.55
    m = st.poly(st.m(), arch_curve(cx, spring, half + pw) + arch_curve(cx, spring, half)[::-1])
    st.rect(m, -10, base + 1, st.W + 10, 140, fill=0)
    mk["stone"] = ImageChops.lighter(mk["stone"], m)
    st.line(mk["groove"], arch_curve(cx, spring, half + pw * 0.5)[4:-4], 0.7)
    apex = spring - math.sqrt((half * 1.25) ** 2 - (half * 0.25) ** 2)
    mk["inlay"] = crescent(st, mk["inlay"], cx, apex - pw * 0.5, 2.6)


def fallen_column(st, mk, x, base, length, r):
    """A column lying on its side in drums, its broken end to the right."""
    xx, k = x, 0
    while xx < x + length - 4:
        ln = min(x + length - xx, 24 + 4 * (k % 2))
        st.rect(mk["stone"], xx, base - 2 * r, xx + ln - 1.2, base + 1)
        for f in (0.3, 0.55, 0.8):
            st.line(mk["groove"], [(xx + 1, base - 2 * r * f), (xx + ln - 2.5, base - 2 * r * f)], 0.5)
        xx += ln
        k += 1
    st.ellipse(mk["stone"], x + length - 1, base - r, r * 0.45, r)
    st.ellipse(mk["groove"], x + length - 1, base - r, r * 0.22, r * 0.6)


def kelp(st, m, rnd, x, base, h):
    """A kelp frond: a wavy ribbon that twists (its width swells and pinches), with a shorter frond beside it."""
    for k in range(2):
        hh = h if k == 0 else h * rnd.uniform(0.45, 0.65)
        x0 = x if k == 0 else x + rnd.uniform(-2, 2)
        ph, ph2 = rnd.uniform(0, 6.3), rnd.uniform(0, 6.3)
        amp, lean = rnd.uniform(1.5, 3.2), rnd.uniform(-8, 8) * (1 if k == 0 else -1)
        w = rnd.uniform(2.4, 3.6)
        n = 22
        pts, ws = [], []
        for i in range(n + 1):
            t = i / n
            pts.append((x0 + amp * math.sin(ph + t * 7.0) * (0.3 + t) + lean * t * t, base - hh * t))
            ws.append(w * (0.35 + 0.65 * abs(math.sin(ph2 + t * 8.0))) * (1 - 0.6 * t) + 0.5)
        tapered(st, m, pts, ws, 0)


def coral(st, m, rnd, x, base, h, w0=2.6):
    def branch(x0, y0, ang, ln, w, depth):
        x1, y1 = x0 + ln * math.cos(ang), y0 - ln * math.sin(ang)
        tapered(st, m, qbez((x0, y0), ((x0 + x1) / 2 + rnd.uniform(-1, 1), (y0 + y1) / 2), (x1, y1), 4), w, w * 0.75)
        st.ellipse(m, x1, y1, w * 0.42, w * 0.42)
        if depth > 0:
            for sgn in (-1, 1):
                branch(x1, y1, ang + sgn * rnd.uniform(0.3, 0.7), ln * rnd.uniform(0.6, 0.8), w * 0.72, depth - 1)
    for _ in range(rnd.randint(2, 3)):
        branch(x + rnd.uniform(-2, 2), base, math.pi / 2 + rnd.uniform(-0.5, 0.5), h * 0.4, w0, 3)


def barnacles(st, mk, rnd, x0, x1, y0, y1, n):
    for _ in range(n):
        bx, by, r = rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(0.8, 1.6)
        st.ellipse(mk["barn"], bx, by, r * 1.1, r)
        st.ellipse(mk["hole"], bx, by - r * 0.2, r * 0.4, r * 0.3)


def mushrooms(st, mk, rnd, x, base, n):
    for _ in range(n):
        mx = x + rnd.uniform(-7, 7)
        h = rnd.uniform(3, 11)
        r = rnd.uniform(2.0, 3.6) * (0.7 + h / 20)
        lean = rnd.uniform(-2, 2)
        tapered(st, mk["stalk"], [(mx, base + 1), (mx + lean * 0.5, base - h * 0.5), (mx + lean, base - h)], 1.6, 1.1)
        cx, top = mx + lean, base - h
        dome = [(cx + r * math.cos(a), top - r * 0.75 * math.sin(a)) for a in [math.pi * k / 12 for k in range(13)]]
        st.poly(mk["cap"], dome + [(cx - r * 0.85, top + 1.2), (cx + r * 0.85, top + 1.2)])
        st.line(mk["gill"], [(cx - r * 0.8, top + 0.7), (cx + r * 0.8, top + 0.7)], 0.8)
        for _ in range(2):
            st.ellipse(mk["spot"], cx + rnd.uniform(-r * 0.6, r * 0.6), top - rnd.uniform(0.3, 0.6) * r * 0.75,
                       0.45, 0.4)


def crystals(st, mk, rnd, x, base, n):
    for _ in range(n):
        cx = x + rnd.uniform(-6, 6)
        h, w, ang = rnd.uniform(6, 15), rnd.uniform(1.8, 3.2), rnd.uniform(-0.55, 0.55)
        ca, sa = math.cos(ang), math.sin(ang)

        def rot(px, py, cx=cx, ca=ca, sa=sa):
            return (cx + px * ca - py * sa, base + 1 + px * sa + py * ca)
        st.poly(mk["crys"], [rot(-w, 0), rot(w, 0), rot(w * 0.8, -h * 0.75), rot(0, -h), rot(-w * 0.8, -h * 0.75)])
        st.poly(mk["facet"], [rot(-w, 0), rot(-0.2, 0), rot(-0.2, -h * 0.98), rot(-w * 0.8, -h * 0.75)])


GLOW_SPOTS = [(182, 4), (266, 0), (540, 4), (792, 0), (806, 4), (1008, 0)]   # x, mushrooms (0 = crystals)


def make_blackfathom_mid():
    st = Strip(1024, 128)
    W = st.W
    base = MID_GROUND + 4
    # Wet rock strip: a ragged top and boulders.
    g = ground_mask(st, 1720, MID_GROUND, amp=2.5)
    rnd = random.Random(1721)
    bould = st.m()
    for bx in (44, 196, 318, 432, 560, 640, 760, 884, 1000):
        bx += rnd.uniform(-6, 6)
        bw = rnd.uniform(7, 14)
        st.poly(bould, jagged(rnd, [(bx - bw, base + 1), (bx - bw * 0.6, base - bw * 0.6),
                                    (bx + bw * 0.3, base - bw * 0.75), (bx + bw, base + 1)], 2, 1.5))
    g = ImageChops.lighter(g, bould)
    stones = pebbles(st, 1722, 110, MID_GROUND - 1, 126, 0.8, 2.0)
    sh = shade(st, g, base=110, bev=2.0, bev_k=1.2, top=30, bottom=-30, y0=MID_GROUND - 6, y1=128,
               terms=[(st.noise(60, 4, 1723, octaves=3, amp=0.9), 0.8), st.grain(1724, 8),
                      (bevel(stones, P(1.0), 1.0), 0.4), (bevel(bould, P(2.0), 1.4), 0.8)])
    put(st, g, BF_ROCK, sh, shadow=(0, -1.5, 3, 0.6))
    wet = blur(sub(g, offset(g, 0, P(1.2))), P(0.4))

    mk = {k: st.m() for k in MID_KEYS}
    back = st.m()      # kelp behind the props
    # Floor 1 window (x 0..400): a column stump, the priestess, mushrooms, crystals, the arch crown.
    column(st, mk, rnd, 8, base, 12, 44)
    statue(st, mk, rnd, 134, base)
    arch_crown(st, mk, 400, base, 24, 8)
    # Further on.
    column(st, mk, rnd, 468, base, 13, 64, lean=2.0, capital=True)
    fallen_column(st, mk, 664, base, 58, 6.5)
    column(st, mk, rnd, 856, base, 11, 30, lean=-1.0)
    # A broken capital lying on its side.
    st.poly(mk["stone"], [(930, base + 1), (930, base - 8), (946, base - 10), (948, base + 1)])
    tapered(st, mk["stone"], qbez((946, base - 6), (958, base - 6), (964, base - 17), 10), 4.0, 0.5)

    for kx, kh in ((96, 44), (24, 36), (70, 30), (250, 46), (290, 34), (456, 60), (494, 40), (604, 52), (618, 38),
                   (744, 44), (846, 62), (874, 40), (986, 48)):
        kelp(st, back, rnd, kx, base + 1, kh)
    for cx_, ch in ((54, 20), (372, 18), (592, 26), (632, 16), (920, 22)):
        coral(st, mk["coral"], rnd, cx_, base + 1, ch)
    barnacles(st, mk, rnd, 6, 22, base - 12, base - 2, 10)
    barnacles(st, mk, rnd, 466, 484, base - 10, base - 2, 9)
    barnacles(st, mk, rnd, 380, 420, base - 16, base - 4, 8)
    barnacles(st, mk, rnd, 660, 700, base - 6, base, 8)
    barnacles(st, mk, rnd, 552, 570, base - 6, base, 6)
    for gx, n in GLOW_SPOTS:
        if n:
            mushrooms(st, mk, rnd, gx, base, n)
        else:
            crystals(st, mk, rnd, gx, base, 5)

    # Kelp behind, contact shadows, then the props.
    kg = st.noise(int(W / 3), 2, 1725, octaves=2, amp=1.0)
    put(st, back, KELP, shade(st, back, base=104, bev=1.0, bev_k=1.2, top=26, bottom=-30, y0=40, y1=base,
                              terms=[(kg, 0.5), st.grain(1726, 8)]), outline=0.5, outline_col=(2, 8, 6))
    solid = ImageChops.lighter(mk["stone"], mk["coral"])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.85), (0, 0, 0)))
    worn = st.noise(70, 8, 1727, octaves=3, amp=0.9)
    put(st, mk["stone"], NE_STONE, shade(st, mk["stone"], base=118, bev=1.6, bev_k=1.3, top=14, bottom=-26,
                                         y0=40, y1=base, terms=[(worn, 0.6), st.grain(1728, 7),
                                                                (bevel(mk["groove"], P(0.5), 1.0), 0.6)]),
        outline=0.8, outline_col=(6, 6, 12))
    st.img.alpha_composite(tinted(mul(mk["groove"], mk["stone"]), (8, 8, 16), 0.6))
    stain = mul(mk["stone"], mul(fade_rows(st, base - 22, base, 0, 255),
                                 worn.point(lambda v: int(clamp((v - 96) * 3, 0, 255)))))
    st.img.alpha_composite(tinted(stain, (14, 34, 26), 0.6))
    st.img.alpha_composite(tinted(mk["inlay"], (120, 130, 168), 0.75))
    put(st, mk["coral"], CORAL, shade(st, mk["coral"], base=112, bev=0.8, bev_k=1.4, top=26, bottom=-20,
                                      y0=base - 26, y1=base, terms=[st.grain(1729, 10)]),
        outline=0.5, outline_col=(10, 4, 6))
    put(st, mk["barn"], ROCK, shade(st, mk["barn"], base=150, bev=0.7, bev_k=1.6), outline=0.4)
    st.img.alpha_composite(tinted(mk["hole"], (6, 6, 8), 0.9))
    put(st, mk["stalk"], [(0, (8, 14, 16)), (128, (40, 58, 60)), (255, (120, 150, 150))],
        shade(st, mk["stalk"], base=118, bev=0.5, bev_k=1.2))
    # Front kelp: a few strands over the props' feet.
    front = st.m()
    for kx, kh in ((40, 22), (140, 18), (430, 26), (700, 20), (930, 24)):
        kelp(st, front, rnd, kx, base + 2, kh)
    put(st, front, KELP, shade(st, front, base=96, bev=0.9, bev_k=1.2, top=20, bottom=-30, y0=base - 26, y1=base,
                               terms=[(kg, 0.5)]), outline=0.5, outline_col=(2, 8, 6))

    # Light the layer: cool dim ambient, cyan pools round the glowing growths, a soft key from the cracks above.
    pools = [(radial(st, gx, base - 6, 34, 22, 14), GLOW, 0.5) for gx, _ in GLOW_SPOTS]
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    st.img = light_mult(st.img, light_rgb(st, (84, 100, 122), pools + [(key, (40, 50, 60), 0.6)]))
    st.img = add_light(st.img, mul(wet, st.noise(50, 2, 1731, octaves=2, amp=1.2)), (60, 120, 140), 0.3)

    # The glowing growths, drawn after the light: caps and shards, then a small halo.
    put(st, mk["cap"], GLOW_CAP, shade(st, mk["cap"], base=118, bev=0.8, bev_k=1.2, terms=[st.grain(1730, 10)]),
        outline=0.4, outline_col=(2, 10, 14))
    st.img.alpha_composite(tinted(mul(mk["gill"], mk["cap"]), (4, 24, 30), 0.85))
    st.img.alpha_composite(tinted(mk["spot"], (190, 250, 240), 0.8))
    put(st, mk["crys"], CRYSTAL, shade(st, mk["crys"], base=118, bev=0.6, bev_k=1.0, terms=[(mk["facet"], 0.35)]),
        outline=0.4, outline_col=(2, 8, 16))
    glow = ImageChops.lighter(mk["cap"], mk["crys"])
    st.img.alpha_composite(tinted(blur(glow, P(4)), GLOW, 0.32))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Blackfathom: floor

STEP_Y = 56             # the flagstones' front edge, a carved step down into the deeper water
FLOOR_POOLS = [(96, 46, 30, 4.4), (300, 49, 40, 5.0), (454, 41, 22, 3.4)]   # cx, cy, rx, ry (texels)


def pool_mask(st, rnd, cx, cy, rx, ry):
    """A shallow puddle on the flagstones: a few overlapping ellipses with a softened, wobbly edge."""
    m = st.m()
    st.ellipse(m, cx, cy, rx, ry)
    for _ in range(3):
        st.ellipse(m, cx + rnd.uniform(-0.6, 0.6) * rx, cy + rnd.uniform(-0.3, 0.3) * ry,
                   rx * rnd.uniform(0.35, 0.6), ry * rnd.uniform(0.7, 1.15))
    return blur(m, P(0.8)).point(lambda v: 255 if v > 110 else 0)


def make_blackfathom_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(1740)
    # The opaque ground, with a ragged lip of wet rubble at the back.
    g = ground_mask(st, 1741, FLOOR_LIP - 2, amp=2.0)
    st.rect(g, -2, FLOOR_LIP - 1.5, W + 2, 132)
    rubble = pebbles(st, 1742, 150, FLOOR_LIP - 3, FLOOR_LIP + 4, 1.0, 2.6)
    sh = shade(st, g, base=100, bev=1.6, bev_k=1.0, terms=[(st.noise(48, 6, 1743, octaves=3, amp=0.9), 0.8),
                                                         st.grain(1744, 9), (bevel(rubble, P(0.9), 1.5), 0.9)])
    put(st, g, BF_ROCK, sh, shadow=(0, -2, 3, 0.7))

    # Drowned temple flagstones: rows that widen toward the front, joints staggered and slightly slanted, each
    # stone its own tone; a few sunken or cracked.
    flags = st.m()
    st.rect(flags, -2, FLOOR_LIP + 2, W + 2, STEP_Y)
    gaps, tones, sunk = st.m(), st.m(), st.m()
    y, r = FLOOR_LIP + 2.0, 0
    while y < STEP_Y - 1:
        h = min(5.4 * 1.26 ** r, STEP_Y - y)
        y1 = y + h
        st.line(gaps, [(-2, y1), (W + 2, y1)], 0.35 + 0.08 * h)
        widths = []
        while sum(widths) < W - 1:
            widths.append(rnd.uniform(2.6, 5.2) * h)
        k = W / sum(widths)
        xx = rnd.uniform(0, 40)
        for wd in widths:
            wd *= k
            st.line(gaps, [(xx, y), (xx - 0.1 * h, y1)], 0.3 + 0.08 * h)
            st.rect(tones, xx, y, xx + wd, y1, fill=int(clamp(128 + rnd.uniform(-30, 30), 1, 255)))
            if rnd.random() < 0.12:
                st.rect(sunk, xx + 0.6, y + 0.4, xx + wd - 0.6, y1 - 0.2)
            if rnd.random() < 0.2:
                cy = y + h * rnd.uniform(0.3, 0.7)
                st.line(gaps, jagged(rnd, [(xx + wd * 0.2, cy), (xx + wd * 0.8, cy + rnd.uniform(-1, 1))], 2, 0.8),
                        0.35)
            xx += wd
        y = y1
        r += 1
    worn = st.noise(40, 8, 1745, octaves=3, amp=0.9)
    fsh = shade(st, flags, base=118, bev=0, top=12, bottom=-6, y0=FLOOR_LIP, y1=STEP_Y,
                terms=[(worn, 0.7), st.grain(1746, 8), (bevel(gaps, P(0.5), 1.2, light=(0.0, 1.0)), 0.8)])
    fsh = add_signed(fsh, tones.point(lambda v: v if v else 128), 0.8)
    put(st, flags, FLAG, fsh)
    # Each slab's worn front corner catches a little light; its back edge sits in the joint's shadow.
    st.img.alpha_composite(tinted(mul(flags, blur(offset(gaps, 0, P(0.9)), P(0.4))), (120, 130, 150), 0.18))
    st.img.alpha_composite(tinted(blur(gaps, P(0.3)), (2, 4, 6), 0.78))
    st.img.alpha_composite(tinted(mul(sunk, fade_rows(st, FLOOR_LIP, STEP_Y, 255, 160)), (4, 10, 14), 0.55))
    # A moss and silt film in the joints and low spots.
    silt = mul(flags, worn.point(lambda v: int(clamp((v - 120) * 4, 0, 255))))
    st.img.alpha_composite(tinted(silt, (12, 30, 26), 0.5))

    # The carved step edge: a moulded band with a groove, its face in shadow.
    edge = st.m()
    st.rect(edge, -2, STEP_Y - 0.5, W + 2, STEP_Y + 3.5)
    face = st.m()
    st.rect(face, -2, STEP_Y + 1.6, W + 2, STEP_Y + 3.5)
    moons = st.m()
    for k in range(4):
        moons = crescent(st, moons, k * W / 4 + 40, STEP_Y + 2.4, 0.9, dx=0.5, dy=0.0)

    # The front band: sand with ripple marks under deeper water, a few submerged blocks and shells.
    sand = st.m()
    st.rect(sand, -2, STEP_Y + 3, W + 2, 132)
    rip = st.m()
    yy, k = STEP_Y + 7.0, 0
    while yy < 128:
        ph = rnd.uniform(0, 6.3)
        n = 12 + 2 * (k % 3)
        pts = [(x, yy + 1.2 * math.sin(x * 2 * math.pi * n / W + ph) + 0.6 * math.sin(x * 2 * math.pi * 31 / W))
               for x in [i * 2.0 for i in range(int(W / 2) + 1)]]
        st.line(rip, pts, 0.6 + 0.04 * (yy - STEP_Y))
        yy += 4.5 + 0.12 * (yy - STEP_Y)
        k += 1
    ssh = shade(st, sand, base=118, bev=0, terms=[(st.noise(30, 6, 1747, octaves=3, amp=0.9), 0.7),
                                                  st.grain(1748, 10), (bevel(rip, P(0.8), 1.4), 1.0)])
    put(st, sand, SAND, ssh)
    blocks = st.m()
    for bx, by, bw, bh, tilt in ((60, 74, 26, 8, 2), (226, 90, 34, 10, -3), (392, 70, 20, 6, 1.5),
                                 (470, 104, 30, 11, 2.5)):
        st.poly(blocks, [(bx, by), (bx + bw, by + tilt), (bx + bw + 1, by + bh + tilt), (bx - 1, by + bh)])
    stones = pebbles(st, 1749, 40, STEP_Y + 8, 124, 1.2, 3.2)
    shells = st.m()
    for _ in range(14):
        sx_, sy_ = rnd.uniform(0, W), rnd.uniform(STEP_Y + 8, 120)
        st.ellipse(shells, sx_, sy_, 1.4, 0.9)
    solid = ImageChops.lighter(blocks, stones)
    st.img.alpha_composite(tinted(scale_l(blur(offset(solid, P(1.5), P(1.5)), P(2)), 0.8), (0, 0, 0)))
    put(st, blocks, NE_STONE, shade(st, blocks, base=96, bev=1.4, bev_k=1.4, terms=[(worn, 0.6), st.grain(1750, 8)]),
        outline=0.6, outline_col=(4, 6, 10))
    put(st, stones, BF_ROCK, shade(st, stones, base=120, bev=1.0, bev_k=1.6), outline=0.4)
    put(st, shells, CORAL, shade(st, shells, base=140, bev=0.5, bev_k=1.4))
    # The step's shadow on the sand, then the step itself.
    st.img.alpha_composite(tinted(scale_l(blur(offset(edge, 0, P(2.5)), P(2.5)), 0.9), (0, 0, 0)))
    put(st, edge, NE_STONE, shade(st, edge, base=86, bev=0.5, bev_k=0.5, top=2, bottom=-50, y0=STEP_Y - 0.5,
                                  y1=STEP_Y + 3.5, terms=[(worn, 0.8), st.grain(1752, 10)]))
    st.img.alpha_composite(tinted(mul(face, scale_l(moons, 1.0)), (100, 110, 140), 0.5))

    # The puddles on the flagstones: dark water with a lit back rim.
    pools = []
    pmask = st.m()
    for cx, cy, rx, ry in FLOOR_POOLS:
        pm = pool_mask(st, rnd, cx, cy, rx, ry)
        pmask = ImageChops.lighter(pmask, pm)
        pools.append((cx, cy, rx, ry))
    st.img.alpha_composite(tinted(blur(pmask, P(0.6)), (6, 20, 26), 0.82))

    # Lighting: a dim cool ambient, a soft key from above on the flagstones, cyan from the puddles.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lpools = [(radial(st, cx, cy - 1, rx * 1.5, ry * 2.6, 6), GLOW, 0.55) for cx, cy, rx, ry in pools]
    lt = light_rgb(st, (78, 92, 110), [(key, (70, 80, 92), 0.9)] + lpools)
    st.img = light_mult(st.img, lt)
    # Caustic web on the flagstones, faint, and fainter still on the sand.
    caus = caustics(st, 1751, 7, FLOOR_LIP, 100, squash=0.45)
    cfade = profile_v(st.size, P(FLOOR_LIP), P(100), lambda u: 255 * (1 - u) ** 1.2)
    st.img = add_light(st.img, mul(caus, cfade), (70, 170, 180), 0.16)
    # Wet sheen: soft smears of reflected light on the slabs, brightest round the puddles.
    sheen = mul(flags, st.noise(26, 5, 1753, octaves=3, amp=1.0).point(lambda v: int(clamp((v - 140) * 5, 0, 255))))
    near = ImageChops.lighter(flat(st.size, 70), scale_l(ImageChops.lighter(lpools[0][0], ImageChops.lighter(
        lpools[1][0], lpools[2][0])), 1.4))
    st.img = add_light(st.img, mul(sheen, near), (60, 110, 130), 0.22)
    # Each puddle: a glow at its heart, ripple rings, a thin bright back rim.
    rings = st.m()
    hearts = st.m()
    for cx, cy, rx, ry in pools:
        for f in (0.3, 0.55, 0.82):
            ring(st, rings, cx + rx * 0.08, cy, rx * f, ry * f, 0.6)
        st.ellipse(hearts, cx, cy, rx * 0.5, ry * 0.5)
    rim = mul(sub(pmask, offset(pmask, 0, P(0.8))), flat(st.size, 255))
    st.img = add_light(st.img, mul(blur(hearts, P(3)), pmask), GLOW, 0.32)
    st.img = add_light(st.img, mul(blur(rings, P(0.3)), pmask), (90, 200, 210), 0.3)
    st.img = add_light(st.img, blur(rim, P(0.3)), (90, 190, 200), 0.4)

    # The deeper water over the front band, darker toward the viewer, where the intents sit.
    deep = profile_v(st.size, P(STEP_Y + 2), P(128), lambda u: 255 * (0.25 + 0.45 * u))
    st.img.alpha_composite(tinted(mul(deep, sand), (2, 10, 16), 1.0))
    front = profile_v(st.size, P(WALK_Y), P(128), lambda u: 255 * u ** 1.1)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (2, 4, 8), 0.6))
    return st.finish(transparent=True)


JOBS = [
    ("blackfathom_far", make_blackfathom_far),
    ("blackfathom_mid", make_blackfathom_mid),
    ("blackfathom_floor", make_blackfathom_floor),
]
