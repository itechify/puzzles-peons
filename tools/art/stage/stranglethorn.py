"""Stranglethorn Vale (#88): the jungle at dusk, the Gurubashi Arena over the trees, Bloodsail pirates on the coast.

Layer                 Size      y    Speed  Contents
stranglethorn_far    1024x128   0   0.25   opaque: a humid dusk (deep teal above, a hot orange haze low on the left),
                                           steep jungle-clad peaks fading into mist, and the Gurubashi Arena (x 70..330,
                                           inside floor 1's window): a round stone colosseum seen a little from above,
                                           three stepped tiers of arches curving round its front, the far rim and its
                                           inner seating showing over the top, pilasters carved with tusked troll
                                           masks, a great gate under a troll head, torches and braziers on every tier,
                                           its right shoulder crumbled under hanging vines, two Bloodsail flags already
                                           planted on its rim. Further on, the sea through a gap in the jungle with a
                                           Bloodsail ship at anchor (red-and-black sails, stern lanterns), and rows of
                                           jungle canopy and palms with mist between them. Its bottom rows hide behind
                                           mid.
stranglethorn_mid    1024x128   0   0.6    transparent: on a strip of dark jungle floor (y 104+), two carved troll
                                           braziers flanking the arena road, ferns and broad leaves, a jungle tree
                                           with hanging vines and a liana, palms; Kurzen's camp (a log watchtower with a
                                           thatched platform and a lantern, a tent, sandbags); the Bloodsail beach (a
                                           pole with the red-and-black skull flag, a cannon, barrels, a ship's broken
                                           mast stuck in the sand with a torn red sail); Bloodscalp ruins in the style
                                           of Zul'Kunda (a stepped stone shrine with a carved head, broken pillars,
                                           roots over them) and Mosh'Ogg skulls on spikes.
stranglethorn_floor   512x128  88   1.0    transparent rows 0..20 (fern and grass tips), then the jungle path: dark mud
                                           with puddles, roots across it, mossy stones and fallen leaves (the feet line
                                           runs along it), and a dark front band of big leaves, ferns and roots that
                                           darkens toward the bottom, where the intents sit.

The light is low and warm from the left (the sun just down behind the hills, a hot haze), the shadows teal: bevels
and rims come from the upper left. Torches, braziers and lanterns give the warm pools.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.loch_modan import curve, facets, hprof, rocks, tufts, vstrip_rgb, wave, wavy, wrapd
from stage.silverpine import rot, wisps

SEED = 9900
LIGHT = (-0.75, -0.65)          # the afterglow, low on the left
HAZE = (255, 150, 80)           # the hot orange haze
MIST = (54, 84, 78)             # jungle mist
TORCH = (255, 150, 56)
FLAME = (255, 214, 140)

# ---------------------------------------------------------------- materials (128 = base tone)

PEAKS = [(0, (6, 14, 16)), (70, (16, 32, 32)), (128, (30, 52, 48)), (190, (50, 76, 64)), (255, (88, 112, 90))]
CANOPY = [(0, (2, 6, 5)), (60, (6, 16, 12)), (128, (14, 34, 24)), (180, (26, 54, 34)), (230, (48, 80, 48)),
          (255, (84, 114, 70))]
LEAF = [(0, (2, 6, 4)), (60, (6, 18, 11)), (128, (16, 40, 22)), (180, (30, 62, 32)), (230, (54, 92, 48)),
        (255, (94, 130, 76))]
ARENA = [(0, (8, 8, 7)), (60, (28, 28, 24)), (128, (62, 60, 50)), (180, (94, 90, 74)), (230, (132, 124, 102)),
         (255, (176, 166, 138))]
MOSS = [(0, (4, 7, 4)), (60, (12, 22, 12)), (128, (28, 46, 24)), (180, (46, 68, 36)), (230, (72, 96, 54)),
        (255, (108, 130, 80))]
BARK = [(0, (6, 5, 4)), (60, (20, 17, 13)), (128, (44, 37, 28)), (180, (68, 58, 44)), (230, (98, 86, 66)),
        (255, (136, 122, 96))]
PALM = [(0, (8, 6, 4)), (60, (28, 22, 15)), (128, (58, 46, 32)), (180, (86, 70, 48)), (230, (118, 100, 72)),
        (255, (156, 136, 102))]
WATER = [(0, (2, 8, 12)), (80, (8, 24, 30)), (128, (16, 40, 46)), (190, (32, 62, 66)), (255, (66, 100, 98))]
HULL = [(0, (6, 3, 2)), (60, (22, 12, 8)), (128, (46, 28, 18)), (180, (70, 46, 30)), (230, (100, 72, 50)),
        (255, (136, 106, 78))]
SAIL_RED = [(0, (16, 2, 2)), (60, (54, 8, 7)), (128, (104, 18, 14)), (190, (146, 36, 26)), (255, (196, 84, 62))]
SAIL_BLACK = [(0, (3, 3, 4)), (128, (18, 17, 20)), (200, (36, 34, 38)), (255, (70, 66, 70))]
MUD = [(0, (5, 4, 3)), (60, (18, 14, 10)), (128, (40, 32, 23)), (180, (64, 52, 38)), (230, (94, 80, 60)),
       (255, (130, 114, 88))]
SAND = [(0, (8, 7, 5)), (60, (30, 26, 20)), (128, (70, 60, 44)), (180, (104, 92, 68)), (230, (140, 126, 96)),
        (255, (180, 166, 130))]
STONE = [(0, (6, 7, 6)), (60, (22, 24, 21)), (128, (50, 52, 46)), (180, (78, 80, 70)), (225, (112, 112, 98)),
         (255, (154, 152, 132))]
TIMBER = [(0, (7, 5, 3)), (60, (24, 17, 11)), (128, (52, 38, 25)), (180, (80, 61, 41)), (230, (114, 92, 66)),
          (255, (156, 130, 98))]
THATCH = [(0, (10, 8, 3)), (60, (34, 28, 12)), (128, (72, 60, 28)), (180, (104, 88, 46)), (230, (140, 122, 72)),
          (255, (180, 162, 108))]
CANVAS = [(0, (10, 10, 6)), (60, (34, 34, 22)), (128, (72, 70, 48)), (180, (102, 98, 70)), (230, (136, 130, 96)),
          (255, (172, 164, 126))]
IRONC = [(0, (3, 3, 4)), (60, (13, 13, 15)), (128, (30, 30, 34)), (190, (56, 56, 62)), (255, (100, 98, 104))]
BONE = [(0, (10, 9, 8)), (60, (40, 38, 34)), (128, (92, 86, 74)), (180, (134, 126, 108)), (230, (174, 166, 144)),
        (255, (210, 202, 180))]
VINE = [(0, (2, 5, 3)), (128, (14, 34, 18)), (200, (30, 58, 30)), (255, (64, 92, 52))]


def sx(k):
    return SEED + k


def rim(st, a, dx, dy, color, k, soft=0.3, gate=None):
    """Additive rim light along the edges of mask a that face (-dx, -dy)."""
    e = sub(a, offset(a, P(dx), P(dy)))
    if gate is not None:
        e = mul(e, gate)
    st.img = add_light(st.img, blur(e, P(soft)), color, k)


def haze_rim(st, a, k, soft=0.3, gate=None):
    """The warm haze's rim on the upper left edges of a."""
    rim(st, a, 0.75, 0.6, HAZE, k, soft=soft, gate=gate)


def crowns(st, m, hgt, rnd, x, top, w, n=None):
    """A jungle tree's crown seen from the side: a mass of round lumps, flat-bottomed, wider than tall."""
    n = n or int(8 + w / 2)
    for _ in range(n):
        cx = x + rnd.uniform(-0.5, 0.5) * w
        cy = top + rnd.uniform(0.15, 0.6) * w * 0.55 * (1 - abs(cx - x) / w)
        r = w * rnd.uniform(0.14, 0.26)
        st.ellipse(m, cx, cy, r * 1.15, r * 0.85)
        if hgt is not None:
            st.ellipse(hgt, cx, cy, r * 1.15, r * 0.85, fill=rnd.randint(80, 255))


def palm(st, trunk, fronds, rnd, x, base, h, bend, span):
    """A coconut palm: a ringed trunk curving over by `bend`, a crown of drooping fronds, a few coconuts."""
    pts = []
    for k in range(13):
        u = k / 12
        pts.append((x + bend * u ** 1.8, base - h * u))
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        st.line(trunk, [a, b], max(0.8, h * 0.05 * (1 - 0.4 * i / 12)))
    tx, ty = pts[-1]
    for k in range(9):
        ang = -math.pi + k * math.pi / 8 + rnd.uniform(-0.15, 0.15)
        ln = span * rnd.uniform(0.75, 1.05)
        path = []
        for j in range(9):
            u = j / 8
            px = tx + math.cos(ang) * ln * u
            py = ty + math.sin(ang) * ln * u * 0.5 + ln * 0.55 * u * u * (0.4 + 0.6 * abs(math.cos(ang)))
            path.append((px, py))
        for j, (a, b) in enumerate(zip(path, path[1:])):
            st.line(fronds, [a, b], max(0.5, span * 0.09 * (1 - j / 9)))
        for j in range(2, 8):
            (px, py), (qx, qy) = path[j], path[j + 1]
            d = math.hypot(qx - px, qy - py) or 1
            nx, ny = -(qy - py) / d, (qx - px) / d
            l2 = span * 0.18 * (1 - j / 9)
            for sgn in (-1, 1):
                st.line(fronds, [(px, py), (px + nx * sgn * l2 + (qx - px) * 0.6, py + abs(ny * l2) + 0.6 * l2)], 0.4)
    return tx, ty


# ---------------------------------------------------------------- Stranglethorn: far

ARENA_X = 200                   # the arena's centre (between slots 67 and 333, round the middle one)
ARENA_R = 122                   # its radius on screen
ARENA_BASE = 100                # where its front meets the jungle
SEA_C, SEA_R = 790, 120         # the sea through the gap in the jungle
SHIP_X = 800

SKY = [(0, (8, 18, 22)), (14, (12, 28, 32)), (30, (22, 44, 46)), (46, (40, 62, 58)), (60, (70, 78, 62)),
       (72, (100, 88, 62)), (84, (92, 84, 64)), (100, (60, 66, 56)), (128, (34, 42, 38))]


