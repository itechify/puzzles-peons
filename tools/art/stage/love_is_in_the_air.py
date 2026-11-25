"""Love is in the Air (#94): Apothecary Hummel's crew at dusk in a gothic laboratory courtyard. A plum dusk sky over
pointed roofs and a stone wall with round rose windows; below it shelves and a long table of rose and magenta glass
flasks (a heart-shaped love potion at the centre), a copper still, heart garlands with pink ribbons, hanging lanterns in
rose light, a wrought-iron lamp, a bubbling cauldron with a hint of green chemical glow, and petals drifting down.

Layer                 Contents
love_is_in_the_air_far    opaque: plum-to-rose dusk, a crescent moon, gothic roofs, the courtyard's stone wall with
                          round windows and arched lit windows, rose briars climbing it.
love_is_in_the_air_mid    transparent: the flask shelves (x 20..180) and the long table with the heart flask and the
                          copper still (x 196..400) are the landmark, then a barrel of roses and a street lamp, the
                          green cauldron, a second apparatus table, an urn; heart garlands, lanterns, petals.
love_is_in_the_air_floor  transparent lip, then plum flagstones with mortar, a darker front band, petals and a green
                          spill away from the feet line.
"""

import math
import random

from PIL import ImageChops

from stage.elwynn import rim, vstrip_rgb
from stage.kit import (COPPER, IRON, P, Strip, blur, grow, ground_mask, mul, pebbles, profile_v, put, radial, shade,
                       tinted, to_strip, voronoi_rock)

SEED = 7410
FLOOR_GROUND = SEED + 42

STONE = [(0, (8, 5, 12)), (60, (26, 17, 32)), (128, (54, 38, 60)), (190, (88, 64, 92)), (255, (146, 116, 142))]
FLAG = [(0, (8, 5, 11)), (60, (28, 19, 32)), (128, (58, 42, 62)), (190, (94, 70, 96)), (255, (150, 122, 146))]
TIMBER = [(0, (10, 5, 8)), (60, (34, 18, 20)), (128, (80, 48, 42)), (190, (124, 82, 66)), (255, (192, 142, 112))]
CLOTH = [(0, (22, 4, 20)), (60, (74, 14, 52)), (128, (140, 32, 88)), (190, (190, 64, 120)), (255, (240, 140, 176))]
BRIAR = [(0, (4, 8, 6)), (80, (12, 24, 16)), (128, (24, 46, 28)), (200, (48, 80, 44)), (255, (90, 124, 70))]
LIQ = {
    "rose": [(0, (60, 8, 32)), (128, (190, 54, 98)), (200, (236, 110, 144)), (255, (255, 190, 200))],
    "magenta": [(0, (50, 5, 46)), (128, (150, 30, 128)), (200, (210, 76, 186)), (255, (244, 180, 232))],
    "green": [(0, (6, 34, 18)), (128, (48, 170, 94)), (200, (120, 230, 150)), (255, (210, 250, 220))],
    "amber": [(0, (60, 26, 4)), (128, (200, 128, 34)), (200, (240, 178, 86)), (255, (255, 226, 170))],
}
GLOWC = {"rose": (255, 90, 140), "magenta": (230, 60, 190), "green": (80, 255, 130), "amber": (255, 170, 80)}
ROSE = (255, 110, 150)
LAMPC = (255, 176, 90)


def heart_pts(cx, cy, s, n=28):
    """A heart outline of half-width s."""
    pts = []
    for k in range(n):
        t = k * 2 * math.pi / n
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * s / 16, cy - y * s / 16))
    return pts


def heart(st, m, cx, cy, s):
    st.poly(m, heart_pts(cx, cy, s))


def wall_blocks(st, rnd, y0, y1, course, wmin, wmax):
    """Courses of stone blocks across the tile whose joints wrap. Returns (blocks mask, tone map around 128)."""
    blocks = st.m()
    tone = st.m(128)
    y = y0
    row = 0
    while y < y1:
        n = max(2, int(st.W / ((wmin + wmax) / 2)))
        ws = [rnd.uniform(wmin, wmax) for _ in range(n)]
        k = st.W / sum(ws)
        x = -ws[0] * k * rnd.uniform(0.25, 0.75)
        for w in ws:
            w *= k
            st.rect(blocks, x + 0.5, y + 0.5, x + w - 0.5, y + course - 0.5)
            st.rect(tone, x + 0.5, y + 0.5, x + w - 0.5, y + course - 0.5, fill=int(rnd.uniform(106, 152)))
            x += w
        y += course
        row += 1
    return blocks, tone


# ---------------------------------------------------------------- far

def gothic_roof(st, body, x, base, w, h, spire):
    st.rect(body, x - w / 2, base - h, x + w / 2, base + 4)
    st.poly(body, [(x - w / 2 - 3, base - h + 1), (x, base - h - w * 0.8), (x + w / 2 + 3, base - h + 1)])
    if spire:
        st.rect(body, x - 1.2, base - h - w * 0.8 - 12, x + 1.2, base - h - w * 0.8 + 2)


