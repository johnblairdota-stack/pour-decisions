## The Putzmeister placing boom's steelwork in the Painted style: the RS 850 column, its adaptor plate
## and the boom's arms, built light and for any length (tools/blender builds the parts that don't change
## size: the slewing head and the foot, towers.glb).
##
## The column's true section (John, 23 Dec 2026): NOT a plain square box. A V is cut down two opposite
## faces: the one on the ladder's side holds the red delivery pipe with the caged ladder in front of it,
## the other the jacking frame. The other two faces are flat, with the name and the pins on them. The
## boom's own pins are the same as the adaptor's and sit inside the same square; the crane lifts the
## adaptor on two anchor points inside its top, never by the pin holes or the red ears.
extends RefCounted

const F := preload("res://scripts/factory.gd")

const WHITE := Color("eceeed")
const RED := Color("d3202f")
const DARK := Color("1d2126")
const GALV := Color("b4bcc1")
const STEEL := Color("8f9498")
# The V, as shares of the column's half width: half its mouth, and how far from the middle its point is
const LIP := 0.55
const APEX := 0.40
const PIPE_R := 0.11          # m: the riser's radius on the column (fatter than the real 0.07, to read on a TV)

## How far from the column's middle the pipe's centre is: just inside the face, in the V.
static func pipe_x(h: float) -> float:
	return h - PIPE_R

## An outline in the x/z plane (`poly` as (x, z)), `height` tall from y 0, flat shaded: one mesh.
## `capped` false: its sides only.
static func prism(poly: PackedVector2Array, height: float, mat: Material, capped := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var out := Vector3(b.y - a.y, 0, a.x - b.x).normalized()
		var a0 := Vector3(a.x, 0, a.y)
		var b0 := Vector3(b.x, 0, b.y)
		var up := Vector3(0, height, 0)
		_tri(st, a0, b0, b0 + up, out)
		_tri(st, a0, b0 + up, a0 + up, out)
	var ids := Geometry2D.triangulate_polygon(poly) if capped else PackedInt32Array()
	for k in range(0, ids.size(), 3):
		var q: Array = []
		for j in 3:
			q.append(Vector3(poly[ids[k + j]].x, 0, poly[ids[k + j]].y))
		_tri(st, q[0], q[1], q[2], Vector3.DOWN)
		var up := Vector3(0, height, 0)
		_tri(st, q[0] + up, q[1] + up, q[2] + up, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	# (Godot's front faces wind clockwise)
	var pts := [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
	for p in pts:
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)

## A plate seen from the side: `poly` as (x, y), `w` thick across z, its middle at z 0.
static func plate(poly: PackedVector2Array, w: float, mat: Material) -> MeshInstance3D:
	var mi := prism(poly, w, mat)
	# (stood up on its edge: the outline's z becomes y, its height goes back along z)
	mi.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0, 0, w * 0.5))
	return mi

