"""Which tree stands where, and the painted model of it (John, 24 Dec: "use the appropriate trees from the models we
developed in the painted section").

The shapes are the game's own painted trees, assets/nature/trees.glb (tools/blender/trees.py): Moreton Bay fig,
jacaranda, poinciana, spotted gum, paperbark, tuckeroo, river she-oak, cabbage and foxtail palm, mangrove and
bottlebrush. Nobody has listed the species of every tree in Brisbane, so each LiDAR tree takes the species that fits
what is measured there:
  its shape    top height and crown radius (features.json.gz "trees") against the real tree's
  its colour   the crown in the council's 2022 aerial: figs and tuckeroos dark, poincianas a bright yellow green, gums,
               paperbarks and she-oaks a grey green; purple or scarlet only where the photo shows the tree in flower
  its place    mangroves and she-oaks at the water's edge, the council's street species (dataset street-tree-species,
               CC BY 4.0: tuckeroo, poinciana, jacaranda, paperbark) on the verges, no fig on a footpath
A species or shape noted from a street photo ('trees' notes, street_frontage.tree_kinds) beats all of that. The leaves
then lean towards the crown's own colour in the photo, so a row of one species is not one flat green.
"""
import math
import os
import random

import layout as L
import common as C

GLB = os.path.join(L.REPO, "assets", "nature", "trees.glb")
LEAVES = os.path.join(L.REPO, "assets", "nature", "leaves.png")
PHOTO_PX = 4000                                             # the 1 km aerial read at 25 cm a pixel
USUAL = (70.0, 73.0, 53.0)                                  # the usual crown colour in that photo (median of 1,524 in West End)

# name: (mesh, crown radius m, height m) are measured from the mesh; here: usual height range, how dark (-1) to bright (1)
# and how grey (0) to green (1) the crown reads from the air, and the extra cost on a verge / away from water / at the water
KINDS = {
    "fig": dict(mesh="Fig", h=(9, 24), light=-0.6, green=0.55, verge=0.9, dry=0.0, wet=0.4),
    "jacaranda": dict(mesh="Jacaranda", h=(7, 15), light=0.35, green=0.6, verge=0.05, dry=0.2, wet=0.8),
    "poinciana": dict(mesh="Poinciana", h=(4, 11), light=0.5, green=0.85, verge=0.0, dry=0.0, wet=0.8),
    "gum": dict(mesh="Gum", h=(13, 34), light=0.0, green=0.15, verge=0.25, dry=0.0, wet=0.2),
    "paperbark": dict(mesh="Paperbark", h=(6, 15), light=0.0, green=0.3, verge=0.0, dry=0.1, wet=0.0),
    "tuckeroo": dict(mesh="Tuckeroo", h=(3, 11), light=-0.3, green=0.6, verge=-0.1, dry=0.0, wet=0.2),
    "sheoak": dict(mesh="SheOak", h=(8, 20), light=-0.1, green=0.1, verge=0.8, dry=0.7, wet=0.0),
    "mangrove": dict(mesh="Mangrove", h=(2, 8), light=-0.2, green=0.4, verge=3.0, dry=3.0, wet=-0.6),
    "bottlebrush": dict(mesh="Bottlebrush", h=(1.5, 4.5), light=0.0, green=0.35, verge=0.0, dry=0.0, wet=0.4),
    "cabbage_palm": dict(mesh="CabbagePalm", h=(8, 26), palm=True),
    "foxtail_palm": dict(mesh="FoxtailPalm", h=(4, 11), palm=True),
}
SHAPE = {"spread": ("fig", "poinciana", "jacaranda"), "round": ("fig", "tuckeroo", "jacaranda", "paperbark"),
         "tall": ("gum", "paperbark", "sheoak"), "small": ("tuckeroo", "bottlebrush")}          # a note that names a shape only
LEAFY = {"fig", "fig_dark", "jacaranda", "jacaranda_leaf", "poinciana", "poinciana_red", "gum_leaf", "paperbark_leaf", "tuckeroo",
         "sheoak", "palm", "foxtail", "mangrove", "bottlebrush_leaf", "crownshaft"}
SIZE = {}
_made = {}


def names():
    return set(KINDS) | {"jacaranda_bloom", "poinciana_bloom"}


