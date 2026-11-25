"""Midsummer Fire Festival (#94): a hillside festival at dusk where fire meets ice for Ahune the Frost Lord. The far
layer is split in two: a warm ember sunset with hill fires on the left (x 0..420), a pale blue glacier wall under an
ice-cavern ceiling hung with icicles and a cyan frost glow on the right. The mid layer's landmark is the great bonfire
at x 205 with ribbon poles (red, orange and gold streamers), paper flame banners on ropes, short rows of small fire pits
and, on the ice side, frozen crystal spires; embers drift up through all of it. The floor stays a dark, scorched
ground with a few frost patches and ember specks."""

import math
import random

from PIL import Image

from stage.elwynn import grass_blades, rim, vstrip_rgb
from stage.kit import (P, S, WOOD_DARK, Strip, blur, ground_mask, jagged, mul, pebbles, profile_v, put, radial,
                       shade, streaks, tinted)

SEED = 7410
FLOOR_GROUND = SEED + 104
FLOOR_FRONT = SEED + 206
ICE = [(0, (6, 14, 28)), (60, (18, 44, 76)), (128, (52, 104, 146)), (190, (122, 190, 224)), (240, (206, 240, 252)),
       (255, (240, 252, 255))]
ICE_DEEP = [(0, (3, 6, 16)), (80, (9, 22, 42)), (128, (20, 46, 76)), (200, (56, 108, 148)), (255, (130, 190, 220))]
SCORCH = [(0, (5, 3, 5)), (70, (18, 9, 11)), (128, (36, 19, 19)), (190, (62, 34, 28)), (255, (100, 60, 44))]
STONE = [(0, (8, 6, 8)), (60, (24, 18, 20)), (128, (52, 42, 44)), (190, (84, 70, 66)), (255, (130, 112, 100))]
GRASS = [(0, (6, 4, 6)), (85, (16, 9, 11)), (128, (28, 16, 15)), (200, (48, 28, 22)), (255, (74, 44, 30))]
EMBER = (255, 138, 38)
CRIMSON = (200, 36, 38)
ORANGE = (244, 124, 36)
GOLD = (255, 200, 84)
CYAN = (110, 210, 240)
BONFIRE_X = 205


def hweight(st, center, lo, hi):
    """A periodic left-right weight (L): 255 around `center`, falling to 0 half a tile away; lo..hi are cosine bounds."""
    tw = st.W * S
    row = Image.new("L", (tw, 1))
    px = row.load()
    for x in range(tw):
        c = math.cos(2 * math.pi * (x / S - center) / st.W)
        u = min(1.0, max(0.0, (c - lo) / (hi - lo)))
        px[x, 0] = int(255 * u * u * (3 - 2 * u))
    return st.tile(row.resize((tw, st.H * S)))


