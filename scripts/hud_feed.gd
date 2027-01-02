extends RefCounted

## Feeding the TV HUD, moved out of main.gd: each person's ticket, showing
## and hiding the HUD, and the readings handed to hud.gd each frame.
## `m` is the game (main.gd).

const Main := preload("res://scripts/main.gd")
const UI := preload("res://scripts/ui.gd")
const Bowen := preload("res://scripts/bowen.gd")
const SpireFloorCycle := preload("res://scripts/spire_floor_cycle.gd")
const EdgeClock := preload("res://scripts/edge_clock.gd")
const MAX_TICKETS := 3

var m: Main
var edge_clock   # (what a pump outage is costing: the wet edge counting down, edge_clock.gd)


func _init(main: Main) -> void:
	m = main
	edge_clock = EdgeClock.new(main)


## The job tickets: what needs doing right now, most urgent first.
func _tickets() -> Array:
	var out: Array = []
	if m.phase == "inspect" and not m.defect_fixed:
		out.append({"icon": "!", "text": "Fit the missing bar chair", "frac": 1.0, "color": UI.ROLE["screed"], "role": "screed", "urgent": true})
	if m.phase != "pour":
		return out
	# (the start-up or washout step is on the task bar, and its place has a
	# hand sign: no ticket as well)
	# The line
	if m.line.burst:
		out.append({"icon": "!", "text": "C%d burst · line down" % (m.line.fail_i + 1), "frac": 1.0 - float(m.line.fix_step) / maxf(1.0, m.line.job_steps.size()), "color": Color("ff5a5f"), "urgent": true})
	elif m.line.job_kind != "":
		var what := "Swap pipe section" if m.line.job_kind == "block" else "Swap clamp C%d" % (m.line.job_steps[0][1] + 1)
		out.append({"icon": "C", "text": "%s · %s" % [what, m.line.STEP_INFO.get(m.line._step_name(), "")], "frac": 1.0 - float(m.line.fix_step) / maxf(1.0, m.line.job_steps.size()), "color": UI.ROLE["pump"], "role": "pump", "urgent": m.line._step_name() in ["kit", "pipe"]})
	elif m.line.fail_i >= 0:
		out.append({"icon": "C", "text": "C%d %s · %d m up" % [m.line.fail_i + 1, "spitting: swap it now" if m.line.wear >= m.line.SPIT_WEAR else ("weeping: swap it now" if m.line.swap_due() else "weeping: swap at the changeover"), int(m.line.clamps[m.line.fail_i]["pos"].y)], "frac": 1.0 - m.line.wear, "color": UI.ROLE["pump"], "role": "pump", "urgent": m.line.swap_due()})
	# (the mate bringing the clamp kit: clamp_mate.gd)
	var cm = m.line.get("clamp_mate")
	if cm != null and cm.mate != null:
		out.append({"icon": "C", "text": cm.card(cm.mate), "frac": 0.5 if cm.mate.held_kind == "clamp" else 0.1, "color": UI.ROLE.get(String(cm.mate.role), UI.WHITE), "role": String(cm.mate.role), "urgent": true})
	if m.line.blocked and not m.line.block_found:
		out.append({"icon": "?", "text": "Blocked: tap the riser", "frac": 0.2, "color": Color("ff5a5f"), "urgent": true})
	# The boom's progress: the bay being poured filling up. (How fresh the
	# wet edge is, is on the concrete itself now: glossy, then dull and crazed.)
	var edge: Dictionary = edge_clock.ticket()
	if not edge.is_empty():
		out.append(edge)
	elif m._filled_ratio() < 1.0:
		var left: float = clampf(m.pour.edge_left / m.pour.open_time, 0.0, 1.0) if m.pour.poured > 2.0 else 1.0
		var b: int = m.pour.cur_bay
		var cov: float = clampf(m.pour.bay_cov[b], 0.0, 1.0)
		# (the boom across the top already reads "Bay 2 of 4" with its bar:
		# the ticket only comes back when the wet edge is about to go off)
		if not m.hud.assembly_on or left < 0.15:
			out.append({"icon": "E", "text": "Bay %d of %d · %d%%" % [b + 1, m.pour.BAYS, int(cov * 100.0)], "frac": cov, "bar": UI.GREEN, "color": UI.ROLE["boom"], "role": "boom", "urgent": left < 0.15})
	if m.pour.at_risk > 0.01:
		out.append({"icon": "V", "text": "Going off unvibrated", "frac": 1.0 - minf(1.0, m.pour.at_risk * 8.0), "color": UI.ROLE["poker"], "role": "poker", "urgent": true})
	# Pump and trucks
	if m.line.hopper < m.line.HOPPER_CAP * 0.1 and m.line.live and m.ops.primed and not m.line.last_load_in():
		out.append({"icon": "H", "text": "Hopper running dry", "frac": m.line.hopper / m.line.HOPPER_CAP, "color": UI.ROLE["pump"], "role": "pump", "urgent": true})
	var pc = m.line.get("pump_checks")
	if pc != null:
		var pt: Dictionary = pc.ticket()
		if not pt.is_empty():
			out.append(pt)
	# (no ticket for a spike: the gauge close-up has it)
	if m.line.tripped and not m.line.spike_on:
		out.append({"icon": "P", "text": "Pump off · fix the line, then restart" if m.line.repair_pending() else "Pump off · restart at the panel", "frac": 0.5, "color": UI.ROLE["pump"], "role": "pump", "urgent": false})
	if m.line.live and m.line.idle_t > m.line.SET_TIME * 0.4:
		out.append({"icon": "P", "text": "Line standing still", "frac": 1.0 - m.line.idle_t / m.line.SET_TIME, "color": UI.ROLE["pump"], "role": "pump", "urgent": true})
	var chk = m.line.needs_check() if m._filled_ratio() < 1.0 else null   # (the slab's full: no load left to test. Round 5, 8 Dec)
	if chk != null:
		var what := "Too old: send it back" if chk.get("too_old", false) else "Check the docket against the order" if chk["state"] == "docket" else ("Slump test the truck" if not chk["checked"] else "Make the call: use, water or send back?")
		out.append({"icon": "T", "text": what, "frac": 1.0 - float(chk["age"]) / m.line.MAX_AGE, "color": UI.ROLE["line"], "role": "line", "urgent": true})
	elif m.line.too_old_queued() != null:
		out.append({"icon": "T", "text": "Too old: send it back", "frac": 0.0, "color": UI.ROLE["line"], "role": "line", "urgent": true})
	elif m.line.can_wave_in():
		var nq = m.line._next_queued()
		var standby: bool = m.line.bay_truck != null   # one's already discharging: not urgent
		out.append({"icon": "T", "text": "Wave the next truck in", "frac": 1.0 - float(nq["age"]) / m.line.MAX_AGE, "color": UI.ROLE["line"], "role": "line", "urgent": not standby})
	# (trucks waiting in the queue are on the pump panel's count: a ticket is
	# only for something someone has to do)
	if m.pour.raining:
		out.append({"icon": "R", "text": "Heavy rain: slow going, double pay", "frac": 1.0, "color": Color("4fa3ff"), "urgent": false})
	if m.climb.wind_gust >= Main.BOOM_WIND:
		out.append({"icon": "W", "text": "Boom parked in the wind", "frac": 0.3, "color": Color("9fb3c8"), "urgent": true})
	# Most urgent first, and never more than three: a to-do list, not a log
	out.sort_custom(func(a, b): return (1 if a.get("urgent", false) else 0) > (1 if b.get("urgent", false) else 0))
	return out.slice(0, MAX_TICKETS)


