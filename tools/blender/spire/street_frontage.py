"""Buildings rebuilt from street photos (tools/city/street_frontage.json): any plan, any angle, every face noted.

street_hero.py builds one kind of building by hand. This builds any low-rise street building from notes, so a
whole block can be done from photos: a plan from the 12.5 cm aerial, then for each face that a person on the
footpath sees, the storeys, the shopfront bays (glass in frames, doors, solid piers and dado), the upper windows
with frames and sills, air-conditioner boxes, downpipes, a cantilevered parapet in weatherboard or render, the
footpath awning on posts with its fascia and the words on it, signs on the parapet and the planters at the kerb.

The notes come from Mapillary street photos (CC BY-SA 4.0, "Mapillary and its contributors"; the photo ids are
in each entry) read by eye: nothing from a photo is pasted onto the model. The LiDAR box the tile already has is
cut out first (clear()), by the traced footprints named in 'clear_osm' (a footprint often holds a whole row of
shops, so an entry that clears one must rebuild every building in it).

Face notes ("faces", keyed by edge index; edge i runs from plan[i] to plan[i+1] and u is metres along it):
  ground  {"base": dado colour, "frame": hex, "wall": hex if painted unlike the storeys above, "bays": [{"w", "kind": shop|door|wall|entry|glass, "fill": hex}]}
  upper   {"windows": [{"at", "w", "h"?, "kind": "slider"|"tall"}], "frame": hex}  one row per upper storey
  awning  {"out", "z", "fascia", "fascia_h", "from", "to", "posts": every m, "signs": [{"at", "text", "size", "fg", "logo"}],
           "stripes": [hex, hex] for a canvas awning}
           "kind": "curved" = one quarter-round awning on brackets ("rise", "col", "valance")
  hoods   [{"at", "w", "z" | "floor"+"dz", "out", "rise", "col", "valance"}]  curved canvas hoods over windows
  ground bay kind "wall" with "fill": hex = a painted mural, one block of colour per bay
  ground bay kind "roller" {"h", "fill", "rib", "hood"} = a roller door with its drum box
  building "boards": hex = weatherboard walls (a shadow line every 0.18 m)
  verandah  see verandah(); a building's "roof_plan" is the roof's own plan when a verandah is set in under it
  parapet_signs [{"at", "w", "text", "size", "bg", "fg", "dz"}]
  building "shapes": [..], "open", "stilts" = arches, domes, screens, posts and buildings that are not boxes: street_shapes.py
  aircon  [{"at", "z"}], downpipes [u], planters [{"at", "w", "out"}]
"""
import gzip
import json
import math
import os
import sys

import layout as L
import common as C

SPEC = os.path.join(L.REPO, "tools", "city", "street_frontage.json")    # plus one file per site in tools/city/frontage/
sys.path.insert(0, os.path.join(L.REPO, "tools", "city"))
import frontage_doc  # noqa: E402


def doc():
    """street_frontage.json and every tools/city/frontage/*.json, joined."""
    return frontage_doc.load()


def specs():
    return doc().get("buildings", [])


def _hx(s):
    return tuple((int(s[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4))


def _area(r):
    return 0.5 * sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r)))


def inset(ring, d):
    """The ring moved d metres inwards (each edge slid along its normal, corners re-met)."""
    r = ring if _area(ring) > 0 else ring[::-1]
    n = len(r)
    lines = []
    for i in range(n):
        (ax, ay), (bx, by) = r[i], r[(i + 1) % n]
        ln = math.dist((ax, ay), (bx, by))
        nx, ny = -(by - ay) / ln, (bx - ax) / ln                    # left of a CCW edge = inwards
        lines.append(((ax + nx * d, ay + ny * d), ((bx - ax) / ln, (by - ay) / ln)))
    out = []
    for i in range(n):
        (p, u), (q, v) = lines[i - 1], lines[i]
        den = u[0] * v[1] - u[1] * v[0]
        if abs(den) < 1e-6:
            out.append(q)
            continue
        t = ((q[0] - p[0]) * v[1] - (q[1] - p[1]) * v[0]) / den
        out.append((p[0] + u[0] * t, p[1] + u[1] * t))
    return out


class Edge:
    """One wall of the plan: u runs from plan[i] to plan[i+1], out is the outward normal."""

    def __init__(self, ring, i):
        ccw = _area(ring) > 0
        (ax, ay), (bx, by) = ring[i], ring[(i + 1) % len(ring)]
        self.len = math.dist((ax, ay), (bx, by))
        self.o = (ax, ay)
        self.u = ((bx - ax) / self.len, (by - ay) / self.len)
        s = 1.0 if ccw else -1.0
        self.n = (s * self.u[1], -s * self.u[0])                 # right of a CCW edge = outwards
        self.h = math.atan2(self.u[1], self.u[0])
        self.a = math.atan2(self.n[1], self.n[0])
        # the viewer facing the wall has u running to their right when the wall is walked CCW
        self.right = 1.0 if ccw else -1.0

    def p(self, u, out=0.0):
        return (self.o[0] + self.u[0] * u + self.n[0] * out, self.o[1] + self.u[1] * u + self.n[1] * out)

    def box(self, buf, u, out, z, w, d, hgt):
        """A box centred at u along the wall, its back face 'out' metres in front of the wall line."""
        x, y = self.p(u, out + d / 2)
        buf.box(x, y, z, w, d, hgt, self.h)


class Kit:
    def __init__(self):
        self.bufs = {}
        self.glass = C.MeshBuf()

    def __call__(self, rgb):
        if isinstance(rgb, str):
            rgb = _hx(rgb)
        key = "%02x%02x%02x" % tuple(min(255, int(v ** (1 / 2.2) * 255 + 0.5)) for v in rgb)
        if key not in self.bufs:
            self.bufs[key] = (C.MeshBuf(), rgb)
        return self.bufs[key][0]


def window(K, E, u, z, w, h, frame, wall, kind="slider"):
    """A framed window: glass just behind the wall face, frame, a centre stile for a slider, sill and head."""
    E.box(K.glass, u, -0.06, z, w, 0.08, h)
    fr = K(frame)
    for zz, hh in ((z - 0.05, 0.06), (z + h, 0.06)):
        E.box(fr, u, 0.0, zz, w + 0.1, 0.06, hh)
    for s in (-1, 1):
        E.box(fr, u + s * (w / 2 + 0.025), 0.0, z, 0.06, 0.06, h)
    if kind == "slider":
        E.box(fr, u, 0.0, z, 0.05, 0.05, h)
    elif kind == "tall":
        E.box(fr, u, 0.0, z + h * 0.7, w, 0.05, 0.05)
    E.box(K(wall), u, 0.0, z - 0.12, w + 0.3, 0.12, 0.07)                # the sill
    for k in range(int(h / 0.25)):                                       # blinds drawn part way, as most are
        if k % 2 == 0 and k < int(h / 0.25) * 0.45:
            E.box(K((0.62, 0.62, 0.6)), u, -0.12, z + h - 0.25 * (k + 1), w - 0.05, 0.02, 0.2)


