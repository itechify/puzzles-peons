"""The Deadmines (#60): a timbered mine gallery with a cave mouth onto the Defias cove.

Layer            Size      y    Speed  Contents
deadmines_far    1024x128   0   0.25   opaque: hewn rock in layered strata (ragged ledges with lit tops and
                                       undercut shadows, stepping at risers), a timber beam with posts and
                                       braces, three hanging lanterns with warm light pools, and a cave mouth
                                       onto the cove (water, the Defias ship under moonlight). Its bottom 24
                                       rows hide behind mid.
deadmines_mid    1024x128   0   0.6    transparent: two Defias banners from the ceiling, mine carts, crates,
                                       barrels, tools and a lantern on a crate, on a strip of ground (y 102+).
deadmines_floor   512x128  88   1.0    transparent rows 0..20, then a rubble lip, a mine track (ties and two
                                       rails, under the feet line) and a plank walk that darkens toward the
                                       front, where the intents sit: a lifted board, a broken one over the dark,
                                       a split board, two puddles with lantern glints, rubble and ore chips.
"""

from stage.kit import *  # noqa: F401,F403
from stage.kit import P, Strip  # noqa: F401

# ---------------------------------------------------------------- Deadmines: far

DM_POSTS = [64, 318, 566, 876]
DM_LANTERNS = [(100, 30), (352, 34), (912, 30)]
DM_COVE = (612, 842)        # cave mouth span (texels)


def cove_mask(st):
    """The ragged cave mouth onto the cove: a lopsided arch, higher on the left, with a hanging tooth of rock."""
    x0, x1 = DM_COVE
    rnd = random.Random(611)
    ctrl = [(x0, 112), (x0 + 6, 70), (x0 + 22, 40), (x0 + 52, 22), (x0 + 96, 16), (x0 + 128, 26), (x0 + 142, 44),
            (x0 + 150, 32), (x0 + 176, 30), (x0 + 206, 48), (x1 - 8, 76), (x1, 112)]
    pts = jagged(rnd, ctrl, rounds=4, amp=6.0)
    pts += [(x1 + 4, 128), (x0 - 4, 128)]
    m = st.m()
    st.poly(m, pts)
    return blur(m, P(0.5))


def paint_cove(st):
    """The scene behind the cave mouth: the far cavern under a moonlit mist, the water and the Defias ship."""
    W, H = st.size
    water_y = 84
    grad = Image.new("RGB", (1, H))
    gp = grad.load()
    for y in range(H):
        t = y / S
        if t < water_y:
            u = t / water_y
            c = (12 + 50 * u ** 1.8, 20 + 76 * u ** 1.8, 34 + 88 * u ** 1.7)
        else:
            u = (t - water_y) / (128 - water_y)
            c = (34 - 20 * u, 62 - 36 * u, 80 - 42 * u)
        gp[0, y] = tuple(int(v) for v in c)
    sc = grad.resize(st.size).convert("RGBA")
    x0, x1 = DM_COVE
    rnd = random.Random(612)
    # Far cavern wall, two depths of ragged silhouette.
    for depth, (yb, col, a) in enumerate(((50, (26, 40, 56), 0.8), (64, (16, 26, 38), 0.9))):
        wall = st.m()
        ctrl = [(x0 - 10, yb + 6), (x0 + 50, yb - 8), (x0 + 120, yb + 4), (x0 + 180, yb - 10), (x1 + 10, yb + 2)]
        st.poly(wall, jagged(rnd, ctrl, 4, 8.0) + [(x1 + 10, water_y + 1), (x0 - 10, water_y + 1)])
        sc.alpha_composite(tinted(blur(wall, P(0.8 + depth * 0.4)), col, a))
    # Moonlight shafts from a hole in the cavern roof.
    shaft = st.m()
    st.poly(shaft, [(x0 + 60, 0), (x0 + 86, 0), (x0 + 128, water_y), (x0 + 84, water_y)])
    st.poly(shaft, [(x0 + 98, 0), (x0 + 108, 0), (x0 + 160, water_y), (x0 + 140, water_y)])
    sc = add_light(sc, blur(shaft, P(6)), MOON, 0.30)
    # The ship at anchor, broadside, bow to the left: a curved hull with a raised stern castle, three masts with
    # furled sails on their yards, rigging, a bowsprit.
    sx = x0 + 30
    L = 164
    top_pts, bot_pts = [], []
    for i in range(41):
        u = i / 40
        x = sx + L * u
        top = 68 - 9 * (1 - u) ** 5 - 13 * smoothstep(0.76, 0.84, u) + 1.5 * math.sin(u * math.pi)
        top_pts.append((x, top))
        bot = 89 - 16 * (1 - smoothstep(0.0, 0.16, u)) - 14 * smoothstep(0.9, 1.0, u)
        bot_pts.append((x, bot))
    hull = st.m()
    st.poly(hull, top_pts + bot_pts[::-1])
    rig = st.m()
    masts = [(sx + 44, 2, 22), (sx + 88, -8, 26), (sx + 128, 10, 18)]
    for mx, top, half in masts:
        st.line(rig, [(mx, top), (mx, 70)], 2.0)
    st.line(rig, [(sx + 4, 60), (sx - 30, 44)], 1.5)          # bowsprit
    for p0, p1 in (((sx - 28, 45), (sx + 44, 4)), ((sx + 44, 4), (sx + 88, -6)), ((sx + 88, -6), (sx + 128, 12)),
                   ((sx + 128, 12), (sx + 160, 52)), ((sx - 28, 45), (sx + 44, 36)), ((sx + 44, 22), (sx + 8, 62)),
                   ((sx + 88, 18), (sx + 58, 66)), ((sx + 88, 18), (sx + 116, 66)), ((sx + 128, 28), (sx + 152, 54))):
        st.line(rig, [p0, p1], 0.6)
    furl = st.m()
    for mx, top, half in masts:
        for k, yy in enumerate((top + 10, top + 26, top + 44)):
            if yy > 60:
                continue
            hw = half - k * 3
            st.line(rig, [(mx - hw - 2, yy), (mx + hw + 2, yy)], 1.0)
            # The furled sail: a lumpy roll along the top of the yard.
            for j in range(9):
                u = j / 8
                st.ellipse(furl, mx - hw + 2 * hw * u, yy - 0.6, 3.2, 1.6 + 0.5 * math.sin(j * 1.7))
    ship_col = (8, 10, 15)
    sc.alpha_composite(tinted(blur(rig, P(0.3)), ship_col, 0.95))
    fsh = shade(st, furl, base=120, bev=0.8, bev_k=1.4, light=(-0.5, -0.9))
    sc.alpha_composite(material(furl, [(0, (12, 15, 20)), (128, (40, 46, 56)), (200, (74, 86, 100)),
                                       (255, (112, 128, 146))], fsh))
    sc.alpha_composite(tinted(blur(hull, P(0.4)), ship_col))
    # Hull planking, a wale stripe, gun ports, and the moonlit gunwale.
    planks = st.m()
    for k, yy in enumerate((73, 77.5, 82)):
        st.line(planks, [(sx + 12 + k * 2, yy), (sx + L - 14, yy - 0.5)], 0.6)
    sc.alpha_composite(tinted(mul(planks, hull), (26, 30, 38), 0.9))
    ports = st.m()
    for k in range(7):
        st.rect(ports, sx + 26 + k * 15, 71, sx + 30 + k * 15, 74)
    sc.alpha_composite(tinted(ports, (2, 2, 4), 0.9))
    rim = sub(hull, offset(hull, 0, P(1.4)))
    sc = add_light(sc, blur(rim, P(0.3)), MOON, 0.6)
    # Stern windows and lanterns, with their reflection streaks.
    win = st.m()
    for i in range(4):
        st.rect(win, sx + 132 + i * 6, 60, sx + 135 + i * 6, 63.5)
    st.ellipse(win, sx + 162, 48, 2.0, 2.4)
    st.ellipse(win, sx - 26, 46, 1.6, 2.0)
    sc = add_light(sc, win, (255, 196, 110), 1.0)
    sc = add_light(sc, blur(win, P(5)), (255, 150, 60), 1.8)
    refl = st.m()
    for i, xx in enumerate((sx + 138, sx + 150, sx + 162, sx - 26)):
        for k in range(6):
            yy = 90 + k * 3.4 + (i % 2)
            st.line(refl, [(xx - 4 + k * 0.6, yy), (xx + 3 - k * 0.3, yy)], 0.8)
    sc = add_light(sc, blur(refl, P(0.5)), (230, 150, 70), 0.6)
    # Water: broken moonlit lines, denser under the shafts.
    rnd = random.Random(613)
    sh = st.m()
    for _ in range(70):
        xx = rnd.uniform(x0, x1)
        if rnd.random() < 0.5:
            xx = rnd.uniform(x0 + 80, x0 + 170)
        yy = rnd.uniform(water_y + 3, 114)
        ln = rnd.uniform(3, 12) * (0.6 + (yy - water_y) / 24)
        st.line(sh, [(xx, yy), (xx + ln, yy)], 0.7)
    sc = add_light(sc, blur(sh, P(0.4)), MOON, 0.42)
    # Mist at the waterline softens the hull's foot.
    mist = profile_v(st.size, P(70), P(98), lambda u: 255 * math.sin(math.pi * u) ** 1.5)
    sc = add_light(sc, scale_l(mist, 0.45), (54, 80, 98), 1.0)
    return sc


