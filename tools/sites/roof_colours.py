"""Roof colour of every city_wide building, read off the 2022 aerial (no bpy).

    python3 tools/sites/roof_colours.py [<dir of sharp 12.5 cm tiles E_N.jpg>]

With the sharp tiles (Qld AerialOrtho, 12.5 cm; fetched to the cloud disk, never in git) each roof is read from
thousands of pixels instead of a handful: the footprint is pulled in half a metre, tree crowns and deep shade
over the roof are left out, and the median of what is left is kept. A building with no sharp tile, or with under
a fifth of its roof showing, keeps the colour from the 2 m photo.

Reads reference/sites/spire/wide/buildings_wide.json.gz and reference/sites/spire/river/aerial_wide.jpg
(2 m, river_shape.py). Writes reference/sites/spire/wide/roof_colours.json: {osm: [r, g, b] sRGB 0-255},
the median aerial pixel inside the top roof tier. Buildings outside the aerial (black) are left out.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "spire"))
import layout as L  # noqa: E402

Image.MAX_IMAGE_PIXELS = None


def main():
    rv = json.load(open(os.path.join(L.REF, "river", "river.json")))
    x0, y0, x1, y1 = rv["box_local"]
    st = rv["step_m"]
    im = np.asarray(Image.open(os.path.join(L.REF, "river", "aerial_wide.jpg")).convert("RGB"))
    sx, sy = im.shape[1] / ((x1 - x0) / st), im.shape[0] / ((y1 - y0) / st)
    recs = json.load(L.ropen(os.path.join(L.REF, "wide", "buildings_wide.json.gz")))["buildings"]
    out = {}
    for b in recs:
        ring = b["tiers"][0]["ring"]
        px = [((x - x0) / st * sx, (y1 - y) / st * sy) for x, y in ring]
        c0, r0 = int(min(p[0] for p in px)), int(min(p[1] for p in px))
        c1, r1 = int(max(p[0] for p in px)) + 2, int(max(p[1] for p in px)) + 2
        if c0 < 0 or r0 < 0 or c1 > im.shape[1] or r1 > im.shape[0]:
            continue
        m = Image.new("1", (c1 - c0, r1 - r0), 0)
        ImageDraw.Draw(m).polygon([(p[0] - c0, p[1] - r0) for p in px], fill=1)
        sel = im[r0:r1, c0:c1][np.asarray(m, bool)]
        if len(sel) < 3:
            sel = im[r0:r1, c0:c1].reshape(-1, 3)
        med = np.median(sel, 0)
        if med.sum() < 24:                                  # no aerial here
            continue
        out[str(b["osm"])] = [int(v) for v in med]
    json.dump({"note": "median 2022 aerial pixel inside each footprint, sRGB 0-255. tools/sites/roof_colours.py",
               "credit": rv.get("credit", ""), "roofs": out},
              open(os.path.join(L.REF, "wide", "roof_colours.json"), "w"), separators=(",", ":"))
    print(len(out), "of", len(recs), "roofs")


def main_hi(tiles):
    """Read the roofs again from the sharp tiles, over the colours already in roof_colours.json."""
    from scipy import ndimage
    fp = os.path.join(L.REF, "wide", "roof_colours.json")
    doc = json.load(open(fp))
    recs = json.load(L.ropen(os.path.join(L.REF, "wide", "buildings_wide.json.gz")))["buildings"]
    ox, oy = L.ORIGIN_MGA56
    by = {}
    for b in recs:
        r = b["tiers"][0]["ring"]
        e, n = sum(p[0] for p in r) / len(r) + ox, sum(p[1] for p in r) / len(r) + oy
        by.setdefault("%d_%d" % (e // 1000, n // 1000), []).append(b)
    new = kept = 0
    fresh = {}
    for key in sorted(by):
        jp = os.path.join(tiles, key + ".jpg")
        if not os.path.exists(jp):
            continue
        im = np.asarray(Image.open(jp).convert("RGB"))
        e0, n1 = int(key.split("_")[0]) * 1000 - ox, int(key.split("_")[1]) * 1000 + 1000 - oy   # local x of the west edge, y of the north edge
        sc = im.shape[0] / 1000.0
        for b in by[key]:
            px = [((x - e0) * sc, (n1 - y) * sc) for x, y in b["tiers"][0]["ring"]]
            c0, r0 = max(0, int(min(p[0] for p in px))), max(0, int(min(p[1] for p in px)))
            c1, r1 = min(im.shape[1], int(max(p[0] for p in px)) + 2), min(im.shape[0], int(max(p[1] for p in px)) + 2)
            if c1 - c0 < 8 or r1 - r0 < 8:
                continue
            m = Image.new("1", (c1 - c0, r1 - r0), 0)
            ImageDraw.Draw(m).polygon([(p[0] - c0, p[1] - r0) for p in px], fill=1)
            m = np.asarray(m, bool)
            inner = ndimage.binary_erosion(m, iterations=int(0.5 * sc))
            if inner.sum() < 200:
                inner = m
            sel = im[r0:r1, c0:c1][inner].astype("f4")
            r_, g_, b_ = sel[:, 0], sel[:, 1], sel[:, 2]
            lum = sel.sum(1)
            ok = ~((g_ > r_ * 1.06) & (g_ > b_ * 1.06) & (lum < 420)) & (lum > 90)       # not a tree crown, not deep shade
            if ok.sum() < max(60, 0.2 * len(sel)):
                kept += 1
                continue
            sel = sel[ok]
            fresh[str(b["osm"])] = np.median(sel, 0)
            new += 1
        print(key, len(by[key]), flush=True)
    # the sharp mosaic is exposed brighter than the 2 m photo that city_wide's roof palette was tuned on. Each roof
    # keeps its hue and its rank from the sharp tiles, but the spread of brightness over the city is kept as it was
    # (the n-th brightest roof gets the brightness the n-th brightest had): the sharp tiles change which roof is
    # which, not how bright the city is
    keys = list(fresh)
    lum = np.array([fresh[k].sum() for k in keys])
    was = np.sort([sum(doc["roofs"][k]) for k in keys if k in doc["roofs"]])
    if len(was):
        rank = np.argsort(np.argsort(lum)) / max(len(lum) - 1, 1)
        want = np.interp(rank, np.linspace(0, 1, len(was)), was)
        for k, v, l, w in zip(keys, [fresh[k] for k in keys], lum, want):
            doc["roofs"][k] = [int(min(255, c * w / max(l, 1.0))) for c in v]
    doc["note"] = "median aerial pixel inside each footprint, sRGB 0-255: from the 12.5 cm Qld AerialOrtho tiles where the roof shows, else the 2 m photo. tools/sites/roof_colours.py"
    json.dump(doc, open(fp, "w"), separators=(",", ":"))
    print(new, "roofs read from the sharp tiles,", kept, "kept from the 2 m photo, of", len(recs))


if __name__ == "__main__":
    main_hi(sys.argv[1]) if len(sys.argv) > 1 else main()
