"""Brewfest (#94): the inside of a big timbered Dwarven beer hall in Dun Morogh. The far layer is the hall's back wall
(honey planks between dark posts and rafters) with arched openings onto a snowy dusk; the biggest, at x 150, shows the
distant brewery with its copper kettles and steam. The mid layer's landmark is a pyramid of oak kegs with brass hoops at
x 40..130, then long tables and benches with foaming mugs, bunting in blue-white diamonds and amber, hop vines hanging
from the beams, warm lanterns, a stack of casks and a copper brewing kettle. The floor is dark plank flooring with
sawdust and spilled foam."""

import math
import random

from PIL import Image

from stage.elwynn import pine, rim, vstrip_rgb
from stage.kit import (BRASS, COPPER, P, WOOD_DARK, Strip, blur, light_mult, mul, profile_v, put, radial, shade, streaks,
                       sub, tinted)

SEED = 7420
FLOOR_SEED = SEED + 103
FLOOR_BUTT = SEED + 200
OAK = [(0, (12, 7, 3)), (60, (44, 26, 11)), (128, (112, 68, 28)), (190, (168, 110, 48)), (240, (222, 164, 86)),
       (255, (246, 206, 130))]
PLANK = [(0, (8, 5, 3)), (70, (28, 17, 9)), (128, (62, 38, 19)), (190, (96, 62, 31)), (255, (150, 104, 56))]
FLOORWOOD = [(0, (6, 4, 2)), (70, (20, 12, 7)), (128, (42, 27, 15)), (190, (68, 46, 26)), (255, (108, 76, 44))]
STONE = [(0, (14, 14, 22)), (80, (44, 46, 62)), (128, (76, 78, 98)), (200, (120, 124, 144)), (255, (180, 186, 204))]
HOP = [(0, (6, 14, 4)), (90, (24, 52, 18)), (128, (44, 84, 28)), (200, (92, 132, 52)), (255, (170, 196, 110))]
BEER = (222, 142, 30)
FOAM = (228, 216, 188)
AMBER = (232, 156, 48)
BLUE = (54, 96, 188)
WHITE = (206, 210, 226)
LAMP = (236, 164, 80)


def arch_pts(cx, hw, top, spring, bottom, n=18):
    """An elliptical arch: straight sides up to `spring`, then half an ellipse reaching `top`."""
    pts = [(cx - hw, bottom), (cx - hw, spring)]
    for k in range(1, n):
        t = math.pi * k / n
        pts.append((cx - hw * math.cos(t), spring - (spring - top) * math.sin(t)))
    pts += [(cx + hw, spring), (cx + hw, bottom)]
    return pts


def paint_view(st, rnd):
    """Dun Morogh at dusk, painted across the whole strip (the arches cut windows out of it)."""
    img = vstrip_rgb(st, [(0, (18, 26, 62)), (40, (36, 54, 104)), (78, (96, 110, 150)), (100, (200, 140, 110)),
                          (128, (110, 92, 110))]).convert("RGBA")
    keep, st.img = st.img, img
    # Snowy peaks, two ranges.
    for base, amp, col, seed in [(78, 34, (70, 82, 124), 1), (96, 20, (50, 62, 100), 2)]:
        r = random.Random(SEED + seed)
        m = st.m()
        pts = []
        n = 16
        for j in range(n):
            x = j * st.W / n
            pts.append((x, base - amp * r.uniform(0.45, 1.0)))
            pts.append((x + st.W / n / 2, base - amp * r.uniform(0.0, 0.4)))
        pts.append((st.W, pts[0][1]))
        st.poly(m, [(0, 130)] + pts + [(st.W, 130)])
        st.img.alpha_composite(tinted(m, col))
        st.img.alpha_composite(tinted(rim(m, 1.2, -0.7), (214, 224, 244), 0.5))
    pines = st.m()
    x = 0.0
    while x < st.W:
        h = rnd.uniform(10, 20)
        pine(st, pines, rnd, x, 106 + rnd.uniform(-2, 2), h, h * 0.3)
        x += rnd.uniform(7, 12)
    st.rect(pines, -2, 106, st.W + 2, 130)
    field = st.m()
    st.rect(field, -2, 96, st.W + 2, 130)
    st.img.alpha_composite(tinted(mul(field, st.noise(60, 6, SEED + 9, amp=0.8)), (92, 106, 148)))
    st.img.alpha_composite(tinted(pines, (22, 34, 54)))
    st.img.alpha_composite(tinted(rim(pines, 0.9), (170, 190, 220), 0.3))
    st.img = keep
    return img


