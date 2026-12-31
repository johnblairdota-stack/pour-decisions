extends RefCounted

## The flights, moved out of main.gd: the high open over the city, the
## tower pick's camera and its river flights, the arrival at the picked tower
## (the CityCat run and the fly-in film), and the fly-past after top-out.
## `game` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const LineScript := preload("res://scripts/line.gd")
const Surrounds := preload("res://scripts/surrounds.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const TowerHand := preload("res://scripts/tower_hand.gd")
const Flight := preload("res://scripts/flight.gd")
const FlyFilm := preload("res://scripts/fly_film.gd")
const FlySites := preload("res://scripts/fly_sites.gd")
const SpireTopout := preload("res://scripts/spire_topout.gd")
## Topped out: a CityCat comes down the river past Riverlight, the camera
## rides behind it, then lifts off the water, up the tower to the signed
## corner of the roof. Any A skips it.
const FLY_T := 24.0                        # (lands on the signatures at 18 s, then holds there)
## The Riverlight flight starts this far in: its first seconds were empty water with the tower a speck
## on the far bank (clip review round 4, five critics). It now opens with the CityCat near Riverlight.
const FLY_SKIP := 7.0
## [s, camera (surroundings frame: from Riverlight's middle, x west, z north)]
## (the first two ride behind the boat and out on the river side, so it's
## in the shot, between the camera and the tower)
const FLY_BOAT := Vector3(420, Surrounds.RIVER_Y, -400)    # where the boat starts, going downstream at 12 m/s
const FLY_KEYS := [[0.0, Vector3(445, 9, -422)], [6.0, Vector3(373, 9, -422)], [10.0, Vector3(170, 20, -300)],
	[14.0, Vector3(50, 42, -95)], [18.0, Vector3(0, 0, 0)]]
const ARRIVE_BOAT_V := 19.0      # m/s (a CityCat does about 13: a little quick, for the screen)
const ARRIVE_UI_T := 0.8         # s at the end the floor pick's page fades up over (the camera all but still by then)
## The high open (the towers and transitions plan): the game opens high over Brisbane, the river
## through the city and every tower's reach in the one picture, then eases down onto the river
## cruise behind the join screen. It's a still from the master Blender scene with a slow push in
## and two bands of haze drifting across it: the far city at full render quality for the cost of
## one texture. Once a session, not on test runs; A goes straight to the river.
## Dev: `--highopen` shows it on test runs too.
const HIGH_PIC := "res://assets/open/brisbane_high.jpg"
const HIGH_FADE := 3.0        # s down onto the river
const HIGH_AGAIN := 2.5       # s on it when it's been seen this session (back at the tower pick)
## SCP's towers in the picture: [name, x, y of the tower's top as a share of the picture (worked out
## from the render's camera, tools/blender/spire/render_open.py), pin height px, label to the left].
## A crane light comes on at each in turn and its name with it. Hamilton Reach (Riverlight, Alcyone)
## is off the picture's right edge.
const HIGH_MARKS := [
	["Spire", 0.595, 0.164, 44.0, false],
	["Howard Smith Wharves", 0.734, 0.226, 58.0, true],
	["Skytower", 0.54, 0.249, 40.0, false],
	["1 William St", 0.422, 0.376, 46.0, true],
	["Queen's Wharf", 0.412, 0.39, 14.0, false],
	["Hamilton Reach ›", 0.76, 0.07, 0.0, true],
]
const HIGH_MARK_T := 1.2      # s till the first light, then one every HIGH_MARK_DT
const HIGH_MARK_DT := 0.75

var game: Main
var _fly_boat: Node3D
var _arrive_keys: Array = []     # [t, camera, look], game coordinates; the last one is the floor pick's own view
var _arrive_line: Array = []     # the CityCat's run in to the site, on the water
var _river_path: Array = []      # camera points low over the river, ending by the site (game x/z, y)
var _pick_boat: Node3D
var _pick_wake: MeshInstance3D
var _caption: CanvasLayer
var _hand_u := 0.0
var _hand_laps := 0              # times the cruise behind the join and the hand has started again
var _hand_veil: CanvasLayer      # the haze it starts again behind (under every page)
var _arrive_fl: Dictionary = {}  # the flight being flown (Flight.TOWERS), its keys in _arrive_keys
static var _high_seen := false
var _high_marks: Array = []   # [{pin, lamp, name, at}]
## The fly-in as a film (scripts/fly_film.gd): out of the cloud over Brisbane and down to the tower
## on one camera flight rendered from the model, the game's own camera flying the same line under it;
## then live from where the film ends onto the floor pick. No boat, no banking, no float.
var _fall_layer: CanvasLayer
## The film's city stays behind the floor pick it ended on, with the game's own site over it: nothing
## changes when the flight's over. It only gives way to the game's own city once the camera leaves
## that view (another floor's picked, or the pour starts), and then quickly, while the picture's moving.
var _fall_stay := Vector3.INF
var _fall_out := 1.0
## The truck dispatcher must never sit idle while the slab still needs concrete: nothing in the
## hopper, no truck anywhere between the plant and the pump, and the slab not full. Logged (an error
## on test runs) after 20 s of it. `--trucktest` also fails the run if it ever happens.
var _idle_dispatch := 0.0
var _tt_t := 0.0
var _tt_moved := false
var _tt_parked := false


func _init(main: Main) -> void:
	game = main


func start_fly() -> void:
	game._fly_on = true
	game._fly_t = 0.0
	if game.spire:
		# (Spire: up the face over Ann St, no boat: spire_topout.gd)
		game.hud.toast("Topped out! Press A to skip", 3.0)
		return
	game._fly_t = FLY_SKIP
	_fly_boat = preload("res://scripts/citycat.gd").boat()
	# (heading downstream, east: -x)
	_fly_boat.rotation.y = PI
	game.add_child(_fly_boat)
	game.hud.toast("Topped out! Press A to skip", 3.0)


func _fly_point(t: float) -> Vector3:
	var keys: Array = FLY_KEYS.duplicate(true)
	keys[keys.size() - 1][1] = game.slab_sign.ink_centre() + Main.REAL_ORIGIN + Vector3(-2.5, 10.0, 7.0)
	var i := 0
	while i < keys.size() - 2 and t > keys[i + 1][0]:
		i += 1
	var u := clampf((t - keys[i][0]) / (keys[i + 1][0] - keys[i][0]), 0.0, 1.0)
	var p0: Vector3 = keys[maxi(0, i - 1)][1]
	var p1: Vector3 = keys[i][1]
	var p2: Vector3 = keys[i + 1][1]
	var p3: Vector3 = keys[mini(keys.size() - 1, i + 2)][1]
	# (Catmull-Rom, so it never stops dead at a key)
	var u2 := u * u
	var u3 := u2 * u
	return -Main.REAL_ORIGIN + 0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u3)


