"""Shared painting kit for make_prize.py: masks, bevels, gradient maps, noise and a sphere shader.

Pillow only. Everything is deterministic: noise comes from seeded random.Random objects.
Conventions: an "L shade" is a greyscale image where 128 is the material's base tone; terms are added to it as
signed offsets around 128, and gradient_map() turns the result into colour through a material ramp.
"""

import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter


# ---------------------------------------------------------------- numbers

def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3 - 2 * t)


def norm3(v):
    n = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return (v[0] / n, v[1] / n, v[2] / n)


# ---------------------------------------------------------------- masks and images

def mask(size, fill=0):
    return Image.new("L", size, fill)


def draw(m):
    return ImageDraw.Draw(m)


def blur(m, r):
    return m.filter(ImageFilter.GaussianBlur(r)) if r > 0 else m.copy()


def grow(m, px):
    """Dilate (px > 0) or erode (px < 0) a mask by about |px| pixels."""
    if px == 0:
        return m.copy()
    k = int(abs(px)) * 2 + 1
    return m.filter(ImageFilter.MaxFilter(k) if px > 0 else ImageFilter.MinFilter(k))


def mul(a, b):
    return ImageChops.multiply(a, b)


def scale_l(m, f):
    return m.point(lambda v: int(clamp(v * f, 0, 255)))


def invert(m):
    return m.point(lambda v: 255 - v)


def sub(a, b):
    return ImageChops.subtract(a, b)


def lighter(a, b):
    return ImageChops.lighter(a, b)


def solid(size, color):
    return Image.new("RGBA", size, tuple(color[:3]) + (255,))


def tinted(m, color, alpha=1.0):
    """RGBA of one colour with mask m (times alpha) as its alpha."""
    img = Image.new("RGBA", m.size, tuple(int(c) for c in color[:3]) + (0,))
    img.putalpha(m if alpha == 1.0 else scale_l(m, alpha))
    return img


def paint(dst, rgb, m):
    """Composite an RGB(A) image onto dst through mask m."""
    src = rgb.convert("RGBA")
    a = src.getchannel("A")
    src.putalpha(mul(a, m))
    dst.alpha_composite(src)


def fill_shape(dst, m, color, alpha=1.0):
    dst.alpha_composite(tinted(m, color, alpha))


def clip_alpha(img, m):
    out = img.copy()
    out.putalpha(mul(out.getchannel("A"), m))
    return out


def down(img, size):
    if isinstance(size, int):
        size = (size, size)
    return img.resize(size, Image.LANCZOS)


def bleed(img, rounds=6):
    """Give fully transparent pixels the colour of their nearest visible neighbours, so bilinear filtering in the client
    doesn't pull dark fringes in at the edges. Alpha is unchanged."""
    rgba = img.convert("RGBA")
    a = rgba.getchannel("A")
    solid_mask = a.point(lambda v: 255 if v > 0 else 0)
    rgb = rgba.convert("RGB")
    # Premultiplied spread: blur colour*mask and mask, divide.
    acc = Image.new("RGB", rgb.size, (0, 0, 0))
    acc.paste(rgb, (0, 0), solid_mask)
    cov = solid_mask
    for k in range(rounds):
        r = 2 ** k
        acc_b = acc.filter(ImageFilter.BoxBlur(r))
        cov_b = cov.filter(ImageFilter.BoxBlur(r))
        # Where cov_b > 0, colour = acc_b / cov_b. Do the divide with point-wise channels.
        cb = cov_b.load()
        ab = acc_b.load()
        filled = Image.new("RGB", rgb.size)
        fp = filled.load()
        newcov = Image.new("L", rgb.size, 0)
        ncp = newcov.load()
        w, h = rgb.size
        for y in range(h):
            for x in range(w):
                c = cb[x, y]
                if c:
                    r_, g_, b_ = ab[x, y]
                    s = 255.0 / c
                    fp[x, y] = (min(255, int(r_ * s)), min(255, int(g_ * s)), min(255, int(b_ * s)))
                    ncp[x, y] = 255
        # Keep the original colours where we had them.
        filled.paste(rgb, (0, 0), solid_mask)
        acc = Image.new("RGB", rgb.size, (0, 0, 0))
        acc.paste(filled, (0, 0), newcov)
        cov = newcov
        if k == rounds - 1:
            rgb = filled
    out = rgb.convert("RGBA")
    out.putalpha(a)
    return out


