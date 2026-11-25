"""Hillsbrad Foothills (#88): green foothills by moonlight under the snowy Alterac peaks, Durnholde Keep's ruin on
its hill, Southshore's timber-and-plaster houses and its dock on the coast, the orchards and farms of the Fields.

Layer             Size      y    Speed  Contents
hillsbrad_far    1024x128   0   0.25   opaque: a clear night sky (deep blue, a few stars, thin moonlit cloud), a big
                                       moon up to the right of the keep (x 300), the Alterac range of tall jagged
                                       snow-capped peaks lit silver on their moonward (right) faces, dark pined
                                       foothills, and Durnholde Keep (x 60..230, inside floor 1's window): a grey
                                       castle ruin on a grassy crag, its square keep broken off in steps, one round
                                       tower still roofed (with a hole in it), the other fallen to a stump, a breach
                                       in the crenellated curtain wall over a rubble slide, a gatehouse lit from
                                       inside, Syndicate torches and lit windows. Further on, rolling hills of fields
                                       and hedgerows with clumps of trees, the sea in a dip (x 500..780) with
                                       Southshore's far lights across the bay, and a farmstead with a lit window.
                                       Its bottom rows hide behind mid.
hillsbrad_mid    1024x128   0   0.6    transparent: on a strip of meadow grass (y 104+), an apple orchard behind a
                                       split-rail fence (x 0..215), two Southshore houses (x 228..384: white plaster
                                       between dark timbers, jettied upper floors, a cross gable, warm tile roofs,
                                       lit leaded windows, a chimney) and a lamp post, a well and a cart, then the
                                       shore: dark water with moon glints, a wooden dock on piles with crates, a
                                       barrel and a lantern, a moored rowboat, a Torn Fin murloc hut of reeds with a
                                       fish rack, and the Hillsbrad Fields: a plank barn, haystacks, a scarecrow
                                       and the fence again.
hillsbrad_floor   512x128  88   1.0    transparent rows 0..20 (grass tips), then a meadow verge, a farm track of
                                       packed earth (cart ruts, hoofprints, fieldstones under the feet line, a
                                       puddle catching the moon), a front verge and a dark band of clover, grass,
                                       small white flowers and stones that darkens toward the front.

The moon is up to the right everywhere: bevels and rims come from the upper right. Warm light only from windows,
the lamp, the dock lantern and the keep's torches.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401
from stage.loch_modan import chunks, curve, facets, hprof, pine, rocks, tufts, vstrip_rgb, wave, wavy, wrapd
from stage.silverpine import rot, wisps

SEED = 8800
LIGHT = (0.7, -0.7)             # the moon, up to the right
MOONL = (150, 170, 210)         # moonlight
WARM = (255, 176, 90)           # windows, lamps and torches
TORCH = (255, 140, 60)

# ---------------------------------------------------------------- materials (128 = base tone)

SNOW = [(0, (18, 24, 44)), (80, (50, 60, 90)), (128, (82, 94, 126)), (180, (118, 130, 160)), (225, (154, 166, 192)),
        (255, (192, 202, 222))]
PEAK = [(0, (8, 11, 22)), (70, (20, 26, 42)), (128, (36, 42, 62)), (180, (54, 60, 80)), (230, (78, 84, 102)),
        (255, (108, 112, 128))]
HILL = [(0, (4, 8, 7)), (60, (13, 24, 18)), (128, (28, 46, 30)), (180, (46, 66, 40)), (230, (72, 92, 56)),
        (255, (104, 124, 80))]
TREES = [(0, (2, 5, 5)), (60, (7, 15, 13)), (128, (16, 32, 24)), (180, (28, 48, 34)), (230, (48, 70, 48)),
         (255, (80, 100, 72))]
PINE = [(0, (2, 4, 6)), (60, (6, 12, 14)), (128, (14, 26, 26)), (180, (24, 40, 38)), (230, (44, 60, 54)),
        (255, (74, 90, 80))]
CASTLE = [(0, (6, 7, 10)), (60, (22, 24, 30)), (128, (46, 49, 56)), (180, (70, 73, 80)), (230, (102, 104, 108)),
          (255, (144, 144, 144))]
CRAG = [(0, (5, 6, 8)), (60, (18, 20, 24)), (128, (38, 40, 44)), (180, (60, 62, 64)), (230, (88, 88, 88)),
        (255, (120, 118, 114))]
SLATE = [(0, (4, 5, 8)), (70, (14, 17, 24)), (128, (28, 33, 42)), (190, (46, 54, 66)), (255, (82, 92, 106))]
GRASS = [(0, (4, 7, 4)), (60, (14, 24, 13)), (128, (32, 50, 26)), (180, (52, 72, 38)), (230, (82, 102, 58)),
         (255, (120, 138, 90))]
PLASTER = [(0, (16, 16, 18)), (60, (46, 46, 48)), (128, (92, 90, 86)), (180, (126, 122, 114)), (230, (160, 156, 144)),
           (255, (196, 192, 178))]
TIMBER = [(0, (5, 4, 3)), (60, (18, 13, 9)), (128, (40, 29, 20)), (180, (62, 47, 33)), (230, (92, 72, 52)),
          (255, (128, 104, 78))]
TILE = [(0, (8, 4, 4)), (60, (30, 14, 12)), (128, (62, 30, 24)), (180, (92, 48, 36)), (230, (126, 74, 54)),
        (255, (164, 110, 84))]
STONE = [(0, (6, 7, 8)), (60, (24, 25, 28)), (128, (52, 53, 56)), (180, (80, 80, 82)), (225, (114, 112, 110)),
         (255, (158, 154, 146))]
PLANK = [(0, (8, 6, 5)), (60, (26, 20, 15)), (128, (54, 43, 32)), (180, (82, 68, 52)), (230, (116, 100, 78)),
         (255, (156, 140, 114))]
BARN = [(0, (10, 4, 4)), (60, (34, 13, 11)), (128, (68, 28, 22)), (180, (96, 46, 34)), (230, (130, 72, 52)),
        (255, (166, 108, 82))]
STRAW = [(0, (10, 8, 3)), (60, (36, 28, 12)), (128, (78, 62, 28)), (180, (112, 92, 46)), (230, (150, 128, 72)),
         (255, (190, 170, 110))]
REED = [(0, (5, 7, 4)), (60, (18, 24, 14)), (128, (40, 50, 30)), (180, (62, 72, 44)), (230, (92, 100, 66)),
        (255, (130, 136, 96))]
WATER = [(0, (2, 4, 10)), (80, (8, 14, 28)), (128, (14, 24, 42)), (190, (26, 40, 62)), (255, (52, 70, 98))]
SAND = [(0, (8, 8, 8)), (60, (28, 27, 26)), (128, (58, 56, 52)), (180, (86, 82, 74)), (230, (118, 112, 100)),
        (255, (156, 148, 132))]
EARTH = [(0, (7, 6, 5)), (60, (24, 20, 16)), (128, (52, 43, 34)), (180, (80, 68, 54)), (230, (114, 100, 80)),
         (255, (152, 138, 112))]
APPLE = [(0, (20, 2, 2)), (128, (110, 20, 16)), (200, (170, 50, 34)), (255, (220, 110, 80))]
CLOVER = [(0, (3, 7, 4)), (70, (10, 22, 13)), (128, (22, 42, 24)), (190, (40, 64, 38)), (255, (74, 98, 64))]
CLOTH = [(0, (10, 2, 2)), (60, (40, 6, 6)), (128, (80, 14, 12)), (190, (118, 30, 22)), (255, (160, 70, 50))]


def sx(k):
    return SEED + k


def rim(st, a, dx, dy, color, k, soft=0.3, gate=None):
    """Additive rim light along the edges of mask a that face (-dx, -dy)."""
    e = sub(a, offset(a, P(dx), P(dy)))
    if gate is not None:
        e = mul(e, gate)
    st.img = add_light(st.img, blur(e, P(soft)), color, k)


def moon_rim(st, a, k, soft=0.3, gate=None):
    """The moon's rim on the upper right edges of a."""
    rim(st, a, -0.7, 0.55, MOONL, k, soft=soft, gate=gate)


# ---------------------------------------------------------------- Hillsbrad: far

KEEP_X = 142                    # Durnholde's keep (far texels; floor 1's window, between slots 67 and 200)
KEEP_Y = 72                     # the hilltop the castle stands on
MOON = (300, 27, 6.5)           # x, y, r
SNOW_Y = 47                     # the snowline
SEA_C, SEA_R = 640, 150         # the bay seen through the dip in the hills (centre, half width)

SKY = [(0, (6, 9, 22)), (14, (10, 15, 34)), (32, (18, 26, 52)), (50, (30, 40, 70)), (64, (44, 56, 84)),
       (78, (58, 70, 96)), (92, (52, 62, 86)), (128, (34, 42, 58))]

# The Alterac peaks (x, top, left slope, right slope); the lower ones are spurs in front.
PEAKS = [(28, 36, 0.7, 0.9), (92, 27, 0.95, 0.8), (178, 31, 0.8, 1.0), (236, 38, 0.75, 0.7), (322, 24, 1.0, 0.85),
         (402, 33, 0.8, 0.9), (478, 26, 0.95, 0.85), (552, 37, 0.7, 0.8), (618, 29, 0.9, 1.0), (700, 35, 0.8, 0.75),
         (770, 25, 1.0, 0.9), (852, 32, 0.85, 0.95), (926, 28, 0.9, 0.8), (994, 39, 0.75, 0.8),
         (60, 50, 1.1, 1.0), (134, 52, 1.0, 1.2), (276, 49, 1.2, 1.0), (360, 54, 1.0, 1.1), (440, 50, 1.1, 1.0),
         (516, 53, 1.0, 1.2), (590, 48, 1.2, 1.1), (662, 54, 1.0, 1.0), (736, 49, 1.1, 1.2), (812, 52, 1.0, 1.1),
         (890, 50, 1.2, 1.0), (960, 55, 1.0, 1.1)]


def insea(W, x):
    return 1 - smoothstep(SEA_R - 60, SEA_R, abs(wrapd(W, x, SEA_C)))