DM_COURSES = (17, 28, 50, 61, 83, 98)     # nominal ledge lines (texel rows), top to bottom


def _down(pts, d):
    return [(x, y + d) for x, y in pts]


def ledge_strata(st, seed):
    """Hewn rock in layered strata: each course is a ragged ledge line broken into segments that step up or down
    and tilt a little. Returns L masks: top (the ledge's lit upper face, a thin strip above the line), lip (its
    front edge), under (the undercut shadow beneath it, darkest at the lip), cracks (joints between segments and
    a few fractures), steps (a staircase height, for the lantern side light) and tone (one tone per slab)."""
    W = st.W
    rnd = random.Random(seed)
    top, lip, under, cracks, steps, face = st.m(), st.m(), st.m(), st.m(), st.m(), st.m()
    tone = st.m(128)

    def band(m, a, b, fill=255):
        st.poly(m, a + b[::-1], fill)

    for k, yb in enumerate(DM_COURSES):
        yb += rnd.uniform(-2.0, 2.0)
        first = rnd.uniform(0, 140)
        bounds, x = [], first
        while x < first + W - 60:
            if x % W < 8 or x % W > W - 8:
                x += 16                     # keep the risers off the tile edge, where the seam check looks
            bounds.append(x)
            x += rnd.uniform(50, 180)
        bounds.append(first + W)
        segs = []
        for x0, x1 in zip(bounds, bounds[1:]):
            y0 = yb + rnd.uniform(-5.5, 5.5)
            y1 = y0 + rnd.uniform(-4.5, 4.5)
            segs.append(jagged(rnd, [(x0 - 1, y0), (x1 + 1, y1)], rounds=6, amp=3.2, decay=0.6))
        for pts in segs:
            lw = rnd.uniform(2.0, 3.6)
            sw = rnd.uniform(4.5, 8.5)
            th = rnd.uniform(1.5, 2.2)
            # The lip's lower edge is broken into teeth that hang over the shadow.
            drop = [max(0.0, rnd.gauss(-0.2, 1.6)) for _ in pts]
            drop = [(drop[i - 1] + 2 * drop[i] + drop[(i + 1) % len(drop)]) / 4 for i in range(len(drop))]
            teeth = [(x, y + lw + d) for (x, y), d in zip(pts, drop)]
            band(tone, teeth, _down(pts, 26), fill=int(128 + rnd.uniform(-32, 32)))
            band(steps, pts, _down(pts, 40), fill=60 + 30 * k)
            band(top, _down(pts, -th), pts)
            band(lip, pts, teeth)
            for i in range(4):
                band(under, _down(teeth, sw * i / 4), _down(teeth, sw * (i + 1) / 4), fill=255 - 58 * i)
            # The slab face below leans out toward the next ledge: a little lighter low down.
            for i in range(4):
                band(face, _down(pts, 9 + 2.5 * i), _down(pts, 11.5 + 2.5 * i), fill=40 + 36 * i)
        # Joints where one segment steps to the next: a short riser face joining the two ledge heights, lit on
        # the side that faces the nearest lantern, and a dark crack down the face below.
        lxs = [lx for lx, _ in DM_LANTERNS]
        for a, b in zip(segs, segs[1:] + [[(x + W, y) for x, y in segs[0]]]):
            jx = (a[-1][0] + b[0][0]) / 2
            ya, yb2 = a[-1][1], b[0][1]
            near = min(lxs, key=lambda lx: min(abs(jx - lx), W - abs(jx - lx)))
            d = (jx - near + W / 2) % W - W / 2           # > 0: the lantern is to the left
            faces_left = ya > yb2                          # the step rises to the right, so its end faces left
            y_hi, y_lo = min(ya, yb2) - 1.6, max(ya, yb2) + 2.6
            if abs(ya - yb2) > 1.5:
                xl, xr = (jx - 1.6, jx) if faces_left else (jx, jx + 1.6)
                lit = (d > 0) == faces_left
                st.poly(top if lit else under, [(xl, y_hi), (xr, y_hi), (xr, y_lo), (xl, y_lo)],
                        fill=150 if lit else 230)
            st.line(cracks, [(jx, min(ya, yb2) - 1), (jx + rnd.uniform(-1.5, 1.5), max(ya, yb2) + 2),
                             (jx + rnd.uniform(-3, 3), max(ya, yb2) + rnd.uniform(7, 13))], 0.9)
    # Short fractures in the slab faces, mostly upright.
    for _ in range(34):
        x = rnd.uniform(0, W)
        y = rnd.uniform(14, 104)
        ln = rnd.uniform(3, 9)
        st.line(cracks, [(x, y), (x + rnd.uniform(-2, 2), y + ln * 0.5), (x + rnd.uniform(-2.5, 2.5), y + ln)], 0.6)
    return top, lip, blur(under, P(0.5)), cracks, blur(steps, P(1.5)), blur(tone, P(0.8)), blur(face, P(2))


