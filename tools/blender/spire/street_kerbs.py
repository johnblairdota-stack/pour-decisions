"""Kerb and channel as one smooth piece (John, 7 Dec: "a kerb is one smooth piece ... meet driveways and have
drains and drainways"). street_ground gives the kerb as points along the real edge of the asphalt; here they are
strung into runs, smoothed, and swept with a kerb-and-channel profile: a 375 mm concrete gutter on the road side
and a 150 mm kerb with a rolled face. A run that ends on its own (a driveway, a pram ramp) ramps down to the
gutter over 0.9 m, so the kerb meets the crossover the way a layback does.

    build(buf, kerbs, G, asphalt) -> {"runs", "metres"}
      kerbs: [N x 3 arrays of x, y, heading]; asphalt(x, y) -> True on road surface, None where unknown
"""
import math

import numpy as np

JOIN = 1.0                      # points this near, heading alike, are one run
RAMP = 0.9                      # a free end comes down over this length
#           across (m, + towards the footpath), height above the road edge
PROFILE = [(-0.45, -0.03), (-0.45, 0.012), (-0.075, 0.012), (-0.05, 0.13), (-0.02, 0.15), (0.075, 0.15), (0.075, -0.03)]
GUTTER = 0.012


def _runs(arr):
    out, run = [], [0]
    for i in range(1, len(arr)):
        d = math.hypot(arr[i, 0] - arr[i - 1, 0], arr[i, 1] - arr[i - 1, 1])
        dh = abs((arr[i, 2] - arr[i - 1, 2] + math.pi / 2) % math.pi - math.pi / 2)
        if 0.05 < d < 1.7 and dh < 1.2:                                 # traced kerbs turn tight corners in short pieces
            run.append(i)
        else:
            out.append(run)
            run = [i]
    out.append(run)
    res = []
    for r in out:
        if len(r) >= 2:
            res.append(arr[r, :2].astype("f8"))
        else:                                                           # a lone piece: its own 0.6 m
            x, y, h = arr[r[0]]
            res.append(np.array([[x - math.cos(h) * 0.3, y - math.sin(h) * 0.3], [x + math.cos(h) * 0.3, y + math.sin(h) * 0.3]], "f8"))
    return res


def _stitch(runs):
    """Join runs whose ends meet (the photo reading breaks a kerb at shadows and tile edges)."""
    runs = [r for r in runs]
    again = True
    while again:
        again = False
        ends = {}
        for i, r in enumerate(runs):
            if r is None:
                continue
            for e in (0, -1):
                ends.setdefault((int(r[e, 0] // JOIN), int(r[e, 1] // JOIN)), []).append((i, e))
        for i, r in enumerate(runs):
            if r is None:
                continue
            cx, cy = int(r[-1, 0] // JOIN), int(r[-1, 1] // JOIN)
            for gx in (cx - 1, cx, cx + 1):
                for gy in (cy - 1, cy, cy + 1):
                    for j, e in ends.get((gx, gy), []):
                        if j == i or runs[j] is None or runs[i] is None:
                            continue
                        o = runs[j] if e == 0 else runs[j][::-1]
                        if math.hypot(o[0, 0] - runs[i][-1, 0], o[0, 1] - runs[i][-1, 1]) < JOIN:
                            a, b = runs[i][-1] - runs[i][-2], o[1] - o[0]
                            if a @ b > 0:                               # carries on the same way, not a fold back
                                runs[i] = np.concatenate([runs[i], o])
                                runs[j] = None
                                again = True
    return [r for r in runs if r is not None]


def _smooth(p):
    if len(p) < 5:
        return p
    q = p.copy()
    for _ in range(3):                                                  # ends stay put, the wobble between goes
        q[1:-1] = 0.25 * q[:-2] + 0.5 * q[1:-1] + 0.25 * q[2:]
    return q


def build(buf, kerbs, G, asphalt):
    runs = []
    for arr in kerbs:
        if len(arr):
            runs += _runs(np.asarray(arr))
    runs = _stitch(runs)
    allp = np.concatenate(runs) if runs else np.zeros((0, 2))
    grid = {}
    for k, r in enumerate(runs):
        for x, y in r:
            grid.setdefault((int(x // 1.5), int(y // 1.5)), set()).add(k)
    total = 0.0
    for k, p in enumerate(runs):
        p = _smooth(p)
        seg = np.hypot(*(p[1:] - p[:-1]).T)
        keep = np.concatenate([[True], seg > 0.02])
        p = p[keep]
        if len(p) < 2:
            continue
        seg = np.hypot(*(p[1:] - p[:-1]).T)
        s = np.concatenate([[0.0], np.cumsum(seg)])
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.hypot(t[:, 0], t[:, 1]), 1e-9)[:, None]
        nrm = np.stack([-t[:, 1], t[:, 0]], axis=1)                     # left of travel
        vote = 0
        for i in range(0, len(p), max(1, len(p) // 12)):
            a, b = asphalt(p[i, 0] + nrm[i, 0] * 0.4, p[i, 1] + nrm[i, 1] * 0.4), asphalt(p[i, 0] - nrm[i, 0] * 0.4, p[i, 1] - nrm[i, 1] * 0.4)
            vote += (1 if b and not a else 0) - (1 if a and not b else 0)
        if vote < 0:                                                    # the road is on the left: footpath (+) is the right
            nrm = -nrm

        def free(e):
            cx, cy = int(p[e, 0] // 1.5), int(p[e, 1] // 1.5)
            for gx in (cx - 1, cx, cx + 1):
                for gy in (cy - 1, cy, cy + 1):
                    for j in grid.get((gx, gy), ()):
                        if j != k and np.min(np.hypot(runs[j][:, 0] - p[e, 0], runs[j][:, 1] - p[e, 1])) < 1.2:
                            return False
            return True

        f0, f1 = free(0), free(-1)
        closed = math.hypot(*(p[0] - p[-1])) < 1.2 and len(p) > 6    # a loop (a garden island): no ramps
        verts, m = [], len(PROFILE)
        for i in range(len(p)):
            f = 1.0
            if not closed:
                if f0:
                    f = min(f, s[i] / RAMP)
                if f1:
                    f = min(f, (s[-1] - s[i]) / RAMP)
            z = G.z(float(p[i, 0]), float(p[i, 1]))
            for u, h in PROFILE:
                hh = h if h <= GUTTER else GUTTER + (h - GUTTER) * max(f, 0.0)
                verts.append((float(p[i, 0] + nrm[i, 0] * u), float(p[i, 1] + nrm[i, 1] * u), z + hh))
        faces = []
        for i in range(len(p) - 1):
            for j in range(m - 1):
                a, b = i * m + j, i * m + j + 1
                faces.append([a, b, b + m, a + m] if vote >= 0 else [a, a + m, b + m, b])
        faces += [list(range(m)), list(range((len(p) - 1) * m, len(p) * m))]
        if closed:                                                      # and the last section joins the first
            i = len(p) - 1
            for j in range(m - 1):
                a, b = i * m + j, i * m + j + 1
                faces.append([a, b, j + 1, j] if vote >= 0 else [a, j, j + 1, b])
        buf.add(verts, faces)
        total += float(s[-1])
    return {"runs": len(runs), "metres": round(total, 1)}
