## The pieces of a person on the crew (assets/crew/crew.glb). The file holds every build, haircut, beard
## and tattoo; a person only carries the ones they've got on. All of them hidden on everyone was about 100
## extra things a head to move about each frame, and that was most of what the new crew cost.
## Past PLAIN from the camera their big parts swap to the plainer models in the same file (far_off.gd).
extends RefCounted

const CrewLook := preload("res://scripts/crew_look.gd")
const FarOff := preload("res://scripts/far_off.gd")
const GLB := "res://assets/crew/crew.glb"
const PLAIN := 17.0      # m

static var _all: Node3D = null          # everything, never in the scene
static var _where := {}                 # part name: the name of what it hangs off ("" the person)
static var _plain := {}                 # part name: its plainer mesh

static func _load() -> void:
	if _all != null:
		return
	_all = (load(GLB) as PackedScene).instantiate()
	_all.scene_file_path = ""      # (or duplicate() would make the file again, spare parts and all)
	_list(_all, "")

static func _list(n: Node, on: String) -> void:
	for c in n.get_children():
		if String(c.name).begins_with("Low_"):
			_plain[String(n.name)] = (c as MeshInstance3D).mesh
			c.free()
			continue
		_where[String(c.name)] = on
		_list(c, String(c.name))

## A bare person: the joints, boots, hat and kit, none of the parts that go with a look.
static func bare() -> Node3D:
	_load()
	var root: Node3D = _all.duplicate()
	for c in _under(root):
		if is_instance_valid(c) and CrewLook.wants(String(c.name), {}) >= 0:
			c.get_parent().remove_child(c)
			c.free()
	return root

## Puts on the parts of look `ch` they haven't got and takes the rest off. The new ones come unpainted.
static func change(root: Node3D, ch: Dictionary) -> void:
	_load()
	var got := {}
	for c in _under(root):
		var nm := String(c.name)
		var want := CrewLook.wants(nm, ch)
		if c is MeshInstance3D and _plain.has(nm):
			FarOff.forget(c)
		if want == 0:
			c.get_parent().remove_child(c)
			c.free()
		elif want == 1:
			got[nm] = true
	for nm in _where:
		if CrewLook.wants(nm, ch) == 1 and not got.has(nm):
			var on: String = _where[nm]
			var host: Node = root if on == "" else root.find_child(on, true, false)
			var part: Node = _all.find_child(nm, true, false).duplicate()
			host.add_child(part)
			part.owner = null

## Hands their big parts to far_off.gd once they're painted. `paint`: a mesh's materials, by surface.
static func plain(root: Node3D, paint: Callable) -> void:
	for c in _under(root):
		var low: Mesh = _plain.get(String(c.name))
		if low == null or not c is MeshInstance3D:
			continue
		var mi := c as MeshInstance3D
		FarOff.forget(mi)
		var full: Array = []
		var by := {}
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i)
			full.append(m)
			by[_key(mi.mesh, i)] = m
		var light: Array = []
		for i in low.get_surface_count():
			var k := _key(low, i)
			light.append(by[k] if by.has(k) else paint.call(k))
		FarOff.levels(mi, [[low, PLAIN]], false, [full, light])

static func _key(m: Mesh, i: int) -> String:
	var src := m.surface_get_material(i)
	return src.resource_name if src != null else ""

static func _under(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_under(c))
	return out
