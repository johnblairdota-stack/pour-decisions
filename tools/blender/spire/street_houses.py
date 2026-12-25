"""Whole houses rebuilt from street photos, by the hundred: tools/city/houses/*.json holds one short note per house.

street_auto.py gives a house nobody has looked at a usual front, drawn from its id. A house in the notes here has been
looked at (a Mapillary photo for the front, the 2022 aerial for the roof), so the box traced from the LiDAR is cut out
and the house is built again: the roof over its real outline, boarded or brick walls on their stumps, the verandah and
stairs where the photo has them, window hoods, and the front fence. What a note leaves out is not guessed at in the
notes; the builder fills in only what a photo cannot show (side windows, the stumps in the middle).

Everything is measured in the house's own frame, as a person on the footpath sees it: u runs left to right along the
front from 0 at the left end of the outline, v runs back from the front. "w" below is the outline's whole width.

A note: {"osm", "hidden": ["walls"] when trees or a wall hide the house itself (its fence and roof are then the real
part, its walls plain), "guess": ["walls"] when no photo shows the front (a second row, or trees) but the walls get the
builder's usual windows (the plan and roof are still real), "open": true (a carport: posts, no walls), "front": the outline's edge that faces the street (its index in buildings_wide.json.gz), "seen": photo
ids, "wall", "trim", "roof": hex colours, "clad": "boards"|"brick"|"block"|"render"|"fibro",
"roof_kind": "hip"|"gable" (the ridge runs back from the street)|"cross" (the ridge runs along the street)|"flat",
"storeys": storeys above the floor line (1), "floor": floor height above the ground at the front, m (default: worked
out from the LiDAR roof height), "under": "open"|"batten"|"boards"|"brick"|"block" (what closes in the space under the
floor), "under_col", "garage": [u, width] (a door in the space under the floor),
"gables": [{"u": [u0, u1], "deco": "battens"|"boards"|"truss", "col"}] (gables facing the street on the hip),
"verandah": {"u": [u0, u1], "d": depth (set in under the main roof, or "out": true to stand in front of the walls with
a roof of its own), "rail": "balusters"|"battens"|"solid"|"glass"|"iron"|"none", "col", "roof", "closed": true (louvres
or casements above the rail)}, "stairs": {"u", "w", "run": "out"|"left"|"right", "col"},
"windows": [[u, width]] on the front (default: one in each closed part), "win": "casement"|"slider"|"louvre",
"hoods": hex (a sheet hood over each front window), "side_windows": false,
"balconies": true (flats: a balcony in each window bay of each floor) or [i, ...] (only in these bays, counted from 0, and
none on the ground floor),
"fence": {"kind": "picket"|"paling"|"battens"|"brick"|"block"|"render"|"chain"|"hedge"|"rail"|"piers", "h", "col",
"pier": hex, "wall_h": a low wall under the panels, "gate": u, "from", "to": u, "path": m behind the kerb (3.4), or
"off": m in front of the outline, "every": m between posts} ("kind" can also be "slats", "iron" or "sheet";
or a list of them on a corner block, "edge": the outline's edge a side fence runs along),
"hedge": {"from", "to", "h", "off"}}

"units": [{"u": [u0, u1], "v": [v0, v1], "turn": deg, "h": roof top above the ground, ...}, ...]: the LiDAR trace often
draws one box round several houses and their yards. Each unit is a building of its own inside that box, read off the
aerial, with the note's colours and any key of its own (its u then runs from its own left end). [] = nothing stands there
now; with "trees": true the LiDAR box was a tree crown, so the tree is left to grow there.

Sheds and shops: "tall": true (one storey from the ground to the eaves, whatever the height), "clad": "sheet" (ribbed wall sheeting), "bands": [[z0, z1, hex], ...] (a strip of the walls in another
colour, z up from the floor, all the way round), "rollers": [[u, width, height, hex], ...] (roller doors on the front),
"signs": [{"u", "z" (its middle, up from the floor), "w", "h", "col", "text", "fg", "size"}] (boards on the front),
"awning": {"u": [u0, u1], "d", "z", "h": fascia height, "col", "text", "fg", "size", "posts": true}
"""
import glob
import json
import math
import os

import layout as L
import common as C
import street_frontage as SF

NOTES = os.path.join(L.REPO, "tools", "city", "houses")
_cache = {}


def notes():
    if "n" not in _cache:
        out = []
        for f in sorted(glob.glob(os.path.join(NOTES, "*.json"))):
            if not f.endswith(".views.json"):
                out += json.load(open(f))["houses"]
        _cache["n"] = out
    return _cache["n"]


def osms():
    return {n["osm"] for n in notes()}


def records():
    """{osm: footprint record} of the noted houses."""
    if "r" not in _cache:
        want = osms()
        _cache["r"] = {o: b for o, b in SF.map_records().items() if o in want} if want else {}
    return _cache["r"]


def boxes():
    """Plan boxes of the noted houses, so no LiDAR 'tree' grows through a roof."""
    out, trees = [], {n["osm"] for n in notes() if n.get("trees")}
    for o, b in records().items():
        if o in trees:
            continue
        r = b["tiers"][0]["ring"]
        out.append([min(p[0] for p in r) + 1, min(p[1] for p in r) + 1, max(p[0] for p in r) - 1, max(p[1] for p in r) - 1])
    return out


def _snap(vals, tol=0.7):
    """Sorted unique positions, close ones merged (a traced outline jogs by a few tenths)."""
    out = []
    for v in sorted(vals):
        if out and v - out[-1][-1] < tol:
            out[-1].append(v)
        else:
            out.append([v])
    return [sum(g) / len(g) for g in out]


