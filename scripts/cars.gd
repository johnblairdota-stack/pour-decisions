## The traffic round Riverlight on a weekday morning: cars, utes, vans and the
## odd bus driving the real roads in their lanes (keeping left, one-way
## carriageways one way, turning onto the next road at a corner); cars parked
## in the streets' parking lanes; and the riverside car park, with cars traced
## off the aerial (data/hamilton_reach.json, tools/estate_to_game.py). The
## models are tools/blender/cars.py (assets/cars/cars.glb); scripts/
## surrounds.gd makes one of these with the map.
extends Node3D

const PerfClock := preload("res://scripts/perf.gd")

const F := preload("res://scripts/factory.gd")
const Utes := preload("res://scripts/utes.gd")
const ParkWays := preload("res://scripts/park_ways.gd")
const Terrain := preload("res://scripts/terrain.gd")
const FarOff := preload("res://scripts/far_off.gd")
const LIB := "res://assets/cars/cars.glb"
const ESTATE := "res://data/hamilton_reach.json"
const PAINT_ONE := preload("res://shaders/car_paint.gdshader")
const PAINT_MANY := preload("res://shaders/car_paint_many.gdshader")
const LOT := 40.0            # parked cars are batched in tiles this wide,
const CLOSE := 55.0          # full models this close to the camera,
const MIDDLE := 130.0        # lighter ones (<Name>Mid) to here,
const DETAIL := 300.0        # lighter again (<Name>Low) to here, boxes past it
const DRIVE_R := 700.0       # roads this close to the site get traffic
const KERB_R := 380.0        # local streets this close get cars parked along them
const DRIVERS := 26
const ROADS := ["trunk", "secondary", "tertiary", "unclassified", "residential", "living_street"]
const LANE_W := 3.2          # as tools/osm_to_game.py: a traffic lane and a kerb parking lane
const PARK_W := 2.2

## Brisbane car park colours: mostly white and silver, some dark, a few bright
const PAINT := [Color("f4f4f2"), Color("f4f4f2"), Color("f4f4f2"), Color("c4c8cc"), Color("c4c8cc"), Color("8d9196"),
	Color("2b2f36"), Color("1d1f24"), Color("1f3a5f"), Color("8c1c1c"), Color("d9302c"), Color("3a5f8f"), Color("e8e2d0"),
	Color("2f5f4f")]
const KINDS := [["Sedan", 0.3], ["Hatch", 0.22], ["SUV", 0.24], ["Ute", 0.06], ["Hilux", 0.045], ["Ranger", 0.035],
	["Shark", 0.02], ["Van", 0.08]]
## Half width and half length of each, for knocking people over (explore.gd)
const SIZE := {"Bus": Vector2(1.25, 6.25), "Van": Vector2(0.95, 2.65), "Ute": Vector2(0.93, 2.65), "Hilux": Vector2(0.93, 2.67),
	"Ranger": Vector2(0.94, 2.68), "Shark": Vector2(0.99, 2.73), "SUV": Vector2(0.95, 2.35), "Sedan": Vector2(0.9, 2.35),
	"Hatch": Vector2(0.88, 2.05)}
const BUS := Color("f4f4f2")
const HEADWAY := 1.3         # seconds behind the car in front, as on a real road
const STOP_GAP := 2.0        # metres bumper to bumper in a queue
const PATIENCE := 6.0        # s sat behind a ute stopped in the road before going round it
const DODGE := 2.8           # m out round it
const UNJAM := 15.0          # s stopped for anything else before squeezing on through

static var _lib: Node
static var _meshes := {}
static var _mats := {}

var _drivers: Array = []
var parked: Array = []        # [kind, Transform3D, [[multimesh, index], ...]]: what's parked where
var blockers: Array = []      # Vector2s: cars the traffic pulls up behind (your ute, when you knock off)
var _routes_all: Array = []
var _rng: RandomNumberGenerator

## `keep_clear(p)`: off the site; `taken(p)`: where street furniture stands;
## `road(p, pad)`: on (or within pad of) a road or path.
static func build(root: Node3D, d: Dictionary, keep_clear: Callable, taken: Callable, road: Callable,
		rng: RandomNumberGenerator) -> Node3D:
	var c: Node3D = (load("res://scripts/cars.gd") as GDScript).new()
	c.name = "Traffic"
	root.add_child(c)
	c.setup(d, keep_clear, taken, road, rng)
	return c

