"""Apartment towers rebuilt from drone and street photos: tools/city/towers/*.json holds one note per building.

The box traced from the LiDAR has flat walls and painted bands. A building noted here has been looked at (drone photos
for the fronts, the 2022 aerial for the roof), so the box is cut out (street_frontage.clear) and the building is built
again with real depth: balconies set into the front with slabs, balustrades, dividing walls and glass doors behind,
windows, coloured panels, an overhanging or stepped roof with its plant, and the terrace, lawn or pool on top.

A note: {"osm" (or "ring": its outline, for a building newer than the map; "ground": its AHD height), "seen": what the fronts were read from, "hidden": sides no photo shows (built like the seen ones),
"also": other traced boxes that are part of this building,
"drop": [name prefix, ...] objects an earlier builder hung on the old box,
"parts": [part, ...]}. A part is a stack of equal floors over one plan:
  "plan"    [[x, y], ...] local metres (default: the map's outline, straightened by "simp" metres, 1.0)
  "smooth"  rounds the plan's corners, that many passes (curved buildings)
  "tier"    k: the plan is the k-th outline the LiDAR traced (0 = the podium, 1 = the tower on it ...), straightened
            by "simp"
  "z"       height of the part's floor above the ground (0), "levels", "h" storey height (3.1), "h1" ground storey (h),
            "skirt" how far the walls go on below the floor (1.6, or down to the lowest
            ground round the plan on a slope)
  "wall"    hex, "slab" hex (the balcony edges and roof edge; default the wall's)
  "sides"   {"N"|"E"|"S"|"W"|"*": face or [[share, face], ...] left to right as seen from outside}. The sides are the
            local street grid's: N faces 62 deg up from local east, W faces the river
  "edges"   {"3": face, ...} one wall of the straightened plan, counted counter-clockwise from its first corner (it
            beats its side's face; number them with tools/city/towers.py)
  "roof"    {"over": overhang m, "t": thickness, "col", "para": parapet height (no overhang), "rise": m a tilted roof
            climbs towards side "hi", "lines": m between the upstands across a sheet roof, "line_col"}
  "tops"    [{"kind": "units"|"louvre"|"lift"|"pergola"|"solar", "at": [x, y], "size": [along, across, high]}],
            turned along the plan's longest wall unless "turn" (deg) is given
  "pools", "lawns": [ring, ...] laid on the roof, "pots": true (planting round the roof's edge)
A face:
  "d"       depth of balconies set in behind the front (0 = no balconies); with it "rail": "solid"|"glass"|"bars",
            "rail_col" (on glass: a dark tint), "out" (slabs stand proud, m), "bay" (m between piers behind), "fin" (m between dividing walls
            that run the full height, "fin_col"), "screen" (share of bays with a sliding screen, "screen_col")
  "win"     "punch"|"strip"|"curtain"|"slot"|"garage" (panel doors, "door_col")|"louvre" (a sliding screen of
            slats over the window, "slat_col")|"none", "bay", "w", "h", "sill" (m)
  "wall"    hex, this face's own wall colour, "panels": [hex, ...] a patchwork over it, "mural": [hex, ...],
            "wedge": hex, one tall triangle painted from its left edge
  "from"    first floor that has the face's balconies or windows (0)
  "glass"   hex, the tint of this face's panes
  "ribs", "ledge", "stripes", "dashes", "awning", "sign", and the round and pitched tops: tower_skin.py
"""
import glob
import json
import math
import os
import random

import layout as L
import common as C
import street_frontage as SF
import tower_skin

NOTES = os.path.join(L.REPO, "tools", "city", "towers")
SIDES = {"N": 62.0, "E": -28.0, "S": -118.0, "W": 152.0}
GLASS = {"glass_dark": (0.02, 0.028, 0.034), "glass_mid": (0.05, 0.075, 0.085), "glass_curtain": (0.27, 0.27, 0.25)}
RAIL_GLASS = (0.10, 0.16, 0.17)
_cache = {}
OFF_SITE = None   # render_film sets this to inside(x, y) for a site the game builds itself: notes standing there are left out


def _on_site(n):
    rings = [p["plan"] for p in n.get("parts", []) if p.get("plan")]
    if not rings and n.get("osm") in SF.footprints():
        rings = [SF.footprints()[n["osm"]]]
    return any(OFF_SITE(sum(q[0] for q in r) / len(r), sum(q[1] for q in r) / len(r)) for r in rings)