class House:
    """The note's frame and the outline cut into cells: u to the right as seen from the street, v back from it."""

    def __init__(self, note, rec):
        ring = [tuple(p) for p in rec["tiers"][0]["ring"]]
        ar = SF._area(ring)
        i = note["front"]
        (ax, ay), (bx, by) = ring[i], ring[(i + 1) % len(ring)]
        ln = math.dist((ax, ay), (bx, by))
        s = 1.0 if ar > 0 else -1.0
        self.n = (s * (by - ay) / ln, -s * (bx - ax) / ln)                 # outward, to the street
        self.r = (-self.n[1], self.n[0])                                   # to the right of someone facing the house
        self.h = math.atan2(self.r[1], self.r[0])
        us, vs = [p[0] * self.r[0] + p[1] * self.r[1] for p in ring], [-(p[0] * self.n[0] + p[1] * self.n[1]) for p in ring]
        self.u0, self.v0 = min(us), min(vs)
        self.ring = [(u - self.u0, v - self.v0) for u, v in zip(us, vs)]
        self.w, self.depth = max(us) - self.u0, max(vs) - self.v0
        self.gu, self.gv = _snap([p[0] for p in self.ring]), _snap([p[1] for p in self.ring])
        self.cells = {(a, b) for a in range(len(self.gu) - 1) for b in range(len(self.gv) - 1)
                      if C.point_in_ring((self.gu[a] + self.gu[a + 1]) / 2, (self.gv[b] + self.gv[b + 1]) / 2, self.ring)}

    def p(self, u, v):
        a, b = u + self.u0, -(v + self.v0)
        return (self.r[0] * a + self.n[0] * b, self.r[1] * a + self.n[1] * b)

    def box(self, buf, u, v, z, w, d, hgt):
        """A box centred on (u, v)."""
        x, y = self.p(u, v)
        buf.box(x, y, z, w, d, hgt, self.h)

    def pts(self, uvz):
        return [(*self.p(u, v), z) for u, v, z in uvz]

    def beam(self, buf, a, b, w, h=None):
        buf.beam((*self.p(a[0], a[1]), a[2]), (*self.p(b[0], b[1]), b[2]), w, h)

    def rects(self):
        """The largest rectangles inside the outline: a hip roof over each, overlapping, is the hip roof of the whole."""
        nu, nv = len(self.gu) - 1, len(self.gv) - 1
        out = []
        for a0 in range(nu):
            for a1 in range(a0, nu):
                for b0 in range(nv):
                    for b1 in range(b0, nv):
                        if all((a, b) in self.cells for a in range(a0, a1 + 1) for b in range(b0, b1 + 1)):
                            out.append((a0, a1, b0, b1))
        big = [r for r in out if not any(q != r and q[0] <= r[0] and q[1] >= r[1] and q[2] <= r[2] and q[3] >= r[3] for q in out)]
        return [(self.gu[a0], self.gu[a1 + 1], self.gv[b0], self.gv[b1 + 1]) for a0, a1, b0, b1 in big
                if min(self.gu[a1 + 1] - self.gu[a0], self.gv[b1 + 1] - self.gv[b0]) > 1.6]


def roof_mesh(H, buf, R, eave, slope, kind, cap):
    """One pitched roof over the rectangle R = (u0, u1, v0, v1): hip, gable (ridge runs back) or cross (ridge along)."""
    u0, u1, v0, v1 = R
    w, d = u1 - u0, v1 - v0
    half = min(w, d) / 2 if kind == "hip" else (w / 2 if kind == "gable" else d / 2)
    top = eave + slope * half
    if kind == "gable":
        a, b = ((u0 + u1) / 2, v0), ((u0 + u1) / 2, v1)
    elif kind == "cross":
        a, b = (u0, (v0 + v1) / 2), (u1, (v0 + v1) / 2)
    elif w >= d:
        a, b = (u0 + half, (v0 + v1) / 2), (u1 - half, (v0 + v1) / 2)
    else:
        a, b = ((u0 + u1) / 2, v0 + half), ((u0 + u1) / 2, v1 - half)
    vs = H.pts([(u0, v0, eave), (u1, v0, eave), (u1, v1, eave), (u0, v1, eave), (*a, top), (*b, top)])
    if kind == "cross" or (kind == "hip" and w >= d):
        fs = [[0, 1, 5, 4], [1, 2, 5], [2, 3, 4, 5], [3, 0, 4]]
    else:
        fs = [[0, 1, 4], [1, 2, 5, 4], [2, 3, 5], [3, 0, 4, 5]]
    if kind != "hip":                                                      # the open ends are the gable walls, drawn apart
        fs = [f for f in fs if len(f) == 4]
    buf.add(vs, fs + [f[::-1] for f in fs] if kind != "hip" else fs)
    H.beam(cap, (*a, top + 0.03), (*b, top + 0.03), 0.22, 0.07)            # ridge and hip capping
    if kind == "hip":
        for c in ((u0, v0), (u1, v0), (u1, v1), (u0, v1)):
            e = min((a, b), key=lambda q: math.dist(q, c))
            H.beam(cap, (*c, eave + 0.03), (*e, top + 0.03), 0.18, 0.06)
    return top


def gable_wall(H, K, u0, u1, v, eave, rise, wall, trim, deco, face=-1):
    """The triangle under a gable's roof ends, with its bargeboards and what is fixed to it."""
    m = (u0 + u1) / 2
    K(wall).add(H.pts([(u0, v, eave), (u1, v, eave), (m, v, eave + rise)]), [[0, 1, 2], [2, 1, 0]])
    t = K(trim)
    o = v + face * 0.12
    for a in (u0 - 0.1, u1 + 0.1):
        H.beam(t, (a, o, eave - 0.08), (m, o, eave + rise + 0.05), 0.05, 0.2)
    H.box(t, m, v + face * 0.05, eave - 0.1, u1 - u0, 0.08, 0.16)
    if deco == "battens":
        n = max(2, int((u1 - u0) / 0.55))
        for k in range(1, n):
            u = u0 + (u1 - u0) * k / n
            hh = rise * (1 - abs(u - m) / ((u1 - u0) / 2)) - 0.1
            if hh > 0.1:
                H.box(t, u, v + face * 0.03, eave, 0.05, 0.04, hh)
    elif deco == "truss":
        H.box(t, m, v + face * 0.12, eave + rise * 0.45, (u1 - u0) * 0.55, 0.06, 0.1)
        H.box(t, m, v + face * 0.12, eave + rise * 0.45, 0.09, 0.06, rise * 0.75)
        for s in (-1, 1):
            H.beam(t, (m, v + face * 0.12, eave + rise * 0.5), (m + s * (u1 - u0) * 0.2, v + face * 0.12, eave + rise * 0.72), 0.05, 0.06)


