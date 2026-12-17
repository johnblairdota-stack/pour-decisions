extends RefCounted

## The boom against solid things, moved out of main.gd: Spire's jump form is
## solid, so the boom's arms are kept clear of it and bump when they touch,
## and the slew stops where it would hit. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const BoomBumpFx := preload("res://scripts/boom_bump_fx.gd")
const RIG_PAD := 0.45          # m the arms keep off the form (they're 0.3 m thick)

var m: Main
## The four-arm boom's dead spot. Its hoses and power cable come up through the slewing ring, so it
## turns ZBoom.SLEW each way from the middle of its swing (facing the pour) and there a stop holds
## it: to get past, it has to come back round the other way. `slew` is where it's turned to, from
## the middle. A player's boom just stops (and they're told); a bot's unwinds itself.
var slew := 0.0
var _slew_say_t := 0.0


func _init(main: Main) -> void:
	m = main


## Where the form is along `dir` from the head (m, on plan): [near, far] edges of the run of it the ray
## crosses, near 0 when the head stands inside it (a mast in the core), or [] when the ray misses it.
func rig_span(hd: Vector3, dir: Vector2) -> Array:
	var hp := Vector2(hd.x, hd.z)
	var ring: PackedVector2Array = SpireSite.poly("rig")
	var near := INF
	var far := -1.0
	for da in [-0.07, 0.0, 0.07]:
		var dd: Vector2 = dir.rotated(da)
		for i in ring.size():
			var hit = Geometry2D.segment_intersects_segment(hp, hp + dd * 60.0, ring[i], ring[(i + 1) % ring.size()])
			if hit != null:
				far = maxf(far, hp.distance_to(hit))
				near = minf(near, hp.distance_to(hit))
	if far < 0.0:
		return []
	if Geometry2D.is_point_in_polygon(hp, ring):
		near = 0.0
	return [near, far]


## How far out from the head (m, on plan) the form's far edge is, looking along `dir`.
func rig_edge(hd: Vector3, dir: Vector2) -> float:
	var sp := rig_span(hd, dir)
	return (float(sp[1]) if not sp.is_empty() else 0.0) + RIG_PAD


## With the tip `d` m out from the head, do both arms clear the form (it runs from `r0` to `r` m out)?
func rig_arms_clear(hd: Vector3, la: float, lb: float, d: float, r: float, r0 := 0.6) -> bool:
	if d < r:
		return false
	var hy := hd.y + Main.SHOULDER
	var rig: Node3D = m._spire_core["rig"]
	var top := rig.global_position.y + rig.scale.y + RIG_PAD - hy     # (the form's top, from the shoulder)
	var ty := m.deck_top() + 1.3 + Main.HOSE - hy
	if m.zboom != null:
		# (Spire's booms, ours and the other crew's, are the four-arm one: its own shape decides)
		return m.zboom.clears(d, ty, r0, r, top)
	var dist := clampf(sqrt(d * d + ty * ty), 1.0, la + lb - 0.05)
	var phi := atan2(ty, d)
	var a := acos(clampf((la * la + dist * dist - lb * lb) / (2.0 * la * dist), -1.0, 1.0))
	var el := Vector2(cos(phi + a), sin(phi + a)) * la
	var tp := Vector2(d, ty)
	for i in 13:
		var f := i / 12.0
		var q1 := el * f
		var q2 := el.lerp(tp, f)
		if (q1.x > r0 and q1.x < r and q1.y < top) or (q2.x > r0 and q2.x < r and q2.y < top):
			return false
	return true


## The nearest the tip may come to the head along `dir` (m, on plan), past the form.
func rig_dmin(hd: Vector3, la: float, lb: float, dir: Vector2) -> float:
	var sp := rig_span(hd, dir)
	var r := (float(sp[1]) if not sp.is_empty() else 0.0) + RIG_PAD
	var r0 := maxf(0.6, float(sp[0]) - RIG_PAD) if not sp.is_empty() else 0.6
	if sp.is_empty() or rig_arms_clear(hd, la, lb, r, r, r0):
		return r
	var lo := r
	var hi := la + lb - 0.5
	for i in 12:
		var mid := (lo + hi) * 0.5
		if rig_arms_clear(hd, la, lb, mid, r, r0):
			hi = mid
		else:
			lo = mid
	return hi


