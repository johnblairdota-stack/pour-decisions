"""The things that stand in a riverside park and on its water, each from one note (tools/city/parks/*.json).

Houses, towers and street fronts have builders of their own. This one is for what is left when you walk past them:
park lights, old wharf timbers, steps, paving, shade sails, a jetty, a ferry terminal, boats, sculptures. Every note has
"kind", a place in local metres (x east, y north) and "seen": the photo or aerial it was read from, or "guess".

  light    at, h, r (disc head), banner (hex)              timbers  posts [[x, y, h], ...], bands (true: red and white rings)
  steps    centre, r [first, last], arc [deg, deg], n      paving   ring, slab [along, across], face (deg), col
  sail     corners [[x, y, z above ground], ...], col      sand     ring (one smooth surface)
  shell    at, r, h, face, ribs                            totem    at, h, face, text
  bollards at [[x, y], ...]                                seats    at [[x, y, face], ...]
  jetty    path [[x, y], ...], w, float [[x, y], [x, y]], fw, piles [[x, y], ...]
  terminal land (4 corners), low (4 corners), bridge, gangway, float (4 corners), piles, sign
  ferry    at, len, w, face                                boat     at, len, face, mast (true)
  pool     ring, deck                                      pergola  at, size [along, deep, high], face, col
  fence    path, h, col (thin bars)                        rocks    path, w (rock armour along a bank)            path     path, w, col (a footpath on the ground)
  wall     path, w, h, col (a garden wall)                shrubs   path, w, h (a planted strip)
  deck     ring, z (a wharf on piles, "z" AHD)            court    corners (4), n (tennis courts side by side), h
  containers  list [[x, y, long, wide, turn, levels, col], ...], z   shipping containers, one on another
  marquee  corners (4: the arch spans 0-1, the tent runs 1-2), h (eave), rise, arch (true: round), open, z
  umbrellas at [[x, y, r, col], ...], z                   board    at, z, w, h, face, col, text, fg, size
  smooth   ring, r (takes the laser scan's humps out of a mown park's ground, r m wide)
  terrace  ring, out, top, col (a raised terrace or podium: the scan's ground slopes up to it like a heap of sand; the
           ground within "out" metres outside is let down to the street's and a retaining wall stands along the ring to
           "top" AHD)
  shed     corners (4, the ridge runs along 0-1), h (eave), rise, roof, wall, "hip": true, "arch": true (a barrel roof),
           "mono": true (one slope, high at 0-1), "open": true (posts, no walls), "band": [z0, z1, col], "doors":
           [[side, share along it, w, h, col], ...] (roller doors), "windows": [side, ...], "solar": side, "vents": n
  cabins   list [[x, y, long, wide, turn], ...] (white site cabins: a door, two windows, a step)
  tank     at, r, h, col (a silo or water tank)
"clear": [osm, ...] on any note takes the traced boxes of those numbers out (the thing they stand for is built here).
"""
import glob
import json
import math
import os
import random

import layout as L
import common as C
import street_frontage as F

DIR = os.path.join(L.REPO, "tools", "city", "parks")
WATER = 0.35                                                # the river sheet's level, about mean high water
STEEL, WHITE, TIMBER, DARK = "a9adb0", "e9ebea", "6d655c", "2c2e31"


def notes():
    out = []
    for f in sorted(glob.glob(os.path.join(DIR, "*.json"))):
        out += json.load(open(f))["things"]
    return out


def osms():
    return {o for t in notes() for o in t.get("clear", [])}


def terrace(K, T, G, t):
    ring = [tuple(p) for p in t["ring"]]
    wallk, cap = K(t.get("col", "e9e8e3")), K(t.get("cap", "c9c8c3"))
    for p, q in zip(ring, ring[1:] + ring[:1]):
        n = max(1, int(math.dist(p, q) / 4))
        a = math.atan2(q[1] - p[1], q[0] - p[0])
        for i in range(n):
            b, c = lerp(p, q, i / n), lerp(p, q, (i + 1) / n)
            m = lerp(b, c, 0.5)
            low = min(G.z(m[0] + 2 * math.sin(a) * s, m[1] - 2 * math.cos(a) * s) for s in (-1, 0, 1)) - 0.5
            if t["top"] - low > 0.6:
                wallk.box(*m, low, math.dist(b, c), 0.24, t["top"] - low, a)
                cap.box(*m, t["top"], math.dist(b, c), 0.32, 0.06, a)


