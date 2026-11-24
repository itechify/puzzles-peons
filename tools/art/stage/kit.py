"""The shared kit for the stage scenery (issue #60): the periodic canvas, materials and painting helpers that every
dungeon module in this folder uses. tools/art/make_stage.py is the driver and documents the stage contract.

Pillow only (plus prize_kit.py and make_prize.py's TGA writer one folder up). Deterministic: noise comes from seeded
random.Random objects.
"""

import math
import os
import random

from PIL import Image, ImageChops, ImageDraw

from prize_kit import (  # noqa: F401  (re-exported for the dungeon modules)
    BRASS, COPPER, GREEN, IRON, LEATHER, RED,
    add_signed, bevel, bleed, blur, clamp, flat, grow, material, mix, mul, offset, profile_h, profile_v, scale_l,
    smoothstep, sub, tinted,
)
from make_prize import write_tga

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, "PuzzlesPeons", "Media", "Stage")

S = 2  # working supersample

# Every dungeon uses the same floor geometry, so the enemies' feet line needs no per-dungeon tuning.
FLOOR_TOP = 88          # the floor layer's top edge in stage px (Content/StageArt.lua y)
FLOOR_LIP = 22          # texture row where the floor turns opaque (stage y 88 + 22 = 110)
FEET_ROW = 34           # texture row of the feet line (stage y 122)
WALK_Y = 58             # texture row where the front band starts (stage 146): intents and chips sit on it

# ---------------------------------------------------------------- materials (128 = base tone)

ROCK = [(0, (5, 4, 8)), (50, (20, 17, 22)), (100, (44, 38, 42)), (128, (62, 54, 56)), (165, (90, 80, 78)),
        (205, (128, 116, 108)), (240, (172, 160, 146)), (255, (210, 198, 182))]
WOOD = [(0, (10, 6, 3)), (50, (34, 21, 10)), (100, (66, 42, 21)), (128, (88, 58, 30)), (165, (120, 83, 46)),
        (205, (156, 114, 70)), (240, (200, 162, 112)), (255, (234, 208, 166))]
WOOD_DARK = [(0, (8, 5, 3)), (60, (26, 16, 8)), (128, (60, 40, 22)), (180, (96, 68, 40)), (230, (146, 110, 72)),
             (255, (190, 156, 112))]
DIRT = [(0, (7, 6, 6)), (60, (26, 22, 21)), (128, (52, 45, 41)), (180, (84, 74, 64)), (230, (128, 114, 98)),
        (255, (170, 156, 136))]
CLOTH = [(0, (16, 2, 2)), (60, (60, 7, 7)), (128, (118, 18, 15)), (175, (160, 32, 24)), (215, (200, 64, 46)),
         (255, (236, 132, 104))]
ORE = [(0, (8, 7, 8)), (60, (28, 25, 28)), (128, (66, 60, 60)), (180, (106, 96, 90)), (225, (150, 138, 124)),
       (255, (196, 184, 166))]

LAMP = (255, 178, 86)       # lantern light
MOON = (150, 190, 230)      # cove light


# ---------------------------------------------------------------- the periodic canvas