func setup(d: Dictionary, keep_clear: Callable, taken: Callable, road: Callable, rng: RandomNumberGenerator) -> void:
	var parked: Array = []
	if FileAccess.file_exists(ESTATE):
		var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ESTATE))
		for p in e.get("parked", []):
			var at := Vector2(p[0], p[1])
			if keep_clear.call(at) and not road.call(at, 1.5) and not ParkWays.near(at, 4.0):
				parked.append([_kind(rng), Transform3D(Basis(Vector3.UP, deg_to_rad(float(p[2]))), Vector3(at.x, 0, at.y)),
					PAINT[rng.randi() % PAINT.size()]])
	_kerbs(d, keep_clear, taken, parked, rng)
	_place_parked(parked)
	var routes := _routes(d, keep_clear)
	_link(routes)
	var starts := routes.filter(func(r: Dictionary) -> bool: return float(r["len"]) > 60.0)
	if starts.is_empty():
		return
	_routes_all = routes
	_rng = RandomNumberGenerator.new()
	_rng.seed = rng.randi()
	for i in DRIVERS:
		var r: Dictionary = starts[rng.randi() % starts.size()]
		var dir := 1.0 if r["oneway"] or rng.randf() < 0.5 else -1.0
		var s := rng.randf() * float(r["len"])
		# (not starting on top of another car in the same lane)
		for tries in 12:
			if not _drivers.any(func(o: Dictionary) -> bool:
					return is_same(o["route"], r) and float(o["dir"]) == dir and absf(float(o["s"]) - s) < 18.0):
				break
			s = rng.randf() * float(r["len"])
		var bus := i < 2
		var name := "Bus" if bus else _kind(rng)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh(name)
		mi.set_instance_shader_parameter("tint", BUS if bus else PAINT[rng.randi() % PAINT.size()])
		mi.visibility_range_end = 900.0
		add_child(mi)
		for c in FarOff.levels(mi, [[mesh(_mid(name)), CLOSE], [mesh(_low(name)), MIDDLE]]):
			c.set_instance_shader_parameter("tint", mi.get_instance_shader_parameter("tint"))
			mi.add_child(c)
		var limit := 12.5 if r["kind"] == "trunk" else 10.0
		var cruise := limit * rng.randf_range(0.75, 1.0) * (0.8 if bus else 1.0)
		var size := mi.mesh.get_aabb().size
		_drivers.append({"node": mi, "route": r, "s": s, "dir": dir, "cruise": cruise, "speed": cruise,
			"len": maxf(size.x, size.z), "i": i, "kind": name, "pick": rng.randf(), "yaw": 0.0, "p": Vector2.ZERO, "fwd": Vector2.ZERO})
		_drive(_drivers[-1], 0.0)

static func _kind(rng: RandomNumberGenerator) -> String:
	var x := rng.randf()
	for k in KINDS:
		x -= float(k[1])
		if x <= 0.0:
			return k[0]
	return "Sedan"

# ------------------------------------------------------------------ models

## A model's lighter ones, for past CLOSE and past MIDDLE.
static func _mid(name: String) -> String:
	return name + ("Lite" if name in Utes.NAMES else "Mid")

static func _low(name: String) -> String:
	return ("Ute" if name in Utes.NAMES else name) + "Low"

## A model's mesh, painted by part; "body" takes each car's own colour.
static func mesh(name: String) -> Mesh:
	if _meshes.has(name):
		return _meshes[name]
	if name.trim_suffix("Lite") in Utes.NAMES:
		# (the Hilux, Ranger and Shark: tools/blender/utes.py)
		_meshes[name] = Utes.mesh(name)
		return _meshes[name]
	if _lib == null:
		_lib = (load(LIB) as PackedScene).instantiate()
	var mi := _lib.get_node_or_null(name) as MeshInstance3D
	if mi == null:
		push_warning("cars: no model " + name)
		_meshes[name] = null
		return null
	var m := mi.mesh
	for i in m.get_surface_count():
		var src := m.surface_get_material(i)
		m.surface_set_material(i, _mat(src.resource_name if src != null else ""))
	_meshes[name] = m
	return m