def make_deadmines_far():
    st = Strip(1024, 128)
    W, H = st.W, st.H
    # Rock face: layered strata with ragged ledges, chiselled detail, one tone per slab.
    top, lip, under, cracks, steps, tone, face = ledge_strata(st, 900)
    chisel = st.noise(120, 16, 602, octaves=3, amp=1.0)
    big = st.noise(8, 2, 603, octaves=2, amp=0.9)
    # Bedding: ridged noise stretched along the strata, so the slab faces read as layered rock.
    ridged = st.noise(44, 10, 901, octaves=3, amp=1.0).point(lambda v: int(clamp(255 - abs(v - 128) * 4.0, 0, 255)))
    relief = Image.blend(steps, ridged, 0.4)

    # Light: a dim cool ambient, warm pools round each lantern, cool spill round the cave mouth.
    pools = []
    for lx, ly in DM_LANTERNS:
        pools.append((radial(st, lx, ly + 18, 70, 56, 30), LAMP, 0.95))
        pools.append((radial(st, lx, ly + 6, 22, 20, 10), LAMP, 0.6))
    cx0, cx1 = DM_COVE
    pools.append((radial(st, (cx0 + cx1) / 2, 80, (cx1 - cx0) / 2 + 10, 50, 22), MOON, 0.28))
    lit = st.m()
    for m, _, _ in pools[:-1]:
        lit = ImageChops.lighter(lit, m)
    lit = scale_l(lit, 1.6)
    # Each lantern lights the rock from its own side: left of a lantern the light comes from the right.
    side_row = Image.new("L", (st.W * S, 1))
    sp = side_row.load()
    lxs = [lx for lx, _ in DM_LANTERNS]
    for xx in range(st.W * S):
        u = xx / S
        near = min(lxs, key=lambda lx: min(abs(u - lx), st.W - abs(u - lx)))
        d = (u - near + st.W / 2) % st.W - st.W / 2
        sp[xx, 0] = int(255 * smoothstep(-6, 6, d))
    side = st.tile(side_row.resize((st.W * S, st.H * S)))
    from_left = bevel(relief, P(1.2), 1.7, light=(-0.75, -0.65))
    from_right = bevel(relief, P(1.2), 1.7, light=(0.75, -0.65))
    lamp_relief = Image.composite(from_left, from_right, side)
    lamp_relief = Image.composite(lamp_relief, flat(st.size, 128), lit)
    sh = flat(st.size, 112)
    sh = add_signed(sh, bevel(relief, P(1.2), 1.2), 0.6)
    sh = add_signed(sh, lamp_relief, 0.9)
    sh = add_signed(sh, bevel(chisel, P(0.8), 1.0), 0.55)
    sh = add_signed(sh, tone, 0.8)
    sh = add_signed(sh, big, 0.7)
    sh = add_signed(sh, st.grain(604, 6))
    # The ledges: a crisp lit upper face, a lip, and the undercut shadow beneath; cracks with a lit left edge.
    sh = add_signed(sh, top.point(lambda v: int(128 + v * 0.34)))
    sh = add_signed(sh, lip.point(lambda v: int(128 + v * 0.06)))
    sh = add_signed(sh, face.point(lambda v: int(128 + v * 0.16)))
    sh = add_signed(sh, under.point(lambda v: int(128 - v * 0.5)))
    sh = add_signed(sh, cracks.point(lambda v: int(128 - v * 0.42)))
    sh = add_signed(sh, sub(offset(cracks, -P(0.8), 0), cracks).point(lambda v: int(128 + v * 0.12)))
    rock = material(st.m(255), ROCK, sh)
    lt = light_rgb(st, (64, 60, 82), pools)
    st.img = light_mult(rock, lt)

    # The cove through its cave mouth, with a moonlit rim on the rock edge.
    cm = cove_mask(st)
    cove = paint_cove(st)
    st.img.alpha_composite(tinted(blur(grow(cm, P(2)), P(2.5)), (0, 0, 0), 0.75))
    cove.putalpha(cm)
    st.img.alpha_composite(cove)
    # The rock's thickness round the mouth: a dark inner lip, lit by the moon only along its lower edges.
    lip = sub(cm, grow(cm, -P(3)))
    st.img.alpha_composite(tinted(blur(lip, P(0.6)), (6, 6, 10), 0.92))
    edge_lit = sub(grow(cm, -P(2)), grow(cm, -P(3.2)))
    edge_lit = mul(edge_lit, bevel(cm, P(2.5), 1.0, light=(0.3, 0.95)).point(lambda v: int(clamp((v - 128) * 3, 0, 255))))
    st.img = add_light(st.img, blur(edge_lit, P(0.4)), MOON, 0.55)

    # Ceiling shadow and a haze toward the ground, so the wall sits back.
    ceil = profile_v(st.size, 0, P(46), lambda u: 255 * (1 - u) ** 1.6)
    st.img.alpha_composite(tinted(ceil, (4, 3, 8), 0.55))

    # Timber: a continuous lintel across the top, posts and angled braces.
    posts = st.m()
    for px in DM_POSTS:
        st.poly(posts, [(px - 8, 10), (px + 8, 10), (px + 9, 128), (px - 9, 128)])
    braces = st.m()
    for px in DM_POSTS:
        st.poly(braces, [(px + 6, 34), (px + 6, 26), (px + 30, 6), (px + 40, 6)])
        st.poly(braces, [(px - 6, 34), (px - 6, 26), (px - 30, 6), (px - 40, 6)])
    beam = st.m()
    st.rect(beam, -2, 0, W + 2, 12)
    # Contact shadow of the timber on the rock.
    allw = ImageChops.lighter(ImageChops.lighter(posts, braces), beam)
    st.img.alpha_composite(tinted(scale_l(blur(offset(allw, P(3), P(3)), P(4)), 0.75), (0, 0, 0)))
    wood_light = light_rgb(st, (92, 84, 84), [(p[0], p[1], p[2] * 0.9) for p in pools[:-1]])
    vgrain = streaks(st, 605, vertical=True)
    hgrain = streaks(st, 606, vertical=False)
    knots = st.noise(40, 6, 607, octaves=2, amp=0.7)
    # Posts are round-ish logs: lit on the left third, falling off to a dark right edge, dimmer toward the floor.
    cyl_row = Image.new("L", (st.W * S, 1), 128)
    cp = cyl_row.load()
    for xx in range(st.W * S):
        u = xx / S
        for px in DM_POSTS:
            d = (u - px + st.W / 2) % st.W - st.W / 2
            if abs(d) <= 10:
                q = (d + 9) / 18
                cp[xx, 0] = int(clamp(128 + 46 * math.sin(math.pi * clamp(q * 1.25)) - 60 * smoothstep(0.6, 1.0, q),
                                      0, 255))
    cyl = st.tile(cyl_row.resize((st.W * S, st.H * S)))
    low = profile_v(st.size, P(20), P(128), lambda u: 128 - 46 * u)
    for m, gr, stops, extra in ((braces, vgrain, WOOD_DARK, ()), (posts, vgrain, WOOD, ((cyl, 1.0), (low, 1.0))),
                                (beam, hgrain, WOOD, ())):
        sh = shade(st, m, base=122, bev=2.2, bev_k=1.4, top=18 if m is beam else 0, bottom=-26 if m is beam else 0,
                   y0=0, y1=12, terms=[(gr, 1.0), (knots, 0.4), st.grain(608, 7)] + list(extra))
        lay = Image.new("RGBA", st.size, (0, 0, 0, 0))
        lay.alpha_composite(tinted(grow(m, P(1)), (10, 6, 3), 0.9))
        lay.alpha_composite(material(m, stops, sh))
        st.img.alpha_composite(light_mult(lay, wood_light))
    # Iron bands where braces meet the posts, with bolts.
    bands = st.m()
    for px in DM_POSTS:
        st.rect(bands, px - 10, 22, px + 10, 26)
    sh = shade(st, bands, base=130, bev=1.0, bev_k=1.5, top=30, bottom=-30, y0=22, y1=26)
    st.img.alpha_composite(light_mult(material(bands, IRON, sh), wood_light))
    bolts = st.m()
    for px in DM_POSTS:
        for bx in (px - 5, px + 5):
            st.ellipse(bolts, bx, 24, 1.3, 1.3)
        for bx in (px - 36, px - 16, px + 16, px + 36):
            st.ellipse(bolts, bx, 6, 1.2, 1.2)
    st.img.alpha_composite(tinted(bolts, (150, 130, 100), 0.7))

    # Lanterns: a chain from the lintel, an iron cage round amber glass, and their glow.
    for lx, ly in DM_LANTERNS:
        chain = st.m()
        st.line(chain, [(lx, 12), (lx, ly - 13)], 0.9)
        st.img.alpha_composite(tinted(chain, (30, 24, 20)))
        glass = st.m()
        st.poly(glass, [(lx - 5, ly - 5), (lx + 5, ly - 5), (lx + 6.5, ly + 9), (lx - 6.5, ly + 9)])
        gl = shade(st, glass, base=196, bev=1.4, bev_k=0.8, top=44, bottom=-16, y0=ly - 5, y1=ly + 9)
        st.img.alpha_composite(material(glass, [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 214, 120)),
                                                (255, (255, 246, 210))], gl))
        frame = st.m()
        st.poly(frame, [(lx - 7.5, ly - 5), (lx, ly - 11), (lx + 7.5, ly - 5)])        # cap
        st.ellipse(frame, lx, ly - 12, 2.0, 2.0)                                       # ring
        st.rect(frame, lx - 7.5, ly + 9, lx + 7.5, ly + 11.5)                          # base
        st.line(frame, [(lx - 5.8, ly - 5), (lx - 7.2, ly + 9)], 1.1)
        st.line(frame, [(lx + 5.8, ly - 5), (lx + 7.2, ly + 9)], 1.1)
        st.line(frame, [(lx, ly - 5), (lx, ly + 9)], 0.8)
        st.line(frame, [(lx - 6.4, ly + 2), (lx + 6.4, ly + 2)], 0.7)
        sh = shade(st, frame, base=120, bev=0.8, bev_k=1.2)
        st.img.alpha_composite(material(frame, IRON, sh))
        core = radial(st, lx, ly + 3, 3.5, 5, 1.5)
        st.img = add_light(st.img, core, (255, 236, 180), 0.9)
        halo = radial(st, lx, ly + 3, 14, 14, 9)
        st.img = add_light(st.img, halo, LAMP, 0.42)
    return st.finish(transparent=False)