def range_maps(W, H, peaks, seed, snow_y):
    """The range seen face on, per tile at 1 texel per px: each peak a cone, a texel belonging to the lowest-topped
    cone covering it, so spurs in front show their own faces. Faces are lit on the moonward (right) flanks. Returns
    the silhouette points, the face tone, the snow cover and a nearness term (spurs lighter)."""
    rnd = random.Random(seed)
    jit = [rnd.uniform(-1.0, 1.0) for _ in range(W // 4)]
    jit2 = [rnd.uniform(-1.0, 1.0) for _ in range(W // 2)]
    jit3 = [rnd.uniform(-1.0, 1.0) for _ in range(int(W / 1.5))]

    def jt(x, arr, step):
        k = len(arr)
        u = (x / step) % k
        i = int(u)
        f = u - i
        return arr[i] + (arr[(i + 1) % k] - arr[i]) * f

    face = Image.new("L", (W, H), 128)
    snow = Image.new("L", (W, H), 0)
    near = Image.new("L", (W, H), 128)
    fp, sp, np_ = face.load(), snow.load(), near.load()
    sil = []
    for x in range(W):
        xc = x + 0.5
        cones = []
        for k, (px, top, kl, kr) in enumerate(peaks):
            d = wrapd(W, xc, px)
            y0 = top + (-d * kl if d < 0 else d * kr) + jt(xc + 37 * k, jit, 4.0) * (1.0 + abs(d) * 0.06) \
                + 0.9 * jt(xc + 11 * k, jit3, W / len(jit3))
            cones.append((y0, top, d))
        cones.sort()
        sil.append((xc, cones[0][0]))
        line = snow_y + 5.0 * jt(xc, jit2, 2.0) + 2.5 * math.sin(2 * math.pi * 131 * xc / W)
        i, best = 0, None
        for y in range(H):
            yc = y + 0.5
            while i < len(cones) and cones[i][0] <= yc:
                if best is None or cones[i][1] > best[1]:
                    best = cones[i]
                i += 1
            if best is None:
                continue
            d = best[2]
            # Ridges: a crease every few texels down each flank, so the faces break into gullies.
            fp[x, y] = int(clamp(128 + 58 * math.tanh(d / 2.0), 0, 255))
            np_[x, y] = int(clamp(128 - (best[1] - 36) * 2.4, 0, 255))
            if best[1] < snow_y - 2 and yc < line + (2.5 if d > 0 else -1.5):
                sp[x, y] = 255
    sil = [(sil[-1][0] - W, sil[-1][1])] + sil + [(sil[0][0] + W, sil[0][1])]
    return sil, face, snow, near


def blob_tree(st, m, hgt, rnd, x, base, r):
    """A round-crowned tree far off: a cluster of lumps over a stub of trunk."""
    st.rect(m, x - max(0.4, r * 0.12), base - r * 0.8, x + max(0.4, r * 0.12), base)
    for _ in range(5):
        cx = x + rnd.uniform(-0.6, 0.6) * r
        cy = base - r * 1.3 + rnd.uniform(-0.5, 0.4) * r
        rr = r * rnd.uniform(0.5, 0.8)
        st.ellipse(m, cx, cy, rr, rr * 0.9)
        if hgt is not None:
            st.ellipse(hgt, cx, cy, rr, rr * 0.9, fill=rnd.randint(90, 255))


def paint_sky(st):
    W = st.W
    st.img = vstrip_rgb(st, SKY).convert("RGBA")
    mx, my, mr = MOON
    # The moon's wide glow over the sky.
    st.img = add_light(st.img, radial(st, mx, my, 120, 60, 60), (40, 52, 80), 0.55)
    st.img = add_light(st.img, radial(st, mx, my, 34, 26, 20), (70, 84, 110), 0.35)
    # Stars: faint, fewer near the moon and the horizon.
    rnd = random.Random(sx(1))
    stars = st.m()
    for _ in range(170):
        x, y = rnd.uniform(0, W), rnd.uniform(1, 46) ** 1.0
        if abs(wrapd(W, x, mx)) < 50 and y < 50:
            continue
        r = rnd.choice((0.35, 0.35, 0.45, 0.6))
        st.ellipse(stars, x, y, r, r, fill=rnd.randint(70, 200))
    st.img = add_light(st.img, mul(stars, profile_v(st.size, P(2), P(48), lambda u: 255 * (1 - u) ** 0.7)),
                       (190, 200, 230), 0.5)
    # Thin cloud streaks, silvered on top near the moon.
    cn = st.noise(9, 10, sx(2), octaves=4, amp=1.1)
    band = profile_v(st.size, P(14), P(58), lambda u: 255 * math.sin(math.pi * u) ** 1.3)
    cm = blur(mul(cn.point(lambda v: int(clamp((v - 142) * 4, 0, 255))), band), P(1.0))
    st.img.alpha_composite(tinted(cm, (24, 32, 54), 0.6))
    edge = sub(cm, offset(cm, 0, P(1.6)))
    near_moon = radial(st, mx, my, 110, 34, 40)
    st.img = add_light(st.img, mul(blur(edge, P(0.6)), ImageChops.lighter(scale_l(near_moon, 1.4), flat(st.size, 50))),
                       (110, 126, 160), 0.4)
    # The moon: a halo, the disc with its maria, a wisp of cloud across it.
    st.img = add_light(st.img, radial(st, mx, my, 13, 13, 7), MOONL, 0.35)
    disc = st.ellipse(st.m(), mx, my, mr, mr)
    maria = st.noise(90, 16, sx(3), octaves=2, amp=1.0)
    msh = shade(st, disc, base=200, bev=mr * 0.45, bev_k=0.5, light=(-0.7, -0.5), terms=[(maria, 0.55)])
    st.img.alpha_composite(material(disc, [(0, (80, 90, 110)), (128, (166, 176, 196)), (200, (204, 212, 226)),
                                           (255, (232, 236, 244))], msh))
    veil = st.m()
    for j in range(9):
        st.ellipse(veil, mx - 20 + j * 5 + rnd.uniform(-1.5, 1.5), my + 3 + rnd.uniform(-0.6, 0.6),
                   rnd.uniform(3.5, 6), rnd.uniform(0.7, 1.2))
    st.img.alpha_composite(tinted(blur(veil, P(0.8)), (34, 44, 68), 0.55))


def paint_range(st):
    W = st.W
    sil, face, snow, near = range_maps(W, st.H, PEAKS, sx(4), SNOW_Y)
    rng = st.poly(st.m(), sil + [(W + 2, 130), (-2, 130)])
    face_t = st.tile(face.resize((W * S, st.H * S), Image.BICUBIC))
    near_t = st.tile(near.resize((W * S, st.H * S), Image.BILINEAR))
    snow_t = mul(st.tile(snow.resize((W * S, st.H * S), Image.BILINEAR)), rng)
    gul = st.noise(int(W / 3.5), 2, sx(5), octaves=2, amp=1.0)
    crag = facets(st, sx(6), 220, 24, levels=5)
    sh = shade(st, rng, base=100, bev=0, top=12, bottom=-26, y0=24, y1=84,
               terms=[(face_t, 1.0), (near_t, 0.7), (bevel(gul, P(1.0), 0.9, light=(1, 0)), 0.7),
                      (bevel(crag, P(0.7), 1.0, light=LIGHT), 0.4), st.grain(sx(7), 6)])
    put(st, rng, PEAK, sh)
    # Snow down the gullies: streaks below the snowline where the gully noise is high.
    streak = mul(mul(gul.point(lambda v: int(clamp((v - 132) * 6, 0, 255))),
                     profile_v(st.size, P(SNOW_Y - 2), P(SNOW_Y + 10), lambda u: 255 * (1 - u))), rng)
    snow_t = ImageChops.lighter(snow_t, mul(streak, invert_l(near_t.point(lambda v: 255 if v > 150 else 0))))
    ssh = shade(st, snow_t, base=126, bev=0, top=16, bottom=-16, y0=20, y1=SNOW_Y + 8,
                terms=[(face_t, 1.4), (bevel(gul, P(1.0), 0.9, light=(1, 0)), 0.7), st.grain(sx(8), 8)])
    st.img.alpha_composite(material(blur(snow_t, P(0.4)), SNOW, ssh))
    lit = mul(snow_t, face_t.point(lambda v: int(clamp((v - 128) * 4, 0, 255))))
    st.img = add_light(st.img, blur(lit, P(0.5)), MOONL, 0.18)
    rim(st, rng, -0.8, 0.6, MOONL, 0.3)
    # Haze down the range's foot.
    st.img.alpha_composite(tinted(mul(rng, profile_v(st.size, P(44), P(80), lambda u: 255 * u)), (44, 56, 84), 0.45))


def paint_foothills(st):
    """Dark pine-clad foothills along the foot of the range, and the far shore of the bay."""
    W = st.W
    FA = [(3.0, 2, 0.9), (2.0, 5, 2.1), (1.0, 13, 0.3)]

    def ya(x):
        return 64 + wave(W, x, FA) + 10 * insea(W, x)

    hm = st.poly(st.m(), curve(W, ya) + [(W + 8, 130), (-8, 130)])
    knolls = blur(st.noise(30, 3, sx(10), octaves=3, amp=1.0), P(1.5))
    sh = shade(st, hm, base=100, bev=2.0, bev_k=0.3, light=LIGHT, top=8, bottom=-30, y0=60, y1=96,
               terms=[(bevel(knolls, P(3.0), 1.6, light=LIGHT), 0.8), st.grain(sx(11), 8)])
    put(st, hm, HILL, sh)
    pm = st.m()
    rr = random.Random(sx(12))
    x = rr.uniform(0, 6)
    while x < W:
        if 3 < x < W - 3:
            h = rr.uniform(4, 8)
            pine(st, pm, None, rr, x, ya(x) + rr.uniform(1.5, 6), h, h * 0.32)
        x += rr.uniform(1.6, 4.5)
    put(st, pm, PINE, shade(st, pm, base=104, bev=0.6, bev_k=1.0, light=LIGHT, terms=[st.grain(sx(13), 12)]))
    moon_rim(st, pm, 0.16)
    moon_rim(st, hm, 0.12, soft=0.5)
    st.img.alpha_composite(tinted(ImageChops.lighter(hm, pm), (40, 52, 80), 0.42))
    return ya


def paint_sea(st):
    """The bay in the dip between the hills: dark water under the moon, a pale glint road, Southshore's far
    lights along the opposite shore."""
    W = st.W
    y0 = 84

    def top(x):
        return y0 + 22 * smoothstep(SEA_R - 50, SEA_R + 10, abs(wrapd(W, x, SEA_C)))

    sea = st.poly(st.m(), curve(W, top, x0=SEA_C - SEA_R - 30, x1=SEA_C + SEA_R + 30)
                  + [(SEA_C + SEA_R + 30, 130), (SEA_C - SEA_R - 30, 130)])
    sw = st.noise(6, 30, sx(14), octaves=2, amp=0.8)
    put(st, sea, WATER, shade(st, sea, base=136, bev=0, top=10, bottom=-24, y0=y0, y1=104, terms=[(sw, 0.4)]))
    glint = st.m()
    rnd = random.Random(sx(15))
    for _ in range(140):
        yy = y0 + 1 + rnd.random() ** 1.5 * 18
        xx = rnd.uniform(SEA_C - SEA_R, SEA_C + SEA_R)
        st.line(glint, [(xx, yy), (xx + rnd.uniform(2, 9) * (1 + (yy - y0) / 12), yy)], 0.35, fill=rnd.randint(80, 255))
    st.img = add_light(st.img, mul(blur(glint, P(0.3)), sea), (110, 126, 160), 0.35)
    shore = st.line(st.m(), curve(W, top, x0=SEA_C - SEA_R - 30, x1=SEA_C + SEA_R + 30), 0.8)
    st.img = add_light(st.img, blur(shore, P(0.4)), (70, 84, 110), 0.4)
    lights = st.m()
    for k, x in enumerate((560, 571, 578, 592, 606, 611, 628, 690, 702)):
        st.rect(lights, x, y0 - 1.6 - (k % 3) * 0.6, x + 0.9, y0 - 0.8 - (k % 3) * 0.6)
    st.img = add_light(st.img, lights, WARM, 0.6)
    st.img = add_light(st.img, blur(lights, P(1.4)), TORCH, 0.4)
    # Their reflections, drawn down into the water.
    refl = st.m()
    for x in (560, 578, 606, 628, 702):
        st.rect(refl, x + 0.1, y0 + 0.6, x + 0.8, y0 + 5)
    st.img = add_light(st.img, blur(refl, P(0.5)), TORCH, 0.25)


def paint_durnholde(st):
    """Durnholde Keep: a grassy crag; on it a crenellated curtain wall with gaps in its merlons and a breach over a
    rubble slide, the square keep broken off in steps (one corner still standing), a round tower with a holed
    conical roof, the other fallen to a stump, a gatehouse lit from inside, torches and lit windows. Lit from the
    moon on the right, hazed into the night."""
    x, gy = KEEP_X, KEEP_Y
    rnd = random.Random(sx(20))
    # The crag: grassy slopes, rock breaking through, steepest under the walls.
    ctrl = [(x - 140, 104), (x - 112, 98), (x - 86, 90), (x - 66, 82), (x - 54, gy + 3), (x - 30, gy + 1),
            (x + 30, gy + 1), (x + 56, gy + 3), (x + 70, 81), (x + 92, 88), (x + 118, 96), (x + 150, 104)]
    pts = jagged(rnd, ctrl, rounds=4, amp=1.6)
    crag = st.poly(st.m(), pts + [(x + 150, 112), (x - 140, 112)])
    rk_h, rk_t = st.m(), st.m(128)
    for outline in ([(x - 60, gy + 14), (x - 52, gy + 3), (x - 30, gy + 2), (x - 26, gy + 12), (x - 44, gy + 20)],
                    [(x + 26, gy + 10), (x + 34, gy + 2), (x + 56, gy + 3), (x + 66, gy + 14), (x + 44, gy + 18)],
                    [(x - 92, 96), (x - 80, 88), (x - 66, 90), (x - 72, 98)]):
        chunks(st, outline, rnd, 70, 0.8, 2.2, rk_h, rk_t, 0.6)
    rkm = rk_h.point(lambda v: 255 if v else 0)
    turf = st.noise(70, 8, sx(21), octaves=3, amp=1.0)
    sh = shade(st, crag, base=104, bev=2.4, bev_k=0.5, light=LIGHT, top=10, bottom=-30, y0=gy, y1=104,
               terms=[(turf, 0.6), (bevel(blur(turf, P(1)), P(1.2), 1.2, light=LIGHT), 0.6), st.grain(sx(22), 8)])
    put(st, crag, HILL, sh)
    put(st, rkm, CRAG, shade(st, rkm, base=118, bev=0, light=LIGHT,
                             terms=[(bevel(rk_h, P(0.6), 1.4, light=LIGHT), 1.0), (rk_t, 0.4)]))

    walls, roofs, dark, win, rub, ivy = (st.m() for _ in range(6))
    # The curtain wall with its merlons; some are gone.
    st.rect(walls, x - 50, gy - 14, x + 52, gy + 3)
    for k in range(26):
        cx = x - 49.5 + k * 4
        if k in (5, 6, 14, 20, 21, 22):
            continue
        st.rect(walls, cx, gy - 16.6, cx + 2.2, gy - 13.6)
    # The breach: a notch bitten out of the wall right of the keep, its stones slid down the crag.
    st.poly(walls, [(x + 21, gy - 18), (x + 39, gy - 18), (x + 35, gy - 9), (x + 32, gy - 4.5), (x + 29, gy - 6),
                    (x + 26.5, gy - 10), (x + 24, gy - 13)], fill=0)
    for _ in range(46):
        u = rnd.random()
        bx = x + 24 + u * 34 + rnd.uniform(-3, 3)
        by = gy - 3 + u * 13 + rnd.uniform(-1.5, 2.5) - 4 * math.sin(math.pi * clamp(u * 1.6))
        r = rnd.uniform(0.6, 1.5) * (1.2 - 0.5 * u)
        st.poly(rub, rot([(bx - r * 1.3, by + r * 0.7), (bx - r, by - r * 0.6), (bx + r * 1.1, by - r * 0.8),
                          (bx + r * 1.3, by + r * 0.6)], bx, by, rnd.uniform(-0.6, 0.6)))
    # The keep: one corner turret still crenellated, the rest broken down in steps toward the right.
    st.poly(walls, [(x - 13, gy - 12), (x - 13, gy - 48), (x - 13.6, gy - 48), (x - 13.6, gy - 51.5),
                    (x - 11.4, gy - 51.5), (x - 11.4, gy - 49), (x - 9.2, gy - 49), (x - 9.2, gy - 51.5),
                    (x - 7.0, gy - 51.5), (x - 7.0, gy - 47.5), (x - 4.5, gy - 44), (x - 2.5, gy - 45.5),
                    (x + 0.5, gy - 40), (x + 2.5, gy - 41.5), (x + 5.5, gy - 36), (x + 7.5, gy - 37.5),
                    (x + 10, gy - 32), (x + 13, gy - 31), (x + 13, gy - 12)])
    st.rect(walls, x - 14.2, gy - 47.8, x - 6.2, gy - 46.4)                          # the corbel band
    # Left round tower, crenellated, its conical roof holed through to the rafters.
    st.rect(walls, x - 47, gy - 34, x - 34, gy - 12)
    st.rect(walls, x - 48.4, gy - 36, x - 32.6, gy - 33)
    st.poly(roofs, [(x - 49.4, gy - 35), (x - 40.5, gy - 52), (x - 31.6, gy - 35)])
    st.poly(roofs, [(x - 38.2, gy - 45), (x - 35.4, gy - 39.5), (x - 36.6, gy - 37), (x - 39.4, gy - 41)], fill=0)
    for (a, b) in (((x - 38.4, gy - 44.2), (x - 35.8, gy - 37.5)), ((x - 37.5, gy - 46), (x - 37.6, gy - 37.4))):
        st.line(dark, [a, b], 0.45)
    # Right tower: a stump, its top torn off at a slant.
    st.poly(walls, [(x + 36, gy - 12), (x + 36, gy - 31), (x + 38, gy - 34), (x + 40, gy - 30), (x + 42.5, gy - 32),
                    (x + 45, gy - 25), (x + 48, gy - 21), (x + 48, gy - 12)])
    # Gatehouse on the left of the keep.
    st.rect(walls, x - 30, gy - 25, x - 17, gy - 12)
    for k in range(4):
        st.rect(walls, x - 30 + k * 3.7, gy - 27.4, x - 28 + k * 3.7, gy - 24.6)
    gate = st.m()
    st.rect(gate, x - 26, gy - 18, x - 21, gy + 3)
    st.ellipse(gate, x - 23.5, gy - 18, 2.5, 2.5)
    # Windows: arched slits, a few lit by the Syndicate inside.
    for (wx, wy, on) in ((x - 9, gy - 40, True), (x + 5, gy - 24, True), (x - 41, gy - 27, True),
                         (x - 1.5, gy - 33, False), (x - 9, gy - 24, False), (x + 42, gy - 22, False),
                         (x - 23.5, gy - 22, False)):
        m = win if on else dark
        st.rect(m, wx - 0.75, wy, wx + 0.75, wy + 3.2)
        st.ellipse(m, wx, wy, 0.75, 0.75)
    for k in range(8):                                                              # arrow loops along the wall
        lx = x + (-46 + k * 13 if k < 3 else 16 + (k - 3) * 7)
        if x + 20 < lx < x + 40 or x - 31 < lx < x - 13:
            continue
        st.rect(dark, lx - 0.35, gy - 9, lx + 0.35, gy - 6)

    stone = ImageChops.lighter(walls, rub)
    blocks = st.noise(280, 40, sx(24), octaves=1, amp=0.5)
    stains = st.noise(60, 6, sx(25), octaves=2, amp=1.0)
    cyl = hprof(st, [(x - 47, x - 34, lambda u: 128 + 30 * u - 36 * (1 - smoothstep(0.0, 0.5, u))),
                     (x + 36, x + 48, lambda u: 128 + 26 * u - 34 * (1 - smoothstep(0.0, 0.5, u)))])
    keepface = hprof(st, [(x - 13, x + 13, lambda u: 128 - 14 + 22 * u)])
    sh = shade(st, walls, base=110, bev=1.0, bev_k=1.2, light=LIGHT, top=14, bottom=-18, y0=gy - 50, y1=gy + 2,
               terms=[(blocks, 0.5), (stains, 0.35), (cyl, 0.8), (keepface, 0.7), st.grain(sx(26), 8)])
    put(st, walls, CASTLE, sh, outline=0.4, outline_col=(5, 6, 9), outline_a=0.6)
    put(st, rub, CASTLE, shade(st, rub, base=104, bev=0.8, bev_k=1.2, light=LIGHT, terms=[(blocks, 0.6)]),
        shadow=(-0.5, 0.6, 0.8, 0.6))
    put(st, roofs, SLATE, shade(st, roofs, base=118, bev=1.2, bev_k=1.4, top=12, bottom=-12, y0=gy - 52, y1=gy - 34,
                                light=LIGHT), outline=0.4, outline_col=(4, 5, 8), outline_a=0.6)
    # Courses: faint horizontal joints across the walls.
    lines = st.m()
    for k in range(26):
        yy = gy - 50 + k * 2.4
        st.line(lines, [(x - 52, yy), (x + 52, yy)], 0.3)
    st.img.alpha_composite(tinted(mul(lines, walls), (10, 11, 15), 0.35))
    # Ivy and grass on the broken tops, dark gates, slits and the roof's hole.
    top_edge = sub(walls, offset(walls, 0, P(2.5)))
    ivy = mul(blur(ImageChops.lighter(top_edge, mul(walls, profile_v(st.size, P(gy - 4), P(gy + 3),
                                                                        lambda u: 255 * u))), P(0.8)),
              st.noise(160, 30, sx(27), 2, 1.0).point(lambda v: int(clamp((v - 128) * 5, 0, 255))))
    st.img.alpha_composite(tinted(ivy, (22, 36, 22), 0.75))
    st.img.alpha_composite(tinted(gate, (5, 5, 7), 0.92))
    st.img.alpha_composite(tinted(dark, (5, 5, 8), 0.88))
    allm = ImageChops.lighter(stone, roofs)
    moon_rim(st, allm, 0.42, soft=0.25)
    moon_rim(st, crag, 0.16, soft=0.5)
    st.img.alpha_composite(tinted(ImageChops.lighter(allm, crag), (36, 46, 72), 0.18))
    # A tattered Syndicate banner on the wall by the breach.
    ban = st.poly(st.m(), [(x + 16, gy - 13), (x + 20, gy - 13), (x + 20.2, gy - 5), (x + 18.2, gy - 6.6),
                           (x + 16.2, gy - 4.6)])
    put(st, ban, CLOTH, shade(st, ban, base=110, bev=0.5, bev_k=1.0, light=LIGHT))
    # Light: the gate lit from within, the windows, two torches with their pools on the stone.
    glow = mul(gate, profile_v(st.size, P(gy - 20), P(gy + 3), lambda u: 255 * (0.05 + 0.6 * u ** 1.5)))
    st.img = add_light(st.img, glow, TORCH, 0.4)
    port = st.m()
    for k in range(4):
        st.line(port, [(x - 25.2 + k * 1.4, gy - 19), (x - 25.2 + k * 1.4, gy + 3)], 0.3)
    st.img.alpha_composite(tinted(mul(port, gate), (4, 3, 2), 0.9))
    st.img = add_light(st.img, win, WARM, 0.8)
    st.img = add_light(st.img, blur(win, P(1.8)), TORCH, 0.45)
    for (tx, ty) in ((x - 28, gy - 30), (x + 15, gy - 19), (x - 50.5, gy - 16)):
        fl = st.ellipse(st.m(), tx, ty, 0.6, 1.1)
        st.img = add_light(st.img, fl, (255, 220, 150), 0.9)
        st.img = add_light(st.img, mul(radial(st, tx, ty + 3, 7, 7, 4), stone), TORCH, 0.35)
        st.img = add_light(st.img, radial(st, tx, ty, 3, 3, 2), TORCH, 0.3)
    return crag


def paint_fields(st, fn, base, seed, haze, trees_k, farm=None):
    """A row of rolling hills under fields and hedgerows, with clumps of round trees."""
    W = st.W
    hm = st.poly(st.m(), curve(W, fn) + [(W + 8, 130), (-8, 130)])
    patches = facets(st, sx(seed), 26, 5, levels=5)
    knolls = blur(st.noise(24, 3, sx(seed + 1), octaves=3, amp=1.0), P(1.5))
    sh = shade(st, hm, base=base, bev=2.0, bev_k=0.4, light=LIGHT, top=10, bottom=-30, y0=74, y1=108,
               terms=[(patches, 0.5), (bevel(knolls, P(3.0), 1.6, light=LIGHT), 0.8),
                      (st.noise(120, 10, sx(seed + 2), 2, 0.8), 0.35), st.grain(sx(seed + 3), 8)])
    put(st, hm, HILL, sh, shadow=(0, -1, 2, 0.4))
    # Ploughed plots and hay meadows: some patches tilled in furrows along the slope, some paler.
    rnd = random.Random(sx(seed + 4))
    plots = facets(st, sx(seed + 7), 18, 4, levels=6)
    tilled = mul(plots.point(lambda v: 255 if v > 165 else 0), hm)
    hay = mul(plots.point(lambda v: 255 if 100 < v < 125 else 0), hm)
    furrows = st.m()
    for k in range(30):
        dy = 2 + k * 1.1
        st.line(furrows, [(x, fn(x) + dy + wave(W, x, [(0.8, 5, k * 0.2)])) for x in range(-8, W + 9, 4)], 0.35)
    tsh = shade(st, tilled, base=104, bev=0, top=8, bottom=-24, y0=74, y1=108,
                terms=[(furrows, 0.25), st.grain(sx(seed + 8), 10)])
    st.img.alpha_composite(material(blur(tilled, P(0.4)), EARTH, tsh))
    st.img.alpha_composite(tinted(mul(furrows, tilled), (8, 7, 6), 0.4))
    st.img.alpha_composite(tinted(blur(hay, P(0.4)), (76, 82, 46), 0.22))
    # Hedgerows along the plots' edges and down the slopes: rows of small bushes.
    rows = []
    for dy in (6, 15):
        rows.append([(x, fn(x) + dy + wave(W, x, [(1.4, 7, dy), (0.7, 17, dy * 0.3)])) for x in range(-8, W + 9, 2)])
    x = rnd.uniform(0, 30)
    while x < W:
        if 6 < x < W - 6:
            y0, dx, n = fn(x) + rnd.uniform(1, 6), rnd.uniform(-10, 10), rnd.randint(4, 8)
            rows.append([(x + dx * k / 10, y0 + 1.8 * k) for k in range(n)])
        x += rnd.uniform(50, 120)
    hedge, hh = st.m(), st.m()
    for pts in rows:
        for (px, py) in pts:
            if rnd.random() < 0.08:
                continue
            r = rnd.uniform(0.6, 1.1)
            st.ellipse(hedge, px + rnd.uniform(-0.5, 0.5), py - r * 0.4, r * 1.2, r)
            st.ellipse(hh, px, py - r * 0.4, r * 1.2, r, fill=rnd.randint(80, 255))
    hedge = mul(hedge, hm)
    st.img.alpha_composite(tinted(scale_l(blur(offset(hedge, P(-0.6), P(0.6)), P(0.6)), 0.7), (2, 4, 4)))
    put(st, hedge, TREES, shade(st, hedge, base=112, bev=0.4, bev_k=1.0, light=LIGHT,
                                terms=[(bevel(blur(hh, P(0.3)), P(0.5), 1.2, light=LIGHT), 0.6),
                                       st.grain(sx(seed + 5), 14)]))
    # Clumps of round trees.
    tm, th = st.m(), st.m()
    x = rnd.uniform(0, 20)
    while x < W:
        if insea(W, x) < 0.1 and abs(wrapd(W, x, KEEP_X)) > 70:
            n = rnd.choice((1, 2, 3, 5))
            for _ in range(n):
                px = x + rnd.uniform(-3, 3) * math.sqrt(n)
                if 4 < px < W - 4:
                    blob_tree(st, tm, th, rnd, px, fn(px) + rnd.uniform(2, 8), rnd.uniform(2.0, 3.4) * trees_k)
        x += rnd.uniform(16, 40)
    put(st, tm, TREES, shade(st, tm, base=110, bev=0.8, bev_k=1.0, light=LIGHT,
                             terms=[(bevel(blur(th, P(0.3)), P(0.6), 1.2, light=LIGHT), 0.8),
                                    st.grain(sx(seed + 6), 12)]),
        shadow=(-0.8, 0.6, 1.0, 0.5))
    moon_rim(st, tm, 0.18)
    moon_rim(st, hm, 0.1, soft=0.6)
    if farm:
        farm(st)
    st.img.alpha_composite(tinted(ImageChops.lighter(hm, tm), (36, 46, 72), haze))


def farmstead(st):
    """A far farmhouse and barn on the near hills, one window lit."""
    x, base = 884, 97
    m, roof, win = st.m(), st.m(), st.m()
    st.rect(m, x, base - 6, x + 11, base)
    st.poly(roof, [(x - 1, base - 6), (x + 5.5, base - 11), (x + 12, base - 6)])
    st.rect(m, x + 14, base - 7, x + 24, base)
    st.poly(roof, [(x + 13, base - 7), (x + 15, base - 11), (x + 23, base - 11), (x + 25, base - 7)])
    st.rect(m, x + 8, base - 13, x + 9.4, base - 9)
    st.rect(win, x + 3, base - 4.2, x + 4.4, base - 2.6)
    put(st, m, PLASTER, shade(st, m, base=86, bev=0.5, bev_k=1.0, light=LIGHT))
    put(st, roof, TILE, shade(st, roof, base=100, bev=0.5, bev_k=1.0, light=LIGHT))
    st.img.alpha_composite(tinted(ImageChops.lighter(m, roof), (36, 46, 72), 0.3))
    moon_rim(st, ImageChops.lighter(m, roof), 0.3)
    st.img = add_light(st.img, win, WARM, 0.8)
    st.img = add_light(st.img, blur(win, P(1.6)), TORCH, 0.4)


def far():
    st = Strip(1024, 128)
    W = st.W
    paint_sky(st)
    paint_range(st)
    ya = paint_foothills(st)
    paint_sea(st)
    st.img.alpha_composite(tinted(wisps(st, sx(30), 66, 86, cells=6, k=2.4, cut=120), (52, 64, 92), 0.3))
    paint_durnholde(st)

    HB = [(2.6, 2, 2.4), (1.6, 5, 0.6), (0.7, 12, 1.7)]
    HC = [(2.2, 3, 1.0), (1.2, 7, 2.6), (0.5, 16, 0.4)]

    def yb(x):
        d = abs(wrapd(W, x, KEEP_X))
        return 86 + wave(W, x, HB) + 26 * insea(W, x) + 8 * (1 - smoothstep(60, 120, d))

    def yc(x):
        d = abs(wrapd(W, x, KEEP_X))
        return 97 + wave(W, x, HC) + 16 * insea(W, x) + 4 * (1 - smoothstep(80, 140, d))

    paint_fields(st, yb, 104, 40, 0.26, 1.0)
    st.img.alpha_composite(tinted(wisps(st, sx(31), 86, 100, cells=7, k=2.2, cut=118), (52, 64, 92), 0.24))
    paint_fields(st, yc, 92, 50, 0.12, 1.3, farm=farmstead)
    # A soft night shade over the top of the sky.
    st.img.alpha_composite(tinted(profile_v(st.size, 0, P(24), lambda u: 255 * (1 - u) ** 1.5), (4, 6, 14), 0.4))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Hillsbrad: mid

GROUND_Y = 104
BASE = GROUND_Y + 4
WATER_X0, WATER_X1 = 548, 796   # the shore: the bay's edge on the strip
WATER_Y = 101.5                 # its surface
DOCK_X0, DOCK_X1 = 566, 700
LAMP_X = 392                    # the street lamp by the houses
DOCK_LAMP_X = 694
DRIFT = [(0, (6, 6, 5)), (60, (22, 20, 17)), (128, (46, 42, 36)), (180, (72, 66, 56)), (230, (104, 98, 86)),
         (255, (140, 134, 120))]
FISH = [(0, (10, 14, 16)), (128, (52, 66, 70)), (255, (120, 140, 140))]
GLASS = [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 206, 120)), (255, (255, 238, 196))]
PANE = [(0, (110, 50, 14)), (128, (210, 130, 50)), (200, (250, 190, 100)), (255, (255, 226, 160))]


def apple_tree(st, trunk, crown, ch, rnd, x, base, h, r):
    """A squat orchard apple: a short forked trunk under a round lumpy crown. Returns spots for its apples."""
    fork = base - h * 0.42
    st.poly(trunk, [(x - 2.0, base + 0.5), (x + 2.0, base + 0.5), (x + 1.2, base - 3), (x + 1.0, fork),
                    (x - 1.1, fork), (x - 1.3, base - 3)])
    st.line(trunk, [(x, fork + 1), (x - r * 0.45, base - h * 0.72)], 1.3)
    st.line(trunk, [(x, fork + 1), (x + r * 0.55, base - h * 0.78)], 1.2)
    st.line(trunk, [(x + 0.4, fork), (x + r * 0.1, base - h * 0.9)], 1.0)
    cy = base - h * 0.74
    for _ in range(18):
        cx_ = x + rnd.uniform(-0.85, 0.85) * r
        cyy = cy + rnd.uniform(-0.55, 0.45) * r * 0.8
        rr = r * rnd.uniform(0.3, 0.5)
        st.ellipse(crown, cx_, cyy, rr, rr * 0.85)
        st.ellipse(ch, cx_, cyy, rr, rr * 0.85, fill=rnd.randint(70, 255))
    return [(x + rnd.uniform(-0.75, 0.75) * r, cy + rnd.uniform(-0.3, 0.55) * r * 0.8) for _ in range(9)]


def rail_fence(st, posts, rails, rnd, x0, x1, base, gap=17.0):
    """A farm fence: squared posts and two split rails, a little uneven."""
    n = max(1, int(round((x1 - x0) / gap)))
    tops = []
    for k in range(n + 1):
        x = x0 + (x1 - x0) * k / n
        h = rnd.uniform(13, 15)
        lean = rnd.uniform(-0.06, 0.06)
        st.poly(posts, rot([(x - 1.3, base - h), (x + 1.2, base - h - 0.6), (x + 1.4, base + 1), (x - 1.4, base + 1)],
                           x, base, lean))
        tops.append((x + math.sin(lean) * h, h))
    for (xa, ha), (xb, hb) in zip(tops, tops[1:]):
        for f in (0.8, 0.42):
            ya = base - ha * f + rnd.uniform(-0.6, 0.6)
            yb = base - hb * f + rnd.uniform(-0.6, 0.6)
            st.poly(rails, [(xa - 1.6, ya - 1.0), (xb + 1.6, yb - 1.0), (xb + 1.6, yb + 1.0), (xa - 1.6, ya + 1.0)])


def windows(st, hm, wins):
    """Leaded windows (x, y, w, h, lit) with a lintel, a sill and their mullions; shutters on the dark ones."""
    for (wx, wy, ww, wh, on) in wins:
        st.rect(hm["lit"] if on else hm["dark"], wx - ww / 2, wy, wx + ww / 2, wy + wh)
        st.rect(hm["sill"], wx - ww / 2 - 1.2, wy + wh, wx + ww / 2 + 1.2, wy + wh + 1.3)
        st.rect(hm["mullion"], wx - 0.4, wy, wx + 0.4, wy + wh)
        st.rect(hm["mullion"], wx - ww / 2, wy + wh * 0.45 - 0.35, wx + ww / 2, wy + wh * 0.45 + 0.35)
        st.rect(hm["timber"], wx - ww / 2 - 0.9, wy - 1.3, wx + ww / 2 + 0.9, wy)
        if not on:
            st.rect(hm["shutter"], wx - ww / 2 - 3.2, wy - 0.4, wx - ww / 2 - 0.4, wy + wh + 0.4)
            st.rect(hm["shutter"], wx + ww / 2 + 0.4, wy - 0.4, wx + ww / 2 + 3.2, wy + wh + 0.4)


def frame(st, T, x0, x1, y0, y1, bays, braces=True):
    """Half-timbering over a wall panel: posts, a mid rail, and a brace in every bay, alternating."""
    w = x1 - x0
    for k in range(bays + 1):
        px = x0 + w * k / bays
        st.rect(T, px - 0.9, y0, px + 0.9, y1)
    ym = y0 + (y1 - y0) * 0.5
    st.rect(T, x0, ym - 0.6, x1, ym + 0.6)
    if braces:
        for k in range(bays):
            ax, bx = x0 + w * k / bays, x0 + w * (k + 1) / bays
            if k % 2 == 0:
                st.line(T, [(ax + 1, y1), (bx - 1, ym)], 1.2)
            else:
                st.line(T, [(ax + 1, ym), (bx - 1, y0)], 1.2)


def house_gable(st, hm, x0, x1, base, apex, wins, door, chimney=None):
    """A Southshore house end on: a stone plinth, a plastered ground floor, a jettied upper floor, the tall gable
    with its king post and struts, broad tile-roof verges and a hood over the door."""
    cx = (x0 + x1) / 2
    eave, jetty = base - 40, base - 21
    T = hm["timber"]
    st.rect(hm["plinth"], x0 - 1, base - 4, x1 + 1, base + 1)
    st.rect(hm["plaster"], x0, jetty, x1, base - 4)
    st.rect(hm["plaster"], x0 - 2.5, eave, x1 + 2.5, jetty)
    st.poly(hm["plaster"], [(x0 - 2.5, eave + 0.5), (cx, apex + 3), (x1 + 2.5, eave + 0.5)])
    st.rect(T, x0 - 3.5, jetty - 1, x1 + 3.5, jetty + 1.8)
    st.rect(T, x0, base - 6, x1, base - 4)
    st.rect(T, x0 - 2.5, eave - 0.6, x1 + 2.5, eave + 1.2)
    frame(st, T, x0, x1, jetty + 1.8, base - 6, 4)
    frame(st, T, x0 - 2.5, x1 + 2.5, eave + 1.2, jetty - 1, 4, braces=False)
    # The gable's king post, collar and raking struts.
    st.rect(T, cx - 0.9, apex + 4, cx + 0.9, eave)
    st.line(T, [(cx, apex + 14), (x0 + 4, eave)], 1.1)
    st.line(T, [(cx, apex + 14), (x1 - 4, eave)], 1.1)
    hw = (x1 - x0 + 5) / 2 * (14 - 3) / (eave - apex - 3)
    st.rect(T, cx - hw, apex + 13.4, cx + hw, apex + 14.6)
    # The verges: thick bands of tile along the gable, overhanging.
    outer = [(x0 - 7, eave + 4), (cx, apex - 2), (x1 + 7, eave + 4)]
    inner = [(x0 - 1.5, eave + 4), (cx, apex + 3.5), (x1 + 1.5, eave + 4)]
    st.poly(hm["roof"], outer)
    st.poly(hm["roof"], inner, fill=0)
    st.line(hm["verge"], [(x0 - 1, eave + 3), (cx, apex + 3), (x1 + 1, eave + 3)], 1.1)
    st.line(hm["verge"], [(cx, apex - 1.5), (cx, apex - 5)], 0.9)
    # The door under its hood.
    dx0, dx1 = door
    st.rect(hm["dark"], dx0, base - 17, dx1, base - 4)
    st.poly(hm["roof"], [(dx0 - 3, base - 17), ((dx0 + dx1) / 2, base - 21.5), (dx1 + 3, base - 17),
                         (dx1 + 3, base - 16), (dx0 - 3, base - 16)])
    st.rect(T, dx0 - 0.8, base - 17, dx1 + 0.8, base - 16)
    if chimney:
        chx, cht = chimney
        st.rect(hm["chimney"], chx - 3, cht, chx + 3, eave)
        st.rect(hm["chimney"], chx - 3.8, cht - 1.4, chx + 3.8, cht + 1.2)
    windows(st, hm, wins)


def house_side(st, hm, x0, x1, base, ridge, gable, wins, door, chimney=None):
    """A Southshore house side on: a long tile roof over one storey and an attic, a cross gable in the middle with
    its own window and verges."""
    eave = base - 28
    T = hm["timber"]
    st.rect(hm["plinth"], x0 - 1, base - 4, x1 + 1, base + 1)
    st.rect(hm["plaster"], x0, eave, x1, base - 4)
    st.rect(T, x0, base - 6, x1, base - 4)
    st.rect(T, x0 - 1, eave - 0.6, x1 + 1, eave + 1.4)
    frame(st, T, x0, x1, eave + 1.4, base - 6, max(3, int((x1 - x0) / 11)))
    st.poly(hm["roof"], [(x0 - 6, eave + 2), (x0 + 7, ridge), (x1 - 7, ridge), (x1 + 6, eave + 2)])
    st.line(hm["verge"], [(x0 + 7, ridge + 0.4), (x1 - 7, ridge + 0.4)], 1.4)
    gx, gw = gable
    gt = ridge - 4
    st.rect(hm["front"], gx - gw / 2, eave - 10, gx + gw / 2, eave + 1)
    st.poly(hm["front"], [(gx - gw / 2, eave - 9.5), (gx, gt + 3), (gx + gw / 2, eave - 9.5)])
    st.rect(T, gx - gw / 2 - 0.4, eave - 10.6, gx + gw / 2 + 0.4, eave - 9.4)
    st.rect(T, gx - 0.8, gt + 4, gx + 0.8, eave - 10)
    st.rect(T, gx - gw / 2, eave - 10, gx - gw / 2 + 1.4, eave + 1)
    st.rect(T, gx + gw / 2 - 1.4, eave - 10, gx + gw / 2, eave + 1)
    outer = [(gx - gw / 2 - 5, eave - 7), (gx, gt - 2), (gx + gw / 2 + 5, eave - 7)]
    inner = [(gx - gw / 2 + 0.6, eave - 7), (gx, gt + 3.2), (gx + gw / 2 - 0.6, eave - 7)]
    st.poly(hm["roof2"], outer)
    st.poly(hm["roof2"], inner, fill=0)
    st.line(hm["verge"], [(gx, gt - 1.5), (gx, gt - 5)], 0.9)
    dx0, dx1 = door
    st.rect(hm["dark"], dx0, base - 17, dx1, base - 4)
    st.rect(T, dx0 - 1, base - 18.2, dx1 + 1, base - 17)
    if chimney:
        chx, cht = chimney
        st.rect(hm["chimney"], chx - 3, cht, chx + 3, ridge + 6)
        st.rect(hm["chimney"], chx - 3.8, cht - 1.4, chx + 3.8, cht + 1.2)
    windows(st, hm, wins)


def lantern_post(st, lm, x, base, top, arm):
    """A timber lamp post on a stone foot, an arm and a hanging lantern. Returns the lantern's centre."""
    st.poly(lm["foot"], [(x - 4, base + 1), (x + 4, base + 1), (x + 3, base - 4), (x - 3, base - 4)])
    st.rect(lm["post"], x - 1.2, top, x + 1.2, base - 4)
    lo, hi = min(x, x + arm), max(x, x + arm)
    st.rect(lm["post"], lo - 1, top, hi + 1, top + 1.8)
    st.line(lm["post"], [(x, top + 7), (x + arm * 0.55, top + 1.6)], 1.0)
    gx, gy = x + arm, top + 6.5
    st.line(lm["iron"], [(gx, top + 1.8), (gx, gy - 2.6)], 0.6)
    st.poly(lm["glass"], [(gx - 2.4, gy - 2), (gx + 2.4, gy - 2), (gx + 2.8, gy + 3.6), (gx - 2.8, gy + 3.6)])
    st.poly(lm["iron"], [(gx - 3.6, gy - 1.6), (gx, gy - 4), (gx + 3.6, gy - 1.6)])
    st.rect(lm["iron"], gx - 3.2, gy + 3.6, gx + 3.2, gy + 4.8)
    return gx, gy + 1


def haystack(st, m, h, rnd, x, base, w, ht):
    """A domed haystack with a pole through its top; h gets loose straw strokes."""
    pts = [(x - w / 2, base + 1)]
    for k in range(1, 16):
        a = math.pi * k / 16
        pts.append((x - math.cos(a) * w / 2, base - math.sin(a) ** 0.8 * ht + rnd.uniform(-0.4, 0.4)))
    st.poly(m, pts + [(x + w / 2, base + 1)])
    st.line(m, [(x, base - ht + 0.5), (x + rnd.uniform(-1, 1), base - ht - 3)], 0.9)
    for _ in range(int(w * 3)):
        a = rnd.uniform(0.15, math.pi - 0.15)
        px = x - math.cos(a) * w * 0.5 * rnd.uniform(0.3, 1.0)
        py = base - math.sin(a) ** 0.8 * ht * rnd.uniform(0.2, 1)
        st.line(h, [(px, py), (px + rnd.uniform(-1, 1), py + rnd.uniform(1.5, 3.5))], 0.35, fill=rnd.randint(60, 255))


def paint_houses(st, wood_v):
    """The two Southshore houses: plaster, timbers, tile roofs with moss, chimneys, shutters and windows."""
    W = st.W
    hm = {k: st.m() for k in ("plinth", "plaster", "front", "timber", "roof", "roof2", "verge", "chimney", "lit",
                              "dark", "sill", "mullion", "shutter")}
    house_gable(st, hm, 234, 280, BASE, 30, wins=((246, 52, 6, 7, True), (268, 52, 6, 7, False),
                                                   (257, 38, 4, 5, True), (247, 79, 6, 7, True)),
                door=(262, 271))
    house_side(st, hm, 294, 372, BASE, 54, gable=(336, 22),
               wins=((336, 70, 5, 6, True), (306, 87, 6, 7, True), (322, 87, 6, 7, False), (362, 87, 6, 7, True)),
               door=(343, 351), chimney=(306, 48))
    walls = ImageChops.lighter(ImageChops.lighter(hm["plaster"], hm["plinth"]), hm["front"])
    roofs = ImageChops.lighter(hm["roof"], hm["roof2"])
    body = ImageChops.lighter(walls, roofs)
    st.img.alpha_composite(tinted(mul(scale_l(blur(offset(body, P(-3), P(2)), P(3)), 0.7), invert_l(body)),
                                  (0, 0, 0)))
    rn = st.noise(40, 8, sx(111), octaves=2, amp=0.8)
    for m, base in ((hm["plaster"], 108), (hm["front"], 118)):
        put(st, m, PLASTER, shade(st, m, base=base, bev=1.0, bev_k=1.0, light=LIGHT, top=10, bottom=-22, y0=30,
                                  y1=BASE, terms=[(rn, 0.5), st.grain(sx(112), 10)]))
    damp = mul(hm["plaster"], profile_v(st.size, P(BASE - 16), P(BASE - 4), lambda u: 255 * u))
    st.img.alpha_composite(tinted(mul(damp, st.noise(60, 8, sx(113), 2, 1.0)), (30, 34, 26), 0.4))
    put(st, hm["plinth"], STONE, shade(st, hm["plinth"], base=106, bev=0.8, bev_k=1.3,
                                       terms=[(st.noise(200, 20, sx(114), 1, 1.0), 0.7)]))
    put(st, hm["timber"], TIMBER, shade(st, hm["timber"], base=116, bev=0.6, bev_k=1.3, light=LIGHT,
                                        terms=[(wood_v, 0.5), st.grain(sx(116), 8)]),
        outline=0.3, outline_col=(4, 3, 2), outline_a=0.5)
    put(st, hm["shutter"], TIMBER, shade(st, hm["shutter"], base=104, bev=0.5, bev_k=1.2, light=LIGHT,
                                         terms=[(wood_v, 0.6)]), outline=0.3)
    # Tile roofs: courses of tiles and their joints, a little moss, the ridge and verge boards.
    courses, joints = st.m(), st.m()
    for k in range(50):
        st.line(courses, [(-4, 20 + k * 2.2), (W + 4, 20 + k * 2.2)], 0.4)
    jr = random.Random(sx(117))
    for k in range(50):
        xx = jr.uniform(0, 3)
        while xx < W:
            st.line(joints, [(xx, 20 + k * 2.2), (xx, 21.6 + k * 2.2)], 0.3)
            xx += 3.0
    for rm, base in ((hm["roof"], 116), (hm["roof2"], 124)):
        sh = shade(st, rm, base=base, bev=1.4, bev_k=1.2, light=LIGHT, top=12, bottom=-14, y0=26, y1=90,
                   terms=[(st.noise(int(W / 2.5), 40, sx(118), octaves=1, amp=1.0), 0.35), st.grain(sx(119), 8)])
        put(st, rm, TILE, sh, outline=0.5, outline_col=(4, 2, 2), outline_a=0.8, shadow=(-1, 1.5, 1.5, 0.6))
    st.img.alpha_composite(tinted(mul(courses, roofs), (6, 3, 3), 0.55))
    st.img.alpha_composite(tinted(mul(joints, roofs), (6, 3, 3), 0.3))
    rmoss = mul(roofs, st.noise(90, 14, sx(120), 2, 1.0).point(lambda v: int(clamp((v - 140) * 5, 0, 255))))
    st.img.alpha_composite(tinted(rmoss, (30, 40, 24), 0.45))
    put(st, hm["verge"], TIMBER, shade(st, hm["verge"], base=110, bev=0.5, bev_k=1.2))
    put(st, hm["chimney"], STONE, shade(st, hm["chimney"], base=110, bev=0.9, bev_k=1.4, light=LIGHT,
                                        terms=[(st.noise(300, 50, sx(121), 1, 1.0), 0.7)]), outline=0.4)
    st.img.alpha_composite(tinted(hm["dark"], (7, 7, 9), 0.92))
    put(st, hm["sill"], TIMBER, shade(st, hm["sill"], base=130, bev=0.4, bev_k=1.0))
    return hm, walls, roofs


def paint_well_cart(st):
    """The well (a stone ring, two posts, a little tiled roof, a bucket) and a cart of sacks by the track."""
    wm = {k: st.m() for k in ("stone", "wood", "roof", "dark", "iron")}
    wx = 428
    st.rect(wm["stone"], wx - 7, BASE - 9, wx + 7, BASE + 1)
    st.ellipse(wm["stone"], wx, BASE - 9, 7, 1.6)
    st.ellipse(wm["dark"], wx, BASE - 9, 5.6, 1.0)
    st.rect(wm["wood"], wx - 6.4, BASE - 26, wx - 4.8, BASE - 9)
    st.rect(wm["wood"], wx + 4.8, BASE - 26, wx + 6.4, BASE - 9)
    st.line(wm["wood"], [(wx - 5, BASE - 20), (wx + 5, BASE - 20)], 1.4)
    st.poly(wm["roof"], [(wx - 10, BASE - 24), (wx, BASE - 32), (wx + 10, BASE - 24), (wx + 10, BASE - 22.6),
                         (wx, BASE - 30.4), (wx - 10, BASE - 22.6)])
    st.line(wm["iron"], [(wx + 1, BASE - 20), (wx + 1, BASE - 13)], 0.4)
    st.poly(wm["wood"], [(wx - 0.6, BASE - 13), (wx + 2.6, BASE - 13), (wx + 2.2, BASE - 10), (wx - 0.2, BASE - 10)])
    st.line(wm["iron"], [(wx + 6.4, BASE - 20), (wx + 8.6, BASE - 20), (wx + 8.6, BASE - 17.5)], 0.6)
    cm = {k: st.m() for k in ("box", "wheel", "spokes", "shaft")}
    cx0 = 466
    st.poly(cm["box"], [(cx0, BASE - 14), (cx0 + 26, BASE - 14), (cx0 + 25, BASE - 7), (cx0 + 1, BASE - 7)])
    st.line(cm["shaft"], [(cx0 + 25, BASE - 9), (cx0 + 42, BASE - 1)], 1.1)
    st.line(cm["shaft"], [(cx0 + 22, BASE - 9), (cx0 + 39, BASE - 0.5)], 0.9)
    st.ellipse(cm["wheel"], cx0 + 12, BASE - 5.5, 6, 6)
    st.ellipse(cm["wheel"], cx0 + 12, BASE - 5.5, 4.6, 4.6, fill=0)
    for k in range(6):
        a = k * math.pi / 6
        st.line(cm["spokes"], [(cx0 + 12 - math.cos(a) * 4.8, BASE - 5.5 - math.sin(a) * 4.8),
                               (cx0 + 12 + math.cos(a) * 4.8, BASE - 5.5 + math.sin(a) * 4.8)], 0.5)
    st.ellipse(cm["spokes"], cx0 + 12, BASE - 5.5, 1.2, 1.2)
    sacks = st.m()
    for (px, sw) in ((cx0 + 5, 5), (cx0 + 11, 6), (cx0 + 18, 5)):
        st.ellipse(sacks, px + sw / 2, BASE - 15.5, sw / 2, 3)
    put(st, wm["stone"], STONE, shade(st, wm["stone"], base=110, bev=0.9, bev_k=1.3, light=LIGHT,
                                      terms=[(st.noise(300, 30, sx(122), 1, 1.0), 0.8),
                                             (hprof(st, [(wx - 7, wx + 7, lambda u: 128 - 26 + 44 * u)]), 0.8)]),
        outline=0.4)
    st.img.alpha_composite(tinted(wm["dark"], (3, 3, 4), 0.95))
    wood = ImageChops.lighter(ImageChops.lighter(wm["wood"], cm["box"]), ImageChops.lighter(cm["shaft"], cm["spokes"]))
    wood = ImageChops.lighter(wood, cm["wheel"])
    put(st, wood, PLANK, shade(st, wood, base=112, bev=0.6, bev_k=1.3, light=LIGHT,
                               terms=[(streaks(st, sx(123), False, 2.0), 0.6)]), outline=0.4,
        outline_col=(3, 3, 3), outline_a=0.7)
    put(st, wm["roof"], TILE, shade(st, wm["roof"], base=112, bev=0.6, bev_k=1.2, light=LIGHT), outline=0.4)
    put(st, wm["iron"], IRON, shade(st, wm["iron"], base=100, bev=0.4, bev_k=1.2))
    put(st, sacks, STRAW, shade(st, sacks, base=100, bev=1.0, bev_k=1.0, light=LIGHT), outline=0.3)
    return wm["stone"]


def paint_dock(st, wood_v):
    """The dock: a plank deck on piles out over the water, mooring posts, crates and a barrel; the rowboat."""
    dk = {k: st.m() for k in ("deck", "face", "piles", "body", "frame", "gaps", "nails", "barrel", "hoops", "lid",
                              "rope")}
    st.rect(dk["deck"], DOCK_X0, WATER_Y - 3.2, DOCK_X1, WATER_Y - 1.4)
    st.rect(dk["face"], DOCK_X0, WATER_Y - 1.4, DOCK_X1, WATER_Y + 0.6)
    x = DOCK_X0 + 3
    while x < DOCK_X1:
        st.rect(dk["piles"], x - 1.1, WATER_Y + 0.6, x + 1.1, WATER_Y + 12)
        x += 11
    for px in (DOCK_X0 + 1, DOCK_X1 - 2, DOCK_X0 + 58):
        st.rect(dk["piles"], px - 1.4, WATER_Y - 9, px + 1.4, WATER_Y + 12)
        st.ellipse(dk["piles"], px, WATER_Y - 9, 1.4, 0.6)
    st.ellipse(dk["rope"], DOCK_X0 + 58, WATER_Y - 5.5, 2.2, 1.0)
    crate(st, dk, DOCK_X0 + 14, WATER_Y - 3, 9, 8)
    crate(st, dk, DOCK_X0 + 23.5, WATER_Y - 3, 8, 7)
    crate(st, dk, DOCK_X0 + 17, WATER_Y - 11, 8, 8)
    barrel(st, dk, DOCK_X0 + 36, WATER_Y - 3, 7, 10)
    deck = ImageChops.lighter(dk["deck"], dk["face"])
    put(st, dk["piles"], PLANK, shade(st, dk["piles"], base=104, bev=0.6, bev_k=1.2, light=LIGHT,
                                      terms=[(wood_v, 0.6), profile_v(st.size, P(WATER_Y), P(WATER_Y + 10),
                                                                      lambda u: 128 - 40 * u)]), outline=0.3)
    put(st, deck, PLANK, shade(st, deck, base=118, bev=0.4, bev_k=1.0, light=LIGHT,
                               terms=[(profile_v(st.size, P(WATER_Y - 3.2), P(WATER_Y + 0.6),
                                                 lambda u: 128 + 26 - 60 * smoothstep(0.4, 0.6, u)), 1.0),
                                      (streaks(st, sx(124), False, 2.0), 0.5)]), outline=0.3,
        shadow=(0, 1.2, 1.0, 0.7))
    planks = st.m()
    x = DOCK_X0 + 2
    while x < DOCK_X1:
        st.line(planks, [(x, WATER_Y - 3.2), (x, WATER_Y - 1.4)], 0.3)
        x += 2.6
    st.img.alpha_composite(tinted(mul(planks, dk["deck"]), (6, 5, 4), 0.5))
    put(st, dk["body"], PLANK, shade(st, dk["body"], base=118, bev=0.5, bev_k=1.2, light=LIGHT,
                                     terms=[(wood_v, 0.5)]), outline=0.4, shadow=(-0.8, 0.6, 1.0, 0.6))
    put(st, dk["frame"], TIMBER, shade(st, dk["frame"], base=128, bev=0.4, bev_k=1.2, light=LIGHT), outline=0.2)
    st.img.alpha_composite(tinted(dk["gaps"], (5, 4, 3), 0.7))
    put(st, dk["barrel"], PLANK, shade(st, dk["barrel"], base=112, bev=1.2, bev_k=1.0, light=LIGHT,
                                       terms=[(wood_v, 0.5)]), outline=0.4)
    put(st, dk["hoops"], IRON, shade(st, dk["hoops"], base=100, bev=0.4, bev_k=1.2))
    put(st, dk["lid"], PLANK, shade(st, dk["lid"], base=140, bev=0.4))
    # The rowboat moored off the dock's end.
    boat, bint = st.m(), st.m()
    bx0, bx1 = 708, 744
    st.poly(boat, [(bx0, WATER_Y - 3.5), (bx0 + 4, WATER_Y - 2.6), (bx1 - 4, WATER_Y - 2.6), (bx1, WATER_Y - 4.5),
                   (bx1 - 3, WATER_Y + 1.6), (bx0 + 5, WATER_Y + 1.6)])
    st.poly(bint, [(bx0 + 3, WATER_Y - 2.8), (bx1 - 3, WATER_Y - 2.8), (bx1 - 5, WATER_Y - 1.8),
                   (bx0 + 5, WATER_Y - 1.8)])
    st.line(boat, [(bx0 + 20, WATER_Y - 2.6), (bx0 + 30, WATER_Y - 8)], 0.8)
    st.line(dk["rope"], [(DOCK_X1 - 2, WATER_Y - 6), (bx0 + 1, WATER_Y - 3.2)], 0.35)
    put(st, dk["rope"], STRAW, shade(st, dk["rope"], base=96, bev=0.4))
    put(st, boat, PLANK, shade(st, boat, base=110, bev=0.6, bev_k=1.2, light=LIGHT,
                               terms=[(streaks(st, sx(125), False, 2.5), 0.6)]), outline=0.4)
    st.img.alpha_composite(tinted(bint, (8, 6, 5), 0.85))
    return ImageChops.lighter(dk["piles"], boat)


def paint_murloc_hut(st):
    """The Torn Fin murlocs' hut on the shore: a dome of bundled reeds, a dark round door, a rack of drying fish."""
    mm = {k: st.m() for k in ("dome", "tips", "door", "rack", "fish")}
    hx, hw, hh = 820, 14, 21
    pts = [(hx - hw, BASE + 1)]
    for k in range(1, 18):
        a = math.pi * k / 18
        bulge = math.sin(a) ** 0.6
        pts.append((hx - math.cos(a) * hw * (1.05 - 0.1 * math.sin(a)), BASE - bulge * hh * (0.85 + 0.15 * bulge)))
    pts.insert(9, (hx, BASE - hh - 7))
    st.poly(mm["dome"], pts + [(hx + hw, BASE + 1)])
    bundles = st.m()
    for k in range(-4, 5):
        bx = hx + k * hw / 4.6
        st.line(bundles, [(bx, BASE + 1), (hx + k * 0.6, BASE - hh - 4)], 0.5)
    mr = random.Random(sx(126))
    for _ in range(26):
        a = mr.uniform(0.25, math.pi - 0.25)
        px, py = hx - math.cos(a) * hw * 0.92, BASE - math.sin(a) ** 0.75 * hh * 0.92
        ln = mr.uniform(2, 5)
        st.line(mm["tips"], [(px, py), (px - math.cos(a) * ln * 0.6 + mr.uniform(-1, 1), py - math.sin(a) * ln)],
                0.5)
    for k in range(5):
        st.line(mm["tips"], [(hx, BASE - hh - 5), (hx - 4 + k * 2, BASE - hh - 10 - (k % 2) * 2)], 0.5)
    st.ellipse(mm["door"], hx + 3, BASE - 4, 4, 5.5)
    st.rect(mm["door"], hx - 1, BASE - 4, hx + 7, BASE + 1)
    for px in (842, 864):
        st.line(mm["rack"], [(px, BASE + 1), (px, BASE - 18)], 1.0)
        st.line(mm["rack"], [(px, BASE - 17), (px - 2, BASE - 21)], 0.6)
        st.line(mm["rack"], [(px, BASE - 17), (px + 2, BASE - 21)], 0.6)
    st.line(mm["rack"], [(840, BASE - 17.5), (866, BASE - 17.5)], 0.6)
    for k, fx in enumerate((846, 850.5, 855, 859.5)):
        L = 6 + (k % 2) * 1.5
        st.line(mm["rack"], [(fx, BASE - 17.5), (fx, BASE - 16)], 0.3)
        st.poly(mm["fish"], [(fx, BASE - 16), (fx + 1.3, BASE - 16 + L * 0.35), (fx, BASE - 16 + L),
                             (fx - 1.3, BASE - 16 + L * 0.35)])
        st.poly(mm["fish"], [(fx, BASE - 16 + L - 0.5), (fx + 1.6, BASE - 16 + L + 1.6),
                             (fx - 1.6, BASE - 16 + L + 1.6)])
    dsh = shade(st, mm["dome"], base=112, bev=3.0, bev_k=1.0, light=LIGHT,
                terms=[(streaks(st, sx(127), True, 3.0), 0.9), st.grain(sx(128), 14)])
    put(st, mm["dome"], REED, dsh, outline=0.4, outline_col=(3, 3, 2), outline_a=0.7)
    bands = st.m()
    for yy in (BASE - 6, BASE - 12):
        st.line(bands, [(hx - hw, yy), (hx + hw, yy)], 0.7)
    st.img.alpha_composite(tinted(mul(bands, mm["dome"]), (6, 8, 4), 0.7))
    st.img.alpha_composite(tinted(mul(bundles, mm["dome"]), (4, 6, 3), 0.45))
    shells = st.m()
    for k in range(7):
        a = math.pi * (0.15 + 0.7 * k / 6)
        st.ellipse(shells, hx + 3 - math.cos(a) * 5.6, BASE - 4 - math.sin(a) * 6.8, 0.7, 0.6)
    put(st, mm["tips"], REED, shade(st, mm["tips"], base=124, bev=0))
    st.img.alpha_composite(tinted(mm["door"], (4, 4, 4), 0.94))
    put(st, mm["rack"], DRIFT, shade(st, mm["rack"], base=110, bev=0.3, bev_k=1.0))
    put(st, mm["fish"], FISH, shade(st, mm["fish"], base=120, bev=0.5, bev_k=1.2, light=LIGHT), outline=0.25)
    put(st, shells, SAND, shade(st, shells, base=200, bev=0.3, bev_k=1.0, light=LIGHT))
    return mm["dome"]


def paint_farm(st, rnd, wood_v):
    """Hillsbrad Fields: a plank barn with a gambrel roof and a braced door, haystacks and a scarecrow."""
    bm = {k: st.m() for k in ("wall", "roof", "door", "brace", "loft")}
    x0, x1 = 878, 934
    cx = (x0 + x1) / 2
    st.rect(bm["wall"], x0, BASE - 26, x1, BASE + 1)
    st.poly(bm["wall"], [(x0, BASE - 25), (x0 + 7, BASE - 36), (cx, BASE - 42), (x1 - 7, BASE - 36), (x1, BASE - 25)])
    st.poly(bm["roof"], [(x0 - 5, BASE - 24), (x0 + 5.5, BASE - 37.5), (cx, BASE - 45), (x1 - 5.5, BASE - 37.5),
                         (x1 + 5, BASE - 24), (x1 + 2, BASE - 24), (x1 - 7, BASE - 35), (cx, BASE - 41),
                         (x0 + 7, BASE - 35), (x0 - 2, BASE - 24)])
    st.rect(bm["door"], cx - 10, BASE - 20, cx + 10, BASE + 1)
    for (a, b) in (((cx - 10, BASE - 20), (cx + 10, BASE + 0.5)), ((cx + 10, BASE - 20), (cx - 10, BASE + 0.5))):
        st.line(bm["brace"], [a, b], 1.3)
    st.rect(bm["brace"], cx - 11, BASE - 21.2, cx + 11, BASE - 19.8)
    st.rect(bm["brace"], cx - 0.6, BASE - 20, cx + 0.6, BASE + 1)
    st.rect(bm["loft"], cx - 3.5, BASE - 35, cx + 3.5, BASE - 28)
    boards = st.m()
    xx = x0 + 2.4
    while xx < x1:
        st.line(boards, [(xx, BASE - 42), (xx, BASE + 1)], 0.35)
        xx += 2.6
    put(st, bm["wall"], BARN, shade(st, bm["wall"], base=110, bev=1.0, bev_k=1.0, light=LIGHT, top=10, bottom=-14,
                                    y0=BASE - 42, y1=BASE, terms=[(wood_v, 0.6), st.grain(sx(129), 10)]),
        shadow=(-2, 1.5, 2.5, 0.6))
    st.img.alpha_composite(tinted(mul(boards, bm["wall"]), (8, 3, 3), 0.55))
    put(st, bm["door"], BARN, shade(st, bm["door"], base=92, bev=0.6, bev_k=1.0, terms=[(wood_v, 0.6)]))
    put(st, bm["brace"], PLANK, shade(st, bm["brace"], base=130, bev=0.4, bev_k=1.2, light=LIGHT), outline=0.3)
    st.img.alpha_composite(tinted(bm["loft"], (5, 4, 3), 0.9))
    put(st, bm["roof"], SLATE, shade(st, bm["roof"], base=126, bev=0.8, bev_k=1.2, light=LIGHT,
                                     terms=[st.grain(sx(130), 10)]), outline=0.4, outline_col=(3, 3, 5))
    hay, hayh = st.m(), st.m()
    for (x, w, ht) in ((946, 17, 15), (966, 12, 11), (128, 13, 10)):
        haystack(st, hay, hayh, rnd, x, BASE, w, ht)
    st.img.alpha_composite(tinted(scale_l(blur(offset(hay, P(-1.5), P(1)), P(1.5)), 0.6), (0, 0, 0)))
    put(st, hay, STRAW, shade(st, hay, base=108, bev=2.0, bev_k=1.0, light=LIGHT,
                              terms=[(hayh, 0.5), (streaks(st, sx(131), True, 3.0), 0.5), st.grain(sx(132), 14)]),
        outline=0.3, outline_col=(4, 3, 1), outline_a=0.6)
    sc = {k: st.m() for k in ("post", "coat", "head", "hat")}
    scx = 996
    st.rect(sc["post"], scx - 0.9, BASE - 30, scx + 0.9, BASE + 1)
    st.line(sc["post"], [(scx - 9, BASE - 22), (scx + 9, BASE - 23)], 1.1)
    st.poly(sc["coat"], [(scx - 8, BASE - 23.5), (scx + 8, BASE - 24.5), (scx + 5.5, BASE - 10), (scx + 3, BASE - 12),
                         (scx + 1, BASE - 9), (scx - 1.5, BASE - 12), (scx - 4, BASE - 9.5), (scx - 5.5, BASE - 12)])
    st.ellipse(sc["head"], scx, BASE - 28, 3, 3.4)
    st.poly(sc["hat"], [(scx - 5.5, BASE - 30), (scx + 5.5, BASE - 30.6), (scx + 1.5, BASE - 33),
                        (scx + 0.5, BASE - 38), (scx - 2.5, BASE - 33)])
    put(st, sc["post"], PLANK, shade(st, sc["post"], base=100, bev=0.4), outline=0.3)
    put(st, sc["coat"], CLOTH, shade(st, sc["coat"], base=96, bev=0.8, bev_k=1.0, light=LIGHT,
                                     terms=[st.grain(sx(133), 16)]), outline=0.3)
    put(st, sc["head"], STRAW, shade(st, sc["head"], base=110, bev=1.0, bev_k=1.0, light=LIGHT), outline=0.3)
    put(st, sc["hat"], TIMBER, shade(st, sc["hat"], base=120, bev=0.6, bev_k=1.0, light=LIGHT), outline=0.3)
    return ImageChops.lighter(bm["wall"], sc["post"]), ImageChops.lighter(bm["roof"], hay)


def mid():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(100))

    # The ground: meadow grass with a ragged top.
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.3)
    gb = tufts(st, st.m(), rnd, 520, 0, W, GROUND_Y - 1, GROUND_Y + 4, 2, 5, blades=(2, 4), width=0.5, clear=3)
    gall = ImageChops.lighter(g, gb)
    gn = st.noise(70, 4, sx(102), octaves=3, amp=0.9)
    put(st, gall, GRASS, shade(st, gall, base=108, bev=1.4, bev_k=0.9, light=LIGHT, top=18, bottom=-34,
                               y0=GROUND_Y - 4, y1=128, terms=[(gn, 0.8), st.grain(sx(103), 9)]),
        shadow=(0, -1.5, 3, 0.5))
    # A cart track of bare earth past the houses toward the shore.
    track = blur(st.poly(st.m(), [(214, GROUND_Y + 3.5), (230, GROUND_Y + 1.5), (540, GROUND_Y + 1.5),
                                  (556, GROUND_Y + 3.5), (556, GROUND_Y + 6), (214, GROUND_Y + 6)]), P(0.8))
    put(st, track, EARTH, shade(st, track, base=104, bev=0, terms=[(st.noise(140, 8, sx(104), 2, 1.0), 0.7),
                                                                     st.grain(sx(105), 12)]))

    # The shore: a strip of shingle, then the bay's water.
    beach = st.poly(st.m(), [(WATER_X0 - 18, GROUND_Y + 1), (WATER_X0 + 2, GROUND_Y - 2),
                             (WATER_X1 - 2, GROUND_Y - 2), (WATER_X1 + 18, GROUND_Y + 1), (WATER_X1 + 18, 130),
                             (WATER_X0 - 18, 130)])
    beach = blur(beach, P(1.0))
    shingle = pebbles(st, sx(106), 220, GROUND_Y - 2, GROUND_Y + 8, 0.3, 0.8)
    put(st, beach, SAND, shade(st, beach, base=104, bev=0, top=10, bottom=-20, y0=GROUND_Y - 2, y1=GROUND_Y + 8,
                               terms=[(bevel(shingle, P(0.5), 1.2, light=LIGHT), 0.6), st.grain(sx(107), 14)]))
    water = st.poly(st.m(), [(WATER_X0, GROUND_Y + 1), (WATER_X0 + 12, WATER_Y), (WATER_X1 - 12, WATER_Y),
                             (WATER_X1, GROUND_Y + 1), (WATER_X1 + 14, 113), (WATER_X0 - 14, 113)])
    water = blur(water, P(0.5))
    swell = st.noise(10, 20, sx(108), octaves=2, amp=0.8)
    put(st, water, WATER, shade(st, water, base=120, bev=0, top=14, bottom=-20, y0=WATER_Y, y1=WATER_Y + 10,
                                terms=[(swell, 0.4)]))

    # Orchard trees: trunks now, crowns later over the fence.
    trunk, crown, ch = st.m(), st.m(), st.m()
    apples = []
    for (x, h, r) in ((20, 42, 13), (54, 38, 11), (206, 40, 12), (958, 38, 11)):
        apples += apple_tree(st, trunk, crown, ch, rnd, x, BASE, h, r)
    put(st, trunk, TIMBER, shade(st, trunk, base=126, bev=0.8, bev_k=1.2, light=LIGHT,
                                 terms=[(streaks(st, sx(109), True, 2.0), 0.6), st.grain(sx(110), 10)]),
        outline=0.4, outline_col=(3, 3, 3), outline_a=0.7)

    wood_v = streaks(st, sx(115), vertical=True, density=1.6)
    hm, walls, roofs = paint_houses(st, wood_v)
    well = paint_well_cart(st)
    dock = paint_dock(st, wood_v)
    hut = paint_murloc_hut(st)
    farm_solid, farm_tops = paint_farm(st, rnd, wood_v)

    # The fence from the fields round to the orchard, across the seam, and a short one by the well.
    fm = {k: st.m() for k in ("posts", "rails")}
    rail_fence(st, fm["posts"], fm["rails"], random.Random(sx(134)), 1006, W + 222, BASE)
    rail_fence(st, fm["posts"], fm["rails"], random.Random(sx(135)), 444, 458, BASE)
    wood_h = streaks(st, sx(136), vertical=False, density=1.6)
    put(st, fm["rails"], PLANK, shade(st, fm["rails"], base=110, bev=0.7, bev_k=1.3, light=LIGHT,
                                      terms=[(wood_h, 0.8), st.grain(sx(137), 8)]), outline=0.5,
        outline_col=(3, 3, 3), outline_a=0.7)
    put(st, fm["posts"], PLANK, shade(st, fm["posts"], base=104, bev=0.8, bev_k=1.4, light=LIGHT,
                                      terms=[(wood_v, 0.8), st.grain(sx(138), 8)]), outline=0.5,
        outline_col=(3, 3, 3), outline_a=0.7)

    # The orchard crowns over the fence, apples in them.
    nt = st.noise(300, 50, sx(139), octaves=2, amp=1.0)
    csh = shade(st, crown, base=112, bev=2.4, bev_k=0.9, light=LIGHT, top=10, bottom=-16, y0=60, y1=104,
                terms=[(bevel(blur(ch, P(0.6)), P(1.0), 1.5, light=LIGHT), 0.9),
                       (bevel(nt, P(0.5), 1.2, light=LIGHT), 0.6), (nt, 0.4), st.grain(sx(140), 10)])
    put(st, crown, TREES, csh, outline=0.5, outline_col=(2, 4, 3), outline_a=0.7, shadow=(-2, 2.5, 3, 0.5))
    am = st.m()
    for (ax, ay) in apples:
        st.ellipse(am, ax, ay, 0.9, 0.9)
    am = mul(am, crown)
    put(st, am, APPLE, shade(st, am, base=120, bev=0.5, bev_k=1.2, light=LIGHT))

    # Lamp posts: one by the houses, the dock's at its end.
    lm = {k: st.m() for k in ("foot", "post", "iron", "glass")}
    lights = [lantern_post(st, lm, LAMP_X, BASE, 52, -8), lantern_post(st, lm, DOCK_LAMP_X, WATER_Y - 2.5, 74, -7)]
    put(st, lm["foot"], STONE, shade(st, lm["foot"], base=110, bev=0.9, bev_k=1.4), outline=0.4)
    put(st, lm["post"], TIMBER, shade(st, lm["post"], base=118, bev=0.6, bev_k=1.3, light=LIGHT,
                                      terms=[(wood_v, 0.6)]), outline=0.4)
    put(st, lm["iron"], IRON, shade(st, lm["iron"], base=96, bev=0.5, bev_k=1.4), outline=0.3)

    # Grass along the strip's top, in front of the props' feet; reeds on the shore.
    fr = st.m()
    tufts(st, fr, rnd, 260, 0, WATER_X0 - 12, GROUND_Y + 1, GROUND_Y + 5, 2.5, 6, blades=(3, 5), width=0.55, clear=3)
    tufts(st, fr, rnd, 120, WATER_X1 + 12, W, GROUND_Y + 1, GROUND_Y + 5, 2.5, 6, blades=(3, 5), width=0.55, clear=3)
    reeds = tufts(st, st.m(), rnd, 50, WATER_X0 - 6, WATER_X0 + 14, GROUND_Y - 1, GROUND_Y + 3, 6, 11,
                  blades=(3, 6), width=0.5, lean=0.25)
    reeds = tufts(st, reeds, rnd, 50, WATER_X1 - 16, WATER_X1 + 6, GROUND_Y - 1, GROUND_Y + 3, 6, 11,
                  blades=(3, 6), width=0.5, lean=0.25)
    put(st, fr, GRASS, shade(st, fr, base=114, bev=0, terms=[(gn, 0.6), st.grain(sx(141), 16)]))
    put(st, reeds, REED, shade(st, reeds, base=104, bev=0, terms=[st.grain(sx(142), 16)]))

    # Contact shadows.
    solid = st.m()
    for m in (fm["posts"], lm["foot"], hm["plinth"], trunk, well, farm_solid, hut):
        solid = ImageChops.lighter(solid, m)
    foot = mul(solid, profile_v(st.size, P(BASE - 8), P(BASE + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(-3), P(1)), P(3)), 0.8), (0, 0, 0)))

    # Light: a cool moonlit ambient, a soft key from above, warm pools round the windows and lanterns.
    pools = []
    for gx, gy in lights:
        pools.append((radial(st, gx, gy + 18, 40, 40, 20), WARM, 0.7))
        pools.append((radial(st, gx, gy, 14, 12, 7), WARM, 0.5))
    win_pool = blur(grow(hm["lit"], P(3)), P(8))
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (1 - u) ** 0.8)
    lt = light_rgb(st, (84, 96, 128), pools + [(win_pool, WARM, 0.9), (key, (44, 50, 64), 0.6)])
    st.img = light_mult(st.img, lt)
    moon_rim(st, ImageChops.lighter(ImageChops.lighter(roofs, walls), ImageChops.lighter(farm_tops, crown)), 0.22)
    moon_rim(st, hut, 0.18)
    # Water: moon glints, the dock lantern's streak, a pale line along the surface.
    gl = st.m()
    gr = random.Random(sx(143))
    for _ in range(160):
        yy = WATER_Y + 0.8 + gr.random() * 8
        xx = gr.uniform(WATER_X0 + 8, WATER_X1 - 8)
        st.line(gl, [(xx, yy), (xx + gr.uniform(2, 7), yy)], 0.35, fill=gr.randint(80, 255))
    gl = mul(mul(gl, invert_l(grow(dock, P(0.5)))), water)
    st.img = add_light(st.img, blur(gl, P(0.3)), (90, 110, 150), 0.4)
    st.img = add_light(st.img, mul(gl, radial(st, DOCK_LAMP_X - 7, WATER_Y + 5, 6, 8, 3)), WARM, 0.9)
    edge = st.line(st.m(), [(WATER_X0 + 12, WATER_Y + 0.2), (WATER_X1 - 12, WATER_Y + 0.2)], 0.6)
    st.img = add_light(st.img, blur(mul(edge, invert_l(dock)), P(0.3)), (70, 86, 120), 0.35)
    # Lit windows: warm glass behind the leading, a glow onto the wall; the lanterns' glass and flames.
    wsh = shade(st, hm["lit"], base=170, bev=1.2, bev_k=0.6, top=30, bottom=-10, y0=30, y1=100,
                terms=[st.grain(sx(144), 16)])
    st.img.alpha_composite(material(hm["lit"], PANE, wsh))
    st.img.alpha_composite(tinted(mul(hm["mullion"], hm["lit"]), (30, 16, 8), 0.9))
    st.img.alpha_composite(tinted(blur(hm["lit"], P(5)), WARM, 0.14))
    st.img.alpha_composite(material(lm["glass"], GLASS, shade(st, lm["glass"], base=196, bev=1.0, bev_k=0.8)))
    a = st.img.getchannel("A")
    for gx, gy in lights:
        st.img = add_light(st.img, radial(st, gx, gy, 1.6, 2.2, 1), (255, 230, 170), 0.8)
        st.img = add_light(st.img, mul(radial(st, gx, gy, 12, 11, 6), a), WARM, 0.22)
        st.img.alpha_composite(tinted(radial(st, gx, gy, 11, 10, 8), WARM, 0.12))
    # A breath of mist over the water and the low fields.
    st.img.alpha_composite(tinted(wisps(st, sx(145), GROUND_Y - 16, GROUND_Y + 4, cells=5, k=2.2, cut=118),
                                  (60, 72, 100), 0.18))
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Hillsbrad: floor

