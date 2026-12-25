"""Street-view detail for the street-detail tiles (tools/city/street_tiles.json): what a person standing in the
street sees. Data: reference/sites/spire/street/ (tools/sites/street_data.py).

- ground: the 2019 LiDAR ground at 1 m, wearing the sharp aerial photo (Qld AerialOrtho, 12.5 cm), so the real
  lane lines, arrows, crossings, bike lanes, parking bays and driveways are on the road where they really are.
  The photo is not in git (10 MB a tile): STREET_AERIAL=<dir with E_N.jpg>, default the project files folder.
- traffic signals, stop and give way signs (OSM, facing the traffic they control, on the left: we drive on the left)
- street name blades at every corner where two named streets meet (the real names)
- council bus stops (flag, seat or shelter by the council's stop type), gully inlets (lintel + grate at the
  council's surveyed spot and size), parking signs (the council's restriction on the plate)
- street lights, benches, bins, bollards, post boxes, phones, cabinets (OSM)
- the railway: ballast, sleepers, 1067 mm gauge rails, overhead masts and wires, platforms, boom gates

Two ways in: build() as a module of build_all (not wired yet: the pilot), and after_load() on top of saved tiles
(render_pairs.py ... extra=street_detail), which hides the coarse ground, roads and paths of those tiles first.
"""
import gzip
import json
import math
import os

import numpy as np

import layout as L
import common as C
import street_ground as SG

DIR = os.path.join(L.REF, "street")                        # the pilot's set, in the repo
SETS = os.environ.get("STREET_SETS", "/mnt/project-files/street-data/sets")   # the rest of the city: one folder a set of tiles
AERIAL = os.environ.get("STREET_AERIAL", "/mnt/project-files/street-data/aerial_hi")
CACHE = os.environ.get("STREET_CACHE", "/tmp/street_cache")
CARS = os.environ.get("STREET_CARS_ALL", "/mnt/project-files/street-data/cars")     # every street tile's cars (street_cars.py all)
E0, N0 = L.ORIGIN_MGA56
GAUGE = 1.067
COL = {"steel": (0.42, 0.44, 0.46), "galv": (0.6, 0.61, 0.62), "black": (0.02, 0.02, 0.02), "white": (0.9, 0.9, 0.88),
       "red": (0.62, 0.03, 0.03), "green": (0.02, 0.3, 0.12), "blue": (0.02, 0.12, 0.45), "yellow": (0.85, 0.62, 0.02), "yellow_line": (0.80, 0.60, 0.05),
       "concrete": (0.58, 0.57, 0.54), "ballast": (0.33, 0.3, 0.27), "sleeper": (0.5, 0.49, 0.46), "rail": (0.3, 0.2, 0.15),
       "railtop": (0.6, 0.6, 0.6), "grate": (0.08, 0.08, 0.08), "glass": (0.55, 0.65, 0.68), "timber": (0.35, 0.22, 0.12),
       "lens_red": (0.6, 0.03, 0.02), "lens_amber": (0.7, 0.4, 0.02), "lens_green": (0.03, 0.5, 0.15), "lamp": (0.9, 0.88, 0.8),
       "postbox": (0.7, 0.04, 0.04), "cabinet": (0.3, 0.4, 0.32), "platform": (0.5, 0.5, 0.49), "paint": (0.8, 0.8, 0.78), "tactile": (0.8, 0.65, 0.1),
       "pole": (0.36, 0.35, 0.3), "road_red": (0.40, 0.13, 0.08), "wire": (0.015, 0.015, 0.015), "insulator": (0.5, 0.42, 0.36)}
HIDE = ("far_ground_real", "far_path_", "far_roads_asphalt", "far_roads_motorway", "far_roads_paint", "far_roads_rail",
        "far_roads_pole", "far_roads_lamp", "far_roads_signal", "far_roads_lens", "city_detail_line", "wide_tree_")


class Ground:
    """The 1 m ground of every street tile as one mosaic, sampled bilinearly."""

    def __init__(self, doc):
        self.keys = doc["tiles"]
        bs = doc["boxes"]
        self.x0, self.y0 = min(b[0] for b in bs), min(b[1] for b in bs)
        self.x1, self.y1 = max(b[2] for b in bs), max(b[3] for b in bs)
        self.Z = np.full((int(round(self.y1 - self.y0)), int(round(self.x1 - self.x0))), np.nan, "f4")
        for k, b in zip(self.keys, bs):
            a = np.frombuffer(gzip.open(os.path.join(DIR, "ground_%s.i16.gz" % k)).read(), "<i2").reshape(1000, 1000)
            r0, c0 = int(round(self.y1 - b[3])), int(round(b[0] - self.x0))
            self.Z[r0:r0 + 1000, c0:c0 + 1000] = np.where(a == -32768, np.nan, a / 100.0)
        self.fill = np.where(np.isnan(self.Z), np.nanmin(self.Z), self.Z)
        self.want = None                                    # boxes of the tiles being built in full (None: all of them)

    def has(self, x, y):
        return self.want is None or any(b[0] <= x < b[2] and b[1] <= y < b[3] for b in self.want)

    def z(self, x, y):
        fx = min(max(x - self.x0 - 0.5, 0.0), self.Z.shape[1] - 1.001)
        fy = min(max(self.y1 - y - 0.5, 0.0), self.Z.shape[0] - 1.001)
        j, i = int(fx), int(fy)
        tx, ty = fx - j, fy - i
        Z = self.fill
        return float(Z[i, j] * (1 - ty) * (1 - tx) + Z[i, j + 1] * (1 - ty) * tx + Z[i + 1, j] * ty * (1 - tx) + Z[i + 1, j + 1] * ty * tx)


class Roads:
    """Every road segment, to ask 'which road is this thing beside, and on which side'."""

    def __init__(self, roads):
        seg = []
        for w in roads:
            if w["cls"] == "service" and w.get("service") in ("driveway", "parking_aisle"):
                continue
            p = w["pts"]
            for i in range(len(p) - 1):
                seg.append((p[i][0], p[i][1], p[i + 1][0], p[i + 1][1], w["width"]))
        self.s = np.array(seg, "f8").reshape(-1, 5)

    def near(self, x, y):
        """(distance to the centre line, heading of the road, +1 if the point is on its left, half width, foot x, y)"""
        s = self.s
        dx, dy = s[:, 2] - s[:, 0], s[:, 3] - s[:, 1]
        ln = np.maximum(dx * dx + dy * dy, 1e-6)
        t = np.clip(((x - s[:, 0]) * dx + (y - s[:, 1]) * dy) / ln, 0, 1)
        fx, fy = s[:, 0] + t * dx, s[:, 1] + t * dy
        d = np.hypot(x - fx, y - fy)
        i = int(np.argmin(d))
        side = 1.0 if dx[i] * (y - fy[i]) - dy[i] * (x - fx[i]) > 0 else -1.0
        return float(d[i]), math.atan2(dy[i], dx[i]), side, float(s[i, 4]) / 2, float(fx[i]), float(fy[i])


def face(a):
    """Euler rotation for a text object standing upright, read by someone it faces (its normal points along angle a)."""
    return (math.pi / 2, 0.0, a + math.pi / 2)


def plate(buf, x, y, z, w, h, a, t=0.02):
    """A thin upright plate centred on (x, y), bottom at z, facing angle a."""
    buf.box(x, y, z, t, w, h, a)


def disc(buf, x, y, z, r, a, sides=8, t=0.02, rot=0.0):
    """An upright polygon (a stop sign is 8 sides, a give way sign 3) facing angle a."""
    ca, sa = math.cos(a), math.sin(a)
    front, back = [], []
    for k in range(sides):
        q = rot + 2 * math.pi * k / sides
        u, v = r * math.cos(q), r * math.sin(q)
        for lst, off in ((front, t / 2), (back, -t / 2)):
            lst.append((x + ca * off - sa * u, y + sa * off + ca * u, z + v))
    n = sides
    buf.add(front + back, [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)])


WATER = 0.4                                                 # m AHD: ground lower than this on all sides is open water
WET_MIN = 800                                               # m2: smaller low patches are pools and dips, not the river
SHADE = {}                                                  # (E, N) -> 1 m mask of deep shadow in the photo, from street_ground
ROADS = []                                                  # the Roads of every set built, for a film that must keep its bare site off them
FAR_TREES = float(os.environ.get("STREET_FAR_TREES", 1200))  # m past a camera's tiles where the painted trees still stand (0 = off)
NO_TREES = []                                               # [x0, y0, x1, y1] boxes kept clear of trees (a film's cleared site)
# The ground is the aerial photo itself (John, 15 Dec: "Photo ground, no drawn paint"). The rule-built ground
# (surface classes in flat tones, paint read from the photo and laid again as geometry) looked little like the real
# junctions and car parks from the air, and every misread line or island showed. The photo shows every island,
# arrow, wheel stop and kerb as it is. Drawn paint and the kerb model are left out over it (they doubled or moved
# the real ones); STREET_PHOTO_GROUND=0 brings the rule-built ground back, STREET_PHOTO_PAINT=1 the drawn paint.
PHOTO_GROUND = os.environ.get("STREET_PHOTO_GROUND", "1") != "0"
HATCH_KIND = []                                             # per HATCH entry: hatch, zebra, ramp, bump or ybox (a yellow hatched box, laid yellow)
HATCH = []                                                  # hatched spots read from the photo: [[x0, y0, x1, y1, width] per stripe] per spot
BAYS = []                                                   # parking bay lines read from the photo: [x, y, length, heading]
HOUTLINE = []                                               # per HATCH entry: its outline or None
OUTLINES = []                                               # the painted edge of each closed hatch section: [[x, y], ...]
ARROWS = []                                                 # lane arrows read from the photo: [x, y, length, width, heading, kind]
COLOURED = []                                               # red and green road surface read from the photo: {"kind", "area", "poly"}
BUMPS = []                                                  # yellow speed bumps across a car park aisle: [x0, y0, x1, y1, width]
SEALED = {}                                                 # (E, N) -> 1 m mask of ground a car can stand on (car parks well off the road too)


