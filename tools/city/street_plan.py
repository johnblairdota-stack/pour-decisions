#!/usr/bin/env python3
"""A top-down sheet of one block for noting it by eye: the sharp aerial with a metre grid, the traced footprints
(with their osm ids, for 'clear_osm'), the blocks already noted in street_frontage.json + tools/city/frontage/*.json,
and the Mapillary photo spots with their headings.

    python3 tools/city/street_plan.py <x0> <y0> <x1> <y1> <out.jpg> [px_per_m=10] [photos] [grid=5]

x/y are Spire local metres (the frame of street_frontage.json). The aerial comes from STREET_AERIAL
(<E>_<N>.jpg, 12.5 cm a pixel, made by tools/sites/aerial_hi.py). Labels: grid lines every `grid` m carry their
local coordinate; yellow outlines = traced footprints (osm id at the centre); cyan = blocks already noted;
red dots + ticks = photo spots and compass headings (with 'photos'), labelled by the last 5 digits of their id.
"""
import gzip
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "spire"))
sys.path.insert(0, HERE)
AERIAL = os.environ.get("STREET_AERIAL", "/mnt/project-files/street-data/aerial_hi")
E0, N0 = 503046.57, 6962279.05            # layout.ORIGIN_MGA56
PX = 8.0                                  # aerial pixels a metre


def aerial(x0, y0, x1, y1, s):
    W, H = int((x1 - x0) * s), int((y1 - y0) * s)
    out = Image.new("RGB", (W, H), (60, 60, 60))
    e0, e1, n0, n1 = E0 + x0, E0 + x1, N0 + y0, N0 + y1
    for ke in range(int(e0 // 1000), int(e1 // 1000) + 1):
        for kn in range(int(n0 // 1000), int(n1 // 1000) + 1):
            f = os.path.join(AERIAL, "%d_%d.jpg" % (ke, kn))
            if not os.path.exists(f):
                continue
            im = Image.open(f)
            # tile pixel (0,0) = (ke*1000, (kn+1)*1000)
            ce0, ce1 = max(e0, ke * 1000), min(e1, ke * 1000 + 1000)
            cn0, cn1 = max(n0, kn * 1000), min(n1, kn * 1000 + 1000)
            if ce1 <= ce0 or cn1 <= cn0:
                continue
            box = (int((ce0 - ke * 1000) * PX), int(((kn + 1) * 1000 - cn1) * PX), int((ce1 - ke * 1000) * PX), int(((kn + 1) * 1000 - cn0) * PX))
            piece = im.crop(box).resize((max(1, int((ce1 - ce0) * s)), max(1, int((cn1 - cn0) * s))))
            out.paste(piece, (int((ce0 - e0) * s), int((n1 - cn1) * s)))
    return out


def main(a):
    x0, y0, x1, y1 = map(float, a[:4])
    out = a[4]
    s = float(next((v for v in a[5:] if v.replace(".", "").isdigit()), 10))
    grid = float(next((v[5:] for v in a if v.startswith("grid=")), 5))
    im = aerial(x0, y0, x1, y1, s)
    d = ImageDraw.Draw(im)
    try:
        F = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 12)
    except Exception:  # noqa: BLE001
        F = ImageFont.load_default()

    def P(x, y):
        return ((x - x0) * s, (y1 - y) * s)

    g = math.ceil(x0 / grid) * grid
    while g < x1:
        d.line([P(g, y0), P(g, y1)], fill=(255, 255, 255) if g % (grid * 4) == 0 else (150, 150, 150), width=1)
        if g % (grid * 2) == 0:
            d.text((P(g, y1)[0] + 2, 2), "%g" % g, fill="white", font=F)
        g += grid
    g = math.ceil(y0 / grid) * grid
    while g < y1:
        d.line([P(x0, g), P(x1, g)], fill=(255, 255, 255) if g % (grid * 4) == 0 else (150, 150, 150), width=1)
        if g % (grid * 2) == 0:
            d.text((2, P(x0, g)[1] + 2), "%g" % g, fill="white", font=F)
        g += grid
    bp = os.path.join(REPO, "reference", "sites", "spire", "wide", "buildings_wide.json.gz")
    if os.path.exists(bp):
        bd = json.load(gzip.open(bp))
        for b in bd["buildings"] if isinstance(bd, dict) else bd:
            r = b["tiers"][0]["ring"]
            if max(p[0] for p in r) < x0 or min(p[0] for p in r) > x1 or max(p[1] for p in r) < y0 or min(p[1] for p in r) > y1:
                continue
            for t in b["tiers"]:
                d.line([P(*p) for p in t["ring"] + t["ring"][:1]], fill=(255, 220, 0), width=1)
            cx, cy = sum(p[0] for p in r) / len(r), sum(p[1] for p in r) / len(r)
            top = max(t.get("top_ahd", 0) for t in b["tiers"]) - b.get("base_ahd", 0)
            d.text(P(cx, cy), "%s %.0fm" % (b["osm"], top), fill=(255, 240, 120), font=F)
    try:
        import frontage_doc as FD
        doc = FD.load()
    except Exception:  # noqa: BLE001
        doc = json.load(open(os.path.join(HERE, "street_frontage.json")))
    for b in doc.get("buildings", []):
        d.line([P(*p) for p in b["plan"] + b["plan"][:1]], fill=(0, 255, 255), width=2)
        d.text(P(*b["plan"][0]), b["id"], fill=(0, 255, 255), font=F)
    for k in doc.get("kerbs", []):
        d.line([P(*p) for p in k["pts"]], fill=(255, 0, 255), width=2)
    for q in doc.get("poles", []):
        x, y = P(*q["at"][:2])
        d.ellipse([x - 4, y - 4, x + 4, y + 4], outline=(255, 128, 0), width=2)
    if "photos" in a:
        import mapillary_photo as M
        for im_ in M.images():
            if not (x0 <= im_["x"] <= x1 and y0 <= im_["y"] <= y1):
                continue
            x, y = P(im_["x"], im_["y"])
            h = math.radians(im_.get("dir", 0))
            d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(255, 40, 40))
            d.line([x, y, x + 14 * math.sin(h), y - 14 * math.cos(h)], fill=(255, 40, 40), width=2)
            d.text((x + 4, y + 2), "%s %s" % (im_["id"][-5:], str(im_.get("year", ""))[2:]), fill=(255, 150, 150), font=F)
    im.save(out, quality=90)
    print(out, im.size)


if __name__ == "__main__":
    if len(sys.argv) < 6:
        print(__doc__)
    else:
        main(sys.argv[1:])
