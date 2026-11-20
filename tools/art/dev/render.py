"""Renders a region dump from tools/art/dev/wowstub.lua (W.dump) to a PNG, for eyeballing layout.

  python -I tools/art/dev/render.py <dump.tsv> <out.png> [left bottom right top] [scale]

Not a WoW renderer: textures come from the addon's PNG twins and tools/emulator/client-art;
missing client textures draw as labelled grey squares; fonts are Arial Bold. Models are not drawn
(the PlayerModel area shows whatever regions sit under/over it).
"""

import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
ADDON_PREFIX = "interface\\addons\\puzzlespeons\\"
CLIENT_ART = os.path.join(ROOT, "tools", "emulator", "client-art")
FONT = "C:/Windows/Fonts/arialbd.ttf"

_cache = {}


def load_texture(path):
    key = path.lower()
    if key in _cache:
        return _cache[key]
    img = None
    if key.startswith(ADDON_PREFIX):
        rel = path[len(ADDON_PREFIX):].replace("\\", "/")
        for ext in (".png", ""):
            p = os.path.join(ROOT, "PuzzlesPeons", rel + ext)
            if os.path.isfile(p):
                img = Image.open(p).convert("RGBA")
                break
    else:
        rel = key.replace("\\", "/")
        p = os.path.join(CLIENT_ART, rel + ".png")
        if os.path.isfile(p):
            img = Image.open(p).convert("RGBA")
    if img is None:
        img = Image.new("RGBA", (64, 64), (90, 90, 90, 255))
        d = ImageDraw.Draw(img)
        d.rectangle([0, 0, 63, 63], outline=(200, 60, 200, 255), width=2)
        name = key.split("\\")[-1][:10]
        d.text((4, 26), name, fill=(255, 255, 255, 255))
    _cache[key] = img
    return img


def main():
    src, out = sys.argv[1], sys.argv[2]
    crop = [float(v) for v in sys.argv[3:7]] if len(sys.argv) >= 7 else None
    scale = float(sys.argv[7]) if len(sys.argv) >= 8 else 1.0
    rows = []
    with open(src, encoding="utf-8", errors="replace") as f:
        for n, line in enumerate(f):
            p = line.rstrip("\n").split("\t")
            if len(p) < 20:
                continue
            rows.append((int(p[0]), int(float(p[1])), int(p[2]), int(float(p[3])), n, p))
    rows.sort()
    if crop:
        L, B, R, T = crop
    else:
        L, B = 0, 0
        R = max(float(r[5][6]) for r in rows)
        T = max(float(r[5][7]) for r in rows)
    W, H = int((R - L) * scale), int((T - B) * scale)
    canvas = Image.new("RGBA", (W, H), (12, 10, 8, 255))

    def to_px(x, y):
        return (x - L) * scale, (T - y) * scale

    for _, _, _, _, _, p in rows:
        l, b, r, t = map(float, p[4:8])
        kind, what = p[8], p[9]
        cr, cg, cb, a = map(float, p[10:14])
        blend = p[14]
        rot = float(p[15])
        tc = [float(v) for v in p[16].split(",")]
        fsize = float(p[17])
        desat = p[18] == "1"
        clip = [float(v) for v in p[19].split(",")]
        x0, y0 = to_px(l, t)
        x1, y1 = to_px(r, b)
        w, h = int(round(x1 - x0)), int(round(y1 - y0))
        cx0, cy0 = to_px(max(clip[0], L - 1), min(clip[3], T + 1))
        cx1, cy1 = to_px(min(clip[2], R + 1), max(clip[1], B - 1))
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        if kind == "text":
            size = max(6, int(fsize * scale * 0.9))
            try:
                font = ImageFont.truetype(FONT, size)
            except OSError:
                font = ImageFont.load_default()
            d = ImageDraw.Draw(layer)
            col = (int(cr * 255), int(cg * 255), int(cb * 255), int(a * 255))
            tw = d.textlength(what, font=font)
            # Centre in its rect when the rect has a size, else draw at the anchor.
            if w > 2:
                tx = x0 + (w - tw) / 2
            else:
                tx = x0 - tw / 2
            ty = y0 + (h - size) / 2 if h > 2 else y0 - size / 2
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                d.text((tx + ox, ty + oy), what, font=font, fill=(0, 0, 0, int(a * 255)))
            d.text((tx, ty), what, font=font, fill=col)
        elif w > 0 and h > 0:
            if kind == "color":
                img = Image.new("RGBA", (w, h), (int(cr * 255), int(cg * 255), int(cb * 255), int(a * 255)))
            else:
                src_img = load_texture(what)
                sw, sh = src_img.size
                box = (int(tc[0] * sw), int(tc[2] * sh), max(int(tc[0] * sw) + 1, int(tc[1] * sw)),
                       max(int(tc[2] * sh) + 1, int(tc[3] * sh))) if len(tc) == 4 else (0, 0, sw, sh)
                img = src_img.crop(box).resize((w, h), Image.BILINEAR)
                if desat:
                    g = img.convert("L")
                    img = Image.merge("RGBA", (g, g, g, img.getchannel("A")))
                rch, gch, bch, ach = img.split()
                rch = rch.point(lambda v: int(v * cr))
                gch = gch.point(lambda v: int(v * cg))
                bch = bch.point(lambda v: int(v * cb))
                ach = ach.point(lambda v: int(v * a))
                img = Image.merge("RGBA", (rch, gch, bch, ach))
                if abs(rot) > 1e-3:
                    img = img.rotate(math.degrees(rot), resample=Image.BICUBIC, expand=False)
            layer.paste(img, (int(round(x0)), int(round(y0))))
        # Clip.
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).rectangle([cx0, cy0, cx1, cy1], fill=255)
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
        if blend == "ADD":
            rgb = layer.convert("RGB")
            al = layer.getchannel("A")
            premul = ImageChops.multiply(rgb, Image.merge("RGB", (al, al, al)))
            base = canvas.convert("RGB")
            canvas = Image.merge("RGBA", (*ImageChops.add(base, premul).split(), canvas.getchannel("A")))
        else:
            canvas.alpha_composite(layer)
    canvas.save(out)
    print("wrote", out, canvas.size)


if __name__ == "__main__":
    main()