def ground_floor(K, T, E, f, zb, h1, wall):
    g = f["ground"]
    base, frame = g.get("base", "6b6e70"), g.get("frame", "2a2c2e")
    u = g.get("start", 0.0)
    for bay in g["bays"]:
        w = bay["w"] if bay.get("w") else max(0.5, E.len - u)
        c = u + w / 2
        kind = bay["kind"]
        E.box(K(wall), c, -0.32, zb, w, 0.02, h1)                         # the shop wall, set back
        if kind in ("shop", "glass", "door", "entry"):
            riser = 0.45 if kind == "shop" else 0.0
            if riser:
                E.box(K(base), c, -0.3, zb, w - 0.3, 0.3, riser)
            top = zb + min(h1 - 0.35, 3.0)
            E.box(K.glass, c, -0.24, zb + riser, w - 0.3, 0.04, top - zb - riser)
            fr = K(frame)
            E.box(fr, c, -0.22, top, w - 0.2, 0.08, 0.09)
            E.box(fr, c, -0.22, zb + riser, w - 0.2, 0.08, 0.06)
            if g.get("wall"):                                             # the painted wall over the opening
                E.box(K(wall), c, -0.26, top + 0.09, w, 0.26, zb + h1 - top - 0.09)
            n = max(1, int(round((w - 0.3) / 1.6)))
            for k in range(n + 1):                                       # mullions
                E.box(fr, c - (w - 0.3) / 2 + (w - 0.3) * k / n, -0.22, zb + riser, 0.07, 0.08, top - zb - riser)
            if kind in ("door", "entry", "shop") and bay.get("door", kind != "shop") is not False:
                du = c + (bay.get("door_at", 0.0))
                E.box(fr, du, -0.2, zb, 0.08, 0.1, 2.2)
                E.box(fr, du - 0.9, -0.2, zb, 0.08, 0.1, 2.2)
                E.box(fr, du - 0.45, -0.2, zb + 2.15, 0.98, 0.1, 0.08)
                E.box(fr, du - 0.45, -0.2, zb + 0.98, 0.9, 0.06, 0.05)    # push bar
            if bay.get("fill"):                                           # posters, shelves: a lit coloured panel inside
                E.box(K(bay["fill"]), c, -0.55, zb + 0.6, (w - 0.3) * 0.8, 0.04, 1.6)
                E.box(K((0.85, 0.85, 0.82)), c, -0.6, zb + 0.4, (w - 0.3) * 0.9, 0.04, 2.3)
            else:
                E.box(K((0.22, 0.21, 0.2)), c, -0.9, zb, w - 0.3, 0.04, top - zb)   # a dim room behind the glass
            E.box(K(base), c - w / 2 + 0.15, -0.3, zb, 0.3, 0.32, h1)         # piers between bays
            E.box(K(base), c + w / 2 - 0.15, -0.3, zb, 0.3, 0.32, h1)
            E.box(K(wall), c - w / 2 + 0.15, -0.3, zb + 0.6, 0.3, 0.33, h1 - 0.6)
            E.box(K(wall), c + w / 2 - 0.15, -0.3, zb + 0.6, 0.3, 0.33, h1 - 0.6)
        elif kind == "roller":                                           # a roller door: ribbed curtain in the opening, its drum box over it
            dh = min(h1 - 0.45, bay.get("h", 3.0))
            door = K(bay.get("fill", "e6e6e2"))
            E.box(door, c, -0.28, zb, w - 0.4, 0.03, dh)
            rib = K(bay.get("rib", bay.get("fill", "d2d3d0")))
            for k in range(int(dh / 0.11)):                              # the curtain's ribs
                E.box(rib, c, -0.26, zb + 0.06 + k * 0.11, w - 0.42, 0.02, 0.025)
            E.box(K(bay.get("hood", "cfd0cc")), c, -0.12, zb + dh, w - 0.2, 0.24, 0.32)
            E.box(K(base), c, -0.27, zb, w - 0.4, 0.06, 0.08)            # the bottom rail
            for sd in (-1, 1):                                           # the guides and the jambs
                E.box(K((0.6, 0.6, 0.58)), c + sd * (w / 2 - 0.23), -0.27, zb, 0.06, 0.08, dh)
                E.box(K(wall), c + sd * (w / 2 - 0.1), -0.3, zb, 0.2, 0.32, h1)
            E.box(K(wall), c, -0.3, zb + dh, w, 0.3, h1 - dh)
        else:                                                            # solid: rendered wall over a grey dado
            fill = bay.get("fill")                                       # a painted mural: one block of colour, no dado
            E.box(K(fill or wall), c, -0.3, zb + 0.6, w, 0.3, h1 - 0.6)
            E.box(K(fill or base), c, -0.3, zb, w, 0.3 if fill else 0.32, 0.6)
        if bay.get("sign"):                                              # a small sign over the door, under the awning
            s = bay["sign"]
            E.box(K(s.get("bg", "8a1f2c")), c, 0.0, zb + h1 - 0.3, min(w - 0.4, s.get("w", 2.0)), 0.05, 0.28)
            x, y = E.p(c, 0.07)
            T.append((s["text"], (x, y, zb + h1 - 0.16), E.a, s.get("size", 0.13), _hx(s.get("fg", "ffffff"))))
        u += w
    E.box(K(wall), E.len / 2, -0.3, zb + h1 - 0.35, E.len, 0.32, 0.35)          # the head over the glass line


def curve(K, E, u0, u1, out, z, rise, col, valance=0.0):
    """A curved sheet (a canvas hood or a quarter-round metal awning) from the wall at z + rise, bowing out and
    down to 'out' metres off the wall at z: a quarter ellipse, laid in strips so the curve reads; two side cheeks."""
    buf = K(col)
    prof = [(out * math.sin(t * math.pi / 12), z + rise * math.cos(t * math.pi / 12)) for t in range(7)]
    w = u1 - u0
    for (o0, z0), (o1, z1) in zip(prof, prof[1:]):                    # one quad per strip (a steep beam() twists its section)
        a0, b0, a1, b1 = E.p(u0, o0), E.p(u1, o0), E.p(u0, o1), E.p(u1, o1)
        buf.add([(a0[0], a0[1], z0), (b0[0], b0[1], z0), (b1[0], b1[1], z1), (a1[0], a1[1], z1)], [[0, 1, 2, 3]])
    for uk in (u0 + 0.01, u1 - 0.01):                                    # the side cheeks: the same quarter, filled in
        for (o0, z0), (o1, z1) in zip(prof, prof[1:]):
            E.box(buf, uk, o0, z1, 0.02, o1 - o0 + 0.01, z + rise - z1)
    if valance:
        E.box(buf, (u0 + u1) / 2, out - 0.02, z - valance, w, 0.02, valance)


