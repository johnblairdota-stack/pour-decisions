## The boom op's target while the hose hand calls the concrete: a ring on the deck round the hose
## hand, as far as the end hose reaches (main.gd HOSE_REACH), and a dot on the deck under the boom tip.
## Dot inside the ring: the ring is whole, thick and green. Dot drifting out: the ring goes thin,
## amber and pulses, with an arrow from the dot back to the hose hand. So the shape says it as well
## as the colour, and the boom op's own prompt says it in words (main.gd: "on Nev" / "back to Nev"). Clip review round 7: "keep over Nev" for 40 s with no hit or miss shown
## (rl_boom, sp_schwing_pour). It only draws: no pay, the pour already pays for good concrete.
extends Node3D

const ON := 0.65              # share of the reach the tip can be off and still count as on
const GREEN := Color(0.35, 0.95, 0.45, 0.9)
const AMBER := Color(1.0, 0.72, 0.15, 0.9)
const LIFT := 0.06            # m over the deck

var game
var _ring: MeshInstance3D
var _ring_m: StandardMaterial3D
var _dot: MeshInstance3D
var _arrow: MeshInstance3D
var _arrow_m: StandardMaterial3D
var _seen := 0.0              # seconds since the last draw: the ring hides itself when it stops

func setup(g, reach: float) -> void:
	game = g
	visible = false
	_ring_m = _mat(GREEN)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = reach - 0.09
	tm.outer_radius = reach + 0.09
	tm.rings = 48
	_ring.mesh = tm
	_ring.scale = Vector3(1, 0.25, 1)
	_ring.material_override = _ring_m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_dot = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.42
	cm.height = 0.04
	_dot.mesh = cm
	_dot.material_override = _mat(Color(1, 1, 1, 0.95))
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dot)
	_arrow_m = _mat(AMBER)
	_arrow = MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.7, 0.9, 0.05)
	_arrow.mesh = pm
	_arrow.material_override = _arrow_m
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arrow)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	m.render_priority = 11
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Each frame the boom op is steering: `hand` is the hose hand's feet, `tip` the deck under the boom
## tip. Returns whether the tip is on them.
func draw(hand: Vector3, tip: Vector3, reach: float) -> bool:
	_seen = 0.0
	visible = true
	global_position = hand + Vector3(0, LIFT, 0)
	var off := Vector3(tip.x - hand.x, 0, tip.z - hand.z)
	var on := off.length() < reach * ON
	var t: float = game.phase_t if game != null else 0.0
	_ring_m.albedo_color = GREEN if on else AMBER
	var thick := 1.0 if on else 0.45 + 0.15 * sin(t * 9.0)
	_ring.scale = Vector3(1, 0.25 * thick, 1)
	_ring.mesh.inner_radius = reach - 0.09 * thick * 1.6
	_dot.position = off
	_arrow.visible = not on
	if not on:
		# (the prism's point is its +Y: laid flat, pointing from the dot back to the hose hand)
		var v := -off.normalized()
		_arrow.position = off + v * 0.75
		_arrow.basis = Basis(v.cross(Vector3.UP).normalized(), v, Vector3.UP)
	return on

func _process(delta: float) -> void:
	_seen += delta
	if visible and _seen > 0.15:
		visible = false