# ---------------------------------------------------------------- shading terms (signed around 128)

def flat(size, v=128):
    return Image.new("L", size, int(v))


def add_signed(base, term, weight=1.0):
    """base + weight * (term - 128)."""
    if weight != 1.0:
        term = term.point(lambda v: int(clamp(128 + (v - 128) * weight, 0, 255)))
    return ImageChops.add(base, term, 1.0, -128)


def offset(m, dx, dy):
    """Shift without wrap-around (fills with 0)."""
    out = Image.new("L", m.size, 0)
    out.paste(m, (int(round(dx)), int(round(dy))))
    return out


def bevel(m, radius, strength=1.0, light=(-0.6, -0.8), soft=0.0):
    """Emboss shading of mask m: 128 on flats, bright on edges facing the light, dark on the others.
    radius is the bevel width in pixels; strength scales the contrast."""
    h = blur(m, radius)
    if soft:
        h = blur(h, soft)
    lx, ly = light
    d = max(1.0, radius * 0.35)
    a = offset(h, lx * d, ly * d)    # h(p - L*d)
    b = offset(h, -lx * d, -ly * d)  # h(p + L*d)
    # Brighter where the height rises toward the light: h(p + L) > h(p - L) means the slope faces away... sample
    # convention: light comes FROM direction `light`, so a surface facing it has h decreasing toward the light.
    k = strength * 2.2
    return ImageChops.subtract(a, b, 1.0 / k if k else 1.0, 128)


def vgrad(size, top, bottom, y0=0.0, y1=1.0):
    """Vertical L gradient from value `top` at fraction y0 to `bottom` at y1."""
    w, h = size
    col = Image.new("L", (1, h))
    p = col.load()
    for y in range(h):
        t = clamp((y / max(1, h - 1) - y0) / max(1e-6, (y1 - y0)))
        p[0, y] = int(top + (bottom - top) * t)
    return col.resize(size)


def hgrad(size, left, right, x0=0.0, x1=1.0):
    w, h = size
    row = Image.new("L", (w, 1))
    p = row.load()
    for x in range(w):
        t = clamp((x / max(1, w - 1) - x0) / max(1e-6, (x1 - x0)))
        p[x, 0] = int(left + (right - left) * t)
    return row.resize(size)


def profile_h(size, x0, x1, fn):
    """L image whose columns between x0 and x1 follow fn(u) (u 0..1 across the span, returns 0..255)."""
    w, h = size
    row = Image.new("L", (w, 1), 128)
    p = row.load()
    for x in range(w):
        u = (x - x0) / max(1e-6, (x1 - x0))
        p[x, 0] = int(clamp(fn(clamp(u)), 0, 255))
    return row.resize(size)


def profile_v(size, y0, y1, fn):
    w, h = size
    col = Image.new("L", (1, h), 128)
    p = col.load()
    for y in range(h):
        u = (y - y0) / max(1e-6, (y1 - y0))
        p[0, y] = int(clamp(fn(clamp(u)), 0, 255))
    return col.resize(size)


def value_noise(size, cells, seed, octaves=3, amp=1.0):
    """Smooth noise in 0..255 around 128 (amp 1.0 spans about +-60)."""
    w, h = size
    rnd = random.Random(seed)
    acc = Image.new("L", size, 128)
    a = amp
    c = cells
    for _ in range(octaves):
        small = Image.new("L", (c + 1, c + 1))
        small.putdata([int(128 + (rnd.random() - 0.5) * 120 * a) for _ in range((c + 1) * (c + 1))])
        big = small.resize((w, h), Image.BICUBIC)
        acc = add_signed(acc, big, 1.0)
        a *= 0.5
        c *= 2
    return acc


def grain(size, seed, amount=10):
    """Fine per-pixel grain around 128."""
    rnd = random.Random(seed)
    w, h = size
    g = Image.new("L", size)
    g.putdata([int(128 + (rnd.random() - 0.5) * 2 * amount) for _ in range(w * h)])
    return g


