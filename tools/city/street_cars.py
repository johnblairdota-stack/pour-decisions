"""Find the cars, vans, buses and trucks in an aerial photo tile, so the street layer can paint them out of the
ground (John, 15 Dec: "Paint out every car"; the 14 Nov rule is no cars in the renders).

    street_cars.py <aerial dir> <out dir> <E_N> [<E_N> ...]
    street_cars.py <aerial dir> <out dir> all        every street tile (a cover mask in a street set), skipping done ones

Writes <out dir>/cars_<E_N>.json: {"tile", "cars": [[[x, y] x4 corners in local metres], ...], "kinds": [...]}.
Every street tile's file is kept in the project files (street-data/cars/), where street_detail looks for it.
A tile whose photo is not in <aerial dir> is fetched first (tools/sites/aerial_hi.py) and, with CARS_DROP=1,
deleted again after, so a run over the whole city needs room for one photo at a time.

The detector is a stock YOLO11 oriented-box model trained on DOTA (aerial photos at about this ground size), via
the ultralytics package: `pip install ultralytics` in its own venv (it brings torch, about 6 GB). Hand-made blob
rules found about half the cars and hit shadows (12-15 Dec); this finds nearly all of them and nothing else.
The weights (yolo11m-obb.pt, 40 MB) download from the ultralytics GitHub releases on first use. ultralytics and its
weights are AGPL-3.0: this is a tool run on our side to make data (car outlines), nothing of it ships in the game.
Run it on a tile's photo before a render; street_detail paints out the cars it lists (street_clean.py), and a tile
without a cars file keeps its cars.
"""
import json
import os
import sys

from PIL import Image

E0, N0 = 503046.57, 6962279.05          # local metres = MGA56 - this
WIN, STEP = 1024, 768                    # model input; source windows are WIN / UP across (85 m at 8 px/m), overlapping a quarter
UP = 1.5                                 # the photo enlarged 1.5 times: a dark car on pale road was missed at 1:1 and found here


def detect(model, photo):
    im = Image.open(photo).convert("RGB")
    n = im.size[0]
    found = []
    sw, ss = int(WIN / UP), int(STEP / UP)
    starts = sorted(set(min(v, n - sw) for v in range(0, n - sw + ss, ss)))
    for y0 in starts:
        for x0 in starts:
            crop = im.crop((x0, y0, x0 + sw, y0 + sw)).resize((WIN, WIN), Image.BICUBIC)
            r = model.predict(crop, imgsz=WIN, conf=0.2, verbose=False)[0]
            for poly, cl, cf in zip(r.obb.xyxyxyxy.tolist(), r.obb.cls.tolist(), r.obb.conf.tolist()):
                name = r.names[int(cl)]
                if "vehicle" in name:
                    found.append(([(x / UP + x0, y / UP + y0) for x, y in poly], name, cf))
    keep = []                                            # the window overlap finds some twice
    found.sort(key=lambda f: -f[2])
    for p, name, cf in found:
        cx, cy = sum(q[0] for q in p) / 4, sum(q[1] for q in p) / 4
        if all((cx - k[1]) ** 2 + (cy - k[2]) ** 2 > 12 ** 2 for k in keep):
            keep.append((p, cx, cy, name))
    return n, keep


def main():
    from ultralytics import YOLO
    model = YOLO(os.environ.get("CARS_MODEL", "yolo11m-obb.pt"))
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    tiles = sys.argv[3:]
    if tiles == ["all"]:
        sets = os.environ.get("STREET_SETS", "/mnt/project-files/street-data/sets")
        tiles = sorted({f[6:-8] for d in os.listdir(sets) if os.path.isdir(os.path.join(sets, d))
                        for f in os.listdir(os.path.join(sets, d)) if f.startswith("cover_") and f.endswith(".bits.gz")})
        tiles = [t for t in tiles if not os.path.exists(os.path.join(out, "cars_%s.json" % t))]
        print("tiles to do:", len(tiles), flush=True)
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sites"))
    import threading
    import time
    import aerial_hi
    got = {}

    def fetch(t):                                     # the photo service drops out now and then: wait and try again
        if os.path.exists(os.path.join(src, t + ".jpg")):
            got[t] = False
            return
        for wait in (0, 30, 120, 300, 600):
            time.sleep(wait)
            try:
                got[t] = aerial_hi.tile(src, t)
                return
            except Exception as e:                    # noqa: BLE001
                print(t, "fetch failed:", e, flush=True)
        got[t] = None
    nxt = None
    for i, t in enumerate(tiles):
        e, nn = [int(v) for v in t.split("_")]
        bx0, by1 = e * 1000 - E0, (nn + 1) * 1000 - N0
        photo = os.path.join(src, t + ".jpg")
        if nxt is None:
            fetch(t)
        else:
            nxt.join()
        if i + 1 < len(tiles):                        # fetch the next photo while this one is searched
            nxt = threading.Thread(target=fetch, args=(tiles[i + 1],))
            nxt.start()
        fetched = got.get(t)
        if fetched is None:
            print(t, "skipped: no photo", flush=True)
            continue
        n, keep = detect(model, photo)
        px = n / 1000.0
        cars = [[[round(bx0 + x / px, 2), round(by1 - y / px, 2)] for x, y in p] for p, _, _, _ in keep]
        tmp = os.path.join(out, "cars_%s.json.tmp" % t)
        json.dump({"tile": t, "cars": cars, "kinds": [k[3] for k in keep]}, open(tmp, "w"))
        os.replace(tmp, os.path.join(out, "cars_%s.json" % t))
        if fetched and os.environ.get("CARS_DROP") == "1":
            os.remove(photo)
        print(t, len(cars), flush=True)


if __name__ == "__main__":
    main()
