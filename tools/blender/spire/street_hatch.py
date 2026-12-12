"""Hatched islands, zebras and coloured island noses: which photo reads to trust, and how to draw them.

Data first (John, 12 Dec, after the critics' review): a mark the photo reader finds is only laid where the map
backs it, because false hatching on a parked-car row, a building site or an awning looks far worse from the
street than a missing island. So:
- a hatched island must touch a mapped carriageway (within 3.5 m of its mapped edge; not a driveway or car park
  aisle) or lie in a marked car park (6+ bay lines read within 15 m), and be clear of the railway (a
  level-crossing grid);
- yellow hatched boxes and raised platform bars are not laid from the photo at all (held-out spots: 0 found,
  3 and 5 false);
- zebras stay as read, except near the railway.

Drawing: the reader's stripes come out broken and of uneven width, so an island with a painted outline gets fresh
stripes along the way most read stripe length lies, at the read spacing and width, clipped to the outline; a coloured (red) patch touching an
island is its nose, laid as red surface.

No bpy here: gate() and stripes() are plain geometry, so the answer-key scorer can use them too.
"""
import math

import numpy as np

KEEP_OFF = ("ybox", "ramp")             # photo-only kinds that never pass on new ground
STRIPE_W = (0.3, 1.0)                   # a bar in the island: as wide as read, clamped
SPACING = (1.5, 4.0)                    # m between bars, clamped


def _segs(roads):
    seg = [(p[i][0], p[i][1], p[i + 1][0], p[i + 1][1], w["width"])
           for w in roads if not (w["cls"] == "service" and w.get("service") in ("driveway", "parking_aisle", "drive-through"))
           for p in (w["pts"],) for i in range(len(p) - 1)]
    return np.array(seg, "f8").reshape(-1, 5)


def _dist(s, x, y):
    """distance to each segment of s (n x 4+)"""
    if not len(s):
        return np.full(0, 1e9)
    dx, dy = s[:, 2] - s[:, 0], s[:, 3] - s[:, 1]
    t = np.clip(((x - s[:, 0]) * dx + (y - s[:, 1]) * dy) / np.maximum(dx * dx + dy * dy, 1e-9), 0, 1)
    return np.hypot(x - s[:, 0] - t * dx, y - s[:, 1] - t * dy)


class Gate:
    def __init__(self, feats):
        self.road = _segs(feats.get("roads", []))
        self.rail = np.array([(p[i][0], p[i][1], p[i + 1][0], p[i + 1][1]) for r in feats.get("rail", []) for p in (r["pts"],)
                              for i in range(len(p) - 1)], "f8").reshape(-1, 4)
        self.cross = np.array([(q["x"], q["y"]) for q in feats.get("points", []) if q.get("k") == "crossing"], "f8").reshape(-1, 2)

    def why(self, kind, group, outline=None, bays=None):
        """None to keep the group, else the reason it is dropped. bays: [[x, y, ...]] bay lines read nearby"""
        cx = float(np.mean([(q[0] + q[2]) / 2 for q in group]))
        cy = float(np.mean([(q[1] + q[3]) / 2 for q in group]))
        if kind in KEEP_OFF:
            return "photo only"
        if len(self.rail) and _dist(self.rail, cx, cy).min() < 12.0:
            return "railway"
        if kind != "hatch":
            return None
        if not len(self.road):
            return "no road"
        m = min(float((_dist(self.road, x, y) - self.road[:, 4] / 2).min()) for q in group for x, y in ((q[0], q[1]), (q[2], q[3])))
        if m > 3.5:                                         # not touching a mapped carriageway: only in a marked car park
            nb = sum(1 for b in (bays or ()) if math.hypot(b[0] - cx, b[1] - cy) < 15.0)
            if nb < 6:
                return "off the carriageway"
        if not outline and len(group) < 4:
            return "too few stripes"
        return None


def inside(poly, x, y):
    c = False
    for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
        if (ay > y) != (by > y) and x < ax + (bx - ax) * (y - ay) / (by - ay):
            c = not c
    return c


