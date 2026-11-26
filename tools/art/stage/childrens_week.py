"""Children's Week (#94): the play yard of an orphanage in Stormwind at golden hour. A soft blue sky going to gold over
the distant Keep and its blue banners; a timber-and-brick orphanage with lit windows, shutters and flower boxes
closing the yard; in front a red toy wagon heaped with lettered blocks and a teddy bear, a wind-up tin soldier, a
rocking horse and a kite on its string, then a swing set, a seesaw, a little cart hung with lanterns and a sandbox.
Bunting in primary colours is strung across the whole yard.

Layer                       Contents
childrens_week_far          opaque: golden-hour sky and clouds, the Keep and a cathedral spire far off with blue
                            banners, then three orphanage houses (brick, plaster and timber, brick) with gabled
                            roofs, chimneys, shuttered lit windows and flower boxes.
childrens_week_mid          transparent: the toy wagon (x 100..200), the wind-up soldier, the rocking horse and the
                            kite (x 200..400) are the landmark; then the swing set, seesaw, lantern cart, sandbox,
                            flower tubs and three runs of bunting on posts.
childrens_week_floor        transparent lip, then warm cobbles with a faint chalk hopscotch and confetti kept off
                            the feet line, and a darker front band.
"""

import math
import random

from PIL import Image

from stage.elwynn import rim, vstrip_rgb
from stage.kit import (IRON, P, Strip, blur, light_mult, mul, pebbles, profile_v, put, radial, shade, tinted,
                       to_strip, voronoi_rock)

SEED = 7430
FLOOR_GROUND = SEED + 45
FLOOR_RND = SEED + 36
FAR_SEED = SEED + 100

BRICK = [(0, (26, 9, 8)), (60, (78, 32, 24)), (128, (146, 70, 48)), (190, (188, 104, 72)), (255, (232, 152, 112))]
PLASTER = [(0, (40, 30, 30)), (80, (130, 108, 90)), (128, (190, 164, 128)), (190, (226, 204, 164)), (255, (250, 238, 206))]
TIMBER = [(0, (10, 6, 4)), (60, (34, 20, 12)), (128, (82, 52, 30)), (190, (128, 88, 54)), (255, (186, 142, 96))]
WOODW = [(0, (22, 12, 6)), (60, (74, 44, 22)), (128, (160, 108, 54)), (190, (206, 154, 88)), (255, (244, 210, 150))]
SLATE = [(0, (8, 12, 24)), (60, (28, 38, 62)), (128, (62, 80, 112)), (190, (98, 118, 150)), (255, (160, 178, 204))]
TERRA = [(0, (28, 8, 4)), (60, (88, 32, 18)), (128, (160, 74, 40)), (190, (204, 112, 66)), (255, (240, 164, 112))]
STONEK = [(0, (30, 28, 40)), (80, (110, 104, 122)), (128, (166, 156, 160)), (190, (206, 192, 184)), (255, (244, 232, 218))]
SANDC = [(0, (40, 28, 12)), (80, (122, 92, 50)), (128, (186, 150, 90)), (190, (222, 190, 124)), (255, (250, 232, 176))]
COBBLE = [(0, (14, 9, 8)), (60, (40, 28, 22)), (128, (86, 64, 46)), (190, (126, 98, 70)), (255, (186, 152, 112))]
RED = [(0, (40, 6, 6)), (128, (190, 40, 36)), (200, (230, 86, 66)), (255, (255, 170, 150))]
BLUE = [(0, (8, 16, 50)), (128, (46, 92, 196)), (200, (100, 150, 236)), (255, (190, 216, 255))]
YELLOW = [(0, (60, 44, 4)), (128, (240, 190, 36)), (200, (255, 222, 100)), (255, (255, 246, 190))]
GREENP = [(0, (8, 40, 16)), (128, (52, 160, 76)), (200, (110, 210, 120)), (255, (200, 250, 200))]
CREAM = [(0, (50, 40, 30)), (128, (226, 208, 176)), (255, (255, 250, 236))]
FUR = [(0, (30, 14, 4)), (128, (146, 90, 44)), (200, (196, 134, 78)), (255, (240, 196, 140))]
PRIMS = [RED, BLUE, YELLOW, GREENP, CREAM]
PRIMC = [(214, 60, 48), (60, 110, 214), (246, 200, 50), (64, 176, 90), (240, 228, 204)]
WARM = (255, 190, 100)


def ridge_y(st, ph, y0, amp, x):
    """A ridge line that repeats exactly every tile: a few sines whose periods divide the tile width."""
    return y0 + amp * sum(a * math.sin(2 * math.pi * k * x / st.W + p) for (k, a), p in zip(
        ((3, 0.55), (7, 0.3), (13, 0.15)), ph))


def ridge(st, seed, y0, amp):
    rnd = random.Random(seed)
    ph = [rnd.uniform(0, 2 * math.pi) for _ in range(3)]
    pts = [(x, ridge_y(st, ph, y0, amp, x)) for x in range(0, st.W + 1, 4)]
    pts += [(st.W, 140), (0, 140)]
    return st.poly(st.m(), pts), ph


