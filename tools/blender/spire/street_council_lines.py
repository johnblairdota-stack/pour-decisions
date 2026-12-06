"""The council's surveyed parking lines, laid on the road beside the paint read from the photo.

Brisbane City Council's open data (parking-line-locations, CC BY 4.0) lists the lines its parking officers care
about: yellow no stopping lines, bus zone, loading zone and taxi rank lines, white edge lines beside parked cars
and the corner marks of parking bays. It has no lane lines, centre lines, stop bars or crossings: those come from
the sharp aerial photo (street_paint). The two fit together, because a 10 cm yellow line cannot be seen in a
12.5 cm photo at all, while the photo shows every white lane line the council list leaves out.

The survey is good to about a metre, which is not good enough to draw from: a yellow line a metre off sits on the
footpath. So each is put where a line marker puts it:
  - yellow lines are laid in road coordinates, as street_paint lays the white ones: 0.3 m out from the kerb that
    was laid from the photo, at the steady distance from the centre line that the kerb keeps over each 24 m, so
    the line is straight where the photo's kerb wobbles; a line with kerb along under a quarter of it keeps the
    surveyed distance instead;
  - a white edge line the photo also found is left to the photo, which places it better; where the photo missed
    it (shade, parked cars) the surveyed line is drawn;
  - the same yellow lines are handed to street_ground first (kerb_points), which lays the kerb 0.3 m outside them
    wherever the photo has no edge of its own (under trees), so line, kerb and asphalt agree;
  - white edge lines and bay marks are only drawn where the photo shows road;
  - parking bay corner marks become a T every 6 m along the surveyed run, unless the photo already has paint there.
"""
import math

import numpy as np

YELLOW_OUT = 0.3            # a no stopping line's distance from the kerb face
BAY = 6.0                   # a parallel parking bay


def _dense(pts, step=1.0):
    out = []
    for a, b in zip(pts, pts[1:]):
        ln = math.dist(a, b)
        n = max(1, int(round(ln / step)))
        out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
    out.append(tuple(pts[-1]))
    return out


def kerb_points(rows):
    """A point every metre along the surveyed yellow lines: the kerb is 0.3 m beyond (street_ground.prepare 'known')."""
    pts = [p for r in rows if r.get("markingcolour") == "Yellow" and "No Edge" not in (r.get("pavementmarkingsubtype") or "") for p in _dense(r["pts"])]
    return np.asarray(pts, "f8").reshape(-1, 2)


