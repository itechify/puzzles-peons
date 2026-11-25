"""The Scarlet Monastery's Graveyard (#85): Tirisfal at night outside the monastery's walls, low green-grey fog, the
Crusade's dead in their crypts and the Scourge that will not leave them there.

Layer                    Size      y    Speed  Contents
scarlet_graveyard_far    1024x128   0   0.25   opaque: a cold night sky going green-grey at the horizon, torn cloud
                                               and a pale moon half veiled; the monastery as a silhouette (x 100..330,
                                               floor 1's landmark; its west spires at x 120 and 154 and the
                                               crossing spire at 242 stand clear of the enemy slots): a nave with
                                               steep roofs, twin west spires, a crossing tower with its spire, buttresses, a dim red rose window and a few lit
                                               lancets; its curtain wall running off along a ridge of dead trees; fog
                                               rising from the low ground. Its bottom rows hide behind mid.
scarlet_graveyard_mid    1024x128   0   0.6    transparent: a crypt (x 560) with a pediment, columns, a sunburst over
                                               an iron door left ajar with a sick green glow inside, and lanterns either
                                               side; leaning headstones and crosses, spiked iron railings with stone
                                               posts (a bent and a missing bar), two dead oaks (a lantern hanging from
                                               one), an iron lantern post, a torn Scarlet banner on a planted standard,
                                               dead grass, fog drifting through it all, on a strip of grave earth
                                               (y 104+).
scarlet_graveyard_floor   512x128  88   1.0    transparent rows 0..20, then dead turf over grave earth, a wet earth
                                               path along the feet line with puddles catching the moon, fresh grave
                                               mounds and bones in front, dead grass tufts, fog; the front darkens where
                                               the intents sit.
"""

from stage.scarlet_kit import *  # noqa: F401,F403
from stage.scarlet_kit import P, Strip  # noqa: F401
from stage.duskwood import dead_oak
from stage.shadowfang import bones
from stage.silverpine import blades, gravestone, rot, vstrip_rgb, wisps

SEED = 8510

EARTH = [(0, (4, 4, 4)), (60, (18, 17, 15)), (128, (40, 37, 31)), (180, (66, 62, 52)), (230, (100, 96, 82)),
         (255, (136, 132, 114))]
TURF = [(0, (5, 6, 5)), (85, (18, 21, 16)), (128, (32, 36, 27)), (200, (60, 62, 44)), (255, (100, 98, 70))]
DEADGRASS = [(0, (10, 10, 6)), (90, (36, 36, 22)), (128, (56, 54, 34)), (200, (92, 86, 56)), (255, (136, 126, 88))]
GRAVE = [(0, (5, 6, 6)), (50, (20, 22, 22)), (100, (44, 47, 46)), (128, (60, 64, 62)), (165, (84, 88, 84)),
         (205, (116, 120, 112)), (240, (154, 158, 146)), (255, (192, 196, 182))]
BARK = [(0, (6, 6, 6)), (90, (18, 18, 17)), (128, (30, 29, 27)), (200, (58, 56, 50)), (255, (96, 92, 82))]
FOG = (88, 108, 96)
MOONLIT = (130, 156, 150)
LANTERN = (255, 168, 80)
SICK = (110, 200, 90)


def sx(k):
    return SEED + k


def snag(st, m, rnd, x, base, h):
    """A small dead tree for the skyline: a leaning trunk and a few forked, upswept limbs."""
    lean = rnd.uniform(-0.12, 0.12) * h
    st.poly(m, [(x - h * 0.06, base), (x + lean - h * 0.02, base - h), (x + lean + h * 0.02, base - h),
                (x + h * 0.06, base)])
    for _ in range(rnd.randint(3, 5)):
        u = rnd.uniform(0.35, 0.85)
        bx, by = x + lean * u, base - h * u
        side = rnd.choice((-1, 1))
        ln = h * rnd.uniform(0.25, 0.5) * (1.1 - u)
        tip = (bx + side * ln, by - ln * rnd.uniform(0.6, 1.1))
        st.line(m, [(bx, by), ((bx + tip[0]) / 2 + side * 1, (by + tip[1]) / 2 + 1), tip], max(0.6, h * 0.025))
        st.line(m, [tip, (tip[0] + side * ln * 0.3, tip[1] - ln * 0.2)], 0.5)


# ---------------------------------------------------------------- far

