extends RefCounted

## The pump operator's own checks, between the calls (John, 2 Jan 2027: "the Pump op need
## development, more to do but stuff that makes sense and is gamified"). Bot films had the pump op
## with nothing to press for 83-85% of the start-up and up to 20 s at a time mid-pour. These are
## the real jobs a concrete pump operator does at the pump while it runs, in the real order, with
## game timing (CLAUDE.md "Real steps, game timing"):
##
##   PRIME ON LOW   the slurry and the first concrete go up on LOW output (X on the belt remote),
##                  so the slurry coats the line ahead of the concrete. Back up to HIGH once the
##                  hose hand calls concrete's on. Primed on high: the slurry runs thin and the line
##                  grabs, so a pressure spike comes a few seconds into the pour.
##   GREASE         start of the day: the grease gun on the S-tube's two bearing nipples, pumped
##                  until fresh grease shows at each seal (Motion PUMP, a stroke a pump). Done any
##                  time the start-up leaves the pump op waiting. Left dry: the S-tube drags and the
##                  output drops till it's done.
##   WATER BOX      the pistons run through a water box that washes and cools them. It clouds with
##                  grout as the pour goes. Open the drain cock (a quarter turn), let the dirty
##                  water run out over the grate, close it, open the fill tap and close it again at
##                  the FULL line (it keeps rising while you turn it shut). Left milky: the piston
##                  seals drag and the output drops.
##   ROCK ON THE GRATE  a truck drops a lump of old concrete on the hopper grate and the chute's
##                  flow backs up on it. Stop the pump at the panel first (never a hand in a
##                  running hopper), lift the lump off at the hopper, restart at the panel. The
##                  line stands still while it's stopped, so be quick.
##
## The floors build it up: level 1 (the quiet one) is the prime and the grease, then the water box,
## then the rock on the grate as the trouble builds (pour_day.trouble_n). Not in the tutorials or on
## the boom truck (which has its own start-up and wash back, ops.gd).
##
## PAY RULE: pay only for a check that was due and done (no pay for greasing a greased S-tube,
## none for a spill when the water box is overfilled, none for stopping the pump with nothing on
## the grate). A check left too long costs output, never points, and the leading hand clears a rock
## left on the grate so nothing stalls.
##
## Made by line.gd (`pump_checks`), update() every frame. line._panel asks panel(), line.handle_player
## asks at_hopper(), bots.gd's pump op asks bot(), assembly_state.gd's job box asks card().

const Motion := preload("res://scripts/motion.gd")
const F := preload("res://scripts/factory.gd")
const UI := preload("res://scripts/ui.gd")
const WorldLabels := preload("res://scripts/world_labels.gd")

const TWIST_T := 1.0          # s of held A for a quarter turn of a cock or tap (a phone's quarter turn is quicker)
const QUARTER := TWIST_T / (0.25 * Motion.TURN_WORK)
const DRAIN_RATE := 0.45      # of the water box a second out of the drain
const FILL_RATE := 0.24       # of the water box a second in from the tap
const FULL_BAND := Vector2(0.8, 1.0)   # close the tap with the level in here
const CLOUD_DUE := 0.6        # the water box is milky past this: a job
const CLOUD_DRAG := 1.0       # ...and dragging the pistons once it's this far gone
const CLEAN_LEFT := 0.3       # dirty water left in when the drain's shut: more than this and it's still cloudy
const GREASE_N := 4           # pumps of the gun per nipple, the first time
const GREASE_DRY := 0.25      # share of the slab poured before an ungreased S-tube starts dragging
const DRAG_K := 0.85          # output while something's dragging
const LUMP_FEED := 0.45       # the chute's flow into the hopper with a rock on the grate
const LUMP_AUTO := 30.0       # s before the leading hand sorts a rock nobody's touched
const STOP_AUTO := 20.0       # s stopped with the rock off before the leading hand restarts it
const LIFT_T := 1.1           # s of lifting to get the rock off the grate
const RESTART_HOLD := 0.9     # s of held A to restart after the grate
const PRIME_SPIKE := 6.0      # s into the pour when a line primed on high grabs
const HIGH_CARD_T := 12.0     # s the job box says "back up to high" (main.gd's output advice pays the call)
const NOTICE_T := [4.0, 2.5, 1.2]   # s before a bot pump op gets to a check, by bot tier
const ROCK_Y := 2.02          # m: the hopper grate's top
const HOPPER_R := 1.8         # m: close enough to the hopper to reach the grate

