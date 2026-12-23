## Lighter copies for far off: the same multimesh (or lone model) again with a
## simpler mesh, shown past a distance from the camera instead of the full one.
## The light models are the `<Name>Mid` and `<Name>Low` in the model files
## (tools/blender/kit.py lower(), tools/blender/trees.py).
extends RefCounted

## Shows `mi` only up to the first level's distance and adds a copy for each
## level past it. `levels` is [[mesh, from (m)], ...] in order; ones with no
## mesh are left out. Distances are from the camera to the middle of `mi`.
static func levels(mi: GeometryInstance3D, lighter: Array) -> Array:
	var out: Array = []
	var end := mi.visibility_range_end
	var last := mi
	for lv in lighter:
		if lv[0] == null:
			continue
		var c: GeometryInstance3D
		if mi is MultiMeshInstance3D:
			c = MultiMeshInstance3D.new()
			(c as MultiMeshInstance3D).multimesh = _same_places((mi as MultiMeshInstance3D).multimesh, lv[0])
		else:
			c = MeshInstance3D.new()
			(c as MeshInstance3D).mesh = lv[0]
		c.name = "%s_%d" % [mi.name, int(lv[1])]
		c.cast_shadow = mi.cast_shadow
		# (one box for all of them, or the levels would swap at slightly
		# different distances and leave a gap)
		c.custom_aabb = mi.get_aabb()
		c.visibility_range_begin = lv[1]
		c.visibility_range_end = end
		last.visibility_range_end = lv[1]
		last = c
		c.set_meta("lighter", true)
		out.append(c)
	mi.set_meta("copies", out.map(func(x: GeometryInstance3D) -> Variant:
		return (x as MultiMeshInstance3D).multimesh if x is MultiMeshInstance3D else null))
	return out

## `mesh` at every place, colour and custom value `from` has. (Not duplicate():
## a headless run keeps no instance buffer, and copying the empty one errors.)
static func _same_places(from: MultiMesh, mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = from.transform_format
	mm.use_colors = from.use_colors
	mm.use_custom_data = from.use_custom_data
	mm.mesh = mesh
	mm.instance_count = from.instance_count
	mm.visible_instance_count = from.visible_instance_count
	var places := from.buffer
	if not places.is_empty():
		mm.buffer = places
	return mm

## Moves instance `i` in every one of `mms`: a multimesh and its lighter
## copies (the "copies" meta levels() leaves on it).
static func move(mms: Array, i: int, xf: Transform3D) -> void:
	for mm: MultiMesh in mms:
		mm.set_instance_transform(i, xf)
