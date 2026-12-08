"""Read the sharp aerial photo of a street tile into a clean street-level ground (no bpy).

The photo is the source, not the texture: seen from 1.7 m a 12.5 cm photo is mush, with flattened cars and tree
shadows baked in. So each tile becomes
  - a surface picture at 25 cm: every cell classed asphalt, concrete, grass, dry ground or 'other' (which keeps the
    photo's own blurred colour), shadows filled from the lit ground beside them, the carriageway cleared of cars;
  - the white road paint as real rectangles (centre, length, width, heading) found in the photo where it really
    is: lane dashes, edge lines, stop lines, crossing bars. Arrows and letters stay as a hard-edged mask.

    prepare(photo, key, roads, cache) -> {"albedo": png, "edges": png (R asphalt, G grass, soft), "mask": png, "paint": [[x, y, length, width, heading]]}
"""
import json
import math
import os

import numpy as np

import layout as L

E0, N0 = L.ORIGIN_MGA56
ASPHALT, CONCRETE, GRASS, DRY, OTHER = 0, 1, 2, 3, 4
TONE = {ASPHALT: (62, 62, 64), CONCRETE: (150, 147, 140), GRASS: (72, 92, 48), DRY: (128, 112, 84)}
VERSION = 42


def _split(px, py, out, rest, cell, depth=0):
    """Cut a blob of paint pixels into straight thin rectangles (PCA, split across the long axis until straight)."""
    n = len(px)
    if n < 4:
        return
    cx, cy = px.mean(), py.mean()
    dx, dy = px - cx, py - cy
    cov = np.array([[np.mean(dx * dx), np.mean(dx * dy)], [np.mean(dx * dy), np.mean(dy * dy)]]) + np.eye(2) / 12.0
    ev, vec = np.linalg.eigh(cov)
    major = vec[:, 1]
    t = dx * major[0] + dy * major[1]
    s = -dx * major[1] + dy * major[0]
    length = (t.max() - t.min() + 1) * cell
    width = (np.percentile(s, 97) - np.percentile(s, 3) + 1) * cell
    fill = n * cell * cell / max(length * width, 1e-6)
    if width <= 0.75 and fill > 0.55 and length >= 0.6:
        if length > 6.0:                                    # long lines go down in pieces, so they follow the ground
            for part in np.array_split(np.argsort(t), int(math.ceil(length / 4.0))):
                _split(px[part], py[part], out, rest, cell, depth)
            return
        out.append((cx, cy, length, width, math.atan2(major[1], major[0])))
        return
    if length > 1.6 and depth < 11:                         # bent, forked or an L (a stop line meeting an edge line): halve it and try again
        lo = t < np.median(t)
        if 3 < lo.sum() < n - 3:
            _split(px[lo], py[lo], out, rest, cell, depth + 1)
            _split(px[~lo], py[~lo], out, rest, cell, depth + 1)
            return
    if depth == 0:                                          # only a whole shape is an arrow or a letter; scraps of one are noise
        rest.append((px, py))


DRIVEWAYS = []                                              # (x, y, width) of each crossover found by _lay_kerbs, for a look


