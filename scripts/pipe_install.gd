## Spire's climb day: each pipe that goes in under the column as it climbs (mast_climb.gd owns the day).
## John (30 Nov 2026): the dogman stands on the slab where the work is, off the ladder, and radios the
## crane to within 20 mm; the pipes are already lying on that level; they're red like the rest of the line;
## the mast line's clamps are 2-bolt clamps; each pipe is bracketed during the climb; and each one is a
## real job, made simple by the crane's height. Every pipe goes in at the SAME place: the column's line
## hangs from its foot, and the crane lifts it exactly one pipe (and a touch) clear of the old riser's
## top on the work slab, so the rigger stands the next pipe there under it:
##   1. LIFT     the dogman radios the column up and stops it a pipe length and ~40 mm over the old riser
##   2. TAKE     the rigger picks the next pipe up off the slab
##   3. STAND    ...and stands it up in the opening, on the riser's top flange under the hanging line
##   4. LOWER    the dogman calls the column down onto it, slow: let go of the call in the last few mm and
##               the driver eases it on; ride it down and it lands hard, kicks the pipe out of line, and
##               comes back up for another go
##   5. CLAMP    seal ring + 2-bolt clamp on the joint to the hanging line (TWIST)
##   6. BRACKET  the pipe bracketed to the column (TWIST)
##   7. LADDER   every other lift, a ladder length pinned on (STRIKE)
##   (last pipe) its bottom clamped to the riser below, and the line's whole again
## Research and design: Claude Doc https://claude.ai/artifact/EG3dyRArXXd27Ckb34Aoe4 (seal ring in every
## clamp, halves drawn fully closed: WorkSafe Qld 2024 clamp failures alert).
## PAY RULE: each part pays once when it's done (mast_climb's job pay); the dogman's soft landing pays
## once per pipe. Nothing pays for presses, waiting or a re-lift.
extends Node3D