def brewery(st, x, base):
    """The distant brewery: a stone hall under a snowy roof, a chimney, copper kettles with steam, lit windows."""
    body, roof, snow, win = st.m(), st.m(), st.m(), st.m()
    st.rect(body, x - 24, base - 18, x + 24, base)
    st.poly(roof, [(x - 29, base - 17), (x - 18, base - 30), (x + 18, base - 30), (x + 29, base - 17)])
    st.poly(snow, [(x - 20, base - 28), (x - 17, base - 31), (x + 17, base - 31), (x + 20, base - 28)])
    st.rect(body, x + 11, base - 42, x + 17, base - 28)         # chimney
    for k in range(4):
        st.rect(win, x - 20 + k * 11.5, base - 13, x - 16 + k * 11.5, base - 6)
    domes, caps, pipes = st.m(), st.m(), st.m()
    for dx, r in ((-33, 7), (33, 6.5)):
        cx = x + dx
        st.ellipse(domes, cx, base - 14, r, r)
        st.rect(domes, cx - r, base - 14, cx + r, base)
        st.rect(caps, cx - 0.8, base - 14 - r - 5, cx + 0.8, base - 14 - r + 1)
        st.ellipse(caps, cx, base - 14 - r - 5, 1.5, 1.5)
        st.line(pipes, [(cx, base - 14 - r + 2), (x + dx * 0.72, base - 20), (x + dx * 0.72, base - 12)], 0.9)
    st.img.alpha_composite(tinted(body, (74, 62, 66)))
    st.img.alpha_composite(tinted(roof, (52, 44, 56)))
    st.img.alpha_composite(tinted(snow, (200, 212, 232), 0.9))
    st.img.alpha_composite(tinted(rim(body, 0.8), (150, 140, 150), 0.4))
    st.img.alpha_composite(tinted(radial(st, x, base - 8, 44, 16, 12), (255, 160, 80), 0.18))
    put(st, domes, COPPER, shade(st, domes, base=146, bev=2.2, top=24, bottom=-26, y0=base - 26, y1=base))
    put(st, pipes, COPPER, shade(st, pipes, base=120, bev=0.6))
    st.img.alpha_composite(tinted(caps, (210, 130, 70), 0.95))
    st.img.alpha_composite(tinted(blur(win, P(1.5)), LAMP, 0.5))
    st.img.alpha_composite(tinted(win, (255, 200, 110), 0.95))
    steam = st.m()
    for dx, y in ((-33, base - 28), (33, base - 27), (14, base - 46)):
        for k in range(4):
            st.ellipse(steam, x + dx + math.sin(k * 1.7) * 3, y - k * 4.2, 2.6 + k * 0.9, 2.2 + k * 0.5)
    st.img.alpha_composite(tinted(blur(steam, P(1.4)), (214, 204, 214), 0.3))


