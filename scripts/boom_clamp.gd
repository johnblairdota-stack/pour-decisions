extends RefCounted
## The boom truck's tip clamp (Bowen Hills): the wedge clamp where the end hose couples onto the
## boom's pipe at the tip. It's the one that weeps on a boom pump, and nobody climbs a boom to
## change it: the crew bring the boom down (John, 1 Jan: "yes on boom truck lowering").
##
## The real order, each step somebody's:
##   1. the pump op stops the pump on the belt remote and radios the boom down,
##   2. the boom op brings the tip down to the ground beside the truck, while the hose hand walks
##      the end hose down with it (a boom never moves with its hose swinging loose),
##   3. the clamp's swapped at chest height off the ground, the usual way (line.gd's clamp job),
##      with the hose hand taking the end hose's weight while the clamp's off,
##   4. the boom goes back up over the pour, and the pump op restarts.
## A bot in a seat does its step by itself; a person in the seat does it on A.
## line.gd makes one of these for the truck kit (`boomclamp`); main.gd's boom reads `bend()`.

const SPOT_OUT := 6.0      # m out from the turret, towards the slab, where the tip comes down
const SPOT_Y := 1.3        # m up: the clamp at chest height, the end hose laid on the ground
const DOWN_T := 4.5        # s for the boom to come down (or go back up)
const BOT_RADIO_T := 1.2   # s a bot pump op takes to stop the pump and call it

var line                   # line.gd
var j := -1                # this clamp's index in line.clamps
var want := false          # the boom's been called down for the swap
var down := 0.0            # 0 up over the pour .. 1 down on the spot
var _radio_t := 0.0
var _boom_p = null         # a person who brought it down (paid once the joint's made)
var _hose_p = null         # a person who held the end hose
var _hose_held := false    # the hose hand has the end hose's weight this frame
var _served := -1          # the job this pay was for

func _init(l) -> void:
	line = l

## Adds the tip clamp to the line's clamps (after the truck's deck pipe joints). No section of
## pipe goes with it: the boom's own pipe runs to it.
func add() -> void:
	var c: Dictionary = line._make_clamp(false, false)
	var node: Node3D = c["node"]
	line.add_child(node)
	var lab: Label3D = preload("res://scripts/factory.gd").label3d("C%d" % (line.clamps.size() + 1), 30, Color("cfd8e3"))
	lab.visible = false
	line.add_child(lab)
	c["label"] = lab
	c["pinned"] = true
	c["present"] = true
	c["open"] = 0.0
	c["crust_amt"] = 1.0
	c["tip"] = true
	j = line.clamps.size()
	line.clamps.append(c)
	c["pos"] = _tip_at()
	node.position = c["pos"]

func _tip_at() -> Vector3:
	var g = line.game
	var t: Node3D = null
	if g.zboom != null and is_instance_valid(g.zboom) and g.zboom.tip != null:
		t = g.zboom.tip
	elif g.tip != null:
		t = g.tip
	if t == null or not t.is_inside_tree():
		return Vector3(0, 30, 0)
	return line.to_local(t.global_position)

## Where the tip comes down: out from the turret towards the slab, on the dig floor.
func spot() -> Vector3:
	var g = line.game
	var hp: Vector3 = g.head.global_position
	var to := Vector2(g.SC.x - hp.x, g.SC.z - hp.z)
	if to.length() < 0.1:
		to = Vector2(0, 1)
	to = to.normalized() * SPOT_OUT
	return Vector3(hp.x + to.x, SPOT_Y, hp.z + to.y)

## The boom's target, bent down towards the spot as far as it's come (main.gd's _update_boom).
func bend(t: Vector3) -> Vector3:
	if down <= 0.0:
		return t
	return t.lerp(spot(), ease(down, -1.8))

## Is this the tip clamp's fault, and is it time to swap it?
func _on() -> bool:
	return j >= 0 and line.fail_i == j and line.swap_due() and not line.burst

## The clamp job waits while the end hose hangs on the open joint with nobody taking its weight
## (line.gd's _joint_work asks, with the person at the joint). Says why.
func holds_job(p, at: int) -> bool:
	if at != j or line.job_kind == "":
		return false
	if not (line._step_name() in ["open", "clean", "kit", "close"]):
		return false
	if _hose_held:
		return false
	p.say("hose hand: take the hose's weight")
	return true

var _told := {}
var _hose_go_f := -10      # the frame the hose hand last walked the hose down (hose_cue)
var _hose_w_f := -10       # ...and last had its weight

## The hose hand's prompt while they're on the end hose (hose.gd asks first, so it isn't buried under
## "line trouble: hold off"). True when it drew one.
func hose_cue(p) -> bool:
	if not want:
		return false
	var f := Engine.get_process_frames()
	if line.game.autotest and not _told.has(down < 1.0):
		_told[down < 1.0] = true
		print("[autotest]   tip clamp: P%d on the hose gets \"%s\"" % [p.index, "walk the end hose down" if down < 1.0 else "take the end hose's weight / wait"])
	if down < 1.0:
		p.cue("action", "walk the end hose down with it · hold A", down, true)
		p.gold(not p.bot)
		if p.bot_hands() or p.action_held():
			_hose_go_f = f
			if not p.bot and not p.covering:
				_hose_p = p
		return true
	if line.job_kind != "" and line._step_name() in ["open", "clean", "kit", "close"]:
		p.cue("action", "take the end hose's weight · hold A", -1.0, true)
		p.gold(not p.bot)
		if p.bot_hands() or p.action_held():
			_hose_w_f = f
			if not p.bot and not p.covering:
				_hose_p = p
		return true
	p.say("end hose down: the clamp's being swapped")
	return true