MON_X = 212             # the monastery's centre: west spires at x 120/154, crossing spire at 242 (floor 1)
HORIZON = 92


def monastery(st, sil, lit, red):
    """The Scarlet Monastery in silhouette: west front with two spires, the nave, a crossing tower and spire, the
    east end, buttresses and pinnacles. Lit windows go into `lit`, the rose window into `red`."""
    b = HORIZON + 4
    x0 = MON_X - 110
    # Nave and aisles.
    st.rect(sil, x0 + 30, b - 30, x0 + 196, b + 6)
    st.poly(sil, [(x0 + 30, b - 30), (x0 + 113, b - 52), (x0 + 196, b - 30)])
    st.rect(sil, x0 + 20, b - 18, x0 + 210, b + 6)
    # The west front: two towers with spires.
    for tx in (x0 + 18, x0 + 52):
        st.rect(sil, tx - 9, b - 58, tx + 9, b + 6)
        st.poly(sil, [(tx - 10, b - 58), (tx, b - 86), (tx + 10, b - 58)])
        for d in (-1, 1):
            st.poly(sil, [(tx + d * 9 - 1.4, b - 58), (tx + d * 9, b - 66), (tx + d * 9 + 1.4, b - 58)])
        st.poly(lit, lancet(tx - 1.4, tx + 1.4, b - 40, b - 44, b - 33))
    st.poly(sil, [(x0 + 18, b - 58), (x0 + 35, b - 70), (x0 + 52, b - 58)])
    st.ellipse(red, x0 + 35, b - 46, 5.2, 5.2)
    # The crossing tower and its spire.
    cx = x0 + 140
    st.rect(sil, cx - 12, b - 72, cx + 12, b - 20)
    st.poly(sil, [(cx - 13, b - 72), (cx, b - 98), (cx + 13, b - 72)])
    for d in (-1, 1):
        st.poly(sil, [(cx + d * 12 - 1.4, b - 72), (cx + d * 12, b - 80), (cx + d * 12 + 1.4, b - 72)])
    st.poly(lit, lancet(cx - 1.8, cx + 1.8, b - 56, b - 60, b - 49))
    # The east end: a lower apse with a chapel roof.
    st.rect(sil, x0 + 196, b - 26, x0 + 226, b + 6)
    st.poly(sil, [(x0 + 192, b - 26), (x0 + 211, b - 40), (x0 + 230, b - 26)])
    # Buttresses and pinnacles along the nave, lit lancets between them.
    for k in range(7):
        bx = x0 + 70 + k * 18
        st.poly(sil, [(bx - 2, b - 34), (bx + 2, b - 34), (bx + 5, b - 10), (bx + 5, b + 6), (bx - 2, b + 6)])
        st.poly(sil, [(bx - 1.4, b - 34), (bx, b - 41), (bx + 1.4, b - 34)])
        if k < 6 and k % 2 == 0:
            st.poly(lit, lancet(bx + 8, bx + 10.4, b - 22, b - 25, b - 15))


