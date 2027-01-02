## The step tracker's readings (John's pick A, 11 Dec 2026: "the stages climb the mast"): one
## dictionary for whatever sequence is on, set-up, climb or repair, so the kit drawing down the
## right of the TV (assembly_hud.gd, drawn by kit_track.gd) can put the stages up the mast as rungs
## and open a card at the spot being worked:
##   stages  the day's stages, in order          cur    which is on now
##   head    the stage on now, with its count    now    the step on now, in the game's own words
##   subs    the steps inside this stage (the three bolt passes, the jacking stroke loop)
##   sub_i   which of those is on                count  "4/8" and the like, or ""
##   who     who's on it ("P2 TASH · RIGGER")    p      their P number (0: a bot or nobody)
##   bolts   the 8 bolts' states (Riverlight's bolt-up only: mast_bolts.gd `st`), walk the bare ones
##   at      the spot on the kit, as a share of its height    alarm  stopped (wind, a burst)
## Empty when nothing's being followed.
extends RefCounted

const Trades := preload("res://scripts/trades.gd")
const UI := preload("res://scripts/ui.gd")

## Short names for the repair steps (line.gd job_steps ops), as the rungs read them.
const REPAIR_STEP := {"depress": "REVERSE TO 0 BAR", "open": "OPEN THE CLAMP", "clean": "CLEAN THE GROOVE", "kit": "NEW CLAMP",
	"close": "DO IT UP", "pin": "SAFETY PIN", "lower": "LOWER OLD PIPE", "pipe": "NEW PIPE"}
const REPAIR_HEAD := {"clamp": "SWAP CLAMP %d", "burst": "REMAKE JOINT %d", "block": "SWAP PIPE AT CLAMP %d"}
## Riverlight's climb: who's on each stage (trades.gd CLIMB_SEAT "lattice").
const LATTICE_ROLE := {"jack": "pump", "fly": "boom", "guide": "boom", "wreck": "boom", "refetch": "boom", "roll": "pump", "pin": "pump", "seat": "pump"}
const PASSES := ["NIP UP", "TORQUE", "MARK"]
const SchwingMast := preload("res://scripts/schwing_mast.gd")
## The order the Schwing's 16 joint bolts are torqued, across the joint like wheel nuts (bolt i + 8 is
## the pair opposite i's).
const ACROSS16 := [0, 8, 4, 12, 2, 10, 6, 14, 1, 9, 5, 13, 3, 11, 7, 15]
const JACK_LOOP := {"grip": "GRIP", "pins_out": "PINS OUT", "extend": "EXTEND", "fit_pipe": "PIPE", "pins_in": "PINS IN", "retract": "RETRACT", "jacks_up": "GEAR UP"}

static func state(g, tall: float) -> Dictionary:
	var d := {}
	if g.phase == "pour" and g.line != null and String(g.line.job_kind) != "":
		d = _repair(g, tall)
	elif g.phase == "climb" and g.climb != null and g.climb.active:
		d = _lattice(g, tall)
	elif g.phase == "mastclimb" and g.mast != null and g.mast.active:
		d = _mast(g, tall)
	if d.is_empty():
		return d
	# (the count's in the card's corner, so not again on the end of the step's words)
	var now: String = String(d["now"]).strip_edges()
	var count: String = d["count"]
	if count != "" and now.ends_with(count):
		now = now.trim_suffix(count).strip_edges()
	d["now"] = now.substr(0, 1).to_upper() + now.substr(1)
	return d

static func _who(g, p, seat: String) -> Array:
	if p == null:
		return [seat, 0]
	if p.bot:
		return ["%s (bot) · %s" % [String(p.char_name).to_upper(), seat], 0]
	return ["P%d %s · %s" % [p.index, String(p.char_name).to_upper(), seat], int(p.index)]

static func _base(stages: Array, cur: int) -> Dictionary:
	return {"stages": stages, "cur": clampi(cur, 0, maxi(0, stages.size() - 1)), "head": "", "now": "", "subs": [], "sub_i": -1,
			"count": "", "who": "", "p": 0, "bolts": [], "walk": [], "at": 1.0, "alarm": false}