const CabHands := preload("res://scripts/cab_hands.gd")
const F := preload("res://scripts/factory.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const LineScript := preload("res://scripts/line.gd")

const CLEAR := 0.04         # m over one pipe length the dogman stops the column (so the pipe stands in)
const EASE := 0.02          # m: let go of "down slow" inside this and the driver sets it on soft
const LOWER_V := 0.05       # m/s the column comes down on a held "down slow"
const KICK := 0.03          # m the column's lifted back off a hard landing
const PIPE_R := 0.16        # m: the line's pipe, as line.gd draws it
const RED := Color("c4281c")

var mc                      # mast_climb.gd
var stage := ""             # "", "take", "swing", "lower", "clamp_hi", "bracket", "ladder", "clamp_lo"
var pipes: Array = []       # per pipe: {node, state: "slab"/"held"/"in"}
var _swing := 0.0           # 0..1 of standing it up
var _carry := 0.0           # 0..1 of carrying it off the slab to the opening's edge
var seal_k := 0.0           # 0..1 of the seal ring going onto its top end
var _fitted: Array = []     # the clamp and bracket left on each pipe that's in: [clamp, bracket] meshes
var _hard := false          # this pipe's been landed hard
var _kick_t := 0.0          # s since it was
var _said := ""
var _bot_err := 0.0
var _clamp: Dictionary      # the joint being done up: {seal, a, b}
var _bracket: MeshInstance3D
var _spanner: Node3D        # the rigger's podger spanner on the bolt being done up (critics: empty hands)
# The rigger watching the column clear the slab edge while it goes up (a spotter's job: it can foul the
# edge, and the rigger radios all stop. Blind critics, round 3: the rigger stood idle half the lift)
const SNAG_WIN := 2.0       # s the rigger has to call it before it bangs the edge
var snag_in := -1.0         # s till the column fouls the edge this lift (-1: it won't)
var snag_t := -1.0          # s it's been fouling (-1: it isn't)
var hold_t := 0.0           # s the hoist's held for an all stop (called, or after it banged)
var hands_clear := false    # the rigger's radioed "hands clear" before the column comes down on the pipe
var _clear_wait := 0.0      # s the dogman's waited on it
var bot_react := 1.0        # s a bot rigger takes to see it and call (sometimes too slow)

func setup(m) -> void:
	mc = m
	_clamp = {}
	_clamp["seal"] = F.cylinder(PIPE_R + 0.035, 0.05, F.color_mat(Color("1b1b1b")), Vector3.ZERO, 12)
	_clamp["a"] = F.box(Vector3(0.1, 0.13, PIPE_R * 2.0 + 0.1), F.mat("steel"), Vector3.ZERO)
	_clamp["b"] = F.box(Vector3(0.1, 0.13, PIPE_R * 2.0 + 0.1), F.mat("steel"), Vector3.ZERO)
	_bracket = F.box(Vector3(0.6, 0.08, 0.1), F.mat("steel"), Vector3.ZERO)
	_spanner = Node3D.new()
	var shaft := F.box(Vector3(0.03, 0.03, 0.32), F.mat("steel"), Vector3(0, 0, 0.16))
	var head := F.box(Vector3(0.07, 0.04, 0.06), F.color_mat(Color("2a2a2a")), Vector3.ZERO)
	_spanner.add_child(shaft)
	_spanner.add_child(head)
	for n in [_clamp["seal"], _clamp["a"], _clamp["b"], _bracket, _spanner]:
		(n as Node3D).visible = false
		add_child(n)

## The day's started: the five pipes are lying on the work slab beside the opening (John: "the pipes were
## on the level we needed to add them").
func start_day() -> void:
	end_day()
	for i in mc.PIPES:
		var n := _make_pipe(each())
		pipes.append({"node": n, "state": "slab"})
		n.position = _rack(i)
		n.rotation = Vector3(0, 0, PI * 0.5)

func end_day() -> void:
	for p in pipes:
		if is_instance_valid(p["node"]):
			p["node"].queue_free()
	pipes = []
	stage = ""
	snag_in = -1.0
	snag_t = -1.0
	hold_t = 0.0
	_hide_kit()
	for p in mc.game.crew.crew.values():
		step_on(p)   # (nobody's left stood off the ladder once the day's done)

func _hide_kit() -> void:
	for n in [_clamp["seal"], _clamp["a"], _clamp["b"], _bracket, _spanner]:
		(n as Node3D).visible = false

func each() -> float:
	return mc.rise / float(mc.PIPES)

## The red pipe: the line's size and colour, a steel collar on each end.
func _make_pipe(len: float) -> Node3D:
	var n := Node3D.new()
	n.add_child(F.cylinder(PIPE_R, len - 0.1, F.color_mat(RED), Vector3(0, 0, 0), 10))
	for s in [-1.0, 1.0]:
		n.add_child(F.cylinder(PIPE_R + 0.03, 0.08, F.mat("steel"), Vector3(0, s * (len * 0.5 - 0.04), 0), 10))
	add_child(n)
	return n

# ------------------------------------------------------------------ where things are

## The work slab: where the old riser ends and every pipe goes in (the floor the column's feet were on).
func slab_y() -> float:
	return minf(mc.foot0, mc.game.work_y)

## The bottom of the line hanging under the column, now.
func hang_y() -> float:
	return mc.foot0 + mc.lifted - each() * mc.lift_i

## The dogman's spot on the slab: just off the opening's edge, looking in at the joint.
func dog_spot() -> Vector3:
	var m := SpireSite.mast_xz()
	# (at the opening's front corner, off to the side of the line: stood in front of it he hid the
	# line from the camera and looked like he was on the ladder. Critics, 3 Dec)
	return Vector3(m.x - 0.9, slab_y(), m.y + 0.65 + 0.7)

## The rigger's: at the opening's edge by the line, where the pipe stands in.
func rig_spot() -> Vector3:
	if stage in ["clamp_hi", "clamp_lo", "bracket", "ladder"]:
		# (up at the joint for the bolts, bracket and pins: he clamped thin air from a metre off.
		# Critics, round 3)
		var rj := LineScript.riser_at(slab_y())
		return Vector3(rj.x + 0.5, slab_y(), rj.z + 0.3)
	return _rig_base()

func _rig_base() -> Vector3:
	var r := LineScript.riser_at(slab_y())
	var m := SpireSite.mast_xz()
	# (on the far side of the line from the climb-day camera: on the near side his hard hat hid the
	# joint. Round 2, 3 Dec)
	return Vector3(m.x + 1.45 + 1.0, slab_y(), r.z + 0.3)

## Where pipe `i` lies on the slab, waiting (in a row beside the rigger's spot).
func _rack(i: int) -> Vector3:
	var s := _rig_base()
	return Vector3(s.x + 0.8 + 0.36 * float(i), slab_y() + PIPE_R + 0.02, s.z + 0.3)

# ------------------------------------------------------------------ off the ladder onto the slab

## `p` steps off the ladder onto the work slab at `spot` (and back on when they climb).
## True while they're stood there (or stepping off): their ladder moves are off.
func on_slab(p, spot: Vector3, delta: float) -> bool:
	if p.get_meta("on_slab", false):
		var v: Vector2 = p.move_input()
		if absf(v.y) > 0.5 or absf(p.position.y - spot.y) > 0.3:
			step_on(p)
			return false
		p.set_meta("slab_spot", spot)
		p.position = p.position.move_toward(spot, 2.5 * delta)
		var m := SpireSite.mast_xz()
		p.face(LineScript.riser_at(p.position.y) if p.role != "line" else Vector3(m.x, p.position.y, m.y))
		return true
	if p.zone != "ladder" or absf(p.position.y - spot.y) > 1.2 or absf(p.move_input().y) > 0.3:
		return false
	# (near the slab and not climbing: onto it, then off the ladder)
	p.position.y = move_toward(p.position.y, spot.y, 2.0 * delta)
	if absf(p.position.y - spot.y) < 0.05:
		p.set_meta("on_slab", true)
		p.set_meta("slab_spot", spot)
		p.position.y = spot.y
	return true

func step_on(p) -> void:
	if p.get_meta("on_slab", false):
		p.set_meta("on_slab", false)
		var at := LineScript.climb_at(p.position.y)
		p.position = Vector3(at.x, p.position.y, at.z)

## Somebody on the slab with nothing to do this moment: they stay put (true) till they climb.
func idle_on_slab(p, delta: float) -> bool:
	if not p.get_meta("on_slab", false):
		return false
	return on_slab(p, p.get_meta("slab_spot", rig_spot()), delta)

# ------------------------------------------------------------------ the job

## The column's going up: the rigger can get the next pipe up off the slab now (prep, not waiting).
func prep() -> void:
	snag_in = -1.0
	snag_t = -1.0
	hold_t = 0.0
	if stage == "" and mc.lift_i < pipes.size():
		stage = "take"
		_swing = 0.0
		_carry = 0.0

## Picked up while the column's going up (or after, if they didn't): carried to the opening's edge.
func take(_p) -> void:
	pipes[mc.lift_i]["state"] = "held"
	_carry = 0.0
	seal_k = 0.0
	stage = "seal"
	mc.game.sfx.hit("clank")

## The seal ring onto the pipe's top end (held): true once it's seated.
func seal(k: float) -> bool:
	seal_k = minf(1.0, seal_k + k)
	if seal_k >= 1.0:
		stage = "swing"
		if mc.step == "lift":
			snag_in = randf_range(1.0, 4.0) if randf() < 0.6 else -1.0
		return true
	return false

func snagging() -> bool:
	return snag_t >= 0.0

## Each frame of the lift: the column may foul the slab edge (only while it's going up, clear of the mark).
func watch(delta: float, rising: bool, moving: bool) -> void:
	hold_t = maxf(0.0, hold_t - delta)
	var at := LineScript.riser_at(slab_y() + 0.3)
	if snag_t >= 0.0 and not moving:
		# (the column's stopped anyway, on the dogman's call: it can't bang the edge standing still.
		# A critic saw "All stop... Stopping" and then a bang, round 4)
		snag_t = -1.0
		mc.game.pop("STOPPED CLEAR OF THE EDGE", at + Vector3(0, 0.6, 0), Color("7cd992"))
	elif snag_t >= 0.0:
		snag_t += delta
		if snag_t > SNAG_WIN:
			snag_t = -1.0
			hold_t = 2.0
			mc.game.sfx.hit("clank")
			mc.game.pop("BANG: CAUGHT THE EDGE", at + Vector3(0, 0.6, 0), Color("ff8a1f"))
			mc.game.hud.toast("The column banged the slab edge: nobody called all stop. Crane eases it clear", 2.2)
	elif snag_in > 0.0 and rising:
		snag_in -= delta
		if snag_in <= 0.0:
			snag_in = -1.0
			snag_t = 0.0
			var slow := [2.8, 2.4, 2.15]
			bot_react = randf_range(0.5, float(slow[clampi(mc.game.score.bot_tier, 0, 2)]))
			mc.game.sfx.hit("tink")
			mc.game.pop("FOULING THE EDGE!", at + Vector3(0, 0.6, 0), Color("ff8a1f"))

## The rigger's "all stop": in time it saves the bang (paid: it's real spotting); for nothing, it costs a pause.
func call_stop(p) -> void:
	if snag_t >= 0.0:
		snag_t = -1.0
		hold_t = 0.8
		mc.game.score.award(p, 10, "Climb day")
		mc.game.hud.toast("Radio · %s: \"All stop, it's fouling the edge... clear, take it up\"" % p.char_name, 1.8)
	elif hold_t <= 0.0:
		hold_t = 0.6
		mc.game.hud.toast("Radio · %s: \"All stop\"... nothing there: the crane waits" % p.char_name, 1.4)

## The rigger's "hands clear": stepped back off the pipe, the column can come down on it.
func call_clear(p) -> void:
	if hands_clear:
		return
	hands_clear = true
	var who: String = p.char_name if p != null else "Leading hand"
	mc.game.hud.toast("Radio · %s: \"Hands clear\" · Dogman: \"Down slow\"" % who, 1.6)
	mc.game.sfx.hit("tink")
	if p != null:
		mc.game.score.award(p, 5, "Climb day")

func begin() -> void:
	if stage == "":
		stage = "take"
	_swing = 0.0
	_hard = false
	_said = ""
	var tiers := [0.008, 0.004, 0.001]
	_bot_err = randf_range(-1.0, 1.0) * float(tiers[clampi(mc.game.score.bot_tier, 0, 2)])

## The next part of this pipe: true when the pipe's all in.
func advance() -> bool:
	match stage:
		"take":
			take(null)
		"seal":
			seal_k = 1.0
			stage = "swing"
		"swing":
			_swing = 1.0
			stage = "lower"
			hands_clear = false
			_clear_wait = 0.0
			mc.game.hud.toast("Pipe's stood on the riser. Rigger: step back clear. Dogman: call the column down onto it, slow", 2.4)
		"lower":
			stage = "clamp_hi"
		"clamp_hi":
			stage = "bracket"
		"bracket":
			stage = "ladder" if mc.lift_i % 2 == 0 else ("clamp_lo" if mc.lift_i == mc.PIPES - 1 else "")
		"ladder":
			stage = "clamp_lo" if mc.lift_i == mc.PIPES - 1 else ""
		"clamp_lo":
			stage = ""
	_hide_kit()
	if stage == "":
		var pp: Dictionary = pipes[mc.lift_i]
		if is_instance_valid(pp["node"]):
			pp["node"].queue_free()   # (the hanging line draws it from here on)
		pp["state"] = "in"
		return true
	return false

## The job dict mast_climb wants for this part (who, where, the button's words, how many goes).
func job() -> Dictionary:
	var y := slab_y()
	match stage:
		"take":
			return {"role": "hose", "zone": "ladder", "y": y, "verb": "pick up pipe %d" % (mc.lift_i + 1), "n": 1, "t": 0.3}
		"swing":
			return {"role": "hose", "zone": "ladder", "y": y, "verb": "hold: stand the pipe in under the line", "n": 1, "t": 1.6}
		"lower":
			return {"role": "line", "zone": "ladder", "y": y, "verb": "", "n": 0, "t": 0.0}
		"seal":
			return {"role": "hose", "zone": "ladder", "y": y, "verb": "hold: seat the seal ring on the pipe's top", "n": 1, "t": 0.8}
		"clamp_hi":
			return {"role": "hose", "zone": "ladder", "y": y, "verb": "2 clamp bolts, top joint", "n": 2, "t": 0.7}
		"bracket":
			return {"role": "hose", "zone": "ladder", "y": y, "verb": "bolt the pipe bracket to the column", "n": 1, "t": 1.0}
		"ladder":
			return {"role": "hose", "zone": "ladder", "y": y, "verb": "pin the ladder length on", "n": 2, "t": 0.5}
		"clamp_lo":
			return {"role": "hose", "zone": "ladder", "y": y, "verb": "seal ring + 2 clamp bolts onto the riser", "n": 2, "t": 0.7}
	return {}

func set_swing(k: float) -> void:
	_swing = clampf(k, 0.0, 1.0)

## The dogman's lowering calls: hold to bring the column down slow, let go in the last few mm.
func lower(p, delta: float) -> void:
	var g = mc.game
	var target: float = mc.rise * float(mc.lift_i + 1) / float(mc.PIPES)
	var gp: float = mc.lifted - target
	if _kick_t > 0.0:
		_kick_t -= delta
		mc.lifted = minf(mc.lifted + 0.15 * delta, target + KICK)
		p.cue("action", "landed hard: crane's taking it back up", -1.0)
		return
	if mc.hoist == "easing":
		p.cue("action", "easing it on...", -1.0)
		return
	if not hands_clear:
		# (nothing comes down till the rigger's hands are off the pipe and said so: site rule, and the
		# pinch point. Critics, round 4)
		_clear_wait += delta
		if _clear_wait > 10.0:
			call_clear(null)   # (nobody said it: the leading hand checks and calls it)
		p.cue("action", "wait: the rigger calls HANDS CLEAR first", -1.0)
		return
	p.cue("action", "hold: radio DOWN SLOW · gap %d mm" % maxi(0, int(round(gp * 1000.0))), clampf(1.0 - gp / (CLEAR + KICK), 0.0, 1.0), gp <= EASE)
	# (the phone's radio pad: TALK held on LOWER, let go in the last few mm. The mm to go is to the
	# middle of the let-go window. Plain A still works)
	var pad := CabHands.on_pad(p)
	if pad:
		CabHands.ask_radio(p, "DOWN SLOW", (gp - EASE * 0.5) * 1000.0)
	var stopped := pad and CabHands.stop_stop(p)
	if (p.action_held() or (pad and CabHands.says(p, "LOWER"))) and not stopped:
		if mc.hoist != "lowering":
			mc.hoist = "lowering"
			if _said != "down%d" % mc.lift_i:
				_said = "down%d" % mc.lift_i
				g.hud.toast("Radio · %s: \"Down slow... down slow\"" % p.char_name, 1.4)
				g.sfx.hit("tink")
		# (a person in the cab lowers it on the call: A held)
		mc.lifted -= LOWER_V * delta * (1.0 if mc.cab == null or mc.cab.action_held() else 0.0)
		if mc.lifted <= target:
			# (rode it all the way down: it lands hard)
			mc.lifted = target
			_hard = true
			_kick_t = 1.6
			_bot_err = 0.006
			mc.hoist = "held"
			g.sfx.hit("clank")
			g.pop("LANDED HARD · pipe knocked out of line", _mark_at(), Color("ff5a4a"))
			g.hud.toast("Crane: \"Coming back up. Let go a touch earlier, I'll ease it on\"", 2.0)
	elif mc.hoist == "lowering":
		mc.hoist = "held"
		if gp <= EASE:
			mc.hoist = "easing"
			g.hud.toast("Radio · %s: \"All stop... ease it on\"" % p.char_name, 1.4)

## Each frame: the pipes on the slab, the one in the rigger's hands, the column easing on, the clamp.
func update(delta: float) -> void:
	if pipes.is_empty():
		return
	var g = mc.game
	for i in pipes.size():
		var pp: Dictionary = pipes[i]
		if pp["state"] == "in" or not is_instance_valid(pp["node"]):
			continue
		var n: Node3D = pp["node"]
		match String(pp["state"]):
			"slab":
				n.position = _rack(i)
				n.rotation = Vector3(0, 0, PI * 0.5)
			"held":
				_draw_held(n)
	# (the driver easing it the last few mm onto the pipe)
	_carry = minf(1.0, _carry + delta * 1.5)
	if mc.hoist == "easing" and mc.step == "fit_pipe" and stage == "lower":
		var target: float = mc.rise * float(mc.lift_i + 1) / float(mc.PIPES)
		mc.lifted = maxf(target, mc.lifted - 0.02 * delta)
		if mc.lifted <= target + 0.001:
			mc.lifted = target
			mc.hoist = "held"
			g.sfx.hit("thunk")
			g.pop("ON THE PIPE · LANDED SOFT", _mark_at(), Color("7cd992"))
			var dog = g.crew.crew.get("line")
			if not _hard and dog != null:
				g.score.award(dog, 15, "Dogging")
			mc.lower_done()
	_draw_kit()

## The pipe in the rigger's hands: lifted off the slab, tipped up, and stood on the riser's top flange
## under the hanging line (knocked off line for a moment when the column lands on it hard).
func _draw_held(n: Node3D) -> void:
	var stand := LineScript.riser_at(slab_y() + each() * 0.5)
	# (carried upright at his side, its bottom a hand off the slab, so it reads as a whole pipe)
	var start := rig_spot() + Vector3(-0.55, each() * 0.5 + 0.1, 0.0)
	var k := smoothstep(0.0, 1.0, _swing)
	# (off the slab, a short carry to the edge of the opening, then slid across and stood on the riser)
	var off: Vector3 = _rack(mc.lift_i)
	var c := smoothstep(0.0, 1.0, _carry)
	n.position = off.lerp(start, c).lerp(stand, k)
	var tip := (1.0 - c) * PI * 0.5 + 0.15 * (1.0 - k) * c
	if _kick_t > 0.0:
		tip += 0.12 * sin(_kick_t * 18.0) * clampf(_kick_t, 0.0, 1.0)
	n.rotation = Vector3(0, 0, tip)

## The clamp going on the joint being done (seal ring, then the halves drawn shut by the bolts), and the
## bracket going on.
func _draw_kit() -> void:
	_hide_kit()
	if mc.step != "fit_pipe" or not stage in ["clamp_hi", "clamp_lo", "bracket"]:
		return
	# (the halves swing shut once a bolt's going in, a bolt at a time)
	var k: float = (float(mc.count) + clampf(mc.prog, 0.0, 1.0)) / 2.0
	# (the spanner on the bolt, turning while A's held, swung out toward the rigger's hand)
	var bolt_y := slab_y() + (each() * 0.75 if stage == "bracket" else (each() if stage == "clamp_hi" else 0.0))
	var br := LineScript.riser_at(bolt_y)
	_spanner.visible = true
	_spanner.position = br + Vector3(PIPE_R + 0.12, 0.0, 0.08)
	_spanner.rotation = Vector3(0, PI * 0.5, 0)
	_spanner.rotate_object_local(Vector3.RIGHT, -0.9 + 1.8 * fmod(clampf(mc.prog, 0.0, 1.0) * 3.0, 1.0))
	if stage == "bracket":
		_bracket.visible = true
		var r := LineScript.riser_at(slab_y() + each() * 0.75)
		var m := SpireSite.mast_xz()
		var c := Vector3(m.x, r.y, m.y)
		_bracket.position = c.lerp(r, 0.5) + Vector3(0, 0.25 * (1.0 - clampf(mc.prog, 0.0, 1.0)), 0)
		_bracket.look_at(Vector3(r.x, _bracket.position.y, r.z) + Vector3(0, 0, 0.001), Vector3.UP)
		_bracket.rotate_object_local(Vector3.UP, PI * 0.5)
		return
	var at := LineScript.riser_at(slab_y() + (each() if stage == "clamp_hi" else 0.0))
	(_clamp["seal"] as Node3D).visible = true
	(_clamp["seal"] as Node3D).position = at
	var open := (1.0 - clampf(k * 1.4, 0.0, 1.0)) * 0.22
	for s in [["a", -1.0], ["b", 1.0]]:
		var h: Node3D = _clamp[s[0]]
		h.visible = true
		h.position = at + Vector3(float(s[1]) * (PIPE_R + 0.07 + open), 0, 0)
		h.rotation = Vector3(0, float(s[1]) * open * 2.0, 0)

func _mark_at() -> Vector3:
	return LineScript.riser_at(hang_y()) + Vector3(0.6, 0.8, 0.5)

## Each pipe that's in keeps its 2-bolt clamp (on its top joint) and its bracket to the column, riding
## up with the hanging line, so the work shows (critics: the joints looked untouched).
func draw_fitted(on: bool, hang: float, n_in: int) -> void:
	while _fitted.size() < mc.PIPES:
		var cl := F.cylinder(PIPE_R + 0.06, 0.16, F.mat("steel"), Vector3.ZERO, 10)
		var br := F.box(Vector3(0.6, 0.07, 0.1), F.mat("steel"), Vector3.ZERO)
		add_child(cl)
		add_child(br)
		_fitted.append([cl, br])
	var m := SpireSite.mast_xz()
	for i in _fitted.size():
		var show: bool = on and i < n_in
		var cl: Node3D = _fitted[i][0]
		var br: Node3D = _fitted[i][1]
		cl.visible = show
		br.visible = show
		if not show:
			continue
		# (pipe 1 went in first, so it's the top of the hanging string now)
		var bottom := hang + each() * float(n_in - 1 - i)
		cl.position = LineScript.riser_at(bottom + each())
		var r := LineScript.riser_at(bottom + each() * 0.75)
		br.position = Vector3((m.x + r.x) * 0.5, r.y, (m.y + r.z) * 0.5)
		br.look_at(Vector3(r.x, r.y, r.z) + Vector3(0, 0, 0.001), Vector3.UP)
		br.rotate_object_local(Vector3.UP, PI * 0.5)

## No pipe ever comes up a rope now (they're on the slab): kept for mast_climb's rope drawing.
func rope_pipe() -> Node3D:
	return null

## Nothing to wait on: the pipes are already on the slab.
func waiting() -> String:
	return ""

## A bot dogman's lowering: hold till the gap's inside the ease (a touch late or early, now and then).
func bot_lower(p) -> void:
	var target: float = mc.rise * float(mc.lift_i + 1) / float(mc.PIPES)
	var gp: float = mc.lifted - target
	p.ai_action = _kick_t <= 0.0 and mc.hoist != "easing" and gp > EASE * 0.5 + _bot_err
