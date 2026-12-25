"""Tall stone retaining walls noted from street photos ("walls" in tools/city/frontage/*.json).

The LiDAR ground turns a 10 m retaining wall into a steep ramp of grass. This stands the wall in front of the ramp:
courses of rough blocks in the stone's own mix of colours, a coping, and a balustrade where the photo has one.

A note: {"pts": [[x, y, top AHD], ...] along the wall's foot with the street on the LEFT of the way they run, "stone":
[hex, ...] the blocks' colours, "mortar": hex, "course": m (0.45), "deep": m the top reaches back over the ramp (2.5),
"cap": hex coping, "rail": {"from", "to": m along the wall, "h", "col"} a balustrade on the coping, "seen": photos}
"""
import math
import random

import street_frontage as SF


def _at(pts, runs, s):
    """Foot point, top height, heading and way out (towards the street) at s metres along."""
    for (a, b), (s0, ln) in zip(zip(pts, pts[1:]), runs):
        if s <= s0 + ln or (b is pts[-1]):
            t = min(1.0, max(0.0, (s - s0) / ln))
            hd = math.atan2(b[1] - a[1], b[0] - a[0])
            return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, hd, (-math.sin(hd), math.cos(hd))


def one(K, G, w):
    pts = w["pts"]
    rnd = random.Random(int(pts[0][0] * 10))
    runs, s = [], 0.0
    for a, b in zip(pts, pts[1:]):
        runs.append((s, math.dist(a[:2], b[:2])))
        s += runs[-1][1]
    ch, deep = w.get("course", 0.45), w.get("deep", 2.5)
    mortar, cap = K(w.get("mortar", "a79a88")), K(w.get("cap", "b9ad9a"))
    n = 0
    for (a, b), (s0, ln) in zip(zip(pts, pts[1:]), runs):
        m = max(1, round(ln / 4.0))
        for k in range(m):                                          # the wall's body, in 4 m lengths that follow the ground
            x0, y0, t0, hd, o = _at(pts, runs, s0 + ln * k / m + 1e-3)
            x1, y1, t1, _, _ = _at(pts, runs, s0 + ln * (k + 1) / m - 1e-3)
            top = (t0 + t1) / 2
            lo = min(G.z(x0 + o[0], y0 + o[1]), G.z(x1 + o[0], y1 + o[1])) - 0.5
            cx, cy = (x0 + x1) / 2 - o[0] * 0.4, (y0 + y1) / 2 - o[1] * 0.4
            mortar.box(cx, cy, lo, ln / m + 0.02, 0.8, top - lo, hd)
            bx, by = (x0 + x1) / 2 - o[0] * deep / 2, (y0 + y1) / 2 - o[1] * deep / 2
            cap.box(bx + o[0] * 0.12, by + o[1] * 0.12, top - 0.02, ln / m + 0.02, deep, 0.32, hd)
            z, row = lo, 0
            while z < top - 0.1:                                    # its face: courses of blocks, no two joints in line
                h = min(ch * rnd.uniform(0.8, 1.15), top - z)
                u = -rnd.uniform(0.0, 0.5)
                while u < ln / m:
                    q = rnd.uniform(0.35, 0.95)
                    u0, u1 = max(0.0, u), min(ln / m, u + q)
                    if u1 - u0 > 0.12:
                        c = (u0 + u1) / 2 / (ln / m)
                        d = rnd.uniform(0.05, 0.12)
                        K(rnd.choice(w["stone"])).box(x0 + (x1 - x0) * c + o[0] * d / 2, y0 + (y1 - y0) * c + o[1] * d / 2, z + 0.015, u1 - u0 - 0.03, d, h - 0.03, hd)
                        n += 1
                    u += q
                z += h
                row += 1
    r = w.get("rail")
    if r:
        rail = K(r.get("col", "a9a59b"))
        k = max(1, round((r["to"] - r["from"]) / 0.42))
        for i in range(k + 1):
            x, y, t, hd, o = _at(pts, runs, r["from"] + (r["to"] - r["from"]) * i / k)
            big = i % 9 == 0
            rail.box(x - o[0] * 0.2, y - o[1] * 0.2, t + 0.3, 0.5 if big else 0.16, 0.4 if big else 0.16, r["h"] + (0.12 if big else 0.0), hd)
            if i < k:
                rail.box(x - o[0] * 0.2 + math.cos(hd) * 0.21, y - o[1] * 0.2 + math.sin(hd) * 0.21, t + 0.3 + r["h"] - 0.16, 0.44, 0.34, 0.16, hd)
    return n


def build(K, G):
    return sum(one(K, G, w) for w in SF.doc().get("walls", []) if G.has(*w["pts"][0][:2]))