def crest(st, x, y, r):
    """A barrel head on the wall: oak staves, a brass ring and a blue-white diamond with a foaming mug."""
    disc, ring, diam, dwhite, mug = st.m(), st.m(), st.m(), st.m(), st.m()
    st.ellipse(disc, x, y, r, r)
    for d, f in st.each(ring):
        a, b = f(x - r, y - r), f(x + r, y + r)
        d.ellipse([a[0], a[1], b[0], b[1]], outline=255, width=int(P(1.4)))
    d_ = r * 0.62
    st.poly(diam, [(x, y - d_), (x + d_, y), (x, y + d_), (x - d_, y)])
    d2 = d_ * 0.55
    st.poly(dwhite, [(x, y - d2), (x + d2, y), (x, y + d2), (x - d2, y)])
    st.rect(mug, x - 1.8, y - 1.6, x + 1.8, y + 2.4)
    st.ellipse(mug, x, y - 2.2, 2.4, 1.2)
    put(st, disc, OAK, shade(st, disc, base=108, bev=2, terms=[streaks(st, SEED + 5)]), shadow=(1.5, 2, 2.5, 0.6))
    st.img.alpha_composite(tinted(diam, BLUE, 0.95))
    st.img.alpha_composite(tinted(dwhite, WHITE, 0.95))
    st.img.alpha_composite(tinted(mug, BEER, 0.95))
    put(st, ring, BRASS, shade(st, ring, base=120, bev=1.0))


def far():
    st = Strip(1024, 128)
    rnd = random.Random(SEED)
    st.img = vstrip_rgb(st, [(0, (12, 7, 4)), (30, (28, 17, 9)), (84, (44, 27, 14)), (128, (22, 13, 7))]).convert("RGBA")
    wall = st.rect(st.m(), -2, 0, st.W + 2, 130)
    put(st, wall, PLANK, shade(st, wall, base=118, bev=0, terms=[streaks(st, SEED + 1), (st.noise(128, 3, SEED + 2), 0.9)]))
    seams = st.m()
    for x in range(0, st.W, 9):
        st.line(seams, [(x, 0), (x, 130)], 0.5, fill=170)
    st.img.alpha_composite(tinted(mul(seams, st.noise(90, 3, SEED + 3, amp=1.4)), (10, 5, 2), 0.7))
    view = paint_view(st, rnd)
    arches = st.m()
    frames = st.m()
    for cx, hw, top in [(150, 46, 20), (400, 28, 34), (640, 30, 32), (880, 38, 26)]:
        pts = arch_pts(cx, hw, top, top + hw * 0.5, 112)
        st.poly(arches, pts)
        st.poly(frames, arch_pts(cx, hw + 4.5, top - 4.5, top + hw * 0.5, 112))
        st.rect(frames, cx - hw - 6, 100, cx + hw + 6, 108)
    ring = sub(frames, arches)
    put(st, ring, WOOD_DARK, shade(st, ring, base=120, bev=2.2, terms=[streaks(st, SEED + 4)]), shadow=(2, 2, 3, 0.6))
    window = view.copy()
    window.putalpha(arches)
    st.img.alpha_composite(window)
    # The brewery, small and far in the big arch, and a glow from the snow-light.
    keep = st.img
    layer = Image.new("RGBA", st.size, (0, 0, 0, 0))
    st.img = layer
    brewery(st, 150, 97)
    st.img = keep
    layer.putalpha(mul(layer.getchannel("A"), arches))
    st.img.alpha_composite(layer)
    st.img.alpha_composite(tinted(mul(radial(st, 150, 90, 50, 24, 16), arches), (255, 170, 90), 0.25))
    # Sill and keystones.
    for cx, hw, top in [(150, 46, 20), (400, 28, 34), (640, 30, 32), (880, 38, 26)]:
        sill = st.m()
        st.rect(sill, cx - hw - 7, 104, cx + hw + 7, 109)
        put(st, sill, OAK, shade(st, sill, base=110, bev=1.4), shadow=(0, 1.5, 2, 0.6))
    # Barrel-head crests between the openings.
    for cx, cy, r in [(312, 58, 13), (566, 56, 14), (800, 58, 13), (976, 58, 12)]:
        crest(st, cx, cy, r)
    # Posts and rafters: dark timber framing.
    timber = st.m()
    for x in range(0, st.W, 256):
        st.rect(timber, x - 5, 0, x + 5, 130)
        st.poly(timber, [(x + 5, 12), (x + 26, 0), (x + 31, 0), (x + 5, 22)])
        st.poly(timber, [(x - 5, 12), (x - 26, 0), (x - 31, 0), (x - 5, 22)])
    st.rect(timber, -2, 0, st.W + 2, 9)
    st.rect(timber, -2, 108, st.W + 2, 114)
    put(st, timber, WOOD_DARK, shade(st, timber, base=116, bev=2.4, top=-26, bottom=4, y0=0, y1=40,
                                      terms=[streaks(st, SEED + 6)]), shadow=(2, 2, 3, 0.6))
    st.img.alpha_composite(tinted(blur(mul(profile_v(st.size, P(0), P(60), lambda u: 255 * (1 - u)), timber), P(1)),
                                   (0, 0, 0), 0.2))
    # Lamp light pooling on the wall, and a dim top so the names read.
    for x in (80, 330, 590, 840):
        st.img.alpha_composite(tinted(radial(st, x, 70, 70, 34, 30), LAMP, 0.1))
    st.img.alpha_composite(tinted(profile_v(st.size, P(0), P(40), lambda u: 255 * (1 - u)), (6, 3, 2), 0.38))
    st.img = light_mult(st.img, Image.new("RGB", st.size, (216, 212, 208)))
    return st.finish(transparent=False)


