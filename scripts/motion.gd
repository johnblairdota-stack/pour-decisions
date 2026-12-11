## Real moves instead of plain "press A" (the Motion Kit, thread "Rethink every
## press-A action", canvas https://claude.ai/artifact/S6YVT33DfscLn27VW95cQN).
## John picked thumb moves on the phone pad and right-stick moves on a gamepad
## (30 Nov 2026). No tilt: the game has to work on every phone with no setup.
##
##   STRIKE  hammer blows (pins, wedges, knock the pipe, knock the grout off).
##           Pad: flick the right stick up then down. Phone: tap or flick down
##           on the pin. A ring closes after each blow; hit once it has closed
##           (gold) for a clean blow, rush it and the blow glances.
##   TWIST   nuts, bolts, clamps, shackle pins. Pad: circle the right stick,
##           clockwise to do up, anticlockwise to undo. Phone: circle a thumb.
##   STEADY  the poker: push the right stick down and hold it still while the
##           bubbles come; let it come back up to lift. Phone: hold the pad.
##   PULL    the screed board, the broom: hold the right stick pulled back.
##           Phone: drag down on the pad and keep your thumb there.
##   SWEEP   the bull float: work the right stick up and down, push out and
##           draw back. Phone: swipe up and down on the pad.
##   CLIP    an R-clip, in two parts like the real thing: push its straight leg
##           through the hole in the pin, then snap the loop over. Pad: hold the
##           right stick right till it's through, then flick it down. Phone:
##           slide the clip across through the pin, then flick down.
##   PUMP    a hand pump (the climbing frame's jack): full strokes. Pad: right
##           stick up, then down, is one stroke. Phone: swipe up and down.
##   PUSH    shove it and keep it going (roll the section in). Pad: hold the
##           right stick forward. Phone: drag up and keep your thumb there.
##   STAB    one push (the podger into the holes). Pad: flick the right stick
##           forward. Phone: flick up.
##   TORQUE  the hydraulic torque wrench on a tower bolt: hold while its pump
##           runs, let go when the dial's in the green. Pad: hold the right
##           stick back. Phone: hold your thumb on the dial, lift it off.
##   HAUL    a rope, hand over hand (tag lines, the pin sets, a pipe up the
##           rope, the old pipe down). Pad: L2, R2, L2, R2... Phone: pull down
##           on one half of the pad, then the other, in turn.
##   SHOVEL  a shovelful: dig in, then throw it up and over. Pad: right stick
##           down (dig), then up (throw). Phone: drag down, then flick up.
##   WAVE    side to side: waving a truck back, playing the hose across the
##           hopper. Pad: work the right stick left and right. Phone: swipe
##           side to side and keep it going.
##   LIFT    the slump cone, slow and steady straight up. Pad: right stick
##           half forward (all the way is too fast). Phone: drag up, keeping
##           your thumb in the gold band as it rises.
##   PINCH   a pipe clamp closed round the joint. Pad: squeeze L2 and R2
##           together. Phone: two thumbs pinched together.
##   CHAIR   a bar chair under the mesh, two hands: one holds the mesh up, the
##           other slides the chair in. Pad: hold L2, right stick left. Phone:
##           left thumb holds, right thumb slides left.
##   SHOVE   rolling something heavy: short shoves in a rhythm; stop and it
##           stops. Pad: flick the right stick forward, again and again.
##           Phone: flick up, again and again.
##   SWING   a big hammer: draw it back, let it go in the gold. Pad: hold the
##           right stick back (down) to draw it, let go to swing. Phone: hold
##           your thumb on the hammer, lift it off to swing.
##
## Plain A (or the phone's SIMPLE switch) still works everywhere at today's
## speed, so keyboards and anyone who'd rather press A are never stuck or paid
## less. Moves are a bit quicker and earn the gold; spamming them is not.
## PAY RULE: nothing here pays. Jobs pay when they finish, as before.
##
## A job that read `if p.action_held(): prog += delta / t` now reads
## `prog += Motion.work(p, kind, delta, t)`; a job that read
## `if p.action_pressed():` reads `var k := Motion.hit(p, kind)` / `if k > 0.0:`.
extends RefCounted
class_name Motion

