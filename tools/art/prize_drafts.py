"""Draft composites for Gizzik's Prize-o-Matic (issue #55): places the layers from make_prize.py at real size inside a
screenshot of the real Recruit window, so the art can be judged before any UI is built.

Run from the repo root after make_prize.py:
    python -I tools/art/prize_drafts.py [--scale 0.9] [--shot path/to/04-recruit-ready.png] [--out _scratch/prize-drafts]

Inputs: the layer PNGs in PuzzlesPeons/Media/Prize, a 538x891 screenshot of Recruit > Draw at UI scale 1.0
(default: _scratch/shots-spend-now/04-recruit-ready.png, or --shot; the dark button comes from --shot2), the client font
and a creature icon from tools/emulator/client-art (or $PP_CLIENT_ART). Layers are scaled with bilinear filtering,
like the client, so a draft is never sharper than the game will be.
Writes 01-at-rest.png, 02-mid-pull.png, 03-capsule-silver.png, 04-capsule-gold.png, 05-reveal.png and
contact-sheet.png.
"""

import argparse
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont  # noqa: E402

import make_prize as MP  # noqa: E402

ROOT = MP.ROOT
MEDIA = MP.OUT

# Window regions in the 538x891 screenshot.
TAB = (23, 92, 515, 816)          # everything between the Draw/Shop tabs and the nav divider is repainted
PANEL = (34, 96, 504, 738)        # the machine's framed stage
RED_BTN = (294, 181, 494, 221)    # "Draw: 5 Candles" in 04-recruit-ready.png
DARK_BTN = (316, 484, 438, 526)   # "Done" in 10-reveal-certain-3-star.png
SHOT2 = None


def client_art():
    return os.environ.get("PP_CLIENT_ART") or os.path.join(ROOT, "tools", "emulator", "client-art")


def ui_font(px):
    return ImageFont.truetype(os.path.join(client_art(), "fonts", "frizqt__.ttf"), px)


def layer(name):
    return Image.open(os.path.join(MEDIA, name + ".png")).convert("RGBA")


def scaled(img, s):
    w, h = img.size
    return img.resize((max(1, round(w * s)), max(1, round(h * s))), Image.BILINEAR)


def rotated(img, deg_cw):
    return img.rotate(-deg_cw, resample=Image.BICUBIC)


def put(canvas, img, x, y, blend="BLEND", alpha=1.0):
    """Composite img with its top left at (x, y) (floats are rounded)."""
    x, y = int(round(x)), int(round(y))
    if alpha < 1.0:
        img = img.copy()
        img.putalpha(img.getchannel("A").point(lambda v: int(v * alpha)))
    if blend == "ADD":
        rgb = Image.new("RGB", canvas.size, (0, 0, 0))
        pre = Image.composite(img.convert("RGB"), Image.new("RGB", img.size, (0, 0, 0)), img.getchannel("A"))
        rgb.paste(pre, (x, y))
        out = ImageChops.add(canvas.convert("RGB"), rgb)
        canvas.paste(out.convert("RGBA"))
    else:
        canvas.alpha_composite(img, (x, y)) if x >= 0 and y >= 0 else _paste_clip(canvas, img, x, y)


def _paste_clip(canvas, img, x, y):
    tmp = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    tmp.paste(img, (x, y))
    canvas.alpha_composite(tmp)


def put_center(canvas, img, cx, cy, blend="BLEND", alpha=1.0):
    put(canvas, img, cx - img.size[0] / 2, cy - img.size[1] / 2, blend, alpha)


def tint(img, col, alpha=1.0):
    out = Image.new("RGBA", img.size, col + (0,))
    out.putalpha(img.getchannel("A").point(lambda v: int(v * alpha)))
    return out


