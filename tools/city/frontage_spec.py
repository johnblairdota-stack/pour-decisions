"""The hand-noted street blocks, from tools/city/street_frontage.json plus one file per area in
tools/city/street_frontage/*.json (spire.json, riverlight.json, ...), so threads working different towers never
edit the same file. Every file has the same keys; lists are joined, and 'marks' (a dict of lists) is joined per key.
Needs only the standard library."""
import glob
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MAIN = os.path.join(HERE, "street_frontage.json")
AREAS = os.path.join(HERE, "street_frontage")


def files():
    out = [MAIN] if os.path.exists(MAIN) else []
    return out + sorted(glob.glob(os.path.join(AREAS, "*.json")))


def load():
    doc = {}
    for f in files():
        d = json.load(open(f))
        for k, v in d.items():
            if isinstance(v, list):
                doc.setdefault(k, []).extend(v)
            elif isinstance(v, dict) and k != "about":
                m = doc.setdefault(k, {})
                for kk, vv in v.items():
                    if isinstance(vv, list):
                        m.setdefault(kk, []).extend(vv)
                    else:
                        m[kk] = vv
    doc.setdefault("buildings", [])
    return doc
