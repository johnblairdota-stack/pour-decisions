## The water tower tutorial's coach: a panel down the left that says what's
## going on and, for each person playing, the next thing their job needs, in
## that job's colour with its icon. It follows the game and never waits for
## anyone: do the thing and it moves on.
extends CanvasLayer

const UI := preload("res://scripts/ui.gd")
const Icons := preload("res://scripts/icons.gd")
const LineScript := preload("res://scripts/line.gd")

var game
var _panel: PanelContainer
var _title: Label
var _story: Label
var _rows: VBoxContainer
var _key := ""

func setup(owner_game) -> void:
	game = owner_game
	layer = 4
	_panel = UI.panel(UI.GLASS_SOLID, 14, UI.YELLOW, 2, Vector4(16, 12, 16, 14))
	_panel.custom_minimum_size = Vector2(380, 0)
	add_child(_panel)
	UI.place(_panel, Vector2(0, 0), Vector2(16, 200))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	_title = UI.label("", 15, UI.YELLOW, 0)
	v.add_child(_title)
	_story = UI.label("", 15, UI.WHITE, 0)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.custom_minimum_size = Vector2(348, 0)
	v.add_child(_story)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	v.add_child(_rows)
	_panel.visible = false

## Under the job list down the left, never on it: it grows as jobs come up (round 7: the
## two see-through panels sat on each other and neither could be read).
func _keep_below_jobs() -> void:
	var top := 200.0
	var hud = game.get("hud")
	var tb = hud.get("ticket_box") if hud != null else null
	if tb != null and is_instance_valid(tb) and (tb as Control).is_visible_in_tree():
		var r: Rect2 = (tb as Control).get_global_rect()
		top = maxf(top, r.end.y + 12.0)
	if absf(_panel.offset_top - top) > 1.0:
		UI.place(_panel, Vector2(0, 0), Vector2(16, top))

func start() -> void:
	_panel.visible = true

