"""A street front for every house, shop and block of flats, built by rule (no notes, no photos): what a Brisbane house shows the street.

The buildings from the LiDAR are right in place, size and roof, but each is a box with windows painted on. Until
a house has been looked at (tools/city/facades_seen.json) or modelled by hand (hero_buildings.json), this gives
its street face the things every house there has: a front verandah on posts with a rail and its own skillion
roof, a door and two framed windows behind it, front steps where the floor is raised on stumps, and a front
fence with a gate at the footpath. Which of each a house gets is drawn from its own id, so a street is varied
and a house is the same in every render. Everything built here is a guess of the usual, never a claim about
that house: the notes and the hand models always win.

Shops (OSM retail, commercial, a cafe and the like) get shop windows between piers, a door to each, a sign band
(with the OSM name when there is one, never a made-up name) and an awning over the footpath. Blocks of flats get
a balcony and a glass door to each unit up the street face, a glazed entry under a canopy, and a low wall with a
hedge at the footpath.
"""
import gzip
import json
import math
import os
import random

import layout as L
import common as C
import street_fronts as SF

HOUSE = ("house", "detached", "residential", "semidetached_house", "bungalow", "terrace")
TRIM = [(0.82, 0.82, 0.8), (0.75, 0.73, 0.66), (0.8, 0.8, 0.8), (0.1, 0.11, 0.12)]
FENCE = ["picket", "picket", "paling", "brick", "hedge", "none"]


def is_house(b, area, h):
    t = b.get("tags") or {}
    if t.get("shop") or t.get("amenity") or t.get("office") or t.get("name"):
        return False
    return 60.0 < area < 420.0 and 2.5 < h < 10.0 and (t.get("building") in HOUSE or t.get("outline", "").startswith("lidar"))


FOOD = ("cafe", "fast_food", "restaurant", "pub", "bar", "pharmacy", "bank", "dentist", "doctors", "post_office", "ice_cream")
BAND = [(0.06, 0.06, 0.065), (0.8, 0.79, 0.74), (0.1, 0.16, 0.24), (0.3, 0.08, 0.07), (0.12, 0.22, 0.16), (0.5, 0.5, 0.5)]
SHED = ((0.72, 0.72, 0.70), (0.62, 0.64, 0.66), (0.78, 0.76, 0.71), (0.5, 0.52, 0.55))   # the painted sheet of a works shed


def kind_of(b, area, h):
    """'shop' or 'flats' for the larger buildings that get a street front by rule; None for the rest
    (schools, churches, hospitals, towers: those keep the plain box until someone looks at them)."""
    t = b.get("tags") or {}
    use = t.get("building")
    if use in ("garage", "garages", "shed", "roof", "carport", "school", "university", "hospital", "church", "construction", "container"):
        return None
    if (t.get("shop") or t.get("amenity") in FOOD or use in ("retail", "commercial")) and 3.0 < h < 16.0 and 50.0 < area < 4000.0:
        return "shop"
    if (use == "apartments" or (use in ("residential", "yes") and h >= 8.5 and area >= 250.0 and not t.get("amenity"))) and 5.5 < h < 45.0 and 150.0 < area < 9000.0:
        return "flats"
    if use in ("industrial", "warehouse", "service") or (use in ("yes", "commercial", "retail") and area >= 400.0):
        if 3.2 < h < 16.0 and area >= 300.0:                             # the big low sheds of a works area (Northshore Hamilton)
            return "shed"
    return None


