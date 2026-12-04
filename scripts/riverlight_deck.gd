## Riverlight's deck round the whole building (John, 2 Dec 2026): the scaffold
## walkway runs right round the outside of both wings, and the notch between
## them, where the boom's Liebherr tower stands, is planked over at deck height,
## so anyone can walk a full lap round the tower and round the building.
##
## The walkway's outer edge is one outline: our wing (the slab plus its
## walkway), the other wing's plate grown by the same walkway, and the notch
## infill, merged. Rails and toe boards run along it (open at the hoist's
## landing), with the grating a walkway's width inside it and standards down to
## the floor below. Everything inside the outline is deck people can walk on,
## except the tower's lattice, the riser beside it and the other wing's lift
## core. It's all on the rig, so it climbs with the deck.
##
## main.gd calls build() from _build_walkway() and asks walkable() / bounds()
## for Riverlight's deck.
extends RefCounted

const F := preload("res://scripts/factory.gd")

const EDGE_IN := 0.3        # m: people stay this far inside the rail (as the old walkway did)
const TOWER_KEEP := 1.25    # m: half the tower's lattice (2.3 m square Liebherr HC) and a little elbow room
const RISER_KEEP := 0.3     # m round the riser pipe on the tower's street face
const CORE_KEEP := 0.3      # m round the other wing's lift core
const POST_STEP := 2.0      # m between rail posts and scaffold standards

static var on := false                 # built (Riverlight's frame)
static var outline := PackedVector2Array()   # the rail line, round both wings and the notch
static var inner := PackedVector2Array()     # walkable: EDGE_IN inside it
static var box := Rect2()
static var tower := Vector2(12.0, 0.0)
static var riser := Vector2(12.0, 1.45)
static var core := Rect2()
static var notch_x := Vector2(9.5, 17.3)   # the notch, x from our wing's walkway to the other wing
static var slot_x := Vector2(9.4, 10.8)    # the gap between the wings south of the link...
static var slot_z := -12.0                 # ...up to where the link starts
static var crane := Vector2(INF, INF)      # the tower crane's mast, up through the other wing
const CRANE_KEEP := 1.4    # m: half the crane's 2.2 m mast and a little room (and its slot's half width)

## The outline, from our slab (centre `sc`, `bw` x `bd`), the other wing's plan, the notch's
## east edge and the tower's spot.
static func setup(sc: Vector3, bw: float, bd: float, walk: float, other: PackedVector2Array, notch_e: float,
		tower_at: Vector2, riser_at: Vector2, core_c: Vector2, core_s: Vector2) -> void:
	var ox := bw * 0.5 + walk
	var oz := bd * 0.5 + walk
	var ours := PackedVector2Array([Vector2(sc.x - ox, sc.z - oz), Vector2(sc.x + ox, sc.z - oz),
		Vector2(sc.x + ox, sc.z + oz), Vector2(sc.x - ox, sc.z + oz)])
	var theirs: Array = Geometry2D.offset_polygon(other, walk, Geometry2D.JOIN_MITER)
	# The notch: from our wing's walkway to theirs, from the link out to our street-side walkway
	var notch := PackedVector2Array([Vector2(sc.x + ox - 0.2, -1.4), Vector2(notch_e + 0.2, -1.4),
		Vector2(notch_e + 0.2, sc.z + oz), Vector2(sc.x + ox - 0.2, sc.z + oz)])
	var shape := ours
	for piece in [theirs[0] if not theirs.is_empty() else PackedVector2Array(), notch]:
		if (piece as PackedVector2Array).is_empty():
			continue
		var merged: Array = Geometry2D.merge_polygons(shape, piece)
		for m in merged:
			# (the outer edge: the one that isn't a hole)
			if not Geometry2D.is_polygon_clockwise(m) or merged.size() == 1:
				shape = m
				break
	outline = _tidy(shape)
	var shrunk: Array = Geometry2D.offset_polygon(outline, -EDGE_IN, Geometry2D.JOIN_MITER)
	inner = shrunk[0] if not shrunk.is_empty() else outline
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in outline:
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	box = Rect2(lo - Vector2(0.5, 0.5), hi - lo + Vector2(1.0, 1.0))
	tower = tower_at
	riser = riser_at
	notch_x = Vector2(sc.x + ox - 0.1, notch_e)
	slot_x = Vector2(sc.x + ox - 0.15, other[1].x + 0.1)
	slot_z = other[1].y + 0.1
	core = Rect2(core_c - core_s * 0.5 - Vector2(CORE_KEEP, CORE_KEEP), core_s + Vector2(CORE_KEEP, CORE_KEEP) * 2.0)
	on = true

