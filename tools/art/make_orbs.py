"""Generates the board art for Puzzles & Peons.

Run from the repo root:  python -I tools/art/make_orbs.py [name ...]
(names limit the run to those textures, e.g. "bomb water"; no names = all of them)

Writes PuzzlesPeons/Media/Orbs/*.tga (32-bit uncompressed BGRA with alpha, bottom-left origin,
power-of-two sizes, the format the WoW client reads) and a .png twin of each (the browser
emulator shows PNGs). Pillow is the only dependency; numpy is not needed.

Textures:
  <orb>.tga        128x128 glossy gem per orb type, with a distinct symbol (colour-blind safe)
  poison.tga       128x128 toxic orb (Poison orbs): a dark gem with a neon green venom drop
  lock.tga         128x128 transparent padlock overlay for Locked orbs (the UI draws it over the orb)
  spinner.tga      64x64   Spinner overlay (spinning cells): a ring of three curved arrows round the cell edge, drawn over the orbs
  hidden.tga       128x128 cover for Hidden orbs: a plain dark gem with a pale question mark, drawn instead of the orb's own art
  cloud.tga        64x64   Cloud tile (clouds): an opaque soft grey-white tile that joins its neighbours into one cloud, drawn over the orbs
  tape.tga         64x64   Tape overlay (taped cells): two crossed strips of duct tape over a faint tint, drawn over the orbs
  plus.tga         64x64   gold four-point sparkle with a dark outline for Enhanced orbs (drawn on the orb's top left)
  bomb.tga         128x128 iron bomb orb (Volatile Bombs): fuse cap and spark, a dark centre plate where
                   the UI draws the fuse count
  water.tga        64x64   flooded-cell overlay (Rising Water): translucent water with wave lines
  glow.tga         128x128 soft white halo (tint + ADD blend)
  ring.tga         128x128 white selection ring (tint)
  flash.tga        128x128 white four-point sparkle for match flashes (tint + ADD)
  spark.tga        32x32   soft white dot (particles, path guide dots)
  dropshadow.tga   64x64   soft black drop shadow
  cell.tga         64x64   board cell tile (stone slot, tinted for the checkerboard)
  portrait_ring.tga 128x128 gold portrait frame ring
  badge.tga        64x64   countdown badge plate
  pointer.tga      64x64   tutorial pointer (gauntlet arrow)
  chevron.tga      32x32   white chevron (path guide arrows, strong/weak arrows; rotate)
  tick.tga         32x32   white check mark with a dark rim (a cleared stage on the Home stage list, #64; tint)
  bar.tga          128x16  white glossy bar fill (tint)
  stage.tga        256x256 greyscale battle stage backdrop (tint per zone)
  hazard.tga       64x32   red and dark hazard stripes at 45 degrees, tiling left to right (the boss WARNING bands, #59)
"""

import math
import os
import random
import struct
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "PuzzlesPeons", "Media", "Orbs")

SS = 4  # supersampling factor

# Orb palette: body colour, highlight tint, symbol colour. Matches Content/Orbs.lua hues.
ORBS = {
    "fire":   {"body": (232, 78, 22),   "light": (255, 196, 92),  "sym": (255, 244, 214)},
    "frost":  {"body": (40, 132, 230),  "light": (150, 222, 255), "sym": (236, 250, 255)},
    "nature": {"body": (52, 168, 48),   "light": (172, 240, 112), "sym": (238, 255, 220)},
    "holy":   {"body": (226, 168, 26),  "light": (255, 238, 140), "sym": (255, 252, 226)},
    "shadow": {"body": (112, 50, 196),  "light": (196, 150, 255), "sym": (244, 232, 255)},
    "heal":   {"body": (236, 82, 146),  "light": (255, 186, 214), "sym": (255, 244, 248)},
    "blight": {"body": (104, 118, 72),  "light": (176, 196, 120), "sym": (226, 236, 196)},
    # Poison: a dark gem with a neon venom drop, so it reads apart from Nature green and Blight olive.
    "poison": {"body": (34, 40, 32),    "light": (98, 176, 44),   "sym": (176, 255, 60)},
}


# ---------------------------------------------------------------- output

def write_tga(img, path):
    """32-bit uncompressed true-colour TGA, bottom-left origin, 8 alpha bits."""
    img = img.convert("RGBA")
    w, h = img.size
    assert w & (w - 1) == 0 and h & (h - 1) == 0, "power-of-two size required: %s" % (img.size,)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    rows = []
    px = img.tobytes()  # RGBA, top row first
    for y in range(h - 1, -1, -1):
        row = bytearray(px[y * w * 4:(y + 1) * w * 4])
        row[0::4], row[2::4] = row[2::4], row[0::4]  # RGBA -> BGRA
        rows.append(bytes(row))
    with open(path, "wb") as f:
        f.write(header)
        f.write(b"".join(rows))
    check_tga(path, w, h)


def check_tga(path, w, h):
    with open(path, "rb") as f:
        head = f.read(18)
        body = f.read()
    idlen, cmap, itype, _, _, _, _, _, tw, th, bpp, desc = struct.unpack("<BBBHHBHHHHBB", head)
    assert idlen == 0 and cmap == 0, path
    assert itype == 2, "%s: image type %d (want 2, uncompressed true colour)" % (path, itype)
    assert bpp == 32 and desc & 0x0F == 8, "%s: %d bpp, %d alpha bits" % (path, bpp, desc & 0x0F)
    assert (tw, th) == (w, h) and len(body) == w * h * 4, path


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    write_tga(img, os.path.join(OUT, name + ".tga"))
    img.save(os.path.join(OUT, name + ".png"))
    print("wrote", name, img.size)


# ---------------------------------------------------------------- helpers

def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3 - 2 * t)


def down(img, size):
    return img.resize((size, size), Image.LANCZOS)


def alpha_only(mask, color=(255, 255, 255)):
    """RGBA image of a single colour with `mask` (L) as alpha."""
    img = Image.new("RGBA", mask.size, color + (0,))
    img.putalpha(mask)
    return img


def bezier(points, steps=24):
    """Polyline through a cubic Bezier chain: p0, c1, c2, p1, c1, c2, p2, ..."""
    out = []
    for k in range(0, len(points) - 1, 3):
        p0, p1, p2, p3 = points[k:k + 4]
        for s in range(steps + (1 if k + 4 >= len(points) else 0)):
            t = s / steps
            u = 1 - t
            x = u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0]
            y = u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1]
            out.append((x, y))
    return out


