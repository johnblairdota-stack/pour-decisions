## The walking route on Riverlight's ground (critique 4 Dec, "where do the crew walk?"): a green
## painted walkway from the sheds and crib corner to the foot of stair tower A, kept off the truck
## side, and a yellow hatched KEEP CLEAR box at the foot of stair tower B, where it lands beside the
## truck bay. Paint only, as a real site marks its pedestrian routes; nothing here blocks anyone.
##
## main.gd calls build() once the stair towers are placed.

const F := preload("res://scripts/factory.gd")

const WIDTH := 1.2          # m: one person each way
const EDGE := 0.1           # m: the white lines along each side
const PAINT_Y := 0.015      # m: just over the ground, under the hardstand (0.06)
const HATCH_Y := 0.068      # m: on the hardstand
const CRIB := Vector2(-23.4, 6.05)    # where the route starts: the foot of the sheds' stair (yard.gd ShedStair)

static func build(parent: Node3D, foot_a: Vector3, foot_b: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "GroundRoute"
	parent.add_child(root)
	var green := F.color_mat(Color("2f8f46"))
	var white := F.color_mat(Color("e9e8e2"))
	var yellow := F.color_mat(Color("ffc72c"))
	var path := F.color_mat(Color("a9a8a2"))
	# The walkway: along the front of the sheds, then a dog-leg onto the stair's first step
	var turn := Vector2(foot_a.x - 1.4, CRIB.y)
	var pts := [CRIB, turn, Vector2(foot_a.x, foot_a.z + 0.25)]
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		# (each leg runs on past its corner by half a width, so the corners close)
		var d := (b - a).normalized()
		var a2 := a - d * (WIDTH * 0.5 if i > 0 else 0.0)
		var b2 := b + d * (WIDTH * 0.5 if i < pts.size() - 2 else 0.0)
		# (a crushed-rock path under the paint, a little wider, not paint on the grass)
		_strip(root, a2 - d * 0.2, b2 + d * 0.2, WIDTH + 0.4, PAINT_Y - 0.006, path, 0.03)
		_strip(root, a2, b2, WIDTH, PAINT_Y + 0.012, green)
		var side := Vector2(-d.y, d.x) * (WIDTH * 0.5 - EDGE * 0.5)
		for s in [-1.0, 1.0]:
			_strip(root, a2 + side * s, b2 + side * s, EDGE, PAINT_Y + 0.015, white)
	# Walking feet painted on the first leg, every 3 m, pointing to the stairs
	var x := CRIB.x + 1.5
	while x < turn.x - 1.0:
		for k in 2:
			var foot := F.box(Vector3(0.22, 0.004, 0.11), white, Vector3(x + k * 0.35, PAINT_Y + 0.016, CRIB.y + (0.12 if k == 0 else -0.12)), false)
			root.add_child(foot)
		x += 3.0
	var words := _painted("STAIRS A", 120, Color("e9e8e2"), 3.0, WIDTH * 0.7)
	words.position = Vector3(turn.x - 2.6, PAINT_Y + 0.018, CRIB.y)
	root.add_child(words)
	# Stair B lands beside the truck bay: its gate gets a green walk-in from the street side, with
	# bollards between it and the trucks, and the hatched box sits on the far side, under the tower's
	# front, out of the trucks' swing
	var walk_a := Vector2(foot_b.x, foot_b.z - 0.6)
	var walk_b := Vector2(foot_b.x, foot_b.z + 3.2)
	_strip(root, walk_a, walk_b, WIDTH, HATCH_Y, green)
	for s2 in [-1.0, 1.0]:
		_strip(root, walk_a + Vector2(s2 * (WIDTH * 0.5 - EDGE * 0.5), 0), walk_b + Vector2(s2 * (WIDTH * 0.5 - EDGE * 0.5), 0), EDGE, HATCH_Y + 0.003, white)
	for k in 3:
		root.add_child(F.cylinder(0.09, 1.0, yellow, Vector3(walk_a.x - WIDTH * 0.5 - 0.3, 0.5, walk_a.y + 0.9 + k * 1.1)))
	var bw := 2.4
	var bd := 2.2
	var c := Vector2(foot_b.x + WIDTH * 0.5 + 0.25 + bw * 0.5, foot_b.z + bd * 0.5 - 0.6)
	for s in [Vector2(0, -1), Vector2(0, 1)]:
		_strip(root, c + Vector2(-bw * 0.5, s.y * bd * 0.5), c + Vector2(bw * 0.5, s.y * bd * 0.5), 0.12, HATCH_Y, yellow)
	for s in [-1.0, 1.0]:
		_strip(root, c + Vector2(s * bw * 0.5, -bd * 0.5), c + Vector2(s * bw * 0.5, bd * 0.5), 0.12, HATCH_Y, yellow)
	var t := -bw * 0.5 + 0.45
	while t < bw * 0.5 + bd - 0.3:
		# (diagonals at 45 degrees, clipped to the box)
		var p0 := Vector2(t, -bd * 0.5)
		var p1 := Vector2(t - bd, bd * 0.5)
		if p1.x < -bw * 0.5:
			p1 = Vector2(-bw * 0.5, -bd * 0.5 + (t + bw * 0.5))
		if p0.x > bw * 0.5:
			p0 = Vector2(bw * 0.5, -bd * 0.5 + (t - bw * 0.5))
		if p0.distance_to(p1) > 0.2:
			_strip(root, c + p0, c + p1, 0.1, HATCH_Y, yellow)
		t += 0.6
	var kc := _painted("KEEP CLEAR", 70, Color("ffc72c"), bw * 0.9, 0.4)
	kc.position = Vector3(c.x, HATCH_Y + 0.004, c.y + bd * 0.5 + 0.35)
	root.add_child(kc)
	var wk := _painted("STAIRS B", 70, Color("e9e8e2"), (walk_b.y - walk_a.y) * 0.6, WIDTH * 0.7)
	wk.position = Vector3(walk_b.x, HATCH_Y + 0.006, (walk_a.y + walk_b.y) * 0.5 + 0.4)
	wk.rotation.y = PI * 0.5
	root.add_child(wk)
	F.bake(root)
	return root

## A flat painted strip on the ground from `a` to `b` (x/z).
static func _strip(root: Node3D, a: Vector2, b: Vector2, w: float, y: float, m: Material, thick := 0.004) -> void:
	var d := b - a
	var s := F.box(Vector3(d.length(), thick, w), m, Vector3((a.x + b.x) * 0.5, y, (a.y + b.y) * 0.5), false)
	s.rotation.y = atan2(-d.y, d.x)
	root.add_child(s)

## Words painted flat on the ground, read from the street side (+z), as the TV camera looks.
static func _painted(text: String, size: int, color: Color, w: float, h: float) -> Label3D:
	var l := F.label3d(text, size, color)
	fit(l, w, h)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	l.outline_size = 0
	l.rotation.x = -PI * 0.5
	return l

## Shrinks a label's lettering (never grows it past its own size) so its text fits `w` x `h` metres:
## words stay inside their board, strip or box.
static func fit(l: Label3D, w: float, h: float) -> void:
	var px := ThemeDB.fallback_font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	if px <= 0.0:
		return
	l.pixel_size = minf(l.pixel_size, minf(w / px, h / (l.font_size * 1.15)))