const PAY_PRIME := 8
const PAY_GREASE := 8
const PAY_BOX := 10
const PAY_BOX_SPILT := 5
const PAY_GRATE := 10

var game
var on := false               # this pour has the checks (not the tutorial or the boom truck)

# Prime on low
var _prime_watch := false     # from the pump starting till concrete's on
var _primed_high := false     # someone left it on high while the slurry went up
var _was_primed := false
var _high_t := -1.0           # s since concrete's on, while it's still on low (-1: not waiting)
var _seen_t := 0.0            # s the current check has been waiting

# Grease
var grease_due := false
var grease_done := false
var _nipple := 0
var _grease_k := 0.0
var _grease_dry := false

# Water box
var box_at := 2.0             # share of the slab poured when it's clouded enough to change
var cloud := 0.0
var level := 1.0
var box := ""                 # "", "drain" (turn it open), "draining" (turn it shut), "tap", "filling"
var _box_k := 0.0
var _box_spilt := false
var _box_dragging := false

# Rock on the grate
var lump_at := 2.0            # share poured when a truck drops one
var lump_on := false
var stopped := false          # the pump's stopped for the grate
var _lump_t := 0.0
var _lump_off := false        # lifted off, the pump's still to restart
var _lift_k := 0.0
var _restart_k := 0.0

# In the world
var _box_node: Node3D
var _box_water: MeshInstance3D
var _box_mat: StandardMaterial3D
var _grease_node: Node3D
var _lump: Node3D
var _tag: Label3D
var _meter_on := false
var _drain_fx: CPUParticles3D


func _init(g) -> void:
	game = g


func _line():
	return game.line


## A new pour: what's due on this floor.
func start_pour() -> void:
	var line = _line()
	on = not game.tutorial and line.kit != "truck" and not bool(game.get("bowen"))
	_prime_watch = false
	_primed_high = false
	_was_primed = false
	_high_t = -1.0
	grease_due = on
	grease_done = false
	_nipple = 0
	_grease_k = 0.0
	_grease_dry = false
	cloud = 0.0
	level = 1.0
	box = ""
	_box_k = 0.0
	_box_spilt = false
	_box_dragging = false
	lump_on = false
	stopped = false
	_lump_off = false
	_lift_k = 0.0
	_restart_k = 0.0
	var quiet: bool = line.quiet
	box_at = 2.0 if (not on or quiet) else randf_range(0.35, 0.55)
	lump_at = 2.0
	if on and not quiet and game.incident_level() > 0:
		var trouble: int = game.pour_day.trouble_n() if game.get("pour_day") != null else 1
		if trouble >= 2 or randf() < 0.5:
			lump_at = randf_range(0.2, 0.75)
	# (dev: --rocktest puts the rock on the grate early in every pour, for the set scene and tests)
	if on and "--rocktest" in OS.get_cmdline_user_args():
		lump_at = 0.08
	_build()
	_show_lump(false)


func end_pour() -> void:
	stopped = false
	lump_on = false
	_lump_off = false
	box = ""
	_meter(false)
	_show_lump(false)


## Output on the pump, as a share: something dragging slows every stroke.
func output_k() -> float:
	return DRAG_K if on and (_grease_dry or _box_dragging) else 1.0


## The chute's flow into the hopper: a rock on the grate backs it up.
func feed_k() -> float:
	return LUMP_FEED if lump_on else 1.0


## What this pump op's got on right now, for the bot and the job box: "" for nothing.
func job() -> String:
	if not on or game.phase != "pour":
		return ""
	if lump_on or _lump_off:
		return "grate"
	if box != "" or (cloud >= CLOUD_DUE):
		return "box"
	if grease_due and not grease_done:
		return "grease"
	return ""


func _log(what: String) -> void:
	if game.autotest:
		var op = _op()
		print("[autotest]   pump check: %s (%s, %.0f%% poured)" % [what, "bot" if op == null or op.bot else "person", game._filled_ratio() * 100.0])