def awning(K, T, E, f, zb):
    a = f["awning"]
    if a.get("kind") == "curved":                                        # one long quarter-round awning, on brackets
        u0, u1 = a.get("from", 0.0), a.get("to", E.len)
        curve(K, E, u0, u1, a["out"], zb + a.get("z", 3.1), a.get("rise", 0.9), a.get("col", a.get("fascia", "1f2224")), a.get("valance", 0.0))
        return
    u0, u1 = a.get("from", 0.0), a.get("to", E.len)
    out, z = a["out"], zb + a.get("z", 3.1)
    fh = a.get("fascia_h", 0.6)
    w = u1 - u0
    c = (u0 + u1) / 2
    if a.get("kind") == "skillion":                                      # a lean-to verandah roof in corrugated sheet, on posts
        rise = a.get("rise", 0.6)
        roof = K(a.get("roof", "8f9496"))
        n = max(1, int(w / 0.76))
        for k in range(n):                                               # sheet by sheet, so the laps read
            uk = u0 + w * (k + 0.5) / n
            p, q = E.p(uk, 0.0), E.p(uk, out + 0.15)
            roof.beam((p[0], p[1], z + rise), (q[0], q[1], z), w / n - 0.02, 0.03)
        dark = K(a.get("post", "2a2a2a"))
        a0, a1 = E.p(u0, out - 0.1), E.p(u1, out - 0.1)
        dark.beam((a0[0], a0[1], z - 0.12), (a1[0], a1[1], z - 0.12), 0.09, 0.2)          # the beam on the posts
        g0, g1 = E.p(u0, out + 0.2), E.p(u1, out + 0.2)
        K((0.75, 0.76, 0.76)).beam((g0[0], g0[1], z - 0.03), (g1[0], g1[1], z - 0.03), 0.13, 0.11)   # the gutter
        npost = max(1, int(round(w / a.get("posts", 3.6))))
        for k in range(npost + 1):
            uk = min(max(u0 + w * k / npost, u0 + 0.1), u1 - 0.1)
            E.box(dark, uk, out - 0.15, zb - 0.2, 0.1, 0.1, z - zb + 0.1)
            pw, qw = E.p(uk, 0.0), E.p(uk, out - 0.1)
            dark.beam((pw[0], pw[1], z + rise - 0.1), (qw[0], qw[1], z - 0.08), 0.06, 0.12)   # the rafter
        return
    if a.get("stripes"):                                                 # a canvas awning: sloped, striped
        cols = a["stripes"]
        n = max(2, int(w / 0.5))
        for k in range(n):
            buf = K(cols[k % len(cols)])
            uk = u0 + w * (k + 0.5) / n
            p, q = E.p(uk, 0.0), E.p(uk, out)
            buf.beam((p[0], p[1], z + 0.7), (q[0], q[1], z), w / n, 0.02)
            E.box(buf, uk, out - 0.02, z - 0.3, w / n, 0.02, 0.3)              # the valance
    else:
        E.box(K(a.get("soffit", "e4e2da")), c, 0.0, z, w, out, 0.06)
        E.box(K(a.get("roof", "9ea2a3")), c, 0.0, z + fh - 0.12, w, out - 0.1, 0.05)
        fas = K(a.get("fascia", "8a1f2c"))
        E.box(fas, c, out - 0.08, z, w, 0.08, fh)                         # the fascia on the street side
        for s in (u0, u1):                                               # and its ends
            E.box(fas, s + (0.04 if s == u0 else -0.04), 0.0, z, 0.08, out, fh)
        E.box(K((0.86, 0.86, 0.84)), c, out - 0.1, z + fh, w, 0.1, 0.05)    # flashing on top
    if a.get("posts"):
        n = max(1, int(round(w / a["posts"])))
        for k in range(n + 1):
            uk = min(max(u0 + w * k / n, u0 + 0.2), u1 - 0.2)
            x, y = E.p(uk, out - 0.25)
            pr = a.get("post_r", 0.07)
            K(a.get("post", "8c9399")).loft([(x + pr * math.cos(math.pi / 4 * j), y + pr * math.sin(math.pi / 4 * j)) for j in range(8)], zb - 0.2,
                                             [(x + pr * math.cos(math.pi / 4 * j), y + pr * math.sin(math.pi / 4 * j)) for j in range(8)], z)
    for s in a.get("signs", []):
        size = s.get("size", 0.3)
        x, y = E.p(s["at"], out + 0.02)
        T.append((s["text"], (x, y, z + fh / 2), E.a, size, _hx(s.get("fg", "ffffff"))))
        if s.get("logo"):                                                # the round or square badge before the words
            lu = s["at"] - E.right * (len(s["text"]) * size * 0.3 + size * 0.9)
            lx, ly = E.p(lu, out + 0.01)
            K(s["logo"]).box(lx, ly, z + fh / 2 - size * 0.55, size * 1.1, 0.03, size * 1.1, E.h)


def parapet(K, T, E, f, z0, z1, b):
    clad = b.get("parapet_clad", "render")
    over = b.get("parapet_over", 0.0)
    col = K(b.get("parapet_wall", b["wall"]))
    E.box(col, E.len / 2, -0.2 + 0.0, z0, E.len + 2 * over, 0.2 + over, z1 - z0)
    E.box(K(b.get("cap", "d8d4c4")), E.len / 2, -0.2, z1, E.len + 2 * over + 0.05, 0.25 + over, 0.08)
    if over > 0.05:
        E.box(K(b.get("soffit", "e9e6d8")), E.len / 2, 0.0, z0 - 0.04, E.len + 2 * over, over, 0.04)
    if clad == "weatherboard":                                           # the shadow line under each board
        k = z0 + 0.18
        while k < z1 - 0.05:
            E.box(K((0.55, 0.53, 0.45)), E.len / 2, over, k, E.len + 2 * over, 0.025, 0.025)
            k += 0.18
    for s in f.get("parapet_signs", []):
        zz = (z0 + z1) / 2 + s.get("dz", 0.0)
        if s.get("bg") != "none":                                        # words painted straight on the wall have no board
            E.box(K(s.get("bg", "f2f2ee")), s["at"], over, zz - s.get("h", 0.5) / 2, s["w"], 0.04, s.get("h", 0.5))
            E.box(K((0.15, 0.15, 0.15)), s["at"], over - 0.01, zz - s.get("h", 0.5) / 2 - 0.03, s["w"] + 0.06, 0.04, s.get("h", 0.5) + 0.06)
        x, y = E.p(s["at"], over + 0.05)
        T.append((s["text"], (x, y, zz), E.a, s.get("size", 0.3), _hx(s.get("fg", "1a1a1a"))))
        if s.get("logo"):                                                # an oval badge after the words (IGA's red oval)
            size = s.get("size", 0.3)
            lu = s["at"] + E.right * (len(s["text"]) * size * 0.3 + size * 1.5)
            cx, cy = E.p(lu, over + 0.05)
            ring = [(1.3 * size * math.cos(math.pi / 8 * j), 0.8 * size * math.sin(math.pi / 8 * j)) for j in range(16)]
            vs = [(cx + E.u[0] * a - E.n[0] * 0.0, cy + E.u[1] * a, zz + b) for a, b in ring] + [(cx + E.u[0] * a + E.n[0] * 0.03, cy + E.u[1] * a + E.n[1] * 0.03, zz + b) for a, b in ring]
            K(s["logo"]).add(vs, [list(range(16)), list(range(31, 15, -1))] + [[j, (j + 1) % 16, 16 + (j + 1) % 16, 16 + j] for j in range(16)])
            if s.get("logo_text"):
                tx, ty = E.p(lu, over + 0.1)
                T.append((s["logo_text"], (tx, ty, zz), E.a, size * 0.7, (0.9, 0.9, 0.9)))


