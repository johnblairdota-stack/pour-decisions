extends RefCounted

## Each person's job, moved out of main.gd: what each job has to do right
## now, where it's done, who's waiting on whom, the footprints to the next
## spot, and the names of places. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const LineScript := preload("res://scripts/line.gd")
const GO_NEAR := 3.5             # m: close enough to a sign's spot for the camera to stop framing it
const GO_HERE := 1.2             # m: close enough that the phone stops saying where (its button takes over)
## Boots in wet concrete leave prints. Walking back over the screeded finish
## spoils it (points, and the screed has to come back), so the scaffold
## walkway round the slab is the way to get about. Once the concrete's gone
## off it doesn't matter. (The bots step lightly: prints are for people.)
const STRIDE := 0.4
const POKER_GRACE := 12.0   # s fresh finish is forgiven under a poker's boots
const SCREED_WAITING := 0.08   # share of the slab vibrated and waiting on the board that flags the screeder
const POKER_WAITING := 0.06    # share of the slab down and not poked that flags the poker

var m: Main
var _foot_toast_t := 0.0
var _rough_left := -1.0        # pour.work_left().y, twice a second
var _raw_left := 0.0           # pour.work_left().x, the same


func _init(main: Main) -> void:
	m = main


## Every job that needs a worker right now, for the hand signs and the bots:
## {key, pos, level 0..2, role}.
func jobs() -> Array:
	var out: Array = []
	var up := Vector3(0, 2.3, 0)
	var add := func(key: String, pos: Vector3, level: int, role: String, text := "") -> void:
		var j := {"key": key, "pos": pos, "level": level, "role": role}
		if text != "":
			j["text"] = text
		out.append(j)
	var st_pos := func(key: String) -> Vector3:
		return (m.stations[key]["node"] as Node3D).global_position
	if m.phase == "inspect" and not m.defect_fixed:
		add.call("defect", m.defect.position + Vector3(0, 1.4, 0), 1, "screed")
	if m.phase == "setup":
		for i in 4:
			if m.outriggers[i] < 1.0:
				add.call("rig%d" % i, st_pos.call("rig%d" % i) + up, 0, "pump")
	if m.phase == "mastclimb" and m.mast != null and m.mast.active:
		var mj: Dictionary = m.mast.job()
		var ja: Vector3 = m.mast.job_at()
		if not mj.is_empty() and ja != Vector3.INF:
			add.call("block" if String(mj["zone"]) == "ladder" else "mastjob", ja + Vector3(0, 1.0, 0), 1, String(mj["role"]), String(mj["verb"]).trim_prefix("hold: ") if String(mj["verb"]) != "" else "the column's foot")
	if m.climb.active:
		var has := {}
		for q in m.players:
			has[q.busy] = true
		if m.climb.stage in ["fly", "guide"] and not has.has("dogman") and m.climb.dog_bot == null:
			add.call("dogman", st_pos.call("dogman") + up, 1 if m.climb.stage == "guide" else 0, "boom")
		if m.climb.tag_ready() and m.climb.tag_hand == null:
			add.call("tag", st_pos.call("tag") + up, 0, "poker")
		if m.climb.tag_ready(1) and m.climb.tag_hand2 == null:
			add.call("tag2", st_pos.call("tag2") + up, 0, "hose")
		if m.climb.smoko.stage == "run" and m.climb.smoko.runner != null and not m.climb.smoko.runner.bot:
			add.call("van", st_pos.call("van") + up, 0, "screed")
		if m.climb.stage in ["jack", "roll", "pin"] and not has.has("rigger"):
			add.call("rigger", st_pos.call("rigger") + up, 1, "pump")
		if m.climb.needs_sling() and m.climb.needs_gear():
			add.call("pins", st_pos.call("pins") + up, 1, "line", "LIFTING GEAR")
		elif m.climb.needs_sling() and m.climb.sling_prog <= 0.0:
			# (the hook's down and waiting either way: carrying the gear over is the job holding it up too.
			# At 0 a covered slinger with the gear in hand was handed back and stood there, and the
			# Riverlight L10 climb froze at "Crane's flying it in", 30 Nov critics)
			add.call("sling", st_pos.call("sling") + up + Vector3(0, 1.0, 0), 1 if m.climb.hook_ready() else 0, "line", ("CHECK IT" if m.climb.needs_check() else "SLING IT") if m.climb.gear_out else "GEAR TO THE LAYDOWN")
		if m.climb.needs_pins() and not m.climb.pins_coming():
			add.call("pins", st_pos.call("pins") + up, 2 if m.climb.pin_sub == "wait" and m.climb.stage == "pin" else (1 if m.climb.stage in ["roll", "pin"] else 0), "line", "BOLT BAG")
		elif m.climb.needs_pins() and m.crew.crew["line"].held_kind == "pins":
			add.call("haul", st_pos.call("haul") + up, 1, "line", "SEND IT UP")
	if m.phase != "pour":
		return out
	var oj: Array = m.ops.job()
	if not oj.is_empty():
		add.call(oj[0], oj[1], oj[2], oj[3], oj[4])
	# The end hose, waiting for the hose hand
	if m.hose_holder == null and not m.crew.crew["hose"].bot:
		add.call("hose", m.hose.hose_anchor() + Vector3(0, 1.6, 0), 1 if m.ops.primed else 0, "hose", "END HOSE")
	elif m.hose_holder != null and not m.hose_holder.bot and not m.hose_call and m.ops.primed and m.line.hopper > 1.0 and not m.ops.wants_bin():
		# A person holding the hose but not calling for concrete, with
		# concrete waiting in the hopper: the pour's waiting on them
		add.call("hose", m.hose_holder.global_position + Vector3(0, 2.2, 0), 1, "hose", "HOLD A")
	# The boom remote
	var bop = m._boom_operator()
	if bop == null:
		add.call("boom", st_pos.call("boom") + up, 1 if m.line.hopper > 1.0 else 0, "boom")
	elif not bop.bot_hands() and m.phase == "pour" and m.ops.primed and not m.ops.busy() and not m.ops.wants_bin() \
			and m.line.hopper > 1.0 and not m.line.pumping and m.bots.hose_bot._idle_t > 3.0:
		# A person on the remote with the tip over nothing that wants concrete, and a full hopper
		# waiting: the pour's waiting on the boom (an idle one stalled the whole pour, 29 Nov)
		add.call("boom", bop.global_position + Vector3(0, 2.2, 0), 1, "boom")
	# Concrete going off unvibrated
	var poker_held := false
	for q in m.players:
		if q.tool == "poker":
			poker_held = true
	var risk_lv := 2 if m.pour.at_risk > 0.03 else (1 if m.pour.at_risk > 0.008 else 0)
	if m.phase == "pour" and (fmod(m.phase_t, 0.5) < m.get_process_delta_time() or _rough_left < 0.0):
		var wl: Vector2 = m.pour.work_left()
		_rough_left = wl.y
		_raw_left = wl.x
	if _raw_left > POKER_WAITING:
		# (a good patch of concrete down and nobody's poked it: an idle poker hand was called a
		# minute late, with two bays purple, 30 Nov critics)
		risk_lv = maxi(risk_lv, 1)
	if not poker_held and m.pour.poured > 1.5:
		add.call("poker", m.rig.position + m.poker.unit_local + Vector3(0, 1.9, 0), risk_lv, "poker")
	# A sign right over each patch that's getting close to going off raw
	var k_spot := 0
	for spot in m.pour.raw_spots(3, 3.5):
		var urg: float = spot[1]
		if urg < 0.45:
			continue
		var lv3 := 2 if urg > 0.75 else (1 if urg > 0.6 else 0)
		add.call("raw%d" % k_spot, m.pour.position + (spot[0] as Vector3) + Vector3(0, 1.3, 0), lv3, "poker", "VIBRATE HERE")
		k_spot += 1
	# Screeding
	if m.screed.holder == null and m.pour.poured > 6.0:
		var lv := 1 if m.pour.edge_left < m.pour.open_time * 0.35 else 0
		add.call("screed", m.rig.position + m.screed.rack_local + Vector3(0, 2.0, 0), lv, "screed")
	elif m.screed.holder != null and not m.screed.holder.bot_hands() and m.phase == "pour" and m.pour.poured > 6.0:
		# A person with the board and concrete piling up behind the poker that nobody's screeding
		# (or the wet edge nearly gone) is waited on, like anyone else: nudged, then covered. An idle
		# screeder stood at the hoist all pour while the slab went off, 30 Nov critics.
		if m.pour.edge_left < m.pour.open_time * 0.35 or _rough_left > SCREED_WAITING:
			add.call("screed", m.screed.holder.global_position + Vector3(0, 2.2, 0), 1, "screed", "SCREED")
	# The bay and the pump panel
	var t = m.line.needs_check()
	var hop: float = m.line.hopper / m.line.HOPPER_CAP
	if t != null:
		var tl := 2 if t["age"] > 80.0 or (t == m.line.bay_truck and hop < 0.2) else 1
		add.call("bay", (t["node"] as Node3D).position + Vector3(-2.0, 4.2, 0), tl, "line", "TOO OLD: SEND IT BACK" if t.get("too_old", false) else "CHECK THE DOCKET" if t["state"] == "docket" else (("TEST OR SKIP" if t.get("choice", false) else "SLUMP TEST") if not t["checked"] else "MAKE THE CALL"))
	elif m.line.too_old_queued() != null:
		add.call("bay", st_pos.call("bay") + up, 2, "line", "TOO OLD: SEND IT BACK")
	elif m.line.can_wave_in() and (m.line.bay_truck == null or m.line.staged == null and hop < 0.6):
		add.call("bay", st_pos.call("bay") + up, 1 if hop < 0.3 else 0, "line", "WAVE TRUCK IN")
	# (a pressure spike gets no sign: the gauge close-up and the red A over
	# the pump operator say it)
	if m.line.spike_on:
		pass
	elif m.line.tripped and not m.line.repair_pending():
		add.call("panel", st_pos.call("panel") + up, 1, "pump", "RESTART THE PUMP")
	elif m.line.live and m.line.idle_t > m.line.SET_TIME * 0.5 and not m.line.line_down():
		add.call("panel", st_pos.call("panel") + up, 2 if m.line.idle_t > m.line.SET_TIME * 0.75 else 1, "pump", "STROKE THE PUMP")
	# The line
	var lh = m.crew.crew["pump"]   # (the pump operator climbs up and fixes the line)
	# (unless a pumpy's said "Mine!": then it's their phone that says where the line wants them)
	var mine = m.trade_swap.claimed_by("repair") if m.trade_swap != null else null
	var fixer := "pump"
	if mine != null:
		lh = mine
		fixer = String(mine.role)
	if m.line.fail_i >= 0 or m.line.fix_i >= 0:
		var j: int = m.line.fix_i if m.line.fix_i >= 0 else m.line.fail_i
		var lv2 := 2 if m.line.burst or m.line.wear > 0.7 or mine != null else (1 if m.line.wear > 0.35 or m.line.job_kind != "" else 0)
		var at_joint: bool = m.line.joint_near(lh) == j
		if not at_joint or lv2 == 2:
			add.call("joint", m.line.clamps[j]["pos"] + Vector3(0.9, 0.9, 0.9), lv2, fixer, "C%d %s" % [j + 1, "BURST" if m.line.burst else ("BLOCKED PIPE" if m.line.job_kind == "block" else "CLAMP")])
	if m.line.blocked and not m.line.block_found:
		add.call("block", m.line.riser_at(maxf(2.0, m.line.riser_top * 0.5)) + Vector3(0.9, 0, 0.9), 2, fixer)
	var part: String = m.bots.part_needed()
	if part != "" and lh.held_kind != part and not m.line.part_coming(part, lh):
		add.call("spares" if part == "clamp" else "rack", st_pos.call("spares") + up, 2 if mine != null else 1, fixer)
	# (the mate called to bring the clamp kit up: the racking, then the haul rope. clamp_mate.gd)
	var cm = m.line.get("clamp_mate")
	if cm != null and cm.mate != null and part == "clamp":
		var mr := String(cm.mate.role)
		if cm.mate.held_kind == "clamp":
			add.call("haul", st_pos.call("haul") + up, 2, mr, "SEND IT UP")
		else:
			add.call("spares", st_pos.call("spares") + up, 2, mr, "CLAMP KIT")
	if m.line.hook["state"] == "up":
		add.call("hook", m.line.hook_node.global_position + Vector3(0.5, 0.6, 0.0), 0, fixer)
	return out


