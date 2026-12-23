extends RefCounted
class_name BoomFade
## The placing boom and the tower it stands on stay solid (John, 28 Nov), except right where
## they hide a person's own chibi (John, 6 Dec): there a small soft circle the size of a
## chibi is cut out of them, only on the parts between the camera and that person. Bots
## don't get one, nor does the work: the boom's never see-through round the hose or the
## concrete. The same cut-away shader as the hoist (shaders/cutaway.gdshaderinc), with its
## own copies of the materials so the hoist's bigger circles don't reach the boom.

const F := preload("res://scripts/factory.gd")
const TOON_CUT := preload("res://shaders/toon_cut.gdshader")
const OUTLINE_CUT := preload("res://shaders/outline_cut.gdshader")
const R := 1.4               # m: the circle round a chibi
const LIFT := 0.8            # m: its middle, up from their feet

var _mats := {}              # a part's own material -> its copy here
var _made := {}              # the copies themselves
var _t := 0.0
var _sent: Array = []

## Every frame from main._update_see_through.
func update(g, delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		# (every so often: the tower grows a section a level, Spire's boom is rebuilt on its days)
		_t = 0.5
		# (and the climbing frame on the tower top: it hid P1 for 18 s in a round 6 check clip)
		var climb = g.get("climb")
		var pf = climb.get("platform") if climb != null and is_instance_valid(climb) else null
		for r in [g.lattice, g.head, g.get("_spire_mast"), pf]:
			if r != null and is_instance_valid(r):
				_give(g, r)
	var ps: Array = []
	for p in g.humans():
		if ps.size() < 6 and p.visible:
			var at: Vector3 = p.global_position
			ps.append(Vector4(snappedf(at.x, 0.05), snappedf(at.y + LIFT, 0.05), snappedf(at.z, 0.05), R))
	var n := ps.size()
	while ps.size() < 6:
		ps.append(Vector4.ZERO)
	var sent := [n, ps, _made.size()]
	if sent == _sent:
		return
	_sent = sent
	for m in _made:
		(m as ShaderMaterial).set_shader_parameter("cut_n", n)
		(m as ShaderMaterial).set_shader_parameter("cut_p", ps)

func _give(g, n: Node) -> void:
	if n == g.get("_tower_ladder"):
		return      # (the tower's ladder cage has the hoist's circles: main.gd)
	if n is MeshInstance3D and (n as MeshInstance3D).material_override == null and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var s := mi.get_surface_override_material(i)
			var cut := _cut_of(g, s if s != null else mi.mesh.surface_get_material(i))
			if cut != null:
				mi.set_surface_override_material(i, cut)
	elif n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		var src: Material = gi.material_override
		if src == null:
			var mesh: Mesh = null
			if gi is MeshInstance3D:
				mesh = (gi as MeshInstance3D).mesh
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
				mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			if mesh != null and mesh.get_surface_count() > 0:
				src = mesh.surface_get_material(0)
		var cut := _cut_of(g, src)
		if cut != null:
			gi.material_override = cut
	for ch in n.get_children():
		_give(g, ch)

func _cut_of(g, src: Material) -> Material:
	if src == null or _made.has(src) or (g._cut_made as Dictionary).has(src):
		return null
	if _mats.has(src):
		return _mats[src]
	if not (src is ShaderMaterial and (src as ShaderMaterial).shader == F.TOON):
		return null
	var m := ShaderMaterial.new()
	m.shader = TOON_CUT
	for k in ["albedo", "emission_color", "rim_amount", "vc_ao", "paint_tex", "paint"]:
		var v = (src as ShaderMaterial).get_shader_parameter(k)
		if v != null:
			m.set_shader_parameter(k, v)
	var nxt: Material = src.get_meta("ink", src.next_pass)
	if nxt is ShaderMaterial and (nxt as ShaderMaterial).shader == F.OUTLINE:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE_CUT
		for k in ["color", "thickness"]:
			var v = (nxt as ShaderMaterial).get_shader_parameter(k)
			if v != null:
				o.set_shader_parameter(k, v)
		F.inked(m, o)
		_made[o] = true
	_mats[src] = m
	_made[m] = true
	return m