def make_scarlet_graveyard_far():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(1))
    st.img = vstrip_rgb(st, [(0, (5, 8, 11)), (40, (12, 18, 22)), (78, (30, 40, 40)), (HORIZON, (50, 62, 56)),
                             (128, (28, 34, 30))]).convert("RGBA")
    # Stars, few and faint; the moon half behind cloud.
    stars = st.m()
    for _ in range(70):
        st.ellipse(stars, rnd.uniform(0, W), rnd.uniform(4, 60), 0.35, 0.35)
    st.img = add_light(st.img, mul(stars, profile_v(st.size, 0, P(70), lambda u: 255 * (1 - u))), (150, 170, 170), 0.5)
    mx, my, mr = 292, 30, 6
    st.img = add_light(st.img, radial(st, mx, my, 36, 30, 20), (60, 80, 76), 0.5)
    disc = st.ellipse(st.m(), mx, my, mr, mr)
    maria = st.noise(60, 18, sx(2), octaves=2, amp=1.0)
    st.img.alpha_composite(material(disc, [(0, (60, 70, 68)), (128, (150, 162, 156)), (220, (200, 210, 200)),
                                           (255, (226, 232, 222))],
                                    shade(st, disc, base=190, bev=mr * 0.45, bev_k=0.5, terms=[(maria, 0.5)])))
    # Torn cloud: long bands, lit underneath near the moon.
    cl = st.noise(7, 10, sx(3), octaves=4, amp=1.3).point(lambda v: int(clamp((v - 118) * 3.2, 0, 255)))
    band = profile_v(st.size, P(6), P(70), lambda u: 255 * math.sin(math.pi * u) ** 0.8)
    clouds = mul(blur(cl, P(1.2)), band)
    st.img.alpha_composite(tinted(clouds, (22, 28, 30), 0.85))
    st.img = add_light(st.img, mul(sub(clouds, offset(clouds, 0, P(-1.5))), radial(st, mx, my, 120, 50, 40)),
                       (90, 110, 104), 0.5)
    veil = st.m()
    st.ellipse(veil, mx + 6, my + 5, 14, 3.2)
    st.ellipse(veil, mx - 8, my + 7, 10, 2.4)
    st.img.alpha_composite(tinted(blur(veil, P(1.2)), (26, 34, 34), 0.8))

    # A far ridge of dead trees, then the monastery and its curtain wall in front of it.
    ridge = st.m()
    pts = [(x, HORIZON - 4 + 3 * math.sin(2 * math.pi * x / W * 3 + 0.6) + 2 * math.sin(2 * math.pi * x / W * 7))
           for x in range(0, W + 1, 8)]
    pts[-1] = (W, pts[0][1])
    st.poly(ridge, pts + [(W, 130), (0, 130)])
    x = 2.0
    while x < W - 2:
        snag(st, ridge, rnd, x, HORIZON - 2, rnd.uniform(8, 22))
        x += rnd.uniform(9, 22)
    st.img.alpha_composite(tinted(ridge, (24, 30, 30)))
    st.img.alpha_composite(tinted(sub(ridge, offset(ridge, 0, P(0.8))), (60, 74, 70), 0.25))
    haze = profile_v(st.size, P(70), P(HORIZON + 6), lambda u: 255 * u)
    st.img.alpha_composite(tinted(mul(haze, ridge), (44, 56, 52), 0.35))

    st.img = add_light(st.img, radial(st, MON_X + 10, 64, 150, 40, 36), (34, 46, 44), 0.8)
    sil, lit, red = st.m(), st.m(), st.m()
    monastery(st, sil, lit, red)
    wall = st.m()
    b = HORIZON + 4
    st.rect(wall, MON_X + 116, b - 12, MON_X + 520, b + 8)
    st.rect(wall, MON_X - 210, b - 10, MON_X - 110, b + 8)
    for k in range(60):
        cx = MON_X + 118 + k * 7
        if cx < MON_X + 518:
            st.rect(wall, cx, b - 15, cx + 3.5, b - 12)
    for tx in (MON_X + 300, MON_X + 470):
        st.rect(wall, tx - 6, b - 24, tx + 6, b)
        st.poly(wall, [(tx - 7, b - 24), (tx, b - 36), (tx + 7, b - 24)])
    sil = mask_union(sil, wall)
    st.img.alpha_composite(tinted(sil, (12, 15, 17)))
    # Moonlight on the edges facing the moon (up and to the right).
    st.img = add_light(st.img, blur(sub(sil, offset(sil, P(-0.8), P(0.8))), P(0.3)), MOONLIT, 0.42)
    st.img.alpha_composite(tinted(blur(red, P(1.5)), (120, 20, 16), 0.6))
    st.img.alpha_composite(tinted(red, (150, 34, 22), 0.85))
    rs = st.m()
    sunburst(st, rs, MON_X - 75, HORIZON + 4 - 46, 4.0, rays=8)
    st.img.alpha_composite(tinted(rs, (200, 120, 40), 0.6))
    st.img.alpha_composite(tinted(blur(lit, P(1.2)), LANTERN, 0.3))
    st.img.alpha_composite(tinted(lit, (196, 120, 56), 0.75))

    # Fog rising off the low ground.
    fog = wisps(st, sx(4), 74, 124, cells=6, k=2.6, cut=112)
    st.img.alpha_composite(tinted(fog, FOG, 0.55))
    low = profile_v(st.size, P(84), P(128), lambda u: 255 * smoothstep(0, 1, u))
    st.img.alpha_composite(tinted(low, (46, 58, 52), 0.5))
    top = profile_v(st.size, 0, P(22), lambda u: 255 * (1 - u) ** 1.4)
    st.img.alpha_composite(tinted(top, (2, 3, 4), 0.5))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- mid

