## The 4x4 and camping gear for the utes, from tools/blender/ute_kit.py
## (assets/cars/ute_kit.glb), bought from the shop in a player's wallet.
## Each part is fitted to its ute: put it under the ute's body with no
## offset. "mudtyres" is one whole wheel, for swapping onto each wheel (raise
## the wheel centres by MUD_UP); "lift" has no part, the body just sits higher.
extends RefCounted

const F := preload("res://scripts/factory.gd")
const LIB := "res://assets/cars/ute_kit.glb"
## The self recovery gear (tools/blender/recovery_gear.py): stowed on a ute like the rest, and loose
## for when it's in use (gear())
const GEAR := "res://assets/cars/recovery_gear.glb"
const UTES := ["hilux", "ranger", "shark"]
## The mud tyres are this much taller than the standard ones (m)
const MUD_UP := 0.045
## The swag lies on the tub floor; on top of the drawers it sits this much higher
const DRAWER_H := 0.30
## How far the canopy's gull wing doors swing up when they're open (rad)
const WING_OPEN := 2.5

const COLORS := {
	"bar": Color("1d1f22"), "bar_plate": Color("2a2d31"), "steel": Color("9aa0a6"), "light": Color("eef3f6"),
	"lens": Color("f6f2dc"), "amber": Color("ff9a1f"), "hook": Color("d9302c"), "rope": Color("c9c2b0"),
	"tyre": Color("1e1e1e"), "rim_black": Color("2a2d31"), "badge": Color("d8dde2"), "rack": Color("26292d"),
	"shell": Color("3a3e44"), "canvas": Color("4a5560"), "canopy": Color("2b2e33"), "glass": Color("26323d"),
	"drawer": Color("2f3338"), "carpet": Color("3a3d40"), "handle": Color("b9bfc4"), "fridge": Color("4a4f55"),
	"fridge_lid": Color("23262b"), "jerry": Color("c8402e"), "jerry_d": Color("e8b830"), "swag": Color("6f6a4a"),
	"strap": Color("1d1f22"), "webbing": Color("3c4147"), "cap": Color("1f56b0"),
}
const GEAR_COLORS := {
	"board": Color("f0701c"), "board_d": Color("b94e10"), "stud": Color("b9bfc4"), "leash": Color("ffd23f"),
	"shovel": Color("26282b"), "steel": Color("9aa0a6"), "comp_blue": Color("2459b8"), "comp_black": Color("1d1f22"),
	"rubber": Color("17181a"), "gauge": Color("f1f0ea"), "brass": Color("c9a24a"), "needle": Color("d9302c"),
	"webbing": Color("ebe6d6"), "sleeve": Color("1d1b1c"), "purple": Color("6a3aa0"), "bag": Color("26365a"),
	"strap": Color("17181a"), "shackle": Color("1b1c1f"), "pin": Color("2459b8"), "block": Color("d2343a"),
	"damp": Color("ff6a1a"), "reflect": Color("c9ced2"), "label": Color("f4f4f0"),
}

static var _lib: Node
static var _gear: Node
static var _meshes := {}
static var _mats := {}

## One part for one ute ("hilux", "ranger", "shark"), painted; null if
## there's no such part.
static func part(item: String, ute: String) -> MeshInstance3D:
	if item in ["boards", "boardsrack", "compressor", "recoverykit"]:
		# (the recovery gear: one model, and where it goes on this ute)
		var g := gear("KitBag" if item == "recoverykit" else "stow_" + item)
		var at := (_gear.get_node_or_null("kit_%s_%s" % [item, ute.to_lower()]) as Node3D) if _gear != null else null
		if g == null or at == null:
			return null
		g.name = item
		g.position = at.position
		return g
	var m := mesh(item, ute)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = item
	mi.mesh = m
	return mi

