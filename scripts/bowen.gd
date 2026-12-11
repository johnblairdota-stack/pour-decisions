## The boom truck tutorial: a small footing poured off an SCP truck boom, as John saw it done at the
## Showgrounds, 574 Gregory Tce, Bowen Hills (1 Dec 2026; his photos and notes are in the project
## files, visuals/boom-pump-bowen-hills-1dec, and never go in git).
##
## The site is an excavated basement: a dig with shored walls and water-filled barriers along the
## top, and in it a footing between black formply forms braced with timber, starter bars standing
## up out of it with yellow safety caps, and pink nails on the forms at the finished height. The
## concrete goes in from a truck-mounted boom pump (boom_truck.gd) parked on the dig floor behind an
## orange mesh exclusion fence. It's one pour at ground level: main.gd runs it as the truck kit
## (`kit == "truck"`) with `bowen` set, and asks this file for the frame, the site and the words.
##
## Dev: `--boomtruck` starts on it (as `--tutorial` does the water tower).
extends RefCounted

const F := preload("res://scripts/factory.gd")
const LineScript := preload("res://scripts/line.gd")
const ZBoom := preload("res://scripts/zboom.gd")
const EdgesFirst := preload("res://scripts/edges_first.gd")

const TITLE := "BOWEN HILLS · THE FOOTING"
const LABEL := "BOWEN HILLS · FOOTING"
## The footing's outline, round the pour grid's centre (m): a strip footing 2.4 m wide along the
## back of the dig with a pile cap off its west end, as in John's photos.
const OUTLINE := [Vector2(-7.5, -3.6), Vector2(6.0, -3.6), Vector2(6.0, -1.2), Vector2(-3.5, -1.2),
	Vector2(-3.5, 2.6), Vector2(-7.5, 2.6)]
const PLAN := "Edges first: along the forms up to the pink nails, then fill the gap between."
const NAIL_H := 0.25        # the pink nail: the footing's finished height over its base, m
const FORM_TOP := 0.75      # the black formply stands this high
## The dig: its floor's the game's ground (y 0); its walls go up DIG_H to the street
const DIG := Rect2(-16.0, -11.0, 56.0, 33.0)
const DIG_H := 4.5

## The pour grid, the footing's frame, and the floor heights: one pour, its deck on the dig floor.
static func frame(g) -> void:
	g._use_tut_frame()
	# (its deck sits on the dig floor: level 1's slab is poured at ground level)
	g.base_y = 0.3 - g.FH

## Turns the site into the dig at Bowen Hills, once the kit's built.
static func site(g) -> void:
	for n in [g.get_node_or_null("Surrounds"), g.yard, g.west_podium, g.podium, g.hoist_mast, g.hoist_cage]:
		if n != null:
			(n as Node3D).visible = false
	for r in g._rect_rails:
		(r as Node3D).visible = false
	for h in g._hardstand:
		(h as Node3D).visible = false
	g.pour.set_poly(PackedVector2Array(OUTLINE))
	# Edges first up to the pink nail, then the middle; and the hand-held engine poker
	g.pour.rule = EdgesFirst.new(g)
	g.pour.BAYS = 1   # (it's one small footing: the edges first, then the middle, no bays)
	if g.poker != null:
		g.poker.use_engine()
	# (SCP's boom is white: the turret too)
	for c in g.yaw_node.get_children():
		if String(c.name).begins_with("BoomTurret"):
			c.queue_free()
			var t := F.prop("BoomTurret", ZBoom.white_kit(), F.TOWERS)
			g.yaw_node.add_child(t)
			break
	# (the steps out of the dig stand where the hoist did)
	for key in ["hoist", "hoist_g"]:
		var st: Dictionary = g.stations.get(key, {})
		if st.has("label") and st["label"] is Label3D:
			(st["label"] as Label3D).text = "STEPS"
	# The truck's own start-up and wash back (ops.gd), and its boom folded on the truck till it's up
	if g.ops != null:
		g.ops.use_truck()
	if g.climb != null:
		g.climb.park_fold = 1.0
	g._park_f = 1.0
	_grate(g)
	var root := Node3D.new()
	root.name = "BowenHills"
	g.add_child(root)
	_dig(root)
	_footing(root, g)
	_fence(root)
	_skyline(root)