func toggle_hud() -> void:
	m.hud_off = not m.hud_off
	# (straight away, not next frame: the game may be paused. Knocked off,
	# the wander's hidden them already and puts them back on the way out)
	if m.explore == null or not m.explore.active:
		_update_hud_shown()


func _update_hud_shown() -> void:
	m.hud.visible = m.phase != "roles" and m.phase != "select" and not Main.EXT_SHOTS.has(m._shot_key_now) and not m.hud_off
	if m._inset_layer != null:
		m._inset_layer.visible = not m.hud_off


func update_hud() -> void:
	_update_hud_shown()
	# (a job nobody here is playing is dimmed: "Slump test the truck" sat up all pour like the
	# player's own to-do, critics 28 Dec)
	var mine := {}
	for h in m.humans():
		mine[String(h.role)] = true
	edge_clock.tick()
	var list: Array = _tickets()
	for tk in list:
		var r := String(tk.get("role", ""))
		tk["crew"] = r != "" and not mine.has(r)
		# (and it says whose it is: "Kiri: Slump test the truck")
		if tk["crew"] and m.crew.crew.has(r):
			tk["text"] = "%s: %s" % [String(m.crew.crew[r].char_name).capitalize(), tk["text"]]
	m.hud.set_tickets(list, m.phase_t)
	# (no docket card: the slump test and its reading are in the close-up)
	m.hud.show_docket({})
	if m.bowen:
		m.hud.level_label.text = Bowen.LABEL
	elif m.tutorial:
		m.hud.level_label.text = "WATER TOWER · " + ("TANK FLOOR" if m.k <= Main.TUT_FIRST else "ROOF")
	else:
		m.hud.set_floor(m.k if m.phase != "topout" else m.floors() - 1, m.floors())
		if m.spire:
			# (the level's real number, then which pour of the job it is: "L36 of 34" read as if the
			# job had run past its end)
			m.hud.level_label.text = "%s · POUR %d/%d" % [m.level_label(mini(m.k, m.floors() - 1)), mini(m.k + 1, m.floors()), m.floors()]
	m.hud.set_score(m.score.total, m.score.rank_name(), m.score.next_rank(), m.score.rank_frac(), m.score.bump)
	# (a climb day's stages in a strip: Spire's column, the install and erection days, and Riverlight's lattice)
	var day = m.mast if m.phase == "mastclimb" and m.mast != null and m.mast.active else (m.climb if m.phase == "climb" and m.climb != null and m.climb.active else null)
	m.hud.set_steps(day.stages() if day != null else [], day.stage_i() if day != null else 0, day != null)
	var crew_rows: Array = []
	for p in m.players:
		crew_rows.append({"role": p.role, "p": p.index, "name": p.char_name, "bot": p.bot, "nudge": m.cover.nudge_level(p)})
	m.hud.set_crew(crew_rows, m.phase in ["columns", "deck", "setup", "climb", "mastclimb", "inspect", "pour", "screed"] and not m.hud.brief.visible)
	m.hud.tick_pause_hint(m.get_process_delta_time(), m.phase in ["climb", "mastclimb", "inspect", "pour"] and not m.hud.brief.visible and not m.get_tree().paused)
	match m.phase:
		"columns":
			var cyc: float = SpireFloorCycle.TIME if m.spire else 1.8
			m.hud.set_task(SpireFloorCycle.task(m.phase_t / cyc) if m.spire else ("Build · dig and blinding" if m.bowen else "Build · columns and core"))
			m.hud.set_progress(m.phase_t / cyc)
		"deck":
			m.hud.set_task("Build · reo and forms" if m.bowen else "Build · formwork deck")
			m.hud.set_progress(1.0)
		"setup":
			var n := 0
			for v in m.outriggers:
				if v >= 1.0:
					n += 1
			m.hud.set_task("Set up · outriggers %d of 4" % n)
			m.hud.set_progress(n / 4.0)
		"climb":
			var t: Array = m.climb.hud_task()
			m.hud.set_task(t[0], t[1])
			m.hud.set_progress(t[2])
		"mastclimb":
			var mt: Array = m.mast.hud_task()
			m.hud.set_task(mt[0], mt[1], mt[3])
			m.hud.set_progress(mt[2])
		"inspect":
			m.hud.set_task("Hold point · engineer's inspection")
			m.hud.set_progress(clampf(m.phase_t / 3.0, 0.0, 1.0) if m.defect_fixed else 0.0)
		"pour":
			var sub := ""
			if m._boom_operator() == null and not (m.line.tripped or m.line.repair_pending()):
				# (and the pump waits for them. While the line's down, the fault's the news)
				# (the boom op's there but away from the remote, say after fixing a clamp: round 5, 8 Dec)
				var bo = m.crew.crew.get("boom") if m.crew != null else null
				sub = "Pump's waiting: nobody on the boom remote" if bo == null else "Pump's waiting for %s to get back on the boom remote" % m.assembly.who(bo)
			if m._filled_ratio() >= 1.0:
				var parts := []
				if m._left.x > 0.01:
					parts.append("poke")
				if m._left.y > 0.02:
					parts.append("screed")
				# (the bull float and the broom: the crew carries on with them after the last load)
				var fl: float = float(m.pour.float_ready_n) / maxf(1.0, m.pour.mask_n)
				var br: float = float(m.pour.broom_ready_n) / maxf(1.0, m.pour.mask_n)
				if fl > 0.01:
					parts.append("float")
				if br > 0.01:
					parts.append("broom")
				var tk: Array = m.ops.ticket()
				if not tk.is_empty():
					parts.append("washout")
				# (names only, no percentages: "Left: screed 13%, bull float..." was cut off on the top bar, critics 28 Dec)
				# ("Left:" first: with "to go" at the end, cut off on a TV, the list read as done. Round 5, 8 Dec)
				m.hud.set_task(("Finish · left: " + ", ".join(parts)) if not parts.is_empty() else "Finish", "" if tk.is_empty() else "%s · %s" % [tk[0], tk[1]], "" if tk.is_empty() else String(tk[2]))
				m.hud.set_progress(1.0 - clampf(maxf(m._left.x * 4.0, m._left.y * 4.0), 0.0, 1.0))
			elif not m.ops.primed:
				var tk2: Array = m.ops.ticket()
				m.hud.set_task("Start-up · prime the line", ("%s · %s" % [String(tk2[0]).replace("Start-up ", "Step "), tk2[1]]) if not tk2.is_empty() else "", "" if tk2.is_empty() else String(tk2[2]))
				m.hud.set_progress(float(tk2[3]) if not tk2.is_empty() else 0.0)
			else:
				m.hud.set_task(("%s · " % m.dawn_clock() if m.is_dawn() else "") + "Pour · " + (Bowen.task(m) if m.bowen else "bay %d of %d" % [m.pour.cur_bay + 1, m.pour.BAYS]), sub)
				# (with the boom reading "Bay 2 of 4", its bar is that bay filling)
				m.hud.set_progress(clampf(m.pour.bay_cov[m.pour.cur_bay], 0.0, 1.0) if m.hud.assembly_on else m._filled_ratio())
		"screed", "cure":
			m.hud.set_task("")   # (the slab report's up)
		"sign":
			var left := 0
			for p in m.humans():
				if not m._ink_done.get(p, false):
					left += 1
			if m._ink_sealed >= 0.0:
				m.hud.set_task("Signed", "")
			else:
				m.hud.set_task("Sign the slab · %ds" % int(ceil(m.slab_sign.ink_left())), "Draw on your phone. Keyboard or pad: stick and A to draw, X when done." if left > 0 else "Pressing it in...")
			m.hud.set_progress(1.0 - m.slab_sign.ink_left() / Main.INK_TIME)
		"topout":
			m.hud.set_task("Topped out")
			m.hud.set_progress(1.0)
	var in_pour := m.phase == "pour"
	m.hud.set_pump(in_pour, m.line.hud_info() if in_pour else {})
	if in_pour:
		m.hud.set_gauge(m.line.spike_on, m.line.tripped)
	if in_pour:
		m.hud.set_stats("%d:%02d" % [int(m.pour_clock) / 60, int(m.pour_clock) % 60], m.line.pressure, m.line.fail_i >= 0 or m.line.blocked)
	else:
		m.hud.set_stats("", m.line.pressure if m.line else 0.0, false)
	var alert := ""
	if m.climb.active and m.climb.wind_gust >= m.climb.WIND_STOP and m.climb.stage in ["fly", "guide"]:
		alert = "Over the crane's wind limit: dog everything and wait"
	m.hud.set_alert(alert)
	m.climb.hud_meter()
	if not (m.climb.active and m.climb.stage == "guide"):
		m.hud.set_signal("")
	m.hud.set_wind(m.climb.wind_gust, m.climb.wind_gust / 1.25, m.climb.WIND_STOP, m.climb.active or (in_pour and m.climb.wind_gust >= Main.BOOM_WIND * 0.8))
	if m.hud.assembly_on:
		m.hud.set_assembly(m.assembly.assembly_state())
