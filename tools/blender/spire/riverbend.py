"""The West End / Hill End river bend, from the Tannery drone photo critics (30 Nov 2026, round 1).

Three critics compared the model with the developer's drone photo from the same camera
(tools/city/showcase/tannery_drone.json). All three found the river edge round the bend stepped like a staircase
(the 2 m water raster meeting the 8 m ground) with a wide pale apron of sunk ground, where the photo shows a
smooth river wall (Orleigh Park) and a smooth vegetated bank (Hill End, Toowong). This module lays a wall
along the traced bank (river_outline.json, smoothed) from below the water up to the bank top, and a strip
of bank vegetation behind it that covers the sunk apron.

Only inside BEND_BOX: the CBD reaches have city_detail.seawall already.

Round 2 (same critics): the strip read as a wide flat lime promenade round the whole bend, the wall face was
too low and pale, and the strip folded into black notches at the tip. Now only the Orleigh Park curve
(ORLEIGH) gets the vertical wall (dark, the photo's colour, top at least 3 m AHD) with a narrow grass verge;
every other bank is a dark sloping rock and mud revetment from the water up to the ground, with no strip.
Normals and the wall top are smoothed along the bank so the offsets no longer fold.
"""
import json
import math
import os

import numpy as np

import layout as L
import common as C

BEND_BOX = (-4400.0, -3500.0, -1750.0, -1450.0)   # the bend: Hill End, West End, Toowong, Dutton Park banks
ORLEIGH = (-3440.0, -3040.0, -3150.0, -2680.0)   # the Orleigh Park river wall round the Hill End tip
WALL_RGB = (0.080, 0.085, 0.060)                  # measured: the photo's wall face (dark, wet stone)
BANK_RGB = (0.12, 0.17, 0.05)                     # the verge on the wall top
ROCK_RGB = (0.075, 0.070, 0.050)                  # rock and mud revetment on the natural banks
STRIP = 3.5                                       # m of verge behind the park wall (the path sits behind it)
SLOPE = 7.0                                       # m from the water's edge to the top of the revetment


def chaikin(pts, k=2):
    for _ in range(k):
        q = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            q += [(0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]), (0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1])]
        pts = q
    return pts


def build():
    import far_roads as FR
    import cbd_ext as CE
    if L.GAME_EXPORT or getattr(L, "ACTIVE_STAGE", None) or FR.GROUND is None:
        return {"module": "riverbend", "objects": [], "note": "skipped (game export, stage build or no far ground)"}
    fp = os.path.join(L.REF, "river", "river_outline.json")
    if not os.path.exists(fp):
        return {"module": "riverbend", "objects": [], "note": "no river outline"}
    m, water, _ = CE.river_data()
    x0, y0, x1, y1 = m["box_local"]
    st = m["step_m"]

    def wet(x, y):
        c, r = int((x - x0) / st), int((y1 - y) / st)
        return 0 <= r < water.shape[0] and 0 <= c < water.shape[1] and water[r, c] > 0

    G = FR.GROUND
    lvl = L.RIVER_LEVEL_AHD
    verts, wall, strip, rock = [], [], [], []
    bx0, by0, bx1, by1 = BEND_BOX
    for loop in json.load(open(fp))["loops"]:
        if len(loop) < 8:
            continue
        pts = chaikin([tuple(p) for p in loop])
        n = len(pts)
        inside = [bx0 < p[0] < bx1 and by0 < p[1] < by1 for p in pts]
        if not any(inside):
            continue
        # landward side: the normal whose end is dry (decided once per loop by majority)
        votes = 0
        for i in range(0, n, max(1, n // 200)):
            a, b = pts[i], pts[(i + 1) % n]
            dx, dy = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dx, dy) or 1.0
            nx, ny = -dy / ln, dx / ln
            votes += (not wet(a[0] + nx * 6, a[1] + ny * 6)) - (not wet(a[0] - nx * 6, a[1] - ny * 6))
        sgn = 1.0 if votes >= 0 else -1.0
        nrm = []
        for i in range(n):
            a, b = pts[i - 4], pts[(i + 4) % n]                            # wide stencil: no jitter, no folds
            dx, dy = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dx, dy) or 1.0
            nrm.append((-dy / ln * sgn, dx / ln * sgn))
        P = np.array(pts)
        N = np.array(nrm)
        park = np.array([ORLEIGH[0] < p[0] < ORLEIGH[2] and ORLEIGH[1] < p[1] < ORLEIGH[3] for p in pts])
        inner = P + N * np.where(park, STRIP, SLOPE)[:, None]
        far = P + N * (STRIP + 4.0)
        gtop = np.asarray(G.z(far[:, 0], far[:, 1]), "f8")
        ker = np.ones(13) / 13.0                                              # smooth the wall top along the bank
        gtop = np.convolve(np.concatenate([gtop[-6:], gtop, gtop[:6]]), ker, "valid")
        top = np.clip(gtop - 0.2, lvl + 2.7, lvl + 6.0)                       # the park wall: at least 3 m AHD
        gr = np.asarray(G.z(inner[:, 0], inner[:, 1]), "f8")
        gin = np.where(park, np.maximum(gr + 0.08, top), np.maximum(gr + 0.05, lvl + 0.8))
        for i in range(n):
            j = (i + 1) % n
            if not (inside[i] and inside[j]):
                continue
            k = len(verts)
            if park[i] and park[j]:
                verts += [(P[i, 0], P[i, 1], lvl - 1.0), (P[j, 0], P[j, 1], lvl - 1.0), (P[j, 0], P[j, 1], top[j]), (P[i, 0], P[i, 1], top[i]),
                          (inner[j, 0], inner[j, 1], gin[j]), (inner[i, 0], inner[i, 1], gin[i])]
                wall.append((k, k + 1, k + 2, k + 3))
                strip.append((k + 3, k + 2, k + 4, k + 5))
            else:                                                             # natural bank: one sloping face
                verts += [(P[i, 0], P[i, 1], lvl - 1.0), (P[j, 0], P[j, 1], lvl - 1.0), (inner[j, 0], inner[j, 1], gin[j]), (inner[i, 0], inner[i, 1], gin[i])]
                rock.append((k, k + 1, k + 2, k + 3))
    col = C.collection("riverbend")
    objs = []
    for name, faces, rgb in (("riverbend_wall", wall, WALL_RGB), ("riverbend_bank", strip, BANK_RGB), ("riverbend_rock", rock, ROCK_RGB)):
        if not faces:
            continue
        ob = C.mesh_fast(name, verts, faces, col, "roof")
        ob.data.materials[0] = C.material_rgb(name, rgb)
        objs.append(ob.name)
    return {"module": "riverbend", "objects": objs, "parts": {"wall faces": len(wall), "revetment faces": len(rock)},
            "source": "river_outline.json (aerials + 2019 LiDAR), smoothed; colours as city_detail.seawall",
            "note": "Wall height follows the bank behind it; real wall heights not surveyed."}
