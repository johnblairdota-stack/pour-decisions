"""The city outwards from the centre (17 Nov 2026): every OSM building over the whole 2019 LiDAR download
(4 x 4 km) at its measured height and roof shape, with the facade recipes of buildings.py / looks.py, plus
LiDAR trees. Data: reference/sites/spire/wide/ (tools/sites/clean_wide.py). Built after cbd_ext.

- buildings: roof tiers, spires and gables as measured. Houses the LiDAR could not fit a pitch to (trees
  over the roof) get a best-guess gable along the long side (roof_guess); OSM roof:shape=flat is kept flat.
- the made-up far suburbs are removed over the LiDAR area (the real buildings stand there now)
- trees: one crown per LiDAR tree top outside the areas that already have trees
"""
import csv
import json
import math
import os

import numpy as np

import layout as L
import common as C
import shapes as S

WIDE = os.path.join(L.REF, "wide")
NEAR = (-4300.0, -3600.0, 1953.43, 1720.95)                # full trees inside it: the first LiDAR download, widened over the West End
                                                            # river bend (Tannery drone critics 30 Nov: one-blob crowns read as lollipops)
RECS = None                                                 # the records as built (city_detail dresses them)
HOUSE = {"house", "detached", "semidetached_house", "terrace", "bungalow", "residential", "yes", "garage", "shed", "roof"}


SHED = {"industrial", "warehouse", "shed", "roof", "garage", "garages", "carport", "service", "transportation",
        "hangar", "grandstand", "stage", "parking", "utility"}
HOMES = {"apartments", "residential", "hotel", "dormitory"}
WORK = {"office", "commercial", "government", "public", "civic"}
SCHOOL = {"school", "university", "college", "kindergarten", "hospital"}
# roof sheet / tile colours, linear RGB: the aerial's median roof pixel is snapped to the nearest
ROOFS = [(0.07, 0.075, 0.08), (0.16, 0.165, 0.17), (0.30, 0.305, 0.31), (0.48, 0.485, 0.48), (0.68, 0.68, 0.66),
         (0.33, 0.12, 0.07), (0.20, 0.07, 0.05)]
ROOF_GAIN = 0.72                                            # the drape renders darker than a plain material of the same value
# best-guess walls (the aerial can't see them): the usual inner-Brisbane mixes, dealt by OSM id
HOUSE_WALLS = ["f0ece2", "e9dfc6", "d7dcd6", "cfd8c8", "c8cfd8", "b98a6a", "8a5a44", "e6c9a8"]
WALKUP = [("94503a", "brick"), ("b0704e", "brick"), ("c9b08a", "brick"), ("e2d6bc", "render"), ("7a4636", "brick")]
SHEDS = ["d9d4c4", "9aa0a4", "c4c8c4", "6f7b84", "b9ad98"]
MID = [("ddd3bf", "5f8f8a", "e9e2d2"), ("c9c2b2", "34424c", "e4dfd2"), ("b7a48a", "3a3026", "d8c9ae"), ("9aa3aa", "26323c", "dfe2e4")]


def roof_index(rgb):
    if rgb is None:
        return 2
    lin = [(c / 255.0) ** 2.2 for c in rgb]
    if lin[0] > 1.25 * lin[1] and lin[0] > 1.6 * lin[2]:    # a tile or rust red by its hue, however dull the shaded faces make the median
        return 5 if sum(lin) > 0.33 else 6
    return min(range(len(ROOFS)), key=lambda i: sum((ROOFS[i][k] - lin[k]) ** 2 for k in range(3)))


