"""Item icons on a 64x64 canvas. Silhouette first, colour second."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "data"))
from build_data import ITEMS  # noqa: E402
from kit import *  # noqa: E402,F403


def tone(item):
    base = "#" + ITEMS[item][1]
    return base, dark(base, 0.38), light(base, 0.45)


def iron_ore(c, d, l):
    return (poly([(12, 40), (18, 20), (36, 10), (53, 22), (55, 42), (40, 55), (20, 53)], c)
            + poly([(36, 10), (53, 22), (55, 42), (38, 34)], d, 'opacity="0.55"')
            + poly([(55, 42), (40, 55), (20, 53), (38, 34)], d)
            + poly([(12, 40), (18, 20), (36, 10), (38, 34)], l, 'opacity="0.7"')
            + circle(27, 45, 2.6, "#FFFFFF", 'opacity="0.45"'))


def copper_ore(c, d, l):
    return (circle(24, 38, 15, d) + circle(43, 41, 13, d) + circle(35, 24, 14, d)
            + circle(22, 36, 13, c) + circle(41, 39, 11, c) + circle(33, 21, 12, c)
            + ellipse(18, 31, 4.5, 3, l) + ellipse(37, 34, 4, 2.6, l) + ellipse(28, 15, 5, 3, l))


def silica(c, d, l):
    def shard(x, top, bottom, w, lean):
        return (poly([(x + lean, top), (x + w + lean * 0.4, top + 12), (x + w, bottom), (x - w, bottom), (x - w + lean * 0.4, top + 12)], c)
                + poly([(x + lean, top), (x + w + lean * 0.4, top + 12), (x + w, bottom), (x, bottom)], d)
                + poly([(x + lean, top), (x - w + lean * 0.4, top + 12), (x - w, bottom), (x - w * 0.35, bottom)], l, 'opacity="0.75"'))
    return shard(17, 26, 54, 7, -5) + shard(47, 22, 54, 7, 5) + shard(32, 7, 55, 10, 0)


def titanium(c, d, l):
    return (poly([(32, 6), (54, 27), (32, 58), (10, 27)], c)
            + poly([(32, 6), (54, 27), (40, 27)], d, 'opacity="0.6"') + poly([(54, 27), (32, 58), (40, 27)], d)
            + poly([(32, 6), (24, 27), (10, 27)], l) + poly([(24, 27), (40, 27), (32, 58)], light(c, 0.15))
            + poly([(32, 6), (24, 27), (40, 27)], "#FFFFFF", 'opacity="0.55"'))


def ice(c, d, l):
    return (poly([(32, 8), (54, 20), (54, 44), (32, 57), (10, 44), (10, 20)], c)
            + poly([(32, 32), (54, 20), (54, 44), (32, 57)], d, 'opacity="0.7"')
            + poly([(32, 8), (54, 20), (32, 32), (10, 20)], l)
            + stroke("M17,28 L17,38 M22,31 L22,36", "#FFFFFF", 3, 'opacity="0.8"'))


def hydrogen(c, d, l):
    def bubble(x, y, r):
        return circle(x, y, r, c, 'opacity="0.92"') + circle(x + r * 0.1, y + r * 0.12, r * 0.74, light(c, 0.25)) + circle(x - r * 0.34, y - r * 0.36, r * 0.24, "#FFFFFF")
    return bubble(24, 38, 16) + bubble(45, 26, 11) + bubble(46, 48, 7)


def plate(c, d, l):
    def slab(y, tint):
        return (poly([(8, y + 8), (30, y), (56, y + 8), (34, y + 17)], tint)
                + poly([(8, y + 8), (34, y + 17), (34, y + 24), (8, y + 15)], c) + poly([(34, y + 17), (56, y + 8), (56, y + 15), (34, y + 24)], d))
    return slab(31, l) + slab(20, l) + slab(9, light(c, 0.6)) + poly([(20, 16), (30, 12.5), (36, 14.5), (25, 18.5)], "#FFFFFF", 'opacity="0.7"')


def wire(c, d, l):
    body = rect(10, 10, 9, 44, dark(BRASS_D, 0.2), 4) + rect(45, 10, 9, 44, dark(BRASS_D, 0.35), 4) + rect(17, 16, 30, 32, d, 2)
    for i in range(6):
        body += rect(17, 16.5 + i * 5.4, 30, 3.8, c if i % 2 else l, 1.9)
    return body + stroke("M47,44 q12,2 9,12", c, 3.6)


def glass(c, d, l):
    return (rect(11, 11, 42, 42, d, 7) + rect(13, 13, 38, 38, c, 5) + poly([(16, 38), (38, 16), (47, 16), (16, 47)], "#FFFFFF", 'opacity="0.62"')
            + poly([(31, 48), (48, 31), (48, 37), (37, 48)], "#FFFFFF", 'opacity="0.4"'))


def alloy(c, d, l):
    return (poly([(16, 22), (48, 22), (58, 48), (6, 48)], c) + poly([(48, 22), (58, 48), (40, 48), (37, 22)], d)
            + poly([(16, 22), (24, 14), (54, 14), (48, 22)], l) + poly([(48, 22), (54, 14), (62, 38), (58, 48)], dark(c, 0.55))
            + star(27, 35.5, 8, 4, 0.36, "#FFFFFF", extra='opacity="0.85"'))


def fuel(c, d, l):
    return (rect(15, 14, 34, 42, c, 8) + path("M38,14 h3 q8,0 8,8 v26 q0,8 -8,8 h-3 z", d) + rect(24, 6, 16, 9, BRASS, 3) + rect(33, 6, 7, 9, BRASS_D, 3)
            + path("M32,22 q11,14 11,20 a11,11 0 0 1 -22,0 q0,-6 11,-20 z", "#FFFFFF") + path("M32,32 q6,8 6,11 a6,6 0 0 1 -12,0 q0,-3 6,-11 z", c))


def motor(c, d, l):
    return (gear(32, 32, 26, 9, d) + gear(30.5, 30.5, 25, 9, c) + circle(30.5, 30.5, 15, d) + circle(30, 30, 12.5, "#" + ITEMS["plate"][1])
            + circle(30, 30, 5, INK) + stroke("M20.5,25 a11,11 0 0 1 8,-5.6", "#FFFFFF", 2.6, 'opacity="0.8"'))


def circuit(c, d, l):
    pins = "".join(rect(18 + i * 9.5, 6, 5, 52, BRASS, 2) + rect(6, 18 + i * 9.5, 52, 5, BRASS, 2) for i in range(3))
    return (pins + rect(13, 13, 38, 38, d, 6) + rect(13, 13, 36, 36, c, 6) + rect(23, 23, 18, 18, INK, 3)
            + stroke("M18,20 h6 M18,44 h7 v-3 M44,20 v6 h-3", l, 2.6) + circle(29, 29, 2.6, l))


def core(c, d, l):
    hexagon = [(32 + 27 * math.cos(math.tau * i / 6 + math.pi / 6), 32 + 27 * math.sin(math.tau * i / 6 + math.pi / 6)) for i in range(6)]
    small = [(32 + 17 * math.cos(math.tau * i / 6 + math.pi / 6), 32 + 17 * math.sin(math.tau * i / 6 + math.pi / 6)) for i in range(6)]
    spokes = "".join(line(32, 32, x, y, BRASS, 3) for x, y in hexagon)
    return poly(hexagon, INK) + spokes + poly(small, d) + circle(32, 32, 12.5, c) + circle(32, 32, 7.5, l) + circle(29, 28.5, 2.8, "#FFFFFF") + poly(hexagon, "none", f'stroke="{BRASS}" stroke-width="3.4" stroke-linejoin="round"')


def frame(c, d, l):
    return (stroke("M10,52 L32,10 L54,52 Z", d, 9) + stroke("M10,51 L32,9.5 L54,51 Z", c, 6) + stroke("M21,31 L32,51 L43,31 Z", c, 4.4)
            + "".join(circle(x, y, 5.6, l) for x, y in ((10, 51), (32, 10), (54, 51))) + "".join(circle(x, y, 3.8, BRASS) for x, y in ((21, 31), (43, 31), (32, 51))))


def sail(c, d, l):
    return (poly([(32, 4), (46, 30), (32, 60), (18, 30)], "none") + poly([(32, 5), (58, 30), (32, 59), (6, 30)], c)
            + poly([(32, 5), (58, 30), (32, 30)], l) + poly([(32, 30), (58, 30), (32, 59)], d) + poly([(32, 30), (6, 30), (32, 59)], mix(c, d, 0.45))
            + stroke("M32,5 V59 M6,30 H58", "#8A5A22", 2.6) + circle(32, 30, 4.6, "#FFFFFF"))


def cell(c, d, l):
    return (rect(18, 6, 28, 52, INK, 12) + rect(20.5, 16, 23, 32, d, 6) + rect(20.5, 16, 17, 32, c, 6) + ellipse(31, 32, 6.5, 11, l) + ellipse(31, 32, 3, 6.5, "#FFFFFF")
            + rect(17, 12, 30, 6, BRASS, 3) + rect(17, 46, 30, 6, BRASS, 3))


def pack(marks):
    def draw(c, d, l):
        glassware = "M25,8 h14 v14 l14,26 q4,9 -6,9 h-30 q-10,0 -6,-9 l14,-26 z"
        liquid = "M19.5,35 h25 l7,13.5 q3,6.5 -4.5,6.5 h-30 q-7.5,0 -4.5,-6.5 z"
        out = path(glassware, "#E9F2FF") + path(liquid, c) + path("M36,35 h8.5 l7,13.5 q3,6.5 -4.5,6.5 h-7 q3,-10 -4,-20 z", d, 'opacity="0.75"')
        out += ellipse(32, 35, 12.6, 2.8, l) + rect(22, 5, 20, 6, BRASS, 3)
        start = 32 - (marks - 1) * 3.6
        out += "".join(circle(start + i * 7.2, 46.5, 2.7, "#FFFFFF") for i in range(marks))
        return out + stroke("M29,15 v7 l-5,9", "#FFFFFF", 2.4, 'opacity="0.9"')
    return draw


DRAW = dict(iron_ore=iron_ore, copper_ore=copper_ore, silica=silica, titanium=titanium, ice=ice, hydrogen=hydrogen, plate=plate,
            wire=wire, glass=glass, alloy=alloy, fuel=fuel, motor=motor, circuit=circuit, core=core, frame=frame, sail=sail, cell=cell,
            red_pack=pack(1), green_pack=pack(2), blue_pack=pack(3), violet_pack=pack(4), gold_pack=pack(5))


def build():
    return {f"items/{name}.svg": svg(64, 64, draw(*tone(name)), scale=2.0) for name, draw in DRAW.items()}