def keg(st, masks, x, base, w, h):
    """An upright oak keg: a bulging body, two brass hoops that follow the bulge, a lid, a tap."""
    body, hoops, gaps, lid, tap = masks
    y0 = base - h
    pts = []
    n = 8
    for k in range(n + 1):
        u = k / n
        pts.append((x - w / 2 - 1.3 * math.sin(math.pi * u), y0 + h * u))
    right = [(x + w / 2 + 1.3 * math.sin(math.pi * k / n), y0 + h * k / n) for k in range(n, -1, -1)]
    st.poly(body, pts + right)
    for u in (0.2, 0.8):
        bw = w / 2 + 1.3 * math.sin(math.pi * u) + 0.4
        st.rect(hoops, x - bw, y0 + h * u - 1.1, x + bw, y0 + h * u + 1.1)
    for k in (-0.5, 0, 0.5):
        st.line(gaps, [(x + k * w * 0.55, y0 + 2), (x + k * w * 0.62, base - 1)], 0.4)
    st.ellipse(lid, x, y0 + 0.6, w / 2 - 0.4, 2.2)
    st.ellipse(tap, x, y0 + h * 0.58, 1.2, 1.2)
    st.rect(tap, x - 0.5, y0 + h * 0.58, x + 0.5, y0 + h * 0.58 + 3)


def paint_kegs(st, spots, seed):
    masks = [st.m() for _ in range(5)]
    for x, base, w, h in spots:
        keg(st, masks, x, base, w, h)
    body, hoops, gaps, lid, tap = masks
    put(st, body, OAK, shade(st, body, base=100, bev=2.2, terms=[streaks(st, seed), (st.noise(60, 6, seed + 1), 0.8)]),
        shadow=(2, 2, 3, 0.7), outline=0.7, outline_col=(10, 5, 2), outline_a=0.9)
    st.img.alpha_composite(tinted(mul(gaps, body), (14, 7, 3), 0.55))
    put(st, lid, OAK, shade(st, lid, base=128, bev=0.8))
    put(st, hoops, BRASS, shade(st, hoops, base=104, bev=1.0, terms=[st.noise(80, 2, seed + 2)]))
    st.img.alpha_composite(tinted(tap, (196, 150, 66), 0.95))


def mug(st, masks, x, base, s=1.0):
    glass, foam, handle = masks
    w, h = 1.9 * s, 5.0 * s
    st.rect(glass, x - w, base - h, x + w, base)
    st.ellipse(foam, x - w * 0.5, base - h - 0.4 * s, w * 0.75, 1.1 * s)
    st.ellipse(foam, x + w * 0.5, base - h - 0.5 * s, w * 0.75, 1.0 * s)
    st.ellipse(foam, x, base - h - 0.8 * s, w * 0.8, 1.0 * s)
    for d, f in st.each(handle):
        a, b = f(x + w - 0.3, base - h * 0.85), f(x + w + 2.2 * s, base - h * 0.2)
        d.ellipse([a[0], a[1], b[0], b[1]], outline=255, width=max(1, int(P(0.6))))


