"""Buildings on a 192x224 canvas, ground line at y=208, centre x=96. Three tiers
per building; moving parts are separate files so the game can animate them."""
import math

import kit
from kit import *  # noqa: F403

W, H = 192, 224
SCALE = 1.5


def base(width=128, color=BRASS, shade=BRASS_D):
    x = 96 - width / 2
    return box(x, 194, width, 16, color, shade, 5) + rivets(x + 10, x + width - 10, 202, 5, shade)


def flag(x, y, color=CORAL):
    return line(x, y, x, y - 24, BRASS_L, 3) + path(f"M{x},{y - 24} l18,6 l-18,7 z", color)


def crown(x, y, w):
    """Gold trim that marks the top tier."""
    return rect(x, y, w, 5, BRASS_L, 2.5) + "".join(circle(x + w * i / 4, y, 3.4, BRASS_L) for i in range(5))


# --- miner --------------------------------------------------------------------
def miner(t):
    out = base(132)
    lean = 12
    top = 62 - t * 8
    legs = ""
    for x0, x1, c in ((54, 96 - lean, BRASS), (138, 96 + lean, BRASS_D)):
        legs += line(x0, 196, x1, top, c, 9)
    for i in range(3):
        f = 0.25 + i * 0.25
        y = 196 + (top - 196) * f
        half = 42 + (lean - 42) * f
        legs += line(96 - half, y, 96 + half, y - 4, BRASS_D, 5)
    out += legs
    out += box(72, top - 14, 48, 24, CREAM, CREAM_D, 5) + rivets(80, 104, top - 2, 3)
    out += box(126, 150 - t * 6, 42, 46 + t * 6, CREAM, CREAM_D) + path(f"M120,{152 - t * 6} L147,{132 - t * 6} L174,{152 - t * 6} z", CORAL) + path(f"M147,{132 - t * 6} L174,{152 - t * 6} h-20 z", CORAL_D)
    out += window(135, 164 - t * 6, 12, 13) + window(151, 164 - t * 6, 10, 13)
    if t >= 1:
        out += box(20, 158, 30, 38, STEEL, STEEL_D, 12) + rect(20, 172, 30, 4, BRASS_L) + flag(147, 132 - t * 6)
    if t >= 2:
        out += crown(72, top - 16, 48) + box(20, 128, 30, 30, STEEL, STEEL_D, 12) + rect(20, 142, 30, 4, BRASS_L)
    return out


def miner_wheel(_t):
    return (ring(24, 24, 18, BRASS, 6) + ring(24, 24, 18, BRASS_L, 1.6) + "".join(line(24, 24, 24 + 17 * math.cos(a * math.pi / 3), 24 + 17 * math.sin(a * math.pi / 3), BRASS_D, 3.4) for a in range(6))
            + circle(24, 24, 5.5, CREAM))


def miner_drill(_t):
    out = rect(11, 0, 10, 104, STEEL, 2) + rect(16, 0, 5, 104, STEEL_D, 2)
    for i in range(7):
        out += path(f"M8,{8 + i * 13} l16,6 v5 l-16,-6 z", CREAM)
    return out + poly([(4, 100), (28, 100), (24, 116), (16, 134), (8, 116)], STEEL) + poly([(16, 100), (28, 100), (24, 116), (16, 134)], STEEL_D) + line(6, 107, 26, 112, CREAM, 3.4)


def miner_heap(_t):
    """Greyscale: tinted with the ore colour."""
    return (poly([(4, 30), (10, 14), (22, 6), (34, 12), (44, 30)], "#DADADA") + poly([(22, 6), (34, 12), (44, 30), (26, 30)], "#9A9A9A")
            + poly([(10, 14), (22, 6), (20, 20)], "#FFFFFF") + poly([(28, 12), (34, 12), (36, 22), (28, 20)], "#C4C4C4"))


# --- smelter ------------------------------------------------------------------
def smelter(t):
    chimneys = [(96, 40)] if t == 0 else [(76, 52), (116, 34)] if t == 1 else [(64, 58), (96, 26), (128, 46)]
    out = ""
    for x, y in chimneys:
        out += box(x - 12, y, 24, 110 - y + 14, CREAM, CREAM_D, 4) + rect(x - 16, y - 5, 32, 11, BRASS, 4) + rect(x + 4, y - 5, 12, 11, BRASS_D, 4) + rect(x - 12, y + 24, 24, 6, CORAL)
    out += path("M34,200 C22,146 46,96 96,96 C146,96 170,146 158,200 z", INK_L)
    out += path("M108,97 C150,104 169,148 158,200 h-26 C142,150 134,112 108,97 z", INK)
    out += path("M44,168 C44,140 58,116 80,106", "none", f'stroke="#8391CB" stroke-width="5" stroke-linecap="round"')
    out += rect(29, 148, 134, 9, BRASS, 4) + rect(122, 148, 41, 9, BRASS_D, 4) + rivets(40, 152, 152.5, 7, BRASS_L)
    out += path("M66,200 v-14 a30,30 0 0 1 60,0 v14 z", BRASS) + path("M73,200 v-13 a23,23 0 0 1 46,0 v13 z", "#24122A")
    out += base(140)
    if t >= 1:
        out += box(10, 168, 28, 28, STEEL, STEEL_D, 6) + line(38, 180, 52, 172, BRASS, 7)
    if t >= 2:
        out += crown(68, 96, 56) + box(154, 164, 28, 32, STEEL, STEEL_D, 6)
    return out