def rotate_pts(pts, ang, cx, cy):
    ca, sa = math.cos(ang), math.sin(ang)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


def scale_pts(pts, s, cx, cy, ox=0, oy=0):
    return [(cx + (x - 0.5) * s + ox, cy + (y - 0.5) * s + oy) for x, y in pts]


# ---------------------------------------------------------------- symbols
# Each returns an L mask (size N) of the symbol, centred, roughly 50% of the orb's diameter.

def sym_flame(N):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    s = N * 0.56
    cx, cy = N / 2, N / 2 + N * 0.02
    # Outer flame in unit space (0..1), tip at the top, three tongues.
    outer = bezier([
        (0.50, 1.00), (0.20, 1.00), (0.04, 0.78), (0.14, 0.55),
        (0.20, 0.42), (0.28, 0.40), (0.30, 0.30),
        (0.36, 0.40), (0.38, 0.46), (0.42, 0.44),
        (0.38, 0.30), (0.44, 0.12), (0.56, 0.00),
        (0.56, 0.18), (0.66, 0.26), (0.72, 0.36),
        (0.76, 0.30), (0.78, 0.24), (0.80, 0.18),
        (0.96, 0.40), (1.00, 0.80), (0.50, 1.00),
    ])
    d.polygon(scale_pts(outer, s, cx, cy), fill=255)
    # Inner cut: a smaller teardrop, gives the classic flame-within-a-flame look.
    inner = bezier([
        (0.50, 0.96), (0.30, 0.96), (0.26, 0.80), (0.34, 0.68),
        (0.42, 0.58), (0.46, 0.56), (0.52, 0.44),
        (0.58, 0.58), (0.72, 0.66), (0.70, 0.82),
        (0.68, 0.92), (0.60, 0.96), (0.50, 0.96),
    ])
    d.polygon(scale_pts(inner, s, cx, cy), fill=0)
    core = bezier([
        (0.50, 0.92), (0.40, 0.92), (0.38, 0.84), (0.42, 0.78),
        (0.46, 0.72), (0.48, 0.72), (0.51, 0.66),
        (0.56, 0.74), (0.62, 0.78), (0.60, 0.86),
        (0.58, 0.91), (0.54, 0.92), (0.50, 0.92),
    ])
    d.polygon(scale_pts(core, s, cx, cy), fill=255)
    return m


def sym_snowflake(N):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx = cy = N / 2
    R = N * 0.29
    w = int(N * 0.048)
    for k in range(6):
        a = math.pi / 2 + k * math.pi / 3
        ex, ey = cx + R * math.cos(a), cy - R * math.sin(a)
        d.line([(cx, cy), (ex, ey)], fill=255, width=w)
        d.ellipse([ex - w * 0.9, ey - w * 0.9, ex + w * 0.9, ey + w * 0.9], fill=255)
        for f, L in ((0.55, 0.36), (0.80, 0.22)):
            bx, by = cx + R * f * math.cos(a), cy - R * f * math.sin(a)
            for side in (-1, 1):
                b = a + side * math.pi / 3.2
                d.line([(bx, by), (bx + R * L * math.cos(b), by - R * L * math.sin(b))], fill=255, width=int(w * 0.85))
    # Hexagonal hub with a hole.
    hub = [(cx + N * 0.075 * math.cos(math.pi / 6 + k * math.pi / 3), cy + N * 0.075 * math.sin(math.pi / 6 + k * math.pi / 3)) for k in range(6)]
    d.polygon(hub, fill=255)
    hole = [(cx + N * 0.032 * math.cos(math.pi / 6 + k * math.pi / 3), cy + N * 0.032 * math.sin(math.pi / 6 + k * math.pi / 3)) for k in range(6)]
    d.polygon(hole, fill=0)
    return m


def sym_leaf(N):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx, cy = N / 2, N / 2
    # Leaf in unit space pointing up, then rotated 40 degrees.
    leaf = bezier([
        (0.50, 0.00), (0.86, 0.22), (0.90, 0.62), (0.50, 0.92),
        (0.10, 0.62), (0.14, 0.22), (0.50, 0.00),
    ], steps=40)
    s = N * 0.60
    pts = rotate_pts(scale_pts(leaf, s, cx, cy, 0, -N * 0.02), math.radians(40), cx, cy)
    d.polygon(pts, fill=255)
    # Stem.
    stem = rotate_pts([(cx - N * 0.018, cy + s * 0.40), (cx + N * 0.018, cy + s * 0.40),
                       (cx + N * 0.03, cy + s * 0.58), (cx - N * 0.005, cy + s * 0.58)], math.radians(40), cx, cy)
    d.polygon(stem, fill=255)
    # Veins cut out.
    w = max(2, int(N * 0.022))
    mid = rotate_pts([(cx, cy - s * 0.36), (cx, cy + s * 0.38)], math.radians(40), cx, cy)
    d.line(mid, fill=0, width=w)
    for t, L in ((-0.20, 0.20), (0.0, 0.25), (0.20, 0.22)):
        for side in (-1, 1):
            p0 = (cx, cy + s * t)
            p1 = (cx + side * s * L, cy + s * t - s * L * 0.75)
            d.line(rotate_pts([p0, p1], math.radians(40), cx, cy), fill=0, width=int(w * 0.8))
    return m


def sym_sun(N):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx = cy = N / 2
    r = N * 0.13
    for k in range(12):
        a = k * math.pi / 6
        long_ray = k % 2 == 0
        L = N * (0.31 if long_ray else 0.235)
        hw = N * (0.052 if long_ray else 0.04)
        tip = (cx + L * math.cos(a), cy + L * math.sin(a))
        b1 = (cx + r * 0.9 * math.cos(a) - hw * math.sin(a), cy + r * 0.9 * math.sin(a) + hw * math.cos(a))
        b2 = (cx + r * 0.9 * math.cos(a) + hw * math.sin(a), cy + r * 0.9 * math.sin(a) - hw * math.cos(a))
        d.polygon([b1, tip, b2], fill=255)
    d.ellipse([cx - r * 1.12, cy - r * 1.12, cx + r * 1.12, cy + r * 1.12], fill=0)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    return m


