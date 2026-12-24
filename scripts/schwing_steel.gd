## The steelwork of the Schwing SPB's octagonal mast, copied from the real one (24 Dec 2026):
##   - Schwing's drawing and photos (schwing.com, "SPB Mounting Options"; the SPB 28-37 brochure);
##   - Ramcrete's SPB 30 data sheet, with Schwing's drawings of the 6 m length, the top section, the cross
##     frame, the floor frame, the wedges and the climbing cylinders.
## What they show: a plain eight-sided tube. The lengths meet end to end with no flange standing out: at
## each corner is a pair of long sleeves for two M36 bolts, with a tapered gusset behind it. Down two
## opposite faces, the whole way, runs one flat bar on edge, the climbing rail, with 12 holes to a 6 m
## length. The lifting arms and the supporting pins go through those holes. Another face has three pairs
## of cross plates a length, which the ladder and pipe holders bolt to.
## Sizes: the brochure photo of the climb, scaled on the holes (480 mm apart) and the sleeves (M36 x 360),
## gives about 0.75 m across the flats and a rail standing about 80 mm off. They are not published.
## The real holders are on the face next to a rail. Ours are square to the rails, where the line goes up.
extends RefCounted

const F := preload("res://scripts/factory.gd")
const RS850 := preload("res://scripts/rs850.gd")

const RAIL := 0.085           # m the climbing rail stands off its flat
const RAIL_T := 0.028         # ...and how thick it is
const HOLE := 0.03            # m: a hole's radius (the real one's about 22 mm: a bit fat, to read on a TV)
const FIRST := 0.36           # m from a length's foot to its first hole
const SLEEVE := 0.16          # m: a bolt sleeve, one each side of the joint
const SLEEVE_R := 0.042
const TOP_DROP := 0.55        # m the top section's foot is under the height the boom's levels are set from
const SLEEVE_OUT := 0.03      # m its middle is outside the corner

