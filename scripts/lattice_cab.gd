## Riverlight's tower crane with a person in the cab (John, 29 Nov: "I want
## the crane to be in control and the dogman to make the calls").
##
## While the dogman's guiding a section in, the person in the cab drives the
## crane themselves: the stick slews left and right and runs the trolley out
## and in (left and right are the crane op's own, looking out along the jib),
## X hoists, A lowers, Y holds it to a creep. Nothing moves unless they move
## it. The dogman (a person or a bot) only makes the calls: each one shows as
## a big gold arrow on the hook and on the op's phone (cab_signal.gd), and it
## goes out on the radio.
##
## The crane's own driver still brings each section over from the laydown
## (nobody's calling that part), and takes the cab back if it's left idle
## with a call out, so the day never stalls. The person's own chibi is the
## leading hand's for as long as they're up there.
extends Node3D

const CabSignal := preload("res://scripts/cab_signal.gd")

const CAB_IDLE := 20.0       # s a call can go unanswered before the crane's own driver takes it back

var game
var climb
var cab = null               # the person in the cab
var active: bool:
	get: return climb != null and climb.active
var signal_fx
var _idle := 0.0
var _test_done := false

func setup(c) -> void:
	climb = c
	game = c.game
	signal_fx = CabSignal.new()
	add_child(signal_fx)
	signal_fx.setup_with(self, Callable(self, "call_now"), Callable(self, "hook"), Callable(self, "base"))
	signal_fx.lift = -(climb.SLING + climb.LS * 0.5)   # (on the hung section itself)

func take_cab(p) -> void:
	if p == null or p.bot:
		return
	cab = p
	_idle = 0.0
	if game.autotest:
		print("[autotest]   P%d (%s) takes the crane cab (Riverlight)" % [p.index, p.role])
	game.hud.toast("P%d's in the crane cab. Drive it on the dogman's calls: follow the gold arrow" % p.index, 3.0)

func leave_cab() -> void:
	var p = cab
	cab = null
	_idle = 0.0
	if p != null and is_instance_valid(p):
		if game.autotest:
			print("[autotest]   P%d leaves the crane cab (Riverlight)" % p.index)
		if p.covering:
			p.uncover()
			game.lead_hand.stop(p, true)

## The dogman's call the op should be following now ("" when there's none to show).
func call_now() -> String:
	if cab == null or not active or climb.stage != "guide":
		return ""
	return String(climb.call_now)

func hook() -> Vector3:
	return Vector3(climb.trolley_xz.x, climb.CRANE_H - climb.cable_len, climb.trolley_xz.y)

func base() -> Vector3:
	return Vector3(climb.MAST.x, 0.0, climb.MAST.z)

## Whether the op's driving the crane now (climb.gd asks before it lets its own driver act).
func driving() -> bool:
	return cab != null and is_instance_valid(cab) and active and climb.stage == "guide"

## What the op's holding: [the way the trolley goes (world x, z), hoist (+1) or lower (-1), slowly].
func drive(delta: float) -> Array:
	var m := Vector2.ZERO
	var up := false
	var down := false
	var slow := false
	var p = cab
	if p.has_meta("phone_stick") or p.has_meta("phone_held"):
		# (a phone: their thumb and buttons themselves, phones.gd keeps them here while the leading
		# hand has their chibi)
		m = p.get_meta("phone_stick", Vector2.ZERO)
		var held: Dictionary = p.get_meta("phone_held", {})
		up = held.has("X")
		down = held.has("A")
		slow = held.has("Y")
	elif p.ai:
		# (a test person: holds whatever the dogman's calling, as a good op would)
		match call_now():
			"SLEW LEFT": m = Vector2(-1, 0)
			"SLEW RIGHT": m = Vector2(1, 0)
			"TROLLEY OUT": m = Vector2(0, -1)
			"TROLLEY IN": m = Vector2(0, 1)
			"HOIST": up = true
			"LOWER": down = true
		slow = not climb._cmds.is_empty() and bool(climb._cmds[-1][3])
	else:
		# (a pad or the keyboard: their own hands, whatever the leading hand's doing with their chibi)
		m = Input.get_vector(p.prefix + "left", p.prefix + "right", p.prefix + "up", p.prefix + "down")
		up = Input.is_action_pressed(p.prefix + "alt")
		down = Input.is_action_pressed(p.prefix + "action")
		slow = Input.is_action_pressed(p.prefix + "slow")
	if m.length() < 0.4:
		m = Vector2.ZERO
	# One move at a time, as the calls are: slew, or trolley
	if absf(m.x) >= absf(m.y):
		m.y = 0.0
	else:
		m.x = 0.0
	var radial: Vector2 = (climb.trolley_xz - Vector2(climb.MAST.x, climb.MAST.z)).normalized()
	var right := Vector2(-radial.y, radial.x)      # (the driver's right, looking out the jib)
	var dir := (right * m.x + radial * -m.y).limit_length(1.0)
	var vert := (1.0 if up else 0.0) - (1.0 if down else 0.0)
	# An idle cab with a call out: the crane's own driver takes it back
	var wanted: bool = not call_now() in ["", "STOP", "EMERGENCY STOP", "DOG EVERYTHING"]
	if wanted and dir == Vector2.ZERO and vert == 0.0:
		_idle += delta
		if _idle > CAB_IDLE:
			game.hud.toast("No hands on the crane: its own driver's taken it back", 2.2)
			leave_cab()
	else:
		_idle = 0.0
	return [dir, vert, slow]

func update(t: float) -> void:
	# (dev: `--cab` puts the first person in the cab once the climb's on)
	if game.autotest and cab == null and not _test_done and active and OS.get_cmdline_user_args().has("--cab") and not game.crew.humans().is_empty():
		_test_done = true
		take_cab(game.crew.humans()[0])
	signal_fx.update(t)
	if cab != null and (not is_instance_valid(cab) or cab.bot):
		cab = null