func update_fly(delta: float) -> void:
	game._fly_t += delta
	_fly_hud(false)
	if _fly_boat != null:
		_fly_boat.position = -Main.REAL_ORIGIN + FLY_BOAT + Vector3(-12.0 * game._fly_t, 0.0, 0.0)
	if game._fly_t >= 17.5 and game._fly_t - delta < 17.5 and not game._ink_signers.is_empty() and game._ink_node != null:
		var names: Array = []
		for p in game._ink_signers:
			names.append(String(p.char_name))
		game.hud.toast("Signed by " + ", ".join(names), FLY_T - 17.5)
	if game._fly_t >= FLY_T or (game._human_a and game._fly_t > 0.5):
		end_fly()


func fly_camera() -> void:
	if game.spire:
		game.camera.position = SpireTopout.point(game, game._fly_t)
		game.camera.look_at(SpireTopout.look(game, game._fly_t), Vector3.UP)
		return
	game.camera.position = _fly_point(game._fly_t)
	var tower := -Main.REAL_ORIGIN + Vector3(0, game.level_y(game.floors()) * 0.7, 0)
	var look := tower.lerp(game.slab_sign.ink_centre(), smoothstep(12.0, 17.0, game._fly_t))
	game.camera.look_at(look, Vector3.UP)


## The HUD's frame and cards are off for the flight, so the tower gets the whole screen (round 4: the
## frame, mast ruler, photo card and Knock Off badge sat over the hero shot). The top message stays,
## for "Topped out!" and who signed the slab. (Each frame, as some cards are shown by their owners.)
func _fly_hud(on: bool) -> void:
	var hud: Node = game.hud
	var nodes: Array = []
	for c in hud.get_children():
		# (the drawn kit sits on its own layer, which the HUD shows each frame: hide what is on it)
		if c == hud._root or c is CanvasLayer:
			nodes.append_array(c.get_children())
		else:
			nodes.append(c)
	for c in nodes:
		if c == hud.toast_panel or not c is CanvasItem:
			continue
		if on:
			if c.has_meta("fly_hid"):
				c.remove_meta("fly_hid")
				c.visible = true
		elif c.visible:
			c.set_meta("fly_hid", true)
			c.visible = false


func end_fly() -> void:
	game._fly_on = false
	_fly_hud(true)
	if _fly_boat != null:
		_fly_boat.queue_free()
		_fly_boat = null
	game.skyline = true
	game.sky_zoom = 1
	if game.tutorial:
		game.hud.show_topout(game._topout_text)
		return
	game.handover = preload("res://scripts/handover.gd").new()
	game.add_child(game.handover)
	game.handover.finished.connect(func(): game.hud.show_topout(game._topout_text))
	game.handover.start(game)


func hand_veil_set(a: float) -> void:
	if _hand_veil == null:
		if a <= 0.0:
			return
		_hand_veil = CanvasLayer.new()
		_hand_veil.layer = -1
		game.add_child(_hand_veil)
		var r := ColorRect.new()
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hand_veil.add_child(r)
	var rect := _hand_veil.get_child(0) as ColorRect
	rect.color = Color(game.env.fog_light_color, a)
	_hand_veil.visible = a > 0.0


