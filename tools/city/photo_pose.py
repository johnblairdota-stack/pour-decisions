"""Where a street photo was really taken from: fit the camera to landmarks.

A photo's GPS is a few metres off and its compass can be 30 degrees off, so a render "from the photo's spot" does not
line up with the photo. Here the spot, direction, height and lens are fitted instead, from a handful of landmarks whose
place is known from the 12.5 cm aerial (road marks, kerb corners, pole feet, building corners) and whose position in the
photo is read off as fractions of the frame (0,0 top left).

    python3 tools/city/photo_pose.py <points.json> [ground_8m.npy x0 y1 step]
    python3 tools/city/photo_pose.py overlay <view.json or points.json> <photo.jpg> <out.jpg> [ground_8m.npy x0 y1 step]
    python3 tools/city/photo_pose.py undistort <photo.jpg> <out.jpg> f k1 k2

'overlay' draws the hand-noted blocks of street_frontage.json (plan outlines at ground and roof, sign pylons, kerbs,
poles) over the photo as the view's camera would see them: a two-second check of a camera before a three-minute render.

points.json: {"id", "size": [w, h], "start": [x, y, heading deg (0 = east, 90 = north)],
              "points": [{"name", "at": [x, y] or [x, y, height above ground], "uv": [u, v], "w": weight}]}
              optional "lens": [f, k1, k2] = Mapillary's camera_parameters (mapillary_photos.py keeps them in photos.json)
Prints a view for tools/city/street_frontage_views.json ("pos", "z" or "eye", "target", "at", "f35") and each
landmark's miss in per cent of the frame width. No roll is fitted: dashcams sit level.

Wide lenses (the 2021 GoPro survey: f35 about 17, strong barrel) bend straight lines, so a pinhole fit to points read
off the raw photo puts the camera metres out. With "lens" the points are first moved to where a pinhole camera of the
same focal length would see them, the focal length is held at the lens's own, and 'overlay' (and 'undistort', for
the comparison sheet) straighten the photo the same way. Renders are pinhole, so compare them with the straightened
photo. The camera is also kept out of the noted buildings (a fit inside a wall renders the wall's back)."""
import json
import math
import sys

import numpy as np
from scipy.optimize import least_squares


def project(c, pts, size):
    x, y, z, yaw, pitch, f = c
    w, h = size
    diag = math.hypot(w, h)
    sw, sh = 43.27 * w / diag, 43.27 * h / diag
    fw = np.array([math.cos(pitch) * math.cos(yaw), math.cos(pitch) * math.sin(yaw), math.sin(pitch)])
    rt = np.array([math.sin(yaw), -math.cos(yaw), 0.0])
    up = np.cross(rt, fw)
    d = pts - np.array([x, y, z])
    depth = np.maximum(d @ fw, 0.05)
    return np.stack([0.5 + f * (d @ rt) / depth / sw, 0.5 - f * (d @ up) / depth / sh], axis=1)


def lens_f35(lens, size):
    """Mapillary's focal length (a fraction of the longer side) as a 35 mm equivalent over the diagonal."""
    w, h = size
    return lens[0] * max(w, h) * 43.27 / math.hypot(w, h)


def straighten_uv(uv, lens, size):
    """Points read off a photo with barrel distortion -> where the same camera without it sees them (OpenSfM model:
    centred pixel / longer side = f * (1 + k1 r^2 + k2 r^4) * pinhole)."""
    f, k1, k2 = lens
    w, h = size
    m = max(w, h)
    uv = np.asarray(uv, float)
    d = np.stack([(uv[:, 0] - 0.5) * w / m / f, (uv[:, 1] - 0.5) * h / m / f], axis=1)
    p = d.copy()
    for _ in range(30):
        r2 = (p ** 2).sum(1, keepdims=True)
        p = d / (1 + k1 * r2 + k2 * r2 * r2)
    return np.stack([0.5 + p[:, 0] * f * m / w, 0.5 + p[:, 1] * f * m / h], axis=1)