def colorize(img, col):
    """Multiply an image's RGB by col (0..255), keep alpha (like SetVertexColor)."""
    r, g, b, a = img.split()
    r = r.point(lambda v: v * col[0] // 255)
    g = g.point(lambda v: v * col[1] // 255)
    b = b.point(lambda v: v * col[2] // 255)
    return Image.merge("RGBA", (r, g, b, a))


def text(canvas, s, x, y, px, col=(255, 209, 0), anchor="mm", shadow=True, outline=0):
    d = ImageDraw.Draw(canvas)
    f = ui_font(px)
    if outline:
        for ox in range(-outline, outline + 1):
            for oy in range(-outline, outline + 1):
                if ox or oy:
                    d.text((x + ox, y + oy), s, font=f, fill=(0, 0, 0, 255), anchor=anchor)
    if shadow:
        d.text((x + 1, y + 1), s, font=f, fill=(0, 0, 0, 255), anchor=anchor)
    d.text((x, y), s, font=f, fill=col + (255,), anchor=anchor)


# ---------------------------------------------------------------- window

def backdrop(shot):
    win = Image.open(shot).convert("RGBA")
    assert win.size == (538, 891), "expected a 538x891 Recruit screenshot, got %s" % (win.size,)
    return win


def paint_tab(win):
    """Repaint the Draw tab area with the window's dark leather, then a framed stage panel for the machine."""
    x0, y0, x1, y1 = TAB
    w, h = x1 - x0, y1 - y0
    bg = Image.new("RGBA", (w, h))
    px = bg.load()
    for y in range(h):
        for x in range(w):
            # Window background: dark brown, a touch lighter in the middle.
            q = math.hypot((x - w / 2) / (w * 0.7), (y - h * 0.4) / (h * 0.8))
            v = 1.0 - 0.35 * min(1.0, q)
            px[x, y] = (int(30 * v), int(17 * v), int(7 * v), 255)
    noise = MP.value_noise((w, h), 40, 3, octaves=3, amp=0.25)
    bg = Image.composite(bg, Image.new("RGBA", (w, h), (0, 0, 0, 255)), noise.point(lambda v: int(200 + (v - 128) * 0.6)))
    win.paste(bg, (x0, y0))
    # Stage panel: a bordered inset like the old offer box, with a soft warm light behind the machine.
    px0, py0, px1, py1 = PANEL
    pw, ph = px1 - px0, py1 - py0
    panel = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    pp = panel.load()
    for y in range(ph):
        for x in range(pw):
            q = math.hypot((x - pw * 0.47) / (pw * 0.62), (y - ph * 0.42) / (ph * 0.62))
            v = max(0.0, 1.0 - q)
            pp[x, y] = (int(22 + 46 * v ** 1.4), int(13 + 30 * v ** 1.4), int(6 + 12 * v ** 1.4), 255)
    m = Image.new("L", (pw, ph), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, pw - 1, ph - 1], radius=6, fill=255)
    panel.putalpha(m)
    win.alpha_composite(panel, (px0, py0))
    d = ImageDraw.Draw(win)
    d.rounded_rectangle([px0, py0, px1 - 1, py1 - 1], radius=6, outline=(120, 92, 46, 255), width=2)
    d.rounded_rectangle([px0 + 2, py0 + 2, px1 - 3, py1 - 3], radius=5, outline=(12, 6, 2, 255), width=1)


def button(win, kind, label, box, src_win):
    """Rebuild a client button at box from a crop of a real one, with a new label."""
    sx0, sy0, sx1, sy1 = RED_BTN if kind == "red" else DARK_BTN
    src = (src_win if kind == "red" else SHOT2).crop((sx0, sy0, sx1, sy1))
    sw, sh = src.size
    bx0, by0, bx1, by1 = box
    bw, bh = bx1 - bx0, by1 - by0
    cap = 14
    mid_col = src.crop((cap, 0, cap + 4, sh)).resize((max(1, bw - 2 * cap), sh), Image.BILINEAR)
    out = Image.new("RGBA", (bw, sh))
    out.paste(src.crop((0, 0, cap, sh)), (0, 0))
    out.paste(mid_col, (cap, 0))
    out.paste(src.crop((sw - cap, 0, sw, sh)), (bw - cap, 0))
    out = out.resize((bw, bh), Image.BILINEAR)
    win.alpha_composite(out.convert("RGBA"), (bx0, by0))
    col = (255, 209, 0) if kind == "red" else (238, 230, 214)
    text(win, label, bx0 + bw / 2, by0 + bh / 2, 14, col)


# ---------------------------------------------------------------- the machine

class Machine:
    def __init__(self, s, ox, oy):
        self.s, self.ox, self.oy = s, ox, oy
        self.L = {n: layer(n) for n, _ in MP.JOBS}

    def at(self, bx, by):
        return self.ox + bx * self.s, self.oy + by * self.s

    def draw(self, win, crank=0.0, lights=("a",), glow=False, tick=6, tray=None, pile_rot=0.0, quip=None):
        s = self.s
        L = self.L
        dcx, dcy, _ = MP.DOME
        c = scaled(rotated(L["dome_pile"], pile_rot), s)
        x, y = self.at(dcx, dcy)
        put_center(win, c, x, y)
        put(win, scaled(L["body"], s), self.ox, self.oy)
        put(win, scaled(L["body_low"], s), self.ox, self.oy + 512 * s)
        if quip:
            tx0, ty0, tx1, ty1 = MP.TICKER
            qx, qy = self.at((tx0 + tx1) / 2, (ty0 + ty1) / 2 + 0.5)
            text(win, quip, qx, qy, max(9, int(round(12 * s))), (255, 214, 120), shadow=False)
        for which in lights:
            put(win, scaled(L["lights_" + which], s), self.ox, self.oy, "ADD")
        if glow:
            put(win, scaled(L["sign_glow"], s), self.ox, self.oy, "ADD")
        # Dial.
        fx, fy = self.at(*MP.DIAL)
        put_center(win, scaled(L["dial_face"], s), fx, fy)
        put_center(win, scaled(rotated(L["dial_needle"], tick * MP.DIAL_SWEEP / 14.0), s), fx, fy)
        # Tray capsule and lip.
        if tray:
            tx, ty = self.at(*MP.TRAY)
            put_center(win, scaled(L["capsule_%s_sm" % tray], s), tx, ty)
        lx, ly = self.at(*MP.TRAY_LIP_AT)
        put(win, scaled(L["tray_lip"], s), lx, ly)
        # Crank: shadow, arm, knob, hub.
        deg = crank * 180.0
        hx, hy = self.at(*MP.HUB)
        arm = scaled(rotated(L["crank_arm"], deg), s)
        put_center(win, tint(arm, (0, 0, 0), 0.35), hx + 4 * s, hy + 5 * s)
        put_center(win, arm, hx, hy)
        a = math.radians(deg)
        kx, ky = hx + MP.ARM * s * math.sin(a), hy - MP.ARM * s * math.cos(a)
        put_center(win, scaled(L["crank_knob"], s), kx, ky)
        put_center(win, scaled(L["crank_hub"], s), hx, hy)


def shaken(win_before, win_after, angle, samples=7):
    """Fake shake for a still: average a few rotations of the machine about its feet, so it blurs most at the top."""
    region = PANEL
    crop = win_after.crop(region)
    pivot = (crop.size[0] * 0.47, crop.size[1] - 20)
    acc = None
    for k in range(samples):
        a = -angle + 2 * angle * k / (samples - 1)
        r = crop.rotate(a, resample=Image.BICUBIC, center=pivot)
        acc = r if acc is None else Image.blend(acc, r, 1.0 / (k + 1))
    # Keep a sharper copy at the end of the swing on top, so it reads as motion, not a smudge.
    sharp = crop.rotate(angle * 0.8, resample=Image.BICUBIC, center=pivot)
    out = Image.blend(acc, sharp, 0.45)
    base = win_before.crop(region)
    mask = Image.new("L", out.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([3, 3, out.size[0] - 4, out.size[1] - 4], radius=5, fill=255)
    base.paste(out, (0, 0), mask)
    win_after.paste(base, region[:2])


def rates_and_buttons(win, src_win, left_label="Turn: 5 Candles", right_label="Pool and rates"):
    y = PANEL[3] + 16
    f = ui_font(13)
    d = ImageDraw.Draw(win)
    a, b = "3-star 10%", "2-star 90%"
    gap = 22
    wa, wb = d.textlength(a, font=f), d.textlength(b, font=f)
    x0 = (PANEL[0] + PANEL[2]) / 2 - (wa + gap + wb) / 2
    text(win, a, x0, y, 13, (255, 209, 0), anchor="lm")
    text(win, b, x0 + wa + gap, y, 13, (230, 222, 205), anchor="lm")
    cx = x0 + wa + gap / 2
    d.ellipse([cx - 2, y - 2, cx + 2, y + 2], fill=(160, 130, 70, 255))
    button(win, "red", left_label, (36, 768, 300, 806), src_win)
    button(win, "dark", right_label, (310, 768, 502, 806), src_win)


def stage(win, alpha=1.0):
    st = layer("stage").resize((PANEL[2] - PANEL[0] - 4, PANEL[3] - PANEL[1] - 4), Image.BILINEAR)
    put(win, st, PANEL[0] + 2, PANEL[1] + 2, alpha=alpha)


FLOOR_Y = PANEL[1] + 2 + 0.72 * (PANEL[3] - PANEL[1] - 4)


def star(win, cx, cy, r, col=(255, 210, 60)):
    """A bevelled gold star, drawn with the same lettering treatment as the sign."""
    N = int(r * 2 + 16)
    W = (N * 2, N * 2)
    m = Image.new("L", W, 0)
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        rr = r if k % 2 == 0 else r * 0.45
        pts.append((N + rr * 2 * math.cos(a), N + rr * 2 * math.sin(a)))
    ImageDraw.Draw(m).polygon(pts, fill=255)
    img = Image.new("RGBA", W, (0, 0, 0, 0))
    MP.S, old = 2, MP.S
    MP.lettering(img, m, outline=1.2, shadow=(0.8, 1.4, 1.2, 0.8), bev=1.4, base=165)
    MP.S = old
    img = img.resize((N, N), Image.LANCZOS)
    put_center(win, img, cx, cy)


# ---------------------------------------------------------------- scenes

def scene_rest(shot, s):
    src = backdrop(shot)
    win = src.copy()
    paint_tab(win)
    m = machine_for(s)
    m.draw(win, crank=0.0, lights=("a",), tick=6, quip="Step right up! Every capsule a winner!")
    rates_and_buttons(win, src)
    return win


def scene_pull(shot, s):
    src = backdrop(shot)
    win = src.copy()
    paint_tab(win)
    before = win.copy()
    m = machine_for(s)
    m.draw(win, crank=0.5, lights=("a", "b"), glow=True, tick=6, pile_rot=4.0, tray="silver",
           quip="Whirr, clunk, here it comes!")
    shaken(before, win, 0.9)
    rates_and_buttons(win, src)
    return win


def machine_for(s):
    """Centre the machine at rest (sign to crank knob, body x 40..407) on the panel; the crank's sweep may poke over the
    panel's right border mid-pull. Feet stand a little above the panel's bottom."""
    pw = PANEL[2] - PANEL[0]
    ox = PANEL[0] + pw / 2 - (40 + 407) / 2 * s
    oy = PANEL[3] - 8 - (MP.FLOOR + 14) * s
    return Machine(s, ox, oy)


def scene_capsule(shot, s, kind):
    src = backdrop(shot)
    win = src.copy()
    paint_tab(win)
    m = machine_for(s)
    m.draw(win, crank=1.0, lights=("a", "b"), glow=True, tick=6)
    stage(win, 1.0)
    L = m.L
    cx, cy = (PANEL[0] + PANEL[2]) / 2, FLOOR_Y - 120
    glow_col = (255, 226, 150) if kind == "gold" else (180, 214, 255)
    if kind == "gold":
        put_center(win, colorize(scaled(rotated(L["rays"], 8), 1.0), (255, 196, 80)), cx, cy, "ADD", 0.5)
    put_center(win, colorize(scaled(L["glow"], 1.7), glow_col), cx, cy, "ADD", 0.7)
    sh = Image.new("L", (260, 70), 0)
    ImageDraw.Draw(sh).ellipse([40, 20, 220, 50], fill=230)
    sh = sh.filter(ImageFilter.GaussianBlur(8))
    put_center(win, tint(Image.merge("RGBA", (sh, sh, sh, sh)), (0, 0, 0), 0.85), cx, FLOOR_Y + 36)
    cap = scaled(L["capsule_%s" % kind], 0.86)
    put_center(win, rotated(cap, -8), cx, cy)
    for (dx, dy, sc) in ((-104, -66, 0.9), (92, -100, 0.6), (108, 34, 0.75), (-84, 76, 0.5)):
        put_center(win, colorize(scaled(L["sparkle"], sc), glow_col), cx + dx, cy + dy, "ADD")
    rates_and_buttons(win, src)
    return win


def scene_reveal(shot, s):
    src = backdrop(shot)
    win = src.copy()
    paint_tab(win)
    m = machine_for(s)
    m.draw(win, crank=1.0, lights=("a", "b"), tick=0)
    stage(win, 1.0)
    L = m.L
    cx, cy = (PANEL[0] + PANEL[2]) / 2, PANEL[1] + 262
    put_center(win, colorize(scaled(rotated(L["rays"], 14), 1.15), (255, 205, 90)), cx, cy, "ADD", 0.85)
    put_center(win, colorize(scaled(L["glow"], 2.2), (255, 230, 160)), cx, cy, "ADD", 0.85)
    # Halves flying apart.
    put_center(win, rotated(scaled(L["capsule_gold_top"], 0.62), -32), cx - 150, cy - 120)
    put_center(win, rotated(scaled(L["capsule_gold_bottom"], 0.62), 26), cx + 152, cy + 70)
    # Creature stand-in: the portrait icon in the gold ring, on a floor shadow.
    icon_path = os.path.join(client_art(), "interface", "icons", "inv_misc_head_gnoll_01.png")
    icon = Image.open(icon_path).convert("RGBA").resize((150, 150), Image.BILINEAR)
    disc = Image.new("L", (150, 150), 0)
    ImageDraw.Draw(disc).ellipse([4, 4, 146, 146], fill=255)
    icon.putalpha(disc)
    put_center(win, icon, cx, cy)
    ring = Image.open(os.path.join(ROOT, "PuzzlesPeons", "Media", "Orbs", "portrait_ring.png")).convert("RGBA")
    put_center(win, ring.resize((170, 170), Image.BILINEAR), cx, cy)
    for (dx, dy, sc) in ((-110, -40, 1.0), (120, -90, 0.7), (96, 110, 0.6), (-130, 80, 0.8), (20, -140, 0.55)):
        put_center(win, colorize(scaled(L["sparkle"], sc), (255, 236, 170)), cx + dx, cy + dy, "ADD")
    # Name, stars, NEW!
    text(win, "Hogger", cx, FLOOR_Y + 40, 24, (255, 209, 0), outline=1)
    for k in range(3):
        star(win, cx + (k - 1) * 40, FLOOR_Y + 82, 15)
    put_center(win, scaled(L["new_banner"], 0.8), cx + 104, cy - 92)
    rates_and_buttons(win, src, "Back to the machine", "Done")
    return win


def contact_sheet():
    names = [n for n, _ in MP.JOBS]
    tiles = []
    for n in names:
        img = layer(n)
        w, h = img.size
        f = min(1.0, 256 / max(w, h))
        tiles.append((n, img.resize((max(1, int(w * f)), max(1, int(h * f))), Image.BILINEAR), (w, h)))
    cols = 4
    cw, ch = 276, 300
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cw, rows * ch), (24, 18, 12, 255))
    for i, (n, img, size) in enumerate(tiles):
        x0, y0 = (i % cols) * cw + 10, (i // cols) * ch + 10
        cb = Image.new("RGBA", (256, 256))
        cp = cb.load()
        for y in range(256):
            for x in range(256):
                v = 70 if ((x // 16) + (y // 16)) % 2 else 100
                cp[x, y] = (v, v, v, 255)
        if n in ("lights_a", "lights_b", "sign_glow", "rays", "glow", "sparkle"):
            # ADD layers: show on black, the way they light up.
            cb = Image.new("RGBA", (256, 256), (8, 8, 8, 255))
            pre = Image.composite(img.convert("RGB"), Image.new("RGB", img.size, (0, 0, 0)), img.getchannel("A"))
            tmp = Image.new("RGB", (256, 256), (0, 0, 0))
            tmp.paste(pre, ((256 - img.size[0]) // 2, (256 - img.size[1]) // 2))
            cb = ImageChops.add(cb.convert("RGB"), tmp).convert("RGBA")
        else:
            cb.alpha_composite(img, ((256 - img.size[0]) // 2, (256 - img.size[1]) // 2))
        sheet.paste(cb, (x0, y0))
        text(sheet, "%s  %dx%d" % (n, size[0], size[1]), x0 + 128, y0 + 270, 13, (240, 220, 170), shadow=False)
    return sheet


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--scale", type=float, default=0.9)
    shots = os.path.join(ROOT, "_scratch", "shots-spend-now")
    ap.add_argument("--shot", default=os.path.join(shots, "04-recruit-ready.png"))
    ap.add_argument("--shot2", default=os.path.join(shots, "10-reveal-certain-3-star.png"),
                    help="a screenshot with the dark Done button")
    ap.add_argument("--out", default=os.path.join(ROOT, "_scratch", "prize-drafts"))
    a = ap.parse_args()
    shot = os.path.abspath(a.shot)
    os.makedirs(a.out, exist_ok=True)
    global SHOT2
    SHOT2 = Image.open(a.shot2).convert("RGBA")
    scenes = [
        ("01-at-rest", lambda: scene_rest(shot, a.scale)),
        ("02-mid-pull", lambda: scene_pull(shot, a.scale)),
        ("03-capsule-silver", lambda: scene_capsule(shot, a.scale, "silver")),
        ("04-capsule-gold", lambda: scene_capsule(shot, a.scale, "gold")),
        ("05-reveal", lambda: scene_reveal(shot, a.scale)),
    ]
    for name, fn in scenes:
        img = fn()
        img.convert("RGB").save(os.path.join(a.out, name + ".png"))
        print("wrote", name)
    contact_sheet().convert("RGB").save(os.path.join(a.out, "contact-sheet.png"))
    print("wrote contact-sheet")


if __name__ == "__main__":
    main()