## The flight's path: low over the river to this site, from downstream (game coordinates).
func _river_pts() -> Array:
	if not _river_path.is_empty():
		return _river_path
	var out: Array = []
	if game.spire:
		var water_y := float(SpireSite.d.get("river_ahd", 0.3)) - SpireSite.street
		var tc := SpireSite.centroid(SpireSite.poly("plate"))
		var pts: Array = []
		for p in SpireSite.d.get("river_local", []):
			pts.append(SpireSite.g(p))
		var near := 0
		for i in pts.size():
			if (pts[i] as Vector2).distance_to(tc) < (pts[near] as Vector2).distance_to(tc):
				near = i
		# from downstream (New Farm reach), under the Story Bridge, to the city reach by the site
		var i0 := mini(pts.size() - 1, near + 7)
		for i in range(i0, near - 1, -1):
			var q: Vector2 = pts[i]
			out.append(Vector3(q.x, water_y + 9.0, q.y))
	else:
		# Riverlight (and the water tower): up Hamilton Reach to the site (the top-out fly, run in)
		for kk in FLY_KEYS.size() - 1:
			out.append(-Main.REAL_ORIGIN + (FLY_KEYS[kk][1] as Vector3) + Vector3(0, 3.0, 0))
	_river_path = out
	return out


## A point u (0..1) along the river path, smoothed (Catmull-Rom).
func _river_at(u: float) -> Vector3:
	var pts := _river_pts()
	if pts.size() < 2:
		return Vector3(0, 30, 60)
	var f := clampf(u, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	var t := f - i
	var p0: Vector3 = pts[maxi(0, i - 1)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(pts.size() - 1, i + 2)]
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)


## The CityCat and its wake, on the water ahead of the camera.
func _pick_boat_at(u: float, ahead: float) -> void:
	if _pick_boat == null:
		_pick_boat = preload("res://scripts/citycat.gd").boat()
		game.add_child(_pick_boat)
		_pick_wake = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(17.0, 84.0)
		_pick_wake.mesh = pm
		# (a V of foam off the stern, all in the shader: shaders/wake.gdshader)
		var wm := ShaderMaterial.new()
		wm.shader = preload("res://shaders/wake.gdshader")
		_pick_wake.material_override = wm
		_pick_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.add_child(_pick_wake)
	# (about 80 m ahead of the camera along the river, 14 m to the side)
	var cam_at := _river_at(u)
	var ua := u
	while ua < 1.2 and Vector2(_river_at(ua).x - cam_at.x, _river_at(ua).z - cam_at.z).length() < 80.0:
		ua += 0.004
	# (then the exact spot between the last two steps: stopping on a step made the boat
	# hop back and forth a few metres every time the count of steps changed)
	if ua > u and ua < 1.2:
		var lo := ua - 0.004
		var hi := ua
		for _k in 12:
			var mid := (lo + hi) * 0.5
			if Vector2(_river_at(mid).x - cam_at.x, _river_at(mid).z - cam_at.z).length() < 80.0:
				lo = mid
			else:
				hi = mid
		ua = (lo + hi) * 0.5
	var at := _river_at(ua)
	var nx := _river_at(ua + 0.02)
	var side := Vector3(nx.z - at.z, 0, -(nx.x - at.x)).normalized()
	at += side * 5.0
	var water := at.y - 9.0 - (3.0 if not game.spire else 0.0)
	_pick_boat.position = Vector3(at.x, water, at.z)
	var dir := Vector3(nx.x - at.x, 0, nx.z - at.z).normalized()
	if dir.length() > 0.1:
		_pick_boat.look_at(_pick_boat.position + dir, Vector3.UP)
		_pick_boat.rotate_y(PI * 0.5)      # (the model runs along its x)
		_pick_wake.position = _pick_boat.position - dir * 45.0 + Vector3(0, 0.15, 0)
		_pick_wake.look_at(_pick_wake.position + dir, Vector3.UP)