def far():
    st = Strip(1024, 128)
    cool = vstrip_rgb(st, [(0, (5, 6, 18)), (46, (10, 18, 42)), (88, (22, 42, 76)), (128, (12, 24, 42))])
    warm = vstrip_rgb(st, [(0, (14, 6, 16)), (34, (34, 10, 24)), (62, (54, 16, 26)), (84, (74, 26, 28)),
                           (100, (132, 54, 32)), (112, (176, 82, 40)), (128, (100, 42, 32))])
    st.img = Image.composite(warm, cool, hweight(st, 190, -0.2, 0.55)).convert("RGBA")
    rnd = random.Random(SEED)
    # Streaky sunset clouds, lit orange underneath on the warm side.
    clouds = mul(st.noise(10, 26, SEED + 1, amp=1.5), profile_v(st.size, P(26), P(98), lambda u: 255 * math.sin(math.pi * u)))
    clouds = mul(clouds, hweight(st, 190, -0.35, 0.45))
    st.img.alpha_composite(tinted(clouds, (110, 30, 42), 0.3))
    under = mul(clouds, profile_v(st.size, P(60), P(100), lambda u: 255 * u))
    st.img.alpha_composite(tinted(under, (255, 120, 52), 0.2))
    # The low sun, set behind the hills: only its glow shows.
    st.img.alpha_composite(tinted(radial(st, 330, 100, 80, 40, 28), (255, 110, 40), 0.26))
    # Far hills and a nearer ridge, with little festival fires on them.
    far_hills = ground_mask(st, SEED + 2, 98, 9)
    st.img.alpha_composite(tinted(far_hills, (96, 40, 44), 0.85))
    st.img.alpha_composite(tinted(rim(far_hills, 0.9), (255, 160, 70), 0.3))
    ridge = ground_mask(st, SEED + 3, 108, 7)
    st.img.alpha_composite(tinted(ridge, (38, 16, 26)))
    st.img.alpha_composite(tinted(rim(ridge, 0.9), (220, 100, 50), 0.28))
    for x, y in [(60, 99), (110, 104), (296, 101), (348, 105), (402, 103), (30, 106), (250, 107)]:
        flame = st.m()
        st.poly(flame, [(x - 1.6, y), (x, y - 5), (x + 1.6, y)])
        st.img.alpha_composite(tinted(radial(st, x, y - 1, 7, 5, 4), (255, 140, 50), 0.4))
        st.img.alpha_composite(tinted(flame, (255, 214, 120), 0.95))
    # The glacier: an ice-cavern ceiling with icicles, a glowing hollow, and a glacier wall below it.
    x0, x1 = 430, 1000
    ceil_pts = jagged(rnd, [(x0, 0), (500, 12), (600, 20), (720, 26), (840, 20), (930, 12), (x1, 0)], rounds=4, amp=4.0)
    ceil_pts = [(x, max(0.0, y)) for x, y in ceil_pts]
    ceiling = st.m()
    st.poly(ceiling, [(x0, -2)] + ceil_pts + [(x1, -2)])
    crest_pts = jagged(rnd, [(470, 112), (540, 74), (620, 66), (700, 76), (780, 60), (860, 70), (930, 84), (1000, 112)],
                       rounds=4, amp=4.0)
    wall = st.m()
    st.poly(wall, [(470, 130)] + crest_pts + [(1000, 130)])
    hollow = st.m()
    st.poly(hollow, [(x0, 0)] + ceil_pts + crest_pts[::-1] + [(x0, 0)])
    # The glow inside the hollow: cold light spilling from the cavern.
    st.img.alpha_composite(tinted(radial(st, 720, 62, 220, 56, 30), (60, 140, 196), 0.38))
    st.img.alpha_composite(tinted(radial(st, 720, 66, 120, 30, 18), (150, 220, 248), 0.22))
    # Icicles: tapered spikes hanging from the ceiling's edge, some long.
    icicles = st.m()
    x = x0 + 14
    while x < x1 - 10:
        i = min(len(ceil_pts) - 1, max(0, int((x - x0) / (x1 - x0) * (len(ceil_pts) - 1))))
        y = ceil_pts[i][1] + 1
        w = rnd.uniform(1.6, 3.4)
        ln = rnd.uniform(5, 15) + (10 if rnd.random() < 0.18 else 0)
        st.poly(icicles, [(x - w, y - 2), (x + w, y - 2), (x + rnd.uniform(-0.5, 0.5), y + ln)])
        x += rnd.uniform(5, 11)
    both = st.m()
    both.paste(255, mask=ceiling)
    both.paste(255, mask=icicles)
    sh = shade(st, both, base=96, bev=2.0, terms=[streaks(st, SEED + 4, vertical=True), (st.noise(40, 12, SEED + 5), 0.7)])
    sh = shade(st, both, base=100, bev=2.0, top=-34, bottom=10, y0=0, y1=40, terms=[st.noise(60, 8, SEED + 5)])
    put(st, both, ICE_DEEP, sh)
    st.img.alpha_composite(tinted(rim(ceiling, 1.0, 0), (150, 214, 240), 0.2))
    st.img.alpha_composite(tinted(blur(icicles, P(0.5)), (170, 226, 250), 0.28))
    # The wall: ice facets, crevasses, a bright crest.
    facets = st.m()
    for k in range(34):
        fx = rnd.uniform(480, 990)
        fy = rnd.uniform(72, 120)
        fw = rnd.uniform(10, 26)
        fh = rnd.uniform(8, 24)
        st.poly(facets, [(fx, fy - fh), (fx + fw * 0.6, fy - fh * 0.3), (fx + fw * 0.2, fy + fh * 0.3), (fx - fw * 0.5, fy)])
    wsh = shade(st, wall, base=104, bev=2.4, top=6, bottom=-34, y0=62, y1=128, terms=[st.noise(48, 12, SEED + 6)])
    put(st, wall, ICE_DEEP, wsh)
    st.img.alpha_composite(tinted(mul(facets, wall), (96, 168, 208), 0.3))
    st.img.alpha_composite(tinted(mul(rim(facets, 1.0, 0.4), wall), (196, 236, 252), 0.3))
    cracks = st.m()
    for k in range(18):
        cx = rnd.uniform(480, 990)
        cy = rnd.uniform(74, 100)
        st.line(cracks, [(cx, cy), (cx + rnd.uniform(-5, 5), cy + 10), (cx + rnd.uniform(-8, 8), cy + 24)], 0.5)
    st.img.alpha_composite(tinted(mul(cracks, wall), (6, 14, 30), 0.6))
    st.img.alpha_composite(tinted(rim(wall, 1.2), (200, 242, 255), 0.55))
    # Cold mist rolling out along the foot of the glacier, and warm haze where the sunset reaches the ground.
    mist = mul(st.noise(12, 12, SEED + 7), profile_v(st.size, P(84), P(126), lambda u: 255 * math.sin(math.pi * u)))
    st.img.alpha_composite(tinted(mul(mist, hweight(st, 720, -0.1, 0.5)), (130, 190, 226), 0.3))
    st.img.alpha_composite(tinted(mul(mist, hweight(st, 190, -0.1, 0.5)), (230, 120, 70), 0.2))
    # Keep the middle of the picture dim: the hit numbers float over it.
    dim = profile_v(st.size, P(14), P(110), lambda u: 255 * min(1.0, u * 3) * (1 - 0.0 * u))
    st.img.alpha_composite(tinted(dim, (4, 2, 8), 0.42))
    return st.finish(transparent=False)