const STRIKE := "strike"
const TWIST := "twist"
const STEADY := "steady"
const PULL := "pull"
const SWEEP := "sweep"
const CLIP := "clip"
const PUMP := "pump"
const PUSH := "push"
const STAB := "stab"
const SWING := "swing"
const TORQUE := "torque"
const HAUL := "haul"
const SHOVEL := "shovel"
const WAVE := "wave"
const LIFT := "lift"
const PINCH := "pinch"
const CHAIR := "chair"
const SHOVE := "shove"
const LEVER := "lever"     # a podger in the offset holes, rocked to drift them into line
const LEVER_T := 0.3       # s: a phone's lever lasts this long between its pings
const PUMP_WORK := 0.35     # s of held-A work one full stroke is worth (rodding, a pump handle)
const SHOVE_GAP := 0.25     # s: shoves faster than this are just flapping
const CHAIR_T := 0.9        # s of right stick held left to slide a bar chair in
const SCOOP_GAP := 0.45     # s: shovelfuls faster than this are just flapping
const HAUL_WORK := 0.4      # s of held-A work one hand over hand is worth
const HAUL_MAX := 4.0       # hands a second that count (faster is just flapping)
const HAND_GAP := 1.5       # s: after a rest either hand can start again
const CLIP_THREAD_T := 0.3  # s of right stick held right to push an R-clip's leg through
const PHONE_ON_T := 0.45    # s: a phone's "still on the pad" lasts this long between its pings
const SWING_T := 0.45       # s: the float keeps working this long after the stick last moved

const RING_T := 0.42        # s: the ring closes this long after a blow
const CLEAN := 1.35         # a clean blow, against a plain A press (1.0)
const GLANCE := 0.45        # a rushed one
const STRIKE_WORK := 0.65   # s of held-A work one clean blow is worth on a hold job
const TURN_WORK := 0.6      # s of held-A work one full turn is worth
const MAX_TURNS := 2.5      # turns a second that count (faster is just spinning)
const FLICK_T := 0.3        # s: up then down within this is one blow
const STICK_ON := 0.55      # stick past this counts

## Per person: {frame, prev, up_t, last_hit, hits [quality], turn, ang, phone_hits, phone_turn, ask, ask_frame, dir}
static var _st := {}

## Which move a job's verb is (or "" for a plain button job). The real-site
## rule: if it's a button on site it's a button here; if it's a move, it's a move.
static func kind_for(verb: String) -> String:
	var v := verb.to_lower()
	if v.contains("check"):
		return ""
	for w in ["haul", "send a pipe", "lower old pipe", "slack"]:
		if v.contains(w):
			return HAUL
	for w in ["pin", "wedge", "knock", "podger", "drive", "tap"]:
		if v.contains(w):
			return STRIKE
	# (before TWIST, whose "clamp" would catch it: a clamp going on is pinched shut)
	if v.contains("fit clamp"):
		return PINCH
	for w in ["nut", "bolt", "clamp", "shackle", "unbolt"]:
		if v.contains(w):
			return TWIST
	if v.contains("chair"):
		return CHAIR
	for w in ["feet", "seat the", "fit ", "stand the pipe"]:
		if v.contains(w):
			return PUSH
	for w in ["sling", "hook"]:
		if v.contains(w):
			return CLIP
	return ""

## Turning which way: -1 undoes (anticlockwise), 1 does up.
static func dir_for(verb: String) -> int:
	var v := verb.to_lower()
	for w in ["undo", "unbolt", "unshackle", "unsling", "unhook", "open", "off"]:
		if v.contains(w):
			return -1
	return 1