_RINGS = None


def _roofs(bx0, by1):
    """The footprints of the model's buildings in a tile, at 1 m. A block built since the LiDAR flight is not in the
    LiDAR's cover mask, so the photo of its roof was read as ground and lay there as a pale blur (Riverlight North,
    John 8 Dec: "flooded")."""
    global _RINGS
    from PIL import Image, ImageDraw
    if _RINGS is None:
        bp = os.path.join(L.REF, "wide", "buildings_wide.json.gz")
        d = json.load(gzip.open(bp)) if os.path.exists(bp) else []
        _RINGS = [b["tiers"][0]["ring"] for b in (d["buildings"] if isinstance(d, dict) else d)]
        _RINGS = [(min(p[0] for p in r), min(p[1] for p in r), max(p[0] for p in r), max(p[1] for p in r), r) for r in _RINGS]
    im = Image.new("L", (1000, 1000), 0)
    dr = ImageDraw.Draw(im)
    for x0, y0, x1, y1, r in _RINGS:
        if x1 > bx0 and x0 < bx0 + 1000.0 and y1 > by1 - 1000.0 and y0 < by1:
            dr.polygon([(x - bx0, by1 - y) for x, y in r], fill=1)
    return np.asarray(im).astype(bool)


RIM = 1.1                                                    # m the ground runs on past the last cell centre at the edge of a set


def ground_meshes(G, col, bpy, roads=(), paint=None, kerbs=None, surf=None, known=None, paved=None, rails=None):
    """One mesh a tile: a vertex at every 1 m cell centre (one row and column past the tile, so tiles meet)."""
    objs = []
    H, W = G.Z.shape
    for k in G.keys:
        e, n = [int(v) for v in k.split("_")]
        bx0, by1 = e * 1000.0 - E0, (n + 1) * 1000.0 - N0
        if not G.has(bx0 + 500.0, by1 - 500.0):
            continue
        r0, c0 = int(round(G.y1 - by1)), int(round(bx0 - G.x0))
        ra, rb, ca, cb = max(r0 - 1, 0), min(r0 + 1000, H - 1), max(c0 - 1, 0), min(c0 + 1000, W - 1)
        Z = G.Z[ra:rb + 1, ca:cb + 1]
        rows, cols = Z.shape
        xs = G.x0 + ca + 0.5 + np.arange(cols)
        ys = G.y1 - ra - 0.5 - np.arange(rows)
        # At the edge of a set there is no row past the tile, and two sets each stopping at their last cell centre left a
        # 1 m black slit across the road (Abbotsford Road, 25 Dec): the last row runs on over the tile's edge (see RIM).
        rim = []
        if r0 - ra < 1:
            ys[0] += RIM
            rim.append((np.s_[0, :], np.s_[1, :]))
        if rb - r0 < 1000:
            ys[-1] -= RIM
            rim.append((np.s_[-1, :], np.s_[-2, :]))
        if c0 - ca < 1:
            xs[0] -= RIM
            rim.append((np.s_[:, 0], np.s_[:, 1]))
        if cb - c0 < 1000:
            xs[-1] += RIM
            rim.append((np.s_[:, -1], np.s_[:, -2]))
        X, Y = np.meshgrid(xs, ys)
        from scipy import ndimage
        ok = np.isfinite(Z)
        wet = np.where(ok, Z, 9.0) < WATER                  # the river: the LiDAR's flat water, left to the tile's own river surface
        if wet.any():                                       # a backyard pool or a dip in a park is not the river, so keep the big water only
            lab, n = ndimage.label(wet)
            cnt = np.bincount(lab.ravel(), minlength=n + 1)
            cnt[0] = 0
            wet = (cnt >= WET_MIN)[lab]
        if ok.any() and not ok.all():                       # small gaps in the LiDAR ground would show the dark river
            lab, n = ndimage.label(~ok)                     # sheet through the suburb, so fill them from the ground
            cnt = np.bincount(lab.ravel(), minlength=n + 1)  # round about. The river itself is a gap too (water gives
            cnt[0] = 0                                      # no ground return) and must stay one, or the bank's
            small = (cnt < WET_MIN)[lab]                    # height fans out over the water.
            cf = os.path.join(DIR, "cover_%s.bits.gz" % k)
            if os.path.exists(cf) and n:                    # a big roof gives no ground return either, but the LiDAR saw
                cv = np.unpackbits(np.frombuffer(gzip.open(cf).read(), "u1")).reshape(1000, 1000).astype("f4")   # something there,
                cv = np.pad(cv, ((r0 - ra, rb - r0 - 999), (c0 - ca, cb - c0 - 999)), mode="edge")              # and it never does on water:
                roofed = ndimage.mean(cv, lab, np.arange(n + 1)) > 0.5                                           # a covered gap is a building,
                roofed[0] = False                                                                               # not a pond (Riverlight's
                small |= roofed[lab]                                                                            # own block showed the river)
            ind = ndimage.distance_transform_edt(~ok, return_distances=False, return_indices=True)
            Z = np.where(small, Z[tuple(ind)], Z)
            ok |= small
            wet |= ~ok
        river = wet.any()                                   # (the bank runs on under the river's sheet, so the water's edge is a
        if river and not wet.all():                         # smooth line where they cross, not the saw teeth of the 1 m cells)
            lab, n = ndimage.label(~wet)
            cnt = np.bincount(lab.ravel(), minlength=n + 1)
            wet |= (lab > 0) & (cnt < 40)[lab]              # a buoy, a pile or a moored boat, not land
            far, ind = ndimage.distance_transform_edt(wet, return_indices=True)
            bank = wet & (far < 4.5)
            Z = np.where(bank, np.minimum(Z[tuple(ind)], WATER) - 0.45 * far, Z)
            ok, wet = ok | bank, wet & ~bank
        if rim:                                             # each sheet keeps its slope out to the lap and dips a little, so its
            Z = Z.copy()                                    # end goes under the other set's road and no lip shows
            for edge, inner in rim:
                Z[edge] += np.clip(Z[edge] - Z[inner], -0.15, 0.15) * RIM - 0.1
        gs = int(os.environ.get("STREET_GROUND_STEP", "1"))  # e.g. 2: a city film's ground mesh at 2 m (memory); the photo stays sharp
        if gs > 1:
            Z, ok, wet, X, Y = Z[::gs, ::gs], ok[::gs, ::gs], wet[::gs, ::gs], X[::gs, ::gs], Y[::gs, ::gs]
            rows, cols = Z.shape
        quad = ok[:-1, :-1] & ok[:-1, 1:] & ok[1:, :-1] & ok[1:, 1:]
        quad &= ~(wet[:-1, :-1] & wet[:-1, 1:] & wet[1:, :-1] & wet[1:, 1:])
        idx = np.arange(rows * cols).reshape(rows, cols)
        faces = np.stack([idx[1:, :-1][quad], idx[1:, 1:][quad], idx[:-1, 1:][quad], idx[:-1, :-1][quad]], axis=1)
        verts = np.stack([X.ravel(), Y.ravel(), np.where(ok, Z, 0).ravel()], axis=1)
        ob = C.mesh_fast("street_ground_" + k, verts, faces, col, "ground")
        if river:                                           # no LiDAR ground: the river. The coarse ground that carried the
            wv = [(bx0, by1 - 1000.0, WATER - 0.6), (bx0 + 1000.0, by1 - 1000.0, WATER - 0.6), (bx0 + 1000.0, by1, WATER - 0.6), (bx0, by1, WATER - 0.6)]
            wo = C.mesh_fast("street_water_" + k, wv, [[0, 1, 2, 3]], col, "ground")       # river's picture is hidden with the tile
            wm = bpy.data.materials.new("street_water")
            wm.use_nodes = True
            wm["look_done"] = True                          # (the film's look pass repaints any material without this)
            wb = wm.node_tree.nodes["Principled BSDF"]
            wb.inputs["Base Color"].default_value = (0.063, 0.071, 0.074, 1.0)
            wb.inputs["Roughness"].default_value = 0.95      # (matt, as the draped photo it stands in for: a glossy sheet mirrors the whole sky)
            if "Specular IOR Level" in wb.inputs:
                wb.inputs["Specular IOR Level"].default_value = 0.0
            wo.data.materials.clear()
            wo.data.materials.append(wm)
        uv = np.stack([np.clip((X.ravel() - bx0) / 1000.0, 0, 1), np.clip((Y.ravel() - (by1 - 1000.0)) / 1000.0, 0, 1)], axis=1)
        lay = ob.data.uv_layers.new(name="aerial")
        lay.data.foreach_set("uv", uv[faces.ravel()].astype("f4").ravel())
        for p in ob.data.polygons:
            p.use_smooth = True
        m = bpy.data.materials.new("street_ground_" + k)
        m.use_nodes = True
        bs = m.node_tree.nodes["Principled BSDF"]
        bs.inputs["Roughness"].default_value = 0.92
        f = os.path.join(AERIAL, k + ".jpg")
        if os.path.exists(f):
            tex = m.node_tree.nodes.new("ShaderNodeTexImage")
            cf = os.path.join(DIR, "cover_%s.bits.gz" % k)
            cover = np.unpackbits(np.frombuffer(gzip.open(cf).read(), "u1")).reshape(1000, 1000).astype(bool) if os.path.exists(cf) else None
            kn = known[(known[:, 0] > bx0 - 20) & (known[:, 0] < bx0 + 1020) & (known[:, 1] > by1 - 1020) & (known[:, 1] < by1 + 20)] if known is not None else None
            pv = [q for q in (paved or []) if any(bx0 - 20 < x < bx0 + 1020 and by1 - 1020 < y < by1 + 20 for x, y in q[0])]
            prep = SG.prepare(f, k, roads, CACHE, cover, kn, pv, _roofs(bx0, by1), rails)              # the photo read into clean surfaces and real paint
            if paint is not None:
                paint += prep["paint"]
            if prep.get("shade") and os.path.exists(prep["shade"]):
                SHADE[tuple(int(v) for v in k.split("_"))] = np.load(prep["shade"])
            BAYS.extend(prep.get("bays", []))
            HATCH.extend(prep.get("hatch", []))
            HATCH_KIND.extend((prep.get("hatch_kind") or ["hatch"] * len(prep.get("hatch", [])))[:len(prep.get("hatch", []))])
            HOUTLINE.extend((list(prep.get("hatch_outline") or []) + [None] * len(prep.get("hatch", [])))[:len(prep.get("hatch", []))])
            OUTLINES.extend(o for o, k_ in zip(prep.get("hatch_outline", []), prep.get("hatch_kind") or ["hatch"] * len(prep.get("hatch_outline", []))) if o and k_ != "ybox")     # a yellow box's hull is no painted edge
            ARROWS.extend(prep.get("arrows", []))
            BUMPS.extend(prep.get("bumps", []))
            COLOURED.extend(prep.get("coloured", []))
            if prep.get("sealed") and os.path.exists(prep["sealed"]):
                SEALED[tuple(int(v) for v in k.split("_"))] = np.load(prep["sealed"])
            if kerbs is not None and prep.get("kerbs"):
                kerbs.append(np.load(prep["kerbs"]))
            if surf is not None:                            # where the asphalt is, for anything that must sit on the road
                surf.append((bx0, by1, prep["edges"]))
            photo_ground = PHOTO_GROUND
            ground_img = prep["albedo"]
            if photo_ground:
                ground_img = f
                cj = [os.path.join(d, "cars_%s.json" % k) for d in (os.environ.get("STREET_CARS", CACHE), CARS)]    # tools/city/street_cars.py
                cj = next((c for c in cj if os.path.exists(c)), None)
                if cj:
                    import street_clean
                    cj_ = json.load(open(cj))
                    ground_img = os.path.join(CACHE, "ground_%s_nocars_%d_v%d.jpg" % (k, len(cj_["cars"]), street_clean.VERSION))
                    if not os.path.exists(ground_img):
                        street_clean.clean(f, cj_["cars"], prep, roads, cover, ground_img)
                import street_frontage
                sun = [q for q in street_frontage.doc().get("relight", []) if any(bx0 < x < bx0 + 1000 and by1 - 1000 < y < by1 for x, y in (q["ring"] if isinstance(q, dict) else q))]
                if sun:                                     # lawns and roads noted as lying in a tower's shadow in the photo
                    import hashlib
                    import street_clean
                    lit = os.path.join(CACHE, "%s_sun_%s.jpg" % (os.path.basename(ground_img)[:-4], hashlib.md5(json.dumps(sun).encode()).hexdigest()[:8]))
                    if not os.path.exists(lit):
                        os.makedirs(CACHE, exist_ok=True)
                        street_clean.relight(ground_img, sun, bx0, by1, lit)
                    ground_img = lit
            tex.image = bpy.data.images.load(ground_img)
            tex.extension, tex.interpolation = "EXTEND", "Cubic"
            nt = m.node_tree
            ln = nt.links.new

            def img(path):
                t = nt.nodes.new("ShaderNodeTexImage")
                t.image = bpy.data.images.load(path)
                t.image.colorspace_settings.name = "Non-Color"
                t.extension, t.interpolation = "EXTEND", "Cubic"
                return t

            def cut(sock, lo, hi):                           # a hard edge through a soft mask: crisp at any distance
                e = nt.nodes.new("ShaderNodeMapRange")
                e.interpolation_type = "SMOOTHSTEP"
                e.inputs[1].default_value, e.inputs[2].default_value = lo, hi
                ln(sock, e.inputs[0])
                return e.outputs[0]

            def over(fac, under, rgb):
                x = nt.nodes.new("ShaderNodeMix")
                x.data_type = "RGBA"
                x.inputs[7].default_value = tuple(rgb) + (1,)
                ln(fac, x.inputs[0])
                ln(under, x.inputs[6])
                return x.outputs[2]

            sep = nt.nodes.new("ShaderNodeSeparateColor")
            ln(img(prep["edges"]).outputs["Color"], sep.inputs[0])
            if photo_ground:
                colr = tex.outputs["Color"]
            else:
                colr = over(cut(sep.outputs[1], 0.46, 0.54), tex.outputs["Color"], (0.075, 0.115, 0.04))     # lawn
                colr = over(cut(sep.outputs[0], 0.34, 0.4), colr, (0.42, 0.41, 0.38))                        # the kerb: a pale band
                colr = over(cut(sep.outputs[0], 0.5, 0.56), colr, (0.05, 0.05, 0.053))                       # asphalt
                colr = over(cut(img(prep["mask"]).outputs["Color"], 0.4, 0.5), colr, COL["paint"])           # arrows and letters
            geo = nt.nodes.new("ShaderNodeNewGeometry")     # fine grain, so flat tones are not plastic underfoot
            grain = nt.nodes.new("ShaderNodeTexNoise")
            grain.inputs["Scale"].default_value = 28.0
            grain.inputs["Detail"].default_value = 6.0
            ln(geo.outputs["Position"], grain.inputs["Vector"])
            ramp = nt.nodes.new("ShaderNodeMapRange")
            ramp.inputs[1].default_value, ramp.inputs[2].default_value = 0.3, 0.7
            ramp.inputs[3].default_value, ramp.inputs[4].default_value = 0.8, 1.16
            ln(grain.outputs["Fac"], ramp.inputs[0])
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
            mix.inputs[0].default_value = 1.0
            ln(colr, mix.inputs[6])
            ln(ramp.outputs[0], mix.inputs[7])
            ln(mix.outputs[2], bs.inputs["Base Color"])
            high = nt.nodes.new("ShaderNodeMath")           # the road sits 0.13 m below the kerb: shade that step
            high.operation = "MULTIPLY_ADD"
            high.inputs[1].default_value, high.inputs[2].default_value = -0.13, 0.0
            if not photo_ground:                            # (the read asphalt edge is not the real kerb: a drawn step
                ln(cut(sep.outputs[0], 0.4, 0.52), high.inputs[0])     # traced dark lines over the photo)
            else:
                high.inputs[0].default_value = 0.0
            fine = nt.nodes.new("ShaderNodeMath")
            fine.operation = "MULTIPLY_ADD"
            fine.inputs[1].default_value = 0.004
            ln(grain.outputs["Fac"], fine.inputs[0])
            ln(high.outputs[0], fine.inputs[2])
            bump = nt.nodes.new("ShaderNodeBump")
            bump.inputs["Strength"].default_value = 1.0
            bump.inputs["Distance"].default_value = 1.0
            ln(fine.outputs[0], bump.inputs["Height"])
            ln(bump.outputs["Normal"], bs.inputs["Normal"])
        else:
            bs.inputs["Base Color"].default_value = (0.2, 0.2, 0.2, 1)
        ob.data.materials.clear()
        ob.data.materials.append(m)
        objs.append(ob.name)
    return objs