GROUND_Y = 104
CRYPT_X = 560


def crypt(st, cm, x, base):
    """A Crusade crypt: a stone front with a pediment and a sunburst, two columns, steps, an iron-bound door ajar
    on the dark, a lantern on a bracket either side."""
    st.rect(cm["stone"], x - 34, base - 46, x + 34, base - 4)
    st.poly(cm["roof"], [(x - 40, base - 46), (x, base - 66), (x + 40, base - 46), (x + 36, base - 43),
                         (x, base - 61), (x - 36, base - 43)])
    st.rect(cm["roof"], x - 40, base - 47, x + 40, base - 43)
    st.poly(cm["tymp"], [(x - 32, base - 47), (x, base - 61), (x + 32, base - 47)])
    sunburst(st, cm["sun"], x, base - 52, 5.0, rays=10)
    for cx in (x - 24, x + 24):
        st.rect(cm["col"], cx - 3.4, base - 41, cx + 3.4, base - 7)
        st.rect(cm["cap"], cx - 5, base - 43, cx + 5, base - 40.5)
        st.rect(cm["cap"], cx - 5, base - 8, cx + 5, base - 5.5)
    for k, w in enumerate((40, 44, 48)):
        st.rect(cm["step"], x - w, base - 6 + k * 2.2, x + w, base - 3.8 + k * 2.2)
    door = [(x - 11, base - 6), (x - 11, base - 30)] + [(x + math.cos(math.pi - math.pi * i / 12) * 11,
                                                         base - 30 - math.sin(math.pi * i / 12) * 9)
                                                        for i in range(1, 12)] + [(x + 11, base - 30), (x + 11, base - 6)]
    st.poly(cm["dark"], door)
    st.poly(cm["leaf"], [(x - 11, base - 6), (x - 11, base - 36), (x - 3, base - 38), (x - 4, base - 6)])
    for yy in (base - 30, base - 14):
        st.poly(cm["band"], [(x - 11, yy), (x - 3.6, yy - 0.8), (x - 3.6, yy + 0.8), (x - 11, yy + 1.6)])
    for d in (-1, 1):
        lx = x + d * 44
        st.line(cm["iron"], [(x + d * 34, base - 36), (lx, base - 36), (lx, base - 34)], 1.0)
        st.poly(cm["glass"], [(lx - 2.6, base - 33), (lx + 2.6, base - 33), (lx + 3, base - 26), (lx - 3, base - 26)])
        st.poly(cm["iron"], [(lx - 3.8, base - 32.4), (lx, base - 35.5), (lx + 3.8, base - 32.4)])
        st.rect(cm["iron"], lx - 3.6, base - 26, lx + 3.6, base - 24.8)
    return [(x - 44, base - 29.5), (x + 44, base - 29.5)]


def railing(st, rm, x0, x1, base, bent=None, missing=None):
    """Spiked iron railings between stone posts: two rails, bars with spear tips; one bar bent, one gone."""
    n = int((x1 - x0) / 3.6)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        if missing is not None and i == missing:
            continue
        top = base - 18
        if bent is not None and i == bent:
            pts = rot([(x - 0.45, base), (x + 0.45, base), (x + 0.45, top), (x - 0.45, top)], x, base - 6, 0.35)
            st.poly(rm["iron"], pts)
            continue
        st.rect(rm["iron"], x - 0.45, top, x + 0.45, base)
        st.poly(rm["iron"], [(x - 1.2, top + 0.4), (x, top - 2.6), (x + 1.2, top + 0.4)])
    for yy in (base - 15, base - 4):
        st.rect(rm["iron"], x0, yy - 0.6, x1, yy + 0.6)
    for px in (x0, x1):
        st.rect(rm["post"], px - 3, base - 22, px + 3, base + 1)
        st.poly(rm["post"], [(px - 3.8, base - 22), (px, base - 26), (px + 3.8, base - 22)])


def lantern_post(st, lm, x, base, h=50):
    """An iron post with a shepherd's-crook arm and a lantern hanging from it. Returns the lantern's centre."""
    st.poly(lm["post"], [(x - 3, base + 1), (x + 3, base + 1), (x + 2, base - 4), (x - 2, base - 4)])
    st.rect(lm["iron"], x - 0.8, base - h, x + 0.8, base - 3)
    arm = [(x + 8 * (i / 10), base - h - 4 * math.sin(math.pi * i / 10)) for i in range(11)]
    st.line(lm["iron"], arm, 1.0)
    return hang_lantern(st, lm, x + 8, base - h)


