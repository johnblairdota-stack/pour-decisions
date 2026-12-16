"""Power poles and the wires between them, where Mapillary's photos found them (<set>/mapillary.json.gz).

Brisbane's suburban streets are strung with timber poles: a cross-arm with four bare conductors on pin
insulators near the top, a black bundled low-voltage cable lower down, and very often the street light on
an outreach arm from the same pole. No open map has them; Mapillary's detector places every pole it saw in
several photos ("object--support--utility-pole", within a few metres), which tools/city/mapillary_fetch.py
saves for each set of street tiles.

Each pole is stood on the verge of the road it is beside, behind the kerb. Poles on the same side of the same
road, 15 to 70 m apart and in line with it, are joined: the conductors sag between them as real spans do.
A street light Mapillary saw within a few metres of a pole is put on that pole's outreach arm, and the map's
street lamps near a pole are taken to be that light (street_detail leaves them out).
"""
import json
import math
import os

import layout as L

POLE = "object--support--utility-pole"
LIGHT = "object--street-light"
MERGE = 4.0                     # two detections closer than this are one pole
SPAN = (15.0, 70.0)             # a span between poles on a street
GAP = 140.0                     # a run in line this long with no pole between: the photos missed the ones in it
BACK = 0.9                      # metres behind the kerb line


def load(d):
    p = os.path.join(d, "mapillary.json.gz")
    if not os.path.exists(p):
        return None
    return json.load(L.ropen(p))


def _merge(pts, r):
    out = []
    for x, y in pts:
        for q in out:
            if math.hypot(q[0] / q[2] - x, q[1] / q[2] - y) < r:
                q[0] += x
                q[1] += y
                q[2] += 1
                break
        else:
            out.append([x, y, 1])
    return [(q[0] / q[2], q[1] / q[2]) for q in out]


def _doc():
    """The hand notes: street_frontage.json plus tools/city/frontage/*.json."""
    import sys
    sys.path.insert(0, os.path.join(L.REPO, "tools", "city"))
    import frontage_doc
    return frontage_doc.load()


def noted():
    """Poles seen by eye in the street photos where Mapillary's detector missed them (tools/city/street_frontage.json)."""
    return [(q["at"][0], q["at"][1], bool(q.get("lit")), q) for q in _doc().get("poles", [])]


def not_there():
    """[x, y, radius]: spots where Mapillary's detector put a pole that the street photos show is not there ('no_poles')."""
    return _doc().get("no_poles", [])


def place(doc, R, G, avoid=(), lamps=(), verge=None):
    """Poles stood on the verge: [(x, y, road heading, side, has_light)] and the spans between them."""
    feats = doc.get("features", [])
    gone = not_there()
    seen = [(f["x"], f["y"]) for f in feats if f["k"] == POLE and G.has(f["x"], f["y"]) and not any(math.hypot(f["x"] - g[0], f["y"] - g[1]) < g[2] for g in gone)]
    nt = [q for q in noted() if G.has(q[0], q[1])]
    seen = [(x, y) for x, y in seen if all(math.hypot(q[0] - x, q[1] - y) > 7.0 for q in nt)]   # a pole noted by eye wins over a detection near it (the detection is placed by rule, often in a parking lane)
    keep = [(q[0], q[1]) for q in nt]
    lit_noted = {(q[0], q[1]) for q in nt if q[2]}
    extra = {(q[0], q[1]): q[3] for q in nt}                 # 'head': the wires' heading there (deg), 'to': poles its wires also run to
    raw = _merge(seen, MERGE) + keep
    lights = [(f["x"], f["y"]) for f in feats if f["k"] == LIGHT]
    poles = []
    for x, y in raw:
        if any(math.hypot(x - ax, y - ay) < 6.0 for ax, ay in avoid):
            continue
        d, h, side, half, fx, fy = R.near(x, y)
        if d > 22.0:                                            # in a yard or by the railway: not a street pole
            continue
        ox, oy = -math.sin(h) * side, math.cos(h) * side
        off = max(half + BACK, min(d, half + 3.5))              # on the verge, never on the road
        px, py = (x, y) if (x, y) in keep else (fx + ox * off, fy + oy * off)   # a pole noted by eye stands where it was seen
        if verge and (x, y) not in keep:                        # never on the road: just behind the kerb
            px, py = verge(px, py, 0.6)
        lit = (x, y) in lit_noted or any(math.hypot(px - lx, py - ly) < 6.0 for lx, ly in lights) or any(math.hypot(px - lx, py - ly) < 8.0 for lx, ly in lamps)
        if "head" in extra.get((x, y), {}):
            h, side = math.radians(extra[(x, y)]["head"]), 1
        poles.append((px, py, h, side, lit))
    poles = [p for p in poles + fill_gaps(poles, R, G) if not any(math.hypot(p[0] - g[0], p[1] - g[1]) < g[2] for g in gone)]
    spans = set()
    for (x, y), q in extra.items():                             # a line seen crossing the road to another pole
        i = next((k for k, p in enumerate(poles) if p[0] == x and p[1] == y), None)
        for tx, ty in q.get("to", []) if i is not None else []:
            j = min(range(len(poles)), key=lambda k: math.hypot(poles[k][0] - tx, poles[k][1] - ty))
            if j != i and math.hypot(poles[j][0] - tx, poles[j][1] - ty) < 4.0:
                spans.add(tuple(sorted((i, j))))
    for i, (x, y, h, s, _) in enumerate(poles):
        ux, uy = math.cos(h), math.sin(h)
        for sgn in (1, -1):                                     # the nearest pole ahead and behind, in line with the road
            best = None
            for j, (x2, y2, h2, s2, _) in enumerate(poles):
                if j == i:
                    continue
                dx, dy = x2 - x, y2 - y
                dist = math.hypot(dx, dy)
                if not SPAN[0] <= dist <= SPAN[1]:
                    continue
                along = (dx * ux + dy * uy) * sgn
                if along < dist * 0.94:
                    continue
                if best is None or dist < best[0]:
                    best = (dist, j)
            if best:
                spans.add(tuple(sorted((i, best[1]))))
    for (x, y), q in extra.items():                             # 'only': its wires run to the poles named in 'to' and nowhere else
        i = next((k for k, p in enumerate(poles) if p[0] == x and p[1] == y), None)
        if q.get("only") and i is not None:
            ok = [min(range(len(poles)), key=lambda k: math.hypot(poles[k][0] - tx, poles[k][1] - ty)) for tx, ty in q.get("to", [])]
            spans = {sp for sp in spans if i not in sp or (sp[0] if sp[1] == i else sp[1]) in ok}
    boxes = _doc().get("no_wires", [])                          # [x0, y0, x1, y1]: power runs underground there (the CBD)
    inbox = lambda p: any(b[0] <= p[0] <= b[2] and b[1] <= p[1] <= b[3] for b in boxes)
    spans = {sp for sp in spans if not (inbox(poles[sp[0]]) or inbox(poles[sp[1]]))}
    return poles, sorted(spans)


