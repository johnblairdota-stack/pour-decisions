## Impact: what makes an action land. Every hit, drop, step and pour throws something the eye can
## catch from the couch: concrete that splashes and leaves splats, dust that puffs off the ground
## and rolls out in a ring, sparks off steel on steel, steam off a hiss, a dark wet mark that
## soaks in, a little squash in whatever took the hit, and a jolt of the screen for the heavy ones.
##
## One node (game.impact, made in main.gd) draws all of it in a single MultiMesh (bits) plus a
## small pool of decals (marks), so a busy pour costs one draw and one loop.
##
##   splash(at, power, color)        concrete or slurry lands: drops fly up and out, a ring, splats
##   pour_at(at, rate, color, dt)    a stream landing, every frame it's on (a steady crown of drops)
##   dust(at, size, color)           a puff off the ground with a ring rolling out
##   thud(at, weight, color)         something heavy set down: dust, ring, ground mark, a jolt
##   sparks(at, dir, n)              steel hit with steel
##   steam(at, dir, n)               a hiss of air or hydraulics
##   step(at, surface, loud)         a footstep: dust on gravel, a splash and a print on wet concrete
##   mark(at, size, color, life)     a stain on the ground that fades out over `life` seconds
##   punch(node, amount)             a squash and settle in the thing that took the hit
##   jolt(at, amount)                screen shake, less the further it is from the camera
##   hanging(key, node, size)        call every frame a load's on the hook: a soft shadow straight
##                                   under it on whatever's below, darkest close under, so the
##                                   dogman and the couch can read how high it is and where it lands
extends Node3D

const PerfClock := preload("res://scripts/perf.gd")
const LookFx := preload("res://scripts/look_fx.gd")

const MAX_BITS := 420
const MAX_MARKS := 40
const G := 9.8

const CONCRETE := Color(0.47, 0.48, 0.49)
const SLURRY := Color(0.66, 0.6, 0.5)
const DUST := Color(0.72, 0.64, 0.52, 0.55)
const STEAM := Color(0.95, 0.96, 0.98, 0.45)
const SPARK := Color(1.0, 0.62, 0.2)

enum { DROP, SPARK_K, PUFF, RING, SPLAT }

var game: Node     # main.gd (for the camera and the shake)
var on := true     # (Lite keeps them, they're cheap; a dev switch only)

var _mm: MultiMeshInstance3D
var _bits: Array[Dictionary] = []
var _marks: Array[Dictionary] = []     # {d: Decal, t, life, a}
var _mark_i := 0
var _punches: Array[Dictionary] = []   # {node, base, v, x}
var _hangs := {}                       # key -> {d: Decal, frame}
var _rng := RandomNumberGenerator.new()
var _owed := 0.0
var _ring_t := 0.0
static var _mark_tex: Texture2D
static var _print_tex: Texture2D


func _ready() -> void:
	name = "Impact"
	_rng.randomize()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/impact_bit.gdshader")
	m.render_priority = 1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_BITS
	mm.visible_instance_count = 0
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	_mm.material_override = m
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mm.top_level = true
	# (bits fly anywhere round the site: never culled by a stale box)
	_mm.custom_aabb = AABB(Vector3(-2000, -200, -2000), Vector3(4000, 1200, 4000))
	add_child(_mm)
	if _mark_tex == null:
		_mark_tex = LookFx._soft(64, 0.6, 31)
		_print_tex = _boot_tex()


# ------------------------------------------------------------------ the moves

## Concrete (or slurry, or water) landing hard at `at`: `power` 0..1 (a shovelful .3, a hose
## burst 1). Drops fly up and out on arcs and lie where they land as splats; a ring spreads.
func splash(at: Vector3, power := 0.6, color := CONCRETE, floor_y := INF) -> void:
	if not on:
		return
	var fy := at.y if floor_y == INF else floor_y
	var n := int(lerpf(6, 22, clampf(power, 0, 1)))
	for i in n:
		var a := _rng.randf() * TAU
		var out := _rng.randf_range(0.6, 2.2) * lerpf(0.6, 1.2, power)
		var up := _rng.randf_range(1.2, 3.4) * lerpf(0.6, 1.1, power)
		_add(DROP, at + Vector3(0, 0.03, 0), Vector3(cos(a) * out, up, sin(a) * out), color,
			_rng.randf_range(0.035, 0.075) * lerpf(0.8, 1.3, power), 1.2, fy)
	_ring(at, lerpf(0.5, 1.4, power), color.lightened(0.1), 0.45, 0.22)
	if power > 0.5:
		mark(at, Vector2.ONE * lerpf(0.6, 1.4, power), Color(color.darkened(0.35), 0.45), 8.0)


