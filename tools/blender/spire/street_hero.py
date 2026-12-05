"""Buildings modelled piece by piece for street views (tools/city/hero_buildings.json).

A LiDAR box with a painted window grid is fine from the air and wrong from the footpath. A hero building is
built the way it stands: walls and parapets, a two-storey verandah with posts, deck, balustrade and a ribbed
roof, real doors and windows with frames and sills, canvas dome awnings, sign boards with their words, the
weatherboard annexe, the garden bed, cafe umbrellas, and the power poles and wires beside it.

Plan sizes come from the aerial photo; heights and openings are noted by eye from the street. clear() cuts the
old box out of the loaded tile before build() puts the real thing in its place.
"""
import json
import math
import os
import random

import layout as L
import common as C

SPEC = os.path.join(L.REPO, "tools", "city", "hero_buildings.json")


def specs():
    return json.load(open(SPEC))["buildings"] if os.path.exists(SPEC) else []


def rects(b):
    """The roofs of one hero building: its body, verandah side, annexe and the neighbour modelled with it."""
    x0, y0, x1, y1 = b["body"]
    v = b.get("verandah") or {}
    a = b.get("awning") or {}
    out = [[x0 - v.get("out", 0.0), y0 - max(v.get("south_out", 0.0), a.get("south_out", 0.0)), x1 + a.get("out", 0.0), y1]]
    return out + [b[k]["rect"] for k in ("annexe", "neighbour") if b.get(k)]