# ---------------------------------------------------------------- Deadmines: mid

GROUND_Y = 104


def cart(st, masks, x, base, w=78, tub_h=26, heap=1.0):
    """A mine cart: a riveted iron tub with an ore heap (heap 0 = empty), on two wheels."""
    wheel_r = 8
    top = base - wheel_r - tub_h
    bot = base - wheel_r + 1
    st.poly(masks["tub"], [(x, top), (x + w, top), (x + w - 7, bot), (x + 7, bot)])
    st.rect(masks["rim"], x - 2, top - 1, x + w + 2, top + 3.2)
    for bx in (x + w * 0.27, x + w * 0.73):
        st.poly(masks["bands"], [(bx - 2.4, top + 3), (bx + 2.4, top + 3), (bx + 2.0, bot), (bx - 2.0, bot)])
        for k in range(3):
            st.ellipse(masks["nails"], bx, top + 7 + k * 6.5, 0.9, 0.9)
    rnd = random.Random(int(x * 7 + base))
    ore_heap(st, masks, rnd, x + 5, x + w - 5, top + 2, 11 * heap, int(30 * heap))
    for wx in (x + 15, x + w - 15):
        st.ellipse(masks["wheel"], wx, base - wheel_r, wheel_r, wheel_r)
        st.ellipse(masks["hub"], wx, base - wheel_r, 2.6, 2.6)
    st.rect(masks["axle"], x + 10, base - wheel_r - 1.2, x + w - 10, base - wheel_r + 1.2)


def ore_heap(st, masks, rnd, x0, x1, base, height, n):
    """A heap of ore lumps between x0 and x1 on `base`, peaking at `height`, with a few gold glints."""
    for k in range(n):
        u = rnd.random()
        ox = x0 + (x1 - x0) * u
        hmax = height * math.sin(math.pi * u) ** 0.8
        oy = base - rnd.uniform(0.15, 1.0) * hmax
        r = rnd.uniform(2.0, 3.8)
        st.ellipse(masks["ore"], ox, oy, r * rnd.uniform(1.0, 1.4), r)
        if rnd.random() < 0.22:
            st.ellipse(masks["glint"], ox - r * 0.3, oy - r * 0.4, 0.8, 0.7)