def smelter_glow(_t):
    return (path("M9,56 v-13 a23,23 0 0 1 46,0 v13 z", "#FF7A2E") + path("M15,56 v-10 a17,17 0 0 1 34,0 v10 z", "#FFB03A")
            + path("M20,56 q-2,-16 7,-24 q1,8 5,8 q3,-8 2,-14 q12,12 9,30 z", "#FFE79A"))


# --- assembler ----------------------------------------------------------------
def assembler(t):
    top = 118 - t * 14
    out = ""
    if t >= 1:
        out += box(56, 62 - t * 6, 80, top - 40, TEAL, TEAL_D, 6) + "".join(window(66 + i * 18, 78 - t * 6, 11, 12) for i in range(4))
    for i in range(3):
        x = 30 + i * 44
        out += path(f"M{x},{top + 4} v-26 l44,18 v8 z", CORAL) + path(f"M{x},{top - 22} l44,18 v4 l-44,-14 z", CORAL_D, 'opacity="0.55"') + rect(x + 3, top - 16, 8, 14, GLASS, 1.5)
    out += box(30, top, 132, 200 - top, CREAM, CREAM_D, 5) + rect(30, top + 8, 132, 5, BRASS) + rivets(40, 152, top + 10.5, 8, BRASS_D, 1.5)
    out += circle(96, 164, 33, BRASS_D) + circle(96, 164, 29, INK_D)
    out += window(40, top + 26, 16, 22) + window(136, top + 26, 16, 22)
    out += base(148)
    if t >= 2:
        out += crown(56, 48, 80) + flag(124, 50, TEAL)
    return out


def assembler_gear(_t):
    return gear(28, 28, 25, 10, BRASS_D) + gear(27, 27, 24, 10, BRASS) + circle(27, 27, 12.5, CREAM) + circle(27, 27, 5.5, INK) + stroke("M12,22 a16,16 0 0 1 9,-9", BRASS_L, 3)


def assembler_small(_t):
    return gear(16, 16, 14.5, 8, STEEL_D) + gear(15.5, 15.5, 14, 8, STEEL) + circle(15.5, 15.5, 5, INK)


# --- lab ----------------------------------------------------------------------
def lab(t):
    drum = 138 - t * 8
    out = box(44, drum, 104, 200 - drum, CREAM, CREAM_D, 6)
    out += path(f"M44,{drum + 4} a52,54 0 0 1 104,0 z", TEAL) + path(f"M108,{drum - 48} a52,54 0 0 1 40,52 h-26 q2,-34 -14,-52 z", TEAL_D)
    out += path(f"M58,{drum - 12} a38,38 0 0 1 22,-26", "none", 'stroke="#BFF3E8" stroke-width="5" stroke-linecap="round"')
    out += rect(38, drum, 116, 9, BRASS, 4) + rect(122, drum, 32, 9, BRASS_D, 4)
    # The slit where the telescope looks out.
    out += path(f"M86,{drum + 1} V{drum - 46} q10,-8 20,0 V{drum + 1} z", INK_D)
    for i in range(3):
        out += window(56 + i * 30, drum + 24, 16, 22 + t * 4, 8)
    out += base(124)
    if t >= 1:
        out += box(148, 160, 26, 36, STEEL, STEEL_D, 10) + line(150, 170, 142, 160, BRASS, 6) + circle(161, 156, 8, BRASS) + circle(161, 156, 4, INK_D)
    if t >= 2:
        out += box(18, 156, 26, 40, STEEL, STEEL_D, 10) + crown(66, drum - 40, 14) + crown(112, drum - 40, 14)
    return out


def lab_scope(_t):
    return (rect(14, 2, 20, 50, CREAM, 4) + rect(26, 2, 8, 50, CREAM_D, 4) + rect(10, 0, 28, 10, BRASS, 4) + rect(28, 0, 10, 10, BRASS_D, 4) + rect(12, 30, 24, 6, BRASS, 3) + ellipse(24, 5, 9, 3, GLASS))