## The grate across the hopper: the agitator driver fills it no higher than this (John: "no higher
## than the gate"), which is the top line of the hopper's band.
static func _grate(g) -> void:
	var hop := g.line.hopper_fill.get_parent() as Node3D
	var y: float = 0.95 + g.line.HOP_BAND.y * 0.8 + 0.06
	var steel := F.color_mat(Color("2a2d31"))
	for i in 7:
		hop.add_child(F.box(Vector3(0.05, 0.05, 1.75), steel, Vector3(-0.72 + 0.24 * i, y, 0)))
	for k in [-0.5, 0.5]:
		hop.add_child(F.box(Vector3(1.55, 0.04, 0.05), steel, Vector3(0, y + 0.02, k)))
	if g.line.hopper_label != null:
		g.line.hopper_label.text = "HOPPER · FILL TO THE GRATE"

## The dig: a sandy floor, shored walls (timber lagging between steel soldier piles, shotcrete where
## it's rock), red and white water-filled barriers along the top, and the street level beyond.
static func _dig(root: Node3D) -> void:
	var floor_mat := F.color_mat(Color("a89c86"))
	root.add_child(F.box(Vector3(DIG.size.x, 0.4, DIG.size.y), floor_mat, Vector3(DIG.get_center().x, -0.2, DIG.get_center().y), false))
	# (worn gravel where the trucks drive in and the pump stands)
	root.add_child(F.box(Vector3(22.0, 0.02, 15.0), F.color_mat(Color("9c9a92")), Vector3(22.0, 0.01, 6.0), false))
	var top := F.color_mat(Color("8c8a7c"))
	var out := 300.0
	# The street level all round, up at DIG_H
	var x0 := DIG.position.x
	var x1 := DIG.end.x
	var z0 := DIG.position.y
	var z1 := DIG.end.y
	root.add_child(F.box(Vector3(out * 2.0, 0.5, out), top, Vector3(DIG.get_center().x, DIG_H - 0.25, z0 - out * 0.5), false))
	root.add_child(F.box(Vector3(out * 2.0, 0.5, out), top, Vector3(DIG.get_center().x, DIG_H - 0.25, z1 + out * 0.5), false))
	root.add_child(F.box(Vector3(out, 0.5, DIG.size.y), top, Vector3(x0 - out * 0.5, DIG_H - 0.25, DIG.get_center().y), false))
	root.add_child(F.box(Vector3(out, 0.5, DIG.size.y), top, Vector3(x1 + out * 0.5, DIG_H - 0.25, DIG.get_center().y), false))
	var lag := F.color_mat(Color("9a7a55"))
	var shot := F.color_mat(Color("aaa59a"))
	var pile := F.color_mat(Color("4a4c50"))
	var walls := Node3D.new()
	walls.name = "DigWalls"
	root.add_child(walls)
	# [from, to, inward normal]
	var sides := [[Vector2(x0, z0), Vector2(x1, z0), Vector2(0, 1)], [Vector2(x0, z1), Vector2(x1, z1), Vector2(0, -1)],
		[Vector2(x0, z0), Vector2(x0, z1), Vector2(1, 0)], [Vector2(x1, z0), Vector2(x1, z1), Vector2(-1, 0)]]
	for si in sides.size():
		var a: Vector2 = sides[si][0]
		var b: Vector2 = sides[si][1]
		var nrm: Vector2 = sides[si][2]
		var ln := a.distance_to(b)
		var along_x := absf(b.x - a.x) > absf(b.y - a.y)
		var mid := (a + b) * 0.5
		# (the north and west walls are timber lagging, the others shotcrete over rock)
		var m := lag if si in [0, 2] else shot
		walls.add_child(F.box(Vector3(ln, DIG_H, 0.3) if along_x else Vector3(0.3, DIG_H, ln), m, Vector3(mid.x, DIG_H * 0.5, mid.y)))
		if si in [0, 2]:
			for k in int(ln / 2.4) + 1:
				var p := a.lerp(b, k * 2.4 / ln) + nrm * 0.18
				walls.add_child(F.box(Vector3(0.3, DIG_H, 0.3), pile, Vector3(p.x, DIG_H * 0.5, p.y)))
			for y in [1.0, 2.0, 3.0, 4.0]:
				var lp := mid + nrm * 0.16
				walls.add_child(F.box(Vector3(ln, 0.04, 0.04) if along_x else Vector3(0.04, 0.04, ln), F.color_mat(Color("6e5236")), Vector3(lp.x, y, lp.y)))
		# Barriers along the top, red and white by turns
		var n := int(ln / 1.9)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n) - nrm * 0.9
			var bar := F.box(Vector3(1.75, 0.95, 0.5) if along_x else Vector3(0.5, 0.95, 1.75), F.color_mat(Color("e0332b") if k % 3 != 2 else Color("f4f4f0")), Vector3(p.x, DIG_H + 0.475, p.y))
			walls.add_child(bar)
		# ...and the site hoarding behind them, in blue
		var hp := mid - nrm * 2.0
		walls.add_child(F.box(Vector3(ln, 2.4, 0.08) if along_x else Vector3(0.08, 2.4, ln), F.color_mat(Color("2b6cb0")), Vector3(hp.x, DIG_H + 1.2, hp.y)))
	F.bake(walls)
	# A ramp down into the dig for the trucks, in its east wall
	var ramp := F.box(Vector3(14.0, 0.4, 7.0), floor_mat, Vector3(x1 + 6.0, DIG_H * 0.5 - 0.2, 12.0))
	ramp.rotation.z = atan2(DIG_H, 14.0)
	root.add_child(ramp)

