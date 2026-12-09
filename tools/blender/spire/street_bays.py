"""Where the parking lines are, worked out from the ones the photo shows (John, 7 Dec: "can we create logic to
work out where parking lines might be?"). Cars and shade hide half the lines of a row, but a row is regular:
the lines are parallel, evenly spaced, the same length, and their open ends sit on one line. So from the
lines street_ground reads, each row's spacing and open edge are fitted, and the row is carried on both ways,
one bay at a time, for as long as the next line would still lie on the car park's asphalt.

    rows(bays, asphalt) -> [(x0, y0, x1, y1)] every line of every row, seen and worked out
      bays: [[x, y, length, heading, shut]] lines read from the photo (shut: +1/-1 = that end is on a double row's spine line); asphalt(x, y) -> True on road surface;
      road(x, y) -> metres to the nearest road or parking aisle centre line
      lanes: [(x0, y0, x1, y1)] where cars drive: road, aisle and driveway centre lines, and the run of an arrow. A
      worked-out line never lies across one (John, 9 Dec: rows were carried over the way into the car park)
"""
import math

import numpy as np

BAY = (2.2, 3.1)                # a bay's width
DEPTH = 4.8                     # a line is at least this long once it is whole (the photo shows the sunlit part)
MORE = 8                        # bays a row may be carried on past the last line seen, each way


def _groups(bays):
    B = np.asarray(bays, "f8")
    left = set(range(len(B)))
    out = []
    while left:
        a = left.pop()
        row, grew = [a], True
        while grew:
            grew = False
            for b in list(left):
                for c in row:
                    dh = abs((B[b, 3] - B[c, 3] + math.pi / 2) % math.pi - math.pi / 2)
                    if dh > 0.14:
                        continue
                    u = np.array([math.cos(B[c, 3]), math.sin(B[c, 3])])
                    rel = B[b, :2] - B[c, :2]
                    al, ac = abs(rel @ u), abs(rel @ np.array([-u[1], u[0]]))
                    if al < 1.5 and (BAY[0] <= ac <= BAY[1] or 2 * BAY[0] <= ac <= 2 * BAY[1]):
                        row.append(b)
                        left.discard(b)
                        grew = True
                        break
        if len(row) >= 3:
            out.append(B[row])
    return out


