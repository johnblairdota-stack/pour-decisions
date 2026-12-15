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

PAINT = np.array([206, 206, 200], "f4")            # road paint as the photo shows it in sun


def _disk(r):
    r = max(1, int(round(r)))
    return np.hypot(*np.mgrid[-r:r + 1, -r:r + 1]) <= r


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
        m = ndimage.binary_dilation(b, _disk(0.45 * px)) | (near & (lum < road - 28))     # the car, its rim and its shadow
        m = ndimage.binary_closing(m, _disk(0.3 * px))
        sat = w.max(axis=2) - w.min(axis=2)
        m &= b | ~((lum > road + 35) & (sat < 45))           # paint showing between parked cars stays
        ok = ~m & ~body[r0:r1, c0:c1]
        f = w.copy()
        done = ~m
        for sg in (0.6, 1.5, 4.0):                       # nearest ground first, wider where none is near
            den = ndimage.gaussian_filter(ok.astype("f4"), sg * px)
            num = np.stack([ndimage.gaussian_filter(w[..., ch] * ok, sg * px) for ch in range(3)], 2)
            put = ~done & (den > 0.12)
            f[put] = num[put] / den[put][:, None]
            done |= put
        g = np.random.default_rng(len(c)).normal(0, max(2.0, float(lum[ring].std()) * 0.25) if ring.any() else 2.0, m.shape)
        f[m] += ndimage.gaussian_filter(g, 0.7)[m][:, None]       # the road's grain, so the patch is not a smooth blot
        ln_ = lines[r0:r1, c0:c1] & m
        f[ln_] = PAINT
        a[r0:r1, c0:c1] = np.clip(np.where(m[..., None], f, w), 0, 255).astype("u1")
    Image.fromarray(a).save(out, quality=92)
    return out
