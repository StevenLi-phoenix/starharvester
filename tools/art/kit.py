"""Small SVG vocabulary shared by every drawing, so that all art uses one palette
and one kind of shading: flat shapes, a darker side away from the light, a thin
highlight on top. No outlines, no filters (ThorVG does not render them)."""
import math

CREAM, CREAM_D = "#F5E9D2", "#CDB892"
BRASS, BRASS_D, BRASS_L = "#E3B566", "#9C6C36", "#FCE3A6"
INK, INK_D, INK_L = "#2C3667", "#171D40", "#4D5A93"
TEAL, TEAL_D = "#45BCA8", "#2B8478"
CORAL, CORAL_D = "#F0705A", "#B5463C"
STEEL, STEEL_D = "#A9BBD2", "#6E82A2"
VIOLET, VIOLET_D = "#A985EA", "#6B4BB0"
GLOW, GLASS = "#FFE39A", "#CBEFF5"


def svg(width, height, body, view=None, scale=1.0, defs=""):
    vx, vy, vw, vh = view or (0, 0, width, height)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width * scale:g}" height="{height * scale:g}" '
            f'viewBox="{vx} {vy} {vw} {vh}">' + (f"<defs>{defs}</defs>" if defs else "") + body + "</svg>\n")


def rect(x, y, w, h, fill, r=0, extra=""):
    return f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" rx="{r:g}" fill="{fill}" {extra}/>'


def circle(x, y, r, fill, extra=""):
    return f'<circle cx="{x:g}" cy="{y:g}" r="{r:g}" fill="{fill}" {extra}/>'


def ellipse(x, y, rx, ry, fill, extra=""):
    return f'<ellipse cx="{x:g}" cy="{y:g}" rx="{rx:g}" ry="{ry:g}" fill="{fill}" {extra}/>'


def path(d, fill="none", extra=""):
    return f'<path d="{d}" fill="{fill}" {extra}/>'


def poly(points, fill, extra=""):
    return f'<polygon points="{" ".join(f"{x:g},{y:g}" for x, y in points)}" fill="{fill}" {extra}/>'


def line(x1, y1, x2, y2, color, width, cap="round", extra=""):
    return (f'<path d="M{x1:g},{y1:g} L{x2:g},{y2:g}" fill="none" stroke="{color}" stroke-width="{width:g}" '
            f'stroke-linecap="{cap}" {extra}/>')


def stroke(d, color, width, extra=""):
    return (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width:g}" stroke-linecap="round" '
            f'stroke-linejoin="round" {extra}/>')


def ring(x, y, r, color, width, extra=""):
    return f'<circle cx="{x:g}" cy="{y:g}" r="{r:g}" fill="none" stroke="{color}" stroke-width="{width:g}" {extra}/>'


def box(x, y, w, h, fill, shade, r=5):
    """A block lit from the upper left."""
    side = w * 0.3
    return (rect(x, y, w, h, fill, r)
            + path(f"M{x + w - side:g},{y:g} h{side - r:g} q{r:g},0 {r:g},{r:g} v{h - 2 * r:g} q0,{r:g} -{r:g},{r:g} h-{side - r:g} z", shade, 'opacity="0.75"')
            + rect(x + r * 0.6, y + 1.5, w - side - r, 3, "#FFFFFF", 1.5, 'opacity="0.55"'))


# Every window drawn since the last reset, for the night-light layer.
WINDOWS = []


def window(x, y, w, h, r=2):
    WINDOWS.append((x, y, w, h, r))
    return rect(x, y, w, h, INK_D, r) + rect(x + 1, y + 1, w - 2, h * 0.35, "#5D79B8", r * 0.6, 'opacity="0.6"')


def rivets(x1, x2, y, count, color=BRASS_D, r=1.7):
    step = (x2 - x1) / max(1, count - 1)
    return "".join(circle(x1 + step * i, y, r, color) for i in range(count))


def gear(x, y, r, teeth, fill, depth=0.2, hole=0.0, hole_fill=INK_D):
    points = []
    inner = r * (1 - depth)
    for i in range(teeth):
        a = math.tau * i / teeth
        half = math.tau / teeth
        for offset, radius in ((-0.30, inner), (-0.19, r), (0.19, r), (0.30, inner)):
            angle = a + offset * half
            points.append((x + math.cos(angle) * radius, y + math.sin(angle) * radius))
    out = poly(points, fill)
    if hole:
        out += circle(x, y, r * hole, hole_fill)
    return out


def star(x, y, r, points, inner, fill, turn=-math.pi / 2, extra=""):
    result = []
    for i in range(points * 2):
        radius = r if i % 2 == 0 else r * inner
        a = turn + math.pi * i / points
        result.append((x + math.cos(a) * radius, y + math.sin(a) * radius))
    return poly(result, fill, extra)


def group(body, transform="", extra=""):
    return f'<g transform="{transform}" {extra}>{body}</g>' if transform else f"<g {extra}>{body}</g>"


def mix(a, b, t):
    ca = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(p + (q - p) * t):02X}" for p, q in zip(ca, cb))


def dark(color, t=0.35):
    return mix(color, INK_D, t)


def light(color, t=0.4):
    return mix(color, "#FFFFFF", t)


def lit_windows():
    """The windows collected so far, glowing. Shown on the night side only."""
    return "".join(rect(x - 2.5, y - 2.5, w + 5, h + 5, "#FFB648", r + 2.5, 'opacity="0.35"') + rect(x, y, w, h, GLOW, r) for x, y, w, h, r in WINDOWS)
