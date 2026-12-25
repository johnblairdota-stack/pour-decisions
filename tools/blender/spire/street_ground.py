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
VERSION = 57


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
    lawn = Image.new("L", (hh, hh), 0)
    dr4 = ImageDraw.Draw(lawn)
    for p in paved:                                         # a third item marks road surface the photo reading lost ("asphalt"), a garden bed or verge ("grass"), or a park whose shaded turf read as road ("lawn": its concrete paths stay)
        (dr4 if len(p) > 2 and p[2] == "lawn" else dr if len(p) < 3 else dr3 if p[2] == "grass" else dr2).polygon([((x - bx0) * sc, (by1 - y) * sc) for x, y in p[0]], fill=255)
    m = np.asarray(m) > 0
    road = (np.asarray(road) > 0) & ~m
    cls[road] = ASPHALT
    cls[m] = CONCRETE
    cls[np.asarray(green) > 0] = GRASS
    cls[(np.asarray(lawn) > 0) & (cls != CONCRETE)] = GRASS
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


DEBUG_ARROWS = [] if os.environ.get("STREET_ARROW_DEBUG") else None    # every paint blob an arrow could be, for the answer-key tester


def _combs(paint, bays, skip=()):
    """Bay lines the contrast reader missed but the paint reader found (spot 4's tree-side row, 9 Dec critics): three or
    more paint pieces of a bay line's length lying side by side at a bay's width, ends level, make a row of bay lines."""
    from scipy.spatial import cKDTree
    cand = [i for i, q in enumerate(paint) if 1.8 <= q[2] <= 6.4 and q[3] <= 0.45 and i not in skip]     # hatch stripes and walkway bars are fatter
    if len(cand) < 3:
        return []
    P = np.array([[paint[i][0], paint[i][1]] for i in cand])
    H = np.array([paint[i][4] for i in cand])
    kd = cKDTree(P)
    nb = {k: [] for k in range(len(cand))}
    for a, b in kd.query_pairs(3.4):
        if abs((H[a] - H[b] + math.pi / 2) % math.pi - math.pi / 2) > 0.12:
            continue
        ux, uy = math.cos(H[a]), math.sin(H[a])
        dx, dy = P[b] - P[a]
        along, side = abs(dx * ux + dy * uy), abs(-dx * uy + dy * ux)
        if along < 1.6 and 2.2 <= side <= 2.95:            # a bay is 2.4-2.7 m wide; lanes side by side are 3 m and more apart
            nb[a].append(b)
            nb[b].append(a)
    seen, out = set(), []
    for k in range(len(cand)):                          # rows: pieces joined through their neighbours, 3 and up
        if k in seen or not nb[k]:
            continue
        grp, st = [], [k]
        seen.add(k)
        while st:
            u = st.pop()
            grp.append(u)
            for v in nb[u]:
                if v not in seen:
                    seen.add(v)
                    st.append(v)
        if len(grp) >= 4 or (len(grp) >= 3 and all(paint[cand[u]][2] >= 3.6 for u in grp)):    # a short piece needs a longer row
            out += grp
    bt = cKDTree(np.array([[b[0], b[1]] for b in bays])) if bays else None
    new = []
    for k in out:
        x, y, ln, wd, h = paint[cand[k]]
        if bt is None or bt.query((x, y))[0] > 1.0:
            new.append([round(x, 2), round(y, 2), round(min(ln, 5.6), 2), round(h, 3), 0])
    return new


def _kerbish(paint, a, bx0, by1, px, off=0.5):
    """A kerb lip, a garden edge or a footpath border reads as a white line, but paint has road on both sides of it.
    True for a piece with grass on one side only, or a surface 45 levels brighter or darker on one side (round 2
    critics: kerbs and garden edges traced as lines at 25 and 27). Sampled 0.5 m out, at three points along it."""
    if not paint:
        return np.zeros(0, bool)
    n = a.shape[0]
    P = np.array([q[:5] for q in paint], "f8")
    res = []
    for side in (-1, 1):
        cols = []
        for f in (-0.35, 0.0, 0.35):
            x = P[:, 0] + np.cos(P[:, 4]) * P[:, 2] * f - np.sin(P[:, 4]) * (P[:, 3] / 2 + off) * side
            y = P[:, 1] + np.sin(P[:, 4]) * P[:, 2] * f + np.cos(P[:, 4]) * (P[:, 3] / 2 + off) * side
            j = np.clip(((x - bx0) * px).astype(int), 0, n - 1)
            i = np.clip(((by1 - y) * px).astype(int), 0, n - 1)
            cols.append(a[i, j].astype("f4"))
        res.append(np.median(np.stack(cols), axis=0))

    def grass(c):
        return ((c[:, 1] > c[:, 0] * 1.03) & (c[:, 1] > c[:, 2] * 1.10)) | ((c[:, 1] > c[:, 2] * 1.22) & (c[:, 0] < c[:, 1] * 1.08) & (c.max(1) - c.min(1) >= 14))
    L_, R_ = res
    return (grass(L_) ^ grass(R_)) | (np.abs(L_.mean(1) - R_.mean(1)) > 45)


