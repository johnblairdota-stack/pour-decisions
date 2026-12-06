#!/usr/bin/env python3
"""The street layer for the whole model: cut the LiDAR tiles into sets of 2 x 2 km and prepare each (no bpy).

    python3 tools/city/street_sets.py <PourDecisions-sites>/data <street-data> [part i n] [ground]

For every set not yet made: tools/sites/street_data.py writes its roads, rail, council objects, trees and 1 m
ground into <street-data>/sets/<E>_<N>/. With 'ground', each tile's sharp aerial photo (<street-data>/aerial_hi)
is also read into clean surfaces, kerbs and paint (street_ground.prepare) and kept in <street-data>/cache, so a
render does not have to. 'part i n' does every n-th set starting at i, to run several at once.

The pilot tiles (tools/city/street_tiles.json) stay in the repo and are left out here. Nothing here goes in git.
"""
import gzip
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(REPO, "tools", "sites"))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "spire"))
SIZE = 2                                                    # km a side


def plan(data):
    """{set name: [tile keys]} for every gridded LiDAR tile but the pilot's."""
    pilot = set(json.load(open(os.path.join(HERE, "street_tiles.json")))["tiles"])
    sets = {}
    for d in sorted(os.listdir(os.path.join(data, "cbd", "elvis", "grid2019"))):
        e, n = [int(v) // 1000 for v in d.split("_")]
        key = "%d_%d" % (e, n)
        if key not in pilot:
            sets.setdefault("%d_%d" % (e // SIZE * SIZE, n // SIZE * SIZE), []).append(key)
    return sets


def main(argv):
    data, street = argv[0], argv[1]
    i, n = (int(argv[argv.index("part") + 1]), int(argv[argv.index("part") + 2])) if "part" in argv else (0, 1)
    import street_data as SD
    done = []
    for k, (name, keys) in enumerate(sorted(plan(data).items())):
        if k % n != i:
            continue
        out = os.path.join(street, "sets", name)
        if not os.path.exists(os.path.join(out, "features.json.gz")):
            SD.main(data, street, out, keys)
        if "ground" in argv:
            import numpy as np
            import street_ground as SG
            import street_council_lines as SCL
            doc = json.load(gzip.open(os.path.join(out, "features.json.gz")))
            for key in keys:
                photo = os.path.join(street, "aerial_hi", key + ".jpg")
                cf = os.path.join(out, "cover_%s.bits.gz" % key)
                if not os.path.exists(photo):
                    print("no photo yet", key, flush=True)
                    continue
                cover = np.unpackbits(np.frombuffer(gzip.open(cf).read(), "u1")).reshape(1000, 1000).astype(bool) if os.path.exists(cf) else None
                e, n = [int(v) * 1000 for v in key.split("_")]
                kn = SCL.kerb_points(doc["council"].get("parking-line-locations", []))
                bx0, by1 = e - SG.E0, n + 1000 - SG.N0
                kn = kn[(kn[:, 0] > bx0 - 20) & (kn[:, 0] < bx0 + 1020) & (kn[:, 1] > by1 - 1020) & (kn[:, 1] < by1 + 20)]
                SG.prepare(photo, key, doc["roads"], os.path.join(street, "cache"), cover, kn)
        done.append(name)
        print("set", name, keys, flush=True)
    print(json.dumps({"sets": len(done)}))


if __name__ == "__main__":
    main(sys.argv[1:])