def make_deadmines_mid():
    st = Strip(1024, 128)
    W = st.W
    # Ground strip the props stand on: dark dirt with stones and a ragged top.
    g = ground_mask(st, 701, GROUND_Y, amp=2.5)
    dirt_n = st.noise(60, 4, 702, octaves=3, amp=0.9)
    stones = pebbles(st, 703, 160, GROUND_Y - 1, 126, 1.0, 2.6)
    sh = shade(st, g, base=112, bev=2.0, bev_k=1.0, top=26, bottom=-30, y0=GROUND_Y - 3, y1=128,
               terms=[(dirt_n, 0.8), st.grain(704, 8), (bevel(stones, P(1.0), 1.2), 0.8)])
    put(st, g, DIRT, sh, shadow=(0, -1.5, 3, 0.6))

    # Banners hang from the ceiling; drawn first, they are the farthest props.
    bm = {k: st.m() for k in ("pole", "pole_ends", "cloth", "trim_in", "mark_ring", "mark_hole", "mark")}
    for bx in (200, 728):
        banner(st, bm, bx, 0, 34, 64)
    fold = st.noise(int(W / 6), 1, 705, octaves=2, amp=1.0)
    # Vertical folds: a periodic sine across x (period divides the tile) plus noise.
    row = Image.new("L", (st.W * S, 1))
    rp = row.load()
    for xx in range(st.W * S):
        u = xx / S
        rp[xx, 0] = int(128 + 46 * math.sin(u * 2 * math.pi / 8.0) + 18 * math.sin(u * 2 * math.pi / 3.2 + 1))
    folds = st.tile(row.resize((st.W * S, st.H * S)))
    put(st, bm["cloth"], CLOTH, shade(st, bm["cloth"], base=118, bev=1.5, bev_k=1.0, top=20, bottom=-40, y0=0,
                                      y1=64, terms=[(folds, 0.9), (fold, 0.5), st.grain(706, 5)]),
        outline=0.8, outline_col=(20, 4, 4), shadow=(3, 3, 3, 0.55))
    trim = sub(bm["cloth"], bm["trim_in"])
    put(st, trim, BRASS, shade(st, trim, base=128, bev=0.6, bev_k=1.0, top=20, bottom=-40, y0=0, y1=64,
                               terms=[(folds, 0.6)]))
    ring = sub(bm["mark_ring"], bm["mark_hole"])
    mark = ImageChops.lighter(ring, bm["mark"])
    put(st, mark, [(0, (14, 8, 6)), (128, (34, 22, 18)), (255, (70, 50, 40))],
        shade(st, mark, base=128, bev=0.8, bev_k=1.4, terms=[(folds, 0.5)]))
    put(st, bm["pole"], WOOD_DARK, shade(st, bm["pole"], base=128, bev=1.0, bev_k=1.5, top=40, bottom=-40, y0=0, y1=3))
    put(st, bm["pole_ends"], BRASS, shade(st, bm["pole_ends"], base=150, bev=0.8, bev_k=1.5))

    # Props on the ground.
    pm = {k: st.m() for k in ("body", "frame", "gaps", "nails", "barrel", "hoops", "lid", "tub", "rim", "bands",
                               "ore", "glint", "wheel", "hub", "axle", "handle", "head")}
    base = GROUND_Y + 6
    cart(st, pm, 70, base + 1)
    crate(st, pm, 268, base, 38, 32)
    crate(st, pm, 304, base + 1, 32, 27)
    crate(st, pm, 276, base - 32, 30, 25)
    barrel(st, pm, 344, base + 1, 22, 30)
    barrel(st, pm, 364, base + 2, 20, 27)
    cart(st, pm, 548, base + 2, w=70, tub_h=22, heap=0.6)
    ore_heap(st, pm, random.Random(720), 622, 664, base + 1, 9, 22)
    crate(st, pm, 820, base + 1, 34, 29)
    barrel(st, pm, 857, base + 1, 22, 29)
    crate(st, pm, 950, base, 30, 26)
    # A pickaxe leaning on the crates, a shovel on the barrels.
    st.line(pm["handle"], [(255, base), (271, base - 40)], 2.0)
    st.poly(pm["head"], [(258, base - 44), (272, base - 43), (285, base - 34), (272, base - 39), (262, base - 38)])
    st.line(pm["handle"], [(888, base), (880, base - 44)], 1.8)
    st.poly(pm["head"], [(884, base - 2), (892, base + 1), (893, base - 8), (885, base - 10)])

    # Shared contact shadows on the ground.
    solid = st.m()
    for k in ("body", "barrel", "tub", "wheel", "ore"):
        solid = ImageChops.lighter(solid, pm[k])
    foot = mul(solid, profile_v(st.size, P(base - 12), P(base + 2), lambda u: 255 * u))
    st.img.alpha_composite(tinted(scale_l(blur(offset(foot, P(3), P(1)), P(3.5)), 0.9), (0, 0, 0)))

    vgrain = streaks(st, 707, vertical=True, density=1.6)
    hgrain = streaks(st, 708, vertical=False, density=1.6)
    rust = st.noise(80, 6, 709, octaves=3, amp=0.9)
    put(st, pm["body"], WOOD, shade(st, pm["body"], base=118, bev=1.2, bev_k=1.0, terms=[(hgrain, 0.8),
                                                                                          st.grain(710, 8)]),
        outline=0.8, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(pm["gaps"], (14, 8, 4), 0.85))
    put(st, pm["frame"], WOOD_DARK, shade(st, pm["frame"], base=130, bev=1.0, bev_k=1.4,
                                          terms=[(vgrain, 0.7), st.grain(711, 8)]))
    st.img.alpha_composite(tinted(pm["nails"], (120, 112, 104), 0.8))
    # Barrels: a cylinder light across each one comes from the staves' own bevel plus a soft vertical sheen.
    put(st, pm["barrel"], WOOD, shade(st, pm["barrel"], base=112, bev=4.0, bev_k=1.2, terms=[(vgrain, 0.7)]),
        outline=0.8, outline_col=(8, 5, 2))
    put(st, pm["lid"], WOOD_DARK, shade(st, pm["lid"], base=150, bev=0.8, bev_k=1.0))
    put(st, pm["hoops"], IRON, shade(st, pm["hoops"], base=126, bev=0.8, bev_k=1.6, terms=[(rust, 0.4)]))
    # Carts.
    put(st, pm["tub"], IRON, shade(st, pm["tub"], base=124, bev=2.2, bev_k=1.2, top=24, bottom=-30, y0=base - 40,
                                   y1=base, terms=[(rust, 0.9), st.grain(712, 8)]), outline=0.9)
    put(st, pm["bands"], IRON, shade(st, pm["bands"], base=150, bev=0.9, bev_k=1.4, terms=[(rust, 0.5)]))
    put(st, pm["rim"], IRON, shade(st, pm["rim"], base=160, bev=0.9, bev_k=1.6))
    put(st, pm["ore"], ORE, shade(st, pm["ore"], base=122, bev=1.3, bev_k=1.8, terms=[st.grain(713, 12)]),
        outline=0.5)
    st.img.alpha_composite(tinted(pm["glint"], (255, 214, 120), 0.9))
    put(st, pm["axle"], IRON, shade(st, pm["axle"], base=100, bev=0.6))
    put(st, pm["wheel"], IRON, shade(st, pm["wheel"], base=104, bev=2.0, bev_k=1.5), outline=0.8)
    put(st, pm["hub"], IRON, shade(st, pm["hub"], base=170, bev=0.8, bev_k=1.6))
    # Tools.
    put(st, pm["handle"], WOOD, shade(st, pm["handle"], base=140, bev=0.6, bev_k=1.4, terms=[(vgrain, 0.4)]),
        outline=0.6)
    put(st, pm["head"], IRON, shade(st, pm["head"], base=140, bev=1.0, bev_k=1.6), outline=0.6)

    # A lantern on the top crate: it lights the props round it.
    lx, ly = 291, base - 66
    glass = st.m()
    st.poly(glass, [(lx - 3.5, ly - 3), (lx + 3.5, ly - 3), (lx + 4.5, ly + 6), (lx - 4.5, ly + 6)])
    frame = st.m()
    st.poly(frame, [(lx - 5.5, ly - 3), (lx, ly - 8), (lx + 5.5, ly - 3)])
    st.rect(frame, lx - 5.5, ly + 6, lx + 5.5, ly + 8)
    st.line(frame, [(lx - 4.5, ly - 3), (lx - 5.2, ly + 6)], 0.8)
    st.line(frame, [(lx + 4.5, ly - 3), (lx + 5.2, ly + 6)], 0.8)
    st.line(frame, [(lx, ly - 8), (lx, ly - 11)], 0.8)

    # Light the whole layer: dim cool ambient, the lantern's warm pool, a soft key from the upper left.
    pool = radial(st, lx, ly + 20, 70, 50, 26)
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.25 + 0.75 * u))
    lt = light_rgb(st, (96, 92, 112), [(pool, LAMP, 0.85), (key, (60, 52, 44), 0.6)])
    st.img = light_mult(st.img, lt)
    gl = shade(st, glass, base=200, bev=1.0, bev_k=0.8)
    st.img.alpha_composite(material(glass, [(0, (120, 50, 10)), (128, (240, 150, 50)), (200, (255, 214, 120)),
                                            (255, (255, 246, 210))], gl))
    st.img.alpha_composite(material(frame, IRON, shade(st, frame, base=110, bev=0.7, bev_k=1.2)))
    st.img = add_light(st.img, mul(radial(st, lx, ly + 1, 2.5, 3.5, 1), st.img.getchannel("A")),
                       (255, 230, 170), 0.9)
    st.img = add_light(st.img, mul(radial(st, lx, ly + 1, 16, 14, 8), st.img.getchannel("A")), LAMP, 0.35)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- Deadmines: floor