## What fitting `item` puts on the ute's body, given all the `kit` that's on
## it, placed: the swag goes on the drawers if they're in, or up on the
## canopy's roof if that's on; the canopy brings its two gull wing doors
## (pivots "WingL"/"WingR" on their hinges, open: see wings()).
static func fit(item: String, ute: String, kit: Array) -> Array:
	var out: Array = []
	if item == "swag" and "canopy" in kit:
		var roof := part("swagroof", ute)
		if roof != null:
			roof.name = "swag"
			return [roof]
	if item == "boards" and "roofrack" in kit:
		# (up on the rack's side, out of the way of the gear in the tub)
		var hung := part("boardsrack", ute)
		if hung != null:
			hung.name = "boards"
			return [hung]
	if item == "boards" and "canopy" in kit:
		# (on edge along the canopy's roof, beside the swag: inside, nobody would see them)
		var top := part("boardsrack", ute)
		var can := mesh("canopy", ute)
		if top != null and can != null:
			var box := can.get_aabb()
			top.name = "boards"
			top.position = origin("canopy", ute) + Vector3(-0.66, box.end.y + 0.165, box.get_center().z)
			return [top]
	var p := part(item, ute)
	if p == null:
		return out
	if item in ["swag", "compressor"] and "drawers" in kit:
		p.position.y += DRAWER_H
	if item == "recoverykit" and "fridge" in kit:
		# (end on, between the fridge and the jerry cans)
		p.position += Vector3(-0.19, 0.0, -0.09)
		p.rotation.y = PI * 0.5
	out.append(p)
	if item == "canopy":
		var hinge := origin("canopywing", ute)
		for side in [1.0, -1.0]:
			var m := part("canopywing", ute)
			if m == null:
				break
			var pv := Node3D.new()
			pv.name = "WingL" if side > 0.0 else "WingR"
			pv.position = Vector3(hinge.x * side, hinge.y, hinge.z)
			pv.rotation.z = WING_OPEN * side
			if side < 0.0:
				m.rotation.y = PI
			pv.add_child(m)
			out.append(pv)
	return out

## Opens (1) or shuts (0) the canopy's gull wing doors, if it has them.
static func wings(body: Node3D, open: float) -> void:
	for side in [1.0, -1.0]:
		var pv := body.get_node_or_null("WingL" if side > 0.0 else "WingR") as Node3D
		if pv != null:
			pv.rotation.z = WING_OPEN * side * open

## Where a part's origin sits on the ute (its node's place in the library).
static func origin(item: String, ute: String) -> Vector3:
	mesh(item, ute)
	if _lib == null:
		return Vector3.ZERO
	var n := _lib.get_node_or_null("kit_%s_%s" % [item, ute.to_lower()]) as Node3D
	return n.position if n != null else Vector3.ZERO

static func mesh(item: String, ute: String) -> Mesh:
	var key := "kit_%s_%s" % [item, ute.to_lower()]
	if _meshes.has(key):
		return _meshes[key]
	if _lib == null:
		if not ResourceLoader.exists(LIB):
			return null
		_lib = (load(LIB) as PackedScene).instantiate()
	var mi := _lib.get_node_or_null(key) as MeshInstance3D
	if mi == null:
		_meshes[key] = null
		return null
	var m := mi.mesh
	for i in m.get_surface_count():
		var src := m.surface_get_material(i)
		m.surface_set_material(i, _mat(src.resource_name if src != null else ""))
	_meshes[key] = m
	return m

## One loose piece of the recovery gear ("Board", "Shovel", "Dampener"...: the list's in
## tools/blender/recovery_gear.py), painted; null if there's no such piece.
static func gear(name: String) -> MeshInstance3D:
	var m: Mesh = _meshes[name] if _meshes.has(name) else _gear_mesh(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = m
	return mi

static func _gear_mesh(key: String) -> Mesh:
	if _gear == null and ResourceLoader.exists(GEAR):
		_gear = (load(GEAR) as PackedScene).instantiate()
	var mi := (_gear.get_node_or_null(key) as MeshInstance3D) if _gear != null else null
	var m: Mesh = mi.mesh if mi != null else null
	if m != null:
		for i in m.get_surface_count():
			var src := m.surface_get_material(i)
			var c := src.resource_name if src != null else ""
			var mk := "gear_" + c
			if not _mats.has(mk):
				_mats[mk] = F.painted(F.color_mat(GEAR_COLORS.get(c, Color.MAGENTA), false), GEAR, 0.5)
			m.surface_set_material(i, _mats[mk])
	_meshes[key] = m
	return m

static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	if key == "body":
		var s := ShaderMaterial.new()
		s.shader = preload("res://shaders/car_paint.gdshader")
		m = F.painted(s, LIB, 0.5)
	elif key in ["light", "lens"]:
		m = F.color_mat(COLORS[key], false, Color(1.0, 0.97, 0.88) * 0.3)
	else:
		m = F.painted(F.color_mat(COLORS.get(key, Color.MAGENTA), false), LIB, 0.6)
	_mats[key] = m
	return m