def notes():
    if "n" not in _cache:
        out = []
        for f in sorted(glob.glob(os.path.join(NOTES, "*.json"))):
            if not f.endswith(".views.json"):
                out += json.load(open(f))["towers"]
        if OFF_SITE:
            kept = [n for n in out if not _on_site(n)]
            print("street_towers: left off the game's site:", [n.get("name", n.get("osm")) for n in out if n not in kept], flush=True)
            out = kept
        _cache["n"] = out
    return _cache["n"]


def osms():
    return {n["osm"] for n in notes() if "osm" in n} | {o for n in notes() for o in n.get("also", [])}


def covers(x, y):
    """Is this spot inside a noted building? (No LiDAR 'tree' grows through its roof.)"""
    if "f" not in _cache:
        fp = SF.footprints()
        _cache["f"] = [fp[o] for o in osms() if o in fp] + [p["plan"] for n in notes() for p in n["parts"] if p.get("plan")]
    return any(C.point_in_ring(x, y, r) for r in _cache["f"])


def simplify(ring, tol):
    """The closed ring with every jog smaller than tol metres taken out."""
    def run(p):
        a, b = p[0], p[-1]
        ln = math.dist(a, b) or 1.0
        ds = [abs((b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0])) / ln for q in p[1:-1]]
        if not ds or max(ds) < tol:
            return [a, b]
        k = ds.index(max(ds)) + 1
        return run(p[:k + 1])[:-1] + run(p[k:])
    ring = [tuple(p) for p in ring]
    far = max(range(len(ring)), key=lambda k: math.dist(ring[0], ring[k]))
    return run(ring[:far + 1])[:-1] + run(ring[far:] + ring[:1])[:-1]


def rounded(ring, passes):
    for _ in range(passes):
        out = []
        for a, b in zip(ring, ring[1:] + ring[:1]):
            out += [(a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25), (a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75)]
        ring = out
    return ring


def side_of(n):
    t = math.degrees(math.atan2(n[1], n[0]))
    return min(SIDES, key=lambda k: abs((t - SIDES[k] + 180) % 360 - 180))


class Kit:
    """Mesh buffers by colour; glass in three depths of tint so a front never reads as one flat sheet."""

    def __init__(self):
        self.bufs = {}

    def __call__(self, col, shader="render"):
        rgb = SF._hx(col) if isinstance(col, str) else col
        key = "%s_%02x%02x%02x" % ((shader,) + tuple(int(255 * c ** (1 / 2.2)) for c in rgb))
        return self.bufs.setdefault(key, (C.MeshBuf(), rgb, shader))[0]

    def pane(self, rnd, tint=None):
        r = rnd.random()
        if tint:                                                   # one colour of glass, a little lighter or darker by the pane
            k = 0.72 if r < 0.35 else 1.0 if r < 0.8 else 1.35
            return self(tuple(min(1.0, c * k) for c in SF._hx(tint)), "glass")
        return self(GLASS["glass_dark" if r < 0.5 else "glass_mid" if r < 0.82 else "glass_curtain"], "glass")


class Seg:
    """One stretch of a front: a on the left, b on the right as seen from outside, n outwards."""

    def __init__(self, a, b, n, face):
        self.a, self.b, self.n, self.face = a, b, n, face
        self.len = math.dist(a, b)
        self.u = ((b[0] - a[0]) / self.len, (b[1] - a[1]) / self.len)
        self.h = math.atan2(self.u[1], self.u[0])
        self.d = float(face.get("d", 0))

    def p(self, u, out=0.0):
        return (self.a[0] + self.u[0] * u + self.n[0] * out, self.a[1] + self.u[1] * u + self.n[1] * out)

    def box(self, buf, u, out, z, w, d, hgt):
        x, y = self.p(u, out)
        buf.box(x, y, z, w, d, hgt, self.h)


def segments(ring, sides, edges):
    """The plan's walls cut where the face changes. Walked counter-clockwise, a wall runs left to right seen from outside."""
    out = []
    for i, (a, b) in enumerate(zip(ring, ring[1:] + ring[:1])):
        ln = math.dist(a, b)
        if ln < 0.02:
            continue
        n = ((b[1] - a[1]) / ln, -(b[0] - a[0]) / ln)
        f = edges.get(str(i), sides.get(side_of(n), sides.get("*", {})))
        if isinstance(f, dict):
            f = [[1.0, f]]
        elif ln < 7.0:                                             # a short return wears one face, not the whole front's rhythm
            f = [max(f, key=lambda q: q[0])]
        before, after = ring[i - 1], ring[(i + 2) % len(ring)]
        jog = all(abs((q[0] - p[0]) * (b[0] - a[0]) + (q[1] - p[1]) * (b[1] - a[1])) < 0.7 * math.dist(p, q) * ln for p, q in ((before, a), (b, after)))
        if jog and ln < 2.6 * f[0][1].get("d", 0):                 # no room for a balcony in a jog of the wall
            f = [[1.0, {"win": "none", "wall": f[0][1]["wall"]} if f[0][1].get("wall") else {"win": "none"}]]
        tot, u = sum(s for s, _ in f), 0.0
        for s, face in f:
            e = u + s / tot
            out.append(Seg((a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u), (a[0] + (b[0] - a[0]) * e, a[1] + (b[1] - a[1]) * e), n, face))
            u = e
    return out