def paint_mugs(st, xs, base, rnd):
    masks = (st.m(), st.m(), st.m())
    for x in xs:
        mug(st, masks, x, base, rnd.choice((1.1, 1.25, 1.4)))
    glass, foam, handle = masks
    st.img.alpha_composite(tinted(blur(glass, P(2)), BEER, 0.16))
    put(st, glass, [(0, (70, 34, 4)), (128, BEER), (255, (240, 196, 100))], shade(st, glass, base=124, bev=0.8))
    st.img.alpha_composite(tinted(handle, (190, 190, 200), 0.85))
    st.img.alpha_composite(tinted(foam, FOAM, 0.97))


def table(st, x0, x1, top, rnd):
    """A long trestle table and a bench in front of it, drawn as one run from x0 to x1."""
    slab, face, apron, legs, bench, bface, bleg = st.m(), st.m(), st.m(), st.m(), st.m(), st.m(), st.m()
    st.rect(slab, x0, top - 2.4, x1, top + 1.6)
    st.rect(face, x0, top + 1.6, x1, top + 4.2)
    st.rect(apron, x0 + 4, top + 4.2, x1 - 4, top + 8)
    x = x0 + 12
    while x < x1 - 8:
        st.poly(legs, [(x - 2, top + 8), (x + 2.4, top + 8), (x + 6.5, 109), (x + 2, 109)])
        st.poly(legs, [(x + 24, top + 8), (x + 19.6, top + 8), (x + 15.5, 109), (x + 20, 109)])
        st.rect(legs, x + 2, 99, x + 20, 101)
        x += 86
    st.rect(bench, x0 + 6, 98.4, x1 - 6, 100.8)
    st.rect(bface, x0 + 6, 100.8, x1 - 6, 103.4)
    x = x0 + 16
    while x < x1 - 8:
        st.rect(bleg, x, 103.4, x + 2.4, 109.5)
        st.rect(bleg, x + 34, 103.4, x + 36.4, 109.5)
        x += 68
    put(st, legs, WOOD_DARK, shade(st, legs, base=100, bev=1.2), shadow=(1, 1, 2, 0.5))
    put(st, bleg, WOOD_DARK, shade(st, bleg, base=96, bev=1.0))
    put(st, apron, PLANK, shade(st, apron, base=92, bev=1.2, terms=[streaks(st, SEED + 20, vertical=False)]), shadow=(0, 1.5, 2, 0.6))
    put(st, bface, PLANK, shade(st, bface, base=100, bev=1.0, terms=[streaks(st, SEED + 21, vertical=False)]), shadow=(0, 1.5, 2, 0.6))
    put(st, bench, OAK, shade(st, bench, base=118, bev=0.8, terms=[streaks(st, SEED + 21, vertical=False)]))
    put(st, face, PLANK, shade(st, face, base=108, bev=1.0, terms=[streaks(st, SEED + 24, vertical=False)]))
    put(st, slab, OAK, shade(st, slab, base=128, bev=1.2, terms=[streaks(st, SEED + 22, vertical=False)]), shadow=(0, 1.5, 2, 0.6))
    # A blue-white runner down the table's top.
    run, runw = st.m(), st.m()
    st.rect(run, x0 + 3, top - 1.4, x1 - 3, top + 0.6)
    xx = x0 + 3
    while xx < x1 - 6:
        st.poly(runw, [(xx + 1.4, top - 1.3), (xx + 2.8, top - 0.4), (xx + 1.4, top + 0.5), (xx, top - 0.4)])
        xx += 2.8
    st.img.alpha_composite(tinted(run, (40, 70, 140), 0.9))
    st.img.alpha_composite(tinted(runw, WHITE, 0.8))
    # Groups of steins, platters of roast and pretzels along it.
    xs = []
    plates = st.m()
    roast = st.m()
    x = x0 + 8
    while x < x1 - 8:
        kind = rnd.random()
        if kind < 0.18:
            st.ellipse(plates, x + 6, top - 0.6, 7, 1.4)
            st.ellipse(roast, x + 6, top - 2.6, 4.6, 2.4)
            st.ellipse(roast, x + 9.5, top - 3.2, 2.2, 1.6)
            x += 17
        elif kind < 0.30:
            x += rnd.uniform(14, 22)
        else:
            for j in range(rnd.choice((1, 2, 2, 3))):
                xs.append(x + j * 6.4)
            x += rnd.uniform(14, 24)
    put(st, plates, [(0, (60, 60, 70)), (128, (160, 160, 172)), (255, (214, 214, 224))], shade(st, plates, base=120, bev=0.6))
    put(st, roast, [(0, (40, 16, 6)), (128, (150, 80, 30)), (255, (214, 140, 66))], shade(st, roast, base=118, bev=1.0))
    paint_mugs(st, xs, top - 1.0, rnd)
    pret = st.m()
    for x in xs[1::5]:
        for d, f in st.each(pret):
            a, b = f(x + 3, top - 5), f(x + 7.4, top - 1.4)
            d.ellipse([a[0], a[1], b[0], b[1]], outline=255, width=max(1, int(P(0.8))))
    st.img.alpha_composite(tinted(pret, (160, 96, 40), 0.95))