def rrect(st, m, cx, cy, w, h, ang):
    """A rectangle rotated by ang (radians) about its centre."""
    c, s_ = math.cos(ang), math.sin(ang)
    pts = []
    for dx, dy in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
        pts.append((cx + dx * c - dy * s_, cy + dx * s_ + dy * c))
    st.poly(m, pts)


# ---------------------------------------------------------------- far

def brick_courses(st, rnd, x0, x1, y0, y1):
    """Brick as courses of small bricks on a wall span: returns (bricks mask, tone map). Spans are within one tile."""
    bricks = st.m()
    tone = st.m(128)
    row = 0
    y = y0
    while y < y1:
        x = x0 - (row % 2) * 5
        while x < x1:
            w = rnd.uniform(9, 12)
            xa, xb = max(x, x0), min(x + w, x1)
            if xb - xa > 1.2:
                st.rect(bricks, xa + 0.4, y + 0.4, xb - 0.4, y + 4.6)
                st.rect(tone, xa + 0.4, y + 0.4, xb - 0.4, y + 4.6, fill=int(rnd.uniform(116, 142)))
            x += w
        y += 5
        row += 1
    return bricks, tone


def house(st, rnd, x0, x1, wtop, kind, roof_h, win_cols):
    """One orphanage house on the yard's far side: a wall (brick, plaster with timber frame, or brick again), a gabled
    roof, chimneys, shuttered windows and flower boxes. Returns masks to paint, accumulated in dict D."""
    D = {}
    wall = st.m()
    st.rect(wall, x0, wtop, x1, 130)
    D["wall"] = wall
    mid_x = (x0 + x1) / 2
    roof = st.m()
    st.poly(roof, [(x0 - 5, wtop + 1), (mid_x, wtop - roof_h), (x1 + 5, wtop + 1)])
    D["roof"] = roof
    D["ridge"] = st.m()
    st.line(D["ridge"], [(x0 - 5, wtop + 0.5), (mid_x, wtop - roof_h), (x1 + 5, wtop + 0.5)], 1.2)
    chim = st.m()
    st.rect(chim, x0 + (x1 - x0) * 0.22, wtop - roof_h * 0.6 - 12, x0 + (x1 - x0) * 0.22 + 5, wtop - 2)
    st.rect(chim, x1 - (x1 - x0) * 0.26, wtop - roof_h * 0.55 - 12, x1 - (x1 - x0) * 0.26 + 5, wtop - 2)
    D["chim"] = chim
    wins, shutters, boxes, flowers, panes = st.m(), st.m(), st.m(), st.m(), st.m()
    for r, wy in enumerate((wtop + 7,)):
        for cx in win_cols:
            if r == 1 and kind == "gate":
                continue
            st.rect(wins, cx - 4, wy, cx + 4, wy + 12)
            st.rect(panes, cx - 0.4, wy, cx + 0.4, wy + 12)
            st.rect(panes, cx - 4, wy + 5.6, cx + 4, wy + 6.4)
            st.rect(shutters, cx - 8, wy, cx - 4.4, wy + 12)
            st.rect(shutters, cx + 4.4, wy, cx + 8, wy + 12)
            st.rect(boxes, cx - 6, wy + 12, cx + 6, wy + 15)
            for k in range(5):
                st.ellipse(flowers, cx - 4.4 + k * 2.2, wy + 11.2 - rnd.uniform(0, 1.4), 1.2, 1.2)
    dorm, dwin = st.m(), st.m()
    half = (x1 - x0) / 2 + 5
    for fr in (0.27, 0.73):
        dx = x0 + (x1 - x0) * fr
        ry = wtop + 1 - (roof_h + 1) * (1 - abs(dx - mid_x) / half)
        st.rect(dorm, dx - 6, ry - 6, dx + 6, ry + 4)
        st.poly(dorm, [(dx - 8, ry - 6), (dx, ry - 14), (dx + 8, ry - 6)])
        st.rect(dwin, dx - 3, ry - 4, dx + 3, ry + 2)
    D["dorm"], D["dwin"] = dorm, dwin
    D["wins"], D["shutters"], D["boxes"], D["flowers"], D["panes"] = wins, shutters, boxes, flowers, panes
    if kind == "gate":
        gate = st.m()
        gx = mid_x
        st.rect(gate, gx - 9, 92, gx + 9, 130)
        st.ellipse(gate, gx, 92, 9, 9)
        D["gate"] = gate
    if kind == "plaster":
        beams = st.m()
        n = 8
        for k in range(n + 1):
            bx = x0 + 1.4 + (x1 - x0 - 2.8) * k / n
            st.rect(beams, bx - 1.3, wtop, bx + 1.3, 130)
        for by in (wtop + 1.5, wtop + 24):
            st.rect(beams, x0, by - 1, x1, by + 1)
        for k in range(n):
            xa = x0 + 1.4 + (x1 - x0 - 2.8) * k / n
            xb = x0 + 1.4 + (x1 - x0 - 2.8) * (k + 1) / n
            if k % 2 == 0:
                st.line(beams, [(xa, wtop + 24), (xb, wtop + 2)], 0.9)
            else:
                st.line(beams, [(xa, wtop + 2), (xb, wtop + 24)], 0.9)
        D["beams"] = beams
    return D