class Verge:
    """Posts and poles never stand on the road: they stand on the footpath just behind the kerb (John, 7 Dec).
    off(x, y) moves a spot that landed on asphalt to 'back' metres behind the nearest edge of it, when one is within reach.
    With the mapped roads it also holds the spot outside each street's usual kerb, measured along the whole street, because
    the photo reading can lose 2-3 m of road in one place (a shadow, a pale patch)."""

    def __init__(self, surf, roads=()):
        from PIL import Image
        Image.MAX_IMAGE_PIXELS = None
        self.tiles = []
        for bx0, by1, path in surf:
            a = np.asarray(Image.open(path))[..., 0] > 140
            self.tiles.append([bx0, by1, a.shape[0] / 1000.0, a, None])
        self.kerbs = self._kerbs(roads) if roads else None

    def _kerbs(self, roads, step=2.0, far=10.0):
        """[x0, y0, x1, y1, left, right] per road segment: the street's usual distance from centre line to kerb on each
        side (a reading every 'step' metres; three in four fall short of it, as misreads mostly lose road), never less than half the mapped width."""
        out = []
        ds = np.arange(0.0, far, 0.25)
        for w in roads:
            if w["cls"] == "service":
                continue
            p, sides = w["pts"], ([], [])
            for (ax, ay), (bx, by) in zip(p, p[1:]):
                ln = math.hypot(bx - ax, by - ay)
                if ln < 0.5:
                    continue
                nx, ny = -(by - ay) / ln, (bx - ax) / ln
                for s in np.arange(step / 2, ln, step):
                    x, y = ax + (bx - ax) * s / ln, ay + (by - ay) * s / ln
                    for got, sd in zip(sides, (1, -1)):
                        on = self._asphalt(x + nx * sd * ds, y + ny * sd * ds)
                        if on is not None and on[:4].any():      # a reading where the centre line itself is road
                            off = np.nonzero(~on[4:])[0]
                            if len(off):                         # none: a junction mouth or a car park, no kerb here
                                got.append(ds[4 + off[0]])
            half = w["width"] / 2
            l, r = (min(max(half, float(np.percentile(g, 75))), half + 4.0) if len(g) >= 5 else half for g in sides)
            out += [(ax, ay, bx, by, l, r) for (ax, ay), (bx, by) in zip(p, p[1:]) if math.hypot(bx - ax, by - ay) >= 0.5]
        return np.array(out, "f8").reshape(-1, 6)

    def _asphalt(self, xs, ys):
        for bx0, by1, sc, a, _ in self.tiles:
            if bx0 <= xs[0] < bx0 + 1000 and by1 - 1000 < ys[0] <= by1:
                return a[np.clip(((by1 - ys) * sc).astype(int), 0, a.shape[0] - 1), np.clip(((xs - bx0) * sc).astype(int), 0, a.shape[1] - 1)]
        return None

    def outside(self, x, y, back=0.45):
        """The spot pushed straight out from any street it is inside the usual kerbs of (both streets, at a corner)."""
        if self.kerbs is None or not len(self.kerbs):
            return x, y
        k = self.kerbs
        k = k[(np.minimum(k[:, 0], k[:, 2]) - 15 < x) & (np.maximum(k[:, 0], k[:, 2]) + 15 > x) & (np.minimum(k[:, 1], k[:, 3]) - 15 < y) & (np.maximum(k[:, 1], k[:, 3]) + 15 > y)]
        for _ in range(12):
            worst = None
            for ax, ay, bx, by, l, r in k:
                ln = math.hypot(bx - ax, by - ay)
                ux, uy = (bx - ax) / ln, (by - ay) / ln
                t, v = (x - ax) * ux + (y - ay) * uy, (y - ay) * ux - (x - ax) * uy
                need = l if v >= 0 else r
                if 0 <= t <= ln and abs(v) < need and (worst is None or need - abs(v) > worst[0]):
                    m = (need + back - abs(v)) * (1 if v >= 0 else -1)
                    worst = (need - abs(v), x - uy * m, y + ux * m)
            if worst is None:
                break
            x, y = worst[1:]
        return x, y

    @staticmethod
    def _solid(a, sc, least=12.0):
        """The asphalt with its specks filled: a stop line, a patch or a painted-out car (under 'least' m2) is still road,
        not a footpath to stand a sign on (24 Dec: the Ryan St corner's signs stood on the stop line)."""
        from scipy import ndimage
        lab, n = ndimage.label(~a)
        if not n:
            return a
        size = np.bincount(lab.ravel())
        small = size < least * sc * sc
        small[0] = False
        return a | small[lab]

    def off(self, x, y, back=0.45, reach=6.0):
        return self.outside(*self._off(x, y, back, reach), back)

    def _off(self, x, y, back, reach):
        for t in self.tiles:
            bx0, by1, sc, a, near = t
            if not (bx0 <= x < bx0 + 1000 and by1 - 1000 < y <= by1):
                continue
            i, j = min(int((by1 - y) * sc), a.shape[0] - 1), min(int((x - bx0) * sc), a.shape[1] - 1)
            if near is None:
                from scipy import ndimage
                a = t[3] = self._solid(a, sc)
                near = t[4] = ndimage.distance_transform_edt(a, return_distances=False, return_indices=True).astype("i4")
            if not a[i, j]:
                return x, y
            ex, ey = bx0 + (near[1, i, j] + 0.5) / sc, by1 - (near[0, i, j] + 0.5) / sc
            d = math.hypot(ex - x, ey - y)
            if d > reach or d < 1e-6:
                return x, y
            return ex + (ex - x) / d * back, ey + (ey - y) / d * back
        return x, y


