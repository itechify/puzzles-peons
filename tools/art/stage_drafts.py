"""Tiling checks for the stage scenery (issue #60): each layer from make_stage.py repeated three times side by side,
a 4x zoom of each seam, and a measured seam score, so a seam can be judged by eye and by number.

Run from the repo root after make_stage.py:
    python -I tools/art/stage_drafts.py [dungeon=deadmines] [--out _scratch/stage-drafts]

Writes tile-<layer>.png (three tiles at display size; transparent layers over a dark checkerboard, with ticks under
the seams), seam-<layer>.png (a 4x zoom across both seams), seams.txt, and comp-<dungeon>.png: the three layers
stacked as the battle stage draws them (400 x 218, far y 0 / mid y 0 / floor y 88 at speeds 0.25 / 0.6 / 1), at
camera 0 (floor 1 at rest), 400 and 1300, each above a copy with the text zones and the feet line marked.
The shots in the real battle window come from node tools/qa/shots_stage.mjs.

The seam score compares the colour step across the seam (last column to first column) with the steps between
neighbouring columns inside the tile: 1.0 means the seam is as smooth as any other column. A layer passes under 1.5.
"""

import argparse
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
MEDIA = os.path.join(ROOT, "PuzzlesPeons", "Media", "Stage")
LAYERS = ("far", "mid", "floor")


def column_step(img, x0, x1):
    """Mean absolute RGBA difference between columns x0 and x1 (premultiplied, so invisible pixels don't count)."""
    a = img.load()
    h = img.size[1]
    tot = 0.0
    for y in range(h):
        p, q = a[x0, y], a[x1, y]
        pa, qa = p[3] / 255.0, q[3] / 255.0
        tot += sum(abs(p[i] * pa - q[i] * qa) for i in range(3)) + abs(p[3] - q[3])
    return tot / h


