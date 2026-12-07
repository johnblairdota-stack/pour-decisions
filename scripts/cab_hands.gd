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
				p.set_meta("radio_call", parts[2].replace("_", " "))
				p.set_meta("radio_easy", parts[3] == "1")
				p.set_meta("radio_weight", parts[4].to_float())
				p.set_meta("radio_t", _now())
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