## The octagon's corners, `across` its flats, flats facing x and z, as (x, z).
static func corners(across: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 8:
		out.append(Vector2.from_angle(PI / 8.0 + i * PI / 4.0) * across * 0.5 / cos(PI / 8.0))
	return out

## The tube from y0 to y1, its climbing rails (on the +z and -z flats), the holders' cross plates (on +x)
## and the joints at `ys`, with the bare sleeves at both ends. `topped`: the top section's on, so the top
## sleeves are down where its foot is, with their bolts in.
static func tube(col: Node3D, across: float, y0: float, y1: float, ys: Array, pitch: float, white: Material, dark: Material, topped := false) -> void:
	var run := y1 - y0
	var body := RS850.prism(corners(across), run, white)
	body.position.y = y0
	col.add_child(body)
	var h := across * 0.5
	var steel: Array = []
	var rail := run - (TOP_DROP if topped else 0.0)
	for s in [-1.0, 1.0]:
		steel.append(RS850._box(Vector3(RAIL_T, rail, RAIL + 0.02), Vector3(0, y0 + rail * 0.5, s * (h + RAIL * 0.5 - 0.01))))
	var bolts: Array = []
	var spots := SurfaceTool.new()
	spots.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (each length's own holes and cross plates, from its foot)
	var feet: Array = ys.duplicate()
	feet.append(y0)
	feet.sort()
	for k in feet.size():
		var foot: float = feet[k]
		var top: float = feet[k + 1] if k + 1 < feet.size() else y1 - (TOP_DROP if topped else 0.0)
		var y := foot + FIRST
		while y < top - 0.2:
			for s in [-1.0, 1.0]:
				for face in [-1.0, 1.0]:
					_spot(spots, Vector3(face * (RAIL_T * 0.5 + 0.002), y, s * (h + RAIL * 0.55)), face)
			y += pitch
		y = foot + 1.0
		while y < top - 0.4:
			for dy in [-0.05, 0.05]:
				steel.append(RS850._box(Vector3(0.05, 0.014, across * 0.4), Vector3(h + 0.015, y + dy, 0)))
			y += 2.0
	for y in ys:
		_joint(steel, bolts, across, y, true, true)
		# (the seam)
		var seam := RS850.prism(corners(across + 0.004), 0.012, dark, false)
		seam.position.y = y - 0.006
		col.add_child(seam)
	_joint(steel, [], across, y0, true, false)
	_joint(steel, bolts, across, y1 - (TOP_DROP if topped else 0.0), topped, true)
	col.add_child(RS850.merged(steel, white))
	if not bolts.is_empty():
		col.add_child(RS850.merged(bolts, F.color_mat(Color("8d9196"))))
	if run > FIRST + 0.2:
		var mi := MeshInstance3D.new()
		mi.mesh = spots.commit()
		mi.material_override = dark
		col.add_child(mi)

## One end's paired sleeves round the eight corners at height `y`, on the length over it (`up`) and the
## one under it (`down`), each pair with its gusset. The bolts go in `bolts` where both are there.
static func _joint(steel: Array, bolts: Array, across: float, y: float, up: bool, down: bool) -> void:
	var r := across * 0.5 / cos(PI / 8.0)
	for i in 8:
		var a := PI / 8.0 + i * PI / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		for s in ([1.0] if up else []) + ([-1.0] if down else []):
			var mid: float = y + s * (SLEEVE * 0.5 + 0.004)
			for t in [-1.0, 1.0]:
				steel.append(RS850._disc(SLEEVE_R, SLEEVE, out * (r + SLEEVE_OUT) + side * t * SLEEVE_R * 1.12 + Vector3(0, mid, 0), Vector3.ZERO, 8))
			var web := RS850._box(Vector3(SLEEVE_OUT + 0.05, SLEEVE, SLEEVE_R * 2.6), Vector3.ZERO)
			web[1] = Transform3D(Basis(Vector3.UP, -a), out * (r - 0.012) + Vector3(0, mid, 0))
			steel.append(web)
			steel.append([_gusset(s), Transform3D(Basis(Vector3.UP, -a), out * (r - 0.02) + Vector3(0, y + s * SLEEVE, 0))])
		if up and down:
			for t in [-1.0, 1.0]:
				for s in [-1.0, 1.0]:
					bolts.append(RS850._disc(0.031, 0.04, out * (r + SLEEVE_OUT) + side * t * SLEEVE_R * 1.12 + Vector3(0, y + s * (SLEEVE + 0.024), 0), Vector3.ZERO, 6))

## The tapered plate behind a pair of sleeves, dying into the corner (+x is out, `s` up or down).
static func _gusset(s: float) -> Mesh:
	var m := PrismMesh.new()
	m.size = Vector3(0.2, 0.09, 0.02)
	m.left_to_right = 0.0
	# (stood along the mast: its long side on the corner, its deep end on the sleeves)
	var st := SurfaceTool.new()
	var b := Basis(Vector3(0, s, 0), Vector3(1, 0, 0), Vector3(0, 0, -s))
	st.append_from(m, 0, Transform3D(b, Vector3(0.045, s * 0.1, 0)))
	return st.commit()

## A hole: a dark spot on the rail's side, facing along x (`face` +1 or -1).
static func _spot(st: SurfaceTool, at: Vector3, face: float) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		RS850._tri(st, at, at + Vector3(0, cos(a), sin(a)) * HOLE, at + Vector3(0, cos(b), sin(b)) * HOLE, Vector3(face, 0, 0))

## The open end of a length at `y`: the end ring with the round hole through it.
static func end_ring(across: float, y: float, up: bool, white: Material, dark: Material) -> Node3D:
	var n := Node3D.new()
	var s := 1.0 if up else -1.0
	n.add_child(F.cylinder(across * 0.37, 0.004, dark, Vector3(0, y + s * 0.004, 0), 20))
	var rim := TorusMesh.new()
	rim.inner_radius = across * 0.355
	rim.outer_radius = across * 0.385
	rim.rings = 20
	rim.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = rim
	mi.material_override = white
	mi.position.y = y + s * 0.004
	n.add_child(mi)
	return n

## An M24 lifting eye nut (Schwing's packing list), its foot at y 0: a round ring on a collar.
static func lifting_eye(mat: Material) -> Node3D:
	var n := Node3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.045
	ring.outer_radius = 0.09
	ring.rings = 20
	ring.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = ring
	mi.material_override = mat
	mi.position.y = 0.12
	mi.rotation.x = PI * 0.5
	n.add_child(mi)
	n.add_child(F.cylinder(0.05, 0.05, mat, Vector3(0, 0.025, 0), 12))
	return n

## The open ends of a loose length's delivery pipe, `out` from the mast's middle: the raised flange a
## clamp grips, and the bore.
static func pipe_ends(col: Node3D, out: float, length: float, steel: Material, dark: Material) -> void:
	for y in [0.0, length]:
		var s := 1.0 if y > 0.0 else -1.0
		col.add_child(F.cylinder(0.084, 0.045, steel, Vector3(out, y - s * 0.02, 0), 16))
		col.add_child(F.cylinder(0.06, 0.004, dark, Vector3(out, y + s * 0.004, 0), 16))

## The top section the boom drops onto, its foot TOP_DROP under y 0 (it goes over the mast's last half metre,
## so the boom's height is what it always was): the octagon's stub with its sleeves, the top
## plate with a round hole, the two big side plates that carry a pin eye at each corner, and the two
## tapered locating pins. `reach`: the pin eyes from the middle, `eye_y` their height.
static func top_section(across: float, reach: float, eye_y: float) -> Node3D:
	var n := Node3D.new()
	var white := F.color_mat(Color("eef0ee"))
	var deck := eye_y - 0.16
	var wall := across * 0.5 + 0.03      # (the side plates: just outside the tube's flats)
	var stub := RS850.prism(corners(across + 0.012), deck + TOP_DROP, white)
	stub.position.y = -TOP_DROP
	n.add_child(stub)
	var steel: Array = []
	_joint(steel, [], across, -TOP_DROP, true, false)
	steel.append(RS850._box(Vector3(reach * 2.0 + 0.1, 0.03, wall * 2.0), Vector3(0, deck, 0)))
	n.add_child(RS850.merged(steel, white))
	n.add_child(F.cylinder(across * 0.36, 0.006, F.color_mat(Color("2a2e33")), Vector3(0, deck + 0.018, 0), 20))
	var o := reach + 0.075
	var side := PackedVector2Array([Vector2(-o, eye_y), Vector2(-o, deck - 0.12), Vector2(-o * 0.72, deck - 0.3), Vector2(-0.16, deck - 0.3),
		Vector2(-0.09, deck - 0.4), Vector2(0.09, deck - 0.4), Vector2(0.16, deck - 0.3), Vector2(o * 0.72, deck - 0.3), Vector2(o, deck - 0.12), Vector2(o, eye_y),
		Vector2(o - 0.03, eye_y + 0.06), Vector2(o - 0.12, eye_y + 0.06), Vector2(o - 0.16, deck + 0.03), Vector2(0.16 - o, deck + 0.03), Vector2(0.12 - o, eye_y + 0.06), Vector2(0.03 - o, eye_y + 0.06)])
	var eyes: Array = []
	var holes: Array = []
	for s in [-1.0, 1.0]:
		var p := RS850.plate(side, 0.04, white)
		p.position.z += s * wall
		n.add_child(p)
		for sx in [-1.0, 1.0]:
			eyes.append(RS850._disc(0.07, 0.075, Vector3(sx * reach, eye_y, s * wall), Vector3(PI * 0.5, 0, 0), 14))
			holes.append(RS850._disc(0.032, 0.085, Vector3(sx * reach, eye_y, s * wall), Vector3(PI * 0.5, 0, 0), 10))
		holes.append(RS850._disc(0.035, 0.05, Vector3(0, deck - 0.31, s * wall), Vector3(PI * 0.5, 0, 0), 10))
	# (the pin eyes red, as the boom's pins are: what the rigger's looking for)
	n.add_child(RS850.merged(eyes, F.color_mat(Color("d3202f"))))
	n.add_child(RS850.merged(holes, F.color_mat(Color("2a2e33"))))
	for s in [-1.0, 1.0]:
		var pin := F.cylinder(0.026, 0.2, F.color_mat(Color("8d9196")), Vector3(s * reach * 0.86, deck + 0.1, -s * reach * 0.5), 10)
		(pin.mesh as CylinderMesh).top_radius = 0.014
		n.add_child(pin)
	return n

## The cross frame, `r` m from the middle to the ends of its four arms: an octagon hub `hub` m high with
## the bolt sleeves round its top, the arms deep at the hub and low at the ends, a plate and two
## holding-down bolts on each.
static func cross_frame(across: float, r: float, hub: float) -> Node3D:
	var n := Node3D.new()
	n.name = "CrossFrame"
	var white := F.color_mat(Color("eef0ee"))
	n.add_child(RS850.prism(corners(across + 0.02), hub, white))
	var steel: Array = []
	var bolts: Array = []
	_joint(steel, bolts, across, hub, true, true)
	n.add_child(RS850.merged(steel, white))
	var h := across * 0.5
	var arm := PackedVector2Array([Vector2(h - 0.06, 0), Vector2(h - 0.06, hub - 0.03), Vector2(h + 0.12, hub - 0.03), Vector2(r - 0.42, 0.24), Vector2(r, 0.24), Vector2(r, 0)])
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var pivot := Node3D.new()
		pivot.rotation.y = -a
		n.add_child(pivot)
		pivot.add_child(RS850.plate(arm, 0.3, white))
		pivot.add_child(F.box(Vector3(0.345, 0.04, 0.2 + 0.24), F.color_mat(Color("2a2e33")), Vector3(r - 0.2, 0.26, 0)))
		for sz in [-0.18, 0.18]:
			var at := Vector3(r - 0.2, 0.31, sz).rotated(Vector3.UP, -a)
			bolts.append(RS850._disc(0.032, 0.14, at, Vector3.ZERO, 6))
			bolts.append(RS850._disc(0.05, 0.05, at, Vector3.ZERO, 6))
	n.add_child(RS850.merged(bolts, F.color_mat(Color("8d9196"))))
	return n

## One floor frame, its foot at `y`: two beams along x and two along z bolted at the corners, black, on
## four foot plates bolted to the slab; a guide roller on each side; with `wedged` two wedges a side; on
## the rails' sides two forked posts, and with `pins` a supporting pin through each rail sat in them.
static func floor_frame(parent: Node3D, y: float, across: float, wide: float, wedged: bool, pins: bool) -> void:
	var black := F.color_mat(Color("23262a"))
	var galv := F.color_mat(Color("9ba1a6"))
	var o := wide * 0.5
	var h := across * 0.5
	var steel: Array = []
	var bright: Array = []
	for s in [-1.0, 1.0]:
		# (channels: a web and two lips)
		for part in [[0.03, 0.15, 0.0, 0.045], [0.1, 0.022, 0.068, 0.0], [0.1, 0.022, -0.068, 0.0]]:
			steel.append(RS850._box(Vector3(wide, part[1], part[0]), Vector3(0, y + 0.1 + part[2], s * (o - 0.05 + part[3]))))
			steel.append(RS850._box(Vector3(part[0], part[1], wide - 0.2), Vector3(s * (o - 0.05 + part[3]), y + 0.1 + part[2], 0)))
		for t in [-1.0, 1.0]:
			steel.append(RS850._box(Vector3(0.18, 0.03, 0.2), Vector3(t * 0.3, y + 0.015, s * (o + 0.05))))
			bright.append(RS850._disc(0.022, 0.09, Vector3(t * 0.3, y + 0.06, s * (o + 0.09)), Vector3.ZERO, 6))
			for u in [0.12, 0.3]:
				bright.append(RS850._disc(0.02, 0.03, Vector3(t * (o - u), y + 0.1, s * (o + 0.018)), Vector3(PI * 0.5, 0, 0), 6))
		# the guide rollers: on the plain flats, and split either side of the rail
		steel.append(RS850._disc(0.05, 0.26, Vector3(s * (h + 0.055), y + 0.13, 0), Vector3(PI * 0.5, 0, 0), 12))
		steel.append(RS850._box(Vector3(o - h - 0.1, 0.05, 0.1), Vector3(s * (h + o) * 0.5, y + 0.1, 0)))
		# the forked posts the supporting pin sits in
		for t in [-1.0, 1.0]:
			steel.append(RS850._box(Vector3(0.03, 0.26, 0.13), Vector3(t * 0.11, y + 0.2, s * (h + 0.09))))
			for e in [-1.0, 1.0]:
				steel.append(RS850._box(Vector3(0.03, 0.06, 0.035), Vector3(t * 0.11, y + 0.355, s * (h + 0.09) + e * 0.048)))
			steel.append(RS850._box(Vector3(0.03, 0.12, o - h - 0.1), Vector3(t * 0.11, y + 0.13, s * (h + o) * 0.5)))
	parent.add_child(RS850.merged(steel, black))
	parent.add_child(RS850.merged(bright, galv))
	if wedged:
		var w := _wedge()
		var all: Array = []
		for k in 4:
			var a := k * PI * 0.5
			var d := Vector3(cos(a), 0, sin(a))
			var t := Vector3(-d.z, 0, d.x)
			for e in [-1.0, 1.0]:
				var clear: float = 0.19 if absf(d.z) > 0.5 else 0.17
				all.append([w, Transform3D(Basis(Vector3.UP, -a), d * (h + 0.005) + t * e * clear + Vector3(0, y + 0.06, 0))])
		# (yellow, not the real black: they're what the crew counts)
		parent.add_child(RS850.merged(all, F.color_mat(Color("ffc23d"))))
	if pins:
		var both: Array = []
		for s in [-1.0, 1.0]:
			both.append(RS850._disc(0.032, 0.38, Vector3(0, y + FIRST, s * (h + RAIL * 0.55)), Vector3(0, 0, PI * 0.5), 12))
		parent.add_child(RS850.merged(both, F.color_mat(Color("d3202f"))))

## A wedge (Schwing's drawing: 480 mm tall, 40 thick, thinner to its foot, a handle at the top), its
## straight side at x 0 against the mast.
static func _wedge() -> Mesh:
	var parts: Array = []
	for p in [PackedVector2Array([Vector2(0, 0), Vector2(0.075, 0), Vector2(0.1, 0.29), Vector2(0, 0.29)]),
			PackedVector2Array([Vector2(0.01, 0.29), Vector2(0.03, 0.29), Vector2(0.055, 0.45), Vector2(0.035, 0.45)]),
			PackedVector2Array([Vector2(0.075, 0.29), Vector2(0.1, 0.29), Vector2(0.1, 0.45), Vector2(0.075, 0.45)]),
			PackedVector2Array([Vector2(0.035, 0.445), Vector2(0.13, 0.445), Vector2(0.13, 0.48), Vector2(0.035, 0.48)])]:
		var mi := RS850.plate(p, 0.04, null)
		parts.append([mi.mesh, mi.transform])
		mi.free()
	return _join(parts)

## A climbing cylinder's lifting arm: two plates either side of the rail, a long slot down the mast's
## side for the lifting pin and a brace back to the rod's eye. The rod comes up to y 0, +x is away from
## the mast; `to_rail`: how far the rail is from the rod's middle.
static func lifting_arm(to_rail: float) -> Node3D:
	var n := Node3D.new()
	var parts: Array = []
	for s in [-1.0, 1.0]:
		var z: float = s * 0.034
		for p in [[0.035, 0.6, to_rail - 0.045, 0.33], [0.035, 0.6, to_rail + 0.045, 0.33], [0.125, 0.035, to_rail, 0.63], [absf(to_rail) + 0.12, 0.09, to_rail * 0.5, 0.045]]:
			parts.append(RS850._box(Vector3(p[0], p[1], 0.022), Vector3(p[2], p[3], z)))
		var a := Vector2(0.03, 0.06)
		var b := Vector2(to_rail + 0.06, 0.46)
		var brace := RS850._box(Vector3(0.04, a.distance_to(b), 0.022), Vector3.ZERO)
		brace[1] = Transform3D(Basis(Vector3.BACK, (b - a).angle() - PI * 0.5), Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z))
		parts.append(brace)
	n.add_child(RS850.merged(parts, F.color_mat(Color("23262a"))))
	n.add_child(RS850.merged([RS850._disc(0.03, 0.13, Vector3(to_rail, 0.1, 0), Vector3(PI * 0.5, 0, 0), 12),
		RS850._disc(0.03, 0.11, Vector3(0, 0.045, 0), Vector3(PI * 0.5, 0, 0), 12)], F.color_mat(Color("d3202f"))))
	return n

static func _join(parts: Array) -> Mesh:
	var st := SurfaceTool.new()
	for p in parts:
		st.append_from(p[0], 0, p[1])
	return st.commit()