def paint_sky(st):
    st.img = vstrip_rgb(st, SKY).convert("RGBA")
    glow = radial(st, 40, 80, 260, 40, 60)
    st.img = add_light(st.img, glow, (130, 60, 20), 0.6)
    st.img = add_light(st.img, radial(st, 20, 84, 90, 14, 20), (150, 80, 30), 0.4)
    # Heavy humid cloud: soft dark masses, their undersides glowing near the haze.
    cn = st.noise(8, 6, sx(1), octaves=4, amp=1.1)
    band = profile_v(st.size, P(2), P(62), lambda u: 255 * math.sin(math.pi * u) ** 0.9)
    cm = blur(mul(cn.point(lambda v: int(clamp((v - 132) * 3.4, 0, 255))), band), P(1.2))
    st.img.alpha_composite(tinted(cm, (8, 18, 20), 0.6))
    under = mul(blur(sub(cm, offset(cm, 0, P(-2))), P(0.8)), profile_v(st.size, P(10), P(40), lambda u: 255 * u))
    st.img = add_light(st.img, mul(under, ImageChops.lighter(scale_l(glow, 1.6), flat(st.size, 40))), (200, 120, 70),
                       0.45)


def paint_peaks(st):
    """Steep jungle-clad peaks in two depths, hazed teal, the near ones darker."""
    W = st.W
    for k, (y, amp, seed, col_a) in enumerate(((58, 16, 3, 0.5), (70, 12, 4, 0.3))):
        rnd = random.Random(sx(seed))
        pts = []
        x = -8.0
        while x <= W + 8:
            pts.append((x, y))
            x += rnd.uniform(30, 60)
        # Each control point gets a steep rounded hump (karst-like towers).
        prof = []
        for xx in range(-8, W + 9, 2):
            v = y + 8
            for (px, _py) in pts:
                d = wrapd(W, xx, px % W)
                v = min(v, y - amp * math.exp(-(d / (14 + 6 * k)) ** 2) * (0.6 + 0.4 * math.sin(px * 0.7) ** 2))
            prof.append((xx, v + wave(W, xx, [(1.0, 13, seed), (0.6, 29, seed * 2)])))
        m = st.poly(st.m(), prof + [(W + 8, 130), (-8, 130)])
        bumps = facets(st, sx(seed + 10), 160, 14, levels=5)
        sh = shade(st, m, base=118 - 14 * k, bev=2.0, bev_k=0.5, light=LIGHT, top=10, bottom=-24, y0=y - amp,
                   y1=y + 20, terms=[(bevel(blur(bumps, P(0.5)), P(0.8), 1.2, light=LIGHT), 0.6),
                                     st.grain(sx(seed + 11), 8)])
        put(st, m, PEAKS, sh)
        haze_rim(st, mul(m, radial(st, 40, y, 300, 40, 80)), 0.3 - 0.1 * k, soft=0.5)
        st.img.alpha_composite(tinted(mul(m, profile_v(st.size, P(y - amp), P(y + 16), lambda u: 255 * u)), MIST,
                                      col_a))
        st.img.alpha_composite(tinted(wisps(st, sx(seed + 12), y - 4, y + 12, cells=6, k=2.2, cut=118), MIST,
                                      0.4 - 0.1 * k))


def paint_sea_ship(st):
    """The sea in the gap, and the Bloodsail ship at anchor: a dark hull with a raised stern, three masts with
    furled and half-set sails in red and black, the skull flag at the main, lanterns at the stern."""
    W = st.W
    y0 = 82
    sea = st.m()
    st.poly(sea, curve(W, lambda x: y0 + 24 * smoothstep(SEA_R - 40, SEA_R + 10, abs(wrapd(W, x, SEA_C))),
                       x0=SEA_C - SEA_R - 20, x1=SEA_C + SEA_R + 20) + [(SEA_C + SEA_R + 20, 130),
                                                                       (SEA_C - SEA_R - 20, 130)])
    put(st, sea, WATER, shade(st, sea, base=130, bev=0, top=10, bottom=-22, y0=y0, y1=100,
                              terms=[(st.noise(6, 30, sx(20), 2, 0.8), 0.4)]))
    gl = st.m()
    rnd = random.Random(sx(21))
    for _ in range(120):
        yy = y0 + 1 + rnd.random() ** 1.4 * 16
        xx = rnd.uniform(SEA_C - SEA_R, SEA_C + SEA_R)
        st.line(gl, [(xx, yy), (xx + rnd.uniform(2, 8), yy)], 0.35, fill=rnd.randint(80, 255))
    st.img = add_light(st.img, mul(blur(gl, P(0.3)), sea), (120, 110, 80), 0.3)
    x, wl = SHIP_X, y0 + 4
    hull, deck, masts, red, black, rig, lights = (st.m() for _ in range(7))
    st.poly(hull, [(x - 24, wl - 3), (x - 19, wl - 4), (x + 14, wl - 4), (x + 17, wl - 8), (x + 24, wl - 9),
                   (x + 25, wl - 5), (x + 22, wl + 1.2), (x - 18, wl + 1.2), (x - 25, wl - 5.5), (x - 30, wl - 6.5)])
    st.rect(deck, x - 21, wl - 2.6, x + 21, wl - 2.0)
    for (mx, h) in ((x - 15, 24), (x + 1, 29), (x + 16, 21)):
        st.line(masts, [(mx, wl - 4), (mx, wl - 4 - h)], 0.9)
        for (yy, w) in ((wl - 4 - h * 0.85, h * 0.32), (wl - 4 - h * 0.5, h * 0.42)):
            st.line(masts, [(mx - w / 2, yy), (mx + w / 2, yy)], 0.5)
        top_w, low_w = h * 0.28, h * 0.4
        for (yt, yb, w, col) in ((h * 0.84, h * 0.6, top_w, red if mx != x + 1 else black),
                                 (h * 0.49, h * 0.18, low_w, black if mx != x + 1 else red)):
            ya, yb_ = wl - 4 - yt, wl - 4 - yb
            pts = [(mx - w / 2, ya), (mx + w / 2, ya)]
            for j in range(1, 6):
                v = j / 6
                pts.append((mx + w / 2 + 1.2 * math.sin(math.pi * v), ya + (yb_ - ya) * v))
            pts += [(mx + w * 0.42, yb_), (mx, yb_ + 0.8), (mx - w * 0.42, yb_)]
            for j in range(5, 0, -1):
                v = j / 6
                pts.append((mx - w / 2 + 1.2 * math.sin(math.pi * v), ya + (yb_ - ya) * v))
            st.poly(col, pts)
    st.line(rig, [(x - 30, wl - 6.5), (x - 15, wl - 28)], 0.3)
    st.line(rig, [(x - 15, wl - 28), (x + 1, wl - 33)], 0.3)
    st.line(rig, [(x + 1, wl - 33), (x + 16, wl - 25)], 0.3)
    st.line(rig, [(x + 16, wl - 25), (x + 24, wl - 9)], 0.3)
    st.poly(red, [(x + 1, wl - 33), (x + 6, wl - 32.4), (x + 5, wl - 31), (x + 1, wl - 31.4)])
    for (lx, ly) in ((x + 22, wl - 10), (x - 4, wl - 4.6), (x + 9, wl - 4.6)):
        st.rect(lights, lx - 0.5, ly, lx + 0.5, ly + 1.2)
    put(st, hull, HULL, shade(st, hull, base=104, bev=0.8, bev_k=1.0, light=LIGHT,
                              terms=[(streaks(st, sx(22), False, 3.0), 0.5)]))
    st.img.alpha_composite(tinted(deck, (70, 50, 30), 0.5))
    st.img.alpha_composite(tinted(ImageChops.lighter(masts, rig), (14, 10, 8), 0.9))
    put(st, red, SAIL_RED, shade(st, red, base=112, bev=0.6, bev_k=1.0, light=LIGHT))
    put(st, black, SAIL_BLACK, shade(st, black, base=120, bev=0.6, bev_k=1.0, light=LIGHT))
    ship = ImageChops.lighter(ImageChops.lighter(hull, red), black)
    st.img.alpha_composite(tinted(ImageChops.lighter(ship, masts), MIST, 0.22))
    haze_rim(st, ship, 0.25, soft=0.25)
    st.img = add_light(st.img, lights, FLAME, 0.8)
    st.img = add_light(st.img, blur(lights, P(1.2)), TORCH, 0.4)
    refl = st.m()
    for (lx, ly) in ((x + 22, wl + 2), (x - 4, wl + 2), (x + 9, wl + 2)):
        st.rect(refl, lx - 0.3, ly, lx + 0.4, ly + 4)
    st.img = add_light(st.img, blur(refl, P(0.4)), TORCH, 0.25)
    st.img.alpha_composite(tinted(blur(mul(st.rect(st.m(), x - 24, wl + 0.5, x + 23, wl + 3), sea), P(0.8)),
                                  (2, 6, 8), 0.5))


def tier_y(y, dx, r, sag):
    """A tier line on the arena's near side: a circle seen from a little above, lowest in the middle."""
    u = clamp(dx / r, -1, 1)
    return y + sag * math.sqrt(max(0.0, 1 - u * u))