func _high_open(delta: float) -> void:
	if game._high == null:
		if game._high_done:
			return
		if not TowerHand.arrival.is_empty():
			game._high_done = true       # (the scene's come up straight into a tower's fly-in: that's the picture now)
			return
		game._high_done = true
		if (game.autotest and not OS.get_cmdline_user_args().has("--highopen")) or not ResourceLoader.exists(HIGH_PIC):
			return
		# (the whole of it once a session; a short look again each time they're back at the tower pick)
		game._high_hold = HIGH_AGAIN if _high_seen else Main.HIGH_HOLD
		game._high = CanvasLayer.new()
		game._high.layer = -2
		game.add_child(game._high)
		var pic := TextureRect.new()
		pic.texture = load(HIGH_PIC)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		game._high.add_child(pic)
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.96, 0.9, 0.0))
		g.set_color(1, Color(1.0, 0.96, 0.9, 0.0))
		g.add_point(0.5, Color(1.0, 0.96, 0.9, 0.34))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 8
		gt.height = 64
		for i in 2:
			var band := TextureRect.new()
			band.texture = gt
			band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			band.stretch_mode = TextureRect.STRETCH_SCALE
			band.mouse_filter = Control.MOUSE_FILTER_IGNORE
			game._high.add_child(band)
		_high_marks = []
		for m in HIGH_MARKS:
			var e := {"at": Vector2(float(m[1]), float(m[2])), "len": float(m[3]), "left": bool(m[4])}
			var pin := ColorRect.new()
			pin.color = Color(1, 1, 1, 0.85)
			pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.add_child(pin)
			var lamp := ColorRect.new()
			lamp.color = Color("ff3b30")
			lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.add_child(lamp)
			var nm := UI.label(String(m[0]), 22, UI.WHITE, 6)
			pic.add_child(nm)
			e["pin"] = pin
			e["lamp"] = lamp
			e["name"] = nm
			_high_marks.append(e)
		game._high_t = 0.0
	if game._human_a and game._high_t > 0.6:
		game._high_t = maxf(game._high_t, game._high_hold)
	game._high_t += minf(delta, 0.1)
	var vs: Vector2 = game.get_viewport().get_visible_rect().size
	game._high_a = 1.0 - smoothstep(game._high_hold, game._high_hold + HIGH_FADE, game._high_t)
	var pic := game._high.get_child(0) as TextureRect
	# (a slow push in on the river's bend below the city, quickening as it goes down to the water)
	var u := game._high_t / (game._high_hold + HIGH_FADE)
	# (fitted to cover the screen and kept to its right-hand side: the towers stand right of the
	# picture's middle, and the join panel covers the screen's right, so the city sits left of that)
	var tex_size: Vector2 = pic.texture.get_size()
	var fit := maxf(vs.x / tex_size.x, vs.y / tex_size.y)
	pic.size = tex_size * fit
	pic.position = Vector2(vs.x - pic.size.x, (vs.y - pic.size.y) * 0.5)
	pic.pivot_offset = vs * Vector2(0.65, 0.62) - pic.position
	pic.scale = Vector2.ONE * (1.0 + 0.1 * u + 0.5 * pow(maxf(0.0, (game._high_t - game._high_hold) / HIGH_FADE), 2.0))
	pic.modulate.a = game._high_a
	# (the towers' crane lights and names: placed on the picture as it's fitted to the screen, so they
	# ride the push in with it)
	for i in _high_marks.size():
		var e: Dictionary = _high_marks[i]
		var on := 1.0 if _high_seen else smoothstep(0.0, 0.35, game._high_t - HIGH_MARK_T - HIGH_MARK_DT * i)
		var top: Vector2 = (e["at"] as Vector2) * tex_size * fit
		var up: float = e["len"]
		var pin := e["pin"] as ColorRect
		pin.size = Vector2(2.0, up * on)
		pin.position = top + Vector2(-1.0, -up * on)
		pin.visible = up > 0.0 and on > 0.0
		var lamp := e["lamp"] as ColorRect
		lamp.size = Vector2(10.0, 10.0)
		lamp.position = top + Vector2(-5.0, -up * on - 10.0)
		lamp.visible = up > 0.0 and on > 0.0
		# (a slow aviation-light blink, each tower out of step with the next)
		lamp.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(game._high_t * 3.2 + i * 1.7))
		var nm := e["name"] as Label
		var ns: Vector2 = nm.get_minimum_size()
		nm.position = top + Vector2((-ns.x - 10.0) if e["left"] else 10.0, -up - ns.y * 0.5 - 4.0)
		nm.modulate.a = on
	for i in 2:
		var band := game._high.get_child(1 + i) as TextureRect
		band.size = Vector2(vs.x * 2.2, vs.y * (0.2 + 0.08 * i))
		band.position = Vector2(-vs.x * 0.6 + (18.0 if i == 0 else -11.0) * game._high_t, vs.y * (0.3 + 0.17 * i))
		band.modulate.a = game._high_a * smoothstep(0.0, 1.5, game._high_t)
	if game._high_t >= game._high_hold + HIGH_FADE:
		game._high.queue_free()
		game._high = null
		game._high_a = 0.0
		_high_marks = []
		_high_seen = true


## Behind the hand: a slow flight up the river, never stopping.
func hand_camera(delta: float) -> void:
	_high_open(delta)
	_hand_u += delta * 0.012
	if _hand_u >= 0.7:
		_hand_u -= 0.7
		_hand_laps += 1
	# (the cruise starts again every 58 s: the jump back down the river goes by behind a moment of
	# river haze, not as a cut)
	var veil := smoothstep(0.7 - 1.3 * 0.012, 0.7 - 0.15 * 0.012, _hand_u)
	if _hand_laps > 0:
		veil = maxf(veil, 1.0 - smoothstep(0.1 * 0.012, 1.3 * 0.012, _hand_u))
	hand_veil_set(veil)
	game._on_river = true
	var p := _river_at(_hand_u) + Vector3(0, 22.0, 0)
	var ahead := _river_at(_hand_u + 0.18) + Vector3(0, 16.0, 0)     # (up the reach: the skyline over the water)
	game.camera.position = p
	game.camera.look_at(ahead, Vector3.UP)
	_pick_boat_at(_hand_u, 0.035)


## The CityCat's run in: the last few hundred metres of river before the site (game coordinates, on
## the water). Riverlight: down Hamilton Reach from the city to the Northshore Hamilton terminal.
## Spire: up the Town Reach past Howard Smith Wharves, the city ahead.
func _arrive_boat_line() -> Array:
	if not _arrive_line.is_empty():
		return _arrive_line
	var out: Array = []
	var fl: Dictionary = _arrive_fl if not _arrive_fl.is_empty() else Flight.of("spire" if game.spire else "riverlight")
	if String(fl["frame"]) == "spire":
		var y := float(SpireSite.d.get("river_ahd", 0.3)) - SpireSite.street
		for q in fl["line"]:
			var gq := SpireSite.g(q)
			out.append(Vector3(gq.x, y, gq.y))
	else:
		for q in fl["line"]:
			out.append(-Main.REAL_ORIGIN + Vector3(float(q[0]), Surrounds.RIVER_Y, float(q[1])))
	_arrive_line = out
	return out


