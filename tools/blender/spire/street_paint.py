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


def _period(c, ln, lo=None, hi=14.0):
    """Spacing and phase of a row of dashes from their centres: the longest spacing that fits nearly as well as any."""
    best = []
    for P in np.arange(lo or max(1.2, ln + 0.6), hi + 0.01, 0.1):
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


def dash_rows(paint, F):
    """Dotted lines that do not run with the road (the crossing lines over a side street's mouth, turn lines):
    four or more short marks evenly spaced on one straight line. Laid where they were seen, each dash turned
    onto the row's line. Returns ([[a, b], width] pieces, the indices of the marks used)."""
    from scipy.spatial import cKDTree
    S = [i for i, q in enumerate(paint) if 0.4 <= q[2] <= 1.3 and q[3] <= 0.55]
    if len(S) < 4:
        return [], set()
    P = np.array([[paint[i][0], paint[i][1]] for i in S])
    kd = cKDTree(P)
    used, out = set(), []
    for a in range(len(S)):
        if a in used:
            continue
        best = None
        for b in kd.query_ball_point(P[a], 2.6):
            if b == a or b in used:
                continue
            u = P[b] - P[a]
            ln = math.hypot(*u)
            if ln < 0.5:
                continue
            u /= ln
            near = [k for k in kd.query_ball_point(P[a], 14.0) if k not in used]
            rel = P[near] - P[a]
            t, off = rel @ u, np.abs(rel @ np.array([-u[1], u[0]]))
            on = sorted((float(tt), k) for tt, o, k in zip(t, off, near) if o < 0.3)
            i0 = [k for _, k in on].index(a)
            lo = hi = i0
            while lo > 0 and on[lo][0] - on[lo - 1][0] <= 2.6:
                lo -= 1
            while hi < len(on) - 1 and on[hi + 1][0] - on[hi][0] <= 2.6:
                hi += 1
            row = on[lo:hi + 1]
            if len(row) < 4:
                continue
            gaps = np.diff([tt for tt, _ in row])
            if gaps.min() < 0.7 or gaps.std() > 0.35 * np.median(gaps):
                continue
            if best is None or len(row) > len(best[0]):
                best = (row, u.copy())
        if best is None:
            continue
        row, u = best
        mid = P[[k for _, k in row]].mean(axis=0)
        hr = F.to(float(mid[0]), float(mid[1]))[3]
        if abs((math.atan2(u[1], u[0]) - hr + math.pi / 2) % math.pi - math.pi / 2) < 0.5:
            continue                                        # runs with the road: the lane-line logic below lays it better
        pts = P[[k for _, k in row]]
        c = pts.mean(axis=0)
        w, v = np.linalg.eigh(np.cov((pts - c).T))
        u = v[:, 1]
        dash = float(np.median([paint[S[k]][2] for _, k in row]))
        dash = min((0.6, 1.0), key=lambda q: abs(q - dash))
        for _, k in row:
            tt = float((P[k] - c) @ u)
            p0, p1 = c + u * (tt - dash / 2), c + u * (tt + dash / 2)
            out.append([[[round(float(p0[0]), 3), round(float(p0[1]), 3)], [round(float(p1[0]), 3), round(float(p1[1]), 3)]], 0.2])
            used.add(k)
    return out, {S[k] for k in used}


MORE = 60.0                                                 # a dashed line is carried on under tree crowns this far past its last seen dash


