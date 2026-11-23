"""Generates the painted parallax stage scenery behind the battle's enemies (issue #60).

Run from the repo root:  python -I tools/art/make_stage.py [name ...]
(names limit the run to those layers, e.g. "deadmines_far"; no names = all of them)
Then python -I tools/art/stage_drafts.py makes the tiling checks, and node tools/art/stage_shots.mjs the draft
composites in the real battle window (emulator).

Writes PuzzlesPeons/Media/Stage/<dungeon>_<layer>.tga (32-bit uncompressed BGRA, bottom-left origin, power-of-two
sizes: the format make_prize.py writes and the client reads) and a .png twin of each for the browser emulator.
Pillow is the only dependency (helpers in prize_kit.py). The output is deterministic: noise comes from seeded
random.Random objects, and two runs give byte-identical files. No font is needed.

THE STAGE. The battle's enemy stage is 400 x 216 UI px (Battle.lua: CW, STAGE_H), y down from the stage's top.
Enemy models fill y 18..132 of their slot and stand on the FEET LINE at y = 122 (the target ring's centre and the
portrait fallback's bottom). Text sits on the scenery in four zones, so the art keeps them dark and low in
contrast: names (y 3..18), hit numbers (y 20..140), HP bars (y 134..148), intents and chips (y 148..216).

THE LAYERS (back to front). Every layer is 1 texel per UI px and tiles horizontally: its left and right edges
join without a seam. Content/StageArt.lua lists them per dungeon as { tex, width, height, y, speed }:
width x height is one tile's on-screen size (= its texture size), y its top edge in stage px, and speed the
fraction of the camera's travel it scrolls (the floor, where the enemies stand, moves with the camera).

Layer            Size      y    Speed  Contents
deadmines_far    1024x128   0   0.25   opaque: hewn rock, a timber beam with posts and braces, three hanging
                                       lanterns with warm light pools, and a cave mouth onto the cove (water,
                                       the Defias ship under moonlight). Its bottom 24 rows hide behind mid.
deadmines_mid    1024x128   0   0.6    transparent: two Defias banners from the ceiling, mine carts, crates,
                                       barrels, tools and a lantern on a crate, on a strip of ground (y 102+).
deadmines_floor   512x128  88   1.0    transparent rows 0..20, then a rubble lip, a mine track (ties and two
                                       rails, under the feet line) and a plank walk that darkens toward the
                                       front, where the intents sit.

How it tiles: each layer is painted at 2x on a canvas three tiles wide, every element drawn once per tile, and
noise comes from grids repeated per tile, so every blur, bevel and resample sees the wrapped neighbourhood. The
middle tile is cut out last. tools/art/stage_drafts.py measures the seam.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image, ImageChops, ImageDraw, ImageFilter  # noqa: E402

from prize_kit import (  # noqa: E402
    BRASS, IRON,
    add_signed, bevel, bleed, blur, clamp, flat, grow, material, mul, offset, profile_v, ramp, scale_l,
    smoothstep, sub, tinted,
)
from make_prize import write_tga  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "PuzzlesPeons", "Media", "Stage")

S = 2  # working supersample

# Feet line and the text zones (stage px), for the drafts and the docs.
FEET_Y = 122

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


# ---------------------------------------------------------------- Deadmines: far

DM_POSTS = [64, 318, 566, 876]
DM_LANTERNS = [(100, 30), (352, 34), (912, 30)]
DM_COVE = (612, 842)        # cave mouth span (texels)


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


def cove_mask(st):
    """The ragged cave mouth onto the cove: a lopsided arch, higher on the left, with a hanging tooth of rock."""
    x0, x1 = DM_COVE
    rnd = random.Random(611)
    ctrl = [(x0, 112), (x0 + 6, 70), (x0 + 22, 40), (x0 + 52, 22), (x0 + 96, 16), (x0 + 128, 26), (x0 + 142, 44),
            (x0 + 150, 32), (x0 + 176, 30), (x0 + 206, 48), (x1 - 8, 76), (x1, 112)]
    pts = jagged(rnd, ctrl, rounds=4, amp=6.0)
    pts += [(x1 + 4, 128), (x0 - 4, 128)]
    m = st.m()
    st.poly(m, pts)
    return blur(m, P(0.5))


def paint_cove(st):
    """The scene behind the cave mouth: the far cavern under a moonlit mist, the water and the Defias ship."""
    W, H = st.size
    water_y = 84
    grad = Image.new("RGB", (1, H))
    gp = grad.load()
    for y in range(H):
        t = y / S
        if t < water_y:
            u = t / water_y
            c = (12 + 50 * u ** 1.8, 20 + 76 * u ** 1.8, 34 + 88 * u ** 1.7)
        else:
            u = (t - water_y) / (128 - water_y)
            c = (34 - 20 * u, 62 - 36 * u, 80 - 42 * u)
        gp[0, y] = tuple(int(v) for v in c)
    sc = grad.resize(st.size).convert("RGBA")
    x0, x1 = DM_COVE
    rnd = random.Random(612)
    # Far cavern wall, two depths of ragged silhouette.
    for depth, (yb, col, a) in enumerate(((50, (26, 40, 56), 0.8), (64, (16, 26, 38), 0.9))):
        wall = st.m()
        ctrl = [(x0 - 10, yb + 6), (x0 + 50, yb - 8), (x0 + 120, yb + 4), (x0 + 180, yb - 10), (x1 + 10, yb + 2)]
        st.poly(wall, jagged(rnd, ctrl, 4, 8.0) + [(x1 + 10, water_y + 1), (x0 - 10, water_y + 1)])
        sc.alpha_composite(tinted(blur(wall, P(0.8 + depth * 0.4)), col, a))
    # Moonlight shafts from a hole in the cavern roof.
    shaft = st.m()
    st.poly(shaft, [(x0 + 60, 0), (x0 + 86, 0), (x0 + 128, water_y), (x0 + 84, water_y)])
    st.poly(shaft, [(x0 + 98, 0), (x0 + 108, 0), (x0 + 160, water_y), (x0 + 140, water_y)])
    sc = add_light(sc, blur(shaft, P(6)), MOON, 0.30)
    # The ship at anchor, broadside, bow to the left: a curved hull with a raised stern castle, three masts with
    # furled sails on their yards, rigging, a bowsprit.
    sx = x0 + 30
    L = 164
    top_pts, bot_pts = [], []
    for i in range(41):
        u = i / 40
        x = sx + L * u
        top = 68 - 9 * (1 - u) ** 5 - 13 * smoothstep(0.76, 0.84, u) + 1.5 * math.sin(u * math.pi)
        top_pts.append((x, top))
        bot = 89 - 16 * (1 - smoothstep(0.0, 0.16, u)) - 14 * smoothstep(0.9, 1.0, u)
        bot_pts.append((x, bot))
    hull = st.m()
    st.poly(hull, top_pts + bot_pts[::-1])
    rig = st.m()
    masts = [(sx + 44, 2, 22), (sx + 88, -8, 26), (sx + 128, 10, 18)]
    for mx, top, half in masts:
        st.line(rig, [(mx, top), (mx, 70)], 2.0)
    st.line(rig, [(sx + 4, 60), (sx - 30, 44)], 1.5)          # bowsprit
    for p0, p1 in (((sx - 28, 45), (sx + 44, 4)), ((sx + 44, 4), (sx + 88, -6)), ((sx + 88, -6), (sx + 128, 12)),
                   ((sx + 128, 12), (sx + 160, 52)), ((sx - 28, 45), (sx + 44, 36)), ((sx + 44, 22), (sx + 8, 62)),
                   ((sx + 88, 18), (sx + 58, 66)), ((sx + 88, 18), (sx + 116, 66)), ((sx + 128, 28), (sx + 152, 54))):
        st.line(rig, [p0, p1], 0.6)
    furl = st.m()
    for mx, top, half in masts:
        for k, yy in enumerate((top + 10, top + 26, top + 44)):
            if yy > 60:
                continue
            hw = half - k * 3
            st.line(rig, [(mx - hw - 2, yy), (mx + hw + 2, yy)], 1.0)
            # The furled sail: a lumpy roll along the top of the yard.
            for j in range(9):
                u = j / 8
                st.ellipse(furl, mx - hw + 2 * hw * u, yy - 0.6, 3.2, 1.6 + 0.5 * math.sin(j * 1.7))
    ship_col = (8, 10, 15)
    sc.alpha_composite(tinted(blur(rig, P(0.3)), ship_col, 0.95))
    fsh = shade(st, furl, base=120, bev=0.8, bev_k=1.4, light=(-0.5, -0.9))
    sc.alpha_composite(material(furl, [(0, (12, 15, 20)), (128, (40, 46, 56)), (200, (74, 86, 100)),
                                       (255, (112, 128, 146))], fsh))
    sc.alpha_composite(tinted(blur(hull, P(0.4)), ship_col))
    # Hull planking, a wale stripe, gun ports, and the moonlit gunwale.
    planks = st.m()
    for k, yy in enumerate((73, 77.5, 82)):
        st.line(planks, [(sx + 12 + k * 2, yy), (sx + L - 14, yy - 0.5)], 0.6)
    sc.alpha_composite(tinted(mul(planks, hull), (26, 30, 38), 0.9))
    ports = st.m()
    for k in range(7):
        st.rect(ports, sx + 26 + k * 15, 71, sx + 30 + k * 15, 74)
    sc.alpha_composite(tinted(ports, (2, 2, 4), 0.9))
    rim = sub(hull, offset(hull, 0, P(1.4)))
    sc = add_light(sc, blur(rim, P(0.3)), MOON, 0.6)
    # Stern windows and lanterns, with their reflection streaks.
    win = st.m()
    for i in range(4):
        st.rect(win, sx + 132 + i * 6, 60, sx + 135 + i * 6, 63.5)
    st.ellipse(win, sx + 162, 48, 2.0, 2.4)
    st.ellipse(win, sx - 26, 46, 1.6, 2.0)
    sc = add_light(sc, win, (255, 196, 110), 1.0)
    sc = add_light(sc, blur(win, P(5)), (255, 150, 60), 1.8)
    refl = st.m()
    for i, xx in enumerate((sx + 138, sx + 150, sx + 162, sx - 26)):
        for k in range(6):
            yy = 90 + k * 3.4 + (i % 2)
            st.line(refl, [(xx - 4 + k * 0.6, yy), (xx + 3 - k * 0.3, yy)], 0.8)
    sc = add_light(sc, blur(refl, P(0.5)), (230, 150, 70), 0.6)
    # Water: broken moonlit lines, denser under the shafts.
    rnd = random.Random(613)
    sh = st.m()
    for _ in range(70):
        xx = rnd.uniform(x0, x1)
        if rnd.random() < 0.5:
            xx = rnd.uniform(x0 + 80, x0 + 170)
        yy = rnd.uniform(water_y + 3, 114)
        ln = rnd.uniform(3, 12) * (0.6 + (yy - water_y) / 24)
        st.line(sh, [(xx, yy), (xx + ln, yy)], 0.7)
    sc = add_light(sc, blur(sh, P(0.4)), MOON, 0.42)
    # Mist at the waterline softens the hull's foot.
    mist = profile_v(st.size, P(70), P(98), lambda u: 255 * math.sin(math.pi * u) ** 1.5)
    sc = add_light(sc, scale_l(mist, 0.45), (54, 80, 98), 1.0)
    return sc


def make_deadmines_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H
    # Rock face: stone plateaus and cracks, chiselled detail, per-stone tone.
    hgt, tone = voronoi_rock(W, H, 46, 601)
    hgt = to_strip(st, hgt)
    tone = to_strip(st, tone)
    chisel = st.noise(120, 16, 602, octaves=3, amp=1.0)
    big = st.noise(8, 2, 603, octaves=2, amp=0.9)
    # Craggy relief: ridged noise over the facets, so the cracks read as rock, not masonry.
    ridged = st.noise(28, 5, 620, octaves=4, amp=1.0).point(lambda v: int(clamp(255 - abs(v - 128) * 4.0, 0, 255)))
    relief = Image.blend(hgt, ridged, 0.7)

    # Light: a dim cool ambient, warm pools round each lantern, cool spill round the cave mouth.
    pools = []
    for lx, ly in DM_LANTERNS:
        pools.append((radial(st, lx, ly + 18, 70, 56, 30), LAMP, 0.95))
        pools.append((radial(st, lx, ly + 6, 22, 20, 10), LAMP, 0.6))
    cx0, cx1 = DM_COVE
    pools.append((radial(st, (cx0 + cx1) / 2, 80, (cx1 - cx0) / 2 + 10, 50, 22), MOON, 0.28))
    lit = st.m()
    for m, _, _ in pools[:-1]:
        lit = ImageChops.lighter(lit, m)
    lit = scale_l(lit, 1.6)
    # Each lantern lights the rock from its own side: left of a lantern the light comes from the right.
    side_row = Image.new("L", (st.W * S, 1))
    sp = side_row.load()
    lxs = [lx for lx, _ in DM_LANTERNS]
    for xx in range(st.W * S):
        u = xx / S
        near = min(lxs, key=lambda lx: min(abs(u - lx), st.W - abs(u - lx)))
        d = (u - near + st.W / 2) % st.W - st.W / 2
        sp[xx, 0] = int(255 * smoothstep(-6, 6, d))
    side = st.tile(side_row.resize((st.W * S, st.H * S)))
    from_left = bevel(relief, P(2.0), 1.7, light=(-0.75, -0.65))
    from_right = bevel(relief, P(2.0), 1.7, light=(0.75, -0.65))
    lamp_relief = Image.composite(from_left, from_right, side)
    lamp_relief = Image.composite(lamp_relief, flat(st.size, 128), lit)
    sh = flat(st.size, 112)
    sh = add_signed(sh, bevel(relief, P(2.2), 1.2), 0.8)
    sh = add_signed(sh, lamp_relief, 1.1)
    sh = add_signed(sh, bevel(chisel, P(0.8), 1.0), 0.45)
    sh = add_signed(sh, tone, 0.6)
    sh = add_signed(sh, big, 0.7)
    sh = add_signed(sh, hgt.point(lambda v: int(128 - (255 - v) * 0.16)))
    sh = add_signed(sh, st.grain(604, 6))
    rock = material(st.m(255), ROCK, sh)
    lt = light_rgb(st, (64, 60, 82), pools)
    st.img = light_mult(rock, lt)

    # The cove through its cave mouth, with a moonlit rim on the rock edge.
    cm = cove_mask(st)
    cove = paint_cove(st)
    st.img.alpha_composite(tinted(blur(grow(cm, P(2)), P(2.5)), (0, 0, 0), 0.75))
    cove.putalpha(cm)
    st.img.alpha_composite(cove)
    # The rock's thickness round the mouth: a dark inner lip, lit by the moon only along its lower edges.
    lip = sub(cm, grow(cm, -P(3)))
    st.img.alpha_composite(tinted(blur(lip, P(0.6)), (6, 6, 10), 0.92))
    edge_lit = sub(grow(cm, -P(2)), grow(cm, -P(3.2)))
    edge_lit = mul(edge_lit, bevel(cm, P(2.5), 1.0, light=(0.3, 0.95)).point(lambda v: int(clamp((v - 128) * 3, 0, 255))))
    st.img = add_light(st.img, blur(edge_lit, P(0.4)), MOON, 0.55)

    # Ceiling shadow and a haze toward the ground, so the wall sits back.
    ceil = profile_v(st.size, 0, P(46), lambda u: 255 * (1 - u) ** 1.6)
    st.img.alpha_composite(tinted(ceil, (4, 3, 8), 0.55))

    # Timber: a continuous lintel across the top, posts and angled braces.
    posts = st.m()
    for px in DM_POSTS:
        st.poly(posts, [(px - 8, 10), (px + 8, 10), (px + 9, 128), (px - 9, 128)])
    braces = st.m()
    for px in DM_POSTS:
        st.poly(braces, [(px + 6, 34), (px + 6, 26), (px + 30, 6), (px + 40, 6)])
        st.poly(braces, [(px - 6, 34), (px - 6, 26), (px - 30, 6), (px - 40, 6)])
    beam = st.m()
    st.rect(beam, -2, 0, W + 2, 12)
    # Contact shadow of the timber on the rock.
    allw = ImageChops.lighter(ImageChops.lighter(posts, braces), beam)
    st.img.alpha_composite(tinted(scale_l(blur(offset(allw, P(3), P(3)), P(4)), 0.75), (0, 0, 0)))
    wood_light = light_rgb(st, (92, 84, 84), [(p[0], p[1], p[2] * 0.9) for p in pools[:-1]])
    vgrain = streaks(st, 605, vertical=True)
    hgrain = streaks(st, 606, vertical=False)
    knots = st.noise(40, 6, 607, octaves=2, amp=0.7)
    # Posts are round-ish logs: lit on the left third, falling off to a dark right edge, dimmer toward the floor.
    cyl_row = Image.new("L", (st.W * S, 1), 128)
    cp = cyl_row.load()
    for xx in range(st.W * S):
        u = xx / S
        for px in DM_POSTS:
            d = (u - px + st.W / 2) % st.W - st.W / 2
            if abs(d) <= 10:
                q = (d + 9) / 18
                cp[xx, 0] = int(clamp(128 + 46 * math.sin(math.pi * clamp(q * 1.25)) - 60 * smoothstep(0.6, 1.0, q),
                                      0, 255))
    cyl = st.tile(cyl_row.resize((st.W * S, st.H * S)))
    low = profile_v(st.size, P(20), P(128), lambda u: 128 - 46 * u)
    for m, gr, stops, extra in ((braces, vgrain, WOOD_DARK, ()), (posts, vgrain, WOOD, ((cyl, 1.0), (low, 1.0))),
                                (beam, hgrain, WOOD, ())):
        sh = shade(st, m, base=122, bev=2.2, bev_k=1.4, top=18 if m is beam else 0, bottom=-26 if m is beam else 0,
                   y0=0, y1=12, terms=[(gr, 1.0), (knots, 0.4), st.grain(608, 7)] + list(extra))
        lay = Image.new("RGBA", st.size, (0, 0, 0, 0))
        lay.alpha_composite(tinted(grow(m, P(1)), (10, 6, 3), 0.9))
        lay.alpha_composite(material(m, stops, sh))
        st.img.alpha_composite(light_mult(lay, wood_light))
    # Iron bands where braces meet the posts, with bolts.
    bands = st.m()
    for px in DM_POSTS:
        st.rect(bands, px - 10, 22, px + 10, 26)
    sh = shade(st, bands, base=130, bev=1.0, bev_k=1.5, top=30, bottom=-30, y0=22, y1=26)
    st.img.alpha_composite(light_mult(material(bands, IRON, sh), wood_light))
    bolts = st.m()
    for px in DM_POSTS:
        for bx in (px - 5, px + 5):
            st.ellipse(bolts, bx, 24, 1.3, 1.3)
        for bx in (px - 36, px - 16, px + 16, px + 36):
            st.ellipse(bolts, bx, 6, 1.2, 1.2)
    st.img.alpha_composite(tinted(bolts, (150, 130, 100), 0.7))

    # Lanterns: a chain from the lintel, an iron cage round amber glass, and their glow.
    for lx, ly in DM_LANTERNS:
        chain = st.m()
        st.line(chain, [(lx, 12), (lx, ly - 13)], 0.9)
        st.img.alpha_composite(tinted(chain, (30, 24, 20)))
        glass = st.m()
        st.poly(glass, [(lx - 5, ly - 5), (lx + 5, ly - 5), (lx + 6.5, ly + 9), (lx - 6.5, ly + 9)])
        gl = shade(st, glass, base=196, bev=1.4, bev_k=0.8, top=44, bottom=-16, y0=ly - 5, y1=ly + 9)
        st.img.alpha_composite(material(glass, [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 214, 120)),
                                                (255, (255, 246, 210))], gl))
        frame = st.m()
        st.poly(frame, [(lx - 7.5, ly - 5), (lx, ly - 11), (lx + 7.5, ly - 5)])        # cap
        st.ellipse(frame, lx, ly - 12, 2.0, 2.0)                                       # ring
        st.rect(frame, lx - 7.5, ly + 9, lx + 7.5, ly + 11.5)                          # base
        st.line(frame, [(lx - 5.8, ly - 5), (lx - 7.2, ly + 9)], 1.1)
        st.line(frame, [(lx + 5.8, ly - 5), (lx + 7.2, ly + 9)], 1.1)
        st.line(frame, [(lx, ly - 5), (lx, ly + 9)], 0.8)
        st.line(frame, [(lx - 6.4, ly + 2), (lx + 6.4, ly + 2)], 0.7)
        sh = shade(st, frame, base=120, bev=0.8, bev_k=1.2)
        st.img.alpha_composite(material(frame, IRON, sh))
        core = radial(st, lx, ly + 3, 3.5, 5, 1.5)
        st.img = add_light(st.img, core, (255, 236, 180), 0.9)
        halo = radial(st, lx, ly + 3, 14, 14, 9)
        st.img = add_light(st.img, halo, LAMP, 0.42)
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Deadmines: mid

GROUND_Y = 104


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


def cart(st, masks, x, base, w=78, tub_h=26, heap=1.0):
    """A mine cart: a riveted iron tub with an ore heap (heap 0 = empty), on two wheels."""
    wheel_r = 8
    top = base - wheel_r - tub_h
    bot = base - wheel_r + 1
    st.poly(masks["tub"], [(x, top), (x + w, top), (x + w - 7, bot), (x + 7, bot)])
    st.rect(masks["rim"], x - 2, top - 1, x + w + 2, top + 3.2)
    for bx in (x + w * 0.27, x + w * 0.73):
        st.poly(masks["bands"], [(bx - 2.4, top + 3), (bx + 2.4, top + 3), (bx + 2.0, bot), (bx - 2.0, bot)])
        for k in range(3):
            st.ellipse(masks["nails"], bx, top + 7 + k * 6.5, 0.9, 0.9)
    rnd = random.Random(int(x * 7 + base))
    ore_heap(st, masks, rnd, x + 5, x + w - 5, top + 2, 11 * heap, int(30 * heap))
    for wx in (x + 15, x + w - 15):
        st.ellipse(masks["wheel"], wx, base - wheel_r, wheel_r, wheel_r)
        st.ellipse(masks["hub"], wx, base - wheel_r, 2.6, 2.6)
    st.rect(masks["axle"], x + 10, base - wheel_r - 1.2, x + w - 10, base - wheel_r + 1.2)


def ore_heap(st, masks, rnd, x0, x1, base, height, n):
    """A heap of ore lumps between x0 and x1 on `base`, peaking at `height`, with a few gold glints."""
    for k in range(n):
        u = rnd.random()
        ox = x0 + (x1 - x0) * u
        hmax = height * math.sin(math.pi * u) ** 0.8
        oy = base - rnd.uniform(0.15, 1.0) * hmax
        r = rnd.uniform(2.0, 3.8)
        st.ellipse(masks["ore"], ox, oy, r * rnd.uniform(1.0, 1.4), r)
        if rnd.random() < 0.22:
            st.ellipse(masks["glint"], ox - r * 0.3, oy - r * 0.4, 0.8, 0.7)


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


def make_deadmines_mid():
    st = Strip(1024, 128)
    W = st.W
    # Ground strip the props stand on: dark dirt with stones and a ragged top.
    g = ground_mask(st, 701, GROUND_Y, amp=2.5)
    dirt_n = st.noise(60, 4, 702, octaves=3, amp=0.9)
    stones = pebbles(st, 703, 160, GROUND_Y - 1, 126, 1.0, 2.6)
    sh = shade(st, g, base=112, bev=2.0, bev_k=1.0, top=26, bottom=-30, y0=GROUND_Y - 3, y1=128,
               terms=[(dirt_n, 0.8), st.grain(704, 8), (bevel(stones, P(1.0), 1.2), 0.8)])
    put(st, g, DIRT, sh, shadow=(0, -1.5, 3, 0.6))

    # Banners hang from the ceiling; drawn first, they are the farthest props.
    bm = {k: st.m() for k in ("pole", "pole_ends", "cloth", "trim_in", "mark_ring", "mark_hole", "mark")}
    for bx in (200, 728):
        banner(st, bm, bx, 0, 34, 64)
    fold = st.noise(int(W / 6), 1, 705, octaves=2, amp=1.0)
    folds = Image.new("L", st.size)
    # Vertical folds: a periodic sine across x (period divides the tile) plus noise.
    row = Image.new("L", (st.W * S, 1))
    rp = row.load()
    for xx in range(st.W * S):
        u = xx / S
        rp[xx, 0] = int(128 + 46 * math.sin(u * 2 * math.pi / 8.0) + 18 * math.sin(u * 2 * math.pi / 3.2 + 1))
    folds = st.tile(row.resize((st.W * S, st.H * S)))
    put(st, bm["cloth"], CLOTH, shade(st, bm["cloth"], base=118, bev=1.5, bev_k=1.0, top=20, bottom=-40, y0=0,
                                      y1=64, terms=[(folds, 0.9), (fold, 0.5), st.grain(706, 5)]),
        outline=0.8, outline_col=(20, 4, 4), shadow=(3, 3, 3, 0.55))
    trim = sub(bm["cloth"], bm["trim_in"])
    put(st, trim, BRASS, shade(st, trim, base=128, bev=0.6, bev_k=1.0, top=20, bottom=-40, y0=0, y1=64,
                               terms=[(folds, 0.6)]))
    ring = sub(bm["mark_ring"], bm["mark_hole"])
    mark = ImageChops.lighter(ring, bm["mark"])
    put(st, mark, [(0, (14, 8, 6)), (128, (34, 22, 18)), (255, (70, 50, 40))],
        shade(st, mark, base=128, bev=0.8, bev_k=1.4, terms=[(folds, 0.5)]))
    put(st, bm["pole"], WOOD_DARK, shade(st, bm["pole"], base=128, bev=1.0, bev_k=1.5, top=40, bottom=-40, y0=0, y1=3))
    put(st, bm["pole_ends"], BRASS, shade(st, bm["pole_ends"], base=150, bev=0.8, bev_k=1.5))

    # Props on the ground.
    pm = {k: st.m() for k in ("body", "frame", "gaps", "nails", "barrel", "hoops", "lid", "tub", "rim", "bands",
                               "ore", "glint", "wheel", "hub", "axle", "inner", "handle", "head")}
    base = GROUND_Y + 6
    cart(st, pm, 70, base + 1)
    crate(st, pm, 268, base, 38, 32)
    crate(st, pm, 304, base + 1, 32, 27)
    crate(st, pm, 276, base - 32, 30, 25)
    barrel(st, pm, 344, base + 1, 22, 30)
    barrel(st, pm, 364, base + 2, 20, 27)
    cart(st, pm, 548, base + 2, w=70, tub_h=22, heap=0.6)
    ore_heap(st, pm, random.Random(720), 622, 664, base + 1, 9, 22)
    crate(st, pm, 820, base + 1, 34, 29)
    barrel(st, pm, 857, base + 1, 22, 29)
    crate(st, pm, 950, base, 30, 26)
    # A pickaxe leaning on the crates, a shovel on the barrels.
    st.line(pm["handle"], [(255, base), (271, base - 40)], 2.0)
    st.poly(pm["head"], [(258, base - 44), (272, base - 43), (285, base - 34), (272, base - 39), (262, base - 38)])
    st.line(pm["handle"], [(888, base), (880, base - 44)], 1.8)
    st.poly(pm["head"], [(884, base - 2), (892, base + 1), (893, base - 8), (885, base - 10)])

    # Shared contact shadows on the ground.
    solid = st.m()
    for k in ("body", "barrel", "tub", "wheel", "ore"):
        solid = ImageChops.lighter(solid, pm[k])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.9), (0, 0, 0)))

    vgrain = streaks(st, 707, vertical=True, density=1.6)
    hgrain = streaks(st, 708, vertical=False, density=1.6)
    rust = st.noise(80, 6, 709, octaves=3, amp=0.9)
    put(st, pm["body"], WOOD, shade(st, pm["body"], base=118, bev=1.2, bev_k=1.0, terms=[(hgrain, 0.8),
                                                                                          st.grain(710, 8)]),
        outline=0.8, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(pm["gaps"], (14, 8, 4), 0.85))
    put(st, pm["frame"], WOOD_DARK, shade(st, pm["frame"], base=130, bev=1.0, bev_k=1.4,
                                          terms=[(vgrain, 0.7), st.grain(711, 8)]))
    st.img.alpha_composite(tinted(pm["nails"], (120, 112, 104), 0.8))
    # Barrels: a cylinder light across each one comes from the staves' own bevel plus a soft vertical sheen.
    put(st, pm["barrel"], WOOD, shade(st, pm["barrel"], base=112, bev=4.0, bev_k=1.2, terms=[(vgrain, 0.7)]),
        outline=0.8, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(pm["gaps"], (14, 8, 4), 0.0))
    put(st, pm["lid"], WOOD_DARK, shade(st, pm["lid"], base=150, bev=0.8, bev_k=1.0))
    put(st, pm["hoops"], IRON, shade(st, pm["hoops"], base=126, bev=0.8, bev_k=1.6, terms=[(rust, 0.4)]))
    # Carts.
    put(st, pm["tub"], IRON, shade(st, pm["tub"], base=124, bev=2.2, bev_k=1.2, top=24, bottom=-30, y0=base - 40,
                                   y1=base, terms=[(rust, 0.9), st.grain(712, 8)]), outline=0.9)
    put(st, pm["inner"], [(0, (6, 5, 5)), (128, (20, 17, 16)), (255, (50, 44, 40))],
        shade(st, pm["inner"], base=110, bev=2.0, bev_k=-0.8))
    put(st, pm["bands"], IRON, shade(st, pm["bands"], base=150, bev=0.9, bev_k=1.4, terms=[(rust, 0.5)]))
    put(st, pm["rim"], IRON, shade(st, pm["rim"], base=160, bev=0.9, bev_k=1.6))
    st.img.alpha_composite(tinted(pm["nails"], (150, 140, 128), 0.0))
    put(st, pm["ore"], ORE, shade(st, pm["ore"], base=122, bev=1.3, bev_k=1.8, terms=[st.grain(713, 12)]),
        outline=0.5)
    st.img.alpha_composite(tinted(pm["glint"], (255, 214, 120), 0.9))
    put(st, pm["axle"], IRON, shade(st, pm["axle"], base=100, bev=0.6))
    put(st, pm["wheel"], IRON, shade(st, pm["wheel"], base=104, bev=2.0, bev_k=1.5), outline=0.8)
    put(st, pm["hub"], IRON, shade(st, pm["hub"], base=170, bev=0.8, bev_k=1.6))
    # Tools.
    put(st, pm["handle"], WOOD, shade(st, pm["handle"], base=140, bev=0.6, bev_k=1.4, terms=[(vgrain, 0.4)]),
        outline=0.6)
    put(st, pm["head"], IRON, shade(st, pm["head"], base=140, bev=1.0, bev_k=1.6), outline=0.6)

    # A lantern on the top crate: it lights the props round it.
    lx, ly = 291, base - 66
    glass = st.m()
    st.poly(glass, [(lx - 3.5, ly - 3), (lx + 3.5, ly - 3), (lx + 4.5, ly + 6), (lx - 4.5, ly + 6)])
    frame = st.m()
    st.poly(frame, [(lx - 5.5, ly - 3), (lx, ly - 8), (lx + 5.5, ly - 3)])
    st.rect(frame, lx - 5.5, ly + 6, lx + 5.5, ly + 8)
    st.line(frame, [(lx - 4.5, ly - 3), (lx - 5.2, ly + 6)], 0.8)
    st.line(frame, [(lx + 4.5, ly - 3), (lx + 5.2, ly + 6)], 0.8)
    st.line(frame, [(lx, ly - 8), (lx, ly - 11)], 0.8)

    # Light the whole layer: dim cool ambient, the lantern's warm pool, a soft key from the upper left.
    pool = radial(st, lx, ly + 20, 70, 50, 26)
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.25 + 0.75 * u))
    lt = light_rgb(st, (96, 92, 112), [(pool, LAMP, 0.85), (key, (60, 52, 44), 0.6)])
    st.img = light_mult(st.img, lt)
    gl = shade(st, glass, base=200, bev=1.0, bev_k=0.8)
    st.img.alpha_composite(material(glass, [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 214, 120)),
                                            (255, (255, 246, 210))], gl))
    st.img.alpha_composite(material(frame, IRON, shade(st, frame, base=110, bev=0.7, bev_k=1.2)))
    st.img = add_light(st.img, mul(radial(st, lx, ly + 1, 2.5, 3.5, 1), st.img.getchannel("A")),
                       (255, 230, 170), 0.9)
    st.img = add_light(st.img, mul(radial(st, lx, ly + 1, 16, 14, 8), st.img.getchannel("A")), LAMP, 0.35)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Deadmines: floor

FLOOR_LIP = 22          # texture row where the floor turns opaque (stage y 88 + 22 = 110)
RAIL_BACK = 31          # back rail head (stage 119)
RAIL_FRONT = 41         # front rail head (stage 129)
WALK_Y = 58             # plank walk starts (stage 146)


def make_deadmines_floor():
    st = Strip(512, 128)
    W = st.W
    # The opaque ground under everything, with a ragged rubble lip at the back.
    g = ground_mask(st, 801, FLOOR_LIP, amp=2.0)
    dirt_n = st.noise(48, 6, 802, octaves=3, amp=0.9)
    stones = pebbles(st, 803, 320, FLOOR_LIP, WALK_Y, 0.8, 2.0)
    sh = shade(st, g, base=106, bev=2.0, bev_k=1.0, top=16, bottom=-8, y0=FLOOR_LIP, y1=WALK_Y,
               terms=[(dirt_n, 0.8), st.grain(804, 9), (bevel(stones, P(0.8), 1.5), 0.9)])
    put(st, g, DIRT, sh, shadow=(0, -2, 3, 0.7))
    # Sleepers: 16 per tile, lying flat across the track. Seen low, each is a short tapered strip (narrow at the
    # back, wide in front) with a dark end-grain face at its front end, bedded in lighter ballast that spills
    # over its edges.
    ties = st.m()
    ends = st.m()
    rnd = random.Random(805)
    t0, t1 = RAIL_BACK - 3.5, RAIL_FRONT + 6.5
    for k in range(16):
        x = k * W / 16 + rnd.uniform(-1.2, 1.2)
        st.poly(ties, [(x - 4.5, t0), (x + 4.5, t0), (x + 7.0, t1), (x - 7.0, t1)])
        st.poly(ends, [(x - 7.0, t1), (x + 7.0, t1), (x + 7.0, t1 + 2.2), (x - 7.0, t1 + 2.2)])
    ballast = pebbles(st, 815, 170, t0 - 1, t1 + 3, 0.7, 1.4)
    st.img.alpha_composite(tinted(scale_l(blur(offset(ties, P(0.4), P(1.0)), P(1.2)), 0.8), (0, 0, 0)))
    vgrain = streaks(st, 806, vertical=True, density=2.0)
    put(st, ends, WOOD_DARK, shade(st, ends, base=70, bev=0.4, bev_k=1.0, terms=[st.grain(809, 10)]))
    put(st, ties, WOOD_DARK, shade(st, ties, base=100, bev=0.7, bev_k=0.9, top=10, bottom=-8, y0=t0, y1=t1,
                                   terms=[(vgrain, 0.8), st.grain(807, 10)]))
    # Ballast between the sleepers and over their edges: lighter grey stones.
    loose = mul(ballast, invert_l(grow(ties, -P(1.2))))
    put(st, loose, DIRT, shade(st, loose, base=134, bev=0.7, bev_k=1.4, terms=[st.grain(817, 12)]))
    # Rails: base plates, a dark web with its shadow, and a worn bright head.
    for y, t in ((RAIL_BACK, 1.8), (RAIL_FRONT, 2.6)):
        web = st.m()
        st.rect(web, -2, y, W + 2, y + t * 1.5)
        st.img.alpha_composite(tinted(scale_l(blur(offset(web, 0, P(1.5)), P(1.2)), 0.9), (0, 0, 0)))
        plates = st.m()
        for k in range(16):
            x = k * W / 16
            st.rect(plates, x - 4.5, y + t * 1.5 - 0.6, x + 4.5, y + t * 1.5 + 1.2)
            st.ellipse(plates, x - 3.2, y + t * 1.5 + 0.3, 0.9, 0.9)
        put(st, plates, IRON, shade(st, plates, base=96, bev=0.5, bev_k=1.2))
        put(st, web, IRON, shade(st, web, base=92, bev=0, top=24, bottom=-40, y0=y, y1=y + t * 1.5,
                                 terms=[(st.noise(30, 2, 808 + y, 2, 0.6), 0.5)]))
        head = st.m()
        st.rect(head, -2, y, W + 2, y + t * 0.5)
        put(st, head, IRON, shade(st, head, base=184, bev=0, terms=[(st.noise(24, 1, 810 + y, 2, 0.9), 0.7)]))
    # The plank walk in front of the track: boards laid along it, seen from above at a slant, so each board is
    # wider than the one behind it. Boards are flat: the light only catches the back edge of each seam. Butt
    # joints are staggered, with a pair of nails each side.
    edge = st.m()
    st.rect(edge, -2, WALK_Y - 3, W + 2, WALK_Y + 1)
    st.img.alpha_composite(tinted(scale_l(blur(offset(edge, 0, P(-1.5)), P(2.0)), 0.7), (0, 0, 0)))
    hgrain = streaks(st, 811, vertical=False, density=2.6)
    put(st, edge, WOOD_DARK, shade(st, edge, base=134, bev=0.9, bev_k=1.2, top=30, bottom=-34, y0=WALK_Y - 3,
                                   y1=WALK_Y + 1, terms=[(hgrain, 0.8)]))
    boards = st.m()
    st.rect(boards, -2, WALK_Y + 1, W + 2, 132)
    gaps = st.m()
    lips = st.m()
    nails = st.m()
    tones = st.m()
    rnd = random.Random(812)
    y = WALK_Y + 1
    r = 0
    while y < 128:
        h = 4.6 * 1.2 ** r
        y1 = y + h
        st.line(gaps, [(-2, y1), (W + 2, y1)], 0.35 + 0.09 * h)
        st.rect(lips, -2, y1 + 0.2 + 0.05 * h, W + 2, y1 + 0.6 + 0.12 * h)
        nj = 2 + (r % 2)
        start = rnd.uniform(0, W / nj)
        for j in range(nj):
            jx = start + j * W / nj + rnd.uniform(-30, 30)
            st.line(gaps, [(jx, y), (jx - 0.08 * h, y1)], 0.3 + 0.08 * h)
            for nx in (jx - 0.5 * h, jx + 0.5 * h):
                st.ellipse(nails, nx, y + h * 0.32, 0.12 * h, 0.08 * h)
                st.ellipse(nails, nx, y + h * 0.70, 0.12 * h, 0.08 * h)
            t = int(clamp(128 + rnd.uniform(-22, 22), 1, 255))
            nxt = start + (j + 1) * W / nj + rnd.uniform(-30, 30)
            st.rect(tones, jx, y, nxt, y1, fill=t)
        y = y1
        r += 1
    wear = st.noise(36, 8, 813, octaves=3, amp=0.9)
    sh = shade(st, boards, base=120, bev=0, terms=[(hgrain, 0.9), (wear, 0.6), st.grain(814, 7)])
    sh = add_signed(sh, tones.point(lambda v: v if v else 128), 0.8)
    put(st, boards, WOOD, sh)
    st.img.alpha_composite(tinted(blur(lips, P(0.3)), (200, 160, 110), 0.16))
    st.img.alpha_composite(tinted(blur(gaps, P(0.25)), (8, 5, 2), 0.92))
    st.img.alpha_composite(tinted(nails, (120, 110, 98), 0.6))

    # Lighting: a dim ambient, a soft overhead key on the track, and the front falling into shadow so the
    # intents and chips stay readable.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.2)
    lt = light_rgb(st, (86, 80, 94), [(key, (140, 120, 98), 0.95)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y), P(128), lambda u: 255 * u ** 1.1)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (4, 3, 6), 0.62))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- output

def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img = img.convert("RGBA")
    write_tga(img, os.path.join(OUT, name + ".tga"))
    img.save(os.path.join(OUT, name + ".png"))
    print("wrote", name, img.size)


JOBS = [
    ("deadmines_far", make_deadmines_far),
    ("deadmines_mid", make_deadmines_mid),
    ("deadmines_floor", make_deadmines_floor),
]


def main():
    only = set(sys.argv[1:])
    unknown = only - {name for name, _ in JOBS}
    if unknown:
        print("unknown layer(s):", " ".join(sorted(unknown)))
        return 1
    for name, fn in JOBS:
        if not only or name in only:
            save(fn(), name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