def hang_lantern(st, lm, x, y):
    st.line(lm["iron"], [(x, y), (x, y + 3)], 0.6)
    st.poly(lm["iron"], [(x - 3.4, y + 4.4), (x, y + 2.6), (x + 3.4, y + 4.4)])
    st.poly(lm["glass"], [(x - 2.4, y + 4.4), (x + 2.4, y + 4.4), (x + 2.8, y + 10), (x - 2.8, y + 10)])
    st.rect(lm["iron"], x - 3.3, y + 10, x + 3.3, y + 11.2)
    st.line(lm["iron"], [(x - 2.6, y + 4.4), (x - 3, y + 10)], 0.5)
    st.line(lm["iron"], [(x + 2.6, y + 4.4), (x + 3, y + 10)], 0.5)
    return (x, y + 7.2)


def make_scarlet_graveyard_mid():
    st = Strip(1024, 128)
    rnd = random.Random(sx(100))
    base = GROUND_Y + 6
    # Grave earth with dead turf on top, humped here and there.
    g = ground_mask(st, sx(101), GROUND_Y, amp=2.4)
    for x0, x1, h in ((140, 210, 4), (330, 400, 3), (690, 760, 4), (900, 960, 3)):
        st.poly(g, [(x0, GROUND_Y + 1)] + [(x0 + (x1 - x0) * i / 10, GROUND_Y + 1 - h * math.sin(math.pi * i / 10))
                                          for i in range(11)] + [(x1, GROUND_Y + 1)])
    gn = st.noise(60, 6, sx(102), octaves=3, amp=0.9)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-1.5)), P(3)), (0, 0, 0), 0.5))
    put(st, g, TURF, shade(st, g, base=110, bev=1.2, bev_k=1.0, top=14, bottom=-40, y0=GROUND_Y - 4, y1=128,
                           terms=[(gn, 0.8), st.grain(sx(103), 10)]))

    # Two dead oaks reaching out of frame, a lantern hanging from the right one's limb.
    trunks = st.m()
    dead_oak(st, trunks, rnd, 40, base + 1, 100, 13)
    dead_oak(st, trunks, rnd, 860, base + 1, 104, 14)
    lm = {k: st.m() for k in ("iron", "glass", "post")}
    lamps = []
    st.line(lm["iron"], [(882, 34), (882, 44)], 0.6)
    lamps.append(hang_lantern(st, lm, 882, 44))
    drop(st, trunks, 3, 1, 3, 0.5)
    put(st, trunks, BARK, shade(st, trunks, base=112, bev=3.0, bev_k=1.2, terms=[streaks(st, sx(104))]))

    # The torn banner on its standard, the crypt, railings, headstones, a lantern post.
    bm = {k: st.m() for k in BANNER_KEYS}
    staff = st.rect(st.m(), 418.8, 14, 421.2, base + 1)
    st.poly(staff, [(418, 14), (422, 14), (420, 8)])
    scarlet_banner(st, bm, 408, 18, 24, 44, sx(110), tatter=0.9)
    cm = {k: st.m() for k in ("stone", "roof", "tymp", "sun", "col", "cap", "step", "dark", "leaf", "band", "iron",
                               "glass")}
    lamps += crypt(st, cm, CRYPT_X, base)
    rm = {k: st.m() for k in ("iron", "post")}
    railing(st, rm, 96, 196, base, bent=9)
    railing(st, rm, 456, 512, base + 1, missing=5)
    railing(st, rm, 612, 690, base + 1, bent=14)
    railing(st, rm, 940, 1010, base)
    lamps.append(lantern_post(st, lm, 300, base + 1, 56))
    lamps.append(lantern_post(st, lm, 760, base, 50))
    stones = st.m()
    for x, kind, w, h, lean in ((70, "round", 9, 14, -0.18), (120, "cross", 10, 18, 0.12), (166, "round", 8, 12, 0.22),
                                (232, "broken", 9, 11, -0.1), (262, "round", 10, 16, 0.08), (352, "cross", 9, 16, -0.25),
                                (384, "round", 9, 13, 0.15), (470, "round", 8, 12, -0.12), (650, "broken", 10, 12, 0.2),
                                (712, "cross", 10, 19, 0.1), (738, "round", 8, 11, -0.3), (812, "round", 10, 15, 0.14),
                                (920, "cross", 9, 17, -0.12), (980, "round", 9, 13, 0.25)):
        gravestone(st, stones, kind, x, base + rnd.uniform(-1, 1.5), w, h, lean)

    solid = mask_union(cm["stone"], cm["step"], stones, rm["post"])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    drop(st, foot, 3, 1, 3, 0.85)
    moss = st.noise(80, 20, sx(120), octaves=3, amp=1.0)
    put(st, cm["stone"], GRAVE, shade(st, cm["stone"], base=116, bev=1.0, bev_k=1.3, terms=[(moss, 0.6),
                                                                                         st.grain(sx(121), 8)]),
        outline=0.6, outline_col=(3, 4, 4))
    blocks, tone = courses(st, [base - 46 + 7 * k for k in range(7)], 1.4, 2.6, sx(122), gap=0.8, tone_amp=18)
    st.img.alpha_composite(tinted(mul(sub(cm["stone"], blocks), cm["stone"]), (6, 7, 7), 0.6))
    put(st, cm["tymp"], GRAVE, shade(st, cm["tymp"], base=96, bev=0.6, bev_k=1.2, terms=[(moss, 0.5)]))
    put(st, mul(cm["sun"], cm["tymp"]), GOLD, shade(st, cm["sun"], base=84, bev=0.5, bev_k=1.4, terms=[(moss, 0.4)]))
    put(st, cm["roof"], GRAVE, shade(st, cm["roof"], base=132, bev=0.9, bev_k=1.5, terms=[(moss, 0.5)]), outline=0.5)
    put(st, cm["col"], GRAVE, shade(st, cm["col"], base=126, bev=1.6, bev_k=1.2, terms=[(moss, 0.4)]), outline=0.4)
    put(st, cm["cap"], GRAVE, shade(st, cm["cap"], base=134, bev=0.6, bev_k=1.5))
    put(st, cm["step"], GRAVE, shade(st, cm["step"], base=112, bev=0.6, bev_k=1.3, terms=[(moss, 0.6)]))
    st.img.alpha_composite(tinted(cm["dark"], (4, 6, 5)))
    st.img = add_light(st.img, mul(radial(st, CRYPT_X + 2, base - 14, 10, 14, 6), sub(cm["dark"], cm["leaf"])), SICK,
                       0.3)
    put(st, cm["leaf"], IRON, shade(st, cm["leaf"], base=96, bev=0.8, bev_k=1.4,
                                    terms=[streaks(st, sx(123), density=1.6)]), outline=0.4)
    put(st, cm["band"], IRON, shade(st, cm["band"], base=130, bev=0.3, bev_k=1.4))
    put(st, stones, GRAVE, shade(st, stones, base=118, bev=1.3, bev_k=1.4, terms=[(moss, 0.7), st.grain(sx(124), 10)]),
        outline=0.6, outline_col=(3, 4, 4))
    lich = mul(st.noise(200, 40, sx(125), octaves=2, amp=1.2).point(lambda v: int(clamp((v - 140) * 5, 0, 255))),
               mask_union(stones, cm["stone"], cm["roof"]))
    st.img.alpha_composite(tinted(lich, (60, 76, 44), 0.35))
    put(st, rm["post"], GRAVE, shade(st, rm["post"], base=110, bev=0.9, bev_k=1.4, terms=[(moss, 0.5)]), outline=0.5)
    drop(st, rm["iron"], 1.5, 0.8, 1.0, 0.6)
    put(st, rm["iron"], IRON, shade(st, rm["iron"], base=110, bev=0.4, bev_k=1.4), outline=0.3)
    put(st, staff, WOOD_DARK, shade(st, staff, base=118, bev=0.6, bev_k=1.4), outline=0.4)
    paint_banners(st, bm, 18, 64, sx(130), gain=0.9)
    put(st, mask_union(lm["iron"], cm["iron"]), IRON, shade(st, mask_union(lm["iron"], cm["iron"]), base=116, bev=0.5,
                                                            bev_k=1.4), outline=0.3)
    put(st, lm["post"], GRAVE, shade(st, lm["post"], base=110, bev=0.6, bev_k=1.3))

    # Dead grass at the feet of everything.
    grass = st.m()
    blades(st, grass, rnd, 900, GROUND_Y + 1, base + 4, 2, 6, w=0.5)
    put(st, grass, DEADGRASS, shade(st, grass, base=110, bev=0, top=20, bottom=-30, y0=GROUND_Y - 4, y1=base + 4,
                                    terms=[st.grain(sx(131), 18)]))

    # Light: a cold, green-grey night; moonlight from the upper right; warm pools under the lanterns.
    pools = [(radial(st, lx, ly + 6, 30, 26, 16), LANTERN, 0.5) for lx, ly in lamps]
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.35 + 0.65 * u))
    st.img = light_mult(st.img, light_rgb(st, (120, 134, 130), pools + [(key, (34, 40, 38), 0.7)]))
    a = st.img.getchannel("A")
    st.img = add_light(st.img, mul(blur(sub(a, offset(a, P(-0.8), P(0.8))), P(0.3)), a), MOONLIT, 0.18)
    glass = mask_union(lm["glass"], cm["glass"])
    st.img.alpha_composite(tinted(glass, (200, 120, 50), 0.9))
    for lx, ly in lamps:
        st.img = add_light(st.img, radial(st, lx, ly, 1.6, 2.4, 0.8), (255, 220, 150), 0.7)
        st.img = add_light(st.img, mul(radial(st, lx, ly, 12, 12, 8), a), LANTERN, 0.22)
    # Fog drifting through, thickest at the ground.
    fog = wisps(st, sx(140), 84, 124, cells=5, k=2.4, cut=116)
    st.img.alpha_composite(tinted(fog, FOG, 0.55))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- floor