## Car paint: toon, coloured per instance (a multimesh's instance colour or
## a lone car's `tint`).
static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: ShaderMaterial
	if key == "body":
		m = ShaderMaterial.new()
		m.shader = PAINT_ONE
	else:
		var c: Color = {"glass": Color("2c3a46"), "tyre": Color("222222"), "rim": Color("a9b0b5"), "rotor": Color("6d7276"),
			"well": Color("141517"), "liner": Color("2c2e31"), "amber": Color("ff9a1f"), "light": Color("eef3f6"),
			"tail": Color("c8282a"), "trim": Color("2a2d31"), "plate": Color("f4f4f2"), "rack": Color("8d9196"),
			"bus_band": Color("f2c14e"), "bus_blue": Color("1c4f9c"), "dest": Color("ffb52e")}.get(key, Color.MAGENTA)
		m = F.color_mat(c, false)
	F.painted(m, LIB, 0.5 if key == "body" else 1.0)      # (car paint is smooth: less brush on it)
	_mats[key] = m
	return m

# ------------------------------------------------------------------ parked

## The model as the parked cars wear it: its paint takes the multimesh's colour.
static func _parked_mesh(name: String) -> Mesh:
	var key := name + "|parked"
	if not _meshes.has(key):
		var m := mesh(name)
		if m != null:
			m = m.duplicate()
			for i in m.get_surface_count():
				var was := m.surface_get_material(i) as ShaderMaterial
				if was != null and was.shader == PAINT_ONE:
					var mat: ShaderMaterial = was.duplicate()
					mat.shader = PAINT_MANY
					m.surface_set_material(i, mat)
		_meshes[key] = m
	return _meshes[key]

## Cars parked in the streets' parking lanes near the site: a car in about a
## third of the 7 m spaces, on both kerbs (the left one on a one-way
## carriageway), clear of corners, street furniture and the council's No
## Stopping lines, bus bays and loading zones.
static func _kerbs(d: Dictionary, keep_clear: Callable, taken: Callable, out: Array, rng: RandomNumberGenerator) -> void:
	var no_park: Array = []
	for ln in d.get("no_park", []):
		for i in (ln as Array).size() - 1:
			no_park.append([Vector2(ln[i][0], ln[i][1]), Vector2(ln[i + 1][0], ln[i + 1][1])])
	for r in d["roads"]:
		var park := int(r.get("park", 0))
		if park == 0:
			continue
		var pts: Array = r["pts"]
		var off := float(r["w"]) * 0.5 - PARK_W * 0.5
		# (n is the right of the way's direction: a one-way's parking lane is on its left)
		var sides: Array = [1.0, -1.0] if park == 2 else [-1.0]
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			if a.length() > KERB_R and b.length() > KERB_R:
				continue
			var e := b - a
			var ln := e.length()
			if ln < 20.0:
				continue
			var u := e / ln
			var n := Vector2(-u.y, u.x)
			var s := 9.0
			while s < ln - 9.0:
				for side: float in sides:
					if rng.randf() < 0.32:
						var p := a + u * s + n * off * side
						if keep_clear.call(p) and not taken.call(p) and not _near_any(p, no_park, 3.5):
							var face := u * (-side)   # nose the way that side's traffic goes (keep left)
							out.append([_kind(rng), Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), Vector3(p.x, 0, p.y)),
								PAINT[rng.randi() % PAINT.size()]])
				s += 7.0

static func _near_any(p: Vector2, segs: Array, dist: float) -> bool:
	for sg in segs:
		if Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1]).distance_to(p) < dist:
			return true
	return false

## Parked cars as multimeshes by tile: the models close up, boxes further off.
func _place_parked(items: Array) -> void:
	var groups := {}
	for it in items:
		var t: Transform3D = it[1]
		var key := "%s|%d|%d" % [it[0], floori(t.origin.x / LOT), floori(t.origin.z / LOT)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(it)
	for key in groups:
		var name: String = (key as String).split("|")[0]
		var far := {"Sedan": "SedanFar", "Hatch": "SedanFar", "SUV": "SUVFar", "Ute": "UteFar", "Van": "SUVFar"}.get(name, "UteFar") as String
		var box := AABB()
		for lod in [[name, 0.0, CLOSE], [_mid(name), CLOSE, MIDDLE], [_low(name), MIDDLE, DETAIL], [far, DETAIL, 2500.0]]:
			var m := _parked_mesh(lod[0])
			if m == null:
				continue
			var list: Array = groups[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = m
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i][1])
				mm.set_instance_color(i, list[i][2])
				if list[i].size() < 4:
					list[i].append([])
					parked.append([list[i][0], list[i][1], list[i][3]])
				list[i][3].append([mm, i])
			var mi := MultiMeshInstance3D.new()
			mi.name = "Parked_" + (key as String).replace("|", "_") + {0.0: "", CLOSE: "_mid", MIDDLE: "_low"}.get(lod[1], "_far")
			mi.multimesh = mm
			# (one box for every level, so they all swap at the same distance)
			if lod[1] == 0.0:
				box = mi.get_aabb()
			mi.custom_aabb = box
			mi.visibility_range_begin = lod[1]
			mi.visibility_range_end = lod[2]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

