"""Generates the art for Gizzik's Prize-o-Matic, the goblin prize machine on Recruit > Draw (issue #55).

Run from the repo root:  python -I tools/art/make_prize.py [name ...]
(names limit the run to those layers, e.g. "body crank_arm"; no names = all of them; a full run takes about 40 s)
Then python -I tools/art/prize_drafts.py renders the draft composites into _scratch/prize-drafts/.

Writes PuzzlesPeons/Media/Prize/*.tga (32-bit uncompressed BGRA, bottom-left origin, power-of-two sizes, the
format make_orbs.py writes and the client reads) and a .png twin of each for the browser emulator.
Pillow is the only dependency (helpers in prize_kit.py). The output is deterministic: noise comes from seeded
random.Random objects, and two runs give byte-identical files.

The sign lettering uses the client's Friz Quadrata font. Generation needs fonts/frizqt__.ttf from the client,
looked up in $PP_CLIENT_FONTS, then tools/emulator/client-art/fonts/ (filled by the extraction tools; gitignored).
The script stops with an error if the font is missing; it never falls back to another font.

COORDINATES. Every machine layer shares the body's texel density: 1 texel of any layer = 1 body texel. Draw the
machine at scale s: each layer at (its texture size)*s, placed at (body point)*s from the machine origin (the body's
top left). Points below are (x, y) in body texels, y down. The machine runs from y = 4 (nameplate) to y = 662 (ground
shadow); at rest it spans x = 40..407, and mid-pull the knob reaches x = 494. The drafts use s = 0.9 in the 538 px
wide window (about 600 px tall, filling the Draw tab); s = 0.51 would give the 340 px machine of the brief.

Rotations are clockwise on screen. In WoW that is a negative SetRotation angle. Every rotating layer has its pivot
at the texture centre and no baked directional shadow or off-centre highlight.

Layer             Size     Blend  Anchor / pivot (body texels)         Notes
body              512x512  BLEND  top left (0, 0)                      sign, ticker, posts, dome glass, dome cap and
                                                                       collar, cabinet top (coin plate, porthole,
                                                                       dial bezel, crank bracket). The dome's inside is
                                                                       see-through: draw dome_pile UNDER the body.
body_low          512x256  BLEND  top left (0, 512)                    cabinet bottom: tray mouth, patch, dent, plinth,
                                                                       feet, ground shadow. Joins body seamlessly.
dome_pile         256x256  BLEND  centre (232, 254) = dome centre      dome interior with the settled capsule pile
                                                                       (4 gold in 53, near the 10% odds), glass tint
                                                                       and lens warp baked in. Dome radius 112; the
                                                                       layer is clipped at 114.5. To jiggle it while
                                                                       the machine shakes, ROTATE it a few degrees
                                                                       about the dome centre; don't translate it,
                                                                       or its edge shows past the glass outline.
lights_a          512x128  ADD    top left (0, 0)                      12 lit sign bulbs, even ones (chaser A)
lights_b          512x128  ADD    top left (0, 0)                      the other 12 (chaser B); alternate A and B
sign_glow         512x128  ADD    top left (0, 0)                      warm halo round PRIZE-O-MATIC while lit
crank_arm         256x256  BLEND  centre = HUB (390, 452)              lever pointing straight up at rest; the pull
                                                                       turns it 180 degrees clockwise (SetRotation
                                                                       (-pi * t)). For a shadow, draw a copy tinted
                                                                       black at alpha 0.35, offset (+4, +5)*s.
crank_knob        64x64    BLEND  centre = arm tip                     never rotated (its highlight stays top left).
                                                                       Tip = HUB + 88*(sin a, -cos a), a = pull angle
                                                                       clockwise from up (0 at rest, pi pulled).
crank_hub         64x64    BLEND  centre = HUB (390, 452)              cap drawn over the arm's pivot
dial_face         128x128  BLEND  centre = DIAL (308, 448)             luck dial, face radius 38: 15 ticks on a 240
                                                                       degree arc, tick 0 lower left, tick 14 (the gold
                                                                       capsule pip) lower right
dial_needle       128x128  BLEND  centre = DIAL (308, 448) = pivot     points at tick 0 at rotation 0; for tick k turn
                                                                       it k * 240/14 degrees clockwise. No baked shadow
                                                                       (copy tinted black, alpha 0.4, offset (+1, +2)*s)
tray_lip          128x64   BLEND  top left TRAY_LIP_AT (168, 540)      the tray's front lip; draw it over a capsule
                                                                       resting at TRAY (232, 566). A capsule drops in
                                                                       from under the chute flap at EXIT (232, 532).
capsule_silver    256x256  BLEND  centre                               the big capsule, diameter 216, star stamp
capsule_gold      256x256  BLEND  centre
capsule_*_top     256x256  BLEND  centre                               lid half on the same canvas as the whole one
capsule_*_bottom  256x256  BLEND  centre                               cup half with its open rim and inner glow.
                                                                       Swap whole -> halves under a glow flash.
capsule_*_sm      64x64    BLEND  centre                               small capsule (diameter 44) for chute and tray
rays              512x512  ADD    centre                               16 soft rays (tint; rotate slowly)
glow              256x256  ADD    centre                               soft white halo (tint)
sparkle           64x64    ADD    centre                               four-point twinkle (tint)
new_banner        256x128  BLEND  centre                               "NEW!" plaque on a red ribbon
stage             512x512  BLEND  stretched over the reveal area       opaque: green curtains, valance, spotlight,
                                                                       boards; the floor line is at 72% of its height
star              64x64    BLEND  centre                               bevelled gold rarity star (added in step 2)
"""

import math
import os
import random
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont  # noqa: E402

from prize_kit import (  # noqa: E402
    BRASS, BRASS_DARK, CAPSULE_PALETTES, GREEN, GREEN_DEEP, IRON, RED,
    add_signed, ao, bevel, bleed, blur, capsule_shader, clamp, down, draw, flat, grow, interior_shader, invert, mask,
    material, mix, mul, offset, paint, profile_h, profile_v, render_sphere, scale_l, smoothstep, sub, tinted, value_noise,
    vgrad, grain, lighter, clip_alpha, fill_shape,
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "PuzzlesPeons", "Media", "Prize")

S = 2  # working supersample for the machine layers

# ---------------------------------------------------------------- machine geometry (body texels)

CX = 232                     # machine centre line
BODY_H = 768                 # body (512x512) + body_low (512x256) stacked
SIGN = (40, 18, 424, 102)    # marquee panel box
TICKER = (100, 102, 364, 126)  # dark strip under the sign where the UI writes the quip
DOME = (232, 254, 112)       # centre x, y, radius of the glass
POSTS = (100, 364)
CAB_TOP, CAB_BOT = 380, 604
CAB_X_TOP, CAB_X_BOT = (100, 364), (88, 376)
FLOOR = 646                  # where the feet stand
PLATE = (114, 404, 194, 494)  # coin slot plate
PORT = (232, 424, 18)        # porthole centre and radius
DIAL = (308, 448)            # luck dial centre
DIAL_R = 38                  # face radius
DIAL_SWEEP = 240             # degrees from tick 0 to tick 14
TRAY_HOOD = (506, 590)       # top and bottom of the tray's brass hood
TRAY = (232, 566)            # a capsule resting in the tray (centre)
EXIT = (232, 532)            # where a capsule appears under the chute flap
TRAY_LIP_AT = (168, 540)     # tray_lip top left
HUB = (390, 452)             # crank pivot
ARM = 88                     # hub to knob centre

# Lit bulbs: positions along the sign frame (computed once, shared by body and lights).


def font_path():
    cands = []
    if os.environ.get("PP_CLIENT_FONTS"):
        cands.append(os.path.join(os.environ["PP_CLIENT_FONTS"], "frizqt__.ttf"))
    cands.append(os.path.join(ROOT, "tools", "emulator", "client-art", "fonts", "frizqt__.ttf"))
    for c in cands:
        if os.path.isfile(c):
            return c
    sys.exit("make_prize: the client font frizqt__.ttf was not found (looked in: %s). Set PP_CLIENT_FONTS to the "
             "client-art fonts folder." % ", ".join(cands))


FONT = None


def font(px):
    global FONT
    if FONT is None:
        FONT = font_path()
    return ImageFont.truetype(FONT, int(px))


# ---------------------------------------------------------------- output (same TGA format as make_orbs.py)

def write_tga(img, path):
    """32-bit uncompressed true-colour TGA, bottom-left origin, 8 alpha bits."""
    img = img.convert("RGBA")
    w, h = img.size
    assert w & (w - 1) == 0 and h & (h - 1) == 0, "power-of-two size required: %s" % (img.size,)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    rows = []
    px = img.tobytes()
    for y in range(h - 1, -1, -1):
        row = bytearray(px[y * w * 4:(y + 1) * w * 4])
        row[0::4], row[2::4] = row[2::4], row[0::4]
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
    img = bleed(img)
    write_tga(img, os.path.join(OUT, name + ".tga"))
    img.save(os.path.join(OUT, name + ".png"))
    print("wrote", name, img.size)


# ---------------------------------------------------------------- small helpers (working scale)

def P(v):
    return v * S


def PW(v):
    return max(1, int(round(v * S)))


def box(b):
    return [P(b[0]), P(b[1]), P(b[2]), P(b[3])]


def circle(m, cx, cy, r, fill=255):
    draw(m).ellipse([P(cx - r), P(cy - r), P(cx + r), P(cy + r)], fill=fill)


def shade_part(m, base=128, bev=6, bev_k=1.0, top=24, bottom=-24, noise=None, ao_r=0, ao_k=0.0, extra=()):
    """Standard shade for a flat part: base tone, bevel, a top-to-bottom light falloff inside the part's own box,
    optional noise and edge occlusion."""
    size = m.size
    bb = m.getbbox() or (0, 0, size[0], size[1])
    sh = flat(size, base)
    if bev:
        sh = add_signed(sh, bevel(m, P(bev), bev_k))
    if top or bottom:
        g = profile_v(size, bb[1], bb[3], lambda u: 128 + top + (bottom - top) * u)
        sh = add_signed(sh, g)
    if noise is not None:
        sh = add_signed(sh, noise)
    if ao_r:
        sh = add_signed(sh, ao(m, P(ao_r), ao_k))
    for t in extra:
        sh = add_signed(sh, t)
    return sh


