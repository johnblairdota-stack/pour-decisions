extends RefCounted

## The end hose, moved out of main.gd: who's holding it and where it points,
## where it's anchored, its whip when it gets away, and the drawing of it.
## `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const F := preload("res://scripts/factory.gd")
const WHIP_FROM := 5.2        # m/s of the boom tip where the hose starts to whip
const WHIP_FULL := 3.0        # m/s more to a full whip
const HOSE_BARK_GAP := 4.0      # s between shouts
const HOSE_BARK_RUN := 1.5      # s on (or off) before a change is worth a shout

var m: Main
var _whip_prev := Vector3.ZERO
var _hose_segs: Array = []      # the end hose drawn to the hose hand's hands
var _hose_bark_t := 0.0         # time since the last shout
var _hose_state_t := 0.0        # time the call's been in its current state


func _init(main: Main) -> void:
	m = main


func on_whip() -> void:
	# Air in the line lets go at the hose: the end hose thrashes and sprays
	m.tip_kick = Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	m.shake = maxf(m.shake, 0.6)
	m.sfx.hit("whip")
	m.hud.toast("HOSE WHIP! Air in the line. Keep the hopper topped up.", 2.2)
	for i in 6:
		m.pour.deposit(Vector3(randf_range(-m.BW * 0.5, m.BW * 0.5), 0, randf_range(-m.BD * 0.5, m.BD * 0.5)), 0.12)


## The end hose whipping about when the boom's flung round too fast: lumps of
## concrete fly off it across the slab, and whoever's on the end gets swung
## off their feet (they hang on).
func update_whip(delta: float) -> void:
	var v := m.tip_pos - _whip_prev
	v.y = 0.0
	_whip_prev = m.tip_pos
	var spd := v.length() / maxf(delta, 0.0001)
	# (only a person flings it round like that: the bots keep it steady)
	var person := false
	for q in m.players:
		if q.busy == "boom" and not q.bot_hands():
			person = true
	var want := clampf((spd - WHIP_FROM) / WHIP_FULL, 0.0, 1.0) if m.phase == "pour" and person else 0.0
	m._whip = move_toward(m._whip, want, delta * (3.0 if want > m._whip else 1.2))
	var h = m.hose_holder
	if h != null and is_instance_valid(h) and h.busy == "hose" and m._whip > 0.02:
		# A pendulum off the end of the hose, legs and arms going everywhere
		var sw := sin(m.phase_t * 5.5)
		h.model.position.y = 1.3 * m._whip * absf(sw)
		h.model.rotation.z = 0.8 * m._whip * sw
		var fl := sin(m.phase_t * 17.0) * m._whip
		h.pose_arms(Vector3(-2.6 + 0.8 * fl, 0, -0.6 - 0.5 * fl), Vector3(-2.6 - 0.8 * fl, 0, 0.6 - 0.5 * fl))
		h.model.get_node("LegL").rotation.x = 1.1 * fl
		h.model.get_node("LegR").rotation.x = -1.1 * fl
		if m._whip > 0.6 and fmod(m.phase_t, 1.6) < delta:
			h.bark(["Whoa!", "Easy!", "Aaagh!"][randi() % 3], 0.8)
	elif h != null and is_instance_valid(h):
		h.model.position.y = move_toward(h.model.position.y, 0.0, delta * 4.0)
		h.model.rotation.z = move_toward(h.model.rotation.z, 0.0, delta * 4.0)


## Where the concrete comes out: the hose hand's hands on the end hose, or the
## hose hanging off the boom tip when nobody's on it.
func discharge() -> Vector3:
	if m.hose_holder != null and is_instance_valid(m.hose_holder) and m.hose_holder.busy == "hose":
		# The nozzle, just past the front hand, tipped down at the slab
		var f := Vector3(sin(m.hose_holder.model.rotation.y), 0, cos(m.hose_holder.model.rotation.y))
		return _hose_grip(m.hose_holder)[1] + f * 0.3 + Vector3(0, -0.12, 0)
	return m.hose_end.global_position


## Where the hose hand's hands are on the hose: [back hand, front hand].
func _hose_grip(h) -> Array:
	var back: Vector3 = h.hand_r.global_position
	var front: Vector3 = h.hand_l.global_position
	return [back, front]


## The point on the deck right under the boom tip (where the end hose hangs).
func hose_anchor() -> Vector3:
	var h := m.hose_end.global_position
	return Vector3(h.x, m.work_y, h.z)


func take_hose(p) -> void:
	m.hose_holder = p
	p.busy = "hose"
	p.bounce()
	m.sfx.hit("tink")
	(m.tip.get_node("Hose") as Node3D).visible = false


func drop_hose() -> void:
	if m.hose_holder != null and is_instance_valid(m.hose_holder):
		m.hose_holder.model.position.y = 0.0
		m.hose_holder.model.rotation.z = 0.0
	if m.hose_holder != null and is_instance_valid(m.hose_holder) and m.hose_holder.busy == "hose":
		m.hose_holder.busy = ""
	m.hose_holder = null
	m.hose_call = false
	if m.tip and m.tip.get_node_or_null("Hose"):
		(m.tip.get_node("Hose") as Node3D).visible = true
	for s in _hose_segs:
		(s as Node3D).visible = false