func footprints(p) -> void:
	_foot_toast_t = maxf(0.0, _foot_toast_t - m.get_process_delta_time())
	# (the hose hand goes where the hose takes them: the boom drags them about)
	# (nor the screeder with the board down: it takes their prints out behind them)
	# (nor a concreter working the bull float or the broom: they work their own marks out as they go; nor a pumpy with a shovel, wading out to a heap)
	var screeding: bool = (String(p.tool) in ["screed", "float", "broom"] and p.action_held()) or String(p.tool) == "shovel"
	# (nor a seat the leading hand's covering: he walks it like a bot does, and its prints went on the
	# idle person's card, x63 -$1,280, 30 Nov critics)
	if p.bot_hands() or m.phase != "pour" or p.zone != "deck" or p.busy in ["boom", "rigger", "mate", "dogman", "hose"] or screeding:
		p.set_meta("foot_at", p.position)
		return
	var last: Vector3 = p.get_meta("foot_at") if p.has_meta("foot_at") else p.position
	var step := Vector2(p.position.x - last.x, p.position.z - last.z)
	if step.length() < STRIDE:
		return
	p.set_meta("foot_at", p.position)
	var left: bool = not bool(p.get_meta("foot_l", false))
	p.set_meta("foot_l", left)
	var dir := step.normalized()
	var side := Vector2(-dir.y, dir.x) * (0.09 if left else -0.09)
	var at := m._pour_local(Vector3(p.position.x + side.x, p.position.y, p.position.z + side.y))
	# (the poker's forgiven finish the screed only just put down round them:
	# working the purple, they can't always see what's been done behind)
	var grace: float = POKER_GRACE if p.role == "poker" else 0.0
	var fp: int = m.pour.footprint(at, atan2(dir.x, dir.y), grace)
	if fp >= 2:
		m.prints_n[fp - 2] += 1
	if fp == 2:
		m.score.award(p, -3, "Footprints in the finish")
		if _foot_toast_t <= 0.0:
			_foot_toast_t = 8.0
			m.hud.toast("Footprints in the finish! Use the scaffold walkway round the slab", 2.4)