static func _s(p) -> Dictionary:
	var id: int = p.get_instance_id()
	if not _st.has(id):
		_st[id] = {"frame": -1, "prev": Vector2.ZERO, "up_t": -10.0, "last_hit": -10.0, "hits": [], "turn": 0.0, "ang": INF,
			"phone_hits": [], "phone_turn": 0.0, "ask": "", "ask_frame": -10, "dir": 1, "ring": 1.0, "moved": -10.0, "bank": 0.0, "rs": Vector2.ZERO, "swing": -10.0, "phone_on": -10.0,
			"t": -1.0, "thread": 0.0, "snap": false, "strokes": 0, "phone_strokes": 0, "stroke_up": false, "stabs": 0, "phone_stabs": 0, "hands": 0, "phone_hands": 0, "hand": 0, "trig": Vector2.ZERO, "last_hand": -10.0, "hand_t": -10.0, "lever": 0.0, "lever_t": -10.0, "scoops": 0, "phone_scoops": 0, "dig": false, "last_scoop": -10.0, "flipped": false,
			"shoves": 0, "phone_shoves": 0, "last_shove": -10.0, "pinch": 0.0, "pinch_t": -10.0, "slide": 0.0, "fast": false}
	return _st[id]

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

## The gamepad behind this person, -1 when it's a keyboard, a phone or a bot.
static func pad_of(p) -> int:
	if p.bot or p.ai or p.remote_id > 0 or not String(p.prefix).begins_with("p"):
		return -1
	var dev := String(p.prefix).substr(1, 1).to_int() - 1
	return dev if Input.get_connected_joypads().has(dev) else -1

static func right_stick(p) -> Vector2:
	var dev := pad_of(p)
	if dev < 0:
		return Vector2.ZERO
	return Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))