## A stream (hose, boom, chute) landing at `at`, called every frame it runs. `rate` 0..1 is how
## hard it's coming. A crown of drops kicks up where it lands, and now and then a ring.
func pour_at(at: Vector3, rate: float, color: Color, dt: float, floor_y := INF) -> void:
	if not on or rate <= 0.0:
		return
	var fy := at.y if floor_y == INF else floor_y
	_owed += dt * lerpf(14.0, 46.0, clampf(rate, 0, 1))
	while _owed >= 1.0:
		_owed -= 1.0
		var a := _rng.randf() * TAU
		var out := _rng.randf_range(0.4, 1.4)
		_add(DROP, at + Vector3(cos(a) * 0.1, 0.02, sin(a) * 0.1),
			Vector3(cos(a) * out, _rng.randf_range(0.9, 2.4) * lerpf(0.7, 1.1, rate), sin(a) * out),
			color, _rng.randf_range(0.03, 0.06), 1.0, fy)
	_ring_t -= dt
	if _ring_t <= 0.0:
		_ring_t = _rng.randf_range(0.18, 0.32)
		_ring(at + Vector3(0, 0.01, 0), _rng.randf_range(0.45, 0.8), color.lightened(0.15), 0.5, 0.18)


## A puff of dust off the ground at `at`, `size` m across, rolling out in a low ring.
func dust(at: Vector3, size := 1.0, color := DUST) -> void:
	if not on:
		return
	var n := int(clampf(5.0 + size * 6.0, 5, 24))
	for i in n:
		var a := _rng.randf() * TAU
		var out := _rng.randf_range(0.5, 1.4) * size
		_add(PUFF, at + Vector3(cos(a), 0, sin(a)) * size * 0.25 + Vector3(0, 0.08, 0),
			Vector3(cos(a) * out, _rng.randf_range(0.15, 0.6) * size, sin(a) * out), color,
			_rng.randf_range(0.25, 0.45) * maxf(0.6, size), _rng.randf_range(0.8, 1.4), -INF, 1.6)
	_ring(at + Vector3(0, 0.02, 0), size * 1.3, Color(color, color.a * 0.8), 0.6, 0.3)


## Something heavy put down at `at` (`weight` 0..1: a pipe .3, a mast section 1): dust, a ring,
## a scuff left on the ground, and the screen jolts.
func thud(at: Vector3, weight := 0.5, color := DUST) -> void:
	if not on:
		return
	var w := clampf(weight, 0, 1)
	dust(at, lerpf(0.6, 2.2, w), color)
	_ring(at + Vector3(0, 0.03, 0), lerpf(1.2, 3.5, w), Color(1, 1, 1, 0.35), 0.35, 0.12)
	mark(at, Vector2.ONE * lerpf(0.8, 2.6, w), Color(0.18, 0.15, 0.12, 0.35), 20.0)
	jolt(at, lerpf(0.12, 0.5, w))


## Steel on steel at `at`: a spray of sparks thrown mostly along `dir` (a hammer's swing).
func sparks(at: Vector3, dir := Vector3.UP, n := 10) -> void:
	if not on:
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	for i in n:
		var v := (d + Vector3(_rng.randfn(0, 0.6), _rng.randfn(0, 0.5) + 0.3, _rng.randfn(0, 0.6))).normalized()
		_add(SPARK_K, at, v * _rng.randf_range(2.5, 6.0), SPARK, _rng.randf_range(0.025, 0.045),
			_rng.randf_range(0.25, 0.5), at.y - 3.0, 0.4)
	# (a flash on the spot)
	_add(SPARK_K, at, Vector3.ZERO, Color(1, 0.85, 0.55), 0.22, 0.08, -INF, 0.0)


