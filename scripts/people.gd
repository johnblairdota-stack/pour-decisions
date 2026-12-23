## The public round Riverlight on a pour morning: walkers with a coffee,
## dog walkers, joggers and cyclists on the park paths and the riverwalk,
## someone pushing a pram, commuters waiting on the CityCat pontoon and a
## few sidewalk supers watching the pour from the path. The models are
## tools/blender/people.py (assets/people/people.glb); scripts/surrounds.gd
## makes one of these with the map's paths.
extends Node3D

const PerfClock := preload("res://scripts/perf.gd")

const F := preload("res://scripts/factory.gd")
const Water := preload("res://scripts/water.gd")
const Terrain := preload("res://scripts/terrain.gd")
const LIB := "res://assets/people/people.glb"
const NEAR := 450.0          # paths this close to the site get people
const SEE := 320.0           # nobody's drawn or animated further from the camera than this
const WALKERS := 24

const SKIN := [Color("f2c9a0"), Color("e8b48a"), Color("c98d62"), Color("a8714a"), Color("7a4d32"), Color("f6d8bd")]
const HAIR := [Color("2a1d14"), Color("4a3422"), Color("6b4a2b"), Color("a8783f"), Color("d8b46a"), Color("8a8a88"),
	Color("1a1a1a")]
const TOPS := [Color("f4f4f2"), Color("1f2d4a"), Color("4f8fd6"), Color("e85d75"), Color("3fb58a"), Color("f2c14e"),
	Color("8d6cc8"), Color("2b2f36"), Color("ff7a45"), Color("9cc9e8"), Color("c4d96a")]
const BOTTOMS := [Color("1d1f24"), Color("2f3a4c"), Color("4a5a78"), Color("b9a57e"), Color("6b6f75"), Color("3a5f8f")]
const SHOES := [Color("f4f4f2"), Color("1d1f24"), Color("ff5a5a"), Color("4f8fd6"), Color("c4c8cc")]
const CAPS := [Color("d9302c"), Color("1f2d4a"), Color("f4f4f2"), Color("2f6f5a"), Color("e8a33a")]
const BIKES := [Color("1f6f8f"), Color("d9302c"), Color("2b2f36"), Color("e8e6df"), Color("3fb58a")]
const DOGS := [[Color("b07a45"), Color("5a3a22")], [Color("2b2622"), Color("e8e2d6")], [Color("d8b46a"), Color("a8783f")],
	[Color("8a8a88"), Color("2b2622")]]

## kind: [share of walkers, speed m/s, stride (legs' swing a metre)]
const KINDS := {
	"walk": [0.32, 1.25, 4.6], "coffee": [0.14, 1.1, 4.6], "dog": [0.2, 1.0, 4.6], "jog": [0.18, 2.7, 3.6],
	"bike": [0.11, 5.0, 2.2], "pram": [0.05, 1.0, 4.6],
}

## How much room each takes on the path, side to side (a dog walker's dog
## trots beside them, a pram's pushed out in front)
const ROOM := {"walk": 0.4, "coffee": 0.4, "dog": 0.8, "jog": 0.45, "bike": 0.55, "pram": 0.6}
const KEEP_LEFT := {"walk": 0.8, "coffee": 0.8, "dog": 0.5, "jog": 0.8, "bike": 1.2, "pram": 0.8}

static var _lib: Node
static var _mats := {}

var _walkers: Array = []     # each a Dictionary: see _walker()
var _idlers: Array = []      # [node, base yaw, phase]
var _t := 0.0

## Makes the people for the map `d` under `root`. `keep_clear` is false where
## people mustn't go (the site, the truck road).
static func build(root: Node3D, d: Dictionary, keep_clear: Callable, rng: RandomNumberGenerator) -> Node3D:
	var p: Node3D = (load("res://scripts/people.gd") as GDScript).new()
	p.name = "People"
	root.add_child(p)
	p.setup(d, keep_clear, rng)
	return p