## Read this frame's moves once (the stick and anything the phone sent).
static func _sample(p, kind: String) -> Dictionary:
	var s := _s(p)
	var f := Engine.get_process_frames()
	if s["frame"] == f:
		return s
	s["frame"] = f
	s["hits"] = s["phone_hits"]
	s["phone_hits"] = []
	s["turn"] = s["phone_turn"]
	s["phone_turn"] = 0.0
	s["strokes"] = s["phone_strokes"]
	s["phone_strokes"] = 0
	s["stabs"] = s["phone_stabs"]
	s["phone_stabs"] = 0
	s["hands"] = s["phone_hands"]
	s["phone_hands"] = 0
	s["scoops"] = s["phone_scoops"]
	s["phone_scoops"] = 0
	s["shoves"] = s["phone_shoves"]
	s["phone_shoves"] = 0
	var t := _now()
	var rs := right_stick(p)
	var dev := pad_of(p)
	if dev >= 0:
		# STRIKE: up (wind up), then down (the blow) inside FLICK_T
		if rs.y < -STICK_ON:
			s["up_t"] = t
		if rs.y > STICK_ON and (s["prev"] as Vector2).y <= STICK_ON and t - float(s["up_t"]) < FLICK_T:
			s["hits"].append(1.0 if t - float(s["last_hit"]) >= RING_T else 0.0)
			s["up_t"] = -10.0
		# TWIST: the angle the stick swept round, while it's pushed out
		if rs.length() > STICK_ON:
			var a := rs.angle()
			if s["ang"] != INF:
				var da := wrapf(a - float(s["ang"]), -PI, PI)
				s["turn"] = float(s["turn"]) + da
				# (a quarter turn the wrong way on a nut being asked for is a botch, as on the phone)
				if String(s["ask"]) == TWIST and f - int(s["ask_frame"]) <= 2:
					s["wrong"] = maxf(0.0, float(s.get("wrong", 0.0)) - da * float(s["dir"]))
					if float(s["wrong"]) > PI / 2.0:
						s["wrong"] = 0.0
						WorkPace.botch(p, "WRONG WAY")
			s["ang"] = a
		else:
			s["ang"] = INF
		# CLIP: held right pushes the leg through; once it's through, down snaps it over
		var dt := clampf(t - float(s["t"]), 0.0, 0.1) if float(s["t"]) > 0.0 else 0.0
		# (taking one off (dir -1): flick it up off the pin first, then hold left to draw the leg out)
		if int(s["dir"]) < 0 and rs.y < -STICK_ON:
			s["flipped"] = true
		if (rs.x > STICK_ON if int(s["dir"]) >= 0 else (rs.x < -STICK_ON and bool(s["flipped"]))) and absf(rs.y) < STICK_ON:
			s["thread"] = minf(1.0, float(s["thread"]) + dt / CLIP_THREAD_T)
		if rs.y > STICK_ON and (s["prev"] as Vector2).y <= STICK_ON and float(s["thread"]) >= 1.0:
			s["snap"] = true
		# PUMP: up, then down, is one stroke of the handle
		if rs.y < -STICK_ON:
			s["stroke_up"] = true
		elif rs.y > STICK_ON and bool(s["stroke_up"]):
			s["stroke_up"] = false
			s["strokes"] = int(s["strokes"]) + 1
		# SHOVEL: down (dig in), then up (throw) is one shovelful
		if rs.y > STICK_ON:
			s["dig"] = true
		elif rs.y < -STICK_ON and bool(s["dig"]):
			s["dig"] = false
			s["scoops"] = int(s["scoops"]) + 1
		# HAUL: the triggers in turn, L2 then R2 (the same one twice is the same hand)
		var tr := Vector2(Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT))
		var was_tr: Vector2 = s["trig"]
		for side in [-1, 1]:
			var now_v: float = tr.x if side < 0 else tr.y
			var was_v: float = was_tr.x if side < 0 else was_tr.y
			if now_v > 0.6 and was_v <= 0.6 and (int(s["hand"]) != side or t - float(s["hand_t"]) > HAND_GAP):
				s["hand"] = side
				s["hand_t"] = t
				s["hands"] = int(s["hands"]) + 1
		s["trig"] = tr
		# STAB, SHOVE: the stick flicked forward
		if rs.y < -STICK_ON and (s["prev"] as Vector2).y >= -STICK_ON:
			s["stabs"] = int(s["stabs"]) + 1
			s["shoves"] = int(s["shoves"]) + 1
		# PINCH: both triggers squeezed (the clamp closes as far as the lighter one)
		if minf(tr.x, tr.y) > 0.05:
			s["pinch"] = clampf(minf(tr.x, tr.y) / 0.9, 0.0, 1.0)
			s["pinch_t"] = t
		# CHAIR: L2 holds the mesh up; the right stick held left slides the chair in under it
		if tr.x > 0.5 and rs.x < -STICK_ON:
			s["slide"] = minf(1.0, float(s["slide"]) + dt / CHAIR_T)
		# SWEEP: the stick on the move, out of the middle
		if rs.length() > 0.3 and rs.distance_to(s["prev"]) > 0.04:
			s["swing"] = t
		s["prev"] = rs
	s["rs"] = rs
	s["t"] = t
	if not (s["hits"] as Array).is_empty():
		s["last_hit"] = t
	if not (s["hits"] as Array).is_empty() or absf(float(s["turn"])) > 0.001 or rs.length() > STICK_ON or int(s["strokes"]) > 0 or int(s["stabs"]) > 0 or int(s["hands"]) > 0 or int(s["scoops"]) > 0 or int(s["shoves"]) > 0:
		s["moved"] = t
	s["ring"] = clampf((t - float(s["last_hit"])) / RING_T, 0.0, 1.0)
	return s