def offset(segs, key):
    """Corner points (left, right) of every segment's line moved out by key(seg); a turn re-meets, a step gets a return."""
    n = len(segs)
    pts = [[None, None] for _ in segs]
    for i in range(n):
        s, t = segs[i], segs[(i + 1) % n]
        den = s.u[0] * t.u[1] - s.u[1] * t.u[0]
        ds, dt = key(s), key(t)
        p, q = s.p(0, ds), t.p(0, dt)
        k = None
        if abs(den) > 0.08:
            k = ((q[0] - p[0]) * t.u[1] - (q[1] - p[1]) * t.u[0]) / den
            if abs(k - s.len) > 6 * max(abs(ds), abs(dt), 0.01):
                k = None
        if k is None and abs(ds - dt) < 0.01 and math.dist(s.p(s.len, ds), q) < 0.4:      # a curve's next facet
            m = s.p(s.len, ds)
            pts[i][1] = pts[(i + 1) % n][0] = ((m[0] + q[0]) / 2, (m[1] + q[1]) / 2)
        elif k is None:                                            # (nearly) one line: each keeps its own depth
            pts[i][1], pts[(i + 1) % n][0] = s.p(s.len, ds), t.p(0, dt)
        else:
            m = (p[0] + s.u[0] * k, p[1] + s.u[1] * k)
            pts[i][1] = pts[(i + 1) % n][0] = m
    return pts


def ring_of(pts):
    out = []
    for a, b in pts:
        for p in (a, b):
            if not out or math.dist(out[-1], p) > 0.02:
                out.append(p)
    if len(out) > 1 and math.dist(out[0], out[-1]) < 0.02:
        out.pop()
    return untangle(out)