def shed(K, T, G, t):
    """A works shed off the aerial: ribbed sheet walls, a sheet roof with its ribs, gutters, roller doors."""
    P = [tuple(p) for p in t["corners"]]
    if sum(P[i - 1][0] * P[i][1] - P[i][0] * P[i - 1][1] for i in range(4)) < 0:
        P = [P[1], P[0], P[3], P[2]]                        # counter-clockwise, the ridge still along 0-1
    z = min(G.z(*p) for p in P)
    h, rise, ln, wd = t["h"], t.get("rise", 1.0), math.dist(P[0], P[1]), math.dist(P[1], P[2])
    wallc, roofc = t.get("wall", "c9cdd0"), t.get("roof", "cfd3d5")
    n = 10 if t.get("arch") else 1 if t.get("mono") else 2

    def up(v):                                              # roof height across the width, 0 at side 0-1
        if t.get("arch"):
            return z + h + rise * math.sin(math.pi * v) ** 0.8
        return z + h + (rise * (1 - v) if t.get("mono") else rise * (1 - abs(2 * v - 1)))
    at = lambda u, v: lerp(lerp(P[0], P[1], u), lerp(P[3], P[2], u), v)
    ou, ov = 0.35 / ln, 0.4 / wd                            # eaves
    hip = min(0.45, wd / 2 / ln) if t.get("hip") else 0.0
    vs = [-ov] + [i / n for i in range(1, n)] + [1 + ov]
    top = K(roofc)
    for v0, v1 in zip(vs, vs[1:]):
        a0, a1 = (hip if 0 < v0 < 1 else -ou), (hip if 0 < v1 < 1 else -ou)
        quad = [(*at(a0, v0), up(min(max(v0, 0), 1))), (*at(1 - a0, v0), up(min(max(v0, 0), 1))), (*at(1 - a1, v1), up(min(max(v1, 0), 1))), (*at(a1, v1), up(min(max(v1, 0), 1)))]
        top.add(quad + [(x, y, q - 0.12) for x, y, q in quad], [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]])
        m = max(2, int(ln / 0.8))                           # the sheet's ribs run down the slope
        for i in range(m + 1):
            u = i / m
            p, q = lerp(quad[0], quad[1], u), lerp(quad[3], quad[2], u)
            top.beam((p[0], p[1], p[2] + 0.02), (q[0], q[1], q[2] + 0.02), 0.05)
    if hip:
        for u, s in ((-ou, hip), (1 + ou, 1 - hip)):
            top.add([(*at(u, -ov), up(0)), (*at(u, 1 + ov), up(1)), (*at(s, 0.5), up(0.5))], [[0, 1, 2]])
    gut = K(t.get("trim", "aeb3b5"))
    for v in ((0, 1) if not t.get("mono") else (1,)):
        gut.beam((*at(-ou, -ov if v == 0 else 1 + ov), up(v) - 0.08), (*at(1 + ou, -ov if v == 0 else 1 + ov), up(v) - 0.08), 0.16)
    sides = [(P[i], P[(i + 1) % 4]) for i in range(4)]
    if t.get("open"):
        for p, q in sides[::2]:
            m = max(1, int(math.dist(p, q) / 5))
            for i in range(m + 1):
                c = lerp(p, q, i / m)
                K("9da3a6").box(*c, z - 0.2, 0.16, 0.16, h + 0.2)
        return
    w = K(wallc)
    for i, (p, q) in enumerate(sides):
        a = math.atan2(q[1] - p[1], q[0] - p[0])
        nx, ny, d = math.sin(a), -math.cos(a), math.dist(p, q)
        if i % 2 == 0:
            tops = [up(i // 2)] * 2
            w.add([(*p, z - 0.4), (*q, z - 0.4), (*q, tops[0]), (*p, tops[0])], [[0, 1, 2, 3]])
        else:
            k = [j / n for j in range(n + 1)] if not hip else [0, 1]
            line = [(*lerp(p, q, v), up(v if i == 1 else 1 - v)) for v in k]
            w.add([(*p, z - 0.4), (*q, z - 0.4)] + line[::-1], [list(range(len(line) + 2))])
        low = min(up(0), up(1))
        for j in range(int(d / 0.4)):                       # ribs of the wall sheet
            c = lerp(p, q, (j + 0.5) / int(d / 0.4))
            w.box(c[0] + nx * 0.02, c[1] + ny * 0.02, z - 0.3, 0.12, 0.05, low - z + 0.3, a)
        if t.get("band"):
            b0, b1, bc = t["band"]
            c = lerp(p, q, 0.5)
            K(bc).box(c[0] + nx * 0.05, c[1] + ny * 0.05, z + b0, d + 0.1, 0.05, b1 - b0, a)
        for s, u, dw, dh, dc in t.get("doors", []):
            if s == i:
                c = lerp(p, q, u)
                K("33373a").box(c[0] + nx * 0.05, c[1] + ny * 0.05, z, dw + 0.3, 0.1, dh + 0.2, a)
                for r in range(int(dh / 0.3)):
                    K(dc).box(c[0] + nx * 0.1, c[1] + ny * 0.1, z + r * 0.3, dw, 0.08, 0.27, a)
        if i in t.get("windows", []):
            for j in range(int(d / 4)):
                c = lerp(p, q, (j + 0.5) / int(d / 4))
                K("e8eaea").box(c[0] + nx * 0.05, c[1] + ny * 0.05, z + 0.9, 2.0, 0.08, 1.3, a)
                K("1b2329").box(c[0] + nx * 0.08, c[1] + ny * 0.08, z + 0.98, 1.84, 0.07, 1.14, a)
    if "solar" in t:
        v = 0.25 if t["solar"] == 0 else 0.75
        tilt = up(v) + 0.12
        for i in range(int(ln * 0.8 / 1.05)):
            c = at(0.1 + i * 1.05 / ln, v)
            e, f_ = at(0.1 + i * 1.05 / ln, v - 0.8 / wd), at(0.1 + i * 1.05 / ln, v + 0.8 / wd)
            K("16202c").beam((*e, up(v - 0.8 / wd) + 0.1), (*f_, up(v + 0.8 / wd) + 0.1), 0.95, 0.05)
    for i in range(t.get("vents", 0)):
        c = at((i + 0.5) / t["vents"], 0.5)
        K("b9bdbf").prism(circle(*c, 0.35, 10), up(0.5) - 0.1, up(0.5) + 0.6)


def cabins(K, T, G, t):
    for x, y, ln, w, turn in t["list"]:
        a, z = math.radians(turn), G.z(x, y)
        c, s = math.cos(a), math.sin(a)
        K("dfe1df").box(x, y, z + 0.35, ln, w, 2.55, a)
        K("f1f2f0").box(x, y, z + 2.9, ln + 0.15, w + 0.15, 0.1, a)
        K("8e9393").box(x, y, z + 0.25, ln + 0.05, w + 0.05, 0.12, a)
        for i in (-0.4, 0, 0.4):
            K("6f6a60").box(x + c * i * ln, y + s * i * ln, z - 0.2, 0.4, w, 0.45, a)
        for o in (-1, 1):
            for u, ww, b, h, col in ((-0.3, 1.5, 1.35, 1.0, "1f272c"), (0.28, 1.5, 1.35, 1.0, "1f272c"), (0.0, 0.85, 0.45, 2.05, "9aa4a8")):
                if col == "9aa4a8" and o < 0:
                    continue
                K(col).box(x + c * u * ln - s * o * (w / 2 + 0.02), y + s * u * ln + c * o * (w / 2 + 0.02), z + b, ww, 0.06, h, a)
        K("7d8283").box(x - s * (w / 2 + 0.5), y + c * (w / 2 + 0.5), z, 1.1, 0.9, 0.38, a)


def tank(K, T, G, t):
    z = G.z(*t["at"])
    k = K(t.get("col", "d9dcda"))
    k.prism(circle(*t["at"], t["r"], 20), z - 0.2, z + t["h"])
    k.loft(circle(*t["at"], t["r"] + 0.05, 20), z + t["h"], circle(*t["at"], 0.2, 20), z + t["h"] + t["r"] * 0.35)
    for v in (0.3, 0.6, 0.9):
        K("b4b8b7").prism(circle(*t["at"], t["r"] + 0.04, 20), z + t["h"] * v, z + t["h"] * v + 0.08)


def smooth(K, T, G, t):
    """Its work is done on the ground itself, in level()."""


def _mask(G, ring, pad):
    """(row slice, column slice, which of those 1 m cells have their middle inside the ring)."""
    import numpy as np
    from PIL import Image, ImageDraw
    c0, c1 = max(0, int(min(p[0] for p in ring) - pad - G.x0)), min(G.Z.shape[1], int(max(p[0] for p in ring) + pad - G.x0) + 1)
    r0, r1 = max(0, int(G.y1 - max(p[1] for p in ring) - pad)), min(G.Z.shape[0], int(G.y1 - min(p[1] for p in ring) + pad) + 1)
    im = Image.new("L", (c1 - c0, r1 - r0), 0)
    ImageDraw.Draw(im).polygon([(p[0] - G.x0 - c0 - 0.5, G.y1 - p[1] - r0 - 0.5) for p in ring], fill=1)
    return slice(r0, r1), slice(c0, c1), np.asarray(im) > 0


def _relief(G, t):
    import numpy as np
    from scipy import ndimage
    rs, cs, m = _mask(G, t["ring"], t.get("out", 0) + 8)
    Z = G.fill[rs, cs]
    if t["kind"] == "smooth":
        land = Z > 0.6
        w = ndimage.gaussian_filter(land.astype("f4"), t["r"])
        soft = ndimage.gaussian_filter(np.where(land, Z, 0.0), t["r"]) / np.maximum(w, 1e-3)
        f = np.clip(ndimage.distance_transform_edt(m) / 4.0, 0, 1) * land       # fades in over 4 m from its edge
        new = Z * (1 - f) + soft * f
    else:
        d = ndimage.distance_transform_edt(~ndimage.binary_erosion(m))
        ij = ndimage.distance_transform_edt(d <= t["out"], return_indices=True)[1]
        new = np.where((d > 0) & (d <= t["out"]), np.minimum(Z, Z[ij[0], ij[1]] + 0.05), Z)
    ok = ~np.isnan(G.Z[rs, cs])
    G.fill[rs, cs] = new
    G.Z[rs, cs] = np.where(ok, new, np.nan)


def _centre(t):
    p = t.get("at") or t.get("centre") or t.get("ring") or t.get("path") or t.get("posts") or t.get("corners") or t.get("land") or t.get("list")
    while isinstance(p[0], (list, tuple)):
        p = p[0]
    return p[0], p[1]


def circle(x, y, r, n=12, a0=0.0):
    return [(x + r * math.cos(a0 + 2 * math.pi * i / n), y + r * math.sin(a0 + 2 * math.pi * i / n)) for i in range(n)]


def lerp(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def light(K, T, G, t):
    x, y = t["at"]
    z, h, r = G.z(x, y), t.get("h", 5.5), t.get("r", 0.55)
    p = K(STEEL)
    p.prism(circle(x, y, 0.075, 8), z, z + h)
    p.loft(circle(x, y, r), z + h, circle(x, y, r * 0.35), z + h + 0.12)
    p.prism(circle(x, y, 0.16, 8), z, z + 0.05)
    if t.get("banner"):
        a = math.radians(t.get("face", 0.0))
        K(t["banner"]).box(x + 0.42 * math.cos(a), y + 0.42 * math.sin(a), z + h - 2.3, 0.66, 0.02, 1.7, a)
        p.beam((x, y, z + h - 0.55), (x + 0.8 * math.cos(a), y + 0.8 * math.sin(a), z + h - 0.55), 0.03)


def timbers(K, T, G, t):
    rnd = random.Random(7)
    for q in t["posts"]:
        x, y, h = q[:3]
        z, w = G.z(x, y) - 0.1, rnd.uniform(0.34, 0.46)
        dx, dy = rnd.uniform(-0.03, 0.03) * h, rnd.uniform(-0.03, 0.03) * h
        ring = circle(x, y, w / 2 * 1.25, 4 if rnd.random() < 0.7 else 8, rnd.uniform(0, 1.5))
        at = lambda v, s=1.0: [(x + (px - x) * s + dx * v, y + (py - y) * s + dy * v) for px, py in ring]
        wood = K(t.get("col") or rnd.choice(("574f48", "4b443f", "655b50")))
        wood.loft(at(0), z, at(0.97, 0.92), z + h * 0.97)
        wood.loft(at(0.97, 0.92), z + h * 0.97, at(1, 0.6), z + h)          # the weathered end
        if t.get("bands"):
            v = rnd.uniform(0.5, 0.68)
            for k in range(rnd.choice((3, 4, 5))):
                v1 = v + 0.32 / h
                K("c33a34" if k % 2 == 0 else "e4e0d8").loft(at(v, 1.03), z + h * v, at(v1, 1.03), z + h * v1)
                v = v1


def steps(K, T, G, t):
    cx, cy = t["centre"]
    r0, r1 = t["r"]
    a0, a1 = (math.radians(v) for v in t["arc"])
    n, m = t.get("n", 5), 18
    top, foot = (G.z(cx + r * math.cos((a0 + a1) / 2), cy + r * math.sin((a0 + a1) / 2)) for r in (r1 + 0.6, r0 - 0.4))
    for k in range(n):
        ra, rb = r0 + (r1 - r0) * k / n, r0 + (r1 - r0) * (k + 1) / n
        z = foot + max(top - foot, 0.35 * n) * (k + 1) / n
        for i in range(m):
            p, q = a0 + (a1 - a0) * i / m, a0 + (a1 - a0) * (i + 0.985) / m
            K("c9bfa6").prism([(cx + r * math.cos(a), cy + r * math.sin(a)) for r, a in ((ra, p), (rb, p), (rb, q), (ra, q))], foot - 0.4, z - 0.06)
            K("dcd3bd").prism([(cx + r * math.cos(a), cy + r * math.sin(a)) for r, a in ((ra - 0.04, p), (rb, p), (rb, q), (ra - 0.04, q))], z - 0.06, z)


def _cut(ring, P):
    """The part of a ring that lies in one slab (convex, anticlockwise)."""
    out = [tuple(p) for p in ring]
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]
        side = lambda p: (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
        src, out = out, []
        for p, q in zip(src, src[1:] + src[:1]):
            u, v = side(p), side(q)
            if u >= 0:
                out.append(p)
            if (u >= 0) != (v >= 0):
                out.append(lerp(p, q, u / (u - v)))
    return out


def _cells(ring, s, d, face):
    """The slabs of a laid surface: their corners, rows shifted by half; the ones on the edge are cut to it."""
    a = math.radians(face)
    ux, uy, vx, vy = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
    ox, oy = ring[0]
    U = [(x - ox) * ux + (y - oy) * uy for x, y in ring]
    V = [(x - ox) * vx + (y - oy) * vy for x, y in ring]
    for j in range(int(min(V) // d), int(max(V) // d) + 1):
        for i in range(int(min(U) // s) - 1, int(max(U) // s) + 1):
            u, v = (i + 0.5 * (j % 2)) * s, j * d
            P = [(ox + (u + p) * ux + (v + q) * vx, oy + (u + p) * uy + (v + q) * vy) for p, q in ((0, 0), (s, 0), (s, d), (0, d))]
            n = sum(C.point_in_ring(p[0], p[1], ring) for p in P)
            if n < 4:
                P = _cut(ring, P)
            if len(P) > 2 and abs(C.signed_area(P)) > 0.02:
                yield P


def paving(K, T, G, t):
    rnd = random.Random(3)
    s, d = t.get("slab", [0.9, 0.6])
    base = t.get("col", ["d8c9a4", "cdbd97", "dfd2b0"])
    for P in _cells(t["ring"], s, d, t.get("face", 0.0)):
        m = (sum(p[0] for p in P) / len(P), sum(p[1] for p in P) / len(P))
        Q = [lerp(p, m, 0.012 / max(s, d) * 2) for p in P]
        K(rnd.choice(base) if isinstance(base, list) else base).add([(x, y, G.z(x, y) + 0.05) for x, y in Q], [list(range(len(Q)))])


def sand(K, T, G, t):
    for P in _cells(t["ring"], 1.0, 1.0, 0.0):
        K(t.get("col", "cdb48c")).add([(x, y, max(G.z(x, y), WATER - 0.3) + 0.04) for x, y in P], [list(range(len(P)))])


def sail(K, T, G, t):
    P = [(x, y, G.z(x, y) + h) for x, y, h in t["corners"]]
    mx, my, mz = (sum(p[i] for p in P) / len(P) for i in range(3))
    n, k = 10, len(P)
    V, Fc = [], []
    for j in range(n + 1):                                  # four corners pulled tight, edges and middle hang in
        for i in range(n + 1):
            u, v = i / n, j / n
            p = lerp(lerp(P[0], P[1], u), lerp(P[3], P[2], u), v)
            pull = 0.16 * max(4 * u * (1 - u) * abs(2 * v - 1) ** 3, 4 * v * (1 - v) * abs(2 * u - 1) ** 3)
            V.append((p[0] + (mx - p[0]) * pull, p[1] + (my - p[1]) * pull, p[2] - 0.5 * 4 * u * (1 - u) * 4 * v * (1 - v)))
    for j in range(n):
        for i in range(n):
            a = j * (n + 1) + i
            Fc.append([a, a + 1, a + n + 2, a + n + 1])
    K(t["col"]).add(V, Fc)
    for x, y, z in P:
        d = math.hypot(x - mx, y - my)
        fx, fy = x + (x - mx) / d * 0.7, y + (y - my) / d * 0.7
        K("d9dcdd").beam((fx, fy, G.z(fx, fy)), (x, y, z + 0.1), 0.16)


def shell(K, T, G, t):
    """Two fans of white ribs opening away from each other, like an open cockle."""
    x, y = t["at"]
    z, r, h, a, n = G.z(x, y), t["r"], t["h"], math.radians(t.get("face", 0.0)), t.get("ribs", 15)
    for side in t.get("sides", [1, -1]):
        for i in range(n):
            f = (i / (n - 1) - 0.5) * 2                     # -1..1 along the fan
            th = a + side * math.pi / 2 - side * f * 1.15
            foot = (x + 0.42 * r * f * math.cos(a), y + 0.42 * r * f * math.sin(a))
            hh, rr = h * (1 - 0.35 * f * f), r * (0.62 + 0.38 * abs(f))
            prev = None
            for k in range(9):                              # the rib curls out as it rises
                v = k / 8
                out = rr * (0.12 * v + 0.88 * v ** 2.2)
                p = (foot[0] + out * math.cos(th), foot[1] + out * math.sin(th), z + hh * math.sin(v * math.pi / 2 * 0.97))
                if prev:
                    K("f1f2f0").beam(prev, p, r * (0.05 + 0.085 * v), 0.09)
                prev = p


def totem(K, T, G, t):
    x, y = t["at"]
    z, h, a = G.z(x, y), t.get("h", 6.0), math.radians(t.get("face", 0.0))
    K("a7a49d").box(x, y, z - 0.1, 0.35, 0.8, h + 0.1, a)
    K("4e5153").box(x + 0.45 * math.sin(a), y - 0.45 * math.cos(a), z + 0.9, 0.2, 0.12, h * 0.45, a)
    if t.get("text"):                                       # letters one above the other: a word down the slab
        w = t["text"]
        for i, ch in enumerate(w):
            if ch != " ":
                T.append((ch, (x + 0.19 * math.cos(a), y + 0.19 * math.sin(a), z + h - 0.35 - i * (h - 1.2) / len(w)), a, 0.3, F._hx("33363a")))


def bollards(K, T, G, t):
    for x, y in t["at"]:                                    # old ship's cleats: a foot, a waist, a mushroom head
        z = G.z(x, y) + 0.04
        b = K("5d6469")
        b.prism(circle(x, y, 0.42, 10), z, z + 0.08)
        b.loft(circle(x, y, 0.26, 10), z + 0.08, circle(x, y, 0.19, 10), z + 0.36)
        b.loft(circle(x, y, 0.19, 10), z + 0.36, circle(x, y, 0.34, 10), z + 0.5)
        b.prism(circle(x, y, 0.34, 10), z + 0.5, z + 0.56)


def seats(K, T, G, t):
    for x, y, a in t["at"]:
        z, a = G.z(x, y) + 0.04, math.radians(a)
        c, s = math.cos(a), math.sin(a)
        for k in (-0.75, 0.75):
            K("8d8f8f").box(x + k * c, y + k * s, z, 0.12, 0.45, 0.4, a)
        for k in (-0.16, 0.0, 0.16):
            K("7c4a35").box(x - k * s, y + k * c, z + 0.4, 1.9, 0.13, 0.05, a)
        if t.get("backs"):
            for k in (0.55, 0.72):
                K("7c4a35").box(x + 0.26 * s, y - 0.26 * c, z + k, 1.9, 0.04, 0.12, a)


def rail(K, p, q, col=STEEL, h=1.05, gap=0.14):
    ln = math.dist(p[:2], q[:2])
    if ln < 0.3:
        return
    m = K(col)
    for v in (0.1, h):
        m.beam((p[0], p[1], p[2] + v), (q[0], q[1], q[2] + v), 0.045)
    n = max(1, int(ln / gap))
    for i in range(n + 1):
        a = lerp(p, q, i / n)
        w = 0.05 if i % 12 == 0 else 0.016
        m.box(a[0], a[1], a[2], w, w, h)


def piles(K, pts, top=4.6):
    for x, y in pts:
        K(DARK).prism(circle(x, y, 0.38, 12), -3.0, WATER + top * 0.62)
        K(WHITE).prism(circle(x, y, 0.4, 12), WATER + top * 0.62, WATER + top)
        K(WHITE).loft(circle(x, y, 0.4, 12), WATER + top, circle(x, y, 0.05, 12), WATER + top + 0.8)


def bridge(K, p, q, w, roof=False):
    """A gangway: deck, truss sides, and a light roof over it when it has one."""
    a = math.atan2(q[1] - p[1], q[0] - p[0])
    sx, sy = -math.sin(a) * w / 2, math.cos(a) * w / 2
    K("7f8386").beam(p, q, w, 0.16)
    n = max(2, int(math.dist(p[:2], q[:2]) / 1.5))
    for s in (-1, 1):
        P, Q = (p[0] + s * sx, p[1] + s * sy, p[2]), (q[0] + s * sx, q[1] + s * sy, q[2])
        rail(K, P, Q, "8e9396", 1.15)
        for i in range(n):
            u, v = lerp(P, Q, i / n), lerp(P, Q, (i + 1) / n)
            K("8e9396").beam((u[0], u[1], u[2] + (0.1 if i % 2 else 1.15)), (v[0], v[1], v[2] + (1.15 if i % 2 else 0.1)), 0.05)
        if roof:
            for i in range(0, n + 1, 2):
                u = lerp(P, Q, i / n)
                K(STEEL).box(u[0], u[1], u[2], 0.09, 0.09, 2.6)
    if roof:
        up = lambda r, z: (r[0], r[1], r[2] + z)
        K("8b9094").beam(up(p, 2.68), up(q, 2.68), w + 0.5, 0.1)


def jetty(K, T, G, t):
    a, b = t["path"][0], t["path"][-1]
    fl = [tuple(p) for p in t["float"]]
    deck = WATER + 0.55
    P, w, fw = [(a[0], a[1], G.z(*a) + 0.1)] + [(p[0], p[1], G.z(*a) + 0.1) for p in t["path"][1:-1]] + [(b[0], b[1], deck + 0.1)], t["w"], t["fw"]
    for p, q in zip(P, P[1:]):
        bridge(K, p, q, w)
    h = math.atan2(fl[1][1] - fl[0][1], fl[1][0] - fl[0][0])
    mx, my, ln = (fl[0][0] + fl[1][0]) / 2, (fl[0][1] + fl[1][1]) / 2, math.dist(*fl)
    K("b9bcbb").box(mx, my, deck - 0.12, ln, fw, 0.12, h)
    K("3c3f41").box(mx, my, WATER - 0.4, ln - 0.1, fw - 0.1, deck - WATER + 0.28, h)
    piles(K, t["piles"], 3.6)


def _roof(K, ring, z, th, fascia="b4b7b6", soffit="d9dbd9"):
    K(fascia).prism(ring, z, z + th)
    m = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
    K(soffit).prism([lerp(p, m, 0.03) for p in ring], z - 0.03, z)


def terminal(K, T, G, t):
    land, low, fl = ([tuple(p) for p in t[k]] for k in ("land", "low", "float"))
    b0, b1 = t["bridge"]
    zf = G.z(*b0) + 0.1
    ring = land[:2] + low[1:3] + [low[3]] if False else [land[0], land[1], low[2], low[3]]
    K("9b9d9b").prism(ring, zf - 0.35, zf)                              # the waiting room stands over the water on piers
    for p in ring + [lerp(ring[0], ring[1], 0.5), lerp(ring[2], ring[3], 0.5)]:
        m = (sum(q[0] for q in ring) / 4, sum(q[1] for q in ring) / 4)
        x, y = lerp(p, m, 0.12)
        K("8a8c8a").prism(circle(x, y, 0.3, 10), -3.0, zf - 0.35)
    K("a3a5a2").beam((b0[0], b0[1], zf - 0.1), (b1[0], b1[1], zf - 0.1), 2.6, 0.25)
    dx, dy = b1[0] - b0[0], b1[1] - b0[1]
    ln = math.hypot(dx, dy)
    for s in (-1.25, 1.25):
        ox, oy = -dy / ln * s, dx / ln * s
        rail(K, (b0[0] + ox, b0[1] + oy, zf), (b1[0] + ox, b1[1] + oy, zf))
    # the street-side wall: grey panels, slot windows, the blue name board; glass at the end; open to the river
    A, B = land[0], land[1]
    a = math.atan2(B[1] - A[1], B[0] - A[0])
    L0, H = math.dist(A, B), 4.3
    put = lambda u, v: (A[0] + math.cos(a) * u - math.sin(a) * v, A[1] + math.sin(a) * u + math.cos(a) * v)
    u0 = t.get("open", 4.2)                                              # the way in, under the long slotted fascia
    n = int((L0 - u0) / 1.25)
    for i in range(n):
        x, y = put(u0 + (i + 0.5) * (L0 - u0) / n, -0.2)
        for z0, z1 in ((0, 1.35), (1.37, 2.75), (2.77, H)):
            K("aeaca3").box(x, y, zf + z0, (L0 - u0) / n - 0.02, 0.16, z1 - z0, a)
    for u in (u0 + 1.5, u0 + 2.4, u0 + 3.3):
        x, y = put(u, -0.1)
        K(DARK).box(x, y, zf + 0.7, 0.3, 0.06, 1.9, a)
    x, y = put(u0 / 2, -0.2)
    K("aeaca3").box(x, y, zf + 2.7, u0, 0.16, H - 2.7, a)
    for i in range(12):
        x, y = put(0.3 + i * (u0 - 0.5) / 11, -0.1)
        K(DARK).box(x, y, zf + 3.0 + 0.25 * (i % 2), 0.09, 0.05, 0.7, a)
    x, y = put(L0 - 2.6, -0.08)
    K("1b5fa8").box(x, y, zf + H - 0.85, 4.4, 0.06, 0.62, a)
    fx, fy = put(L0 - 2.6, -0.03)
    T.append((t.get("sign", ""), (fx, fy, zf + H - 0.54), a + math.pi / 2, 0.36, F._hx("ffffff")))
    C0, D0 = low[2], low[3]
    for p, q in ((B, C0),):                                             # glazed end wall
        aa, m = math.atan2(q[1] - p[1], q[0] - p[0]), lerp(p, q, 0.5)
        K.glass.box(m[0], m[1], zf + 0.1, math.dist(p, q) - 0.5, 0.04, 2.8, aa)
        for i in range(5):
            x, y = lerp(p, q, 0.04 + 0.23 * i)
            K("4c5054").box(x, y, zf, 0.08, 0.1, 3.0, aa)
    rail(K, (*lerp(C0, D0, 0.03), zf), (*lerp(C0, D0, 0.7), zf))
    for i in range(5):
        x, y = lerp(lerp(C0, D0, 0.04 + 0.23 * i), lerp(B, A, 0.04 + 0.23 * i), 0.1)
        K("d2d5d5").box(x, y, zf, 0.16, 0.16, 3.0, a)
    _roof(K, land, zf + H, 0.28)
    _roof(K, low, zf + 3.1, 0.3)
    g0, g1 = t["gangway"]
    deck = WATER + 0.9
    bridge(K, (g0[0], g0[1], zf), (g1[0], g1[1], deck), 2.3, roof=True)
    m = (sum(p[0] for p in fl) / 4, sum(p[1] for p in fl) / 4)
    K("8f9290").prism([lerp(p, m, 0.03) for p in fl], deck - 0.15, deck)
    K("3a3d40").prism([lerp(p, m, 0.05) for p in fl], WATER - 0.5, deck - 0.15)
    for i in range(5):
        for e0, e1, v in ((fl[0], fl[1], 0.3), (fl[3], fl[2], -0.0)):
            x, y = lerp(lerp(e0, e1, 0.06 + 0.22 * i), m, 0.12)
            K("d2d5d5").box(x, y, deck, 0.14, 0.14, 2.75, a)
    _roof(K, fl, deck + 2.75, 0.42, "9ea2a4")
    rail(K, (*lerp(fl[0], m, 0.05), deck), (*lerp(fl[1], m, 0.05), deck))
    piles(K, t["piles"], 5.4)


def ferry(K, T, G, t):
    """A CityCat: two blue and white hulls, a long window band, a wheelhouse, open decks front and back. 'face': the way the bow points."""
    x, y = t["at"]
    a, ln, w = math.radians(t["face"]), t["len"], t["w"]
    pt = lambda u, v: (x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a))
    P = lambda R: [pt(u, v) for u, v in R]
    h = ln / 2
    for s in (-1, 1):
        o = s * w * 0.34
        ring = [(-h, o - 0.85), (h - 4, o - 0.85), (h, o), (h - 4, o + 0.85), (-h, o + 0.85)]
        K("1f6fb8").loft(P([(u * 0.97, o + (v - o) * 0.8) for u, v in ring]), WATER - 0.4, P(ring), WATER + 1.0)
    K(WHITE).prism(P([(-h, -w / 2), (h - 5, -w / 2), (h - 0.6, -w * 0.3), (h - 0.6, w * 0.3), (h - 5, w / 2), (-h, w / 2)]), WATER + 1.0, WATER + 1.45)
    c0, c1 = -h + 5.0, h - 5.5
    cab = [(c0, -w / 2 + 0.5), (c1, -w / 2 + 0.5), (c1 + 1.6, -w * 0.22), (c1 + 1.6, w * 0.22), (c1, w / 2 - 0.5), (c0, w / 2 - 0.5)]
    K(WHITE).prism(P(cab), WATER + 1.45, WATER + 2.1)
    K.glass.prism(P([(u, v * 0.985) for u, v in cab]), WATER + 2.1, WATER + 3.15)
    for i in range(12):
        u = c0 + 0.3 + i * (c1 - c0 - 0.6) / 11
        for s in (-1, 1):
            q = pt(u, s * (w / 2 - 0.5))
            K(WHITE).box(q[0], q[1], WATER + 2.1, 0.16, 0.08, 1.05, a)
    K(WHITE).prism(P([(u * 1.01, v * 1.04) for u, v in cab]), WATER + 3.15, WATER + 3.4)
    K("f2c335").prism(P([(c0, -w / 2 + 0.44), (c1, -w / 2 + 0.44), (c1, -w / 2 + 0.52), (c0, -w / 2 + 0.52)]), WATER + 1.5, WATER + 1.72)
    K("f2c335").prism(P([(c0, w / 2 - 0.52), (c1, w / 2 - 0.52), (c1, w / 2 - 0.44), (c0, w / 2 - 0.44)]), WATER + 1.5, WATER + 1.72)
    house = [(1.0, -1.5), (4.0, -1.3), (4.6, 0), (4.0, 1.3), (1.0, 1.5)]
    K.glass.prism(P(house), WATER + 3.7, WATER + 4.6)
    K(WHITE).prism(P([(u - 0.05, v * 1.05) for u, v in house]), WATER + 3.4, WATER + 3.7)
    K(WHITE).prism(P([(u * 1.03, v * 1.12) for u, v in house]), WATER + 4.6, WATER + 4.8)
    q = pt(0.6, 0)
    K(STEEL).box(q[0], q[1], WATER + 3.4, 0.12, 0.12, 3.0, a)
    for i in range(3):                                                   # the seats on the back deck
        for k in range(4):
            q = pt(-h + 1.4 + i * 1.2, (k - 1.5) * 1.3)
            K("e8e9ea").box(q[0], q[1], WATER + 1.45, 0.45, 1.0, 0.45, a)
    for s in (-1, 1):
        rail(K, (*pt(-h, s * w / 2), WATER + 1.45), (*pt(c0, s * w / 2), WATER + 1.45), STEEL, 1.0, 0.5)
        rail(K, (*pt(c1 + 0.5, s * w * 0.45), WATER + 1.45), (*pt(h - 0.7, s * w * 0.28), WATER + 1.45), STEEL, 1.0, 0.5)


def boat(K, T, G, t):
    x, y = t["at"]
    a, ln = math.radians(t["face"]), t["len"]
    w = ln * 0.3
    R = [(-0.5, -0.36), (-0.1, -0.5), (0.25, -0.36), (0.5, 0), (0.25, 0.36), (-0.1, 0.5), (-0.5, 0.36)]
    P = lambda k, s, zoff=0.0: [(x + u * ln * s * math.cos(a) - v * w * k * math.sin(a), y + u * ln * s * math.sin(a) + v * w * k * math.cos(a)) for u, v in R]
    K(t.get("col", "eceeee")).loft(P(0.6, 0.86), WATER - 0.3, P(1, 1), WATER + 0.95)
    K("2f5f8f").loft(P(0.99, 0.97), WATER + 0.62, P(1.015, 1.004), WATER + 0.78)
    K("d8d4c8").prism(P(0.94, 0.96), WATER + 0.95, WATER + 1.0)
    K("eceeee").loft(P(0.62, 0.5), WATER + 1.0, P(0.5, 0.42), WATER + 1.5)
    if t.get("mast"):
        m = (x + ln * 0.08 * math.cos(a), y + ln * 0.08 * math.sin(a))
        top = WATER + 1.2 + ln * 1.15
        K("d5d8da").beam((m[0], m[1], WATER + 1), (m[0], m[1], top), 0.13)
        e = (x - ln * 0.42 * math.cos(a), y - ln * 0.42 * math.sin(a), WATER + 2.3)
        K("3e5f86").beam((m[0], m[1], WATER + 2.3), e, 0.24)
        for u in (0.49, -0.49):
            K("6b6f72").beam((x + u * ln * math.cos(a), y + u * ln * math.sin(a), WATER + 1), (m[0], m[1], top - 0.2), 0.02)


def pool(K, T, G, t):
    ring = [tuple(p) for p in t["ring"]]
    z = max(G.z(*p) for p in ring) + 0.12
    m = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
    out = [(p[0] + (p[0] - m[0]) / math.dist(p, m) * t.get("deck", 1.2), p[1] + (p[1] - m[1]) / math.dist(p, m) * t.get("deck", 1.2)) for p in ring]
    n = len(ring)
    for i in range(n):
        K("d8d6ce").prism([out[i], out[(i + 1) % n], ring[(i + 1) % n], ring[i]], z - 0.5, z)
    K("3f9fb4").add([(x, y, z - 0.08) for x, y in ring], [list(range(n))])


def pergola(K, T, G, t):
    x, y = t["at"]
    w, d, h = t["size"]
    z, a = G.z(x, y), math.radians(t.get("face", 0.0))
    c, s = math.cos(a), math.sin(a)
    m = K(t.get("col", WHITE))
    for i in (-0.5, 0.5):
        for j in (-0.5, 0.5):
            m.box(x + w * i * c - d * j * s, y + w * i * s + d * j * c, z, 0.16, 0.16, h, a)
        m.box(x - d * i * s, y + d * i * c, z + h, w + 0.2, 0.12, 0.2, a)
    for k in range(int(w / 0.3) + 1):
        u = -w / 2 + k * 0.3
        m.box(x + u * c, y + u * s, z + h + 0.2, 0.05, d + 0.5, 0.14, a)


def fence(K, T, G, t):
    for p, q in zip(t["path"], t["path"][1:]):
        n = max(1, int(math.dist(p, q) / 4))
        for i in range(n):
            u, v = lerp(p, q, i / n), lerp(p, q, (i + 1) / n)
            rail(K, (*u, G.z(*u) + 0.04), (*v, G.z(*v) + 0.04), t.get("col", STEEL), t.get("h", 1.1))


def rocks(K, T, G, t):
    rnd = random.Random(11)
    for p, q in zip(t["path"], t["path"][1:]):
        for i in range(int(math.dist(p, q) * t["w"] * 1.6)):
            x, y = lerp(p, q, rnd.random())
            a = math.atan2(q[1] - p[1], q[0] - p[0])
            o = rnd.uniform(-0.5, 0.5) * t["w"]
            x, y, r = x - math.sin(a) * o, y + math.cos(a) * o, rnd.uniform(0.22, 0.55)
            z, tw, m = max(G.z(x, y), -0.6), rnd.uniform(0, 6), K(rnd.choice(("6f6c67", "85817a", "5c5a57", "97918a")))
            ox, oy, top = rnd.uniform(-.2, .2) * r, rnd.uniform(-.2, .2) * r, r * rnd.uniform(0.5, 0.9)
            R = [[(px + rnd.uniform(-.2, .2) * r, py + rnd.uniform(-.2, .2) * r) for px, py in circle(x + ox * v, y + oy * v, r * k, 7, tw)] for k, v in ((0.85, 0), (1.0, 0.5), (0.5, 1))]
            m.loft(R[0], z - 0.25, R[1], z + top * 0.4)
            m.loft(R[1], z + top * 0.4, R[2], z + top)



def ribbon(path, w):
    """The two edges of a strip along a line."""
    return C.offset_line(path, w / 2), C.offset_line(path, -w / 2)


def path(K, T, G, t):
    pts = [tuple(t["path"][0])]
    for p, q in zip(t["path"], t["path"][1:]):
        n = max(1, int(math.dist(p, q) / 1.5))
        pts += [lerp(p, q, (i + 1) / n) for i in range(n)]
    a, b = ribbon(pts, t["w"])
    up = lambda p: (p[0], p[1], G.z(*p) + 0.05)
    for i in range(len(pts) - 1):
        m0, m1 = lerp(a[i], b[i], 0.5), lerp(a[i + 1], b[i + 1], 0.5)
        K(t.get("col", "cbc3b3")).add([up(a[i]), up(m0), up(b[i]), up(b[i + 1]), up(m1), up(a[i + 1])], [[0, 1, 4, 5], [1, 2, 3, 4]])
        if i % 2 == 0:                                      # a sawn joint every 3 m
            K("a39c8f").beam((*a[i][:2], G.z(*a[i]) + 0.046), (*b[i][:2], G.z(*b[i]) + 0.046), 0.03, 0.02)


def wall(K, T, G, t):
    for p, q in zip(t["path"], t["path"][1:]):
        z = min(G.z(*p), G.z(*q))
        a = math.atan2(q[1] - p[1], q[0] - p[0])
        K(t.get("col", "eceae4")).box((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, z - 0.3, math.dist(p, q), t.get("w", 0.25), t["h"] + 0.3, a)


def shrubs(K, T, G, t):
    rnd = random.Random(5)
    for p, q in zip(t["path"], t["path"][1:]):
        a = math.atan2(q[1] - p[1], q[0] - p[0])
        for i in range(int(math.dist(p, q) * t["w"] * 1.3)):
            u, o, r = rnd.random(), rnd.uniform(-0.5, 0.5) * t["w"], rnd.uniform(0.3, 0.6)
            x, y = lerp(p, q, u)
            x, y = x - math.sin(a) * o, y + math.cos(a) * o
            z, h, c = G.z(x, y), t.get("h", 0.8) * rnd.uniform(0.6, 1.25), K(rnd.choice(("4d6334", "5d7340", "6f7d4b", "7f7c4e", "3f5630")))
            for k in range(9):                              # a tussock: leaves leaning out from one foot
                th, l = rnd.uniform(0, 6.28), rnd.uniform(0.7, 1.1)
                c.loft(circle(x, y, 0.09, 3, th), z - 0.03, circle(x + r * l * math.cos(th), y + r * l * math.sin(th), 0.02, 3, th), z + h * rnd.uniform(0.55, 1.0))


def deck(K, T, G, t):
    ring, z = [tuple(p) for p in t["ring"]], t["z"]
    K("6c675f").prism(ring, z - 0.6, z)
    for P in _cells(ring, 6.0, 6.0, t.get("face", 0.0)):
        m = (sum(p[0] for p in P) / len(P), sum(p[1] for p in P) / len(P))
        K("57524b").prism(circle(m[0], m[1], 0.25, 8), -3.0, z - 0.6)


def _box3(K, col, x, y, z, ln, w, h, a):
    """A shipping container: ribbed sides, a frame, door bars at one end."""
    c, s = math.cos(a), math.sin(a)
    b = K(col)
    b.box(x, y, z, ln - 0.1, w - 0.1, h - 0.05, a)
    for v in (z, z + h - 0.16):
        for o in (-1, 1):
            b.box(x - s * o * (w / 2 - 0.05), y + c * o * (w / 2 - 0.05), v, ln, 0.1, 0.14, a)
    for i in (-1, 1):
        for o in (-1, 1):
            b.box(x + c * i * (ln / 2 - 0.08) - s * o * (w / 2 - 0.08), y + s * i * (ln / 2 - 0.08) + c * o * (w / 2 - 0.08), z, 0.16, 0.16, h, a)
    n = max(2, int(ln / 0.55))
    for k in range(n):
        u = (k + 0.5) / n * (ln - 0.3) - (ln - 0.3) / 2
        for o in (-1, 1):
            b.box(x + c * u - s * o * (w / 2 - 0.045), y + s * u + c * o * (w / 2 - 0.045), z + 0.14, 0.24, 0.04, h - 0.3, a)
    for o in (-0.6, -0.2, 0.2, 0.6):
        K("b9bcbc").box(x + c * (ln / 2) - s * o, y + s * (ln / 2) + c * o, z + 0.2, 0.04, 0.04, h - 0.4, a)


def containers(K, T, G, t):
    for x, y, ln, w, turn, lv, col in t["list"]:
        z = t["z"] if "z" in t else G.z(x, y)
        for k in range(lv):
            _box3(K, col, x, y, z + k * 2.62, ln, w, 2.6, math.radians(turn))
        if lv == 1 and ln > 5 and t.get("stalls"):          # a food stall: the side let down, a counter and dark kitchen behind
            a = math.radians(turn)
            for o in (-1, 1):
                K("232527").box(x - math.sin(a) * o * w / 2, y + math.cos(a) * o * w / 2, z + 1.0, ln * 0.6, 0.06, 1.15, a)
                K("8c5a3a").box(x - math.sin(a) * o * (w / 2 + 0.15), y + math.cos(a) * o * (w / 2 + 0.15), z + 0.95, ln * 0.62, 0.35, 0.05, a)


def marquee(K, T, G, t):
    P = [tuple(p) for p in t["corners"]]
    z, h, rise = t["z"] if "z" in t else G.z(*P[0]), t["h"], t["rise"]
    n = 14 if t.get("arch") else 2
    low = 0.0 if t.get("arch") else h
    prof = [(i / n, low + (h + rise - low) * math.sin(math.pi * i / n) ** 0.75 if t.get("arch") else h + rise * (1 - abs(2 * i / n - 1))) for i in range(n + 1)]
    A = [(*lerp(P[0], P[1], u), z + v) for u, v in prof]
    B = [(*lerp(P[3], P[2], u), z + v) for u, v in prof]
    ln = math.dist(P[1], P[2])
    m = max(1, int(ln / 5))
    for j in range(m):                                      # one sheet per bay, a rib between them
        p0, p1 = (j + 0.01) / m, (j + 0.99) / m
        a, b = [lerp(p, q, p0) for p, q in zip(A, B)], [lerp(p, q, p1) for p, q in zip(A, B)]
        K(t.get("col", "f0f0ee")).add(a + b, [[i, i + 1, n + 2 + i, n + 1 + i] for i in range(n)])
    for j in range(m + 1):
        a = [lerp(p, q, j / m) for p, q in zip(A, B)]
        for p, q in zip(a, a[1:]):
            K("c9ccce").beam(p, q, 0.14)
        for e in (a[0], a[-1]):
            K("c9ccce").beam((e[0], e[1], z), e, 0.14)
    if not t.get("open"):
        for a in (A, B):
            K("e4e4e2").add(a + [(a[-1][0], a[-1][1], z + min(2.6, h)), (a[0][0], a[0][1], z + min(2.6, h))], [list(range(n + 3))])


def umbrellas(K, T, G, t):
    for x, y, r, col in t["at"]:
        z = t["z"] if "z" in t else G.z(x, y)
        K("d5d5d2").prism(circle(x, y, 0.04, 6), z, z + 2.9)
        K(col).loft(circle(x, y, r, 8), z + 2.35, circle(x, y, 0.06, 8), z + 2.95)
        K("8a5f41").prism(circle(x, y, 0.55, 8), z + 0.7, z + 0.76)
        for k in range(4):
            K("8a5f41").box(x + 0.95 * math.cos(k * 1.57 + 0.8), y + 0.95 * math.sin(k * 1.57 + 0.8), z, 0.38, 0.38, 0.46, k)


def board(K, T, G, t):
    x, y = t["at"]
    a = math.radians(t["face"])
    K(t["col"]).box(x, y, t["z"], 0.1, t["w"], t["h"], a)
    if t.get("text"):
        T.append((t["text"], (x + 0.07 * math.cos(a), y + 0.07 * math.sin(a), t["z"] + t["h"] / 2), a, t["size"], F._hx(t["fg"])))


def court(K, T, G, t):
    """Tennis courts in a row: green surround, blue court with its white lines, nets, a wire fence round them all."""
    P = [tuple(p) for p in t["corners"]]
    at = lambda u, v: lerp(lerp(P[0], P[1], u), lerp(P[3], P[2], u), v)
    up = lambda p, d: (p[0], p[1], G.z(*p) + d)
    n, wd, dp = t["n"], math.dist(P[0], P[1]) / t["n"], math.dist(P[1], P[2])
    def quad(u0, u1, v0, v1, d, col):
        k = max(1, int((v1 - v0) * dp / 3))
        for i in range(k):
            a, b = v0 + (v1 - v0) * i / k, v0 + (v1 - v0) * (i + 1) / k
            K(col).add([up(at(u0, a), d), up(at(u1, a), d), up(at(u1, b), d), up(at(u0, b), d)], [[0, 1, 2, 3]])
    quad(0, 1, 0, 1, 0.05, "7f9a72")
    a = math.atan2(P[1][1] - P[0][1], P[1][0] - P[0][0])
    for i in range(n):
        c = (i + 0.5) / n
        hw, hd = 5.49 / wd / n, 11.89 / dp
        quad(c - hw, c + hw, 0.5 - hd, 0.5 + hd, 0.06, "5f7fae")
        lw, ld = 0.06 / wd / n, 0.06 / dp
        s = 4.115 / wd / n
        for u in (c - hw, c - s, c + s, c + hw):
            quad(u - lw, u + lw, 0.5 - hd, 0.5 + hd, 0.07, "f2f2ee")
        for v, e in ((0.5 - hd, hw), (0.5 + hd, hw), (0.5 - 6.4 / dp, s), (0.5 + 6.4 / dp, s)):
            quad(c - e, c + e, v - ld, v + ld, 0.07, "f2f2ee")
        quad(c - lw, c + lw, 0.5 - 6.4 / dp, 0.5 + 6.4 / dp, 0.07, "f2f2ee")
        p = at(c, 0.5)
        K("2b2f2c").box(p[0], p[1], G.z(*p) + 0.1, 12.2, 0.03, 0.85, a)
        K("f2f2ee").box(p[0], p[1], G.z(*p) + 0.93, 12.2, 0.05, 0.07, a)
    lines = [(at(0, 0), at(1, 0)), (at(1, 0), at(1, 1)), (at(1, 1), at(0, 1)), (at(0, 1), at(0, 0))] + [(at(i / n, 0), at(i / n, 1)) for i in range(1, n)]
    for p, q in lines:
        k = max(1, int(math.dist(p, q) / 3))
        h = t.get("h", 3.4)
        for i in range(k + 1):
            m = lerp(p, q, i / k)
            K("3a3f40").box(m[0], m[1], G.z(*m), 0.06, 0.06, h)
        for v in (0.1, 0.9, 1.7, 2.5, h):
            K("3a3f40").beam((*p, G.z(*p) + v), (*q, G.z(*q) + v), 0.03)


def level(G):
    """The laser scan's ground also holds what floats or stands on it: a pontoon, a moored boat, a wide sculpture. Take
    those bumps out before the ground is built: back to river under what floats, level with its rim under a shell."""
    import numpy as np
    for t in notes():
        x, y = _centre(t)
        if not (G.x0 < x < G.x1 and G.y0 < y < G.y1):
            continue
        k, runs = t["kind"], []                             # (from, to, half width)
        if k in ("smooth", "terrace"):
            _relief(G, t)
        if k == "jetty":
            a, b = t["path"][0], t["path"][-1]
            runs = [(lerp(a, b, 0.3), b, t["w"] / 2 + 1.2), (*t["float"], t["fw"] / 2 + 2.6)]
        elif k == "terminal":
            f, g = t["float"], t["gangway"]
            runs = [(lerp(f[0], f[3], 0.5), lerp(f[1], f[2], 0.5), 5.0), (*g, 2.4), (lerp(t["land"][0], t["low"][3], 0.5), lerp(t["land"][1], t["low"][2], 0.5), 5.0)]
        elif k in ("ferry", "boat"):
            a, h = math.radians(t["face"]), t["len"] / 2
            runs = [((x - h * math.cos(a), y - h * math.sin(a)), (x + h * math.cos(a), y + h * math.sin(a)), t.get("w", 5) / 2 + 1.5)]
        elif k == "shell":
            rim = [G.z(*p) for p in circle(x, y, t["r"] * 1.35, 12)]
            runs = [((x, y), (x, y), t["r"] * 1.2)]
        for a, b, w in runs:
            x0, x1, y0, y1 = min(a[0], b[0]) - w, max(a[0], b[0]) + w, min(a[1], b[1]) - w, max(a[1], b[1]) + w
            c0, c1, r0, r1 = int(x0 - G.x0), int(x1 - G.x0) + 1, int(G.y1 - y1), int(G.y1 - y0) + 1
            X, Y = np.meshgrid(np.arange(c0, c1) + 0.5 + G.x0, G.y1 - 0.5 - np.arange(r0, r1))
            dx, dy = b[0] - a[0], b[1] - a[1]
            u = np.clip(((X - a[0]) * dx + (Y - a[1]) * dy) / max(dx * dx + dy * dy, 1e-6), 0, 1)
            hit = np.hypot(X - a[0] - u * dx, Y - a[1] - u * dy) < w
            if k != "shell":
                G.Z[r0:r1, c0:c1][hit] = G.fill[r0:r1, c0:c1][hit] = -0.4
            else:
                rs = sorted(rim)[len(rim) // 2]
                G.Z[r0:r1, c0:c1][hit] = G.fill[r0:r1, c0:c1][hit] = rs


def build(T, G, col):
    """Every noted thing on the tiles being built. Words go to T (street_detail's sign list)."""
    K, done = F.Kit(), {}
    for t in notes():
        x, y = _centre(t)
        if not (G.x0 < x < G.x1 and G.y0 < y < G.y1 and G.has(x, y)):
            continue
        globals()[t["kind"]](K, T, G, t)
        done[t["kind"]] = done.get(t["kind"], 0) + 1
    objs = []
    for key, (mb, rgb) in [("glass", (K.glass, None))] + list(K.bufs.items()):
        ob = mb.object("street_park_" + key, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_park_" + key, rgb or (0.03, 0.045, 0.05), shader="render" if rgb else "glass")
            objs.append(ob.name)
    return {"things": done, "objects": objs}
