extends RefCounted
class_name CamClear
## Keeps the follow camera out of the boom, its tower, the boom's head, the climbing frame and the
## tower crane's mast.
## Round 5 (8 Dec): near the end of most pours the camera sat inside the boom or the mast and the
## shot was all grey. Those parts stay solid (John, 28 Nov and 6 Dec). A part merely between the
## camera and the crew is left to the see-through circle round each chibi (boom_fade.gd); only
## when the camera itself would sit in a part, or right against it, does it come in past it, or
## up over it if coming in would put it right on top of the crew.
## Round 6 (10 Dec): it still happened in 13 of 24 runs. Each part is now tested in its own frame
## (a slewed boom arm used to make a world box so big it was skipped), the climbing frame's
## platform and rails count too, and when going up isn't enough the camera comes in closer still.

const EVERY := 0.5       # s between re-reading the parts (the tower grows, the boom slews)
const PAD := 0.25        # m round each part's box
## Round 7 (11 Dec): at 1.5 m the camera still parked right against the SCP cab, the lattice and
## the frame rails, which then filled half the shot. 3 m keeps them back out of the lens.
static var NEAR := float(OS.get_environment("CAM_NEAR")) if OS.get_environment("CAM_NEAR") != "" else 3.0   # m: a camera this close to a part is as bad as inside it
const HARD_NEAR := 1.5   # m: really against a part (the last resort only comes in this far)
const MIN_D := 8.0       # m: rather not closer to the crew than this
const LAST_D := 3.5      # m: closest it will come when nothing else clears the part
const LIFT := 0.12       # rad of pitch added a step when coming in isn't enough
const MAX_LIFT := 0.6

var parts: Array = []    # [inverse transform, local AABB grown by PAD, name]
var _t := 0.0
var _k := 1.0            # how far out the camera is allowed, smoothed (1 = all the way)
var _lift := 0.0         # extra pitch, smoothed
var blocked_t := 0.0     # s the camera has sat in a part, where it really is (for the log check)
var blocked_by := ""     # the part it sat in (for the log check)
var moved_t := 0.0       # s this phase the camera had to come in or go up (run_stats.gd prints the share)

func _gather(g) -> void:
	parts.clear()
	var roots: Array = [g.get("lattice"), g.get("head"), g.get("_spire_mast")]
	var climb = g.get("climb")
	if climb != null and is_instance_valid(climb):
		if climb.get("crane_slew") != null and is_instance_valid(climb.crane_slew):
			roots.append(climb.crane_slew.get_parent())
		var pf = climb.get("platform")
		if pf != null and is_instance_valid(pf):
			roots.append(pf)
	for r in roots:
		if r == null or not is_instance_valid(r) or not (r as Node3D).is_visible_in_tree():
			continue
		var list: Array = (r as Node).find_children("*", "MeshInstance3D", true, false)
		if r is MeshInstance3D:
			list.append(r)
		for mi in list:
			var m := mi as MeshInstance3D
			if m.is_visible_in_tree() and m.mesh != null:
				# (in the part's own frame, so a long arm slewed at 45 degrees stays a thin box)
				parts.append([m.global_transform.affine_inverse(), m.get_aabb().grow(PAD), String(m.name)])

## The part a camera at `c` would sit in, or right against: its name, or "" for none.
func _inside(c: Vector3, near := -1.0) -> String:
	var n: float = NEAR if near < 0.0 else near
	for p in parts:
		var lc: Vector3 = (p[0] as Transform3D) * c
		if (p[1] as AABB).grow(n).has_point(lc):
			return p[2]
	return ""

## The first part the line from `a` to `b` goes into: its share of the way (0..1), or 2.0 for none.
func _hit(a: Vector3, b: Vector3) -> float:
	var best := 2.0
	var len := maxf(0.01, a.distance_to(b))
	for p in parts:
		var inv: Transform3D = p[0]
		var box: AABB = p[1]
		var la: Vector3 = inv * a
		var lb: Vector3 = inv * b
		if box.grow(NEAR).has_point(la):
			continue    # (the crew are on or in it: the boom's own operator, the rigger on the tower)
		var h = box.grow(NEAR).intersects_segment(la, lb)    # (where it gets too close, not where it touches)
		if h != null:
			# (local and world lengths match: the parts aren't scaled)
			best = minf(best, la.distance_to(h) / maxf(0.01, la.distance_to(lb)))
		elif box.grow(NEAR).has_point(lb):
			best = 0.0
	return best if len > 0.0 else 2.0