def assign_looks(recs):
    """A facade recipe per building from its OSM use, measured height and footprint, with the roof colour
    read off the aerial (roof_colours.json). Named and heritage buildings keep looks.look_for."""
    import looks as LK
    fp = os.path.join(WIDE, "roof_colours.json")
    seen = json.load(open(fp))["roofs"] if os.path.exists(fp) else {}
    out, count = {}, {}
    for b in recs:
        osm, t = b["osm"], b.get("tags", {})
        use = t.get("building", "yes")
        if osm in LK.LOOKS or b["family"] == "heritage" or use in ("church", "cathedral", "chapel", "temple"):
            continue
        h = max(x["top_ahd"] for x in b["tiers"]) - b["base_ahd"]
        area = abs(S.area(b["tiers"][0]["ring"]))
        ri = roof_index(seen.get(str(osm)))
        k = LK.stable(osm, 1000)
        if use in SHED or (use == "yes" and h < 9 and area > 900):
            i = k % len(SHEDS)
            key, rec = "shed%d" % i, {"shader": "render", "wall": LK.hx(SHEDS[i]), "glass": LK.hx("2c3038"), "pattern": "none"}
        elif (use in HOUSE or use == "detached") and h < 10.5 and area < 420:
            i = k % len(HOUSE_WALLS)
            key, rec = "house%d" % i, {"shader": "brick" if i in (5, 6) else "render", "wall": LK.hx(HOUSE_WALLS[i]),
                                       "glass": LK.hx("2c3038"), "pattern": "punched"}
        elif h <= 16:
            if use in HOMES or (use == "yes" and area < 700 and k % 3 == 0):
                i = k % len(WALKUP)
                key, rec = "walkup%d" % i, {"shader": WALKUP[i][1], "wall": LK.hx(WALKUP[i][0]), "glass": LK.hx("2c3038"),
                                            "pattern": "balcony", "band": LK.hx("ece8de"), "balcony": "white_solid"}
            elif use in SCHOOL:
                key, rec = "school", {"shader": "render", "wall": LK.hx("e4dcc8"), "glass": LK.hx("34424c"), "pattern": "strip",
                                      "band": LK.hx("efe9da")}
            else:
                kind = "lowrise_brick" if k % 100 < 45 else "lowrise_render"
                key, rec = kind, dict(LK.GENERIC[kind])
        elif use in WORK or (use in ("yes", "retail") and (h > 45 and k % 100 < 60 or h <= 45 and k % 100 < 35)):
            i = k % len(LK.OFFICE_MIX)
            key, rec = "office%d" % i, dict(LK.GENERIC["office"], **LK.OFFICE_MIX[i])
        elif use in HOMES or h > 45 or k % 100 < 70:
            i = k % len(LK.RES_MIX)
            key, rec = "res%d" % i, dict(LK.GENERIC["modern_res"], **LK.RES_MIX[i])
            if i in (1, 2):
                rec["balcony"] = "white_solid"
        else:
            i = k % len(MID)
            key, rec = "mid%d" % i, dict(LK.GENERIC["precast_80s"], wall=LK.hx(MID[i][0]), glass=LK.hx(MID[i][1]), band=LK.hx(MID[i][2]))
        key = "gen_w_%s_r%d" % (key, ri)
        out[osm] = (key, dict(rec, roof=tuple(c * ROOF_GAIN for c in ROOFS[ri]), src="city_wide.assign_looks (use + height; roof colour from the aerial)"))
        kind = key[6:].split("_r")[0].rstrip("0123456789")
        count[kind] = count.get(kind, 0) + 1
    for osm, (name, over) in NAMED.items():                # towers the photo critics could name
        if osm in out:
            out[osm] = ("gen_w_%s_r0" % name, dict(LK.GENERIC["office"], roof=out[osm][1]["roof"], src="city_wide.NAMED (Commons photos)",
                                                **{k: LK.hx(v) for k, v in over.items()}))
    seen = seen_fronts(recs)                                # fronts noted by eye from the street beat every recipe
    for osm, (key, rec) in seen.items():
        roof = out[osm][1]["roof"] if osm in out else tuple(c * ROOF_GAIN for c in ROOFS[2])
        out[osm] = (key, dict(rec, roof=roof))
    count["seen"] = len(seen)
    return out, count


