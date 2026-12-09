## The crane op's hands, wherever they are: the phone's two levers (controller_page.gd's crane pads
## send "g crane LX LY H HELD", notches -4..4), or the stick and buttons. And the dogman's radio from
## the phone ("g radio CALL EASY WEIGHT"). Kept on the player as metas, stale after a moment so a
## dropped phone lets go of everything (nothing may hold the crane for them).
extends RefCounted

const STALE := 0.6   # s without a lever message and the levers are home

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

## A "g ..." line from the phone that's the crane's (true if it was).
static func phone_msg(p, parts: PackedStringArray) -> bool:
	if parts.size() < 2 or not parts[1] in ["crane", "radio", "pads", "crane_done"]:
		return false
	if p == null:
		return true
	match parts[1]:
		"pads":
			if parts.size() >= 4 and parts[2] == "crane":
				p.set_meta("pads_crane", parts[3] == "1")
		"crane":
			if parts.size() >= 6:
				p.set_meta("cab_lever", Vector2(clampf(parts[2].to_float() / 4.0, -1.0, 1.0), clampf(parts[3].to_float() / 4.0, -1.0, 1.0)))
				p.set_meta("cab_hoist", clampf(parts[4].to_float() / 4.0, -1.0, 1.0))
				p.set_meta("cab_held", parts[5] == "1")
				p.set_meta("cab_lever_t", _now())
		"radio":
			if parts.size() >= 5:
				if parts[2] == "STOP_STOP":
					p.set_meta("radio_stop", true)
					p.set_meta("radio_stop_t", _now())
					return true
				p.set_meta("radio_call", parts[2].replace("_", " "))
				p.set_meta("radio_easy", parts[3] == "1")
				p.set_meta("radio_weight", parts[4].to_float())
				p.set_meta("radio_t", _now())
		"crane_done":
			# (a switch thrown on the pads, "g crane_done cab SLEWBRAKEOFF": cab_park.gd reads it)
			if parts.size() >= 4:
				p.set_meta("crane_done", parts[3])
	return true

## The phone's levers: [slew (+ right), trolley (+ out), hoist (+ up), MICRO held], or [] when
## this person's not on the lever pads (or they've gone quiet).
static func levers(p) -> Array:
	if p == null or _now() - float(p.get_meta("cab_lever_t", -9.0)) > STALE:
		return []
	var l: Vector2 = p.get_meta("cab_lever", Vector2.ZERO)
	return [l.x, l.y, float(p.get_meta("cab_hoist", 0.0)), bool(p.get_meta("cab_held", false))]

## Whether their hands are on a lever or the radio now.
static func busy(p) -> bool:
	var lv := levers(p)
	if not lv.is_empty() and (absf(lv[0]) > 0.05 or absf(lv[1]) > 0.05 or absf(lv[2]) > 0.05):
		return true
	return _now() - float(p.get_meta("radio_t", -9.0)) < STALE and String(p.get_meta("radio_call", "-")) != "-"

## The dogman's radio from the phone's pad: [the call ("" for radio silence, which is stop), easy],
## or [] when this person's not on the radio pad.
static func radio(p) -> Array:
	if p == null or _now() - float(p.get_meta("radio_t", -9.0)) > STALE:
		return []
	var c := String(p.get_meta("radio_call", "-"))
	return ["" if c == "-" else c, bool(p.get_meta("radio_easy", false))]

## "STOP, STOP" from the phone (two quick taps): true once for each.
static func stop_stop(p) -> bool:
	if p == null or not bool(p.get_meta("radio_stop", false)):
		return false
	if _now() - float(p.get_meta("radio_stop_t", -9.0)) > 1.0:
		p.set_meta("radio_stop", false)   # (an old "STOP, STOP" nobody read: it doesn't carry over)
		return false
	p.set_meta("radio_stop", false)
	return true

## A radio call the game wants made on the phone's radio pad (TALK + point, or the HOIST UP / LOWER
## chips): `verb` is the call as the ticket shows it (the pad reads its way from it), `dist_mm` the mm
## to go (positive short of the mark; INF for none), `weight` the tonnes on the tag for "take the
## weight". Call it every frame the call's wanted, like Motion.ask; phones.gd puts it on the phone.
static func ask_radio(p, verb: String, dist_mm := INF, weight := 0.0) -> void:
	if p == null or p.bot:
		return
	p.set_meta("radio_ask", {"verb": verb, "dist": dist_mm, "weight": weight, "f": Engine.get_process_frames()})

## The radio call asked of `p` this frame ({} for none).
static func radio_asked(p) -> Dictionary:
	if p == null or not p.has_meta("radio_ask"):
		return {}
	var a: Dictionary = p.get_meta("radio_ask")
	return a if Engine.get_process_frames() - int(a["f"]) <= 2 else {}

## A phone that has the radio pad (it said "g pads crane 1"), and isn't on plain A.
static func on_pad(p) -> bool:
	return p != null and not p.bot and bool(p.get_meta("pads_crane", false))

## Is the phone's radio saying `call` ("HOIST UP", "LOWER", "SLEW LEFT", "TROLLEY IN", ...) right now?
static func says(p, call: String) -> bool:
	var r := radio(p)
	return not r.is_empty() and String(r[0]) == call

## TALK held on the radio pad, with the weight wheel on `t` tonnes ("take the weight").
static func says_weight(p, t: float) -> bool:
	var lv := levers(p)
	return not lv.is_empty() and bool(lv[3]) and not radio(p).is_empty() and absf(float(p.get_meta("radio_weight", 0.0)) - t) < 0.26

## A switch the phone's pads threw ("g crane_done KIND WORD"): true once for each.
static func done(p, word: String) -> bool:
	if p == null or String(p.get_meta("crane_done", "")) != word:
		return false
	p.set_meta("crane_done", "")
	return true
