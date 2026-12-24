"""Trees for the street tiles that look like trees from the footpath: a trunk that leans, limbs that fork, and a
crown of many leaf masses with sky showing through, at the real height and the real spread of each crown
(features.json.gz "trees": LiDAR top and canopy radius).

Each tree is an instance of one of the game's painted trees (street_species picks the species and loads the models),
turned and scaled to its own height and spread, so 8,000 trees cost the memory of a dozen. The shapes built here
(unit height, unit crown radius) are the older stand-ins; only the pine, which has no painted model, is still planted:
  spread  wide and low, flat-topped (the poincianas and figs along Racecourse Road)
  round   a full dome
  tall    narrow, with the crown in separate clumps high on bare limbs (gums)
  palm    a clean pole with a head of arched fronds
  pine    a Norfolk Island pine: one straight trunk to the top, tiers of level branches with drooping tufts, a narrow
          spire (only where a street photo names it: 'trees' kind "pine" in the frontage notes)
"""
import math
import random

import common as C
import trees as T

VARIANTS = 4                                                # shapes built of each kind


def _puff(buf, c, r, flat, rnd):
    """One leaf mass: a ragged 128-face lump."""
    vs, fs = T.ICO
    vs = [list(v) for v in vs]
    out_f = []
    for f in fs:                                            # one more subdivision: 32 -> 128 faces
        a, b, cc = f
        mids = []
        for i, j in ((a, b), (b, cc), (cc, a)):
            m = [(vs[i][k] + vs[j][k]) / 2 for k in range(3)]
            ln = math.sqrt(sum(q * q for q in m)) or 1.0
            vs.append([q / ln for q in m])
            mids.append(len(vs) - 1)
        out_f += [[a, mids[0], mids[2]], [mids[0], b, mids[1]], [mids[2], mids[1], cc], mids]
    ph = [rnd.uniform(0, 6.28) for _ in range(6)]
    pts = []
    for x, y, z in vs:
        k = 1.0 + 0.22 * math.sin(5 * x + ph[0]) * math.sin(4 * y + ph[1]) + 0.16 * math.sin(7 * z + ph[2]) * math.sin(6 * x + ph[3]) \
            + 0.1 * math.sin(11 * y + ph[4]) * math.sin(9 * z + ph[5])
        pts.append((c[0] + x * r * k, c[1] + y * r * k, c[2] + z * r * k * flat))
    buf.add(pts, out_f)


def _limb(buf, p, q, r0, r1, rnd, sag=0.0):
    """A limb from p to q through a bent middle point."""
    m = ((p[0] + q[0]) / 2 + rnd.uniform(-0.05, 0.05), (p[1] + q[1]) / 2 + rnd.uniform(-0.05, 0.05), (p[2] + q[2]) / 2 + sag)
    T.tube(buf, p, m, r0, (r0 + r1) / 2, 6)
    T.tube(buf, m, q, (r0 + r1) / 2, r1, 6)


