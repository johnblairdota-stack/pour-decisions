## Where the site's sounds come from, kept up each frame for sfx.gd: each machine's spot
## (the truck in the bay, the pump, the boom, the hose end, the poker and screed hands, the
## crane's trolley, the hoist cage) and "work", where the action is, for a tool's hit that
## doesn't say where it is. sfx plays them from there, so with the camera as the listener a
## machine is quieter and duller the further away it is, and left or right on screen.
##
## height_k() and street_k() let the place's beds follow the CAMERA, not the deck: down by
## the truck it's the street, up the riser the wind builds, on the deck it's the deck's own
## mix. So the equipment tour, the flights and any camera move change the sound with them.
extends RefCounted

const LineScript := preload("res://scripts/line.gd")

static func update(game) -> void:
	var sfx = game.sfx
	if sfx == null:
		return
	var line = game.line
	if line != null and is_instance_valid(line):
		var pump: Vector3 = line.to_global(LineScript.PUMP_POS) + Vector3(0, 1.2, 0)
		sfx.place("pump", pump)
		sfx.place("pump_engine", pump)
		sfx.place("line", pump)
		sfx.place("clamp_rattle", pump)
		sfx.place("hopper", line.to_global(LineScript.HOPPER) + Vector3(0, 1.0, 0))
		var truck = _truck(line)
		var at: Vector3 = truck if truck != null else line.to_global(LineScript.BAY) + Vector3(0, 1.5, 0)
		sfx.place("truck", at)
		sfx.place("truck_idle", at)
		sfx.place("truck_beeper", at)
	var tip: Vector3 = game.tip_pos
	sfx.place("hose", tip)
	sfx.place("concrete_pour", tip)
	var head = game.head
	sfx.place("boom_hydraulics", head.global_position if head != null and is_instance_valid(head) else tip)
	for role in ["poker", "screed"]:
		var p = game.crew.crew.get(role) if game.crew != null else null
		if p != null and is_instance_valid(p):
			sfx.place(role, p.global_position + Vector3(0, 0.5, 0))
	var climb = game.climb
	if climb != null and climb.get("trolley") != null and is_instance_valid(climb.trolley):
		sfx.place("crane", climb.trolley.global_position)
		sfx.place("crane_slew", climb.trolley.global_position)
	var cage = game.hoist_cage
	if cage != null and is_instance_valid(cage):
		sfx.place("hoist", cage.global_position + Vector3(0, 1.5, 0))
	sfx.place("work", game.cam_focus)

## The truck nearest the hopper that's doing something (its engine's the one you'd hear).
static func _truck(line):
	var best = null
	var best_d := INF
	var bay: Vector3 = line.to_global(LineScript.BAY)
	for t in line.trucks:
		var n = t.get("node")
		if n == null or not is_instance_valid(n):
			continue
		var d: float = (n as Node3D).global_position.distance_to(bay)
		if d < best_d:
			best_d = d
			best = (n as Node3D).global_position + Vector3(0, 1.5, 0)
	return best

## How high the camera is, 0 at the street to 1 forty metres up.
static func height_k(game) -> float:
	var cam: Camera3D = game.camera
	if cam == null or not is_instance_valid(cam):
		return clampf(float(game.work_y) / 30.0, 0.0, 1.0)
	return clampf(cam.global_position.y / 40.0, 0.0, 1.0)

## How much of the street the camera hears: all of it down at the kerb, none above 25 m.
static func street_k(game) -> float:
	var cam: Camera3D = game.camera
	if cam == null or not is_instance_valid(cam):
		return 0.0
	return 1.0 - smoothstep(4.0, 25.0, cam.global_position.y)
