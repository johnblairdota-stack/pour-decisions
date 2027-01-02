extends RefCounted

## The kit as it stands, for the drawing of it round the screen
## (assembly_hud.gd), moved out of main.gd: how tall the tower is, where the
## deck is on it, every clamp up the riser and which one's in trouble, whether
## concrete's moving, the trucks and the age of their loads, and where each
## person's working. `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const SpireSite := preload("res://scripts/spire_site.gd")
const StepTracker := preload("res://scripts/step_tracker.gd")

var m: Main


func _init(main: Main) -> void:
	m = main


## The kit as it stands, for the drawing of it round the screen
## (assembly_hud.gd): how tall the tower is, where the deck is on it, every
## clamp up the riser and which one's in trouble, whether concrete's moving,
## the trucks and the age of their loads, and where each person's working.
func assembly_state() -> Dictionary:
	var in_pour := m.phase == "pour"
	var tall: float = maxf(1.0, m.section_count * Main.LS)
	if m.spire:
		# (no tower to count sections on: the riser's up the building's face, to just over the deck)
		tall = maxf(1.0, m.work_y + 2.0)
	var d := {"sections": maxi(1, m.section_count), "deck": m.work_y / tall,
			"deck_tag": "" if m.phase == "topout" else ("DECK" if m.tutorial else "%s DECK" % m.level_label(m.k)),
			"wind": m.climb.wind_gust, "wind_stop": m.climb.WIND_STOP if m.climb.active else Main.BOOM_WIND,
			"band": m.line.HOP_BAND, "clamps": [], "bad": -1, "flow": false, "down": false, "alarm": false,
			"fault": {}, "trucks": [], "hats": [], "next": _next_up()}
	# The kit as picked (kit_track.gd draws it), the boom's plate, and the step tracker (step_tracker.gd)
	d["gear"] = ("schwing" if m.schwing_kit() else "rs850") if m.spire else "liebherr"
	# (the boom's plate while it's placing concrete: on set-up and climb days it's off or folded)
	d["boom"] = {}
	if m.zboom != null and is_instance_valid(m.zboom.tip):
		d["boom_col"] = m.zboom.body_col
		d["boom_arms"] = m.zboom.lens
		if m.phase in ["pour", "screed"]:
			var out := Vector2(m.zboom.tip.global_position.x - m.yaw_node.global_position.x, m.zboom.tip.global_position.z - m.yaw_node.global_position.z).length()
			d["boom"] = {"model": m.zboom.model, "reach": m.zboom.lens[0] + m.zboom.lens[1] + m.zboom.lens[2] + m.zboom.lens[3], "out": out, "arms": m.zboom.lens}
	d["track"] = StepTracker.state(m, tall)
	if m.spire:
		var fl := []
		for py in SpireSite.PODIUM_SLABS:
			fl.append(py / tall)
		for i in m.k + 1:
			fl.append(m.level_y(i) / tall)
		d["floors"] = fl
	if m.kit == "tower":
		for c in m.line.clamps:
			(d["clamps"] as Array).append(clampf(float(c["pos"].y) / tall, 0.0, 1.0))
	if in_pour:
		d["flow"] = m.line.pumping
		d["bad"] = m.line.fix_i if m.line.fix_i >= 0 else m.line.fail_i
		d["down"] = m.line.burst or m.line.blocked or m.line.job_kind != "" or (m.line.tripped and not m.line.spike_on)
		d["alarm"] = m.line.burst or m.line.blocked or m.line.spike_on
		d["fault"] = assembly_fault(tall)
		# The trucks: the one at the hopper, the one backed in beside it,
		# then the queue down the road; one pulling out drives off the left
		var slot := 2 if m.line.staged != null else 1
		for t in m.line.trucks:
			if t["state"] == "gone" or not is_instance_valid(t["node"]):
				continue
			var s := -1
			if t == m.line.bay_truck:
				s = 0
			elif t == m.line.staged:
				s = 1
			elif not String(t["state"]).begins_with("leave") and not t["state"] in ["turned", "road"]:
				s = slot
				slot += 1
			if s < 0:
				continue   # (sent back or pulling out: its chip goes at once. Round 7: a red TOO OLD chip hung 30 s and slid under the queue)
			# (the age chip stays on the truck cards, on its plate, even while the floating ages over the trucks
			# are hidden: cloud critics 31 Dec, blank drums lost the one slow-building pressure cue)
			(d["trucks"] as Array).append({"id": (t["node"] as Node).get_instance_id(), "slot": s, "age": float(t["age"])})
	if m.phase in ["columns", "deck", "setup", "climb", "mastclimb", "inspect", "pour", "screed"]:
		for role in m.hud.CREW_ORDER:
			var p = m.crew.crew.get(role) if m.crew != null else null
			if p == null:
				continue
			var where := "deck"
			if role == "line":
				where = "truck"
			elif role == "pump":
				where = "riser" if p.position.y > 2.0 and p.zone != "deck" else "pump"
			(d["hats"] as Array).append({"role": role, "p": p.index, "bot": p.bot, "where": where, "at": p.position.y / tall, "nudge": m.cover.nudge_level(p)})
	return d


