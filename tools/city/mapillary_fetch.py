#!/usr/bin/env python3
"""What Mapillary has seen along the streets of one set of street tiles, in Spire local metres.

    MAPILLARY_TOKEN=... python3 tools/city/mapillary_fetch.py <set dir> [<set dir> ...]

Writes <set dir>/mapillary.json.gz:
  features   things Mapillary's detector found in many photos and placed on the map (power poles, street
             lights, signs, bins, ...): {"k": object_value, "x", "y", "seen": [first year, last year]}
  images     every street photo: {"id", "x", "y", "dir" (compass, deg), "pano", "year", "cam"} so the
             facade tools can pick the photos that face a building

Mapillary data is CC BY-SA 4.0: credit "Mapillary and its contributors". The token comes from the environment
(MAPILLARY_TOKEN) and is never written anywhere. Needs graph.mapillary.com allowed; the photos themselves come
from *.fbcdn.net, which only the facade tools fetch.
"""
import datetime
import gzip
import json
import os
import sys
import time
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender", "spire"))
import layout as L  # noqa: E402

API = "https://graph.mapillary.com/"
CREDIT = "Mapillary and its contributors, CC BY-SA 4.0 (mapillary.com)"


def local_to_ll(x, y):
    """Spire local metres -> (lat, lon), by Newton steps on layout.to_local."""
    lat, lon = L.ORIGIN_LATLON
    for _ in range(6):
        fx, fy = L.to_local(lat, lon)
        e = 1e-5
        ax, ay = L.to_local(lat + e, lon)
        bx, by = L.to_local(lat, lon + e)
        j = ((ax - fx) / e, (bx - fx) / e, (ay - fy) / e, (by - fy) / e)
        det = j[0] * j[3] - j[1] * j[2]
        rx, ry = x - fx, y - fy
        lat += (j[3] * rx - j[1] * ry) / det
        lon += (-j[2] * rx + j[0] * ry) / det
    return lat, lon


def get(path, tries=5, **q):
    tok = os.environ.get("MAPILLARY_TOKEN")
    if not tok:
        sys.exit("MAPILLARY_TOKEN is not set")
    req = urllib.request.Request(API + path + "?" + urllib.parse.urlencode(q), headers={"Authorization": "OAuth " + tok})
    for k in range(tries):
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return json.load(r).get("data", [])
        except Exception as ex:  # noqa: BLE001  busy server: back off and try again
            if k == tries - 1:
                raise
            print("  retry", path, str(ex)[:80])
            time.sleep(3 * (k + 1))


def cells(box, step=500.0):
    """A box cut into cells small enough that no one call meets Mapillary's 2,000 item cap."""
    x0, y0, x1, y1 = box
    x = x0
    while x < x1:
        y = y0
        while y < y1:
            yield (x, y, min(x + step, x1), min(y + step, y1))
            y += step
        x += step


def fetch(box, path, fields):
    out = {}
    todo = list(cells(box))
    while todo:
        c = todo.pop()
        (s, w), (n, e) = local_to_ll(c[0], c[1]), local_to_ll(c[2], c[3])
        big = c[2] - c[0] > 60
        try:
            d = get(path, tries=2 if big else 5, bbox="%.7f,%.7f,%.7f,%.7f" % (w, s, e, n), fields=fields, limit=2000)
        except Exception:  # noqa: BLE001  a busy cell times out on the server (HTTP 500): ask for its quarters
            if not big:
                raise
            d = [None] * 2000
        if len(d) >= 2000 and big:                 # full: cut it in four and ask again
            mx, my = (c[0] + c[2]) / 2, (c[1] + c[3]) / 2
            todo += [(c[0], c[1], mx, my), (mx, c[1], c[2], my), (c[0], my, mx, c[3]), (mx, my, c[2], c[3])]
            continue
        for f in d:
            out[f["id"]] = f
    return list(out.values())


def year(ms):
    return datetime.datetime.fromtimestamp(ms / 1000, datetime.timezone.utc).year if ms else None


def one(d):
    doc = json.load(L.ropen(os.path.join(d, "features.json.gz")))
    feats, ims = [], []
    for box in doc["boxes"]:
        for f in fetch(box, "map_features", "id,object_value,geometry,first_seen_at,last_seen_at"):
            lon, lat = f["geometry"]["coordinates"]
            x, y = L.to_local(lat, lon)
            if box[0] <= x < box[2] and box[1] <= y < box[3]:
                feats.append({"k": f["object_value"], "x": round(x, 2), "y": round(y, 2),
                              "seen": [year(_ms(f.get("first_seen_at"))), year(_ms(f.get("last_seen_at")))]})
        for im in fetch(box, "images", "id,computed_geometry,geometry,computed_compass_angle,compass_angle,captured_at,is_pano,camera_type"):
            g = im.get("computed_geometry") or im.get("geometry")
            if not g:
                continue
            lon, lat = g["coordinates"]
            x, y = L.to_local(lat, lon)
            if box[0] <= x < box[2] and box[1] <= y < box[3]:
                a = im.get("computed_compass_angle", im.get("compass_angle"))
                ims.append({"id": im["id"], "x": round(x, 2), "y": round(y, 2), "dir": round(a, 1) if a is not None else None,
                            "pano": bool(im.get("is_pano")), "year": year(im.get("captured_at")), "cam": im.get("camera_type")})
    out = {"credit": CREDIT, "tiles": doc["tiles"], "fetched": datetime.date.today().isoformat(),
           "features": sorted(feats, key=lambda f: (f["k"], f["x"], f["y"])), "images": sorted(ims, key=lambda i: i["id"])}
    with gzip.open(os.path.join(d, "mapillary.json.gz"), "wt") as fh:
        json.dump(out, fh, separators=(",", ":"))
    return len(feats), len(ims)


def _ms(v):
    """first_seen_at comes as epoch ms or as an ISO time, depending on the endpoint's mood."""
    if isinstance(v, (int, float)):
        return v
    if isinstance(v, str):
        try:
            return datetime.datetime.fromisoformat(v.replace("Z", "+00:00")).timestamp() * 1000
        except ValueError:
            return None
    return None


if __name__ == "__main__":
    for d in sys.argv[1:]:
        nf, ni = one(d)
        print(d, "features", nf, "images", ni)