def _hx(s):
    return tuple((int(s[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4))


class Face:
    """One wall of an axis-aligned rect: u runs along it, out is its outward normal."""

    def __init__(self, r, side):
        x0, y0, x1, y1 = r
        self.o, self.u, self.n, self.len = {"W": ((x0, y0), (0, 1), (-1, 0), y1 - y0), "E": ((x1, y0), (0, 1), (1, 0), y1 - y0),
                                            "S": ((x0, y0), (1, 0), (0, -1), x1 - x0), "N": ((x0, y1), (1, 0), (0, 1), x1 - x0)}[side]
        self.h = math.atan2(self.u[1], self.u[0])
        self.a = math.atan2(self.n[1], self.n[0])
        self.right = 1.0 if (-self.n[1]) * self.u[0] + self.n[0] * self.u[1] > 0 else -1.0   # the viewer's right, along u

    def p(self, u, out=0.0):
        return (self.o[0] + self.u[0] * u + self.n[0] * out, self.o[1] + self.u[1] * u + self.n[1] * out)

    def box(self, buf, u, out, z, w, d, hgt):
        x, y = self.p(u, out)
        buf.box(x, y, z, w, d, hgt, self.h)


class Kit:
    def __init__(self):
        self.bufs = {}
        self.glass = C.MeshBuf()

    def __call__(self, rgb):
        key = "%02x%02x%02x" % tuple(min(255, int(v ** (1 / 2.2) * 255 + 0.5)) for v in rgb)
        if key not in self.bufs:
            self.bufs[key] = (C.MeshBuf(), rgb)
        return self.bufs[key][0]


def opening(K, F, u, z, kind, wall, trim, w=None, dome=False):
    """A door or window on face F at u, floor level z: glass, frame, bars, sill, and a canvas dome if it has one."""
    w, h, sill = {"french": (1.5, 2.45, 0.12), "sash": (0.95, 1.55, 1.0), "shop": (w or 3.0, 2.2, 0.55), "door": (1.1, 2.5, 0.05)}[kind]
    z0 = z + sill
    fr, bar = K(trim), K(trim)
    F.box(K.glass, u, 0.02, z0, w, 0.05, h)
    F.box(fr, u, 0.05, z0 + h, w + 0.16, 0.12, 0.08)
    for s in (-1, 1):
        F.box(fr, u + s * (w / 2 + 0.04), 0.05, z0, 0.08, 0.12, h)
    if kind != "door":
        F.box(fr, u, 0.05, z0 - 0.07, w + 0.16, 0.12, 0.07)
    if kind == "french":
        F.box(bar, u, 0.05, z0, 0.08, 0.09, h)
        F.box(bar, u, 0.05, z0 + h - 0.45, w, 0.09, 0.05)
        for s in (-1, 1):
            for f in (0.3, 0.6):
                F.box(bar, u + s * w / 4, 0.05, z0 + (h - 0.45) * f, w / 2 - 0.08, 0.07, 0.03)
            F.box(bar, u + s * 0.04, 0.05, z0, 0.02, 0.1, 0.1)
    elif kind == "sash":
        F.box(bar, u, 0.05, z0 + h / 2, w, 0.09, 0.05)
        F.box(K(wall), u, 0.1, z0 - 0.13, w + 0.3, 0.2, 0.06)                 # the sill
    elif kind == "shop":
        n = max(2, int(round(w / 1.1)))
        for i in range(1, n):
            F.box(bar, u - w / 2 + w * i / n, 0.05, z0, 0.05, 0.09, h)
        F.box(bar, u, 0.05, z0 + h - 0.5, w, 0.09, 0.05)
        F.box(K(tuple(v * 0.8 for v in wall)), u, 0.04, z, w + 0.16, 0.1, sill - 0.07)   # stall riser
    else:
        F.box(bar, u, 0.05, z0 + 2.1, w, 0.09, 0.05)
        F.box(bar, u + 0.38, 0.09, z0 + 1.0, 0.04, 0.06, 0.16)                # the handle
    if dome:
        top = z0 + h
        rw, pr, hg, zb = w / 2 + 0.14, 0.62, 0.66, top - 0.3
        verts, faces, na, ne = [], [], 10, 5
        for j in range(ne + 1):
            e = math.pi / 2 * j / ne
            for i in range(na + 1):
                a = math.pi * i / na
                x, y = F.p(u + rw * math.cos(a) * math.cos(e), 0.03 + pr * math.sin(a) * math.cos(e))
                verts.append((x, y, zb + hg * math.sin(e)))
        for j in range(ne):
            for i in range(na):
                q = j * (na + 1) + i
                faces.append([q, q + 1, q + na + 2, q + na + 1])
        K((0.012, 0.012, 0.014)).add(verts, faces)


def verandah(K, b, zb, trim):
    x0, y0, x1, y1 = b["body"]
    v = b["verandah"]
    xw, ys, xe = x0 - v["out"], y0 - v["south_out"], v["south_to"]
    fl, ev = zb + b["floor"], zb + b["eave"]
    edge = ev - 0.52
    dark, deck, roof = K(trim), K((0.2, 0.19, 0.18)), K(_hx(v["roof"]))
    line = [(xw, y1), (xw, ys), (xe, ys)]                                      # the outer edge, north to the corner then east
    deck.prism([(xw, y1), (xw, ys), (xe, ys), (xe, y0), (x0, y0), (x0, y1)], fl - 0.2, fl)
    posts = [(xw, y1 - (y1 - ys) * i / 4) for i in range(5)] + [(xw + (xe - xw) * i / 2, ys) for i in (1, 2)]
    for px, py in posts:
        dark.box(px + 0.07 * (1 if px == xw else 0), py + 0.07 * (1 if py == ys else -1 if py == y1 else 0), zb - 0.3, 0.13, 0.13, edge - zb + 0.3)
        for dx, dy in ((0.28, 0), (-0.28, 0), (0, 0.28), (0, -0.28)):         # little brackets under the beam
            dark.beam((px + 0.07, py, edge - 0.32), (px + 0.07 + dx, py + dy, edge - 0.04), 0.04)
    rail = line + [(xe, y0)]
    for (ax, ay), (bx, by) in zip(rail, rail[1:]):
        ln = math.dist((ax, ay), (bx, by))
        ux, uy = (bx - ax) / ln, (by - ay) / ln
        ix, iy = ax + 0.07 * (1 if ax == xw else 0), ay                         # keep the rail on the deck
        for zz, s in ((fl + 1.02, 0.06), (fl + 0.1, 0.05)):
            dark.beam((ax + 0.07, ay + 0.07, zz), (bx + 0.07 if bx == xw else bx, by + 0.07 if by == ys else by, zz), s)
        for i in range(int(ln / 0.115)):
            t = (i + 0.5) * 0.115
            px, py = ax + ux * t + 0.07, ay + uy * t + (0.07 if ay == ys and by == ys else 0.0)
            dark.box(px, py, fl + 0.12, 0.022, 0.022, 0.9)
        dark.beam((ax + 0.07, ay + 0.07, fl - 0.14), (bx + 0.07 if bx == xw else bx, by + 0.07 if by == ys else by, fl - 0.14), 0.05, 0.3)   # deck fascia
    for (ax, ay), (bx, by) in zip(line, line[1:]):                              # the beam on the posts, and the gutter
        dark.beam((ax + 0.07, ay + 0.07, edge - 0.02), (bx + 0.07, by + 0.07, edge - 0.02), 0.11, 0.2)
    xo, yo = xw - 0.3, ys - 0.3
    lo = edge + 0.1
    roof.add([(x0, y1, ev), (x0, y0, ev), (xo, yo, lo), (xo, y1, lo)], [[0, 1, 2, 3]])
    roof.add([(x0, y0, ev), (xe, y0, ev), (xe, yo, lo), (xo, yo, lo)], [[0, 1, 2, 3]])
    roof.add([(x0, y1, ev - 0.04), (x0, y0, ev - 0.04), (xo, yo, lo - 0.04), (xo, y1, lo - 0.04)], [[3, 2, 1, 0]])
    y = y0 + 0.1
    while y < y1:                                                              # the ribs of the sheet
        roof.beam((x0, y, ev + 0.015), (xo, y, lo + 0.015), 0.035)
        y += 0.2
    x = x0 + 0.1
    while x < xe:
        roof.beam((x, y0, ev + 0.015), (x, yo, lo + 0.015), 0.035)
        x += 0.2
    roof.beam((x0, y0, ev + 0.02), (xo, yo, lo + 0.02), 0.09)                   # the hip
    g = K((0.55, 0.56, 0.57))
    g.beam((xo, y1, lo - 0.05), (xo, yo, lo - 0.05), 0.12)
    g.beam((xo, yo, lo - 0.05), (xe, yo, lo - 0.05), 0.12)


def one(K, T, b, G):
    x0, y0, x1, y1 = b["body"]
    wall, trim = _hx(b["wall"]), _hx(b["trim"])
    zb = min(G.z(x, y) for x in (x0 - 2.7, x1) for y in (y0, y1)) + 0.12        # the slab the shop stands on
    fl, ev, pp, sp = zb + b["floor"], zb + b["eave"], zb + b["parapet"], zb + b["side_parapet"]
    W, S = Face(b["body"], "W"), Face(b["body"], "S")
    K(wall).prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], zb - 1.0, ev)
    K((0.3, 0.31, 0.32)).prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], ev, ev + 0.08)
    K((0.33, 0.32, 0.3)).prism([(x0 - 3.2, y0 - 2.0), (x1, y0 - 2.0), (x1, y0), (x0, y0), (x0, y1), (x0 - 3.2, y1)], zb - 1.0, zb)   # the paved footpath it stands on
    W.box(K(wall), W.len / 2, -0.15, ev, W.len, 0.3, pp - ev)                   # the sign parapet on the front
    W.box(K(wall), W.len / 2, -0.12, pp, W.len + 0.1, 0.42, 0.1)
    for F in (S, Face(b["body"], "N"), Face(b["body"], "E")):
        F.box(K(wall), F.len / 2, -0.12, ev, F.len, 0.24, sp - ev)
        F.box(K(wall), F.len / 2, -0.12, sp, F.len, 0.3, 0.07)
    for u in b["south"]["pilasters"]:                                           # piers up the side, stepped above the parapet
        S.box(K(wall), min(max(u, 0.28), S.len - 0.28), 0.03, zb, 0.56, 0.1, sp + 0.3 - zb)
        S.box(K(wall), min(max(u, 0.28), S.len - 0.28), -0.1, sp + 0.3, 0.7, 0.4, 0.08)
    S.box(K(wall), S.len / 2, 0.02, fl - 0.1, S.len, 0.06, 0.16)                # string course at the floor
    for u in b["south"]["downpipes"]:
        S.box(K((0.8, 0.79, 0.74)), u, 0.07, zb, 0.09, 0.09, ev - zb)
    for row, z in (("lower", zb), ("upper", fl)):
        for o in b["front"][row]:
            opening(K, W, o["at"], z, o["kind"], wall, trim, o.get("w"))
        for o in b["south"][row]:
            opening(K, S, o["at"], z, o["kind"], wall, trim, o.get("w"), o.get("dome"))
    verandah(K, b, zb, trim)
    for s in b["signs"]:
        F = W if s["face"] == "W" else S
        z0, z1 = zb + s["z"][0], zb + s["z"][1]
        pw = min(0.95, s["w"] * 0.14)
        F.box(K((0.86, 0.86, 0.84)), s["at"], 0.04, z0, s["w"], 0.06, z1 - z0)
        F.box(K(_hx(s["panel"])), s["at"] + F.right * (s["w"] / 2 - pw / 2), 0.06, z0, pw, 0.07, z1 - z0)
        zz = z1 - 0.12
        for words, size in s["lines"]:
            zz -= size * 1.25
            x, y = F.p(s["at"] - F.right * pw / 2, 0.09)
            T.append((words, (x, y, zz), F.a, size, (0.05, 0.07, 0.06)))
    a = b.get("annexe")
    if a:                                                                       # the weatherboard building joined on behind
        r, top, aw = a["rect"], zb + a["top"], _hx(a["wall"])
        K(aw).prism([(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])], zb - 1.0, top)
        K((0.3, 0.31, 0.33)).prism([(r[0] - 0.1, r[1] - 0.15), (r[2] + 0.15, r[1] - 0.15), (r[2] + 0.15, r[3] + 0.1), (r[0] - 0.1, r[3] + 0.1)], top, top + 0.12)
        g0, g1 = a["glazing"]
        for side in ("S", "E"):
            F = Face(r, side)
            z = zb + 0.25
            while z < top:                                                      # the shadow line under each board
                if side == "S":
                    F.box(K(tuple(v * 0.62 for v in aw)), g0 / 2, 0.005, z, g0, 0.012, 0.018)
                else:
                    F.box(K(tuple(v * 0.62 for v in aw)), F.len / 2, 0.005, z, F.len, 0.012, 0.018)
                z += 0.2
        F = Face(r, "S")
        gw = g1 - g0
        F.box(K.glass, (g0 + g1) / 2, 0.02, zb + 0.2, gw, 0.05, a["top"] - 0.45)
        F.box(K(_hx("3d6b45")), (g0 + g1) / 2, 0.04, zb + 3.0, gw, 0.05, 1.0)   # the green panel between the floors
        for u in (g0, (g0 + g1) / 2, g1):
            F.box(K(trim), u, 0.05, zb + 0.2, 0.09, 0.1, a["top"] - 0.45)
        for z in (0.2, 3.0, 4.0, a["top"] - 0.3):
            F.box(K(trim), (g0 + g1) / 2, 0.05, zb + z, gw + 0.09, 0.1, 0.09)
        for u in a["small"]:
            F.box(K.glass, u, 0.02, zb + 5.3, 0.95, 0.05, 1.05)
            for s in (-1, 1):
                F.box(K(trim), u + s * 0.5, 0.04, zb + 5.25, 0.06, 0.08, 1.15)
                F.box(K(trim), u, 0.04, zb + 5.82 + s * 0.57, 1.06, 0.08, 0.06)
    nb = b.get("neighbour")
    if nb:                                                                      # the house the LiDAR box had swallowed
        r = nb["rect"]
        zn = G.z((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)
        K(_hx(nb["wall"])).prism([(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])], zn - 1.0, zn + nb["eave"])
        half = (r[3] - r[1]) / 2
        K(_hx(nb["roof"])).loft([(r[0] - 0.5, r[1] - 0.5), (r[2] + 0.5, r[1] - 0.5), (r[2] + 0.5, r[3] + 0.5), (r[0] - 0.5, r[3] + 0.5)], zn + nb["eave"],
                                [(r[0] + half, r[1] + half - 0.05), (r[2] - half, r[1] + half - 0.05), (r[2] - half, r[3] - half + 0.05), (r[0] + half, r[3] - half + 0.05)], zn + nb["ridge"])
        F = Face(r, "W")
        for u in (1.6, F.len - 1.6):
            for z in (zn + 0.3, zn + 3.2):
                opening(K, F, u, z, "sash", _hx(nb["wall"]), (0.8, 0.8, 0.78))
    rnd = random.Random(b["osm"])
    gd = b.get("garden")
    if gd:                                                                      # the planted corner: strappy clumps, a few red
        ring = gd["ring"]
        zg = min(G.z(x, y) for x, y in ring)
        K((0.42, 0.41, 0.38)).prism(ring, zg - 0.3, zg + 0.2)
        cx, cy = sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring)
        K((0.05, 0.035, 0.025)).prism([(cx + (x - cx) * 0.9, cy + (y - cy) * 0.9) for x, y in ring], zg + 0.2, zg + 0.24)
        for i in range(gd["clumps"]):
            p = ring[rnd.randrange(len(ring))]
            f = rnd.uniform(0.15, 0.85)
            px, py = cx + (p[0] - cx) * f, cy + (p[1] - cy) * f
            red = i % 5 == 4
            buf = K((0.32, 0.03, 0.05) if red else (0.05 + rnd.random() * 0.04, 0.16 + rnd.random() * 0.08, 0.04))
            hgt = rnd.uniform(0.55, 1.0) * (1.4 if red else 1.0)
            for k in range(11):
                a, lean = rnd.uniform(0, 2 * math.pi), rnd.uniform(0.2, 0.75)
                mid = (px + math.cos(a) * lean * 0.45, py + math.sin(a) * lean * 0.45, zg + 0.24 + hgt * 0.75)
                buf.beam((px, py, zg + 0.22), mid, 0.05, 0.012)
                buf.beam(mid, (px + math.cos(a) * lean, py + math.sin(a) * lean, zg + 0.24 + hgt * (1.0 - lean * 0.5)), 0.035, 0.01)
    for ux, uy in b.get("umbrellas", []):                                       # cafe umbrellas with a table and two chairs
        z = zb
        oct_ = lambda r_: [(ux + r_ * math.cos(math.pi / 4 * k), uy + r_ * math.sin(math.pi / 4 * k)) for k in range(8)]
        K((0.03, 0.075, 0.05)).loft(oct_(1.45), z + 2.2, oct_(0.05), z + 2.8)
        K((0.25, 0.25, 0.25)).box(ux, uy, z, 0.05, 0.05, 2.75)
        K((0.25, 0.25, 0.25)).box(ux, uy, z, 0.45, 0.45, 0.06)
        K((0.5, 0.36, 0.22)).prism([(ux + 0.75 + 0.38 * math.cos(math.pi / 4 * k), uy + 0.38 * math.sin(math.pi / 4 * k)) for k in range(8)], z + 0.72, z + 0.76)
        K((0.1, 0.1, 0.1)).box(ux + 0.75, uy, z, 0.07, 0.07, 0.72)
        for s in (-1, 1):
            K((0.1, 0.1, 0.1)).box(ux + 0.75, uy + s * 0.68, z + 0.42, 0.42, 0.42, 0.04)
            K((0.1, 0.1, 0.1)).box(ux + 0.75, uy + s * 0.88, z + 0.42, 0.42, 0.03, 0.42)
            for dx in (-0.18, 0.18):
                for dy in (-0.18, 0.18):
                    K((0.1, 0.1, 0.1)).box(ux + 0.75 + dx, uy + s * 0.68 + dy, z, 0.03, 0.03, 0.42)
    tops = []
    timber, wire = K((0.2, 0.14, 0.09)), K((0.02, 0.02, 0.02))
    for i, p in enumerate(b.get("poles", [])):                                  # timber power poles with a cross-arm
        x, y = p["at"]
        z = G.z(x, y)
        timber.loft([(x + 0.16 * math.cos(math.pi / 4 * k), y + 0.16 * math.sin(math.pi / 4 * k)) for k in range(8)], z - 0.3,
                    [(x + 0.11 * math.cos(math.pi / 4 * k), y + 0.11 * math.sin(math.pi / 4 * k)) for k in range(8)], z + 10.6)
        a = math.radians(p["arm"])
        ca, sa = math.cos(a), math.sin(a)
        timber.beam((x - ca * 1.15, y - sa * 1.15, z + 9.8), (x + ca * 1.15, y + sa * 1.15, z + 9.8), 0.1, 0.12)
        timber.beam((x - ca * 0.7, y - sa * 0.7, z + 8.7), (x + ca * 0.7, y + sa * 0.7, z + 8.7), 0.09, 0.1)
        pins = [(x + ca * o, y + sa * o, z + 10.0) for o in (-1.0, -0.35, 0.35, 1.0)]
        for q in pins:
            K((0.5, 0.3, 0.2)).box(q[0], q[1], q[2] - 0.14, 0.07, 0.07, 0.14)
        if "transformer" in p.get("note", ""):
            K((0.5, 0.52, 0.53)).box(x + ca * 0.45, y + sa * 0.45, z + 6.6, 0.7, 0.7, 1.1)
        tops.append((pins, (x, y, z + 8.75)))

    def hang(p, q, sag):
        pts = [tuple(p[k] + (q[k] - p[k]) * t / 12 - (4 * sag * (t / 12) * (1 - t / 12) if k == 2 else 0) for k in range(3)) for t in range(13)]
        for m, n in zip(pts, pts[1:]):
            wire.beam(m, n, 0.022)

    for w in b.get("wires", []):
        if len(w) == 2:
            (pa, _), (pb, _) = tops[w[0]], tops[w[1]]
            for m, n in zip(pa, pb):
                hang(m, n, math.dist(m, n) * 0.02)
        else:
            x, y = S.p(w[2], 0.05)
            hang(tops[w[0]][1], (x, y, sp - 0.15), 0.5)
            K((0.5, 0.5, 0.5)).box(x, y, sp - 0.3, 0.05, 0.05, 0.9)                 # the bracket the service line lands on


