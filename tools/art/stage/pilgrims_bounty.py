"""Pilgrim's Bounty (#94): an autumn harvest feast in Elwynn at dusk. The far layer is a deep plum sky going russet and
gold at the horizon over rolling stubble hills, with a red barn and silo at x 100..190 (and one more far off), bare trees
and drifting leaves. The mid layer is the feast: one very long table under a cream cloth running the whole width, laden
with roast turkeys, latticed pies, cranberry bowls, ears of corn and candles, a cornucopia spilling fruit at x 170..250,
hay bales and pumpkins on the ground in front, bare oaks behind, lanterns and bunting on posts. The floor is a dark
russet path with fallen red and gold leaves."""

import math
import random

from PIL import Image

from stage.elwynn import grass_blades, rim, vstrip_rgb
from stage.hallows_end import PUMPKIN
from stage.kit import (BRASS, P, WOOD_DARK, Strip, blur, ground_mask, light_mult, mul, pebbles, profile_v, put, radial,
                       shade, streaks, tinted)

SEED = 7430
FLOOR_GROUND = SEED + 104
FLOOR_VERGE = SEED + 202
TURKEY = [(0, (30, 10, 4)), (70, (96, 40, 12)), (128, (164, 88, 30)), (190, (206, 134, 54)), (255, (240, 190, 108))]
CLOTH = [(0, (44, 26, 26)), (80, (124, 92, 76)), (128, (188, 152, 118)), (200, (230, 200, 154)), (255, (252, 232, 186))]
HAY = [(0, (20, 12, 4)), (70, (66, 46, 14)), (128, (140, 104, 38)), (190, (190, 150, 62)), (255, (232, 196, 104))]
BARN = [(0, (18, 6, 6)), (70, (56, 18, 18)), (128, (104, 38, 30)), (190, (150, 64, 44)), (255, (196, 104, 72))]
BARK = [(0, (8, 5, 8)), (80, (26, 16, 20)), (128, (46, 30, 32)), (200, (84, 58, 52)), (255, (130, 96, 80))]
EARTH = [(0, (8, 5, 6)), (70, (26, 14, 12)), (128, (50, 30, 22)), (190, (84, 54, 34)), (255, (130, 90, 56))]
GRASS = [(0, (8, 5, 6)), (85, (26, 14, 12)), (128, (46, 28, 20)), (200, (80, 50, 28)), (255, (120, 80, 40))]
WICKER = [(0, (22, 12, 4)), (70, (70, 42, 14)), (128, (130, 86, 34)), (190, (176, 124, 56)), (255, (226, 176, 98))]
PEWTER = [(0, (14, 12, 16)), (80, (56, 52, 62)), (128, (112, 106, 118)), (200, (176, 170, 178)), (255, (232, 226, 230))]
LEAF_COL = [(176, 44, 28), (222, 140, 36), (196, 84, 28), (240, 188, 70)]
CANDLE = (255, 190, 100)


def branch(st, m, rnd, x, y, ang, ln, w, depth):
    """A bare branch: a stroke that forks into two or three thinner, shorter ones."""
    x1, y1 = x + math.sin(ang) * ln, y - math.cos(ang) * ln
    st.line(m, [(x, y), (x1, y1)], max(0.5, w))
    if depth <= 0:
        return
    n = 2 if rnd.random() < 0.7 else 3
    for k in range(n):
        da = rnd.uniform(0.25, 0.7) * (-1 if k % 2 == 0 else 1) + rnd.uniform(-0.1, 0.1)
        branch(st, m, rnd, x1, y1, ang + da, ln * rnd.uniform(0.62, 0.8), w * 0.68, depth - 1)


def bare_tree(st, m, rnd, x, base, h, w):
    """A bare oak: a thick tapered trunk and a spreading crown of forking branches."""
    st.poly(m, [(x - w, base), (x - w * 0.45, base - h * 0.55), (x - w * 0.2, base - h * 0.78), (x + w * 0.2, base - h * 0.78),
                (x + w * 0.45, base - h * 0.55), (x + w, base)])
    top = base - h * 0.72
    for k in range(5):
        a = (k - 2) * 0.5 + rnd.uniform(-0.12, 0.12)
        branch(st, m, rnd, x + (k - 2) * w * 0.12, top + abs(k - 2) * h * 0.04, a, h * rnd.uniform(0.2, 0.28), w * 0.34, 4)


