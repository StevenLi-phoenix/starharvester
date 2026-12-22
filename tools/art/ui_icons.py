"""White glyphs on 64x64 (tinted in game), ships, and the emblem."""
import math

from kit import *  # noqa: F403

F = "#FFFFFF"
S = 5.5


def s(d, w=S):
    return stroke(d, F, w)


def arrow_up(y):
    return path(f"M32,{y} L52,{y + 18} L44,{y + 24} L32,{y + 13} L20,{y + 24} L12,{y + 18} z", F)


def orbit(rx, ry, turn, w=4):
    return f'<ellipse cx="32" cy="32" rx="{rx}" ry="{ry}" fill="none" stroke="{F}" stroke-width="{w}" transform="rotate({turn} 32 32)"/>'


UI = {
    "bolt": path("M37,4 L13,36 h15 L24,60 L51,25 h-16 z", F),
    "sun": circle(32, 32, 12, F) + "".join(line(32 + 18 * math.cos(a), 32 + 18 * math.sin(a), 32 + 26 * math.cos(a), 32 + 26 * math.sin(a), F, 5.5) for a in [i * math.tau / 8 for i in range(8)]),
    "pause": rect(16, 12, 11, 40, F, 4) + rect(37, 12, 11, 40, F, 4),
    "play": path("M18,11 q0,-5 5,-2.5 L52,28.5 q5,3.5 0,7 L23,55.5 q-5,2.5 -5,-2.5 z", F),
    "gear": f'<path fill-rule="evenodd" fill="{F}" d="' + "M" + " L".join(f"{32 + r * math.cos(a):.2f},{32 + r * math.sin(a):.2f}" for i in range(8) for a, r in ((math.tau * i / 8 - 0.24, 20), (math.tau * i / 8 - 0.15, 28), (math.tau * i / 8 + 0.15, 28), (math.tau * i / 8 + 0.24, 20))) + ' z M32,23 a9,9 0 1 0 0.01,0 z"/>',
    "chart": s("M12,48 L26,18 L42,36 L54,12", 4) + "".join(circle(x, y, 6.5, F) for x, y in ((12, 48), (26, 18), (42, 36), (54, 12))),
    "upgrade": arrow_up(8) + arrow_up(28),
    "remove": s("M25,14 V9 H39 V14", 5) + rect(10, 14, 44, 7, F, 3.5) + f'<path fill-rule="evenodd" fill="{F}" d="M15,26 h34 l-3,28 q-0.5,4 -4.5,4 h-19 q-4,0 -4.5,-4 z M24,31 v21 h4.5 v-21 z M35.5,31 v21 h4.5 v-21 z"/>',
    "recipe": s("M12,24 H46 M38,14 L49,24 L38,34", 6) + s("M52,42 H18 M26,32 L15,42 L26,52", 6),
    "plus": rect(27, 10, 10, 44, F, 5) + rect(10, 27, 44, 10, F, 5),
    "minus": rect(10, 27, 44, 10, F, 5),
    "check": s("M12,34 L26,48 L52,16", 8.5),
    "close": s("M16,16 L48,48 M48,16 L16,48", 8),
    "lock": rect(13, 28, 38, 28, F, 7) + s("M21,28 v-8 a11,11 0 0 1 22,0 v8", 6),
    "ship": path("M6,36 q0,-14 18,-15 h16 q14,2 19,13 q-5,11 -19,12 h-16 q-18,0 -18,-10 z", F) + path("M18,21 L10,8 h12 l12,13 z M18,46 L10,57 h12 l12,-11 z", F),
    "lane": circle(12, 46, 9, F) + circle(52, 18, 9, F) + stroke("M21,40 Q30,16 43,18", F, 5, 'stroke-dasharray="7 8"'),
    "comet": circle(44, 42, 13, F) + s("M31,34 L8,10 M36,27 L22,9 M28,43 L8,30", 5),
    "star": star(32, 33, 27, 5, 0.45, F),
    "ways": s("M32,60 V42 M32,42 Q32,28 14,20 M32,42 Q32,28 50,20 M32,42 V16", 6) + poly([(32, 2), (43, 17), (21, 17)], F) + poly([(5, 13), (22, 12), (13, 28)], F) + poly([(59, 13), (42, 12), (51, 28)], F),
    "panel": poly([(32 + 28 * math.sin(math.tau * i / 6), 32 - 28 * math.cos(math.tau * i / 6)) for i in range(6)], F, 'opacity="0.45"') + poly([(32 + 18 * math.sin(math.tau * i / 6), 32 - 18 * math.cos(math.tau * i / 6)) for i in range(6)], F),
    "spark": star(32, 32, 28, 4, 0.28, F),
    "sound": path("M10,24 h11 l15,-13 v42 l-15,-13 h-11 z", F) + s("M43,23 q7,9 0,18 M50,15 q14,17 0,34", 5),
    "mute": path("M10,24 h11 l15,-13 v42 l-15,-13 h-11 z", F) + s("M44,25 L56,39 M56,25 L44,39", 5.5),
    "music": circle(18, 48, 9, F) + circle(46, 42, 9, F) + s("M26,48 V16 L54,10 V42", 5.5),
    "language": ring(32, 32, 23, F, 4.6) + ellipse(32, 32, 10, 23, "none", f'stroke="{F}" stroke-width="4"') + s("M10,32 H54 M14,20 H50 M14,44 H50", 3.6),
    "fullscreen": s("M10,22 V10 H22 M42,10 H54 V22 M54,42 V54 H42 M22,54 H10 V42", 6),
    "save": f'<path fill-rule="evenodd" fill="{F}" d="M14,9 h28 l13,13 v28 q0,6 -6,6 h-35 q-6,0 -6,-6 v-35 q0,-6 6,-6 z M20,14 v12 h20 v-12 z M32,34 a8,8 0 1 0 0.01,0 z"/>',
    "power": s("M22,8 V20 M42,8 V20", 6.5) + path("M14,20 h36 v10 q0,14 -14,15 v13 h-8 v-13 q-14,-1 -14,-15 z", F),
    "clock": ring(32, 32, 23, F, 5.5) + s("M32,18 V33 L42,39", 5.5),
    "align": circle(32, 32, 9, F) + circle(9, 53, 6.5, F) + circle(55, 11, 6.5, F) + circle(47, 18.5, 0.1, F) + stroke("M16,47 L25,38.5 M39,25.5 L49,16.5", F, 4.5),
    "sphere": star(32, 32, 13, 8, 0.5, F) + "".join(stroke("M{:.1f},{:.1f} L{:.1f},{:.1f} L{:.1f},{:.1f}".format(*[c for k in (0.12, 0.5, 0.88) for c in (32 + 27 * math.cos(math.tau * (i + k) / 6), 32 + 27 * math.sin(math.tau * (i + k) / 6))]), F, 6) for i in range(6)),
    "pipe": rect(4, 20, 20, 24, F, 5) + rect(40, 20, 20, 24, F, 5) + rect(20, 27, 24, 10, F),
    "drill": rect(26, 4, 12, 26, F, 2) + poly([(18, 30), (46, 30), (32, 62)], F),
    "infinity": s("M32,32 C24,18 8,18 8,32 S24,46 32,32 S56,18 56,32 S40,46 32,32 z", 7),
    "home": path("M32,8 L58,31 h-8 v24 h-36 v-24 h-8 z", F),
    "hand": path("M24,8 q0,-5 5,-5 t5,5 v20 l2,0 q0,-5 5,-5 t5,6 q0,-4 4.500,-4 t4.500,6 q0,-3 4,-3 t4,5 v12 q0,17 -18,17 h-7 q-9,0 -14,-8 l-11,-17 q-3,-5 1,-7.500 t8,1.500 l2,3 z", F),
    "sail": poly([(32, 5), (58, 30), (32, 59), (6, 30)], F),
    "grid": "".join(rect(10 + x * 16, 10 + y * 16, 12, 12, F, 3) for x in range(3) for y in range(3)),
    "same": "".join(circle(16 + i * 16, 32, 7, F) for i in range(3)),
    "slot": path("M10,46 h44", "none", f'stroke="{F}" stroke-width="7" stroke-linecap="round"') + rect(27, 12, 10, 26, F, 4) + rect(19, 20, 26, 10, F, 4),
    "crate": rect(10, 16, 44, 36, F, 6) + rect(10, 28, 44, 4, "#000000", 0, 'opacity="0.35"') + rect(28, 24, 8, 12, "#000000", 2, 'opacity="0.35"'),
    "atom": orbit(26, 10, 0) + orbit(26, 10, 60) + orbit(26, 10, 120) + circle(32, 32, 6, F),
    "exit": s("M30,10 H14 q-4,0 -4,4 V50 q0,4 4,4 H30 M26,32 H54 M43,20 L55,32 L43,44", 6),
    "info": circle(32, 12, 6.5, F) + rect(26, 24, 12, 34, F, 5),
}


