"""Flooded troll masonry and the basalt districts of Shadowforge City."""

import math
import random

from stage.kit import Strip, add_light, barrel, ground_mask, pebbles, put, radial, shade
from stage.redridge import sky_column
from stage.shadowfang import courses, worn


SCENES = {
    # Wall and floor stone, accent light, silhouette.
    "sunken_temple": ((47, 77, 66), (66, 120, 91), "temple"),
    "temple_statues": ((55, 78, 65), (99, 152, 118), "statues"),
    "temple_blood": ((62, 48, 61), (167, 55, 75), "altar"),
    "blackrock_depths": ((67, 58, 62), (162, 83, 41), "cells"),
    "depths_ring": ((81, 62, 59), (169, 106, 56), "arena"),
    "depths_tavern": ((78, 57, 48), (180, 101, 44), "tavern"),
    "depths_lyceum": ((62, 52, 59), (186, 73, 34), "lyceum"),
    "depths_throne": ((72, 53, 59), (218, 84, 35), "throne"),
}


def palette(rgb):
    return [(x, tuple(min(255, int(c * gain)) for c in rgb))
            for x, gain in ((0, .12), (70, .42), (128, 1), (210, 1.56), (255, 1.95))]


def vault(st, mask, x, w, top, bottom, angled):
    neck = w * .72 if angled else w * .48
    turn = top + (20 if angled else 15)
    st.poly(mask, [(x-w, bottom), (x-w, turn), (x-neck, top), (x+neck, top),
                   (x+w, turn), (x+w, bottom)])


def background(stone, fire, scene):
    st = Strip(1024, 128)
    st.img = sky_column(st, [(0, (10, 10, 14)), (70, (23, 23, 27)), (123, (14, 14, 19))])
    rock, tone = courses(st, [-7 + 16 * j for j in range(10)], 1.6, 3.7, 9210, gap=1, tone_amp=17)
    rock = worn(st, rock, 9211, r=.8, k=1.1)
    texture = (tone, st.noise(60, 17, 9212, amp=.67), st.grain(9213, 11))
    put(st, rock, palette(stone), shade(st, rock, base=92, bev=2.2, top=-29, terms=texture))
    jamb, recess, relief, sparks = [st.m() for _ in range(4)]
    angled = scene not in {"temple", "statues", "altar"}
    for x in (60, 300, 560, 818, 1010):
        vault(st, jamb, x, 76, 18, 129, angled)
        vault(st, recess, x, 59, 31, 129, angled)
        if scene in {"cells", "arena"}:
            for dx in range(-48, 49, 12):
                st.rect(relief, x+dx, 47, x+dx+3, 122)
            st.rect(relief, x-55, 72, x+55, 76)
            st.rect(relief, x-55, 92, x+55, 95)
        elif scene in {"temple", "statues", "altar"}:
            for y in (46, 61, 76):
                st.line(relief, [(x-54, y), (x-29, y), (x-17, y+8), (x-3, y+8)], 1.2)
                st.line(relief, [(x+54, y), (x+29, y), (x+17, y+8), (x+3, y+8)], 1.2)
            st.poly(sparks, [(x, 56), (x+7, 67), (x, 78), (x-7, 67)])
        else:
            st.line(relief, [(x-45, 121), (x-18, 91), (x+18, 91), (x+45, 121)], 4)
            st.rect(relief, x-25, 50, x+25, 55)
            st.poly(sparks, [(x, 57), (x+10, 69), (x, 87), (x-10, 69)])
    put(st, jamb, palette(stone), shade(st, jamb, base=103, bev=4, terms=texture), outline=1.1)
    put(st, recess, palette(stone), shade(st, recess, base=49, bev=2, top=-12, terms=texture))
    put(st, relief, palette(stone), shade(st, relief, base=85, bev=1.3, terms=texture))
    put(st, sparks, palette(fire), shade(st, sparks, base=76, bev=1.3))
    return st.finish(False)


def idol(st, body, trim, glow, x, width, height):
    top = 108 - height
    st.poly(body, [(x-width, 111), (x-width*.67, 98), (x-width*.8, top+34),
                   (x-width*.5, top+28), (x-width*.62, top+6), (x, top),
                   (x+width*.62, top+6), (x+width*.5, top+28), (x+width*.8, top+34),
                   (x+width*.67, 98), (x+width, 111)])
    st.poly(trim, [(x-width*.51, top+34), (x, top+45), (x+width*.51, top+34),
                   (x+width*.4, top+54), (x, top+62), (x-width*.4, top+54)])
    st.rect(trim, x-width-4, 107, x+width+4, 113)
    for dx in (-6, 6):
        st.line(glow, [(x+dx-2, top+16), (x+dx+2, top+17)], 1.5)


def brazier(st, body, trim, glow, x, y):
    st.poly(body, [(x-11, 113), (x-5, y+11), (x-17, y+4), (x-19, y),
                   (x+19, y), (x+17, y+4), (x+5, y+11), (x+11, 113)])
    st.rect(trim, x-18, y+1, x+18, y+4)
    st.poly(glow, [(x-13, y), (x-10, y-8), (x-7, y-4), (x-3, y-19),
                   (x+3, y-8), (x+8, y-15), (x+12, y-7), (x+14, y)])