## A phone's move pad: `g strike 1` (clean) / `g strike 0` (rushed), `g twist <radians>`.
static func phone_event(p, kind: String, value: float) -> void:
	var s := _s(p)
	if kind == STRIKE:
		(s["phone_hits"] as Array).append(clampf(value, 0.0, 1.0))
	elif kind == TWIST:
		s["phone_turn"] = float(s["phone_turn"]) + clampf(value, -PI, PI)
	elif kind == CLIP:
		# (`g clip 0..1`: how far the leg's through; `g clip 2`: the loop snapped over)
		if value >= 2.0:
			s["snap"] = float(s["thread"]) >= 1.0
		else:
			s["thread"] = maxf(float(s["thread"]), clampf(value, 0.0, 1.0))
		s["moved"] = _now()
	elif kind == PUMP:
		s["phone_strokes"] = int(s["phone_strokes"]) + 1
		s["moved"] = _now()
	elif kind == HAUL:
		# (`g haul -1|1`: a pull down on the left or right half of the pad; the same side
		# twice is the same hand)
		var side := -1 if value < 0.0 else 1
		if int(s["hand"]) != side or _now() - float(s["hand_t"]) > HAND_GAP:
			s["hand"] = side
			s["hand_t"] = _now()
			s["phone_hands"] = int(s["phone_hands"]) + 1
		s["moved"] = _now()
	elif kind == SHOVE:
		s["phone_shoves"] = int(s["phone_shoves"]) + 1
		s["moved"] = _now()
	elif kind == PINCH:
		# (`g pinch 0..1`: how far two thumbs have closed the clamp)
		s["pinch"] = clampf(value, 0.0, 1.0)
		s["pinch_t"] = _now()
		s["moved"] = _now()
	elif kind == CHAIR:
		# (`g chair 0..1`: how far the right thumb's slid the chair in; the page only
		# sends it while the left thumb's holding the mesh up)
		s["slide"] = maxf(float(s["slide"]), clampf(value, 0.0, 1.0))
		s["moved"] = _now()
	elif kind == SHOVEL:
		s["phone_scoops"] = int(s["phone_scoops"]) + 1
		s["moved"] = _now()
	elif kind == STAB:
		s["phone_stabs"] = int(s["phone_stabs"]) + 1
		s["moved"] = _now()
	elif kind == LEVER:
		# (`g lever -1..1`: the podger's handle rocked; the stick's sign, so up is negative)
		s["lever"] = clampf(value, -1.0, 1.0)
		s["lever_t"] = _now()
		s["moved"] = _now()
	elif kind == "on":
		# (a thumb on the pad doing the move: the phone says so every 0.2 s while it lasts)
		s["phone_on"] = _now() if value > 0.0 else -10.0

## The job wants this move from `p` this frame: the phone shows its move pad
## and the TV prompt says the move. Call it next to the job's p.cue(...).
static func ask(p, kind: String, dir := 1) -> void:
	if kind == "":
		return
	var s := _s(p)
	s["ask"] = kind
	s["dir"] = dir
	s["ask_frame"] = Engine.get_process_frames()
	MoveLog.asked(p, kind, dir)   # (the playtest log: move_log.gd)

## The move being asked of `p` right now ("" for none): phones.gd puts it on the phone.
static func asked(p) -> Dictionary:
	var s := _s(p)
	if Engine.get_process_frames() - int(s["ask_frame"]) > 2 or p.bot:
		return {}
	return {"move": s["ask"], "dir": s["dir"]}

## Is the strike ring closed (the moment for a clean blow)? For p.gold().
static func ring_closed(p) -> bool:
	return float(_sample(p, STRIKE)["ring"]) >= 1.0

## A press-type job (knock the pipe, knock the grout): 0 when nothing happened
## this frame, 1 for a plain A press, more for a clean blow, less for a rushed one.
static func hit(p, kind := STRIKE) -> float:
	var s := _sample(p, kind)
	var k := 0.0
	for q in s["hits"]:
		k = maxf(k, CLEAN if float(q) >= 1.0 else GLANCE)
	if p.action_pressed():
		k = maxf(k, 1.0)
	if k > 0.0:
		_woke(p)
	return k

