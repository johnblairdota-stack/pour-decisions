"""What a city-centre tower wears over its glass: vertical ribs, floor ledges, stripes, dashes, street canopies,
lit names and shaped roof caps. street_towers.one() calls this for a note's extra keys (tools/city/towers/*.json).

On a face:
  "ribs"    {"bay", "w", "d", "col", "from", "to"}: upright fins or piers the full height of the part, `bay` metres
            apart, standing `d` out from the glass ("from"/"to": floors)
  "ledge"   {"d", "t", "col", "every", "from", "to"}: a band at every floor (or every n-th), `t` high
  "stripes" {"col", "d", "t", "poly": [[u, v], ...]}: that band only where a shape drawn on the front (0..1 across and
            up) covers it, so white slab edges can run a diagonal
  "dashes"  {"bay", "w", "d", "col", "run", "gap"}: upright strips `run` floors long with `gap` floors between them,
            each column starting a floor later than its neighbour
  "awning"  {"z", "d", "t", "col"}: a canopy over the footpath
  "sign"    {"text", "size", "z", "col", "u", "d"}: letters on the wall, z above the part's floor
Tops (street_towers "tops"): "dome" (half an ellipsoid), "drum" (a round plant room), "hip" (four slopes to a ridge),
"gable" (two slopes, the ridge along the first size; "wall": the colour of its two end walls),
"crown" (the note's own "plan" carried up to two planes either side of a "ridge" [[x, y], [x, y]], dropping "fall" m a metre;
edges under "chamfer" m long take "glass", the rest "wall"),
"mast" (a slim pole), "blade" (an upright slab, e.g. a sail over the roof; "slope": m its far end is lower).
"""
import math

import common as C
import street_frontage as SF

TOPS = ("dome", "drum", "hip", "gable", "mast", "blade", "crown")


def _span(d, floors):
    a, b = d.get("from", 0), d.get("to", len(floors) - 1)
    return max(a, 0), min(b, len(floors) - 1)


def _ribs(K, s, floors, r):
    lo, hi = _span(r, floors)
    if hi <= lo or s.len < 0.5:
        return
    n = max(1, round(s.len / r.get("bay", 1.5)))
    d = r.get("d", 0.3)
    for k in range(n + (1 if s.len > 3 else 0)):
        u = k * s.len / n if s.len > 3 else (k + 0.5) * s.len / n
        s.box(K(r["col"]), u, d / 2, floors[lo], r.get("w", 0.15), d, floors[hi] - floors[lo])


def _ledge(K, s, floors, r, lines):
    lo, hi = _span(r, floors)
    d, t = r.get("d", 0.25), r.get("t", 0.4)
    a, b = lines(d)
    for lev in range(lo, hi + 1):
        if (lev - lo) % r.get("every", 1):
            continue
        q = [s.p(0), s.p(s.len), b, a]
        if abs(C.signed_area(q)) > 0.01:
            q = q if C.signed_area(q) > 0 else q[::-1]
            K(r["col"]).prism(q, floors[lev] - t * 0.6, floors[lev] + t * 0.4)


def _inside_runs(poly, v):
    """Where a level line at height v runs inside the shape: [(u0, u1), ...]."""
    xs = []
    for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
        if (ay > v) != (by > v):
            xs.append(ax + (bx - ax) * (v - ay) / (by - ay))
    xs.sort()
    return list(zip(xs[::2], xs[1::2]))


def _stripes(K, s, floors, r):
    d, t, hgt = r.get("d", 0.5), r.get("t", 0.5), floors[-1] - floors[0]
    for z in floors[1:]:
        for a, b in _inside_runs(r["poly"], (z - floors[0]) / hgt - 1e-4):
            a, b = max(a, 0.0) * s.len, min(b, 1.0) * s.len
            if b - a > 0.4:
                s.box(K(r["col"]), (a + b) / 2, d / 2, z - t * 0.6, b - a, d, t)


def _dashes(K, s, floors, r):
    n = max(1, round(s.len / r.get("bay", 1.4)))
    run, gap, d = r.get("run", 2), r.get("gap", 1), r.get("d", 0.3)
    lo, hi = _span(r, floors)
    for k in range(n):
        lev = lo - (k * r.get("step", 1)) % (run + gap)
        while lev < hi:
            a, b = max(lev, lo), min(lev + run, hi)
            if b > a:
                s.box(K(r["col"]), (k + 0.5) * s.len / n, d / 2, floors[a], r.get("w", 0.18), d, floors[b] - floors[a])
            lev += run + gap


def front(K, s, floors, f, lines, texts):
    """The extra keys of one stretch of front. lines(d): its left and right corners when moved out by d."""
    if f.get("ribs"):
        for r in f["ribs"] if isinstance(f["ribs"], list) else [f["ribs"]]:
            _ribs(K, s, floors, r)
    if f.get("ledge"):
        for r in f["ledge"] if isinstance(f["ledge"], list) else [f["ledge"]]:
            _ledge(K, s, floors, r, lines)
    if f.get("stripes"):
        for r in f["stripes"] if isinstance(f["stripes"], list) else [f["stripes"]]:
            _stripes(K, s, floors, r)
    if f.get("dashes"):
        _dashes(K, s, floors, f["dashes"])
    a = f.get("awning")
    if a and s.len > 1.5:
        d = a.get("d", 2.6)
        s.box(K(a.get("col", "4a4d50")), s.len / 2, d / 2, floors[0] + a.get("z", 3.4), s.len, d, a.get("t", 0.35))
    g = f.get("sign")
    if g and s.len > 2.0:
        x, y = s.p(s.len * g.get("u", 0.5), g.get("d", 0.35))
        texts.append((g["text"], (x, y, floors[0] + g["z"]), s.h, g.get("size", 2.0), SF._hx(g.get("col", "ffffff"))))


