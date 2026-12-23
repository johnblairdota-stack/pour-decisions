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
			var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh.duplicate()
			mm.mesh = lv[0]
			(c as MultiMeshInstance3D).multimesh = mm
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

## Moves instance `i` in every one of `mms`: a multimesh and its lighter
## copies (the "copies" meta levels() leaves on it).
static func move(mms: Array, i: int, xf: Transform3D) -> void:
	for mm: MultiMesh in mms:
		mm.set_instance_transform(i, xf)