def foreground(stone, fire, scene):
    st = Strip(1024, 128)
    band = ground_mask(st, 9214, 108, 1.6)
    texture = (st.noise(76, 23, 9215, amp=.77), st.grain(9216, 11))
    put(st, band, palette(stone), shade(st, band, base=107, bev=3.5, terms=texture))
    body, trim, glow = [st.m() for _ in range(3)]
    grain_lines = st.m()
    lights = []
    for start in (0, 512):
        if scene in {"temple", "statues"}:
            for x, w, h in ((33, 25, 81), (126, 21, 69), (271, 28, 87), (382, 22, 71)):
                if scene == "statues" or x in (33, 382):
                    idol(st, body, trim, glow, x+start, w, h)
                    lights.append((x+start, 124-h))
        elif scene == "altar":
            for x in (start+111, start+333):
                st.poly(body, [(x-63, 114), (x-63, 103), (x-37, 89), (x-34, 63),
                               (x+34, 63), (x+37, 89), (x+63, 103), (x+63, 114)])
                st.ellipse(trim, x, 64, 50, 12)
                st.ellipse(glow, x, 62, 40, 7)
                lights.append((x, 62))
        elif scene == "tavern":
            for x, size in ((32, 30), (66, 24), (311, 47), (362, 28), (394, 25)):
                barrel(st, {"barrel": body, "hoops": trim, "gaps": grain_lines, "lid": body},
                       x+start, 114, size, size * 1.2)
            brazier(st, body, trim, glow, start+223, 76)
            lights.append((start+223, 70))
        elif scene == "throne":
            x = start + 191
            st.poly(body, [(x-101, 113), (x-101, 104), (x-71, 104), (x-71, 91),
                           (x-45, 91), (x-45, 36), (x-27, 16), (x+27, 16), (x+45, 36),
                           (x+45, 91), (x+71, 91), (x+71, 104), (x+101, 104), (x+101, 113)])
            for y, w in ((40, 40), (74, 43), (94, 70), (106, 97)):
                st.rect(trim, x-w, y, x+w, y+2)
            st.poly(glow, [(x, 24), (x+11, 38), (x, 50), (x-11, 38)])
            lights.append((x, 37))
        else:
            for x, y in ((46, 79), (333, 70)):
                brazier(st, body, trim, glow, start+x, y)
                lights.append((start+x, y-7))
            if scene == "arena":
                # Two lowered portcullises behind the foot line.
                for x in range(start+99, start+274, 13):
                    st.poly(body, [(x, 52), (x+4, 52), (x+4, 103), (x+2, 110), (x, 103)])
                st.rect(trim, start+94, 77, start+275, 81)
            elif scene == "lyceum":
                for x in (123, 181, 247):
                    st.poly(body, [(start+x-14, 111), (start+x-10, 46),
                                   (start+x+10, 46), (start+x+14, 111)])
                    st.rect(trim, start+x-15, 103, start+x+15, 108)
    put(st, body, palette(stone), shade(st, body, base=116, bev=2.8, top=-15, terms=texture), outline=1)
    put(st, grain_lines, palette(stone), shade(st, grain_lines, base=74, bev=0))
    put(st, trim, palette(stone if scene == "statues" else fire), shade(st, trim, base=89, bev=1.2, terms=texture))
    put(st, glow, palette(fire), shade(st, glow, base=165, bev=1.8))
    for x, y in lights:
        st.img = add_light(st.img, radial(st, x, y, 44, 38, 4), fire, .4)
    return st.finish()


def pavement(stone, fire, scene):
    st = Strip(512, 128)
    ground = ground_mask(st, 9240, 22, 1.1)
    slabs, tone = courses(st, [19, 25, 34, 46, 62, 83, 107, 130], 1.1, 4.4, 9241, gap=1, tone_amp=15)
    texture = (tone, st.noise(48, 16, 9242, amp=.65), st.grain(9243, 12))
    put(st, ground, palette(stone), shade(st, ground, base=56, bev=0))
    put(st, slabs, palette(stone), shade(st, slabs, base=113, bev=2, y0=25, y1=118,
                                      top=12, bottom=-68, terms=texture))
    grout = st.m()
    for x in (42, 298):
        st.line(grout, [(x-31, 31), (x+39, 30), (x+61, 34), (x+170, 35)], 1.5)
        if scene == "arena":
            for radius in (24, 34):
                pts = [(x+95+radius*math.cos(i*math.tau/32), 40+radius*.27*math.sin(i*math.tau/32))
                       for i in range(33)]
                st.line(grout, pts, 1.3)
    put(st, grout, palette(fire), shade(st, grout, base=80, bev=1))
    chips = pebbles(st, 9244, 64, 27, 55, .35, 1.6)
    put(st, chips, palette(stone), shade(st, chips, base=116, bev=1))
    # A soft dark band under enemy intent text.
    shadow = st.m()
    for y in range(52, 128):
        st.rect(shadow, 0, y, 512, y+1, min(180, (y-52)*4))
    st.img = add_light(st.img, shadow, (3, 2, 5), -.6)
    return st.finish()


def jobs(key):
    stone, fire, scene = SCENES[key]
    return [(key + "_" + name, lambda fn=fn: fn(stone, fire, scene)) for name, fn in
            (("far", background), ("mid", foreground), ("floor", pavement))]