## [where the CityCat is, which way it's heading] t seconds into the run (it eases up at the end of the line).
func _arrive_boat(t: float) -> Array:
	var line := _arrive_boat_line()
	var total := 0.0
	for i in line.size() - 1:
		total += (line[i] as Vector3).distance_to(line[i + 1])
	# (the run is timed to end as the boat comes up to the end of its line, nearest the site)
	var s := maxf(0.0, total - ARRIVE_BOAT_V * game.ARRIVE_RIVER_T - 35.0) + ARRIVE_BOAT_V * t
	var ease_at := total - 45.0
	if s > ease_at:
		s = ease_at + 45.0 * (1.0 - exp(-(s - ease_at) / 45.0))
	var at: Vector3 = line[0]
	var dir: Vector3 = ((line[1] as Vector3) - at).normalized()
	if s < 0.0:
		return [at + dir * s, dir]
	for i in line.size() - 1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var l := a.distance_to(b)
		if s <= l or i == line.size() - 2:
			# (the heading turns through each corner, not at it)
			var d0: Vector3 = (b - a).normalized()
			var d_prev: Vector3 = (a - (line[i - 1] as Vector3)).normalized() if i > 0 else d0
			var d_next: Vector3 = ((line[i + 2] as Vector3) - b).normalized() if i < line.size() - 2 else d0
			var u := clampf(s / l, 0.0, 1.0)
			var h := d_prev.lerp(d0, 0.5).lerp(d0, smoothstep(0.0, 0.5, u)).lerp(d0.lerp(d_next, 0.5), smoothstep(0.5, 1.0, u))
			return [a.lerp(b, u), h.normalized()]
		s -= l
	return [at, dir]


func _arrive_place_boat(t: float) -> void:
	if _pick_boat == null:
		_pick_boat_at(0.0, 0.0)       # (builds the boat and its wake)
	var b := _arrive_boat(t)
	var at: Vector3 = b[0]
	var dir: Vector3 = b[1]
	_pick_boat.position = at
	_pick_boat.look_at(at + dir, Vector3.UP)
	_pick_boat.rotate_y(PI * 0.5)      # (the model runs along its x)
	_pick_wake.position = at - dir * 45.0 + Vector3(0, 0.15, 0)
	_pick_wake.look_at(_pick_wake.position + dir, Vector3.UP)


## The flight's keys: behind the CityCat down the river, the site ahead and to one side the whole way,
## then off the water in one arc round the end of the building to the floor pick's own view
## (`fin`, `fin_look`: the last key, which the floor pick's camera owns).
func _arrive_build(tower: Vector3, fin: Vector3, fin_look: Vector3) -> Array:
	var fl := _arrive_fl
	var keys: Array = []
	var n := 4
	for i in n + 1:
		var t := game.ARRIVE_RIVER_T * i / n
		var b := _arrive_boat(t)
		var at: Vector3 = b[0]
		var dir: Vector3 = b[1]
		var side := Vector3(dir.z, 0, -dir.x)
		if side.dot(tower - at) > 0.0:
			side = -side                    # (the camera rides on the far side of the boat from the site)
		var ch := Flight.chase(fl, float(i) / n, at, dir, side, tower)
		var cam: Vector3 = ch[0]
		var look: Vector3 = ch[1]
		keys.append([t, cam, look])
	var r: Vector3 = keys[n][1]
	var out_n := Vector3(fin.x - fin_look.x, 0, fin.z - fin_look.z).normalized()     # (the side the floor pick looks in from)
	var e := Vector3(out_n.z, 0, -out_n.x)
	var deck := fin_look.y
	# (round the end of the building: [s, along e, along out_n, m over the deck, how far the look's gone to the deck])
	var arc: Array = fl["arc"]
	var floor_y := float(fl["floor_y"])
	var floor_n := int(fl["floor_n"])
	game.ARRIVE_T = float(fl["total_t"])
	# (Riverlight: round the east end, the crew's own wing; the west wing stands at the other)
	e *= -float(fl["end"])
	for k in arc:
		var p := Vector3(fin_look.x, deck + float(k[3]), fin_look.z) + e * float(k[1]) + out_n * float(k[2])
		if arc.find(k) < floor_n:
			p.y = maxf(p.y, floor_y)        # (Spire's last two are already down over the cathedral grounds and Ann St)
		keys.append([float(k[0]), p, tower.lerp(fin_look, float(k[4]))])
	# (the first of the arc sits between the river and the site, wherever the river is)
	var k1: Array = keys[n + 1]
	var p1: Vector3 = r.lerp(k1[1], 0.62)
	k1[1] = Vector3(p1.x, lerpf(r.y, maxf(deck + float(arc[0][3]), floor_y + 8.0), float(fl["rise"])), p1.z)
	keys.append([game.ARRIVE_T, fin, fin_look])
	return keys


## A point on the flight at t (which = 1 camera, 2 look): the kit's curve through the keys.
func _arrive_at(t: float, which: int) -> Vector3:
	return Flight.at(_arrive_keys, t, which)