def stripes(group, outline):
    """Even bars across the outline at the group's angle and spacing: [[x0, y0, x1, y1, w]]"""
    if not outline or len(outline) < 3:
        return [list(q[:4]) + [min(max(q[4], 0.2), 0.6)] for q in group]
    ln = [math.hypot(q[2] - q[0], q[3] - q[1]) for q in group]
    ang = [math.atan2(q[3] - q[1], q[2] - q[0]) % math.pi for q in group]
    def near(v, c):                                         # axial angles within 15 degrees
        return abs((v - c + math.pi / 2) % math.pi - math.pi / 2) < math.radians(15)
    P0 = np.array(outline, "f8") - np.mean(outline, axis=0)
    ev, evec = np.linalg.eigh(P0.T @ P0)
    if ev[1] > 6.0 * max(ev[0], 1e-6):                     # a long thin island: its bars cross it, never run along it
        ax_ = math.atan2(evec[1, 1], evec[0, 1]) % math.pi
        ln = [0.0 if near(v, ax_) else l for v, l in zip(ang, ln)]
        if not any(ln):
            ln = [1.0] * len(ang)
            ang = [(ax_ + math.radians(45)) % math.pi] * len(ang)
    best = max(ang, key=lambda c: sum(l for v, l in zip(ang, ln) if near(v, c)))      # the most stripe length lies this way
    pk = [i for i, v in enumerate(ang) if near(v, best)]
    a = math.atan2(sum(ln[i] * math.sin(2 * ang[i]) for i in pk), sum(ln[i] * math.cos(2 * ang[i]) for i in pk)) / 2
    ux, uy = math.cos(a), math.sin(a)
    nx, ny = -uy, ux
    off = sorted(((group[i][0] + group[i][2]) / 2) * nx + ((group[i][1] + group[i][3]) / 2) * ny for i in pk)
    gaps = [b - c for b, c in zip(off[1:], off) if b - c > 0.8]
    sp = min(max(float(np.median(gaps)) if gaps else 2.5, SPACING[0]), SPACING[1])
    wd = min(max(float(np.median([group[i][4] for i in pk])), STRIPE_W[0]), STRIPE_W[1])
    P = np.array(outline, "f8")
    on = P @ np.array([nx, ny])
    ph = off[len(off) // 2]                 # keep the bars where the read ones were
    k0, k1 = math.ceil((on.min() - ph) / sp + 0.25), math.floor((on.max() - ph) / sp - 0.25)
    out = []
    for k in range(k0, k1 + 1):
        c = ph + k * sp                                     # the bar's line: p . n = c
        ts = []
        for (ax, ay), (bx, by) in zip(outline, outline[1:] + outline[:1]):
            da, db = ax * nx + ay * ny - c, bx * nx + by * ny - c
            if (da > 0) != (db > 0):
                f = da / (da - db)
                ts.append((ax + (bx - ax) * f) * ux + (ay + (by - ay) * f) * uy)
        ts.sort()
        for t0, t1 in zip(ts[0::2], ts[1::2]):
            t0, t1 = t0 + 0.15, t1 - 0.15                   # stop short of the edge line
            if t1 - t0 > 0.3:
                out.append([c * nx + t0 * ux, c * ny + t0 * uy, c * nx + t1 * ux, c * ny + t1 * uy, wd])
    return out or [list(q[:4]) + [min(max(q[4], 0.2), 0.6)] for q in group]


def noses(coloured, outlines):
    """red patches that touch a kept island's outline (its painted nose)"""
    out = []
    for c in coloured:
        if not c.get("nose") or len(c.get("poly", [])) < 3 or c.get("area", 0) > 30:
            continue
        cx, cy = float(np.mean([p[0] for p in c["poly"]])), float(np.mean([p[1] for p in c["poly"]]))
        for ol in outlines:
            if ol and (inside(ol, cx, cy) or min(math.dist((cx, cy), p) for p in ol) < 3.0):
                out.append(c["poly"])
                break
    return out
