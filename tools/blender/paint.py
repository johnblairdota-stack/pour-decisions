"""Bakes a painted surface for every model in a file into one shared texture,
<file>_paint.webp beside the glb. The game keeps its own colours (factory.gd
paints by material name, so a hat or a hi-vis can be any colour) and this
goes over them (toon.gdshader paint_tex):

  R  the brushwork: flat strokes, lighter and darker, 0.5 for none, with the
     hollows and corners darkened
  G  grime: dust and mud up from the ground, dirt lodged in the corners,
     runs down the sides
  B  wear: paint rubbed off along the edges, and the odd chip

Call bake(path) after the meshes are built and before export_glb().
"""
import math
import time

import bpy
import numpy as np
from PIL import Image


def _nodes(mud, scale):
	"""One emission material holding the three channels, all from the spot's
	own position, so neighbours in the same file don't repeat."""
	m = bpy.data.materials.new("PaintBake")
	m.use_nodes = True
	t = m.node_tree
	t.nodes.clear()
	L = t.links.new

	def add(kind, **inputs):
		n = t.nodes.new(kind)
		for k, v in inputs.items():
			s = n.inputs[k]
			if isinstance(v, bpy.types.NodeSocket):
				L(v, s)
			else:
				s.default_value = v
		return n

	def op(o, a, b=0.0, clamp=False):
		n = t.nodes.new("ShaderNodeMath")
		n.operation = o
		n.use_clamp = clamp
		for i, v in enumerate((a, b)):
			if isinstance(v, bpy.types.NodeSocket):
				L(v, n.inputs[i])
			else:
				n.inputs[i].default_value = v
		return n.outputs[0]

	def step(v, a, b):
		n = t.nodes.new("ShaderNodeMapRange")
		n.interpolation_type = "SMOOTHSTEP"
		L(v, n.inputs["Value"])
		n.inputs["From Min"].default_value = a
		n.inputs["From Max"].default_value = b
		return n.outputs["Result"]

	tc = t.nodes.new("ShaderNodeTexCoord")
	pos = tc.outputs["Object"]
	geo = t.nodes.new("ShaderNodeNewGeometry")
	sep = t.nodes.new("ShaderNodeSeparateXYZ")
	L(geo.outputs["Position"], sep.inputs[0])
	lift = t.nodes.new("ShaderNodeValue")
	lift.name = "Lift"
	height = op("ADD", sep.outputs["Z"], lift.outputs[0])

	def noise(sc, detail=3.0, rough=0.55, vec=None):
		n = add("ShaderNodeTexNoise", Scale=sc * scale, Detail=detail, Roughness=rough)
		L(vec or pos, n.inputs["Vector"])
		return n

	def strokes(sc, stretch, turn):
		"""Flat daubs with ragged sides: stretched cells, pushed about by noise."""
		mp = t.nodes.new("ShaderNodeMapping")
		L(pos, mp.inputs["Vector"])
		mp.inputs["Rotation"].default_value = turn
		mp.inputs["Scale"].default_value = stretch
		w = noise(sc * 1.3, 4.0, 0.6)
		mix = t.nodes.new("ShaderNodeVectorMath")
		mix.operation = "MULTIPLY_ADD"
		L(w.outputs["Color"], mix.inputs[0])
		mix.inputs[1].default_value = (0.5 / (sc * scale),) * 3
		L(mp.outputs[0], mix.inputs[2])
		v = add("ShaderNodeTexVoronoi", Scale=sc * scale)
		L(mix.outputs[0], v.inputs["Vector"])
		s = t.nodes.new("ShaderNodeSeparateColor")
		L(v.outputs["Color"], s.inputs[0])
		return s.outputs[0]

	big = strokes(1.5, (1.0, 0.45, 1.7), (0.5, 0.3, 0.4))
	mid = strokes(4.2, (1.6, 0.6, 0.8), (0.2, 0.9, 1.1))
	fine = noise(26, 4.0, 0.7).outputs["Fac"]
	ao = t.nodes.new("ShaderNodeAmbientOcclusion")
	ao.samples = 12
	ao.inputs["Distance"].default_value = 0.35
	hollow = op("SUBTRACT", 1.0, ao.outputs["AO"])
	brush = op("ADD", op("MULTIPLY", big, 0.46), op("ADD", op("MULTIPLY", mid, 0.40), op("MULTIPLY", fine, 0.14)))
	r = op("SUBTRACT", brush, op("MULTIPLY", hollow, 0.3), True)

	# Grime: up from the ground, in the corners, and in runs down the sides
	patch = noise(2.2, 6.0, 0.62).outputs["Fac"]
	low = op("SUBTRACT", 1.0, step(height, 0.1, mud)) if mud > 0.0 else 0.0
	run = t.nodes.new("ShaderNodeMapping")
	L(pos, run.inputs["Vector"])
	run.inputs["Scale"].default_value = (1.0, 1.0, 0.06)
	streak = step(noise(9, 3.0, 0.6, run.outputs[0]).outputs["Fac"], 0.56, 0.72)
	g = op("MULTIPLY", low, step(patch, 0.32, 0.66)) if mud > 0.0 else op("MULTIPLY", patch, 0.0)
	g = op("MAXIMUM", g, op("MULTIPLY", step(hollow, 0.3, 0.85), op("MULTIPLY", step(patch, 0.3, 0.6), 0.8)))
	g = op("MAXIMUM", g, op("MULTIPLY", op("MULTIPLY", streak, step(patch, 0.42, 0.62)), 0.38), True)

	# Wear: the bevel node's normal leaves the face's own near a hard edge
	bev = t.nodes.new("ShaderNodeBevel")
	bev.samples = 8
	bev.inputs["Radius"].default_value = 0.03 / scale
	dot = t.nodes.new("ShaderNodeVectorMath")
	dot.operation = "DOT_PRODUCT"
	L(bev.outputs[0], dot.inputs[0])
	L(geo.outputs["Normal"], dot.inputs[1])
	edge = step(op("SUBTRACT", 1.0, dot.outputs["Value"]), 0.01, 0.10)
	outer = step(ao.outputs["AO"], 0.55, 0.85)
	rub = step(noise(7, 5.0, 0.7).outputs["Fac"], 0.44, 0.6)
	chip = step(noise(11, 6.0, 0.72).outputs["Fac"], 0.715, 0.735)
	b = op("MAXIMUM", op("MULTIPLY", op("MULTIPLY", edge, rub), outer), op("MULTIPLY", chip, 0.7), True)

	c = add("ShaderNodeCombineColor", Red=r, Green=g, Blue=b)
	em = t.nodes.new("ShaderNodeEmission")
	L(c.outputs[0], em.inputs["Color"])
	out = t.nodes.new("ShaderNodeOutputMaterial")
	L(em.outputs[0], out.inputs["Surface"])
	return m