func setup(d: Dictionary, keep_clear: Callable, rng: RandomNumberGenerator) -> void:
	var routes := _routes(d, keep_clear)
	if routes.is_empty():
		return
	var long: Array = routes.filter(func(r): return r["len"] > 220.0)
	for i in WALKERS:
		var kind := _pick_kind(rng)
		var pool: Array = long if kind in ["jog", "bike"] and not long.is_empty() else routes
		_walkers.append(_walker(kind, pool[rng.randi() % pool.size()], rng))
		_step(_walkers[-1], 0.0, Vector3.ZERO)
	_supers(d, keep_clear, rng)
	_commuters(d, rng)

# ------------------------------------------------------------------ routes

## The map's footpaths and cycleways near the site, as routes to walk up and
## down, cut where they'd cross the site.
static func _routes(d: Dictionary, keep_clear: Callable) -> Array:
	var out: Array = []
	for p in d.get("paths", []):
		if p["kind"] == "steps":
			continue
		var run := PackedVector2Array()
		for q in p["pts"]:
			var v := Vector2(q[0], q[1])
			if v.length() < NEAR and keep_clear.call(v):
				run.append(v)
			else:
				_add_route(out, run)
				run = PackedVector2Array()
		_add_route(out, run)
	return out

static func _add_route(out: Array, pts: PackedVector2Array) -> void:
	if pts.size() < 2:
		return
	var cum := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
	if cum[cum.size() - 1] > 40.0:
		out.append({"pts": pts, "cum": cum, "len": cum[cum.size() - 1]})

## Where a route is `s` metres along: [point, direction].
static func _at(r: Dictionary, s: float) -> Array:
	var cum: PackedFloat32Array = r["cum"]
	var pts: PackedVector2Array = r["pts"]
	var i := 1
	while i < cum.size() - 1 and cum[i] < s:
		i += 1
	var a := pts[i - 1]
	var b := pts[i]
	var seg := maxf(cum[i] - cum[i - 1], 0.001)
	return [a.lerp(b, clampf((s - cum[i - 1]) / seg, 0.0, 1.0)), (b - a).normalized()]

static func _pick_kind(rng: RandomNumberGenerator) -> String:
	var x := rng.randf()
	for k in KINDS:
		x -= float(KINDS[k][0])
		if x <= 0.0:
			return k
	return "walk"

# ------------------------------------------------------------------ people