def paint_arena(st):
    """The Gurubashi Arena: three stepped tiers round the front of a great ring, the far rim and its inner
    seating over the top, arches and carved pilasters, the gate under a troll head, torches and braziers, a
    crumbled right shoulder hung with vines, Bloodsail flags on the rim. Lit warm from the left; the right of
    the drum falls into shadow."""
    cx, R = ARENA_X, ARENA_R
    rnd = random.Random(sx(30))
    tiers = ((R, 74, ARENA_BASE, 6.0), (R * 0.9, 54, 74, 5.2), (R * 0.8, 38, 54, 4.6))  # (radius, top, bottom, sag)
    m = {k: st.m() for k in ("wall", "inner", "seats", "arch", "pil", "mask", "dark", "spikes", "broken", "torch",
                             "gate", "lines", "flagr", "flagb", "pole")}

    def span(r, top, bot, sag, x0=None, x1=None):
        x0 = cx - r if x0 is None else x0
        x1 = cx + r if x1 is None else x1
        topl = [(x, tier_y(top, x - cx, r, sag)) for x in frange(x0, x1, 1.5)]
        botl = [(x, tier_y(bot, x - cx, r, sag)) for x in frange(x0, x1, 1.5)]
        return topl + botl[::-1]

    # The far rim and the inner tiers of seats, seen over the top tier.
    r3 = tiers[2][0]
    back = [(x, 38 - 7.0 * math.sqrt(max(0.0, 1 - ((x - cx) / r3) ** 2))) for x in frange(cx - r3, cx + r3, 1.5)]
    st.poly(m["inner"], back + [(cx + r3, 46), (cx - r3, 46)])
    for k in range(4):
        st.line(m["seats"], [(x, 33.5 - 5.2 * math.sqrt(max(0.0, 1 - ((x - cx) / (r3 * 0.96)) ** 2)) + k * 1.4)
                             for x in frange(cx - r3 * 0.96, cx + r3 * 0.96, 2)], 0.4)
    for (r, top, bot, sag) in tiers:
        st.poly(m["wall"], span(r, top, bot, sag))
        # A cornice at the top of each tier.
        st.poly(m["pil"], span(r + 1.5, top - 1.2, top + 1.2, sag))
    # Arches round each tier: foreshortened toward the sides.
    for t, (r, top, bot, sag) in enumerate(tiers):
        n = (19, 17, 15)[t]
        for i in range(n):
            th = -math.pi / 2 + math.pi * (i + 0.5) / n
            sx_ = math.sin(th)
            x = cx + r * sx_
            fw = math.cos(th)
            if fw < 0.18:
                continue
            aw = (5.2, 4.4, 3.4)[t] * fw
            ah = (bot - top) * 0.58
            yb = tier_y(bot, x - cx, r, sag) - 2.6
            if t == 0 and abs(sx_) < 0.06:
                continue                                     # the gate goes here
            st.rect(m["arch"], x - aw / 2, yb - ah, x + aw / 2, yb)
            st.ellipse(m["arch"], x, yb - ah, aw / 2, aw * 0.55)
            # Pilasters between arches, masks on the bottom tier's.
            th2 = -math.pi / 2 + math.pi * i / n
            px = cx + r * math.sin(th2)
            pw = (2.2, 1.8, 1.5)[t] * math.cos(th2)
            if pw > 0.4:
                st.rect(m["pil"], px - pw / 2, tier_y(top, px - cx, r, sag) + 1, px + pw / 2,
                        tier_y(bot, px - cx, r, sag))
                if t == 0 and i % 2 == 0:
                    my = tier_y(top, px - cx, r, sag) + 4
                    st.ellipse(m["mask"], px, my, pw * 0.9, 2.2)
                    st.rect(m["dark"], px - pw * 0.5, my - 0.6, px - pw * 0.1, my + 0.2)
                    st.rect(m["dark"], px + pw * 0.1, my - 0.6, px + pw * 0.5, my + 0.2)
    # Spiked crenellations on the top rim.
    for i in range(46):
        th = -math.pi / 2 + math.pi * (i + 0.5) / 46
        x = cx + r3 * math.sin(th)
        y = tier_y(38, x - cx, r3, 4.6)
        w = 1.6 * math.cos(th)
        if w > 0.3:
            st.poly(m["spikes"], [(x - w, y + 0.5), (x - w * 0.6, y - 2.4), (x, y - 4.2 if i % 3 == 0 else y - 2.8),
                                  (x + w * 0.6, y - 2.4), (x + w, y + 0.5)])
    # The gate: a tall arch through the bottom tier, a troll head carved above it with tusks.
    gy = tier_y(ARENA_BASE, 0, R, 6.0)
    st.rect(m["gate"], cx - 7, gy - 18, cx + 7, gy)
    st.ellipse(m["gate"], cx, gy - 18, 7, 6)
    st.poly(m["pil"], [(cx - 10, gy), (cx - 10, gy - 22), (cx - 6, gy - 27), (cx + 6, gy - 27), (cx + 10, gy - 22),
                       (cx + 10, gy)])
    st.poly(m["pil"], [(cx - 10, gy), (cx - 10, gy - 20), (cx + 10, gy - 20), (cx + 10, gy)], fill=0)
    hy = tier_y(54, 0, tiers[1][0], 5.2) + 3
    st.poly(m["mask"], [(cx - 8, hy), (cx + 8, hy), (cx + 9, hy + 6), (cx + 5, hy + 12), (cx - 5, hy + 12),
                        (cx - 9, hy + 6)])
    st.poly(m["mask"], [(cx - 10, hy - 1), (cx - 3, hy - 4), (cx + 3, hy - 4), (cx + 10, hy - 1), (cx + 8, hy + 1),
                        (cx - 8, hy + 1)])
    for sgn in (-1, 1):
        st.rect(m["dark"], cx + sgn * 4 - 1.6, hy + 3, cx + sgn * 4 + 1.6, hy + 5)
        st.line(m["spikes"], [(cx + sgn * 3.5, hy + 11), (cx + sgn * 8, hy + 10), (cx + sgn * 9.5, hy + 5)], 1.0)
    st.rect(m["dark"], cx - 3.4, hy + 8.4, cx + 3.4, hy + 10.4)
    # The crumbled right shoulder: bites out of the top two tiers, rubble below.
    for (x0, y0, x1, y1) in ((cx + 62, 30, cx + 112, 46), (cx + 82, 46, cx + 118, 62), (cx + 100, 62, cx + 124, 70)):
        bite = jagged(rnd, [(x0, y0), (x0 + (x1 - x0) * 0.3, y1 - 2), (x0 + (x1 - x0) * 0.6, y1 + 1),
                            (x1, y1 + 4)], rounds=3, amp=1.5)
        poly = bite + [(x1 + 6, y0 - 10), (x0, y0 - 10)]
        for mk in ("wall", "pil", "arch", "spikes", "mask"):
            st.poly(m[mk], poly, fill=0)
        st.line(m["broken"], bite, 0.8)
    # Torches round the tiers and braziers either side of the gate.
    torches = []
    for t, (r, top, bot, sag) in enumerate(tiers):
        for th in (-1.15, -0.62, 0.62):
            x = cx + r * math.sin(th)
            y = tier_y(top, x - cx, r, sag) - 1.2
            torches.append((x, y))
    torches += [(cx - 13, gy - 9), (cx + 13, gy - 9), (cx - 34, 35.5), (cx + 30, 35.5)]
    for (tx, ty) in torches:
        st.rect(m["torch"], tx - 0.45, ty, tx + 0.45, ty + 3)
    # Bloodsail flags planted on the rim.
    for (fx, fy, d) in ((cx - 52, 36, 1), (cx + 46, 36.5, 1)):
        st.line(m["pole"], [(fx, fy), (fx, fy - 14)], 0.5)
        st.poly(m["flagr"], [(fx + 0.3, fy - 14), (fx + 8 * d, fy - 13.2), (fx + 7 * d, fy - 10.8),
                             (fx + 8.4 * d, fy - 8.4), (fx + 0.3, fy - 9)])
        st.poly(m["flagb"], [(fx + 0.3, fy - 12.6), (fx + 4.4 * d, fy - 12.2), (fx + 4.4 * d, fy - 10),
                             (fx + 0.3, fy - 10.4)])

    # Paint: the inner bowl first (dark, its seats faintly lit), then the drum.
    put(st, m["inner"], ARENA, shade(st, m["inner"], base=88, bev=0.5, bev_k=1.0, light=LIGHT, top=10, bottom=-12,
                                     y0=28, y1=44, terms=[st.grain(sx(31), 8)]))
    st.img = add_light(st.img, mul(m["seats"], m["inner"]), (90, 70, 46), 0.3)
    drum = hprof(st, [(cx - R, cx + R,
                       lambda u: 128 + 34 * (1 - smoothstep(0.0, 0.45, u)) - 40 * smoothstep(0.55, 1.0, u))])
    blocks = st.noise(300, 40, sx(32), octaves=1, amp=0.5)
    stains = st.noise(60, 8, sx(33), octaves=2, amp=1.0)
    body = ImageChops.lighter(m["wall"], m["pil"])
    sh = shade(st, m["wall"], base=110, bev=0.9, bev_k=1.0, light=LIGHT, top=10, bottom=-18, y0=30, y1=ARENA_BASE,
               terms=[(drum, 1.0), (blocks, 0.5), (stains, 0.4), st.grain(sx(34), 8)])
    put(st, m["wall"], ARENA, sh, outline=0.4, outline_col=(5, 6, 5), outline_a=0.6)
    put(st, m["pil"], ARENA, shade(st, m["pil"], base=126, bev=0.6, bev_k=1.2, light=LIGHT,
                                   terms=[(drum, 1.0), (blocks, 0.4)]), outline=0.3, outline_col=(5, 6, 5),
        outline_a=0.6)
    # Courses across the drum, following its curve.
    lines = st.m()
    for k in range(30):
        yy = 38 + k * 2.2
        st.line(lines, [(x, tier_y(yy, x - cx, R, 5.0)) for x in frange(cx - R, cx + R, 3)], 0.3)
    st.img.alpha_composite(tinted(mul(lines, body), (10, 10, 8), 0.35))
    # Arches: deep, their insides darker toward the bottom, a few lit from within.
    deep = profile_v(st.size, P(36), P(ARENA_BASE), lambda u: 255 * (0.8 + 0.15 * u))
    st.img.alpha_composite(tinted(mul(m["arch"], deep), (6, 7, 6), 0.9))
    jamb = mul(m["arch"], sub(m["arch"], offset(m["arch"], P(-1.0), P(0.6))))
    st.img = add_light(st.img, blur(jamb, P(0.3)), (60, 56, 44), 0.3)
    put(st, m["mask"], ARENA, shade(st, m["mask"], base=140, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(m["dark"], (5, 4, 3), 0.9))
    put(st, m["spikes"], BONE, shade(st, m["spikes"], base=118, bev=0.5, bev_k=1.2, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(m["gate"], (4, 4, 3), 0.95))
    # Moss and vines: moss along the cornices, vines hanging over the broken shoulder and down the drum.
    ledge = mul(blur(sub(body, offset(body, 0, P(1.6))), P(0.6)),
                st.noise(200, 30, sx(35), 2, 1.0).point(lambda v: int(clamp((v - 120) * 4, 0, 255))))
    st.img.alpha_composite(tinted(ledge, (30, 52, 26), 0.7))
    vines = st.m()
    vr = random.Random(sx(36))
    for _ in range(46):
        x = cx + vr.uniform(-R * 0.95, R * 0.95)
        if x > cx + 60:
            x += vr.uniform(0, 10)
        y = vr.uniform(36, 64)
        ln = vr.uniform(6, 22) * (1.6 if x > cx + 60 else 1.0)
        pts = [(x + 0.6 * math.sin(k * 0.9 + x), y + ln * k / 6) for k in range(7)]
        st.line(vines, pts, 0.45)
        for k in range(1, 6, 2):
            st.ellipse(vines, pts[k][0] + 0.5, pts[k][1], 0.8, 0.5)
    vines = mul(vines, grow(ImageChops.lighter(body, m["arch"]), P(1.0)))
    put(st, vines, VINE, shade(st, vines, base=120, bev=0.3, bev_k=1.0, light=LIGHT))
    allm = ImageChops.lighter(ImageChops.lighter(body, m["inner"]), m["spikes"])
    st.img.alpha_composite(tinted(allm, MIST, 0.14))
    haze_rim(st, allm, 0.36, soft=0.25)
    haze_rim(st, m["broken"], 0.15, soft=0.3)
    st.img.alpha_composite(tinted(m["pole"], (12, 8, 6), 0.9))
    put(st, m["flagr"], SAIL_RED, shade(st, m["flagr"], base=124, bev=0.4, bev_k=1.0, light=LIGHT))
    put(st, m["flagb"], SAIL_BLACK, shade(st, m["flagb"], base=120, bev=0.3, bev_k=1.0))
    # Light: torchlight pools on the stone, the flames, and the gate glowing from the sand inside.
    glow = mul(m["gate"], profile_v(st.size, P(gy - 22), P(gy), lambda u: 255 * (0.05 + 0.5 * u ** 1.6)))
    st.img = add_light(st.img, glow, TORCH, 0.5)
    lit_arches = st.m()
    for (lx, ly) in ((cx - 55, 86), (cx + 38, 88), (cx - 22, 66), (cx + 18, 66), (cx - 70, 64)):
        st.ellipse(lit_arches, lx, ly, 2.6, 4)
    st.img = add_light(st.img, mul(blur(lit_arches, P(1.2)), m["arch"]), TORCH, 0.4)
    for (tx, ty) in torches:
        st.img = add_light(st.img, mul(radial(st, tx, ty + 2, 8, 7, 4), body), TORCH, 0.3)
        st.img = add_light(st.img, radial(st, tx, ty - 0.8, 0.7, 1.2, 0.5), FLAME, 0.9)
        st.img = add_light(st.img, radial(st, tx, ty - 0.8, 2.6, 2.6, 1.6), TORCH, 0.3)
    st.img.alpha_composite(tinted(m["torch"], (16, 10, 6), 0.9))
    return allm


def frange(a, b, step):
    out, x = [], a
    while x < b:
        out.append(x)
        x += step
    out.append(b)
    return out


def canopy_row(st, seed, base, h0, h1, col, gaps=(), step=(10, 22), fill_to=130, palms=0.0):
    """A row of jungle trees: each a dome of lumps from base up to h0..h1, palms among them, the canopy's mass
    filled below. Inside a gap (x0, x1, cap) the crowns stay below row cap; with cap None there are no trees and
    the mass sinks away, so whatever is behind shows through."""
    rnd = random.Random(seed)
    W = st.W
    m, hgt, trunks = st.m(), st.m(), st.m()

    def sink(x):
        d = 0.0
        for a, b, c in gaps:
            if c is None:
                mid, half = (a + b) / 2, (b - a) / 2
                d = max(d, 1 - smoothstep(half - 24, half, abs(wrapd(W, x, mid))))
        return d

    x = rnd.uniform(0, 8)
    while x < W:
        h = rnd.uniform(h0, h1)
        cap = 0
        for a, b, c in gaps:
            if a <= x <= b and c is not None:
                cap = c
        if sink(x) < 0.05:
            top = max(base - h, cap) if cap else base - h
            if rnd.random() < palms:
                palm(st, trunks, m, rnd, x, base, (base - top) * 1.15, rnd.uniform(-8, 8), (base - top) * 0.45)
            else:
                w = (base - top) * rnd.uniform(1.1, 1.6)
                for _ in range(int(10 + w)):
                    u = rnd.random()
                    cy = top + (base - top) * (0.15 + 0.85 * u)
                    spread = w * (0.25 + 0.3 * u ** 0.6)
                    cx = x + rnd.uniform(-1, 1) * spread
                    r = w * rnd.uniform(0.12, 0.22)
                    st.ellipse(m, cx, cy, r * 1.15, r * 0.85)
                    st.ellipse(hgt, cx, cy, r * 1.15, r * 0.85, fill=rnd.randint(80, 255))
        x += rnd.uniform(*step)
    fill = [(xx, base + 1 + 34 * sink(xx)) for xx in range(-8, W + 9, 2)]
    st.poly(m, fill + [(W + 8, fill_to), (-8, fill_to)])
    st.img.alpha_composite(tinted(trunks, tuple(int(c * 0.7) for c in col)))
    tex = st.noise(260, 40, seed + 50, octaves=2, amp=1.0)
    sh = shade(st, m, base=122, bev=1.6, bev_k=1.0, light=LIGHT,
               terms=[(bevel(blur(hgt, P(0.5)), P(0.8), 1.4, light=LIGHT), 0.8), (tex, 0.3),
                      (bevel(tex, P(0.5), 1.0, light=LIGHT), 0.4),
                      profile_v(st.size, P(base - h1), P(base + 6), lambda u: 128 + 10 - 30 * u)])
    st.img.alpha_composite(material(m, [(0, tuple(int(c * 0.4) for c in col)), (128, col),
                                        (255, tuple(min(255, int(c * 2.0)) for c in col))], sh))
    return m


def far():
    st = Strip(1024, 128)
    W = st.W
    paint_sky(st)
    paint_peaks(st)
    paint_sea_ship(st)
    gap = (SEA_C - SEA_R + 20, SEA_C + SEA_R - 20, None)
    # The farthest canopy, behind the arena, then the arena, then nearer rows with mist between.
    r0 = canopy_row(st, sx(40), 88, 8, 16, (34, 58, 50), gaps=[gap], step=(5, 11))
    st.img.alpha_composite(tinted(r0, MIST, 0.35))
    haze_rim(st, r0, 0.18, soft=0.4)
    st.img.alpha_composite(tinted(wisps(st, sx(41), 76, 92, cells=6, k=2.2, cut=118), MIST, 0.35))
    paint_arena(st)
    st.img.alpha_composite(tinted(wisps(st, sx(42), 88, 102, cells=7, k=2.2, cut=116), MIST, 0.3))
    for k, (seed, base, h0, h1, col, step, palms, fog) in enumerate((
            (sx(43), 100, 8, 18, (24, 44, 36), (8, 16), 0.25, 0.22),
            (sx(44), 110, 12, 26, (14, 30, 24), (12, 22), 0.3, 0.1))):
        gp = [(SEA_C - SEA_R + 40, SEA_C + SEA_R - 40, None), (ARENA_X - 70, ARENA_X + 70, base - 6)]
        m = canopy_row(st, seed, base, h0, h1, col, gaps=gp, step=step, palms=palms)
        haze_rim(st, m, 0.2 - 0.05 * k, soft=0.35)
        foot = profile_v(st.size, P(base - 16), P(base + 4), lambda u: 255 * u ** 1.4)
        st.img.alpha_composite(tinted(mul(m, foot), MIST, fog))
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(22), lambda u: 255 * (1 - u) ** 1.5), (2, 8, 10), 0.4))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Stranglethorn: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
BRAZIERS = (76, 344)            # the carved braziers flanking the arena road (floor 1's window)
BEACH_X0, BEACH_X1 = 596, 790
LANTERN = (470, 66)             # Kurzen's watchtower lantern
FLAG_SKULL = [(0, (40, 38, 34)), (128, (150, 144, 128)), (255, (220, 214, 196))]


