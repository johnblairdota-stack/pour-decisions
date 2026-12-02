"""The Tannery, 439 Montague Rd, West End (McNab, Cottee Parker): the coming-soon tower, mid-build (Nov 2026).

The 2019 LiDAR still has the old sheds on the lot, so they go under the ground and this module stands in:
- the L-shaped tower (north arm along the north boundary, west arm down the west boundary) on a three-level
  car park podium, 10 levels plus a rooftop deck, 48.2 m (DA A006427506, Dec 2023). The west arm steps down
  from level 10 to level 5 towards the southern boundary (the DA text and the render).
- the heritage tannery (c.1893, local heritage) in the inside corner of the L: brick walls, a hipped
  galvanised roof with a lantern along the ridge (DA level 2 plan, render "external-image1").
- the build state for the coming-soon film (early Dec 2026, John: "on level 6, almost 7"): structure poured to
  level 6, the level 7 deck formed on yellow formwork, no glazing yet, the whole L wrapped full height in green
  scaffold mesh with red loading-bay panels, a luffing crane (white mast, red jib raised) in the inside corner
  of the L by the heritage hall, the hoist beside it, and the heritage hall's restored steel trusses with the
  roof sheeting half on (McNab construction reel Oct 2026, site updates Aug and Oct 2026).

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
BUILT = 6                    # last level poured (John, 1 Dec 2026: "on level 6 almost 7")
GLAZED = 3                   # no glazing above the podium yet (construction reel, Oct 2026)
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
    "tan_form": ((0.60, 0.44, 0.10), 0.8, 0.0),          # yellow formwork beams and formply deck
    "tan_scaf": ((0.050, 0.140, 0.085), 0.9, 0.0),       # green scaffold mesh (McNab wrap)
    "tan_lift": ((0.11, 0.24, 0.15), 0.9, 0.0),          # the lighter bands where each scaffold lift's mesh overlaps
    "tan_bay": ((0.55, 0.050, 0.045), 0.8, 0.0),         # red loading-bay panels in the wrap
    "tan_steel": ((0.15, 0.10, 0.065), 0.8, 0.0),        # the heritage hall's dark timber trusses (photo 2025)
    "tan_brick": ((0.272, 0.154, 0.106), 0.9, 0.0),      # measured: the render's heritage brick
    "tan_roof": ((0.55, 0.56, 0.56), 0.4, 0.6),          # new galvanised sheeting
    "tan_lantern": ((0.164, 0.167, 0.173), 0.6, 0.0),    # measured: the lantern's glazing band
    "tan_crane": ((0.92, 0.92, 0.88), 0.6, 0.2),         # white lattice mast
    "tan_jib": ((0.62, 0.07, 0.05), 0.6, 0.2),           # red luffing jib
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
        if lv > BUILT:                                                        # the next deck, formed and propped
            z = level_z(BUILT + 1)
            b["tan_form"].prism(rect(u0, v0, u1, v1), z - 0.45, z - 0.2)
    # the lift core stands a level proud of the deck
    b["tan_slab"].prism(rect(10.0, 6.0, 18.0, 14.0), G, level_z(BUILT + 1) + FLOOR)
    wrap(b)


def _wrap_top(lv):
    return level_z(min(lv, BUILT + 1)) + 1.2


def wrap(b):
    """Green scaffold mesh round the outside of the L from the ground to just above the working deck,
    with red loading-bay panels (construction reel, Oct 2026)."""
    bl = blocks()
    north, west = bl[0], bl[1:]
    off, t = 0.9, 0.12

    def face(u0, v0, u1, v1, z0, z1, m="tan_scaf"):
        if z1 <= z0 + 0.1:
            return
        b[m].prism(rect(u0, v0, u1, v1), z0, z1)
        if m == "tan_scaf":                                                  # a band at every 2 m lift
            du, dv = (0.05, 0.0) if abs(u1 - u0) < abs(v1 - v0) else (0.0, 0.05)
            z = G + 2.0
            while z < z1 - 0.3:
                if z > z0:
                    b["tan_lift"].prism(rect(u0 - du, v0 - dv, u1 + du, v1 + dv), z - 0.12, z + 0.12)
                z += 2.0
    zn = _wrap_top(north[4])
    a0, a1, b0, b1 = -off, LEN_N + off, -off, DEP_N + off
    face(a0, b0, a1, b0 + t, G, zn)                                          # north face
    face(a1 - t, b0, a1, b1, G, zn)                                          # east end
    face(WID_W + off, b1 - t, a1, b1, G, zn)                                 # north arm's south face, past the west arm
    face(a0, b0, a0 + t, DEP_N, G, zn)                                       # west end of the north arm
    prev = zn
    for (u0, v0, u1, v1, lv) in west:
        z = _wrap_top(lv)
        face(-off, v0, -off + t, v1, G, z)                                   # river face
        face(WID_W + off - t, v0, WID_W + off, v1, G, z)                     # inside face, to the heritage hall
        if z < prev:                                                         # a step down: wrap the riser
            face(-off, v0 - t / 2, WID_W + off, v0 + t / 2, z, prev)
        prev = z
    face(-off, LEN_W + off - t, WID_W + off, LEN_W + off, G, prev)            # south end
    zr = level_z(BUILT + 1) + 1.2
    face(WID_W + off + 0.05, 30.0, WID_W + off + 0.2, 37.0, level_z(1), zr, "tan_bay")   # loading bays
    face(40.0, DEP_N + off + 0.05, 47.0, DEP_N + off + 0.2, level_z(1), zr, "tan_bay")
    face(16.0, -off - 0.2, 22.0, -off - 0.05, level_z(4), zr, "tan_bay")


def _ticks(a, b_, step):
    n = max(1, int((b_ - a) / step))
    return [a + (b_ - a) * i / n for i in range(n + 1)]


def heritage(b):
    u0, v0, u1, v1 = HERITAGE
    eave, ridge = G + 5.0, G + 9.5
    b["tan_brick"].prism(rect(u0, v0, u1, v1), G, eave)
    for k in range(1, 6):                                                    # half-height buttresses
        v = v0 + (v1 - v0) * k / 6.0
        for u in (u0 - 0.35, u1 + 0.35):
            x, y = at(u, v)
            b["tan_brick"].box(x, y, G, 0.7, 0.6, 2.6, math.atan2(U[1], U[0]))
    # hipped roof, ridge along V (the long side), overhang 0.6 m: restored steel trusses with the sheeting on
    # the north half only (Oct 2026 update: steel and bracing under way, sheeting from November)
    cu, w = (u0 + u1) / 2.0, (u1 - u0) / 2.0 + 0.6
    e0, e1 = v0 - 0.6, v1 + 0.6
    r0, r1 = e0 + w, e1 - w
    vm = (e0 + e1) / 2.0

    def p3(u, v, z):
        x, y = at(u, v)
        return (x, y, z)
    for v in _ticks(r0, r1, 4.5):                                            # common trusses: rafters + tie
        b["tan_steel"].beam(p3(cu - w, v, eave), p3(cu, v, ridge), 0.22)
        b["tan_steel"].beam(p3(cu + w, v, eave), p3(cu, v, ridge), 0.22)
        b["tan_steel"].beam(p3(cu - w, v, eave), p3(cu + w, v, eave), 0.18)
    b["tan_steel"].beam(p3(cu, r0, ridge), p3(cu, r1, ridge), 0.3)           # ridge
    for (v, ve) in ((r0, e0), (r1, e1)):                                      # hip rafters
        for su in (-1, 1):
            b["tan_steel"].beam(p3(cu, v, ridge), p3(cu + su * w, ve, eave), 0.22)
        b["tan_steel"].beam(p3(cu, v, ridge), p3(cu, ve, eave), 0.22)
    va = max(r0, min(vm, r1))                                                # sheeting: north hip and half the slopes
    vs = [p3(cu - w, e0, eave), p3(cu + w, e0, eave), p3(cu, r0, ridge),
          p3(cu + w, va, eave), p3(cu, va, ridge), p3(cu - w, va, eave)]
    b["tan_roof"].add(vs, [[0, 1, 2], [1, 3, 4, 2], [5, 0, 2, 4]])
    # the lantern's frame along the ridge, one bay short of each end (glazing not back in yet)
    lv0, lv1 = r0 + 4.0, r1 - 4.0
    for v in _ticks(lv0, lv1, 4.5):
        for su in (-1.6, 1.6):
            b["tan_steel"].beam(p3(cu + su, v, ridge - 1.2), p3(cu + su, v, ridge + 0.6), 0.15)
    for su in (-1.6, 1.6):
        b["tan_steel"].beam(p3(cu + su, lv0, ridge + 0.6), p3(cu + su, lv1, ridge + 0.6), 0.18)
    b["tan_roof"].prism(rect(cu - 2.0, lv0 - 0.3, cu + 2.0, vm), ridge + 0.6, ridge + 0.9)


def plant(b):
    hd = math.atan2(U[1], U[0])
    # passenger and goods hoist on the west arm's inside face, beside the crane, up to the working deck
    x, y = at(WID_W + 2.2, 27.0)
    b["tan_hoist"].box(x, y, G, 1.2, 1.2, level_z(BUILT + 1) + 3.0 - G, hd)  # mast
    x, y = at(WID_W + 2.2, 29.2)
    b["tan_hoist"].box(x, y, level_z(BUILT) + 0.2, 1.8, 3.0, 2.4, hd)        # car at the top landing
    # luffing crane in the inside corner of the L, between the west arm and the heritage hall (construction
    # reel, Oct 2026): white lattice mast, red jib raised steeply towards the north arm, short counter-jib
    cx, cy = at(29.5, 23.5)
    top = level_z(TOP) + 8.0
    b["tan_crane"].box(cx, cy, G, 1.8, 1.8, top - G, hd)
    for z in range(int(G) + 6, int(top), 6):                                 # lattice bracing hint
        b["tan_crane"].box(cx, cy, z, 2.0, 2.0, 0.25, hd)
    b["tan_crane"].box(cx, cy, top, 2.6, 2.6, 2.4, hd)                       # slewing unit
    h = math.atan2(-V[1], -V[0])
    jx, jy = math.cos(h), math.sin(h)
    rise, run, l_jib = math.sin(math.radians(55)), math.cos(math.radians(55)), 36.0
    piv = (cx + jx * 1.0, cy + jy * 1.0, top + 2.0)
    tip = (piv[0] + jx * run * l_jib, piv[1] + jy * run * l_jib, piv[2] + rise * l_jib)
    b["tan_jib"].beam(piv, tip, 1.1, 1.1)
    b["tan_crane"].box(cx - jx * 1.6, cy - jy * 1.6, top + 2.4, 1.6, 1.6, 6.0, h)            # A-frame
    b["tan_crane"].beam((cx - jx * 1.6, cy - jy * 1.6, top + 8.4), tip, 0.12, 0.12)          # luffing ropes
    b["tan_crane"].beam((cx, cy, top + 1.4), (cx - jx * 9.0, cy - jy * 9.0, top + 1.4), 1.2, 0.8)  # counter-jib
    b["tan_frame"].box(cx - jx * 8.0, cy - jy * 8.0, top - 1.2, 2.4, 2.4, 2.6, h)            # counterweights
    b["tan_crane"].box(cx + jx * 1.2, cy + jy * 1.2, top + 0.6, 1.4, 1.6, 1.8, h)            # cab
    b["tan_crane"].beam(tip, (tip[0], tip[1], level_z(BUILT + 1) + 6.0), 0.08, 0.08)         # hook line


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
    return {"module": "tannery", "objects": objs, "parts": ["L tower mid-build", "scaffold wrap", "heritage tannery trusses", "hoist", "luffing crane"],
            "source": "DA A006427506 plans + renders (Cottee Parker, Dec 2023); McNab construction updates Aug + Oct 2026 and site reel",
            "note": "Level reached is from John (1 Dec 2026); crane spot read off the Oct 2026 drone reel."}