def shuttle():
    """Cargo ship pointing right. Crates are drawn by the game on the open deck."""
    out = path("M10,34 l-8,-14 h16 l10,12 z", CORAL) + path("M10,38 l-8,14 h16 l10,-12 z", CORAL_D)
    out += rect(4, 28, 14, 16, STEEL_D, 4) + rect(2, 31, 5, 10, INK_D, 2)
    out += path("M14,26 h62 q24,0 30,10 q-6,10 -30,10 h-62 z", CREAM) + path("M14,36 h92 q-6,10 -30,10 h-62 z", CREAM_D)
    out += path("M80,28 q14,1 19,7 h-19 z", INK) + path("M83,29.5 q8,1 12,4 h-12 z", "#7FB4E8")
    return out + rect(24, 31, 46, 10, INK, 3) + rect(14, 34.5, 60, 3, BRASS, 1.5, 'opacity="0"')


def pod():
    out = path("M16,20 L4,44 h14 z", CORAL) + path("M48,20 L60,44 h-14 z", CORAL_D)
    out += path("M32,2 Q52,16 50,44 H14 Q12,16 32,2 z", CREAM) + path("M32,2 Q52,16 50,44 H36 Q42,20 32,2 z", CREAM_D)
    out += circle(32, 24, 8.5, BRASS) + circle(32, 24, 6, INK) + circle(30, 22, 2, "#9CC9FF") + rect(13, 42, 38, 7, BRASS, 3)
    return out


