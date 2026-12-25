"""The painted trees for the blocks round the Spire.

The city's street layer already puts a painted species on every LiDAR tree (street_trees.py). The few hundred metres
round the Spire were left out, because that ground is built by the Spire area scene, whose trees are leaf cards up
close and smooth balls further out (trees.py). This takes those out and stands the painted species on the same LiDAR
spots. The Spire lot and the Ann St pour-day strip (area_hero.Guard) keep the trees they have.
"""
import math

import layout as L

OLD = ("tree_crowns_far", "tree_trunks", "palm_fronds_far", "leaves_", "blooms_", "tree_flowering_tops", "tree_shadow_proxies")
NEAR = 260.0                                                 # m from a camera: the full models, past it the light ones


class _Ground:
    @staticmethod
    def z(x, y):
        return L.ground_z2019(x, y)


def _keep_faces(bpy, me, keep):
    """A copy of the mesh with only the faces in `keep` (a mask); None when no face is left."""
    import numpy as np
    if not keep.any():
        return None
    nl, nf = len(me.loops), len(me.polygons)
    co, lv = np.empty(len(me.vertices) * 3, "f4"), np.empty(nl, "i4")
    st, tot, mi = np.empty(nf, "i4"), np.empty(nf, "i4"), np.empty(nf, "i4")
    me.vertices.foreach_get("co", co)
    me.loops.foreach_get("vertex_index", lv)
    me.polygons.foreach_get("loop_start", st)
    me.polygons.foreach_get("loop_total", tot)
    me.polygons.foreach_get("material_index", mi)
    kl = np.repeat(keep, tot)
    used, inv = np.unique(lv[kl], return_inverse=True)
    new = bpy.data.meshes.new(me.name + "_kept")
    new.vertices.add(len(used))
    new.vertices.foreach_set("co", co.reshape(-1, 3)[used].ravel())
    new.loops.add(len(inv))
    new.loops.foreach_set("vertex_index", inv.astype("i4"))
    new.polygons.add(int(keep.sum()))
    t = tot[keep]
    new.polygons.foreach_set("loop_start", np.concatenate([[0], np.cumsum(t)[:-1]]).astype("i4"))
    new.polygons.foreach_set("material_index", mi[keep])
    for m in me.materials:
        new.materials.append(m)
    pick = {"POINT": used, "CORNER": np.nonzero(kl)[0], "FACE": np.nonzero(keep)[0]}
    size = {"FLOAT_COLOR": ("color", 4), "BYTE_COLOR": ("color", 4), "FLOAT2": ("vector", 2), "FLOAT": ("value", 1)}
    for a in me.attributes:                                  # leaf tints and card UVs come along
        if a.name.startswith(".") or a.name == "position" or a.domain not in pick or a.data_type not in size:
            continue
        key, w = size[a.data_type]
        v = np.empty(len(a.data) * w, "f4")
        a.data.foreach_get(key, v)
        b = new.attributes.new(a.name, a.data_type, a.domain)
        b.data.foreach_set(key, v.reshape(-1, w)[pick[a.domain]].ravel())
    new.update(calc_edges=True)
    return new


def _clear(bpy, keepout):
    """The old trees go, except the faces inside the keep-out zone. Returns the number of faces taken out."""
    import numpy as np
    cut = 0
    for ob in [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(OLD)]:
        me = ob.data
        co, lv = np.empty(len(me.vertices) * 3, "f4"), np.empty(len(me.loops), "i4")
        st, tot = np.empty(len(me.polygons), "i4"), np.empty(len(me.polygons), "i4")
        if not len(st):
            continue
        me.vertices.foreach_get("co", co)
        me.loops.foreach_get("vertex_index", lv)
        me.polygons.foreach_get("loop_start", st)
        me.polygons.foreach_get("loop_total", tot)
        mw = np.array(ob.matrix_world, "f4")
        c = np.add.reduceat(co.reshape(-1, 3)[lv], st, axis=0) / tot[:, None]
        xy = (c @ mw[:3, :3].T + mw[:3, 3])[:, :2]
        cell = np.floor(xy / 2.0).astype("i8")               # the zone is asked once per 2 m cell, not once per leaf
        box = (np.abs(xy) < 90.0).all(1)
        keep = np.zeros(len(st), bool)
        if box.any():
            cells, inv = np.unique(cell[box], axis=0, return_inverse=True)
            keep[box] = np.array([keepout(x * 2.0 + 1.0, y * 2.0 + 1.0) for x, y in cells])[inv.ravel()]
        cut += int((~keep).sum())
        new = _keep_faces(bpy, me, keep)
        if new is None:
            bpy.data.objects.remove(ob)
        else:
            ob.data = new
        if not me.users:
            bpy.data.meshes.remove(me)
    return cut


def _size(kind, h):
    """Crown radius from the height, in the proportions trees.py gave each kind."""
    return max(1.3, h * {"fig": 0.42, "jacaranda": 0.40, "poinciana": 0.44, "eucalypt": 0.26, "palm": 0.22}.get(kind, 0.33))


def build(bpy, cams, col, photos):
    """Call once per scene, after the tiles are loaded. Does nothing when the centre's trees are not in it."""
    if not any(o.name.startswith(OLD) for o in bpy.data.objects):
        return {}
    import area_hero
    import street_frontage
    import street_houses
    import street_towers
    import street_trees
    import trees as T
    keepout = area_hero.Guard().keepout
    cut = _clear(bpy, keepout)
    guard = T.RoadGuard()
    roofs = street_frontage.roofs() + street_houses.boxes()
    near, far = [], []
    for x, y, h, g in L.tree_points():
        if not 3.0 <= h <= 40.0 or keepout(x, y, 1.0) or T.in_hsw(x, y) and not T.hsw_ok(x, y, g):
            continue
        p = guard.fix(x, y)
        if p is None or any(math.hypot(p[0] - c[0], p[1] - c[1]) < 6.0 for c in cams):    # no trunk in a camera's face
            continue
        if street_towers.covers(*p) or any(r[0] - 1 < p[0] < r[2] + 1 and r[1] - 1 < p[1] < r[3] + 1 for r in roofs):
            continue
        kind = T.species(x, y, h)
        t = [p[0], p[1], h, _size(kind, h), g]
        (near if any(math.hypot(x - c[0], y - c[1]) < NEAR for c in cams) else far).append(t)
    near = street_frontage.tree_kinds(near)
    for n in street_frontage.doc().get("trees", []):         # "add": a photographed tree the LiDAR points do not have
        if n.get("add") and any(math.hypot(n["at"][0] - c[0], n["at"][1] - c[1]) < NEAR for c in cams):
            near.append([*n["at"], n["h"], n["r"], L.ground_z2019(*n["at"]), n["kind"]])
    count = street_trees.build(near, _Ground, col, bpy, None, photos)
    for s, c in street_trees.build(far, None, col, bpy, None, photos, far=True).items():
        count[s] = count.get(s, 0) + c
    return {"trees": count, "faces_out": cut}