## Is the game waiting on this person right now (their job's flagged, and
## they've a button to press)?
func waiting_on(p) -> bool:
	return not p.bot and int(m.urgent.get(p.role, 0)) >= 1 and m.phase in ["inspect", "pour", "climb", "mastclimb"] and (not p.cues.is_empty() or p.had_cues or where_to(p) != "")


## Where this person's job wants them (the hand sign's spot, on the ground
## under it), if it's within `reach` m of them across; else INF. The camera
## keeps it in the shot with them.
func job_dest(p, reach: float) -> Vector3:
	if p.bot:
		return Vector3.INF
	var g: Array = m.go_to.get(p.role, [])
	if g.is_empty():
		return Vector3.INF
	var at: Vector3 = g[1]
	var floor_y := 0.0 if String(g[3]) == "ground" else at.y - 2.3
	at = Vector3(at.x, maxf(0.0, floor_y), at.z)
	var d := Vector2(at.x - p.position.x, at.z - p.position.z).length()
	if d < GO_NEAR or d > reach:
		return Vector3.INF
	return at


## For the phone: where this person's job needs them, when they're not there
## yet and have nothing to press ("Walk to the TRUCK BAY"), else "".
func where_to(p) -> String:
	# (holding something with only "put down" to press still needs telling where it goes (SEND IT UP),
	# and someone on a ladder with only "step off" which way to climb)
	var only_down: bool = p.cues.all(func(cu): return String(cu[1]) in ["put down", "step off"])
	if p.bot or not m.phase in ["inspect", "pour", "climb", "mastclimb"] or not only_down or p.busy != "":
		return ""
	var g: Array = m.go_to.get(p.role, [])
	if g.is_empty() or String(g[0]) == "":
		return ""
	var at: Vector3 = g[1]
	var ladder := "STAIRS" if LineScript.STAIRS else "LADDER"
	if p.zone == "ladder":
		# (up or down it: the stick, which the phone never said)
		var want_y: float = m.ladder_y(p, g)
		if absf(want_y - p.position.y) > 0.6:
			return "Stick %s the %s to %s" % ["UP" if want_y > p.position.y else "DOWN", ladder, ("the " + String(g[0])) if String(g[3]) != "riser" else String(g[0])]
		if String(g[3]) != "riser":
			return "B: step off, then the %s" % g[0]
		return ""
	# (right up to the spot, not just near it: some jobs only answer from 1.4 m, and inside the old
	# 3.5 m the phone went quiet with nothing to press)
	if Vector2(at.x - p.position.x, at.z - p.position.z).length() < GO_HERE:
		return ""
	match String(g[3]):
		"riser":
			return "Up the %s to %s" % ["STAIRS" if LineScript.STAIRS else "LADDER", g[0]]
		"ground":
			if p.zone == "deck":
				return "Down the %s to the %s" % ["STAIRS" if LineScript.STAIRS else "LADDER", g[0]]
		"deck":
			if p.zone == "ground":
				return "Up the LADDER, then the %s" % g[0]
	return "Walk to the %s" % g[0]