def paint_house(st, rnd, D, kind, seed):
    wall = D["wall"]
    if kind == "plaster":
        put(st, wall, PLASTER, shade(st, wall, base=112, bev=0.8, terms=[st.noise(30, 6, seed, amp=0.5), st.grain(seed + 1, 5)]))
        put(st, D["beams"], TIMBER, shade(st, D["beams"], base=104, bev=1.0))
    else:
        x_lo, x_hi = 0, st.W
        bricks, tone = D["bricks"]
        st.img.alpha_composite(tinted(wall, (44, 18, 14)))
        put(st, bricks, BRICK, shade(st, bricks, base=108, bev=0.4,
                                    terms=[tone, st.noise(30, 6, seed + 2, amp=0.4), st.grain(seed + 3, 5)]))
    roofc = SLATE if kind != "gate" else TERRA
    put(st, D["roof"], roofc, shade(st, D["roof"], base=108, bev=1.6, terms=[st.noise(40, 4, seed + 4, amp=0.5)]),
        shadow=(0, 2, 2, 0.5))
    put(st, D["dorm"], roofc, shade(st, D["dorm"], base=112, bev=1.2), shadow=(0, 1.5, 1.5, 0.5))
    st.img.alpha_composite(tinted(blur(D["dwin"], P(2)), WARM, 0.3))
    st.img.alpha_composite(tinted(D["dwin"], (255, 206, 120), 0.92))
    put(st, D["chim"], BRICK, shade(st, D["chim"], base=110, bev=1.2))
    st.img.alpha_composite(tinted(rim(D["roof"], 0.9), (255, 200, 130), 0.28))
    st.img.alpha_composite(tinted(blur(D["wins"], P(2.4)), WARM, 0.34))
    st.img.alpha_composite(tinted(D["wins"], (255, 206, 120), 0.92))
    st.img.alpha_composite(tinted(D["panes"], (60, 36, 24), 0.85))
    put(st, D["shutters"], BLUE, shade(st, D["shutters"], base=94, bev=1.0))
    put(st, D["boxes"], TIMBER, shade(st, D["boxes"], base=110, bev=0.8))
    fl = D["flowers"]
    st.img.alpha_composite(tinted(fl, (230, 90, 110), 0.9))
    if "gate" in D:
        put(st, D["gate"], TIMBER, shade(st, D["gate"], base=96, bev=1.4), shadow=(0, 0, 2, 0.4))
        st.img.alpha_composite(tinted(blur(D["gate"], P(5)), WARM, 0.12))