## What's wrong with the line, for the call-out at the spot it's wrong:
## {title, sub, where ("riser" or "pump"), at (share of the tower's height), btn}.
func assembly_fault(tall: float) -> Dictionary:
	var op = m.crew.crew.get("pump") if m.crew != null else null
	var hand = m.crew.crew.get("line") if m.crew != null else null
	# (whoever's actually on the joint, with their job: "TASH: pressure off" read as a typo of
	# "TASK" (round 5, 8 Dec), and the boom op sometimes goes instead of the pump op)
	var w = m.line.get("_worker")
	if m.line.job_kind != "" and w != null and is_instance_valid(w) and w.get("role") != null:
		op = w
	elif m.bots != null and m.crew != null and m.bots.has_method("repair_goer"):
		# (before anyone's on it: whoever the crew sends, not always the pump op. Round 7: the box
		# named TASH (PUMP OP), then JULES (BOOM OP) climbed)
		var goer = m.crew.crew.get(m.bots.repair_goer())
		if goer != null:
			op = goer
	var op_n: String = ("%s (%s)" % [who(op), String(UI.ROLE_NAME.get(op.role, op.role)).to_upper()]) if op != null else "PUMP OP"
	# (a person's own job gets the big red box; a bot's is a smaller grey strip: round 6, 10 Dec,
	# critics couldn't tell "SWAP CLAMP 9 · JULES (BOOM OP)" from their own job)
	var mine: bool = op != null and not op.bot
	var bad: int = m.line.fix_i if m.line.fix_i >= 0 else m.line.fail_i
	var at := 0.5
	if bad >= 0 and bad < m.line.clamps.size():
		at = clampf(float(m.line.clamps[bad]["pos"].y) / tall, 0.0, 1.0)
	if m.line.spike_on:
		return {"title": "PRESSURE SPIKE", "sub": "%s: kill the pump" % op_n, "where": "pump", "btn": "A", "mine": mine}
	if m.line.burst:
		return {"title": "CLAMP %d BURST" % (bad + 1), "sub": "%s: line down, fit a new clamp" % op_n, "where": "riser", "at": at, "mine": mine}
	if m.line.job_kind != "":
		var what := "SWAP PIPE SECTION" if m.line.job_kind == "block" else "SWAP CLAMP %d" % (bad + 1)
		if m.line.get("boomclamp") != null and bad == m.line.boomclamp.j and m.line.job_kind == "clamp":
			what = "SWAP TIP CLAMP"
		return {"title": what, "sub": "%s: %s" % [op_n, m.line.STEP_INFO.get(m.line._step_name(), "on the job")], "where": "riser", "at": at, "mine": mine}
	if m.line.blocked and not m.line.block_found:
		return {"title": "LINE BLOCKED", "sub": "%s: tap the riser to find it" % op_n, "where": "riser", "at": 0.45, "mine": mine}
	if m.line.fail_i >= 0:
		# (a weep is watched till the changeover; a spit stops the pump. John, 10 Dec)
		var spit: bool = m.line.wear >= m.line.SPIT_WEAR
		var how := "pump off, climb up, fit a new clamp" if m.line.swap_due() else "watch it: swap it at the changeover"
		var ttl := "CLAMP %d" % (m.line.fail_i + 1)
		var bc = m.line.get("boomclamp")
		if bc != null and m.line.fail_i == bc.j:
			# (the boom truck's tip clamp: nobody climbs, the boom comes down to it. PC check of PR 459)
			ttl = "TIP CLAMP"
			how = ("radio the boom down, swap it off the ground" if not bc.want else ("boom coming down" if bc.down < 1.0 else "swap it off the ground")) if m.line.swap_due() else "watch it: the boom comes down for it at the changeover"
		return {"title": "%s %s" % [ttl, "SPITTING" if spit else "WEEPING"], "sub": "%s: %s" % [op_n, how], "where": "riser", "at": at, "mine": mine}
	if m.line.tripped:
		return {"title": "PUMP OFF", "sub": "%s: %s" % [op_n, "fix the line, then restart" if m.line.repair_pending() else "restart at the panel"], "where": "pump", "mine": mine}
	if m.line.hopper < m.line.HOPPER_CAP * 0.1 and m.line.live and m.ops.primed and not m.line.last_load_in():
		# (not two orders at once: the gate hand mid slump test finishes the call first. Round 6)
		var then := "finish the slump call, then wave it in" if hand != null and m._slump_of(hand) != null else "get the next truck in"
		return {"title": "HOPPER RUNNING DRY", "sub": "%s: %s" % [("%s (%s)" % [who(hand), String(UI.ROLE_NAME.get(hand.role, hand.role)).to_upper()]) if hand != null else "GATE HAND", then], "where": "pump", "mine": hand != null and not hand.bot}
	return pump_card()


