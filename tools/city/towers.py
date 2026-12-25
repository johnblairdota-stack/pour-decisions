#!/usr/bin/env python3
"""Number the walls of noted (or to be noted) towers, for the "edges" keys of tools/city/towers/*.json.

  <blender python> tools/city/towers.py out.png 451256251,695017983 [simp]    a plan of each, walls numbered with their side
  <blender python> tools/city/towers.py check                                 every note builds without a plan that crosses itself

Needs a Python with bpy and Pillow (tools/city/setup_cloud.sh). Notes and their keys: tools/blender/spire/street_towers.py.
"""
import gzip
import json
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "blender", "spire"))
import common as C  # noqa: E402
import layout as L  # noqa: E402
import street_frontage as SF  # noqa: E402
import street_towers as T  # noqa: E402


def sheet(out, ids, simp):
    from PIL import Image, ImageDraw
    d = json.load(gzip.open(os.path.join(L.REF, "wide", "buildings_wide.json.gz")))
    by = {b["osm"]: b for b in (d["buildings"] if isinstance(d, dict) else d)}
    w = 460
    im = Image.new("RGB", (w * 4, w * ((len(ids) + 3) // 4)), "white")
    dr = ImageDraw.Draw(im)
    for k, o in enumerate(ids):
        r = T.simplify(by[o]["tiers"][0]["ring"], simp)
        r = r if C.signed_area(r) > 0 else r[::-1]
        xs, ys = [p[0] for p in r], [p[1] for p in r]
        s = (w - 70) / max(max(xs) - min(xs), max(ys) - min(ys))
        ox, oy = k % 4 * w + 35, k // 4 * w + 35

        def at(p):
            return ox + (p[0] - min(xs)) * s, oy + (max(ys) - p[1]) * s
        dr.polygon([at(p) for p in r], outline="red")
        dr.text((ox, oy - 30), "%d %s" % (o, by[o].get("name") or ""), fill="blue")
        for i, (a, b) in enumerate(zip(r, r[1:] + r[:1])):
            ln = math.dist(a, b)
            x, y = at(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2))
            dr.text((x - 8, y - 6), "%d%s" % (i, T.side_of(((b[1] - a[1]) / ln, -(b[0] - a[0]) / ln))), fill="black")
    im.save(out)


def check():
    fp, bad = SF.footprints(), 0
    for n in T.notes():
        ring = n.get("ring") or fp.get(n.get("osm"))   # a building newer than the map brings its own outline
        if not ring:
            print(n["name"], "is not in buildings_wide and has no ring")
            bad += 1
            continue
        for k, p in enumerate(n["parts"]):
            r = [tuple(q) for q in p["plan"]] if p.get("plan") else T.simplify(ring, p.get("simp", 1.0))
            a = abs(C.signed_area(r))
            if a < 20 or abs(abs(C.signed_area(T.untangle(r))) - a) > 0.5:
                print(n["name"], "part", k, "has a plan that crosses itself")
                bad += 1
    print("%d towers noted, %d problems" % (len(T.notes()), bad))
    return bad


if __name__ == "__main__":
    if sys.argv[1] == "check":
        sys.exit(1 if check() else 0)
    sheet(sys.argv[1], [int(v) for v in sys.argv[2].split(",")], float(sys.argv[3]) if len(sys.argv) > 3 else 1.0)