def sym_eye(N):
    """Void eye: an almond with a vertical slit pupil, and tendrils below."""
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx, cy = N / 2, N / 2 - N * 0.02
    w, h = N * 0.30, N * 0.17
    top = bezier([(cx - w, cy), (cx - w * 0.5, cy - h * 1.35), (cx + w * 0.5, cy - h * 1.35), (cx + w, cy)], 40)
    bot = bezier([(cx + w, cy), (cx + w * 0.5, cy + h * 1.35), (cx - w * 0.5, cy + h * 1.35), (cx - w, cy)], 40)
    d.polygon(top + bot, fill=255)
    # Iris ring cut, then slit pupil.
    ir = N * 0.11
    d.ellipse([cx - ir, cy - ir, cx + ir, cy + ir], fill=0)
    ir2 = N * 0.085
    d.ellipse([cx - ir2, cy - ir2, cx + ir2, cy + ir2], fill=255)
    slit = bezier([(cx, cy - ir2 * 1.05), (cx + ir2 * 0.42, cy - ir2 * 0.3), (cx + ir2 * 0.42, cy + ir2 * 0.3), (cx, cy + ir2 * 1.05),
                   (cx - ir2 * 0.42, cy + ir2 * 0.3), (cx - ir2 * 0.42, cy - ir2 * 0.3), (cx, cy - ir2 * 1.05)], 20)
    d.polygon(slit, fill=0)
    # Three short tendrils dripping from the lower lid.
    for k, off in enumerate((-0.16, 0.0, 0.16)):
        x0 = cx + N * off
        y0 = cy + h * (1.0 if k == 1 else 0.82)
        L = N * (0.13 if k == 1 else 0.09)
        d.polygon([(x0 - N * 0.022, y0 - N * 0.01), (x0 + N * 0.022, y0 - N * 0.01), (x0 + N * 0.006 * (k - 1), y0 + L)], fill=255)
    # Lash spikes on top.
    for k, off in enumerate((-0.17, 0.0, 0.17)):
        x0 = cx + N * off
        y0 = cy - h * (1.0 if k == 1 else 0.82)
        L = N * (0.09 if k == 1 else 0.06)
        d.polygon([(x0 - N * 0.02, y0 + N * 0.01), (x0 + N * 0.02, y0 + N * 0.01), (x0 + N * 0.012 * (k - 1), y0 - L)], fill=255)
    return m


def sym_heart(N):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx, cy = N / 2, N / 2
    pts = []
    for k in range(200):
        t = 2 * math.pi * k / 200
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * N * 0.0175, cy - y * N * 0.0175 - N * 0.01))
    d.polygon(pts, fill=255)
    # A plus cut out of the heart (heart-cross).
    a, b = N * 0.10, N * 0.032
    py = cy - N * 0.015
    d.rectangle([cx - b, py - a, cx + b, py + a], fill=0)
    d.rectangle([cx - a, py - b, cx + a, py + b], fill=0)
    return m


def sym_skull(N):
    """Plague skull with drips (Blight)."""
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx, cy = N / 2, N / 2 - N * 0.03
    R = N * 0.20
    d.ellipse([cx - R, cy - R * 1.02, cx + R, cy + R * 0.9], fill=255)
    jw = R * 0.62
    d.rounded_rectangle([cx - jw, cy + R * 0.45, cx + jw, cy + R * 1.18], radius=int(R * 0.18), fill=255)
    # Eye sockets.
    er = R * 0.30
    for side in (-1, 1):
        ex = cx + side * R * 0.42
        ey = cy + R * 0.12
        d.ellipse([ex - er, ey - er * 0.95, ex + er, ey + er * 0.95], fill=0)
    # Nose.
    d.polygon([(cx, cy + R * 0.42), (cx - R * 0.12, cy + R * 0.66), (cx + R * 0.12, cy + R * 0.66)], fill=0)
    # Teeth gaps.
    tw = max(2, int(N * 0.014))
    for k in (-1, 0, 1):
        x = cx + k * jw * 0.45
        d.line([(x, cy + R * 0.86), (x, cy + R * 1.18)], fill=0, width=tw)
    # Drips under the jaw.
    for off, L in ((-0.55, 0.30), (0.1, 0.42), (0.6, 0.24)):
        x = cx + off * jw
        y = cy + R * 1.12
        d.rounded_rectangle([x - N * 0.018, y, x + N * 0.018, y + R * L], radius=int(N * 0.018), fill=255)
        d.ellipse([x - N * 0.026, y + R * L - N * 0.02, x + N * 0.026, y + R * L + N * 0.032], fill=255)
    # Crack on the cranium.
    d.line([(cx - R * 0.1, cy - R * 0.98), (cx + R * 0.08, cy - R * 0.6), (cx - R * 0.06, cy - R * 0.38)], fill=0, width=tw)
    return m


def sym_drop(N):
    """Venom drop (Poison): a teardrop with a bubble inside and a small drip beside it."""
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx, cy = N / 2, N / 2 + N * 0.04
    R = N * 0.20
    # Teardrop: a circle with a pointed top.
    d.ellipse([cx - R, cy - R * 0.9, cx + R, cy + R * 1.1], fill=255)
    d.polygon([(cx, cy - R * 2.0), (cx - R * 0.93, cy - R * 0.1), (cx + R * 0.93, cy - R * 0.1)], fill=255)
    # A bubble cut out of the drop and one small bubble beside it.
    b = R * 0.36
    d.ellipse([cx - R * 0.35 - b, cy + R * 0.25 - b, cx - R * 0.35 + b, cy + R * 0.25 + b], fill=0)
    b2 = R * 0.17
    d.ellipse([cx + R * 0.38 - b2, cy + R * 0.62 - b2, cx + R * 0.38 + b2, cy + R * 0.62 + b2], fill=0)
    # A second, smaller drip to the right.
    r2 = R * 0.30
    x2, y2 = cx + R * 1.45, cy - R * 0.35
    d.ellipse([x2 - r2, y2 - r2 * 0.9, x2 + r2, y2 + r2 * 1.1], fill=255)
    d.polygon([(x2, y2 - r2 * 2.0), (x2 - r2 * 0.93, y2 - r2 * 0.1), (x2 + r2 * 0.93, y2 - r2 * 0.1)], fill=255)
    return m


SYMBOLS = {
    "fire": sym_flame, "frost": sym_snowflake, "nature": sym_leaf, "holy": sym_sun,
    "shadow": sym_eye, "heal": sym_heart, "blight": sym_skull,
    "poison": sym_drop,
}


# ---------------------------------------------------------------- orb body