RAIL_BACK = 31          # back rail head (stage 119)
RAIL_FRONT = 41         # front rail head (stage 129)
WALK_Y = 58             # plank walk starts (stage 146)


def walk_details(st, rows):
    """Wear on the plank walk, painted before the light pass: a lifted board, a broken one with a hole onto the
    dark below, a split board, two puddles, and rubble and ore chips scattered on the boards. `rows` are the
    board rows (y0, y1). Returns the puddles' reflections [(mask, colour, gain)] to add after the light pass."""
    W = st.W
    rnd = random.Random(902)
    hgrain = streaks(st, 903, vertical=False, density=2.6)
    dark = (6, 4, 3)

    # A board lifted at its right end: it rides up over the seam behind, its end grain shows, and the slot it
    # left is dark.
    y0, y1 = rows[4]
    x0, x1 = 96, 150
    slot = st.poly(st.m(), [(x0 + 6, y1 + 0.4), (x1 + 1.0, y1 - 2.6), (x1 + 1.0, y1 + 0.4)])
    st.rect(slot, x1 - 0.2, y0, x1 + 3.2, y1 + 0.4)
    st.img.alpha_composite(tinted(blur(slot, P(0.3)), dark, 0.92))
    lifted = st.poly(st.m(), [(x0, y0 + 0.2), (x1, y0 - 2.4), (x1 + 0.4, y1 - 2.6), (x0 + 0.2, y1 + 0.1)])
    st.img.alpha_composite(tinted(scale_l(blur(offset(lifted, P(1.8), P(1.0)), P(1.0)), 0.8), (0, 0, 0)))
    put(st, lifted, WOOD, shade(st, lifted, base=140, bev=0.5, bev_k=1.0, top=16, bottom=-12, y0=y0, y1=y1,
                                terms=[(hgrain, 0.9), st.grain(904, 7)]))
    front_edge = sub(lifted, offset(lifted, 0, -P(0.8)))
    st.img.alpha_composite(tinted(front_edge, dark, 0.7))
    back_edge = sub(lifted, offset(lifted, 0, P(0.6)))
    st.img.alpha_composite(tinted(back_edge, (200, 160, 110), 0.22))
    end = st.poly(st.m(), [(x1, y0 - 2.4), (x1 + 1.8, y0 - 1.6), (x1 + 2.2, y1 - 1.8), (x1 + 0.4, y1 - 2.6)])
    put(st, end, WOOD_DARK, shade(st, end, base=168, bev=0, top=10, bottom=-20, y0=y0, y1=y1))
    pegs = st.m()
    st.ellipse(pegs, x0 + 4.5, y0 + 3.2, 1.0, 0.7)
    st.ellipse(pegs, x0 + 4.5, y0 + 6.8, 1.0, 0.7)
    st.img.alpha_composite(tinted(pegs, (120, 110, 98), 0.55))
    holes = st.m()
    st.ellipse(holes, x1 - 4.5, y0 + 1.8, 0.8, 0.55)
    st.ellipse(holes, x1 - 4.2, y0 + 5.2, 0.8, 0.55)
    st.img.alpha_composite(tinted(holes, dark, 0.9))

    # A broken board: splintered ends round a hole onto the dark under the walk, a joist dimly across it, and
    # the thickness of the board behind on the hole's far side.
    y0, y1 = rows[5]
    hole = st.poly(st.m(), [(238, y0 + 0.3), (263, y0 + 0.3), (266.5, y0 + 2.6), (262.5, y0 + 5.2), (267.5, y0 + 7.6),
                            (263.5, y1 - 0.3), (240.5, y1 - 0.3), (236.5, y1 - 2.6), (240, y1 - 5.6),
                            (235, y0 + 3.6)])
    st.img.alpha_composite(tinted(hole, (2, 1, 1), 0.96))
    joist = mul(st.rect(st.m(), 255, y0 + 3.4, 259.5, y1), hole)
    put(st, joist, WOOD_DARK, shade(st, joist, base=56, bev=0.6, bev_k=1.0, top=-50, bottom=6, y0=y0, y1=y1))
    lip = mul(st.rect(st.m(), 236, y0 + 0.3, 268, y0 + 1.7), hole)
    put(st, lip, WOOD_DARK, shade(st, lip, base=118, bev=0))
    ends = sub(grow(hole, int(P(0.8))), hole)
    ends = mul(ends, st.rect(st.m(), 230, y0 + 1.5, 275, y1 + 0.5))
    st.img.alpha_composite(tinted(blur(ends, P(0.3)), (150, 112, 70), 0.25))
    splint = st.m()
    for p0, p1 in (((263.5, y0 + 3.4), (258.5, y0 + 4.4)), ((264, y0 + 8.4), (259.8, y0 + 9.2)),
                   ((237.5, y1 - 4.2), (242.5, y1 - 3.6))):
        st.line(splint, [p0, p1], 0.55)
    st.img.alpha_composite(tinted(splint, (96, 66, 38), 0.8))

    # A board split along its grain.
    y0, y1 = rows[6]
    split = st.m()
    st.line(split, jagged(rnd, [(404, y0 + 5.0), (474, y0 + 7.6)], rounds=4, amp=0.9), 1.0)
    st.line(split, [(440, y0 + 6.3), (453, y0 + 3.8)], 0.6)
    st.img.alpha_composite(tinted(blur(offset(split, 0, P(0.8)), P(0.3)), (170, 128, 80), 0.22))
    st.img.alpha_composite(tinted(split, dark, 0.92))

    # Puddles: still dark water over the boards, cool at the far edge where it catches the gallery.
    pud = st.m()
    for cx, cy, rx, ry in ((322, 112.2, 26, 3.6), (300, 113.0, 10, 2.4), (345, 111.4, 13, 2.8), (333, 114.8, 9, 1.8),
                           (478, 79.6, 11, 2.0), (467, 80.3, 5, 1.4)):
        st.ellipse(pud, cx, cy, rx, ry)
    pud = blur(pud, P(0.7))
    st.img.alpha_composite(tinted(pud, (5, 6, 10), 0.8))
    rim = mul(sub(pud, offset(pud, 0, P(0.9))), pud)
    st.img.alpha_composite(tinted(rim, (60, 74, 92), 0.25))

    # Rubble and ore chips, in a few drifts and scattered singles; bigger toward the front.
    rub, ore, glint = st.m(), st.m(), st.m()
    drifts = [(30, 70, 14, 3, 8), (186, 88, 18, 4, 9), (254, 107.5, 14, 2.5, 7), (395, 98, 20, 5, 10),
              (455, 66, 12, 2.5, 6), (130, 121, 16, 3, 6)]
    for cx, cy, sx, sy, n in drifts + [(W / 2, 92, W / 2, 30, 20)]:
        for _ in range(n):
            x = cx + rnd.uniform(-sx, sx)
            y = cy + rnd.uniform(-sy, sy)
            r = rnd.uniform(0.6, 1.5) * (0.75 + (y - WALK_Y) / 60)
            m = ore if rnd.random() < 0.35 else rub
            st.ellipse(m, x, y, r * rnd.uniform(1.0, 1.5), r * 0.75)
            if m is ore and rnd.random() < 0.3:
                st.ellipse(glint, x - r * 0.3, y - r * 0.3, 0.5, 0.4)
    for x, y, ln in ((250, 106.4, 4.2), (258, 108.2, 3.4), (244, 107.6, 2.8), (268, 106.2, 3.0)):
        st.line(rub, [(x, y), (x + ln, y + rnd.uniform(-0.8, 0.8))], 0.5)
    allr = ImageChops.lighter(rub, ore)
    st.img.alpha_composite(tinted(scale_l(blur(offset(allr, P(0.3), P(0.5)), P(0.6)), 0.5), (0, 0, 0)))
    put(st, rub, DIRT, shade(st, rub, base=146, bev=0.8, bev_k=1.4, top=-36, y0=WALK_Y, y1=100, terms=[st.grain(905, 12)]))
    put(st, ore, ORE, shade(st, ore, base=124, bev=0.6, bev_k=1.6, top=-36, y0=WALK_Y, y1=100, terms=[st.grain(906, 12)]))
    st.img.alpha_composite(tinted(glint, (255, 214, 120), 0.3))

    # The puddles' reflections: a lantern's warm streak broken by ripples, and a cool glint of the cove light.
    warm, cool = st.m(), st.m()
    for cx, cy, rx, ry in ((314, 111.6, 6.0, 0.6), (323.5, 112.4, 3.2, 0.5), (309, 112.9, 2.0, 0.4),
                           (481, 79.2, 3.4, 0.5)):
        st.ellipse(warm, cx, cy, rx, ry)
    st.ellipse(cool, 341, 112.2, 4.0, 0.5)
    st.ellipse(cool, 470, 80.4, 2.0, 0.4)
    return [(mul(blur(warm, P(0.5)), pud), LAMP, 0.32), (mul(blur(warm, P(2.5)), pud), LAMP, 0.18),
            (mul(blur(cool, P(0.5)), pud), MOON, 0.14)]