## A hiss of air or oil mist out of `at` along `dir`.
func steam(at: Vector3, dir := Vector3.UP, n := 8, color := STEAM) -> void:
	if not on:
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	for i in n:
		var v := (d + Vector3(_rng.randfn(0, 0.3), _rng.randfn(0, 0.3), _rng.randfn(0, 0.3))) * _rng.randf_range(1.0, 2.6)
		_add(PUFF, at, v, color, _rng.randf_range(0.12, 0.22), _rng.randf_range(0.6, 1.0), -INF, 2.2)


## A boot coming down on `surface` (the footstep sound's name: gravel, wet, mesh, ply, grate).
## Gravel puffs a little dust; wet concrete flicks up drops and leaves a print that fills back in.
func step(at: Vector3, surface: String, loud := 1.0, yaw := 0.0) -> void:
	if not on or loud <= 0.0:
		return
	match surface:
		"gravel":
			for i in 3:
				var a := _rng.randf() * TAU
				_add(PUFF, at + Vector3(0, 0.05, 0), Vector3(cos(a) * 0.5, 0.25, sin(a) * 0.5), DUST,
					_rng.randf_range(0.14, 0.22), 0.7, -INF, 1.0)
		"wet":
			for i in 4:
				var a := _rng.randf() * TAU
				_add(DROP, at + Vector3(0, 0.03, 0), Vector3(cos(a) * 0.6, _rng.randf_range(0.8, 1.5), sin(a) * 0.6),
					CONCRETE, 0.03, 0.8, at.y)
			_print(at, yaw)
		"ply":
			if _rng.randf() < 0.35:
				_add(PUFF, at + Vector3(0, 0.04, 0), Vector3(0, 0.2, 0), Color(0.8, 0.72, 0.6, 0.3), 0.15, 0.5, -INF, 0.5)


## A stain on the ground at `at`, `size` m (x, z), that soaks in and is gone after `life` s.
func mark(at: Vector3, size: Vector2, color: Color, life := 10.0, tex: Texture2D = null, yaw := 0.0) -> void:
	if not on:
		return
	var m: Dictionary
	if _marks.size() < MAX_MARKS:
		var d := Decal.new()
		d.albedo_mix = 1.0
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		d.cull_mask = 1
		d.distance_fade_enabled = true
		d.distance_fade_begin = 60.0
		d.distance_fade_length = 20.0
		add_child(d)
		m = {"d": d}
		_marks.append(m)
	else:
		m = _marks[_mark_i]
		_mark_i = (_mark_i + 1) % MAX_MARKS
	var dec: Decal = m["d"]
	dec.texture_albedo = tex if tex != null else _mark_tex
	dec.size = Vector3(size.x, 0.6, size.y)
	dec.global_position = at + Vector3(0, 0.15, 0)
	dec.rotation = Vector3(0, yaw if tex != null else _rng.randf() * TAU, 0)
	dec.modulate = color
	dec.visible = true
	m["t"] = 0.0
	m["life"] = life
	m["a"] = color.a


## A squash and settle in `node` (a clamp knocked, a load set down, a truck on its brakes):
## `amount` 0..1, squashed down along y and out a touch, then springing back past and settling.
func punch(node: Node3D, amount := 0.3) -> void:
	if node == null or not is_instance_valid(node):
		return
	for p in _punches:
		if p["node"] == node:
			p["v"] -= amount * 9.0
			return
	_punches.append({"node": node, "base": node.scale, "v": -amount * 9.0, "x": 0.0})


## Screen shake for a hit at `at`: full strength near the camera, nothing past 60 m.
func jolt(at: Vector3, amount: float) -> void:
	if game == null:
		return
	var cam := get_viewport().get_camera_3d()
	var k := 1.0
	if cam != null:
		k = clampf(1.0 - cam.global_position.distance_to(at) / 60.0, 0.15, 1.0)
	game.shake = maxf(game.shake, amount * k)


