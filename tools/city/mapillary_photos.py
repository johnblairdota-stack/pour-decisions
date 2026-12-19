#!/usr/bin/env python3
"""Download the Mapillary street photos taken near a spot, for reading building fronts by eye.

    MAPILLARY_TOKEN=... python3 tools/city/mapillary_photos.py <set dir> <out dir> x y radius [max=400] [size=2048]
        [since=2019] [step=6]

Reads <set dir>/mapillary.json.gz (mapillary_fetch.py), keeps the photos within `radius` m of local (x, y) taken in
or after `since`, thins them so no two kept photos of the same heading (within 30 deg) stand closer than `step` m,
and fetches each one's thumbnail (thumb_<size>_url, from *.fbcdn.net) to <out dir>/<id>.jpg. <out dir>/photos.json
lists them with spot, heading, year, creator and lens (photo_pose.py straightens wide ones): the credit for every note read off them ("Mapillary and its
contributors", CC BY-SA 4.0). Photos are never committed. Photos already there are skipped.
"""
import gzip
import json
import math
import os
import sys
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

API = "https://graph.mapillary.com/"


def meta(pid, size):
    tok = os.environ.get("MAPILLARY_TOKEN") or sys.exit("MAPILLARY_TOKEN is not set")
    q = urllib.parse.urlencode({"fields": "thumb_%d_url,creator,captured_at,computed_compass_angle,camera_parameters" % size})
    req = urllib.request.Request(API + pid + "?" + q, headers={"Authorization": "OAuth " + tok})
    for k in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return json.load(r)
        except Exception:  # noqa: BLE001  busy server: try again
            if k == 3:
                return None


def fetch(item, out, size):
    path = os.path.join(out, item["id"] + ".jpg")
    m = meta(item["id"], size)
    if not m or ("thumb_%d_url" % size) not in m:
        return None
    item["creator"] = (m.get("creator") or {}).get("username", "")
    if m.get("computed_compass_angle") is not None:
        item["dir"] = round(m["computed_compass_angle"], 1)
    if m.get("camera_parameters"):
        item["lens"] = [round(v, 5) for v in m["camera_parameters"]]      # f, k1, k2: photo_pose.py "lens"
    if not os.path.exists(path):
        for k in range(3):
            try:
                with urllib.request.urlopen(m["thumb_%d_url" % size], timeout=120) as r:
                    open(path, "wb").write(r.read())
                break
            except Exception:  # noqa: BLE001
                if k == 2:
                    return None
    return item


def pick(images, x, y, radius, since, step, most):
    near = [i for i in images if math.hypot(i["x"] - x, i["y"] - y) < radius and i["year"] >= since and not i["pano"]]
    near.sort(key=lambda i: (-i["year"], math.hypot(i["x"] - x, i["y"] - y)))     # newest first
    kept = []
    for i in near:
        if any(math.hypot(i["x"] - k["x"], i["y"] - k["y"]) < step and abs((i["dir"] - k["dir"] + 180) % 360 - 180) < 30 for k in kept):
            continue
        kept.append(i)
        if len(kept) >= most:
            break
    return kept


def main():
    a = [s for s in sys.argv[1:] if "=" not in s]
    kw = dict(s.split("=", 1) for s in sys.argv[1:] if "=" in s)
    sdir, out, x, y, r = a[0], a[1], float(a[2]), float(a[3]), float(a[4])
    size = int(kw.get("size", 2048))
    os.makedirs(out, exist_ok=True)
    imgs = json.load(gzip.open(os.path.join(sdir, "mapillary.json.gz")))["images"]
    want = pick(imgs, x, y, r, int(kw.get("since", 2019)), float(kw.get("step", 6)), int(kw.get("max", 400)))
    with ThreadPoolExecutor(8) as ex:
        got = [g for g in ex.map(lambda i: fetch(dict(i), out, size), want) if g]
    old = os.path.join(out, "photos.json")
    have = {p["id"]: p for p in (json.load(open(old))["photos"] if os.path.exists(old) else [])}
    have.update({g["id"]: g for g in got})
    json.dump({"credit": "Mapillary and its contributors, CC BY-SA 4.0 (mapillary.com)", "photos": list(have.values())},
              open(old, "w"), indent=0)
    print("%d of %d photos in %s" % (len(got), len(want), out))


if __name__ == "__main__":
    main()