## A pump-line repair on a pour day: the steps are the rungs.
static func _repair(g, tall: float) -> Dictionary:
	var line = g.line
	var names := []
	for s in line.job_steps:
		names.append(String(REPAIR_STEP.get(String(s[0]), String(s[0]).to_upper())))
	var d := _base(names, int(line.fix_step))
	var j: int = int(line.job_steps[0][1]) if not line.job_steps.is_empty() else 0
	d["head"] = String(REPAIR_HEAD.get(String(line.job_kind), "REPAIR %d")) % (j + 1)
	d["now"] = String(line.STEP_INFO.get(line._step_name(), "on the job")).capitalize()
	d["count"] = "%d/%d" % [mini(int(line.fix_step) + 1, names.size()), names.size()]
	var w = line.get("_worker")
	if w == null or not is_instance_valid(w):
		var goer: String = g.bots.repair_goer() if g.get("bots") != null and g.bots.has_method("repair_goer") else "pump"
		w = g.crew.crew.get(goer) if g.crew != null else null
	var who := _who(g, w, String(UI.ROLE_NAME.get(w.role, w.role)).to_upper() if w != null else "PUMP OP")
	d["who"] = who[0]
	d["p"] = who[1]
	var at_i: int = int(line.fix_i) if int(line.fix_i) >= 0 else j
	if at_i >= 0 and at_i < line.clamps.size():
		d["at"] = clampf(float(line.clamps[at_i]["pos"].y) / tall, 0.0, 1.0)
	d["alarm"] = bool(line.burst)
	return d

## Riverlight's climb day on the Liebherr lattice.
static func _lattice(g, tall: float) -> Dictionary:
	var c = g.climb
	var names: Array = c.STAGES.duplicate()
	var d := _base(names, c.stage_i())
	var head: String = names[d["cur"]]
	var total: int = int(c.sections_total)
	if total > 1 and int(d["cur"]) >= 2:
		head += " · SECTION %d OF %d" % [clampi(total - int(c.sections_left) + 1, 1, total), total]
	d["head"] = head
	var line: String = String(c.hud_task()[0])
	d["now"] = line.trim_prefix("Climb · ")
	var role: String = LATTICE_ROLE.get(String(c.stage), "pump")
	var p = g.crew.crew.get(role) if g.crew != null else null
	if String(c.stage) in ["pin", "seat"] and c.bolts != null:
		var b = c.bolts
		d["subs"] = PASSES
		d["sub_i"] = clampi(int(b.pass_n) - 1, 0, 2)
		d["bolts"] = (b.st as Array).duplicate()
		var xy := []
		for i in b.st.size():
			xy.append(b.chart_pos(i))
		d["bolt_xy"] = xy
		d["walk"] = (b.walk as Array).duplicate()
		var need := mini(int(b.pass_n), 3)
		var n := 0
		for s in b.st:
			if int(s) >= need:
				n += 1
		d["count"] = "%d/%d" % [n, b.st.size()]
		var rj: Dictionary = b.job_of_key("rigger")
		if rj.get("who") != null:
			p = rj["who"]
		if String(c.stage) == "pin":
			d["now"] = String(b.pass_word()).capitalize() if b.walk.is_empty() else "Walk-round: paint the bare nuts"
		# The second rigger (the screeder's seat today): a person bolting the opposite corners, or
		# wanted on them, gets the card, with YOUR JOB, their own 4 bolts' count and their corners
		# ringed on the chart, while the rigger's a bot. (PC film of PR 458, 2 Jan: the card was the
		# rigger bot's, so P1 was never told in big words which corners were theirs)
		var second = g.crew.crew.get("screed") if g.crew != null else null
		var mj: Dictionary = b.job_of_key("mate")
		var mate = mj.get("who")
		if mate == null and second != null and not second.bot and String(c.stage) == "pin" and b.mate_wanted():
			mate = second
		if mate != null and is_instance_valid(mate) and not mate.bot and (p == null or p.bot):
			p = mate
			role = "screed"
			if mj.is_empty():
				d["now"] = "Help bolt up: at RIGGER, press A"
			else:
				var own: Array = []
				var done := 0
				for i in b.st.size():
					if b.corner_of(i) in b.SIDE["mate"]:
						own.append(i)
						if int(b.st[i]) >= need:
							done += 1
				d["mine_bolts"] = own
				d["count"] = "%d/%d" % [done, own.size()]
				# (short, so it isn't cut to "· your…" in the card, PC film 2 Jan)
				d["now"] = "Your corners: " + ["nip up", "torque", "paint marks"][clampi(int(b.pass_n) - 1, 0, 2)] if b.walk.is_empty() else "Walk-round: the bare nuts"
	elif String(c.stage) == "jack":
		var n2 := int(ceil((c.LS + c.CLEAR) / c.STROKE))
		d["count"] = "%d/%d" % [int(floor(c.lifted / c.STROKE + 0.001)), n2]
	var who := _who(g, p, Trades.climb_seat(role, "lattice").to_upper())
	d["who"] = who[0]
	d["p"] = who[1]
	# The work's at the top joint: where the new section lands on the one under it
	d["at"] = clampf(c.gap_bottom() / tall, 0.0, 1.0)
	d["alarm"] = float(c.wind_gust) >= float(c.WIND_STOP) and String(c.stage) in ["fly", "guide"]
	return d