## A dressed person: their own colours, hair and extras.
static func person(rng: RandomNumberGenerator, kind := "walk") -> Node3D:
	if _lib == null:
		_lib = (load(LIB) as PackedScene).instantiate()
	var n: Node3D = _lib.get_node("Person").duplicate()
	var per := {
		"top": TOPS[rng.randi() % TOPS.size()], "bottoms": BOTTOMS[rng.randi() % BOTTOMS.size()],
		"shoes": SHOES[rng.randi() % SHOES.size()], "skin": SKIN[rng.randi() % SKIN.size()],
		"hair": HAIR[rng.randi() % HAIR.size()], "cap": CAPS[rng.randi() % CAPS.size()],
	}
	per["lips"] = (per["skin"] as Color).lerp(Color("a03c3c"), 0.32)
	per["brow"] = (per["hair"] as Color).darkened(0.25)
	# Their build, then what they're wearing: the rest of the parts in the file are dropped
	var on: Array = []
	var long_hair := rng.randf() < 0.45
	var build := "fem"
	if long_hair:
		on.append(["Look_fem_ponytail", "Look_fem_bun", "Look_fem_long"][rng.randi() % 3] if kind != "jog" else "Look_fem_ponytail")
	else:
		build = ["avg", "lean", "avg", "belly"][rng.randi() % 4] if kind != "jog" else ["avg", "lean"][rng.randi() % 2]
		on.append("Look_%s_%s" % [build, "short" if rng.randf() < 0.7 else "buzz"])
		if rng.randf() < 0.25:
			on.append("Look_%s_beard" % build)
	var sleeves := false
	var pants := false
	if kind == "jog":
		if rng.randf() < 0.5:
			on.append("Look_cap")
		if rng.randf() < 0.4 and not "Look_cap" in on:
			on.append("Look_headphones")
	else:
		var r := rng.randf()
		# (a hat sits over clipped or tied-back hair, not a full head of it)
		if r < 0.3 and not "Look_fem_bun" in on:
			on.append("Look_cap" if r < 0.18 else "Look_bucket")
			on.erase("Look_%s_short" % build)
			if build != "fem":
				on.append("Look_%s_buzz" % build)
		if rng.randf() < 0.3:
			on.append("Look_sunnies")
		if rng.randf() < 0.3 and kind in ["walk", "bike"]:
			on.append("Look_%s_backpack" % build)
		sleeves = rng.randf() < 0.35 and kind != "bike"
		pants = rng.randf() < 0.45
	if kind == "coffee":
		on.append("Hold_coffee")
	elif kind == "dog":
		on.append("Hold_lead")
	for p in ["Torso", "Face"]:
		on.append("Fit_%s_%s" % [build, p])
	for side in ["L", "R"]:
		for p in (["Sleeve", "Cuff"] if sleeves else ["Tee", "Fore"]) + (["Pants", "Leg"] if pants else ["Shorts", "Shin"]):
			on.append("Fit_%s_%s%s" % [build, p, side])
	for c in _all(n):
		var nm := String(c.name)
		if nm == "Hold_phone":
			c.visible = false
		elif nm.begins_with("Look_") or nm.begins_with("Hold_") or nm.begins_with("Fit_"):
			if nm in on:
				c.visible = true
			else:
				c.free()
	_paint(n, per)
	for side in ["L", "R"]:
		(n.get_node("Arm" + side) as Node3D).rotation.z = -0.07 if side == "L" else 0.07
		_bend(n, side, 0.05, -0.18)
	n.scale = Vector3.ONE * rng.randf_range(0.92, 1.04)
	_far(n)
	return n

# ------------------------------------------------------------------ joints

## (tools/blender/crew.py: hip to knee, knee to the sole; shoulder to elbow, elbow to the palm)
const THIGH := 0.457
const SHIN := 0.55
const UPPER := 0.252
const FORE := 0.335
const HIP_Y := 0.977
const SHOULDER := Vector2(1.457, 0.016)      # y, z

## An arm: the shoulder's swing and the elbow's bend.
static func _bend(n: Node3D, side: String, a: float, elbow: float) -> void:
	var arm := n.get_node("Arm" + side) as Node3D
	arm.rotation.x = a
	(arm.get_node("Elbow" + side) as Node3D).rotation.x = elbow

## Legs swung by `l` and `r` at the hip, knees bent to suit; the hips settle so a shoe stays on the ground.
static func _legs(n: Node3D, l: float, r: float, lift := 1.15) -> void:
	var reach := 0.0
	for q in [["L", l], ["R", r]]:
		var t: float = q[1]
		var k := t * lift + 0.04 if t > 0.0 else 0.06
		var leg := n.get_node("Leg" + String(q[0])) as Node3D
		leg.rotation.x = t
		(leg.get_node("Knee" + String(q[0])) as Node3D).rotation.x = k
		reach = maxf(reach, THIGH * cos(t) + SHIN * cos(t + k))
	n.position.y -= clampf(THIGH + SHIN - reach, 0.0, 0.2) * n.scale.y

## Two bones of length `a` and `b` reaching from a joint to `to` (forward, down from it):
## [the first's swing, the second's bend]. `way` is 1 for a knee, -1 for an elbow.
static func _reach(to: Vector2, a: float, b: float, way: float) -> Vector2:
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.002)
	var line := -atan2(to.x, to.y)
	var bend := PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	var first := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	return Vector2(line - way * first, way * bend)

static func _model(name: String, per: Dictionary) -> Node3D:
	if _lib == null:
		_lib = (load(LIB) as PackedScene).instantiate()
	var n: Node3D = _lib.get_node(name).duplicate()
	_paint(n, per)
	_far(n)
	return n

static func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out