# ------------------------------------------------------------------ driving

## The roads near the site as routes to drive up and down, cut where they'd
## cross the site.
static func _routes(d: Dictionary, keep_clear: Callable) -> Array:
	var out: Array = []
	for r in d["roads"]:
		if not r["kind"] in ROADS:
			continue
		var run := PackedVector2Array()
		for q in r["pts"]:
			var v := Vector2(q[0], q[1])
			if v.length() < DRIVE_R and keep_clear.call(v):
				run.append(v)
			else:
				_add_route(out, run, r)
				run = PackedVector2Array()
		_add_route(out, run, r)
	return out

static func _add_route(out: Array, pts: PackedVector2Array, r: Dictionary) -> void:
	if pts.size() < 2:
		return
	var cum := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
	if cum[cum.size() - 1] > 1.0:
		out.append({"pts": pts, "cum": cum, "len": cum[cum.size() - 1], "kind": r["kind"], "w": float(r["w"]),
			"oneway": bool(r.get("oneway", false)), "lanes": int(r.get("lanes", 0)), "park": int(r.get("park", 0)),
			"next": [], "prev": [], "meet": [false, false]})

static func _key(p: Vector2) -> String:
	return "%d,%d" % [roundi(p.x * 2.0), roundi(p.y * 2.0)]

## Which roads go on from each end, so a car runs on round the corner instead
## of turning round where one bit of the map stops: [route, entering forwards].
static func _link(routes: Array) -> void:
	var at := {}
	for r in routes:
		var pts: PackedVector2Array = r["pts"]
		for end in [0, 1]:
			var k := _key(pts[0] if end == 0 else pts[pts.size() - 1])
			if not at.has(k):
				at[k] = []
			at[k].append([r, end])
	for r in routes:
		var pts: PackedVector2Array = r["pts"]
		for end in [0, 1]:
			var list: Array = []
			var back: Array = []
			var out := _heading(r, end)
			for o in at.get(_key(pts[0] if end == 0 else pts[pts.size() - 1]), []):
				if is_same(o[0], r):
					continue
				var fwd: bool = o[1] == 0
				# Where a divided road's two one-way carriageways close up into
				# one: drive the last bit as a two-way street, each in its own
				# lane, and don't U-turn into the other carriageway
				if r["oneway"] and o[0]["oneway"] and o[1] != end and out.dot(_heading(o[0], o[1])) > 0.5:
					r["meet"][end] = true
					back.append([o[0], fwd])
					continue
				# (a one-way is only driven from its start)
				if o[0]["oneway"] and not fwd:
					continue
				list.append([o[0], fwd])
			r["next" if end == 1 else "prev"] = list if not list.is_empty() else back

## Which way a route points at one end, outwards (from that end, away from the route)
static func _heading(r: Dictionary, end: int) -> Vector2:
	var pts: PackedVector2Array = r["pts"]
	var n := pts.size()
	return (pts[0] - pts[1]).normalized() if end == 0 else (pts[n - 1] - pts[n - 2]).normalized()

## How far left of the way's line a car drives: in its lane (the left one on a
## two-way street, the travel lane beside the parking lane on a one-way).
## Where a car `s` along route `r` sits, going `dir`, in its lane (`pick`),
## `dodge` m out round something: [position, heading].
static func _at(r: Dictionary, s: float, dir: float, pick: float, dodge := 0.0) -> Array:
	var cum: PackedFloat32Array = r["cum"]
	var pts: PackedVector2Array = r["pts"]
	var i := 1
	while i < cum.size() - 1 and cum[i] < s:
		i += 1
	var a := pts[i - 1]
	var b := pts[i]
	var p := a.lerp(b, clampf((s - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001), 0.0, 1.0))
	var fwd := (b - a).normalized() * dir
	# keep left
	var lane := _lane(r, pick)
	# (closing up with the other carriageway: into the left lane of a two-way)
	var meet: Array = r["meet"]
	for end in [0, 1]:
		if meet[end]:
			var to_end := s if end == 0 else float(r["len"]) - s
			lane = lerpf(LANE_W * 0.5, lane, smoothstep(0.0, 30.0, to_end))
	return [p + Vector2(fwd.y, -fwd.x) * (lane - dodge), fwd]