VERGE = None


def kerbside(x, y):
    return VERGE.off(x, y) if VERGE else (x, y)


def off_road(t, R):
    """A tree whose LiDAR top hangs over a mapped road grows from the footpath: its trunk moves behind the kerb too."""
    d, _, _, half, _, _ = R.near(t[0], t[1])
    return [*kerbside(t[0], t[1]), *t[2:]] if d < half + 4.0 and VERGE and VERGE.outside(t[0], t[1], 0.0) != (t[0], t[1]) else t


def signal_head(B, x, y, z, a):
    """A three-aspect lantern with its black target board, facing angle a (towards the drivers it controls)."""
    plate(B["black"], x, y, z - 0.1, 0.5, 1.3, a, 0.03)
    ca, sa = math.cos(a), math.sin(a)
    B["black"].box(x - ca * 0.12, y - sa * 0.12, z, 0.22, 0.32, 1.1, a)
    for q, key in enumerate(("lens_green", "lens_amber", "lens_red")):
        disc(B[key], x + ca * 0.03, y + sa * 0.03, z + 0.2 + q * 0.34, 0.1, a, 10, 0.03)


def arms_of(roads):
    """node id -> the road arms leaving it: (heading away from the node, road width, True if traffic can drive in along it)."""
    out = {}
    for w in roads:
        p, ns = w["pts"], w["nodes"]
        for i, n in enumerate(ns):
            for j in (i - 1, i + 1):
                if 0 <= j < len(p):
                    comes_in = not (w["oneway"] and j > i)      # a one-way road only brings traffic from its start
                    out.setdefault(n, []).append((math.atan2(p[j][1] - p[i][1], p[j][0] - p[i][0]), w["width"], comes_in, w["cls"]))
    return out


def signals(B, pts, G, arms):
    """A post with a lantern at the stop line of every approach, on the driver's left (and a second on the right
    where the approach is three lanes or more). Signalled crossings get a post each side with the push button."""
    n = 0
    for p in pts:
        if p["k"] != "signal":
            continue
        mine = arms.get(p["osm"], [])
        widest = max([a[1] for a in mine] or [6.0])
        back = widest / 2 + 1.5 if len(mine) > 2 else 1.5      # at a junction the stop line is back from the cross street
        for h_out, wd, comes_in, cls in mine:
            if not comes_in or cls == "service":
                continue
            h = h_out + math.pi                                 # the way the approaching traffic is driving
            lx, ly = -math.sin(h), math.cos(h)
            for side, need in ((1, 0.0), (-1, 9.5)):
                if wd < need:
                    continue
                o = (wd / 2 + 0.7) * side
                x = p["x"] + math.cos(h_out) * back + lx * o
                y = p["y"] + math.sin(h_out) * back + ly * o
                x, y = kerbside(x, y)
                z = G.z(x, y)
                B["galv"].beam((x, y, z), (x, y, z + 3.9), 0.11)
                signal_head(B, x, y, z + 2.6, h_out)
                n += 1
    for p in pts:
        if p["k"] == "crossing" and p.get("crossing") == "traffic_signals" and "h" in p and len(arms.get(p["osm"], [])) <= 2:
            lx, ly = -math.sin(p["h"]), math.cos(p["h"])
            for side in (1, -1):
                o = (p["width"] / 2 + 0.5) * side
                x, y = p["x"] + lx * o, p["y"] + ly * o
                x, y = kerbside(x, y)
                z = G.z(x, y)
                B["galv"].beam((x, y, z), (x, y, z + 2.9), 0.1)
                B["black"].box(x, y, z + 2.2, 0.25, 0.25, 0.55, p["h"])
                B["yellow"].box(x, y, z + 1.0, 0.16, 0.12, 0.25, p["h"])     # the push button box
                n += 1
    return n


SIGN_POSTS = []                                             # where control_signs stood its posts, so a name post stands clear


def control_signs(B, T, pts, G):
    """Stop (red octagon) and give way (white triangle, red edge) signs facing their approach, on its left."""
    n = 0
    for p in pts:
        if p["k"] not in ("stop", "give_way") or "h" not in p:
            continue
        fwd = {"forward": 1, "backward": -1}.get(p.get("direction"), p.get("end", 1))
        h = p["h"] if fwd == 1 else p["h"] + math.pi
        lx, ly = -math.sin(h), math.cos(h)
        o = p["width"] / 2 + 0.9
        x, y = p["x"] + lx * o, p["y"] + ly * o
        x, y = kerbside(x, y)
        SIGN_POSTS.append((x, y))
        z = G.z(x, y)
        a = h + math.pi
        ca, sa = math.cos(a), math.sin(a)
        B["galv"].beam((x, y, z), (x, y, z + 2.9), 0.06)
        if p["k"] == "stop":
            disc(B["red"], x + ca * 0.04, y + sa * 0.04, z + 2.45, 0.42, a, 8, 0.02, math.pi / 8)
            T.append(("STOP", (x + ca * 0.06, y + sa * 0.06, z + 2.45), a, 0.27, COL["white"]))
        else:
            disc(B["red"], x + ca * 0.04, y + sa * 0.04, z + 2.5, 0.5, a, 3, 0.02, -math.pi / 2)
            disc(B["white"], x + ca * 0.055, y + sa * 0.055, z + 2.53, 0.38, a, 3, 0.02, -math.pi / 2)
            T.append(("GIVE\nWAY", (x + ca * 0.075, y + sa * 0.075, z + 2.6), a, 0.11, COL["black"]))
        n += 1
    return n


def name_blades(B, T, junctions, G):
    """A street name blade for each street at a corner: white blade, black letters, both faces, on one post."""
    n = 0
    for j in junctions:
        arms = {}
        for a in j["arms"]:
            if a["name"] and a["cls"] not in ("motorway", "motorway_link", "trunk_link"):
                arms.setdefault(a["name"], a)
        if len(arms) < 2:
            continue
        names = sorted(arms)
        a1, a2 = arms[names[0]], arms[names[1]]
        turn = math.sin(a2["h"] - a1["h"])
        if abs(turn) < 0.35:                               # the two streets run on from each other: no corner to stand on
            continue
        x = j["x"] + math.cos(a1["h"]) * (a2["width"] / 2 + 1.0) + math.cos(a2["h"]) * (a1["width"] / 2 + 1.0)
        y = j["y"] + math.sin(a1["h"]) * (a2["width"] / 2 + 1.0) + math.sin(a2["h"]) * (a1["width"] / 2 + 1.0)
        x, y = kerbside(x, y)
        if any(math.hypot(x - q[0], y - q[1]) < 0.4 for q in SIGN_POSTS):    # two posts in one spot draw as a black pole
            x, y = kerbside(x + math.cos(a1["h"]) * 0.7, y + math.sin(a1["h"]) * 0.7)
        z = G.z(x, y)
        B["galv"].beam((x, y, z), (x, y, z + 3.1), 0.06)
        for q, nm in enumerate(names[:3]):
            h = arms[nm]["h"]
            zz = z + 2.75 - q * 0.22
            ln = max(0.75, 0.085 * len(nm) + 0.25)
            cx, cy = x + math.cos(h) * (ln / 2 + 0.05), y + math.sin(h) * (ln / 2 + 0.05)
            B["white"].box(cx, cy, zz, ln, 0.02, 0.19, h)
            for sd in (1, -1):
                a = h + sd * math.pi / 2
                T.append((nm, (cx + math.cos(a) * 0.014, cy + math.sin(a) * 0.014, zz + 0.095), a, 0.1, COL["black"]))
        n += 1
    return n