## Playing a card: its picture dissolves onto the river, a short run behind the CityCat with the site
## ahead, then one arc off the water and round onto the floor pick (whose page fades up as it lands).
## `fin` is where the floor pick's own camera wants to be (it looks at cam_focus).
func arrive_camera(delta: float, fin: Vector3) -> void:
	var a: Dictionary = TowerHand.arrival
	if not a.has("on"):
		# (the floor pick is set up behind the picture: its floors, the crew on the deck, its camera)
		a["on"] = true
		a["t"] = 0.0
		if game._high != null:
			# (a card played while the opening picture was still up: it's only moved on from the hand's
			# camera, and would sit there under the whole flight)
			game._high.queue_free()
			game._high = null
			game._high_a = 0.0
			_high_marks = []
			_high_seen = true
		_arrive_keys = []
		_arrive_line = []
		_arrive_fl = Flight.of(String(a["card"].get("id", "")))
		game.ARRIVE_RIVER_T = float(_arrive_fl["river_t"])
		game.ARRIVE_T = float(_arrive_fl["total_t"])
		game._arrive_apex = -1.0
		a["film"] = FlyFilm.ready(_arrive_fl) and not OS.get_cmdline_user_args().has("--riverflight")
		game.selector.arrive_site(a["card"])
		game._light_snap = true       # (behind the picture: straight to that floor's own light, so nothing shifts on landing)
		return
	if a.get("film", false):
		_arrive_film(delta, fin, a)
		return
	if game._human_a and float(a["t"]) > 0.4:
		a["skip"] = true                 # (A: the rest of it at six times the speed)
	# (a moment's float at the top of the arc: the flight's own clock eases there)
	var dt := minf(delta, 0.1) * (6.0 if a.get("skip", false) else 1.0) * Flight.rate(float(a["t"]), game._arrive_apex)
	a["t"] = minf(float(a["t"]) + dt, game.ARRIVE_T)
	var t: float = a["t"]
	var tower := Vector3(game.SC.x, game.cam_focus.y * 0.6 + 4.0, game.SC.z)
	if game.spire:
		var pc := SpireSite.centroid(SpireSite.poly("plate"))
		tower = Vector3(pc.x, game.cam_focus.y, pc.y)
	if _arrive_keys.is_empty() or t < game.ARRIVE_RIVER_T - 0.6:
		# (built again while it's still on the river: the floor pick's camera takes a moment to find
		# its deck, and the arc is measured up from that deck)
		_arrive_keys = _arrive_build(tower, fin, game.cam_focus)
		game._arrive_apex = Flight.apex_t(_arrive_keys, game.ARRIVE_RIVER_T)
		game._arrive_gate = Flight.gate_t(_arrive_fl, _arrive_keys)
	var last: Array = _arrive_keys[_arrive_keys.size() - 1]
	last[1] = fin
	last[2] = game.cam_focus
	TowerHand.uncover(smoothstep(0.3, 1.3, t), 0.03 * t)
	_arrive_place_boat(t)
	if _caption == null:
		_caption = CanvasLayer.new()
		_caption.layer = 6
		game.add_child(_caption)
		var strip := UI.pill(Color(0.05, 0.06, 0.08, 0.8), Vector4(24, 8, 28, 8))
		strip.add_child(UI.head(String(a["card"]["caption"]), 34, Color("f4f2ec")))
		_caption.add_child(strip)
		UI.place(strip, Vector2(0, 1), Vector2(48, -56))      # (bottom left: clear of the CityCat)
	(_caption.get_child(0) as CanvasItem).modulate.a = smoothstep(0.8, 1.6, t) * (1.0 - smoothstep(game.ARRIVE_T - ARRIVE_UI_T - 1.2, game.ARRIVE_T - ARRIVE_UI_T - 0.2, t))
	game.camera.position = _arrive_at(t, 1)
	game.camera.look_at(_arrive_at(t, 2), Vector3.UP)
	# (the feel: banked into the turns, the lens opening with the speed, both gone as it settles)
	var feel := Flight.feel(_arrive_keys, t, game.ARRIVE_RIVER_T)
	a["roll"] = lerpf(float(a.get("roll", 0.0)), float(feel["roll"]), minf(1.0, dt * 2.5))
	game.camera.rotate_object_local(Vector3(0, 0, 1), -float(a["roll"]))
	game.camera.fov = lerpf(game.camera.fov, float(feel["fov"]), minf(1.0, dt * 5.0))
	game._arrive_snd = {"t": t}
	if OS.get_cmdline_user_args().has("--arrivedbg"):      # (dev: the flight, frame by frame, to measure its speed)
		print("ARR t=%.2f cam=%s look=%s fin=%s v=%.0f roll=%.1f fov=%.1f apex=%.1f gate=%.1f" % [t, str(game.camera.position.snapped(Vector3.ONE * 0.1)), str(_arrive_at(t, 2).snapped(Vector3.ONE * 0.1)), str(fin.snapped(Vector3.ONE * 0.1)), float(feel["v"]), rad_to_deg(float(a["roll"])), game.camera.fov, game._arrive_apex, game._arrive_gate])
	game.selector.arrive_fade(smoothstep(game.ARRIVE_T - ARRIVE_UI_T, game.ARRIVE_T - 0.2, t))
	if TowerHand.shots != "" and TowerHand.shots != "-":
		for sh in [["order_5_flight", 3.0], ["order_6_arrive", 9.0]]:
			if t >= float(sh[1]) and t - dt < float(sh[1]):
				TowerHand.shot(sh[0], game.get_viewport())
	if t >= game.ARRIVE_T:
		TowerHand.arrival = {}
		game.camera.fov = Flight.FOV
		game._arrive_snd = {}
		_arrive_fl = {}
		TowerHand.uncover(1.0)
		_caption.queue_free()
		_caption = null
		if _pick_boat != null:
			_pick_boat.queue_free()
			_pick_wake.queue_free()
			_pick_boat = null
		game.selector.arrive_done()