func update(delta: float) -> void:
	if not game.tutorial or game.phase in ["roles", "select", "topout"]:
		_panel.visible = false
		return
	_panel.visible = not game.skyline
	_keep_below_jobs()
	var head := _story_now()
	var tips: Array = []
	var people: Array = game.humans()
	for p in people:
		var t := _tip(p)
		if t != "":
			tips.append([p, t])
	tips = tips.slice(0, 3)
	var key: String = head[0] + head[1]
	for t in tips:
		key += str(t[0].role) + String(t[1])
	if key == _key:
		return
	_key = key
	_title.text = head[0]
	_story.text = head[1]
	_story.visible = head[1] != ""
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for t in tips:
		var p = t[0]
		var col: Color = UI.ROLE.get(p.role, UI.WHITE)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var ic := TextureRect.new()
		ic.texture = Icons.texture(p.role, 64)
		ic.modulate = col
		ic.custom_minimum_size = Vector2(30, 30)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(ic)
		var l := UI.label(String(t[1]), 16, col, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(308, 0)
		h.add_child(l)
		_rows.add_child(h)

## [title, one short line] for where the job's up to. The coach says one
## thing, in a few words; the facts wait for the slab report.
func _story_now() -> Array:
	var g = game
	var floor_name := "TANK FLOOR" if g.k == g.TUT_FIRST else "ROOF SLAB"
	match g.phase:
		"columns", "deck":
			if g.k == g.TUT_FIRST:
				return ["WATER TOWER · THE TANK FLOOR", "The forms are going up."]
			return ["WATER TOWER · THE TANK WALL", "The boom reaches the roof from where it stands."]
		"inspect":
			return ["WATER TOWER · " + floor_name, "Pre-pour check, then the trucks."]
		"pour":
			return ["WATER TOWER · POUR THE " + floor_name, _pour_story()]
		"screed", "cure":
			return ["WATER TOWER · " + floor_name, "Poured. Now it cures."]
		"climb":
			return ["WATER TOWER · CLIMB THE BOOM", "One new section, up by crane."]
	return ["WATER TOWER", ""]

## The pour's one line follows what's going on right now, not the goal from
## the start of it (round 4 onboarding critic, 30 Dec: "Keep the wet edge
## alive" sat up through the start-up, the slump test and the washout).
func _pour_story() -> String:
	var g = game
	var line = g.line
	if g.ops.busy():
		return "Washout: clean the line out before it sets." if g.ops.primed else "Start-up: get concrete through the line."
	if line.spike_on or line.tripped:
		return "Pressure spike: the pump's stopped. Kill, check, restart."
	if line.burst or line.blocked or line.job_kind != "":
		return "The line's down: fix it before the wet edge goes off."
	var chk = line.needs_check() if g._filled_ratio() < 1.0 else null
	if chk != null and not chk.get("too_old", false):
		return "A truck's in: test it before it's pumped."
	return "Keep the wet edge alive."

## What this person's job needs from them next ("" if nothing): one line,
## one verb, the place in capitals.
func _tip(p) -> String:
	var g = game
	var line = g.line
	var climb = g.climb
	var up := "STAIRS" if LineScript.STAIRS else "LADDER"
	if g.phase == "climb":
		match p.role:
			"line":
				if climb.needs_sling() and not climb.gear_out:
					return "Carry it to the LAYDOWN." if p.held_kind == "gear" else "Grab the LIFTING GEAR off the racking: A."
				if climb.needs_check():
					return "Walk round the LAYDOWN: hold A at each gold corner."
				if climb.liftoff_wanted():
					return "Tag line 1: out on the GOLD SPOT, clear of the red, hold A."
				if climb.needs_sling():
					return ("Hold A at the LAYDOWN: the TAG LINES on." if climb.sling_prog >= climb.SLING_LEGS else "Hold A at the LAYDOWN to sling it.") if climb.hook_ready() or p.position.distance_to(climb.LAYDOWN) > 3.5 else "Wait for the hook, then hold A."
				if climb.needs_pins():
					if p.held_kind == "pins":
						return "Take the bag to the HAUL ROPE: A."
					return "Grab a BOLT BAG off the racking: A."
				if game.line.wash.wanted():
					return "Hose the hopper down: hold A at the hopper."
				return "Done. Watch it fly."
			"screed":
				match climb.smoko.stage:
					"run":
						return "Smoko run: down to the COFFEE VAN at the gate, hold A."
					"back":
						return "Up the hoist with the tray. Hand each order over: A."
				if p.busy == "mate":
					return "Bolting the opposite corners: same buttons as the rigger."
				if climb.stage == "pin" and climb.bolts.mate_wanted():
					return "Go to RIGGER and press A: help bolt up."
				if climb.stage in ["jack", "fly", "guide", "roll"]:
					return "Wait by the RIGGER: the next section's yours to bolt too."
				return ""
			"boom":
				if climb.stage in ["jack", "fly"]:
					return "Wait at DOGMAN for the load."
				if climb.stage == "guide":
					return "Push toward the green ghost. Hold A to lower."
			"poker":
				if climb.stage in ["fly", "guide"]:
					if climb.tag_hand == p:
						return "Keep holding A on the tag line."
					return "Wait at TAG LINE, then hold A."
				if p.busy == "mate":
					return "Bolting the opposite corners: same buttons as the rigger."
			"hose":
				if climb.stage in ["fly", "guide"]:
					if climb.tag_hand2 == p:
						return "Keep holding A on the second tag line."
					return "Wait at TAG LINE 2, then hold A."
			"pump":
				if p.busy != "rigger":
					return "Go to RIGGER and press A."
				match climb.stage:
					"jack":
						return "Press A to pump the rams."
					"roll":
						return "Hold A to roll the section in."
					"pin":
						match climb.pin_sub:
							"wait":
								return "Wait: your mate's on the bolts, or they're coming up."
							"align":
								return "Stick till the holes glow green, then A: podger."
							"podger":
								return "Press A: podger the holes true."
							"bolt":
								return "Press A: push the bolt up through."
							"nut":
								return "Hold A (or circle) to run the nut down."
							"torque":
								return "Hold A on the wrench, let go in the green."
							"mark":
								return "Hold A: paint mark across the nut."
		return ""
	if g.phase == "inspect":
		if p.role == "line":
			return "Head to the TRUCK BAY."
		return ""
	if g.phase != "pour":
		return ""
	# The start-up and the washout: one person, one place, one button
	var ops = g.ops
	if ops.busy() and ops.role() == p.role:
		match ops.stage:
			"start":
				return "Hold A at the PUMP PANEL to start."
			"air":
				return "Press A to radio the air's out." if ops.step_t >= ops.TRAVEL_T else "Watch the hose: air's coming."
			"slurry_in":
				return "Hold A at the PUMP PANEL: slurry in."
			"slurry_out":
				return "Hose over the BIN, hold A."
			"concrete":
				return "Press A: concrete's on!"
			"water_in":
				return "Hold A at the PUMP PANEL: water in."
			"ball_in":
				return "Hold A at the PUMP PANEL: sponge ball in."
			"push":
				return "Hose over the BIN, hold A."
			"catch":
				return "Watch the hose end: A the moment the ball pops out."
			"valve":
				return "Hold A at the PUMP PANEL: blow the water back."
			"spray", "reverse", "buckets", "check", "legs", "bag":
				return "Hold A at the PUMP PANEL: %s." % ops.STEPS[ops.stage][0].to_lower()
			"aframe", "fold":
				return "On the boom, hold A: %s." % ops.STEPS[ops.stage][0].to_lower()
			"pinch", "sponge", "coil":
				return "Hold A on the end hose: %s." % ops.STEPS[ops.stage][0].to_lower()
			"lift":
				return "Hose pinched: press A to lift it as the concrete kicks through."
			"pin":
				return "Listen at the hopper: press A when the sound changes (THUNK)."
	if p.role == "line" and g.line.wash.wanted():
		return "Washout: hose the HOPPER down, hold A."
	# (the pump op too, when the step's someone else's: "Watch the gauge" while the
	# line hand stood clear of the blow-back read wrong, round 4 critic)
	if ops.busy() and (p.role in ["boom", "hose"] or (p.role == "pump" and not line.spike_on)):
		return "Wait: the line's being primed." if not ops.primed else "Wait: washout under way."
	match p.role:
		"hose":
			if p.busy != "hose":
				return "Walk under the END HOSE, press A."
			return "Walk the hose to the gold. Hold A to pump."
		"boom":
			if p.busy != "boom":
				return "Press A at the BOOM REMOTE."
			if g.pipe_calls():
				return "Steer the hose to the line hand."
			if not line.pumping:
				return "Hold A to pump. Steer with the stick."
			return "Keep it on the wet edge."
		"poker", "screed":
			# (nothing to work till the first concrete's down: "walk back over the
			# green" with a bare deck taught nothing, round 4 critic)
			if g.pour.poured < 0.5 and String(p.tool) in ["", "screed", "poker"]:
				return "Wait for the concrete: the poker goes in first, the screed follows." if p.role == "poker" else "Wait for the concrete: you screed behind the poker."
			# (any concreter does any step: the tip follows the tool in hand)
			match String(p.tool):
				"float":
					return "Hold A: float the blue hatched strips, fresh off the screed. B: next tool."
				"broom":
					return "Hold A and pull the broom over the orange. B: next tool."
				"screed":
					if g.pour.float_ready_n > 20:
						return "Screeded strips (blue hatching): B for the bull float, before the bleed water comes up."
					return "Hold A, walk back over the green."
				"poker":
					return "Hold A in purple till the bubbles stop."
			if p.role == "poker":
				return "Pick up the POKER: A."
			return "Hold A, walk back over the green."
		"pump":
			if line.spike_on:
				return "SPIKE! Press A now."
			if line.fix_i >= 0 or (line.blocked and not line.block_found) or (line.fail_i >= 0 and line.burst):
				return "Grab the part, fix it up the %s." % up
			if line.fail_i >= 0:
				if not line.swap_due():
					return "Weeping: grab a CLAMP KIT, swap it at the changeover."
				if line.boomclamp != null and line.fail_i == line.boomclamp.j:
					return "Tip clamp: pump off, radio the boom down, swap it off the ground."
				return "Grab a CLAMP KIT, swap it up the %s." % up
			if line.tripped:
				return "Hold A at the PUMP PANEL to restart."
			if line.live and line.idle_t > line.SET_TIME * 0.5 and not line.line_down():
				return "Press A at the PUMP PANEL: stroke it."
			var adv: Dictionary = g.speed_advice
			if adv["want"] != "" and adv["level"] >= 1:
				return "Press X: pump to %s." % adv["want"].to_upper()
			if line.chute_signalled() and line._pouring_truck():
				var fill: float = line.hopper / line.HOPPER_CAP
				if fill < line.HOP_BAND.x or fill > line.HOP_BAND.y:
					return "Hold Y at the PANEL: stick up for more chute, down for less."
			return "Watch the gauge. Red needle: press A."
		"line":
			if p.busy == "radio":
				return "Flick the stick: tell the pump what's coming."
			for tr in line.trucks:
				if tr["state"] in ["called", "approach", "back"] and tr.get("spotter") != null:
					return "Hold A to back it. Let go at STOP."
			var chk = line.needs_check()
			if chk != null:
				if chk.get("too_old", false):
					return "Too old: press B to send it back."
				if chk["state"] == "docket":
					return "Check the docket against the ORDER."
				if chk.get("choice", false):
					return "A: slump test it. Y: skip it (risk shown)."
				if not chk["checked"]:
					return "Slump test at the TRUCK BAY."
				return "80 to 120: A. Stiff: X. Wet: B."
			if line.can_wave_in():
				return "Press A at the TRUCK BAY: wave it in."
			return "Keep the trucks coming."
	return ""
