"""Lay the road paint the way a line marker does (no bpy).

The aerial photo gives rough white rectangles: some fat, some crooked, many lost under trees and cars. Painted as
found they look like spilt paint. Real lines are laid by a machine that follows the road: a steady offset from
the centre line, one width, dashes of one length at one spacing. So each road's marks are read in road
coordinates (distance along, offset across), strung into lines by offset, and laid again clean:

  - a line that is mostly paint is laid solid;
  - a line of dashes gets its real dash length, spacing and phase from the marks, and the dashes lost in shade
    are filled in (never across a long gap);
  - marks square to the road (stop lines, crossing bars) are kept where they are, squared up, at 0.3 or 0.6 m;
  - leftovers that fit nothing are photo noise and are dropped.

    lay(paint, roads, kerbs) -> {"lines": [[[x, y], ...] polyline, width], "bars": [[x, y, length, width, heading]], "stats": {...}}
"""
import math

import numpy as np

LINE = 0.12                                                 # lane, centre and edge lines
REACH = 30.0                                                # a line carries on through shade this far, no further


def chains(roads):
    """Road ways joined end to end by name, so a line does not stop at every side street."""
    ways = [w for w in roads if not (w["cls"] == "service" and w.get("service") in ("driveway", "parking_aisle")) and len(w["pts"]) > 1]
    used = [False] * len(ways)
    out = []
    for i, w in enumerate(ways):
        if used[i]:
            continue
        used[i] = True
        pts = [tuple(p) for p in w["pts"]]
        width = w["width"]
        grown = bool(w.get("name"))
        while grown:
            grown = False
            for j, v in enumerate(ways):
                if used[j] or v.get("name") != w.get("name"):
                    continue
                q = [tuple(p) for p in v["pts"]]
                for a, b, fn in ((pts[-1], q[0], lambda: pts + q[1:]), (pts[-1], q[-1], lambda: pts + q[::-1][1:]),
                                 (pts[0], q[-1], lambda: q + pts[1:]), (pts[0], q[0], lambda: q[::-1] + pts[1:])):
                    if math.dist(a, b) < 0.5:
                        pts = fn()
                        used[j] = grown = True
                        width = max(width, v["width"])
                        break
        out.append((np.asarray(pts, "f8"), width))
    return out


class Frame:
    """Every chain's segments, to turn (x, y) into (chain, distance along, offset to the left) and back."""

    def __init__(self, ch):
        self.ch = ch
        seg, self.cum = [], []
        for c, (p, w) in enumerate(ch):
            ln = np.hypot(*np.diff(p, axis=0).T)
            cum = np.concatenate([[0.0], np.cumsum(ln)])
            self.cum.append(cum)
            for i in range(len(p) - 1):
                if ln[i] > 1e-6:
                    seg.append((p[i][0], p[i][1], p[i + 1][0], p[i + 1][1], c, cum[i], w))
        self.s = np.asarray(seg, "f8").reshape(-1, 7)

    def to(self, x, y, h=None):
        """(chain, along, offset, road heading, width). Where roads cross, a mark with heading h goes to the road it runs with."""
        s = self.s
        dx, dy = s[:, 2] - s[:, 0], s[:, 3] - s[:, 1]
        l2 = dx * dx + dy * dy
        t = np.clip(((x - s[:, 0]) * dx + (y - s[:, 1]) * dy) / l2, 0, 1)
        d = np.hypot(x - s[:, 0] - t * dx, y - s[:, 1] - t * dy)
        i = int(np.argmin(d))
        if h is not None:
            inside = np.nonzero(d < s[:, 6] / 2 + 0.5)[0]
            if len(inside) > 1:
                turn = np.abs((h - np.arctan2(dy[inside], dx[inside]) + math.pi / 2) % math.pi - math.pi / 2)
                i = int(inside[np.argmin(turn + d[inside] * 0.01)])
        ln = math.sqrt(l2[i])
        side = 1.0 if dx[i] * (y - s[i, 1]) - dy[i] * (x - s[i, 0]) > 0 else -1.0
        return int(s[i, 4]), s[i, 5] + t[i] * ln, side * d[i], math.atan2(dy[i], dx[i]), s[i, 6]

    def crossing(self, x, y, c):
        """True where (x, y) is on the carriageway of a road other than chain c: no line is laid through a junction."""
        s = self.s
        dx, dy = s[:, 2] - s[:, 0], s[:, 3] - s[:, 1]
        t = np.clip(((x - s[:, 0]) * dx + (y - s[:, 1]) * dy) / (dx * dx + dy * dy), 0, 1)
        d = np.hypot(x - s[:, 0] - t * dx, y - s[:, 1] - t * dy)
        return bool(((d < s[:, 6] / 2) & (s[:, 4] != c)).any())

    def at(self, c, along, off):
        p, cum = self.ch[c][0], self.cum[c]
        along = min(max(along, 0.0), cum[-1])
        i = min(int(np.searchsorted(cum, along, side="right")) - 1, len(p) - 2)
        ln = max(cum[i + 1] - cum[i], 1e-6)
        ux, uy = (p[i + 1][0] - p[i][0]) / ln, (p[i + 1][1] - p[i][1]) / ln
        t = along - cum[i]
        return p[i][0] + ux * t - uy * off, p[i][1] + uy * t + ux * off


def _period(c, ln):
    """Spacing and phase of a row of dashes from their centres: the longest spacing that fits nearly as well as any."""
    best = []
    for P in np.arange(max(1.2, ln + 0.6), 14.01, 0.1):
        z = np.exp(2j * math.pi * c / P).mean()
        best.append((abs(z), P, np.angle(z) / (2 * math.pi) * P))
    top = max(b[0] for b in best)
    score, P, ph = max((b for b in best if b[0] >= 0.9 * top), key=lambda b: b[1])
    return score, P, ph