## A load on the hook (`node`, its origin at its foot), `size` m across on plan: a soft shadow
## projected straight down under it, onto the deck or the ground or both, strongest close under
## it. Call it every frame the load's slung; stop calling and the shadow goes.
const HANG_REACH := 40.0
func hanging(key: String, node: Node3D, size := Vector2(2.0, 2.0)) -> void:
	if node == null or not is_instance_valid(node) or not node.is_visible_in_tree():
		return
	if not _hangs.has(key):
		var d := Decal.new()
		d.texture_albedo = _mark_tex
		d.albedo_mix = 1.0
		d.upper_fade = 0.05
		d.lower_fade = 1.0
		d.distance_fade_enabled = true
		d.distance_fade_begin = 120.0
		d.distance_fade_length = 30.0
		add_child(d)
		_hangs[key] = {"d": d, "frame": 0}
	var h: Dictionary = _hangs[key]
	h["frame"] = Engine.get_process_frames()
	var dec: Decal = h["d"]
	dec.visible = true
	dec.size = Vector3(size.x, HANG_REACH, size.y)
	var foot := node.global_position
	foot.y += _foot_off(node)
	dec.global_position = foot - Vector3(0, 0.15 + HANG_REACH * 0.5, 0)
	dec.global_rotation = Vector3(0, node.global_rotation.y, 0)
	dec.modulate = Color(0, 0, 0, 0.55)


## How far below (negative) or above its origin a node's lowest part is, measured once (so a
## load's shadow starts under its foot, not across its own lower half).
func _foot_off(node: Node3D) -> float:
	if node.has_meta("impact_foot"):
		return float(node.get_meta("impact_foot"))
	var low := INF
	var inv := node.global_transform.affine_inverse()
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is VisualInstance3D and not (n is Decal):
			var vi := n as VisualInstance3D
			var bb := vi.get_aabb()
			var xf := inv * vi.global_transform
			for i in 8:
				low = minf(low, (xf * bb.get_endpoint(i)).y)
		stack.append_array(n.get_children())
	var off := 0.0 if low == INF else low
	node.set_meta("impact_foot", off)
	return off


# ------------------------------------------------------------------ the frame

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	if not _bits.is_empty() or _mm.multimesh.visible_instance_count > 0:
		_step_bits(delta)
		_draw()
	if not _marks.is_empty():
		_step_marks(delta)
	if not _punches.is_empty():
		_step_punches(delta)
	if not _hangs.is_empty():
		var f := Engine.get_process_frames()
		for k in _hangs:
			var h: Dictionary = _hangs[k]
			if f - int(h["frame"]) > 2:
				(h["d"] as Decal).visible = false
	PerfClock.took("impact fx", t0)


func _add(kind: int, p: Vector3, v: Vector3, color: Color, size: float, life: float, floor_y := -INF, drag := 0.0) -> void:
	if _bits.size() >= MAX_BITS:
		return
	_bits.append({"k": kind, "p": p, "v": v, "c": color, "s": size, "t": 0.0, "life": life,
		"f": floor_y, "drag": drag, "x": _rng.randf()})


func _ring(at: Vector3, size: float, color: Color, life: float, band: float) -> void:
	_add(RING, at, Vector3.ZERO, color, size, life, -INF, band)


func _step_bits(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for b in _bits:
		b["t"] += dt / b["life"]
		if b["t"] >= 1.0:
			continue
		var k: int = b["k"]
		if k == DROP or k == SPARK_K:
			var v: Vector3 = b["v"]
			v.y -= G * dt
			b["v"] = v
			b["p"] += v * dt
			if b["p"].y <= b["f"]:
				if k == DROP:
					# (lands and lies there as a splat, fading as it soaks in)
					b["k"] = SPLAT
					b["p"] = Vector3(b["p"].x, b["f"] + 0.012, b["p"].z)
					b["s"] *= 1.8
					b["t"] = 0.0
					b["life"] = _rng.randf_range(2.5, 4.5)
				else:
					# (a spark skips once off the ground)
					b["p"].y = b["f"]
					b["v"] = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5)
		elif k == PUFF:
			var v2: Vector3 = b["v"]
			v2 *= 1.0 - minf(1.0, b["drag"] * dt)
			v2.y += 0.25 * dt   # (warm dust lifts)
			b["v"] = v2
			b["p"] += v2 * dt
		keep.append(b)
	_bits = keep


