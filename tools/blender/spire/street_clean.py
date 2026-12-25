"""The aerial photo as the street ground, with the cars painted out (John, 15 Dec: "Paint out every car").

clean(photo, cars, doc, roads, cover, out) writes a copy of the photo tile where every car, van, bus and truck that
tools/city/street_cars.py found (and its shadow) is filled from the road round it, and the lane lines, stop lines
and bay lines the street rules read are carried through the gap. That is the job the rule-read paint still does:
the "worked-out line only between two seen pieces" rule (street_paint.lay) and the bay rows (street_bays.rows)
draw a line across the patch a car left, so a lane line does not stop at a parked car.

Everything works car by car in small windows, so a tile with a thousand cars takes a minute or two.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

VERSION = 2                                         # 2: lines carried along each car, road grain from beside it (16 Dec)
PAINT = np.array([206, 206, 200], "f4")            # road paint as the photo shows it in sun


def _disk(r):
    r = max(1, int(round(r)))
    return np.hypot(*np.mgrid[-r:r + 1, -r:r + 1]) <= r


def _along(w, m, ok, xs, ys, c0, r0, reach, road):
    """Carry the paint that runs under a car, along the car's long side.

    A car sits along its lane or bay, so a lane line under it shows in front of it and behind it on the same line.
    A blur fill smears that line; here each patch pixel looks along the car both ways for the first clear pixel, and
    where both are bright paint the pixel becomes their blend, so the line goes through sharp. Copying plain road
    the same way leaves streaks, so everything else is left to the blur fill (_along.got says which were filled)."""
    e = [(xs[(i + 1) % 4] - xs[i], ys[(i + 1) % 4] - ys[i]) for i in range(4)]
    ux, uy = max(e, key=lambda v: v[0] * v[0] + v[1] * v[1])
    L = math.hypot(ux, uy) or 1.0
    ux, uy = ux / L, uy / L
    _along.axis = (ux, uy, min(math.hypot(*v) for v in e))
    f = w.copy()
    ii, jj = np.nonzero(m)
    H, W = m.shape
    got = np.zeros(m.shape, bool)
    if not len(ii):
        _along.got = got
        return f
    hit = []
    for sgn in (1, -1):
        d = np.full(len(ii), -1, "i4")
        for t in range(1, reach):
            left = d < 0
            if not left.any():
                break
            yi = np.rint(ii[left] + sgn * t * uy).astype("i4")
            xj = np.rint(jj[left] + sgn * t * ux).astype("i4")
            inside = (yi >= 0) & (yi < H) & (xj >= 0) & (xj < W)
            good = np.zeros(len(yi), bool)
            good[inside] = ok[yi[inside], xj[inside]]
            idx = np.nonzero(left)[0][good]
            d[idx] = t
        hit.append(d)
    da, db = hit
    col = np.zeros((len(ii), 3), "f4")
    wt = np.zeros(len(ii), "f4")
    pnt = (da > 0) & (db > 0)
    for d, sgn in ((da, 1), (db, -1)):
        q = w[np.clip(np.rint(ii + sgn * d * uy).astype("i4"), 0, H - 1), np.clip(np.rint(jj + sgn * d * ux).astype("i4"), 0, W - 1)]
        pnt &= (q.mean(axis=1) > road + 30) & (q.max(axis=1) - q.min(axis=1) < 50)
    da, db = np.where(pnt, da, -1), np.where(pnt, db, -1)
    for d, sgn, other in ((da, 1, db), (db, -1, da)):
        has = d > 0
        yi = np.rint(ii[has] + sgn * d[has] * uy).astype("i4")
        xj = np.rint(jj[has] + sgn * d[has] * ux).astype("i4")
        o = other[has]
        k = np.where(o > 0, o / np.maximum(d[has] + o, 1), 1.0).astype("f4")     # the nearer side counts more
        col[has] += w[yi, xj] * k[:, None]
        wt[has] += k
    fin = wt > 0
    f[ii[fin], jj[fin]] = col[fin] / wt[fin][:, None]
    got[ii[fin], jj[fin]] = True
    _along.got = got
    return f


def clean(photo, cars, doc, roads, cover, out):
    import street_paint
    import street_bays
    Image.MAX_IMAGE_PIXELS = None
    im = Image.open(photo).convert("RGB")
    n = im.size[0]
    px = n / 1000.0
    k = os.path.basename(photo)[:-4]
    e, nn = [int(v) for v in k.split("_")]
    bx0, by1 = e * 1000 - 503046.57, (nn + 1) * 1000 - 6962279.05
    a = np.asarray(im).copy()
    if not cars:
        im.save(out, quality=92)
        return out
    # every car's own patch, drawn once over the whole tile, so a car's fill never borrows from its neighbour
    mi = Image.new("L", (n, n), 0)
    dm = ImageDraw.Draw(mi)
    P = lambda x, y: ((x - bx0) * px, (by1 - y) * px)
    for c in cars:
        dm.polygon([P(*q) for q in c], fill=255)
    body = np.asarray(mi) > 0
    del mi, dm
    # the lines to carry through: the laid paint and the bay rows
    sh = np.load(doc["shade"]) if doc.get("shade") and os.path.exists(doc["shade"]) else None

    def hid(x, y):
        i, j = int(by1 - y), int(x - bx0)
        return 0 <= i < 1000 and 0 <= j < 1000 and bool((cover is not None and cover[i, j]) or (sh is not None and sh[i, j]))
    kerbs = np.load(doc["kerbs"]) if doc.get("kerbs") and os.path.exists(doc["kerbs"]) else None
    laid = street_paint.lay(doc["paint"], roads, kerbs, hid)
    segs = np.array([[*w["pts"][i], *w["pts"][i + 1]] for w in roads for i in range(len(w["pts"]) - 1)]).reshape(-1, 4)

    def rd(x, y):
        if not len(segs):
            return 99.0
        dx, dy = segs[:, 2] - segs[:, 0], segs[:, 3] - segs[:, 1]
        t = np.clip(((x - segs[:, 0]) * dx + (y - segs[:, 1]) * dy) / np.maximum(dx * dx + dy * dy, 1e-9), 0, 1)
        return float(np.hypot(x - segs[:, 0] - t * dx, y - segs[:, 1] - t * dy).min())
    rows = street_bays.rows(doc.get("bays", []), lambda x, y: True, rd, [list(s) for s in segs], hid)
    li = Image.new("L", (n, n), 0)
    dl = ImageDraw.Draw(li)
    for pts, wd in laid["lines"]:
        dl.line([P(*q) for q in pts], fill=255, width=max(1, int(round(wd * px))))
    for x, y, ln, wd, h in laid["bars"]:
        ux, uy = math.cos(h) * ln / 2, math.sin(h) * ln / 2
        dl.line([P(x - ux, y - uy), P(x + ux, y + uy)], fill=255, width=max(1, int(round(wd * px))))
    for b in doc.get("bays", []):                       # the bay lines seen between the cars
        ux, uy = math.cos(b[3]) * b[2] / 2, math.sin(b[3]) * b[2] / 2
        dl.line([P(b[0] - ux, b[1] - uy), P(b[0] + ux, b[1] + uy)], fill=255, width=max(1, int(round(0.12 * px))))
    for q in rows:
        dl.line([P(q[0], q[1]), P(q[2], q[3])], fill=255, width=max(1, int(round(0.12 * px))))
    lines = np.asarray(li) > 0
    del li, dl
    pad = int(6 * px)
    for c in cars:
        xs, ys = [P(*q)[0] for q in c], [P(*q)[1] for q in c]
        c0, c1 = max(int(min(xs)) - pad, 0), min(int(max(xs)) + pad, n)
        r0, r1 = max(int(min(ys)) - pad, 0), min(int(max(ys)) + pad, n)
        if c1 - c0 < 8 or r1 - r0 < 8:
            continue
        w = a[r0:r1, c0:c1].astype("f4")
        b = body[r0:r1, c0:c1]
        lum = w.mean(axis=2)
        near = ndimage.binary_dilation(b, _disk(1.6 * px)) & ~b
        ring = ndimage.binary_dilation(b, _disk(2.5 * px)) & ~ndimage.binary_dilation(b, _disk(0.6 * px))
        road = float(np.median(lum[ring])) if ring.any() else float(lum.mean())
        m = ndimage.binary_dilation(b, _disk(0.25 * px)) | (near & (lum < road - 28))     # the car, its rim and its shadow
        m = ndimage.binary_closing(m, _disk(0.3 * px))
        sat = w.max(axis=2) - w.min(axis=2)
        m &= b | ~((lum > road + 35) & (sat < 45))           # paint showing between parked cars stays
        ok = ~m & ~body[r0:r1, c0:c1]
        f = _along(w, m, ok, xs, ys, c0, r0, int(9 * px), road)       # lines seen in front of and behind the car
        pnt = _along.got
        lab, nl = ndimage.label(pnt)
        if nl:                                            # short bits are a kerb edge or a speck, not a line
            sz = ndimage.sum(pnt, lab, range(1, nl + 1))
            pnt &= np.isin(lab, 1 + np.nonzero(sz >= 0.35 * px * px)[0])
            f[~pnt & m] = w[~pnt & m]
        done = ~m.copy()
        for sg in (0.6, 1.5, 4.0):                       # left over: nearest ground first, wider where none is near
            if done.all():
                break
            src = ok & (np.abs(lum - road) < 30)       # plain road only: paint and shadow would tint the patch
            den = ndimage.gaussian_filter(src.astype("f4"), sg * px)
            num = np.stack([ndimage.gaussian_filter(w[..., ch] * src, sg * px) for ch in range(3)], 2)
            put = ~done & (den > 0.12)
            f[put & ~pnt] = num[put & ~pnt] / den[put & ~pnt][:, None]
            done |= put
        # the road's grain, lifted from the road beside the car (one car width across), so the patch is not a smooth blot
        hp = ndimage.gaussian_filter(lum, 0.6) - ndimage.gaussian_filter(lum, 1.0 * px)
        vx, vy = -_along.axis[1], _along.axis[0]
        sh_ = _along.axis[2] + 0.6 * px
        gm = m & ~pnt
        ii, jj = np.nonzero(gm)
        tex = np.zeros(len(ii), "f4")
        left = np.ones(len(ii), bool)
        for sg_ in (1, -1, 2, -2):
            yi = np.rint(ii + sg_ * sh_ * vy).astype("i4")
            xj = np.rint(jj + sg_ * sh_ * vx).astype("i4")
            inside = (yi >= 0) & (yi < m.shape[0]) & (xj >= 0) & (xj < m.shape[1])
            yc, xc = np.clip(yi, 0, m.shape[0] - 1), np.clip(xj, 0, m.shape[1] - 1)
            good = left & inside & ok[yc, xc] & (np.abs(hp[yc, xc]) < 14)
            tex[good] = hp[yc, xc][good]
            left &= ~good
        f[ii, jj] += 0.7 * tex[:, None]
        ln_ = lines[r0:r1, c0:c1] & m
        f[ln_] = PAINT
        a[r0:r1, c0:c1] = np.clip(np.where(m[..., None], f, w), 0, 255).astype("u1")
    Image.fromarray(a).save(out, quality=92)
    return out


def relight(photo, polys, bx0, by1, out):
    """A tower's shadow and the crowns of the trees are in the photo, and the render casts them a second time: a lawn
    in the shade of 11 floors came out black. Inside each noted polygon (one surface: a lawn, a stretch of road) the
    dark ground is lifted to the tone of the sunny part of the same polygon; its fine grain stays."""
    im = Image.open(photo).convert("RGB")
    px = im.size[0] / 1000.0
    for ring in polys:
        ring, given = (ring["ring"], ring["tone"]) if isinstance(ring, dict) else (ring, None)     # "tone": hex, for ground with no sunny part
        P = [((x - bx0) * px, (by1 - y) * px) for x, y in ring]
        c0, c1 = max(0, int(min(p[0] for p in P)) - 8), min(im.size[0], int(max(p[0] for p in P)) + 9)
        r0, r1 = max(0, int(min(p[1] for p in P)) - 8), min(im.size[1], int(max(p[1] for p in P)) + 9)
        if c1 - c0 < 20 or r1 - r0 < 20:
            continue
        a = np.asarray(im.crop((c0, r0, c1, r1)), "f4")
        m = Image.new("L", (c1 - c0, r1 - r0), 0)
        ImageDraw.Draw(m).polygon([(x - c0, y - r0) for x, y in P], fill=255)
        inside = np.asarray(m) > 0
        lum = a.mean(axis=2)
        v = lum[inside]
        if v.size < 400:
            continue
        top = np.percentile(v, 90)
        lit = inside & (lum > 0.66 * top) & (lum < 1.25 * top)
        tone = np.median(a[lit], axis=0)
        if given:
            tone, lit = np.array([int(given[i:i + 2], 16) for i in (0, 2, 4)], "f4"), np.zeros_like(inside)
        w = ndimage.gaussian_filter(lit.astype("f4"), 5 * px)       # the sunny tone near by, fading to the whole lawn's
        near = np.stack([(ndimage.gaussian_filter(a[..., c] * lit, 5 * px) + 0.04 * tone[c]) / (w + 0.04) for c in range(3)], 2)
        soft = np.stack([ndimage.gaussian_filter(a[..., c], 0.5 * px) for c in range(3)], 2)
        dark = np.clip((0.86 * near.mean(axis=2) - soft.mean(axis=2)) / (0.2 * near.mean(axis=2)), 0, 1)
        f = ndimage.gaussian_filter(dark * inside, 0.25 * px)[..., None] * np.clip(ndimage.distance_transform_edt(inside) / (0.6 * px), 0, 1)[..., None]
        grain = np.clip(a.mean(axis=2) / np.maximum(soft.mean(axis=2), 6.0), 0.75, 1.3)[..., None]
        a = a * (1 - f) + near * (1 + (grain - 1) * 0.35) * f
        im.paste(Image.fromarray(np.clip(a, 0, 255).astype("u1")), (c0, r0))
    im.save(out, quality=92)
    return out
