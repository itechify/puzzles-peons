"""The Innkeeper's Ledger's wax seal (#73): the stamp that lands on each day of the ledger.

Writes PuzzlesPeons/Media/Ledger/seal.tga (32-bit uncompressed BGRA with alpha, the format the client reads) and its .png
twin for the emulator. A 128 x 128 blob of red sealing wax with a slightly ragged edge where it spread, a raised rim
pressed by the stamp, and an inn's tankard embossed in the middle, lit from the top left.

Usage (repo root): python -I tools/art/make_ledger.py
"""

import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_orbs import write_tga  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "PuzzlesPeons", "Media", "Ledger")
SS = 4
N = 128 * SS
SEED = 7301

WAX_DARK = (70, 4, 8)
WAX = (160, 20, 22)
WAX_LIGHT = (236, 92, 70)


def blob_mask():
    """The wax's outline: a circle whose radius wanders a little, as poured wax spreads."""
    rnd = random.Random(SEED)
    c = N / 2
    base = N * 0.43
    k = [(rnd.uniform(0.01, 0.035), rnd.uniform(0, math.tau), f) for f in (3, 5, 7, 11, 13)]
    pts = []
    for i in range(360):
        a = math.tau * i / 360
        r = base * (1 + sum(amp * math.sin(f * a + ph) for amp, ph, f in k))
        pts.append((c + r * math.cos(a), c + r * math.sin(a)))
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m.filter(ImageFilter.GaussianBlur(SS * 0.6))


def ring_mask(r_out, r_in):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    c = N / 2
    d.ellipse((c - r_out, c - r_out, c + r_out, c + r_out), fill=255)
    d.ellipse((c - r_in, c - r_in, c + r_in, c + r_in), fill=0)
    return m


def tankard_mask():
    """A foaming tankard, the inn's sign: the mug, its handle, three hoops and the foam over the brim."""
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    c = N / 2
    u = N / 128.0
    x0, x1 = c - 17 * u, c + 11 * u
    y0, y1 = c - 10 * u, c + 22 * u
    d.rounded_rectangle((x0, y0, x1, y1), radius=4 * u, fill=255)
    # The handle: a thick ring on the right side, its inside cut out again.
    d.ellipse((x1 - 6 * u, c - 6 * u, x1 + 16 * u, c + 16 * u), fill=255)
    d.ellipse((x1 - 1 * u, c - 1 * u, x1 + 10 * u, c + 10 * u), fill=0)
    d.rectangle((x0, y0, x1, y1), fill=255)
    # Foam: four bubbles over the brim.
    for bx, by, br in ((-13, -12, 7), (-4, -16, 8), (5, -13, 7), (11, -9, 5)):
        d.ellipse((c + (bx - br) * u, c + (by - br) * u, c + (bx + br) * u, c + (by + br) * u), fill=255)
    # The hoops are grooves cut across the mug.
    for gy in (-1, 8, 16):
        d.rectangle((x0, c + gy * u, x1, c + (gy + 1.6) * u), fill=0)
    return m.filter(ImageFilter.GaussianBlur(SS * 0.5))


def emboss(height, light=(-1, -1)):
    """A lit relief from a height map: brighter on slopes facing the light, darker away from it."""
    a = height.filter(ImageFilter.GaussianBlur(SS * 1.2))
    sx = ImageChops.subtract(a.transform(a.size, Image.AFFINE, (1, 0, light[0] * SS, 0, 1, light[1] * SS)), a, 1, 128)
    return sx


def main():
    rnd = random.Random(SEED + 1)
    shape = blob_mask()
    c = N / 2
    # Height: the wax dome, the raised rim the stamp pressed, the tankard raised in the middle.
    dome = Image.radial_gradient("L").resize((N, N)).point(lambda v: 255 - v)
    dome = ImageChops.multiply(dome, shape)
    rim = ring_mask(N * 0.33, N * 0.285).filter(ImageFilter.GaussianBlur(SS * 0.8))
    sign = tankard_mask()
    pressed = ImageChops.subtract(dome, ring_mask(N * 0.36, 0).point(lambda v: v * 0.25))
    height = ImageChops.add(ImageChops.add(pressed, rim.point(lambda v: v * 0.75)), sign.point(lambda v: v * 1.0))
    relief = emboss(height)

    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    rp, hp, sp = relief.load(), height.load(), shape.load()
    for y in range(N):
        for x in range(N):
            a = sp[x, y]
            if a == 0:
                continue
            light = (rp[x, y] - 128) / 128.0          # -1 .. 1
            dist = math.hypot(x - c, y - c) / (N * 0.45)
            base = 0.62 + 0.38 * (1 - dist) + 0.04 * rnd.uniform(-1, 1)
            t = max(0.0, min(1.0, base + light * 1.9))
            if t < 0.6:
                k = t / 0.6
                col = tuple(WAX_DARK[i] + (WAX[i] - WAX_DARK[i]) * k for i in range(3))
            else:
                k = (t - 0.6) / 0.4
                col = tuple(WAX[i] + (WAX_LIGHT[i] - WAX[i]) * k for i in range(3))
            px[x, y] = (int(col[0]), int(col[1]), int(col[2]), a)
    # A wet highlight on the top left of the dome.
    hl = Image.new("L", (N, N), 0)
    ImageDraw.Draw(hl).ellipse((c - N * 0.3, c - N * 0.34, c - N * 0.06, c - N * 0.2), fill=110)
    hl = ImageChops.multiply(hl.filter(ImageFilter.GaussianBlur(SS * 5)), shape)
    white = Image.new("RGBA", (N, N), (255, 226, 210, 0))
    white.putalpha(hl)
    img.alpha_composite(white)
    out = img.resize((128, 128), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True)
    write_tga(out, os.path.join(OUT, "seal.tga"))
    out.save(os.path.join(OUT, "seal.png"))
    print("wrote seal", out.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
