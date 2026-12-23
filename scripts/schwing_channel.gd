## The two channels down the Schwing octagonal mast, on opposite flats, the whole length of it (John, 23 Dec
## 2026: "two opposing channels that run the length of the mast, there are many holes in these channels we
## use as lifting points"). Each is a pair of flanges stood up off the flat with a row of holes through
## both, one every climbing stroke, and cross plates tying them, as on Schwing's drawing of the 6 m length.
## NOT published: the channel's width and depth, and the holes' size. WIDE, DEEP and HOLE are estimates.
extends RefCounted

const RS850 := preload("res://scripts/rs850.gd")
const F := preload("res://scripts/factory.gd")

const WIDE := 0.28            # m between the flanges' middles (the frame's guide rollers run inside it)
const DEEP := 0.10            # m the flanges stand off the flat
const THICK := 0.024
const HOLE := 0.034           # m: a hole's radius (a bit fat, to read on a TV)

## Both channels on `col`, from y0 to y1, the holes one every `pitch` from y0 + `first`. `half`: the
## middle of the mast to its flats; they go on the +z and -z ones.
static func build(col: Node3D, half: float, y0: float, y1: float, pitch: float, first: float, white: Material, dark: Material) -> void:
	var run := y1 - y0
	if run < 0.2:
		return
	var steel: Array = []
	var holes := SurfaceTool.new()
	holes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			steel.append(RS850._box(Vector3(THICK, run, DEEP + 0.02), Vector3(sx * WIDE * 0.5, y0 + run * 0.5, sz * (half + DEEP * 0.5 - 0.01))))
		var y := y0 + first
		var k := 0
		while y < y1 - 0.12:
			for sx in [-1.0, 1.0]:
				var x: float = sx * WIDE * 0.5
				for face in [-1.0, 1.0]:
					_dot(holes, Vector3(x + face * (THICK * 0.5 + 0.002), y, sz * (half + DEEP * 0.56)), face)
					any = true
			# (a pair of cross plates every fourth hole, about three to a 6 m length)
			if k % 4 == 2:
				for dy in [pitch * 0.5 - 0.05, pitch * 0.5 + 0.05]:
					if y + dy < y1 - 0.05:
						steel.append(RS850._box(Vector3(WIDE, 0.018, DEEP * 0.7), Vector3(0, y + dy, sz * (half + DEEP * 0.35))))
			y += pitch
			k += 1
	col.add_child(RS850.merged(steel, white))
	if any:
		var mi := MeshInstance3D.new()
		mi.mesh = holes.commit()
		mi.material_override = dark
		col.add_child(mi)

## A hole: a dark eight-sided spot on a flange, facing along x (`face` +1 or -1).
static func _dot(st: SurfaceTool, at: Vector3, face: float) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		RS850._tri(st, at, at + Vector3(0, cos(a), sin(a)) * HOLE, at + Vector3(0, cos(b), sin(b)) * HOLE, Vector3(face, 0, 0))
