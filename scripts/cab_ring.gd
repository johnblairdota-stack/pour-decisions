## The crane op's ring on Spire: the same one Riverlight's cab steers by (John, 7 Dec: both tower
## cranes use the same controls, the ring under the load). A ring under the hook with the four call
## arrows (SLEW LEFT, SLEW RIGHT, TROLLEY OUT, TROLLEY IN, left and right the crane op's own), the
## dogger's call lit gold. The op pushes the stick toward an arrow, as it looks on the TV, and the
## crane goes that way. It only draws and reads the stick; mast_climb.gd moves the crane.
extends Node3D

const F := preload("res://scripts/factory.gd")

const R := 3.0               # m, the ring's radius
const DROP := 2.2            # m under the hook
const GOLD := Color(1.0, 0.78, 0.17, 1.0)
const DIM := Color(1, 1, 1, 0.55)
const CALLS := ["SLEW LEFT", "SLEW RIGHT", "TROLLEY OUT", "TROLLEY IN"]

var game
var _arrows: Array = []
var _mats: Array = []
var _words: Array = []

func setup(g) -> void:
	game = g
	visible = false
	var t := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = R - 0.05
	tm.outer_radius = R + 0.05
	tm.rings = 48
	t.mesh = tm
	t.scale = Vector3(1, 0.3, 1)
	t.material_override = _mat(Color(1, 1, 1, 0.35))
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(t)
	for i in 4:
		var m := _mat(DIM)
		var a := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.9, 1.1, 0.06)
		a.mesh = pm
		a.material_override = m
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(a)
		_arrows.append(a)
		_mats.append(m)
		var w := F.label3d(CALLS[i], 40, Color.WHITE)
		w.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		w.pixel_size = 0.03   # (the Spire camera sits well back: big enough to read on the TV)
		w.outline_size = 8
		w.render_priority = 13
		w.outline_render_priority = 12
		add_child(w)
		_words.append(w)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	m.render_priority = 11
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Each call's way in the world (x, z), for a hook at `hook` on a crane standing at `base`.
static func dirs(hook: Vector3, base: Vector3) -> Dictionary:
	var out := Vector2(hook.x - base.x, hook.z - base.z)
	out = out.normalized() if out.length() > 0.01 else Vector2(1, 0)
	# (right as the op sees it, sat looking out along the jib: clockwise from above)
	var right := Vector2(-out.y, out.x)
	return {"SLEW LEFT": -right, "SLEW RIGHT": right, "TROLLEY OUT": out, "TROLLEY IN": -out}

## A way in the world as the stick would push it on the TV (the mapping the players walk with).
func stick_of(world: Vector2) -> Vector2:
	var s := Vector3(world.x, 0, world.y).rotated(Vector3.UP, -game.cam_yaw)
	return Vector2(s.x, s.z)

## The call whose arrow, as it looks on the TV, is nearest the way the stick's pushed ("" for a
## stick that's home).
func pick(stick: Vector2, hook: Vector3, base: Vector3) -> String:
	if stick.length() < 0.4:
		return ""
	var best := ""
	var best_d := -2.0
	var d := dirs(hook, base)
	for k in d:
		var dot: float = stick.normalized().dot(stick_of(d[k]).normalized())
		if dot > best_d:
			best_d = dot
			best = k
	return best

const GLYPHS := ["➡", "↘", "⬇", "↙", "⬅", "↖", "⬆", "↗"]

## For the phone: the arrow the way to push the stick for that call ("" for a call that isn't one of the four).
func glyph(call: String, hook: Vector3, base: Vector3) -> String:
	var d := dirs(hook, base)
	if not d.has(call):
		return ""
	var s := stick_of(d[call])
	return GLYPHS[posmod(int(round(atan2(s.y, s.x) / (PI * 0.25))), 8)]

func draw(show: bool, hook: Vector3, base: Vector3, call: String) -> void:
	visible = show
	if not show:
		return
	position = hook - Vector3(0, DROP, 0)
	var read := Vector3(-PI * 0.5, game.cam_yaw, 0)   # (flat words turned to read from the camera)
	var d := dirs(hook, base)
	for i in 4:
		var w: Vector2 = d[CALLS[i]]
		var v := Vector3(w.x, 0, w.y)
		var lit: bool = call == CALLS[i]
		var a: MeshInstance3D = _arrows[i]
		a.position = v * (R - 0.3)
		# (the prism's point is its +Y: laid flat, pointing out along the call's way)
		a.basis = Basis(v.cross(Vector3.UP).normalized(), v, Vector3.UP)
		(_mats[i] as StandardMaterial3D).albedo_color = GOLD if lit else DIM
		var l: Label3D = _words[i]
		l.position = v * (R + 2.6)
		l.rotation = read
		l.modulate = Color(1.0, 0.82, 0.25) if lit else Color(1, 1, 1, 0.85)