## The footing's forms: black formply standing up round the outline, timber walers and braces on the
## outside, starter bars up out of it with yellow safety caps, and the pink nails at finished height.
static func _footing(root: Node3D, g) -> void:
	var fp := Node3D.new()
	fp.name = "FootingForms"
	fp.position = Vector3(g.SC.x, g.deck_top(), g.SC.z)
	root.add_child(fp)
	var ply := F.color_mat(Color("23262a"))
	var timber := F.color_mat(Color("c8913f"))
	var bar := F.color_mat(Color("8a4b2a"))
	var cap := F.color_mat(Color("ffd21f"))
	var pink := F.color_mat(Color("ff4fa3"), false, Color("ff2f8f"))
	var steel := F.color_mat(Color("b8bcc0"))
	var ring := PackedVector2Array(OUTLINE)
	var n := ring.size()
	# (which way is out of the footing, for each edge)
	var sgn := 1.0 if _area(ring) > 0.0 else -1.0
	for j in n:
		var a: Vector2 = ring[j]
		var b: Vector2 = ring[(j + 1) % n]
		var d := (b - a).normalized()
		var outn := Vector2(d.y, -d.x) * sgn
		var ln := a.distance_to(b)
		var mid := (a + b) * 0.5
		var ang := atan2(-d.y, d.x)
		var face := mid + outn * 0.05
		var wall := F.box(Vector3(ln + 0.1, FORM_TOP, 0.05), ply, Vector3(face.x, FORM_TOP * 0.5, face.y))
		wall.rotation.y = ang
		fp.add_child(wall)
		for y in [0.2, 0.55]:
			var wp := mid + outn * 0.13
			var w := F.box(Vector3(ln + 0.2, 0.1, 0.1), timber, Vector3(wp.x, y, wp.y))
			w.rotation.y = ang
			fp.add_child(w)
		# Braces out to stakes in the ground, every metre and a half
		var nb := maxi(1, int(ln / 1.5))
		for k in nb:
			var p := a.lerp(b, (k + 0.5) / nb)
			var top3 := Vector3(p.x + outn.x * 0.18, 0.6, p.y + outn.y * 0.18)
			var foot3 := Vector3(p.x + outn.x * 0.9, -0.3, p.y + outn.y * 0.9)
			fp.add_child(F.beam(top3, foot3, 0.08, timber))
		# Starter bars along the edge, inside the form, capped
		var ns := int(ln / 0.45)
		for k in ns:
			var p := a.lerp(b, (k + 0.5) / ns) - outn * 0.22
			fp.add_child(F.cylinder(0.014, 1.15, bar, Vector3(p.x, 0.575, p.y), 5))
			fp.add_child(F.sphere(0.055, cap, Vector3(p.x, 1.15, p.y), true))
		# The pink nails: a squirt of pink paint on the form's inside face, the nail at finished height
		var nn := maxi(1, int(ln / 3.0))
		for k in nn:
			var p := a.lerp(b, (k + 0.5) / nn) + outn * 0.02
			var mark := F.box(Vector3(0.22, 0.4, 0.01), pink, Vector3(p.x, NAIL_H + 0.02, p.y), false)
			mark.rotation.y = ang
			fp.add_child(mark)
			var nail := F.cylinder(0.012, 0.1, steel, Vector3(p.x - outn.x * 0.04, NAIL_H, p.y - outn.y * 0.04), 5)
			nail.rotation = Vector3(PI * 0.5, ang, 0)
			fp.add_child(nail)
	F.bake(fp)