def verandah(K, E, v, zb, wall):
    """A Queenslander's front verandah on face E: a timber deck raised on stumps with lattice under it, turned posts,
    a top and bottom rail with close balusters, front stairs, and a corrugated roof (bullnose curve or a straight
    skillion). v: {"depth", "floor" (deck height above the house floor level zb), "from", "to", "roof", "post",
    "rail", "deck", "lattice", "posts" (spacing), "rail_h", "kind": "bullnose"|"skillion", "stairs": u, "top"
    (roof height above the deck at the wall), "under": "none" (an upper verandah: no stumps or lattice under it),
    "below": hex (boards closing in the floor under it), "screens": [{"from", "to", "col"}] (lattice above the rail),
    "roof": false (set in under the house's own roof, see the building's "roof_plan")}."""
    u0, u1 = v.get("from", 0.0), v.get("to", E.len)
    d, zf = v.get("depth", 2.4), zb + v.get("floor", 0.0)
    w, c = u1 - u0, (u0 + u1) / 2
    post, rail = K(v.get("post", "f2f1ec")), K(v.get("rail", "f2f1ec"))
    E.box(K(v.get("deck", "8a7560")), c, 0.0, zf - 0.18, w, d, 0.18)                 # the deck and its joist edge
    E.box(K(v.get("fascia", v.get("rail", "f2f1ec"))), c, d - 0.04, zf - 0.3, w, 0.05, 0.3)
    if zf - zb > 0.35 and v.get("under", "lattice") != "none":           # stumps and the lattice screen under the deck
        st = K((0.45, 0.44, 0.42))
        for k in range(int(w / 2.0) + 1):
            E.box(st, min(u0 + 0.15 + k * (w - 0.3) / max(1, int(w / 2.0)), u1 - 0.15), d - 0.3, zb - 0.3, 0.15, 0.15, zf - zb + 0.1)
        lat, hh = K(v.get("lattice", v.get("rail", "f2f1ec"))), zf - 0.32 - zb + 0.2
        if v.get("lattice", True) is not False:
            step = 0.22
            n = int((w + hh) / step) + 1
            for k in range(n):                                           # two crossing runs of diagonal battens
                for sgn in (1, -1):
                    a = u0 - hh + k * step
                    ua, ub = a, a + hh
                    za, zb2 = zb - 0.2, zb - 0.2 + hh
                    if sgn < 0:
                        za, zb2 = zb2, za
                    if ub < u0 or ua > u1:
                        continue
                    t0, t1 = max(0.0, (u0 - ua) / hh), min(1.0, (u1 - ua) / hh)  # clipped to the verandah's ends
                    pa, pb = E.p(ua + hh * t0, d - 0.08), E.p(ua + hh * t1, d - 0.08)
                    lat.beam((pa[0], pa[1], za + (zb2 - za) * t0), (pb[0], pb[1], za + (zb2 - za) * t1), 0.04, 0.012)
    top = zf + v.get("top", 2.9)
    npost = max(1, int(round(w / v.get("posts", 2.4))))
    us = [min(max(u0 + w * k / npost, u0 + 0.06), u1 - 0.06) for k in range(npost + 1)]
    eave = top - (0.55 if v.get("kind", "bullnose") == "bullnose" else 0.45)
    for uk in us:
        E.box(post, uk, d - 0.12, zf, 0.11, 0.11, eave - zf)
    E.box(post, c, d - 0.12, eave - 0.18, w, 0.12, 0.18)                  # the beam over the posts
    rh, su = v.get("rail_h", 1.0), v.get("stairs")
    gaps = [(su - 0.6, su + 0.6)] if su is not None else []
    for a, b in zip(us, us[1:]):                                         # rails and balusters between the posts
        if any(a < g1 and b > g0 for g0, g1 in gaps):
            continue
        E.box(rail, (a + b) / 2, d - 0.12, zf + rh - 0.06, b - a, 0.08, 0.06)
        E.box(rail, (a + b) / 2, d - 0.12, zf + 0.06, b - a, 0.06, 0.05)
        nb = int((b - a) / 0.11)
        for k in range(1, nb):
            E.box(rail, a + (b - a) * k / nb, d - 0.12, zf + 0.06, 0.025, 0.025, rh - 0.1)
    for sd, uk in ((-1, u0 + 0.03), (1, u1 - 0.03)):                     # the end rails back to the wall
        E.box(rail, uk, d / 2, zf + rh - 0.06, 0.06, d - 0.2, 0.06)
    if v.get("below"):                                                   # the floor under an upper verandah closed in with dark boards
        E.box(K(v["below"]), c, d - 0.2, zb - 0.2, w, 0.06, zf - zb + 0.02)
    for sc in v.get("screens", []):                                      # lattice privacy screens from the rail up to the beam
        a, b = sc.get("from", u0), sc.get("to", u1)
        lat, hh = K(sc.get("col", v.get("rail", "f2f1ec"))), eave - 0.18 - (zf + rh)
        E.box(K((0.16, 0.16, 0.15)), (a + b) / 2, d - 0.3, zf + rh, b - a, 0.02, hh)   # the shade behind the slats
        n = int((b - a + hh) / 0.12) + 1
        for k in range(n):
            for sgn in (1, -1):
                ua = a - hh + k * 0.12
                za, zz = (zf + rh, zf + rh + hh) if sgn > 0 else (zf + rh + hh, zf + rh)
                t0, t1 = max(0.0, (a - ua) / hh), min(1.0, (b - ua) / hh)
                if t0 >= t1:
                    continue
                pa, pb = E.p(ua + hh * t0, d - 0.14), E.p(ua + hh * t1, d - 0.14)
                lat.beam((pa[0], pa[1], za + (zz - za) * t0), (pb[0], pb[1], za + (zz - za) * t1), 0.035, 0.012)
    if v.get("roof") is False:                                           # set in under the house's own roof
        return
    roof = K(v.get("roof", "9aa0a2"))
    if v.get("kind", "bullnose") == "bullnose":                          # flat from the wall, then curling down over the posts
        prof = [(0.0, top)] + [(d - 0.7 + 0.8 * math.sin(t * math.pi / 2), eave + 0.55 * math.cos(t * math.pi / 2)) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
    else:
        prof = [(0.0, top), (d + 0.15, eave)]
    for (o0, z0), (o1, z1) in zip(prof, prof[1:]):
        for k in range(max(1, int(w / 0.76))):                           # sheet by sheet, so the laps read
            n = max(1, int(w / 0.76))
            uk = u0 + w * (k + 0.5) / n
            p, q = E.p(uk, o0), E.p(uk, o1)
            roof.beam((p[0], p[1], z0), (q[0], q[1], z1), w / n - 0.02, 0.03)
    if su is not None:                                                   # front stairs down to the path
        nst = max(1, int(round((zf - zb + 0.1) / 0.18)))
        for k in range(nst):
            E.box(K(v.get("deck", "8a7560")), su, d + 0.28 * k, zf - (k + 1) * (zf - zb + 0.1) / nst, 1.1, 0.3, 0.05)
        for sd in (-1, 1):
            p, q = E.p(su + sd * 0.6, d), E.p(su + sd * 0.6, d + 0.28 * nst)
            rail.beam((p[0], p[1], zf + rh), (q[0], q[1], zb + rh - 0.1), 0.05, 0.06)


def one(K, T, b, G):
    ring = [tuple(p) for p in b["plan"]]
    faces = {int(k): v for k, v in b.get("faces", {}).items()}
    front = [ring[i] for i in faces if "ground" in faces[i]] + [ring[(i + 1) % len(ring)] for i in faces if "ground" in faces[i]]
    zb = max(G.z(x, y) for x, y in (front or ring)) + 0.1                 # the shop floor is at the footpath, wherever the yard behind falls to
    if b.get("floor_ahd") is not None:                                   # a front on a slope: the floor noted by hand (AHD)
        zb = b["floor_ahd"]
    zlow = min(G.z(x, y) for x, y in ring) - 0.5
    st = b.get("storeys", [3.6])
    h1 = st[0]
    tops = [zb + sum(st[:k + 1]) for k in range(len(st))]
    eave = tops[-1]
    pz = eave + b.get("parapet", 1.0)
    if b.get("shapes"):                                                  # arches, domes, screens, posts: what a box cannot show
        import street_shapes
        street_shapes.build(K, T, b, ring, zb, G)
    if b.get("open"):                                                    # a shelter or a parking deck: no box at all
        return
    wall = b["wall"]
    if not b.get("stilts"):
        K(wall).prism(inset(ring, 0.3), min(zb - 0.5, zlow), zb + h1)    # the ground floor, set back for the shopfronts
    K(wall).prism(ring, zb + h1, eave)
    if b.get("gable") is not None and len(ring) == 4:                    # a gabled shop: the gable end faces the street on edge 'gable'
        gable_roof(K, ring, int(b["gable"]), eave, b.get("gable_rise", 2.0), wall, b.get("roof", "c9c7bd"))
    elif b.get("hip"):                                                   # a tiled hip roof with eaves, as on walk-up flats
        hp = b["hip"]
        roof, over, rise = K(b.get("roof", "b9b3a3")), hp.get("over", 0.6), hp.get("rise", 1.8)
        rr = [tuple(p) for p in b.get("roof_plan", ring)]                 # the roof can be wider than the rooms (a verandah set in under it)
        wide, ridge = inset(rr, -over), inset(rr, hp.get("run", 3.5))
        K(hp.get("fascia", "ece9df")).prism(wide, eave - 0.18, eave)
        roof.loft(wide, eave, ridge, eave + rise)
        roof.prism(ridge, eave + rise - 0.03, eave + rise + 0.03)       # (clear of the loft's own top face: two faces in one plane render black from the air)
    else:
        K(b.get("roof", "9a9c9b")).prism(inset(ring, 0.2), eave, max(pz - 0.6, eave + 0.06))      # (a low parapet left no roof deck: the dark wall top showed from the air)
    for i in range(len(ring)):
        E = Edge(ring, i)
        f = faces.get(i, {})
        if b.get("boards"):                                              # weatherboards: a shadow line under each board's lap
            zz = zb + (h1 + 0.1 if b.get("stilts") else 0.1)
            while zz < eave - 0.1:
                E.box(K(b["boards"]), E.len / 2, 0.0, zz, E.len - 0.05, 0.015, 0.022)
                zz += 0.18
        if "ground" in f:
            ground_floor(K, T, E, f, zb, h1, f["ground"].get("wall", wall))
        elif not b.get("stilts"):
            E.box(K(wall), E.len / 2, -0.3, min(zb, zlow), E.len, 0.3, zb + h1 - min(zb, zlow))
        for k, z in enumerate(tops[:-1]):
            row = f.get("upper", {})
            for w in row.get("windows", []):
                window(K, E, w["at"], z + row.get("sill", 0.95), w["w"], w.get("h", 1.35), row.get("frame", "e8e8e4"), wall, w.get("kind", "slider"))
            if k == 0 and f.get("band"):
                E.box(K(f["band"]), E.len / 2, 0.0, z - 0.15, E.len, 0.06, 0.3)
        if b.get("gable") is None and not b.get("hip"):
            parapet(K, T, E, f, eave, pz, b)
        low = f.get("lower", {})                                         # windows of a ground floor that is not a shop
        for w in low.get("windows", []):
            window(K, E, w["at"], zb + low.get("sill", 0.95), w["w"], w.get("h", 1.35), low.get("frame", "e8e8e4"), wall, w.get("kind", "slider"))
        for bc in f.get("balconies", []):                                # a slab, a glazed door behind it, a rail of thin balusters
            z = tops[bc.get("floor", 1) - 1]
            out, w, rail = bc.get("out", 1.2), bc["w"], K(bc.get("rail", "f0f0ec"))
            E.box(K(bc.get("slab", wall)), bc["at"], 0.0, z - 0.16, w, out, 0.16)
            window(K, E, bc["at"], z + 0.05, min(w - 0.6, bc.get("door", 1.8)), 2.05, bc.get("frame", "f0f0ec"), wall, "slider")
            E.box(rail, bc["at"], out - 0.05, z + 0.98, w, 0.05, 0.05)
            for k in range(int(w / 0.14) + 1):
                E.box(rail, bc["at"] - w / 2 + 0.02 + k * (w - 0.04) / max(1, int(w / 0.14)), out - 0.04, z, 0.02, 0.02, 0.98)
            for sd in (-1, 1):
                E.box(rail, bc["at"] + sd * (w / 2 - 0.025), 0.0, z + 0.98, 0.05, out, 0.05)
                for k in range(1, int(out / 0.14)):
                    E.box(rail, bc["at"] + sd * (w / 2 - 0.025), k * 0.14, z, 0.02, 0.02, 0.98)
        for bn in f.get("banners", []):                                  # an upright banner sign fixed to the wall
            E.box(K(bn.get("bg", "1c1d1f")), bn["at"], 0.02, zb + 0.9, 0.62, 0.05, 2.6)
            E.box(K(bn.get("logo", "c8102e")), bn["at"], 0.07, zb + 1.1, 0.5, 0.02, 0.55)
            x, y = E.p(bn["at"], 0.1)
            for k, ch in enumerate(bn.get("text", "")):
                T.append((ch, (x, y, zb + 3.25 - k * 0.3), E.a, 0.24, (0.92, 0.92, 0.9)))
        if "awning" in f:
            awning(K, T, E, f, zb)
        fn = f.get("fins")                                               # upright sun fins on pivots in front of the upper floors
        if fn:
            u0, u1, ev = fn.get("from", 0.0), fn.get("to", E.len), fn.get("every", 1.6)
            col, pw, out = K(fn.get("col", "c4c8cb")), fn.get("w", 1.3), fn.get("out", 0.45)
            angs = fn.get("angles", [35, 50, 20, 65, 40, 10, 55, 30])     # each panel turned its own way, as the real ones are left
            for k, z in enumerate(tops[:-1]):
                hz = (tops[k + 1] if k + 1 < len(tops) else eave) - z
                n = int((u1 - u0) / ev)
                for j in range(n + 1):
                    u = u0 + j * (u1 - u0) / max(1, n)
                    x, y = E.p(u, out)
                    col.box(x, y, z + 0.15, pw, 0.03, hz - 0.3, E.h + math.radians(angs[(j + 3 * k) % len(angs)]))
                E.box(col, (u0 + u1) / 2, out - 0.05, z + 0.05, u1 - u0, 0.1, 0.1)          # the rail the fins pivot on
        if "verandah" in f:
            verandah(K, E, f["verandah"], zb, wall)
        for hd in f.get("hoods", []):                                    # a canvas hood over one window or door
            z = zb + hd["z"] if "z" in hd else tops[hd.get("floor", 1) - 1] + hd.get("dz", 2.3) if hd.get("floor") else zb + 2.4
            curve(K, E, hd["at"] - hd["w"] / 2, hd["at"] + hd["w"] / 2, hd.get("out", 0.8), z, hd.get("rise", 0.7), hd.get("col", "1f2224"), hd.get("valance", 0.12))
        for sc in f.get("screens", []):                                  # a band of horizontal slats standing on the awning's edge
            u0, u1, out = sc.get("from", 0.0), sc.get("to", E.len), sc.get("out", 2.6)
            z0, hh, col = zb + sc.get("z", 3.6), sc.get("h", 1.2), K(sc.get("col", "1c1c1c"))
            for k in range(int(hh / 0.13)):
                E.box(col, (u0 + u1) / 2, out, z0 + k * 0.13, u1 - u0, 0.04, 0.07)
            for k in range(int((u1 - u0) / 2.4) + 1):
                E.box(col, min(u0 + 0.05 + k * 2.4, u1 - 0.05), out - 0.05, z0 - 0.1, 0.06, 0.06, hh + 0.1)
        for a in f.get("aircon", []):
            E.box(K((0.86, 0.86, 0.84)), a["at"], 0.0, zb + a["z"], 0.7, 0.35, 0.45)
            E.box(K((0.3, 0.3, 0.3)), a["at"], 0.35, zb + a["z"] + 0.05, 0.6, 0.01, 0.35)
        for u in f.get("downpipes", []):
            E.box(K((0.85, 0.85, 0.82)), u, 0.02, zb, 0.09, 0.09, eave - zb)
        for p in f.get("planters", []):
            E.box(K(p.get("box", "b7b8b4")), p["at"], p.get("out", 2.0), zb - 0.1, p.get("w", 1.6), 0.8, 0.65)
            E.box(K((0.12, 0.22, 0.08)), p["at"], p.get("out", 2.0) + 0.05, zb + 0.55, p.get("w", 1.6) - 0.1, 0.7, 0.45)


def footpaths():
    """[(polygon, kerb polyline[, "asphalt"])]: footpaths (and lost road surface) traced from the aerial, for street_ground.prepare 'paved'."""
    out = []
    for f in doc().get("footpaths", []):
        if f.get("surface") in ("asphalt", "grass", "lawn", "repaint"):                     # road the photo reading lost under tree shade; garden beds and verges
            out += [(q, [], f["surface"]) for q in f["polys"]]
        else:
            out.append((f["poly"], f["kerb"]))
    for q in ([] if os.environ.get("STREET_NO_MARKS") else doc().get("marks", {}).get("clear", [])):    # road whose paint is noted by hand ('marks'): the photo's reading of it goes
        out.append((q, [], "repaint"))
    return out


def marks(K, G):
    """Road paint noted by hand from the aerial where the photo reading garbles it ('marks'):
    'lines' [{"pts", "w", "dash": [on, off], "colour"}], 'bays' [{"from", "step", "n", "len"}] parking bay lines,
    'hatch' [{"poly", "angle" deg, "gap", "w"}] painted islands. 'clear' polygons drop the photo's own marks first."""
    m = {} if os.environ.get("STREET_NO_MARKS") else doc().get("marks", {})    # STREET_NO_MARKS=1: test the automatic reading alone
    n = 0

    def run(a, b, w, col, dash=None):
        ln = math.dist(a, b)
        if ln < 0.05 or not G.has(*a):
            return 0
        ux, uy = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
        on, off = dash or (ln, 0.0)
        s, k = 0.0, 0
        while s < ln - 0.05:
            e = min(s + on, ln)
            t = s
            while t < e - 1e-6:                                          # a metre at a time, so it lies on the ground
                u = min(t + 1.0, e)
                p, q = (a[0] + ux * t, a[1] + uy * t), (a[0] + ux * u, a[1] + uy * u)
                K(col).beam((p[0], p[1], G.z(*p) + 0.008), (q[0], q[1], G.z(*q) + 0.008), w, 0.004)
                t = u
            s, k = e + off, k + 1
        return k

    tone = {"white": "cdcdc7", "yellow": "d8b21c"}
    for l in m.get("lines", []):
        for a, b in zip(l["pts"], l["pts"][1:]):
            n += run(a, b, l.get("w", 0.12), tone[l.get("colour", "white")], l.get("dash"))
    for b in m.get("bays", []):
        for i in range(b["n"]):
            a = (b["from"][0] + b["step"][0] * i, b["from"][1] + b["step"][1] * i)
            n += run(a, (a[0] + b["len"][0], a[1] + b["len"][1]), b.get("w", 0.12), tone["white"])
    for h in m.get("hatch", []):
        def inp(x, y, r=h["poly"]):
            c = False
            for (ax, ay), (bx, by) in zip(r, r[1:] + r[:1]):
                if (ay > y) != (by > y) and x < ax + (bx - ax) * (y - ay) / (by - ay):
                    c = not c
            return c
        an = math.radians(h.get("angle", 45.0))
        ux, uy = math.cos(an), math.sin(an)
        cx, cy = sum(p[0] for p in h["poly"]) / len(h["poly"]), sum(p[1] for p in h["poly"]) / len(h["poly"])
        r = max(math.dist((cx, cy), p) for p in h["poly"])
        k = -int(r / h.get("gap", 1.0)) - 1
        while k * h.get("gap", 1.0) <= r:
            ox, oy = cx - uy * k * h.get("gap", 1.0), cy + ux * k * h.get("gap", 1.0)
            ins = [t / 10.0 for t in range(int(-r * 10), int(r * 10) + 1) if inp(ox + ux * t / 10.0, oy + uy * t / 10.0)]
            if ins:
                n += run((ox + ux * ins[0], oy + uy * ins[0]), (ox + ux * ins[-1], oy + uy * ins[-1]), h.get("w", 0.4), tone["white"])
            k += 1
        for a, b in zip(h["poly"], h["poly"][1:] + h["poly"][:1]):
            n += run(a, b, 0.12, tone["white"])
    return n


def kerb_points(R):
    """Kerb lines noted from the aerial where the photo reading lost them (under trees, past a kerb build-out):
    a point every metre, 0.3 m in from the kerb towards the road, the form street_ground.prepare's 'known' takes."""
    import numpy as np
    out = []
    p = doc().get("kerbs", [])
    for k in p or []:
        pts = k["pts"]
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = max(1, int(math.dist((ax, ay), (bx, by))))
            for i in range(n + 1):
                x, y = ax + (bx - ax) * i / n, ay + (by - ay) * i / n
                d, h, side, half, fx, fy = R.near(x, y)
                if d > 0.5:
                    out.append((x + (fx - x) / d * 0.3, y + (fy - y) / d * 0.3))
    return np.asarray(out, "f8").reshape(-1, 2)


def gable_roof(K, ring, i, eave, rise, wall, roof):
    """A pitched roof whose gable end stands on edge i: the wall carried up into the triangle, two roof planes."""
    a, b = ring[i], ring[(i + 1) % 4]
    c, d = ring[(i + 2) % 4], ring[(i + 3) % 4]
    m0 = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    m1 = ((c[0] + d[0]) / 2, (c[1] + d[1]) / 2)
    top = eave + rise
    for p, q, m in ((a, b, m0), (c, d, m1)):                             # the two gable ends
        K(wall).add([(p[0], p[1], eave), (q[0], q[1], eave), (m[0], m[1], top)], [[0, 1, 2], [2, 1, 0]])
    R = K(roof)
    for p, q in ((a, d), (b, c)):                                        # the two planes, eave to ridge, with a thickness
        vs = [(p[0], p[1], eave), (q[0], q[1], eave), (m1[0], m1[1], top), (m0[0], m0[1], top)]
        R.add(vs + [(x, y, z + 0.06) for x, y, z in vs], [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [3, 2, 6, 7], [0, 3, 7, 4], [1, 5, 6, 2]])
    for k in range(1, 12):                                               # barge boards and the ribs of the sheet
        t = k / 12.0
        for p, q in ((a, d), (b, c)):
            s0 = (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, eave + 0.07)
            s1 = (m0[0] + (m1[0] - m0[0]) * t, m0[1] + (m1[1] - m0[1]) * t, top + 0.07)
            R.beam(s0, s1, 0.04)


def fences(K, T, G):
    """Front fences ('fences': [{"pts", "h", "pier", "panel", "every", "arched", "text"}]): piers with panels between.
    The street is on the right of the way the points run; 'text' is painted on that side of the first run."""
    n = 0
    for f in doc().get("fences", []):
        pts = f["pts"]
        if not G.has(*pts[0]):
            continue
        h, every = f.get("h", 1.5), f.get("every", 2.6)
        pier, panel = K(f.get("pier", "d9cfb4")), K(f.get("panel", "f4f3ee"))
        for k, ((ax, ay), (bx, by)) in enumerate(zip(pts, pts[1:])):
            ln = math.dist((ax, ay), (bx, by))
            hd = math.atan2(by - ay, bx - ax)
            m = max(1, int(round(ln / every)))
            for j in range(m + 1):
                x, y = ax + (bx - ax) * j / m, ay + (by - ay) * j / m
                if f.get("piers", True):
                    pier.box(x, y, G.z(x, y) - 0.2, 0.36, 0.36, h + 0.3, hd)
                if j < m:
                    cx, cy = ax + (bx - ax) * (j + 0.5) / m, ay + (by - ay) * (j + 0.5) / m
                    z = G.z(cx, cy) - 0.2
                    if f.get("pickets"):                               # a low wall and white pickets on a rail above it
                        pk = f["pickets"]
                        wh = pk.get("wall_h", 0.0)
                        if wh:
                            panel.box(cx, cy, z, ln / m - 0.3, f.get("thick", 0.25), wh, hd)
                        pc = K(pk.get("col", "f2f1ec"))
                        span = ln / m - 0.36
                        for kk in range(int(span / 0.13) + 1):
                            t = (j + 0.5) / m + (kk * 0.13 - span / 2) / ln
                            px, py = ax + (bx - ax) * t, ay + (by - ay) * t
                            pc.box(px, py, z + wh, 0.07, 0.025, h - wh - 0.05, hd)
                        for rz in (z + wh + 0.15, z + h - 0.3):
                            pc.box(cx, cy - 0.0, rz, ln / m - 0.3, 0.05, 0.07, hd)
                    else:
                        panel.box(cx, cy, z, ln / m - 0.3, f.get("thick", 0.1), h - (0.15 if f.get("arched") else 0.0), hd)
                    if f.get("arched"):                                  # the panel's top steps up to a rounded middle
                        for wd, up in ((0.7, 0.2), (0.4, 0.33)):
                            panel.box(cx, cy, z + h - 0.15, (ln / m - 0.3) * wd, f.get("thick", 0.1), up, hd)
            if k == 0 and f.get("text"):
                nx, ny = math.sin(hd), -math.cos(hd)
                cx, cy = (ax + bx) / 2 + nx * (f.get("thick", 0.1) / 2 + 0.03), (ay + by) / 2 + ny * (f.get("thick", 0.1) / 2 + 0.03)
                T.append((f["text"], (cx, cy, G.z(cx, cy) - 0.2 + h * 0.55), math.atan2(ny, nx), f.get("size", 0.6), _hx(f.get("fg", "ffffff"))))
        n += 1
    return n


def pylons(K, T, G):
    """Free-standing sign pylons ('pylons': [{"at", "face" deg, "h", "w", "panels": [{"text", "bg", "fg", "h", "size",
    "shift"}], "leg": [side, width]}]): two posts and a stack of panels read from both sides. 'leg' fills one side below
    the panels as a solid slab (a portal sign: a beam on one leg); a panel's 'shift' slides its badge and words along the board."""
    n = 0
    for p in doc().get("pylons", []):
        x, y = p["at"]
        if not G.has(x, y):
            continue
        z = G.z(x, y)
        a = math.radians(p.get("face", 0.0))
        ux, uy = -math.sin(a), math.cos(a)                               # along the board
        w, h = p.get("w", 2.0), p.get("h", 7.0)
        for s in (() if p.get("leg") else (-1, 1)):                      # a portal stands on its leg, not on posts
            K(p.get("post", "e6e6e2")).box(x + ux * s * (w / 2 + 0.08), y + uy * s * (w / 2 + 0.08), z, 0.16, 0.16, h, a)
        top = z + h - 0.15
        if p.get("leg"):
            sd, lw = p["leg"]
            lh = h - 0.15 - sum(pn.get("h", 1.0) for pn in p["panels"])
            K(p.get("post", "e6e6e2")).box(x + ux * sd * (w - lw) / 2, y + uy * sd * (w - lw) / 2, z, 0.14, lw, lh, a)
        for pn in p["panels"]:
            ph = pn.get("h", 1.0)
            sx, sy = ux * pn.get("shift", 0.0), uy * pn.get("shift", 0.0)
            K(pn.get("bg", "1c1d1f")).box(x, y, top - ph, 0.14, w, ph - 0.05, a)
            if pn.get("logo"):                                           # a square badge over the words (a bank's star)
                for s in (1, -1):
                    K(pn["logo"]).box(x + sx + math.cos(a) * 0.08 * s, y + sy + math.sin(a) * 0.08 * s, top - ph * 0.42, 0.02, ph * 0.3, ph * 0.3, a)
            for s in ((1, -1) if pn.get("text", "").strip() else ()):
                T.append((pn["text"], (x + sx + math.cos(a) * 0.09 * s, y + sy + math.sin(a) * 0.09 * s, top - ph / 2), a + (0 if s > 0 else math.pi), pn.get("size", 0.32), _hx(pn.get("fg", "ffffff"))))
            top -= ph
        n += 1
    return n


def boxes(K, G):
    """Plain kerbside things seen in the photos ('boxes': [{"at", "size": [along, deep, high], "face" deg, "colour", "lid"}]):
    a bin enclosure, a cabinet, a clipped hedge. 'face' is the way the 'deep' side points, anticlockwise from east. 'lid' adds a thin overhanging top in that colour."""
    n = 0
    for b in doc().get("boxes", []):
        x, y = b["at"]
        if not G.has(x, y):
            continue
        w, dp, h = b["size"]
        if b.get("to"):                                                  # a flat strip (a dish drain) from 'at' to 'to', in pieces 'along' long that follow the ground
            tx, ty = b["to"]
            ln = math.hypot(tx - x, ty - y)
            k = max(1, int(round(ln / w)))
            a = math.atan2(ty - y, tx - x) - math.pi / 2
            for i in range(k):
                px, py = x + (tx - x) * (i + 0.5) / k, y + (ty - y) * (i + 0.5) / k
                K(b.get("colour", "8a8d90")).box(px, py, G.z(px, py), dp, ln / k + 0.02, h, a)
            n += 1
            continue
        z, a = G.z(x, y), math.radians(b.get("face", 0.0))
        K(b.get("colour", "8a8d90")).box(x, y, z, dp, w, h, a)
        if b.get("lid"):
            K(b["lid"]).box(x, y, z + h, dp + 0.12, w + 0.12, 0.06, a)
        n += 1
    return n


def map_records():
    """Every footprint record of the model: the city's (wide) and, for the blocks round the Spire, the cleaned LiDAR
    trace the centre is built from, which wins where both hold a building."""
    out = {}
    wide, near = os.path.join(L.REF, "wide", "buildings_wide.json.gz"), os.path.join(L.REF, "lidar", "buildings_clean.json")
    if os.path.exists(wide):
        d = json.load(gzip.open(wide))
        out = {b["osm"]: b for b in (d["buildings"] if isinstance(d, dict) else d)}
    if os.path.exists(near):
        out.update((b["osm"], b) for b in json.load(open(near))["buildings"])
    return out


def footprints(tiers=False, key=None):
    """{osm: ring} of every footprint rebuilt here or in the house and tower notes; tiers: all its
    rings, not the lowest; key: that value of the map record instead."""
    import street_houses
    import street_towers
    import street_park
    want = {o for b in specs() for o in b.get("clear_osm", [])} | street_houses.osms() | street_towers.osms() | street_park.osms()
    if not want:
        return {}
    recs = {o: b for o, b in map_records().items() if o in want}
    if key:
        return {o: b[key] for o, b in recs.items()}
    return {o: [t["ring"] for t in b["tiers"]] if tiers else b["tiers"][0]["ring"] for o, b in recs.items()}


def _band_corners(ring):
    """Where a footprint's old balcony bands have their corners: buildings.dress hangs them 1.2 m outside the walls."""
    import buildings
    return [p for d in (1.15, 1.2) for p in buildings.offset(ring, d)]


def _on_band(ws, corners, tol=0.06):
    """A tile face every corner of which is a corner of that band (so a neighbour's wall in the same rim stays)."""
    return all(any(abs(v.x - x) < tol and abs(v.y - y) < tol for x, y in corners) for v in ws)


def _on_box(ring, ws, tol=0.5):
    """All these corners stand within the ring's own box, squared to its longest side: a guessed gable roof is built on
    that box, so on a skewed footprint its end triangles hang outside the ring."""
    n = len(ring)
    a, b = max(((ring[i], ring[(i + 1) % n]) for i in range(n)), key=lambda e: math.dist(*e))
    c, d = (b[0] - a[0]) / math.dist(a, b), (b[1] - a[1]) / math.dist(a, b)
    us, vs = [x * c + y * d for x, y in ring], [y * c - x * d for x, y in ring]
    return all(min(us) - tol < v.x * c + v.y * d < max(us) + tol and min(vs) - tol < v.y * c - v.x * d < max(vs) + tol for v in ws)


def _inside(ring, x, y, tol=0.15):
    n = len(ring)
    c = False
    for i in range(n):
        (ax, ay), (bx, by) = ring[i], ring[(i + 1) % n]
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            c = not c
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy or 1.0)))
        if math.hypot(x - ax - t * dx, y - ay - t * dy) < tol:
            return True
    return c


