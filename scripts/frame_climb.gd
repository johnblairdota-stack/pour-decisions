extends RefCounted
class_name FrameClimb
## Up the boom tower's ladder to the climbing frame, hand over hand, instead of appearing on it.
## Round 5 (8 Dec): whoever went to bolt up (the rigger, or a mate on the opposite corners) popped
## 8 m from the deck onto the frame's platform in one frame, and the ladder climb, a real step,
## was never seen. Riverlight only, where the tower has its ladder (tower_ladder.gd); elsewhere the
## old snap stays.

const WALK := 3.0     # m/s to the ladder's foot
const CLIMB := 1.4    # m/s up the rungs
const OFF := 0.45     # m out from the rails, where a climber's back is

## Moves `who` a step toward `spot` by way of the tower ladder. True once they're at the spot's
## height (the caller then walks them round the platform as before); false while climbing.
## Also false with nothing done when there's no ladder: then the caller snaps them as it used to.
static func toward(g, who, spot: Vector3, delta: float) -> bool:
	var tl = g.get("_tower_ladder")
	if tl == null or not is_instance_valid(tl):
		who.position = spot
		return true
	var at: Vector3 = who.position
	if absf(at.y - spot.y) < 0.15:
		return true
	var foot: Vector3 = tl.ladder
	var rung := Vector3(foot.x + OFF * signf(foot.x - float(tl.face_x)) if absf(foot.x - float(tl.face_x)) > 0.01 else foot.x + OFF, at.y, foot.z)
	var flat := Vector2(at.x - rung.x, at.z - rung.z)
	if flat.length() > 0.1:
		# (to the ladder's foot first, on the level they're on)
		var nxt: Vector3 = at.move_toward(rung, WALK * delta)
		who.position = Vector3(nxt.x, at.y, nxt.z)
		if who.get("_walk") != null:
			who._walk += (nxt - at).length() * 9.0
		var m: Node3D = who.model if who.get("model") != null else who
		m.rotation.y = atan2(rung.x - at.x, rung.z - at.z)
		return false
	# Hand over hand, facing the rungs
	who.position = Vector3(rung.x, move_toward(at.y, spot.y, CLIMB * delta), rung.z)
	var m2: Node3D = who.model if who.get("model") != null else who
	m2.rotation.y = atan2(foot.x - rung.x, 0.0) if absf(foot.x - rung.x) > 0.01 else 0.0
	if who.has_method("set_arms"):
		var sw := sin(who.position.y * 4.0)
		who.set_arms(-2.4 + 0.5 * sw, -2.4 - 0.5 * sw)
	return absf(who.position.y - spot.y) < 0.15