## A hold-type job: how far `p` got it this frame, as a share of a job that
## takes `t` seconds of held A. Bots (and a covered person) work at their tier's pace.
## `turn_k` scales a twist's turns: a quarter-turn lever (ball valve) passes QUARTER so a
## quarter of a turn does the job.
static func work(p, kind: String, delta: float, t: float, turn_k := 1.0) -> float:
	t = maxf(0.05, t)
	var held: bool = p.action_held()
	if p.bot_hands():
		return delta / t * (clampf(p.pace, 0.85, 1.0) if p.bot else 1.0) * WorkPace.rain_k() if held else 0.0
	var s := _sample(p, kind)
	var got := 0.0
	if kind == STRIKE:
		for q in s["hits"]:
			got += STRIKE_WORK * (1.0 if float(q) >= 1.0 else GLANCE / CLEAN)
	elif kind == HAUL:
		# (hand over hand: each hand's a pull of rope; flapping faster than HAUL_MAX doesn't count)
		for i in int(s["hands"]):
			var tn := _now()
			if tn - float(s["last_hand"]) >= 1.0 / HAUL_MAX:
				s["last_hand"] = tn
				got += HAUL_WORK
	elif kind == TWIST:
		# (a phone's turns come in bursts, so what's over the cap this frame is
		# banked for the next ones, up to a turn)
		var turns: float = float(s["turn"]) / TAU * float(s["dir"]) + float(s["bank"])
		var use := clampf(turns, 0.0, MAX_TURNS * delta)
		s["bank"] = clampf(turns - use, 0.0, 1.0)
		got += use * TURN_WORK * turn_k
	elif kind == PUMP:
		got += strokes(p) * PUMP_WORK
	elif kind == CLIP:
		# (a sling hook or an R-clip as one job: the leg going through is most of it,
		# the snap of the latch finishes it)
		var cm := clip(p)
		var seen: float = float(s.get("thread_seen", 0.0))
		if float(cm["thread"]) > seen:
			got += (float(cm["thread"]) - seen) * 0.8 * t
			s["thread_seen"] = float(cm["thread"])
		if cm["snap"] or (int(s["dir"]) < 0 and float(cm["thread"]) >= 1.0):
			got += t
			clip_reset(p)
			s["thread_seen"] = 0.0
	elif kind in [PUSH, PULL, STEADY, SWEEP, WAVE, LIFT] and not held and Motion.held(p, kind):
		got += delta
	if got > 0.0:
		_woke(p)
	# (plain A: today's speed, never less)
	if held:
		got += delta
	# (heavy rain slows everyone; a move done before today goes quicker: work_pace.gd)
	var share := got / t * WorkPace.rain_k() * WorkPace.repeat_k(p, kind)
	WorkPace.worked(p, kind, share)
	return share

## Is `p` in the middle of a move (the stick out, or the phone pad going)? A
## job that eases back when A's let go waits while they're still turning.
static func busy(p) -> bool:
	return _now() - float(_sample(p, "")["moved"]) < 0.35

## A job that's a hold (the poker in, the board down, the float working):
## true while A's held, or the move's going on the stick or the phone's pad.
static func held(p, kind: String) -> bool:
	if p.action_held():
		return true
	if p.bot_hands():
		return false
	var s := _sample(p, kind)
	var t := _now()
	var on: bool = t - float(s["phone_on"]) < PHONE_ON_T
	var rs: Vector2 = s["rs"]
	match kind:
		STEADY, PULL, SWING, TORQUE:
			on = on or rs.y > STICK_ON
		PUSH:
			on = on or rs.y < -STICK_ON
		LIFT:
			# (half forward lifts; shoved all the way it's a jerked cone: it waits till you ease off)
			var was_fast: bool = s["fast"]
			s["fast"] = rs.y < -0.92
			if bool(s["fast"]) and not was_fast and pad_of(p) >= 0:
				WorkPace.botch(p, "TOO FAST")   # (a jerked cone)
			on = on or (rs.y < -0.25 and not bool(s["fast"]))
		CHAIR:
			# (the mesh held up: the phone's left thumb, or L2)
			on = on or (pad_of(p) >= 0 and float((s["trig"] as Vector2).x) > 0.5)
		SWEEP, WAVE:
			on = on or t - float(s["swing"]) < SWING_T
	if on:
		_woke(p)
	return on