def seen_fronts(recs):
    """tools/city/facades_seen.json -> {osm: (key, recipe)}. An entry finds its building by id when that building is
    still within 15 m of where it was seen, else by the nearest building centre within 15 m."""
    import looks as LK
    fp = os.path.join(L.REPO, "tools", "city", "facades_seen.json")
    if not os.path.exists(fp):
        return {}
    doc = json.load(open(fp))

    def centre(b):
        r = b["tiers"][0]["ring"]
        return sum(p[0] for p in r) / len(r), sum(p[1] for p in r) / len(r)

    by = {b["osm"]: b for b in recs}
    near = None
    out = {}
    for i, e in enumerate(doc["buildings"]):
        x, y = e["at"]
        b = by.get(e["osm"])
        if b is None or math.dist(centre(b), (x, y)) > 15:
            if near is None:
                near = [(centre(q), q) for q in recs if abs(q["tiers"][0]["ring"][0][0] - x) < 2000]
            d, b = min(((math.dist(c, (x, y)), q) for c, q in near), key=lambda t: t[0], default=(1e9, None))
            if d > 15:
                continue
        rec = {k: (LK.hx(v) if k in ("wall", "glass", "band", "ground", "spandrel", "verandah") else v) for k, v in e["look"].items()}
        rec["src"] = "facades_seen.json: %s (%s)" % (e["seen"], doc["source"])
        out[b["osm"]] = ("seen_%03d" % i, rec)
    return out


NAMED = {481145058: ("abian", {"wall": "2a3340", "glass": "0c1420", "spandrel": "0a1018"})}    # dark mirror glass by the gardens


def guess_roofs(recs):
    """Pitched roof for low, small, single-tier buildings with no measured gable (suburban houses)."""
    n = 0
    for b in recs:
        t = b.get("tags", {})
        if b["gable"] or len(b["tiers"]) != 1 or t.get("roof:shape") == "flat" or t.get("building") not in HOUSE:
            continue
        ring = b["tiers"][0]["ring"]
        h = b["tiers"][0]["top_ahd"] - b["base_ahd"]
        area = abs(S.area(ring))
        if not (2.5 < h < 10.5 and 25 < area < 420):
            continue
        cx, cy, ln, wd, ang = S.min_rect(ring)
        if wd < 4:
            continue
        top = b["tiers"][0]["top_ahd"]                     # 75th percentile of the roof returns
        rise = min(0.4 * wd / 2, 2.8)                       # about 22 degrees
        eave = top - 0.6 * rise
        b["tiers"][0]["top_ahd"] = round(eave, 2)
        b["gable"] = {"cx": cx, "cy": cy, "length": ln, "width": wd, "angle": ang, "eave_ahd": round(eave, 2),
                      "ridge_ahd": round(eave + rise, 2), "roof_guess": True}
        n += 1
    return n


def drop_far_suburbs(box, bpy, names=("far_suburbs", "far_suburbs_terracotta", "far_suburbs_trees")):
    """Delete the made-up far suburbs (boxes and tree masses) that stand inside the box."""
    import bmesh
    x0, y0, x1, y1 = box
    out = {}
    for name in names:
        o = bpy.data.objects.get(name)
        if o is None:
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        kill, done = [], set()
        for v0 in bm.verts:                                 # whole mesh islands whose middle is inside
            if v0.index in done:
                continue
            isl, todo = [], [v0]
            done.add(v0.index)
            while todo:
                v = todo.pop()
                isl.append(v)
                for e in v.link_edges:
                    u = e.other_vert(v)
                    if u.index not in done:
                        done.add(u.index)
                        todo.append(u)
            cx = sum(v.co.x for v in isl) / len(isl)
            cy = sum(v.co.y for v in isl) / len(isl)
            if x0 - 10 < cx < x1 + 10 and y0 - 10 < cy < y1 + 10:
                kill.extend(isl)
        out[name] = len(kill)
        if kill:
            bmesh.ops.delete(bm, geom=kill, context="VERTS")
            bm.to_mesh(o.data)
            o.data.update()
        bm.free()
    return out