## A person on the pump with no fault to fix still gets the job box, calm (not the red one): what
## to watch, and their next step, in TV-size words. The top bar's grey step line was all they had,
## and critics put the pad down ("nothing to press for 20 s"). Clip review round 8: rl_startup,
## bowen_hopper, rl_mid_pump. No step, action or pay here: words only.
func pump_card() -> Dictionary:
	var pump = m.crew.crew.get("pump") if m.crew != null else null
	if pump == null or pump.bot or m.ops == null:
		return {}
	var ops = m.ops
	var n := "%s (PUMP OP)" % who(pump)
	# (their own checks between the calls: prime on low, grease, water box, rock on the grate. pump_checks.gd)
	var checks: Dictionary = m.line.pump_checks.card(n) if m.line != null and m.line.pump_checks != null else {}
	if ops.stage == "pour" and not checks.is_empty():
		return checks
	if ops.stage == "pour":
		return {"title": "WATCH THE GAUGE", "sub": "%s: kill the pump the moment it spikes" % n, "where": "pump", "mine": true, "calm": true}
	if not ops.STEPS.has(ops.stage):
		return {}
	var s: Array = ops.STEPS[ops.stage]
	if String(s[1]) == "pump":
		return {"title": String(s[3]), "sub": "%s: at the pump panel" % n, "where": "pump", "mine": true, "calm": true}
	if not checks.is_empty():
		return checks
	# (someone else's step: what to watch, and the next one that's yours)
	var order: Array = ops.wash_order() if ops.washing() else ops.prime_order()
	var nxt := ""
	var i := order.find(ops.stage)
	if i >= 0:
		for k in range(i + 1, order.size()):
			if ops.STEPS.has(order[k]) and String(ops.STEPS[order[k]][1]) == "pump":
				nxt = String(ops.STEPS[order[k]][3])
				break
	var look: String = {"hose": "WATCH THE HOSE", "boom": "WATCH THE BIN" if String(s[2]) == "bin" else "WATCH THE BOOM"}.get(String(s[1]), "WATCH THE LINE")
	return {"title": look, "sub": "%s: %s" % [n, ("next for you: %s" % nxt) if nxt != "" else "the crew's on it"], "where": "pump", "mine": true, "calm": true}

## What happens next, and when, for the boom's inner arm: so a wait always
## has a reason.
func _next_up() -> String:
	match m.phase:
		"columns", "deck":
			return "climb the tower" if m.kit == "tower" and m.k in m.climb_levels() else "engineer's inspection"
		"setup":
			return "engineer's inspection"
		"climb", "mastclimb":
			return "pour level %d" % (m.k + 1)
		"inspect":
			return "prime the line, then pour"
		"sign":
			return "top out"
		"pour":
			if m.line.burst or m.line.job_kind != "" or m.line.fail_i >= 0 and m.line.tripped:
				return "pump restarts once it's pinned"
			if m.line.blocked:
				return "pump restarts once the pipe's swapped"
			if not m.ops.primed:
				return "first truck, then the pour"
			if m._filled_ratio() >= 1.0:
				return "slab report" if m.ops.washed else "wash out the line"
			var info: Dictionary = m.line.hud_info()
			if m.line.last_load_in() and m.line.bay_truck == null and m.line.staged == null:
				return "last load's in: spread what's there"
			if m.line.bay_truck == null and m.line.staged == null:
				if int(info["queue"]) > 0:
					return "truck waiting to be waved in"
				var secs := int(info["next"])
				return "next truck in %d:%02d" % [secs / 60, secs % 60]
			if m.line.hopper < m.line.HOPPER_CAP * m.line.HOP_BAND.x and m.line.staged == null and int(info["queue"]) == 0:
				var secs2 := int(info["next"])
				return "next truck in %d:%02d" % [secs2 / 60, secs2 % 60]
			if m.pour.cur_bay < m.pour.BAYS - 1:
				return "bay %d of %d" % [m.pour.cur_bay + 2, m.pour.BAYS]
			return "vibrate and screed to finish"
	return ""


func who(p) -> String:
	return (("P%d " % p.index) if not p.bot else "") + p.char_name.to_upper()