def write(col, texts):
    """The names as text objects, upright on their walls."""
    for k, (words, loc, a, size, rgb) in enumerate(texts):
        C.text_obj(col, "street_tower_sign.%03d" % k, words, loc, (math.pi / 2, 0.0, a), size, rgb)


def _ellipse(x0, y0, hd, a, b, n=28):
    c, s = math.cos(hd), math.sin(hd)
    out = []
    for k in range(n):
        t = 2 * math.pi * k / n
        u, v = a * math.cos(t), b * math.sin(t)
        out.append((x0 + u * c - v * s, y0 + u * s + v * c))
    return out


def crown(K, t, z):
    """The plan carried up to two roof planes that fall either side of a straight ridge (Central Plaza One)."""
    (ax, ay), (bx, by) = t["ridge"]
    n = math.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / n, (by - ay) / n
    h, fall = t["size"][2], t.get("fall", 1.0)

    def off(p):
        return ux * (p[1] - ay) - uy * (p[0] - ax)

    def up(p):
        return (p[0], p[1], z + h - fall * abs(off(p)))
    plan = [tuple(p) for p in t["plan"]]
    if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(plan, plan[1:] + plan[:1])) < 0:
        plan.reverse()
    sides, wall = {1: [], -1: []}, t.get("wall", "e6e8e8")
    for a, b in zip(plan, plan[1:] + plan[:1]):
        da, db = off(a), off(b)
        run = [a, b]
        if da * db < 0:
            k = da / (da - db)
            run = [a, (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k), b]
        glazed = t.get("glass") and math.dist(a, b) < t.get("chamfer", 0.0)
        for p, q in zip(run, run[1:]):
            K(t["glass"] if glazed else wall).add([(*p, z - 0.1), (*q, z - 0.1), up(q), up(p)], [[0, 1, 2, 3]])
            side = sides[1 if off(p) + off(q) > 0 else -1]
            side += [r for r in (p, q) if r not in side]
    for ring in sides.values():
        if len(ring) > 2:
            K(t.get("col", "c9cac8")).add([up(p) for p in ring], [list(range(len(ring)))])


def cap(K, t, x0, y0, z, hd):
    """One shaped roof cap; returns False for a kind this file does not know."""
    kind = t["kind"]
    if kind not in TOPS:
        return False
    w, d, h = t["size"]
    z += t.get("up", 0.0)
    if kind == "crown":
        crown(K, t, z)
        return True
    c, s = math.cos(hd), math.sin(hd)

    def at(u, v):
        return x0 + u * c - v * s, y0 + u * s + v * c
    buf = K(t.get("col", "c9cac8"))
    if kind == "mast":
        buf.prism(_ellipse(x0, y0, hd, w / 2, d / 2, 8), z - 0.1, z + h)
    elif kind == "drum":
        buf.prism(_ellipse(x0, y0, hd, w / 2, d / 2, 36), z - 0.1, z + h)
        if t.get("rim"):
            K(t["rim"]).prism(_ellipse(x0, y0, hd, w / 2 + 0.35, d / 2 + 0.35, 36), z + h - 0.1, z + h + 0.3)
    elif kind == "dome":
        n, m = 28, 7
        v, f = [], []
        for j in range(m):
            a = math.pi / 2 * j / m
            v += [(x, y, z + h * math.sin(a)) for x, y in _ellipse(x0, y0, hd, w / 2 * math.cos(a), d / 2 * math.cos(a), n)]
        v.append((x0, y0, z + h))
        for j in range(m - 1):
            f += [[j * n + k, j * n + (k + 1) % n, (j + 1) * n + (k + 1) % n, (j + 1) * n + k] for k in range(n)]
        f += [[(m - 1) * n + k, (m - 1) * n + (k + 1) % n, m * n] for k in range(n)]
        buf.add(v, f)
    elif kind == "hip":
        r = max(0.0, w - d) / 2 if w >= d else 0.0
        base = [at(u, v) for u, v in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]
        a, b = at(-r, 0), at(r, 0)
        if r:
            buf.add([(x, y, z) for x, y in base] + [(*a, z + h), (*b, z + h)], [[0, 1, 5, 4], [1, 2, 5], [2, 3, 4, 5], [3, 0, 4]])
        else:
            buf.add([(x, y, z) for x, y in base] + [(*a, z + h)], [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]])
    elif kind == "gable":
        base = [at(u, v) for u, v in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]
        v = [(x, y, z) for x, y in base] + [(*at(-w / 2, 0), z + h), (*at(w / 2, 0), z + h)]
        buf.add(v, [[0, 1, 5, 4], [2, 3, 4, 5]])
        K(t.get("wall", t.get("col", "c9cac8"))).add([(at(u, q)[0], at(u, q)[1], z + k) for u in (0.3 - w / 2, w / 2 - 0.3) for q, k in ((-d / 2 + 0.25, 0), (d / 2 - 0.25, 0), (0, h - 0.25))], [[1, 0, 2], [3, 4, 5]])
    elif kind == "blade":
        lo = h - t.get("slope", 0.0)
        p = [at(-w / 2, -d / 2), at(w / 2, -d / 2), at(w / 2, d / 2), at(-w / 2, d / 2)]
        buf.add([(x, y, z - 0.1) for x, y in p] + [(*p[0], z + h), (*p[1], z + lo), (*p[2], z + lo), (*p[3], z + h)],
                [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]])
    return True