def straighten(photo, lens, out=None):
    """The photo as a pinhole camera of the same focal length would take it (same size, edges cropped)."""
    from PIL import Image
    from scipy.ndimage import map_coordinates
    im = np.asarray(Image.open(photo).convert("RGB"))
    h, w = im.shape[:2]
    f, k1, k2 = lens
    m = max(w, h)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    px, py = (xx + 0.5 - w / 2) / m / f, (yy + 0.5 - h / 2) / m / f
    r2 = px * px + py * py
    g = 1 + k1 * r2 + k2 * r2 * r2
    sx, sy = px * g * f * m + w / 2 - 0.5, py * g * f * m + h / 2 - 0.5
    res = np.stack([map_coordinates(im[:, :, c], [sy, sx], order=1, mode="constant") for c in range(3)], axis=2)
    img = Image.fromarray(res.astype(np.uint8))
    if out:
        img.save(out, quality=90)
    return img


def plans():
    import os
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import frontage_doc
    return [np.array(b["plan"], float)[:, :2] for b in frontage_doc.load().get("buildings", []) if len(b.get("plan", [])) >= 3]


def inside_depth(x, y, polys):
    """How far (m) a spot lies inside the nearest noted building, 0 outside."""
    best = 0.0
    for P in polys:
        if not (P[:, 0].min() <= x <= P[:, 0].max() and P[:, 1].min() <= y <= P[:, 1].max()):
            continue
        a, b = P, np.roll(P, -1, axis=0)
        cross = ((a[:, 1] > y) != (b[:, 1] > y)) & (x < (b[:, 0] - a[:, 0]) * (y - a[:, 1]) / (b[:, 1] - a[:, 1] + 1e-12) + a[:, 0])
        if cross.sum() % 2:
            e = b - a
            t = np.clip(((x - a[:, 0]) * e[:, 0] + (y - a[:, 1]) * e[:, 1]) / ((e ** 2).sum(1) + 1e-12), 0, 1)
            best = max(best, float(np.hypot(a[:, 0] + t * e[:, 0] - x, a[:, 1] + t * e[:, 1] - y).min()))
    return best


def solve(doc, ground):
    size = doc["size"]
    P = doc["points"]
    lens = doc.get("lens")
    polys = [q for q in plans() if np.hypot(*(q.mean(0) - doc["start"][:2])) < 120]
    pts = np.array([[p["at"][0], p["at"][1], ground(p["at"][0], p["at"][1]) + (p["at"][2] if len(p["at"]) > 2 else 0.0)] for p in P])
    uv = np.array([p["uv"] for p in P])
    fl = lens_f35(lens, size) if lens else None
    if lens:
        uv = straighten_uv(uv, lens, size)
    wt = np.array([p.get("w", 1.0) for p in P])[:, None]
    sx, sy, hd = doc["start"]
    g0 = ground(sx, sy)
    best = None
    for dh in (0, -25, 25, -50, 50):
        for f0 in ((fl,) if lens else (22.0, 26.0, 30.0)):
            c0 = [sx, sy, g0 + 1.3, math.radians(hd + dh), -0.02, f0]

            def res(c):
                r = ((project(c, pts, size) - uv) * wt).ravel()
                lens_r = (c[5] - fl) * 0.3 if lens else (c[5] - 26.0) * 0.01        # known lens: held; else a phone's
                return np.concatenate([r, [(c[2] - ground(c[0], c[1]) - 1.3) * 0.05, lens_r,
                                           inside_depth(c[0], c[1], polys) * 0.2]])  # soft: dashcam height; never in a wall
            s = least_squares(res, c0, bounds=([sx - 25, sy - 25, g0 - 1, -10, -0.5, 9], [sx + 25, sy + 25, g0 + 5, 10, 0.5, 45]))
            if best is None or s.cost < best.cost:
                best = s
    c = best.x
    miss = (project(c, pts, size) - uv) * 100                         # (straightened frame when a lens is given)
    look = np.array([math.cos(c[4]) * math.cos(c[3]), math.cos(c[4]) * math.sin(c[3]), math.sin(c[4])])
    tgt = c[:3] + look * 40
    view = {"id": doc["id"], "pos": [round(c[0], 2), round(c[1], 2)], "z": round(c[2], 2), "f35": round(c[5], 1), "size": size,
            "target": [round(v, 2) for v in tgt], "at": [0.5, 0.5], "fit": {"eye_m": round(c[2] - ground(c[0], c[1]), 2),
            "heading_deg": round(math.degrees(c[3]) % 360, 1), "worst_miss_pct": round(float(np.abs(miss).max()), 2),
            "inside_m": round(inside_depth(c[0], c[1], polys), 2)}}
    if lens:
        view["lens"] = list(lens)
    return view, [(p["name"], round(float(m[0]), 2), round(float(m[1]), 2)) for p, m in zip(P, miss)]