## The model's own metres (x east, y north, z AHD) in the game's.
func _spire_local(p: Vector3) -> Vector3:
	var q := SpireSite.g([p.x, p.y])
	return Vector3(q.x, p.z - SpireSite.street, q.y)


func _arrive_film(delta: float, fin: Vector3, a: Dictionary) -> void:
	var fl := _arrive_fl
	var to_game: Callable = _spire_local if game.spire else FlySites.riverlight
	if _fall_layer == null:
		_fall_layer = FlyFilm.make(game, fl)
		FlyFilm.set_wide(_fall_layer, to_game)
		if game._spire_world != null:
			FlyFilm.site(_fall_layer, game._spire_world, game.camera, game.env, game.spire)
	# (the film runs down the tower's face past every deck's floor pick and is stopped on the frame of
	# the one the crew is up to: the game just fades up over that held frame. Only a floor pick the
	# film has no frame for is flown on to live as the film fades.)
	var stop := FlyFilm.stop_t(_fall_layer, fin, to_game)
	var same := stop >= 0.0
	var ft := FlyFilm.end_t(_fall_layer, stop)
	var last: Array = FlyFilm.cam(_fall_layer, ft)
	var from: Vector3 = to_game.call(last[0])
	var aim: Vector3 = to_game.call(last[1])
	game.ARRIVE_T = ft + (FlyFilm.HAND_T if same else FlyFilm.LIVE_T)
	if game._human_a and float(a["t"]) > 0.4:
		a["skip"] = true                 # (A: the film's dropped and the rest goes by at six times the speed)
	var dt := minf(delta, 0.1) * (6.0 if a.get("skip", false) else 1.0)
	a["t"] = minf(float(a["t"]) + dt, game.ARRIVE_T)
	var t: float = a["t"]
	TowerHand.uncover(smoothstep(0.0, 0.6, t), 0.03 * t)
	var clk: Array = FlyFilm.clock(_fall_layer, t, stop, a.get("skip", false))
	FlyFilm.draw(_fall_layer, t, a.get("skip", false), same, stop)
	if (t < ft) if not same else (not FlyFilm.held(_fall_layer) and t < game.ARRIVE_T):
		# (under the film: the same camera, so the live site's already there as the film fades. It is
		# exactly where the film's was for the frame on the screen now: FlyFilm.clock.)
		# (and from the end of the run in it looks down onto the deck it's going to stop at: FlyFilm.aim)
		game.camera.position = to_game.call(FlyFilm.cam(_fall_layer, float(clk[0]))[0])
		game.camera.look_at(FlyFilm.aim(_fall_layer, float(clk[1]), stop, game.camera.position, game.cam_focus, to_game), Vector3.UP)
	elif same:
		game.camera.position = fin
		game.camera.look_at(game.cam_focus, Vector3.UP)
	else:
		var keys: Array = [[0.0, from, aim], [FlyFilm.LIVE_T, fin, game.cam_focus]]
		game.camera.position = Flight.at(keys, t - ft, 1)
		game.camera.look_at(Flight.at(keys, t - ft, 2), Vector3.UP)
	FlyFilm.follow(_fall_layer, game.camera)
	if OS.get_cmdline_user_args().has("--arrivedbg"):      # (dev: where the floor pick stands, for render_film.py's END)
		print("FILMDBG fin=%s focus=%s th=%.5f off=%s street=%.3f" % [str(fin), str(game.cam_focus), SpireSite.th, str(SpireSite.off), SpireSite.street])
	game.camera.fov = Flight.FOV
	if _caption == null:
		_caption = CanvasLayer.new()
		_caption.layer = 6
		game.add_child(_caption)
		var strip := UI.pill(Color(0.05, 0.06, 0.08, 0.8), Vector4(24, 8, 28, 8))
		strip.add_child(UI.head(String(a["card"]["caption"]), 34, Color("f4f2ec")))
		_caption.add_child(strip)
		UI.place(strip, Vector2(0, 1), Vector2(48, -56))
	(_caption.get_child(0) as CanvasItem).modulate.a = smoothstep(1.2, 2.0, t) * (1.0 - smoothstep(game.ARRIVE_T - ARRIVE_UI_T - 1.2, game.ARRIVE_T - ARRIVE_UI_T - 0.2, t))
	game._arrive_snd = {"t": t, "fall": clampf(t / game.ARRIVE_T, 0.0, 1.0)}
	game.selector.arrive_fade(smoothstep(game.ARRIVE_T - ARRIVE_UI_T, game.ARRIVE_T - 0.2, t))
	# (the floor pick's shading is over the film from the moment the cloud parts: the picture it lands
	# on is the picture it flew in)
	if not a.get("skip", false):
		game.selector.arrive_shade(maxf(smoothstep(game.ARRIVE_T - ARRIVE_UI_T, game.ARRIVE_T - 0.2, t), smoothstep(0.2, FlyFilm.CLOUD_T + 0.4, t)))
	if t >= game.ARRIVE_T:
		TowerHand.arrival = {}
		game._arrive_snd = {}
		_arrive_fl = {}
		TowerHand.uncover(1.0)
		if same and not a.get("skip", false):
			_fall_stay = fin              # (the film's city stays behind the floor pick: _film_stay)
			_fall_out = 1.0
		else:
			FlyFilm.done(_fall_layer, game.camera)
			_fall_layer.queue_free()
			_fall_layer = null
		_caption.queue_free()
		_caption = null
		if _pick_boat != null:
			_pick_boat.queue_free()
			_pick_wake.queue_free()
			_pick_boat = null
		game.selector.arrive_done()