ROAD_TOP = 25.0         # the track's back edge (stage 113)
ROAD_BOT = 54.5         # its front edge (stage 142.5)


def grass_blades(st, m, rnd, n, y0, y1, l0, l1, w=0.55, clear=2):
    """Grass blades rooted between rows y0..y1, longer toward the front; none rooted within `clear` of the seam."""
    for _ in range(n):
        bx = rnd.uniform(clear, st.W - clear)
        by = rnd.uniform(y0, y1)
        ln = rnd.uniform(l0, l1) * (0.7 + 0.6 * (by - y0) / max(1, y1 - y0))
        a = rnd.uniform(-0.55, 0.55)
        st.line(m, [(bx, by), (bx + ln * math.sin(a) * 0.6, by - ln * 0.45 * (1 + math.cos(a))),
                    (bx + ln * math.sin(a), by - ln * math.cos(a))], w)


def floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    # The opaque ground: meadow turf from row 22 down.
    g = st.rect(st.m(), -2, FLOOR_LIP - 2.2, W + 2, 132)
    gn = st.noise(40, 8, sx(201), octaves=3, amp=0.9)
    gv = streaks(st, sx(202), vertical=True, density=3.0)
    put(st, g, GRASS, shade(st, g, base=106, bev=0, top=10, bottom=-20, y0=FLOOR_LIP, y1=128,
                            terms=[(gn, 0.8), (gv, 0.6), st.grain(sx(203), 12)]), shadow=(0, -2, 3, 0.6))

    # The farm track: packed earth between ragged verges, a grass crown down its middle, two cart ruts.
    back = wavy(W, ROAD_TOP, [(1.0, 3, 0.8), (0.5, 7, 2.1), (0.3, 17, 0.3)], step=3)
    front = wavy(W, ROAD_BOT, [(1.3, 2, 0.4), (0.6, 6, 1.9), (0.3, 19, 2.6)], step=3)
    road = blur(st.poly(st.m(), back + front[::-1]), P(0.7))
    dn = st.noise(60, 10, sx(204), octaves=3, amp=0.9)
    pits = pebbles(st, sx(205), 260, ROAD_TOP, ROAD_BOT, 0.4, 0.9)
    put(st, road, EARTH, shade(st, road, base=114, bev=1.2, bev_k=0.8, light=LIGHT, top=12, bottom=-8, y0=ROAD_TOP,
                               y1=ROAD_BOT, terms=[(dn, 0.8), st.grain(sx(206), 10),
                                                   (bevel(pits, P(0.6), 1.2, light=LIGHT), 0.6),
                                                   (streaks(st, sx(207), False, 3.0), 0.4)]))
    ruts = []
    for y, t, seed in ((30.0, 2.0, 2), (49.5, 2.8, 4)):
        terms = [(0.7, 2, seed), (0.4, 5, seed * 0.7)]
        rut = blur(st.line(st.m(), wavy(W, y, terms), t), P(0.5))
        ruts.append(rut)
        st.img.alpha_composite(tinted(rut, (7, 6, 5), 0.75))
        lip = sub(offset(rut, 0, P(t * 0.7)), rut)
        st.img.alpha_composite(tinted(blur(lip, P(0.4)), (118, 108, 88), 0.3))
    # Hoofprints and boot marks pressed into the earth between the ruts.
    prints = st.m()
    pr = random.Random(sx(208))
    for _ in range(70):
        x, y = pr.uniform(4, W - 4), pr.uniform(33, 46)
        st.ellipse(prints, x, y, 1.1, 0.6)
        st.ellipse(prints, x + 0.2, y - 0.3, 0.6, 0.3, fill=0)
    st.img.alpha_composite(tinted(blur(prints, P(0.3)), (10, 8, 6), 0.5))
    st.img.alpha_composite(tinted(blur(sub(offset(prints, 0, P(0.6)), prints), P(0.3)), (100, 92, 76), 0.25))
    # Fieldstones set in the track, densest along the feet line, and loose gravel.
    flags = st.m()
    rocks(st, flags, random.Random(sx(209)), 56, 0, W, 31, 44, 1.8, 3.6, clear=2, flat_k=(0.45, 0.65))
    rocks(st, flags, random.Random(sx(210)), 22, 0, W, 27, 52, 1.1, 2.2, clear=2, flat_k=(0.45, 0.7))
    st.img.alpha_composite(tinted(scale_l(blur(offset(flags, P(-0.4), P(0.7)), P(0.6)), 0.8), (4, 3, 2)))
    put(st, flags, STONE, shade(st, flags, base=112, bev=1.1, bev_k=1.1, light=LIGHT,
                                terms=[st.grain(sx(211), 14), (st.noise(160, 12, sx(212), octaves=1, amp=1.0), 0.6)]))
    silt = mul(flags, st.noise(90, 6, sx(213), octaves=2, amp=1.0).point(lambda v: int(clamp((v - 134) * 4, 0, 190))))
    st.img.alpha_composite(tinted(silt, (50, 42, 32), 0.55))
    loose = mul(pebbles(st, sx(214), 70, ROAD_TOP + 1, ROAD_BOT - 1, 0.4, 0.9), invert_l(grow(flags, P(0.5))))
    put(st, loose, STONE, shade(st, loose, base=126, bev=0.5, bev_k=1.4, light=LIGHT))
    # A puddle in the front rut and one off the track's middle, holding the moon's light on their far edges.
    pud = st.m()
    for (px, py, rx, ry) in ((120, 49.5, 14, 2.2), (334, 41, 9, 1.8), (446, 49.5, 10, 2.0)):
        st.ellipse(pud, px, py, rx, ry)
    pud = blur(pud, P(0.5))
    st.img.alpha_composite(tinted(pud, (12, 16, 26), 0.85))
    st.img = add_light(st.img, mul(pud, profile_v(st.size, P(38), P(52), lambda u: 255 * (1 - u))),
                       (50, 62, 90), 0.7)
    st.img = add_light(st.img, mul(blur(sub(pud, offset(pud, 0, P(0.8))), P(0.3)), pud), (110, 126, 160), 0.6)
    st.img.alpha_composite(tinted(blur(sub(offset(pud, 0, P(0.9)), pud), P(0.4)), (70, 64, 54), 0.3))
    # A few strands of hay dropped off the carts.
    straw = st.m()
    for _ in range(60):
        x, y = rnd.uniform(4, W - 4), rnd.uniform(ROAD_TOP + 2, ROAD_BOT - 2)
        a = rnd.uniform(-0.4, 0.4)
        ln = rnd.uniform(2, 4)
        st.line(straw, [(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln * 0.5)], 0.3)
    put(st, straw, STRAW, shade(st, straw, base=120, bev=0))

    # Grass: the back verge (tips over the transparent rows), the front verge, the turf in front.
    blades = st.m()
    grass_blades(st, blades, rnd, 1200, FLOOR_LIP - 0.5, ROAD_TOP + 1.5, 2.5, 6.5)
    grass_blades(st, blades, rnd, 800, ROAD_BOT - 1, ROAD_BOT + 5, 3, 7, 0.65)
    grass_blades(st, blades, rnd, 1200, ROAD_BOT + 6, 128, 4, 9, 0.8)
    put(st, blades, GRASS, shade(st, blades, base=122, bev=0.4, bev_k=1.0, top=20, bottom=-20, y0=FLOOR_LIP - 6,
                                 y1=128, terms=[(gn, 0.7), st.grain(sx(215), 16)]))
    # The front band: clover patches, small white flowers, half-buried stones, all dim.
    clover, ch = st.m(), st.m()
    cr = random.Random(sx(216))
    for _ in range(34):
        cx, cy = cr.uniform(8, W - 8), cr.uniform(ROAD_BOT + 5, 122)
        s = 1 + (cy - 60) / 70
        w = cr.uniform(3, 6) * s
        for _ in range(int(12 * s)):
            a = cr.uniform(0, 2 * math.pi)
            d = math.sqrt(cr.random())
            px, py = cx + math.cos(a) * d * w, cy + math.sin(a) * d * w * 0.5
            r = cr.uniform(0.45, 0.75) * s
            for k in range(3):
                b = k * 2 * math.pi / 3 + a
                st.ellipse(clover, px + math.cos(b) * r * 0.7, py + math.sin(b) * r * 0.5, r * 0.6, r * 0.5)
                st.ellipse(ch, px + math.cos(b) * r * 0.7, py + math.sin(b) * r * 0.5, r * 0.6, r * 0.5,
                           fill=cr.randint(90, 255))
    put(st, clover, CLOVER, shade(st, clover, base=118, bev=0.4, bev_k=1.2, light=LIGHT,
                                  terms=[(ch, 0.5), st.grain(sx(217), 16)]))
    flowers = st.m()
    for _ in range(90):
        x, y = cr.uniform(3, W - 3), cr.uniform(ROAD_BOT + 3, 124)
        r = 0.45 + (y - 60) / 160
        st.ellipse(flowers, x, y, r, r * 0.8)
    st.img.alpha_composite(tinted(flowers, (128, 134, 150), 0.55))
    st.img.alpha_composite(tinted(mul(flowers, st.noise(200, 20, sx(218), 1, 1.0)), (150, 140, 70), 0.3))
    brocks = st.m()
    rocks(st, brocks, random.Random(sx(219)), 18, 0, W, WALK_Y + 2, 124, 2.0, 4.0, clear=2, flat_k=(0.5, 0.75))
    put(st, brocks, STONE, shade(st, brocks, base=104, bev=1.2, bev_k=1.3, light=LIGHT,
                                 terms=[st.grain(sx(220), 12)]), shadow=(-0.8, 1.0, 1.2, 0.7))
    over = st.m()
    grass_blades(st, over, rnd, 260, WALK_Y, 126, 3, 7, 0.7)
    put(st, over, GRASS, shade(st, over, base=112, bev=0, terms=[st.grain(sx(221), 16)]))

    # Light: a cool moonlit ambient with a soft key on the track, the front falling into shadow for the intents.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.3)
    lt = light_rgb(st, (78, 88, 116), [(key, (88, 94, 112), 0.9)])
    st.img = light_mult(st.img, lt)
    A = st.img.getchannel("A")
    moon_rim(st, blades, 0.12, gate=profile_v(st.size, P(FLOOR_LIP), P(WALK_Y), lambda u: 255 * (1 - u)))
    mist = mul(wisps(st, sx(222), FLOOR_LIP - 2, ROAD_TOP + 8, cells=4, k=2.0, cut=116), A)
    st.img.alpha_composite(tinted(mist, (60, 72, 100), 0.18))
    front = profile_v(st.size, P(WALK_Y - 4), P(128), lambda u: 255 * u ** 0.9)
    st.img.alpha_composite(tinted(mul(front, A), (3, 4, 6), 0.55))
    return st.finish(transparent=True)


JOBS = [
    ("hillsbrad_far", far),
    ("hillsbrad_mid", mid),
    ("hillsbrad_floor", floor),
]