static func _paint(n: Node, per: Dictionary) -> void:
	for c in _all(n):
		if not c is MeshInstance3D:
			continue
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var key := src.resource_name if src != null else ""
			var col: Color = per.get(key, _default(key))
			mi.set_surface_override_material(i, _mat(col, key in ["top", "bottoms", "skin", "hair", "cap", "dog", "frame", "pram"], key))

static func _default(key: String) -> Color:
	return {"sole": Color("e9e7e1"), "sock": Color("f4f4f2"), "eye": Color("151515"), "eye_white": Color("eeeae2"),
		"hair_tie": Color("2a2a2a"), "lens": Color("10151d"), "pack": Color("2b2f36"), "cup": Color("f4f1ea"),
		"cup_band": Color("a87b4f"), "cup_lid": Color("3a3d42"), "phone": Color("1d1f22"), "screen": Color("bfe0f2"),
		"lead": Color("d9302c"), "nose": Color("1d1d1d"),
		"tyre": Color("2a2a2a"), "rim": Color("b9bdc0"), "seat": Color("1d1d1d"), "steel": Color("a9b0b5"),
		"pram_hood": Color("4a6278"), "dog": Color("b07a45"), "dog_dark": Color("5a3a22"),
		"frame": Color("1f6f8f"), "pram": Color("34495e")}.get(key, Color.MAGENTA)

static func _mat(c: Color, outlined: bool, key := "") -> Material:
	# (a grubby shirt, not a grubby face)
	var paint := 0.45 if key in ["skin", "lips", "eye", "eye_white"] else 1.0
	var k := "%s%s%s" % [c.to_html(false), outlined, paint]
	if not _mats.has(k):
		var m := F.color_mat(c, outlined).duplicate() as ShaderMaterial
		m.set_shader_parameter("vc_ao", F.VC_AO)
		var tex := F.paint_tex(LIB)
		if tex != null:
			m.set_shader_parameter("paint_tex", tex)
			m.set_shader_parameter("paint", paint)
		_mats[k] = m
	return _mats[k]

## Not drawn past SEE from the camera.
static func _far(n: Node) -> void:
	for c in _all(n):
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visibility_range_end = SEE
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ walkers