def _runs(marks):
    """Marks of one line (sorted along the road) cut where the paint stops for longer than REACH."""
    run = [marks[0]]
    for m in marks[1:]:
        if m[0] - m[1] / 2 - (run[-1][0] + run[-1][1] / 2) > REACH:
            yield run
            run = []
        run.append(m)
    yield run


def lay(paint, roads, kerbs=None):
    kd = None
    if kerbs is not None and len(kerbs):                    # a kerb's pale lip reads as a white line in the photo: it is not paint
        from scipy.spatial import cKDTree
        kd = cKDTree(np.asarray(kerbs)[:, :2])
    ch = chains(roads)
    F = Frame(ch)
    along, bars, stats = {}, [], {"found": len(paint), "solid_m": 0.0, "dashes": 0, "filled": 0, "bars": 0, "dropped": 0}
    if not len(F.s):
        return {"lines": [], "bars": [], "stats": stats}
    for x, y, ln, wd, h in paint:
        c, s, d, hr, width = F.to(x, y, h if ln >= 1.5 else None)
        if abs(d) > width / 2 + 2.5:
            stats["dropped"] += 1
            continue
        df = (h - hr + math.pi / 2) % math.pi - math.pi / 2
        if abs(abs(df) - math.pi / 2) < 0.3 and ln >= 1.5:  # square across the road
            ln = min(ln, width + 1.0)
            bars.append([x, y, round(ln, 2), 0.3 if wd < 0.45 else 0.6, round(hr + math.pi / 2, 3)])
        elif ln >= 0.6 and (abs(df) < 0.3 or ln < 1.5):
            along.setdefault(c, []).append((s, ln * (abs(math.cos(df)) if ln >= 1.5 else 1.0), d, (abs(df) < 0.3) if ln >= 1.5 else None))
        else:
            stats["dropped"] += 1
    stats["bars"] = len(bars)
    lines = []

    def put(c, a, b, off):
        """One painted piece from a to b along chain c; off(s) is its offset. A point every metre, so it bends with the road."""
        n = max(1, int(math.ceil((b - a) / 1.0)))
        lines.append([[list(map(lambda v: round(v, 3), F.at(c, a + (b - a) * k / n, off(a + (b - a) * k / n)))) for k in range(n + 1)], LINE])

    for c, ms in along.items():
        ms.sort()
        tracks = []                                         # strung by offset: [marks], offset at its far end
        for m in ms:
            fit = [t for t in tracks if abs(t[1] - m[2]) < 0.4 and m[0] - m[1] / 2 - t[2] < REACH]
            if fit:
                t = min(fit, key=lambda t: abs(t[1] - m[2]))
                t[0].append(m)
                t[1] = t[1] * 0.7 + m[2] * 0.3
                t[2] = max(t[2], m[0] + m[1] / 2)
            else:
                tracks.append([[m], m[2], m[0] + m[1] / 2])
        for marks, _, _ in tracks:
            for run in _runs(marks):
                S = np.array([m[0] for m in run])
                Ln = np.array([m[1] for m in run])
                D = np.array([m[2] for m in run])
                long = [m[3] for m in run if m[3] is not None]     # short marks have no heading worth trusting
                if (Ln.sum() < 4.0 and len(run) < 4) or sum(long) * 2 < len(long):
                    stats["dropped"] += len(run)
                    continue
                k = np.array([np.median(D[max(0, i - 3):i + 4]) for i in range(len(D))])   # the offset, steadied
                if kd is not None and np.median(kd.query([F.at(c, s_, d_) for s_, d_ in zip(S, k)])[0]) < 0.6:
                    stats["dropped"] += len(run)
                    continue

                def off(s, S=S, k=k):
                    return float(np.interp(s, S, k))

                a, b = float((S - Ln / 2).min()), float((S + Ln / 2).max())
                if Ln.sum() / max(b - a, 1e-6) > 0.7:       # mostly paint: a solid line
                    put(c, a, b, off)
                    stats["solid_m"] += b - a
                    continue
                dash = float(np.median(Ln))
                dash = min((0.6, 1.0, 3.0, 4.5, 6.0), key=lambda v: abs(v - dash)) if len(run) >= 3 else dash
                if len(run) >= 4:
                    score, P, ph = _period(S, dash)
                else:
                    score = 0.0
                if score < (0.6 if long else 0.75):         # no steady spacing: lay what was seen, trued up
                    for s, ln in zip(S, Ln):
                        if ln >= 1.5 or (not long and len(run) >= 3):
                            ln = ln if ln >= 1.5 else dash
                            put(c, s - ln / 2, s + ln / 2, off)
                            stats["dashes"] += 1
                        else:
                            stats["dropped"] += 1
                    continue
                first = math.ceil((S.min() - ph) / P - 0.3)
                last = math.floor((S.max() - ph) / P + 0.3)
                for q in range(first, last + 1):
                    s = ph + q * P
                    seen = np.abs(S - s).min() <= P * 0.4
                    if not seen and F.crossing(*F.at(c, s, off(s)), c):
                        continue
                    put(c, s - dash / 2, s + dash / 2, off)
                    stats["dashes"] += 1
                    stats["filled"] += 0 if seen else 1
    stats["solid_m"] = round(stats["solid_m"], 1)
    return {"lines": lines, "bars": bars, "stats": stats}