def riverbank_mask(reach=40.0):
    """True within `reach` m of the river inside riverbend.BEND_BOX (the Tannery drone critics, rounds 1-3:
    the bank trees and the Orleigh Park figs read as small separate crowns where the photo has one canopy)."""
    import numpy as np
    from scipy.ndimage import binary_dilation
    import cbd_ext as CE
    import riverbend as RB
    m, water, _ = CE.river_data()
    x0, y0, x1, y1 = m["box_local"]
    st = m["step_m"]
    bx0, by0, bx1, by1 = RB.BEND_BOX
    c0, c1 = int((bx0 - x0) / st), int((bx1 - x0) / st)
    r0, r1 = int((y1 - by1) / st), int((y1 - by0) / st)
    k = int(reach / st)
    sub = binary_dilation(water[r0:r1, c0:c1] > 0, iterations=k)

    def near(x, y):
        if not (bx0 < x < bx1 and by0 < y < by1):
            return False
        r, c = int((y1 - y) / st) - r0, int((x - x0) / st) - c0
        return 0 <= r < sub.shape[0] and 0 <= c < sub.shape[1] and bool(sub[r, c])
    return near


def build_trees(col):
    import trees as T
    import far_roads as FR
    import southbank as SB
    trunks, crowns = C.MeshBuf(), C.MeshBuf()
    n = 0
    bank = riverbank_mask()
    with L.ropen(os.path.join(WIDE, "tree_points_wide.csv.gz")) as f:
        for r in csv.DictReader(f):
            x, y, h, g = float(r["x_local"]), float(r["y_local"]), float(r["height_m"]), float(r["ground_ahd"])
            if not L.in_region(x, y) or FR.on_road(x, y) or h < 4.0:
                continue
            if SB.in_zone(x, y):                          # South Bank plants its own (southbank.py)
                continue
            rr = min(0.32 * h, 7.0) * (0.85 + 0.3 * ((int(x * 3 + y * 7) % 10) / 10))
            if bank(x, y) and h > 9.0:                    # riverside figs and casuarinas round the bend: wide crowns
                rr = min(0.45 * h, 11.0) * (0.85 + 0.3 * ((int(x * 3 + y * 7) % 10) / 10))
            if FR.over_deck(x, y, rr):
                continue
            if not (NEAR[0] < x < NEAR[2] and NEAR[1] < y < NEAR[3]):     # far suburbs: one crown, no trunk
                T.blob(crowns, x, y, g + h * 0.48, rr * 1.4, h * 0.38)    # (the cloud render has no room for more)
                n += 1
                continue
            T.tube(trunks, (x, y, g - 0.3), (x, y, g + h * 0.55), 0.22, 0.14, 5)
            T.blob(crowns, x, y, g + h * 0.5, rr * 1.2, h * 0.34)     # full crown down to near the ground (critics: lollipops)
            for k2 in (0, 2):                             # two side lobes: a ragged clump, not a ball (critic round 6)
                a2 = (x * 12.9898 + y * 78.233 + k2 * 2.4) % 6.2832
                T.blob(crowns, x + math.cos(a2) * rr * 0.8, y + math.sin(a2) * rr * 0.8, g + h * (0.34 + 0.07 * k2), rr * (0.55 + 0.12 * k2), h * 0.24)
            n += 1
    objs = []
    for buf, name, mname, rgb in ((trunks, "wide_tree_trunks", "tree_trunks", (0.11, 0.095, 0.08)),
                                  (crowns, "wide_tree_crowns", "tree_crowns_far", (0.06, 0.14, 0.045))):
        ob = buf.object(name, col, "tree")
        if ob:
            ob.data.materials[0] = C.material_rgb(mname, rgb)
            if "crowns" in name:
                ob.data.materials[0]["shader"] = "canopy"
            for p in ob.data.polygons:
                p.use_smooth = True
            objs.append(ob.name)
    return objs, n


_BRIDGE_PTS = None