func _op():
	return game.crew.crew.get("pump") if game.crew != null else null


# ------------------------------------------------------------------ every frame

func update(delta: float) -> void:
	if not on or game.phase != "pour" or game.ops == null:
		_tag_off()
		return
	var line = _line()
	var ops = game.ops
	var op = _op()
	var person: bool = op != null and is_instance_valid(op) and not op.bot_hands()
	# --- prime on low: watched from the pump starting to concrete's on
	if ops.stage in ["air", "slurry_in", "slurry_go", "slurry_out", "concrete"]:
		_prime_watch = true
		if person and line.speed_high and ops.stage in ["slurry_go", "slurry_out", "concrete"]:
			_primed_high = true
	if ops.primed and not _was_primed:
		_was_primed = true
		if _prime_watch and person:
			var at: Vector3 = line.PUMP_POS + Vector3(0, 3.2, 0)
			if _primed_high:
				game.hud.toast("Primed on high: the slurry ran thin. She'll grab, watch the gauge!", 2.6)
				line._spike_in = minf(line._spike_in, PRIME_SPIKE)
				_log("primed on HIGH, spike due")
			else:
				game.score.award(op, PAY_PRIME, "Primed on low", at)
				game.pop("PRIMED ON LOW", at + Vector3(0, 0.8, 0), Color("7cd992"))
				_high_t = 0.0
				_log("primed on low")
	if _high_t >= 0.0:
		_high_t += delta
		if line.speed_high or _high_t > HIGH_CARD_T:
			_high_t = -1.0
	# --- grease: dry once the first of the slab's in
	if grease_due and not grease_done and not _grease_dry and game._filled_ratio() >= GREASE_DRY:
		_grease_dry = true
		_log("S-tube dry, dragging")
		game.hud.toast("S-tube's running dry: it's dragging. Grease it at the pump!", 2.2)
		game.sfx.hit("clank")
	# --- water box: clouds with the pour
	if box == "" and line.pumping:
		var f: float = game._filled_ratio()
		if box_at < 1.5:
			cloud = clampf(f / box_at * CLOUD_DUE, cloud, 1.5)
		if cloud >= CLOUD_DRAG and not _box_dragging:
			_box_dragging = true
			_log("water box milky, dragging")
			game.hud.toast("Water box is milky: the pistons are dragging. Change it!", 2.2)
	_box_update(delta)
	# --- rock on the grate
	if not lump_on and not _lump_off and lump_at < 1.5 and game._filled_ratio() >= lump_at and line._pouring_truck():
		lump_at = 2.0
		lump_on = true
		_lump_t = 0.0
		_show_lump(true)
		_log("rock on the grate")
		game.sfx.hit("clank")
		game.hud.toast("A lump of old concrete's on the hopper grate!", 2.0)
	if lump_on or _lump_off:
		_lump_t += delta
		if lump_on and _lump_t > LUMP_AUTO + (15.0 if stopped else 0.0):
			_leading_hand_clears()
		elif _lump_off and stopped and _lump_t > STOP_AUTO:
			stopped = false
			_lump_off = false
			_log("leading hand restarted after the grate")
			game.hud.toast("The leading hand's restarted the pump", 1.8)
	_seen_t = _seen_t + delta if job() != "" else 0.0
	_update_tag()


## Mid-check with something that can't be left: the water box open, or the pump stopped for the grate.
## clamp_mate.gd sends the truck hand for a clamp kit instead.
func hands_full() -> bool:
	return on and (box != "" or lump_on or _lump_off)


## X on the belt remote works during the start-up while the prime wants it on low (main._output_remote).
func prime_x() -> bool:
	return on and _prime_watch and not game.ops.primed


func _box_update(delta: float) -> void:
	match box:
		"draining":
			level = maxf(0.0, level - DRAIN_RATE * delta)
		"filling":
			level += FILL_RATE * delta
			if level > 1.0:
				if not _box_spilt:
					_box_spilt = true
					game.pop("Water box overflowing!", _box_world() + Vector3(0, 1.0, 0), Color("ff4d4d"))
					game.sfx.hit("plop")
				level = 1.0
	if _drain_fx != null:
		_drain_fx.emitting = box == "draining" and level > 0.02
	if _box_water != null:
		_box_water.scale.y = maxf(0.02, level)
		_box_water.position.y = -0.2 + 0.2 * maxf(0.02, level)
		var c: float = clampf(cloud, 0.0, 1.0)
		_box_mat.albedo_color = Color("6fb7ff").lerp(Color("9a9486"), c)