class Strip:
    """One tile of W x H texels, painted at S on a canvas three tiles wide. Coordinates are tile texels: an
    element at x is drawn at x, x + W and x + 2W, so the middle tile (cut out by finish) sees wrapped
    neighbours on both sides."""

    def __init__(self, W, H):
        self.W, self.H = W, H
        self.size = (3 * W * S, H * S)
        self.img = Image.new("RGBA", self.size, (0, 0, 0, 0))

    def m(self, fill=0):
        return Image.new("L", self.size, fill)

    def each(self, m):
        """Yields (ImageDraw, f) where f maps tile texels (x, y) to working pixels for each copy."""
        d = ImageDraw.Draw(m)
        for k in range(3):
            ox = (k * self.W)
            yield d, (lambda x, y, ox=ox: ((x + ox) * S, y * S))

    def poly(self, m, pts, fill=255):
        for d, f in self.each(m):
            d.polygon([f(x, y) for x, y in pts], fill=fill)
        return m

    def rect(self, m, x0, y0, x1, y1, fill=255):
        return self.poly(m, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], fill)

    def ellipse(self, m, cx, cy, rx, ry, fill=255):
        for d, f in self.each(m):
            a, b = f(cx - rx, cy - ry), f(cx + rx, cy + ry)
            d.ellipse([a[0], a[1], b[0], b[1]], fill=fill)
        return m

    def line(self, m, pts, width, fill=255):
        for d, f in self.each(m):
            d.line([f(x, y) for x, y in pts], fill=fill, width=max(1, int(round(width * S))))
        return m

    def tile(self, small):
        """An L or RGB image one tile wide at S, repeated three times across the canvas."""
        out = Image.new(small.mode, self.size)
        tw = self.W * S
        for k in range(3):
            out.paste(small, (k * tw, 0))
        return out

    def noise(self, cells, rows, seed, octaves=3, amp=1.0):
        """Smooth noise around 128 (amp 1.0 spans about +-60) that repeats every tile: each octave's grid has
        `cells` columns per tile, repeated five times and resized, then the middle three tiles are kept."""
        rnd = random.Random(seed)
        tw = self.W * S
        H = self.size[1]
        acc = flat(self.size, 128)
        a, c, r = amp, cells, rows
        for _ in range(octaves):
            g = Image.new("L", (c, r + 1))
            g.putdata([int(128 + (rnd.random() - 0.5) * 120 * a) for _ in range(c * (r + 1))])
            g5 = Image.new("L", (5 * c, r + 1))
            for k in range(5):
                g5.paste(g, (k * c, 0))
            big = g5.resize((5 * tw, H), Image.BICUBIC).crop((tw, 0, 4 * tw, H))
            acc = add_signed(acc, big)
            a *= 0.5
            c *= 2
            r *= 2
        return acc

    def grain(self, seed, amount=10):
        rnd = random.Random(seed)
        tw, H = self.W * S, self.size[1]
        g = Image.new("L", (tw, H))
        g.putdata([int(128 + (rnd.random() - 0.5) * 2 * amount) for _ in range(tw * H)])
        return self.tile(g)

    def finish(self, transparent=True):
        out = self.img.resize((3 * self.W, self.H), Image.LANCZOS)
        if transparent:
            out = bleed(out)
        else:
            out.putalpha(255)
        return out.crop((self.W, 0, 2 * self.W, self.H))


def P(v):
    return v * S


# ---------------------------------------------------------------- painting helpers

def shade(st, m, base=128, bev=3.0, bev_k=1.0, top=0, bottom=0, y0=0, y1=None, terms=(), light=(-0.6, -0.8)):
    """A part's shade: base tone, a bevel of its mask, a top-to-bottom ramp over rows y0..y1 and extra terms."""
    sh = flat(st.size, base)
    if bev:
        sh = add_signed(sh, bevel(m, P(bev), bev_k, light=light))
    if top or bottom:
        y1 = st.H if y1 is None else y1
        sh = add_signed(sh, profile_v(st.size, P(y0), P(y1), lambda u: 128 + top + (bottom - top) * u))
    for t in terms:
        if isinstance(t, tuple):
            sh = add_signed(sh, t[0], t[1])
        else:
            sh = add_signed(sh, t)
    return sh


def put(st, m, stops, sh, outline=0.0, outline_col=(8, 6, 6), outline_a=0.85, shadow=None):
    """Paint mask m with material stops over shade sh: optional drop shadow (dx, dy, r, a) and dark outline."""
    if shadow:
        dx, dy, r, a = shadow
        st.img.alpha_composite(tinted(scale_l(blur(offset(m, P(dx), P(dy)), P(r)), a), (0, 0, 0)))
    if outline:
        st.img.alpha_composite(tinted(grow(m, max(1, int(P(outline)))), outline_col, outline_a))
    st.img.alpha_composite(material(m, stops, sh))


def light_mult(img, light):
    """Multiply img's colour by an RGB light image (255 = unchanged), keeping alpha."""
    a = img.getchannel("A")
    out = ImageChops.multiply(img.convert("RGB"), light).convert("RGBA")
    out.putalpha(a)
    return out


def add_light(img, m, color, k=1.0):
    """Additive glow: img.rgb += color * m * k (alpha untouched)."""
    a = img.getchannel("A")
    glow = Image.new("RGB", img.size, tuple(int(c) for c in color))
    glow = ImageChops.multiply(glow, Image.merge("RGB", [scale_l(m, k)] * 3))
    out = ImageChops.add(img.convert("RGB"), glow).convert("RGBA")
    out.putalpha(a)
    return out