func film_stay(delta: float, picking: bool) -> void:
	if _fall_layer == null or _fall_stay == Vector3.INF:
		return
	if _fall_out >= 1.0 and picking and game.camera.position.distance_to(_fall_stay) < FlyFilm.STAY_M:
		FlyFilm.follow(_fall_layer, game.camera)
		return
	_fall_out -= delta / FlyFilm.LEAVE_T
	FlyFilm.follow(_fall_layer, game.camera)
	FlyFilm.leave(_fall_layer, maxf(0.0, _fall_out))
	if _fall_out <= 0.0:
		FlyFilm.done(_fall_layer, game.camera)
		_fall_layer.queue_free()
		_fall_layer = null
		_fall_stay = Vector3.INF


func watch_dispatch(delta: float) -> void:
	var feeding := false
	for t in game.line.trucks:
		if not (String(t["state"]) in ["leave", "leave_wait", "road", "turned"]):
			feeding = true
	if game._filled_ratio() < 1.0 and not feeding and game.line.hopper < 0.3:
		_idle_dispatch += delta
		if _idle_dispatch > 20.0 and _idle_dispatch - delta <= 20.0:
			var msg := "[dispatch] no truck coming for 20 s with the slab at %d%%: %s" % [int(game._filled_ratio() * 100), game.line.dispatch_debug()]
			if game.autotest:
				push_error(msg)
				if game._truck_test:
					print("[trucktest] FAIL")
					game.get_tree().quit(1)
			else:
				print(msg)
	else:
		_idle_dispatch = 0.0
	if game._truck_test and game.phase == "pour" and _tt_t >= 0.0:
		_tt_t += delta
		var bo = game.crew.crew["boom"]
		if _tt_t > 3.0 and not _tt_moved:
			# (the boom operator off the remote, round on the far walkway: the stall seen 15 Nov)
			_tt_moved = true
			bo.busy = ""
			var far := game.walkway_point(game.walkway_param(Vector2(game.SC.x, game.SC.z - game.BD)))
			bo.position = Vector3(far.x, game.work_y, far.y)
			print("[trucktest] boom operator moved to the far walkway at %s" % str(bo.position))
			var st: Vector3 = (game.stations["boom"]["node"] as Node3D).global_position
			var path: Array = game.bots._bfs(bo.position, Vector3(st.x, game.work_y, st.z), "deck", bo)
			print("[trucktest]   station %s walkable %s roomy %s, start walkable %s, bounds %s, path %d" % [str(st), game.walk_area.walkable(st, "deck", bo), game.bots._roomy(Vector3(st.x, game.work_y, st.z), "deck", bo), game.walk_area.walkable(bo.position, "deck", bo), str(game.walk_area.walk_bounds("deck")), path.size()])
		if _tt_moved and bo.busy == "boom":
			print("[trucktest] boom operator back on the remote after %.1fs" % (_tt_t - 3.0))
			_tt_t = -1.0
		elif _tt_moved and _tt_t > 60.0:
			print("[trucktest] FAIL: the boom operator never got back to the remote (at %s)" % str(bo.position))
			game.get_tree().quit(1)
	if game._truck_test and game.phase == "pour":
		for tr in game.line.trucks:
			if tr["state"] == "back" and not _tt_parked:
				# (the pump operator right behind the truck backing in: the hopper stall seen 15 Nov)
				_tt_parked = true
				var rear: Vector3 = (tr["node"] as Node3D).global_transform * Vector3(-5.6, 0, 0)
				var pp = game.crew.crew["pump"]
				pp.position = Vector3(17.0, 0, 6.8) if not game.spire else LineScript.PUMP_POS + LineScript.DIR * 6.6 + LineScript.SIDE * 0.5     # (its old waiting spot by the panel: the stall in the logs)
				print("[trucktest] pump operator put behind the reversing truck's rear at %s" % str(pp.position))
			if tr["state"] == "back" and float(tr.get("blocked_t", 0.0)) > 25.0:
				print("[trucktest] FAIL: a truck sat 25 s behind someone and never reached the hopper")
				game.get_tree().quit(1)
	if game._truck_test and game.phase == "pour" and game._filled_ratio() >= 1.0:
		print("[trucktest] PASS: the slab filled after the bad loads and the blockage")
		game._truck_test = false