def rail_run(H, K, a, b, z, kind, col, hgt=1.0):
    """A verandah or stair-landing rail between two (u, v) points at floor z."""
    ln = math.dist(a, b)
    if ln < 0.3 or kind == "none":
        return
    m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    along_u = abs(b[0] - a[0]) > abs(b[1] - a[1])
    size = lambda t: (ln, t) if along_u else (t, ln)
    c = K(col)
    H.box(c, *m, z + hgt - 0.06, *size(0.09), 0.07)
    if kind == "solid":
        H.box(c, *m, z + 0.02, *size(0.06), hgt - 0.08)
        return
    if kind == "glass":
        H.box(K.glass, *m, z + 0.08, *size(0.02), hgt - 0.16)
        return
    H.box(c, *m, z + 0.09, *size(0.06), 0.05)
    step, wd = {"battens": (0.16, 0.09), "iron": (0.13, 0.03)}.get(kind, (0.13, 0.035))
    n = max(1, int(ln / step))
    for k in range(1, n):
        t = k / n
        H.box(c, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, z + 0.1, *((wd, 0.025) if along_u else (0.025, wd)), hgt - 0.16)
    if kind == "iron":                                                     # cast lace: a band of rings reads as a close band from the road
        for zz in (0.35, 0.62):
            H.box(c, *m, z + zz, *size(0.03), 0.06)


def win(H, K, u, v, z, w, h, kind, trim, axis="u", face=-1):
    """A window on a wall that runs along u (axis 'u', facing v*face) or along v."""
    def bx(buf, du, out, zz, ww, dd, hh):
        if axis == "u":
            H.box(buf, u + du, v + face * out, zz, ww, dd, hh)
        else:
            H.box(buf, u + face * out, v + du, zz, dd, ww, hh)
    t = K(trim)
    bx(K.glass, 0, 0.02, z, w, 0.04, h)
    for zz, hh, ov in ((z - 0.08, 0.08, 0.24), (z + h, 0.1, 0.2)):
        bx(t, 0, 0.05, zz, w + ov, 0.12, hh)
    for s in (-1, 1):
        bx(t, s * (w / 2 + 0.04), 0.04, z, 0.09, 0.09, h)
    if kind == "louvre":
        for k in range(1, int(h / 0.16)):
            bx(t, 0, 0.05, z + k * 0.16, w, 0.05, 0.025)
        return
    n = max(1, int(round(w / (0.62 if kind == "casement" else 0.95))))
    for k in range(1, n):
        bx(t, -w / 2 + w * k / n, 0.04, z, 0.055, 0.07, h)
    if kind == "casement":
        bx(t, 0, 0.04, z + h * 0.68, w, 0.06, 0.05)
    else:
        bx(K((0.62, 0.62, 0.6)), 0, -0.0, z + h * 0.62, w - 0.06, 0.05, h * 0.36)     # a blind, part drawn


def hood(H, K, u, v, z, w, col, trim):
    """A skillion sheet hood on brackets over a window on the front."""
    o = 0.65
    a = H.pts([(u - w / 2 - 0.15, v - 0.02, z + 0.42), (u + w / 2 + 0.15, v - 0.02, z + 0.42), (u + w / 2 + 0.15, v - o, z), (u - w / 2 - 0.15, v - o, z)])
    K(col).add(a + [(x, y, q - 0.04) for x, y, q in a], [[0, 1, 2, 3], [7, 6, 5, 4], [0, 3, 7, 4], [1, 5, 6, 2], [3, 2, 6, 7]])
    for s in (-1, 1):
        q = u + s * (w / 2 + 0.05)
        H.beam(K(trim), (q, v - 0.05, z - 0.35), (q, v - o + 0.08, z + 0.0), 0.05, 0.05)


def stairs(H, K, st, u, v, z, zg, trim, deck):
    """A straight flight from the floor at (u, v) down to the ground, run out to the street or along the front."""
    if z - zg < 0.25:
        return
    n = max(2, int(math.ceil((z - zg) / 0.19)))
    w, run = st.get("w", 1.2), st.get("run", "out")
    col, tread = st.get("col", trim), K(st.get("tread", deck))
    du, dv = {"out": (0, -1), "left": (-1, 0), "right": (1, 0)}[run]
    if run != "out":                                                       # a landing in front of the wall first
        H.box(tread, u, v - w / 2, z - 0.12, 1.2, w, 0.12)
        su, sv = u + du * 0.6, v - w / 2
        rail_run(H, K, (u - 0.6, v - w), (u + 0.6, v - w), z, "balusters", col)
    else:
        su, sv = u, v
    for k in range(n):
        t = (k + 0.5) * 0.27
        H.box(tread, su + du * t, sv + dv * t, z - (k + 1) * (z - zg) / n, *((w, 0.29) if run == "out" else (0.29, w)), 0.05)
    end = n * 0.27
    c = K(col)
    for s in (-1, 1):
        ou, ov = (s * w / 2, 0) if run == "out" else (0, s * w / 2)
        a, b = (su + ou, sv + ov), (su + ou + du * end, sv + ov + dv * end)
        H.beam(c, (*a, z - 0.12), (*b, zg - 0.02), 0.05, 0.24)             # the string
        H.beam(c, (*a, z + 0.95), (*b, zg + 1.0), 0.06, 0.07)              # the handrail
        m = int(end / 0.14)
        for k in range(1, m):
            t = k / m
            q = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            zz = z - 0.05 + (zg - z + 0.05) * t
            H.box(c, *q, zz, 0.03, 0.03, 0.98)
        H.box(c, *b, zg, 0.1, 0.1, 1.12)