def lab_light(_t):
    """Greyscale: tinted with the pack being researched."""
    return path("M4,52 V10 q10,-8 20,0 V52 z", "#FFFFFF") + "".join(rect(-26 + 30 * i, 78, 16, 24, "#FFFFFF", 8) for i in range(3))


# --- solar --------------------------------------------------------------------
def solar(t):
    out = line(96, 200, 96, 100, BRASS, 11) + line(99, 200, 99, 100, BRASS_D, 4) + line(96, 160, 70, 196, BRASS_D, 6) + line(96, 160, 122, 196, BRASS_D, 6)
    out += box(66, 176, 60, 22, CREAM, CREAM_D, 6) + base(104) + window(76, 182, 14, 9)
    if t >= 1:
        out += circle(112, 187, 5, CORAL)
    if t >= 2:
        out += crown(66, 176, 60)
    return out


def solar_head(t):
    """Flower of panels facing up (+90 degrees = towards the sun), pivot at 96,96."""
    petals = [3, 5, 7][t]
    out = ""
    spread = [44, 34, 27][t]
    for i in range(petals):
        a = (i - (petals - 1) / 2) * spread
        panel = path("M-17,-22 L-22,-82 Q0,-94 22,-82 L17,-22 Q0,-15 -17,-22 z", INK_L) + path("M0,-18 Q9,-17 17,-22 L22,-82 Q12,-89 0,-90 z", INK)
        panel += stroke("M0,-20 V-88 M-19,-42 Q0,-36 19,-42 M-20.5,-62 Q0,-56 20.5,-62", BRASS, 2.4)
        panel += path("M-17,-22 L-22,-82 Q0,-94 22,-82 L17,-22 Q0,-15 -17,-22 z", "none", f'stroke="{BRASS}" stroke-width="3.6" stroke-linejoin="round"')
        out += group(panel, f"translate(96,96) rotate({a:g})")
    return out + circle(96, 96, 17, BRASS) + circle(96, 96, 10, CREAM) + circle(93, 93, 3.4, "#FFFFFF")


# --- depot --------------------------------------------------------------------
def depot(t):
    def crate(x, y, w, h, c, d):
        return box(x, y, w, h, c, d, 4) + rect(x + w * 0.22, y, 5, h, BRASS_L, 0, 'opacity="0.8"') + rect(x + w * 0.62, y, 5, h, BRASS_L, 0, 'opacity="0.8"')
    out = base(152)
    out += crate(24, 152, 50, 43, CORAL, CORAL_D) + crate(76, 152, 50, 43, CREAM, CREAM_D)
    out += crate(46, 110, 50, 42, TEAL, TEAL_D)
    if t >= 1:
        out += crate(98, 110, 40, 42, STEEL, STEEL_D)
    if t >= 2:
        out += crate(66, 70, 48, 40, BRASS, BRASS_D) + crown(66, 70, 48)
    # crane
    out += line(156, 196, 156, 60, BRASS, 8) + line(159, 196, 159, 60, BRASS_D, 3) + line(160, 62, 88, 50, BRASS, 7) + line(156, 78, 120, 54, BRASS_D, 4) + box(146, 58, 20, 18, CREAM, CREAM_D, 4)
    return out


def depot_hook(_t):
    return line(8, 0, 8, 26, BRASS_L, 2.6) + stroke("M8,26 q8,2 6,9 q-3,6 -10,2", STEEL, 4)


# --- amplifier ----------------------------------------------------------------
def amplifier(t):
    out = base(112) + box(56, 160, 80, 36, INK_L, INK, 8) + rivets(66, 126, 178, 6, BRASS_L, 2.2)
    coils = 5 + t
    for i in range(coils):
        w = 60 - i * (34 / coils)
        y = 150 - i * 13
        out += rect(96 - w / 2, y, w, 9.5, BRASS if i % 2 == 0 else CREAM, 4.7) + rect(96 + w / 2 - w * 0.3, y, w * 0.3, 9.5, BRASS_D, 4.7, 'opacity="0.8"')
    top = 150 - coils * 13
    out += rect(91, top + 2, 10, 12, STEEL, 2)
    for side in (-1, 1):
        out += stroke(f"M{96 + side * 34},166 q{side * 30},-10 {side * 26},-{44 + t * 10}", BRASS_D, 6) + circle(96 + side * 60, 122 - t * 10, 7, VIOLET)
    if t >= 2:
        out += crown(56, 160, 80)
    return out


def amplifier_orb(_t):
    return circle(24, 24, 20, VIOLET_D) + circle(23, 23, 17.5, VIOLET) + circle(21, 21, 10, "#DCC8FF") + circle(17, 16, 4, "#FFFFFF")