def render_body(N, pal, matte=False, seed=1):
    """A glossy sphere. Returns RGBA at size N."""
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    cx = cy = (N - 1) / 2
    R = N * 0.455
    body = pal["body"]
    light = pal["light"]
    dark = tuple(c * 0.28 for c in body)
    rim = tuple(c * 0.18 for c in body)
    L = (-0.45, -0.62, 0.64)
    ln = math.sqrt(sum(v * v for v in L))
    L = tuple(v / ln for v in L)
    rnd = random.Random(seed)
    blobs = [(rnd.uniform(-0.7, 0.7), rnd.uniform(-0.7, 0.7), rnd.uniform(0.12, 0.3)) for _ in range(9)] if matte else []
    for y in range(N):
        for x in range(N):
            dx, dy = (x - cx) / R, (y - cy) / R
            d2 = dx * dx + dy * dy
            if d2 > 1.0:
                continue
            d = math.sqrt(d2)
            nz = math.sqrt(max(0.0, 1 - d2))
            diff = clamp(dx * L[0] + dy * L[1] + nz * L[2])
            # Base: dark -> body -> light ramp.
            if diff < 0.55:
                col = mix(dark, body, smoothstep(0.0, 0.55, diff))
            else:
                col = mix(body, light, smoothstep(0.55, 1.0, diff) * (0.55 if matte else 0.8))
            # Translucent inner glow at the bottom (gem-like light bounce).
            bounce = clamp(1 - math.hypot(dx * 1.1, (dy - 0.55) * 1.6)) ** 2
            col = mix(col, light, bounce * (0.25 if matte else 0.55))
            # Mottled blight spots.
            for bx, by, br in blobs:
                q = math.hypot(dx - bx, dy - by) / br
                if q < 1:
                    col = mix(col, dark, (1 - q) ** 2 * 0.45)
            # Rim darkening and a crisp outline.
            col = mix(col, rim, smoothstep(0.80, 1.0, d) * 0.85)
            # Specular: sharp highlight + soft gloss window.
            if not matte:
                spec = clamp(1 - math.hypot(dx + 0.38, dy + 0.42) / 0.20) ** 1.6
                col = mix(col, (255, 255, 255), spec * 0.95)
                gloss_q = math.hypot((dx + 0.18) / 0.62, (dy + 0.40) / 0.36)
                gloss = clamp(1 - gloss_q) ** 0.6 * smoothstep(1.0, 0.55, gloss_q) * 0.42
                col = mix(col, (255, 255, 255), gloss)
            else:
                spec = clamp(1 - math.hypot(dx + 0.36, dy + 0.40) / 0.22) ** 2
                col = mix(col, (240, 250, 220), spec * 0.45)
            a = 1.0 if d < 0.985 else clamp((1.0 - d) / 0.015)
            px[x, y] = (int(clamp(col[0], 0, 255)), int(clamp(col[1], 0, 255)), int(clamp(col[2], 0, 255)), int(a * 255))
    return img


def composite_symbol(base, mask, pal):
    N = base.size[0]
    sym_col = pal["sym"]
    dark = tuple(int(c * 0.22) for c in pal["body"])
    # Outline: dilated mask in dark body colour.
    outline = mask.filter(ImageFilter.MaxFilter(int(N * 0.022) | 1))
    outline = outline.filter(ImageFilter.GaussianBlur(N * 0.004))
    # Drop shadow: offset, blurred.
    shadow = ImageChops.offset(outline, int(N * 0.012), int(N * 0.018)).filter(ImageFilter.GaussianBlur(N * 0.012))
    out = base.copy()
    out.alpha_composite(alpha_only(shadow.point(lambda v: int(v * 0.55)), dark))
    out.alpha_composite(alpha_only(outline.point(lambda v: int(v * 0.85)), dark))
    # Symbol fill with a vertical gradient (bright top, tinted bottom) for a raised look.
    grad = Image.new("RGBA", (N, N))
    gp = grad.load()
    top = sym_col
    bottom = mix(sym_col, pal["light"], 0.65)
    for y in range(N):
        c = mix(top, bottom, smoothstep(N * 0.3, N * 0.75, y))
        for x in range(N):
            gp[x, y] = (int(c[0]), int(c[1]), int(c[2]), 255)
    grad.putalpha(mask)
    out.alpha_composite(grad)
    # Re-apply a faint gloss over the symbol so it sits inside the gem.
    gloss = Image.new("L", (N, N), 0)
    ImageDraw.Draw(gloss).ellipse([N * 0.18, N * 0.10, N * 0.70, N * 0.42], fill=70)
    gloss = gloss.filter(ImageFilter.GaussianBlur(N * 0.04))
    gloss = ImageChops.multiply(gloss, mask)
    out.alpha_composite(alpha_only(gloss))
    # Keep the orb's own silhouette (the shadow may not spill outside the sphere).
    a = ImageChops.multiply(out.getchannel("A"), base.getchannel("A").point(lambda v: 255 if v > 0 else 0))
    out.putalpha(ImageChops.lighter(a, base.getchannel("A")))
    return out


def make_lock():
    """Padlock overlay for Locked orbs: a steel shackle over a brass body with a keyhole, dark outline, on a
    transparent square. The UI draws it over the orb at about half its size."""
    N = 128 * SS
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = N / 2
    outline = (30, 22, 14, 255)
    # Shackle: a thick arch rising from the body.
    sw = N * 0.30
    top, bot = N * 0.13, N * 0.52
    t = N * 0.075
    d.rounded_rectangle([cx - sw, top - t * 0.3, cx + sw, bot + N * 0.2], radius=int(sw), fill=outline)
    d.rounded_rectangle([cx - sw + t * 0.9, top + t * 0.7, cx + sw - t * 0.9, bot + N * 0.3], radius=int(sw - t), fill=(0, 0, 0, 0))
    d.rounded_rectangle([cx - sw + t * 0.4, top + t * 0.1, cx + sw - t * 0.4, bot + N * 0.3], radius=int(sw - t * 0.4), outline=(190, 198, 210, 255), width=int(t * 1.1))
    # Body.
    bx0, by0, bx1, by1 = cx - N * 0.37, N * 0.47, cx + N * 0.37, N * 0.90
    d.rounded_rectangle([bx0 - N * 0.02, by0 - N * 0.02, bx1 + N * 0.02, by1 + N * 0.02], radius=int(N * 0.09), fill=outline)
    body = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    bp = body.load()
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle([bx0, by0, bx1, by1], radius=int(N * 0.08), fill=255)
    top_c, bot_c = (255, 220, 110), (196, 134, 40)
    for y in range(int(by0), int(by1)):
        c = mix(top_c, bot_c, (y - by0) / (by1 - by0))
        for x in range(int(bx0), int(bx1)):
            bp[x, y] = (int(c[0]), int(c[1]), int(c[2]), 255)
    body.putalpha(mask)
    img.alpha_composite(body)
    d = ImageDraw.Draw(img)
    # Highlight strip and keyhole.
    d.rounded_rectangle([bx0 + N * 0.05, by0 + N * 0.04, bx1 - N * 0.05, by0 + N * 0.10], radius=int(N * 0.03), fill=(255, 245, 200, 200))
    ky = (by0 + by1) / 2 + N * 0.01
    kr = N * 0.07
    d.ellipse([cx - kr, ky - kr, cx + kr, ky + kr], fill=outline)
    d.polygon([(cx - kr * 0.55, ky + kr * 0.3), (cx + kr * 0.55, ky + kr * 0.3), (cx + kr * 0.85, ky + kr * 2.6), (cx - kr * 0.85, ky + kr * 2.6)], fill=outline)
    return down(img, 128)