def seam_score(img):
    w = img.size[0]
    seam = column_step(img, w - 1, 0)
    inner = [column_step(img, x, x + 1) for x in range(0, w - 1, max(1, w // 128))]
    inner.sort()
    typical = inner[len(inner) // 2] or 1e-6
    return seam / typical, seam, typical


def checker(size, a=(26, 24, 28), b=(38, 36, 42), cell=8):
    bg = Image.new("RGBA", size, a + (255,))
    d = ImageDraw.Draw(bg)
    for y in range(0, size[1], cell):
        for x in range(0, size[0], cell):
            if (x // cell + y // cell) % 2:
                d.rectangle([x, y, x + cell - 1, y + cell - 1], fill=b + (255,))
    return bg


GEOM = {"far": (0, 0.25), "mid": (0, 0.6), "floor": (88, 1.0)}   # y, speed (Content/StageArt.lua)
CAMS = (0, 400, 1300)
ZONES = ((3, 18, (120, 200, 255)), (20, 140, (255, 210, 80)), (134, 148, (120, 255, 120)), (148, 216, (255, 120, 255)))


def stage_at(imgs, cam):
    can = Image.new("RGBA", (400, 218), (0, 0, 0, 255))
    for name in LAYERS:
        img = imgs.get(name)
        if img is None:
            continue
        y, speed = GEOM[name]
        w = img.size[0]
        x = -(int(round(cam * speed)) % w)
        while x < 400:
            can.alpha_composite(img, (x, y)) if x >= 0 else can.alpha_composite(img.crop((-x, 0, w, img.size[1])), (0, y))
            x += w
    return can


# The text zones' brightness budget (luma, 0..255) at each camera: (y0, y1, label, max mean, max 98th percentile).
# The Deadmines, the approved bar, measures about 25/103, 38/155, 35/110 and 19/48 at camera 0.
BUDGET = ((3, 18, "names", 40, 130), (20, 110, "hits", 52, 175), (110, 146, "feet", 50, 130), (146, 216, "intents", 26, 64))


def luma_report(imgs):
    """Lines of zone brightness per camera, and whether every zone is inside its budget."""
    lines, ok = [], True
    for cam in CAMS:
        c = stage_at(imgs, cam).convert("L")
        parts = []
        for y0, y1, label, m_max, p_max in BUDGET:
            crop = c.crop((0, y0, 400, y1))
            hist = crop.histogram()
            tot = sum(hist)
            mean = sum(v * n for v, n in enumerate(hist)) / tot
            acc, p98 = 0, 255
            for v, n in enumerate(hist):
                acc += n
                if acc >= 0.98 * tot:
                    p98 = v
                    break
            bad = mean > m_max or p98 > p_max
            ok = ok and not bad
            parts.append("%s %3.0f/%3d%s" % (label, mean, p98, " OVER" if bad else ""))
        lines.append("cam %4d  luma mean/p98: %s" % (cam, "  ".join(parts)))
    return lines, ok


def composite(imgs, path):
    """Each camera position twice: the plain stage, and the same with the text zones outlined, the feet line (y 122)
    in red and three enemy slots' centres (x 67, 200, 333) ticked."""
    out = Image.new("RGBA", (3 * 410, 2 * 226), (0, 0, 0, 255))
    for i, cam in enumerate(CAMS):
        can = stage_at(imgs, cam)
        out.paste(can, (i * 410, 0))
        g = can.copy()
        d = ImageDraw.Draw(g)
        for y0, y1, col in ZONES:
            d.rectangle([1 + (y0 % 3), y0, 398 - (y0 % 3), y1], outline=col + (255,))
        d.line([(0, 122), (400, 122)], fill=(255, 40, 40, 255))
        for cx in (67, 200, 333):
            d.line([(cx, 112), (cx, 132)], fill=(255, 40, 40, 255))
        out.paste(g, (i * 410, 226))
    out = out.resize((out.size[0] * 2, out.size[1] * 2), Image.NEAREST)
    out.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dungeon", nargs="?", default="deadmines")
    ap.add_argument("--out", default=os.path.join(ROOT, "_scratch", "stage-drafts"))
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    imgs = {}
    lines = ["Seam scores for %s (1.0 = as smooth as any column; pass < 1.5)" % args.dungeon]
    ok = True
    for name in LAYERS:
        path = os.path.join(MEDIA, "%s_%s.png" % (args.dungeon, name))
        if not os.path.isfile(path):
            lines.append("%-6s missing: %s" % (name, path))
            ok = False
            continue
        img = Image.open(path).convert("RGBA")
        imgs[name] = img
        w, h = img.size
        score, seam, typical = seam_score(img)
        ok = ok and score < 1.5
        lines.append("%-6s %4dx%-4d score %.2f (seam step %.1f, typical step %.1f)" % (name, w, h, score, seam, typical))
        # Three tiles side by side, ticks under the seams.
        strip = checker((3 * w, h + 6))
        for k in range(3):
            strip.alpha_composite(img, (k * w, 0))
        d = ImageDraw.Draw(strip)
        d.rectangle([0, h, 3 * w, h + 6], fill=(0, 0, 0, 255))
        for k in (1, 2):
            d.polygon([(k * w - 4, h + 6), (k * w + 4, h + 6), (k * w, h + 1)], fill=(255, 200, 80, 255))
        strip.save(os.path.join(args.out, "tile-%s.png" % name))
        # 4x zoom across each seam (64 px each side).
        zooms = []
        for k in (1, 2):
            c = strip.crop((k * w - 64, 0, k * w + 64, h + 6)).resize((512, (h + 6) * 4), Image.NEAREST)
            zooms.append(c)
        z = Image.new("RGBA", (1040, (h + 6) * 4), (0, 0, 0, 255))
        z.paste(zooms[0], (0, 0))
        z.paste(zooms[1], (528, 0))
        z.save(os.path.join(args.out, "seam-%s.png" % name))
    if imgs:
        composite(imgs, os.path.join(args.out, "comp-%s.png" % args.dungeon))
        luma, lok = luma_report(imgs)
        lines += luma
        ok = ok and lok
    with open(os.path.join(args.out, "seams.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("\n".join(lines))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