def unwrap(meshes, margin):
	"""Every mesh in the file onto one sheet, no overlaps, at one scale (times
	a part's own o["texels"])."""
	for o in bpy.context.scene.objects:
		o.select_set(False)
	for o in meshes:
		o.hide_set(False)
		o.select_set(True)
		if not o.data.uv_layers:
			o.data.uv_layers.new(name="paint")
	bpy.context.view_layer.objects.active = meshes[0]
	bpy.ops.object.mode_set(mode="EDIT")
	bpy.ops.mesh.select_all(action="SELECT")
	bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, scale_to_bounds=False)
	bpy.ops.uv.select_all(action="SELECT")
	bpy.ops.uv.average_islands_scale()
	bpy.ops.object.mode_set(mode="OBJECT")
	for o in meshes:
		k = o.get("texels", 1.0)
		if k != 1.0:
			# (more of the sheet for small things seen close, less for long runs of the same)
			uv = o.data.uv_layers.active.data
			xy = np.empty(len(uv) * 2, dtype=np.float32)
			uv.foreach_get("uv", xy)
			uv.foreach_set("uv", xy * k)
	bpy.ops.object.mode_set(mode="EDIT")
	bpy.ops.mesh.select_all(action="SELECT")
	bpy.ops.uv.select_all(action="SELECT")
	bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=margin, shape_method="AABB")
	bpy.ops.object.mode_set(mode="OBJECT")


def bake(path, px=2048, mud=1.3, scale=1.0, samples=6, objects=None):
	"""`mud` is how high (m) the splash reaches, 0 for things that hang in the
	air (a part modelled round its own origin says how high it really sits: o["lift"]);
	`scale` above 1 for small things (finer strokes, thinner edges)."""
	t0 = time.time()
	sc = bpy.context.scene
	meshes = [o for o in (objects or sc.objects) if o.type == "MESH" and len(o.data.polygons)]
	unwrap(meshes, 2.0 / px)
	img = bpy.data.images.new("paint", px, px, alpha=False)
	img.colorspace_settings.name = "Non-Color"
	img.generated_color = (0.5, 0.0, 0.0, 1.0)
	mat = _nodes(mud, scale)
	node = mat.node_tree.nodes.new("ShaderNodeTexImage")
	node.image = img
	mat.node_tree.nodes.active = node
	sc.render.engine = "CYCLES"
	sc.cycles.device = "CPU"
	sc.cycles.samples = samples
	sc.cycles.use_denoising = False
	sc.render.bake.margin = 3
	kept = {o: (list(o.data.materials), o.hide_render) for o in meshes}
	for o in meshes:
		o.hide_render = True
	for o in meshes:
		mat.node_tree.nodes["Lift"].outputs[0].default_value = o.get("lift", 0.0)
		idx = [p.material_index for p in o.data.polygons]
		for i in range(len(o.data.materials)):
			o.data.materials[i] = mat
		o.hide_render = False
		for x in sc.objects:
			x.select_set(x is o)
		bpy.context.view_layer.objects.active = o
		bpy.ops.object.bake(type="EMIT", use_clear=False)
		o.hide_render = True
		for i, m in enumerate(kept[o][0]):
			o.data.materials[i] = m
		o.data.polygons.foreach_set("material_index", idx)
	for o in meshes:
		o.hide_render = kept[o][1]
	raw = np.empty(px * px * 4, dtype=np.float32)
	img.pixels.foreach_get(raw)
	rgb = (np.clip(raw.reshape(px, px, 4)[::-1, :, :3], 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
	Image.fromarray(rgb).save(path, quality=88, method=6)
	print("  paint: %d meshes on %d px in %.0f s, %s" % (len(meshes), px, time.time() - t0, path))