def tongue(st, m, x, base, h, w, lean, seed):
    """One flame: a teardrop with a curling tip, w wide at the foot."""
    rnd = random.Random(seed)
    ph = rnd.uniform(0, 6)
    left, right = [], []
    n = 12
    for i in range(n + 1):
        u = i / n
        cx = x + lean * u * u * h + math.sin(u * 4.2 + ph) * w * 0.18 * u
        hw = w * (1 - u) ** 0.8 * (0.62 + 0.38 * math.sin(math.pi * min(1.0, u * 1.8)))
        y = base - h * u
        left.append((cx - hw, y))
        right.append((cx + hw, y))
    st.poly(m, left + right[::-1])


def bonfire(st, x, base):
    """The great bonfire: a pyramid of logs, tiers of flame, a hot core and a wide glow on the hill."""
    rnd = random.Random(SEED + 40)
    st.img.alpha_composite(tinted(radial(st, x, base - 30, 100, 60, 38), (230, 90, 30), 0.18))
    st.img.alpha_composite(tinted(radial(st, x, base - 26, 54, 38, 22), (255, 150, 50), 0.22))
    logs = st.m()
    for k in range(7):
        a = (k - 3) * 0.3
        st.line(logs, [(x + math.sin(a) * 6, base - 5), (x + math.sin(a) * 30, base - 30 + abs(k - 3) * 3.2)], 3.4)
    for row, (half, yy) in enumerate([(30, base - 2), (24, base - 6.5), (17, base - 11)]):
        for k in range(4 - row):
            st.line(logs, [(x - half + k * 5 + row * 3, yy - k * 0.6), (x + half - k * 4 - row * 2, yy + k * 0.3)], 3.4)
    put(st, logs, WOOD_DARK, shade(st, logs, base=112, bev=1.6, terms=[streaks(st, SEED + 41)]), shadow=(2, 2, 3, 0.6))
    outer, mid_, inner, core = st.m(), st.m(), st.m(), st.m()
    for k in range(15):
        u = (k - 7) / 7
        fx = x + u * 22 + rnd.uniform(-3, 3)
        fh = (66 - 30 * abs(u)) * rnd.uniform(0.82, 1.1)
        fw = 10 - 3.6 * abs(u)
        lean = u * 0.12 + rnd.uniform(-0.05, 0.05)
        sd = SEED + 50 + k
        tongue(st, outer, fx, base - 9, fh, fw, lean, sd)
        tongue(st, mid_, fx, base - 8, fh * 0.76, fw * 0.74, lean, sd)
        tongue(st, inner, fx, base - 8, fh * 0.5, fw * 0.5, lean, sd)
        if abs(u) < 0.5:
            tongue(st, core, fx, base - 8, fh * 0.28, fw * 0.3, lean, sd)
    st.img.alpha_composite(tinted(blur(outer, P(1.6)), (190, 36, 30), 0.8))
    st.img.alpha_composite(tinted(blur(outer, P(0.6)), (206, 56, 26), 0.75))
    st.img.alpha_composite(tinted(blur(mid_, P(0.9)), (214, 98, 28), 0.85))
    st.img.alpha_composite(tinted(blur(inner, P(0.7)), (236, 146, 50), 0.8))
    st.img.alpha_composite(tinted(blur(core, P(0.6)), (246, 196, 112), 0.6))
    # Logs in front of the flames' foot, lit from above.
    foot = st.m()
    for k in range(3):
        st.line(foot, [(x - 24 + k * 22, base - 2), (x - 6 + k * 20, base - 6)], 3.2)
    put(st, foot, WOOD_DARK, shade(st, foot, base=124, bev=1.4), shadow=(1, 1, 2, 0.6))