func _leading_hand_clears() -> void:
	lump_on = false
	_lump_off = false
	stopped = false
	_show_lump(false)
	_log("leading hand cleared the grate")
	game.hud.toast("The leading hand stopped it and pulled the rock off the grate", 2.2)


# ------------------------------------------------------------------ hands on: the panel

## The pump op at the panel with nothing more urgent on: true if a check took the controls.
## `stroke_urgent` when the line's been standing long enough that a stroke comes first.
func panel(p, delta: float, stroke_urgent: bool) -> bool:
	if not on or game.phase != "pour" or p.role != "pump":
		return false
	var line = _line()
	var ops = game.ops
	# The grate first: it's the one that stops the pour
	if lump_on and not stopped:
		p.cue("action", "rock on the grate: STOP THE PUMP first", -1.0, true)
		p.gold(not p.bot)
		if p.action_pressed():
			stopped = true
			_log("pump stopped for the grate")
			game.sfx.hit("thunk")
			game.pop("PUMP STOPPED", line.PUMP_POS + Vector3(0, 3.0, 0), Color("ffc72c"))
			p.bounce()
		return true
	if lump_on and stopped:
		p.cue("action", "now lift the rock off the grate, at the hopper", -1.0, false)
		return true
	if _lump_off and stopped:
		_restart_k = _restart_k + delta if p.action_held() else maxf(0.0, _restart_k - delta * 2.0)
		p.cue("action", "grate's clear: restart the pump", _restart_k / RESTART_HOLD, true)
		p.gold(not p.bot)
		if _restart_k >= RESTART_HOLD:
			_restart_k = 0.0
			stopped = false
			_lump_off = false
			_log("grate cleared, restarted (%.1f s)" % _lump_t)
			game.sfx.hit("thunk")
			game.score.award(p, PAY_GRATE, "Cleared the grate, pump stopped first", line.PUMP_POS + Vector3(0, 3.2, 0))
			p.bounce()
		return true
	if stroke_urgent:
		return false
	# Prime on low: right after the start, and back up once concrete's on
	if _prime_watch and not ops.primed and line.speed_high and p == _op():
		p.cue("alt", "prime on LOW: X on the remote", -1.0, true)
		p.gold(not p.bot)
		p.say("HIGH")
		return true
	if box != "" or cloud >= CLOUD_DUE:
		return _box_panel(p, delta)
	if grease_due and not grease_done:
		return _grease_panel(p, delta)
	return false


func _grease_panel(p, delta: float) -> bool:
	Motion.ask(p, Motion.PUMP)
	p.face(_grease_world())
	var verb := "grease the S-tube, nipple %d of 2%s" % [_nipple + 1, Motion.how(p, Motion.PUMP)]
	p.cue("action", verb, _grease_k, true)
	p.gold(not p.bot)
	var got := Motion.work(p, Motion.PUMP, delta, GREASE_N * Motion.PUMP_WORK)
	if got > 0.0:
		_grease_k = minf(1.0, _grease_k + got)
		p.pose_arms(Vector3(-1.3, 0, -0.3), Vector3(-1.0 + 0.3 * sin(game.phase_t * 14.0), 0, 0.3))
		if _grease_k >= 1.0:
			_grease_k = 0.0
			_nipple += 1
			if _nipple < 2:   # (the pay's own pop says it for the second)
				game.pop("FRESH GREASE", _grease_world() + Vector3(0.4, 0.5, 0), Color("ffc72c"))
			game.sfx.hit("tink")
			if _nipple >= 2:
				_log("greased")
				grease_done = true
				_grease_dry = false
				game.score.award(p, PAY_GREASE, "Greased the S-tube", _grease_world() + Vector3(0, 1.4, 0))
				p.bounce()
	return true