def bus_stops(B, T, stops, R, G):
    """Council stops: the flag pole at the surveyed spot; a seat ('3 - Regular with seat') or a shelter (types 4
    and up: regular, premium, station) behind it, along the kerb."""
    n = {"flags": 0, "seats": 0, "shelters": 0}
    for s in stops:
        d, h, side, half, fx, fy = R.near(s["x"], s["y"])
        if d > 25:
            continue
        ox, oy = -math.sin(h) * side, math.cos(h) * side     # away from the road
        x, y = fx + ox * (half + 0.8), fy + oy * (half + 0.8)
        z = G.z(x, y)
        a = h + (math.pi if side > 0 else 0.0)               # the flag faces the traffic coming along its kerb
        B["galv"].beam((x, y, z), (x, y, z + 3.0), 0.075)
        ca, sa = math.cos(a), math.sin(a)
        plate(B["blue"], x + ox * 0.22, y + oy * 0.22, z + 2.3, 0.4, 0.6, a, 0.03)
        plate(B["yellow"], x + ox * 0.22 + ca * 0.02, y + oy * 0.22 + sa * 0.02, z + 2.72, 0.4, 0.16, a, 0.03)
        for sd in (0.0, math.pi):
            T.append(("BUS", (x + ox * 0.22 + math.cos(a + sd) * 0.045, y + oy * 0.22 + math.sin(a + sd) * 0.045, z + 2.8), a + sd, 0.1, COL["black"]))
            T.append((str(s.get("hastus") or ""), (x + ox * 0.22 + math.cos(a + sd) * 0.03, y + oy * 0.22 + math.sin(a + sd) * 0.03, z + 2.5), a + sd, 0.12, COL["white"]))
        n["flags"] += 1
        kind = str(s.get("bus_stop_type") or "")[:1]
        tx, ty = math.cos(h), math.sin(h)
        cx, cy = x + ox * 1.0 - tx * 2.6 * side, y + oy * 1.0 - ty * 2.6 * side
        cz = G.z(cx, cy)
        if kind == "3":
            B["timber"].box(cx, cy, cz + 0.42, 1.8, 0.42, 0.05, h)
            B["timber"].box(cx + ox * 0.2, cy + oy * 0.2, cz + 0.55, 1.8, 0.04, 0.32, h)
            for q in (-0.75, 0.75):
                B["steel"].box(cx + tx * q, cy + ty * q, cz, 0.06, 0.4, 0.44, h)
            n["seats"] += 1
        elif kind in "45678" and kind:
            B["steel"].box(cx, cy, cz + 2.4, 4.0, 1.7, 0.08, h)                                  # roof
            B["glass"].box(cx + ox * 0.8, cy + oy * 0.8, cz + 0.15, 3.8, 0.03, 2.1, h)           # back glass
            for q in (-1.9, 1.9):
                B["steel"].box(cx + tx * q + ox * 0.8, cy + ty * q + oy * 0.8, cz, 0.08, 0.08, 2.4, h)
                B["glass"].box(cx + tx * q + ox * 0.3, cy + ty * q + oy * 0.3, cz + 0.15, 0.03, 1.0, 2.1, h)
            B["timber"].box(cx + ox * 0.45, cy + oy * 0.45, cz + 0.42, 2.4, 0.4, 0.05, h)
            n["shelters"] += 1
    return n


def gullies(B, rows, R, G):
    """Council gully inlets: the grate in the channel and the concrete lintel in the kerb, at the surveyed size."""
    n = 0
    for g in rows:
        if g.get("subtypecd") != "GULLY INLET":
            continue
        d, h, side, half, fx, fy = R.near(g["x"], g["y"])
        if d > half + 4:
            continue
        x, y = g["x"], g["y"]
        z = G.z(x, y)
        try:
            gl, gw = [float(v) / 1000 for v in str(g.get("inletsize") or "900 * 600").replace("x", "*").split("*")[:2]]
        except ValueError:
            gl, gw = 0.9, 0.6
        gl, gw = min(max(gl, 0.4), 2.4), min(max(gw, 0.3), 1.0)
        ox, oy = -math.sin(h) * side, math.cos(h) * side
        B["grate"].box(x - ox * gw / 2, y - oy * gw / 2, z + 0.005, gl, gw, 0.02, h)
        for q in range(int(gl / 0.09)):                                             # the bars
            t = -gl / 2 + 0.045 + q * 0.09
            B["steel"].box(x - ox * gw / 2 + math.cos(h) * t, y - oy * gw / 2 + math.sin(h) * t, z + 0.02, 0.025, gw, 0.012, h)
        if g.get("linteltype") or "KERB" in str(g.get("orientation") or ""):
            try:
                ll = min(max(float(g.get("lintellength") or 2.4), 0.9), 4.8)
            except ValueError:
                ll = 2.4
            B["concrete"].box(x + ox * 0.18, y + oy * 0.18, z - 0.25, ll, 0.36, 0.4, h)      # lintel over the kerb opening, bedded in the ground
            B["black"].box(x + ox * 0.08, y + oy * 0.08, z + 0.01, ll - 0.3, 0.2, 0.09, h)    # the dark throat
        n += 1
    return n


PLATE = {"No Stopping": ("red", "NO\nSTOPPING"), "No Parking": ("red", "NO\nPARKING"), "Clearway": ("red", "CLEARWAY"),
         "Bus Taxi & Special Vehicle Zones": ("red", "BUS\nZONE"), "Loading Zones": ("red", "LOADING\nZONE"),
         "Parallel Parking": ("green", "P"), "Angle Parking": ("green", "P"), "Meter Parking": ("green", "P\nMETER"),
         "Accessible Parking": ("blue", "P"), "Motorcycle Parking": ("green", "P\nM/CYCLE")}


def parking_signs(B, T, rows, R, G):
    """Council parking signs: a post and plate at the kerb, the restriction's own words on the plate."""
    n = 0
    for s in rows:
        d, h, side, half, fx, fy = R.near(s["x"], s["y"])
        if d > half + 8:
            continue
        ox, oy = -math.sin(h) * side, math.cos(h) * side
        x, y = fx + ox * max(d, half + 0.5), fy + oy * max(d, half + 0.5)
        z = G.z(x, y)
        a = h + (math.pi if side > 0 else 0.0)
        ca, sa = math.cos(a), math.sin(a)
        colr, words = PLATE.get(s.get("signcategory"), ("green", "P"))
        kind = str(s.get("parkingrestrictiontype") or "")
        if colr == "green" and kind[:1].isdigit():
            words = kind.split(" ")[0]                                                  # "2P", "1/4P"
        B["galv"].beam((x, y, z), (x, y, z + 2.75), 0.05)
        plate(B["white"], x + ca * 0.035, y + sa * 0.035, z + 2.2, 0.3, 0.45, a, 0.015)
        plate(B[colr], x + ca * 0.04, y + sa * 0.04, z + 2.56, 0.3, 0.09, a, 0.015)
        T.append((words, (x + ca * 0.05, y + sa * 0.05, z + 2.44), a, 0.075 if "\n" in words or len(words) > 3 else 0.14, COL[colr]))
        times = str(s.get("parkingrestrictiondaysandtimes") or "")
        if times and times != "None":
            T.append((times[:22].replace(":", " ", 1), (x + ca * 0.05, y + sa * 0.05, z + 2.27), a, 0.032, COL["black"]))
        n += 1
    return n


def furniture(B, pts, R, G, poles=()):
    n = {}
    for p in pts:
        k = p["k"]
        x, y = p["x"], p["y"]
        z = G.z(x, y)
        if k == "lamp":
            if any(math.hypot(x - px, y - py) < 8.0 for px, py in poles):   # the light on the power pole there
                continue
            d, h, side, half, fx, fy = R.near(x, y)
            if d > 30:
                continue
            ox, oy = -math.sin(h) * side, math.cos(h) * side
            if d < half + 0.4:                                # mapped on the road line: stand it on the verge
                x, y = fx + ox * (half + 0.8), fy + oy * (half + 0.8)
                z = G.z(x, y)
            B["galv"].beam((x, y, z), (x, y, z + 9.0), 0.16)
            hx, hy = x - ox * 2.2, y - oy * 2.2
            B["galv"].beam((x, y, z + 8.9), (hx, hy, z + 9.3), 0.09)
            B["lamp"].box(hx, hy, z + 9.2, 0.3, 0.7, 0.12, h)
        elif k == "bench":
            d, h = R.near(x, y)[:2]
            B["timber"].box(x, y, z + 0.42, 1.8, 0.45, 0.05, h)
            B["timber"].box(x - math.sin(h) * 0.2, y + math.cos(h) * 0.2, z + 0.55, 1.8, 0.04, 0.3, h)
        elif k == "bin":
            B["steel"].box(x, y, z, 0.5, 0.5, 1.05)
        elif k == "bollard":
            B["black"].box(x, y, z, 0.14, 0.14, 0.95)
        elif k == "post_box":
            B["postbox"].box(x, y, z, 0.45, 0.45, 1.2)
        elif k == "phone":
            B["steel"].box(x, y, z, 0.9, 0.3, 2.3)
        elif k == "cabinet":
            B["cabinet"].box(x, y, z, 0.9, 0.4, 1.2, R.near(x, y)[1])
        elif k == "bike_rack":
            for q in (-0.5, 0.0, 0.5):
                B["galv"].box(x + q, y, z, 0.05, 0.6, 0.85)
        else:
            continue
        n[k] = n.get(k, 0) + 1
    return n


