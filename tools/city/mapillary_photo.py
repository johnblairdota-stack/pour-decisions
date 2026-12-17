#!/usr/bin/env python3
"""Pick and fetch the Mapillary street photos that see a spot, for noting a block by eye.

    python3 tools/city/mapillary_photo.py near <x> <y> [radius m=60] [year>=2016] [--facing]
    python3 tools/city/mapillary_photo.py get <out dir> <id> [<id> ...]

'near' lists the photos within the radius of local point (x, y) from every mapillary.json.gz (the pilot set in
reference/sites/spire/street/ and each set under STREET_SETS, default the project files), nearest first, with
the compass heading and whether the spot is in front of the camera (--facing keeps only those, within 50 deg).
'get' saves each photo's 2048 px copy as <out dir>/<id>.jpg (skips ones already there).

Photos are CC BY-SA 4.0, "Mapillary and its contributors": they are read by eye, never pasted onto the model,
and stay out of git. Needs MAPILLARY_TOKEN (never printed) and graph.mapillary.com + *.fbcdn.net allowed.
"""
import glob
import gzip
import json
import math
import os
import sys
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
SETS = os.environ.get("STREET_SETS", "/mnt/project-files/street-data/sets")


def images():
    seen, out = set(), []
    files = [os.path.join(REPO, "reference", "sites", "spire", "street", "mapillary.json.gz")]
    files += sorted(glob.glob(os.path.join(SETS, "*", "mapillary.json.gz")))
    files += [f for f in os.environ.get("MLY_EXTRA", "").split(":") if f]
    for f in files:
        if not os.path.exists(f):
            continue
        for im in json.load(gzip.open(f)).get("images", []):
            if im["id"] not in seen:
                seen.add(im["id"])
                out.append(im)
    return out


def near(x, y, r=60.0, year=2016, facing=False):
    rows = []
    for im in images():
        d = math.hypot(im["x"] - x, im["y"] - y)
        if d > r or im.get("year", 0) < year:
            continue
        bearing = math.degrees(math.atan2(x - im["x"], y - im["y"])) % 360       # compass bearing camera -> spot
        off = (bearing - im.get("dir", 0) + 180) % 360 - 180
        if facing and not im.get("pano") and abs(off) > 50:
            continue
        rows.append((d, im, off))
    rows.sort(key=lambda t: t[0])
    return rows


def get(out, ids):
    tok = os.environ.get("MAPILLARY_TOKEN")
    if not tok:
        sys.exit("MAPILLARY_TOKEN is not set")
    os.makedirs(out, exist_ok=True)
    for i in ids:
        dst = os.path.join(out, "%s.jpg" % i)
        if os.path.exists(dst):
            continue
        q = urllib.parse.urlencode({"fields": "thumb_2048_url,captured_at,compass_angle,camera_type"})
        req = urllib.request.Request("https://graph.mapillary.com/%s?%s" % (i, q), headers={"Authorization": "OAuth " + tok})
        meta = json.load(urllib.request.urlopen(req, timeout=60))
        body = urllib.request.urlopen(meta["thumb_2048_url"], timeout=120).read()
        open(dst, "wb").write(body)
        print(dst, len(body))


if __name__ == "__main__":
    a = sys.argv[1:]
    if a and a[0] == "near":
        fac = "--facing" in a
        a = [v for v in a if v != "--facing"]
        x, y = float(a[1]), float(a[2])
        r = float(a[3]) if len(a) > 3 else 60.0
        yr = int(a[4]) if len(a) > 4 else 2016
        for d, im, off in near(x, y, r, yr, fac):
            print("%s  %5.1f m  at %.1f,%.1f  dir %5.1f  off %+5.0f  %s %s" % (im["id"], d, im["x"], im["y"], im.get("dir", 0), off,
                                                                           im.get("year"), "pano" if im.get("pano") else im.get("cam", "")))
    elif a and a[0] == "get":
        get(a[1], a[2:])
    else:
        print(__doc__)