func _box_panel(p, delta: float) -> bool:
	var line = _line()
	p.face(_box_world())
	if box == "":
		box = "drain"
		_box_k = 0.0
		_box_spilt = false
	var verb := ""
	var dir := -1
	match box:
		"drain":
			verb = "water box milky: open the drain cock"
		"draining":
			verb = "let it run out, then shut the drain" if level > 0.05 else "it's empty: shut the drain"
			dir = 1
		"tap":
			verb = "clean water: open the fill tap"
		"filling":
			verb = "shut the tap at the FULL line"
			dir = 1
	Motion.ask(p, Motion.TWIST, dir)
	verb += Motion.how(p, Motion.TWIST)
	# (the level keeps rising while the tap's turned shut: on the stick or A that's a second of it, so
	# the gold comes early; a phone's quarter turn is quick, so it's the line itself)
	var lead: float = 0.0 if Motion.pad_of(p) >= 0 else FILL_RATE * TWIST_T
	var good_time: bool = (box == "draining" and level <= 0.05) or (box == "filling" and level >= FULL_BAND.x - lead and level < FULL_BAND.y - lead)
	p.cue("action", verb, _box_k, box in ["drain", "tap"] or good_time)
	p.gold(not p.bot and (box in ["drain", "tap"] or good_time))
	p.say("%d%%" % int(level * 100.0))
	_meter(box in ["tap", "filling"], level)
	var got := Motion.work(p, Motion.TWIST, delta, TWIST_T, QUARTER)
	if got > 0.0:
		_box_k = minf(1.0, _box_k + got)
		p.pose_arms(Vector3(-1.1, 0, -0.2), Vector3(-1.1, 0, 0.2 + 0.2 * sin(game.phase_t * 8.0)))
	# (no easing back: a cock or tap left half turned stays where it was, so walking off for a
	# moment doesn't lose the turn. PC film of PR 461)
	if _box_k < 1.0:
		return true
	_box_k = 0.0
	game.sfx.hit("tink")
	match box:
		"drain":
			box = "draining"
		"draining":
			# (what's left in is still the dirty water)
			cloud = level
			box = "tap"
		"tap":
			box = "filling"
		"filling":
			if level < FULL_BAND.x:
				game.pop("Not full yet", _box_world() + Vector3(0, 0.9, 0), Color("ffc72c"))
				box = "tap"
				return true
			_meter(false)
			box = ""
			var at := _box_world() + Vector3(0, 1.2, 0)
			if cloud > CLEAN_LEFT:
				# (shut before it was drained out: still grey, so it wants doing again)
				cloud = CLOUD_DUE
				_log("water box still cloudy")
				game.pop("Still cloudy: drain it right out", at, Color("ff4d4d"))
				return true
			_box_dragging = false
			_log("water box changed%s" % (", spilt" if _box_spilt else ", shut at %d%%" % int(level * 100.0)))
			box_at = 2.0
			cloud = 0.0
			var spilt := _box_spilt
			game.score.award(p, PAY_BOX_SPILT if spilt else PAY_BOX, "Changed the water box" + (" (spilt some)" if spilt else ""), at)
			game.pop("WATER BOX CLEAN" if not spilt else "CLEAN, BIT OF A SPILL", at + Vector3(0, 0.6, 0), Color("7cd992") if not spilt else Color("ffc72c"))
			p.bounce()
	return true


## The pump op at the hopper: lifting the rock off the grate. True if it took the controls.
func at_hopper(p, delta: float) -> bool:
	if not on or not lump_on or p.role != "pump" or p.zone != "ground" or p.held != null:
		return false
	var h: Vector3 = _line().to_global(_line().HOPPER)
	if Vector2(p.global_position.x - h.x, p.global_position.z - h.z).length() > HOPPER_R:
		return false
	p.face(h)
	if not stopped:
		# (never a hand in a running hopper: the S-tube swings and the agitator turns)
		p.cue("action", "STOP THE PUMP FIRST · never reach in a running hopper", -1.0, true, Vector2(-1, -1), true)
		return true
	Motion.ask(p, Motion.LIFT)
	p.cue("action", "lift the rock off the grate" + Motion.how(p, Motion.LIFT), _lift_k, true)
	p.gold(not p.bot)
	var got := Motion.work(p, Motion.LIFT, delta, LIFT_T)
	if got > 0.0:
		_lift_k = minf(1.0, _lift_k + got)
		p.pose_arms(Vector3(-1.6, 0, -0.3), Vector3(-1.6, 0, 0.3))
		if _lift_k >= 1.0:
			_lift_k = 0.0
			lump_on = false
			_lump_off = true
			_lump_t = 0.0
			_show_lump(false)
			_log("rock lifted off")
			game.sfx.hit("clank")
			game.impact.thud(h + Vector3(1.4, 0, 0.9), 0.5)
			p.bounce()
	elif not Motion.busy(p):
		_lift_k = maxf(0.0, _lift_k - delta)
	return true


