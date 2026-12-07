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

const CabRules := preload("res://scripts/cab_rules.gd")

const CabSignal := preload("res://scripts/cab_signal.gd")

const CabGauge := preload("res://scripts/cab_gauge.gd")
const CabHands := preload("res://scripts/cab_hands.gd")
const CabPark := preload("res://scripts/cab_park.gd")
const PARK_CABLE := 6.0      # m of rope out with the hook right up for the wind park
const PARK_R := 8.0          # m out from the mast with the trolley in
const PARK_HOIST := 4.0      # m/s: the empty hook on its way up
const PARK_TROLLEY := 1.6    # m/s more on the empty trolley, on top of the crane's working pace
const SECTION_T := 2.5       # t: a Liebherr 21 HC 290 tower section
const INCH_H := 0.5          # m over the legs: from here down it's inched in on the slow button
const CAB_IDLE := 20.0       # s a call can go unanswered before the crane's own driver takes it back

var game
var climb
var cab = null               # the person in the cab
var active: bool:
	get: return climb != null and climb.active
var signal_fx
var late := 0.0             # s of calls left unanswered this lift (climb.gd pays on it and clears it)
var gauge := CabGauge.new()   # the load gauge: take the weight, the wind, the readout
var _weighed := false      # this lift's weight's been taken
var _mm := 0.0             # mm to go on the call that's out (for the readout)
var _fast_t := 0.0         # s lowered onto the legs at full speed
var _fly_call := ""        # the dogman's call on the fly over from the laydown
var _fly_at := -1.0         # climb time fly() last ran
var park := CabPark.new()   # the wind park once the last section's landed (cab_park.gd)
var _park_call := ""
var _park_low := 0.0        # m of rope out when the park began: the hook's never sent lower than that
var _idle := 0.0
var _test_done := false

func setup(c) -> void:
	climb = c
	game = c.game
	signal_fx = CabSignal.new()
	add_child(signal_fx)
	signal_fx.setup_with(self, Callable(self, "call_now"), Callable(self, "hook"), Callable(self, "base"))
	signal_fx.how_fn = Callable(self, "how")
	signal_fx.read_fn = Callable(self, "readout")
	signal_fx.now_fn = Callable(self, "phone_now")
	signal_fx.lift = -(climb.SLING + climb.LS * 0.5)   # (on the hung section itself)

func take_cab(p) -> void:
	if p == null or p.bot:
		return
	cab = p
	_idle = 0.0
	park.reset()
	_park_call = ""
	# (a lift that's already off the ground when they get in: its weight's taken)
	_weighed = climb.load_state != "laydown" and not (climb.load_state == "lift" and climb._load_bottom() < game.work_y + 0.3)
	gauge.drop()
	if _weighed:
		gauge.hang(SECTION_T, _far())
	if game.autotest:
		print("[autotest]   P%d (%s) takes the crane cab (Riverlight)" % [p.index, p.role])
	game.hud.toast("P%d's in the crane cab. Drive it on the dogman's calls: follow the gold arrow" % p.index, 3.0)

func leave_cab() -> void:
	var p = cab
	cab = null
	_idle = 0.0
	if p != null and is_instance_valid(p):
		if p.tag != null:
			p.tag.visible = true
			p.refresh_tag()
		if game.autotest:
			print("[autotest]   P%d leaves the crane cab (Riverlight)" % p.index)
		if p.covering:
			p.uncover()
			game.lead_hand.stop(p, true)

## The dogman's call the op should be following now ("" when there's none to show).
func call_now() -> String:
	if cab == null or not active:
		return ""
	if climb.stage == "guide":
		return String(climb.call_now)
	if parking():
		return _park_call
	# (the fly over: the call fly() has out, while it's still being asked)
	return _fly_call if flying() and climb._t - _fly_at < 0.25 else ""

const GLYPHS := ["➡", "↘", "⬇", "↙", "⬅", "↖", "⬆", "↗"]

## For the op's phone: [the arrow, what to do] for a slew or trolley call, the way that call's
## arrow lies on the ring as the TV shows it ([] for the rest: cab_signal's own).
func how(call: String) -> Array:
	var dirs: Dictionary = climb.call_dirs()
	if call == "LOWER" and inching():
		return ["⬇", "Hold Y and A: inch it"]
	if not dirs.has(call):
		return []
	var s: Vector2 = climb.stick_of(dirs[call])
	var i := posmod(int(round(atan2(s.y, s.x) / (PI * 0.25))), 8)
	return [GLYPHS[i], "Stick this way"]

func hook() -> Vector3:
	return Vector3(climb.trolley_xz.x, climb.CRANE_H - climb.cable_len, climb.trolley_xz.y)

func base() -> Vector3:
	return Vector3(climb.MAST.x, 0.0, climb.MAST.z)