func pump_area_shot() -> String:
	if m.line == null:
		return ""
	var want := func(key: String) -> bool: return key in m._shot_only and not m._shots_taken.has(key)
	if m.climb.active:
		for p in m.players:
			if want.call("gear") and p.held_kind == "gear" and not p.grabbing():
				return "gear"
			if want.call("grabgear") and p.held_kind == "gear" and p._grab_t > 0.2:
				return "grabgear"
			if want.call("grabpins") and p.held_kind == "pins" and p._grab_t > 0.3:
				return "grabpins"
	if m.phase != "pour":
		return ""
	if want.call("knock") and m.line.blocked and not m.line.block_found and m.line.tap_marks.size() >= 1:
		return "knock"
	if want.call("plug") and m.line.blocked and m.line.block_found and m.line.tap_marks.size() >= 2:
		return "plug"
	if want.call("trench") and m.ops.stage == "valve" and m.ops.hold > 0.3:
		return "trench"
	if want.call("tankfull") and m.ops.washed:
		return "tankfull"
	for t in m.line.trucks:
		if want.call("backin") and t["state"] == "back" and float(t["t"]) > m.line.SPOT_LEN * 0.5 and m.line.bay_truck != null and m.line.bay_truck != t:
			return "backin"
	for p in m.players:
		if want.call("grab") and p._grab_t > 0.05:
			return "grab"
		if want.call("stepover") and p.step_over > 0.4:
			return "stepover"
	var pc = m.line.pump_checks
	if pc != null:
		if want.call("rockon") and pc.lump_on:
			return "rockon"
		if want.call("waterbox") and pc.box == "filling" and pc.level > 0.5:
			return "waterbox"
		if want.call("greasing") and pc.grease_due and not pc.grease_done and pc._nipple == 1:
			return "greasing"
	if m.line.bay_truck == null or m._filled_ratio() < 0.12:
		return ""
	for key in ["padtop", "padcam", "rack", "rackwest", "pit", "stile", "pumpside", "pumpback"]:
		if want.call(key):
			return key
	return ""


## A hand sign's place, in the words on the station there (TRUCK BAY, PUMP
## PANEL, END HOSE), and where it is: "ground", "deck" or "riser".
func place_name(j: Dictionary) -> Array:
	var key: String = j["key"]
	if key.begins_with("ops_"):
		match String(m.ops.STEPS.get(key.substr(4), ["", "", "", ""])[2]):
			"panel": key = "panel"
			"valve": key = "panel"
			"bin": return ["BIN", "deck"]
			"hose": return ["END HOSE", "deck"]
	if key in ["joint", "block"]:
		return [String(j.get("text", "the riser")), "riser"]
	if key == "bay":
		return ["TRUCK BAY", "ground"]
	if key.begins_with("raw"):
		return ["purple concrete", "deck"]
	var where := "ground" if m.GROUND_STATIONS.has(key) else "deck"
	if m.stations.has(key):
		return [(m.stations[key]["label"] as Label3D).text, where]
	return [String(j.get("text", m.signs.NAMES.get(key, ""))), where]