def far():
    st = Strip(1024, 128)
    st.img = vstrip_rgb(st, [(0, (14, 7, 30)), (42, (36, 17, 54)), (72, (66, 32, 62)), (92, (82, 40, 66)),
                             (128, (36, 20, 40))]).convert("RGBA")
    rnd = random.Random(SEED)
    stars = st.m()
    for _ in range(70):
        x, y = rnd.uniform(4, st.W - 4), rnd.uniform(2, 52)
        r = rnd.uniform(0.3, 0.7)
        st.ellipse(stars, x, y, r, r, fill=rnd.randint(70, 200))
    st.img.alpha_composite(tinted(stars, (255, 226, 240), 0.7))
    clouds = mul(st.noise(10, 22, SEED + 1, amp=1.4), profile_v(st.size, P(14), P(80), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(clouds, (160, 66, 110), 0.3))
    # A crescent moon: a disc with a bite out of it.
    st.img.alpha_composite(tinted(radial(st, 118, 24, 30, 26, 14), (200, 120, 170), 0.3))
    moon = st.ellipse(st.m(), 118, 24, 10, 10)
    bite = st.ellipse(st.m(), 123, 21, 9, 9)
    st.img.alpha_composite(tinted(ImageChops.subtract(moon, bite), (255, 232, 226), 0.92))
    # Gothic roofs and chimneys on the skyline, the windows lit rose.
    body, windows = st.m(), st.m()
    for x, base, w, h, sp in [(60, 62, 22, 24, True), (98, 66, 16, 16, False), (410, 60, 24, 30, True), (456, 66, 18, 18, False),
                              (560, 62, 20, 22, False), (606, 58, 24, 30, True), (780, 64, 22, 22, False),
                              (830, 60, 26, 34, True), (930, 66, 18, 18, False), (980, 62, 22, 26, False)]:
        gothic_roof(st, body, x, base, w, h, sp)
        st.rect(windows, x - 1.6, base - h * 0.55, x + 1.6, base - h * 0.55 + 5)
    for x, y in [(36, 60), (276, 56), (700, 58)]:
        st.rect(body, x - 2, y - 14, x + 2, y + 10)
    st.img.alpha_composite(tinted(body, (24, 12, 34)))
    st.img.alpha_composite(tinted(rim(body, 0.8), (190, 90, 130), 0.28))
    st.img.alpha_composite(tinted(blur(windows, P(2)), ROSE, 0.5))
    st.img.alpha_composite(tinted(windows, (255, 170, 190), 0.9))
    # The courtyard wall.
    wtop = 60
    wall = st.m()
    st.rect(wall, -2, wtop, st.W + 2, 130)
    st.img.alpha_composite(tinted(wall, (22, 12, 28)))
    blocks, tone = wall_blocks(st, rnd, wtop + 4, 130, 9, 22, 36)
    sh = shade(st, blocks, base=88, bev=0.9, terms=[tone, st.noise(70, 12, SEED + 3, amp=0.8), st.grain(SEED + 4, 8)])
    put(st, blocks, STONE, sh)
    cap = st.m()
    st.rect(cap, -2, wtop - 1, st.W + 2, wtop + 4)
    put(st, cap, STONE, shade(st, cap, base=136, bev=1.4), shadow=(0, 2, 2, 0.6))
    fade = profile_v(st.size, P(wtop), P(128), lambda u: 255 * (0.22 + 0.5 * u))
    st.img.alpha_composite(tinted(mul(fade, wall), (14, 6, 20), 0.4))
    # Round rose windows (a wheel of spokes) and tall arched ones, glowing from inside.
    glass, frame, ring = st.m(), st.m(), st.m()
    for cx, cy, r in [(446, 74, 13), (690, 88, 13), (906, 80, 12)]:
        st.ellipse(ring, cx, cy, r + 3, r + 3)
        st.ellipse(glass, cx, cy, r, r)
    for cx, cy, r in [(446, 74, 13), (690, 88, 13), (906, 80, 12)]:
        for k in range(8):
            a = k * math.pi / 4
            st.line(frame, [(cx, cy), (cx + math.cos(a) * r, cy + math.sin(a) * r)], 1.0)
        st.ellipse(frame, cx, cy, 2.4, 2.4)
    arch = st.m()
    for cx in (40, 380, 570, 840):
        st.rect(arch, cx - 5, 84, cx + 5, 112)
        st.ellipse(arch, cx, 84, 5, 7)
    st.img.alpha_composite(tinted(grow_m(ring), (10, 5, 14)))
    put(st, ring, STONE, shade(st, ring, base=150, bev=1.6), outline=0.0)
    st.img.alpha_composite(tinted(blur(glass, P(9)), (255, 90, 140), 0.38))
    st.img.alpha_composite(tinted(glass, (212, 66, 120), 0.95))
    st.img.alpha_composite(tinted(mul(glass, radial(st, 446, 74, 11, 11, 6)), (255, 210, 190), 0.5))
    st.img.alpha_composite(tinted(frame, (36, 14, 34), 0.9))
    st.img.alpha_composite(tinted(blur(arch, P(4)), (240, 100, 150), 0.22))
    st.img.alpha_composite(tinted(arch, (150, 52, 100), 0.85))
    arch_bars = st.m()
    for cx in (40, 380, 570, 840):
        st.line(arch_bars, [(cx, 78), (cx, 112)], 0.8)
        st.line(arch_bars, [(cx - 5, 96), (cx + 5, 96)], 0.8)
    st.img.alpha_composite(tinted(arch_bars, (30, 12, 30), 0.85))
    # Rose briars climbing the wall.
    briar = st.m()
    roses = st.m()
    for bx in (160, 470, 760):
        for _ in range(60):
            x = bx + rnd.gauss(0, 22)
            y = rnd.uniform(66, 124)
            r = rnd.uniform(2.0, 4.4)
            st.ellipse(briar, x, y, r * 1.2, r)
        st.line(briar, [(bx, 128), (bx - 6, 100), (bx + 2, 74)], 1.0)
        for _ in range(11):
            st.ellipse(roses, bx + rnd.gauss(0, 18), rnd.uniform(70, 118), 1.6, 1.6)
    put(st, briar, BRIAR, shade(st, briar, base=112, bev=1.4, terms=[st.noise(90, 14, SEED + 5)]))
    st.img.alpha_composite(tinted(mul(roses, briar), (214, 62, 112), 0.95))
    st.img.alpha_composite(tinted(st.rect(st.m(), 0, 0, st.W, 128), (10, 4, 16), 0.44))
    return st.finish(transparent=False)


def grow_m(m):
    return grow(m, 3)


# ---------------------------------------------------------------- glass

def flask_shape(st, m, kind, x, base, h):
    """Draws one flask into mask m; returns the neck's half-width and the body's height (for the liquid and cork)."""
    if kind == "round":
        r = h * 0.30
        st.ellipse(m, x, base - r, r, r)
        st.rect(m, x - r * 0.28, base - h, x + r * 0.28, base - r * 1.5)
        return r * 0.3, 2 * r
    if kind == "cone":
        st.poly(m, [(x - h * 0.34, base), (x + h * 0.34, base), (x + h * 0.1, base - h * 0.62), (x + h * 0.1, base - h),
                    (x - h * 0.1, base - h), (x - h * 0.1, base - h * 0.62)])
        return h * 0.11, h * 0.6
    if kind == "vial":
        st.rect(m, x - h * 0.12, base - h, x + h * 0.12, base - h * 0.12)
        st.ellipse(m, x, base - h * 0.12, h * 0.12, h * 0.12)
        return h * 0.13, h * 0.8
    # "bulb": a long neck on a small round body
    r = h * 0.24
    st.ellipse(m, x, base - r, r, r)
    st.rect(m, x - r * 0.3, base - h, x + r * 0.3, base - r * 1.4)
    return r * 0.34, 2 * r


class Glass:
    """Collects flasks, then paints them: glass body, coloured liquid, glints, bubbles, corks and glow."""

    def __init__(self, st):
        self.st = st
        self.body = st.m()
        self.liq = {k: st.m() for k in LIQ}
        self.hi = st.m()
        self.cork = st.m()
        self.bub = st.m()
        self.glow = {k: st.m() for k in LIQ}

    def add(self, kind, x, base, h, color, fill=0.7, bubbles=0, rnd=None, glow=1.0):
        st = self.st
        tmp = st.m()
        nh, bh = flask_shape(st, tmp, kind, x, base, h)
        self.body = ImageChops.lighter(self.body, tmp)
        lev = st.m()
        st.rect(lev, x - h, base - bh * fill - (h * 0.05 if kind != "cone" else 0), x + h, base + 1)
        self.liq[color] = ImageChops.lighter(self.liq[color], mul(tmp, lev))
        st.ellipse(self.hi, x - h * 0.13, base - h * 0.3, 0.7, h * 0.12)
        st.rect(self.cork, x - nh * 1.1, base - h - 1.6, x + nh * 1.1, base - h + 0.6)
        for _ in range(bubbles):
            st.ellipse(self.bub, x + rnd.uniform(-h * 0.25, h * 0.25), base - bh * fill - rnd.uniform(1, h * 0.55),
                       rnd.uniform(0.5, 1.1), rnd.uniform(0.5, 1.1))
        st.ellipse(self.glow[color], x, base - bh * 0.6, h * 0.9 * glow, h * 0.8 * glow)

    def paint(self):
        st = self.st
        for k, g in self.glow.items():
            st.img.alpha_composite(tinted(blur(g, P(5)), GLOWC[k], 0.22))
        put(st, self.body, [(0, (26, 20, 38)), (128, (84, 78, 112)), (230, (150, 156, 184))],
            shade(st, self.body, base=118, bev=1.3), outline=0.0)
        st.img.putalpha(st.img.getchannel("A"))
        # The glass is see-through: lighten what lies under it only a little by re-tinting.
        for k, m in self.liq.items():
            put(st, m, LIQ[k], shade(st, m, base=128, bev=1.3, terms=[st.noise(60, 8, SEED + 90, amp=0.5)]))
        st.img.alpha_composite(tinted(self.bub, (255, 232, 240), 0.8))
        st.img.alpha_composite(tinted(self.hi, (255, 255, 255), 0.75))
        put(st, self.cork, TIMBER, shade(st, self.cork, base=120, bev=0.6))


def lantern(st, L, x, y, rope_y=None):
    """A hanging rose lantern: chain, cap, glass and a base. L = (frame, glass, chain, flame)."""
    frame, glass, chain, flame = L
    if rope_y is not None:
        st.line(chain, [(x, rope_y), (x, y - 5)], 0.5)
    st.poly(frame, [(x - 4.4, y - 1), (x, y - 5.6), (x + 4.4, y - 1)])
    st.rect(frame, x - 4.4, y + 8.4, x + 4.4, y + 10)
    st.rect(frame, x - 0.6, y + 10, x + 0.6, y + 12)
    st.poly(glass, [(x - 3.6, y - 1), (x + 3.6, y - 1), (x + 4.1, y + 8.6), (x - 4.1, y + 8.6)])
    st.ellipse(flame, x, y + 4.6, 1.5, 2.6)


def lanterns_paint(st, L, glow_color=ROSE, glow=0.4):
    frame, glass, chain, flame = L
    st.img.alpha_composite(tinted(blur(glass, P(7)), glow_color, glow))
    st.img.alpha_composite(tinted(chain, (30, 16, 24), 0.9))
    put(st, frame, IRON, shade(st, frame, base=130, bev=0.8))
    st.img.alpha_composite(tinted(glass, (204, 74, 124), 0.95))
    st.img.alpha_composite(tinted(blur(flame, P(1.4)), (255, 220, 170), 0.7))
    st.img.alpha_composite(tinted(flame, (255, 246, 214), 0.95))


def garland(st, G, x0, x1, y, sag, n, rnd):
    """A rope sagging between two points with hearts, leaves and ribbon bows. G = (rope, hearts: {0,1,2}, leaves, bows)."""
    rope, hearts, leaves, bows = G
    pts = [(x0 + (x1 - x0) * k / 20, y + sag * 4 * (k / 20) * (1 - k / 20)) for k in range(21)]
    st.line(rope, pts, 0.7)
    for k in range(1, n + 1):
        u = k / (n + 1)
        hx = x0 + (x1 - x0) * u
        hy = y + sag * 4 * u * (1 - u)
        st.line(rope, [(hx, hy), (hx, hy + 2.4)], 0.4)
        heart(st, hearts[k % 3], hx, hy + 5.4, rnd.uniform(2.8, 3.8))
        for dx in (-3.6, 3.6):
            st.ellipse(leaves, hx + dx, hy + rnd.uniform(0.5, 1.5), 1.6, 0.8)
    for bx in (x0, x1):
        st.poly(bows, [(bx, y), (bx - 5, y - 3), (bx - 5.5, y + 3)])
        st.poly(bows, [(bx, y), (bx + 5, y - 3), (bx + 5.5, y + 3)])
        st.poly(bows, [(bx - 1.2, y), (bx - 3, y + 11), (bx - 0.6, y + 9.4), (bx + 0.6, y + 12), (bx + 1.4, y)])
        st.ellipse(bows, bx, y, 1.5, 1.5)


def garland_paint(st, G):
    rope, hearts, leaves, bows = G
    st.img.alpha_composite(tinted(rope, (122, 70, 80), 0.9))
    put(st, leaves, BRIAR, shade(st, leaves, base=150, bev=0.5))
    cols = [CLOTH, [(0, (60, 8, 40)), (128, (220, 80, 150)), (255, (255, 210, 230))],
            [(0, (80, 30, 40)), (128, (236, 170, 180)), (255, (255, 244, 240))]]
    for h, c in zip(hearts, cols):
        st.img.alpha_composite(tinted(blur(h, P(3)), (255, 100, 160), 0.18))
        put(st, h, c, shade(st, h, base=140, bev=0.8), outline=0.3, outline_col=(30, 8, 24), outline_a=0.7)
    put(st, bows, CLOTH, shade(st, bows, base=150, bev=0.8))


def post(st, m, x, top, base, w=2.2):
    st.rect(m, x - w, top, x + w, base)
    st.rect(m, x - w - 1.2, top - 2, x + w + 1.2, top + 1)


# ---------------------------------------------------------------- mid

def table(st, T, x0, x1, top, base, cloth=None):
    wood, cl = T
    st.rect(wood, x0, top, x1, top + 4)
    for lx in (x0 + 6, x1 - 6):
        st.poly(wood, [(lx - 2.2, top + 4), (lx + 2.2, top + 4), (lx + 2.6, base), (lx - 2.6, base)])
    st.rect(wood, x0 + 6, base - 7, x1 - 6, base - 5)
    if cloth:
        c0, c1 = cloth
        pts = [(c0, top + 3.5)]
        n = 10
        for k in range(n + 1):
            u = k / n
            pts.append((c0 + (c1 - c0) * u, top + 11 + (3 if k % 2 else 0)))
        pts.append((c1, top + 3.5))
        st.poly(cl, pts)


def shelves(st, S, x0, x1, top, base, boards):
    wood = S
    for sx in (x0, x1):
        st.rect(wood, sx - 2, top, sx + 2, base)
    st.rect(wood, x0 - 3, top - 2, x1 + 3, top + 1.4)
    for by in boards:
        st.rect(wood, x0 - 2.5, by, x1 + 2.5, by + 2.6)


def alembic(st, cop, x, base):
    """A copper still: a boiler on a trivet, a lid and a swan neck that bends down into a catch flask."""
    st.rect(cop, x - 6, base - 2, x + 6, base)
    st.ellipse(cop, x, base - 8, 8, 7)
    st.rect(cop, x - 9, base - 9.4, x + 9, base - 7.6)
    st.rect(cop, x - 4.4, base - 17, x + 4.4, base - 13)
    st.ellipse(cop, x, base - 18, 3.2, 3.2)
    st.line(cop, [(x + 1, base - 19), (x + 8, base - 25), (x + 16, base - 22), (x + 19, base - 15)], 1.3)
    st.poly(cop, [(x + 17, base - 15), (x + 21, base - 15), (x + 20, base - 11), (x + 18, base - 11)])


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 20)
    B = 107
    # The flagstone ledge the props stand on.
    ledge = ground_mask(st, SEED + 21, 105, 2.5)
    put(st, ledge, FLAG, shade(st, ledge, base=96, bev=1.2, terms=[st.noise(60, 8, SEED + 22), st.grain(SEED + 23, 8)]))
    # Glows first, so the props sit in front of them.
    glow_a, glow_r, glow_g = st.m(), st.m(), st.m()
    for x, y, rx, ry in [(100, 80, 70, 34), (300, 82, 90, 28), (470, 70, 28, 34), (780, 78, 80, 26)]:
        st.ellipse(glow_a, x, y, rx, ry)
    for x, y, rx, ry in [(300, 66, 56, 24), (180, 56, 34, 20), (530, 48, 20, 20), (780, 56, 70, 22), (976, 76, 24, 20)]:
        st.ellipse(glow_r, x, y, rx, ry)
    st.ellipse(glow_g, 626, 86, 44, 30)
    st.img.alpha_composite(tinted(blur(glow_a, P(10)), LAMPC, 0.08))
    st.img.alpha_composite(tinted(blur(glow_r, P(9)), (255, 80, 140), 0.1))
    st.img.alpha_composite(tinted(blur(glow_g, P(10)), (70, 255, 130), 0.24))

    wood, cloth, leaves = st.m(), st.m(), st.m()
    cop = st.m()
    gl = Glass(st)
    L = (st.m(), st.m(), st.m(), st.m())
    G1 = (st.m(), [st.m(), st.m(), st.m()], st.m(), st.m())
    G2 = (st.m(), [st.m(), st.m(), st.m()], st.m(), st.m())
    G3 = (st.m(), [st.m(), st.m(), st.m()], st.m(), st.m())

    # --- A: the shelves of flasks and hanging herbs (the landmark's left half)
    shelves(st, wood, 24, 174, 54, B, (66, 80, 94))
    colors = ["rose", "magenta", "green", "rose", "amber", "magenta", "rose", "green"]
    kinds = ["round", "cone", "vial", "bulb", "round", "cone", "vial", "round"]
    for row, by in enumerate((66, 80, 94)):
        x = 34 + rnd.uniform(0, 4)
        i = row * 3
        while x < 162:
            k = kinds[i % 8]
            h = rnd.uniform(11, 14) if row else rnd.uniform(9, 12)
            gl.add(k, x, by, h, colors[(i + row) % 8], fill=rnd.uniform(0.55, 0.85), bubbles=0, rnd=rnd)
            x += rnd.uniform(11, 17)
            i += 1

    # --- B: the long table, its runner, the copper still and the love potion
    table(st, (wood, cloth), 196, 398, 96, B, cloth=(214, 380))
    alembic(st, cop, 226, 96)
    gl.add("vial", 247, 96, 10, "amber", fill=0.5)
    gl.add("cone", 272, 96, 14, "magenta", fill=0.7, bubbles=3, rnd=rnd)
    # the heart-shaped flask: the centre of the scene
    hx, hy = 306, 84
    heart_body, heart_liq, heart_hi = st.m(), st.m(), st.m()
    heart(st, heart_body, hx, hy, 11)
    st.rect(heart_body, hx - 2.2, hy - 17, hx + 2.2, hy - 7)
    lev = st.m()
    st.rect(lev, hx - 20, hy - 6, hx + 20, hy + 20)
    st.img.alpha_composite(tinted(blur(heart_body, P(10)), (255, 70, 130), 0.4))
    put(st, heart_body, [(0, (30, 24, 44)), (128, (110, 96, 130)), (230, (210, 216, 236))],
        shade(st, heart_body, base=120, bev=1.4), outline=0.5, outline_col=(20, 8, 24), outline_a=0.8)
    liq = mul(heart_body, lev)
    put(st, liq, LIQ["rose"], shade(st, liq, base=118, bev=2.0, terms=[st.noise(50, 8, SEED + 92, amp=0.6)]))
    st.ellipse(heart_hi, hx - 5.2, hy - 3.2, 1.2, 3.2)
    st.ellipse(heart_hi, hx + 3.4, hy - 4.6, 0.8, 0.8)
    st.img.alpha_composite(tinted(heart_hi, (255, 255, 255), 0.8))
    for _ in range(5):
        st.ellipse(gl.bub, hx + rnd.uniform(-6, 6), hy + rnd.uniform(-1, 8), 0.8, 0.8)
    st.rect(gl.cork, hx - 2.8, hy - 19, hx + 2.8, hy - 16.4)
    gl.add("bulb", 334, 96, 20, "green", fill=0.5, bubbles=3, rnd=rnd, glow=0.8)
    gl.add("vial", 346, 96, 13, "rose", fill=0.8)
    gl.add("round", 358, 96, 14, "magenta", fill=0.6, bubbles=2, rnd=rnd)
    for k in range(4):
        gl.add("vial", 372 + k * 6, 96, 12, ("rose", "magenta", "amber", "rose")[k], fill=0.75)
    st.rect(wood, 368, 92, 396, 93.6)
    st.rect(wood, 368, 96 - 2.6, 396, 96 - 1.2)

    # --- garland over the table, between two posts, with two hanging lanterns
    post(st, wood, 186, 40, B)
    post(st, wood, 408, 40, B)
    garland(st, G1, 186, 408, 41, 9, 9, rnd)
    lantern(st, L, 252, 63, 46.2)
    lantern(st, L, 352, 63, 46.2)

    # --- C: a barrel of roses, a crate and the wrought-iron street lamp
    barrel = st.m()
    st.poly(barrel, [(441, 86), (463, 86), (465, 97), (463, 108), (441, 108), (439, 97)])
    hoops = st.m()
    for yy in (90, 98, 105):
        st.rect(hoops, 439, yy - 0.8, 465, yy + 0.8)
    put(st, barrel, TIMBER, shade(st, barrel, base=116, bev=1.6, terms=[st.noise(14, 2, SEED + 95)]))
    st.img.alpha_composite(tinted(mul(hoops, barrel), (28, 18, 24), 0.8))
    bush, rosebud = st.m(), st.m()
    for _ in range(30):
        st.ellipse(bush, 452 + rnd.gauss(0, 7), 82 + rnd.gauss(0, 4), rnd.uniform(1.6, 3), rnd.uniform(1.4, 2.6))
    for _ in range(9):
        st.ellipse(rosebud, 452 + rnd.gauss(0, 6), 79 + rnd.gauss(0, 4), rnd.uniform(1.4, 2.4), rnd.uniform(1.4, 2.4))
    put(st, bush, BRIAR, shade(st, bush, base=120, bev=1.0, terms=[st.noise(40, 6, SEED + 96)]))
    put(st, rosebud, CLOTH, shade(st, rosebud, base=136, bev=0.9, terms=[st.noise(60, 6, SEED + 97)]))
    crate = st.m()
    st.rect(crate, 476, 94, 502, B)
    st.rect(wood, 476, 94, 478.4, B)
    st.rect(wood, 499.6, 94, 502, B)
    st.rect(wood, 476, 94, 502, 96.4)
    st.rect(wood, 476, B - 2.4, 502, B)
    put(st, crate, TIMBER, shade(st, crate, base=108, bev=1.2, terms=[st.noise(24, 4, SEED + 98)]))
    gl.add("round", 484, 94, 11, "rose", fill=0.65, bubbles=1, rnd=rnd)
    gl.add("cone", 495, 94, 12, "magenta", fill=0.7)
    # the lamp
    post(st, wood, 528, 52, B, 1.7)
    st.rect(wood, 520, B - 6, 536, B)
    st.line(cop, [(528, 56), (528, 54), (518, 50), (514, 44)], 0.9)
    st.line(cop, [(528, 56), (538, 50), (542, 44)], 0.9)
    lantern(st, L, 528, 42, None)

    # --- D: the green cauldron on its brazier
    cx = 626
    cauldron, legs, fire, soup, ember = st.m(), st.m(), st.m(), st.m(), st.m()
    st.ellipse(cauldron, cx, 94, 19, 13)
    st.rect(cauldron, cx - 22, 80, cx + 22, 83)
    for lx, d in ((cx - 15, -3), (cx, 0), (cx + 15, 3)):
        st.poly(legs, [(lx - 1.4, 98), (lx + 1.4, 98), (lx + d + 1.8, B), (lx + d - 1.8, B)])
    st.ellipse(soup, cx, 82, 19, 3.4)
    for fx in range(-12, 13, 4):
        h = rnd.uniform(5, 10)
        st.poly(fire, [(cx + fx - 2.6, B), (cx + fx + rnd.uniform(-1, 1), B - h), (cx + fx + 2.6, B)])
    st.ellipse(ember, cx, B - 0.5, 15, 2)
    st.img.alpha_composite(tinted(blur(fire, P(3)), (255, 130, 40), 0.5))
    put(st, legs, IRON, shade(st, legs, base=120, bev=0.8))
    put(st, cauldron, IRON, shade(st, cauldron, base=118, bev=2.4, terms=[st.noise(30, 8, SEED + 99)]),
        shadow=(1.5, 1.5, 2, 0.5))
    st.img.alpha_composite(tinted(fire, (255, 170, 60), 0.9))
    st.img.alpha_composite(tinted(blur(fire, P(0.6)), (255, 236, 150), 0.6))
    put(st, soup, LIQ["green"], shade(st, soup, base=140, bev=1.4, terms=[st.noise(34, 3, SEED + 100)]))
    puffs, bubs = st.m(), st.m()
    for _ in range(26):
        t = rnd.random()
        st.ellipse(puffs, cx + math.sin(t * 6) * 6 + rnd.uniform(-4, 4), 82 - t * 34, 2.4 + 3.4 * t, 2 + 2.6 * t)
    for k in range(7):
        st.ellipse(bubs, cx + rnd.uniform(-14, 14), 82 + rnd.uniform(-1, 1), rnd.uniform(0.9, 1.7), rnd.uniform(0.8, 1.4))
    st.img.alpha_composite(tinted(blur(puffs, P(3)), (110, 255, 150), 0.22))
    st.img.alpha_composite(tinted(bubs, (190, 255, 210), 0.85))

    # --- E: a second table, glass apparatus and a heart garland to the right
    table(st, (wood, cloth), 726, 884, 97, B, cloth=(742, 868))
    gl.add("bulb", 750, 97, 22, "magenta", fill=0.6, bubbles=4, rnd=rnd)
    gl.add("round", 790, 97, 15, "rose", fill=0.65, bubbles=2, rnd=rnd)
    gl.add("cone", 818, 97, 14, "amber", fill=0.6, bubbles=1, rnd=rnd)
    gl.add("round", 846, 97, 12, "green", fill=0.5, bubbles=2, rnd=rnd, glow=0.7)
    tube, coil = st.m(), st.m()
    st.line(tube, [(752, 77), (760, 70), (770, 70), (776, 80), (786, 82)], 0.9)
    for k in range(7):
        xx = 794 + k * 3.2
        st.ellipse(coil, xx, 88 + (3 if k % 2 else -3) * 0.6, 3.4, 4.8)
    st.line(tube, [(824, 84), (836, 78), (846, 83)], 0.9)
    st.img.alpha_composite(tinted(tube, (180, 200, 232), 0.65))
    st.img.alpha_composite(tinted(blur(coil, P(0.5)), (220, 190, 232), 0.35))
    ring_c = st.m()
    for k in range(7):
        st.ellipse(ring_c, 794 + k * 3.2, 88 + (3 if k % 2 else -3) * 0.6, 3.4, 4.8)
    post(st, wood, 716, 44, B)
    post(st, wood, 894, 44, B)
    garland(st, G2, 716, 894, 45, 8, 8, rnd)
    lantern(st, L, 770, 66, 51.5)
    lantern(st, L, 840, 66, 51.5)

    # --- F: an urn trailing roses, a stack of crates and a little garland on the far side
    urn = st.m()
    st.poly(urn, [(956, 84), (976, 84), (980, 92), (974, 106), (976, B), (956, B), (958, 106), (952, 92)])
    st.rect(urn, 953, 82, 979, 85)
    put(st, urn, STONE, shade(st, urn, base=132, bev=1.8, terms=[st.noise(14, 4, SEED + 101)]), shadow=(1.5, 1, 2, 0.5))
    bush2, buds2 = st.m(), st.m()
    for _ in range(34):
        st.ellipse(bush2, 966 + rnd.gauss(0, 8), 76 + rnd.gauss(0, 4), rnd.uniform(1.6, 3.2), rnd.uniform(1.4, 2.8))
    for _ in range(10):
        st.ellipse(buds2, 966 + rnd.gauss(0, 7), 74 + rnd.gauss(0, 4), rnd.uniform(1.4, 2.4), rnd.uniform(1.4, 2.4))
    st.line(bush2, [(953, 84), (950, 96), (952, 104)], 1.2)
    put(st, bush2, BRIAR, shade(st, bush2, base=120, bev=1.0, terms=[st.noise(40, 6, SEED + 102)]))
    put(st, buds2, CLOTH, shade(st, buds2, base=146, bev=0.9, terms=[st.noise(60, 6, SEED + 103)]))
    post(st, wood, 922, 52, B, 1.8)
    garland(st, G3, 922, 1000, 53, 6, 5, rnd)
    post(st, wood, 1000, 52, B, 1.8)
    lantern(st, L, 958, 70, 56.2)

    # --- paint the shared parts in order
    put(st, wood, TIMBER, shade(st, wood, base=112, bev=1.4, terms=[st.noise(50, 6, SEED + 94, amp=0.6)]),
        shadow=(1.5, 1.5, 2, 0.5))
    put(st, cloth, CLOTH, shade(st, cloth, base=80, bev=1.4, terms=[st.noise(30, 4, SEED + 93, amp=0.6)]),
        shadow=(0.5, 1.5, 1.5, 0.5))
    trim = st.m()
    for x0, x1 in ((214, 380), (742, 868)):
        st.line(trim, [(x0, 99.5), (x1, 99.5)], 0.7)
        for xx in range(int(x0) + 8, int(x1) - 4, 14):
            heart(st, trim, xx, 103.2, 1.7)
    st.img.alpha_composite(tinted(mul(trim, cloth), (244, 196, 206), 0.8))
    put(st, cop, COPPER, shade(st, cop, base=112, bev=1.4, terms=[st.noise(30, 4, SEED + 91, amp=0.6)]),
        outline=0.35, outline_col=(24, 10, 12))
    put(st, leaves, BRIAR, shade(st, leaves, base=140, bev=0.5))
    garland_paint(st, G1)
    garland_paint(st, G2)
    garland_paint(st, G3)
    gl.paint()
    lanterns_paint(st, L)
    # Petals drifting through the air.
    petals = st.m()
    for _ in range(46):
        x, y = rnd.uniform(0, st.W), rnd.uniform(12, 102)
        a = rnd.uniform(0, math.pi)
        r = rnd.uniform(0.9, 1.5)
        st.poly(petals, [(x - math.cos(a) * r * 1.5, y - math.sin(a) * r), (x, y - r * 0.8),
                         (x + math.cos(a) * r * 1.5, y + math.sin(a) * r), (x, y + r * 0.8)])
    st.img.alpha_composite(tinted(petals, (255, 150, 186), 0.8))
    return st.finish()


