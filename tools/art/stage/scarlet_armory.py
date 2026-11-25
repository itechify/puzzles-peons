"""The Scarlet Monastery's Armory (#85): Herod's training hall, cold grey stone and heavy timber, the Crusade's arms on
every wall and the forge burning red.

Layer                 Size      y    Speed  Contents
scarlet_armory_far    1024x128   0   0.25   opaque: grey granite ashlar under heavy timber beams with corbels and
                                            hanging chains, the forge (x 140, floor 1's landmark): a stone hood over a
                                            round-arched hearth of glowing coals with a red glow on the wall; wall
                                            displays of heater shields with the gold sunburst, crossed swords and
                                            racks of halberds and swords; two arrow slits with cold light; torches in
                                            brackets. Its bottom rows hide behind mid.
scarlet_armory_mid    1024x128   0   0.6    transparent: a Scarlet banner, armour stands in crimson tabards with a
                                            halberd, straw training dummies (one helmeted), a weapon rack, an anvil
                                            with its hammer, a grindstone, crates with shields leant on them, a barrel
                                            of spears, chains with hooks hanging from the dark, on a strip of worn
                                            stone (y 104+).
scarlet_armory_floor   512x128  88   1.0    transparent rows 0..20, then a kerb and worn grey flagstones, a sparring
                                            ring's chalk line scuffed half away, boot scuffs, straw blown across the
                                            stones, iron filings near the back; the front darkens where the intents sit.
"""

from stage.scarlet_kit import *  # noqa: F401,F403
from stage.scarlet_kit import P, Strip  # noqa: F401
from stage.proving_grounds import dummy, rack
from stage.shadowfang import armour
from stage.stockade import STRAW, chain, fire, paint_fire

SEED = 8530

GRANITE = [(0, (4, 5, 6)), (50, (19, 20, 22)), (100, (42, 44, 47)), (128, (60, 62, 65)), (165, (86, 88, 90)),
           (205, (122, 123, 124)), (240, (164, 164, 162)), (255, (204, 202, 198))]
BRICK = [(0, (10, 4, 3)), (60, (40, 16, 10)), (128, (82, 36, 22)), (200, (130, 70, 44)), (255, (180, 120, 80))]
FORGE = (255, 96, 30)
EMBER = (255, 150, 60)
SLIT = (110, 140, 190)
TORCH = (255, 128, 56)


def sx(k):
    return SEED + k


def heater(st, field, rim, sun, cx, cy, w, h, emblem=True):
    """A heater shield (flat top, curved sides to a point): a steel rim round a crimson field with the sunburst."""
    def outline(inset):
        pts = [(cx - w / 2 + inset, cy - h / 2 + inset), (cx + w / 2 - inset, cy - h / 2 + inset)]
        for i in range(1, 9):
            u = i / 8
            pts.append((cx + (w / 2 - inset) * math.cos(u * math.pi / 2) ** 0.7, cy - h / 2 + inset + (h - inset * 2.2) * u))
        for i in range(8, 0, -1):
            u = i / 8
            pts.append((cx - (w / 2 - inset) * math.cos(u * math.pi / 2) ** 0.7, cy - h / 2 + inset + (h - inset * 2.2) * u))
        return pts
    st.poly(rim, outline(0))
    st.poly(field, outline(1.2))
    if emblem:
        sunburst(st, sun, cx, cy - h * 0.08, w * 0.28, rays=10)


def paint_shields(st, sm, seed, gain=1.0):
    rimm = sub(sm["rim"], sm["field"])
    drop(st, sm["rim"], 1.5, 1.8, 1.6, 0.85)
    put(st, rimm, STEEL, shade(st, rimm, base=int(118 * gain), bev=0.5, bev_k=1.6))
    dent = st.noise(60, 10, seed, octaves=2, amp=0.8)
    put(st, sm["field"], CRIMSON, shade(st, sm["field"], base=int(104 * gain), bev=2.2, bev_k=1.0,
                                        terms=[(dent, 0.5), st.grain(seed + 1, 6)]))
    sun = mul(sm["sun"], sm["field"])
    put(st, sun, GOLD, shade(st, sun, base=int(108 * gain), bev=0.6, bev_k=1.4))


# ---------------------------------------------------------------- far

FORGE_X = 140
TORCHES = [392, 812]
SLITS = [560, 950]
BEAM_Y = 12