def make_deadmines_floor():
    st = Strip(512, 128)
    W = st.W
    # The opaque ground under everything, with a ragged rubble lip at the back.
    g = ground_mask(st, 801, FLOOR_LIP, amp=2.0)
    dirt_n = st.noise(48, 6, 802, octaves=3, amp=0.9)
    stones = pebbles(st, 803, 320, FLOOR_LIP, WALK_Y, 0.8, 2.0)
    sh = shade(st, g, base=106, bev=2.0, bev_k=1.0, top=16, bottom=-8, y0=FLOOR_LIP, y1=WALK_Y,
               terms=[(dirt_n, 0.8), st.grain(804, 9), (bevel(stones, P(0.8), 1.5), 0.9)])
    put(st, g, DIRT, sh, shadow=(0, -2, 3, 0.7))
    # Sleepers: 16 per tile, lying flat across the track. Seen low, each is a short tapered strip (narrow at the
    # back, wide in front) with a dark end-grain face at its front end, bedded in lighter ballast that spills
    # over its edges.
    ties = st.m()
    ends = st.m()
    rnd = random.Random(805)
    t0, t1 = RAIL_BACK - 3.5, RAIL_FRONT + 6.5
    for k in range(16):
        x = k * W / 16 + rnd.uniform(-1.2, 1.2)
        st.poly(ties, [(x - 4.5, t0), (x + 4.5, t0), (x + 7.0, t1), (x - 7.0, t1)])
        st.poly(ends, [(x - 7.0, t1), (x + 7.0, t1), (x + 7.0, t1 + 2.2), (x - 7.0, t1 + 2.2)])
    ballast = pebbles(st, 815, 170, t0 - 1, t1 + 3, 0.7, 1.4)
    st.img.alpha_composite(tinted(scale_l(blur(offset(ties, P(0.4), P(1.0)), P(1.2)), 0.8), (0, 0, 0)))
    vgrain = streaks(st, 806, vertical=True, density=2.0)
    put(st, ends, WOOD_DARK, shade(st, ends, base=70, bev=0.4, bev_k=1.0, terms=[st.grain(809, 10)]))
    put(st, ties, WOOD_DARK, shade(st, ties, base=100, bev=0.7, bev_k=0.9, top=10, bottom=-8, y0=t0, y1=t1,
                                   terms=[(vgrain, 0.8), st.grain(807, 10)]))
    # Ballast between the sleepers and over their edges: lighter grey stones.
    loose = mul(ballast, invert_l(grow(ties, -P(1.2))))
    put(st, loose, DIRT, shade(st, loose, base=134, bev=0.7, bev_k=1.4, terms=[st.grain(817, 12)]))
    # Rails: base plates, a dark web with its shadow, and a worn bright head.
    for y, t in ((RAIL_BACK, 1.8), (RAIL_FRONT, 2.6)):
        web = st.m()
        st.rect(web, -2, y, W + 2, y + t * 1.5)
        st.img.alpha_composite(tinted(scale_l(blur(offset(web, 0, P(1.5)), P(1.2)), 0.9), (0, 0, 0)))
        plates = st.m()
        for k in range(16):
            x = k * W / 16
            st.rect(plates, x - 4.5, y + t * 1.5 - 0.6, x + 4.5, y + t * 1.5 + 1.2)
            st.ellipse(plates, x - 3.2, y + t * 1.5 + 0.3, 0.9, 0.9)
        put(st, plates, IRON, shade(st, plates, base=96, bev=0.5, bev_k=1.2))
        put(st, web, IRON, shade(st, web, base=92, bev=0, top=24, bottom=-40, y0=y, y1=y + t * 1.5,
                                 terms=[(st.noise(30, 2, 808 + y, 2, 0.6), 0.5)]))
        head = st.m()
        st.rect(head, -2, y, W + 2, y + t * 0.5)
        put(st, head, IRON, shade(st, head, base=184, bev=0, terms=[(st.noise(24, 1, 810 + y, 2, 0.9), 0.7)]))
    # The plank walk in front of the track: boards laid along it, seen from above at a slant, so each board is
    # wider than the one behind it. Boards are flat: the light only catches the back edge of each seam. Butt
    # joints are staggered, with a pair of nails each side.
    edge = st.m()
    st.rect(edge, -2, WALK_Y - 3, W + 2, WALK_Y + 1)
    st.img.alpha_composite(tinted(scale_l(blur(offset(edge, 0, P(-1.5)), P(2.0)), 0.7), (0, 0, 0)))
    hgrain = streaks(st, 811, vertical=False, density=2.6)
    put(st, edge, WOOD_DARK, shade(st, edge, base=134, bev=0.9, bev_k=1.2, top=30, bottom=-34, y0=WALK_Y - 3,
                                   y1=WALK_Y + 1, terms=[(hgrain, 0.8)]))
    boards = st.m()
    st.rect(boards, -2, WALK_Y + 1, W + 2, 132)
    gaps = st.m()
    lips = st.m()
    nails = st.m()
    tones = st.m()
    rnd = random.Random(812)
    y = WALK_Y + 1
    r = 0
    rows = []
    while y < 128:
        h = 4.6 * 1.2 ** r
        y1 = y + h
        rows.append((y, y1))
        st.line(gaps, [(-2, y1), (W + 2, y1)], 0.35 + 0.09 * h)
        st.rect(lips, -2, y1 + 0.2 + 0.05 * h, W + 2, y1 + 0.6 + 0.12 * h)
        nj = 2 + (r % 2)
        start = rnd.uniform(0, W / nj)
        for j in range(nj):
            jx = start + j * W / nj + rnd.uniform(-30, 30)
            st.line(gaps, [(jx, y), (jx - 0.08 * h, y1)], 0.3 + 0.08 * h)
            for nx in (jx - 0.5 * h, jx + 0.5 * h):
                st.ellipse(nails, nx, y + h * 0.32, 0.12 * h, 0.08 * h)
                st.ellipse(nails, nx, y + h * 0.70, 0.12 * h, 0.08 * h)
            t = int(clamp(128 + rnd.uniform(-22, 22), 1, 255))
            nxt = start + (j + 1) * W / nj + rnd.uniform(-30, 30)
            st.rect(tones, jx, y, nxt, y1, fill=t)
        y = y1
        r += 1
    wear = st.noise(36, 8, 813, octaves=3, amp=0.9)
    sh = shade(st, boards, base=120, bev=0, terms=[(hgrain, 0.9), (wear, 0.6), st.grain(814, 7)])
    sh = add_signed(sh, tones.point(lambda v: v if v else 128), 0.8)
    put(st, boards, WOOD, sh)
    st.img.alpha_composite(tinted(blur(lips, P(0.3)), (200, 160, 110), 0.16))
    st.img.alpha_composite(tinted(blur(gaps, P(0.25)), (8, 5, 2), 0.92))
    st.img.alpha_composite(tinted(nails, (120, 110, 98), 0.6))
    glints = walk_details(st, rows)

    # Lighting: a dim ambient, a soft overhead key on the track, and the front falling into shadow so the
    # intents and chips stay readable.
    key = profile_v(st.size, P(FLOOR_LIP), P(128), lambda u: 255 * (1 - u) ** 1.2)
    lt = light_rgb(st, (86, 80, 94), [(key, (140, 120, 98), 0.95)])
    st.img = light_mult(st.img, lt)
    front = profile_v(st.size, P(WALK_Y), P(128), lambda u: 255 * u ** 1.1)
    a = st.img.getchannel("A")
    st.img.alpha_composite(tinted(mul(front, a), (4, 3, 6), 0.62))
    # The puddles' reflections go on last, so the front shadow does not swallow them.
    for m, col, k in glints:
        st.img = add_light(st.img, m, col, k)
    return st.finish(transparent=True)



JOBS = [
    ("deadmines_far", make_deadmines_far),
    ("deadmines_mid", make_deadmines_mid),
    ("deadmines_floor", make_deadmines_floor),
]