def rows(bays, asphalt, road=None, lanes=None, hidden=None):
    out, doubles, singles = [], [], []
    L = np.asarray(lanes, "f8").reshape(-1, 4) if lanes is not None and len(lanes) else None

    def driven(p0, p1):
        """True if the line p0-p1 crosses a lane."""
        if L is None:
            return False
        a, b = p0 + (p1 - p0) * 0.1, p1 + (p0 - p1) * 0.1
        d1 = (L[:, 2] - L[:, 0]) * (a[1] - L[:, 1]) - (L[:, 3] - L[:, 1]) * (a[0] - L[:, 0])
        d2 = (L[:, 2] - L[:, 0]) * (b[1] - L[:, 1]) - (L[:, 3] - L[:, 1]) * (b[0] - L[:, 0])
        d3 = (b[0] - a[0]) * (L[:, 1] - a[1]) - (b[1] - a[1]) * (L[:, 0] - a[0])
        d4 = (b[0] - a[0]) * (L[:, 3] - a[1]) - (b[1] - a[1]) * (L[:, 2] - a[0])
        return bool(((d1 * d2 < 0) & (d3 * d4 < 0)).any())
    on = []
    for b in bays:                                                                      # a line that is not on road surface is a roof seam or a fence, not a bay line
        ux, uy = math.cos(b[3]) * b[2] / 4, math.sin(b[3]) * b[2] / 4
        if asphalt(b[0], b[1]) and asphalt(b[0] + ux, b[1] + uy) and asphalt(b[0] - ux, b[1] - uy):
            on.append(list(b) + [0] * (5 - len(b)))
    for g in _groups(on):
        h = math.atan2(np.sin(2 * g[:, 3]).mean(), np.cos(2 * g[:, 3]).mean()) / 2      # the lines' heading (mod 180)
        u = np.array([math.cos(h), math.sin(h)])
        v = np.array([-u[1], u[0]])
        c = g[:, :2].mean(axis=0)
        t = (g[:, :2] - c) @ v                                                          # along the row
        a = (g[:, :2] - c) @ u                                                          # along the lines
        order = np.argsort(t)
        t, a, ln = t[order], a[order], g[order, 2]
        shut = 0.0
        if True:                                                                        # a double row: the lines end on a spine line
            shut = float(np.sign((g[:, 4] * np.sign(np.cos(g[:, 3] - h))).sum()))
        gaps = np.diff(t)
        one = gaps[(gaps >= BAY[0]) & (gaps <= BAY[1])]
        if not len(one):
            continue
        P = float(np.median(one))
        k = np.round((t - t[0]) / P)
        P, t0 = np.polyfit(k, t, 1) if len(set(k)) > 1 else (P, t[0])                   # spacing and start, fitted to every line seen
        lo, hi = float(np.median(a - ln / 2)), float(np.median(a + ln / 2))

        def run(e, sign):
            """How far the asphalt carries on past the seen end e (m, up to 9), averaged over the lines seen."""
            tot = 0.0
            for tt in t:
                p, d = c + v * tt + u * e, 0.0
                while d < 9.0 and asphalt(*(p + u * sign * (d + 0.5))):
                    d += 0.5
                tot += d
            return tot / len(t)

        r_lo, r_hi = run(lo, -1.0), run(hi, 1.0)
        if road is not None:                                                            # a row opens onto its road or aisle: the end nearer one is the open end
            d_lo, d_hi = road(*(c + u * lo)), road(*(c + u * hi))
            if abs(d_lo - d_hi) > 0.5:
                r_lo, r_hi, back_lo, back_hi = (1.0, 0.0, r_lo, r_hi) if d_lo < d_hi else (0.0, 1.0, r_lo, r_hi)
                r_keep = (back_hi, back_lo)
            else:
                r_keep = (r_hi, r_lo)
        else:
            r_keep = (r_hi, r_lo)
        if r_lo >= r_hi:                                                                # the aisle or the road is past the low end: that end is the open one
            e0, sign, back = lo, 1.0, r_keep[0]
        else:
            e0, sign, back = hi, -1.0, r_keep[1]
        depth = max(hi - lo, min(max(DEPTH, hi - lo + back), 5.6))                     # to the kerb behind, a bay's depth at most
        if hi - lo + back < 3.5:
            depth = hi - lo                                                             # nothing known behind: as seen
        if shut:
            e0, sign, depth = (lo, 1.0, hi - lo) if shut > 0 else (hi, -1.0, hi - lo)
        e1 = e0 + sign * depth

        ends = (a - ln / 2) if e0 == lo else (a + ln / 2)                              # the open ends follow the road, which need not be square to the lines
        m = float(np.polyfit(t, ends, 1)[0]) if len(t) >= 4 else 0.0
        m = m if abs(m) < 0.3 else 0.0
        tm = float(np.median(t))

        def line(i):
            tt = t0 + P * i
            p = c + v * tt
            sk = m * (tt - tm)
            return p + u * (e0 + sk), p + u * (e1 + sk)

        def fits(i):
            p0, p1 = line(i)
            return all(asphalt(*(p0 + (p1 - p0) * f)) for f in (0.05, 0.3, 0.6, 0.85)) and not driven(p0, p1)

        def under(i):                                                               # a row is carried on only where the photo cannot
            p0, p1 = line(i)                                                            # show its line (shade, a crown, a parked car):
            return sum(bool(hidden(*(p0 + (p1 - p0) * f))) for f in (0.15, 0.4, 0.65, 0.9)) >= 2   # in the open with no line seen, the row ended (9 Dec critics)

        seen = sorted(set(int(q) for q in k))
        idx = [i for i in range(seen[0], seen[-1] + 1) if i in seen or not driven(*line(i))]     # the gaps between seen lines are lines too
        more = {-1: [], 1: []}
        for step in (-1, 1):
            i = (seen[0] if step < 0 else seen[-1]) + step
            n = 0
            while n < (3 if shut else MORE) and fits(i) and (hidden is None or under(i)):
                more[step].append(i)
                i += step
                n += 1
        if shut:
            doubles.append({"v": v, "lines": [line(i) for i in idx + more[-1] + more[1]]})
            continue
        singles.append({"core": [line(i) for i in idx], "more": {q: [line(i) for i in more[q]] for q in more}})
    # A row cannot carry on where another row's bays are in its way (John, 7 Dec, the corner of the car park east of
    # the IGA): a worked-out line goes, and the row stops there, if it lies on another row's line or if the way out of
    # its bay, 1.5 to 4.5 m past its open end, does.
    def lines_of(S):
        return S["lines"] if "lines" in S else S["core"] + S["more"][-1] + S["more"][1]

    def blocked(l, others):
        p0, p1 = l
        out_ = (p0 - p1) / max(np.hypot(*(p0 - p1)), 1e-6)
        pts = [p0 + out_ * d for d in (1.5, 3.0, 4.5)] + [p1 + (p0 - p1) * f for f in (0.15, 0.5, 0.85)]
        for q0, q1 in others:
            d = q1 - q0
            dd = max(float(d @ d), 1e-9)
            for pt in pts:
                f = min(max(float((pt - q0) @ d) / dd, 0.0), 1.0)
                if np.hypot(*(pt - q0 - d * f)) < 0.5:
                    return True
        return False

    changed = True
    while changed:
        changed = False
        for S in singles:
            others = [l for T in singles + doubles if T is not S for l in lines_of(T)]
            for q in (-1, 1):
                for n, l in enumerate(S["more"][q]):
                    if blocked(l, others):
                        S["more"][q] = S["more"][q][:n]
                        changed = True
                        break
    for S in singles:
        for p0, p1 in lines_of(S):
            out.append((float(p0[0]), float(p0[1]), float(p1[0]), float(p1[1])))
    # The two sides of a double row share their lines: where a car hid a line on one side, the other side's line says
    # it is there. Then the spine runs from the first line to the last.
    used = set()
    for a in range(len(doubles)):
        if a in used:
            continue
        A = doubles[a]
        sides = [A]
        for b in range(a + 1, len(doubles)):
            B = doubles[b]
            if b not in used and any(np.hypot(*(la[1] - lb[1])) < 0.8 for la in A["lines"] for lb in B["lines"]):
                used.add(b)
                sides.append(B)
                for S, T in ((A, B), (B, A)):
                    vec = np.mean([l[0] - l[1] for l in T["lines"]], axis=0)       # spine to open end, on T's side
                    for l in list(S["lines"]):
                        if not any(np.hypot(*(l[1] - m[1])) < 0.8 for m in T["lines"]):
                            T["lines"].append((l[1] + vec, l[1]))
                break
        ends = np.array([l[1] for S in sides for l in S["lines"]])
        tt = ends @ A["v"]
        p0, p1 = ends[tt.argmin()], ends[tt.argmax()]
        out.append((float(p0[0]), float(p0[1]), float(p1[0]), float(p1[1])))
        for S in sides:
            for p0, p1 in S["lines"]:
                out.append((float(p0[0]), float(p0[1]), float(p1[0]), float(p1[1])))
    return out