static func _dir(yaw: float, pitch: float) -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

## Where the camera should sit, given the focus and the direction and distance main.gd wants.
## Returns [distance scale, extra pitch].
func fit(g, delta: float, focus: Vector3, yaw: float, pitch: float, dist: float) -> Vector2:
	_t -= delta
	if _t <= 0.0:
		_t = EVERY
		_gather(g)
	var want_k := 1.0
	var want_lift := 0.0
	var cam := focus + _dir(yaw, pitch) * dist
	if _inside(cam) != "":
		var h := _hit(focus, cam)
		var d_in := h * dist - 0.3
		# (come in past it: and past any other part beside the line, a metre at a time)
		while h <= 1.0 and d_in >= MIN_D and _inside(focus + _dir(yaw, pitch) * d_in) != "":
			d_in -= 1.0
		if h <= 1.0 and d_in >= MIN_D:
			want_k = d_in / dist
		else:
			# (it's close to the crew: go up over it instead)
			var l := LIFT
			var clear := false
			while l <= MAX_LIFT + 0.001:
				var p2 := minf(1.35, pitch + l)
				if _inside(focus + _dir(yaw, p2) * dist) == "":
					clear = true
					break
				l += LIFT
			want_lift = minf(l, MAX_LIFT)
			if not clear:
				# (still in it at the top: come in, at the lifted angle, till it's clear)
				var p2 := minf(1.35, pitch + want_lift)
				var d := dist
				# (only as far in as gets it out of the part itself: the 3 m margin isn't worth diving
				# in and losing the crew. Daily clips 12 Dec, l10_poker 8:08)
				while d > LAST_D and _inside(focus + _dir(yaw, p2) * d, HARD_NEAR) != "":
					d = maxf(LAST_D, d - 1.0)
				want_k = d / maxf(0.01, dist)
	# (ease, but fast while the eased spot is itself still in a part)
	var hurry := _inside(focus + _dir(yaw, minf(1.35, pitch + _lift)) * dist * _k) != ""
	if hurry and _inside(focus + _dir(yaw, minf(1.35, pitch + want_lift)) * dist * want_k) == "":
		# (easing back out ran it through a part: go straight to the clear spot)
		_k = want_k
		_lift = want_lift
	_k = lerpf(_k, want_k, minf(1.0, delta * (8.0 if hurry else (4.0 if want_k < _k else 1.5))))
	_lift = lerpf(_lift, want_lift, minf(1.0, delta * (6.0 if hurry else 2.0)))
	if want_k < 0.99 or want_lift > 0.0:
		moved_t += delta
	# (still in a part where the camera really is? main.gd eases the camera toward its spot)
	var cam_node = g.get("camera")
	var at: Vector3 = (cam_node as Node3D).global_position if cam_node != null and is_instance_valid(cam_node) \
		else focus + _dir(yaw, minf(1.35, pitch + _lift)) * dist * _k
	blocked_by = _inside(at, HARD_NEAR)
	blocked_t = blocked_t + delta if blocked_by != "" else 0.0
	if OS.has_environment("CAMDBG") and blocked_t > 1.5 and blocked_t - delta <= 1.5:
		var plan := focus + _dir(yaw, minf(1.35, pitch + _lift)) * dist * _k
		print("[camdbg] want_k %.2f want_lift %.2f k %.2f lift %.2f dist %.1f pitch %.2f plan_in '%s' at-plan %.1f m focus %s cam %s" % [want_k, want_lift, _k, _lift, dist, pitch, _inside(plan), at.distance_to(plan), str(focus), str(at)])
	return Vector2(_k, _lift)
