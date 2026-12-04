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
VERSION = 6


def _split(px, py, out, rest, cell):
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
                _split(px[part], py[part], out, rest, cell)
            return
        out.append((cx, cy, length, width, math.atan2(major[1], major[0])))
        return
    if length > 1.6 and width < 1.6 and fill < 0.55:        # bent or forked: halve it and try again
        lo = t < np.median(t)
        if 3 < lo.sum() < n - 3:
            _split(px[lo], py[lo], out, rest, cell)
            _split(px[~lo], py[~lo], out, rest, cell)
            return
    rest.append((px, py))


def prepare(photo, key, roads, cache, cover=None):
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
    m = (hat > 34) & (lum > base + 26) & (lum > 125) & (sat < 48) & lines(n, px, 1.0)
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
    left = np.zeros((n, n), bool)
    for qx, qy in rest:
        if len(qx) >= 12:                                   # arrows, letters, hatching: kept as a mask
            left[qy.astype(int), qx.astype(int)] = True
    fat = ndimage.binary_dilation(ndimage.binary_erosion(left, iterations=3), iterations=5)
    left &= ~fat                                            # paint is never a solid patch: that is a car roof or a slab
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
    cls[green] = GRASS
    shade = lum < 62                                        # shadow: take the class of the nearest lit ground
    if cover is not None:                                   # and so is ground under a roof or a tree crown (LiDAR)
        big = np.kron(cover, np.ones((h // cover.shape[0],) * 2, bool))
        shade |= ndimage.binary_dilation(big, iterations=3)
    if shade.all():
        shade[:] = False
    idx = ndimage.distance_transform_edt(shade, return_distances=False, return_indices=True)
    cls = cls[idx[0], idx[1]]
    votes = np.stack([ndimage.uniform_filter((cls == c).astype("f4"), 7) for c in range(5)])
    cls = votes.argmax(axis=0).astype("u1")
    del votes
    cls[lines(h, px / 2, 0.0, 0.8)] = ASPHALT               # the carriageway itself: clear of cars and shadows
    # --- kerbs: where the smoothed edge of the asphalt runs beside a road, as short pieces (x, y, heading)
    F = ndimage.gaussian_filter((cls == ASPHALT).astype("f4"), 2.0)[::2, ::2] - 0.5
    zone = lines(h // 2, px / 4, 6.0)
    gy, gx = np.gradient(F)
    pieces = []
    for axis in (0, 1):
        a0 = F[:-1, :] if axis == 0 else F[:, :-1]
        a1 = F[1:, :] if axis == 0 else F[:, 1:]
        ii, jj = np.nonzero((a0 * a1 < 0) & (zone[:-1, :] if axis == 0 else zone[:, :-1]))
        t = a0[ii, jj] / (a0[ii, jj] - a1[ii, jj])
        yy = ii + (t if axis == 0 else 0.0) + 0.5
        xx = jj + (t if axis == 1 else 0.0) + 0.5
        head = np.arctan2(gx[ii, jj], gy[ii, jj])           # along the edge, in local axes (y up)
        pieces.append(np.stack([bx0 + xx * 0.5, by1 - yy * 0.5, head], axis=1))
    kerbs = np.concatenate(pieces).astype("f4")
    np.save(tag + "_kerbs.npy", kerbs)
    soft = np.stack([ndimage.gaussian_filter(np.where(shade, np.nan_to_num(a[idx[0], idx[1], c]), a[..., c]), 3.0) for c in range(3)], axis=2)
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
    doc = {"version": VERSION, "albedo": tag + "_albedo.png", "mask": tag + "_mask.png", "edges": tag + "_edges.png", "kerbs": tag + "_kerbs.npy", "paint": paint, "share": share}
    json.dump(doc, open(meta, "w"))
    return doc