# ---------------------------------------------------------------- floor

def floor():
    st = Strip(512, 128)
    rnd = random.Random(SEED + 30)
    ground = ground_mask(st, FLOOR_GROUND, 21, 2)
    st.img.alpha_composite(tinted(ground, (14, 8, 18)))
    # Cobbled flagstones: irregular cells of a Voronoi paving, stretched wide, cracks between them.
    hgt, tone = voronoi_rock(512, 128, 30, SEED + 31, squash=0.5)
    hs = to_strip(st, hgt)
    ts = to_strip(st, tone)
    put(st, ground, FLAG, shade(st, ground, base=96, bev=0.8, top=14, bottom=-66,
                               terms=[(ts, 0.9), (hs, 0.28), st.noise(36, 14, SEED + 32), st.grain(SEED + 33, 9)]))
    # Cracks and wear.
    cracks = st.m()
    for _ in range(14):
        x, y = rnd.uniform(0, st.W), rnd.uniform(30, 120)
        pts = [(x, y)]
        for _ in range(4):
            x += rnd.uniform(-5, 5)
            y += rnd.uniform(1, 5)
            pts.append((x, y))
        st.line(cracks, pts, 0.35)
    st.img.alpha_composite(tinted(mul(cracks, ground), (10, 5, 14), 0.7))
    stones = pebbles(st, SEED + 36, 28, 26, 115, 0.6, 2.0)
    put(st, stones, FLAG, shade(st, stones, base=108, bev=1.0, bottom=-30))
    # A small green spill and glass shards, off to the sides of the feet line.
    spill = st.m()
    st.ellipse(spill, 40, 82, 16, 4.2)
    st.ellipse(spill, 52, 85, 8, 2.6)
    st.img.alpha_composite(tinted(blur(spill, P(5)), (70, 255, 130), 0.22))
    st.img.alpha_composite(tinted(mul(spill, ground), (70, 236, 124), 0.5))
    shards = st.m()
    for k in range(10):
        x, y = 30 + rnd.uniform(-22, 36), 82 + rnd.uniform(-4, 6)
        st.poly(shards, [(x, y - 1.4), (x + 1.6, y + 0.4), (x - 0.4, y + 1.2)])
    st.img.alpha_composite(tinted(shards, (214, 232, 255), 0.75))
    # Petals scattered over the stones, rose and pale, with a heart cut from a few.
    petals = st.m()
    pale = st.m()
    for k in range(120):
        x, y = rnd.uniform(0, st.W), rnd.uniform(24, 124)
        a = rnd.uniform(0, math.pi)
        r = rnd.uniform(0.9, 1.7)
        st.poly(petals if k % 4 else pale, [(x - math.cos(a) * r * 1.5, y - math.sin(a) * r), (x, y - r * 0.8),
                                           (x + math.cos(a) * r * 1.5, y + math.sin(a) * r), (x, y + r * 0.8)])
    keep = profile_v(st.size, P(50), P(110), lambda u: 255 * (1 - u))
    st.img.alpha_composite(tinted(mul(mul(petals, ground), keep), (214, 70, 120), 0.6))
    st.img.alpha_composite(tinted(mul(mul(pale, ground), keep), (244, 190, 200), 0.5))
    front = profile_v(st.size, P(50), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (10, 4, 14), 0.62))
    return st.finish()


JOBS = [("love_is_in_the_air_far", far), ("love_is_in_the_air_mid", mid), ("love_is_in_the_air_floor", floor)]