def gable(K, T, b, G):
    """A two-storey weatherboard shop with a gable to the street: striped canvas awnings upstairs, a footpath awning
    that turns the corner over a screened dining terrace, the name in gold on the boards."""
    x0, y0, x1, y1 = b["body"]
    wall, trim, roof = _hx(b["wall"]), _hx(b["trim"]), _hx(b["roof"])
    zb = min(G.z(x, y) for x in (x0, x1 + 3) for y in (y0 - 3, y1)) + 0.1
    fl, ev, rg = zb + b["floor"], zb + b["eave"], zb + b["ridge"]
    E, S = Face(b["body"], "E"), Face(b["body"], "S")
    K(wall).prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], zb - 1.0, ev)
    shade = K(tuple(v * 0.6 for v in wall))
    for F in (E, S):                                                            # the shadow under each board
        z = zb + 0.2
        while z < ev:
            F.box(shade, F.len / 2, 0.004, z, F.len, 0.01, 0.016)
            z += 0.19
    ym, o = (y0 + y1) / 2, 0.55
    K(wall).add([(x1, y0, ev), (x1, y1, ev), (x1, ym, rg)], [[0, 1, 2]])           # the gable end
    z = ev + 0.19
    while z < rg - 0.3:
        half = (y1 - y0) / 2 * (rg - z) / (rg - ev)
        shade.beam((x1 + 0.004, ym - half, z), (x1 + 0.004, ym + half, z), 0.012, 0.016)
        z += 0.19
    K(wall).add([(x0, y1, ev), (x0, y0, ev), (x0, ym, rg)], [[0, 1, 2]])
    lo = ev - o * (rg - ev) / ((y1 - y0) / 2)
    for ya, yb in ((y0 - o, ym), (y1 + o, ym)):                                 # two roof planes with an overhang
        K(roof).add([(x0 - 0.3, ya, lo), (x1 + o, ya, lo), (x1 + o, yb, rg), (x0 - 0.3, yb, rg)], [[0, 1, 2, 3]] if ya < yb else [[3, 2, 1, 0]])
        K(roof).add([(x0 - 0.3, ya, lo - 0.05), (x1 + o, ya, lo - 0.05), (x1 + o, yb, rg - 0.05), (x0 - 0.3, yb, rg - 0.05)], [[3, 2, 1, 0]] if ya < yb else [[0, 1, 2, 3]])
        K(trim).beam((x1 + o, ya, lo - 0.08), (x1 + o, yb, rg - 0.08), 0.05, 0.22)   # the barge board
        x = x0
        while x < x1 + o:
            K(roof).beam((x, ya, lo + 0.015), (x, yb, rg + 0.015), 0.035)
            x += 0.2
    E.box(K((0.02, 0.02, 0.022)), E.len / 2, 0.01, fl + 1.45, E.len - 1.0, 0.04, 1.15)      # the open upstairs room behind the awnings
    for a in b["stripes"]:                                                      # canvas awnings in black and cream stripes
        n = max(4, int(a["w"] / 0.22))
        for i in range(n):
            u0, u1 = a["at"] - a["w"] / 2 + a["w"] * i / n, a["at"] - a["w"] / 2 + a["w"] * (i + 1) / n
            p0, p1, q0, q1 = E.p(u0, 0.05), E.p(u1, 0.05), E.p(u0, 1.05), E.p(u1, 1.05)
            K((0.015, 0.015, 0.017) if i % 2 else (0.8, 0.78, 0.72)).add(
                [(*p0, fl + 2.75), (*p1, fl + 2.75), (*q1, fl + 1.75), (*q0, fl + 1.75), (*q1, fl + 1.5), (*q0, fl + 1.5)], [[0, 1, 2, 3], [3, 2, 4, 5], [3, 2, 1, 0], [5, 4, 2, 3]])
    for u in b["south_windows"]:
        opening(K, S, u, fl, "sash", wall, trim)
        p0, p1, q0, q1 = S.p(u - 0.65, 0.05), S.p(u + 0.65, 0.05), S.p(u - 0.65, 0.7), S.p(u + 0.65, 0.7)
        K((0.015, 0.015, 0.017)).add([(*p0, fl + 2.9), (*p1, fl + 2.9), (*q1, fl + 2.3), (*q0, fl + 2.3)], [[0, 1, 2, 3], [3, 2, 1, 0]])
        opening(K, S, u, zb, "sash", wall, trim)
    for s in b["signs"]:
        F = E if s["face"] == "E" else S
        x, y = F.p(s["at"], 0.03)
        T.append((s["words"], (x, y, zb + s["z"]), F.a, s["size"], _hx(s["colour"])))
    aw = b["awning"]
    az, dark = zb + aw["z"], K(_hx(aw["colour"]))
    xe, ys = x1 + aw["out"], y0 - aw["south_out"]
    ring = [(x1, y1), (xe, y1), (xe, ys), (x1 - 4.5, ys), (x1 - 4.5, y0), (x1, y0)]     # along the front and round the corner
    dark.prism(ring, az, az + 0.07)
    dark.beam((xe, y1, az - 0.05), (xe, ys, az - 0.05), 0.08, 0.3)
    dark.beam((xe, ys, az - 0.05), (x1 - 4.5, ys, az - 0.05), 0.08, 0.3)
    y = y1
    while y > ys:                                                               # the ribs of the awning sheet
        dark.beam((x1, y, az + 0.09), (xe, y, az + 0.09), 0.04)
        y -= 0.3
    posts = [(xe - 0.1, y1 - 0.1), (xe - 0.1, (y1 + y0) / 2), (xe - 0.1, y0), (xe - 0.1, ys + 0.1), (x1 - 2.2, ys + 0.1), (x1 - 4.4, ys + 0.1)]
    for px, py in posts:
        dark.box(px, py, zb - 0.3, 0.11, 0.11, az - zb + 0.3)
    tim = K(_hx(b["screen"]))
    for (ax, ay), (bx, by) in zip(posts, posts[1:]):                            # timber screens between the posts, clear blinds above
        ln = math.dist((ax, ay), (bx, by))
        tim.beam((ax, ay, zb + 0.6), (bx, by, zb + 0.6), 0.04, 1.0)
        n = int(ln / 0.14)
        for i in range(1, n):
            tim.beam((ax + (bx - ax) * i / n, ay + (by - ay) * i / n, zb + 0.1), (ax + (bx - ax) * i / n, ay + (by - ay) * i / n, zb + 1.1), 0.045, 0.012)
    E.box(K.glass, E.len / 2, 0.02, zb + 0.3, E.len - 1.2, 0.05, 2.4)              # the shop front behind the terrace
    for u in (0.6, E.len / 2 - 0.6, E.len / 2 + 0.6, E.len - 0.6):
        E.box(K(trim), u, 0.05, zb, 0.09, 0.1, 2.75)
    E.box(K(trim), E.len / 2, 0.05, zb + 2.7, E.len - 1.1, 0.1, 0.09)
    rnd = random.Random(7)
    for i in range(7):                                                          # tables and chairs on the terrace
        tx = rnd.uniform(x1 + 0.9, xe - 0.9) if i < 4 else rnd.uniform(x1 - 3.6, xe - 0.9)
        ty = y0 + 1.0 + i * 2.3 if i < 4 else rnd.uniform(ys + 0.9, y0 - 0.9)
        K((0.85, 0.84, 0.8)).box(tx, ty, zb + 0.72, 0.7, 0.7, 0.03)
        K((0.08, 0.08, 0.08)).box(tx, ty, zb, 0.06, 0.06, 0.72)
        for sx in (-0.62, 0.62):
            K((0.1, 0.1, 0.1)).box(tx + sx, ty, zb + 0.43, 0.4, 0.4, 0.03)
            K((0.1, 0.1, 0.1)).box(tx + sx * 1.3, ty, zb + 0.43, 0.03, 0.4, 0.42)
            for dx in (-0.17, 0.17):
                for dy in (-0.17, 0.17):
                    K((0.1, 0.1, 0.1)).box(tx + sx + dx, ty + dy, zb, 0.025, 0.025, 0.43)
    a = b.get("annexe")
    if a:                                                                       # the low wing behind
        r = a["rect"]
        K(_hx(a["wall"])).prism([(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])], zb - 1.0, zb + a["top"])
        K(roof).prism([(r[0] - 0.2, r[1] - 0.2), (r[2], r[1] - 0.2), (r[2], r[3] + 0.2), (r[0] - 0.2, r[3] + 0.2)], zb + a["top"], zb + a["top"] + 0.1)