def jungle_tree(st, bark, leaf, lh, rnd, x, tw, cw, low):
    """A big jungle tree at the strip's edge: a tall trunk flaring into buttress roots, its crown above the frame
    with lumps hanging down to row `low`."""
    st.poly(bark, [(x - tw * 0.42, -4), (x + tw * 0.42, -4), (x + tw * 0.5, BASE - 16), (x + tw * 0.9, BASE - 6),
                   (x + tw * 1.8, BASE + 1), (x - tw * 1.7, BASE + 1), (x - tw * 0.95, BASE - 5),
                   (x - tw * 0.5, BASE - 15)])
    for sgn, k in ((-1, 1.6), (1, 1.4)):
        st.poly(bark, [(x + sgn * tw * 0.3, BASE - 12), (x + sgn * tw * k * 1.4, BASE + 1),
                       (x + sgn * tw * k * 0.9, BASE + 1)])
    for _ in range(int(cw * 0.9)):
        cx = x + rnd.uniform(-1, 1) * cw
        cy = rnd.uniform(-12, low) - 6 * abs(cx - x) / cw
        r = rnd.uniform(5, 11)
        st.ellipse(leaf, cx, cy, r * 1.2, r * 0.8)
        st.ellipse(lh, cx, cy, r * 1.2, r * 0.8, fill=rnd.randint(80, 255))


def hanging_vines(st, m, rnd, x0, x1, n, y0, l0, l1):
    """Vines hanging from a crown: wavering strands with leaves along them."""
    for _ in range(n):
        x = rnd.uniform(x0, x1)
        ln = rnd.uniform(l0, l1)
        ph = rnd.uniform(0, 6)
        pts = [(x + 0.8 * math.sin(ph + k * 0.7), y0 + ln * k / 10) for k in range(11)]
        st.line(m, pts, 0.5)
        for k in range(2, 11, 2):
            px, py = pts[k]
            sgn = 1 if k % 4 else -1
            st.ellipse(m, px + sgn * 1.0, py, 1.1, 0.55)


def liana(st, m, a, b, sag, w=0.7):
    """A liana slung between two points, sagging in the middle."""
    pts = []
    for k in range(17):
        u = k / 16
        pts.append((a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u + sag * 4 * u * (1 - u)))
    st.line(m, pts, w)


def broad_leaves(st, m, h, rnd, x, base, size, n=5):
    """A clump of broad jungle leaves (elephant ears) on short stalks, fanning out and drooping."""
    for _ in range(n):
        a = rnd.uniform(-1.2, 1.2)
        ln = size * rnd.uniform(0.6, 1.0)
        sx_, sy = x + math.sin(a) * ln * 0.5, base - math.cos(a) * ln * 0.6
        st.line(m, [(x, base), (sx_, sy)], 0.5)
        L = size * rnd.uniform(0.5, 0.75)
        d = 1 if a > 0 else -1
        tip = (sx_ + d * L * 0.9, sy + L * 0.35)
        pts = [(sx_, sy), (sx_ + d * L * 0.4, sy - L * 0.32), (sx_ + d * L * 0.8, sy - L * 0.12), tip,
               (sx_ + d * L * 0.55, sy + L * 0.3), (sx_ + d * L * 0.2, sy + L * 0.22)]
        st.poly(m, pts)
        st.poly(h, pts, fill=rnd.randint(90, 255))