def light_rgb(st, ambient, pools):
    """RGB light: ambient colour plus pools [(L mask, colour, gain)], each mask 0..255."""
    rgb = Image.new("RGB", st.size, ambient)
    for m, col, gain in pools:
        rgb = ImageChops.add(rgb, ImageChops.multiply(Image.new("RGB", st.size, col),
                                                      Image.merge("RGB", [scale_l(m, gain)] * 3)))
    return rgb


def radial(st, cx, cy, rx, ry, soft):
    """Soft round pool (L) per tile: an ellipse blurred by `soft` texels."""
    m = st.m()
    st.ellipse(m, cx, cy, rx, ry)
    return blur(m, P(soft))


def streaks(st, seed, vertical=True, density=1.0):
    """Wood grain: noise stretched along the grain."""
    if vertical:
        return st.noise(int(st.W * 0.18 * density), 2, seed, octaves=3, amp=0.9)
    return st.noise(max(2, int(st.W / 96)), int(st.H * 0.35 * density), seed, octaves=3, amp=0.9)


def voronoi_rock(W, H, cell, seed, squash=0.55):
    """One tile (1 texel per px) of a hewn rock face: flat-cut facets (each cell a tilted plane, so the light
    breaks across it), separated by cracks; cells are squashed into horizontal strata. x distances wrap, so the
    tile repeats. Returns (height L, facet tone L)."""
    rnd = random.Random(seed)
    seeds = []
    nx = max(1, int(W / cell))
    ny = max(1, int(H / (cell * squash))) + 2
    for j in range(ny):
        for i in range(nx):
            seeds.append(((i + 0.5 + rnd.uniform(-0.45, 0.45) + (0.5 if j % 2 else 0)) * W / nx,
                          (j - 0.5 + rnd.uniform(-0.35, 0.35)) * H / (ny - 2),
                          rnd.uniform(-1, 1), rnd.uniform(-2.4, 2.4), rnd.uniform(-3.0, 1.2),
                          rnd.uniform(2.5, 7.0)))
    hgt = Image.new("L", (W, H))
    tone = Image.new("L", (W, H))
    hp, tp = hgt.load(), tone.load()
    bw = W / nx
    buckets = {}
    for s in seeds:
        buckets.setdefault(int((s[0] % W) // bw) % nx, []).append(s)
    for x in range(W):
        bi = int(x // bw)
        cand = []
        for di in (-2, -1, 0, 1, 2):
            cand.extend(buckets.get((bi + di) % nx, ()))
        for y in range(H):
            f1 = f2 = 1e9
            best = None
            for s in cand:
                dx = (x + 0.5 - s[0]) % W
                if dx > W / 2:
                    dx -= W
                dy = (y + 0.5 - s[1]) / squash
                d = dx * dx + dy * dy
                if d < f1:
                    f2 = f1
                    f1, best, bdx, bdy = d, s, dx, dy * squash
                elif d < f2:
                    f2 = d
            e = math.sqrt(f2) - math.sqrt(f1)
            hp[x, y] = int(255 * smoothstep(0.0, best[5], e))
            t, gx, gy = best[2], best[3], best[4]
            tp[x, y] = int(clamp(128 + 26 * t + gx * bdx + gy * bdy, 0, 255))
    return hgt, tone


def invert_l(m):
    return m.point(lambda v: 255 - v)


def to_strip(st, small, resample=Image.BICUBIC):
    """A one-tile image at 1 texel/px -> tiled across the working canvas at S."""
    return st.tile(small.resize((st.W * S, st.H * S), resample))



def jagged(rnd, pts, rounds=4, amp=5.0, decay=0.55):
    """Midpoint displacement along a polyline (y only): a rocky edge."""
    for _ in range(rounds):
        out = [pts[0]]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            out.append(((x0 + x1) / 2, (y0 + y1) / 2 + rnd.uniform(-amp, amp)))
            out.append((x1, y1))
        pts = out
        amp *= decay
    return pts



def ground_mask(st, seed, y0, amp=3.0):
    rnd = random.Random(seed)
    pts = []
    x = 0.0
    while x <= st.W:
        pts.append((x, y0 + rnd.uniform(-amp, amp) * 0.6 + amp * math.sin(x * 0.045 + 1.3)))
        x += rnd.uniform(3, 7)
    pts[-1] = (st.W, pts[0][1])
    pts += [(st.W, 140), (0, 140)]
    return st.poly(st.m(), pts)


def pebbles(st, seed, n, y0, y1, r0, r1):
    rnd = random.Random(seed)
    m = st.m()
    for _ in range(n):
        x = rnd.uniform(0, st.W)
        y = rnd.uniform(y0, y1)
        r = rnd.uniform(r0, r1)
        st.ellipse(m, x, y, r * rnd.uniform(1.0, 1.6), r)
    return m


def crate(st, masks, x, base, w, h):
    """A plank crate: body planks, frame boards and a diagonal brace, into masks dict."""
    y0 = base - h
    st.rect(masks["body"], x, y0, x + w, base)
    f = 3.2
    for (a, b, c, d) in ((x, y0, x + w, y0 + f), (x, base - f, x + w, base), (x, y0, x + f, base),
                         (x + w - f, y0, x + w, base)):
        st.rect(masks["frame"], a, b, c, d)
    st.poly(masks["frame"], [(x + f, base - f - 2.5), (x + f + 2.5, base - f), (x + w - f, y0 + f + 2.5),
                             (x + w - f - 2.5, y0 + f)])
    for k in range(1, 3):
        yy = y0 + h * k / 3
        st.line(masks["gaps"], [(x + f, yy), (x + w - f, yy)], 0.7)
    for (cx, cy) in ((x + 1.6, y0 + 1.6), (x + w - 1.6, y0 + 1.6), (x + 1.6, base - 1.6), (x + w - 1.6, base - 1.6)):
        st.ellipse(masks["nails"], cx, cy, 0.9, 0.9)


def barrel(st, masks, x, base, w, h):
    y0 = base - h
    st.poly(masks["barrel"], [(x + 1.5, y0), (x + w - 1.5, y0), (x + w, y0 + h * 0.5), (x + w - 1.5, base),
                              (x + 1.5, base), (x, y0 + h * 0.5)])
    for yy in (y0 + 3, y0 + h * 0.36, y0 + h * 0.64, base - 3):
        st.rect(masks["hoops"], x - 0.3, yy - 1.1, x + w + 0.3, yy + 1.1)
    for k in range(1, 5):
        xx = x + w * k / 5
        st.line(masks["gaps"], [(xx, y0 + 1), (xx, base - 1)], 0.5)
    st.ellipse(masks["lid"], x + w / 2, y0, w / 2 - 1.5, 2.2)



def banner(st, masks, x, top, w, h):
    """A Defias banner on a pole: red cloth in loose folds with a swallowtail, gold trim, the kerchief mark."""
    st.rect(masks["pole"], x - 4, top, x + w + 4, top + 3)
    st.ellipse(masks["pole_ends"], x - 4, top + 1.5, 2.4, 2.4)
    st.ellipse(masks["pole_ends"], x + w + 4, top + 1.5, 2.4, 2.4)
    y0 = top + 3
    cut = h * 0.16
    pts = [(x, y0), (x + w, y0), (x + w + 1, y0 + h), (x + w / 2, y0 + h - cut), (x - 1, y0 + h)]
    st.poly(masks["cloth"], pts)
    inner = [(x + 2.5, y0 + 2), (x + w - 2.5, y0 + 2), (x + w - 1.6, y0 + h - 4), (x + w / 2, y0 + h - cut - 3),
             (x + 1.6, y0 + h - 4)]
    st.poly(masks["trim_in"], inner)
    # The mark: a knotted kerchief (a downward triangle with two tails) inside a ring.
    cx, cy = x + w / 2, y0 + h * 0.40
    st.ellipse(masks["mark_ring"], cx, cy, w * 0.34, w * 0.34)
    st.ellipse(masks["mark_hole"], cx, cy, w * 0.28, w * 0.28)
    r = w * 0.21
    st.poly(masks["mark"], [(cx - r, cy - r * 0.55), (cx + r, cy - r * 0.55), (cx, cy + r * 0.95)])
    st.poly(masks["mark"], [(cx + r * 0.7, cy - r * 0.55), (cx + r * 1.15, cy - r * 1.0), (cx + r * 1.3, cy - r * 0.5),
                            (cx + r * 0.95, cy - r * 0.35)])



# ---------------------------------------------------------------- output

def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img = img.convert("RGBA")
    write_tga(img, os.path.join(OUT, name + ".tga"))
    img.save(os.path.join(OUT, name + ".png"))
    print("wrote", name, img.size)