TREE_WORDS = ("tree", "palm", "frond", "leaf", "leaves", "crown", "trunk")


def _in_ring(x, y, ring):
    hit = False
    for (ax, ay), (bx, by) in zip(ring, ring[1:] + ring[:1]):
        if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay):
            hit = not hit
    return hit


def _clear_mangroves(bpy):
    """'no_mangroves' [[x, y], ...] rings: dry land that the Howard Smith Wharves mangrove rule (low ground inside its
    box) wrongly grew mangroves on, e.g. the low CBD streets by Eagle St. Their faces go."""
    import bmesh
    rings = doc().get("no_mangroves", [])
    cut = 0
    for ob in bpy.data.objects if rings else []:
        if ob.type != "MESH" or "mangrove" not in ob.name.lower():
            continue
        if ob.data.users > 1:
            ob.data = ob.data.copy()
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        mw = ob.matrix_world
        gone = []
        for f in bm.faces:
            c = mw @ f.calc_center_median()
            if any(_in_ring(c.x, c.y, r) for r in rings):
                gone.append(f)
        if gone:
            cut += len(gone)
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bm.to_mesh(ob.data)
        bm.free()
    return cut


def _clear_trees(bpy):
    """'no_trees' [x, y, r] also takes out the trees baked into the loaded tiles and the Spire area scene (in the city
    centre they come from the LiDAR tree points, which read balconies and eaves as tall trees right against a facade)."""
    import bmesh
    import mathutils
    spots = doc().get("no_trees", [])
    cut = _clear_mangroves(bpy)
    if not spots:
        return cut
    for ob in bpy.data.objects:
        if ob.type != "MESH" or ob.name.startswith("street_tree") or not any(w in ob.name.lower() for w in TREE_WORDS):
            continue                                                   # tile trees (name@tile) and the Spire area's own (cbd_ext_tree_crowns, bg_tree_*)
        bb = [ob.matrix_world @ mathutils.Vector(c) for c in ob.bound_box]
        mx0, mx1, my0, my1 = min(v.x for v in bb), max(v.x for v in bb), min(v.y for v in bb), max(v.y for v in bb)
        hit = [q for q in spots if mx0 - q[2] < q[0] < mx1 + q[2] and my0 - q[2] < q[1] < my1 + q[2]]
        if not hit:
            continue
        if ob.data.users > 1:
            ob.data = ob.data.copy()
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        mw = ob.matrix_world
        gone = []
        for f in bm.faces:
            ws = [mw @ v.co for v in f.verts]
            cx, cy = sum(v.x for v in ws) / len(ws), sum(v.y for v in ws) / len(ws)
            if any(math.hypot(cx - x, cy - y) < r for x, y, r in hit):
                gone.append(f)
        if gone:
            cut += len(gone)
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bm.to_mesh(ob.data)
        bm.free()
    return cut


