extends RefCounted

## What a pump outage is costing, on screen while it happens (round 4
## difficulty critic, 30 Dec: "the pump goes OFF and the fix is a long
## checklist, but nothing on screen says what the outage is losing").
## While the line is down for a fault (a spike kill, a clamp swap, a burst, a
## blockage) the crew gets a ticket counting down the wet edge: how long the
## concrete at the front of the pour stays workable before fresh concrete
## against it makes a cold joint. When the pump comes back it says how much
## time is left to get concrete on the edge, and if the edge went off while
## the pump was down it says that's a cold joint.
## Made by hud_feed.gd; `m` is the game (main.gd). No step changes: the
## countdown is pour.gd's own wet edge (edge_left), shown.

const UI := preload("res://scripts/ui.gd")

var m
var _down := false
var _gone_told := false


func _init(main) -> void:
	m = main


## True while the line's stopped for a fault, with a wet edge to lose.
func outage() -> bool:
	if m.phase != "pour" or m.pour == null or m.line == null:
		return false
	if not m.line.live or m.pour.poured <= 2.0 or m._filled_ratio() >= 1.0:
		return false
	return m.line.tripped or m.line.blocked or m.line.line_down()


## Seconds till the wet edge goes off (0 once it has).
func left() -> float:
	return maxf(0.0, m.pour.edge_left)


## The ticket while the line's down, or {} when there's no outage.
func ticket() -> Dictionary:
	if not outage():
		return {}
	var s := left()
	var frac := clampf(s / maxf(1.0, m.pour.open_time), 0.0, 1.0)
	var text := "Wet edge goes off in %d s: cold joint" % ceili(s) if s > 0.0 else "Wet edge gone off: cold joint"
	return {"icon": "E", "text": text, "frac": frac, "bar": UI.GREEN if frac > 0.5 else Color("ff5a5f"), "color": UI.ROLE["boom"], "role": "boom", "urgent": frac < 0.5}


## Each frame: the outage starting, the edge going off during it, and the
## pump coming back.
func tick() -> void:
	var down := outage()
	if down and not _down:
		_gone_told = false
		if m.autotest:
			print("[autotest]   edge clock: line down, wet edge %.1f s" % left())
	if down and not _gone_told and left() <= 0.0:
		_gone_told = true
		if m.autotest:
			print("[autotest]   edge clock: wet edge gone off while down")
		m.hud.toast("Wet edge gone off while the pump was down: that's a cold joint", 2.6)
	if _down and not down and m.phase == "pour" and m.line.live and m._filled_ratio() < 1.0 and m.line.pumping:
		if m.autotest:
			print("[autotest]   edge clock: pump back, wet edge %.1f s" % left())
		if left() > 0.0:
			m.hud.toast("Pump's back: %d s to get concrete on the wet edge" % ceili(left()), 2.4)
	# (not down any more but not pumping either: wait for it to actually pump)
	if down or m.line.pumping or m.phase != "pour":
		_down = down