## Spire's column: the install / set-up day (mast_erect.gd) and the climb days (mast_climb.gd: crane
## lift or jacking, Putzmeister or Schwing).
static func _mast(g, tall: float) -> Dictionary:
	var m = g.mast
	var d := _base(m.stages(), m.stage_i())
	d["head"] = String((d["stages"] as Array)[d["cur"]]) if not (d["stages"] as Array).is_empty() else ""
	var j: Dictionary = m.job()
	var step: String = String(m.step)
	var say: String = ""
	if "STEP_SAY" in m:
		say = String(m.STEP_SAY.get(step, ""))
	if say == "" and m.get("steps") != null and int(m.get("si")) >= 0 and int(m.si) < m.steps.size():
		say = String(m.steps[m.si].get("say", ""))
	if say == "":
		say = String(j.get("verb", "")).trim_prefix("hold: ")
	d["now"] = say.substr(0, 1).to_upper() + say.substr(1)
	var n: int = int(j.get("n", 0))
	if n > 1:
		d["count"] = "%d/%d" % [mini(int(m.count), n), n]
	if m.get("jack") == true and step in JACK_LOOP:
		var subs := []
		for k in JACK_LOOP:
			subs.append(JACK_LOOP[k])
		d["subs"] = subs
		d["sub_i"] = (JACK_LOOP.keys() as Array).find(step)
		d["count"] = "STROKE %d" % (int(m.strokes) + 1)
	var sid: String = String(j.get("id", ""))
	if sid.begins_with("pin_joint") or sid.begins_with("torque_joint"):
		_schwing_joint(d, sid.begins_with("torque"), int(m.count))
	var role: String = String(j.get("role", ""))
	if role != "":
		d["who"] = m.who_text(role)
		var p = g.crew.crew.get(role) if g.crew != null else null
		d["p"] = int(p.index) if p != null and not p.bot else 0
	if j.has("y"):
		d["at"] = clampf(float(j["y"]) / tall, 0.0, 1.0)
	else:
		d["at"] = clampf(float(g.work_y) / tall, 0.0, 1.0)
	return d

## The Schwing set-up day's joint, bolted lying on the roof: its 16 bolts in pairs at the corners,
## as the chart shows them (in and nipped, then torqued across the joint).
static func _schwing_joint(d: Dictionary, torque: bool, done: int) -> void:
	var st := []
	var xy := []
	for i in SchwingMast.BOLTS:
		if torque:
			st.append(2 if ACROSS16.find(i) < done else 1)
		else:
			st.append(1 if i < done else 0)
		# (spread a little wider round each corner than the real pair, so the two read apart at chart size)
		var a := SchwingMast.bolt_angle(i) + (0.08 if i % 2 == 1 else -0.08)
		xy.append(Vector2(cos(a), -sin(a)) * 0.8)
	d["bolts"] = st
	d["bolt_xy"] = xy
	d["octagon"] = true
	d["subs"] = ["NIP UP", "TORQUE"]
	d["sub_i"] = 1 if torque else 0