PATH_BACK = 27.0
PATH_FRONT = 43.0


def make_scarlet_graveyard_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    g = ground_mask(st, sx(201), FLOOR_LIP, amp=1.2)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-2)), P(3)), (0, 0, 0), 0.6))
    en = st.noise(40, 14, sx(202), octaves=4, amp=1.0)
    put(st, g, EARTH, shade(st, g, base=104, bev=1.2, top=6, bottom=-40, y0=FLOOR_LIP, y1=128,
                            terms=[(en, 0.9), st.grain(sx(203), 10)]))
    # Dead turf behind the path and in front of it (broken by bare patches), the path wet and darker.
    turf = mul(st.noise(30, 8, sx(204), octaves=3, amp=1.2).point(lambda v: int(clamp((v - 104) * 4, 0, 255))),
               g)
    path = st.m()
    bk = [(x, PATH_BACK + 1.5 * math.sin(2 * math.pi * x / W * 2 + 0.4) + rnd.uniform(-0.4, 0.4))
          for x in range(0, W + 1, 4)]
    fr = [(x, PATH_FRONT + 1.8 * math.sin(2 * math.pi * x / W * 3 + 1.1) + rnd.uniform(-0.5, 0.5))
          for x in range(0, W + 1, 4)]
    bk[-1] = (W, bk[0][1])
    fr[-1] = (W, fr[0][1])
    st.poly(path, bk + fr[::-1])
    path = blur(path, P(0.8))
    turf = sub(turf, grow(path, P(2)))
    put(st, turf, TURF, shade(st, turf, base=108, bev=0.8, bev_k=1.0, terms=[(en, 0.6), st.grain(sx(205), 12)]))
    pn = st.noise(40, 3, sx(209), octaves=3, amp=0.8)
    put(st, path, EARTH, shade(st, path, base=122, bev=0, top=10, bottom=-10, y0=PATH_BACK, y1=PATH_FRONT,
                               terms=[(pn, 0.7), st.grain(sx(215), 8)]))
    streak = st.noise(24, 2, sx(216), octaves=3, amp=1.0)
    wet = mul(streak.point(lambda v: int(clamp((v - 130) * 3, 0, 255))), path)
    st.img = add_light(st.img, blur(wet, P(1.2)), MOONLIT, 0.12)
    ruts = st.m()
    for y in (PATH_BACK + 4.5, PATH_FRONT - 5):
        st.line(ruts, [(x, y + 0.8 * math.sin(2 * math.pi * x / W * 4)) for x in range(0, W + 1, 8)], 1.2)
    st.img.alpha_composite(tinted(mul(blur(ruts, P(0.5)), path), (4, 4, 4), 0.5))
    # Puddles on the path: dark water with the moon's cold sheen.
    pud = st.m()
    for cx, cy, rx, ry in ((70, 33, 16, 2.2), (60, 34.5, 6, 1.4), (240, 38, 22, 2.6), (402, 31, 12, 1.8),
                           (470, 36, 9, 1.6)):
        st.ellipse(pud, cx, cy, rx, ry)
    pud = blur(pud, P(0.5))
    st.img.alpha_composite(tinted(pud, (8, 10, 12), 0.85))
    sheen = mul(blur(sub(pud, offset(pud, 0, P(1.0))), P(0.6)), pud)
    st.img = add_light(st.img, sheen, MOONLIT, 0.4)
    glint = st.m()
    for cx, cy in ((76, 33.4), (250, 38.2), (406, 31)):
        st.ellipse(glint, cx, cy, 3.4, 0.4)
    st.img = add_light(st.img, mul(blur(glint, P(0.3)), pud), (170, 196, 190), 0.3)

    # Fresh grave mounds in front: long humps of turned earth, a headstone stub at one.
    mounds = st.m()
    for cx, cy, rx, ry in ((110, 70, 34, 5), (330, 64, 30, 4.4), (470, 96, 36, 7)):
        st.ellipse(mounds, cx, cy, rx, ry)
    drop(st, mounds, 0, 1.5, 2, 0.7)
    put(st, mounds, EARTH, shade(st, mounds, base=112, bev=3.0, bev_k=1.0,
                                 terms=[(st.noise(80, 20, sx(206), octaves=3, amp=1.0), 0.6), st.grain(sx(207), 12)]))
    marks = st.m()
    for x, y, h in ((96, 69, 12), (482, 95, 16)):
        st.poly(marks, rot([(x - 0.9, y), (x + 0.9, y), (x + 0.9, y - h), (x - 0.9, y - h)], x, y, 0.12))
        st.poly(marks, rot([(x - h * 0.3, y - h * 0.72), (x + h * 0.3, y - h * 0.72), (x + h * 0.3, y - h * 0.62),
                            (x - h * 0.3, y - h * 0.62)], x, y, 0.12))
    drop(st, marks, 1.5, 1, 1.2, 0.8)
    put(st, marks, WOOD_DARK, shade(st, marks, base=130, bev=0.5, bev_k=1.4), outline=0.4)
    clods = pebbles(st, sx(208), 80, 46, 120, 0.5, 1.6)
    put(st, clods, EARTH, shade(st, clods, base=118, bev=0.8, bev_k=1.6))
    bm = {"bone": st.m(), "holes": st.m()}
    for x0, y, n, sk, sd in ((180, 56, 4, 1, sx(210)), (390, 84, 5, 0, sx(211)), (16, 100, 3, 1, sx(212))):
        bones(st, bm, x0, x0 + 22, y, n, sk, sd)
    drop(st, bm["bone"], 1, 1, 1, 0.8)
    put(st, bm["bone"], BONE, shade(st, bm["bone"], base=100, bev=0.7, bev_k=1.6, terms=[st.grain(sx(213), 10)]))
    st.img.alpha_composite(tinted(mul(bm["holes"], bm["bone"]), (6, 5, 4), 0.95))
    # Dead grass tufts along the path's edges and on the mounds.
    grass = st.m()
    blades(st, grass, rnd, 260, FLOOR_LIP + 1, PATH_BACK - 1, 2, 5, w=0.45)
    blades(st, grass, rnd, 300, PATH_FRONT + 2, 62, 3, 7, w=0.55)
    blades(st, grass, rnd, 160, 64, 120, 4, 9, w=0.6)
    put(st, grass, DEADGRASS, shade(st, grass, base=112, bev=0, terms=[st.grain(sx(214), 18)]))

    floor_light(st, (124, 136, 132), (100, 118, 112), key_gain=1.1, front_a=0.6)
    fog = wisps(st, sx(220), 14, 60, cells=4, k=2.2, cut=118)
    st.img.alpha_composite(tinted(mul(fog, st.img.getchannel("A")), FOG, 0.28))
    return st.finish(transparent=True)


JOBS = [
    ("scarlet_graveyard_far", make_scarlet_graveyard_far),
    ("scarlet_graveyard_mid", make_scarlet_graveyard_mid),
    ("scarlet_graveyard_floor", make_scarlet_graveyard_floor),
]