def brazier(st, bm, x, base):
    """A carved Gurubashi brazier: a stepped plinth, a pillar with a tusked mask, a wide stone bowl."""
    st.rect(bm["stone"], x - 7, base - 4, x + 7, base + 1)
    st.rect(bm["stone"], x - 5.5, base - 7, x + 5.5, base - 4)
    st.poly(bm["stone"], [(x - 3.6, base - 7), (x + 3.6, base - 7), (x + 3.0, base - 24), (x - 3.0, base - 24)])
    st.poly(bm["stone"], [(x - 8, base - 28), (x + 8, base - 28), (x + 6, base - 24), (x - 6, base - 24)])
    st.rect(bm["stone"], x - 8.6, base - 29.5, x + 8.6, base - 27.6)
    st.poly(bm["mask"], [(x - 3.8, base - 21), (x + 3.8, base - 21), (x + 4.2, base - 16), (x + 2.2, base - 11),
                         (x - 2.2, base - 11), (x - 4.2, base - 16)])
    st.rect(bm["dark"], x - 2.8, base - 18.6, x - 0.8, base - 17.2)
    st.rect(bm["dark"], x + 0.8, base - 18.6, x + 2.8, base - 17.2)
    st.rect(bm["dark"], x - 1.8, base - 13.6, x + 1.8, base - 12.4)
    for sgn in (-1, 1):
        st.line(bm["tusk"], [(x + sgn * 1.6, base - 12.6), (x + sgn * 4.2, base - 13.4), (x + sgn * 5.0, base - 16.5)],
                0.7)
    return x, base - 30


def watchtower(st, wm, x, base):
    """Kurzen's watchtower: four log posts with cross-braces, a plank platform with a rail, a thatched roof, a
    ladder, a lantern hung under the roof."""
    top, plat = 40, 62
    for px in (x - 12, x + 12):
        st.poly(wm["logs"], [(px - 1.4, base + 1), (px + 1.4, base + 1), (px + 1.1, top + 2), (px - 1.1, top + 2)])
    for px in (x - 6, x + 6):
        st.poly(wm["back"], [(px - 1.0, base + 1), (px + 1.0, base + 1), (px + 0.8, plat), (px - 0.8, plat)])
    for (a, b) in (((x - 12, base - 4), (x + 12, plat + 6)), ((x + 12, base - 4), (x - 12, plat + 6)),
                   ((x - 12, plat + 20), (x + 12, plat + 20))):
        st.line(wm["logs"], [a, b], 1.0)
    st.rect(wm["plank"], x - 16, plat - 1, x + 16, plat + 2.2)
    st.rect(wm["logs"], x - 15, plat - 9, x + 15, plat - 7.8)
    for k in range(7):
        st.rect(wm["logs"], x - 14 + k * 4.6, plat - 9, x - 13.2 + k * 4.6, plat - 1)
    st.poly(wm["thatch"], [(x - 20, top + 3), (x - 5, top - 9), (x + 5, top - 9), (x + 20, top + 3), (x + 17, top + 5),
                           (x - 17, top + 5)])
    for k in range(9):
        st.line(wm["ladder"], [(x + 17 + k * 0.6, plat + 3 + k * 5), (x + 22 + k * 0.6, plat + 3 + k * 5)], 0.6)
    st.line(wm["ladder"], [(x + 16.6, plat + 2), (x + 21.6, base + 1)], 0.8)
    st.line(wm["ladder"], [(x + 21.6, plat + 2), (x + 26.6, base + 1)], 0.8)
    lx, ly = LANTERN
    st.line(wm["iron"], [(lx, top + 4), (lx, ly - 2.6)], 0.4)
    st.poly(wm["glass"], [(lx - 1.8, ly - 2), (lx + 1.8, ly - 2), (lx + 2.1, ly + 2.4), (lx - 2.1, ly + 2.4)])
    st.poly(wm["iron"], [(lx - 2.6, ly - 1.6), (lx, ly - 3.6), (lx + 2.6, ly - 1.6)])


def tent(st, tm, x, base, w, h):
    """An army tent of patched canvas, ridge pole and guy ropes, its flap half open."""
    st.poly(tm["canvas"], [(x - w / 2, base + 1), (x - w * 0.42, base - h * 0.55), (x - w * 0.2, base - h),
                           (x + w * 0.2, base - h), (x + w * 0.42, base - h * 0.55), (x + w / 2, base + 1)])
    st.poly(tm["dark"], [(x - 3, base + 1), (x, base - h * 0.7), (x + 4, base + 1)])
    st.line(tm["rope"], [(x - w * 0.2, base - h), (x - w * 0.75, base + 1)], 0.3)
    st.line(tm["rope"], [(x + w * 0.2, base - h), (x + w * 0.75, base + 1)], 0.3)
    st.line(tm["rope"], [(x - w * 0.24, base - h - 0.4), (x + w * 0.24, base - h - 0.4)], 0.8)


def cannon(st, cm, x, base):
    """A ship's cannon on its wooden carriage, the muzzle raised a little."""
    st.poly(cm["wood"], [(x - 8, base - 3), (x + 6, base - 3), (x + 5, base - 7), (x - 6, base - 8)])
    st.ellipse(cm["wheel"], x - 5, base - 2, 2.4, 2.4)
    st.ellipse(cm["wheel"], x + 4, base - 2, 2.4, 2.4)
    st.poly(cm["iron"], rot([(x - 9, base - 7.5), (x + 9, base - 8.3), (x + 9, base - 11.3), (x - 9, base - 12.5)],
                            x, base - 10, -0.12))
    st.ellipse(cm["iron"], x - 9.5, base - 10, 2.6, 2.8)
    st.ellipse(cm["iron"], x + 9.8, base - 11.2, 1.2, 1.7)
    for k in range(3):
        st.ellipse(cm["iron"], x + 13 + k * 2.4, base - 1, 1.1, 1.1)


def stepped_shrine(st, sm, rnd, x, base):
    """A Bloodscalp shrine in the style of Zul'Kunda: three stepped stone courses, a stair up the middle, a great
    carved troll head on top, its brow and tusks, broken pillars either side."""
    for k, (w, h) in enumerate(((60, 9), (46, 8), (32, 8))):
        y1 = base - sum(hh for _, hh in ((60, 9), (46, 8), (32, 8))[:k])
        st.rect(sm["stone"], x - w / 2, y1 - h, x + w / 2, y1 + (1 if k == 0 else 0))
        st.rect(sm["ledge"], x - w / 2 - 1.2, y1 - h - 1.2, x + w / 2 + 1.2, y1 - h + 0.6)
    st.poly(sm["stair"], [(x - 6, base + 1), (x + 6, base + 1), (x + 4, base - 25), (x - 4, base - 25)])
    for k in range(12):
        yy = base - 2 - k * 2.1
        st.line(sm["lines"], [(x - 6 + k * 0.16, yy), (x + 6 - k * 0.16, yy)], 0.35)
    hy = base - 25
    st.poly(sm["head"], [(x - 11, hy), (x - 12, hy - 12), (x - 9, hy - 20), (x - 3, hy - 24), (x + 3, hy - 24),
                         (x + 9, hy - 20), (x + 12, hy - 12), (x + 11, hy)])
    st.poly(sm["head"], [(x - 15, hy - 16), (x - 11, hy - 19), (x - 10, hy - 11), (x - 14, hy - 9)])
    st.poly(sm["head"], [(x + 15, hy - 16), (x + 11, hy - 19), (x + 10, hy - 11), (x + 14, hy - 9)])
    st.rect(sm["brow"], x - 10, hy - 17, x + 10, hy - 14.6)
    st.rect(sm["dark"], x - 7.5, hy - 14.4, x - 2.6, hy - 11.6)
    st.rect(sm["dark"], x + 2.6, hy - 14.4, x + 7.5, hy - 11.6)
    st.poly(sm["stone2"], [(x - 1.8, hy - 13), (x + 1.8, hy - 13), (x + 2.6, hy - 7), (x - 2.6, hy - 7)])
    st.rect(sm["dark"], x - 6.5, hy - 5, x + 6.5, hy - 1.6)
    for sgn in (-1, 1):
        st.line(sm["tusk"], [(x + sgn * 5, hy - 2.2), (x + sgn * 9.5, hy - 3.5), (x + sgn * 11, hy - 9)], 1.2)
    for (px, h, broken) in ((x - 46, 34, True), (x + 44, 26, False), (x + 58, 14, True)):
        top = base - h
        pts = [(px - 3.4, base + 1), (px - 3.2, top + 3)]
        pts += [(px - 1.5, top + (2 if broken else 0)), (px + 1, top + (5 if broken else 0)),
                (px + 3.2, top + (1 if broken else 3))]
        pts += [(px + 3.4, base + 1)]
        st.poly(sm["stone"], pts)
        if not broken:
            st.rect(sm["ledge"], px - 4.6, top - 1, px + 4.6, top + 1.4)
        for k in range(int(h / 6)):
            st.line(sm["lines"], [(px - 3.3, base - 4 - k * 6), (px + 3.3, base - 4 - k * 6)], 0.4)
    # A carved block fallen from the head, half buried.
    st.poly(sm["stone2"], rot([(x + 24, base + 1), (x + 24, base - 5), (x + 33, base - 6), (x + 34, base + 1)],
                              x + 29, base, 0.15))


def mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(100))

    # The ground: dark jungle floor, the beach's sand in its stretch.
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.3)
    gn = st.noise(70, 4, sx(102), octaves=3, amp=0.9)
    put(st, g, MOSS, shade(st, g, base=100, bev=1.4, bev_k=0.9, light=LIGHT, top=16, bottom=-34, y0=GROUND_Y - 4,
                           y1=128, terms=[(gn, 0.8), st.grain(sx(103), 9)]), shadow=(0, -1.5, 3, 0.5))
    sand = st.poly(st.m(), [(BEACH_X0 - 20, GROUND_Y + 2), (BEACH_X0, GROUND_Y - 0.5), (BEACH_X1, GROUND_Y - 0.5),
                            (BEACH_X1 + 20, GROUND_Y + 2), (BEACH_X1 + 20, 130), (BEACH_X0 - 20, 130)])
    sand = blur(sand, P(2.0))
    put(st, sand, SAND, shade(st, sand, base=104, bev=0, top=10, bottom=-24, y0=GROUND_Y - 1, y1=GROUND_Y + 10,
                              terms=[(st.noise(120, 8, sx(104), 2, 1.0), 0.5), st.grain(sx(105), 14)]))

    # The big jungle trees: trunks now, crowns and vines over everything else.
    bark, leaf, lh = st.m(), st.m(), st.m()
    jungle_tree(st, bark, leaf, lh, rnd, 32, 12, 40, 24)
    jungle_tree(st, bark, leaf, lh, rnd, 806, 10, 34, 20)
    bark_v = streaks(st, sx(106), vertical=True, density=2.4)
    ridges = bark_v.point(lambda v: int(clamp(128 + (v - 128) * 2.2, 0, 255)))
    cyl = hprof(st, [(x - tw * 0.5, x + tw * 0.5, lambda u: 128 + 26 * (1 - smoothstep(0.0, 0.5, u))
                      - 34 * smoothstep(0.55, 1, u)) for x, tw in ((32, 12), (806, 10))])
    put(st, bark, BARK, shade(st, bark, base=108, bev=2.0, bev_k=1.1, light=LIGHT,
                              terms=[(cyl, 0.9), (ridges, 0.7), (bevel(ridges, P(0.8), 1.0, light=(-1, 0)), 0.5),
                                     st.grain(sx(107), 8)]), outline=0.6, outline_col=(3, 3, 2), outline_a=0.8)
    bmoss = mul(bark, st.noise(120, 16, sx(108), 2, 1.0).point(lambda v: int(clamp((v - 120) * 4, 0, 255))))
    st.img.alpha_composite(tinted(bmoss, (26, 44, 22), 0.6))

    # Palms.
    ptr, pfr = st.m(), st.m()
    crowns_at = []
    for (x, h, bend, span) in ((376, 58, -16, 27), (588, 50, 10, 24), (632, 40, -6, 19), (842, 46, 12, 22)):
        crowns_at.append(palm(st, ptr, pfr, rnd, x, BASE, h, bend, span))
    rings = st.m()
    for k in range(80):
        st.line(rings, [(-4, k * 1.6), (W + 4, k * 1.6 + 0.6)], 0.35)
    put(st, ptr, PALM, shade(st, ptr, base=112, bev=1.0, bev_k=1.1, light=LIGHT, terms=[st.grain(sx(109), 10)]),
        outline=0.4, outline_col=(3, 3, 2), outline_a=0.7)
    st.img.alpha_composite(tinted(mul(rings, ptr), (10, 8, 5), 0.5))
    nuts = st.m()
    for (tx, ty) in crowns_at:
        for k in range(3):
            st.ellipse(nuts, tx - 1.6 + k * 1.6, ty + 1.6 + (k % 2) * 0.6, 1.0, 1.0)

    # The braziers either side of the road to the arena.
    bm = {k: st.m() for k in ("stone", "mask", "dark", "tusk")}
    fires = [brazier(st, bm, x, BASE) for x in BRAZIERS]
    stone_n = st.noise(300, 40, sx(110), octaves=1, amp=0.6)
    put(st, bm["stone"], STONE, shade(st, bm["stone"], base=110, bev=1.0, bev_k=1.2, light=LIGHT,
                                      terms=[(stone_n, 0.6), st.grain(sx(111), 10)]), outline=0.4,
        outline_col=(3, 4, 3), outline_a=0.7, shadow=(1.5, 1, 1.5, 0.5))
    put(st, bm["mask"], STONE, shade(st, bm["mask"], base=134, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(bm["dark"], (4, 3, 2), 0.92))
    put(st, bm["tusk"], BONE, shade(st, bm["tusk"], base=130, bev=0.4, bev_k=1.2, light=LIGHT), outline=0.2)

    # Kurzen's camp: the watchtower, a tent, sandbags.
    wm = {k: st.m() for k in ("logs", "back", "plank", "thatch", "ladder", "iron", "glass")}
    watchtower(st, wm, 470, BASE)
    tm = {k: st.m() for k in ("canvas", "dark", "rope")}
    tent(st, tm, 522, BASE, 34, 20)
    bags = st.m()
    for k in range(7):
        st.ellipse(bags, 540 + k * 5.2 + (2.6 if k > 3 else 0), BASE - 2 - (4.2 if k > 3 else 0), 3, 2.2)
    wood_v = streaks(st, sx(112), vertical=True, density=2.0)
    put(st, wm["back"], TIMBER, shade(st, wm["back"], base=84, bev=0.4, terms=[(wood_v, 0.5)]))
    put(st, ImageChops.lighter(wm["logs"], wm["ladder"]), TIMBER,
        shade(st, ImageChops.lighter(wm["logs"], wm["ladder"]), base=110, bev=0.8, bev_k=1.2, light=LIGHT,
              terms=[(wood_v, 0.6), st.grain(sx(113), 10)]), outline=0.4, outline_col=(3, 2, 2), outline_a=0.8)
    put(st, wm["plank"], TIMBER, shade(st, wm["plank"], base=124, bev=0.5, bev_k=1.2, light=LIGHT), outline=0.3)
    put(st, wm["thatch"], THATCH, shade(st, wm["thatch"], base=108, bev=1.2, bev_k=1.0, light=LIGHT,
                                        terms=[(streaks(st, sx(114), True, 3.0), 0.7), st.grain(sx(115), 14)]),
        outline=0.4, outline_col=(4, 3, 1), outline_a=0.7, shadow=(1, 2, 2, 0.6))
    put(st, wm["iron"], IRONC, shade(st, wm["iron"], base=100, bev=0.3))
    put(st, tm["canvas"], CANVAS, shade(st, tm["canvas"], base=104, bev=1.4, bev_k=1.0, light=LIGHT, top=10, bottom=-16,
                                        y0=BASE - 20, y1=BASE, terms=[(st.noise(60, 10, sx(116), 2, 1.0), 0.5)]),
        outline=0.4, shadow=(1.5, 1, 2, 0.5))
    st.img.alpha_composite(tinted(tm["dark"], (4, 4, 3), 0.92))
    st.img.alpha_composite(tinted(tm["rope"], (40, 36, 26), 0.8))
    put(st, bags, CANVAS, shade(st, bags, base=96, bev=1.0, bev_k=1.0, light=LIGHT), outline=0.4)

    # The Bloodsail beach: the skull flag, a cannon and shot, barrels, a broken mast with its torn sail.
    fm = {k: st.m() for k in ("pole", "red", "black", "skull")}
    st.line(fm["pole"], [(650, BASE + 1), (650, 40)], 1.0)
    st.ellipse(fm["pole"], 650, 39.5, 1.2, 1.2)
    fl = [(651, 42), (670, 43.5), (684, 41.6), (682, 47), (686, 52.5), (670, 54), (651, 55)]
    st.poly(fm["black"], fl)
    st.poly(fm["red"], [(651, 42), (670, 43.5), (684, 41.6), (683, 44.4), (670, 46.4), (651, 45)])
    st.poly(fm["red"], [(651, 52), (670, 51.2), (685, 50.2), (686, 52.5), (670, 54), (651, 55)])
    st.ellipse(fm["skull"], 666, 47.6, 2.6, 2.2)
    st.rect(fm["skull"], 664.6, 49, 667.4, 50.6)
    st.line(fm["skull"], [(661, 51.6), (671, 46)], 0.6)
    st.line(fm["skull"], [(661, 46), (671, 51.6)], 0.6)
    cm = {k: st.m() for k in ("wood", "wheel", "iron")}
    cannon(st, cm, 704, BASE)
    bar = {k: st.m() for k in ("barrel", "hoops", "gaps", "lid", "body", "frame", "nails")}
    barrel(st, bar, 726, BASE, 7, 10)
    barrel(st, bar, 734, BASE, 7, 9)
    crate(st, bar, 618, BASE, 10, 9)
    mast = {k: st.m() for k in ("wood", "sail", "rope")}
    st.poly(mast["wood"], rot([(760, BASE + 1), (764, BASE + 1), (763.4, 30), (760.6, 30)], 762, BASE, 0.16))
    st.poly(mast["wood"], rot([(746, 44), (782, 44), (782, 46.2), (746, 46.2)], 762, BASE, 0.16))
    st.poly(mast["sail"], rot([(748, 46), (780, 46), (778, 58), (771, 62), (768, 57), (762, 66), (757, 59), (750, 63)],
                              762, BASE, 0.16))
    st.line(mast["rope"], rot([(746, 45), (740, BASE)], 762, BASE, 0.16), 0.35)
    st.line(mast["rope"], [(766, 36), (786, BASE + 1)], 0.35)
    put(st, fm["pole"], TIMBER, shade(st, fm["pole"], base=110, bev=0.4, bev_k=1.2, light=LIGHT), outline=0.3)
    put(st, fm["black"], SAIL_BLACK, shade(st, fm["black"], base=126, bev=0.8, bev_k=1.0, light=LIGHT,
                                           terms=[(st.noise(30, 10, sx(117), 2, 1.0), 0.6)]))
    put(st, fm["red"], SAIL_RED, shade(st, fm["red"], base=118, bev=0.6, bev_k=1.0, light=LIGHT,
                                       terms=[(st.noise(30, 10, sx(117), 2, 1.0), 0.6)]))
    put(st, fm["skull"], FLAG_SKULL, shade(st, fm["skull"], base=150, bev=0.3))
    put(st, cm["wood"], TIMBER, shade(st, cm["wood"], base=110, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.4)
    put(st, ImageChops.lighter(cm["iron"], cm["wheel"]), IRONC,
        shade(st, ImageChops.lighter(cm["iron"], cm["wheel"]), base=118, bev=1.0, bev_k=1.3, light=LIGHT),
        outline=0.4, shadow=(1, 1, 1.2, 0.6))
    put(st, bar["barrel"], TIMBER, shade(st, bar["barrel"], base=112, bev=1.2, bev_k=1.0, light=LIGHT,
                                         terms=[(wood_v, 0.5)]), outline=0.4, shadow=(1, 1, 1.2, 0.6))
    put(st, bar["hoops"], IRONC, shade(st, bar["hoops"], base=110, bev=0.4, bev_k=1.2))
    put(st, bar["lid"], TIMBER, shade(st, bar["lid"], base=140, bev=0.4))
    put(st, bar["body"], TIMBER, shade(st, bar["body"], base=118, bev=0.5, bev_k=1.2, light=LIGHT,
                                       terms=[(wood_v, 0.5)]), outline=0.4, shadow=(1, 1, 1.2, 0.6))
    put(st, bar["frame"], TIMBER, shade(st, bar["frame"], base=128, bev=0.4, bev_k=1.2, light=LIGHT))
    st.img.alpha_composite(tinted(bar["gaps"], (5, 4, 3), 0.7))
    put(st, mast["wood"], HULL, shade(st, mast["wood"], base=112, bev=0.6, bev_k=1.2, light=LIGHT,
                                      terms=[(wood_v, 0.5)]), outline=0.4)
    put(st, mast["sail"], SAIL_RED, shade(st, mast["sail"], base=104, bev=1.2, bev_k=1.0, light=LIGHT,
                                          terms=[(st.noise(40, 12, sx(118), 2, 1.0), 0.6), st.grain(sx(119), 12)]),
        outline=0.3, outline_col=(10, 2, 2), outline_a=0.7)
    st.img.alpha_composite(tinted(mast["rope"], (30, 24, 16), 0.8))

    # The Bloodscalp shrine, its pillars, and Mosh'Ogg skulls on spikes.
    sm = {k: st.m() for k in ("stone", "stone2", "ledge", "stair", "lines", "head", "brow", "dark", "tusk")}
    stepped_shrine(st, sm, rnd, 900, BASE)
    for (x, h, r) in ((972, 30, 4.4), (988, 24, 3.8)):
        st.line(sm["dark"], [(x, BASE + 1), (x + 0.4, BASE - h)], 0.9)
        st.ellipse(sm["tusk"], x + 0.4, BASE - h - r * 0.8, r, r * 1.1)
        st.rect(sm["tusk"], x - r * 0.6, BASE - h, x + r * 0.9, BASE - h + r * 0.5)
    ruin = ImageChops.lighter(ImageChops.lighter(sm["stone"], sm["stair"]), sm["head"])
    put(st, ruin, STONE, shade(st, ruin, base=106, bev=1.0, bev_k=1.2, light=LIGHT, top=10, bottom=-14,
                               y0=BASE - 50, y1=BASE, terms=[(stone_n, 0.6), (st.noise(60, 8, sx(120), 2, 1.0), 0.4),
                                                             st.grain(sx(121), 10)]),
        outline=0.4, outline_col=(3, 4, 3), outline_a=0.7, shadow=(2, 1, 2.5, 0.6))
    put(st, ImageChops.lighter(sm["ledge"], sm["stone2"]), STONE,
        shade(st, ImageChops.lighter(sm["ledge"], sm["stone2"]), base=126, bev=0.6, bev_k=1.2, light=LIGHT),
        outline=0.3)
    put(st, sm["brow"], STONE, shade(st, sm["brow"], base=136, bev=0.5, bev_k=1.2, light=LIGHT))
    st.img.alpha_composite(tinted(mul(sm["lines"], ruin), (6, 7, 5), 0.6))
    st.img.alpha_composite(tinted(sm["dark"], (5, 4, 3), 0.92))
    put(st, sm["tusk"], BONE, shade(st, sm["tusk"], base=124, bev=0.8, bev_k=1.2, light=LIGHT), outline=0.3)
    skulls = st.m()
    for (x, h, r) in ((972, 30, 4.4), (988, 24, 3.8)):
        st.ellipse(skulls, x - r * 0.3, BASE - h - r * 0.8, r * 0.28, r * 0.3)
        st.ellipse(skulls, x + r * 0.5, BASE - h - r * 0.8, r * 0.28, r * 0.3)
    st.img.alpha_composite(tinted(skulls, (4, 3, 2), 0.9))
    rmoss = mul(ImageChops.lighter(ruin, sm["ledge"]),
                st.noise(120, 20, sx(122), 2, 1.0).point(lambda v: int(clamp((v - 124) * 4, 0, 255))))
    st.img.alpha_composite(tinted(rmoss, (24, 44, 20), 0.6))
    # Roots creeping over the shrine.
    roots = st.m()
    rr = random.Random(sx(123))
    for (x0, y0, d) in ((862, BASE - 26, 1), (936, BASE - 18, -1), (880, BASE - 10, 1)):
        x, y = x0, y0
        pts = [(x, y)]
        for k in range(10):
            x += d * rr.uniform(1.5, 3.0)
            y += rr.uniform(0.5, 2.2)
            pts.append((x, y))
        st.line(roots, pts, 1.0)
    put(st, roots, BARK, shade(st, roots, base=120, bev=0.5, bev_k=1.2, light=LIGHT), outline=0.3)

    # Undergrowth: ferns and broad leaves along the strip, low across the arena's window.
    lv, lvh = st.m(), st.m()
    for x in (34, 74, 104, 150, 196, 236, 280, 322, 360, 410, 448, 556, 590, 800, 830, 866, 940, 1000):
        size = 9 if 60 < x < 340 else rnd.uniform(11, 16)
        broad_leaves(st, lv, lvh, rnd, x + rnd.uniform(-3, 3), BASE + 1, size, n=rnd.randint(3, 6))
    fr = tufts(st, st.m(), rnd, 300, 0, W, GROUND_Y + 1, GROUND_Y + 5, 2.5, 6, blades=(3, 5), width=0.55, clear=3)
    put(st, lv, LEAF, shade(st, lv, base=114, bev=0.8, bev_k=1.2, light=LIGHT,
                            terms=[(bevel(blur(lvh, P(0.4)), P(0.6), 1.3, light=LIGHT), 0.7), st.grain(sx(124), 12)]),
        outline=0.4, outline_col=(2, 4, 2), outline_a=0.7)
    put(st, fr, MOSS, shade(st, fr, base=114, bev=0, terms=[(gn, 0.6), st.grain(sx(125), 16)]))

    # The crowns, palm fronds and vines over everything.
    nt = st.noise(300, 50, sx(126), octaves=2, amp=1.0)
    put(st, leaf, CANOPY, shade(st, leaf, base=110, bev=3.0, bev_k=0.9, light=LIGHT, top=8, bottom=-16, y0=-10, y1=40,
                                terms=[(bevel(blur(lh, P(0.6)), P(1.0), 1.5, light=LIGHT), 0.9),
                                       (bevel(nt, P(0.5), 1.2, light=LIGHT), 0.6), (nt, 0.4), st.grain(sx(127), 10)]),
        outline=0.5, outline_col=(1, 3, 2), outline_a=0.7, shadow=(2, 3, 3, 0.5))
    put(st, pfr, LEAF, shade(st, pfr, base=116, bev=0.6, bev_k=1.2, light=LIGHT, terms=[st.grain(sx(128), 12)]),
        outline=0.3, outline_col=(1, 3, 2), outline_a=0.6)
    put(st, nuts, PALM, shade(st, nuts, base=100, bev=0.4, bev_k=1.2, light=LIGHT))
    vines = st.m()
    hanging_vines(st, vines, random.Random(sx(129)), 6, 70, 12, 10, 20, 60)
    hanging_vines(st, vines, random.Random(sx(130)), 776, 838, 10, 8, 18, 56)
    liana(st, vines, (806, 18), (842 + 12, BASE - 46), 12, 0.6)
    put(st, vines, VINE, shade(st, vines, base=120, bev=0.3, bev_k=1.0, light=LIGHT, terms=[st.grain(sx(131), 12)]))

    # Contact shadows.
    solid = ImageChops.lighter(ImageChops.lighter(bark, bm["stone"]), ImageChops.lighter(ruin, tm["canvas"]))
    solid = ImageChops.lighter(solid, ImageChops.lighter(wm["logs"], ptr))
    foot = mul(solid, profile_v(st.size, P(BASE - 8), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.8), (0, 0, 0)))

    # Light: a teal dusk ambient, the haze's warm key from above, the fires' and lantern's pools.
    pools = []
    for (fx, fy) in fires:
        pools.append((radial(st, fx, fy + 6, 30, 30, 16), TORCH, 0.8))
        pools.append((radial(st, fx, fy + 2, 12, 9, 6), TORCH, 0.6))
    lx, ly = LANTERN
    pools.append((radial(st, lx, ly + 6, 22, 26, 12), TORCH, 0.6))
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (1 - u) ** 0.8)
    lt = light_rgb(st, (76, 98, 96), pools + [(key, (70, 52, 36), 0.6)])
    st.img = light_mult(st.img, lt)
    haze_rim(st, ImageChops.lighter(ImageChops.lighter(leaf, pfr), ImageChops.lighter(ruin, wm["thatch"])), 0.2)
    # Fires in the braziers, the lantern's glass.
    fl_ = st.m()
    for (fx, fy) in fires:
        frn = random.Random(sx(132) + int(fx))
        for _ in range(8):
            x = fx + frn.uniform(-6, 6)
            h = frn.uniform(4, 10) * (1 - abs(x - fx) / 9)
            st.poly(fl_, [(x - 1.8, fy + 1.5), (x + 1.8, fy + 1.5), (x + frn.uniform(-1.2, 1.2), fy - h)])
    st.img.alpha_composite(tinted(blur(fl_, P(0.3)), (240, 100, 30), 0.9))
    st.img.alpha_composite(tinted(blur(mul(fl_, profile_v(st.size, P(BASE - 38), P(BASE - 30), lambda u: 255 * u)),
                                       P(0.5)), FLAME, 0.85))
    st.img.alpha_composite(material(wm["glass"], [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 206, 120)),
                                                  (255, (255, 238, 196))],
                                    shade(st, wm["glass"], base=196, bev=0.8, bev_k=0.8)))
    a = st.img.getchannel("A")
    for (fx, fy) in list(fires) + [LANTERN]:
        st.img.alpha_composite(tinted(radial(st, fx, fy - 3, 10, 9, 7), TORCH, 0.14))
        st.img = add_light(st.img, mul(radial(st, fx, fy, 18, 14, 9), a), TORCH, 0.18)
    sparks = st.m()
    sr = random.Random(sx(133))
    for (fx, fy) in fires:
        for _ in range(7):
            st.ellipse(sparks, fx + sr.uniform(-4, 8), fy - sr.uniform(8, 24), 0.35, 0.35)
    st.img.alpha_composite(tinted(sparks, (255, 170, 80), 0.7))
    # Mist low over the jungle floor.
    st.img.alpha_composite(tinted(wisps(st, sx(134), GROUND_Y - 18, GROUND_Y + 4, cells=5, k=2.2, cut=116), MIST,
                                  0.2))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Stranglethorn: floor