def clear(bpy, G):
    """Cut out of the loaded tiles every face above the ground whose middle is inside a footprint we rebuild."""
    import bmesh
    import mathutils
    # 'clear_pad' (m): also cut a rim of the old tile just outside the plan (a LiDAR ledge traced a little wider than the walls)
    import street_towers
    far, by_osm = street_towers.osms(), footprints(tiers=True)
    stacks = list(by_osm.values())
    fp = [t[0] for t in stacks]                # a 10 MB gz json (~2 s to load): load it once, never per ring
    rings = fp + [inset(b["plan"], -b["clear_pad"]) if b.get("clear_pad") else b["plan"] for b in specs()]
    cut = _clear_trees(bpy)
    if not rings:
        return cut
    # 'clear_top' (AHD m): rebuild only the podium of a tower; faces wholly above it (the tower the LiDAR traced) stay
    tops = [1e9] * len(fp) + [b.get("clear_top", 1e9) for b in specs()]
    top_of = {id(r): t for r, t in zip(rings, tops)}
    # a cleared LiDAR footprint's eave and gable trims sit on its outline, a little outside it: they went unseen and
    # hung in the air over the rebuilt shop (grey "pyramids" over Racecourse Rd's KSD corner, 17 Dec)
    tol_of = {id(r): (0.7 if k < len(fp) else 0.15) for k, r in enumerate(rings)}
    band = {id(t[0]): [p for r in t for p in _band_corners(r)] for t in stacks}      # an upper tier's bands hang round its own ring
    # past the street layer only the noted towers are rebuilt; everything else keeps its old box there
    anywhere = {id(t[0]) for o, t in by_osm.items() if o in far}
    boxes = [(min(p[0] for p in r) - 1, min(p[1] for p in r) - 1, max(p[0] for p in r) + 1, max(p[1] for p in r) + 1) for r in rings]
    for ob in bpy.data.objects:
        if ob.type != "MESH" or "@" not in ob.name or ob.hide_render or ob.name.startswith(("far_ground", "far_path", "far_roads")):
            continue                                   # (the coarse ground is no building: cut, it left holes with the sky showing)
        bb = [ob.matrix_world @ mathutils.Vector(c) for c in ob.bound_box]
        mx0, mx1, my0, my1 = min(v.x for v in bb), max(v.x for v in bb), min(v.y for v in bb), max(v.y for v in bb)
        near = [(r, b) for r, b in zip(rings, boxes) if not (mx1 < b[0] or mx0 > b[2] or my1 < b[1] or my0 > b[3])]
        if not near:
            continue
        if ob.data.users > 1:
            ob.data = ob.data.copy()
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        mw = ob.matrix_world
        gone = []
        for f in bm.faces:
            c = mw @ f.calc_center_median()
            cx, cy = c.x, c.y
            here = [r for r, (x0, y0, x1, y1) in near if x0 - 1 < cx < x1 + 1 and y0 - 1 < cy < y1 + 1]
            if not G.has(cx, cy):
                here = [r for r in here if id(r) in anywhere]
            if not here:
                continue
            ws = [mw @ v.co for v in f.verts]
            if max(v.z for v in ws) > G.z(cx, cy) + 1.0 and any(_inside(r, cx, cy, tol_of[id(r)]) and min(v.z for v in ws) < top_of[id(r)] - 0.05 for r in here):
                gone.append(f)
            elif max(v.z for v in ws) > G.z(cx, cy) + 1.0 and any(id(r) in band and all(_inside(r, v.x, v.y, 0.7) for v in ws) for r in here):
                gone.append(f)                     # the roof of an L or U shaped plan: its middle falls in the open corner
            elif len(ws) == 3 and "_roof_" in ob.name and any(id(r) in band and _on_box(r, ws) for r in here):
                gone.append(f)
            elif any(id(r) in band and _on_band(ws, band[id(r)]) for r in here):
                gone.append(f)
        if gone:
            cut += len(gone)
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bm.to_mesh(ob.data)
        bm.free()
    return cut