## The hose hand on the end hose: walk it where it's wanted (slowly, on a
## leash from the boom tip), hold A to call the pump on, B to let go.
func hose_work(p, delta: float) -> void:
	if m.phase != "pour" or p.leave_pressed():
		drop_hose()
		return
	# The end hose only reaches so far from under the boom tip: past that,
	# the boom drags you along
	var a := hose_anchor()
	var off := Vector2(p.position.x - a.x, p.position.z - a.z)
	if off.length() > Main.HOSE_REACH:
		off = off.normalized() * Main.HOSE_REACH
		p.position.x = a.x + off.x
		p.position.z = a.z + off.y
	# Both hands on the hose, in front at the middle: the back hand low, the
	# front one reaching out along it (the hose is drawn through them)
	var sway := 0.04 * sin(m.phase_t * 3.0)
	# (each stroke of the pump shoves the hose back into their hands: the arms give with the push)
	if m.pumping and m.line != null:
		sway += 0.14 * absf(sin(float(m.line.get("_knock_phase")) * PI / 0.8))
	p.pose_arms(Vector3(-1.25 + sway, 0, 0.36), Vector3(-0.75 - sway, 0, -0.36))
	# Braced against it, one foot forward, knees soft: back on the heels while it pumps, rocked back a
	# little more on each stroke (the animator critic: "holds a pumping hose standing straight")
	if m.pumping:
		p.lean(-0.13 - 0.7 * (sway - 0.04 * sin(m.phase_t * 3.0)), 1.0)
		p.crouch(0.07)
	else:
		p.lean(-0.04, 0.6)
	if m.ops.radio(p):
		m.hose_call = false
		return
	if m.ops.role() == "hose":
		m.hose_call = false
		return
	if not m.ops.primed or m.ops.busy():
		m.hose_call = false
		p.say("")
		return
	var was := m.hose_call
	m.hose_call = p.action_held()
	# A clamp weeping or a pipe blocked: the button itself tells you to stop
	if m.line.swap_due() or m.line.blocked or m.line.line_down():
		# (they said "Mine!" on the repair: off the hose and up to it)
		if not m.hose_call and m.trade_swap != null and m.trade_swap.claimed_by("repair") == p:
			p.cue("leave", "Mine! leave the hose, go fix the line", -1.0, true)
		else:
			p.cue("action", "STOP: let go!" if m.hose_call else "line trouble: hold off", -1.0, m.hose_call, Vector2(-1, -1), m.hose_call)
	else:
		p.cue("action", "hold: pump on" if not m.hose_call else "pumping · let go: off", 1.0 if m.hose_call else -1.0, m._hose_quiet_t > Main.HOSE_QUIET * 0.5)
		# Gold: you're on the spot where the concrete's wanted
		p.gold(not p.bot and m.pour.good_pour_spot(m._pour_local(discharge())))
	_hose_bark_t += delta
	if m.hose_call != was:
		var held := _hose_state_t
		_hose_state_t = 0.0
		if held >= HOSE_BARK_RUN and _hose_bark_t >= HOSE_BARK_GAP:
			_hose_bark_t = 0.0
			p.bark("Pump it!" if m.hose_call else "Stop!", 0.9 if m.hose_call else 0.7)
	else:
		_hose_state_t += delta


const END_HOSE_LEN := 4.0   # m of rubber end hose off the boom tip
var _tip_was := Vector3.ZERO
var _belly := Vector3.ZERO

func _dt() -> float:
	return m.get_process_delta_time()

## The end hose drawn as a sagging run from the boom tip to the hose hand's hands.
func draw_hose() -> void:
	if m.hose_holder == null:
		return
	if _hose_segs.is_empty():
		for i in 10:
			var seg := F.cylinder(m.line.PIPE_R, 1.0, F.mat("hose"), Vector3.ZERO, 8)
			m.add_child(seg)
			_hose_segs.append(seg)
	# (the stiff length hanging off the tip is the same hose with nobody on it: never both at once,
	# even when the boom's been rebuilt or put back on its column since the hose was picked up)
	var hang: Node3D = m.tip.get_node_or_null("Hose")
	if hang != null and hang.visible:
		hang.visible = false
	var a: Vector3 = m.tip.global_position
	# (the run ends in the back hand; the last two pieces go through the
	# front hand and out to the nozzle)
	var grip := _hose_grip(m.hose_holder)
	var b: Vector3 = grip[0]
	# (a rubber end hose a few metres long: close in, it hangs in a deep belly from the tip; stretched
	# out it comes up straighter. Never the stiff pole the animator critic saw.)
	var span := a.distance_to(b)
	var lay := maxf(END_HOSE_LEN, span * 1.06)
	var mid := (a + b) * 0.5 + Vector3(0, -clampf(sqrt(maxf(lay * lay - span * span, 0.0)) * 0.6, 0.5, 2.2), 0)
	# (and it lags the boom tip as the tip moves: the belly swings behind)
	var tv := (a - _tip_was) / maxf(_dt(), 0.001)
	_tip_was = a
	_belly = _belly.lerp(Vector3(-tv.x, 0, -tv.z).limit_length(4.0) * 0.18, minf(1.0, _dt() * 3.0))
	mid += _belly + Vector3(sin(m.phase_t * 1.3), 0, cos(m.phase_t * 1.1)) * 0.06
	# (whipping: the belly of the hose thrashes about)
	mid += Vector3(sin(m.phase_t * 9.0), 0.4 * cos(m.phase_t * 7.0), cos(m.phase_t * 8.0)) * 1.3 * m._whip
	var prev := a
	var run := _hose_segs.size() - 2
	for i in _hose_segs.size():
		var q: Vector3
		if i < run:
			var u := float(i + 1) / run
			q = a.lerp(mid, u).lerp(mid.lerp(b, u), u)
		else:
			q = grip[1] if i == run else discharge()
		var seg: MeshInstance3D = _hose_segs[i]
		seg.visible = true
		var d := q - prev
		var ln := d.length()
		if ln > 0.01:
			var dir := d / ln
			var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
			seg.transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5), (prev + q) * 0.5)
			seg.scale = Vector3(1, ln + 0.05, 1)
		prev = q
