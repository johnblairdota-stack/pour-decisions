"""Shopfronts on the street face of the buildings noted by eye (tools/city/facades_seen.json, "front": "shop").

The building itself (walls, upper windows, awning slab) comes from its recipe in city_wide. This adds what a
person on the footpath looks at: a row of shop windows between piers, a door to each shop, the stall riser
under the glass, and the sign band with the names that are really on it.
"""
import gzip
import json
import math
import os

import layout as L
import common as C

BAY = 5.0                                                   # a shop is about this wide when the notes do not say


def _hx(s):
    return tuple(int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def _lin(c):
    return tuple(v ** 2.2 for v in c)


def street_edges(ring, R, reach=30.0):
    """The edges of a footprint that face a road: (ax, ay, bx, by, outward normal angle, distance to the road)."""
    n = len(ring)
    area = sum(ring[i][0] * ring[(i + 1) % n][1] - ring[(i + 1) % n][0] * ring[i][1] for i in range(n))
    out = []
    for i in range(n):
        (ax, ay), (bx, by) = ring[i], ring[(i + 1) % n]
        ln = math.dist((ax, ay), (bx, by))
        if ln < 4.0:
            continue
        s = 1.0 if area > 0 else -1.0
        nx, ny = s * (by - ay) / ln, -s * (bx - ax) / ln    # outward
        mx, my = (ax + bx) / 2, (ay + by) / 2
        d, h, side, half, fx, fy = R.near(mx, my)
        to = (fx - mx, fy - my)
        tl = math.hypot(*to) or 1.0
        if d < reach and (to[0] * nx + to[1] * ny) / tl > 0.6:
            out.append((ax, ay, bx, by, math.atan2(ny, nx), d))
    return out


def build(T, G, R, col, skip=()):
    """Returns the count of shopfronts. T collects the sign words (street_detail turns them into text)."""
    fp = os.path.join(L.REPO, "tools", "city", "facades_seen.json")
    bp = os.path.join(L.REF, "wide", "buildings_wide.json.gz")
    if not (os.path.exists(fp) and os.path.exists(bp)):
        return {"shopfronts": 0}
    seen = [e for e in json.load(open(fp))["buildings"] if e.get("front") == "shop"]
    if not seen:
        return {"shopfronts": 0}
    d = json.load(gzip.open(bp))
    recs = d["buildings"] if isinstance(d, dict) else d
    x0, y0, x1, y1 = G.x0, G.y0, G.x1, G.y1
    near = []
    for b in recs:
        r = b["tiers"][0]["ring"]
        c = (sum(p[0] for p in r) / len(r), sum(p[1] for p in r) / len(r))
        if x0 < c[0] < x1 and y0 < c[1] < y1:
            near.append((c, b))
    bufs = {}

    def buf(rgb):
        key = "%02x%02x%02x" % tuple(int(v * 255) for v in rgb)
        if key not in bufs:
            bufs[key] = (C.MeshBuf(), rgb)
        return bufs[key][0]

    glass, frame = C.MeshBuf(), buf((0.05, 0.05, 0.055))
    count = bays = 0
    for e in seen:
        if e.get("osm") in skip:                            # modelled piece by piece in street_hero
            continue
        dist, b = min(((math.dist(c, e["at"]), q) for c, q in near), key=lambda t: t[0], default=(1e9, None))
        if dist > 15:
            continue
        look = e["look"]
        wall = _lin(_hx(look["wall"]))
        fascia = _lin(_hx(e.get("fascia") or look["wall"]))
        words = (0.9, 0.9, 0.88) if sum(fascia) < 0.9 else (0.03, 0.03, 0.03)
        signs = list(e.get("signs") or [])
        proud = 2.9 if look.get("awning") else 0.14        # the sign band sits on the awning's front edge when there is one
        edges = sorted(street_edges(b["tiers"][0]["ring"], R), key=lambda t: t[5])
        if not edges:
            continue
        nearest = edges[0][5]
        k = 0
        for ax, ay, bx, by, a, d in edges:
            if d > nearest + 6.0:                           # the face on the street, not the one across the car park
                continue
            ln = math.dist((ax, ay), (bx, by))
            ux, uy = (bx - ax) / ln, (by - ay) / ln
            nx, ny = math.cos(a), math.sin(a)
            h = math.atan2(uy, ux)
            n = max(1, int(round(ln / (e.get("bay") or BAY))))
            w = ln / n
            z = min(G.z(ax, ay), G.z(bx, by))
            for i in range(n):
                cx, cy = ax + ux * w * (i + 0.5), ay + uy * w * (i + 0.5)
                px, py = cx + nx * 0.09, cy + ny * 0.09
                buf(wall).box(px, py, z, w - 0.5, 0.18, 0.45, h)                      # stall riser
                door = 1.0
                gw = (w - 0.5 - door - 0.24) / 2                                     # glass, door, glass
                for sgn in (-1, 1):
                    o = sgn * (door / 2 + 0.12 + gw / 2)
                    glass.box(px + ux * o, py + uy * o, z + 0.45, gw, 0.1, 2.25, h)
                    frame.box(px + ux * o, py + uy * o, z + 2.7, gw + 0.1, 0.14, 0.08, h)
                    frame.box(px + ux * (o + sgn * gw / 2), py + uy * (o + sgn * gw / 2), z + 0.45, 0.07, 0.14, 2.3, h)
                glass.box(px, py, z + 0.05, door - 0.1, 0.08, 2.1, h)                # the door
                frame.box(px, py, z + 2.15, door, 0.14, 0.1, h)
                for sgn in (-1, 1):
                    frame.box(px + ux * sgn * door / 2, py + uy * sgn * door / 2, z, 0.07, 0.14, 2.2, h)
                    buf(wall).box(cx + nx * 0.1 + ux * sgn * (w / 2 - 0.12), cy + ny * 0.1 + uy * sgn * (w / 2 - 0.12), z, 0.26, 0.24, 3.0, h)   # pier
                bays += 1
                if signs:
                    name = signs[k % len(signs)]
                    k += 1
                    size = min(0.34, (w - 1.0) / max(len(name), 4) * 1.5)
                    T.append((name, (cx + nx * (proud + 0.08), cy + ny * (proud + 0.08), z + 3.28), a, size, words))
            mx, my = (ax + bx) / 2, (ay + by) / 2
            buf(fascia).box(mx + nx * proud, my + ny * proud, z + 2.98, ln, 0.12, 0.6, h)   # the sign band
            count += 1
    objs = []
    ob = glass.object("street_shop_glass", col, "road")
    if ob:
        ob.data.materials[0] = C.material_rgb("street_shop_glass", (0.03, 0.045, 0.05), shader="glass")
        objs.append(ob.name)
    for key, (mb, rgb) in bufs.items():
        ob = mb.object("street_shop_" + key, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_shop_" + key, rgb, shader="render")
            objs.append(ob.name)
    return {"shopfronts": count, "shop_bays": bays, "objects": objs}