class Photo:
    """The crown's colour in the council's 2022 aerial."""

    def __init__(self, folder):
        self.folder, self.im = folder, {}

    def __call__(self, x, y, r):
        import numpy as np
        e, n = x + L.ORIGIN_MGA56[0], y + L.ORIGIN_MGA56[1]
        k = (int(e // 1000), int(n // 1000))
        if k not in self.im:
            f = os.path.join(self.folder, "%d_%d.jpg" % k)
            if os.path.exists(f):
                from PIL import Image
                Image.MAX_IMAGE_PIXELS = None
                im = Image.open(f)
                im.draft("RGB", (PHOTO_PX, PHOTO_PX))
                self.im[k] = np.asarray(im.convert("RGB").resize((PHOTO_PX, PHOTO_PX)))
            else:
                self.im[k] = None
        a = self.im[k]
        if a is None:
            return None
        m = PHOTO_PX / 1000.0
        j, i, q = int((e - k[0] * 1000) * m), int((k[1] * 1000 + 1000 - n) * m), max(2, int(r * 0.65 * m))
        c = a[max(0, i - q):i + q, max(0, j - q):j + q].reshape(-1, 3).astype(float)
        c = c[(c.sum(1) > 75) & (c.sum(1) < 540)]                  # neither deep shadow nor a roof or paving showing through
        return tuple(np.median(c, 0)) if len(c) > 8 else None


def choose(x, y, h, r, g, verge, rgb, note=None):
    """The species for one tree. The same tree gets the same answer in every render."""
    rnd = random.Random(int(x * 10) * 73856093 ^ int(y * 10) * 19349663)
    if note in names():
        return note
    k = r / max(h, 1.0)
    if note == "palm" or (note is None and h >= 7.5 and k < 0.22):
        return "foxtail_palm" if h < 10 else "cabbage_palm"
    wet = g < 2.2                                                 # m AHD: the tide's edge
    light = green = None
    if rgb:
        light = max(-1.0, min(1.0, (sum(rgb) / 3 - sum(USUAL) / 3) / 30.0))
        green = max(0.0, min(1.0, (2 * rgb[1] - rgb[0] - rgb[2]) / 38.0))
        if r > 2.2 and rgb[2] - rgb[1] > 9 and rgb[0] - rgb[1] > 3:
            return "jacaranda_bloom"
        if r > 2.5 and rgb[0] - rgb[1] > 28 and rgb[1] - rgb[2] < 25:
            return "poinciana_bloom"
    best = None
    for name, s in KINDS.items():
        if s.get("palm") or (note in SHAPE and name not in SHAPE[note]):
            continue
        mr, mh = SIZE.get(name, (4.0, 8.0))
        cost = 1.5 * abs(math.log(max(k, 0.05) / (mr / mh)))                   # how far the model would be stretched
        cost += 0.35 * max(0.0, s["h"][0] - h) + 0.25 * max(0.0, h - s["h"][1])
        cost += (s["verge"] if verge else 0.0) + (s["wet"] if wet else s["dry"])
        if light is not None:
            cost += 0.6 * abs(light - s["light"]) + 0.8 * abs(green - s["green"])
        cost += rnd.uniform(0.0, 0.45)                              # the rest is chance: neighbours are not clones
        if best is None or cost < best[0]:
            best = (cost, name)
    return best[1]


def _leaf_nodes(nt, rgb, leafy):
    """Painted colour x the model's own shading x the crown's tint; the leaf cards are cut out of leaves.png."""
    import bpy
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = 0.95
    bs.inputs["Specular IOR Level"].default_value = 0.05
    ao = nt.nodes.new("ShaderNodeVertexColor")
    ao.layer_name = "Color"

    def mul(a, b):
        m = nt.nodes.new("ShaderNodeMix")
        m.data_type, m.blend_type = "RGBA", "MULTIPLY"
        m.inputs[0].default_value = 1.0
        for sock, v in ((6, a), (7, b)):
            if hasattr(v, "links") or hasattr(v, "is_linked"):
                nt.links.new(v, m.inputs[sock])
            else:
                m.inputs[sock].default_value = (*v, 1.0)
        return m.outputs[2]
    out = mul(rgb, ao.outputs["Color"])
    if leafy:
        info = nt.nodes.new("ShaderNodeObjectInfo")
        out = mul(out, info.outputs["Color"])
        im = bpy.data.images.get("tree_leaves") or bpy.data.images.load(LEAVES)
        im.name = "tree_leaves"
        im.colorspace_settings.name = "Non-Color"
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image, tex.extension = im, "EXTEND"
        uv = nt.nodes.new("ShaderNodeUVMap")
        nt.links.new(uv.outputs["UV"], tex.inputs["Vector"])
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(uv.outputs["UV"], sep.inputs["Vector"])

        def math_(op, a, b):
            m = nt.nodes.new("ShaderNodeMath")
            m.operation = op
            for i, v in enumerate((a, b)):
                if isinstance(v, (int, float)):
                    m.inputs[i].default_value = v
                else:
                    nt.links.new(v, m.inputs[i])
            return m.outputs[0]
        lump = math_("LESS_THAN", sep.outputs["X"], 0.0)            # the solid lump under the cards has uv -1
        card = math_("GREATER_THAN", tex.outputs["Alpha"], 0.4)
        nt.links.new(math_("MAXIMUM", lump, card), bs.inputs["Alpha"])
        sh = math_("ADD", math_("MULTIPLY", tex.outputs["Color"], 0.95), 0.55)      # each leaf's own light and dark
        grey = nt.nodes.new("ShaderNodeCombineColor")
        k = math_("MAXIMUM", math_("MULTIPLY", lump, 0.8), math_("MULTIPLY", sh, math_("SUBTRACT", 1.0, lump)))
        for i in range(3):
            nt.links.new(k, grey.inputs[i])
        out = mul(out, grey.outputs[0])
        trans = nt.nodes.new("ShaderNodeBsdfTranslucent")           # sun through the leaves
        nt.links.new(out, trans.inputs["Color"])
        clear = nt.nodes.new("ShaderNodeBsdfTransparent")
        cut = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(bs.inputs["Alpha"].links[0].from_socket, cut.inputs[0])
        nt.links.new(clear.outputs[0], cut.inputs[1])
        nt.links.new(trans.outputs[0], cut.inputs[2])
        mix = nt.nodes.new("ShaderNodeMixShader")
        mix.inputs[0].default_value = 0.22
        nt.links.new(bs.outputs[0], mix.inputs[1])
        nt.links.new(cut.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    nt.links.new(out, bs.inputs["Base Color"])


def palette():
    """The painted trees' colours, read from the file that builds them (no second copy to drift)."""
    import ast
    src = open(os.path.join(L.REPO, "tools", "blender", "trees.py"), encoding="utf-8").read()
    for node in ast.parse(src).body:
        if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") == "PALETTE":
            return ast.literal_eval(node.value)
    return {}


def meshes(bpy, far=False):
    """{species: mesh}, z up, foot at the origin, in real metres. far: the lighter `<Name>Mid` model where there is one."""
    if not _made:
        _made[False] = _load(bpy, "")
        _made[True] = {**_made[False], **_load(bpy, "Mid")}
    return _made[far]


def _load(bpy, suffix):
    before = set(bpy.data.objects)
    mats = set(bpy.data.materials)
    bpy.ops.import_scene.gltf(filepath=GLB)
    new = [o for o in bpy.data.objects if o not in before]
    pal = palette()
    made = {m.name[len("street_tree_"):]: m for m in bpy.data.materials if m.name.startswith("street_tree_") and m.use_nodes}

    def material(slot, plain=False):
        key = slot.split(".")[0]
        if key == "jacaranda" and plain:                            # out of flower it is all leaf
            key = "jacaranda_leaf"
        if key not in made:
            m = bpy.data.materials.new("street_tree_" + key)
            m.use_nodes = True
            hx = pal.get(key, "5f8a48")
            rgb = tuple((int(hx[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4))
            m.diffuse_color = (*rgb, 1)
            _leaf_nodes(m.node_tree, rgb, key in LEAFY)
            made[key] = m
        return made[key]
    out = {}
    want = {s["mesh"] + suffix: n for n, s in KINDS.items()}
    want["PoincianaBloom" + suffix] = "poinciana_bloom"
    for o in new:
        name = o.name.split(".")[0]
        if o.type != "MESH" or name not in want:
            continue
        me = o.data
        me.transform(o.matrix_world)
        xs = [abs(v.co.x) for v in me.vertices] + [abs(v.co.y) for v in me.vertices]
        SIZE[want[name]] = (sorted(xs)[int(len(xs) * 0.985)], max(v.co.z for v in me.vertices))
        me.use_fake_user = True
        out[want[name]] = me
        if name == "Jacaranda" + suffix:
            green = me.copy()
            fallen = [i for i, m in enumerate(green.materials) if m.name.startswith("jacaranda_fallen")]
            import bmesh
            bm = bmesh.new()
            bm.from_mesh(green)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in fallen], context="FACES")
            bm.to_mesh(green)
            bm.free()
            for i, m in enumerate(green.materials):
                green.materials[i] = material(m.name, plain=True)
            out["jacaranda"] = green
            out["jacaranda_bloom"] = me
        for i, m in enumerate(me.materials):
            me.materials[i] = material(m.name)
    SIZE["jacaranda_bloom"] = SIZE["jacaranda"]
    for o in new:
        bpy.data.objects.remove(o)
    for m in set(bpy.data.materials) - mats - set(made.values()):
        if m.users == 0:
            bpy.data.materials.remove(m)
    return out


def tint(rgb, bloom=False):
    """How far this crown's colour in the photo sits from the usual one, kept within bounds."""
    if rgb is None or bloom:
        return (1.0, 1.0, 1.0, 1.0)
    return tuple(max(0.72, min(1.4, (c / u) ** 0.8)) for c, u in zip(rgb, USUAL)) + (1.0,)