def tree_kinds(trees):
    """Trees noted from the street photos ('trees': [{"at", "kind"}]): the LiDAR tree nearest each note (within 4 m)
    takes that kind, e.g. a Canary Island palm whose wide head the LiDAR reads as a spreading tree. A note's "r"
    (crown radius, m) and "h" (top, m) beat the LiDAR's when the photo and aerial show a bigger crown, e.g. a fig
    whose canopy the LiDAR split into several small tops."""
    notes = doc().get("trees", [])
    out = [list(t) for t in trees]
    for n in notes:
        best = min(range(len(out)), key=lambda i: math.dist(out[i][:2], n["at"]), default=None)
        if best is not None and math.dist(out[best][:2], n["at"]) < 4.0:
            t = out[best]
            out[best] = [t[0], t[1], n.get("h", t[2]), n.get("r", t[3]), t[4], n["kind"]]
    return out


def roofs():
    """Plan boxes of what this builds, so no LiDAR 'tree' grows through it (the plans only: a traced footprint
    often reaches over the footpath and its palms)."""
    out = []
    for r in [b["plan"] for b in specs()]:
        out.append([min(p[0] for p in r), min(p[1] for p in r), max(p[0] for p in r), max(p[1] for p in r)])
    notes = doc()
    for p in notes.get("pylons", []):                                      # the LiDAR reads a tall sign as a tree
        r = p.get("w", 2.0) / 2 + 0.2
        out.append([p["at"][0] - r, p["at"][1] - r, p["at"][0] + r, p["at"][1] + r])
    for x, y, r in notes.get("no_trees", []):                              # 'no_trees': [x, y, radius] where the photos show none
        out.append([x - r + 1, y - r + 1, x + r - 1, y + r - 1])
    return out


def build(T, G, col):
    K = Kit()
    done = []
    for b in specs():
        x, y = b["plan"][0]
        if not (G.x0 < x < G.x1 and G.y0 < y < G.y1):
            continue
        one(K, T, b, G)
        done.append(b["id"])
    npyl = pylons(K, T, G)
    boxes(K, G)
    marks(K, G)
    nfen = fences(K, T, G)
    import street_walls
    street_walls.build(K, G)
    objs = []
    ob = K.glass.object("street_front_glass", col, "road")
    if ob:
        ob.data.materials[0] = C.material_rgb("street_front_glass", (0.03, 0.045, 0.05), shader="glass")
        objs.append(ob.name)
    for key, (mb, rgb) in K.bufs.items():
        ob = mb.object("street_front_" + key, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_front_" + key, rgb, shader="render")
            objs.append(ob.name)
    return {"buildings": done, "pylons": npyl, "fences": nfen, "objects": objs}