def railway(B, doc, G):
    """Tracks (ballast, concrete sleepers every 685 mm, rails at 1067 mm), overhead masts every 55 m with the
    contact and catenary wires, platforms 1.0 m above rail with the yellow edge, boom gates at level crossings."""
    n = {"track_m": 0.0, "sleepers": 0, "masts": 0, "platforms": 0, "boom_gates": 0}
    for r in doc["rail"]:
        pts = C.densify([tuple(p) for p in r["pts"]], 0.685)
        if len(pts) < 2:
            continue
        zs = [G.z(x, y) for x, y in pts]
        for k in range(2, len(zs) - 2):                     # the track bed is smooth even where the 1 m ground is not
            zs[k] = sum(zs[k - 2:k + 3]) / 5.0
        prev = None
        for i, (x, y) in enumerate(pts):
            j0, j1 = max(i - 1, 0), min(i + 1, len(pts) - 1)
            h = math.atan2(pts[j1][1] - pts[j0][1], pts[j1][0] - pts[j0][0])
            z = zs[i] + 0.12
            B["sleeper"].box(x, y, z, 0.23, 2.15, 0.12, h)
            n["sleepers"] += 1
            if prev:
                px, py, pz, ph = prev
                for sd in (1, -1):
                    o = sd * GAUGE / 2
                    a = (px - math.sin(ph) * o, py + math.cos(ph) * o, pz + 0.2)
                    b = (x - math.sin(h) * o, y + math.cos(h) * o, z + 0.2)
                    B["rail"].beam(a, b, 0.07, 0.16)
                    B["railtop"].beam((a[0], a[1], a[2] + 0.085), (b[0], b[1], b[2] + 0.085), 0.065, 0.012)
                if i % 4 == 0:
                    lx, ly = -math.sin(h), math.cos(h)
                    q0 = pts[max(i - 4, 0)]
                    B["ballast"].add([(q0[0] + lx * 1.9, q0[1] + ly * 1.9, zs[max(i - 4, 0)] - 0.05), (q0[0] + lx * 1.35, q0[1] + ly * 1.35, zs[max(i - 4, 0)] + 0.2),
                                      (q0[0] - lx * 1.35, q0[1] - ly * 1.35, zs[max(i - 4, 0)] + 0.2), (q0[0] - lx * 1.9, q0[1] - ly * 1.9, zs[max(i - 4, 0)] - 0.05),
                                      (x + lx * 1.9, y + ly * 1.9, zs[i] - 0.05), (x + lx * 1.35, y + ly * 1.35, zs[i] + 0.2),
                                      (x - lx * 1.35, y - ly * 1.35, zs[i] + 0.2), (x - lx * 1.9, y - ly * 1.9, zs[i] - 0.05)],
                                     [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3]])
            prev = (x, y, z, h)
            if r["electrified"] and not r["service"] and i % 80 == 40:
                lx, ly = -math.sin(h), math.cos(h)
                mx, my = x + lx * 2.9, y + ly * 2.9
                mz = G.z(mx, my)
                B["galv"].beam((mx, my, mz), (mx, my, mz + 7.6), 0.25)
                B["galv"].beam((mx, my, mz + 6.9), (x, y, z + 6.75), 0.07)
                B["galv"].beam((mx, my, mz + 5.6), (x, y, z + 5.55), 0.05)
                n["masts"] += 1
        if r["electrified"] and not r["service"]:
            for i in range(40, len(pts) - 80, 80):
                a, b = pts[i], pts[i + 80]
                za, zb = zs[i] + 0.12, zs[i + 80] + 0.12
                B["black"].beam((a[0], a[1], za + 5.55), (b[0], b[1], zb + 5.55), 0.02)
                mid = pts[i + 40]
                zm = zs[i + 40] + 0.12
                B["black"].beam((a[0], a[1], za + 6.75), (mid[0], mid[1], zm + 5.9), 0.02)
                B["black"].beam((mid[0], mid[1], zm + 5.9), (b[0], b[1], zb + 6.75), 0.02)
        n["track_m"] += C.line_length(pts)
    for p in doc["platforms"]:
        ring = [tuple(q) for q in p["pts"]]
        if p["closed"] and len(ring) > 3:
            ring = ring[:-1]
            z = max(G.z(x, y) for x, y in ring)
            B["platform"].prism(ring, z - 0.3, z + 1.05)
            B["tactile"].prism([(x + (sum(q[0] for q in ring) / len(ring) - x) * 0.04, y + (sum(q[1] for q in ring) / len(ring) - y) * 0.04) for x, y in ring], z + 1.05, z + 1.058)
            cx, cy = sum(q[0] for q in ring) / len(ring), sum(q[1] for q in ring) / len(ring)
            far = max(ring, key=lambda q: math.hypot(q[0] - cx, q[1] - cy))
            h = math.atan2(far[1] - cy, far[0] - cx)
            B["steel"].box(cx, cy, z + 1.05 + 3.0, 24.0, 3.2, 0.12, h)                           # the platform awning
            for q in (-10, -5, 0, 5, 10):
                B["steel"].box(cx + math.cos(h) * q, cy + math.sin(h) * q, z + 1.05, 0.16, 0.16, 3.0, h)
            n["platforms"] += 1
    for p in doc["points"]:
        if p["k"] != "level_crossing" or "h" not in p:
            continue
        for toward in (1, -1):
            h = p["h"] if toward == 1 else p["h"] + math.pi
            lx, ly = -math.sin(h), math.cos(h)
            x = p["x"] - math.cos(h) * 4.5 + lx * (p["width"] / 2 + 0.8)
            y = p["y"] - math.sin(h) * 4.5 + ly * (p["width"] / 2 + 0.8)
            z = G.z(x, y)
            B["galv"].beam((x, y, z), (x, y, z + 4.2), 0.14)
            for q in (-0.4, 0.4):                                                              # the pair of red flashers
                disc(B["black"], x + lx * q - math.cos(h) * 0.1, y + ly * q - math.sin(h) * 0.1, z + 2.6, 0.28, h + math.pi, 12, 0.04)
                disc(B["lens_red"], x + lx * q - math.cos(h) * 0.13, y + ly * q - math.sin(h) * 0.13, z + 2.6, 0.12, h + math.pi, 12, 0.03)
            for q in (0.6, -0.6):                                                              # the crossbuck
                B["white"].beam((x - lx * 0.6 - math.cos(h) * 0.06, y - ly * 0.6 - math.sin(h) * 0.06, z + 3.4 - q),
                                (x + lx * 0.6 - math.cos(h) * 0.06, y + ly * 0.6 - math.sin(h) * 0.06, z + 3.4 + q), 0.03, 0.2)
            bx, by = x - lx * (p["width"] / 2 + 0.6), y - ly * (p["width"] / 2 + 0.6)          # the boom, raised
            B["white"].beam((x, y, z + 1.1), (x - lx * 0.9, y - ly * 0.9, z + 1.1 + min(p["width"] * 0.9, 5.5)), 0.1)
            B["red"].beam((x - lx * 0.3, y - ly * 0.3, z + 1.1 + min(p["width"] * 0.3, 1.8)), (x - lx * 0.5, y - ly * 0.5, z + 1.1 + min(p["width"] * 0.5, 3.0)), 0.11)
            n["boom_gates"] += 1
    n["track_m"] = round(n["track_m"])
    return n


def sets():
    """Every set of street tiles on hand: the pilot in the repo, then the city's sets from the project files."""
    out = [DIR] if os.path.exists(os.path.join(DIR, "features.json.gz")) else []
    if os.path.isdir(SETS):
        out += sorted(os.path.join(SETS, d) for d in os.listdir(SETS) if os.path.exists(os.path.join(SETS, d, "features.json.gz")))
    return out