def part(canvas, m, stops, outline=2, outline_col=(18, 10, 4), shadow=None, **kw):
    """Paint mask m with material `stops`: a dark painted outline, an optional soft drop shadow, then the shaded fill."""
    if shadow:
        dx, dy, r, a = shadow
        canvas.alpha_composite(tinted(scale_l(blur(offset(m, P(dx), P(dy)), P(r)), a), (0, 0, 0)))
    if outline:
        canvas.alpha_composite(tinted(grow(m, P(outline) // 2 + 1), outline_col, 0.92))
    canvas.alpha_composite(material(m, stops, shade_part(m, **kw)))


def cyl_profile(u):
    """Brass tube across its width (u 0..1): dark edge, hot band, dip, rim light."""
    if u < 0.08:
        return 60 + u / 0.08 * 80
    if u < 0.30:
        return 140 + smoothstep(0.08, 0.30, u) * 105
    if u < 0.62:
        return 245 - smoothstep(0.30, 0.62, u) * 160
    if u < 0.86:
        return 85 + smoothstep(0.62, 0.86, u) * 80
    return 165 - smoothstep(0.86, 1.0, u) * 110


def text_mask(size, text, px, cx, cy, track=0.0):
    """L mask of text centred at (cx, cy) in working pixels, with optional letter tracking (fraction of px)."""
    f = font(px)
    m = mask(size)
    d = draw(m)
    widths = [d.textlength(ch, font=f) for ch in text]
    total = sum(widths) + track * px * (len(text) - 1)
    asc, desc = f.getmetrics()
    x = cx - total / 2
    y = cy - (asc * 0.72) / 2 - (asc - asc * 0.72)  # centre on cap height
    for ch, w in zip(text, widths):
        d.text((x, y), ch, font=f, fill=255)
        x += w + track * px
    return m


def lettering(canvas, m, fill_stops=BRASS, outline=3.0, shadow=(2, 3, 2.5, 0.8), bev=2.2, base=150, top=50, bottom=-40,
              outline_col=(20, 8, 2)):
    """Bevelled gold letters with a dark outline and a drop shadow (WoW title style). Sizes in body texels."""
    o = grow(m, int(P(outline)))
    o = blur(o, P(0.5))
    dx, dy, r, a = shadow
    canvas.alpha_composite(tinted(scale_l(blur(offset(o, P(dx), P(dy)), P(r)), a), (0, 0, 0)))
    canvas.alpha_composite(tinted(o, outline_col))
    sh = shade_part(m, base=base, bev=bev, bev_k=1.6, top=top, bottom=bottom)
    canvas.alpha_composite(material(m, fill_stops, sh))


def rivet(canvas, x, y, r=3.2, stops=BRASS):
    W = canvas.size
    m = mask(W)
    circle(m, x, y, r)
    shadow = blur(offset(m, P(0.8), P(1.2)), P(1.0))
    canvas.alpha_composite(tinted(scale_l(shadow, 0.7), (0, 0, 0)))
    # A dome: radial shade, lit top left.
    rr = P(r)
    img = Image.new("L", (int(rr * 2 + 4), int(rr * 2 + 4)), 0)
    pp = img.load()
    c = rr + 2
    for yy in range(img.size[1]):
        for xx in range(img.size[0]):
            dx, dy = (xx - c) / rr, (yy - c) / rr
            d2 = dx * dx + dy * dy
            if d2 <= 1:
                nz = math.sqrt(1 - d2)
                lit = clamp(-0.55 * dx - 0.65 * dy + 0.55 * nz)
                spec = clamp(1 - math.hypot(dx + 0.35, dy + 0.4) / 0.32) ** 2
                pp[xx, yy] = int(clamp(40 + lit * 190 + spec * 80, 0, 255))
    sh = flat(W, 0)
    sh.paste(img, (int(P(x) - c), int(P(y) - c)))
    canvas.alpha_composite(material(m, stops, sh))


def screw(canvas, x, y, r=3.6, ang=0.6):
    rivet(canvas, x, y, r, BRASS_DARK)
    m = mask(canvas.size)
    ca, sa = math.cos(ang), math.sin(ang)
    L = P(r) * 0.8
    draw(m).line([(P(x) - ca * L, P(y) - sa * L), (P(x) + ca * L, P(y) + sa * L)], fill=255, width=max(2, int(P(0.9))))
    canvas.alpha_composite(tinted(m, (30, 18, 6), 0.9))


def bulb_positions():
    """Chaser bulbs around the marquee frame, clockwise from the top left. Returns [(x, y)] in body texels."""
    x0, y0, x1, y1 = SIGN
    pts = []
    inset = 7
    # Top edge, leaving the nameplate gap in the middle.
    top = [x0 + 18 + k * 29.4 for k in range(13)]
    for x in top:
        if abs(x - CX) > 70:
            pts.append((x, y0 + inset))
    # Right side.
    for k in range(1, 3):
        pts.append((x1 - inset, y0 + inset + k * (y1 - y0 - 2 * inset) / 3))
    # Bottom edge, right to left: 12 bulbs, so the whole ring has an even count and the chaser alternates cleanly.
    for k in range(11, -1, -1):
        pts.append((x0 + 18 + k * (x1 - x0 - 36) / 11.0, y1 - inset))
    # Left side.
    for k in range(2, 0, -1):
        pts.append((x0 + inset, y0 + inset + k * (y1 - y0 - 2 * inset) / 3))
    return pts


# ---------------------------------------------------------------- the body

def gear_mask(size, cx, cy, r_out, r_in, teeth, hole=0.0, rot=0.0):
    m = mask(size)
    pts = []
    n = teeth * 4
    for k in range(n):
        a = rot + k * 2 * math.pi / n
        phase = k % 4
        r = r_out if phase in (1, 2) else r_in
        # Slight taper on the teeth.
        da = (math.pi / n) * (0.25 if phase == 1 else -0.25 if phase == 2 else 0)
        pts.append((P(cx) + P(r) * math.cos(a + da), P(cy) + P(r) * math.sin(a + da)))
    draw(m).polygon(pts, fill=255)
    if hole:
        circle(m, cx, cy, hole, 0)
    return m


def cabinet_shape(W):
    """Trapezoid cabinet with rounded corners."""
    t0, t1 = CAB_X_TOP
    b0, b1 = CAB_X_BOT
    m = mask(W)
    draw(m).polygon([(P(t0), P(CAB_TOP)), (P(t1), P(CAB_TOP)), (P(b1), P(CAB_BOT)), (P(b0), P(CAB_BOT))], fill=255)
    m = blur(m, P(6)).point(lambda v: 255 if v > 128 else 0)
    return blur(m, 0.8)


def cab_x(y, side):
    """The cabinet's left (side -1) or right (+1) edge at height y."""
    f = (y - CAB_TOP) / (CAB_BOT - CAB_TOP)
    return (CAB_X_TOP[0] + (CAB_X_BOT[0] - CAB_X_TOP[0]) * f) if side < 0 else (CAB_X_TOP[1] + (CAB_X_BOT[1] - CAB_X_TOP[1]) * f)


def make_body_full():
    """The whole machine body on a 512x768 canvas (split into body and body_low on save)."""
    W = (P(512), P(BODY_H))
    img = Image.new("RGBA", W, (0, 0, 0, 0))
    noise = value_noise(W, 18, 7, octaves=4, amp=0.35)
    fine = grain(W, 8, 6)
    dcx, dcy, dr = DOME

    # Ground shadow.
    gs = mask(W)
    draw(gs).ellipse(box((64, FLOOR - 22, 400, FLOOR + 16)), fill=255)
    img.alpha_composite(tinted(scale_l(blur(gs, P(10)), 0.6), (0, 0, 0)))
    gs2 = mask(W)
    draw(gs2).ellipse(box((100, FLOOR - 10, 364, FLOOR + 6)), fill=255)
    img.alpha_composite(tinted(scale_l(blur(gs2, P(4)), 0.55), (0, 0, 0)))

    # Posts behind the dome: brass tubes with collars, from the cabinet up to the sign.
    for px_ in POSTS:
        m = mask(W)
        draw(m).rectangle(box((px_ - 8, 96, px_ + 8, CAB_TOP + 6)), fill=255)
        prof = profile_h(W, P(px_ - 8), P(px_ + 8), cyl_profile)
        sh = add_signed(prof, add_signed(noise, vgrad(W, 150, 112, 0.15, 0.55)), 0.6)
        img.alpha_composite(tinted(grow(m, 3), (18, 10, 4), 0.9))
        img.alpha_composite(material(m, BRASS, sh))
        ao_top = mul(m, profile_v(W, P(124), P(150), lambda u: 255 * (1 - u)))
        img.alpha_composite(tinted(ao_top, (0, 0, 0), 0.5))
        for cy_ in (164, 252, 336):
            c = mask(W)
            draw(c).rounded_rectangle(box((px_ - 11, cy_ - 5, px_ + 11, cy_ + 5)), radius=PW(3), fill=255)
            prof2 = profile_h(W, P(px_ - 11), P(px_ + 11), cyl_profile)
            img.alpha_composite(tinted(scale_l(blur(offset(c, 0, P(3)), P(2)), 0.6), (0, 0, 0)))
            img.alpha_composite(tinted(grow(c, 3), (18, 10, 4), 0.9))
            img.alpha_composite(material(c, BRASS, add_signed(prof2, bevel(c, P(2), 1.2), 0.8)))

    paint_dome_glass(img, W)

    # Dome cap with a finial, riveted, over the glass top.
    cap = mask(W)
    draw(cap).chord(box((dcx - 48, dcy - dr - 14, dcx + 48, dcy - dr + 32)), 180, 360, fill=255)
    draw(cap).rectangle(box((dcx - 48, dcy - dr + 8, dcx + 48, dcy - dr + 14)), fill=255)
    part(img, cap, BRASS, outline=2, shadow=(0, 3, 3, 0.55), bev=5, bev_k=1.3, top=40, bottom=-20, noise=noise)
    band = mul(mask_rect(W, dcx - 48, dcy - dr + 6, dcx + 48, dcy - dr + 14), cap)
    img.alpha_composite(material(band, BRASS_DARK, shade_part(band, base=130, bev=1.5, bev_k=1.3, top=30, bottom=-30)))
    for k in range(-3, 4):
        rivet(img, dcx + k * 13, dcy - dr + 10, 2.3)
    fin = mask(W)
    circle(fin, dcx, dcy - dr - 19, 8)
    draw(fin).rectangle(box((dcx - 4, dcy - dr - 15, dcx + 4, dcy - dr - 6)), fill=255)
    part(img, fin, BRASS, outline=2, bev=3, bev_k=1.6, top=50, bottom=-30)

    # Ticker plate under the sign: dark glass in a brass frame (the UI writes the quip on it).
    tk = mask(W)
    draw(tk).rounded_rectangle(box(TICKER), radius=PW(6), fill=255)
    part(img, tk, BRASS, outline=2, shadow=(0, 4, 4, 0.6), bev=3, bev_k=1.2, top=30, bottom=-30, noise=noise)
    x0, y0, x1, y1 = TICKER
    tki = mask(W)
    draw(tki).rounded_rectangle(box((x0 + 6, y0 + 4, x1 - 6, y1 - 4)), radius=PW(3), fill=255)
    sh = shade_part(tki, base=60, bev=2, bev_k=-1.4, top=-20, bottom=20)
    img.alpha_composite(material(tki, [(0, (2, 6, 4)), (128, (12, 26, 18)), (255, (60, 110, 80))], sh))
    tkg = mul(tki, profile_v(W, P(y0 + 4), P(y1 - 4), lambda u: 255 * clamp(1 - u / 0.45)))
    img.alpha_composite(tinted(tkg, (180, 230, 200), 0.12))

    # Collar: the brass ring the dome sits in. The glass passes behind its front lip and in front of its back rim, so
    # the ring is cut where the dome covers it.
    cy0 = dcy + dr - 26
    col = mask(W)
    draw(col).ellipse(box((dcx - 100, cy0, dcx + 100, cy0 + 40)), fill=255)
    behind = mul(mask_circle(W, dcx, dcy, dr + 1), mask_rect(W, 0, 0, 512, cy0 + 22))
    col = sub(col, behind)
    part(img, col, BRASS, outline=2, shadow=(0, 3, 4, 0.55), bev=4, bev_k=1.3, top=40, bottom=-40, noise=noise)
    # The glass's foot shows through the ring's opening as a dark band.
    foot = mul(sub(mask_circle(W, dcx, dcy, dr + 1), mask_circle(W, dcx, dcy, dr - 6)), mask_rect(W, 0, cy0 + 8, 512, cy0 + 22))
    img.alpha_composite(tinted(blur(foot, P(1)), (10, 20, 16), 0.6))
    for k in range(9):
        a = math.pi * (0.1 + 0.8 * k / 8)
        rivet(img, dcx - math.cos(a) * 92, cy0 + 22 + math.sin(a) * 13.5, 1.9)

    # Cabinet: brass frame, green enamel inset with a pinstripe and chipped edges.
    cab = cabinet_shape(W)
    img.alpha_composite(tinted(scale_l(blur(offset(cab, 0, P(4)), P(5)), 0.6), (0, 0, 0)))
    part(img, cab, BRASS, outline=2.5, bev=4, bev_k=1.3, top=36, bottom=-30, noise=noise)
    inset = grow(cab, -P(7))
    wear = value_noise(W, 46, 31, octaves=3, amp=1.0).point(lambda v: 255 if v > 172 else 0)
    sh = shade_part(inset, base=124, bev=5, bev_k=1.1, top=34, bottom=-40, noise=noise, ao_r=9, ao_k=0.55)
    sh = add_signed(sh, fine)
    img.alpha_composite(material(inset, GREEN, sh))
    stripe = sub(grow(cab, -P(13)), grow(cab, -P(15)))
    img.alpha_composite(tinted(stripe, (226, 186, 92), 0.5))
    chips = mul(sub(inset, grow(inset, -P(4))), wear)
    img.alpha_composite(material(chips, BRASS, add_signed(flat(W, 150), noise)))
    lip = mul(inset, profile_v(W, P(CAB_TOP), P(CAB_TOP + 26), lambda u: 255 * (1 - u) ** 1.5))
    img.alpha_composite(tinted(lip, (0, 0, 0), 0.55))
    for k in range(9):
        rivet(img, CAB_X_TOP[0] + 14 + k * (CAB_X_TOP[1] - CAB_X_TOP[0] - 28) / 8, CAB_TOP + 4, 2.3)
    for t in range(6):
        y = CAB_TOP + 26 + t * (CAB_BOT - CAB_TOP - 40) / 5
        rivet(img, cab_x(y, -1) + 4, y, 2.3)
        rivet(img, cab_x(y, 1) - 4, y, 2.3)

    porthole(img, W, PORT[0], PORT[1], PORT[2], noise)
    coin_plate(img, W, noise)
    dial_bezel(img, W, noise)
    tray_mouth(img, W, noise)
    crank_bracket(img, W, noise)

    # Goblin repairs: a bolted patch over a crack, lower left; a dent, lower right.
    px0, py0 = 110, CAB_BOT - 74
    patch = mask(W)
    draw(patch).polygon([(P(px0), P(py0 + 4)), (P(px0 + 44), P(py0 - 2)), (P(px0 + 47), P(py0 + 36)),
                         (P(px0 + 3), P(py0 + 41))], fill=255)
    part(img, patch, [(0, (20, 14, 10)), (128, (112, 98, 84)), (200, (172, 158, 138)), (255, (236, 226, 204))],
         outline=2, shadow=(1, 3, 3, 0.6), bev=3, bev_k=1.4, top=30, bottom=-30, noise=noise)
    rust = mul(patch, value_noise(W, 34, 44, 3, 1.0).point(lambda v: 255 if v > 160 else 0))
    img.alpha_composite(tinted(blur(rust, P(1)), (122, 58, 24), 0.55))
    streak = mul(mask_rect(W, px0 + 18, py0 + 36, px0 + 22, py0 + 56),
                 profile_v(W, P(py0 + 36), P(py0 + 56), lambda u: 255 * (1 - u)))
    img.alpha_composite(tinted(blur(streak, P(1.5)), (110, 50, 20), 0.45))
    for rx, ry in ((px0 + 5, py0 + 8), (px0 + 40, py0 + 3), (px0 + 42, py0 + 32), (px0 + 7, py0 + 36)):
        rivet(img, rx, ry, 2.2, BRASS_DARK)
    crack = mask(W)
    draw(crack).line([(P(px0 + 46), P(py0 + 14)), (P(px0 + 54), P(py0 + 11)), (P(px0 + 59), P(py0 + 17)),
                      (P(px0 + 68), P(py0 + 14))], fill=255, width=PW(1.2))
    img.alpha_composite(tinted(crack, (6, 14, 4), 0.85))
    dx0, dy0 = 322, CAB_BOT - 58
    dent = mask(W)
    draw(dent).ellipse(box((dx0, dy0, dx0 + 20, dy0 + 13)), fill=255)
    dent = blur(dent, P(2.5))
    upper = sub(dent, offset(dent, P(2.5), P(2.5)))
    lower = sub(dent, offset(dent, -P(2.5), -P(2.5)))
    img.alpha_composite(tinted(blur(upper, P(1.0)), (2, 10, 2), 0.75))
    img.alpha_composite(tinted(blur(lower, P(1.0)), (176, 220, 120), 0.55))
    scr = mask(W)
    draw(scr).line([(P(dx0 - 10), P(dy0 + 20)), (P(dx0 + 4), P(dy0 + 16)), (P(dx0 + 30), P(dy0 + 9))], fill=255, width=PW(0.7))
    img.alpha_composite(tinted(scr, (220, 200, 130), 0.5))

    # Base plinth and feet.
    for fx in (114, 350):
        f = mask(W)
        draw(f).chord(box((fx - 24, FLOOR - 26, fx + 24, FLOOR + 10)), 180, 360, fill=255)
        draw(f).rectangle(box((fx - 24, FLOOR - 10, fx + 24, FLOOR - 2)), fill=255)
        part(img, f, IRON, outline=2, bev=3, bev_k=1.4, top=40, bottom=-30)
    base = mask(W)
    draw(base).rounded_rectangle(box((80, CAB_BOT - 4, 384, CAB_BOT + 22)), radius=PW(5), fill=255)
    part(img, base, BRASS, outline=2.5, shadow=(0, 3, 3, 0.45), bev=4, bev_k=1.3, top=34, bottom=-40, noise=noise)
    for k in range(9):
        rivet(img, 94 + k * 34.5, CAB_BOT + 9, 2.6)

    make_sign(img, noise)

    # Cool rim light along every right-facing edge, to lift the silhouette off the dark backdrop.
    alpha = img.getchannel("A")
    rl = sub(alpha, offset(alpha, -P(2), 0))
    img.alpha_composite(tinted(mul(scale_l(rl, 0.45), solid_mask(alpha)), (200, 230, 255)))
    return img.resize((512, BODY_H), Image.LANCZOS)


def mask_rect(W, x0, y0, x1, y1):
    m = mask(W)
    draw(m).rectangle(box((x0, y0, x1, y1)), fill=255)
    return m


def paint_dome_glass(img, W):
    """The dome is a see-through hole: only the glass's reflections, rim and tint are painted here, over dome_pile."""
    dcx, dcy, dr = DOME
    rim = mask_circle(W, dcx, dcy, dr)
    fres = sub(rim, blur(mask_circle(W, dcx, dcy, dr - 14), P(10)))
    img.alpha_composite(tinted(scale_l(fres, 0.32), (200, 236, 240)))
    edge = sub(rim, mask_circle(W, dcx, dcy, dr - 2.0))
    img.alpha_composite(tinted(scale_l(edge, 0.9), (220, 246, 255)))
    outer = sub(mask_circle(W, dcx, dcy, dr + 2.4), rim)
    img.alpha_composite(tinted(outer, (14, 20, 18), 0.95))
    # Big curved window reflection, upper left, in two panes.
    win = mask(W)
    draw(win).pieslice(box((dcx - dr + 13, dcy - dr + 13, dcx + dr - 13, dcy + dr - 13)), 194, 264, fill=255)
    win = sub(win, mask_circle(W, dcx + 9, dcy + 11, dr - 35))
    win = blur(win, P(2.0))
    grad_w = profile_v(W, P(dcy - dr), P(dcy), lambda u: 235 - u * 175)
    mull = mask(W)
    a = math.radians(229)
    draw(mull).line([(P(dcx + math.cos(a) * 50), P(dcy + math.sin(a) * 50)),
                     (P(dcx + math.cos(a) * 120), P(dcy + math.sin(a) * 120))], fill=255, width=PW(6))
    win = sub(win, blur(mull, P(1.0)))
    img.alpha_composite(tinted(mul(win, grad_w), (255, 255, 255), 0.72))
    # Hot spot and bloom.
    hx, hy = dcx - 60, dcy - 70
    hl = mask(W)
    draw(hl).ellipse(box((hx - 9, hy - 7, hx + 9, hy + 7)), fill=255)
    img.alpha_composite(tinted(blur(hl, P(1.2)), (255, 255, 255), 0.95))
    img.alpha_composite(tinted(blur(mask_circle(W, hx + 4, hy + 2, 24), P(11)), (255, 255, 240), 0.25))
    # Right rim light crescent and a lower reflected window (light passing through the glass).
    cres = sub(mask_circle(W, dcx, dcy, dr - 4), mask_circle(W, dcx - 9, dcy - 4, dr - 6))
    cres = mul(cres, profile_v(W, P(dcy - dr), P(dcy + dr), lambda u: 255 * clamp(1 - abs(u - 0.55) / 0.42)))
    img.alpha_composite(tinted(blur(cres, P(1.0)), (210, 245, 255), 0.75))
    low = mask(W)
    draw(low).arc(box((dcx - dr + 12, dcy - dr + 12, dcx + dr - 12, dcy + dr - 12)), 20, 60, fill=255, width=PW(5))
    img.alpha_composite(tinted(blur(low, P(2.5)), (220, 250, 255), 0.35))
    # Warm reflection of the lit sign across the top.
    warm = sub(mask_circle(W, dcx, dcy, dr - 5), mask_circle(W, dcx, dcy + 8, dr - 6))
    warm = mul(warm, profile_h(W, P(dcx - dr), P(dcx + dr), lambda u: 255 * clamp(1 - abs(u - 0.5) / 0.3)))
    img.alpha_composite(tinted(blur(warm, P(1.5)), (255, 214, 120), 0.55))
    # Bottom of the glass sits in the collar's shadow.
    bot = mul(mask_circle(W, dcx, dcy, dr - 1), profile_v(W, P(dcy + 44), P(dcy + dr), lambda u: 255 * u ** 1.6))
    img.alpha_composite(tinted(bot, (6, 14, 10), 0.45))


def porthole(img, W, cx, cy, r, noise):
    """A little window onto the machine's cogs."""
    ring = mask_circle(W, cx, cy, r + 6)
    part(img, ring, BRASS, outline=2, shadow=(1, 3, 3, 0.6), bev=3, bev_k=1.5, top=40, bottom=-40, noise=noise)
    win = mask_circle(W, cx, cy, r)
    img.alpha_composite(material(win, IRON, shade_part(win, base=40, bev=3, bev_k=-1.5, top=-10, bottom=20)))
    for gx, gy, gr, teeth, rot in ((cx - 6, cy + 3, 12, 10, 0.1), (cx + 11, cy - 7, 8, 8, 0.3)):
        g = mul(gear_mask(W, gx, gy, gr, gr - 3, teeth, hole=gr * 0.3, rot=rot), win)
        img.alpha_composite(material(g, BRASS_DARK, add_signed(shade_part(g, base=96, bev=1.5, bev_k=1.4, top=-20, bottom=30),
                                                               noise)))
    glow = mul(win, profile_v(W, P(cy - r), P(cy + r), lambda u: 255 * u ** 2))
    img.alpha_composite(tinted(glow, (255, 160, 60), 0.35))
    gl = mask(W)
    draw(gl).chord(box((cx - r + 3, cy - r + 3, cx + r - 3, cy + r * 0.3)), 180, 360, fill=255)
    gl = sub(gl, mask_circle(W, cx + 4, cy + 9, r))
    img.alpha_composite(tinted(blur(gl, P(1.2)), (255, 255, 255), 0.4))
    for k in range(6):
        a = k * math.pi / 3 + 0.5
        rivet(img, cx + math.cos(a) * (r + 3), cy + math.sin(a) * (r + 3), 1.6)


def coin_plate(img, W, noise):
    x0, y0, x1, y1 = PLATE
    cx = (x0 + x1) / 2
    pl = mask(W)
    draw(pl).rounded_rectangle(box(PLATE), radius=PW(9), fill=255)
    part(img, pl, BRASS, outline=2, shadow=(1, 3, 3, 0.6), bev=4, bev_k=1.4, top=40, bottom=-34, noise=noise)
    for sx, sy in ((x0 + 7, y0 + 7), (x1 - 7, y0 + 7), (x0 + 7, y1 - 7), (x1 - 7, y1 - 7)):
        screw(img, sx, sy, 2.8, 0.5 + sx * 0.03 + sy * 0.02)
    # Coin slot: a horizontal recess with a bevelled lip, a dark slit and a coin glint.
    sy = y0 + 22
    slot = mask(W)
    draw(slot).rounded_rectangle(box((cx - 22, sy - 8, cx + 22, sy + 8)), radius=PW(5), fill=255)
    lipm = grow(slot, P(3))
    img.alpha_composite(material(lipm, BRASS, shade_part(lipm, base=110, bev=2.5, bev_k=-1.6, top=0, bottom=0)))
    img.alpha_composite(material(slot, IRON, shade_part(slot, base=30, bev=3, bev_k=-2.0, top=-20, bottom=10)))
    sl = mask(W)
    draw(sl).rounded_rectangle(box((cx - 16, sy - 1.8, cx + 16, sy + 1.8)), radius=PW(1.5), fill=255)
    img.alpha_composite(tinted(sl, (0, 0, 0)))
    gl = mask(W)
    draw(gl).line([(P(cx - 14), P(sy + 2.6)), (P(cx + 14), P(sy + 2.6))], fill=255, width=PW(0.8))
    img.alpha_composite(tinted(gl, (255, 220, 140), 0.55))
    # Price: a candle and a big 5, then CANDLES.
    py = y0 + 52
    cxc = cx - 13
    cm = mask(W)
    draw(cm).rounded_rectangle(box((cxc - 5, py - 6, cxc + 5, py + 12)), radius=PW(2), fill=255)
    drip = mask(W)
    draw(drip).ellipse(box((cxc - 6, py - 8, cxc + 6, py - 3)), fill=255)
    draw(drip).rounded_rectangle(box((cxc + 1, py - 6, cxc + 4, py + 2)), radius=PW(1.5), fill=255)
    cm = lighter(cm, drip)
    part(img, cm, [(0, (60, 50, 30)), (128, (226, 214, 180)), (200, (250, 244, 226)), (255, (255, 255, 255))],
         outline=1.4, bev=2, bev_k=1.2, top=30, bottom=-30)
    img.alpha_composite(tinted(mask_rect(W, cxc - 0.6, py - 11, cxc + 0.6, py - 7), (30, 20, 10)))
    flame = mask(W)
    fy = py - 15
    draw(flame).polygon([(P(cxc), P(fy - 8)), (P(cxc + 3.6), P(fy + 1)), (P(cxc), P(fy + 4)), (P(cxc - 3.6), P(fy + 1))],
                        fill=255)
    flame = blur(flame, P(0.5))
    img.alpha_composite(tinted(blur(grow(flame, P(3)), P(3)), (255, 160, 40), 0.65))
    img.alpha_composite(tinted(flame, (255, 206, 80)))
    img.alpha_composite(tinted(mask_circle(W, cxc, fy + 0.5, 1.6), (255, 255, 230)))
    five = text_mask(W, "5", P(30), P(cx + 13), P(py + 2))
    emboss(img, five)
    word = text_mask(W, "CANDLES", P(11), P(cx), P(y1 - 17), track=0.08)
    engrave(img, word)


def emboss(img, m):
    """Raised gold numeral on the brass plate."""
    lettering(img, m, outline=1.3, shadow=(0.6, 1.2, 1.0, 0.7), bev=1.4, base=170, top=40, bottom=-40)


def dial_bezel(img, W, noise):
    dx, dy = DIAL
    bz = mask_circle(W, dx, dy, DIAL_R + 9)
    part(img, bz, BRASS, outline=2, shadow=(1, 3, 4, 0.6), bev=4, bev_k=1.5, top=40, bottom=-40, noise=noise)
    bzi = mask_circle(W, dx, dy, DIAL_R + 2)
    img.alpha_composite(material(bzi, BRASS_DARK, shade_part(bzi, base=90, bev=2.5, bev_k=-1.6, top=-30, bottom=30)))
    for k in range(4):
        a = math.radians(45 + k * 90)
        rivet(img, dx + math.cos(a) * (DIAL_R + 5.5), dy + math.sin(a) * (DIAL_R + 5.5), 1.9)


def tray_mouth(img, W, noise):
    tx = TRAY[0]
    top, bot = TRAY_HOOD
    hood = mask(W)
    draw(hood).rounded_rectangle(box((tx - 42, top, tx + 42, bot)), radius=PW(34), fill=255)
    draw(hood).rectangle(box((tx - 42, top + 40, tx + 42, bot)), fill=255)
    part(img, hood, BRASS, outline=2.5, shadow=(0, 3, 4, 0.6), bev=4, bev_k=1.4, top=40, bottom=-30, noise=noise)
    for k in range(7):
        a = math.pi * (1.0 + k / 6)
        rivet(img, tx + math.cos(a) * 37.5, top + 37 + math.sin(a) * 32, 1.8)
    mouth = mask(W)
    draw(mouth).rounded_rectangle(box((tx - 31, top + 8, tx + 31, bot)), radius=PW(28), fill=255)
    draw(mouth).rectangle(box((tx - 31, top + 40, tx + 31, bot)), fill=255)
    msh = shade_part(mouth, base=34, bev=0, top=-26, bottom=30, ao_r=8, ao_k=1.0)
    img.alpha_composite(material(mouth, [(0, (0, 0, 0)), (90, (10, 8, 6)), (128, (22, 18, 12)), (200, (70, 54, 30)),
                                         (255, (140, 110, 60))], msh))
    floor = mul(mouth, profile_v(W, P(bot - 28), P(bot), lambda u: 255 * smoothstep(0.1, 1.0, u)))
    img.alpha_composite(tinted(floor, (120, 92, 46), 0.55))
    hinge = mul(mask_rect(W, tx - 28, top + 14, tx + 28, top + 18), mouth)
    img.alpha_composite(material(hinge, IRON, shade_part(hinge, base=120, bev=1, bev_k=1.0, top=30, bottom=-30)))
    flap = mul(mask_rect(W, tx - 27, top + 18, tx + 27, top + 30), mouth)
    img.alpha_composite(material(flap, IRON, shade_part(flap, base=70, bev=1, bev_k=1.0, top=20, bottom=-40)))
    for k in range(-2, 3):
        img.alpha_composite(tinted(mask_rect(W, tx + k * 11 - 0.4, top + 18, tx + k * 11 + 0.4, top + 30), (0, 0, 0), 0.7))


def crank_bracket(img, W, noise):
    hx, hy = HUB
    ex = cab_x(hy, 1)
    br = mask(W)
    draw(br).polygon([(P(ex - 8), P(hy - 20)), (P(hx - 6), P(hy - 13)), (P(hx - 6), P(hy + 13)), (P(ex - 8), P(hy + 22))],
                     fill=255)
    part(img, br, BRASS, outline=2.5, shadow=(2, 4, 4, 0.6), bev=4, bev_k=1.3, top=36, bottom=-30, noise=noise)
    gh = gear_mask(W, hx, hy, 27, 23, 12, rot=0.13)
    part(img, gh, BRASS_DARK, outline=2, shadow=(2, 4, 4, 0.6), bev=3, bev_k=1.5, top=36, bottom=-36, noise=noise)
    ring = mask_circle(W, hx, hy, 19)
    img.alpha_composite(material(ring, BRASS, shade_part(ring, base=118, bev=3, bev_k=-1.3, top=-30, bottom=30)))
    rivet(img, ex - 1, hy - 9, 2.4)
    rivet(img, ex - 1, hy + 9, 2.4)


def mask_circle(W, cx, cy, r):
    m = mask(W)
    circle(m, cx, cy, r)
    return m


def solid_mask(a):
    return a.point(lambda v: 255 if v > 200 else 0)


def engrave(img, m):
    """Engraved text on brass: a dark recess with a light lower edge."""
    hi = offset(m, P(0.6), P(0.9))
    img.alpha_composite(tinted(blur(hi, P(0.4)), (255, 236, 170), 0.7))
    img.alpha_composite(tinted(m, (46, 24, 6), 0.95))


def make_sign(img, noise):
    W = img.size
    x0, y0, x1, y1 = SIGN
    # Shadow onto whatever is behind.
    frame = mask(W)
    draw(frame).rounded_rectangle(box(SIGN), radius=PW(14), fill=255)
    img.alpha_composite(tinted(scale_l(blur(offset(frame, 0, P(5)), P(6)), 0.6), (0, 0, 0)))
    part(img, frame, BRASS, outline=3, bev=5, bev_k=1.4, top=40, bottom=-36, noise=noise)
    # Inner panel: deep green enamel, slightly recessed.
    panel = mask(W)
    draw(panel).rounded_rectangle(box((x0 + 15, y0 + 15, x1 - 15, y1 - 15)), radius=PW(7), fill=255)
    lip = grow(panel, P(3))
    img.alpha_composite(material(lip, BRASS_DARK, shade_part(lip, base=100, bev=2, bev_k=-1.6, top=-20, bottom=20)))
    sh = shade_part(panel, base=118, bev=4, bev_k=-1.0, top=26, bottom=-30, noise=noise, ao_r=6, ao_k=0.9)
    img.alpha_composite(material(panel, GREEN_DEEP, sh))
    # Sunburst stripes behind the lettering (fairground touch).
    sb = mask(W)
    d = draw(sb)
    cxs, cys = P(CX), P(y1 + 30)
    for k in range(-9, 10):
        a = -math.pi / 2 + k * 0.17
        a0, a1 = a - 0.045, a + 0.045
        L = P(420)
        d.polygon([(cxs, cys), (cxs + L * math.cos(a0), cys + L * math.sin(a0)), (cxs + L * math.cos(a1), cys + L * math.sin(a1))], fill=255)
    sb = mul(blur(sb, P(0.6)), panel)
    img.alpha_composite(tinted(sb, (120, 190, 80), 0.16))
    # Bulb sockets and unlit bulbs.
    for bx, by in bulb_positions():
        bulb(img, bx, by)
    # Big title.
    title = text_mask(W, "PRIZE-O-MATIC", P(38), P(CX), P(66), track=0.02)
    lettering(img, title, outline=2.6, shadow=(1.5, 3, 2.0, 0.85), bev=2.0, base=150)
    # Nameplate: a red enamel plaque on the top edge with GIZZIK'S.
    npb = (CX - 64, y0 - 10, CX + 64, y0 + 16)
    npm = mask(W)
    draw(npm).rounded_rectangle(box(npb), radius=PW(8), fill=255)
    part(img, npm, BRASS, outline=2.5, shadow=(0, 3, 3, 0.7), bev=3, bev_k=1.4, top=40, bottom=-36, noise=noise)
    npi = mask(W)
    draw(npi).rounded_rectangle(box((npb[0] + 5, npb[1] + 4, npb[2] - 5, npb[3] - 4)), radius=PW(5), fill=255)
    img.alpha_composite(material(npi, RED, shade_part(npi, base=120, bev=2.5, bev_k=-1.0, top=36, bottom=-30, noise=noise)))
    name = text_mask(W, "GIZZIK'S", P(15), P(CX), P(y0 + 3.4), track=0.08)
    lettering(img, name, outline=1.6, shadow=(0.6, 1.4, 1.0, 0.8), bev=1.2, base=160, top=40, bottom=-30)
    for sx in (npb[0] + 9, npb[2] - 9):
        rivet(img, sx, y0 + 3, 2.2)
    # Corner patches: a riveted plate on the sign's top right (goblin repair).
    pt = mask(W)
    draw(pt).polygon([(P(x1 - 46), P(y0 - 3)), (P(x1 - 8), P(y0 - 1)), (P(x1 + 1), P(y0 + 22)), (P(x1 - 40), P(y0 + 13))], fill=255)


def bulb(img, x, y, r=5.2):
    W = img.size
    sock = mask_circle(W, x, y, r + 2.2)
    img.alpha_composite(material(sock, IRON, shade_part(sock, base=90, bev=1.5, bev_k=-1.6, top=0, bottom=0)))
    # Unlit bulb: amber glass, a dim filament, a crisp highlight.
    N = int(P(r) * 2 + 4)
    sph = render_sphere(N, lambda nx, ny, nz, px, py: bulb_shader(nx, ny, nz, px, py, lit=False))
    img.alpha_composite(sph, (int(P(x) - N / 2), int(P(y) - N / 2)))


def bulb_shader(nx, ny, nz, px, py, lit):
    base = (0.62, 0.36, 0.10) if not lit else (1.0, 0.86, 0.5)
    diff = clamp(-0.5 * px - 0.6 * py + 0.5 * nz)
    core = clamp(1 - math.hypot(px, py + 0.05) / 0.55) ** 1.5
    c = [base[i] * (0.35 + 0.45 * diff) + core * (0.25 if not lit else 0.6) * base[i] for i in range(3)]
    spec = clamp(1 - math.hypot(px + 0.38, py + 0.42) / 0.26) ** 1.6
    c = [v + spec * 0.85 for v in c]
    rim = (1 - nz) ** 2 * 0.4
    c = [c[i] * (1 - rim) for i in range(3)]
    return (c[0], c[1], c[2], 1.0)


# ---------------------------------------------------------------- the dome pile

def settle_pile(rnd, n, r_lo, r_hi, c, bowl, others=(), overlap=0.86):
    """Drop n balls one by one into a round bowl (centre c, radius bowl) and let each slide down to rest.
    Returns [(x, y, r)]. Deterministic for a seeded rnd."""
    placed = list(others)
    out = []

    def ok(x, y, r):
        if math.hypot(x - c, y - c) > bowl - r:
            return False
        for (ox, oy, orr) in placed:
            if math.hypot(x - ox, y - oy) < (r + orr) * overlap:
                return False
        return True

    for _ in range(n):
        r = rnd.uniform(r_lo, r_hi)
        x = c + rnd.uniform(-0.9, 0.9) * (bowl - r)
        y = c - bowl - r
        # Fall until blocked, then slide sideways off whatever it landed on, and fall again.
        for _ in range(400):
            ny = y + 1.0
            free = all(math.hypot(x - ox, ny - oy) >= (r + orr) * overlap for (ox, oy, orr) in placed)
            if free and (ny < c - bowl * 0.3 or math.hypot(x - c, ny - c) <= bowl - r):
                y = ny
                continue
            step = None
            for k in range(1, 12):
                for d in ((-k, k) if rnd.random() < 0.5 else (k, -k)):
                    if ok(x + d, y + 1.0, r):
                        step = d
                        break
                if step is not None:
                    break
            if step is None:
                break
            x, y = x + step, y + 1.0
        if ok(x, y, r) or math.hypot(x - c, y - c) <= bowl - r + 1:
            placed.append((x, y, r))
            out.append((x, y, r))
    return out


def make_dome_pile():
    """Dome interior (the back of the glass and the machine) with the capsule pile. 256x256, centre = dome centre."""
    N = 256
    Wk = (N * S, N * S)
    c = N / 2
    dr = DOME[2]
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    disc = mask(Wk)
    draw(disc).ellipse([P(c - dr - 6), P(c - dr - 6), P(c + dr + 6), P(c + dr + 6)], fill=255)
    # Back: dark teal-green glass with a soft vertical light and a vignette.
    back = add_signed(flat(Wk, 110), profile_v(Wk, P(c - dr), P(c + dr), lambda u: 128 + 34 - u * 80))
    vign = Image.new("L", Wk, 0)
    draw(vign).ellipse([P(c - dr * 0.8), P(c - dr * 0.9), P(c + dr * 0.8), P(c + dr * 0.7)], fill=255)
    back = add_signed(back, blur(vign, P(30)).point(lambda v: int(98 + v * 0.12)))
    img.alpha_composite(material(disc, [(0, (2, 8, 8)), (90, (10, 30, 30)), (128, (20, 50, 46)), (190, (60, 100, 88)),
                                        (255, (140, 180, 160))], back))
    # The back of the glass catches the window too: a faint vertical streak.
    st = mask(Wk)
    draw(st).rounded_rectangle([P(c + 30), P(c - dr + 20), P(c + 52), P(c - 10)], radius=PW(10), fill=255)
    img.alpha_composite(tinted(blur(st, P(8)), (160, 220, 210), 0.10))
    # Capsule pile, settled into the bowl: a dim back layer, then the front layer. About 1 in 10 is gold.
    rnd = random.Random(55)
    bowl = dr - 4
    back_caps = settle_pile(rnd, 30, 14.5, 16.5, c, bowl, overlap=0.92)
    front_caps = settle_pile(random.Random(56), 26, 17.5, 20.5, c, bowl, overlap=0.88)
    gold_back = {9, 22}
    gold_front = {6, 19}

    def draw_caps(caps, golds, dim, seed):
        rr = random.Random(seed)
        for i in sorted(range(len(caps)), key=lambda k: caps[k][1]):
            x, y, r = caps[i]
            kind = "gold" if i in golds else "silver"
            tilt = rr.uniform(-0.7, 0.9)
            spin = rr.uniform(-1.3, 1.3)
            Nc = int(P(r) * 2)
            sph = render_sphere(Nc * 2, capsule_shader(CAPSULE_PALETTES[kind], tilt, spin)).resize((Nc, Nc), Image.LANCZOS)
            if dim:
                sph = Image.merge("RGBA", [ch.point(lambda v: int(v * dim)) for ch in sph.split()[:3]] + [sph.getchannel("A")])
            sh = mask(Wk)
            draw(sh).ellipse([P(x - r * 0.95), P(y + r * 0.1), P(x + r * 0.95), P(y + r * 1.2)], fill=255)
            img.alpha_composite(tinted(scale_l(blur(sh, P(4)), 0.6), (0, 0, 0)))
            img.alpha_composite(sph, (int(P(x) - Nc / 2), int(P(y) - Nc / 2)))

    draw_caps(back_caps, gold_back, 0.55, 57)
    # Haze between the layers.
    img.alpha_composite(tinted(disc, (14, 40, 36), 0.25))
    draw_caps(front_caps, gold_front, None, 58)
    # Refraction: the glass tints the contents green-blue and darkens toward the rim.
    edge = mask(Wk)
    draw(edge).ellipse([P(c - dr), P(c - dr), P(c + dr), P(c + dr)], fill=255)
    rim = invert(blur(grow(edge, -P(10)), P(16)))
    img.alpha_composite(tinted(mul(scale_l(rim, 0.55), disc), (30, 90, 84)))
    img.alpha_composite(tinted(disc, (70, 150, 140), 0.08))
    img = refract(img, P(c), P(c), P(dr))
    # Clean edge after the lens warp, just inside the glass's dark outer line. The pile may rotate about its centre
    # (a jiggle while shaking) but must not be translated, or its edge would show past the outline.
    clip = mask(Wk)
    draw(clip).ellipse([P(c - dr - 2.5), P(c - dr - 2.5), P(c + dr + 2.5), P(c + dr + 2.5)], fill=255)
    img.putalpha(mul(img.getchannel("A"), clip))
    return img.resize((N, N), Image.LANCZOS)


def refract(img, cx, cy, R):
    """A gentle lens: content near the rim is pulled toward the centre (the glass bulges), via a mesh transform."""
    w, h = img.size
    G = 24
    mesh = []
    for j in range(G):
        for i in range(G):
            x0, y0 = w * i / G, h * j / G
            x1, y1 = w * (i + 1) / G, h * (j + 1) / G
            quad = []
            for (x, y) in ((x0, y0), (x0, y1), (x1, y1), (x1, y0)):
                dx, dy = x - cx, y - cy
                d = math.hypot(dx, dy) / R
                if d < 1.0:
                    k = 1 + 0.10 * d * d  # sample further out near the rim -> content compressed at the edge
                    sx, sy = cx + dx * k, cy + dy * k
                else:
                    sx, sy = x, y
                quad += [sx, sy]
            mesh.append(((int(x0), int(y0), int(x1), int(y1)), quad))
    return img.transform(img.size, Image.MESH, mesh, Image.BICUBIC)


# ---------------------------------------------------------------- lights

def make_lights(which):
    """ADD layer: lit bulbs (every other one) with halos. 512x128, top left at the body's origin."""
    Wk = (P(512), P(128))
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    halo = mask(Wk)
    cores = mask(Wk)
    for k, (bx, by) in enumerate(bulb_positions()):
        if k % 2 != which:
            continue
        circle(halo, bx, by, 13)
        circle(cores, bx, by, 4.6)
    h = blur(halo, P(7))
    img.alpha_composite(tinted(scale_l(h, 0.85), (255, 150, 40)))
    c2 = blur(grow(cores, P(2)), P(2.5))
    img.alpha_composite(tinted(scale_l(c2, 0.9), (255, 210, 110)))
    img.alpha_composite(tinted(blur(cores, P(0.8)), (255, 250, 220)))
    return img.resize((512, 128), Image.LANCZOS)


def make_sign_glow():
    """ADD layer: a warm halo around the title while the sign is lit. 512x128 at the body's origin."""
    Wk = (P(512), P(128))
    m = text_mask(Wk, "PRIZE-O-MATIC", P(38), P(CX), P(66), track=0.02)
    halo = blur(grow(m, P(5)), P(8))
    halo = sub(halo, scale_l(grow(m, P(1)), 0.8))
    img = tinted(scale_l(halo, 0.7), (255, 170, 60))
    img.alpha_composite(tinted(scale_l(blur(m, P(0.8)), 0.22), (255, 240, 190)))
    return img.resize((512, 128), Image.LANCZOS)


# ---------------------------------------------------------------- crank

def make_crank_arm():
    """The crank lever: a brass rod from the hub (canvas centre) straight up to the knob socket. Symmetric lighting."""
    N = 256
    Wk = (P(N), P(N))
    c = N / 2
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    rod = mask(Wk)
    top = c - ARM
    # A tapered rod: wider at the hub.
    draw(rod).polygon([(P(c - 6.5), P(c)), (P(c - 4.5), P(top + 6)), (P(c + 4.5), P(top + 6)), (P(c + 6.5), P(c))], fill=255)
    prof = profile_h(Wk, P(c - 6.5), P(c + 6.5), lambda u: 70 + 175 * math.sin(math.pi * u) ** 1.4)
    img.alpha_composite(tinted(grow(rod, P(1.4)), (18, 10, 4), 0.92))
    img.alpha_composite(material(rod, BRASS, prof))
    # Hub boss (under the hub cap) and the socket collar at the top.
    boss = mask_circle(Wk, c, c, 16)
    draw(boss).rectangle(box((c - 9, c - 30, c + 9, c)), fill=255)
    prof2 = profile_h(Wk, P(c - 16), P(c + 16), lambda u: 80 + 165 * math.sin(math.pi * u) ** 1.2)
    img.alpha_composite(tinted(grow(boss, P(1.4)), (18, 10, 4), 0.92))
    img.alpha_composite(material(boss, BRASS_DARK, add_signed(prof2, bevel(boss, P(2), 0.0))))
    for yy in (top + 8, c - 34):
        col = mask(Wk)
        draw(col).rounded_rectangle(box((c - 8, yy - 4, c + 8, yy + 4)), radius=PW(2), fill=255)
        prof3 = profile_h(Wk, P(c - 8), P(c + 8), lambda u: 80 + 170 * math.sin(math.pi * u) ** 1.2)
        img.alpha_composite(tinted(grow(col, P(1.4)), (18, 10, 4), 0.92))
        img.alpha_composite(material(col, BRASS, prof3))
    return img.resize((N, N), Image.LANCZOS)


def make_crank_knob():
    N = 64
    Wk = (P(N), P(N))
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    c = N / 2
    r = 15
    sh = mask(Wk)
    circle(sh, c + 2, c + 3, r)
    img.alpha_composite(tinted(scale_l(blur(sh, P(2.5)), 0.6), (0, 0, 0)))
    out = mask_circle(Wk, c, c, r + 1.3)
    img.alpha_composite(tinted(out, (30, 6, 4)))
    pal = {"top": (0.78, 0.12, 0.08), "bot": (0.78, 0.12, 0.08), "rim": (1.0, 0.6, 0.4), "floor": (0.5, 0.4, 0.3),
           "seam": (0.1, 0.0, 0.0), "spec": (1.0, 0.95, 0.9)}

    def knob(nx, ny, nz, px, py):
        diff = clamp(-0.5 * px - 0.6 * py + 0.6 * nz)
        base = pal["top"]
        col = [base[i] * (0.25 + 0.85 * diff) for i in range(3)]
        rim = clamp(0.7 * nx - 0.2 * ny) ** 2 * (1 - nz) * 1.2
        col = [col[i] + (1.0, 0.55, 0.35)[i] * rim * 0.5 for i in range(3)]
        spec = clamp(1 - math.hypot(px + 0.36, py + 0.40) / 0.26) ** 1.4
        sheen = clamp(1 - math.hypot((px + 0.1) / 0.75, (py + 0.45) / 0.35)) ** 1.2 * 0.25
        col = [v + spec * 0.95 + sheen for v in col]
        return (col[0], col[1], col[2], 1.0)
    sph = render_sphere(int(P(r) * 2), knob)
    img.alpha_composite(sph, (int(P(c - r)), int(P(c - r))))
    return img.resize((N, N), Image.LANCZOS)


def make_crank_hub():
    N = 64
    Wk = (P(N), P(N))
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    c = N / 2
    sh = mask_circle(Wk, c + 1.5, c + 2.5, 12)
    img.alpha_composite(tinted(scale_l(blur(sh, P(2)), 0.6), (0, 0, 0)))
    m = mask_circle(Wk, c, c, 12)
    part(img, m, BRASS, outline=1.6, bev=3.5, bev_k=1.6, top=40, bottom=-40)
    nut = mask(Wk)
    pts = [(P(c) + P(6) * math.cos(k * math.pi / 3 + 0.3), P(c) + P(6) * math.sin(k * math.pi / 3 + 0.3)) for k in range(6)]
    draw(nut).polygon(pts, fill=255)
    part(img, nut, BRASS_DARK, outline=1.2, bev=1.8, bev_k=1.8, top=40, bottom=-40)
    return img.resize((N, N), Image.LANCZOS)


# ---------------------------------------------------------------- dial

def dial_angle(k):
    """Screen angle (radians, 0 = right, clockwise positive since y is down) of tick k (0..14)."""
    start = 90 + (360 - DIAL_SWEEP) / 2  # tick 0 at lower left
    return math.radians(start + k * DIAL_SWEEP / 14.0)


def make_dial_face():
    N = 128
    Wk = (P(N), P(N))
    c = N / 2
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    face = mask_circle(Wk, c, c, DIAL_R)
    sh = add_signed(flat(Wk, 150), profile_v(Wk, P(c - DIAL_R), P(c + DIAL_R), lambda u: 128 + 30 - u * 60))
    sh = add_signed(sh, ao(face, P(5), 1.2))
    img.alpha_composite(material(face, [(0, (60, 46, 26)), (128, (206, 190, 150)), (200, (240, 230, 200)),
                                        (255, (255, 252, 240))], sh))
    # Coloured arc: green to amber to red.
    for k in range(15):
        a0 = dial_angle(k - 0.5) if k else dial_angle(0)
        a1 = dial_angle(k + 0.5) if k < 14 else dial_angle(14)
        t = k / 14
        col = mix((70, 150, 60), (230, 170, 40), t / 0.6) if t < 0.6 else mix((230, 170, 40), (220, 50, 30), (t - 0.6) / 0.4)
        arc = mask(Wk)
        rr = DIAL_R - 4
        draw(arc).arc([P(c - rr), P(c - rr), P(c + rr), P(c + rr)], math.degrees(a0), math.degrees(a1), fill=255, width=PW(5))
        img.alpha_composite(tinted(arc, col, 0.9))
    # Ticks: 15, the last one gold and bigger.
    tm = mask(Wk)
    d = draw(tm)
    for k in range(15):
        a = dial_angle(k)
        r0 = DIAL_R - (13 if k % 7 == 0 else 10)
        r1 = DIAL_R - 3
        d.line([(P(c + r0 * math.cos(a)), P(c + r0 * math.sin(a))), (P(c + r1 * math.cos(a)), P(c + r1 * math.sin(a)))],
               fill=255, width=PW(1.6 if k % 7 == 0 else 1.1))
    img.alpha_composite(tinted(tm, (30, 20, 10)))
    # Gold capsule pip at the end of the scale.
    a = dial_angle(14)
    gx, gy = c + (DIAL_R - 17) * math.cos(a), c + (DIAL_R - 17) * math.sin(a)
    pip = render_sphere(int(P(9)), capsule_shader(CAPSULE_PALETTES["gold"], 0.3, 0.0))
    img.alpha_composite(pip, (int(P(gx) - pip.size[0] / 2), int(P(gy) - pip.size[1] / 2)))
    lm = text_mask(Wk, "LUCK", P(9), P(c), P(c + 20), track=0.12)
    img.alpha_composite(tinted(lm, (60, 30, 10)))
    # Glass cover: a curved highlight.
    gl = mask(Wk)
    draw(gl).chord([P(c - DIAL_R + 4), P(c - DIAL_R + 3), P(c + DIAL_R - 4), P(c + DIAL_R * 0.4)], 180, 360, fill=255)
    gl = sub(gl, mask_circle(Wk, c + 6, c + 14, DIAL_R))
    img.alpha_composite(tinted(blur(gl, P(1.5)), (255, 255, 255), 0.35))
    return img.resize((N, N), Image.LANCZOS)


def make_dial_needle():
    """Needle pointing at tick 0 at rotation 0; rotate clockwise by k * DIAL_SWEEP / 14 degrees for tick k."""
    N = 128
    Wk = (P(N), P(N))
    c = N / 2
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    a = dial_angle(0)
    L = DIAL_R - 8
    tip = (c + L * math.cos(a), c + L * math.sin(a))
    tail = (c - 8 * math.cos(a), c - 8 * math.sin(a))
    nx, ny = -math.sin(a), math.cos(a)
    m = mask(Wk)
    draw(m).polygon([(P(tip[0]), P(tip[1])), (P(c + nx * 2.4), P(c + ny * 2.4)), (P(tail[0]), P(tail[1])),
                     (P(c - nx * 2.4), P(c - ny * 2.4))], fill=255)
    # No baked shadow and no directional light: the needle rotates. (For a shadow, draw a copy tinted black at
    # alpha 0.4, offset (+1, +2)*s.) The cap is lit straight on, so it looks the same at any angle.
    img.alpha_composite(tinted(grow(m, P(0.8)), (40, 6, 2)))
    img.alpha_composite(tinted(m, (210, 40, 24)))
    img.alpha_composite(tinted(mask_circle(Wk, c, c, 5.6), (30, 18, 6)))
    capr = 4.6

    def cap_shader(nx, ny, nz, px, py):
        v = 0.45 + 0.55 * nz ** 2
        ring = smoothstep(0.55, 0.75, math.hypot(px, py)) * (1 - smoothstep(0.8, 1.0, math.hypot(px, py)))
        col = mix((0.55, 0.36, 0.10), (1.0, 0.90, 0.60), v)
        return (col[0] + 0.2 * ring, col[1] + 0.18 * ring, col[2] + 0.1 * ring, 1.0)
    cap = render_sphere(int(P(capr) * 2), cap_shader)
    img.alpha_composite(cap, (int(P(c) - cap.size[0] / 2), int(P(c) - cap.size[1] / 2)))
    return img.resize((N, N), Image.LANCZOS)


# ---------------------------------------------------------------- tray lip

def make_tray_lip():
    """Front lip of the tray, 128x64 at TRAY_LIP_AT: a brass scoop rim the resting capsule sits behind."""
    Wk = (P(128), P(64))
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    ox, oy = TRAY_LIP_AT
    tx = TRAY[0] - ox
    bot = TRAY_HOOD[1] - oy
    lip = mask(Wk)
    draw(lip).rounded_rectangle([P(tx - 40), P(bot - 18), P(tx + 40), P(bot + 2)], radius=PW(6), fill=255)
    draw(lip).chord([P(tx - 40), P(bot - 30), P(tx + 40), P(bot + 2)], 0, 180, fill=255)
    img.alpha_composite(tinted(scale_l(blur(offset(lip, 0, -P(4)), P(3)), 0.55), (0, 0, 0)))
    img.alpha_composite(tinted(grow(lip, P(1.4)), (18, 10, 4), 0.92))
    sh = shade_part(lip, base=140, bev=3, bev_k=1.4, top=50, bottom=-50)
    img.alpha_composite(material(lip, BRASS, sh))
    for k in range(5):
        rivet(img, tx - 30 + k * 15, bot - 8, 1.8)
    return img.resize((128, 64), Image.LANCZOS)


# ---------------------------------------------------------------- capsules

BIG = 256
BIG_R = 108
CAPSULE_TILT = 0.38  # the seam leans toward the viewer (radians)
CAPSULE_SPIN = 0.12  # and rolls a little in the screen plane


def emblem_star(u, v):
    """Gizzik's stamp: a five-point star, in local coords u, v (-1..1, v up). Returns 0..1 coverage."""
    r = math.hypot(u, v)
    if r > 0.66:
        return 0.0
    ang = math.atan2(v, u) - math.pi / 2
    k = (ang / (2 * math.pi / 5)) % 1.0
    tri = abs(k - 0.5) * 2  # 1 at the points, 0 between them
    edge = 0.33 + 0.33 * tri ** 1.3
    return 1.0 if r < edge else 0.0


def make_capsule(kind, part=None, small=False):
    if small:
        N = 64
        r = 22
        sph = render_sphere(int(P(r) * 2) * 2, capsule_shader(CAPSULE_PALETTES[kind], 0.38, 0.12))
        sph = sph.resize((int(P(r) * 2), int(P(r) * 2)), Image.LANCZOS)
    else:
        N = BIG
        r = BIG_R
        sph = render_sphere(int(P(r) * 2), capsule_shader(CAPSULE_PALETTES[kind], CAPSULE_TILT, CAPSULE_SPIN, part=part,
                                                          emblem=emblem_star))
    Wk = (P(N), P(N))
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    o = int(P(N / 2 - r))
    if part == "bottom":
        # The open cup, seen from slightly above: its rim ellipse (turned with the seam), a dark inside with the light
        # of what's in it glowing up from the bottom, and a bright lip.
        pal = CAPSULE_PALETTES[kind]
        inside = render_sphere(int(P(r) * 2), interior_shader(pal))
        e_h = P(r) * math.sin(CAPSULE_TILT)
        rim_m = mask(Wk)
        draw(rim_m).ellipse([P(N / 2 - r) + 2, P(N / 2) - e_h, P(N / 2 + r) - 2, P(N / 2) + e_h], fill=255)
        rim_m = rim_m.rotate(math.degrees(CAPSULE_SPIN), resample=Image.BICUBIC)
        img.alpha_composite(sph, (o, o))
        ins = Image.new("RGBA", Wk, (0, 0, 0, 0))
        ins.alpha_composite(inside, (o, o))
        inner = grow(rim_m, -P(3))
        ins.putalpha(mul(ins.getchannel("A"), inner))
        img.alpha_composite(tinted(rim_m, (0, 0, 0), 1.0))
        img.alpha_composite(ins)
        glow_col = (255, 214, 120) if kind == "gold" else (200, 228, 255)
        gm = mask(Wk)
        draw(gm).ellipse([P(N / 2 - r * 0.6), P(N / 2) - e_h * 0.2, P(N / 2 + r * 0.6), P(N / 2) + e_h * 1.1], fill=255)
        img.alpha_composite(tinted(mul(blur(gm, P(14)), inner), glow_col, 0.75))
        lipm = sub(rim_m, inner)
        lit = tuple(int(255 * min(1.0, c * 1.15)) for c in pal["top"])
        hl = mul(lipm, profile_v(Wk, P(N / 2) - e_h, P(N / 2) + e_h, lambda u: 255 * (0.35 + 0.65 * u)))
        img.alpha_composite(tinted(lipm, tuple(int(c * 0.55) for c in lit), 1.0))
        img.alpha_composite(tinted(hl, lit, 0.95))
    else:
        img.alpha_composite(sph, (o, o))
    return img.resize((N, N), Image.LANCZOS)


# ---------------------------------------------------------------- effects

def radial_l(N, fn):
    img = Image.new("L", (N, N), 0)
    px = img.load()
    c = (N - 1) / 2
    for y in range(N):
        for x in range(N):
            px[x, y] = int(clamp(fn(math.hypot(x - c, y - c) / (N / 2))) * 255)
    return img


def make_rays():
    N = 512
    Wk = (P(N), P(N))
    c = P(N) / 2
    m = mask(Wk)
    d = draw(m)
    rnd = random.Random(16)
    for k in range(16):
        a = k * 2 * math.pi / 16 + rnd.uniform(-0.06, 0.06)
        w = 0.07 + rnd.uniform(0, 0.05) if k % 2 == 0 else 0.035 + rnd.uniform(0, 0.02)
        L = c * (0.98 if k % 2 == 0 else 0.8)
        d.polygon([(c, c), (c + L * math.cos(a - w), c + L * math.sin(a - w)), (c + L * math.cos(a + w), c + L * math.sin(a + w))],
                  fill=255 if k % 2 == 0 else 190)
    m = blur(m, P(5))
    fall = radial_l(P(N), lambda r: clamp(1 - r) ** 1.3 * smoothstep(0.02, 0.16, r))
    m = mul(m, fall)
    core = radial_l(P(N), lambda r: clamp(1 - r / 0.35) ** 2 * 0.8)
    m = lighter(m, core)
    return tinted(m, (255, 255, 255)).resize((N, N), Image.LANCZOS)


def make_glow():
    m = radial_l(256, lambda r: clamp(1 - r) ** 2.2 * 0.95 + clamp(1 - r / 0.35) ** 2 * 0.3)
    return tinted(m, (255, 255, 255))


def make_sparkle():
    N = 64 * 4
    m = mask((N, N))
    d = draw(m)
    c = N / 2
    for k, (L, w) in enumerate(((0.49, 0.05), (0.26, 0.035))):
        for j in range(4):
            a = j * math.pi / 2 + (math.pi / 4 if k else 0)
            tip = (c + N * L * math.cos(a), c + N * L * math.sin(a))
            s1 = (c + N * w * math.cos(a + math.pi / 2), c + N * w * math.sin(a + math.pi / 2))
            s2 = (c + N * w * math.cos(a - math.pi / 2), c + N * w * math.sin(a - math.pi / 2))
            d.polygon([s1, tip, s2], fill=255 if k == 0 else 170)
    m = blur(m, 2)
    core = radial_l(N, lambda r: clamp(1 - r / 0.4) ** 1.6)
    m = lighter(m, core)
    return tinted(m, (255, 255, 255)).resize((64, 64), Image.LANCZOS)


def make_new_banner():
    N = (256, 128)
    Wk = (P(N[0]), P(N[1]))
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    cx, cy = 128, 64
    # Ribbon tails behind.
    tails = mask(Wk)
    d = draw(tails)
    for sgn in (-1, 1):
        x_in = cx + sgn * 70
        x_out = cx + sgn * 118
        d.polygon([(P(x_in), P(cy - 14)), (P(x_out), P(cy - 14)), (P(x_out - sgn * 14), P(cy + 4)), (P(x_out), P(cy + 22)),
                   (P(x_in), P(cy + 22))], fill=255)
    part(img, tails, [(0, (30, 2, 2)), (128, (120, 18, 12)), (255, (230, 120, 90))], outline=2.0, shadow=(1, 3, 3, 0.6),
         bev=2, bev_k=1.2, top=30, bottom=-40)
    # Folds.
    for sgn in (-1, 1):
        f = mask(Wk)
        x_in = cx + sgn * 70
        draw(f).polygon([(P(x_in), P(cy + 22)), (P(x_in - sgn * 10), P(cy + 30)), (P(x_in - sgn * 10), P(cy + 18))], fill=255)
        img.alpha_composite(tinted(f, (50, 6, 4)))
    # Main plate: a gold-framed red shield-ish banner.
    plate = mask(Wk)
    draw(plate).rounded_rectangle(box((cx - 82, cy - 30, cx + 82, cy + 26)), radius=PW(10), fill=255)
    part(img, plate, BRASS, outline=2.5, shadow=(1, 4, 4, 0.7), bev=4, bev_k=1.4, top=44, bottom=-40)
    inner = mask(Wk)
    draw(inner).rounded_rectangle(box((cx - 74, cy - 23, cx + 74, cy + 19)), radius=PW(6), fill=255)
    img.alpha_composite(material(inner, RED, shade_part(inner, base=132, bev=3, bev_k=-0.9, top=40, bottom=-34)))
    t = text_mask(Wk, "NEW!", P(36), P(cx), P(cy - 2), track=0.06)
    lettering(img, t, outline=2.4, shadow=(1, 2.5, 2, 0.85), bev=2.0, base=160)
    # Little stars at the ends.
    for sx in (cx - 62, cx + 62):
        st = mask(Wk)
        pts = []
        for k in range(10):
            a = -math.pi / 2 + k * math.pi / 5
            rr = 6 if k % 2 == 0 else 2.6
            pts.append((P(sx + rr * math.cos(a)), P(cy - 2 + rr * math.sin(a))))
        draw(st).polygon(pts, fill=255)
        part(img, st, BRASS, outline=1.0, bev=1, bev_k=1.5, top=50, bottom=-30)
    return img.resize(N, Image.LANCZOS)


def make_star():
    """A rarity star for the reveal (#55 step 2): bevelled gold with the sign lettering's outline and shadow, the star
    the approved 05-reveal draft draws. 64x64, centred; the UI lands them one at a time under the name."""
    N = 64
    Wk = (P(N), P(N))
    m = mask(Wk)
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        rr = 26 if k % 2 == 0 else 11.7
        pts.append((P(32 + rr * math.cos(a)), P(33 + rr * math.sin(a))))
    draw(m).polygon(pts, fill=255)
    img = Image.new("RGBA", Wk, (0, 0, 0, 0))
    lettering(img, m, outline=1.8, shadow=(1.0, 1.8, 1.6, 0.8), bev=2.4, base=165)
    return img.resize((N, N), Image.LANCZOS)


def make_stage():
    """Reveal backdrop, opaque: green velvet curtains under a scalloped valance with gold fringe, a spotlight cone and a
    lit pool on wooden boards. Stretch it over the reveal area; the floor line is at 72% of its height."""
    N = 512
    Wk = (P(N), P(N))
    img = Image.new("RGBA", (N, N), (0, 0, 0, 255))
    px = img.load()
    rnd = random.Random(57)
    ph = [rnd.uniform(0, 2 * math.pi) for _ in range(4)]
    floor_y = 0.72
    for y in range(N):
        fy = y / N
        for x in range(N):
            fx = x / N
            if fy < floor_y:
                # Curtain folds: two sines across x that sway a little with height; deep green velvet.
                w = fx * 2 * math.pi
                f = 0.5 + 0.5 * math.sin(w * 6.5 + ph[0] + math.sin(fy * 4 + ph[1]) * 0.5)
                f = 0.7 * f ** 1.4 + 0.3 * (0.5 + 0.5 * math.sin(w * 13 + ph[2]))
                v = 0.10 + 0.30 * f
                spot = clamp(1 - math.hypot((fx - 0.5) / 0.36, (fy - 0.50) / 0.55)) ** 1.1
                v *= 0.55 + 1.25 * spot
                col = (v * 0.36, v * 0.74, v * 0.36)
                # Floor bounce on the curtain's hem.
                hem = smoothstep(floor_y - 0.12, floor_y, fy)
                col = (col[0] + hem * 0.06, col[1] + hem * 0.05, col[2] + hem * 0.02)
            else:
                # Boards: perspective lines converging to the centre, a warm light pool.
                t = (fy - floor_y) / (1 - floor_y)
                xs = (fx - 0.5) / (0.6 + 0.9 * t)
                board = 0.5 + 0.5 * math.cos(xs * math.pi * 9)
                seam = smoothstep(0.92, 1.0, board)
                pool = clamp(1 - math.hypot((fx - 0.5) / 0.38, (fy - (floor_y + 0.12)) / 0.11)) ** 0.9
                v = 0.14 + 0.62 * pool
                v *= 1 - 0.45 * seam
                v *= 0.9 + 0.1 * math.sin(fx * 57 + ph[3])
                col = (v * 0.92, v * 0.64, v * 0.34)
            vig = clamp(math.hypot(fx - 0.5, (fy - 0.48) * 1.1) / 0.72) ** 2
            col = [cc * (1 - 0.75 * vig) for cc in col]
            px[x, y] = (int(clamp(col[0]) * 255), int(clamp(col[1]) * 255), int(clamp(col[2]) * 255), 255)
    img = img.resize(Wk, Image.BICUBIC)
    # Stage lip: a dark edge where the boards meet the curtain, with a gold strip.
    lip = mask(Wk)
    draw(lip).rectangle([0, P(N * floor_y) - P(3), P(N), P(N * floor_y) + P(2)], fill=255)
    img.alpha_composite(tinted(blur(lip, P(1.5)), (10, 6, 2), 0.8))
    strip = mask(Wk)
    draw(strip).rectangle([0, P(N * floor_y) + P(2), P(N), P(N * floor_y) + P(4)], fill=255)
    img.alpha_composite(tinted(mul(strip, profile_h(Wk, 0, P(N), lambda u: 255 * clamp(1 - abs(u - 0.5) / 0.5) ** 0.7)),
                               (230, 180, 90), 0.8))
    # Spotlight cone from above.
    cone = mask(Wk)
    draw(cone).polygon([(P(N * 0.44), 0), (P(N * 0.56), 0), (P(N * 0.86), P(N * 0.86)), (P(N * 0.14), P(N * 0.86))], fill=255)
    cone = mul(blur(cone, P(26)), profile_v(Wk, 0, P(N * 0.86), lambda u: 255 * (1 - u) ** 0.8))
    img.alpha_composite(tinted(cone, (255, 236, 190), 0.16))
    # Valance: a scalloped green swag across the top with gold fringe.
    val = mask(Wk)
    d = draw(val)
    d.rectangle([0, 0, P(N), P(30)], fill=255)
    sw = N / 6
    for k in range(6):
        d.chord([P(k * sw), P(30 - 26), P((k + 1) * sw), P(30 + 26)], 0, 180, fill=255)
    vsh = shade_part(val, base=118, bev=6, bev_k=1.2, top=30, bottom=-20)
    scal = profile_h(Wk, 0, P(N), lambda u: 128 + 40 * math.sin(u * 6 * math.pi * 2 + 1.2))
    vsh = add_signed(vsh, scal, 0.4)
    img.alpha_composite(tinted(scale_l(blur(offset(val, 0, P(6)), P(6)), 0.8), (0, 0, 0)))
    img.alpha_composite(material(val, GREEN_DEEP, vsh))
    fringe = sub(grow(val, P(5)), val)
    img.alpha_composite(material(fringe, BRASS, add_signed(flat(Wk, 150), grain(Wk, 3, 40))))
    for k in range(7):
        tx = k * sw
        t = mask(Wk)
        draw(t).polygon([(P(tx - 4), P(50)), (P(tx + 4), P(50)), (P(tx + 6), P(70)), (P(tx - 6), P(70))], fill=255)
        circle(t, tx, 48, 5)
        part(img, t, BRASS, outline=1.2, bev=2, bev_k=1.3, top=40, bottom=-30)
    return img.resize((N, N), Image.LANCZOS)


# ---------------------------------------------------------------- main

_BODY = []


def body_part(k):
    """body: rows 0..511 of the full body; body_low: rows 512..767."""
    if not _BODY:
        _BODY.append(make_body_full())
    full = _BODY[0]
    return full.crop((0, 0, 512, 512)) if k == 0 else full.crop((0, 512, 512, 768))



JOBS = [
    ("body", lambda: body_part(0)),
    ("body_low", lambda: body_part(1)),
    ("dome_pile", make_dome_pile),
    ("lights_a", lambda: make_lights(0)),
    ("lights_b", lambda: make_lights(1)),
    ("sign_glow", make_sign_glow),
    ("crank_arm", make_crank_arm),
    ("crank_knob", make_crank_knob),
    ("crank_hub", make_crank_hub),
    ("dial_face", make_dial_face),
    ("dial_needle", make_dial_needle),
    ("tray_lip", make_tray_lip),
    ("capsule_silver", lambda: make_capsule("silver")),
    ("capsule_gold", lambda: make_capsule("gold")),
    ("capsule_silver_top", lambda: make_capsule("silver", "top")),
    ("capsule_silver_bottom", lambda: make_capsule("silver", "bottom")),
    ("capsule_gold_top", lambda: make_capsule("gold", "top")),
    ("capsule_gold_bottom", lambda: make_capsule("gold", "bottom")),
    ("capsule_silver_sm", lambda: make_capsule("silver", small=True)),
    ("capsule_gold_sm", lambda: make_capsule("gold", small=True)),
    ("rays", make_rays),
    ("glow", make_glow),
    ("sparkle", make_sparkle),
    ("new_banner", make_new_banner),
    ("stage", make_stage),
    ("star", make_star),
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