def build(B, rows, kerbs, laid, R, G, surf=(), roads=()):
    """B: mesh buffers ('yellow_line', 'paint'); rows: the council lines; kerbs: [[x, y, heading]] laid from the
    photo; laid: street_paint.lay's result. Returns counts and how the survey compares with the photo."""
    from scipy.spatial import cKDTree
    kd = cKDTree(np.asarray(kerbs)[:, :2]) if kerbs is not None and len(kerbs) else None
    lp = [p for pts, _ in laid["lines"] for p in pts]
    ld = cKDTree(np.asarray(lp)[:, :2]) if lp else None
    st = {"yellow_m": 0.0, "yellow_on_kerb_m": 0.0, "white_edge_m": 0.0, "white_edge_photo_has_m": 0.0, "white_edge_drawn_m": 0.0, "bay_marks": 0, "bay_marks_photo_has": 0}
    moved, gaps = [], []
    import street_paint
    F = street_paint.Frame(street_paint.chains(roads))
    tiles = []
    for bx0, by1, path in surf:                             # the asphalt of each tile, as read from the photo
        from PIL import Image
        Image.MAX_IMAGE_PIXELS = None
        a = np.asarray(Image.open(path))[..., 0]
        tiles.append((bx0, by1, a.shape[0] / 1000.0, a))

    def road(x, y):
        for bx0, by1, sc, a in tiles:
            if bx0 <= x < bx0 + 1000 and by1 - 1000 < y <= by1:
                return a[min(int((by1 - y) * sc), a.shape[0] - 1), min(int((x - bx0) * sc), a.shape[1] - 1)] > 140
        return not tiles

    def a_ok(ax, ay, bx, by):
        return math.dist((ax, ay), (bx, by)) < 3.0

    def run(buf, pts, wd):
        pts = [p for p in pts if p is not None]
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            if a_ok(ax, ay, bx, by):
                buf.beam((ax, ay, G.z(ax, ay) + 0.007), (bx, by, G.z(bx, by) + 0.007), wd, 0.004)

    for r in rows:
        if not all(G.has(x, y) for x, y in r["pts"][:1]):
            continue
        kind, pts = r.get("pavementmarkingsubtype") or "", _dense(r["pts"])
        if len(pts) < 2:
            continue
        if r.get("markingcolour") == "Yellow":
            h = math.atan2(pts[-1][1] - pts[0][1], pts[-1][0] - pts[0][0])
            at = [F.to(x, y, h)[:3] for x, y in pts]        # (chain, along, offset) of each surveyed metre
            c = max(set(t[0] for t in at), key=[t[0] for t in at].count)
            sv, kb = [], []
            for (x, y), (ci, along, off) in zip(pts, at):
                if ci != c:
                    continue
                st["yellow_m"] += 1.0
                d, i = kd.query((x, y)) if kd is not None else (9.0, 0)
                ko = None
                if d < 2.5:
                    kc, _, kof = F.to(kd.data[i][0], kd.data[i][1], h)[:3]
                    if kc == c and kof * off > 0:
                        ko = kof - math.copysign(YELLOW_OUT, kof)
                        moved.append(d)
                        st["yellow_on_kerb_m"] += 1.0
                sv.append((along, off))
                kb.append(ko)
            if len(sv) < 2:
                continue
            al = np.array([t[0] for t in sv])
            have = np.array([k is not None for k in kb])
            src = np.array([k if k is not None else 0.0 for k in kb]) if have.mean() >= 0.25 else np.array([t[1] for t in sv])
            use = have if have.mean() >= 0.25 else np.ones(len(sv), bool)
            off = np.array([np.median(src[use & (np.abs(al - a0) < 12.0)]) if (use & (np.abs(al - a0) < 12.0)).any() else np.median(src[use]) for a0 in al])
            order = np.argsort(al)
            line = [F.at(c, al[i], off[i]) for i in order]
            run(B["yellow_line"], line, 0.1)
        elif kind == "Continuous Edge Line":
            keep = []
            for x, y in pts:
                st["white_edge_m"] += 1.0
                d = ld.query((x, y))[0] if ld is not None else 9.0
                if d < 1.2:
                    st["white_edge_photo_has_m"] += 1.0
                    gaps.append(d)
                    if len(keep) > 1:
                        run(B["paint"], keep, 0.1)
                    keep = []
                elif road(x, y):
                    keep.append((x, y))
                    st["white_edge_drawn_m"] += 1.0
            if len(keep) > 1:
                run(B["paint"], keep, 0.1)
        elif "Corner Marking" in kind:
            total = len(pts) - 1
            n = max(1, int(round(total / BAY)))
            for k in range(n + 1):
                i = min(len(pts) - 1, int(round(k * total / n)))
                x, y = pts[i]
                j = min(i + 1, len(pts) - 1)
                h = math.atan2(pts[j][1] - pts[j - 1][1], pts[j][0] - pts[j - 1][0])
                if ld is not None and ld.query((x, y))[0] < 1.0:
                    st["bay_marks_photo_has"] += 1
                    continue
                if not road(x, y):
                    continue
                d, q = kd.query((x, y)) if kd is not None else (9.0, 0)
                side = 1.0
                if d < 4.0:                                 # the T's leg points at the kerb
                    kx, ky = kd.data[q]
                    side = 1.0 if (kx - x) * -math.sin(h) + (ky - y) * math.cos(h) > 0 else -1.0
                z = G.z(x, y) + 0.007
                B["paint"].beam((x - math.cos(h) * 0.45, y - math.sin(h) * 0.45, z), (x + math.cos(h) * 0.45, y + math.sin(h) * 0.45, z), 0.1, 0.004)
                B["paint"].beam((x, y, z), (x - math.sin(h) * 0.5 * side, y + math.cos(h) * 0.5 * side, z), 0.1, 0.004)
                st["bay_marks"] += 1
    st = {k: (round(v) if isinstance(v, float) else v) for k, v in st.items()}
    st["survey_to_kerb_median_m"] = round(float(np.median(moved)), 2) if moved else None
    st["survey_to_photo_line_median_m"] = round(float(np.median(gaps)), 2) if gaps else None
    return st
