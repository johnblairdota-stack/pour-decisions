#!/usr/bin/env python3
"""Street-level data for the street-detail tiles (no bpy): everything a person standing in the street would see
that the map or the council can place for us.

    python3 tools/sites/street_data.py <PourDecisions-sites>/data <street-data>                     the pilot, into the repo
    python3 tools/sites/street_data.py <PourDecisions-sites>/data <street-data> <set dir> <E_N> ...   any tiles, as one set

Tiles: tools/city/street_tiles.json (1 km MGA56 tiles, "E_N" in km) for the pilot. The rest of the city is cut into
sets of a few tiles each (tools/city/street_sets.py), kept in the project files, not in git. Inputs:
  <data>/<area>/osm/osm_all.json.gz          OpenStreetMap, every area (roads_wide.load_osm)
  <data>/cbd/elvis/grid2019/<E>_<N>/gnd.f32  2019 LiDAR ground, 1 m
  <street-data>/bcc/*.geojson                Brisbane City Council open data (CC BY 4.0): bus stops, gully
                                             inlets, parking signs, parking lines, signal sites
Writes reference/sites/spire/street/:
  features.json.gz          roads, rail, and every point thing, in Spire local metres
  ground_<E>_<N>.i16.gz     the 1 m ground in centimetres AHD (rows north to south), -32768 = no ground (water)
  cover_<E>_<N>.bits.gz     1 bit a metre: something stands more than 2 m over this ground (a roof, a tree crown)
"""
import gzip
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "spire"))
sys.path.insert(0, HERE)
import layout as L  # noqa: E402
import roads_wide as RW  # noqa: E402

OUT = os.path.join(L.REF, "street")
E0, N0 = L.ORIGIN_MGA56
PAD = 30.0                                                  # roads are kept this far past the tiles so junctions are whole
CAR = RW.ROAD
VEG_MIN = 2.5                                               # leaves this far above the ground are a tree crown
POINT_KINDS = {("highway", "street_lamp"): "lamp", ("amenity", "bench"): "bench", ("amenity", "waste_basket"): "bin",
               ("amenity", "post_box"): "post_box", ("amenity", "telephone"): "phone", ("barrier", "bollard"): "bollard",
               ("man_made", "street_cabinet"): "cabinet", ("amenity", "bicycle_parking"): "bike_rack",
               ("amenity", "drinking_water"): "bubbler", ("railway", "signal"): "rail_signal",
               ("railway", "level_crossing"): "level_crossing", ("railway", "buffer_stop"): "buffer_stop",
               ("highway", "traffic_signals"): "signal", ("highway", "stop"): "stop", ("highway", "give_way"): "give_way",
               ("highway", "crossing"): "crossing", ("highway", "bus_stop"): "osm_bus_stop"}


def tiles():
    return json.load(open(os.path.join(REPO, "tools", "city", "street_tiles.json")))["tiles"]


def tile_box(key):
    e, n = [int(v) for v in key.split("_")]
    return e * 1000.0 - E0, n * 1000.0 - N0, (e + 1) * 1000.0 - E0, (n + 1) * 1000.0 - N0


def inside(boxes, x, y, pad=0.0):
    return any(b[0] - pad <= x < b[2] + pad and b[1] - pad <= y < b[3] + pad for b in boxes)


def heading_at(pts, i):
    a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
    return math.atan2(b[1] - a[1], b[0] - a[0])


def ground(data, key):
    e, n = [int(v) * 1000 for v in key.split("_")]
    f = os.path.join(data, "cbd", "elvis", "grid2019", "%d_%d" % (e, n), "gnd.f32")
    a = np.fromfile(f, "<f4").reshape(1000, 1000)
    dsm = np.fromfile(os.path.join(os.path.dirname(f), "dsm.f32"), "<f4").reshape(1000, 1000)
    hole = ~np.isfinite(a)                                  # no ground return: under a roof or a tree (filled), or water (left out)
    if hole.any() and not hole.all():
        from scipy import ndimage
        idx = ndimage.distance_transform_edt(hole, return_distances=False, return_indices=True)
        near = a[idx[0], idx[1]]
        soft = ndimage.uniform_filter(np.where(hole, near, a), 9)
        a = np.where(hole, soft, a)
    a = np.where(hole & ~np.isfinite(dsm), np.nan, a)
    out = np.where(np.isfinite(a), np.clip(np.round(a * 100), -32000, 32000), -32768).astype("<i2")
    cover = np.isfinite(a) & np.isfinite(dsm) & (dsm - a > 2.0)     # a roof or a tree crown above: the aerial does not show this ground
    with gzip.GzipFile(os.path.join(OUT, "cover_%s.bits.gz" % key), "wb", mtime=0) as g:
        g.write(np.packbits(cover).tobytes())
    with gzip.GzipFile(os.path.join(OUT, "ground_%s.i16.gz" % key), "wb", mtime=0) as g:
        g.write(out.tobytes())
    return int(np.isfinite(a).sum())