def proto(kind, seed):
    """(wood, leaf) MeshBufs of one tree, 1 high with a crown 1 in radius."""
    rnd = random.Random(seed * 7919 + hash(kind) % 1000)
    wood, leaf = C.MeshBuf(), C.MeshBuf()
    if kind == "palm":
        lean = (rnd.uniform(-0.04, 0.04), rnd.uniform(-0.04, 0.04))
        top = (lean[0], lean[1], 0.86)
        T.tube(wood, (0, 0, -0.02), (lean[0] * 0.5, lean[1] * 0.5, 0.45), 0.075, 0.06, 8)
        T.tube(wood, (lean[0] * 0.5, lean[1] * 0.5, 0.45), top, 0.06, 0.055, 8)
        for i in range(18):
            a = i * 2.39996 + rnd.uniform(-0.2, 0.2)
            up = rnd.uniform(-0.25, 0.75)
            prev, pw = top, 0.02
            for s in range(1, 7):                           # an arched frond, six pieces, drooping at the tip
                t = s / 6.0
                rr = t * 1.0
                z = top[2] + up * 0.16 * math.sin(t * 2.2) + 0.14 * math.sin(t * 1.9) - 0.2 * t * t
                cur = (top[0] + math.cos(a) * rr, top[1] + math.sin(a) * rr, z)
                w = 0.2 * math.sin(t * 3.0) + 0.03
                px, py = -math.sin(a), math.cos(a)
                leaf.add([(prev[0] + px * pw, prev[1] + py * pw, prev[2] - pw * 0.4), (prev[0], prev[1], prev[2]),
                          (prev[0] - px * pw, prev[1] - py * pw, prev[2] - pw * 0.4),
                          (cur[0] + px * w, cur[1] + py * w, cur[2] - w * 0.4), (cur[0], cur[1], cur[2]), (cur[0] - px * w, cur[1] - py * w, cur[2] - w * 0.4)],
                         [[0, 1, 4, 3], [1, 2, 5, 4]])
                prev, pw = cur, w
        return wood, leaf
    if kind == "pine":
        T.tube(wood, (0, 0, -0.02), (0, 0, 0.55), 0.03, 0.022, 8)
        T.tube(wood, (0, 0, 0.55), (rnd.uniform(-0.01, 0.01), rnd.uniform(-0.01, 0.01), 1.0), 0.022, 0.004, 6)
        z = 0.2
        tier = 0
        while z < 0.97:
            reach = 1.0 * (1.0 - z) ** 0.55 + 0.05                     # long low branches, a short spire at the top
            if rnd.random() < 0.12 and z < 0.8:                          # a missing tier: the gaps that make the outline ragged
                z += 0.045
                continue
            n = 5 + (tier % 2)
            a0 = rnd.uniform(0, 6.28)
            for i in range(n):
                a = a0 + i * 6.2832 / n + rnd.uniform(-0.25, 0.25)
                rr = reach * rnd.uniform(0.75, 1.05)
                tip = (math.cos(a) * rr, math.sin(a) * rr, z + rnd.uniform(0.0, 0.04))          # level, the tips turned a little up
                T.tube(wood, (0, 0, z), tip, 0.006, 0.002, 4)
                nt = max(2, int(rr / 0.12))
                for q in range(nt):                                     # tufts on the outer part of the branch, sky between tiers
                    t = 0.35 + 0.65 * (q + 1) / nt
                    c = (tip[0] * t, tip[1] * t, tip[2] - 0.01 - 0.012 * (1 - t))
                    _puff(leaf, c, rnd.uniform(0.055, 0.08), 0.32, rnd)
            z += rnd.uniform(0.06, 0.085)
            tier += 1
        _puff(leaf, (0, 0, 0.985), 0.03, 1.4, rnd)
        return wood, leaf
    fork = {"spread": 0.3, "round": 0.36, "tall": 0.5}[kind]
    lean = (rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05))
    base_r = {"spread": 0.042, "round": 0.045, "tall": 0.045}[kind]
    crotch = (lean[0], lean[1], fork)
    T.tube(wood, (0, 0, -0.03), (lean[0] * 0.4, lean[1] * 0.4, fork * 0.5), base_r * 1.25, base_r, 8)
    T.tube(wood, (lean[0] * 0.4, lean[1] * 0.4, fork * 0.5), crotch, base_r, base_r * 0.85, 8)
    n1 = {"spread": 6, "round": 5, "tall": 4}[kind]
    for i in range(n1):
        a = i * 6.2832 / n1 + rnd.uniform(-0.35, 0.35)
        if kind == "spread":
            rr, z = rnd.uniform(0.45, 0.62), rnd.uniform(0.66, 0.78)
        elif kind == "round":
            rr, z = rnd.uniform(0.3, 0.5), rnd.uniform(0.6, 0.8)
        else:
            rr, z = rnd.uniform(0.25, 0.5), rnd.uniform(0.62, 0.86)
        e1 = (math.cos(a) * rr, math.sin(a) * rr, z)
        _limb(wood, crotch, e1, base_r * 0.6, base_r * 0.3, rnd, 0.03)
        for j in range(3):                                  # each limb forks to three leaf-bearing ends
            b = a + rnd.uniform(-0.9, 0.9)
            if kind == "spread":
                r2, z2 = min(rr + rnd.uniform(0.15, 0.42), 0.95), z + rnd.uniform(0.02, 0.16)
            elif kind == "round":
                r2, z2 = min(rr + rnd.uniform(0.0, 0.35), 0.82), z + rnd.uniform(-0.05, 0.14)
            else:
                r2, z2 = min(rr + rnd.uniform(-0.1, 0.3), 0.8), z + rnd.uniform(-0.12, 0.12)
            e2 = (math.cos(b) * r2, math.sin(b) * r2, min(z2, 0.93))
            _limb(wood, e1, e2, base_r * 0.3, base_r * 0.1, rnd, 0.02)
            m = {"spread": 4, "round": 4, "tall": 3}[kind]
            for q in range(m):
                size = rnd.uniform(0.13, 0.22) if kind != "tall" else rnd.uniform(0.12, 0.19)
                off = (rnd.uniform(-0.17, 0.17), rnd.uniform(-0.17, 0.17), rnd.uniform(-0.05, 0.07))
                c = (e2[0] + off[0], e2[1] + off[1], e2[2] + off[2])
                k = math.hypot(c[0], c[1])
                if k > 0.9:
                    c = (c[0] * 0.9 / k, c[1] * 0.9 / k, c[2])
                c = (c[0], c[1], min(c[2], 1.0 - size * 0.45))
                _puff(leaf, c, size, {"spread": 0.5, "round": 0.75, "tall": 0.9}[kind], rnd)
    if kind != "tall":                                      # close the top of the dome
        for q in range(5):
            a = rnd.uniform(0, 6.28)
            rr = rnd.uniform(0.0, 0.35)
            size = rnd.uniform(0.16, 0.24)
            _puff(leaf, (math.cos(a) * rr, math.sin(a) * rr, 1.0 - size * 0.5), size, 0.5 if kind == "spread" else 0.7, rnd)
    return wood, leaf