def fill_gaps(poles, R, G):
    """Mapillary only places a pole seen in several photos, so a street line has holes. Where two poles on the
    same side are in line SPAN[1] to GAP metres apart with none ahead between them, stand the missing ones
    evenly in the gap (no span on a street is longer than SPAN[1])."""
    add = []
    for i, (x, y, h, s, _) in enumerate(poles):
        ux, uy = math.cos(h), math.sin(h)
        ahead = []
        for j, (x2, y2, *_r) in enumerate(poles):
            dx, dy = x2 - x, y2 - y
            dist = math.hypot(dx, dy)
            if j != i and 1.0 < dist <= GAP and dx * ux + dy * uy > dist * 0.97:
                ahead.append((dist, x2, y2))
        if not ahead:
            continue
        dist, x2, y2 = min(ahead)
        if dist <= SPAN[1]:
            continue
        n = int(math.ceil(dist / 45.0))
        for k in range(1, n):
            px, py = x + (x2 - x) * k / n, y + (y2 - y) * k / n
            d, h2, side, half, fx, fy = R.near(px, py)
            if d < half + 0.5 or not G.has(px, py):            # the line crosses a road there: leave it
                continue
            add.append((px, py, h2, side, False))
    return add


def build(B, doc, R, G, avoid=(), lamps=(), verge=None):
    """B: street_detail's mesh buffers ('pole', 'wire', 'galv', 'lamp', 'insulator')."""
    poles, spans = place(doc, R, G, avoid, lamps, verge)
    tops = []
    for x, y, h, side, lit in poles:
        z = G.z(x, y)
        B["pole"].loft([(x + 0.17 * math.cos(math.pi / 4 * k), y + 0.17 * math.sin(math.pi / 4 * k)) for k in range(8)], z - 0.3,
                         [(x + 0.11 * math.cos(math.pi / 4 * k), y + 0.11 * math.sin(math.pi / 4 * k)) for k in range(8)], z + 11.0)
        ax, ay = -math.sin(h) * side, math.cos(h) * side        # across the road, pointing away from it
        B["pole"].beam((x - ax * 1.2, y - ay * 1.2, z + 10.4), (x + ax * 1.2, y + ay * 1.2, z + 10.4), 0.1, 0.12)
        pins = []
        for o in (-1.05, -0.4, 0.4, 1.05):
            px, py = x + ax * o, y + ay * o
            B["insulator"].box(px, py, z + 10.46, 0.09, 0.09, 0.16)
            pins.append((px, py, z + 10.62))
        B["galv"].box(x + ax * 0.2, y + ay * 0.2, z + 7.9, 0.12, 0.12, 0.35)   # the low-voltage bundle's clamp
        lv = (x + ax * 0.3, y + ay * 0.3, z + 8.0)
        if lit:                                                 # outreach arm over the road and its lantern
            hx, hy = x - ax * 2.4, y - ay * 2.4
            B["galv"].beam((x, y, z + 7.2), (hx, hy, z + 7.9), 0.07)
            B["lamp"].box(hx, hy, z + 7.75, 0.75, 0.32, 0.14, h + math.pi / 2)
        tops.append((pins, lv, (ax, ay)))
    n = 0
    for i, j in spans:
        (pa, la, aa), (pb, lb, ab) = tops[i], tops[j]
        if aa[0] * ab[0] + aa[1] * ab[1] < 0:                   # arms point opposite ways: match the pins across
            pb = pb[::-1]
        for p, q in zip(pa, pb):
            hang(B["wire"], p, q, 0.016)
        hang(B["wire"], la, lb, 0.045)
        n += 1
    return {"poles": len(poles), "lit": sum(1 for p in poles if p[4]), "spans": n}, [(p[0], p[1]) for p in poles]


def hang(buf, p, q, w):
    """A conductor between two fixings, sagging about 2 % of its length in a parabola."""
    sag = math.dist(p, q) * 0.02
    steps = 10
    pts = [tuple(p[k] + (q[k] - p[k]) * t / steps - (4 * sag * (t / steps) * (1 - t / steps) if k == 2 else 0) for k in range(3)) for t in range(steps + 1)]
    for a, b in zip(pts, pts[1:]):
        buf.beam(a, b, w)