def build(col=None, d=None, near=None):
    import bpy
    global DIR
    DIR = d or DIR                                          # Ground and the cover masks read from the set being built
    f = os.path.join(DIR, "features.json.gz")
    if not os.path.exists(f):
        return {"module": "street_detail", "objects": [], "note": "no street data"}
    doc = json.load(L.ropen(f))
    col = col or C.collection("street_detail")
    G, R = Ground(doc), Roads(doc["roads"])
    import street_park
    street_park.level(G)                                    # boats and pontoons are not ground
    ROADS.append(R)
    if near:                                                # only the tiles a camera is near get the heavy parts
        G.want = [b for b in doc["boxes"] if any(b[0] - near[1] < x < b[2] + near[1] and b[1] - near[1] < y < b[3] + near[1] for x, y in near[0])]
    B = {k: C.MeshBuf() for k in COL}
    T = []                                                  # (words, position, facing, size, colour)
    cn = doc["council"]
    out = {"module": "street_detail", "tiles": doc["tiles"]}
    paint = []
    kerbs = []
    surf = []
    import street_council_lines
    import street_frontage
    known = np.concatenate([street_council_lines.kerb_points(cn.get("parking-line-locations", [])), street_frontage.kerb_points(R)])
    del BAYS[:]
    del HATCH[:]
    del HATCH_KIND[:]
    del OUTLINES[:]
    del HOUTLINE[:]
    del ARROWS[:]
    del BUMPS[:]
    del COLOURED[:]
    objs = ground_meshes(G, col, bpy, doc["roads"], paint, kerbs, surf, known, street_frontage.footpaths(), doc.get("rail"))
    import street_kerbs                                     # kerb and channel as one smooth piece, ramped down at driveways
    tiles_a = Verge(surf).tiles

    def asphalt(x, y):
        for bx0, by1, sc, a, _ in tiles_a:
            if bx0 <= x < bx0 + 1000 and by1 - 1000 < y <= by1:
                return bool(a[min(int((by1 - y) * sc), a.shape[0] - 1), min(int((x - bx0) * sc), a.shape[1] - 1)])
        return None
    out["kerbs"] = street_kerbs.build(B["concrete"], kerbs, G, asphalt) if not PHOTO_GROUND else 0   # the photo shows the real kerb
    import street_paint
    covers = {}

    def under_crown(x, y):                                  # a tree crown or a roof over this spot of road (LiDAR, 1 m)
        e, n = int((x + E0) // 1000), int((y + N0) // 1000)
        if (e, n) not in covers:
            cf = os.path.join(DIR, "cover_%d_%d.bits.gz" % (e, n))
            covers[e, n] = np.unpackbits(np.frombuffer(gzip.open(cf).read(), "u1")).reshape(1000, 1000).astype(bool) if os.path.exists(cf) else None
        cv = covers[e, n]
        i, j = min(int((n + 1) * 1000 - N0 - y), 999), min(int(x - (e * 1000 - E0)), 999)
        return (cv is not None and bool(cv[i, j])) or ((e, n) in SHADE and bool(SHADE[e, n][i, j]))

    laid = street_paint.lay(paint, doc["roads"], np.concatenate(kerbs) if kerbs else None, under_crown)            # the photo's rough marks, laid again as a line marker lays them
    for pts, wd in laid["lines"]:
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            B["paint"].beam((ax, ay, G.z(ax, ay) + 0.006), (bx, by, G.z(bx, by) + 0.006), wd, 0.004)
    for x, y, ln, wd, h in laid["bars"]:                    # stop lines and crossing bars, squared to the road
        n = max(1, int(math.ceil(ln)))
        ux, uy = math.cos(h) * ln / n, math.sin(h) * ln / n
        for i in range(n):
            ax, ay = x + ux * (i - n / 2), y + uy * (i - n / 2)
            B["paint"].beam((ax, ay, G.z(ax, ay) + 0.006), (ax + ux, ay + uy, G.z(ax + ux, ay + uy) + 0.006), wd, 0.004)
    import street_bays                                      # parking rows worked out from the lines the photo shows
    def parked(x, y):                                       # where a car can stand: sealed ground (a car park well off the road is not
        e, n = int((x + E0) // 1000), int((y + N0) // 1000)  # classed asphalt), clear of the hatching and the walkways
        if (e, n) not in SEALED:
            return bool(asphalt(x, y))
        if not SEALED[e, n][min(int((n + 1) * 1000 - N0 - y), 999), min(int(x - (e * 1000 - E0)), 999)]:
            return False
        return not any(b[0] < x < b[2] and b[1] < y < b[3] for b in hbox)

    hbox = [(min(min(q[0], q[2]) for q in sp) - 1.0, min(min(q[1], q[3]) for q in sp) - 1.0, max(max(q[0], q[2]) for q in sp) + 1.0, max(max(q[1], q[3]) for q in sp) + 1.0) for sp in HATCH]
    # Where cars drive no bay line is worked out (John, 9 Dec): road, aisle and driveway centre lines, and 7 m either way of an arrow
    lanes = [[*w["pts"][i], *w["pts"][i + 1]] for w in doc["roads"] for i in range(len(w["pts"]) - 1)]
    lanes += [[x - math.cos(h) * (ln / 2 + 7), y - math.sin(h) * (ln / 2 + 7), x + math.cos(h) * (ln / 2 + 7), y + math.sin(h) * (ln / 2 + 7)] for x, y, ln, wd, h, kind, *_ in ARROWS]
    bl = street_bays.rows(BAYS, parked, lambda x, y: R.near(x, y)[0], lanes, under_crown)   # carried on only where hidden
    for x0, y0, x1, y1 in bl:
        n = max(1, int(math.dist((x0, y0), (x1, y1))))
        for i in range(n):
            a, b = (x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n), (x0 + (x1 - x0) * (i + 1) / n, y0 + (y1 - y0) * (i + 1) / n)
            B["paint"].beam((a[0], a[1], G.z(*a) + 0.006), (b[0], b[1], G.z(*b) + 0.006), 0.12, 0.004)
    out["bay_lines"] = {"seen": len(BAYS), "laid": len(bl)}
    import street_hatch                                     # data first (John, 12 Dec): photo hatching only where the map backs it
    gate = street_hatch.Gate(doc)
    hs, dropped, kept_ol = 0, {}, []
    for hk, sp, ol in zip(HATCH_KIND + ["hatch"] * (len(HATCH) - len(HATCH_KIND)), HATCH, HOUTLINE + [None] * (len(HATCH) - len(HOUTLINE))):
        hx, hy = sum(q[0] + q[2] for q in sp) / (2 * len(sp)), sum(q[1] + q[3] for q in sp) / (2 * len(sp))
        he, hn = int((hx + E0) // 1000), int((hy + N0) // 1000)
        if (bool(SEALED[he, hn][min(int((hn + 1) * 1000 - N0 - hy), 999), min(int(hx - (he * 1000 - E0)), 999)]) if (he, hn) in SEALED else asphalt(hx, hy)) is False:
            continue                                        # on sealed ground of any colour (a car park is often not classed asphalt)
        why = gate.why(hk, sp, ol, [b for b in BAYS if abs(b[0] - hx) < 15 and abs(b[1] - hy) < 15])
        if why:
            dropped[why] = dropped.get(why, 0) + 1
            continue
        hs += 1
        if hk == "hatch" and ol:
            kept_ol.append(ol)
        for x0, y0, x1, y1, wd in (street_hatch.stripes(sp, ol) if hk == "hatch" else sp):   # even bars clipped to the island
            n = max(1, int(math.dist((x0, y0), (x1, y1))))
            for i in range(n):
                a, b = (x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n), (x0 + (x1 - x0) * (i + 1) / n, y0 + (y1 - y0) * (i + 1) / n)
                B["paint"].beam((a[0], a[1], G.z(*a) + 0.006), (b[0], b[1], G.z(*b) + 0.006), wd, 0.004)
    for ol in kept_ol:                                      # a kept island's painted edge
        for (ax, ay), (bx, by) in zip(ol, ol[1:] + ol[:1]):
            n = max(1, int(math.dist((ax, ay), (bx, by))))
            for i in range(n):
                a, b = (ax + (bx - ax) * i / n, ay + (by - ay) * i / n), (ax + (bx - ax) * (i + 1) / n, ay + (by - ay) * (i + 1) / n)
                B["paint"].beam((a[0], a[1], G.z(*a) + 0.006), (b[0], b[1], G.z(*b) + 0.006), 0.12, 0.004)
    nz = street_hatch.noses(COLOURED, kept_ol)
    for r in nz:                                            # an island's red nose
        zz = max(G.z(px_, py_) for px_, py_ in r)
        B["road_red"].prism([tuple(p) for p in r], zz + 0.001, zz + 0.005)
    out["hatch_dropped"], out["island_noses"] = dropped, len(nz)
    for x0, y0, x1, y1, wd in BUMPS:                        # a speed bump stands up off the aisle
        B["yellow_line"].beam((x0, y0, G.z(x0, y0) + 0.03), (x1, y1, G.z(x1, y1) + 0.03), max(wd, 0.35), 0.06)
    out["hatched_spots"] = hs
    import street_arrows                                    # lane and aisle arrows, as read (drawn since 12 Dec)

    def on_sealed(x, y):
        e, n = int((x + E0) // 1000), int((y + N0) // 1000)
        if (e, n) in SEALED:
            return bool(SEALED[e, n][min(int((n + 1) * 1000 - N0 - y), 999), min(int(x - (e * 1000 - E0)), 999)])
        return asphalt(x, y) is not False
    out["arrows_drawn"] = street_arrows.build(B["paint"], ARROWS, G.z, on_sealed)
    out["hatch_outlines"], out["speed_bumps"], out["arrows_seen"] = len(OUTLINES), len(BUMPS), len(ARROWS)
    out["paint"] = laid["stats"]
    out["council_lines"] = street_council_lines.build(B, cn.get("parking-line-locations", []), np.concatenate(kerbs) if kerbs else None, laid, R, G, surf, doc["roads"])
    out["paint_marks"] = len(paint)
    global VERGE
    VERGE = Verge(surf, doc["roads"])
    street_poles_verge = VERGE.off
    out["signal_posts"] = signals(B, doc["points"], G, arms_of(doc["roads"]))
    out["stop_give_way_signs"] = control_signs(B, T, doc["points"], G)
    out["street_name_posts"] = name_blades(B, T, doc["junctions"], G)
    out["bus_stops"] = bus_stops(B, T, cn.get("brisbane-bus-stops", []), R, G)
    out["gully_inlets"] = gullies(B, cn.get("stormwater-gully-existing", []), R, G)
    out["parking_signs"] = parking_signs(B, T, cn.get("parking-sign-locations", []), R, G)
    import street_poles
    import street_hero
    mly = street_poles.load(DIR)
    poles = []
    if mly:                                                 # power poles and wires where Mapillary's photos saw them
        hero_poles = [tuple(p["at"]) for b in street_hero.specs() for p in b.get("poles", [])]
        out["power_poles"], poles = street_poles.build(B, mly, R, G, hero_poles, [(p["x"], p["y"]) for p in doc["points"] if p["k"] == "lamp"], verge=street_poles_verge)
    out["furniture"] = furniture(B, doc["points"], R, G, poles)
    skip = set(os.environ.get("STREET_SKIP", "").split(","))   # e.g. "auto,railway": a city film's lighter street layer (memory)
    out["railway"] = railway(B, doc, G) if "railway" not in skip else "skipped"
    import street_trees
    import street_hero
    import street_frontage
    import street_houses
    import street_towers
    roofs = [r for b in street_hero.specs() for r in street_hero.rects(b)] + street_frontage.roofs() + street_houses.boxes() + NO_TREES   # no LiDAR "tree" grows through a modelled roof
    trees = [t for t in doc.get("trees", []) if G.has(t[0], t[1]) and not any(r[0] - 1 < t[0] < r[2] + 1 and r[1] - 1 < t[1] < r[3] + 1 for r in roofs)]
    trees = [t for t in trees if not street_towers.covers(t[0], t[1]) and not street_park.covers(t[0], t[1])]
    trees = [off_road(t, R) for t in trees]
    out["trees"] = street_trees.build(street_frontage.tree_kinds(trees), G, col, bpy, R, AERIAL)
    import street_fronts
    rebuilt = {b["osm"] for b in street_hero.specs()} | {o for b in street_frontage.specs() for o in b.get("clear_osm", [])} | street_houses.osms() | street_towers.osms() | street_park.osms()
    fronts = street_fronts.build(T, G, R, col, skip=rebuilt)
    objs += fronts.pop("objects", [])
    out["fronts"] = fronts
    hero = street_hero.build(T, G, col)                     # buildings modelled piece by piece
    import street_auto
    known = rebuilt | {e.get("osm") for e in json.load(open(os.path.join(L.REPO, "tools", "city", "facades_seen.json")))["buildings"]}
    auto = street_auto.build(G, R, col, known, T) if "auto" not in skip else {"skipped": True}   # every other house: a usual front, built by rule
    objs += auto.pop("objects", [])
    out["auto_fronts"] = auto
    objs += hero.pop("objects", [])
    out["hero"] = hero
    front = street_frontage.build(T, G, col)               # whole blocks rebuilt from street photos
    objs += front.pop("objects", [])
    out["frontage"] = front
    houses = street_houses.build(G, R, col, T)               # single houses rebuilt from a short note each
    objs += houses.pop("objects", [])
    out["houses"] = houses
    towers = street_towers.build(G, col)                   # apartment towers rebuilt from drone photos
    objs += towers.pop("objects", [])
    out["towers"] = towers
    park = street_park.build(T, G, col)                    # park lights, steps, jetties, boats, sculptures
    objs += park.pop("objects", [])
    out["park"] = park
    if PHOTO_GROUND and os.environ.get("STREET_PHOTO_PAINT") != "1":     # the photo's own paint only
        for k in ("paint", "yellow_line", "road_red"):
            B[k] = C.MeshBuf()
    for k, buf in B.items():
        ob = buf.object("street_" + k, col, "road")
        if ob:
            ob.data.materials[0] = C.material_rgb("street_" + k, COL[k], shader="glass" if k == "glass" else "render")
            objs.append(ob.name)
    if os.environ.get("STREET_NO_TEXT") == "1":        # dense city views run out of memory on thousands of sign texts
        T = []
    if near:                                            # sign words only near a camera: a set holds thousands, each its own object
        T = [t for t in T if any(math.hypot(t[1][0] - x, t[1][1] - y) < max(near[1], 150.0) for x, y in near[0])]
    for i, (words, loc, a, size, rgb) in enumerate(T):
        C.text_obj(col, "street_text.%04d" % i, words, loc, face(a), size, rgb)
    out["sign_texts"] = len(T)
    out["objects"] = objs
    return out


def off_roads(bpy, G, roads, keys):
    """Low pieces of a traced building that lie on a carriageway are taken out. The LiDAR trace reads a street tree's
    crown, a bus or an awning as a low wing of the building next to it, and from the air that wing lay across the
    road ("other buildings are spilling out onto the road": John, 8 Dec). A piece counts when its top is under 7.5 m
    above the ground and any corner of it is inside the lanes; whole towers are left alone."""
    import bmesh
    from PIL import Image, ImageDraw
    H, W = G.Z.shape
    im = Image.new("L", (W * 2, H * 2), 0)
    dr = ImageDraw.Draw(im)
    for w in roads:
        if w["cls"] in ("service", "footway", "path", "cycleway", "pedestrian", "steps", "track") or w.get("bridge"):
            continue
        dr.line([((x - G.x0) * 2, (G.y1 - y) * 2) for x, y in w["pts"]], fill=255, width=max(int((w["width"] - 1.5) * 2), 2))
    lanes = np.asarray(im) > 0
    cut = 0
    for ob in bpy.data.objects:
        name, _, tile = ob.name.partition("@")
        if ob.type != "MESH" or ob.hide_render or not name.startswith("bldg_") or tile.split(".")[0] not in keys:
            continue
        me = ob.data
        co = np.empty(len(me.vertices) * 3, "f4")
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        mw = np.array(ob.matrix_world)
        wc = co @ mw[:3, :3].T + mw[:3, 3]
        j, i = ((wc[:, 0] - G.x0) * 2).astype(int), ((G.y1 - wc[:, 1]) * 2).astype(int)
        ok = (j >= 0) & (j < W * 2) & (i >= 0) & (i < H * 2)
        on = np.zeros(len(wc), bool)
        on[ok] = lanes[i[ok], j[ok]]
        if not on.any():
            continue
        gz = G.fill[np.clip(i // 2, 0, H - 1), np.clip(j // 2, 0, W - 1)]
        if me.users > 1:
            ob.data = me = me.copy()
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        seen, gone = set(), []
        for v0 in np.nonzero(on)[0]:
            if int(v0) in seen:
                continue
            todo, part = [bm.verts[int(v0)]], []
            seen.add(int(v0))
            while todo:
                v = todo.pop()
                part.append(v.index)
                for e in v.link_edges:
                    o = e.other_vert(v)
                    if o.index not in seen:
                        seen.add(o.index)
                        todo.append(o)
            part = np.array(part)
            if float((wc[part, 2] - gz[part]).max()) < 7.5:
                gone += [bm.verts[int(k)] for k in part]
        if gone:
            cut += len(gone)
            bmesh.ops.delete(bm, geom=gone, context="VERTS")
            bm.to_mesh(me)
        bm.free()
    return cut


def far_trees(bpy, cams, reach):
    """The loaded tiles past the street layer have every tree as one smooth ball. Within reach of a camera they get the
    painted species too (John, 24 Dec), each on its own LiDAR spot, and the tile's balls are hidden."""
    import street_frontage
    import street_park
    import street_towers
    import street_trees
    balls = {}
    for ob in bpy.data.objects:
        name, _, tile = ob.name.partition("@")
        if name.startswith("wide_tree_") and not ob.hide_render:
            balls.setdefault(tile.split(".")[0], []).append(ob)
    count, docs = {}, {}
    col = C.collection("street_detail")
    for k in sorted(balls):
        e, n = (int(v) for v in k.split("_"))
        x0, y0 = e * 1000 - L.ORIGIN_MGA56[0], n * 1000 - L.ORIGIN_MGA56[1]
        if not any(x0 - reach < x < x0 + 1000 + reach and y0 - reach < y < y0 + 1000 + reach for x, y in cams):
            continue
        d = os.path.join(SETS, "%d_%d" % (e // 2 * 2, n // 2 * 2))
        if d not in docs:
            f = os.path.join(d, "features.json.gz")
            docs[d] = json.load(L.ropen(f)).get("trees", []) if os.path.exists(f) else []
        mine = [t for t in docs[d] if x0 <= t[0] < x0 + 1000 and y0 <= t[1] < y0 + 1000 and not street_towers.covers(t[0], t[1]) and not street_park.covers(t[0], t[1])]
        if not mine:
            continue
        for ob in balls[k]:
            ob.hide_render = ob.hide_viewport = True
        for s, c in street_trees.build(street_frontage.tree_kinds(mine), None, col, bpy, None, AERIAL, far=True).items():
            count[s] = count.get(s, 0) + c
    return count


def after_load(argv, points=None):
    """On top of saved tiles: for every set of street tiles within reach of a camera, hide the coarse ground, road
    ribbons and paths of its tiles, cut out the buildings modelled by hand, then build the set."""
    import bpy
    import street_hero
    reach = float(next((a[7:] for a in argv if a.startswith("street=")), 300.0))
    if points is not None:                                  # a film: the points its frames fly over and look at (render_film extra=)
        cams = [tuple(p[:2]) for p in points]
    else:
        cams = [p["pos"] for p in json.load(open(argv[0]))] if argv and os.path.isfile(argv[0]) else []
        only = next((a[5:].split(",") for a in argv if a.startswith("only=")), None)
        if only:
            cams = [p["pos"] for p in json.load(open(argv[0])) if p["id"] in only]
    out = {"module": "street_detail", "sets": [], "hidden_coarse_objects": 0, "hero_faces_cleared": 0}
    for d in sets():
        doc = json.load(L.ropen(os.path.join(d, "features.json.gz")))
        if cams and not any(b[0] - reach < x < b[2] + reach and b[1] - reach < y < b[3] + reach for b in doc["boxes"] for x, y in cams):
            continue
        # (only the tiles that get a ground of their own lose the coarse one: with the whole set hidden, the tiles a
        # camera is not near had no ground at all and the river sheet showed through, so from high up half the golf
        # course east of Riverlight and the streets behind it looked flooded: John, 8 Dec)
        keys = set(k for k, b in zip(doc["tiles"], doc["boxes"])
                   if not cams or any(b[0] - reach < x < b[2] + reach and b[1] - reach < y < b[3] + reach for x, y in cams))
        for ob in bpy.data.objects:
            name, _, tile = ob.name.partition("@")
            if tile.split(".")[0] in keys and name.startswith(HIDE):
                ob.hide_render = ob.hide_viewport = True
                out["hidden_coarse_objects"] += 1
        global DIR
        DIR = d
        out["hero_faces_cleared"] += street_hero.clear(bpy, Ground(doc))
        import street_frontage
        G = Ground(doc)
        G.want = [b for k, b in zip(doc["tiles"], doc["boxes"]) if k in keys]
        out["hero_faces_cleared"] += street_frontage.clear(bpy, G)
        out["low_pieces_off_roads"] = out.get("low_pieces_off_roads", 0) + off_roads(bpy, Ground(doc), doc["roads"], keys)
        one = build(d=d, near=(cams, reach) if cams else None)
        one.pop("objects", None)
        out["sets"].append(one)
    if cams and out["sets"]:                                # the noted towers past the street layer, whose old boxes are cut out too
        import street_towers
        out["towers_past_the_streets"] = street_towers.build(None, C.collection("street_detail"))["towers"]
    if cams and FAR_TREES > 0:
        out["far_trees"] = far_trees(bpy, cams, FAR_TREES)
        import street_centre_trees
        out["centre_trees"] = street_centre_trees.build(bpy, cams, C.collection("street_detail"), AERIAL)
    bpy.context.scene.cycles.transparent_max_bounces = max(bpy.context.scene.cycles.transparent_max_bounces, 16)   # leaves are cut-outs
    return out