def kind_of(h, r):
    k = r / max(h, 1.0)
    if h >= 7.5 and k < 0.22:
        return "palm"
    if k < 0.36:
        return "tall"
    return "spread" if k > 0.62 else "round"


def leaf_material(bpy, palm=False):
    m = bpy.data.materials.new("street_leaf_palm" if palm else "street_leaf")
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = 0.6
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    info = nt.nodes.new("ShaderNodeObjectInfo")
    big = nt.nodes.new("ShaderNodeTexNoise")                # light and dark leaf masses
    big.inputs["Scale"].default_value = 1.6
    nt.links.new(geo.outputs["Position"], big.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.32, 0.7
    ramp.color_ramp.elements[0].color = (0.012, 0.045, 0.01, 1) if not palm else (0.02, 0.06, 0.012, 1)
    ramp.color_ramp.elements[1].color = (0.06, 0.17, 0.025, 1) if not palm else (0.07, 0.16, 0.03, 1)
    nt.links.new(big.outputs["Fac"], ramp.inputs["Fac"])
    hue = nt.nodes.new("ShaderNodeHueSaturation")           # each tree its own green
    add = nt.nodes.new("ShaderNodeMapRange")
    add.inputs[3].default_value, add.inputs[4].default_value = 0.46, 0.54
    nt.links.new(info.outputs["Random"], add.inputs[0])
    nt.links.new(add.outputs[0], hue.inputs["Hue"])
    val = nt.nodes.new("ShaderNodeMapRange")
    val.inputs[3].default_value, val.inputs[4].default_value = 0.75, 1.25
    nt.links.new(info.outputs["Random"], val.inputs[0])
    nt.links.new(val.outputs[0], hue.inputs["Value"])
    nt.links.new(ramp.outputs["Color"], hue.inputs["Color"])
    nt.links.new(hue.outputs["Color"], bs.inputs["Base Color"])
    if not palm:                                            # leaves, not a solid lump: cut holes the size of a leaf spray
        fine = nt.nodes.new("ShaderNodeTexNoise")
        fine.inputs["Scale"].default_value = 5.5
        fine.inputs["Detail"].default_value = 3.0
        nt.links.new(geo.outputs["Position"], fine.inputs["Vector"])
        cut = nt.nodes.new("ShaderNodeMath")
        cut.operation = "GREATER_THAN"
        cut.inputs[1].default_value = 0.44
        nt.links.new(fine.outputs["Fac"], cut.inputs[0])
        nt.links.new(cut.outputs[0], bs.inputs["Alpha"])
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.6
        bump.inputs["Distance"].default_value = 0.08
        nt.links.new(fine.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])
    return m