func _walker(kind: String, route: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var n := person(rng, kind)
	add_child(n)
	var w := {"kind": kind, "node": n, "route": route, "s": rng.randf() * float(route["len"]),
		"dir": 1.0 if rng.randf() < 0.5 else -1.0, "speed": float(KINDS[kind][1]) * rng.randf_range(0.85, 1.15),
		"phase": rng.randf() * TAU, "pause": 0.0, "yaw": 0.0, "side": 1.6,
		"lat": float(KEEP_LEFT[kind]), "v": 0.0, "c": Vector2.ZERO, "fwd": Vector2.ZERO}
	w["v"] = w["speed"]
	if kind == "dog":
		var cols: Array = DOGS[rng.randi() % DOGS.size()]
		var dg := _model("Dog", {"dog": cols[0], "dog_dark": cols[1]})
		dg.scale = Vector3.ONE * rng.randf_range(0.8, 1.15)
		add_child(dg)
		w["dog"] = dg
	elif kind == "bike":
		var bk := _model("Bicycle", {"frame": BIKES[rng.randi() % BIKES.size()]})
		add_child(bk)
		w["bike"] = bk
	elif kind == "pram":
		var pr := _model("Pram", {"pram": TOPS[rng.randi() % TOPS.size()].darkened(0.3)})
		add_child(pr)
		w["pram"] = pr
	return w

## (timed for the F4 readout's list of what the frame went on)
func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_frame_work(delta)
	PerfClock.took("street crowd", _t0)

func _frame_work(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	for w in _walkers:
		if not w.get("down", false):
			_make_way(w, delta)
	for w in _walkers:
		# (knocked over by a ute: explore's crash.gd has them till they're up)
		if not w.get("down", false):
			_step(w, delta, eye)
	for it in _idlers:
		var n: Node3D = it[0]
		if _dist(n, eye) > SEE:
			continue
		var ph: float = it[2]
		(n.get_node("Head") as Node3D).rotation.y = sin(_t * 0.4 + ph) * 0.5
		# now and then someone points at the pour
		if it.size() > 3:
			var point := fmod(_t + ph * 7.0, 14.0) < 2.5
			var arm := n.get_node("ArmR") as Node3D
			arm.rotation.x = lerpf(arm.rotation.x, -1.5 if point else 0.05, minf(1.0, delta * 4.0))
			var el := arm.get_node("ElbowR") as Node3D
			el.rotation.x = lerpf(el.rotation.x, -0.05 if point else -0.18, minf(1.0, delta * 4.0))

## Passing on the path without walking through each other: step aside for
## anyone coming the other way, and on catching someone up (or the few
## stood watching the pour), go round them if the way's clear, otherwise
## drop in behind at their pace. (Judged on the path's middle line, so
## someone part way round doesn't cut back in until they're past.)
func _make_way(w: Dictionary, delta: float) -> void:
	var c: Vector2 = w["c"]
	var fwd: Vector2 = w["fwd"]
	var kind: String = w["kind"]
	var v: float = w["speed"]
	var reach := minf(3.0 + v * 2.0, 13.0)
	var lead := -1.0
	var lead_v := 0.0
	var oncoming := false
	for o in _walkers:
		if is_same(o, w):
			continue
		var d: Vector2 = (o["c"] as Vector2) - c
		var along := d.dot(fwd)
		if along < -1.8 or along > reach or absf(d.cross(fwd)) > 1.0:
			continue
		var moving := float(o["pause"]) <= 0.0
		if moving and (o["fwd"] as Vector2).dot(fwd) < 0.0:
			if along > 0.0:
				oncoming = true
		else:
			var ov: float = o["v"] if moving else 0.0
			if ov < v - 0.05 and (lead < 0.0 or along < lead):
				lead = maxf(along, 0.0)
				lead_v = ov
	for it in _idlers:
		if not (it[0] as Node).has_meta("on_path"):
			continue
		var n: Node3D = it[0]
		var d := Vector2(n.position.x, n.position.z) - c
		var along := d.dot(fwd)
		if along > -1.8 and along < reach and absf(d.cross(fwd)) < 1.6 and (lead < 0.0 or along < lead):
			lead = maxf(along, 0.0)
			lead_v = 0.0
	var lat := float(KEEP_LEFT[kind])
	if oncoming:
		lat += 0.6
	if lead >= 0.0:
		if not oncoming:
			# out round them, on the right
			lat -= 1.5 + float(ROOM[kind])
		else:
			# wait behind for the way to clear
			v = minf(v, lead_v + maxf(lead - 1.6, 0.0) * 0.6)
	w["lat"] = move_toward(float(w["lat"]), lat, delta * 1.4)
	w["v"] = move_toward(float(w["v"]), v, delta * 3.0)

static func _dist(n: Node3D, eye: Vector3) -> float:
	return (n.global_position if n.is_inside_tree() else n.position).distance_to(eye)

func _step(w: Dictionary, delta: float, eye: Vector3) -> void:
	var r: Dictionary = w["route"]
	var n: Node3D = w["node"]
	var kind: String = w["kind"]
	var far := _dist(n, eye) > SEE
	if float(w["pause"]) > 0.0:
		w["pause"] = float(w["pause"]) - delta
		if not far:
			_pose(w, 0.0, delta)
		return
	var v: float = w["v"]
	var s: float = float(w["s"]) + v * float(w["dir"]) * delta
	if s < 0.0 or s > float(r["len"]):
		# the end of the path: turn round (a dog walker stops for a sniff first)
		s = clampf(s, 0.0, float(r["len"]))
		w["dir"] = -float(w["dir"])
		if kind in ["walk", "dog", "coffee"]:
			w["pause"] = randf_range(1.5, 6.0)
	w["s"] = s
	var at := _at(r, s)
	var p: Vector2 = at[0]
	var fwd: Vector2 = (at[1] as Vector2) * float(w["dir"])
	# keep to the left, as Queenslanders do
	w["c"] = p
	w["fwd"] = fwd
	var off := Vector2(fwd.y, -fwd.x) * float(w["lat"])
	p += off
	var yaw := atan2(fwd.x, fwd.y)
	w["yaw"] = lerp_angle(float(w["yaw"]), yaw, minf(1.0, delta * 5.0))
	# (on the real ground: scripts/terrain.gd)
	var gy := Terrain.y(p)
	w["gy"] = gy
	if far:
		n.position = Vector3(p.x, gy, p.y)
		return
	var ry: float = w["yaw"]
	var dir3 := Vector3(sin(ry), 0, cos(ry))
	match kind:
		"bike":
			var bk: Node3D = w["bike"]
			bk.position = Vector3(p.x, gy, p.y)
			bk.rotation.y = ry
			w["phase"] = float(w["phase"]) + delta * v / 2.2 * TAU / 2.0
			var ph: float = w["phase"]
			(bk.get_node("Cranks") as Node3D).rotation.x = ph
			for wh in ["WheelF", "WheelR"]:
				(bk.get_node(wh) as Node3D).rotation.x = s / 0.34
			_ride(n, bk.position, dir3, ry, ph)
			return
		"pram":
			var pr: Node3D = w["pram"]
			pr.position = Vector3(p.x, gy, p.y) + dir3 * (0.86 * n.scale.x)
			pr.rotation.y = ry
		"dog":
			var dg: Node3D = w["dog"]
			var side := Vector3(dir3.z, 0, -dir3.x) * float(w["side"]) * 0.5
			dg.position = Vector3(p.x, gy, p.y) + dir3 * 1.0 + side
			dg.rotation.y = ry
			var dp := float(w["phase"]) * 1.6
			for lg in [["LegFL", 0.0], ["LegBR", 0.0], ["LegFR", PI], ["LegBL", PI]]:
				(dg.get_node(lg[0]) as Node3D).rotation.x = sin(dp + float(lg[1])) * 0.55
			(dg.get_node("Tail") as Node3D).rotation.y = sin(_t * 9.0) * 0.6
	n.position = Vector3(p.x, gy, p.y)
	n.rotation = Vector3(0.12 if kind == "jog" else 0.0, ry, 0)
	_pose(w, v, delta)

## Legs and arms for walking (or standing, at v = 0).
func _pose(w: Dictionary, v: float, delta: float) -> void:
	var n: Node3D = w["node"]
	var kind: String = w["kind"]
	if kind == "bike":
		return
	var stride: float = KINDS[kind][2]
	w["phase"] = float(w["phase"]) + delta * v * stride
	var ph: float = w["phase"]
	var amp := 0.0 if v <= 0.0 else (0.75 if kind == "jog" else 0.45)
	if kind == "jog":
		n.position.y = float(w.get("gy", 0.0)) + absf(sin(ph)) * 0.05
	else:
		n.position.y = float(w.get("gy", 0.0))
	_legs(n, sin(ph) * amp, -sin(ph) * amp, 1.8 if kind == "jog" else 1.15)
	var swing := sin(ph) * amp * 0.8
	match kind:
		"jog":
			_bend(n, "L", -0.1 - sin(ph) * 0.6, -1.6)
			_bend(n, "R", -0.1 + sin(ph) * 0.6, -1.6)
		"pram":
			# (both hands on the handle: 0.42 in front, 1.02 up)
			var a := _reach(Vector2(0.42 - SHOULDER.y, SHOULDER.x - 1.02 / n.scale.y), UPPER, FORE, -1.0)
			_bend(n, "L", a.x, a.y)
			_bend(n, "R", a.x, a.y)
		"coffee":
			_bend(n, "L", -swing + 0.05, -0.25)
			_bend(n, "R", -0.22, -1.35)
		"dog":
			_bend(n, "L", -0.35, -0.55)
			_bend(n, "R", swing + 0.05, -0.25)
		_:
			_bend(n, "L", -swing + 0.05, -0.25)
			_bend(n, "R", swing + 0.05, -0.25)

## On the bike at `at`: hips on the saddle, leant to the bars, a foot on each pedal at crank angle `ph`.
static func _ride(n: Node3D, at: Vector3, dir3: Vector3, ry: float, ph: float) -> void:
	const LEAN := 0.5
	var k := n.scale.y
	var hip := Vector2(-0.235, 1.035)      # forward, up
	n.rotation = Vector3(LEAN, ry, 0)
	n.position = at + dir3 * (hip.x - HIP_Y * k * sin(LEAN)) + Vector3.UP * (hip.y - HIP_Y * k * cos(LEAN))
	for q in [["L", -1.0], ["R", 1.0]]:
		var sd: float = q[1]
		# (tools/blender/people.py: the cranks turn about 0.285 up, 0.04 back, and are 0.17 long; the ankle's over the pedal)
		var ped := Vector2(-0.04 - sin(ph) * 0.17 * sd - 0.05, 0.285 - cos(ph) * 0.17 * sd + 0.01)
		var l := _reach(Vector2(ped.x - hip.x, hip.y - ped.y), THIGH * k, SHIN * k, 1.0)
		var leg := n.get_node("Leg" + String(q[0])) as Node3D
		leg.rotation.x = l.x - LEAN
		(leg.get_node("Knee" + String(q[0])) as Node3D).rotation.x = l.y
		var sh := hip + Vector2(sin(LEAN), cos(LEAN)) * (SHOULDER.x - HIP_Y) * k
		var a := _reach(Vector2(0.385 - sh.x, sh.y - 1.0), UPPER * k, FORE * k, -1.0)
		_bend(n, q[0], a.x - LEAN, a.y)

# ------------------------------------------------------------------ standing

## Two or three people on the path nearest the site's fence, watching.
func _supers(d: Dictionary, keep_clear: Callable, rng: RandomNumberGenerator) -> void:
	var best := Vector2.INF
	for p in d.get("paths", []):
		for q in p["pts"]:
			var v := Vector2(q[0], q[1])
			var r := v.length()
			if r > 45.0 and r < 90.0 and keep_clear.call(v) and r < best.length():
				best = v
	if best == Vector2.INF:
		return
	var face := (-best).normalized()
	var along := Vector2(face.y, -face.x)
	for i in rng.randi_range(2, 3):
		var n := person(rng, "coffee" if i == 1 else "walk")
		var p := best + along * (i - 1.0) * 0.9
		n.position = Vector3(p.x, 0, p.y)
		n.rotation.y = atan2(face.x, face.y) + rng.randf_range(-0.3, 0.3)
		n.set_meta("on_path", true)
		if i == 1:
			_bend(n, "R", -0.22, -1.35)
		add_child(n)
		var it := [n, n.rotation.y, rng.randf() * TAU]
		if i == 0:
			it.append(true)   # the one who points
		_idlers.append(it)

## Commuters waiting on the CityCat pontoon.
func _commuters(d: Dictionary, rng: RandomNumberGenerator) -> void:
	for fe in d.get("ferry", []):
		var at := Vector2(fe["at"][0], fe["at"][1])
		var yaw := -deg_to_rad(float(fe["bank_deg"]))
		for i in 4:
			var n := person(rng, "coffee" if i % 2 == 0 else "walk")
			var local := Vector3(rng.randf_range(-9.0, 9.0), 0.8, rng.randf_range(-2.0, 2.5))
			var p := Vector3(at.x, Water.RIVER_Y, at.y) + local.rotated(Vector3.UP, yaw)
			n.position = p
			n.rotation.y = yaw + PI + rng.randf_range(-0.6, 0.6)
			if i == 3:
				n.get_node("ArmR/ElbowR/Hold_phone").visible = true
				_bend(n, "R", -0.35, -1.25)
			elif i % 2 == 0:
				_bend(n, "R", -0.22, -1.35)
			add_child(n)
			_idlers.append([n, n.rotation.y, rng.randf() * TAU])