def camera(view, ground):
    """The six numbers project() wants, from a view as render_pairs reads it."""
    x, y = view["pos"]
    z = view["z"] if "z" in view else ground(x, y) + view.get("eye", 1.7)
    w, h = view["size"]
    diag = math.hypot(w, h)
    sw, sh = 43.27 * w / diag, 43.27 * h / diag
    t = view["target"]
    dx, dy, dz = t[0] - x, t[1] - y, t[2] - z
    at = view.get("at", [0.5, 0.5])
    yaw = math.atan2(dy, dx) + math.atan((at[0] - 0.5) * sw / view["f35"])
    pitch = math.atan2(dz, math.hypot(dx, dy)) - math.atan((0.5 - at[1]) * sh / view["f35"])
    return [x, y, z, yaw, pitch, view["f35"]]


def overlay(view, photo, out, ground):
    from PIL import Image, ImageDraw
    import os
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import frontage_doc
    spec = frontage_doc.load()
    c = camera(view, ground)
    im = straighten(photo, view["lens"]) if view.get("lens") else Image.open(photo).convert("RGB")
    W, H = im.size
    dr = ImageDraw.Draw(im)
    fw = np.array([math.cos(c[4]) * math.cos(c[3]), math.cos(c[4]) * math.sin(c[3]), math.sin(c[4])])

    def seg(a, b, col, wd=2):
        a, b = np.array(a, float), np.array(b, float)
        da, db = (a - c[:3]) @ fw, (b - c[:3]) @ fw
        if da < 0.5 and db < 0.5:
            return
        if da < 0.5:
            a = b + (a - b) * (db - 0.5) / (db - da)
        if db < 0.5:
            b = a + (b - a) * (da - 0.5) / (da - db)
        p = project(c, np.array([a, b]), view["size"])
        if np.abs(p).max() < 6:
            dr.line([(p[0][0] * W, p[0][1] * H), (p[1][0] * W, p[1][1] * H)], fill=col, width=wd)

    c = np.array(c)
    for b in spec.get("buildings", []):
        pl = b["plan"]
        if min(math.hypot(p[0] - c[0], p[1] - c[1]) for p in pl) > 150:
            continue
        z0 = max(ground(p[0], p[1]) for p in pl)
        lv = [0.0]
        for s in b.get("storeys", [3.0]):
            lv.append(lv[-1] + s)
        lv[-1] += b.get("parapet", 0.0)
        for i, p in enumerate(pl):
            q = pl[(i + 1) % len(pl)]
            for k, l in enumerate(lv):
                seg([p[0], p[1], z0 + l], [q[0], q[1], z0 + l], (255, 255, 0) if k in (0, len(lv) - 1) else (255, 170, 0), 3 if k in (0, len(lv) - 1) else 1)
            seg([p[0], p[1], z0], [p[0], p[1], z0 + lv[-1]], (255, 255, 0), 3)
    for p in spec.get("pylons", []):
        x, y = p["at"]
        a = math.radians(p.get("face", 0.0))
        ux, uy, hw, z0 = -math.sin(a) * p.get("w", 2.0) / 2, math.cos(a) * p.get("w", 2.0) / 2, p.get("h", 7.0), ground(x, y)
        r = [[x - ux, y - uy, z0], [x + ux, y + uy, z0], [x + ux, y + uy, z0 + hw], [x - ux, y - uy, z0 + hw]]
        for i in range(4):
            seg(r[i], r[(i + 1) % 4], (255, 0, 255), 3)
    for f in spec.get("footpaths", []):
        for ring in ([f["kerb"]] if f.get("kerb") else []) + [r for r in f.get("polys", [])] + ([f["poly"]] if f.get("poly") else []):
            for i in range(len(ring) - 1):
                seg([*ring[i][:2], ground(*ring[i][:2])], [*ring[i + 1][:2], ground(*ring[i + 1][:2])], (0, 255, 255), 2)
    for p in spec.get("poles", []):
        x, y = p["at"][:2]
        seg([x, y, ground(x, y)], [x, y, ground(x, y) + p.get("h", 9.5)], (0, 255, 0), 3)
    for p in view.get("points", []):                                   # a points file: its landmarks as crosses, marks as rings
        q = project(c, np.array([[p["at"][0], p["at"][1], ground(p["at"][0], p["at"][1]) + (p["at"][2] if len(p["at"]) > 2 else 0.0)]]), view["size"])[0]
        if view.get("lens"):
            p = {**p, "uv": straighten_uv([p["uv"]], view["lens"], view["size"])[0]}
        dr.line([(q[0] * W - 12, q[1] * H), (q[0] * W + 12, q[1] * H)], fill=(255, 0, 0), width=3)
        dr.line([(q[0] * W, q[1] * H - 12), (q[0] * W, q[1] * H + 12)], fill=(255, 0, 0), width=3)
        dr.ellipse([p["uv"][0] * W - 9, p["uv"][1] * H - 9, p["uv"][0] * W + 9, p["uv"][1] * H + 9], outline=(255, 0, 0), width=2)
    im.save(out, quality=88)