def ribbon_pole(st, x, base, top, seed):
    """A festival pole crowned by a ring, with streamers fanning down to a ring on the ground."""
    rnd = random.Random(seed)
    pole = st.m()
    st.rect(pole, x - 1.4, top, x + 1.4, base)
    st.ellipse(pole, x, top - 1, 3.4, 3.4)
    ring = st.m()
    for d, f in st.each(ring):
        a, b = f(x - 28, base - 3), f(x + 28, base + 1)
        d.ellipse([a[0], a[1], b[0], b[1]], outline=255, width=int(P(1.2)))
    cols = [st.m(), st.m(), st.m()]
    n = 9
    for k in range(n):
        a = (k - (n - 1) / 2) / ((n - 1) / 2)
        pts = []
        wob = rnd.uniform(0.5, 1.4)
        for i in range(16):
            t = i / 15
            px = x + a * 27 * t ** 0.9 + math.sin(t * 5.2 + k * 1.3) * 2.2 * t * wob
            py = top + 2 + (base - top - 4 + rnd.uniform(-0.2, 0.2)) * t ** 0.92 + math.sin(t * 6 + k) * 0.8 * t
            pts.append((px, py))
        st.line(cols[k % 3], pts, 1.3)
    put(st, pole, WOOD_DARK, shade(st, pole, base=122, bev=1.2))
    for mask, col in zip(cols, [CRIMSON, ORANGE, GOLD]):
        st.img.alpha_composite(tinted(mask, tuple(int(c * 0.35) for c in col), 0.9))
        st.img.alpha_composite(tinted(mul(mask, profile_v(st.size, P(top), P(base), lambda u: 255 * (1 - 0.5 * u))), col, 0.9))
    st.img.alpha_composite(tinted(ring, (170, 120, 60), 0.6))
    st.img.alpha_composite(tinted(radial(st, x, top, 8, 8, 5), (255, 150, 60), 0.3))


def flame_banners(st, x0, x1, y, sag, n, seed):
    """A rope between two posts with paper flame banners: teardrops with a curled tip, crimson and orange."""
    rnd = random.Random(seed)
    rope, posts = st.m(), st.m()
    pts = [(x0 + (x1 - x0) * k / 16, y + sag * 4 * (k / 16) * (1 - k / 16)) for k in range(17)]
    st.line(rope, pts, 0.6)
    for px in (x0, x1):
        st.rect(posts, px - 1.1, y - 3, px + 1.1, 108)
    reds, golds, inner = st.m(), st.m(), st.m()
    for k in range(1, n + 1):
        u = k / (n + 1)
        bx = x0 + (x1 - x0) * u
        by = y + sag * 4 * u * (1 - u)
        flip = 1 if k % 2 else -1
        tw = 4.2
        h = 11 + rnd.uniform(-1, 1.5)
        pts_ = [(bx - tw, by), (bx + tw, by), (bx + tw * 0.9, by + h * 0.45), (bx + flip * 1.4, by + h * 0.8),
                (bx + flip * 3.2, by + h), (bx - flip * 0.4, by + h * 0.74), (bx - tw * 0.9, by + h * 0.45)]
        st.poly(reds if k % 3 else golds, pts_)
        st.poly(inner, [(bx - tw * 0.5, by + 1.5), (bx + tw * 0.5, by + 1.5), (bx + flip * 0.4, by + h * 0.62)])
    put(st, posts, WOOD_DARK, shade(st, posts, base=124, bev=1))
    st.img.alpha_composite(tinted(rope, (120, 80, 50), 0.85))
    allf = st.m()
    allf.paste(255, mask=reds)
    allf.paste(255, mask=golds)
    st.img.alpha_composite(tinted(blur(allf, P(3)), (255, 100, 40), 0.25))
    st.img.alpha_composite(tinted(reds, (190, 34, 36), 0.95))
    st.img.alpha_composite(tinted(golds, (240, 130, 36), 0.95))
    st.img.alpha_composite(tinted(inner, (255, 214, 110), 0.85))