def ao(m, radius, strength=1.0):
    """Ambient occlusion inside mask m from its edges: dark (low) near the edge, 128 in the open."""
    inner = blur(m, radius)
    # inner is 255 deep inside, lower near edges. Map 255 -> 128, 128 -> 128 - 64*strength.
    return inner.point(lambda v: int(clamp(128 - (255 - v) * 0.5 * strength, 0, 255)))


def contact_shadow(size, m, dx, dy, radius, opacity):
    """Soft shadow L (alpha) of mask m, offset."""
    s = offset(m, dx, dy)
    return scale_l(blur(s, radius), opacity)


# ---------------------------------------------------------------- gradient maps (materials)

def ramp(stops):
    """256-entry RGB list from [(pos 0..255, (r, g, b)), ...]."""
    stops = sorted(stops)
    out = []
    for v in range(256):
        if v <= stops[0][0]:
            out.append(stops[0][1])
            continue
        if v >= stops[-1][0]:
            out.append(stops[-1][1])
            continue
        for k in range(len(stops) - 1):
            p0, c0 = stops[k]
            p1, c1 = stops[k + 1]
            if p0 <= v <= p1:
                t = (v - p0) / max(1e-6, p1 - p0)
                t = t * t * (3 - 2 * t)
                out.append(tuple(int(c0[i] + (c1[i] - c0[i]) * t) for i in range(3)))
                break
    return out


def gradient_map(shade, stops):
    lut = ramp(stops)
    r = shade.point([c[0] for c in lut])
    g = shade.point([c[1] for c in lut])
    b = shade.point([c[2] for c in lut])
    return Image.merge("RGB", (r, g, b)).convert("RGBA")


# Material ramps. 128 is the base tone, 200+ highlights, 240+ specular.
BRASS = [(0, (22, 12, 4)), (50, (66, 38, 10)), (95, (128, 82, 24)), (128, (176, 124, 42)), (160, (214, 166, 66)),
         (190, (240, 204, 110)), (220, (255, 236, 168)), (245, (255, 252, 228)), (255, (255, 255, 255))]
BRASS_DARK = [(0, (14, 8, 2)), (60, (48, 28, 8)), (128, (120, 80, 26)), (180, (196, 148, 60)), (225, (246, 216, 134)),
              (255, (255, 248, 220))]
GREEN = [(0, (6, 14, 6)), (50, (16, 36, 14)), (95, (30, 66, 24)), (128, (46, 94, 32)), (160, (70, 126, 44)),
         (195, (112, 166, 66)), (225, (170, 210, 112)), (255, (230, 248, 196))]
GREEN_DEEP = [(0, (4, 10, 6)), (60, (12, 30, 14)), (128, (26, 60, 26)), (180, (52, 104, 44)), (230, (120, 176, 90)),
              (255, (200, 236, 170))]
IRON = [(0, (6, 6, 8)), (60, (24, 22, 24)), (128, (52, 48, 48)), (180, (92, 86, 82)), (225, (160, 152, 140)),
        (255, (232, 226, 214))]
RED = [(0, (20, 2, 2)), (60, (70, 8, 6)), (128, (150, 28, 18)), (175, (204, 60, 36)), (215, (246, 124, 84)),
       (240, (255, 206, 176)), (255, (255, 255, 255))]
LEATHER = [(0, (10, 6, 3)), (90, (34, 22, 12)), (128, (52, 34, 18)), (180, (86, 58, 32)), (255, (150, 110, 70))]
COPPER = [(0, (20, 8, 4)), (60, (72, 30, 14)), (128, (150, 72, 38)), (180, (206, 120, 72)), (225, (246, 186, 140)),
          (255, (255, 240, 224))]


def material(m, stops, shade):
    """RGBA: gradient-mapped shade, clipped to mask m."""
    img = gradient_map(shade, stops)
    img.putalpha(m)
    return img


# ---------------------------------------------------------------- sphere shader (capsules, knob, bulbs)