# ------------------------------------------------------------------ bots

## Where to stand to reach the grate: beside the hopper on the panel's side, an arm's length off it.
func reach_spot() -> Vector3:
	return _line().to_global(_line().pf(3.3, 1.45))

## A bot pump op (or Macca covering one) working the checks. True if it's on one.
func bot(p, bots) -> bool:
	var j := job()
	if j == "":
		return false
	var line = _line()
	var panel_pos: Vector3 = game.GROUND_STATIONS["panel"]["pos"]
	# (not on the instant: a bot notices the way its tier of bot reacts)
	if _seen_t < NOTICE_T[clampi(game.score.bot_tier, 0, 2)] and box == "" and _nipple == 0 and not stopped:
		return false
	if j == "grate" and lump_on and stopped:
		if bots.walk(p, reach_spot(), 0.4):
			p.ai_action = true
		return true
	# (once at the panel, a nudge from a crew mate doesn't walk them off a tap that's running)
	if not bots.walk(p, panel_pos, 0.6) and p.global_position.distance_to(panel_pos) > 1.0:
		return true
	match j:
		"grate":
			if lump_on:
				p.ai_action = fmod(game.phase_t, 0.4) < 0.2
			else:
				p.ai_action = true
		"grease":
			p.ai_action = true
		"box":
			match box:
				"", "drain", "tap":
					p.ai_action = true
				"draining":
					p.ai_action = level <= 0.05
				"filling":
					# (a bot starts shutting the tap about right, a little early or late by its tier)
					var early: float = [0.12, 0.07, 0.03][clampi(game.score.bot_tier, 0, 2)]
					p.ai_action = level >= 0.4 + randf_range(-early, early) or _box_k > 0.0
	return true


# ------------------------------------------------------------------ job box and tickets

## The job box for a person on the pump with a check on (assembly_state.pump_card).
func card(n: String) -> Dictionary:
	if not on or game.phase != "pour":
		return {}
	var line = _line()
	if lump_on and not stopped:
		return {"title": "ROCK ON THE GRATE", "sub": "%s: stop the pump, then lift it off" % n, "where": "pump", "mine": true}
	if lump_on:
		return {"title": "LIFT THE ROCK OFF", "sub": "%s: at the hopper, pump's stopped" % n, "where": "pump", "mine": true}
	if _lump_off:
		return {"title": "RESTART THE PUMP", "sub": "%s: the grate's clear" % n, "where": "pump", "mine": true}
	if _prime_watch and not game.ops.primed and line.speed_high:
		return {"title": "PRIME ON LOW", "sub": "%s: X on the remote" % n, "where": "pump", "mine": true, "calm": true}
	if _high_t >= 0.0 and not line.speed_high:
		return {"title": "BACK UP TO HIGH", "sub": "%s: concrete's on. X on the remote" % n, "where": "pump", "mine": true, "calm": true}
	if box != "" or cloud >= CLOUD_DUE:
		var what: String = {"draining": "shut the drain when it's empty", "tap": "open the fill tap", "filling": "shut the tap at the FULL line"}.get(box, "open the drain cock")
		return {"title": "CHANGE THE WATER BOX", "sub": "%s: %s" % [n, what], "where": "pump", "mine": true, "calm": not _box_dragging}
	if grease_due and not grease_done:
		return {"title": "GREASE THE S-TUBE", "sub": "%s: nipple %d of 2 at the pump" % [n, _nipple + 1], "where": "pump", "mine": true, "calm": not _grease_dry}
	return {}


