"""Ashenvale (#88): the night elves' old forest in twilight, Astranaar across the lake, Satyrnaar's corruption beyond.

Layer             Size      y    Speed  Contents
ashenvale_far     1024x128   0   0.25   opaque: a deep blue-green twilight under the canopy of giant trees, violet
                                        light falling through its gaps, three depths of huge trunks in blue fog, and
                                        Astranaar on its island (x 52..344, inside floor 1's window): pale stone halls
                                        and a tower under crescent roofs whose ends sweep up into horns, a moon
                                        gate, a curved bridge, moonstone windows and lamps, all mirrored in the
                                        lake. Further on
                                        (x ~520..780) Satyrnaar: dead twisted trees, thorn thickets and a sickly
                                        purple fel glow on the fog. Its bottom rows hide behind mid.
ashenvale_mid     1024x128   0   0.6    transparent: on a strip of mossy loam (y 104+), giant old trunks with
                                        buttress roots and hanging canopy (x ~28 and ~424), a moonwell (x ~206)
                                        with curved stone horns over glowing water, two moonstone lamps on crooked
                                        posts, a moon gate (x ~362: two stone horns meeting over a lit crescent),
                                        ferns and roots; then a Thistlefur furbolg den (x ~520): a hide dome
                                        under antlers, a bear-skull totem and a campfire; then Satyrnaar (x
                                        ~640..900): corrupted trees veined with fel light, thorn brambles and a fel
                                        brazier; back to old forest before the seam.
ashenvale_floor    512x128  88   1.0    transparent rows 0..20 (fern and grass tips), then a mossy verge, a forest
                                        path of dark loam (roots, stones and fallen violet and amber leaves under the
                                        feet line) and a dark front band of moss, ferns, roots and leaf litter.

The light is the moon's through the canopy, up to the left: bevels and rims come from the left and are violet.
Cold blue-white light from the moonwell and moonstones; a warm spot only at the furbolg fire; fel purple at
Satyrnaar.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.loch_modan import grass_blades, rim, rocks, tufts, vstrip_rgb, wavy, wrapd
from stage.redridge import mirror
from stage.silverpine import fern, root, wisps
from stage.stonetalon import band_x, burnt_tree

SEED = 8800
LIGHT = (-0.8, -0.6)
MOONLIGHT = (150, 136, 220)     # violet light through the canopy
MOONSTONE = (150, 214, 236)     # the night elves' lamps and the moonwell
FEL = (150, 70, 230)            # Satyrnaar's corruption
FIRE = (255, 150, 70)

BARK = [(0, (4, 5, 7)), (60, (16, 18, 22)), (128, (36, 38, 44)), (180, (58, 58, 66)), (230, (88, 86, 96)),
        (255, (124, 118, 132))]
FARBARK = [(0, (8, 14, 20)), (70, (16, 26, 34)), (128, (26, 38, 48)), (190, (40, 54, 66)), (255, (66, 82, 96))]
LEAF = [(0, (3, 6, 8)), (60, (8, 16, 18)), (128, (18, 32, 34)), (180, (32, 50, 50)), (230, (54, 72, 70)),
        (255, (86, 104, 104))]
MOSS = [(0, (4, 6, 5)), (60, (12, 20, 16)), (128, (28, 42, 32)), (180, (46, 62, 46)), (230, (72, 90, 66)),
        (255, (108, 124, 96))]
LOAM = [(0, (5, 4, 5)), (60, (18, 15, 17)), (128, (38, 32, 34)), (180, (60, 52, 52)), (230, (90, 80, 76)),
        (255, (126, 114, 106))]
NESTONE = [(0, (10, 10, 16)), (60, (36, 36, 50)), (128, (76, 74, 94)), (180, (108, 104, 124)), (230, (146, 140, 160)),
           (255, (188, 182, 198))]
NEROOF = [(0, (8, 6, 16)), (60, (26, 20, 46)), (128, (54, 40, 86)), (180, (80, 60, 116)), (230, (116, 92, 150)),
          (255, (156, 132, 186))]
FERN = [(0, (3, 6, 4)), (70, (11, 20, 13)), (128, (24, 38, 26)), (190, (46, 62, 42)), (255, (84, 100, 70))]
WATER = [(0, (4, 10, 16)), (70, (10, 24, 36)), (128, (18, 40, 56)), (190, (36, 66, 84)), (255, (80, 112, 130))]
CORRUPT = [(0, (5, 3, 7)), (60, (16, 10, 20)), (128, (34, 24, 40)), (190, (58, 44, 66)), (255, (96, 80, 104))]
THORN = [(0, (4, 3, 5)), (60, (14, 10, 16)), (128, (30, 22, 32)), (190, (52, 40, 54)), (255, (86, 72, 88))]
HIDE = [(0, (12, 8, 6)), (60, (40, 28, 19)), (128, (78, 56, 38)), (180, (110, 84, 56)), (230, (146, 118, 82)),
        (255, (184, 158, 118))]
BONE = [(0, (10, 9, 8)), (60, (40, 38, 34)), (128, (92, 86, 74)), (180, (134, 126, 108)), (230, (174, 166, 144)),
        (255, (210, 202, 180))]
STONE = [(0, (6, 6, 9)), (60, (24, 24, 30)), (128, (54, 54, 62)), (180, (84, 82, 92)), (225, (118, 114, 124)),
         (255, (160, 154, 164))]
LEAVES = [(0, (10, 4, 10)), (60, (40, 16, 40)), (128, (84, 38, 80)), (180, (120, 70, 92)), (230, (156, 110, 80)),
          (255, (190, 150, 96))]


def sx(k):
    return SEED + k


# ---------------------------------------------------------------- shapes

def crescent_roof(st, m, x0, x1, yb, h, horn, ext=None, n=28):
    """A night elf roof seen side on: a low arch whose eaves run out past the walls and sweep up into horn tips."""
    ext = (x1 - x0) * 0.16 if ext is None else ext
    top, bot = [], []
    for i in range(n + 1):
        u = i / n
        x = x0 - ext + (x1 - x0 + 2 * ext) * u
        e = abs(2 * u - 1) ** 2.4
        bot.append((x, yb - horn * e))
        top.append((x, yb - horn * e - h * math.sin(math.pi * u) ** 0.55))
    st.poly(m, top + bot[::-1])


def tower(st, m, x, b, top, w):
    st.poly(m["stone"], [(x - w / 2, b), (x + w / 2, b), (x + w * 0.4, top), (x - w * 0.4, top)])
    crescent_roof(st, m["roof"], x - w * 0.5, x + w * 0.5, top + 1, 7, 6, ext=w * 0.45)
    st.poly(m["roof"], [(x - 1.4, top - 5), (x, top - 15), (x + 1.4, top - 5)])
    st.rect(m["stone"], x - w * 0.55, top + 1, x + w * 0.55, top + 2.4)


def arched(st, m, x, y, w, h):
    st.rect(m, x - w / 2, y - h + w / 2, x + w / 2, y)
    st.ellipse(m, x, y - h + w / 2, w / 2, w / 2)


def giant_trunk(st, m, rnd, x, w, b, lean=0.0):
    """A giant old tree: a straight-sided trunk rising off the top of the frame, its foot flaring into buttress roots
    that run out over the ground."""
    pts_l, pts_r = [], []
    for i in range(11):
        u = i / 10
        y = b - (b + 8) * u
        ww = w * (1 + 1.1 * (1 - u) ** 6) / 2
        c = x + lean * u * 10
        pts_l.append((c - ww + rnd.uniform(-0.4, 0.4), y))
        pts_r.append((c + ww + rnd.uniform(-0.4, 0.4), y))
    st.poly(m, pts_l + pts_r[::-1])
    for side, k in ((-1, 1.0), (-1, 0.55), (1, 0.7), (1, 1.15)):
        ln = w * k * rnd.uniform(0.8, 1.1)
        x0 = x + side * w * 0.25
        st.poly(m, [(x0, b - w * 0.6 * k), (x0 + side * ln * 0.5, b - w * 0.12), (x0 + side * ln, b + 0.6),
                    (x0 + side * ln * 0.2, b + 0.6)])


def canopy(st, m, hgt, rnd, x0, x1, y0, y1, n):
    """Hanging masses of leaves under the canopy: overlapping clumps, each its own height for the bevel."""
    for _ in range(n):
        cx = rnd.uniform(x0, x1)
        cy = rnd.uniform(y0, y1)
        r = rnd.uniform(4, 9)
        for _ in range(7):
            px, py = cx + rnd.uniform(-r, r), cy + rnd.uniform(-r * 0.5, r * 0.5)
            rr = rnd.uniform(1.6, 3.4)
            st.ellipse(m, px, py, rr * 1.3, rr)
            st.ellipse(hgt, px, py, rr * 1.3, rr, fill=rnd.randint(90, 255))


def thorns(st, m, rnd, x, b, w, h, n=7):
    """A thicket of corrupted brambles: thick curling vines out of the ground, hooked spikes along them."""
    for _ in range(n):
        px, py = x + rnd.uniform(-w / 2, w / 2), b
        a = -math.pi / 2 + rnd.uniform(-0.7, 0.7)
        turn = rnd.uniform(-0.12, 0.12)
        width = rnd.uniform(1.6, 2.6)
        ln = rnd.uniform(0.5, 1.0) * h
        steps = int(ln / 2.5)
        for i in range(steps):
            nx, ny = px + math.cos(a) * 2.5, py + math.sin(a) * 2.5
            st.line(m, [(px, py), (nx, ny)], max(0.5, width * (1 - i / steps)))
            if i % 2 == 1 and i < steps - 1:
                side = 1 if (i // 2) % 2 else -1
                sa = a + side * 1.2
                sl = 2.4 * (1 - i / steps) + 0.8
                bx, by = (px + nx) / 2, (py + ny) / 2
                st.poly(m, [(bx - math.cos(a) * 0.6, by - math.sin(a) * 0.6),
                            (bx + math.cos(a) * 0.6, by + math.sin(a) * 0.6),
                            (bx + math.cos(sa) * sl + math.cos(a) * 0.8, by + math.sin(sa) * sl + math.sin(a) * 0.8)])
            px, py = nx, ny
            a += turn + rnd.uniform(-0.12, 0.12)


def moon_lamp(st, m, x, b, h, hook):
    """A moonstone lamp: a slender post curling over into a hook, a stone hanging from it."""
    pts = [(x, b), (x - 0.4, b - h * 0.5), (x, b - h * 0.85), (x + hook * 0.4, b - h - 2),
           (x + hook * 0.9, b - h - 2.2),
           (x + hook * 1.2, b - h - 0.5)]
    st.line(m["post"], pts, 1.4)
    st.poly(m["post"], [(x - 2.4, b), (x + 2.4, b), (x + 0.8, b - 4), (x - 0.8, b - 4)])
    hx, hy = x + hook * 1.2, b - h - 0.5
    st.line(m["post"], [(hx, hy), (hx, hy + 2)], 0.5)
    st.poly(m["cage"], [(hx - 2.2, hy + 2.6), (hx, hy + 1.6), (hx + 2.2, hy + 2.6), (hx, hy + 8.6)])
    st.ellipse(m["orb"], hx, hy + 4.8, 1.6, 2.4)
    return hx, hy + 4.8


# ---------------------------------------------------------------- Ashenvale: far

TOWN_X0, TOWN_X1 = 52, 344      # Astranaar's island
WATER_Y = 86
SATYR_X = 650                   # Satyrnaar on the far layer

SKY = [(0, (6, 10, 16)), (14, (10, 18, 28)), (30, (20, 30, 50)), (46, (40, 42, 76)), (58, (60, 52, 92)),
       (70, (56, 60, 88)), (84, (34, 50, 62)), (128, (16, 26, 32))]


def paint_town(st):
    """Astranaar: two long halls and a tower under crescent roofs, a curved bridge to the shore, lit windows."""
    m = {k: st.m() for k in ("stone", "roof", "win", "bridge", "ground", "lampglow")}
    rnd = random.Random(sx(20))
    st.poly(m["ground"], jagged(rnd, [(TOWN_X0, WATER_Y + 0.5), (TOWN_X0 + 20, 82), (120, 80), (200, 78), (270, 80),
                                      (330, 83), (TOWN_X1, WATER_Y + 0.5)], rounds=3, amp=0.8))
    # Left hall, the tower, the right hall, a small shrine.
    st.rect(m["stone"], 84, 66, 142, 82)
    crescent_roof(st, m["roof"], 84, 142, 67, 8, 13)
    st.rect(m["stone"], 100, 60, 126, 67)
    crescent_roof(st, m["roof"], 100, 126, 61, 6, 7)
    for fx, fy in ((113, 53), (272, 58)):
        st.poly(m["roof"], [(fx - 1.2, fy + 2), (fx, fy - 6), (fx + 1.2, fy + 2)])
        st.ellipse(m["lampglow"], fx, fy - 7, 0.7, 0.7)
    # A moon gate on the island's right.
    for side in (-1, 1):
        pts_l, pts_r = [], []
        for i in range(11):
            t = i / 10
            cx = 222 + side * (7 - 7 * t ** 1.8)
            cy = 82 - 22 * t
            w = 1.3 * (1 - t) + 0.3
            pts_l.append((cx - w, cy))
            pts_r.append((cx + w, cy))
        st.poly(m["stone"], pts_l + pts_r[::-1])
    tower(st, m, 196, 82, 40, 14)
    st.rect(m["stone"], 186, 62, 206, 64)
    st.rect(m["stone"], 238, 68, 306, 82)
    crescent_roof(st, m["roof"], 238, 306, 69, 9, 14)
    st.rect(m["stone"], 318, 74, 332, 82)
    crescent_roof(st, m["roof"], 318, 332, 75, 5, 5)
    for x in (92, 104, 122, 134):
        arched(st, m["win"], x, 80, 2.6, 7)
    for x in (248, 262, 282, 296):
        arched(st, m["win"], x, 80, 2.6, 7)
    for y in (56, 68, 78):
        arched(st, m["win"], 196, y, 2.4, 5)
    arched(st, m["win"], 325, 81, 2.2, 4.5)
    # The bridge from the island to the near shore, a long low arc on slender piers.
    pts_t, pts_b = [], []
    for i in range(21):
        u = i / 20
        x = 150 + 34 * u
        pts_t.append((x, 80 - 4 * math.sin(math.pi * u)))
    for i in range(20, -1, -1):
        u = i / 20
        x = 150 + 34 * u
        pts_b.append((x, 82 - 4 * math.sin(math.pi * u)))
    st.poly(m["bridge"], pts_t + pts_b)
    for x in (156, 167, 178):
        st.rect(m["bridge"], x - 0.6, 80, x + 0.6, WATER_Y)
    for x in (70, 150, 184, 228, 314, 340):
        st.ellipse(m["lampglow"], x, 80, 0.8, 0.8)
    stone_n = st.noise(200, 20, sx(21), octaves=2, amp=0.7)
    put(st, m["ground"], MOSS, shade(st, m["ground"], base=90, bev=0.8, light=LIGHT, terms=[(stone_n, 0.4)]))
    put(st, m["stone"], NESTONE, shade(st, m["stone"], base=104, bev=0.6, bev_k=1.0, light=LIGHT, top=10, bottom=-14,
                                       y0=40, y1=82, terms=[(stone_n, 0.5), st.grain(sx(22), 8)]))
    put(st, m["bridge"], NESTONE, shade(st, m["bridge"], base=100, bev=0.4, light=LIGHT))
    put(st, m["roof"], NEROOF, shade(st, m["roof"], base=116, bev=1.0, bev_k=1.0, light=LIGHT,
                                     terms=[(st.noise(300, 8, sx(23), 1, 0.8), 0.4)]),
        shadow=(0, 1.2, 1.0, 0.5))
    rim(st, ImageChops.lighter(m["roof"], m["stone"]), 0.7, 0.3, MOONLIGHT, 0.32)
    st.img.alpha_composite(tinted(ImageChops.lighter(m["stone"], m["roof"]), (30, 40, 70), 0.25))
    st.img.alpha_composite(tinted(m["win"], (40, 70, 90)))
    st.img = add_light(st.img, m["win"], MOONSTONE, 0.55)
    st.img = add_light(st.img, blur(m["win"], P(1.6)), MOONSTONE, 0.25)
    st.img = add_light(st.img, m["lampglow"], (200, 236, 250), 0.9)
    st.img = add_light(st.img, blur(m["lampglow"], P(2.2)), MOONSTONE, 0.5)


def trunk_row(st, seed, n, w0, w1, base, gap=None):
    """A row of distant giant trunks (straight, slightly tapering), each with a little foot flare."""
    rnd = random.Random(seed)
    m = st.m()
    for i in range(n):
        x = (i + rnd.uniform(0.1, 0.9)) * st.W / n
        if gap and gap[0] < x < gap[1]:
            continue
        if x < 4 or x > st.W - 4:
            continue
        w = rnd.uniform(w0, w1)
        b = base + rnd.uniform(-2, 2)
        st.poly(m, [(x - w * 0.42, -2), (x + w * 0.42, -2), (x + w * 0.5, b - w), (x + w * 1.0, b), (x - w * 1.0, b),
                    (x - w * 0.5, b - w)])
    return m


def far():
    st = Strip(1024, 128)
    W = st.W
    st.img = vstrip_rgb(st, SKY).convert("RGBA")
    # Violet light through the canopy's gaps, a fel tinge on the fog at Satyrnaar.
    gaps = st.noise(12, 4, sx(1), octaves=3, amp=1.0).point(lambda v: int(clamp((v - 120) * 3, 0, 255)))
    shafts = mul(blur(gaps, P(3)), profile_v(st.size, P(10), P(80), lambda u: 255 * math.sin(math.pi * u)))
    st.img = add_light(st.img, shafts, (70, 50, 120), 0.35)
    satyr = band_x(st, SATYR_X, 90, 170)
    st.img = add_light(st.img, mul(satyr, profile_v(st.size, P(40), P(96), lambda u: 255 * math.sin(math.pi * u))),
                       (70, 30, 100), 0.42)

    # Three depths of giant trunks in fog; the nearer the darker. The gap over Astranaar keeps the town clear.
    for k, (n, w0, w1, base, haze, gap) in enumerate(((26, 6, 10, 84, 0.62, (120, 280)),
                                                      (16, 10, 16, 86, 0.42, (70, 330)),
                                                      (9, 16, 24, 90, 0.22, (40, 360)))):
        tm = trunk_row(st, sx(2 + k), n, w0, w1, base, gap)
        bark = st.noise(int(W * 0.25), 2, sx(5 + k), octaves=2, amp=1.0)
        put(st, tm, FARBARK, shade(st, tm, base=100 + 8 * k, bev=1.2, bev_k=0.8, light=LIGHT, top=-10, bottom=-20,
                                   y0=0, y1=90, terms=[(bark, 0.6), st.grain(sx(8 + k), 8)]))
        rim(st, tm, 0.8, 0, MOONLIGHT, 0.14 + 0.05 * k)
        fog = wisps(st, sx(11 + k), 50 + 6 * k, 90, cells=6, k=2.5, cut=110)
        st.img.alpha_composite(tinted(tm, (40, 56, 80), haze))
        st.img.alpha_composite(tinted(fog, (60, 70, 100), 0.35))
        st.img.alpha_composite(tinted(mul(fog, satyr), (110, 40, 130), 0.3))

    # The canopy across the top: dark masses with violet-lit undersides.
    cm, ch = st.m(), st.m()
    rnd = random.Random(sx(14))
    x = 0.0
    while x < W:
        cx = x
        for _ in range(10):
            px, py = cx + rnd.uniform(-14, 14), rnd.uniform(-4, 14)
            r = rnd.uniform(3, 7)
            st.ellipse(cm, px, py, r * 1.4, r)
            st.ellipse(ch, px, py, r * 1.4, r, fill=rnd.randint(80, 255))
        x += rnd.uniform(14, 30)
    st.rect(cm, -4, -4, W + 4, 2)
    put(st, cm, LEAF, shade(st, cm, base=86, bev=0, terms=[(bevel(blur(ch, P(0.5)), P(1.2), 1.2, light=LIGHT), 0.8),
                                                           st.grain(sx(15), 12)]))
    under = sub(cm, offset(cm, 0, P(-1.5)))
    st.img = add_light(st.img, blur(under, P(0.6)), MOONLIGHT, 0.25)

    # Satyrnaar: dead trees and thorns against the fel glow.
    dead, veins = st.m(), st.m()
    rd = random.Random(sx(16))
    for tx, h, w in ((566, 50, 6), (612, 64, 8), (676, 56, 7), (724, 46, 5), (760, 38, 4)):
        burnt_tree(st, dead, veins, rd, tx, 90, h, w)
    th = st.m()
    for tx in (580, 620, 660, 700, 742):
        thorns(st, th, rd, tx, 92, 30, 22, n=10)
    put(st, dead, CORRUPT, shade(st, dead, base=104, bev=0.6, light=LIGHT, terms=[st.grain(sx(17), 10)]))
    put(st, th, THORN, shade(st, th, base=100, bev=0.4, light=LIGHT))
    st.img.alpha_composite(tinted(ImageChops.lighter(dead, th), (50, 30, 70), 0.25))
    rim(st, ImageChops.lighter(dead, th), -0.8, 0, FEL, 0.16)
    st.img = add_light(st.img, veins, FEL, 0.4)

    # The lake and Astranaar.
    lake = st.rect(st.m(), -8, WATER_Y, W + 8, 132)
    above = st.img.copy()
    put(st, lake, WATER, shade(st, lake, base=130, bev=0, top=0, bottom=-50, y0=WATER_Y, y1=118,
                               terms=[(st.noise(30, 12, sx(18), 3, 0.6), 0.3)]))
    mirror(st, above, WATER_Y, 30, lake, k=0.6, tint=(14, 30, 48), tint_a=0.45, smear=1.0, seed=sx(19))
    town = Image.new("RGBA", st.size, (0, 0, 0, 0))
    saved = st.img
    st.img = town
    paint_town(st)
    town = st.img
    st.img = saved
    mirror(st, town, WATER_Y, 16, lake, k=0.8, tint=(14, 30, 48), tint_a=0.35, smear=0.6, seed=sx(24))
    st.img.alpha_composite(town)
    shore = st.rect(st.m(), -8, WATER_Y - 0.4, W + 8, WATER_Y + 0.5)
    st.img.alpha_composite(tinted(blur(shore, P(0.4)), (120, 130, 170), 0.25))
    rip = st.m()
    rr = random.Random(sx(25))
    for _ in range(180):
        yy = WATER_Y + 1 + rr.random() ** 1.4 * 16
        xx = rr.uniform(0, W)
        st.line(rip, [(xx, yy), (xx + rr.uniform(3, 10), yy)], 0.35, fill=rr.randint(90, 255))
    st.img = add_light(st.img, mul(blur(rip, P(0.3)), lake), (90, 100, 150), 0.25)
    # Near shore under the mid layer, and low fog on the water.
    near_m = st.poly(st.m(), wavy(W, 98, [(1.0, 3, 0.2), (0.6, 9, 1.1)]) + [(W + 8, 130), (-8, 130)])
    put(st, near_m, MOSS, shade(st, near_m, base=70, bev=0.8, light=LIGHT,
                                terms=[(st.noise(120, 4, sx(26), 2, 1.0), 0.5)]))
    fog = wisps(st, sx(27), 80, 100, cells=5, k=2.4, cut=112)
    st.img.alpha_composite(tinted(fog, (70, 80, 110), 0.3))
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(24), lambda u: 255 * (1 - u) ** 1.4), (2, 4, 8), 0.4))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Ashenvale: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
WELL_X = 206
LAMPS = ((112, 30, 6), (300, 32, -6))       # x, height, hook
ARCH_X = 362                    # the moon gate, right of Astranaar at rest
TRUNKS = ((28, 34), (424, 40), (612, 26), (984, 22))     # x, width
DEN_X = 520
FIRE_X = 556
SATYR_M = 770
BRAZIER_X = 846


def moonwell(st, m, x, b):
    """A moonwell: a round basin of pale stone seen a little from above, glowing water, and curved stone horns that
    rise from its rim and lean in toward the middle."""
    rx, ry = 28, 5.5
    st.ellipse(m["rim"], x, b - 9, rx + 2, ry + 1.4)
    st.rect(m["wall"], x - rx - 2, b - 9, x + rx + 2, b - 1)
    st.ellipse(m["wall"], x, b - 1, rx + 2, ry * 0.6)
    st.ellipse(m["water"], x, b - 9, rx - 1.5, ry - 1.2)
    for k in range(-3, 4):
        st.line(m["course"], [(x + k * 8, b - 8), (x + k * 8, b - 1)], 0.45)
    # Horns: back pair first (behind the water), front pair after.
    for side, d, h, back in ((-1, 0.3, 20, True), (1, 0.3, 20, True), (-1, 0.7, 17, True), (1, 0.7, 17, True),
                             (-1, 0.98, 13, False), (1, 0.98, 13, False)):
        bx = x + side * rx * d
        by = b - 9 - (ry * 0.6 if back else -ry * 0.4)
        pts_l, pts_r = [], []
        for i in range(11):
            t = i / 10
            cx = bx - side * 5 * t ** 1.8
            cy = by - h * t
            w = 2.0 * (1 - t) ** 0.8 + 0.15
            pts_l.append((cx - w, cy))
            pts_r.append((cx + w, cy))
        st.poly(m["horn_b" if back else "horn"], pts_l + pts_r[::-1])
    # A low curved step in front.
    st.poly(m["step"], [(x - rx - 8, b + 1), (x - rx - 4, b - 2), (x + rx + 4, b - 2), (x + rx + 8, b + 1)])


def furbolg_den(st, m, rnd, x, b):
    """A Thistlefur den: a dome of stitched hides over bent poles, a dark door, an antler rack on top."""
    pts = []
    for i in range(21):
        a = math.pi * i / 20
        pts.append((x - 30 * math.cos(a), b - 30 * math.sin(a) ** 0.9))
    st.poly(m["hide"], pts)
    for k in range(-2, 3):
        st.line(m["seam"], [(x + k * 7, b - 30), (x + k * 13, b)], 0.5)
    st.line(m["seam"], [(x - 27, b - 12), (x, b - 18), (x + 27, b - 12)], 0.45)
    st.poly(m["door"], [(x - 7, b), (x - 6, b - 14), (x, b - 18), (x + 6, b - 14), (x + 7, b)])
    for side in (-1, 1):
        st.line(m["pole"], [(x + side * 4, b - 28), (x + side * 10, b - 40)], 1.3)
        st.line(m["antler"], [(x + side * 2, b - 30), (x + side * 10, b - 38), (x + side * 18, b - 42)], 1.2)
        st.line(m["antler"], [(x + side * 8, b - 36), (x + side * 8, b - 44)], 0.9)
        st.line(m["antler"], [(x + side * 13, b - 40), (x + side * 15, b - 47)], 0.9)


def totem(st, m, x, b):
    st.rect(m["pole"], x - 1.4, b - 40, x + 1.4, b)
    st.rect(m["pole"], x - 7, b - 34, x + 7, b - 32.6)
    st.ellipse(m["skull"], x, b - 43, 4.2, 3.4)
    st.poly(m["skull"], [(x - 3, b - 41), (x + 3, b - 41), (x + 2.4, b - 37.5), (x - 2.4, b - 37.5)])
    st.ellipse(m["sockets"], x - 1.6, b - 43, 0.9, 1.0)
    st.ellipse(m["sockets"], x + 1.6, b - 43, 0.9, 1.0)
    for k, side in ((0, -1), (1, 1)):
        st.line(m["feather"], [(x + side * 6.5, b - 33), (x + side * 7.5, b - 24)], 1.2)


def moon_arch(st, m, x, b, h, w):
    """A night elf gate: two slender stone horns curving in to meet in a point, a crescent moon hung between them."""
    for side in (-1, 1):
        pts_l, pts_r = [], []
        for i in range(15):
            t = i / 14
            cx = x + side * w * (1 - t ** 2.2)
            cy = b - h * t
            ww = 2.6 * (1 - t) ** 0.7 + 0.4
            pts_l.append((cx - ww, cy))
            pts_r.append((cx + ww, cy))
        st.poly(m["arch"], pts_l + pts_r[::-1])
        st.poly(m["arch"], [(x + side * w - 4.5, b + 1), (x + side * w + 4.5, b + 1), (x + side * w + 2.6, b - 5),
                            (x + side * w - 2.6, b - 5)])
    cy = b - h * 0.62
    st.ellipse(m["moon"], x, cy, 4.2, 4.2)
    st.ellipse(m["moon_cut"], x + 1.8, cy - 1.0, 3.6, 3.6)
    st.line(m["arch"], [(x, b - h + 2), (x, cy - 4)], 0.5)


def mid():
    st = Strip(1024, 128)
    W = st.W
    satyr = band_x(st, SATYR_M, 110, 170)

    # Ground: mossy loam, the corrupted stretch darker and violet.
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.4)
    gn = st.noise(70, 4, sx(102), octaves=3, amp=0.9)
    put(st, g, MOSS, shade(st, g, base=104, bev=1.4, bev_k=0.9, light=LIGHT, top=18, bottom=-36, y0=GROUND_Y - 3,
                           y1=128, terms=[(gn, 0.8), st.grain(sx(103), 9)]), shadow=(0, -1.5, 3, 0.5))
    st.img.alpha_composite(tinted(mul(g, satyr), (22, 12, 28), 0.7))

    # Giant trunks, then the canopy hanging under the frame's top.
    tr = st.m()
    rt = random.Random(sx(104))
    for x, w in TRUNKS:
        giant_trunk(st, tr, rt, x, w, BASE + 1, lean=rt.uniform(-0.4, 0.4))
    cm, ch = st.m(), st.m()
    rc = random.Random(sx(105))
    for x, w in TRUNKS:
        canopy(st, cm, ch, rc, x - 60, x + 60, -6, 10, int(w * 0.7))
    canopy(st, cm, ch, rc, 120, 330, -8, 2, 10)
    # Corrupted trees and thorns at Satyrnaar.
    dead, veins = st.m(), st.m()
    rd = random.Random(sx(106))
    for tx, h, w in ((704, 84, 12), (790, 70, 10), (880, 60, 8)):
        burnt_tree(st, dead, veins, rd, tx, BASE + 1, h, w)
    th = st.m()
    for tx, w, h in ((664, 36, 34), (740, 48, 40), (818, 34, 30), (904, 30, 26)):
        thorns(st, th, rd, tx, BASE + 1, w, h, n=16)

    # The moonwell, the lamps.
    wm = {k: st.m() for k in ("rim", "wall", "water", "course", "horn", "horn_b", "step")}
    moonwell(st, wm, WELL_X, BASE)
    lm = {k: st.m() for k in ("post", "cage", "orb")}
    lamp_pos = [moon_lamp(st, lm, x, BASE, h, hook) for x, h, hook in LAMPS]
    am = {k: st.m() for k in ("arch", "moon", "moon_cut")}
    moon_arch(st, am, ARCH_X, BASE, 56, 17)
    moon = sub(am["moon"], am["moon_cut"])
    # The furbolg den, the totem, the fire.
    dm = {k: st.m() for k in ("hide", "seam", "door", "pole", "antler", "skull", "sockets", "feather")}
    furbolg_den(st, dm, random.Random(sx(107)), DEN_X, BASE + 1)
    totem(st, dm, DEN_X + 50, BASE + 1)
    fire = {k: st.m() for k in ("logs", "stones", "flame")}
    for a in (-0.5, 0.5):
        st.line(fire["logs"], [(FIRE_X - 5 * math.cos(a) * 1.4, BASE), (FIRE_X + 5 * math.cos(a) * 1.4, BASE - 3)], 1.4)
    for k in range(6):
        st.ellipse(fire["stones"], FIRE_X - 7 + 2.8 * k, BASE + 0.6, 1.6, 1.1)
    st.poly(fire["flame"], [(FIRE_X - 3.2, BASE - 1), (FIRE_X - 1.5, BASE - 7), (FIRE_X, BASE - 4.5),
                            (FIRE_X + 0.8, BASE - 9.5), (FIRE_X + 2.2, BASE - 4), (FIRE_X + 3.2, BASE - 1)])
    # The fel brazier.
    bz = {k: st.m() for k in ("stone", "bowl", "flame")}
    st.poly(bz["stone"], [(BRAZIER_X - 5, BASE + 1), (BRAZIER_X + 5, BASE + 1), (BRAZIER_X + 2.4, BASE - 12),
                          (BRAZIER_X - 2.4, BASE - 12)])
    st.poly(bz["bowl"], [(BRAZIER_X - 9, BASE - 17), (BRAZIER_X + 9, BASE - 17), (BRAZIER_X + 5, BASE - 12),
                         (BRAZIER_X - 5, BASE - 12)])
    for side in (-1, 1):
        st.poly(bz["bowl"], [(BRAZIER_X + side * 9, BASE - 17), (BRAZIER_X + side * 12, BASE - 23),
                             (BRAZIER_X + side * 7.5, BASE - 17)])
    st.poly(bz["flame"], [(BRAZIER_X - 7, BASE - 17), (BRAZIER_X - 5, BASE - 25), (BRAZIER_X - 2.5, BASE - 21),
                          (BRAZIER_X - 0.5, BASE - 31), (BRAZIER_X + 2, BASE - 22), (BRAZIER_X + 4.5, BASE - 27),
                          (BRAZIER_X + 7, BASE - 17)])

    # Contact shadows.
    solid = st.m()
    for mk in (tr, dead, th, wm["wall"], lm["post"], dm["hide"], dm["pole"], bz["stone"], am["arch"]):
        solid = ImageChops.lighter(solid, mk)
    foot = mul(solid, profile_v(st.size, P(BASE - 10), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3)), 0.85), (0, 0, 0)))

    # Paint: trunks with moss on their lit side.
    bark_v = streaks(st, sx(110), vertical=True, density=2.6)
    bark_n = st.noise(int(W * 0.2), 10, sx(111), octaves=3, amp=1.0)
    put(st, tr, BARK, shade(st, tr, base=118, bev=3.0, bev_k=0.9, light=LIGHT, top=-14, bottom=4, y0=0, y1=BASE,
                            terms=[(bark_v, 1.0), (bark_n, 0.4), st.grain(sx(112), 10)]),
        outline=0.6, outline_col=(2, 2, 4), outline_a=0.8)
    mossy = mul(tr, sub(tr, offset(tr, P(4), P(-1))))
    mossy = mul(mossy, st.noise(80, 20, sx(113), 2, 1.0).point(lambda v: int(clamp((v - 100) * 3, 0, 255))))
    st.img.alpha_composite(tinted(blur(mossy, P(0.6)), (34, 52, 38), 0.6))
    put(st, dead, CORRUPT, shade(st, dead, base=110, bev=1.6, bev_k=1.0, light=LIGHT,
                                 terms=[(bark_v, 0.8), st.grain(sx(114), 12)]), outline=0.5, outline_col=(2, 1, 3))
    put(st, th, THORN, shade(st, th, base=110, bev=0.8, bev_k=1.2, light=LIGHT, terms=[st.grain(sx(115), 14)]),
        outline=0.4, outline_col=(2, 1, 3))
    put(st, cm, LEAF, shade(st, cm, base=96, bev=0, terms=[(bevel(blur(ch, P(0.5)), P(1.2), 1.3, light=LIGHT), 0.9),
                                                           st.grain(sx(116), 12)]),
        outline=0.4, outline_col=(1, 2, 3), outline_a=0.6)
    # The moonwell.
    stone_n = st.noise(160, 14, sx(117), octaves=2, amp=0.8)
    for key, base in (("horn_b", 104), ("wall", 104), ("rim", 128)):
        put(st, wm[key], NESTONE, shade(st, wm[key], base=base, bev=1.0, bev_k=1.2, light=LIGHT,
                                        terms=[(stone_n, 0.5), st.grain(sx(118), 8)]),
            outline=0.4, outline_col=(4, 4, 8))
    st.img.alpha_composite(tinted(mul(wm["course"], wm["wall"]), (10, 10, 18), 0.6))
    put(st, wm["water"], WATER, shade(st, wm["water"], base=180, bev=0,
                                      terms=[(radial(st, WELL_X - 6, BASE - 10, 16, 3, 3), 0.8)]))
    put(st, wm["horn"], NESTONE, shade(st, wm["horn"], base=116, bev=1.0, bev_k=1.3, light=LIGHT,
                                       terms=[(stone_n, 0.4)]), outline=0.4, outline_col=(4, 4, 8))
    put(st, wm["step"], NESTONE, shade(st, wm["step"], base=96, bev=0.6, light=LIGHT, terms=[(stone_n, 0.5)]),
        outline=0.3, outline_col=(4, 4, 8))
    put(st, am["arch"], NESTONE, shade(st, am["arch"], base=112, bev=1.0, bev_k=1.3, light=LIGHT,
                                       terms=[(stone_n, 0.4)]), outline=0.4, outline_col=(4, 4, 8))
    # Lamps.
    put(st, lm["post"], WOOD_DARK, shade(st, lm["post"], base=110, bev=0.5, light=LIGHT), outline=0.4,
        outline_col=(3, 2, 2))
    put(st, lm["cage"], NESTONE, shade(st, lm["cage"], base=96, bev=0.4, light=LIGHT), outline=0.3)
    # The den, the totem, the fire, the brazier.
    hide_n = st.noise(60, 10, sx(119), octaves=3, amp=1.0)
    put(st, dm["pole"], WOOD_DARK, shade(st, dm["pole"], base=114, bev=0.6, light=LIGHT), outline=0.4,
        outline_col=(3, 2, 2))
    put(st, dm["hide"], HIDE, shade(st, dm["hide"], base=100, bev=2.4, bev_k=1.1, light=LIGHT, top=10, bottom=-20,
                                    y0=BASE - 30, y1=BASE, terms=[(hide_n, 0.6), st.grain(sx(120), 10)]),
        outline=0.6, outline_col=(5, 3, 2))
    st.img.alpha_composite(tinted(mul(dm["seam"], dm["hide"]), (14, 9, 6), 0.75))
    st.img.alpha_composite(tinted(dm["door"], (5, 3, 3), 0.95))
    put(st, dm["antler"], BONE, shade(st, dm["antler"], base=116, bev=0.4, light=LIGHT), outline=0.3)
    put(st, dm["skull"], BONE, shade(st, dm["skull"], base=124, bev=0.8, bev_k=1.4, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(dm["sockets"], (6, 5, 4)))
    put(st, dm["feather"], LEAVES, shade(st, dm["feather"], base=150, bev=0))
    put(st, fire["stones"], STONE, shade(st, fire["stones"], base=110, bev=0.6, light=LIGHT), outline=0.3)
    put(st, fire["logs"], WOOD_DARK, shade(st, fire["logs"], base=90, bev=0.4), outline=0.3)
    put(st, bz["stone"], CORRUPT, shade(st, bz["stone"], base=116, bev=0.8, bev_k=1.2, light=LIGHT,
                                        terms=[(stone_n, 0.5)]), outline=0.4, outline_col=(2, 1, 3))
    put(st, bz["bowl"], IRON, shade(st, bz["bowl"], base=100, bev=0.8, bev_k=1.2, light=LIGHT), outline=0.4)

    # Ferns along the strip, roots between them, grass.
    fm = st.m()
    rf = random.Random(sx(121))
    for _ in range(90):
        x = rf.uniform(6, W - 6)
        if abs(wrapd(W, x, WELL_X)) < 34 or abs(wrapd(W, x, DEN_X)) < 34:
            continue
        fern(st, fm, rf, x, GROUND_Y + rf.uniform(1, 4), rf.uniform(5, 10), n=rf.randint(5, 8))
    fm = mul(fm, invert_l(scale_l(satyr, 0.9)))
    put(st, fm, FERN, shade(st, fm, base=118, bev=0.4, bev_k=1.0, light=LIGHT, top=14, bottom=-14, y0=GROUND_Y - 10,
                            y1=GROUND_Y + 4, terms=[st.grain(sx(122), 16)]))
    gm = st.m()
    tufts(st, gm, random.Random(sx(123)), 220, 0, W, GROUND_Y - 1, GROUND_Y + 5, 2, 5.5, clear=4)
    put(st, gm, MOSS, shade(st, gm, base=124, bev=0, terms=[st.grain(sx(124), 18)]))

    # Light: violet-blue twilight, cold pools at the well and lamps, the furbolgs' fire, fel at Satyrnaar.
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.25 + 0.75 * u))
    well_pool = ImageChops.lighter(radial(st, WELL_X, BASE - 10, 46, 26, 16),
                                   scale_l(radial(st, ARCH_X, BASE - 34, 20, 18, 10), 0.6))
    lamp_pool = ImageChops.lighter(*[radial(st, lx, ly, 22, 24, 12) for lx, ly in lamp_pos])
    fire_pool = radial(st, FIRE_X, BASE - 4, 34, 18, 12)
    fel_pool = ImageChops.lighter(mul(radial(st, SATYR_M, BASE - 16, 130, 40, 20), satyr),
                                  radial(st, BRAZIER_X, BASE - 22, 36, 30, 14))
    lt = light_rgb(st, (84, 92, 132), [(key, (40, 40, 70), 0.5), (well_pool, MOONSTONE, 0.55),
                                        (lamp_pool, MOONSTONE, 0.45), (fire_pool, FIRE, 0.5), (fel_pool, FEL, 0.6)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    solidA = A.point(lambda v: 255 if v > 200 else 0)
    rim(st, solidA, 1.1, 0, MOONLIGHT, 0.24)
    rim(st, mul(solidA, satyr), -1.1, 0, FEL, 0.3)
    # Glows after the light pass.
    st.img = add_light(st.img, mul(wm["water"], radial(st, WELL_X, BASE - 9, 26, 5, 3)), (120, 200, 230), 0.55)
    st.img.alpha_composite(tinted(mul(blur(wm["water"], P(5)), profile_v(st.size, P(BASE - 40), P(BASE - 8),
                                                                       lambda u: 255 * u)), MOONSTONE, 0.22))
    sparkle = st.m()
    rs = random.Random(sx(125))
    for _ in range(14):
        st.ellipse(sparkle, WELL_X + rs.uniform(-20, 20), BASE - 12 - rs.random() ** 0.7 * 26, 0.4, 0.4)
    st.img = add_light(st.img, sparkle, (190, 230, 250), 0.7)
    st.img.alpha_composite(tinted(sparkle, (190, 230, 250), 0.6))
    st.img = add_light(st.img, lm["orb"], (210, 240, 255), 0.9)
    st.img.alpha_composite(tinted(moon, (150, 200, 226), 0.9))
    st.img = add_light(st.img, moon, (200, 236, 250), 0.5)
    st.img.alpha_composite(tinted(blur(moon, P(3)), MOONSTONE, 0.2))
    for lx, ly in lamp_pos:
        st.img.alpha_composite(tinted(radial(st, lx, ly, 6, 6, 4), MOONSTONE, 0.16))
    st.img.alpha_composite(tinted(lm["orb"], (180, 226, 246), 0.9))
    st.img.alpha_composite(tinted(fire["flame"], (200, 90, 30)))
    st.img = add_light(st.img, fire["flame"], (255, 200, 110), 0.6)
    st.img.alpha_composite(tinted(blur(fire["flame"], P(3)), FIRE, 0.25))
    st.img.alpha_composite(tinted(bz["flame"], (110, 40, 150)))
    st.img = add_light(st.img, bz["flame"], (200, 140, 255), 0.6)
    st.img.alpha_composite(tinted(blur(bz["flame"], P(4)), FEL, 0.25))
    st.img = add_light(st.img, mul(veins, dead), FEL, 0.9)
    st.img = add_light(st.img, mul(blur(veins, P(1.5)), A), FEL, 0.4)
    motes = st.m()
    rm = random.Random(sx(126))
    for _ in range(40):
        st.ellipse(motes, SATYR_M + rm.uniform(-120, 120), rm.uniform(GROUND_Y - 40, GROUND_Y + 2), 0.35, 0.35)
    motes = mul(motes, satyr)
    st.img = add_light(st.img, motes, (210, 150, 255), 0.7)
    st.img.alpha_composite(tinted(motes, (190, 120, 240), 0.5))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Ashenvale: floor

ROAD_TOP = 25.5
ROAD_BOT = 54.5


def floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    g = st.rect(st.m(), -2, FLOOR_LIP - 2.2, W + 2, 132)
    gn = st.noise(40, 8, sx(201), octaves=3, amp=0.9)
    put(st, g, MOSS, shade(st, g, base=100, bev=0, top=8, bottom=-26, y0=FLOOR_LIP, y1=128,
                           terms=[(gn, 0.8), st.grain(sx(202), 12)]), shadow=(0, -2, 3, 0.6))
    # The path: dark loam, pressed leaves, roots across it.
    back = wavy(W, ROAD_TOP, [(0.9, 3, 0.3), (0.5, 8, 1.7), (0.3, 19, 0.6)], step=3)
    front = wavy(W, ROAD_BOT, [(1.2, 2, 1.1), (0.6, 7, 2.4), (0.3, 17, 0.2)], step=3)
    road = blur(st.poly(st.m(), back + front[::-1]), P(0.7))
    dn = st.noise(60, 10, sx(203), octaves=3, amp=0.9)
    pits = pebbles(st, sx(204), 200, ROAD_TOP, ROAD_BOT, 0.4, 0.9)
    put(st, road, LOAM, shade(st, road, base=120, bev=1.2, bev_k=0.8, light=LIGHT, top=10, bottom=-8, y0=ROAD_TOP,
                              y1=ROAD_BOT, terms=[(dn, 0.8), st.grain(sx(205), 10),
                                                  (bevel(pits, P(0.6), 1.2, light=LIGHT), 0.6)]))
    rm = st.m()
    rr = random.Random(sx(206))
    for x, y, ln, w, a in ((30, 33, 46, 2.4, 0.2), (150, 46, 40, 2.0, -0.25), (262, 30, 56, 2.8, 0.12),
                           (380, 50, 44, 2.2, -0.1), (470, 36, 30, 1.8, 0.3)):
        root(st, rm, rr, x, y, ln, w, a)
    stones = st.m()
    rocks(st, stones, random.Random(sx(207)), 34, 0, W, 30, 46, 1.6, 3.4, clear=2, flat_k=(0.45, 0.65))
    st.img.alpha_composite(tinted(scale_l(blur(offset(ImageChops.lighter(rm, stones), P(0.5), P(0.8)), P(0.7)), 0.8),
                                  (2, 2, 3)))
    put(st, rm, BARK, shade(st, rm, base=150, bev=1.2, bev_k=1.4, light=LIGHT, terms=[st.grain(sx(208), 12)]),
        outline=0.3, outline_col=(2, 2, 4))
    put(st, stones, STONE, shade(st, stones, base=112, bev=1.1, bev_k=1.1, light=LIGHT, terms=[st.grain(sx(209), 14)]))
    mossy = mul(stones, sub(stones, offset(stones, 0, P(1.2))))
    st.img.alpha_composite(tinted(mossy, (36, 56, 40), 0.6))
    # Fallen leaves: violet and amber, on the path and the band.
    lv, lh = st.m(), st.m()
    rl = random.Random(sx(210))
    for _ in range(260):
        x, y = rl.uniform(3, W - 3), rl.uniform(ROAD_TOP, 126)
        a = rl.uniform(0, math.pi)
        r = rl.uniform(1.0, 1.8) * (1 + (y - 30) / 120)
        pts = [(x + math.cos(a) * r * 1.6, y + math.sin(a) * r * 0.5), (x + math.cos(a + 1.6) * r * 0.6, y),
               (x - math.cos(a) * r * 1.6, y - math.sin(a) * r * 0.5), (x - math.cos(a + 1.6) * r * 0.6, y)]
        st.poly(lv, pts)
        st.poly(lh, pts, fill=rl.choice((70, 120, 200, 240)))
    put(st, lv, LEAVES, shade(st, lv, base=100, bev=0.3, light=LIGHT, terms=[(lh, 0.9), st.grain(sx(211), 14)]),
        shadow=(0.3, 0.5, 0.5, 0.6))
    # Grass and fern tips: the back verge (over the transparent rows), the front verge.
    bl = st.m()
    grass_blades(st, bl, rnd, 900, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6.0)
    grass_blades(st, bl, rnd, 600, ROAD_BOT - 1, ROAD_BOT + 5, 3, 6.5, 0.6)
    fm = st.m()
    rf = random.Random(sx(212))
    for _ in range(30):
        fern(st, fm, rf, rf.uniform(6, W - 6), FLOOR_LIP + rf.uniform(1, 3), rf.uniform(4, 7), n=6)
    for _ in range(22):
        fern(st, fm, rf, rf.uniform(8, W - 8), rf.uniform(WALK_Y + 6, 124), rf.uniform(8, 13), n=7)
    put(st, bl, MOSS, shade(st, bl, base=120, bev=0.4, top=16, bottom=-22, y0=FLOOR_LIP - 6, y1=128,
                            terms=[(gn, 0.6), st.grain(sx(213), 16)]))
    put(st, fm, FERN, shade(st, fm, base=116, bev=0.4, bev_k=1.0, light=LIGHT, terms=[st.grain(sx(214), 16)]))
    brocks = st.m()
    rocks(st, brocks, random.Random(sx(215)), 16, 0, W, WALK_Y + 2, 124, 2.0, 4.0, clear=2, flat_k=(0.5, 0.75))
    put(st, brocks, STONE, shade(st, brocks, base=100, bev=1.2, bev_k=1.3, light=LIGHT, terms=[st.grain(sx(216), 12)]),
        shadow=(0.8, 1.0, 1.2, 0.7))
    st.img.alpha_composite(tinted(mul(brocks, sub(brocks, offset(brocks, 0, P(1.4)))), (30, 48, 34), 0.6))

    # Light: violet twilight, a cool key on the path, the front falling into shadow.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    st.img = light_mult(st.img, light_rgb(st, (80, 86, 120), [(key, (100, 96, 130), 0.9)]))
    rim(st, ImageChops.lighter(bl, fm), 0.8, 0, MOONLIGHT, 0.14,
        gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    A = st.img.getchannel("A")
    front_m = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front_m, A), (2, 3, 6), 0.55))
    return st.finish(transparent=True)


JOBS = [
    ("ashenvale_far", far),
    ("ashenvale_mid", mid),
    ("ashenvale_floor", floor),
]
