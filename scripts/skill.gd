extends RefCounted

## Each person's skill, moved out of main.gd: how much help a learner gets,
## the skill that grows with right calls and slips with mistakes, the streak
## of calls in a row, and the gold flash. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const Settings := preload("res://scripts/settings.gd")
const Wallet := preload("res://scripts/wallet.gd")
## Bots keep their hand signs to themselves while a person's being asked for
## something urgent, or there are already three signs up.
const MAX_SIGNS := 3
## A person made a real call (a slump call, a docket, a poker lift on the
## bubbles). Right is a big step towards their ticket (a poker lift, which
## comes every few seconds, a smaller one) and builds the streak that takes
## the slump reading's verdict away; wrong ends the streak.
const CALL_JOBS := ["line", "poker"]
const CALL_STEP := 0.05
const GOLD_STEP_ROUTINE := 0.003
## The press landed on gold: the game holds its breath for a few frames and
## a gold ring runs out across the deck from their feet. (F2, the screen
## shake switch, turns the hold off too.)
const HIT_PAUSE := 0.06
const GOLD_STEP := 0.01   # about a hundred right presses to lose the gold

var m: Main
var right_streak := {}   # "P number:job" -> right calls in a row (this session)
var _hit_at := -10.0


func _init(main: Main) -> void:
	m = main


## A buzz in a phone player's hand.
## How bright a person's gold assist is at their job right now: 1 full
## sparkle for someone new, fading to 0 (just the button) as they get it
## right, back up when they slip. The setting can lock it full or off; the
## tutorial is always full.
func gold_level(p) -> float:
	var mode := int(Settings.value("gold_mode"))
	if mode == 2:
		return 0.0
	if mode == 1 or m.tutorial or p.bot:
		return 1.0
	return clampf(1.0 - skill_of(p) * 1.15, 0.0, 1.0)


func is_learner(p) -> bool:
	return p != null and not p.bot and m.learners.has(p.index)


func bots_quiet() -> bool:
	var live := 0
	for p in m.players:
		live += (p._balloons as Array).size()
		if not p.bot:
			for cu in p.cues:
				if bool(cu[3]) or bool(cu[5]):
					return true
	return live >= MAX_SIGNS


## How much help someone gets on their job now, in words for the crew page.
func help_level(p) -> String:
	if is_learner(p):
		return "FULL HELP"
	var s := skill_of(p)
	return "FIRST DAY" if s < 0.34 else ("ON SITE" if s < 0.67 else "TICKETED")


func set_learner(index: int, on: bool) -> void:
	if on and not m.learners.has(index):
		m.learners[index] = {}
	elif not on:
		m.learners.erase(index)


func skill_of(p) -> float:
	if is_learner(p):
		return float((m.learners[p.index] as Dictionary).get(p.role, 0.0))
	return Wallet.skill(p.char_id, p.role)


func _add_skill(p, d: float) -> void:
	if is_learner(p):
		var s: Dictionary = m.learners[p.index]
		s[p.role] = clampf(float(s.get(p.role, 0.0)) + d, 0.0, 1.0)
	else:
		Wallet.add_skill(p.char_id, p.role, d)


## A person pressed while their button was gold. Following the glow through a
## routine step (rodding, lifting, spotting) is worth very little towards
## their ticket at a job that has real calls in it; the calls themselves
## (learned() below) are what fade the help.
func gold_hit(p) -> void:
	if not p.bot:
		_add_skill(p, GOLD_STEP_ROUTINE if CALL_JOBS.has(p.role) else GOLD_STEP)
		gold_fx(p)


func learned(p, right: bool, step := CALL_STEP) -> void:
	if p == null or p.bot or p.get("covering"):
		return
	if right:
		_add_skill(p, step)
		right_streak[_streak_key(p)] = calls_in_a_row(p) + 1
	else:
		right_streak[_streak_key(p)] = 0
		# (a wrong call that costs points has already slipped them, in
		# score.award: this is for the ones that only show up later)
		slipped(p, 0.03)


## Three right calls in a row: they read the tape themselves now.
func calls_in_a_row(p) -> int:
	return int(right_streak.get(_streak_key(p), 0)) if p != null else 0


func _streak_key(p) -> String:
	return "%d:%s" % [p.index, p.role]


func gold_fx(p) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.64
	tm.rings = 40
	tm.ring_segments = 6
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.84, 0.25, 0.95)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(ring)
	ring.global_position = p.global_position + Vector3(0, 0.12, 0)
	ring.scale = Vector3(0.6, 0.5, 0.6)
	var tw := m.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(3.4, 0.5, 3.4), 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ring.queue_free)
	# (not on top of the last one: six people can all land gold at once)
	var now := Time.get_ticks_msec() / 1000.0
	if m.shake_on and (not m.autotest or m._goldfx_test) and now - _hit_at > 0.5 and not m.get_tree().paused:
		_hit_at = now
		Engine.time_scale = 0.05
		m.get_tree().create_timer(HIT_PAUSE, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


## A person slipped (a mistake, a missed moment, a crewmate covering for
## them): the gold comes back up a bit.
func slipped(p, amount: float) -> void:
	if p != null and not p.bot:
		_add_skill(p, -amount)