## `at` (world), kept off the form: pushed out from the head until the boom clears it, or (a head
## standing outside the form, like Spire's column in its own opening) held short of the form's near
## edge when that's the nearer way out. [point, was it moved?]
func rig_clear(at: Vector3, hd: Vector3, la: float, lb: float) -> Array:
	if m._spire_core.is_empty():
		return [at, false]
	var hp := Vector2(hd.x, hd.z)
	var to := Vector2(at.x, at.z) - hp
	if to.length() < 0.01:
		to = Vector2(0, 1)
	var dir := to.normalized()
	var ring: PackedVector2Array = SpireSite.poly("rig")
	if not Geometry2D.is_point_in_polygon(hp, ring):
		# A head standing outside the form (Spire's column in its own opening): a tip over the form is
		# moved off it the shortest way, then (if it's past the form from the head) out far enough for
		# the arms to clear its top.
		var moved := false
		var q := Vector2(at.x, at.z)
		var grown: Array = Geometry2D.offset_polygon(ring, RIG_PAD, Geometry2D.JOIN_MITER)
		if not grown.is_empty() and Geometry2D.is_point_in_polygon(q, grown[0]):
			var gr: PackedVector2Array = grown[0]
			var best := q
			var bd := INF
			for i in gr.size():
				var c := Geometry2D.get_closest_point_to_segment(q, gr[i], gr[(i + 1) % gr.size()])
				if c.distance_to(q) < bd:
					bd = c.distance_to(q)
					best = c
			q = best + (best - SpireSite.centroid(ring)).normalized() * 0.05
			moved = true
		var to2 := q - hp
		var crosses := false
		if not grown.is_empty():
			var gr2: PackedVector2Array = grown[0]
			for i in gr2.size():
				if Geometry2D.segment_intersects_segment(hp, q, gr2[i], gr2[(i + 1) % gr2.size()]) != null:
					crosses = true
					break
		if crosses:
			var need2 := rig_dmin(hd, la, lb, to2.normalized())
			if to2.length() < need2:
				q = hp + to2.normalized() * need2
				moved = true
		return [Vector3(q.x, at.y, q.y), moved]
	var need := rig_dmin(hd, la, lb, dir)
	if to.length() >= need:
		return [at, false]
	var out := hp + dir * need
	return [Vector3(out.x, at.y, out.y), true]


## The boom comes up against the form and bumps off it.
func rig_bump(delta: float) -> void:
	m._rig_hit_t = maxf(0.0, m._rig_hit_t - delta)
	var was := m.tip_target
	var res := rig_clear(m.tip_target, m.head.global_position, m.l1, m.l2)
	m.tip_target = res[0]
	if res[1] and m.phase == "pour" and was.distance_to(m.tip_target) > 0.04 and m._rig_hit_t <= 0.0:
		# (a knock, and it springs back a touch)
		m._rig_hit_t = 0.7
		var hp := m.head.global_position
		var away := Vector3(m.tip_target.x - hp.x, 0, m.tip_target.z - hp.z).normalized()
		m.tip_target += away * 0.35
		m.tip_kick = away * 0.5
		var op = m._boom_operator()
		BoomBumpFx.hit(m, Vector3(was.x, maxf(was.y, m.work_y + 1.5), was.z), away, op)
		if op != null and not op.bot_hands():
			op.say("jump form!")
	m.tip_pos = rig_clear(m.tip_pos, m.head.global_position, m.l1, m.l2)[0]


func slew_stop(hp: Vector3, h: Vector2) -> Vector2:
	var dt := m.get_process_delta_time()
	_slew_say_t = maxf(0.0, _slew_say_t - dt)
	var want := atan2(-h.y, h.x)
	if is_nan(m._slew_mid):
		m._slew_mid = atan2(-(m.SC.z - hp.z), m.SC.x - hp.x)
		slew = wrapf(want - m._slew_mid, -PI, PI)
	var step := wrapf(want - (m._slew_mid + slew), -PI, PI)
	var op = m._boom_operator()
	var human: bool = op != null and not op.bot_hands()
	if m._slew_unwind != 0.0:
		# (round the long way, until where it's wanted is nearer that way than back at the stop)
		if human or step * m._slew_unwind <= 0.0 or absf(slew) < 0.3:
			m._slew_unwind = 0.0
		else:
			slew -= m._slew_unwind * 0.5 * dt
			return _slew_put(hp, h)
	var to := slew + step
	var stop: float = m.zboom.slew_max   # (each make's own: the Schwing's 550 degrees, the Putzmeister's 540)
	if absf(to) <= stop:
		slew = to
		if human and absf(slew) > stop - 0.6 and _slew_say_t <= 0.0:
			_slew_say_t = 2.5
			op.say("slew stop in %d°" % int(rad_to_deg(stop - absf(slew))))
		return h
	slew = clampf(to, -stop, stop)
	if human:
		if _slew_say_t <= 1.5:
			_slew_say_t = 3.0
			m.sfx.hit("clank")
			op.say("SLEW STOP! back round the other way")
	else:
		m._slew_unwind = signf(slew)
	return _slew_put(hp, h)


## Holds the hose on the bearing the boom's actually slewed to.
func _slew_put(hp: Vector3, h: Vector2) -> Vector2:
	var yaw := m._slew_mid + slew
	m.yaw_node.rotation.y = yaw
	var out := Vector2(cos(yaw), -sin(yaw))
	var at := out * h.length()
	m.tip_pos = Vector3(hp.x + at.x, m.tip_pos.y, hp.z + at.y)
	m.tip_kick = Vector3.ZERO
	if m._slew_unwind == 0.0:
		var tt := Vector2(m.tip_target.x - hp.x, m.tip_target.z - hp.z)
		var along := out * maxf(tt.dot(out), 2.0)
		m.tip_target = Vector3(hp.x + along.x, m.tip_target.y, hp.z + along.y)
	return at
