"""The Tannery, 439 Montague Rd, West End (McNab, Cottee Parker): the coming-soon tower, mid-build (Nov 2026).

The 2019 LiDAR still has the old sheds on the lot, so they go under the ground and this module stands in:
- the L-shaped tower (north arm along the north boundary, west arm down the west boundary) on a three-level
  car park podium, 10 levels plus a rooftop deck, 48.2 m (DA A006427506, Dec 2023). The west arm steps down
  from level 10 to level 5 towards the southern boundary (the DA text and the render).
- the heritage tannery (c.1893, local heritage) in the inside corner of the L: brick walls, a hipped
  galvanised roof with a lantern along the ridge (DA level 2 plan, render "external-image1").
- the build state for the coming-soon film: structure poured to level 7, formwork deck and edge screens on
  level 8, lower floors glazed to level 4, a hoist and a tower crane (Oct 2026 construction update: level 5
  under way, hoist installed; the crane's position is a placeholder, not from a source).

Outline: the DA site plan, matched to the 2022 aerial by the developer's subject-site aerial (3 points,
about 3 m off). Colours: the dark frame and the brick are measured from the developer's render, the rest
are the usual site materials.
"""
import math

import layout as L
import common as C

# The building's own frame: O = the north-west outside corner of the L, U = along the north arm (east-south-east),
# V = down the west arm (south-south-west), both in metres in the Spire frame.
O = (-3079.5, -2611.2)
U = (0.8898, -0.4551)
V = (-0.4706, -0.8836)
G = 7.5                      # ground, m AHD (the lot falls from Montague Rd towards the river)
LEN_N, DEP_N = 63.2, 20.0    # north arm: length along U, depth along V
WID_W, LEN_W = 25.3, 53.8    # west arm: width along U, length along V
POD = (4.5, 3.2, 3.2)        # ground floor and two car park floors (levels 1 to 3 in the DA count the ground as L1)
FLOOR = 3.4                  # residential floor to floor
TOP = 10                     # the top level
BUILT = 7                    # last level poured (30 Nov 2026, estimate from the Oct update's pace)
GLAZED = 4                   # glazing installed up to here
# west arm steps: (from v metres, top level) south of the north arm's full height
STEPS = [(0.0, 10), (20.0, 9), (27.0, 8), (34.0, 7), (41.0, 6), (47.0, 5)]
HERITAGE = (28.0, 20.5, 49.0, 53.8)   # u0, v0, u1, v1
# The site as the DA draws it (the laneway to Montague Rd is left as it is)
SITE = [(-3080.5, -2607.0), (-3017.7, -2639.2), (-3045.5, -2691.4), (-3108.3, -2659.3)]

MATS = {   # name: (rgb, roughness, metallic)
    "tan_frame": ((0.060, 0.074, 0.085), 0.5, 0.2),     # measured: the render's charcoal frame
    "tan_glass": ((0.045, 0.060, 0.075), 0.06, 0.5),
    "tan_slab": ((0.66, 0.65, 0.62), 0.8, 0.0),          # raw concrete slab edges and columns
    "tan_void": ((0.020, 0.020, 0.022), 0.9, 0.0),       # the open floors behind the columns
    "tan_form": ((0.42, 0.24, 0.10), 0.8, 0.0),          # formply deck
    "tan_screen": ((0.74, 0.76, 0.78), 0.7, 0.3),        # perforated edge screens
    "tan_brick": ((0.272, 0.154, 0.106), 0.9, 0.0),      # measured: the render's heritage brick
    "tan_roof": ((0.55, 0.56, 0.56), 0.4, 0.6),          # new galvanised sheeting
    "tan_lantern": ((0.164, 0.167, 0.173), 0.6, 0.0),    # measured: the lantern's glazing band
    "tan_crane": ((0.92, 0.92, 0.88), 0.6, 0.2),
    "tan_hoist": ((0.85, 0.62, 0.10), 0.6, 0.2),
}


def at(u, v):
    return (O[0] + U[0] * u + V[0] * v, O[1] + U[1] * u + V[1] * v)


def rect(u0, v0, u1, v1):
    return [at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1)]


def level_z(n):
    """Top of slab of level n (0 = ground)."""
    if n <= 0:
        return G
    if n <= 3:
        return G + sum(POD[:n])
    return G + sum(POD) + (n - 3) * FLOOR


def blocks():
    """(u0, v0, u1, v1, top level) pieces of the L."""
    out = [(0.0, 0.0, LEN_N, DEP_N, TOP)]
    for i, (v0, lv) in enumerate(STEPS):
        v1 = STEPS[i + 1][0] if i + 1 < len(STEPS) else LEN_W
        if v1 > DEP_N:
            out.append((0.0, max(v0, DEP_N), WID_W, v1, lv))
    return out