ROAD_TOP = 25.5         # the path's back edge (stage 113.5)
ROAD_BOT = 54.5         # its front edge (stage 142.5)
LITTER = [(0, (10, 6, 3)), (70, (34, 22, 12)), (128, (62, 42, 22)), (190, (92, 66, 36)), (255, (130, 100, 62))]


def blades(st, m, rnd, n, y0, y1, l0, l1, w=0.55, clear=3):
    """Grass and sedge blades rooted between rows y0..y1, longer toward the front, none rooted on the seam."""
    for _ in range(n):
        bx = rnd.uniform(clear, st.W - clear)
        by = rnd.uniform(y0, y1)
        ln = rnd.uniform(l0, l1) * (0.7 + 0.6 * (by - y0) / max(1, y1 - y0))
        a = rnd.uniform(-0.6, 0.6)
        st.line(m, [(bx, by), (bx + ln * math.sin(a) * 0.5, by - ln * 0.55),
                    (bx + ln * math.sin(a), by - ln * math.cos(a))], w)


def fern(st, m, rnd, x, y, size, n=6):
    """A fern clump: arched fronds from one root, leaflets down both sides."""
    for _ in range(n):
        a = rnd.uniform(-1.3, 1.3)
        ln = size * rnd.uniform(0.7, 1.05)
        pts = []
        for k in range(7):
            u = k / 6
            pts.append((x + math.sin(a) * ln * u, y - math.cos(a) * ln * u * 0.75 + ln * 0.45 * u * u * abs(a)))
        st.line(m, pts, 0.8)
        for k in range(1, 6):
            (px, py), (qx, qy) = pts[k], pts[k + 1]
            l2 = ln * 0.24 * (1 - k / 7)
            dx, dy = qx - px, qy - py
            d = math.hypot(dx, dy) or 1
            nx, ny = -dy / d, dx / d
            for sgn in (-1, 1):
                st.line(m, [(px, py), (px + (nx * sgn + dx / d * 0.6) * l2, py + (ny * sgn + dy / d * 0.6) * l2)],
                        0.65)