def make_scarlet_armory_far():
    st = Strip(1024, 128)
    W = st.W
    rnd = random.Random(sx(1))
    # Rough granite ashlar: big blocks, irregular courses.
    edges = [8, 20.5, 31, 44, 55.5, 68, 79, 92, 103.5, 116, 128, 140]
    blocks, tone = courses(st, edges, 1.4, 3.0, sx(2), gap=1.0, tone_amp=26)
    blocks = worn(st, blocks, sx(3), r=1.1, k=0.9)
    chisel = st.noise(150, 20, sx(4), octaves=3, amp=1.2)
    big = st.noise(10, 3, sx(5), octaves=2, amp=0.9)
    st.img = material(st.m(255), MORTAR, shade(st, st.m(255), base=128, bev=0, terms=[(big, 0.6), st.grain(sx(6), 10)]))
    st.img.alpha_composite(material(blocks, GRANITE, shade(st, blocks, base=116, bev=1.8, bev_k=1.6,
                                                           terms=[(tone, 0.8), (bevel(chisel, P(0.8), 1.0), 0.5),
                                                                  (big, 0.6), st.grain(sx(7), 8)])))
    cr, cr_lip = cracks(st, sx(8), 16, 0, W, 20, 100)
    st.img.alpha_composite(tinted(mul(cr, blocks), (3, 3, 4), 0.7))

    # Arrow slits with cold light in deep splayed reveals.
    reveal, slit = st.m(), st.m()
    for x in SLITS:
        st.poly(reveal, [(x - 8, 34), (x + 8, 34), (x + 8, 82), (x - 8, 82)])
        st.poly(reveal, lancet(x - 8, x + 8, 34, 24, 35))
        st.rect(slit, x - 1.6, 30, x + 1.6, 78)
    drop(st, reveal, 1.5, 1.5, 2, 0.7)
    st.img.alpha_composite(tinted(reveal, (16, 17, 20), 0.95))
    st.img.alpha_composite(material(sub(reveal, grow(slit, P(2))), GRANITE,
                                    shade(st, reveal, base=72, bev=2.5, bev_k=1.4, light=(0.8, -0.4))))
    st.img.alpha_composite(tinted(slit, (52, 66, 92), 0.95))

    # Wall displays: shields with crossed swords behind them, and racks of halberds and swords on pegs.
    sm = {k: st.m() for k in ("field", "rim", "sun")}
    wm = {k: st.m() for k in ("blade", "hilt", "haft", "head", "peg")}
    for cx, cy in ((300, 46), (346, 42), (392 + 52, 46)):
        for d in (-1, 1):
            st.line(wm["blade"], [(cx - d * 15, cy + 18), (cx + d * 13, cy - 16)], 1.4)
            st.line(wm["hilt"], [(cx - d * 15, cy + 18), (cx - d * 17.5, cy + 21)], 1.3)
            st.line(wm["hilt"], [(cx - d * 17, cy + 15.5), (cx - d * 12.5, cy + 19.5)], 1.0)
        heater(st, sm["field"], sm["rim"], sm["sun"], cx, cy, 20, 24)
    for cx, cy in ((660, 44), (884, 40), (1004, 44)):
        heater(st, sm["field"], sm["rim"], sm["sun"], cx, cy, 18, 22)
    # A halberd rack (x 470..540) and a sword rack (x 720..800): a pegged rail, the arms standing on a shelf.
    for x0, x1, kind in ((480, 540, "halberd"), (712, 800, "sword"), (232, 262, "spear")):
        st.rect(wm["peg"], x0 - 3, 40, x1 + 3, 43)
        st.rect(wm["peg"], x0 - 3, 96, x1 + 3, 99)
        n = int((x1 - x0) / (10 if kind != "sword" else 8)) + 1
        for i in range(n):
            x = x0 + (x1 - x0) * i / max(1, n - 1)
            if kind == "sword":
                st.line(wm["blade"], [(x, 94), (x, 56)], 1.6)
                st.poly(wm["blade"], [(x - 0.8, 56), (x, 53), (x + 0.8, 56)])
                st.rect(wm["hilt"], x - 3, 93.5, x + 3, 95)
                st.line(wm["hilt"], [(x, 95), (x, 99)], 1.1)
            else:
                st.line(wm["haft"], [(x, 96), (x, 26)], 1.2)
                if kind == "halberd":
                    st.poly(wm["head"], [(x + 0.6, 34), (x + 6, 31), (x + 7, 37), (x + 6, 41), (x + 0.6, 39)])
                    st.poly(wm["head"], [(x - 0.6, 34), (x - 3.4, 36), (x - 0.6, 38)])
                st.poly(wm["head"], [(x - 1.2, 27), (x, 20), (x + 1.2, 27)])
    drop(st, mask_union(wm["blade"], wm["haft"], wm["head"]), 1.8, 1.6, 1.6, 0.8)
    put(st, wm["peg"], WOOD_DARK, shade(st, wm["peg"], base=124, bev=0.8, bev_k=1.4))
    put(st, wm["haft"], WOOD, shade(st, wm["haft"], base=110, bev=0.5, bev_k=1.2))
    put(st, wm["blade"], STEEL, shade(st, wm["blade"], base=124, bev=0.6, bev_k=1.6), outline=0.3, outline_col=(4, 4, 6))
    put(st, wm["head"], STEEL, shade(st, wm["head"], base=130, bev=0.6, bev_k=1.6), outline=0.3, outline_col=(4, 4, 6))
    put(st, wm["hilt"], GOLD, shade(st, wm["hilt"], base=100, bev=0.4, bev_k=1.4))
    paint_shields(st, sm, sx(9))

    # The forge: a stone hood rising into the beams over a round-arched hearth of brick and coals.
    hood, hearth, mouth, coals = st.m(), st.m(), st.m(), st.m()
    fx = FORGE_X
    st.poly(hood, [(fx - 22, -2), (fx + 22, -2), (fx + 24, 48), (fx + 40, 64), (fx - 40, 64), (fx - 24, 48)])
    st.rect(hearth, fx - 40, 62, fx + 40, 130)
    st.poly(mouth, [(fx - 24, 130), (fx - 24, 84)] + [(fx + math.cos(math.pi - math.pi * i / 16) * 24,
                                                         84 - math.sin(math.pi * i / 16) * 16) for i in range(1, 16)]
            + [(fx + 24, 84), (fx + 24, 130)])
    hood_all = mask_union(hood, hearth)
    drop(st, hood_all, 3, 2, 4, 0.85)
    hn = st.noise(60, 14, sx(10), octaves=3, amp=0.9)
    hb, ht = courses(st, [-2 + 9 * k for k in range(16)], 1.0, 2.0, sx(11), gap=0.9, tone_amp=22)
    hb = mul(hb, hood_all)
    st.img.alpha_composite(material(hood_all, MORTAR, flat(st.size, 100)))
    put(st, hb, GRANITE, shade(st, hb, base=124, bev=1.3, bev_k=1.5, terms=[(ht, 0.7), (hn, 0.5)]))
    st.img.alpha_composite(tinted(mul(profile_v(st.size, 0, P(60), lambda u: 255 * (1 - u)), hood), (6, 4, 3), 0.5))
    mantel = st.rect(st.m(), fx - 44, 61, fx + 44, 65.5)
    put(st, mantel, GRANITE, shade(st, mantel, base=140, bev=0.8, bev_k=1.5, top=20, bottom=-30, y0=61, y1=65.5))
    vous = st.m()
    for i in range(1, 14):
        a = math.pi - math.pi * i / 14
        st.line(vous, [(fx + math.cos(a) * 24, 84 - math.sin(a) * 16), (fx + math.cos(a) * 30, 84 - math.sin(a) * 21)],
                0.6)
    arch_ring = sub(st.poly(st.m(), [(fx - 30, 130), (fx - 30, 84)] + [(fx + math.cos(math.pi - math.pi * i / 16) * 30,
                                                                         84 - math.sin(math.pi * i / 16) * 21)
                                                                        for i in range(1, 16)] + [(fx + 30, 84),
                                                                                                   (fx + 30, 130)]),
                    mouth)
    put(st, arch_ring, GRANITE, shade(st, arch_ring, base=132, bev=1.0, bev_k=1.5, terms=[(hn, 0.4)]))
    st.img.alpha_composite(tinted(mul(vous, arch_ring), (6, 5, 5), 0.7))
    # Inside: soot-black brick, then the coal bed.
    bricks = st.m()
    for r in range(10):
        y = 70 + r * 4
        off = 3 if r % 2 else 0
        for k in range(-6, 7):
            st.rect(bricks, fx + k * 7 + off - 3, y + 0.4, fx + k * 7 + off + 3, y + 3.6)
    bricks = mul(bricks, mouth)
    st.img.alpha_composite(tinted(mouth, (8, 4, 3)))
    put(st, bricks, BRICK, shade(st, bricks, base=70, bev=0.4, bev_k=1.0,
                                 terms=[profile_v(st.size, P(70), P(110), lambda u: 128 - 50 + 100 * u)]))
    for _ in range(46):
        st.ellipse(coals, fx + rnd.uniform(-21, 21), rnd.uniform(98, 106), rnd.uniform(1.4, 3), rnd.uniform(1, 2))
    coals = mul(coals, mouth)
    st.img.alpha_composite(tinted(coals, (40, 10, 4)))
    hot = mul(blur(sub(coals, grow(coals, -P(0.6))), P(0.4)), coals)
    st.img = add_light(st.img, hot, FORGE, 0.6)
    st.img = add_light(st.img, mul(radial(st, fx, 102, 18, 5, 4), coals), EMBER, 0.55)
    flames_o, flames_c = st.m(), st.m()
    frnd = random.Random(sx(12))
    for x in (fx - 12, fx, fx + 11):
        fire(st, flames_o, flames_c, x, 101, rnd.uniform(9, 13), 8, frnd)
    st.img.alpha_composite(tinted(blur(mul(flames_o, mouth), P(0.5)), (180, 52, 14), 0.8))
    st.img.alpha_composite(tinted(blur(mul(flames_c, mouth), P(0.6)), (250, 150, 60), 0.75))

    # Torches in brackets.
    br = st.m()
    for tx in TORCHES:
        st.rect(br, tx - 3, 62, tx + 3, 66)
        st.line(br, [(tx, 64), (tx, 54)], 1.4)
        st.poly(br, [(tx - 3.2, 54), (tx + 3.2, 54), (tx + 2, 58), (tx - 2, 58)])

    # Timber: a heavy beam along the top on stone corbels, joists over it, chains hanging with hooks.
    beam = st.rect(st.m(), -2, BEAM_Y - 4, W + 2, BEAM_Y + 4)
    joists = st.m()
    for k in range(32):
        x = k * 32 + 10
        st.rect(joists, x - 3, -2, x + 3, BEAM_Y - 4)
    corb = st.m()
    for k in range(8):
        x = k * 128 + 74
        st.poly(corb, [(x - 7, BEAM_Y + 4), (x + 7, BEAM_Y + 4), (x + 4, BEAM_Y + 12), (x - 4, BEAM_Y + 12)])
    hg = streaks(st, sx(13), vertical=False, density=1.4)
    drop(st, beam, 0, 3, 3, 0.9)
    put(st, joists, WOOD_DARK, shade(st, joists, base=86, bev=0.8, bev_k=1.4))
    put(st, beam, WOOD_DARK, shade(st, beam, base=118, bev=1.0, bev_k=1.4, top=16, bottom=-24, y0=BEAM_Y - 4,
                                   y1=BEAM_Y + 4, terms=[(hg, 0.7)]))
    put(st, corb, GRANITE, shade(st, corb, base=120, bev=0.8, bev_k=1.5))
    ch = st.m()
    for x, y1 in ((236, 34), (590, 44), (602, 30), (770, 38), (996, 32)):
        chain(st, ch, x, BEAM_Y + 4, y1)
        st.line(ch, [(x, y1), (x, y1 + 3), (x + 2.4, y1 + 5), (x + 3.6, y1 + 3)], 0.8)
    put(st, ch, IRON, shade(st, ch, base=118, bev=0.5, bev_k=1.4))

    # Light: a cold grey ambient, the forge's red over its end of the hall, warm torch pools, cold light at the slits.
    pools = [(radial(st, fx, 96, 84, 56, 36), FORGE, 0.75), (radial(st, fx, 100, 44, 26, 18), EMBER, 0.4)]
    for tx in TORCHES:
        pools.append((radial(st, tx, 60, 64, 50, 28), TORCH, 0.6))
    for x in SLITS:
        pools.append((radial(st, x + 6, 70, 24, 40, 16), SLIT, 0.4))
    keep = st.img.copy()
    st.img = light_mult(st.img, light_rgb(st, (118, 122, 136), pools))
    keep.putalpha(mask_union(mul(coals, mouth), slit))
    st.img.alpha_composite(keep)
    put(st, br, IRON, shade(st, br, base=110, bev=0.6, bev_k=1.4))
    fo, fc = st.m(), st.m()
    for tx in TORCHES:
        fire(st, fo, fc, tx, 53, 11, 6, frnd)
    paint_fire(st, fo, fc)
    st.img = add_light(st.img, mul(radial(st, fx, 70, 60, 24, 20), sub(hood_all, mouth)), FORGE, 0.12)
    top = profile_v(st.size, 0, P(24), lambda u: 255 * (1 - u) ** 1.3)
    st.img.alpha_composite(tinted(top, (2, 2, 2), 0.7))
    low = profile_v(st.size, P(80), P(128), lambda u: 255 * u)
    st.img.alpha_composite(tinted(low, (3, 3, 4), 0.35))
    return st.finish(transparent=False)