def tree_crowns(data, keys):
    """Every LiDAR tree top in the street tiles with the real spread of its crown: the canopy cells (vegetation
    more than 2 m up) that are nearer to this top than to any other, as a radius."""
    import csv
    from scipy.spatial import cKDTree
    boxes = [tile_box(k) for k in keys]
    tops = []
    with L.ropen(os.path.join(L.REF, "wide", "tree_points_wide.csv.gz")) as f:
        for r in csv.DictReader(f):
            x, y = float(r["x_local"]), float(r["y_local"])
            if inside(boxes, x, y, 12.0) and float(r["height_m"]) >= 3.0:
                tops.append((x, y, float(r["height_m"]), float(r["ground_ahd"])))
    if not tops:
        return []
    kd = cKDTree([(t[0], t[1]) for t in tops])
    cells = np.zeros(len(tops))
    for key, b in zip(keys, boxes):
        e, n = [int(v) * 1000 for v in key.split("_")]
        d = os.path.join(data, "cbd", "elvis", "grid2019", "%d_%d" % (e, n))
        veg = np.fromfile(os.path.join(d, "veg.f32"), "<f4").reshape(1000, 1000)
        gnd = np.frombuffer(gzip.open(os.path.join(OUT, "ground_%s.i16.gz" % key)).read(), "<i2").reshape(1000, 1000) / 100.0
        rows, cols = np.nonzero(np.isfinite(veg) & (gnd > -300) & (veg - gnd > VEG_MIN))    # veg.f32 is the leaf top in AHD
        dist, idx = kd.query(np.stack([b[0] + cols + 0.5, b[3] - rows - 0.5], axis=1), distance_upper_bound=12.0)
        ok = np.isfinite(dist)
        np.add.at(cells, idx[ok], 1)
    out = []
    for (x, y, h, g), c in zip(tops, cells):
        if inside(boxes, x, y):
            out.append([round(x, 1), round(y, 1), round(h, 1), round(float(min(max(math.sqrt(c / math.pi), 1.2), 11.0)), 1), round(g, 2)])
    return out