## Where the right stick has the float's blade, -1 (drawn back) .. 1 (pushed
## out); 0 with no stick. A phone's swipe is drawn on the phone instead.
static func reach(p) -> float:
	return -float((_sample(p, SWEEP)["rs"] as Vector2).y) if pad_of(p) >= 0 else 0.0

## Full strokes of a hand pump this frame (the stick or the phone's swipes).
static func strokes(p) -> int:
	var n := int(_sample(p, PUMP)["strokes"])
	if n > 0:
		_woke(p)
	return n

## Shoves this frame (rolling something heavy), at most one per SHOVE_GAP.
static func shoves(p) -> int:
	var s := _sample(p, SHOVE)
	var n := int(s["shoves"])
	if n <= 0 or _now() - float(s["last_shove"]) < SHOVE_GAP:
		return 0
	s["last_shove"] = _now()
	_woke(p)
	return 1

## How far two thumbs (or L2 + R2) have closed a clamp, 0..1. It springs back
## open when they let go.
static func pinch(p) -> float:
	var s := _sample(p, PINCH)
	if _now() - float(s["pinch_t"]) > 0.5:
		return 0.0
	if float(s["pinch"]) > 0.0:
		_woke(p)
	return float(s["pinch"])

## How far the bar chair's slid in under the mesh, 0..1 (CHAIR). It stays where
## it got to; call slide_reset() once it's in.
static func slide(p) -> float:
	return float(_sample(p, CHAIR)["slide"])

static func slide_reset(p) -> void:
	_s(p)["slide"] = 0.0

## The cone's being yanked up too fast on the stick (LIFT): the TV says ease off.
static func too_fast(p) -> bool:
	return bool(_s(p)["fast"])

## Shovelfuls this frame (dig then throw, on the stick or the phone's pad),
## at most one per SCOOP_GAP: faster is just flapping.
static func scoops(p) -> int:
	var s := _sample(p, SHOVEL)
	var n := int(s["scoops"])
	if n <= 0 or _now() - float(s["last_scoop"]) < SCOOP_GAP:
		return 0
	s["last_scoop"] = _now()
	_woke(p)
	return 1

## A podger stab this frame (the stick flicked forward or the phone flicked up).
## The podger rocked (LEVER): -1..1 like a stick's y (up negative), from the phone's
## pad or the right stick; 0 when nothing's levering it.
static func lever(p) -> float:
	var s := _s(p)
	if _now() - float(s["lever_t"]) < LEVER_T:
		return float(s["lever"])
	var rs := right_stick(p)
	return rs.y if absf(rs.y) > 0.3 else 0.0

static func stab(p) -> bool:
	var n := int(_sample(p, STAB)["stabs"])
	if n > 0:
		_woke(p)
	return n > 0

## An R-clip going on: {"thread": 0..1 how far its leg's through the pin,
## "snap": true the frame the loop's snapped over}. Bots and plain A use a hold
## instead (see climb.gd). Call clip_reset() once the clip's on.
static func clip(p) -> Dictionary:
	var s := _sample(p, CLIP)
	var out := {"thread": float(s["thread"]), "snap": bool(s["snap"])}
	s["snap"] = false
	if out["thread"] > 0.0 or out["snap"]:
		_woke(p)
	return out

static func clip_reset(p) -> void:
	var s := _s(p)
	s["thread"] = 0.0
	s["snap"] = false
	s["flipped"] = false

## A move counts as the person being there (no cover, no nudge).
static func _woke(p) -> void:
	p.idle_in = 0.0
	p.touched = true