# ---------------------------------------------------------------- mid

GROUND_Y = 104


def anvil(st, m, x, base):
    """An anvil on a wooden block, a hammer resting on it."""
    st.poly(m["block"], [(x - 7, base), (x + 7, base), (x + 6, base - 10), (x - 6, base - 10)])
    st.poly(m["metal"], [(x - 4, base - 10), (x + 4, base - 10), (x + 3, base - 14), (x - 3, base - 14)])
    st.poly(m["metal"], [(x - 9, base - 14), (x + 8, base - 14), (x + 8, base - 18), (x - 6, base - 18), (x - 14, base - 16.5)])
    st.line(m["haft"], [(x - 2, base - 18.5), (x + 9, base - 22)], 1.2)
    st.rect(m["metal"], x - 4, base - 21, x, base - 18)


def grindstone(st, m, x, base):
    st.line(m["block"], [(x - 9, base), (x - 4, base - 14)], 2.0)
    st.line(m["block"], [(x + 9, base), (x + 4, base - 14)], 2.0)
    st.rect(m["block"], x - 9, base - 5, x + 9, base - 3.6)
    st.ellipse(m["stone"], x, base - 15, 9, 9)
    st.ellipse(m["hub"], x, base - 15, 1.6, 1.6)
    st.line(m["haft"], [(x, base - 15), (x + 12, base - 15), (x + 12, base - 20)], 1.0)


