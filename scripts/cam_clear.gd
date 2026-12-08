extends RefCounted
class_name CamClear
## Keeps the follow camera out of the boom, its tower, the boom's head and the tower crane's mast.
## Round 5 (8 Dec): near the end of most pours the camera sat inside the boom or the mast and the
## shot was all grey. Those parts stay solid (John, 28 Nov and 6 Dec). A part merely between the
## camera and the crew is left to the see-through circle round each chibi (boom_fade.gd); only
## when the camera itself would sit in a part, or right against it, does it come in past it, or
## up over it if coming in would put it right on top of the crew.

const EVERY := 0.5       # s between re-reading the parts (the tower grows, the boom slews)
const PAD := 0.25        # m round each part's box
const NEAR := 1.5        # m: a camera this close to a part is as bad as inside it
const MIN_D := 8.0       # m: never closer to the crew than this
const LIFT := 0.12       # rad of pitch added a step when coming in isn't enough
const MAX_LIFT := 0.6

var boxes: Array = []    # AABBs, world space
var _t := 0.0
var _k := 1.0            # how far out the camera is allowed, smoothed (1 = all the way)
var _lift := 0.0         # extra pitch, smoothed
var blocked_t := 0.0     # s the camera has sat in a part, after the fit (for the log check)
var moved_t := 0.0       # s this phase the camera had to come in or go up (run_stats.gd prints the share)

func _gather(g) -> void:
	boxes.clear()
	var roots: Array = [g.get("lattice"), g.get("head"), g.get("_spire_mast")]
	var climb = g.get("climb")
	if climb != null and climb.get("crane_slew") != null and is_instance_valid(climb.crane_slew):
		roots.append(climb.crane_slew.get_parent())
	for r in roots:
		if r == null or not is_instance_valid(r) or not (r as Node3D).is_visible_in_tree():
			continue
		for mi in (r as Node).find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.is_visible_in_tree() and m.mesh != null:
				var b: AABB = m.global_transform * m.get_aabb()
				# (long thin diagonal parts make big boxes: skip any box that would swallow the deck)
				if b.size.x * b.size.z < 120.0:
					boxes.append(b.grow(PAD))
		if r is MeshInstance3D and (r as MeshInstance3D).mesh != null:
			boxes.append(((r as MeshInstance3D).global_transform * (r as MeshInstance3D).get_aabb()).grow(PAD))

## Whether a camera at `c` would sit in a part, or right against one.
func _inside(c: Vector3) -> bool:
	for bx in boxes:
		if (bx as AABB).grow(NEAR).has_point(c):
			return true
	return false

## The first box the line from `a` to `b` goes into: its share of the way (0..1), or 2.0 for none.
func _hit(a: Vector3, b: Vector3) -> float:
	var best := 2.0
	for bx in boxes:
		var box: AABB = bx
		if box.has_point(a):
			continue    # (the crew are on or in it: the boom's own operator, the rigger on the tower)
		var h = box.intersects_segment(a, b)
		if h != null:
			best = minf(best, a.distance_to(h) / maxf(0.01, a.distance_to(b)))
		elif box.has_point(b):
			best = 0.0
	return best

## Where the camera should sit, given the focus and the direction and distance main.gd wants.
## Returns [distance scale, extra pitch].
func fit(g, delta: float, focus: Vector3, yaw: float, pitch: float, dist: float) -> Vector2:
	_t -= delta
	if _t <= 0.0:
		_t = EVERY
		_gather(g)
	var want_k := 1.0
	var want_lift := 0.0
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var cam := focus + dir * dist
	if _inside(cam):
		var h := _hit(focus, cam)
		if h <= 1.0 and h * dist - NEAR >= MIN_D:
			want_k = (h * dist - NEAR) / dist    # (come in past it)
		else:
			# (it's close to the crew: go up over it instead)
			var l := LIFT
			while l <= MAX_LIFT:
				var p2 := minf(1.35, pitch + l)
				if not _inside(focus + Vector3(sin(yaw) * cos(p2), sin(p2), cos(yaw) * cos(p2)) * dist):
					break
				l += LIFT
			want_lift = minf(l, MAX_LIFT)
	_k = lerpf(_k, want_k, minf(1.0, delta * (4.0 if want_k < _k else 1.5)))
	_lift = lerpf(_lift, want_lift, minf(1.0, delta * 2.0))
	if want_k < 0.99 or want_lift > 0.0:
		moved_t += delta
	# (still in a part where the camera really is, after coming in or going up?)
	var p3 := minf(1.35, pitch + _lift)
	var d3 := Vector3(sin(yaw) * cos(p3), sin(p3), cos(yaw) * cos(p3))
	blocked_t = blocked_t + delta if _inside(focus + d3 * dist * _k) else 0.0
	return Vector2(_k, _lift)