## How far up the road this car's on it gets to `b` (in its lane, as it's
## driving it, past the end straight on), or -1 if it doesn't.
func _on_path(dv: Dictionary, b: Vector2) -> float:
	var r: Dictionary = dv["route"]
	var dir: float = dv["dir"]
	var s0: float = dv["s"]
	var rl: float = r["len"]
	var k := 2.0
	while k <= 30.0:
		var s := s0 + k * dir
		var at := _at(r, clampf(s, 0.0, rl), dir, float(dv["pick"]), float(dv.get("dodge", 0.0)))
		var q: Vector2 = at[0]
		if s < 0.0 or s > rl:
			q += (at[1] as Vector2) * absf(s - clampf(s, 0.0, rl))
		if q.distance_to(b) < 1.9:
			return k
		k += 1.5
	return -1.0

static func _lane(r: Dictionary, pick: float) -> float:
	var w := float(r["w"])
	var lanes := int(r["lanes"])
	if r["oneway"]:
		if lanes == 0:
			lanes = maxi(1, floori(w / 3.5))
		var i := mini(floori(pick * lanes), lanes - 1)
		var lw := (w - int(r["park"]) * PARK_W) / lanes
		return w * 0.5 - int(r["park"]) * PARK_W - lw * (i + 0.5)
	if lanes == 0:
		return w * 0.25
	return LANE_W * 0.5

## Moves parked cars out of the way (squashed to nothing), for the utes you
## can drive when you knock off.
func clear_parked_near(p: Vector2, r: float) -> void:
	for it in parked:
		var t: Transform3D = it[1]
		if Vector2(t.origin.x, t.origin.z).distance_to(p) < r:
			for ref in it[2]:
				(ref[0] as MultiMesh).set_instance_transform(ref[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), t.origin))
			it[0] = ""

