#!/usr/bin/env python3
"""Buildings the 2019 LiDAR could not see at their real height (built or topped out since).

A height that was looked up (tools/city/heights_known.json, each with its source) wins. Otherwise, with
map_rule, where the map says a tall building and the LiDAR found a low one (a building site in 2019), the map's
own height or levels are used. A tower the LiDAR caught most of the way up keeps its measured podium and steps
and only the parts that had reached the top are raised; a building site becomes one block on its outline.

clean_wide.py, clean_ext.py and prep_clean.py call apply() before they write. Run on its own it patches the two
CBD core files in place (safe to repeat):

    python3 tools/sites/heights_known.py
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "spire"))
import layout as L  # noqa: E402

KNOWN = os.path.join(REPO, "tools", "city", "heights_known.json")
LOW_KINDS = ("house", "detached", "semidetached_house", "terrace", "bungalow", "garage", "garages", "shed", "roof", "carport")
MAP_TALL, MAP_RATIO = 12.0, 0.55     # the map's height wins when it is this tall and the LiDAR under this share of it
KEEP_SHAPE = 0.5                     # measured to at least this share of the real height: keep the tiers, raise the top


def apply(buildings, map_rule=True):
    """Set the real heights on these building records. Returns how many of each kind changed."""
    known = json.load(open(KNOWN, encoding="utf-8"))["heights"]
    n = {"researched": 0, "map_taller": 0}
    for b in buildings:
        tops = [t["top_ahd"] for t in b["tiers"]]
        now = max(tops) - b["base_ahd"]
        k = known.get(str(b["osm"]))
        if k and k.get("gable"):                            # a researched pitched roof over part of the outline
            g = dict(k["gable"])
            eave, ridge = b["base_ahd"] + g.pop("eave_m"), b["base_ahd"] + g.pop("ridge_m")
            b["tiers"] = [{"ring": b["tiers"][0]["ring"], "top_ahd": round(eave, 2)}]
            b["gable"] = dict(g, eave_ahd=round(eave, 2), ridge_ahd=round(ridge, 2))
            b["spires"], b["height_src"], b["height_ref"] = [], "researched roof", k["source"]
            n["researched"] += 1
            continue
        if k:
            if k.get("keep"):                               # checked: the measured height is right, the map tag is not
                continue
            h, src = float(k["height_m"]), "researched height"
            b["height_ref"] = k["source"]
            n["researched"] += 1
        elif map_rule:
            tags = b.get("tags", {})
            h, tag_src = L.building_height(tags)
            lv = L.tag_float(tags, "building:levels")
            if lv is not None and lv >= 1 and h > lv * 6.0:  # "2 levels, 16 m" on a shop: believe the levels
                h, tag_src = lv * L.LEVEL_HEIGHT, "osm levels x %.1f m" % L.LEVEL_HEIGHT
            if tag_src.startswith("default") or h < MAP_TALL or now > MAP_RATIO * h or tags.get("building") in LOW_KINDS:
                continue
            src = tag_src + " (taller than the 2019 LiDAR, built since)"
            n["map_taller"] += 1
        else:
            continue
        top = round(b["base_ahd"] + h, 2)
        if len(b["tiers"]) > 1 and KEEP_SHAPE * h <= now:
            for t in b["tiers"]:                            # every part that had reached the top in 2019 goes up with it
                if t["top_ahd"] - b["base_ahd"] >= 0.85 * now:
                    t["top_ahd"] = top
        else:
            b["tiers"] = [{"ring": b["tiers"][0]["ring"], "top_ahd": top}]
            b["gable"] = None
        b["spires"], b["height_src"] = [], src
    return n


if __name__ == "__main__":
    for rel in (("lidar", "buildings_clean.json"), ("ext", "buildings_ext.json")):
        path = os.path.join(L.REF, *rel)
        doc = json.load(open(path, encoding="utf-8"))
        print(rel[1], apply(doc["buildings"], map_rule=False))
        json.dump(doc, open(path, "w", encoding="utf-8"), separators=(",", ":"))
