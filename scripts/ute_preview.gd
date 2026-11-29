## The wallet shop's turning ute, for one phone: the person's real 3D ute
## (utes.gd) with the kit they own (ute_kit.gd) on a turntable, in its own
## little world, drawn off-screen. It's drawn once all the way round (FRAMES
## angles) each time the ute or its kit changes, the set goes to the phone
## once (phones.gd), and the phone spins through it itself: streaming 9 JPEGs a
## second lagged on most phones and kept the game drawing it the whole time.
## The piece of kit they've picked in the shop shows on it as a gold
## see-through preview until they buy it.
extends Node

const Utes := preload("res://scripts/utes.gd")
const SIZE := Vector2i(400, 250)
## Angles in one turn of the turntable (the phone blends between them as it spins)
const FRAMES := 36
const JPG_Q := 0.7
const TURN := 0.55            # rad/s round the turntable (the phone's spin: controller_page.gd)
const GOLD := Color("ffd23f")
const BG := Color("1b1e26")   # (the phone wallet's own panel colour)

var vp: SubViewport
var _turn: Node3D
var _car: Node3D
var _cam: Camera3D
var _key := ""
var _ghosts: Array = []       # the preview's see-through parts
var _ghost_mat: StandardMaterial3D
var _lift_ghost := false
var _ride := 0.0
var set_key := ""             # the ute and kit the set below is of
var frames: Array = []        # the set, JPEG per angle, as far as it's drawn
var _angle := -1              # the angle being drawn now (-1: the set's done)
var _out: Array = []          # messages for the phone not sent yet

func _ready() -> void:
	vp = SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.74)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	vp.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_energy = 0.55
	rim.light_color = Color(0.75, 0.85, 1.0)
	vp.add_child(rim)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.position = Vector3(0, 2.6, 8.6)
	vp.add_child(_cam)
	_cam.look_at(Vector3(0, 0.85, 0))
	# the turntable: a dark disc with a gold rim
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.3
	cm.bottom_radius = 3.4
	cm.height = 0.08
	cm.radial_segments = 64
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("2a2e38")
	dm.roughness = 0.8
	disc.material_override = dm
	disc.position.y = -0.04
	vp.add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.32
	tm.outer_radius = 3.42
	tm.rings = 64
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = GOLD
	rm.emission_enabled = true
	rm.emission = GOLD
	rm.emission_energy_multiplier = 0.6
	ring.material_override = rm
	vp.add_child(ring)
	_turn = Node3D.new()
	vp.add_child(_turn)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(GOLD, 0.55)
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

## Shows this ute ("hilux", "ranger" or "shark") with the kit they own, and
## `preview` (a kit id, or "") as the gold see-through part.
## `have`: the sets this phone already holds (key ids), which it's only told to show again.
func show_ute(ute: String, kit: Array, preview := "", have := {}) -> void:
	var key := "%s|%s|%s" % [ute, ",".join(kit), preview]
	if key == _key:
		return
	_key = key
	if have.has(key.sha1_text().substr(0, 12)):
		set_key = key
		frames.clear()
		_angle = -1
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_out = ["U %s %d" % [key_id(), FRAMES]]
		return
	if _car != null:
		_car.queue_free()
		_car = null
	_ghosts.clear()
	_lift_ghost = false
	var nm := ute.capitalize()
	if not Utes.has(nm):
		return
	_car = Utes.drivable(nm, Utes.OWN_PAINT[nm])
	_turn.add_child(_car)
	Utes.apply_kit(_car, ute, kit)
	_ride = float(_car.get_meta("ride", 0.0))
	if preview != "" and not kit.has(preview):
		_add_ghost(ute, kit, preview)
	_place_body((Utes.LIFT * 0.5) if _lift_ghost else 0.0)
	_start_set(key)

## Draws the turn again from the first angle, one angle a frame.
func _start_set(key: String) -> void:
	set_key = key
	frames.clear()
	_out.clear()
	_angle = 0
	_skip = 1
	_turn.rotation.y = _angle_y(0)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _angle_y(i: int) -> float:
	return -0.6 + TAU * float(i) / float(FRAMES)

func _add_ghost(ute: String, kit: Array, item: String) -> void:
	if not ResourceLoader.exists("res://scripts/ute_kit.gd"):
		return
	var K: Script = load("res://scripts/ute_kit.gd")
	if item == "lift":
		_lift_ghost = true
		return
	if item == "mudtyres":
		# (the new tyres over the stock ones, see-through)
		for w in ["FL", "FR", "RL", "RR"]:
			var spin := _car.get_node(w).get_node("Spin") as Node3D
			var tyre = K.part("mudtyres", ute)
			if tyre == null:
				return
			tyre.position.y = K.MUD_UP
			if (_car.get_node(w) as Node3D).position.x < 0.0:
				tyre.rotation.y = PI
			tyre.material_override = _ghost_mat
			spin.add_child(tyre)
			_ghosts.append(tyre)
		return
	for part in K.fit(item, ute, kit + [item]):
		for mi in [part] + part.find_children("*", "MeshInstance3D", true, false):
			if mi is MeshInstance3D:
				(mi as MeshInstance3D).material_override = _ghost_mat
		_car.get_node("Body").add_child(part)
		_ghosts.append(part)

## Just bought `item`: it's fitted for real, and the turn's drawn again with it
## on (the phone stamps it INSTALLED with a flash of its own).
func installed(ute: String, kit: Array, _item: String) -> void:
	_key = ""
	show_ute(ute, kit, "")

func _place_body(lift_bob: float) -> void:
	if _car == null:
		return
	var body := _car.get_node("Body") as Node3D
	body.position.y = _ride + 0.02 + lift_bob

func _process(_delta: float) -> void:
	if _angle < 0:
		return
	# (this frame drew the angle set last frame: keep it, turn to the next)
	if _grab():
		_angle += 1
	if _angle >= FRAMES:
		_angle = -1
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_turn.rotation.y = _angle_y(_angle)

var _skip := 1                # (the first frame after a change hasn't drawn it yet)

func _grab() -> bool:
	if _skip > 0:
		_skip -= 1
		return false
	var buf := PackedByteArray()
	if DisplayServer.get_name() == "headless":
		# (nothing's drawn headless: a tiny stand-in per angle, so the tests still see a set go)
		var im := Image.create(16, 10, false, Image.FORMAT_RGB8)
		im.fill(Color(BG, 1.0).lerp(GOLD, float(_angle) / float(FRAMES)))
		buf = im.save_jpg_to_buffer(0.5)
	else:
		var img := vp.get_texture().get_image()
		if img == null or img.is_empty():
			return false
		buf = img.save_jpg_to_buffer(JPG_Q)
	frames.append(buf)
	if _angle == 0:
		_out.append("U %s %d" % [set_key.sha1_text().substr(0, 12), FRAMES])
	_out.append("u %d %s" % [_angle, Marshalls.raw_to_base64(buf)])
	return true

## The set's key as the phone keeps it.
func key_id() -> String:
	return set_key.sha1_text().substr(0, 12)

## True once every angle's drawn.
func done() -> bool:
	return _angle < 0 and frames.size() == FRAMES

## The next message for the phone ("U key n" starts a set, "u i jpeg" each angle), or "".
func next_message() -> String:
	return "" if _out.is_empty() else String(_out.pop_front())

## True when every message for the set's gone.
func sent_all() -> bool:
	return _out.is_empty()

## Forgets what it's showing, so the next show_ute draws it again.
func forget() -> void:
	_key = ""