def tower(b):
    for (u0, v0, u1, v1, lv) in blocks():
        top = min(lv, BUILT)
        ring = rect(u0, v0, u1, v1)
        inner = rect(u0 + 1.2, v0 + 1.2 if v0 == 0 else v0, u1 - 1.2, v1 - 1.2)
        b["tan_frame"].prism(ring, G, level_z(3))                             # podium: screened car park
        for n in range(1, top + 1):                                          # slab edges
            z = level_z(n)
            b["tan_slab"].prism(ring, z - 0.3, z)
            if n == lv:                                                       # its own roof (a step or the top)
                b["tan_slab"].prism(rect(u0, v0, u1, v1), z - 0.3, z + 1.1)
        for n in range(4, top):                                               # each storey: glass or open
            z0, z1 = level_z(n), level_z(n + 1) - 0.3
            b["tan_glass" if n <= GLAZED else "tan_void"].prism(inner, z0, z1)
        # columns on a 7.5 m grid round the edge, up to the last poured level
        for u in _ticks(u0 + 0.6, u1 - 0.6, 7.5):
            for v in (v0 + 0.6, v1 - 0.6):
                x, y = at(u, v)
                b["tan_slab"].box(x, y, level_z(3), 0.5, 0.5, level_z(top) - level_z(3), math.atan2(U[1], U[0]))
        for v in _ticks(v0 + 0.6, v1 - 0.6, 7.5):
            for u in (u0 + 0.6, u1 - 0.6):
                x, y = at(u, v)
                b["tan_slab"].box(x, y, level_z(3), 0.5, 0.5, level_z(top) - level_z(3), math.atan2(U[1], U[0]))
        if lv > BUILT:                                                        # the deck being formed and its screens
            z = level_z(BUILT)
            b["tan_form"].prism(rect(u0, v0, u1, v1), z, z + 0.25)
            for e in _edges(u0, v0, u1, v1):
                b["tan_screen"].prism(e, z - FLOOR, z + 2 * FLOOR)
    # the lift core stands a level proud of the deck
    b["tan_slab"].prism(rect(10.0, 6.0, 18.0, 14.0), G, level_z(BUILT) + FLOOR)


def _ticks(a, b_, step):
    n = max(1, int((b_ - a) / step))
    return [a + (b_ - a) * i / n for i in range(n + 1)]


def _edges(u0, v0, u1, v1, t=0.15, off=0.6):
    """Four thin wall rings just outside a rectangle (the edge screens)."""
    a0, b0, a1, b1 = u0 - off, v0 - off, u1 + off, v1 + off
    return [rect(a0, b0, a1, b0 + t), rect(a0, b1 - t, a1, b1), rect(a0, b0, a0 + t, b1), rect(a1 - t, b0, a1, b1)]


def heritage(b):
    u0, v0, u1, v1 = HERITAGE
    eave, ridge = G + 5.0, G + 9.5
    b["tan_brick"].prism(rect(u0, v0, u1, v1), G, eave)
    for k in range(1, 6):                                                    # half-height buttresses
        v = v0 + (v1 - v0) * k / 6.0
        for u in (u0 - 0.35, u1 + 0.35):
            x, y = at(u, v)
            b["tan_brick"].box(x, y, G, 0.7, 0.6, 2.6, math.atan2(U[1], U[0]))
    # hipped roof: ridge along V (the long side), overhang 0.6 m
    cu, w = (u0 + u1) / 2.0, (u1 - u0) / 2.0 + 0.6
    e0, e1 = v0 - 0.6, v1 + 0.6
    r0, r1 = e0 + w, e1 - w
    eaves = [at(cu - w, e0), at(cu + w, e0), at(cu + w, e1), at(cu - w, e1)]
    ra, rb = at(cu, r0), at(cu, r1)
    vs = [(x, y, eave) for x, y in eaves] + [(ra[0], ra[1], ridge), (rb[0], rb[1], ridge)]
    b["tan_roof"].add(vs, [[0, 1, 4], [1, 2, 5, 4], [2, 3, 5], [3, 0, 4, 5], [3, 2, 1, 0]])
    # the lantern along the ridge, one bay short of each end
    lv0, lv1 = r0 + 4.0, r1 - 4.0
    b["tan_lantern"].prism(rect(cu - 1.6, lv0, cu + 1.6, lv1), ridge - 1.2, ridge + 0.6)
    b["tan_roof"].prism(rect(cu - 2.0, lv0 - 0.3, cu + 2.0, lv1 + 0.3), ridge + 0.6, ridge + 0.9)


def plant(b):
    # hoist on the north arm's east end, to the deck
    x, y = at(LEN_N + 1.5, 10.0)
    b["tan_hoist"].box(x, y, G, 1.6, 1.6, level_z(BUILT) + 2 * FLOOR - G, math.atan2(U[1], U[0]))
    # tower crane (placeholder position) east of the heritage roof, by the laneway
    cx, cy = at(56.0, 30.0)
    top = level_z(TOP) + 14.0
    b["tan_crane"].box(cx, cy, G, 2.0, 2.0, top - G)
    h = math.atan2(-U[1], -U[0])                                             # jib over the tower, counter-jib back
    jx, jy = math.cos(h), math.sin(h)
    b["tan_crane"].beam((cx - jx * 15, cy - jy * 15, top + 1.0), (cx + jx * 45, cy + jy * 45, top + 1.0), 1.4)
    b["tan_crane"].box(cx, cy, top, 3.0, 3.0, 3.0)
    b["tan_frame"].box(cx - jx * 13, cy - jy * 13, top - 1.0, 3.0, 2.5, 2.2, h)  # counterweights


def build():
    import bpy
    if L.GAME_EXPORT or getattr(L, "ACTIVE_STAGE", None):
        return {"module": "tannery", "objects": [], "note": "skipped (game export or stage build)"}
    import hero_towers as HT
    HT.sink_polys([SITE])
    b = {k: C.MeshBuf() for k in MATS}
    tower(b)
    heritage(b)
    plant(b)
    col = C.collection("tannery")
    objs = []
    for k, buf in b.items():
        ob = buf.object("tannery_" + k, col, "roof")
        if not ob:
            continue
        rgb, rough, metal = MATS[k]
        m = bpy.data.materials.get("hero_" + k) or bpy.data.materials.new("hero_" + k)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        m.diffuse_color = (*rgb, 1)
        m["look_done"] = True
        ob.data.materials[0] = m
        objs.append(ob.name)
    return {"module": "tannery", "objects": objs, "parts": ["L tower mid-build", "heritage tannery", "hoist", "crane"],
            "source": "DA A006427506 plans + renders (Cottee Parker, Dec 2023); McNab construction update Oct 2026",
            "note": "Mid-build state and the crane position are estimates."}