def lay(paint, roads, kerbs=None, hidden=None):
    """hidden(x, y): True where the photo cannot show the road (a tree crown over it, LiDAR). A dashed line whose
    seen dashes stop there carries on at its own spacing until the road is in the open again or meets a junction."""
    kd = None
    if kerbs is not None and len(kerbs):                    # a kerb's pale lip reads as a white line in the photo: it is not paint
        from scipy.spatial import cKDTree
        kd = cKDTree(np.asarray(kerbs)[:, :2])
    ch = chains(roads)
    F = Frame(ch)
    along, bars, stats = {}, [], {"found": len(paint), "solid_m": 0.0, "dashes": 0, "filled": 0, "bars": 0, "dropped": 0}
    if not len(F.s):
        return {"lines": [], "bars": [], "stats": stats}
    rows, taken = dash_rows(paint, F)
    raw = []
    stats["row_dashes"] = len(rows)
    for i, (x, y, ln, wd, h) in enumerate(paint):
        if i in taken:
            continue
        c, s, d, hr, width = F.to(x, y, h if ln >= 1.5 else None)
        if abs(d) > width / 2 + 2.5:                        # outside the mapped width: paint only if the laid kerb is further out still
            ok = False                                      # (a road mapped with 3 lanes that has 5: Lytton Road, 8 Dec)
            if kd is not None and abs(d) < width / 2 + 13.0:
                kdist, ki = kd.query((x, y))
                if kdist < 16.0:
                    kx, ky = np.asarray(kerbs)[ki, :2]
                    c2, _, d2, _, _ = F.to(float(kx), float(ky), hr)
                    ok = c2 == c and d2 * d > 0 and abs(d2) > abs(d) + 0.5
            if not ok:
                stats["dropped"] += 1
                continue
            stats["wide"] = stats.get("wide", 0) + 1
        df = (h - hr + math.pi / 2) % math.pi - math.pi / 2
        if ln >= 0.6 and F.crossing(x, y, c):              # inside a junction box: laid as read. Squared to a road it
            if kd is None or kd.query((x, y))[0] >= 0.6:    # comes out as loose dashes where no line can be (9 Dec critics)
                ux, uy = math.cos(h) * ln / 2, math.sin(h) * ln / 2
                raw.append([[[round(x - ux, 3), round(y - uy, 3)], [round(x + ux, 3), round(y + uy, 3)]], 0.3 if wd >= 0.4 and ln < 4 else LINE])
                stats["junction"] = stats.get("junction", 0) + 1
            else:
                stats["dropped"] += 1
            continue
        if abs(abs(df) - math.pi / 2) < 0.3 and ln >= 1.5:  # square across the road
            ln = min(ln, width + 1.0)
            # the 12.5 cm photo blurs a line about 0.2 m wider than it is: a crossing line is 0.2, a stop line 0.3 to 0.6
            bars.append([x, y, round(ln, 2), 0.2 if wd < 0.4 else 0.3 if wd < 0.6 else 0.6, round(hr + math.pi / 2, 3)])
        elif ln >= 0.6 and (abs(df) < 0.3 or ln < 1.5):
            along.setdefault(c, []).append((s, ln * (abs(math.cos(df)) if ln >= 1.5 else 1.0), d, (abs(df) < 0.3) if ln >= 1.5 else None))
        else:
            stats["dropped"] += 1
    stats["bars"] = len(bars)
    lines = list(rows) + raw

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
                t[1] = t[1] * 0.3 + m[2] * 0.7             # a line that drifts off the centre line (a taper) is followed, not split in two
                t[2] = max(t[2], m[0] + m[1] / 2)
            else:
                tracks.append([[m], m[2], m[0] + m[1] / 2])
        for marks, _, _ in tracks:
            for run in _runs(marks):
                S = np.array([m[0] for m in run])
                Ln = np.array([m[1] for m in run])
                D = np.array([m[2] for m in run])
                long = [m[3] for m in run if m[3] is not None]     # short marks have no heading worth trusting
                if (Ln.sum() < 2.5 and len(run) < 4) or sum(long) * 2 < len(long):     # one clean 2.5 m piece is a line (the leg of an L at a stop line)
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
                if score < 0.75 and len(run) >= 2 and 2.5 <= dash <= 3.5:
                    # A Queensland lane line is a 3 m dash every 12 m. Two or three dashes seen between tree shadows
                    # cannot give a spacing by themselves, but they can be tried against that one.
                    s12, P12, ph12 = _period(S, dash, 11.6, 12.4)
                    if s12 >= 0.85:
                        score, P, ph = max(s12, 0.75), P12, ph12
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
                    j = int(np.abs(S - s).argmin())
                    seen = abs(S[j] - s) <= P * 0.4
                    if not seen and F.crossing(*F.at(c, s, off(s)), c):
                        continue
                    if seen:                                # a seen dash is laid where it was seen: a spacing a little off
                        s = float(S[j])                     # put the laid dash in the gap beside the real one
                        put(c, s - dash / 2, s + dash / 2, lambda _s, v=float(D[j]) * 0.5 + off(s) * 0.5: v)
                    else:
                        put(c, s - dash / 2, s + dash / 2, off)
                    stats["dashes"] += 1
                    stats["filled"] += 0 if seen else 1
                if hidden is None or len(run) < 3 or score < 0.75 or dash < 2.5:
                    continue                                # (only a sure lane line: fence posts and steps beside a road read as short dashes too)
                half = F.ch[c][1] / 2
                others = [m[0] for m in marks if m[0] < a - 0.1 or m[0] > b + 0.1]      # the same line's other runs: never laid over
                for step, q0, k_end in ((-1, first - 1, float(k[0])), (1, last + 1, float(k[-1]))):
                    q, add = q0, []
                    while abs(q - q0) * P < MORE and abs(k_end) < half - 0.5:
                        s = ph + q * P
                        if s < dash or s > F.cum[c][-1] - dash or any(abs(s - o) < P for o in others):
                            break
                        x, y = F.at(c, s, k_end)
                        if F.crossing(x, y, c) or not hidden(x, y):
                            break                           # in the open with no paint seen: the line really ends here
                        add.append(s)
                        q += step
                    for s in add:
                        put(c, s - dash / 2, s + dash / 2, lambda _s, v=k_end: v)
                        stats["dashes"] += 1
                        stats["under_trees"] = stats.get("under_trees", 0) + 1
    stats["solid_m"] = round(stats["solid_m"], 1)
    return {"lines": lines, "bars": bars, "stats": stats}