def bunting(st, x0, x1, y, sag, n, seed):
    """A rope of pennants: blue-white diamond (Bavarian) pennants alternating with amber ones."""
    rope = st.m()
    pts = [(x0 + (x1 - x0) * k / 16, y + sag * 4 * (k / 16) * (1 - k / 16)) for k in range(17)]
    st.line(rope, pts, 0.55)
    tri_b, tri_a, lat = st.m(), st.m(), st.m()
    for k in range(1, n + 1):
        u = k / (n + 1)
        bx = x0 + (x1 - x0) * u
        by = y + sag * 4 * u * (1 - u)
        st.poly(tri_a if k % 3 == 0 else tri_b, [(bx - 5, by), (bx + 5, by), (bx, by + 11)])
        if k % 3:
            for j in range(-3, 3):
                for i in range(0, 4):
                    cx = bx + j * 3.4 + (1.7 if i % 2 else 0)
                    cy = by + i * 2.9 + 1
                    st.poly(lat, [(cx, cy - 1.7), (cx + 1.7, cy), (cx, cy + 1.7), (cx - 1.7, cy)])
    st.img.alpha_composite(tinted(rope, (96, 66, 40), 0.9))
    st.img.alpha_composite(tinted(tri_b, WHITE, 0.96))
    st.img.alpha_composite(tinted(mul(lat, tri_b), BLUE, 0.96))
    st.img.alpha_composite(tinted(tri_a, AMBER, 0.96))


def hop_vines(st, spots, rnd):
    vine, leaves, cones = st.m(), st.m(), st.m()
    for x, ln in spots:
        for s in range(3):
            xs = x + (s - 1) * 4
            length = ln * rnd.uniform(0.7, 1.15)
            pts = [(xs + math.sin(t * 5 + s) * 1.6, 9 + length * t) for t in [i / 10 for i in range(11)]]
            st.line(vine, pts, 0.5)
            for k in range(3, 11, 2):
                px, py = pts[k]
                st.ellipse(leaves, px - 2.2, py, 2.4, 1.3)
                st.ellipse(leaves, px + 2.2, py + 1, 2.4, 1.3)
                if rnd.random() < 0.8:
                    st.ellipse(cones, px + rnd.choice((-1, 1)) * 1.4, py + 2.6, 1.0, 1.8)
    st.img.alpha_composite(tinted(vine, (46, 70, 28), 0.9))
    put(st, leaves, HOP, shade(st, leaves, base=110, bev=0.6))
    put(st, cones, HOP, shade(st, cones, base=170, bev=0.6))