## Whether the load's in the last half metre over the legs.
func inching() -> bool:
	return driving() and climb._load_bottom() - climb.gap_bottom() < INCH_H

## The readout for the TV and the phone ("" with nobody in the cab).
func readout() -> String:
	if cab == null or not active:
		return ""
	return gauge.read(game, _weighed, radius(), absf(_mm) if call_now() != "" else 0.0)

func radius() -> float:
	return (climb.trolley_xz - Vector2(climb.MAST.x, climb.MAST.z)).length()

## The furthest out a section goes on its lift: the laydown, or where it lands.
func _far() -> float:
	var m := Vector2(climb.MAST.x, climb.MAST.z)
	return maxf((Vector2(climb.LAYDOWN.x, climb.LAYDOWN.z) - m).length(), (Vector2(climb.LAT_X, climb.RUNWAY_Z) - m).length())

## For the phone's crane pads: the numbers behind the readout.
func phone_now() -> Dictionary:
	var c := call_now()
	var d := {"move": "weight" if c == "TAKE THE WEIGHT" else ("micro" if inching() else "cab"), "live": 1,
		"weight": snappedf(gauge.weight if gauge.taking else gauge.load_t, 0.1), "wind": int(climb.wind_gust), "windMax": int(climb.WIND_STOP),
		"lm": snappedf(gauge.moment(_weighed, radius()), 0.01), "dist": int(_mm)}
	if gauge.taking and gauge.stage == 2:
		d["load"] = snappedf(gauge.weight / maxf(gauge.load_t, 0.01), 0.01)
	return d

## Where the op's sending the crane, whatever they're holding: [the way the trolley goes (world
## x, z, up to 1 long), hoist (+) or lower (-), slowly]. The crane goes where it's sent: the
## wrong way too (John, 7 Dec: "crane should have freedom of movement").
func _free() -> Array:
	var dirs: Dictionary = climb.call_dirs()
	var lv := CabHands.levers(cab)
	if not lv.is_empty() and not (game.autotest and OS.get_cmdline_user_args().has("--nophones")):
		# (the phone's two levers: slew and trolley on one, the hoist on the other, both at once if they like)
		var d: Vector2 = (dirs["SLEW RIGHT"] as Vector2) * float(lv[0]) + (dirs["TROLLEY OUT"] as Vector2) * float(lv[1])
		return [d.limit_length(1.0), float(lv[2]), bool(lv[3])]
	var h := _hands()
	return [dirs.get(h[0], Vector2.ZERO), (1.0 if h[1] else 0.0) - (1.0 if h[2] else 0.0), bool(h[3])]

## The load moment's cut-out on what they're asking for: hoist up and trolley out go slow from
## 90% and stop at 100% (cab_gauge.gd).
func _cut(dir: Vector2, vert: float) -> Array:
	var radial: Vector2 = climb.call_dirs()["TROLLEY OUT"]
	var out := maxf(0.0, dir.dot(radial))
	var k := gauge.cut(game, gauge.moment(_weighed, radius()), out > 0.05 or vert > 0.05)
	if k < 1.0:
		dir -= radial * out * (1.0 - k)
		vert = minf(vert, vert * k) if vert > 0.0 else vert
	return [dir, vert]

## Whether the op's driving the crane now (climb.gd asks before it lets its own driver act).
func driving() -> bool:
	return cab != null and is_instance_valid(cab) and active and climb.stage == "guide"

## What the op's hands are on: [the slew or trolley call their stick's pushed toward ("" for none),
## hoist held, lower held, slowly].
func _hands() -> Array:
	var m := Vector2.ZERO
	var key := ""
	var up := false
	var down := false
	var slow := false
	var p = cab
	if p.ai and game.autotest and OS.get_cmdline_user_args().has("--nophones"):
		# (a test person: holds whatever the dogman's calling, as a good op would. Only ever in a
		# test run: a phone's person is `ai` too, and nothing may hold the crane for them)
		var c := call_now()
		key = c if climb.call_dirs().has(c) else ""
		up = c in ["HOIST", "HOOK UP"] or gauge.wants_up()
		down = c == "LOWER"
		slow = c == "SLEW BRAKE OFF" or (climb.stage == "guide" and not climb._cmds.is_empty() and bool(climb._cmds[-1][3])) or inching()
		if c == "HOLD IT":
			up = false
	elif p.ai:
		# (a phone: their thumb and buttons themselves, phones.gd keeps them here while a
		# trade-mate has their chibi)
		m = p.get_meta("phone_stick", Vector2.ZERO)
		var held: Dictionary = p.get_meta("phone_held", {})
		up = held.has("X")
		down = held.has("A")
		slow = held.has("Y")
	else:
		# (a pad or the keyboard: their own hands, whoever's working their chibi)
		m = Input.get_vector(p.prefix + "left", p.prefix + "right", p.prefix + "up", p.prefix + "down")
		up = Input.is_action_pressed(p.prefix + "alt")
		down = Input.is_action_pressed(p.prefix + "action")
		slow = Input.is_action_pressed(p.prefix + "slow")
	# The dogman's old stick: push toward a call's arrow on the ring under the load, as it is on
	# the screen, and the crane goes that way (one move at a time, as the calls are)
	if m.length() >= 0.4:
		key = climb.pick_call(m)
	return [key, up, down, slow]