# --- reactor ------------------------------------------------------------------
def reactor(t):
    out = base(150) + path("M52,200 L70,140 h52 L140,200 z", INK_L) + path("M104,140 h18 L140,200 h-24 z", INK)
    out += circle(96, 110, 66, BRASS_D) + circle(94, 108, 64, BRASS) + circle(96, 110, 48, INK_D)
    count = 8 + t * 2
    for i in range(count):
        a = math.tau * i / count
        out += group(rect(-8, -72, 16, 26, CREAM if i % 2 == 0 else TEAL, 4) + rect(2, -72, 6, 26, CREAM_D if i % 2 == 0 else TEAL_D, 3), f"translate(96,110) rotate({math.degrees(a):g})")
    out += ring(96, 110, 46, BRASS_L, 3)
    if t >= 1:
        out += box(20, 166, 26, 30, STEEL, STEEL_D, 8) + box(146, 166, 26, 30, STEEL, STEEL_D, 8)
    if t >= 2:
        out += crown(62, 172, 68)
    return out


def reactor_plasma(_t):
    return (ring(48, 48, 31, "#FF6FB5", 15, 'opacity="0.55"') + ring(48, 48, 31, "#FF9ED2", 8) + ring(48, 48, 31, "#FFF2FA", 3)
            + "".join(circle(48 + 31 * math.cos(a), 48 + 31 * math.sin(a), 4.6, "#FFFFFF") for a in (0.3, 2.2, 4.4)))


# --- launcher -----------------------------------------------------------------
def launcher(t):
    top = 24
    out = ""
    for x, c in ((66, BRASS), (126, BRASS_D)):
        out += line(x, 196, x + (6 if x < 96 else -6), top, c, 9)
    for i in range(6):
        y = 178 - i * 26
        out += line(70, y, 122, y - 20, BRASS_D, 3.6) + line(122, y, 70, y - 20, BRASS_D, 3.6)
    out += box(40, 156, 112, 42, CREAM, CREAM_D, 7) + rect(40, 164, 112, 6, CORAL) + window(50, 176, 16, 13) + window(74, 176, 16, 13) + base(148)
    out += box(58, 16, 28, 14, CREAM, CREAM_D, 5) + box(106, 16, 28, 14, CREAM, CREAM_D, 5)
    if t >= 1:
        out += box(22, 146, 22, 50, STEEL, STEEL_D, 10) + path("M22,150 L33,132 L44,150 z", CORAL) + box(148, 146, 22, 50, STEEL, STEEL_D, 10) + path("M148,150 L159,132 L170,150 z", CORAL)
    if t >= 2:
        out += crown(40, 156, 112)
    return out


def launcher_sail(_t):
    return poly([(20, 2), (38, 24), (20, 46), (2, 24)], "#FFD66B") + poly([(20, 2), (38, 24), (20, 24)], "#FFF0B8") + poly([(20, 24), (38, 24), (20, 46)], "#C98F2E") + stroke("M20,2 V46 M2,24 H38", "#8A5A22", 2)


TIERED = dict(miner=miner, smelter=smelter, assembler=assembler, lab=lab, solar=solar, depot=depot, amplifier=amplifier, reactor=reactor, launcher=launcher)
PARTS = dict(miner_wheel=(miner_wheel, 48, 48), miner_drill=(miner_drill, 32, 136), miner_heap=(miner_heap, 48, 32), smelter_glow=(smelter_glow, 64, 60),
             assembler_gear=(assembler_gear, 56, 56), assembler_small=(assembler_small, 32, 32), lab_scope=(lab_scope, 48, 54), depot_hook=(depot_hook, 20, 44),
             amplifier_orb=(amplifier_orb, 48, 48), reactor_plasma=(reactor_plasma, 96, 96), launcher_sail=(launcher_sail, 40, 48))


def build():
    files = {}
    for name, draw in TIERED.items():
        for tier in range(3):
            kit.WINDOWS.clear()
            files[f"buildings/{name}_{tier}.svg"] = svg(W, H, draw(tier), scale=SCALE)
            files[f"buildings/{name}_{tier}_lit.svg"] = svg(W, H, kit.lit_windows() + rect(0, 0, 1, 1, GLOW, 0, 'opacity="0.01"'), scale=SCALE)
    for tier in range(3):
        files[f"buildings/solar_head_{tier}.svg"] = svg(192, 192, solar_head(tier), scale=SCALE)
    for name, (draw, w, h) in PARTS.items():
        files[f"buildings/{name}.svg"] = svg(w, h, draw(0), scale=SCALE)
    files["buildings/lab_light.svg"] = svg(104, 106, group(lab_light(0), "translate(40,0)"), scale=SCALE)
    return files