## (timed for the F4 readout's list of what the frame went on)
func _process(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_frame_work(delta)
	PerfClock.took("traffic", _t0)

func _frame_work(delta: float) -> void:
	for dv in _drivers:
		_follow(dv, delta)
	for dv in _drivers:
		_drive(dv, delta)

## Keeps a safe gap behind whatever's in front in the same lane: easing off as
## it closes, stopping short in a queue, and pulling away again when it goes.
func _follow(dv: Dictionary, delta: float) -> void:
	var p: Vector2 = dv["p"]
	var fwd: Vector2 = dv["fwd"]
	var want: float = dv["cruise"]
	# (stopped far too long for the cars about: something's locked up, so
	# squeeze on through and let the others sort themselves out)
	var still := float(dv.get("still", 0.0))
	still = still + delta if float(dv["speed"]) < 0.3 else 0.0
	dv["still"] = still
	if still > UNJAM:
		dv["ghost"] = 4.0
		dv["still"] = 0.0
	dv["ghost"] = maxf(0.0, float(dv.get("ghost", 0.0)) - delta)
	var ghost: bool = float(dv["ghost"]) > 0.0
	for o in _drivers:
		if ghost:
			break
		if is_same(o, dv):
			continue
		var d: Vector2 = (o["p"] as Vector2) - p
		var along := d.dot(fwd)
		if along <= 0.0 or along > 45.0:
			continue
		var side := absf(d.cross(fwd))
		var ofwd: Vector2 = o["fwd"]
		var lens := (float(dv["len"]) + float(o["len"])) * 0.5
		var same := ofwd.dot(fwd)
		if same >= 0.5 and side < 2.0:
			# going the same way, in this lane
			want = minf(want, maxf(along - lens - STOP_GAP, 0.0) / HEADWAY)
		elif same <= -0.95 and float(dv.get("dodge", 0.0)) > 0.5 and side < 2.6:
			# out round a stopped ute, on the wrong side: wait for a gap in
			# what's coming the other way
			want = minf(want, maxf(along - lens - 6.0, 0.0) / HEADWAY)
		elif same > -0.95:
			# coming across, merging in or turning across at a corner: if we'd
			# meet, whoever's got further to go to the other gives way (just
			# the one of them; oncoming in the other lane pass by)
			var dist := d.length()
			if dist > 20.0:
				continue
			var w := ofwd * float(o["speed"]) - fwd * float(dv["speed"])
			var t := clampf(-d.dot(w) / maxf(w.length_squared(), 0.01), 0.0, 2.5)
			if (d + w * t).length() > (lens * 0.5 + 1.0 if same > -0.5 else 2.2):
				continue
			var theirs := -d.dot(ofwd)
			if along < theirs or (along == theirs and int(dv["i"]) < int(o["i"])):
				continue
			want = minf(want, maxf(dist - lens - 1.0, 0.0) / HEADWAY)
	# ...and behind a ute parked or stopped in the lane (yours, when you
	# knock off: explore.gd). Only if it's on the road this car's taking,
	# round the bend and all, not just somewhere straight out in front; and
	# after a wait behind one that isn't going anywhere, out and round it.
	var near := false
	var held := false
	for b: Vector2 in blockers:
		var d := b - p
		if d.length() > 34.0:
			continue
		near = near or d.length() < 14.0
		var hit := _on_path(dv, b)
		if hit < 0.0:
			continue
		held = true
		want = minf(want, maxf(hit - float(dv["len"]) * 0.5 - 2.7 - STOP_GAP, 0.0) / HEADWAY)
	var wait := float(dv.get("wait", 0.0))
	wait = wait + delta if held and float(dv["speed"]) < 0.5 else maxf(0.0, wait - delta * 0.5)
	dv["wait"] = wait
	if wait > PATIENCE:
		dv["dodge_to"] = DODGE
	elif not near:
		dv["dodge_to"] = 0.0
	dv["dodge"] = move_toward(float(dv.get("dodge", 0.0)), float(dv.get("dodge_to", 0.0)), delta * 1.2)
	var v: float = dv["speed"]
	# (gentle away, firmer on the brakes)
	dv["speed"] = move_toward(v, want, delta * (2.5 if want > v else 7.0))

func _drive(dv: Dictionary, delta: float) -> void:
	var r: Dictionary = dv["route"]
	var s: float = float(dv["s"]) + float(dv["speed"]) * float(dv["dir"]) * delta
	if s < 0.0 or s > float(r["len"]):
		var over := -s if s < 0.0 else s - float(r["len"])
		var on: Array = r["next"] if s > 0.0 else r["prev"]
		if not on.is_empty():
			# round the corner onto the next road
			var o: Array = on[_rng.randi() % on.size()]
			r = o[0]
			dv["route"] = r
			dv["dir"] = 1.0 if o[1] else -1.0
			s = over if o[1] else float(r["len"]) - over
		elif not r["oneway"]:
			# the map ends: come back the other way
			s = clampf(s, 0.0, float(r["len"]))
			dv["dir"] = -float(dv["dir"])
		else:
			# (a one-way that runs off the map: come back in at the start of
			# another road well away from the site, out of sight)
			var far := _routes_all.filter(func(q: Dictionary) -> bool:
				return q["oneway"] and (q["pts"] as PackedVector2Array)[0].length() > 450.0 and float(q["len"]) > 40.0)
			if far.is_empty():
				s = 0.0
			else:
				r = far[_rng.randi() % far.size()]
				dv["route"] = r
				dv["dir"] = 1.0
				s = 0.0
	dv["s"] = s
	var at := _at(r, s, float(dv["dir"]), float(dv["pick"]), float(dv.get("dodge", 0.0)))
	var p: Vector2 = at[0]
	var fwd: Vector2 = at[1]
	var yaw := atan2(fwd.x, fwd.y)
	dv["yaw"] = yaw if delta == 0.0 else lerp_angle(float(dv["yaw"]), yaw, minf(1.0, delta * 4.0))
	dv["p"] = p
	dv["fwd"] = fwd
	var n: Node3D = dv["node"]
	# (on the real ground, nose up or down the street's grade: the streets
	# are level across, scripts/terrain.gd)
	var gy := Terrain.y(p)
	var grade := (Terrain.y(p + fwd * 2.0) - Terrain.y(p - fwd * 2.0)) / 4.0
	n.position = Vector3(p.x, gy + 0.02, p.y)
	n.rotation = Vector3(-atan(grade), float(dv["yaw"]), 0.0)