def env_chrome(r, floor):
    """Environment colour seen along a reflected ray r (y up): a soft sky with a bright window to the upper left,
    a dark horizon band just above the equator and a warm floor. Values 0..1 per channel."""
    rx, ry = r[0], r[1]
    h = 0.30  # horizon height in reflected-ray space; above the equator, as on a real chrome ball
    if ry > h:
        t = smoothstep(h, 0.95, ry)
        sky = mix((0.46, 0.50, 0.58), (0.86, 0.88, 0.92), t)
        win = clamp(1 - math.hypot((rx + 0.45) / 0.42, (ry - 0.80) / 0.30)) ** 0.7
        return mix(sky, (1.0, 1.0, 1.0), win * 0.85)
    if ry > h - 0.16:
        t = smoothstep(h - 0.16, h, ry)
        return mix((0.06, 0.06, 0.07), (0.30, 0.32, 0.36), t)
    t = smoothstep(h - 0.16, -0.9, ry)
    return mix((0.14, 0.12, 0.10), floor, t)


def render_sphere(N, shader, R=None, cx=None, cy=None):
    """Calls shader(nx, ny, nz, px, py) -> (r, g, b, a 0..1) for every pixel inside a circle; returns RGBA N x N.
    n is the view-space normal (y up), (px, py) the unit-disc position (y down)."""
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    cx = (N - 1) / 2 if cx is None else cx
    cy = (N - 1) / 2 if cy is None else cy
    R = N * 0.5 if R is None else R
    edge = 1.5 / R
    for y in range(N):
        dy = (y - cy) / R
        if abs(dy) > 1.0:
            continue
        for x in range(N):
            dx = (x - cx) / R
            d2 = dx * dx + dy * dy
            if d2 > 1.0:
                continue
            nz = math.sqrt(max(0.0, 1 - d2))
            r, g, b, a = shader(dx, -dy, nz, dx, dy)
            d = math.sqrt(d2)
            cov = clamp((1.0 - d) / edge)
            px[x, y] = (int(clamp(r, 0, 1) * 255), int(clamp(g, 0, 1) * 255), int(clamp(b, 0, 1) * 255),
                        int(clamp(a * cov, 0, 1) * 255))
    return img


def rot_x(v, a):
    c, s = math.cos(a), math.sin(a)
    return (v[0], v[1] * c - v[2] * s, v[1] * s + v[2] * c)


def rot_z(v, a):
    c, s = math.cos(a), math.sin(a)
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c, v[2])


KEY = norm3((-0.5, 0.62, 0.62))     # key light: upper left, toward the viewer
RIM = norm3((0.75, 0.2, -0.45))     # rim light: behind, right
VIEW = (0.0, 0.0, 1.0)


def reflect(n):
    # r = 2(n.v)n - v with v = (0, 0, 1)
    d = n[2]
    return (2 * d * n[0], 2 * d * n[1], 2 * d * n[2] - 1)


CAPSULE_PALETTES = {
    # top: tint of the upper half, bot: lower half; env tint multiplies the chrome environment; rim colour.
    "silver": {"top": (0.92, 0.94, 0.98), "bot": (0.70, 0.74, 0.82), "rim": (0.70, 0.86, 1.0), "floor": (0.46, 0.46, 0.50),
               "seam": (0.16, 0.18, 0.22), "spec": (1.0, 1.0, 1.0)},
    "gold":   {"top": (1.0, 0.84, 0.36), "bot": (0.86, 0.66, 0.26), "rim": (1.0, 0.86, 0.46), "floor": (0.96, 0.86, 0.66),
               "seam": (0.26, 0.13, 0.03), "spec": (1.0, 0.98, 0.86)},
}


