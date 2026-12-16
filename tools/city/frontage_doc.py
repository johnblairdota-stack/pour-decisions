"""The hand-noted street notes, as one document: tools/city/street_frontage.json plus every area file in
tools/city/frontage/*.json (one per pour site, e.g. bowen_hills.json), so threads working on different sites
never edit the same file. Lists are joined in file-name order; dicts (e.g. 'marks') are joined key by key.

No bpy here: photo_pose.py and the Blender builders both read the notes through load().
"""
import glob
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MAIN = os.path.join(HERE, "street_frontage.json")
AREAS = os.path.join(HERE, "frontage")


def files():
    """The notes files; a site's matched camera views may sit beside its notes as <site>.views.json and are skipped."""
    areas = [f for f in sorted(glob.glob(os.path.join(AREAS, "*.json"))) if not f.endswith(".views.json")]
    return ([MAIN] if os.path.exists(MAIN) else []) + areas


def load():
    out = {}
    for f in files():
        d = json.load(open(f))
        for k, v in d.items():
            if k == "about":
                continue
            if isinstance(v, list):
                out.setdefault(k, []).extend(v)
            elif isinstance(v, dict):
                m = out.setdefault(k, {})
                for kk, vv in v.items():
                    if isinstance(vv, list):
                        m.setdefault(kk, []).extend(vv)
                    else:
                        m[kk] = vv
    return out