def leaves(st, rnd, n, x0, x1, y0, y1, size=1.0, alpha=0.9):
    """Falling leaves: small spinning diamonds in red, orange and gold."""
    masks = [st.m() for _ in LEAF_COL]
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        a = rnd.uniform(0, math.pi)
        r = rnd.uniform(1.1, 2.0) * size
        c, s = math.cos(a), math.sin(a)
        st.poly(masks[rnd.randrange(len(masks))],
                [(x - c * r * 1.7, y - s * r), (x + s * r * 0.2, y - c * r * 0.7), (x + c * r * 1.7, y + s * r),
                 (x - s * r * 0.2, y + c * r * 0.7)])
    for m_, col in zip(masks, LEAF_COL):
        st.img.alpha_composite(tinted(m_, col, alpha))


def far():
    st = Strip(1024, 128)
    rnd = random.Random(SEED)
    st.img = vstrip_rgb(st, [(0, (14, 7, 28)), (30, (38, 16, 48)), (52, (80, 30, 62)), (70, (140, 58, 62)),
                             (84, (196, 100, 62)), (96, (222, 140, 78)), (128, (96, 52, 52))]).convert("RGBA")
    # Streaked clouds, plum above and lit gold-rose underneath.
    clouds = mul(st.noise(8, 24, SEED + 1, amp=1.6), profile_v(st.size, P(8), P(74), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(clouds, (92, 36, 72), 0.42))
    under = mul(clouds, profile_v(st.size, P(38), P(78), lambda u: 255 * u))
    st.img.alpha_composite(tinted(under, (236, 128, 76), 0.26))
    # The first stars over the plum.
    stars = st.m()
    for _ in range(40):
        x, y = rnd.uniform(4, st.W - 4), rnd.uniform(2, 34)
        st.ellipse(stars, x, y, 0.4, 0.4, fill=rnd.randint(90, 220))
    st.img.alpha_composite(tinted(stars, (255, 232, 220), 0.7))
    # A flock of geese heading south: little V shapes.
    geese = st.m()
    for k in range(7):
        gx, gy = 560 + k * 9 - abs(k - 3) * 3, 36 + abs(k - 3) * 5
        st.line(geese, [(gx - 3, gy - 1.2), (gx, gy), (gx + 3, gy - 1.2)], 0.5)
    st.img.alpha_composite(tinted(geese, (22, 10, 22), 0.9))
    # Far hills, then a nearer russet ridge with stubble and corn shocks.
    h1 = ground_mask(st, SEED + 2, 72, 8)
    st.img.alpha_composite(tinted(h1, (92, 42, 56)))
    st.img.alpha_composite(tinted(rim(h1, 0.9), (244, 150, 90), 0.34))
    trees = st.m()
    for x in range(10, st.W, 34):
        bare_tree(st, trees, rnd, x + rnd.uniform(-8, 8), 78 + rnd.uniform(-3, 2), rnd.uniform(16, 26), 1.4)
    st.img.alpha_composite(tinted(trees, (56, 26, 46), 0.9))
    h2 = ground_mask(st, SEED + 3, 86, 5)
    st.img.alpha_composite(tinted(h2, (60, 28, 36)))
    st.img.alpha_composite(tinted(rim(h2, 0.9), (226, 128, 70), 0.34))
    shocks = st.m()
    for x in range(14, st.W, 26):
        y = 92 + rnd.uniform(-1, 1)
        st.poly(shocks, [(x - 4, y), (x - 0.8, y - 9), (x + 0.8, y - 9), (x + 4, y)])
    st.img.alpha_composite(tinted(shocks, (150, 90, 44), 0.55))
    # The barn: gambrel roof, trim and a lit loft; a silo beside it; a second farm far off.
    for bx, scale, lit in ((136, 1.25, True), (640, 0.85, False)):
        body, roof, trim, window, door = st.m(), st.m(), st.m(), st.m(), st.m()
        w, h = 44 * scale, 22 * scale
        base = 90
        st.rect(body, bx - w / 2, base - h, bx + w / 2, base)
        st.poly(roof, [(bx - w / 2 - 3, base - h + 1), (bx - w * 0.36, base - h - 9 * scale), (bx, base - h - 14 * scale),
                       (bx + w * 0.36, base - h - 9 * scale), (bx + w / 2 + 3, base - h + 1)])
        st.rect(trim, bx - w / 2, base - h, bx + w / 2, base - h + 1.4)
        dw = 10 * scale
        st.rect(door, bx - dw / 2, base - 15 * scale, bx + dw / 2, base)
        st.line(trim, [(bx - dw / 2, base - 15 * scale), (bx + dw / 2, base)], 0.8)
        st.line(trim, [(bx + dw / 2, base - 15 * scale), (bx - dw / 2, base)], 0.8)
        st.rect(window, bx - 3 * scale, base - h - 3 * scale, bx + 3 * scale, base - h + 4 * scale)
        silo = st.m()
        sx = bx + w / 2 + 9 * scale
        st.rect(silo, sx - 5 * scale, base - h * 1.6, sx + 5 * scale, base)
        st.ellipse(silo, sx, base - h * 1.6, 5 * scale, 4 * scale)
        st.img.alpha_composite(tinted(body, (96, 34, 34)))
        st.img.alpha_composite(tinted(rim(body, 0.8), (230, 130, 80), 0.3))
        st.img.alpha_composite(tinted(roof, (50, 24, 34)))
        st.img.alpha_composite(tinted(rim(roof, 0.9), (230, 140, 90), 0.4))
        st.img.alpha_composite(tinted(door, (60, 20, 22), 0.9))
        st.img.alpha_composite(tinted(trim, (214, 190, 170), 0.8))
        st.img.alpha_composite(tinted(silo, (100, 84, 96)))
        st.img.alpha_composite(tinted(rim(silo, 0.9), (230, 150, 100), 0.3))
        if lit:
            st.img.alpha_composite(tinted(radial(st, bx, base - h, 16, 12, 8), (255, 170, 80), 0.4))
            st.img.alpha_composite(tinted(window, (255, 210, 120), 0.95))
        else:
            st.img.alpha_composite(tinted(window, (236, 170, 90), 0.8))
    # Warm mist in the low ground.
    haze = mul(st.noise(10, 12, SEED + 5), profile_v(st.size, P(66), P(106), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(haze, (214, 124, 84), 0.2))
    leaves(st, rnd, 22, 0, st.W, 8, 80, 0.8, 0.7)
    st.img.alpha_composite(tinted(profile_v(st.size, P(0), P(36), lambda u: 255 * (1 - u)), (6, 2, 12), 0.28))
    st.img = light_mult(st.img, Image.new("RGB", st.size, (204, 196, 202)))
    return st.finish(transparent=False)


def turkey(st, x, top, s, mk):
    """A roast turkey on a pewter platter: a glazed body, a pale breast, two drumsticks with bone tips and a garnish."""
    plate, body, breast, legs, bones, greens, berries = mk
    st.ellipse(plate, x, top - 0.8, 16 * s, 2.6 * s)
    st.ellipse(body, x, top - 6 * s, 11 * s, 6.4 * s)
    st.ellipse(breast, x - 1.5 * s, top - 7.4 * s, 7 * s, 3.6 * s)
    for side in (-1, 1):
        lx = x + side * 11.5 * s
        st.ellipse(legs, lx, top - 4.6 * s, 3.8 * s, 2.4 * s)
        st.line(bones, [(lx + side * 2.6 * s, top - 4.6 * s), (lx + side * 5.8 * s, top - 6 * s)], 0.9 * s)
        st.ellipse(bones, lx + side * 6.2 * s, top - 6.2 * s, 1.1 * s, 1.1 * s)
    for k in range(-3, 4):
        st.ellipse(greens, x + k * 4.2 * s, top - 1.6 * s, 2.0 * s, 1.1 * s)
        if k % 2 == 0:
            st.ellipse(berries, x + k * 4.2 * s + 1.4 * s, top - 2.2 * s, 1.2 * s, 1.2 * s)


def pie(st, x, top, s, mk):
    tin, crust, lattice, slice_ = mk
    st.poly(tin, [(x - 8 * s, top - 4 * s), (x + 8 * s, top - 4 * s), (x + 6 * s, top), (x - 6 * s, top)])
    st.ellipse(crust, x, top - 4.6 * s, 8.6 * s, 3.0 * s)
    for k in range(-2, 3):
        st.line(lattice, [(x + k * 3 * s - 3 * s, top - 6.6 * s), (x + k * 3 * s + 3 * s, top - 3.0 * s)], 0.5)
        st.line(lattice, [(x + k * 3 * s + 3 * s, top - 6.6 * s), (x + k * 3 * s - 3 * s, top - 3.0 * s)], 0.5)
    st.poly(slice_, [(x, top - 4.6 * s), (x + 7 * s, top - 6.2 * s), (x + 7 * s, top - 3.0 * s)])


def cranberries(st, x, top, s, mk):
    bowl, berries, hi = mk
    st.poly(bowl, [(x - 8 * s, top - 5 * s), (x + 8 * s, top - 5 * s), (x + 5 * s, top), (x - 5 * s, top)])
    for k in range(18):
        a = k * 2.399
        d = math.sqrt(k / 18) * 7 * s
        st.ellipse(berries, x + math.cos(a) * d, top - 6.4 * s - math.sin(a) * d * 0.28 - (1 - d / (7 * s)) * 2.4 * s,
                   1.7 * s, 1.7 * s)
        if k % 3 == 0:
            st.ellipse(hi, x + math.cos(a) * d - 0.5, top - 7.0 * s - math.sin(a) * d * 0.28 - (1 - d / (7 * s)) * 2.4 * s, 0.5, 0.5)


def corn(st, x, top, s, mk):
    ears, husks, kern = mk
    for k, (dx, dy, rot) in enumerate(((0, 0, -0.18), (7, 1.4, 0.1), (3, -2.6, 0.3))):
        cx, cy = x + dx * s, top - 2.2 * s + dy * s
        c, sn = math.cos(rot), math.sin(rot)
        L = 8.5 * s
        st.line(ears, [(cx - c * L * 0.5, cy - sn * L * 0.5), (cx + c * L * 0.5, cy + sn * L * 0.5)], 3.2 * s)
        st.poly(husks, [(cx - c * L * 0.5 - 1, cy - sn * L * 0.5), (cx - c * L * 0.5 - 4.6 * s, cy - sn * L * 0.5 - 2 * s),
                        (cx - c * L * 0.5 - 4.6 * s, cy - sn * L * 0.5 + 2.2 * s), (cx - c * L * 0.2, cy - sn * L * 0.2 + 1.6 * s)])
        for j in range(5):
            st.ellipse(kern, cx + c * (j - 2) * 1.8 * s, cy + sn * (j - 2) * 1.8 * s - 0.5, 0.5, 0.5)


def candle(st, x, top, h, mk):
    stick, wax, flame = mk
    st.rect(stick, x - 2.2, top - 1.2, x + 2.2, top)
    st.rect(stick, x - 0.7, top - 2.4, x + 0.7, top - 1)
    st.rect(wax, x - 1.1, top - 2.4 - h, x + 1.1, top - 2.4)
    st.ellipse(flame, x, top - 4.6 - h, 0.9, 1.7)
    st.img.alpha_composite(tinted(radial(st, x, top - 4 - h, 20, 15, 10), CANDLE, 0.2))


def cornucopia(st, x, top):
    """A wicker horn lying on the table, its mouth up and to the right, spilling fruit, grapes, corn and wheat."""
    horn = st.m()
    weave = st.m()
    p0, c1, p1 = (x - 4, top - 4), (x + 18, top + 3), (x + 62, top - 24)
    left, right = [], []
    for k in range(21):
        t = k / 20
        px = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * c1[0] + t * t * p1[0]
        py = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * c1[1] + t * t * p1[1]
        dx = 2 * (1 - t) * (c1[0] - p0[0]) + 2 * t * (p1[0] - c1[0])
        dy = 2 * (1 - t) * (c1[1] - p0[1]) + 2 * t * (p1[1] - c1[1])
        ln = math.hypot(dx, dy)
        nx, ny = -dy / ln, dx / ln
        wd = 1.6 + 11.5 * t ** 1.15
        left.append((px + nx * wd, py + ny * wd))
        right.append((px - nx * wd, py - ny * wd))
        if k % 2 == 1:
            st.line(weave, [(px + nx * wd, py + ny * wd), (px - nx * wd, py - ny * wd)], 0.5)
    st.poly(horn, left + right[::-1])
    put(st, horn, WICKER, shade(st, horn, base=118, bev=2.2, terms=[st.noise(80, 6, SEED + 50)]), shadow=(1.5, 2, 2.5, 0.6))
    st.img.alpha_composite(tinted(mul(weave, horn), (36, 18, 6), 0.6))
    # The mouth is a dark ellipse and the harvest spills out of it.
    mx, my = p1
    mouth = st.m()
    st.ellipse(mouth, mx + 1, my - 1, 4.5, 12.5)
    st.img.alpha_composite(tinted(mouth, (30, 14, 6), 0.95))
    fruit = [((190, 44, 34), 4.6), ((226, 96, 30), 4.4), ((120, 30, 70), 3.4), ((214, 168, 52), 4.0), ((176, 52, 30), 4.0),
             ((236, 130, 36), 5.2), ((100, 140, 50), 3.6)]
    rnd = random.Random(SEED + 51)
    spots = [(mx - 2, my - 8), (mx + 2, my - 3), (mx - 3, my + 2), (mx + 6, my - 9), (mx + 8, my + 1), (mx + 12, my + 6),
             (mx + 18, my + 12), (mx + 26, my + 16), (mx + 4, my + 10), (mx - 6, my + 8), (mx + 12, my - 4)]
    for k, (fx, fy) in enumerate(spots):
        col, r = fruit[k % len(fruit)]
        m = st.m()
        st.ellipse(m, fx, fy, r, r * 0.92)
        shade_ = [(0, tuple(int(c * 0.25) for c in col)), (128, col), (255, tuple(min(255, int(c * 1.5) + 24) for c in col))]
        put(st, m, shade_, shade(st, m, base=122, bev=r * 0.6), shadow=(0.6, 1, 1.4, 0.6))
    grapes = st.m()
    for k in range(9):
        st.ellipse(grapes, mx + 20 + (k % 3) * 2.8 - (k // 3) * 1.4, my + 6 + (k // 3) * 2.6, 1.5, 1.5)
    st.img.alpha_composite(tinted(grapes, (92, 40, 120), 0.95))
    wheat = st.m()
    for k in range(4):
        a = -0.3 + k * 0.2
        st.line(wheat, [(mx + 2, my - 8), (mx + 2 + math.sin(a) * 18, my - 8 - math.cos(a) * 18)], 0.5)
        st.ellipse(wheat, mx + 2 + math.sin(a) * 18, my - 8 - math.cos(a) * 18, 1.1, 2.6)
    st.img.alpha_composite(tinted(wheat, (214, 170, 70), 0.95))


def food(st, rnd):
    """The feast, laid along the whole table; the cornucopia is at x 170..250."""
    top = 82
    tk = [st.m() for _ in range(7)]
    for x, s in [(60, 1.4), (330, 1.45), (590, 1.35), (850, 1.45)]:
        turkey(st, x, top, s, tk)
    plate, body, breast, legs, bones, greens, berries = tk
    put(st, plate, PEWTER, shade(st, plate, base=122, bev=0.8), shadow=(0, 1.5, 2, 0.5))
    put(st, body, TURKEY, shade(st, body, base=116, bev=3.0, terms=[st.noise(60, 4, SEED + 52)]), shadow=(1, 1.5, 2, 0.5))
    put(st, breast, TURKEY, shade(st, breast, base=146, bev=2.0))
    put(st, legs, TURKEY, shade(st, legs, base=112, bev=1.4))
    st.img.alpha_composite(tinted(bones, (236, 222, 200), 0.95))
    st.img.alpha_composite(tinted(greens, (70, 110, 44), 0.95))
    st.img.alpha_composite(tinted(berries, (200, 40, 38), 0.95))
    pk = [st.m() for _ in range(4)]
    for x, s in [(112, 1.3), (300, 1.2), (418, 1.3), (560, 1.2), (706, 1.3), (790, 1.2), (934, 1.3), (996, 1.2)]:
        pie(st, x, top, s, pk)
    tin, crust, lattice, slice_ = pk
    put(st, tin, PEWTER, shade(st, tin, base=116, bev=0.8))
    put(st, crust, TURKEY, shade(st, crust, base=136, bev=1.8), shadow=(0, 1, 1.5, 0.4))
    st.img.alpha_composite(tinted(mul(lattice, crust), (110, 50, 14), 0.75))
    st.img.alpha_composite(tinted(mul(slice_, crust), (226, 130, 36), 0.85))
    ck = [st.m() for _ in range(3)]
    for x, s in [(146, 1.3), (366, 1.2), (486, 1.3), (654, 1.2), (894, 1.3)]:
        cranberries(st, x, top, s, ck)
    bowl, berries, hi = ck
    put(st, bowl, [(0, (50, 44, 50)), (128, (186, 172, 160)), (255, (240, 230, 214))], shade(st, bowl, base=116, bev=1.0))
    put(st, berries, [(0, (30, 2, 6)), (128, (150, 18, 34)), (255, (226, 70, 80))], shade(st, berries, base=124, bev=1.2),
        shadow=(0, 0.6, 1, 0.5))
    st.img.alpha_composite(tinted(hi, (255, 210, 210), 0.8))
    cm = [st.m() for _ in range(3)]
    for x, s in [(276, 1.3), (524, 1.35), (826, 1.3), (1008, 1.2), (4, 1.2)]:
        corn(st, x, top, s, cm)
    ears, husks, kern = cm
    put(st, ears, [(0, (60, 38, 4)), (128, (222, 176, 40)), (255, (255, 226, 120))], shade(st, ears, base=122, bev=1.2))
    st.img.alpha_composite(tinted(husks, (112, 130, 48), 0.95))
    st.img.alpha_composite(tinted(kern, (255, 232, 140), 0.7))
    cornucopia(st, 170, top)
    cd = [st.m() for _ in range(3)]
    for x in (30, 252, 450, 622, 760, 876, 970):
        candle(st, x, top, rnd.choice((9, 11, 13)), cd)
    stick, wax, flame = cd
    put(st, stick, BRASS, shade(st, stick, base=118, bev=0.6))
    st.img.alpha_composite(tinted(wax, (226, 210, 178), 0.95))
    st.img.alpha_composite(tinted(blur(flame, P(1.2)), (255, 150, 60), 0.6))
    st.img.alpha_composite(tinted(flame, (255, 232, 160), 1.0))


def pumpkin(st, mk, x, base, r):
    body, ribs, stalk = mk
    st.ellipse(body, x, base - r * 0.8, r * 1.15, r * 0.82)
    for k in (-0.55, 0, 0.55):
        st.line(ribs, [(x + k * r, base - r * 1.55), (x + k * r * 1.2, base - r * 0.8), (x + k * r, base - 0.4)], 0.6)
    st.rect(stalk, x - 0.9, base - r * 1.85, x + 1.1, base - r * 1.5)


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 10)
    # Bare oaks behind the feast.
    trees = st.m()
    for x, h, w in [(36, 96, 7), (252, 84, 6), (470, 104, 8), (700, 90, 6.5), (900, 100, 7.5)]:
        bare_tree(st, trees, rnd, x, 108, h, w)
    put(st, trees, BARK, shade(st, trees, base=110, bev=2.4, terms=[streaks(st, SEED + 11)]))
    st.img.alpha_composite(tinted(rim(trees, 0.9, -0.4), (232, 140, 80), 0.28))
    # Lamp posts with lanterns and a swag of autumn bunting between them.
    posts, glass, frame, rope = st.m(), st.m(), st.m(), st.m()
    lamps = [120, 380, 640, 900]
    for x in lamps:
        st.rect(posts, x - 1.3, 36, x + 1.3, 108)
        st.rect(frame, x - 3.4, 30.4, x + 3.4, 32)
        st.rect(frame, x - 3.4, 38.6, x + 3.4, 40)
        st.poly(frame, [(x - 3.4, 30.4), (x, 27), (x + 3.4, 30.4)])
        st.rect(glass, x - 2.6, 32, x + 2.6, 38.6)
        st.img.alpha_composite(tinted(radial(st, x, 35, 24, 18, 12), CANDLE, 0.2))
    pts_all = []
    for x0, x1 in zip(lamps, lamps[1:] + [lamps[0] + 1024]):
        pts = [(x0 + (x1 - x0) * k / 16, 38 + 10 * 4 * (k / 16) * (1 - k / 16)) for k in range(17)]
        st.line(rope, pts, 0.5)
        pts_all.append((x0, x1))
    flags = [st.m() for _ in range(4)]
    cols = [(150, 50, 36), (222, 140, 40), (96, 40, 90), (200, 90, 34)]
    for x0, x1 in pts_all:
        n = 12
        for k in range(1, n + 1):
            u = k / (n + 1)
            bx = x0 + (x1 - x0) * u
            by = 38 + 10 * 4 * u * (1 - u)
            st.poly(flags[k % 4], [(bx - 3.6, by), (bx + 3.6, by), (bx, by + 8)])
    put(st, posts, WOOD_DARK, shade(st, posts, base=118, bev=1))
    st.img.alpha_composite(tinted(rope, (110, 80, 54), 0.9))
    for m_, col in zip(flags, cols):
        st.img.alpha_composite(tinted(m_, col, 0.95))
    put(st, frame, BRASS, shade(st, frame, base=100, bev=0.6))
    st.img.alpha_composite(tinted(glass, (255, 200, 120), 0.95))
    # The ground strip.
    hill = ground_mask(st, SEED + 12, 106, 3)
    put(st, hill, GRASS, shade(st, hill, base=108, bev=1.2, terms=[st.noise(60, 10, SEED + 13)]))
    # Hay bales and pumpkins in front of the table's legs.
    bales = st.m()
    twine = st.m()
    for x in range(40, 1024, 128):
        x += rnd.randint(-10, 10)
        st.rect(bales, x, 96, x + 32, 109)
        st.ellipse(bales, x + 1, 102.5, 2.4, 6.5)
        st.ellipse(bales, x + 31, 102.5, 2.4, 6.5)
        for tx in (x + 9, x + 23):
            st.line(twine, [(tx, 96), (tx, 109)], 0.7)
    put(st, bales, HAY, shade(st, bales, base=136, bev=1.8, terms=[streaks(st, SEED + 14, vertical=False), (st.noise(90, 10, SEED + 17), 1.0)]), shadow=(1, 1.5, 2.2, 0.6), outline=0.6, outline_col=(24, 12, 4), outline_a=0.8)
    st.img.alpha_composite(tinted(mul(twine, bales), (60, 40, 14), 0.8))
    # The table and its cloth, running unbroken across the strip.
    top = 82
    legs = st.m()
    for x in range(0, 1024, 64):
        st.rect(legs, x + 8, top, x + 12, 109)
    put(st, legs, WOOD_DARK, shade(st, legs, base=96, bev=1))
    cloth = st.m()
    st.rect(cloth, -2, top, st.W + 2, top + 15)
    for x in range(0, 1024, 8):
        st.ellipse(cloth, x + 4, top + 15, 4.2, 3.0)
    topface = st.m()
    st.rect(topface, -2, top - 2.6, st.W + 2, top + 0.6)
    put(st, cloth, CLOTH, shade(st, cloth, base=90, bev=1.0, top=10, bottom=-34, y0=top, y1=top + 18,
                                terms=[(st.noise(120, 4, SEED + 15), 0.7)]), shadow=(0, 2, 3, 0.6))
    dark_f, light_f = st.m(), st.m()
    for x in range(0, 1024, 16):
        st.line(dark_f, [(x + 11, top + 1), (x + 11.6, top + 15)], 3.2)
        st.line(light_f, [(x + 3, top + 1), (x + 3.4, top + 15)], 3.0)
    st.img.alpha_composite(tinted(mul(blur(dark_f, P(1.4)), cloth), (52, 28, 44), 0.42))
    st.img.alpha_composite(tinted(mul(blur(light_f, P(1.4)), cloth), (255, 226, 170), 0.2))
    put(st, topface, CLOTH, shade(st, topface, base=126, bev=0.8))
    band, band_gold = st.m(), st.m()
    st.rect(band, -2, top + 9.2, st.W + 2, top + 11.4)
    st.rect(band_gold, -2, top + 11.4, st.W + 2, top + 12.2)
    st.img.alpha_composite(tinted(band, (120, 30, 34), 0.95))
    st.img.alpha_composite(tinted(band_gold, (214, 164, 70), 0.9))
    food(st, rnd)
    # Pumpkins in the grass.
    mk = [st.m() for _ in range(3)]
    for x, r in [(12, 6), (82, 5), (178, 7), (262, 5), (346, 6), (438, 7), (524, 5), (606, 6), (690, 7), (770, 5), (862, 6),
                 (950, 7), (1012, 4.6)]:
        pumpkin(st, mk, x, 110 + rnd.uniform(-1, 1), r)
    body, ribs, stalk = mk
    put(st, body, PUMPKIN, shade(st, body, base=112, bev=1.4, bottom=-30, y0=60, terms=[st.grain(SEED + 16, 8)]),
        shadow=(1, 1.4, 2, 0.6))
    st.img.alpha_composite(tinted(mul(ribs, body), (90, 30, 4), 0.55))
    put(st, stalk, WOOD_DARK, shade(st, stalk, base=140, bev=0.8))
    leaves(st, rnd, 60, 0, st.W, 14, 100, 1.0, 0.85)
    st.img = light_mult(st.img, Image.new("RGB", st.size, (188, 180, 184)))
    return st.finish()


def floor():
    st = Strip(512, 128)
    rnd = random.Random(SEED + 20)
    ground = ground_mask(st, FLOOR_GROUND, 21, 2)
    put(st, ground, EARTH, shade(st, ground, base=100, bev=1.2, top=10, bottom=-58,
                                 terms=[st.noise(32, 16, SEED + 22), st.grain(SEED + 23, 8)]))
    verge = ground_mask(st, FLOOR_VERGE, 52, 4)
    grass_blades(st, verge, rnd, 560, 49, 57, 2, 6)
    grass_blades(st, verge, rnd, 110, 20, 24, 2, 5)
    put(st, verge, GRASS, shade(st, verge, base=94, top=0, bottom=-46, terms=[st.noise(33, 10, SEED + 25)]))
    # Fallen leaves, thickest in drifts.
    drift = st.m()
    for _ in range(12):
        st.ellipse(drift, rnd.uniform(0, st.W), rnd.uniform(30, 116), rnd.uniform(14, 34), rnd.uniform(4, 9))
    drift = mul(blur(drift, P(4)), st.noise(24, 8, SEED + 26, amp=1.4))
    masks = [st.m() for _ in LEAF_COL]
    for _ in range(300):
        x, y = rnd.uniform(0, st.W), rnd.uniform(22, 120)
        if rnd.random() > (0.25 + drift.getpixel((int(x * 2) % (st.W * 2), int(y * 2))) / 255.0):
            continue
        a = rnd.uniform(0, math.pi)
        r = rnd.uniform(0.8, 1.7)
        c, s = math.cos(a), math.sin(a)
        st.poly(masks[rnd.randrange(len(masks))],
                [(x - c * r * 1.7, y - s * r), (x, y - r * 0.6), (x + c * r * 1.7, y + s * r), (x, y + r * 0.6)])
    for m_, col in zip(masks, LEAF_COL):
        st.img.alpha_composite(tinted(mul(m_, ground), tuple(int(c * 0.62) for c in col), 0.8))
    stones = pebbles(st, SEED + 27, 40, 26, 115, 0.7, 2.6)
    put(st, stones, EARTH, shade(st, stones, base=110, bev=1.1, bottom=-35, terms=[st.grain(SEED + 28)]))
    front = profile_v(st.size, P(50), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (8, 3, 8), 0.4))
    return st.finish()


JOBS = [("pilgrims_bounty_far", far), ("pilgrims_bounty_mid", mid), ("pilgrims_bounty_floor", floor)]