func _fresh(frame: int) -> bool:
	return Engine.get_process_frames() - frame <= 2

func update(delta: float) -> void:
	if j < 0 or j >= line.clamps.size():
		return
	var g = line.game
	var crew = g.crew
	var pump_p = crew.crew.get("pump")
	var boom_p = crew.crew.get("boom")
	var hose_p = crew.crew.get("hose")
	# (a seat's step is done by itself when a bot has it, Macca's covering it, or a test run's --play
	# seat has it: bot_hands. The prompt still shows on a person's seat)
	var on_hose: bool = hose_p != null and not hose_p.bot and hose_p.busy == "hose"
	_hose_held = hose_p == null or (_fresh(_hose_w_f) if on_hose else hose_p.bot_hands())
	var c: Dictionary = line.clamps[j]
	if not _on() and line.fix_i != j:
		# Done (or nothing wrong): back up over the pour, and pay whoever's steps it took
		if want:
			want = false
			if g.autotest:
				print("[autotest]   tip clamp: swapped, boom back up (down took it to %.1f m)" % c["pos"].y)
			_pay()
			g.hud.toast("Boom back up over the pour. Pump op: restart at the panel", 2.0)
		down = move_toward(down, 0.0, delta / DOWN_T)
	else:
		if not want:
			# Step 1: the pump op stops the pump and radios it down
			if pump_p != null and not pump_p.bot_hands():
				pump_p.cue("action", "pump off · radio the boom down", -1.0, true)
				pump_p.gold(true)
				if pump_p.action_pressed():
					_call_down(pump_p)
			else:
				_radio_t += delta
				if _radio_t >= BOT_RADIO_T:
					_call_down(pump_p)
		elif down < 1.0:
			# Step 2: the boom op brings it down, as fast as the hose hand walks the hose down
			var boom_go: bool = boom_p == null or boom_p.bot_hands()
			if boom_p != null and not boom_p.bot:
				boom_p.cue("action", "BOOM DOWN to the ground · hold A", down, true)
				boom_p.gold(true)
				boom_go = boom_p.bot_hands() or boom_p.action_held()
				if boom_go and not boom_p.covering:
					_boom_p = boom_p
			var hose_go: bool = true
			if on_hose:
				hose_go = _fresh(_hose_go_f)
			elif hose_p != null and not hose_p.bot:
				hose_p.cue("action", "walk the end hose down with it · hold A", down, true)
				hose_p.gold(true)
				hose_go = hose_p.bot_hands() or hose_p.action_held()
				if hose_go and not hose_p.covering:
					_hose_p = hose_p
			if boom_go and hose_go:
				down = move_toward(down, 1.0, delta / DOWN_T)
			elif boom_go and not hose_go and fmod(line._knock_phase, 2.5) < delta:
				boom_p_bark(boom_p, "Waiting on the hose!")
		else:
			# Step 3: down. The clamp's swapped off the ground (line.gd); the hose hand takes
			# the end hose's weight while it's off
			if hose_p != null and not hose_p.bot and not on_hose and line.job_kind != "" and line._step_name() in ["open", "clean", "kit", "close"]:
				hose_p.cue("action", "take the end hose's weight · hold A", -1.0, true)
				hose_p.gold(true)
				_hose_held = hose_p.bot_hands() or hose_p.action_held()
				if _hose_held and not hose_p.covering:
					_hose_p = hose_p
	# The clamp rides on the tip
	c["pos"] = _tip_at()

func boom_p_bark(p, words: String) -> void:
	if p != null:
		p.bark(words, 1.2)

func _call_down(p) -> void:
	want = true
	if line.game.autotest:
		print("[autotest]   tip clamp: boom called down by %s" % (p.role if p != null else "-"))
	_radio_t = 0.0
	if line.pumping:
		line.pumping = false
		line.tripped = true
	line.game.hud.toast("Pump off. Boom coming down to change the tip clamp", 2.0)
	if p != null:
		p.bark("Boom down!", 1.2)
	line.game.sfx.hit("clank")

## Pay for the steps a person did that the swap needed (PAY RULE: nothing for watching).
func _pay() -> void:
	var serial: int = line._job_serial
	if serial == _served:
		return
	_served = serial
	var at: Vector3 = line.clamps[j]["pos"] + Vector3(0, 1.2, 0)
	if _boom_p != null and is_instance_valid(_boom_p):
		line.game.score.award(_boom_p, 10, "Boom down for the clamp", at)
	if _hose_p != null and is_instance_valid(_hose_p):
		line.game.score.award(_hose_p, 15, "Held the end hose", at)
	_boom_p = null
	_hose_p = null