def fire_pits(st, xs, base, seed):
    """A row of small stone fire pits, each with a licking flame and a pool of light."""
    rnd = random.Random(seed)
    stones, flames, cores = st.m(), st.m(), st.m()
    for x in xs:
        st.ellipse(stones, x, base, 6.4, 2.6)
        for k in range(6):
            a = k * math.pi / 5
            st.ellipse(stones, x - 5.6 * math.cos(a), base - 0.4, 1.6, 1.2)
        st.img.alpha_composite(tinted(radial(st, x, base - 3, 17, 9, 8), (255, 120, 40), 0.32))
        h = rnd.uniform(7, 12)
        tongue(st, flames, x, base - 0.5, h, 3.4, rnd.uniform(-0.1, 0.1), SEED + int(x))
        tongue(st, cores, x, base - 0.5, h * 0.55, 1.8, 0.0, SEED + int(x))
    put(st, stones, STONE, shade(st, stones, base=118, bev=1.2), shadow=(0.5, 1, 1.5, 0.6))
    st.img.alpha_composite(tinted(blur(flames, P(0.6)), (252, 120, 34), 0.95))
    st.img.alpha_composite(tinted(cores, (255, 214, 110), 0.95))


def crystals(st, spots):
    """Frozen spires: tall six-sided shards with a lit left face, standing in the frost, glowing cyan."""
    body, lit = st.m(), st.m()
    for x, base, h, w in spots:
        for dx, hh, ww in ((0, h, w), (-w * 0.9, h * 0.6, w * 0.7), (w * 0.85, h * 0.5, w * 0.6)):
            st.poly(body, [(x + dx - ww, base), (x + dx - ww * 0.8, base - hh * 0.82), (x + dx, base - hh),
                           (x + dx + ww * 0.8, base - hh * 0.82), (x + dx + ww, base)])
            st.poly(lit, [(x + dx - ww, base), (x + dx - ww * 0.8, base - hh * 0.82), (x + dx, base - hh), (x + dx - ww * 0.1, base)])
        st.img.alpha_composite(tinted(radial(st, x, base - h * 0.5, w * 3.2, h * 0.7, w * 1.6), CYAN, 0.28))
    put(st, body, ICE, shade(st, body, base=132, bev=1.8, top=26, bottom=-24, y0=40, y1=112), shadow=(1.5, 1, 2, 0.5))
    st.img.alpha_composite(tinted(lit, (226, 248, 255), 0.4))
    st.img.alpha_composite(tinted(rim(body, 1.0), (240, 252, 255), 0.6))


def embers(st, rnd, n, x0, x1, y0, y1, bright=0.85):
    """Rising sparks: tiny dots, a few with a short upward trail, hotter toward the bottom."""
    dots, trails = st.m(), st.m()
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        r = rnd.uniform(0.45, 0.95)
        st.ellipse(dots, x, y, r, r, fill=rnd.randint(150, 255))
        if rnd.random() < 0.35:
            st.line(trails, [(x, y), (x + rnd.uniform(-1, 1), y + rnd.uniform(3, 6))], 0.35, fill=120)
    st.img.alpha_composite(tinted(blur(dots, P(0.8)), (255, 120, 40), 0.55))
    st.img.alpha_composite(tinted(dots, (255, 190, 90), bright))
    st.img.alpha_composite(tinted(trails, (255, 140, 50), 0.5))


