## Lighter models for far off, on the SAME node: what's far from every camera has its mesh swapped for a
## simpler one a few times a second. Nothing is added to the scene, because the game waits on the number of
## things in it, not on their triangles (measured on John's PC, 24 Dec 2026: a second copy of everything
## for far off drew 40 % fewer triangles and ran slower).
## The light models are the `<Name>Mid`, `<Name>Low` and `Low_<n>` in the model files (tools/blender/kit.py
## lower(), tools/blender/trees.py).
extends Node

const EVERY := 0.3        # s between looks at how far off things are
const SLACK := 1.06       # further off than this times the distance to go lighter, so it doesn't flicker

static var _all: Array = []        # [node, middle (null: it moves), [distances], [meshes], [[materials]], level]
static var _me: Node = null

var _at := 0
var _t := 0.0

## Swaps `n`'s mesh (or its multimesh's) by distance. `lighter` is [[mesh, from (m)], ...] in order; ones
## with no mesh are left out. `mats` (only for a lone model): each level's surface materials, [] for the
## mesh's own. `still`: it never moves, so its middle's only worked out once.
static func levels(n: GeometryInstance3D, lighter: Array, still := true, mats: Array = []) -> void:
	var full: Mesh = (n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D else (n as MeshInstance3D).mesh
	var e := {"n": n, "from": [0.0], "mesh": [full], "mats": mats, "at": 0, "still": still, "c": Vector3.INF, "half": n.get_aabb().size.length() * 0.5}
	for lv in lighter:
		if lv[0] != null:
			(e["from"] as Array).append(float(lv[1]))
			(e["mesh"] as Array).append(lv[0])
	if (e["mesh"] as Array).size() > 1:
		_all.append(e)
		if _me == null or not is_instance_valid(_me):
			_me = (load("res://scripts/far_off.gd") as GDScript).new()
			_me.name = "FarOff"
			_me.process_mode = Node.PROCESS_MODE_ALWAYS
			(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_me)

## Back to its full model and off the list (it's about to be dressed again).
static func forget(n: GeometryInstance3D) -> void:
	for i in range(_all.size() - 1, -1, -1):
		if is_same(_all[i]["n"], n):
			_show(_all[i], 0)
			_all.remove_at(i)

func _process(delta: float) -> void:
	if _all.is_empty():
		return
	# (a slice of the list each frame, the whole of it every EVERY seconds)
	_t += delta
	var n := mini(ceili(_all.size() * delta / EVERY), _all.size())
	var eyes := _eyes()
	if eyes.is_empty():
		return
	for k in n:
		if _all.is_empty():
			return
		_at = _at % _all.size()
		var e: Dictionary = _all[_at]
		if not is_instance_valid(e["n"]):
			_all[_at] = _all[-1]
			_all.pop_back()
			continue
		_at += 1
		_look(e, eyes)

## Where every camera that's drawing is.
func _eyes() -> PackedVector3Array:
	var out := PackedVector3Array()
	var main := get_viewport().get_camera_3d()
	if main != null:
		out.append(main.global_position)
	for v in get_tree().get_nodes_in_group("views"):
		var view := v as SubViewport
		var box := view.get_parent() as CanvasItem
		if box != null and not box.is_visible_in_tree():
			continue
		var cam := view.get_camera_3d()
		if cam != null:
			out.append(cam.global_position)
	return out

static func _look(e: Dictionary, eyes: PackedVector3Array) -> void:
	var n: GeometryInstance3D = e["n"]
	if not n.is_inside_tree():
		return
	var c: Vector3 = e["c"]
	if c == Vector3.INF:
		c = n.global_transform * n.get_aabb().get_center() if e["still"] else n.global_position
		if e["still"]:
			e["c"] = c
	var d := INF
	for eye in eyes:
		d = minf(d, eye.distance_to(c))
	# (a wide batch: from its nearest edge, near enough)
	if e["still"]:
		d = maxf(0.0, d - float(e["half"]) * 0.6)
	var at: int = e["at"]
	var from: Array = e["from"]
	var want := 0
	for i in range(1, from.size()):
		if d > float(from[i]) * (SLACK if i > at else 1.0):
			want = i
	if want != at:
		_show(e, want)

static func _show(e: Dictionary, i: int) -> void:
	e["at"] = i
	var n: GeometryInstance3D = e["n"]
	if not is_instance_valid(n):
		return
	if n is MultiMeshInstance3D:
		(n as MultiMeshInstance3D).multimesh.mesh = e["mesh"][i]
		return
	var mi := n as MeshInstance3D
	mi.mesh = e["mesh"][i]
	if i < (e["mats"] as Array).size():
		var list: Array = e["mats"][i]
		for s in list.size():
			mi.set_surface_override_material(s, list[s])
