"""Lane and aisle arrows read from the photo (street_ground: [x, y, length, width, heading, kind, side]), drawn as
painted arrows on the road.

The reader gives each arrow's middle, its size, which way its head points and what kind it is. The shapes follow the
usual Australian pavement arrows, scaled to what the photo measured:
  - straight: a thin shaft and a triangular head as wide as the arrow;
  - turn: a shaft that bends off to one side near the top, the head pointing off that way ("side" from the photo:
    +1 bends left, -1 right; an arrow read before the side was kept counts as straight);
  - aisle: a car park's short arrow, a straight arrow at its own small size.
Before this module the arrows were read and counted but never drawn (render check, 12 Dec).
"""
import math

SHAFT = 0.16                # a pavement arrow's shaft is about 150 mm wide


def rings(x, y, ln, wd, h, kind, side=0):
    """The arrow's painted outline(s) in map coordinates: a list of rings."""
    ux, uy = math.cos(h), math.sin(h)
    P = lambda a, b: (x + ux * a - uy * b, y + uy * a + ux * b)      # a: along, toward the head; b: to the left
    wd = max(0.45, min(wd, 1.8))
    def quad(p0, p1, w):                           # a bar from p0 to p1, both (along, left)
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        d = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / d * w / 2, dx / d * w / 2
        return [P(p0[0] - nx, p0[1] - ny), P(p1[0] - nx, p1[1] - ny), P(p1[0] + nx, p1[1] + ny), P(p0[0] + nx, p0[1] + ny)]

    if kind == "turn" and side:
        # tail at -ln/2, straight for 45% of the length, then a 45 degree bend toward the side; the head points that way
        c = math.sqrt(0.5)
        hl = min(1.4, ln * 0.3)
        hw = min(wd, 1.2) / 2
        a1 = -ln / 2 + ln * 0.45
        bend = max(0.5, ln / 2 - a1 - hl * c)
        e = (a1 + bend * c, side * bend * c)
        tip = (e[0] + hl * c, e[1] + side * hl * c)
        head = [P(e[0] + hw * c, e[1] - side * hw * c), P(*tip), P(e[0] - hw * c, e[1] + side * hw * c)]
        return [quad((-ln / 2, 0.0), (a1 + SHAFT / 2, 0.0), SHAFT), quad((a1, 0.0), (e[0] + 0.05 * c, e[1] + side * 0.05 * c), SHAFT), head]
    hl = min(1.6, ln * 0.35)
    a0, a1 = -ln / 2, ln / 2 - hl
    shaft = quad((a0, 0.0), (a1 + 0.05, 0.0), SHAFT)
    head = [P(a1, -wd / 2), P(ln / 2, 0.0), P(a1, wd / 2)]
    return [shaft, head]


def build(buf, arrows, z, ok=lambda x, y: True):
    """buf: a MeshBuf for white paint; z(x, y): the ground height; ok(x, y): False where no arrow may be drawn."""
    n = 0
    for a in arrows:
        x, y, ln, wd, h, kind = a[:6]
        if not ok(x, y):
            continue
        side = a[6] if len(a) > 6 else 0
        for r in rings(x, y, ln, wd, h, kind if kind != "turn" or side else "straight", side):
            zz = max(z(px_, py_) for px_, py_ in r)
            buf.prism(r, zz + 0.002, zz + 0.008)
        n += 1
    return n