## An idle cab with a call out: the crane's own driver takes it back, so the climb never stalls.
func _seen(working: bool, delta: float) -> void:
	if working:
		_idle = 0.0
		return
	CabRules.nudge(game, cab, _idle, _idle + delta)
	_idle += delta
	late += delta
	if _idle > CAB_IDLE:
		game.hud.toast("No hands on the crane: its own driver's taken it back", 2.2)
		leave_cab()

## The section's landed: the crane op's pay for the lift, graded.
func pay(knocks: int) -> void:
	CabRules.pay(game, cab, hook() + Vector3(0, 2.0, 0), late, knocks, gauge.notes())
	late = 0.0
	_weighed = false
	_fast_t = 0.0
	gauge.drop()

## Landing it (the guide stage): [the way the trolley goes (world x, z), hoist (+1) or lower (-1), slowly].
func drive(delta: float) -> Array:
	var f := _free()
	var dir: Vector2 = f[0]
	var vert: float = f[1]
	var h := [0, 0, 0, f[2]]
	var wanted: bool = not call_now() in ["", "STOP", "EMERGENCY STOP", "DOG EVERYTHING"]
	_seen(not wanted or dir != Vector2.ZERO or vert != 0.0, delta)
	gauge.wind(game, cab, CabRules.gusting(game))
	_mm = (absf(climb._load_bottom() - climb.gap_bottom()) if call_now() in ["HOIST", "LOWER"] else (Vector2(climb.LAT_X, climb.RUNWAY_Z) - climb.trolley_xz).length()) * 1000.0
	# (the last half metre onto the legs is inched: at full speed it's marked on the lift)
	if vert < 0.0 and not h[3] and inching():
		_fast_t += delta
		if _fast_t > 0.5 and _fast_t - delta <= 0.5:
			gauge.note("CAME DOWN FAST")
			game.hud.toast("Inch it onto the legs: hold Y with A for the last half metre", 2.4)
	var lim := _cut(dir, vert)
	return [lim[0], lim[1], h[3]]

## Whether the fly over from the laydown is the op's (climb.gd asks before its own driver flies it).
func flying() -> bool:
	# (and the next section, fetched from the laydown while the riggers bolt this one up)
	return cab != null and is_instance_valid(cab) and active and (climb.stage in ["fly", "jack"] or (climb.stage in ["pin", "seat"] and climb._early_fly))

## The fly over from the laydown, the op's too: the dogman calls it one move at a time (hoist it
## clear, slew, trolley, then down to height) and the crane only goes while the op holds that call.
## `to`: from the trolley to where the dogman takes it over (m); `err`: how far under its flying
## height the load is (m); `lifting`: still coming straight up off the laydown.
## Returns [the way the trolley goes, hoist (+1) or lower (-1)].
func fly(to: Vector2, err: float, lifting: bool, delta: float) -> Array:
	var dirs: Dictionary = climb.call_dirs()
	var want := ""
	if lifting and not _weighed:
		# (first the weight: the slings come tight and the dogger checks them before it leaves the ground)
		if not gauge.taking:
			gauge.start(SECTION_T, _far())
		want = gauge.asking()
	elif lifting:
		want = "HOIST"
	elif to.length() > 0.45:
		# (the same call till that move's done, then the next biggest)
		if dirs.has(_fly_call) and to.dot(dirs[_fly_call]) > 0.3:
			want = _fly_call
		else:
			var best := 0.0
			for k in dirs:
				var d: float = to.dot(dirs[k])
				if d > best:
					best = d
					want = k
	elif absf(err) > 0.3:
		want = "HOIST" if err > 0.0 else "LOWER"
	if want != _fly_call:
		_fly_call = want
		if want != "":
			game.sfx.hit("radio")
			if climb.RADIO.has(want):
				game.sfx.say(climb.RADIO[want])
			game.hud.toast("RADIO · %s" % String(climb.RADIO.get(want, want)).to_upper().trim_suffix("…").trim_suffix("."), 1.6)
	_fly_at = climb._t
	if want == "":
		_mm = 0.0
		return [Vector2.ZERO, 0.0]
	var f := _free()
	var dir: Vector2 = f[0]
	var vert: float = f[1]
	if gauge.taking:
		# (the slack, the sling check, the weight: all on the hoist, and nothing leaves the ground yet)
		_mm = 0.0
		_seen(gauge.working(vert > 0.1), delta)
		if gauge.take(game, cab, vert > 0.1, hook(), delta):
			_weighed = true
		return [Vector2.ZERO, 0.0]
	gauge.wind(game, cab, CabRules.gusting(game))
	# The crane goes where they send it. On the call it eases in as it gets there; off it, it
	# just goes (and the dogger calls it back)
	var along := 0.0
	if dirs.has(want):
		along = dir.dot(dirs[want])
		_mm = to.dot(dirs[want]) * 1000.0
		if along > 0.0:
			dir *= clampf(to.dot(dirs[want]) / 3.0, 0.2, 1.0)
	else:
		along = vert if want == "HOIST" else -vert
		_mm = 0.0 if lifting else absf(err) * 1000.0
		if along > 0.0 and not lifting:
			vert *= clampf(absf(err) * 0.6, 0.15, 1.0)
	_seen(along > 0.3, delta)
	var lim := _cut(dir, vert)
	return lim