def make_plus():
    """Sparkle for Enhanced orbs: a four-point star, gold to pale yellow, with a white heart and a dark outline so it
    reads on every orb, Holy gold included. The UI draws it on the orb's top left at about 45% of the orb."""
    N = 64 * SS
    c = N / 2

    def star(tip, waist):
        pts = []
        for j in range(8):
            a = j * math.pi / 4 - math.pi / 2
            r = tip if j % 2 == 0 else waist
            pts.append((c + r * math.cos(a), c + r * math.sin(a)))
        return pts
    outline = Image.new("L", (N, N), 0)
    ImageDraw.Draw(outline).polygon(star(N * 0.49, N * 0.17), fill=255)
    outline = outline.filter(ImageFilter.GaussianBlur(N * 0.01))
    img = alpha_only(outline, (40, 26, 8))
    body = Image.new("L", (N, N), 0)
    ImageDraw.Draw(body).polygon(star(N * 0.42, N * 0.11), fill=255)
    gold = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    gp = gold.load()
    for y in range(N):
        for x in range(N):
            d = math.hypot(x - c, y - c) / (N * 0.42)
            col = mix((255, 252, 220), (246, 178, 40), clamp(d * 1.3))
            gp[x, y] = (int(col[0]), int(col[1]), int(col[2]), 255)
    gold.putalpha(body)
    img.alpha_composite(gold)
    core = radial(N, lambda q: clamp(1 - q / 0.22) ** 1.4).getchannel("A")
    img.alpha_composite(alpha_only(core, (255, 255, 255)))
    return down(img, 64)


BOMB = {"body": (74, 72, 84), "light": (178, 176, 196), "sym": (255, 236, 200)}