def bridge_outline(b):
    """OSM maps the outline of a river bridge as an area, which came through as an unnamed 'building' standing in the
    river under the Goodwill Bridge (solid walls down to the water). Drop unnamed footprints that sit over water along a
    named river bridge; far_roads builds the real deck and piers."""
    global _BRIDGE_PTS
    import far_roads as FR
    if b.get("name"):
        return False
    if _BRIDGE_PTS is None:
        W = FR.Water()
        named = [w for w in json.load(L.ropen(FR.ROADS))["ways"] if w["bridge"] and w["name"] in FR.RIVER_SPANS]
        _BRIDGE_PTS = (W, [(p[0], p[1]) for w in named for p in w["pts"] if W.at(p[0], p[1])],
                       [(p[0], p[1]) for w in named for p in w["pts"]])
    W, pts, line = _BRIDGE_PTS
    rings = [q for t in b["tiers"] for q in t["ring"]]
    if rings and max(max(q[i] for q in rings) - min(q[i] for q in rings) for i in (0, 1)) > 30.0 and \
            all(any((q[0] - a) ** 2 + (q[1] - c) ** 2 < 49.0 for a, c in line) for q in rings):
        return True                                         # a long thin footprint that only follows the bridge line
    for t in b["tiers"]:
        rg = t["ring"]
        if sum(W.at(q[0], q[1]) for q in rg) <= len(rg) / 2:
            return False
        if sum(1 for q in rg if any((q[0] - a) ** 2 + (q[1] - c) ** 2 < 144.0 for a, c in pts)) <= len(rg) / 2:
            return False
    return bool(b["tiers"])


def real_spire(b, sp):
    """Tannery drone critics (30 Nov): white cones stood on plain apartment roofs (Reflections, Symphony, West End)
    where the photo has none. A short point on a low building that is no church is a tree over the roof, a lift
    overrun or plant in the LiDAR, not a spire: city_detail's roof plant dresses those roofs."""
    tags = b.get("tags", {})
    if tags.get("amenity") == "place_of_worship" or "church" in (b.get("name") or "").lower() or "cathedral" in (b.get("name") or "").lower():
        return True
    roof = max(t["top_ahd"] for t in b["tiers"]) - b["base_ahd"]
    return not (sp["top_ahd"] - sp["base_ahd"] <= 15.0 and roof < 40.0)


def build():
    import bpy
    if L.GAME_EXPORT or getattr(L, "ACTIVE_STAGE", None) or not os.path.exists(os.path.join(WIDE, "wide.json")):
        return {"module": "city_wide", "objects": [], "note": "skipped (game export, stage build or no data)"}
    import cbd_ext as CE
    m = json.load(open(os.path.join(WIDE, "wide.json")))
    recs = json.load(L.ropen(os.path.join(WIDE, "buildings_wide.json.gz")))["buildings"]
    recs = [b for b in recs if not bridge_outline(b) and L.in_region(*b["tiers"][0]["ring"][0][:2])]
    guessed = guess_roofs(recs)
    global RECS
    RECS = recs
    cranes = 0
    for b in recs:                                          # thin points over 30 m tall are tower cranes in the 2019 LiDAR, not spires
        keep = [sp for sp in b["spires"] if sp["top_ahd"] - sp["base_ahd"] <= 30.0]
        cranes += len(b["spires"]) - len(keep)
        b["spires"] = [sp for sp in keep if real_spire(b, sp)]
    box = tuple(m["box_local"])
    import buildings as B
    looks, look_count = assign_looks(recs)
    keep = B.look_for
    B.look_for = lambda osm, tags, h, family: looks.get(osm) or keep(osm, tags, h, family)
    try:
        res, _ = CE.build_buildings(recs, zone=box, collection="city_wide", suffix="_wide")
    finally:
        B.look_for = keep
    dropped = {}
    for lb in m.get("lidar_boxes", [box]):                  # tile rows: the LiDAR mosaic need not be a rectangle
        for k, v in drop_far_suburbs(lb, bpy).items():
            dropped[k] = dropped.get(k, 0) + v
    # outside the LiDAR the real OSM buildings and aerial-read trees stand too (West End): the made-up ones go
    for ob_ in m.get("osm_boxes", []):
        for k, v in drop_far_suburbs(ob_, bpy).items():
            dropped[k] = dropped.get(k, 0) + v
    tobjs, ntrees = build_trees(C.collection("city_wide"))
    return {"module": "city_wide", "objects": res["objects"] + tobjs, "buildings": res["buildings"], "roof_guesses": guessed, "crane_spikes_dropped": cranes,
            "far_suburbs_removed": dropped, "trees": ntrees, "looks": look_count,
            "source": "reference/sites/spire/wide (tools/sites/clean_wide.py): OSM footprints + 2019 LiDAR"}