def hedge(H, K, G, pts, h, thick, seed, col=(0.07, 0.16, 0.045)):
    """A clipped hedge along (u, v) points: small leaf cards over a dark core, so its skin is not a flat wall."""
    import random
    rnd = random.Random(seed)
    tones = [K(tuple(c * s for c in col)) for s in (0.75, 1.0, 1.3)]
    core = K(tuple(c * 0.45 for c in col))
    for a, b in zip(pts, pts[1:]):
        ln = math.dist(a, b)
        if ln < 0.3:
            continue
        hd = H.h + math.atan2(-(b[1] - a[1]), b[0] - a[0])
        parts = max(1, int(ln / 1.5))
        for k in range(parts):
            t = (k + 0.5) / parts
            x, y = H.p(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            core.box(x, y, G.z(x, y) - 0.1, ln / parts, thick * 0.8, h, hd)
        for _ in range(int(ln * h * 170)):                                 # leaf cards at every angle
            t, s, zz = rnd.random(), rnd.choice((-1, 1)), rnd.random()
            top = rnd.random() < thick / (2 * h + thick)
            off = (rnd.random() - 0.5) * thick if top else s * thick * rnd.uniform(0.38, 0.5)
            x, y = H.p(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + off)
            z = G.z(x, y) + (h + rnd.uniform(-0.12, 0.05) if top else zz * h)
            q, e, r = rnd.uniform(0, 6.28), rnd.uniform(-1.0, 1.0), rnd.uniform(0.06, 0.12)
            du = (math.cos(q) * r, math.sin(q) * r, 0.0)
            dv = (-math.sin(q) * math.sin(e) * r, math.cos(q) * math.sin(e) * r, math.cos(e) * r)
            vs = [(x + i * du[0] + j * dv[0], y + i * du[1] + j * dv[1], z + j * dv[2]) for i, j in ((-1, 0), (0, -1), (1, 0), (0, 1))]
            rnd.choice(tones).add(vs, [[0, 1, 2, 3], [3, 2, 1, 0]])


def fence(H, K, G, R, f, seed):
    """The front fence, at the back of the footpath: follows the kerb, 3.4 m behind it unless the note says."""
    u0, u1 = f.get("from", -1.2), f.get("to", H.w + 1.2)
    kerb = lambda u: (lambda q: q[0] - q[3])(R.near(*H.p(u, 0.0)))
    mid = f.get("off", kerb(H.w / 2) - f.get("path", 3.4))
    if not 0.4 < mid < 14.0:
        return False
    def at(u):
        if "off" in f:
            return -mid
        o = kerb(u) - f.get("path", 3.4)
        return -(o if abs(o - mid) < 1.6 else mid)
    kind, h = f["kind"], f.get("h", 1.2)
    col, pier, wh = f.get("col", "f0f0ec"), f.get("pier"), f.get("wall_h", 0.0)
    gate = f.get("gate")
    # on a corner block the line runs on past the side street's kerb, and on a bend it cuts across the road: no fence there
    clear, on = [], None
    for k in range(int((u1 - u0) / 0.4) + 1):
        u = u0 + 0.4 * k
        q = R.near(*H.p(u, at(u)))
        if q[0] - q[3] > 0.3:
            on = on or [u, u]
            on[1] = u
        elif on:
            clear.append(tuple(on))
            on = None
    clear += [tuple(on)] if on else []
    gaps = [(-1e9, 1e9)] if gate is None else [(-1e9, gate - 0.55), (gate + 0.55, 1e9)]
    runs = [(max(a, c), min(b, d)) for a, b in clear for c, d in gaps]
    for a, b in runs:
        if b - a < 0.4:
            continue
        if kind == "hedge":
            n = max(1, int((b - a) / 3))
            hedge(H, K, G, [(a + (b - a) * k / n, at(a + (b - a) * k / n)) for k in range(n + 1)], h, f.get("thick", 0.8), seed, SF._hx(f["col"]) if "col" in f else (0.07, 0.16, 0.045))
            continue
        n = max(1, int(round((b - a) / f.get("every", 2.4))))
        for k in range(n + 1):
            u = a + (b - a) * k / n
            v = at(u)
            x, y = H.p(u, v)
            zz = G.z(x, y) - 0.15
            if pier or kind in ("brick", "block", "render", "piers"):
                H.box(K(pier or col), u, v, zz, 0.35, 0.35, h + 0.27)
            else:
                H.box(K(f.get("post", col)), u, v + 0.05, zz, 0.1, 0.1, h + 0.2)
            if k == n:
                break
            uu = a + (b - a) * (k + 1) / n
            va, vb = v, at(uu)
            um, vm, ln = (u + uu) / 2, (va + vb) / 2, uu - u
            x, y = H.p(um, vm)
            z = G.z(x, y) - 0.1
            c = K(col)
            if wh or kind in ("brick", "block", "render"):
                H.box(K(f.get("wall_col", pier or col)), um, vm, z, ln, 0.22, (wh if kind not in ("brick", "block", "render") else h) + 0.1)
                if kind in ("brick", "block", "render"):
                    H.box(K(f.get("cap", pier or col)), um, vm, z + h + 0.1, ln, 0.27, 0.05)
                    continue
            z += wh
            hh = h - wh
            if kind == "paling" or kind == "sheet":
                H.box(c, um, vm, z, ln, 0.03, hh)
                m = max(1, int(ln / (0.11 if kind == "paling" else 0.2)))
                for j in range(m):                                         # each paling a little off its neighbour
                    H.box(c, u + ln * (j + 0.5) / m, vm - 0.02 - 0.012 * (j % 2), z, ln / m - 0.012, 0.02, hh + (0.03 * ((j * 7) % 3 - 1) if kind == "paling" else 0))
            elif kind == "rail":
                for q in (0.45, 0.95):
                    H.box(c, um, vm, z + hh * q - 0.12, ln, 0.05, 0.13)
            elif kind == "chain":
                w = K((0.45, 0.46, 0.47))
                for q in (0.08, hh):
                    H.box(w, um, vm, z + q, ln, 0.04, 0.04)
                m = int(ln / 0.12)
                for j in range(m):
                    H.box(w, u + ln * j / m, vm, z + 0.08, 0.008, 0.008, hh - 0.08)
                for j in range(1, int(hh / 0.12)):
                    H.box(w, um, vm, z + 0.08 + j * 0.12, ln, 0.008, 0.008)
            elif kind == "slats":
                for j in range(int(hh / 0.13)):
                    H.box(c, um, vm, z + 0.05 + j * 0.13, ln, 0.03, 0.09)
            else:                                                          # pickets or square battens on two rails
                for q in (0.2, hh - 0.3):
                    H.box(c, um, vm + 0.03, z + q, ln, 0.035, 0.07)
                m = max(1, int(ln / (0.13 if kind != "iron" else 0.12)))
                wd = {"picket": 0.075, "battens": 0.045, "iron": 0.02}.get(kind, 0.07)
                for j in range(m):
                    H.box(c, u + ln * (j + 0.5) / m, vm, z + 0.06, wd, 0.02, hh)
    return True


def units(note, rec, G):
    """A note's units as notes and records of their own."""
    H = House(note, rec)
    base = {k: v for k, v in note.items() if k not in ("units", "fence", "hedge")}
    for q in note["units"]:
        (a, b), (c, d) = q["u"], q["v"]
        t, mu, mv = math.radians(q.get("turn", 0.0)), (a + b) / 2, (c + d) / 2
        ring = [H.p(mu + (x - mu) * math.cos(t) - (y - mv) * math.sin(t), mv + (x - mu) * math.sin(t) + (y - mv) * math.cos(t)) for x, y in ((a, c), (b, c), (b, d), (a, d))]
        tier = dict(rec["tiers"][0], ring=ring)
        if "h" in q:
            tier["top_ahd"] = G.z(*H.p(mu, mv)) + q["h"]
        yield {**base, **{k: v for k, v in q.items() if k not in ("u", "v", "turn", "h")}, "front": 0}, dict(rec, tiers=[tier])


def one(K, G, R, note, rec, T=None):
    H = House(note, rec)
    wall, trim, clad = note.get("wall", "e4e0d4"), note.get("trim", "f2f1ec"), note.get("clad", "boards")
    roofc, deck = note.get("roof", "b9bcbd"), note.get("deck", "8a7560")
    st = note.get("storeys", 1)
    kind = note.get("roof_kind", "hip")
    slope = note.get("slope", 0.45 if kind != "flat" else 0.0)
    rects = H.rects() or [(0, H.w, 0, H.depth)]
    span = max(min(r[1] - r[0], r[3] - r[2]) if kind == "hip" else (r[1] - r[0] if kind == "gable" else r[3] - r[2]) for r in rects)
    top = rec["tiers"][0]["top_ahd"]
    zf_ground = [G.z(*H.p(u, -0.5)) for u in (0.5, H.w / 2, H.w - 0.5)]
    zg = sum(zf_ground) / 3
    low = min(G.z(*H.p(u, v)) for u in (0, H.w) for v in (0, H.depth))
    eave = top - slope * span / 2 if kind != "flat" else top - 0.35
    ch = 2.75
    floor = eave - ch * st - 0.1
    if note.get("tall"):                                                   # a shed: one floor on the ground, as high as the LiDAR has it
        floor = zg + 0.15
        ch = eave - floor - 0.1
    elif "floor" in note:                                                  # noted: keep the roof where the LiDAR has it unless that squashes a storey
        floor = zg + note["floor"]
        if not 2.4 * st < eave - floor < 3.3 * st + 0.3:
            eave = floor + ch * st + 0.1
    floor = max(floor, zg + 0.15)
    eave = max(eave, floor + 2.4 * st)
    ch = min(ch, (eave - floor - 0.1) / st)                                # a low block's storeys are lower: no window pokes through the eaves
    E = 0.5                                                                # the outline is the roof's; the walls stand in from it

    # the roof
    rb, cap = K(roofc), K(note.get("cap", roofc))
    if kind == "flat":
        for i, r in enumerate(rects):                                      # (a step each: two tops at one height render black where they overlap)
            H.box(rb, (r[0] + r[1]) / 2, (r[2] + r[3]) / 2, eave, r[1] - r[0], r[3] - r[2], 0.3 + 0.012 * i)
    else:
        for r in rects:
            sub = kind if kind == "hip" or r is max(rects, key=lambda q: (q[1] - q[0]) * (q[3] - q[2])) else "hip"
            t = roof_mesh(H, rb, r, eave + 0.02, slope, sub, cap)
            if sub == "gable":
                deco = note.get("deco", "battens")
                gable_wall(H, K, r[0], r[1], r[2] + 0.35, eave, t - eave - 0.1, note.get("gable_wall", wall), trim, deco)
                gable_wall(H, K, r[0], r[1], r[3] - 0.35, eave, t - eave - 0.1, note.get("gable_wall", wall), trim, None, face=1)
            elif sub == "cross":
                m, hh = (r[2] + r[3]) / 2, t - eave - 0.1
                for uu in (r[0] + 0.35, r[1] - 0.35):
                    K(wall).add(H.pts([(uu, r[2], eave), (uu, r[3], eave), (uu, m, eave + hh)]), [[0, 1, 2], [2, 1, 0]])
    for r in rects:                                                        # soffit and fascia, gutter line
        H.box(K(note.get("fascia", trim)), (r[0] + r[1]) / 2, (r[2] + r[3]) / 2, eave - 0.16, r[1] - r[0] - 0.02, r[3] - r[2] - 0.02, 0.17)
    for g in note.get("gables", []):
        a, b = g["u"]
        rise = slope * (b - a) / 2 * g.get("steep", 1.25)
        fv = min([r[2] for r in rects if r[0] - 0.3 <= (a + b) / 2 <= r[1] + 0.3] or [0.0]) + g.get("v", 0.0)
        back = rise / slope + 0.3 + fv
        m = (a + b) / 2
        vs = H.pts([(a, fv, eave + 0.02), (b, fv, eave + 0.02), (m, fv, eave + rise), (a, back, eave + 0.02), (b, back, eave + 0.02), (m, back, eave + rise)])
        rb.add(vs, [[0, 2, 5, 3], [2, 1, 4, 5], [3, 5, 2, 0], [5, 4, 1, 2]])
        H.beam(cap, (m, fv, eave + rise + 0.03), (m, back, eave + rise + 0.03), 0.2, 0.06)
        gable_wall(H, K, a, b, fv + 0.2, eave, rise - 0.08, g.get("col", wall), g.get("trim", trim), g.get("deco", "battens"))

    # the walls: the outline's cells, less a verandah set in under the roof
    ver = note.get("verandah")
    cu, cv = list(H.gu), list(H.gv)
    inset_v = ver and not ver.get("out")
    if ver:
        ver = dict(ver)
        ver.setdefault("u", [0.0, H.w])
        ver.setdefault("d", 2.0)
        front_v = min([r[2] for r in rects if r[0] - 0.4 <= sum(ver["u"]) / 2 <= r[1] + 0.4] or [0.0])
    if inset_v:
        cu, cv = _snap(cu + ver["u"], 0.35), _snap(cv + [front_v + ver["d"] + E - 0.35], 0.35)
    shut = set()
    for a in range(len(cu) - 1):
        for b in range(len(cv) - 1):
            mu, mv = (cu[a] + cu[a + 1]) / 2, (cv[b] + cv[b + 1]) / 2
            if note.get("open") or not C.point_in_ring(mu, mv, H.ring):
                continue
            if inset_v and ver["u"][0] - 0.05 < mu < ver["u"][1] + 0.05 and mv < front_v + ver["d"] + 0.1:
                continue
            shut.add((a, b))
    if note.get("open"):                                                   # a carport
        for u in (0.4, H.w - 0.4):
            for v in (0.4, H.depth - 0.4):
                x, y = H.p(u, v)
                H.box(K(wall), u, v, G.z(x, y) - 0.2, 0.3, 0.3, eave - G.z(x, y) + 0.1)
    under = note.get("under", "batten")
    ucol = note.get("under_col", {"batten": "3b3a38", "boards": wall, "brick": "8a4f3a", "block": "b5b3ac"}.get(under, wall))
    up = K(wall)
    tall_under = floor - zg > 0.35
    for a, b in shut:
        s = [E if (a - 1, b) not in shut else 0.0, E if (a + 1, b) not in shut else 0.0, E if (a, b - 1) not in shut else 0.0, E if (a, b + 1) not in shut else 0.0]
        x0, x1, y0, y1 = cu[a] + s[0], cu[a + 1] - s[1], cv[b] + s[2], cv[b + 1] - s[3]
        if x1 - x0 < 0.2 or y1 - y0 < 0.2:
            continue
        H.box(up, (x0 + x1) / 2, (y0 + y1) / 2, floor - 0.25, x1 - x0, y1 - y0, eave - floor + 0.2)
        if tall_under and under in ("boards", "brick", "block"):
            H.box(K(ucol), (x0 + x1) / 2, (y0 + y1) / 2, low - 0.3, x1 - x0 - 0.06, y1 - y0 - 0.06, floor - low + 0.1)
        elif under in ("batten", "open"):
            for q in (x0 + 0.15, (x0 + x1) / 2, x1 - 0.15):                # stumps
                for w_ in (y0 + 0.15, (y0 + y1) / 2, y1 - 0.15):
                    x, y = H.p(q, w_)
                    H.box(K((0.4, 0.39, 0.37)), q, w_, G.z(x, y) - 0.3, 0.16, 0.16, floor - 0.2 - G.z(x, y) + 0.3)
            if under == "batten":
                H.box(K((0.02, 0.02, 0.02)), (x0 + x1) / 2, (y0 + y1) / 2, low - 0.3, x1 - x0 - 0.3, y1 - y0 - 0.3, floor - low + 0.05)
        for side, (p, q) in {0: ((x0, y0), (x0, y1)), 1: ((x1, y0), (x1, y1)), 2: ((x0, y0), (x1, y0)), 3: ((x0, y1), (x1, y1))}.items():
            if not s[side]:
                continue
            ln, m = math.dist(p, q), ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
            o = {0: (-1, 0), 1: (1, 0), 2: (0, -1), 3: (0, 1)}[side]
            sz = (0.025, ln) if side < 2 else (ln, 0.025)
            if clad in ("boards", "brick", "block"):                       # the shadow under each lap, or a course line
                step, tint = {"boards": (0.17, 0.72), "brick": (0.26, 0.86), "block": (0.2, 0.84)}[clad]
                line = K(tuple(c * tint for c in SF._hx(wall)))
                zz = floor
                while zz < eave - 0.2:
                    H.box(line, m[0] + o[0] * 0.008, m[1] + o[1] * 0.008, zz, *sz, 0.025 if clad == "boards" else 0.012)
                    zz += step
            if clad == "sheet":                                            # the ribs of the wall sheeting
                rib, n = K(tuple(c * 0.8 for c in SF._hx(wall))), int(ln / 0.5)
                for k in range(1, n):
                    t = k / n
                    H.box(rib, p[0] + (q[0] - p[0]) * t + o[0] * 0.01, p[1] + (q[1] - p[1]) * t + o[1] * 0.01, floor, *((0.03, 0.07) if side < 2 else (0.07, 0.03)), eave - floor - 0.05)
            for z0, z1, bc in note.get("bands", []):
                H.box(K(bc), m[0] + o[0] * 0.02, m[1] + o[1] * 0.02, floor + z0, *((0.05, ln + 0.05) if side < 2 else (ln + 0.05, 0.05)), min(z1, eave - floor) - z0)
            if clad not in ("brick", "sheet"):                             # corner stops and the plate under the floor
                H.box(K(note.get("corner", trim)), m[0] + o[0] * 0.02, m[1] + o[1] * 0.02, floor - 0.28, *((0.05, ln) if side < 2 else (ln, 0.05)), 0.16)
                for e in (p, q):
                    H.box(K(note.get("corner", trim)), *e, floor - 0.2, 0.11, 0.11, eave - floor)
            if tall_under and under == "batten":
                n = max(1, int(ln / 0.14))
                for k in range(n):
                    t = (k + 0.5) / n
                    qx, qy = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t
                    x, y = H.p(qx, qy)
                    zz = G.z(x, y) - 0.05
                    H.box(K(ucol), qx, qy, zz, *((0.03, 0.08) if side < 2 else (0.08, 0.03)), floor - 0.25 - zz)
            if side != 2 and note.get("side_windows", True) and ln > 2.2:   # the sides and back, which no photo shows: a window every few metres
                n = max(1, int(ln / 3.4))
                for lev in range(st):
                    for k in range(n):
                        t = (k + 0.5) / n
                        qx, qy = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t
                        if side == 3:
                            win(H, K, qx, qy, floor + lev * ch + 0.95, 1.2, 1.2, note.get("win", "casement"), trim, "u", 1)
                        else:
                            win(H, K, qx, qy, floor + lev * ch + 0.95, 1.2, 1.2, note.get("win", "casement"), trim, "v", -1 if side == 0 else 1)

    def wall_v(u):
        """Where the front wall stands at u."""
        for b in range(len(cv) - 1):
            for a in range(len(cu) - 1):
                if (a, b) in shut and cu[a] <= u <= cu[a + 1]:
                    return cv[b] + E
        return None

    # the front's windows and door
    vu = ver["u"] if ver else None
    ws = note.get("windows")
    if ws is None:
        ws = []
        parts = [(E, H.w - E)] if not ver else [(E, vu[0]), (vu[1], H.w - E)]
        for a, b in parts:
            if b - a > 1.4:
                n = max(1, int((b - a) / 3.2))
                ws += [[a + (b - a) * (k + 0.5) / n, min(1.8, b - a - 0.8)] for k in range(n)]
    hoods = note.get("hoods")
    wh = note.get("win_h", 1.35)
    bal = note.get("balconies")
    for lev in range(st):
        for wi, w in enumerate(ws):
            v = wall_v(w[0])
            if v is None:
                continue
            z = floor + lev * ch + ((1.95 if hoods else 2.25) - wh)       # a hood needs room under the eaves
            win(H, K, w[0], v, z, w[1], wh, note.get("win", "casement"), trim)
            if hoods and not (vu and vu[0] < w[0] < vu[1]):
                hood(H, K, w[0], v, z + wh + 0.05, w[1], hoods, trim)
            if bal and (bal is True or (wi in bal and lev)):
                zz = floor + lev * ch
                bw = w[1] + 1.4
                H.box(K(note.get("slab", trim)), w[0], v - 0.65, zz - 0.18, bw, 1.3, 0.18)
                rk = note.get("rail", "iron")
                rail_run(H, K, (w[0] - bw / 2, v - 1.25), (w[0] + bw / 2, v - 1.25), zz, rk, note.get("rail_col", "2a2a2a"))
                for s in (-1, 1):
                    rail_run(H, K, (w[0] + s * bw / 2, v - 1.25), (w[0] + s * bw / 2, v), zz, rk, note.get("rail_col", "2a2a2a"))
    sta = note.get("stairs")
    if ver:
        a, b = vu
        d = ver["d"]
        vf = front_v + 0.3 if inset_v else (wall_v((a + b) / 2) or E) - d                       # the rail's line
        vb = wall_v((a + b) / 2) or front_v + d
        lev0 = ver.get("level", 0)
        for lev in range(lev0, st if ver.get("each") else lev0 + 1):
            z = floor + lev * ch
            H.box(K(deck), (a + b) / 2, (vf + vb) / 2, z - 0.14, b - a - 0.1, vb - vf + 0.1, 0.12)
            H.box(K(trim), (a + b) / 2, vf - 0.04, z - 0.3, b - a - 0.1, 0.05, 0.28)
            n = max(1, int(round((b - a) / ver.get("posts", 2.6))))
            us = [a + 0.12 + (b - a - 0.24) * k / n for k in range(n + 1)]
            head = eave - 0.2 if inset_v and lev == st - 1 else z + 2.45
            rc = ver.get("col", trim)
            for u in us:
                H.box(K(ver.get("post", trim)), u, vf, z, 0.11, 0.11, head - z)
                x, y = H.p(u, vf)
                if lev == lev0:
                    H.box(K(note.get("stump", trim if under == "open" else "6b6862")), u, vf, G.z(x, y) - 0.2, 0.14, 0.14, z - 0.2 - G.z(x, y) + 0.1)
                for s in (-1, 1):                                          # brackets at the post heads
                    if a + 0.1 < u + s * 0.4 < b - 0.1 and ver.get("brackets", True):
                        H.beam(K(ver.get("post", trim)), (u, vf, head - 0.55), (u + s * 0.4, vf, head - 0.12), 0.04, 0.07)
            H.box(K(ver.get("post", trim)), (a + b) / 2, vf, head - 0.12, b - a - 0.1, 0.09, 0.16)
            gap = None
            if sta and lev == 0 and a - 0.2 < sta["u"] < b + 0.2:
                gap = (sta["u"] - sta.get("w", 1.2) / 2, sta["u"] + sta.get("w", 1.2) / 2)
            for p, q in zip(us, us[1:]):
                bits = [(p, q)] if not gap or q <= gap[0] or p >= gap[1] else [(p, max(p, gap[0])), (min(q, gap[1]), q)]
                for s0, s1 in bits:
                    rail_run(H, K, (s0, vf), (s1, vf), z, ver.get("rail", "balusters"), rc)
                if ver.get("closed"):
                    win(H, K, (p + q) / 2, vf, z + 1.05, q - p - 0.25, head - z - 1.25, ver["closed"] if isinstance(ver["closed"], str) else "casement", trim)
            for u in (a + 0.12, b - 0.12):                                 # the ends, where they are open air
                if wall_v(u + (0.6 if u > (a + b) / 2 else -0.6)) is None or not inset_v:
                    rail_run(H, K, (u, vf), (u, vb), z, ver.get("rail", "balusters"), rc)
            if not note.get("no_door"):                                    # the door and a window on the wall behind
                du = sta["u"] if sta and a < sta["u"] < b else a + (b - a) * 0.3
                du = min(max(du, a + 0.8), b - 0.8)
                H.box(K(note.get("door", "4a3a2e")), du, vb - 0.03, z, 0.9, 0.06, 2.1)
                H.box(K(trim), du, vb - 0.03, z + 2.1, 1.15, 0.1, 0.1)
                for s in (-1, 1):
                    H.box(K(trim), du + s * 0.51, vb - 0.03, z, 0.1, 0.1, 2.1)
                if not note.get("windows") and b - a > 3.4:
                    wu = (du + 0.6 + b) / 2 if b - du > du - a else (a + du - 0.6) / 2
                    win(H, K, wu, vb, z + 0.9, min(1.5, abs(b - a) / 3), 1.35, note.get("win", "casement"), trim)
        if not inset_v:                                                    # its own skillion roof
            z = floor + (st - 1 if ver.get("each") else lev0) * ch
            v0, v1, t0, t1 = vb, vf - 0.35, z + 3.0, z + 2.55
            q = H.pts([(a - 0.2, v0, t0), (b + 0.2, v0, t0), (b + 0.2, v1, t1), (a - 0.2, v1, t1)])
            K(ver.get("roof", roofc)).add(q + [(x, y, zz - 0.05) for x, y, zz in q], [[0, 1, 2, 3], [7, 6, 5, 4], [3, 2, 6, 7], [0, 3, 7, 4], [1, 5, 6, 2]])
        if sta:
            stairs(H, K, sta, sta["u"], vf - 0.05, floor, zg, sta.get("col", trim), deck)
    else:
        du = sta["u"] if sta else note.get("door_u")
        if du is not None and wall_v(du) is not None:
            v = wall_v(du)
            H.box(K(note.get("door", "4a3a2e")), du, v - 0.03, floor, 0.9, 0.06, 2.1)
            H.box(K(trim), du, v - 0.03, floor + 2.1, 1.15, 0.1, 0.1)
            if sta:
                stairs(H, K, sta, du, v - 0.05, floor, zg, sta.get("col", trim), deck)
    if note.get("garage") and floor - zg > 1.9:
        u, w = note["garage"]
        v = wall_v(u) or E
        if inset_v and vu[0] < u < vu[1]:
            v = front_v + 0.35
        H.box(K(note.get("garage_col", "5a4a3c")), u, v - 0.05, zg - 0.1, w, 0.08, min(2.3, floor - zg - 0.35) + 0.1)
        H.box(K(trim), u, v - 0.06, zg + min(2.3, floor - zg - 0.35), w + 0.2, 0.1, 0.12)
        for k in range(1, 5):
            H.box(K((0.1, 0.09, 0.08)), u, v - 0.095, zg + k * 0.45, w, 0.01, 0.02)
    shopfront(H, K, note, floor, wall_v, trim, T)
    return fences_of(H, K, G, R, note, rec)


def shopfront(H, K, note, floor, wall_v, trim, T):
    """What a shed or a shop has on its front: roller doors, sign boards and an awning over the footpath."""
    def words(s, u, v, z, h):
        if s.get("text") and T is not None:
            T.append((s["text"], (*H.p(u, v), z), math.atan2(H.n[1], H.n[0]), s.get("size", h * 0.45), SF._hx(s.get("fg", "ffffff"))))
    for u, w, h, c in note.get("rollers", []):
        v = wall_v(u) or 0.5
        H.box(K(c), u, v - 0.05, floor - 0.2, w, 0.07, h + 0.2)
        H.box(K(trim), u, v - 0.07, floor + h, w + 0.25, 0.14, 0.18)
        for k in range(1, int(h / 0.3)):
            H.box(K(tuple(q * 0.7 for q in SF._hx(c))), u, v - 0.088, floor + k * 0.3, w, 0.012, 0.03)
    for s in note.get("signs", []):
        v = wall_v(s["u"]) or 0.5
        H.box(K(s.get("col", "f2f2f0")), s["u"], v - 0.1, floor + s["z"] - s["h"] / 2, s["w"], 0.1, s["h"])
        words(s, s["u"], v - 0.17, floor + s["z"], s["h"])
    a = note.get("awning")
    if a:
        (u0, u1), d, z, h = a["u"], a.get("d", 2.4), floor + a.get("z", 3.0), a.get("h", 0.5)
        m, v = (u0 + u1) / 2, wall_v((a["u"][0] + a["u"][1]) / 2) or 0.5
        H.box(K("6a6c6e"), m, v - d / 2, z + 0.05, u1 - u0 - 0.1, d - 0.1, 0.08)
        H.box(K(a.get("col", trim)), m, v - d, z, u1 - u0, 0.08, h)
        for u in (u0, u1):
            H.box(K(a.get("col", trim)), u, v - d / 2, z, 0.08, d, h)
        if a.get("posts"):
            for k in range(max(2, int((u1 - u0) / 3.5) + 1)):
                n = max(1, int((u1 - u0) / 3.5))
                H.box(K(trim), u0 + 0.1 + (u1 - u0 - 0.2) * min(k, n) / n, v - d + 0.12, floor - 0.6, 0.1, 0.1, z - floor + 0.6)
        words(a, m, v - d - 0.06, z + h / 2, h)


def fences_of(H, K, G, R, note, rec):
    done = {"fence": False}
    if note.get("fence"):
        for f in note["fence"] if isinstance(note["fence"], list) else [note["fence"]]:
            side = House({"front": f["edge"]}, rec) if "edge" in f else H  # a corner block has a fence to each street
            done["fence"] |= fence(side, K, G, R, f, note["osm"])
    if note.get("hedge"):
        hedge_note = dict(note["hedge"], kind="hedge")
        fence(H, K, G, R, hedge_note, note["osm"] + 1)
    return done


def build(G, R, col, T=None):
    import street_towers
    towers = street_towers.osms()
    K = SF.Kit()
    recs, n, fences = records(), 0, 0
    for note in notes():
        rec = recs.get(note["osm"])
        if rec is None:
            continue
        r = rec["tiers"][0]["ring"]
        cx, cy = sum(p[0] for p in r) / len(r), sum(p[1] for p in r) / len(r)
        if not (G.x0 < cx < G.x1 and G.y0 < cy < G.y1) or not G.has(cx, cy):
            continue
        if note["osm"] in towers:                                  # the building itself has a tower note: only its fence is ours
            fences += fences_of(House(note, rec), K, G, R, note, rec)["fence"]
            continue
        if "units" in note:
            for sub, srec in units(note, rec, G):
                one(K, G, R, sub, srec, T)
            fences += fences_of(House(note, rec), K, G, R, note, rec)["fence"]
        else:
            fences += one(K, G, R, note, rec, T)["fence"]
        n += 1
    objs = []
    ob = K.glass.object("street_house_glass", col, "road")
    if ob:
        ob.data.materials[0] = C.material_rgb("street_house_glass", (0.03, 0.045, 0.05), shader="glass")
        objs.append(ob.name)
    for key, (mb, rgb) in K.bufs.items():
        ob = mb.object("street_house_" + key, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_house_" + key, rgb, shader="render")
            objs.append(ob.name)
    return {"houses": n, "fences": fences, "objects": objs}