## A ticket for the HUD feed (hud_feed.gd), or {}.
func ticket() -> Dictionary:
	var j := job()
	if j == "":
		return {}
	var col: Color = UI.ROLE["pump"]
	match j:
		"grate":
			return {"icon": "P", "text": "Rock on the hopper grate" if lump_on else "Grate clear · restart the pump", "frac": 0.5, "color": col, "role": "pump", "urgent": true}
		"box":
			return {"icon": "P", "text": "Water box milky · change it", "frac": clampf(1.0 - (cloud - CLOUD_DUE) / 0.6, 0.0, 1.0), "color": col, "role": "pump", "urgent": _box_dragging}
		"grease":
			return {"icon": "P", "text": "Grease the S-tube · %d of 2" % (_nipple + 1), "frac": float(_nipple) / 2.0, "color": col, "role": "pump", "urgent": _grease_dry}
	return {}


# ------------------------------------------------------------------ in the world

func _box_world() -> Vector3:
	return _box_node.global_position if _box_node != null else _line().PUMP_POS


func _grease_world() -> Vector3:
	return _grease_node.global_position if _grease_node != null else _line().PUMP_POS


## The water box (an open steel tray over the pistons, on the operator's side, its drain cock and fill
## tap), the grease block with its two nipples, and the rock for the grate. Built once, on the pump.
func _build() -> void:
	var line = _line()
	var unit: Node3D = line.get("pump_unit")
	if unit == null or _box_node != null:
		return
	_box_node = Node3D.new()
	_box_node.name = "WaterBox"
	_box_node.position = Vector3(1.95, 0.85, 1.32)
	unit.add_child(_box_node)
	var steel := F.mat("steel")
	# (a tray with an open top: four walls and a floor, so the water shows)
	_box_node.add_child(F.box(Vector3(0.9, 0.04, 0.42), steel, Vector3(0, -0.2, 0)))
	_box_node.add_child(F.box(Vector3(0.9, 0.42, 0.04), steel, Vector3(0, 0, 0.19)))
	_box_node.add_child(F.box(Vector3(0.9, 0.42, 0.04), steel, Vector3(0, 0, -0.19)))
	_box_node.add_child(F.box(Vector3(0.04, 0.42, 0.42), steel, Vector3(0.43, 0, 0)))
	_box_node.add_child(F.box(Vector3(0.04, 0.42, 0.42), steel, Vector3(-0.43, 0, 0)))
	# (the FULL line painted inside the front wall)
	_box_node.add_child(F.box(Vector3(0.82, 0.02, 0.01), F.color_mat(Color("ffd23f")), Vector3(0, 0.12, 0.17)))
	_box_mat = StandardMaterial3D.new()
	_box_mat.albedo_color = Color("6fb7ff")
	_box_mat.roughness = 0.15
	_box_water = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.82, 0.4, 0.34)
	_box_water.mesh = bm
	_box_water.material_override = _box_mat
	_box_node.add_child(_box_water)
	# (the drain cock under it, red lever; the fill tap over it, blue lever)
	_box_node.add_child(F.box(Vector3(0.18, 0.04, 0.04), F.color_mat(Color("d2342c")), Vector3(0.3, -0.3, 0.24)))
	_box_node.add_child(F.box(Vector3(0.04, 0.2, 0.04), F.color_mat(Color("9aa3ad")), Vector3(-0.3, 0.32, 0.12)))
	_box_node.add_child(F.box(Vector3(0.16, 0.04, 0.04), F.color_mat(Color("2f6fd6")), Vector3(-0.3, 0.42, 0.18)))
	_drain_fx = CPUParticles3D.new()
	_drain_fx.emitting = false
	_drain_fx.amount = 40
	_drain_fx.lifetime = 0.6
	_drain_fx.direction = Vector3(0, -1, 0.3)
	_drain_fx.spread = 8.0
	_drain_fx.initial_velocity_min = 0.6
	_drain_fx.initial_velocity_max = 1.0
	_drain_fx.gravity = Vector3(0, -9.8, 0)
	_drain_fx.scale_amount_min = 0.03
	_drain_fx.scale_amount_max = 0.05
	var dm := SphereMesh.new()
	dm.radius = 0.5
	dm.height = 1.0
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("9a9486")
	dm.material = dmat
	_drain_fx.mesh = dm
	_drain_fx.position = Vector3(0.3, -0.32, 0.26)
	_box_node.add_child(_drain_fx)
	# (its name stencilled on the front, so it reads on a TV without the tag)
	var stencil := F.label3d("WATER BOX", 28, Color("15171d"))
	stencil.outline_size = 0
	stencil.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	stencil.no_depth_test = false
	stencil.pixel_size = 0.006
	stencil.position = Vector3(0, -0.06, 0.215)
	_box_node.add_child(stencil)
	# The grease block: a steel block on the hopper end with two yellow-capped nipples
	_grease_node = Node3D.new()
	_grease_node.name = "GreaseBlock"
	_grease_node.position = Vector3(2.55, 1.2, 0.92)
	unit.add_child(_grease_node)
	_grease_node.add_child(F.box(Vector3(0.3, 0.2, 0.08), F.color_mat(Color("5a6069")), Vector3.ZERO))
	for i in 2:
		_grease_node.add_child(F.box(Vector3(0.05, 0.05, 0.08), F.color_mat(Color("ffd23f")), Vector3(-0.07 + 0.14 * i, 0, 0.07)))
	# The rock: a grey lump of old concrete, on the hopper's grate
	_lump = Node3D.new()
	_lump.name = "GrateRock"
	var rm := SphereMesh.new()
	rm.radius = 0.3
	rm.height = 0.44
	var rock := MeshInstance3D.new()
	rock.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("6e6b64")
	rmat.roughness = 1.0
	rock.material_override = rmat
	rock.rotation = Vector3(0.3, 0.7, 0.2)
	rock.scale = Vector3(1.25, 0.7, 1.0)   # (a flat lump, not a ball)
	_lump.add_child(rock)
	line.add_child(_lump)
	_lump.position = line.HOPPER + line.rot(Vector3(0, ROCK_Y, 0.45))
	_tag = F.label3d("", 44, Color.WHITE)
	_tag.layers = 2
	_tag.outline_size = 12
	_tag.visible = false
	line.add_child(_tag)
	# (with the rest of the floating words, so it steps aside from a name tag instead of landing on it)
	WorldLabels.join(_tag, 45, "hide")