def capsule_shader(pal, tilt=0.35, spin=0.0, part=None, emblem=None):
    """A two-part metallic plastic ball. tilt leans the seam toward the viewer (radians), spin rolls it in the screen
    plane. part None draws the whole capsule, "top" or "bottom" only that half (with its open rim visible)."""
    top_c, bot_c, rim_c, seam_c, spec_c = pal["top"], pal["bot"], pal["rim"], pal["seam"], pal["spec"]
    floor = pal["floor"]

    def shade(nx, ny, nz, px, py):
        n = (nx, ny, nz)
        # Local frame: undo spin and tilt so the seam is local y = 0.
        loc = rot_x(rot_z(n, -spin), -tilt)
        ly = loc[1]
        is_top = ly > 0
        if part == "top" and not is_top:
            return (0, 0, 0, 0)
        if part == "bottom" and is_top:
            return (0, 0, 0, 0)
        base = top_c if is_top else bot_c
        # Metallic: environment reflection tinted by the base colour, plus some diffuse.
        r = reflect(n)
        env = env_chrome(r, floor)
        diff = clamp(n[0] * KEY[0] + n[1] * KEY[1] + n[2] * KEY[2])
        col = [base[i] * (0.10 + 0.22 * diff) + base[i] * env[i] * 0.80 for i in range(3)]
        # Soft bounce light from below (warm floor).
        bounce = clamp(-ny) ** 2 * 0.18
        col = [col[i] + base[i] * bounce for i in range(3)]
        # Fresnel darkening at the silhouette, then a coloured rim light on the right.
        fres = (1 - nz) ** 2.2
        col = [c * (1 - 0.45 * fres) for c in col]
        rim = clamp(n[0] * RIM[0] + n[1] * RIM[1] + 0.25) ** 3 * smoothstep(0.35, 0.95, 1 - nz)
        col = [col[i] + rim_c[i] * rim * 0.75 for i in range(3)]
        # Seam: a dark groove with a lit lip on each side.
        sd = abs(ly)
        groove = 1 - smoothstep(0.012, 0.030, sd)
        lip = smoothstep(0.026, 0.040, sd) * (1 - smoothstep(0.040, 0.075, sd))
        lip_light = clamp(0.5 + (0.9 if is_top else -0.4) * ny + 0.3 * nz)
        col = [col[i] * (1 - 0.85 * groove) + seam_c[i] * 0.3 * groove for i in range(3)]
        col = [col[i] + 0.28 * lip * lip_light * (1.0 if is_top else 0.55) for i in range(3)]
        # Emblem: a raised coin stamp on the top half's front (big capsules only).
        if emblem and is_top:
            ex, ey = loc[0], loc[1]
            # Project onto the front of the local sphere: a disc around local (0, 0.46, z>0).
            if loc[2] > 0:
                q = math.hypot(ex / 0.26, (ey - 0.50) / 0.26)
                if q < 1.0:
                    ring = smoothstep(0.78, 0.86, q) * (1 - smoothstep(0.92, 1.0, q))
                    inner = 1 - smoothstep(0.70, 0.80, q)
                    col = [col[i] * (1 - 0.18 * inner) for i in range(3)]
                    col = [col[i] + 0.22 * ring * clamp(0.4 + ny) for i in range(3)]
                    col = [col[i] * (1 - 0.35 * smoothstep(0.92, 1.0, q)) for i in range(3)]
                    u, v = ex / 0.26, (ey - 0.50) / 0.26
                    g = emblem(u, v)
                    if g:
                        # Raised star: a lit upper-left bevel, a dark lower-right bevel, a slightly brighter face.
                        e = 0.10
                        lit_edge = 1 - emblem(u - e, v + e)
                        dark_edge = 1 - emblem(u + e, v - e)
                        col = [col[i] * (1.12 - 0.5 * dark_edge) + 0.06 + 0.32 * lit_edge for i in range(3)]
        # Specular: a sharp hot spot and a broad soft sheen (key light), plus a small window glint.
        h = norm3((KEY[0], KEY[1], KEY[2] + 1))
        nh = clamp(n[0] * h[0] + n[1] * h[1] + n[2] * h[2])
        sp = nh ** 90 * 1.1 + nh ** 14 * 0.22
        col = [col[i] + spec_c[i] * sp for i in range(3)]
        # Secondary glint lower right (a reflection of the room light).
        g2 = clamp(1 - math.hypot((px - 0.42) / 0.10, (py - 0.48) / 0.06)) ** 1.5 * 0.35
        col = [c + g2 for c in col]
        return (col[0], col[1], col[2], 1.0)
    return shade


def interior_shader(pal):
    """The inside of an opened half, seen through its rim: a darker, softly lit cup."""
    base = pal["bot"]

    def shade(nx, ny, nz, px, py):
        # Concave: light from the top left lands on the far (lower right) inner wall.
        diff = clamp(-nx * KEY[0] - ny * KEY[1] + 0.2 * nz)
        c = [base[i] * (0.22 + 0.50 * diff) for i in range(3)]
        return (c[0], c[1], c[2], 1.0)
    return shade