def build(G, R, col, skip=(), T=None):
    bp = os.path.join(L.REF, "wide", "buildings_wide.json.gz")
    if not os.path.exists(bp):
        return {"houses": 0}
    d = json.load(gzip.open(bp))
    recs = d["buildings"] if isinstance(d, dict) else d
    bufs = {}

    def K(rgb):
        key = "%02x%02x%02x" % tuple(min(255, int(v * 255)) for v in rgb)
        if key not in bufs:
            bufs[key] = (C.MeshBuf(), rgb)
        return bufs[key][0]

    glass = C.MeshBuf()
    n = verandahs = fences = shops = flats = sheds = 0

    def shop(b, edges, rnd):
        """A row of shop windows between piers, a door to each, a sign band, and an awning over the footpath."""
        t = b.get("tags") or {}
        wall, frame = K(TRIM[rnd.randrange(3)]), K((0.05, 0.05, 0.055))
        brgb = BAND[rnd.randrange(len(BAND))]
        band = K(brgb)
        awn = rnd.random() < 0.7
        named = False
        for ax, ay, bx, by, a, d in edges:
            if d > edges[0][5] + 6.0:
                continue
            ln = math.dist((ax, ay), (bx, by))
            ux, uy, nx, ny = (bx - ax) / ln, (by - ay) / ln, math.cos(a), math.sin(a)
            h = math.atan2(uy, ux)
            nb = max(1, int(round(ln / 5.0)))
            w = ln / nb
            z = min(G.z(ax, ay), G.z(bx, by))
            mx, my = (ax + bx) / 2, (ay + by) / 2
            room = d - R.near(mx, my)[3]                                        # wall to kerb
            out = min(2.8, room - 0.6) if awn and room > 2.4 else 0.0
            for i in range(nb):
                cx, cy = ax + ux * w * (i + 0.5), ay + uy * w * (i + 0.5)
                px, py = cx + nx * 0.09, cy + ny * 0.09
                wall.box(px, py, z, w - 0.5, 0.18, 0.45, h)
                gw = (w - 0.5 - 1.0 - 0.24) / 2
                for sg in (-1, 1):
                    o = sg * (0.5 + 0.12 + gw / 2)
                    glass.box(px + ux * o, py + uy * o, z + 0.45, gw, 0.1, 2.25, h)
                    frame.box(px + ux * o, py + uy * o, z + 2.7, gw + 0.1, 0.14, 0.08, h)
                    frame.box(px + ux * (o + sg * gw / 2), py + uy * (o + sg * gw / 2), z + 0.45, 0.07, 0.14, 2.3, h)
                    frame.box(px + ux * sg * 0.5, py + uy * sg * 0.5, z, 0.07, 0.14, 2.2, h)
                    wall.box(cx + nx * 0.1 + ux * sg * (w / 2 - 0.12), cy + ny * 0.1 + uy * sg * (w / 2 - 0.12), z, 0.26, 0.24, 3.0, h)
                glass.box(px, py, z + 0.05, 0.9, 0.08, 2.1, h)
                frame.box(px, py, z + 2.15, 1.0, 0.14, 0.1, h)
            proud = out if out else 0.14
            band.box(mx + nx * proud, my + ny * proud, z + 2.98, ln, 0.12, 0.55, h)
            if out:
                K((0.42, 0.43, 0.44)).box(mx + nx * out / 2, my + ny * out / 2, z + 3.5, ln, out, 0.1, h)
                K((0.85, 0.85, 0.83)).box(mx + nx * out / 2, my + ny * out / 2, z + 3.42, ln - 0.1, out - 0.1, 0.03, h)     # the soffit
            name = t.get("name")
            if T is not None and name and not named and len(name) <= 28 and ln > 4.0:
                size = min(0.36, (min(ln, 9.0) - 1.0) / max(len(name), 4) * 1.5)
                T.append((name, (mx + nx * (proud + 0.08), my + ny * (proud + 0.08), z + 3.26), a, size, (0.9, 0.9, 0.88) if sum(brgb) < 0.9 else (0.03, 0.03, 0.03)))
                named = True

    def flat(b, edges, rnd, entry=True):
        """A block of flats: a balcony to each unit up the street face with a glass door behind it, and a glazed
        entry under a canopy at the ground."""
        ax, ay, bx, by, a, d = edges[0]
        ln = math.dist((ax, ay), (bx, by))
        if ln < 6.0:
            return False
        ux, uy, nx, ny = (bx - ax) / ln, (by - ay) / ln, math.cos(a), math.sin(a)
        h = math.atan2(uy, ux)
        mx, my = (ax + bx) / 2, (ay + by) / 2
        z = min(G.z(ax, ay), G.z(bx, by))
        lev = min(14, int((b["tiers"][0]["top_ahd"] - z - 0.6) / 3.0))
        nb = max(1, int(ln / 5.0))
        w = ln / nb
        slab, frame = K((0.78, 0.78, 0.76)), K((0.05, 0.05, 0.055))
        bars = rnd.random() < 0.45                                              # a rail of bars, or a glass balustrade
        dep = rnd.choice((1.4, 1.7, 2.0))
        every = rnd.random() < 0.6                                              # a balcony in every bay, or every second
        if lev >= 4 and nb >= 2:                                                # a taller block: blade walls between the units,
            for i in range(nb + 1):                                             # which is what reads from the air
                u = -ln / 2 + w * i
                slab.box(mx + ux * u + nx * dep / 2, my + uy * u + ny * dep / 2, z + 3.0, 0.22, dep, (lev - 1) * 3.0, h)
        for k in range(1, lev):
            fz = z + k * 3.0
            for i in range(nb):
                u = -ln / 2 + w * (i + 0.5)
                cx, cy = mx + ux * u, my + uy * u
                glass.box(cx + nx * 0.04, cy + ny * 0.04, fz + 0.05, min(2.6, w - 1.6), 0.06, 2.2, h)
                frame.box(cx + nx * 0.05, cy + ny * 0.05, fz + 2.25, min(2.6, w - 1.6) + 0.1, 0.1, 0.07, h)
                frame.box(cx + nx * 0.05, cy + ny * 0.05, fz + 0.05, 0.06, 0.1, 2.2, h)
                if not every and i % 2:
                    continue
                bw = w - 0.9
                slab.box(cx + nx * dep / 2, cy + ny * dep / 2, fz - 0.2, bw, dep, 0.2, h)
                ends = [(cx + ux * s * (bw / 2 - 0.03) + nx * dep / 2, cy + uy * s * (bw / 2 - 0.03) + ny * dep / 2) for s in (-1, 1)]
                fx, fy = cx + nx * (dep - 0.03), cy + ny * (dep - 0.03)
                if bars:
                    frame.box(fx, fy, fz + 1.0, bw, 0.05, 0.05, h)
                    for q in range(int(bw / 0.14) + 1):
                        frame.box(fx + ux * (-bw / 2 + q * bw / int(bw / 0.14)), fy + uy * (-bw / 2 + q * bw / int(bw / 0.14)), fz, 0.02, 0.02, 1.0, h)
                    for ex, ey in ends:
                        frame.box(ex, ey, fz + 1.0, 0.05, dep, 0.05, h)
                        frame.box(ex, ey, fz + 0.1, 0.03, dep, 0.03, h)
                else:
                    glass.box(fx, fy, fz + 0.05, bw, 0.02, 0.98, h)
                    slab.box(fx, fy, fz + 1.03, bw, 0.06, 0.04, h)
                    for ex, ey in ends:
                        glass.box(ex, ey, fz + 0.05, 0.02, dep, 0.98, h)
                        slab.box(ex, ey, fz + 1.03, 0.06, dep, 0.04, h)
        if not entry:
            return True
        u = (rnd.randrange(nb) + 0.5) * w - ln / 2 if nb > 1 else 0.0              # the entry: glass doors under a canopy
        cx, cy = mx + ux * u, my + uy * u
        glass.box(cx + nx * 0.05, cy + ny * 0.05, z + 0.05, 1.8, 0.08, 2.3, h)
        for q in (-0.95, 0.0, 0.95):
            frame.box(cx + ux * q + nx * 0.06, cy + uy * q + ny * 0.06, z, 0.07, 0.12, 2.4, h)
        frame.box(cx + nx * 0.06, cy + ny * 0.06, z + 2.36, 2.0, 0.12, 0.08, h)
        slab.box(cx + nx * 0.8, cy + ny * 0.8, z + 2.6, 2.8, 1.6, 0.14, h)
        off = d - (R.near(mx, my)[3] + 3.4)
        if off > 2.5:                                                           # a low wall and a hedge at the footpath, letterboxes by the path
            off = min(off, 8.0)
            for s in (-1, 1):
                u0, u1 = (u + 0.9, ln / 2 + 1.0) if s > 0 else (-ln / 2 - 1.0, u - 0.9)
                if u1 - u0 < 1.0:
                    continue
                for j in range(max(1, int((u1 - u0) / 3.0))):
                    m = max(1, int((u1 - u0) / 3.0))
                    um, ww = u0 + (u1 - u0) * (j + 0.5) / m, (u1 - u0) / m
                    x, y = mx + ux * um + nx * off, my + uy * um + ny * off
                    slab.box(x, y, G.z(x, y), ww, 0.2, 0.6, h)
                    K((0.06, 0.17, 0.05)).box(x - nx * 0.5, y - ny * 0.5, G.z(x, y), ww, 0.6, 0.95, h)
            x, y = mx + ux * (u + 1.5) + nx * (off - 0.3), my + uy * (u + 1.5) + ny * (off - 0.3)
            K((0.55, 0.55, 0.55)).box(x, y, G.z(x, y), 1.2, 0.3, 1.2, h)
        return True

    def shed(b, edges, rnd):
        """A works shed: roller doors along the street face, a personnel door, a window strip under the eaves and
        a painted band at the top. What most of a works area is, and a plain box otherwise."""
        ax, ay, bx, by, a, d = edges[0]
        ln = math.dist((ax, ay), (bx, by))
        if ln < 8.0:
            return 0
        ux, uy, nx, ny = (bx - ax) / ln, (by - ay) / ln, math.cos(a), math.sin(a)
        h = math.atan2(uy, ux)
        mx, my = (ax + bx) / 2, (ay + by) / 2
        z = min(G.z(ax, ay), G.z(bx, by))
        top = b["tiers"][0]["top_ahd"] - z
        wall = K(SHED[rnd.randrange(len(SHED))])
        trim = K((0.55, 0.56, 0.57))
        dh = min(4.6, max(3.0, top - 0.8))                                      # a roller door is as tall as the shed lets it be
        side = -1 if rnd.random() < 0.5 else 1                                  # the doors are at one end, the office at the other
        nd = 1 if ln < 22.0 else (2 if ln < 40.0 else 3)
        dw = min(4.4, max(3.0, ln / (nd + 3.0)))
        for i in range(nd):
            u = side * (ln / 2 - 1.2 - dw / 2 - i * (dw + 1.6))
            if abs(u) > ln / 2 - dw / 2 - 0.4:
                continue
            x, y = mx + ux * u + nx * 0.06, my + uy * u + ny * 0.06
            K((0.42, 0.43, 0.45)).box(x, y, z, dw, 0.1, dh, h)
            trim.box(x, y, z + dh, dw + 0.3, 0.16, 0.18, h)
            for s_ in (-1, 1):
                trim.box(x + ux * s_ * (dw / 2 + 0.08), y + uy * s_ * (dw / 2 + 0.08), z, 0.16, 0.16, dh + 0.18, h)
        ou = -side * (ln / 2 - 1.0)                                             # the office end: a door and a window beside it
        K((0.2, 0.2, 0.21)).box(mx + ux * ou + nx * 0.06, my + uy * ou + ny * 0.06, z, 0.95, 0.1, 2.1, h)
        trim.box(mx + ux * ou + nx * 0.07, my + uy * ou + ny * 0.07, z + 2.1, 1.15, 0.14, 0.1, h)
        ow = min(7.0, ln * 0.3)
        if ow > 2.0:
            wu = ou + side * (0.8 + ow / 2)
            glass.box(mx + ux * wu + nx * 0.06, my + uy * wu + ny * 0.06, z + 1.0, ow, 0.1, 1.5, h)
            for zz in (0.9, 2.5):
                trim.box(mx + ux * wu + nx * 0.09, my + uy * wu + ny * 0.09, z + zz, ow + 0.2, 0.16, 0.1, h)
            for q in range(1, max(1, int(ow / 2.2))):
                uq = wu - ow / 2 + q * ow / max(1, int(ow / 2.2))
                trim.box(mx + ux * uq + nx * 0.08, my + uy * uq + ny * 0.08, z + 1.0, 0.1, 0.14, 1.5, h)
        if top > dh + 1.8:                                                      # a band of clear sheet under the eaves
            glass.box(mx + nx * 0.06, my + ny * 0.06, z + top - 1.3, ln - 1.6, 0.08, 0.7, h)
            trim.box(mx + nx * 0.09, my + ny * 0.09, z + top - 1.45, ln - 1.5, 0.16, 0.1, h)
        wall.box(mx + nx * 0.07, my + ny * 0.07, z + top - 0.28, ln, 0.2, 0.3, h)     # the gutter line
        name = (b.get("tags") or {}).get("name")
        if T is not None and name and len(name) <= 24 and ln > 9.0 and top > dh + 1.0:
            T.append((name, (mx + nx * 0.2, my + ny * 0.2, z + dh + 0.55), a, min(0.5, (ln - 2.0) / max(len(name), 4) * 1.3), (0.15, 0.15, 0.16)))
        return 1

    for b in recs:
        ring = b["tiers"][0]["ring"]
        cx, cy = sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring)
        if not (G.x0 + 2 < cx < G.x1 - 2 and G.y0 + 2 < cy < G.y1 - 2) or not G.has(cx, cy) or b["osm"] in skip:
            continue
        area = abs(sum(ring[i][0] * ring[(i + 1) % len(ring)][1] - ring[(i + 1) % len(ring)][0] * ring[i][1] for i in range(len(ring)))) / 2
        tall = max(b["tiers"], key=lambda t: t["top_ahd"])                       # (a traced block is often a low rectangle with the real shape
        hgt = tall["top_ahd"] - b["base_ahd"]                                   # standing on it: its height and its faces are the tall part's)
        kind = "house" if is_house(b, area, hgt) else kind_of(b, area, hgt)
        if not kind:
            continue
        if kind == "flats" and tall is not b["tiers"][0]:
            b, ring = dict(b, tiers=[tall]), tall["ring"]
        edges = sorted(SF.street_edges(ring, R, 28.0 if kind != "flats" else 45.0), key=lambda t: t[5])
        if not edges:
            continue
        if kind == "shop":
            if edges[0][5] < 16.0:                                              # set back behind a car park: no footpath shopfront
                shop(b, edges, random.Random(b["osm"]))
                shops += 1
            continue
        if kind == "flats":
            flats += flat(b, edges, random.Random(b["osm"]))
            # (the other long faces get their balconies too: a film flies round the block, and from the air a block
            # with one dressed face and three blank ones read as a plain box: John, 8 Dec)
            sg = 1.0 if sum(ring[i][0] * ring[(i + 1) % len(ring)][1] - ring[(i + 1) % len(ring)][0] * ring[i][1] for i in range(len(ring))) > 0 else -1.0
            for i in range(len(ring)):
                (ax, ay), (bx, by) = ring[i], ring[(i + 1) % len(ring)]
                if math.dist((ax, ay), (bx, by)) < 8.0 or (math.dist((ax, ay), edges[0][:2]) < 0.05 and math.dist((bx, by), edges[0][2:4]) < 0.05) \
                        or (math.dist((bx, by), edges[0][:2]) < 0.05 and math.dist((ax, ay), edges[0][2:4]) < 0.05):
                    continue
                flat(b, [(ax, ay, bx, by, math.atan2(-(bx - ax) * sg, (by - ay) * sg), 99.0)], random.Random(b["osm"]), entry=False)
            continue
        if kind == "shed":
            sheds += shed(b, edges, random.Random(b["osm"]))
            continue
        ax, ay, bx, by, a, dist = edges[0]
        ln = math.dist((ax, ay), (bx, by))
        if ln < 5.0:
            continue
        rnd = random.Random(b["osm"])
        ux, uy, nx, ny = (bx - ax) / ln, (by - ay) / ln, math.cos(a), math.sin(a)
        h = math.atan2(uy, ux)
        mx, my = (ax + bx) / 2, (ay + by) / 2
        z = min(G.z(ax, ay), G.z(bx, by), G.z(mx + nx * 2, my + ny * 2))
        tall = b["tiers"][0]["top_ahd"] - z
        fz = z + (rnd.uniform(0.6, 1.5) if tall > 5.2 and rnd.random() < 0.6 else 0.18)   # on stumps, or a slab on the ground
        trim, dark = K(TRIM[rnd.randrange(len(TRIM))]), K((0.05, 0.05, 0.055))
        wl = min(ln - 0.8, 11.0)                                                # the part of the front that gets the works
        door = rnd.uniform(-0.25, 0.25) * wl

        def P(u, out):
            return mx + ux * u + nx * out, my + uy * u + ny * out

        def box(buf, u, out, zz, w, dep, hgt):
            x, y = P(u, out)
            buf.box(x, y, zz, w, dep, hgt, h)

        box(dark, door, 0.04, fz, 0.9, 0.07, 2.08)                              # the front door and its frame
        box(trim, door, 0.05, fz + 2.08, 1.1, 0.1, 0.08)
        for s in (-1, 1):
            box(trim, door + s * 0.5, 0.05, fz, 0.08, 0.1, 2.1)
        for s in (-1, 1):                                                       # a window each side
            u = door + s * max(1.9, wl * 0.3)
            if abs(u) > wl / 2 - 0.7:
                continue
            box(glass, u, 0.03, fz + 0.95, 1.25, 0.05, 1.3)
            box(trim, u, 0.05, fz + 2.25, 1.45, 0.1, 0.08)
            box(trim, u, 0.07, fz + 0.87, 1.5, 0.14, 0.07)
            box(trim, u, 0.05, fz + 1.58, 1.25, 0.08, 0.04)
            for q in (-0.66, 0.0, 0.66):
                box(trim, u + q, 0.05, fz + 0.95, 0.07 if q else 0.04, 0.1, 1.3)
        dep = 0.0
        if rnd.random() < 0.65 and dist > 5.0:                                  # the front verandah
            dep = rnd.choice((1.5, 1.8, 2.2))
            deck = K((0.3, 0.26, 0.22))
            box(deck, 0.0, dep / 2, fz - 0.14, wl, dep, 0.14)
            box(trim, 0.0, dep, fz - 0.24, wl, 0.04, 0.24)
            np_ = max(2, int(round(wl / 3.0)) + 1)
            us = [-wl / 2 + 0.06 + (wl - 0.12) * i / (np_ - 1) for i in range(np_)]
            gate = min(range(np_ - 1), key=lambda i: abs((us[i] + us[i + 1]) / 2 - door))   # the bay the steps come up through
            for i, u in enumerate(us):
                x, y = P(u, dep - 0.06)
                trim.box(x, y, fz, 0.1, 0.1, 2.5, h)
                if fz - z > 0.4:
                    K((0.32, 0.31, 0.3)).box(x, y, G.z(x, y) - 0.2, 0.2, 0.2, fz - 0.14 - G.z(x, y) + 0.2, h)   # stumps
                if i < np_ - 1 and i != gate:
                    w = us[i + 1] - u
                    for zz, t in ((fz + 0.95, 0.06), (fz + 0.12, 0.05)):
                        box(trim, u + w / 2, dep - 0.06, zz, w, 0.05, t)
                    for k in range(1, int(w / 0.13)):
                        box(trim, u + k * w / int(w / 0.13), dep - 0.06, fz + 0.15, 0.025, 0.025, 0.8)
            for s in (-1, 1):                                                   # the rail returns to the wall at each end
                for zz, t in ((fz + 0.95, 0.06), (fz + 0.12, 0.05)):
                    box(trim, s * (wl / 2 - 0.06), dep / 2, zz, 0.05, dep, t)
            box(trim, 0.0, dep - 0.06, fz + 2.5, wl, 0.1, 0.16)                  # the beam, then the skillion over it
            p0, p1, q0, q1 = P(-wl / 2 - 0.25, 0.0), P(wl / 2 + 0.25, 0.0), P(-wl / 2 - 0.25, dep + 0.35), P(wl / 2 + 0.25, dep + 0.35)
            K((0.5, 0.52, 0.53) if rnd.random() < 0.7 else (0.42, 0.2, 0.17)).add(
                [(*p0, fz + 3.05), (*p1, fz + 3.05), (*q1, fz + 2.66), (*q0, fz + 2.66), (*p0, fz + 3.0), (*p1, fz + 3.0), (*q1, fz + 2.61), (*q0, fz + 2.61)],
                [[0, 1, 2, 3], [7, 6, 5, 4], [3, 2, 6, 7]])
            verandahs += 1
        if fz - z > 0.3:                                                        # front steps
            ns = int(math.ceil((fz - z) / 0.18))
            for i in range(ns):
                box(K((0.3, 0.26, 0.22)), door, dep + 0.14 + i * 0.27, z - 0.05, 1.15, 0.28, fz - z - (i + 1) * (fz - z) / ns + 0.05)
        kind = FENCE[rnd.randrange(len(FENCE))]
        off = dist - (R.near(mx, my)[3] + 3.4)                                  # where the footpath ends and the yard begins
        if kind != "none" and off > max(dep + 1.2, 2.0):
            off = min(off, 9.0)
            fl = ln + 3.0
            fzz = lambda u: G.z(*P(u, off))
            for s in (-1, 1):                                                   # two runs, a gate between them at the path
                u0, u1 = (door + 0.6, fl / 2) if s > 0 else (-fl / 2, door - 0.6)
                if u1 - u0 < 0.8:
                    continue
                parts = max(1, int((u1 - u0) / 2.4))
                for i in range(parts):
                    a0, a1 = u0 + (u1 - u0) * i / parts, u0 + (u1 - u0) * (i + 1) / parts
                    um, w = (a0 + a1) / 2, a1 - a0
                    zf = fzz(um)
                    if kind == "picket":
                        box(trim, um, off, zf + 0.25, w, 0.03, 0.06)
                        box(trim, um, off, zf + 0.75, w, 0.03, 0.06)
                        for k in range(int(w / 0.14)):
                            box(trim, a0 + (k + 0.5) * w / int(w / 0.14), off + 0.03, zf + 0.08, 0.07, 0.018, 0.95)
                        box(trim, a0, off, zf, 0.1, 0.1, 1.15)
                    elif kind == "paling":
                        box(K((0.33, 0.25, 0.17)), um, off, zf, w, 0.04, 1.5)
                        box(K((0.28, 0.21, 0.14)), a0, off - 0.05, zf, 0.1, 0.1, 1.5)
                    elif kind == "brick":
                        box(K((0.45, 0.22, 0.16)), um, off, zf, w, 0.23, 0.65)
                        box(K((0.6, 0.58, 0.54)), um, off, zf + 0.65, w, 0.28, 0.05)
                    else:
                        box(K((0.06, 0.17, 0.05)), um, off, zf, w, 0.7, 1.2 + 0.2 * rnd.random())
            box(K((0.5, 0.5, 0.5)), door + 0.85, off - 0.2, fzz(door), 0.06, 0.06, 1.0)   # letterbox
            box(K((0.2, 0.2, 0.2)), door + 0.85, off - 0.2, fzz(door) + 1.0, 0.2, 0.34, 0.2)
            fences += 1
        n += 1
    objs = []
    ob = glass.object("street_auto_glass", col, "road")
    if ob:
        ob.data.materials[0] = C.material_rgb("street_shop_glass", (0.03, 0.045, 0.05), shader="glass")
        objs.append(ob.name)
    for key, (mb, rgb) in bufs.items():
        ob = mb.object("street_auto_" + key, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_auto_" + key, rgb, shader="render")
            objs.append(ob.name)
    return {"houses": n, "verandahs": verandahs, "fences": fences, "shops": shops, "flats": flats, "sheds": sheds, "objects": objs}