## Drops points that sit on a straight line between their neighbours (merges leave them).
static func _tidy(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	for i in n:
		var a := poly[(i - 1 + n) % n]
		var b := poly[i]
		var c := poly[(i + 1) % n]
		if a.distance_to(b) < 0.05:
			continue
		if absf((b - a).cross(c - b)) < 0.01 * a.distance_to(c):
			continue
		out.append(b)
	return out if out.size() >= 3 else poly

## Can someone stand here on the deck?
static func walkable(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	if not box.has_point(q):
		return false
	if absf(q.x - tower.x) < TOWER_KEEP and absf(q.y - tower.y) < TOWER_KEEP:
		return false
	if q.distance_to(riser) < RISER_KEEP:
		return false
	if core.has_point(q):
		return false
	if absf(q.x - crane.x) < CRANE_KEEP and absf(q.y - crane.y) < CRANE_KEEP:
		return false
	return Geometry2D.is_point_in_polygon(q, inner)

## The middle of the street-side walkway at `x` (`walk` wide): half a walkway in from the rail line's
## street-most crossing there.
static func street_mid(x: float, walk: float) -> float:
	var best := -INF
	var n := outline.size()
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		if (a.x - x) * (b.x - x) <= 0.0 and absf(b.x - a.x) > 0.001:
			best = maxf(best, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return best - walk * 0.5

## `poly` (part of the other wing's floor) with the crane's slot cut out of it: from past the south
## face in to just beyond the mast, so the floors stand round it.
static func crane_cut(poly: PackedVector2Array) -> PackedVector2Array:
	if crane.x == INF:
		return poly
	var slot := PackedVector2Array([Vector2(crane.x - CRANE_KEEP, crane.y - 4.0), Vector2(crane.x + CRANE_KEEP, crane.y - 4.0),
		Vector2(crane.x + CRANE_KEEP, crane.y + CRANE_KEEP), Vector2(crane.x - CRANE_KEEP, crane.y + CRANE_KEEP)])
	var best := poly
	var area := -1.0
	for part in Geometry2D.clip_polygons(poly, slot):
		if Geometry2D.is_polygon_clockwise(part):
			continue   # (a hole, which clip_polygons winds clockwise: the slot didn't reach the edge)
		var a := absf(_area(part))
		if a > area:
			area = a
			best = part
	return best

static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5

## The box the deck's walkable area sits in, for the bots' route search.
static func bounds() -> Rect2:
	return box

## The rails, toe boards, grating, notch planking and standards, as one baked node on `rig`.
## `gaps`: [x0, x1] spans along the street side where the rail's open (the hoist, the stairs); `walk_w`: the
## walkway's width; `fh`: floor to floor (the standards reach the floor below).
static func build(rig: Node3D, gaps: Array, street_z: float, walk_w: float, fh: float) -> Node3D:
	var grate := F.mat("steel")
	var rail := F.mat("orange")
	var toe := F.mat("yellow_dark")
	var plank := F.color_mat(Color("8a8f94"))
	var scaf := Node3D.new()
	scaf.name = "Scaffold"
	rig.add_child(scaf)
	var n := outline.size()
	var ccw := not Geometry2D.is_polygon_clockwise(outline)
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var d := b - a
		var ln := d.length()
		if ln < 0.05:
			continue
		var dir := d / ln
		# (inward: the side the deck's on)
		var nin := Vector2(-dir.y, dir.x) if ccw else Vector2(dir.y, -dir.x)
		if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + nin * 0.4, outline):
			nin = -nin
		# The grating: a walkway's width in from the rail
		_strip(scaf, a + nin * walk_w * 0.5, b + nin * walk_w * 0.5, walk_w, 0.1, -0.05, grate)
		# The rail, its toe board and posts, broken where the hoist and the stairs land on the street side
		var runs := [[a, b]]
		if absf(dir.y) < 0.05 and absf(a.y - street_z) < 0.8:
			runs = _open(a, b, gaps)
		for r in runs:
			var p0: Vector2 = r[0]
			var p1: Vector2 = r[1]
			var rl := p0.distance_to(p1)
			if rl < 0.1:
				continue
			for y in [0.55, 1.08]:
				_strip(scaf, p0, p1, 0.06, 0.06, y, rail)
			_strip(scaf, p0 + nin * 0.02, p1 + nin * 0.02, 0.03, 0.15, 0.075, toe)
			var k := maxi(1, int(rl / POST_STEP))
			for j in k + 1:
				var pp := p0.lerp(p1, float(j) / k)
				scaf.add_child(F.box(Vector3(0.07, 1.1, 0.07), rail, Vector3(pp.x, 0.55, pp.y)))
				# Scaffold standards down to the floor below
				scaf.add_child(F.box(Vector3(0.06, fh, 0.06), grate, Vector3(pp.x, -fh * 0.5, pp.y)))
	# The notch, planked over round the tower (an opening the lattice and its riser pass up through,
	# trimmed with a toe board)
	_notch_planks(scaf, plank, toe)
	F.bake(scaf)
	return scaf

## A box `w` wide and `h` high along a-b, centred at height `y`.
static func _strip(parent: Node3D, a: Vector2, b: Vector2, w: float, h: float, y: float, m: Material) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.02:
		return
	var mi := F.box(Vector3(ln, h, w), m, Vector3((a.x + b.x) * 0.5, y, (a.y + b.y) * 0.5))
	mi.rotation.y = -atan2(d.y, d.x)
	parent.add_child(mi)

## The notch's planking, less the tower's opening, and the gap between the wings south of the link.
static func _notch_planks(parent: Node3D, m: Material, toe: Material) -> void:
	var t := tower
	var hole := TOWER_KEEP + 0.1
	# (the notch's planked area: from our wing's walkway to the other wing, from the link out to the
	# street-side walkway)
	var x0 := notch_x.x
	var x1 := notch_x.y
	var z0 := -1.4
	var z1 := box.position.y + box.size.y - 0.5
	var y := -0.07
	# Four boards round the opening
	parent.add_child(F.box(Vector3(x1 - x0, 0.08, (t.y - hole) - z0), m, Vector3((x0 + x1) * 0.5, y, (z0 + t.y - hole) * 0.5)))
	parent.add_child(F.box(Vector3(x1 - x0, 0.08, z1 - (t.y + hole)), m, Vector3((x0 + x1) * 0.5, y, (t.y + hole + z1) * 0.5)))
	parent.add_child(F.box(Vector3((t.x - hole) - x0, 0.08, hole * 2.0), m, Vector3((x0 + t.x - hole) * 0.5, y, t.y)))
	parent.add_child(F.box(Vector3(x1 - (t.x + hole), 0.08, hole * 2.0), m, Vector3((t.x + hole + x1) * 0.5, y, t.y)))
	# The gap between the wings south of the link, planked over too
	var zs := box.position.y + 0.5 + 1.2
	parent.add_child(F.box(Vector3(slot_x.y - slot_x.x, 0.08, slot_z - zs), m, Vector3((slot_x.x + slot_x.y) * 0.5, y, (zs + slot_z) * 0.5)))
	# Toe boards round the opening
	for s in [-1.0, 1.0]:
		parent.add_child(F.box(Vector3(hole * 2.0, 0.15, 0.03), toe, Vector3(t.x, 0.075, t.y + s * hole)))
		parent.add_child(F.box(Vector3(0.03, 0.15, hole * 2.0), toe, Vector3(t.x + s * hole, 0.075, t.y)))

## a-b (running along x) less the `gaps` ([x0, x1] spans).
static func _open(a: Vector2, b: Vector2, gaps: Array) -> Array:
	# (along a face that's nearly square to the street, as the other wing's is: z follows the line)
	var at := func(x: float) -> Vector2:
		return a if absf(b.x - a.x) < 0.001 else a.lerp(b, (x - a.x) / (b.x - a.x))
	var lo := minf(a.x, b.x)
	var hi := maxf(a.x, b.x)
	var cuts: Array = gaps.duplicate()
	cuts.sort_custom(func(g, h): return g[0] < h[0])
	var out: Array = []
	var x := lo
	for g in cuts:
		var g0: float = maxf(g[0], lo)
		var g1: float = minf(g[1], hi)
		if g1 <= g0:
			continue
		if g0 > x:
			out.append([at.call(x), at.call(g0)])
		x = maxf(x, g1)
	if hi > x:
		out.append([at.call(x), at.call(hi)])
	return out