func _draw() -> void:
	var mm := _mm.multimesh
	var n := _bits.size()
	mm.visible_instance_count = n
	if n == 0:
		return
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3(0, 10, 10)
	var up_cam := cam.global_transform.basis.y if cam != null else Vector3.UP
	for i in n:
		var b: Dictionary = _bits[i]
		var k: int = b["k"]
		var t: float = b["t"]
		var s: float = b["s"]
		var p: Vector3 = b["p"]
		var basis: Basis
		if k == RING or k == SPLAT:
			var w := s * (0.35 + 0.65 * (1.0 - pow(1.0 - t, 3.0))) if k == RING else s
			basis = Basis(Vector3(w, 0, 0), Vector3(0, 0, w), Vector3(0, -1, 0)).rotated(Vector3.UP, b["x"] * TAU)
		else:
			var to_eye := (eye - p).normalized()
			var right := up_cam.cross(to_eye).normalized()
			var up := to_eye.cross(right)
			var sw := s
			var sh := s
			if k == PUFF:
				sw = s * (1.0 + 1.6 * t)
				sh = sw
			elif k == SPARK_K:
				# (stretched along its flight: a streak)
				var v: Vector3 = b["v"]
				if v.length() > 0.5:
					up = (v - to_eye * v.dot(to_eye)).normalized()
					right = up.cross(to_eye).normalized()
					sh = s * clampf(v.length() * 2.2, 1.0, 9.0)
			elif k == DROP:
				var v3: Vector3 = b["v"]
				sh = s * clampf(1.0 + v3.length() * 0.12, 1.0, 1.6)
				if v3.length() > 0.5:
					up = (v3 - to_eye * v3.dot(to_eye)).normalized()
					right = up.cross(to_eye).normalized()
			basis = Basis(right * sw, up * sh, to_eye)
		mm.set_instance_transform(i, Transform3D(basis, p))
		mm.set_instance_color(i, b["c"])
		mm.set_instance_custom_data(i, Color(t, float(k), b["drag"] if k == RING else b["x"], 0))


func _step_marks(dt: float) -> void:
	for m in _marks:
		var d: Decal = m["d"]
		if not d.visible:
			continue
		m["t"] += dt
		var f: float = m["t"] / m["life"]
		if f >= 1.0:
			d.visible = false
			continue
		# (dark and wet at first, soaking in and fading over its life)
		var c := d.modulate
		c.a = m["a"] * (1.0 - f * f)
		d.modulate = c


func _step_punches(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for p in _punches:
		var node: Node3D = p["node"]
		if not is_instance_valid(node):
			continue
		# (a spring that overshoots once and settles: stiffness 260, damping 14)
		var x: float = p["x"]
		var v: float = p["v"]
		var step := dt / 2.0
		for i in 2:
			v += (-x * 260.0 - v * 14.0) * step
			x += v * step
		p["x"] = x
		p["v"] = v
		var base: Vector3 = p["base"]
		node.scale = Vector3(base.x * (1.0 - x * 0.5), base.y * (1.0 + x), base.z * (1.0 - x * 0.5))
		if absf(x) < 0.001 and absf(v) < 0.01:
			node.scale = base
			continue
		keep.append(p)
	_punches = keep


func _print(at: Vector3, yaw: float) -> void:
	mark(at, Vector2(0.16, 0.3), Color(0.22, 0.22, 0.23, 0.5), 6.0, _print_tex, yaw)


## A boot print: a sole with a heel, tread across it.
static func _boot_tex() -> ImageTexture:
	var w := 32
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h
			# (wider at the ball, a waist, a round heel)
			var half := 0.78 if v < 0.55 else (0.5 if v < 0.7 else 0.66)
			var inside := absf(u) < half and v > 0.04 and v < 0.97 and not (v > 0.58 and v < 0.68)
			var tread := 0.7 + 0.3 * (1.0 if fposmod(v * 14.0, 1.0) < 0.55 else 0.0)
			img.set_pixel(x, y, Color(1, 1, 1, tread if inside else 0.0))
	return ImageTexture.create_from_image(img)