def armour_stand(st, am, tm, x, base):
    """Shadowfang's suit of plate, in a crimson Crusade tabard with the gold sunburst."""
    armour(st, am, x, base)
    st.poly(tm["tabard"], [(x - 8, base - 48), (x + 8, base - 48), (x + 9.5, base - 20), (x + 3, base - 18),
                           (x, base - 21), (x - 3, base - 18), (x - 9.5, base - 20)])
    sunburst(st, tm["sun"], x, base - 39, 4.6, rays=10)
    st.rect(tm["belt"], x - 9, base - 33.5, x + 9, base - 31.5)


def make_scarlet_armory_mid():
    st = Strip(1024, 128)
    rnd = random.Random(sx(100))
    g = ground_mask(st, sx(101), GROUND_Y, amp=1.0)
    slabs, tone = courses(st, [GROUND_Y - 2, GROUND_Y + 6, GROUND_Y + 15, GROUND_Y + 26], 2.0, 4.0, sx(102),
                          gap=0.9, tone_amp=22)
    slabs = mul(worn(st, slabs, sx(103), r=0.8, k=0.8), g)
    st.img.alpha_composite(tinted(blur(offset(g, 0, P(-1.5)), P(3)), (0, 0, 0), 0.6))
    put(st, g, MORTAR, shade(st, g, base=110, bev=0, terms=[st.grain(sx(104), 8)]))
    gn = st.noise(60, 4, sx(105), octaves=3, amp=0.9)
    put(st, slabs, GRANITE, shade(st, slabs, base=104, bev=1.0, bev_k=1.0, top=10, bottom=-40, y0=GROUND_Y - 2, y1=128,
                                  terms=[(tone, 0.8), (gn, 0.7), st.grain(sx(106), 8)]))

    bm = {k: st.m() for k in BANNER_KEYS}
    scarlet_banner(st, bm, 560, 0, 28, 58, sx(110), tatter=0.0, point=False)

    base = GROUND_Y + 6
    am = {k: st.m() for k in ("plinth", "plate", "joint", "slits", "shaft", "blade")}
    tm = {k: st.m() for k in ("tabard", "sun", "belt")}
    armour_stand(st, am, tm, 92, base)
    armour_stand(st, am, tm, 680, base + 1)
    dm = {k: st.m() for k in ("post", "arm", "straw", "rope", "helm")}
    dummy(st, dm, 340, base + 1, lean=2.0, helmet=True)
    dummy(st, dm, 860, base, lean=-1.5)
    rm = {k: st.m() for k in ("frame", "shaft", "steel", "guard", "grip")}
    rack(st, rm, 470, base, 40, ["spear", "sword", "spear", "sword", "spear"], rnd)
    km = {k: st.m() for k in ("block", "metal", "haft", "stone", "hub")}
    anvil(st, km, 212, base + 1)
    grindstone(st, km, 960, base)
    cm = {k: st.m() for k in ("body", "frame", "gaps", "nails", "barrel", "hoops", "lid")}
    crate(st, cm, 560, base, 26, 20)
    crate(st, cm, 586, base + 1, 22, 16)
    crate(st, cm, 776, base, 24, 22)
    barrel(st, cm, 250, base + 1, 16, 20)
    # Spears standing in the barrel.
    for dx, tilt in ((-4, -3), (0, 1), (4, 4)):
        st.line(rm["shaft"], [(258 + dx, base - 14), (258 + dx + tilt, base - 44)], 1.0)
        st.poly(rm["steel"], [(258 + dx + tilt - 1.3, base - 43), (258 + dx + tilt, base - 49),
                              (258 + dx + tilt + 1.3, base - 43)])
    # Shields leaning on the crates.
    sm = {k: st.m() for k in ("field", "rim", "sun")}
    heater(st, sm["field"], sm["rim"], sm["sun"], 552, base - 10, 16, 20)
    heater(st, sm["field"], sm["rim"], sm["sun"], 800, base - 10, 15, 19)
    # Chains with hooks from the dark.
    ch = st.m()
    for x, y1 in ((150, 40), (420, 30), (740, 46), (1000, 36)):
        chain(st, ch, x, -2, y1, link=2.6)
        st.line(ch, [(x, y1), (x, y1 + 4), (x + 3, y1 + 6.5), (x + 4.5, y1 + 4)], 1.0)

    solid = mask_union(am["plinth"], am["plate"], dm["post"], dm["straw"], rm["frame"], km["block"], km["metal"],
                       cm["body"], cm["barrel"], km["stone"])
    foot = mul(solid, profile_v(st.size, P(base - 14), P(base + 2), lambda u: 255 * u))
    drop(st, foot, 3, 1, 3.5, 0.9)
    drop(st, mask_union(am["plate"], dm["straw"]), 4, 1.5, 3, 0.4)

    vgrain = streaks(st, sx(130), vertical=True, density=1.6)
    hgrain = streaks(st, sx(131), vertical=False, density=1.6)
    rust = st.noise(80, 6, sx(132), octaves=3, amp=0.9)
    put(st, am["plinth"], WOOD_DARK, shade(st, am["plinth"], base=120, bev=1.0, bev_k=1.4, terms=[(hgrain, 0.6)]),
        outline=0.5)
    put(st, am["shaft"], WOOD_DARK, shade(st, am["shaft"], base=124, bev=0.5, bev_k=1.2), outline=0.5)
    put(st, am["plate"], STEEL, shade(st, am["plate"], base=122, bev=1.8, bev_k=1.8, light=(-0.7, -0.7),
                                      terms=[(rust, 0.3), st.grain(sx(133), 6)]), outline=0.7, outline_col=(3, 3, 5))
    put(st, am["joint"], STEEL, shade(st, am["joint"], base=104, bev=0.9, bev_k=1.6), outline=0.4)
    st.img.alpha_composite(tinted(am["slits"], (2, 2, 3), 0.9))
    put(st, am["blade"], STEEL, shade(st, am["blade"], base=140, bev=0.8, bev_k=1.8), outline=0.5)
    fold = folds_l(st, 3.6)
    put(st, tm["tabard"], CRIMSON, shade(st, tm["tabard"], base=112, bev=0.8, bev_k=1.2, terms=[(fold, 0.5)]),
        outline=0.5, outline_col=(12, 2, 3))
    put(st, mul(tm["sun"], tm["tabard"]), GOLD, shade(st, tm["sun"], base=108, bev=0.5, bev_k=1.3))
    put(st, mul(tm["belt"], tm["tabard"]), LEATHER, shade(st, tm["belt"], base=118, bev=0.4, bev_k=1.2))
    put(st, dm["post"], WOOD_DARK, shade(st, dm["post"], base=118, bev=1.0, bev_k=1.4, terms=[(vgrain, 0.6)]),
        outline=0.6)
    put(st, dm["arm"], WOOD_DARK, shade(st, dm["arm"], base=128, bev=0.8, bev_k=1.4), outline=0.5)
    put(st, dm["straw"], STRAW, shade(st, dm["straw"], base=104, bev=2.0, bev_k=1.2,
                                      terms=[st.noise(120, 40, sx(134), octaves=2, amp=1.2)]), outline=0.6,
        outline_col=(10, 7, 2))
    put(st, dm["rope"], LEATHER, shade(st, dm["rope"], base=118, bev=0.3, bev_k=1.0))
    put(st, dm["helm"], STEEL, shade(st, dm["helm"], base=120, bev=0.8, bev_k=1.6), outline=0.5)
    put(st, rm["frame"], WOOD_DARK, shade(st, rm["frame"], base=126, bev=1.0, bev_k=1.4, terms=[(vgrain, 0.6)]),
        outline=0.5)
    put(st, rm["shaft"], WOOD, shade(st, rm["shaft"], base=120, bev=0.5, bev_k=1.2), outline=0.4)
    put(st, rm["steel"], STEEL, shade(st, rm["steel"], base=136, bev=0.6, bev_k=1.6), outline=0.4)
    put(st, rm["guard"], GOLD, shade(st, rm["guard"], base=100, bev=0.4, bev_k=1.4))
    put(st, rm["grip"], LEATHER, shade(st, rm["grip"], base=120, bev=0.3, bev_k=1.2))
    put(st, cm["body"], WOOD, shade(st, cm["body"], base=110, bev=1.2, bev_k=1.0, terms=[(hgrain, 0.8)]),
        outline=0.8, outline_col=(8, 5, 2))
    st.img.alpha_composite(tinted(cm["gaps"], (14, 8, 4), 0.85))
    put(st, cm["frame"], WOOD_DARK, shade(st, cm["frame"], base=128, bev=1.0, bev_k=1.4, terms=[(vgrain, 0.7)]))
    st.img.alpha_composite(tinted(cm["nails"], (120, 112, 104), 0.7))
    put(st, cm["barrel"], WOOD, shade(st, cm["barrel"], base=108, bev=3.0, bev_k=1.2, terms=[(vgrain, 0.7)]),
        outline=0.8, outline_col=(8, 5, 2))
    put(st, cm["hoops"], IRON, shade(st, cm["hoops"], base=124, bev=0.8, bev_k=1.6, terms=[(rust, 0.4)]))
    put(st, cm["lid"], WOOD_DARK, shade(st, cm["lid"], base=80, bev=0.6, bev_k=1.0))
    put(st, km["block"], WOOD_DARK, shade(st, km["block"], base=120, bev=1.0, bev_k=1.4, terms=[(vgrain, 0.6)]),
        outline=0.5)
    put(st, km["metal"], IRON, shade(st, km["metal"], base=128, bev=1.2, bev_k=1.8), outline=0.6, outline_col=(2, 2, 3))
    put(st, km["haft"], WOOD, shade(st, km["haft"], base=124, bev=0.4, bev_k=1.2), outline=0.4)
    put(st, km["stone"], GRANITE, shade(st, km["stone"], base=130, bev=2.0, bev_k=1.4,
                                        terms=[st.noise(80, 20, sx(135), octaves=2, amp=0.7)]), outline=0.6)
    put(st, km["hub"], IRON, shade(st, km["hub"], base=120, bev=0.4, bev_k=1.4))
    paint_shields(st, sm, sx(136))
    put(st, ch, IRON, shade(st, ch, base=116, bev=0.5, bev_k=1.4, terms=[(rust, 0.4)]))
    paint_banners(st, bm, 0, 62, sx(140))

    # Light: cold grey ambient, the forge's red on the left (floor 1), a torch pool to the right.
    pools = [(radial(st, 140, 90, 90, 50, 40), FORGE, 0.34), (radial(st, 760, 70, 110, 60, 40), TORCH, 0.4),
             (radial(st, 400, 70, 90, 50, 40), TORCH, 0.25)]
    key = profile_v(st.size, 0, P(128), lambda u: 255 * (0.3 + 0.7 * u))
    st.img = light_mult(st.img, light_rgb(st, (112, 114, 126), pools + [(key, (40, 42, 48), 0.7)]))
    rim = mul(sub(am["plate"], offset(am["plate"], P(0.8), P(0.8))), st.img.getchannel("A"))
    st.img = add_light(st.img, blur(rim, P(0.3)), (255, 140, 80), 0.3)
    return st.finish(transparent=True)