def make_bomb():
    """Iron bomb: a glossy dark sphere, a riveted band, a brass fuse cap with a spark (upper right) and a
    dark centre plate that keeps the UI's fuse number readable."""
    N = 128 * SS
    base = render_body(N // 2, BOMB, matte=False, seed=11).resize((N, N), Image.BICUBIC)
    out = base.copy()
    c = N / 2
    # Centre plate: dark recess with a light lower rim (the number sits here).
    plate = Image.new("L", (N, N), 0)
    R = N * 0.215
    ImageDraw.Draw(plate).ellipse([c - R, c - R + N * 0.02, c + R, c + R + N * 0.02], fill=255)
    rim = plate.filter(ImageFilter.MaxFilter(int(N * 0.03) | 1))
    out.alpha_composite(alpha_only(ImageChops.offset(rim, 0, int(N * 0.012)).point(lambda v: int(v * 0.55)), (190, 186, 205)))
    out.alpha_composite(alpha_only(plate.point(lambda v: int(v * 0.92)), (22, 20, 28)))
    # Rivets around the plate.
    rv = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(rv)
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        x, y = c + math.cos(a) * N * 0.30, c + N * 0.02 + math.sin(a) * N * 0.30
        r = N * 0.022
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    out.alpha_composite(alpha_only(rv.point(lambda v: int(v * 0.8)), (150, 148, 165)))
    # Fuse cap (brass) at the upper right, inside the silhouette.
    cap = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(cap)
    cx, cy = c + N * 0.235, c - N * 0.255
    pts = rotate_pts([(cx - N * 0.07, cy - N * 0.05), (cx + N * 0.07, cy - N * 0.05), (cx + N * 0.07, cy + N * 0.05),
                      (cx - N * 0.07, cy + N * 0.05)], math.pi / 4, cx, cy)
    d.polygon(pts, fill=255)
    out.alpha_composite(alpha_only(cap.filter(ImageFilter.MaxFilter(int(N * 0.016) | 1)), (40, 28, 12)))
    out.alpha_composite(alpha_only(cap, (214, 168, 74)))
    # Spark at the cap's tip: an orange-yellow star with a soft glow.
    sx, sy = cx + N * 0.06, cy - N * 0.06
    glow = Image.new("L", (N, N), 0)
    gr = N * 0.09
    ImageDraw.Draw(glow).ellipse([sx - gr, sy - gr, sx + gr, sy + gr], fill=255)
    glow = glow.filter(ImageFilter.GaussianBlur(N * 0.035))
    out.alpha_composite(alpha_only(glow.point(lambda v: int(v * 0.9)), (255, 150, 40)))
    star = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(star)
    for j in range(4):
        a = j * math.pi / 2 + math.pi / 4 * (j % 2)
        tip = (sx + N * 0.075 * math.cos(a), sy + N * 0.075 * math.sin(a))
        s1 = (sx + N * 0.018 * math.cos(a + math.pi / 2), sy + N * 0.018 * math.sin(a + math.pi / 2))
        s2 = (sx + N * 0.018 * math.cos(a - math.pi / 2), sy + N * 0.018 * math.sin(a - math.pi / 2))
        d.polygon([s1, tip, s2], fill=255)
    out.alpha_composite(alpha_only(star, (255, 236, 150)))
    # Keep the sphere's silhouette except where the spark glows past it.
    return down(out, 128)


def make_water():
    """Flooded-cell overlay: translucent blue water filling the cell slot, lighter wave lines, a bright
    surface edge at the top. Drawn over the orbs, under the held orb."""
    N = 64 * SS
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    body = Image.new("L", (N, N), 0)
    inset = N * 0.035
    ImageDraw.Draw(body).rounded_rectangle([inset, inset, N - inset, N - inset], radius=int(N * 0.12), fill=255)
    grad = Image.linear_gradient("L").resize((N, N))  # 0 top -> 255 bottom
    alpha = ImageChops.multiply(body, grad.point(lambda v: int(60 + v * 0.26)))
    img.alpha_composite(alpha_only(alpha, (40, 120, 210)))
    waves = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(waves)
    for k, y0 in enumerate((0.30, 0.55, 0.80)):
        pts = []
        for s in range(41):
            x = inset + (N - 2 * inset) * s / 40
            y = N * y0 + math.sin(s / 40 * math.pi * 3 + k * 1.3) * N * 0.025
            pts.append((x, y))
        d.line(pts, fill=150 - k * 30, width=int(N * 0.022))
    waves = ImageChops.multiply(waves.filter(ImageFilter.GaussianBlur(N * 0.006)), body)
    img.alpha_composite(alpha_only(waves, (190, 230, 255)))
    edge = Image.new("L", (N, N), 0)
    ImageDraw.Draw(edge).rounded_rectangle([inset, inset, N - inset, N - inset], radius=int(N * 0.12), outline=200, width=int(N * 0.03))
    edge = ImageChops.multiply(edge, grad.point(lambda v: 255 - v))
    img.alpha_composite(alpha_only(edge, (170, 225, 255)))
    return down(img, 64)


def make_tape():
    """Taped-cell overlay: a faint warm tint over the cell slot and two crossed strips of cloth tape (an X), so the orb under
    them stays readable. Drawn over the orbs, under the held orb."""
    N = 64 * SS
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    inset = N * 0.035
    tint = Image.new("L", (N, N), 0)
    ImageDraw.Draw(tint).rounded_rectangle([inset, inset, N - inset, N - inset], radius=int(N * 0.12), fill=70)
    img.alpha_composite(alpha_only(tint, (205, 190, 140)))
    for ang in (45, -45):
        strip = Image.new("RGBA", (int(N * 1.6), int(N * 0.13)), (0, 0, 0, 0))
        d = ImageDraw.Draw(strip)
        w, h = strip.size
        # Torn ends: a zig-zag on both short edges.
        pts = [(0, 0)]
        for k in range(1, 6):
            pts.append((w * 0.012 * (1 if k % 2 else -1) + w * 0.012, h * k / 6))
        pts.append((0, h))
        pts.append((w, h))
        for k in range(5, 0, -1):
            pts.append((w - w * 0.012 * (1 if k % 2 else -1) - w * 0.012, h * k / 6))
        pts.append((w, 0))
        d.polygon(pts, fill=(222, 206, 160, 205))
        d.rectangle([0, int(h * 0.12), w, int(h * 0.20)], fill=(246, 236, 200, 150))
        d.rectangle([0, int(h * 0.82), w, int(h * 0.90)], fill=(150, 130, 90, 120))
        for x in range(int(w * 0.04), int(w * 0.98), int(N * 0.06)):
            d.line([(x, 0), (x, h)], fill=(190, 170, 120, 60), width=max(1, int(N * 0.008)))
        strip = strip.rotate(ang, expand=True, resample=Image.BICUBIC)
        shadow = strip.getchannel("A").filter(ImageFilter.GaussianBlur(N * 0.012))
        sx, sy = (N - strip.width) // 2, (N - strip.height) // 2
        img.alpha_composite(alpha_only(shadow.point(lambda v: int(v * 0.45)), (40, 30, 10)), (sx + int(N * 0.01), sy + int(N * 0.02)))
        img.alpha_composite(strip, (sx, sy))
    # Keep it inside the cell slot.
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle([inset, inset, N - inset, N - inset], radius=int(N * 0.12), fill=255)
    img.putalpha(ImageChops.multiply(img.getchannel("A"), mask))
    return down(img, 64)


def make_spinner():
    """Spinner overlay: three curved arrows chasing each other round the cell, a pale-blue ring on a faint tint. Kept to the
    cell's edge so the orb inside stays readable. Drawn over the orbs, under the held orb."""
    N = 64 * SS
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    c = N / 2
    R = N * 0.43
    tint = Image.new("L", (N, N), 0)
    ImageDraw.Draw(tint).ellipse([c - R, c - R, c + R, c + R], fill=34)
    img.alpha_composite(alpha_only(tint, (120, 190, 255)))
    d = ImageDraw.Draw(img)
    w = int(N * 0.07)
    for k in range(3):
        start = k * 120 + 12
        end = start + 78
        d.arc([c - R, c - R, c + R, c + R], start, end, fill=(30, 40, 70, 235), width=w + int(N * 0.03))
        d.arc([c - R, c - R, c + R, c + R], start, end, fill=(150, 215, 255, 245), width=w)
        # Arrow head at the end of each arc.
        a = math.radians(end)
        tx, ty = c + R * math.cos(a), c + R * math.sin(a)
        tang = a + math.pi / 2
        hl = N * 0.11
        p1 = (tx + math.cos(tang) * hl, ty + math.sin(tang) * hl)
        p2 = (tx + math.cos(a) * hl * 0.8, ty + math.sin(a) * hl * 0.8)
        p3 = (tx - math.cos(a) * hl * 0.8, ty - math.sin(a) * hl * 0.8)
        d.polygon([p1, p2, p3], fill=(30, 40, 70, 235))
        shrink = 0.72
        q1 = (tx + math.cos(tang) * hl * shrink, ty + math.sin(tang) * hl * shrink)
        q2 = (tx + math.cos(a) * hl * 0.55, ty + math.sin(a) * hl * 0.55)
        q3 = (tx - math.cos(a) * hl * 0.55, ty - math.sin(a) * hl * 0.55)
        d.polygon([q1, q2, q3], fill=(190, 235, 255, 250))
    return down(img, 64)


HIDDEN = {"body": (58, 56, 74), "light": (150, 146, 182), "sym": (236, 232, 250)}


def sym_question(N):
    """A question mark, for the cover of a Hidden orb."""
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    cx = N / 2
    w = int(N * 0.075)
    r = N * 0.16
    cy = N * 0.40
    d.arc([cx - r, cy - r, cx + r, cy + r], 200, 90 + 360, fill=255, width=w)
    d.line([(cx, cy + r * 0.95), (cx, N * 0.62)], fill=255, width=w)
    d.ellipse([cx - w * 0.75, N * 0.70 - w * 0.75, cx + w * 0.75, N * 0.70 + w * 0.75], fill=255)
    return m


def make_hidden():
    N = 128 * SS
    base = render_body(N // 2, HIDDEN, matte=True, seed=23).resize((N, N), Image.BICUBIC)
    out = composite_symbol(base, sym_question(N), HIDDEN)
    return down(out, 128)


def make_cloud():
    """One cloud tile: a soft grey-white fill with lighter and darker puffs that wrap round the edges, so neighbouring tiles join
    into one cloud. Opaque enough that the orb under it cannot be read. Drawn over the orbs, under the held orb."""
    N = 64 * SS
    rnd = random.Random(31)
    img = Image.new("RGBA", (N, N), (196, 202, 214, 244))
    for layer, (col, count, rmin, rmax) in enumerate((((168, 176, 194, 120), 26, 0.10, 0.20),
                                                      ((236, 240, 248, 150), 30, 0.10, 0.22),
                                                      ((252, 253, 255, 130), 18, 0.06, 0.14))):
        puffs = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        d = ImageDraw.Draw(puffs)
        for _ in range(count):
            x, y = rnd.random() * N, rnd.random() * N
            r = N * (rmin + (rmax - rmin) * rnd.random())
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    d.ellipse([x + ox - r, y + oy - r, x + ox + r, y + oy + r], fill=col)
        img.alpha_composite(puffs.filter(ImageFilter.GaussianBlur(N * 0.035)))
    return down(img, 64)


def make_orb(name):
    N = 128 * SS
    pal = ORBS[name]
    base = render_body(N // 2, pal, matte=(name == "blight"), seed=7).resize((N, N), Image.BICUBIC)
    mask = SYMBOLS[name](N)
    out = composite_symbol(base, mask, pal)
    return down(out, 128)


# ---------------------------------------------------------------- effects

def radial(N, fn, color=(255, 255, 255)):
    img = Image.new("RGBA", (N, N), color + (0,))
    px = img.load()
    c = (N - 1) / 2
    for y in range(N):
        for x in range(N):
            d = math.hypot(x - c, y - c) / (N / 2)
            px[x, y] = color + (int(clamp(fn(d)) * 255),)
    return img


def make_glow():
    return radial(128, lambda d: (clamp(1 - d) ** 1.8) * 0.95 + (0.15 if d < 0.55 else 0) * clamp(1 - d / 0.55))


def make_ring():
    N = 128 * SS

    def f(d):
        ring = clamp(1 - abs(d - 0.86) / 0.07)
        halo = clamp(1 - abs(d - 0.86) / 0.16) * 0.35
        return max(ring ** 0.8, halo)
    return down(radial(N // 2, f), 128)


def make_flash():
    N = 128 * SS
    img = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(img)
    c = N / 2
    for k, (L, w) in enumerate(((0.49, 0.06), (0.30, 0.045))):
        for j in range(4):
            a = j * math.pi / 2 + (math.pi / 4 if k else 0)
            tip = (c + N * L * math.cos(a), c + N * L * math.sin(a))
            s1 = (c + N * w * math.cos(a + math.pi / 2), c + N * w * math.sin(a + math.pi / 2))
            s2 = (c + N * w * math.cos(a - math.pi / 2), c + N * w * math.sin(a - math.pi / 2))
            d.polygon([s1, tip, s2], fill=255 if k == 0 else 190)
    img = img.filter(ImageFilter.GaussianBlur(N * 0.006))
    core = radial(N, lambda q: clamp(1 - q / 0.42) ** 1.5).getchannel("A")
    img = ImageChops.lighter(img, core)
    return down(alpha_only(img), 128)


def make_spark():
    return radial(32, lambda d: clamp(1 - d) ** 1.6)


def make_shadow():
    N = 64
    img = Image.new("L", (N, N), 0)
    ImageDraw.Draw(img).ellipse([N * 0.12, N * 0.14, N * 0.88, N * 0.90], fill=170)
    img = img.filter(ImageFilter.GaussianBlur(N * 0.07))
    return alpha_only(img, (0, 0, 0))


def make_cell():
    N = 64 * SS
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    inset = N * 0.035
    # Outer bevel: darker rim, inner slot with a top shadow and a bottom highlight.
    d.rounded_rectangle([inset, inset, N - inset, N - inset], radius=int(N * 0.12), fill=(58, 52, 44, 255))
    d.rounded_rectangle([inset * 2.4, inset * 2.4, N - inset * 2.4, N - inset * 2.4], radius=int(N * 0.10), fill=(34, 30, 26, 255))
    px = img.load()
    rnd = random.Random(3)
    for y in range(N):
        for x in range(N):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            # Inner vignette: darker towards the centre-top, slight warm highlight bottom.
            fy = y / N
            k = 1.0 + 0.18 * (fy - 0.5) + rnd.uniform(-0.03, 0.03)
            px[x, y] = (int(clamp(r * k, 0, 255)), int(clamp(g * k, 0, 255)), int(clamp(b * k, 0, 255)), a)
    hl = Image.new("L", (N, N), 0)
    ImageDraw.Draw(hl).rounded_rectangle([inset, inset, N - inset, N - inset], radius=int(N * 0.12), outline=110, width=int(N * 0.012))
    hl = ImageChops.multiply(hl, Image.linear_gradient("L").resize((N, N)).point(lambda v: 255 - v))
    img.alpha_composite(alpha_only(hl, (200, 170, 110)))
    return down(img, 64)


def make_portrait_ring():
    N = 128 * SS
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    c = (N - 1) / 2
    R0, R1 = N * 0.44, N * 0.5
    for y in range(N):
        for x in range(N):
            dx, dy = x - c, y - c
            d = math.hypot(dx, dy)
            if R0 - 2 <= d <= R1:
                t = (d - R0) / (R1 - R0)
                # Metallic: bright on the top-left arc, dark bottom-right, with a groove.
                ang = (dx * -0.7 + dy * -0.7) / max(d, 1)
                shade = 0.55 + 0.45 * ang
                groove = 1 - 0.45 * clamp(1 - abs(t - 0.5) / 0.12)
                base = (214, 168, 74)
                col = tuple(clamp(v * (0.55 + 0.6 * shade) * groove, 0, 255) for v in base)
                a = clamp((d - (R0 - 2)) / 2) * clamp((R1 - d) / 2)
                px[x, y] = (int(col[0]), int(col[1]), int(col[2]), int(a * 255))
    return down(img, 128)


def make_badge():
    N = 64 * SS
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([N * 0.04, N * 0.04, N * 0.96, N * 0.96], fill=(176, 134, 52, 255))
    d.ellipse([N * 0.10, N * 0.10, N * 0.90, N * 0.90], fill=(70, 50, 22, 255))
    d.ellipse([N * 0.13, N * 0.13, N * 0.87, N * 0.87], fill=(26, 18, 14, 255))
    hl = Image.new("L", (N, N), 0)
    ImageDraw.Draw(hl).ellipse([N * 0.2, N * 0.14, N * 0.8, N * 0.5], fill=40)
    hl = hl.filter(ImageFilter.GaussianBlur(N * 0.05))
    img.alpha_composite(alpha_only(hl))
    return down(img, 64)


def make_pointer():
    N = 64 * SS
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    pts = [(0.18, 0.06), (0.18, 0.78), (0.36, 0.62), (0.50, 0.94), (0.64, 0.88), (0.50, 0.57), (0.74, 0.57)]
    pts = [(x * N, y * N) for x, y in pts]
    d.polygon(pts, fill=255)
    outline = m.filter(ImageFilter.MaxFilter(int(N * 0.06) | 1))
    img = alpha_only(outline, (30, 20, 8))
    fill = Image.new("RGBA", (N, N))
    fp = fill.load()
    for y in range(N):
        c = mix((255, 236, 170), (220, 160, 50), y / N)
        for x in range(N):
            fp[x, y] = (int(c[0]), int(c[1]), int(c[2]), 255)
    fill.putalpha(m)
    img.alpha_composite(fill)
    return down(img, 64)


def make_chevron():
    N = 32 * SS
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    # Points to the right.
    d.polygon([(N * 0.22, N * 0.10), (N * 0.86, N * 0.5), (N * 0.22, N * 0.90), (N * 0.40, N * 0.5)], fill=255)
    return down(alpha_only(m), 32)


def make_tick():
    """A check mark for a cleared stage (#64): a thick white tick over a slightly wider dark rim, so it reads on leather
    and on the light row tint alike. The UI tints it (SetVertexColor), which darkens the rim with it."""
    N = 32 * SS
    pts = [(N * 0.18, N * 0.54), (N * 0.40, N * 0.76), (N * 0.84, N * 0.24)]
    rim = Image.new("L", (N, N), 0)
    ImageDraw.Draw(rim).line(pts, fill=255, width=int(N * 0.24), joint="curve")
    rim = rim.filter(ImageFilter.GaussianBlur(SS * 0.6))
    core = Image.new("L", (N, N), 0)
    ImageDraw.Draw(core).line(pts, fill=255, width=int(N * 0.14), joint="curve")
    img = Image.new("RGBA", (N, N), (40, 26, 8, 0))
    img.putalpha(rim)
    img.alpha_composite(alpha_only(core))
    return down(img, 32)


def make_bar():
    W, H = 128, 16
    img = Image.new("RGBA", (W, H))
    px = img.load()
    for y in range(H):
        t = y / (H - 1)
        v = 255 if t < 0.45 else int(255 * (0.78 + 0.22 * (1 - t)))
        hl = 1.0 if 0.12 < t < 0.4 else 0.92
        for x in range(W):
            px[x, y] = (int(v * hl), int(v * hl), int(v * hl), 255)
    return img


def make_stage():
    N = 256
    img = Image.new("RGBA", (N, N))
    px = img.load()
    rnd = random.Random(11)
    noise = [[rnd.random() for _ in range(17)] for _ in range(17)]

    def vnoise(x, y):
        gx, gy = x / N * 16, y / N * 16
        x0, y0 = int(gx), int(gy)
        fx, fy = gx - x0, gy - y0
        a = noise[y0][x0] * (1 - fx) + noise[y0][x0 + 1] * fx
        b = noise[y0 + 1][x0] * (1 - fx) + noise[y0 + 1][x0 + 1] * fx
        return a * (1 - fy) + b * fy

    for y in range(N):
        for x in range(N):
            fy = y / N
            # Sky-to-ground gradient with a lit floor ellipse in the lower half.
            v = 0.55 - 0.25 * fy if fy < 0.62 else 0.30
            floor_q = math.hypot((x / N - 0.5) / 0.55, (fy - 0.80) / 0.16)
            if fy > 0.58:
                v += 0.32 * clamp(1 - floor_q) ** 0.8
            v *= 0.85 + 0.3 * vnoise(x, y)
            vig = math.hypot(x / N - 0.5, fy - 0.5) / 0.72
            v *= 1 - 0.55 * clamp(vig) ** 2
            c = int(clamp(v) * 255)
            px[x, y] = (c, c, c, 255)
    return img.filter(ImageFilter.GaussianBlur(0.6))


def make_hazard():
    """Boss WARNING band (#59): diagonal stripes, warning red and near-black, 16 px each, so the 64 px tile repeats seamlessly
    side by side (the period divides the width). A soft highlight along the top edge and a shade along the bottom."""
    W, H = 64 * SS, 32 * SS
    period = 32 * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    px = img.load()
    for y in range(H):
        for x in range(W):
            t = (x + y) % period
            # Anti-aliased edges: distance to the nearest stripe boundary, in supersampled pixels.
            d = min(t, period // 2 - t if t < period // 2 else t - period // 2, period - t)
            red = t < period // 2
            a = clamp(d / (SS * 0.75))
            c1, c2 = ((196, 22, 14), (34, 4, 2)) if red else ((34, 4, 2), (196, 22, 14))
            r, g, b = (c2[k] + (c1[k] - c2[k]) * (0.5 + 0.5 * a) for k in range(3))
            shade = 1.0 + 0.18 * (1 - y / (H * 0.25)) if y < H * 0.25 else (1.0 - 0.35 * (y - H * 0.75) / (H * 0.25) if y > H * 0.75 else 1.0)
            px[x, y] = (int(clamp(r * shade, 0, 255)), int(clamp(g * shade, 0, 255)), int(clamp(b * shade, 0, 255)), 255)
    return img.resize((64, 32), Image.LANCZOS)


def main():
    jobs = [(name, (lambda n=name: make_orb(n))) for name in ORBS]
    jobs += [
        ("bomb", make_bomb), ("lock", make_lock), ("plus", make_plus), ("water", make_water), ("hidden", make_hidden), ("cloud", make_cloud),
        ("tape", make_tape), ("spinner", make_spinner),
        ("glow", make_glow), ("ring", make_ring), ("flash", make_flash), ("spark", make_spark),
        ("dropshadow", make_shadow), ("cell", make_cell), ("portrait_ring", make_portrait_ring),
        ("badge", make_badge), ("pointer", make_pointer), ("chevron", make_chevron), ("tick", make_tick), ("bar", make_bar),
        ("stage", make_stage), ("hazard", make_hazard),
    ]
    only = set(sys.argv[1:])
    unknown = only - {name for name, _ in jobs}
    if unknown:
        print("unknown texture(s):", " ".join(sorted(unknown)))
        return 1
    for name, fn in jobs:
        if not only or name in only:
            save(fn(), name)


if __name__ == "__main__":
    sys.exit(main())