def mid():
    st = Strip(1024, 128)
    rnd = random.Random(SEED + 10)
    hill = ground_mask(st, SEED + 11, 106, 4)
    put(st, hill, SCORCH, shade(st, hill, base=108, bev=1.2, terms=[st.noise(60, 10, SEED + 12)]))
    # Frost spreading over the ground toward the glacier.
    frost = ground_mask(st, SEED + 13, 107, 3)
    frost = mul(frost, profile_v(st.size, P(100), P(112), lambda u: 255 * (1 - u)))
    frost = mul(frost, st.noise(30, 4, SEED + 14, amp=1.8))
    st.img.alpha_composite(tinted(mul(frost, hweight(st, 740, -0.15, 0.4)), (170, 214, 238), 0.5))
    # Ice side: spires and snow drifts.
    crystals(st, [(612, 109, 38, 6), (770, 109, 52, 7), (905, 109, 34, 5.5), (985, 110, 24, 4.5)])
    # The ribbon poles: one each side of the bonfire, more down the festival ground.
    for x, top, seed in [(70, 28, 1), (352, 30, 2), (520, 40, 3), (840, 36, 4)]:
        ribbon_pole(st, x, 107, top, SEED + 60 + seed)
    for x0, x1, y, n, sd in [(70, 352, 36, 9, 1), (352, 520, 40, 6, 2), (520, 840, 44, 10, 3), (840, 1094, 40, 8, 4)]:
        flame_banners(st, x0, x1, y, 9, n, SEED + 70 + sd)
    bonfire(st, BONFIRE_X, 108)
    fire_pits(st, [250 + k * 14 for k in range(5)], 108, SEED + 80)
    fire_pits(st, [388 + k * 15 for k in range(4)], 109, SEED + 81)
    fire_pits(st, [572 + k * 14 for k in range(4)], 108, SEED + 82)
    fire_pits(st, [690 + k * 16 for k in range(3)], 109, SEED + 83)
    fire_pits(st, [-6 + k * 14 for k in range(4)] + [900 + k * 14 for k in range(7)], 108, SEED + 84)
    embers(st, rnd, 44, 170, 250, 30, 90)
    embers(st, rnd, 60, 0, 1024, 30, 104, 0.6)
    return st.finish()


def floor():
    st = Strip(512, 128)
    rnd = random.Random(SEED + 30)
    ground = ground_mask(st, FLOOR_GROUND, 21, 2)
    put(st, ground, SCORCH, shade(st, ground, base=100, bev=1.2, top=10, bottom=-58,
                                  terms=[st.noise(32, 16, SEED + 32), st.grain(SEED + 33, 8)]))
    verge = ground_mask(st, FLOOR_FRONT, 52, 4)
    grass_blades(st, verge, rnd, 520, 49, 57, 2, 5)
    grass_blades(st, verge, rnd, 100, 20, 24, 2, 4)
    put(st, verge, GRASS, shade(st, verge, base=96, top=0, bottom=-44, terms=[st.noise(33, 10, SEED + 35)]))
    # Frost patches and a glow of embers: a few of each, kept dim.
    patches = st.m()
    for _ in range(9):
        st.ellipse(patches, rnd.uniform(0, st.W), rnd.uniform(30, 106), rnd.uniform(10, 30), rnd.uniform(2.5, 6))
    patches = mul(blur(patches, P(2.5)), st.noise(30, 8, SEED + 36, amp=1.6))
    st.img.alpha_composite(tinted(mul(patches, ground), (150, 200, 226), 0.2))
    warm = st.m()
    for _ in range(8):
        st.ellipse(warm, rnd.uniform(0, st.W), rnd.uniform(28, 100), rnd.uniform(8, 20), rnd.uniform(2, 5))
    st.img.alpha_composite(tinted(mul(blur(warm, P(3)), ground), (190, 70, 30), 0.22))
    sparks = st.m()
    for _ in range(90):
        x, y = rnd.uniform(0, st.W), rnd.uniform(24, 118)
        st.ellipse(sparks, x, y, 0.5, 0.5, fill=rnd.randint(110, 230))
    st.img.alpha_composite(tinted(mul(sparks, ground), (255, 140, 50), 0.6))
    stones = pebbles(st, SEED + 37, 34, 26, 115, 0.7, 2.4)
    put(st, stones, STONE, shade(st, stones, base=106, bev=1.1, bottom=-36))
    front = profile_v(st.size, P(50), P(110), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(front, st.img.getchannel("A")), (6, 2, 6), 0.4))
    return st.finish()


JOBS = [("midsummer_far", far), ("midsummer_mid", mid), ("midsummer_floor", floor)]