def clear(bpy, G):
    """Cut the old boxes out of the loaded tiles: every face above the ground whose middle is inside a hero's 'clear' rect."""
    import bmesh
    cut = 0
    for b in specs():
        x0, y0, x1, y1 = b["clear"]
        for ob in bpy.data.objects:
            if ob.type != "MESH" or "@" not in ob.name or ob.hide_render:
                continue
            bb = [ob.matrix_world @ __import__("mathutils").Vector(c) for c in ob.bound_box]
            if max(v.x for v in bb) < x0 or min(v.x for v in bb) > x1 or max(v.y for v in bb) < y0 or min(v.y for v in bb) > y1:
                continue
            if ob.data.users > 1:
                ob.data = ob.data.copy()
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            mw = ob.matrix_world
            gone = []
            for f in bm.faces:
                ws = [mw @ v.co for v in f.verts]
                cx, cy = sum(v.x for v in ws) / len(ws), sum(v.y for v in ws) / len(ws)   # a wide awning slab reaches past the rect
                if x0 < cx < x1 and y0 < cy < y1 and max(v.z for v in ws) > G.z(cx, cy) + 1.0:
                    gone.append(f)
            if gone:
                cut += len(gone)
                bmesh.ops.delete(bm, geom=gone, context="FACES")
                bm.to_mesh(ob.data)
            bm.free()
    return cut


def build(T, G, col):
    K = Kit()
    done = []
    for b in specs():
        if not (G.x0 < b["body"][0] < G.x1 and G.y0 < b["body"][1] < G.y1):
            continue
        (gable if b.get("kind") == "gable" else one)(K, T, b, G)
        done.append(b["id"])
    objs = []
    ob = K.glass.object("street_hero_glass", col, "road")
    if ob:
        ob.data.materials[0] = C.material_rgb("street_hero_glass", (0.03, 0.045, 0.05), shader="glass")
        objs.append(ob.name)
    for key, (mb, rgb) in K.bufs.items():
        ob = mb.object("street_hero_" + key, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_hero_" + key, rgb, shader="render")
            objs.append(ob.name)
    return {"heroes": done, "objects": objs}