def untangle(ring):
    """A ring that crosses itself (a jog shorter than the balcony is deep) loses the small loop: a cap over it would be black."""
    for _ in range(40):
        n, hit = len(ring), None
        for i in range(n):
            a, b = ring[i], ring[(i + 1) % n]
            for j in range(i + 2, n):
                if (j + 1) % n == i:
                    continue
                c, d = ring[j], ring[(j + 1) % n]
                den = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0])
                if abs(den) < 1e-9:
                    continue
                t = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / den
                w = ((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / den
                if 1e-6 < t < 1 - 1e-6 and 1e-6 < w < 1 - 1e-6:
                    hit = (i, j, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
                    break
            if hit:
                break
        if not hit:
            return ring
        i, j, x = hit
        ring = max(([x] + ring[i + 1:j + 1], ring[:i + 1] + [x] + ring[j + 1:]), key=lambda r: abs(C.signed_area(r)))
    return ring


def quad_prism(buf, q, z0, z1):
    if math.dist(q[0], q[1]) > 0.02 and abs(C.signed_area(q)) > 0.01:
        buf.prism(q, z0, z1)


def strip(buf, a, b, z, t, h, n):
    """A thin upright band from a to b, its outer face on the line."""
    ln = math.dist(a, b)
    if ln > 0.05:
        cx, cy = (a[0] + b[0]) / 2 - n[0] * t / 2, (a[1] + b[1]) / 2 - n[1] * t / 2
        buf.box(cx, cy, z, ln, t, h, math.atan2(b[1] - a[1], b[0] - a[0]))


def balconies(K, s, wl, wr, ol, orr, zf, h, f, lev, last, rnd, wallc, slabc, ends):
    """One floor of a balcony front: slab, balustrade, glass doors between piers, screens and dividing walls."""
    quad_prism(K(slabc), [ol, orr, wr, wl], zf - 0.24, zf)
    railc = f.get("rail_col", slabc)
    kind = f.get("rail", "solid")

    def rail(a, b, n):
        if kind == "solid":
            strip(K(railc), a, b, zf - 0.24, 0.14, 1.24, n)
        elif kind == "glass":
            strip(K(f["rail_col"]) if "rail_col" in f else K(RAIL_GLASS, "glass"), a, b, zf, 0.03, 0.98, n)
            strip(K("9a9c9c"), a, b, zf + 0.98, 0.06, 0.05, n)
        else:
            strip(K(railc), a, b, zf + 0.95, 0.06, 0.06, n)
            ln = math.dist(a, b)
            for k in range(1, max(2, int(ln / 0.45))):
                t = k / max(2, int(ln / 0.45))
                K(railc).box(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, zf, 0.05, 0.05, 0.95, s.h)
    rail(ol, orr, s.n)
    if ends[0]:                                                    # the open ends of the balcony
        rail(wl, ol, (-s.u[0], -s.u[1]))
    if ends[1]:
        rail(orr, wr, s.u)
    ln = math.dist(wl, wr)
    if ln < 0.6:
        return
    ux, uy = (wr[0] - wl[0]) / ln, (wr[1] - wl[1]) / ln
    hd = math.atan2(uy, ux)
    bays = max(1, round(ln / f.get("bay", 3.6)))
    bw = ln / bays
    fin = max(1, round(f["fin"] / bw)) if f.get("fin") else 0
    clear = h - 0.24
    dep = s.d + f.get("out", 0.0)
    for k in range(bays):
        c = (k + 0.5) * bw
        x, y = wl[0] + ux * c, wl[1] + uy * c
        if bw > 1.2:
            pw = bw * f.get("open", 0.8)
            solid = rnd.random() < f.get("solid", 0.12)             # a bedroom's wall and window rather than doors
            gw, gz, gh = (pw * 0.5, 0.9, 1.3) if solid else (pw, 0.03, min(2.45, clear - 0.15))
            nm = max(1, round(gw / 1.1))
            for m in range(nm):
                o = -gw / 2 + (m + 0.5) * gw / nm
                K.pane(rnd, f.get("glass")).box(x + ux * o + s.n[0] * 0.02, y + uy * o + s.n[1] * 0.02, zf + gz, gw / nm - 0.06, 0.05, gh, hd)
            if rnd.random() < f.get("screen", 0.0):
                o = rnd.choice((-1, 1)) * bw * 0.22
                K(f.get("screen_col", "8a8478")).box(x + ux * o + s.n[0] * (dep - 0.25), y + uy * o + s.n[1] * (dep - 0.25), zf, bw * 0.36, 0.05, clear, hd)
            elif rnd.random() < 0.35:                               # what people keep out there
                o = rnd.uniform(-0.3, 0.3) * bw
                g = rnd.random() < 0.45
                at, r = (x + ux * o + s.n[0] * dep * 0.55, y + uy * o + s.n[1] * dep * 0.55), 0.45 if g else 0.62
                if all(C.point_in_ring(at[0] + p * r, at[1] + q * r, [ol, orr, wr, wl]) for p, q in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    # (on a wedge-shaped balcony at a rounded corner there is no room: it would hang in the air)
                    K("3d5a2c" if g else rnd.choice(("6b5a48", "2f3133", "b9b3a6"))).box(
                        at[0], at[1], zf, 0.6 if g else 1.1, 0.6, 1.25 if g else 0.72, hd)
        if fin and k % fin == 0 and k:
            u = k * bw
            K(f.get("fin_col", slabc)).box(wl[0] + ux * u + s.n[0] * (dep / 2 + 0.04), wl[1] + uy * u + s.n[1] * (dep / 2 + 0.04), zf - 0.24, 0.22, dep + 0.08, h, hd)


def windows(K, s, zf, h, f, lev, rnd, wallc, out=0.0):
    kind = f.get("win", "punch")
    ln = s.len
    if kind == "none" or ln < (0.5 if kind == "curtain" and f.get("glass") else 1.4):
        return
    if kind == "slot":
        s.box(K.pane(rnd, f.get("glass")), ln / 2, out, zf, min(f.get("w", 1.2), ln - 0.4), 0.08, h)
        s.box(K(f.get("bar", "3a3c3e")), ln / 2, out + 0.03, zf - 0.1, min(f.get("w", 1.2), ln - 0.4), 0.08, 0.5)
        return
    if kind in ("garage", "louvre"):
        n = max(1, round(ln / f.get("bay", 5.8)))
        bay = ln / n
        w = min(f.get("w", 4.8 if kind == "garage" else 3.4), bay - 0.4)
        zz, hh = (zf + 0.02, min(f.get("h", 2.3), h - 0.4)) if kind == "garage" else (zf + f.get("sill", 0.35), min(f.get("h", 2.4), h - 0.5))
        for k in range(n):
            u = (k + 0.5) * bay
            if kind == "garage":
                s.box(K(f.get("door_col", "5d5a54")), u, out, zz, w, 0.08, hh)
                for q in range(1, 5):
                    s.box(K("3a3835"), u, out + 0.02, zz + hh * q / 5, w, 0.06, 0.025)
                continue
            shut = rnd.choice((0.45, 0.6, 1.0))                     # how much of the opening its screen covers today
            s.box(K("2a2b2c"), u, out - 0.01, zz - 0.06, w + 0.12, 0.06, hh + 0.12)
            s.box(K.pane(rnd), u, out, zz, w - 0.06, 0.08, hh)
            o = u + rnd.choice((-1, 1)) * w * (1 - shut) / 2
            for q in range(int(hh / 0.15)):
                s.box(K(f.get("slat_col", "8b8a87")), o, out + 0.09, zz + q * 0.15, w * shut, 0.05, 0.09)
        return
    wh, sill = f.get("h", 1.45), f.get("sill", 0.85)
    if kind == "curtain":
        wh, sill = f.get("h", h - 0.75), f.get("sill", 0.0)
    if kind in ("strip", "curtain"):
        m = f.get("margin", 0.5 if kind == "strip" else 0.05)
        w = ln - 2 * m
        if w < (0.4 if f.get("glass") else 1):
            return
        n = max(1, round(w / f.get("bay", 1.5)))
        for k in range(n):
            s.box(K.pane(rnd, f.get("glass")), m + (k + 0.5) * w / n, out, zf + sill, w / n - 0.07, 0.08, wh)
        s.box(K(f.get("frame", "2e3032")), ln / 2, out - 0.01, zf + sill - 0.04, w + 0.08, 0.06, wh + 0.08)
        if f.get("hood"):
            s.box(K(f["hood"]), ln / 2, out + 0.25, zf + sill + wh + 0.04, w + 0.2, 0.5, 0.08)
        return
    n = max(1, round(ln / f.get("bay", 3.4)))
    for k in range(n):
        u = (k + 0.5) * ln / n
        w = min(f.get("w", 1.5), ln / n - 0.3)
        if w < 0.4:
            continue
        s.box(K(f.get("frame", "3a3c3e")), u, out - 0.01, zf + sill - 0.05, w + 0.1, 0.06, wh + 0.1)
        for q in ((-0.25, 0.25) if w > 0.9 else (0.0,)):
            s.box(K.pane(rnd, f.get("glass")), u + q * w, out, zf + sill, (w / 2 if w > 0.9 else w) - 0.04, 0.08, wh)
        if f.get("hood"):
            s.box(K(f["hood"]), u, out + 0.2, zf + sill + wh + 0.05, w + 0.3, 0.45, 0.07)


def dress(K, s, z0, z1, h, f, rnd):
    """Coloured panels or a mural over a plain wall."""
    if f.get("panels"):
        lv = max(1, round((z1 - z0) / h))
        for lev in range(lv):
            u = 0.0
            while u < s.len - 0.5:
                w = min(rnd.choice((1.6, 2.4, 3.2, 4.8)), s.len - u)
                if rnd.random() < f.get("share", 0.4):
                    s.box(K(rnd.choice(f["panels"])), u + w / 2, 0.0, z0 + lev * h + 0.02, w - 0.03, 0.05, h - 0.04)
                u += w
    if f.get("wedge"):
        q = ((0.0, 0.27), (s.len, 0.5), (0.0, 0.76))
        K(f["wedge"]).add([(*s.p(u, 0.06), z0 + (z1 - z0) * v) for u, v in q], [[0, 1, 2]])
    if f.get("mural"):
        c = 1.55
        nu, nz = max(1, round(s.len / c)), max(1, round((z1 - z0) / c))
        cu, cz = s.len / nu, (z1 - z0) / nz
        for i in range(nu):
            for j in range(nz):
                u, z = i * cu, z0 + j * cz
                q = [(u, z), (u + cu, z), (u + cu, z + cz), (u, z + cz)]
                k = rnd.randrange(2)
                for tri in ((q[k], q[k + 1], q[(k + 3) % 4]), (q[k + 1], q[k + 2], q[(k + 3) % 4])):
                    K(rnd.choice(f["mural"])).add([(*s.p(uu, 0.03), zz) for uu, zz in tri], [[0, 1, 2]])


def tilted(buf, ring, z, t, hi, rise):
    """A flat sheet over the ring that climbs `rise` metres towards side hi, t thick; returns the height function."""
    a = math.radians(SIDES[hi])
    n = (math.cos(a), math.sin(a))
    ds = [p[0] * n[0] + p[1] * n[1] for p in ring]
    lo, span = min(ds), (max(ds) - min(ds)) or 1.0
    if C.signed_area(ring) < 0:
        ring = ring[::-1]

    def top(p):
        return z + rise * (p[0] * n[0] + p[1] * n[1] - lo) / span
    m = len(ring)
    v = [(x, y, top((x, y)) if t else z) for x, y in ring] + [(x, y, top((x, y)) + t) for x, y in ring]
    buf.add(v, [list(range(m - 1, -1, -1)), list(range(m, 2 * m))] + [[i, (i + 1) % m, m + (i + 1) % m, m + i] for i in range(m)])
    return top


def long_wall(ring):
    i = max(range(len(ring)), key=lambda k: math.dist(ring[k], ring[(k + 1) % len(ring)]))
    a, b = ring[i], ring[(i + 1) % len(ring)]
    return math.atan2(b[1] - a[1], b[0] - a[0])


def ribs(K, r, ring, top):
    """Upstands across a sheet roof, every r["lines"] metres along the plan's longest wall."""
    if not r.get("lines"):
        return
    a = long_wall(ring)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    us, vs = [p[0] * u[0] + p[1] * u[1] for p in ring], [p[0] * v[0] + p[1] * v[1] for p in ring]
    k = min(us) + r["lines"]
    while k < max(us) - 1:
        run, w = [], min(vs)
        while w <= max(vs) + 0.5:
            p = (u[0] * k + v[0] * w, u[1] * k + v[1] * w)
            if C.point_in_ring(p[0], p[1], ring):
                run.append(p)
            elif run:
                if len(run) > 3:
                    K(r.get("line_col", "c9cacb")).beam((*run[0], top(run[0]) + 0.1), (*run[-1], top(run[-1]) + 0.1), 0.3, 0.3)
                run = []
            w += 0.5
        k += r["lines"]


def roof(K, part, segs, ring, z, slabc, rnd):
    r = part.get("roof", {})
    col, t = r.get("col", "d9d9d6"), r.get("t", 0.3)
    if part.get("bare"):                                           # another part stands on this one
        return z
    if r.get("para"):
        K(r.get("floor", col)).prism(ring, z - 0.05, z + 0.12)
        pts = offset(segs, lambda s: 0.02)
        for s, (a, b) in zip(segs, pts):
            strip(K(r.get("para_col", slabc)), a, b, z - 0.3, 0.2, r["para"] + 0.3, s.n)
        return z + 0.12
    over = r.get("over", 0.6)
    eave = ring_of(offset(segs, lambda s: over))
    if r.get("rise"):
        top = tilted(K(col), eave, z, t, r.get("hi", "W"), r["rise"])
        body = ring if C.signed_area(ring) > 0 else ring[::-1]     # the wall closed up to the sheet
        m = len(body)
        K(part.get("gable", part["wall"])).add([(x, y, z - 0.05) for x, y in body] + [(x, y, top((x, y))) for x, y in body],
                                               [[i, (i + 1) % m, m + (i + 1) % m, m + i] for i in range(m)])
        ribs(K, r, eave, lambda p: top(p) + t)
        return z + t + r["rise"] / 2
    K(r.get("edge", slabc)).prism(eave, z, z + t)
    K(col).prism(ring_of(offset(segs, lambda s: over - 0.12)), z + t - 0.02, z + t + 0.03)
    ribs(K, r, ring, lambda p: z + t)
    return z + t + 0.03


def tops(K, part, ring, z, rnd):
    long = long_wall(ring)
    for t in part.get("tops", []):
        hd = math.radians(t["turn"]) if "turn" in t else long
        c, s = math.cos(hd), math.sin(hd)
        if "at" in t:
            x0, y0 = t["at"]
        else:
            x0, y0 = centre(ring)
        w, d, h = t["size"]
        kind = t["kind"]
        if tower_skin.cap(K, t, x0, y0, z, hd):
            continue

        def box(col, u, v, zz, bw, bd, bh, shader="render"):
            K(col, shader).box(x0 + u * c - v * s, y0 + u * s + v * c, zz, bw, bd, bh, hd)
        if kind == "lift":
            box(t.get("col", "cfcfcb"), 0, 0, z - 0.1, w, d, h + 0.1)
        elif kind in ("units", "louvre"):                          # a screened yard of condensers
            for u, v, bw, bd in ((0, -d / 2, w, 0.1), (0, d / 2, w, 0.1), (-w / 2, 0, 0.1, d), (w / 2, 0, 0.1, d)):
                box(t.get("col", "a9abab"), u, v, z - 0.05, bw, bd, h)
            nu, nv = max(1, int(w / 1.9)), max(1, int(d / 1.7))
            for p in range(nu):
                for q in range(nv):
                    if rnd.random() < 0.82:
                        u, v = -w / 2 + (p + 0.5) * w / nu, -d / 2 + (q + 0.5) * d / nv
                        box("d3d4d2", u, v, z, 1.1, 0.8, h * 0.72)
                        box("4a4c4e", u, v, z + h * 0.72, 0.8, 0.6, 0.04)
        elif kind == "pergola":
            for u in (-w / 2, w / 2):
                for v in (-d / 2, d / 2):
                    box(t.get("col", "e4e2dc"), u, v, z, 0.16, 0.16, h)
            for v in (-d / 2, d / 2):
                box(t.get("col", "e4e2dc"), 0, v, z + h, w, 0.14, 0.2)
            for k in range(int(w / 0.6) + 1):
                box(t.get("col", "e4e2dc"), -w / 2 + k * 0.6, 0, z + h + 0.2, 0.08, d, 0.14)
        elif kind == "solar":
            nu, nv = max(1, int(w / 1.05)), max(1, int(d / 1.8))
            for p in range(nu):
                for q in range(nv):
                    box((0.012, 0.02, 0.05), -w / 2 + (p + 0.5) * w / nu, -d / 2 + (q + 0.5) * d / nv, z + 0.08, w / nu - 0.05, d / nv - 0.07, 0.06, "glass")


def centre(ring):
    a = C.signed_area(ring) or 1.0
    x = sum((p[0] + q[0]) * (p[0] * q[1] - q[0] * p[1]) for p, q in zip(ring, ring[1:] + ring[:1])) / (6 * a)
    y = sum((p[1] + q[1]) * (p[0] * q[1] - q[0] * p[1]) for p, q in zip(ring, ring[1:] + ring[:1])) / (6 * a)
    return x, y


def planting(K, segs, z, rnd):
    import street_trees
    for s in segs:
        k = 0.9
        while k < s.len - 0.6:
            if rnd.random() < 0.5:
                r = rnd.uniform(0.45, 1.0)
                x, y = s.p(k, -0.9)
                street_trees._puff(K(rnd.choice(("3f5c2c", "4d6b34", "5b7340"))), (x, y, z + r * 0.6), r, 0.9, rnd)
            k += rnd.uniform(1.2, 2.6)


def plan_of(part, tiers):
    """The part's plan, counter-clockwise: its own, or the LiDAR outline it names, straightened."""
    ring = [tuple(p) for p in part["plan"]] if part.get("plan") else simplify(tiers[min(part.get("tier", 0), len(tiers) - 1)], part.get("simp", 1.0))
    return ring if C.signed_area(ring) > 0 else ring[::-1]


def one(K, G, note, tiers, texts=None):
    rnd = random.Random(note.get("osm") or note["name"])
    ring0 = tiers[0]
    texts = [] if texts is None else texts
    zg = note["ground"] if "ground" in note else sorted(G.z(x, y) for x, y in ring0)[len(ring0) // 2]
    for part in note["parts"]:
        ring = plan_of(part, tiers)
        if part.get("shrink"):
            ring = SF.inset(ring, part["shrink"])
        if part.get("smooth"):
            ring = rounded(ring, part["smooth"])
        wallc, h = part["wall"], part.get("h", 3.1)
        slabc = part.get("slab", wallc)
        z0 = zg + part.get("z", 0.0)
        floors = [z0 + (part.get("h1", h) + (k - 1) * h if k else 0.0) for k in range(part["levels"] + 1)]
        segs = segments(ring, part.get("sides", {}), part.get("edges", {}))
        walls = offset(segs, lambda s: -s.d)
        outer = offset(segs, lambda s: s.face.get("out", 0.0) if s.d else 0.0)
        body = ring_of(walls)
        fall = 0.0 if part.get("z") else 1.6                                   # the walls go down to the lowest ground round the plan
        if fall and G is not None:
            fall = min(8.0, max(fall, z0 + 0.4 - min(G.z(x, y) for x, y in ring)))
        K(wallc).prism(body, z0 - part.get("skirt", fall), floors[-1])
        n = len(segs)
        for i, s in enumerate(segs):
            f = s.face
            (wl, wr), (ol, orr) = walls[i], outer[i]
            if f.get("wall") and f["wall"] != wallc and math.dist(wl, wr) > 0.3:
                strip(K(f["wall"]), (wl[0] + s.n[0] * 0.03, wl[1] + s.n[1] * 0.03), (wr[0] + s.n[0] * 0.03, wr[1] + s.n[1] * 0.03), floors[0], 0.05, floors[-1] - floors[0], s.n)
            if not s.d:
                dress(K, s, floors[f.get("from", 0)], floors[-1], h, f, rnd)
            for lev in range(f.get("from", 0), part["levels"]):
                fh = floors[lev + 1] - floors[lev]
                if s.d:
                    ends = (abs(segs[i - 1].d - s.d) > 0.3, abs(segs[(i + 1) % n].d - s.d) > 0.3)
                    if lev == 0 and not part.get("z"):
                        ends = (False, False)
                    balconies(K, s, wl, wr, ol, orr, floors[lev], fh, f, lev, lev == part["levels"] - 1, rnd, wallc, f.get("slab", slabc), ends)
                else:
                    windows(K, s, floors[lev], fh, f, lev, rnd, f.get("wall", wallc), 0.04 if f.get("wall") else 0.0)
            if any(k in f for k in ("ribs", "ledge", "stripes", "dashes", "awning", "sign")):
                g = f if s.len >= max(q.len for q in segs if q.face is f) - 0.01 else {**f, "sign": None}      # a name goes up once, on the longest wall
                tower_skin.front(K, s, floors, g, lambda d, i=i: offset(segs, lambda q: d if q.face is f or not q.d else 0.0)[i], texts)
            if s.d:                                                 # full-height blades at the ends of a balcony run
                for q, (w, o, nb) in enumerate(((wl, ol, segs[i - 1]), (wr, orr, segs[(i + 1) % n]))):
                    if f.get("blade") and abs(nb.d - s.d) > 0.3:
                        ln = math.dist(w, o)
                        K(f["blade"]).box((w[0] + o[0]) / 2, (w[1] + o[1]) / 2, floors[0], ln + 0.1, 0.25, floors[-1] - floors[0], math.atan2(o[1] - w[1], o[0] - w[0]))
        full = ring_of(offset(segs, lambda s: 0.0))
        z = roof(K, part, segs, full, floors[-1], slabc, rnd)
        tops(K, part, full, z, rnd)
        for q in part.get("lawns", []):
            K("5d7a35").prism([tuple(p) for p in q], z - 0.05, z + 0.12)
        for q in part.get("pools", []):
            K("d6d4cc").prism(SF.inset([tuple(p) for p in q], -0.5), z - 0.05, z + 0.14)
            K((0.05, 0.42, 0.50), "glass").prism([tuple(p) for p in q], z, z + 0.16)
        if part.get("pots"):
            planting(K, segs, z, rnd)


def build(G, col):
    """The noted towers on this street set's ground; G None: the ones no set had ground for, on the map's ground height."""
    import bpy
    K = Kit()
    fp = SF.footprints(tiers=True)
    texts = []
    done = _cache.setdefault("built", set())
    if not any(ob.name.startswith("street_tower_") for ob in bpy.data.objects):
        done.clear()                                                # a new scene
    base = SF.footprints(key="base_ahd") if G is None else {}
    tiles = {ob.name.partition("@")[2].split(".")[0] for ob in bpy.data.objects} if G is None else set()
    n = 0
    for note in notes():
        key = note.get("osm") or note["name"]
        tiers = fp.get(note["osm"]) if "osm" in note else [note["ring"]]
        if tiers is None or key in done:
            continue
        tiers = [[tuple(p) for p in r] for r in tiers]
        ring = tiers[0]
        cx, cy = sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring)
        if G is None:
            if "%d_%d" % ((cx + L.ORIGIN_MGA56[0]) // 1000, (cy + L.ORIGIN_MGA56[1]) // 1000) not in tiles:
                continue
            one(K, None, note if "ground" in note else {"ground": base[note["osm"]], **note}, tiers, texts)
        elif not (G.x0 < cx < G.x1 and G.y0 < cy < G.y1) or not G.has(cx, cy):
            continue
        else:
            one(K, G, note, tiers, texts)
        for ob in [q for q in bpy.data.objects if q.name.startswith(tuple(note.get("drop", ())) or ("\0",))]:
            bpy.data.objects.remove(ob)                             # what an earlier builder hung on the old box
        done.add(key)
        n += 1
    if os.environ.get("STREET_NO_TEXT") != "1":
        tower_skin.write(col, texts)
    objs = []
    for key, (mb, rgb, shader) in K.bufs.items():
        ob = mb.object("street_tower_" + key, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_tower_" + key, rgb, shader=shader)
            objs.append(ob.name)
    return {"towers": n, "faces": sum(len(b[0].f) for b in K.bufs.values()), "objects": objs}