def main(data, street, out=None, keys=None):
    global OUT
    OUT = out or OUT
    os.makedirs(OUT, exist_ok=True)
    keys = keys or tiles()
    boxes = [tile_box(k) for k in keys]
    els = RW.load_osm(data)["elements"]
    nodes = {e["id"]: L.to_local(e["lat"], e["lon"]) for e in els if e["type"] == "node"}
    roads, rail, platforms, points, node_ways = [], [], [], [], {}
    for e in els:
        if e["type"] != "way":
            continue
        t = e.get("tags") or {}
        pts = [nodes[n] for n in e["nodes"] if n in nodes]
        if len(pts) < 2 or not any(inside(boxes, x, y, PAD) for x, y in pts):
            continue
        under = "tunnel" in t or (L.tag_float(t, "layer") or 0) < 0
        if t.get("highway") in CAR and not under and t.get("area") != "yes":
            lanes = L.tag_float(t, "lanes")
            oneway = t.get("oneway") in ("yes", "1", "true") or t.get("junction") == "roundabout"
            w = {"id": e["id"], "cls": t["highway"], "name": t.get("name", ""), "oneway": oneway,
                 "lanes": int(lanes) if lanes else None, "width": round(RW.width(t, "road"), 2),
                 "bridge": "bridge" in t, "service": t.get("service", ""), "maxspeed": t.get("maxspeed", ""),
                 "pts": [[round(x, 2), round(y, 2)] for x, y in pts], "nodes": [n for n in e["nodes"] if n in nodes]}
            for k in ("turn:lanes", "turn:lanes:forward", "turn:lanes:backward", "lanes:forward", "lanes:backward",
                      "cycleway", "cycleway:left", "cycleway:right", "cycleway:both", "sidewalk"):
                if k in t:
                    w[k] = t[k]
            roads.append(w)
            for i, n in enumerate(w["nodes"]):
                node_ways.setdefault(n, []).append((len(roads) - 1, i))
        elif t.get("railway") in ("rail", "light_rail") and not under:
            rail.append({"id": e["id"], "name": t.get("name", ""), "service": t.get("service", ""),
                         "electrified": t.get("electrified", "") not in ("", "no"), "bridge": "bridge" in t,
                         "pts": [[round(x, 2), round(y, 2)] for x, y in pts], "nodes": [n for n in e["nodes"] if n in nodes]})
        elif t.get("railway") == "platform" or t.get("public_transport") == "platform" and t.get("train") == "yes":
            platforms.append({"id": e["id"], "name": t.get("name", ""), "ref": t.get("ref", ""),
                              "closed": e["nodes"][0] == e["nodes"][-1], "pts": [[round(x, 2), round(y, 2)] for x, y in pts]})
    rail_node = {}
    for i, r in enumerate(rail):
        for j, n in enumerate(r["nodes"]):
            rail_node.setdefault(n, (i, j))
    for e in els:                                           # point things, each with the road it stands on where it has one
        if e["type"] != "node" or not e.get("tags"):
            continue
        x, y = nodes[e["id"]]
        if not inside(boxes, x, y):
            continue
        t = e["tags"]
        kind = next((v for (k, val), v in POINT_KINDS.items() if t.get(k) == val), None)
        if not kind:
            continue
        p = {"k": kind, "x": round(x, 2), "y": round(y, 2), "osm": e["id"]}
        on = node_ways.get(e["id"])
        if on:
            wi, i = on[0]
            w = roads[wi]
            p["way"], p["h"], p["width"] = w["id"], round(heading_at(w["pts"], i), 3), w["width"]
            p["end"] = 1 if i >= len(w["pts"]) / 2 else -1     # which end of its road it is nearer (the junction it faces)
            p["oneway"] = w["oneway"]
        if e["id"] in rail_node:
            ri, j = rail_node[e["id"]]
            p["rail_h"] = round(heading_at(rail[ri]["pts"], j), 3)
        for k in ("direction", "crossing", "crossing:markings", "name", "ref", "shelter", "bench", "lamp_mount", "traffic_signals"):
            if k in t:
                p[k] = t[k]
        points.append(p)
    junctions = []                                          # where two or more named streets meet: a street name blade stands there
    for n, lst in node_ways.items():
        names = sorted({roads[wi]["name"] for wi, _ in lst if roads[wi]["name"]})
        x, y = nodes[n]
        if len(names) >= 2 and inside(boxes, x, y):
            arms = []
            for wi, i in lst:
                w = roads[wi]
                for j in (i - 1, i + 1):
                    if 0 <= j < len(w["pts"]):
                        q = w["pts"][j]
                        arms.append({"name": w["name"], "h": round(math.atan2(q[1] - y, q[0] - x), 3), "width": w["width"], "cls": w["cls"]})
            junctions.append({"x": round(x, 2), "y": round(y, 2), "osm": n, "arms": arms})
    council = {}
    for name, keep in (("brisbane-bus-stops", ("hastus", "description", "bus_stop_type", "streetname")),
                       ("stormwater-gully-existing", ("subtypecd", "inlettype", "inletsize", "orientation", "linteltype", "lintellength", "gratetype", "sl")),
                       ("parking-sign-locations", ("parkingrestrictiontype", "signcategory", "signdirection", "parkingrestrictiondaysandtimes", "street")),
                       ("traffic-management-signal-locations", ("tsc",)),
                       ("parking-line-locations", ("pavementmarkingsubtype", "markingcolour", "parkingrestrictiontype"))):
        f = os.path.join(street, "bcc", name + ".geojson")
        if not os.path.exists(f):
            print("missing", f)
            continue
        rows = []
        for ft in json.load(open(f, encoding="utf-8"))["features"]:
            g = ft.get("geometry")
            if not g:
                continue
            if g["type"] == "Point":
                x, y = L.to_local(g["coordinates"][1], g["coordinates"][0])
                if inside(boxes, x, y):
                    rows.append(dict({"x": round(x, 2), "y": round(y, 2)}, **{k: ft["properties"].get(k) for k in keep}))
            elif g["type"] in ("LineString", "MultiLineString"):
                for line in ([g["coordinates"]] if g["type"] == "LineString" else g["coordinates"]):
                    pts = [L.to_local(c[1], c[0]) for c in line]
                    if any(inside(boxes, x, y) for x, y in pts):
                        rows.append(dict({"pts": [[round(x, 2), round(y, 2)] for x, y in pts]}, **{k: ft["properties"].get(k) for k in keep}))
        council[name] = rows
    cells = {k: ground(data, k) for k in keys}
    trees = tree_crowns(data, keys)
    doc = {"note": "Street-level data for the street-detail tiles (tools/sites/street_data.py), Spire local metres.",
           "credit": "(c) OpenStreetMap contributors (ODbL). Brisbane City Council open data, CC BY 4.0. "
                     "2019 LiDAR (c) State of Queensland, CC BY 4.0.",
           "tiles": keys, "boxes": [[round(v, 2) for v in b] for b in boxes], "roads": roads, "rail": rail, "platforms": platforms,
           "points": points, "junctions": junctions, "council": council,
           "trees_note": "x, y, height, crown radius (from the LiDAR canopy nearest each tree top), ground AHD", "trees": trees}
    with L.wopen(os.path.join(OUT, "features.json.gz")) as f:
        json.dump(doc, f, separators=(",", ":"))
    kinds = {}
    for p in points:
        kinds[p["k"]] = kinds.get(p["k"], 0) + 1
    print(json.dumps({"tiles": keys, "roads": len(roads), "rail": len(rail), "platforms": len(platforms), "points": kinds,
                      "junctions": len(junctions), "council": {k: len(v) for k, v in council.items()}, "ground_cells": cells}))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], *((sys.argv[3], sys.argv[4:]) if len(sys.argv) > 4 else ()))