def lantern(st, x, y):
    chain, box, glass = st.m(), st.m(), st.m()
    st.line(chain, [(x, 9), (x, y)], 0.5)
    st.rect(box, x - 3, y - 1.4, x + 3, y)
    st.rect(box, x - 3, y + 6.2, x + 3, y + 7.6)
    st.poly(box, [(x - 2, y - 1.4), (x, y - 3.4), (x + 2, y - 1.4)])
    st.rect(glass, x - 2.4, y, x + 2.4, y + 6.2)
    st.img.alpha_composite(tinted(radial(st, x, y + 3, 26, 18, 12), LAMP, 0.12))
    st.img.alpha_composite(tinted(chain, (60, 44, 30), 0.9))
    put(st, box, BRASS, shade(st, box, base=116, bev=0.8))
    st.img.alpha_composite(tinted(glass, (236, 190, 110), 0.95))


def kettle(st, x, base):
    """A copper brewing kettle on a brick firebox, with a riveted band, a neck, a dome and a pipe."""
    body, neck, brick, rivets, pipe = st.m(), st.m(), st.m(), st.m(), st.m()
    st.ellipse(body, x, base - 28, 19, 18)
    st.poly(neck, [(x - 9, base - 42), (x - 6, base - 53), (x + 6, base - 53), (x + 9, base - 42)])
    st.ellipse(neck, x, base - 54, 7, 6)
    st.rect(neck, x - 1.2, base - 64, x + 1.2, base - 56)
    st.rect(brick, x - 14, base - 12, x + 14, base)
    st.line(pipe, [(x + 8, base - 52), (x + 22, base - 58), (x + 28, base - 40), (x + 28, base - 20)], 2.2)
    for k in range(-6, 7):
        st.ellipse(rivets, x + k * 2.6, base - 28 + 17 * math.sin(math.acos(max(-1, min(1, k * 2.6 / 19)))) * 0.0 - 0.5, 0.5, 0.5)
    put(st, brick, [(0, (20, 8, 6)), (128, (96, 44, 34)), (255, (170, 96, 70))], shade(st, brick, base=112, bev=1.4), shadow=(1, 1, 2, 0.6))
    st.img.alpha_composite(tinted(radial(st, x, base - 5, 22, 10, 8), (255, 130, 50), 0.35))
    for m_ in (body, neck, pipe):
        put(st, m_, COPPER, shade(st, m_, base=128, bev=3.0, top=24, bottom=-34, y0=base - 66, y1=base - 8,
                                   terms=[st.noise(50, 8, SEED + 40, amp=0.5)]), shadow=(2, 2, 3, 0.6))
    st.img.alpha_composite(tinted(rivets, (255, 214, 160), 0.8))
    steam = st.m()
    for k in range(5):
        st.ellipse(steam, x + math.sin(k * 1.3) * 4, base - 68 - k * 5, 3 + k, 2.4 + k * 0.6)
    st.img.alpha_composite(tinted(blur(steam, P(1.6)), (236, 226, 220), 0.28))


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 10)
    # The beam across the top with its posts, hung with vines, bunting and lanterns.
    timber = st.m()
    st.rect(timber, -2, 0, st.W + 2, 10)
    for x in (332, 590, 812):
        st.rect(timber, x - 5, 0, x + 5, 110)
        st.poly(timber, [(x + 5, 10), (x + 24, 10), (x + 5, 28)])
        st.poly(timber, [(x - 5, 10), (x - 24, 10), (x - 5, 28)])
    put(st, timber, WOOD_DARK, shade(st, timber, base=114, bev=2.4, terms=[streaks(st, SEED + 11)]), shadow=(2, 2, 3, 0.6))
    hop_vines(st, [(20, 28), (96, 22), (176, 30), (250, 20), (420, 30), (500, 24), (680, 28), (760, 22), (900, 30), (980, 24)], rnd)
    for x0, x1, y, n in [(0, 160, 26, 6), (160, 332, 24, 7), (332, 590, 28, 11), (590, 812, 26, 9), (812, 1024, 26, 9)]:
        bunting(st, x0, x1, y, 8, n, SEED + 12)
    for x, y in (96, 20), (240, 16), (460, 18), (700, 16), (900, 18):
        lantern(st, x, y)
    # The keg pyramid: the landmark, x 40..130.
    spots = []
    kw, kh = 20, 21
    for row, count in enumerate((4, 3, 2, 1)):
        for k in range(count):
            spots.append((85 + (k - (count - 1) / 2) * (kw + 1.5), 108 - row * (kh - 2), kw, kh))
    st.img.alpha_composite(tinted(radial(st, 85, 70, 70, 50, 30), LAMP, 0.07))
    paint_kegs(st, spots, SEED + 13)
    # A second stack of casks and the copper kettle.
    paint_kegs(st, [(556, 108, 19, 20), (578, 108, 19, 20), (567, 89, 19, 20)], SEED + 14)
    kettle(st, 975, 108)
    # Tables and benches.
    table(st, 176, 520, 86, rnd)
    table(st, 616, 930, 86, rnd)
    st.img = light_mult(st.img, Image.new("RGB", st.size, (190, 184, 180)))
    return st.finish()