def _cells(m, px, wall=None):
    """Closed hatch sections (John, 9 Dec: "a closed hatch section leading into a turning lane", "many more closed
    hatch sections not marked"): a painted outline with stripes across it cuts the road inside into cells, each one
    walled by paint on every side. Three or more such cells side by side, parted by fat stripes, are one island. Bay
    lines do not close their bays at the aisle, turn lines are broken, and a thin-lined box holds far less paint.
    m: the paint mask at the photo's size; wall: grass, which closes a cell as paint does where the stripes run out
    to the verge (those islands need three fat stripes, since grass alone makes cells too).
    -> [(outline [[x, y]...], stripes [(cx, cy, length, width, angle)...])] in pixels."""
    from scipy import ndimage
    from scipy.spatial import ConvexHull
    f = 2
    h = (m.shape[0] // f) * f
    P = m[:h, :h].reshape(h // f, f, h // f, f).any(axis=(1, 3))
    s = px / f                                              # pixels a metre here
    P = ndimage.binary_closing(P, np.ones((3, 3), bool))
    grow = int(round(0.9 * s))                              # cells either side of one stripe (up to 1.8 m wide) join
    G_ = (wall[:h, :h].reshape(h // f, f, h // f, f).mean(axis=(1, 3)) > 0.5) if wall is not None else None
    out, boxes = [], []
    for W, need, fat in ((P, 2, 0.5),) + (((P | (wall[:h, :h].reshape(h // f, f, h // f, f).mean(axis=(1, 3)) > 0.5)), 3, 0.5),) * (wall is not None):
        holes = ndimage.binary_fill_holes(W) & ~W
        lab, cnt = ndimage.label(holes)
        if not cnt:
            continue
        area = np.bincount(lab.ravel(), minlength=cnt + 1) / (s * s)
        okc = (area >= 0.8) & (area <= 40.0)                 # a lane shut in by its lines, a stop line and a queue of cars is bigger,
        okc[0] = False
        for ci, cs in enumerate(ndimage.find_objects(lab)):  # and longer
            if okc[ci + 1] and max(cs[0].stop - cs[0].start, cs[1].stop - cs[1].start) > 14 * s:
                okc[ci + 1] = False
        cells = okc[lab]
        big, nb = ndimage.label(ndimage.binary_dilation(cells, iterations=grow))
        for i, sl in enumerate(ndimage.find_objects(big)):
            part = big[sl] == i + 1
            ids_ = np.unique(lab[sl][part & cells[sl]])
            if len(ids_) < 3:
                continue
            fat_ = 0.28 if np.median(area[ids_]) < 5.0 else fat     # a narrow median's chevrons are thin bars a metre apart; a bay is far bigger
            hull_m = ndimage.binary_erosion(ndimage.binary_fill_holes(part), iterations=max(grow - 2, 1))      # back to the painted edge
            paint = P[sl] & hull_m
            tot = float(hull_m.sum())
            if tot < 6 * s * s or tot > 900 * s * s or not 0.17 <= paint.sum() / tot <= 0.6:
                continue
            if G_ is not None and G_[sl][hull_m].mean() > 0.15:   # a hatched island is road inside: a planted median or a lawn corner is not
                continue
            inner = ndimage.binary_erosion(hull_m, iterations=int(round((0.25 if fat_ < fat else 0.5) * s)))       # the stripes: paint clear of the outline,
            y0_, x0_ = sl[0].start * f, sl[1].start * f                                  # measured at the photo's own size
            full = m[y0_:y0_ + inner.shape[0] * f, x0_:x0_ + inner.shape[1] * f] & np.kron(inner, np.ones((f, f), bool))[:m.shape[0] - y0_, :m.shape[1] - x0_]
            sl_, sn = ndimage.label(full, structure=np.ones((3, 3)))
            stripes = []
            for j, s2 in enumerate(ndimage.find_objects(sl_)):
                yy, xx = np.nonzero(sl_[s2] == j + 1)
                if len(yy) < (0.12 if fat_ < fat else 0.4) * px * px:
                    continue
                cx, cy = xx.mean(), yy.mean()
                dx, dy = xx - cx, yy - cy
                vec = np.linalg.eigh(np.array([[np.mean(dx * dx), np.mean(dx * dy)], [np.mean(dx * dy), np.mean(dy * dy)]]) + np.eye(2) / 12.0)[1][:, 1]
                t_, s_ = dx * vec[0] + dy * vec[1], -dx * vec[1] + dy * vec[0]
                ln, wd = (t_.max() - t_.min() + 1) / px + (0.5 if fat_ < fat else 1.0), (np.percentile(s_, 95) - np.percentile(s_, 5) + 1) / px   # + the half metre shaved off each end
                if fat_ <= wd <= 1.6 and ln >= 1.2 * wd and len(yy) > 0.35 * (ln - 1.0) * wd * px * px:      # a lane line is thinner, a white car wider, and paint fills its own box
                    stripes.append((cx + s2[1].start + x0_ + 0.5, cy + s2[0].start + y0_ + 0.5, ln, wd, math.atan2(vec[1], vec[0]) % math.pi))
            if len(stripes) < need:
                continue
            yy, xx = np.nonzero(hull_m)
            pts = np.stack([xx, yy], axis=1).astype("f8")
            try:
                hv = pts[ConvexHull(pts).vertices]
            except Exception:
                continue
            if tot < 0.6 * 0.5 * abs(np.dot(hv[:, 0], np.roll(hv[:, 1], 1)) - np.dot(hv[:, 1], np.roll(hv[:, 0], 1))):     # an island is a wedge or a lens, not an L or a ring
                continue
            c = ((pts[:, 0].mean() + sl[1].start) * f, (pts[:, 1].mean() + sl[0].start) * f)
            if any(b[0] < c[0] < b[2] and b[1] < c[1] < b[3] for b in boxes):          # the plain reading already has it
                continue
            out.append(([[float((x + sl[1].start + 0.5) * f), float((y + sl[0].start + 0.5) * f)] for x, y in hv], stripes))
        boxes = [(min(p[0] for p in o), min(p[1] for p in o), max(p[0] for p in o), max(p[1] for p in o)) for o, _ in out]
    return out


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
                if 0.8 <= ln <= 12.0 and 0.42 <= wd <= 1.15 and ln > 1.6 * wd and full > 0.6 and abs((a - math.pi * q / 12 + math.pi / 2) % math.pi - math.pi / 2) < 0.5:
                    found.append((cx + s2[1].start + sl[1].start - L, cy + s2[0].start + sl[0].start - L, ln, wd, a))
        if len(found) < 3:
            continue
        found.sort(key=lambda c: -c[2] * c[3])
        kept, cells = [], {}                                # cells: the kept stripes by 0.4 m square, so a rail yard's thousands of pieces are not all measured against each other
        for c in found:                                     # the same stripe comes out of several angles: keep its fullest reading
            gx, gy = int(c[0] // (0.4 * px)), int(c[1] // (0.4 * px))
            near_ = (k_ for u in (-1, 0, 1) for v in (-1, 0, 1) for k_ in cells.get((gx + u, gy + v), ()))
            if not any(math.hypot(c[0] - k_[0], c[1] - k_[1]) < 0.4 * px for k_ in near_):
                kept.append(c)
                cells.setdefault((gx, gy), []).append(c)
        # One blob of busy paint can hold several islands and walkways (a whole car park: John, 9 Dec). Stripes are
        # grouped first by which way they lie and then by nearness, so each island is worked out on its own: another
        # island's stripes, or the bay lines beside it, do not fall between its own when they are put in order.
        K = np.array(kept)
        from scipy.spatial import cKDTree
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        taken, groups = set(), []
        for q0 in range(12):
            idx = np.nonzero(np.abs((K[:, 4] - math.pi * q0 / 12 + math.pi / 2) % math.pi - math.pi / 2) < 0.27)[0]
            if len(idx) < 3:
                continue
            pr = cKDTree(K[idx, :2]).query_pairs(3.0 * px, output_type="ndarray")
            if not len(pr):
                continue
            ncl, cl = connected_components(coo_matrix((np.ones(len(pr)), (pr[:, 0], pr[:, 1])), shape=(len(idx), len(idx))), directed=False)
            groups += [idx[cl == ci] for ci in range(ncl) if (cl == ci).sum() >= 3]
        for comp in groups:
          comp = np.array([i for i in comp if i not in taken])
          if len(comp) < 3:
            continue
          A = K[comp]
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
                          and abs(su[j] - su[j - 1]) < max(0.45 * min(S[j, 2], S[j - 1, 2]), 1.6 * g) and max(S[j, 2], S[j - 1, 2]) < 1.6 * min(S[j, 2], S[j - 1, 2]) and (len(run) < 2 or abs(g - (sn[run[-1]] - sn[run[-2]])) < 0.35)):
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
                          if min(abs(d - gap), abs(d - 2 * gap)) < 0.3 and abs(su[j] - su[e]) < max(0.6 * S[e, 2], 1.6 * gap) * max(1.0, d / gap) and S[j, 2] < 1.8 * S[e, 2]:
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
                  if len(prof) < 8 or np.percentile(prof, 85) < 165 or np.percentile(prof, 85) - np.percentile(prof, 15) < (28 if np.percentile(prof, 15) >= 160 else 50):     # on a pale slab white stripes stand only ~35 above it (spots 5, 12)
                      continue
                  used[sel[run]] = True
                  out.append([[float(v) for v in r_] for r_ in R])
          taken.update(comp[used].tolist())
    return out


def _fine(lum, rb, px, ok, road=None):
    """Fine stripe rows, read where plain line reading cannot: thin stripes side by side at a 0.4-1.0 m spacing.
    - Yellow hatched boxes (the shared space beside a disabled bay, a car park's no-stand box): one way, over 2.5 m2,
      and yellower than the tile's white paint. The photo washes yellow out to near white, so the colour is weighed
      against white paint in the same photo, not on its own.
    - Platform bars (the comb of short white bars along the ramp of a raised platform or threshold): a white row 2.5 m
      long or more and under 1.6 m across, on a road (in car parks and on footpaths the same test finds bay ends and tactile paving).
    Measured on the 30-spot answer key (11 Dec).
    -> (yellow boxes, bar rows), each [(stripes [[x0, y0, x1, y1] px], outline [[x, y] px])]"""
    from scipy import ndimage
    k = int(round(0.9 * px)) | 1
    strp = (lum - ndimage.grey_opening(lum, size=(k, k))) > 25
    wh = strp & (lum > 170)
    if wh.sum() < 500:
        return [], []
    wref = float(np.median(rb[wh]))
    c = int(px)
    h = lum.shape[0] // c
    res = ([], [])
    # cheap first cut: fine stripes cross a line of pixels over and over (1.3+ times a metre along rows or columns)
    hs = h * c
    tx = np.pad(strp[:hs, 1:hs] != strp[:hs, :hs - 1], ((0, 0), (0, 1))).reshape(h, c, h, c).sum(axis=(1, 3)) / float(c)
    ty = np.pad(strp[1:hs, :hs] != strp[:hs - 1, :hs], ((0, 1), (0, 0))).reshape(h, c, h, c).sum(axis=(1, 3)) / float(c)
    dn = ndimage.uniform_filter(strp[:hs, :hs].reshape(h, c, h, c).mean(axis=(1, 3)), 2)
    busy = (np.maximum(ndimage.uniform_filter(tx, 2), ndimage.uniform_filter(ty, 2)) > 1.3) & (dn > 0.2) & (dn < 0.75)
    del dn
    del tx, ty
    okr_ = ok & road if road is not None else ok
    for kind, okk, along, pmax in ((0, ok, 1.2, 1.0), (1, okr_, 0.6, 0.9)):
        sel = strp & okk & ((rb > wref + 10) if kind == 0 else (rb < wref + 8))
        cell = (sel[:h * c, :h * c].reshape(h, c, h, c).mean(axis=(1, 3)) > (0.12 if kind == 0 else 0.2)) & busy
        seed = cell
        cell = ndimage.binary_dilation(cell, iterations=3)
        lab, _ = ndimage.label(cell)
        wins = []
        for sl in ndimage.find_objects(lab):                # a big area is read in 40 m pieces that overlap by 6 m
            if (sl[0].stop - sl[0].start) * (sl[1].stop - sl[1].start) < 9:
                continue
            for a0 in range(sl[0].start, max(sl[0].stop - 6, sl[0].start + 1), 34):
                for b0 in range(sl[1].start, max(sl[1].stop - 6, sl[1].start + 1), 34):
                    if seed[a0:min(a0 + 40, sl[0].stop), b0:min(b0 + 40, sl[1].stop)].sum() >= 3:     # a piece with next to nothing in it is skipped
                        wins.append((a0, min(a0 + 40, sl[0].stop), b0, min(b0 + 40, sl[1].stop)))
        out = res[kind]
        na = max(int(along * px), 2)
        for a0, a1, b0, b1 in wins:
            r0, c0 = a0 * c, b0 * c
            L = lum[r0:a1 * c, c0:b1 * c]
            hat = L - ndimage.grey_opening(L, size=(k, k))
            best = np.zeros(L.shape, "f4")
            for th in range(0, 180, 15):
                r = ndimage.rotate(hat, th, reshape=True, order=1)
                sm = ndimage.uniform_filter1d(r, na, axis=0)        # along the stripes
                mu = ndimage.uniform_filter1d(sm, int(1.0 * px), axis=1)
                on = (sm > mu + 6) & (sm > 14)
                amp = ndimage.maximum_filter1d(sm, int(1.0 * px), axis=1) - ndimage.minimum_filter1d(sm, int(1.0 * px), axis=1)
                rise = np.pad((on[:, 1:] & ~on[:, :-1]).astype("f4"), ((0, 0), (1, 0)))
                cnt = ndimage.uniform_filter1d(rise, int(3 * px), axis=1) * int(3 * px)
                fill = ndimage.uniform_filter1d(on.astype("f4"), int(3 * px), axis=1)
                okr = (cnt >= 3.0 / pmax) & (fill > 0.2) & (fill < 0.6) & (amp > (20 if kind == 0 else 25))
                okr = ndimage.uniform_filter1d(okr.astype("f4"), int(1.5 * px) if kind == 0 else na, axis=0) > 0.8     # and it holds along them
                back = ndimage.rotate(okr.astype("f4"), -th, reshape=True, order=0)
                y0, x0 = (back.shape[0] - L.shape[0]) // 2, (back.shape[1] - L.shape[1]) // 2
                best = np.maximum(best, back[y0:y0 + L.shape[0], x0:x0 + L.shape[1]])
            lb2, _ = ndimage.label(best > 0.5)
            for j, s2 in enumerate(ndimage.find_objects(lb2)):
                comp = lb2[s2] == j + 1
                area = comp.sum() / px / px
                if not (2.5 if kind == 0 else 1.5) <= area <= 80:
                    continue
                g0, g1 = r0 + s2[0].start, c0 + s2[1].start
                win = (slice(g0, g0 + comp.shape[0]), slice(g1, g1 + comp.shape[1]))
                mm = comp & strp[win]
                if mm.sum() < 5 or okk[win][comp].mean() < 0.7:
                    continue
                tint = float(np.median(rb[win][mm])) - wref
                if (kind == 0 and tint < 13) or (kind == 1 and tint > 8):
                    continue
                yy, xx = np.nonzero(comp)
                if kind == 1:                               # a row of bars: long and narrow
                    ev = np.linalg.eigvalsh(np.cov(np.stack([xx - xx.mean(), yy - yy.mean()])) + np.eye(2) * 1e-3)
                    if 4 * math.sqrt(ev[1]) / px < 2.5 or 4 * math.sqrt(ev[0]) / px > 1.6:
                        continue
                # the stripes themselves: way, spacing and phase from the paint seen across them (a Fourier scan), each
                # one as long as the row is there (thin stripes 2 px apart run into each other, so they cannot be cut out one by one)
                hv = hat[s2][comp]
                hv = (hv - hv.mean()) / (hv.std() + 1e-6)
                best_ = None
                for phi in np.radians(np.arange(0, 180, 5)):
                    sv = xx * math.cos(phi) + yy * math.sin(phi)
                    for per in np.arange(0.4 * px, pmax * px + 0.01, 0.25):
                        w_ = 2 * math.pi / per
                        cs, sn = float((hv * np.cos(w_ * sv)).mean()), float((hv * np.sin(w_ * sv)).mean())
                        if best_ is None or math.hypot(cs, sn) > best_[0]:
                            best_ = (math.hypot(cs, sn), per, math.atan2(sn, cs) / w_ % per, phi)
                sc_, per, ph, phi = best_
                if sc_ < 0.3:
                    continue
                sv = xx * math.cos(phi) + yy * math.sin(phi)
                tv = -xx * math.sin(phi) + yy * math.cos(phi)
                st = []
                cph, sph = math.cos(phi), math.sin(phi)
                for sk in np.arange(ph + math.floor((sv.min() - ph) / per) * per, sv.max() + per, per):
                    on_ = np.abs(sv - sk) < 1.0
                    if on_.sum() < 0.5 * px:
                        continue
                    t0_, t1_ = tv[on_].min(), tv[on_].max()
                    if t1_ - t0_ < (0.8 if kind == 0 else 0.4) * px:
                        continue
                    st.append([g1 + sk * cph - t0_ * sph + 0.5, g0 + sk * sph + t0_ * cph + 0.5, g1 + sk * cph - t1_ * sph + 0.5, g0 + sk * sph + t1_ * cph + 0.5])
                if len(st) < 3:
                    continue
                try:
                    from scipy.spatial import ConvexHull
                    P = np.stack([xx + g1 + 0.5, yy + g0 + 0.5], axis=1)
                    cen = P.mean(axis=0)
                    if not any(math.dist(cen, np.mean(o_, axis=0)) < 2.0 * px for _, o_ in out):     # read twice where pieces overlap
                        out.append((st, P[ConvexHull(P).vertices].tolist()))
                except Exception:
                    pass
    return res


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

    def stroke(n_, ang):
        fp = np.zeros((n_ | 1, n_ | 1), bool)
        for r in np.linspace(-(n_ // 2), n_ // 2, 2 * n_):
            fp[int(round(n_ // 2 + r * math.sin(ang))), int(round(n_ // 2 + r * math.cos(ang)))] = True
        return fp

    pieces = [(None, i + 1, sl) for i, sl in enumerate(ndimage.find_objects(lab))]
    while pieces:
        mk, i, sl = pieces.pop()
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if max(h, w) < 1.8 * px:
            continue
        if mk is None:
            mk = lab[sl] == i
            if max(h, w) >= 15 * px:
                # Lines run together by the rough texture of pale concrete (a works yard, spot 7) or by stored goods:
                # keep only what stays under a straight 2.5 m stroke at one angle or another, and read the pieces again
                ln_ = np.zeros(mk.shape, bool)
                fat = ndimage.binary_dilation(mk)                   # a line one pixel wide only half lines up with the stroke
                for q in range(18):
                    ln_ |= ndimage.binary_opening(fat, stroke(int(2.5 * px), math.pi * q / 18))
                ln_ &= mk
                lb_, _ = ndimage.label(ln_, structure=np.ones((3, 3)))
                pieces += [(lb_[s2] == j + 1, j + 1, (slice(s2[0].start + sl[0].start, s2[0].stop + sl[0].start), slice(s2[1].start + sl[1].start, s2[1].stop + sl[1].start)))
                           for j, s2 in enumerate(ndimage.find_objects(lb_))]
                continue
        if max(h, w) > 7.5 * px:
            if max(h, w) < 90 * px and min(h, w) > 4 * px:
                combs.append((mk, sl))                      # lines joined up: a double row on its spine line, perhaps
            continue
        yy, xx = np.nonzero(mk)
        c = line(yy, xx, sl[1].start, sl[0].start, 6.5)
        if c:
            cand.append(c + (0.0,))
    # A double row is one comb: every bay line crosses the spine line down the middle. Opening the comb with a short
    # straight stroke at each angle in turn keeps only the strokes that run that way, so the teeth come apart from the
    # spine. A tooth 7 to 11.5 m long is two bay lines end to end: each half is noted with its closed (spine) end.
    L = int(round(1.5 * px))
    for mk, sl in combs:
        piece = np.pad(mk, L)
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
            # or a grid of single rows, each bay shut at both ends by a row line (a works yard on pale concrete,
            # spot 7): four bay-length teeth one way will do; the row test below still wants them evenly spaced
            mid = [k for k in kept if 3.5 <= k[2] <= 6.5]
            hd0 = max((k[3] for k in mid), key=lambda a: sum(near(a, k[3]) for k in mid), default=0.0)
            if sum(near(hd0, k[3]) for k in mid) < 4:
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


def prepare(photo, key, roads, cache, cover=None, known=None, paved=None, roofs=None, rails=None):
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
    # Yellow paint (a car park's walkways and hatched boxes, John 9 Dec) counts as paint too: red and green high, blue low
    yellow = (a[..., 0] - a[..., 2] > 45) & (np.abs(a[..., 0] - a[..., 1]) < 40) & (lum > 120)
    grassy = ndimage.uniform_filter((((a[..., 1] > a[..., 0] * 1.03) & (a[..., 1] > a[..., 2] * 1.10)) | ((a[..., 1] > a[..., 2] * 1.22) & (a[..., 0] < a[..., 1] * 1.08) & (sat >= 14))).astype("f4"), int(px)) > 0.5
    yel4s = yellow.reshape(n // 4, 4, n // 4, 4).any(axis=(1, 3))      # strong yellow only: pale yellow alone also takes in warm gravel and concrete
    yel4 = (yellow | ((a[..., 0] - a[..., 2] > 26) & (np.abs(a[..., 0] - a[..., 1]) < 25) & (lum > 120))).reshape(n // 4, 4, n // 4, 4).any(axis=(1, 3))     # worn yellow paint is pale: about (204, 200, 170)
    # Coloured road surface: a red threshold or raised platform, a green bikeway (John 9 Dec: "bikeway", "coloured
    # surface for driveway", "a large elevated speed bump with a coloured finish, not a hatched section"). A surface,
    # not paint: found on the roads only (a red roof is not one), 10 m2 and up.
    c4 = a.reshape(n // 4, 4, n // 4, 4, 3).mean(axis=(1, 3))
    l4 = c4.mean(axis=2)
    onroad = lines(n // 4, px / 4, 6.0)                     # main roads are mapped narrower than they are
    wide4 = lines(n // 4, px / 4, 24.0)
    grey4 = ndimage.uniform_filter(((c4.max(axis=2) - c4.min(axis=2)) < 30).astype("f4"), int(8 * px / 4))     # share of plain grey ground within 4 m
    if cover is not None:
        onroad &= ~np.kron(cover, np.ones((n // 4 // cover.shape[0],) * 2, bool))
        wide4 &= ~np.kron(ndimage.uniform_filter(cover.astype("f4"), 9) > 0.7, np.ones((n // 4 // cover.shape[0],) * 2, bool))    # a green roof is no bikeway (mostly covered for 9 m round: a roof, not a crown over the path)
    if roofs is not None:
        wide4 &= ~np.kron(ndimage.binary_dilation(roofs, iterations=2), np.ones((n // 4 // roofs.shape[0],) * 2, bool))
    tint = {"red": (c4[..., 0] > 1.1 * c4[..., 1]) & (c4[..., 0] > 1.2 * c4[..., 2]) & (c4[..., 0] - c4[..., 2] > 20) & (l4 > 45),         # measured off the photo: a red platform is about (99, 80, 74),
            "green": (c4[..., 1] > 1.07 * c4[..., 0]) & (c4[..., 2] > 0.85 * c4[..., 1]) & (c4[..., 2] < 1.08 * c4[..., 1]) & (c4[..., 1] - c4[..., 0] > 9) & (l4 > 45)}   # a bikeway (106, 120, 121) or (85, 114, 105)
    coloured, redm, red0 = [], None, None
    for kind_, tm in tint.items():
        tm = ndimage.binary_opening(ndimage.binary_closing(tm & (onroad if kind_ == "red" else wide4), np.ones((5, 5), bool)), np.ones((3, 3), bool))   # a bikeway can run on its own path beside the road     # white bars and symbols on it do not cut it up
        lb_, _ = ndimage.label(tm)
        for i_, sl_ in enumerate(ndimage.find_objects(lb_)):
            yy_, xx_ = np.nonzero(lb_[sl_] == i_ + 1)
            if len(yy_) < 10 * (px / 4) ** 2 or grey4[sl_][lb_[sl_] == i_ + 1].mean() < 0.3:     # bare earth beside a road has no grey road round it
                lb_[sl_][lb_[sl_] == i_ + 1] = 0
                continue
            try:
                from scipy.spatial import ConvexHull
                pts_ = np.stack([xx_ + sl_[1].start + 0.5, yy_ + sl_[0].start + 0.5], axis=1) * 4.0
                coloured.append({"kind": kind_, "area": round(len(yy_) / (px / 4) ** 2, 1), "poly": [[round(bx0 + x / px, 2), round(by1 - y / px, 2)] for x, y in pts_[ConvexHull(pts_).vertices]]})
            except Exception:
                pass
        if kind_ == "red":
            red0 = lb_ > 0
            redm = ndimage.binary_dilation(red0, iterations=int(3 * px / 4))
    rb16 = (a[..., 0] - a[..., 2]).astype("i2")
    del a, c4, l4, tint, onroad, grey4, wide4
    sat = np.where(yellow, 0.0, sat)
    k = int(round(1.4 * px)) | 1                            # paint is narrower than 1.4 m; cars and roofs are not
    hat = lum - ndimage.grey_opening(lum, size=(k, k))
    base = ndimage.uniform_filter(lum, int(6 * px))
    # Sealed ground anywhere, not only along the mapped roads: a car park is painted too (John 9 Dec: whole car parks
    # had no lines). Grey, and not under a roof or a crown the LiDAR knows.
    yard = ndimage.uniform_filter((sat < 40).astype("f4"), int(3 * px)) > 0.6
    if cover is not None:
        yard &= ~np.kron(ndimage.binary_dilation(cover, iterations=3), np.ones((n // cover.shape[0],) * 2, bool))
    if roofs is not None:                                   # nor on a roof the model knows and the LiDAR does not (solar panels and roof gear read as lines)
        yard &= ~np.kron(ndimage.binary_dilation(roofs, iterations=2), np.ones((n // roofs.shape[0],) * 2, bool))
    if rails:                                               # nor along the railway: sleepers are not paint (round 2 critics, spots 9, 13, 30)
        rl_ = Image.new("L", (n // 4, n // 4), 0)
        for w in rails:
            ImageDraw.Draw(rl_).line([((x - bx0) * px / 4, (by1 - y) * px / 4) for x, y in w["pts"]], fill=255, width=int(10 * px / 4))
        yard &= ~np.kron(np.asarray(rl_) > 0, np.ones((4, 4), bool))
        del rl_
    band4 = lines(n // 4, px / 4, 22.0)
    yboxes, ramps = _fine(lum, rb16, px, (yard | lines(n, px, 8.0)) & ~grassy, lines(n, px, 4.0))
    del rb16
    # On a pale slab white paint stands out less (John 9 Dec: "almost white grey concrete slab with white lines on it"):
    # the bar comes down as the ground gets brighter.
    bar = np.clip(34.0 - 0.25 * (base - 120.0), 13.0, 34.0)
    m = (hat > bar) & (lum > base + 0.75 * bar) & (lum > 125) & (sat < 48) & (lines(n, px, 22.0) | yard)     # 11 m past the mapped width: lay() keeps only what lies inside the kerbs
    # A white or silver car is a solid pale box 1.6 m wide or more; its edges and windscreen read as paint on almost
    # every sheet of round 2. Paint is never that wide.
    hc = n // 2
    pale = ((lum > base + 30) & (sat < 55)).reshape(hc, 2, hc, 2).mean(axis=(1, 3)) > 0.5
    pale = ndimage.binary_opening(pale, np.ones((int(1.6 * px / 2),) * 2, bool))
    lb_, _ = ndimage.label(pale)
    for i_, sl_ in enumerate(ndimage.find_objects(lb_)):
        a_ = float((lb_[sl_] == i_ + 1).sum()) / (px / 2) ** 2
        if not (3.0 <= a_ <= 18.0 and max(sl_[0].stop - sl_[0].start, sl_[1].stop - sl_[1].start) <= 7.0 * px / 2):
            lb_[sl_][lb_[sl_] == i_ + 1] = 0
    m &= ~np.kron(ndimage.binary_dilation(lb_ > 0, iterations=int(0.6 * px / 2)), np.ones((2, 2), bool))
    del pale, lb_
    bays = _bays(lum, sat, px)                              # parking bay lines, read by local contrast (building shade hides them from the reading above)
    if cover is not None:                                   # a pale seam on a roof is no bay line (LiDAR knows the roofs)
        roof = ndimage.uniform_filter(cover.astype("f4"), 9) > 0.7        # mostly covered for 9 m around: a roof, not a parked car
        bays = [b for b in bays if not roof[min(int(b[1] / px), cover.shape[0] - 1), min(int(b[0] / px), cover.shape[1] - 1)]]
    hatch = _hatch(lum, sat, px, lines(n, px, 8.0) | yard, cover)   # hatched-out spots: fat stripes side by side (lay() would square them to the road)
    nfine = len(hatch)
    rf5 = ndimage.uniform_filter(cover.astype("f4"), 5) > 0.4 if cover is not None else None
    # Closed hatch sections, by the cells their stripes cut the road into. Where the stripe readings found the same
    # island, the fuller set of stripes stays and the island takes the cells' outline.
    isles = {}
    for ol, st in _cells(m, px, grassy):
        bx_ = (min(p_[0] for p_ in ol), min(p_[1] for p_ in ol), max(p_[0] for p_ in ol), max(p_[1] for p_ in ol))
        if rf5 is not None and rf5[min(int((bx_[1] + bx_[3]) / 2 / px), rf5.shape[0] - 1), min(int((bx_[0] + bx_[2]) / 2 / px), rf5.shape[1] - 1)]:
            continue
        same = [gi for gi, sp in enumerate(hatch) if bx_[0] < sum(q[0] for q in sp) / len(sp) < bx_[2] and bx_[1] < sum(q[1] for q in sp) / len(sp) < bx_[3]]
        best = max(same, key=lambda gi: len(hatch[gi])) if same else None
        if best is not None and len(hatch[best]) >= len(st):
            st = hatch[best]
        for gi in sorted(same, reverse=True):
            del hatch[gi]
            isles = {(k_ - 1 if k_ > gi else k_): v_ for k_, v_ in isles.items() if k_ != gi}
            nfine -= gi < nfine
        isles[len(hatch)] = ol
        hatch.append(list(st))
    del hat, base, lum, sat, bar, yard, yellow, grassy
    lab, cnt = ndimage.label(m, structure=np.ones((3, 3)))
    rects, rest, arrows = [], [], []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        yy, xx = np.nonzero(lab[sl] == i + 1)
        if len(yy) < 5:
            continue
        if DEBUG_ARROWS is not None and 0.2 * px * px <= len(yy) <= 8 * px * px:
            DEBUG_ARROWS.append([round(bx0 + (xx.mean() + sl[1].start + 0.5) / px, 2), round(by1 - (yy.mean() + sl[0].start + 0.5) / px, 2), round(len(yy) / px / px, 2)])
        if 0.35 * px * px <= len(yy) <= 4.5 * px * px:      # an arrow: a shaft with a head wider than it at one end, or a bent turn arrow
            dx, dy = xx - xx.mean(), yy - yy.mean()
            vec = np.linalg.eigh(np.array([[np.mean(dx * dx), np.mean(dx * dy)], [np.mean(dx * dy), np.mean(dy * dy)]]) + np.eye(2) / 12.0)[1]
            t_, s_ = dx * vec[0, 1] + dy * vec[1, 1], -dx * vec[1, 1] + dy * vec[0, 1]
            ln_, wd_ = (t_.max() - t_.min() + 1) / px, (s_.max() - s_.min() + 1) / px
            if 1.8 <= ln_ <= 9.0 and 0.45 <= wd_ <= 2.4:
                tb = np.clip(((t_ - t_.min()) / (t_.max() - t_.min() + 1e-6) * 6).astype(int), 0, 5)      # width in six slices along it
                wsl = np.array([(s_[tb == q].max() - s_[tb == q].min() + 1) / px if (tb == q).any() else 0.0 for q in range(6)])
                shaft, head_ = np.median(wsl), max(wsl[:2].max(), wsl[4:].max())
                fill_ = len(yy) / (ln_ * wd_ * px * px)
                straight = shaft <= 0.55 and head_ >= max(0.6, 1.5 * shaft) and head_ - shaft >= 0.25 and wd_ <= 1.3 and abs(wsl[:2].max() - wsl[4:].max()) > 0.25
                if straight:                                # the head is a triangle: it narrows to a point at the end. A lane line
                    tb2 = np.clip(((t_ - t_.min()) / (t_.max() - t_.min() + 1e-6) * 12).astype(int), 0, 11)    # meeting a stop line
                    w12 = np.array([(s_[tb2 == q].max() - s_[tb2 == q].min() + 1) / px if (tb2 == q).any() else 0.0 for q in range(12)])   # or a kerb
                    hd = w12 if wsl[4:].max() > wsl[:2].max() else w12[::-1]     # return ends in a bar as wide as it gets (9 Dec critics)
                    straight = hd[11] < 0.75 * hd[8:11].max() and hd[11] < 0.75 * head_
                turn = 0.9 <= wd_ and 2.2 <= ln_ <= 6.5 and 0.18 <= fill_ <= 0.53 and len(yy) >= 0.7 * px * px and shaft <= 1.0     # a straight-and-turn arrow's slices are wide
                if DEBUG_ARROWS is not None:
                    DEBUG_ARROWS[-1] += [round(ln_, 2), round(wd_, 2), round(float(shaft), 2), round(float(head_), 2), round(float(fill_), 2), bool(straight), bool(turn)]
                # Sizes measured against the 30-spot answer key (10 Dec): a road's straight arrow is about 6 m by 0.8 m and a
                # turn arrow 3.4-5.4 m by 1.2-1.5 m. Everything the shape tests passed outside those sizes was false
                # (an L where a lane line meets a stop line, crossing dashes, a kerb corner), bar the short car park arrows.
                if not straight and not turn and 5.4 <= ln_ <= 6.6 and 0.6 <= wd_ <= 0.9 and shaft <= 0.55 and head_ >= 1.3 * shaft and 0.45 <= fill_ <= 0.7:
                    straight = True                 # a full-size arrow whose head the photo blurs (car park 1)
                if straight and not (5.4 <= ln_ <= 6.6 and 0.6 <= wd_ <= 0.9):
                    straight = False
                    turn = False
                    if ln_ <= 3.2:
                        straight = None             # short: an aisle arrow, tested between bay rows below
                if turn and not (3.3 <= ln_ <= 5.6 and 1.18 <= wd_ <= 1.5 or 5.4 <= ln_ <= 6.2 and 1.5 < wd_ <= 1.8 and fill_ <= 0.45):    # the second: straight and turn in one
                    if 2.2 <= ln_ <= 3.0 and 1.15 <= wd_ <= 2.0 and len(yy) >= 1.2 * px * px:
                        straight = None             # a car park's short turn arrow, tested like the aisle arrows
                    turn = False
                small = straight is None or not straight and not turn and head_ >= 0.95 * shaft and 0.4 <= fill_ <= 0.72 and (
                    1.8 <= ln_ <= 2.8 and 0.55 <= wd_ <= 1.0 or 3.6 <= ln_ <= 4.4 and 0.65 <= wd_ <= 0.85)      # car park arrows come 2.3 m and 4 m long; at 12.5 cm the head of a 2 m one is a blur and a two-headed one is thin
                if straight or turn or small:               # small: a car park's short aisle arrow, its head blurred at 12.5 cm;
                    way = 1.0 if wsl[4:].max() > wsl[:2].max() else -1.0       # the head end
                    hq = tb == (5 if way > 0 else 0)                # which way a turn arrow bends: its head end sits off to that side
                    hu = (-vec[1, 1] * way, vec[0, 1] * way)        # the heading in map axes (north up)
                    hx_, hy_ = float(dx[hq].mean()), -float(dy[hq].mean())
                    side = 1 if hu[0] * hy_ - hu[1] * hx_ > 0 else -1     # +1: bends left
                    arrows.append([round(bx0 + (xx.mean() + sl[1].start + 0.5) / px, 2), round(by1 - (yy.mean() + sl[0].start + 0.5) / px, 2), round(ln_, 2), round(wd_, 2),
                                   round(math.atan2(-vec[1, 1] * way, vec[0, 1] * way), 3), "straight" if straight else "turn" if turn else "aisle", side])
        _split(xx + sl[1].start + 0.5, yy + sl[0].start + 0.5, rects, rest, 1.0 / px)
    paint = []
    isyel = []
    for cx, cy, ln, wd, h in rects:                         # pixel frame (y down) to local metres (y up)
        paint.append([round(bx0 + cx / px, 2), round(by1 - cy / px, 2), round(ln, 2), round(min(max(wd, 0.1), 0.6), 2), round(-h, 3)])
        isyel.append(bool(yel4[min(int(cy / 4), n // 4 - 1), min(int(cx / 4), n // 4 - 1)]))
    kb_ = _kerbish(paint, np.asarray(im), bx0, by1, px)    # kerbs and garden edges go; a yellow line beside the kerb stays
    keep_ = [not k_ or y_ for k_, y_ in zip(kb_, isyel)]
    paint = [q for q, k_ in zip(paint, keep_) if k_]
    isyel = [v for v, k_ in zip(isyel, keep_) if k_]
    del kb_, keep_
    # A speed bump in a car park is a row of short yellow blocks straight across the aisle (John 9 Dec: "speed bumps
    # as seen"): four or more short yellow marks in one line, 2.5 to 9 m end to end. It is a bump, not lines.
    bumps = []
    yi = [i for i, q in enumerate(paint) if isyel[i] and 0.3 <= q[2] <= 1.6 and yel4s[min(max(int((by1 - q[1]) * px / 4), 0), n // 4 - 1), min(max(int((q[0] - bx0) * px / 4), 0), n // 4 - 1)]]
    if len(yi) >= 4:
        from scipy.spatial import cKDTree
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        Yp = np.array([paint[i][:2] for i in yi])
        pr = cKDTree(Yp).query_pairs(1.7, output_type="ndarray")
        if len(pr):
            ncl, cl = connected_components(coo_matrix((np.ones(len(pr)), (pr[:, 0], pr[:, 1])), shape=(len(yi), len(yi))), directed=False)
            gone = set()
            for ci in range(ncl):
                mem = np.nonzero(cl == ci)[0]
                if len(mem) < 4:
                    continue
                d_ = Yp[mem] - Yp[mem].mean(axis=0)
                w_, v_ = np.linalg.eigh(d_.T @ d_ / len(mem))
                t_ = d_ @ v_[:, 1]
                if math.sqrt(max(w_[0], 0.0)) < 0.35 and 2.5 <= t_.max() - t_.min() <= 9.0:
                    c_ = Yp[mem].mean(axis=0)
                    bumps.append([round(float(c_[0] + v_[0, 1] * t_.min()), 2), round(float(c_[1] + v_[1, 1] * t_.min()), 2), round(float(c_[0] + v_[0, 1] * t_.max()), 2), round(float(c_[1] + v_[1, 1] * t_.max()), 2),
                                  round(float(min(max(np.median([paint[yi[k_]][2] for k_ in mem]), 0.3), 1.2)), 2)])
                    gone |= {yi[k_] for k_ in mem}
            isyel = [v for i, v in enumerate(isyel) if i not in gone]
            paint = [q for i, q in enumerate(paint) if i not in gone]
    redo = [p[0] for p in (paved or []) if len(p) > 2 and p[2] == "repaint"]      # marks noted by hand replace the photo's reading here
    def inside(r, x, y):
        c = False
        for (ax, ay), (bx_, by_) in zip(r, r[1:] + r[:1]):
            if (ay > y) != (by_ > y) and x < ax + (bx_ - ax) * (y - ay) / (by_ - ay):
                c = not c
        return c
    if redo:
        isyel = [v for q, v in zip(paint, isyel) if not any(inside(r, q[0], q[1]) for r in redo)]
        paint = [q for q in paint if not any(inside(r, q[0], q[1]) for r in redo)]
    bays = [[round(bx0 + b[0] / px, 2), round(by1 - b[1] / px, 2), round(b[2], 2), round(-b[3], 3), int(b[4])] for b in bays]
    # Away from the roads a short scrap of "paint" with no bay line beside it is gravel, stored goods or a kerb chip
    # (round 2 critics: stray marks on 25 of 30 sheets). Out there a mark stays if it is 2.5 m long or part of a row.
    if paint:
        from scipy.spatial import cKDTree
        bt_ = cKDTree(np.array([[b[0], b[1]] for b in bays])) if bays else None
        keep_ = [bool(band4[min(max(int((by1 - q[1]) * px / 4), 0), n // 4 - 1), min(max(int((q[0] - bx0) * px / 4), 0), n // 4 - 1)]) or q[2] >= 2.5
                 or (bt_ is not None and bt_.query(q[:2])[0] < 3.0) for q in paint]
        isyel = [v for v, k_ in zip(isyel, keep_) if k_]
        paint = [q for q, k_ in zip(paint, keep_) if k_]
    boxes = []                                              # a hatched spot is laid stripe by stripe: its rough marks go
    wipe_i = Image.new("L", (n, n), 0)                      # an island with a known outline: only what lies inside it
    for si, sp in enumerate(hatch):
        if si in isles:
            cq = (sum(p_[0] for p_ in isles[si]) / len(isles[si]), sum(p_[1] for p_ in isles[si]) / len(isles[si]))
            ImageDraw.Draw(wipe_i).polygon([(x + (x - cq[0]) / (math.hypot(x - cq[0], y - cq[1]) + 1e-9) * 0.4 * px, y + (y - cq[1]) / (math.hypot(x - cq[0], y - cq[1]) + 1e-9) * 0.4 * px) for x, y in isles[si]], fill=255)
            continue
        xs, ys, r = [bx0 + q[0] / px for q in sp], [by1 - q[1] / px for q in sp], max(q[2] for q in sp) / 2 + 0.3
        boxes.append((min(xs) - r, min(ys) - r, max(xs) + r, max(ys) + r))
    wipe_i = np.asarray(wipe_i) > 0
    isyel = [v for q, v in zip(paint, isyel) if not any(b[0] < q[0] < b[2] and b[1] < q[1] < b[3] for b in boxes) and not wipe_i[min(max(int((by1 - q[1]) * px), 0), n - 1), min(max(int((q[0] - bx0) * px), 0), n - 1)]]
    paint = [q for q in paint if not any(b[0] < q[0] < b[2] and b[1] < q[1] < b[3] for b in boxes) and not wipe_i[min(max(int((by1 - q[1]) * px), 0), n - 1), min(max(int((q[0] - bx0) * px), 0), n - 1)]]
    hatch = [[[round(bx0 + q[0] / px - math.cos(q[4]) * q[2] / 2, 2), round(by1 - q[1] / px + math.sin(q[4]) * q[2] / 2, 2),
               round(bx0 + q[0] / px + math.cos(q[4]) * q[2] / 2, 2), round(by1 - q[1] / px - math.sin(q[4]) * q[2] / 2, 2), round(min(q[3], 0.6 if si < nfine else 1.6), 2)] for q in sp] for si, sp in enumerate(hatch)]
    if redo:
        keep_ = [si for si, sp in enumerate(hatch) if not any(inside(r, sp[0][0], sp[0][1]) for r in redo)]
        isles = {ni: isles[si] for ni, si in enumerate(keep_) if si in isles}
        hatch = [hatch[si] for si in keep_]
    # An arrow lies in a lane and points along it. A white car, a bay line with a blob at its end, a kerb's corner
    # and a stripe inside a hatched island do not (John 9 Dec: "3 cars marked as an arrow", "not an arrow, it's inside
    # a closed hatch section", "green arrows that are parking space lines").
    if DEBUG_ARROWS is not None:
        DEBUG_ARROWS.append(["pre"] + [list(a_) for a_ in arrows])
    if arrows:
        sg = np.array([[*w["pts"][i], *w["pts"][i + 1], w["width"], w["cls"] == "service", w["cls"] in ("trunk", "primary", "secondary", "tertiary", "unclassified", "trunk_link", "secondary_link")] for w in roads for i in range(len(w["pts"]) - 1)], "f8")   # an aisle is mapped as one thin line, with arrows either side of it
        hbx = [(min(min(q[0], q[2]) for q in sp) - 1.5, min(min(q[1], q[3]) for q in sp) - 1.5, max(max(q[0], q[2]) for q in sp) + 1.5, max(max(q[1], q[3]) for q in sp) + 1.5) for sp in hatch]
        from scipy.spatial import cKDTree
        bt_ = cKDTree(np.array([[b_[0], b_[1]] for b_ in bays])) if bays else None
        keep = []
        for ar in arrows:
            x, y = ar[0], ar[1]
            if any(b_[0] < x < b_[2] and b_[1] < y < b_[3] for b_ in hbx) or not len(sg):
                continue
            dx, dy = sg[:, 2] - sg[:, 0], sg[:, 3] - sg[:, 1]
            tt = np.clip(((x - sg[:, 0]) * dx + (y - sg[:, 1]) * dy) / np.maximum(dx * dx + dy * dy, 1e-9), 0, 1)
            dd_ = np.hypot(x - sg[:, 0] - tt * dx, y - sg[:, 1] - tt * dy)
            offs_ = np.abs((ar[4] - np.arctan2(dy, dx) + math.pi / 2) % math.pi - math.pi / 2)
            if ar[5] == "aisle":                            # a short aisle arrow: a row of bay lines square to it on one side, bay paint on the other
                if bt_ is None:
                    continue
                ux_, uy_ = math.cos(ar[4]), math.sin(ar[4])
                sides_ = {}
                for k_ in bt_.query_ball_point((x, y), 12.0):
                    b_ = bays[k_]
                    sq_ = abs(abs((b_[3] - ar[4] + math.pi / 2) % math.pi - math.pi / 2) - math.pi / 2) < 0.35
                    so_ = -(b_[0] - x) * uy_ + (b_[1] - y) * ux_
                    if 2.0 < abs(so_) < 12.0:
                        sides_[so_ > 0, sq_] = sides_.get((so_ > 0, sq_), 0) + 1
                if any(sides_.get((s_, True), 0) >= 3 and sides_.get((not s_, True), 0) + sides_.get((not s_, False), 0) >= 1 for s_ in (True, False)):
                    keep.append(ar)
                elif np.any((sg[:, 5] > 0) & (dd_ <= sg[:, 4] / 2 + 0.6) & (offs_ < 0.3)):
                    keep.append(ar)                 # or on a mapped aisle or service road and along it (a pale car park whose bay lines are not read: spots 10, 11, 25)
                continue
            dd, j = dd_, int(dd_.argmin())
            reach = np.where(sg[:, 5] > 0, np.maximum(sg[:, 4] / 2 + 0.3, 2.4), sg[:, 4] / 2 + np.where(sg[:, 6] > 0, 3.5, 0.3))
            if np.any((dd <= reach) & (offs_ < (0.45 if ar[5] == "straight" else 0.6))):     # in some lane and along it: at a corner the nearest line may cross it (spot 1)
                keep.append(ar)
            elif dd[j] > sg[j, 4] / 2 + 6.0 and ar[5] == "straight" and 3.0 <= ar[2] <= 6.5:
                # An aisle of a car park the map does not draw (John 9 Dec, car parks 2 and 6: "arrows missing"). There
                # the arrow must stand alone in its aisle: no bay line lies beside it, as one would beside a bay line.
                if bt_ is None or not any(abs((bays[k_][3] - ar[4] + math.pi / 2) % math.pi - math.pi / 2) < 0.3 for k_ in bt_.query_ball_point((x, y), 3.0)):
                    keep.append(ar)
        arrows = keep
        if DEBUG_ARROWS is not None:
            DEBUG_ARROWS.append(["lane"] + [list(a_) for a_ in arrows])
        if arrows:                                          # not a kerb or a garden edge, and not a bike symbol on a green bikeway
            kb_ = _kerbish([[q[0], q[1], q[2], 0.3, q[4]] for q in arrows], np.asarray(im), bx0, by1, px, off=0.6)
            kw_ = _kerbish([[q[0], q[1], q[2], 0.3, q[4]] for q in arrows], np.asarray(im), bx0, by1, px, off=1.1)     # clear of a wide head
            kb_ = [a_ and b_ for a_, b_ in zip(kb_, kw_)]

            def on_green(x, y):
                for cs in coloured:
                    if cs["kind"] != "green":
                        continue
                    r_, c_ = cs["poly"], False
                    for (ax, ay), (bx_, by_) in zip(r_, r_[1:] + r_[:1]):
                        if (ay > y) != (by_ > y) and x < ax + (bx_ - ax) * (y - ay) / (by_ - ay):
                            c_ = not c_
                    if c_:
                        return True
                return False

            rcov_ = (ndimage.uniform_filter(cover.astype("f4"), 9) > 0.7) if cover is not None else None

            def on_roof(x, y):                              # solar panels and roof gear read as arrows (spot 27)
                c_, r_ = (x - bx0), (by1 - y)
                for msk in (rcov_, roofs):
                    if msk is not None:
                        f_ = msk.shape[0] / 1000.0
                        i_, j_ = int(r_ * f_), int(c_ * f_)
                        if 0 <= i_ < msk.shape[0] and 0 <= j_ < msk.shape[1] and msk[max(i_ - 1, 0):i_ + 2, max(j_ - 1, 0):j_ + 2].mean() > 0.5:
                            return True
                return False
            arrows = [q for q, k_ in zip(arrows, kb_) if not k_ and not on_green(q[0], q[1]) and not on_roof(q[0], q[1])]
    # A zebra crossing or a ladder walkway is bars lying square to the row they make; hatching is slanted stripes
    # inside a painted outline (John, 9 Dec: "zebra crossing that is marked as hatching", "a closed hatch section").
    kinds, outlines = [], []
    for si, sp in enumerate(hatch):
        P_ = np.array([[(q[0] + q[2]) / 2, (q[1] + q[3]) / 2] for q in sp])
        d_ = P_ - P_.mean(axis=0)
        row = np.linalg.eigh(d_.T @ d_ + np.eye(2) * 1e-6)[1][:, 1]
        st = np.array([[q[2] - q[0], q[3] - q[1]] for q in sp]); st /= np.linalg.norm(st, axis=1)[:, None] + 1e-9
        square = float(np.median(np.abs(st @ row)))          # 0 = square to the row, 1 = along it
        lens = np.array([math.hypot(q[2] - q[0], q[3] - q[1]) for q in sp])
        zebra = len(sp) >= 4 and square < 0.4 and np.percentile(lens, 80) < 1.6 * max(np.percentile(lens, 20), 0.5)     # a crossing has four bars or more
        rc_ = (min(max(int((by1 - P_[:, 1].mean()) * px / 4), 0), n // 4 - 1), min(max(int((P_[:, 0].mean() - bx0) * px / 4), 0), n // 4 - 1))
        on_red = redm is not None and redm[rc_] and not red0[rc_]      # beside the red, not on it: a zebra painted on a red platform is still a zebra
        kinds.append("ramp" if on_red and (zebra or si not in isles) else "zebra" if zebra else "hatch")     # the white bars on the ramps of a raised, coloured platform
        zebra = zebra or kinds[-1] == "ramp"
        yel_ = float(np.mean([yel4[min(max(int((by1 - y_) * px / 4), 0), n // 4 - 1), min(max(int((x_ - bx0) * px / 4), 0), n // 4 - 1)] for x_, y_ in P_]))
        if kinds[-1] == "zebra" and yel_ >= 0.6 and np.median(lens) <= 1.6:      # short yellow bars in a row across an aisle: a speed bump, not a crossing
            kinds[-1] = "bump"
            t__ = d_ @ row
            c__ = P_.mean(axis=0)
            bumps.append([round(float(c__[0] + row[0] * t__.min()), 2), round(float(c__[1] + row[1] * t__.min()), 2), round(float(c__[0] + row[0] * t__.max()), 2), round(float(c__[1] + row[1] * t__.max()), 2), round(float(min(np.median(lens), 1.2)), 2)])
        if zebra:
            outlines.append([])
        elif si in isles:                                   # the painted edge as the cells showed it
            outlines.append([[round(bx0 + x / px, 2), round(by1 - y / px, 2)] for x, y in isles[si]])
        else:                                               # the painted edge: round the stripes' ends
            from scipy.spatial import ConvexHull
            E_ = np.array([[q[0], q[1]] for q in sp] + [[q[2], q[3]] for q in sp])
            try:
                hull = E_[ConvexHull(E_).vertices]
                c_ = hull.mean(axis=0)
                outlines.append([[round(float(x + (x - c_[0]) / (math.hypot(x - c_[0], y - c_[1]) + 1e-9) * 0.25), 2), round(float(y + (y - c_[1]) / (math.hypot(x - c_[0], y - c_[1]) + 1e-9) * 0.25), 2)] for x, y in hull])
            except Exception:
                outlines.append([])
    # An island's red nose (the raised, red-painted tip of a kerbed island at a hatched approach) is a few m2 of
    # orange-red: too small, and too far off the mapped centre line, for the coloured-surface reader above (render
    # check, 12 Dec: no island noses).
    for k_, ol_ in zip(kinds, outlines):
        if k_ != "hatch" or len(ol_) < 3:
            continue
        O_ = np.array(ol_)
        c0, r0 = int((O_[:, 0].min() - 4 - bx0) * px), int((by1 - O_[:, 1].max() - 4) * px)
        c1, r1 = int((O_[:, 0].max() + 4 - bx0) * px), int((by1 - O_[:, 1].min() + 4) * px)
        c0, r0, c1, r1 = max(c0, 0), max(r0, 0), min(c1, n), min(r1, n)
        if c1 - c0 < 8 or r1 - r0 < 8:
            continue
        q_ = np.asarray(im.crop((c0, r0, c1, r1)), "f4")
        om = (q_[..., 0] > 1.15 * q_[..., 1]) & (q_[..., 0] > 1.35 * q_[..., 2]) & (q_[..., 0] - q_[..., 2] > 35) & (q_[..., 0] > 70) & (q_[..., 0] < 235) & (q_[..., 0] < 2.6 * q_[..., 1])     # orange-brown, not a red car
        om = ndimage.binary_opening(om, np.ones((3, 3), bool))
        lb_, _ = ndimage.label(om)
        for i_, sl_ in enumerate(ndimage.find_objects(lb_)):
            yy_, xx_ = np.nonzero(lb_[sl_] == i_ + 1)
            if not (0.8 * px * px <= len(yy_) <= 25 * px * px):
                continue
            wx, wy = bx0 + (c0 + sl_[1].start + xx_.mean()) / px, by1 - (r0 + sl_[0].start + yy_.mean()) / px
            if not (inside(ol_, wx, wy) or np.hypot(O_[:, 0] - wx, O_[:, 1] - wy).min() < 3.0):
                continue
            try:
                from scipy.spatial import ConvexHull
                pts_ = np.stack([xx_ + sl_[1].start + c0 + 0.5, yy_ + sl_[0].start + r0 + 0.5], axis=1)
                coloured.append({"kind": "red", "nose": True, "area": round(len(yy_) / px / px, 1), "poly": [[round(bx0 + x / px, 2), round(by1 - y / px, 2)] for x, y in pts_[ConvexHull(pts_).vertices]]})
            except Exception:
                pass
    if redo:
        bays = [b for b in bays if not any(inside(r, b[0], b[1]) for r in redo)]
    left = np.zeros((n, n), bool)
    for qx, qy in rest:
        if len(qx) >= 48:                                   # arrows and letters (0.75 m2 and up): kept as a mask
            left[qy.astype(int), qx.astype(int)] = True
    fat = ndimage.binary_dilation(ndimage.binary_erosion(left, iterations=3), iterations=5)
    left &= ~fat                                            # paint is never a solid patch: that is a car roof or a slab
    left &= ~wipe_i
    del wipe_i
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
    # Dense white paint reads as pale concrete: the spine of a double parking row and every hatched island came out
    # as a pale smear with the paint lost on it (render check of car park 1, 9 Dec). Under bay lines and hatching the
    # ground is what lies round them.
    und = Image.new("L", (h, h), 0)
    du = ImageDraw.Draw(und)
    s2 = px / 2
    for b_ in bays:
        ux_, uy_ = math.cos(b_[3]) * b_[2] / 2, math.sin(b_[3]) * b_[2] / 2
        du.line([((b_[0] - ux_ - bx0) * s2, (by1 - b_[1] + uy_) * s2), ((b_[0] + ux_ - bx0) * s2, (by1 - b_[1] - uy_) * s2)], fill=255, width=int(3.0 * s2))
    for sp in hatch:
        for q in sp:
            du.line([((q[0] - bx0) * s2, (by1 - q[1]) * s2), ((q[2] - bx0) * s2, (by1 - q[3]) * s2)], fill=255, width=int(3.0 * s2))
    for ol in outlines:
        if ol:
            du.polygon([((x - bx0) * s2, (by1 - y) * s2) for x, y in ol], fill=255)
    und = np.asarray(und) > 0
    dark = ndimage.uniform_filter(((cls == ASPHALT) | (cls == OTHER)).astype("f4"), int(15 * s2)) > 0.5
    cls[und & dark & ((cls == CONCRETE) | (cls == OTHER))] = ASPHALT
    del und, dark, du
    # A marked car park is one surface. The 3 m strokes above turned the ground under each bay row dark while the
    # aisles between stayed pale concrete, so car parks rendered as dark blotches on a pale slab (critics, 12 Dec).
    # The bay rows closed up with the aisles between them take the surface most of that area already is.
    if len(bays) >= 6:
        cp = Image.new("L", (h, h), 0)
        dc = ImageDraw.Draw(cp)
        for b_ in bays:
            ux_, uy_ = math.cos(b_[3]) * b_[2] / 2, math.sin(b_[3]) * b_[2] / 2
            dc.line([((b_[0] - ux_ - bx0) * s2, (by1 - b_[1] + uy_) * s2), ((b_[0] + ux_ - bx0) * s2, (by1 - b_[1] - uy_) * s2)], fill=255, width=int(2.0 * s2))
        cp = np.asarray(cp) > 0
        r_ = max(1, int(4.0 * s2))
        disk = np.hypot(*np.mgrid[-r_:r_ + 1, -r_:r_ + 1]) <= r_
        cp = ndimage.binary_erosion(ndimage.binary_dilation(cp, disk), disk)      # rows and the aisles between them
        sealed_ = (cls == ASPHALT) | (cls == CONCRETE) | (cls == OTHER)
        lb_, nl_ = ndimage.label(cp & sealed_)
        for i_, sl_ in enumerate(ndimage.find_objects(lb_)):
            m_ = lb_[sl_] == i_ + 1
            if m_.sum() < 150 * s2 * s2:                    # under 150 m2: not a car park
                continue
            c_ = cls[sl_]
            asp_ = ((c_ == ASPHALT) & m_).sum() / m_.sum()
            c_[m_] = ASPHALT if asp_ >= 0.4 else CONCRETE
        del cp, dc, lb_, sealed_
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
    sealed = (cls == ASPHALT) | (cls == CONCRETE) | (cls == OTHER)      # where a car can be: for the parking rows (a car park well off the road is OTHER)
    if cover is not None:
        sealed &= ~np.kron(ndimage.uniform_filter(cover.astype("f4"), 9) > 0.7, np.ones((h // cover.shape[0],) * 2, bool))
    if rails:                                               # railway ballast is grey too, and rows of "bays" were laid on the sleepers (spot 9)
        rl_ = Image.new("L", (h, h), 0)
        for w in rails:
            ImageDraw.Draw(rl_).line([((x - bx0) * px / 2, (by1 - y) * px / 2) for x, y in w["pts"]], fill=255, width=int(12 * px / 2))
        sealed &= ~(np.asarray(rl_) > 0)
    np.save(tag + "_sealed.npy", sealed.reshape(1000, h // 1000, 1000, h // 1000).mean(axis=(1, 3)) > 0.5)
    for kind_, (st, ol) in [("ybox", q) for q in yboxes] + [("ramp", q) for q in ramps]:     # yellow hatched boxes (laid yellow) and platform bars; the rough paint and any other reading of them go
        W = [[round(bx0 + x / px, 2), round(by1 - y / px, 2)] for x, y in ol]
        x0_, y0_, x1_, y1_ = min(p_[0] for p_ in W), min(p_[1] for p_ in W), max(p_[0] for p_ in W), max(p_[1] for p_ in W)
        cw = (sum(p_[0] for p_ in W) / len(W), sum(p_[1] for p_ in W) / len(W))
        sl_ = [math.hypot(c_ - a_, d_ - b_) / px for a_, b_, c_, d_ in st]
        if (kind_ == "ybox" and len(st) < 4) or (kind_ == "ramp" and (len(st) < 4 or max(sl_) < 0.75)):
            continue                                        # three stripes along a kerb or a car's edge, a word's letters (tuning set 2, 11 Dec)
        if kind_ == "ramp" and any(math.dist(cw, (sum(q[0] + q[2] for q in sp) / (2 * len(sp)), sum(q[1] + q[3] for q in sp) / (2 * len(sp)))) < 3.0 for sp in hatch):
            continue                                        # bars beside a hatched island or a zebra are part of it
        drop = [si for si, sp in enumerate(hatch) if inside(W, sum(q[0] + q[2] for q in sp) / (2 * len(sp)), sum(q[1] + q[3] for q in sp) / (2 * len(sp)))]
        for si in reversed(drop):
            del hatch[si], kinds[si], outlines[si]
        keep_ = [not (x0_ - 0.3 < q[0] < x1_ + 0.3 and y0_ - 0.3 < q[1] < y1_ + 0.3 and inside(W, q[0], q[1])) for q in paint]
        isyel = [v for v, k_ in zip(isyel, keep_) if k_]
        paint = [q for q, k_ in zip(paint, keep_) if k_]
        hatch.append([[round(bx0 + a_ / px, 2), round(by1 - b_ / px, 2), round(bx0 + c_ / px, 2), round(by1 - d_ / px, 2), 0.25 if kind_ == "ybox" else 0.18] for a_, b_, c_, d_ in st])
        kinds.append(kind_)
        outlines.append(W if kind_ == "ybox" else [])
    share = {name: round(float((cls == c).mean()), 3) for name, c in (("asphalt", ASPHALT), ("concrete", CONCRETE), ("grass", GRASS), ("dry", DRY), ("other", OTHER))}
    doc = {"version": VERSION, "albedo": tag + "_albedo.png", "mask": tag + "_mask.png", "edges": tag + "_edges.png", "kerbs": tag + "_kerbs.npy", "shade": tag + "_shade.npy", "sealed": tag + "_sealed.npy", "paint": paint, "bays": bays, "hatch": hatch, "hatch_kind": kinds, "hatch_outline": outlines, "arrows": arrows, "bumps": bumps, "coloured": coloured,
           "yellow": [i for i, v in enumerate(isyel) if v], "share": share}
    if DEBUG_ARROWS is not None:
        doc["arrow_debug"] = list(DEBUG_ARROWS)
        doc["arrows_raw_n"] = len(DEBUG_ARROWS)
        del DEBUG_ARROWS[:]
    doc["bays"] = doc["bays"] + _combs(doc["paint"], doc["bays"], set(doc["yellow"]))     # rows the contrast reader missed
    doc["found"] = {"driveways": [list(d_) for d_ in DRIVEWAYS]}   # for a look, and for counting
    del DRIVEWAYS[:]
    json.dump(doc, open(meta, "w"))
    return doc