func _show_lump(v: bool) -> void:
	if _lump != null:
		_lump.visible = v
		if v:
			# (on the operator's side of the grate, where a truck backing into the other bay doesn't hide it)
			_lump.position = _line().HOPPER + _line().rot(Vector3(randf_range(-0.3, 0.3), ROCK_Y, randf_range(0.3, 0.55)))


## A world word over the thing that wants doing: words and a shape, never colour alone.
func _update_tag() -> void:
	if _tag == null:
		return
	var j := job()
	if j == "":
		_tag_off()
		return
	_tag.visible = true
	match j:
		"grate":
			_tag.text = "ROCK ON THE GRATE" if lump_on else "RESTART THE PUMP"
			_tag.position = _line().HOPPER + Vector3(0, 3.1, 0)
			_tag.modulate = Color("ffc72c")
		"box":
			_tag.text = "WATER BOX %d%%" % int(level * 100.0) if box in ["tap", "filling", "draining"] else "WATER BOX MILKY"
			_tag.position = _box_world() + Vector3(0, 1.3, 0) - _line().global_position
			_tag.modulate = Color("ffd23f") if box != "filling" or level < FULL_BAND.x else Color("7cd992")
		"grease":
			_tag.text = "GREASE ME · %d of 2" % (_nipple + 1)
			_tag.position = _grease_world() + Vector3(0, 1.2, 0) - _line().global_position
			_tag.modulate = Color("ffd23f")


func _tag_off() -> void:
	if _tag != null:
		_tag.visible = false


func _meter(show: bool, v := 0.0) -> void:
	if show:
		game.hud.show_meter(true, "WATER BOX · SHUT THE TAP AT THE LINE", "", FULL_BAND.x, FULL_BAND.y - FULL_BAND.x, v, "A")
		_meter_on = true
	elif _meter_on:
		_meter_on = false
		game.hud.show_meter(false)