def wood_material(bpy):
    m = bpy.data.materials.new("street_wood")
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = 0.9
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 14.0
    n.inputs["Detail"].default_value = 5.0
    nt.links.new(geo.outputs["Position"], n.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.035, 0.028, 0.022, 1)
    ramp.color_ramp.elements[1].color = (0.13, 0.11, 0.09, 1)
    nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bs.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = 0.03
    nt.links.new(n.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bs.inputs["Normal"])
    return m


def build(trees, G, col, bpy, R=None, photos=None, far=False):
    """One linked copy a tree: the painted species that fits it (street_species), or a shape built here for a pine.
    far: trees past the street layer, the lighter models on the LiDAR's own ground height. Returns the count by species."""
    if not trees:
        return {}
    import street_species as SP
    painted = SP.meshes(bpy, far)
    photo = SP.Photo(photos) if photos else None
    wood_m, leaf_m = wood_material(bpy), leaf_material(bpy)
    pines = []
    for v in range(VARIANTS if any(len(t) > 5 and t[5] == "pine" for t in trees) else 0):
        pair = []
        for buf, tag, mat in zip(proto("pine", v), ("wood", "leaf"), (wood_m, leaf_m)):
            ob = buf.object("street_tree_%s_pine_%d" % (tag, v), col, "tree")
            ob.data.materials.clear()
            ob.data.materials.append(mat)
            for p in ob.data.polygons:
                p.use_smooth = True
            pair.append(ob.data)
            bpy.data.objects.remove(ob)
        pines.append(pair)
    count = {}
    for i, t in enumerate(trees):
        x, y, h, r, g = t[:5]
        note = t[5] if len(t) > 5 else None                 # a kind noted from street photos beats the guess from the LiDAR shape
        rgb = photo(x, y, r) if photo else None             # (read where the LiDAR top is, before the trunk moves off the road)
        rot = ((x * 12.9898 + y * 78.233) % 6.2832)
        verge = False
        if R is not None:                                   # a LiDAR top over the carriageway is a crown leaning out: the trunk is on the verge
            d, hd, side, half, fx, fy = R.near(x, y)
            verge = d < half + 5.0
            if d < half + 0.6:
                x, y = fx - math.sin(hd) * side * (half + 1.1), fy + math.cos(hd) * side * (half + 1.1)
        z = (g if far else G.z(x, y)) - 0.05
        if note == "pine":
            kind = "pine"
            parts = [(m, (r, r, h)) for m in pines[(int(x * 3) * 73856093 ^ int(y * 3) * 19349663) % VARIANTS]]
        else:
            kind = SP.choose(t[0], t[1], h, r, g, verge, rgb, note)
            mr, mh = SP.SIZE[kind]
            if "palm" in kind:
                r = min(max(r, mr * 0.8), mr * 1.3)         # fronds keep their real length however thin the LiDAR reads them
            parts = [(painted[kind], (r / mr, r / mr, h / mh))]
        for data, sc in parts:
            ob = bpy.data.objects.new("street_tree%s.%05d" % ("_far" if far else "", i), data)
            ob.location, ob.rotation_euler, ob.scale = (x, y, z), (0, 0, rot), sc
            ob.color = SP.tint(rgb, kind.endswith("bloom"))
            col.objects.link(ob)
        count[kind] = count.get(kind, 0) + 1
    return count