## Lots of small parts of one colour as one mesh: `parts` is [Mesh, Transform3D] each.
static func merged(parts: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	for p in parts:
		st.append_from(p[0], 0, p[1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

static func _box(size: Vector3, at: Vector3) -> Array:
	var b := BoxMesh.new()
	b.size = size
	return [b, Transform3D(Basis(), at)]

static func _disc(r: float, depth: float, at: Vector3, turn := Vector3(PI * 0.5, 0, 0), segs := 10) -> Array:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = depth
	c.radial_segments = segs
	c.rings = 1
	return [c, Transform3D(Basis.from_euler(turn), at)]

## The column's section, `h` half its width: a V down each x face, the corners just off square.
static func outline(h: float) -> PackedVector2Array:
	var c := 0.035
	var out := PackedVector2Array()
	for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var a := Vector2(s.x * h, s.y * (h - c))
		var b := Vector2(s.x * (h - c), s.y * h)
		# (round the section one way: the corner, then the V when it comes to an x face)
		if s.x * s.y > 0.0:
			out.append_array([a, b])
		else:
			out.append_array([b, a])
		if s == Vector2(-1, 1) or s == Vector2(1, -1):
			out.append_array([Vector2(s.x * h, s.y * LIP * h), Vector2(s.x * APEX * h, 0), Vector2(s.x * h, -s.y * LIP * h)])
	return out

## `length` of column, up from y 0. It isn't an open tube (John, 23 Dec 2026; his photo looking up it): a
## plate a little way in closes the middle at the top and the base, with the cross webs standing proud of
## it as ribs. Only the two side boxes the pins go through are open.
const INNER := 0.70           # the side boxes' inner wall, as a share of the half width
static func shaft(length: float, h: float, mat: Material) -> Node3D:
	var n := Node3D.new()
	var inset := minf(0.18, length * 0.3)
	var core := prism(outline(h), length - inset * 2.0, mat)
	core.position.y = inset
	n.add_child(core)
	var c := 0.035
	var t := 0.026
	var l := LIP * h
	var walls: Array = []
	var holes: Array = []
	for s in [-1.0, 1.0]:
		# (a side box's outer skin, a U; the V's two sheets)
		walls.append(PackedVector2Array([Vector2(h, s * l), Vector2(h, s * (h - c)), Vector2(h - c, s * h), Vector2(c - h, s * h),
			Vector2(-h, s * (h - c)), Vector2(-h, s * l), Vector2(t - h, s * l), Vector2(t - h, s * (h - t)), Vector2(h - t, s * (h - t)), Vector2(h - t, s * l)]))
		walls.append(PackedVector2Array([Vector2(s * h, l), Vector2(s * APEX * h, 0), Vector2(s * h, -l),
			Vector2(s * h, -l - t * 1.2), Vector2(s * (APEX * h - t * 1.6), 0), Vector2(s * h, l + t * 1.2)]))
		holes.append(_box(Vector3((h - t) * 2.0, 0.004, h * (1.0 - INNER) - t * 1.5), Vector3(0, 0, s * (h * (1.0 + INNER) * 0.5))))
	var ribs: Array = []
	for s in [-1.0, 1.0]:
		ribs.append(_box(Vector3((h - t) * 2.0, inset, t), Vector3(0, inset * 0.5, s * INNER * h)))
	ribs.append(_box(Vector3(APEX * h * 2.0 - t, inset * 0.55, t), Vector3(0, inset * 0.725, 0)))
	ribs.append(_box(Vector3(t, inset * 0.55, INNER * h * 2.0), Vector3(0, inset * 0.725, 0)))
	# (built for the base; the top is the same, the other way up)
	for top in [false, true]:
		var e := Node3D.new()
		if top:
			e.position.y = length
			e.rotation.x = PI
		for w in walls:
			e.add_child(prism(w, inset, mat))
		e.add_child(merged(ribs, mat))
		var dark := merged(holes, F.color_mat(DARK))
		dark.position.y = inset - 0.003
		e.add_child(dark)
		n.add_child(e)
	return n

## The joints at `ys`: the seam round the column and two pins above and below it on each flat face,
## flush in their holes. `length`: a length on its own, so no pins past its ends.
static func dress_joints(col: Node3D, ys: Array, h: float, length := INF) -> void:
	var pins: Array = []
	var eyes: Array = []
	for y in ys:
		var seam := prism(outline(h + 0.004), 0.016, F.color_mat(Color("8b9090")), false)
		seam.position.y = float(y) - 0.008
		col.add_child(seam)
		for dy in [-0.15, 0.15]:
			if length == INF or (float(y) + dy > 0.0 and float(y) + dy < length):
				_pin_row(pins, eyes, float(y) + dy, h)
	if not pins.is_empty():
		col.add_child(merged(pins, F.color_mat(DARK)))
		col.add_child(merged(eyes, F.color_mat(GALV)))

static func _pin_row(pins: Array, eyes: Array, y: float, h: float, x := 0.335) -> void:
	for f in [-1.0, 1.0]:
		for s in [-1.0, 1.0]:
			pins.append(_disc(0.062, 0.03, Vector3(s * x, y, f * (h + 0.002)), Vector3(PI * 0.5, 0, 0), 14))
			eyes.append(_disc(0.024, 0.012, Vector3(s * x, y, f * (h + 0.02)), Vector3(PI * 0.5, 0, 0), 8))

## The jacking frame down the V opposite the pipe (`side`: the pipe's side, +1/-1 along x), from y0 to
## y1: the climbing rail with its rungs, and the red cylinder between its two carriages.
static func jacking(col: Node3D, h: float, side: float, y0: float, y1: float) -> void:
	var run := y1 - y0
	if run < 1.0:
		return
	var x := -side * (h - 0.11)
	var rail: Array = []
	for s in [-1.0, 1.0]:
		rail.append(_box(Vector3(0.06, run, 0.025), Vector3(x, y0 + run * 0.5, s * 0.08)))
	var y := y0 + 0.2
	while y < y1:
		rail.append(_box(Vector3(0.035, 0.035, 0.16), Vector3(x, y, 0)))
		y += 0.48
	col.add_child(merged(rail, F.color_mat(STEEL)))
	if run < 3.0:
		return
	var red: Array = []
	var ox := -side * (h - 0.03)
	var cy := y0 + 0.7
	for c in [cy, cy + 1.05]:
		red.append(_box(Vector3(0.12, 0.28, 0.24), Vector3(ox, c, 0)))
	red.append(_disc(0.055, 0.66, Vector3(ox - side * 0.07, cy + 0.36, 0), Vector3.ZERO, 10))
	col.add_child(merged(red, F.color_mat(RED)))

## The adaptor plate, its foot at y 0 (the column's top): a tier of the same section, a second stepped
## in that the boom's foot drops over, the red ears that take the boom's pins, and inside the top the two
## anchor points the crane lifts it on. It all sits inside the column's own square.
const LIFT := [Vector3(0.24, 0.60, 0), Vector3(-0.24, 0.60, 0)]     # the two anchor points
static func adaptor(h: float) -> Node3D:
	var n := Node3D.new()
	var white := F.color_mat(WHITE)
	n.add_child(shaft(0.26, h, white))
	var up := shaft(0.28, h * 0.9, white)
	up.position.y = 0.26
	n.add_child(up)
	var pins: Array = []
	var eyes: Array = []
	_pin_row(pins, eyes, 0.13, h)
	_pin_row(pins, eyes, 0.41, h * 0.9, 0.275)
	n.add_child(merged(pins, F.color_mat(DARK)))
	n.add_child(merged(eyes, F.color_mat(GALV)))
	var red := F.color_mat(RED)
	var ear := PackedVector2Array([Vector2(-0.40, 0.44), Vector2(0.40, 0.44), Vector2(0.40, 0.66), Vector2(0.34, 0.74),
		Vector2(0.20, 0.74), Vector2(0.12, 0.62), Vector2(-0.12, 0.62), Vector2(-0.20, 0.74), Vector2(-0.34, 0.74), Vector2(-0.40, 0.66)])
	for s in [-1.0, 1.0]:
		var e := plate(ear, 0.05, red)
		e.position.z += s * h * 0.74
		n.add_child(e)
	var lug: Array = []
	for at in LIFT:
		lug.append(_box(Vector3(0.05, 0.19, 0.42), Vector3(at.x, 0.545, 0)))
	n.add_child(merged(lug, red))
	return n

## One of the boom's arms, `ln` m from pin to pin along +x: a box that tapers to its tip, a rounded eye
## at each end, plates welded on where it takes the load. `hh`, `ww`: its box, deep and wide.
static func arm(ln: float, hh: float, ww: float, mat: Material) -> Node3D:
	var n := Node3D.new()
	var a := hh * 0.60        # (half its depth at the root and at the tip: the same on average as the box was)
	var b := hh * 0.40
	n.add_child(plate(_capsule(ln, a, b), ww, mat))
	# (the flanges: a lip top and bottom, which is what makes it read as a welded box)
	var lips: Array = []
	var slope := atan2(a - b, ln)
	for s in [-1.0, 1.0]:
		var bx := BoxMesh.new()
		bx.size = Vector3(ln, 0.022, ww + 0.05)
		lips.append([bx, Transform3D(Basis(Vector3(0, 0, 1), -s * slope), Vector3(ln * 0.5, s * (a + b) * 0.5, 0))])
	n.add_child(merged(lips, mat))
	return n

static func _capsule(ln: float, a: float, b: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 7:
		var t := PI * 0.5 + PI * k / 6.0
		out.append(Vector2(cos(t) * a, sin(t) * a))
	for k in 7:
		var t := -PI * 0.5 + PI * k / 6.0
		out.append(Vector2(ln + cos(t) * b, sin(t) * b))
	return out

## A cheek plate over a knuckle, from the pin at (0, 0) to the one at `to`, rounded at both ends.
static func cheek(to: Vector2, r0: float, r1: float, w: float, mat: Material) -> MeshInstance3D:
	var ln := to.length()
	var turn := to.angle()
	var pts := PackedVector2Array()
	for p in _capsule(ln, r0, r1):
		pts.append(p.rotated(turn))
	return plate(pts, w, mat)