def seed():
    """Seed ship: a kernel of cream and brass between two leaves of sail."""
    out = path("M30,50 Q2,46 4,14 Q26,20 32,44 z", TEAL) + path("M34,50 Q62,46 60,14 Q38,20 32,44 z", dark(TEAL, 0.22))
    out += stroke("M30,48 Q14,36 8,20 M34,48 Q50,36 56,20", INK, 1.8)
    out += path("M26,66 L32,84 L38,66 z", CORAL) + path("M32,66 L32,84 L38,66 z", CORAL_D)
    out += path("M32,2 Q48,26 44,54 Q42,68 32,70 Q22,68 20,54 Q16,26 32,2 z", CREAM) + path("M32,2 Q48,26 44,54 Q42,68 32,70 Q40,40 32,2 z", CREAM_D)
    out += circle(32, 38, 8.5, BRASS) + circle(32, 38, 6, INK) + star(32, 38, 5.4, 4, 0.34, GLOW)
    return out + rect(21, 54, 22, 5, BRASS, 2.5)


def probe():
    return (line(4, 24, 44, 24, BRASS, 4) + poly([(0, 10), (14, 10), (14, 38), (0, 38)], INK_L) + poly([(34, 10), (48, 10), (48, 38), (34, 38)], INK_L)
            + stroke("M7,10 V38 M41,10 V38", BRASS, 1.6) + circle(24, 24, 10, CREAM) + circle(26, 26, 7, CREAM_D) + circle(24, 24, 4, CORAL))


def emblem():
    out = ring(128, 128, 118, BRASS, 5) + ring(128, 128, 108, BRASS_D, 2)
    for i in range(60):
        a = math.tau * i / 60
        r = 98 if i % 5 == 0 else 103
        out += line(128 + 108 * math.cos(a), 128 + 108 * math.sin(a), 128 + r * math.cos(a), 128 + r * math.sin(a), BRASS, 2.4 if i % 5 == 0 else 1.3, "butt")
    out += ring(128, 128, 78, BRASS, 2.6) + ring(128, 128, 50, BRASS, 2.6)
    out += star(128, 128, 30, 8, 0.5, GLOW) + circle(128, 128, 15, "#FFF7DA")
    for a, r, size, c in ((-0.7, 78, 13, TEAL), (2.3, 78, 9, CORAL), (0.9, 50, 7, CREAM), (3.7, 108, 10, VIOLET)):
        x, y = 128 + r * math.cos(a), 128 + r * math.sin(a)
        out += circle(x, y, size + 3.5, INK_D) + circle(x, y, size, c) + path(f"M{x},{y - size} a{size},{size} 0 0 1 0,{2 * size} a{size * 1.4},{size * 1.4} 0 0 0 0,{-2 * size} z", dark(c, 0.35))
    return out


def app_icon():
    defs = ('<radialGradient id="g" cx="0.5" cy="0.42" r="0.75"><stop offset="0" stop-color="#3A3F86"/><stop offset="0.6" stop-color="#171C45"/>'
            '<stop offset="1" stop-color="#0A0E26"/></radialGradient>')
    body = '<rect x="50" y="50" width="924" height="924" rx="208" fill="url(#g)"/>' + group(emblem(), "translate(128,128) scale(3)")
    return svg(1024, 1024, body, defs=defs)


def build():
    files = {f"ui/{name}.svg": svg(64, 64, body, scale=2.0) for name, body in UI.items()}
    files["ships/shuttle.svg"] = svg(110, 72, shuttle(), scale=1.5)
    files["ships/pod.svg"] = svg(64, 52, pod(), scale=2.0)
    files["ships/seed.svg"] = svg(64, 86, seed(), scale=2.0)
    files["ships/probe.svg"] = svg(48, 48, probe(), scale=2.0)
    files["ui/emblem.svg"] = svg(256, 256, emblem(), scale=2.5)
    files["icon.svg"] = app_icon()
    return files