## Whether the crane's the op's to park for the wind: the last section's landed and the hook's
## empty, while the riggers bolt it up (climb.gd asks before its own driver parks it).
func parking() -> bool:
	return cab != null and is_instance_valid(cab) and active and climb.load == null and climb.sections_left <= 1 and climb.stage in ["pin", "seat"] and not park.parked()

## Parked, brake off: the jib's going round with the wind.
func vaning() -> bool:
	return cab != null and active and park.parked()

## The wind park, the op's own (cab_park.gd): hook up, trolley in, slew brake off.
## Returns [the way the trolley goes, hoist (+1) or lower (-1)].
func park_step(delta: float) -> Array:
	var f := _free()
	var pads: bool = bool(cab.get_meta("pads_crane", false))
	var e_up: float = climb.cable_len - PARK_CABLE
	var e_in: float = radius() - PARK_R
	if park.stage == 0:
		_park_low = climb.cable_len
		_idle = 0.0
	_park_call = park.step(game, cab, e_up, e_in, bool(f[2]) and not pads, hook(), delta)
	_mm = (maxf(e_up, 0.0) if _park_call == "HOOK UP" else (maxf(e_in, 0.0) if _park_call == "TROLLEY IN" else 0.0)) * 1000.0
	if not park.on():
		return [Vector2.ZERO, 0.0]
	var dir: Vector2 = f[0]
	var vert: float = f[1]
	# (the day's end waits on the park while their hands are on it; a cab gone quiet's taken back)
	_seen(dir != Vector2.ZERO or vert != 0.0 or bool(f[2]), delta)
	if cab == null:
		return [Vector2.ZERO, 0.0]
	# (the empty hook runs up quickly, easing in as it gets there so it can be stopped on the mark)
	if vert > 0.0:
		vert *= clampf(e_up * 0.6, 0.15, 1.0) if e_up > 0.0 else 0.0
	climb.cable_len = clampf(climb.cable_len - vert * PARK_HOIST * delta, 4.0, maxf(_park_low, 4.0))
	vert = 0.0
	var inward: Vector2 = climb.call_dirs()["TROLLEY IN"]
	if dir.dot(inward) > 0.0 and e_in < 3.0:
		dir *= clampf(e_in / 3.0, 0.0, 1.0)
	# (an empty trolley runs in at twice a loaded one's pace: the park's a quick job)
	climb.trolley_xz += dir * PARK_TROLLEY * delta
	return [dir, vert]

## The free jib comes round to the wind, the trolley where it was left.
func vane(delta: float) -> void:
	var m := Vector2(climb.MAST.x, climb.MAST.z)
	var rel: Vector2 = climb.trolley_xz - m
	climb.trolley_xz = m + Vector2.from_angle(park.vane(rel.angle(), climb.wind_dir.angle(), delta)) * rel.length()

func update(t: float) -> void:
	# (dev: `--cab` puts the first person in the cab once the climb's on)
	if game.autotest and cab == null and not _test_done and active and OS.get_cmdline_user_args().has("--cab") and not game.crew.humans().is_empty():
		_test_done = true
		take_cab(game.crew.humans()[0])
	signal_fx.update(t)
	if cab != null and (not is_instance_valid(cab) or cab.bot):
		cab = null
	if cab != null and not active:
		leave_cab()   # (the climb's done: down out of the cab and back on their own job for the pour)
	if cab != null and cab.tag != null:
		# (they're up in the cab: no "P1" tag over the chibi their trade-mate's working for them. The
		# critique saw it float over a parked chibi on the deck)
		cab.tag.visible = false
		cab.ring.visible = false