def root(st, m, rnd, x, y, length, w, ang, flat=0.5):
    """A root snaking out across the ground, tapering."""
    pts = [(x, y)]
    for _ in range(int(length / 3)):
        ang += rnd.uniform(-0.3, 0.3)
        x += math.cos(ang) * 3
        y += math.sin(ang) * 3 * flat
        pts.append((x, y))
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        st.line(m, [a, b], max(0.6, w * (1 - 0.8 * i / len(pts))))


def floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    # The opaque ground: dark jungle moss from row 22 down.
    g = st.rect(st.m(), -2, FLOOR_LIP - 1.5, W + 2, 132)
    gn = st.noise(40, 8, sx(201), octaves=3, amp=0.9)
    gv = streaks(st, sx(202), vertical=True, density=3.0)
    put(st, g, MOSS, shade(st, g, base=106, bev=0, top=10, bottom=-22, y0=FLOOR_LIP, y1=128,
                           terms=[(gn, 0.8), (gv, 0.3), st.grain(sx(203), 12)]), shadow=(0, -2, 3, 0.6))

    # The path: dark mud, ragged mossy edges, puddles, fallen leaves, roots and mossy stones.
    back = wavy(W, ROAD_TOP, [(1.2, 3, 0.2), (0.6, 7, 1.3), (0.3, 19, 2.0)], step=3)
    front = wavy(W, ROAD_BOT, [(1.5, 2, 2.2), (0.7, 6, 0.6), (0.3, 17, 1.4)], step=3)
    road = blur(st.poly(st.m(), back + front[::-1]), P(0.7))
    dn = st.noise(60, 10, sx(204), octaves=3, amp=0.9)
    pits = pebbles(st, sx(205), 220, ROAD_TOP, ROAD_BOT, 0.4, 1.0)
    put(st, road, MUD, shade(st, road, base=118, bev=1.2, bev_k=0.8, light=LIGHT, top=10, bottom=-8, y0=ROAD_TOP,
                             y1=ROAD_BOT, terms=[(dn, 0.8), st.grain(sx(206), 10),
                                                 (bevel(pits, P(0.6), 1.2, light=LIGHT), 0.6),
                                                 (streaks(st, sx(207), False, 3.0), 0.4)]))
    wet = mul(road, st.noise(16, 4, sx(208), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 124) * 4, 0, 200))))
    st.img.alpha_composite(tinted(blur(wet, P(1)), (6, 8, 6), 0.5))
    # Puddles, a teal sky sheen on their far edges.
    pud = st.m()
    for (px, py, rx, ry) in ((70, 46, 15, 2.4), (214, 40, 10, 2.0), (330, 48, 18, 2.6), (452, 42, 9, 1.8)):
        st.ellipse(pud, px, py, rx, ry)
    pud = blur(pud, P(0.5))
    st.img.alpha_composite(tinted(pud, (8, 16, 16), 0.85))
    st.img = add_light(st.img, mul(pud, profile_v(st.size, P(37), P(51), lambda u: 255 * (1 - u))), (40, 62, 58), 0.7)
    st.img = add_light(st.img, mul(blur(sub(pud, offset(pud, 0, P(0.8))), P(0.3)), pud), (120, 100, 70), 0.5)
    st.img.alpha_composite(tinted(blur(sub(offset(pud, 0, P(0.9)), pud), P(0.4)), (60, 52, 36), 0.3))
    # Mossy stones half sunk, the biggest along the feet line.
    stn = st.m()
    rocks(st, stn, random.Random(sx(209)), 34, 0, W, 30, 50, 1.2, 3.0, clear=3, flat_k=(0.5, 0.75))
    st.img.alpha_composite(tinted(scale_l(blur(offset(stn, P(0.3), P(0.6)), P(0.6)), 0.8), (2, 3, 2)))
    put(st, stn, STONE, shade(st, stn, base=110, bev=1.0, bev_k=1.2, light=LIGHT,
                              terms=[st.grain(sx(210), 14), (st.noise(200, 12, sx(211), octaves=1, amp=1.0), 0.5)]))
    smoss = mul(stn, st.noise(120, 14, sx(212), 2, 1.0).point(lambda v: int(clamp((v - 124) * 5, 0, 255))))
    st.img.alpha_composite(tinted(smoss, (26, 48, 22), 0.7))
    # Roots across the path, worn pale on top.
    rm = st.m()
    rr = random.Random(sx(213))
    for (x, y, ln, w, ang) in ((40, ROAD_TOP - 1, 34, 2.6, 0.9), (170, ROAD_BOT + 1, 30, 2.2, -0.8),
                               (262, ROAD_TOP - 1, 44, 2.8, 0.7), (400, ROAD_BOT, 26, 2.0, -2.2),
                               (470, ROAD_TOP, 22, 1.8, 2.3)):
        root(st, rm, rr, x, y, ln, w * 1.4, ang, flat=0.75)
        root(st, rm, rr, x + 3, y + 1, ln * 0.5, w * 0.8, ang - 0.7, flat=0.6)
    st.img.alpha_composite(tinted(scale_l(blur(offset(rm, P(0.5), P(1.0)), P(0.9)), 0.9), (2, 2, 1)))
    put(st, rm, BARK, shade(st, rm, base=160, bev=0.7, bev_k=1.0, light=LIGHT,
                            terms=[(streaks(st, sx(214), False, 3.0), 0.6), st.grain(sx(215), 10)]),
        outline=0.4, outline_col=(3, 3, 2), outline_a=0.7)
    # Fallen leaves on the mud: long tapering jungle leaves, brown and green.
    lf, lfh = st.m(), st.m()
    lr = random.Random(sx(216))
    for _ in range(140):
        x, y = lr.uniform(3, W - 3), lr.uniform(ROAD_TOP - 1, 126)
        s = 1 + (y - 30) / 90
        a = lr.uniform(-0.8, 0.8)
        L = lr.uniform(2.4, 4.0) * s
        pts = rot([(x - L, y), (x - L * 0.3, y - L * 0.32), (x + L * 0.6, y - L * 0.2), (x + L, y),
                   (x + L * 0.4, y + L * 0.3), (x - L * 0.4, y + L * 0.28)], x, y, a)
        st.poly(lf, pts)
        st.poly(lfh, pts, fill=lr.randint(60, 255))
    put(st, lf, LITTER, shade(st, lf, base=118, bev=0.4, bev_k=1.0, light=LIGHT,
                              terms=[(lfh, 0.6), st.grain(sx(217), 14)]),
        outline=0.2, outline_col=(3, 2, 1), outline_a=0.5)

    # Grass and ferns: the back verge (tips over the transparent rows), the front verge, the undergrowth in front.
    bl = st.m()
    blades(st, bl, rnd, 1000, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6)
    blades(st, bl, rnd, 600, ROAD_BOT - 1, ROAD_BOT + 5, 3, 6.5, 0.6)
    blades(st, bl, rnd, 260, ROAD_BOT + 6, 128, 4, 8, 0.7)
    fm = st.m()
    for (x, y, sz) in ((56, FLOOR_LIP + 2, 9), (160, FLOOR_LIP + 1.5, 7), (300, FLOOR_LIP + 2, 10),
                       (440, FLOOR_LIP + 1.5, 8), (120, ROAD_BOT + 9, 14), (250, ROAD_BOT + 12, 16),
                       (398, ROAD_BOT + 10, 14), (24, 100, 20), (190, 110, 22), (340, 104, 20), (480, 116, 22)):
        fern(st, fm, rnd, x, y, sz, n=rnd.randint(5, 8))
    put(st, bl, MOSS, shade(st, bl, base=120, bev=0.4, bev_k=1.0, top=18, bottom=-20, y0=FLOOR_LIP - 6, y1=128,
                            terms=[(gn, 0.7), st.grain(sx(218), 16)]))
    put(st, fm, LEAF, shade(st, fm, base=140, bev=0.4, bev_k=1.0, top=14, bottom=-14, y0=FLOOR_LIP - 10, y1=128,
                            terms=[st.grain(sx(219), 14)]), outline=0.3, outline_col=(1, 4, 2), outline_a=0.5)
    # The front band: big broad leaves and roots, all dim.
    big, bh = st.m(), st.m()
    br = random.Random(sx(220))
    for (x, y, size) in ((90, 92, 22), (230, 100, 26), (370, 90, 22), (470, 104, 24), (20, 120, 26), (300, 124, 28)):
        broad_leaves(st, big, bh, br, x, y, size, n=br.randint(4, 6))
    fr = st.m()
    for (x, y, ln, w, ang) in ((140, 74, 46, 5.4, 0.12), (330, 82, 50, 6.0, -0.1)):
        root(st, fr, rr, x, y, ln, w, ang)
        root(st, fr, rr, x + ln * 0.3, y + 1, ln * 0.4, w * 0.5, ang + 0.9)
    put(st, fr, BARK, shade(st, fr, base=170, bev=0.8, bev_k=1.0, light=LIGHT,
                            terms=[(streaks(st, sx(221), False, 3.0), 0.6)]),
        outline=0.4, outline_col=(2, 2, 2), outline_a=0.7, shadow=(0.8, 1.2, 1.4, 0.7))
    put(st, big, LEAF, shade(st, big, base=118, bev=1.0, bev_k=1.2, light=LIGHT,
                             terms=[(bevel(blur(bh, P(0.4)), P(0.8), 1.3, light=LIGHT), 0.7), st.grain(sx(222), 12)]),
        outline=0.4, outline_col=(1, 3, 2), outline_a=0.7, shadow=(1, 1.5, 2, 0.6))
    veins = mul(st.noise(int(W / 1.5), 6, sx(223), 1, 1.0).point(lambda v: 255 if v > 150 else 0), big)
    st.img.alpha_composite(tinted(veins, (6, 14, 8), 0.3))

    # Light: a teal dusk ambient with a warm key on the path, the front falling into shadow for the intents.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (72, 94, 92), [(key, (110, 92, 70), 0.9)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    mist = mul(wisps(st, sx(224), FLOOR_LIP - 2, ROAD_TOP + 10, cells=4, k=2.0, cut=114), A)
    st.img.alpha_composite(tinted(mist, MIST, 0.22))
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, A), (2, 4, 4), 0.55))
    return st.finish(transparent=True)


JOBS = [
    ("stranglethorn_far", far),
    ("stranglethorn_mid", mid),
    ("stranglethorn_floor", floor),
]