## What the TV prompt adds after the job's verb, for this person's controller.
static func how(p, kind: String) -> String:
	if kind == "" or p.bot:
		return ""
	var dev := pad_of(p)
	var s := _s(p)
	if kind == STRIKE:
		return " · R-stick: flick up, down on gold" if dev >= 0 else (" · tap the pin on gold" if p.remote_id > 0 else "")
	if kind == TWIST:
		var way := "clockwise" if int(s["dir"]) > 0 else "anticlockwise"
		return (" · R-stick: circle " + way) if dev >= 0 else ((" · thumb: circle " + way) if p.remote_id > 0 else "")
	if kind == STEADY:
		return " · R-stick: push down, hold still" if dev >= 0 else (" · hold the pad still" if p.remote_id > 0 else "")
	if kind == PULL:
		return " · R-stick: pull back" if dev >= 0 else (" · drag down and hold" if p.remote_id > 0 else "")
	if kind == SWEEP:
		return " · R-stick: push, pull" if dev >= 0 else (" · swipe up and down" if p.remote_id > 0 else "")
	if kind == PUMP:
		return " · R-stick: up, down" if dev >= 0 else (" · swipe up and down" if p.remote_id > 0 else "")
	if kind == PUSH:
		return " · R-stick: hold forward" if dev >= 0 else (" · drag up and hold" if p.remote_id > 0 else "")
	if kind == LEVER:
		return " · either stick: rock the podger up or down" if dev >= 0 else (" · rock the podger up or down" if p.remote_id > 0 else "")
	if kind == LIFT:
		return " · R-stick: half forward, steady" if dev >= 0 else (" · drag up, stay in the band" if p.remote_id > 0 else "")
	if kind == PINCH:
		return " · squeeze L2 + R2" if dev >= 0 else (" · two thumbs: pinch it shut" if p.remote_id > 0 else "")
	if kind == CHAIR:
		return " · hold L2, R-stick left" if dev >= 0 else (" · left thumb holds mesh, right slides chair" if p.remote_id > 0 else "")
	if kind == SHOVE:
		return " · R-stick: flick forward, again" if dev >= 0 else (" · flick up, again and again" if p.remote_id > 0 else "")
	if kind == STAB:
		return " · R-stick: flick forward" if dev >= 0 else (" · flick up" if p.remote_id > 0 else "")
	if kind == TORQUE:
		return " · R-stick: hold back, let go in the green" if dev >= 0 else (" · hold, lift off in the green" if p.remote_id > 0 else "")
	if kind == HAUL:
		return " · L2, R2 in turn" if dev >= 0 else (" · pull down: left, right, left" if p.remote_id > 0 else "")
	if kind == SWING:
		return " · R-stick: hold back, let go on gold" if dev >= 0 else (" · hold, lift off on gold" if p.remote_id > 0 else "")
	if kind == SHOVEL:
		return " · R-stick: down, then up" if dev >= 0 else (" · drag down, flick up" if p.remote_id > 0 else "")
	if kind == WAVE and int(s["dir"]) < 0:
		return " · R-stick: pull back, again and again" if dev >= 0 else (" · beckon: swipe down, again" if p.remote_id > 0 else "")
	if kind == WAVE:
		return " · R-stick: side to side" if dev >= 0 else (" · swipe side to side" if p.remote_id > 0 else "")
	if kind == CLIP and int(s["dir"]) < 0:
		return " · R-stick: flick up, hold left" if dev >= 0 else (" · flick up, slide it out" if p.remote_id > 0 else "")
	if kind == CLIP:
		if float(s["thread"]) >= 1.0:
			return " · R-stick: flick down" if dev >= 0 else (" · flick down" if p.remote_id > 0 else "")
		return " · R-stick: hold right, flick down" if dev >= 0 else (" · slide it through, flick down" if p.remote_id > 0 else "")
	return ""

## One call for the common case: ask for the move, say it on the cue and gold
## the moment. Returns the verb to show.
static func prompt(p, verb: String) -> String:
	var kind := kind_for(verb)
	if kind == "":
		return verb
	ask(p, kind, dir_for(verb))
	return verb + how(p, kind)