# ---------------------------------------------------------------- floor

RING = (256, 44, 150, 15)      # the sparring ring: centre x, centre row, half width, half depth


def make_scarlet_armory_floor():
    st = Strip(512, 128)
    W = st.W
    rnd = random.Random(sx(200))
    floor_base(st, sx(201), stops=GRANITE, tone=110, wmin=3.5, wmax=7.0)
    # The sparring ring's chalk line, worn half away; boot scuffs across it.
    cx, cy, rx, ry = RING
    ring = st.m()
    st.ellipse(ring, cx, cy, rx, ry)
    ring = sub(ring, st.ellipse(st.m(), cx, cy, rx - 1.6, ry - 0.8))
    wear = st.noise(60, 6, sx(202), octaves=3, amp=1.2).point(lambda v: int(clamp((v - 100) * 4, 0, 255)))
    st.img.alpha_composite(tinted(mul(blur(ring, P(0.4)), wear), (176, 172, 160), 0.75))
    scuffs = st.m()
    for _ in range(70):
        x = cx + rnd.uniform(-rx, rx)
        y = cy + rnd.uniform(-ry, ry) * 0.9
        a = rnd.uniform(-0.4, 0.4)
        ln = rnd.uniform(3, 9)
        st.line(scuffs, [(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln * 0.4)], rnd.uniform(0.4, 1.0))
    st.img.alpha_composite(tinted(blur(scuffs, P(0.5)), (6, 6, 7), 0.4))
    st.img.alpha_composite(tinted(mul(blur(offset(scuffs, 0, P(0.5)), P(0.4)), wear), (120, 116, 108), 0.12))
    # Straw blown in from the dummies, and iron filings by the back kerb.
    straw = st.m()
    for scx, scy, spx, spy, n in ((60, 40, 50, 8, 70), (420, 34, 60, 6, 60), (200, 80, 60, 20, 50),
                                  (470, 90, 40, 26, 40), (W / 2, 70, W / 2, 40, 60)):
        for _ in range(n):
            x = scx + rnd.uniform(-spx, spx)
            y = scy + rnd.uniform(-spy, spy)
            a = rnd.uniform(-0.8, 0.8)
            ln = rnd.uniform(2, 5) * (0.7 + (y - FLOOR_LIP) / 80)
            st.line(straw, [(x, y), (x + ln * math.cos(a), y + ln * 0.4 * math.sin(a))], 0.45)
    drop(st, straw, 0.3, 0.5, 0.5, 0.6)
    put(st, straw, STRAW, shade(st, straw, base=132, bev=0, terms=[st.grain(sx(203), 16)]))
    # A dropped wooden practice sword and a dented helm by the ring.
    gear = {k: st.m() for k in ("wood", "helm")}
    st.poly(gear["wood"], [(352, 64), (378, 61.5), (378.4, 63), (352.4, 65.6)])
    st.poly(gear["wood"], [(375, 59.5), (376.6, 59.3), (377.6, 65.2), (376, 65.4)])
    st.line(gear["wood"], [(378, 62.3), (383, 61.8)], 1.3)
    st.ellipse(gear["helm"], 116, 76, 6, 4.6)
    st.rect(gear["helm"], 109.5, 76, 122.5, 78.5)
    drop(st, mask_union(gear["wood"], gear["helm"]), 1.2, 1.2, 1.2, 0.85)
    put(st, gear["wood"], WOOD, shade(st, gear["wood"], base=124, bev=0.5, bev_k=1.4), outline=0.4)
    put(st, gear["helm"], STEEL, shade(st, gear["helm"], base=118, bev=1.6, bev_k=1.6), outline=0.5,
        outline_col=(3, 3, 4))
    st.img.alpha_composite(tinted(st.line(st.m(), [(111, 75.4), (121, 75.4)], 0.7), (4, 4, 5), 0.85))
    filings = pebbles(st, sx(204), 90, FLOOR_LIP + 3, FLOOR_LIP + 10, 0.2, 0.45)
    st.img.alpha_composite(tinted(filings, (30, 30, 34), 0.8))
    floor_light(st, (96, 96, 106), (130, 104, 92), key_gain=1.1, front_a=0.66)
    # The forge's red reaches the left of floor 1.
    st.img = add_light(st.img, mul(radial(st, 90, 30, 120, 20, 30), st.img.getchannel("A")), (120, 36, 12), 0.12)
    return st.finish(transparent=True)


JOBS = [
    ("scarlet_armory_far", make_scarlet_armory_far),
    ("scarlet_armory_mid", make_scarlet_armory_mid),
    ("scarlet_armory_floor", make_scarlet_armory_floor),
]