def far():
    st = Strip(1024, 128)
    st.img = vstrip_rgb(st, [(0, (10, 18, 52)), (40, (20, 32, 74)), (60, (56, 52, 88)), (76, (196, 136, 80)),
                             (92, (120, 84, 64)), (128, (60, 44, 40))]).convert("RGBA")
    rnd = random.Random(FAR_SEED)
    cl = mul(st.noise(9, 18, SEED + 1, amp=1.5), profile_v(st.size, P(10), P(76), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(cl, (246, 190, 140), 0.18))
    cl2 = mul(st.noise(15, 30, SEED + 2, amp=1.4), profile_v(st.size, P(30), P(84), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(cl2, (255, 224, 170), 0.1))
    st.img.alpha_composite(tinted(radial(st, 610, 84, 140, 30, 24), (255, 206, 120), 0.22))
    # The Keep and cathedral far off: pale stone towers in haze with blue banners and lit windows.
    towers, spires, flags, wins = st.m(), st.m(), st.m(), st.m()
    for x, w, h in [(40, 22, 42), (74, 16, 56), (112, 30, 36), (150, 18, 62), (196, 24, 46)]:
        base = 92
        st.rect(towers, x - w / 2, base - h, x + w / 2, base + 4)
        for k in range(int(w / 5)):
            st.rect(towers, x - w / 2 + k * 5, base - h - 2.4, x - w / 2 + k * 5 + 3, base - h)
        st.rect(wins, x - 1, base - h * 0.6, x + 1, base - h * 0.6 + 4)
    st.poly(spires, [(66, 36), (74, 12), (82, 36)])
    st.poly(spires, [(143, 30), (150, 4), (157, 30)])
    st.line(flags, [(74, 12), (74, 3)], 0.4)
    st.poly(flags, [(74, 3), (82, 5), (74, 8)])
    st.line(flags, [(150, 4), (150, -2)], 0.4)
    st.rect(flags, 146, 38, 154, 52)
    st.poly(flags, [(120, 56), (126, 56), (123, 70)])
    st.img.alpha_composite(tinted(towers, (132, 124, 150)))
    st.img.alpha_composite(tinted(spires, (60, 70, 120)))
    st.img.alpha_composite(tinted(rim(towers, 0.8), (255, 206, 140), 0.4))
    st.img.alpha_composite(tinted(flags, (50, 90, 190), 0.95))
    st.img.alpha_composite(tinted(wins, (255, 206, 120), 0.8))
    # More towers across the rest of the skyline, fewer and lower.
    towers2 = st.m()
    for x, w, h in [(330, 18, 34), (362, 24, 26), (420, 16, 40), (530, 28, 30), (700, 20, 38), (760, 30, 28), (880, 16, 36),
                    (940, 26, 30)]:
        st.rect(towers2, x - w / 2, 92 - h, x + w / 2, 96)
        st.poly(towers2, [(x - w / 2 - 1, 92 - h), (x, 92 - h - w * 0.9), (x + w / 2 + 1, 92 - h)])
    st.img.alpha_composite(tinted(towers2, (118, 110, 132), 0.9))
    st.img.alpha_composite(tinted(rim(towers2, 0.8), (255, 206, 140), 0.3))
    haze = mul(st.noise(12, 8, SEED + 9), profile_v(st.size, P(60), P(100), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(haze, (224, 170, 130), 0.24))
    # The orphanage: three houses along the yard's far side, over a dark party wall that fills the alleys.
    st.img.alpha_composite(tinted(st.rect(st.m(), -2, 88, st.W + 2, 130), (36, 20, 18)))
    spec = [(8, 346, 82, "brick", 22, (36, 72, 116, 152, 190, 232, 270, 308)),
            (354, 690, 84, "plaster", 22, (380, 414, 448, 482, 516, 550, 584, 618, 652)),
            (698, 1016, 82, "gate", 22, (722, 758, 794, 856, 892, 928, 964, 1000))]
    bricks_for = {}
    for i, (x0, x1, wtop, kind, rh, cols) in enumerate(spec):
        cols = [c for c in cols if x0 + 12 < c < x1 - 12][::2] if kind != "plaster" else cols[::2]
        cols = [x0 + 28 + k * 56 for k in range(int((x1 - x0 - 30) / 56))]
        D = house(st, rnd, x0, x1, wtop, kind, rh, cols)
        if kind != "plaster":
            D["bricks"] = brick_courses(st, rnd, x0, x1, wtop + 1, 130)
        paint_house(st, rnd, D, kind, SEED + 10 + i * 10)
    # Warm bounce light along the roofs and a sunset glow dimmed over everything.
    dusk = profile_v(st.size, P(50), P(72), lambda u: 255 * (0.3 + 0.45 * u))
    st.img.alpha_composite(tinted(dusk, (14, 10, 24)))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- mid

def prim_set(st):
    return [st.m() for _ in PRIMS]


def paint_prims(st, ms, base=118, bev=1.2, outline=0.3):
    for m, stops in zip(ms, PRIMS):
        put(st, m, stops, shade(st, m, base=base, bev=bev), outline=outline, outline_col=(24, 14, 10), outline_a=0.55)


def wheel(st, rim_m, spokes, hub, cx, cy, r):
    st.ellipse(rim_m, cx, cy, r, r)
    for k in range(6):
        a = k * math.pi / 3 + 0.3
        st.line(spokes, [(cx, cy), (cx + math.cos(a) * (r - 1), cy + math.sin(a) * (r - 1))], 0.7)
    st.ellipse(hub, cx, cy, 1.6, 1.6)


def bunting(st, rope, flags, x0, x1, y, sag, n, k0=0):
    pts = [(x0 + (x1 - x0) * k / 24, y + sag * 4 * (k / 24) * (1 - k / 24)) for k in range(25)]
    st.line(rope, pts, 0.6)
    for i in range(1, n + 1):
        u = i / (n + 1)
        fx = x0 + (x1 - x0) * u
        fy = y + sag * 4 * u * (1 - u)
        st.poly(flags[(i + k0) % 4], [(fx - 3.4, fy), (fx + 3.4, fy), (fx, fy + 8)])


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 20)
    B = 106
    ph = [random.Random(SEED + 21).uniform(0, 6.28) for _ in range(3)]
    ledge = ridge(st, SEED + 21, 105, 2.2)[0]
    put(st, ledge, COBBLE, shade(st, ledge, base=102, bev=1.0, terms=[st.noise(60, 8, SEED + 22), st.grain(SEED + 23, 8)]))
    # Warm pools of evening light under the landmark.
    st.img.alpha_composite(tinted(radial(st, 160, 90, 90, 30, 20), (255, 190, 100), 0.12))
    st.img.alpha_composite(tinted(radial(st, 340, 88, 80, 30, 20), (255, 190, 100), 0.1))

    wood, post_m = st.m(), st.m()
    blocks = prim_set(st)
    marks = st.m()
    toys = prim_set(st)
    # --- block tower at x 60: three lettered blocks, one tilted.
    for cx, cy, w, ang, ci in [(58, B - 6, 12, 0.0, 1), (60, B - 17.6, 11, 0.12, 2), (57, B - 28, 10, -0.15, 0)]:
        rrect(st, blocks[ci], cx, cy, w, w, ang)
        a, b = math.cos(ang), math.sin(ang)
        if ci == 1:
            st.ellipse(marks, cx, cy, 2.4, 2.4)
        elif ci == 2:
            st.poly(marks, [(cx - 2.8, cy + 2.4), (cx + 2.8, cy + 2.4), (cx, cy - 2.8)])
        else:
            st.rect(marks, cx - 0.9, cy - 3, cx + 0.9, cy + 3)
            st.rect(marks, cx - 3, cy - 0.9, cx + 3, cy + 0.9)

    # --- the toy wagon: a red bed with side boards, yellow wheels, a pull handle, blocks and a bear.
    wx = 104
    st.rect(toys[0], wx, B - 15, wx + 46, B - 7)
    st.rect(toys[0], wx - 1, B - 18, wx + 47, B - 15)
    for sx in (wx + 2, wx + 22, wx + 44):
        st.rect(toys[0], sx - 1, B - 22, sx + 1, B - 15)
    st.line(wood, [(wx + 46, B - 11), (wx + 66, B - 4)], 1.1)
    st.rect(wood, wx + 64, B - 6, wx + 70, B - 3)
    wr, ws, wh = st.m(), st.m(), st.m()
    for cx in (wx + 10, wx + 36):
        wheel(st, wr, ws, wh, cx, B - 5.6, 5.6)
    for cx, cy, w, ang, ci in [(wx + 10, B - 24, 9, 0.0, 1), (wx + 20, B - 24.5, 9, 0.1, 2), (wx + 16, B - 33, 9, -0.12, 3)]:
        rrect(st, blocks[ci], cx, cy, w, w, ang)
    st.ellipse(marks, wx + 10, B - 24, 1.8, 1.8)
    st.poly(marks, [(wx + 17.5, B - 22.4), (wx + 22.5, B - 22.4), (wx + 20, B - 27)])
    st.rect(marks, wx + 15.5, B - 35.6, wx + 17, B - 30.4)
    st.rect(marks, wx + 13.5, B - 33.6, wx + 19, B - 32.4)
    # the bear sits at the back of the wagon
    bear = st.m()
    bx, by = wx + 36, B - 22
    st.ellipse(bear, bx, by - 4, 5, 5.6)
    st.ellipse(bear, bx, by - 13, 4, 3.8)
    st.ellipse(bear, bx - 3.2, by - 16, 1.5, 1.5)
    st.ellipse(bear, bx + 3.2, by - 16, 1.5, 1.5)
    st.ellipse(bear, bx - 5.4, by - 6, 1.9, 3.2)
    st.ellipse(bear, bx + 5.4, by - 6, 1.9, 3.2)

    # --- the wind-up tin soldier at x 262 (key on his back).
    sx = 262
    st.rect(toys[1], sx - 4, B - 24, sx + 4, B - 11)
    st.rect(toys[1], sx - 4.6, B - 12, sx - 0.4, B - 1)
    st.rect(toys[1], sx + 0.4, B - 12, sx + 4.6, B - 1)
    st.rect(toys[4], sx - 2, B - 23, sx + 2, B - 12)
    st.line(toys[4], [(sx - 4, B - 23), (sx + 4, B - 12)], 0.7)
    st.line(toys[4], [(sx + 4, B - 23), (sx - 4, B - 12)], 0.7)
    st.ellipse(toys[2], sx, B - 28, 3.4, 3.4)
    st.rect(toys[0], sx - 3, B - 38, sx + 3, B - 31)
    st.rect(toys[2], sx - 4, B - 31, sx + 4, B - 30)
    st.rect(toys[4], sx - 8, B - 22, sx - 4, B - 20.4)
    key = st.m()
    st.line(key, [(sx - 4, B - 18), (sx - 10, B - 18)], 0.7)
    st.ellipse(key, sx - 12, B - 21, 2.4, 2.4)
    st.ellipse(key, sx - 12, B - 15, 2.4, 2.4)

    # --- the rocking horse at x 332.
    hx = 332
    horse, mane, rockers = st.m(), st.m(), st.m()
    st.ellipse(horse, hx, B - 17, 10.5, 5.4)
    st.poly(horse, [(hx + 4, B - 20), (hx + 9, B - 34), (hx + 17, B - 34), (hx + 19, B - 29), (hx + 13, B - 27), (hx + 11, B - 16)])
    st.ellipse(horse, hx + 17, B - 30.4, 5, 3.6)
    st.poly(horse, [(hx + 10.4, B - 34), (hx + 12, B - 39.4), (hx + 14, B - 34)])
    st.poly(mane, [(hx + 5, B - 21), (hx + 8.4, B - 36), (hx + 11, B - 35), (hx + 8, B - 20)])
    for lx, ln in ((-7, -9), (7, 9), (-3.4, -4.6), (3.4, 4.6)):
        st.line(horse, [(hx + lx, B - 14), (hx + ln, B - 5)], 1.9)
    st.line(mane, [(hx - 10, B - 20), (hx - 17, B - 14), (hx - 16, B - 9)], 2.4)
    for k in range(2):
        yy = B - 4.4 + k * 0
        st.line(rockers, [(hx - 16, B - 4), (hx - 8, B - 0.6), (hx, B + 0.4), (hx + 8, B - 0.6), (hx + 16, B - 4)], 1.5)
    st.poly(toys[0], [(hx - 4, B - 22.4), (hx + 4, B - 22.4), (hx + 3, B - 19.4), (hx - 3, B - 19.4)])
    st.ellipse(toys[4], hx + 18.6, B - 31.4, 0.8, 0.8)
    # --- the kite and its string (anchored to a stake at x 406).
    kx, ky = 380, 38
    kite = st.m()
    tail = st.m()
    st.poly(toys[0], [(kx, ky - 12), (kx + 8, ky), (kx, ky)])
    st.poly(toys[1], [(kx, ky - 12), (kx - 8, ky), (kx, ky)])
    st.poly(toys[2], [(kx, ky), (kx + 8, ky), (kx, ky + 16)])
    st.poly(toys[3], [(kx, ky), (kx - 8, ky), (kx, ky + 16)])
    st.line(kite, [(kx, ky - 12), (kx, ky + 16)], 0.5)
    st.line(kite, [(kx - 8, ky), (kx + 8, ky)], 0.5)
    tp = [(kx, ky + 16)]
    for k in range(1, 8):
        tp.append((kx + math.sin(k * 1.1) * 4, ky + 16 + k * 3.6))
    st.line(tail, tp, 0.5)
    for k in range(1, 8, 2):
        px, py = tp[k]
        st.poly(toys[k % 4], [(px - 2.6, py - 1.6), (px + 2.6, py - 1.6), (px, py + 1.6)])
    st.line(tail, [(kx, ky + 16), (394, 74), (398, B - 14)], 0.35)
    st.rect(post_m, 397, B - 14, 399.4, B)

    # --- swing set at x 500..580.
    for fx in (500, 566):
        st.line(wood, [(fx, 46), (fx - 8, B)], 1.6)
        st.line(wood, [(fx, 46), (fx + 8, B)], 1.6)
        st.rect(wood, fx - 4, 80, fx + 4, 81.4)
    st.rect(wood, 496, 44, 570, 47.4)
    ropes = st.m()
    st.line(ropes, [(522, 47), (522, 84)], 0.45)
    st.line(ropes, [(535, 47), (535, 84)], 0.45)
    st.rect(toys[2], 519, 84, 538, 86.4)
    st.line(ropes, [(548, 47), (555, 82)], 0.45)
    st.line(ropes, [(560, 47), (567, 82)], 0.45)
    rrect(st, toys[1], 561, 83.4, 19, 2.4, -0.38)

    # --- seesaw at x 612..700: a plank on a fulcrum, handles and a cushion at each end.
    st.poly(wood, [(654, B), (662, B), (658.5, B - 11)])
    sw = st.m()
    rrect(st, sw, 658, B - 13, 84, 3.2, -0.2)
    st.line(sw, [(620, B - 6), (620, B - 13)], 0.8)
    st.line(sw, [(695, B - 25), (695, B - 31)], 0.8)
    st.ellipse(toys[1], 619, B - 6, 3.2, 1.6)
    st.ellipse(toys[0], 697, B - 24, 3.2, 1.6)

    # --- the lantern cart at x 780..860.
    cx0 = 784
    cart = st.m()
    st.rect(cart, cx0, B - 17, cx0 + 44, B - 8)
    st.line(wood, [(cx0 - 22, B - 3), (cx0, B - 14)], 1.2)
    wr2, ws2, wh2 = st.m(), st.m(), st.m()
    wheel(st, wr2, ws2, wh2, cx0 + 22, B - 8, 8)
    lan_f, lan_g, lan_c = st.m(), st.m(), st.m()
    for lx in (cx0 + 3, cx0 + 22, cx0 + 41):
        st.line(wood, [(lx, B - 17), (lx, B - 42)], 1.0)
        st.line(wood, [(lx, B - 42), (lx + 6, B - 43)], 0.8)
        st.line(lan_c, [(lx + 6, B - 43), (lx + 6, B - 40)], 0.4)
        st.poly(lan_f, [(lx + 2.8, B - 39), (lx + 6, B - 42), (lx + 9.2, B - 39)])
        st.rect(lan_f, lx + 2.8, B - 31.6, lx + 9.2, B - 30.6)
        st.rect(lan_g, lx + 3.4, B - 39, lx + 8.6, B - 31.6)
    st.ellipse(toys[0], cx0 + 10, B - 20, 3.4, 3.4)
    st.ellipse(toys[2], cx0 + 22, B - 20, 3.4, 3.4)
    st.ellipse(toys[3], cx0 + 34, B - 20, 3.4, 3.4)
    gl = st.m()
    for lx in (cx0 + 3, cx0 + 22, cx0 + 41):
        st.ellipse(gl, lx + 6, B - 35, 10, 11)
    st.img.alpha_composite(tinted(blur(gl, P(6)), WARM, 0.3))

    # --- the sandbox at x 912..990 with a pail, a shovel and a castle.
    sb, sand = st.m(), st.m()
    st.rect(sb, 910, B - 7, 992, B - 3)
    st.rect(sb, 910, B - 3, 914, B)
    st.rect(sb, 988, B - 3, 992, B)
    st.poly(sand, [(914, B - 7), (988, B - 7), (990, B - 11), (962, B - 13), (916, B - 11)])
    cas = st.m()
    st.rect(cas, 944, B - 16, 956, B - 8)
    for k in range(3):
        st.rect(cas, 944 + k * 4.5, B - 18.4, 944 + k * 4.5 + 3, B - 16)
    st.rect(cas, 949, B - 22, 951.6, B - 18)
    pail = st.m()
    st.poly(pail, [(968, B - 7), (978, B - 7), (977, B - 17), (969, B - 17)])
    st.line(pail, [(969, B - 17), (973, B - 22), (977, B - 17)], 0.5)
    st.line(toys[2], [(932, B - 7), (926, B - 19)], 1.2)
    st.poly(toys[2], [(922.5, B - 18), (929, B - 21), (927.4, B - 14)])

    # --- flower tubs and barrels along the yard.
    tubs, bl_m = st.m(), [st.m() for _ in range(4)]
    for tx in (22, 238, 456, 600, 740, 868, 1004):
        st.poly(tubs, [(tx - 6, B - 11), (tx + 6, B - 11), (tx + 5, B), (tx - 5, B)])
        for _ in range(7):
            st.ellipse(bl_m[rnd.randrange(4)], tx + rnd.uniform(-5, 5), B - 13 - rnd.uniform(0, 4.4), 1.5, 1.5)

    # --- bunting on posts: four poles per run, flags in primary colours.
    rope = st.m()
    flags = prim_set(st)[:4]
    pole_xs = [12, 196, 330, 470, 612, 758, 905, 1036]
    tops = [30, 26, 22, 28, 32, 26, 30, 30]
    for i in range(len(pole_xs) - 1):
        x0, x1 = pole_xs[i], pole_xs[i + 1]
        bunting(st, rope, flags, x0, x1, tops[i] + 3, 9, int((x1 - x0) / 11), i)
    for px, top in zip(pole_xs[:-1], tops):
        st.rect(post_m, px - 1.4, top, px + 1.4, B)
        st.ellipse(post_m, px, top, 2.2, 2.2)
    st.line(post_m, [(12, 31), (12, 30)], 0.1)

    # --- paint
    put(st, wood, WOODW, shade(st, wood, base=100, bev=1.2, terms=[st.noise(40, 6, SEED + 24, amp=0.6)]),
        shadow=(1.5, 1.5, 2, 0.5))
    put(st, post_m, TIMBER, shade(st, post_m, base=118, bev=1.0), shadow=(1.5, 1.5, 2, 0.4))
    put(st, sb, WOODW, shade(st, sb, base=96, bev=1.4), shadow=(1.5, 1.5, 2, 0.5))
    put(st, sand, SANDC, shade(st, sand, base=108, bev=1.2, terms=[st.noise(60, 4, SEED + 25)]))
    put(st, cas, SANDC, shade(st, cas, base=122, bev=1.4))
    put(st, pail, BLUE, shade(st, pail, base=112, bev=1.2))
    put(st, cart, TIMBER, shade(st, cart, base=112, bev=1.4), shadow=(1.5, 1.5, 2, 0.5))
    put(st, tubs, WOODW, shade(st, tubs, base=92, bev=1.2), shadow=(1, 1.5, 2, 0.5))
    for m, c in zip(bl_m, [(236, 98, 118), (250, 210, 90), (150, 130, 236), (250, 250, 240)]):
        st.img.alpha_composite(tinted(m, c, 0.95))
    put(st, sw, BLUE, shade(st, sw, base=112, bev=1.4), shadow=(1.5, 1.5, 2, 0.5))
    st.img.alpha_composite(tinted(ropes, (190, 160, 110), 0.9))
    st.img.alpha_composite(tinted(lan_c, (40, 30, 24), 0.9))
    for m in (wr, wr2):
        put(st, m, YELLOW, shade(st, m, base=108, bev=1.4), outline=0.4, outline_col=(24, 14, 10), outline_a=0.7)
        st.img.alpha_composite(tinted(blur(m, P(0.3)), (20, 12, 8), 0.0))
    for m in (ws, ws2):
        st.img.alpha_composite(tinted(m, (60, 40, 20), 0.9))
    # the wheel's open middle: carve the spokes' gaps by laying the wagon's dark behind them
    for m in (wr, wr2):
        pass
    st.img.alpha_composite(tinted(wh, (120, 70, 30), 0.95))
    st.img.alpha_composite(tinted(wh2, (120, 70, 30), 0.95))
    put(st, bear, FUR, shade(st, bear, base=122, bev=1.6), outline=0.35, outline_col=(30, 16, 8), outline_a=0.7)
    st.img = light_mult(st.img, Image.new("RGB", st.size, (148, 150, 166)))   # dusk dims the set; toys and bunting keep their colour
    put(st, horse, CREAM, shade(st, horse, base=108, bev=1.4), shadow=(1.5, 1.5, 2, 0.5), outline=0.3,
        outline_col=(30, 16, 8), outline_a=0.7)
    put(st, mane, TIMBER, shade(st, mane, base=100, bev=0.8))
    put(st, rockers, TIMBER, shade(st, rockers, base=116, bev=0.8))
    paint_prims(st, blocks, base=116)
    st.img.alpha_composite(tinted(mul(marks, _union(st, blocks)), (250, 244, 226), 0.9))
    paint_prims(st, toys, base=108, bev=1.2)
    put(st, key, BRASS_L, shade(st, key, base=130, bev=0.8))
    st.img.alpha_composite(tinted(kite, (60, 40, 30), 0.8))
    st.img.alpha_composite(tinted(tail, (240, 230, 210), 0.8))
    st.img.alpha_composite(tinted(rope, (216, 196, 160), 0.9))
    paint_prims(st, flags, base=98, bev=0.6, outline=0.0)
    put(st, lan_f, IRON, shade(st, lan_f, base=124, bev=0.8))
    st.img.alpha_composite(tinted(lan_g, (255, 196, 110), 0.97))
    st.img.alpha_composite(tinted(blur(lan_g, P(0.8)), (255, 244, 200), 0.5))
    # Confetti and petals in the air: little paper squares in the primary colours.
    conf = prim_set(st)
    for k in range(40):
        x, y = rnd.uniform(0, st.W), rnd.uniform(14, 100)
        rrect(st, conf[k % 4], x, y, 1.6, 1.0, rnd.uniform(0, 3))
    for m, c in zip(conf, PRIMC):
        st.img.alpha_composite(tinted(m, c, 0.8))
    # Dusk dims everything a little except the lit lanterns and the flowers.
    return st.finish()


BRASS_L = [(0, (30, 20, 6)), (128, (200, 150, 50)), (255, (255, 240, 180))]


def _union(st, ms):
    from PIL import ImageChops
    out = ms[0]
    for m in ms[1:]:
        out = ImageChops.lighter(out, m)
    return out


# ---------------------------------------------------------------- floor

def floor():
    st = Strip(512, 128)
    rnd = random.Random(FLOOR_RND)
    ground = ridge(st, FLOOR_GROUND, 21.5, 2.2)[0]
    hgt, tone = voronoi_rock(512, 128, 26, SEED + 31, squash=0.5)
    hs, ts = to_strip(st, hgt), to_strip(st, tone)
    st.img.alpha_composite(tinted(ground, (40, 26, 18)))
    put(st, ground, COBBLE, shade(st, ground, base=76, bev=0.8, top=10, bottom=-70,
                                 terms=[(ts, 0.8), (hs, 0.3), st.noise(36, 14, SEED + 32), st.grain(SEED + 33, 10)]))
    # A chalk hopscotch under the right-hand slot's shadow, faint, and a chalk sun.
    chalk = st.m()
    x0, y0 = 96, 38
    for k in range(5):
        st.rect(chalk, x0, y0 + k * 7, x0 + 7, y0 + k * 7 + 0.7)
        st.rect(chalk, x0, y0 + k * 7, x0 + 0.7, y0 + k * 7 + 7)
        st.rect(chalk, x0 + 7, y0 + k * 7, x0 + 7.7, y0 + k * 7 + 7)
    st.rect(chalk, x0, y0 + 35, x0 + 7.7, y0 + 35.7)
    st.ellipse(chalk, 420, 52, 6, 3)
    for k in range(8):
        a = k * math.pi / 4
        st.line(chalk, [(420 + math.cos(a) * 8, 52 + math.sin(a) * 4.4), (420 + math.cos(a) * 12, 52 + math.sin(a) * 6.6)], 0.5)
    keep = profile_v(st.size, P(36), P(96), lambda u: 255 * (1 - u))
    st.img.alpha_composite(tinted(mul(mul(chalk, ground), keep), (236, 226, 204), 0.36))
    # Confetti fallen from the bunting, and a few marbles.
    conf = [st.m() for _ in range(4)]
    for k in range(70):
        x, y = rnd.uniform(0, st.W), rnd.uniform(24, 116)
        rrect(st, conf[k % 4], x, y, 1.8, 1.1, rnd.uniform(0, 3))
    for m, c in zip(conf, PRIMC):
        st.img.alpha_composite(tinted(mul(mul(m, ground), keep), c, 0.7))
    marbles = [st.m() for _ in range(3)]
    for k, (x, y) in enumerate([(30, 70), (176, 66), (360, 84), (460, 98)]):
        st.ellipse(marbles[k % 3], x, y, 1.5, 1.5)
    for m, stops in zip(marbles, (BLUE, RED, GREENP)):
        put(st, m, stops, shade(st, m, base=130, bev=1.0))
    stones = pebbles(st, SEED + 36, 22, 26, 115, 0.6, 1.8)
    put(st, stones, COBBLE, shade(st, stones, base=108, bev=1.0, bottom=-30))
    front = profile_v(st.size, P(50), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (10, 5, 5), 0.78))
    return st.finish()


JOBS = [("childrens_week_far", far), ("childrens_week_mid", mid), ("childrens_week_floor", floor)]