def _lay_kerbs(cls, roads, bx0, by1, sc, reach0=7.0, step=1.0, known=None, spots=None):
    """Lay the kerbs as a road builder does: a smooth line at a steady offset from the centre line.

    Along each road, every metre and on each side, the photo says how far out the asphalt ends. That ragged
    profile (cars, shadows, crowns) is median-filtered along the road, the asphalt is redrawn to it, and the
    kerb pieces (x, y, heading) come out on the same line. Where the asphalt runs on (a side street, a
    driveway, a car park) there is no kerb."""
    from PIL import Image, ImageDraw
    from scipy import ndimage
    hh = cls.shape[0]
    asp = cls == ASPHALT
    road = Image.new("L", (hh, hh), 0)
    verge = Image.new("L", (hh, hh), 0)
    dr, dv = ImageDraw.Draw(road), ImageDraw.Draw(verge)
    out = []

    def cell(x, y):
        return (x - bx0) * sc, (by1 - y) * sc

    for w in roads:
        if w["cls"] == "service" and w.get("service") in ("driveway", "parking_aisle"):
            continue
        pts = np.asarray(w["pts"], "f8")
        if len(pts) < 2:
            continue
        seg = np.hypot(*np.diff(pts, axis=0).T)
        cum = np.concatenate([[0.0], np.cumsum(seg)])
        if cum[-1] < 6.0:
            continue
        st = np.arange(0.0, cum[-1] + 1e-6, step)
        x, y = np.interp(st, cum, pts[:, 0]), np.interp(st, cum, pts[:, 1])
        tx, ty = np.gradient(x), np.gradient(y)
        tl = np.hypot(tx, ty) + 1e-9
        tx, ty = tx / tl, ty / tl
        half = w["width"] / 2.0
        reach = 12.0 if w["cls"] in ("trunk", "primary", "secondary") else reach0     # main roads are often mapped with fewer lanes than they have
        d = np.arange(half * 0.8, half + reach, 0.25)
        for side in (1.0, -1.0):
            nx, ny = -ty * side, tx * side
            sx = x[:, None] + nx[:, None] * d[None, :]
            sy = y[:, None] + ny[:, None] * d[None, :]
            cx, cy = cell(sx, sy)
            ok = (cx >= 0) & (cx < hh) & (cy >= 0) & (cy < hh)
            a = np.where(ok, asp[np.clip(cy.astype(int), 0, hh - 1), np.clip(cx.astype(int), 0, hh - 1)], True)
            off = ndimage.uniform_filter1d((~a).astype("f4"), 4, axis=1) > 0.99      # a full metre with no asphalt
            first = np.where(off.any(axis=1), off.argmax(axis=1), -1)
            k = np.where(first >= 0, d[np.maximum(first, 0)] - 0.4, np.nan)
            have = np.isfinite(k)
            if known is not None and len(known):            # surveyed yellow lines: 0.3 m in from the kerb, seen or not
                from scipy.spatial import cKDTree
                dist, ix = cKDTree(np.c_[x, y]).query(known)
                lat = (known[:, 0] - x[ix]) * nx[ix] + (known[:, 1] - y[ix]) * ny[ix]
                fwd = (known[:, 0] - x[ix]) * tx[ix] + (known[:, 1] - y[ix]) * ty[ix]
                sel = (np.abs(fwd) < 1.0) & (lat > half * 0.5) & (lat < half + reach)
                kn = np.full(len(st), np.nan)
                kn[ix[sel]] = lat[sel] + 0.3
                use = np.isfinite(kn) & (~have | (np.abs(np.nan_to_num(k) - kn) > 1.5))    # the photo has no edge here, or one well off (a shadow's)
                k = np.where(use, kn, k)
                have = np.isfinite(k)
            if have.sum() < 8:
                continue
            fill = np.interp(st, st[have], k[have])
            fill = ndimage.gaussian_filter1d(ndimage.median_filter(fill, 25, mode="nearest"), 4.0, mode="nearest")
            # A hatched-out spot against the kerb is where a kerb build-out ends and the lane beyond it opens up
            # (parking or a bus lane: John, 8 Dec). The smoothing above would carry the build-out's line straight
            # on through it, so the kerb is worked out again on each side of the spot from that side's own edge.
            cuts, over = set(), []
            for sp in spots or ():
                mx = np.array([[(q[0] + q[2]) / 2, (q[1] + q[3]) / 2] for q in sp])
                ix = np.argmin(np.hypot(x[:, None] - mx[None, :, 0], y[:, None] - mx[None, :, 1]), axis=0)
                lat = (mx[:, 0] - x[ix]) * nx[ix] + (mx[:, 1] - y[ix]) * ny[ix]
                near = (np.hypot(mx[:, 0] - x[ix], mx[:, 1] - y[ix]) < half + reach) & (lat > 0) & (np.abs(lat - fill[ix]) < 3.5)
                if near.sum() >= 2 and 4 < ix[near].min() and ix[near].max() < len(st) - 5:
                    cuts |= {int(ix[near].min()), int(ix[near].max()) + 1}
                    over.append((int(ix[near].min()), int(ix[near].max()) + 1))
            if cuts:
                cs = [0] + sorted(cuts) + [len(st)]
                for a_, b_ in zip(cs[:-1], cs[1:]):
                    hv = have[a_:b_]
                    if b_ - a_ < 3 or hv.sum() < 2:
                        continue
                    seg = np.interp(st[a_:b_], st[a_:b_][hv], k[a_:b_][hv])
                    seg = ndimage.median_filter(seg, min(25, 2 * ((b_ - a_) // 2) + 1), mode="nearest")
                    fill[a_:b_] = ndimage.gaussian_filter1d(seg, 1.5, mode="nearest")
                for a_, b_ in over:                         # beside the spot itself the white paint is not the road's edge:
                    fill[a_:b_] = np.linspace(fill[a_ - 1], fill[b_], b_ - a_ + 2)[1:-1]     # the kerb runs from one side's line to the other's
            solid = ndimage.uniform_filter1d(have.astype("f4"), 9, mode="nearest") > 0.6   # a kerb, not a gap
            # Driveways: just behind the kerb a street has a grass strip, and a driveway crosses it as 3 to 9 m of
            # concrete or asphalt with grass on both sides. There the kerb drops to a layback (street_kerbs ramps
            # the free ends down), so no kerb piece is laid across it (John, 7 Dec: kerbs "meet driveways").
            band = fill[:, None] + np.array([0.5, 0.8, 1.1, 1.4])[None, :]
            bx_, by_ = cell(x[:, None] + nx[:, None] * band, y[:, None] + ny[:, None] * band)
            okb = (bx_ >= 0) & (bx_ < hh) & (by_ >= 0) & (by_ < hh)
            cb = np.where(okb, cls[np.clip(by_.astype(int), 0, hh - 1), np.clip(bx_.astype(int), 0, hh - 1)], OTHER)
            hard = ((cb == CONCRETE) | (cb == ASPHALT)).mean(axis=1) >= 0.75
            soft = (cb == GRASS).mean(axis=1) >= 0.75
            i = 0
            while i < len(st):
                if not hard[i]:
                    i += 1
                    continue
                j = i
                while j < len(st) and hard[j]:
                    j += 1
                if 3 <= j - i <= 9 and soft[max(i - 3, 0):i].sum() >= 2 and soft[j:j + 3].sum() >= 2 and solid[i:j].all():
                    solid[i:j] = False
                    DRIVEWAYS.append((float(x[(i + j) // 2] + nx[(i + j) // 2] * fill[(i + j) // 2]), float(y[(i + j) // 2] + ny[(i + j) // 2] * fill[(i + j) // 2]), float(j - i)))
                i = j
            kx, ky = x + nx * fill, y + ny * fill
            ox, oy = kx + nx * 1.2, ky + ny * 1.2
            px0, py0 = cell(x, y)
            px1, py1 = cell(kx, ky)
            px2, py2 = cell(ox, oy)
            for i in range(len(st) - 1):
                if not (solid[i] and solid[i + 1]):
                    continue
                dr.polygon([(px0[i], py0[i]), (px1[i], py1[i]), (px1[i + 1], py1[i + 1]), (px0[i + 1], py0[i + 1])], fill=255)
                dv.polygon([(px1[i], py1[i]), (px2[i], py2[i]), (px2[i + 1], py2[i + 1]), (px1[i + 1], py1[i + 1])], fill=255)
            hx, hy = np.gradient(kx), np.gradient(ky)
            head = np.arctan2(hy, hx)
            for i in np.nonzero(solid)[0]:
                for f in (0.0, 0.5):                         # a piece every half metre
                    j = min(i + 1, len(st) - 1)
                    out.append((kx[i] + (kx[j] - kx[i]) * f, ky[i] + (ky[j] - ky[i]) * f, head[i]))
    road, verge = np.asarray(road) > 0, np.asarray(verge) > 0
    verge &= ~road
    cls[verge & (cls == ASPHALT)] = CONCRETE
    cls[road] = ASPHALT
    k = np.asarray(out, "f4").reshape(-1, 3)
    if len(k):                                              # not where another road's asphalt was laid over it
        cx, cy = cell(k[:, 0], k[:, 1])
        inside = (cx >= 1) & (cx < hh - 1) & (cy >= 1) & (cy < hh - 1)
        k = k[inside]
        cx, cy = cx[inside].astype(int), cy[inside].astype(int)
        deep = ndimage.binary_erosion(road, iterations=3)
        k = k[~deep[cy, cx]]
    return k, road


def _paved(cls, kerbs, paved, bx0, by1, sc):
    """Footpaths traced by hand: the polygon becomes concrete, laid kerbs in or by it go, the traced kerb goes in."""
    from PIL import Image, ImageDraw
    hh = cls.shape[0]
    m = Image.new("L", (hh, hh), 0)
    dr = ImageDraw.Draw(m)
    road = Image.new("L", (hh, hh), 0)
    dr2 = ImageDraw.Draw(road)
    green = Image.new("L", (hh, hh), 0)
    dr3 = ImageDraw.Draw(green)
    for p in paved:                                         # a third item marks road surface the photo reading lost ("asphalt") or a garden bed or verge ("grass")
        (dr if len(p) < 3 else dr3 if p[2] == "grass" else dr2).polygon([((x - bx0) * sc, (by1 - y) * sc) for x, y in p[0]], fill=255)
    m = np.asarray(m) > 0
    road = (np.asarray(road) > 0) & ~m
    cls[road] = ASPHALT
    cls[m] = CONCRETE
    cls[np.asarray(green) > 0] = GRASS
    lines = []
    for kerb in (p[1] for p in paved if len(p) < 3 or p[1]):
        for (ax, ay), (bx, by) in zip(kerb, kerb[1:]):
            n = max(1, int(math.dist((ax, ay), (bx, by)) / 0.63))      # kerb stones end to end (0.62 long), never overlapping
            h = math.atan2(by - ay, bx - ax)
            lines += [(ax + (bx - ax) * (i + 0.5) / n, ay + (by - ay) * (i + 0.5) / n, h) for i in range(n)]
    new = np.asarray(lines, "f4").reshape(-1, 3)
    if len(kerbs):
        from scipy import ndimage
        near = ndimage.binary_dilation(m, iterations=int(1.2 * sc) + 1) | road
        cx, cy = ((kerbs[:, 0] - bx0) * sc).astype(int), ((by1 - kerbs[:, 1]) * sc).astype(int)
        ok = (cx >= 0) & (cx < hh) & (cy >= 0) & (cy < hh)
        drop = np.zeros(len(kerbs), bool)
        drop[ok] = near[cy[ok], cx[ok]]
        kerbs = kerbs[~drop]
    return np.concatenate([kerbs, new]) if len(kerbs) else new


def _hatch(lum, sat, px, near=None, cover=None):
    """Hatched-out spots (the painted no-go wedge beside a crossing or at the end of a parking row): three or more
    fat white stripes side by side at an even gap. A blob of paint is opened with a short line at twelve angles, so
    the stripes come apart from the border lines that join them; a run of like stripes then has to be bright against
    the gaps between them (solar panels, roof sheets and worn road texture are not) and off any roof.
    -> [[[cx, cy, length, width, angle], ...] per spot] in pixels."""
    from scipy import ndimage
    k = int(round(1.1 * px)) | 1
    hat = lum - ndimage.grey_opening(lum, size=(k, k))
    m = (hat > 20) & (sat < 45) & (lum > 105)
    del hat
    if near is not None:
        m &= near
    w3 = int(3 * px)
    dens = ndimage.uniform_filter(m.astype("f4"), w3)
    edge = ndimage.uniform_filter(np.pad((m[:, 1:] != m[:, :-1]).astype("f4"), ((0, 0), (0, 1))), w3)
    edge += ndimage.uniform_filter(np.pad((m[1:] != m[:-1]).astype("f4"), ((0, 1), (0, 0))), w3)
    cand = ndimage.binary_dilation((dens > 0.12) & (dens < 0.7) & (edge > 0.10), iterations=int(px))       # busy paint: stripes, not one line
    del dens, edge
    roof = ndimage.uniform_filter(cover.astype("f4"), 5) > 0.4 if cover is not None else None
    lab, cnt = ndimage.label(cand)
    L = int(round(0.9 * px))
    fps = []
    for q in range(12):
        fp = np.zeros((L | 1, L | 1), bool)
        for r in np.linspace(-(L // 2), L // 2, 2 * L):
            fp[int(round(L // 2 + r * math.sin(math.pi * q / 12))), int(round(L // 2 + r * math.cos(math.pi * q / 12)))] = True
        fps.append(fp)
    out = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        piece = np.pad(m[sl] & (lab[sl] == i + 1), L)
        if piece.sum() < 1.5 * px * px:
            continue
        found = []
        for q, fp in enumerate(fps):
            lb, c = ndimage.label(ndimage.binary_opening(piece, fp), structure=np.ones((3, 3)))
            for j, s2 in enumerate(ndimage.find_objects(lb)):
                yy, xx = np.nonzero(lb[s2] == j + 1)
                if len(yy) < 0.2 * px * px:
                    continue
                cx, cy = xx.mean(), yy.mean()
                dx, dy = xx - cx, yy - cy
                cov = np.array([[np.mean(dx * dx), np.mean(dx * dy)], [np.mean(dx * dy), np.mean(dy * dy)]]) + np.eye(2) / 12.0
                mj = np.linalg.eigh(cov)[1][:, 1]
                t, s_ = dx * mj[0] + dy * mj[1], -dx * mj[1] + dy * mj[0]
                tb = np.round(t - t.min()).astype(int)      # the stripe's own run: where it keeps its width (a border line it
                cnt_t = np.bincount(tb)                     # touches at either end adds a thin tail)
                core = np.nonzero(cnt_t >= 0.6 * np.median(cnt_t[cnt_t > 0]))[0]
                mid = (core[0] + core[-1]) / 2.0 + t.min()
                cx, cy = cx + mj[0] * mid, cy + mj[1] * mid
                ln = (core[-1] - core[0] + 1) / px
                wd = (np.percentile(s_, 95) - np.percentile(s_, 5) + 1) / px
                a = math.atan2(mj[1], mj[0]) % math.pi
                full = len(yy) / (ln * px * wd * px)        # solid paint fills its own box; a kerb's corner or a car's bonnet does not
                if 0.8 <= ln <= 7.0 and 0.42 <= wd <= 1.15 and ln > 1.6 * wd and full > 0.6 and abs((a - math.pi * q / 12 + math.pi / 2) % math.pi - math.pi / 2) < 0.5:
                    found.append((cx + s2[1].start + sl[1].start - L, cy + s2[0].start + sl[0].start - L, ln, wd, a))
        if len(found) < 3:
            continue
        found.sort(key=lambda c: -c[2] * c[3])
        kept = []
        for c in found:                                     # the same stripe comes out of several angles: keep its fullest reading
            if not any(math.hypot(c[0] - k_[0], c[1] - k_[1]) < 0.4 * px for k_ in kept):
                kept.append(c)
        A = np.array(kept)
        used = np.zeros(len(A), bool)
        for q in range(12):
            sel = np.nonzero((np.abs((A[:, 4] - math.pi * q / 12 + math.pi / 2) % math.pi - math.pi / 2) < 0.27) & ~used)[0]
            if len(sel) < 3:
                continue
            S = A[sel]
            a0 = math.atan2(np.sin(2 * S[:, 4]).mean(), np.cos(2 * S[:, 4]).mean()) / 2
            u, nrm = np.array([math.cos(a0), math.sin(a0)]), np.array([-math.sin(a0), math.cos(a0)])
            o = np.argsort(S[:, :2] @ nrm)
            S, sel = S[o], sel[o]
            sn, su = S[:, :2] @ nrm / px, S[:, :2] @ u / px
            runs, run = [], [0]
            for j in range(1, len(S)):
                g = sn[j] - sn[j - 1]
                if (0.6 <= g <= 2.2 and 1.25 * max(S[j, 3], S[j - 1, 3]) < g < 3.2 * min(S[j, 3], S[j - 1, 3]) and abs(S[j, 3] - S[j - 1, 3]) < 0.3
                        and abs(su[j] - su[j - 1]) < 0.45 * min(S[j, 2], S[j - 1, 2]) and max(S[j, 2], S[j - 1, 2]) < 1.6 * min(S[j, 2], S[j - 1, 2]) and (len(run) < 2 or abs(g - (sn[run[-1]] - sn[run[-2]])) < 0.35)):
                    run.append(j)
                else:
                    if len(run) >= 3:
                        runs.append(run)
                    run = [j]
            if len(run) >= 3:
                runs.append(run)
            for run in runs:
                gap = float(np.mean(np.diff(sn[run])))
                grew = True
                while grew:                                 # the rest of the island: like stripes one or two gaps on from the run
                    grew = False
                    for j in range(len(S)):
                        if j in run or used[sel[j]]:
                            continue
                        e = min(run, key=lambda r_: abs(sn[r_] - sn[j]))
                        d = abs(sn[j] - sn[e])
                        if min(abs(d - gap), abs(d - 2 * gap)) < 0.3 and abs(su[j] - su[e]) < 0.6 * S[e, 2] * max(1.0, d / gap) and S[j, 2] < 1.8 * S[e, 2]:
                            run.append(j)
                            grew = True
                run.sort(key=lambda r_: sn[r_])
                R = S[run]
                if R[:, 3].mean() < 0.5 or R[:, 2].mean() < 1.3:        # thin lines side by side are parking bays, chips of a kerb are short
                    continue
                if len(R) == 3 and (R[:, 3].max() - R[:, 3].min() > 0.25 or R[:, 2].max() > 1.4 * R[:, 2].min()):      # only three: they must be alike (a median's kerbs are not)
                    continue
                c = R[:, :2].mean(axis=0)
                if roof is not None and roof[min(int(c[1] / px), roof.shape[0] - 1), min(int(c[0] / px), roof.shape[1] - 1)]:
                    continue
                half = int((sn[run[-1]] - sn[run[0]]) * px / 2 + R[:, 3].max() * px)        # brightness across the stripes, down the middle
                prof = []
                for d in range(-half, half + 1):
                    v = [lum[int(round(c[1] + nrm[1] * d + u[1] * e)), int(round(c[0] + nrm[0] * d + u[0] * e))] for e in (-3, -1, 1, 3)
                         if 0 <= int(round(c[1] + nrm[1] * d + u[1] * e)) < lum.shape[0] and 0 <= int(round(c[0] + nrm[0] * d + u[0] * e)) < lum.shape[1]]
                    if v:
                        prof.append(sum(v) / len(v))
                if len(prof) < 8 or np.percentile(prof, 85) < 165 or np.percentile(prof, 85) - np.percentile(prof, 15) < 50:
                    continue
                used[sel[run]] = True
                out.append([[float(v) for v in r_] for r_ in R])
    return out


def _bays(lum, sat, px, ok=None):
    """Parking bay lines: thin pale lines 3.5 to 6.5 m long, four or more side by side 2.2 to 3.1 m apart.
    Found by local contrast, so they are read in building shade too. -> [[cx, cy, length, heading]] in pixels."""
    from scipy import ndimage
    k = int(round(0.75 * px)) | 1
    hat = lum - ndimage.grey_opening(lum, size=(k, k))
    m = (hat > 11) & (sat < 45)
    # In deep shade a line is only a few grey levels above the asphalt (John, 7 Dec: the shaded row along the north of
    # the car park east of the IGA). There the photo is smoothed first and the bar is set by how dark it is.
    base = ndimage.uniform_filter(lum, int(4 * px))
    soft = ndimage.gaussian_filter(lum, 1.0)
    hat2 = soft - ndimage.grey_opening(soft, size=(k, k))
    m |= (base < 55) & (lum < 80) & (hat2 > np.maximum(2.5, 0.09 * base)) & (sat < 45)
    del base, soft, hat2
    if ok is not None:
        m &= ok
    lab, cnt = ndimage.label(m, structure=np.ones((3, 3)))
    cand, combs = [], []

    def line(yy, xx, ox, oy, most):
        """One thin straight piece -> (cx, cy, length, heading), or None."""
        if len(yy) < 2.0 * px:
            return None
        cx, cy = xx.mean(), yy.mean()
        dx, dy = xx - cx, yy - cy
        cov = np.array([[np.mean(dx * dx), np.mean(dx * dy)], [np.mean(dx * dy), np.mean(dy * dy)]]) + np.eye(2) / 12.0
        ev, vec = np.linalg.eigh(cov)
        mj = vec[:, 1]
        t = dx * mj[0] + dy * mj[1]
        s = -dx * mj[1] + dy * mj[0]
        ln = (t.max() - t.min() + 1) / px
        wd = (np.percentile(s, 95) - np.percentile(s, 5) + 1) / px
        if 2.0 <= ln <= most and wd <= 0.7 and len(yy) / (ln * px * wd * px) > 0.5:
            return (cx + ox, cy + oy, ln, math.atan2(mj[1], mj[0]) % math.pi)
        return None

    for i, sl in enumerate(ndimage.find_objects(lab)):
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if max(h, w) < 1.8 * px:
            continue
        if max(h, w) > 7.5 * px:
            if max(h, w) < 90 * px and min(h, w) > 4 * px:
                combs.append((i + 1, sl))                   # lines joined up: a double row on its spine line, perhaps
            continue
        yy, xx = np.nonzero(lab[sl] == i + 1)
        c = line(yy, xx, sl[1].start, sl[0].start, 6.5)
        if c:
            cand.append(c + (0.0,))
    # A double row is one comb: every bay line crosses the spine line down the middle. Opening the comb with a short
    # straight stroke at each angle in turn keeps only the strokes that run that way, so the teeth come apart from the
    # spine. A tooth 7 to 11.5 m long is two bay lines end to end: each half is noted with its closed (spine) end.
    L = int(round(1.5 * px))
    for i, sl in combs:
        piece = np.pad(lab[sl] == i, L)
        found = []
        for q in range(12):
            ang = math.pi * q / 12
            fp = np.zeros((L | 1, L | 1), bool)
            for r in np.linspace(-(L // 2), L // 2, 2 * L):
                fp[int(round(L // 2 + r * math.sin(ang))), int(round(L // 2 + r * math.cos(ang)))] = True
            lb, n = ndimage.label(ndimage.binary_opening(piece, fp), structure=np.ones((3, 3)))
            for j, s2 in enumerate(ndimage.find_objects(lb)):
                yy, xx = np.nonzero(lb[s2] == j + 1)
                c = line(yy, xx, s2[1].start + sl[1].start - L, s2[0].start + sl[0].start - L, 11.5)
                if c:
                    found.append(c)
        found.sort(key=lambda c: -c[2])
        kept = []
        for c in found:                                     # the same tooth shows at two neighbouring angles: the longer wins
            u = (math.cos(c[3]), math.sin(c[3]))
            if not any(abs((c[3] - k[3] + math.pi / 2) % math.pi - math.pi / 2) < 0.3 and abs((c[0] - k[0]) * -u[1] + (c[1] - k[1]) * u[0]) < 0.8 * px
                       and abs((c[0] - k[0]) * u[0] + (c[1] - k[1]) * u[1]) < (c[2] + k[2]) / 2 * px for k in kept):
                kept.append(c)
        long = [k for k in kept if k[2] > 7.0]
        near = lambda a, b: abs((a - b + math.pi / 2) % math.pi - math.pi / 2) < 0.14
        hd0 = max((k[3] for k in long), key=lambda a: sum(near(a, k[3]) for k in long), default=0.0)
        if sum(near(hd0, k[3]) for k in long) < 2:          # no comb without two whole teeth side by side
            continue
        for cx, cy, ln, hd in kept:
            if abs((hd - hd0 + math.pi / 2) % math.pi - math.pi / 2) > 0.14:
                continue
            if ln <= 6.5:
                cand.append((cx, cy, ln, hd, 0.0))          # one side only: a car hides the other
            elif ln > 7.0:
                ux, uy = math.cos(hd) * ln / 4 * px, math.sin(hd) * ln / 4 * px
                cand.append((cx + ux, cy + uy, ln / 2, hd, -1.0))
                cand.append((cx - ux, cy - uy, ln / 2, hd, 1.0))
    if not cand:
        return []
    C = np.array(cand)
    from scipy.spatial import cKDTree
    kd = cKDTree(C[:, :2])
    keep = set()
    for a in range(len(C)):
        u = np.array([math.cos(C[a, 3]), math.sin(C[a, 3])])
        nb = [b for b in kd.query_ball_point(C[a, :2], 16 * px) if abs((C[b, 3] - C[a, 3] + math.pi / 2) % math.pi - math.pi / 2) < 0.14]
        rel = (C[nb, :2] - C[a, :2]) / px
        al, ac = rel @ u, rel @ np.array([-u[1], u[0]])
        row = sorted((float(c), b) for c, l, b in zip(ac, al, nb) if abs(l) < 1.3)
        i0 = [b for _, b in row].index(a)
        lo = hi = i0
        ok2 = lambda g: 2.2 <= g <= 3.1 or 4.5 <= g <= 6.1
        while lo > 0 and ok2(row[lo][0] - row[lo - 1][0]):
            lo -= 1
        while hi < len(row) - 1 and ok2(row[hi + 1][0] - row[hi][0]):
            hi += 1
        if hi - lo + 1 >= 4:
            keep.update(b for _, b in row[lo:hi + 1])
    return [list(C[b]) for b in sorted(keep)]


def prepare(photo, key, roads, cache, cover=None, known=None, paved=None, roofs=None):
    """known: [[x, y]] points along the council's surveyed yellow kerb lines, which fix the road's edge where the photo cannot.
    paved: [(polygon, kerb polyline)] footpaths traced by hand from the aerial (street_frontage.json 'footpaths'):
    inside the polygon is footpath whatever the photo reading said, and its kerb is the traced line, rounded corner and all."""
    tag = os.path.join(cache, "ground_%s" % key)
    meta = tag + ".json"
    if os.path.exists(meta) and os.path.getmtime(meta) >= os.path.getmtime(photo):
        doc = json.load(open(meta))
        if doc.get("version") == VERSION:
            return doc
    from PIL import Image, ImageDraw
    from scipy import ndimage
    Image.MAX_IMAGE_PIXELS = None
    os.makedirs(cache, exist_ok=True)
    im = Image.open(photo).convert("RGB")
    n = im.size[0]
    px = n / 1000.0
    e, nn = [int(v) for v in key.split("_")]
    bx0, by1 = e * 1000.0 - E0, (nn + 1) * 1000.0 - N0

    def lines(size, scale, grow, shrink=1.0):
        m = Image.new("L", (size, size), 0)
        dr = ImageDraw.Draw(m)
        for w in roads:
            if w["cls"] == "service" and w.get("service") in ("driveway", "parking_aisle") and shrink < 1:
                continue
            pts = [((x - bx0) * scale, (by1 - y) * scale) for x, y in w["pts"]]
            dr.line(pts, fill=255, width=max(int((w["width"] * shrink + grow) * scale), 1), joint="curve")
        return np.asarray(m) > 0

    # --- the white paint, at the photo's own 12.5 cm
    a = np.asarray(im, "f4")
    lum = a.mean(axis=2)
    sat = a.max(axis=2) - a.min(axis=2)
    del a
    k = int(round(1.4 * px)) | 1                            # paint is narrower than 1.4 m; cars and roofs are not
    hat = lum - ndimage.grey_opening(lum, size=(k, k))
    base = ndimage.uniform_filter(lum, int(6 * px))
    m = (hat > 34) & (lum > base + 26) & (lum > 125) & (sat < 48) & lines(n, px, 22.0)     # 11 m past the mapped width: lay() keeps only what lies inside the kerbs
    bays = _bays(lum, sat, px)                              # parking bay lines, read by local contrast (building shade hides them from the reading above)
    if cover is not None:                                   # a pale seam on a roof is no bay line (LiDAR knows the roofs)
        roof = ndimage.uniform_filter(cover.astype("f4"), 9) > 0.7        # mostly covered for 9 m around: a roof, not a parked car
        bays = [b for b in bays if not roof[min(int(b[1] / px), cover.shape[0] - 1), min(int(b[0] / px), cover.shape[1] - 1)]]
    hatch = _hatch(lum, sat, px, lines(n, px, 8.0), cover)   # hatched-out spots: fat stripes side by side (lay() would square them to the road)
    del hat, base, lum, sat
    lab, cnt = ndimage.label(m, structure=np.ones((3, 3)))
    rects, rest = [], []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        yy, xx = np.nonzero(lab[sl] == i + 1)
        if len(yy) < 5:
            continue
        _split(xx + sl[1].start + 0.5, yy + sl[0].start + 0.5, rects, rest, 1.0 / px)
    paint = []
    for cx, cy, ln, wd, h in rects:                         # pixel frame (y down) to local metres (y up)
        paint.append([round(bx0 + cx / px, 2), round(by1 - cy / px, 2), round(ln, 2), round(min(max(wd, 0.1), 0.6), 2), round(-h, 3)])
    redo = [p[0] for p in (paved or []) if len(p) > 2 and p[2] == "repaint"]      # marks noted by hand replace the photo's reading here
    if redo:
        def inside(r, x, y):
            c = False
            for (ax, ay), (bx_, by_) in zip(r, r[1:] + r[:1]):
                if (ay > y) != (by_ > y) and x < ax + (bx_ - ax) * (y - ay) / (by_ - ay):
                    c = not c
            return c
        paint = [q for q in paint if not any(inside(r, q[0], q[1]) for r in redo)]
    bays = [[round(bx0 + b[0] / px, 2), round(by1 - b[1] / px, 2), round(b[2], 2), round(-b[3], 3), int(b[4])] for b in bays]
    boxes = []                                              # a hatched spot is laid stripe by stripe: its rough marks go
    for sp in hatch:
        xs, ys, r = [bx0 + q[0] / px for q in sp], [by1 - q[1] / px for q in sp], max(q[2] for q in sp) / 2 + 0.3
        boxes.append((min(xs) - r, min(ys) - r, max(xs) + r, max(ys) + r))
    paint = [q for q in paint if not any(b[0] < q[0] < b[2] and b[1] < q[1] < b[3] for b in boxes)]
    hatch = [[[round(bx0 + q[0] / px - math.cos(q[4]) * q[2] / 2, 2), round(by1 - q[1] / px + math.sin(q[4]) * q[2] / 2, 2),
               round(bx0 + q[0] / px + math.cos(q[4]) * q[2] / 2, 2), round(by1 - q[1] / px - math.sin(q[4]) * q[2] / 2, 2), round(min(q[3], 0.6), 2)] for q in sp] for sp in hatch]
    if redo:
        hatch = [sp for sp in hatch if not any(inside(r, sp[0][0], sp[0][1]) for r in redo)]
    if redo:
        bays = [b for b in bays if not any(inside(r, b[0], b[1]) for r in redo)]
    left = np.zeros((n, n), bool)
    for qx, qy in rest:
        if len(qx) >= 48:                                   # arrows and letters (0.75 m2 and up): kept as a mask
            left[qy.astype(int), qx.astype(int)] = True
    fat = ndimage.binary_dilation(ndimage.binary_erosion(left, iterations=3), iterations=5)
    left &= ~fat                                            # paint is never a solid patch: that is a car roof or a slab
    for b in boxes:
        left[max(int((by1 - b[3]) * px), 0):int((by1 - b[1]) * px) + 1, max(int((b[0] - bx0) * px), 0):int((b[2] - bx0) * px) + 1] = False
    if redo:
        wipe = Image.new("L", (n, n), 0)
        for r in redo:
            ImageDraw.Draw(wipe).polygon([((x - bx0) * px, (by1 - y) * px) for x, y in r], fill=255)
        left &= ~(np.asarray(wipe) > 0)
    Image.fromarray(np.clip(ndimage.gaussian_filter(left.astype("f4"), 0.8) * 255, 0, 255).astype("u1")).save(tag + "_mask.png")
    del lab, left

    # --- the surface, at 25 cm
    h = n // 2
    a = np.asarray(im.resize((h, h), Image.BOX), "f4")
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lum = a.mean(axis=2)
    sat = a.max(axis=2) - a.min(axis=2)
    cls = np.full((h, h), OTHER, "u1")
    green = (g > r * 1.03) & (g > b * 1.10)
    cls[(sat < 34) & (lum >= 150)] = CONCRETE
    cls[(sat < 30) & (lum < 150)] = ASPHALT
    cls[(r > g) & (g > b) & (sat >= 26) & (sat < 80) & (lum > 95) & (lum < 190)] = DRY
    olive = (g > b * 1.22) & (r < g * 1.08) & (sat >= 14)   # turf in summer: as much red as green, but far less blue (asphalt and gravel are even)
    cls[green | olive] = GRASS
    del olive
    # Turf that has dried off reads brown, and a golf course or a park came out as tan blotches in the lawn (Riverlight
    # fly-in, 7 Dec). Dry-looking ground with lawn all round it is lawn; bright sand (a bunker) stays.
    turf = ndimage.uniform_filter((cls == GRASS).astype("f4"), int(12 * h / 1000))
    cls[(cls == DRY) & (turf > 0.3) & (lum < 165)] = GRASS
    turf = ndimage.uniform_filter((cls == GRASS).astype("f4"), int(12 * h / 1000))
    cls[(cls == ASPHALT) & (turf > 0.6)] = GRASS             # and dull turf is not asphalt (a 6 m road through a park keeps under half lawn round it)
    del turf
    shade = lum < 62                                        # shadow: take the class of the nearest lit ground
    np.save(tag + "_shade.npy", shade.reshape(1000, h // 1000, 1000, h // 1000).mean(axis=(1, 3)) > 0.5)   # at 1 m, for street_paint
    if cover is not None:                                   # and so is ground under a roof or a tree crown (LiDAR)
        big = np.kron(cover, np.ones((h // cover.shape[0],) * 2, bool))
        shade |= ndimage.binary_dilation(big, iterations=3)
    if roofs is not None:                                   # the model's own footprints (a block newer than the LiDAR). They are
        rf = np.kron(roofs, np.ones((h // roofs.shape[0],) * 2, bool))        # traced loosely, so they only count clear of the lanes:
        shade |= ndimage.binary_dilation(rf, iterations=3) & ~lines(h, px / 2, 2.0)   # as cover they hid the Bendigo hatched spot
        del rf
    # A roof built since the LiDAR flight is not in the cover mask, and its picture lay on the ground as a pale blur
    # (the "flooded" patch beside Riverlight, John 8 Dec). Away from the roads a solid white patch 4 m across or more
    # is a roof or a truck, not ground: it takes the ground round it.
    pale = ndimage.binary_opening((sat < 30) & (lum > 190), np.ones((16, 16), bool)) & ~lines(h, px / 2, 12.0)
    shade |= ndimage.binary_dilation(pale, iterations=6)
    del pale
    if shade.all():
        shade[:] = False
    idx = ndimage.distance_transform_edt(shade, return_distances=False, return_indices=True)
    cls = cls[idx[0], idx[1]]
    votes = np.stack([ndimage.uniform_filter((cls == c).astype("f4"), 7) for c in range(5)])
    cls = votes.argmax(axis=0).astype("u1")
    del votes
    # Open ground away from the roads (yards, parks, the cleared works land along the river at Northshore Hamilton)
    # has no clean surfaces to find, and broken concrete flips between asphalt and concrete on a few levels of
    # brightness: from the air that came out as camouflage streaks (Riverlight fly-in, 7 Dec). Out there only lawn
    # is worth naming, over a 5 m vote; everything else keeps the photo's own soft colour instead of being forced
    # into the palette. Near the roads (and in car parks, whose aisles count as roads) the 1.75 m vote stands.
    out_back = ~lines(h, px / 2, 12.0)
    if cover is not None:
        out_back &= ~big
    if out_back.any():
        votes = np.stack([ndimage.uniform_filter((cls == c).astype("f4"), 21) for c in range(5)])
        wide = votes.argmax(axis=0).astype("u1")
        cls = np.where(out_back, np.where(wide == GRASS, GRASS, OTHER), cls)
        del votes, wide
    cls[lines(h, px / 2, 0.0, 0.8)] = ASPHALT               # the carriageway itself: clear of cars and shadows
    seen = cls.copy()
    kerbs, laid = _lay_kerbs(cls, roads, bx0, by1, h / 1000.0, known=known, spots=hatch)
    # under the street trees the photo shows no ground, and the nearest lit ground is the road: but past the kerb
    # a Brisbane street has a nature strip, so shaded "asphalt" beside a road (not on it, not a side street) is grass
    road = (cls == ASPHALT) & ((seen != ASPHALT) | laid | lines(h, px / 2, 1.5))     # 'laid': inside the kerb line, whatever OSM says the width is
    strip = shade & (cls == ASPHALT) & ~road & lines(h, px / 2, 16.0) & ~lines(h, px / 2, 1.5)
    cls[strip] = GRASS
    if paved:
        kerbs = _paved(cls, kerbs, paved, bx0, by1, h / 1000.0)
    np.save(tag + "_kerbs.npy", kerbs)
    # Where the photo shows no ground (shadow, a roof, a tree crown) the colour comes from the lit ground round about,
    # weighed by distance. Taking the one nearest lit pixel instead drew fans and blobs many metres wide, and a
    # building's blurred picture lay on its own cleared site (Riverlight fly-in, John 8 Dec).
    lit = (~shade).astype("f4")
    fillc = a[idx[0], idx[1]].astype("f4")
    for sg in (40.0, 10.0):                                 # 10 m, then 2.5 m where there is lit ground that near
        den = ndimage.gaussian_filter(lit, sg, truncate=2.5)
        okd = den > 0.08
        for c in range(3):
            num = ndimage.gaussian_filter(a[..., c] * lit, sg, truncate=2.5)
            fillc[..., c] = np.where(okd, num / np.maximum(den, 1e-3), fillc[..., c])
        del den, okd
    soft = np.stack([ndimage.gaussian_filter(np.where(shade, fillc[..., c], a[..., c]), 3.0) for c in range(3)], axis=2)
    if out_back.any():                                      # open ground: the photo's colour over 2 m, so parked plant,
        wide = out_back & ~shade                            # ruts and puddles do not read as dark blotches from the air
        wl = ndimage.gaussian_filter(wide.astype("f4"), 8.0)
        for c in range(3):
            num = ndimage.gaussian_filter(np.where(wide, a[..., c], 0.0), 8.0)
            soft[..., c] = np.where(wide & (wl > 0.2), num / np.maximum(wl, 1e-3), soft[..., c])
        del wide, wl
    del lit, fillc
    out = soft.copy()                                       # 'other' keeps the photo's blurred colour
    for c in (CONCRETE, DRY):
        out[cls == c] = np.array(TONE[c], "f4")
    for c in (ASPHALT, GRASS):                              # these two are cut to a hard edge by the shader (edges.png)
        fill = ndimage.distance_transform_edt(cls == c, return_distances=False, return_indices=True)
        out[cls == c] = out[fill[0], fill[1]][cls == c]     # under them: the neighbouring surface, so the cut edge is clean
    out = np.stack([ndimage.gaussian_filter(out[..., c], 0.7) for c in range(3)], axis=2)
    Image.fromarray(np.clip(out, 0, 255).astype("u1")).save(tag + "_albedo.png")
    edges = np.zeros((h, h, 3), "u1")
    edges[..., 0] = np.clip(ndimage.gaussian_filter((cls == ASPHALT).astype("f4"), 1.0) * 255, 0, 255)
    edges[..., 1] = np.clip(ndimage.gaussian_filter((cls == GRASS).astype("f4"), 1.0) * 255, 0, 255)
    Image.fromarray(edges).save(tag + "_edges.png")
    share = {name: round(float((cls == c).mean()), 3) for name, c in (("asphalt", ASPHALT), ("concrete", CONCRETE), ("grass", GRASS), ("dry", DRY), ("other", OTHER))}
    doc = {"version": VERSION, "albedo": tag + "_albedo.png", "mask": tag + "_mask.png", "edges": tag + "_edges.png", "kerbs": tag + "_kerbs.npy", "shade": tag + "_shade.npy", "paint": paint, "bays": bays, "hatch": hatch, "share": share}
    doc["found"] = {"driveways": [list(d_) for d_ in DRIVEWAYS]}   # for a look, and for counting
    del DRIVEWAYS[:]
    json.dump(doc, open(meta, "w"))
    return doc