static func _area(r: PackedVector2Array) -> float:
	var a := 0.0
	for i in r.size():
		var p: Vector2 = r[i]
		var q: Vector2 = r[(i + 1) % r.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5

## The pump's exclusion zone: orange mesh fence round the truck (open at the back, where the
## agitators back on), its "keep out" words on the truck's outrigger boxes, and the danger sign.
static func _fence(root: Node3D) -> void:
	var fence := Node3D.new()
	fence.name = "ExclusionFence"
	root.add_child(fence)
	var frame := F.color_mat(Color("ff6a13"))
	var mesh := F.flat_mat(Color(1.0, 0.45, 0.1, 0.35))
	mesh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.cull_mode = BaseMaterial3D.CULL_DISABLED
	# (in the pump's frame: along the truck, across it)
	var runs := [[Vector2(-7.4, -4.6), Vector2(-7.4, 4.6)], [Vector2(-7.4, -4.6), Vector2(1.6, -4.6)],
		[Vector2(-7.4, 4.6), Vector2(-2.6, 4.6)]]
	for r in runs:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var n := maxi(1, int(a.distance_to(b) / 2.4))
		for k in n:
			var pa := LineScript.pf(lerpf(a.x, b.x, float(k) / n), lerpf(a.y, b.y, float(k) / n))
			var pb := LineScript.pf(lerpf(a.x, b.x, float(k + 1) / n), lerpf(a.y, b.y, float(k + 1) / n))
			var mid := (pa + pb) * 0.5
			var ln := pa.distance_to(pb)
			var ang := atan2(-(pb.z - pa.z), pb.x - pa.x)
			var panel := Node3D.new()
			panel.position = mid
			panel.rotation.y = ang
			panel.add_child(F.box(Vector3(ln - 0.08, 1.7, 0.02), mesh, Vector3(0, 0.95, 0), false))
			for y in [0.1, 1.8]:
				panel.add_child(F.box(Vector3(ln - 0.05, 0.05, 0.05), frame, Vector3(0, y, 0)))
			for x in [-ln * 0.5 + 0.05, ln * 0.5 - 0.05]:
				panel.add_child(F.box(Vector3(0.05, 1.75, 0.05), frame, Vector3(x, 0.92, 0)))
				panel.add_child(F.box(Vector3(0.6, 0.1, 0.25), F.color_mat(Color("2a2c30")), Vector3(x, 0.05, 0)))
			fence.add_child(panel)
	# The danger sign at the fence's corner
	var sign := Node3D.new()
	sign.position = LineScript.pf(-2.0, 5.3)
	sign.rotation.y = LineScript.PUMP_YAW + PI * 0.5
	sign.add_child(F.box(Vector3(0.8, 1.1, 0.04), F.color_mat(Color("f4f4f0")), Vector3(0, 0.75, 0)))
	sign.add_child(F.box(Vector3(0.8, 0.22, 0.05), F.color_mat(Color("d11f26")), Vector3(0, 1.19, 0)))
	var words := Label3D.new()
	words.text = "DANGER\n\nCONCRETE\nPUMP IN\nOPERATION"
	words.font_size = 40
	words.pixel_size = 0.0045
	words.modulate = Color("1a1a1a")
	words.outline_size = 0
	words.position = Vector3(0, 0.85, 0.03)
	sign.add_child(words)
	fence.add_child(sign)

## Beyond the dig: the big fig trees along Gregory Tce, the towers of Bowen Hills and the city.
static func _skyline(root: Node3D) -> void:
	var sky := Node3D.new()
	sky.name = "BowenSkyline"
	root.add_child(sky)
	var leaf := F.color_mat(Color("3f6b2e"))
	var leaf2 := F.color_mat(Color("4f7d36"))
	var trunk := F.color_mat(Color("6b5a48"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	for i in 16:
		var x := lerpf(DIG.position.x - 4.0, DIG.end.x + 4.0, i / 15.0) + rng.randf_range(-1.5, 1.5)
		var z := DIG.position.y - rng.randf_range(5.0, 12.0)
		sky.add_child(F.cylinder(0.5, 5.0, trunk, Vector3(x, DIG_H + 2.5, z), 8))
		var r := rng.randf_range(4.0, 6.5)
		var crown := F.sphere(r, leaf if i % 2 == 0 else leaf2, Vector3(x, DIG_H + 5.0 + r * 0.6, z))
		crown.scale.y = 0.6
		sky.add_child(crown)
	# The round tower with its domed top (as in the photos, north over the trees), and the mid-rise
	# apartments round about
	var glass := F.window_mat(Color("c9c3b6"), 0.0, 0.0, Color("6c7a86"))
	var tower := F.cylinder(11.0, 120.0, glass, Vector3(-40.0, DIG_H + 60.0, -95.0), 28)
	sky.add_child(tower)
	sky.add_child(F.sphere(11.5, F.color_mat(Color("b7b1a3")), Vector3(-40.0, DIG_H + 120.0, -95.0), true))
	for b in [[Vector3(55.0, 0, -70.0), Vector3(30, 38, 18)], [Vector3(85.0, 0, -20.0), Vector3(22, 30, 26)],
			[Vector3(-90.0, 0, -30.0), Vector3(26, 45, 20)], [Vector3(20.0, 0, 75.0), Vector3(40, 22, 20)],
			[Vector3(-60.0, 0, 60.0), Vector3(24, 28, 24)]]:
		var at: Vector3 = b[0]
		var sz: Vector3 = b[1]
		sky.add_child(F.box(sz, F.window_mat(Color("e4e2dc"), 0.0, 0.0, Color("5f7180")), Vector3(at.x, DIG_H + sz.y * 0.5, at.z)))
	# A piling rig in the next part of the dig: crawler tracks, a blue lattice mast
	var rig := Node3D.new()
	rig.position = Vector3(32.0, 0, -11.0)
	rig.add_child(F.box(Vector3(5.0, 1.0, 4.0), F.color_mat(Color("2f3236")), Vector3(0, 0.5, 0)))
	rig.add_child(F.box(Vector3(3.2, 2.0, 2.8), F.color_mat(Color("e9ecef")), Vector3(0.4, 2.0, 0)))
	var mast := F.lattice_section(22.0, 0.9)
	mast.position = Vector3(-1.8, 1.0, 0)
	rig.add_child(mast)
	for c in mast.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = F.color_mat(Color("2a6fd6"))
	sky.add_child(rig)

## The footing once it's gone off: grey concrete up to the pink nails, inside the forms.
static func lock(g, floor_node: Node3D) -> void:
	var slab := F.prism(PackedVector2Array(OUTLINE), 0.0, NAIL_H, F.color_mat(Color("b5b6b3")))
	slab.position = Vector3(g.SC.x, g.FH - 0.3, g.SC.z)
	floor_node.add_child(slab)

## The pour's line on the TV: the edges first, then the middle.
static func task(g) -> String:
	if g.pour.rule != null and not g.pour.rule.up:
		return "edges first, up to the pink nails"
	return "fill the gap between"

## The words when it's done.
static func done_text(g, medal_line: String) -> String:
	# (no hard line breaks inside a sentence: they wrapped badly on the TV. Round 6)
	return ("Bowen Hills · boom truck tutorial done\n" +
		"A small footing at the Showgrounds, poured off an SCP truck boom: legs out, pads down (dunnage under the " +
		"side it pours to), the hopper sprayed and the boom up in an A, the hose pinched and lifted, the concrete " +
		"up to the pink nails, then the sponge washed back to the pin, the legs in and a waste bag under the hopper's door.\n\n" +
		"Your crew: $%s · %s\n%s%s" % [g.hud._thousands(g.score.total), g.score.rank_name(), medal_line, g._people_line()] +
		"Start again from the pause menu, and pick a tower for the real job")