def main():
    mode = None
    if sys.argv[1] == "undistort":
        straighten(sys.argv[2], [float(v) for v in sys.argv[4:7]], sys.argv[3])
        return
    if sys.argv[1] == "overlay":
        mode, photo, out = sys.argv[1], sys.argv[3], sys.argv[4]
        sys.argv[1:] = [sys.argv[2]] + sys.argv[5:]
    doc = json.load(open(sys.argv[1]))
    if len(sys.argv) > 2:
        g = np.load(sys.argv[2])
        x0, y1, step = [float(v) for v in sys.argv[3:6]]

        def ground(x, y):
            fx = min(max((x - x0) / step, 0.0), g.shape[1] - 1.001)   # off the grid: its edge (far notes only)
            fy = min(max((y1 - y) / step, 0.0), g.shape[0] - 1.001)
            i, j = int(fy), int(fx)
            a, b = fy - i, fx - j
            return float(g[i, j] * (1 - a) * (1 - b) + g[i, j + 1] * (1 - a) * b + g[i + 1, j] * a * (1 - b) + g[i + 1, j + 1] * a * b)
    else:
        def ground(x, y):
            return 0.0
    if mode and "target" in doc:
        return overlay(doc, photo, out, ground)
    view, miss = solve(doc, ground)
    if mode:
        overlay({**view, "points": doc["points"]}, photo, out, ground)
    print(json.dumps(view))
    for m in miss:
        print("  %-28s miss %+.2f %+.2f %% of frame" % m)


if __name__ == "__main__":
    main()