def floor():
    st = Strip(512, 128)
    rnd = random.Random(FLOOR_SEED)
    ground = st.rect(st.m(), -2, 21, st.W + 2, 130)
    put(st, ground, FLOORWOOD, shade(st, ground, base=108, bev=0, top=14, bottom=-52, y0=21, y1=128,
                                     terms=[streaks(st, SEED + 32, vertical=False), (st.noise(40, 12, SEED + 33), 0.8),
                                            st.grain(SEED + 34, 7)]))
    # Planks run along the stage: dark seams, with staggered butt joints.
    seams = st.m()
    for y in (22, 33, 45, 58, 72, 87, 103, 120):
        st.line(seams, [(-2, y), (st.W + 2, y)], 0.6)
    rb = random.Random(FLOOR_BUTT)
    ys = [22, 33, 45, 58, 72, 87, 103, 120, 134]
    for y0, y1 in zip(ys, ys[1:]):
        x = rb.uniform(0, 90)
        while x < st.W:
            st.line(seams, [(x, y0), (x, y1)], 0.6)
            x += rb.uniform(70, 130)
    st.img.alpha_composite(tinted(mul(seams, ground), (4, 2, 1), 0.7))
    lit = st.m()
    for y in (22, 33, 45, 58, 72, 87, 103, 120):
        st.line(lit, [(-2, y + 0.9), (st.W + 2, y + 0.9)], 0.4)
    st.img.alpha_composite(tinted(mul(lit, ground), (150, 100, 52), 0.13))
    # Sawdust and spilled foam.
    saw = st.m()
    for _ in range(170):
        x, y = rnd.uniform(0, st.W), rnd.uniform(23, 122)
        st.ellipse(saw, x, y, rnd.uniform(0.5, 1.4), rnd.uniform(0.3, 0.7), fill=rnd.randint(100, 220))
    st.img.alpha_composite(tinted(mul(saw, ground), (176, 140, 84), 0.4))
    puddles = st.m()
    for _ in range(7):
        x, y = rnd.uniform(0, st.W), rnd.uniform(30, 112)
        rx, ry = rnd.uniform(6, 16), rnd.uniform(1.6, 3.4)
        st.ellipse(puddles, x, y, rx, ry)
    pud = blur(puddles, P(0.8))
    st.img.alpha_composite(tinted(mul(pud, ground), (130, 76, 20), 0.42))
    foam = st.m()
    for _ in range(40):
        x, y = rnd.uniform(0, st.W), rnd.uniform(30, 112)
        st.ellipse(foam, x, y, rnd.uniform(0.8, 1.7), rnd.uniform(0.5, 1))
    st.img.alpha_composite(tinted(mul(foam, mul(pud, ground)), FOAM, 0.5))
    front = profile_v(st.size, P(46), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (4, 2, 1), 0.4))
    return st.finish()


JOBS = [("brewfest_far", far), ("brewfest_mid", mid), ("brewfest_floor", floor)]
